// [Alien pure view (go) | 145 fns, 0 structs | 0 effectful]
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

// Counts the number of active arena frames currently nested on a LIFO region stack.
func xaAirVStackArenaDepth(rstk any, acc any) any {
	if (rstk == nil) {
		return acc
	} else if alEq(alHead(rstk), alSym("arena")) {
		return xaAirVStackArenaDepth(alTail(rstk), alWrap((acc + 1)))
	} else {
		return xaAirVStackArenaDepth(alTail(rstk), acc)
	}
}

// Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil.
func xaAirVStackCatchFrame(rstk any) any {
	if (rstk == nil) {
		return nil
	} else if (pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) {
		return alHead(rstk)
	} else {
		return xaAirVStackCatchFrame(alTail(rstk))
	}
}

// Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`.
func xaAirVStackCatchArenaDepth(rstk any) any {
	if (rstk == nil) {
		return 0
	} else if (pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) {
		return xaAirVStackArenaDepth(alTail(rstk), 0)
	} else {
		return xaAirVStackCatchArenaDepth(alTail(rstk))
	}
}

// Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site.
func xaAirVCheckLateCatchVars(vars any, ceBlk any, ceIdx any, valtbl any, fnName any, blkName any, src any, errs any) any {
	if (vars == nil) {
		return errs
	} else {
		vn := alHead(vars)
		ve := xaAirVValEntry(vn, valtbl)
		if (ve == nil) {
			return xaAirVCheckLateCatchVars(alTail(vars), ceBlk, ceIdx, valtbl, fnName, blkName, src, errs)
		} else {
			defBlk := nth(3, ve)
			defIdx := nth(4, ve)
			if ((defBlk == ceBlk) && (defIdx >= ceIdx)) {
				return xaAirVCheckLateCatchVars(
					alTail(vars),
					ceBlk,
					ceIdx,
					valtbl,
					fnName,
					blkName,
					src,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						alCat("Catch handler uses value ", alCat(alStr(vn), " defined after h.catch.enter")),
					),
				)
			} else {
				return xaAirVCheckLateCatchVars(alTail(vars), ceBlk, ceIdx, valtbl, fnName, blkName, src, errs)
			}
		}
	}
}

// Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions.
func xaAirVCheckLateHandlerBlk(hblk any, ceBlk any, ceIdx any, valtbl any, fnName any, errs any) any {
	bname := xaAirBlkName(hblk)
	insts := xaAirBlkInsts(hblk)
	n := xaAirVNinsts(insts)
	e1 := xaAirVCheckLateHandlerInsts(insts, 0, n, ceBlk, ceIdx, valtbl, fnName, bname, errs)
	term := xaAirBlkTerm(hblk)
	if (term == nil) {
		return e1
	} else {
		return xaAirVCheckLateCatchVars(
			xaAirVTermVars(term),
			ceBlk,
			ceIdx,
			valtbl,
			fnName,
			bname,
			xaAirTermSrc(term),
			e1,
		)
	}
}

// Checks all instructions in a handler-reachable block for illegal late-catch variable uses.
func xaAirVCheckLateHandlerInsts(insts any, i any, n any, ceBlk any, ceIdx any, valtbl any, fnName any, blkName any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		inst := xaAirVInstAt(insts, i)
		return xaAirVCheckLateHandlerInsts(
			insts,
			alWrap((i + 1)),
			n,
			ceBlk,
			ceIdx,
			valtbl,
			fnName,
			blkName,
			xaAirVCheckLateCatchVars(
				xaAirVInstVars(inst),
				ceBlk,
				ceIdx,
				valtbl,
				fnName,
				blkName,
				xaAirInstSrc(inst),
				errs,
			),
		)
	}
}

// Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set.
func xaAirVPushUnvisited(succs any, wl any, visited any) any {
	if (succs == nil) {
		return alCons(wl, visited)
	} else {
		s := alHead(succs)
		if alTruthy(xaSbHasP(s, visited)) {
			return xaAirVPushUnvisited(alTail(succs), wl, visited)
		} else {
			return xaAirVPushUnvisited(alTail(succs), alCons(s, wl), xaSbPut(s, true, visited))
		}
	}
}

// Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses.
func xaAirVCheckLateHandlerWl(wl any, visited any, ceBlk any, ceIdx any, blocks any, succsM any, valtbl any, fnName any, errs any) any {
	if (wl == nil) {
		return errs
	} else {
		bid := alHead(wl)
		rem := alTail(wl)
		blk := xaAirVBlkAt(blocks, bid)
		e1 := xaAirVCheckLateHandlerBlk(blk, ceBlk, ceIdx, valtbl, fnName, errs)
		succs := xaSbGetVal(bid, succsM)
		pr := xaAirVPushUnvisited(succs, rem, visited)
		return xaAirVCheckLateHandlerWl(
			alHead(pr),
			alTail(pr),
			ceBlk,
			ceIdx,
			blocks,
			succsM,
			valtbl,
			fnName,
			e1,
		)
	}
}

// Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses.
func xaAirVCheckLateHandlerReach(hid any, ceBlk any, ceIdx any, blocks any, succsM any, valtbl any, fnName any, errs any) any {
	if (hid == ceBlk) {
		return errs
	} else {
		vis := xaSbPut(hid, true, xaSbPut(ceBlk, true, map[any]any{}))
		return xaAirVCheckLateHandlerWl([]any{hid}, vis, ceBlk, ceIdx, blocks, succsM, valtbl, fnName, errs)
	}
}

// Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches.
func xaAirVStepRegionInsts(insts any, i any, n any, b any, rstk any, blocks any, blkidx any, succsM any, valtbl any, fnName any, blkName any, errs any, handlerTargets any) any {
	if (i >= n) {
		return []any{rstk, errs, reverse(handlerTargets)}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		src := xaAirInstSrc(inst)
		if ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter")) {
			hes := xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, nil)
			hid := func() any { if pairp(hes) { return alHead(alHead(hes)) }; return nil }()
			e1 := func() any {
				if (hid == nil) {
					return errs
				} else if (succsM == nil) {
					return xaAirVCheckLateHandlerBlk(xaAirVBlkAt(blocks, hid), b, i, valtbl, fnName, errs)
				} else {
					return xaAirVCheckLateHandlerReach(hid, b, i, blocks, succsM, valtbl, fnName, errs)
				}
			}()
			nht := func() any { if (hid == nil) { return handlerTargets }; return alCons([]any{hid, rstk}, handlerTargets) }()
			nr := alCons([]any{alSym("catch"), hid, b, i}, rstk)
			return xaAirVStepRegionInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				nr,
				blocks,
				blkidx,
				succsM,
				valtbl,
				fnName,
				blkName,
				e1,
				nht,
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			if ((rstk == nil) || (!(pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))))) {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					rstk,
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						"h.catch.exit without matching active catch frame (non-LIFO)",
					),
					handlerTargets,
				)
			} else {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					alTail(rstk),
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					errs,
					handlerTargets,
				)
			}
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			return xaAirVStepRegionInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				alCons(alSym("arena"), rstk),
				blocks,
				blkidx,
				succsM,
				valtbl,
				fnName,
				blkName,
				errs,
				handlerTargets,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			if ((rstk == nil) || (!(alEq(alHead(rstk), alSym("arena"))))) {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					rstk,
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						"h.arena.exit without matching active arena frame (non-LIFO)",
					),
					handlerTargets,
				)
			} else {
				return xaAirVStepRegionInsts(
					insts,
					alWrap((i + 1)),
					n,
					b,
					alTail(rstk),
					blocks,
					blkidx,
					succsM,
					valtbl,
					fnName,
					blkName,
					errs,
					handlerTargets,
				)
			}
		} else {
			return xaAirVStepRegionInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				rstk,
				blocks,
				blkidx,
				succsM,
				valtbl,
				fnName,
				blkName,
				errs,
				handlerTargets,
			)
		}
	}
}

// Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points.
func xaAirVPropRstackTargets(targets any, rstk any, blocks any, rstackM any, wl any, inWl any, fnName any, src any, errs any) any {
	if (targets == nil) {
		return []any{rstackM, wl, inWl, errs}
	} else {
		tb := alHead(targets)
		rh := xaSbGet(tb, rstackM)
		if (rh == nil) {
			wp := xaAirVWlPush(tb, wl, inWl)
			return xaAirVPropRstackTargets(
				alTail(targets),
				rstk,
				blocks,
				xaSbPut(tb, rstk, rstackM),
				alHead(wp),
				alTail(wp),
				fnName,
				src,
				errs,
			)
		} else if alEqual(alTail(rh), rstk) {
			return xaAirVPropRstackTargets(alTail(targets), rstk, blocks, rstackM, wl, inWl, fnName, src, errs)
		} else {
			tbname := xaAirBlkName(xaAirVBlkAt(blocks, tb))
			return xaAirVPropRstackTargets(
				alTail(targets),
				rstk,
				blocks,
				rstackM,
				wl,
				inWl,
				fnName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					tbname,
					src,
					alCat("Region stack mismatch at merge block ", alStr(tbname)),
				),
			)
		}
	}
}

// Propagates the pre-catch region stack to each h.catch.enter handler target.
func xaAirVPropRstackHandlers(hlist any, blocks any, rstackM any, wl any, inWl any, fnName any, errs any) any {
	if (hlist == nil) {
		return []any{rstackM, wl, inWl, errs}
	} else {
		h := alHead(hlist)
		res := xaAirVPropRstackTargets(
			[]any{alHead(h)},
			nth(1, h),
			blocks,
			rstackM,
			wl,
			inWl,
			fnName,
			nil,
			errs,
		)
		return xaAirVPropRstackHandlers(
			alTail(hlist),
			blocks,
			alHead(res),
			nth(1, res),
			nth(2, res),
			fnName,
			nth(3, res),
		)
	}
}

// Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit.
func xaAirVRegionDepthLoop(wl any, inWl any, blocks any, blkidx any, succsM any, valtbl any, rstackM any, fnName any, errs any) any {
	if (wl == nil) {
		return alCons(rstackM, errs)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := alTail(rh)
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		sres := xaAirVStepRegionInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			b,
			rstk,
			blocks,
			blkidx,
			succsM,
			valtbl,
			fnName,
			bname,
			errs,
			nil,
		)
		orstk := alHead(sres)
		e1 := nth(1, sres)
		htargets := nth(2, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any {
			if (term == nil) {
				return e1
			} else {
				top := alStr(xaAirTermOp(term))
				tsrc := xaAirTermSrc(term)
				if alEqual(top, "ret") {
					if (orstk == nil) {
						return e1
					} else {
						return xaAirVPushErr(e1, fnName, bname, tsrc, "ret with non-empty catch/arena region stack")
					}
				} else if alTruthy(xaAirVTailcallOpP(top)) {
					if (orstk == nil) {
						return e1
					} else {
						return xaAirVPushErr(e1, fnName, bname, tsrc, alCat(top, " illegal inside catch/arena region"))
					}
				} else {
					return e1
				}
			}
		}()
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		tsuccs := xaAirVEdgesToSuccs(tedges, nil)
		pres1 := xaAirVPropRstackTargets(
			tsuccs,
			orstk,
			blocks,
			rstackM,
			remWl,
			remIwl,
			fnName,
			func() any { if (term == nil) { return nil }; return xaAirTermSrc(term) }(),
			e2,
		)
		pres2 := xaAirVPropRstackHandlers(
			htargets,
			blocks,
			alHead(pres1),
			nth(1, pres1),
			nth(2, pres1),
			fnName,
			nth(3, pres1),
		)
		return xaAirVRegionDepthLoop(
			nth(1, pres2),
			nth(2, pres2),
			blocks,
			blkidx,
			succsM,
			valtbl,
			alHead(pres2),
			fnName,
			nth(3, pres2),
		)
	}
}

// Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set.
func xaAirVKillArenaAbove(vnames any, avals any, killed any, newAd any) any {
	if (vnames == nil) {
		return alCons(avals, killed)
	} else {
		vn := alHead(vnames)
		ad := xaSbGetVal(vn, avals)
		if ((!(ad == nil)) && (ad > newAd)) {
			return xaAirVKillArenaAbove(alTail(vnames), xaAirVSetDel(vn, avals), xaSbPut(vn, true, killed), newAd)
		} else {
			return xaAirVKillArenaAbove(alTail(vnames), avals, killed, newAd)
		}
	}
}

// Records newly defined val destinations at the current arena depth and clears them from the killed set.
func xaAirVAddArenaDsts(dsts any, ad any, avals any, killed any) any {
	if (dsts == nil) {
		return alCons(avals, killed)
	} else {
		d := alHead(dsts)
		nm := xaAirVDstName(d)
		ty := xaAirVDstType(d)
		k2 := xaAirVSetDel(nm, killed)
		a2 := func() any { if ((ad > 0) && alTruthy(xaAirVTypeIsP(ty, "val"))) { return xaSbPut(nm, ad, avals) }; return avals }()
		return xaAirVAddArenaDsts(alTail(dsts), ad, a2, k2)
	}
}

// Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit.
func xaAirVCheckKilledVars(vars any, killed any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (!(alTruthy(xaSbHasP(vn, killed)))) {
			return xaAirVCheckKilledVars(alTail(vars), killed, emitP, fnName, blkName, src, errs)
		} else {
			return xaAirVCheckKilledVars(
				alTail(vars),
				killed,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Use of killed arena val ", alCat(alStr(vn), " after h.arena.exit")),
				),
			)
		}
	}
}

// Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots.
func xaAirVStepArenaInsts(insts any, i any, n any, rstk any, avals any, killed any, orderedVars any, blkidx any, emitP any, fnName any, blkName any, errs any, handlerOuts any) any {
	if (i >= n) {
		return []any{rstk, avals, killed, errs, handlerOuts}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		ad := xaAirVStackArenaDepth(rstk, 0)
		e1 := xaAirVCheckKilledVars(xaAirVInstVars(inst), killed, emitP, fnName, blkName, src, errs)
		cf := xaAirVStackCatchFrame(rstk)
		nh1 := func() any {
			if ((!(cf == nil)) && (!(nth(1, cf) == nil)) && alTruthy(xaAirVAnyCallOpP(opstr))) {
				hid := nth(1, cf)
				hAd := xaAirVStackCatchArenaDepth(rstk)
				akeys := func() any { if ((avals == nil) || (alLen(avals) == 0)) { return nil }; return mapKeys(avals) }()
				kres := xaAirVKillArenaAbove(akeys, avals, killed, hAd)
				return alCons([]any{[]any{[]any{hid, nil, true}}, alHead(kres), alTail(kres)}, handlerOuts)
			} else {
				return handlerOuts
			}
		}()
		if ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter")) {
			hedges := xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, nil)
			akeys := func() any { if ((avals == nil) || (alLen(avals) == 0)) { return nil }; return mapKeys(avals) }()
			res := xaAirVKillArenaAbove(akeys, avals, killed, ad)
			hout := []any{hedges, alHead(res), alTail(res)}
			dk := xaAirVAddArenaDsts(dsts, ad, avals, killed)
			hid := func() any { if pairp(hedges) { return alHead(alHead(hedges)) }; return nil }()
			nr := alCons([]any{alSym("catch"), hid, 0, 0}, rstk)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				alCons(hout, nh1),
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			nr := func() any { if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) { return alTail(rstk) }; return rstk }()
			nad := xaAirVStackArenaDepth(nr, 0)
			dk := xaAirVAddArenaDsts(dsts, nad, avals, killed)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			nr := alCons(alSym("arena"), rstk)
			nad := alWrap((ad + 1))
			dk := xaAirVAddArenaDsts(dsts, nad, avals, killed)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			nr := func() any { if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) { return alTail(rstk) }; return rstk }()
			nad := xaAirVStackArenaDepth(nr, 0)
			akeys := func() any { if ((avals == nil) || (alLen(avals) == 0)) { return nil }; return mapKeys(avals) }()
			kres := xaAirVKillArenaAbove(akeys, avals, killed, nad)
			dk := xaAirVAddArenaDsts(dsts, nad, alHead(kres), alTail(kres))
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		} else {
			dk := xaAirVAddArenaDsts(dsts, ad, avals, killed)
			return xaAirVStepArenaInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				alHead(dk),
				alTail(dk),
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e1,
				nh1,
			)
		}
	}
}

// Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value.
func xaAirVMergeArenaValsLoop(keys any, m1 any, m2 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		v1 := xaSbGetVal(k, m1)
		v2 := xaSbGetVal(k, m2)
		if ((v1 == nil) && (v2 == nil)) {
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, acc)
		} else if (v1 == nil) {
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, xaSbPut(k, v2, acc))
		} else if (v2 == nil) {
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, xaSbPut(k, v1, acc))
		} else {
			v := func() any { if (v1 >= v2) { return v1 }; return v2 }()
			return xaAirVMergeArenaValsLoop(alTail(keys), m1, m2, xaSbPut(k, v, acc))
		}
	}
}

// Checks key-by-key depth equality between two arena-value depth maps of equal size.
func xaAirVArenaValsEqLoop(keys any, m1 any, m2 any) any {
	if (keys == nil) {
		return true
	} else {
		k := alHead(keys)
		v1 := xaSbGetVal(k, m1)
		v2 := xaSbGetVal(k, m2)
		if ((v1 == nil) && (v2 == nil)) {
			return xaAirVArenaValsEqLoop(alTail(keys), m1, m2)
		} else if ((v1 == nil) || (v2 == nil)) {
			return nil
		} else if (v1 == v2) {
			return xaAirVArenaValsEqLoop(alTail(keys), m1, m2)
		} else {
			return nil
		}
	}
}

// Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence.
func xaAirVArenaValsEqP(m1 any, m2 any, orderedVars any) any {
	n1 := func() any { if (m1 == nil) { return 0 }; return alLen(m1) }()
	n2 := func() any { if (m2 == nil) { return 0 }; return alLen(m2) }()
	if (!(n1 == n2)) {
		return nil
	} else if (n1 == 0) {
		return true
	} else {
		return xaAirVArenaValsEqLoop(mapKeys(m1), m1, m2)
	}
}

// Transfers arena-depth and killed status from edge arguments to a successor block's parameters.
func xaAirVArenaEdgeParams(argOps any, params any, tbAd any, aout any, kout any, aacc any, kacc any) any {
	if ((argOps == nil) || (params == nil)) {
		return alCons(aacc, kacc)
	} else {
		aop := alHead(argOps)
		bp := alHead(params)
		bnm := xaAirVParamName(bp)
		bty := xaAirVParamType(bp)
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			anm := xaAirVOpArg1(aop)
			k2 := func() any { if (!(alTruthy(xaSbHasP(anm, kout)))) { return kacc }; return xaSbPut(bnm, true, kacc) }()
			ad := xaSbGetVal(anm, aout)
			a2 := func() any { if (alTruthy(xaAirVTypeIsP(bty, "val")) && (!(ad == nil))) { return xaSbPut(bnm, ad, aacc) }; return aacc }()
			return xaAirVArenaEdgeParams(alTail(argOps), alTail(params), tbAd, aout, kout, a2, k2)
		} else {
			return xaAirVArenaEdgeParams(alTail(argOps), alTail(params), tbAd, aout, kout, aacc, kacc)
		}
	}
}

// Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes.
func xaAirVPropArenaEdges(edges any, aout any, kout any, blocks any, rstackM any, ainM any, kinM any, wl any, inWl any, orderedVars any) any {
	if (edges == nil) {
		return []any{ainM, kinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tblk := xaAirVBlkAt(blocks, tb)
		tparams := xaAirBlkParams(tblk)
		rh := xaSbGet(tb, rstackM)
		tbAd := func() any { if (rh == nil) { return 0 }; return xaAirVStackArenaDepth(alTail(rh), 0) }()
		aclean := xaAirVSetDelParams(tparams, aout)
		kclean := xaAirVSetDelParams(tparams, kout)
		ep := xaAirVArenaEdgeParams(argOps, tparams, tbAd, aout, kout, aclean, kclean)
		edgeA := alHead(ep)
		edgeK := alTail(ep)
		oldAh := xaSbGet(tb, ainM)
		oldKh := xaSbGet(tb, kinM)
		seenP := (!(oldAh == nil))
		newA := func() any {
			if (seenP == nil) {
				return edgeA
			} else if ((alTail(oldAh) == nil) || (alLen(alTail(oldAh)) == 0)) {
				return edgeA
			} else if ((edgeA == nil) || (alLen(edgeA) == 0)) {
				return alTail(oldAh)
			} else {
				return xaAirVMergeArenaValsLoop(mapKeys(edgeA), alTail(oldAh), edgeA, alTail(oldAh))
			}
		}()
		newK := func() any { if (seenP == nil) { return edgeK }; return xaAirVSetUnion(alTail(oldKh), edgeK, orderedVars) }()
		changed := alOr(
			(seenP == nil),
			func() any {
				return alOr(
					(!(alTruthy(xaAirVArenaValsEqP(alTail(oldAh), newA, orderedVars)))),
					func() any {
						return xaAirVSetGrewP(alTail(oldKh), newK)
					},
				)
			},
		)
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVPropArenaEdges(
			alTail(edges),
			aout,
			kout,
			blocks,
			rstackM,
			xaSbPut(tb, newA, ainM),
			xaSbPut(tb, newK, kinM),
			alHead(wp),
			alTail(wp),
			orderedVars,
		)
	}
}

// Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow.
func xaAirVPropArenaHandlers(houts any, blocks any, rstackM any, ainM any, kinM any, wl any, inWl any, orderedVars any) any {
	if (houts == nil) {
		return []any{ainM, kinM, wl, inWl}
	} else {
		ho := alHead(houts)
		res := xaAirVPropArenaEdges(
			alHead(ho),
			nth(1, ho),
			nth(2, ho),
			blocks,
			rstackM,
			ainM,
			kinM,
			wl,
			inWl,
			orderedVars,
		)
		return xaAirVPropArenaHandlers(
			alTail(houts),
			blocks,
			rstackM,
			alHead(res),
			nth(1, res),
			nth(2, res),
			nth(3, res),
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks.
func xaAirVArenaDfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, ainM any, kinM any, orderedVars any) any {
	if (wl == nil) {
		return alCons(ainM, kinM)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		if (rh == nil) {
			return xaAirVArenaDfLoop(remWl, remIwl, blocks, blkidx, rstackM, ainM, kinM, orderedVars)
		} else {
			rstk := alTail(rh)
			blk := xaAirVBlkAt(blocks, b)
			insts := xaAirBlkInsts(blk)
			ai := func() any {
				h := xaSbGet(b, ainM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}()
			ki := func() any {
				h := xaSbGet(b, kinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}()
			sres := xaAirVStepArenaInsts(
				insts,
				0,
				xaAirVNinsts(insts),
				rstk,
				ai,
				ki,
				orderedVars,
				blkidx,
				nil,
				nil,
				nil,
				nil,
				nil,
			)
			orstk := alHead(sres)
			aout := nth(1, sres)
			kout := nth(2, sres)
			houts0 := nth(4, sres)
			term := xaAirBlkTerm(blk)
			cf := xaAirVStackCatchFrame(orstk)
			houts := func() any {
				if ((!(term == nil)) &&
					(!(cf == nil)) &&
					(!(nth(1, cf) == nil)) &&
					alEqual(alStr(xaAirTermOp(term)), "h.catch-ret")) {
					hid := nth(1, cf)
					hAd := xaAirVStackCatchArenaDepth(orstk)
					akeys := func() any { if ((aout == nil) || (alLen(aout) == 0)) { return nil }; return mapKeys(aout) }()
					kres := xaAirVKillArenaAbove(akeys, aout, kout, hAd)
					return alCons([]any{[]any{[]any{hid, nil, true}}, alHead(kres), alTail(kres)}, houts0)
				} else {
					return houts0
				}
			}()
			tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
			p1 := xaAirVPropArenaEdges(
				tedges,
				aout,
				kout,
				blocks,
				rstackM,
				ainM,
				kinM,
				remWl,
				remIwl,
				orderedVars,
			)
			p2 := xaAirVPropArenaHandlers(
				houts,
				blocks,
				rstackM,
				alHead(p1),
				nth(1, p1),
				nth(2, p1),
				nth(3, p1),
				orderedVars,
			)
			return xaAirVArenaDfLoop(
				nth(2, p2),
				nth(3, p2),
				blocks,
				blkidx,
				rstackM,
				alHead(p2),
				nth(1, p2),
				orderedVars,
			)
		}
	}
}

// Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result.
func xaAirVArenaEmitBlks(blocks any, b any, nb any, rstackM any, ainM any, kinM any, orderedVars any, blkidx any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		ai := func() any {
			h := xaSbGet(b, ainM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		ki := func() any {
			h := xaSbGet(b, kinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepArenaInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ai,
			ki,
			orderedVars,
			blkidx,
			true,
			fnName,
			bname,
			errs,
			nil,
		)
		kout := nth(2, sres)
		e1 := nth(3, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any { if (term == nil) { return e1 }; return xaAirVCheckKilledVars(xaAirVTermVars(term), kout, true, fnName, bname, xaAirTermSrc(term), e1) }()
		return xaAirVArenaEmitBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			rstackM,
			ainM,
			kinM,
			orderedVars,
			blkidx,
			fnName,
			e2,
		)
	}
}

// Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions.
func xaAirVCheckUnreachRegions(blocks any, b any, nb any, rstackM any, blkidx any, succsM any, valtbl any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else if alTruthy(xaSbHasP(b, rstackM)) {
		return xaAirVCheckUnreachRegions(
			blocks,
			alWrap((b + 1)),
			nb,
			rstackM,
			blkidx,
			succsM,
			valtbl,
			fnName,
			errs,
		)
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		sres := xaAirVStepRegionInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			b,
			nil,
			blocks,
			blkidx,
			succsM,
			valtbl,
			fnName,
			bname,
			errs,
			nil,
		)
		orstk := alHead(sres)
		e1 := nth(1, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any {
			if (term == nil) {
				return e1
			} else {
				top := alStr(xaAirTermOp(term))
				tsrc := xaAirTermSrc(term)
				if (alEqual(top, "ret") && (!(orstk == nil))) {
					return xaAirVPushErr(e1, fnName, bname, tsrc, "ret with non-empty catch/arena region stack")
				} else if (alTruthy(xaAirVTailcallOpP(top)) && (!(orstk == nil))) {
					return xaAirVPushErr(e1, fnName, bname, tsrc, alCat(top, " illegal inside catch/arena region"))
				} else {
					return e1
				}
			}
		}()
		return xaAirVCheckUnreachRegions(
			blocks,
			alWrap((b + 1)),
			nb,
			rstackM,
			blkidx,
			succsM,
			valtbl,
			fnName,
			e2,
		)
	}
}

// Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking.
func xaAirVCheckRegionsCfg(fn any, orderedVars any, checkArenaP any, succsM any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	dres := xaAirVRegionDepthLoop(
		[]any{0},
		xaSbPut(0, true, map[any]any{}),
		blocks,
		blkidx,
		succsM,
		valtbl,
		xaSbPut(0, nil, map[any]any{}),
		fnName,
		errs,
	)
	rstackM := alHead(dres)
	e1 := alTail(dres)
	e2 := xaAirVCheckUnreachRegions(blocks, 0, nb, rstackM, blkidx, succsM, valtbl, fnName, e1)
	if (checkArenaP == nil) {
		return alCons(rstackM, e2)
	} else {
		ares := xaAirVArenaDfLoop(
			[]any{0},
			xaSbPut(0, true, map[any]any{}),
			blocks,
			blkidx,
			rstackM,
			xaSbPut(0, map[any]any{}, map[any]any{}),
			xaSbPut(0, map[any]any{}, map[any]any{}),
			orderedVars,
		)
		return alCons(rstackM, xaAirVArenaEmitBlks(
			blocks,
			0,
			nb,
			rstackM,
			alHead(ares),
			alTail(ares),
			orderedVars,
			blkidx,
			fnName,
			e2,
		))
	}
}

// Builds the CFG and runs region verification with optional arena-kill checking.
func xaAirVCheckRegionsExt(fn any, orderedVars any, checkArenaP any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	cfg := xaAirVBuildCfgLoop(
		blocks,
		0,
		nb,
		blkidx,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
	)
	return xaAirVCheckRegionsCfg(fn, orderedVars, checkArenaP, nth(1, cfg), errs)
}

// Runs full catch/arena region and arena-kill verification on a function.
func xaAirVCheckRegions(fn any, orderedVars any, errs any) any {
	return xaAirVCheckRegionsExt(fn, orderedVars, true, errs)
}

// Tests whether any var operand in an argument list is present in a taint or tracking map.
func xaAirVArgsAnyInMapP(args any, m any) any {
	if (args == nil) {
		return nil
	} else {
		a := alHead(args)
		if (alEq(xaAirVOpTag(a), alSym("var")) && alTruthy(xaSbHasP(xaAirVOpArg1(a), m))) {
			return true
		} else {
			return xaAirVArgsAnyInMapP(alTail(args), m)
		}
	}
}

// Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input).
func xaAirVInstDefinesHeapPtrP(inst any, hptrs any) any {
	dsts := xaAirInstDsts(inst)
	opstr := alStr(xaAirInstOp(inst))
	if (dsts == nil) {
		return nil
	} else if (alEqual(opstr, "l.addr") || alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
		return true
	} else if alTruthy(xaAirVTypeIsP(xaAirVDstType(alHead(dsts)), "ptr")) {
		return xaAirVArgsAnyInMapP(xaAirInstArgs(inst), hptrs)
	} else {
		return nil
	}
}

// Scans a block's instructions to taint newly defined heap-derived ptr SSA values.
func xaAirVHeapPtrInsts(insts any, i any, n any, m any, changed any) any {
	if (i >= n) {
		return alCons(m, changed)
	} else {
		inst := xaAirVInstAt(insts, i)
		dsts := xaAirInstDsts(inst)
		if (pairp(dsts) && alTruthy(xaAirVInstDefinesHeapPtrP(inst, m))) {
			dnm := xaAirVDstName(alHead(dsts))
			if (!(alTruthy(xaSbHasP(dnm, m)))) {
				return xaAirVHeapPtrInsts(insts, alWrap((i + 1)), n, xaSbPut(dnm, true, m), true)
			} else {
				return xaAirVHeapPtrInsts(insts, alWrap((i + 1)), n, m, changed)
			}
		} else {
			return xaAirVHeapPtrInsts(insts, alWrap((i + 1)), n, m, changed)
		}
	}
}

// Propagates heap-pointer taint from CFG edge arguments into successor block parameters.
func xaAirVHeapPtrEdgeParams(argOps any, params any, hptrs any, changed any) any {
	if ((argOps == nil) || (params == nil)) {
		return alCons(hptrs, changed)
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if (alEq(xaAirVOpTag(aop), alSym("var")) &&
			alTruthy(xaSbHasP(xaAirVOpArg1(aop), hptrs)) &&
			(!(alTruthy(xaSbHasP(pname, hptrs))))) {
			return xaAirVHeapPtrEdgeParams(alTail(argOps), alTail(params), xaSbPut(pname, true, hptrs), true)
		} else {
			return xaAirVHeapPtrEdgeParams(alTail(argOps), alTail(params), hptrs, changed)
		}
	}
}

// Propagates heap-pointer taint along all outgoing CFG edges of a block.
func xaAirVHeapPtrPropEdges(edges any, blocks any, hptrs any, changed any) any {
	if (edges == nil) {
		return alCons(hptrs, changed)
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		tparams := xaAirBlkParams(xaAirVBlkAt(blocks, tb))
		res := xaAirVHeapPtrEdgeParams(nth(1, ed), tparams, hptrs, changed)
		return xaAirVHeapPtrPropEdges(alTail(edges), blocks, alHead(res), alTail(res))
	}
}

// Iterates heap-pointer taint propagation over all blocks and edges until fixpoint.
func xaAirVHeapPtrFixpoint(blocks any, b any, nb any, edgesM any, hptrs any, changed any) any {
	if (b >= nb) {
		if (changed == nil) {
			return hptrs
		} else {
			return xaAirVHeapPtrFixpoint(blocks, 0, nb, edgesM, hptrs, nil)
		}
	} else {
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		r1 := xaAirVHeapPtrInsts(insts, 0, xaAirVNinsts(insts), hptrs, changed)
		edges := xaSbGetVal(b, edgesM)
		r2 := xaAirVHeapPtrPropEdges(edges, blocks, alHead(r1), alTail(r1))
		return xaAirVHeapPtrFixpoint(blocks, alWrap((b + 1)), nb, edgesM, alHead(r2), alTail(r2))
	}
}

// Computes the set of all SSA ptr values that may point into the GC-managed heap.
func xaAirVComputeHeapPtrs(blocks any, edgesM any) any {
	return xaAirVHeapPtrFixpoint(blocks, 0, xaAirVNblks(blocks), edgesM, map[any]any{}, nil)
}

// Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores.
func xaAirVWbOpP(opstr any) any {
	return (alEqual(opstr, "l.store") ||
		alEqual(opstr, "l.store.vol") ||
		alEqual(opstr, "l.storex") ||
		alEqual(opstr, "l.store.rel") ||
		alEqual(opstr, "l.store.sc") ||
		alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xchg") ||
		alEqual(opstr, "v.store"))
}

// Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction.
func xaAirVWbValOps(opstr any, args any) any {
	hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
	rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
	if (alEqual(opstr, "l.store") ||
		alEqual(opstr, "l.store.vol") ||
		alEqual(opstr, "l.store.rel") ||
		alEqual(opstr, "l.store.sc") ||
		alEqual(opstr, "l.xchg")) {
		if (pairp(rem) && pairp(alTail(alTail(rem)))) {
			return []any{nth(2, rem)}
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.cas") {
		if (pairp(rem) && pairp(alTail(alTail(alTail(rem))))) {
			return []any{nth(2, rem), nth(3, rem)}
		} else {
			return nil
		}
	} else if (alEqual(opstr, "l.storex") || alEqual(opstr, "v.store")) {
		if pairp(rem) {
			return []any{alHead(reverse(rem))}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Tests whether any operand in a list has GC-managed val type.
func xaAirVAnyOpIsValP(ops any, valtbl any) any {
	if (ops == nil) {
		return nil
	} else if alTruthy(xaAirVTypeIsP(xaAirVOpType(alHead(ops), valtbl), "val")) {
		return true
	} else {
		return xaAirVAnyOpIsValP(alTail(ops), valtbl)
	}
}

// Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb).
func xaAirVCheckWbInst(inst any, valtbl any, hptrs any, yset any, emitP any, fnName any, blkName any, errs any) any {
	if (emitP == nil) {
		return errs
	} else {
		opstr := alStr(xaAirInstOp(inst))
		if (xaAirVWbOpP(opstr) == nil) {
			return errs
		} else {
			args := xaAirInstArgs(inst)
			hasTy := (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")))
			mty := func() any { if alTruthy(hasTy) { return xaAirVOpArg1(alHead(args)) }; return nil }()
			rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
			baseOp := func() any { if pairp(rem) { return alHead(rem) }; return nil }()
			valOps := xaAirVWbValOps(opstr, args)
			isValStore := alOr(xaAirVTypeIsP(mty, "val"), func() any { return xaAirVAnyOpIsValP(valOps, valtbl) })
			if ((isValStore == nil) || (!(alEq(xaAirVOpTag(baseOp), alSym("var"))))) {
				return errs
			} else {
				bname := xaAirVOpArg1(baseOp)
				bty := xaAirVValType(bname, valtbl)
				needsYoung := alOr(xaAirVTypeIsP(bty, "val"), func() any { return xaSbHasP(bname, hptrs) })
				if (alTruthy(needsYoung) && (!(alTruthy(xaSbHasP(bname, yset))))) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						xaAirInstSrc(inst),
						xaCat4(
							"Plain ",
							opstr,
							" of val into non-young base ",
							alCat(alStr(bname), " (requires l.store.wb)"),
						),
					)
				} else {
					return errs
				}
			}
		}
	}
}

// Tests whether an h.refine operand list attempts to assert the young fact.
func xaAirVArgsHaveYoungFactP(args any) any {
	if (args == nil) {
		return nil
	} else {
		a := alHead(args)
		if (alEq(xaAirVOpTag(a), alSym("imm-fact")) && alEqual(alStr(xaAirVOpArg1(a)), "young")) {
			return true
		} else {
			return xaAirVArgsHaveYoungFactP(alTail(args))
		}
	}
}

// Rejects destinations carrying a young fact not backed by the verifier's recomputed young set.
func xaAirVCheckYoungDsts(dsts any, opstr any, args any, valtbl any, instFacts any, yset any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (dsts == nil)) {
		return errs
	} else {
		dname := xaAirVDstName(alHead(dsts))
		vfacts := xaAirVValFacts(dname, valtbl)
		hasY := alOr(
			xaAirVHasFactP(vfacts, "young"),
			func() any {
				return alOr(
					xaAirVHasFactP(instFacts, "young"),
					func() any {
						return alAnd(alEqual(opstr, "h.refine"), func() any { return xaAirVArgsHaveYoungFactP(args) })
					},
				)
			},
		)
		if (alTruthy(hasY) && (!(alTruthy(xaSbHasP(dname, yset))))) {
			return xaAirVCheckYoungDsts(
				alTail(dsts),
				opstr,
				args,
				valtbl,
				instFacts,
				yset,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Value ", alCat(alStr(dname), " carries young fact but is not provably young")),
				),
			)
		} else {
			return xaAirVCheckYoungDsts(
				alTail(dsts),
				opstr,
				args,
				valtbl,
				instFacts,
				yset,
				emitP,
				fnName,
				blkName,
				src,
				errs,
			)
		}
	}
}

// Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc.
func xaAirVStepYoungInsts(insts any, i any, n any, yset any, valtbl any, hptrs any, fnMap any, privP any, emitP any, fnName any, blkName any, errs any) any {
	if (i >= n) {
		return alCons(yset, errs)
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		ifacts := xaAirInstFacts(inst)
		src := xaAirInstSrc(inst)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		e1 := func() any { if alTruthy(privP) { return errs }; return xaAirVCheckWbInst(inst, valtbl, hptrs, yset, emitP, fnName, blkName, errs) }()
		killsY := alOr(
			xaAirVSafepointOpP(inst, opstr, flags, fnMap, privP),
			func() any {
				return ((!((flags & 96) == 0)) || alEqual(opstr, "h.arena.enter") || alEqual(opstr, "h.arena.exit"))
			},
		)
		y1 := func() any { if alTruthy(killsY) { return map[any]any{} }; return yset }()
		y2 := func() any {
			if (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
				if (pairp(dsts) && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-i"))) {
					sz := xaAirVOpArg1(alHead(args))
					if ((sz > 0) && (sz <= xaAirYoungMax()) && (alMod(sz, 8) == 0)) {
						return xaSbPut(xaAirVDstName(alHead(dsts)), true, y1)
					} else {
						return y1
					}
				} else {
					return y1
				}
			} else if alEqual(opstr, "l.tag") {
				if (pairp(dsts) &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
					alTruthy(xaSbHasP(xaAirVOpArg1(alHead(args)), y1))) {
					return xaSbPut(xaAirVDstName(alHead(dsts)), true, y1)
				} else {
					return y1
				}
			} else {
				return xaAirVSetDelDsts(dsts, y1)
			}
		}()
		e2 := xaAirVCheckYoungDsts(dsts, opstr, args, valtbl, ifacts, y2, emitP, fnName, blkName, src, e1)
		return xaAirVStepYoungInsts(
			insts,
			alWrap((i + 1)),
			n,
			y2,
			valtbl,
			hptrs,
			fnMap,
			privP,
			emitP,
			fnName,
			blkName,
			e2,
		)
	}
}

// Propagates provably young membership from CFG edge arguments to successor block parameters.
func xaAirVYoungEdgeParams(argOps any, params any, yout any, m any) any {
	if ((argOps == nil) || (params == nil)) {
		return m
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if (alEq(xaAirVOpTag(aop), alSym("var")) && alTruthy(xaSbHasP(xaAirVOpArg1(aop), yout))) {
			return xaAirVYoungEdgeParams(alTail(argOps), alTail(params), yout, xaSbPut(pname, true, m))
		} else {
			return xaAirVYoungEdgeParams(alTail(argOps), alTail(params), yout, m)
		}
	}
}

// Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges).
func xaAirVYoungMeetIn(inEdges any, bparams any, youtM any, orderedVars any, acc any, hasAny any) any {
	if (inEdges == nil) {
		if alTruthy(hasAny) {
			return acc
		} else {
			return map[any]any{}
		}
	} else {
		ed := alHead(inEdges)
		pred := alHead(ed)
		argOps := nth(1, ed)
		handlerP := nth(2, ed)
		ph := xaSbGet(pred, youtM)
		if (ph == nil) {
			return xaAirVYoungMeetIn(alTail(inEdges), bparams, youtM, orderedVars, acc, hasAny)
		} else if alTruthy(handlerP) {
			return map[any]any{}
		} else {
			py := alTail(ph)
			cleanPy := xaAirVSetDelParams(bparams, py)
			edgeY := xaAirVYoungEdgeParams(argOps, bparams, py, cleanPy)
			if (hasAny == nil) {
				return xaAirVYoungMeetIn(alTail(inEdges), bparams, youtM, orderedVars, edgeY, true)
			} else {
				return xaAirVYoungMeetIn(
					alTail(inEdges),
					bparams,
					youtM,
					orderedVars,
					xaAirVSetInter(acc, edgeY, orderedVars),
					true,
				)
			}
		}
	}
}

// Tests whether a block's instruction sequence contains any non-tail call instruction.
func xaAirVBlkHasCatchCallP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		opstr := alStr(xaAirInstOp(xaAirVInstAt(insts, i)))
		if alTruthy(xaAirVAnyCallOpP(opstr)) {
			return true
		} else {
			return xaAirVBlkHasCatchCallP(insts, alWrap((i + 1)), n)
		}
	}
}

// Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks.
func xaAirVYoungDfLoop(wl any, inWl any, blocks any, succsM any, inEdgesM any, yinM any, youtM any, valtbl any, hptrs any, fnMap any, privP any, orderedVars any) any {
	if (wl == nil) {
		return alCons(yinM, youtM)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		blk := xaAirVBlkAt(blocks, b)
		bparams := xaAirBlkParams(blk)
		newYin := func() any {
			if (b == 0) {
				return map[any]any{}
			} else {
				ies := xaSbGetVal(b, inEdgesM)
				return xaAirVYoungMeetIn(ies, bparams, youtM, orderedVars, nil, nil)
			}
		}()
		oldYinH := xaSbGet(b, yinM)
		oldYoutH := xaSbGet(b, youtM)
		needRun := ((oldYoutH == nil) ||
			(oldYinH == nil) ||
			(!(alTruthy(xaAirVSetEqP(alTail(oldYinH), newYin, orderedVars)))))
		if (needRun == nil) {
			return xaAirVYoungDfLoop(
				remWl,
				remIwl,
				blocks,
				succsM,
				inEdgesM,
				yinM,
				youtM,
				valtbl,
				hptrs,
				fnMap,
				privP,
				orderedVars,
			)
		} else {
			insts := xaAirBlkInsts(blk)
			sres := xaAirVStepYoungInsts(
				insts,
				0,
				xaAirVNinsts(insts),
				newYin,
				valtbl,
				hptrs,
				fnMap,
				privP,
				nil,
				nil,
				nil,
				nil,
			)
			newYout := alHead(sres)
			succs := xaSbGetVal(b, succsM)
			wp := func() any { if ((oldYoutH == nil) || (!(alTruthy(xaAirVSetEqP(alTail(oldYoutH), newYout, orderedVars))))) { return xaAirVWlPushList(succs, remWl, remIwl) }; return alCons(remWl, remIwl) }()
			return xaAirVYoungDfLoop(
				alHead(wp),
				alTail(wp),
				blocks,
				succsM,
				inEdgesM,
				xaSbPut(b, newYin, yinM),
				xaSbPut(b, newYout, youtM),
				valtbl,
				hptrs,
				fnMap,
				privP,
				orderedVars,
			)
		}
	}
}

// Rejects block parameters carrying a young fact that does not hold on all incoming paths.
func xaAirVCheckYoungBlkParams(params any, yin any, valtbl any, fnName any, blkName any, errs any) any {
	if (params == nil) {
		return errs
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		pfacts := xaAirVParamFacts(p)
		vfacts := xaAirVValFacts(nm, valtbl)
		hasY := alOr(xaAirVHasFactP(pfacts, "young"), func() any { return xaAirVHasFactP(vfacts, "young") })
		if (alTruthy(hasY) && (!(alTruthy(xaSbHasP(nm, yin))))) {
			return xaAirVCheckYoungBlkParams(
				alTail(params),
				yin,
				valtbl,
				fnName,
				blkName,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					nil,
					alCat("Parameter ", alCat(alStr(nm), " carries young fact but is not provably young on all paths")),
				),
			)
		} else {
			return xaAirVCheckYoungBlkParams(alTail(params), yin, valtbl, fnName, blkName, errs)
		}
	}
}

// Emits young-fact and write-barrier violations across all blocks using converged young entry sets.
func xaAirVYoungEmitBlks(blocks any, b any, nb any, rpoNum any, yinM any, valtbl any, hptrs any, fnMap any, privP any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		yin := func() any {
			if (!(alTruthy(xaSbHasP(b, rpoNum)))) {
				return map[any]any{}
			} else {
				h := xaSbGet(b, yinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}
		}()
		e1 := xaAirVCheckYoungBlkParams(xaAirBlkParams(blk), yin, valtbl, fnName, bname, errs)
		insts := xaAirBlkInsts(blk)
		sres := xaAirVStepYoungInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			yin,
			valtbl,
			hptrs,
			fnMap,
			privP,
			true,
			fnName,
			bname,
			e1,
		)
		return xaAirVYoungEmitBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			rpoNum,
			yinM,
			valtbl,
			hptrs,
			fnMap,
			privP,
			fnName,
			alTail(sres),
		)
	}
}

// Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants.
func xaAirVCheckYoungAndWb(fn any, rpo any, rpoNum any, succsM any, inEdgesM any, hptrs any, fnMap any, privP any, orderedVars any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	winit := xaAirVWlInitLoop(rpo, nil, map[any]any{})
	dfres := xaAirVYoungDfLoop(
		alHead(winit),
		alTail(winit),
		blocks,
		succsM,
		inEdgesM,
		map[any]any{},
		map[any]any{},
		valtbl,
		hptrs,
		fnMap,
		privP,
		orderedVars,
	)
	return xaAirVYoungEmitBlks(
		blocks,
		0,
		nb,
		rpoNum,
		alHead(dfres),
		valtbl,
		hptrs,
		fnMap,
		privP,
		fnName,
		errs,
	)
}

// Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint.
func xaAirVCheckP1Vars(vars any, poisoned any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (!(alTruthy(xaSbHasP(vn, poisoned)))) {
			return xaAirVCheckP1Vars(alTail(vars), poisoned, emitP, fnName, blkName, src, errs)
		} else {
			return xaAirVCheckP1Vars(
				alTail(vars),
				poisoned,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Rule P1 violation: ptr ", alCat(alStr(vn), " used after a safepoint")),
				),
			)
		}
	}
}

// Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call.
func xaAirVCheckP1CallPtrs(vars any, defd any, emitP any, opstr any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (!(alTruthy(xaSbHasP(vn, defd)))) {
			return xaAirVCheckP1CallPtrs(alTail(vars), defd, emitP, opstr, fnName, blkName, src, errs)
		} else {
			return xaAirVCheckP1CallPtrs(
				alTail(vars),
				defd,
				emitP,
				opstr,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4("Rule P1 violation: live heap ptr ", alStr(vn), " passed to safepointing ", opstr),
				),
			)
		}
	}
}

// Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint.
func xaAirVPoisonAll(keys any, defd any, poisoned any) any {
	if (keys == nil) {
		return poisoned
	} else {
		k := alHead(keys)
		if (!(alTruthy(xaSbHasP(k, defd)))) {
			return xaAirVPoisonAll(alTail(keys), defd, poisoned)
		} else {
			return xaAirVPoisonAll(alTail(keys), defd, xaSbPut(k, true, poisoned))
		}
	}
}

// Records newly defined ptr-typed instruction destinations into the live defd set.
func xaAirVAddPtrDsts(dsts any, defd any) any {
	if (dsts == nil) {
		return defd
	} else {
		d := alHead(dsts)
		nd := func() any { if alTruthy(xaAirVTypeIsP(xaAirVDstType(d), "ptr")) { return xaSbPut(xaAirVDstName(d), true, defd) }; return defd }()
		return xaAirVAddPtrDsts(alTail(dsts), nd)
	}
}

// Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands.
func xaAirVPoisonPtrDsts(dsts any, poisoned any) any {
	if (dsts == nil) {
		return poisoned
	} else {
		d := alHead(dsts)
		np := func() any { if alTruthy(xaAirVTypeIsP(xaAirVDstType(d), "ptr")) { return xaSbPut(xaAirVDstName(d), true, poisoned) }; return poisoned }()
		return xaAirVPoisonPtrDsts(alTail(dsts), np)
	}
}

// Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
// live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
func xaAirVP1MemKey() any {
	return "(mem)"
}

// True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory.
func xaAirVP1StoresPtrP(opstr any, args any, defd any) any {
	return alAnd(
		xaAirVPtrMemStoreOpP(opstr),
		func() any {
			return func() any {
				v := xaAirVLastArg(args)
				return alAnd(alEq(xaAirVOpTag(v), alSym("var")), func() any { return xaSbHasP(xaAirVOpArg1(v), defd) })
			}()
		},
	)
}

// Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges.
func xaAirVStepP1Insts(insts any, i any, n any, rstk any, defd any, poisoned any, fnMap any, privP any, orderedVars any, blkidx any, emitP any, fnName any, blkName any, errs any, handlerStates any) any {
	if (i >= n) {
		return []any{rstk, defd, poisoned, errs, handlerStates}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		ivars := xaAirVInstVars(inst)
		e1 := xaAirVCheckP1Vars(ivars, poisoned, emitP, fnName, blkName, src, errs)
		spP := xaAirVIsSafepointP(inst, fnMap, privP)
		isCall := xaAirVAnyCallOpP(opstr)
		calleeKnown := alAnd(
			(alEqual(opstr, "call") || alEqual(opstr, "call.u")),
			func() any {
				return func() any {
					cn := xaAirVCalleeName(args)
					return alAnd((!(cn == nil)), func() any { return xaSbHasP(cn, fnMap) })
				}()
			},
		)
		e2 := func() any { if (alTruthy(spP) && alTruthy(isCall) && (calleeKnown == nil)) { return xaAirVCheckP1CallPtrs(ivars, defd, emitP, opstr, fnName, blkName, src, e1) }; return e1 }()
		p1 := func() any { if alTruthy(spP) { return func() any { if ((defd == nil) || (alLen(defd) == 0)) { return poisoned }; return xaAirVPoisonAll(mapKeys(defd), defd, poisoned) }() }; return poisoned }()
		p2 := xaAirVSetDelDsts(dsts, p1)
		defdBase := func() any { if alTruthy(spP) { return map[any]any{} }; return defd }()
		d0 := xaAirVAddPtrDsts(dsts, defdBase)
		d1 := func() any { if alTruthy(xaAirVP1StoresPtrP(opstr, args, defd)) { return xaSbPut(xaAirVP1MemKey(), true, d0) }; return d0 }()
		p3 := func() any {
			if (alTruthy(xaAirVArgsAnyInMapP(args, poisoned)) ||
				(alTruthy(xaAirVPtrMemLoadOpP(opstr)) && alTruthy(xaSbHasP(xaAirVP1MemKey(), poisoned)))) {
				return xaAirVPoisonPtrDsts(dsts, p2)
			} else {
				return p2
			}
		}()
		cf := xaAirVStackCatchFrame(rstk)
		isCe := ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter"))
		needHs := alOr(
			isCe,
			func() any {
				return alAnd(
					(!(cf == nil)),
					func() any {
						return alAnd((!(nth(1, cf) == nil)), func() any { return isCall })
					},
				)
			},
		)
		p3Catch := func() any { if alTruthy(needHs) { return func() any { if ((d1 == nil) || (alLen(d1) == 0)) { return p3 }; return xaAirVPoisonAll(mapKeys(d1), d1, p3) }() }; return p3 }()
		hs1 := func() any {
			if ((!(cf == nil)) && (!(nth(1, cf) == nil)) && alTruthy(isCall)) {
				hid := nth(1, cf)
				return alCons([]any{[]any{[]any{hid, nil, true}}, d1, p3Catch}, handlerStates)
			} else {
				return handlerStates
			}
		}()
		if alTruthy(isCe) {
			hes := xaAirVInstHandlerEdgesArgs(args, blkidx, nil)
			hid := func() any { if pairp(hes) { return alHead(alHead(hes)) }; return nil }()
			hs2 := alCons([]any{hes, d1, p3Catch}, hs1)
			nr := alCons([]any{alSym("catch"), hid, 0, 0}, rstk)
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs2,
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			nr := func() any { if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				alCons(alSym("arena"), rstk),
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			nr := func() any { if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		} else {
			return xaAirVStepP1Insts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				d1,
				p3,
				fnMap,
				privP,
				orderedVars,
				blkidx,
				emitP,
				fnName,
				blkName,
				e2,
				hs1,
			)
		}
	}
}

// Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters.
func xaAirVP1EdgeParams(argOps any, params any, dout any, pout any, dacc any, pacc any) any {
	if ((argOps == nil) || (params == nil)) {
		return alCons(dacc, pacc)
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			anm := xaAirVOpArg1(aop)
			d2 := func() any { if (!(alTruthy(xaSbHasP(anm, dout)))) { return dacc }; return xaSbPut(pname, true, dacc) }()
			p2 := func() any { if (!(alTruthy(xaSbHasP(anm, pout)))) { return pacc }; return xaSbPut(pname, true, pacc) }()
			return xaAirVP1EdgeParams(alTail(argOps), alTail(params), dout, pout, d2, p2)
		} else {
			return xaAirVP1EdgeParams(alTail(argOps), alTail(params), dout, pout, dacc, pacc)
		}
	}
}

// Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth.
func xaAirVP1PropEdges(edges any, dout any, pout any, blocks any, dinM any, pinM any, wl any, inWl any, orderedVars any) any {
	if (edges == nil) {
		return []any{dinM, pinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tblk := xaAirVBlkAt(blocks, tb)
		tparams := xaAirBlkParams(tblk)
		dclean := xaAirVSetDelParams(tparams, dout)
		pclean := xaAirVSetDelParams(tparams, pout)
		ep := xaAirVP1EdgeParams(argOps, tparams, dout, pout, dclean, pclean)
		edgeD := alHead(ep)
		edgeP := alTail(ep)
		oldDh := xaSbGet(tb, dinM)
		oldPh := xaSbGet(tb, pinM)
		seenP := (!(oldDh == nil))
		newD := func() any { if (seenP == nil) { return edgeD }; return xaAirVSetUnion(alTail(oldDh), edgeD, orderedVars) }()
		newP := func() any { if (seenP == nil) { return edgeP }; return xaAirVSetUnion(alTail(oldPh), edgeP, orderedVars) }()
		changed := alOr(
			(seenP == nil),
			func() any {
				return alOr(
					xaAirVSetGrewP(alTail(oldDh), newD),
					func() any {
						return xaAirVSetGrewP(alTail(oldPh), newP)
					},
				)
			},
		)
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVP1PropEdges(
			alTail(edges),
			dout,
			pout,
			blocks,
			xaSbPut(tb, newD, dinM),
			xaSbPut(tb, newP, pinM),
			alHead(wp),
			alTail(wp),
			orderedVars,
		)
	}
}

// Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets.
func xaAirVP1PropHandlers(hstates any, blkidx any, blocks any, dinM any, pinM any, wl any, inWl any, orderedVars any) any {
	if (hstates == nil) {
		return []any{dinM, pinM, wl, inWl}
	} else {
		hs := alHead(hstates)
		raw := alHead(hs)
		hedges := func() any { if (pairp(raw) && pairp(alHead(raw)) && numberp(alHead(alHead(raw)))) { return raw }; return xaAirVInstHandlerEdgesArgs(raw, blkidx, nil) }()
		res := xaAirVP1PropEdges(hedges, nth(1, hs), nth(2, hs), blocks, dinM, pinM, wl, inWl, orderedVars)
		return xaAirVP1PropHandlers(
			alTail(hstates),
			blkidx,
			blocks,
			alHead(res),
			nth(1, res),
			nth(2, res),
			nth(3, res),
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks.
func xaAirVP1DfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, dinM any, pinM any, fnMap any, privP any, orderedVars any) any {
	if (wl == nil) {
		return alCons(dinM, pinM)
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		di := func() any {
			h := xaSbGet(b, dinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		pi := func() any {
			h := xaSbGet(b, pinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepP1Insts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			di,
			pi,
			fnMap,
			privP,
			orderedVars,
			blkidx,
			nil,
			nil,
			nil,
			nil,
			nil,
		)
		orstk := alHead(sres)
		dout := nth(1, sres)
		pout := nth(2, sres)
		hstates0 := nth(4, sres)
		term := xaAirBlkTerm(blk)
		cf := xaAirVStackCatchFrame(orstk)
		hstates := func() any {
			if ((!(term == nil)) &&
				(!(cf == nil)) &&
				(!(nth(1, cf) == nil)) &&
				alEqual(alStr(xaAirTermOp(term)), "h.catch-ret")) {
				dkeys := func() any { if ((dout == nil) || (alLen(dout) == 0)) { return nil }; return mapKeys(dout) }()
				return alCons([]any{[]any{[]any{nth(1, cf), nil, true}}, dout, xaAirVPoisonAll(dkeys, dout, pout)}, hstates0)
			} else {
				return hstates0
			}
		}()
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		r1 := xaAirVP1PropEdges(tedges, dout, pout, blocks, dinM, pinM, remWl, remIwl, orderedVars)
		r2 := xaAirVP1PropHandlers(
			hstates,
			blkidx,
			blocks,
			alHead(r1),
			nth(1, r1),
			nth(2, r1),
			nth(3, r1),
			orderedVars,
		)
		return xaAirVP1DfLoop(
			nth(2, r2),
			nth(3, r2),
			blocks,
			blkidx,
			rstackM,
			alHead(r2),
			nth(1, r2),
			fnMap,
			privP,
			orderedVars,
		)
	}
}

// Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc.
func xaAirVTailcallSafepointP(term any, fnMap any, privP any) any {
	opstr := alStr(xaAirTermOp(term))
	args := xaAirTermArgs(term)
	attrs := xaAirTermAttrs(term)
	if (alEqual(opstr, "tailcall") || alEqual(opstr, "tailcall.u")) {
		cname := xaAirVCalleeName(args)
		if (cname == nil) {
			return true
		} else {
			callee := xaSbGetVal(cname, fnMap)
			if (callee == nil) {
				return true
			} else {
				ceff := xaAirFnEffects(callee)
				if (ceff == nil) {
					return nil
				} else {
					return (!((ceff & 28) == 0))
				}
			}
		}
	} else if alEqual(opstr, "tailcall.clo") {
		return true
	} else if alEqual(opstr, "tailcall.rt") {
		ng := xaAirVGetAttr(attrs, "nogc")
		aeres := xaAirVAttrEffMask(attrs, 0, nil)
		if (alTruthy(privP) && (!(ng == nil)) && (!(alTail(ng) == nil)) && ((alTail(aeres) & 28) == 0)) {
			return nil
		} else {
			return true
		}
	} else {
		return nil
	}
}

// Emits final Rule P1 diagnostics for instructions and terminators across all blocks.
func xaAirVP1EmitBlks(blocks any, b any, nb any, rpoNum any, rstackM any, dinM any, pinM any, blkidx any, fnMap any, privP any, orderedVars any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		reach := xaSbHasP(b, rpoNum)
		di := func() any {
			if alTruthy(reach) {
				h := xaSbGet(b, dinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			} else {
				return map[any]any{}
			}
		}()
		pi := func() any {
			if alTruthy(reach) {
				h := xaSbGet(b, pinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			} else {
				return map[any]any{}
			}
		}()
		sres := xaAirVStepP1Insts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			di,
			pi,
			fnMap,
			privP,
			orderedVars,
			blkidx,
			true,
			fnName,
			bname,
			errs,
			nil,
		)
		dout := nth(1, sres)
		pout := nth(2, sres)
		e1 := nth(3, sres)
		term := xaAirBlkTerm(blk)
		if (term == nil) {
			return xaAirVP1EmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				dinM,
				pinM,
				blkidx,
				fnMap,
				privP,
				orderedVars,
				fnName,
				e1,
			)
		} else {
			tvars := xaAirVTermVars(term)
			e2 := xaAirVCheckP1Vars(tvars, pout, true, fnName, bname, xaAirTermSrc(term), e1)
			tcOp := alStr(xaAirTermOp(term))
			tcKnown := alAnd(
				(alEqual(tcOp, "tailcall") || alEqual(tcOp, "tailcall.u")),
				func() any {
					return func() any {
						cn := xaAirVCalleeName(xaAirTermArgs(term))
						return alAnd((!(cn == nil)), func() any { return xaSbHasP(cn, fnMap) })
					}()
				},
			)
			e3 := func() any { if ((tcKnown == nil) && alTruthy(xaAirVTailcallSafepointP(term, fnMap, privP))) { return xaAirVCheckP1CallPtrs(tvars, dout, true, tcOp, fnName, bname, xaAirTermSrc(term), e2) }; return e2 }()
			return xaAirVP1EmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				dinM,
				pinM,
				blkidx,
				fnMap,
				privP,
				orderedVars,
				fnName,
				e3,
			)
		}
	}
}

// Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag.
func xaAirVHdrKindTag(kind any) any {
	if (kind == 8) {
		return 1
	} else if (kind == 16) {
		return 2
	} else if (kind == 24) {
		return 3
	} else if (kind == 32) {
		return 4
	} else if (kind == 48) {
		return 6
	} else {
		return 5
	}
}

// Validates that an allocation header's low kind byte matches a defined heap object kind.
func xaAirVHdrKindValidP(kind any) any {
	return ((kind == 8) ||
		(kind == 16) ||
		(kind == 24) ||
		(kind == 32) ||
		(kind == 40) ||
		(kind == 48) ||
		(kind == 56) ||
		(kind == 72) ||
		(kind == 88) ||
		(kind == 104) ||
		(kind == 120) ||
		(kind == 136) ||
		(kind == 152) ||
		(kind == 168) ||
		(kind == 176) ||
		(kind == 184) ||
		(kind == 200) ||
		(kind == 216) ||
		(kind == 208) ||
		(kind == 232) ||
		(kind == 248))
}

// Identifies heap object header kinds that contain at least one GC-traced `val` field.
func xaAirVHdrKindHasValP(kind any) any {
	return ((kind == 8) ||
		(kind == 24) ||
		(kind == 32) ||
		(kind == 40) ||
		(kind == 104) ||
		(kind == 120) ||
		(kind == 152) ||
		(kind == 168) ||
		(kind == 176) ||
		(kind == 200) ||
		(kind == 232))
}

// Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind.
func xaAirVHdrKindSizeOkP(kind any, sz any) any {
	if (kind == 8) {
		return (sz == 24)
	} else if ((kind == 40) || (kind == 72) || (kind == 216)) {
		return (sz == 16)
	} else if ((kind == 168) || (kind == 176)) {
		return (sz == 24)
	} else if ((kind == 24) || (kind == 200)) {
		return (sz == 32)
	} else if (kind == 48) {
		return (sz >= 24)
	} else if (kind == 32) {
		return (sz >= 40)
	} else if (kind == 208) {
		return (sz >= 56)
	} else if ((kind == 16) ||
		(kind == 56) ||
		(kind == 88) ||
		(kind == 104) ||
		(kind == 120) ||
		(kind == 136) ||
		(kind == 152) ||
		(kind == 184) ||
		(kind == 232) ||
		(kind == 248)) {
		return (sz >= 16)
	} else {
		return nil
	}
}

// Identifies internal runtime header kinds whose allocation is restricted to privileged modules.
func xaAirVHdrKindPrivAllocP(kind any) any {
	return ((kind == 24) ||
		(kind == 32) ||
		(kind == 168) ||
		(kind == 176) ||
		(kind == 200) ||
		(kind == 208) ||
		(kind == 232))
}

// Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`.
func xaAirVHdrKindNoFillP(kind any) any {
	return alOr(xaAirVHdrKindPrivAllocP(kind), func() any { return ((kind == 120) || (kind == 152)) })
}

// Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size.
func xaAirVHdrRangeHitsValP(kind any, hsz any, off any, width any) any {
	end := (off + width)
	if (kind == 8) {
		return ((off < 24) && (end > 8))
	} else if ((kind == 24) ||
		(kind == 40) ||
		(kind == 120) ||
		(kind == 152) ||
		(kind == 176) ||
		(kind == 200)) {
		return ((off < 16) && (end > 8))
	} else if (kind == 168) {
		return ((off < 24) && (end > 16))
	} else if (kind == 32) {
		return ((off < hsz) && (end > 32))
	} else if ((kind == 104) || (kind == 232)) {
		return ((off < hsz) && (end > 16))
	} else {
		return nil
	}
}

// Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil.
func xaAirVWriteBaseOp(opstr any, args any) any {
	if (alEqual(opstr, "l.memset") || alEqual(opstr, "l.memcpy")) {
		if pairp(args) {
			return alHead(args)
		} else {
			return nil
		}
	} else if (alEqual(opstr, "l.storex") ||
		alEqual(opstr, "v.store") ||
		alEqual(opstr, "l.cas") ||
		alEqual(opstr, "l.xadd") ||
		alEqual(opstr, "l.xchg")) {
		rem := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-type"))) { return alTail(args) }; return args }()
		if pairp(rem) {
			return alHead(rem)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking.
func xaAirVSeqOffs(off any, lim any, acc any) any {
	if (off >= lim) {
		return reverse(acc)
	} else {
		return xaAirVSeqOffs(alWrap((off + 8)), lim, alCons(off, acc))
	}
}

// Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects).
func xaAirVReqInitOffsets(hdr any) any {
	if ((hdr == nil) || (!numberp(hdr)) || (hdr < 0) || (!(alMod(hdr, 8) == 0))) {
		return nil
	} else {
		kind := alMod(hdr, 256)
		sz := alDiv((hdr - alMod(hdr, 256)), 256)
		if (kind == 8) {
			return []any{8, 16}
		} else if (kind == 24) {
			return []any{8}
		} else if (kind == 40) {
			return []any{8}
		} else if (kind == 120) {
			return []any{8}
		} else if (kind == 152) {
			return []any{8}
		} else if (kind == 168) {
			return []any{16}
		} else if (kind == 176) {
			return []any{8}
		} else if (kind == 200) {
			return []any{8}
		} else if (kind == 32) {
			if (sz > 4096) {
				return []any{alSym("fill-only")}
			} else if (sz >= 40) {
				return xaAirVSeqOffs(32, sz, nil)
			} else {
				return nil
			}
		} else if ((kind == 104) || (kind == 232)) {
			if (sz > 4096) {
				return []any{alSym("fill-only")}
			} else if (sz >= 24) {
				return xaAirVSeqOffs(16, sz, nil)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag.
func xaAirVCheckReqOffs(req any, wmap any, anyP any, pname any, fnName any, blkName any, src any, errs any) any {
	if (alTruthy(anyP) || (req == nil)) {
		return errs
	} else if alEq(alHead(req), alSym("fill-only")) {
		return xaAirVPushErr(
			errs,
			fnName,
			blkName,
			src,
			alCat("Large variable-size val allocation ", alCat(alStr(pname), " requires l.alloc.fill before l.tag")),
		)
	} else {
		off := alHead(req)
		if (!(alTruthy(xaSbHasP(off, wmap)))) {
			return xaAirVCheckReqOffs(
				alTail(req),
				wmap,
				anyP,
				pname,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					xaCat4(
						"l.alloc ptr ",
						alStr(pname),
						" missing val l.store init at offset ",
						xaCat3(alStr(off), " before l.tag", ""),
					),
				),
			)
		} else {
			return xaAirVCheckReqOffs(alTail(req), wmap, anyP, pname, fnName, blkName, src, errs)
		}
	}
}

// Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit.
func xaAirVEmitUntaggedErrs(keys any, untagged any, msgSfx any, fnName any, blkName any, src any, errs any) any {
	if (keys == nil) {
		return errs
	} else {
		k := alHead(keys)
		if (!(alTruthy(xaSbHasP(k, untagged)))) {
			return xaAirVEmitUntaggedErrs(alTail(keys), untagged, msgSfx, fnName, blkName, src, errs)
		} else {
			return xaAirVEmitUntaggedErrs(
				alTail(keys),
				untagged,
				msgSfx,
				fnName,
				blkName,
				src,
				xaAirVPushErr(errs, fnName, blkName, src, xaCat3("l.alloc result ", alStr(k), msgSfx)),
			)
		}
	}
}

// Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement.
func xaAirVCheckAllocImmArgs(opstr any, args any, valtbl any, dataMap any, privP any, fnName any, blkName any, src any, errs any) any {
	a0 := func() any { if pairp(args) { return nth(0, args) }; return nil }()
	a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
	a2 := func() any { if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) { return nth(2, args) }; return nil }()
	isFill := alEqual(opstr, "l.alloc.fill")
	fillValP := alAnd(isFill, func() any { return xaAirVOpIsValP(a2, valtbl, dataMap) })
	hasSz := alEq(xaAirVOpTag(a0), alSym("imm-i"))
	sz := func() any { if alTruthy(hasSz) { return xaAirVOpArg1(a0) }; return nil }()
	e1 := func() any {
		if (alTruthy(hasSz) && ((sz < 8) || (!(alMod(sz, 8) == 0)))) {
			return xaAirVPushErr(
				errs,
				fnName,
				blkName,
				src,
				alCat(opstr, " constant size must be >= 8 and 8-byte aligned"),
			)
		} else {
			return errs
		}
	}()
	hasHdr := alEq(xaAirVOpTag(a1), alSym("imm-i"))
	hdr := func() any { if alTruthy(hasHdr) { return xaAirVOpArg1(a1) }; return nil }()
	if (hasHdr == nil) {
		if (privP == nil) {
			return xaAirVPushErr(
				e1,
				fnName,
				blkName,
				src,
				alCat(opstr, " requires constant header in unprivileged mode"),
			)
		} else {
			return e1
		}
	} else if ((hdr < 0) || (!(alMod(hdr, 8) == 0))) {
		return xaAirVPushErr(
			e1,
			fnName,
			blkName,
			src,
			alCat(opstr, " constant header must be >= 0 and multiple of 8"),
		)
	} else {
		kind := alMod(hdr, 256)
		hsz := alDiv((hdr - kind), 256)
		ea := func() any {
			if alTruthy(xaAirVHdrKindValidP(kind)) {
				return e1
			} else {
				return xaAirVPushErr(
					e1,
					fnName,
					blkName,
					src,
					alCat(opstr, alCat(" unknown header kind ", alStr(kind))),
				)
			}
		}()
		ea2 := func() any {
			if (alTruthy(xaAirVHdrKindValidP(kind)) && (!(alTruthy(xaAirVHdrKindSizeOkP(kind, hsz))))) {
				return xaAirVPushErr(
					ea,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " header kind ", alStr(kind), alCat(" invalid size ", alStr(hsz))),
				)
			} else {
				return ea
			}
		}()
		eb := func() any {
			if (alTruthy(hasSz) && (!(hsz == sz))) {
				return xaAirVPushErr(
					ea2,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " header size ", alStr(hsz), alCat(" does not match alloc size ", alStr(sz))),
				)
			} else if ((hasSz == nil) && (privP == nil)) {
				return xaAirVPushErr(
					ea2,
					fnName,
					blkName,
					src,
					alCat(opstr, " with constant header requires matching constant size"),
				)
			} else {
				return ea2
			}
		}()
		ec := func() any {
			if ((privP == nil) && alTruthy(xaAirVHdrKindPrivAllocP(kind))) {
				return xaAirVPushErr(
					eb,
					fnName,
					blkName,
					src,
					xaCat4(opstr, " on header kind ", alStr(kind), " requires privileged module"),
				)
			} else if ((privP == nil) && alTruthy(isFill) && alTruthy(xaAirVHdrKindNoFillP(kind))) {
				return xaAirVPushErr(
					eb,
					fnName,
					blkName,
					src,
					alCat("l.alloc.fill not allowed on mixed-layout header kind ", alStr(kind)),
				)
			} else {
				return eb
			}
		}()
		if (alTruthy(isFill) &&
			(!alTruthy(fillValP)) &&
			(alTruthy(xaAirVHdrKindHasValP(kind)) || (!(xaAirVReqInitOffsets(hdr) == nil)))) {
			return xaAirVPushErr(
				ec,
				fnName,
				blkName,
				src,
				alCat("l.alloc.fill on GC-scanned header kind ", alCat(alStr(kind), " requires tagged val fill operand")),
			)
		} else if ((privP == nil) &&
			alTruthy(isFill) &&
			alTruthy(fillValP) &&
			(!alTruthy(xaAirVHdrKindHasValP(kind)))) {
			return xaAirVPushErr(
				ec,
				fnName,
				blkName,
				src,
				alCat("l.alloc.fill with tagged val fill not allowed on raw header kind ", alStr(kind)),
			)
		} else {
			return ec
		}
	}
}

// Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores.
func xaAirVCheckUntaggedStore(opstr any, args any, st any, valtbl any, dataMap any, privP any, fnName any, blkName any, src any, emitP any, errs any) any {
	mops := xaAirVMemOperands(args)
	mty := nth(0, mops)
	offOp := nth(2, mops)
	valOp := nth(3, mops)
	vty := xaAirVOpType(valOp, valtbl)
	valStoreOk := alAnd(
		alOr(
			alEqual(opstr, "l.store.wb"),
			func() any {
				return alOr((mty == nil), func() any { return xaAirVTypeIsP(mty, "val") })
			},
		),
		func() any {
			return xaAirVOpIsValP(valOp, valtbl, dataMap)
		},
	)
	hdr := alHead(st)
	wmap := nth(1, st)
	pref := nth(2, st)
	hasHdr := (numberp(hdr) && (hdr >= 0) && (alMod(hdr, 8) == 0))
	kind := func() any { if alTruthy(hasHdr) { return alMod(hdr, 256) }; return -1 }()
	hsz := func() any { if alTruthy(hasHdr) { return alDiv((hdr - kind), 256) }; return 0 }()
	tb := func() any {
		if (!(mty == nil)) {
			return xaAirTypeBytes(mty)
		} else if (!(vty == nil)) {
			return xaAirTypeBytes(vty)
		} else {
			return 8
		}
	}()
	sw := func() any { if (tb > 0) { return tb }; return 8 }()
	if (!(alEq(xaAirVOpTag(offOp), alSym("imm-i")))) {
		e1 := func() any {
			if (alTruthy(emitP) && (privP == nil)) {
				return xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat(opstr, " to untagged l.alloc ptr requires constant offset"),
				)
			} else {
				return errs
			}
		}()
		return alCons(st, e1)
	} else {
		off := xaAirVOpArg1(offOp)
		if ((privP == nil) && alTruthy(hasHdr) && ((off < 8) || ((off + sw) > hsz))) {
			e1 := func() any {
				if alTruthy(emitP) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat4(opstr, " to untagged l.alloc ptr offset ", alStr(off), " out of payload bounds"),
					)
				} else {
					return errs
				}
			}()
			return alCons(st, e1)
		} else if (alTruthy(hasHdr) && alTruthy(xaAirVHdrRangeHitsValP(kind, hsz, off, sw))) {
			if (alTruthy(valStoreOk) && (sw == 8) && (alMod(off, 8) == 0)) {
				return alCons([]any{hdr, xaSbPut(off, true, wmap), pref}, errs)
			} else {
				e1 := func() any {
					if (alTruthy(emitP) && (privP == nil)) {
						return xaAirVPushErr(
							errs,
							fnName,
							blkName,
							src,
							xaCat4(
								opstr,
								" non-val or unaligned write to GC-scanned offset ",
								alStr(off),
								" of untagged l.alloc ptr",
							),
						)
					} else {
						return errs
					}
				}()
				return alCons([]any{hdr, xaAirVSetDel(off, wmap), pref}, e1)
			}
		} else if ((privP == nil) && alTruthy(hasHdr) && (kind == 104) && (off < 16)) {
			if ((off == 8) &&
				(sw == 8) &&
				alTruthy(xaAirVTypeIsP(vty, "i64")) &&
				alEq(xaAirVOpTag(valOp), alSym("imm-i")) &&
				(xaAirVOpArg1(valOp) >= 0) &&
				(xaAirVOpArg1(valOp) <= alDiv((hsz - 16), 8))) {
				return alCons([]any{hdr, xaSbPut(alSym("vec-len-ok"), true, wmap), pref}, errs)
			} else {
				e1 := func() any {
					if alTruthy(emitP) {
						return xaAirVPushErr(
							errs,
							fnName,
							blkName,
							src,
							alCat(opstr, " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8"),
						)
					} else {
						return errs
					}
				}()
				return alCons([]any{hdr, xaAirVSetDel(alSym("vec-len-ok"), wmap), pref}, e1)
			}
		} else if alTruthy(valStoreOk) {
			return alCons([]any{hdr, xaSbPut(off, true, wmap), pref}, errs)
		} else {
			return alCons(st, errs)
		}
	}
}

// Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety.
func xaAirVStepAllocInsts(insts any, i any, n any, rstk any, untagged any, valtbl any, dataMap any, fnMap any, privP any, orderedVars any, emitP any, fnName any, blkName any, errs any) any {
	if (i >= n) {
		return []any{rstk, untagged, errs}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		spP := xaAirVIsSafepointP(inst, fnMap, privP)
		if (alEqual(opstr, "l.alloc") || alEqual(opstr, "l.alloc.fill")) {
			e0 := func() any { if alTruthy(emitP) { return xaAirVCheckAllocImmArgs(opstr, args, valtbl, dataMap, privP, fnName, blkName, src, errs) }; return errs }()
			e1 := func() any {
				if (alTruthy(emitP) && (alLen(untagged) > 0)) {
					return xaAirVEmitUntaggedErrs(
						orderedVars,
						untagged,
						" not tagged with l.tag before safepoint",
						fnName,
						blkName,
						src,
						e0,
					)
				} else {
					return e0
				}
			}()
			u1 := func() any { if alTruthy(spP) { return map[any]any{} }; return untagged }()
			hdr := func() any { if (pairp(args) && pairp(alTail(args)) && alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) { return xaAirVOpArg1(nth(1, args)) }; return nil }()
			prefilled := alAnd(
				alEqual(opstr, "l.alloc.fill"),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(
								pairp(alTail(args)),
								func() any {
									return alAnd(
										pairp(alTail(alTail(args))),
										func() any {
											return xaAirVOpIsValP(nth(2, args), valtbl, dataMap)
										},
									)
								},
							)
						},
					)
				},
			)
			u2 := func() any { if pairp(dsts) { return xaSbPut(xaAirVDstName(alHead(dsts)), []any{hdr, map[any]any{}, prefilled}, u1) }; return u1 }()
			return xaAirVStepAllocInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				u2,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				emitP,
				fnName,
				blkName,
				e1,
			)
		} else if (alEqual(opstr, "l.store") ||
			alEqual(opstr, "l.store.vol") ||
			alEqual(opstr, "l.store.rel") ||
			alEqual(opstr, "l.store.sc") ||
			alEqual(opstr, "l.store.wb")) {
			mops := xaAirVMemOperands(args)
			baseOp := nth(1, mops)
			bnm := func() any { if alEq(xaAirVOpTag(baseOp), alSym("var")) { return xaAirVOpArg1(baseOp) }; return nil }()
			st := func() any { if (bnm == nil) { return nil }; return xaSbGetVal(bnm, untagged) }()
			if (st == nil) {
				return xaAirVStepAllocInsts(
					insts,
					alWrap((i + 1)),
					n,
					rstk,
					untagged,
					valtbl,
					dataMap,
					fnMap,
					privP,
					orderedVars,
					emitP,
					fnName,
					blkName,
					errs,
				)
			} else {
				sr := xaAirVCheckUntaggedStore(
					opstr,
					args,
					st,
					valtbl,
					dataMap,
					privP,
					fnName,
					blkName,
					src,
					emitP,
					errs,
				)
				u1 := xaSbPut(bnm, alHead(sr), untagged)
				return xaAirVStepAllocInsts(
					insts,
					alWrap((i + 1)),
					n,
					rstk,
					u1,
					valtbl,
					dataMap,
					fnMap,
					privP,
					orderedVars,
					emitP,
					fnName,
					blkName,
					alTail(sr),
				)
			}
		} else if alEqual(opstr, "l.tag") {
			pOp := func() any { if pairp(args) { return alHead(args) }; return nil }()
			tOp := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
			pname := func() any { if alEq(xaAirVOpTag(pOp), alSym("var")) { return xaAirVOpArg1(pOp) }; return nil }()
			st := func() any { if (pname == nil) { return nil }; return xaSbGetVal(pname, untagged) }()
			e1 := func() any {
				if ((emitP == nil) || (st == nil)) {
					return errs
				} else {
					hdr := alHead(st)
					eTag := func() any {
						if (numberp(hdr) && (hdr >= 0) && (alMod(hdr, 8) == 0) && alEq(xaAirVOpTag(tOp), alSym("imm-i"))) {
							kind := alMod(hdr, 256)
							expTg := xaAirVHdrKindTag(kind)
							gotTg := xaAirVOpArg1(tOp)
							if (gotTg == expTg) {
								return errs
							} else {
								return xaAirVPushErr(
									errs,
									fnName,
									blkName,
									src,
									xaCat5(
										"l.tag tag ",
										alStr(gotTg),
										" does not match header kind ",
										alStr(kind),
										alCat(" (expected ", alCat(alStr(expTg), ")")),
									),
								)
							}
						} else {
							return errs
						}
					}()
					eVlen := func() any {
						if ((privP == nil) &&
							numberp(hdr) &&
							(hdr >= 0) &&
							(alMod(hdr, 8) == 0) &&
							(alMod(hdr, 256) == 104) &&
							(!(alTruthy(xaSbHasP(alSym("vec-len-ok"), nth(1, st)))))) {
							return xaAirVPushErr(
								eTag,
								fnName,
								blkName,
								src,
								alCat("vec allocation ", alCat(alStr(pname), " missing valid i64 length store at offset 8 before l.tag")),
							)
						} else {
							return eTag
						}
					}()
					req := func() any { if alTruthy(nth(2, st)) { return nil }; return xaAirVReqInitOffsets(hdr) }()
					return xaAirVCheckReqOffs(req, nth(1, st), nth(2, st), pname, fnName, blkName, src, eVlen)
				}
			}()
			u1 := func() any { if (pname == nil) { return untagged }; return xaAirVSetDel(pname, untagged) }()
			return xaAirVStepAllocInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				u1,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				emitP,
				fnName,
				blkName,
				e1,
			)
		} else {
			wbase := func() any { if (alTruthy(emitP) && (privP == nil)) { return xaAirVWriteBaseOp(opstr, args) }; return nil }()
			e0 := func() any {
				if ((!(wbase == nil)) &&
					alEq(xaAirVOpTag(wbase), alSym("var")) &&
					alTruthy(xaSbHasP(xaAirVOpArg1(wbase), untagged))) {
					return xaAirVPushErr(
						errs,
						fnName,
						blkName,
						src,
						xaCat3("Illegal ", opstr, " on untagged l.alloc ptr before l.tag"),
					)
				} else {
					return errs
				}
			}()
			isCe := ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter"))
			inCatch := (!(xaAirVStackCatchFrame(rstk) == nil))
			isCatchCall := alAnd(inCatch, func() any { return xaAirVAnyCallOpP(opstr) })
			e1 := func() any {
				if (alTruthy(emitP) &&
					(alTruthy(spP) || alTruthy(isCe) || alTruthy(isCatchCall)) &&
					(alLen(untagged) > 0)) {
					return xaAirVEmitUntaggedErrs(
						orderedVars,
						untagged,
						func() any { if (alTruthy(isCe) || alTruthy(isCatchCall)) { return " not tagged with l.tag before catch handler edge" }; return " not tagged with l.tag before safepoint" }(),
						fnName,
						blkName,
						src,
						e0,
					)
				} else {
					return e0
				}
			}()
			nr := func() any {
				if alTruthy(isCe) {
					return alCons([]any{alSym("catch"), nil, 0, 0}, rstk)
				} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
					if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) {
						return alTail(rstk)
					} else {
						return rstk
					}
				} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
					return alCons(alSym("arena"), rstk)
				} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
					if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) {
						return alTail(rstk)
					} else {
						return rstk
					}
				} else {
					return rstk
				}
			}()
			u1 := func() any { if alTruthy(spP) { return map[any]any{} }; return xaAirVSetDelDsts(dsts, untagged) }()
			return xaAirVStepAllocInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				u1,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				emitP,
				fnName,
				blkName,
				e1,
			)
		}
	}
}

// Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven.
func xaAirVAllocMergeWmapLoop(offs any, w1 any, w2 any, acc any) any {
	if (offs == nil) {
		return acc
	} else {
		off := alHead(offs)
		if (alTruthy(xaSbHasP(off, w1)) && alTruthy(xaSbHasP(off, w2))) {
			return xaAirVAllocMergeWmapLoop(alTail(offs), w1, w2, xaSbPut(off, true, acc))
		} else {
			return xaAirVAllocMergeWmapLoop(alTail(offs), w1, w2, acc)
		}
	}
}

// Tests equality between two initialized-offset sets for allocation dataflow convergence.
func xaAirVAllocWmapEqP(w1 any, w2 any) any {
	n1 := alLen(w1)
	n2 := alLen(w2)
	if (!(n1 == n2)) {
		return nil
	} else if (n1 == 0) {
		return true
	} else {
		return (alLen(xaAirVAllocMergeWmapLoop(mapKeys(w1), w1, w2, map[any]any{})) == n1)
	}
}

// Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join.
func xaAirVAllocMergeOne(st1 any, st2 any) any {
	hdr := func() any { if alEqual(alHead(st1), alHead(st2)) { return alHead(st1) }; return nil }()
	w1 := nth(1, st1)
	w2 := nth(1, st2)
	w := xaAirVAllocMergeWmapLoop(mapKeys(w1), w1, w2, map[any]any{})
	anyp := alAnd(nth(2, st1), func() any { return nth(2, st2) })
	return []any{hdr, w, anyp}
}

// Joins two untagged-allocation maps at a merge point, combining records for shared pointers.
func xaAirVAllocMergeLoop(keys any, u1 any, u2 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		s1 := xaSbGetVal(k, u1)
		s2 := xaSbGetVal(k, u2)
		if ((s1 == nil) && (s2 == nil)) {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, acc)
		} else if (s1 == nil) {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, xaSbPut(k, s2, acc))
		} else if (s2 == nil) {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, xaSbPut(k, s1, acc))
		} else {
			return xaAirVAllocMergeLoop(alTail(keys), u1, u2, xaSbPut(k, xaAirVAllocMergeOne(s1, s2), acc))
		}
	}
}

// Checks key-by-key equality between two untagged-allocation tracking maps of equal size.
func xaAirVAllocEqLoop(keys any, u1 any, u2 any) any {
	if (keys == nil) {
		return true
	} else {
		k := alHead(keys)
		s1 := xaSbGetVal(k, u1)
		s2 := xaSbGetVal(k, u2)
		if ((s1 == nil) && (s2 == nil)) {
			return xaAirVAllocEqLoop(alTail(keys), u1, u2)
		} else if ((s1 == nil) || (s2 == nil)) {
			return nil
		} else {
			if (alEqual(alHead(s1), alHead(s2)) &&
				alEqual(nth(2, s1), nth(2, s2)) &&
				alTruthy(xaAirVAllocWmapEqP(nth(1, s1), nth(1, s2)))) {
				return xaAirVAllocEqLoop(alTail(keys), u1, u2)
			} else {
				return nil
			}
		}
	}
}

// Tests whether two untagged-allocation maps are identical for fixpoint termination.
func xaAirVAllocEqP(u1 any, u2 any, orderedVars any) any {
	n1 := func() any { if (u1 == nil) { return 0 }; return alLen(u1) }()
	n2 := func() any { if (u2 == nil) { return 0 }; return alLen(u2) }()
	if (!(n1 == n2)) {
		return nil
	} else if (n1 == 0) {
		return true
	} else {
		return xaAirVAllocEqLoop(mapKeys(u1), u1, u2)
	}
}

// Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters.
func xaAirVAllocEdgeParams(argOps any, params any, uout any, acc any) any {
	if ((argOps == nil) || (params == nil)) {
		return acc
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			st := xaSbGetVal(xaAirVOpArg1(aop), uout)
			if (st == nil) {
				return xaAirVAllocEdgeParams(alTail(argOps), alTail(params), uout, acc)
			} else {
				return xaAirVAllocEdgeParams(alTail(argOps), alTail(params), uout, xaSbPut(pname, st, acc))
			}
		} else {
			return xaAirVAllocEdgeParams(alTail(argOps), alTail(params), uout, acc)
		}
	}
}

// Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes.
func xaAirVAllocPropEdges(edges any, uout any, blocks any, uinM any, wl any, inWl any, orderedVars any) any {
	if (edges == nil) {
		return []any{uinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tparams := xaAirBlkParams(xaAirVBlkAt(blocks, tb))
		uclean := xaAirVSetDelParams(tparams, uout)
		edgeU := xaAirVAllocEdgeParams(argOps, tparams, uout, uclean)
		oldH := xaSbGet(tb, uinM)
		newU := func() any {
			if (oldH == nil) {
				return edgeU
			} else if ((alTail(oldH) == nil) || (alLen(alTail(oldH)) == 0)) {
				return edgeU
			} else if ((edgeU == nil) || (alLen(edgeU) == 0)) {
				return alTail(oldH)
			} else {
				return xaAirVAllocMergeLoop(mapKeys(edgeU), alTail(oldH), edgeU, alTail(oldH))
			}
		}()
		changed := ((oldH == nil) || (!(alTruthy(xaAirVAllocEqP(alTail(oldH), newU, orderedVars)))))
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVAllocPropEdges(
			alTail(edges),
			uout,
			blocks,
			xaSbPut(tb, newU, uinM),
			alHead(wp),
			alTail(wp),
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks.
func xaAirVAllocDfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, uinM any, valtbl any, dataMap any, fnMap any, privP any, orderedVars any) any {
	if (wl == nil) {
		return uinM
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		ui := func() any {
			h := xaSbGet(b, uinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepAllocInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ui,
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
			nil,
			nil,
			nil,
			nil,
		)
		uout := nth(1, sres)
		term := xaAirBlkTerm(blk)
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		r1 := xaAirVAllocPropEdges(tedges, uout, blocks, uinM, remWl, remIwl, orderedVars)
		return xaAirVAllocDfLoop(
			nth(1, r1),
			nth(2, r1),
			blocks,
			blkidx,
			rstackM,
			alHead(r1),
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
		)
	}
}

// Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden.
func xaAirVAllocExitTermP(top any) any {
	return alOr(
		alEqual(top, "ret"),
		func() any {
			return alOr(
				alEqual(top, "trap"),
				func() any {
					return alOr(alEqual(top, "h.catch-ret"), func() any { return xaAirVTailcallOpP(top) })
				},
			)
		},
	)
}

// Emits final allocation-initialization and untagged-pointer diagnostics across all blocks.
func xaAirVAllocEmitBlks(blocks any, b any, nb any, rpoNum any, rstackM any, uinM any, valtbl any, dataMap any, fnMap any, privP any, orderedVars any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		ui := func() any {
			if (!(alTruthy(xaSbHasP(b, rpoNum)))) {
				return map[any]any{}
			} else {
				h := xaSbGet(b, uinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}
		}()
		sres := xaAirVStepAllocInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ui,
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
			true,
			fnName,
			bname,
			errs,
		)
		uout := nth(1, sres)
		e1 := nth(2, sres)
		term := xaAirBlkTerm(blk)
		if ((!(term == nil)) &&
			alTruthy(xaAirVAllocExitTermP(alStr(xaAirTermOp(term)))) &&
			(alLen(uout) > 0)) {
			return xaAirVAllocEmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				uinM,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				fnName,
				xaAirVEmitUntaggedErrs(
					orderedVars,
					uout,
					alCat(" not tagged with l.tag before ", alStr(xaAirTermOp(term))),
					fnName,
					bname,
					xaAirTermSrc(term),
					e1,
				),
			)
		} else {
			return xaAirVAllocEmitBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				rpoNum,
				rstackM,
				uinM,
				valtbl,
				dataMap,
				fnMap,
				privP,
				orderedVars,
				fnName,
				e1,
			)
		}
	}
}

// Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters.
func xaAirVSeedPtrParams(params any, valtbl any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		ty := xaAirVParamType(p)
		vty := xaAirVValType(nm, valtbl)
		nacc := func() any { if (alTruthy(xaAirVTypeIsP(ty, "ptr")) || alTruthy(xaAirVTypeIsP(vty, "ptr"))) { return xaSbPut(nm, true, acc) }; return acc }()
		return xaAirVSeedPtrParams(alTail(params), valtbl, nacc)
	}
}

// Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags.
func xaAirVCheckP1AndAllocExt(fn any, rpoNum any, rstackM any, dataMap any, fnMap any, privP any, orderedVars any, doP1 any, doAlloc any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	e1 := func() any {
		if (doP1 == nil) {
			return errs
		} else {
			p1B0In0 := xaAirVSeedPtrParams(xaAirFnParams(fn), valtbl, map[any]any{})
			p1B0In := func() any { if (nb > 0) { return xaAirVSeedPtrParams(xaAirBlkParams(xaAirVBlkAt(blocks, 0)), valtbl, p1B0In0) }; return p1B0In0 }()
			p1res := xaAirVP1DfLoop(
				[]any{0},
				xaSbPut(0, true, map[any]any{}),
				blocks,
				blkidx,
				rstackM,
				xaSbPut(0, p1B0In, map[any]any{}),
				xaSbPut(0, map[any]any{}, map[any]any{}),
				fnMap,
				privP,
				orderedVars,
			)
			return xaAirVP1EmitBlks(
				blocks,
				0,
				nb,
				rpoNum,
				rstackM,
				alHead(p1res),
				alTail(p1res),
				blkidx,
				fnMap,
				privP,
				orderedVars,
				fnName,
				errs,
			)
		}
	}()
	if (doAlloc == nil) {
		return e1
	} else {
		uinM := xaAirVAllocDfLoop(
			[]any{0},
			xaSbPut(0, true, map[any]any{}),
			blocks,
			blkidx,
			rstackM,
			xaSbPut(0, map[any]any{}, map[any]any{}),
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
		)
		return xaAirVAllocEmitBlks(
			blocks,
			0,
			nb,
			rpoNum,
			rstackM,
			uinM,
			valtbl,
			dataMap,
			fnMap,
			privP,
			orderedVars,
			fnName,
			e1,
		)
	}
}

// Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function.
func xaAirVCheckP1AndAlloc(fn any, rpoNum any, rstackM any, fnMap any, privP any, orderedVars any, errs any) any {
	return xaAirVCheckP1AndAllocExt(
		fn,
		rpoNum,
		rstackM,
		map[any]any{},
		fnMap,
		privP,
		orderedVars,
		true,
		true,
		errs,
	)
}

// Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op.
func xaAirVVarConsumedP(vn any, consumed any, valtbl any, blocks any) any {
	root := xaAirVRefineRoot(vn, valtbl, blocks, map[any]any{}, 0)
	return alOr(xaSbHasP(vn, consumed), func() any { return xaSbHasP(root, consumed) })
}

// Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op.
func xaAirVCheckConsumedVars(vars any, consumed any, valtbl any, blocks any, emitP any, fnName any, blkName any, src any, errs any) any {
	if ((emitP == nil) || (vars == nil)) {
		return errs
	} else {
		vn := alHead(vars)
		if (xaAirVVarConsumedP(vn, consumed, valtbl, blocks) == nil) {
			return xaAirVCheckConsumedVars(
				alTail(vars),
				consumed,
				valtbl,
				blocks,
				emitP,
				fnName,
				blkName,
				src,
				errs,
			)
		} else {
			return xaAirVCheckConsumedVars(
				alTail(vars),
				consumed,
				valtbl,
				blocks,
				emitP,
				fnName,
				blkName,
				src,
				xaAirVPushErr(
					errs,
					fnName,
					blkName,
					src,
					alCat("Use of consumed value ", alCat(alStr(vn), " after reuse op")),
				),
			)
		}
	}
}

// Increments root SSA use counts for each variable operand after resolving through h.refine chains.
func xaAirVIncUseVars(vars any, valtbl any, blocks any, usesM any) any {
	if (vars == nil) {
		return usesM
	} else {
		root := xaAirVRefineRoot(alHead(vars), valtbl, blocks, map[any]any{}, 0)
		cur := xaSbGetVal(root, usesM)
		nuses := xaSbPut(root, func() any { if (cur == nil) { return 1 }; return alWrap((cur + 1)) }(), usesM)
		return xaAirVIncUseVars(alTail(vars), valtbl, blocks, nuses)
	}
}

// Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks.
func xaAirVCountUsesInsts(insts any, i any, n any, valtbl any, blocks any, usesM any) any {
	if (i >= n) {
		return usesM
	} else {
		inst := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(inst))
		nuses := func() any { if alEqual(opstr, "h.refine") { return usesM }; return xaAirVIncUseVars(xaAirVInstVars(inst), valtbl, blocks, usesM) }()
		return xaAirVCountUsesInsts(insts, alWrap((i + 1)), n, valtbl, blocks, nuses)
	}
}

// Computes total root SSA use counts across all blocks' instructions and terminators in a function.
func xaAirVCountFnUses(blocks any, b any, nb any, valtbl any, usesM any) any {
	if (b >= nb) {
		return usesM
	} else {
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		u1 := xaAirVCountUsesInsts(insts, 0, xaAirVNinsts(insts), valtbl, blocks, usesM)
		term := xaAirBlkTerm(blk)
		u2 := func() any { if (term == nil) { return u1 }; return xaAirVIncUseVars(xaAirVTermVars(term), valtbl, blocks, u1) }()
		return xaAirVCountFnUses(blocks, alWrap((b + 1)), nb, valtbl, u2)
	}
}

// Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots.
func xaAirVStepConsumeInsts(insts any, i any, n any, rstk any, consumed any, valtbl any, blocks any, blkidx any, usesM any, emitP any, fnName any, blkName any, errs any, houts any) any {
	if (i >= n) {
		return []any{rstk, consumed, errs, houts}
	} else {
		inst := xaAirVInstAt(insts, i)
		op := xaAirInstOp(inst)
		opstr := alStr(op)
		flags := xaAirVOpFlags(xaAirOpInfo(op))
		args := xaAirInstArgs(inst)
		dsts := xaAirInstDsts(inst)
		src := xaAirInstSrc(inst)
		e1 := xaAirVCheckConsumedVars(
			xaAirVInstVars(inst),
			consumed,
			valtbl,
			blocks,
			emitP,
			fnName,
			blkName,
			src,
			errs,
		)
		isCons := xaAirVIsConsumingP(inst)
		cargs := func() any {
			if ((alEqual(opstr, "call.rt") ||
					alEqual(opstr, "tailcall.rt") ||
					alEqual(opstr, "call") ||
					alEqual(opstr, "call.u") ||
					alEqual(opstr, "tailcall")) &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
				return alTail(args)
			} else {
				return args
			}
		}()
		e2 := func() any {
			if (alTruthy(emitP) && alTruthy(isCons)) {
				if (pairp(cargs) && alEq(xaAirVOpTag(alHead(cargs)), alSym("var"))) {
					xnm := xaAirVOpArg1(alHead(cargs))
					ea := func() any {
						if (alTruthy(xaAirVChainHasFactLoop(xnm, "unique", valtbl, blocks, map[any]any{}, 0)) &&
							(xaAirVValConstOriginLoop(xnm, valtbl, blocks, map[any]any{}, 0) == nil)) {
							return e1
						} else {
							return xaAirVPushErr(
								e1,
								fnName,
								blkName,
								src,
								alCat("Consuming reuse op requires unique non-constant operand on ", alStr(xnm)),
							)
						}
					}()
					restVars := xaAirVCollectVarsWl(alTail(cargs), nil)
					eb := func() any {
						if alTruthy(xaAirVInListP(xnm, restVars)) {
							return xaAirVPushErr(
								ea,
								fnName,
								blkName,
								src,
								alCat("Consumed value ", alCat(alStr(xnm), " reused in same instruction args")),
							)
						} else {
							return ea
						}
					}()
					root := xaAirVRefineRoot(xnm, valtbl, blocks, map[any]any{}, 0)
					uc := func() any {
						u := xaSbGetVal(root, usesM)
						if (u == nil) {
							return 0
						} else {
							return u
						}
					}()
					if (uc > 1) {
						return xaAirVPushErr(
							eb,
							fnName,
							blkName,
							src,
							alCat("Consuming reuse op requires single-use unique operand on ", alCat(alStr(xnm), alCat(" (uses=", alCat(alStr(uc), ")")))),
						)
					} else {
						return eb
					}
				} else {
					return xaAirVPushErr(e1, fnName, blkName, src, "Consuming reuse op requires var as first operand")
				}
			} else {
				return e1
			}
		}()
		c1 := xaAirVSetDelDsts(dsts, consumed)
		c2 := func() any {
			if (alTruthy(isCons) && pairp(cargs) && alEq(xaAirVOpTag(alHead(cargs)), alSym("var"))) {
				xnm := xaAirVOpArg1(alHead(cargs))
				root := xaAirVRefineRoot(xnm, valtbl, blocks, map[any]any{}, 0)
				return xaSbPut(root, true, xaSbPut(xnm, true, c1))
			} else {
				return c1
			}
		}()
		cf := xaAirVStackCatchFrame(rstk)
		nh1 := func() any { if ((!(cf == nil)) && (!(nth(1, cf) == nil)) && alTruthy(xaAirVAnyCallOpP(opstr))) { return alCons([]any{[]any{[]any{nth(1, cf), nil, true}}, c2}, houts) }; return houts }()
		if ((!((flags & 128) == 0)) || alEqual(opstr, "h.catch.enter")) {
			hes := xaAirVInstHandlerEdgesArgs(args, blkidx, nil)
			hid := func() any { if pairp(hes) { return alHead(alHead(hes)) }; return nil }()
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				alCons([]any{alSym("catch"), hid, 0, 0}, rstk),
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				alCons([]any{hes, c2}, nh1),
			)
		} else if ((!((flags & 256) == 0)) || alEqual(opstr, "h.catch.exit")) {
			nr := func() any { if (pairp(rstk) && pairp(alHead(rstk)) && alEq(alHead(alHead(rstk)), alSym("catch"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		} else if ((!((flags & 32) == 0)) || alEqual(opstr, "h.arena.enter")) {
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				alCons(alSym("arena"), rstk),
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		} else if ((!((flags & 64) == 0)) || alEqual(opstr, "h.arena.exit")) {
			nr := func() any { if (pairp(rstk) && alEq(alHead(rstk), alSym("arena"))) { return alTail(rstk) }; return rstk }()
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				nr,
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		} else {
			return xaAirVStepConsumeInsts(
				insts,
				alWrap((i + 1)),
				n,
				rstk,
				c2,
				valtbl,
				blocks,
				blkidx,
				usesM,
				emitP,
				fnName,
				blkName,
				e2,
				nh1,
			)
		}
	}
}

// Propagates consumed-value status from CFG edge arguments to successor block parameters.
func xaAirVConsumeEdgeParams(argOps any, params any, cout any, valtbl any, blocks any, acc any) any {
	if ((argOps == nil) || (params == nil)) {
		return acc
	} else {
		aop := alHead(argOps)
		pname := xaAirVParamName(alHead(params))
		if (alEq(xaAirVOpTag(aop), alSym("var")) &&
			alTruthy(xaAirVVarConsumedP(xaAirVOpArg1(aop), cout, valtbl, blocks))) {
			return xaAirVConsumeEdgeParams(
				alTail(argOps),
				alTail(params),
				cout,
				valtbl,
				blocks,
				xaSbPut(pname, true, acc),
			)
		} else {
			return xaAirVConsumeEdgeParams(alTail(argOps), alTail(params), cout, valtbl, blocks, acc)
		}
	}
}

// Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth.
func xaAirVConsumeProp(edges any, cout any, blocks any, cinM any, wl any, inWl any, valtbl any, orderedVars any) any {
	if (edges == nil) {
		return []any{cinM, wl, inWl}
	} else {
		ed := alHead(edges)
		tb := alHead(ed)
		argOps := nth(1, ed)
		tparams := xaAirBlkParams(xaAirVBlkAt(blocks, tb))
		cclean := xaAirVSetDelParams(tparams, cout)
		edgeC := xaAirVConsumeEdgeParams(argOps, tparams, cout, valtbl, blocks, cclean)
		oldH := xaSbGet(tb, cinM)
		newC := func() any { if (oldH == nil) { return edgeC }; return xaAirVSetUnion(alTail(oldH), edgeC, orderedVars) }()
		changed := alOr((oldH == nil), func() any { return xaAirVSetGrewP(alTail(oldH), newC) })
		wp := func() any { if alTruthy(changed) { return xaAirVWlPush(tb, wl, inWl) }; return alCons(wl, inWl) }()
		return xaAirVConsumeProp(
			alTail(edges),
			cout,
			blocks,
			xaSbPut(tb, newC, cinM),
			alHead(wp),
			alTail(wp),
			valtbl,
			orderedVars,
		)
	}
}

// Propagates mid-block consumed sets to catch handler targets along exception edges.
func xaAirVConsumePropHandlers(houts any, blocks any, cinM any, wl any, inWl any, valtbl any, orderedVars any) any {
	if (houts == nil) {
		return []any{cinM, wl, inWl}
	} else {
		ho := alHead(houts)
		res := xaAirVConsumeProp(alHead(ho), nth(1, ho), blocks, cinM, wl, inWl, valtbl, orderedVars)
		return xaAirVConsumePropHandlers(
			alTail(houts),
			blocks,
			alHead(res),
			nth(1, res),
			nth(2, res),
			valtbl,
			orderedVars,
		)
	}
}

// Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks.
func xaAirVConsumeDfLoop(wl any, inWl any, blocks any, blkidx any, rstackM any, cinM any, valtbl any, orderedVars any) any {
	if (wl == nil) {
		return cinM
	} else {
		b := alHead(wl)
		remWl := alTail(wl)
		remIwl := xaAirVSetDel(b, inWl)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		ci := func() any {
			h := xaSbGet(b, cinM)
			if (h == nil) {
				return map[any]any{}
			} else {
				return alTail(h)
			}
		}()
		sres := xaAirVStepConsumeInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ci,
			valtbl,
			blocks,
			blkidx,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
		)
		orstk := alHead(sres)
		cout := nth(1, sres)
		houts0 := nth(3, sres)
		term := xaAirBlkTerm(blk)
		cf := xaAirVStackCatchFrame(orstk)
		houts := func() any {
			if ((!(term == nil)) &&
				(!(cf == nil)) &&
				(!(nth(1, cf) == nil)) &&
				alEqual(alStr(xaAirTermOp(term)), "h.catch-ret")) {
				return alCons([]any{[]any{[]any{nth(1, cf), nil, true}}, cout}, houts0)
			} else {
				return houts0
			}
		}()
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		p1 := xaAirVConsumeProp(tedges, cout, blocks, cinM, remWl, remIwl, valtbl, orderedVars)
		p2 := xaAirVConsumePropHandlers(
			houts,
			blocks,
			alHead(p1),
			nth(1, p1),
			nth(2, p1),
			valtbl,
			orderedVars,
		)
		return xaAirVConsumeDfLoop(
			nth(1, p2),
			nth(2, p2),
			blocks,
			blkidx,
			rstackM,
			alHead(p2),
			valtbl,
			orderedVars,
		)
	}
}

// Emits final use-after-consume and reuse-precondition diagnostics across all blocks.
func xaAirVConsumeEmitBlks(blocks any, b any, nb any, rpoNum any, rstackM any, cinM any, valtbl any, blkidx any, usesM any, fnName any, errs any) any {
	if (b >= nb) {
		return errs
	} else {
		blk := xaAirVBlkAt(blocks, b)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		rh := xaSbGet(b, rstackM)
		rstk := func() any { if (rh == nil) { return nil }; return alTail(rh) }()
		ci := func() any {
			if (!(alTruthy(xaSbHasP(b, rpoNum)))) {
				return map[any]any{}
			} else {
				h := xaSbGet(b, cinM)
				if (h == nil) {
					return map[any]any{}
				} else {
					return alTail(h)
				}
			}
		}()
		sres := xaAirVStepConsumeInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			rstk,
			ci,
			valtbl,
			blocks,
			blkidx,
			usesM,
			true,
			fnName,
			bname,
			errs,
			nil,
		)
		cout := nth(1, sres)
		e1 := nth(2, sres)
		term := xaAirBlkTerm(blk)
		e2 := func() any {
			if (term == nil) {
				return e1
			} else {
				return xaAirVCheckConsumedVars(
					xaAirVTermVars(term),
					cout,
					valtbl,
					blocks,
					true,
					fnName,
					bname,
					xaAirTermSrc(term),
					e1,
				)
			}
		}()
		return xaAirVConsumeEmitBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			rpoNum,
			rstackM,
			cinM,
			valtbl,
			blkidx,
			usesM,
			fnName,
			e2,
		)
	}
}

// Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map.
func xaAirVCheckConsumeUses(fn any, rpoNum any, rstackM any, orderedVars any, usesM any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	blkidx := xaAirFnBlkidx(fn)
	valtbl := xaAirFnValtbl(fn)
	fnName := xaAirFnName(fn)
	cinM := xaAirVConsumeDfLoop(
		[]any{0},
		xaSbPut(0, true, map[any]any{}),
		blocks,
		blkidx,
		rstackM,
		xaSbPut(0, map[any]any{}, map[any]any{}),
		valtbl,
		orderedVars,
	)
	return xaAirVConsumeEmitBlks(blocks, 0, nb, rpoNum, rstackM, cinM, valtbl, blkidx, usesM, fnName, errs)
}

// Counts root SSA uses and runs full consume-on-reuse verification on a function.
func xaAirVCheckConsume(fn any, rpoNum any, rstackM any, orderedVars any, errs any) any {
	blocks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(fn)
	usesM := xaAirVCountFnUses(blocks, 0, nb, valtbl, map[any]any{})
	return xaAirVCheckConsumeUses(fn, rpoNum, rstackM, orderedVars, usesM, errs)
}

// Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots.
func xaAirM4aCheckTcSlots(slots any, errs any) any {
	if (slots == nil) {
		return errs
	} else {
		s := alHead(slots)
		nm := alHead(s)
		off := nth(1, s)
		info := xaAirTcSlotInfo(nm)
		e1 := func() any { if (pairp(info) && alEqual(alHead(info), off) && (nth(1, info) == nil)) { return errs }; return alCons(alCat("tc-slot mismatch: ", nm), errs) }()
		return xaAirM4aCheckTcSlots(alTail(slots), e1)
	}
}

// Self-test helper asserting that every negative AIR test case parses cleanly but fails verification.
func xaAirM4aCheckRejectAll(cases any, privOpt any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		src := nth(1, c)
		pr := xaAirParseStr(src)
		e1 := func() any {
			if (alHead(pr) == nil) {
				return alCons(alCat(tag, ": parse failed"), errs)
			} else {
				vr := xaAirVerifyModOpts(alTail(pr), privOpt)
				if (alHead(vr) == nil) {
					return errs
				} else {
					return alCons(alCat(tag, ": expected reject, got pass"), errs)
				}
			}
		}()
		return xaAirM4aCheckRejectAll(alTail(cases), privOpt, e1)
	}
}

// Self-test helper asserting that every positive AIR test case parses and passes verification cleanly.
func xaAirM4aCheckPassAll(cases any, privOpt any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		src := nth(1, c)
		pr := xaAirParseStr(src)
		e1 := func() any {
			if (alHead(pr) == nil) {
				return alCons(xaCat3(tag, ": parse failed: ", alStr(alTail(pr))), errs)
			} else {
				vr := xaAirVerifyModOpts(alTail(pr), privOpt)
				if alTruthy(alHead(vr)) {
					return errs
				} else {
					return alCons(xaCat3(tag, ": expected pass, got ", alStr(nth(1, vr))), errs)
				}
			}
		}()
		return xaAirM4aCheckPassAll(alTail(cases), privOpt, e1)
	}
}

// Self-test helper asserting that every malformed AIR test case is rejected by the parser.
func xaAirM4aCheckParseReject(cases any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		src := nth(1, c)
		pr := xaAirParseStr(src)
		e1 := func() any { if (alHead(pr) == nil) { return errs }; return alCons(alCat(tag, ": expected parse reject, got pass"), errs) }()
		return xaAirM4aCheckParseReject(alTail(cases), e1)
	}
}

// True when some verifier error string in `vr-errs` contains `needle`.
func xaAirM4aErrsHaveP(vrErrs any, needle any) any {
	if (!pairp(vrErrs)) {
		return nil
	} else if (stringp(alHead(vrErrs)) && (stringFind(alHead(vrErrs), needle, 0) >= 0)) {
		return true
	} else {
		return xaAirM4aErrsHaveP(alTail(vrErrs), needle)
	}
}

// Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
// unrelated rejection cannot mask a missing check.
func xaAirM4aCheckRejectMsg(cases any, privOpt any, errs any) any {
	if (cases == nil) {
		return errs
	} else {
		c := alHead(cases)
		tag := alHead(c)
		pr := xaAirParseStr(nth(1, c))
		e1 := func() any {
			if (alHead(pr) == nil) {
				return alCons(alCat(tag, ": parse failed"), errs)
			} else {
				vr := xaAirVerifyModOpts(alTail(pr), privOpt)
				if alTruthy(alHead(vr)) {
					return alCons(alCat(tag, ": expected reject, got pass"), errs)
				} else if alTruthy(xaAirM4aErrsHaveP(nth(1, vr), nth(2, c))) {
					return errs
				} else {
					return alCons(xaCat3(tag, ": rejected without the expected error: ", alStr(nth(1, vr))), errs)
				}
			}
		}()
		return xaAirM4aCheckRejectMsg(alTail(cases), privOpt, e1)
	}
}

// Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
// safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
func xaAirM4aPtrMemErrs(errs any) any {
	helper := "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))"
	sig := "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) "
	viaMem := alCat(sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))")
	negUnpriv := []any{
		[]any{
			"unpriv-ptr-through-memory",
			alCat("(air-module m ", helper, " ", viaMem, ")"),
			"moves a raw ptr through memory",
		},
		[]any{
			"unpriv-ptr-loadx",
			alCat("(air-module m ", sig, "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) ", "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
			"l.loadx moves a raw ptr",
		},
		[]any{
			"unpriv-ptr-storex",
			alCat("(air-module m ", sig, "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
			"l.storex moves a raw ptr",
		},
	}
	negPriv := []any{
		[]any{
			"p1-ptr-through-memory",
			alCat("(air-module m (attrs privileged) ", helper, " ", viaMem, ")"),
			"Rule P1 violation: ptr p2 used after a safepoint",
		},
		[]any{
			"p1-ptr-through-memory-join",
			alCat("(air-module m (attrs privileged) ", helper, " ", "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) ", "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) ", "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) ", "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) ", "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
			"Rule P1 violation: ptr p2 used after a safepoint",
		},
	}
	posPriv := []any{
		[]any{
			"p1-ptr-memory-before-safepoint",
			alCat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) ", "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))"),
		},
		[]any{
			"p1-ptr-memory-laundered-i64",
			alCat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))"),
		},
	}
	return xaAirM4aCheckPassAll(
		posPriv,
		true,
		xaAirM4aCheckRejectMsg(negPriv, true, xaAirM4aCheckRejectMsg(negUnpriv, nil, errs)),
	)
}

// Negative unprivileged-operation AIR cases.
func xaAirM4aNegUnprivCases() any {
	return []any{
		[]any{
			"unpriv-ptr-to-i64",
			"(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))",
		},
		[]any{
			"unpriv-i64-to-ptr",
			"(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))",
		},
		[]any{
			"unpriv-ptr-add",
			"(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))",
		},
		[]any{
			"unpriv-val-from-i64",
			"(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))",
		},
		[]any{
			"unpriv-hp-get",
			"(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))",
		},
		[]any{
			"unpriv-hp-set",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))",
		},
		[]any{
			"unpriv-hl-get",
			"(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))",
		},
		[]any{
			"unpriv-hl-set",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))",
		},
		[]any{
			"unpriv-fp-get",
			"(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))",
		},
		[]any{
			"unpriv-sym-addr",
			"(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))",
		},
		[]any{
			"unpriv-noguard",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))",
		},
		[]any{
			"unpriv-entry",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))",
		},
		[]any{
			"unpriv-entry-upper",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))",
		},
		[]any{
			"unpriv-tc-caps-mask",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))",
		},
		[]any{
			"unpriv-tc-sandbox-store",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))",
		},
		[]any{
			"unpriv-tc-sandbox-index",
			"(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))",
		},
		[]any{
			"unpriv-tc-neg-idx",
			"(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))",
		},
		[]any{
			"unpriv-tc-oob-idx",
			"(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))",
		},
		[]any{
			"unpriv-tc-dyn-idx",
			"(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))",
		},
		[]any{
			"unpriv-alloca",
			"(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))",
		},
		[]any{
			"unpriv-icache-flush",
			"(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))",
		},
	}
}

// Negative privileged-operation AIR cases. (part a).
func xaAirM4aNegPrivCasesA() any {
	return []any{
		[]any{
			"p1-i64-to-ptr",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))",
		},
		[]any{
			"p1-ptr-param",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))",
		},
		[]any{
			"p1-ptr-add-param",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))",
		},
		[]any{
			"p1-load-ptr",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))",
		},
		[]any{
			"priv-tc-scalar-idx",
			"(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))",
		},
		[]any{
			"priv-tc-mv-oob",
			"(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))",
		},
		[]any{
			"bad-sym-addr-imm",
			"(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))",
		},
		[]any{
			"bad-ptr-to-i64",
			"(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))",
		},
		[]any{
			"bad-sys-arg-val",
			"(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))",
		},
		[]any{
			"bad-sys-too-many",
			"(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))",
		},
		[]any{
			"bad-sys-bogus",
			"(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))",
		},
		[]any{
			"bad-memcpy-arg",
			"(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))",
		},
		[]any{
			"bad-memcpy-val",
			"(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))",
		},
	}
}

// Negative privileged-operation AIR cases. (part b).
func xaAirM4aNegPrivCasesB() any {
	return []any{
		[]any{
			"bad-memset-arg",
			"(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))",
		},
		[]any{
			"bad-memset-data",
			"(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))",
		},
		[]any{
			"dup-entry-alias",
			"(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))",
		},
		[]any{
			"entry-fn-collision",
			"(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))",
		},
		[]any{
			"entry-reserved-collision",
			"(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))",
		},
		[]any{
			"bad-alloca-zero",
			"(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))",
		},
		[]any{
			"bad-alloca-too-big",
			"(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))",
		},
		[]any{
			"bad-alloca-dyn",
			"(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))",
		},
		[]any{
			"bad-alloca-dst-i64",
			"(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))",
		},
		[]any{
			"bad-icache-arg0-ptr",
			"(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))",
		},
		[]any{
			"bad-icache-no-sync",
			"(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))",
		},
		[]any{
			"p1-alloca-across-call",
			"(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))",
		},
	}
}

// Negative privileged-operation AIR cases.
func xaAirM4aNegPrivCases() any {
	return append(xaAirM4aNegPrivCasesA(), xaAirM4aNegPrivCasesB())
}

// Malformed data-declaration AIR cases.
func xaAirM4aBadDataParseCases() any {
	return []any{
		[]any{
			"bad-bytes-int",
			"(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))",
		},
		[]any{
			"bad-bytes-300",
			"(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))",
		},
		[]any{
			"bad-raw-sym",
			"(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))",
		},
	}
}

