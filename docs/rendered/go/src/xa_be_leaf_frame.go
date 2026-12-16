// [Alien pure view (go) | 188 fns, 0 structs | 0 effectful]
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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Private bailout label of export c-sym (a dot label: never a symbol).
func xaBeLeafBailLbl(cSym any) any {
	return alCat(".Lleaf_bail_", cSym)
}

// Bailout descriptor: strict label string alone when `ro-err-p` is nil, or `(strict . ro-bail)` for per-site `R8e`.
func xaBeLeafBailPair(cSym any, roErrP any) any {
	b := xaBeLeafBailLbl(cSym)
	if alTruthy(roErrP) {
		return alCons(b, alCat(".Lleaf_bail_ro_", cSym))
	} else {
		return b
	}
}

func xaBeLeafBailAnyP(l any, bail any) any {
	return alAnd(
		(!(l == nil)),
		func() any {
			return func() any { if pairp(bail) { return (alEqual(l, alHead(bail)) || alEqual(l, alTail(bail))) }; return alEqual(l, bail) }()
		},
	)
}

// Rewrite verified per-site `ro-bail` branches to `bail` so both kinds share one compact teardown stub in the object.
func xaBeLeafMergeRoBail(xs any, isa any, bail any, roBail any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		ins1 := func() any {
			if (!pairp(ins)) {
				return ins
			} else if alEqual(isa, "x86-64") {
				if ((alEqual(op, 7) || alEqual(op, 8)) && alEqual(nth(1, ins), roBail)) {
					return []any{op, bail}
				} else if ((alEqual(op, 5) || alEqual(op, 6)) && alEqual(nth(2, ins), roBail)) {
					return []any{op, nth(1, ins), bail}
				} else {
					return ins
				}
			} else if (alEq(op, alSym("b")) && alEqual(nth(1, ins), roBail)) {
				return []any{alSym("b"), bail}
			} else if (alTruthy(xaBeX64LeafInP(op, []any{alSym("bcond"), alSym("cbz"), alSym("cbnz")})) &&
				alEqual(nth(2, ins), roBail)) {
				return []any{op, nth(1, ins), bail}
			} else if (alTruthy(xaBeX64LeafInP(op, []any{alSym("tbz"), alSym("tbnz")})) &&
				alEqual(nth(3, ins), roBail)) {
				return []any{op, nth(1, ins), nth(2, ins), bail}
			} else {
				return ins
			}
		}()
		return xaBeLeafMergeRoBail(alTail(xs), isa, bail, roBail, alCons(ins1, acc))
	}
}

// Local non-dot fast-body symbol of export c-sym.
func xaBeLeafFastLbl(cSym any) any {
	return alCat("xa_lf_fast_", cSym)
}

// Local non-dot general-trampoline symbol of export c-sym.
func xaBeLeafSlowLbl(cSym any) any {
	return alCat("xa_lf_slow_", cSym)
}

// The data map handed to the backend by the clone compilers only: a symbol key no user data label can spell, so the
// `no-tc` attribute alone (privileged runtime routines carry it too) never enables `leaf_bail` lowering.
func xaBeLeafCtxDataMap(cSym any, plan any) any {
	return alPut(map[any]any{}, alSym("xa-leaf-clone-ctx"), []any{alSym("leaf-ctx"), cSym, xaBeLeafBailLbl(cSym), plan})
}

// lfn with the codegen-only `leaf-nojt` function attribute, added at the clone compile after the translation validator
// and the `("no-tc" "noguard")` attribute check: the backends lower its switches of at most xa-be-leaf-nojt-max-arms
// arms as compare chains instead of a jump table (whose table is cmod data the clone compile declines, and whose
// indirect branch the clone MIR checks reject), so a small dense `case` still compiles to a register-only clone.
// The attribute is added only while the jump-table switches of lfn total at most that many arms and none of them lies
// on a CFG cycle, so the converted switches add at most one maximal switch's worth of chained compares per call (switches
// that were compare chains already are unchanged); larger, more numerous or
// looping switches keep their jump tables (and so the general path), where the chains would cost more than the entry
// saves. a64-p picks the AArch64 jump-table rule. The clone stays subject to every independent MIR check.
// CSE redundant pure ops (notably repeated `(l.shr q 3)` + `(l.i64.to.ptr)` across adjacent FFI loads after R3
// collapse) on a verified leaf clone before x86-64/AArch64 instruction selection.
func xaBeLeafCseFn(lfn any) any {
	if (!(alTruthy(xaBeLeafFnHasOpP(lfn, []any{"l.shr", "l.sar", "l.i64.to.ptr"})))) {
		return lfn
	} else {
		gr := xaAirOptGvnOptAux(
			xaAirFnBlocks(lfn),
			xaAirFnBlkidx(lfn),
			nil,
			nil,
			xaAirFnValtbl(lfn),
			nil,
			nil,
		)
		if alTruthy(nth(1, gr)) {
			return xaAirOptLCfgDce(xaAirOptRebuildFn(lfn, nth(0, gr)))
		} else {
			return lfn
		}
	}
}

// Tag `lfn` with `leaf-nojt` when its jump-table switches fit `xa-be-leaf-nojt-max-arms`.
func xaBeLeafNojtFn(lfn any, a64P any) any {
	if (xaBeLeafNojtArms(xaAirFnBlocks(lfn), 0, xaAirFnValtbl(lfn), a64P, 0) > xaBeLeafNojtMaxArms()) {
		return lfn
	} else {
		return xaAirMkFn(
			xaAirFnName(lfn),
			xaAirFnParams(lfn),
			xaAirFnRets(lfn),
			xaAirFnEffects(lfn),
			xaAirFnCaps(lfn),
			xaAirFnBlocks(lfn),
			xaAirFnValtbl(lfn),
			xaAirFnValord(lfn),
			xaAirFnBlkidx(lfn),
			alCons("leaf-nojt", xaAirFnAttrs(lfn)),
		)
	}
}

// Total arms of the jump-table switches in blocks i.. of bs (acc running), under the x86-64 or AArch64 rule; a
// jump-table switch on a CFG cycle counts as over budget. Stops at the first excess, so at most 4 cycle walks run
// (every jump-table switch has at least 4 arms).
func xaBeLeafNojtArms(bs any, i any, valtbl any, a64P any, acc any) any {
	if (i >= xaAirVNblks(bs)) {
		return acc
	} else {
		blk := xaAirVBlkAt(bs, i)
		tm := xaAirBlkTerm(blk)
		ji := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch")) { return func() any { if alTruthy(a64P) { return xaBeA64SwitchJtblInfo(xaAirTermArgs(tm), valtbl) }; return xaBeX64SwitchJtblInfo(xaAirTermArgs(tm), valtbl) }() }; return nil }()
		nacc := func() any { if (ji == nil) { return acc }; return alWrap((acc + xaListLen(nth(4, ji)))) }()
		if (nacc > xaBeLeafNojtMaxArms()) {
			return nacc
		} else if ((!(ji == nil)) &&
			alTruthy(xaBeLeafNojtReachP(
				bs,
				xaBeLeafNojtBmap(bs, 0, map[any]any{}),
				xaBeLeafNojtSuccs(tm),
				map[any]any{},
				xaAirBlkName(blk),
			))) {
			return alWrap((xaBeLeafNojtMaxArms() + 1))
		} else {
			return xaBeLeafNojtArms(bs, alWrap((i + 1)), valtbl, a64P, nacc)
		}
	}
}

// Map block name -> index for blocks i.. of bs.
func xaBeLeafNojtBmap(bs any, i any, m any) any {
	if (i >= xaAirVNblks(bs)) {
		return m
	} else {
		return xaBeLeafNojtBmap(bs, alWrap((i + 1)), alPut(m, xaAirBlkName(xaAirVBlkAt(bs, i)), i))
	}
}

// Successor block names of terminator tm (every jump, br and switch target; none for ret, trap or a missing term).
func xaBeLeafNojtSuccs(tm any) any {
	if (tm == nil) {
		return nil
	} else {
		return xaAirIpaFwdNames(xaBeLeafIvTermRefs(tm), nil)
	}
}

// True when block target is reachable from the worklist of block names (seen: names already expanded). An unknown
// name counts as reaching target, so a malformed CFG keeps the jump tables.
func xaBeLeafNojtReachP(bs any, bmap any, work any, seen any, target any) any {
	if (work == nil) {
		return nil
	} else if alEqual(alHead(work), target) {
		return true
	} else if alHas(seen, alHead(work)) {
		return xaBeLeafNojtReachP(bs, bmap, alTail(work), seen, target)
	} else if (!(alHas(bmap, alHead(work)))) {
		return true
	} else {
		return xaBeLeafNojtReachP(
			bs,
			bmap,
			xaAppendFast(
				xaBeLeafNojtSuccs(xaAirBlkTerm(xaAirVBlkAt(bs, alGet(bmap, alHead(work))))),
				alTail(work),
			),
			alPut(seen, alHead(work), true),
			target,
		)
	}
}

// True when air-fn carries the `leaf-nojt` attribute set by xa-be-leaf-nojt-fn.
func xaBeLeafNojtP(airFn any) any {
	return xaAirVHasAttrP(xaAirFnAttrs(airFn), "leaf-nojt")
}

// Most arms a `leaf-nojt` switch lowers as a compare chain, and most jump-table arms a clone may convert in total.
func xaBeLeafNojtMaxArms() any {
	return 16
}

// Jump-table metadata ji (arms in slot 4) as a `leaf-nojt` fn sees it: nil (compare chain) for small switches.
func xaBeLeafNojtJinfo(nojt any, ji any) any {
	if (alTruthy(nojt) && (!(ji == nil)) && (xaListLen(nth(4, ji)) <= xaBeLeafNojtMaxArms())) {
		return nil
	} else {
		return ji
	}
}

// The clone context `#(leaf-ctx c-sym bail-lbl plan [ro-bail-lbl ro-err-blks])` carried by data-map, or nil outside a clone compile.
func xaBeLeafCtxOf(dataMap any) any {
	if (mapp(dataMap) && alHas(dataMap, alSym("xa-leaf-clone-ctx"))) {
		c := alGet(dataMap, alSym("xa-leaf-clone-ctx"))
		if (vecp(c) &&
			((alLen(c) == 4) || (alLen(c) == 6)) &&
			alEq(alVecRef(c, 0), alSym("leaf-ctx")) &&
			stringp(alVecRef(c, 2))) {
			return c
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Lower `(trap "leaf_bail")` on x86-64: routes verified per-site `R8e` AIR block names to `.Lleaf_bail_ro_<c-sym>`
// and every other bailout to strict `.Lleaf_bail_<c-sym>`, else errors outside a clone context.
func xaBeX64LeafBailLower(dataMap any, bname any, st any) any {
	c := xaBeLeafCtxOf(dataMap)
	if (c == nil) {
		panic("x86-64: (trap \"leaf_bail\") lowered outside an explicit internal leaf clone context")
	} else {
		rb := func() any { if (alLen(c) >= 6) { return alVecRef(c, 5) }; return nil }()
		tgt := func() any { if (mapp(rb) && stringp(bname) && alHas(rb, bname)) { return alVecRef(c, 4) }; return alVecRef(c, 2) }()
		return xaBeX64Emit([]any{7, tgt}, st)
	}
}

// Lower `(trap "leaf_bail")` on AArch64: routes verified per-site `R8e` AIR block names to `.Lleaf_bail_ro_<c-sym>`
// and every other bailout to strict `.Lleaf_bail_<c-sym>`, else errors outside a clone context.
func xaBeA64LeafBailLower(dataMap any, bname any, st any) any {
	c := xaBeLeafCtxOf(dataMap)
	if (c == nil) {
		panic("aarch64: (trap \"leaf_bail\") lowered outside an explicit internal leaf clone context")
	} else {
		rb := func() any { if (alLen(c) >= 6) { return alVecRef(c, 5) }; return nil }()
		tgt := func() any { if (mapp(rb) && stringp(bname) && alHas(rb, bname)) { return alVecRef(c, 4) }; return alVecRef(c, 2) }()
		return xaBeA64Emit([]any{alSym("b"), tgt}, st)
	}
}

// Per-division identity tags (Section 3.4 (a)-(d); Sol R2-H1). Inside an explicit clone context ONLY, the selector tags
// the division it just emitted (the newest `div-r`/`idiv-r`, resp. `sdiv`/`udiv`, between the code accumulator of st1
// and the shared tail of st0) with `(xa-div name aloc bloc)`: the AIR division's SSA destination name, which keys the
// validator's per-division witness record, and the resolved locations of its dividend and divisor operands
// (`(gpr . r)`, `(mem . off)`, `(imm . word)`, or `(unk)`). The MIR verifier matches each MIR division to its own record
// and binds the divisor and dividend registers to those locations; the clone drivers strip every tag before encoding,
// and outside a clone context st1 is returned unchanged (ordinary codegen is byte-identical).
func xaBeLeafTagDiv(dataMap any, ops any, d0 any, aloc any, bloc any, st0 any, st1 any) any {
	if ((xaBeLeafCtxOf(dataMap) == nil) || (d0 == nil)) {
		return st1
	} else {
		return alCons(xaBeLeafTagSeg(
			alHead(st1),
			alHead(st0),
			ops,
			[]any{alSym("xa-div"), xaAirVDstName(d0), aloc, bloc},
		), alTail(st1))
	}
}

// Copy of the newest-first accumulator segment xs down to the shared tail old, the newest instruction whose opcode is
// in ops gaining the trailing tag.
func xaBeLeafTagSeg(xs any, old any, ops any, tag any) any {
	return xaBeLeafTagSegAcc(xs, old, ops, tag, nil)
}

func xaBeLeafTagSegAcc(xs any, old any, ops any, tag any, acc any) any {
	if ((xs == nil) || alEq(xs, old)) {
		return xaRevPrepend(acc, xs)
	} else if (pairp(alHead(xs)) && alTruthy(xaBeX64LeafInP(alHead(alHead(xs)), ops))) {
		return xaRevPrepend(acc, alCons(xaAppendFast(alHead(xs), []any{tag}), alTail(xs)))
	} else {
		return xaBeLeafTagSegAcc(alTail(xs), old, ops, tag, alCons(alHead(xs), acc))
	}
}

// Tag location of AIR operand op whose register / slot resolution is xloc (nil for an immediate).
func xaBeLeafOpTagLoc(op any, xloc any) any {
	if (alEq(xaAirVOpTag(op), alSym("imm-i")) &&
		numberp(xaAirVOpArg1(op)) &&
		(!f64p(xaAirVOpArg1(op)))) {
		return alCons(alSym("imm"), alTail(xaBeLeafIvWord(xaAirVOpArg1(op))))
	} else if (pairp(xloc) &&
		alTruthy(xaBeX64LeafInP(alHead(xloc), []any{alSym("gpr"), alSym("mem")})) &&
		numberp(alTail(xloc))) {
		return alCons(alHead(xloc), alTail(xloc))
	} else if (pairp(xloc) &&
		alEq(alHead(xloc), alSym("mem-sp")) &&
		pairp(alTail(xloc)) &&
		numberp(alHead(alTail(xloc)))) {
		return alCons(alSym("mem"), alHead(alTail(xloc)))
	} else {
		return []any{alSym("unk")}
	}
}

// x86-64 selector hook: tag the division just emitted for AIR operands op-a (dividend) and op-b (divisor).
func xaBeX64LeafTagDiv(dataMap any, d0 any, opA any, opB any, locMap any, vmap any, fr any, st0 any, st1 any) any {
	if (xaBeLeafCtxOf(dataMap) == nil) {
		return st1
	} else {
		return xaBeLeafTagDiv(
			dataMap,
			[]any{65, 66, 238},
			d0,
			xaBeLeafOpTagLoc(
				opA,
				func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }(),
			),
			xaBeLeafOpTagLoc(
				opB,
				func() any { if alEq(xaAirVOpTag(opB), alSym("var")) { return xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }(),
			),
			st0,
			st1,
		)
	}
}

// AArch64 selector hook: tag the division just emitted for AIR operands op-a (dividend) and op-b (divisor).
func xaBeA64LeafTagDiv(dataMap any, d0 any, opA any, opB any, locMap any, vmap any, fr any, st0 any, st1 any) any {
	if (xaBeLeafCtxOf(dataMap) == nil) {
		return st1
	} else {
		return xaBeLeafTagDiv(
			dataMap,
			[]any{alSym("sdiv"), alSym("udiv"), alSym("udiv32")},
			d0,
			xaBeLeafOpTagLoc(
				opA,
				func() any { if alEq(xaAirVOpTag(opA), alSym("var")) { return xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) }; return nil }(),
			),
			xaBeLeafOpTagLoc(
				opB,
				func() any { if alEq(xaAirVOpTag(opB), alSym("var")) { return xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) }; return nil }(),
			),
			st0,
			st1,
		)
	}
}

// True when x is a division identity tag `(xa-div name aloc bloc)`.
func xaBeLeafDivTagP(x any) any {
	return (pairp(x) &&
		alEq(alHead(x), alSym("xa-div")) &&
		(xaListLen(x) == 4) &&
		stringp(nth(1, x)) &&
		pairp(nth(2, x)) &&
		pairp(nth(3, x)))
}

// Rebuilt AArch64 3-register instruction new keeping the division identity tag of the instruction old it replaces, so a
// copy-propagation or move fold carries the identity to the MIR verifier (which re-proves the operand binding).
func xaBeLeafKeepDivTag(old any, new_2 any) any {
	if ((xaListLen(old) == 5) && alTruthy(xaBeLeafDivTagP(nth(4, old)))) {
		return xaAppendFast(new_2, []any{nth(4, old)})
	} else {
		return new_2
	}
}

// MIR list xs with every division identity tag removed (the instruction's last element), for final encoding.
func xaBeLeafStripDivTags(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(alHead(xs)) && alTruthy(xaBeLeafDivTagP(xaBeLeafLast(alHead(xs))))) {
		return xaBeLeafStripDivTags(alTail(xs), alCons(xaBeLeafButlast(alHead(xs)), acc))
	} else {
		return xaBeLeafStripDivTags(alTail(xs), alCons(alHead(xs), acc))
	}
}

func xaBeLeafLast(xs any) any {
	if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaBeLeafLast(alTail(xs))
	}
}

func xaBeLeafButlast(xs any) any {
	return reverse(alTail(reverse(xs)))
}

// Build a descriptor (see the file header).
func xaBeLeafMkDesc(isa any, abi any, framedP any, rawP any, cs any, n any, saves any) any {
	return []any{alSym("leaf-frame"), isa, abi, framedP, rawP, cs, n, saves}
}

// Descriptor accessors.
func xaBeLeafDescIsa(d any) any {
	return alVecRef(d, 1)
}

func xaBeLeafDescAbi(d any) any {
	return alVecRef(d, 2)
}

func xaBeLeafDescFramedP(d any) any {
	return alVecRef(d, 3)
}

func xaBeLeafDescRawP(d any) any {
	return alVecRef(d, 4)
}

func xaBeLeafDescCs(d any) any {
	return alVecRef(d, 5)
}

func xaBeLeafDescN(d any) any {
	return alVecRef(d, 6)
}

func xaBeLeafDescSaves(d any) any {
	return alVecRef(d, 7)
}

// The frameless Tier-1 descriptor (no frame, packed entry).
func xaBeLeafFramelessDesc(isa any, abi any) any {
	return xaBeLeafMkDesc(isa, abi, nil, nil, nil, 0, nil)
}

// Round n up to a multiple of 16.
func xaBeLeafAlign16(n any) any {
	return (alWrap((n + 15)) & -16)
}

// Raw-argument save slots `(kind reg off)` for the argument registers `args` (`(kind . reg)` in ABI order), the
// first at offset `top - 8` and each next 8 bytes lower.
func xaBeLeafSaveSlots(args any, top any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafSaveSlots(
			alTail(args),
			alWrap((top - 8)),
			alCons([]any{alHead(alHead(args)), alTail(alHead(args)), alWrap((top - 8))}, acc),
		)
	}
}

// Extract the Wave 4A-3 `"leaf-c-abi"` plan `#(leaf-c-abi cls-list tags td)` from data-map, or nil.
func xaBeLeafCAbiPlan(dataMap any) any {
	c := xaBeLeafCtxOf(dataMap)
	p := func() any { if (c == nil) { return nil }; return alVecRef(c, 3) }()
	if (vecp(p) && (alLen(p) == 4) && alEq(alVecRef(p, 0), alSym("leaf-c-abi"))) {
		return p
	} else {
		return nil
	}
}

// True when any entry `(idx class slot sz)` of `cls-list` is passed on the caller stack (`"stack"`).
func xaBeLeafClsHasStackP(clsList any) any {
	if (clsList == nil) {
		return nil
	} else if alEqual(nth(1, alHead(clsList)), "stack") {
		return true
	} else {
		return xaBeLeafClsHasStackP(alTail(clsList))
	}
}

// Count `(ngpr . nfpr)` register-passed arguments in `cls-list` (never counts `"stack"` entries).
func xaBeLeafClsRegCounts(clsList any, ng any, nf any) any {
	if (clsList == nil) {
		return alCons(ng, nf)
	} else {
		cls := nth(1, alHead(clsList))
		return xaBeLeafClsRegCounts(
			alTail(clsList),
			func() any { if alEqual(cls, "gpr") { return alWrap((ng + 1)) }; return ng }(),
			func() any { if alEqual(cls, "fpr") { return alWrap((nf + 1)) }; return nf }(),
		)
	}
}

// x86-64 descriptor with explicit `force-frame-p` (mandatory for Wave 4A-3 stack-arg leaves): pushes `cs` after
// `push rbp`, then `sub rsp, n` holding the raw-argument slots right below the pushed registers and the `spill`
// bytes of private RA spill slots below them, with `(8 + 8k + n) % 16 == 8` so the body runs with `rsp % 16 == 0`.
func xaBeX64LeafMkDescEx(abi any, cs any, rawP any, args any, spill any, forceFrameP any) any {
	k := xaListLen(cs)
	saves := func() any { if alTruthy(rawP) { return xaBeLeafSaveSlots(args, alWrap((0 - alWrap((8 * k)))), nil) }; return nil }()
	base := alWrap((spill + alWrap((8 * xaListLen(saves)))))
	pad := (alWrap((16 - (alWrap((alWrap((8 * k)) + base)) & 15))) & 15)
	return xaBeLeafMkDesc(
		"x86-64",
		abi,
		alOr(
			rawP,
			func() any {
				return alOr(pairp(cs), func() any { return alOr((spill > 0), func() any { return forceFrameP }) })
			},
		),
		rawP,
		cs,
		alWrap((base + pad)),
		saves,
	)
}

// AArch64 descriptor with explicit `spill` and `force-frame-p`: `n` (16-aligned) holds the `<cs>` pair slots at
// `[x29, #-16]`, ..., the raw-argument slots right below them, and the `spill` bytes of private RA spill slots below.
func xaBeA64LeafMkDescEx(cs any, rawP any, args any, spill any, forceFrameP any) any {
	csBytes := alWrap((16 * alShr(alWrap((xaListLen(cs) + 1)), 1)))
	saves := func() any { if alTruthy(rawP) { return xaBeLeafSaveSlots(args, alWrap((0 - csBytes)), nil) }; return nil }()
	n := xaBeLeafAlign16(alWrap((csBytes + alWrap((alWrap((8 * xaListLen(saves))) + spill)))))
	return xaBeLeafMkDesc(
		"aarch64",
		"aapcs64",
		alOr(
			rawP,
			func() any {
				return alOr(pairp(cs), func() any { return alOr((spill > 0), func() any { return forceFrameP }) })
			},
		),
		rawP,
		cs,
		n,
		saves,
	)
}

// True when register r appears at most once in xs.
func xaBeLeafUniqP(xs any, seen any) any {
	if (xs == nil) {
		return true
	} else if alHas(seen, alHead(xs)) {
		return nil
	} else {
		return xaBeLeafUniqP(alTail(xs), alPut(seen, alHead(xs), true))
	}
}

