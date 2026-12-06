// [Alien pure view (go) | 60 fns, 0 structs | 4 effectful]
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alValues(xs ...any) []any { return xs }

// Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
func xavAmirStepInst(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet) any {
	op := alHead(ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	amask := nth(3, st)
	r12b := nth(4, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	soffs := nth(7, st)
	aux := nth(8, st)
	nfx := nth(9, st)
	fpm := nth(10, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	rbpSaved := xavFlagP(flags, 4)
	inGcPro := xavFlagP(flags, 512)
	strictNoalloc := nth(0, rtTbls)
	rmask, wmask, _xrm, _xwm := xavAmirRwMasks(ins)
	mkind, base, disp, width := xavAmirMemInfo(ins)
	isWr := ((mkind == 3) || (mkind == 4) || (mkind == 5))
	isFlt := (mkind == 5)
	isSibWr := (mkind == 7)
	isBd := ((mkind >= 1) && (mkind <= 5))
	be := func() any { if (alTruthy(isBd) || alTruthy(isSibWr)) { return xavFpBaseEa(base, rsp, framed, fpm) }; return nil }()
	fb := numberp(be)
	fea := func() any { if alTruthy(fb) { return alWrap((be + disp)) }; return 0 }()
	rbpOff := alWrap((fea + 8))
	rbpEnd := alWrap((rbpOff + width))
	escErr := xavAmirEscapeErr(ins, rsp, framed, fpm)
	tcEscErr := xavAmirTcEscapeErr(ins, fpm)
	tcWrErr := func() any { if (alTruthy(isBd) && alTruthy(isWr)) { return xavAmirTcWriteErr(ins, base, disp, width, fpm, xavAmirHlblP(ins, prevIns, l2b)) }; return "" }()
	impErr := xavAmirImplicitMemErr(ins, fpm)
	llblEscErr := xavAmirLlblEscapeErr(ins, prevIns, fpm, l2b)
	tcbp := func() any { if (alTruthy(isBd) && alTruthy(isWr)) { return xavFpmTcProv(fpm, base) }; return nil }()
	elblEscErr := xavAmirElblEscapeErr(ins, be, tcbp, fpm)
	mvrErr := func() any {
		if ((op == 71) || (op == 150)) {
			return xavAmirRootWordStoreErr(ins, nth(1, ins), 8, vk)
		} else if (pairp(tcbp) &&
			alEq(alHead(tcbp), alSym("tcb")) &&
			numberp(alTail(tcbp)) &&
			numberp(disp) &&
			(disp >= -1000000000) &&
			(disp <= 1000000000)) {
			return xavAmirRootWordStoreErr(ins, alWrap((alTail(tcbp) + disp)), width, vk)
		} else {
			return ""
		}
	}()
	gcLo := alWrap((-8 * alWrap((nslots + 1))))
	nhi := func() any { if (xavHi(flags) > nslots) { return xavHi(flags) }; return nslots }()
	gcHi := alWrap((-8 * alWrap((nhi + 1))))
	isUncountedCsSave := alAnd(
		framed,
		func() any {
			return alAnd(
				hasPushi,
				func() any {
					return ((nslots == 0) &&
						(op == 3) &&
						(base == 5) &&
						(((!(xavAmirCsSavedBit(nth(3, ins)) == 0)) &&
								(!(alTruthy(xavFlagP(flags, xavAmirCsSavedBit(nth(3, ins)))))) &&
								(!(alTruthy(xavFlagP(flags, xavAmirCsDirtyBit(nth(3, ins))))))) ||
							(((nth(3, ins) == 12) || (nth(3, ins) == 13)) &&
								(disp == xavAmirNhrExpOff(fpm, nth(3, ins))) &&
								(!(disp == 0)) &&
								(!(alTruthy(xavAmirNhrSavedP(fpm, nth(3, ins))))) &&
								(!(alTruthy(xavAmirNhrRegDirtyP(fpm, nth(3, ins))))))))
				},
			)
		},
	)
	if ((op == 46) || (op == 47) || (op == 48) || (op == 49) || (op == 50)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": data pseudo-op ", alStr(op), " reached by control flow"))
	} else if ((op == 142) && alEq(nth(1, ins), 5) && alEq(nth(2, ins), -8)) {
		return xavAmirCountStore(ins, st, fnName, idx)
	} else if (alTruthy(xavFlagP(flags, 1024)) &&
		alTruthy(framed) &&
		((mkind == 1) || (mkind == 2) || (op == 72) || (op == 73) || (op == 74)) &&
		alTruthy(fb) &&
		(metaNgc > 0) &&
		alTruthy(xavAmirUninitGcReadP(rslots, rbpOff, width, metaNgc))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": read of a GC slot never written or left unscanned across a GC call"))
	} else if (alTruthy(xavFlagP(flags, 1024)) &&
		alTruthy(framed) &&
		(op == 19) &&
		(metaNgc > 0) &&
		alTruthy(xavAmirUninitGcReadP(rslots, alWrap((rsp + 8)), 8, metaNgc))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": read of a GC slot never written or left unscanned across a GC call"))
	} else if (alTruthy(xavFlagP(flags, 1024)) &&
		alTruthy(framed) &&
		(metaNgc > 0) &&
		(!(xavAmirUncountedGcAddrOff(ins, rsp, framed, fpm, metaNgc, gcLo) == nil))) {
		loff := xavAmirUncountedGcAddrOff(ins, rsp, framed, fpm, metaNgc, gcLo)
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": address of GC slot [rbp", alStr(loff), "] escapes outside the counted window (nslots=", alStr(nslots), ")"))
	} else if ((mkind == 2) && alTruthy(xavFpmTcStackLoadP(fpm, base, disp, width))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": frame-derived address escapes into an XMM register"))
	} else if ((mkind == 2) && alTruthy(xavFpmTcPtrLoadP(fpm, base, disp, width))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": thread-context address escapes into an XMM register"))
	} else if ((mkind == 2) &&
		(alTruthy(xavAmirLlblRegP(fpm, base)) ||
			alTruthy(xavTcHandlerLoadP(xavFpmTcProv(fpm, base), disp, width)))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": local code label escapes into an XMM register"))
	} else if (alTruthy(isSibWr) && (!(be == nil))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden SIB store via ", xavRegName(base)))
	} else if (alTruthy(isSibWr) && (!(xavFpBaseEa(nth(2, ins), rsp, framed, fpm) == nil))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden SIB store with frame-derived index"))
	} else if (alTruthy(isBd) && (!alTruthy(framed)) && alTruthy(fb) && (fea < rsp)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed access [", xavRegName(base), "+", alStr(disp), "] below rsp"))
	} else if (alTruthy(isBd) &&
		(!alTruthy(framed)) &&
		alTruthy(isWr) &&
		alTruthy(fb) &&
		alTruthy(func() any { if alTruthy(rbpSaved) { return (alWrap((fea + width)) > -8) }; return (alWrap((fea + width)) > 0) }())) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed write overlaps saved rbp/caller frame"))
	} else if (alTruthy(isBd) && (!alTruthy(framed)) && alTruthy(isWr) && (base == 5)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed write through caller [rbp+", alStr(disp), "]"))
	} else if (alTruthy(isWr) && alEq(be, alSym("raw"))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": store through frame-derived address of unknown offset"))
	} else if (alTruthy(isBd) && alTruthy(framed) && alTruthy(fb) && (fea < rsp)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": frame access below current rsp"))
	} else if (alTruthy(isBd) && alTruthy(framed) && alTruthy(isWr) && alTruthy(fb) && (rbpEnd > -8)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)"))
	} else if (alTruthy(isBd) &&
		alTruthy(framed) &&
		alTruthy(isWr) &&
		alTruthy(fb) &&
		(!alTruthy(isUncountedCsSave)) &&
		alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, rbpOff, rbpEnd))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 write overwrites saved callee-saved register slot"))
	} else if (alTruthy(isBd) &&
		alTruthy(framed) &&
		alTruthy(hasPushi) &&
		alTruthy(isFlt) &&
		alTruthy(fb) &&
		(nhi > 0) &&
		(rbpOff < -8) &&
		(rbpEnd > gcHi)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R2 violation: unboxed float/SIMD write overlaps GC-root slots"))
	} else {
		return xavAmirStepRegs(
			ins,
			prevIns,
			prevVk,
			prevAux,
			prevNfx,
			st,
			fnName,
			idx,
			metaNgc,
			isJtblLast,
			l2b,
			rtTbls,
			codeLbls,
			rmask,
			wmask,
			[]any{mkind, base, disp, width, isBd, isWr, isSibWr, isUncountedCsSave},
			[]any{escErr, tcEscErr, tcWrErr, impErr, llblEscErr, elblEscErr, mvrErr},
		)
	}
}

