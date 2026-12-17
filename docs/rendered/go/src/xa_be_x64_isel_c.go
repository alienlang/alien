// [Alien pure view (go) | 107 fns, 0 structs | 0 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alVecRef(v any, i int64) any { return alAt(v, i) }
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
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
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
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
func xaBeX64WideTyP(ty any) any {
	return (xaBeX64VBytes(ty) > 16)
}

// Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
func xaBeX64WideOpsP(ops any, valtbl any) any {
	if (!pairp(ops)) {
		return nil
	} else if alTruthy(func() any {
		op := alHead(ops)
		return alAnd(
			pairp(op),
			func() any {
				return alOr(
					alAnd(
						alEq(xaAirVOpTag(op), alSym("imm-type")),
						func() any {
							return xaBeX64WideTyP(xaAirVOpArg1(op))
						},
					),
					func() any {
						return alAnd(
							alEq(xaAirVOpTag(op), alSym("var")),
							func() any {
								return xaBeX64WideTyP(xaAirVOpType(op, valtbl))
							},
						)
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xaBeX64WideOpsP(alTail(ops), valtbl)
	}
}

// Whether any parameter entry has a 256-bit vector type.
func xaBeX64WideParamsP(ps any) any {
	if (!pairp(ps)) {
		return nil
	} else if alTruthy(xaBeX64WideTyP(xaAirVParamType(alHead(ps)))) {
		return true
	} else {
		return xaBeX64WideParamsP(alTail(ps))
	}
}

// Whether any type of a list is a 256-bit vector.
func xaBeX64WideTysP(ts any) any {
	if (!pairp(ts)) {
		return nil
	} else if alTruthy(xaBeX64WideTyP(alHead(ts))) {
		return true
	} else {
		return xaBeX64WideTysP(alTail(ts))
	}
}

// Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
func xaBeX64CallOpP(opstr any) any {
	return (alEqual(opstr, "call") ||
		alEqual(opstr, "call.u") ||
		alEqual(opstr, "call.rt") ||
		alEqual(opstr, "call.clo") ||
		alEqual(opstr, "call.ext") ||
		alEqual(opstr, "call.ext.raw") ||
		alEqual(opstr, "h.mv.call"))
}

// Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
// type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
// overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
// leaf-local: register-resident inside one function, crossing only block edges).
func xaBeX64WideAbiSite(airFn any) any {
	valtbl := xaAirFnValtbl(airFn)
	blks := xaAirFnBlocks(airFn)
	if alTruthy(xaBeX64WideParamsP(xaAirFnParams(airFn))) {
		return "a parameter"
	} else if alTruthy(xaBeX64WideTysP(xaAirFnRets(airFn))) {
		return "a return value"
	} else {
		return xaBeX64WideAbiBlks(blks, 0, xaAirVNblks(blks), valtbl)
	}
}

// Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
func xaBeX64WideAbiBlks(blks any, b any, nb any, valtbl any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := xaAirVBlkAt(blks, b)
		insts := xaAirBlkInsts(blk)
		hit := xaBeX64WideAbiInsts(insts, 0, xaAirVNinsts(insts), valtbl)
		tm := xaAirBlkTerm(blk)
		top := func() any { if (!(tm == nil)) { return alStr(xaAirTermOp(tm)) }; return "" }()
		if (!(hit == nil)) {
			return hit
		} else if ((alEqual(top, "ret") || alTruthy(xaAirVTailcallOpP(top))) &&
			alTruthy(xaBeX64WideOpsP(xaAirTermArgs(tm), valtbl))) {
			return alCat("a ", alCat(top, " operand"))
		} else {
			return xaBeX64WideAbiBlks(blks, alWrap((b + 1)), nb, valtbl)
		}
	}
}

// Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
func xaBeX64WideAbiInsts(insts any, i any, n any, valtbl any) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(ins))
		if (alTruthy(xaBeX64CallOpP(opstr)) &&
			(alTruthy(xaBeX64WideParamsP(xaAirInstDsts(ins))) ||
				alTruthy(xaBeX64WideOpsP(xaAirInstArgs(ins), valtbl)))) {
			return alCat("a ", alCat(opstr, " argument or result"))
		} else {
			return xaBeX64WideAbiInsts(insts, alWrap((i + 1)), n, valtbl)
		}
	}
}

// Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit).
func xaBeX64Cas64P(ins any) any {
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	mty := func() any {
		if alTruthy(hasTy) {
			return alStr(xaAirVOpArg1(alHead(args)))
		} else if pairp(dsts) {
			return alStr(xaAirVParamType(alHead(dsts)))
		} else {
			return "i64"
		}
	}()
	return (!(alEqual(mty, "b1") ||
		alEqual(mty, "i8") ||
		alEqual(mty, "i16") ||
		alEqual(mty, "i32") ||
		alEqual(mty, "f32")))
}

// Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
// Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
func xaBeX64EmitCas64Core(d0Xloc any, opBase any, opOff any, opOld any, opNew any, locMap any, vmap any, fr any, dataMap any, st any) any {
	bg := func() any { if alEq(xaAirVOpTag(opBase), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr)) }; return -1 }()
	offImm := func() any { if (alEq(xaAirVOpTag(opOff), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(opOff)))) { return xaAirVOpArg1(opOff) }; return nil }()
	ng := func() any { if alEq(xaAirVOpTag(opNew), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opNew), locMap, vmap, fr)) }; return -1 }()
	directBaseP := ((bg >= 0) &&
		(!(bg == 0)) &&
		(!(bg == 4)) &&
		(!(bg == 5)) &&
		(!(bg == 11)) &&
		(!(bg == 12)) &&
		(!(bg == 13)) &&
		(!(offImm == nil)))
	directNewP := ((ng >= 0) && (!(ng == 0)) && (!(ng == 11)))
	if (alTruthy(directBaseP) && alTruthy(directNewP)) {
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{74, bg, offImm, ng}, __th_2)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_3)
	} else if alTruthy(directBaseP) {
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(opNew, 11, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64Emit([]any{74, bg, offImm, 11}, __th_3)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_4)
	} else if alTruthy(directNewP) {
		__th_1 := st
		__th_2 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_2)
		__th_4 := xaBeX64Emit([]any{74, 11, 0, ng}, __th_3)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_4)
	} else {
		og := func() any { if alEq(xaAirVOpTag(opOld), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOld), locMap, vmap, fr)) }; return -1 }()
		t0 := xaBeX64PickGprTemp(func() any { if (og >= 0) { return []any{0, og} }; return []any{0} }())
		tmp0 := xaBeX64FrTmp0(fr)
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
		__th_3 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_2)
		__th_4 := xaBeX64LoadOpGpr(opNew, t0, locMap, vmap, fr, nil, dataMap, __th_3)
		__th_5 := xaBeX64LoadOpGpr(opOld, 0, locMap, vmap, fr, nil, dataMap, __th_4)
		__th_6 := xaBeX64Emit([]any{74, 11, 0, t0}, __th_5)
		__th_7 := xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_6)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_7)
	}
}

