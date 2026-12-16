// [Alien pure view (go) | 128 fns, 0 structs | 0 effectful]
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
func alMapFold[A any, K comparable, V any](fn func(A, K, V) A, init A, m map[K]V) A {
	acc := init
	for k, v := range m {
		acc = fn(acc, k, v)
	}
	return acc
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
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
func xaAirRaFastMarkEcs(ecs any, crossM any) any {
	if (ecs == nil) {
		return crossM
	} else {
		pairs := nth(1, alHead(ecs))
		return xaAirRaFastMarkEcs(alTail(ecs), xaAirRaFastMarkEcPairs(pairs, crossM))
	}
}

// Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
func xaAirRaFastMarkEcPairs(pairs any, crossM any) any {
	if (pairs == nil) {
		return crossM
	} else {
		p := alHead(pairs)
		cm1 := alPut(alPut(crossM, alTail(p), true), alHead(p), true)
		return xaAirRaFastMarkEcPairs(alTail(pairs), cm1)
	}
}

// Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
func xaAirRaFastScanUses(uses any, ipos any, bid any, spCnt any, callCnt any, defBlk any, crossM any, spCrossM any, callCrossM any, defSpM any, defCallM any, fixedM any, spans any) any {
	if (uses == nil) {
		return []any{crossM, spCrossM, callCrossM, fixedM, spans}
	} else {
		u := alHead(uses)
		vid := alVecRef(u, 1)
		con := alVecRef(u, 2)
		db := alGet(defBlk, vid)
		crossP := ((db == nil) || (!(db == bid)))
		cm1 := func() any { if alTruthy(crossP) { return alPut(crossM, vid, true) }; return crossM }()
		dsp := alGet(defSpM, vid)
		dc := alGet(defCallM, vid)
		spm1 := func() any { if ((!(dsp == nil)) && (spCnt > dsp)) { return alPut(spCrossM, vid, true) }; return spCrossM }()
		clm1 := func() any { if ((!(dc == nil)) && (callCnt > dc)) { return alPut(callCrossM, vid, true) }; return callCrossM }()
		fm1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed")) && (!(alHas(fixedM, vid)))) { return alPut(fixedM, vid, nth(1, con)) }; return fixedM }()
		sp1 := xaAirRaIvExtendSpan(vid, ipos, spans)
		return xaAirRaFastScanUses(
			alTail(uses),
			ipos,
			bid,
			spCnt,
			callCnt,
			defBlk,
			cm1,
			spm1,
			clm1,
			defSpM,
			defCallM,
			fm1,
			sp1,
		)
	}
}

// Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
func xaAirRaFastScanDefs(defs any, ipos any, bid any, spCnt any, callCnt any, curRid any, defBlk any, crossM any, defSpM any, defCallM any, arenaM any, fixedM any, spans any) any {
	if (defs == nil) {
		return []any{defBlk, crossM, defSpM, defCallM, arenaM, fixedM, spans}
	} else {
		d := alHead(defs)
		vid := alVecRef(d, 1)
		con := alVecRef(d, 2)
		dpos := func() any { if alEq(con, alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		cm1 := func() any { if alHas(defBlk, vid) { return alPut(crossM, vid, true) }; return crossM }()
		db1 := alPut(defBlk, vid, bid)
		dsp1 := alPut(defSpM, vid, spCnt)
		dc1 := alPut(defCallM, vid, callCnt)
		am1 := func() any { if (!(curRid == nil)) { return alPut(arenaM, vid, curRid) }; return arenaM }()
		fm1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed")) && (!(alHas(fixedM, vid)))) { return alPut(fixedM, vid, nth(1, con)) }; return fixedM }()
		sp1 := xaAirRaIvExtendSpan(vid, dpos, spans)
		return xaAirRaFastScanDefs(
			alTail(defs),
			ipos,
			bid,
			spCnt,
			callCnt,
			curRid,
			db1,
			cm1,
			dsp1,
			dc1,
			am1,
			fm1,
			sp1,
		)
	}
}

// Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
func xaAirRaFastScanInsts(minsts any, i any, n any, blkStart any, bid any, idMap any, spCnt any, callCnt any, astk any, flagOpen any, defBlk any, crossM any, spCrossM any, callCrossM any, defSpM any, defCallM any, arenaM any, fixedM any, spans any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any) any {
	if (i >= n) {
		blkEnd := alWrap((blkStart + alWrap((2 * alWrap((n + 1))))))
		frAcc1 := func() any { if (flagOpen == nil) { return frAcc }; return alCons(alCons(flagOpen, blkEnd), frAcc) }()
		return []any{
			blkEnd,
			defBlk,
			crossM,
			spCrossM,
			callCrossM,
			defSpM,
			defCallM,
			arenaM,
			fixedM,
			spans,
			frAcc1,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
		}
	} else {
		ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
		mi := alVecRef(minsts, i)
		uses := alVecRef(mi, 1)
		defs := alVecRef(mi, 2)
		clobs := alVecRef(mi, 3)
		fl := alVecRef(mi, 4)
		tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(alVecRef(mi, 0)) }()
		spP := ((!alTruthy(tcallP)) && (!((fl & 1) == 0)))
		callP := ((!alTruthy(tcallP)) && (!((fl & 2) == 0)))
		fdefP := (!((fl & 4) == 0))
		fuseP := (!((fl & 8) == 0))
		aenterP := (!((fl & 16) == 0))
		aexitP := (!((fl & 32) == 0))
		fclobAcc1 := func() any {
			if ((!(flagOpen == nil)) &&
				(!alTruthy(fuseP)) &&
				(alTruthy(fdefP) || alTruthy(callP) || alTruthy(xaAirRaInListP("flags", clobs)))) {
				return alCons(ipos, fclobAcc)
			} else {
				return fclobAcc
			}
		}()
		frAcc1 := func() any { if (alTruthy(fuseP) && (!(flagOpen == nil))) { return alCons(alCons(flagOpen, ipos), frAcc) }; return frAcc }()
		flagOpen1 := func() any {
			if alTruthy(fdefP) {
				return ipos
			} else if alTruthy(fuseP) {
				return nil
			} else {
				return flagOpen
			}
		}()
		ur := xaAirRaFastScanUses(
			uses,
			ipos,
			bid,
			spCnt,
			callCnt,
			defBlk,
			crossM,
			spCrossM,
			callCrossM,
			defSpM,
			defCallM,
			fixedM,
			spans,
		)
		cross1 := nth(0, ur)
		spCross1 := nth(1, ur)
		callCross1 := nth(2, ur)
		fixed1 := nth(3, ur)
		spans1 := nth(4, ur)
		spCnt1 := func() any { if alTruthy(spP) { return alWrap((spCnt + 1)) }; return spCnt }()
		callCnt1 := func() any { if alTruthy(callP) { return alWrap((callCnt + 1)) }; return callCnt }()
		closingRid := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alHead(astk) }; return nil }()
		astkAfterExit := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alTail(astk) }; return astk }()
		defRid := func() any { if pairp(astkAfterExit) { return alHead(astkAfterExit) }; return nil }()
		dr := xaAirRaFastScanDefs(
			defs,
			ipos,
			bid,
			spCnt1,
			callCnt1,
			defRid,
			defBlk,
			cross1,
			defSpM,
			defCallM,
			arenaM,
			fixed1,
			spans1,
		)
		defBlk1 := nth(0, dr)
		cross2 := nth(1, dr)
		defSp1 := nth(2, dr)
		defCall1 := nth(3, dr)
		arena1 := nth(4, dr)
		fixed2 := nth(5, dr)
		spans2 := nth(6, dr)
		astkNext := func() any {
			if alTruthy(aenterP) {
				rid0 := alGet(idMap, xaAirRaArenaIdKey(bid, i))
				return alCons(func() any { if (rid0 == nil) { return 1 }; return rid0 }(), astkAfterExit)
			} else {
				return astkAfterExit
			}
		}()
		spAcc1 := func() any { if alTruthy(spP) { return alCons(ipos, spAcc) }; return spAcc }()
		callAcc1 := func() any { if alTruthy(callP) { return alCons(ipos, callAcc) }; return callAcc }()
		clobAcc1 := func() any { if (clobs == nil) { return clobAcc }; return alCons(alCons(ipos, clobs), clobAcc) }()
		aeAcc1 := func() any { if alTruthy(aexitP) { return alCons([]any{ipos, xaAirRaLivOpndsVids(defs, nil), closingRid}, aeAcc) }; return aeAcc }()
		return xaAirRaFastScanInsts(
			minsts,
			alWrap((i + 1)),
			n,
			blkStart,
			bid,
			idMap,
			spCnt1,
			callCnt1,
			astkNext,
			flagOpen1,
			defBlk1,
			cross2,
			spCross1,
			callCross1,
			defSp1,
			defCall1,
			arena1,
			fixed2,
			spans2,
			frAcc1,
			spAcc1,
			callAcc1,
			clobAcc1,
			aeAcc1,
			fclobAcc1,
		)
	}
}

// Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
func xaAirRaFastScanParams(params any, bid any, spCnt any, callCnt any, blkStart any, inRid any, defBlk any, crossM any, defSpM any, defCallM any, arenaM any, spans any) any {
	if (params == nil) {
		return []any{defBlk, crossM, defSpM, defCallM, arenaM, spans}
	} else {
		vid := alHead(params)
		sp1 := xaAirRaIvExtendSpan(vid, blkStart, xaAirRaIvExtendSpan(vid, alWrap((blkStart + 1)), spans))
		return xaAirRaFastScanParams(
			alTail(params),
			bid,
			spCnt,
			callCnt,
			blkStart,
			inRid,
			alPut(defBlk, vid, bid),
			alPut(crossM, vid, true),
			alPut(defSpM, vid, spCnt),
			alPut(defCallM, vid, callCnt),
			func() any { if (!(inRid == nil)) { return alPut(arenaM, vid, inRid) }; return arenaM }(),
			sp1,
		)
	}
}

// Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
func xaAirRaFastScanBlks(blks any, ord any, idMap any, arenaIn any, curPos any, defBlk any, crossM any, spCrossM any, callCrossM any, defSpM any, defCallM any, arenaM any, fixedM any, spans any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any, blkSpans any) any {
	if (ord == nil) {
		return []any{
			defBlk,
			crossM,
			spCrossM,
			callCrossM,
			arenaM,
			fixedM,
			spans,
			reverse(frAcc),
			reverse(spAcc),
			reverse(callAcc),
			reverse(clobAcc),
			reverse(aeAcc),
			reverse(fclobAcc),
			blkSpans,
		}
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		blkStart := curPos
		astk := alGet(arenaIn, bid)
		inRid := func() any { if pairp(astk) { return alHead(astk) }; return nil }()
		pr := xaAirRaFastScanParams(
			alVecRef(blk, 3),
			bid,
			0,
			0,
			blkStart,
			inRid,
			defBlk,
			crossM,
			defSpM,
			defCallM,
			arenaM,
			spans,
		)
		cm1 := xaAirRaFastMarkEcs(alVecRef(blk, 6), nth(1, pr))
		minsts := alVecRef(blk, 4)
		ir := xaAirRaFastScanInsts(
			minsts,
			0,
			alLen(minsts),
			blkStart,
			bid,
			idMap,
			0,
			0,
			astk,
			nil,
			nth(0, pr),
			cm1,
			spCrossM,
			callCrossM,
			nth(2, pr),
			nth(3, pr),
			nth(4, pr),
			fixedM,
			nth(5, pr),
			frAcc,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
		)
		blkEnd := nth(0, ir)
		bs1 := alPut(blkSpans, bid, alCons(blkStart, blkEnd))
		return xaAirRaFastScanBlks(
			blks,
			alTail(ord),
			idMap,
			arenaIn,
			blkEnd,
			nth(1, ir),
			nth(2, ir),
			nth(3, ir),
			nth(4, ir),
			nth(5, ir),
			nth(6, ir),
			nth(7, ir),
			nth(8, ir),
			nth(9, ir),
			nth(10, ir),
			nth(11, ir),
			nth(12, ir),
			nth(13, ir),
			nth(14, ir),
			nth(15, ir),
			bs1,
		)
	}
}

// Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
func xaAirRaFastPickLocal(pool any, s any, e any, clobMap any) any {
	if (pool == nil) {
		return nil
	} else {
		r := alHead(pool)
		if alTruthy(xaAirRaRegClobberedP(r, s, e, clobMap)) {
			return xaAirRaFastPickLocal(alTail(pool), s, e, clobMap)
		} else {
			return alCons(r, alTail(pool))
		}
	}
}

// Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
func xaAirRaFastAssignSafe(vregs any, i any, n any, target any, crossM any, spCrossM any, callCrossM any, arenaM any, fixedM any, spans any, defBlk any, clobMap any, allowGcP any, locMap any, gcNext any, rawNext any, rawSizes any, ivAcc any, blkPools any) any {
	if (i >= n) {
		return []any{locMap, gcNext, rawNext, rawSizes, reverse(ivAcc)}
	} else {
		vr := alVecRef(vregs, i)
		vid := alVecRef(vr, 0)
		rep := alVecRef(vr, 2)
		rk := xaAirRaRepKind(rep)
		sph := alGet(spans, vid)
		s := func() any { if (sph == nil) { return -1 }; return alHead(sph) }()
		e := func() any { if (sph == nil) { return -1 }; return alTail(sph) }()
		crossBlkP := alHas(crossM, vid)
		crossSpP := alOr(crossBlkP, func() any { return alHas(spCrossM, vid) })
		crossCallP := alOr(crossBlkP, func() any { return alHas(callCrossM, vid) })
		abRid := alGet(arenaM, vid)
		fixed := alGet(fixedM, vid)
		iv := []any{vid, rep, s, e, crossSpP, crossCallP, fixed, nil, abRid, crossBlkP, nil, alSym("span")}
		myBlk0 := alGet(defBlk, vid)
		myBlk := func() any { if (myBlk0 == nil) { return -1 }; return myBlk0 }()
		ph := alGet(blkPools, myBlk)
		lscr := func() any { if (ph == nil) { return xaAirRaTgtScratch(target) }; return alHead(ph) }()
		lfp := func() any { if (ph == nil) { return xaAirRaTgtFp(target) }; return alTail(ph) }()
		if (alTruthy(crossBlkP) || alTruthy(crossSpP) || alTruthy(crossCallP) || (s < 0)) {
			if (alTruthy(allowGcP) && alEq(rk, alSym("val"))) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("gc-slot"), gcNext}),
					alWrap((gcNext + 1)),
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					blkPools,
				)
			} else {
				sz := func() any { if alEq(rk, alSym("simd")) { return 16 }; return 8 }()
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("raw-slot"), rawNext}),
					gcNext,
					alWrap((rawNext + 1)),
					alPut(rawSizes, rawNext, sz),
					alCons(iv, ivAcc),
					blkPools,
				)
			}
		} else if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			pick := xaAirRaFastPickLocal(lfp, s, e, clobMap)
			if (!(pick == nil)) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, alHead(pick)),
					gcNext,
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					alPut(blkPools, myBlk, alCons(lscr, alTail(pick))),
				)
			} else {
				sz := func() any { if alEq(rk, alSym("simd")) { return 16 }; return 8 }()
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("raw-slot"), rawNext}),
					gcNext,
					alWrap((rawNext + 1)),
					alPut(rawSizes, rawNext, sz),
					alCons(iv, ivAcc),
					blkPools,
				)
			}
		} else {
			pick := xaAirRaFastPickLocal(lscr, s, e, clobMap)
			if (!(pick == nil)) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, alHead(pick)),
					gcNext,
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					alPut(blkPools, myBlk, alCons(alTail(pick), lfp)),
				)
			} else if (alTruthy(allowGcP) && alEq(rk, alSym("val"))) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("gc-slot"), gcNext}),
					alWrap((gcNext + 1)),
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					blkPools,
				)
			} else {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("raw-slot"), rawNext}),
					gcNext,
					alWrap((rawNext + 1)),
					alPut(rawSizes, rawNext, 8),
					alCons(iv, ivAcc),
					blkPools,
				)
			}
		}
	}
}

// Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
func xaAirRaAllocateFastOpts(mfn any, target any, needMovesP any) any {
	blks := alVecRef(mfn, 3)
	vregs := alVecRef(mfn, 2)
	order := xaAirRaLinOrder(mfn)
	acfg := xaAirRaComputeArenaCfg(blks, order)
	idMap := alHead(acfg)
	arenaIn := alTail(acfg)
	scan := xaAirRaFastScanBlks(
		blks,
		order,
		idMap,
		arenaIn,
		0,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		map[any]any{},
	)
	defBlk := nth(0, scan)
	crossM := nth(1, scan)
	spCrossM := nth(2, scan)
	callCrossM := nth(3, scan)
	arenaM := nth(4, scan)
	fixedM := nth(5, scan)
	spans := nth(6, scan)
	frList := nth(7, scan)
	spList := nth(8, scan)
	callList := nth(9, scan)
	clobList := nth(10, scan)
	aeList := nth(11, scan)
	fclobList := nth(12, scan)
	blkSpans := nth(13, scan)
	clobMap := xaAirRaBuildClobMap(target, spList, callList, clobList)
	csps := xaAirRaCspPositions(order, blks, blkSpans, nil)
	allowGcP := xaAirRaAllowGcSpillP(mfn, true, spList)
	ares := xaAirRaFastAssignSafe(
		vregs,
		0,
		alLen(vregs),
		target,
		crossM,
		spCrossM,
		callCrossM,
		arenaM,
		fixedM,
		spans,
		defBlk,
		clobMap,
		allowGcP,
		map[any]any{},
		0,
		0,
		map[any]any{},
		nil,
		map[any]any{},
	)
	ivs := nth(4, ares)
	ivinfo := []any{
		alSym("ra-ivinfo"),
		ivs,
		frList,
		spList,
		callList,
		clobList,
		aeList,
		blkSpans,
		map[any]any{},
		fclobList,
		csps,
	}
	return xaAirRaFinalizeFrameAndResOpts(
		alSym("fast"),
		mfn,
		target,
		order,
		ivinfo,
		ivs,
		nth(0, ares),
		nth(1, ares),
		nth(2, ares),
		nth(3, ares),
		nil,
		needMovesP,
	)
}

// Fast O(N) sandbox register allocator entry point with move-list generation enabled.
func xaAirRaAllocateFast(mfn any, target any) any {
	return xaAirRaAllocateFastOpts(mfn, target, true)
}

// Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
// Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
func xaAirRaChkLocAllowedP(rk any, crossSp any, crossCall any, countedP any, loc any, target any) any {
	if alEq(rk, alSym("val")) {
		if alTruthy(xaAirRaGcSlotP(loc)) {
			return countedP
		} else if alTruthy(xaAirRaRawSlotP(loc)) {
			return (!alTruthy(countedP))
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			if alEq(cls, alSym("root")) {
				return true
			} else if alEq(cls, alSym("scratch")) {
				return ((!alTruthy(crossSp)) && (!alTruthy(crossCall)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEq(rk, alSym("raw-int")) {
		if alTruthy(xaAirRaRawSlotP(loc)) {
			return true
		} else if alTruthy(xaAirRaGcSlotP(loc)) {
			return nil
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			if alEq(cls, alSym("rawsave")) {
				return true
			} else if alEq(cls, alSym("root")) {
				return (!alTruthy(countedP))
			} else if alEq(cls, alSym("scratch")) {
				return ((!alTruthy(crossSp)) && (!alTruthy(crossCall)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEq(rk, alSym("fp")) {
		if alTruthy(xaAirRaRawSlotP(loc)) {
			return true
		} else if alTruthy(xaAirRaGcSlotP(loc)) {
			return nil
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			if alEq(cls, alSym("fpsave")) {
				return true
			} else if alEq(cls, alSym("fp")) {
				return ((!alTruthy(crossSp)) && (!alTruthy(crossCall)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEq(rk, alSym("simd")) {
		if alTruthy(xaAirRaRawSlotP(loc)) {
			return true
		} else if alTruthy(xaAirRaGcSlotP(loc)) {
			return nil
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			return (alEq(cls, alSym("fp")) && (!alTruthy(crossSp)) && (!alTruthy(crossCall)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
func xaAirRaChkSavedRootsSet(savedRoots any, countedP any, m any) any {
	if (savedRoots == nil) {
		return m
	} else {
		it := alHead(savedRoots)
		r := func() any { if (alTruthy(countedP) && pairp(it)) { return alTail(it) }; return it }()
		return xaAirRaChkSavedRootsSet(alTail(savedRoots), countedP, alPut(m, r, true))
	}
}

// Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
func xaAirRaChkAllPresent(regs any, savedM any, label any, errs any) any {
	if (regs == nil) {
		return errs
	} else {
		r := alHead(regs)
		if (!(alHas(savedM, r))) {
			return xaAirRaChkAllPresent(
				alTail(regs),
				savedM,
				label,
				alCons(alCat(label, alCat(": missing saved reg ", r)), errs),
			)
		} else {
			return xaAirRaChkAllPresent(alTail(regs), savedM, label, errs)
		}
	}
}

// Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
func xaAirRaChkLocVec(vregs any, i any, n any, locVec any, locMap any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		mloc := alGet(locMap, vid)
		vloc := alVecRef(locVec, i)
		if alEqual(mloc, vloc) {
			return xaAirRaChkLocVec(vregs, alWrap((i + 1)), n, locVec, locMap, errs)
		} else {
			return xaAirRaChkLocVec(
				vregs,
				alWrap((i + 1)),
				n,
				locVec,
				locMap,
				alCons(alCat("loc-vec mismatch at index ", alStr(i)), errs),
			)
		}
	}
}

// Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
func xaAirRaChkIvsLoop(ivs any, locMap any, target any, countedP any, kRoots any, nGcSlots any, savedRootM any, savedRawM any, savedFpM any, clobMap any, buckets any, rawSizes any, errs any) any {
	if (ivs == nil) {
		return []any{buckets, rawSizes, errs}
	} else {
		iv := alHead(ivs)
		vid := alVecRef(iv, 0)
		rk := xaAirRaRepKind(alVecRef(iv, 1))
		s := alVecRef(iv, 2)
		e := alVecRef(iv, 3)
		crossSp := alVecRef(iv, 4)
		crossCall := alVecRef(iv, 5)
		mustSpill := alVecRef(iv, 9)
		loc := alGet(locMap, vid)
		if (loc == nil) {
			return xaAirRaChkIvsLoop(
				alTail(ivs),
				locMap,
				target,
				countedP,
				kRoots,
				nGcSlots,
				savedRootM,
				savedRawM,
				savedFpM,
				clobMap,
				buckets,
				rawSizes,
				alCons(alCat("missing allocation for vreg ", alStr(vid)), errs),
			)
		} else {
			errs1 := func() any {
				if (stringp(loc) &&
					(alTruthy(xaAirRaTgtIsPinnedP(target, loc)) || alTruthy(xaAirRaTgtIsReservedP(target, loc)))) {
					return alCons(alCat("pinned/reserved reg assigned to vreg ", alCat(alStr(vid), alCat(": ", loc))), errs)
				} else {
					return errs
				}
			}()
			errs2 := func() any { if (!(alTruthy(xaAirRaChkLocAllowedP(rk, crossSp, crossCall, countedP, loc, target)))) { return alCons(alCat("R1/R2 violation on vreg ", alCat(alStr(vid), alCat(" loc=", formatSexp(loc)))), errs1) }; return errs1 }()
			errs3 := func() any { if (alTruthy(mustSpill) && (!alTruthy(xaAirRaAnySlotP(loc)))) { return alCons(alCat("catch handler live-in not spilled for vreg ", alStr(vid)), errs2) }; return errs2 }()
			errs4 := func() any {
				if stringp(loc) {
					if (alTruthy(xaAirRaTgtIsRootP(target, loc)) && (!(alHas(savedRootM, loc)))) {
						return alCons(alCat("R4 violation: used root reg not in saved-roots: ", loc), errs3)
					} else if (alTruthy(xaAirRaTgtIsRawsaveP(target, loc)) && (!(alHas(savedRawM, loc)))) {
						return alCons(alCat("used rawsave reg not in saved-rawsave: ", loc), errs3)
					} else if (alTruthy(xaAirRaTgtIsFpsaveP(target, loc)) && (!(alHas(savedFpM, loc)))) {
						return alCons(alCat("used fpsave reg not in saved-fpsave: ", loc), errs3)
					} else {
						return errs3
					}
				} else {
					return errs3
				}
			}()
			errs5 := func() any {
				if (alTruthy(xaAirRaGcSlotP(loc)) &&
					((!alTruthy(countedP)) || (nth(1, loc) < kRoots) || (nth(1, loc) >= nGcSlots))) {
					return alCons(alCat("R4 violation: gc-slot out of range or collides with saved-roots: ", formatSexp(loc)), errs4)
				} else {
					return errs4
				}
			}()
			errs6 := func() any { if (stringp(loc) && (s >= 0) && alTruthy(xaAirRaIvClobberedP(loc, iv, clobMap))) { return alCons(alCat("clobber violation on vreg ", alCat(alStr(vid), alCat(" reg=", loc))), errs5) }; return errs5 }()
			rawSizes1 := func() any {
				if alTruthy(xaAirRaRawSlotP(loc)) {
					slot := nth(1, loc)
					sz := func() any { if alEq(rk, alSym("simd")) { return 16 }; return 8 }()
					prevSz0 := alGet(rawSizes, slot)
					prevSz := func() any { if (prevSz0 == nil) { return 0 }; return prevSz0 }()
					if (sz > prevSz) {
						return alPut(rawSizes, slot, sz)
					} else {
						return rawSizes
					}
				} else {
					return rawSizes
				}
			}()
			buckets1 := func() any {
				if ((s >= 0) && (!stringp(loc))) {
					cur := alGet(buckets, loc)
					return alPut(buckets, loc, alCons(iv, cur))
				} else {
					return buckets
				}
			}()
			return xaAirRaChkIvsLoop(
				alTail(ivs),
				locMap,
				target,
				countedP,
				kRoots,
				nGcSlots,
				savedRootM,
				savedRawM,
				savedFpM,
				clobMap,
				buckets1,
				rawSizes1,
				errs6,
			)
		}
	}
}

// Filters `act` down to intervals still unexpired at `s` (`end >= s`, order unimportant for set-wise checks).
// local
func xaAirRaChkActLive(act any, s int64, acc any) any {
	if (act == nil) {
		return acc
	} else if (alVecRef(alHead(act), 3) >= s) {
		return xaAirRaChkActLive(alTail(act), s, alCons(alHead(act), acc))
	} else {
		return xaAirRaChkActLive(alTail(act), s, acc)
	}
}

// Checks `cur` (ranges `crs`) against every unexpired interval in `act` for exact range overlap on `loc`.
// local
func xaAirRaChkActErrs(act any, cur any, crs any, loc any, adjM any, ccm any, errs any) any {
	if (act == nil) {
		return errs
	} else {
		p := alHead(act)
		ov := alAnd(
			xaAirRaRangesMeetP(xaAirRaIvRanges(p), crs),
			func() any {
				return ((!((alVecRef(cur, 2) == alVecRef(p, 3)) && alHas(adjM, alCons(alVecRef(cur, 0), alVecRef(p, 0))))) &&
					(!((!(ccm == nil)) &&
						(xaAirRaChkCls(alVecRef(cur, 0), ccm) == xaAirRaChkCls(alVecRef(p, 0), ccm)))))
			},
		)
		return xaAirRaChkActErrs(
			alTail(act),
			cur,
			crs,
			loc,
			adjM,
			ccm,
			func() any { if alTruthy(ov) { return alCons(alCat("overlap at loc ", alCat(formatSexp(loc), alCat(" between vregs ", alCat(alStr(alVecRef(p, 0)), alCat(" and ", alStr(alVecRef(cur, 0))))))), errs) }; return errs }(),
		)
	}
}

// Checks a location's start-sorted interval list for exact live-range overlaps (tolerating edge-copy touches and copy classes).
func xaAirRaChkBucketSorted(sortedIvs any, act any, loc any, adjM any, ccm any, errs any) any {
	if (sortedIvs == nil) {
		return errs
	} else {
		cur := alHead(sortedIvs)
		act1 := xaAirRaChkActLive(act, alVecRef(cur, 2), nil)
		errs1 := xaAirRaChkActErrs(act1, cur, xaAirRaIvRanges(cur), loc, adjM, ccm, errs)
		return xaAirRaChkBucketSorted(alTail(sortedIvs), alCons(cur, act1), loc, adjM, ccm, errs1)
	}
}

// Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
func xaAirRaChkAdjPairs(pairs any, m any) any {
	if (pairs == nil) {
		return m
	} else if (alHead(alHead(pairs)) == alTail(alHead(pairs))) {
		return xaAirRaChkAdjPairs(alTail(pairs), m)
	} else {
		return xaAirRaChkAdjPairs(
			alTail(pairs),
			alPut(m, alCons(alHead(alHead(pairs)), alTail(alHead(pairs))), true),
		)
	}
}

// Builds the `(param . source)` edge-copy pair set over all blocks.
func xaAirRaChkAdjBlks(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirRaChkAdjBlks(blks, alWrap((i + 1)), n, xaAirRaChkAdjEcs(alVecRef(alVecRef(blks, i), 6), m))
	}
}

// Adds one block's edge-copy lists to the pair set.
func xaAirRaChkAdjEcs(ecs any, m any) any {
	if (ecs == nil) {
		return m
	} else {
		return xaAirRaChkAdjEcs(alTail(ecs), xaAirRaChkAdjPairs(nth(1, alHead(ecs)), m))
	}
}

// Runs non-overlap verification across every physical register and stack slot bucket.
func xaAirRaChkAllBuckets(keys any, buckets any, adjM any, ccm any, errs any) any {
	if (keys == nil) {
		return errs
	} else {
		loc := alHead(keys)
		sorted := xaAirRaSort(alGet(buckets, loc), alSym("iv-start"))
		return xaAirRaChkAllBuckets(
			alTail(keys),
			buckets,
			adjM,
			ccm,
			xaAirRaChkBucketSorted(sorted, nil, loc, adjM, ccm, errs),
		)
	}
}

// Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
func xaAirRaChkSavedRootSlotsOrder(savedRoots any, idx any, errs any) any {
	if (savedRoots == nil) {
		return errs
	} else {
		it := alHead(savedRoots)
		if (pairp(it) && (alHead(it) == idx)) {
			return xaAirRaChkSavedRootSlotsOrder(alTail(savedRoots), alWrap((idx + 1)), errs)
		} else {
			return xaAirRaChkSavedRootSlotsOrder(
				alTail(savedRoots),
				alWrap((idx + 1)),
				alCons(alCat("R4 violation: saved-root slot mismatch at index ", alStr(idx)), errs),
			)
		}
	}
}

// Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
func xaAirRaChkMovesFlags(moves any, flagRanges any, errs any) any {
	if (moves == nil) {
		return errs
	} else {
		mv := alHead(moves)
		pos := nth(0, mv)
		kind := nth(2, mv)
		inFlFlag := nth(5, mv)
		flav := nth(6, mv)
		isPre := (alEq(kind, alSym("reload")) || alEq(kind, alSym("fixup-in")) || alEq(kind, alSym("tied-copy")))
		needNoflags := func() any { if alTruthy(isPre) { return xaAirRaInFlagPreP(pos, flagRanges) }; return xaAirRaInFlagPostP(pos, flagRanges) }()
		if (alTruthy(needNoflags) && ((!alTruthy(inFlFlag)) || (!(alEq(flav, alSym("mov-noflags")))))) {
			return xaAirRaChkMovesFlags(
				alTail(moves),
				flagRanges,
				alCons(alCat("flag-liveness violation at pos ", alStr(pos)), errs),
			)
		} else {
			return xaAirRaChkMovesFlags(alTail(moves), flagRanges, errs)
		}
	}
}

// Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
func xaAirRaChkFlagClobs(fclobs any, errs any) any {
	if (fclobs == nil) {
		return errs
	} else {
		return xaAirRaChkFlagClobs(
			alTail(fclobs),
			alCons(alCat("flag-clobbering MIR op inside flag-live range at pos ", alStr(alHead(fclobs))), errs),
		)
	}
}

// Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
func xaAirRaChkIndexMoves(moves any, m any) any {
	if (moves == nil) {
		return m
	} else {
		mv := alHead(moves)
		k := []any{nth(0, mv), nth(1, mv), nth(2, mv)}
		return xaAirRaChkIndexMoves(alTail(moves), alPut(m, k, mv))
	}
}

// Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
func xaAirRaChkInstUsesCon(uses any, ipos any, locMap any, mvMap any, errs any) any {
	if (uses == nil) {
		return errs
	} else {
		u := alHead(uses)
		vid := alVecRef(u, 1)
		con := alVecRef(u, 2)
		if (pairp(con) && alEq(alHead(con), alSym("fixed"))) {
			preg := nth(1, con)
			loc := alGet(locMap, vid)
			if alEqual(loc, preg) {
				return xaAirRaChkInstUsesCon(alTail(uses), ipos, locMap, mvMap, errs)
			} else {
				mv := alGet(mvMap, []any{ipos, vid, alSym("fixup-in")})
				if ((!(mv == nil)) && alEqual(nth(3, mv), preg) && alEqual(nth(4, mv), loc)) {
					return xaAirRaChkInstUsesCon(alTail(uses), ipos, locMap, mvMap, errs)
				} else {
					return xaAirRaChkInstUsesCon(
						alTail(uses),
						ipos,
						locMap,
						mvMap,
						alCons(alCat("fixed use constraint unlowered for vreg ", alCat(alStr(vid), alCat(" at pos ", alStr(ipos)))), errs),
					)
				}
			}
		} else {
			return xaAirRaChkInstUsesCon(alTail(uses), ipos, locMap, mvMap, errs)
		}
	}
}

// Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
func xaAirRaChkInstDefsCon(defs any, uses any, ipos any, locMap any, mvMap any, errs any) any {
	if (defs == nil) {
		return errs
	} else {
		d := alHead(defs)
		dvid := alVecRef(d, 1)
		con := alVecRef(d, 2)
		dpos := func() any { if alEq(con, alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		dloc := alGet(locMap, dvid)
		if (pairp(con) && alEq(alHead(con), alSym("fixed"))) {
			preg := nth(1, con)
			if alEqual(dloc, preg) {
				return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
			} else {
				mv := alGet(mvMap, []any{dpos, dvid, alSym("fixup-out")})
				if ((!(mv == nil)) && alEqual(nth(3, mv), dloc) && alEqual(nth(4, mv), preg)) {
					return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
				} else {
					return xaAirRaChkInstDefsCon(
						alTail(defs),
						uses,
						ipos,
						locMap,
						mvMap,
						alCons(alCat("fixed def constraint unlowered for vreg ", alCat(alStr(dvid), alCat(" at pos ", alStr(dpos)))), errs),
					)
				}
			}
		} else if (pairp(con) && alEq(alHead(con), alSym("tied")) && pairp(alTail(con))) {
			uidx := nth(1, con)
			if (numberp(uidx) && (uidx >= 0) && (uidx < xaListLen(uses))) {
				uvid := alVecRef(nth(uidx, uses), 1)
				uloc := alGet(locMap, uvid)
				if alEqual(dloc, uloc) {
					return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
				} else {
					mv := alGet(mvMap, []any{ipos, dvid, alSym("tied-copy")})
					if ((!(mv == nil)) && alEqual(nth(3, mv), dloc) && alEqual(nth(4, mv), uloc)) {
						return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
					} else {
						return xaAirRaChkInstDefsCon(
							alTail(defs),
							uses,
							ipos,
							locMap,
							mvMap,
							alCons(alCat("tied def constraint unlowered for vreg ", alCat(alStr(dvid), alCat(" at pos ", alStr(ipos)))), errs),
						)
					}
				}
			} else {
				return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
			}
		} else {
			return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
		}
	}
}

// Audits operand constraint satisfaction across every instruction in one basic block.
func xaAirRaChkConstraintsInsts(minsts any, i any, n any, bstart any, locMap any, mvMap any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		ipos := alWrap((bstart + alWrap((2 * alWrap((i + 1))))))
		mi := alVecRef(minsts, i)
		uses := alVecRef(mi, 1)
		defs := alVecRef(mi, 2)
		__th_1 := errs
		__th_2 := xaAirRaChkInstUsesCon(uses, ipos, locMap, mvMap, __th_1)
		__th_3 := xaAirRaChkInstDefsCon(defs, uses, ipos, locMap, mvMap, __th_2)
		return xaAirRaChkConstraintsInsts(minsts, alWrap((i + 1)), n, bstart, locMap, mvMap, __th_3)
	}
}

// Audits operand constraint lowering across all blocks in RPO order.
func xaAirRaChkConstraintsBlks(blks any, ord any, blkSpans any, locMap any, mvMap any, errs any) any {
	if (ord == nil) {
		return errs
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		bh := alGet(blkSpans, bid)
		bstart := func() any { if (bh == nil) { return 0 }; return alHead(bh) }()
		minsts := alVecRef(blk, 4)
		return xaAirRaChkConstraintsBlks(
			blks,
			alTail(ord),
			blkSpans,
			locMap,
			mvMap,
			xaAirRaChkConstraintsInsts(minsts, 0, alLen(minsts), bstart, locMap, mvMap, errs),
		)
	}
}

// Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
func xaAirRaChkAeFind(aePos any, scrubPlan any) any {
	if (scrubPlan == nil) {
		return nil
	} else if (nth(0, alHead(scrubPlan)) == aePos) {
		return alHead(scrubPlan)
	} else {
		return xaAirRaChkAeFind(aePos, alTail(scrubPlan))
	}
}

// Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
func xaAirRaChkAeMissing(expected any, scrubM any, aePos any, errs any) any {
	if (expected == nil) {
		return errs
	} else {
		loc := alHead(expected)
		if (!(alHas(scrubM, loc))) {
			return xaAirRaChkAeMissing(
				alTail(expected),
				scrubM,
				aePos,
				alCons(alCat("arena-exit scrub missing loc ", alCat(formatSexp(loc), alCat(" at pos ", alStr(aePos)))), errs),
			)
		} else {
			return xaAirRaChkAeMissing(alTail(expected), scrubM, aePos, errs)
		}
	}
}

// Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
func xaAirRaChkAeLive(scrubLocs any, liveLocs any, aePos any, errs any) any {
	if (scrubLocs == nil) {
		return errs
	} else {
		loc := alHead(scrubLocs)
		if alHas(liveLocs, loc) {
			return xaAirRaChkAeLive(
				alTail(scrubLocs),
				liveLocs,
				aePos,
				alCons(alCat("arena-exit scrub overwrites live loc ", alCat(formatSexp(loc), alCat(" at pos ", alStr(aePos)))), errs),
			)
		} else {
			return xaAirRaChkAeLive(alTail(scrubLocs), liveLocs, aePos, errs)
		}
	}
}

// Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
func xaAirRaChkArenaHEdges(hEdges any, bid any, nblks any, arenaIn any, errs any) any {
	if (hEdges == nil) {
		return errs
	} else {
		he := alHead(hEdges)
		hid := nth(0, he)
		hStk := nth(1, he)
		if ((hid >= 0) &&
			(hid < nblks) &&
			((!(alHas(arenaIn, hid))) || (!(alEqual(alGet(arenaIn, hid), hStk))))) {
			return xaAirRaChkArenaHEdges(
				alTail(hEdges),
				bid,
				nblks,
				arenaIn,
				alCons(alCat("arena-cfg handler stack mismatch from block ", alCat(alStr(bid), alCat(" to ", alStr(hid)))), errs),
			)
		} else {
			return xaAirRaChkArenaHEdges(alTail(hEdges), bid, nblks, arenaIn, errs)
		}
	}
}

// Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
// entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
func xaAirRaChkArenaSuccEdges(succs any, bid any, outStk any, nblks any, arenaIn any, errs any) any {
	if (succs == nil) {
		return errs
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks) && ((!(alHas(arenaIn, s))) || (!(alEqual(alGet(arenaIn, s), outStk))))) {
			return xaAirRaChkArenaSuccEdges(
				alTail(succs),
				bid,
				outStk,
				nblks,
				arenaIn,
				alCons(alCat("arena-cfg edge stack mismatch from block ", alCat(alStr(bid), alCat(" to ", alStr(s)))), errs),
			)
		} else {
			return xaAirRaChkArenaSuccEdges(alTail(succs), bid, outStk, nblks, arenaIn, errs)
		}
	}
}

// Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
func xaAirRaChkArenaCfgBlks(ord any, blks any, nblks any, idMap any, arenaIn any, cstkIn any, errs any) any {
	if (ord == nil) {
		return errs
	} else {
		bid := alHead(ord)
		if (!(alHas(arenaIn, bid))) {
			return xaAirRaChkArenaCfgBlks(alTail(ord), blks, nblks, idMap, arenaIn, cstkIn, errs)
		} else {
			blk := alVecRef(blks, bid)
			minsts := xaAirRaMblkMinsts(blk)
			step := xaAirRaArenaBlkStep(
				minsts,
				0,
				alLen(minsts),
				bid,
				idMap,
				alGet(arenaIn, bid),
				alGet(cstkIn, bid),
				xaAirRaMblkCatchEnters(blk),
				nil,
			)
			__th_1 := errs
			__th_2 := xaAirRaChkArenaHEdges(alVecRef(step, 2), bid, nblks, arenaIn, __th_1)
			__th_3 := xaAirRaChkArenaSuccEdges(
				xaAirRaMblkNormSuccs(blk),
				bid,
				alVecRef(step, 0),
				nblks,
				arenaIn,
				__th_2,
			)
			return xaAirRaChkArenaCfgBlks(alTail(ord), blks, nblks, idMap, arenaIn, cstkIn, __th_3)
		}
	}
}

// Independent region-based scrub verification
// Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
// val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
func xaAirRaChkArenaExits(aeList any, scrubPlan any, ivs any, locMap any, target any, aeM any, errs any) any {
	if (aeList == nil) {
		return errs
	} else {
		ae := alHead(aeList)
		aePos := nth(0, ae)
		resVids := nth(1, ae)
		closingRid := nth(2, ae)
		lm0 := alGet(aeM, aePos)
		liveLocs := func() any { if (lm0 == nil) { return map[any]any{} }; return lm0 }()
		expected := xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, map[any]any{}, nil)
		entry := xaAirRaChkAeFind(aePos, scrubPlan)
		if (entry == nil) {
			return xaAirRaChkArenaExits(
				alTail(aeList),
				scrubPlan,
				ivs,
				locMap,
				target,
				aeM,
				alCons(alCat("missing scrub-plan entry for arena-exit at pos ", alStr(aePos)), errs),
			)
		} else {
			slocs := nth(1, entry)
			sm := xaAirRaWlSetLoop(slocs, map[any]any{})
			__th_1 := errs
			__th_2 := xaAirRaChkAeMissing(expected, sm, aePos, __th_1)
			__th_3 := xaAirRaChkAeLive(slocs, liveLocs, aePos, __th_2)
			return xaAirRaChkArenaExits(alTail(aeList), scrubPlan, ivs, locMap, target, aeM, __th_3)
		}
	}
}

// Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
func xaAirRaChkParcopyMovs(movs any, errs any) any {
	if (movs == nil) {
		return errs
	} else {
		m := alHead(movs)
		if (pairp(m) &&
			alEq(alHead(m), alSym("mov")) &&
			alTruthy(xaAirRaParcopySlotP(nth(1, m))) &&
			alTruthy(xaAirRaParcopySlotP(nth(2, m)))) {
			return xaAirRaChkParcopyMovs(alTail(movs), alCons("parcopy emitted illegal mem-to-mem mov", errs))
		} else {
			return xaAirRaChkParcopyMovs(alTail(movs), errs)
		}
	}
}

// Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
func xaAirRaChkParcopies(pcs any, errs any) any {
	if (pcs == nil) {
		return errs
	} else {
		movs := nth(2, alHead(pcs))
		if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
			return xaAirRaChkParcopies(alTail(pcs), alCons(alCat("parcopy error: ", nth(1, movs)), errs))
		} else {
			return xaAirRaChkParcopies(alTail(pcs), xaAirRaChkParcopyMovs(movs, errs))
		}
	}
}

// Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
func xaAirRaChkSumRawSizes(keys XaAirRaIset, rawSizes XaAirRaIntMap, n16 int64, n8 int64) XaAirRaIntPair {
	if (keys == nil) {
		return alCons(n16, n8)
	} else {
		sz := alGet(rawSizes, alHead(keys))
		if (sz > 8) {
			return xaAirRaChkSumRawSizes(alTail(keys), rawSizes, alWrap((n16 + 1)), n8)
		} else {
			return xaAirRaChkSumRawSizes(alTail(keys), rawSizes, n16, alWrap((n8 + 1)))
		}
	}
}

// True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
func xaAirRaChkPlanHasP(ents any, loc any, rk any) any {
	if (ents == nil) {
		return nil
	} else if (alEqual(nth(0, alHead(ents)), loc) && alEq(nth(2, alHead(ents)), rk)) {
		return true
	} else {
		return xaAirRaChkPlanHasP(alTail(ents), loc, rk)
	}
}

// Checks the vregs live across one checker-visited instruction via unordered `map-fold` (zero `map-keys` sort):
// across a call or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a
// cold safepoint a caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register
// may hold them.
func xaAirRaChkPreciseVids(live any, defs any, spP any, callP any, cspP any, clobs any, ents any, locMap any, vrepM any, target any, countedP any, ipos any, errs any) any {
	if ((live == nil) || (alLen(live) == 0)) {
		return errs
	} else {
		return alMapFold(func(es any, vid any, _v any) any {
			loc := alGet(locMap, vid)
			rk := xaAirRaRepKind(alGet(vrepM, vid))
			csaveP := alAnd(
				cspP,
				func() any {
					return alAnd(
						stringp(loc),
						func() any {
							return alOr(xaAirRaTgtIsScratchP(target, loc), func() any { return xaAirRaTgtIsFpP(target, loc) })
						},
					)
				},
			)
			if ((loc == nil) || alHas(defs, vid)) {
				return es
			} else if ((alTruthy(spP) || alTruthy(callP) || (alTruthy(cspP) && (!alTruthy(csaveP)))) &&
				(!(alTruthy(xaAirRaChkLocAllowedP(rk, alOr(spP, func() any { return cspP }), callP, countedP, loc, target))))) {
				return alCons(alCat("live-across violation on vreg ", alCat(alStr(vid), alCat(" loc=", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))))), es)
			} else if (stringp(loc) && alTruthy(xaAirRaInListP(loc, clobs))) {
				return alCons(alCat("live-across clobber of vreg ", alCat(alStr(vid), alCat(" reg=", alCat(loc, alCat(" at pos ", alStr(ipos)))))), es)
			} else if (alTruthy(csaveP) &&
				(alEq(rk, alSym("simd")) || (!(alTruthy(xaAirRaChkPlanHasP(ents, loc, rk)))))) {
				return alCons(alCat("cold-safepoint save missing for vreg ", alCat(alStr(vid), alCat(" reg=", alCat(loc, alCat(" at pos ", alStr(ipos)))))), es)
			} else {
				return es
			}
		}, errs, live)
	}
}

// Removes the vregs of `opnds` from the live set map.
func xaAirRaChkLiveKill(opnds any, live any) any {
	if (opnds == nil) {
		return live
	} else {
		return xaAirRaChkLiveKill(alTail(opnds), alDel(live, alVecRef(alHead(opnds), 1)))
	}
}

// Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
func xaAirRaChkCcCountOpnds(opnds any, m any) any {
	if (opnds == nil) {
		return m
	} else {
		v := alVecRef(alHead(opnds), 1)
		c := alGet(m, v)
		return xaAirRaChkCcCountOpnds(
			alTail(opnds),
			alPut(m, v, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	}
}

// Adds one definition to the count of every vreg in `vids` (block parameters).
func xaAirRaChkCcCountVids(vids any, m any) any {
	if (vids == nil) {
		return m
	} else {
		c := alGet(m, alHead(vids))
		return xaAirRaChkCcCountVids(
			alTail(vids),
			alPut(m, alHead(vids), func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	}
}

// Definition counts of minsts[i..n).
func xaAirRaChkCcCountInsts(minsts any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirRaChkCcCountInsts(
			minsts,
			alWrap((i + 1)),
			n,
			xaAirRaChkCcCountOpnds(alVecRef(alVecRef(minsts, i), 2), m),
		)
	}
}

// Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
// order `ord` (the blocks the allocator numbers).
func xaAirRaChkCcCount(ord any, blks any, m any) any {
	if (ord == nil) {
		return m
	} else {
		blk := alVecRef(blks, alHead(ord))
		return xaAirRaChkCcCount(
			alTail(ord),
			blks,
			xaAirRaChkCcCountInsts(
				alVecRef(blk, 4),
				0,
				alLen(alVecRef(blk, 4)),
				xaAirRaChkCcCountVids(alVecRef(blk, 3), m),
			),
		)
	}
}

// Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
func xaAirRaChkCcSrcInsts(minsts any, i any, n any, cnt any, m any) any {
	if (i >= n) {
		return m
	} else {
		mi := alVecRef(minsts, i)
		defs := alVecRef(mi, 2)
		uses := alVecRef(mi, 1)
		d := func() any { if (pairp(defs) && (alTail(defs) == nil)) { return alVecRef(alHead(defs), 1) }; return nil }()
		u := func() any { if (pairp(uses) && (alTail(uses) == nil)) { return alVecRef(alHead(uses), 1) }; return nil }()
		return xaAirRaChkCcSrcInsts(
			minsts,
			alWrap((i + 1)),
			n,
			cnt,
			func() any {
				if ((!(d == nil)) &&
					(!(u == nil)) &&
					(!(d == u)) &&
					alEqual(alGet(cnt, d), 1) &&
					alEqual(alGet(cnt, u), 1) &&
					alTruthy(xaAirRaCopyOpP(alVecRef(mi, 0)))) {
					return alPut(m, d, u)
				} else {
					return m
				}
			}(),
		)
	}
}

// Direct copy sources over the blocks of `ord`.
func xaAirRaChkCcSrc(ord any, blks any, cnt any, m any) any {
	if (ord == nil) {
		return m
	} else {
		minsts := alVecRef(alVecRef(blks, alHead(ord)), 4)
		return xaAirRaChkCcSrc(alTail(ord), blks, cnt, xaAirRaChkCcSrcInsts(minsts, 0, alLen(minsts), cnt, m))
	}
}

// Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
func xaAirRaChkCcFollow(v0 any, v any, src any, k any) any {
	u := alGet(src, v)
	if (u == nil) {
		return v
	} else if (k <= 0) {
		return v0
	} else {
		return xaAirRaChkCcFollow(v0, u, src, alWrap((k - 1)))
	}
}

// Root map `vid -> root` for every copy in `ds`.
func xaAirRaChkCcRootsLoop(ds any, src any, m any) any {
	if (ds == nil) {
		return m
	} else {
		return xaAirRaChkCcRootsLoop(
			alTail(ds),
			src,
			alPut(m, alHead(ds), xaAirRaChkCcFollow(alHead(ds), alHead(ds), src, 64)),
		)
	}
}

// The checker's copy-class root map of `mfn` over its linear block order `ord`.
func xaAirRaChkCcRoots(mfn any, ord any) any {
	blks := alVecRef(mfn, 3)
	src := xaAirRaChkCcSrc(ord, blks, xaAirRaChkCcCount(ord, blks, map[any]any{}), map[any]any{})
	return xaAirRaChkCcRootsLoop(mapKeys(src), src, map[any]any{})
}

// Copy class of `v` (its root, or itself).
func xaAirRaChkCls(v any, ccm any) any {
	r := alGet(ccm, v)
	if (r == nil) {
		return v
	} else {
		return r
	}
}

// A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
func xaAirRaChkOccFoe(ws any, v any, cls any, live any, dset any, ccm any) any {
	if (ws == nil) {
		return nil
	} else if ((!(alHead(ws) == v)) &&
		alHas(live, alHead(ws)) &&
		(!(alHas(dset, alHead(ws)))) &&
		(!(xaAirRaChkCls(alHead(ws), ccm) == cls))) {
		return alHead(ws)
	} else {
		return xaAirRaChkOccFoe(alTail(ws), v, cls, live, dset, ccm)
	}
}

// Number of live vregs among `ws`.
func xaAirRaChkLiveCount(ws any, live any, k any) any {
	if (ws == nil) {
		return k
	} else if alHas(live, alHead(ws)) {
		return xaAirRaChkLiveCount(alTail(ws), live, alWrap((k + 1)))
	} else {
		return xaAirRaChkLiveCount(alTail(ws), live, k)
	}
}

// Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
// location.
func xaAirRaChkDefInterf(defs any, dset any, live any, occ any, locMap any, ccm any, seen any, ipos any, errs any) any {
	if (defs == nil) {
		return errs
	} else {
		d := alVecRef(alHead(defs), 1)
		loc := alGet(locMap, d)
		w := func() any { if (loc == nil) { return nil }; return xaAirRaChkOccFoe(alGet(occ, loc), d, xaAirRaChkCls(d, ccm), live, dset, ccm) }()
		errs1 := func() any {
			if (loc == nil) {
				return errs
			} else if alHas(seen, loc) {
				return alCons(alCat("interference: two defs share ", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))), errs)
			} else if (!(w == nil)) {
				return alCons(alCat("interference: def of vreg ", alCat(alStr(d), alCat(" overwrites live vreg ", alCat(alStr(w), alCat(" in ", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))))))), errs)
			} else {
				return errs
			}
		}()
		return xaAirRaChkDefInterf(
			alTail(defs),
			dset,
			live,
			occ,
			locMap,
			ccm,
			func() any { if (loc == nil) { return seen }; return alPut(seen, loc, true) }(),
			ipos,
			errs1,
		)
	}
}

// Reports an early-clobber def sharing the location of another vreg the same instruction reads.
func xaAirRaChkEarlyUses(d any, dloc any, uses any, locMap any, ipos any, errs any) any {
	if (uses == nil) {
		return errs
	} else if ((!(alVecRef(alHead(uses), 1) == d)) && alEqual(alGet(locMap, alVecRef(alHead(uses), 1)), dloc)) {
		return xaAirRaChkEarlyUses(
			d,
			dloc,
			alTail(uses),
			locMap,
			ipos,
			alCons(alCat("interference: early-clobber def of vreg ", alCat(alStr(d), alCat(" shares a use location at pos ", alStr(ipos)))), errs),
		)
	} else {
		return xaAirRaChkEarlyUses(d, dloc, alTail(uses), locMap, ipos, errs)
	}
}

// Applies xa-air-ra-chk-early-uses to every early-clobber def.
func xaAirRaChkEarlyInterf(defs any, uses any, locMap any, ipos any, errs any) any {
	if (defs == nil) {
		return errs
	} else {
		return xaAirRaChkEarlyInterf(
			alTail(defs),
			uses,
			locMap,
			ipos,
			func() any {
				if (alEq(alVecRef(alHead(defs), 2), alSym("early")) &&
					(!(alGet(locMap, alVecRef(alHead(defs), 1)) == nil))) {
					return xaAirRaChkEarlyUses(
						alVecRef(alHead(defs), 1),
						alGet(locMap, alVecRef(alHead(defs), 1)),
						uses,
						locMap,
						ipos,
						errs,
					)
				} else {
					return errs
				}
			}(),
		)
	}
}

// Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
func xaAirRaChkOccKill(defs any, occ any, locMap any) any {
	if (defs == nil) {
		return occ
	} else {
		d := alVecRef(alHead(defs), 1)
		loc := alGet(locMap, d)
		ws := func() any { if (loc == nil) { return nil }; return alGet(occ, loc) }()
		return xaAirRaChkOccKill(
			alTail(defs),
			func() any {
				if (ws == nil) {
					return occ
				} else {
					ws1 := xaAirOptLDpBackPreds(ws, d, nil)
					if (ws1 == nil) {
						return alDel(occ, loc)
					} else {
						return alPut(occ, loc, ws1)
					}
				}
			}(),
			locMap,
		)
	}
}

// Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
// copy class; returns `(occ . errs)`.
func xaAirRaChkOccGen(vids any, live any, occ any, locMap any, ccm any, ipos any, errs any) any {
	if (vids == nil) {
		return alCons(occ, errs)
	} else {
		v := alHead(vids)
		loc := alGet(locMap, v)
		if (loc == nil) {
			return xaAirRaChkOccGen(alTail(vids), live, occ, locMap, ccm, ipos, errs)
		} else {
			ws := alGet(occ, loc)
			w := xaAirRaChkOccFoe(ws, v, xaAirRaChkCls(v, ccm), live, map[any]any{}, ccm)
			occ1 := func() any { if alTruthy(xaAirRaInListP(v, ws)) { return occ }; return alPut(occ, loc, alCons(v, ws)) }()
			return xaAirRaChkOccGen(
				alTail(vids),
				live,
				occ1,
				locMap,
				ccm,
				ipos,
				func() any { if (w == nil) { return errs }; return alCons(alCat("interference: live vregs ", alCat(alStr(w), alCat(" and ", alCat(alStr(v), alCat(" share ", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))))))), errs) }(),
			)
		}
	}
}

// Reports block parameters sharing a location with each other or with another vreg live at the block start.
func xaAirRaChkParamInterf(params any, live any, occ any, locMap any, ccm any, seen any, bstart any, errs any) any {
	if (params == nil) {
		return errs
	} else {
		p := alHead(params)
		loc := alGet(locMap, p)
		w := func() any { if (loc == nil) { return nil }; return xaAirRaChkOccFoe(alGet(occ, loc), p, -1, live, map[any]any{}, ccm) }()
		errs1 := func() any {
			if (loc == nil) {
				return errs
			} else if alHas(seen, loc) {
				return alCons(alCat("interference: two block parameters share ", alCat(formatSexp(loc), alCat(" at pos ", alStr(bstart)))), errs)
			} else if (!(w == nil)) {
				return alCons(alCat("interference: block parameter ", alCat(alStr(p), alCat(" overwrites live vreg ", alCat(alStr(w), alCat(" in ", alCat(formatSexp(loc), alCat(" at pos ", alStr(bstart)))))))), errs)
			} else {
				return errs
			}
		}()
		return xaAirRaChkParamInterf(
			alTail(params),
			live,
			occ,
			locMap,
			ccm,
			func() any { if (loc == nil) { return seen }; return alPut(seen, loc, true) }(),
			bstart,
			errs1,
		)
	}
}

// Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
// clobbering instruction via unordered `map-fold` (zero `map-keys` sort), where save plans, scrubs and GC root
// updates assume one vreg per location.
func xaAirRaChkColoc(live any, liveAfter any, occ any, locMap any, ipos any, errs any) any {
	if ((live == nil) || (alLen(live) == 0)) {
		return errs
	} else {
		return alMapFold(func(es any, vid any, _v any) any {
			loc := alGet(locMap, vid)
			if ((!(loc == nil)) && (xaAirRaChkLiveCount(alGet(occ, loc), liveAfter, 0) > 1)) {
				return alCons(alCat("interference: co-located copies live across pos ", alCat(alStr(ipos), alCat(" in ", formatSexp(loc)))), es)
			} else {
				return es
			}
		}, errs, live)
	}
}

// Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
// vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
func xaAirRaChkPlanEnts(ents any, dset any, live any, occ any, vrepM any, seen any, ipos any, errs any) any {
	if (ents == nil) {
		return errs
	} else {
		reg := nth(0, alHead(ents))
		rk := nth(2, alHead(ents))
		ws := alGet(occ, reg)
		w := func() any { if pairp(ws) { return alHead(ws) }; return nil }()
		bad := func() any {
			if alHas(seen, reg) {
				return "register saved twice"
			} else if ((w == nil) || (!(alTail(ws) == nil)) || (!(alHas(live, w))) || alHas(dset, w)) {
				return "saved register holds no single live-across vreg"
			} else if (!(alEq(xaAirRaRepKind(alGet(vrepM, w)), rk))) {
				return "save kind differs from the live vreg's"
			} else {
				return nil
			}
		}()
		return xaAirRaChkPlanEnts(
			alTail(ents),
			dset,
			live,
			occ,
			vrepM,
			alPut(seen, reg, true),
			ipos,
			func() any { if (bad == nil) { return errs }; return alCons(alCat("cold-safepoint plan: ", alCat(bad, alCat(" (", alCat(alStr(reg), alCat(") at pos ", alStr(ipos)))))), errs) }(),
		)
	}
}

// Collects live `val` locations directly from `live` map via O(K) unordered `map-fold` (zero `map-keys` sort).
func xaAirRaChkAeLiveLocsMap(live any, dset any, locMap any, vrepM any) any {
	if ((live == nil) || (alLen(live) == 0)) {
		return map[any]any{}
	} else {
		return alMapFold(func(m any, v any, _val any) any {
			loc := alGet(locMap, v)
			if ((!(loc == nil)) && (!(alHas(dset, v))) && alEq(xaAirRaRepKind(alGet(vrepM, v)), alSym("val"))) {
				return alPut(m, loc, true)
			} else {
				return m
			}
		}, map[any]any{}, live)
	}
}

// Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
// non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
// caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
// save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
// liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
func xaAirRaChkPreciseInsts(minsts any, i any, blkStart any, live any, occ any, locMap any, vrepM any, target any, countedP any, allCaller any, planM any, ccm any, aeM any, abnCtx any, errs any) any {
	if (i < 0) {
		return []any{errs, live, occ, aeM}
	} else {
		mi := alVecRef(minsts, i)
		ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
		fl := alVecRef(mi, 4)
		tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(alVecRef(mi, 0)) }()
		cspP := (!((fl & 256) == 0))
		spP := ((!alTruthy(tcallP)) && (!alTruthy(cspP)) && (!((fl & 1) == 0)))
		callP := ((!alTruthy(tcallP)) && (!alTruthy(cspP)) && (!((fl & 2) == 0)))
		clobs0 := alVecRef(mi, 3)
		clobs := func() any { if (alTruthy(callP) || (alTruthy(spP) && (clobs0 == nil))) { return allCaller }; return clobs0 }()
		defs := alVecRef(mi, 2)
		uses := alVecRef(mi, 1)
		dset := xaAirRaOpndsAddDefs(defs, map[any]any{})
		live1 := xaAirRaChkLiveKill(defs, live)
		specialP := alOr(
			(!(clobs == nil)),
			func() any {
				return alOr(
					spP,
					func() any {
						return alOr(callP, func() any { return alOr(cspP, func() any { return (!((fl & 32) == 0)) }) })
					},
				)
			},
		)
		colocP := alOr(spP, func() any { return alOr(cspP, func() any { return (!((fl & 32) == 0)) }) })
		errs1a := func() any {
			if (!alTruthy(specialP)) {
				return errs
			} else {
				return xaAirRaChkPreciseVids(
					live,
					dset,
					spP,
					callP,
					cspP,
					clobs,
					func() any { if alTruthy(cspP) { return alGet(planM, ipos) }; return nil }(),
					locMap,
					vrepM,
					target,
					countedP,
					ipos,
					errs,
				)
			}
		}()
		errs1 := func() any { if (!alTruthy(colocP)) { return errs1a }; return xaAirRaChkColoc(live, live1, occ, locMap, ipos, errs1a) }()
		errs2 := func() any {
			__th_1 := errs1
			__th_2 := xaAirRaChkDefInterf(defs, dset, live, occ, locMap, ccm, map[any]any{}, ipos, __th_1)
			return xaAirRaChkEarlyInterf(defs, uses, locMap, ipos, __th_2)
		}()
		errs3 := func() any { if alTruthy(cspP) { return xaAirRaChkPlanEnts(alGet(planM, ipos), dset, live, occ, vrepM, map[any]any{}, ipos, errs2) }; return errs2 }()
		aeM1 := func() any {
			if ((fl & 32) == 0) {
				return aeM
			} else {
				return alPut(aeM, ipos, func() any {
					if (!(abnCtx == nil)) {
						return xaAirRaAeExactLiveLocs(
							nth(0, abnCtx),
							nth(1, abnCtx),
							i,
							nth(2, abnCtx),
							nth(3, abnCtx),
							locMap,
							vrepM,
						)
					} else {
						return xaAirRaChkAeLiveLocsMap(live, dset, locMap, vrepM)
					}
				}())
			}
		}()
		live2 := xaAirRaOpndsAddDefs(uses, live1)
		og := xaAirRaChkOccGen(
			xaAirRaLivOpndsVids(uses, nil),
			live2,
			xaAirRaChkOccKill(defs, occ, locMap),
			locMap,
			ccm,
			ipos,
			errs3,
		)
		return xaAirRaChkPreciseInsts(
			minsts,
			alWrap((i - 1)),
			blkStart,
			live2,
			alHead(og),
			locMap,
			vrepM,
			target,
			countedP,
			allCaller,
			planM,
			ccm,
			aeM1,
			abnCtx,
			alTail(og),
		)
	}
}

// Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
// liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
func xaAirRaChkPreciseBlks(ord any, blks any, blkSpans any, liveIn any, liveOut any, cstkIn any, locMap any, vrepM any, target any, countedP any, planM any, ccm any, aeM any, errs any) any {
	if (ord == nil) {
		return alCons(errs, aeM)
	} else {
		bid := alHead(ord)
		bs := alGet(blkSpans, bid)
		blk := alVecRef(blks, bid)
		minsts := alVecRef(blk, 4)
		lo := func() any { if (bid < alLen(liveOut)) { return alVecRef(liveOut, bid) }; return nil }()
		if (bs == nil) {
			return xaAirRaChkPreciseBlks(
				alTail(ord),
				blks,
				blkSpans,
				liveIn,
				liveOut,
				cstkIn,
				locMap,
				vrepM,
				target,
				countedP,
				planM,
				ccm,
				aeM,
				errs,
			)
		} else {
			live0 := xaAirRaWlSetLoop(lo, map[any]any{})
			og := xaAirRaChkOccGen(lo, live0, map[any]any{}, locMap, ccm, alTail(bs), errs)
			abnCtx := func() any { if alTruthy(xaAirRaMblkHasNormSuccsP(blk)) { return []any{blks, bid, liveIn, cstkIn} }; return nil }()
			r := xaAirRaChkPreciseInsts(
				minsts,
				alWrap((alLen(minsts) - 1)),
				alHead(bs),
				live0,
				alHead(og),
				locMap,
				vrepM,
				target,
				countedP,
				xaAirRaTgtAllCaller(target),
				planM,
				ccm,
				aeM,
				abnCtx,
				alTail(og),
			)
			errs1 := xaAirRaChkParamInterf(
				alVecRef(blk, 3),
				alVecRef(r, 1),
				alVecRef(r, 2),
				locMap,
				ccm,
				map[any]any{},
				alHead(bs),
				alVecRef(r, 0),
			)
			return xaAirRaChkPreciseBlks(
				alTail(ord),
				blks,
				blkSpans,
				liveIn,
				liveOut,
				cstkIn,
				locMap,
				vrepM,
				target,
				countedP,
				planM,
				ccm,
				alVecRef(r, 3),
				errs1,
			)
		}
	}
}

// Map each cold-safepoint instruction position in block `minsts` to `t` if GC-capable (bit 1 set) or `nil` if nogc.
func xaAirRaChkCspInsts(minsts any, i any, n any, blkStart any, m any) any {
	if (i >= n) {
		return m
	} else {
		fl := alVecRef(alVecRef(minsts, i), 4)
		return xaAirRaChkCspInsts(
			minsts,
			alWrap((i + 1)),
			n,
			blkStart,
			func() any { if ((fl & 256) == 0) { return m }; return alPut(m, alWrap((blkStart + alWrap((2 * alWrap((i + 1)))))), (!((fl & 1) == 0))) }(),
		)
	}
}

// Build `pos -> gc-capable-p` map over all cold-safepoint instructions of `mfn`.
func xaAirRaChkCspMap(ord any, blks any, blkSpans any, m any) any {
	if (ord == nil) {
		return m
	} else {
		bid := alHead(ord)
		bs := alGet(blkSpans, bid)
		minsts := alVecRef(alVecRef(blks, bid), 4)
		return xaAirRaChkCspMap(
			alTail(ord),
			blks,
			blkSpans,
			func() any { if (bs == nil) { return m }; return xaAirRaChkCspInsts(minsts, 0, alLen(minsts), alHead(bs), m) }(),
		)
	}
}

// True when a cold safepoint at a position of `ps` may GC (`csp-m`, see xa-air-ra-chk-csp-map): it needs a counted
// frame even when the MIR summary (mfn slot 4) misses it; a nogc one (flag 256 alone) does not.
func xaAirRaChkGcCspP(ps any, cspM any) any {
	if (ps == nil) {
		return nil
	} else if alTruthy(alGet(cspM, alHead(ps))) {
		return true
	} else {
		return xaAirRaChkGcCspP(alTail(ps), cspM)
	}
}

// Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
// (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
// two saves of one position, every saved register caller-saved.
func xaAirRaChkSavePlan(plan any, prev any, cspM any, gcFloor any, nGcSlots any, ownedM any, target any, errs any) any {
	if (plan == nil) {
		return errs
	} else {
		ent := alHead(plan)
		pos := alHead(ent)
		gcCapP := alGet(cspM, pos)
		__th_1 := func() any {
			if (pos <= prev) {
				return alCons(alCat("save plan position out of order: ", alStr(pos)), errs)
			} else if (!(alHas(cspM, pos))) {
				return alCons(alCat("save plan position is no cold safepoint: ", alStr(pos)), errs)
			} else {
				return errs
			}
		}()
		__th_2 := xaAirRaChkSaveSlots(
			alTail(ent),
			gcFloor,
			nGcSlots,
			gcCapP,
			ownedM,
			target,
			map[any]any{},
			pos,
			__th_1,
		)
		return xaAirRaChkSavePlan(alTail(plan), pos, cspM, gcFloor, nGcSlots, ownedM, target, __th_2)
	}
}

// Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
func xaAirRaChkSaveSlots(pairs any, gcFloor any, nGcSlots any, gcCapP any, ownedM any, target any, seen any, pos any, errs any) any {
	if (pairs == nil) {
		return errs
	} else {
		reg := nth(0, alHead(pairs))
		sl := nth(1, alHead(pairs))
		rk := nth(2, alHead(pairs))
		bad := func() any {
			if (!(stringp(reg) &&
				(alTruthy(xaAirRaTgtIsScratchP(target, reg)) || alTruthy(xaAirRaTgtIsFpP(target, reg))))) {
				return "saved register not caller-saved"
			} else if alHas(seen, sl) {
				return "shared save slot"
			} else if alHas(ownedM, sl) {
				return "save slot owned by a vreg"
			} else if (alEq(rk, alSym("val")) && (alTruthy(gcCapP) || (nGcSlots > 0))) {
				if (alTruthy(xaAirRaGcSlotP(sl)) && (nth(1, sl) >= gcFloor) && (nth(1, sl) < nGcSlots)) {
					return nil
				} else {
					return "val save outside the GC save area"
				}
			} else if (alTruthy(xaAirRaRawSlotP(sl)) && (nth(1, sl) >= 0)) {
				return nil
			} else {
				return "raw save not in a raw slot"
			}
		}()
		return xaAirRaChkSaveSlots(
			alTail(pairs),
			gcFloor,
			nGcSlots,
			gcCapP,
			ownedM,
			target,
			alPut(seen, sl, true),
			pos,
			func() any { if (bad == nil) { return errs }; return alCons(alCat(bad, alCat(" at pos ", alStr(pos))), errs) }(),
		)
	}
}

// Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
// cover them too.
func xaAirRaChkPlanRawSizes(plan any, m any) any {
	if (plan == nil) {
		return m
	} else {
		return xaAirRaChkPlanRawSizes(alTail(plan), xaAirRaChkPairsRawSizes(alTail(alHead(plan)), m))
	}
}

// Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
func xaAirRaChkPairsRawSizes(pairs any, m any) any {
	if (pairs == nil) {
		return m
	} else if (alTruthy(xaAirRaRawSlotP(nth(1, alHead(pairs)))) &&
		(!(alHas(m, nth(1, nth(1, alHead(pairs))))))) {
		return xaAirRaChkPairsRawSizes(alTail(pairs), alPut(m, nth(1, nth(1, alHead(pairs))), 8))
	} else {
		return xaAirRaChkPairsRawSizes(alTail(pairs), m)
	}
}

// Collects every stack slot location assigned to a vreg.
func xaAirRaChkOwnedSlots(vregs any, i any, n any, locMap any, m any) any {
	if (i >= n) {
		return m
	} else {
		loc := alGet(locMap, alVecRef(alVecRef(vregs, i), 0))
		return xaAirRaChkOwnedSlots(
			vregs,
			alWrap((i + 1)),
			n,
			locMap,
			func() any { if alTruthy(xaAirRaAnySlotP(loc)) { return alPut(m, loc, true) }; return m }(),
		)
	}
}

// One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
func xaAirRaChkGcFloor(vregs any, i any, n any, locMap any, floor any) any {
	if (i >= n) {
		return floor
	} else {
		loc := alGet(locMap, alVecRef(alVecRef(vregs, i), 0))
		return xaAirRaChkGcFloor(
			vregs,
			alWrap((i + 1)),
			n,
			locMap,
			func() any { if (alTruthy(xaAirRaGcSlotP(loc)) && (nth(1, loc) >= floor)) { return alWrap((nth(1, loc) + 1)) }; return floor }(),
		)
	}
}

// Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
// Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
// must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
func xaAirRaCheckResult(mfn any, target any, res any) any {
	pr := xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mfn))
	bid := nth(2, pr)
	if (bid == nil) {
		return xaAirRaCheckResultCore(mfn, target, res, pr)
	} else {
		return []any{nil, []any{alCat("arena-cfg ambiguous region stack at block ", alStr(bid))}}
	}
}

// Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
func xaAirRaCheckResultCore(mfn any, target any, res any, pr any) any {
	order := xaAirRaLinOrder(mfn)
	liv := xaAirRaLiveness(mfn, order, 0)
	errs0 := func() any { if (!(nth(3, liv) == nil)) { return []any{"liveness worklist truncated before fixpoint"} }; return nil }()
	ivinfo := xaAirRaBuildIntervals(mfn, order, nth(0, liv), nth(1, liv))
	ivs := xaAirRaIvinfoIvs(ivinfo)
	clobMap := xaAirRaBuildClobMap(
		target,
		xaAirRaIvinfoSafepoints(ivinfo),
		xaAirRaIvinfoCalls(ivinfo),
		xaAirRaIvinfoClobbers(ivinfo),
	)
	vregs := alVecRef(mfn, 2)
	nv := alLen(vregs)
	locMap := xaAirRaResLocMap(res)
	locVec := xaAirRaResLocVec(res)
	countedP := xaAirRaResCountedP(res)
	nGcSlots := xaAirRaResNGcSlots(res)
	savedRoots := xaAirRaResSavedRoots(res)
	savedRawsave := xaAirRaResSavedRawsave(res)
	savedFpsave := xaAirRaResSavedFpsave(res)
	kRoots := xaListLen(savedRoots)
	savedRootM := xaAirRaChkSavedRootsSet(savedRoots, countedP, map[any]any{})
	savedRawM := xaAirRaWlSetLoop(savedRawsave, map[any]any{})
	savedFpM := xaAirRaWlSetLoop(savedFpsave, map[any]any{})
	rawBytes := xaAirRaResRawBytes(res)
	totBytes := xaAirRaResTotalFrameBytes(res)
	align := xaAirRaTgtStackAlign(target)
	hasCatch := (!(alVecRef(mfn, 5) == nil))
	cspM := xaAirRaChkCspMap(order, alVecRef(mfn, 3), xaAirRaIvinfoBlkSpans(ivinfo), map[any]any{})
	hasSp := alOr(
		(!(alVecRef(mfn, 4) == nil)),
		func() any {
			return alOr(
				(!(xaAirRaIvinfoSafepoints(ivinfo) == nil)),
				func() any {
					return alOr(hasCatch, func() any { return xaAirRaChkGcCspP(mapKeys(cspM), cspM) })
				},
			)
		},
	)
	errs1 := func() any {
		if alTruthy(countedP) {
			return xaAirRaChkSavedRootSlotsOrder(savedRoots, 0, errs0)
		} else if (!(nGcSlots == 0)) {
			return alCons("uncounted frame must have n-gc-slots = 0", errs0)
		} else {
			return errs0
		}
	}()
	errs2 := func() any { if (alTruthy(hasSp) && (!alTruthy(countedP))) { return alCons("safepointing/catch function must have counted frame", errs1) }; return errs1 }()
	errs3 := func() any {
		if alTruthy(hasCatch) {
			__th_1 := errs2
			__th_2 := xaAirRaChkAllPresent(xaAirRaTgtRoot(target), savedRootM, "has-catch root", __th_1)
			__th_3 := xaAirRaChkAllPresent(xaAirRaTgtRawsave(target), savedRawM, "has-catch rawsave", __th_2)
			return xaAirRaChkAllPresent(xaAirRaTgtFpsave(target), savedFpM, "has-catch fpsave", __th_3)
		} else {
			return errs2
		}
	}()
	errs4 := func() any { if ((!vecp(locVec)) || (!(alLen(locVec) == nv))) { return alCons("loc-vec length mismatch", errs3) }; return xaAirRaChkLocVec(vregs, 0, nv, locVec, locMap, errs3) }()
	chk := xaAirRaChkIvsLoop(
		ivs,
		locMap,
		target,
		countedP,
		kRoots,
		nGcSlots,
		savedRootM,
		savedRawM,
		savedFpM,
		clobMap,
		map[any]any{},
		map[any]any{},
		errs4,
	)
	buckets := nth(0, chk)
	rawSizes := xaAirRaChkPlanRawSizes(xaAirRaResSavePlan(res), nth(1, chk))
	errs5 := nth(2, chk)
	rstats := xaAirRaChkSumRawSizes(mapKeys(rawSizes), rawSizes, 0, 0)
	n16 := alHead(rstats)
	n8 := alTail(rstats)
	effAlign := func() any { if (n16 > 0) { return xaAirRaMax2(16, align) }; return align }()
	saveRawBytes := alWrap((8 * alWrap((func() any { if alTruthy(countedP) { return 0 }; return kRoots }() + alWrap((xaListLen(savedRawsave) + xaListLen(savedFpsave)))))))
	reqRaw := xaAirRaAlignUp(
		alWrap((alWrap((16 * n16)) + alWrap((alWrap((8 * n8)) + saveRawBytes)))),
		effAlign,
	)
	hdrGcBytes := func() any { if alTruthy(countedP) { return alWrap((8 * alWrap((1 + nGcSlots)))) }; return 0 }()
	errs6 := func() any { if (!(alMod(rawBytes, effAlign) == 0)) { return alCons(alCat("raw-bytes not aligned to ", alStr(effAlign)), errs5) }; return errs5 }()
	errs7 := func() any { if (rawBytes < reqRaw) { return alCons(alCat("raw-bytes too small: ", alCat(alStr(rawBytes), alCat(" < ", alStr(reqRaw)))), errs6) }; return errs6 }()
	errs8 := func() any { if (totBytes < alWrap((hdrGcBytes + rawBytes))) { return alCons("total-frame-bytes smaller than hdr+gc+raw", errs7) }; return errs7 }()
	errs9 := func() any { if ((align == 16) && (!(alMod(totBytes, 16) == 0))) { return alCons("A64 total frame bytes not 16-byte aligned", errs8) }; return errs8 }()
	errs10 := func() any { if ((align == 16) && alTruthy(countedP) && (!(alMod(hdrGcBytes, 16) == 0))) { return alCons("A64 counted GC area not 16-byte aligned", errs9) }; return errs9 }()
	errs11 := xaAirRaChkAllBuckets(
		mapKeys(buckets),
		buckets,
		xaAirRaChkAdjBlks(alVecRef(mfn, 3), 0, alLen(alVecRef(mfn, 3)), map[any]any{}),
		xaAirRaChkCcRoots(mfn, order),
		errs10,
	)
	errs12 := xaAirRaChkMovesFlags(xaAirRaResMoves(res), xaAirRaIvinfoFlagRanges(ivinfo), errs11)
	errs13 := xaAirRaChkFlagClobs(xaAirRaIvinfoFlagClobs(ivinfo), errs12)
	mvMap := xaAirRaChkIndexMoves(xaAirRaResMoves(res), map[any]any{})
	errs14 := xaAirRaChkConstraintsBlks(
		alVecRef(mfn, 3),
		order,
		xaAirRaIvinfoBlkSpans(ivinfo),
		locMap,
		mvMap,
		errs13,
	)
	errs15 := xaAirRaChkParcopies(xaAirRaResParcopies(res), errs14)
	plan := xaAirRaResSavePlan(res)
	ownedM := xaAirRaChkOwnedSlots(vregs, 0, nv, locMap, map[any]any{})
	gcFloor := xaAirRaChkGcFloor(vregs, 0, nv, locMap, kRoots)
	acfgIdMap := nth(0, pr)
	acfgArenaIn := nth(1, pr)
	acfgCstkIn := nth(3, pr)
	prec := xaAirRaChkPreciseBlks(
		order,
		alVecRef(mfn, 3),
		xaAirRaIvinfoBlkSpans(ivinfo),
		nth(0, liv),
		nth(1, liv),
		acfgCstkIn,
		locMap,
		xaAirRaBuildVrepMap(vregs, 0, nv, map[any]any{}),
		target,
		countedP,
		xaBeLeafUtAlMap(plan, map[any]any{}),
		xaAirRaChkCcRoots(mfn, order),
		map[any]any{},
		errs15,
	)
	errs16a := xaAirRaChkArenaExits(
		xaAirRaIvinfoArenaExits(ivinfo),
		xaAirRaResScrubPlan(res),
		ivs,
		locMap,
		target,
		alTail(prec),
		alHead(prec),
	)
	errs16 := func() any {
		if (alLen(acfgIdMap) == 0) {
			return errs16a
		} else {
			return xaAirRaChkArenaCfgBlks(
				order,
				xaAirRaMfnBlks(mfn),
				alLen(xaAirRaMfnBlks(mfn)),
				acfgIdMap,
				acfgArenaIn,
				acfgCstkIn,
				errs16a,
			)
		}
	}()
	errs18 := xaAirRaChkSavePlan(plan, -1, cspM, gcFloor, nGcSlots, ownedM, target, errs16)
	errs19 := func() any { if alEqual(xaAirRaTgtName(target), "aarch64") { return xaAirRaChkA64CspBlks(alVecRef(mfn, 3), 0, alLen(alVecRef(mfn, 3)), countedP, plan, errs18) }; return errs18 }()
	finalErrs := reverse(errs19)
	return []any{(finalErrs == nil), finalErrs}
}

// AArch64 cold-safepoint kinds (W13-A): every MIR flag-256 instruction of blocks [i, n) is a flag-257 `l.alloc` or a
// clobber-free `call` / `call.u` / `call.rt` that kept its safepoint and call bits (never `call.clo`, `call.ext*`, a
// `nogc` or NHR-demoted call), and a plan holding a GC save slot needs a counted frame.
func xaAirRaChkA64CspBlks(blks any, i any, n any, countedP any, plan any, errs any) any {
	if (i >= n) {
		if ((!alTruthy(countedP)) && alTruthy(xaAirRaChkPlanHasGcP(plan))) {
			return alCons("A64 cold-safepoint save plan holds a GC save slot in an uncounted frame", errs)
		} else {
			return errs
		}
	} else {
		ms := alVecRef(alVecRef(blks, i), 4)
		return xaAirRaChkA64CspBlks(
			blks,
			alWrap((i + 1)),
			n,
			countedP,
			plan,
			xaAirRaChkA64CspInsts(ms, 0, alLen(ms), errs),
		)
	}
}

// Per-instruction body of xa-air-ra-chk-a64-csp-blks over minsts[i, n).
func xaAirRaChkA64CspInsts(ms any, i any, n any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		mi := alVecRef(ms, i)
		op := alVecRef(mi, 0)
		fl := alVecRef(mi, 4)
		bad := ((!((fl & 256) == 0)) &&
			(!(alTruthy(func() any {
				if alEqual(op, "l.alloc") {
					return ((fl & 259) == 257)
				} else {
					return ((alEqual(op, "call") || alEqual(op, "call.u") || alEqual(op, "call.rt")) &&
						((fl & 3) == 3) &&
						(alVecRef(mi, 3) == nil))
				}
			}()))))
		return xaAirRaChkA64CspInsts(
			ms,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(bad) { return alCons(alCat("A64 cold safepoint on an ineligible instruction: ", alStr(op)), errs) }; return errs }(),
		)
	}
}

// True when a save plan `((pos (reg save-loc rk) ...) ...)` uses a GC save slot.
func xaAirRaChkPlanHasGcP(plan any) any {
	if (plan == nil) {
		return nil
	} else if alTruthy(xaAirRaChkEntsHaveGcP(alTail(alHead(plan)))) {
		return true
	} else {
		return xaAirRaChkPlanHasGcP(alTail(plan))
	}
}

// True when one position's save entries use a GC save slot.
func xaAirRaChkEntsHaveGcP(ents any) any {
	if (ents == nil) {
		return nil
	} else if alTruthy(xaAirRaGcSlotP(nth(1, alHead(ents)))) {
		return true
	} else {
		return xaAirRaChkEntsHaveGcP(alTail(ents))
	}
}

// Removes the occupancy entry for `vid` from `occ`.
// local
func xaAirRaOccDropVid(occ any, vid int64, acc any) any {
	if (occ == nil) {
		return reverse(acc)
	} else if (alVecRef(alTail(alTail(alHead(occ))), 0) == vid) {
		return xaRevPrepend(acc, alTail(occ))
	} else {
		return xaAirRaOccDropVid(alTail(occ), vid, alCons(alHead(occ), acc))
	}
}

// True when any vreg in `ps` is currently assigned register name `reg-s` in `loc-map`.
// local
func xaAirRaRecoalHasRegP(ps any, regS any, locMap any) any {
	if (ps == nil) {
		return nil
	} else if alEqual(alGet(locMap, alHead(ps)), regS) {
		return true
	} else {
		return xaAirRaRecoalHasRegP(alTail(ps), regS, locMap)
	}
}

// Looks up total edge weight of register index `r` in `(idx . w)` list `ws` (0 if absent).
// local
func xaAirRaRecoalRegW(ws any, r int64) int64 {
	if (ws == nil) {
		return 0
	} else if (alHead(alHead(ws)) == r) {
		return alTail(alHead(ws))
	} else {
		return xaAirRaRecoalRegW(alTail(ws), r)
	}
}

// Picks the heaviest register `r != cur` from `(idx . w)` list `ws` beating `best-w` that fits `rs` without soft hit.
// local
func xaAirRaRecoalBest(ws any, cur int64, occ any, rs any, softv any, vid int64, best int64, bestW int64) int64 {
	if (ws == nil) {
		return best
	} else {
		r := alHead(alHead(ws))
		w := alTail(alHead(ws))
		if ((!(r == cur)) &&
			(w > bestW) &&
			alTruthy(xaAirRaLxFitsAllP(alVecRef(occ, r), rs)) &&
			((softv == nil) ||
				(alVecRef(softv, r) == nil) ||
				(!(alTruthy(xaAirRaSoftHitP(alVecRef(softv, r), vid, rs)))))) {
			return xaAirRaRecoalBest(alTail(ws), cur, occ, rs, softv, vid, r, w)
		} else {
			return xaAirRaRecoalBest(alTail(ws), cur, occ, rs, softv, vid, best, bestW)
		}
	}
}

// Post-scan weighted edge-copy re-coalescing: moves non-fixed intervals (whose tie hints are unsatisfied and have no
// coalesced tie-child) into an already-used `ein`/`eout` partner register strictly increasing total coalesced edge weight.
func xaAirRaLxRecoalLoop(ivs any, cx any, locMap any, occ any, used int64) any {
	if (ivs == nil) {
		return locMap
	} else {
		iv := alHead(ivs)
		vid := alVecRef(iv, 0)
		ein := xaAirRaIvEin(iv)
		eout := xaAirRaIvEout(iv)
		ecw := func() any { if (alLen(cx) > 14) { return alVecRef(cx, 14) }; return nil }()
		curS := func() any {
			if ((!(ecw == nil)) &&
				((!(ein == nil)) || (!(eout == nil))) &&
				(alVecRef(iv, 2) >= 0) &&
				(alVecRef(iv, 6) == nil) &&
				(xaAirRaIvCroot(iv) == nil)) {
				return alGet(locMap, vid)
			} else {
				return nil
			}
		}()
		t0 := alVecRef(iv, 7)
		t2 := xaAirRaIvTied2(iv)
		if ((!stringp(curS)) ||
			((!(t0 == nil)) && alEqual(alGet(locMap, t0), curS)) ||
			((!(t2 == nil)) && alEqual(alGet(locMap, t2), curS)) ||
			((alLen(cx) > 16) && alTruthy(xaAirRaRecoalHasRegP(alGet(alVecRef(cx, 16), vid), curS, locMap)))) {
			return xaAirRaLxRecoalLoop(alTail(ivs), cx, locMap, occ, used)
		} else {
			code := xaAirRaLxCandCode(iv, alVecRef(cx, 3))
			cur := alGet(alVecRef(cx, 5), curS)
			pmask := alVecRef(cx, 7)
			cmask := func() any {
				if (code == nil) {
					return 0
				} else if ((code == 1) && alHas(alVecRef(cx, 13), xaAirRaIvClass(iv))) {
					return xaAirRaBmAndnot(alVecRef(pmask, 1), alVecRef(pmask, 0))
				} else {
					return alVecRef(pmask, code)
				}
			}()
			elig := func() any { if ((code == nil) || (cur == nil)) { return 0 }; return (xaAirRaBmAndnot(cmask, xaAirRaLxClobMask(iv, cx)) & used) }()
			rs := xaAirRaIvRanges(iv)
			wmask := func() any { if (elig == 0) { return 0 }; return (elig | alWrap(alShl(1, cur))) }()
			ws := func() any {
				if (elig == 0) {
					return nil
				} else {
					return xaAirRaPwAdd(
						eout,
						vid,
						nil,
						locMap,
						alVecRef(cx, 5),
						ecw,
						wmask,
						xaAirRaPwAdd(ein, vid, true, locMap, alVecRef(cx, 5), ecw, wmask, nil),
					)
				}
			}()
			cw := func() any { if (ws == nil) { return 0 }; return xaAirRaRecoalRegW(ws, cur) }()
			r := func() any { if (ws == nil) { return -1 }; return xaAirRaRecoalBest(ws, cur, occ, rs, alVecRef(cx, 11), vid, -1, cw) }()
			if (r < 0) {
				return xaAirRaLxRecoalLoop(alTail(ivs), cx, locMap, occ, used)
			} else {
				occ1 := vecSet(occ, cur, xaAirRaOccDropVid(alVecRef(occ, cur), vid, nil))
				occ2 := vecSet(occ1, r, alCons(alCons(alVecRef(iv, 3), alCons(rs, iv)), alVecRef(occ1, r)))
				return xaAirRaLxRecoalLoop(
					alTail(ivs),
					cx,
					alPut(locMap, vid, alVecRef(alVecRef(cx, 4), r)),
					occ2,
					used,
				)
			}
		}
	}
}

// True when MIR instruction `mi` defines `cv` as a branch-fusible compare, fcmp, or overflow/carry flag.
// local
func xaAirRaFusedCmpDefP(mi any, cv int64) bool {
	op := alVecRef(mi, 0)
	ds := alVecRef(mi, 2)
	if (pairp(ds) && (alTail(ds) == nil) && (alVecRef(alHead(ds), 1) == cv)) {
		return (alEqual(op, "l.ult") ||
			alEqual(op, "l.lt") ||
			alEqual(op, "l.eq") ||
			alEqual(op, "l.ne") ||
			alEqual(op, "l.gt") ||
			alEqual(op, "l.ge") ||
			alEqual(op, "l.le") ||
			alEqual(op, "l.ule") ||
			alEqual(op, "l.ugt") ||
			alEqual(op, "l.uge") ||
			alEqual(op, "l.fcmp"))
	} else if (pairp(ds) && pairp(alTail(ds)) && (alVecRef(alHead(alTail(ds)), 1) == cv)) {
		return (alEqual(op, "l.add.ovf") ||
			alEqual(op, "l.sub.ovf") ||
			alEqual(op, "l.mul.ovf") ||
			alEqual(op, "l.add.c") ||
			alEqual(op, "l.sub.c"))
	} else {
		return nil
	}
}

// Discounts pure-immediate x86-64 `l.add` constants (`uses == nil`, weight <= 450) so live loop values beat remat constants.
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvConstInsts(minsts any, i int64, n int64, wm []int64) []int64 {
	if (i >= n) {
		return wm
	} else {
		mi := alVecRef(minsts, i)
		ds := alVecRef(mi, 2)
		v := func() any {
			if ((alVecRef(mi, 1) == nil) &&
				pairp(ds) &&
				(alTail(ds) == nil) &&
				alEqual(alVecRef(mi, 0), "l.add")) {
				return alVecRef(alHead(ds), 1)
			} else {
				return -1
			}
		}()
		c := func() any { if (numberp(v) && (v >= 0) && (v < alLen(wm))) { return alVecRef(wm, v) }; return 0 }()
		return xaAirRaWvConstInsts(
			minsts,
			alWrap((i + 1)),
			n,
			func() any { if ((c > 0) && (c <= 450)) { return i64VecSet(wm, v, xaAirRaMax2(1, alShr(c, 4))) }; return wm }(),
		)
	}
}

// Zeros spill weight for single-use branch-fused `b1` flags (`cmp/fcmp/ovf + br`) and discounts x86-64 `l.add` constants.
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvPostBlks(ord any, blks any, dv any, x64P any, wm []int64) []int64 {
	if (ord == nil) {
		return wm
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		ms := alVecRef(blk, 4)
		nm := alLen(ms)
		bw := xaAirRaWBlkBw(blk, bid, dv)
		var w1 []int64 = func() any { if alTruthy(x64P) { return xaAirRaWvConstInsts(ms, 0, nm, wm) }; return wm }() // !unique
		tm := func() any { if (nm >= 2) { return alVecRef(ms, alWrap((nm - 1))) }; return nil }()
		tus := func() any { if ((!(tm == nil)) && alEqual(alVecRef(tm, 0), "br")) { return alVecRef(tm, 1) }; return nil }()
		cv := func() any { if (pairp(tus) && (alTail(tus) == nil)) { return alVecRef(alHead(tus), 1) }; return -1 }()
		zeroP := alAnd(
			numberp(cv),
			func() any {
				return alAnd(
					(cv >= 0),
					func() any {
						return alAnd(
							(cv < alLen(w1)),
							func() any {
								return alAnd(
									(alVecRef(w1, cv) == alWrap((bw * 2))),
									func() any {
										return xaAirRaFusedCmpDefP(alVecRef(ms, alWrap((nm - 2))), cv)
									},
								)
							},
						)
					},
				)
			},
		)
		return xaAirRaWvPostBlks(
			alTail(ord),
			blks,
			dv,
			x64P,
			func() any { if alTruthy(zeroP) { return i64VecSet(w1, cv, 0) }; return w1 }(),
		)
	}
}

// Computes target-aware loop-depth spill weights (fused-`b1` zeroing and x86-64 const decay before `pwf_` downweight).
func xaAirRaComputeWeightsImpl(order any, blks any, vregs any, target any) any {
	dv := xaAirRaLoopDepths(order, blks)
	n := func() any { if vecp(vregs) { return xaAirRaWDenseLen(vregs, 0, alLen(vregs), 0) }; return -1 }()
	if (n < 0) {
		return xaAirRaWBlks(order, blks, dv, map[any]any{})
	} else {
		return xaAirRaWvDepriPwf(
			vregs,
			0,
			alLen(vregs),
			xaAirRaWvPostBlks(
				order,
				blks,
				dv,
				((!(target == nil)) && alEqual(xaAirRaTgtName(target), "x86-64")),
				xaAirRaWvBlks(order, blks, dv, i64VecMake(n, 0)),
			),
		)
	}
}

// Signed bit-width `w` (`1..64`) of fixnum `n` (`-2^(w-1) <= n <= 2^(w-1)-1`), or 64 if non-fixnum.
// local
func xaAirU8tSw(n any) any {
	if (!alTruthy(xaAirS3FixnumP(n))) {
		return 64
	} else {
		return xaAirU8tSwL(func() any { if (n < 0) { return alWrap((-1 - n)) }; return n }(), 1)
	}
}

// Bit-counting loop for `xa-air-u8t-sw`.
// local
func xaAirU8tSwL(m any, w any) any {
	if ((m <= 0) || (w >= 64)) {
		return w
	} else {
		return xaAirU8tSwL(alShr(m, 1), alWrap((w + 1)))
	}
}

// Fast O(N) pre-check: bit0=has `(l.zext i64 i8)`, bit1=has `l.shl`, bit2=some block has `>= 6` `(l.loadx (type i8))`.
// local
func xaAirU8tCand(blks any, b any, nb any, vt any, fl any) any {
	if ((b >= nb) || (fl == 7)) {
		return fl
	} else {
		iv := xaAirBlkInsts(alVecRef(blks, b))
		r := xaAirU8tCandIv(iv, 0, alLen(iv), vt, fl, 0)
		return xaAirU8tCand(
			blks,
			alWrap((b + 1)),
			nb,
			vt,
			func() any { if (alTail(r) >= 6) { return (alHead(r) | 4) }; return alHead(r) }(),
		)
	}
}

// Per-block scan for `xa-air-u8t-cand`.
// local
func xaAirU8tCandIv(iv any, i any, n any, vt any, fl any, lc any) any {
	if (i >= n) {
		return alCons(fl, lc)
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		f1 := func() any {
			if (alEqual(op, "l.zext") &&
				pairp(as) &&
				pairp(alTail(as)) &&
				alEqual(alStr(xaAirVOpType(nth(1, as), vt)), "i8")) {
				return (fl | 1)
			} else if alEqual(op, "l.shl") {
				return (fl | 2)
			} else {
				return fl
			}
		}()
		lc1 := func() any { if (alEqual(op, "l.loadx") && pairp(as) && alEqual(alStr(xaAirVOpArg1(alHead(as))), "i8")) { return alWrap((lc + 1)) }; return lc }()
		return xaAirU8tCandIv(iv, alWrap((i + 1)), n, vt, f1, lc1)
	}
}

// Raw signed bit-width of operand `o` from `sw-m` or immediate, defaulting to 64.
// local
func xaAirU8tRsw(o any, swM any) any {
	if alEq(xaAirVOpTag(o), alSym("imm-i")) {
		return xaAirU8tSw(xaAirVOpArg1(o))
	} else if alEq(xaAirVOpTag(o), alSym("var")) {
		w := alGet(swM, xaAirVOpArg1(o))
		if (w == nil) {
			return 64
		} else {
			return w
		}
	} else {
		return 64
	}
}

// Resolve operand `o` as untagged `(uvar v)` or `(imm-i (c>>3))` when proven `sw <= 58`, else nil.
// local
func xaAirU8tUop(o any, uswM any) any {
	if alEq(xaAirVOpTag(o), alSym("var")) {
		w := alGet(uswM, xaAirVOpArg1(o))
		if ((!(w == nil)) && (w <= 58)) {
			return alCons([]any{alSym("uvar"), xaAirVOpArg1(o)}, w)
		} else {
			return nil
		}
	} else if alEq(xaAirVOpTag(o), alSym("imm-i")) {
		c := xaAirVOpArg1(o)
		if (alTruthy(xaAirS3FixnumP(c)) && ((c & 7) == 0)) {
			w := xaAirU8tSw(alShr(c, 3))
			if (w <= 58) {
				return alCons([]any{alSym("imm-i"), alShr(c, 3)}, w)
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when `attrs` contains only `k0`/`k1` `"fix"` metadata (safe to strip when untagging `l.cmp`).
// local
func xaAirU8tCmpAttrsOkP(attrs any) any {
	if (attrs == nil) {
		return true
	} else if (pairp(alHead(attrs)) &&
		(alEqual(alStr(alHead(alHead(attrs))), "k0") || alEqual(alStr(alHead(alHead(attrs))), "k1")) &&
		alEqual(alTail(alHead(attrs)), "fix")) {
		return xaAirU8tCmpAttrsOkP(alTail(attrs))
	} else {
		return nil
	}
}

// Match one single-result `i64` instruction as a tagged `u8-vec-ref` fixnum tree (`usw <= 58`): returns `(ut . usw)` or nil.
// local
func xaAirU8tMatch(op any, as any, swM any, uswM any, sarM any) any {
	n := xaListLen(as)
	if (alEqual(op, "l.shl") &&
		(n == 2) &&
		alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
		alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, as))))) {
		x := xaAirVOpArg1(nth(0, as))
		k := xaAirVOpArg1(nth(1, as))
		ux := alGet(uswM, x)
		sx := alGet(sarM, x)
		wx := xaAirU8tRsw(nth(0, as), swM)
		if ((ux == nil) && (k == 3) && (wx <= 58)) {
			return alCons([]any{alSym("leaf"), x}, wx)
		} else if ((!(ux == nil)) && (k >= 1) && (k <= 24) && (alWrap((ux + k)) <= 58)) {
			return alCons([]any{alSym("shl-u"), x, k}, alWrap((ux + k)))
		} else if (pairp(sx) &&
			(alTail(sx) == 3) &&
			(k >= 4) &&
			(k <= 24) &&
			alHas(uswM, alHead(sx)) &&
			(alWrap((alGet(uswM, alHead(sx)) + alWrap((k - 3)))) <= 58)) {
			return alCons([]any{alSym("shl-u"), alHead(sx), alWrap((k - 3))}, alWrap((alGet(uswM, alHead(sx)) + alWrap((k - 3)))))
		} else if ((ux == nil) && (k >= 4) && (k <= 24) && (alWrap((wx + alWrap((k - 3)))) <= 58)) {
			return alCons([]any{alSym("shl-r"), x, alWrap((k - 3))}, alWrap((wx + alWrap((k - 3)))))
		} else {
			return nil
		}
	} else if (alEqual(op, "l.mul") && (n == 2)) {
		a0 := nth(0, as)
		a1 := nth(1, as)
		t0 := xaAirVOpTag(a0)
		t1 := xaAirVOpTag(a1)
		vo := func() any {
			if (alEq(t0, alSym("var")) && alEq(t1, alSym("imm-i"))) {
				return a0
			} else if (alEq(t1, alSym("var")) && alEq(t0, alSym("imm-i"))) {
				return a1
			} else {
				return nil
			}
		}()
		co := func() any {
			if (alEq(t0, alSym("var")) && alEq(t1, alSym("imm-i"))) {
				return a1
			} else if (alEq(t1, alSym("var")) && alEq(t0, alSym("imm-i"))) {
				return a0
			} else {
				return nil
			}
		}()
		if ((!(vo == nil)) && alTruthy(xaAirS3FixnumP(xaAirVOpArg1(co)))) {
			v := xaAirVOpArg1(vo)
			c := xaAirVOpArg1(co)
			uv := alGet(uswM, v)
			wv := xaAirU8tRsw(vo, swM)
			if ((!(uv == nil)) && (alWrap((uv + xaAirU8tSw(c))) <= 58)) {
				return alCons([]any{alSym("mul-u"), v, c}, alWrap((uv + xaAirU8tSw(c))))
			} else if ((uv == nil) && ((c & 7) == 0) && (alWrap((wv + xaAirU8tSw(alShr(c, 3)))) <= 58)) {
				return alCons([]any{alSym("mul-r"), v, alShr(c, 3)}, alWrap((wv + xaAirU8tSw(alShr(c, 3)))))
			} else {
				return nil
			}
		} else if (alEq(t0, alSym("var")) && alEq(t1, alSym("var"))) {
			v0 := xaAirVOpArg1(a0)
			v1 := xaAirVOpArg1(a1)
			u0 := alGet(uswM, v0)
			u1 := alGet(uswM, v1)
			w0 := xaAirU8tRsw(a0, swM)
			w1 := xaAirU8tRsw(a1, swM)
			if ((!(u0 == nil)) && (u1 == nil) && (alWrap((u0 + w1)) <= 58)) {
				return alCons([]any{alSym("mul-ur"), v0, v1}, alWrap((u0 + w1)))
			} else if ((!(u1 == nil)) && (u0 == nil) && (alWrap((u1 + w0)) <= 58)) {
				return alCons([]any{alSym("mul-ur"), v1, v0}, alWrap((u1 + w0)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(op, "l.and") &&
		(n == 2) &&
		alTruthy(func() any {
			sv := func() any {
				if (alEq(xaAirVOpTag(nth(0, as)), alSym("var")) && alEqual(nth(1, as), []any{alSym("imm-i"), -8})) {
					return xaAirVOpArg1(nth(0, as))
				} else if (alEq(xaAirVOpTag(nth(1, as)), alSym("var")) && alEqual(nth(0, as), []any{alSym("imm-i"), -8})) {
					return xaAirVOpArg1(nth(1, as))
				} else {
					return nil
				}
			}()
			return ((!(sv == nil)) && pairp(alGet(sarM, sv)) && alHas(uswM, alHead(alGet(sarM, sv))))
		}())) {
		se := alGet(sarM, func() any { if alEq(xaAirVOpTag(nth(0, as)), alSym("var")) { return xaAirVOpArg1(nth(0, as)) }; return xaAirVOpArg1(nth(1, as)) }())
		return alCons([]any{alSym("sar-u"), alHead(se), alTail(se)}, xaAirRaMax2(1, alWrap((alGet(uswM, alHead(se)) - alTail(se)))))
	} else if ((alEqual(op, "l.add") ||
			alEqual(op, "l.sub") ||
			alEqual(op, "l.and") ||
			alEqual(op, "l.or") ||
			alEqual(op, "l.xor")) &&
		(n == 2)) {
		u0 := xaAirU8tUop(nth(0, as), uswM)
		u1 := xaAirU8tUop(nth(1, as), uswM)
		if ((!(u0 == nil)) && (!(u1 == nil))) {
			nw := alWrap((xaAirRaMax2(alTail(u0), alTail(u1)) + func() any { if (alEqual(op, "l.add") || alEqual(op, "l.sub")) { return 1 }; return 0 }()))
			if (nw <= 58) {
				return alCons([]any{alSym("bin"), op, alHead(u0), alHead(u1)}, nw)
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(op, "l.select") && (n == 3)) {
		u1 := xaAirU8tUop(nth(1, as), uswM)
		u2 := xaAirU8tUop(nth(2, as), uswM)
		if ((!(u1 == nil)) && (!(u2 == nil))) {
			return alCons([]any{alSym("sel"), nth(0, as), alHead(u1), alHead(u2)}, xaAirRaMax2(alTail(u1), alTail(u2)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Forward RPO scan of `i8` narrow-load bit-widths (`sw-m`) and pure untaggable fixnum trees (`ut-m`/`usw-m`), tracking key lists in scan order.
// local
func xaAirU8tScanIv(iv any, i any, n any, vt any, swM any, utM any, uswM any, sarM any, uks any, sks any) any {
	if (i >= n) {
		return []any{swM, utM, uswM, sarM, uks, sks}
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		if (!(pairp(ds) && (alTail(ds) == nil) && alEqual(alStr(xaAirVParamType(alHead(ds))), "i64"))) {
			return xaAirU8tScanIv(iv, alWrap((i + 1)), n, vt, swM, utM, uswM, sarM, uks, sks)
		} else {
			d := xaAirVDstName(alHead(ds))
			w := func() any {
				if (alEqual(op, "l.zext") &&
					pairp(alTail(as)) &&
					alEqual(alStr(xaAirVOpType(nth(1, as), vt)), "i8")) {
					return 9
				} else if (alEqual(op, "l.sext") &&
					pairp(alTail(as)) &&
					alEqual(alStr(xaAirVOpType(nth(1, as), vt)), "i8")) {
					return 8
				} else if ((alEqual(op, "l.add") || alEqual(op, "l.sub")) && (xaListLen(as) == 2)) {
					return xaAirRaMin2(
						64,
						alWrap((xaAirRaMax2(xaAirU8tRsw(nth(0, as), swM), xaAirU8tRsw(nth(1, as), swM)) + 1)),
					)
				} else if (alEqual(op, "l.mul") && (xaListLen(as) == 2)) {
					return xaAirRaMin2(64, alWrap((xaAirU8tRsw(nth(0, as), swM) + xaAirU8tRsw(nth(1, as), swM))))
				} else if (alEqual(op, "l.sar") &&
					(xaListLen(as) == 2) &&
					alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
					alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, as)))) &&
					(xaAirVOpArg1(nth(1, as)) >= 1) &&
					(xaAirVOpArg1(nth(1, as)) <= 63)) {
					return xaAirRaMax2(1, alWrap((xaAirU8tRsw(nth(0, as), swM) - xaAirVOpArg1(nth(1, as)))))
				} else {
					return 64
				}
			}()
			sw1 := func() any { if (w < 64) { return alPut(swM, d, w) }; return swM }()
			plainP := ((xaAirInstFacts(ins) == nil) && (xaAirInstAttrs(ins) == nil))
			sarHit := alAnd(
				plainP,
				func() any {
					return alAnd(
						alEqual(op, "l.sar"),
						func() any {
							return alAnd(
								(xaListLen(as) == 2),
								func() any {
									return alAnd(
										alEq(xaAirVOpTag(nth(0, as)), alSym("var")),
										func() any {
											return alAnd(
												alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")),
												func() any {
													return alAnd(
														xaAirS3FixnumP(xaAirVOpArg1(nth(1, as))),
														func() any {
															return ((xaAirVOpArg1(nth(1, as)) >= 1) &&
																(xaAirVOpArg1(nth(1, as)) <= 57) &&
																alHas(uswM, xaAirVOpArg1(nth(0, as))))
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
			sar1 := func() any { if alTruthy(sarHit) { return alPut(sarM, d, alCons(xaAirVOpArg1(nth(0, as)), xaAirVOpArg1(nth(1, as)))) }; return sarM }()
			sks1 := func() any { if alTruthy(sarHit) { return alCons(d, sks) }; return sks }()
			mu := func() any { if alTruthy(plainP) { return xaAirU8tMatch(op, as, sw1, uswM, sar1) }; return nil }()
			return xaAirU8tScanIv(
				iv,
				alWrap((i + 1)),
				n,
				vt,
				sw1,
				func() any { if (mu == nil) { return utM }; return alPut(utM, d, alHead(mu)) }(),
				func() any { if (mu == nil) { return uswM }; return alPut(uswM, d, alTail(mu)) }(),
				sar1,
				func() any { if (mu == nil) { return uks }; return alCons(d, uks) }(),
				sks1,
			)
		}
	}
}

// Run `xa-air-u8t-scan-iv` across blocks in RPO order.
// local
func xaAirU8tScanRpo(rpo any, blks any, vt any, st any) any {
	if (rpo == nil) {
		return st
	} else {
		iv := xaAirBlkInsts(alVecRef(blks, alHead(rpo)))
		return xaAirU8tScanRpo(
			alTail(rpo),
			blks,
			vt,
			xaAirU8tScanIv(
				iv,
				0,
				alLen(iv),
				vt,
				nth(0, st),
				nth(1, st),
				nth(2, st),
				nth(3, st),
				nth(4, st),
				nth(5, st),
			),
		)
	}
}

// Mark escaping tagged uses in `esc-m` for operand list `ops`.
// local
func xaAirU8tEscOps(ops any, utM any, sarM any, escM any) any {
	if (ops == nil) {
		return escM
	} else {
		o := alHead(ops)
		tg := xaAirVOpTag(o)
		if alEq(tg, alSym("var")) {
			v := xaAirVOpArg1(o)
			return xaAirU8tEscOps(
				alTail(ops),
				utM,
				sarM,
				func() any { if (alHas(utM, v) || alHas(sarM, v)) { return alPut(escM, v, true) }; return escM }(),
			)
		} else if alEq(tg, alSym("blk-ref")) {
			return xaAirU8tEscOps(xaAppendFast(xaAirVOpArg2(o), alTail(ops)), utM, sarM, escM)
		} else if alEq(tg, alSym("sw-arm")) {
			return xaAirU8tEscOps(alCons(xaAirVOpArg2(o), alTail(ops)), utM, sarM, escM)
		} else {
			return xaAirU8tEscOps(alTail(ops), utM, sarM, escM)
		}
	}
}

// Collect escaping tagged uses (`esc-m`), untagged-consumed keys (`uu-m`), and sink count (`sc`) across all blocks.
// local
func xaAirU8tEsc(blks any, b any, nb any, utM any, uswM any, sarM any, escM any, uuM any, sc any) any {
	if (b >= nb) {
		return []any{escM, uuM, sc}
	} else {
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		r := xaAirU8tEscIv(iv, 0, alLen(iv), utM, uswM, sarM, escM, uuM, sc)
		e1 := func() any { if (tm == nil) { return nth(0, r) }; return xaAirU8tEscOps(xaAirTermArgs(tm), utM, sarM, nth(0, r)) }()
		return xaAirU8tEsc(blks, alWrap((b + 1)), nb, utM, uswM, sarM, e1, nth(1, r), nth(2, r))
	}
}

// Per-block escape/use scan for `xa-air-u8t-esc`.
// local
func xaAirU8tEscIv(iv any, i any, n any, utM any, uswM any, sarM any, escM any, uuM any, sc any) any {
	if (i >= n) {
		return []any{escM, uuM, sc}
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		d := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		if ((!(d == nil)) && alHas(utM, d)) {
			u := alGet(utM, d)
			tg := alHead(u)
			e0 := func() any { if alEq(tg, alSym("sel")) { return xaAirU8tEscOps([]any{nth(1, u)}, utM, sarM, escM) }; return escM }()
			rv := func() any {
				if (alEq(tg, alSym("leaf")) || alEq(tg, alSym("shl-r")) || alEq(tg, alSym("mul-r"))) {
					return nth(1, u)
				} else if alEq(tg, alSym("mul-ur")) {
					return nth(2, u)
				} else {
					return nil
				}
			}()
			e1 := func() any { if ((!(rv == nil)) && (alHas(utM, rv) || alHas(sarM, rv))) { return alPut(e0, rv, true) }; return e0 }()
			u1 := func() any {
				if (alEq(tg, alSym("shl-u")) ||
					alEq(tg, alSym("mul-u")) ||
					alEq(tg, alSym("mul-ur")) ||
					alEq(tg, alSym("sar-u"))) {
					return alPut(uuM, nth(1, u), true)
				} else if (alEq(tg, alSym("bin")) || alEq(tg, alSym("sel"))) {
					a := nth(2, u)
					b := nth(3, u)
					ua := func() any { if alEq(alHead(a), alSym("uvar")) { return alPut(uuM, nth(1, a), true) }; return uuM }()
					if alEq(alHead(b), alSym("uvar")) {
						return alPut(ua, nth(1, b), true)
					} else {
						return ua
					}
				} else {
					return uuM
				}
			}()
			return xaAirU8tEscIv(
				iv,
				alWrap((i + 1)),
				n,
				utM,
				uswM,
				sarM,
				e1,
				u1,
				func() any { if alEq(tg, alSym("sar-u")) { return alWrap((sc + 1)) }; return sc }(),
			)
		} else if (alEqual(op, "l.sar") &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, as)))) &&
			alHas(uswM, xaAirVOpArg1(nth(0, as)))) {
			k := xaAirVOpArg1(nth(1, as))
			vn := xaAirVOpArg1(nth(0, as))
			if ((k >= 3) && (k <= 60) && (xaAirInstFacts(ins) == nil) && (xaAirInstAttrs(ins) == nil)) {
				return xaAirU8tEscIv(
					iv,
					alWrap((i + 1)),
					n,
					utM,
					uswM,
					sarM,
					escM,
					alPut(uuM, vn, true),
					alWrap((sc + 1)),
				)
			} else if ((!(d == nil)) && alHas(sarM, d) && (k < 3)) {
				return xaAirU8tEscIv(iv, alWrap((i + 1)), n, utM, uswM, sarM, escM, uuM, sc)
			} else {
				return xaAirU8tEscIv(
					iv,
					alWrap((i + 1)),
					n,
					utM,
					uswM,
					sarM,
					xaAirU8tEscOps(as, utM, sarM, escM),
					uuM,
					sc,
				)
			}
		} else if (alTruthy(xaAirS3CmpOpP(op)) &&
			(xaListLen(as) == 2) &&
			(!(d == nil)) &&
			(xaAirInstFacts(ins) == nil) &&
			alTruthy(xaAirU8tCmpAttrsOkP(xaAirInstAttrs(ins))) &&
			(!(xaAirU8tUop(nth(0, as), uswM) == nil)) &&
			(!(xaAirU8tUop(nth(1, as), uswM) == nil))) {
			u0 := alHead(xaAirU8tUop(nth(0, as), uswM))
			u1 := alHead(xaAirU8tUop(nth(1, as), uswM))
			ua := func() any { if alEq(alHead(u0), alSym("uvar")) { return alPut(uuM, nth(1, u0), true) }; return uuM }()
			ub := func() any { if alEq(alHead(u1), alSym("uvar")) { return alPut(ua, nth(1, u1), true) }; return ua }()
			return xaAirU8tEscIv(iv, alWrap((i + 1)), n, utM, uswM, sarM, escM, ub, alWrap((sc + 1)))
		} else {
			return xaAirU8tEscIv(
				iv,
				alWrap((i + 1)),
				n,
				utM,
				uswM,
				sarM,
				xaAirU8tEscOps(as, utM, sarM, escM),
				uuM,
				sc,
			)
		}
	}
}

// Find next free `_u8u_<k>` name starting at `k`, returning `(name . next-k)` in amortized O(1).
// local
func xaAirU8tFresh(k any, vt any, taken any) any {
	nm := alCat("_u8u_", alStr(k))
	if (alHas(vt, nm) || alHas(taken, nm)) {
		return xaAirU8tFresh(alWrap((k + 1)), vt, taken)
	} else {
		return alCons(nm, alWrap((k + 1)))
	}
}

// Allocate untagged SSA names (`'leaf x -> x`) while pruning escaped single-op `shl-r`/`mul-r` nodes with zero untagged uses.
// local
func xaAirU8tPrep(ks any, utM any, uswM any, escM any, uuM any, vt any, taken any, unm any, dl any, nxt any) any {
	if (ks == nil) {
		return []any{utM, uswM, unm, dl}
	} else {
		v := alHead(ks)
		u := alGet(utM, v)
		tg := alHead(u)
		if (alHas(escM, v) && (!(alHas(uuM, v))) && (alEq(tg, alSym("shl-r")) || alEq(tg, alSym("mul-r")))) {
			return xaAirU8tPrep(alTail(ks), alDel(utM, v), alDel(uswM, v), escM, uuM, vt, taken, unm, dl, nxt)
		} else if alEq(tg, alSym("leaf")) {
			return xaAirU8tPrep(
				alTail(ks),
				utM,
				uswM,
				escM,
				uuM,
				vt,
				taken,
				alPut(unm, v, nth(1, u)),
				func() any { if alHas(escM, v) { return dl }; return alWrap((dl + 1)) }(),
				nxt,
			)
		} else {
			fr := xaAirU8tFresh(nxt, vt, taken)
			return xaAirU8tPrep(
				alTail(ks),
				utM,
				uswM,
				escM,
				uuM,
				vt,
				alPut(taken, alHead(fr), true),
				alPut(unm, v, alHead(fr)),
				dl,
				alTail(fr),
			)
		}
	}
}

// Rewrite instructions of one block using untagged `unm` for `u8-vec-ref` fixnum trees.
// local
func xaAirU8tRwIv(iv any, i any, n any, utM any, uswM any, escM any, unm any, subM any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return iv }(),
			subM,
			chg,
		}
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		d := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		if ((!(d == nil)) && alHas(utM, d)) {
			u := alGet(utM, d)
			tg := alHead(u)
			if alEq(tg, alSym("leaf")) {
				return xaAirU8tRwIv(
					iv,
					alWrap((i + 1)),
					n,
					utM,
					uswM,
					escM,
					unm,
					subM,
					func() any { if alHas(escM, d) { return alCons(ins, acc) }; return acc }(),
					alOr(chg, func() any { return (!(alHas(escM, d))) }),
				)
			} else {
				nm := alGet(unm, d)
				src := xaAirInstSrc(ins)
				t2 := func() any { if (alEq(tg, alSym("bin")) || alEq(tg, alSym("sel"))) { return func() any { if alEq(alHead(nth(2, u)), alSym("uvar")) { return []any{alSym("var"), alGet(unm, nth(1, nth(2, u)))} }; return nth(2, u) }() }; return nil }()
				t3 := func() any { if (alEq(tg, alSym("bin")) || alEq(tg, alSym("sel"))) { return func() any { if alEq(alHead(nth(3, u)), alSym("uvar")) { return []any{alSym("var"), alGet(unm, nth(1, nth(3, u)))} }; return nth(3, u) }() }; return nil }()
				ui := func() any {
					if alEq(tg, alSym("shl-r")) {
						return xaAirMkInst(
							[]any{[]any{nm, "i64"}},
							"l.shl",
							[]any{[]any{alSym("var"), nth(1, u)}, []any{alSym("imm-i"), nth(2, u)}},
							nil,
							src,
							nil,
						)
					} else if alEq(tg, alSym("shl-u")) {
						return xaAirMkInst(
							[]any{[]any{nm, "i64"}},
							"l.shl",
							[]any{[]any{alSym("var"), alGet(unm, nth(1, u))}, []any{alSym("imm-i"), nth(2, u)}},
							nil,
							src,
							nil,
						)
					} else if alEq(tg, alSym("mul-r")) {
						return xaAirMkInst(
							[]any{[]any{nm, "i64"}},
							"l.mul",
							[]any{[]any{alSym("var"), nth(1, u)}, []any{alSym("imm-i"), nth(2, u)}},
							nil,
							src,
							nil,
						)
					} else if alEq(tg, alSym("mul-u")) {
						return xaAirMkInst(
							[]any{[]any{nm, "i64"}},
							"l.mul",
							[]any{[]any{alSym("var"), alGet(unm, nth(1, u))}, []any{alSym("imm-i"), nth(2, u)}},
							nil,
							src,
							nil,
						)
					} else if alEq(tg, alSym("mul-ur")) {
						return xaAirMkInst(
							[]any{[]any{nm, "i64"}},
							"l.mul",
							[]any{[]any{alSym("var"), alGet(unm, nth(1, u))}, []any{alSym("var"), nth(2, u)}},
							nil,
							src,
							nil,
						)
					} else if alEq(tg, alSym("sar-u")) {
						return xaAirMkInst(
							[]any{[]any{nm, "i64"}},
							"l.sar",
							[]any{[]any{alSym("var"), alGet(unm, nth(1, u))}, []any{alSym("imm-i"), nth(2, u)}},
							nil,
							src,
							nil,
						)
					} else if alEq(tg, alSym("bin")) {
						return xaAirMkInst([]any{[]any{nm, "i64"}}, nth(1, u), []any{t2, t3}, nil, src, nil)
					} else {
						return xaAirMkInst([]any{[]any{nm, "i64"}}, "l.select", []any{nth(1, u), t2, t3}, nil, src, nil)
					}
				}()
				a1 := func() any {
					if alHas(escM, d) {
						return alCons(xaAirMkInst(
							ds,
							"l.shl",
							[]any{[]any{alSym("var"), nm}, []any{alSym("imm-i"), 3}},
							nil,
							src,
							nil,
						), alCons(ui, acc))
					} else {
						return alCons(ui, acc)
					}
				}()
				return xaAirU8tRwIv(iv, alWrap((i + 1)), n, utM, uswM, escM, unm, subM, a1, true)
			}
		} else if (alEqual(op, "l.sar") &&
			(!(d == nil)) &&
			(xaAirInstFacts(ins) == nil) &&
			(xaAirInstAttrs(ins) == nil) &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, as)))) &&
			alHas(utM, xaAirVOpArg1(nth(0, as))) &&
			(xaAirVOpArg1(nth(1, as)) >= 3) &&
			(xaAirVOpArg1(nth(1, as)) <= 60)) {
			uv := alGet(unm, xaAirVOpArg1(nth(0, as)))
			k := xaAirVOpArg1(nth(1, as))
			if (k == 3) {
				return xaAirU8tRwIv(
					iv,
					alWrap((i + 1)),
					n,
					utM,
					uswM,
					escM,
					unm,
					alPut(subM, d, []any{alSym("var"), uv}),
					acc,
					true,
				)
			} else {
				return xaAirU8tRwIv(
					iv,
					alWrap((i + 1)),
					n,
					utM,
					uswM,
					escM,
					unm,
					subM,
					alCons(xaAirMkInst(
						ds,
						"l.sar",
						[]any{[]any{alSym("var"), uv}, []any{alSym("imm-i"), alWrap((k - 3))}},
						nil,
						xaAirInstSrc(ins),
						nil,
					), acc),
					true,
				)
			}
		} else if (alTruthy(xaAirS3CmpOpP(op)) &&
			(!(d == nil)) &&
			(xaAirInstFacts(ins) == nil) &&
			alTruthy(xaAirU8tCmpAttrsOkP(xaAirInstAttrs(ins))) &&
			(xaListLen(as) == 2)) {
			u0 := xaAirU8tUop(nth(0, as), uswM)
			u1 := xaAirU8tUop(nth(1, as), uswM)
			if ((!(u0 == nil)) &&
				(!(u1 == nil)) &&
				(alEq(alHead(alHead(u0)), alSym("uvar")) || alEq(alHead(alHead(u1)), alSym("uvar")))) {
				r0 := func() any { if alEq(alHead(alHead(u0)), alSym("uvar")) { return []any{alSym("var"), alGet(unm, nth(1, alHead(u0)))} }; return alHead(u0) }()
				r1 := func() any { if alEq(alHead(alHead(u1)), alSym("uvar")) { return []any{alSym("var"), alGet(unm, nth(1, alHead(u1)))} }; return alHead(u1) }()
				return xaAirU8tRwIv(
					iv,
					alWrap((i + 1)),
					n,
					utM,
					uswM,
					escM,
					unm,
					subM,
					alCons(xaAirMkInst(ds, op, []any{r0, r1}, nil, xaAirInstSrc(ins), nil), acc),
					true,
				)
			} else {
				return xaAirU8tRwIv(iv, alWrap((i + 1)), n, utM, uswM, escM, unm, subM, alCons(ins, acc), chg)
			}
		} else {
			return xaAirU8tRwIv(iv, alWrap((i + 1)), n, utM, uswM, escM, unm, subM, alCons(ins, acc), chg)
		}
	}
}

// Rewrite all blocks for `xa-air-opt-u8-tree-unbox-fn`.
// local
func xaAirU8tRwBlks(blks any, b any, nb any, utM any, uswM any, escM any, unm any, subM any, acc any, chg any) any {
	if (b >= nb) {
		return []any{xaAirListToVec(reverse(acc)), subM, chg}
	} else {
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		r := xaAirU8tRwIv(iv, 0, alLen(iv), utM, uswM, escM, unm, subM, nil, nil)
		nbk := func() any {
			if alTruthy(nth(2, r)) {
				return xaAirMkBlk(
					b,
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					nth(0, r),
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
				)
			} else {
				return blk
			}
		}()
		return xaAirU8tRwBlks(
			blks,
			alWrap((b + 1)),
			nb,
			utM,
			uswM,
			escM,
			unm,
			nth(1, r),
			alCons(nbk, acc),
			alOr(chg, func() any { return nth(2, r) }),
		)
	}
}

// Propagate escaping intermediate `sar < 3` uses back to their source in `esc-m`.
// local
func xaAirU8tSarEsc(ks any, sarM any, escM any) any {
	if (ks == nil) {
		return escM
	} else {
		se := alGet(sarM, alHead(ks))
		return xaAirU8tSarEsc(
			alTail(ks),
			sarM,
			func() any { if (alHas(escM, alHead(ks)) && (alTail(se) < 3)) { return alPut(escM, alHead(se), true) }; return escM }(),
		)
	}
}

// Pure-segment predicate for intra-block `i8` `l.loadx` live-range shrinking.
// local
func xaAirU8tPureP(ins any) any {
	return alAnd(
		(xaAirInstAttrs(ins) == nil),
		func() any {
			return alAnd(
				(xaAirInstFacts(ins) == nil),
				func() any {
					return xaSetHas(
						alStr(xaAirInstOp(ins)),
						" l.loadx l.zext l.sext l.trunc l.add l.sub l.mul l.and l.or l.xor l.shl l.shr l.sar l.neg l.not l.select l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge ",
					)
				},
			)
		},
	)
}

// Sink plain `(l.loadx (type i8) ...)` (+ single-use `(l.zext (type i64) ...)`) before first use in wide pure segments (`>= 6` `i8` loads).
// local
func xaAirU8tSinkIv(iv any, i any, n any, usesM any, acc any, chg any) any {
	if (i >= n) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return iv }(), chg)
	} else {
		hi := xaAirU8tSegEnd(iv, i, n, 0)
		if (alHead(hi) == i) {
			return xaAirU8tSinkIv(iv, alWrap((i + 1)), n, usesM, alCons(alVecRef(iv, i), acc), chg)
		} else if (alTail(hi) < 6) {
			return xaAirU8tSinkIv(
				iv,
				alHead(hi),
				n,
				usesM,
				xaAirU8tEmitSeg(iv, i, alHead(hi), map[any]any{}, map[any]any{}, acc),
				chg,
			)
		} else {
			fm := xaAirU8tFpos(iv, i, alHead(hi), map[any]any{})
			pl := xaAirU8tPlan(iv, i, alHead(hi), fm, usesM, map[any]any{}, map[any]any{}, nil)
			return xaAirU8tSinkIv(
				iv,
				alHead(hi),
				n,
				usesM,
				xaAirU8tEmitSeg(
					iv,
					i,
					alHead(hi),
					func() any { if alTruthy(nth(2, pl)) { return nth(0, pl) }; return map[any]any{} }(),
					func() any { if alTruthy(nth(2, pl)) { return nth(1, pl) }; return map[any]any{} }(),
					acc,
				),
				alOr(chg, func() any { return nth(2, pl) }),
			)
		}
	}
}

// Scan contiguous pure segment starting at `j`, returning `(end-idx . i8-loadx-count)`.
// local
func xaAirU8tSegEnd(iv any, j any, n any, lc any) any {
	if ((j >= n) || (!(alTruthy(xaAirU8tPureP(alVecRef(iv, j)))))) {
		return alCons(j, lc)
	} else {
		ins := alVecRef(iv, j)
		as := xaAirInstArgs(ins)
		isI8 := (alEqual(alStr(xaAirInstOp(ins)), "l.loadx") &&
			pairp(as) &&
			alEqual(alStr(xaAirVOpArg1(alHead(as))), "i8"))
		return xaAirU8tSegEnd(
			iv,
			alWrap((j + 1)),
			n,
			func() any { if alTruthy(isI8) { return alWrap((lc + 1)) }; return lc }(),
		)
	}
}

// Record first-use index in `iv[i..hi)` for every variable operand.
// local
func xaAirU8tFpos(iv any, i any, hi any, fm any) any {
	if (i >= hi) {
		return fm
	} else {
		return xaAirU8tFpos(iv, alWrap((i + 1)), hi, xaAirU8tFposOps(xaAirInstArgs(alVecRef(iv, i)), i, fm))
	}
}

// Helper for `xa-air-u8t-fpos`.
// local
func xaAirU8tFposOps(ops any, pos any, fm any) any {
	if (ops == nil) {
		return fm
	} else {
		o := alHead(ops)
		return xaAirU8tFposOps(
			alTail(ops),
			pos,
			func() any { if (alEq(xaAirVOpTag(o), alSym("var")) && (!(alHas(fm, xaAirVOpArg1(o))))) { return alPut(fm, xaAirVOpArg1(o), pos) }; return fm }(),
		)
	}
}

// Plan forward sinking of plain `i8` `l.loadx` (+ single-use `l.zext i64`) units inside `iv[k..hi)`.
// local
func xaAirU8tPlan(iv any, k any, hi any, fm any, usesM any, dm any, im any, chg any) any {
	if (k >= hi) {
		return []any{dm, im, chg}
	} else {
		ins := alVecRef(iv, k)
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		ok := (alEqual(alStr(xaAirInstOp(ins)), "l.loadx") &&
			pairp(ds) &&
			(alTail(ds) == nil) &&
			pairp(as) &&
			alEqual(alStr(xaAirVOpArg1(alHead(as))), "i8"))
		if (!alTruthy(ok)) {
			return xaAirU8tPlan(iv, alWrap((k + 1)), hi, fm, usesM, dm, im, chg)
		} else {
			b := xaAirVDstName(alHead(ds))
			nx := func() any { if (alWrap((k + 1)) < hi) { return alVecRef(iv, alWrap((k + 1))) }; return nil }()
			pp := ((!(nx == nil)) &&
				alEqual(alGet(usesM, b), 1) &&
				alEqual(alStr(xaAirInstOp(nx)), "l.zext") &&
				pairp(xaAirInstDsts(nx)) &&
				(alTail(xaAirInstDsts(nx)) == nil) &&
				alEqual(alStr(xaAirVParamType(alHead(xaAirInstDsts(nx)))), "i64") &&
				(xaListLen(xaAirInstArgs(nx)) == 2) &&
				alEq(xaAirVOpTag(nth(1, xaAirInstArgs(nx))), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(nx))), b))
			v := func() any { if alTruthy(pp) { return xaAirVDstName(alHead(xaAirInstDsts(nx))) }; return b }()
			ek := func() any { if alTruthy(pp) { return alWrap((k + 2)) }; return alWrap((k + 1)) }()
			pos := alGet(fm, v)
			if ((!(pos == nil)) && (pos > ek)) {
				return xaAirU8tPlan(
					iv,
					ek,
					hi,
					fm,
					usesM,
					func() any { if alTruthy(pp) { return alPut(alPut(dm, k, true), alWrap((k + 1)), true) }; return alPut(dm, k, true) }(),
					alPut(im, pos, alCons(func() any { if alTruthy(pp) { return []any{ins, nx} }; return []any{ins} }(), alGet(im, pos))),
					true,
				)
			} else {
				return xaAirU8tPlan(iv, ek, hi, fm, usesM, dm, im, chg)
			}
		}
	}
}

// Materialize pure segment `iv[k..hi)` inserting sunk units before their first uses.
// local
func xaAirU8tEmitSeg(iv any, k any, hi any, dm any, im any, acc any) any {
	if (k >= hi) {
		return acc
	} else {
		a1 := func() any { if alHas(im, k) { return xaAirU8tPushU(reverse(alGet(im, k)), acc) }; return acc }()
		a2 := func() any { if alHas(dm, k) { return a1 }; return alCons(alVecRef(iv, k), a1) }()
		return xaAirU8tEmitSeg(iv, alWrap((k + 1)), hi, dm, im, a2)
	}
}

// Push sunk load units onto reversed instruction accumulator `acc`.
// local
func xaAirU8tPushU(us any, acc any) any {
	if (us == nil) {
		return acc
	} else {
		u := alHead(us)
		return xaAirU8tPushU(
			alTail(us),
			func() any { if pairp(alTail(u)) { return alCons(nth(1, u), alCons(nth(0, u), acc)) }; return alCons(nth(0, u), acc) }(),
		)
	}
}

// Apply `xa-air-u8t-sink-iv` across blocks `b..nb-1`.
// local
func xaAirU8tSinkBlks(blks any, b any, nb any, usesM any, acc any, chg any) any {
	if (b >= nb) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return blks }(), chg)
	} else {
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		r := func() any { if (alLen(iv) >= 8) { return xaAirU8tSinkIv(iv, 0, alLen(iv), usesM, nil, nil) }; return alCons(iv, nil) }()
		nbk := func() any {
			if alTruthy(alTail(r)) {
				return xaAirMkBlk(
					b,
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					alHead(r),
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
				)
			} else {
				return blk
			}
		}()
		return xaAirU8tSinkBlks(
			blks,
			alWrap((b + 1)),
			nb,
			usesM,
			alCons(nbk, acc),
			alOr(chg, func() any { return alTail(r) }),
		)
	}
}

// `-O2` AIR-L pass eliminating dual untagged+tagged spills on wide `u8-vec-ref` (`i8`) pure fixnum arithmetic trees.
func xaAirOptU8TreeUnboxFn(fn any) any {
	if (!alTruthy(xaAirOptLoopEnabledP(fn))) {
		return fn
	} else {
		blks := xaAirFnBlocks(fn)
		nb := alLen(blks)
		vt := xaAirFnValtbl(fn)
		fl := xaAirU8tCand(blks, 0, nb, vt, 0)
		if (fl == 0) {
			return fn
		} else {
			f1 := func() any {
				if (!((fl & 3) == 3)) {
					return fn
				} else {
					pri := func() any { if (nb <= 1) { return []any{map[any]any{}, []any{0}, alPut(map[any]any{}, 0, 0)} }; return xaAirOptBlksPri(blks, xaAirFnBlkidx(fn)) }()
					sc := xaAirU8tScanRpo(
						nth(1, pri),
						blks,
						vt,
						[]any{map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}, nil, nil},
					)
					ut0 := nth(1, sc)
					usw0 := nth(2, sc)
					sarm := nth(3, sc)
					uks := reverse(nth(4, sc))
					sks := nth(5, sc)
					if (alLen(ut0) < 2) {
						return fn
					} else {
						er := xaAirU8tEsc(blks, 0, nb, ut0, usw0, sarm, map[any]any{}, map[any]any{}, 0)
						em := xaAirU8tSarEsc(sks, sarm, nth(0, er))
						pr := xaAirU8tPrep(uks, ut0, usw0, em, nth(1, er), vt, map[any]any{}, map[any]any{}, 0, 0)
						if ((nth(3, pr) == 0) && (nth(2, er) == 0)) {
							return fn
						} else {
							rr := xaAirU8tRwBlks(blks, 0, nb, nth(0, pr), nth(1, pr), em, nth(2, pr), map[any]any{}, nil, nil)
							if (!(alTruthy(nth(2, rr)))) {
								return fn
							} else {
								b1 := nth(0, rr)
								sm := nth(1, rr)
								b2 := func() any { if (alLen(sm) == 0) { return b1 }; return xaAirOptApplySubstBlks(b1, 0, nb, sm, nil) }()
								return xaAirOptDceFn(xaAirOptRebuildFn(fn, b2))
							}
						}
					}
				}
			}()
			b1 := xaAirFnBlocks(f1)
			nb1 := alLen(b1)
			if ((fl & 4) == 0) {
				return f1
			} else {
				sr := xaAirU8tSinkBlks(b1, 0, nb1, xaAirOptCountUsesBlks(b1, 0, nb1, map[any]any{}), nil, nil)
				if (!alTruthy(alTail(sr))) {
					return f1
				} else {
					return xaAirOptRebuildFn(f1, alHead(sr))
				}
			}
		}
	}
}

// Intern load descriptor `ld = (base . off)` into `srcs` (cap 2), returning `(idx . srcs1)` or nil.
// local
func xaAirOptLvU8mSrc(ld any, srcs any) any {
	if (pairp(srcs) && alEqual(ld, nth(0, srcs))) {
		return alCons(0, srcs)
	} else if (pairp(srcs) && pairp(alTail(srcs)) && alEqual(ld, nth(1, srcs))) {
		return alCons(1, srcs)
	} else if (xaListLen(srcs) >= 2) {
		return nil
	} else {
		return alCons(xaListLen(srcs), xaAppendFast(srcs, []any{ld}))
	}
}

// Scan header parameters `hps` and latch arguments `las` in lockstep O(P), matching 1..5 `u8-vec` accumulators over 1..2 sources.
// local
func xaAirOptLvU8mParams(hps any, las any, k any, cnt any, lp any, iv any, fx_2 any, srcs any, items any) any {
	if ((hps == nil) || (las == nil)) {
		if ((cnt > 0) && pairp(srcs)) {
			return []any{srcs, reverse(items)}
		} else {
			return nil
		}
	} else {
		p := alHead(hps)
		pn := nth(0, p)
		pty := nth(1, p)
		la := alHead(las)
		if ((k == alVecRef(iv, 0)) || alEqual(la, []any{alSym("var"), pn})) {
			return xaAirOptLvU8mParams(alTail(hps), alTail(las), alWrap((k + 1)), cnt, lp, iv, fx_2, srcs, items)
		} else if (cnt >= 5) {
			return nil
		} else {
			aval := alEqual(pty, "val")
			w := func() any {
				if (alTruthy(aval) && alEqual(xaAirOptLoopDefOp(la, fx_2), "l.fix.word")) {
					return alHead(xaAirOptLoopDefArgs(la, fx_2))
				} else if alEqual(pty, "i64") {
					return la
				} else {
					return nil
				}
			}()
			wa := func() any { if ((!(w == nil)) && alEqual(xaAirOptLoopDefOp(w, fx_2), "l.add")) { return xaAirOptLoopDefArgs(w, fx_2) }; return nil }()
			eop := func() any {
				if ((!(wa == nil)) &&
					(xaListLen(wa) == 2) &&
					((!alTruthy(aval)) || alTruthy(xaAirOptLoopFixParamP(pn, lp, fx_2)))) {
					if alTruthy(xaAirOptLoopXP(nth(0, wa), pn, aval, fx_2)) {
						return nth(1, wa)
					} else if alTruthy(xaAirOptLoopXP(nth(1, wa), pn, aval, fx_2)) {
						return nth(0, wa)
					} else {
						return nil
					}
				} else {
					return nil
				}
			}()
			sl := func() any { if (eop == nil) { return nil }; return xaAirOptLvU8ZextOff(eop, aval, lp, iv, fx_2) }()
			mp := func() any {
				if ((!(eop == nil)) && (sl == nil)) {
					op := xaAirOptLoopDefOp(eop, fx_2)
					as := xaAirOptLoopDefArgs(eop, fx_2)
					unw := func() any {
						if (alTruthy(aval) &&
							alEqual(op, "l.shl") &&
							(xaListLen(as) == 2) &&
							alEqual(xaAirOptLoopImm(nth(1, as)), 3)) {
							return nth(0, as)
						} else {
							return nil
						}
					}()
					mop := func() any { if (unw == nil) { return op }; return xaAirOptLoopDefOp(unw, fx_2) }()
					mas := func() any { if (unw == nil) { return as }; return xaAirOptLoopDefArgs(unw, fx_2) }()
					tm := alAnd(aval, func() any { return (unw == nil) })
					if (!(alEqual(mop, "l.mul") && (xaListLen(mas) == 2))) {
						return nil
					} else {
						a0 := xaAirOptLvU8ZextOff(nth(0, mas), nil, lp, iv, fx_2)
						b0 := func() any { if (a0 == nil) { return nil }; return xaAirOptLvU8ZextOff(nth(1, mas), tm, lp, iv, fx_2) }()
						a1 := func() any { if (alTruthy(tm) && ((a0 == nil) || (b0 == nil))) { return xaAirOptLvU8ZextOff(nth(0, mas), true, lp, iv, fx_2) }; return nil }()
						b1 := func() any { if (a1 == nil) { return nil }; return xaAirOptLvU8ZextOff(nth(1, mas), nil, lp, iv, fx_2) }()
						if ((!(a0 == nil)) && (!(b0 == nil))) {
							return alCons(a0, b0)
						} else if ((!(a1 == nil)) && (!(b1 == nil))) {
							return alCons(a1, b1)
						} else {
							return nil
						}
					}
				} else {
					return nil
				}
			}()
			if (!(sl == nil)) {
				r := xaAirOptLvU8mSrc(sl, srcs)
				if (r == nil) {
					return nil
				} else {
					return xaAirOptLvU8mParams(
						alTail(hps),
						alTail(las),
						alWrap((k + 1)),
						alWrap((cnt + 1)),
						lp,
						iv,
						fx_2,
						alTail(r),
						alCons([]any{
							func() any { if (alHead(r) == 0) { return alSym("sum0") }; return alSym("sum1") }(),
							k,
							aval,
						}, items),
					)
				}
			} else if (!(mp == nil)) {
				r0 := xaAirOptLvU8mSrc(alHead(mp), srcs)
				r1 := func() any { if (r0 == nil) { return nil }; return xaAirOptLvU8mSrc(alTail(mp), alTail(r0)) }()
				if (r1 == nil) {
					return nil
				} else {
					kd := func() any {
						if ((alHead(r0) == 0) && (alHead(r1) == 0)) {
							return alSym("p00")
						} else if ((alHead(r0) == 1) && (alHead(r1) == 1)) {
							return alSym("p11")
						} else {
							return alSym("p01")
						}
					}()
					return xaAirOptLvU8mParams(
						alTail(hps),
						alTail(las),
						alWrap((k + 1)),
						alWrap((cnt + 1)),
						lp,
						iv,
						fx_2,
						alTail(r1),
						alCons([]any{kd, k, aval}, items),
					)
				}
			} else {
				return nil
			}
		}
	}
}

// Allocate `(vec i32 4)` param names for active bits `0..4` of `mask` (`bit0=s0, bit1=s1, bit2=p00, bit3=p11, bit4=p01`).
// local
func xaAirOptLvU8mEps(mask any, bit any, vty any, pfx any, fx_2 any, taken any, sm any, eps any) any {
	if (bit >= 5) {
		return []any{sm, reverse(eps), taken}
	} else if ((mask & alWrap(alShl(1, bit))) == 0) {
		return xaAirOptLvU8mEps(mask, alWrap((bit + 1)), vty, pfx, fx_2, taken, sm, eps)
	} else {
		vn := xaAirOptLicmFresh(alCat(pfx, alStr(bit)), "_", 0, alVecRef(fx_2, 2), taken)
		return xaAirOptLvU8mEps(
			mask,
			alWrap((bit + 1)),
			vty,
			pfx,
			fx_2,
			alPut(taken, vn, true),
			alPut(sm, bit, vn),
			alCons([]any{vn, vty}, eps),
		)
	}
}

// Emit active `v.sdot` updates (`bit = 0..4`) in `vbody`: returns `(new-vars . ms)`.
// local
func xaAirOptLvU8mDots(mask any, bit any, sm any, xa any, xb any, v1 any, vty any, ms any, fx_2 any, acc any) any {
	if (bit >= 5) {
		return alCons(reverse(acc), ms)
	} else if ((mask & alWrap(alShl(1, bit))) == 0) {
		return xaAirOptLvU8mDots(mask, alWrap((bit + 1)), sm, xa, xb, v1, vty, ms, fx_2, acc)
	} else {
		a := func() any { if ((bit == 0) || (bit == 2) || (bit == 4)) { return xa }; return xb }()
		b := func() any {
			if ((bit == 0) || (bit == 1)) {
				return v1
			} else if (bit == 2) {
				return xa
			} else {
				return xb
			}
		}()
		nd := xaAirOptLoopEmit(
			ms,
			"lv_ud",
			vty,
			"v.sdot",
			[]any{[]any{alSym("var"), alGet(sm, bit)}, a, b},
			fx_2,
		)
		return xaAirOptLvU8mDots(
			mask,
			alWrap((bit + 1)),
			sm,
			xa,
			xb,
			v1,
			vty,
			alTail(nd),
			fx_2,
			alCons(alHead(nd), acc),
		)
	}
}

// Horizontally reduce active `(vec i32 4)` exit params `0..4` into `rmap` (`bit -> i64`).
// local
func xaAirOptLvU8mRed(mask any, bit any, esm any, ms any, fx_2 any, rm any) any {
	if (bit >= 5) {
		return alCons(rm, ms)
	} else if ((mask & alWrap(alShl(1, bit))) == 0) {
		return xaAirOptLvU8mRed(mask, alWrap((bit + 1)), esm, ms, fx_2, rm)
	} else {
		r := xaAirOptLvRed4I32([]any{alSym("var"), alGet(esm, bit)}, "l.add", ms, fx_2)
		return xaAirOptLvU8mRed(mask, alWrap((bit + 1)), esm, alTail(r), fx_2, alPut(rm, bit, alHead(r)))
	}
}

// Apply centered-byte (`x = x'+128`) bias correction and fold each user accumulator into `hvs`.
// local
func xaAirOptLvU8mFold(items any, rm any, n128 any, n16k any, hvs any, ms any, fx_2 any) any {
	if (items == nil) {
		return alCons(hvs, ms)
	} else {
		it := alHead(items)
		kd := nth(0, it)
		aidx := nth(1, it)
		aval := nth(2, it)
		dr := func() any {
			if (alEq(kd, alSym("sum0")) || alEq(kd, alSym("sum1"))) {
				return xaAirOptLoopEmit(
					ms,
					"lv_s",
					"i64",
					"l.add",
					[]any{alGet(rm, func() any { if alEq(kd, alSym("sum0")) { return 0 }; return 1 }()), n128},
					fx_2,
				)
			} else if (alEq(kd, alSym("p00")) || alEq(kd, alSym("p11"))) {
				si := func() any { if alEq(kd, alSym("p00")) { return 0 }; return 1 }()
				pi := func() any { if alEq(kd, alSym("p00")) { return 2 }; return 3 }()
				b := xaAirOptLoopEmit(
					ms,
					"lv_b",
					"i64",
					"l.shl",
					[]any{alGet(rm, si), []any{alSym("imm-i"), 8}},
					fx_2,
				)
				t1 := xaAirOptLoopEmit(alTail(b), "lv_t", "i64", "l.add", []any{alGet(rm, pi), alHead(b)}, fx_2)
				return xaAirOptLoopEmit(alTail(t1), "lv_p", "i64", "l.add", []any{alHead(t1), n16k}, fx_2)
			} else {
				ss := xaAirOptLoopEmit(ms, "lv_ss", "i64", "l.add", []any{alGet(rm, 0), alGet(rm, 1)}, fx_2)
				b := xaAirOptLoopEmit(
					alTail(ss),
					"lv_b",
					"i64",
					"l.shl",
					[]any{alHead(ss), []any{alSym("imm-i"), 7}},
					fx_2,
				)
				t1 := xaAirOptLoopEmit(alTail(b), "lv_t", "i64", "l.add", []any{alGet(rm, 4), alHead(b)}, fx_2)
				return xaAirOptLoopEmit(alTail(t1), "lv_p", "i64", "l.add", []any{alHead(t1), n16k}, fx_2)
			}
		}()
		comb := xaAirOptLvAddAcc(alHead(dr), nth(aidx, hvs), aval, alTail(dr), fx_2)
		return xaAirOptLvU8mFold(
			alTail(items),
			rm,
			n128,
			n16k,
			xaAirOptLFmmPut(hvs, aidx, alHead(comb), 0, nil),
			alTail(comb),
			fx_2,
		)
	}
}

// Compute 5-bit vector-accumulator mask across matched reduction items.
// local
func xaAirOptLvU8mMask(items any, m any) any {
	if (items == nil) {
		return m
	} else {
		kd := nth(0, alHead(items))
		return xaAirOptLvU8mMask(
			alTail(items),
			(m | func() any {
				if alEq(kd, alSym("sum0")) {
					return 1
				} else if alEq(kd, alSym("sum1")) {
					return 2
				} else if alEq(kd, alSym("p00")) {
					return 5
				} else if alEq(kd, alSym("p11")) {
					return 10
				} else {
					return 19
				}
			}()),
		)
	}
}

// Build strip-mined chunk header, 16-wide `v.sdot` body, and chunk exit blocks for multi-acc `u8-vec` reduction.
// local
func xaAirOptLvU8mBlocks(lp any, iv any, fx_2 any, items any, mask any, ta any, tb any, sameOff any, vb any, v1 any, vz any, limV any, vchNm any, vhNm any, vbNm any, veNm any, tk1 any) any {
	pval := alVecRef(iv, 2)
	vbty := []any{alSym("vec"), "i8", 16}
	vty := []any{alSym("vec"), "i32", 4}
	hps := xaAirBlkParams(alVecRef(alVecRef(fx_2, 0), alVecRef(lp, 0)))
	ep := xaAirOptLvU8mEps(mask, 0, vty, "lv_va", fx_2, tk1, map[any]any{}, nil)
	rc := xaAirOptLoopNameVals(hps, fx_2, map[any]any{}, nth(2, ep))
	cps := xaAirOptLoopRenParams(hps, alHead(rc), nil)
	cvs := xaAirSroaParamVars(cps, nil)
	msc0 := xaAirOptLoopMs(alTail(rc))
	iv0 := func() any { if alTruthy(pval) { return xaAirOptLoopEmit(msc0, "lv_c0", "i64", "l.val.bits", []any{nth(alVecRef(iv, 0), cvs)}, fx_2) }; return alCons(nth(alVecRef(iv, 0), cvs), msc0) }()
	rem := xaAirOptLoopEmit(alTail(iv0), "lv_rm", "i64", "l.sub", []any{limV, alHead(iv0)}, fx_2)
	msp := []any{alSym("imm-i"), func() any { if alTruthy(pval) { return 4194048 }; return 524256 }()}
	cc := xaAirOptLoopEmit(alTail(rem), "lv_cp", "b1", "l.gt", []any{alHead(rem), msp}, fx_2)
	sp := xaAirOptLoopEmit(
		alTail(cc),
		"lv_sp",
		"i64",
		"l.select",
		[]any{alHead(cc), msp, alHead(rem)},
		fx_2,
	)
	cl := xaAirOptLoopEmit(alTail(sp), "lv_cl", "i64", "l.add", []any{alHead(iv0), alHead(sp)}, fx_2)
	chBlk := xaAirMkBlk(
		-1,
		vchNm,
		cps,
		xaAirListToVec(reverse(alVecRef(alTail(cl), 0))),
		xaAirOptLoopJump([]any{alSym("blk-ref"), vhNm, append(cvs, xaAirOptHMkbs(xaListLen(nth(1, ep)), vz, nil))}),
		[]any{"loop-header"},
	)
	vh := xaAirOptLvMkVhdr(lp, iv, fx_2, alHead(cl), nth(1, ep), vbNm, veNm, alVecRef(alTail(cl), 1))
	vhBlk := xaAirMkBlk(
		-1,
		vhNm,
		xaAirBlkParams(nth(0, vh)),
		xaAirBlkInsts(nth(0, vh)),
		xaAirBlkTerm(nth(0, vh)),
		xaAirBlkAttrs(nth(0, vh)),
	)
	msb0 := xaAirOptLoopMs(nth(5, vh))
	xv := nth(4, vh)
	u := func() any { if alTruthy(pval) { return xaAirOptLoopEmit(msb0, "lv_vu", "i64", "l.sar", []any{xv, []any{alSym("imm-i"), 3}}, fx_2) }; return alCons(xv, msb0) }()
	oa := xaAirOptLoopEmit(
		alTail(u),
		"lv_oa",
		"i64",
		"l.add",
		[]any{
			alHead(u),
			func() any { if (nth(1, ta) == nil) { return []any{alSym("imm-i"), 11} }; return nth(1, ta) }(),
		},
		fx_2,
	)
	la := xaAirOptLoopEmit(
		alTail(oa),
		"lv_la",
		vbty,
		"v.load",
		[]any{[]any{alSym("imm-type"), vbty}, nth(0, ta), alHead(oa)},
		fx_2,
	)
	xa := xaAirOptLoopEmit(alTail(la), "lv_xa", vbty, "v.xor", []any{alHead(la), vb}, fx_2)
	xb := func() any {
		if (tb == nil) {
			return alCons(nil, alTail(xa))
		} else {
			ob := func() any {
				if alTruthy(sameOff) {
					return alCons(alHead(oa), alTail(xa))
				} else {
					return xaAirOptLoopEmit(
						alTail(xa),
						"lv_ob",
						"i64",
						"l.add",
						[]any{
							alHead(u),
							func() any { if (nth(1, tb) == nil) { return []any{alSym("imm-i"), 11} }; return nth(1, tb) }(),
						},
						fx_2,
					)
				}
			}()
			lb := xaAirOptLoopEmit(
				alTail(ob),
				"lv_lb",
				vbty,
				"v.load",
				[]any{[]any{alSym("imm-type"), vbty}, nth(0, tb), alHead(ob)},
				fx_2,
			)
			return xaAirOptLoopEmit(alTail(lb), "lv_xb", vbty, "v.xor", []any{alHead(lb), vb}, fx_2)
		}
	}()
	ds := xaAirOptLvU8mDots(mask, 0, nth(0, ep), alHead(xa), alHead(xb), v1, vty, alTail(xb), fx_2, nil)
	in := xaAirOptLvStepIv(xv, iv, 16, alTail(ds), fx_2)
	vbBlk := xaAirMkBlk(
		-1,
		vbNm,
		nil,
		xaAirListToVec(reverse(alVecRef(alTail(in), 0))),
		xaAirOptLoopJump(
			[]any{
				alSym("blk-ref"),
				vhNm,
				append(xaAirOptLFmmPut(nth(2, vh), alVecRef(iv, 0), alHead(in), 0, nil), alHead(ds)),
			},
		),
		nil,
	)
	re := xaAirOptLoopNameVals(hps, fx_2, map[any]any{}, alVecRef(alTail(in), 1))
	eps0 := xaAirOptLoopRenParams(hps, alHead(re), nil)
	hvs := xaAirSroaParamVars(eps0, nil)
	epe := xaAirOptLvU8mEps(mask, 0, vty, "lv_ea", fx_2, alTail(re), map[any]any{}, nil)
	mse0 := xaAirOptLoopMs(nth(2, epe))
	xve := func() any { if alTruthy(pval) { return xaAirOptLoopEmit(mse0, "lv_xe", "i64", "l.val.bits", []any{nth(alVecRef(iv, 0), hvs)}, fx_2) }; return alCons(nth(alVecRef(iv, 0), hvs), mse0) }()
	dx := xaAirOptLoopEmit(alTail(xve), "lv_dx", "i64", "l.sub", []any{alHead(xve), alHead(iv0)}, fx_2)
	nch := func() any {
		if alTruthy(pval) {
			return xaAirOptLoopEmit(
				alTail(dx),
				"lv_nc",
				"i64",
				"l.sar",
				[]any{alHead(dx), []any{alSym("imm-i"), 3}},
				fx_2,
			)
		} else {
			return dx
		}
	}()
	n128 := func() any {
		if (!((mask & 3) == 0)) {
			return xaAirOptLoopEmit(
				alTail(nch),
				"lv_n7",
				"i64",
				"l.shl",
				[]any{alHead(nch), []any{alSym("imm-i"), 7}},
				fx_2,
			)
		} else {
			return alCons(nil, alTail(nch))
		}
	}()
	n16k := func() any {
		if (!((mask & 28) == 0)) {
			return xaAirOptLoopEmit(
				alTail(n128),
				"lv_n14",
				"i64",
				"l.shl",
				[]any{alHead(nch), []any{alSym("imm-i"), 14}},
				fx_2,
			)
		} else {
			return alCons(nil, alTail(n128))
		}
	}()
	rr := xaAirOptLvU8mRed(mask, 0, nth(0, epe), alTail(n16k), fx_2, map[any]any{})
	fr := xaAirOptLvU8mFold(items, alHead(rr), alHead(n128), alHead(n16k), hvs, alTail(rr), fx_2)
	mr := xaAirOptLoopEmit(alTail(fr), "lv_mr", "b1", "l.le", []any{alHead(xve), limV}, fx_2)
	veBlk := xaAirMkBlk(
		-1,
		veNm,
		append(eps0, nth(1, epe)),
		xaAirListToVec(reverse(alVecRef(alTail(mr), 0))),
		xaAirMkTerm(
			"br",
			[]any{
				alHead(mr),
				[]any{alSym("blk-ref"), vchNm, alHead(fr)},
				[]any{alSym("blk-ref"), alVecRef(lp, 5), alHead(fr)},
			},
			nil,
			nil,
		),
		nil,
	)
	return []any{chBlk, vhBlk, vbBlk, veBlk}
}

// Try 16-wide `v.sdot` vectorization of 1..5 unsigned `u8-vec` sum/square/dot accumulators over 1..2 sources.
func xaAirOptLvTryU8Mred(fn any, fx_2 any, lp any, iv any) any {
	blocks := alVecRef(fx_2, 0)
	tbid := alGet(alVecRef(fx_2, 1), nth(1, alVecRef(iv, 6)))
	tblk := func() any { if numberp(tbid) { return alVecRef(blocks, tbid) }; return nil }()
	mc := func() any { if (tblk == nil) { return nil }; return xaAirOptLvMemCounts(xaAirBlkInsts(tblk), 0, alLen(xaAirBlkInsts(tblk)), 0, 0) }()
	m := func() any {
		if ((xaListLen(alVecRef(lp, 2)) == 2) &&
			numberp(tbid) &&
			(tbid == alVecRef(lp, 3)) &&
			alTruthy(xaAirOptLvPureBlkP(tblk)) &&
			pairp(mc) &&
			(alHead(mc) >= 1) &&
			(alHead(mc) <= 2) &&
			(alTail(mc) == 0)) {
			return xaAirOptLvU8mParams(
				xaAirBlkParams(alVecRef(blocks, alVecRef(lp, 0))),
				alVecRef(lp, 6),
				0,
				0,
				lp,
				iv,
				fx_2,
				nil,
				nil,
			)
		} else {
			return nil
		}
	}()
	if (m == nil) {
		return nil
	} else {
		srcs := nth(0, m)
		items := nth(1, m)
		mask := xaAirOptLvU8mMask(items, 0)
		dk := xaAirOptLoopDisp(lp, fx_2, map[any]any{})
		am := alVecRef(dk, 2)
		pr := xaAirOptLvPreRange(lp, iv, fx_2, dk, 16)
		limC := func() any { if (pr == nil) { return nil }; return xaAirOptLoopImm(alVecRef(pr, 2)) }()
		leafSkip := alAnd(
			numberp(limC),
			func() any {
				return alAnd(
					(limC <= func() any { if alTruthy(alVecRef(iv, 2)) { return 16384 }; return 2048 }()),
					func() any {
						return xaAirVHasAttrP(xaAirFnAttrs(fn), "ffi-lib")
					},
				)
			},
		)
		b0 := func() any { if ((pr == nil) || alTruthy(leafSkip)) { return nil }; return xaAirOptLoopB0(iv, dk, alVecRef(pr, 4), fx_2) }()
		lm1 := func() any {
			if (b0 == nil) {
				return nil
			} else {
				return xaAirOptLoopEmit(
					alTail(b0),
					"lv_lm",
					"i64",
					"l.sub",
					[]any{alVecRef(pr, 2), []any{alSym("imm-i"), 1}},
					fx_2,
				)
			}
		}()
		cAl := func() any {
			if (lm1 == nil) {
				return nil
			} else if alTruthy(alVecRef(iv, 2)) {
				ba := xaAirOptLoopEmit(
					alTail(lm1),
					"lv_ba",
					"i64",
					"l.and",
					[]any{alHead(b0), []any{alSym("imm-i"), 7}},
					fx_2,
				)
				return xaAirOptLoopEmit(
					alTail(ba),
					"lv_bc",
					"b1",
					"l.eq",
					[]any{alHead(ba), []any{alSym("imm-i"), 0}},
					fx_2,
				)
			} else {
				return alCons(nil, alTail(lm1))
			}
		}()
		s0 := nth(0, srcs)
		s1 := func() any { if pairp(alTail(srcs)) { return nth(1, srcs) }; return nil }()
		ta := func() any {
			if (cAl == nil) {
				return nil
			} else {
				return xaAirOptLvU8ChkTerm(
					[]any{alSym("u8"), alHead(s0), alTail(s0), nil},
					pr,
					alHead(b0),
					alHead(lm1),
					iv,
					lp,
					fx_2,
					am,
					alTail(cAl),
				)
			}
		}()
		tb := func() any {
			if (ta == nil) {
				return nil
			} else if (s1 == nil) {
				return []any{nil, nil, nil, nil, nth(4, ta)}
			} else {
				return xaAirOptLvU8ChkTerm(
					[]any{alSym("u8"), alHead(s1), alTail(s1), nil},
					pr,
					alHead(b0),
					alHead(lm1),
					iv,
					lp,
					fx_2,
					am,
					nth(4, ta),
				)
			}
		}()
		if (tb == nil) {
			return nil
		} else {
			vbty := []any{alSym("vec"), "i8", 16}
			vty := []any{alSym("vec"), "i32", 4}
			vb := xaAirOptLoopEmit(
				nth(4, tb),
				"lv_vb",
				vbty,
				"v.broadcast",
				[]any{[]any{alSym("imm-type"), vbty}, []any{alSym("imm-i"), -128}},
				fx_2,
			)
			v1 := xaAirOptLoopEmit(
				alTail(vb),
				"lv_v1",
				vbty,
				"v.broadcast",
				[]any{[]any{alSym("imm-type"), vbty}, []any{alSym("imm-i"), 1}},
				fx_2,
			)
			vz := xaAirOptLoopEmit(
				alTail(v1),
				"lv_vz",
				vty,
				"v.broadcast",
				[]any{[]any{alSym("imm-type"), vty}, []any{alSym("imm-i"), 0}},
				fx_2,
			)
			cs0 := append(nth(3, ta), append(nth(3, tb), alVecRef(pr, 0)))
			all := xaAirOptLoopAll(
				func() any { if (alHead(cAl) == nil) { return cs0 }; return alCons(alHead(cAl), cs0) }(),
				alTail(vz),
				fx_2,
			)
			tk0 := alVecRef(alTail(all), 1)
			hn := alVecRef(lp, 5)
			vchNm := xaAirOptLoopFreshBlk(hn, "_vc", 0, alVecRef(fx_2, 1), tk0)
			vbNm := xaAirOptLoopFreshBlk(hn, "_vb", 0, alVecRef(fx_2, 1), alPut(tk0, vchNm, true))
			veNm := xaAirOptLoopFreshBlk(
				hn,
				"_ve",
				0,
				alVecRef(fx_2, 1),
				alPut(alPut(tk0, vchNm, true), vbNm, true),
			)
			tk1 := alPut(alPut(alPut(tk0, vchNm, true), vbNm, true), veNm, true)
			vhNm := xaAirOptLoopFreshBlk(hn, "_vec", 0, alVecRef(fx_2, 1), tk1)
			bs := xaAirOptLvU8mBlocks(
				lp,
				iv,
				fx_2,
				items,
				mask,
				ta,
				func() any { if (s1 == nil) { return nil }; return tb }(),
				((!(s1 == nil)) && alEqual(alTail(s0), alTail(s1))),
				alHead(vb),
				alHead(v1),
				alHead(vz),
				alVecRef(pr, 1),
				vchNm,
				vhNm,
				vbNm,
				veNm,
				alPut(tk1, vhNm, true),
			)
			dps := xaAirSroaParamVars(alVecRef(dk, 1), nil)
			dterm := xaAirMkTerm(
				"br",
				[]any{alHead(all), []any{alSym("blk-ref"), vchNm, dps}, []any{alSym("blk-ref"), hn, dps}},
				nil,
				nil,
			)
			return alCons(xaAirOptLoopAssemble(
				fn,
				fx_2,
				lp,
				map[any]any{},
				alCons(xaAirOptLoopDispBlk(dk, alTail(all), dterm), bs),
				alVecRef(dk, 0),
			), []any{vchNm, vhNm})
		}
	}
}