// Second check stage of xav-amir-step-inst: escape, TC-write, code-label and rip-label store/load, root-word and
// r13/r12/rbp write checks, in their original order; `mi`/`errs` carry the first stage's memory facts and messages.
// local
func xavAmirStepRegs(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, rmask int64, wmask int64, mi any, errs any) any {
	op := alHead(ins)
	rsp := nth(0, st)
	flags := nth(2, st)
	amask := nth(3, st)
	r12b := nth(4, st)
	fpm := nth(10, st)
	framed := xavFlagP(flags, 1)
	rbpSaved := xavFlagP(flags, 4)
	mkind := alAt(mi, 0)
	base := alAt(mi, 1)
	isWr := alAt(mi, 5)
	isSibWr := alAt(mi, 6)
	escErr := alAt(errs, 0)
	tcEscErr := alAt(errs, 1)
	tcWrErr := alAt(errs, 2)
	impErr := alAt(errs, 3)
	llblEscErr := alAt(errs, 4)
	elblEscErr := alAt(errs, 5)
	mvrErr := alAt(errs, 6)
	if (!(alEqual(escErr, ""))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", escErr))
	} else if (!(alEqual(tcEscErr, ""))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", tcEscErr))
	} else if (!(alEqual(tcWrErr, ""))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", tcWrErr))
	} else if (alTruthy(isSibWr) &&
		((!(xavFpmTcProv(fpm, base) == nil)) || (!(xavFpmTcProv(fpm, nth(2, ins)) == nil)))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden SIB store into the thread context"))
	} else if (!(alEqual(impErr, ""))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", impErr))
	} else if ((alTruthy(isWr) && alTruthy(xavAmirLlblRegP(fpm, base))) ||
		(alTruthy(isSibWr) &&
			(alTruthy(xavAmirLlblRegP(fpm, base)) || alTruthy(xavAmirLlblRegP(fpm, nth(2, ins))))) ||
		((op == 17) && alTruthy(xavAmirCodeRefP(nth(1, ins), l2b)))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": store through a local code label or jump-table address"))
	} else if ((alTruthy(isWr) && alTruthy(xavAmirElblRegP(fpm, base))) ||
		(alTruthy(isSibWr) &&
			(alTruthy(xavAmirElblRegP(fpm, base)) || alTruthy(xavAmirElblRegP(fpm, nth(2, ins)))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": store through a rip-relative label address"))
	} else if ((((mkind == 1) || (mkind == 2)) && alTruthy(xavAmirElblRegP(fpm, base))) ||
		((mkind == 6) &&
			(alTruthy(xavAmirElblRegP(fpm, base)) || alTruthy(xavAmirElblRegP(fpm, nth(3, ins)))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": load through a rip-relative label address"))
	} else if (!(alEqual(llblEscErr, ""))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", llblEscErr))
	} else if (!(alEqual(elblEscErr, ""))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", elblEscErr))
	} else if (!(alEqual(mvrErr, ""))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", mvrErr))
	} else if ((!((wmask & 8192) == 0)) && (!(alTruthy(xavAmirNhrSavedP(fpm, 13))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden write to nursery limit reg r13"))
	} else if ((!((wmask & 4096) == 0)) &&
		(!(alTruthy(xavAmirNhrSavedP(fpm, 12)))) &&
		(!(((op == 11) && (nth(1, ins) == 12) && (nth(2, ins) > 0) && ((nth(2, ins) & 7) == 0)) ||
			((op == 14) &&
				(nth(1, ins) == 12) &&
				(!((amask & xavBit(nth(2, ins))) == 0)) &&
				(nth(3, ins) > 0) &&
				((nth(3, ins) & 7) == 0)) ||
			((op == 1) && (nth(1, ins) == 12) && (!((r12b & xavBit(nth(2, ins))) == 0)))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unauthorized write to nursery pointer r12"))
	} else if ((!((wmask & 32) == 0)) &&
		(!(((op == 1) &&
				(nth(1, ins) == 5) &&
				(nth(2, ins) == 4) &&
				(!alTruthy(framed)) &&
				(rsp == -8) &&
				alTruthy(rbpSaved)) ||
			((op == 19) && (nth(1, ins) == 5) && alTruthy(rbpSaved) && (rsp == -8))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unauthorized write to frame pointer rbp"))
	} else {
		return xavAmirStepCs(
			ins,
			prevIns,
			prevVk,
			prevAux,
			prevNfx,
			st,
			fnName,
			idx,
			metaNgc,
			isJtblLast,
			l2b,
			rtTbls,
			codeLbls,
			rmask,
			wmask,
			mi,
		)
	}
}

// Third stage of xav-amir-step-inst: rejects writes to unsaved callee-saved registers, then computes the dirty bits,
// saved offsets, alloc/r12 masks, aux word and frame map that the opcode transfer stages consume.
// local
func xavAmirStepCs(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, rmask int64, wmask int64, mi any) (any, any, any) {
	op := alHead(ins)
	rsp := nth(0, st)
	flags := nth(2, st)
	amask := nth(3, st)
	r12b := nth(4, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	soffs := nth(7, st)
	aux := nth(8, st)
	fpm := nth(10, st)
	framed := xavFlagP(flags, 1)
	base := alAt(mi, 1)
	disp := alAt(mi, 2)
	width := alAt(mi, 3)
	isBd := alAt(mi, 4)
	isWr := alAt(mi, 5)
	isUncountedCsSave := alAt(mi, 7)
	wCs := (wmask & 49160)
	savedCsRegs := (func() any { if alTruthy(xavFlagP(flags, 8)) { return 8 }; return 0 }() | (func() any { if alTruthy(xavFlagP(flags, 16)) { return 16384 }; return 0 }() | func() any { if alTruthy(xavFlagP(flags, 32)) { return 32768 }; return 0 }()))
	unsavedW := (wCs & (savedCsRegs ^ 65535))
	if (!(unsavedW == 0)) {
		return nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: write to unsaved callee-saved reg ", xavRegName(xavFirstBitLoop(unsavedW, 0)))
	} else {
		isRest3 := ((op == 2) &&
			(nth(1, ins) == 3) &&
			(nth(2, ins) == 5) &&
			alHas(soffs, 3) &&
			(nth(3, ins) == alGet(soffs, 3)))
		isRest14 := ((op == 2) &&
			(nth(1, ins) == 14) &&
			(nth(2, ins) == 5) &&
			alHas(soffs, 14) &&
			(nth(3, ins) == alGet(soffs, 14)))
		isRest15 := ((op == 2) &&
			(nth(1, ins) == 15) &&
			(nth(2, ins) == 5) &&
			alHas(soffs, 15) &&
			(nth(3, ins) == alGet(soffs, 15)))
		f1 := func() any {
			if alTruthy(isRest3) {
				return xavFlagClr(flags, 64)
			} else if (!((wmask & 8) == 0)) {
				return xavFlagSet(flags, 64)
			} else {
				return flags
			}
		}()
		f2 := func() any {
			if alTruthy(isRest14) {
				return xavFlagClr(f1, 128)
			} else if (!((wmask & 16384) == 0)) {
				return xavFlagSet(f1, 128)
			} else {
				return f1
			}
		}()
		f3 := func() any {
			if alTruthy(isRest15) {
				return xavFlagClr(f2, 256)
			} else if (!((wmask & 32768) == 0)) {
				return xavFlagSet(f2, 256)
			} else {
				return f2
			}
		}()
		f3b := func() any {
			if ((!((wmask & 512) == 0)) ||
				(op == 53) ||
				(((op == 71) || (op == 150)) &&
					alTruthy(func() any {
						off := nth(1, ins)
						return ((!numberp(off)) || ((off > 200) && (off < 216)))
					}())) ||
				(alTruthy(isBd) && alTruthy(isWr) && alTruthy(xavAmirTcbMvWriteP(fpm, base, disp, width)))) {
				return xavFlagClr(f3, 2048)
			} else {
				return f3
			}
		}()
		mvCmovP := xavAmirMvCmovOkP(
			prevIns,
			ins,
			alAnd(
				xavFlagP(f3b, 4096),
				func() any {
					return alAnd(xavFlagP(f3b, 8192), func() any { return xavFlagP(f3b, 16384) })
				},
			),
			vk,
		)
		f3c := func() any {
			if ((op == 18) ||
				(op == 19) ||
				(op == 20) ||
				(!((wmask & 16) == 0)) ||
				(((op == 71) || (op == 150)) &&
					alTruthy(func() any {
						off := nth(1, ins)
						return (numberp(off) && (off > 208) && (off < 232))
					}())) ||
				(alTruthy(isBd) && alTruthy(isWr) && alTruthy(xavAmirTcbMvWriteP(fpm, base, disp, width)))) {
				return xavFlagClr(f3b, 28672)
			} else if ((op == 70) && (nth(1, ins) == 11) && (nth(2, ins) == 216) && alTruthy(xavFlagP(f3b, 4096))) {
				return xavFlagSet(f3b, 8192)
			} else {
				fc0 := func() any { if (!((wmask & 2048) == 0)) { return xavFlagClr(f3b, 8192) }; return f3b }()
				if ((!alTruthy(mvCmovP)) && (!((wmask & 262) == 0))) {
					return xavFlagClr(fc0, 16384)
				} else {
					return fc0
				}
			}
		}()
		f4 := func() any { if (alTruthy(isUncountedCsSave) && (!(xavAmirCsSavedBit(nth(3, ins)) == 0))) { return xavFlagSet(f3c, xavAmirCsSavedBit(nth(3, ins))) }; return f3c }()
		soffs1 := func() any { if alTruthy(isUncountedCsSave) { return alPut(soffs, nth(3, ins), disp) }; return soffs }()
		isNhrSave12 := alAnd(isUncountedCsSave, func() any { return (nth(3, ins) == 12) })
		isNhrSave13 := alAnd(isUncountedCsSave, func() any { return (nth(3, ins) == 13) })
		isRest12 := ((op == 2) &&
			(nth(1, ins) == 12) &&
			(nth(2, ins) == 5) &&
			alHas(soffs, 12) &&
			(nth(3, ins) == alGet(soffs, 12)))
		isRest13 := ((op == 2) &&
			(nth(1, ins) == 13) &&
			(nth(2, ins) == 5) &&
			alHas(soffs, 13) &&
			(nth(3, ins) == alGet(soffs, 13)))
		w12 := (!((wmask & 4096) == 0))
		w13 := (!((wmask & 8192) == 0))
		nhrCs0 := alMapGetOr(fpm, 39, 0)
		nhrCs1 := func() any {
			if alTruthy(isNhrSave12) {
				return (nhrCs0 | 1)
			} else if alTruthy(isNhrSave13) {
				return (nhrCs0 | 2)
			} else {
				return nhrCs0
			}
		}()
		nhrCs2 := func() any {
			if alTruthy(isRest12) {
				return (nhrCs1 & (4 ^ -1))
			} else if (alTruthy(w12) && (!((nhrCs1 & 1) == 0))) {
				return (nhrCs1 | 4)
			} else {
				return nhrCs1
			}
		}()
		nhrCs3 := func() any {
			if alTruthy(isRest13) {
				return (nhrCs2 & (8 ^ -1))
			} else if (alTruthy(w13) && (!((nhrCs2 & 2) == 0))) {
				return (nhrCs2 | 8)
			} else {
				return nhrCs2
			}
		}()
		r12BorrowedP := (!((nhrCs3 & 5) == 0))
		notw := ((wmask ^ 65535) & 65535)
		am1 := func() any {
			a0 := func() any { if alTruthy(r12BorrowedP) { return (amask & (notw & (4096 ^ 65535))) }; return ((amask & notw) | 4096) }()
			if ((op == 1) && (!((amask & xavBit(nth(2, ins))) == 0))) {
				return (a0 | xavBit(nth(1, ins)))
			} else if ((op == 14) &&
				(!((amask & xavBit(nth(2, ins))) == 0)) &&
				(nth(3, ins) >= 0) &&
				((nth(3, ins) & 7) == 0)) {
				return (a0 | xavBit(nth(1, ins)))
			} else {
				return a0
			}
		}()
		b1 := func() any {
			if (alTruthy(w12) || alTruthy(r12BorrowedP)) {
				return 0
			} else {
				b0 := (r12b & notw)
				if ((op == 14) &&
					(!((amask & xavBit(nth(2, ins))) == 0)) &&
					(nth(3, ins) > 0) &&
					((nth(3, ins) & 7) == 0)) {
					return (b0 | xavBit(nth(1, ins)))
				} else if ((op == 11) &&
					(nth(2, ins) > 0) &&
					((nth(2, ins) & 7) == 0) &&
					((!((amask & xavBit(nth(1, ins))) == 0)) || (!((r12b & xavBit(nth(1, ins))) == 0)))) {
					return (b0 | xavBit(nth(1, ins)))
				} else {
					return b0
				}
			}
		}()
		aux1 := xavAmirFxSlotLoad(
			xavAmirStepAux(ins, prevIns, prevAux, aux, vk, amask, wmask),
			ins,
			rsp,
			framed,
			rslots,
			fpm,
		)
		fpm0 := xavAmirLlblStep(
			ins,
			prevIns,
			fpm,
			xavAmirCstackStep(
				ins,
				fpm,
				xavAmirCslotFillStep(
					ins,
					prevIns,
					rsp,
					fpm,
					xavStepFpm(ins, rsp, framed, xavAmirPairFpm(ins, prevIns, fpm), rmask, wmask),
				),
			),
			l2b,
			rmask,
			wmask,
			codeLbls,
		)
		fpm1 := func() any {
			if (!(nhrCs3 == 0)) {
				return alPut(fpm0, 39, nhrCs3)
			} else if alHas(fpm0, 39) {
				return alDel(fpm0, 39)
			} else {
				return fpm0
			}
		}()
		return xavAmirStepXfer(
			ins,
			prevIns,
			prevVk,
			prevAux,
			prevNfx,
			st,
			fnName,
			idx,
			metaNgc,
			isJtblLast,
			l2b,
			rtTbls,
			codeLbls,
			[]any{f4, soffs1, am1, b1, aux1, fpm1, mvCmovP},
			wmask,
		)
	}
}

// Fourth stage of xav-amir-step-inst: dispatches the opcode-specific transfer (push/pop, rsp arithmetic, calls, or
// control flow and every other instruction) in the original clause order.
// local
func xavAmirStepXfer(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, nx any, wmask int64) any {
	op := alHead(ins)
	if ((op == 18) || (op == 20) || (op == 19)) {
		return xavAmirStepPushPop(
			ins,
			prevIns,
			prevVk,
			prevAux,
			prevNfx,
			st,
			fnName,
			idx,
			metaNgc,
			isJtblLast,
			l2b,
			rtTbls,
			codeLbls,
			nx,
			wmask,
		)
	} else if (((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) ||
		((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) ||
		((op == 12) && (nth(1, ins) == 4)) ||
		((op == 11) && (nth(1, ins) == 4))) {
		return xavAmirStepRsp(
			ins,
			prevIns,
			prevVk,
			prevAux,
			prevNfx,
			st,
			fnName,
			idx,
			metaNgc,
			isJtblLast,
			l2b,
			rtTbls,
			codeLbls,
			nx,
			wmask,
		)
	} else if ((op == 9) || (op == 59)) {
		return xavAmirStepCall(
			ins,
			prevIns,
			prevVk,
			prevAux,
			prevNfx,
			st,
			fnName,
			idx,
			metaNgc,
			isJtblLast,
			l2b,
			rtTbls,
			codeLbls,
			nx,
			wmask,
		)
	} else {
		return xavAmirStepCtl(
			ins,
			prevIns,
			prevVk,
			prevAux,
			prevNfx,
			st,
			fnName,
			idx,
			metaNgc,
			isJtblLast,
			l2b,
			rtTbls,
			codeLbls,
			nx,
			wmask,
		)
	}
}

// Transfer for push r (18), push-i (20) and pop r (19): frame-slot, saved-register and prologue checks plus the
// pushed or popped slot's value kind.
// local
func xavAmirStepPushPop(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, nx any, wmask int64) any {
	op := alHead(ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	nfx := nth(9, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	rbpSaved := xavFlagP(flags, 4)
	inGcPro := xavFlagP(flags, 512)
	nhi := func() any { if (xavHi(flags) > nslots) { return xavHi(flags) }; return nslots }()
	f4 := alAt(nx, 0)
	soffs1 := alAt(nx, 1)
	am1 := alAt(nx, 2)
	b1 := alAt(nx, 3)
	aux1 := alAt(nx, 4)
	fpm1 := alAt(nx, 5)
	if (op == 18) {
		r := nth(1, ins)
		nrsp := alWrap((rsp - 8))
		poff := alWrap((nrsp + 8))
		if ((r == 5) && (alTruthy(framed) || (!(rsp == 0)) || alTruthy(rbpSaved))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical push rbp"))
		} else if (alTruthy(framed) && (!alTruthy(hasPushi)) && (rsp == -8)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: framed prologue must start with push-i nslots"))
		} else if (alTruthy(framed) &&
			alTruthy(hasPushi) &&
			((poff > -16) ||
				alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, alWrap((poff + 8)))))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: push overwrites protected frame slot"))
		} else {
			csb := xavAmirCsSavedBit(r)
			isProSave := alAnd(
				framed,
				func() any {
					return alAnd(
						hasPushi,
						func() any {
							return alAnd(
								inGcPro,
								func() any {
									return alAnd(
										(nslots > 0),
										func() any {
											return alAnd(
												(!(csb == 0)),
												func() any {
													return alAnd(
														(!(alTruthy(xavFlagP(f4, csb)))),
														func() any {
															return xavAmirIsGcSlotP(framed, hasPushi, nslots, poff)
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
			nfl := func() any {
				if ((r == 5) && (!alTruthy(framed)) && (rsp == 0) && (!alTruthy(rbpSaved))) {
					return xavFlagSet(f4, 4)
				} else if alTruthy(isProSave) {
					return xavFlagSet(f4, csb)
				} else {
					return xavFlagClr(f4, 512)
				}
			}()
			soffs2 := func() any { if alTruthy(isProSave) { return alPut(soffs1, r, poff) }; return soffs1 }()
			nrslots := func() any {
				if (alTruthy(framed) && (!alTruthy(isProSave)) && (poff <= -16)) {
					rk := xavVkGet(vk, r)
					if ((rk == 2) || (rk == 0)) {
						return alPut(rslots, poff, true)
					} else if alTruthy(xavNfxP(nfx, r)) {
						return alPut(rslots, poff, alSym("nfx"))
					} else if alHas(rslots, poff) {
						return alDel(rslots, poff)
					} else {
						return rslots
					}
				} else {
					return rslots
				}
			}()
			return alValues(true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx, fpm1), nil)
		}
	} else if (op == 20) {
		imm := nth(1, ins)
		nrsp := alWrap((rsp - 8))
		poff := alWrap((nrsp + 8))
		if (alTruthy(framed) && (!alTruthy(hasPushi)) && (rsp == -8)) {
			nhrMeta := func() any { if (metaNgc == 0) { return xavAmirNhrHdrMeta(imm) }; return 0 }()
			if (nhrMeta > 0) {
				pfl := xavHiSet(xavFlagSet(xavFlagSet(f4, 2), 512), 0)
				return alValues(true, xavAmirMkSt(nrsp, 0, pfl, am1, b1, vk, rslots, soffs1, aux1, nfx, alPut(fpm1, 38, nhrMeta)), nil)
			} else if (imm < 0) {
				return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": negative prologue nslots ", alStr(imm)))
			} else {
				pfl := xavHiSet(xavFlagSet(xavFlagSet(f4, 2), 512), imm)
				return alValues(true, xavAmirMkSt(
					nrsp,
					imm,
					func() any { if ((metaNgc > 0) && (imm < metaNgc)) { return xavFlagSet(pfl, 1024) }; return pfl }(),
					am1,
					b1,
					vk,
					rslots,
					soffs1,
					aux1,
					nfx,
					fpm1,
				), nil)
			}
		} else if (alTruthy(framed) &&
			alTruthy(hasPushi) &&
			((poff > -16) ||
				alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, alWrap((poff + 8)))))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: push-i overwrites protected frame slot"))
		} else {
			nfl := xavFlagClr(f4, 512)
			nrslots := func() any {
				if (alTruthy(framed) && (poff <= -16)) {
					if alEqual(imm, 7) {
						return alPut(rslots, poff, alSym("nfx"))
					} else if alEqual(alMod(imm, 8), 0) {
						if alHas(rslots, poff) {
							return alDel(rslots, poff)
						} else {
							return rslots
						}
					} else {
						return alPut(rslots, poff, true)
					}
				} else {
					return rslots
				}
			}()
			return alValues(true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), nil)
		}
	} else if (op == 19) {
		r := nth(1, ins)
		nrsp := alWrap((rsp + 8))
		if (r == 4) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden pop rsp"))
		} else if (nrsp > 0) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": pop underflow (rsp > 0)"))
		} else if ((r == 5) && ((!alTruthy(rbpSaved)) || (!(rsp == -8)))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical pop rbp"))
		} else if (alTruthy(framed) &&
			alTruthy(func() any {
				if alTruthy(hasPushi) {
					return alOr(
						(nrsp > -16),
						func() any {
							return alOr(
								((nhi > 0) && (nrsp > alWrap((-8 * alWrap((nhi + 2)))))),
								func() any {
									return xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, alWrap((nrsp + 8)))
								},
							)
						},
					)
				} else {
					return (nrsp > -8)
				}
			}())) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: pop rises into protected frame slot"))
		} else if (alTruthy(rbpSaved) && (!(r == 5)) && (nrsp > -8)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: pop rises above saved rbp slot"))
		} else {
			poff := alWrap((rsp + 8))
			rtag := func() any { if (alTruthy(framed) && (poff <= -16)) { return alGet(rslots, poff) }; return nil }()
			nfl := func() any { if (r == 5) { return xavFlagClr(f4, 2623) }; return xavFlagClr(f4, 512) }()
			nsoffs := func() any { if (r == 5) { return map[any]any{} }; return soffs1 }()
			nrslots := func() any { if (alTruthy(framed) && alHas(rslots, poff)) { return alDel(rslots, poff) }; return rslots }()
			popVk := func() any {
				if ((r == 5) || (!alTruthy(framed))) {
					return 2
				} else if (poff > -16) {
					return 2
				} else if (alEq(rtag, alSym("nfx")) || alEq(rtag, alSym("fx"))) {
					return 1
				} else if alEq(rtag, alSym("uninit")) {
					if ((!(alTruthy(xavFlagP(f4, 1024)))) || alTruthy(xavAmirIsGcSlotP(framed, hasPushi, nhi, poff))) {
						return 2
					} else {
						return 3
					}
				} else if (!(rtag == nil)) {
					return 2
				} else {
					return 3
				}
			}()
			nnfx := xavNfxPut(
				nfx,
				r,
				alAnd(framed, func() any { return ((!(r == 5)) && (poff <= -16) && alEq(rtag, alSym("nfx"))) }),
			)
			return alValues(true, xavAmirMkSt(
				nrsp,
				nslots,
				nfl,
				am1,
				b1,
				xavVkSet(vk, r, popVk),
				nrslots,
				nsoffs,
				aux1,
				nnfx,
				func() any { if (r == 5) { return xavAmirNhrTeardownFpm(fpm1) }; return fpm1 }(),
			), nil)
		}
	} else {
		return nil
	}
}

// Transfer for the rsp/rbp frame moves (mov rbp,rsp / mov rsp,rbp) and rsp arithmetic (sub/add rsp, k).
// local
func xavAmirStepRsp(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, nx any, wmask int64) any {
	op := alHead(ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	nfx := nth(9, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	rbpSaved := xavFlagP(flags, 4)
	gcLo := alWrap((-8 * alWrap((nslots + 1))))
	nhi := func() any { if (xavHi(flags) > nslots) { return xavHi(flags) }; return nslots }()
	f4 := alAt(nx, 0)
	soffs1 := alAt(nx, 1)
	am1 := alAt(nx, 2)
	b1 := alAt(nx, 3)
	aux1 := alAt(nx, 4)
	fpm1 := alAt(nx, 5)
	if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) {
		return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagSet(f4, 1), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), nil)
	} else if ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) {
		if (!(alTruthy(framed) && alTruthy(rbpSaved))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": illegal mov rsp, rbp"))
		} else {
			return alValues(true, xavAmirMkSt(
				-8,
				nslots,
				xavFlagClr(f4, 2619),
				am1,
				b1,
				vk,
				map[any]any{},
				map[any]any{},
				aux1,
				nfx,
				xavAmirNhrTeardownFpm(fpm1),
			), nil)
		}
	} else if ((op == 12) && (nth(1, ins) == 4)) {
		k := nth(2, ins)
		if (alTruthy(framed) && (!alTruthy(hasPushi)) && (rsp == -8)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: framed prologue missing push-i nslots"))
		} else if ((k < 0) || (!((k & 7) == 0))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": invalid sub rsp, ", alStr(k)))
		} else {
			nrsp := alWrap((rsp - k))
			nrslots0 := func() any { if (alTruthy(framed) && alTruthy(hasPushi) && (nslots > 0)) { return xavAmirTaintGcRange(alWrap((nrsp + 8)), alWrap((rsp + 8)), gcLo, rslots) }; return rslots }()
			nrslots := func() any { if alTruthy(framed) { return xavAmirUninitBelowWindow(alWrap((nrsp + 8)), alWrap((rsp + 8)), nslots, nrslots0, nil) }; return nrslots0 }()
			return alValues(true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), nil)
		}
	} else if ((op == 11) && (nth(1, ins) == 4)) {
		k := nth(2, ins)
		nrsp := alWrap((rsp + k))
		if ((k < 0) ||
			(!((k & 7) == 0)) ||
			(nrsp > 0) ||
			(alTruthy(rbpSaved) && (nrsp > -8)) ||
			(alTruthy(framed) &&
				alTruthy(func() any {
					if alTruthy(hasPushi) {
						return alOr(
							(nrsp > -16),
							func() any {
								return alOr(
									((nhi > 0) && (nrsp > alWrap((-8 * alWrap((nhi + 2)))))),
									func() any {
										return xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, alWrap((nrsp + 8)))
									},
								)
							},
						)
					} else {
						return (nrsp > -8)
					}
				}()))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": invalid add rsp, ", alStr(k)))
		} else {
			return alValues(true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), nil)
		}
	} else {
		return nil
	}
}