// Dispatch on the first opcode byte without re-reading the AIR instruction in the block hot loop.
func xaBeX64LowerInstOp(ins any, ipos any, airFn any, ctx []any, st any, opstr any, c0 any, c2 any) any {
	args := xaAirInstArgs(ins)
	dsts := xaAirInstDsts(ins)
	dataMap := alVecRef(ctx, 1)
	locMap := alVecRef(ctx, 2)
	vmap := alVecRef(ctx, 3)
	fr := alVecRef(ctx, 4)
	valtbl := xaAirFnValtbl(airFn)
	hasD0 := pairp(dsts)
	d0 := func() any { if alTruthy(hasD0) { return alHead(dsts) }; return nil }()
	d0Ty := func() any { if alTruthy(hasD0) { return xaAirVParamType(d0) }; return "val" }()
	d0Xloc := func() any { if alTruthy(hasD0) { return xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr) }; return nil }()
	if (c0 == 99) {
		return xaBeX64LowerInstOpC(
			ins,
			ipos,
			airFn,
			ctx,
			st,
			opstr,
			c0,
			c2,
			args,
			dsts,
			dataMap,
			locMap,
			vmap,
			fr,
			valtbl,
			hasD0,
			d0,
			d0Ty,
			d0Xloc,
		)
	} else if (c0 == 104) {
		return xaBeX64LowerInstOpH(
			ins,
			ipos,
			airFn,
			ctx,
			st,
			opstr,
			c0,
			c2,
			args,
			dsts,
			dataMap,
			locMap,
			vmap,
			fr,
			valtbl,
			hasD0,
			d0,
			d0Ty,
			d0Xloc,
		)
	} else if (c0 == 118) {
		return xaBeX64LowerInstOpV(
			ins,
			ipos,
			airFn,
			ctx,
			st,
			opstr,
			c0,
			c2,
			args,
			dsts,
			dataMap,
			locMap,
			vmap,
			fr,
			valtbl,
			hasD0,
			d0,
			d0Ty,
			d0Xloc,
		)
	} else if (c0 == 108) {
		__xar_case_k := c2
		switch __xar_case_k {
		case 108:
			return xaBeX64LowerInstOpLl(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 97:
			return xaBeX64LowerInstOpLa(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 115:
			return xaBeX64LowerInstOpLs(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 118:
			if (alEqual(opstr, "l.val.bits") || alEqual(opstr, "l.val.from.i64")) {
				return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 116:
			return xaBeX64LowerInstOpLt(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 101:
			if alEqual(opstr, "l.eq") {
				return xaBeX64EmitCmpB1("e", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 110:
			return xaBeX64LowerInstOpLn(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 112:
			return xaBeX64LowerInstOpLp(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 103:
			if alEqual(opstr, "l.gt") {
				return xaBeX64EmitCmpB1("g", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else if alEqual(opstr, "l.ge") {
				return xaBeX64EmitCmpB1("ge", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 117:
			return xaBeX64LowerInstOpLu(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 122:
			return xaBeX64LowerInstOpLz(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 111:
			if alEqual(opstr, "l.or") {
				return xaBeX64EmitAluGpr(
					25,
					32,
					d0Xloc,
					nth(0, args),
					nth(1, args),
					alStr(d0Ty),
					locMap,
					vmap,
					fr,
					dataMap,
					st,
				)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 120:
			return xaBeX64LowerInstOpLx(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 109:
			return xaBeX64LowerInstOpLm(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 102:
			return xaBeX64LowerInstOpLf(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 99:
			return xaBeX64LowerInstOpLc(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 104:
			if alEqual(opstr, "l.hp.get") {
				return xaBeX64StoreGpr(d0Xloc, 12, st)
			} else if alEqual(opstr, "l.hp.set") {
				return xaBeX64LoadOpGpr(alHead(args), 12, locMap, vmap, fr, nil, dataMap, st)
			} else if alEqual(opstr, "l.hl.get") {
				return xaBeX64StoreGpr(d0Xloc, 13, st)
			} else if alEqual(opstr, "l.hl.set") {
				return xaBeX64LoadOpGpr(alHead(args), 13, locMap, vmap, fr, nil, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 105:
			if alEqual(opstr, "l.i64.to.ptr") {
				return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
			} else if alEqual(opstr, "l.icache.flush") {
				return st
			} else if alEqual(opstr, "l.isa") {
				return xaBeX64LowerIsa(ins, dsts, args, locMap, vmap, fr, dataMap, st)
			} else {
				panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
			}
		case 98:
			return xaBeX64LowerInstOpLb(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		case 114:
			return xaBeX64LowerInstOpLr(
				ins,
				ipos,
				airFn,
				ctx,
				st,
				opstr,
				c0,
				c2,
				args,
				dsts,
				dataMap,
				locMap,
				vmap,
				fr,
				valtbl,
				hasD0,
				d0,
				d0Ty,
				d0Xloc,
			)
		default:
			panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
func xaBeX64SysNum(sname any) any {
	n := xaKvUint(
		sname,
		" read:0 write:1 open:2 close:3 stat:4 fstat:5 lstat:6 poll:7 lseek:8 mmap:9 mprotect:10 munmap:11 madvise:28 mlock:149 brk:12 rt_sigaction:13 ioctl:16 pread64:17 pwrite64:18 pipe:22 sched_yield:24 dup:32 dup2:33 nanosleep:35 getpid:39 socket:41 connect:42 accept:43 sendto:44 recvfrom:45 shutdown:48 bind:49 listen:50 setsockopt:54 getsockopt:55 clone:56 fork:57 execve:59 exit:60 wait4:61 kill:62 fcntl:72 flock:73 fsync:74 fdatasync:75 io_uring_setup:425 io_uring_enter:426 ftruncate:77 fallocate:285 getcwd:79 chdir:80 rename:82 mkdir:83 rmdir:84 unlink:87 readlink:89 chmod:90 fchmod:91 umask:95 getrlimit:97 getuid:102 getgid:104 geteuid:107 getegid:108 setpgid:109 waitid:247 getppid:110 prctl:157 arch_prctl:158 gettid:186 futex:202 getdents64:217 clock_gettime:228 exit_group:231 openat:257 mkdirat:258 newfstatat:262 unlinkat:263 renameat:264 readlinkat:267 fchmodat:268 ppoll:271 accept4:288 dup3:292 pipe2:293 prlimit64:302 renameat2:316 seccomp:317 getrandom:318 statx:332 close_range:436 ",
	)
	if (n < 0) {
		return nil
	} else {
		return n
	}
}

// `l.r*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLr(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.rotr32") {
		dg := xaBeX64OpGprId(d0Xloc)
		rD := func() any { if ((dg >= 0) && (!(dg == 1))) { return dg }; return 11 }()
		dty := alStr(d0Ty)
		wrapTy := func() any { if alEqual(dty, "i32") { return "i32" }; return "i64" }()
		if alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) {
			ri := func() any { if (dg >= 0) { return dg }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(nth(0, args), ri, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{137, ri, alMod(xaAirVOpArg1(nth(1, args)), 32)}, __th_2)
			__th_4 := xaBeX64WrapRegWidth(ri, wrapTy, true, __th_3)
			return xaBeX64StoreGpr(d0Xloc, ri, __th_4)
		} else {
			aXloc := func() any { if alEq(xaAirVOpTag(nth(0, args)), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(nth(0, args)), locMap, vmap, fr) }; return nil }()
			bXloc := func() any { if alEq(xaAirVOpTag(nth(1, args)), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(nth(1, args)), locMap, vmap, fr) }; return nil }()
			ag := func() any { if (aXloc == nil) { return -1 }; return xaBeX64OpGprId(aXloc) }()
			bg := func() any { if (bXloc == nil) { return -1 }; return xaBeX64OpGprId(bXloc) }()
			f0 := func() any { if (bg >= 0) { return []any{rD, 1, bg} }; return []any{rD, 1} }()
			forb := func() any { if (ag >= 0) { return alCons(ag, f0) }; return f0 }()
			t0 := xaBeX64PickGprTemp(forb)
			tmp0 := xaBeX64FrTmp0(fr)
			tmp1 := xaBeX64FrTmp1(fr)
			needSaveRcx := (!(dg == 1))
			s0 := xaBeX64Emit([]any{3, 5, tmp0, t0}, st)
			s1 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{3, 5, tmp1, 1}, s0) }; return s0 }()
			s2 := func() any {
				__th_1 := s1
				__th_2 := xaBeX64LoadOpGpr(nth(0, args), t0, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{56, t0, t0}, __th_2)
				__th_4 := xaBeX64LoadOpGpr(nth(1, args), 1, locMap, vmap, fr, nil, dataMap, __th_3)
				__th_5 := xaBeX64Emit([]any{31, 1, 31}, __th_4)
				__th_6 := xaBeX64Emit([]any{1, rD, t0}, __th_5)
				__th_7 := xaBeX64Emit([]any{58, rD}, __th_6)
				__th_8 := xaBeX64Emit([]any{61, 1}, __th_7)
				__th_9 := xaBeX64Emit([]any{11, 1, 32}, __th_8)
				__th_10 := xaBeX64Emit([]any{31, 1, 31}, __th_9)
				__th_11 := xaBeX64Emit([]any{57, t0}, __th_10)
				__th_12 := xaBeX64Emit([]any{56, t0, t0}, __th_11)
				__th_13 := xaBeX64Emit([]any{25, rD, t0}, __th_12)
				return xaBeX64WrapRegWidth(rD, wrapTy, true, __th_13)
			}()
			s3 := func() any { if alTruthy(needSaveRcx) { return xaBeX64Emit([]any{2, 1, 5, tmp1}, s2) }; return s2 }()
			__th_1 := s3
			__th_2 := xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_1)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.b*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLb(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.bitcast") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		dty := alStr(d0Ty)
		if (alEqual(dty, "f64") &&
			(xaBeX64OpXmmId(d0Xloc) >= 0) &&
			(alEq(xaAirVOpTag(srcOp), alSym("imm-i")) || alEq(xaAirVOpTag(srcOp), alSym("imm-f")))) {
			a1 := xaAirVOpArg1(srcOp)
			bits := func() any { if alEq(xaAirVOpTag(srcOp), alSym("imm-f")) { return xaBeA64ImmFBits(a1) }; return a1 }()
			dx := xaBeX64OpXmmId(d0Xloc)
			if ((!(alEqual(bits, 0))) && mapp(dataMap) && alHas(dataMap, alSym("xa-leaf-clone-ctx"))) {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{4, 11, bits}, __th_1)
				return xaBeX64Emit([]any{79, dx, 11}, __th_2)
			} else {
				return xaBeX64EmitF64BitsXmm(bits, dx, st)
			}
		} else if (alEqual(dty, "f32") && alEq(xaAirVOpTag(srcOp), alSym("imm-f"))) {
			dx := xaBeX64OpXmmId(d0Xloc)
			tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(fr, nil) }()
			tmp0 := xaBeX64FrTmp0(fr)
			s0 := func() any { if (dx < 0) { return xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, st) }; return st }()
			s1 := func() any {
				__th_1 := s0
				__th_2 := xaBeX64LoadOpXmmTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_1)
				return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_2)
			}()
			if (dx < 0) {
				return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, s1)
			} else {
				return s1
			}
		} else if alEqual(dty, "i32") {
			s1 := xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
			dg := xaBeX64OpGprId(d0Xloc)
			if (dg >= 0) {
				return xaBeX64WrapRegWidth(dg, "i32", true, s1)
			} else {
				__th_1 := s1
				__th_2 := xaBeX64LoadGpr(d0Xloc, 11, __th_1)
				__th_3 := xaBeX64WrapRegWidth(11, "i32", true, __th_2)
				return xaBeX64StoreGpr(d0Xloc, 11, __th_3)
			}
		} else {
			return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
		}
	} else if alEqual(opstr, "l.bswap") {
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		dty := alStr(d0Ty)
		if alEqual(dty, "i8") {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64WrapRegWidth(rD, "i8", true, __th_2)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
		} else if alEqual(dty, "i16") {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{138, rD}, __th_2)
			__th_4 := xaBeX64Emit([]any{35, rD, 16}, __th_3)
			__th_5 := xaBeX64WrapRegWidth(rD, "i16", true, __th_4)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_5)
		} else if alEqual(dty, "i32") {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{138, rD}, __th_2)
			__th_4 := xaBeX64WrapRegWidth(rD, "i32", true, __th_3)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{207, rD}, __th_2)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.c*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLc(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.clo.self") {
		return st
	} else if alEqual(opstr, "l.ctz") {
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		opA := alHead(args)
		ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
		srcR := func() any { if (ag >= 0) { return ag }; return 11 }()
		lzeroR := xaBeX64NewLbl(".Lctz0_", st)
		lzero := alHead(lzeroR)
		ldnR := xaBeX64NewLbl(".Lctzd_", alTail(lzeroR))
		ldn := alHead(ldnR)
		st0 := func() any { if (srcR == ag) { return alTail(ldnR) }; return xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, alTail(ldnR)) }()
		if alTruthy(xaBeX64NzCtzP(ctx, d0)) {
			__th_1 := func() any { if (rD == srcR) { return st0 }; return xaBeX64Emit([]any{163, rD, rD}, st0) }()
			__th_2 := xaBeX64Emit([]any{189, rD, srcR}, __th_1)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
		} else if ((!(rD == 11)) && (!(srcR == 11))) {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{4, 11, 64}, __th_1)
			__th_3 := xaBeX64Emit([]any{78, rD, srcR}, __th_2)
			__th_4 := xaBeX64Emit([]any{76, "e", rD, 11}, __th_3)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
		} else if (!(rD == 11)) {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{4, rD, 64}, __th_1)
			__th_3 := xaBeX64Emit([]any{78, 11, 11}, __th_2)
			__th_4 := xaBeX64Emit([]any{76, "ne", rD, 11}, __th_3)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
		} else {
			__th_1 := st0
			__th_2 := xaBeX64Emit([]any{28, srcR, srcR}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "e", lzero}, __th_2)
			__th_4 := xaBeX64Emit([]any{78, rD, srcR}, __th_3)
			__th_5 := xaBeX64Emit([]any{7, ldn}, __th_4)
			__th_6 := xaBeX64Emit([]any{0, lzero}, __th_5)
			__th_7 := xaBeX64Emit([]any{4, rD, 64}, __th_6)
			__th_8 := xaBeX64Emit([]any{0, ldn}, __th_7)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_8)
		}
	} else if alEqual(opstr, "l.clz") {
		return xaBeX64EmitClzClean(d0Xloc, alHead(args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.cvt.i64.f64") {
		dx := xaBeX64OpGprId(d0Xloc)
		rD := func() any { if (dx >= 0) { return dx }; return 11 }()
		sx := xaBeX64VOpXid(alHead(args), locMap, vmap, fr)
		tx := xaBeX64PickXmmTemp(fr, nil)
		tmp0 := xaBeX64FrTmp0(fr)
		s0 := func() any {
			if (sx >= 0) {
				return xaBeX64Emit([]any{93, rD, sx}, st)
			} else {
				__th_1 := st
				__th_2 := xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, __th_1)
				__th_3 := xaBeX64LoadOpXmm(alHead(args), tx, locMap, vmap, fr, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{93, rD, tx}, __th_3)
				return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, __th_4)
			}
		}()
		return xaBeX64StoreGpr(d0Xloc, rD, s0)
	} else if alEqual(opstr, "l.cvt.f64.i64") {
		dx := xaBeX64OpXmmId(d0Xloc)
		tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(fr, nil) }()
		tmp0 := xaBeX64FrTmp0(fr)
		s0 := func() any { if (dx < 0) { return xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, st) }; return st }()
		s1 := func() any {
			__th_1 := s0
			__th_2 := xaBeX64LoadOpGpr(alHead(args), 11, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{92, tx, 11}, __th_2)
			return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
		}()
		if (dx < 0) {
			return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, s1)
		} else {
			return s1
		}
	} else if alEqual(opstr, "l.cvt.f32.f64") {
		dx := xaBeX64OpXmmId(d0Xloc)
		tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(fr, nil) }()
		tmp0 := xaBeX64FrTmp0(fr)
		s0 := func() any { if (dx < 0) { return xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, st) }; return st }()
		s1 := func() any {
			__th_1 := s0
			__th_2 := xaBeX64LoadOpXmm(alHead(args), tx, locMap, vmap, fr, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{117, tx, tx}, __th_2)
			return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
		}()
		if (dx < 0) {
			return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, s1)
		} else {
			return s1
		}
	} else if alEqual(opstr, "l.cvt.f64.f32") {
		dx := xaBeX64OpXmmId(d0Xloc)
		tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(fr, nil) }()
		tmp0 := xaBeX64FrTmp0(fr)
		s0 := func() any { if (dx < 0) { return xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, st) }; return st }()
		s1 := func() any {
			__th_1 := s0
			__th_2 := xaBeX64LoadOpXmm(alHead(args), tx, locMap, vmap, fr, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{116, tx, tx}, __th_2)
			return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
		}()
		if (dx < 0) {
			return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, s1)
		} else {
			return s1
		}
	} else if alEqual(opstr, "l.cas") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return alStr(d0Ty) }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		if (alEqual(mty, "b1") ||
			alEqual(mty, "i8") ||
			alEqual(mty, "i16") ||
			alEqual(mty, "i32") ||
			alEqual(mty, "f32")) {
			return xaBeX64EmitSub64Atomic("cas", mty, dsts, rem, locMap, vmap, fr, dataMap, st)
		} else {
			s1 := xaBeX64EmitCas64Core(
				d0Xloc,
				nth(0, rem),
				nth(1, rem),
				nth(2, rem),
				nth(3, rem),
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			)
			if (xaListLen(dsts) >= 2) {
				d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
				d1g := xaBeX64OpGprId(d1Xloc)
				if (d1g >= 0) {
					__th_1 := s1
					__th_2 := xaBeX64Emit([]any{140, "e", d1g}, __th_1)
					return xaBeX64Emit([]any{141, d1g}, __th_2)
				} else {
					t0 := xaBeX64PickGprTemp([]any{0})
					tmp0 := xaBeX64FrTmp0(fr)
					__th_1 := s1
					__th_2 := xaBeX64Emit([]any{3, 5, tmp0, t0}, __th_1)
					__th_3 := xaBeX64Emit([]any{140, "e", t0}, __th_2)
					__th_4 := xaBeX64Emit([]any{141, t0}, __th_3)
					__th_5 := xaBeX64StoreGpr(d1Xloc, t0, __th_4)
					return xaBeX64Emit([]any{2, t0, 5, tmp0}, __th_5)
				}
			} else {
				return s1
			}
		}
	} else if alEqual(opstr, "l.cycles") {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{68}, __th_1)
		__th_3 := xaBeX64Emit([]any{34, 2, 32}, __th_2)
		__th_4 := xaBeX64Emit([]any{25, 0, 2}, __th_3)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_4)
	} else if alEqual(opstr, "l.cpu.has") {
		return xaBeX64EmitCpuHas(d0Xloc, args, fr, st)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.f*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLf(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.fix.word") {
		if (alTruthy(xaBeX64AttrFlagP(xaAirInstAttrs(ins), "tag0")) ||
			alTruthy(xaBeX64OpShl3P(alHead(args), airFn))) {
			return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
		} else {
			rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{31, rD, -8}, __th_2)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
		}
	} else if alEqual(opstr, "l.fp.get") {
		return xaBeX64StoreGpr(d0Xloc, 5, st)
	} else if alEqual(opstr, "l.fadd") {
		f32P := alEqual(alStr(d0Ty), "f32")
		return xaBeX64EmitXmmBinopEx(
			func() any { if alTruthy(f32P) { return 118 }; return 86 }(),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
			func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
			nil,
			nil,
		)
	} else if alEqual(opstr, "l.fsub") {
		f32P := alEqual(alStr(d0Ty), "f32")
		return xaBeX64EmitXmmBinopEx(
			87,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
			func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
			f32P,
			nil,
		)
	} else if alEqual(opstr, "l.fmul") {
		f32P := alEqual(alStr(d0Ty), "f32")
		return xaBeX64EmitXmmBinopEx(
			func() any { if alTruthy(f32P) { return 119 }; return 88 }(),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
			func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
			nil,
			nil,
		)
	} else if alEqual(opstr, "l.fdiv") {
		f32P := alEqual(alStr(d0Ty), "f32")
		return xaBeX64EmitXmmBinopEx(
			89,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
			func() any { if alTruthy(f32P) { return "f32" }; return "f64" }(),
			f32P,
			nil,
		)
	} else if alEqual(opstr, "l.fsqrt") {
		f32P := alEqual(alStr(d0Ty), "f32")
		ety := func() any { if alTruthy(f32P) { return "f32" }; return "f64" }()
		dx := xaBeX64OpXmmId(d0Xloc)
		tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(fr, nil) }()
		tmp0 := xaBeX64FrTmp0(fr)
		s0 := func() any { if (dx < 0) { return xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, st) }; return st }()
		s1 := xaBeX64LoadOpXmmTyped(alHead(args), ety, tx, locMap, vmap, fr, dataMap, s0)
		s2 := func() any { if alTruthy(f32P) { return xaBeX64Emit([]any{116, tx, tx}, s1) }; return s1 }()
		s3 := xaBeX64Emit([]any{90, tx, tx}, s2)
		s4 := func() any { if alTruthy(f32P) { return xaBeX64Emit([]any{117, tx, tx}, s3) }; return s3 }()
		s5 := xaBeX64StoreXmm(d0Xloc, tx, fr, s4)
		if (dx < 0) {
			return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, s5)
		} else {
			return s5
		}
	} else if (alEqual(opstr, "l.ffloor") || alEqual(opstr, "l.fceil") || alEqual(opstr, "l.ftrunc")) {
		_req := xaBeX64FpxRequire(ins, "sse41")
		imm := func() any {
			if alEqual(opstr, "l.ffloor") {
				return 9
			} else if alEqual(opstr, "l.fceil") {
				return 10
			} else {
				return 11
			}
		}()
		dx := xaBeX64OpXmmId(d0Xloc)
		tx := func() any { if (dx >= 0) { return dx }; return xaBeX64PickXmmTemp(fr, nil) }()
		tmp0 := xaBeX64FrTmp0(fr)
		s0 := func() any { if (dx < 0) { return xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, st) }; return st }()
		s1 := xaBeX64LoadOpXmmTyped(alHead(args), "f64", tx, locMap, vmap, fr, dataMap, s0)
		s2 := xaBeX64Emit([]any{262, tx, tx, imm}, s1)
		s3 := xaBeX64StoreXmm(d0Xloc, tx, fr, s2)
		if (dx < 0) {
			return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, s3)
		} else {
			return s3
		}
	} else if (alEqual(opstr, "l.fma") || alEqual(opstr, "l.fmsub")) {
		return xaBeX64LowerFmaOp(ins, opstr, ctx, st)
	} else if (alEqual(opstr, "l.f16.widen") || alEqual(opstr, "l.f16.narrow")) {
		return xaBeX64EmitF16(ins, d0Xloc, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.fcmp") {
		return xaBeX64EmitFcmp(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "l.fmin") || alEqual(opstr, "l.fmax")) {
		return xaBeX64EmitFminmax(opstr, d0Xloc, args, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.fence") {
		return xaBeX64EmitFence(ins, args, fr, st)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.m*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLm(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.mul") {
		return xaBeX64EmitAluGpr(
			37,
			77,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.mul.ovf") {
		d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
		return xaBeX64EmitAluOvf(
			37,
			"o",
			d0Xloc,
			d1Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.mulh") {
		return xaBeX64EmitMulWide(64, nth(0, args), nth(1, args), nil, d0Xloc, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.memcpy") {
		lenOp := nth(2, args)
		immLenP := alEq(xaAirVOpTag(lenOp), alSym("imm-i"))
		immN := func() any { if alTruthy(immLenP) { return xaAirVOpArg1(lenOp) }; return 0 }()
		if (alTruthy(immLenP) && (immN <= 0)) {
			return st
		} else if (alTruthy(immLenP) && (immN <= 64)) {
			__th_1 := st
			__th_2 := xaBeX64EmitFixedArgsSetup(
				[]any{nth(0, args), nth(1, args)},
				nil,
				valtbl,
				locMap,
				vmap,
				fr,
				dataMap,
				__th_1,
			)
			return xaBeX64EmitMemcpyImm(0, immN, __th_2)
		} else {
			lqR := xaBeX64NewLbl(".Lmcpq_", st)
			lq := alHead(lqR)
			lbR := xaBeX64NewLbl(".Lmcpb_", alTail(lqR))
			lb := alHead(lbR)
			lbtR := xaBeX64NewLbl(".Lmcpt_", alTail(lbR))
			lbt := alHead(lbtR)
			lrepR := xaBeX64NewLbl(".Lmcpr_", alTail(lbtR))
			lrep := alHead(lrepR)
			ldnR := xaBeX64NewLbl(".Lmcdn_", alTail(lrepR))
			ldn := alHead(ldnR)
			__th_1 := alTail(ldnR)
			__th_2 := xaBeX64EmitFixedArgsSetup(args, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{28, 2, 2}, __th_2)
			__th_4 := xaBeX64Emit([]any{5, "le", ldn}, __th_3)
			__th_5 := xaBeX64Emit([]any{1, 1, 2}, __th_4)
			__th_6 := xaBeX64Emit([]any{10, 1, 64}, __th_5)
			__th_7 := xaBeX64Emit([]any{5, "ae", lrep}, __th_6)
			__th_8 := xaBeX64Emit([]any{35, 1, 3}, __th_7)
			__th_9 := xaBeX64Emit([]any{5, "e", lbt}, __th_8)
			__th_10 := xaBeX64Emit([]any{0, lq}, __th_9)
			__th_11 := xaBeX64Emit([]any{2, 11, 6, 0}, __th_10)
			__th_12 := xaBeX64Emit([]any{3, 7, 0, 11}, __th_11)
			__th_13 := xaBeX64Emit([]any{11, 6, 8}, __th_12)
			__th_14 := xaBeX64Emit([]any{11, 7, 8}, __th_13)
			__th_15 := xaBeX64Emit([]any{12, 1, 1}, __th_14)
			__th_16 := xaBeX64Emit([]any{5, "ne", lq}, __th_15)
			__th_17 := xaBeX64Emit([]any{0, lbt}, __th_16)
			__th_18 := xaBeX64Emit([]any{31, 2, 7}, __th_17)
			__th_19 := xaBeX64Emit([]any{5, "e", ldn}, __th_18)
			__th_20 := xaBeX64Emit([]any{0, lb}, __th_19)
			__th_21 := xaBeX64Emit([]any{38, 11, 6, 0}, __th_20)
			__th_22 := xaBeX64Emit([]any{39, 7, 0, 11}, __th_21)
			__th_23 := xaBeX64Emit([]any{11, 6, 1}, __th_22)
			__th_24 := xaBeX64Emit([]any{11, 7, 1}, __th_23)
			__th_25 := xaBeX64Emit([]any{12, 2, 1}, __th_24)
			__th_26 := xaBeX64Emit([]any{5, "ne", lb}, __th_25)
			__th_27 := xaBeX64Emit([]any{7, ldn}, __th_26)
			__th_28 := xaBeX64Emit([]any{0, lrep}, __th_27)
			__th_29 := xaBeX64Emit([]any{35, 1, 3}, __th_28)
			__th_30 := xaBeX64Emit([]any{55}, __th_29)
			__th_31 := xaBeX64Emit([]any{31, 2, 7}, __th_30)
			__th_32 := xaBeX64Emit([]any{5, "e", ldn}, __th_31)
			__th_33 := xaBeX64Emit([]any{1, 1, 2}, __th_32)
			__th_34 := xaBeX64Emit([]any{54}, __th_33)
			return xaBeX64Emit([]any{0, ldn}, __th_34)
		}
	} else if alEqual(opstr, "l.memset") {
		lqwR := xaBeX64NewLbl(".Lmsqw_", st)
		lqw := alHead(lqwR)
		ltlR := xaBeX64NewLbl(".Lmstl_", alTail(lqwR))
		ltl := alHead(ltlR)
		lbR := xaBeX64NewLbl(".Lmset_", alTail(ltlR))
		lb := alHead(lbR)
		lrepR := xaBeX64NewLbl(".Lmsr_", alTail(lbR))
		lrep := alHead(lrepR)
		ldnR := xaBeX64NewLbl(".Lmsdn_", alTail(lrepR))
		ldn := alHead(ldnR)
		__th_1 := alTail(ldnR)
		__th_2 := xaBeX64EmitFixedArgsSetup(args, nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{28, 2, 2}, __th_2)
		__th_4 := xaBeX64Emit([]any{5, "le", ldn}, __th_3)
		__th_5 := xaBeX64Emit([]any{10, 2, 8}, __th_4)
		__th_6 := xaBeX64Emit([]any{5, "l", ltl}, __th_5)
		__th_7 := xaBeX64Emit([]any{31, 6, 255}, __th_6)
		__th_8 := xaBeX64Emit([]any{4, 0, 72340172838076673}, __th_7)
		__th_9 := xaBeX64Emit([]any{37, 0, 6}, __th_8)
		__th_10 := xaBeX64Emit([]any{10, 2, 64}, __th_9)
		__th_11 := xaBeX64Emit([]any{5, "ae", lrep}, __th_10)
		__th_12 := xaBeX64Emit([]any{0, lqw}, __th_11)
		__th_13 := xaBeX64Emit([]any{3, 7, 0, 0}, __th_12)
		__th_14 := xaBeX64Emit([]any{11, 7, 8}, __th_13)
		__th_15 := xaBeX64Emit([]any{12, 2, 8}, __th_14)
		__th_16 := xaBeX64Emit([]any{10, 2, 8}, __th_15)
		__th_17 := xaBeX64Emit([]any{5, "ge", lqw}, __th_16)
		__th_18 := xaBeX64Emit([]any{0, ltl}, __th_17)
		__th_19 := xaBeX64Emit([]any{28, 2, 2}, __th_18)
		__th_20 := xaBeX64Emit([]any{5, "e", ldn}, __th_19)
		__th_21 := xaBeX64Emit([]any{0, lb}, __th_20)
		__th_22 := xaBeX64Emit([]any{39, 7, 0, 6}, __th_21)
		__th_23 := xaBeX64Emit([]any{11, 7, 1}, __th_22)
		__th_24 := xaBeX64Emit([]any{12, 2, 1}, __th_23)
		__th_25 := xaBeX64Emit([]any{5, "ne", lb}, __th_24)
		__th_26 := xaBeX64Emit([]any{7, ldn}, __th_25)
		__th_27 := xaBeX64Emit([]any{0, lrep}, __th_26)
		__th_28 := xaBeX64Emit([]any{1, 1, 2}, __th_27)
		__th_29 := xaBeX64Emit([]any{35, 1, 3}, __th_28)
		__th_30 := xaBeX64Emit([]any{244}, __th_29)
		__th_31 := xaBeX64Emit([]any{31, 2, 7}, __th_30)
		__th_32 := xaBeX64Emit([]any{5, "e", ldn}, __th_31)
		__th_33 := xaBeX64Emit([]any{1, 1, 2}, __th_32)
		__th_34 := xaBeX64Emit([]any{243}, __th_33)
		return xaBeX64Emit([]any{0, ldn}, __th_34)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.x*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLx(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.xor") {
		return xaBeX64EmitAluGpr(
			27,
			33,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if (alEqual(opstr, "l.xchg") || alEqual(opstr, "l.xadd")) {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return alStr(d0Ty) }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		if (alEqual(mty, "b1") ||
			alEqual(mty, "i8") ||
			alEqual(mty, "i16") ||
			alEqual(mty, "i32") ||
			alEqual(mty, "f32")) {
			return xaBeX64EmitSub64Atomic(
				func() any { if alEqual(opstr, "l.xchg") { return "xchg" }; return "xadd" }(),
				mty,
				dsts,
				rem,
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			)
		} else {
			opBase := nth(0, rem)
			opOff := nth(1, rem)
			opVal := nth(2, rem)
			dg := xaBeX64OpGprId(d0Xloc)
			t0 := func() any { if (dg >= 0) { return dg }; return xaBeX64PickGprTemp(nil) }()
			tmp0 := xaBeX64FrTmp0(fr)
			lckOp := func() any { if alEqual(opstr, "l.xchg") { return 73 }; return 72 }()
			s0 := func() any { if (dg < 0) { return xaBeX64Emit([]any{3, 5, tmp0, t0}, st) }; return st }()
			s1 := func() any {
				__th_1 := s0
				__th_2 := xaBeX64EmitAddrAdd(11, opBase, opOff, locMap, vmap, fr, dataMap, __th_1)
				__th_3 := xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, nil, dataMap, __th_2)
				__th_4 := xaBeX64Emit([]any{lckOp, 11, 0, t0}, __th_3)
				return xaBeX64StoreGpr(d0Xloc, t0, __th_4)
			}()
			if (dg < 0) {
				return xaBeX64Emit([]any{2, t0, 5, tmp0}, s1)
			} else {
				return s1
			}
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.z*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLz(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.zext") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		sty := alStr(xaAirVOpType(srcOp, valtbl))
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		st1 := xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, st)
		__th_1 := func() any {
			if (!(alEqual(sty, "b1"))) {
				return xaBeX64WrapRegWidth(rD, sty, nil, st1)
			} else if alTruthy(xaAirOptLCmpResultP(srcOp, valtbl)) {
				return st1
			} else {
				return xaBeX64Emit([]any{31, rD, 1}, st1)
			}
		}()
		__th_2 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_1)
		return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.u*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLu(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.ult") {
		return xaBeX64EmitCmpB1("b", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.ule") {
		return xaBeX64EmitCmpB1("be", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.ugt") {
		return xaBeX64EmitCmpB1("a", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.uge") {
		return xaBeX64EmitCmpB1("ae", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "l.udiv") || alEqual(opstr, "l.urem")) {
		return xaBeX64LeafTagDiv(
			dataMap,
			d0,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			st,
			xaBeX64EmitDivrem(
				opstr,
				d0Ty,
				d0Xloc,
				nth(0, args),
				nth(1, args),
				xaAirInstAttrs(ins),
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			),
		)
	} else if alEqual(opstr, "l.umulh") {
		return xaBeX64EmitMulWide(63, nth(0, args), nth(1, args), nil, d0Xloc, locMap, vmap, fr, dataMap, st)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// Signed x86-64 idiv body with INT64_MIN/-1 guard (skipped only for i64 with a non-INT64_MIN normalized immediate).
func xaBeX64EmitDivremSigned(remP any, wty any, dstXloc any, opA any, st1 any) any {
	resR := func() any { if alTruthy(remP) { return 2 }; return 0 }()
	noMinOvf := (alEqual(wty, "i64") &&
		alEq(xaAirVOpTag(opA), alSym("imm-i")) &&
		numberp(xaAirVOpArg1(opA)) &&
		(!f64p(xaAirVOpArg1(opA))) &&
		(!(xaAirOptKbWrap(xaAirVOpArg1(opA)) == -9223372036854775808)))
	st2 := func() any {
		if alTruthy(noMinOvf) {
			__th_1 := st1
			__th_2 := xaBeX64Emit([]any{52}, __th_1)
			__th_3 := xaBeX64Emit([]any{66, 11}, __th_2)
			return xaBeX64WrapRegWidth(resR, wty, true, __th_3)
		} else {
			l1 := xaBeX64NewLbl(".Ldivok_", st1)
			lok := alHead(l1)
			l2 := xaBeX64NewLbl(".Ldivdn_", alTail(l1))
			ldn := alHead(l2)
			__th_1 := alTail(l2)
			__th_2 := xaBeX64Emit([]any{10, 11, -1}, __th_1)
			__th_3 := xaBeX64Emit([]any{5, "ne", lok}, __th_2)
			__th_4 := xaBeX64Emit([]any{4, 2, -9223372036854775808}, __th_3)
			__th_5 := xaBeX64Emit([]any{22, 0, 2}, __th_4)
			__th_6 := xaBeX64Emit([]any{5, "ne", lok}, __th_5)
			__th_7 := xaBeX64Emit(
				[]any{4, resR, func() any { if alTruthy(remP) { return 0 }; return -9223372036854775808 }()},
				__th_6,
			)
			__th_8 := xaBeX64Emit([]any{7, ldn}, __th_7)
			__th_9 := xaBeX64Emit([]any{0, lok}, __th_8)
			__th_10 := xaBeX64Emit([]any{52}, __th_9)
			__th_11 := xaBeX64Emit([]any{66, 11}, __th_10)
			__th_12 := xaBeX64Emit([]any{0, ldn}, __th_11)
			return xaBeX64WrapRegWidth(resR, wty, true, __th_12)
		}
	}()
	return xaBeX64StoreGpr(dstXloc, resR, st2)
}

// `l.p*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLp(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.ptr.add") {
		return xaBeX64EmitAluGpr(
			23,
			11,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			"i64",
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.ptr.to.i64") {
		return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
	} else if alEqual(opstr, "l.popcnt") {
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		dty := alStr(d0Ty)
		opA := alHead(args)
		ag := func() any { if (alTruthy(xaBeX64W64P(dty)) && alEq(xaAirVOpTag(opA), alSym("var"))) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
		if (ag >= 0) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{69, rD, ag}, __th_1)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
		} else {
			s0 := xaBeX64LoadOpGpr(opA, 11, locMap, vmap, fr, nil, dataMap, st)
			s1 := func() any {
				if alEqual(dty, "i8") {
					return xaBeX64Emit([]any{31, 11, 255}, s0)
				} else if alEqual(dty, "i16") {
					return xaBeX64Emit([]any{31, 11, 65535}, s0)
				} else if alEqual(dty, "i32") {
					return xaBeX64Emit([]any{56, 11, 11}, s0)
				} else {
					return s0
				}
			}()
			__th_1 := s1
			__th_2 := xaBeX64Emit([]any{69, rD, 11}, __th_1)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.n*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLn(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.ne") {
		return xaBeX64EmitCmpB1("ne", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.not") {
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{62, rD}, __th_2)
		__th_4 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_3)
		return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
	} else if alEqual(opstr, "l.neg") {
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(alHead(args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{61, rD}, __th_2)
		__th_4 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_3)
		return xaBeX64StoreGpr(d0Xloc, rD, __th_4)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.t*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLt(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.tag") {
		opA := nth(0, args)
		tg := xaAirVOpArg1(nth(1, args))
		dg := xaBeX64OpGprId(d0Xloc)
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		ag := func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) }; return -1 }()
		if (tg == 0) {
			return xaBeX64MoveOpToXloc(d0Xloc, opA, locMap, vmap, fr, nil, dataMap, st)
		} else if ((ag >= 0) && (!(rD == ag)) && alTruthy(xaBeX64I32Fits(tg))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{14, rD, ag, tg}, __th_1)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64Emit([]any{11, rD, tg}, __th_2)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
		}
	} else if alEqual(opstr, "l.tc.load") {
		return xaBeX64EmitTcLoad(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.tc.store") {
		return xaBeX64EmitTcStore(args, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.trunc") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		if alEq(xaAirVOpTag(srcOp), alSym("imm-i")) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{4, rD, xaBeX64FoldTruncImm(xaAirVOpArg1(srcOp), alStr(d0Ty))}, __th_1)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, __th_1)
			__th_3 := xaBeX64WrapRegWidth(rD, alStr(d0Ty), true, __th_2)
			return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.s*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLs(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if (alEqual(opstr, "l.store") || alEqual(opstr, "l.store.vol")) {
		return xaBeX64EmitStore(args, nil, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.sub") {
		return xaBeX64EmitAluGpr(
			24,
			12,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.shl") {
		return xaBeX64EmitShift(
			34,
			57,
			"shl",
			alStr(d0Ty),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.shr") {
		return xaBeX64EmitShift(
			35,
			58,
			"shr",
			alStr(d0Ty),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.sar") {
		return xaBeX64EmitShift(
			36,
			67,
			"sar",
			alStr(d0Ty),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.storex") {
		return xaBeX64EmitStorex(args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.store.wb") {
		return xaBeX64EmitStoreWb(args, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.select") {
		return xaBeX64EmitSelect(
			d0Xloc,
			nth(0, args),
			nth(1, args),
			nth(2, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.sym.addr") {
		lbl := alStr(xaAirVOpArg1(nth(0, args)))
		dg := xaBeX64OpGprId(d0Xloc)
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{15, rD, lbl}, __th_1)
		return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
	} else if alEqual(opstr, "l.sext") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		sty := alStr(xaAirVOpType(srcOp, valtbl))
		w := func() any {
			if alEqual(sty, "i8") {
				return 8
			} else if alEqual(sty, "i16") {
				return 16
			} else if alEqual(sty, "i32") {
				return 32
			} else {
				return 0
			}
		}()
		dg := xaBeX64OpGprId(d0Xloc)
		rD := func() any { if (dg >= 0) { return dg }; return 11 }()
		sg := func() any { if alEq(xaAirVOpTag(srcOp), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr)) }; return -1 }()
		if (w > 0) {
			if (sg >= 0) {
				__th_1 := st
				__th_2 := xaBeX64Emit([]any{145, w, rD, sg}, __th_1)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_2)
			} else {
				__th_1 := st
				__th_2 := xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, nil, dataMap, __th_1)
				__th_3 := xaBeX64Emit([]any{145, w, rD, rD}, __th_2)
				return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
			}
		} else {
			return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, nil, dataMap, st)
		}
	} else if (alEqual(opstr, "l.sub.ovf") || alEqual(opstr, "l.sub.c")) {
		d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
		return xaBeX64EmitAluOvf(
			24,
			func() any { if alEqual(opstr, "l.sub.c") { return "b" }; return "o" }(),
			d0Xloc,
			d1Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem")) {
		return xaBeX64LeafTagDiv(
			dataMap,
			d0,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			st,
			xaBeX64EmitDivrem(
				opstr,
				d0Ty,
				d0Xloc,
				nth(0, args),
				nth(1, args),
				xaAirInstAttrs(ins),
				locMap,
				vmap,
				fr,
				dataMap,
				st,
			),
		)
	} else if (alEqual(opstr, "l.store.rel") || alEqual(opstr, "l.store.sc")) {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return alStr(xaAirVOpArg1(alHead(args))) }; return "i64" }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		if alEqual(mty, "i16") {
			return xaBeX64EmitSub64Atomic("store", "i16", nil, rem, locMap, vmap, fr, dataMap, st)
		} else {
			return xaBeX64EmitStore(args, alEqual(opstr, "l.store.sc"), locMap, vmap, fr, dataMap, st)
		}
	} else if alEqual(opstr, "l.sys") {
		sysRegs := []any{"rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"}
		a0 := alHead(args)
		sysArgs := func() any {
			if alEq(xaAirVOpTag(a0), alSym("imm-sym")) {
				sname := stringDowncase(xaAirVOpArg1(a0))
				snum := xaBeX64SysNum(sname)
				if (snum == nil) {
					panic(alCat("Unknown Linux x86-64 syscall name in l.sys: ", sname))
				} else {
					return alCons([]any{alSym("imm-i"), snum}, alTail(args))
				}
			} else {
				return args
			}
		}()
		sp := xaBeX64MvRegPairsTyped(sysArgs, sysRegs, nil, locMap, vmap, nil, nil)
		movs := func() any { if (alHead(sp) == nil) { return nil }; return xaAirRaResolveParcopy(alHead(sp), "r11") }()
		__th_1 := func() any { if (pairp(movs) && alEq(alHead(movs), alSym("err"))) { return func() any { panic(alCat("Syscall parcopy error: ", nth(1, movs))) }() }; return xaBeX64EmitParcopyMovs(movs, fr, st) }()
		__th_2 := xaBeX64LoadImmTypedArgs(alTail(sp), locMap, vmap, fr, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{53}, __th_2)
		return xaBeX64StoreGpr(d0Xloc, 0, __th_3)
	} else if alEqual(opstr, "l.spin-hint") {
		return xaBeX64Emit([]any{75}, st)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.a*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLa(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "l.add") {
		return xaBeX64EmitAluGpr(
			23,
			11,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.and") {
		return xaBeX64EmitAluGpr(
			26,
			31,
			d0Xloc,
			nth(0, args),
			nth(1, args),
			alStr(d0Ty),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.alloc") {
		return xaBeX64EmitAlloc(
			d0Xloc,
			args,
			xaAirInstAttrs(ins),
			nil,
			valtbl,
			locMap,
			vmap,
			fr,
			dataMap,
			xaBeX64CspSaves(ctx, ipos),
			st,
		)
	} else if alEqual(opstr, "l.addr") {
		rD := func() any { if (xaBeX64OpGprId(d0Xloc) >= 0) { return xaBeX64OpGprId(d0Xloc) }; return 11 }()
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(nth(0, args), rD, locMap, vmap, fr, nil, dataMap, __th_1)
		__th_3 := xaBeX64Emit([]any{31, rD, -8}, __th_2)
		return xaBeX64StoreGpr(d0Xloc, rD, __th_3)
	} else if (alEqual(opstr, "l.add.ovf") || alEqual(opstr, "l.add.c")) {
		d1Xloc := xaBeX64VregLoc(xaAirVDstName(nth(1, dsts)), locMap, vmap, fr)
		return xaBeX64EmitAluOvf(
			23,
			func() any { if alEqual(opstr, "l.add.c") { return "b" }; return "o" }(),
			d0Xloc,
			d1Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else if alEqual(opstr, "l.alloc.fill") {
		return xaBeX64EmitAlloc(
			d0Xloc,
			args,
			xaAirInstAttrs(ins),
			true,
			valtbl,
			locMap,
			vmap,
			fr,
			dataMap,
			nil,
			st,
		)
	} else if alEqual(opstr, "l.alloca") {
		dname := alStr(xaAirVDstName(d0))
		aoff := alGet(xaBeX64FrAllocaMap(fr), dname)
		if (aoff == nil) {
			panic(alCat("Missing alloca frame slot for: ", dname))
		} else {
			effOff := (xaBeX64FrAllocaBase(fr) + aoff)
			dg := xaBeX64OpGprId(d0Xloc)
			rD := func() any { if (dg >= 0) { return dg }; return 11 }()
			st1 := func() any {
				if alTruthy(xaBeX64I32Fits(effOff)) {
					return xaBeX64Emit([]any{14, rD, 5, effOff}, st)
				} else {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{4, rD, effOff}, __th_1)
					return xaBeX64Emit([]any{23, rD, 5}, __th_2)
				}
			}()
			return xaBeX64StoreGpr(d0Xloc, rD, st1)
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `l.l*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
func xaBeX64LowerInstOpLl(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if (alEqual(opstr, "l.load") || alEqual(opstr, "l.load.imm")) {
		return xaBeX64EmitLoad(d0Xloc, args, d0Ty, nil, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.loadx") {
		return xaBeX64EmitLoadx(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.lt") {
		return xaBeX64EmitCmpB1("l", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "l.le") {
		return xaBeX64EmitCmpB1("le", d0Xloc, nth(0, args), nth(1, args), locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "l.load.vol") || alEqual(opstr, "l.load.acq") || alEqual(opstr, "l.load.sc")) {
		return xaBeX64EmitLoad(
			d0Xloc,
			args,
			d0Ty,
			(alEqual(opstr, "l.load.acq") || alEqual(opstr, "l.load.sc")),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
		)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `v` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
func xaBeX64LowerInstOpV(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	fast := xaBeX64EmitVFast(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st)
	if (!(fast == nil)) {
		return fast
	} else if (alEqual(opstr, "v.pack") && alTruthy(xaBeX64WideTyP(d0Ty))) {
		rem := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) { return alTail(args) }; return args }()
		dx := xaBeX64OpXmmId(d0Xloc)
		ax := func() any { if pairp(rem) { return xaBeX64VOpXid(nth(0, rem), locMap, vmap, fr) }; return -1 }()
		bx := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaBeX64VOpXid(nth(1, rem), locMap, vmap, fr) }; return -1 }()
		if ((dx >= 0) && (ax >= 0) && (bx >= 0)) {
			return xaBeX64Emit([]any{257, dx, ax, bx, 1}, st)
		} else {
			panic(alCat("x64 SIMD: 256-bit v.pack requires register-resident vectors: dst ", formatSexp(d0Xloc)))
		}
	} else if (alEqual(opstr, "v.extract") &&
		alTruthy(xaBeX64VWideInstP(opstr, args, d0Ty, valtbl)) &&
		pairp(d0Ty) &&
		alEq(alHead(d0Ty), alSym("vec")) &&
		(xaBeX64VBytes(d0Ty) == 16) &&
		alTruthy(func() any {
			rem := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) { return alTail(args) }; return args }()
			sx := func() any { if pairp(rem) { return xaBeX64VOpXid(nth(0, rem), locMap, vmap, fr) }; return -1 }()
			k := func() any { if (pairp(rem) && pairp(alTail(rem))) { return xaAirVOpArg1(nth(1, rem)) }; return -1 }()
			return ((sx >= 0) && ((k == 0) || (k == 1)))
		}())) {
		rem := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) { return alTail(args) }; return args }()
		sx := xaBeX64VOpXid(nth(0, rem), locMap, vmap, fr)
		k := xaAirVOpArg1(nth(1, rem))
		if (k == 0) {
			return xaBeX64StoreXmm(d0Xloc, sx, fr, st)
		} else {
			tx := xaBeX64PickXmmTemp(fr, []any{sx})
			tmp0 := xaBeX64FrTmp0(fr)
			__th_1 := st
			__th_2 := xaBeX64EmitXmmTmpSave(fr, 5, tmp0, tx, __th_1)
			__th_3 := xaBeX64Emit([]any{112, tx, sx, 1}, __th_2)
			__th_4 := xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3)
			return xaBeX64EmitXmmTmpRest(fr, tx, 5, tmp0, __th_4)
		}
	} else if alTruthy(xaBeX64VWideInstP(opstr, args, d0Ty, valtbl)) {
		panic(alCat("x64 SIMD: 256-bit ", alCat(opstr, alCat(" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst ", alCat(formatSexp(d0Xloc), alCat(" args ", formatSexp(args)))))))
	} else if alEqual(opstr, "v.load") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		return xaBeX64EmitVLoad(d0Xloc, d0Ty, rem, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "v.store") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		vty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return xaAirVOpType(nth(2, rem), valtbl) }()
		return xaBeX64EmitVStore(vty, rem, locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "v.add") ||
		alEqual(opstr, "v.sub") ||
		alEqual(opstr, "v.mul") ||
		alEqual(opstr, "v.min") ||
		alEqual(opstr, "v.max") ||
		alEqual(opstr, "v.cmpeq") ||
		alEqual(opstr, "v.cmpgt") ||
		alEqual(opstr, "v.div")) {
		return xaBeX64EmitVBinop(opstr, d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "v.sqrt") {
		return xaBeX64EmitVSqrtMem(d0Xloc, alHead(args), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "v.sdot") {
		return xaBeX64EmitVsdot(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "v.f16.widen") || alEqual(opstr, "v.f16.narrow")) {
		return xaBeX64EmitF16(ins, d0Xloc, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "v.fma") {
		return xaBeX64EmitVFma(ins, d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "v.umulhs") || alEqual(opstr, "v.shr") || alEqual(opstr, "v.shl")) {
		return xaBeX64EmitVI32Ext(opstr, d0Xloc, d0Ty, args, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "v.movemask") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		return xaBeX64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "v.pack") || alEqual(opstr, "v.packh")) {
		rem := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) { return alTail(args) }; return args }()
		return xaBeX64EmitXmmBinopEx(
			func() any { if alEqual(opstr, "v.packh") { return 102 }; return 101 }(),
			d0Xloc,
			nth(0, rem),
			nth(1, rem),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
			"f64",
			nil,
			true,
		)
	} else if alEqual(opstr, "v.broadcast") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		return xaBeX64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "v.reduce") {
		return xaBeX64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st)
	} else if (alEqual(opstr, "v.or") || alEqual(opstr, "v.and") || alEqual(opstr, "v.xor")) {
		return xaBeX64EmitXmmBinopEx(
			func() any {
				if alEqual(opstr, "v.or") {
					return 83
				} else if alEqual(opstr, "v.and") {
					return 195
				} else {
					return 168
				}
			}(),
			d0Xloc,
			nth(0, args),
			nth(1, args),
			locMap,
			vmap,
			fr,
			dataMap,
			st,
			"i64",
			nil,
			true,
		)
	} else if alEqual(opstr, "v.widen") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		srcOp := func() any { if alTruthy(hasTy) { return nth(1, args) }; return alHead(args) }()
		return xaBeX64EmitVWidenMem(srcOp, d0Xloc, d0Ty, locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "v.extract") {
		hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		srcOp := nth(0, rem)
		k := xaAirVOpArg1(nth(1, rem))
		sXloc := func() any { if alEq(xaAirVOpTag(srcOp), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr) }; return nil }()
		sx := func() any { if (sXloc == nil) { return -1 }; return xaBeX64OpXmmId(sXloc) }()
		dx := xaBeX64OpXmmId(d0Xloc)
		f64P := (alEqual(alStr(d0Ty), "f64") && ((k == 0) || (k == 1)))
		if (alTruthy(f64P) && (k == 0) && (sx >= 0)) {
			return xaBeX64StoreXmm(d0Xloc, sx, fr, st)
		} else if (alTruthy(f64P) &&
			pairp(sXloc) &&
			(alEq(alHead(sXloc), alSym("mem")) || alEq(alHead(sXloc), alSym("mem-simd"))) &&
			numberp(alTail(sXloc)) &&
			(dx >= 0)) {
			return xaBeX64Emit([]any{95, dx, 5, alWrap((alTail(sXloc) + alWrap((k * 8))))}, st)
		} else if (alTruthy(f64P) &&
			pairp(sXloc) &&
			(alEq(alHead(sXloc), alSym("mem")) || alEq(alHead(sXloc), alSym("mem-simd"))) &&
			numberp(alTail(sXloc)) &&
			alTruthy(xaBeX64XmmFreeP(fr, 15))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{95, 15, 5, alWrap((alTail(sXloc) + alWrap((k * 8))))}, __th_1)
			return xaBeX64StoreXmm(d0Xloc, 15, fr, __th_2)
		} else if (alTruthy(f64P) && (k == 1) && (sx >= 0) && (dx < 0) && alTruthy(xaBeX64XmmFreeP(fr, 15))) {
			__th_1 := st
			__th_2 := xaBeX64Emit([]any{152, 15, sx}, __th_1)
			__th_3 := xaBeX64Emit([]any{102, 15, 15}, __th_2)
			return xaBeX64StoreXmm(d0Xloc, 15, fr, __th_3)
		} else {
			return xaBeX64EmitVExtractMem(srcOp, k, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, dataMap, st)
		}
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// `h` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
func xaBeX64LowerInstOpH(ins any, ipos any, airFn any, ctx any, st any, opstr any, c0 any, c2 any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any, hasD0 any, d0 any, d0Ty any, d0Xloc any) any {
	if alEqual(opstr, "h.const") {
		return xaBeX64StoreConstXloc(d0Xloc, alHead(args), true, dataMap, st)
	} else if alEqual(opstr, "h.refine") {
		return xaBeX64MoveOpToXloc(d0Xloc, alHead(args), locMap, vmap, fr, nil, dataMap, st)
	} else if alEqual(opstr, "h.clo.new") {
		return xaBeX64EmitCloNew(d0Xloc, args, alVecRef(ctx, 0), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "h.mv.call") {
		return xaBeX64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st)
	} else if alEqual(opstr, "h.arena.enter") {
		return xaBeX64Emit([]any{9, "rt_arena_enter"}, st)
	} else if alEqual(opstr, "h.arena.exit") {
		return xaBeX64EmitArenaExit(dsts, args, ipos, alVecRef(ctx, 5), locMap, vmap, fr, dataMap, st)
	} else if alEqual(opstr, "h.catch.enter") {
		return xaBeX64EmitCatchEnter(args, alVecRef(ctx, 6), alVecRef(ctx, 7), st)
	} else if alEqual(opstr, "h.catch.exit") {
		__th_1 := st
		__th_2 := xaBeX64Emit([]any{70, 11, 208}, __th_1)
		__th_3 := xaBeX64Emit([]any{2, 11, 11, 0}, __th_2)
		__th_4 := xaBeX64Emit([]any{71, 208, 11}, __th_3)
		return xaBeX64Emit([]any{163, 11, 11}, __th_4)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// Emit zero-scrubs for caller-saved MV regs rcx(1)/rdx(2)/r8(8) not holding any live handler param in `xlocs`.
func xaBeX64ScrubUnusedMvRegs(xlocs any, lives any, mask any, st any) any {
	if (xlocs == nil) {
		st1 := func() any { if ((mask & 2) == 0) { return xaBeX64Emit([]any{163, 1, 1}, st) }; return st }()
		st2 := func() any { if ((mask & 4) == 0) { return xaBeX64Emit([]any{163, 2, 2}, st1) }; return st1 }()
		if ((mask & 256) == 0) {
			return xaBeX64Emit([]any{163, 8, 8}, st2)
		} else {
			return st2
		}
	} else {
		g := func() any { if alTruthy(alHead(lives)) { return xaBeX64OpGprId(alHead(xlocs)) }; return -1 }()
		return xaBeX64ScrubUnusedMvRegs(
			alTail(xlocs),
			alTail(lives),
			func() any { if (g >= 0) { return (mask | alWrap(alShl(1, g))) }; return mask }(),
			st,
		)
	}
}

// `c` dispatch arm extracted from `xa-be-x64-lower-inst-op` (argument setup, call, results; see
// `xa-be-x64-lower-inst-op-c` for the cold-block save plan around it).
func xaBeX64LowerCallOp(ins any, ctx any, st any, opstr any, args any, dsts any, dataMap any, locMap any, vmap any, fr any, valtbl any) any {
	rdsts := xaBeX64MvLiveDsts(dsts, alVecRef(ctx, 8))
	if (alEqual(opstr, "call") || alEqual(opstr, "call.u")) {
		cname := xaAirVCalleeName(args)
		flbl := xaBeX64FnLbl(cname, alVecRef(ctx, 0))
		exactP := ((xaListLen(rdsts) > 1) && (!(xaAirVGetAttr(xaAirInstAttrs(ins), "mv-exact") == nil)))
		st0 := func() any { if ((xaListLen(rdsts) > 1) && (!alTruthy(exactP))) { return xaBeX64Emit([]any{150, 224, 0}, st) }; return st }()
		st1 := func() any {
			__th_1 := st0
			__th_2 := xaBeX64EmitFixedArgsSetup(alTail(args), nil, valtbl, locMap, vmap, fr, dataMap, __th_1)
			return xaBeX64Emit([]any{9, flbl}, __th_2)
		}()
		if alTruthy(exactP) {
			return xaBeX64EmitRecvExact(rdsts, locMap, vmap, fr, st1)
		} else {
			return xaBeX64MvPostClear(dsts, rdsts, xaBeX64EmitRecvResults(rdsts, locMap, vmap, fr, st1))
		}
	} else if alEqual(opstr, "call.rt") {
		td := func() any { if (alLen(ctx) > 13) { return alVecRef(ctx, 13) }; return nil }()
		flm := alVecRef(ctx, 0)
		acrMode := alOr(
			xaCmodAcrPreemptP(nth(2, st)),
			func() any {
				return (mapp(flm) && (alHas(flm, "__acr_b_self") || alHas(flm, "rt_acr_gc_run")))
			},
		)
		a1 := func() any { if ((td == nil) && (!alTruthy(acrMode)) && alEqual(xaAirVCalleeName(args), "rt_b_sys_time_ns")) { return alCons([]any{alSym("imm-sym"), "rt_x64_sys_time_ns"}, alTail(args)) }; return args }()
		return xaBeX64MvPostClear(
			dsts,
			rdsts,
			xaBeX64EmitCallRt(rdsts, a1, locMap, vmap, fr, valtbl, dataMap, st),
		)
	} else if alEqual(opstr, "call.ext") {
		td := func() any { if (alLen(ctx) > 13) { return alVecRef(ctx, 13) }; return nil }()
		return xaBeX64EmitCallExtTd(dsts, args, locMap, vmap, fr, valtbl, dataMap, td, st)
	} else if alEqual(opstr, "call.ext.raw") {
		td := func() any { if (alLen(ctx) > 13) { return alVecRef(ctx, 13) }; return nil }()
		return xaBeX64EmitCallExtRawTd(dsts, args, locMap, vmap, fr, valtbl, dataMap, td, st)
	} else if alEqual(opstr, "call.clo") {
		return xaBeX64MvPostClear(
			dsts,
			rdsts,
			func() any { if alTruthy(xaAirVHasAttrP(xaAirInstAttrs(ins), "raw-direct")) { return xaBeX64EmitCallCloRaw(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st) }; return xaBeX64EmitCallClo(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st) }(),
		)
	} else {
		panic(alCat("Unsupported AIR-L instruction in xa_be_x64: ", opstr))
	}
}

// Count 64-bit integer multiply nodes in Mode-4 prep DAG `tdag` (`0..n-1`).
func xaBeX64LfPrepMulCnt(tdag any, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		nd := alVecRef(tdag, i)
		return xaBeX64LfPrepMulCnt(
			tdag,
			alWrap((i + 1)),
			n,
			func() any { if (alEq(alHead(nd), alSym("bin")) && alEq(nth(1, nd), alSym("mul"))) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Prepend 4 forward scalar lanes loading `[base + u-idx + disp + 8*j]` followed by `lane0` onto reversed `acc`.
// local
func xaBeX64LfSc32Lanes(dst any, base any, uIdx any, disp any, lane0 any, j int64, acc any) any {
	if (j >= 4) {
		return acc
	} else {
		return xaBeX64LfSc32Lanes(
			dst,
			base,
			uIdx,
			disp,
			lane0,
			alWrap((j + 1)),
			xaRevPrepend(lane0, alCons([]any{187, dst, base, uIdx, (disp + alWrap((8 * j)))}, acc)),
		)
	}
}

// Build a 4x-unrolled scalar untagged byte-index IV loop for Mode-4 serial-mul folds whose prep DAG has <= 2 muls.
// Runs at the exact serial fold latency floor without 256-bit cross-domain extract or per-lane `sar` overhead.
func xaBeX64LfBuildSc32(lh any, lf any, uIdx any, exitLive any, origRev any, cmod any) any {
	kind := nth(0, lf)
	cnt := nth(1, lf)
	lim := nth(2, lf)
	idxR := nth(3, lf)
	step := nth(4, lf)
	base := nth(5, lf)
	disp := nth(6, lf)
	dst := nth(15, lf)
	lane0 := nth(16, lf)
	jlrP := alEq(kind, alSym("jl-r"))
	al := xaBeX64AvxAllocLbls(func() any { if alTruthy(jlrP) { return 3 }; return 1 }(), cmod, nil)
	ls := alHead(al)
	cm1 := alTail(al)
	lLp := nth(0, ls)
	lOrig := func() any { if alTruthy(jlrP) { return nth(1, ls) }; return nil }()
	lDone := func() any { if alTruthy(jlrP) { return nth(2, ls) }; return nil }()
	p0 := []any{[]any{0, lh}}
	p1 := func() any { if alTruthy(jlrP) { return alCons([]any{5, "o", lOrig}, alCons([]any{11, uIdx, step}, alCons([]any{1, uIdx, lim}, p0))) }; return p0 }()
	p2 := func() any { if (step == 256) { return alCons([]any{36, uIdx, 3}, alCons([]any{1, uIdx, cnt}, p1)) }; return alCons([]any{1, uIdx, cnt}, p1) }()
	b0 := alCons([]any{0, lLp}, alCons([]any{191}, p2))
	b1 := xaBeX64LfSc32Lanes(dst, base, uIdx, disp, lane0, 0, b0)
	b2 := alCons([]any{5, "l", lLp}, alCons(func() any { if alTruthy(jlrP) { return []any{22, cnt, lim} }; return []any{10, cnt, lim} }(), alCons([]any{11, cnt, step}, alCons([]any{11, uIdx, 32}, b1))))
	e1 := func() any { if ((idxR >= 0) && (step == 256) && (!((exitLive & alWrap(alShl(1, idxR))) == 0))) { return alCons([]any{36, idxR, 3}, alCons([]any{1, idxR, cnt}, b2)) }; return b2 }()
	if (!alTruthy(jlrP)) {
		return alCons(reverse(e1), cm1)
	} else {
		sc := alCons([]any{0, lOrig}, xaAppendFast(xaBeX64AvxRetargetSc(origRev, lOrig), []any{[]any{0, lDone}}))
		return alCons(xaRevPrepend(alCons([]any{7, lDone}, e1), sc), cm1)
	}
}

// Collect extra invariant operands and mask flags (`oy` for `not`, `zy` for `neg`) needed by Mode-5 `fops`.
// Returns `(list extra-invs need-oy need-zy)` or nil if any op in `fops` is unsupported by 256-bit AVX-512VL+DQ.
// local
func xaBeX64St512ScanFops(fops any, ex any, oy any, zy any) any {
	if (fops == nil) {
		return []any{reverse(ex), oy, zy}
	} else {
		f := alHead(fops)
		op := nth(0, f)
		arg := nth(1, f)
		if alEq(op, alSym("not")) {
			return xaBeX64St512ScanFops(alTail(fops), ex, true, zy)
		} else if alEq(op, alSym("neg")) {
			return xaBeX64St512ScanFops(alTail(fops), ex, oy, true)
		} else if (alEq(op, alSym("shl")) || alEq(op, alSym("shr")) || alEq(op, alSym("ror"))) {
			if (numberp(arg) && (!f64p(arg)) && (arg >= 0) && (arg <= 63)) {
				return xaBeX64St512ScanFops(alTail(fops), ex, oy, zy)
			} else {
				return nil
			}
		} else if (alEq(op, alSym("add")) ||
			alEq(op, alSym("sub")) ||
			alEq(op, alSym("xor")) ||
			alEq(op, alSym("and")) ||
			alEq(op, alSym("or")) ||
			alEq(op, alSym("mul"))) {
			if alEq(arg, alSym("k")) {
				return xaBeX64St512ScanFops(alTail(fops), ex, oy, zy)
			} else if (pairp(arg) && (alEq(alHead(arg), alSym("reg")) || alEq(alHead(arg), alSym("imm")))) {
				return xaBeX64St512ScanFops(
					alTail(fops),
					func() any { if alTruthy(member(arg, ex)) { return ex }; return alCons(arg, ex) }(),
					oy,
					zy,
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Emit a single 256-bit AVX-512VL+DQ binary op (`add/sub/xor/and/or` or `mul` via `op 264 vpmullq`).
// local
func xaBeX64St512Bin(op any, d any, s1 any, s2 any) any {
	if alEq(op, alSym("mul")) {
		return []any{264, d, s1, s2}
	} else {
		return xaBeX64AvxV256Bin(op, d, s1, s2)
	}
}

// Decrement remaining use count of `cid` in Mode-5 AVX-512VL+DQ DAG emission, returning `(cons rem1 free1)`.
// local
func xaBeX64St512Dec(cid any, keepY any, tdag any, rem any, loc any, free any) any {
	r1 := alWrap((alVecRef(rem, cid) - 1))
	rem1 := i64VecSet(rem, cid, r1)
	tag := alHead(alVecRef(tdag, cid))
	if ((!(alEq(tag, alSym("inv")))) &&
		(!(alEq(tag, alSym("iv")))) &&
		(!(alEq(tag, alSym("acc")))) &&
		(r1 == 0) &&
		(!(alVecRef(loc, cid) == keepY))) {
		return alCons(rem1, alCons(alVecRef(loc, cid), free))
	} else {
		return alCons(rem1, free)
	}
}

// True when DAG node `cid` is a non-pinned temp whose last remaining use is the current op.
// local
func xaBeX64St512DiesP(cid any, tdag any, rem any) any {
	tag := alHead(alVecRef(tdag, cid))
	return ((!(alEq(tag, alSym("inv")))) &&
		(!(alEq(tag, alSym("iv")))) &&
		(!(alEq(tag, alSym("acc")))) &&
		(alVecRef(rem, cid) == 1))
}

// Emit 256-bit AVX-512VL+DQ prep DAG nodes `i..n-1` (`vpmullq` for `mul`, `vprolq` for `ror`), or nil on exhaustion.
// local
func xaBeX64St512Dag(i int64, n int64, tdag any, rem any, loc any, invYs any, oy int64, zy int64, free any, acc any) any {
	if (i >= n) {
		return []any{loc, free, acc}
	} else {
		nd := alVecRef(tdag, i)
		tag := alHead(nd)
		if alEq(tag, alSym("inv")) {
			return xaBeX64St512Dag(
				alWrap((i + 1)),
				n,
				tdag,
				rem,
				i64VecSet(loc, i, alVecRef(invYs, nth(1, nd))),
				invYs,
				oy,
				zy,
				free,
				acc,
			)
		} else if alEq(tag, alSym("un")) {
			op := nth(1, nd)
			a := nth(2, nd)
			ra := alVecRef(loc, a)
			ru := xaBeX64St512DiesP(a, tdag, rem)
			if ((!alTruthy(ru)) && (free == nil)) {
				return nil
			} else {
				d := func() any { if alTruthy(ru) { return ra }; return alHead(free) }()
				f1 := func() any { if alTruthy(ru) { return free }; return alTail(free) }()
				ins := func() any { if alEq(op, alSym("not")) { return []any{113, d, ra, oy} }; return []any{249, d, zy, ra} }()
				dr := xaBeX64St512Dec(a, d, tdag, rem, loc, f1)
				return xaBeX64St512Dag(
					alWrap((i + 1)),
					n,
					tdag,
					alHead(dr),
					i64VecSet(loc, i, d),
					invYs,
					oy,
					zy,
					alTail(dr),
					alCons(ins, acc),
				)
			}
		} else if alEq(tag, alSym("sh")) {
			op := nth(1, nd)
			a := nth(2, nd)
			k := nth(3, nd)
			ra := alVecRef(loc, a)
			ru := xaBeX64St512DiesP(a, tdag, rem)
			if ((k < 0) || (k > 63) || ((!alTruthy(ru)) && (free == nil))) {
				return nil
			} else {
				d := func() any { if alTruthy(ru) { return ra }; return alHead(free) }()
				f1 := func() any { if alTruthy(ru) { return free }; return alTail(free) }()
				a1 := func() any {
					if (alEq(op, alSym("ror")) && (k == 0)) {
						if (d == ra) {
							return acc
						} else {
							return alCons([]any{174, d, ra, ra}, acc)
						}
					} else if alEq(op, alSym("ror")) {
						return alCons([]any{265, d, ra, alWrap((64 - k))}, acc)
					} else if alEq(op, alSym("shr")) {
						return alCons([]any{253, d, ra, k}, acc)
					} else {
						return alCons([]any{254, d, ra, k}, acc)
					}
				}()
				dr := xaBeX64St512Dec(a, d, tdag, rem, loc, f1)
				return xaBeX64St512Dag(
					alWrap((i + 1)),
					n,
					tdag,
					alHead(dr),
					i64VecSet(loc, i, d),
					invYs,
					oy,
					zy,
					alTail(dr),
					a1,
				)
			}
		} else if alEq(tag, alSym("bin")) {
			op := nth(1, nd)
			a := nth(2, nd)
			b := nth(3, nd)
			ra := alVecRef(loc, a)
			rb := alVecRef(loc, b)
			raOk := xaBeX64St512DiesP(a, tdag, rem)
			rbOk := alAnd((!alTruthy(raOk)), func() any { return xaBeX64St512DiesP(b, tdag, rem) })
			ru := alOr(raOk, func() any { return rbOk })
			if ((!alTruthy(ru)) && (free == nil)) {
				return nil
			} else {
				d := func() any {
					if alTruthy(raOk) {
						return ra
					} else if alTruthy(rbOk) {
						return rb
					} else {
						return alHead(free)
					}
				}()
				f1 := func() any { if alTruthy(ru) { return free }; return alTail(free) }()
				a1 := alCons(xaBeX64St512Bin(op, d, ra, rb), acc)
				d1 := xaBeX64St512Dec(a, d, tdag, rem, loc, f1)
				d2 := xaBeX64St512Dec(b, d, tdag, alHead(d1), loc, alTail(d1))
				return xaBeX64St512Dag(
					alWrap((i + 1)),
					n,
					tdag,
					alHead(d2),
					i64VecSet(loc, i, d),
					invYs,
					oy,
					zy,
					alTail(d2),
					a1,
				)
			}
		} else {
			return nil
		}
	}
}

// Emit 256-bit AVX-512VL+DQ fold ops `fops` updating 4-lane accumulator `ymm-v` from `res-y`, onto reversed `acc`.
// local
func xaBeX64St512Fops(fops any, ymmV int64, resY int64, oy int64, zy int64, fm any, acc any) any {
	if (fops == nil) {
		return acc
	} else {
		f := alHead(fops)
		op := nth(0, f)
		arg := nth(1, f)
		a1 := func() any {
			if alEq(op, alSym("not")) {
				return alCons([]any{113, ymmV, ymmV, oy}, acc)
			} else if alEq(op, alSym("neg")) {
				return alCons([]any{249, ymmV, zy, ymmV}, acc)
			} else if alEq(op, alSym("shl")) {
				return alCons([]any{254, ymmV, ymmV, arg}, acc)
			} else if alEq(op, alSym("shr")) {
				return alCons([]any{253, ymmV, ymmV, arg}, acc)
			} else if alEq(op, alSym("ror")) {
				if (arg == 0) {
					return acc
				} else {
					return alCons([]any{265, ymmV, ymmV, alWrap((64 - arg))}, acc)
				}
			} else if alEq(arg, alSym("k")) {
				return alCons(xaBeX64St512Bin(op, ymmV, ymmV, resY), acc)
			} else {
				return alCons(xaBeX64St512Bin(op, ymmV, ymmV, alGet(fm, arg)), acc)
			}
		}()
		return xaBeX64St512Fops(alTail(fops), ymmV, resY, oy, zy, fm, a1)
	}
}

// Assign sequential YMM registers starting at `y` to `ex` invariants, returning `(list fm-map emit-acc next-y)`.
// local
func xaBeX64St512BcastEx(ex any, y int64, tmp any, fm any, acc any) any {
	if (ex == nil) {
		return []any{fm, acc, y}
	} else {
		ic := alHead(ex)
		a1 := func() any { if alEq(alHead(ic), alSym("reg")) { return alCons([]any{256, y, y}, alCons([]any{259, y, alTail(ic)}, acc)) }; return alCons([]any{256, y, y}, alCons([]any{259, y, tmp}, alCons([]any{4, tmp, alTail(ic)}, acc))) }()
		return xaBeX64St512BcastEx(alTail(ex), alWrap((y + 1)), tmp, alPut(fm, ic, y), a1)
	}
}

// Emit `ns` 32-byte stripes of pure 256-bit AVX-512VL+DQ prep + fold onto reversed `acc`.
// local
func xaBeX64St512Stripes(base any, uIdx any, disp any, ns int64, dagRev any, ymmV int64, resY int64, oy int64, zy int64, fm any, fops any, acc any) any {
	a0 := xaAppendFast(dagRev, alCons([]any{210, 0, base, uIdx, disp, 0, 3}, acc))
	a1 := xaBeX64St512Fops(fops, ymmV, resY, oy, zy, fm, a0)
	if (ns <= 1) {
		return a1
	} else {
		return xaBeX64St512Stripes(
			base,
			uIdx,
			(disp + 32),
			alWrap((ns - 1)),
			dagRev,
			ymmV,
			resY,
			oy,
			zy,
			fm,
			fops,
			a1,
		)
	}
}

// Wrap an AVX2 Mode-5H result `pp` with an outer `rt_has_avx512vl_dq`-guarded pure 256-bit EVEX 4-lane stripe arm
// using `op 264` (`vpmullq`) and `op 265` (`vprolq`), keeping `pp` intact as the AVX2/scalar fallback.
func xaBeX64StTryAvx512(lh any, st any, exitLive any, pp any, gTmp any, uIdx any, tdag any, invs any, rtid any, u1 any, needOy0 any, needZy0 any, fops any) any {
	sf := xaBeX64St512ScanFops(fops, nil, needOy0, needZy0)
	if ((sf == nil) || (pp == nil)) {
		return pp
	} else {
		ex := nth(0, sf)
		needOy := nth(1, sf)
		needZy := nth(2, sf)
		kind := nth(0, st)
		cnt := nth(1, st)
		lim := nth(2, st)
		idxR := nth(3, st)
		copyR := nth(4, st)
		step := nth(5, st)
		tgd := nth(6, st)
		ns := nth(7, st)
		base := nth(8, st)
		disp := nth(9, st)
		vs := nth(10, st)
		limR := func() any {
			if alEq(kind, alSym("jl-r")) {
				return lim
			} else if alEq(kind, alSym("jl-m")) {
				return alTail(lim)
			} else {
				return -1
			}
		}()
		ninv := xaListLen(invs)
		nex := xaListLen(ex)
		yEx := alWrap((2 + ninv))
		yOy := alWrap((yEx + nex))
		oy := func() any { if alTruthy(needOy) { return yOy }; return -1 }()
		yZy := func() any { if alTruthy(needOy) { return alWrap((yOy + 1)) }; return yOy }()
		zy := func() any { if alTruthy(needZy) { return yZy }; return -1 }()
		ymmV := func() any { if alTruthy(needZy) { return alWrap((yZy + 1)) }; return yZy }()
		if ((ymmV > 13) || (!(alTruthy(xaBeX64I32Fits((disp + alWrap((32 * alWrap((ns - 1)))))))))) {
			return pp
		} else {
			invYs := xaAirListToVec(xaBeX64St512Seq(2, ninv, nil))
			fys := alTail(xaBeX64AvxFreeList(alWrap((ymmV + 1)), nil))
			loc0 := i64VecSet(i64VecMake(alLen(tdag), -1), 0, 0)
			dr := xaBeX64St512Dag(1, alLen(tdag), tdag, u1, loc0, invYs, oy, zy, fys, nil)
			if (dr == nil) {
				return pp
			} else {
				resY := alVecRef(nth(0, dr), rtid)
				dagRev := nth(2, dr)
				al := xaBeX64AvxAllocLbls(3, alTail(pp), nil)
				ls := alHead(al)
				cm1 := alTail(al)
				l512 := nth(0, ls)
				lAvx2 := nth(1, ls)
				lDone := nth(2, ls)
				a0 := []any{[]any{0, lh}}
				a1 := func() any {
					if alEq(kind, alSym("jl-m")) {
						return alCons([]any{5, "o", lAvx2}, alCons([]any{11, gTmp, step}, alCons([]any{5, "ge", lAvx2}, alCons([]any{22, cnt, gTmp}, alCons([]any{2, gTmp, 5, alHead(lim)}, a0)))))
					} else if alEq(kind, alSym("jl-r")) {
						return alCons([]any{5, "o", lAvx2}, alCons([]any{11, gTmp, step}, alCons([]any{1, gTmp, lim}, alCons([]any{5, "ge", lAvx2}, alCons([]any{22, cnt, lim}, a0)))))
					} else {
						return alCons([]any{5, "ge", lAvx2}, alCons([]any{10, cnt, lim}, a0))
					}
				}()
				a2 := alCons([]any{5, "l", lAvx2}, alCons([]any{10, gTmp, alWrap((4 * step))}, alCons([]any{5, "o", lAvx2}, alCons([]any{24, gTmp, cnt}, alCons(func() any {
					if alEq(kind, alSym("jl-m")) {
						return []any{2, gTmp, 5, alHead(lim)}
					} else if alEq(kind, alSym("jl-r")) {
						return []any{1, gTmp, lim}
					} else {
						return []any{4, gTmp, lim}
					}
				}(), a1)))))
				p0 := alCons([]any{5, "e", lAvx2}, alCons([]any{28, gTmp, gTmp}, alCons([]any{16, gTmp, "rt_has_avx512vl_dq"}, a2)))
				p1 := xaBeX64AvxEmitConsts(invs, 0, invYs, map[any]any{}, uIdx, p0)
				exr := xaBeX64St512BcastEx(ex, yEx, uIdx, map[any]any{}, p1)
				fm := nth(0, exr)
				p2 := xaBeX64AvxEmitV256Masks([]any{nil, nil, oy, zy, nil, nil, nil, nil, nil, nil}, nth(1, exr))
				p3 := alCons([]any{257, ymmV, ymmV, 0, 1}, alCons([]any{252, 0, 0, 1}, alCons([]any{259, 1, nth(3, vs)}, alCons([]any{259, 0, nth(2, vs)}, alCons([]any{252, ymmV, ymmV, 0}, alCons([]any{259, 0, nth(1, vs)}, alCons([]any{259, ymmV, nth(0, vs)}, p2)))))))
				p4 := func() any { if alEq(kind, alSym("jl-m")) { return alCons([]any{2, limR, 5, alHead(lim)}, p3) }; return p3 }()
				p5 := func() any { if alTruthy(tgd) { return alCons([]any{36, uIdx, 3}, alCons([]any{1, uIdx, cnt}, p4)) }; return alCons([]any{1, uIdx, cnt}, p4) }()
				b0 := alCons([]any{0, l512}, alCons([]any{191}, p5))
				b1 := xaBeX64St512Stripes(base, uIdx, disp, ns, dagRev, ymmV, resY, oy, zy, fm, fops, b0)
				b2 := alCons([]any{5, "l", l512}, alCons(func() any { if alEq(kind, alSym("jl-i")) { return []any{10, cnt, lim} }; return []any{22, cnt, limR} }(), alCons([]any{11, cnt, step}, alCons([]any{11, uIdx, alWrap((32 * ns))}, b1))))
				e0 := alCons([]any{260, nth(3, vs), 1}, alCons([]any{255, 1, 0, 238}, alCons([]any{260, nth(2, vs), 0}, alCons([]any{260, nth(1, vs), 1}, alCons([]any{255, 1, ymmV, 238}, alCons([]any{260, nth(0, vs), ymmV}, alCons([]any{258, 0, ymmV, 1}, b2)))))))
				e1 := alCons([]any{105}, e0)
				e2 := func() any { if ((copyR >= 0) && (!((exitLive & alWrap(alShl(1, copyR))) == 0))) { return alCons([]any{1, copyR, cnt}, e1) }; return e1 }()
				e3 := func() any { if ((idxR >= 0) && (!((exitLive & alWrap(alShl(1, idxR))) == 0))) { return alCons([]any{36, idxR, 3}, alCons([]any{1, idxR, cnt}, e2)) }; return e2 }()
				fb := alCons([]any{0, lAvx2}, xaAppendFast(alTail(alHead(pp)), []any{[]any{0, lDone}}))
				return alCons(xaRevPrepend(alCons([]any{7, lDone}, e3), fb), cm1)
			}
		}
	}
}

// Build sequential integer list `[start, start + cnt)` in forward order.
// local
func xaBeX64St512Seq(start int64, cnt int64, acc any) any {
	if (cnt <= 0) {
		return reverse(acc)
	} else {
		return xaBeX64St512Seq(alWrap((start + 1)), alWrap((cnt - 1)), alCons(start, acc))
	}
}

// Match 3-instruction 64-bit bit-test `(l.shr M idx) + (l.and _ 1) + (l.eq/ne _ 0)` or
// `(l.shl 1 idx) + (l.and M _) + (l.eq/ne _ 0)` into `(list cc mask-op idx-op)` for `bt r64, r64`, or nil.
func xaBeX64BtTestInfo(prev2 any, prev1 any, lastIns any, useCntM any, locMap any, vmap any, fr any) any {
	lop := alStr(xaAirInstOp(lastIns))
	p1op := alStr(xaAirInstOp(prev1))
	p2op := alStr(xaAirInstOp(prev2))
	if (!((alEqual(lop, "l.eq") || alEqual(lop, "l.ne")) &&
		alEqual(p1op, "l.and") &&
		(alEqual(p2op, "l.shr") || alEqual(p2op, "l.shl")) &&
		(!(fr == nil)))) {
		return nil
	} else {
		la := xaAirInstArgs(lastIns)
		tname := func() any {
			if (alEq(xaAirVOpTag(nth(0, la)), alSym("var")) && alEqual(nth(1, la), []any{alSym("imm-i"), 0})) {
				return xaAirVOpArg1(nth(0, la))
			} else if (alEq(xaAirVOpTag(nth(1, la)), alSym("var")) && alEqual(nth(0, la), []any{alSym("imm-i"), 0})) {
				return xaAirVOpArg1(nth(1, la))
			} else {
				return nil
			}
		}()
		p1d := xaAirInstDsts(prev1)
		p2d := xaAirInstDsts(prev2)
		if ((tname == nil) ||
			(!(alEqual(xaBeX64UseCnt(useCntM, tname), 1))) ||
			(!(pairp(p1d) &&
				(alTail(p1d) == nil) &&
				alEqual(xaAirVDstName(alHead(p1d)), tname) &&
				alTruthy(xaBeX64W64P(alStr(xaAirVParamType(alHead(p1d))))))) ||
			(!(pairp(p2d) &&
				(alTail(p2d) == nil) &&
				alTruthy(xaBeX64W64P(alStr(xaAirVParamType(alHead(p2d)))))))) {
			return nil
		} else {
			sn := xaAirVDstName(alHead(p2d))
			p1a := xaAirInstArgs(prev1)
			p2a := xaAirInstArgs(prev2)
			mi := func() any {
				if (!(alEqual(xaBeX64UseCnt(useCntM, sn), 1))) {
					return nil
				} else if (alEqual(p2op, "l.shr") &&
					((alEq(xaAirVOpTag(nth(0, p1a)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, p1a)), sn) &&
							alEqual(nth(1, p1a), []any{alSym("imm-i"), 1})) ||
						(alEq(xaAirVOpTag(nth(1, p1a)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(1, p1a)), sn) &&
							alEqual(nth(0, p1a), []any{alSym("imm-i"), 1})))) {
					return alCons(nth(0, p2a), nth(1, p2a))
				} else if (alEqual(p2op, "l.shl") &&
					alEqual(nth(0, p2a), []any{alSym("imm-i"), 1}) &&
					alEq(xaAirVOpTag(nth(0, p1a)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, p1a)), sn)) {
					return alCons(nth(1, p1a), nth(1, p2a))
				} else if (alEqual(p2op, "l.shl") &&
					alEqual(nth(0, p2a), []any{alSym("imm-i"), 1}) &&
					alEq(xaAirVOpTag(nth(1, p1a)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, p1a)), sn)) {
					return alCons(nth(0, p1a), nth(1, p2a))
				} else {
					return nil
				}
			}()
			if ((mi == nil) || (!(alEq(xaAirVOpTag(alTail(mi)), alSym("var"))))) {
				return nil
			} else {
				mop := alHead(mi)
				iop := alTail(mi)
				mg := func() any { if alEq(xaAirVOpTag(mop), alSym("var")) { return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(mop), locMap, vmap, fr)) }; return -1 }()
				ig := xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(iop), locMap, vmap, fr))
				mok := ((mg >= 0) && (!(mg == 4)) && (!(mg == 5)) && (!(mg == 11)))
				iok := ((ig >= 0) && (!(ig == 4)) && (!(ig == 5)) && (!(ig == 11)))
				if (alTruthy(mok) || alTruthy(iok)) {
					return []any{
						func() any { if alEqual(lop, "l.eq") { return "ae" }; return "b" }(),
						mop,
						iop,
						func() any { if alTruthy(mok) { return mg }; return -1 }(),
						func() any { if alTruthy(iok) { return ig }; return -1 }(),
					}
				} else {
					return nil
				}
			}
		}
	}
}

// Scan final x86-64 IR for dead callee-saved `push`/`pop` pairs in call-free, `rsp`/`rbp`-free compact leaves.
// Returns `(cons push-mask used-body-mask)` or nil when the function has calls, frame setup, or `rsp` references.
// local
func xaBeX64DeadPpScan(xs any, pmask any, umask any) any {
	if (xs == nil) {
		return alCons(pmask, umask)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 9) || (op == 59) || (op == 20) || (op == 53) || (op == 60)) {
			return nil
		} else if ((op == 18) && (nth(1, ins) == 5)) {
			return nil
		} else if ((op == 18) || (op == 19)) {
			r := nth(1, ins)
			if ((r == 3) || ((r >= 12) && (r <= 15))) {
				return xaBeX64DeadPpScan(
					alTail(xs),
					func() any { if (op == 18) { return (pmask | alWrap(alShl(1, r))) }; return pmask }(),
					umask,
				)
			} else {
				return nil
			}
		} else {
			rm := xaBeX64DeadPpRegs(ins)
			if ((rm < 0) || (!((rm & 16) == 0))) {
				return nil
			} else {
				return xaBeX64DeadPpScan(alTail(xs), pmask, (umask | rm))
			}
		}
	}
}

// Conservative bitmask of all GPRs (0..15) touched by non-push/pop instruction `ins` (`-1` if unsafe/unknown).
// Delegates to audited `xa-be-x64-lv-straight-rw-mask` plus pure control-flow, XMM-only, and CL-shift opcodes.
// local
func xaBeX64DeadPpRegs(ins any) any {
	op := alHead(ins)
	sm := xaBeX64LvStraightRwMask(ins)
	if (sm >= 0) {
		return sm
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case 0, 5, 6, 7, 21, 50, 51, 75, 105, 186, 191, 267:
			return 0
		case 17:
			if (pairp(alTail(alTail(ins))) && numberp(nth(2, ins))) {
				return alWrap(alShl(1, nth(2, ins)))
			} else {
				return -1
			}
		case 57, 58, 67:
			if (pairp(alTail(ins)) && numberp(nth(1, ins))) {
				return (2 | alWrap(alShl(1, nth(1, ins))))
			} else {
				return -1
			}
		case 82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 99, 100, 101, 102, 108, 109, 110, 112, 113, 116, 117, 118, 119, 123, 124, 125, 129, 130, 131, 133, 152, 153, 154, 155, 156, 157, 161, 162, 164, 165, 166, 167, 168, 169, 170, 172, 173, 174, 175, 176, 179, 180, 181, 184, 185, 192, 193, 194, 195, 198, 199, 200, 201, 202, 203, 204, 205, 206, 212, 213, 214, 215, 216, 249, 250, 251, 252, 253, 254, 255, 256, 257, 258, 264, 265:
			return 0
		default:
			return -1
		}
	}
}

// Filter out `(18 r)` and `(19 r)` instructions whose register bit is set in `dead-mask`.
// local
func xaBeX64DeadPpDrop(xs any, deadMask any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 18) || (op == 19)) && (!((deadMask & alWrap(alShl(1, nth(1, ins)))) == 0))) {
			return xaBeX64DeadPpDrop(alTail(xs), deadMask, acc)
		} else {
			return xaBeX64DeadPpDrop(alTail(xs), deadMask, alCons(ins, acc))
		}
	}
}

// Scan IR recording positions of all local labels `(0 L)` and collecting targets of compact conditional backward jumps (`<= 32` insts).
// local
func xaBeX64BkTgtScan(xs any, pos int64, lpos any, bkM any) any {
	if (xs == nil) {
		return bkM
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 0) {
			return xaBeX64BkTgtScan(alTail(xs), alWrap((pos + 1)), alPut(lpos, nth(1, ins), pos), bkM)
		} else if ((op == 5) || (op == 6)) {
			tgt := nth(2, ins)
			tp := func() any { if alHas(lpos, tgt) { return alGet(lpos, tgt) }; return -1 }()
			return xaBeX64BkTgtScan(
				alTail(xs),
				alWrap((pos + 1)),
				lpos,
				func() any { if ((tp >= 0) && (alWrap((pos - tp)) <= 32)) { return alPut(bkM, tgt, true) }; return bkM }(),
			)
		} else {
			return xaBeX64BkTgtScan(alTail(xs), alWrap((pos + 1)), lpos, bkM)
		}
	}
}

// Collect single-mov trampoline stubs `(0 L_stub) (1 d s) (7|8 L_join)` preceded by a non-fallthrough terminator
// (`7|8|21`, never `75` `pause` which falls through) and not self-looping (`L_stub != L_join`).
// local
func xaBeX64TmScan(xs any, prevTerm any, m any) any {
	if ((xs == nil) || (alTail(xs) == nil) || (alTail(alTail(xs)) == nil)) {
		return m
	} else if (alTruthy(prevTerm) &&
		(alHead(nth(0, xs)) == 0) &&
		numberp(nth(1, nth(0, xs))) &&
		(alHead(nth(1, xs)) == 1) &&
		((alHead(nth(2, xs)) == 7) || (alHead(nth(2, xs)) == 8)) &&
		numberp(nth(1, nth(2, xs))) &&
		(!(alEqual(nth(1, nth(0, xs)), nth(1, nth(2, xs))))) &&
		(!(alHas(m, nth(1, nth(2, xs)))))) {
		return xaBeX64TmScan(
			alTail(alTail(alTail(xs))),
			true,
			alPut(m, nth(1, nth(2, xs)), []any{nth(1, nth(0, xs)), nth(1, nth(1, xs)), nth(2, nth(1, xs))}),
		)
	} else {
		op := alHead(alHead(xs))
		return xaBeX64TmScan(alTail(xs), ((op == 7) || (op == 8) || (op == 21)), m)
	}
}

// Find all `(L_stub -> t)` entries in `tm-m` whose target `L_join` is immediately preceded by identical `(1 d s)`,
// and hoist `(0 L_stub)` right before that `(1 d s)` while dropping the dead stub `(0 L_stub) (1 d s) (7|8 L_join)`.
// local
func xaBeX64TmFindHits(xs any, tmM any, hits any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return hits
	} else if ((alHead(nth(0, xs)) == 1) && (alHead(nth(1, xs)) == 0) && alHas(tmM, nth(1, nth(1, xs)))) {
		e := alGet(tmM, nth(1, nth(1, xs)))
		if ((nth(1, nth(0, xs)) == nth(1, e)) && (nth(2, nth(0, xs)) == nth(2, e))) {
			return xaBeX64TmFindHits(alTail(xs), tmM, alPut(hits, nth(1, nth(1, xs)), nth(0, e)))
		} else {
			return xaBeX64TmFindHits(alTail(xs), tmM, hits)
		}
	} else {
		return xaBeX64TmFindHits(alTail(xs), tmM, hits)
	}
}

// Rewrite IR applying `hits` (`{L_join -> L_stub}`): hoist `(0 L_stub)` before `(1 d s) (0 L_join)` and drop the stub.
// local
func xaBeX64TmApply(xs any, hits any, dropM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if ((alHead(alHead(xs)) == 0) &&
		alHas(dropM, nth(1, alHead(xs))) &&
		pairp(alTail(xs)) &&
		pairp(alTail(alTail(xs)))) {
		return xaBeX64TmApply(alTail(alTail(alTail(xs))), hits, dropM, acc)
	} else if ((alHead(alHead(xs)) == 1) &&
		pairp(alTail(xs)) &&
		(alHead(alHead(alTail(xs))) == 0) &&
		alHas(hits, nth(1, alHead(alTail(xs))))) {
		return xaBeX64TmApply(
			alTail(xs),
			hits,
			dropM,
			alCons(alHead(xs), alCons([]any{0, alGet(hits, nth(1, alHead(alTail(xs))))}, acc)),
		)
	} else {
		return xaBeX64TmApply(alTail(xs), hits, dropM, alCons(alHead(xs), acc))
	}
}

// Invert `{L_join -> L_stub}` into `{L_stub -> t}` set for stub dropping.
// local
func xaBeX64TmDropSet(ks any, hits any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaBeX64TmDropSet(alTail(ks), hits, alPut(m, alGet(hits, alHead(ks)), true))
	}
}

// Tail-merge single-copy trampolines `(0 L_stub) (1 d s) (7 L_join)` into identical `(1 d s) (0 L_join)` fallthroughs.
func xaBeX64TailMergeMovTramp(ir any) any {
	tmM := xaBeX64TmScan(ir, nil, map[any]any{})
	if (alLen(tmM) == 0) {
		return ir
	} else {
		hits := xaBeX64TmFindHits(ir, tmM, map[any]any{})
		if (alLen(hits) == 0) {
			return ir
		} else {
			return xaBeX64TmApply(ir, hits, xaBeX64TmDropSet(mapKeys(hits), hits, map[any]any{}), nil)
		}
	}
}

// Insert `(51)` (`align16`) right before any unaligned compact backward-jump target label in `bk-m`.
// local
func xaBeX64AlignBkLoop(xs any, bkM any, prevAl any, acc any, chg any) any {
	if (xs == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		isAl := ((op == 50) || (op == 51) || (op == 191) || (op == 267))
		if ((op == 0) && (!alTruthy(prevAl)) && alHas(bkM, nth(1, ins))) {
			return xaBeX64AlignBkLoop(alTail(xs), bkM, true, alCons(ins, alCons([]any{51}, acc)), true)
		} else {
			return xaBeX64AlignBkLoop(alTail(xs), bkM, isAl, alCons(ins, acc), chg)
		}
	}
}

// Extract a compact loop-latch body (`<= 6` non-call insts ending in `(5|6 cc L1) (7|8 L2)`) from `xs`, skipping
// intermediate local labels `(0 L)` (never copied into duplicated sites), or nil.
// local
func xaBeX64TdlBody(xs any, cnt int64, acc any) any {
	if ((xs == nil) || (cnt > 6)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 0) && numberp(nth(1, ins))) {
			return xaBeX64TdlBody(alTail(xs), cnt, acc)
		} else if ((op == 0) ||
			(op == 20) ||
			(op == 50) ||
			(op == 51) ||
			(op == 191) ||
			(op == 267) ||
			(op == 75) ||
			(op == 21)) {
			return nil
		} else if ((op == 5) || (op == 6)) {
			if (pairp(alTail(xs)) && ((alHead(alHead(alTail(xs))) == 7) || (alHead(alHead(alTail(xs))) == 8))) {
				return reverse(alCons(alHead(alTail(xs)), alCons(ins, acc)))
			} else {
				return nil
			}
		} else if ((op == 7) || (op == 8)) {
			return nil
		} else {
			return xaBeX64TdlBody(alTail(xs), alWrap((cnt + 1)), alCons(ins, acc))
		}
	}
}

// Collect map `{L_latch -> body-list}` for compact loop latches whose backedge targets an earlier label in `lpos`.
// local
func xaBeX64TdlScan(xs any, pos int64, lpos any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((op == 0) && numberp(nth(1, ins))) {
			lbl := nth(1, ins)
			lpos1 := alPut(lpos, lbl, pos)
			bd := xaBeX64TdlBody(alTail(xs), 0, nil)
			ok := alAnd(
				(!(bd == nil)),
				func() any {
					return func() any {
						rev := reverse(bd)
						jcc := alHead(alTail(rev))
						tgt := nth(2, jcc)
						return (alHas(lpos1, tgt) && (alGet(lpos1, tgt) <= pos))
					}()
				},
			)
			return xaBeX64TdlScan(
				alTail(xs),
				alWrap((pos + 1)),
				lpos1,
				func() any { if alTruthy(ok) { return alPut(m, lbl, bd) }; return m }(),
			)
		} else {
			return xaBeX64TdlScan(alTail(xs), alWrap((pos + 1)), lpos, m)
		}
	}
}

// Count unconditional jumps `(7|8 L)` targeting each latch in `tdl-m`.
// local
func xaBeX64TdlJcnt(xs any, tdlM any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 7) || (op == 8)) && alHas(tdlM, nth(1, ins))) {
			l := nth(1, ins)
			return xaBeX64TdlJcnt(
				alTail(xs),
				tdlM,
				alPut(cm, l, alWrap((func() any { if alHas(cm, l) { return alGet(cm, l) }; return 0 }() + 1))),
			)
		} else {
			return xaBeX64TdlJcnt(alTail(xs), tdlM, cm)
		}
	}
}

// Replace `(7|8 L)` with the compact latch body whenever `L` has `<= 4` unconditional jump sites.
// local
func xaBeX64TdlApply(xs any, tdlM any, cm any, acc any, chg any) any {
	if (xs == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 7) || (op == 8)) && alHas(tdlM, nth(1, ins)) && (alGet(cm, nth(1, ins)) <= 4)) {
			return xaBeX64TdlApply(alTail(xs), tdlM, cm, xaRevPrepend(alGet(tdlM, nth(1, ins)), acc), true)
		} else {
			return xaBeX64TdlApply(alTail(xs), tdlM, cm, alCons(ins, acc), chg)
		}
	}
}

// Tail-duplicate compact loop latches (`<= 6` insts) into unconditional `jmp L_latch` sites (`<= 4` copies per latch).
// local
func xaBeX64TailDupLatch(ir any) any {
	tdlM := xaBeX64TdlScan(ir, 0, map[any]any{}, map[any]any{})
	if (alLen(tdlM) == 0) {
		return ir
	} else {
		cm := xaBeX64TdlJcnt(ir, tdlM, map[any]any{})
		out := xaBeX64TdlApply(ir, tdlM, cm, nil, nil)
		if (out == nil) {
			return ir
		} else {
			return out
		}
	}
}

// Align compact conditional backward-jump loop headers (`<= 32` insts) to 16B and tail-dup compact latches in noguard leaves.
func xaBeX64AlignBackedgeLoops(ir0 any) any {
	ir := xaBeX64TailDupLatch(ir0)
	bkM := xaBeX64BkTgtScan(ir, 0, map[any]any{}, map[any]any{})
	if (alLen(bkM) == 0) {
		return ir
	} else {
		out := xaBeX64AlignBkLoop(ir, bkM, true, nil, nil)
		if (out == nil) {
			return ir
		} else {
			return out
		}
	}
}

// True when no block in `blks[i..n)` is a `loop-header`, `handler`, or ends in `switch`.
// local
func xaBeX64DagOkP(blks any, i int64, n int64) any {
	if (i >= n) {
		return true
	} else {
		b := xaAirVBlkAt(blks, i)
		at := xaAirBlkAttrs(b)
		tm := xaAirBlkTerm(b)
		if (alTruthy(xaAirVHasAttrP(at, "loop-header")) ||
			alTruthy(xaAirVHasAttrP(at, "handler")) ||
			((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch"))) {
			return nil
		} else {
			return xaBeX64DagOkP(blks, alWrap((i + 1)), n)
		}
	}
}

// Push immediate CFG successor block IDs of `targs` onto BFS queue `q` with distance `d1`.
// local
func xaBeX64BfsPush(targs any, bidx any, d1 int64, distM any, q any) any {
	if (targs == nil) {
		return alCons(distM, q)
	} else {
		a := alHead(targs)
		if (pairp(a) && alEq(xaAirVOpTag(a), alSym("blk-ref"))) {
			sid := alGet(bidx, xaAirVOpArg1(a))
			if ((!(sid == nil)) && (!(alHas(distM, sid)))) {
				return xaBeX64BfsPush(alTail(targs), bidx, d1, alPut(distM, sid, d1), alCons(sid, q))
			} else {
				return xaBeX64BfsPush(alTail(targs), bidx, d1, distM, q)
			}
		} else {
			return xaBeX64BfsPush(alTail(targs), bidx, d1, distM, q)
		}
	}
}

// Compute shortest hop distance from entry block 0 for every reachable block in `blks` (two-stack BFS queue).
// local
func xaBeX64BfsDist(blks any, bidx any, front any, back any, distM any) any {
	if (front == nil) {
		if (back == nil) {
			return distM
		} else {
			return xaBeX64BfsDist(blks, bidx, reverse(back), nil, distM)
		}
	} else {
		bid := alHead(front)
		d := alGet(distM, bid)
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, bid))
		r := func() any { if (tm == nil) { return alCons(distM, back) }; return xaBeX64BfsPush(xaAirTermArgs(tm), bidx, alWrap((d + 1)), distM, back) }()
		return xaBeX64BfsDist(blks, bidx, alTail(front), alTail(r), alHead(r))
	}
}

// Partition `ord` into shallow (`dist <= 4`), deep (`dist > 4`), and cold blocks for large loop-free classifiers.
// local
func xaBeX64DagPart(ord any, blks any, distM any, sh any, dp any, cd any) any {
	if (ord == nil) {
		return xaAppendFast(reverse(sh), xaAppendFast(reverse(dp), reverse(cd)))
	} else {
		bid := alHead(ord)
		b := xaAirVBlkAt(blks, bid)
		d := func() any { if alHas(distM, bid) { return alGet(distM, bid) }; return 99 }()
		if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "cold")) {
			return xaBeX64DagPart(alTail(ord), blks, distM, sh, dp, alCons(bid, cd))
		} else if (d <= 4) {
			return xaBeX64DagPart(alTail(ord), blks, distM, alCons(bid, sh), dp, cd)
		} else {
			return xaBeX64DagPart(alTail(ord), blks, distM, sh, alCons(bid, dp), cd)
		}
	}
}

// Reorder large loop-free `noguard` DAGs (`nb >= 80`) so shallow fast-path blocks (`dist <= 4`) sit contiguously near entry.
func xaBeX64OrderShallowDag(ord any, blks any, airFn any) any {
	nb := xaAirVNblks(blks)
	if ((nb < 80) ||
		(xaAirFnBlkidx(airFn) == nil) ||
		(!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(airFn), "noguard")))) ||
		(!(alTruthy(xaBeX64DagOkP(blks, 0, nb))))) {
		return ord
	} else {
		dm := xaBeX64BfsDist(blks, xaAirFnBlkidx(airFn), []any{0}, nil, alPut(map[any]any{}, 0, 0))
		return xaBeX64DagPart(ord, blks, dm, nil, nil, nil)
	}
}

// True when any instruction in `insts[i..n)` is a volatile memory op (`l.load.vol`, `l.store.vol`, or `"volatile"` attr).
// local
func xaBeX64BlkHasVolP(insts any, i int64, n int64) any {
	if (i >= n) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		if (alEqual(op, "l.load.vol") ||
			alEqual(op, "l.store.vol") ||
			alTruthy(xaAirVHasAttrP(xaAirInstAttrs(ins), "volatile"))) {
			return true
		} else {
			return xaBeX64BlkHasVolP(insts, alWrap((i + 1)), n)
		}
	}
}

// True when any block in `blks[i..n)` contains a volatile MMIO load or store (disables MIR store-to-load forwarding).
func xaBeX64FnHasVolP(blks any, i int64, n int64) any {
	if (i >= n) {
		return nil
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, i))
		if alTruthy(xaBeX64BlkHasVolP(insts, 0, xaAirVNinsts(insts))) {
			return true
		} else {
			return xaBeX64FnHasVolP(blks, alWrap((i + 1)), n)
		}
	}
}

// Strip dead callee-saved `push`/`pop` pairs left behind after post-compact peephole optimization in call-free leaves.
func xaBeX64StripDeadPushPop(ir any) any {
	sc := xaBeX64DeadPpScan(ir, 0, 0)
	if (sc == nil) {
		return ir
	} else {
		dead := (alHead(sc) & (alTail(sc) ^ -1))
		if (dead == 0) {
			return ir
		} else {
			return xaBeX64DeadPpDrop(ir, dead, nil)
		}
	}
}

// Lower a fused 3-instruction 64-bit bit-test + `br` directly into x86-64 `bt r64, r64` + `jb`/`jae`.
func xaBeX64LowerFusedBtBr(bid any, prev2 any, prev1 any, lastIns any, term any, nextBid any, airFn any, ctx any, st any) any {
	targs := xaAirTermArgs(term)
	cname := xaAirVOpArg1(alHead(targs))
	tbref := xaBeX64BrefSubst(cname, 1, nth(1, targs))
	fbref := xaBeX64BrefSubst(cname, 0, nth(2, targs))
	dataMap := alAt(ctx, 1)
	locMap := alAt(ctx, 2)
	vmap := alAt(ctx, 3)
	fr := alAt(ctx, 4)
	info := xaBeX64BtTestInfo(prev2, prev1, lastIns, alAt(ctx, 8), locMap, vmap, fr)
	cc := nth(0, info)
	mop := nth(1, info)
	iop := nth(2, info)
	mg := nth(3, info)
	ig := nth(4, info)
	st1 := func() any {
		if ((mg >= 0) && (ig >= 0)) {
			return xaBeX64Emit([]any{263, mg, ig}, st)
		} else if (mg >= 0) {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(iop, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{263, mg, 11}, __th_2)
		} else {
			__th_1 := st
			__th_2 := xaBeX64LoadOpGpr(mop, 11, locMap, vmap, fr, nil, dataMap, __th_1)
			return xaBeX64Emit([]any{263, 11, ig}, __th_2)
		}
	}()
	return xaBeX64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st1)
}

// Lower `(trap (sym user) arg...)`: 1-arg calls register-passing `rt_err_val(rdi=v)`, others stage argv for `rt_b_error`.
func xaBeX64LowerTermTrapUser(targs any, airFn any, locMap any, vmap any, fr any, dataMap any, st any) any {
	argc := xaListLen(targs)
	nilGcP := alAnd(
		(argc > 0),
		func() any {
			return alAnd(
				xaBeX64FrCountedP(fr),
				func() any {
					return alAnd(
						xaCmodO2P(nth(2, st)),
						func() any {
							return alAnd(
								(xaBeX64FrNTot(fr) <= 50),
								func() any {
									return func() any {
										fblks := xaAirFnBlocks(airFn)
										return (!(alTruthy(xaAirRaBlocksHaveHandlerP(fblks, 0, xaAirVNblks(fblks)))))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
	if (argc == 1) {
		st1 := xaBeX64LoadOpGpr(alHead(targs), 7, locMap, vmap, fr, true, dataMap, st)
		st2 := func() any { if alTruthy(nilGcP) { return xaBeX64EmitNilGcRange(xaListLen(xaBeX64FrSavedRoots(fr)), xaBeX64FrNTot(fr), st1) }; return st1 }()
		return xaBeX64EmitTrapCall("rt_err_val", fr, st2)
	} else {
		st1 := xaBeX64StageArgvLoop(targs, 0, argc, fr, locMap, vmap, dataMap, st)
		st2 := func() any { if alTruthy(nilGcP) { return xaBeX64EmitNilGcRange(xaListLen(xaBeX64FrSavedRoots(fr)), xaBeX64FrStageStart(fr), st1) }; return st1 }()
		__th_1 := st2
		__th_2 := xaBeX64Emit([]any{4, 7, argc}, __th_1)
		__th_3 := xaBeX64Emit(
			func() any { if (argc == 0) { return []any{4, 6, 0} }; return []any{14, 6, 5, xaBeX64StageArgvOff(fr, argc)} }(),
			__th_2,
		)
		return xaBeX64EmitTrapCall("rt_b_error", fr, __th_3)
	}
}

// Build static Alien string object IR `(align8; label lbl; quad-data hdr; quad-data n; ascii s; zero-bytes pad)` for JIT stubs.
// local
func xaBeX64JitBootStrIr(lbl any, s any) any {
	n := alLen(s)
	raw := (17 + n)
	p8 := xaAlign8Pad(raw)
	hdr := (((raw + p8) * 256) + 16)
	return xaNormInsts(
		[]any{
			[]any{alSym("align8")},
			[]any{alSym("label"), lbl},
			[]any{alSym("quad-data"), hdr},
			[]any{alSym("quad-data"), n},
			[]any{alSym("ascii"), s},
			[]any{alSym("zero-bytes"), (1 + p8)},
		},
	)
}

// Provide local fallback stubs for Wave S7 trap symbols missing from an older Stage-0 host's `rt_jit_symtab`.
// Returns `(list top-n udata-n local-lbls ext-tbl)` untouched when the host already exports all needed traps.
func xaBeX64JitBootTrapPatch(topN any, udataN any, localLbls any, need any, extTbl any, symalist any) any {
	mVal := (alHas(need, "rt_err_val") && (!(alHas(extTbl, "rt_err_val"))))
	mMa := (alHas(need, "rt_err_match_arity") && (!(alHas(extTbl, "rt_err_match_arity"))))
	mMf := (alHas(need, "rt_err_match_fail") && (!(alHas(extTbl, "rt_err_match_fail"))))
	if (!(alTruthy(mVal) || alTruthy(mMa) || alTruthy(mMf))) {
		return []any{topN, udataN, localLbls, extTbl}
	} else {
		exNeed := func() any {
			m0 := func() any { if alTruthy(mVal) { return alPut(map[any]any{}, "rt_b_error", true) }; return map[any]any{} }()
			if (alTruthy(mMa) || alTruthy(mMf)) {
				return alPut(m0, "rt_fatal_str", true)
			} else {
				return m0
			}
		}()
		ext1 := xaBeX64JitExtNeed(symalist, exNeed, extTbl)
		sVal := func() any {
			if alTruthy(mVal) {
				return []any{
					[]any{0, "rt_err_val"},
					[]any{18, 7},
					[]any{1, 6, 4},
					[]any{4, 7, 1},
					[]any{9, "rt_b_error"},
					[]any{75},
				}
			} else {
				return nil
			}
		}()
		sMa := func() any {
			if alTruthy(mMa) {
				return []any{
					[]any{0, "rt_err_match_arity"},
					[]any{15, 7, ".Ljb_ma"},
					[]any{11, 7, 2},
					[]any{7, "rt_fatal_str"},
				}
			} else {
				return nil
			}
		}()
		sMf := func() any {
			if alTruthy(mMf) {
				return []any{
					[]any{0, "rt_err_match_fail"},
					[]any{15, 7, ".Ljb_mf"},
					[]any{11, 7, 2},
					[]any{7, "rt_fatal_str"},
				}
			} else {
				return nil
			}
		}()
		dMa := func() any { if alTruthy(mMa) { return xaBeX64JitBootStrIr(".Ljb_ma", "Match error: corrupted ADT arity") }; return nil }()
		dMf := func() any { if alTruthy(mMf) { return xaBeX64JitBootStrIr(".Ljb_mf", "Match failure") }; return nil }()
		t1 := func() any { if alTruthy(mVal) { return alCons(sVal, topN) }; return topN }()
		t2 := func() any { if alTruthy(mMa) { return alCons(sMa, t1) }; return t1 }()
		t3 := func() any { if alTruthy(mMf) { return alCons(sMf, t2) }; return t2 }()
		ud1 := xaAppendFast(udataN, xaAppendFast(dMa, dMf))
		ll1 := func() any { if alTruthy(mVal) { return alPut(localLbls, "rt_err_val", true) }; return localLbls }()
		ll2 := func() any { if alTruthy(mMa) { return alPut(alPut(ll1, "rt_err_match_arity", true), ".Ljb_ma", true) }; return ll1 }()
		ll3 := func() any { if alTruthy(mMf) { return alPut(alPut(ll2, "rt_err_match_fail", true), ".Ljb_mf", true) }; return ll2 }()
		return []any{t3, ud1, ll3, ext1}
	}
}

// Insert caller `flbl` onto reverse-edge lists of its tail-callees `cs`; return `(cons rev-m bad-p)` where `bad-p` is
// true if any callee is already absent from `sv-m`.
// local
func xaBeX64SvAddRev(flbl any, cs any, svM any, revM any) any {
	if (cs == nil) {
		return alCons(revM, nil)
	} else {
		c := alHead(cs)
		if (!(alHas(svM, c))) {
			return alCons(revM, true)
		} else {
			prev := alGet(revM, c)
			return xaBeX64SvAddRev(flbl, alTail(cs), svM, alPut(revM, c, alCons(flbl, prev)))
		}
	}
}

// Build reverse tail-call graph `rev-m` and initial disqualification worklist `q` in one O(V+E) pass over `deps`.
// local
func xaBeX64SvBuildRev(deps any, svM any, revM any, q any) any {
	if (deps == nil) {
		return []any{svM, revM, q}
	} else {
		ent := alHead(deps)
		flbl := alHead(ent)
		if (!(alHas(svM, flbl))) {
			return xaBeX64SvBuildRev(alTail(deps), svM, revM, q)
		} else {
			r := xaBeX64SvAddRev(flbl, alTail(ent), svM, revM)
			if alTruthy(alTail(r)) {
				return xaBeX64SvBuildRev(alTail(deps), alDel(svM, flbl), alHead(r), alCons(flbl, q))
			} else {
				return xaBeX64SvBuildRev(alTail(deps), svM, alHead(r), q)
			}
		}
	}
}

// Enqueue all surviving callers `us` of a disqualified callee and remove them from `sv-m`.
// local
func xaBeX64SvWlStep(us any, svM any, q any) any {
	if (us == nil) {
		return alCons(svM, q)
	} else {
		u := alHead(us)
		if alHas(svM, u) {
			return xaBeX64SvWlStep(alTail(us), alDel(svM, u), alCons(u, q))
		} else {
			return xaBeX64SvWlStep(alTail(us), svM, q)
		}
	}
}

// Propagate single-value disqualifications backwards over `rev-m` in strict O(V+E) time.
// local
func xaBeX64SvWl(q any, revM any, svM any) any {
	if (q == nil) {
		return svM
	} else {
		bad := alHead(q)
		us := alGet(revM, bad)
		if (us == nil) {
			return xaBeX64SvWl(alTail(q), revM, svM)
		} else {
			r := xaBeX64SvWlStep(us, svM, alTail(q))
			return xaBeX64SvWl(alTail(r), revM, alHead(r))
		}
	}
}

// O(V+E) greatest-fixpoint worklist driver for single-value tail-call analysis.
func xaBeX64SvWorklist(deps any, svM any) any {
	br := xaBeX64SvBuildRev(deps, svM, map[any]any{}, nil)
	return xaBeX64SvWl(nth(2, br), nth(1, br), nth(0, br))
}

// True when direct call target `tgt` is guaranteed to return with `gs:[224] == 0`.
// local
func xaBeX64MvFwdSvP(tgt any, svM any) any {
	return alAnd(
		stringp(tgt),
		func() any {
			return alOr(
				xaBeX64PeepRtSvP(tgt),
				func() any {
					return ((!(svM == nil)) && (!(alEq(svM, true))) && alHas(svM, tgt))
				},
			)
		},
	)
}

// Zero-alloc prescan for forward MV-known-zero elimination: rejects catch-enter `(71 208 _)` and TC-base loads
// `(70 _ 0)`, and requires at least one `(150 224 0)` clear plus either an SV call or a second clear.
func xaBeX64MvFwdPrescan(xs any, svM any, nclr any, hasSv any) any {
	if (xs == nil) {
		return alAnd((nclr >= 1), func() any { return alOr(hasSv, func() any { return (nclr >= 2) }) })
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (((op == 71) && (nth(1, ins) == 208)) || ((op == 70) && (nth(2, ins) == 0))) {
			return nil
		} else if ((op == 150) && (nth(1, ins) == 224) && alEqual(nth(2, ins), 0)) {
			return xaBeX64MvFwdPrescan(alTail(xs), svM, alWrap((nclr + 1)), hasSv)
		} else if ((op == 9) && (!alTruthy(hasSv)) && alTruthy(xaBeX64MvFwdSvP(nth(1, ins), svM))) {
			return xaBeX64MvFwdPrescan(alTail(xs), svM, nclr, true)
		} else {
			return xaBeX64MvFwdPrescan(alTail(xs), svM, nclr, hasSv)
		}
	}
}

// Single-pass CFG split for forward MV-known-zero analysis: `(list rev-blks lbl-m bad-m)` with each block
// `(list bid rev-insns succ-lbl ft-p)`. Non-local labels, `ref0` jump-table labels, and address-taken labels enter `bad-m`.
// local
func xaBeX64MvFwdSplit(xs any, bid any, curRev any, nonlbl any, lblM any, badM any, acc any) any {
	if (xs == nil) {
		acc1 := func() any { if (curRev == nil) { return acc }; return alCons([]any{bid, curRev, nil, nil}, acc) }()
		return []any{acc1, lblM, badM}
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := nth(1, ins)
			bm1 := func() any { if alTruthy(xaBeX64PeepLocalLblP(l)) { return badM }; return alPut(badM, l, true) }()
			if alTruthy(nonlbl) {
				nbid := alWrap((bid + 1))
				return xaBeX64MvFwdSplit(
					r1,
					nbid,
					[]any{ins},
					nil,
					alPut(lblM, l, nbid),
					bm1,
					alCons([]any{bid, curRev, nil, true}, acc),
				)
			} else {
				return xaBeX64MvFwdSplit(r1, bid, alCons(ins, curRev), nil, alPut(lblM, l, bid), bm1, acc)
			}
		case 7, 8:
			return xaBeX64MvFwdSplit(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				lblM,
				badM,
				alCons([]any{bid, alCons(ins, curRev), nth(1, ins), nil}, acc),
			)
		case 5, 6:
			return xaBeX64MvFwdSplit(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				lblM,
				badM,
				alCons([]any{bid, alCons(ins, curRev), nth(2, ins), true}, acc),
			)
		case 21, 60:
			return xaBeX64MvFwdSplit(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				lblM,
				badM,
				alCons([]any{bid, alCons(ins, curRev), nil, nil}, acc),
			)
		case 15, 16, 180:
			return xaBeX64MvFwdSplit(r1, bid, alCons(ins, curRev), true, lblM, alPut(badM, nth(2, ins), true), acc)
		case 17, 47:
			return xaBeX64MvFwdSplit(r1, bid, alCons(ins, curRev), true, lblM, alPut(badM, nth(1, ins), true), acc)
		case 9:
			tgt := nth(1, ins)
			bm1 := func() any { if alTruthy(xaBeX64PeepLocalLblP(tgt)) { return alPut(badM, tgt, true) }; return badM }()
			return xaBeX64MvFwdSplit(r1, bid, alCons(ins, curRev), true, lblM, bm1, acc)
		default:
			return xaBeX64MvFwdSplit(r1, bid, alCons(ins, curRev), true, lblM, badM, acc)
		}
	}
}

// Summarize one reversed block's forward effect on `gs:[224]`: `(list bad-lbl-p eff has-clr)` where `eff` is
// `2` (always zero at exit), `0` (unknown/clobbered at exit), or `1` (identity: preserves entry `mv-zero`).
// local
func xaBeX64MvFwdRevSum(rins any, badM any, svM any, eff any, hasClr any) any {
	if (rins == nil) {
		return []any{nil, eff, hasClr}
	} else {
		ins := alHead(rins)
		op := alHead(ins)
		if (op == 0) {
			if alHas(badM, nth(1, ins)) {
				return []any{true, eff, hasClr}
			} else {
				return xaBeX64MvFwdRevSum(alTail(rins), badM, svM, eff, hasClr)
			}
		} else if ((op == 150) && (nth(1, ins) == 224)) {
			is0 := alEqual(nth(2, ins), 0)
			return xaBeX64MvFwdRevSum(
				alTail(rins),
				badM,
				svM,
				func() any { if (eff == 1) { return func() any { if alTruthy(is0) { return 2 }; return 0 }() }; return eff }(),
				alOr(hasClr, func() any { return is0 }),
			)
		} else if (!(eff == 1)) {
			return xaBeX64MvFwdRevSum(alTail(rins), badM, svM, eff, hasClr)
		} else if ((op == 71) && (nth(1, ins) == 224)) {
			return xaBeX64MvFwdRevSum(alTail(rins), badM, svM, 0, hasClr)
		} else if (op == 9) {
			return xaBeX64MvFwdRevSum(
				alTail(rins),
				badM,
				svM,
				func() any { if alTruthy(xaBeX64MvFwdSvP(nth(1, ins), svM)) { return 2 }; return 0 }(),
				hasClr,
			)
		} else if ((op == 59) || (op == 53) || (op == 54) || (op == 178)) {
			return xaBeX64MvFwdRevSum(alTail(rins), badM, svM, 0, hasClr)
		} else {
			return xaBeX64MvFwdRevSum(alTail(rins), badM, svM, eff, hasClr)
		}
	}
}

// Populate dense `eff-v`, `in-v`, `has-pred-v` (length `nb + 1`, slot `nb` is a discard sink), `succs-acc`
// (ascending because `cur` is descending `nb-1..0`), and `clr-m` in one pass over `rev-blks`, then hand
// ownership of `in-v` directly to the O(B+E) downward worklist solver.
// local
// !unique: effV: !i64-vec, inV: !i64-vec, hpV: !i64-vec
func xaBeX64MvFwdPrep(cur any, revBlks any, nb any, lblM any, badM any, svM any, effV []int64, inV []int64, hpV []int64, succsAcc any, clrM any) any {
	if (cur == nil) {
		return xaBeX64MvFwdSeed(0, nb, revBlks, effV, inV, hpV, xaAirListToVec(succsAcc), clrM, svM, nil)
	} else {
		blk := alHead(cur)
		bid := nth(0, blk)
		rins := nth(1, blk)
		slbl := nth(2, blk)
		ftP := nth(3, blk)
		sum := xaBeX64MvFwdRevSum(rins, badM, svM, 1, nil)
		eff := nth(1, sum)
		in0 := func() any { if ((bid == 0) || alTruthy(nth(0, sum))) { return 0 }; return 1 }()
		cm1 := func() any { if alTruthy(nth(2, sum)) { return alPut(clrM, bid, true) }; return clrM }()
		ftBid := func() any { if (alTruthy(ftP) && (alWrap((bid + 1)) < nb)) { return alWrap((bid + 1)) }; return -1 }()
		tb0 := func() any { if (slbl == nil) { return nil }; return alGet(lblM, slbl) }()
		tbid := func() any { if (tb0 == nil) { return -1 }; return tb0 }()
		s0 := func() any { if (ftBid >= 0) { return []any{ftBid} }; return nil }()
		s1 := func() any { if ((tbid >= 0) && (!(tbid == ftBid))) { return alCons(tbid, s0) }; return s0 }()
		return xaBeX64MvFwdPrep(
			alTail(cur),
			revBlks,
			nb,
			lblM,
			badM,
			svM,
			i64VecSet(effV, bid, eff),
			i64VecSet(inV, bid, in0),
			i64VecSet(
				i64VecSet(hpV, func() any { if (ftBid >= 0) { return ftBid }; return nb }(), 1),
				func() any { if (tbid >= 0) { return tbid }; return nb }(),
				1,
			),
			alCons(s1, succsAcc),
			cm1,
		)
	}
}

// Seed initial O(B+E) downward worklist with every block whose initial `out[bid] == 0`, forcing `in[bid] = 0`
// on predecessorless blocks, then run the worklist and emit.
// local
// !unique: inV: !i64-vec
func xaBeX64MvFwdSeed(i any, nb any, revBlks any, effV any, inV []int64, hpV any, succsV any, clrM any, svM any, wl any) any {
	if (i >= nb) {
		inFin := xaBeX64MvFwdWl(wl, effV, inV, succsV)
		return xaBeX64MvFwdEmit(revBlks, inFin, clrM, svM, nil, nil)
	} else {
		in0 := func() any { if (alVecRef(hpV, i) == 0) { return 0 }; return alVecRef(inV, i) }()
		eff := alVecRef(effV, i)
		out0 := ((eff == 0) || ((eff == 1) && (in0 == 0)))
		return xaBeX64MvFwdSeed(
			alWrap((i + 1)),
			nb,
			revBlks,
			effV,
			i64VecSet(inV, i, in0),
			hpV,
			succsV,
			clrM,
			svM,
			func() any { if alTruthy(out0) { return alCons(i, wl) }; return wl }(),
		)
	}
}

// Strict O(B+E) monotone downward worklist computing exact GFP `in-v[bid] == 1` iff `gs:[224] == 0` on every path to `bid`.
// local
// !unique: inV: !i64-vec
func xaBeX64MvFwdWl(wl any, effV any, inV []int64, succsV any) any {
	if (wl == nil) {
		return inV
	} else {
		return xaBeX64MvFwdProp(alVecRef(succsV, alHead(wl)), alTail(wl), effV, inV, succsV)
	}
}

// Propagate `out[u] == 0` along edges `(u -> v)` in `succs`, tail-continuing into `xa-be-x64-mv-fwd-wl`.
// local
// !unique: inV: !i64-vec
func xaBeX64MvFwdProp(succs any, wl any, effV any, inV []int64, succsV any) any {
	if (succs == nil) {
		return xaBeX64MvFwdWl(wl, effV, inV, succsV)
	} else {
		v := alHead(succs)
		if (alVecRef(inV, v) == 0) {
			return xaBeX64MvFwdProp(alTail(succs), wl, effV, inV, succsV)
		} else {
			return xaBeX64MvFwdProp(
				alTail(succs),
				func() any { if (alVecRef(effV, v) == 1) { return alCons(v, wl) }; return wl }(),
				effV,
				i64VecSet(inV, v, 0),
				succsV,
			)
		}
	}
}

// Forward rewrite of one block's forward instructions dropping redundant `(150 224 0)` when `mv` is already true;
// returns `(cons chg rev-insns)`.
// local
func xaBeX64MvFwdRwBlk(insns any, mv any, svM any, chg any, acc any) any {
	if (insns == nil) {
		return alCons(chg, acc)
	} else {
		ins := alHead(insns)
		op := alHead(ins)
		if ((op == 150) && (nth(1, ins) == 224)) {
			if alEqual(nth(2, ins), 0) {
				if alTruthy(mv) {
					return xaBeX64MvFwdRwBlk(alTail(insns), true, svM, true, acc)
				} else {
					return xaBeX64MvFwdRwBlk(alTail(insns), true, svM, chg, alCons(ins, acc))
				}
			} else {
				return xaBeX64MvFwdRwBlk(alTail(insns), nil, svM, chg, alCons(ins, acc))
			}
		} else if ((op == 71) && (nth(1, ins) == 224)) {
			return xaBeX64MvFwdRwBlk(alTail(insns), nil, svM, chg, alCons(ins, acc))
		} else if (op == 9) {
			return xaBeX64MvFwdRwBlk(alTail(insns), xaBeX64MvFwdSvP(nth(1, ins), svM), svM, chg, alCons(ins, acc))
		} else if ((op == 59) || (op == 53) || (op == 54) || (op == 178)) {
			return xaBeX64MvFwdRwBlk(alTail(insns), nil, svM, chg, alCons(ins, acc))
		} else {
			return xaBeX64MvFwdRwBlk(alTail(insns), mv, svM, chg, alCons(ins, acc))
		}
	}
}

// Rewrite all blocks in `rev-blks` directly onto forward accumulator `out`, returning `(cons chg out)`.
// local
func xaBeX64MvFwdEmit(revBlks any, inV any, clrM any, svM any, chg any, out any) any {
	if (revBlks == nil) {
		return alCons(chg, out)
	} else {
		blk := alHead(revBlks)
		bid := nth(0, blk)
		rins := nth(1, blk)
		if (!(alHas(clrM, bid))) {
			return xaBeX64MvFwdEmit(alTail(revBlks), inV, clrM, svM, chg, xaRevPrepend(rins, out))
		} else {
			rw := xaBeX64MvFwdRwBlk(reverse(rins), (!(alVecRef(inV, bid) == 0)), svM, nil, nil)
			return xaBeX64MvFwdEmit(
				alTail(revBlks),
				inV,
				clrM,
				svM,
				alOr(chg, func() any { return alHead(rw) }),
				xaRevPrepend(alTail(rw), out),
			)
		}
	}
}

// Core O(B+E) forward MV-known-zero elimination driver (returns `ir` eq if no clear was dropped).
func xaBeX64MvFwdRun(ir any, ref0 any, svM any) any {
	sp := xaBeX64MvFwdSplit(ir, 0, nil, nil, map[any]any{}, ref0, nil)
	revBlks := nth(0, sp)
	lblM := nth(1, sp)
	badM := nth(2, sp)
	if (revBlks == nil) {
		return ir
	} else {
		nb := alWrap((nth(0, alHead(revBlks)) + 1))
		em := xaBeX64MvFwdPrep(
			revBlks,
			revBlks,
			nb,
			lblM,
			badM,
			svM,
			i64VecMake(nb, 1),
			i64VecMake(nb, 1),
			i64VecMake(alWrap((nb + 1)), 0),
			nil,
			map[any]any{},
		)
		if alTruthy(alHead(em)) {
			return alTail(em)
		} else {
			return ir
		}
	}
}

// True when `ins` is a pure x86-64 frame-teardown/callee-saved-restore instruction safe to commute before `(150 224 0)`.
// local
func xaBeX64MvclrEpiInsP(ins any, tcR15P any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1:
		return (alEqual(nth(1, ins), 4) && alEqual(nth(2, ins), 5))
	case 11:
		return alEqual(nth(1, ins), 4)
	case 19:
		r := nth(1, ins)
		return ((!(r == 4)) && (!(alTruthy(tcR15P) && (r == 15))))
	case 2:
		r := nth(1, ins)
		return (alEqual(nth(2, ins), 5) &&
			((r == 3) || (r == 5) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) &&
			(!(alTruthy(tcR15P) && (r == 15))))
	case 106, 114:
		return alEqual(nth(2, ins), 5)
	default:
		return nil
	}
}

// Match `[0..12 pure epilogue insns]; (21)` right after `(150 224 0)`, returning `(cons epi-rev rest-after-ret)` or nil.
// local
func xaBeX64MvclrMatchTail(xs any, tcR15P any, k any, acc any) any {
	if ((xs == nil) || (k > 12)) {
		return nil
	} else if alEqual(alHead(xs), []any{21}) {
		return alCons(acc, alTail(xs))
	} else if alTruthy(xaBeX64MvclrEpiInsP(alHead(xs), tcR15P)) {
		return xaBeX64MvclrMatchTail(alTail(xs), tcR15P, alWrap((k + 1)), alCons(alHead(xs), acc))
	} else {
		return nil
	}
}

// Fold `(150 224 0); [epilogue]; (21)` -> `[epilogue]; (7 "__xa_x64_mvclr_ret")` in one IR list; returns `(cons cnt ir2)`.
// local
func xaBeX64MvclrFoldIr(xs any, tcR15P any, cnt any, acc any) any {
	if (xs == nil) {
		return alCons(cnt, func() any { if (cnt > 0) { return reverse(acc) }; return nil }())
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		if alEqual(ins, []any{150, 224, 0}) {
			mt := xaBeX64MvclrMatchTail(r1, tcR15P, 0, nil)
			if (mt == nil) {
				return xaBeX64MvclrFoldIr(r1, tcR15P, cnt, alCons(ins, acc))
			} else {
				return xaBeX64MvclrFoldIr(
					alTail(mt),
					tcR15P,
					alWrap((cnt + 1)),
					alCons([]any{7, "__xa_x64_mvclr_ret"}, xaAppendFast(alHead(mt), acc)),
				)
			}
		} else {
			return xaBeX64MvclrFoldIr(r1, tcR15P, cnt, alCons(ins, acc))
		}
	}
}

// Fold `(150 224 0); [epilogue]; (21)` across non-ISR `irs`, returning `(cons total-cnt new-irs)`.
// local
func xaBeX64MvclrFoldIrs(irs any, skipM any, tcR15P any, tot any, acc any) any {
	if (irs == nil) {
		return alCons(tot, reverse(acc))
	} else {
		ir := alHead(irs)
		lbl := func() any { if (pairp(ir) && (alHead(alHead(ir)) == 0) && stringp(nth(1, alHead(ir)))) { return nth(1, alHead(ir)) }; return "" }()
		if ((!(skipM == nil)) && alHas(skipM, lbl)) {
			return xaBeX64MvclrFoldIrs(alTail(irs), skipM, tcR15P, tot, alCons(ir, acc))
		} else {
			r := xaBeX64MvclrFoldIr(ir, tcR15P, 0, nil)
			return xaBeX64MvclrFoldIrs(
				alTail(irs),
				skipM,
				tcR15P,
				alWrap((tot + alHead(r))),
				alCons(func() any { if (alTail(r) == nil) { return ir }; return alTail(r) }(), acc),
			)
		}
	}
}

// Under `-Os --lib` (non-`-g`), fold remaining `movq $0, %gs:0xe0; [epilogue]; ret` tails across `(rt-irs, u-irs)`
// into `jmp __xa_x64_mvclr_ret` when `>= 2` sites qualify; returns `(list rt-irs2 u-irs2 stub-ir)`.
func xaBeX64OutlineMvclrRetSkip(rtIrs any, uIrs any, skipM any, tcR15P any) any {
	r1 := xaBeX64MvclrFoldIrs(rtIrs, skipM, tcR15P, 0, nil)
	r2 := xaBeX64MvclrFoldIrs(uIrs, skipM, tcR15P, alHead(r1), nil)
	if (alHead(r2) < 2) {
		return []any{rtIrs, uIrs, nil}
	} else {
		return []any{
			alTail(r1),
			alTail(r2),
			[]any{[]any{0, "__xa_x64_mvclr_ret"}, []any{150, 224, 0}, []any{21}},
		}
	}
}

// Collect label map of x86-64 `"isr"` functions so `-Os --lib` tail-outlining never rewrites ISR exits.
func xaBeX64IsrLbls(funcs any, fnLblMap any, m any) any {
	if (funcs == nil) {
		return m
	} else {
		fn := alHead(funcs)
		return xaBeX64IsrLbls(
			alTail(funcs),
			fnLblMap,
			func() any { if alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "isr")) { return alPut(m, xaBeX64FnLbl(xaAirFnName(fn), fnLblMap), true) }; return m }(),
		)
	}
}

// Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
// using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4), `xmm11..13` (stride-3), clobbering `rax, xmm3..5`.
// local
func xaR4xMaccLoadAvx(acc any) any {
	a0 := xaAsm(
		acc,
		cmpRi(10, 1),
		jcc("e", 11),
		cmpRi(10, -4),
		jcc("e", 12),
		cmpRi(10, -2),
		jcc("e", 13),
		cmpRi(10, 0),
		jcc("e", 14),
		cmpRi(10, 2),
		jcc("e", 15),
		cmpRi(10, 4),
		jcc("e", 16),
		jmp(17),
	)
	a1 := xaAsm(xaR4xVxmmMem(xaAsm(a0, label(11)), nil, 2, 11, 0), addRi(11, 16), jmp(18))
	a2 := xaAsm(
		xaR4xVex(xaR4xVxmmMem(xaAsm(a1, label(12)), nil, 2, 11, 0), 2, 0, 0, 2, 0, 2, 7, -1),
		addRi(11, 16),
		jmp(18),
	)
	a3 := xaAsm(
		xaR4xVex(xaR4xVmovqXm(xaAsm(a2, label(13)), 2, 11), 1, 0, 0, 2, 96, 2, 2, -1),
		addRi(11, 8),
		jmp(18),
	)
	a4 := xaAsm(
		xaR4xVex(
			xaR4xVmovqXr(xaAsm(a3, label(14), movzxRm8(0, 11, 0)), 2, 0),
			2,
			0,
			0,
			0,
			120,
			2,
			2,
			-1,
		),
		jmp(18),
	)
	a5 := xaR4xVex(
		xaR4xVex(
			xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a4, label(15)), nil, 2, 11, 0), nil, 3, 11, 16),
			2,
			0,
			0,
			2,
			0,
			2,
			6,
			-1,
		),
		2,
		0,
		0,
		3,
		0,
		3,
		6,
		-1,
	)
	a6 := xaAsm(xaR4xVex(a5, 1, 0, 0, 2, 108, 2, 3, -1), addRi(11, 32), jmp(18))
	a7 := xaR4xVxmmMem(
		xaR4xVxmmMem(
			xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a6, label(16)), nil, 2, 11, 0), nil, 3, 11, 16),
			nil,
			4,
			11,
			32,
		),
		nil,
		5,
		11,
		48,
	)
	a8 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a7, 2, 0, 0, 2, 0, 2, 8, -1), 2, 0, 0, 3, 0, 3, 8, -1),
			2,
			0,
			0,
			4,
			0,
			4,
			8,
			-1,
		),
		2,
		0,
		0,
		5,
		0,
		5,
		8,
		-1,
	)
	a9 := xaAsm(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a8, 1, 0, 0, 2, 98, 2, 3, -1), 1, 0, 0, 4, 98, 4, 5, -1),
			1,
			0,
			0,
			2,
			108,
			2,
			4,
			-1,
		),
		addRi(11, 64),
		jmp(18),
	)
	aa := xaR4xVxmmMem(
		xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a9, label(17)), nil, 2, 11, 0), nil, 3, 11, 16),
		nil,
		4,
		11,
		32,
	)
	ab := xaR4xVex(
		xaR4xVex(xaR4xVex(aa, 2, 0, 0, 2, 0, 2, 11, -1), 2, 0, 0, 3, 0, 3, 12, -1),
		2,
		0,
		0,
		4,
		0,
		4,
		13,
		-1,
	)
	return xaAsm(
		xaR4xVex(xaR4xVex(ab, 1, 0, 0, 2, 235, 2, 3, -1), 1, 0, 0, 2, 235, 2, 4, -1),
		addRi(11, 48),
		label(18),
	)
}

// Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm).
// local
func xaR4xMaccSt1Lane(acc any, preg any, cymm any) any {
	a0 := xaAsm(xaR4xVxmmMem(acc, nil, 2, preg, 0), addRi(preg, 16))
	a1 := xaR4xVex(
		xaR4xVex(xaR4xVex(a0, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, cymm, -1),
		1,
		0,
		1,
		0,
		254,
		0,
		3,
		-1,
	)
	return xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a1, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
			2,
			0,
			1,
			4,
			64,
			4,
			cymm,
			-1,
		),
		1,
		0,
		1,
		1,
		254,
		1,
		4,
		-1,
	)
}

// Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop).
// local
func xaR4xMaccAvxSt1(acc any) any {
	a0 := xaAsm(
		acc,
		movRm(3, 2, 0),
		cmpRi(3, 2),
		jcc("b", 34),
		cmpRi(3, 4),
		jcc("a", 34),
		movRm(0, 2, 48),
		cmpRi(0, 1),
		jcc("ne", 34),
		movRm(0, 2, 56),
		cmpRi(0, 1),
		jcc("ne", 34),
		cmpRi(3, 3),
		jcc("b", 35),
		movRm(0, 2, 64),
		cmpRi(0, 1),
		jcc("ne", 34),
		cmpRi(3, 4),
		jcc("b", 35),
		movRm(0, 2, 72),
		cmpRi(0, 1),
		jcc("ne", 34),
		label(35),
		movRm(8, 6, 0),
		movRm(9, 6, 8),
	)
	a1 := xaR4xVex(xaR4xVmovqXr(xaAsm(a0, movRm(0, 2, 16)), 11, 0), 2, 0, 1, 0, 88, 11, 11, -1)
	a2 := xaR4xVex(xaR4xVmovqXr(xaAsm(a1, movRm(0, 2, 24)), 12, 0), 2, 0, 1, 0, 88, 12, 12, -1)
	a3 := xaR4xVex(
		xaR4xVmovqXr(xaAsm(a2, cmpRi(3, 3), jcc("b", 31), movRm(10, 6, 16), movRm(0, 2, 32)), 13, 0),
		2,
		0,
		1,
		0,
		88,
		13,
		13,
		-1,
	)
	a4 := xaR4xVex(
		xaR4xVmovqXr(xaAsm(a3, cmpRi(3, 4), jcc("b", 31), movRm(11, 6, 24), movRm(0, 2, 40)), 14, 0),
		2,
		0,
		1,
		0,
		88,
		14,
		14,
		-1,
	)
	a5 := xaR4xVex(xaR4xVex(xaAsm(a4, label(31)), 1, 0, 1, 0, 111, 0, 9, -1), 1, 0, 1, 0, 111, 1, 9, -1)
	a6 := xaR4xMaccSt1Lane(xaR4xMaccSt1Lane(a5, 8, 11), 9, 12)
	a7 := xaR4xMaccSt1Lane(xaAsm(a6, cmpRi(3, 2), jcc("e", 33)), 10, 13)
	a8 := xaR4xMaccSt1Lane(xaAsm(a7, cmpRi(3, 3), jcc("e", 33)), 11, 14)
	a9 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(
				xaR4xVex(
					xaR4xVex(xaR4xVex(xaAsm(a8, label(33)), 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
					1,
					0,
					1,
					0,
					107,
					0,
					1,
					-1,
				),
				3,
				1,
				1,
				0,
				0,
				0,
				0,
				216,
			),
			1,
			0,
			1,
			0,
			103,
			0,
			0,
			-1,
		),
		3,
		1,
		1,
		0,
		0,
		0,
		0,
		216,
	)
	return xaAsm(
		xaR4xVxmmMem(a9, true, 0, 7, 0),
		addRi(7, 16),
		subRi(1, 16),
		jcc("ne", 31),
		vzeroupper(),
		jmp(29),
		label(34),
	)
}

// Emit 16-pixel AVX2 `vpshufb` + `vpmaddwd` + shift/pack/store body for packed RGB24/RGBA (`ymm2`=px0..7, `ymm3`=px8..15).
// local
func xaR4xMaccRgbAvxStep(acc any, mrg0 any, mb0 any, mrg1 any, mb1 any) any {
	a0 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(acc, 2, 0, 1, 2, 0, 0, mrg0, -1), 2, 0, 1, 2, 0, 2, mb0, -1),
			2,
			0,
			1,
			3,
			0,
			1,
			mrg1,
			-1,
		),
		2,
		0,
		1,
		3,
		0,
		3,
		mb1,
		-1,
	)
	a1 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a0, 1, 0, 1, 0, 245, 0, 6, -1), 1, 0, 1, 2, 245, 2, 7, -1),
			1,
			0,
			1,
			1,
			245,
			1,
			6,
			-1,
		),
		1,
		0,
		1,
		3,
		245,
		3,
		7,
		-1,
	)
	a2 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a1, 1, 0, 1, 0, 254, 0, 2, -1), 1, 0, 1, 1, 254, 1, 3, -1),
			1,
			0,
			1,
			0,
			254,
			0,
			9,
			-1,
		),
		1,
		0,
		1,
		1,
		254,
		1,
		9,
		-1,
	)
	a3 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(
				xaR4xVex(
					xaR4xVex(xaR4xVex(a2, 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
					1,
					0,
					1,
					0,
					107,
					0,
					1,
					-1,
				),
				3,
				1,
				1,
				0,
				0,
				0,
				0,
				216,
			),
			1,
			0,
			1,
			0,
			103,
			0,
			0,
			-1,
		),
		3,
		1,
		1,
		0,
		0,
		0,
		0,
		216,
	)
	return xaR4xVxmmMem(a3, true, 0, 7, 0)
}

// Emit shared packed RGB24/BGR24 (st==3) & RGBA/BGRA (st==4) narrow-coeff header check (|c_k| <= 32767);
// leaves base in r8, stride in r10, packed `(c0 | c1<<16)` in r0, `c2&65535` in r11; else jumps to `lfb`.
// local
func xaR4xMaccRgbHdr(acc any, l0 any, l1 any, l2 any, lfb any) any {
	return xaAsm(
		acc,
		movRm(3, 2, 0),
		cmpRi(3, 3),
		jcc("ne", lfb),
		movRm(10, 2, 48),
		movRm(0, 2, 56),
		cmpRr(10, 0),
		jcc("ne", lfb),
		movRm(0, 2, 64),
		cmpRr(10, 0),
		jcc("ne", lfb),
		cmpRi(10, 3),
		jcc("e", l0),
		cmpRi(10, 4),
		jcc("ne", lfb),
		label(l0),
		movRm(8, 6, 0),
		movRm(9, 6, 8),
		movRm(11, 6, 16),
		movRr(0, 8),
		addRi(0, 1),
		cmpRr(9, 0),
		jcc("ne", l1),
		addRi(0, 1),
		cmpRr(11, 0),
		jcc("ne", lfb),
		movRm(3, 2, 16),
		movRm(0, 2, 24),
		movRm(11, 2, 32),
		jmp(l2),
		label(l1),
		movRr(0, 11),
		addRi(0, 1),
		cmpRr(9, 0),
		jcc("ne", lfb),
		addRi(0, 1),
		cmpRr(8, 0),
		jcc("ne", lfb),
		movRr(8, 11),
		movRm(3, 2, 32),
		movRm(0, 2, 24),
		movRm(11, 2, 16),
		label(l2),
		movRr(9, 3),
		addRi(9, 32767),
		cmpRi(9, 65534),
		jcc("a", lfb),
		movRr(9, 0),
		addRi(9, 32767),
		cmpRi(9, 65534),
		jcc("a", lfb),
		movRr(9, 11),
		addRi(9, 32767),
		cmpRi(9, 65534),
		jcc("a", lfb),
		andRi(0, 65535),
		shlRi(0, 16),
		andRi(3, 65535),
		addRr(0, 3),
		andRi(11, 65535),
	)
}

// Store RGB24 (st==3, 64 B) or RGBA (st==4, 32 B) deinterleave `pshufb` masks onto `[rsp+0..]`.
// local
func xaR4xMaccRgbMasks(acc any, st4P any) any {
	if alTruthy(st4P) {
		return xaR4xSt32s(
			xaR4xSt32s(acc, 0, 0, []any{-2147385344, -2147123196, -2146861048, -2146598900}),
			0,
			16,
			[]any{-2139062270, -2139062266, -2139062262, -2139062258},
		)
	} else {
		return xaR4xSt32s(
			xaR4xSt32s(
				xaR4xSt32s(
					xaR4xSt32s(acc, 0, 0, []any{-2147385344, -2147188733, -2146992122, -2146795511}),
					0,
					16,
					[]any{-2139062270, -2139062267, -2139062264, -2139062261},
				),
				0,
				32,
				[]any{-2147123196, -2146926585, -2146729974, -2146533363},
			),
			0,
			48,
			[]any{-2139062266, -2139062263, -2139062260, -2139062257},
		)
	}
}

// Emit single-pass packed RGB24 (st==3) & RGBA (st==4) 3-lane narrow-coeff AVX2 fast path (16 px/iter via vpmaddwd).
// local
func xaR4xMaccAvxRgb(acc any) any {
	a0 := xaR4xMaccRgbHdr(acc, 40, 47, 41, 59)
	a1 := xaR4xVex(
		xaR4xVmovqXr(xaR4xVex(xaR4xVmovqXr(a0, 6, 0), 2, 0, 1, 0, 88, 6, 6, -1), 7, 11),
		2,
		0,
		1,
		0,
		88,
		7,
		7,
		-1,
	)
	a2 := xaR4xMaccRgbMasks(xaAsm(a1, cmpRi(10, 4), jcc("e", 44)), nil)
	a3 := xaR4xVxmmMem(
		xaR4xVxmmMem(xaR4xVxmmMem(xaR4xVxmmMem(a2, nil, 11, 4, 0), nil, 12, 4, 16), nil, 13, 4, 32),
		nil,
		14,
		4,
		48,
	)
	a4 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a3, 3, 0, 1, 11, 56, 11, 11, 1), 3, 0, 1, 12, 56, 12, 12, 1),
			3,
			0,
			1,
			11,
			56,
			13,
			13,
			1,
		),
		3,
		0,
		1,
		12,
		56,
		14,
		14,
		1,
	)
	a5 := xaR4xVex(
		xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a4, label(42)), nil, 2, 8, 0), nil, 4, 8, 12),
		3,
		0,
		1,
		2,
		56,
		2,
		4,
		1,
	)
	a6 := xaR4xVex(xaR4xVxmmMem(xaR4xVxmmMem(a5, nil, 3, 8, 24), nil, 5, 8, 32), 3, 0, 1, 3, 56, 3, 5, 1)
	a7 := xaR4xMaccRgbMasks(
		xaAsm(
			xaR4xMaccRgbAvxStep(a6, 11, 12, 13, 14),
			addRi(8, 48),
			addRi(7, 16),
			subRi(1, 16),
			jcc("ne", 42),
			vzeroupper(),
			jmp(29),
			label(44),
		),
		true,
	)
	a8 := xaR4xVex(
		xaR4xVex(
			xaR4xVxmmMem(xaR4xVxmmMem(a7, nil, 11, 4, 0), nil, 12, 4, 16),
			3,
			0,
			1,
			11,
			56,
			11,
			11,
			1,
		),
		3,
		0,
		1,
		12,
		56,
		12,
		12,
		1,
	)
	a9 := xaR4xMaccRgbAvxStep(
		xaAsm(a8, label(45), vmovdquYm(2, 8, 0), vmovdquYm(3, 8, 32)),
		11,
		12,
		11,
		12,
	)
	return xaAsm(
		a9,
		addRi(8, 64),
		addRi(7, 16),
		subRi(1, 16),
		jcc("ne", 45),
		vzeroupper(),
		jmp(29),
		label(59),
	)
}

// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0` AVX2 body (mode==2).
// local
func xaR4xMaccAvxBody(acc any) any {
	a3 := xaR4xVmovqXr(
		xaAsm(
			xaR4xVex(xaR4xVmovqXr(xaAsm(acc, movRm(0, 2, 80)), 9, 0), 2, 0, 1, 0, 88, 9, 9, -1),
			movRm(0, 2, 88),
		),
		10,
		0,
	)
	as := xaR4xMaccAvxRgb(xaR4xMaccAvxSt1(a3))
	a0 := xaR4xSt32s(
		xaR4xSt32s(
			xaR4xSt32s(
				xaR4xSt32s(
					xaR4xSt32s(
						xaR4xSt32s(as, 0, 0, []any{100925952, 235670024, -2139062144, -2139062144}),
						0,
						16,
						[]any{33685504, 101057540, 168429576, 235801612},
					),
					0,
					32,
					[]any{201851904, -2139062144, -2139062144, -2139062144},
				),
				0,
				48,
				[]any{151388928, -2139091188, -2139062144, -2139062144},
			),
			0,
			64,
			[]any{-2139062144, 84050048, -2146563320, -2139062144},
		),
		0,
		80,
		[]any{-2139062144, -2139062144, 25198720, 218760964},
	)
	a1 := xaR4xVxmmMem(
		xaR4xVxmmMem(
			xaR4xVxmmMem(
				xaR4xVxmmMem(xaR4xVxmmMem(xaR4xVxmmMem(a0, nil, 6, 4, 0), nil, 7, 4, 16), nil, 8, 4, 32),
				nil,
				11,
				4,
				48,
			),
			nil,
			12,
			4,
			64,
		),
		nil,
		13,
		4,
		80,
	)
	a4 := xaAsm(
		xaR4xVex(
			xaR4xVex(
				xaAsm(
					a1,
					movRm(0, 6, 0),
					movMr(4, 96, 0),
					movRm(0, 6, 8),
					movMr(4, 104, 0),
					movRm(0, 6, 16),
					movMr(4, 112, 0),
					movRm(0, 6, 24),
					movMr(4, 120, 0),
					label(1),
				),
				1,
				0,
				1,
				0,
				111,
				0,
				9,
				-1,
			),
			1,
			0,
			1,
			0,
			111,
			1,
			9,
			-1,
		),
		xorRr(9, 9),
		label(2),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movRm(11, 0, 96),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(10, 0, 48),
	)
	a5 := xaR4xMaccLoadAvx(a4)
	a6 := xaAsm(
		a5,
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movMr(0, 96, 11),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(0, 0, 16),
	)
	a7 := xaR4xVex(xaR4xVmovqXr(a6, 5, 0), 2, 0, 1, 0, 88, 5, 5, -1)
	a8 := xaR4xVex(
		xaR4xVex(xaR4xVex(a7, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, 5, -1),
		1,
		0,
		1,
		0,
		254,
		0,
		3,
		-1,
	)
	a9 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a8, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
			2,
			0,
			1,
			4,
			64,
			4,
			5,
			-1,
		),
		1,
		0,
		1,
		1,
		254,
		1,
		4,
		-1,
	)
	aa := xaAsm(a9, addRi(9, 1), movRm(0, 2, 0), cmpRr(9, 0), jcc("b", 2))
	ab := xaR4xVex(
		xaR4xVex(
			xaR4xVex(
				xaR4xVex(
					xaR4xVex(xaR4xVex(aa, 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
					1,
					0,
					1,
					0,
					107,
					0,
					1,
					-1,
				),
				3,
				1,
				1,
				0,
				0,
				0,
				0,
				216,
			),
			1,
			0,
			1,
			0,
			103,
			0,
			0,
			-1,
		),
		3,
		1,
		1,
		0,
		0,
		0,
		0,
		216,
	)
	return xaAsm(
		xaR4xVxmmMem(ab, true, 0, 7, 0),
		addRi(7, 16),
		subRi(1, 16),
		jcc("ne", 1),
		vzeroupper(),
		jmp(29),
	)
}

// Emit one 4-pixel SSSE3 `pshufb` + `pmaddwd` + shift chunk from `[r8 + off]` into `dst-xmm`.
// local
func xaR4xMaccSseQ(acc any, dstXmm any, off any, mrg any, mb any) any {
	a0 := xaAsm(acc, movdquXm(dstXmm, 8, off), movdqaXx(3, dstXmm))
	a1 := xaR4xSse38(xaR4xSse38(a0, 0, dstXmm, mrg), 0, 3, mb)
	a2 := xaR4xSse2(xaR4xSse2(a1, 245, dstXmm, 6), 245, 3, 7)
	return xaR4xSse2(xaR4xSse2(xaR4xSse2(a2, 254, dstXmm, 3), 254, dstXmm, 9), 226, dstXmm, 10)
}

// Emit single-pass packed RGB24 (st==3) & RGBA (st==4) SSSE3 fast path (16 px/iter, mode==1 so |c_k| <= 32767).
// local
func xaR4xMaccSseRgb(acc any) any {
	a0 := xaAsm(
		xaR4xMaccRgbHdr(acc, 60, 67, 61, 69),
		movqXr(6, 0),
		pshufdXxi(6, 6, 0),
		movqXr(7, 11),
		pshufdXxi(7, 7, 0),
		movRm(0, 2, 80),
		movqXr(9, 0),
		pshufdXxi(9, 9, 0),
		movRm(0, 2, 88),
		movqXr(10, 0),
		cmpRi(10, 4),
		jcc("e", 64),
	)
	a1 := xaAsm(
		xaR4xMaccRgbMasks(a0, nil),
		movdquXm(11, 4, 0),
		movdquXm(12, 4, 16),
		movdquXm(13, 4, 32),
		movdquXm(14, 4, 48),
		label(62),
	)
	a2 := xaR4xMaccSseQ(
		xaR4xMaccSseQ(xaR4xMaccSseQ(xaR4xMaccSseQ(a1, 0, 0, 11, 12), 1, 12, 11, 12), 4, 24, 11, 12),
		5,
		32,
		13,
		14,
	)
	a3 := xaAsm(
		xaR4xMaccRgbMasks(
			xaAsm(
				xaR4xSse2(xaR4xSse2(xaR4xSse2(a2, 107, 0, 1), 107, 4, 5), 103, 0, 4),
				movdquMx(7, 0, 0),
				addRi(8, 48),
				addRi(7, 16),
				subRi(1, 16),
				jcc("ne", 62),
				jmp(29),
				label(64),
			),
			true,
		),
		movdquXm(11, 4, 0),
		movdquXm(12, 4, 16),
		label(65),
	)
	a4 := xaR4xMaccSseQ(
		xaR4xMaccSseQ(xaR4xMaccSseQ(xaR4xMaccSseQ(a3, 0, 0, 11, 12), 1, 16, 11, 12), 4, 32, 11, 12),
		5,
		48,
		11,
		12,
	)
	return xaAsm(
		xaR4xSse2(xaR4xSse2(xaR4xSse2(a4, 107, 0, 1), 107, 4, 5), 103, 0, 4),
		movdquMx(7, 0, 0),
		addRi(8, 64),
		addRi(7, 16),
		subRi(1, 16),
		jcc("ne", 65),
		jmp(29),
		label(69),
	)
}

// Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter RGB24/RGBA + 8 B/iter generic).
// local
func xaR4xMaccSseBody(acc any) any {
	a0 := xaAsm(
		xaR4xMaccSseRgb(xaAsm(acc, label(20))),
		movRm(0, 6, 0),
		movMr(4, 96, 0),
		movRm(0, 6, 8),
		movMr(4, 104, 0),
		movRm(0, 6, 16),
		movMr(4, 112, 0),
		movRm(0, 6, 24),
		movMr(4, 120, 0),
		movRm(0, 2, 80),
		movqXr(9, 0),
		pshufdXxi(9, 9, 0),
		movRm(0, 2, 88),
		movqXr(10, 0),
		pxorXx(11, 11),
		label(21),
		movdqaXx(0, 9),
		movdqaXx(1, 9),
		xorRr(9, 9),
		label(22),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movRm(11, 0, 96),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(10, 0, 48),
		xorRr(0, 0),
		label(23),
		cmpRi(10, 0),
		jcc("e", 24),
		cmpRi(10, 0),
		jcc("g", 25),
		movRr(3, 0),
		shrRi(3, 1),
		cmpRi(10, -4),
		jcc("ne", 26),
		addRr(3, 3),
		jmp(26),
		label(24),
		xorRr(3, 3),
		jmp(26),
		label(25),
		movRr(3, 0),
		imulRr(3, 10),
		label(26),
		addRr(3, 11),
		movzxRm8(3, 3, 0),
		movMr8(4, 64, 3),
		addRi(4, 1),
		addRi(0, 1),
		cmpRi(0, 8),
		jcc("b", 23),
		subRi(4, 8),
		cmpRi(10, 0),
		jcc("e", 27),
		cmpRi(10, 0),
		jcc("g", 28),
		movRi(3, 4),
		cmpRi(10, -4),
		jcc("ne", 30),
		movRi(3, 8),
		label(30),
		addRr(11, 3),
		jmp(27),
		label(28),
		movRr(3, 10),
		shlRi(3, 3),
		addRr(11, 3),
		label(27),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movMr(0, 96, 11),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(0, 0, 16),
		andRi(0, 65535),
		movqXr(5, 0),
		pshufdXxi(5, 5, 0),
	)
	a2 := xaR4xSse2(xaAsm(a0, movdquXm(2, 4, 64)), 96, 2, 11)
	a3 := xaR4xSse2(xaR4xSse2(xaR4xSse2(xaAsm(a2, movdqaXx(3, 2)), 97, 3, 11), 245, 3, 5), 254, 0, 3)
	a4 := xaR4xSse2(xaR4xSse2(xaR4xSse2(a3, 105, 2, 11), 245, 2, 5), 254, 1, 2)
	a5 := xaAsm(a4, addRi(9, 1), movRm(0, 2, 0), cmpRr(9, 0), jcc("b", 22))
	a6 := xaR4xSse2(xaR4xSse2(xaR4xSse2(xaR4xSse2(a5, 226, 0, 10), 226, 1, 10), 107, 0, 1), 103, 0, 0)
	return xaAsm(xaR4xMovqMx(a6, 7, 0), addRi(7, 8), subRi(1, 8), jcc("ne", 21))
}

// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
func xaR4xMaccU8Ir() any {
	a0 := xaAsm(nil, label("rt_r4_macc_u8_hw"), push(3), subRi(4, 128), cmpRi(8, 2), jcc("ne", 20))
	a1 := xaR4xMaccSseBody(xaR4xMaccAvxBody(a0))
	return reverse(xaAsm(a1, label(29), xorRr(0, 0), addRi(4, 128), pop(3), ret()))
}

