// [Alien pure view (go) | 164 fns, 0 structs | 0 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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

// Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
// or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
// caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
func xaAirRaChkPreciseVids(vids any, defs any, spP any, callP any, cspP any, clobs any, ents any, locMap any, vrepM any, target any, countedP any, ipos any, errs any) any {
	if (vids == nil) {
		return errs
	} else {
		vid := alHead(vids)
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
		errs1 := func() any {
			if ((loc == nil) || alHas(defs, vid)) {
				return errs
			} else if ((alTruthy(spP) || alTruthy(callP) || (alTruthy(cspP) && (!alTruthy(csaveP)))) &&
				(!(alTruthy(xaAirRaChkLocAllowedP(rk, alOr(spP, func() any { return cspP }), callP, countedP, loc, target))))) {
				return alCons(alCat("live-across violation on vreg ", alCat(alStr(vid), alCat(" loc=", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))))), errs)
			} else if (stringp(loc) && alTruthy(xaAirRaInListP(loc, clobs))) {
				return alCons(alCat("live-across clobber of vreg ", alCat(alStr(vid), alCat(" reg=", alCat(loc, alCat(" at pos ", alStr(ipos)))))), errs)
			} else if (alTruthy(csaveP) &&
				(alEq(rk, alSym("simd")) || (!(alTruthy(xaAirRaChkPlanHasP(ents, loc, rk)))))) {
				return alCons(alCat("cold-safepoint save missing for vreg ", alCat(alStr(vid), alCat(" reg=", alCat(loc, alCat(" at pos ", alStr(ipos)))))), errs)
			} else {
				return errs
			}
		}()
		return xaAirRaChkPreciseVids(
			alTail(vids),
			defs,
			spP,
			callP,
			cspP,
			clobs,
			ents,
			locMap,
			vrepM,
			target,
			countedP,
			ipos,
			errs1,
		)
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

// Adds the vregs of `opnds` to the live set map.
func xaAirRaChkLiveGen(opnds any, live any) any {
	if (opnds == nil) {
		return live
	} else {
		return xaAirRaChkLiveGen(alTail(opnds), alPut(live, alVecRef(alHead(opnds), 1), true))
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

// List `ws` without `v`.
func xaAirRaChkListDrop(ws any, v any, acc any) any {
	if (ws == nil) {
		return acc
	} else if (alHead(ws) == v) {
		return xaAirRaChkListDrop(alTail(ws), v, acc)
	} else {
		return xaAirRaChkListDrop(alTail(ws), v, alCons(alHead(ws), acc))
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
					ws1 := xaAirRaChkListDrop(ws, d, nil)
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

// Use-operand vreg IDs of `opnds`.
func xaAirRaChkOpndVids(opnds any, acc any) any {
	if (opnds == nil) {
		return acc
	} else {
		return xaAirRaChkOpndVids(alTail(opnds), alCons(alVecRef(alHead(opnds), 1), acc))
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
// clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
func xaAirRaChkColoc(vids any, live any, occ any, locMap any, ipos any, errs any) any {
	if (vids == nil) {
		return errs
	} else {
		loc := alGet(locMap, alHead(vids))
		return xaAirRaChkColoc(
			alTail(vids),
			live,
			occ,
			locMap,
			ipos,
			func() any { if ((!(loc == nil)) && (xaAirRaChkLiveCount(alGet(occ, loc), live, 0) > 1)) { return alCons(alCat("interference: co-located copies live across pos ", alCat(alStr(ipos), alCat(" in ", formatSexp(loc)))), errs) }; return errs }(),
		)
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

// Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
func xaAirRaChkAeLiveLocs(vids any, dset any, locMap any, vrepM any, m any) any {
	if (vids == nil) {
		return m
	} else {
		v := alHead(vids)
		loc := alGet(locMap, v)
		return xaAirRaChkAeLiveLocs(
			alTail(vids),
			dset,
			locMap,
			vrepM,
			func() any { if ((!(loc == nil)) && (!(alHas(dset, v))) && alEq(xaAirRaRepKind(alGet(vrepM, v)), alSym("val"))) { return alPut(m, loc, true) }; return m }(),
		)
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
		dset := xaAirRaChkLiveGen(defs, map[any]any{})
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
					mapKeys(live),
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
		errs1 := func() any { if (!alTruthy(colocP)) { return errs1a }; return xaAirRaChkColoc(mapKeys(live), xaAirRaChkLiveKill(defs, live), occ, locMap, ipos, errs1a) }()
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
						return xaAirRaChkAeLiveLocs(mapKeys(live), dset, locMap, vrepM, map[any]any{})
					}
				}())
			}
		}()
		live1 := xaAirRaChkLiveKill(defs, live)
		live2 := xaAirRaChkLiveGen(uses, live1)
		og := xaAirRaChkOccGen(
			xaAirRaChkOpndVids(uses, nil),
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

// Indexes a save plan by position.
func xaAirRaChkPlanMap(plan any, m any) any {
	if (plan == nil) {
		return m
	} else {
		return xaAirRaChkPlanMap(alTail(plan), alPut(m, alHead(alHead(plan)), alTail(alHead(plan))))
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
		xaAirRaChkPlanMap(plan, map[any]any{}),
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

// Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
func xaAirRaGenRepFor(idx any) any {
	m := alMod(idx, 10)
	if (m < 5) {
		return "val"
	} else if (m < 8) {
		return "i64"
	} else if (m == 8) {
		return "f64"
	} else {
		return "simd"
	}
}

// Synthesizes a block's batch of typed virtual register descriptors for stress testing.
func xaAirRaGenBlkVregs(vid any, count any, baseIdx any, acc any) any {
	if (count <= 0) {
		return reverse(acc)
	} else {
		rep := xaAirRaGenRepFor(alWrap((baseIdx + count)))
		vr := xaAirRaMkVreg(vid, alCat("v", alStr(vid)), rep)
		return xaAirRaGenBlkVregs(alWrap((vid + 1)), alWrap((count - 1)), baseIdx, alCons(vr, acc))
	}
}

// Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
func xaAirRaGenBlkInsts(vids any, liveVal any, liveI64 any, liveF64 any, liveSimd any, bid any, inArena any, acc any) any {
	if (vids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(vids)
		rest := alTail(vids)
		idx := alWrap((bid + vid))
		rep := xaAirRaGenRepFor(vid)
		isLast := (rest == nil)
		if (alTruthy(inArena) && alTruthy(isLast) && (alMod(bid, 10) == 7)) {
			return xaAirRaGenBlkInsts(
				rest,
				vid,
				liveI64,
				liveF64,
				liveSimd,
				bid,
				nil,
				alCons(xaAirRaMkMinst(
					"h.arena.exit",
					[]any{xaAirRaMkUse(liveVal, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					33,
				), acc),
			)
		} else if ((!alTruthy(inArena)) && (acc == nil) && (alMod(bid, 10) == 4)) {
			return xaAirRaGenBlkInsts(
				rest,
				vid,
				liveI64,
				liveF64,
				liveSimd,
				bid,
				true,
				alCons(xaAirRaMkMinst(
					"h.cons",
					[]any{xaAirRaMkUse(liveVal, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					1,
				), alCons(xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16), acc)),
			)
		} else if alEqual(rep, "val") {
			isCall := (alMod(idx, 5) == 0)
			isSp := (alMod(idx, 3) == 0)
			return xaAirRaGenBlkInsts(
				rest,
				vid,
				liveI64,
				liveF64,
				liveSimd,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					func() any {
						if alTruthy(isCall) {
							return "call"
						} else if alTruthy(isSp) {
							return "h.cons"
						} else {
							return "h.car"
						}
					}(),
					[]any{xaAirRaMkUse(liveVal, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					func() any {
						if alTruthy(isCall) {
							return 3
						} else if alTruthy(isSp) {
							return 1
						} else {
							return 0
						}
					}(),
				), acc),
			)
		} else if alEqual(rep, "i64") {
			isFdef := alAnd(isLast, func() any { return (alMod(bid, 10) == 4) })
			return xaAirRaGenBlkInsts(
				rest,
				liveVal,
				vid,
				liveF64,
				liveSimd,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					func() any { if alTruthy(isFdef) { return "l.add.ovf" }; return "l.add" }(),
					[]any{xaAirRaMkUse(liveI64, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					func() any { if alTruthy(isFdef) { return 4 }; return 0 }(),
				), acc),
			)
		} else if alEqual(rep, "f64") {
			return xaAirRaGenBlkInsts(
				rest,
				liveVal,
				liveI64,
				vid,
				liveSimd,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					"l.fadd",
					[]any{xaAirRaMkUse(liveF64, alSym("fp"))},
					[]any{xaAirRaMkDef(vid, alSym("fp"))},
					nil,
					0,
				), acc),
			)
		} else {
			return xaAirRaGenBlkInsts(
				rest,
				liveVal,
				liveI64,
				liveF64,
				vid,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					"v.add",
					[]any{xaAirRaMkUse(liveSimd, alSym("fp"))},
					[]any{xaAirRaMkDef(vid, alSym("fp"))},
					nil,
					0,
				), acc),
			)
		}
	}
}

// Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
func xaAirRaGenVidList(start int64, cnt int64, acc XaAirRaIset) XaAirRaIset {
	if (cnt <= 0) {
		return reverse(acc)
	} else {
		return xaAirRaGenVidList(alWrap((start + 1)), alWrap((cnt - 1)), alCons(start, acc))
	}
}

// Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
func xaAirRaGenStressLoop(bid any, nBlks any, vpb any, nextVid any, liveVal any, liveI64 any, liveF64 any, liveSimd any, vregAcc any, blkAcc any) any {
	if (bid >= nBlks) {
		return xaAirRaMkMfn(
			"stress_fn",
			xaAirListToVec(reverse(vregAcc)),
			xaAirListToVec(reverse(blkAcc)),
			true,
			nil,
			nil,
		)
	} else {
		isEntry := (bid == 0)
		remBlks := alWrap((nBlks - bid))
		mod10 := alMod(bid, 10)
		isLoopHdr := ((!alTruthy(isEntry)) && (mod10 == 2) && (remBlks >= 3))
		isLoopBody := ((!alTruthy(isEntry)) && (mod10 == 3) && (bid >= 3))
		isDiamondSplit := ((!alTruthy(isEntry)) && (mod10 == 4) && (remBlks >= 4))
		isDiamondJoin := ((!alTruthy(isEntry)) && (mod10 == 7))
		isCold := ((!alTruthy(isEntry)) && (mod10 == 9) && (alWrap((bid + 1)) < nBlks))
		nParams := func() any {
			if alTruthy(isEntry) {
				return 4
			} else if (alTruthy(isLoopHdr) || alTruthy(isDiamondJoin)) {
				return 2
			} else {
				return 0
			}
		}()
		nBody := xaAirRaMax2(2, alWrap((vpb - nParams)))
		pvids := xaAirRaGenVidList(nextVid, nParams, nil)
		bvids := xaAirRaGenVidList(alWrap((nextVid + nParams)), nBody, nil)
		pVregs := func() any {
			if alTruthy(isEntry) {
				return []any{
					xaAirRaMkVreg(nth(0, pvids), "p_val", "val"),
					xaAirRaMkVreg(nth(1, pvids), "p_i64", "i64"),
					xaAirRaMkVreg(nth(2, pvids), "p_f64", "f64"),
					xaAirRaMkVreg(nth(3, pvids), "p_simd", "simd"),
				}
			} else if (nParams == 2) {
				return []any{
					xaAirRaMkVreg(nth(0, pvids), alCat("p", alStr(nth(0, pvids))), "val"),
					xaAirRaMkVreg(nth(1, pvids), alCat("p", alStr(nth(1, pvids))), "val"),
				}
			} else {
				return nil
			}
		}()
		bVregs := xaAirRaGenBlkVregs(alWrap((nextVid + nParams)), nBody, bid, nil)
		lv0 := func() any {
			if alTruthy(isEntry) {
				return nth(0, pvids)
			} else if (nParams == 2) {
				return nth(0, pvids)
			} else {
				return liveVal
			}
		}()
		li0 := func() any { if alTruthy(isEntry) { return nth(1, pvids) }; return liveI64 }()
		lf0 := func() any { if alTruthy(isEntry) { return nth(2, pvids) }; return liveF64 }()
		ls0 := func() any { if alTruthy(isEntry) { return nth(3, pvids) }; return liveSimd }()
		inArena0 := (mod10 == 7)
		bodyInsts := xaAirRaGenBlkInsts(bvids, lv0, li0, lf0, ls0, bid, inArena0, nil)
		lastBvid := nth(alWrap((nBody - 1)), bvids)
		retInst := func() any {
			if (alWrap((bid + 1)) == nBlks) {
				return []any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(lv0, alSym("any"))}, nil, nil, 0)}
			} else {
				return []any{
					xaAirRaMkMinst(
						func() any { if alTruthy(isDiamondSplit) { return "br" }; return "jump" }(),
						[]any{xaAirRaMkUse(lastBvid, alSym("any"))},
						nil,
						nil,
						func() any { if alTruthy(isDiamondSplit) { return 8 }; return 0 }(),
					),
				}
			}
		}()
		minsts := xaAppendFast(bodyInsts, retInst)
		nextBid := alWrap((bid + 1))
		succs := func() any {
			if (nextBid == nBlks) {
				return nil
			} else if alTruthy(isLoopBody) {
				return []any{alWrap((bid - 1)), nextBid}
			} else if alTruthy(isDiamondSplit) {
				return []any{nextBid, alWrap((bid + 2))}
			} else if ((mod10 == 5) && (alWrap((bid + 2)) < nBlks)) {
				return []any{alWrap((bid + 2))}
			} else {
				return []any{nextBid}
			}
		}()
		ecs := func() any {
			if alTruthy(isLoopBody) {
				hdrP0 := alWrap((nextVid - vpb))
				hdrP1 := alWrap((hdrP0 + 1))
				return []any{[]any{alWrap((bid - 1)), []any{alCons(hdrP0, hdrP1), alCons(hdrP1, hdrP0)}}}
			} else if ((alMod(nextBid, 10) == 2) && (alWrap((nextBid + 3)) <= nBlks)) {
				np0 := alWrap((nextVid + alWrap((nParams + nBody))))
				np1 := alWrap((np0 + 1))
				return []any{[]any{nextBid, []any{alCons(np0, lv0), alCons(np1, lv0)}}}
			} else if ((alMod(nextBid, 10) == 7) && (nextBid < nBlks)) {
				np0 := alWrap((nextVid + alWrap((nParams + nBody))))
				np1 := alWrap((np0 + 1))
				return []any{[]any{nextBid, []any{alCons(np0, lv0), alCons(np1, lv0)}}}
			} else if ((mod10 == 5) && (alWrap((bid + 2)) < nBlks) && (alMod(alWrap((bid + 2)), 10) == 7)) {
				np0 := alWrap((nextVid + alWrap((nParams + alWrap((nBody + vpb))))))
				np1 := alWrap((np0 + 1))
				return []any{[]any{alWrap((bid + 2)), []any{alCons(np0, lv0), alCons(np1, lv0)}}}
			} else {
				return nil
			}
		}()
		blk := xaAirRaMkMblk(bid, alCat("b", alStr(bid)), isCold, pvids, minsts, succs, ecs)
		vregAcc1 := xaRevPrepend(bVregs, xaRevPrepend(pVregs, vregAcc))
		return xaAirRaGenStressLoop(
			alWrap((bid + 1)),
			nBlks,
			vpb,
			alWrap((nextVid + alWrap((nParams + nBody)))),
			lv0,
			li0,
			lf0,
			ls0,
			vregAcc1,
			alCons(blk, blkAcc),
		)
	}
}

// Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
func xaAirRaGenStressMfn(nBlks any, vregsPerBlk any) any {
	nb := xaAirRaMax2(6, nBlks)
	vpb := xaAirRaMax2(4, vregsPerBlk)
	return xaAirRaGenStressLoop(0, nb, vpb, 0, 0, 1, 2, 3, nil, nil)
}

// Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
// Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
func xaAirRaCountParcopyMovs(pcs any, acc any) any {
	if (pcs == nil) {
		return acc
	} else {
		return xaAirRaCountParcopyMovs(alTail(pcs), alWrap((acc + xaListLen(nth(2, alHead(pcs))))))
	}
}

// `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
func xaAirRaCcChainInsts(i any, n any, acc any) any {
	if (i > n) {
		return reverse(acc)
	} else {
		return xaAirRaCcChainInsts(
			alWrap((i + 1)),
			n,
			alCons(xaAirRaMkMinst(
				"l.val.bits",
				[]any{xaAirRaMkUse(alWrap((i - 1)), alSym("any"))},
				[]any{xaAirRaMkDef(i, alSym("any"))},
				nil,
				0,
			), acc),
		)
	}
}

// Vregs `0..n` of the copy-chain test function.
func xaAirRaCcChainVregs(i any, n any, acc any) any {
	if (i > n) {
		return reverse(acc)
	} else {
		return xaAirRaCcChainVregs(
			alWrap((i + 1)),
			n,
			alCons(xaAirRaMkVreg(i, alCat("c", alStr(i)), "i64"), acc),
		)
	}
}

// Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
// away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
// singletons in both the allocator and the checker.
func xaAirRaCcChainMfn(n any) any {
	return xaAirRaMkMfn(
		"cc_chain",
		xaAirListToVec(xaAirRaCcChainVregs(0, n, nil)),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0},
					xaAirListToVec(xaAppendFast(xaAirRaCcChainInsts(1, n, nil), []any{xaAirRaMkMinst("jump", nil, nil, nil, 0)})),
					[]any{1},
					nil,
				),
				xaAirRaMkMblk(
					1,
					"exit",
					nil,
					nil,
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst(
								"ret",
								[]any{xaAirRaMkUse(n, alSym("any")), xaAirRaMkUse(0, alSym("any"))},
								nil,
								nil,
								0,
							),
						},
					),
					nil,
					nil,
				),
			},
		),
		nil,
		nil,
		nil,
	)
}