// Transfer for call (9) / call-r (59): R1 and R4 checks at the safepoint, then the post-call clobbered state.
// local
func xavAmirStepCall(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, nx any, wmask int64) any {
	op := alHead(ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	nfx := nth(9, st)
	fpm := nth(10, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	strictNoalloc := nth(0, rtTbls)
	gcLo := alWrap((-8 * alWrap((nslots + 1))))
	nhi := func() any { if (xavHi(flags) > nslots) { return xavHi(flags) }; return nslots }()
	f4 := alAt(nx, 0)
	soffs1 := alAt(nx, 1)
	am1 := alAt(nx, 2)
	b1 := alAt(nx, 3)
	aux1 := alAt(nx, 4)
	if ((op == 9) || (op == 59)) {
		tgt := func() any { if (op == 9) { return nth(1, ins) }; return nil }()
		isTrap := alAnd((!(tgt == nil)), func() any { return xavTrapLabelP(tgt) })
		isGcCall := ((!alTruthy(isTrap)) && ((tgt == nil) || (!(alHas(strictNoalloc, tgt)))))
		if ((rsp > 0) || (!((rsp & 7) == 0))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unaligned/positive rsp=", alStr(rsp), " at call"))
		} else if ((op == 59) && (!((alMapGetOr(fpm, 36, 0) & xavBit(nth(1, ins))) == 0))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden indirect call-r to local code label"))
		} else if ((op == 9) && alTruthy(xavAmirLlblRegP(fpm, xavAmirTrampTargetReg(tgt)))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden indirect transfer through ", tgt, " to local code label in ", xavRegName(xavAmirTrampTargetReg(tgt))))
		} else if (alTruthy(isTrap) &&
			alEqual(tgt, "rt_unwind_return") &&
			(!(alEqual(xavAmirDeliverErr(st, 1), "")))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", xavAmirDeliverErr(st, 1)))
		} else if alTruthy(xavAmirNhrUnsavedDeclP(fpm)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: call/trap ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }(), " before declared r12/r13 save"))
		} else if ((alHas(fpm, 38) || alTruthy(xavAmirNhrDirtyP(fpm))) &&
			(!alTruthy(isTrap)) &&
			alTruthy(func() any {
				mirNhr := func() any { if (xavListLen(rtTbls) > 5) { return nth(5, rtTbls) }; return nil }()
				return ((op == 59) ||
					(!(stringp(tgt) &&
						(alTruthy(xavAmirRtNhrSafeP(tgt, strictNoalloc)) || ((!(mirNhr == nil)) && alHas(mirNhr, tgt))))))
			}())) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: heap-register-clobbering call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }(), " while r12/r13 borrowed"))
		} else if (alTruthy(isTrap) && (!(alEqual(xavAmirCallProvErr(op, tgt, st, fnName, idx), "")))) {
			return alValues(nil, st, xavAmirCallProvErr(op, tgt, st, fnName, idx))
		} else if alTruthy(isTrap) {
			return alValues(true, st, nil)
		} else if (alTruthy(isGcCall) && (!(alTruthy(framed) && alTruthy(hasPushi)))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: GC-capable call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }(), " without counted frame header"))
		} else if (alTruthy(isGcCall) && (metaNgc > 0) && (nslots < metaNgc) && (!(alTruthy(xavFlagP(f4, 1024))))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: push-i nslots=", alStr(nslots), " smaller than required GC slots ", alStr(metaNgc)))
		} else if (alTruthy(isGcCall) && (nhi > 0) && (rsp > alWrap((-8 * alWrap((nhi + 2)))))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: nslots=", alStr(nhi), " exceeds allocated stack rsp=", alStr(rsp)))
		} else if (alTruthy(isGcCall) &&
			(nhi > 0) &&
			alTruthy(xavAmirRslotsBadP(rslots, framed, hasPushi, nslots, nhi))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R1 violation: raw/uninit value live in GC-root slot at call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }()))
		} else if (alTruthy(isGcCall) &&
			(nhi > 0) &&
			((alTruthy(xavFlagP(f4, 8)) && (xavVkGet(vk, 3) == 2)) ||
				(alTruthy(xavFlagP(f4, 16)) && (xavVkGet(vk, 14) == 2)) ||
				(alTruthy(xavFlagP(f4, 32)) && (xavVkGet(vk, 15) == 2)))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R1 violation: raw unboxed value in callee-saved GC root reg at call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }()))
		} else if (alTruthy(isGcCall) &&
			alTruthy(xavFlagP(f4, 1024)) &&
			alTruthy(framed) &&
			(metaNgc > 0) &&
			(!(alEqual(xavAmirFpmUncountedGcErr(fpm, 0, nslots, metaNgc, gcLo), "")))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", xavAmirFpmUncountedGcErr(fpm, 0, nslots, metaNgc, gcLo)))
		} else if (!(alEqual(xavAmirCallProvErr(
			op,
			func() any { if (op == 59) { return nth(1, ins) }; return tgt }(),
			st,
			fnName,
			idx,
		), ""))) {
			return alValues(nil, st, xavAmirCallProvErr(
				op,
				func() any { if (op == 59) { return nth(1, ins) }; return tgt }(),
				st,
				fnName,
				idx,
			))
		} else {
			gset, _gclr, _xset, _xclr := xavCallClobberMasks(tgt, rtTbls, map[any]any{})
			isAllocCall := (alEqual(tgt, "rt_alloc") || alEqual(tgt, "rt_alloc_slow"))
			isF64abiTgt := alAnd(stringp(tgt), func() any { return xavStrEndsWithP(tgt, "$f64") })
			isUserCall := alAnd((!alTruthy(isF64abiTgt)), func() any { return xavMvUserCallP(tgt) })
			retVk := func() any { if (alTruthy(isF64abiTgt) || alTruthy(isAllocCall) || alTruthy(xavRtI64UnboxP(tgt))) { return 2 }; return 1 }()
			vk0 := xavVkClobberMaskLoop(vk, gset, 0)
			vk1a := xavVkSet(vk0, 0, retVk)
			vk1 := func() any { if (alTruthy(isUserCall) && (!(alEqual(tgt, "rt_b_funcall")))) { return xavVkSet(xavVkSet(xavVkSet(vk1a, 2, 1), 1, 1), 8, 1) }; return vk1a }()
			nam := func() any { if alTruthy(isGcCall) { return func() any { if alTruthy(isAllocCall) { return 4097 }; return 4096 }() }; return ((am1 & 53256) | 4096) }()
			nb1 := func() any { if alTruthy(isGcCall) { return 0 }; return (b1 & 53256) }()
			nauxFx := func() any {
				csFx := (alShr(aux1, 16) & 49160)
				if alTruthy(xavRtFxRetP(tgt)) {
					return (csFx | 1)
				} else {
					return csFx
				}
			}()
			naux := xavAmirPackAux(0, nauxFx, 0)
			nnfx0 := (nfx & ((gset ^ 65535) & 65535))
			nnfx := xavNfxPut(nnfx0, 0, xavRtNonfxRetP(tgt))
			nfpm := xavUbndDelMaskLoop(
				xavAmirLlblClr(
					xavFpmCatchChanged(xavFpmDelMask(fpm, (gset | 1))),
					func() any { if alEqual(tgt, "rt_tail_guard_chk") { return 0 }; return 1 }(),
				),
				(gset | 1),
				0,
			)
			nflCall := func() any {
				fc := xavFlagClr(f4, 31232)
				if alTruthy(isUserCall) {
					return xavFlagSet(fc, 16384)
				} else {
					return fc
				}
			}()
			return alValues(true, xavAmirMkSt(
				rsp,
				nslots,
				nflCall,
				nam,
				nb1,
				vk1,
				func() any { if (alTruthy(isGcCall) && alTruthy(framed) && alTruthy(xavFlagP(f4, 1024))) { return xavAmirUninitBelowWindow(alWrap((rsp + 8)), -8, nslots, rslots, true) }; return rslots }(),
				soffs1,
				naux,
				nnfx,
				nfpm,
			), nil)
		}
	} else {
		return nil
	}
}