// Negative R1 allocation and vector AIR cases. (part a).
func xaAirM4aR1NegCasesA() any {
	return []any{
		[]any{
			"r1-3a-fill-raw-pair",
			"(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3a-fill-raw-vec",
			"(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"r1-3b-dyn-sz-const-hdr",
			"(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3b-fill-dyn-sz-const-hdr",
			"(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3c-dyn-hdr-unpriv",
			"(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-7-vmovemask-bad-imm-type",
			"(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))",
		},
		[]any{
			"r1-7-vreduce-bad-imm-type",
			"(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))",
		},
		[]any{
			"rev-c1-fill-raw-data",
			"(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c1-fill-f64-data",
			"(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c1-store-f64-data",
			"(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c2-small-pair",
			"(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c2-small-cell",
			"(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-vec-fill-no-len",
			"(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
	}
}

// Negative R1 allocation and vector AIR cases. (part b).
func xaAirM4aR1NegCasesB() any {
	return []any{
		[]any{
			"rev-c3-vec-fill-oob-len",
			"(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-empty-vec-no-len",
			"(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-clo-fill",
			"(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))",
		},
		[]any{
			"rev-c3-rawstruct-fill",
			"(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c4-raw-store-untagged-pair",
			"(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-c4-hdr-store-untagged",
			"(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"rev-h1-fill-ptr",
			"(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))",
		},
		[]any{
			"rev-h2-vreduce-bogus-op",
			"(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))",
		},
		[]any{
			"rev-h2-vreduce-two-vecs",
			"(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))",
		},
		[]any{
			"rev-h2-vreduce-float-and",
			"(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))",
		},
		[]any{
			"rev-h3-vmovemask-extra-arg",
			"(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))",
		},
		[]any{
			"rev-h3-vreduce-extra-arg",
			"(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))",
		},
		[]any{
			"rev-h3-vreduce-type-extra-arg",
			"(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))",
		},
	}
}

// Negative R1 allocation and vector AIR cases.
func xaAirM4aR1NegCases() any {
	return append(xaAirM4aR1NegCasesA(), xaAirM4aR1NegCasesB())
}

// Positive R1 allocation and vector AIR cases.
func xaAirM4aR1PosCases() any {
	return []any{
		[]any{
			"r1-3-pos-fill-val-pair",
			"(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))",
		},
		[]any{
			"r1-3-pos-fill-raw-i64vec",
			"(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-c3-pos-vec-fill-with-len",
			"(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))",
		},
		[]any{
			"rev-h2-pos-vreduce-upper-min",
			"(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))",
		},
		[]any{
			"r1-7-pos-vreduce-sym",
			"(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))",
		},
		[]any{
			"r1-7-pos-vmovemask-type",
			"(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))",
		},
	}
}

// A `tag` refinement contradicting the value's `kind` admits only the header word of a tag-N object (the union
// member guard's subtag probe); offsets past it and any access through a non-pointer tag fail closed.
// Negative tag-refinement offset AIR cases.
func xaAirM4aOwNegCases() any {
	return []any{
		[]any{
			"rev-ow-pair-tag5-far",
			"(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))",
		},
		[]any{
			"rev-ow-pair-tag5-car",
			"(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))",
		},
		[]any{
			"rev-ow-string-tag5-past-hdr",
			"(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))",
		},
		[]any{
			"rev-ow-pair-tag0-word",
			"(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))",
		},
	}
}

// Positive tag-refinement offset AIR cases.
func xaAirM4aOwPosCases() any {
	return []any{
		[]any{
			"rev-ow-pos-string-tag5-hdr",
			"(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))",
		},
		[]any{
			"rev-ow-pos-pair-tag1-cdr",
			"(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))",
		},
	}
}

// Privileged AIR module source exercised by the M4a self-test.
func xaAirM4aPrivSrc() any {
	return "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))"
}

// Checks privileged-module parsing, round-trip printing, and verification.
func xaAirM4aPrivStage(e0 any) any {
	p1 := xaAirParseStr(xaAirM4aPrivSrc())
	e1 := func() any {
		if (alHead(p1) == nil) {
			return alCons(alCat("priv-parse: ", alStr(alTail(p1))), e0)
		} else {
			s1 := xaAirPrintMod(alTail(p1))
			p2 := xaAirParseStr(s1)
			vpriv := xaAirVerifyStrPriv(s1)
			vunpriv := xaAirVerifyStr(s1)
			eRt := func() any { if (alTruthy(alHead(p2)) && alEqual(s1, xaAirPrintMod(alTail(p2)))) { return e0 }; return alCons("priv-roundtrip mismatch", e0) }()
			eVp := func() any { if alTruthy(alHead(vpriv)) { return eRt }; return alCons(alCat("priv-verify failed: ", alStr(nth(1, vpriv))), eRt) }()
			if (alHead(vunpriv) == nil) {
				return eVp
			} else {
				return alCons("priv-mod unexpectedly passed unpriv verify", eVp)
			}
		}
	}()
	return e1
}

// Checks the positive TC case and rejects unprivileged operations.
func xaAirM4aUnprivStage(e1 any) any {
	posUnprivTc := xaAirVerifyStr("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))")
	e1b := func() any { if alTruthy(alHead(posUnprivTc)) { return e1 }; return alCons(alCat("pos-unpriv-tc failed: ", alStr(nth(1, posUnprivTc))), e1) }()
	negUnpriv := xaAirM4aNegUnprivCases()
	e2 := xaAirM4aCheckRejectAll(negUnpriv, true, e1b)
	return e2
}

// Rejects privileged P1, TC, entry, and allocation cases, then checks raw-pointer memory cases.
func xaAirM4aPrivNegStage(e2 any) any {
	negPriv := xaAirM4aNegPrivCases()
	e3 := xaAirM4aPtrMemErrs(xaAirM4aCheckRejectAll(negPriv, true, e2))
	return e3
}

// Checks malformed data and empty-entry rejections.
func xaAirM4aDataStage(e3 any) any {
	badDataParse := xaAirM4aBadDataParseCases()
	e3b := xaAirM4aCheckParseReject(badDataParse, e3)
	astBadData := xaAirVerifyMod(xaAirMkMod("m_bad_data", []any{[]any{"b", "bytes", 123}}, nil, nil))
	e3c := func() any { if (alHead(astBadData) == nil) { return e3b }; return alCons("ast-bad-data unexpectedly verified", e3b) }()
	badEntry := xaAirParseStr("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))")
	e4 := func() any { if (alHead(badEntry) == nil) { return e3c }; return alCons("empty (entry) unexpectedly parsed", e3c) }()
	return e4
}

// Checks R1 allocation and vector negative and positive cases.
func xaAirM4aR1Stage(e4 any) any {
	r1NegUnpriv := xaAirM4aR1NegCases()
	e5 := xaAirM4aCheckRejectAll(r1NegUnpriv, nil, e4)
	r1PosUnpriv := xaAirM4aR1PosCases()
	e6 := xaAirM4aCheckPassAll(r1PosUnpriv, nil, e5)
	return e6
}

// Checks tag-refinement offset negative and positive cases.
func xaAirM4aOwStage(e6 any) any {
	owNeg := xaAirM4aOwNegCases()
	e7 := xaAirM4aCheckRejectAll(owNeg, nil, e6)
	owPos := xaAirM4aOwPosCases()
	e8 := xaAirM4aCheckPassAll(owPos, nil, e7)
	return e8
}

// Covers device fence syntax, op-specific ordering and the volatile-store write barrier invariant.
func xaAirM4aMmioStage(errs any) any {
	prefix := "(air-module mmio (func f ((dst val) (v val) (p ptr) (n i64)) -> ()\n                   (attrs (effects write sync)) (block entry ((dst val) (v val) (p ptr) (n i64)) "
	suffix := " (ret))))"
	good := []any{
		[]any{
			"volatile-store-and-fence",
			alCat(prefix, "(l.store.vol i64 p (i 0) n) (l.fence (ord io-rel)) (l.fence io-seq)", suffix),
		},
	}
	bad := []any{
		[]any{"volatile-val-store-needs-wb", alCat(prefix, "(l.store.vol val dst (i 8) v)", suffix)},
		[]any{
			"io-order-is-not-atomic-order",
			alCat(prefix, "(l.store.rel i64 p (i 0) n (ord io-rel))", suffix),
		},
		[]any{"fence-has-no-result", alCat(prefix, "(= (u i64) (l.fence) (ord io-acq))", suffix)},
		[]any{"mixed-fence-orders", alCat(prefix, "(l.fence io-acq (ord io-seq))", suffix)},
		[]any{"fence-does-not-ignore-operand", alCat(prefix, "(l.fence (i 42) (ord io-seq))", suffix)},
		[]any{"fence-must-name-order", alCat(prefix, "(l.fence n)", suffix)},
		[]any{
			"volatile-store-has-no-order",
			alCat(prefix, "(l.store.vol i64 p (i 0) n (ord sc))", suffix),
		},
		[]any{
			"io-order-cannot-hide",
			alCat(prefix, "(l.store.vol i64 p (i 0) n (ord sc) (attr ordering io-rel))", suffix),
		},
		[]any{"term-has-no-order", alCat(prefix, "(ret (ord io-seq)))))")},
	}
	return xaAirM4aCheckRejectAll(bad, nil, xaAirM4aCheckPassAll(good, nil, errs))
}

// Tail calls hand the callee's results to the caller's caller unchanged, so a closure or `rt_b_*` target (tagged
// `val`s) and a direct or module-defined `tailcall.rt` callee must match the caller's return types: a raw `f64` return
// (the unboxed convention) or no results take neither a `ret-guard` nor a `val` result, while `val` callers, matching
// raw tail calls and the never-returning `rt_b_error` stay legal.
func xaAirM4aTailcallStage(errs any) any {
	eff := "(attrs (effects read write alloc move hp trap div noreturn))"
	gVal := alCat("(func g ((y val)) -> (val) ", eff, " (block entry ((y val)) (ret y)))")
	gF64 := alCat("(func g ((y f64)) -> (f64) ", eff, " (block entry ((y f64)) (ret y)))")
	rF64 := alCat("(func rt_raw_f64 ((y f64)) -> (f64) ", eff, " (block entry ((y f64)) (ret y)))")
	rI64 := alCat("(func rt_raw_i64 ((y i64)) -> (i64) ", eff, " (block entry ((y i64)) (ret y)))")
	rVal2 := alCat("(func rt_val2 ((y val)) -> (val val) ", eff, " (block entry ((y val)) (ret y y)))")
	fv := alCat("(func f ((c val) (x val)) -> (f64) ", eff, " (block entry ((c val) (x val)) ")
	vv := alCat("(func f ((c val) (x val)) -> (val) ", eff, " (block entry ((c val) (x val)) ")
	v0 := alCat("(func f ((c val) (x val)) -> () ", eff, " (block entry ((c val) (x val)) ")
	bad := []any{
		[]any{
			"tcclo-guard-raw-f64-ret",
			alCat("(air-module m ", fv, "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))"),
			"tailcall.clo ret-guard requires single val return signature",
		},
		[]any{
			"tcclo-raw-f64-ret",
			alCat("(air-module m ", fv, "(tailcall.clo c x (attr pure t)))))"),
			"tailcall.clo requires an all-val caller return signature",
		},
		[]any{
			"tcclo-void-ret",
			alCat("(air-module m ", v0, "(tailcall.clo c x (attr pure t)))))"),
			"tailcall.clo requires an all-val caller return signature (the caller returns no values)",
		},
		[]any{
			"tcrt-funcall-raw-f64-ret",
			alCat("(air-module m ", fv, "(tailcall.rt (sym rt_b_funcall) c x))))"),
			"tailcall.rt to rt_b_funcall requires an all-val caller return signature",
		},
		[]any{
			"tcrt-funcall-void-ret",
			alCat("(air-module m ", v0, "(tailcall.rt (sym rt_b_funcall) c x))))"),
			"tailcall.rt to rt_b_funcall requires an all-val caller return signature (the caller returns no values)",
		},
		[]any{
			"tcrt-apply-guard-raw-f64-ret",
			alCat("(air-module m ", fv, "(tailcall.rt (sym rt_b_apply) c x (attr ret-guard \"f64\")))))"),
			"tailcall.rt ret-guard requires single val return signature",
		},
		[]any{
			"tcrt-module-raw-f64-callee-val-ret",
			alCat("(air-module m ", rF64, " (func f ((x f64)) -> (val) ", eff, " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))"),
			"tailcall.rt to rt_raw_f64 ret #0 does not match caller return type",
		},
		[]any{
			"tcrt-module-raw-i64-callee-f64-ret",
			alCat("(air-module m ", rI64, " (func f ((x i64)) -> (f64) ", eff, " (block entry ((x i64)) (tailcall.rt (sym rt_raw_i64) x))))"),
			"tailcall.rt to rt_raw_i64 ret #0 does not match caller return type",
		},
		[]any{
			"tcrt-module-val2-callee-val-ret",
			alCat("(air-module m ", rVal2, " (func f ((x val)) -> (val) ", eff, " (block entry ((x val)) (tailcall.rt (sym rt_val2) x))))"),
			"tailcall.rt to rt_val2 return arity does not match caller",
		},
		[]any{
			"tc-val-callee-raw-f64-ret",
			alCat("(air-module m ", gVal, " ", fv, "(tailcall (sym g) x))))"),
			"tailcall to g ret #0 does not match caller return type",
		},
		[]any{
			"tc-raw-f64-callee-val-ret",
			alCat("(air-module m ", gF64, " (func f ((x f64)) -> (val) ", eff, " (block entry ((x f64)) (tailcall (sym g) x))))"),
			"tailcall to g ret #0 does not match caller return type",
		},
	}
	good := []any{
		[]any{
			"tcclo-guard-val-ret",
			alCat("(air-module m ", vv, "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))"),
		},
		[]any{
			"tcrt-funcall-val-ret",
			alCat("(air-module m ", vv, "(tailcall.rt (sym rt_b_funcall) c x))))"),
		},
		[]any{
			"tcrt-error-void-ret",
			alCat("(air-module m ", v0, "(tailcall.rt (sym rt_b_error) c x))))"),
		},
		[]any{
			"tcrt-module-raw-f64-callee-raw-f64-ret",
			alCat("(air-module m ", rF64, " (func f ((x f64)) -> (f64) ", eff, " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))"),
		},
		[]any{
			"tcrt-module-val-callee-val2-ret",
			alCat("(air-module m ", gVal, " (func f ((x val)) -> (val val) ", eff, " (block entry ((x val)) (tailcall.rt (sym g) x))))"),
		},
		[]any{
			"tc-raw-f64-callee-raw-f64-ret",
			alCat("(air-module m ", gF64, " (func f ((x f64)) -> (f64) ", eff, " (block entry ((x f64)) (tailcall (sym g) x))))"),
		},
	}
	return xaAirM4aCheckPassAll(good, nil, xaAirM4aCheckRejectMsg(bad, nil, errs))
}

// Effective capability masks: a call or closure of a module function charges what its body transitively uses (the
// frontend's rule), so an over-declared pure helper verifies, while a transitive or mutually recursive print, a closure
// of a printing function, a declared !dyn and a call out of the module still charge their callers.
func xaAirM4aEffCapsStage(errs any) any {
	e := "(attrs (effects read write alloc move hp trap div) (caps io))"
	pr := "(= (r0 val) (call.rt (sym rt_b_print) x) (cap io))"
	gp := alCat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) ", pr, " (ret x)))")
	gq := alCat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) (ret x)))")
	gm := alCat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) (= (r val) (call (sym f) x)) (ret r)))")
	gmp := alCat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) ", pr, " (= (r val) (call (sym f) x)) (ret r)))")
	f := alCat("(func f ((x val)) -> (val) ", e, " (block entry ((x val)) (tailcall (sym g) x)))")
	m0 := "(func main () -> (val) (attrs (effects read write alloc move hp trap div) (caps)) (block entry () "
	cf := alCat(m0, "(= (v val) (h.const (i 3))) (tailcall (sym f) v)))")
	cg := alCat(m0, "(= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))")
	fd := "(func f ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) (caps io dyn)) (block entry ((x val)) (ret x)))"
	fx := alCat("(func f ((x val)) -> (val) ", e, " (block entry ((x val)) (= (r val) (call (sym ext_fn) x)) (ret r)))")
	return xaAirM4aCheckPassAll(
		[]any{
			[]any{"effcap-overdeclared-call", alCat("(air-module m ", gq, " ", f, " ", cf, ")")},
			[]any{"effcap-overdeclared-closure", alCat("(air-module m ", gq, " ", cg, ")")},
			[]any{"effcap-overdeclared-mutual", alCat("(air-module m ", gm, " ", f, " ", cf, ")")},
		},
		nil,
		xaAirM4aCheckRejectMsg(
			[]any{
				[]any{
					"effcap-transitive-print",
					alCat("(air-module m ", gp, " ", f, " ", cf, ")"),
					"tailcall f: requires 1",
				},
				[]any{
					"effcap-closure-print",
					alCat("(air-module m ", gp, " ", cg, ")"),
					"h.clo.new g: requires 1",
				},
				[]any{
					"effcap-mutual-print",
					alCat("(air-module m ", gmp, " ", f, " ", cf, ")"),
					"tailcall f: requires 1",
				},
				[]any{
					"effcap-declared-dyn",
					alCat("(air-module m ", fd, " ", cf, ")"),
					"tailcall f: requires 256",
				},
				[]any{
					"effcap-outside-call",
					alCat("(air-module m ", fx, " ", cf, ")"),
					"tailcall f: requires 1",
				},
			},
			nil,
			errs,
		),
	)
}

// Verify AIR text as an unprivileged module given the compiler's sibling closure signatures `ext` (name -> sig).
func xaAirM4aVerifyExt(src any, ext any) any {
	pr := xaAirParseStr(src)
	if alTruthy(alHead(pr)) {
		return xaAirVerifyModExtOpts(alTail(pr), nil, ext)
	} else {
		return []any{nil, []any{"parse failed"}}
	}
}

// Effective-mask closures stay sealed: a `__xa_b_*` or `__acr_b_*` closure is the builtin's even beside a same-named
// decoy (pure, or declaring the cap it never uses), the caps attrs of a module function's closure may only name valid
// caps the creator holds or the target declares (bits beyond the target's are charged to the creator's own mask), and a
// sibling (dyn Trait) thunk charges nothing.
func xaAirM4aEffCapsCloStage(errs any) any {
	e := "(attrs (effects read write alloc move hp trap div) (caps"
	xp := alCat(" ((a val) (b val)) -> (val) ", e, " exec)) (block entry ((a val) (b val)) (ret a)))")
	dp := alCat("(func __xa_b_print ((x val)) -> (val) ", e, ")) (block entry ((x val)) (ret x)))")
	m2 := alCat("(func main ((a val) (b val)) -> (val) ", e, ")) (block entry ((a val) (b val)) ", "(= (c val) (h.clo.new (sym ")
	m2e := ")) (cap exec)) (= (r val) (call.clo c a b) (attr pure t)) (ret r)))"
	g0 := alCat("(func g ((x val)) -> (val) ", e, ")) (block entry ((x val)) (ret x)))")
	gq := alCat("(func g ((x val)) -> (val) ", e, " io)) (block entry ((x val)) (ret x)))")
	m0 := alCat("(func main () -> (val) ", e, ")) (block entry () (= (c val) (h.clo.new (sym ")
	cn := "(= (c val) (h.clo.new (sym g)) (cap net)) (ret c)))"
	mn := alCat("(func main () -> (val) ", e, " net)) (block entry () ", cn)
	mk := alCat("(func mk () -> (val) ", e, " io)) (block entry () (= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))")
	mkn := alCat("(func mk () -> (val) ", e, " net)) (block entry () ", cn)
	mm := alCat("(func main () -> (val) ", e, ")) (block entry () (= (r val) (call (sym mk))) (ret r)))")
	sigs := xaSbPut("__xat_dyn_t_u", []any{0, 1, 1}, xaSbPut("sib_io", []any{0, 1, 1}, map[any]any{}))
	vt := xaAirM4aVerifyExt(
		alCat("(air-module m (func mk () -> (val) ", e, ")) (block entry () (= (c val) ", "(h.clo.new (sym __xat_dyn_t_u))) (ret c))) ", mm, ")"),
		sigs,
	)
	vs := xaAirM4aVerifyExt(
		alCat("(air-module m (func mk () -> (val) ", e, " io)) (block entry () (= (c val) ", "(h.clo.new (sym sib_io))) (ret c))) ", mm, ")"),
		sigs,
	)
	e1 := func() any {
		if (!alTruthy(alHead(vt))) {
			return alCons(alCat("effcap-ext-dyn-thunk: expected pass, got ", alStr(nth(1, vt))), errs)
		} else if (alTruthy(alHead(vs)) || (!(alTruthy(xaAirM4aErrsHaveP(nth(1, vs), "call mk: requires 1"))))) {
			return alCons(alCat("effcap-ext-sibling: expected call mk: requires 1, got ", alStr(nth(1, vs))), errs)
		} else {
			return errs
		}
	}()
	return xaAirM4aCheckPassAll(
		[]any{
			[]any{"effcap-clo-attr-held", alCat("(air-module m ", g0, " ", mn, ")")},
			[]any{"effcap-clo-attr-forgiven", alCat("(air-module m ", gq, " ", mk, " ", mm, ")")},
		},
		nil,
		xaAirM4aCheckRejectMsg(
			[]any{
				[]any{
					"effcap-alias-decoy-exec",
					alCat("(air-module m (func __xa_b_sys-exec", xp, " ", m2, "__xa_b_sys-exec", m2e, ")"),
					"h.clo.new: requires exec",
				},
				[]any{
					"effcap-acr-decoy-exec",
					alCat("(air-module m (func __acr_b_sys_exec", xp, " ", m2, "__acr_b_sys_exec", m2e, ")"),
					"h.clo.new: requires exec",
				},
				[]any{
					"effcap-alias-decoy-print",
					alCat("(air-module m ", dp, " ", m0, "__xa_b_print)) (cap io)) (ret c)))", ")"),
					"h.clo.new: requires io",
				},
				[]any{
					"effcap-clo-attr-excess",
					alCat("(air-module m ", g0, " ", m0, "g)) (cap net)) (ret c))))"),
					"h.clo.new: requires net",
				},
				[]any{
					"effcap-clo-attr-unknown",
					alCat("(air-module m ", g0, " ", m0, "g)) (attr caps bogus)) (ret c))))"),
					"Unknown capability bogus",
				},
				[]any{
					"effcap-clo-attr-unknown-forgiven",
					alCat("(air-module m ", gq, " ", m0, "g)) (cap io) (attr caps bogus)) (ret c))))"),
					"Unknown capability bogus",
				},
				[]any{
					"effcap-clo-attr-beyond-target",
					alCat("(air-module m ", gq, " ", m0, "g)) (attr caps 9)) (ret c))))"),
					"h.clo.new: requires (9)",
				},
				[]any{
					"effcap-clo-attr-charged",
					alCat("(air-module m ", g0, " ", mkn, " ", mm, ")"),
					"call mk: requires 8",
				},
			},
			nil,
			e1,
		),
	)
}

// AIR text of trivial pure filler functions f_<i>..f_<n-1>, padding a module to the parallel verifier's size.
func xaAirM4aAirFill(i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirM4aAirFill(
			alWrap((i + 1)),
			n,
			alCat(acc, " (func f_", alStr(i), " ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) ", "(caps)) (block entry ((x val)) (ret x)))"),
		)
	}
}