// True when the full allocation of the `n`-copy chain passes the checker on `target`.
func xaAirRaCcChainOkP(n any, target any) any {
	mfn := xaAirRaCcChainMfn(n)
	return (!(nth(0, xaAirRaCheckResult(mfn, target, xaAirRaAllocate(mfn, target))) == nil))
}

// Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
// local
func xaAirRaCcdParityP(cand any, ds any, defs any, n any, expected any) any {
	dense := xaAirRaSortCar(xaAirRaCcdDenseRoots(cand, ds, defs, n))
	sparseCnt := xaAirRaCcCountList(defs, xaAirRaCcWant(ds, cand, map[any]any{}))
	sparse := xaAirRaSortCar(xaAirRaCcRootsLoop(ds, cand, sparseCnt, nil))
	return (alEqual(dense, sparse) && alEqual(dense, expected))
}

// Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
// local
func xaAirRaCcdTestChain(d int64, cand any, ds any, expected any) any {
	if (d == 0) {
		return xaAirRaCcdParityP(cand, ds, alCons(0, ds), 66, expected)
	} else {
		return xaAirRaCcdTestChain(
			alWrap((d - 1)),
			alPut(cand, d, alWrap((d - 1))),
			alCons(d, ds),
			func() any { if (d <= 64) { return alCons(alCons(d, 0), expected) }; return expected }(),
		)
	}
}

// Exercise the hop boundary, a cycle, and links with redefined or missing sources.
// local
func xaAirRaCcdTestP() any {
	return alAnd(
		xaAirRaCcdTestChain(65, map[any]any{}, nil, nil),
		func() any {
			return xaAirRaCcdParityP(
				map[any]any{0: 1, 1: 2, 2: 3, 3: 4, 4: 5, 6: 7, 7: 6, 8: 9},
				[]any{0, 1, 2, 3, 4, 6, 7, 8},
				[]any{0, 1, 2, 3, 4, 5, 5, 6, 7, 8},
				10,
				[]any{alCons(0, 4), alCons(1, 4), alCons(2, 4), alCons(3, 4)},
			)
		},
	)
}

// Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
func xaAirRaBenchRun(mfn any, target any) any {
	rFull := xaAirRaAllocate(mfn, target)
	cFull := xaAirRaCheckResult(mfn, target, rFull)
	rFast := xaAirRaAllocateFast(mfn, target)
	cFast := xaAirRaCheckResult(mfn, target, rFast)
	return []any{
		nth(0, cFull),
		nth(0, cFast),
		alLen(alVecRef(mfn, 2)),
		alLen(alVecRef(mfn, 3)),
		xaAirRaResNGcSlots(rFull),
		xaAirRaResNGcSlots(rFast),
		xaAirRaResRawBytes(rFull),
		xaAirRaCountParcopyMovs(xaAirRaResParcopies(rFull), 0),
		nth(1, cFull),
		nth(1, cFast),
	}
}

// Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
func xaAirRaSimParcopyApply(movs any, env any) any {
	if (movs == nil) {
		return env
	} else {
		m := alHead(movs)
		dst := nth(1, m)
		src := nth(2, m)
		val := func() any { if alHas(env, src) { return alGet(env, src) }; return src }()
		return xaAirRaSimParcopyApply(alTail(movs), alPut(env, dst, val))
	}
}

// Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
func xaAirRaSimInitEnv(copies any, env any) any {
	if (copies == nil) {
		return env
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		e1 := func() any { if alHas(env, d) { return env }; return alPut(env, d, alCat("V_", formatSexp(d))) }()
		e2 := func() any { if alHas(e1, s) { return e1 }; return alPut(e1, s, alCat("V_", formatSexp(s))) }()
		return xaAirRaSimInitEnv(alTail(copies), e2)
	}
}

// Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
func xaAirRaSimVerifyCopies(copies any, initEnv any, endEnv any) any {
	if (copies == nil) {
		return true
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		want := alGet(initEnv, s)
		got := alGet(endEnv, d)
		if alEqual(want, got) {
			return xaAirRaSimVerifyCopies(alTail(copies), initEnv, endEnv)
		} else {
			return nil
		}
	}
}

// Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
func xaAirRaSimNoMem2mem(movs any) any {
	if (movs == nil) {
		return true
	} else if (pairp(alHead(movs)) &&
		alEq(alHead(alHead(movs)), alSym("mov")) &&
		alTruthy(xaAirRaParcopySlotP(nth(1, alHead(movs)))) &&
		alTruthy(xaAirRaParcopySlotP(nth(2, alHead(movs))))) {
		return nil
	} else {
		return xaAirRaSimNoMem2mem(alTail(movs))
	}
}

// End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
func xaAirRaSimParcopyCheckP(copies any, tmpReg any) any {
	movs := xaAirRaResolveParcopy(copies, tmpReg)
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		return nil
	} else {
		initEnv := xaAirRaSimInitEnv(copies, map[any]any{})
		endEnv := xaAirRaSimParcopyApply(movs, initEnv)
		return alAnd(
			xaAirRaSimNoMem2mem(movs),
			func() any {
				return xaAirRaSimVerifyCopies(copies, initEnv, endEnv)
			},
		)
	}
}

// Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
func xaAirRaSpillHomesTest() any {
	gc0 := []any{0, "val", 0, 2}
	raw0 := []any{1, "i64", 1, 2}
	gc1 := []any{2, "val", 2, 4}
	gc2 := []any{3, "val", 3, 4}
	simd0 := []any{4, "simd", 3, 4}
	st := []any{map[any]any{}, nil, []any{gc1, simd0, gc2, raw0, gc0}, nil, 0}
	homes := xaAirRaLxSpillHomes(st, true)
	locs := alVecRef(homes, 0)
	return ((alVecRef(homes, 1) == 2) &&
		(alVecRef(homes, 2) == 1) &&
		(alGet(alVecRef(homes, 3), 0) == 16) &&
		alEqual(alGet(locs, 0), alGet(locs, 3)) &&
		(!(alEqual(alGet(locs, 0), alGet(locs, 2)))) &&
		alEqual(alGet(locs, 1), alGet(locs, 4)) &&
		(!(alEqual(alGet(locs, 0), alGet(locs, 1)))))
}

// Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
func xaAirRaMkLivTestVregs(i any, nv any, acc any) any {
	if (i >= nv) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaMkLivTestVregs(
			alWrap((i + 1)),
			nv,
			alCons(xaAirRaMkVreg(i, alCat("v", alStr(i)), "i64"), acc),
		)
	}
}

// Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
func xaAirRaLivMultiOkP(nv any) any {
	hi := alWrap((nv - 1))
	mid := alWrap(alDiv(nv, 2))
	b0 := xaAirRaMkMblk(
		0,
		"entry",
		nil,
		[]any{0},
		xaAirListToVec(
			[]any{
				xaAirRaMkMinst(
					"l.add",
					[]any{xaAirRaMkUse(0, alSym("any"))},
					[]any{xaAirRaMkDef(mid, alSym("any"))},
					nil,
					0,
				),
				xaAirRaMkMinst("br", []any{xaAirRaMkUse(mid, alSym("any"))}, nil, nil, 0),
			},
		),
		[]any{1, 2},
		nil,
	)
	b1 := xaAirRaMkMblk(
		1,
		"loop",
		nil,
		[]any{1},
		xaAirListToVec(
			[]any{
				xaAirRaMkMinst(
					"l.add",
					[]any{xaAirRaMkUse(1, alSym("any")), xaAirRaMkUse(mid, alSym("any"))},
					[]any{xaAirRaMkDef(hi, alSym("any"))},
					nil,
					0,
				),
				xaAirRaMkMinst("br", []any{xaAirRaMkUse(hi, alSym("any"))}, nil, nil, 0),
			},
		),
		[]any{1, 2},
		[]any{[]any{1, []any{alCons(1, hi)}}},
	)
	b2 := xaAirRaMkMblk(
		2,
		"done",
		nil,
		nil,
		xaAirListToVec(
			[]any{
				xaAirRaMkMinst(
					"ret",
					[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(hi, alSym("any"))},
					nil,
					nil,
					0,
				),
			},
		),
		nil,
		nil,
	)
	mfn := xaAirRaMkMfn("liv_multi", xaAirRaMkLivTestVregs(0, nv, nil), []any{b0, b1, b2}, nil, nil, nil)
	ord := []any{0, 1, 2}
	lbm := xaAirRaLiveness(mfn, ord, 0)
	lgn := xaAirRaLivenessGeneral(mfn, ord, 0)
	return (alEqual(nth(0, lbm), nth(0, lgn)) && alEqual(nth(1, lbm), nth(1, lgn)))
}

// A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
func xaAirRaCompactCrossingTest(target any) any {
	clobs := []any{alCons(2, xaAirRaTgtReserved(target))}
	xpc := xaAirRaXpContext(nil, nil, clobs, nil)
	xq := xaAirRaXqContext(xpc, xaAirRaBuildClobMap(target, nil, nil, clobs), target, 4)
	next := alVecRef(xq, 5)
	kinds := alVecRef(xq, 2)
	masks := alVecRef(xq, 3)
	return (alEqual(xaAirRaXqRanges([]any{alCons(0, 4)}, next, kinds, masks, 0, 0), alCons(8, 0)) &&
		(xaAirRaXqRanges([]any{alCons(2, 4)}, next, kinds, masks, 0, 0) == nil))
}

// The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
func xaAirRaAeWithRid(aes any, rid any) any {
	if (aes == nil) {
		return nil
	} else if alEqual(nth(2, alHead(aes)), rid) {
		return alHead(aes)
	} else {
		return xaAirRaAeWithRid(alTail(aes), rid)
	}
}

// True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
// how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
func xaAirRaAeScrubsP(res any, ae any, vids any) any {
	entry := xaAirRaChkAeFind(nth(0, ae), xaAirRaResScrubPlan(res))
	if (entry == nil) {
		return nil
	} else {
		return xaAirRaAeScrubsLocsP(xaAirRaResLocMap(res), nth(1, entry), vids)
	}
}

// Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
func xaAirRaAeScrubsLocsP(locMap any, locs any, vids any) any {
	if (vids == nil) {
		return true
	} else if (alGet(locMap, alHead(vids)) == nil) {
		return nil
	} else if (!(alTruthy(xaAirRaInListP(alGet(locMap, alHead(vids)), locs)))) {
		return nil
	} else {
		return xaAirRaAeScrubsLocsP(locMap, locs, alTail(vids))
	}
}

// The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
func xaAirRaArenaEdgeHnd(bid any, succ any) any {
	return xaAirRaMkMblkH(
		bid,
		"hnd",
		true,
		true,
		nil,
		[]any{xaAirRaMkMinst("jump", nil, nil, nil, 0)},
		[]any{succ},
		nil,
	)
}

// The returning exit block (id `bid`) of the arena-edge fixtures.
func xaAirRaArenaEdgeRet(bid any) any {
	return xaAirRaMkMblk(bid, "exit", nil, nil, []any{xaAirRaMkMinst("ret", nil, nil, nil, 0)}, nil, nil)
}

// An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
func xaAirRaArenaEdgeMfn(nm any, blocks any, blame any) any {
	return alCons(xaAirRaMkMfn(
		nm,
		xaAirListToVec([]any{xaAirRaMkVreg(0, "ev0", "val"), xaAirRaMkVreg(1, "ev1", "val")}),
		xaAirListToVec(blocks),
		true,
		true,
		nil,
	), blame)
}

// Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
// `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
// abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
// closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
// jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
// unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
// opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
// the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
// after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
func xaAirRaArenaEdgeFixture(which any) any {
	ce := xaAirRaMkMinst("h.catch.enter", nil, nil, nil, 65)
	cx := xaAirRaMkMinst("h.catch.exit", nil, nil, nil, 129)
	ae := xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16)
	ax := xaAirRaMkMinst("h.arena.exit", nil, nil, nil, 33)
	call := xaAirRaMkMinst("call", nil, nil, nil, 3)
	jmp := xaAirRaMkMinst("jump", nil, nil, nil, 0)
	br := xaAirRaMkMinst("br", nil, nil, nil, 0)
	if alEqual(which, "diamond") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_diamond",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, br},
					[]any{1, 2, 3},
					[]any{1, 2},
					nil,
					[]any{alCons(0, 3)},
				),
				xaAirRaMkMblk(1, "left", nil, nil, []any{ae, jmp}, []any{3}, nil),
				xaAirRaMkMblk(2, "right", nil, nil, []any{jmp}, []any{4}, nil),
				xaAirRaArenaEdgeHnd(3, 4),
				xaAirRaArenaEdgeRet(4),
			},
			3,
		)
	} else if alEqual(which, "loop") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_loop",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, jmp},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaMkMblk(2, "body", nil, nil, []any{ae, call, br}, []any{1, 3}, nil),
				xaAirRaArenaEdgeRet(3),
			},
			1,
		)
	} else if alEqual(which, "open") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_open",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, br},
					[]any{1, 2, 3},
					[]any{1, 2},
					nil,
					[]any{alCons(0, 3)},
				),
				xaAirRaMkMblk(1, "left", nil, nil, []any{ae, jmp}, []any{3}, nil),
				xaAirRaMkMblk(2, "right", nil, nil, []any{cx, jmp}, []any{4}, nil),
				xaAirRaArenaEdgeHnd(3, 4),
				xaAirRaArenaEdgeRet(4),
			},
			3,
		)
	} else if alEqual(which, "reenter") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_reenter",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, ae, jmp},
					[]any{1},
					[]any{1},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaArenaEdgeRet(2),
			},
			1,
		)
	} else if alEqual(which, "unreached") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_unreached",
			[]any{
				xaAirRaMkMblk(0, "entry", nil, nil, []any{br}, []any{1, 2}, nil),
				xaAirRaMkMblk(1, "left", nil, nil, []any{ae, jmp}, []any{3}, nil),
				xaAirRaMkMblk(2, "right", nil, nil, []any{jmp}, []any{3}, nil),
				xaAirRaMkMblkH(
					3,
					"hnd",
					true,
					true,
					nil,
					[]any{xaAirRaMkMinst("ret", nil, nil, nil, 0)},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					4,
					"dead",
					nil,
					nil,
					nil,
					[]any{ce, jmp},
					[]any{3},
					[]any{3},
					nil,
					[]any{alCons(0, 3)},
				),
			},
			3,
		)
	} else if alEqual(which, "m3") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m3",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, ae, call, jmp},
					[]any{1},
					[]any{1},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaArenaEdgeRet(2),
			},
			1,
		)
	} else if alEqual(which, "m4") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m4",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, ae, jmp},
					[]any{1},
					[]any{1},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaArenaEdgeRet(2),
			},
			1,
		)
	} else if alEqual(which, "m1") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m1",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ae, ce, call, cx, ax, jmp},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(1, 1)},
				),
				xaAirRaMkMblkH(1, "hnd", true, true, nil, []any{ax, jmp}, []any{2}, nil),
				xaAirRaArenaEdgeRet(2),
			},
			nil,
		)
	} else if alEqual(which, "m2") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m2",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, ae, jmp},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 3),
				xaAirRaMkMblk(2, "b1", nil, nil, []any{ax, jmp}, []any{3}, nil),
				xaAirRaArenaEdgeRet(3),
			},
			nil,
		)
	} else {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_closed",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{
						ce,
						ae,
						xaAirRaMkMinst("call", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 3),
						xaAirRaMkMinst(
							"h.arena.exit",
							[]any{xaAirRaMkUse(0, alSym("any"))},
							[]any{xaAirRaMkDef(1, alSym("any"))},
							nil,
							33,
						),
						cx,
						jmp,
					},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaMkMblk(2, "join", nil, nil, []any{xaAirRaMkMinst("ret", nil, nil, nil, 0)}, nil, nil),
			},
			nil,
		)
	}
}

// AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
// inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
// the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
func xaAirRaArenaEdgeAir(which any) any {
	hd := "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) "
	tl := " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))"
	if alEqual(which, "m1") {
		return alCat(hd, "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)", " (= (z val) (h.arena.exit y)) (jump join))", " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))")
	} else if alEqual(which, "m2") {
		return alCat(hd, "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))", " (block b1 () (= (z val) (h.arena.exit x)) (jump join))", tl)
	} else if alEqual(which, "m3") {
		return alCat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))", tl)
	} else if alEqual(which, "m5") {
		return alCat(hd, "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))", tl)
	} else {
		return alCat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))", tl)
	}
}

// Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
// `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
// returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
// arena-CFG refusal instead, which a regression test observes through `--call`.
func xaAirRaArenaEdgeRefusal(which any) any {
	fastP := alAnd((alLen(which) > 5), func() any { return stringEqAt(which, 0, "fast-") })
	a64P := alAnd((alLen(which) > 4), func() any { return stringEqAt(which, 0, "a64-") })
	n0 := func() any {
		if alTruthy(fastP) {
			return alSub(which, 5, alLen(which))
		} else if alTruthy(a64P) {
			return alSub(which, 4, alLen(which))
		} else {
			return which
		}
	}()
	airP := alAnd((alLen(n0) > 4), func() any { return stringEqAt(n0, 0, "air-") })
	name := func() any { if alTruthy(airP) { return alSub(n0, 4, alLen(n0)) }; return n0 }()
	tgt := func() any { if alTruthy(a64P) { return xaAirRaTargetA64() }; return xaAirRaTargetX64() }()
	mfn := func() any { if alTruthy(airP) { return xaAirRaFromAirFn(alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaAirRaArenaEdgeAir(name))))), tgt) }; return alHead(xaAirRaArenaEdgeFixture(name)) }()
	res := func() any { if alTruthy(fastP) { return xaAirRaAllocateFast(mfn, tgt) }; return xaAirRaAllocate(mfn, tgt) }()
	return xaAirRaCheckResult(mfn, tgt, res)
}

// The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
// AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
func xaAirRaArenaEdgeAirBlame(which any, target any) any {
	return nth(
		2,
		xaAirRaArenaCfgProbe(
			xaAirRaMfnBlks(
				xaAirRaFromAirFn(
					alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaAirRaArenaEdgeAir(which))))),
					target,
				),
			),
		),
	)
}

// True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
// ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
func xaAirRaArenaEdgeRefusedP(which any, target any) any {
	fx_2 := xaAirRaArenaEdgeFixture(which)
	chk := xaAirRaCheckResult(alHead(fx_2), target, nil)
	return ((!(alTail(fx_2) == nil)) &&
		alEqual(nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(alHead(fx_2)))), alTail(fx_2)) &&
		(nth(0, chk) == nil) &&
		alEqual(nth(1, chk), []any{alCat("arena-cfg ambiguous region stack at block ", alStr(alTail(fx_2)))}))
}

// Test helper converting a list of integer vreg IDs into `'any`-constrained MIR use or def operands.
// local
func xaAirRaTOpnds(kind any, vids any, acc any) any {
	if (vids == nil) {
		return reverse(acc)
	} else {
		return xaAirRaTOpnds(
			kind,
			alTail(vids),
			alCons(func() any { if alEq(kind, alSym("use")) { return xaAirRaMkUse(alHead(vids), alSym("any")) }; return xaAirRaMkDef(alHead(vids), alSym("any")) }(), acc),
		)
	}
}

// Test helper building a MIR instruction with `'any`-constrained use/def vid lists and zero clobbers.
// local
func xaAirRaTMi(op any, uses any, defs any, flags any) any {
	return xaAirRaMkMinst(
		op,
		xaAirRaTOpnds(alSym("use"), uses, nil),
		xaAirRaTOpnds(alSym("def"), defs, nil),
		nil,
		flags,
	)
}