// Transfer for conditional tail jcc, ret (21), jmp (7/8) and jmp-r (60) R3 checks; every other instruction updates
// the value kinds and raw slots (xav-amir-update-vkind).
// local
func xavAmirStepCtl(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, nx any, wmask int64) any {
	op := alHead(ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	amask := nth(3, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	aux := nth(8, st)
	nfx := nth(9, st)
	fpm := nth(10, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	rbpSaved := xavFlagP(flags, 4)
	nhi := func() any { if (xavHi(flags) > nslots) { return xavHi(flags) }; return nslots }()
	f4 := alAt(nx, 0)
	soffs1 := alAt(nx, 1)
	am1 := alAt(nx, 2)
	b1 := alAt(nx, 3)
	aux1 := alAt(nx, 4)
	fpm1 := alAt(nx, 5)
	mvCmovP := alAt(nx, 6)
	if (((op == 5) || (op == 6)) &&
		alEqual(nth(2, ins), "rt_unwind_return") &&
		(!(alEqual(xavAmirDeliverErr(st, 1), "")))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", xavAmirDeliverErr(st, 1)))
	} else if (((op == 5) || (op == 6)) &&
		alTruthy(xavTrapLabelP(nth(2, ins))) &&
		alTruthy(xavAmirNhrUnsavedDeclP(fpm))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: trap jump ", alStr(nth(2, ins)), " before declared r12/r13 save"))
	} else if (((op == 5) || (op == 6)) &&
		(!(alHas(l2b, xavLblKey(nth(2, ins))))) &&
		(!(alEqual(xavAmirCallProvErr(op, nth(2, ins), st, fnName, idx), "")))) {
		return alValues(nil, st, xavAmirCallProvErr(op, nth(2, ins), st, fnName, idx))
	} else if (((op == 5) || (op == 6)) &&
		(!(alHas(l2b, xavLblKey(nth(2, ins))))) &&
		(!(alTruthy(xavTrapLabelP(nth(2, ins))))) &&
		((!(rsp == 0)) ||
			alTruthy(framed) ||
			alTruthy(rbpSaved) ||
			(!((f4 & 448) == 0)) ||
			alTruthy(xavAmirNhrDirtyP(fpm1)) ||
			pairp(alMapGetOr(fpm, 35, nil)))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: conditional tail jcc to ", alStr(nth(2, ins)), func() any {
			if (!(rsp == 0)) {
				return alCat(" with rsp=", alStr(rsp))
			} else if (alTruthy(framed) || alTruthy(rbpSaved)) {
				return " with unpopped frame"
			} else if ((!((f4 & 448) == 0)) || alTruthy(xavAmirNhrDirtyP(fpm1))) {
				return " with dirty callee-saved reg"
			} else {
				return " with a catch record still installed"
			}
		}()))
	} else if (op == 21) {
		if (!(rsp == 0)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: ret with non-zero rsp=", alStr(rsp)))
		} else if (alTruthy(framed) || alTruthy(rbpSaved)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: ret with unpopped frame"))
		} else if ((!((f4 & 448) == 0)) || alTruthy(xavAmirNhrDirtyP(fpm1))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: ret with unrestored callee-saved reg"))
		} else if pairp(alMapGetOr(fpm, 35, nil)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: ret with a catch record still installed"))
		} else {
			return alValues(true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), nil)
		}
	} else if ((op == 7) || (op == 8)) {
		tgt := nth(1, ins)
		if (alEqual(tgt, "rt_unwind_return") && (!(alEqual(xavAmirDeliverErr(st, 1), "")))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ", xavAmirDeliverErr(st, 1)))
		} else if (alTruthy(xavTrapLabelP(tgt)) && alTruthy(xavAmirNhrUnsavedDeclP(fpm))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: trap jump ", alStr(tgt), " before declared r12/r13 save"))
		} else if alTruthy(xavAmirLlblRegP(fpm, xavAmirTrampTargetReg(tgt))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden indirect transfer through ", tgt, " to local code label in ", xavRegName(xavAmirTrampTargetReg(tgt))))
		} else if (!(alEqual(xavAmirCallProvErr(op, tgt, st, fnName, idx), ""))) {
			return alValues(nil, st, xavAmirCallProvErr(op, tgt, st, fnName, idx))
		} else if (alHas(l2b, xavLblKey(tgt)) || alTruthy(xavTrapLabelP(tgt))) {
			return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), nil)
		} else if (!(rsp == 0)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: tail jmp to ", alStr(tgt), " with rsp=", alStr(rsp)))
		} else if (alTruthy(framed) || alTruthy(rbpSaved)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: tail jmp to ", alStr(tgt), " with unpopped frame"))
		} else if ((!((f4 & 448) == 0)) || alTruthy(xavAmirNhrDirtyP(fpm1))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: tail jmp to ", alStr(tgt), " with dirty callee-saved reg"))
		} else if pairp(alMapGetOr(fpm, 35, nil)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: tail jmp to ", alStr(tgt), " with a catch record still installed"))
		} else {
			return alValues(true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), nil)
		}
	} else if (op == 60) {
		if alTruthy(isJtblLast) {
			return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), nil)
		} else if (!((alMapGetOr(fpm, 36, 0) & xavBit(nth(1, ins))) == 0)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden indirect jmp-r to local code label"))
		} else if (!(alEqual(xavAmirCallProvErr(op, nth(1, ins), st, fnName, idx), ""))) {
			return alValues(nil, st, xavAmirCallProvErr(op, nth(1, ins), st, fnName, idx))
		} else if (!(rsp == 0)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: indirect tail jmp-r with rsp=", alStr(rsp)))
		} else if (alTruthy(framed) || alTruthy(rbpSaved)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: indirect tail jmp-r with unpopped frame"))
		} else if ((!((f4 & 448) == 0)) || alTruthy(xavAmirNhrDirtyP(fpm1))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: indirect tail jmp-r with dirty callee-saved reg"))
		} else if pairp(alMapGetOr(fpm, 35, nil)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: indirect tail jmp-r with a catch record still installed"))
		} else {
			return alValues(true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), nil)
		}
	} else {
		if (!((wmask & 16) == 0)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unauthorized write to rsp"))
		} else if alTruthy(mvCmovP) {
			d := nth(2, ins)
			s := nth(3, ins)
			nvk := xavVkSet(vk, d, 1)
			nnfx := xavNfxPut(nfx, d, alOr(xavNfxP(nfx, d), func() any { return xavNfxP(nfx, s) }))
			cf0 := xavFpmDelMask(fpm1, xavBit(d))
			cf1 := func() any { if alHas(fpm, s) { return alPut(cf0, d, alSym("raw")) }; return cf0 }()
			cf2 := func() any { if alHas(fpm, alWrap((s + 16))) { return alPut(cf1, alWrap((d + 16)), alSym("raw")) }; return cf1 }()
			return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, nvk, rslots, soffs1, aux1, nnfx, cf2), nil)
		} else {
			nvk0, nrslots, nnfx0 := xavAmirUpdateVkind(
	ins,
	prevIns,
	prevVk,
	prevAux,
	prevNfx,
	rsp,
	framed,
	hasPushi,
	nhi,
	amask,
	aux,
	vk,
	rslots,
	nfx,
	codeLbls,
	fpm,
)
			rawLd := xavAmirRawLoadP(ins, rsp, framed, xavFlagP(f4, 1024), rslots, aux1, fpm)
			nvk := func() any { if alTruthy(rawLd) { return xavVkSet(nvk0, xavAmirLoadDst(ins), 2) }; return nvk0 }()
			nnfx := func() any { if alTruthy(rawLd) { return xavNfxClr(nnfx0, xavAmirLoadDst(ins)) }; return nnfx0 }()
			return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, nvk, nrslots, soffs1, aux1, nnfx, fpm1), nil)
		}
	}
}

// Mark every GPR whose bit is set in `mask` tagged (`1`): on a fixnum-guard edge those registers are proven to hold a
// value with its low 3 bits clear, i.e. a valid fixnum, whatever raw producer (imul by an odd constant, add of a raw
// operand) last wrote them, so R1 may root them and arithmetic on two of them stays tagged.
func xavVkFxMaskLoop(vk int64, mask int64, r int64) int64 {
	if (r >= 16) {
		return vk
	} else {
		return xavVkFxMaskLoop(
			func() any { if ((mask & xavBit(r)) == 0) { return vk }; return xavVkSet(vk, r, 1) }(),
			mask,
			alWrap((r + 1)),
		)
	}
}

// Drop from a fixnum-guard mask the registers R2-03 keeps raw even when their low bits are clear: rsp, rbp, r12, r13,
// frame-derived copies (`fpm`, field 10), allocation-pointer copies (`amask`, field 3), untagged heap-object
// pointers (`aux >> 32`, field 8) and local code labels or exact label addresses (fpm keys 36, 37: a 16-byte aligned
// label passes the guard yet is never a value) of state `st`.
func xavFxVkMask(mask int64, st []any) int64 {
	fpm := nth(10, st)
	deny := (12336 | ((nth(3, st) & 65535) | ((alShr(nth(8, st), 32) & 65535) | (alMapGetOr(fpm, 36, 0) | alMapGetOr(fpm, 37, 0)))))
	return xavFxVkMaskLoop((mask & (deny ^ 65535)), fpm, 0)
}

// Clear the bits of `mask` whose register has a frame-pointer provenance entry in `fpm`.
func xavFxVkMaskLoop(mask int64, fpm XaiFpMap, r int64) int64 {
	if ((r >= 16) || (alLen(fpm) == 0)) {
		return mask
	} else if ((!((mask & xavBit(r)) == 0)) && alHas(fpm, r)) {
		return xavFxVkMaskLoop((mask ^ xavBit(r)), fpm, alWrap((r + 1)))
	} else {
		return xavFxVkMaskLoop(mask, fpm, alWrap((r + 1)))
	}
}

// Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
func xavVkClobberMaskLoop(vk int64, mask int64, r int64) int64 {
	if (r >= 16) {
		return vk
	} else {
		vk1 := func() any { if (!((mask & xavBit(r)) == 0)) { return xavVkSet(vk, r, 2) }; return vk }()
		return xavVkClobberMaskLoop(vk1, mask, alWrap((r + 1)))
	}
}

// Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
// with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
func xavAmirMvCmovOkP(prevIns any, ins []any, mvCntOk bool, vk int64) bool {
	return (alTruthy(mvCntOk) &&
		(!(prevIns == nil)) &&
		(alHead(prevIns) == 10) &&
		(nth(1, prevIns) == 11) &&
		(alHead(ins) == 76) &&
		alEqual(nth(1, ins), "le") &&
		(xavVkGet(vk, nth(3, ins)) == 1) &&
		alTruthy(func() any {
			k := nth(2, prevIns)
			d := nth(2, ins)
			return (((k == 1) && (d == 2)) || ((k == 2) && (d == 1)) || ((k == 3) && (d == 8)))
		}()))
}

// Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
// proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
func xavAmirFallthroughMvMarkerP(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64) bool {
	return ((alWrap((e - s)) >= 3) &&
		alTruthy(func() any {
			i2 := alAt(imap, alWrap((e - 3)))
			i1 := alAt(imap, alWrap((e - 2)))
			i0 := alAt(imap, alWrap((e - 1)))
			return alAnd(
				(alHead(i2) == 70),
				func() any {
					return alAnd(
						(nth(2, i2) == 224),
						func() any {
							return alAnd(
								(alHead(i1) == 22),
								func() any {
									return alAnd(
										(nth(1, i1) == nth(1, i2)),
										func() any {
											return alAnd(
												(nth(2, i1) == 4),
												func() any {
													return alAnd(
														((alHead(i0) == 5) || (alHead(i0) == 6)),
														func() any {
															return alAnd(
																alEqual(nth(1, i0), "ne"),
																func() any {
																	return func() any {
																		tgt := nth(2, i0)
																		return alOr(
																			xavTrapLabelP(tgt),
																			func() any {
																				return func() any {
																					tk := xavLblKey(tgt)
																					return (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk)))
																				}()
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
								},
							)
						},
					)
				},
			)
		}()))
}

// Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
// proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
func xavAmirFallthroughCatchPtrP(imap XaiInstVec, s int64, e int64) bool {
	return ((alWrap((e - s)) >= 3) &&
		alEqual(alAt(imap, alWrap((e - 3))), []any{70, 9, 208}) &&
		alEqual(alAt(imap, alWrap((e - 2))), []any{10, 9, 0}) &&
		alEqual(alAt(imap, alWrap((e - 1))), []any{5, "e", "rt_unwind_return"}))
}

// Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
// that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
func xavAmirCatchArenaUnwindP(imap XaiInstVec, idx int64, end int64) bool {
	return ((alWrap((idx + 20)) == end) &&
		alEqual(alAt(imap, idx), []any{18, 7}) &&
		alEqual(alAt(imap, alWrap((idx + 1))), []any{18, 2}) &&
		alEqual(alAt(imap, alWrap((idx + 2))), []any{18, 1}) &&
		alEqual(alAt(imap, alWrap((idx + 3))), []any{18, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 4))), []any{18, 9}) &&
		alEqual(alAt(imap, alWrap((idx + 5))), []any{1, 10, 4}) &&
		alEqual(alAt(imap, alWrap((idx + 6))), []any{31, 4, -16}) &&
		alEqual(alAt(imap, alWrap((idx + 7))), []any{18, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 8))), []any{12, 4, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 9))), []any{2, 7, 9, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 10))), []any{1, 6, 9}) &&
		alEqual(alAt(imap, alWrap((idx + 11))), []any{9, "rt_arena_unwind_to"}) &&
		alEqual(alAt(imap, alWrap((idx + 12))), []any{11, 4, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 13))), []any{19, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 14))), []any{1, 4, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 15))), []any{19, 9}) &&
		alEqual(alAt(imap, alWrap((idx + 16))), []any{19, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 17))), []any{19, 1}) &&
		alEqual(alAt(imap, alWrap((idx + 18))), []any{19, 2}) &&
		alEqual(alAt(imap, alWrap((idx + 19))), []any{19, 7}))
}

// Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
// publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
func xavAmirCatchRetTailP(imap XaiInstVec, idx int64, end int64) bool {
	return ((alWrap((idx + 11)) == end) &&
		alTruthy(func() any {
			i0 := alAt(imap, idx)
			return (pairp(i0) &&
				(xavListLen(i0) == 3) &&
				alEqual(alHead(i0), 4) &&
				alEqual(nth(1, i0), 11) &&
				numberp(nth(2, i0)) &&
				(!(f64p(nth(2, i0)))) &&
				(nth(2, i0) >= 2) &&
				(nth(2, i0) <= 8))
		}()) &&
		alEqual(alAt(imap, alWrap((idx + 1))), []any{71, 216, 11}) &&
		alEqual(alAt(imap, alWrap((idx + 2))), []any{2, 10, 9, 16}) &&
		alEqual(alAt(imap, alWrap((idx + 3))), []any{71, 224, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 4))), []any{2, 10, 9, 0}) &&
		alEqual(alAt(imap, alWrap((idx + 5))), []any{71, 208, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 6))), []any{2, 5, 9, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 7))), []any{2, 4, 9, 16}) &&
		alEqual(alAt(imap, alWrap((idx + 8))), []any{2, 11, 9, 24}) &&
		alEqual(alAt(imap, alWrap((idx + 9))), []any{1, 0, 7}) &&
		alEqual(alAt(imap, alWrap((idx + 10))), []any{60, 11}))
}

// Raw-slot map without its 'fx proofs (they become clean, i.e. tagged), for the registration edge of a handler
// (xav-amir-exec-blk): no fixnum proof from where its address was materialized may outlive a later store.
func xavRslotsDropFx(rslots XaiRslotsMap) XaiRslotsMap {
	if (alLen(rslots) == 0) {
		return rslots
	} else {
		return xavRslotsDropFxLoop(mapKeys(rslots), rslots)
	}
}