// The ACR pass's parallel module verifier (xa-acr-verify-mod-par) returns exactly the sequential result, effective
// masks included: at its parallel size a pure caller of an over-declared helper passes, and a printing one fails alike.
func xaAirM4aEffCapsParStage(errs any) any {
	e := "(attrs (effects read write alloc move hp trap div) (caps"
	fill := xaAirM4aAirFill(0, xaAcrPgMinFns(), "")
	main := alCat("(func main () -> (val) ", e, ")) (block entry () (= (v val) (h.const (i 3))) (tailcall (sym g) v)))")
	pq := xaAirParseStr(alCat("(air-module m", fill, " (func g ((x val)) -> (val) ", e, " io)) (block entry ((x val)) ", "(ret x))) ", main, ")"))
	pp := xaAirParseStr(alCat("(air-module m", fill, " (func g ((x val)) -> (val) ", e, " io)) (block entry ((x val)) ", "(= (r val) (call.rt (sym rt_b_print) x) (cap io)) (ret x))) ", main, ")"))
	ok := alAnd(
		alHead(pq),
		func() any {
			return alAnd(alHead(pp), func() any { return xaAcrPgP(xaAirModFuncs(alTail(pq))) })
		},
	)
	vq := func() any { if alTruthy(ok) { return xaAcrVerifyModPar(alTail(pq), nil) }; return nil }()
	vp := func() any { if alTruthy(ok) { return xaAcrVerifyModPar(alTail(pp), nil) }; return nil }()
	if (!alTruthy(ok)) {
		return alCons("effcap-par: parity modules did not parse at the parallel size", errs)
	} else if (!(alEqual(vq, []any{true, nil}) && alEqual(vq, xaAirVerifyModOpts(alTail(pq), nil)))) {
		return alCons(alCat("effcap-par-overdeclared: expected (t nil), got ", alStr(vq)), errs)
	} else if (!((alHead(vp) == nil) && alEqual(vp, xaAirVerifyModOpts(alTail(pp), nil)))) {
		return alCons(alCat("effcap-par-print: parallel and sequential results differ: ", alStr(vp)), errs)
	} else {
		return errs
	}
}

// End-to-end M4a self-test covering privileged ops, round-trip printing, negative privilege/P1/TC/data/entry cases
// and tail-call return signatures.
func xaAirM4aSelftest() any {
	e0 := xaAirM4aCheckTcSlots(
		[]any{
			[]any{"thread-kind", 8},
			[]any{"old-alt-start", 64},
			[]any{"old-alt-end", 72},
			[]any{"semi-size", 80},
			[]any{"is-major", 96},
			[]any{"weak-sym-head", 104},
			[]any{"weak-sym-dirty", 112},
			[]any{"gc-minor-cnt", 144},
			[]any{"gc-major-cnt", 152},
			[]any{"gc-bytes-alloc", 160},
			[]any{"gc-bytes-live", 168},
			[]any{"non-main", 272},
			[]any{"equal-depth", 440},
			[]any{"fmt-depth", 448},
			[]any{"errbuf", 65536},
			[]any{"efw", 66560},
		},
		nil,
	)
	e8 := xaAirM4aOwStage(xaAirM4aR1Stage(xaAirM4aDataStage(xaAirM4aPrivNegStage(xaAirM4aUnprivStage(xaAirM4aPrivStage(e0))))))
	e9 := xaAirM4aEffCapsParStage(xaAirM4aEffCapsCloStage(xaAirM4aEffCapsStage(xaAirM4aTailcallStage(xaAirM4aMmioStage(e8)))))
	if (e9 == nil) {
		return []any{true, "xa-air-m4a-selftest"}
	} else {
		return []any{nil, "xa-air-m4a-selftest", reverse(e9)}
	}
}

// Audit every audited B3 cold-sink routine in `xa-air-dual-b3-sinks` from its actual AIR-L body in `xa-air-rt-core-mod`,
// and confirm non-sinks (`rt_add2`, `rt_b_cons`) fail the body audit.
func xaAirW13bAuditSinks(sinks any, errs any) any {
	rm := xaAirRtCoreMod("x86-64")
	if alTruthy(xaAirErrP(rm)) {
		return alCons("b3-rt-core-mod-err", errs)
	} else {
		rtM := func() any { if (pairp(rm) && alEq(alHead(rm), alSym("air-mod"))) { return rm }; return alTail(rm) }()
		rtFm := xaAirSroaFnMap(xaAirModFuncs(rtM), map[any]any{})
		e1 := xaAirW13bAuditSinkList(sinks, rtFm, errs)
		e2 := func() any { if (alHas(rtFm, "rt_add2") && alTruthy(xaAirW13bAuditSinkFn(alGet(rtFm, "rt_add2")))) { return alCons("b3-non-sink-rt_add2-passed", e1) }; return e1 }()
		if (alHas(rtFm, "rt_b_cons") && alTruthy(xaAirW13bAuditSinkFn(alGet(rtFm, "rt_b_cons")))) {
			return alCons("b3-non-sink-rt_b_cons-passed", e2)
		} else {
			return e2
		}
	}
}

// Build a list of `n` copies of `v`.
func xaAirW13bRepN(n any, v any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaAirW13bRepN(alWrap((n - 1)), v, alCons(v, acc))
	}
}

// W13-B unit selftest: layout engine (x64 SysV, AArch64, Win64; Tier-1, Tier-2, raw-mv, standalone raw-mv, legacy
// SIMD overflow), real AIR-body B3 sink audit & placement, `xa-air-dual-abi-desc` (XAO1 & XAO7), and ABI verifier.
func xaAirW13bSelftest() any {
	x64 := xaAirRaTargetX64()
	a64 := xaAirRaTargetA64()
	w64 := xaAirRaTargetWin64()
	f17 := xaAirW13bRepN(17, "f64", nil)
	f33 := xaAirW13bRepN(33, "f64", nil)
	lx17 := xaAirIntArgLayout(x64, alSym("raw-f64-v2"), f17, []any{"f64"})
	la17 := xaAirIntArgLayout(a64, alSym("raw-f64-v2"), f17, []any{"f64"})
	lw17 := xaAirIntArgLayout(w64, alSym("raw-f64-v2"), f17, []any{"f64"})
	lx33 := xaAirIntArgLayout(x64, alSym("raw-f64-v2"), f33, []any{"f64"})
	lmv := xaAirIntArgLayout(x64, alSym("raw-mv"), []any{"val", "val"}, []any{"i64", "f64", "val", "f64"})
	lmvw := xaAirIntArgLayout(
		w64,
		alSym("raw-mv"),
		[]any{"val"},
		[]any{"f64", "f64", "f64", "f64", "f64", "f64", "f64"},
	)
	e0 := xaAirW13bAuditSinks(xaAirDualB3Sinks(), nil)
	e1 := func() any {
		if (alEqual(xaAirIntArgSlot(lx17, 8), []any{alSym("fp"), "xmm8"}) &&
			alEqual(xaAirIntArgSlot(lx17, 14), []any{alSym("fp"), "xmm14"}) &&
			alEqual(xaAirIntArgSlot(lx17, 15), []any{alSym("tier2"), 0}) &&
			alEqual(xaAirIntArgSlot(lx17, 16), []any{alSym("tier2"), 1}) &&
			(xaAirIntTier2Count(lx17) == 2)) {
			return e0
		} else {
			return alCons("x64-v2-17", e0)
		}
	}()
	e2 := func() any {
		if (alEqual(xaAirIntArgSlot(la17, 8), []any{alSym("fp"), "d16"}) &&
			alEqual(xaAirIntArgSlot(la17, 15), []any{alSym("fp"), "d23"}) &&
			alEqual(xaAirIntArgSlot(la17, 16), []any{alSym("tier2"), 0}) &&
			(xaAirIntTier2Count(la17) == 1)) {
			return e1
		} else {
			return alCons("a64-v2-17", e1)
		}
	}()
	e3 := func() any {
		if (alEqual(xaAirIntArgSlot(lw17, 5), []any{alSym("fp"), "xmm5"}) &&
			alEqual(xaAirIntArgSlot(lw17, 6), []any{alSym("extra"), 0, alSym("fp")}) &&
			(xaAirIntTier2Count(lw17) == 0)) {
			return e2
		} else {
			return alCons("win64-v2-unchanged", e2)
		}
	}()
	e4 := func() any {
		if (alEqual(xaAirIntArgSlot(lx33, 31), []any{alSym("tier2"), 16}) &&
			alEqual(xaAirIntArgSlot(lx33, 32), []any{alSym("boxed")}) &&
			(xaAirIntTier2Count(lx33) == 17)) {
			return e3
		} else {
			return alCons("x64-v2-33-boxed", e3)
		}
	}()
	e5 := func() any {
		if (alEqual(xaAirIntArgSlot(lmv, 0), []any{alSym("gpr"), 0}) &&
			alEqual(xaAirIntRetSlot(lmv, 0), []any{alSym("gpr"), "rax"}) &&
			alEqual(xaAirIntRetSlot(lmv, 1), []any{alSym("fp"), "xmm0"}) &&
			alEqual(xaAirIntRetSlot(lmv, 2), []any{alSym("gpr"), "rdx"}) &&
			alEqual(xaAirIntRetSlot(lmv, 3), []any{alSym("fp"), "xmm1"}) &&
			alEqual(xaAirIntRetSlot(lmvw, 5), []any{alSym("fp"), "xmm5"}) &&
			alEqual(xaAirIntRetSlot(lmvw, 6), []any{alSym("fp-overflow"), 6})) {
			return e4
		} else {
			return alCons("raw-mv-layout", e4)
		}
	}()
	b3Blk := xaAirMkBlk(
		0,
		"cold_err",
		nil,
		[]any{
			xaAirMkInst(
				[]any{[]any{"p0", "ptr"}},
				"l.alloc",
				[]any{[]any{alSym("imm-i"), 16}, []any{alSym("imm-i"), 0}},
				nil,
				nil,
				nil,
			),
			xaAirMkInst(nil, "call.rt", []any{[]any{alSym("imm-sym"), "rt_err_type"}}, nil, nil, nil),
			xaAirMkInst(
				nil,
				"call.rt",
				[]any{[]any{alSym("imm-sym"), "rt_err_len_type"}, []any{alSym("var"), "x"}},
				nil,
				nil,
				nil,
			),
		},
		xaAirMkTerm("unreachable", nil, nil, nil),
		[]any{"cold"},
	)
	b3Rw := xaAirH2lB3BoxAtSink(b3Blk, alPut(map[any]any{}, "x", true))
	b3Is := xaAirBlkInsts(b3Rw)
	e6 := func() any {
		if ((alLen(b3Is) == 4) &&
			alEqual(alStr(xaAirInstOp(alVecRef(b3Is, 0))), "l.alloc") &&
			alEqual(alStr(xaAirInstOp(alVecRef(b3Is, 1))), "call.rt") &&
			alEqual(alStr(xaAirInstOp(alVecRef(b3Is, 2))), "h.f64.box") &&
			alEqual(alStr(xaAirInstOp(alVecRef(b3Is, 3))), "call.rt")) {
			return e5
		} else {
			return alCons("b3-box-placement", e5)
		}
	}()
	wmod0 := xaAirParseMod(alHead(xaStdParseLisp("(air-module m (func __air_lam_pt-x_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))")))
	wfn0 := func() any { if alTruthy(xaAirErrP(wmod0)) { return nil }; return alHead(xaAirModFuncs(alTail(wmod0))) }()
	wmod := func() any {
		if (wfn0 == nil) {
			return wmod0
		} else {
			return xaAirOk(
				xaAirMkMod(
					"m",
					nil,
					[]any{
						xaAirMkFn(
							xaAirFnName(wfn0),
							xaAirFnParams(wfn0),
							xaAirFnRets(wfn0),
							xaAirFnEffects(wfn0),
							xaAirFnCaps(wfn0),
							xaAirFnBlocks(wfn0),
							xaAirFnValtbl(wfn0),
							xaAirFnValord(wfn0),
							xaAirFnBlkidx(wfn0),
							[]any{"closed-world"},
						),
					},
					nil,
				),
			)
		}
	}()
	umod := xaAirParseMod(alHead(xaStdParseLisp("(air-module m (func __air_lam_q_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))")))
	xao7Min := bytesConcat([]any{"XAO7", bytesU32(0), xaAirStZeros(88, nil)})
	d1 := func() any { if alTruthy(xaAirErrP(wmod)) { return "" }; return xaAirDualAbiDesc(nil, alTail(wmod), nil, "OBJ") }()
	d7 := func() any { if alTruthy(xaAirErrP(wmod)) { return "" }; return xaAirDualAbiDesc(nil, alTail(wmod), true, xao7Min) }()
	du := func() any { if alTruthy(xaAirErrP(umod)) { return "" }; return xaAirDualAbiDesc(nil, alTail(umod), nil, "OBJ") }()
	p1 := xaAirDualAbiDescExtract(nil, d1)
	recs := func() any { if stringp(p1) { return alHead(xaStdParseLisp(p1)) }; return nil }()
	rec0 := func() any { if pairp(recs) { return alHead(recs) }; return nil }()
	wsym := func() any { if (pairp(rec0) && (xaListLen(rec0) == 5)) { return nth(1, rec0) }; return "" }()
	e7 := func() any {
		if (!stringp(p1)) {
			return alCons([]any{"b4-p1-nil", d1}, e6)
		} else if (!(alEqual(d7, xao7Min))) {
			return alCons("b4-xao7-modified", e6)
		} else if (!(alEqual(du, "OBJ"))) {
			return alCons([]any{"b4-user-name-spoof", du}, e6)
		} else if (!(pairp(rec0) &&
			(xaListLen(rec0) == 5) &&
			alEq(nth(0, rec0), alSym("abi-desc")) &&
			stringp(wsym) &&
			(alLen(wsym) > 24) &&
			alTruthy(stringEqAt(wsym, 0, "__air_w_")) &&
			alEqual(alSub(wsym, alWrap((alLen(wsym) - 5)), alLen(wsym)), "_pt-x") &&
			alEqual(nth(2, rec0), []any{alSym("params"), []any{0, "f64", alSym("fp"), "xmm0"}}) &&
			alEqual(nth(3, rec0), []any{alSym("rets"), []any{0, "f64", alSym("fp"), "xmm0"}}) &&
			alEqual(nth(4, rec0), []any{alSym("dropped-guards")}))) {
			return alCons([]any{"b4-shape", rec0}, e6)
		} else {
			return e6
		}
	}()
	w64Fn := xaAirMkFn(
		"__air_lam_w64_f7",
		[]any{
			[]any{"a0", "f64", nil},
			[]any{"a1", "f64", nil},
			[]any{"a2", "f64", nil},
			[]any{"a3", "f64", nil},
			[]any{"a4", "f64", nil},
			[]any{"a5", "f64", nil},
			[]any{"a6", "f64", nil},
		},
		[]any{"f64"},
		0,
		0,
		[]any{},
		map[any]any{},
		nil,
		map[any]any{},
		[]any{"raw-f64-v2"},
	)
	w64Ev := xaBeX64Tier2DumpEvTgt(w64Fn, nil, w64)
	e8 := func() any {
		if ((stringFind(w64Ev, "(5 f64 fp xmm5)", 0) >= 0) &&
			(stringFind(w64Ev, "(6 f64 extra (0 fp))", 0) >= 0) &&
			(stringFind(w64Ev, "xmm6", 0) < 0)) {
			return e7
		} else {
			return alCons("win64-mir-dump-ev", e7)
		}
	}()
	e9 := xaAirW13bVerifySt(e8)
	if (e9 == nil) {
		return []any{true, "xa-air-w13b-selftest"}
	} else {
		return []any{nil, "xa-air-w13b-selftest", reverse(e9)}
	}
}

// Build a copy of caller function `fc` with `(attr abi abiv)` attached to its first instruction `ci0`.
func xaAirW13bMkAbiC(fc any, cb0 any, ci0 any, abiv any) any {
	nb := xaAirMkBlk(
		0,
		"e",
		xaAirBlkParams(cb0),
		[]any{
			xaAirMkInst(
				xaAirInstDsts(ci0),
				xaAirInstOp(ci0),
				xaAirInstArgs(ci0),
				xaAirInstFacts(ci0),
				xaAirInstSrc(ci0),
				[]any{alCons("abi", abiv)},
			),
		},
		xaAirBlkTerm(cb0),
		nil,
	)
	return xaAirMkFn(
		xaAirFnName(fc),
		xaAirFnParams(fc),
		xaAirFnRets(fc),
		xaAirFnEffects(fc),
		xaAirFnCaps(fc),
		[]any{nb},
		xaAirFnValtbl(fc),
		xaAirFnValord(fc),
		xaAirFnBlkidx(fc),
		nil,
	)
}

// M1-Opus unit check: parsed W13-B internal attrs fail `xa-air-verify-str` and inconsistent `(attr abi ...)` fails `xa-air-verify-mod`.
func xaAirW13bVerifySt(acc any) any {
	pRmv := xaAirVerifyStr("(air-module m (func f ((a val)) -> (val) (attrs raw-mv) (block e ((a val)) (ret a))))")
	pV2 := xaAirVerifyStr("(air-module m (func f ((a val)) -> (val) (attrs raw-f64-v2) (block e ((a val)) (ret a))))")
	pCw := xaAirVerifyStr("(air-module m (func f ((a val)) -> (val) (attrs closed-world) (block e ((a val)) (ret a))))")
	pr := xaAirParseStr("(air-module m (func g ((a val)) -> (val val) (block e ((a val)) (ret a a))) (func c ((a val)) -> (val) (block e ((a val)) (= ((x val) (y val)) (call.u (sym g) a)) (ret x))))")
	fns := func() any { if alTruthy(alHead(pr)) { return xaAirModFuncs(alTail(pr)) }; return nil }()
	fg := nth(0, fns)
	fc := nth(1, fns)
	fgRmv := xaAirMkFn(
		xaAirFnName(fg),
		xaAirFnParams(fg),
		xaAirFnRets(fg),
		xaAirFnEffects(fg),
		xaAirFnCaps(fg),
		xaAirFnBlocks(fg),
		xaAirFnValtbl(fg),
		xaAirFnValord(fg),
		xaAirFnBlkidx(fg),
		[]any{"closed-world", "raw-mv"},
	)
	cb0 := alVecRef(xaAirFnBlocks(fc), 0)
	ci0 := alVecRef(xaAirBlkInsts(cb0), 0)
	vMiss := xaAirVerifyMod(xaAirMkMod("m", nil, []any{fgRmv, fc}, nil))
	vBad := xaAirVerifyMod(
		xaAirMkMod(
			"m",
			nil,
			[]any{
				fgRmv,
				xaAirW13bMkAbiC(
					fc,
					cb0,
					ci0,
					[]any{
						[]any{alSym("raw-f64-v2")},
						[]any{alSym("params"), "val"},
						[]any{alSym("rets"), "val", "val"},
					},
				),
			},
			nil,
		),
	)
	vSwap := xaAirVerifyMod(
		xaAirMkMod(
			"m",
			nil,
			[]any{
				fgRmv,
				xaAirW13bMkAbiC(
					fc,
					cb0,
					ci0,
					[]any{[]any{alSym("raw-mv")}, []any{alSym("rets"), "val"}, []any{alSym("params"), "val", "val"}},
				),
			},
			nil,
		),
	)
	vStale := xaAirVerifyMod(
		xaAirMkMod(
			"m",
			nil,
			[]any{
				fg,
				xaAirW13bMkAbiC(
					fc,
					cb0,
					ci0,
					[]any{[]any{alSym("raw-mv")}, []any{alSym("params"), "val"}, []any{alSym("rets"), "val", "val"}},
				),
			},
			nil,
		),
	)
	e1 := func() any { if ((alHead(pRmv) == nil) && (alHead(pV2) == nil) && (alHead(pCw) == nil)) { return acc }; return alCons("w13b-reserved-attr-parse", acc) }()
	e2 := func() any {
		if ((alHead(vMiss) == nil) &&
			(alHead(vBad) == nil) &&
			(alHead(vSwap) == nil) &&
			(alHead(vStale) == nil)) {
			return e1
		} else {
			return alCons("w13b-verify-abi-mod", e1)
		}
	}()
	return e2
}

// Build a string of `n` NUL bytes for minimal XAO7 framing selftest fixtures.
func xaAirStZeros(n any, acc any) any {
	if (n <= 0) {
		return bytesConcat(acc)
	} else {
		return xaAirStZeros(alWrap((n - 1)), alCons(bytesByte(0), acc))
	}
}