// True when every save slot of `saves` is 8-byte aligned, inside `[lo, hi)`, and pairwise disjoint (distinct
// offsets of 8-byte slots), and names each `(kind . reg)` once.
func xaBeLeafSavesOkP(saves any, lo any, hi any, offs any, regs any) any {
	if (saves == nil) {
		return true
	} else {
		s := alHead(saves)
		off := nth(2, s)
		key := alCat(alStr(nth(0, s)), ":", alStr(nth(1, s)))
		return alAnd(
			numberp(off),
			func() any {
				return alAnd(
					((off & 7) == 0),
					func() any {
						return alAnd(
							(off >= lo),
							func() any {
								return alAnd(
									(alWrap((off + 8)) <= hi),
									func() any {
										return alAnd(
											(!(alHas(offs, off))),
											func() any {
												return alAnd(
													(!(alHas(regs, key))),
													func() any {
														return alAnd(
															(alEq(nth(0, s), alSym("g")) || alEq(nth(0, s), alSym("f"))),
															func() any {
																return xaBeLeafSavesOkP(alTail(saves), lo, hi, alPut(offs, off, true), alPut(regs, key, true))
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
}

// Allowed callee-saved GPRs of a framed leaf: SysV rbx/r12..r15, Win64 also rdi/rsi, AArch64 x19..x27 ONLY.
func xaBeLeafCsAllowed(isa any, abi any) any {
	if alEqual(isa, "aarch64") {
		return []any{19, 20, 21, 22, 23, 24, 25, 26, 27}
	} else if alEqual(abi, "win64") {
		return []any{3, 6, 7, 12, 13, 14, 15}
	} else {
		return []any{3, 12, 13, 14, 15}
	}
}

// True when every element of xs is in ys.
func xaBeLeafSubsetP(xs any, ys any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xaBeX64LeafInP(alHead(xs), ys)) {
		return xaBeLeafSubsetP(alTail(xs), ys)
	} else {
		return nil
	}
}

// Check a descriptor (Section 3.6): allowed unique callee-saved set, `n` within 4096 B (Win64 Tier 2 within
// 1024 B, its live-qualified cap, swept natively up to N = 1016 B; Section 7.7), ISA alignment (x86-64 `(8k + n) % 16 == 0`; AArch64 `n % 16 == 0`), save slots disjoint and inside the
// private allocation below the callee-saved area, a frameless descriptor carrying nothing.
func xaBeLeafDescOkP(d any, tier any) any {
	isa := xaBeLeafDescIsa(d)
	abi := xaBeLeafDescAbi(d)
	cs := xaBeLeafDescCs(d)
	n := xaBeLeafDescN(d)
	k := xaListLen(cs)
	csBytes := func() any { if alEqual(isa, "aarch64") { return alWrap((16 * alShr(alWrap((k + 1)), 1))) }; return alWrap((8 * k)) }()
	if (!(vecp(d) && alEq(alVecRef(d, 0), alSym("leaf-frame")) && numberp(n) && (n >= 0))) {
		return nil
	} else if (!alTruthy(xaBeLeafDescFramedP(d))) {
		return ((cs == nil) && (n == 0) && (xaBeLeafDescSaves(d) == nil) && (!alTruthy(xaBeLeafDescRawP(d))))
	} else {
		return alAnd(
			xaBeLeafSubsetP(cs, xaBeLeafCsAllowed(isa, abi)),
			func() any {
				return alAnd(
					xaBeLeafUniqP(cs, map[any]any{}),
					func() any {
						return alAnd(
							(n <= func() any { if (alEqual(abi, "win64") && (tier == 2)) { return 1024 }; return 4096 }()),
							func() any {
								return alAnd(
									func() any { if alEqual(isa, "aarch64") { return ((n & 15) == 0) }; return ((alWrap((alWrap((8 * k)) + n)) & 15) == 0) }(),
									func() any {
										return alAnd(
											func() any { if alEqual(isa, "aarch64") { return (n >= csBytes) }; return true }(),
											func() any {
												return alAnd(
													alOr(xaBeLeafDescRawP(d), func() any { return (xaBeLeafDescSaves(d) == nil) }),
													func() any {
														return xaBeLeafSavesOkP(
															xaBeLeafDescSaves(d),
															func() any { if alEqual(isa, "aarch64") { return alWrap((0 - n)) }; return alWrap((0 - alWrap((csBytes + n)))) }(),
															alWrap((0 - csBytes)),
															map[any]any{},
															map[any]any{},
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
}

// Raw-argument registers `(kind . reg)` of params on x86-64 in ABI order: SysV GPRs rdi..r9 and xmm0..7; Win64
// positional slots rcx/rdx/r8/r9 or xmm<pos>.
func xaBeX64LeafArgRegs(params any, win64P any, pos any, gi any, fi any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		f64P := alEqual(xaBeX64ParamFty(alHead(params)), "f64")
		return xaBeX64LeafArgRegs(
			alTail(params),
			win64P,
			alWrap((pos + 1)),
			func() any { if alTruthy(f64P) { return gi }; return alWrap((gi + 1)) }(),
			func() any { if alTruthy(f64P) { return alWrap((fi + 1)) }; return fi }(),
			alCons(func() any {
				if (alTruthy(f64P) && alTruthy(win64P)) {
					return alCons(alSym("f"), pos)
				} else if alTruthy(f64P) {
					return alCons(alSym("f"), fi)
				} else if alTruthy(win64P) {
					return alCons(alSym("g"), nth(pos, []any{1, 2, 8, 9}))
				} else {
					return alCons(alSym("g"), nth(gi, []any{7, 6, 2, 1, 8, 9}))
				}
			}(), acc),
		)
	}
}

// Store (`store-p`) or reload every raw-argument slot of saves (base rbp): `mov [rbp+off], r` / `movsd [rbp+off], x`.
func xaBeX64LeafSlotMoves(saves any, storeP any, acc any) any {
	if (saves == nil) {
		return reverse(acc)
	} else {
		s := alHead(saves)
		gP := alEq(nth(0, s), alSym("g"))
		r := nth(1, s)
		off := nth(2, s)
		return xaBeX64LeafSlotMoves(
			alTail(saves),
			storeP,
			alCons(func() any {
				if (alTruthy(storeP) && alTruthy(gP)) {
					return []any{3, 5, off, r}
				} else if alTruthy(storeP) {
					return []any{96, 5, off, r}
				} else if alTruthy(gP) {
					return []any{2, r, 5, off}
				} else {
					return []any{95, r, 5, off}
				}
			}(), acc),
		)
	}
}

// Framed prologue: `push rbp; mov rbp, rsp; push <cs_1..k>; [sub rsp, n]` then the Tier-2 raw-argument saves.
func xaBeX64LeafPrologue(d any) any {
	return xaAppendFast(
		xaAppendFast([]any{[]any{18, 5}, []any{1, 5, 4}}, xaBeX64LeafPushList(xaBeLeafDescCs(d), nil)),
		xaAppendFast(
			func() any { if (xaBeLeafDescN(d) > 0) { return []any{[]any{12, 4, xaBeLeafDescN(d)}} }; return nil }(),
			func() any { if alTruthy(xaBeLeafDescRawP(d)) { return xaBeX64LeafSlotMoves(xaBeLeafDescSaves(d), true, nil) }; return nil }(),
		),
	)
}

// `push r` for each register of cs, in order.
func xaBeX64LeafPushList(cs any, acc any) any {
	if (cs == nil) {
		return reverse(acc)
	} else {
		return xaBeX64LeafPushList(alTail(cs), alCons([]any{18, alHead(cs)}, acc))
	}
}

// Framed epilogue ending in `tail`: `[add rsp, n;] pop <cs_k..1>; pop rbp; tail`, with nothing after the last pop.
func xaBeX64LeafEpilogue(d any, tail any) any {
	return xaAppendFast(
		func() any { if (xaBeLeafDescN(d) > 0) { return []any{[]any{11, 4, xaBeLeafDescN(d)}} }; return nil }(),
		xaAppendFast(xaBeX64LeafPopRev(xaBeLeafDescCs(d), nil), []any{[]any{19, 5}, tail}),
	)
}

// `pop r` for each register of cs, in reverse push order (the last pushed register is popped first).
func xaBeX64LeafPopRev(cs any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		return xaBeX64LeafPopRev(alTail(cs), alCons([]any{19, alHead(cs)}, acc))
	}
}

// The Tier-2 bailout stub: restore every raw argument, tear the frame down, and `jmp xa_lf_slow_<c-sym>`.
func xaBeX64LeafBailStub(d any, cSym any) any {
	return alCons([]any{0, xaBeLeafBailLbl(cSym)}, xaAppendFast(
		xaBeX64LeafSlotMoves(xaBeLeafDescSaves(d), nil, nil),
		xaBeX64LeafEpilogue(d, []any{7, xaBeLeafSlowLbl(cSym)}),
	))
}

// Replace every `ret` of the swept clone body with the framed epilogue (frameless bodies are returned unchanged).
func xaBeX64LeafFrameRets(body any, d any, acc any) any {
	if (body == nil) {
		return reverse(acc)
	} else if (alTruthy(xaBeLeafDescFramedP(d)) && alEqual(alHead(body), []any{21})) {
		return xaBeX64LeafFrameRets(alTail(body), d, xaRevPrepend(xaBeX64LeafEpilogue(d, []any{21}), acc))
	} else {
		return xaBeX64LeafFrameRets(alTail(body), d, alCons(alHead(body), acc))
	}
}

// The complete `xa_lf_fast_<c-sym>` body: label, prologue (framed), the raw-entry packing `pack` (Tier-2 raw
// convention), the clone with framed returns, and the bailout stub for Tier 2 only.
func xaBeX64LeafFastBody(cSym any, body any, d any, tier any, pack any) any {
	return alCons([]any{0, xaBeLeafFastLbl(cSym)}, xaAppendFast(
		func() any { if alTruthy(xaBeLeafDescFramedP(d)) { return xaBeX64LeafPrologue(d) }; return nil }(),
		xaAppendFast(
			pack,
			xaAppendFast(
				xaBeX64LeafFrameRets(body, d, nil),
				func() any { if (tier == 2) { return xaBeX64LeafBailStub(d, cSym) }; return nil }(),
			),
		),
	))
}

// GPR mask a leaf may touch: SysV rax/rcx/rdx/rsi/rdi/r8..r11, Win64 rax/rcx/rdx/r8..r11, plus the allowed
// callee-saved set when cs-p (a framed leaf saves exactly the ones it uses).
func xaBeX64LeafRmask(win64P any, csP any) any {
	return (func() any { if alTruthy(win64P) { return 3847 }; return 4039 }() | func() any { if alTruthy(csP) { return func() any { if alTruthy(win64P) { return 61640 }; return 61448 }() }; return 0 }())
}

// Bit of GPR r when allowed by rmask, else -1.
func xaBeX64LeafRbit(r any, rmask any) any {
	if (numberp(r) && (r >= 0) && (r <= 15) && (!((rmask & alWrap(alShl(1, r))) == 0))) {
		return alWrap(alShl(1, r))
	} else {
		return -1
	}
}

// OR of the bits of the GPR operands of ins at positions ps (all allowed), or -1.
func xaBeX64LeafRbits(ins any, ps any, rmask any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		b := xaBeX64LeafRbit(nth(alHead(ps), ins), rmask)
		if (b < 0) {
			return -1
		} else {
			return xaBeX64LeafRbits(ins, alTail(ps), rmask, (acc | b))
		}
	}
}

// True when every XMM operand of ins at positions ps passes `xa-be-x64-leaf-xmm-ok-p` (xmm0..5 only on Win64).
func xaBeX64LeafXmmsOkP(ins any, ps any, win64P any) any {
	return alOr(
		(ps == nil),
		func() any {
			return alAnd(
				xaBeX64LeafXmmOkP(nth(alHead(ps), ins), win64P),
				func() any {
					return xaBeX64LeafXmmsOkP(ins, alTail(ps), win64P)
				},
			)
		},
	)
}

// True when x is an int32 displacement or immediate.
func xaBeX64LeafI32P(x any) any {
	return (numberp(x) && (!f64p(x)) && (x >= -2147483648) && (x <= 2147483647))
}

// Displacement of an indexed SIB form (optional 5th field, default 0).
func xaBeX64LeafIdxDisp(ins any) any {
	if (xaListLen(ins) > 4) {
		return nth(4, ins)
	} else {
		return 0
	}
}

// True when r may be a SIB index (never rsp = 4; r12 = 12 is valid with REX.X = 1 per Intel SDM Vol 2 Table 2-3).
func xaBeX64LeafIdxOkP(r any) any {
	return (numberp(r) && (!(alEqual(r, 4))))
}

// Audited x86-64 leaf MIR allowlist (Section 3.3): return the mask of GPRs ins names, or -1 to fail closed.
// Extract optional verified read-only LUT label set from x86-64 mode `mo`, or nil.
func xaBeX64LeafMoRo(mo any) any {
	if (vecp(mo) && (alLen(mo) > 4) && mapp(alVecRef(mo, 4))) {
		return alVecRef(mo, 4)
	} else {
		return nil
	}
}

// Mode predicates for structured leaf memory mode `mm`:
// `nil` (no non-spill memory), `'ro` (read-only LUT loads only), `('alloca . al-sz)` (stack scratch + optional LUT,
// no foreign memory), `t` (FFI foreign memory, no LUT/alloca), `'ffi-ro` (FFI foreign memory + read-only LUT),
// or `('ffi . al-sz)` (FFI foreign memory + stack scratch + optional LUT).
func xaBeLeafMmFfiP(mm any) any {
	return (alEq(mm, true) || alEq(mm, alSym("ffi-ro")) || (pairp(mm) && alEq(alHead(mm), alSym("ffi"))))
}

func xaBeLeafMmAlSz(mm any) any {
	if pairp(mm) {
		return alTail(mm)
	} else {
		return 0
	}
}

func xaBeLeafMmRoOnlyP(mm any) any {
	return alEq(mm, alSym("ro"))
}

// Register-only integer and scalar SSE2 forms over the allowed GPRs and XMMs; with mem-p the base+disp, indexed SIB
// and scalar SSE loads/stores of the catalogue (int32 displacements, index never rsp (r12 allowed via
// REX.X=1), no gs:/fs:, no RIP-relative write); multiply / divide forms (`cqo`, `mul`, `imul`, `div`, `idiv`; never
// `div r32` 238); branches only to clone labels (keys of lm, the bailout label included).
func xaBeX64LeafMirRegs(ins any, lm any, rmask any, win64P any, mo any) any {
	op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
	memP := func() any { if vecp(mo) { return alVecRef(mo, 0) }; return mo }()
	if (!numberp(op)) {
		return -1
	} else if alTruthy(xaBeX64LeafSpillP(ins, mo)) {
		if ((op == 2) || (op == 3)) {
			return xaBeX64LeafRbits(
				ins,
				func() any { if (op == 2) { return []any{1} }; return []any{3} }(),
				rmask,
				0,
			)
		} else if (op == 142) {
			if numberp(nth(3, ins)) {
				return 0
			} else {
				return -1
			}
		} else if alTruthy(xaBeX64LeafXmmsOkP(
			ins,
			func() any { if (op == 95) { return []any{1} }; return []any{3} }(),
			win64P,
		)) {
			return 0
		} else {
			return -1
		}
	} else if alTruthy(xaBeX64LeafStkP(ins, mo, win64P)) {
		if ((op == 2) || (op == 38) || (op == 135)) {
			return xaBeX64LeafRbits(ins, []any{1}, rmask, 0)
		} else if alTruthy(xaBeX64LeafXmmsOkP(ins, []any{1}, win64P)) {
			return 0
		} else {
			return -1
		}
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case 0, 21, 51, 191, 267, 52:
			return 0
		case 5, 6:
			if (stringp(nth(1, ins)) && alHas(lm, nth(2, ins))) {
				return 0
			} else {
				return -1
			}
		case 7, 8:
			if alHas(lm, nth(1, ins)) {
				return 0
			} else {
				return -1
			}
		case 14:
			if (alTruthy(xaBeX64LeafI32P(nth(3, ins))) &&
				((vecp(mo) &&
						(xaBeLeafMmAlSz(memP) > 0) &&
						alEqual(nth(2, ins), 5) &&
						numberp(nth(3, ins)) &&
						(nth(3, ins) < 0) &&
						((nth(3, ins) & 7) == 0) &&
						(nth(3, ins) >= alVecRef(mo, 1)) &&
						(alWrap((nth(3, ins) + 8)) <= alVecRef(mo, 2))) ||
					(!(alEqual(nth(2, ins), 5))))) {
				return xaBeX64LeafRbits(
					ins,
					func() any { if alEqual(nth(2, ins), 5) { return []any{1} }; return []any{1, 2} }(),
					rmask,
					0,
				)
			} else {
				return -1
			}
		case 15:
			ro := xaBeX64LeafMoRo(mo)
			if (alTruthy(ro) && alHas(ro, nth(2, ins))) {
				return xaBeX64LeafRbits(ins, []any{1}, rmask, 0)
			} else {
				return -1
			}
		case 1, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 77, 78, 189, 139, 163, 263:
			return xaBeX64LeafRbits(ins, []any{1, 2}, rmask, 0)
		case 4, 10, 11, 12, 13, 31, 32, 33, 34, 35, 36, 61, 62, 137, 183, 138, 207, 141, 266:
			return xaBeX64LeafRbits(ins, []any{1}, rmask, 0)
		case 57, 58, 67, 63, 64, 65, 66:
			return xaBeX64LeafRbits(ins, []any{1}, rmask, 7)
		case 148:
			return xaBeX64LeafRbits(ins, []any{1, 2, 3}, rmask, 0)
		case 76:
			return xaBeX64LeafRbits(ins, []any{2, 3}, rmask, 0)
		case 140:
			return xaBeX64LeafRbits(ins, []any{2}, rmask, 0)
		case 145:
			if (alEqual(nth(1, ins), 8) || alEqual(nth(1, ins), 16) || alEqual(nth(1, ins), 32)) {
				return xaBeX64LeafRbits(ins, []any{2, 3}, rmask, 0)
			} else {
				return -1
			}
		case 16:
			if alEqual(nth(2, ins), "rt_val_t") {
				return xaBeX64LeafRbits(ins, []any{1}, rmask, 0)
			} else {
				return -1
			}
		case 79, 92:
			if alTruthy(xaBeX64LeafXmmsOkP(ins, []any{1}, win64P)) {
				return xaBeX64LeafRbits(ins, []any{2}, rmask, 0)
			} else {
				return -1
			}
		case 80:
			if alTruthy(xaBeX64LeafXmmsOkP(ins, []any{2}, win64P)) {
				return xaBeX64LeafRbits(ins, []any{1}, rmask, 0)
			} else {
				return -1
			}
		case 83, 86, 87, 88, 89, 90, 91, 94, 152, 168, 184, 185, 195, 116, 117:
			if alTruthy(xaBeX64LeafXmmsOkP(ins, []any{1, 2}, win64P)) {
				return 0
			} else {
				return -1
			}
		default:
			if alTruthy(memP) {
				return xaBeX64LeafMirMemRegs(ins, op, rmask, win64P, memP)
			} else {
				return -1
			}
		}
	}
}

// True when ins is a private RA spill or reload in the clone's own frame: `mov r, [rbp+off]` (2), `mov [rbp+off], r`
// (3), `mov qword [rbp+off], imm32` (142), `movsd x, [rbp+off]` (95) or `movsd [rbp+off], x` (96) with off an 8-aligned
// negative slot of the RA spill range `[lo, hi)` carried by mode mo `#(mem-p lo hi [stk-desc])`.
func xaBeX64LeafSpillP(ins any, mo any) any {
	return alAnd(
		vecp(mo),
		func() any {
			return alAnd(
				pairp(ins),
				func() any {
					return func() any {
						op := alHead(ins)
						base := func() any {
							if alTruthy(xaBeX64LeafInP(op, []any{2, 95})) {
								return nth(2, ins)
							} else if alTruthy(xaBeX64LeafInP(op, []any{3, 96, 142})) {
								return nth(1, ins)
							} else {
								return -1
							}
						}()
						off := func() any {
							if alTruthy(xaBeX64LeafInP(op, []any{2, 95})) {
								return nth(3, ins)
							} else if alTruthy(xaBeX64LeafInP(op, []any{3, 96, 142})) {
								return nth(2, ins)
							} else {
								return nil
							}
						}()
						return (alEqual(base, 5) &&
							numberp(off) &&
							(off < 0) &&
							((off & 7) == 0) &&
							(off >= alVecRef(mo, 1)) &&
							(alWrap((off + 8)) <= alVecRef(mo, 2)))
					}()
				},
			)
		},
	)
}

// True when ins is a read-only Wave 4A-3 caller-stack load `[rbp + 16 + slot]` matching an entry of `stk-desc`
// carried in slot 3 of mode mo (never a store; pair adjacency and exact home/bounds are checked by
// `xa-be-leaf-prefix-ok-ex-p`).
func xaBeX64LeafStkP(ins any, mo any, win64P any) any {
	return alAnd(
		vecp(mo),
		func() any {
			return alAnd(
				(alLen(mo) > 3),
				func() any {
					return alAnd(
						pairp(alVecRef(mo, 3)),
						func() any {
							return alAnd(
								pairp(ins),
								func() any {
									return func() any {
										op := alHead(ins)
										base := func() any { if alTruthy(xaBeX64LeafInP(op, []any{2, 38, 95, 135})) { return nth(2, ins) }; return -1 }()
										disp := func() any { if alEqual(base, 5) { return nth(3, ins) }; return -1 }()
										e := func() any { if (numberp(disp) && (disp >= 16)) { return xaBeLeafStkEntry(alVecRef(mo, 3), disp) }; return nil }()
										return alAnd(
											(!(e == nil)),
											func() any {
												return alAnd(
													(!(alEq(nth(3, e), alSym("dead")))),
													func() any {
														return func() any {
															tag := nth(1, e)
															home := nth(3, e)
															if alEqual(tag, "raw-f64") {
																if (pairp(home) && alEq(alHead(home), alSym("mem"))) {
																	return ((op == 2) && alEqual(nth(1, ins), 11))
																} else {
																	return alAnd((op == 95), func() any { return xaBeX64LeafXmmOkP(nth(1, ins), win64P) })
																}
															} else if (alEqual(tag, "raw-i32") || alEqual(tag, "raw-u32")) {
																return (op == 135)
															} else if alEqual(tag, "raw-bool") {
																return (op == 38)
															} else {
																return (op == 2)
															}
														}()
													},
												)
											},
										)
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Non-spill memory half of `xa-be-x64-leaf-mir-regs` (Section 3.3 MIR catalogue; `'ro` rejects all stores).
func xaBeX64LeafMirMemRegs(ins any, op any, rmask any, win64P any, memP any) any {
	roOnly := xaBeLeafMmRoOnlyP(memP)
	__xar_case_k := op
	switch __xar_case_k {
	case 2, 38, 135, 143, 245, 261:
		if alTruthy(xaBeX64LeafI32P(nth(3, ins))) {
			return xaBeX64LeafRbits(ins, []any{1, 2}, rmask, 0)
		} else {
			return -1
		}
	case 3, 39, 136, 144:
		if ((!alTruthy(roOnly)) && alTruthy(xaBeX64LeafI32P(nth(2, ins)))) {
			return xaBeX64LeafRbits(ins, []any{1, 3}, rmask, 0)
		} else {
			return -1
		}
	case 142:
		if ((!alTruthy(roOnly)) &&
			alTruthy(xaBeX64LeafI32P(nth(2, ins))) &&
			alTruthy(xaBeX64LeafI32P(nth(3, ins)))) {
			return xaBeX64LeafRbits(ins, []any{1}, rmask, 0)
		} else {
			return -1
		}
	case 40, 42, 44, 120, 187, 246, 247:
		if (alTruthy(xaBeX64LeafIdxOkP(nth(3, ins))) && alTruthy(xaBeX64LeafI32P(xaBeX64LeafIdxDisp(ins)))) {
			return xaBeX64LeafRbits(ins, []any{1, 2, 3}, rmask, 0)
		} else {
			return -1
		}
	case 41, 43, 45, 188, 248:
		if ((!alTruthy(roOnly)) &&
			alTruthy(xaBeX64LeafIdxOkP(nth(2, ins))) &&
			alTruthy(xaBeX64LeafI32P(xaBeX64LeafIdxDisp(ins)))) {
			return xaBeX64LeafRbits(ins, []any{1, 2, 3}, rmask, 0)
		} else {
			return -1
		}
	case 95, 114:
		if (alTruthy(xaBeX64LeafI32P(nth(3, ins))) && alTruthy(xaBeX64LeafXmmsOkP(ins, []any{1}, win64P))) {
			return xaBeX64LeafRbits(ins, []any{2}, rmask, 0)
		} else {
			return -1
		}
	case 96, 115:
		if ((!alTruthy(roOnly)) &&
			alTruthy(xaBeX64LeafI32P(nth(2, ins))) &&
			alTruthy(xaBeX64LeafXmmsOkP(ins, []any{3}, win64P))) {
			return xaBeX64LeafRbits(ins, []any{1}, rmask, 0)
		} else {
			return -1
		}
	case 196, 197:
		if (alTruthy(xaBeX64LeafIdxOkP(nth(3, ins))) &&
			alTruthy(xaBeX64LeafI32P(nth(4, ins))) &&
			numberp(nth(5, ins)) &&
			(nth(5, ins) >= 0) &&
			(nth(5, ins) <= 3) &&
			alTruthy(xaBeX64LeafXmmsOkP(ins, []any{1}, win64P))) {
			return xaBeX64LeafRbits(ins, []any{2, 3}, rmask, 0)
		} else {
			return -1
		}
	default:
		return -1
	}
}

// Scan one block up to its first ret/jmp: `(successors . falls-through-p)`, 'fail on a branch outside lm. A branch
// to the bailout label `bail` is an exit (the stub is appended later, only for Tier 2).
func xaBeX64LeafUSuccs(xs any, lm any, bail any, acc any) any {
	if (xs == nil) {
		return alCons(acc, true)
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if alEqual(op, 21) {
			return alCons(acc, nil)
		} else if (alEqual(op, 7) || alEqual(op, 8)) {
			if alTruthy(xaBeLeafBailAnyP(nth(1, ins), bail)) {
				return alCons(acc, nil)
			} else if alHas(lm, nth(1, ins)) {
				return alCons(alCons(nth(1, ins), acc), nil)
			} else {
				return alSym("fail")
			}
		} else if (alEqual(op, 5) || alEqual(op, 6)) {
			if alTruthy(xaBeLeafBailAnyP(nth(2, ins), bail)) {
				return xaBeX64LeafUSuccs(alTail(xs), lm, bail, acc)
			} else if alHas(lm, nth(2, ins)) {
				return xaBeX64LeafUSuccs(alTail(xs), lm, bail, alCons(nth(2, ins), acc))
			} else {
				return alSym("fail")
			}
		} else {
			return xaBeX64LeafUSuccs(alTail(xs), lm, bail, acc)
		}
	}
}

// Unreachable-MIR sweep: mark every block reachable from wl (branches and fallthrough; bailout jumps are exits);
// 'fail when a reachable block falls off the end or branches outside the clone.
func xaBeX64LeafUReach(wl any, bm any, nxt any, lm any, bail any, seen any) any {
	if (wl == nil) {
		return seen
	} else if alTruthy(alGet(seen, alHead(wl))) {
		return xaBeX64LeafUReach(alTail(wl), bm, nxt, lm, bail, seen)
	} else if (!(alHas(bm, alHead(wl)))) {
		return alSym("fail")
	} else {
		sr := xaBeX64LeafUSuccs(alGet(bm, alHead(wl)), lm, bail, nil)
		if alEq(sr, alSym("fail")) {
			return alSym("fail")
		} else if (alTruthy(alTail(sr)) && (!(alHas(nxt, alHead(wl))))) {
			return alSym("fail")
		} else {
			return xaBeX64LeafUReach(
				xaRevPrepend(
					alHead(sr),
					func() any { if alTruthy(alTail(sr)) { return alCons(alGet(nxt, alHead(wl)), alTail(wl)) }; return alTail(wl) }(),
				),
				bm,
				nxt,
				lm,
				bail,
				alPut(seen, alHead(wl), true),
			)
		}
	}
}

// Copy one reachable block up to its first ret/jmp (align16 padding kept after it), renaming branch targets through
// lm (short branches widened), each instruction checked by `xa-be-x64-leaf-mir-regs`. Returns
// `(rev-acc . used-mask)` or 'fail.
func xaBeX64LeafUEmitInsts(xs any, lm any, rmask any, win64P any, memP any, dead any, acc any, used any) any {
	if (xs == nil) {
		return alCons(acc, used)
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if alTruthy(dead) {
			return xaBeX64LeafUEmitInsts(
				alTail(xs),
				lm,
				rmask,
				win64P,
				memP,
				true,
				func() any { if (alEqual(ins, []any{51}) || alEqual(ins, []any{191}) || alEqual(ins, []any{267})) { return alCons(ins, acc) }; return acc }(),
				used,
			)
		} else {
			m := xaBeX64LeafMirRegs(ins, lm, rmask, win64P, memP)
			if (m < 0) {
				return alSym("fail")
			} else if alEqual(op, 21) {
				return xaBeX64LeafUEmitInsts(alTail(xs), lm, rmask, win64P, memP, true, alCons(ins, acc), (used | m))
			} else if (alEqual(op, 7) || alEqual(op, 8)) {
				return xaBeX64LeafUEmitInsts(
					alTail(xs),
					lm,
					rmask,
					win64P,
					memP,
					true,
					alCons([]any{7, alGet(lm, nth(1, ins))}, acc),
					used,
				)
			} else if (alEqual(op, 5) || alEqual(op, 6)) {
				return xaBeX64LeafUEmitInsts(
					alTail(xs),
					lm,
					rmask,
					win64P,
					memP,
					nil,
					alCons([]any{5, nth(1, ins), alGet(lm, nth(2, ins))}, acc),
					used,
				)
			} else {
				return xaBeX64LeafUEmitInsts(alTail(xs), lm, rmask, win64P, memP, nil, alCons(ins, acc), (used | m))
			}
		}
	}
}

// Emit the swept blocks in layout order under their clone labels: `(rev-acc . used-mask)` or 'fail.
func xaBeX64LeafUEmitBlks(blks any, seen any, lm any, rmask any, win64P any, memP any, acc any, used any) any {
	if (blks == nil) {
		return alCons(acc, used)
	} else if (alGet(seen, alHead(alHead(blks))) == nil) {
		return xaBeX64LeafUEmitBlks(alTail(blks), seen, lm, rmask, win64P, memP, acc, used)
	} else {
		r := xaBeX64LeafUEmitInsts(
			alTail(alHead(blks)),
			lm,
			rmask,
			win64P,
			memP,
			nil,
			alCons([]any{0, alGet(lm, alHead(alHead(blks)))}, acc),
			used,
		)
		if alEq(r, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeX64LeafUEmitBlks(alTail(blks), seen, lm, rmask, win64P, memP, alHead(r), alTail(r))
		}
	}
}

// Number of branches to the bailout label left in the swept stream (Tier 2 iff positive).
func xaBeLeafBailRefs(xs any, bail any, n any) any {
	if (xs == nil) {
		return n
	} else if (pairp(alHead(xs)) &&
		((alTruthy(xaBeX64LeafInP(alHead(alHead(xs)), []any{5, 6})) &&
				alTruthy(xaBeLeafBailAnyP(nth(2, alHead(xs)), bail))) ||
			(alTruthy(xaBeX64LeafInP(alHead(alHead(xs)), []any{7, 8})) &&
				alTruthy(xaBeLeafBailAnyP(nth(1, alHead(xs)), bail))))) {
		return xaBeLeafBailRefs(alTail(xs), bail, alWrap((n + 1)))
	} else {
		return xaBeLeafBailRefs(alTail(xs), bail, n)
	}
}

// Callee-saved registers (in cs-order) whose bit is set in used.
func xaBeLeafUsedCs(order any, used any, acc any) any {
	if (order == nil) {
		return reverse(acc)
	} else if (!((used & alWrap(alShl(1, alHead(order)))) == 0)) {
		return xaBeLeafUsedCs(alTail(order), used, alCons(alHead(order), acc))
	} else {
		return xaBeLeafUsedCs(alTail(order), used, acc)
	}
}

// Strip the RA-emitted frame of a spilling clone body: `push rbp; mov rbp, rsp; [push imm;] [sub rsp, S]` at entry and
// `mov rsp, rbp; pop rbp; ret` at every exit (the canonical leaf template replaces both). Returns `#(body h s)` with
// the RA spill slots in `[-(h + s), -h)` (h = 8 with the header push), `#(xs 0 0)` for a frameless body, or 'fail.
func xaBeX64LeafRaUnframe(xs any) any {
	if (!(pairp(xs) && alEqual(alHead(xs), []any{18, 5}))) {
		return []any{xs, 0, 0}
	} else if (!(pairp(alTail(xs)) && alEqual(nth(1, xs), []any{1, 5, 4}))) {
		return alSym("fail")
	} else {
		r1 := alTail(alTail(xs))
		h := func() any { if (pairp(r1) && pairp(alHead(r1)) && alEqual(alHead(alHead(r1)), 20)) { return 8 }; return 0 }()
		r2 := func() any { if (h == 8) { return alTail(r1) }; return r1 }()
		s := func() any {
			if (pairp(r2) &&
				pairp(alHead(r2)) &&
				alEqual(alHead(alHead(r2)), 12) &&
				alEqual(nth(1, alHead(r2)), 4) &&
				numberp(nth(2, alHead(r2)))) {
				return nth(2, alHead(r2))
			} else {
				return 0
			}
		}()
		r3 := func() any { if (s > 0) { return alTail(r2) }; return r2 }()
		if ((!((s & 7) == 0)) || (s > 3840)) {
			return alSym("fail")
		} else {
			return []any{xaBeX64LeafUnframeExits(r3, nil), h, s}
		}
	}
}

// Replace every `mov rsp, rbp; pop rbp; ret` exit with a plain `ret`.
func xaBeX64LeafUnframeExits(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alEqual(alHead(xs), []any{1, 4, 5}) &&
		pairp(alTail(xs)) &&
		alEqual(nth(1, xs), []any{19, 5}) &&
		pairp(alTail(alTail(xs))) &&
		alEqual(nth(2, xs), []any{21})) {
		return xaBeX64LeafUnframeExits(alTail(alTail(alTail(xs))), alCons([]any{21}, acc))
	} else {
		return xaBeX64LeafUnframeExits(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Remap the private negative RA spill slot offsets of a clone body into the descriptor's private spill area: a slot
// `off < 0` of the RA frame (header h) moves to `off + h - 8k - 8 * nsaves` below the callee-saved pushes and the
// raw-argument slots. Positive `[rbp + 16 + slot]` caller-stack argument loads are NEVER modified.
func xaBeX64LeafRemapSpills(xs any, delta any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		return xaBeX64LeafRemapSpills(
			alTail(xs),
			delta,
			alCons(func() any {
				if (alTruthy(xaBeX64LeafInP(op, []any{2, 14, 95})) &&
					alEqual(nth(2, ins), 5) &&
					numberp(nth(3, ins)) &&
					(nth(3, ins) < 0)) {
					return []any{op, nth(1, ins), 5, alWrap((nth(3, ins) + delta))}
				} else if (alTruthy(xaBeX64LeafInP(op, []any{3, 96, 142})) &&
					alEqual(nth(1, ins), 5) &&
					numberp(nth(2, ins)) &&
					(nth(2, ins) < 0)) {
					return []any{op, 5, alWrap((nth(2, ins) + delta)), nth(3, ins)}
				} else {
					return ins
				}
			}(), acc),
		)
	}
}

// Minimum negative `[rbp + off]` spill offset used in xs (0 if none).
func xaBeX64LeafMinNegRbp(xs any, mn any) any {
	if (xs == nil) {
		return mn
	} else {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		off := func() any {
			if (alTruthy(xaBeX64LeafInP(op, []any{2, 14, 95})) &&
				alEqual(nth(2, ins), 5) &&
				numberp(nth(3, ins)) &&
				(nth(3, ins) < 0)) {
				return nth(3, ins)
			} else if (alTruthy(xaBeX64LeafInP(op, []any{3, 96, 142})) &&
				alEqual(nth(1, ins), 5) &&
				numberp(nth(2, ins)) &&
				(nth(2, ins) < 0)) {
				return nth(2, ins)
			} else {
				return 0
			}
		}()
		return xaBeX64LeafMinNegRbp(alTail(xs), func() any { if (off < mn) { return off }; return mn }())
	}
}

// True when x86-64 MIR list xs references private slot `[rbp + off]`.
func xaBeX64LeafUsesRbpOffP(xs any, off any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(func() any {
		ins := alHead(xs)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		return alOr(
			alAnd(
				xaBeX64LeafInP(op, []any{2, 95}),
				func() any {
					return (alEqual(nth(2, ins), 5) && alEqual(nth(3, ins), off))
				},
			),
			func() any {
				return alAnd(
					xaBeX64LeafInP(op, []any{3, 96, 142}),
					func() any {
						return (alEqual(nth(1, ins), 5) && alEqual(nth(2, ins), off))
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xaBeX64LeafUsesRbpOffP(alTail(xs), off)
	}
}

// Verify `stk-desc` matches every `"stack"` entry of canonical classifier `cls-list` paired with `tags` in exact order.
func xaBeLeafStkDescMatchesClsP(stkDesc any, clsList any, tags any) any {
	if ((clsList == nil) || (tags == nil)) {
		return (stkDesc == nil)
	} else if (!(alEqual(nth(1, alHead(clsList)), "stack"))) {
		return xaBeLeafStkDescMatchesClsP(stkDesc, alTail(clsList), alTail(tags))
	} else if (stkDesc == nil) {
		return nil
	} else {
		c := alHead(clsList)
		e := alHead(stkDesc)
		return alAnd(
			pairp(e),
			func() any {
				return alAnd(
					(xaListLen(e) == 4),
					func() any {
						return alAnd(
							alEqual(nth(0, e), alWrap((16 + nth(2, c)))),
							func() any {
								return alAnd(
									alEqual(nth(1, e), alHead(tags)),
									func() any {
										return alAnd(
											alEqual(nth(2, e), nth(3, c)),
											func() any {
												return xaBeLeafStkDescMatchesClsP(alTail(stkDesc), alTail(clsList), alTail(tags))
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
}

// True when any entry of `stk-desc` already has register home `(gpr . r)`.
func xaBeLeafStkHasGprP(stkDesc any, r any) any {
	if (stkDesc == nil) {
		return nil
	} else if alEqual(nth(3, alHead(stkDesc)), alCons(alSym("gpr"), r)) {
		return true
	} else {
		return xaBeLeafStkHasGprP(alTail(stkDesc), r)
	}
}

// Locate the exact straight-line entry caller-stack load of `disp` for `tg` into scratch register `scratch`:
// returns the index right after the load (or `raw-i32` pair), or -1 if absent before any branch/label/terminator.
func xaBeLeafPromoFindLoad(code any, i any, disp any, tg any, isa any, scratch any) any {
	if (i >= alLen(code)) {
		return -1
	} else {
		ins := alVecRef(code, i)
		x64P := alEqual(isa, "x86-64")
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if (!pairp(ins)) {
			return -1
		} else if ((i > 0) && alEqual(op, func() any { if alTruthy(x64P) { return 0 }; return alSym("lbl") }())) {
			return -1
		} else if (alTruthy(x64P) && alEqual(tg, "raw-i32") && alEqual(ins, []any{135, scratch, 5, disp})) {
			if ((alWrap((i + 1)) < alLen(code)) &&
				alEqual(alVecRef(code, alWrap((i + 1))), []any{145, 32, scratch, scratch})) {
				return alWrap((i + 2))
			} else {
				return -1
			}
		} else if (alTruthy(x64P) && alEqual(tg, "raw-u32") && alEqual(ins, []any{135, scratch, 5, disp})) {
			return alWrap((i + 1))
		} else if (alTruthy(x64P) && alEqual(tg, "raw-bool") && alEqual(ins, []any{38, scratch, 5, disp})) {
			return alWrap((i + 1))
		} else if (alTruthy(x64P) &&
			(!(alEqual(tg, "raw-i32"))) &&
			(!(alEqual(tg, "raw-u32"))) &&
			(!(alEqual(tg, "raw-bool"))) &&
			alEqual(ins, []any{2, scratch, 5, disp})) {
			return alWrap((i + 1))
		} else if ((!alTruthy(x64P)) &&
			alEqual(tg, "raw-i32") &&
			alEqual(ins, []any{alSym("ldrsw-x"), scratch, 29, disp})) {
			return alWrap((i + 1))
		} else if ((!alTruthy(x64P)) &&
			alEqual(tg, "raw-u32") &&
			alEqual(ins, []any{alSym("ldr-w"), scratch, 29, disp})) {
			return alWrap((i + 1))
		} else if ((!alTruthy(x64P)) &&
			alEqual(tg, "raw-bool") &&
			alEqual(ins, []any{alSym("ldr-b"), scratch, 29, disp})) {
			return alWrap((i + 1))
		} else if ((!alTruthy(x64P)) &&
			(!(alEqual(tg, "raw-i32"))) &&
			(!(alEqual(tg, "raw-u32"))) &&
			(!(alEqual(tg, "raw-bool"))) &&
			alEqual(ins, []any{alSym("ldr-x"), scratch, 29, disp})) {
			return alWrap((i + 1))
		} else if (alTruthy(xaBeLeafMirTermP(ins, isa)) || (!(xaBeLeafMirBrLbl(ins, isa) == nil))) {
			return -1
		} else {
			return xaBeLeafPromoFindLoad(code, alWrap((i + 1)), disp, tg, isa, scratch)
		}
	}
}

// Skip 0..fuel straight-line in-place scratch tag-conversion ops starting at index j.
func xaBeLeafPromoSkipConv(code any, j any, isa any, fuel any) any {
	if ((j >= alLen(code)) || (fuel <= 0)) {
		return j
	} else if alTruthy(func() any { if alEqual(isa, "x86-64") { return xaBeLeafX64R11ConvP(alVecRef(code, j)) }; return xaBeLeafA64X16ConvP(alVecRef(code, j)) }()) {
		return xaBeLeafPromoSkipConv(code, alWrap((j + 1)), isa, alWrap((fuel - 1)))
	} else {
		return j
	}
}

// True when `ins` is a read-only frame-pointer load (`[rbp + disp]` on x86-64, `[x29, #disp]` on AArch64) into a
// non-frame register. Every other instruction touching `rbp`/`rsp` (x86-64) or `x29`/`x30`/`sp` (AArch64), including
// ANY private stack store (GPR, FPR, vector, narrow, wide, pair, immediate, indexed, push, RMW, or address-taking
// `lea`/`add` of `rbp`/`x29`/`sp`), is rejected by `xa-be-leaf-promo-priv-store-p`.
func xaBeLeafPromoFpLoadP(ins any, isa any) any {
	return alAnd(
		pairp(ins),
		func() any {
			return func() any {
				op := alHead(ins)
				if alEqual(isa, "x86-64") {
					return alAnd(
						xaBeX64LeafInP(op, []any{2, 38, 95, 135}),
						func() any {
							return (alEqual(nth(2, ins), 5) &&
								numberp(nth(3, ins)) &&
								((op == 95) || (!(alTruthy(xaBeLeafX64FpSpP(nth(1, ins)))))))
						},
					)
				} else {
					return alAnd(
						xaBeX64LeafInP(
							op,
							[]any{
								alSym("ldr-x"),
								alSym("ldr-w"),
								alSym("ldrsw-x"),
								alSym("ldr-b"),
								alSym("ldr-d"),
								alSym("ldur-x"),
								alSym("ldur-d"),
							},
						),
						func() any {
							return alAnd(
								alEqual(nth(2, ins), 29),
								func() any {
									return alAnd(
										numberp(nth(3, ins)),
										func() any {
											return alOr(
												xaBeX64LeafInP(op, []any{alSym("ldr-d"), alSym("ldur-d")}),
												func() any {
													return (!(alTruthy(xaBeLeafA64FpSpP(nth(1, ins)))))
												},
											)
										},
									)
								},
							)
						},
					)
				}
			}()
		},
	)
}

// True when `ins` is ANY private stack store or other forbidden frame/stack-pointer access (GPR, FPR, vector,
// narrow, wide, pair, immediate, indexed, push/pop/call/probe, RMW, or address-taking `lea`/`add` of `rbp`/`rsp`/
// `x29`/`x30`/`sp`): rejects promotion unconditionally with zero copy-tracking heuristics (Sol-R3-H1 / Opus-R3-L1).
func xaBeLeafPromoPrivStoreP(ins any, isa any) any {
	if (!pairp(ins)) {
		return true
	} else if alTruthy(xaBeLeafPromoFpLoadP(ins, isa)) {
		return nil
	} else if alEqual(isa, "x86-64") {
		return xaBeLeafX64TouchesFpSpP(ins)
	} else {
		return xaBeLeafA64TouchesFpSpP(ins)
	}
}

// Update scratch-liveness across known leaf MIR instruction `ins`: returns `'keep`, `'kill` (writes `scratch`),
// or `'bad` on any unknown opcode (fail closed). No copy-alias heuristics are needed because ANY reachable private
// stack store after the promoted load rejects promotion unconditionally.
func xaBeLeafPromoStep(ins any, isa any, scratch any) any {
	if (!pairp(ins)) {
		return alSym("bad")
	} else {
		op := alHead(ins)
		if alEqual(isa, "x86-64") {
			if (!numberp(op)) {
				return alSym("bad")
			} else {
				__xar_case_k := op
				switch __xar_case_k {
				case 0, 5, 6, 7, 8, 21, 51, 191, 267, 10, 13, 22, 28, 91, 3, 39, 136, 144, 142, 41, 43, 45, 188, 248, 96, 115, 83, 86, 87, 88, 89, 90, 94, 95, 114, 116, 117, 152, 168, 184, 185, 195, 196, 197, 79, 92:
					return alSym("keep")
				case 63, 64, 65, 66:
					if (alEqual(scratch, 0) || alEqual(scratch, 2)) {
						return alSym("kill")
					} else {
						return alSym("keep")
					}
				case 52:
					if alEqual(scratch, 2) {
						return alSym("kill")
					} else {
						return alSym("keep")
					}
				case 76, 140, 145:
					if alEqual(nth(2, ins), scratch) {
						return alSym("kill")
					} else {
						return alSym("keep")
					}
				case 1, 2, 4, 11, 12, 14, 15, 16, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 56, 57, 58, 61, 62, 67, 69, 77, 78, 80, 120, 135, 137, 138, 139, 141, 143, 148, 163, 183, 187, 189, 207, 245, 246, 247, 261, 266:
					if alEqual(nth(1, ins), scratch) {
						return alSym("kill")
					} else {
						return alSym("keep")
					}
				default:
					return alSym("bad")
				}
			}
		} else if (!symbolp(op)) {
			return alSym("bad")
		} else {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("nop"), alSym("ret"), alSym("b"), alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("cmp-i"), alSym("cmn-i"), alSym("cmp-i12"), alSym("cmn-i12"), alSym("tst-bm"), alSym("tst-bm0"), alSym("ccmp-i"), alSym("cmp-r"), alSym("cmp-r-asr63"), alSym("tst-r"), alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"), alSym("str-x"), alSym("str-w"), alSym("str-h"), alSym("str-b"), alSym("stur-x"), alSym("stur-w"), alSym("stur-h"), alSym("stur-b"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("stp-off"), alSym("ldr-d"), alSym("ldr-s"), alSym("ldur-d"), alSym("ldur-s"), alSym("str-d"), alSym("str-s"), alSym("stur-d"), alSym("stur-s"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("str-rd"), alSym("str-rs"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("frintm-d"), alSym("frintp-d"), alSym("frintz-d"), alSym("fmov-dd"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("fmadd-d"), alSym("fmsub-d"), alSym("fcmp-d"), alSym("fcsel-d"), alSym("fmov-dx"), alSym("scvtf-dx"), alSym("v-movi0"), alSym("fmov-di"):
				return alSym("keep")
			case alSym("ldp-off"):
				if (alEqual(nth(1, ins), scratch) || alEqual(nth(2, ins), scratch)) {
					return alSym("kill")
				} else {
					return alSym("keep")
				}
			case alSym("mov-rr"), alSym("movz"), alSym("movn"), alSym("movk"), alSym("neg-r"), alSym("mvn-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("ror-i32"), alSym("ror-i64"), alSym("ubfm"), alSym("sbfm"), alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("and-bm0"), alSym("orr-bm0"), alSym("eor-bm0"), alSym("add-r"), alSym("sub-r"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("orn-r"), alSym("eor-r"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("sdiv"), alSym("udiv"), alSym("madd"), alSym("msub"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("adds-r"), alSym("subs-r"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("cset"), alSym("adr-ldr-x"), alSym("adr-lbl-add"), alSym("fmov-xd"), alSym("ldr-x"), alSym("ldr-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("ldrsb-x"), alSym("ldur-x"), alSym("ldur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldr-rh"), alSym("ldr-rb"), alSym("ldrsw-rx"), alSym("ldrsh-rx"), alSym("ldrsb-rx"):
				if alEqual(nth(1, ins), scratch) {
					return alSym("kill")
				} else {
					return alSym("keep")
				}
			default:
				return alSym("bad")
			}
		}
	}
}

// Forward CFG walk from `j1` (right after a promoted candidate load + in-place conversions): visits EVERY instruction
// reachable from `j1` (never stopping on scratch kill), rejects immediately on ANY private stack store (GPR, FPR,
// vector, narrow, wide, pair, immediate, indexed, push, RMW, or any non-load access to `rbp`/`rsp`/`x29`/`x30`/`sp`)
// or any unknown opcode / bad branch / fall-off, and requires `scratch` to actually be read before overwrite on at
// least one path (blocking omitted/dead stores).
func xaBeLeafPromoWalk(code any, wl any, isa any, scratch any, lbls any, bail any, seen any, anyRead any) any {
	if (wl == nil) {
		return anyRead
	} else {
		i := alHead(alHead(wl))
		live := alTail(alHead(wl))
		rest := alTail(wl)
		bit := func() any { if alTruthy(live) { return 2 }; return 1 }()
		if ((i < 0) || (i >= alLen(code))) {
			return nil
		} else {
			old := func() any { if alHas(seen, i) { return alGet(seen, i) }; return 0 }()
			if (!((old & bit) == 0)) {
				return xaBeLeafPromoWalk(code, rest, isa, scratch, lbls, bail, seen, anyRead)
			} else {
				seen1 := alPut(seen, i, (old | bit))
				ins := alVecRef(code, i)
				x64P := alEqual(isa, "x86-64")
				op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
				if (!pairp(ins)) {
					return nil
				} else if alEqual(op, func() any { if alTruthy(x64P) { return 0 }; return alSym("lbl") }()) {
					return xaBeLeafPromoWalk(
						code,
						alCons(alCons(alWrap((i + 1)), live), rest),
						isa,
						scratch,
						lbls,
						bail,
						seen1,
						anyRead,
					)
				} else if alTruthy(xaBeLeafPromoPrivStoreP(ins, isa)) {
					return nil
				} else {
					rdHit := alAnd(
						live,
						func() any {
							return func() any { if alTruthy(x64P) { return xaBeX64LeafReadsRegP(ins, scratch) }; return xaBeA64LeafReadsGprP(ins, scratch) }()
						},
					)
					ar1 := alOr(anyRead, func() any { return rdHit })
					st := xaBeLeafPromoStep(ins, isa, scratch)
					live1 := alAnd(live, func() any { return alEq(st, alSym("keep")) })
					l := xaBeLeafMirBrLbl(ins, isa)
					bailP := xaBeLeafBailAnyP(l, bail)
					if alEq(st, alSym("bad")) {
						return nil
					} else if alTruthy(xaBeLeafMirTermP(ins, isa)) {
						if ((l == nil) || alTruthy(bailP)) {
							return xaBeLeafPromoWalk(code, rest, isa, scratch, lbls, bail, seen1, ar1)
						} else if alHas(lbls, l) {
							return xaBeLeafPromoWalk(
								code,
								alCons(alCons(alGet(lbls, l), live1), rest),
								isa,
								scratch,
								lbls,
								bail,
								seen1,
								ar1,
							)
						} else {
							return nil
						}
					} else if (!(l == nil)) {
						if alTruthy(bailP) {
							return xaBeLeafPromoWalk(
								code,
								alCons(alCons(alWrap((i + 1)), live1), rest),
								isa,
								scratch,
								lbls,
								bail,
								seen1,
								ar1,
							)
						} else if alHas(lbls, l) {
							return xaBeLeafPromoWalk(
								code,
								alCons(alCons(alWrap((i + 1)), live1), alCons(alCons(alGet(lbls, l), live1), rest)),
								isa,
								scratch,
								lbls,
								bail,
								seen1,
								ar1,
							)
						} else {
							return nil
						}
					} else {
						return xaBeLeafPromoWalk(
							code,
							alCons(alCons(alWrap((i + 1)), live1), rest),
							isa,
							scratch,
							lbls,
							bail,
							seen1,
							ar1,
						)
					}
				}
			}
		}
	}
}

// True iff a non-`raw-f64` spilled parameter whose RA slot disappeared from `code` is a genuine peephole-forwarded
// scratch home: its exact caller-stack load into `scratch` sits in the straight-line entry prefix, NO private stack
// store of any kind is reachable after the promoted load, and `scratch` is actually read before kill.
func xaBeLeafPromoForwardedP(code any, disp any, tg any, isa any, scratch any, lbls any, bail any) any {
	x64P := alEqual(isa, "x86-64")
	lbl0P := ((alLen(code) > 0) &&
		pairp(alVecRef(code, 0)) &&
		alEqual(alHead(alVecRef(code, 0)), func() any { if alTruthy(x64P) { return 0 }; return alSym("lbl") }()))
	j0 := xaBeLeafPromoFindLoad(
		code,
		func() any { if alTruthy(lbl0P) { return 1 }; return 0 }(),
		disp,
		tg,
		isa,
		scratch,
	)
	if (j0 < 0) {
		return nil
	} else {
		j1 := xaBeLeafPromoSkipConv(code, j0, isa, func() any { if alTruthy(x64P) { return 4 }; return 3 }())
		return xaBeLeafPromoWalk(code, []any{alCons(j1, true)}, isa, scratch, lbls, bail, map[any]any{}, nil)
	}
}

// Remap any `(mem . ra-off)` spill homes in `stk-desc` by `delta` into final descriptor offsets; when a non-`raw-f64`
// integer/bool/ptr RA spill slot was genuinely eliminated by peephole forwarding into scratch register `scratch`
// (at most ONE promoted home per scratch register, ZERO reachable private stack stores after the promoted load, and
// scratch actually read before kill), promote its exact home to `(gpr . scratch)`. Never promotes `raw-f64`.
func xaBeLeafRemapStkDescBodyEx(stkDesc any, delta any, body any, isa any, scratch any, bail any) any {
	code := xaAirListToVec(body)
	lbls := xaBeLeafMirLabels(
		code,
		0,
		func() any { if alEqual(isa, "x86-64") { return 0 }; return alSym("lbl") }(),
		map[any]any{},
	)
	pused := xaBeLeafStkHasGprP(stkDesc, scratch)
	return xaBeLeafRemapStkDescLoop(stkDesc, delta, body, code, isa, scratch, lbls, bail, pused, nil)
}

func xaBeLeafRemapStkDescLoop(stkDesc any, delta any, body any, code any, isa any, scratch any, lbls any, bail any, pused any, acc any) any {
	if (stkDesc == nil) {
		return reverse(acc)
	} else {
		e := alHead(stkDesc)
		disp := nth(0, e)
		tg := nth(1, e)
		h := nth(3, e)
		promo := alAnd(
			(!alTruthy(pused)),
			func() any {
				return alAnd(
					pairp(h),
					func() any {
						return alAnd(
							alEq(alHead(h), alSym("mem")),
							func() any {
								return alAnd(
									(!(alEqual(tg, "raw-f64"))),
									func() any {
										return alAnd(
											(!(alTruthy(func() any { if alEqual(isa, "x86-64") { return xaBeX64LeafUsesRbpOffP(body, alTail(h)) }; return xaBeA64LeafUsesFpOffP(body, alTail(h)) }()))),
											func() any {
												return xaBeLeafPromoForwardedP(code, disp, tg, isa, scratch, lbls, bail)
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
		h1 := func() any {
			if (!(pairp(h) && alEq(alHead(h), alSym("mem")))) {
				return h
			} else if alTruthy(promo) {
				return alCons(alSym("gpr"), scratch)
			} else {
				return alCons(alSym("mem"), alWrap((alTail(h) + delta)))
			}
		}()
		return xaBeLeafRemapStkDescLoop(
			alTail(stkDesc),
			delta,
			body,
			code,
			isa,
			scratch,
			lbls,
			bail,
			alOr(pused, func() any { return promo }),
			alCons([]any{disp, tg, nth(2, e), h1}, acc),
		)
	}
}

// True when provenance tag `v` tracks a restricted pointer (`'ro`, `'al`, or poisoned `'bad-al`).
func xaBeLeafProvTrackedP(v any) any {
	return (alEq(v, alSym("ro")) || alEq(v, alSym("bad-al")) || (pairp(v) && alEq(alHead(v), alSym("al"))))
}

// True when any tracked negative private spill slot `s < 0` in `pt` overlaps frame range `[lo, hi)`.
func xaBeLeafProvOvlpSpillP(pt any, lo any, hi any, ks any) any {
	if (ks == nil) {
		return nil
	} else if ((alHead(ks) < 0) &&
		alTruthy(xaBeLeafProvTrackedP(alGet(pt, alHead(ks)))) &&
		(alHead(ks) < hi) &&
		((alHead(ks) + 8) > lo)) {
		return true
	} else {
		return xaBeLeafProvOvlpSpillP(pt, lo, hi, alTail(ks))
	}
}

// Check a base+disp memory access of `sz` bytes through tag `tg` (`'al` carries `(list 'al base-off rem)`).
func xaBeLeafProvMemOkP(pt any, tg any, disp any, sz any, storeP any, ffiP any) any {
	if alEq(tg, alSym("bad-al")) {
		return nil
	} else if alEq(tg, alSym("ro")) {
		return (!alTruthy(storeP))
	} else if (pairp(tg) && alEq(alHead(tg), alSym("al"))) {
		d := nth(1, tg)
		rem := nth(2, tg)
		return alAnd(
			numberp(disp),
			func() any {
				return alAnd(
					(disp >= 0),
					func() any {
						return alAnd(
							((disp + sz) <= rem),
							func() any {
								return alOr(
									storeP,
									func() any {
										return (!(alTruthy(xaBeLeafProvOvlpSpillP(pt, (d + disp), ((d + disp) + sz), mapKeys(pt)))))
									},
								)
							},
						)
					},
				)
			},
		)
	} else {
		return ffiP
	}
}

// Check an indexed memory access `[base + idx*sc + disp]` of `sz` bytes symmetrically across `tb` and `ti`.
func xaBeLeafProvIdxOkP(pt any, tb any, ti any, disp any, sc any, sz any, storeP any, ffiP any) any {
	if (alEq(tb, alSym("bad-al")) || alEq(ti, alSym("bad-al"))) {
		return nil
	} else if (alTruthy(xaBeLeafProvTrackedP(tb)) && alTruthy(xaBeLeafProvTrackedP(ti))) {
		return nil
	} else if alEq(tb, alSym("ro")) {
		return (!alTruthy(storeP))
	} else if alEq(ti, alSym("ro")) {
		return ((!alTruthy(storeP)) && (sc == 1))
	} else if (pairp(tb) && alEq(alHead(tb), alSym("al"))) {
		d := nth(1, tb)
		rem := nth(2, tb)
		if (pairp(ti) && alEq(alHead(ti), alSym("k"))) {
			eo := (disp + (alTail(ti) * sc))
			return alAnd(
				(eo >= 0),
				func() any {
					return alAnd(
						((eo + sz) <= rem),
						func() any {
							return alOr(
								storeP,
								func() any {
									return (!(alTruthy(xaBeLeafProvOvlpSpillP(pt, (d + eo), ((d + eo) + sz), mapKeys(pt)))))
								},
							)
						},
					)
				},
			)
		} else {
			return alAnd(
				numberp(disp),
				func() any {
					return alAnd(
						(disp >= 0),
						func() any {
							return alAnd(
								((disp + sz) <= rem),
								func() any {
									return alOr(
										storeP,
										func() any {
											return (!(alTruthy(xaBeLeafProvOvlpSpillP(pt, d, (d + rem), mapKeys(pt)))))
										},
									)
								},
							)
						},
					)
				},
			)
		}
	} else if (pairp(ti) && alEq(alHead(ti), alSym("al"))) {
		d := nth(1, ti)
		rem := nth(2, ti)
		if (!(sc == 1)) {
			return nil
		} else if (pairp(tb) && alEq(alHead(tb), alSym("k"))) {
			eo := (disp + alTail(tb))
			return alAnd(
				(eo >= 0),
				func() any {
					return alAnd(
						((eo + sz) <= rem),
						func() any {
							return alOr(
								storeP,
								func() any {
									return (!(alTruthy(xaBeLeafProvOvlpSpillP(pt, (d + eo), ((d + eo) + sz), mapKeys(pt)))))
								},
							)
						},
					)
				},
			)
		} else {
			return alAnd(
				numberp(disp),
				func() any {
					return alAnd(
						(disp >= 0),
						func() any {
							return alAnd(
								((disp + sz) <= rem),
								func() any {
									return alOr(
										storeP,
										func() any {
											return (!(alTruthy(xaBeLeafProvOvlpSpillP(pt, d, (d + rem), mapKeys(pt)))))
										},
									)
								},
							)
						},
					)
				},
			)
		}
	} else {
		return ffiP
	}
}

// Advance a provenance tag by constant byte offset `imm` (out-of-range `'al` offset poisons to `'bad-al`).
func xaBeLeafProvOff(tg any, imm any) any {
	if alEq(tg, alSym("bad-al")) {
		return alSym("bad-al")
	} else if alEq(tg, alSym("ro")) {
		return alSym("ro")
	} else if (pairp(tg) && alEq(alHead(tg), alSym("al"))) {
		if (numberp(imm) && (!f64p(imm)) && (imm >= 0) && (imm < nth(2, tg))) {
			return []any{alSym("al"), (nth(1, tg) + imm), (nth(2, tg) - imm)}
		} else {
			return alSym("bad-al")
		}
	} else {
		return nil
	}
}

// Combine two operands under `add`/`lea`/`add-r`/`add-r-lsl` (`t1 + t2 * sc + disp`); adding a non-constant
// register to `'al` or combining two tracked pointers poisons to `'bad-al`.
func xaBeLeafProvComb(t1 any, t2 any, disp any, sc any) any {
	if (alEq(t1, alSym("bad-al")) || alEq(t2, alSym("bad-al"))) {
		return alSym("bad-al")
	} else if (alTruthy(xaBeLeafProvTrackedP(t1)) && alTruthy(xaBeLeafProvTrackedP(t2))) {
		return alSym("bad-al")
	} else if alEq(t1, alSym("ro")) {
		return alSym("ro")
	} else if alEq(t2, alSym("ro")) {
		if (sc == 1) {
			return alSym("ro")
		} else {
			return alSym("bad-al")
		}
	} else if (pairp(t1) && alEq(alHead(t1), alSym("al"))) {
		if (pairp(t2) && alEq(alHead(t2), alSym("k"))) {
			return xaBeLeafProvOff(t1, (disp + (alTail(t2) * sc)))
		} else {
			return alSym("bad-al")
		}
	} else if (pairp(t2) && alEq(alHead(t2), alSym("al"))) {
		if ((sc == 1) && pairp(t1) && alEq(alHead(t1), alSym("k"))) {
			return xaBeLeafProvOff(t2, (disp + alTail(t1)))
		} else {
			return alSym("bad-al")
		}
	} else {
		return nil
	}
}

// Map update helper deleting key `k` when `v` is nil.
func xaBeLeafProvSet(pt any, k any, v any) any {
	if (v == nil) {
		if alHas(pt, k) {
			return alDel(pt, k)
		} else {
			return pt
		}
	} else {
		return alPut(pt, k, v)
	}
}

// Poison tracked negative private spill slots overlapping `[lo, hi)` to `'bad-al` (and drop overlapping constants)
// on any store through an `'al` pointer; disjoint RA spill slots outside `[lo, hi)` keep their exact provenance.
func xaBeLeafProvClrSpills(pt any, lo any, hi any, ks any) any {
	if (ks == nil) {
		return pt
	} else {
		k := alHead(ks)
		return xaBeLeafProvClrSpills(
			func() any { if ((k < 0) && (k < hi) && ((k + 8) > lo)) { return func() any { if alTruthy(xaBeLeafProvTrackedP(alGet(pt, k))) { return alPut(pt, k, alSym("bad-al")) }; return alDel(pt, k) }() }; return pt }(),
			lo,
			hi,
			alTail(ks),
		)
	}
}

// True when `ins` reads any tracked GPR (`'ro`, `'al`, `'bad-al`) present in `pt`.
func xaBeLeafProvReadsTrP(ins any, pt any, isa any, ks any) any {
	if (ks == nil) {
		return nil
	} else if ((alHead(ks) >= 0) &&
		alTruthy(xaBeLeafProvTrackedP(alGet(pt, alHead(ks)))) &&
		alTruthy(func() any { if alEqual(isa, "x86-64") { return xaBeX64LeafReadsRegP(ins, alHead(ks)) }; return xaBeA64LeafReadsGprP(ins, alHead(ks)) }())) {
		return true
	} else {
		return xaBeLeafProvReadsTrP(ins, pt, isa, alTail(ks))
	}
}

// GPRs written by an x86-64 MIR instruction (for conservative kill/poison).
func xaBeLeafX64Gw(ins any) any {
	op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
	if (!numberp(op)) {
		return nil
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case 0, 5, 6, 7, 8, 21, 51, 191, 267, 10, 13, 22, 28, 91, 3, 39, 136, 144, 142, 41, 43, 45, 188, 248, 96, 115, 83, 86, 87, 88, 89, 90, 94, 95, 114, 116, 117, 152, 168, 184, 185, 195, 196, 197, 79, 92, 263:
			return nil
		case 63, 64, 65, 66:
			return []any{0, 2}
		case 52:
			return []any{2}
		case 76, 140, 145:
			return []any{nth(2, ins)}
		default:
			return []any{nth(1, ins)}
		}
	}
}

// Apply kill or `'bad-al` poison to every GPR written by `ins` (never washes tracked provenance out to nil).
func xaBeLeafProvKillWs(pt any, ws any, pois any) any {
	if (ws == nil) {
		return pt
	} else {
		return xaBeLeafProvKillWs(
			func() any {
				if (numberp(alHead(ws)) && (alHead(ws) >= 0)) {
					return xaBeLeafProvSet(
						pt,
						alHead(ws),
						func() any { if alTruthy(pois) { return alSym("bad-al") }; return nil }(),
					)
				} else {
					return pt
				}
			}(),
			alTail(ws),
			pois,
		)
	}
}

func xaBeLeafProvKill(pt any, ins any, isa any) any {
	ws := func() any { if alEqual(isa, "x86-64") { return xaBeLeafX64Gw(ins) }; return xaBeA64LeafGw(ins) }()
	if (ws == nil) {
		return pt
	} else {
		return xaBeLeafProvKillWs(pt, ws, xaBeLeafProvReadsTrP(ins, pt, isa, mapKeys(pt)))
	}
}

// Monotone lattice meet over the UNION of keys: any mismatch involving a tracked tag produces `'bad-al`.
func xaBeLeafProvMeetVal(va any, vb any) any {
	if alEqual(va, vb) {
		return va
	} else if (pairp(va) &&
		alEq(alHead(va), alSym("al")) &&
		pairp(vb) &&
		alEq(alHead(vb), alSym("al")) &&
		alEqual(nth(1, va), nth(1, vb))) {
		return []any{
			alSym("al"),
			nth(1, va),
			func() any { if (nth(2, va) < nth(2, vb)) { return nth(2, va) }; return nth(2, vb) }(),
		}
	} else if (alTruthy(xaBeLeafProvTrackedP(va)) || alTruthy(xaBeLeafProvTrackedP(vb))) {
		return alSym("bad-al")
	} else {
		return nil
	}
}

func xaBeLeafProvMeetKs(a any, b any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		v := xaBeLeafProvMeetVal(
			func() any { if alHas(a, k) { return alGet(a, k) }; return nil }(),
			func() any { if alHas(b, k) { return alGet(b, k) }; return nil }(),
		)
		return xaBeLeafProvMeetKs(
			a,
			b,
			alTail(ks),
			func() any { if (v == nil) { return acc }; return alPut(acc, k, v) }(),
		)
	}
}

func xaBeLeafProvMeet(a any, b any) any {
	return xaBeLeafProvMeetKs(a, b, mapKeys(b), xaBeLeafProvMeetKs(a, b, mapKeys(a), map[any]any{}))
}

func xaBeLeafProvEqP(a any, b any) any {
	return alAnd((alLen(a) == alLen(b)), func() any { return xaBeLeafProvEqKs(a, b, mapKeys(a)) })
}

func xaBeLeafProvEqKs(a any, b any, ks any) any {
	if (ks == nil) {
		return true
	} else if (alHas(b, alHead(ks)) && alEqual(alGet(a, alHead(ks)), alGet(b, alHead(ks)))) {
		return xaBeLeafProvEqKs(a, b, alTail(ks))
	} else {
		return nil
	}
}

// Exact x86-64 byte width and SIB scale matching `src/xa_ir_asm.aln` (`197` is 4-byte `movss` load).
func xaBeLeafX64MemSz(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 38, 39, 40, 41:
		return 1
	case 143, 144, 245, 246:
		return 2
	case 135, 136, 42, 43, 120, 247, 248, 114, 115, 197, 261:
		return 4
	case 2, 3, 142, 44, 45, 187, 188, 95, 96, 196:
		return 8
	default:
		return 0
	}
}

func xaBeLeafX64SibSc(ins any, op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 42, 43, 120:
		return 4
	case 44, 45:
		return 8
	case 196, 197:
		return alWrap(alShl(1, nth(5, ins)))
	default:
		return 1
	}
}

// Single-instruction provenance transfer for x86-64 MIR.
func xaBeLeafProvStepX64(ins any, pt any, ffiP any, alSz any, hi any) any {
	op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
	if (!numberp(op)) {
		return pt
	} else if (op == 21) {
		if alTruthy(xaBeLeafProvTrackedP(alGet(pt, 0))) {
			return alSym("fail")
		} else {
			return pt
		}
	} else if (((op == 2) || (op == 95)) &&
		alEqual(nth(2, ins), 5) &&
		numberp(nth(3, ins)) &&
		(nth(3, ins) < 0)) {
		sv := alGet(pt, nth(3, ins))
		if (op == 2) {
			return xaBeLeafProvSet(pt, nth(1, ins), sv)
		} else if alTruthy(xaBeLeafProvTrackedP(sv)) {
			return alSym("fail")
		} else {
			return pt
		}
	} else if (((op == 3) || (op == 96) || (op == 142)) &&
		alEqual(nth(1, ins), 5) &&
		numberp(nth(2, ins)) &&
		(nth(2, ins) < 0)) {
		return xaBeLeafProvSet(
			pt,
			nth(2, ins),
			func() any { if (op == 3) { return alGet(pt, nth(3, ins)) }; return nil }(),
		)
	} else if (((op == 2) || (op == 38) || (op == 95) || (op == 135)) &&
		alEqual(nth(2, ins), 5) &&
		numberp(nth(3, ins)) &&
		(nth(3, ins) >= 16)) {
		if (op == 95) {
			return pt
		} else {
			return xaBeLeafProvSet(pt, nth(1, ins), nil)
		}
	} else if (op == 4) {
		return xaBeLeafProvSet(
			pt,
			nth(1, ins),
			func() any { if (numberp(nth(2, ins)) && (!(f64p(nth(2, ins))))) { return alCons(alSym("k"), nth(2, ins)) }; return nil }(),
		)
	} else if (((op == 27) || (op == 24) || (op == 163)) && alEqual(nth(1, ins), nth(2, ins))) {
		return xaBeLeafProvSet(pt, nth(1, ins), alCons(alSym("k"), 0))
	} else if ((op == 79) || (op == 92)) {
		if alTruthy(xaBeLeafProvTrackedP(alGet(pt, nth(2, ins)))) {
			return alSym("fail")
		} else {
			return pt
		}
	} else if (op == 15) {
		return xaBeLeafProvSet(pt, nth(1, ins), alSym("ro"))
	} else if ((op == 14) && alEqual(nth(2, ins), 5)) {
		d := nth(3, ins)
		r0 := func() any { if (numberp(d) && (d < 0)) { return alWrap((hi - d)) }; return 0 }()
		rem := func() any { if (alSz < r0) { return alSz }; return r0 }()
		if (rem < 1) {
			return alSym("fail")
		} else {
			return xaBeLeafProvSet(pt, nth(1, ins), []any{alSym("al"), d, rem})
		}
	} else if (op == 1) {
		return xaBeLeafProvSet(pt, nth(1, ins), alGet(pt, nth(2, ins)))
	} else if (op == 11) {
		return xaBeLeafProvSet(pt, nth(1, ins), xaBeLeafProvOff(alGet(pt, nth(1, ins)), nth(2, ins)))
	} else if (op == 14) {
		return xaBeLeafProvSet(pt, nth(1, ins), xaBeLeafProvOff(alGet(pt, nth(2, ins)), nth(3, ins)))
	} else if (op == 23) {
		return xaBeLeafProvSet(
			pt,
			nth(1, ins),
			xaBeLeafProvComb(alGet(pt, nth(1, ins)), alGet(pt, nth(2, ins)), 0, 1),
		)
	} else if (op == 148) {
		return xaBeLeafProvSet(
			pt,
			nth(1, ins),
			xaBeLeafProvComb(
				alGet(pt, nth(2, ins)),
				alGet(pt, nth(3, ins)),
				nth(5, ins),
				alWrap(alShl(1, nth(4, ins))),
			),
		)
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case 2, 38, 135, 143, 245, 261, 95, 114:
			if alTruthy(xaBeLeafProvMemOkP(pt, alGet(pt, nth(2, ins)), nth(3, ins), xaBeLeafX64MemSz(op), nil, ffiP)) {
				return xaBeLeafProvKillWs(pt, xaBeLeafX64Gw(ins), nil)
			} else {
				return alSym("fail")
			}
		case 40, 42, 44, 120, 187, 246, 247, 196, 197:
			if alTruthy(xaBeLeafProvIdxOkP(
				pt,
				alGet(pt, nth(2, ins)),
				alGet(pt, nth(3, ins)),
				xaBeX64LeafIdxDisp(ins),
				xaBeLeafX64SibSc(ins, op),
				xaBeLeafX64MemSz(op),
				nil,
				ffiP,
			)) {
				return xaBeLeafProvKillWs(pt, xaBeLeafX64Gw(ins), nil)
			} else {
				return alSym("fail")
			}
		case 3, 39, 136, 144, 142, 96, 115:
			tb := alGet(pt, nth(1, ins))
			sz := xaBeLeafX64MemSz(op)
			vtr := alAnd(
				((op == 3) || (op == 39) || (op == 136) || (op == 144)),
				func() any {
					return xaBeLeafProvTrackedP(alGet(pt, nth(3, ins)))
				},
			)
			if ((!alTruthy(vtr)) && alTruthy(xaBeLeafProvMemOkP(pt, tb, nth(2, ins), sz, true, ffiP))) {
				if (pairp(tb) && alEq(alHead(tb), alSym("al"))) {
					lo := (nth(1, tb) + nth(2, ins))
					return xaBeLeafProvClrSpills(pt, lo, (lo + sz), mapKeys(pt))
				} else {
					return pt
				}
			} else {
				return alSym("fail")
			}
		case 41, 43, 45, 188, 248:
			tb := alGet(pt, nth(1, ins))
			ti := alGet(pt, nth(2, ins))
			sc := xaBeLeafX64SibSc(ins, op)
			sz := xaBeLeafX64MemSz(op)
			if ((!(alTruthy(xaBeLeafProvTrackedP(alGet(pt, nth(3, ins)))))) &&
				alTruthy(xaBeLeafProvIdxOkP(pt, tb, ti, xaBeX64LeafIdxDisp(ins), sc, sz, true, ffiP))) {
				al := func() any {
					if (pairp(tb) && alEq(alHead(tb), alSym("al"))) {
						return tb
					} else if (pairp(ti) && alEq(alHead(ti), alSym("al"))) {
						return ti
					} else {
						return nil
					}
				}()
				ot := func() any { if alEq(al, tb) { return ti }; return tb }()
				if alTruthy(al) {
					if (pairp(ot) && alEq(alHead(ot), alSym("k"))) {
						lo := (nth(1, al) + (xaBeX64LeafIdxDisp(ins) + (alTail(ot) * func() any { if alEq(al, tb) { return sc }; return 1 }())))
						return xaBeLeafProvClrSpills(pt, lo, (lo + sz), mapKeys(pt))
					} else {
						return xaBeLeafProvClrSpills(pt, -1048576, 0, mapKeys(pt))
					}
				} else {
					return pt
				}
			} else {
				return alSym("fail")
			}
		default:
			return xaBeLeafProvKill(pt, ins, "x86-64")
		}
	}
}

// Single-instruction provenance transfer for AArch64 MIR.
func xaBeLeafProvStepA64(ins any, pt any, ffiP any, alSz any, hi any, raS any) any {
	op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
	if alEq(op, alSym("ret")) {
		if alTruthy(xaBeLeafProvTrackedP(alGet(pt, 0))) {
			return alSym("fail")
		} else {
			return pt
		}
	} else if ((alEq(op, alSym("ldur-x")) || alEq(op, alSym("ldur-d"))) &&
		alEqual(nth(2, ins), 29) &&
		(nth(3, ins) < 0)) {
		sv := alGet(pt, nth(3, ins))
		if alEq(op, alSym("ldur-x")) {
			return xaBeLeafProvSet(pt, nth(1, ins), sv)
		} else if alTruthy(xaBeLeafProvTrackedP(sv)) {
			return alSym("fail")
		} else {
			return pt
		}
	} else if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("stur-d"))) &&
		alEqual(nth(2, ins), 29) &&
		(nth(3, ins) < 0)) {
		return xaBeLeafProvSet(
			pt,
			nth(3, ins),
			func() any { if alEq(op, alSym("stur-x")) { return alGet(pt, nth(1, ins)) }; return nil }(),
		)
	} else if ((alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldr-d"))) && alEqual(nth(2, ins), 31)) {
		off := func() any { if ((raS > 256) && numberp(nth(3, ins))) { return alWrap((nth(3, ins) - raS)) }; return 0 }()
		if (off >= 0) {
			return alSym("fail")
		} else {
			sv := alGet(pt, off)
			if alEq(op, alSym("ldr-x")) {
				return xaBeLeafProvSet(pt, nth(1, ins), sv)
			} else if alTruthy(xaBeLeafProvTrackedP(sv)) {
				return alSym("fail")
			} else {
				return pt
			}
		}
	} else if ((alEq(op, alSym("str-x")) || alEq(op, alSym("str-d"))) && alEqual(nth(2, ins), 31)) {
		off := func() any { if ((raS > 256) && numberp(nth(3, ins))) { return alWrap((nth(3, ins) - raS)) }; return 0 }()
		if (off >= 0) {
			return alSym("fail")
		} else {
			return xaBeLeafProvSet(
				pt,
				off,
				func() any { if alEq(op, alSym("str-x")) { return alGet(pt, nth(1, ins)) }; return nil }(),
			)
		}
	} else if ((alEq(op, alSym("ldr-x")) ||
			alEq(op, alSym("ldr-w")) ||
			alEq(op, alSym("ldrsw-x")) ||
			alEq(op, alSym("ldr-b")) ||
			alEq(op, alSym("ldr-d"))) &&
		alEqual(nth(2, ins), 29) &&
		(nth(3, ins) >= 16)) {
		return xaBeLeafProvKillWs(pt, xaBeA64LeafGw(ins), nil)
	} else if alEq(op, alSym("movz")) {
		return xaBeLeafProvSet(
			pt,
			nth(1, ins),
			func() any { if (numberp(nth(2, ins)) && alEqual(nth(3, ins), 0)) { return alCons(alSym("k"), nth(2, ins)) }; return nil }(),
		)
	} else if (alEq(op, alSym("fmov-dx")) || alEq(op, alSym("scvtf-dx"))) {
		if alTruthy(xaBeLeafProvTrackedP(alGet(pt, nth(2, ins)))) {
			return alSym("fail")
		} else {
			return pt
		}
	} else if alEq(op, alSym("adr-lbl-add")) {
		return xaBeLeafProvSet(pt, nth(1, ins), alSym("ro"))
	} else if (alEq(op, alSym("sub-i")) && alEqual(nth(2, ins), 29)) {
		d := func() any { if (numberp(nth(3, ins)) && (nth(3, ins) > 0)) { return alWrap((0 - nth(3, ins))) }; return 0 }()
		r0 := func() any { if (d < 0) { return alWrap((hi - d)) }; return 0 }()
		rem := func() any { if (alSz < r0) { return alSz }; return r0 }()
		if (rem < 1) {
			return alSym("fail")
		} else {
			return xaBeLeafProvSet(pt, nth(1, ins), []any{alSym("al"), d, rem})
		}
	} else if alEq(op, alSym("mov-rr")) {
		return xaBeLeafProvSet(pt, nth(1, ins), alGet(pt, nth(2, ins)))
	} else if alEq(op, alSym("add-i")) {
		return xaBeLeafProvSet(pt, nth(1, ins), xaBeLeafProvOff(alGet(pt, nth(2, ins)), nth(3, ins)))
	} else if alEq(op, alSym("add-r")) {
		return xaBeLeafProvSet(
			pt,
			nth(1, ins),
			xaBeLeafProvComb(alGet(pt, nth(2, ins)), alGet(pt, nth(3, ins)), 0, 1),
		)
	} else if alEq(op, alSym("add-r-lsl")) {
		return xaBeLeafProvSet(
			pt,
			nth(1, ins),
			xaBeLeafProvComb(
				alGet(pt, nth(2, ins)),
				alGet(pt, nth(3, ins)),
				0,
				alWrap(alShl(1, nth(4, ins))),
			),
		)
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("ldr-x"), alSym("ldr-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("ldrsb-x"), alSym("ldur-x"), alSym("ldur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("ldursb-x"), alSym("ldr-d"), alSym("ldr-s"), alSym("ldur-d"), alSym("ldur-s"):
			if alTruthy(xaBeLeafProvMemOkP(pt, alGet(pt, nth(2, ins)), nth(3, ins), xaBeA64LeafLdstSize(op), nil, ffiP)) {
				return xaBeLeafProvKillWs(pt, xaBeA64LeafGw(ins), nil)
			} else {
				return alSym("fail")
			}
		case alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldr-rh"), alSym("ldr-rb"), alSym("ldrsw-rx"), alSym("ldrsh-rx"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("ldr-rs"):
			sz := xaBeA64LeafLdstSize(op)
			if alTruthy(xaBeLeafProvIdxOkP(
				pt,
				alGet(pt, nth(2, ins)),
				alGet(pt, nth(3, ins)),
				0,
				func() any { if alEqual(nth(4, ins), 1) { return sz }; return 1 }(),
				sz,
				nil,
				ffiP,
			)) {
				return xaBeLeafProvKillWs(pt, xaBeA64LeafGw(ins), nil)
			} else {
				return alSym("fail")
			}
		case alSym("str-x"), alSym("str-w"), alSym("str-h"), alSym("str-b"), alSym("stur-x"), alSym("stur-w"), alSym("stur-h"), alSym("stur-b"), alSym("str-d"), alSym("str-s"), alSym("stur-d"), alSym("stur-s"):
			tb := alGet(pt, nth(2, ins))
			sz := xaBeA64LeafLdstSize(op)
			vtr := alAnd(
				(!(alEq(op, alSym("str-d")) ||
					alEq(op, alSym("str-s")) ||
					alEq(op, alSym("stur-d")) ||
					alEq(op, alSym("stur-s")))),
				func() any {
					return xaBeLeafProvTrackedP(alGet(pt, nth(1, ins)))
				},
			)
			if ((!alTruthy(vtr)) && alTruthy(xaBeLeafProvMemOkP(pt, tb, nth(3, ins), sz, true, ffiP))) {
				if (pairp(tb) && alEq(alHead(tb), alSym("al"))) {
					lo := (nth(1, tb) + nth(3, ins))
					return xaBeLeafProvClrSpills(pt, lo, (lo + sz), mapKeys(pt))
				} else {
					return pt
				}
			} else {
				return alSym("fail")
			}
		case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"):
			tb := alGet(pt, nth(2, ins))
			ti := alGet(pt, nth(3, ins))
			sz := xaBeA64LeafLdstSize(op)
			sc := func() any { if alEqual(nth(4, ins), 1) { return xaBeA64LeafLdstSize(op) }; return 1 }()
			vtr := alAnd(
				(!(alEq(op, alSym("str-rd")) || alEq(op, alSym("str-rs")))),
				func() any {
					return xaBeLeafProvTrackedP(alGet(pt, nth(1, ins)))
				},
			)
			if ((!alTruthy(vtr)) && alTruthy(xaBeLeafProvIdxOkP(pt, tb, ti, 0, sc, sz, true, ffiP))) {
				al := func() any {
					if (pairp(tb) && alEq(alHead(tb), alSym("al"))) {
						return tb
					} else if (pairp(ti) && alEq(alHead(ti), alSym("al"))) {
						return ti
					} else {
						return nil
					}
				}()
				ot := func() any { if alEq(al, tb) { return ti }; return tb }()
				if alTruthy(al) {
					if (pairp(ot) && alEq(alHead(ot), alSym("k"))) {
						lo := (nth(1, al) + (alTail(ot) * func() any { if alEq(al, tb) { return sc }; return 1 }()))
						return xaBeLeafProvClrSpills(pt, lo, (lo + sz), mapKeys(pt))
					} else {
						return xaBeLeafProvClrSpills(pt, -1048576, 0, mapKeys(pt))
					}
				} else {
					return pt
				}
			} else {
				return alSym("fail")
			}
		case alSym("ldp-off"), alSym("stp-off"):
			tb := alGet(pt, nth(3, ins))
			sp := alEq(op, alSym("stp-off"))
			bo := alWrap((8 * nth(4, ins)))
			if (((!alTruthy(sp)) ||
					((!(alTruthy(xaBeLeafProvTrackedP(alGet(pt, nth(1, ins)))))) &&
						(!(alTruthy(xaBeLeafProvTrackedP(alGet(pt, nth(2, ins)))))))) &&
				alTruthy(xaBeLeafProvMemOkP(pt, tb, bo, 16, sp, ffiP))) {
				if alTruthy(sp) {
					if (pairp(tb) && alEq(alHead(tb), alSym("al"))) {
						lo := (nth(1, tb) + bo)
						return xaBeLeafProvClrSpills(pt, lo, (lo + 16), mapKeys(pt))
					} else {
						return pt
					}
				} else {
					return xaBeLeafProvKillWs(pt, xaBeA64LeafGw(ins), nil)
				}
			} else {
				return alSym("fail")
			}
		default:
			return xaBeLeafProvKill(pt, ins, "aarch64")
		}
	}
}

// Worklist CFG fixpoint walk returning converged provenance map `pc -> pt`, or `'fail` on any provenance violation.
func xaBeLeafProvWalk(code any, lbls any, wl any, seen any, isa any, ffiP any, alSz any, hi any, raS any, bail any) any {
	if (wl == nil) {
		return seen
	} else {
		pc := alHead(alHead(wl))
		inc := alTail(alHead(wl))
		rest := alTail(wl)
		old := alGet(seen, pc)
		pt := func() any { if (old == nil) { return inc }; return xaBeLeafProvMeet(old, inc) }()
		if ((pc == nil) || (pc >= alLen(code))) {
			return alSym("fail")
		} else if ((!(old == nil)) && alTruthy(xaBeLeafProvEqP(pt, old))) {
			return xaBeLeafProvWalk(code, lbls, rest, seen, isa, ffiP, alSz, hi, raS, bail)
		} else {
			ins := alVecRef(code, pc)
			nx := func() any { if alEqual(isa, "x86-64") { return xaBeLeafProvStepX64(ins, pt, ffiP, alSz, hi) }; return xaBeLeafProvStepA64(ins, pt, ffiP, alSz, hi, raS) }()
			l := xaBeLeafMirBrLbl(ins, isa)
			bp := ((!(l == nil)) && (!(alTruthy(xaBeLeafBailAnyP(l, bail)))))
			term := xaBeLeafMirTermP(ins, isa)
			tgt := func() any { if alTruthy(bp) { return alGet(lbls, l) }; return nil }()
			seen1 := alPut(seen, pc, pt)
			if (alEq(nx, alSym("fail")) || (alTruthy(bp) && (tgt == nil))) {
				return alSym("fail")
			} else {
				w1 := func() any { if alTruthy(term) { return rest }; return alCons(alCons(alWrap((pc + 1)), nx), rest) }()
				w2 := func() any { if alTruthy(bp) { return alCons(alCons(tgt, nx), w1) }; return w1 }()
				return xaBeLeafProvWalk(code, lbls, w2, seen1, isa, ffiP, alSz, hi, raS, bail)
			}
		}
	}
}

// Return converged MIR provenance map `pc -> pt` for `'ro`/`'al` modes (nil for `nil`/`t`, `'fail` on violation).
func xaBeLeafProvMap(code any, isa any, memMode any, hi any, raS any, bail any) any {
	if alEq(memMode, alSym("bad-al")) {
		return alSym("fail")
	} else if ((memMode == nil) || alEq(memMode, true)) {
		return nil
	} else {
		lbls := xaBeLeafMirLabels(
			code,
			0,
			func() any { if alEqual(isa, "x86-64") { return 0 }; return alSym("lbl") }(),
			map[any]any{},
		)
		return xaBeLeafProvWalk(
			code,
			lbls,
			[]any{alCons(0, map[any]any{})},
			map[any]any{},
			isa,
			xaBeLeafMmFfiP(memMode),
			xaBeLeafMmAlSz(memMode),
			hi,
			raS,
			bail,
		)
	}
}

// Entry point for MIR memory-provenance verification (skipped in O(1) when `mem-mode` is `nil` or pure-FFI `t`).
func xaBeLeafMirMemProvOkP(body any, isa any, memMode any, hi any, raS any, bail any) any {
	return (!(alEq(xaBeLeafProvMap(xaAirListToVec(body), isa, memMode, hi, raS, bail), alSym("fail"))))
}

// Clone and verify a compiled x86-64 unified leaf body with optional RA spill unframing and Wave 4A-3 `stk-desc`
// (or `#(stk-ro homes ro-lbls)`). Returns `#(body tier cs spill h)` or nil.
func xaBeX64LeafCloneUEx(uIr any, flbl any, cSym any, fixr any, win64P any, csP any, memP any, spillP any, stkDesc0 any) any {
	srp := (vecp(stkDesc0) && (alLen(stkDesc0) >= 3) && alEq(alVecRef(stkDesc0, 0), alSym("stk-ro")))
	stkDesc := func() any { if alTruthy(srp) { return alVecRef(stkDesc0, 1) }; return stkDesc0 }()
	roLbls := func() any { if alTruthy(srp) { return alVecRef(stkDesc0, 2) }; return nil }()
	roErrP := alAnd(
		srp,
		func() any {
			return alAnd((alLen(stkDesc0) >= 4), func() any { return alVecRef(stkDesc0, 3) })
		},
	)
	ir := xaNormInsts(uIr)
	b0 := xaBeLeafBailLbl(cSym)
	bail := xaBeLeafBailPair(cSym, roErrP)
	stkP := pairp(stkDesc)
	roP := (mapp(roLbls) && (alLen(roLbls) > 0))
	uf := func() any { if (pairp(ir) && alEqual(alHead(ir), []any{0, flbl})) { return xaBeX64LeafRaUnframe(xaBeX64LeafStripGs224(xaBeX64LeafStripDbg(alTail(ir), nil), nil)) }; return alSym("fail") }()
	body0 := func() any { if (alEq(uf, alSym("fail")) || ((!alTruthy(spillP)) && (!alTruthy(stkP)) && (alVecRef(uf, 2) > 0))) { return alSym("fail") }; return alVecRef(uf, 0) }()
	mo := func() any {
		if alEq(uf, alSym("fail")) {
			return memP
		} else if ((alVecRef(uf, 2) > 0) || alTruthy(stkP) || alTruthy(roP)) {
			return []any{
				memP,
				alWrap((0 - alWrap((alVecRef(uf, 1) + alVecRef(uf, 2))))),
				alWrap((0 - alVecRef(uf, 1))),
				stkDesc,
				roLbls,
			}
		} else {
			return memP
		}
	}()
	lm0 := func() any { if alEq(body0, alSym("fail")) { return alSym("fail") }; return xaBeX64LeafLabelMap(body0, flbl, alCat(".Llf_", alCat(cSym, "_")), map[any]any{}, map[any]any{}) }()
	lm := func() any {
		if (alEq(lm0, alSym("fail")) || alHas(lm0, b0) || (alTruthy(roErrP) && alHas(lm0, alTail(bail)))) {
			return alSym("fail")
		} else if pairp(bail) {
			return alPut(alPut(lm0, alHead(bail), alHead(bail)), alTail(bail), alTail(bail))
		} else {
			return alPut(lm0, bail, bail)
		}
	}()
	tails := func() any {
		if alEq(lm, alSym("fail")) {
			return nil
		} else {
			t0 := xaBeX64LeafLabelTails(body0, map[any]any{})
			v := []any{[]any{21}}
			if pairp(bail) {
				return alPut(alPut(t0, alHead(bail), v), alTail(bail), v)
			} else {
				return alPut(t0, bail, v)
			}
		}
	}()
	sh := func() any { if (alEq(lm, alSym("fail")) || alTruthy(xaBeX64LeafRefsP(body0, flbl))) { return alSym("fail") }; return xaBeX64LeafStripHead(body0, fixr, nil, nil, tails) }()
	body := func() any { if alEq(sh, alSym("fail")) { return alSym("fail") }; return alTail(sh) }()
	blks := func() any { if alEq(body, alSym("fail")) { return nil }; return xaBeX64LeafSplit(body, flbl, nil, nil) }()
	seen := func() any {
		if alEq(body, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeX64LeafUReach(
				[]any{flbl},
				xaBeX64LeafBlkMap(blks, map[any]any{}),
				xaBeX64LeafNextMap(blks, map[any]any{}),
				lm,
				bail,
				map[any]any{},
			)
		}
	}()
	rmask := xaBeX64LeafRmask(win64P, csP)
	r := func() any {
		if alEq(seen, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeX64LeafUEmitBlks(
				blks,
				seen,
				alPut(lm, flbl, alCat(".Lleaf_", cSym)),
				rmask,
				win64P,
				mo,
				nil,
				0,
			)
		}
	}()
	fwd := func() any { if alEq(r, alSym("fail")) { return nil }; return reverse(alHead(r)) }()
	mneg := func() any { if (alTruthy(stkP) && (!(alEq(r, alSym("fail"))))) { return xaBeX64LeafMinNegRbp(fwd, 0) }; return 0 }()
	spill1 := func() any {
		if (!alTruthy(stkP)) {
			if alEq(uf, alSym("fail")) {
				return 0
			} else {
				return alVecRef(uf, 2)
			}
		} else if (mneg < 0) {
			return alWrap((alWrap((0 - alVecRef(uf, 1))) - mneg))
		} else {
			return 0
		}
	}()
	h1 := func() any {
		if (!alTruthy(stkP)) {
			if alEq(uf, alSym("fail")) {
				return 0
			} else {
				return alVecRef(uf, 1)
			}
		} else if (mneg < 0) {
			return alVecRef(uf, 1)
		} else {
			return 0
		}
	}()
	if ((!(alEq(r, alSym("fail")))) &&
		(alTruthy(spillP) || (spill1 == 0)) &&
		alTruthy(xaBeX64LeafEndsP(alHead(r))) &&
		alTruthy(xaBeLeafMirMemProvOkP(fwd, "x86-64", memP, alWrap((0 - alVecRef(uf, 1))), 0, bail)) &&
		((!alTruthy(alHead(sh))) ||
			alTruthy(xaBeX64LeafR11DeadP(
				fwd,
				11,
				func() any {
					t0 := xaBeX64LeafLabelTails(fwd, map[any]any{})
					v := []any{[]any{21}}
					if pairp(bail) {
						return alPut(alPut(t0, alHead(bail), v), alTail(bail), v)
					} else {
						return alPut(t0, bail, v)
					}
				}(),
				map[any]any{},
			)))) {
		return []any{
			fwd,
			func() any { if (xaBeLeafBailRefs(fwd, bail, 0) > 0) { return 2 }; return 1 }(),
			xaBeLeafUsedCs(
				func() any { if alTruthy(win64P) { return []any{3, 6, 7, 12, 13, 14, 15} }; return []any{3, 12, 13, 14, 15} }(),
				alTail(r),
				nil,
			),
			spill1,
			h1,
		}
	} else {
		return nil
	}
}

// True when every parameter has an admitted leaf C type (`i64`/`int`/`u64`/`c-ptr`/`i32`/`u32`/`bool`/`f64`).
func xaBeLeafCParamsOkP(params any) any {
	if (params == nil) {
		return true
	} else if alTruthy(func() any {
		fty := xaBeX64ParamFty(alHead(params))
		return alOr(
			alEqual(fty, "f64"),
			func() any {
				return alOr(alEqual(fty, "bool"), func() any { return xaBeX64LeafIntFtyP(fty) })
			},
		)
	}()) {
		return xaBeLeafCParamsOkP(alTail(params))
	} else {
		return nil
	}
}

// Unified x86-64 signature gate (Sections 3.1, 3.8): admits register-only signatures AND framed C-stack
// signatures up to 16 total parameters via `xa-ffi-classify-args`.
func xaBeX64LeafUSigP(params any, retTy any, win64P any) any {
	return alAnd(
		(alEqual(retTy, "i64") ||
			alEqual(retTy, "int") ||
			alEqual(retTy, "u64") ||
			alEqual(retTy, "i32") ||
			alEqual(retTy, "u32") ||
			alEqual(retTy, "bool") ||
			alEqual(retTy, "void") ||
			alEqual(retTy, "f64")),
		func() any {
			return alAnd(
				xaBeLeafCParamsOkP(params),
				func() any {
					return alOr(
						xaBeX64LeafSigOkTdP(params, "i64", win64P, 0, 0),
						func() any {
							return (xaListLen(params) <= 16)
						},
					)
				},
			)
		},
	)
}

// Wave 4A-3 `"leaf-c-abi"` entry parameter split on x86-64 driven by `xa-ffi-classify-args`:
// returns `(list reg-pairs stk-loads)` where each `stk-loads` item is `(list slot sz tag loc)`.
func xaBeX64LeafCabiSplit(params any, clsList any, tags any, locMap any, vmap any, liveM any, win64P any, regPairs any, stkLoads any) any {
	if ((params == nil) || (clsList == nil) || (tags == nil)) {
		return []any{reverse(regPairs), reverse(stkLoads)}
	} else {
		p := alHead(params)
		e := alHead(clsList)
		tg := alHead(tags)
		cls := nth(1, e)
		slot := nth(2, e)
		sz := nth(3, e)
		vid0 := xaAirRaVmapGet(vmap, xaAirVParamName(p))
		vid := func() any { if (vid0 == nil) { return -1 }; return vid0 }()
		liveP := alAnd((vid >= 0), func() any { return xaBeX64LiveVidP(liveM, vid) })
		loc := func() any { if alTruthy(liveP) { return alGet(locMap, vid) }; return nil }()
		if alEqual(cls, "gpr") {
			src := nth(
				slot,
				func() any { if alTruthy(win64P) { return []any{"rcx", "rdx", "r8", "r9"} }; return []any{"rdi", "rsi", "rdx", "rcx", "r8", "r9"} }(),
			)
			return xaBeX64LeafCabiSplit(
				alTail(params),
				alTail(clsList),
				alTail(tags),
				locMap,
				vmap,
				liveM,
				win64P,
				func() any { if (loc == nil) { return regPairs }; return alCons(alCons(loc, src), regPairs) }(),
				stkLoads,
			)
		} else if alEqual(cls, "fpr") {
			src := nth(slot, []any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"})
			return xaBeX64LeafCabiSplit(
				alTail(params),
				alTail(clsList),
				alTail(tags),
				locMap,
				vmap,
				liveM,
				win64P,
				func() any { if (loc == nil) { return regPairs }; return alCons(alCons(loc, src), regPairs) }(),
				stkLoads,
			)
		} else if alEqual(cls, "stack") {
			return xaBeX64LeafCabiSplit(
				alTail(params),
				alTail(clsList),
				alTail(tags),
				locMap,
				vmap,
				liveM,
				win64P,
				regPairs,
				func() any { if (loc == nil) { return stkLoads }; return alCons([]any{slot, sz, tg, loc}, stkLoads) }(),
			)
		} else {
			panic(alCat("x64 leaf-c-abi: unexpected arg class: ", alStr(cls)))
		}
	}
}

// Emit read-only per-tag caller-stack loads `[rbp + 16 + slot]` for Wave 4A-3 `"leaf-c-abi"` (Sections 3.4, 3.5, 3.8).
func xaBeX64LeafCabiLoadStk(stkLoads any, fr any, st any) any {
	if (stkLoads == nil) {
		return st
	} else {
		it := alHead(stkLoads)
		slot := nth(0, it)
		tg := nth(2, it)
		xloc := xaBeX64ResolveLoc(nth(3, it), fr)
		disp := alWrap((16 + slot))
		gprP := alEq(alHead(xloc), alSym("gpr"))
		xmmP := alEq(alHead(xloc), alSym("xmm"))
		r := func() any { if alTruthy(gprP) { return alTail(xloc) }; return 11 }()
		st1 := func() any {
			if alEqual(tg, "raw-f64") {
				if alTruthy(xmmP) {
					return xaBeX64Emit([]any{95, alTail(xloc), 5, disp}, st)
				} else {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{2, 11, 5, disp}, __th_1)
					return xaBeX64StoreGpr(xloc, 11, __th_2)
				}
			} else if alEqual(tg, "raw-i32") {
				s0 := func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{135, 11, 5, disp}, __th_1)
					__th_3 := xaBeX64Emit([]any{145, 32, r, 11}, __th_2)
					return xaBeX64Emit([]any{34, r, 3}, __th_3)
				}()
				if alTruthy(gprP) {
					return s0
				} else {
					return xaBeX64StoreGpr(xloc, 11, s0)
				}
			} else if alEqual(tg, "raw-u32") {
				s0 := func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{135, r, 5, disp}, __th_1)
					return xaBeX64Emit([]any{34, r, 3}, __th_2)
				}()
				if alTruthy(gprP) {
					return s0
				} else {
					return xaBeX64StoreGpr(xloc, 11, s0)
				}
			} else if alEqual(tg, "raw-bool") {
				s0 := func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{38, r, 5, disp}, __th_1)
					__th_3 := xaBeX64Emit([]any{28, r, r}, __th_2)
					__th_4 := xaBeX64Emit([]any{140, "ne", r}, __th_3)
					return xaBeX64Emit([]any{141, r}, __th_4)
				}()
				if alTruthy(gprP) {
					return s0
				} else {
					return xaBeX64StoreGpr(xloc, 11, s0)
				}
			} else if (alEqual(tg, "raw-u64-mod") || alEqual(tg, "raw-ptr56")) {
				s0 := xaBeX64Emit([]any{2, r, 5, disp}, st)
				if alTruthy(gprP) {
					return s0
				} else {
					return xaBeX64StoreGpr(xloc, 11, s0)
				}
			} else {
				s0 := func() any {
					__th_1 := st
					__th_2 := xaBeX64Emit([]any{2, r, 5, disp}, __th_1)
					return xaBeX64Emit([]any{34, r, 3}, __th_2)
				}()
				if alTruthy(gprP) {
					return s0
				} else {
					return xaBeX64StoreGpr(xloc, 11, s0)
				}
			}
		}()
		return xaBeX64LeafCabiLoadStk(alTail(stkLoads), fr, st1)
	}
}

// Emit x86-64 `"leaf-c-abi"` entry parameter copies: register parcopy first, then read-only `[rbp + 16 + slot]` loads.
func xaBeX64EmitEntryParamsLeafCAbi(airFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, plan any, st any) any {
	params := xaAirFnParams(airFn)
	liveM := xaBeX64FrLiveM(fr)
	win64P := xaTgtWin64AbiP(alVecRef(plan, 3))
	sp := xaBeX64LeafCabiSplit(
		params,
		alVecRef(plan, 1),
		alVecRef(plan, 2),
		locMap,
		vmap,
		liveM,
		win64P,
		nil,
		nil,
	)
	regPairs := xaAppendFast(nth(0, sp), xaBeX64CloSelfPairs(cloSelfVids, locMap, liveM, nil))
	movs := func() any { if (regPairs == nil) { return nil }; return xaBeX64ResolveParcopyFr(regPairs, fr) }()
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		panic(alCat("x64 leaf-c-abi parcopy error: ", nth(1, movs)))
	} else {
		__th_1 := st
		__th_2 := xaBeX64EmitParcopyMovs(movs, fr, __th_1)
		return xaBeX64LeafCabiLoadStk(nth(1, sp), fr, __th_2)
	}
}

// Build the initial caller-stack descriptor `(disp tag sz home)` from exact RA locations for a `"leaf-c-abi"` clone:
// `'dead`, `(gpr . id)`, `(fpr . id)`, or `(mem . ra-off)` (never erased to `'reg`).
func xaBeX64LeafParamHomes(airFn any, plan any, locMap any, vmap any, fr any) any {
	return xaBeX64LeafParamHomesLoop(
		xaAirFnParams(airFn),
		alVecRef(plan, 1),
		alVecRef(plan, 2),
		locMap,
		vmap,
		xaBeX64FrLiveM(fr),
		fr,
		nil,
	)
}

func xaBeX64LeafParamHomesLoop(params any, clsList any, tags any, locMap any, vmap any, liveM any, fr any, acc any) any {
	if ((params == nil) || (clsList == nil) || (tags == nil)) {
		return reverse(acc)
	} else {
		e := alHead(clsList)
		tg := alHead(tags)
		if (!(alEqual(nth(1, e), "stack"))) {
			return xaBeX64LeafParamHomesLoop(
				alTail(params),
				alTail(clsList),
				alTail(tags),
				locMap,
				vmap,
				liveM,
				fr,
				acc,
			)
		} else {
			vid0 := xaAirRaVmapGet(vmap, xaAirVParamName(alHead(params)))
			vid := func() any { if (vid0 == nil) { return -1 }; return vid0 }()
			loc := func() any { if ((vid >= 0) && alTruthy(xaBeX64LiveVidP(liveM, vid))) { return alGet(locMap, vid) }; return nil }()
			xloc := func() any { if (loc == nil) { return nil }; return xaBeX64ResolveLoc(loc, fr) }()
			home := func() any {
				if (xloc == nil) {
					return alSym("dead")
				} else if alEq(alHead(xloc), alSym("mem")) {
					return alCons(alSym("mem"), alTail(xloc))
				} else if alEq(alHead(xloc), alSym("gpr")) {
					return alCons(alSym("gpr"), alTail(xloc))
				} else if alEq(alHead(xloc), alSym("xmm")) {
					return alCons(alSym("fpr"), alTail(xloc))
				} else {
					return alSym("bad")
				}
			}()
			return xaBeX64LeafParamHomesLoop(
				alTail(params),
				alTail(clsList),
				alTail(tags),
				locMap,
				vmap,
				liveM,
				fr,
				alCons([]any{alWrap((16 + nth(2, e))), tg, nth(3, e), home}, acc),
			)
		}
	}
}

// Raw-argument register list `(kind . reg)` for Tier-2 `arg_save`, driven by `cls-list` (never saves `"stack"` slots).
func xaBeX64LeafArgRegsCls(clsList any, win64P any, acc any) any {
	if (clsList == nil) {
		return reverse(acc)
	} else {
		e := alHead(clsList)
		cls := nth(1, e)
		slot := nth(2, e)
		return xaBeX64LeafArgRegsCls(
			alTail(clsList),
			win64P,
			func() any {
				if alEqual(cls, "gpr") {
					return alCons(alCons(alSym("g"), nth(
						slot,
						func() any { if alTruthy(win64P) { return []any{1, 2, 8, 9} }; return []any{7, 6, 2, 1, 8, 9} }(),
					)), acc)
				} else if alEqual(cls, "fpr") {
					return alCons(alCons(alSym("f"), slot), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Register-passed tagged fixnum GPRs from `cls-list` and `tags` (excludes `"fpr"` and `"stack"` entries).
func xaBeX64LeafFixRegsCls(clsList any, tags any, win64P any, acc any) any {
	if ((clsList == nil) || (tags == nil)) {
		return acc
	} else {
		e := alHead(clsList)
		tg := alHead(tags)
		regs := func() any { if alTruthy(win64P) { return []any{1, 2, 8, 9} }; return []any{7, 6, 2, 1, 8, 9} }()
		return xaBeX64LeafFixRegsCls(
			alTail(clsList),
			alTail(tags),
			win64P,
			func() any {
				if (alEqual(nth(1, e), "gpr") &&
					(alEqual(tg, "tagged-61-signed") ||
						alEqual(tg, "tagged-60-unsigned") ||
						alEqual(tg, "tagged-56-ptr") ||
						alEqual(tg, "raw-i32") ||
						alEqual(tg, "raw-u32"))) {
					return alCons(nth(nth(2, e), regs), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Count `tagged-61-signed` parameters in `tags` (for 2^60 bias amortization).
func xaBeLeafCntTag61(tags any, n any) any {
	if (tags == nil) {
		return n
	} else if alEqual(alHead(tags), "tagged-61-signed") {
		return xaBeLeafCntTag61(alTail(tags), alWrap((n + 1)))
	} else {
		return xaBeLeafCntTag61(alTail(tags), n)
	}
}

// Classifier-driven x86-64 `c-sym` entry checks (register GPRs and read-only `[rsp + 8 + slot]` stack args) onto
// reversed `acc`, branching `jne l-slow` immediately on failure while preserving `r11`, `rsp`, and all arg regs.
func xaBeX64LeafChkCls(clsList any, tags any, win64P any, lSlow any, acc any) any {
	useBias := (xaBeLeafCntTag61(tags, 0) >= 2)
	a0 := func() any { if alTruthy(useBias) { return alCons([]any{4, 10, 1152921504606846976}, acc) }; return acc }()
	return xaBeX64LeafChkClsLoop(clsList, tags, win64P, lSlow, useBias, a0)
}

func xaBeX64LeafChkClsLoop(clsList any, tags any, win64P any, lSlow any, useBias any, acc any) any {
	if ((clsList == nil) || (tags == nil)) {
		return acc
	} else {
		e := alHead(clsList)
		cls := nth(1, e)
		slot := nth(2, e)
		tg := alHead(tags)
		regs := func() any { if alTruthy(win64P) { return []any{1, 2, 8, 9} }; return []any{7, 6, 2, 1, 8, 9} }()
		a1 := func() any {
			if alEqual(cls, "gpr") {
				reg := nth(slot, regs)
				if (alTruthy(useBias) && alEqual(tg, "tagged-61-signed")) {
					__th_1 := acc
					__th_2 := alCons([]any{148, 0, reg, 10, 0, 0}, __th_1)
					__th_3 := alCons([]any{35, 0, 61}, __th_2)
					return alCons([]any{5, "ne", lSlow}, __th_3)
				} else if alEqual(tg, "tagged-61-signed") {
					__th_1 := acc
					__th_2 := alCons([]any{1, 0, reg}, __th_1)
					__th_3 := alCons([]any{34, 0, 3}, __th_2)
					__th_4 := alCons([]any{36, 0, 3}, __th_3)
					__th_5 := alCons([]any{27, 0, reg}, __th_4)
					return alCons([]any{5, "ne", lSlow}, __th_5)
				} else if (alEqual(tg, "tagged-60-unsigned") || alEqual(tg, "tagged-56-ptr") || alEqual(tg, "raw-ptr56")) {
					__th_1 := acc
					__th_2 := alCons([]any{1, 0, reg}, __th_1)
					__th_3 := alCons([]any{35, 0, func() any { if alEqual(tg, "tagged-60-unsigned") { return 60 }; return 56 }()}, __th_2)
					return alCons([]any{5, "ne", lSlow}, __th_3)
				} else {
					return acc
				}
			} else if alEqual(cls, "stack") {
				disp := alWrap((8 + slot))
				if (alTruthy(useBias) && alEqual(tg, "tagged-61-signed")) {
					__th_1 := acc
					__th_2 := alCons([]any{2, 0, 4, disp}, __th_1)
					__th_3 := alCons([]any{148, 0, 0, 10, 0, 0}, __th_2)
					__th_4 := alCons([]any{35, 0, 61}, __th_3)
					return alCons([]any{5, "ne", lSlow}, __th_4)
				} else if alEqual(tg, "tagged-61-signed") {
					__th_1 := acc
					__th_2 := alCons([]any{2, 0, 4, disp}, __th_1)
					__th_3 := alCons([]any{1, 10, 0}, __th_2)
					__th_4 := alCons([]any{34, 10, 3}, __th_3)
					__th_5 := alCons([]any{36, 10, 3}, __th_4)
					__th_6 := alCons([]any{27, 10, 0}, __th_5)
					return alCons([]any{5, "ne", lSlow}, __th_6)
				} else if (alEqual(tg, "tagged-60-unsigned") || alEqual(tg, "tagged-56-ptr") || alEqual(tg, "raw-ptr56")) {
					__th_1 := acc
					__th_2 := alCons([]any{2, 0, 4, disp}, __th_1)
					__th_3 := alCons([]any{35, 0, func() any { if alEqual(tg, "tagged-60-unsigned") { return 60 }; return 56 }()}, __th_2)
					return alCons([]any{5, "ne", lSlow}, __th_3)
				} else {
					return acc
				}
			} else {
				return acc
			}
		}()
		return xaBeX64LeafChkClsLoop(alTail(clsList), alTail(tags), win64P, lSlow, useBias, a1)
	}
}

// Classifier-driven in-place register tagging for x86-64 `"leaf-c-abi"` (tags `"gpr"` regs in place; `"fpr"` and
// `"stack"` entries are untouched).
func xaBeX64LeafTagCls(clsList any, tags any, win64P any, acc any) any {
	if ((clsList == nil) || (tags == nil)) {
		return acc
	} else {
		e := alHead(clsList)
		tg := alHead(tags)
		regs := func() any { if alTruthy(win64P) { return []any{1, 2, 8, 9} }; return []any{7, 6, 2, 1, 8, 9} }()
		a1 := func() any {
			if (!(alEqual(nth(1, e), "gpr"))) {
				return acc
			} else {
				reg := nth(nth(2, e), regs)
				if (alEqual(tg, "tagged-61-signed") ||
					alEqual(tg, "tagged-60-unsigned") ||
					alEqual(tg, "tagged-56-ptr")) {
					return alCons([]any{34, reg, 3}, acc)
				} else if (alEqual(tg, "raw-u64-mod") || alEqual(tg, "raw-ptr56")) {
					return acc
				} else if alEqual(tg, "raw-bool") {
					__th_1 := acc
					__th_2 := alCons([]any{141, reg}, __th_1)
					__th_3 := alCons([]any{28, reg, reg}, __th_2)
					__th_4 := alCons([]any{140, "ne", reg}, __th_3)
					return alCons([]any{141, reg}, __th_4)
				} else if alEqual(tg, "raw-i32") {
					return alCons([]any{34, reg, 3}, alCons([]any{145, 32, reg, reg}, acc))
				} else if alEqual(tg, "raw-u32") {
					return alCons([]any{34, reg, 3}, alCons([]any{56, reg, reg}, acc))
				} else {
					return acc
				}
			}
		}()
		return xaBeX64LeafTagCls(alTail(clsList), alTail(tags), win64P, a1)
	}
}

// Framed-leaf RA target: the volatile set first, then the allowed callee-saved GPRs as allocatable scratch (the leaf
// template saves exactly the ones the body uses), rbp/rsp pinned; Win64 keeps xmm0..5 only.
func xaBeX64LeafRaTgtCs(win64P any) any {
	if alTruthy(win64P) {
		return xaAirRaMkTarget(
			"x86-64",
			nil,
			nil,
			[]any{"rax", "rcx", "rdx", "r8", "r9", "r10", "rbx", "rsi", "rdi", "r12", "r13", "r14", "r15"},
			[]any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"},
			nil,
			[]any{"rbp", "rsp"},
			[]any{"r11"},
			8,
			[]any{"rcx", "rdx", "r8", "r9"},
			[]any{"rax", "rdx", "rcx", "r8"},
		)
	} else {
		return xaAirRaMkTarget(
			"x86-64",
			nil,
			nil,
			[]any{"rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10", "rbx", "r12", "r13", "r14", "r15"},
			[]any{
				"xmm0",
				"xmm1",
				"xmm2",
				"xmm3",
				"xmm4",
				"xmm5",
				"xmm6",
				"xmm7",
				"xmm8",
				"xmm9",
				"xmm10",
				"xmm11",
				"xmm12",
				"xmm13",
				"xmm14",
			},
			nil,
			[]any{"rbp", "rsp"},
			[]any{"r11", "xmm15"},
			8,
			[]any{"rdi", "rsi", "rdx", "rcx", "r8", "r9"},
			[]any{"rax", "rdx", "rcx", "r8"},
		)
	}
}

// Compile lfn under the explicit clone context of c-sym with optional `"leaf-c-abi"` plan and verified `.rodata` map:
// returns `(cons ir homes)` or nil (when `plan` is `(list 'plan-ro plan0 ro-names ro)`, enriches data-map with `.rodata`).
func xaBeX64LeafUCompilePlan(lfn any, flbl any, cSym any, raTgt any, td any, plan any) any {
	return xaBeX64LeafUCompilePlanEx(lfn, flbl, cSym, raTgt, td, plan, nil)
}

// Extended entry of `xa-be-x64-leaf-u-compile-plan` supporting `no-stk11-p` to suppress caller-stack `r11` spill
// forwarding when `xa-be-x64-leaf-u-assemble` rejects scratch promotion.
func xaBeX64LeafUCompilePlanEx(lfn any, flbl any, cSym any, raTgt any, td any, plan any, noStk11P any) any {
	rp := (pairp(plan) && alEq(alHead(plan), alSym("plan-ro")))
	p0 := func() any { if alTruthy(rp) { return nth(1, plan) }; return plan }()
	rns := func() any { if alTruthy(rp) { return nth(2, plan) }; return nil }()
	ro := func() any { if alTruthy(rp) { return nth(3, plan) }; return nil }()
	rbl := func() any { if (alTruthy(rp) && (xaListLen(plan) > 4)) { return nth(4, plan) }; return nil }()
	fm := alPut(map[any]any{}, xaAirFnName(lfn), []any{flbl, ""})
	dm0 := func() any { if (mapp(rbl) && (alLen(rbl) > 0)) { return alPut(map[any]any{}, alSym("xa-leaf-clone-ctx"), []any{alSym("leaf-ctx"), cSym, xaBeLeafBailLbl(cSym), p0, alCat(".Lleaf_bail_ro_", cSym), rbl}) }; return xaBeLeafCtxDataMap(cSym, p0) }()
	dm1 := xaBeLeafRoAddDm(dm0, rns, ro)
	dm := func() any { if alTruthy(noStk11P) { return alPut(dm1, alSym("xa-leaf-no-stk11-fwd"), true) }; return dm1 }()
	cr := xaBeX64CompileFnRaSvTdNhr(
		xaBeLeafNojtFn(lfn, nil),
		fm,
		dm,
		xaCmodNew(),
		nil,
		true,
		raTgt,
		map[any]any{},
		td,
		nil,
		nil,
	)
	if (alTruthy(xaAirErrP(cr)) || (!(xaCmodXcmdata(nth(1, alTail(cr))) == nil))) {
		return nil
	} else {
		meta := nth(2, alTail(cr))
		homes := func() any { if (pairp(meta) && (xaListLen(meta) > 5)) { return nth(5, meta) }; return nil }()
		if pairp(rns) {
			return []any{alSym("ir-ro"), nth(0, alTail(cr)), homes, xaBeLeafRoSymSet(rns, map[any]any{})}
		} else {
			return alCons(nth(0, alTail(cr)), homes)
		}
	}
}

// True when some AIR instruction of f has an opcode in ops.
func xaBeLeafFnHasOpP(f any, ops any) any {
	return xaBeLeafHasOpBlks(xaAirFnBlocks(f), 0, ops)
}

func xaBeLeafHasOpBlks(bs any, i any, ops any) any {
	if (i >= xaAirVNblks(bs)) {
		return nil
	} else if alTruthy(xaBeLeafHasOpInsts(xaAirBlkInsts(xaAirVBlkAt(bs, i)), 0, ops)) {
		return true
	} else {
		return xaBeLeafHasOpBlks(bs, alWrap((i + 1)), ops)
	}
}

func xaBeLeafHasOpInsts(xs any, i any, ops any) any {
	if (i >= xaAirVNinsts(xs)) {
		return nil
	} else if alTruthy(xaBeX64LeafInP(alStr(xaAirInstOp(xaAirVInstAt(xs, i))), ops)) {
		return true
	} else {
		return xaBeLeafHasOpInsts(xs, alWrap((i + 1)), ops)
	}
}

// Foreign-memory admission for the MIR allowlist (Section 3.3): true only when the clone performs foreign memory
// ops through `l.i64.to.ptr` under the `ffi` capability and carries an address-capable C parameter tag.
// `xa-be-leaf-mem-mode` combines this with read-only LUTs (`'ro`) and bounded `l.alloca` stack scratch (`'alloca` /
// `'ffi . al-sz`) without granting foreign-memory or store permission to non-FFI clones.
func xaBeLeafMemOkP(lfn any, tags any) any {
	return alAnd(
		xaBeLeafFnHasOpP(lfn, []any{"l.i64.to.ptr"}),
		func() any {
			return alAnd(
				xaAirCapAllowedP(xaAirCapBit("ffi"), xaAirFnCaps(lfn)),
				func() any {
					return xaBeLeafAddrTagP(tags)
				},
			)
		},
	)
}

func xaBeLeafFnAllocaBytes(lfn any) any {
	return xaBeLeafAlBlks(xaAirFnBlocks(lfn), 0, 0, 0)
}

func xaBeLeafAlBlks(bs any, i any, k any, tot any) any {
	if (tot > 2048) {
		return -1
	} else if (i >= xaAirVNblks(bs)) {
		return tot
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(bs, i))
		if (k >= xaAirVNinsts(is)) {
			return xaBeLeafAlBlks(bs, alWrap((i + 1)), 0, tot)
		} else {
			ins := xaAirVInstAt(is, k)
			alP := alEqual(alStr(xaAirInstOp(ins)), "l.alloca")
			a0 := func() any { if alTruthy(alP) { return xaBeLeafRwArg(ins, 0) }; return nil }()
			n := func() any {
				if (alTruthy(alP) &&
					pairp(a0) &&
					alEq(alHead(a0), alSym("imm-i")) &&
					numberp(nth(1, a0)) &&
					(!(f64p(nth(1, a0)))) &&
					(nth(1, a0) >= 1) &&
					(nth(1, a0) <= 2048)) {
					return nth(1, a0)
				} else {
					return 0
				}
			}()
			if (alTruthy(alP) && (n == 0)) {
				return -1
			} else {
				return xaBeLeafAlBlks(
					bs,
					i,
					alWrap((k + 1)),
					func() any { if (n > 0) { return alWrap((tot + xaBeX64AlignUp(n, 8))) }; return tot }(),
				)
			}
		}
	}
}

func xaBeLeafMemMode(lfn any, tags any, roNames any) any {
	fmem := xaBeLeafMemOkP(lfn, tags)
	al := xaBeLeafFnAllocaBytes(lfn)
	if (al < 0) {
		return alSym("bad-al")
	} else if (alTruthy(fmem) && (al > 0)) {
		return alCons(alSym("ffi"), al)
	} else if (alTruthy(fmem) && pairp(roNames)) {
		return alSym("ffi-ro")
	} else if alTruthy(fmem) {
		return true
	} else if (al > 0) {
		return alCons(alSym("alloca"), al)
	} else if pairp(roNames) {
		return alSym("ro")
	} else {
		return nil
	}
}

func xaBeLeafAddrTagP(tags any) any {
	if (tags == nil) {
		return nil
	} else if alTruthy(func() any {
		tg := alHead(tags)
		return (alEqual(tg, "tagged-56-ptr") ||
			alEqual(tg, "raw-ptr56") ||
			alEqual(tg, "tagged-61-signed") ||
			alEqual(tg, "tagged-60-unsigned") ||
			alEqual(tg, "raw-u64-mod"))
	}()) {
		return true
	} else {
		return xaBeLeafAddrTagP(alTail(tags))
	}
}

// Clone the compiled body and run the independent MIR checks: division reaching-definition / reaching-flag proof FIRST
// (matching each division by its identity tag to the validator's per-division witness record in wits, proving zero
// `#DE` on every path), then prefix classification for Tier 2 (verified non-trapping divisions, proven private
// `l.alloca`/`.rodata` ops, and validated `R8e` read-only integer loads stay replayable in PRE).
// Returns `#(body tier cs spill h stk-desc div-ok mem-p ro-err-p)` with every division identity tag stripped, or nil.
func xaBeX64LeafUCloneCheckedEx(irH any, flbl any, cSym any, fixr any, win64P any, csP any, memP any, spillP any, wits any) any {
	r3p := (pairp(irH) && alEq(alHead(irH), alSym("ir-ro")))
	ir := func() any {
		if alTruthy(r3p) {
			return nth(1, irH)
		} else if pairp(irH) {
			return alHead(irH)
		} else {
			return nil
		}
	}()
	homes := func() any {
		if alTruthy(r3p) {
			return nth(2, irH)
		} else if pairp(irH) {
			return alTail(irH)
		} else {
			return nil
		}
	}()
	roLbls := func() any { if alTruthy(r3p) { return nth(3, irH) }; return nil }()
	roErrP := (!(xaBeLeafWitsRoErrBlks(wits) == nil))
	sd := func() any { if (alTruthy(roLbls) || alTruthy(roErrP)) { return []any{alSym("stk-ro"), homes, roLbls, roErrP} }; return homes }()
	bail := xaBeLeafBailPair(cSym, roErrP)
	r := func() any { if (ir == nil) { return nil }; return xaBeX64LeafCloneUEx(ir, flbl, cSym, fixr, win64P, csP, memP, spillP, sd) }()
	divOk := alAnd((!(r == nil)), func() any { return xaBeX64LeafDivOkP(alVecRef(r, 0), wits, fixr) })
	fhi0 := func() any { if (!(r == nil)) { return alWrap((0 - alVecRef(r, 4))) }; return 0 }()
	if (alTruthy(divOk) &&
		(pairp(homes) ||
			(alVecRef(r, 1) == 1) ||
			alTruthy(xaBeLeafPrefixOkEx3P(
				xaAirListToVec(alVecRef(r, 0)),
				"x86-64",
				bail,
				nil,
				-4096,
				fhi0,
				win64P,
				true,
				memP,
				0,
				roErrP,
			)))) {
		return []any{
			xaBeLeafStripDivTags(alVecRef(r, 0), nil),
			alVecRef(r, 1),
			alVecRef(r, 2),
			alVecRef(r, 3),
			alVecRef(r, 4),
			homes,
			true,
			memP,
			roErrP,
		}
	} else {
		return nil
	}
}

// Unified x86-64 leaf of export d (target label flbl) for target td: `#(leaf-clone fast desc tier tags cls-list)`
// where fast is the complete `xa_lf_fast_<c-sym>` instruction list, or nil to keep the general trampoline.
// Wave 4A-3 stack-arg signatures compile strictly framed under `"leaf-c-abi"` (volatile target first, then cs).
// Win64 Tier 2 is opt-in through `--win64-leaf-tier2` (Section 7.7, qualified live on Windows 11 build 22631); without
// it a Win64 Tier-2 outcome declines. Its `N <= 1024 B` cap (swept live up to 1016 B) is enforced by
// `xa-be-leaf-desc-ok-p`. A backend decline of a clone with untagging steps is retried without them; a Win64-default
// Tier-2 refusal is retried only for an R9g-carrying untag script, as a backstop to the AIR-level strictly-better-tier
// fallback in `xa-be-leaf-ub-finish-pick`. A clone with a loop-raw R14 step is compared against the base variant's
// (`xa-be-leaf-pick-loopraw`).
func xaBeX64LeafUTry(d any, flbl any, idx any, td any) any {
	r := xaBeX64LeafUTryOpt(d, flbl, idx, td, true)
	if alTruthy(xaBeLeafLooprawRetryP(alTail(r))) {
		return xaBeLeafPickLooprawTd(
			alHead(r),
			xaBeX64LeafUTryFin(
				d,
				flbl,
				idx,
				td,
				xaBeX64LeafUTryOptU(d, flbl, idx, td, alSym("base"), alTail(alTail(r))),
			),
			td,
		)
	} else {
		return xaBeX64LeafUTryFin(d, flbl, idx, td, r)
	}
}

// Finish a driver attempt r of `xa-be-x64-leaf-u-try-opt`: its clone, or the retry without untagging on a decline (a
// Win64-default Tier-2 refusal only for an R9g-carrying script).
func xaBeX64LeafUTryFin(d any, flbl any, idx any, td any, r any) any {
	if alEq(alHead(r), alSym("t2-refused")) {
		if alEq(alTail(r), alSym("r9g")) {
			return xaBeX64LeafUTryPlain(alHead(xaBeX64LeafUTryOpt(d, flbl, idx, td, nil)))
		} else {
			return nil
		}
	} else if ((alHead(r) == nil) && alTruthy(alTail(r))) {
		return xaBeX64LeafUTryPlain(alHead(xaBeX64LeafUTryOpt(d, flbl, idx, td, nil)))
	} else {
		return alHead(r)
	}
}

// A no-untag attempt's clone, with the Win64 Tier-2 refusal marker mapped to nil.
func xaBeX64LeafUTryPlain(c any) any {
	if alEq(c, alSym("t2-refused")) {
		return nil
	} else {
		return c
	}
}

// One driver attempt with the untagging passes enabled only when untag-p: `(clone . retry)`, clone nil on a backend
// decline or 't2-refused when only the Win64 Tier-2 opt-in refused it, retry from
// `xa-be-leaf-unbox-air-wits-mod-data-opt`. Declines of an untagged clone are retried without the untagging passes;
// a Win64 Tier-2 refusal only when untagging also added an R9g bailout (otherwise the clone without it is Tier 2 too).
func xaBeX64LeafUTryOpt(d any, flbl any, idx any, td any, untagP any) any {
	return xaBeX64LeafUTryOptU(d, flbl, idx, td, untagP, nil)
}

// The same attempt on the precomputed driver view pu of the unified pipeline when it is a list.
func xaBeX64LeafUTryOptU(d any, flbl any, idx any, td any, untagP any, pu any) any {
	params := xaFfiExpParams(d)
	retTy := alStr(xaFfiExpRet(d))
	cSym := xaFfiExpCSym(d)
	td0 := func() any { if (td == nil) { return xaTgtLookup("x86-64-linux") }; return td }()
	win64P := xaTgtWin64AbiP(td0)
	hit := func() any { if (idx == nil) { return nil }; return alGet(idx, flbl) }()
	ok := alAnd(
		pairp(hit),
		func() any {
			return alAnd(
				xaBeX64LeafUSigP(params, retTy, win64P),
				func() any {
					return alEqual(stringDowncase(alStr(xaAirFnName(alHead(hit)))), stringDowncase(alStr(xaFfiExpAlienFn(d))))
				},
			)
		},
	)
	clsList := func() any { if alTruthy(ok) { return xaFfiClassifyArgs(params, td0, 0) }; return nil }()
	hasStkP := alAnd(ok, func() any { return xaBeLeafClsHasStackP(clsList) })
	u := func() any {
		if (!(alTruthy(ok) && ((!alTruthy(hasStkP)) || (xaListLen(params) <= 16)))) {
			return nil
		} else if pairp(pu) {
			return pu
		} else {
			return xaBeLeafUnboxAirWitsModDataOpt(
				alHead(hit),
				func() any { if alTruthy(xaBeLeafFnHasCallsP(alHead(hit))) { return xaBeLeafIdxFnMap(idx) }; return nil }(),
				params,
				retTy,
				xaBeLeafIdxModData(idx),
				untagP,
			)
		}
	}()
	return alCons(func() any {
		if (u == nil) {
			return nil
		} else {
			lfn := xaBeLeafCseFn(nth(0, u))
			tags := nth(1, u)
			wits := nth(2, u)
			mdata := xaBeLeafIdxModData(idx)
			ro := xaBeLeafMdRo(mdata)
			roNames := xaBeLeafFnRoLbls(lfn, mdata)
			roErrBlks := xaBeLeafWitsRoErrBlks(wits)
			plan0 := func() any { if alTruthy(hasStkP) { return []any{alSym("leaf-c-abi"), clsList, tags, td0} }; return nil }()
			plan := func() any { if (pairp(roNames) || mapp(roErrBlks)) { return []any{alSym("plan-ro"), plan0, roNames, ro, roErrBlks} }; return plan0 }()
			eps := xaBeLeafEntryParams(params, tags)
			fixr := func() any {
				if alTruthy(hasStkP) {
					return xaBeX64LeafFixRegsCls(clsList, tags, win64P, nil)
				} else {
					return xaBeX64LeafFixRegsTags(
						eps,
						func() any { if alTruthy(win64P) { return []any{1, 2, 8, 9} }; return []any{7, 6, 2, 1, 8, 9} }(),
						0,
						nil,
					)
				}
			}()
			memP := xaBeLeafMemMode(lfn, tags, roNames)
			vtgt := func() any { if alTruthy(win64P) { return xaBeX64LeafRaTgtWin64() }; return xaBeX64LeafRaTgtSysv() }()
			stkCls := func() any { if alTruthy(hasStkP) { return clsList }; return nil }()
			a0 := xaBeX64LeafUTryStage(
				lfn,
				flbl,
				cSym,
				vtgt,
				td,
				plan,
				fixr,
				win64P,
				nil,
				memP,
				nil,
				wits,
				params,
				td0,
				tags,
				stkCls,
			)
			a1 := func() any {
				if (a0 == nil) {
					return xaBeX64LeafUTryStage(
						lfn,
						flbl,
						cSym,
						xaBeX64LeafRaTgtCs(win64P),
						td,
						plan,
						fixr,
						win64P,
						true,
						memP,
						true,
						wits,
						params,
						td0,
						tags,
						stkCls,
					)
				} else {
					return a0
				}
			}()
			if (a1 == nil) {
				return xaBeX64LeafUTryStage(
					lfn,
					flbl,
					cSym,
					vtgt,
					td,
					plan,
					fixr,
					win64P,
					nil,
					memP,
					true,
					wits,
					params,
					td0,
					tags,
					stkCls,
				)
			} else {
				return a1
			}
		}
	}(), xaBeLeafURetry(u))
}

// Finish a checked x86-64 leaf clone `r` through Win64 Tier-2 opt-in and exact `xa-be-x64-leaf-u-assemble` acceptance.
// local
func xaBeX64LeafUFinR(r any, cSym any, params any, td0 any, tags any, stkCls any, win64P any) any {
	if (r == nil) {
		return nil
	} else if (alTruthy(win64P) && (alVecRef(r, 1) == 2) && (!alTruthy(xaBeLeafWin64T2P(td0)))) {
		return alSym("t2-refused")
	} else {
		return xaBeX64LeafUAssemble(cSym, params, r, td0, tags, stkCls)
	}
}

// Run one x86-64 leaf RA stage (`r0`/`r1`/`r2`) through exact `xa-be-x64-leaf-u-assemble` acceptance; on a spilling
// caller-stack stage whose first attempt fails assembly (e.g. `xa-be-leaf-promo-walk` rejected `r11` promotion),
// retry that stage with caller-stack `r11` spill forwarding suppressed (`no-stk11-p = t`).
// local
func xaBeX64LeafUTryStage(lfn any, flbl any, cSym any, raTgt any, td any, plan any, fixr any, win64P any, csP any, memP any, spillP any, wits any, params any, td0 any, tags any, stkCls any) any {
	r0 := xaBeX64LeafUCloneCheckedEx(
		xaBeX64LeafUCompilePlanEx(lfn, flbl, cSym, raTgt, td, plan, nil),
		flbl,
		cSym,
		fixr,
		win64P,
		csP,
		memP,
		spillP,
		wits,
	)
	a0 := xaBeX64LeafUFinR(r0, cSym, params, td0, tags, stkCls, win64P)
	if (!(a0 == nil)) {
		return a0
	} else if ((!(stkCls == nil)) && alTruthy(spillP)) {
		return xaBeX64LeafUFinR(
			xaBeX64LeafUCloneCheckedEx(
				xaBeX64LeafUCompilePlanEx(lfn, flbl, cSym, raTgt, td, plan, true),
				flbl,
				cSym,
				fixr,
				win64P,
				csP,
				memP,
				spillP,
				wits,
			),
			cSym,
			params,
			td0,
			tags,
			stkCls,
			win64P,
		)
	} else {
		return nil
	}
}

// Win64 Tier-2 bailout leaves are opt-in (Section 7.7): true when the target descriptor's implementation chain carries
// `"win64-leaf-tier2"`, which the object CLI adds for `--win64-leaf-tier2` (`xa-tgt-with-win64-leaf-tier2`).
func xaBeLeafWin64T2P(td any) any {
	return alAnd(pairp(td), func() any { return xaTgtImplHasP(nth(7, td), "win64-leaf-tier2") })
}

// Build the descriptor and the `xa_lf_fast_<c-sym>` body from a checked clone result r, verify the caller-stack
// prefix exception on the final remapped stream (Section 3.5) and the final-stream structural check;
// returns `#(leaf-clone fast desc tier tags cls-list)` or nil.
func xaBeX64LeafUAssemble(cSym any, params any, r any, td any, tags any, stkCls any) any {
	win64P := alAnd((!(td == nil)), func() any { return xaTgtWin64AbiP(td) })
	abi := func() any { if alTruthy(win64P) { return "win64" }; return "sysv" }()
	tier := alVecRef(r, 1)
	rawP := (tier == 2)
	hasStkP := (!(stkCls == nil))
	eps := xaBeLeafEntryParams(params, tags)
	args := func() any { if alTruthy(hasStkP) { return xaBeX64LeafArgRegsCls(stkCls, win64P, nil) }; return xaBeX64LeafArgRegs(params, win64P, 0, 0, 0, nil) }()
	desc := xaBeX64LeafMkDescEx(abi, alVecRef(r, 2), rawP, args, alVecRef(r, 3), hasStkP)
	k := xaListLen(alVecRef(r, 2))
	ns := xaListLen(xaBeLeafDescSaves(desc))
	delta := alWrap((alVecRef(r, 4) - alWrap((8 * alWrap((k + ns))))))
	body0 := alVecRef(r, 0)
	body1 := func() any { if (alVecRef(r, 3) > 0) { return xaBeX64LeafRemapSpills(body0, delta, nil) }; return body0 }()
	flo := alWrap((0 - alWrap((alWrap((8 * k)) + xaBeLeafDescN(desc)))))
	fhi := alWrap((0 - alWrap((8 * alWrap((k + ns))))))
	divOk := alAnd((alLen(r) > 6), func() any { return alVecRef(r, 6) })
	memM := func() any { if (alLen(r) > 7) { return alVecRef(r, 7) }; return nil }()
	roErrP := alAnd((alLen(r) > 8), func() any { return alVecRef(r, 8) })
	bail := xaBeLeafBailPair(cSym, roErrP)
	stkDesc := func() any {
		if alTruthy(hasStkP) {
			return xaBeLeafRemapStkDescBodyEx(
				alVecRef(r, 5),
				delta,
				body0,
				"x86-64",
				11,
				func() any { if alTruthy(rawP) { return bail }; return nil }(),
			)
		} else {
			return nil
		}
	}()
	stkOk := alOr(
		(!alTruthy(hasStkP)),
		func() any {
			return alAnd(
				xaBeLeafDescFramedP(desc),
				func() any {
					return alAnd(
						xaBeLeafStkDescMatchesClsP(stkDesc, stkCls, tags),
						func() any {
							return xaBeLeafPrefixOkEx3P(
								xaAirListToVec(body1),
								"x86-64",
								func() any { if alTruthy(rawP) { return bail }; return nil }(),
								stkDesc,
								flo,
								fhi,
								win64P,
								divOk,
								memM,
								0,
								roErrP,
							)
						},
					)
				},
			)
		},
	)
	body2 := func() any { if (alTruthy(stkOk) && alTruthy(roErrP)) { return xaBeLeafMergeRoBail(body1, "x86-64", xaBeLeafBailLbl(cSym), alCat(".Lleaf_bail_ro_", cSym), nil) }; return body1 }()
	pack := func() any {
		if (!alTruthy(rawP)) {
			return nil
		} else if alTruthy(hasStkP) {
			return reverse(xaBeX64LeafTagCls(stkCls, tags, win64P, nil))
		} else {
			return reverse(xaBeX64LeafTagArgsTd(eps, 0, 0, 0, win64P, nil))
		}
	}()
	fast := xaBeX64LeafFastBody(cSym, body2, desc, tier, pack)
	if (alTruthy(stkOk) &&
		alTruthy(xaBeLeafDescOkP(desc, tier)) &&
		alTruthy(xaBeX64LeafFinalOkP(fast, desc, tier, cSym))) {
		return []any{alSym("leaf-clone"), fast, desc, tier, tags, stkCls}
	} else {
		return nil
	}
}

// Final-stream structural check of `xa_lf_fast_<c-sym>` (Section 3.6): the exact prologue for a framed body, every
// `ret` and the bailout `jmp xa_lf_slow_<c-sym>` IMMEDIATELY preceded by the exact epilogue (zero instructions in
// between), the bailout label defined exactly once iff Tier 2 and named only by in-clone branches, no stack probe
// (op 182), no branch to an undefined label, and nothing but the frame code touching rsp/rbp (the allowlist already
// excluded both from the clone body).
func xaBeX64LeafFinalOkP(fast any, d any, tier any, cSym any) any {
	code := xaAirListToVec(fast)
	lbls := xaBeLeafMirLabels(code, 0, 0, map[any]any{})
	bail := xaBeLeafBailLbl(cSym)
	slow := xaBeLeafSlowLbl(cSym)
	pro := func() any { if alTruthy(xaBeLeafDescFramedP(d)) { return xaBeX64LeafPrologue(d) }; return nil }()
	epiN := alWrap((xaListLen(xaBeLeafDescCs(d)) + func() any { if (xaBeLeafDescN(d) > 0) { return 2 }; return 1 }()))
	return alAnd(
		alEqual(alVecRef(code, 0), []any{0, xaBeLeafFastLbl(cSym)}),
		func() any {
			return alAnd(
				xaBeLeafMirCapOkP(fast, 0),
				func() any {
					return alAnd(
						xaBeLeafPrefixEqP(code, 1, pro),
						func() any {
							return alAnd(
								func() any { if (tier == 2) { return alHas(lbls, bail) }; return (!(alHas(lbls, bail))) }(),
								func() any {
									return xaBeX64LeafFinalScan(code, 0, lbls, d, epiN, bail, slow)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Section 6.3 per-export MIR cap (Sol R1 C4): the complete `xa_lf_fast_<c-sym>` body AFTER frame expansion (prologue,
// Tier-2 raw saves and packing, clone, epilogues, bailout stub) holds at most 2048 MIR instructions, labels excluded
// (alignment padding counts). Separate from the 2048-byte RA spill bound.
func xaBeLeafMirMax() any {
	return 2048
}

func xaBeLeafMirCapOkP(fast any, n any) any {
	if (n > xaBeLeafMirMax()) {
		return nil
	} else if (fast == nil) {
		return true
	} else if (pairp(alHead(fast)) &&
		(alEqual(alHead(alHead(fast)), 0) || alEq(alHead(alHead(fast)), alSym("lbl")))) {
		return xaBeLeafMirCapOkP(alTail(fast), n)
	} else {
		return xaBeLeafMirCapOkP(alTail(fast), alWrap((n + 1)))
	}
}

// True when the instructions of code from index i begin with the list xs.
func xaBeLeafPrefixEqP(code any, i any, xs any) any {
	if (xs == nil) {
		return true
	} else if (i >= alLen(code)) {
		return nil
	} else if alEqual(alVecRef(code, i), alHead(xs)) {
		return xaBeLeafPrefixEqP(code, alWrap((i + 1)), alTail(xs))
	} else {
		return nil
	}
}

// Walk the fast body: branches resolve to defined labels (or the slow symbol from the stub), no op 182, and each
// `ret` / `jmp slow` of a framed body sits right after the exact epilogue of length epi-n.
func xaBeX64LeafFinalScan(code any, i any, lbls any, d any, epiN any, bail any, slow any) any {
	if (i >= alLen(code)) {
		return true
	} else {
		ins := alVecRef(code, i)
		op := alHead(ins)
		l := xaBeLeafMirBrLbl(ins, "x86-64")
		return alAnd(
			(!(alEqual(op, 182))),
			func() any {
				return alAnd(
					((l == nil) || alHas(lbls, l) || (alEqual(l, slow) && alEqual(op, 7))),
					func() any {
						return alAnd(
							func() any {
								if (alTruthy(xaBeLeafDescFramedP(d)) && (alEqual(op, 21) || (alEqual(op, 7) && alEqual(l, slow)))) {
									return alAnd(
										(i >= epiN),
										func() any {
											return alAnd(
												xaBeLeafPrefixEqP(code, alWrap((i - epiN)), xaBeX64LeafEpilogue(d, ins)),
												func() any {
													return xaBeX64LeafEpiIndepP(
														code,
														alWrap((i - 1)),
														xaBeX64LeafCodePushes(code, 3, nil),
														xaBeX64LeafCodeAlloc(code),
													)
												},
											)
										},
									)
								} else {
									return (!(alEqual(op, 7) && alEqual(l, slow)))
								}
							}(),
							func() any {
								return xaBeX64LeafFinalScan(code, alWrap((i + 1)), lbls, d, epiN, bail, slow)
							},
						)
					},
				)
			},
		)
	}
}

// Assemble the three-symbol x86-64 leaf of export c-sym (Section 3.6): `c-sym` (frameless guard: the RIP-relative
// `rt_lib_init_state` load first, then each per-tag entry check ending in its own flag-setting op and `jne
// xa_lf_slow_<c-sym>`, so an argument that fails its entry check leaves after that check alone (the Section 6.3
// forced-slow no-regression rule), then `init_state ^ 1`, `rt_lib_err_active`, and the `rt_lib_init_errbuf` byte OR-ed
// into r11 with the final `jne`; the checks use r11/r10/rax/r9 (r9 only on SysV) and never touch an argument register;
// Tier 1 then packs the arguments), `xa_lf_fast_<c-sym>` (the clone record's fast body), and `xa_lf_slow_<c-sym>` (the
// general trampoline), contiguous and in that order.
func xaBeX64LeafEmitTramp3(cSym any, alienFn any, params any, retTy any, onErr any, cl any, td any, tags any) any {
	eps := xaBeLeafEntryParams(params, tags)
	win64P := alAnd((!(td == nil)), func() any { return xaTgtWin64AbiP(td) })
	tcR15P := alAnd((!(td == nil)), func() any { return xaTgtTcR15P(td) })
	lSlow := xaBeLeafSlowLbl(cSym)
	rawP := xaBeLeafDescRawP(alVecRef(cl, 2))
	stkCls := func() any { if (alLen(cl) > 5) { return alVecRef(cl, 5) }; return nil }()
	slow0 := func() any { if alTruthy(win64P) { return xaBeX64EmitExportCTrampWin64Err(cSym, alienFn, params, retTy, onErr) }; return xaBeX64EmitExportCTrampSysvV2Opt(cSym, alienFn, params, retTy, tcR15P, onErr, true) }()
	g0 := func() any {
		__th_1 := []any{[]any{0, cSym}, []any{51}}
		return alCons([]any{16, 11, "rt_lib_init_state"}, __th_1)
	}()
	ga := func() any { if (!(stkCls == nil)) { return xaBeX64LeafChkCls(stkCls, tags, win64P, lSlow, g0) }; return xaAppendFast(xaBeX64LeafGEarly(xaBeX64LeafChkArgsTd(eps, win64P, nil), lSlow, nil), g0) }()
	g1 := func() any {
		__th_1 := ga
		__th_2 := alCons([]any{33, 11, 1}, __th_1)
		__th_3 := alCons([]any{16, 0, "rt_lib_err_active"}, __th_2)
		__th_4 := alCons([]any{25, 11, 0}, __th_3)
		__th_5 := alCons([]any{16, 10, "rt_lib_init_errbuf"}, __th_4)
		__th_6 := alCons([]any{31, 10, 255}, __th_5)
		__th_7 := alCons([]any{25, 11, 10}, __th_6)
		return alCons([]any{5, "ne", lSlow}, __th_7)
	}()
	g2 := func() any {
		if alTruthy(rawP) {
			return g1
		} else if (!(stkCls == nil)) {
			return xaBeX64LeafTagCls(stkCls, tags, win64P, g1)
		} else {
			return xaBeX64LeafTagArgsTd(eps, 0, 0, 0, win64P, g1)
		}
	}()
	if alEqual(alHead(slow0), []any{0, cSym}) {
		return xaRevPrepend(
			g2,
			alCons([]any{51}, xaAppendFast(alVecRef(cl, 1), alCons([]any{51}, alCons([]any{0, lSlow}, alTail(slow0))))),
		)
	} else {
		panic(alCat("xa-be-x64-leaf-emit-tramp3: general trampoline must start at its C symbol: ", cSym))
	}
}

// The reversed entry-check stream rcode with every check's final `or r11, rax` / `or r11, r9` (each check's result is
// zero iff its argument passes, and the op before it sets ZF from that result: `shr`, or the `xor` of the 61-bit
// round trip) replaced by `jne slow`, in the same reversed order.
func xaBeX64LeafGEarly(rcode any, slow any, acc any) any {
	if (rcode == nil) {
		return reverse(acc)
	} else if (alEqual(alHead(rcode), []any{25, 11, 0}) || alEqual(alHead(rcode), []any{25, 11, 9})) {
		return xaBeX64LeafGEarly(alTail(rcode), slow, alCons([]any{5, "ne", slow}, acc))
	} else {
		return xaBeX64LeafGEarly(alTail(rcode), slow, alCons(alHead(rcode), acc))
	}
}

// True when fn names a framed leaf fast body (`xa_lf_fast_*`).
func xaObjX64LeafFastP(fn any) any {
	return alAnd(
		stringp(fn),
		func() any {
			return alAnd((alLen(fn) > 11), func() any { return stringEqAt(fn, 0, "xa_lf_fast_") })
		},
	)
}

// True when the reversed unwind op list holds an 8-byte alloc (a `push imm`, op 20, in the prologue).
func xaObjX64UnwHasAllocP(ops any) any {
	if (ops == nil) {
		return nil
	} else if alEq(alHead(alHead(ops)), alSym("alloc")) {
		return true
	} else {
		return xaObjX64UnwHasAllocP(alTail(ops))
	}
}

// Close an rbp frame at its first non-push instruction ins (ending at prolog offset rel): for an `xa_lf_fast_*`
// leaf whose prologue holds no `push imm` and whose first non-push is `sub rsp, N` (N > 0), the record is exactly
// `PUSH_NONVOL rbp`, `PUSH_NONVOL <cs_1..k>`, `ALLOC N` with the prolog ending after `sub rsp, N`, a fixed
// RSP-relative frame (FrameRegister = 0) and NO `SET_FPREG` (rsp never moves between prolog and epilogue); every other
// frame (and a leaf with N = 0) keeps `xa-obj-x64-unw-fp-close`. Returns `(prolog-end . reversed-ops)`.
func xaObjX64LeafUnwClose(fn any, ins any, ops any, pro any, rel any, nk any) any {
	if (alTruthy(xaObjX64LeafFastP(fn)) &&
		alEqual(alHead(ins), 12) &&
		alEqual(nth(1, ins), 4) &&
		numberp(nth(2, ins)) &&
		(nth(2, ins) > 0) &&
		((nth(2, ins) & 7) == 0) &&
		(!alTruthy(xaObjX64UnwHasAllocP(ops)))) {
		return alCons(rel, alCons([]any{alSym("alloc"), rel, nth(2, ins)}, ops))
	} else {
		return alCons(pro, xaObjX64UnwFpClose(fn, ops, pro, nk))
	}
}

// Pushes `(r ...)` of a framed fast body read back from its code (after `push rbp; mov rbp, rsp`, from index i).
func xaBeX64LeafCodePushes(code any, i any, acc any) any {
	if ((i < alLen(code)) && alEqual(alHead(alVecRef(code, i)), 18)) {
		return xaBeX64LeafCodePushes(code, alWrap((i + 1)), alCons(nth(1, alVecRef(code, i)), acc))
	} else {
		return acc
	}
}

// The `sub rsp, N` allocation of a framed fast body read back from its code (0 when absent).
func xaBeX64LeafCodeAlloc(code any) any {
	return xaBeX64LeafCodeAllocAt(code, alWrap((3 + xaListLen(xaBeX64LeafCodePushes(code, 3, nil)))))
}

func xaBeX64LeafCodeAllocAt(code any, i any) any {
	ins := func() any { if (i < alLen(code)) { return alVecRef(code, i) }; return nil }()
	if (pairp(ins) && alEqual(alHead(ins), 12) && alEqual(nth(1, ins), 4)) {
		return nth(2, ins)
	} else {
		return 0
	}
}

// Independent epilogue check ending at index p (the instruction right before `ret` / `jmp slow`): `pop rbp`, then the
// pops of rpushes (the pushes in reverse push order, last pushed first, as read from the prologue), then
// `add rsp, alloc` when the prologue allocated.
func xaBeX64LeafEpiIndepP(code any, p any, rpushes any, alloc any) any {
	return alAnd(
		(p >= 0),
		func() any {
			return alAnd(
				alEqual(alVecRef(code, p), []any{19, 5}),
				func() any {
					return xaBeX64LeafEpiPopsP(code, alWrap((p - 1)), reverse(rpushes), alloc)
				},
			)
		},
	)
}

func xaBeX64LeafEpiPopsP(code any, p any, pushes any, alloc any) any {
	if (pushes == nil) {
		return ((alloc == 0) || ((p >= 0) && alEqual(alVecRef(code, p), []any{11, 4, alloc})))
	} else if ((p >= 0) && alEqual(alVecRef(code, p), []any{19, alHead(pushes)})) {
		return xaBeX64LeafEpiPopsP(code, alWrap((p - 1)), alTail(pushes), alloc)
	} else {
		return nil
	}
}

// Map boxed `!ffi` zero-copy crypto runtime label `rtn` (with exact arity `n`) to its `no-tc` kernel label, or nil.
func xaBeLeafZcRtTarget(rtn any, n any) any {
	if ((!stringp(rtn)) || (alLen(rtn) < 16) || (!(alTruthy(stringEqAt(rtn, 0, "rt_ffi_zc_"))))) {
		return nil
	} else {
		stem := alSub(rtn, 10, alLen(rtn))
		c := xaKvCode(
			stem,
			" sha256:4 hmac_sha256:6 hmac_sha256_trunc:6 aes128_ecb_block:6 aes256_ecb_block:6 chacha20_hp_mask:6 chacha20_block:7 chacha20_xor:9 hkdf_sha256_extract:6 hkdf_sha256_expand:6 hkdf_sha256_expand_label:8 aes128_gcm_seal:< aes128_gcm_open:< aes128_gcm_open_noclobb:< aes256_gcm_seal:< aes256_gcm_open:< aes256_gcm_open_noclobb:< chacha20_poly1305_seal:< chacha20_poly1305_open:< chacha20_poly1305_open_noclobb:< aes128_gcm_ctx_seal:; aes128_gcm_ctx_open:; aes128_gcm_ctx_open_noclobb:; aes256_gcm_ctx_seal:; aes256_gcm_ctx_open:; aes256_gcm_ctx_open_noclobb:; aes128_ecb_ctx_init:3 aes128_ecb_ctx_encrypt_block:5 aes128_ecb_ctx_hp_mask:5 aes128_ecb_ctx_wipe:1 aes256_ecb_ctx_init:3 aes256_ecb_ctx_encrypt_block:5 aes256_ecb_ctx_hp_mask:5 aes256_ecb_ctx_wipe:1 aes128_gcm_ctx_init:3 aes128_gcm_ctx_wipe:1 aes256_gcm_ctx_init:3 aes256_gcm_ctx_wipe:1 ",
		)
		if ((c == 0) || (!(alWrap((c - 48)) == n))) {
			return nil
		} else if ((n == 11) || (n == 12)) {
			return alCat("rt_zc_", stem, "_ctx")
		} else if ((n == 1) || (n == 3) || (n == 5)) {
			return alCat("rt_zc_", stem)
		} else {
			return alCat("rt_zc_", stem, "_raw")
		}
	}
}

// True when `params` is a list of alternating `(c-ptr, i64)` pairs.
// local
func xaBeLeafZcPairsOkP(params any) any {
	if (params == nil) {
		return true
	} else if (pairp(alTail(params)) &&
		alEqual(xaBeX64ParamFty(alHead(params)), "c-ptr") &&
		alEqual(xaBeX64ParamFty(alHead(alTail(params))), "i64")) {
		return xaBeLeafZcPairsOkP(alTail(alTail(params)))
	} else {
		return nil
	}
}

// True when `params` matches the exact zero-copy C-ABI parameter layout for `nparams` (4/6/8/12 pairs, 1/3/5/11 ctx+pairs, or 7/9 counter).
// local
func xaBeLeafZcParamsOkP(params any, nparams any) any {
	if ((nparams == 7) || (nparams == 9)) {
		return alAnd(
			pairp(params),
			func() any {
				return alAnd(
					pairp(alTail(params)),
					func() any {
						return alAnd(
							pairp(alTail(alTail(params))),
							func() any {
								return alAnd(
									alEqual(xaBeX64ParamFty(alHead(params)), "c-ptr"),
									func() any {
										return alAnd(
											alEqual(xaBeX64ParamFty(alHead(alTail(params))), "i64"),
											func() any {
												return alAnd(
													alEqual(xaBeX64ParamFty(nth(2, params)), "i64"),
													func() any {
														return xaBeLeafZcPairsOkP(alTail(alTail(alTail(params))))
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
	} else if ((nparams & 1) == 1) {
		return alAnd(
			pairp(params),
			func() any {
				return alAnd(
					alEqual(xaBeX64ParamFty(alHead(params)), "c-ptr"),
					func() any {
						return xaBeLeafZcPairsOkP(alTail(params))
					},
				)
			},
		)
	} else {
		return xaBeLeafZcPairsOkP(params)
	}
}

// Build name -> block map for AIR-L function blocks `blks` from index `i` to `nb`.
// local
func xaBeLeafZcBlkMap(blks any, i any, nb any, acc any) any {
	if (i >= nb) {
		return acc
	} else {
		b := xaAirVBlkAt(blks, i)
		return xaBeLeafZcBlkMap(blks, alWrap((i + 1)), nb, alPut(acc, alStr(xaAirBlkName(b)), b))
	}
}

// Extract SSA variable name from AIR operand `o` (resolved through `alias`), or nil.
// local
func xaBeLeafZcVar(o any, alias any) any {
	if (pairp(o) && alEq(xaAirVOpTag(o), alSym("var"))) {
		nm := alStr(xaAirVOpArg1(o))
		hit := alGet(alias, nm)
		if (hit == nil) {
			return nm
		} else {
			return hit
		}
	} else {
		return nil
	}
}

// Extract integer immediate, symbol string, zero-arg block-ref name, or single destination name from AIR nodes.
// local
func xaBeLeafZcImmi(o any) any {
	if (pairp(o) && alEq(xaAirVOpTag(o), alSym("imm-i")) && numberp(xaAirVOpArg1(o))) {
		return xaAirVOpArg1(o)
	} else {
		return nil
	}
}

// local
func xaBeLeafZcBref(r any) any {
	if (pairp(r) && alEq(alHead(r), alSym("blk-ref")) && (nth(2, r) == nil)) {
		return alStr(nth(1, r))
	} else {
		return nil
	}
}

// local
func xaBeLeafZcDst1(ins any) any {
	ds := xaAirInstDsts(ins)
	if (pairp(ds) && (alTail(ds) == nil)) {
		return alStr(xaAirVParamName(alHead(ds)))
	} else {
		return nil
	}
}

// True when `cargs` match entry parameter names `pnames` in exact order through `alias`.
// local
func xaBeLeafZcArgsOkP(cargs any, pnames any, alias any) any {
	if ((cargs == nil) && (pnames == nil)) {
		return true
	} else if (pairp(cargs) && pairp(pnames) && alEqual(xaBeLeafZcVar(alHead(cargs), alias), alHead(pnames))) {
		return xaBeLeafZcArgsOkP(alTail(cargs), alTail(pnames), alias)
	} else {
		return nil
	}
}

// Consume leading pure alias instructions (`h.refine`/`l.copy`) in `insts` from `i` to `n`; returns `(next-i . alias)`.
// local
func xaBeLeafZcSkipAlias(insts any, i any, n any, alias any) any {
	if (i >= n) {
		return alCons(i, alias)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		d := xaBeLeafZcDst1(ins)
		sv := func() any { if (pairp(args) && (alEqual(op, "h.refine") || alEqual(op, "l.copy"))) { return xaBeLeafZcVar(alHead(args), alias) }; return nil }()
		if ((!(d == nil)) && (!(sv == nil))) {
			return xaBeLeafZcSkipAlias(insts, alWrap((i + 1)), n, alPut(alias, d, sv))
		} else {
			return alCons(i, alias)
		}
	}
}

// True when `big-nm` is the exact BigInt (`tag == 6`) companion block of an `int` guard diamond targeting `ok-nm`.
// local
func xaBeLeafZcIntBigOkP(bmap any, bigNm any, okNm any, tgNm any) any {
	bb := alGet(bmap, bigNm)
	if ((bb == nil) || (!(xaAirBlkParams(bb) == nil))) {
		return nil
	} else {
		is := xaAirBlkInsts(bb)
		tm := xaAirBlkTerm(bb)
		targs := xaAirTermArgs(tm)
		if (!((xaAirVNinsts(is) == 1) && alEqual(alStr(xaAirTermOp(tm)), "br") && (xaListLen(targs) == 3))) {
			return nil
		} else {
			i0 := xaAirVInstAt(is, 0)
			d0 := xaBeLeafZcDst1(i0)
			a0 := xaAirInstArgs(i0)
			fb := xaBeLeafZcBref(nth(2, targs))
			trp := func() any { if (fb == nil) { return nil }; return alGet(bmap, fb) }()
			return ((!(d0 == nil)) &&
				alEqual(alStr(xaAirInstOp(i0)), "l.eq") &&
				(xaListLen(a0) == 2) &&
				alEqual(xaBeLeafZcVar(nth(0, a0), map[any]any{}), tgNm) &&
				alEqual(xaBeLeafZcImmi(nth(1, a0)), 6) &&
				alEqual(xaBeLeafZcVar(nth(0, targs), map[any]any{}), d0) &&
				alEqual(xaBeLeafZcBref(nth(1, targs)), okNm) &&
				(!(trp == nil)) &&
				(xaAirBlkParams(trp) == nil) &&
				(xaAirVNinsts(xaAirBlkInsts(trp)) == 0) &&
				alEqual(alStr(xaAirTermOp(xaAirBlkTerm(trp))), "trap"))
		}
	}
}

// Check whether block `blk` at `i` is a sound `int` (`tag == 0 || tag == 6`) parameter guard on `pset`; returns `ok-nm` or nil.
// local
func xaBeLeafZcIntGuardNext(bmap any, blk any, i any, n any, pset any, alias any) any {
	is := xaAirBlkInsts(blk)
	tm := xaAirBlkTerm(blk)
	targs := xaAirTermArgs(tm)
	if (!((alWrap((n - i)) == 3) && alEqual(alStr(xaAirTermOp(tm)), "br") && (xaListLen(targs) == 3))) {
		return nil
	} else {
		i0 := xaAirVInstAt(is, i)
		i1 := xaAirVInstAt(is, alWrap((i + 1)))
		i2 := xaAirVInstAt(is, alWrap((i + 2)))
		d0 := xaBeLeafZcDst1(i0)
		d1 := xaBeLeafZcDst1(i1)
		d2 := xaBeLeafZcDst1(i2)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		a2 := xaAirInstArgs(i2)
		pv := func() any { if (alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") && (xaListLen(a0) == 1)) { return xaBeLeafZcVar(nth(0, a0), alias) }; return nil }()
		okNm := xaBeLeafZcBref(nth(1, targs))
		bigNm := xaBeLeafZcBref(nth(2, targs))
		if ((!(pv == nil)) &&
			(!(alGet(pset, pv) == nil)) &&
			(!(d0 == nil)) &&
			(!(d1 == nil)) &&
			(!(d2 == nil)) &&
			alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
			(xaListLen(a1) == 2) &&
			alEqual(xaBeLeafZcVar(nth(0, a1), map[any]any{}), d0) &&
			alEqual(xaBeLeafZcImmi(nth(1, a1)), 7) &&
			alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
			(xaListLen(a2) == 2) &&
			alEqual(xaBeLeafZcVar(nth(0, a2), map[any]any{}), d1) &&
			alEqual(xaBeLeafZcImmi(nth(1, a2)), 0) &&
			alEqual(xaBeLeafZcVar(nth(0, targs), map[any]any{}), d2) &&
			(!(okNm == nil)) &&
			(!(bigNm == nil)) &&
			alTruthy(xaBeLeafZcIntBigOkP(bmap, bigNm, okNm, d1))) {
			return okNm
		} else {
			return nil
		}
	}
}

// Walk `lfn` blocks from `blk` verifying only sound `int` param guards + exact forwarding `call.rt`/`tailcall.rt`.
// local
func xaBeLeafZcWalk(bmap any, blk any, pnames any, pset any, nparams any, alias any, fuel any) any {
	if ((blk == nil) || (fuel <= 0)) {
		return nil
	} else {
		is := xaAirBlkInsts(blk)
		n := xaAirVNinsts(is)
		sk := xaBeLeafZcSkipAlias(is, 0, n, alias)
		i := alHead(sk)
		al1 := alTail(sk)
		tm := xaAirBlkTerm(blk)
		top := alStr(xaAirTermOp(tm))
		targs := xaAirTermArgs(tm)
		if ((i == n) && alEqual(top, "jmp") && (xaListLen(targs) == 1)) {
			nx := xaBeLeafZcBref(nth(0, targs))
			nb := func() any { if (nx == nil) { return nil }; return alGet(bmap, nx) }()
			if ((!(nb == nil)) && (xaAirBlkParams(nb) == nil)) {
				return xaBeLeafZcWalk(bmap, nb, pnames, pset, nparams, al1, alWrap((fuel - 1)))
			} else {
				return nil
			}
		} else if ((i == n) &&
			alEqual(top, "tailcall.rt") &&
			pairp(targs) &&
			pairp(alHead(targs)) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("imm-sym"))) {
			tgt := xaBeLeafZcRtTarget(alStr(xaAirVOpArg1(alHead(targs))), nparams)
			if ((!(tgt == nil)) && alTruthy(xaBeLeafZcArgsOkP(alTail(targs), pnames, al1))) {
				return alCons(tgt, nparams)
			} else {
				return nil
			}
		} else if (i < n) {
			ins := xaAirVInstAt(is, i)
			if alEqual(alStr(xaAirInstOp(ins)), "call.rt") {
				ia := xaAirInstArgs(ins)
				rd := xaBeLeafZcDst1(ins)
				tgt := func() any { if (pairp(ia) && pairp(alHead(ia)) && alEq(xaAirVOpTag(alHead(ia)), alSym("imm-sym"))) { return xaBeLeafZcRtTarget(alStr(xaAirVOpArg1(alHead(ia))), nparams) }; return nil }()
				sk2 := xaBeLeafZcSkipAlias(is, alWrap((i + 1)), n, al1)
				if ((!(rd == nil)) &&
					(!(tgt == nil)) &&
					(alHead(sk2) == n) &&
					alEqual(top, "ret") &&
					(xaListLen(targs) == 1) &&
					alEqual(xaBeLeafZcVar(nth(0, targs), alTail(sk2)), rd) &&
					alTruthy(xaBeLeafZcArgsOkP(alTail(ia), pnames, al1))) {
					return alCons(tgt, nparams)
				} else {
					return nil
				}
			} else {
				nx := xaBeLeafZcIntGuardNext(bmap, blk, i, n, pset, al1)
				nb := func() any { if (nx == nil) { return nil }; return alGet(bmap, nx) }()
				if ((!(nb == nil)) && (xaAirBlkParams(nb) == nil)) {
					return xaBeLeafZcWalk(bmap, nb, pnames, pset, nparams, al1, alWrap((fuel - 1)))
				} else {
					return nil
				}
			}
		} else {
			return nil
		}
	}
}

// Collect string names of AIR parameter list `ps` into `(pnames . pset)`.
// local
func xaBeLeafZcPnames(ps any, nacc any, macc any) any {
	if (ps == nil) {
		return alCons(reverse(nacc), macc)
	} else {
		nm := alStr(xaAirVParamName(alHead(ps)))
		return xaBeLeafZcPnames(alTail(ps), alCons(nm, nacc), alPut(macc, nm, true))
	}
}

// Match an `export-c` descriptor `d` whose AIR-L target `flbl` in `idx` is an exact zero-copy crypto forwarder.
func xaBeLeafZcCryptoMatch(d any, flbl any, idx any) any {
	hit := func() any { if (idx == nil) { return nil }; return alGet(idx, flbl) }()
	params := xaFfiExpParams(d)
	nparams := xaListLen(params)
	retTy := alStr(xaFfiExpRet(d))
	if (!(pairp(hit) &&
		alTruthy(xaBeX64LeafInP(nparams, []any{1, 3, 4, 5, 6, 7, 8, 9, 11, 12})) &&
		(alEqual(retTy, "i64") || alEqual(retTy, "int")) &&
		alTruthy(xaBeLeafZcParamsOkP(params, nparams)) &&
		alEqual(stringDowncase(alStr(xaAirFnName(alHead(hit)))), stringDowncase(alStr(xaFfiExpAlienFn(d)))))) {
		return nil
	} else {
		lfn := alHead(hit)
		blks := xaAirFnBlocks(lfn)
		nb := xaAirVNblks(blks)
		eblk := func() any { if (nb > 0) { return xaAirVBlkAt(blks, 0) }; return nil }()
		pm := xaBeLeafZcPnames(
			func() any { if (eblk == nil) { return nil }; return xaAirBlkParams(eblk) }(),
			nil,
			map[any]any{},
		)
		if (!(xaListLen(alHead(pm)) == nparams)) {
			return nil
		} else {
			return xaBeLeafZcWalk(
				xaBeLeafZcBlkMap(blks, 0, nb, map[any]any{}),
				eblk,
				alHead(pm),
				alTail(pm),
				nparams,
				map[any]any{},
				64,
			)
		}
	}
}

// Build SysV x86-64 `xa_lf_fast_<c-sym>` MIR: tail jump (<= 6 args) or framed stack packer for 7/8 (64B), 9 (80B), 11/12 (96B).
// local
func xaBeX64LeafZcFastBody(cSym any, rtZcSym any, nparams any) any {
	if (nparams <= 6) {
		return []any{[]any{0, xaBeLeafFastLbl(cSym)}, []any{7, rtZcSym}}
	} else {
		fsz := func() any {
			if ((nparams == 7) || (nparams == 8)) {
				return 64
			} else if (nparams == 9) {
				return 80
			} else {
				return 96
			}
		}()
		b0 := alWrap((0 - fsz))
		d := xaBeLeafMkDesc("x86-64", "sysv", true, nil, nil, fsz, nil)
		packRegs := []any{
			[]any{3, 5, b0, 7},
			[]any{3, 5, alWrap((b0 + 8)), 6},
			[]any{3, 5, alWrap((b0 + 16)), 2},
			[]any{3, 5, alWrap((b0 + 24)), 1},
			[]any{3, 5, alWrap((b0 + 32)), 8},
			[]any{3, 5, alWrap((b0 + 40)), 9},
		}
		packStk := func() any {
			if (nparams == 7) {
				return []any{[]any{2, 0, 5, 16}, []any{3, 5, -16, 0}}
			} else if (nparams == 8) {
				return []any{[]any{2, 0, 5, 16}, []any{2, 10, 5, 24}, []any{3, 5, -16, 0}, []any{3, 5, -8, 10}}
			} else if (nparams == 9) {
				return []any{
					[]any{2, 0, 5, 16},
					[]any{2, 10, 5, 24},
					[]any{3, 5, -32, 0},
					[]any{3, 5, -24, 10},
					[]any{2, 0, 5, 32},
					[]any{3, 5, -16, 0},
				}
			} else if (nparams == 11) {
				return []any{
					[]any{2, 0, 5, 16},
					[]any{2, 10, 5, 24},
					[]any{3, 5, -48, 0},
					[]any{3, 5, -40, 10},
					[]any{2, 0, 5, 32},
					[]any{2, 10, 5, 40},
					[]any{3, 5, -32, 0},
					[]any{3, 5, -24, 10},
					[]any{2, 0, 5, 48},
					[]any{27, 10, 10},
					[]any{3, 5, -16, 0},
					[]any{3, 5, -8, 10},
				}
			} else {
				return []any{
					[]any{2, 0, 5, 16},
					[]any{2, 10, 5, 24},
					[]any{3, 5, -48, 0},
					[]any{3, 5, -40, 10},
					[]any{2, 0, 5, 32},
					[]any{2, 10, 5, 40},
					[]any{3, 5, -32, 0},
					[]any{3, 5, -24, 10},
					[]any{2, 0, 5, 48},
					[]any{2, 10, 5, 56},
					[]any{3, 5, -16, 0},
					[]any{3, 5, -8, 10},
				}
			}
		}()
		return alCons([]any{0, xaBeLeafFastLbl(cSym)}, xaAppendFast(
			xaBeX64LeafPrologue(d),
			xaAppendFast(
				packRegs,
				xaAppendFast(
					packStk,
					xaAppendFast([]any{[]any{1, 7, 4}, []any{9, rtZcSym}}, xaBeX64LeafEpilogue(d, []any{21})),
				),
			),
		))
	}
}

// Emit 3-symbol TC-free x86-64 SysV leaf trampoline (`--lib-tc=gs`/`r15`) for zero-copy crypto export `d`, or nil on Win64/mismatch.
func xaBeX64LeafZcTrampTry(d any, flbl any, idx any, td any) any {
	td0 := func() any { if (td == nil) { return xaTgtLookup("x86-64-linux") }; return td }()
	m := func() any { if alTruthy(xaTgtWin64AbiP(td0)) { return nil }; return xaBeLeafZcCryptoMatch(d, flbl, idx) }()
	if (m == nil) {
		return nil
	} else {
		cSym := xaFfiExpCSym(d)
		lSlow := xaBeLeafSlowLbl(cSym)
		slow0 := xaBeX64EmitExportCTrampSysvV2Err(
			cSym,
			flbl,
			xaFfiExpParams(d),
			alStr(xaFfiExpRet(d)),
			xaTgtTcR15P(td0),
			xaFfiExpOnError(d),
		)
		g1 := []any{
			[]any{5, "ne", lSlow},
			[]any{25, 11, 10},
			[]any{31, 10, 255},
			[]any{16, 10, "rt_lib_init_errbuf"},
			[]any{25, 11, 0},
			[]any{16, 0, "rt_lib_err_active"},
			[]any{33, 11, 1},
			[]any{16, 11, "rt_lib_init_state"},
			[]any{51},
			[]any{0, cSym},
		}
		fast := xaBeX64LeafZcFastBody(cSym, alHead(m), alTail(m))
		if alEqual(alHead(slow0), []any{0, cSym}) {
			return xaRevPrepend(
				g1,
				alCons([]any{51}, xaAppendFast(fast, alCons([]any{51}, alCons([]any{0, lSlow}, alTail(slow0))))),
			)
		} else {
			panic(alCat("xa-be-x64-leaf-zc-tramp-try: general trampoline must start at its C symbol: ", cSym))
		}
	}
}