// Delete the 'fx entries among keys `ks` of `rslots`.
func xavRslotsDropFxLoop(ks XaiIntList, rslots XaiRslotsMap) XaiRslotsMap {
	if (ks == nil) {
		return rslots
	} else if alEq(alGet(rslots, alHead(ks)), alSym("fx")) {
		return xavRslotsDropFxLoop(alTail(ks), alDel(rslots, alHead(ks)))
	} else {
		return xavRslotsDropFxLoop(alTail(ks), rslots)
	}
}

// Lea-rip entry `(r L rsp)` of register `r` in `lrip`: `r` still holds label L's raw address from an earlier same-block
// `lea-rip` executed at entry_rsp-relative `rsp`, or nil.
func xavAmirLripEnt(lrip []any, r int64) any {
	if (lrip == nil) {
		return nil
	} else if (alHead(alHead(lrip)) == r) {
		return alHead(lrip)
	} else {
		return xavAmirLripEnt(alTail(lrip), r)
	}
}

// Keep the lea-rip provenance entries whose register is outside the write mask `wm`.
func xavAmirLripKill(lrip []any, wm int64, acc []any) []any {
	if (lrip == nil) {
		return reverse(acc)
	} else if ((wm & xavBit(alHead(alHead(lrip)))) == 0) {
		return xavAmirLripKill(alTail(lrip), wm, alCons(alHead(lrip), acc))
	} else {
		return xavAmirLripKill(alTail(lrip), wm, acc)
	}
}

// Advance same-block lea-rip provenance across `ins`, executed at entry_rsp-relative `rsp`: drop every register `ins`
// may write (fail-closed superset, all registers on calls and unknown ops), then record `(15 r L)` as `(r L rsp)`: `r`
// holds label L's raw address (a named label or a numbered local code label), materialized where rsp was `rsp`.
func xavAmirLripStep(ins []any, lrip []any, rsp int64) []any {
	wm := xavGprWriteSuperset(ins)
	kept := func() any { if ((lrip == nil) || (wm == 0)) { return lrip }; return xavAmirLripKill(lrip, wm, nil) }()
	if ((alHead(ins) == 15) && numberp(nth(1, ins)) && (stringp(nth(2, ins)) || numberp(nth(2, ins)))) {
		return alCons([]any{nth(1, ins), nth(2, ins), rsp}, kept)
	} else {
		return kept
	}
}

// Previous instruction handed to the static-object tagging rules and the catch-record handler check: when `ins` tags
// (lea-rm 14 / add-ri 11) or stores (mov-mr 3) a register that still holds a lea-rip raw address from earlier in the
// block (a scheduler or the Rule-5d move commute may slot independent instructions in between), the synthetic adjacent
// `(15 r L rsp)`, whose 4th element is the rsp at that lea-rip (the rsp of the catch edge it emitted); otherwise the
// real previous instruction.
func xavAmirLripPrev(ins []any, prevIns any, lrip []any) any {
	if (lrip == nil) {
		return prevIns
	} else {
		op := alHead(ins)
		r := func() any {
			if (op == 14) {
				return nth(2, ins)
			} else if (op == 11) {
				return nth(1, ins)
			} else if (op == 3) {
				return nth(3, ins)
			} else {
				return -1
			}
		}()
		ent := func() any { if (r < 0) { return nil }; return xavAmirLripEnt(lrip, r) }()
		if (ent == nil) {
			return prevIns
		} else {
			return []any{15, r, nth(1, ent), nth(2, ent)}
		}
	}
}

// Advance `idx` past any leading `(0 lbl)` label pseudo-instructions inside `[idx, end)`.
// local
func xavAmirSkipLbls(imap XaiInstVec, idx int64, end int64) int64 {
	if ((idx < end) && (alHead(alAt(imap, idx)) == 0)) {
		return xavAmirSkipLbls(imap, alWrap((idx + 1)), end)
	} else {
		return idx
	}
}

// Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting the catch edges of its throw points
// into the handler of the innermost catch record this function installed (xav-amir-throw-edge).
// `next-tail-k` is the MV count (`2..8`) of the block's sole fallthrough `xav-amir-catch-ret-tail-p` successor (or `0`
// when the successor is not an immediate catch-ret unwind tail, rejecting non-tail `xav-amir-catch-arena-unwind-p`).
// `lrip` tracks registers still holding a same-block lea-rip address (see xav-amir-lrip-step); it starts empty per block.
// `jinfo` is `nil` or `(list load-idx tlbl span)` for verified jump-table blocks (enforcing `0 <= idx < span` pre-step).
func xavAmirExecBlk(idx int64, end int64, imap XaiInstVec, st []any, fnName string, metaNgc any, isJtbl bool, jinfo any, nextTailK int64, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, catchEdges XaiEdgeList, prevIns any, prevVk int64, prevAux int64, prevNfx int64, lrip []any) any {
	if (idx >= end) {
		return alValues(true, st, catchEdges, nil)
	} else if (alTruthy(xavAmirCatchArenaUnwindP(imap, idx, end)) &&
		alTruthy(func() any {
			rsp := nth(0, st)
			fl := nth(2, st)
			soffs := nth(7, st)
			return alAnd(
				xavFlagP(fl, 2048),
				func() any {
					return alAnd(
						xavFlagP(fl, 1),
						func() any {
							return alAnd(
								xavFlagP(fl, 2),
								func() any {
									return ((!(alTruthy(xavFlagP(fl, 512)))) &&
										(rsp <= -16) &&
										((rsp & 7) == 0) &&
										(!(alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, alWrap((rsp - 32)), alWrap((rsp + 8)))))))
								},
							)
						},
					)
				},
			)
		}())) {
		if (nextTailK <= 0) {
			return alValues(nil, st, catchEdges, alCat(fnName, "@", alStr(idx), ": h.catch-ret arena-unwind block must fall through directly to a catch-ret unwind tail"))
		} else {
			derr := xavAmirDeliverErr(st, nextTailK)
			fpm := nth(10, st)
			f0 := xavFpmCallClobber(fpm, 2049, 0)
			f1 := xavFpmDelMask(f0, 1088)
			f2 := func() any { if alHas(fpm, 9) { return alPut(f1, 6, alGet(fpm, 9)) }; return f1 }()
			f3 := func() any { if alHas(fpm, 25) { return alPut(f2, 22, alGet(fpm, 25)) }; return f2 }()
			f4 := alPut(f3, 10, xavFpmAddOff(nth(0, st), -40))
			nst := xavAmirMkSt(
				nth(0, st),
				nth(1, st),
				xavFlagClr(nth(2, st), 29184),
				((nth(3, st) & 53256) | 4096),
				(nth(4, st) & 53256),
				xavVkClobberMaskLoop(nth(5, st), 3137, 0),
				nth(6, st),
				nth(7, st),
				xavAmirPackAux(0, (alShr(nth(8, st), 16) & 49160), 0),
				(nth(9, st) & 62398),
				xavUbndDelMaskLoop(xavFpmCatchChanged(f4), 4039, 0),
			)
			if alEqual(derr, "") {
				return alValues(true, nst, catchEdges, nil)
			} else {
				return alValues(nil, st, catchEdges, alCat(fnName, "@", alStr(idx), ": ", derr))
			}
		}
	} else if (alTruthy(xavAmirCatchRetTailP(imap, idx, end)) &&
		alTruthy(func() any {
			rsp := nth(0, st)
			fl := nth(2, st)
			return alAnd(
				xavFlagP(fl, 2048),
				func() any {
					return alAnd(
						xavFlagP(fl, 1),
						func() any {
							return alAnd(
								xavFlagP(fl, 2),
								func() any {
									return ((!(alTruthy(xavFlagP(fl, 512)))) && (rsp <= 0) && ((rsp & 7) == 0))
								},
							)
						},
					)
				},
			)
		}())) {
		derr := xavAmirDeliverErr(st, nth(2, alAt(imap, idx)))
		if (!(alEqual(derr, ""))) {
			return alValues(nil, st, catchEdges, alCat(fnName, "@", alStr(idx), ": ", derr))
		} else {
			tok, tedges, terr := xavAmirThrowEdge(alAt(imap, idx), st, st, true, l2b, fnName, idx, catchEdges)
			if (tok == nil) {
				return alValues(nil, st, catchEdges, terr)
			} else {
				return alValues(true, st, tedges, nil)
			}
		}
	} else {
		ins := alAt(imap, idx)
		isLast := (idx == alWrap((end - 1)))
		curVk := nth(5, st)
		curAux := nth(8, st)
		curNfx := nth(9, st)
		jberr := func() any { if (pairp(jinfo) && (idx == nth(0, jinfo))) { return xavAmirJtblBoundsErr(ins, st, nth(1, jinfo), nth(2, jinfo), fnName, idx) }; return "" }()
		if (!(alEqual(jberr, ""))) {
			return alValues(nil, st, catchEdges, jberr)
		} else {
			ok, nst0, err := xavAmirStepInst(
	ins,
	xavAmirLripPrev(ins, prevIns, lrip),
	prevVk,
	prevAux,
	prevNfx,
	st,
	fnName,
	idx,
	metaNgc,
	alAnd(isLast, func() any { return isJtbl }),
	l2b,
	rtTbls,
	codeLbls,
)
			if (ok == nil) {
				return alValues(nil, st, catchEdges, err)
			} else {
				nst1 := xavAmirLlblRawSt(nst0)
				nfpmU := xavUbndStepInst(ins, nth(10, nst1))
				nst := xavAmirMkSt(
					nth(0, nst1),
					nth(1, nst1),
					nth(2, nst1),
					nth(3, nst1),
					nth(4, nst1),
					nth(5, nst1),
					nth(6, nst1),
					nth(7, nst1),
					nth(8, nst1),
					nth(9, nst1),
					nfpmU,
				)
				tok, ce1, terr := xavAmirThrowEdge(ins, st, nst, nil, l2b, fnName, idx, catchEdges)
				if (tok == nil) {
					return alValues(nil, st, catchEdges, terr)
				} else {
					ce2 := func() any {
						if ((alHead(ins) == 15) &&
							alHas(l2b, xavLblKey(nth(2, ins))) &&
							(alGet(l2b, xavLblKey(nth(2, ins))) > 0)) {
							return alCons(alCons(alGet(l2b, xavLblKey(nth(2, ins))), xavAmirHandlerSt(
								xavAmirMkSt(
									nth(0, nst),
									nth(1, nst),
									nth(2, nst),
									nth(3, nst),
									nth(4, nst),
									nth(5, nst),
									xavRslotsDropFx(nth(6, nst)),
									nth(7, nst),
									nth(8, nst),
									nth(9, nst),
									nth(10, nst),
								),
								nth(0, st),
								alMapGetOr(nth(10, st), 35, nil),
							)), ce1)
						} else {
							return ce1
						}
					}()
					return xavAmirExecBlk(
						alWrap((idx + 1)),
						end,
						imap,
						nst,
						fnName,
						metaNgc,
						isJtbl,
						jinfo,
						nextTailK,
						l2b,
						rtTbls,
						codeLbls,
						ce2,
						ins,
						curVk,
						curAux,
						curNfx,
						xavAmirLripStep(ins, lrip, nth(0, st)),
					)
				}
			}
		}
	}
}

// Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
func xavAmirPropEdges(edges XaiEdgeList, inStates XaiStateMap, wl XaiIntList, fnName string) (any, any, any, any) {
	if (edges == nil) {
		return true, inStates, wl, nil
	} else {
		e := alHead(edges)
		tgt := alHead(e)
		st := alTail(e)
		if (!(alHas(inStates, tgt))) {
			return xavAmirPropEdges(alTail(edges), alPut(inStates, tgt, st), alCons(tgt, wl), fnName)
		} else {
			ok, mrg := xavAmirStMerge(alGet(inStates, tgt), st, fnName, tgt)
			if (ok == nil) {
				return nil, inStates, wl, mrg
			} else if alTruthy(xavAmirStEqP(alGet(inStates, tgt), mrg)) {
				return xavAmirPropEdges(alTail(edges), inStates, wl, fnName)
			} else {
				return xavAmirPropEdges(alTail(edges), alPut(inStates, tgt, mrg), alCons(tgt, wl), fnName)
			}
		}
	}
}