// Test helper building a dense vreg vector from a list of `(name . rep)` pairs numbered from `i`.
// local
func xaAirRaTVregs(specs any, i any, acc any) any {
	if (specs == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaTVregs(
			alTail(specs),
			alWrap((i + 1)),
			alCons(xaAirRaMkVreg(i, alHead(alHead(specs)), alTail(alHead(specs))), acc),
		)
	}
}

// Test helper copying an `ra-result` vector with slot `idx` replaced by `val` for negative-checker tests.
// local
func xaAirRaTResSetLoop(r any, idx any, val any, i any, n any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaTResSetLoop(
			r,
			idx,
			val,
			alWrap((i + 1)),
			n,
			alCons(func() any { if (i == idx) { return val }; return alVecRef(r, i) }(), acc),
		)
	}
}

// Returns a copy of `ra-result` with slot `idx` replaced by `val` (preserving optional slot 17).
// local
func xaAirRaTResWith(r any, idx any, val any) any {
	return xaAirRaTResSetLoop(r, idx, val, 0, alLen(r), nil)
}

// Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
// handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
// arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
func xaAirRaArenaAuditTests(tx64 any, ta64 any) any {
	vregs := xaAirRaTVregs(
		[]any{alCons("av0", "val"), alCons("av1", "val"), alCons("av2", "val"), alCons("av3", "val")},
		0,
		nil,
	)
	br := xaAirRaTMi("br", nil, nil, 0)
	aeJmp := []any{xaAirRaTMi("h.arena.enter", nil, nil, 16), xaAirRaTMi("jump", nil, nil, 0)}
	mDeadCe := xaAirRaMkMfn(
		"audit_dead_ce",
		vregs,
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(0, "entry", nil, nil, []any{br}, []any{1, 2}, nil),
				xaAirRaMkMblk(1, "left", nil, nil, aeJmp, []any{3}, nil),
				xaAirRaMkMblk(2, "right", nil, nil, aeJmp, []any{3}, nil),
				xaAirRaMkMblkH(
					3,
					"hjoin",
					nil,
					true,
					nil,
					[]any{xaAirRaTMi("h.arena.exit", []any{0}, []any{1}, 33), xaAirRaTMi("ret", []any{1}, nil, 0)},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					4,
					"dead_ce",
					nil,
					nil,
					nil,
					[]any{xaAirRaTMi("h.catch.enter", nil, nil, 64), xaAirRaTMi("ret", nil, nil, 0)},
					[]any{3},
					nil,
					nil,
					[]any{alCons(0, 3)},
				),
			},
		),
		true,
		true,
		nil,
	)
	deadCeBid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mDeadCe)))
	bCe := xaAirRaMkMblkHn(
		1,
		"ce_blk",
		nil,
		nil,
		nil,
		[]any{
			xaAirRaTMi("h.catch.enter", nil, nil, 64),
			xaAirRaTMi("call", nil, []any{0}, 3),
			xaAirRaTMi("h.catch.exit", nil, nil, 128),
			xaAirRaTMi("ret", []any{0}, nil, 0),
		},
		[]any{3},
		nil,
		nil,
		[]any{alCons(0, 3)},
	)
	bBad := xaAirRaMkMblk(2, "bad_norm", nil, nil, aeJmp, []any{3}, nil)
	bHnd := xaAirRaMkMblkH(3, "hblk", nil, true, nil, []any{xaAirRaTMi("ret", nil, nil, 0)}, nil, nil)
	mOrd12 := xaAirRaMkMfn(
		"audit_ord12",
		vregs,
		xaAirListToVec([]any{xaAirRaMkMblk(0, "entry", nil, nil, []any{br}, []any{1, 2}, nil), bCe, bBad, bHnd}),
		true,
		true,
		nil,
	)
	mOrd21 := xaAirRaMkMfn(
		"audit_ord21",
		vregs,
		xaAirListToVec([]any{xaAirRaMkMblk(0, "entry", nil, nil, []any{br}, []any{2, 1}, nil), bCe, bBad, bHnd}),
		true,
		true,
		nil,
	)
	ord12Bid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mOrd12)))
	ord21Bid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mOrd21)))
	airNorm := "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))"
	airJump := "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))"
	mNorm := xaAirRaFromAirFn(alTail(xaAirParseFunc(alHead(xaStdParseLisp(airNorm)))), tx64)
	mJump := xaAirRaFromAirFn(alTail(xaAirParseFunc(alHead(xaStdParseLisp(airJump)))), tx64)
	normBid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mNorm)))
	jumpBid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mJump)))
	chkNorm := xaAirRaCheckResult(mNorm, tx64, nil)
	chkJump := xaAirRaCheckResult(mJump, tx64, nil)
	airCeAe := "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))"
	afCa := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airCeAe))))
	mxCa := xaAirRaFromAirFn(afCa, tx64)
	maCa := xaAirRaFromAirFn(afCa, ta64)
	rxF := xaAirRaAllocate(mxCa, tx64)
	rxQ := xaAirRaAllocateFast(mxCa, tx64)
	raF := xaAirRaAllocate(maCa, ta64)
	raQ := xaAirRaAllocateFast(maCa, ta64)
	aexF := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(rxF)))
	aexQ := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(rxQ)))
	aeaF := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(raF)))
	aeaQ := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(raQ)))
	sp0 := xaAirRaResScrubPlan(rxF)
	badRx := xaAirRaTResWith(rxF, 12, alCons([]any{nth(0, alHead(sp0)), nil}, alTail(sp0)))
	return alAnd(
		alEqual(deadCeBid, 3),
		func() any {
			return alAnd(
				alEqual(ord12Bid, 3),
				func() any {
					return alAnd(
						alEqual(ord21Bid, 3),
						func() any {
							return alAnd(
								alEqual(normBid, 2),
								func() any {
									return alAnd(
										alEqual(jumpBid, 3),
										func() any {
											return alAnd(
												(nth(0, chkNorm) == nil),
												func() any {
													return alAnd(
														(nth(0, chkJump) == nil),
														func() any {
															return alAnd(
																alHead(xaAirVerifyFn(afCa, nil, map[any]any{})),
																func() any {
																	return alAnd(
																		nth(0, xaAirRaCheckResult(mxCa, tx64, rxF)),
																		func() any {
																			return alAnd(
																				nth(0, xaAirRaCheckResult(mxCa, tx64, rxQ)),
																				func() any {
																					return alAnd(
																						nth(0, xaAirRaCheckResult(maCa, ta64, raF)),
																						func() any {
																							return alAnd(
																								nth(0, xaAirRaCheckResult(maCa, ta64, raQ)),
																								func() any {
																									return alAnd(
																										(nth(0, xaAirRaCheckResult(mxCa, tx64, badRx)) == nil),
																										func() any {
																											return alAnd(
																												xaAirRaAeScrubsP(rxF, aexF, []any{2, 3}),
																												func() any {
																													return alAnd(
																														xaAirRaAeScrubsP(rxQ, aexQ, []any{2, 3}),
																														func() any {
																															return alAnd(
																																xaAirRaAeScrubsP(raF, aeaF, []any{2, 3}),
																																func() any {
																																	return xaAirRaAeScrubsP(raQ, aeaQ, []any{2, 3})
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

// Bench-suite group 1: hardened parallel-copy resolution (cycles, slot swaps, SIMD/FP partitioning, rejected
// inputs); returns the six pass flags `(pc1 pc2 pc3 simd-fp tmp-err dup-err)`.
// local
func xaAirRaBsParcopy() any {
	pc1 := xaAirRaSimParcopyCheckP(
		[]any{alCons("rax", "rbx"), alCons("rbx", "rax"), alCons("rcx", "rax"), alCons("rdx", "rdx")},
		"r11",
	)
	pc2 := xaAirRaSimParcopyCheckP(
		[]any{
			alCons("x0", "x1"),
			alCons("x1", "x2"),
			alCons("x2", "x0"),
			alCons([]any{alSym("gc-slot"), 0}, []any{alSym("gc-slot"), 1}),
			alCons([]any{alSym("gc-slot"), 1}, []any{alSym("gc-slot"), 0}),
		},
		"x16",
	)
	pc3 := xaAirRaSimParcopyCheckP(
		[]any{
			alCons([]any{alSym("gc-slot"), 0}, []any{alSym("gc-slot"), 1}),
			alCons([]any{alSym("gc-slot"), 1}, []any{alSym("gc-slot"), 0}),
			alCons("xmm0", "xmm1"),
			alCons("xmm1", "xmm0"),
			alCons([]any{alSym("simd-slot"), 0}, []any{alSym("simd-slot"), 1}),
			alCons([]any{alSym("simd-slot"), 1}, []any{alSym("simd-slot"), 0}),
		},
		"r11",
	)
	pcA64SimdFpMovs := xaAirRaResolveParcopy(
		[]any{alCons([]any{alSym("simd-slot"), 0}, "d0"), alCons("d0", "d1")},
		"x16",
	)
	pcA64SimdFpOk := alAnd(
		alEqual(pcA64SimdFpMovs, []any{[]any{alSym("mov"), []any{alSym("simd-slot"), 0}, "d0"}, []any{alSym("mov"), "d0", "d1"}}),
		func() any {
			return alAnd(
				xaAirRaSimParcopyCheckP(
					[]any{alCons([]any{alSym("simd-slot"), 0}, "d0"), alCons("d0", "d1"), alCons("d1", "d0")},
					"x16",
				),
				func() any {
					return alAnd(
						xaAirRaSimParcopyCheckP(
							[]any{
								alCons("d0", []any{alSym("raw-slot"), 0}),
								alCons([]any{alSym("raw-slot"), 0}, []any{alSym("raw-slot"), 1}),
							},
							"x16",
						),
						func() any {
							return alEqual(xaAirRaResolveParcopy(
								[]any{alCons([]any{alSym("simd-slot"), 0}, "xmm0"), alCons("xmm0", "xmm1")},
								"r11",
							), []any{
								[]any{alSym("mov"), []any{alSym("simd-slot"), 0}, "xmm0"},
								[]any{alSym("mov"), "xmm0", "xmm1"},
							})
						},
					)
				},
			)
		},
	)
	pcErrTmp := alEq(alHead(xaAirRaResolveParcopy([]any{alCons("rax", "r11")}, "r11")), alSym("err"))
	pcErrDup := alEq(alHead(xaAirRaResolveParcopy([]any{alCons("rax", "rbx"), alCons("rax", "rcx")}, "r11")), alSym("err"))
	return []any{pc1, pc2, pc3, pcA64SimdFpOk, pcErrTmp, pcErrDup}
}

// Bench-suite groups 2 and 7: allocates the AIR-bridged `sum_loop` on both targets and checks that a forged R1
// violation is caught; returns `(bench-x64 bench-a64 neg-check)`.
// local
func xaAirRaBsAirBridge(tx64 any, ta64 any) any {
	airSrc := "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))"
	airFn := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airSrc))))
	mfnX64 := xaAirRaFromAirFn(airFn, tx64)
	mfnA64 := xaAirRaFromAirFn(airFn, ta64)
	bAirX64 := xaAirRaBenchRun(mfnX64, tx64)
	bAirA64 := xaAirRaBenchRun(mfnA64, ta64)
	rX64 := xaAirRaAllocate(mfnX64, tx64)
	__th_1 := xaAirRaTResWith(rX64, 3, alPut(xaAirRaResLocMap(rX64), 1, "rax"))
	__th_2 := xaAirRaCheckResult(mfnX64, tx64, __th_1)
	return []any{bAirX64, bAirA64, __th_2}
}

// Bench-suite group 3: nested arenas with a cold inner block must scrub only the inner-arena value at the first
// exit, under both the full and the fast allocator.
// local
func xaAirRaBsArenaNested(tx64 any) any {
	avregs := xaAirRaTVregs(
		[]any{
			alCons("v_outer", "val"),
			alCons("v_a1", "val"),
			alCons("v_a2_cold", "val"),
			alCons("v_res2", "val"),
			alCons("v_res1", "val"),
		},
		0,
		nil,
	)
	ab0 := xaAirRaMkMblk(
		0,
		"entry",
		nil,
		[]any{0},
		[]any{
			xaAirRaTMi("h.arena.enter", nil, nil, 16),
			xaAirRaTMi("h.cons", []any{0}, []any{1}, 1),
			xaAirRaTMi("h.arena.enter", nil, nil, 16),
			xaAirRaTMi("br", []any{1}, nil, 0),
		},
		[]any{2, 1},
		nil,
	)
	ab1 := xaAirRaMkMblk(
		1,
		"inner_cold",
		true,
		nil,
		[]any{
			xaAirRaTMi("h.cons", []any{1}, []any{2}, 1),
			xaAirRaTMi("call", nil, nil, 3),
			xaAirRaTMi("h.car", []any{2}, nil, 0),
			xaAirRaTMi("jump", nil, nil, 0),
		},
		[]any{2},
		nil,
	)
	ab2 := xaAirRaMkMblk(
		2,
		"exits",
		nil,
		nil,
		[]any{
			xaAirRaTMi("h.arena.exit", []any{1}, []any{3}, 33),
			xaAirRaTMi("h.arena.exit", []any{3}, []any{4}, 33),
			xaAirRaTMi("h.cons", []any{0, 4}, []any{4}, 1),
			xaAirRaTMi("ret", []any{0, 4}, nil, 0),
		},
		nil,
		nil,
	)
	amfn := xaAirRaMkMfn("nested_arena_cold", avregs, xaAirListToVec([]any{ab0, ab1, ab2}), true, nil, nil)
	arX64 := xaAirRaAllocate(amfn, tx64)
	acX64 := xaAirRaCheckResult(amfn, tx64, arX64)
	arFast := xaAirRaAllocateFast(amfn, tx64)
	acFast := xaAirRaCheckResult(amfn, tx64, arFast)
	v2Loc := alGet(xaAirRaResLocMap(arX64), 2)
	v0Loc := alGet(xaAirRaResLocMap(arX64), 0)
	v1Loc := alGet(xaAirRaResLocMap(arX64), 1)
	ae0Scrubs := nth(1, nth(0, xaAirRaResScrubPlan(arX64)))
	arenaNestedOk := alAnd(
		nth(0, acX64),
		func() any {
			return alAnd(
				nth(0, acFast),
				func() any {
					return alAnd(
						xaAirRaInListP(v2Loc, ae0Scrubs),
						func() any {
							return ((!(alTruthy(xaAirRaInListP(v0Loc, ae0Scrubs)))) &&
								(!(alTruthy(xaAirRaInListP(v1Loc, ae0Scrubs)))))
						},
					)
				},
			)
		},
	)
	return arenaNestedOk
}

// Bench-suite group 3b: arena-born values defined in a catch handler are scrubbed at the outer exit (with and
// without a catch-enter snapshot), and a region-stack mismatch at a join is refused.
// local
func xaAirRaBsArenaHandler(tx64 any, ta64 any) any {
	hvregs := xaAirRaTVregs(
		[]any{
			alCons("hv0", "val"),
			alCons("hv_in", "val"),
			alCons("hvd", "val"),
			alCons("hv_t", "val"),
			alCons("hv_h", "val"),
			alCons("hv_c", "val"),
			alCons("hv_e", "val"),
		},
		0,
		nil,
	)
	hb0Insts := []any{
		xaAirRaTMi("h.arena.enter", nil, nil, 16),
		xaAirRaTMi("call", nil, []any{0}, 3),
		xaAirRaTMi("h.catch.enter", nil, nil, 64),
		xaAirRaTMi("call", nil, []any{5}, 3),
		xaAirRaTMi("call", []any{0, 5}, []any{1}, 3),
		xaAirRaTMi("br", []any{1}, nil, 0),
	}
	hb1 := xaAirRaMkMblkH(
		1,
		"hblk",
		nil,
		true,
		[]any{4},
		[]any{
			xaAirRaTMi("call", nil, []any{2}, 3),
			xaAirRaTMi("call", []any{4}, []any{3}, 3),
			xaAirRaTMi("call", []any{2, 3}, []any{1}, 3),
			xaAirRaTMi("jump", []any{1}, nil, 0),
		},
		[]any{2},
		nil,
	)
	hb2 := xaAirRaMkMblk(
		2,
		"join",
		nil,
		[]any{1},
		[]any{xaAirRaTMi("h.arena.exit", []any{1}, []any{6}, 33), xaAirRaTMi("ret", []any{6}, nil, 0)},
		nil,
		nil,
	)
	hmfnCe := xaAirRaMkMfn(
		"arena_handler_def_ce",
		hvregs,
		xaAirListToVec(
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					hb0Insts,
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(2, 1)},
				),
				hb1,
				hb2,
			},
		),
		true,
		true,
		nil,
	)
	hmfnNo := xaAirRaMkMfn(
		"arena_handler_def_no_ce",
		hvregs,
		xaAirListToVec([]any{xaAirRaMkMblkH(0, "entry", nil, nil, nil, hb0Insts, []any{1, 2}, nil), hb1, hb2}),
		true,
		true,
		nil,
	)
	hrCe := xaAirRaAllocate(hmfnCe, tx64)
	hrNo := xaAirRaAllocate(hmfnNo, tx64)
	haeCe := xaAirRaAeWithRid(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(hrCe)), 1)
	haeNo := xaAirRaAeWithRid(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(hrNo)), 1)
	arenaHandlerOk := alAnd(
		nth(0, xaAirRaCheckResult(hmfnCe, tx64, hrCe)),
		func() any {
			return alAnd(
				nth(0, xaAirRaCheckResult(hmfnNo, tx64, hrNo)),
				func() any {
					return alAnd(
						(!(haeCe == nil)),
						func() any {
							return alAnd(
								(!(haeNo == nil)),
								func() any {
									return alAnd(
										xaAirRaAeScrubsP(hrCe, haeCe, []any{0, 2}),
										func() any {
											return alAnd(
												xaAirRaAeScrubsP(hrNo, haeNo, []any{0, 2}),
												func() any {
													return alAnd(
														(nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(hmfnCe))) == nil),
														func() any {
															return alAnd(
																(nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(hmfnNo))) == nil),
																func() any {
																	return alAnd(
																		alEqual(nth(
																			2,
																			xaAirRaArenaCfgProbe(
																				xaAirListToVec(
																					[]any{
																						xaAirRaMkMblk(
																							0,
																							"entry",
																							nil,
																							nil,
																							[]any{xaAirRaMkMinst("br", nil, nil, nil, 0)},
																							[]any{1, 2},
																							nil,
																						),
																						xaAirRaMkMblk(
																							1,
																							"left",
																							nil,
																							nil,
																							[]any{
																								xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
																								xaAirRaMkMinst("jump", nil, nil, nil, 0),
																							},
																							[]any{3},
																							nil,
																						),
																						xaAirRaMkMblk(
																							2,
																							"right",
																							nil,
																							nil,
																							[]any{
																								xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
																								xaAirRaMkMinst("jump", nil, nil, nil, 0),
																							},
																							[]any{3},
																							nil,
																						),
																						xaAirRaMkMblk(
																							3,
																							"join",
																							nil,
																							[]any{1},
																							[]any{
																								xaAirRaMkMinst(
																									"h.arena.exit",
																									[]any{xaAirRaMkUse(1, alSym("any"))},
																									[]any{xaAirRaMkDef(6, alSym("any"))},
																									nil,
																									33,
																								),
																								xaAirRaMkMinst("ret", []any{xaAirRaMkUse(6, alSym("any"))}, nil, nil, 0),
																							},
																							nil,
																							nil,
																						),
																					},
																				),
																			),
																		), 3),
																		func() any {
																			return xaAirRaArenaAuditTests(tx64, ta64)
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
	return arenaHandlerOk
}

// Bench-suite group 3c: normal edges into a snapshot-seeded handler are refused while unwind edges are accepted.
// local
func xaAirRaBsArenaEdge(tx64 any, ta64 any) any {
	arenaEdgeOk := alAnd(
		xaAirRaArenaEdgeRefusedP("diamond", tx64),
		func() any {
			return alAnd(
				xaAirRaArenaEdgeRefusedP("loop", tx64),
				func() any {
					return alAnd(
						xaAirRaArenaEdgeRefusedP("open", ta64),
						func() any {
							return alAnd(
								xaAirRaArenaEdgeRefusedP("reenter", tx64),
								func() any {
									return alAnd(
										xaAirRaArenaEdgeRefusedP("unreached", ta64),
										func() any {
											return alAnd(
												xaAirRaArenaEdgeRefusedP("m3", tx64),
												func() any {
													return alAnd(
														xaAirRaArenaEdgeRefusedP("m4", ta64),
														func() any {
															return (alEqual(xaAirRaArenaEdgeAirBlame("m5", tx64), 2) &&
																alEqual(xaAirRaArenaEdgeAirBlame("m5", ta64), 2) &&
																(xaAirRaArenaEdgeAirBlame("m2", tx64) == nil) &&
																alEqual(xaAirRaArenaEdgeRefusal("closed"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("fast-closed"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("a64-closed"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("m1"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("fast-m2"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("air-m1"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("a64-air-m2"), []any{true, nil}))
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
	return arenaEdgeOk
}

// Bench-suite group 4: a catch handler with non-parameter live-ins saves every callee-saved register and spills
// the handler live-in, on both targets and the fast allocator.
// local
func xaAirRaBsCatch(tx64 any, ta64 any) any {
	airCatch := "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))"
	afCatch := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airCatch))))
	mcX64 := xaAirRaFromAirFn(afCatch, tx64)
	mcA64 := xaAirRaFromAirFn(afCatch, ta64)
	rcX64 := xaAirRaAllocate(mcX64, tx64)
	rcA64 := xaAirRaAllocate(mcA64, ta64)
	rcFast := xaAirRaAllocateFast(mcX64, tx64)
	ccX64 := xaAirRaCheckResult(mcX64, tx64, rcX64)
	ccA64 := xaAirRaCheckResult(mcA64, ta64, rcA64)
	ccFast := xaAirRaCheckResult(mcX64, tx64, rcFast)
	catchOk := alAnd(
		nth(0, ccX64),
		func() any {
			return alAnd(
				nth(0, ccA64),
				func() any {
					return alAnd(
						nth(0, ccFast),
						func() any {
							return alAnd(
								xaAirRaResCountedP(rcX64),
								func() any {
									return alAnd(
										(xaListLen(xaAirRaResSavedRoots(rcA64)) == 4),
										func() any {
											return alAnd(
												(xaListLen(xaAirRaResSavedRawsave(rcA64)) == 3),
												func() any {
													return alAnd(
														(xaListLen(xaAirRaResSavedFpsave(rcA64)) == 8),
														func() any {
															return xaAirRaGcSlotP(alGet(xaAirRaResLocMap(rcX64), 0))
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
	return catchOk
}

// Bench-suite group 5: raw values live across a non-call safepoint spill to raw slots on x86-64.
// local
func xaAirRaBsRawSp(tx64 any, ta64 any) any {
	lvregs := xaAirListToVec([]any{xaAirRaMkVreg(0, "a", "val"), xaAirRaMkVreg(1, "b", "i64"), xaAirRaMkVreg(2, "c", "f64")})
	linsts := xaAirListToVec(
		[]any{
			xaAirRaMkMinst(
				"h.cons",
				[]any{xaAirRaMkUse(0, alSym("any"))},
				[]any{xaAirRaMkDef(0, alSym("any"))},
				nil,
				1,
			),
			xaAirRaMkMinst(
				"ret",
				[]any{
					xaAirRaMkUse(0, alSym("any")),
					xaAirRaMkUse(1, alSym("any")),
					xaAirRaMkUse(2, alSym("fp")),
				},
				nil,
				nil,
				0,
			),
		},
	)
	rawSpMfn := xaAirRaMkMfn(
		"raw_across_sp",
		lvregs,
		xaAirListToVec([]any{xaAirRaMkMblk(0, "entry", nil, []any{0, 1, 2}, linsts, nil, nil)}),
		true,
		nil,
		nil,
	)
	rspX64 := xaAirRaAllocate(rawSpMfn, tx64)
	rspA64 := xaAirRaAllocate(rawSpMfn, ta64)
	rawSpOk := alAnd(
		nth(0, xaAirRaCheckResult(rawSpMfn, tx64, rspX64)),
		func() any {
			return alAnd(
				nth(0, xaAirRaCheckResult(rawSpMfn, ta64, rspA64)),
				func() any {
					return alAnd(
						xaAirRaRawSlotP(alGet(xaAirRaResLocMap(rspX64), 1)),
						func() any {
							return xaAirRaRawSlotP(alGet(xaAirRaResLocMap(rspX64), 2))
						},
					)
				},
			)
		},
	)
	return rawSpOk
}

// Bench-suite group 6: RPO linearization keeps entry first and appends the unreachable block.
// local
func xaAirRaBsRpo() any {
	unrMfn := xaAirRaMkMfn(
		"unreach",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "v0", "val")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0},
					[]any{xaAirRaMkMinst("jump", nil, nil, nil, 0)},
					[]any{2},
					nil,
				),
				xaAirRaMkMblk(1, "dead", nil, nil, []any{xaAirRaMkMinst("ret", nil, nil, nil, 0)}, nil, nil),
				xaAirRaMkMblk(
					2,
					"exit",
					nil,
					nil,
					[]any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(0, alSym("any"))}, nil, nil, 0)},
					nil,
					nil,
				),
			},
		),
		nil,
		nil,
		nil,
	)
	unrOrd := xaAirRaRpoOrder(unrMfn)
	rpoOk := alEqual(unrOrd, []any{0, 2, 1})
	return rpoOk
}

// Bench-suite group 8: l.alloca frame scan offsets plus allocation of the alloca function on both targets.
// local
func xaAirRaBsAlloca(tx64 any, ta64 any) any {
	airAlloca := "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))"
	afAlloca := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airAlloca))))
	alScan := xaAirRaScanAllocas(afAlloca)
	alTot := alHead(alScan)
	alM := alTail(alScan)
	maX64 := xaAirRaFromAirFn(afAlloca, tx64)
	maA64 := xaAirRaFromAirFn(afAlloca, ta64)
	baX64 := xaAirRaBenchRun(maX64, tx64)
	baA64 := xaAirRaBenchRun(maA64, ta64)
	allocaOk := alAnd(
		(alTot == 48),
		func() any {
			return alAnd(
				alHas(alM, "b0"),
				func() any {
					return alAnd(
						(alGet(alM, "b0") == 0),
						func() any {
							return alAnd(
								alHas(alM, "b1"),
								func() any {
									return alAnd(
										(alGet(alM, "b1") == 32),
										func() any {
											return alAnd(
												nth(0, baX64),
												func() any {
													return alAnd(
														nth(1, baX64),
														func() any {
															return alAnd(nth(0, baA64), func() any { return nth(1, baA64) })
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
	return allocaOk
}

// Bench-suite groups 10 and 12: cold tailcall ordering without call-crossing poisoning, then bitmask liveness
// parity with general liveness; returns `(tailcall-ok liveness-ok)`.
// local
func xaAirRaBsTailcall(tx64 any) any {
	airTcall := "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))"
	afTc := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airTcall))))
	mtcX64 := xaAirRaFromAirFn(afTc, tx64)
	rtcX64 := xaAirRaAllocate(mtcX64, tx64)
	ctcX64 := xaAirRaCheckResult(mtcX64, tx64, rtcX64)
	tcOrd := xaAirRaResOrder(rtcX64)
	tcIvs := xaAirRaIvinfoIvs(xaAirRaResIvinfo(rtcX64))
	tcOk := alAnd(
		nth(0, ctcX64),
		func() any {
			return (alEqual(tcOrd, []any{0, 2, 1}) &&
				(xaAirRaIvinfoCalls(xaAirRaResIvinfo(rtcX64)) == nil) &&
				(alVecRef(nth(1, tcIvs), 5) == nil))
		},
	)
	livBm := xaAirRaLiveness(mtcX64, tcOrd, 0)
	livGen := xaAirRaLivenessGeneral(mtcX64, tcOrd, 0)
	livEqOk := alAnd(
		alEqual(nth(0, livBm), nth(0, livGen)),
		func() any {
			return alAnd(
				alEqual(nth(1, livBm), nth(1, livGen)),
				func() any {
					return alAnd(xaAirRaLivMultiOkP(90), func() any { return xaAirRaLivMultiOkP(180) })
				},
			)
		},
	)
	return []any{tcOk, livEqOk}
}

// Bench-suite group 11: a nogc call-crossing raw int gets a callee-saved root register, and the checker rejects
// the same plan when the frame is counted.
// local
func xaAirRaBsRawRoot(tx64 any) any {
	ngVregs := xaAirListToVec([]any{xaAirRaMkVreg(0, "a", "i64"), xaAirRaMkVreg(1, "b", "i64")})
	ngInsts := xaAirListToVec(
		[]any{
			xaAirRaMkMinst(
				"call.rt",
				[]any{xaAirRaMkUse(0, []any{alSym("fixed"), "rdi"})},
				[]any{xaAirRaMkDef(0, []any{alSym("fixed"), "rax"})},
				xaAirRaTgtAllCaller(tx64),
				2,
			),
			xaAirRaMkMinst(
				"l.add",
				[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(1, alSym("any"))},
				[]any{xaAirRaMkDef(0, alSym("any"))},
				nil,
				0,
			),
			xaAirRaMkMinst("ret", []any{xaAirRaMkUse(0, []any{alSym("fixed"), "rax"})}, nil, nil, 0),
		},
	)
	ngMfn := xaAirRaMkMfn(
		"nogc_raw_root",
		ngVregs,
		xaAirListToVec([]any{xaAirRaMkMblk(0, "entry", nil, []any{0, 1}, ngInsts, nil, nil)}),
		nil,
		nil,
		nil,
	)
	rngX64 := xaAirRaAllocate(ngMfn, tx64)
	cngX64 := xaAirRaCheckResult(ngMfn, tx64, rngX64)
	locB := alGet(xaAirRaResLocMap(rngX64), 1)
	badNgRes := []any{
		alSym("ra-result"),
		alSym("full"),
		"x86-64",
		xaAirRaResLocMap(rngX64),
		xaAirRaResLocVec(rngX64),
		true,
		1,
		[]any{alCons(0, locB)},
		nil,
		nil,
		0,
		16,
		nil,
		nil,
		nil,
		xaAirRaResOrder(rngX64),
		xaAirRaResIvinfo(rngX64),
	}
	negRawRoot := xaAirRaCheckResult(ngMfn, tx64, badNgRes)
	rawRootOk := alAnd(
		nth(0, cngX64),
		func() any {
			return alAnd(
				(!alTruthy(xaAirRaResCountedP(rngX64))),
				func() any {
					return alAnd(
						stringp(locB),
						func() any {
							return alAnd(
								xaAirRaTgtIsRootP(tx64, locB),
								func() any {
									return alAnd(
										xaAirRaInListP(locB, xaAirRaResSavedRoots(rngX64)),
										func() any {
											return (nth(0, negRawRoot) == nil)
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
	return rawRootOk
}

// AArch64 cold-safepoint call fixture (W13-A): a `val`, an `i64` and an `f64` live across one MIR instruction `op`
// with flags `fl` and clobbers `clobs`, all three consumed after it.
// local
func xaAirRaBsCspA64Mfn(op any, fl any, clobs any) any {
	return xaAirRaMkMfn(
		"csp_a64",
		xaAirListToVec(
			[]any{
				xaAirRaMkVreg(0, "v", "val"),
				xaAirRaMkVreg(1, "n", "i64"),
				xaAirRaMkVreg(2, "d", "f64"),
				xaAirRaMkVreg(3, "r", "val"),
				xaAirRaMkVreg(4, "s", "i64"),
			},
		),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					true,
					[]any{0, 1, 2},
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst(op, nil, []any{xaAirRaMkDef(3, []any{alSym("fixed"), "x0"})}, clobs, fl),
							xaAirRaMkMinst(
								"l.add",
								[]any{
									xaAirRaMkUse(0, alSym("any")),
									xaAirRaMkUse(1, alSym("any")),
									xaAirRaMkUse(2, alSym("any")),
									xaAirRaMkUse(3, alSym("any")),
								},
								[]any{xaAirRaMkDef(4, alSym("any"))},
								nil,
								0,
							),
							xaAirRaMkMinst("ret", []any{xaAirRaMkUse(4, []any{alSym("fixed"), "x0"})}, nil, nil, 0),
						},
					),
					nil,
					nil,
				),
			},
		),
		true,
		nil,
		nil,
	)
}

// True when the post-RA checker rejects the allocation of the fixture with MIR instruction `op` / `fl` / `clobs`.
// local
func xaAirRaBsCspA64RejP(op any, fl any, clobs any, ta64 any) any {
	m := xaAirRaBsCspA64Mfn(op, fl, clobs)
	return (nth(0, xaAirRaCheckResult(m, ta64, xaAirRaAllocate(m, ta64))) == nil)
}

// Bench-suite group (W13-A): an AArch64 cold-safepoint `call` (flags 259, no clobbers) keeps its three crossing values
// in caller-saved registers with GC (`val`) and raw (`i64`, `f64`) save slots in a counted frame and passes the
// post-RA checker, which rejects the flag on `call.clo`, on a call without its safepoint bit, on a call with clobbers
// and a GC save slot in a forged uncounted result.
// local
func xaAirRaBsCspA64(ta64 any) any {
	mfn := xaAirRaBsCspA64Mfn("call", 259, nil)
	res := xaAirRaAllocate(mfn, ta64)
	plan := xaAirRaResSavePlan(res)
	ents := func() any { if pairp(plan) { return alTail(alHead(plan)) }; return nil }()
	return alAnd(
		nth(0, xaAirRaCheckResult(mfn, ta64, res)),
		func() any {
			return alAnd(
				xaAirRaResCountedP(res),
				func() any {
					return alAnd(
						(xaListLen(ents) == 3),
						func() any {
							return alAnd(
								xaAirRaChkEntsHaveGcP(ents),
								func() any {
									return alAnd(
										xaAirRaBsCspA64RejP("call.clo", 259, nil, ta64),
										func() any {
											return alAnd(
												xaAirRaBsCspA64RejP("call", 258, nil, ta64),
												func() any {
													return alAnd(
														xaAirRaBsCspA64RejP("call", 259, []any{"x0"}, ta64),
														func() any {
															return (nth(0, xaAirRaCheckResult(mfn, ta64, xaAirRaTResWith(res, 5, nil))) == nil)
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

// Bench-suite group 13: cold-safepoint plan checker accepts real plans and rejects forged raw-save plans; a nogc cold
// safepoint (flag 256 alone) keeps its frame uncounted, and a GC-capable one (flag 257) needs a counted frame.
// local
func xaAirRaBsCsp(tx64 any) any {
	csMfn := xaAirRaMkMfn(
		"csp_neg",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "x", "i64"), xaAirRaMkVreg(1, "p", "ptr")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0},
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(1, alSym("any"))}, []any{"rax", "rcx"}, 257),
							xaAirRaMkMinst("ret", []any{xaAirRaMkUse(0, alSym("any"))}, nil, nil, 0),
						},
					),
					nil,
					nil,
				),
			},
		),
		true,
		nil,
		nil,
	)
	csRes := xaAirRaAllocate(csMfn, tx64)
	csReg := alGet(xaAirRaResLocMap(csRes), 0)
	csBad := xaAirRaTResWith(
		xaAirRaTResWith(csRes, 10, 0),
		17,
		[]any{alCons(2, []any{[]any{csReg, []any{alSym("raw-slot"), -5}, alSym("raw-int")}})},
	)
	bsMfn := xaAirRaBsCspBareMfn(256)
	bsRes := xaAirRaAllocate(bsMfn, tx64)
	bsBad := []any{
		alSym("ra-result"),
		alSym("full"),
		"x86-64",
		alPut(alPut(alPut(map[any]any{}, 0, []any{alSym("raw-slot"), 0}), 1, "rbx"), 2, "rax"),
		[]any{[]any{alSym("raw-slot"), 0}, "rbx", "rax"},
		nil,
		0,
		[]any{"rbx"},
		nil,
		nil,
		16,
		16,
		nil,
		nil,
		nil,
		[]any{0},
		xaAirRaBuildIntervalsCore(bsMfn, []any{0}, []any{nil}, []any{nil}, true),
		nil,
	}
	cspOk := alAnd(
		nth(0, xaAirRaCheckResult(csMfn, tx64, csRes)),
		func() any {
			return alAnd(
				stringp(csReg),
				func() any {
					return alAnd(
						(nth(0, xaAirRaCheckResult(csMfn, tx64, csBad)) == nil),
						func() any {
							return alAnd(
								nth(0, xaAirRaCheckResult(bsMfn, tx64, bsRes)),
								func() any {
									return alAnd(
										(!alTruthy(xaAirRaResCountedP(bsRes))),
										func() any {
											return alAnd(
												nth(0, xaAirRaCheckResult(bsMfn, tx64, bsBad)),
												func() any {
													return alAnd(
														(nth(0, xaAirRaCheckResult(xaAirRaBsCspBareMfn(257), tx64, bsBad)) == nil),
														func() any {
															return alAnd(
																xaAirRaBsCspUncountedP(xaAirRaBsCspPressMfn(16, nil), xaAirRaTargetX64Nhr()),
																func() any {
																	return xaAirRaBsCspUncountedP(xaAirRaBsCspPressMfn(16, true), xaAirRaTargetX64Nhr())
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
	return cspOk
}

// One-block function `v`, `n` live across an `l.alloc` cold safepoint with MIR flags `fl` and slot 4 clear.
// local
func xaAirRaBsCspBareMfn(fl any) any {
	return xaAirRaMkMfn(
		"csp_bare",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "v", "val"), xaAirRaMkVreg(1, "n", "i64"), xaAirRaMkVreg(2, "p", "ptr")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0, 1},
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(2, alSym("any"))}, []any{"rax", "rcx"}, fl),
							xaAirRaMkMinst(
								"ret",
								[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(1, alSym("any"))},
								nil,
								nil,
								0,
							),
						},
					),
					nil,
					nil,
				),
			},
		),
		nil,
		nil,
		nil,
	)
}

// Vals `v0..v{n-1}` defined in order, then a nogc cold-block call (MIR flags 258) they all cross before `ret` reads
// them; `two-p` puts the `ret` in a second block. With more vals than GPRs some spill.
// local
func xaAirRaBsCspPressMfn(n any, twoP any) any {
	defs := xaAirRaBsCspInsts(0, n, alSym("def"), nil)
	csp := xaAirRaMkMinst("call.rt", nil, nil, nil, 258)
	ret := xaAirRaMkMinst("ret", xaAirRaBsCspInsts(0, n, alSym("use"), nil), nil, nil, 0)
	return xaAirRaMkMfn(
		"csp_press",
		xaAirListToVec(xaAirRaBsCspInsts(0, n, alSym("vreg"), nil)),
		xaAirListToVec(
			func() any {
				if alTruthy(twoP) {
					return []any{
						xaAirRaMkMblk(
							0,
							"entry",
							nil,
							nil,
							xaAirListToVec(xaAppendFast(defs, []any{csp, xaAirRaMkMinst("jump", nil, nil, nil, 0)})),
							[]any{1},
							nil,
						),
						xaAirRaMkMblk(1, "exit", nil, nil, xaAirListToVec([]any{ret}), nil, nil),
					}
				} else {
					return []any{
						xaAirRaMkMblk(
							0,
							"entry",
							nil,
							nil,
							xaAirListToVec(xaAppendFast(defs, []any{csp, ret})),
							nil,
							nil,
						),
					}
				}
			}(),
		),
		nil,
		nil,
		nil,
	)
}

// Per val `i` in [i, n): its vreg, defining `h.const` or use operand (`kind` `'vreg`, `'def` or `'use`), in order.
// local
func xaAirRaBsCspInsts(i any, n any, kind any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirRaBsCspInsts(
			alWrap((i + 1)),
			n,
			kind,
			alCons(func() any {
				if alEq(kind, alSym("vreg")) {
					return xaAirRaMkVreg(i, alCat("v", alStr(i)), "val")
				} else if alEq(kind, alSym("def")) {
					return xaAirRaMkMinst("h.const", nil, []any{xaAirRaMkDef(i, alSym("any"))}, nil, 0)
				} else {
					return xaAirRaMkUse(i, alSym("any"))
				}
			}(), acc),
		)
	}
}

// Both allocators keep `mfn` (nogc cold safepoints only) uncounted with no GC slot although vals spill, so the x86-64
// no-heap-regs target may keep `r12`/`r13` (a counted frame would need them pinned), and the checker accepts both.
// local
func xaAirRaBsCspUncountedP(mfn any, tgt any) any {
	full := xaAirRaAllocate(mfn, tgt)
	fast := xaAirRaAllocateFast(mfn, tgt)
	return alAnd(
		(!alTruthy(xaAirRaResCountedP(full))),
		func() any {
			return alAnd(
				(xaAirRaResNGcSlots(full) == 0),
				func() any {
					return alAnd(
						xaAirRaBsCspRawValP(0, alLen(alVecRef(mfn, 2)), xaAirRaResLocMap(full)),
						func() any {
							return alAnd(
								nth(0, xaAirRaCheckResult(mfn, tgt, full)),
								func() any {
									return alAnd(
										(!alTruthy(xaAirRaResCountedP(fast))),
										func() any {
											return alAnd(
												(xaAirRaResNGcSlots(fast) == 0),
												func() any {
													return nth(0, xaAirRaCheckResult(mfn, tgt, fast))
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

// True when some vreg in [i, n) has a raw stack slot in `loc-map` (the pressure spilled a val).
// local
func xaAirRaBsCspRawValP(i any, n any, locMap any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirRaRawSlotP(alGet(locMap, i))) {
		return true
	} else {
		return xaAirRaBsCspRawValP(alWrap((i + 1)), n, locMap)
	}
}

// Bench-suite fast-RA arena-exit scrubbing fixture (cold sibling laid out last); returns
// `(ok check-x64 check-a64)`.
// local
func xaAirRaBsFastAe(tx64 any, ta64 any) any {
	fastAeMfn := xaAirRaMkMfn(
		"fast_ae_cold",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "a", "val"), xaAirRaMkVreg(1, "b", "val"), xaAirRaMkVreg(2, "r", "val")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					nil,
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 257),
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(1, alSym("any"))}, nil, 257),
							xaAirRaMkMinst("br", []any{xaAirRaMkUse(0, alSym("any"))}, nil, nil, 0),
						},
					),
					[]any{1, 2},
					nil,
				),
				xaAirRaMkMblk(
					1,
					"mid",
					nil,
					nil,
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst(
								"h.arena.exit",
								[]any{xaAirRaMkUse(0, alSym("any"))},
								[]any{xaAirRaMkDef(2, alSym("any"))},
								nil,
								33,
							),
							xaAirRaMkMinst("jmp", nil, nil, nil, 0),
						},
					),
					[]any{3},
					nil,
				),
				xaAirRaMkMblk(
					2,
					"cold",
					true,
					nil,
					xaAirListToVec([]any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(1, alSym("any"))}, nil, nil, 0)}),
					nil,
					nil,
				),
				xaAirRaMkMblk(
					3,
					"exit",
					nil,
					nil,
					xaAirListToVec([]any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(2, alSym("any"))}, nil, nil, 0)}),
					nil,
					nil,
				),
			},
		),
		true,
		nil,
		nil,
	)
	fastAeX64 := xaAirRaAllocateFast(fastAeMfn, tx64)
	fastAeA64 := xaAirRaAllocateFast(fastAeMfn, ta64)
	fastAeChkX64 := xaAirRaCheckResult(fastAeMfn, tx64, fastAeX64)
	fastAeChkA64 := xaAirRaCheckResult(fastAeMfn, ta64, fastAeA64)
	fastAeIv := xaAirRaResIvinfo(fastAeX64)
	fastAeLinPlan := xaAirRaBuildScrubPlan(
		xaAirRaIvinfoArenaExits(fastAeIv),
		xaAirRaIvinfoIvs(fastAeIv),
		xaAirRaResLocMap(fastAeX64),
		tx64,
		nil,
	)
	fastAeB0Plan := xaAirRaBuildScrubPlanFast(
		xaAirRaIvinfoArenaExits(fastAeIv),
		alVecRef(fastAeMfn, 3),
		xaAirRaResOrder(fastAeX64),
		xaAirRaIvinfoBlkSpans(fastAeIv),
		xaAirRaIvinfoIvs(fastAeIv),
		xaAirRaResLocMap(fastAeX64),
		tx64,
		0,
		0,
		nil,
	)
	fastAeOk := alAnd(
		alEqual(xaAirRaResOrder(fastAeX64), []any{0, 1, 3, 2}),
		func() any {
			return alAnd(
				alEqual(xaAirRaResOrder(fastAeA64), []any{0, 1, 3, 2}),
				func() any {
					return alAnd(
						nth(0, fastAeChkX64),
						func() any {
							return alAnd(
								nth(0, fastAeChkA64),
								func() any {
									return (alEqual(fastAeB0Plan, fastAeLinPlan) &&
										(!(alEqual(xaAirRaResScrubPlan(fastAeX64), fastAeLinPlan))))
								},
							)
						},
					)
				},
			)
		},
	)
	return []any{fastAeOk, fastAeChkX64, fastAeChkA64}
}

// Bench-suite arena-CFG catch-handler snapshot fixture: the handler gets the outer region stack and the outer exit
// scrubs the dead outer-arena value on both allocators and targets.
// local
func xaAirRaBsCatchArenaSnap(tx64 any, ta64 any) any {
	ceArMfn := xaAirRaMkMfn(
		"catch_arena_snap",
		xaAirListToVec(
			[]any{
				xaAirRaMkVreg(0, "d0", "val"),
				xaAirRaMkVreg(1, "in_r", "val"),
				xaAirRaMkVreg(2, "out_r", "val"),
			},
		),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{
						xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
						xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 257),
						xaAirRaMkMinst("h.catch.enter", nil, nil, nil, 65),
						xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
						xaAirRaMkMinst("jump", nil, nil, nil, 0),
					},
					[]any{1, 4},
					[]any{1},
					nil,
					[]any{alCons(2, 4)},
				),
				xaAirRaMkMblkHn(
					1,
					"inner_a",
					nil,
					nil,
					nil,
					[]any{xaAirRaMkMinst("call", nil, nil, nil, 3), xaAirRaMkMinst("jump", nil, nil, nil, 0)},
					[]any{2, 4},
					[]any{2},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					2,
					"inner_b",
					nil,
					nil,
					nil,
					[]any{
						xaAirRaMkMinst(
							"h.arena.exit",
							[]any{xaAirRaMkUse(0, alSym("any"))},
							[]any{xaAirRaMkDef(1, alSym("any"))},
							nil,
							33,
						),
						xaAirRaMkMinst("h.catch.exit", nil, nil, nil, 129),
						xaAirRaMkMinst("jump", nil, nil, nil, 0),
					},
					[]any{3},
					[]any{3},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					3,
					"join_exit",
					nil,
					nil,
					nil,
					[]any{
						xaAirRaMkMinst(
							"h.arena.exit",
							[]any{xaAirRaMkUse(1, alSym("any"))},
							[]any{xaAirRaMkDef(2, alSym("any"))},
							nil,
							33,
						),
						xaAirRaMkMinst("ret", []any{xaAirRaMkUse(2, alSym("any"))}, nil, nil, 0),
					},
					nil,
					nil,
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					4,
					"catch_h",
					true,
					true,
					nil,
					[]any{xaAirRaMkMinst("jump", nil, nil, nil, 0)},
					[]any{3},
					[]any{3},
					nil,
					nil,
				),
			},
		),
		true,
		true,
		nil,
	)
	ceArCfg := xaAirRaComputeArenaCfg(xaAirRaMfnBlks(ceArMfn), xaAirRaLinOrder(ceArMfn))
	ceArX64 := xaAirRaAllocate(ceArMfn, tx64)
	ceArA64 := xaAirRaAllocate(ceArMfn, ta64)
	ceArFx64 := xaAirRaAllocateFast(ceArMfn, tx64)
	ceArFa64 := xaAirRaAllocateFast(ceArMfn, ta64)
	ceArOk := alAnd(
		alEqual(alGet(alTail(ceArCfg), 4), []any{1}),
		func() any {
			return alAnd(
				alEqual(alGet(alTail(ceArCfg), 3), []any{1}),
				func() any {
					return alAnd(
						nth(0, xaAirRaCheckResult(ceArMfn, tx64, ceArX64)),
						func() any {
							return alAnd(
								nth(0, xaAirRaCheckResult(ceArMfn, ta64, ceArA64)),
								func() any {
									return alAnd(
										nth(0, xaAirRaCheckResult(ceArMfn, tx64, ceArFx64)),
										func() any {
											return alAnd(
												nth(0, xaAirRaCheckResult(ceArMfn, ta64, ceArFa64)),
												func() any {
													return alAnd(
														xaAirRaInListP(
															alGet(xaAirRaResLocMap(ceArX64), 0),
															nth(1, nth(1, xaAirRaResScrubPlan(ceArX64))),
														),
														func() any {
															return xaAirRaInListP(
																alGet(xaAirRaResLocMap(ceArA64), 0),
																nth(1, nth(1, xaAirRaResScrubPlan(ceArA64))),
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
	return ceArOk
}

// AIR-L fixture for the remat group: six fixnum, a nil and a negative constant all live across two calls.
func xaAirRaBsRematSrc() any {
	return alCat("(func rm_hp ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) ", "(= (c1 val) (h.const (i 101)) (facts fix)) (= (c2 val) (h.const (i 102)) (facts fix)) ", "(= (c3 val) (h.const (i 103)) (facts fix)) (= (c4 val) (h.const (i 104)) (facts fix)) ", "(= (c5 val) (h.const (i 105)) (facts fix)) (= (c6 val) (h.const (i 106)) (facts fix)) ", "(= (c7 val) (h.const nil)) (= (c8 val) (h.const (i -7))) ", "(= (r1 val) (call g x)) (= (r2 val) (call g r1)) ", "(= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g6 c7 c8 c1 c2 c3 r2)) ", "(= (s3 val) (call g6 c4 c5 c6 c7 c8 s1)) (= (s4 val) (call g6 s2 s3 c1 c2 c3 c4)) (ret s4)))")
}

// One target's remat check: the chosen allocation is the split function, its frame is strictly smaller than the
// spilling allocation's, the post-RA checker accepts it, and no surviving `h.const` vreg lives in a stack slot.
func xaAirRaBsRematOkP(airFn any, mir0 any, rm any, target any) any {
	ra0 := xaAirRaAllocate(nth(0, mir0), target)
	fn1 := nth(0, rm)
	mfn1 := nth(0, nth(1, rm))
	ra1 := nth(2, rm)
	sc := xaAirRaRematScanBlks(
		xaAirFnBlocks(fn1),
		0,
		alLen(xaAirFnBlocks(fn1)),
		xaAirRaTgtName(target),
		map[any]any{},
		map[any]any{},
	)
	left := xaAirRaRematSpilled(
		alVecRef(mfn1, 2),
		0,
		alLen(alVecRef(mfn1, 2)),
		xaAirRaResLocMap(ra1),
		nth(0, sc),
		map[any]any{},
		map[any]any{},
	)
	return ((!(alEq(fn1, airFn))) &&
		(xaAirRaResTotalFrameBytes(ra1) < xaAirRaResTotalFrameBytes(ra0)) &&
		(xaAirRaResNGcSlots(ra1) < xaAirRaResNGcSlots(ra0)) &&
		(!(alHead(xaAirRaCheckResult(mfn1, target, ra1)) == nil)) &&
		(alLen(left) == 0))
}

// AIR-L fixture whose six constants cross calls only in an intermediate block, so the pre-allocation split leaves
// them and the allocator's spills drive the rematerializing retry.
func xaAirRaBsRematSrc2() any {
	return alCat("(func rm_mid ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) ", "(= (c1 val) (h.const (i 11)) (facts fix)) (= (c2 val) (h.const (i 12)) (facts fix)) ", "(= (c3 val) (h.const (i 13)) (facts fix)) (= (c4 val) (h.const (i 14)) (facts fix)) ", "(= (c5 val) (h.const nil)) (= (c6 val) (h.const (i -3))) (jump (mid))) ", "(block mid () (= (r1 val) (call g x)) (= (r2 val) (call g r1)) (jump (use r2))) ", "(block use ((p val)) (= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g2 p s1)) (ret s2)))")
}

// The backends' rematerializing allocation (xa-be-x64-ra-remat / xa-be-a64-ra-remat) over the generic AIR -> MIR
// bridge: pre-allocation split, allocation, then one spill-driven retry kept when the frame is no larger.
func xaAirRaBsRematRun(airFn0 any, target any) any {
	airFn := xaAirRaRematPresplit(airFn0, target)
	mfn0 := xaAirRaFromAirFn(airFn, target)
	ra0 := xaAirRaAllocate(mfn0, target)
	fn1 := xaAirRaRematFn(airFn, mfn0, ra0, target)
	if (fn1 == nil) {
		return []any{airFn, []any{mfn0}, ra0}
	} else {
		mfn1 := xaAirRaFromAirFn(fn1, target)
		ra1 := xaAirRaAllocate(mfn1, target)
		if alTruthy(xaAirRaRematBetterP(ra0, ra1)) {
			return []any{fn1, []any{mfn1}, ra1}
		} else {
			return []any{airFn, []any{mfn0}, ra0}
		}
	}
}

// Bench-suite group: constants live across calls on x86-64 and AArch64 are rematerialized at their uses, by the
// pre-allocation split (fixture 1) and by the spill-driven retry (fixture 2), removing GC slots with a clean post-RA
// check.
func xaAirRaBsRemat(tx64 any, ta64 any) any {
	f1 := alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaAirRaBsRematSrc()))))
	f2 := alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaAirRaBsRematSrc2()))))
	return alAnd(
		xaAirRaBsRematOkP(f1, []any{xaAirRaFromAirFn(f1, tx64)}, xaAirRaBsRematRun(f1, tx64), tx64),
		func() any {
			return alAnd(
				xaAirRaBsRematOkP(f1, []any{xaAirRaFromAirFn(f1, ta64)}, xaAirRaBsRematRun(f1, ta64), ta64),
				func() any {
					return alAnd(
						alEq(xaAirRaRematPresplit(f2, tx64), f2),
						func() any {
							return alAnd(
								alEq(xaAirRaRematPresplit(f2, ta64), f2),
								func() any {
									return alAnd(
										xaAirRaBsRematOkP(f2, []any{xaAirRaFromAirFn(f2, tx64)}, xaAirRaBsRematRun(f2, tx64), tx64),
										func() any {
											return xaAirRaBsRematOkP(f2, []any{xaAirRaFromAirFn(f2, ta64)}, xaAirRaBsRematRun(f2, ta64), ta64)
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

// Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
func xaAirRaBenchSuite() any {
	tx64 := xaAirRaTargetX64()
	ta64 := xaAirRaTargetA64()
	pcs := xaAirRaBsParcopy()
	pc1 := nth(0, pcs)
	pc2 := nth(1, pcs)
	pc3 := nth(2, pcs)
	pcA64SimdFpOk := nth(3, pcs)
	pcErrTmp := nth(4, pcs)
	pcErrDup := nth(5, pcs)
	bridge := xaAirRaBsAirBridge(tx64, ta64)
	bAirX64 := nth(0, bridge)
	bAirA64 := nth(1, bridge)
	negChk := nth(2, bridge)
	arenaNestedOk := xaAirRaBsArenaNested(tx64)
	arenaHandlerOk := xaAirRaBsArenaHandler(tx64, ta64)
	arenaEdgeOk := xaAirRaBsArenaEdge(tx64, ta64)
	catchOk := xaAirRaBsCatch(tx64, ta64)
	rawSpOk := xaAirRaBsRawSp(tx64, ta64)
	rpoOk := xaAirRaBsRpo()
	allocaOk := xaAirRaBsAlloca(tx64, ta64)
	stress := xaAirRaGenStressMfn(100, 10)
	bStressX64 := xaAirRaBenchRun(stress, tx64)
	bStressA64 := xaAirRaBenchRun(stress, ta64)
	tcl := xaAirRaBsTailcall(tx64)
	tcOk := nth(0, tcl)
	livEqOk := nth(1, tcl)
	rawRootOk := xaAirRaBsRawRoot(tx64)
	cspOk := xaAirRaBsCsp(tx64)
	cspA64Ok := xaAirRaBsCspA64(ta64)
	ccChainOk := alAnd(
		xaAirRaCcdTestP(),
		func() any {
			return alAnd(
				xaAirRaCcChainOkP(64, tx64),
				func() any {
					return alAnd(
						xaAirRaCcChainOkP(65, tx64),
						func() any {
							return alAnd(xaAirRaCcChainOkP(64, ta64), func() any { return xaAirRaCcChainOkP(65, ta64) })
						},
					)
				},
			)
		},
	)
	fae := xaAirRaBsFastAe(tx64, ta64)
	fastAeOk := nth(0, fae)
	fastAeChkX64 := nth(1, fae)
	fastAeChkA64 := nth(2, fae)
	ceArOk := xaAirRaBsCatchArenaSnap(tx64, ta64)
	rematOk := xaAirRaBsRemat(tx64, ta64)
	rematF64Ok := xaAirRaBsRematF64(tx64, ta64)
	loopCoOk := xaAirRaBsLoopCoalesce(tx64, ta64)
	return []any{
		alAnd(
			pc1,
			func() any {
				return alAnd(
					pc2,
					func() any {
						return alAnd(
							pc3,
							func() any {
								return alAnd(
									pcA64SimdFpOk,
									func() any {
										return alAnd(
											pcErrTmp,
											func() any {
												return alAnd(
													pcErrDup,
													func() any {
														return alAnd(
															nth(0, bAirX64),
															func() any {
																return alAnd(
																	nth(1, bAirX64),
																	func() any {
																		return alAnd(
																			nth(0, bAirA64),
																			func() any {
																				return alAnd(
																					nth(1, bAirA64),
																					func() any {
																						return alAnd(
																							arenaNestedOk,
																							func() any {
																								return alAnd(
																									arenaHandlerOk,
																									func() any {
																										return alAnd(
																											arenaEdgeOk,
																											func() any {
																												return alAnd(
																													catchOk,
																													func() any {
																														return alAnd(
																															rawSpOk,
																															func() any {
																																return alAnd(
																																	rpoOk,
																																	func() any {
																																		return alAnd(
																																			allocaOk,
																																			func() any {
																																				return alAnd(
																																					tcOk,
																																					func() any {
																																						return alAnd(
																																							rawRootOk,
																																							func() any {
																																								return alAnd(
																																									livEqOk,
																																									func() any {
																																										return alAnd(
																																											cspOk,
																																											func() any {
																																												return alAnd(
																																													cspA64Ok,
																																													func() any {
																																														return alAnd(
																																															ccChainOk,
																																															func() any {
																																																return alAnd(
																																																	fastAeOk,
																																																	func() any {
																																																		return alAnd(
																																																			ceArOk,
																																																			func() any {
																																																				return alAnd(
																																																					rematOk,
																																																					func() any {
																																																						return alAnd(
																																																							rematF64Ok,
																																																							func() any {
																																																								return alAnd(
																																																									loopCoOk,
																																																									func() any {
																																																										return alAnd(
																																																											xaAirRaSpillHomesTest(),
																																																											func() any {
																																																												return alAnd(
																																																													xaAirRaCompactCrossingTest(tx64),
																																																													func() any {
																																																														return alAnd(
																																																															xaAirRaCompactCrossingTest(ta64),
																																																															func() any {
																																																																return alAnd(
																																																																	(nth(0, negChk) == nil),
																																																																	func() any {
																																																																		return alAnd(
																																																																			nth(0, bStressX64),
																																																																			func() any {
																																																																				return alAnd(
																																																																					nth(1, bStressX64),
																																																																					func() any {
																																																																						return alAnd(nth(0, bStressA64), func() any { return nth(1, bStressA64) })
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
					},
				)
			},
		),
		[]any{alSym("parcopy"), pc1, pc2, pc3, pcA64SimdFpOk, pcErrTmp, pcErrDup},
		[]any{alSym("air-x64"), nth(0, bAirX64), nth(1, bAirX64), nth(4, bAirX64)},
		[]any{alSym("air-a64"), nth(0, bAirA64), nth(1, bAirA64), nth(4, bAirA64)},
		[]any{alSym("nested-arena"), arenaNestedOk},
		[]any{alSym("arena-handler"), arenaHandlerOk},
		[]any{alSym("arena-edge"), arenaEdgeOk},
		[]any{alSym("catch"), catchOk},
		[]any{alSym("raw-sp"), rawSpOk},
		[]any{alSym("rpo"), rpoOk},
		[]any{alSym("alloca"), allocaOk},
		[]any{alSym("tailcall-rpo"), tcOk},
		[]any{alSym("raw-root"), rawRootOk},
		[]any{alSym("liv-bm-eq"), livEqOk},
		[]any{alSym("cc-chain"), ccChainOk},
		[]any{alSym("fast-ae"), fastAeOk, fastAeChkX64, fastAeChkA64},
		[]any{alSym("catch-arena-snap"), ceArOk},
		[]any{alSym("remat"), rematOk},
		[]any{alSym("remat-f64"), rematF64Ok},
		[]any{alSym("loop-coalesce"), loopCoOk},
		[]any{alSym("csp-a64"), cspA64Ok},
		[]any{alSym("neg-caught"), (nth(0, negChk) == nil)},
		[]any{alSym("stress-x64"), bStressX64},
		[]any{alSym("stress-a64"), bStressA64},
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