// Recognize AIR switch jump-table dispatch:
//   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
// The table may also sit behind an XAO object prefix (`std_xjtbl_1`, xav-amir-user-ns-p), which xav-amir-block-succs
// then rejects as another unit's table.
// Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!). The table load must
// be the plain 4-operand form (a displacement would read past the table), and no instruction between it and the
// `jmp dst` may write dst: xav-gpr-write-superset fails closed on calls, call-r and unknown ops (whose GPR write mask
// is 0 in the rw tables), and a syscall or `rep movs` aborts the match outright, so the jump goes through the table
// word the load produced.
func xavAmirJtblFindMov(imap XaiInstVec, startIdx int64, curIdx int64, dstReg int64, rem int64) any {
	if ((curIdx < startIdx) || (rem < 0)) {
		return nil
	} else {
		ins := alAt(imap, curIdx)
		op := alHead(ins)
		if ((op == 44) && (nth(1, ins) == dstReg)) {
			if ((curIdx > startIdx) && (xavListLen(ins) == 4)) {
				i2 := alAt(imap, alWrap((curIdx - 1)))
				if ((alHead(i2) == 15) &&
					(nth(1, i2) == nth(2, ins)) &&
					stringp(nth(2, i2)) &&
					alTruthy(xavAmirUserNsP(nth(2, i2), "xjtbl_"))) {
					return nth(2, i2)
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if ((op == 9) || (op == 59) || (op == 53) || (op == 54) || (op == 55)) {
			return nil
		} else if (!((xavGprWriteSuperset(ins) & xavBit(dstReg)) == 0)) {
			return nil
		} else {
			return xavAmirJtblFindMov(imap, startIdx, alWrap((curIdx - 1)), dstReg, alWrap((rem - 1)))
		}
	}
}

// Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
func xavAmirCollectXjtaLoop(llist []any, l2b XaiStrIntMap, acc XaiIntList) XaiIntList {
	if (llist == nil) {
		return acc
	} else {
		lbl := alHead(llist)
		if (stringp(lbl) &&
			(alTruthy(xavStrStartsWithP(lbl, "xjta_")) || alTruthy(xavStrStartsWithP(lbl, "xjtd_")))) {
			return xavAmirCollectXjtaLoop(alTail(llist), l2b, alCons(alGet(l2b, xavLblKey(lbl)), acc))
		} else {
			return xavAmirCollectXjtaLoop(alTail(llist), l2b, acc)
		}
	}
}

// Resolve one jump table's emitted .data target label strings into deduplicated local block IDs, failing closed
// if any target is not a defined local label in `l2b`, and recording all claimed target label keys.
func xavAmirResolveJtblTgts(tgts any, tlbl string, l2b XaiStrIntMap, fnName string, bseen XaiIntSet, bids XaiIntList, claimed XaiStrSet) (any, any, any, any) {
	if (tgts == nil) {
		return true, nil, reverse(bids), claimed
	} else {
		tgt := alHead(tgts)
		k := xavLblKey(tgt)
		if (!(alHas(l2b, k))) {
			return nil, alCat(fnName, ": jump table ", tlbl, " references unknown local label ", tgt), nil, claimed
		} else {
			bid := alGet(l2b, k)
			claimed1 := alPut(claimed, k, true)
			if alHas(bseen, bid) {
				return xavAmirResolveJtblTgts(alTail(tgts), tlbl, l2b, fnName, bseen, bids, claimed1)
			} else {
				return xavAmirResolveJtblTgts(
					alTail(tgts),
					tlbl,
					l2b,
					fnName,
					alPut(bseen, bid, true),
					alCons(bid, bids),
					claimed1,
				)
			}
		}
	}
}

// Build the verified `xjtbl_* -> target-block-ids` map and the set of all claimed target labels from a function's
// 6th-element jump-table metadata, rejecting duplicate table entries or unknown targets.
func xavAmirBuildJtblMap(jtbls any, l2b XaiStrIntMap, fnName string, jmap XaiJtblMap, claimed XaiStrSet) (any, any, any, any) {
	if (jtbls == nil) {
		return true, nil, jmap, claimed
	} else {
		jt := alHead(jtbls)
		tlbl := alHead(jt)
		if alHas(jmap, tlbl) {
			return nil, alCat(fnName, ": duplicate jump-table metadata for ", tlbl), jmap, claimed
		} else {
			ok, err, bids, claimed1 := xavAmirResolveJtblTgts(alTail(jt), tlbl, l2b, fnName, map[any]any{}, nil, claimed)
			if (ok == nil) {
				return nil, err, jmap, claimed1
			} else {
				return xavAmirBuildJtblMap(alTail(jtbls), l2b, fnName, alPut(jmap, tlbl, bids), claimed1)
			}
		}
	}
}

// Fail closed if any `xjta_*` or `xjtd_*` label defined in the function is omitted from jump-table metadata.
func xavAmirCheckUnclaimedJtblLbls(llist []any, claimed XaiStrSet, fnName string) any {
	if (llist == nil) {
		return nil
	} else {
		lbl := alHead(llist)
		if (stringp(lbl) &&
			(alTruthy(xavStrStartsWithP(lbl, "xjta_")) || alTruthy(xavStrStartsWithP(lbl, "xjtd_"))) &&
			(!(alHas(claimed, xavLblKey(lbl))))) {
			return alCat(fnName, ": jump-table target label ", lbl, " is unaccounted for in jump-table metadata")
		} else {
			return xavAmirCheckUnclaimedJtblLbls(alTail(llist), claimed, fnName)
		}
	}
}

// Fail closed if any table in jump-table metadata was never reached by a verified `op 60` dispatch in the CFG.
func xavAmirCheckUnreachedJtbls(keys XaiStrList, seenJtbls XaiStrSet, fnName string) any {
	if (keys == nil) {
		return nil
	} else if (!(alHas(seenJtbls, alHead(keys)))) {
		return alCat(fnName, ": jump table ", alHead(keys), " in metadata is never reached by any verified dispatch")
	} else {
		return xavAmirCheckUnreachedJtbls(alTail(keys), seenJtbls, fnName)
	}
}

// Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) from
// verified per-table `.data` metadata when present (failing closed on missing tables) or conservatively to all
// `xjta_*`/`xjtd_*` arms when metadata is absent (5-element dumps). Returns (values succs is-jtbl err disp-tlbl).
func xavAmirBlockSuccs(b int64, nb int64, bmap XaiIntListMap, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string, hasJtblMeta bool, jtblMap XaiJtblMap) (any, any, any, any) {
	br := alGet(bmap, b)
	s := nth(0, br)
	e := nth(1, br)
	lastIdx := alWrap((e - 1))
	ins := alAt(imap, lastIdx)
	op := alHead(ins)
	if (op == 60) {
		tlbl := xavAmirJtblFindMov(imap, s, alWrap((lastIdx - 1)), nth(1, ins), 3)
		if ((!(tlbl == nil)) && (!(alTruthy(xavStrStartsWithP(tlbl, "xjtbl_"))))) {
			return nil, nil, alCat(fnName, "@", alStr(lastIdx), ": jump-table dispatch through another unit's table ", tlbl), nil
		} else if (!(tlbl == nil)) {
			if alTruthy(hasJtblMeta) {
				if (!(alHas(jtblMap, tlbl))) {
					return nil, nil, alCat(fnName, "@", alStr(lastIdx), ": jump-table dispatch ", tlbl, " missing from jump-table metadata"), nil
				} else {
					js := alGet(jtblMap, tlbl)
					if (js == nil) {
						return nil, nil, alCat(fnName, "@", alStr(lastIdx), ": empty jump-table target list for ", tlbl), nil
					} else {
						return js, true, nil, tlbl
					}
				}
			} else {
				return nil, nil, alCat(fnName, "@", alStr(lastIdx), ": jump-table dispatch ", tlbl, " missing jump-table metadata"), nil
			}
		} else {
			return nil, nil, nil, nil
		}
	} else {
		succs, isJtbl, fallErr := xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName)
		return succs, isJtbl, fallErr, nil
	}
}

// Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance, `nfx`, value kinds and the re-tested frame
// slot `fx-slot` along the fixnum-guard edge (`fx-blk`) and zero-equality edge (`z-blk`), and setting `r9-catch-ptr` (2048)
// / `mv-marker-ok` (4096) along `fall-blk`.
func xavAmirMakeEdgesFx(succs XaiIntList, st []any, fallBlk int64, fxBlk int64, fxMask int64, fxSlot any, zBlk int64, zMask int64, catchFallP bool, mvFallP bool, acc XaiEdgeList) XaiEdgeList {
	if (succs == nil) {
		return acc
	} else {
		sb := alHead(succs)
		doFx1 := ((!(fxMask == 0)) && (sb == fxBlk))
		doZ := ((!alTruthy(doFx1)) && (!(zMask == 0)) && (sb == zBlk))
		doFx := alOr(doFx1, func() any { return doZ })
		em := func() any {
			if alTruthy(doFx1) {
				return fxMask
			} else if alTruthy(doZ) {
				return zMask
			} else {
				return 0
			}
		}()
		doCp := alAnd(catchFallP, func() any { return (sb == fallBlk) })
		doMv := alAnd(mvFallP, func() any { return (sb == fallBlk) })
		est := func() any {
			if (alTruthy(doFx) || alTruthy(doCp) || alTruthy(doMv)) {
				fl0 := nth(2, st)
				fl1 := func() any { if alTruthy(doCp) { return xavFlagSet(fl0, 2048) }; return fl0 }()
				nfl := func() any { if alTruthy(doMv) { return xavFlagSet(fl1, 4096) }; return fl1 }()
				aux := nth(8, st)
				fvm := func() any { if alTruthy(doFx) { return xavFxVkMask(em, st) }; return 0 }()
				nfxm := ((fvm ^ 65535) & 65535)
				naux := func() any {
					if alTruthy(doFx) {
						return xavAmirPackAux(
							(aux & 65535),
							((alShr(aux, 16) & 65535) | fvm),
							((alShr(aux, 32) & 65535) & nfxm),
						)
					} else {
						return aux
					}
				}()
				nnfx := func() any { if alTruthy(doFx) { return (nth(9, st) & nfxm) }; return nth(9, st) }()
				nvk := func() any { if alTruthy(doFx) { return xavVkFxMaskLoop(nth(5, st), fvm, 0) }; return nth(5, st) }()
				rtag := func() any { if (alTruthy(doFx1) && (!(fvm == 0)) && (!(fxSlot == nil))) { return alGet(nth(6, st), fxSlot) }; return true }()
				nrs := func() any {
					if (alTruthy(doFx1) &&
						(!(fvm == 0)) &&
						(!(fxSlot == nil)) &&
						alTruthy(xavFlagP(fl0, 1)) &&
						((rtag == nil) || alEq(rtag, alSym("nfx")) || alEq(rtag, alSym("fx")))) {
						return alPut(nth(6, st), fxSlot, alSym("fx"))
					} else {
						return nth(6, st)
					}
				}()
				return xavAmirMkSt(
					nth(0, st),
					nth(1, st),
					nfl,
					nth(3, st),
					nth(4, st),
					nvk,
					nrs,
					nth(7, st),
					naux,
					nnfx,
					nth(10, st),
				)
			} else {
				return st
			}
		}()
		return xavAmirMakeEdgesFx(
			alTail(succs),
			st,
			fallBlk,
			fxBlk,
			fxMask,
			fxSlot,
			zBlk,
			zMask,
			catchFallP,
			mvFallP,
			alCons(alCons(sb, est), acc),
		)
	}
}

// Target block of the zero edge of a catch-chain emptiness test ending block `[s, e)` (`cmp r, 0` or `test r, r`,
// then `je`/`jne` between two local blocks) when `r` holds exactly gs:[208] ('ctop) in `st`, else -1. Never accepts
// non-zero fixnum constants like `cmp r, 64` that `xav-zero-guard-edge` generalizes for fixnum-constant guards.
func xavAmirCemptyBlk(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64, st []any) int64 {
	i0 := alWrap((e - 1))
	if (i0 < alWrap((s + 1))) {
		return -1
	} else {
		ins0 := alAt(imap, i0)
		ins1 := alAt(imap, alWrap((i0 - 1)))
		op0 := alHead(ins0)
		op1 := alHead(ins1)
		r := func() any {
			if ((op1 == 28) && numberp(nth(1, ins1)) && alEqual(nth(1, ins1), nth(2, ins1))) {
				return nth(1, ins1)
			} else if ((op1 == 10) && numberp(nth(1, ins1)) && alEqual(nth(2, ins1), 0)) {
				return nth(1, ins1)
			} else {
				return -1
			}
		}()
		if ((r < 0) ||
			(r >= 16) ||
			(!((op0 == 5) || (op0 == 6))) ||
			(!(alEq(xavFpmTcKind(nth(10, st), r), alSym("ctop"))))) {
			return -1
		} else {
			cc := nth(1, ins0)
			tgt := nth(2, ins0)
			tk := xavLblKey(tgt)
			if alEqual(cc, "ne") {
				if (alTruthy(xavTrapLabelP(tgt)) || (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk)))) {
					return fallBlk
				} else {
					return -1
				}
			} else if (alEqual(cc, "e") && alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk))) {
				return alGet(l2b, tk)
			} else {
				return -1
			}
		}
	}
}

// Target block of the non-zero edge of the catch-chain emptiness test that xav-amir-cempty-blk recognizes (the fall
// edge of `je`, the local target of `jne`), where gs:[208] is a record and `ctop + 32` the free slot, else -1.
func xavAmirCnonemptyBlk(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64, st []any) int64 {
	if (xavAmirCemptyBlk(imap, s, e, l2b, fallBlk, st) < 0) {
		return -1
	} else {
		i0 := alAt(imap, alWrap((e - 1)))
		tk := xavLblKey(nth(2, i0))
		if alEqual(nth(1, i0), "e") {
			return fallBlk
		} else if alHas(l2b, tk) {
			return alGet(l2b, tk)
		} else {
			return -1
		}
	}
}

// Target block of the in-bounds edge of the h.catch.enter depth check ending block `[s, e)` (`cmp slot, lim` with
// `slot` exactly the free 'cslot and `lim` exactly `tcb + 63392`, the end of the primary catch-record stack, in `st`,
// then `jae`, whose fall edge is in bounds, or `jb`, whose taken edge is, between two distinct blocks), else -1.
// Records are 32-byte aligned from gs:[0] + 8704, so `slot < tcb + 63392` keeps all 32 bytes of the free record
// inside the stack.
func xavAmirCboundBlk(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64, st []any) int64 {
	if (alWrap((e - s)) < 2) {
		return -1
	} else {
		i1 := alAt(imap, alWrap((e - 2)))
		i0 := alAt(imap, alWrap((e - 1)))
		fpm := nth(10, st)
		if (!(alEqual(alHead(i1), 22) &&
			(alEqual(alHead(i0), 5) || alEqual(alHead(i0), 6)) &&
			alEq(xavFpmTcKind(fpm, nth(1, i1)), alSym("cslot")) &&
			alEqual(xavFpmTcProv(fpm, nth(2, i1)), alCons(alSym("tcb"), 63392)))) {
			return -1
		} else {
			cc := nth(1, i0)
			tk := xavLblKey(nth(2, i0))
			tb := func() any { if alHas(l2b, tk) { return alGet(l2b, tk) }; return -1 }()
			if (tb == fallBlk) {
				return -1
			} else if alEqual(cc, "ae") {
				return fallBlk
			} else if (alEqual(cc, "b") && (tb >= 0)) {
				return tb
			} else {
				return -1
			}
		}
	}
}

// `fpm` with each catch-chain fact `(key . value)` of `facts` set (see xav-fpm-drop-catch-facts).
func xavFpmPutFacts(fpm XaiFpMap, facts []any) XaiFpMap {
	if (facts == nil) {
		return fpm
	} else {
		return xavFpmPutFacts(alPut(fpm, alHead(alHead(facts)), alTail(alHead(facts))), alTail(facts))
	}
}

// Mark the edges of `edges` that enter block `cb` with the catch-chain facts `facts`: on the zero edge of a gs:[208]
// test (xav-amir-cempty-blk) the proven-empty chain (key 32 'cempty), whose free slot gs:[0] + 8704 is inside the
// catch-record stack (key 34 'cbound), on its non-zero edge (xav-amir-cnonempty-blk) the non-empty chain (key 32
// 'cnonempty), and on the in-bounds edge of the depth check (xav-amir-cbound-blk) 'cbound alone; the edge order is
// kept.
func xavAmirMarkFacts(edges XaiEdgeList, cb int64, facts []any, acc XaiEdgeList) XaiEdgeList {
	if (edges == nil) {
		return reverse(acc)
	} else {
		ed := alHead(edges)
		st := alTail(ed)
		ned := func() any {
			if (alHead(ed) == cb) {
				return alCons(alHead(ed), xavAmirMkSt(
					nth(0, st),
					nth(1, st),
					nth(2, st),
					nth(3, st),
					nth(4, st),
					nth(5, st),
					nth(6, st),
					nth(7, st),
					nth(8, st),
					nth(9, st),
					xavFpmPutFacts(nth(10, st), facts),
				))
			} else {
				return ed
			}
		}()
		return xavAmirMarkFacts(alTail(edges), cb, facts, alCons(ned, acc))
	}
}

// Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, jump-table bounds, catch-ret unwinds, and catch edges.
func xavAmirWlLoop(wl XaiIntList, nb int64, bmap XaiIntListMap, imap XaiInstVec, llist []any, l2b XaiStrIntMap, inStates XaiStateMap, fnName string, metaNgc any, rtTbls []any, codeLbls XaiStrSet, hasJtblMeta bool, jtblMap XaiJtblMap, jspanMap XaiStrIntMap, seenJtbls XaiStrSet, steps int64, eqM map[any]any) any {
	if (wl == nil) {
		if alTruthy(hasJtblMeta) {
			uerr := xavAmirCheckUnreachedJtbls(mapKeys(jtblMap), seenJtbls, fnName)
			if (uerr == nil) {
				return alValues(true, "OK")
			} else {
				return alValues(nil, uerr)
			}
		} else {
			return alValues(true, "OK")
		}
	} else if (steps <= 0) {
		return alValues(nil, alCat(fnName, ": AIR MIR CFG verifier exceeded iteration bound"))
	} else {
		b := alHead(wl)
		rem := alTail(wl)
		br := alGet(bmap, b)
		s := nth(0, br)
		e := nth(1, br)
		succs, isJtbl, fallErr, dispTlbl := xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap)
		if (!(fallErr == nil)) {
			return alValues(nil, fallErr)
		} else {
			seen2 := func() any { if (dispTlbl == nil) { return seenJtbls }; return alPut(seenJtbls, dispTlbl, true) }()
			nb1 := alWrap((b + 1))
			jinfo := func() any {
				if alTruthy(isJtbl) {
					if ((dispTlbl == nil) || (!(alHas(jspanMap, dispTlbl)))) {
						return alSym("jtbl-err")
					} else {
						jlidx, jtl := xavAmirJtblLoadSite(imap, s, alWrap((e - 2)), nth(1, alAt(imap, alWrap((e - 1)))), 3)
						if ((jlidx >= 0) && alEqual(jtl, dispTlbl)) {
							return []any{jlidx, jtl, alGet(jspanMap, dispTlbl)}
						} else {
							return alSym("jtbl-err")
						}
					}
				} else {
					return nil
				}
			}()
			nextTailK := func() any {
				if ((nb1 < nb) && alEqual(succs, []any{nb1})) {
					nbr := alGet(bmap, nb1)
					ns := xavAmirSkipLbls(imap, nth(0, nbr), nth(1, nbr))
					if alTruthy(xavAmirCatchRetTailP(imap, ns, nth(1, nbr))) {
						return nth(2, alAt(imap, ns))
					} else {
						return 0
					}
				} else {
					return 0
				}
			}()
			if alEq(jinfo, alSym("jtbl-err")) {
				return alValues(nil, alCat(fnName, ": jump-table dispatch ", alStr(dispTlbl), " failed bounds-site match"))
			} else {
				okB, outSt, cedges, errB := xavAmirExecBlk(
	s,
	e,
	imap,
	alGet(inStates, b),
	fnName,
	metaNgc,
	isJtbl,
	jinfo,
	nextTailK,
	l2b,
	rtTbls,
	codeLbls,
	nil,
	nil,
	0,
	0,
	0,
	nil,
)
				if (okB == nil) {
					return alValues(nil, errB)
				} else {
					fxBlk, fxMask, zBlk, zMask := func() any {
	pre := alGet(eqM, b)
	gb, gm := xavFxGuardEdge(
	imap,
	s,
	e,
	l2b,
	alWrap((b + 1)),
	func() any { if pairp(pre) { return alHead(pre) }; return nil }(),
)
	if (gb >= 0) {
		return alValues(gb, gm, -1, 0)
	} else {
		ib, im := xavImplGuardEdge(
	imap,
	s,
	e,
	l2b,
	alWrap((b + 1)),
	func() any { if pairp(pre) { return alTail(pre) }; return nil }(),
)
		zb, zm := xavZeroGuardEdge(
	imap,
	s,
	e,
	l2b,
	alWrap((b + 1)),
	func() any { if pairp(pre) { return alHead(pre) }; return nil }(),
)
		if (ib >= 0) {
			return alValues(ib, im, zb, zm)
		} else {
			return alValues(zb, zm, -1, 0)
		}
	}
}()
					ubBlk, ubReg, ubLim := xavUbndBranchEdge(imap, s, e, l2b, alWrap((b + 1)))
					catchFallP := xavAmirFallthroughCatchPtrP(imap, s, e)
					mvFallP := xavAmirFallthroughMvMarkerP(imap, s, e, l2b, alWrap((b + 1)))
					fxSlot := func() any { if (fxBlk < 0) { return nil }; return xavFxGuardSlot(imap, s, e) }()
					ceBlk := xavAmirCemptyBlk(imap, s, e, l2b, alWrap((b + 1)), outSt)
					cnBlk := xavAmirCnonemptyBlk(imap, s, e, l2b, alWrap((b + 1)), outSt)
					cbBlk := xavAmirCboundBlk(imap, s, e, l2b, alWrap((b + 1)), outSt)
					fxEdges := xavAmirMakeEdgesFx(
						succs,
						outSt,
						alWrap((b + 1)),
						fxBlk,
						fxMask,
						fxSlot,
						zBlk,
						zMask,
						catchFallP,
						mvFallP,
						nil,
					)
					ubEdges := func() any { if (ubBlk < 0) { return fxEdges }; return xavUbndMarkEdges(fxEdges, ubBlk, ubReg, ubLim, nil) }()
					ceEdges0 := func() any {
						if (ceBlk < 0) {
							return ubEdges
						} else {
							return xavAmirMarkFacts(
								ubEdges,
								ceBlk,
								[]any{alCons(32, alSym("cempty")), alCons(34, alSym("cbound"))},
								nil,
							)
						}
					}()
					ceEdges := func() any { if (cnBlk < 0) { return ceEdges0 }; return xavAmirMarkFacts(ceEdges0, cnBlk, []any{alCons(32, alSym("cnonempty"))}, nil) }()
					allEdges := xavAppendFast(
						func() any { if (cbBlk < 0) { return ceEdges }; return xavAmirMarkFacts(ceEdges, cbBlk, []any{alCons(34, alSym("cbound"))}, nil) }(),
						cedges,
					)
					okP, is2, wl2, errP := xavAmirPropEdges(allEdges, inStates, rem, fnName)
					if (okP == nil) {
						return alValues(nil, errP)
					} else {
						return xavAmirWlLoop(
							wl2,
							nb,
							bmap,
							imap,
							llist,
							l2b,
							is2,
							fnName,
							metaNgc,
							rtTbls,
							codeLbls,
							hasJtblMeta,
							jtblMap,
							jspanMap,
							seen2,
							alWrap((steps - 1)),
							eqM,
						)
					}
				}
			}
		}
	}
}

// Check entry stack guard covering `min-frame` bytes: fast 3-instruction `gs:[504]` guard for frames <= 4096 B,
// or the 7-instruction frame-sized guard (or 4-instruction huge-frame trap) with verified size and skip target.
func xavAmirHasGuardP(insts []any, minFrame any) bool {
	if (insts == nil) {
		return nil
	} else if (pairp(alTail(insts)) &&
		pairp(alTail(alTail(insts))) &&
		alEqual(alHead(insts), []any{70, 11, 504}) &&
		(((minFrame <= 4096) &&
				alEqual(nth(1, insts), []any{22, 4, 11}) &&
				alEqual(nth(2, insts), []any{5, "be", "rt_sb_stack_err"})) ||
			(alEqual(nth(1, insts), []any{28, 11, 11}) &&
				pairp(nth(2, insts)) &&
				alEqual(alHead(nth(2, insts)), 5) &&
				alEqual(nth(1, nth(2, insts)), "e") &&
				pairp(alTail(alTail(alTail(insts)))) &&
				alTruthy(func() any {
					lok := nth(2, nth(2, insts))
					r3 := alTail(alTail(alTail(insts)))
					return alOr(
						(alEqual(alHead(r3), []any{7, "rt_sb_stack_err"}) &&
							pairp(alTail(r3)) &&
							alEqual(nth(1, r3), []any{0, lok})),
						func() any {
							return alAnd(
								pairp(alTail(r3)),
								func() any {
									return alAnd(
										pairp(alTail(alTail(r3))),
										func() any {
											return alAnd(
												pairp(alTail(alTail(alTail(r3)))),
												func() any {
													return alAnd(
														pairp(alTail(alTail(alTail(alTail(r3))))),
														func() any {
															return alAnd(
																pairp(alHead(r3)),
																func() any {
																	return alAnd(
																		alEqual(alHead(alHead(r3)), 11),
																		func() any {
																			return alAnd(
																				alEqual(nth(1, alHead(r3)), 11),
																				func() any {
																					return alAnd(
																						func() any {
																							imm := nth(2, alHead(r3))
																							return (numberp(imm) && (!f64p(imm)) && (imm > 4096) && (imm >= minFrame))
																						}(),
																						func() any {
																							return (alEqual(nth(1, r3), []any{5, "b", "rt_sb_stack_err"}) &&
																								alEqual(nth(2, r3), []any{22, 4, 11}) &&
																								alEqual(nth(3, r3), []any{5, "be", "rt_sb_stack_err"}) &&
																								alEqual(nth(4, r3), []any{0, lok}))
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
				}())))) {
		return true
	} else {
		return xavAmirHasGuardP(alTail(insts), minFrame)
	}
}

// Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts [jtbls])
func xavAmirVerifyFn(fent any, fnEntries XaiStrSet, rtTbls []any, codeLbls XaiStrSet) (any, any, any) {
	flen := func() any { if pairp(fent) { return xavListLen(fent) }; return -1 }()
	if (!((flen == 5) || (flen == 6))) {
		return nil, "malformed AIR MIR function entry", 0
	} else {
		fnName := alStr(nth(0, fent))
		metaNgc := nth(1, fent)
		totBytes := nth(2, fent)
		noguardP := nth(3, fent)
		insts := nth(4, fent)
		hasJtblMeta := (flen == 6)
		reqFrame := func() any { if (numberp(totBytes) && (!f64p(totBytes)) && (totBytes > 0)) { return (totBytes + 16) }; return 0 }()
		if ((insts == nil) ||
			(xavListLen(insts) < 1) ||
			(!pairp(alHead(insts))) ||
			(!(alEqual(alHead(alHead(insts)), 0))) ||
			(!pairp(alTail(alHead(insts)))) ||
			(!(alEqual(xavLblKey(nth(1, alHead(insts))), xavLblKey(fnName))))) {
			return nil, alCat(fnName, ": AIR MIR function must start with (0 fn-lbl)"), 0
		} else if ((noguardP == nil) && (!(alTruthy(xavAmirHasGuardP(insts, reqFrame))))) {
			return nil, alCat(fnName, ": missing entry stack guard (gs:[504])"), 0
		} else {
			localLbls := xavCollectLabelsLoop(insts, map[any]any{})
			strictP := xavRtStrictUnprivP(rtTbls)
			berr := xavAmirCheckBoundsLoop(insts, 0, fnName, localLbls, fnEntries, codeLbls, strictP)
			if (!(berr == nil)) {
				return nil, berr, 0
			} else {
				idxRes := xavIndexFn(insts)
				n := nth(0, idxRes)
				imap := nth(1, idxRes)
				l2i := nth(2, idxRes)
				llist := nth(3, idxRes)
				bstarts := nth(4, idxRes)
				blkRes := xavBuildBlocksLoop(0, n, bstarts, 0, 0, map[any]any{}, map[any]any{})
				nb := nth(0, blkRes)
				bmap := nth(1, blkRes)
				i2b := nth(2, blkRes)
				l2b := xavMapLblsToBlks(mapKeys(l2i), l2i, i2b, map[any]any{})
				in0 := alPut(map[any]any{}, 0, xavAmirEntrySt())
				if alTruthy(hasJtblMeta) {
					jok, jerr, jtblMap, claimed := xavAmirBuildJtblMap(nth(5, fent), l2b, fnName, map[any]any{}, map[any]any{})
					if (jok == nil) {
						return nil, jerr, n
					} else {
						cerr := xavAmirCheckUnclaimedJtblLbls(llist, claimed, fnName)
						jspanMap := xavAmirBuildJspanMap(nth(5, fent), map[any]any{})
						if (!(cerr == nil)) {
							return nil, cerr, n
						} else {
							ok, msg := xavAmirWlLoop(
	[]any{0},
	nb,
	bmap,
	imap,
	llist,
	l2b,
	in0,
	fnName,
	metaNgc,
	rtTbls,
	codeLbls,
	true,
	jtblMap,
	jspanMap,
	map[any]any{},
	40000,
	xavAmirCopyEq(n, nb, bmap, imap, llist, l2b, fnName, true, jtblMap),
)
							if alTruthy(ok) {
								return true, "OK", n
							} else {
								return nil, msg, n
							}
						}
					}
				} else {
					ok, msg := xavAmirWlLoop(
	[]any{0},
	nb,
	bmap,
	imap,
	llist,
	l2b,
	in0,
	fnName,
	metaNgc,
	rtTbls,
	codeLbls,
	nil,
	map[any]any{},
	map[any]any{},
	map[any]any{},
	40000,
	xavAmirCopyEq(n, nb, bmap, imap, llist, l2b, fnName, nil, map[any]any{}),
)
					if alTruthy(ok) {
						return true, "OK", n
					} else {
						return nil, msg, n
					}
				}
			}
		}
	}
}

// Record the jump-table metadata names of `jtbls` (function `fname`) in `owners`: (values owners err), err the first
// table name already defined by any function.
func xavAmirDupJtblNames(jtbls any, fname string, owners XaiStrStrMap) any {
	if (!pairp(jtbls)) {
		return alValues(owners, nil)
	} else if (!(pairp(alHead(jtbls)) && stringp(alHead(alHead(jtbls))))) {
		return xavAmirDupJtblNames(alTail(jtbls), fname, owners)
	} else {
		k := alHead(alHead(jtbls))
		if alHas(owners, k) {
			return alValues(owners, alCat(fname, ": jump table ", k, " already defined by ", alGet(owners, k)))
		} else {
			return xavAmirDupJtblNames(alTail(jtbls), fname, alPut(owners, k, alCat("table of ", fname)))
		}
	}
}

// Record every label `(0 lbl)` of instruction stream `insts` (function `fname`) in `owners`: (values owners err), err
// the first label whose key some function already defines (in its stream or as a metadata jump table).
func xavAmirDupLblInsts(insts any, fname string, owners XaiStrStrMap) (any, any) {
	if (!pairp(insts)) {
		return owners, nil
	} else {
		ins := alHead(insts)
		if (pairp(ins) &&
			alEqual(alHead(ins), 0) &&
			pairp(alTail(ins)) &&
			(stringp(nth(1, ins)) || numberp(nth(1, ins)))) {
			k := xavLblKey(nth(1, ins))
			if alHas(owners, k) {
				return owners, alCat(fname, ": duplicate label definition ", alStr(nth(1, ins)), " (already defined by ", alGet(owners, k), ")")
			} else {
				return xavAmirDupLblInsts(alTail(insts), fname, alPut(owners, k, fname))
			}
		} else {
			return xavAmirDupLblInsts(alTail(insts), fname, owners)
		}
	}
}

// Fold xav-amir-dup-jtbl-names over every function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`.
func xavAmirDupJtblFns(fents []any, owners XaiStrStrMap) (any, any) {
	if (!pairp(fents)) {
		return owners, nil
	} else {
		fe := alHead(fents)
		if (pairp(fe) && (xavListLen(fe) == 6)) {
			o1, err := xavAmirDupJtblNames(nth(5, fe), alStr(nth(0, fe)), owners)
			if (err == nil) {
				return xavAmirDupJtblFns(alTail(fents), o1)
			} else {
				return o1, err
			}
		} else {
			return xavAmirDupJtblFns(alTail(fents), owners)
		}
	}
}

// Fold xav-amir-dup-lbl-insts over every function entry.
func xavAmirDupLblFns(fents []any, owners XaiStrStrMap) (any, any) {
	if (!pairp(fents)) {
		return owners, nil
	} else {
		fe := alHead(fents)
		if (pairp(fe) && ((xavListLen(fe) == 5) || (xavListLen(fe) == 6))) {
			o1, err := xavAmirDupLblInsts(nth(4, fe), alStr(nth(0, fe)), owners)
			if (err == nil) {
				return xavAmirDupLblFns(alTail(fents), o1)
			} else {
				return o1, err
			}
		} else {
			return xavAmirDupLblFns(alTail(fents), owners)
		}
	}
}

// Every label of a dump must name exactly one place: the direct ELF assembler keeps one label table for the whole
// program and lets a later definition silently overwrite an earlier one (xa-lbl-put), so a label defined twice (in one
// function, in two, as another function's entry, or as a code label named like a metadata jump table) would send
// direct calls, jumps and table words to code this verifier only checked elsewhere or never. nil, or the diagnostic
// for the first such label.
func xavAmirDupLblErr(fents []any) *string {
	o1, err1 := xavAmirDupJtblFns(fents, map[any]any{})
	if (!(err1 == nil)) {
		return err1
	} else {
		_o2, err2 := xavAmirDupLblFns(fents, o1)
		return err2
	}
}

// Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
func xavAmirCollectEntries(fents []any, m XaiStrSet) XaiStrSet {
	if (fents == nil) {
		return m
	} else {
		fe := alHead(fents)
		nm := func() any { if pairp(fe) { return alStr(nth(0, fe)) }; return nil }()
		return xavAmirCollectEntries(
			alTail(fents),
			func() any { if (nm == nil) { return m }; return alPut(m, xavLblKey(nm), true) }(),
		)
	}
}

// Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
func xavAmirVerifyFnsLoop(fents []any, fnEntries XaiStrSet, rtTbls []any, codeLbls XaiStrSet, nf int64, ni int64) (any, any, any, any) {
	if (fents == nil) {
		return true, "OK", nf, ni
	} else {
		ok, msg, cnt := xavAmirVerifyFn(alHead(fents), fnEntries, rtTbls, codeLbls)
		if (ok == nil) {
			return nil, msg, nf, ni
		} else {
			return xavAmirVerifyFnsLoop(
				alTail(fents),
				fnEntries,
				rtTbls,
				codeLbls,
				alWrap((nf + 1)),
				alWrap((ni + cnt)),
			)
		}
	}
}

// Analysis 0 (shape): every IR instruction must be a proper list headed by a fixnum opcode in 0..MAX-OP (179 for
// AIR MIR). Checked before the label/CFG pre-passes read any operand, so a malformed dump (empty instruction,
// non-numeric or BigInt opcode, vector, dotted stream) is rejected with a diagnostic instead of crashing.
func xavIrShapeErr(insts any, idx int64, what string, maxOp int64) any {
	if (insts == nil) {
		return nil
	} else if (!pairp(insts)) {
		return alCat(what, ": instruction stream is not a proper list")
	} else if alTruthy(func() any {
		ins := alHead(insts)
		return (!(pairp(ins) &&
			(xavListLen(ins) > 0) &&
			numberp(alHead(ins)) &&
			(alHead(ins) >= 0) &&
			(alHead(ins) <= maxOp)))
	}()) {
		return alCat(what, "@", alStr(idx), ": malformed IR instruction (expected a proper list headed by an opcode 0..", alStr(maxOp), "): ", alStr(alHead(insts)))
	} else {
		return xavIrShapeErr(alTail(insts), alWrap((idx + 1)), what, maxOp)
	}
}

// True when `xs` is a proper list of label strings.
func xavAmirJtblStrsOkP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (!stringp(alHead(xs))) {
		return nil
	} else {
		return xavAmirJtblStrsOkP(alTail(xs))
	}
}

// Structural check of the optional 6th element `(jtbls)` on an AIR MIR function entry: nil or a proper list of
// `(jtbl-lbl tgt1 ...)` entries where `jtbl-lbl` starts with `xjtbl_` and every target is a string.
func xavAmirJtblsShapeErr(jtbls any, fnName string) any {
	if (jtbls == nil) {
		return nil
	} else if (!pairp(jtbls)) {
		return alCat(fnName, ": malformed AIR MIR jump-table metadata (expected proper list)")
	} else {
		jt := alHead(jtbls)
		if (pairp(jt) &&
			(xavListLen(jt) >= 2) &&
			stringp(alHead(jt)) &&
			alTruthy(xavStrStartsWithP(alHead(jt), "xjtbl_")) &&
			alTruthy(xavAmirJtblStrsOkP(alTail(jt)))) {
			return xavAmirJtblsShapeErr(alTail(jtbls), fnName)
		} else {
			return alCat(fnName, ": malformed AIR MIR jump-table entry: ", alStr(jt))
		}
	}
}

// AIR MIR analogue of xav-ir-shape-err over every 5- or 6-element function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`:
// nil, or a diagnostic for a meta-ngc outside 0..2147483647, malformed jump-table metadata, or the first malformed
// instruction (opcodes in 0..183), so a BigInt/string field can never reach the fixnum-only pre-passes or step pass.
func xavAmirShapeErr(fents any) any {
	if (!pairp(fents)) {
		return nil
	} else {
		fe := alHead(fents)
		flen := func() any { if pairp(fe) { return xavListLen(fe) }; return -1 }()
		okEnt := ((flen == 5) || (flen == 6))
		ngc := func() any { if alTruthy(okEnt) { return nth(1, fe) }; return 0 }()
		e := func() any {
			if (!alTruthy(okEnt)) {
				return nil
			} else if (!(numberp(ngc) && (ngc >= 0) && (ngc <= 2147483647))) {
				return alCat(alStr(nth(0, fe)), ": malformed AIR MIR function entry (meta-ngc must be an integer 0..2147483647): ", alStr(ngc))
			} else {
				ie := xavIrShapeErr(nth(4, fe), 0, alStr(nth(0, fe)), 183)
				if (!(ie == nil)) {
					return ie
				} else if (flen == 6) {
					return xavAmirJtblsShapeErr(nth(5, fe), alStr(nth(0, fe)))
				} else {
					return nil
				}
			}
		}()
		if (e == nil) {
			return xavAmirShapeErr(alTail(fents))
		} else {
			return e
		}
	}
}

// Structural pre-check of an (xa-air-mir-dump mode air-h air-l mir-fns) form before any pass reads it: nil, or the
// diagnostic for a wrong element count or a malformed MIR function entry / instruction stream (xav-amir-shape-err).
func xavAmirDumpShapeErr(form any) any {
	if (!(xavListLen(form) == 5)) {
		return "malformed xa-air-mir-dump (expected 5 elements)"
	} else if ((nth(2, form) == nil) && (nth(3, form) == nil) && (nth(4, form) == nil)) {
		return "empty xa-air-mir-dump (no AIR or MIR input)"
	} else {
		e := xavAmirShapeErr(nth(4, form))
		if (e == nil) {
			return nil
		} else {
			return alCat("[", alStr(nth(1, form)), " MIR] ", e)
		}
	}
}

// Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables.
func xavVerifyAirFormRt(form any, rtTbls []any) any {
	if (!pairp(form)) {
		return alValues(nil, "AIR dump root must be a list", 0, 0, 0)
	} else if alEqual(xavAirId(alHead(form)), "air-module") {
		ok, msg, nf := xavAirVerifyMod(form)
		return alValues(ok, msg, nf, 0, 0)
	} else if alEqual(xavAirId(alHead(form)), "xa-air-mir-dump") {
		serr := xavAmirDumpShapeErr(form)
		if (!(serr == nil)) {
			return alValues(nil, serr, 0, 0, 0)
		} else {
			mode := nth(1, form)
			hmod := nth(2, form)
			lmod := nth(3, form)
			mirFns := nth(4, form)
			okH, msgH, nfH := func() any { if (hmod == nil) { return alValues(true, "OK", 0) }; return xavAirVerifyModOpts(hmod, (mirFns == nil)) }()
			if (okH == nil) {
				return alValues(nil, alCat("[", alStr(mode), " AIR-H] ", msgH), 0, 0, 0)
			} else {
				okL, msgL, nfL := func() any { if (lmod == nil) { return alValues(true, "OK", 0) }; return xavAirVerifyModOpts(lmod, (mirFns == nil)) }()
				if (okL == nil) {
					return alValues(nil, alCat("[", alStr(mode), " AIR-L] ", msgL), nfH, 0, 0)
				} else if ((!(mirFns == nil)) && (xavListLen(mirFns) < 0)) {
					return alValues(nil, alCat("[", alStr(mode), " MIR] malformed mir-fns list (dotted tail)"), alWrap((nfH + nfL)), 0, 0)
				} else {
					fnEntries := xavAmirCollectEntries(mirFns, map[any]any{})
					codeLbls := xavAmirCollectCodeLbls(mirFns, map[any]any{})
					dupErr := xavAmirDupLblErr(mirFns)
					mirNhr := func() any { if ((mirFns == nil) || (!(dupErr == nil))) { return map[any]any{} }; return xavAmirComputeNhrSet(mirFns, nth(0, rtTbls)) }()
					rtTblsNhr := []any{
						nth(0, rtTbls),
						nth(1, rtTbls),
						nth(2, rtTbls),
						nth(3, rtTbls),
						nth(4, rtTbls),
						mirNhr,
						xavRtStrictUnprivP(rtTbls),
					}
					okM, msgM, mFns, mInsts := func() any {
	if (mirFns == nil) {
		return alValues(true, "OK", 0, 0)
	} else if (!(dupErr == nil)) {
		return alValues(nil, dupErr, 0, 0)
	} else {
		return xavAmirVerifyFnsLoop(mirFns, fnEntries, rtTblsNhr, codeLbls, 0, 0)
	}
}()
					if (okM == nil) {
						return alValues(nil, alCat("[", alStr(mode), " MIR] ", msgM), alWrap((nfH + nfL)), mFns, mInsts)
					} else {
						return alValues(true, "OK", alWrap((nfH + nfL)), mFns, mInsts)
					}
				}
			}
		}
	} else {
		return alValues(nil, alCat("unknown AIR dump head: ", alStr(alHead(form))), 0, 0, 0)
	}
}

// Verify the parsed forms of one dump file: exactly one dump form, since a trailing form would never be verified.
func xavVerifyAirFormsRt(forms []any, rtTbls []any, what string) (bool, string, int64, int64, int64) {
	if (forms == nil) {
		return nil, alCat("empty AIR file: ", what), 0, 0, 0
	} else if (!(alTail(forms) == nil)) {
		return nil, alCat("unexpected top-level forms after the AIR dump in ", what), 0, 0, 0
	} else {
		return xavVerifyAirFormRt(alHead(forms), rtTbls)
	}
}

// Read, parse (builtin native reader under xa-try), and verify an `.airdump` S-expression file using pre-built
// runtime tables (trailing forms are rejected rather than silently left unverified).
// !caps: (!fs-ro !try)
func xavVerifyAirFileRt(airPath string, rtTbls []any) (bool, string, int64, int64, int64) {
	if (!alTruthy(xavFileExistsP(airPath))) {
		return nil, alCat("AIR file not found: ", airPath), 0, 0, 0
	} else {
		rf := xaTry(
			func() string {
				return readFile(airPath)
			},
		)
		if (!(vecp(rf) && alEq(alAt(rf, 0), alSym("ok")))) {
			return nil, alCat("AIR parse error in ", airPath, ": ", alStr(alAt(rf, 1))), 0, 0, 0
		} else {
			pr := xaTry(
				func() any {
					return parseLisp(alAt(rf, 1))
				},
			)
			if (!(vecp(pr) && alEq(alAt(pr, 0), alSym("ok")))) {
				return nil, alCat("AIR parse error in ", airPath, ": ", alStr(alAt(pr, 1))), 0, 0, 0
			} else {
				return xavVerifyAirFormsRt(alAt(pr, 1), rtTbls, airPath)
			}
		}
	}
}

// Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
// !caps: (!fs-ro !try)
func xavVerifyAirFile(airPath string) (bool, string, int64, int64, int64) {
	return xavVerifyAirFileRt(airPath, xavMakeRtTables())
}

// Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
// runtime tables, like xav-verify-lisp-air-rt.
// !caps: (!fs-ro !exec !try)
func xavVerifyLispAirO2Rt(comp string, lispPath string, td string, tag string, rtTbls []any) (any, any, any, any, any) {
	ap := xavPathJoin(td, alCat(tag, ".airdump"))
	okD, msgD := xavRunCmd(
	[]any{comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", lispPath, "--arg", ap},
	alCat("dump-air-o2 ", tag),
)
	if (okD == nil) {
		return nil, msgD, 0, 0, 0
	} else {
		return xavVerifyAirFileRt(ap, rtTbls)
	}
}

// Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables.
// !caps: (!fs-ro !exec !try)
func xavVerifyLispAirRt(comp string, lispPath string, td string, tag string, m4bP bool, rtTbls []any) (any, any, any, any, any) {
	ap := xavPathJoin(td, alCat(tag, ".airdump"))
	fnName := func() any { if alTruthy(m4bP) { return "xa-dump-air-m4b-mir-to" }; return "xa-dump-air-mir-to" }()
	okD, msgD := xavRunCmd(
	[]any{comp, "--call", fnName, "--aln-file-arg", lispPath, "--arg", ap},
	alCat("dump-air ", tag),
)
	if (okD == nil) {
		return nil, msgD, 0, 0, 0
	} else {
		return xavVerifyAirFileRt(ap, rtTbls)
	}
}

