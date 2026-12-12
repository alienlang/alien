// [Alien pure view (go) | 55 fns, 0 structs | 0 effectful]
// effects: pmap=1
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

// Same-block `l.select` CSE and pure `i64`/`b1` def-near-use sinking.
// local
func xaAirR2ssCmpP(op any) any {
	return (alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.ult") ||
		alEqual(op, "l.ule"))
}

// local
func xaAirR2ssCountSels(insts []any, i int64, n int64, ns int64) int64 {
	if (i >= n) {
		return ns
	} else {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		hit := (alEqual(alStr(xaAirInstOp(ins)), "l.select") &&
			pairp(ds) &&
			(alTail(ds) == nil) &&
			alEqual(alStr(xaAirVDstType(alHead(ds))), "i64"))
		return xaAirR2ssCountSels(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(hit) { return alWrap((ns + 1)) }; return ns }(),
		)
	}
}

// local
func xaAirR2ssOpKey(o any) any {
	tg := xaAirVOpTag(o)
	if alEq(tg, alSym("var")) {
		return alCat("v:", xaAirVOpArg1(o))
	} else if alEq(tg, alSym("imm-i")) {
		return alCat("i:", alStr(xaAirVOpArg1(o)))
	} else {
		return nil
	}
}

// local
func xaAirR2ssCseSel(insts []any, i int64, n int64, seen any, subM any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			subM,
			chg,
		}
	} else {
		ins0 := alVecRef(insts, i)
		ins := func() any {
			if (alLen(subM) == 0) {
				return ins0
			} else {
				return xaAirMkInst(
					xaAirInstDsts(ins0),
					xaAirInstOp(ins0),
					xaAirOptSubstOps(xaAirInstArgs(ins0), subM, nil),
					xaAirInstFacts(ins0),
					xaAirInstSrc(ins0),
					xaAirInstAttrs(ins0),
				)
			}
		}()
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		if (alEqual(op, "l.select") &&
			pairp(ds) &&
			(alTail(ds) == nil) &&
			(xaListLen(as) == 3) &&
			(xaAirInstFacts(ins) == nil) &&
			(xaAirInstAttrs(ins) == nil)) {
			k0 := xaAirR2ssOpKey(nth(0, as))
			k1 := xaAirR2ssOpKey(nth(1, as))
			k2 := xaAirR2ssOpKey(nth(2, as))
			if ((k0 == nil) || (k1 == nil) || (k2 == nil)) {
				return xaAirR2ssCseSel(insts, alWrap((i + 1)), n, seen, subM, alCons(ins, acc), chg)
			} else {
				sk := alCat(alStr(xaAirVDstType(alHead(ds))), alCat("|", alCat(k0, alCat("|", alCat(k1, alCat("|", k2))))))
				hit := alGet(seen, sk)
				if (!(hit == nil)) {
					return xaAirR2ssCseSel(
						insts,
						alWrap((i + 1)),
						n,
						seen,
						alPut(subM, xaAirVDstName(alHead(ds)), []any{alSym("var"), hit}),
						acc,
						true,
					)
				} else {
					return xaAirR2ssCseSel(
						insts,
						alWrap((i + 1)),
						n,
						alPut(seen, sk, xaAirVDstName(alHead(ds))),
						subM,
						alCons(ins, acc),
						chg,
					)
				}
			}
		} else {
			return xaAirR2ssCseSel(insts, alWrap((i + 1)), n, seen, subM, alCons(ins, acc), chg)
		}
	}
}

// Pure non-pointer scalar ops eligible for same-block & NCA def-near-use sinking.
func xaAirR2ssPureSinkP(op any, dty any) any {
	return alAnd(
		(alEqual(dty, "i64") || alEqual(dty, "b1")),
		func() any {
			return alOr(
				xaAirR2ssCmpP(op),
				func() any {
					return (alEqual(op, "l.sub") ||
						alEqual(op, "l.add") ||
						alEqual(op, "l.sar") ||
						alEqual(op, "l.shl") ||
						alEqual(op, "l.select"))
				},
			)
		},
	)
}

// Non-safepoint non-call ops that only need their own operand deps flushed (everything else flushes all pending defs).
// local
func xaAirR2ssNoBarrierP(op any) any {
	return (alEqual(op, "l.storex") ||
		alEqual(op, "l.store") ||
		alEqual(op, "l.loadx") ||
		alEqual(op, "l.load") ||
		alEqual(op, "l.trunc") ||
		alEqual(op, "l.sext") ||
		alEqual(op, "l.zext") ||
		alEqual(op, "l.mul") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.shl") ||
		alEqual(op, "l.sar"))
}

// Sink pure `i64`/`b1` defs right before their first use in the same block; flush all pending defs at any call/safepoint.
// Fail-closed: if the worklist fuel ever runs out (unreachable on acyclic SSA), return original `insts` unchanged.
// local
func xaAirR2ssSinkScan(insts []any, i int64, n int64, pendM any, order any, acc any, chg any) any {
	if (i >= n) {
		tail := xaAirR2ssFlushOrd(reverse(order), pendM, acc)
		if (tail == nil) {
			return alCons(insts, nil)
		} else {
			return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(tail)) }; return insts }(), chg)
		}
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		one := (pairp(ds) && (alTail(ds) == nil))
		dn := func() any { if alTruthy(one) { return xaAirVDstName(alHead(ds)) }; return nil }()
		dty := func() any { if alTruthy(one) { return alStr(xaAirVDstType(alHead(ds))) }; return "" }()
		if (alTruthy(one) &&
			alTruthy(xaAirR2ssPureSinkP(op, dty)) &&
			(xaAirInstFacts(ins) == nil) &&
			(xaAirInstAttrs(ins) == nil)) {
			return xaAirR2ssSinkScan(insts, alWrap((i + 1)), n, alPut(pendM, dn, ins), alCons(dn, order), acc, chg)
		} else if ((!alTruthy(xaAirR2ssNoBarrierP(op))) ||
			(!(xaAirInstFacts(ins) == nil)) ||
			(!(xaAirInstAttrs(ins) == nil))) {
			acc1 := xaAirR2ssFlushOrd(reverse(order), pendM, acc)
			if (acc1 == nil) {
				return alCons(insts, nil)
			} else {
				return xaAirR2ssSinkScan(insts, alWrap((i + 1)), n, map[any]any{}, nil, alCons(ins, acc1), chg)
			}
		} else {
			fl := xaAirR2ssEmitDeps(as, pendM, acc, nil, alWrap((alWrap((4 * alLen(pendM))) + 64)))
			if (fl == nil) {
				return alCons(insts, nil)
			} else {
				return xaAirR2ssSinkScan(
					insts,
					alWrap((i + 1)),
					n,
					nth(1, fl),
					order,
					alCons(ins, nth(0, fl)),
					alOr(chg, func() any { return nth(2, fl) }),
				)
			}
		}
	}
}

// Emit all pending defs needed by `wl` in dependency order; returns `nil` if fuel is exhausted (fail-closed).
// local
func xaAirR2ssEmitDeps(wl any, pm any, acc any, did any, fuel int64) any {
	if (wl == nil) {
		return []any{acc, pm, did}
	} else if (fuel <= 0) {
		return nil
	} else {
		item := alHead(wl)
		rest := alTail(wl)
		if (pairp(item) && alEq(alHead(item), alSym("emit"))) {
			vn := alTail(item)
			if alHas(pm, vn) {
				return xaAirR2ssEmitDeps(rest, alDel(pm, vn), alCons(alGet(pm, vn), acc), true, alWrap((fuel - 1)))
			} else {
				return xaAirR2ssEmitDeps(rest, pm, acc, did, fuel)
			}
		} else if (pairp(item) && alEq(xaAirVOpTag(item), alSym("var"))) {
			vn := xaAirVOpArg1(item)
			if alHas(pm, vn) {
				pi := alGet(pm, vn)
				return xaAirR2ssEmitDeps(
					xaAppendFast(xaAirInstArgs(pi), alCons(alCons(alSym("emit"), vn), rest)),
					pm,
					acc,
					did,
					alWrap((fuel - 1)),
				)
			} else {
				return xaAirR2ssEmitDeps(rest, pm, acc, did, fuel)
			}
		} else {
			return xaAirR2ssEmitDeps(rest, pm, acc, did, fuel)
		}
	}
}

// local
func xaAirR2ssFlushOrd(ks any, pm any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		vn := alHead(ks)
		if alHas(pm, vn) {
			r := xaAirR2ssEmitDeps(
				[]any{[]any{alSym("var"), vn}},
				pm,
				acc,
				nil,
				alWrap((alWrap((4 * alLen(pm))) + 64)),
			)
			if (r == nil) {
				return nil
			} else {
				return xaAirR2ssFlushOrd(alTail(ks), nth(1, r), nth(0, r))
			}
		} else {
			return xaAirR2ssFlushOrd(alTail(ks), pm, acc)
		}
	}
}

// local
func xaAirR2ssBlks(blocks []any, b int64, nb int64, subM any, acc any, chg any) any {
	if (b >= nb) {
		return []any{xaAirListToVec(reverse(acc)), subM, chg}
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		ni := alLen(iv)
		if (xaAirR2ssCountSels(iv, 0, ni, 0) < 3) {
			return xaAirR2ssBlks(blocks, alWrap((b + 1)), nb, subM, alCons(blk, acc), chg)
		} else {
			cr := xaAirR2ssCseSel(iv, 0, ni, map[any]any{}, map[any]any{}, nil, nil)
			sr := xaAirR2ssSinkScan(nth(0, cr), 0, alLen(nth(0, cr)), map[any]any{}, nil, nil, nil)
			bchg := alOr(nth(2, cr), func() any { return alTail(sr) })
			nblk := func() any {
				if alTruthy(bchg) {
					return xaAirMkBlk(
						b,
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						alHead(sr),
						xaAirBlkTerm(blk),
						xaAirBlkAttrs(blk),
					)
				} else {
					return blk
				}
			}()
			sm1 := func() any { if (alLen(nth(1, cr)) == 0) { return subM }; return xaAirR2mMergeMap(mapKeys(nth(1, cr)), nth(1, cr), subM) }()
			return xaAirR2ssBlks(
				blocks,
				alWrap((b + 1)),
				nb,
				sm1,
				alCons(nblk, acc),
				alOr(chg, func() any { return bchg }),
			)
		}
	}
}

func xaAirOptR2SchedSelFn(fn any) any {
	if ((!alTruthy(xaAirOptLoopEnabledP(fn))) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "ffi-export"))) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		r := xaAirR2ssBlks(blocks, 0, nb, map[any]any{}, nil, nil)
		if (!(alTruthy(nth(2, r)))) {
			return fn
		} else {
			blks1 := nth(0, r)
			sm := nth(1, r)
			if ((alLen(sm) > 0) && (!(alTruthy(xaAirR2uFactsCleanP(fn, blocks, sm))))) {
				return fn
			} else {
				blks2 := func() any { if (alLen(sm) == 0) { return blks1 }; return xaAirOptApplySubstBlks(blks1, 0, nb, sm, nil) }()
				return xaAirOptRebuildFn(fn, blks2)
			}
		}
	}
}

// Entry-invariant branch unswitching for compact (`nb <= 24`) self-recursive functions.
// local
func xaAirR2usFindPred(blocks []any, b int64, nb int64, b0Defs any, cntM any, best any) any {
	if (b >= nb) {
		return best
	} else {
		iv := xaAirBlkInsts(alVecRef(blocks, b))
		r := xaAirR2usScanInsts(iv, 0, alLen(iv), b0Defs, cntM, best)
		return xaAirR2usFindPred(blocks, alWrap((b + 1)), nb, b0Defs, alHead(r), alTail(r))
	}
}

// local
func xaAirR2usScanInsts(insts []any, i int64, n int64, b0Defs any, cntM any, best any) any {
	if (i >= n) {
		return alCons(cntM, best)
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ok := alAnd(
			(alEqual(op, "l.ge") || alEqual(op, "l.eq")),
			func() any {
				return alAnd(
					(xaListLen(as) == 2),
					func() any {
						return alAnd(
							alEq(xaAirVOpTag(nth(0, as)), alSym("var")),
							func() any {
								return alAnd(
									alHas(b0Defs, xaAirVOpArg1(nth(0, as))),
									func() any {
										return alAnd(
											alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")),
											func() any {
												return xaAirS3FixnumP(xaAirVOpArg1(nth(1, as)))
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
		if (!alTruthy(ok)) {
			return xaAirR2usScanInsts(insts, alWrap((i + 1)), n, b0Defs, cntM, best)
		} else {
			k := alCat(op, alCat(":", alCat(xaAirVOpArg1(nth(0, as)), alCat(":", alStr(xaAirVOpArg1(nth(1, as)))))))
			nc := func() any {
				o := alGet(cntM, k)
				if (o == nil) {
					return 1
				} else {
					return alWrap((o + 1))
				}
			}()
			nbest := func() any { if ((nc >= 2) && ((best == nil) || (nc > nth(0, best)))) { return []any{nc, op, xaAirVOpArg1(nth(0, as)), xaAirVOpArg1(nth(1, as))} }; return best }()
			return xaAirR2usScanInsts(insts, alWrap((i + 1)), n, b0Defs, alPut(cntM, k, nc), nbest)
		}
	}
}

// local
func xaAirR2usHasSelfcall(blocks []any, b int64, nb int64, fname any) any {
	if (b >= nb) {
		return nil
	} else {
		iv := xaAirBlkInsts(alVecRef(blocks, b))
		n := alLen(iv)
		if alTruthy(xaAirR2usScInsts(iv, 0, n, fname)) {
			return true
		} else {
			return xaAirR2usHasSelfcall(blocks, alWrap((b + 1)), nb, fname)
		}
	}
}

// local
func xaAirR2usScInsts(insts []any, i int64, n int64, fname any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if ((alEqual(op, "call") || alEqual(op, "call.u")) &&
			pairp(as) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(as))), fname)) {
			return true
		} else {
			return xaAirR2usScInsts(insts, alWrap((i + 1)), n, fname)
		}
	}
}

// local
func xaAirR2usFoldInsts(insts []any, i int64, n int64, pop any, pvar any, pval int64, truth int64, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		hit := (alEqual(op, pop) &&
			pairp(ds) &&
			(alTail(ds) == nil) &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, as)), pvar) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, as)), pval))
		nins := func() any {
			if alTruthy(hit) {
				return xaAirMkInst(
					ds,
					"l.eq",
					func() any { if (truth == 1) { return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}} }; return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 1}} }(),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				)
			} else {
				return ins
			}
		}()
		return xaAirR2usFoldInsts(insts, alWrap((i + 1)), n, pop, pvar, pval, truth, alCons(nins, acc))
	}
}

// local
func xaAirR2usCloneRest(blocks []any, b int64, nb int64, vren any, bsetN any, sfx any, pop any, pvar any, pval int64, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(blocks, b)
		bn := alCat(alStr(xaAirBlkName(blk)), sfx)
		nps := xaAirR2uRenDsts(xaAirBlkParams(blk), vren, nil)
		is0 := xaAirR2usFoldInsts(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), pop, pvar, pval, 1, nil)
		nis := xaAirR2uRenInsts(is0, 0, alLen(is0), vren, bsetN, "", "", sfx, nil)
		tm := xaAirBlkTerm(blk)
		ntm := func() any {
			if (tm == nil) {
				return nil
			} else {
				return xaAirMkTerm(
					xaAirTermOp(tm),
					xaAirR2uRenOps(xaAirTermArgs(tm), vren, bsetN, "", "", sfx, nil),
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				)
			}
		}()
		return xaAirR2usCloneRest(
			blocks,
			alWrap((b + 1)),
			nb,
			vren,
			bsetN,
			sfx,
			pop,
			pvar,
			pval,
			alCons(xaAirMkBlk(-1, bn, nps, nis, ntm, xaAirBlkAttrs(blk)), acc),
		)
	}
}

// local
func xaAirR2usFoldFalse(blocks []any, b int64, nb int64, pop any, pvar any, pval int64, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(blocks, b)
		nis := xaAirR2usFoldInsts(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), pop, pvar, pval, 0, nil)
		return xaAirR2usFoldFalse(
			blocks,
			alWrap((b + 1)),
			nb,
			pop,
			pvar,
			pval,
			alCons(xaAirMkBlk(
				b,
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				nis,
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// local
func xaAirR2usDset(blocks []any, b int64, nb int64, dset any, bsetN any) any {
	if (b >= nb) {
		return alCons(dset, bsetN)
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		d1 := xaAirOptLoopDset(xaAirBlkParams(blk), xaAirOptLoopDsetInsts(iv, 0, alLen(iv), dset))
		return xaAirR2usDset(blocks, alWrap((b + 1)), nb, d1, alPut(bsetN, alStr(xaAirBlkName(blk)), true))
	}
}

// Check whether `pvar` is `i64` and (`pop == "l.eq"` or `pop == "l.ge"` with `(range _ hi)` where `pval == hi * 8`),
// proving `pvar == pval` identically on the true arm!
// local
func xaAirR2usExactConstP(pop any, pvar any, pval int64, b0 any, vt any) any {
	return alAnd(
		alEqual(alStr(xaAirVValType(pvar, vt)), "i64"),
		func() any {
			return func() any {
				if alEqual(pop, "l.eq") {
					return true
				} else if alEqual(pop, "l.ge") {
					iv := xaAirBlkInsts(b0)
					n := alLen(iv)
					return xaAirR2usHiMatchP(iv, 0, n, pvar, pval, vt)
				} else {
					return nil
				}
			}()
		},
	)
}

// local
func xaAirR2usHiMatchP(insts []any, i int64, n int64, pvar any, pval int64, vt any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		if (pairp(ds) &&
			(alTail(ds) == nil) &&
			alEqual(xaAirVDstName(alHead(ds)), pvar) &&
			alEqual(alStr(xaAirInstOp(ins)), "l.val.bits") &&
			pairp(as) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("var"))) {
			fs := xaAirVValFacts(xaAirVOpArg1(alHead(as)), vt)
			rg := func() any { if alTruthy(xaAirOptTagsHasP(fs, "fix")) { return xaAirOptBwRangeFact(fs) }; return nil }()
			return alAnd(
				(!(rg == nil)),
				func() any {
					return alAnd(xaAirS3FixnumP(alTail(rg)), func() any { return alEqual((alTail(rg) * 8), pval) })
				},
			)
		} else {
			return xaAirR2usHiMatchP(insts, alWrap((i + 1)), n, pvar, pval, vt)
		}
	}
}

// Also propagate `pvar == pval` through pure `b0` derived defs (`l.sar pvar 3`, `l.add pvar k`, `l.sub pvar k`) on the true arm!
// local
func xaAirR2usB0ConstMap(insts []any, i int64, n int64, sm any) any {
	if (i >= n) {
		return sm
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		one := (pairp(ds) &&
			(alTail(ds) == nil) &&
			(xaListLen(as) == 2) &&
			(xaAirInstFacts(ins) == nil) &&
			(xaAirInstAttrs(ins) == nil))
		dn := func() any { if alTruthy(one) { return xaAirVDstName(alHead(ds)) }; return "" }()
		a0 := func() any {
			if alTruthy(one) {
				o := nth(0, as)
				if alEq(xaAirVOpTag(o), alSym("imm-i")) {
					return xaAirVOpArg1(o)
				} else if (alEq(xaAirVOpTag(o), alSym("var")) && alHas(sm, xaAirVOpArg1(o))) {
					return xaAirVOpArg1(alGet(sm, xaAirVOpArg1(o)))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		a1 := func() any {
			if alTruthy(one) {
				o := nth(1, as)
				if alEq(xaAirVOpTag(o), alSym("imm-i")) {
					return xaAirVOpArg1(o)
				} else if (alEq(xaAirVOpTag(o), alSym("var")) && alHas(sm, xaAirVOpArg1(o))) {
					return xaAirVOpArg1(alGet(sm, xaAirVOpArg1(o)))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		kv := func() any {
			if ((a0 == nil) ||
				(a1 == nil) ||
				(!alTruthy(xaAirS3FixnumP(a0))) ||
				(!alTruthy(xaAirS3FixnumP(a1)))) {
				return nil
			} else if (alEqual(op, "l.sar") && (a1 >= 0) && (a1 <= 30)) {
				return xaAirDpSarExact(a0, a1)
			} else if (alEqual(op, "l.add") &&
				(a0 >= -1000000000) &&
				(a0 <= 1000000000) &&
				(a1 >= -1000000000) &&
				(a1 <= 1000000000)) {
				return (a0 + a1)
			} else if (alEqual(op, "l.sub") &&
				(a0 >= -1000000000) &&
				(a0 <= 1000000000) &&
				(a1 >= -1000000000) &&
				(a1 <= 1000000000)) {
				return (a0 - a1)
			} else {
				return nil
			}
		}()
		return xaAirR2usB0ConstMap(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (kv == nil) { return sm }; return alPut(sm, dn, []any{alSym("imm-i"), kv}) }(),
		)
	}
}

// local
func xaAirR2usSubBlks(blks any, sm any, acc any) any {
	if (blks == nil) {
		return reverse(acc)
	} else {
		blk := alHead(blks)
		iv := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		ni := xaAirR2rlSubInsts(iv, sm)
		nt := func() any {
			if (tm == nil) {
				return nil
			} else {
				return xaAirMkTerm(
					xaAirTermOp(tm),
					xaAirOptSubstOps(xaAirTermArgs(tm), sm, nil),
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				)
			}
		}()
		return xaAirR2usSubBlks(
			alTail(blks),
			sm,
			alCons(xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ni, nt, xaAirBlkAttrs(blk)), acc),
		)
	}
}

// Allow `nb <= 96` when the folded true arm eliminates self-calls and stays compact (`nb1 <= nb + 32`, e.g. `c == 7` frameless leaf!).
func xaAirOptR2UnswitchLeafFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	at := xaAirFnAttrs(fn)
	if ((!alTruthy(xaAirOptLoopEnabledP(fn))) ||
		alTruthy(xaAirVHasAttrP(at, "opt-size")) ||
		alTruthy(xaAirVHasAttrP(at, "wproof-body")) ||
		(nb < 4) ||
		(nb > 96) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb)) ||
		(!(alTruthy(xaAirR2usHasSelfcall(blocks, 1, nb, alStr(xaAirFnName(fn))))))) {
		return fn
	} else {
		b0 := alVecRef(blocks, 0)
		tm0 := xaAirBlkTerm(b0)
		top0 := func() any { if (tm0 == nil) { return "" }; return alStr(xaAirTermOp(tm0)) }()
		if ((!(alEqual(top0, "jump") || alEqual(top0, "br"))) ||
			(!(xaAirTermAttrs(tm0) == nil)) ||
			alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b0), "loop-header"))) {
			return fn
		} else {
			b0Defs := xaAirOptLoopDset(
				xaAirBlkParams(b0),
				xaAirOptLoopDsetInsts(xaAirBlkInsts(b0), 0, alLen(xaAirBlkInsts(b0)), map[any]any{}),
			)
			best := xaAirR2usFindPred(blocks, 1, nb, b0Defs, map[any]any{}, nil)
			if (best == nil) {
				return fn
			} else {
				pop := nth(1, best)
				pvar := nth(2, best)
				pval := nth(3, best)
				vt := xaAirFnValtbl(fn)
				bi := xaAirFnBlkidx(fn)
				cnm := xaAirOptLoopFreshBlk("_r2us_c", "", 0, vt, map[any]any{})
				b0fNm := xaAirOptLoopFreshBlk("us_f0_", "", 0, bi, map[any]any{})
				b0tNm := xaAirOptLoopFreshBlk("us_t0_", "", 0, bi, alPut(map[any]any{}, b0fNm, true))
				db := xaAirR2usDset(blocks, 1, nb, map[any]any{}, map[any]any{})
				bsetN := alTail(db)
				tsm := func() any {
					if alTruthy(xaAirR2usExactConstP(pop, pvar, pval, b0, vt)) {
						return xaAirR2usB0ConstMap(
							xaAirBlkInsts(b0),
							0,
							alLen(xaAirBlkInsts(b0)),
							alPut(map[any]any{}, pvar, []any{alSym("imm-i"), pval}),
						)
					} else {
						return map[any]any{}
					}
				}()
				if (!(alTruthy(xaAirR2uFactsCleanP(fn, blocks, xaAirR2mMergeMap(mapKeys(tsm), tsm, alHead(db)))))) {
					return fn
				} else {
					vt1 := alPut(vt, cnm, true)
					bi1 := alPut(alPut(bi, b0fNm, true), b0tNm, true)
					sfx := xaAirR2PickSfx("_ust", mapKeys(alHead(db)), mapKeys(bsetN), vt1, bi1, 0)
					vren := xaAirR2uBuildVren(mapKeys(alHead(db)), sfx, map[any]any{})
					b0Is := xaAirListToVec(
						xaAppendFast(
							reverse(xaAirOptGvnPrefix(xaAirBlkInsts(b0), 0, alLen(xaAirBlkInsts(b0)), nil)),
							[]any{
								xaAirMkInst(
									[]any{[]any{cnm, "b1"}},
									pop,
									[]any{[]any{alSym("var"), pvar}, []any{alSym("imm-i"), pval}},
									nil,
									nil,
									nil,
								),
							},
						),
					)
					fBlks := xaAirR2usFoldFalse(blocks, 1, nb, pop, pvar, pval, nil)
					tBlks0 := xaAirR2usCloneRest(blocks, 1, nb, vren, bsetN, sfx, pop, pvar, pval, nil)
					tBlks := func() any { if (alLen(tsm) > 0) { return xaAirR2usSubBlks(tBlks0, tsm, nil) }; return tBlks0 }()
					allBlks := func() any {
						if alEqual(top0, "jump") {
							tRef := alHead(xaAirTermArgs(tm0))
							tRefCl := []any{alSym("blk-ref"), alCat(alStr(xaAirVOpArg1(tRef)), sfx), nth(2, tRef)}
							nb0 := xaAirMkBlk(
								0,
								xaAirBlkName(b0),
								xaAirBlkParams(b0),
								b0Is,
								xaAirMkTerm("br", []any{[]any{alSym("var"), cnm}, tRefCl, tRef}, xaAirTermSrc(tm0), nil),
								xaAirBlkAttrs(b0),
							)
							return alCons(nb0, xaAppendFast(fBlks, tBlks))
						} else {
							nb0 := xaAirMkBlk(
								0,
								xaAirBlkName(b0),
								xaAirBlkParams(b0),
								b0Is,
								xaAirMkTerm(
									"br",
									[]any{
										[]any{alSym("var"), cnm},
										[]any{alSym("blk-ref"), b0tNm, nil},
										[]any{alSym("blk-ref"), b0fNm, nil},
									},
									xaAirTermSrc(tm0),
									nil,
								),
								xaAirBlkAttrs(b0),
							)
							b0f := xaAirMkBlk(-1, b0fNm, nil, xaAirListToVec(nil), tm0, nil)
							b0t := xaAirMkBlk(
								-1,
								b0tNm,
								nil,
								xaAirListToVec(nil),
								xaAirMkTerm(
									"br",
									xaAirR2uRenOps(xaAirTermArgs(tm0), vren, bsetN, "", "", sfx, nil),
									xaAirTermSrc(tm0),
									nil,
								),
								nil,
							)
							return alCons(nb0, alCons(b0f, alCons(b0t, xaAppendFast(fBlks, tBlks))))
						}
					}()
					f1 := xaAirOptLFnCore(xaAirOptRebuildFn(fn, xaAirListToVec(allBlks)))
					if ((alLen(xaAirFnBlocks(f1)) <= alWrap((nb + 32))) &&
						(xaAirR2usCountCalls(xaAirFnBlocks(f1), 0, alLen(xaAirFnBlocks(f1)), alStr(xaAirFnName(fn)), 0) <= xaAirR2usCountCalls(blocks, 0, nb, alStr(xaAirFnName(fn)), 0))) {
						return f1
					} else {
						return fn
					}
				}
			}
		}
	}
}

// Correlated-branch jump threading across 0/1-param `(l.eq x K)` join blocks (stops at handlers & `inst-tgts`).
// local
func xaAirR2jtFacts(b int64, blocks any, idom any, predCnt any, defM any, instTgts any, eqM any, neM any, fuel int64) any {
	if ((b <= 0) ||
		(fuel <= 0) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(alVecRef(blocks, b)), "handler")) ||
		alHas(instTgts, alStr(xaAirBlkName(alVecRef(blocks, b))))) {
		return alCons(eqM, neM)
	} else {
		p := alGet(idom, b)
		if ((p == nil) || (p == b)) {
			return alCons(eqM, neM)
		} else {
			pblk := alVecRef(blocks, p)
			bnm := alStr(xaAirBlkName(alVecRef(blocks, b)))
			tm := xaAirBlkTerm(pblk)
			tas := func() any { if (alEqual(alGet(predCnt, b), 1) && (!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
			ok := ((xaListLen(tas) >= 3) &&
				alEq(xaAirVOpTag(nth(0, tas)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, tas)), alSym("blk-ref")) &&
				alEq(xaAirVOpTag(nth(2, tas)), alSym("blk-ref")) &&
				(!(alEqual(alStr(xaAirVOpArg1(nth(1, tas))), alStr(xaAirVOpArg1(nth(2, tas)))))))
			isT := alAnd(ok, func() any { return alEqual(alStr(xaAirVOpArg1(nth(1, tas))), bnm) })
			isF := alAnd(ok, func() any { return alEqual(alStr(xaAirVOpArg1(nth(2, tas))), bnm) })
			ci := func() any { if (alTruthy(isT) || alTruthy(isF)) { return alGet(defM, xaAirVOpArg1(nth(0, tas))) }; return nil }()
			cop := func() any { if (ci == nil) { return "" }; return alStr(xaAirInstOp(ci)) }()
			cas := func() any { if (ci == nil) { return nil }; return xaAirInstArgs(ci) }()
			ceq := alAnd(
				(alEqual(cop, "l.eq") || alEqual(cop, "l.ne")),
				func() any {
					return alAnd(
						(xaListLen(cas) == 2),
						func() any {
							return alAnd(
								alEq(xaAirVOpTag(nth(0, cas)), alSym("var")),
								func() any {
									return alAnd(
										alEq(xaAirVOpTag(nth(1, cas)), alSym("imm-i")),
										func() any {
											return xaAirS3FixnumP(xaAirVOpArg1(nth(1, cas)))
										},
									)
								},
							)
						},
					)
				},
			)
			vn := func() any { if alTruthy(ceq) { return xaAirVOpArg1(nth(0, cas)) }; return nil }()
			kv := func() any { if alTruthy(ceq) { return xaAirVOpArg1(nth(1, cas)) }; return 0 }()
			holdsEq := alAnd(
				ceq,
				func() any {
					return alOr(
						alAnd(isT, func() any { return alEqual(cop, "l.eq") }),
						func() any {
							return alAnd(isF, func() any { return alEqual(cop, "l.ne") })
						},
					)
				},
			)
			holdsNe := alAnd(
				ceq,
				func() any {
					return alOr(
						alAnd(isF, func() any { return alEqual(cop, "l.eq") }),
						func() any {
							return alAnd(isT, func() any { return alEqual(cop, "l.ne") })
						},
					)
				},
			)
			em1 := func() any { if (alTruthy(holdsEq) && (!(alHas(eqM, vn)))) { return alPut(eqM, vn, kv) }; return eqM }()
			nm1 := func() any { if alTruthy(holdsNe) { return alPut(neM, alCat(vn, alCat(":", alStr(kv))), true) }; return neM }()
			return xaAirR2jtFacts(p, blocks, idom, predCnt, defM, instTgts, em1, nm1, alWrap((fuel - 1)))
		}
	}
}

// Match a 1-instruction `(l.eq x (i K))` + `br` join block `J` (0/1 param; no `inst-tgts`, no `term-attrs`, no facts/escape).
// local
func xaAirR2jtMatchJoin(fn any, jblk any, jid int64, blocks any, nb int64, instTgts any) any {
	iv := xaAirBlkInsts(jblk)
	tm := xaAirBlkTerm(jblk)
	jat := xaAirBlkAttrs(jblk)
	jps := xaAirBlkParams(jblk)
	if ((!(alLen(iv) == 1)) ||
		(tm == nil) ||
		(!(alEqual(alStr(xaAirTermOp(tm)), "br"))) ||
		(!(xaAirTermAttrs(tm) == nil)) ||
		alHas(instTgts, alStr(xaAirBlkName(jblk))) ||
		alTruthy(xaAirVHasAttrP(jat, "handler")) ||
		alTruthy(xaAirVHasAttrP(jat, "loop-header")) ||
		(pairp(jps) && pairp(alTail(jps)))) {
		return nil
	} else {
		ci := alVecRef(iv, 0)
		ds := xaAirInstDsts(ci)
		cas := xaAirInstArgs(ci)
		tas := xaAirTermArgs(tm)
		p0 := func() any { if pairp(jps) { return xaAirVParamName(alHead(jps)) }; return nil }()
		cd := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		escD := func() any {
			if (cd == nil) {
				return map[any]any{}
			} else if (p0 == nil) {
				return alPut(map[any]any{}, cd, true)
			} else {
				return alPut(alPut(map[any]any{}, p0, true), cd, true)
			}
		}()
		p0Ok := alAnd(
			(!(cd == nil)),
			func() any {
				return alAnd(
					(xaAirInstFacts(ci) == nil),
					func() any {
						return alAnd(
							xaAirR2jtAttrsOkP(xaAirInstAttrs(ci)),
							func() any {
								return alAnd(
									((p0 == nil) ||
										(!(alEqual(p0, func() any { if (pairp(cas) && alEq(xaAirVOpTag(nth(0, cas)), alSym("var"))) { return xaAirVOpArg1(nth(0, cas)) }; return "" }())))),
									func() any {
										return alAnd(
											xaAirR2uNoEsc(blocks, 0, nb, alPut(map[any]any{}, jid, true), escD),
											func() any {
												return xaAirR2uFactsCleanP(fn, blocks, escD)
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
		if (alTruthy(p0Ok) &&
			alEqual(alStr(xaAirInstOp(ci)), "l.eq") &&
			(xaListLen(cas) == 2) &&
			alEq(xaAirVOpTag(nth(0, cas)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, cas)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, cas)))) &&
			(xaListLen(tas) >= 3) &&
			alEq(xaAirVOpTag(nth(0, tas)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, tas)), cd) &&
			alEq(xaAirVOpTag(nth(1, tas)), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(nth(2, tas)), alSym("blk-ref")) &&
			alTruthy(xaAirR2uNoEscOps(nth(2, nth(1, tas)), alPut(map[any]any{}, cd, true))) &&
			alTruthy(xaAirR2uNoEscOps(nth(2, nth(2, tas)), alPut(map[any]any{}, cd, true)))) {
			return []any{xaAirVOpArg1(nth(0, cas)), xaAirVOpArg1(nth(1, cas)), nth(1, tas), nth(2, tas), p0}
		} else {
			return nil
		}
	}
}

// local
func xaAirR2jtTgtOkP(bref any, blkidx any, blocks any, instTgts any) any {
	nm := alStr(xaAirVOpArg1(bref))
	sid := alGet(blkidx, nm)
	return alAnd(
		(!(sid == nil)),
		func() any {
			return alAnd(
				(!(alHas(instTgts, nm))),
				func() any {
					return func() any {
						sat := xaAirBlkAttrs(alVecRef(blocks, sid))
						return ((!(alTruthy(xaAirVHasAttrP(sat, "handler")))) &&
							(!(alTruthy(xaAirVHasAttrP(sat, "loop-header")))))
					}()
				},
			)
		},
	)
}

// local
func xaAirR2jtScan(fn any, blocks []any, b int64, nb int64, blkidx any, idom any, predCnt any, defM any, instTgts any, acc any, chg any) any {
	if (b >= nb) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return blocks }(), chg)
	} else {
		blk := alVecRef(blocks, b)
		tm := xaAirBlkTerm(blk)
		if ((tm == nil) || (!(alEqual(alStr(xaAirTermOp(tm)), "jump"))) || (!(xaAirTermAttrs(tm) == nil))) {
			return xaAirR2jtScan(
				fn,
				blocks,
				alWrap((b + 1)),
				nb,
				blkidx,
				idom,
				predCnt,
				defM,
				instTgts,
				alCons(blk, acc),
				chg,
			)
		} else {
			bref := alHead(xaAirTermArgs(tm))
			jid := alGet(blkidx, alStr(xaAirVOpArg1(bref)))
			mj := func() any { if ((!(jid == nil)) && (!(jid == b))) { return xaAirR2jtMatchJoin(fn, alVecRef(blocks, jid), jid, blocks, nb, instTgts) }; return nil }()
			if (mj == nil) {
				return xaAirR2jtScan(
					fn,
					blocks,
					alWrap((b + 1)),
					nb,
					blkidx,
					idom,
					predCnt,
					defM,
					instTgts,
					alCons(blk, acc),
					chg,
				)
			} else {
				fs := xaAirR2jtFacts(b, blocks, idom, predCnt, defM, instTgts, map[any]any{}, map[any]any{}, 24)
				eqV := alGet(alHead(fs), nth(0, mj))
				isT := ((!(eqV == nil)) && alEqual(eqV, nth(1, mj)))
				isF := (((!(eqV == nil)) && (!(alEqual(eqV, nth(1, mj))))) ||
					alHas(alTail(fs), alCat(nth(0, mj), alCat(":", alStr(nth(1, mj))))))
				rawRef := func() any { if alTruthy(isT) { return nth(2, mj) }; return nth(3, mj) }()
				if ((!(alTruthy(isT) || alTruthy(isF))) ||
					(!(alTruthy(xaAirR2jtTgtOkP(rawRef, blkidx, blocks, instTgts))))) {
					return xaAirR2jtScan(
						fn,
						blocks,
						alWrap((b + 1)),
						nb,
						blkidx,
						idom,
						predCnt,
						defM,
						instTgts,
						alCons(blk, acc),
						chg,
					)
				} else {
					p0 := nth(4, mj)
					jargs := nth(2, bref)
					newRef := func() any { if ((!(p0 == nil)) && pairp(jargs)) { return alHead(xaAirOptSubstOps([]any{rawRef}, alPut(map[any]any{}, p0, alHead(jargs)), nil)) }; return rawRef }()
					nbk := xaAirMkBlk(
						b,
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						xaAirBlkInsts(blk),
						xaAirMkTerm("jump", []any{newRef}, xaAirTermSrc(tm), nil),
						xaAirBlkAttrs(blk),
					)
					return xaAirR2jtScan(
						fn,
						blocks,
						alWrap((b + 1)),
						nb,
						blkidx,
						idom,
						predCnt,
						defM,
						instTgts,
						alCons(nbk, acc),
						true,
					)
				}
			}
		}
	}
}

// local
func xaAirR2jtRounds(fn any, rem int64) any {
	if (rem <= 0) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		if (nb < 4) {
			return fn
		} else {
			bi := xaAirFnBlkidx(fn)
			idom := nth(2, xaAirOptBlksPri(blocks, bi))
			predCnt := xaAirOptLDpPredCounts(blocks, 0, nb, bi, map[any]any{})
			defM := nth(
				0,
				xaAirR1ScanBlks(blocks, 0, nb, map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}),
			)
			instTgts := xaAirDbpInstTgtsBlks(blocks, 0, nb, map[any]any{})
			r := xaAirR2jtScan(fn, blocks, 0, nb, bi, idom, predCnt, defM, instTgts, nil, nil)
			if (!alTruthy(alTail(r))) {
				return fn
			} else {
				return xaAirR2jtRounds(xaAirOptLCfgDce(xaAirOptRebuildFn(fn, alHead(r))), alWrap((rem - 1)))
			}
		}
	}
}

func xaAirOptR2JthreadFn(fn any) any {
	if (!alTruthy(xaAirOptLoopEnabledP(fn))) {
		return fn
	} else {
		return xaAirR2jtRounds(fn, 4)
	}
}

// local
func xaAirR2usCountCalls(blocks []any, b int64, nb int64, fname any, acc int64) int64 {
	if (b >= nb) {
		return acc
	} else {
		return xaAirR2usCountCalls(
			blocks,
			alWrap((b + 1)),
			nb,
			fname,
			xaAirR2usCcInsts(
				xaAirBlkInsts(alVecRef(blocks, b)),
				0,
				alLen(xaAirBlkInsts(alVecRef(blocks, b))),
				fname,
				acc,
			),
		)
	}
}

// local
func xaAirR2usCcInsts(insts []any, i int64, n int64, fname any, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		hit := ((alEqual(op, "call") || alEqual(op, "call.u")) &&
			pairp(as) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(as))), fname))
		return xaAirR2usCcInsts(
			insts,
			alWrap((i + 1)),
			n,
			fname,
			func() any { if alTruthy(hit) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// W2B-2: Preheader-guarded 4x unrolling of tight strided single-store `nogc` inner loops
// (`for (k = k0; k <= lim; k += step) buf[k] = val;`) -> 4 stores per branch + 0..3 cleanup tail.
// local
func xaAirR2s2Find(fn any, blocks []any, b int64, nb int64, blkidx any, predsM any, idom any, instTgts any) any {
	if (b >= nb) {
		return nil
	} else {
		hblk := alVecRef(blocks, b)
		hnm := alStr(xaAirBlkName(hblk))
		hat := xaAirBlkAttrs(hblk)
		ps := alGet(predsM, b)
		hps := xaAirBlkParams(hblk)
		if ((!(alTruthy(xaAirVHasAttrP(hat, "loop-header")))) ||
			alTruthy(xaAirVHasAttrP(hat, "handler")) ||
			alHas(instTgts, hnm) ||
			(!(xaListLen(ps) == 2))) {
			return xaAirR2s2Find(fn, blocks, alWrap((b + 1)), nb, blkidx, predsM, idom, instTgts)
		} else {
			p0 := nth(0, ps)
			p1 := nth(1, ps)
			pre := func() any {
				if (alTruthy(xaAirR1DomP(b, p0, idom, nb)) && (!(alTruthy(xaAirR1DomP(b, p1, idom, nb))))) {
					return p1
				} else if (alTruthy(xaAirR1DomP(b, p1, idom, nb)) && (!(alTruthy(xaAirR1DomP(b, p0, idom, nb))))) {
					return p0
				} else {
					return -1
				}
			}()
			lat := func() any { if (pre == p0) { return p1 }; return p0 }()
			pblk := func() any { if (pre >= 0) { return alVecRef(blocks, pre) }; return nil }()
			lblk := func() any { if (pre >= 0) { return alVecRef(blocks, lat) }; return nil }()
			ptm := func() any { if (pblk == nil) { return nil }; return xaAirBlkTerm(pblk) }()
			htm := xaAirBlkTerm(hblk)
			his := xaAirBlkInsts(hblk)
			ltm := func() any { if (lblk == nil) { return nil }; return xaAirBlkTerm(lblk) }()
			lis := func() any { if (lblk == nil) { return nil }; return xaAirBlkInsts(lblk) }()
			if ((pre < 0) ||
				(ptm == nil) ||
				(!(alEqual(alStr(xaAirTermOp(ptm)), "jump"))) ||
				(!(xaAirTermAttrs(ptm) == nil)) ||
				alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(pblk), "handler")) ||
				alHas(instTgts, alStr(xaAirBlkName(pblk))) ||
				(htm == nil) ||
				(!(alEqual(alStr(xaAirTermOp(htm)), "br"))) ||
				(!(xaAirTermAttrs(htm) == nil)) ||
				(!(alLen(his) == 1)) ||
				(ltm == nil) ||
				(!(alEqual(alStr(xaAirTermOp(ltm)), "jump"))) ||
				(!(xaAirTermAttrs(ltm) == nil)) ||
				(!(alLen(lis) == 2)) ||
				alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(lblk), "handler")) ||
				alHas(instTgts, alStr(xaAirBlkName(lblk))) ||
				(!(xaListLen(hps) == 2)) ||
				(!(alEqual(alStr(xaAirVParamType(nth(1, hps))), "i64"))) ||
				(!(xaAirBlkParams(lblk) == nil))) {
				return xaAirR2s2Find(fn, blocks, alWrap((b + 1)), nb, blkidx, predsM, idom, instTgts)
			} else {
				ci := alVecRef(his, 0)
				cas := xaAirInstArgs(ci)
				htas := xaAirTermArgs(htm)
				stIns := alVecRef(lis, 0)
				addIns := alVecRef(lis, 1)
				stAs := xaAirInstArgs(stIns)
				addAs := xaAirInstArgs(addIns)
				p0nm := xaAirVParamName(nth(0, hps))
				ivnm := xaAirVParamName(nth(1, hps))
				cds := xaAirInstDsts(ci)
				cdnm := func() any { if (pairp(cds) && (alTail(cds) == nil)) { return xaAirVDstName(alHead(cds)) }; return nil }()
				ltas := nth(2, alHead(xaAirTermArgs(ltm)))
				exAs := func() any { if ((xaListLen(htas) >= 3) && alEq(xaAirVOpTag(nth(1, htas)), alSym("blk-ref"))) { return nth(2, nth(1, htas)) }; return nil }()
				stTy := func() any { if (pairp(stAs) && alEq(xaAirVOpTag(nth(0, stAs)), alSym("imm-type"))) { return alStr(xaAirVOpArg1(nth(0, stAs))) }; return "" }()
				rawSt := (alEqual(stTy, "i8") ||
					alEqual(stTy, "i16") ||
					alEqual(stTy, "i32") ||
					alEqual(stTy, "i64") ||
					alEqual(stTy, "f32") ||
					alEqual(stTy, "f64"))
				ok := alAnd(
					(!(cdnm == nil)),
					func() any {
						return alAnd(
							rawSt,
							func() any {
								return alAnd(
									alEqual(alStr(xaAirInstOp(ci)), "l.gt"),
									func() any {
										return alAnd(
											(xaListLen(cas) == 2),
											func() any {
												return alAnd(
													(xaAirInstFacts(ci) == nil),
													func() any {
														return alAnd(
															xaAirR2jtAttrsOkP(xaAirInstAttrs(ci)),
															func() any {
																return alAnd(
																	(xaAirInstFacts(addIns) == nil),
																	func() any {
																		return alAnd(
																			xaAirR2jtAttrsOkP(xaAirInstAttrs(addIns)),
																			func() any {
																				return alAnd(
																					alEq(xaAirVOpTag(nth(0, cas)), alSym("var")),
																					func() any {
																						return alAnd(
																							alEqual(xaAirVOpArg1(nth(0, cas)), ivnm),
																							func() any {
																								return alAnd(
																									alEq(xaAirVOpTag(nth(1, cas)), alSym("imm-i")),
																									func() any {
																										return alAnd(
																											xaAirS3FixnumP(xaAirVOpArg1(nth(1, cas))),
																											func() any {
																												return alAnd(
																													(xaAirVOpArg1(nth(1, cas)) > 8),
																													func() any {
																														return alAnd(
																															(xaAirVOpArg1(nth(1, cas)) <= 1000000000),
																															func() any {
																																return alAnd(
																																	alEq(xaAirVOpTag(nth(0, htas)), alSym("var")),
																																	func() any {
																																		return alAnd(
																																			alEqual(xaAirVOpArg1(nth(0, htas)), cdnm),
																																			func() any {
																																				return alAnd(
																																					pairp(exAs),
																																					func() any {
																																						return alAnd(
																																							(alTail(exAs) == nil),
																																							func() any {
																																								return alAnd(
																																									alEq(xaAirVOpTag(alHead(exAs)), alSym("var")),
																																									func() any {
																																										return alAnd(
																																											alEqual(xaAirVOpArg1(alHead(exAs)), p0nm),
																																											func() any {
																																												return alAnd(
																																													alEq(xaAirVOpTag(nth(2, htas)), alSym("blk-ref")),
																																													func() any {
																																														return alAnd(
																																															alEqual(alGet(blkidx, xaAirVOpArg1(nth(2, htas))), lat),
																																															func() any {
																																																return alAnd(
																																																	xaAirR2uNoEsc(
																																																		blocks,
																																																		0,
																																																		nb,
																																																		alPut(alPut(map[any]any{}, b, true), lat, true),
																																																		alPut(alPut(alPut(map[any]any{}, p0nm, true), ivnm, true), cdnm, true),
																																																	),
																																																	func() any {
																																																		return alAnd(
																																																			alEqual(alStr(xaAirInstOp(stIns)), "l.storex"),
																																																			func() any {
																																																				return alAnd(
																																																					(xaListLen(stAs) == 6),
																																																					func() any {
																																																						return alAnd(
																																																							(xaAirInstAttrs(stIns) == nil),
																																																							func() any {
																																																								return alAnd(
																																																									(xaAirInstFacts(stIns) == nil),
																																																									func() any {
																																																										return alAnd(
																																																											alEq(xaAirVOpTag(nth(1, stAs)), alSym("var")),
																																																											func() any {
																																																												return alAnd(
																																																													alEqual(xaAirVOpArg1(nth(1, stAs)), p0nm),
																																																													func() any {
																																																														return alAnd(
																																																															alEq(xaAirVOpTag(nth(2, stAs)), alSym("var")),
																																																															func() any {
																																																																return alAnd(
																																																																	alEqual(xaAirVOpArg1(nth(2, stAs)), ivnm),
																																																																	func() any {
																																																																		return alAnd(
																																																																			alEqual(alStr(xaAirInstOp(addIns)), "l.add"),
																																																																			func() any {
																																																																				return alAnd(
																																																																					(xaListLen(addAs) == 2),
																																																																					func() any {
																																																																						return alAnd(
																																																																							alEq(xaAirVOpTag(nth(0, addAs)), alSym("var")),
																																																																							func() any {
																																																																								return alAnd(
																																																																									alEqual(xaAirVOpArg1(nth(0, addAs)), ivnm),
																																																																									func() any {
																																																																										return alAnd(
																																																																											alEq(xaAirVOpTag(nth(1, addAs)), alSym("var")),
																																																																											func() any {
																																																																												return alAnd(
																																																																													func() any {
																																																																														anm := xaAirVDstName(alHead(xaAirInstDsts(addIns)))
																																																																														locD := alPut(alPut(alPut(alPut(map[any]any{}, p0nm, true), ivnm, true), cdnm, true), anm, true)
																																																																														return alAnd(
																																																																															xaAirR2uNoEscOps([]any{nth(3, stAs), nth(4, stAs), nth(5, stAs), nth(1, addAs)}, locD),
																																																																															func() any {
																																																																																return xaAirR2uFactsCleanP(fn, blocks, locD)
																																																																															},
																																																																														)
																																																																													}(),
																																																																													func() any {
																																																																														return ((xaListLen(ltas) == 2) &&
																																																																															alEq(xaAirVOpTag(nth(0, ltas)), alSym("var")) &&
																																																																															alEqual(xaAirVOpArg1(nth(0, ltas)), p0nm) &&
																																																																															alEq(xaAirVOpTag(nth(1, ltas)), alSym("var")) &&
																																																																															alEqual(xaAirVOpArg1(nth(1, ltas)), xaAirVDstName(alHead(xaAirInstDsts(addIns)))))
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
										)
									},
								)
							},
						)
					},
				)
				if alTruthy(ok) {
					return []any{b, pre, lat, xaAirVOpArg1(nth(1, cas)), xaAirVOpArg1(nth(1, addAs))}
				} else {
					return xaAirR2s2Find(fn, blocks, alWrap((b + 1)), nb, blkidx, predsM, idom, instTgts)
				}
			}
		}
	}
}

func xaAirOptR2Unroll2StridedFn(fn any) any {
	if (!alTruthy(xaAirOptLoopEnabledP(fn))) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		if (nb < 3) {
			return fn
		} else {
			bi := xaAirFnBlkidx(fn)
			vt := xaAirFnValtbl(fn)
			idom := nth(2, xaAirOptBlksPri(blocks, bi))
			predsM := xaAirR2uPreds(blocks, 0, nb, bi, map[any]any{})
			hit := xaAirR2s2Find(
				fn,
				blocks,
				1,
				nb,
				bi,
				predsM,
				idom,
				xaAirDbpInstTgtsBlks(blocks, 0, nb, map[any]any{}),
			)
			if (hit == nil) {
				return fn
			} else {
				hbid := nth(0, hit)
				pre := nth(1, hit)
				lat := nth(2, hit)
				lim := nth(3, hit)
				sv := nth(4, hit)
				hblk := alVecRef(blocks, hbid)
				hnm := alStr(xaAirBlkName(hblk))
				pblk := alVecRef(blocks, pre)
				ptm := xaAirBlkTerm(pblk)
				stAs := xaAirInstArgs(alVecRef(xaAirBlkInsts(alVecRef(blocks, lat)), 0))
				p0 := nth(0, xaAirBlkParams(hblk))
				pArgs := nth(2, alHead(xaAirTermArgs(ptm)))
				h4pNm := xaAirOptLoopFreshBlk(alCat(hnm, "_s4p"), "", 0, bi, map[any]any{})
				h4Nm := xaAirOptLoopFreshBlk(alCat(hnm, "_s4h"), "", 0, bi, alPut(map[any]any{}, h4pNm, true))
				b4Nm := xaAirOptLoopFreshBlk(
					alCat(hnm, "_s4b"),
					"",
					0,
					bi,
					alPut(alPut(map[any]any{}, h4pNm, true), h4Nm, true),
				)
				sm1 := xaAirOptLoopFreshBlk("_s4_m1", "", hbid, vt, map[any]any{})
				sg := xaAirOptLoopFreshBlk("_s4_g", "", hbid, vt, alPut(map[any]any{}, sm1, true))
				s2 := xaAirOptLoopFreshBlk("_s4_s2", "", hbid, vt, alPut(alPut(map[any]any{}, sm1, true), sg, true))
				s3 := xaAirOptLoopFreshBlk(
					"_s4_s3",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(map[any]any{}, sm1, true), sg, true), s2, true),
				)
				s4 := xaAirOptLoopFreshBlk(
					"_s4_s4",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(alPut(map[any]any{}, sm1, true), sg, true), s2, true), s3, true),
				)
				lm3 := xaAirOptLoopFreshBlk(
					"_s4_lm",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(alPut(alPut(map[any]any{}, sm1, true), sg, true), s2, true), s3, true), s4, true),
				)
				tk0 := alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, sm1, true), sg, true), s2, true), s3, true), s4, true), lm3, true)
				p04 := xaAirOptLoopFreshBlk("_s4_v", "", hbid, vt, tk0)
				k0 := xaAirOptLoopFreshBlk("_s4_k0", "", hbid, vt, alPut(tk0, p04, true))
				c4 := xaAirOptLoopFreshBlk("_s4_c", "", hbid, vt, alPut(alPut(tk0, p04, true), k0, true))
				k1 := xaAirOptLoopFreshBlk(
					"_s4_k1",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(tk0, p04, true), k0, true), c4, true),
				)
				k2 := xaAirOptLoopFreshBlk(
					"_s4_k2",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(alPut(tk0, p04, true), k0, true), c4, true), k1, true),
				)
				k3 := xaAirOptLoopFreshBlk(
					"_s4_k3",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(alPut(alPut(tk0, p04, true), k0, true), c4, true), k1, true), k2, true),
				)
				k4 := xaAirOptLoopFreshBlk(
					"_s4_k4",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(alPut(alPut(alPut(tk0, p04, true), k0, true), c4, true), k1, true), k2, true), k3, true),
				)
				maxs := alShr(lim, 2)
				hEx := nth(1, xaAirTermArgs(xaAirBlkTerm(hblk)))
				ck0 := xaAirOptLoopFreshBlk(
					"_s4_ck",
					"",
					hbid,
					vt,
					alPut(alPut(alPut(alPut(alPut(alPut(alPut(tk0, p04, true), k0, true), c4, true), k1, true), k2, true), k3, true), k4, true),
				)
				chkNm := xaAirOptLoopFreshBlk(
					alCat(hnm, "_s4c"),
					"",
					0,
					bi,
					alPut(alPut(alPut(map[any]any{}, h4pNm, true), h4Nm, true), b4Nm, true),
				)
				pis := xaAirListToVec(
					xaAppendFast(
						reverse(xaAirOptGvnPrefix(xaAirBlkInsts(pblk), 0, alLen(xaAirBlkInsts(pblk)), nil)),
						[]any{
							xaAirMkInst(
								[]any{[]any{ck0, "b1"}},
								"l.gt",
								[]any{nth(1, pArgs), []any{alSym("imm-i"), lim}},
								nil,
								nil,
								nil,
							),
						},
					),
				)
				npblk := xaAirMkBlk(
					pre,
					xaAirBlkName(pblk),
					xaAirBlkParams(pblk),
					pis,
					xaAirMkTerm(
						"br",
						[]any{
							[]any{alSym("var"), ck0},
							[]any{alSym("blk-ref"), xaAirVOpArg1(hEx), []any{nth(0, pArgs)}},
							[]any{alSym("blk-ref"), chkNm, nil},
						},
						xaAirTermSrc(ptm),
						nil,
					),
					xaAirBlkAttrs(pblk),
				)
				chkBlk := xaAirMkBlk(
					-1,
					chkNm,
					nil,
					xaAirListToVec(
						[]any{
							xaAirMkInst(
								[]any{[]any{sm1, "i64"}},
								"l.sub",
								[]any{[]any{alSym("var"), sv}, []any{alSym("imm-i"), 1}},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{sg, "b1"}},
								"l.ult",
								[]any{[]any{alSym("var"), sm1}, []any{alSym("imm-i"), maxs}},
								nil,
								nil,
								nil,
							),
						},
					),
					xaAirMkTerm(
						"br",
						[]any{
							[]any{alSym("var"), sg},
							[]any{alSym("blk-ref"), h4pNm, nil},
							[]any{alSym("blk-ref"), hnm, pArgs},
						},
						nil,
						nil,
					),
					nil,
				)
				h4pBlk := xaAirMkBlk(
					-1,
					h4pNm,
					nil,
					xaAirListToVec(
						[]any{
							xaAirMkInst(
								[]any{[]any{s2, "i64"}},
								"l.shl",
								[]any{[]any{alSym("var"), sv}, []any{alSym("imm-i"), 1}},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{s3, "i64"}},
								"l.add",
								[]any{[]any{alSym("var"), s2}, []any{alSym("var"), sv}},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{s4, "i64"}},
								"l.shl",
								[]any{[]any{alSym("var"), sv}, []any{alSym("imm-i"), 2}},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{lm3, "i64"}},
								"l.sub",
								[]any{[]any{alSym("imm-i"), lim}, []any{alSym("var"), s3}},
								nil,
								nil,
								nil,
							),
						},
					),
					xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), h4Nm, pArgs}}, nil, nil),
					nil,
				)
				h4Blk := xaAirMkBlk(
					-1,
					h4Nm,
					[]any{alCons(p04, alTail(p0)), []any{k0, "i64", nil}},
					xaAirListToVec(
						[]any{
							xaAirMkInst(
								[]any{[]any{c4, "b1"}},
								"l.gt",
								[]any{[]any{alSym("var"), k0}, []any{alSym("var"), lm3}},
								nil,
								nil,
								nil,
							),
						},
					),
					xaAirMkTerm(
						"br",
						[]any{
							[]any{alSym("var"), c4},
							[]any{alSym("blk-ref"), hnm, []any{[]any{alSym("var"), p04}, []any{alSym("var"), k0}}},
							[]any{alSym("blk-ref"), b4Nm, nil},
						},
						nil,
						nil,
					),
					[]any{"loop-header"},
				)
				b4Blk := xaAirMkBlk(
					-1,
					b4Nm,
					nil,
					xaAirListToVec(
						[]any{
							xaAirMkInst(
								nil,
								"l.storex",
								[]any{
									nth(0, stAs),
									[]any{alSym("var"), p04},
									[]any{alSym("var"), k0},
									nth(3, stAs),
									nth(4, stAs),
									nth(5, stAs),
								},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{k1, "i64"}},
								"l.add",
								[]any{[]any{alSym("var"), k0}, []any{alSym("var"), sv}},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								nil,
								"l.storex",
								[]any{
									nth(0, stAs),
									[]any{alSym("var"), p04},
									[]any{alSym("var"), k1},
									nth(3, stAs),
									nth(4, stAs),
									nth(5, stAs),
								},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{k2, "i64"}},
								"l.add",
								[]any{[]any{alSym("var"), k0}, []any{alSym("var"), s2}},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								nil,
								"l.storex",
								[]any{
									nth(0, stAs),
									[]any{alSym("var"), p04},
									[]any{alSym("var"), k2},
									nth(3, stAs),
									nth(4, stAs),
									nth(5, stAs),
								},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{k3, "i64"}},
								"l.add",
								[]any{[]any{alSym("var"), k0}, []any{alSym("var"), s3}},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								nil,
								"l.storex",
								[]any{
									nth(0, stAs),
									[]any{alSym("var"), p04},
									[]any{alSym("var"), k3},
									nth(3, stAs),
									nth(4, stAs),
									nth(5, stAs),
								},
								nil,
								nil,
								nil,
							),
							xaAirMkInst(
								[]any{[]any{k4, "i64"}},
								"l.add",
								[]any{[]any{alSym("var"), k0}, []any{alSym("var"), s4}},
								nil,
								nil,
								nil,
							),
						},
					),
					xaAirMkTerm(
						"jump",
						[]any{[]any{alSym("blk-ref"), h4Nm, []any{[]any{alSym("var"), p04}, []any{alSym("var"), k4}}}},
						nil,
						nil,
					),
					nil,
				)
				blks1 := xaAirR2ApplyEdits(blocks, 0, nb, alPut(map[any]any{}, pre, npblk), nil)
				return xaAirOptRebuildFn(
					fn,
					xaAirOptLAppendBlks(blks1, 0, nb, []any{chkBlk, h4pBlk, h4Blk, b4Blk}, nil),
				)
			}
		}
	}
}

// W2B-1: Store-Seeded Bottom-Up 2-Lane `(vec f64 2)` SLP Vectorizer (zero false cross-field pairings).
// Step 1: Collect adjacent `f64` store seeds `(base, d) + (base, d+8)` and walk backwards through isomorphic
// `l.fadd`/`l.fsub`/`l.fmul` trees to exact `(base, o) + (base, o+8)` load pairs (`want-ld`: `p0|p1 -> t`).
// Step 2: Run the O(N) forward emitter ONLY on load pairs in `want-ld` (guaranteeing exact `(x,y)` & `(vx,vy)` pairing!).
// local
func xaAirR2vStoreSeeds(insts []any, i int64, n int64, acc any) any {
	if (alWrap((i + 1)) >= n) {
		return acc
	} else {
		i0 := alVecRef(insts, i)
		i1 := alVecRef(insts, alWrap((i + 1)))
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		ok := alAnd(
			alEqual(alStr(xaAirInstOp(i0)), "l.store"),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirInstOp(i1)), "l.store"),
					func() any {
						return alAnd(
							(xaListLen(a0) == 4),
							func() any {
								return alAnd(
									(xaListLen(a1) == 4),
									func() any {
										return alAnd(
											alEq(xaAirVOpTag(nth(0, a0)), alSym("imm-type")),
											func() any {
												return alAnd(
													alEqual(alStr(xaAirVOpArg1(nth(0, a0))), "f64"),
													func() any {
														return alAnd(
															alEq(xaAirVOpTag(nth(0, a1)), alSym("imm-type")),
															func() any {
																return alAnd(
																	alEqual(alStr(xaAirVOpArg1(nth(0, a1))), "f64"),
																	func() any {
																		return alAnd(
																			alEq(xaAirVOpTag(nth(1, a0)), alSym("var")),
																			func() any {
																				return alAnd(
																					alEq(xaAirVOpTag(nth(1, a1)), alSym("var")),
																					func() any {
																						return alAnd(
																							alEqual(xaAirVOpArg1(nth(1, a0)), xaAirVOpArg1(nth(1, a1))),
																							func() any {
																								return alAnd(
																									alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")),
																									func() any {
																										return alAnd(
																											alEq(xaAirVOpTag(nth(2, a1)), alSym("imm-i")),
																											func() any {
																												return alAnd(
																													xaAirS3FixnumP(xaAirVOpArg1(nth(2, a0))),
																													func() any {
																														return alAnd(
																															xaAirS3FixnumP(xaAirVOpArg1(nth(2, a1))),
																															func() any {
																																return ((alWrap((xaAirVOpArg1(nth(2, a0)) + 8)) == xaAirVOpArg1(nth(2, a1))) &&
																																	(xaAirInstAttrs(i0) == nil) &&
																																	(xaAirInstAttrs(i1) == nil) &&
																																	(xaAirInstFacts(i0) == nil) &&
																																	(xaAirInstFacts(i1) == nil) &&
																																	alEq(xaAirVOpTag(nth(3, a0)), alSym("var")) &&
																																	alEq(xaAirVOpTag(nth(3, a1)), alSym("var")))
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
		if alTruthy(ok) {
			return xaAirR2vStoreSeeds(
				insts,
				alWrap((i + 2)),
				n,
				alCons(alCons(xaAirVOpArg1(nth(3, a0)), xaAirVOpArg1(nth(3, a1))), acc),
			)
		} else {
			return xaAirR2vStoreSeeds(insts, alWrap((i + 1)), n, acc)
		}
	}
}

// local
func xaAirR2vWantWalk(wl any, defM any, posM any, seen any, wantLd any, wantBin any, fuel int64) any {
	if ((wl == nil) || (fuel <= 0)) {
		return alCons(wantLd, wantBin)
	} else {
		pr := alHead(wl)
		a := alHead(pr)
		b := alTail(pr)
		pk := alCat(a, alCat("|", b))
		if (alEqual(a, b) || alHas(seen, pk)) {
			return xaAirR2vWantWalk(alTail(wl), defM, posM, seen, wantLd, wantBin, fuel)
		} else {
			seen1 := alPut(seen, pk, true)
			ia := alGet(defM, a)
			ib := alGet(defM, b)
			if ((ia == nil) || (ib == nil)) {
				return xaAirR2vWantWalk(alTail(wl), defM, posM, seen1, wantLd, wantBin, alWrap((fuel - 1)))
			} else {
				oa := alStr(xaAirInstOp(ia))
				ob := alStr(xaAirInstOp(ib))
				aa := xaAirInstArgs(ia)
				ab := xaAirInstArgs(ib)
				pa := alGet(posM, a)
				pb := alGet(posM, b)
				if (alEqual(oa, "l.load") &&
					alEqual(ob, "l.load") &&
					(xaListLen(aa) == 3) &&
					(xaListLen(ab) == 3) &&
					(xaAirInstAttrs(ia) == nil) &&
					(xaAirInstAttrs(ib) == nil) &&
					(xaAirInstFacts(ia) == nil) &&
					(xaAirInstFacts(ib) == nil) &&
					alEq(xaAirVOpTag(nth(0, aa)), alSym("imm-type")) &&
					alEqual(alStr(xaAirVOpArg1(nth(0, aa))), "f64") &&
					alEq(xaAirVOpTag(nth(0, ab)), alSym("imm-type")) &&
					alEqual(alStr(xaAirVOpArg1(nth(0, ab))), "f64") &&
					alEq(xaAirVOpTag(nth(1, aa)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(1, ab)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, aa)), xaAirVOpArg1(nth(1, ab))) &&
					alEq(xaAirVOpTag(nth(2, aa)), alSym("imm-i")) &&
					alEq(xaAirVOpTag(nth(2, ab)), alSym("imm-i")) &&
					alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2, aa)))) &&
					alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2, ab)))) &&
					(alWrap((xaAirVOpArg1(nth(2, aa)) + 8)) == xaAirVOpArg1(nth(2, ab)))) {
					return xaAirR2vWantWalk(
						alTail(wl),
						defM,
						posM,
						seen1,
						alPut(wantLd, pk, alCons(a, b)),
						wantBin,
						alWrap((fuel - 1)),
					)
				} else if ((!(pa == nil)) &&
					(!(pb == nil)) &&
					(pa < pb) &&
					(xaAirInstAttrs(ia) == nil) &&
					(xaAirInstAttrs(ib) == nil) &&
					(xaAirInstFacts(ia) == nil) &&
					(xaAirInstFacts(ib) == nil) &&
					alEqual(oa, ob) &&
					(!(xaAirR2vFop(oa) == nil)) &&
					(xaListLen(aa) == 2) &&
					(xaListLen(ab) == 2) &&
					alEq(xaAirVOpTag(nth(0, aa)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(0, ab)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(1, aa)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(1, ab)), alSym("var"))) {
					wb1 := alPut(wantBin, a, []any{
						b,
						oa,
						xaAirVOpArg1(nth(0, aa)),
						xaAirVOpArg1(nth(1, aa)),
						xaAirVOpArg1(nth(0, ab)),
						xaAirVOpArg1(nth(1, ab)),
					})
					return xaAirR2vWantWalk(
						alCons(alCons(xaAirVOpArg1(nth(0, aa)), xaAirVOpArg1(nth(0, ab))), alCons(alCons(xaAirVOpArg1(nth(1, aa)), xaAirVOpArg1(nth(1, ab))), alTail(wl))),
						defM,
						posM,
						seen1,
						wantLd,
						wb1,
						alWrap((fuel - 1)),
					)
				} else {
					return xaAirR2vWantWalk(alTail(wl), defM, posM, seen1, wantLd, wantBin, alWrap((fuel - 1)))
				}
			}
		}
	}
}

// Resolve paired operand `(a, b)` into `'vec` or `'sca` (broadcast) when BOTH are already ready in `lane-m` / `def-before`.
// local
func xaAirR2vPairReady(a any, b any, laneM any, pairM any) any {
	if alEqual(a, b) {
		return alCons(alSym("sca"), a)
	} else if (!(alGet(pairM, alCat(a, alCat("|", b))) == nil)) {
		return alCons(alSym("vec"), alGet(pairM, alCat(a, alCat("|", b))))
	} else {
		la := alGet(laneM, a)
		lb := alGet(laneM, b)
		if ((!(la == nil)) &&
			(!(lb == nil)) &&
			alEqual(nth(0, la), nth(0, lb)) &&
			(nth(1, la) == 0) &&
			(nth(1, lb) == 1)) {
			return alCons(alSym("vec"), nth(0, la))
		} else {
			return nil
		}
	}
}

// local
func xaAirR2vV2ty() any {
	return []any{alSym("vec"), "f64", 2}
}

// local
func xaAirR2vFop(op any) any {
	if alEqual(op, "l.fadd") {
		return "v.add"
	} else if alEqual(op, "l.fsub") {
		return "v.sub"
	} else if alEqual(op, "l.fmul") {
		return "v.mul"
	} else {
		return nil
	}
}

// local
func xaAirR2vLkey(opnd any, laneM any, wantLane int64) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		vn := xaAirVOpArg1(opnd)
		le := alGet(laneM, vn)
		if ((!(le == nil)) && (nth(1, le) == wantLane)) {
			return alCons(alSym("vec"), nth(0, le))
		} else {
			return alCons(alSym("sca"), vn)
		}
	}
}

// local
func xaAirR2vEmitVecOp(opndK any, v2ty any, pfx any, vt any, taken any, acc any) any {
	if alEq(alHead(opndK), alSym("vec")) {
		return []any{[]any{alSym("var"), alTail(opndK)}, acc, taken}
	} else {
		bnm := xaAirOptLoopFreshBlk(pfx, "_bc", 0, vt, taken)
		bins := xaAirMkInst(
			[]any{[]any{bnm, v2ty}},
			"v.broadcast",
			[]any{[]any{alSym("imm-type"), v2ty}, []any{alSym("var"), alTail(opndK)}},
			nil,
			nil,
			nil,
		)
		return []any{[]any{alSym("var"), bnm}, alCons(bins, acc), alPut(taken, bnm, true)}
	}
}

// local
func xaAirR2vBlkLoop(insts []any, i int64, n int64, p0M any, p1M any, wantBin any, vt any, taken any, laneM any, pairM any, skipB any, binM any, pendSt any, fwdM any, subM any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(func() any { if (pendSt == nil) { return acc }; return alCons(nth(3, pendSt), acc) }())) }; return insts }(),
			taken,
			subM,
			chg,
		}
	} else {
		insRaw := alVecRef(insts, i)
		ins0 := func() any {
			if (alLen(fwdM) == 0) {
				return insRaw
			} else {
				return xaAirMkInst(
					xaAirInstDsts(insRaw),
					xaAirInstOp(insRaw),
					xaAirOptSubstOps(xaAirInstArgs(insRaw), fwdM, nil),
					xaAirInstFacts(insRaw),
					xaAirInstSrc(insRaw),
					xaAirInstAttrs(insRaw),
				)
			}
		}()
		op := alStr(xaAirInstOp(ins0))
		as := xaAirInstArgs(ins0)
		ds := xaAirInstDsts(ins0)
		one := (pairp(ds) && (alTail(ds) == nil))
		dnm := func() any { if alTruthy(one) { return xaAirVDstName(alHead(ds)) }; return nil }()
		v2ty := xaAirR2vV2ty()
		if ((!(pendSt == nil)) &&
			alEqual(op, "l.store") &&
			(xaListLen(as) == 4) &&
			(xaAirInstAttrs(ins0) == nil) &&
			(xaAirInstFacts(ins0) == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, as))), "f64") &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, as)), nth(0, pendSt)) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(2, as)), alWrap((nth(1, pendSt) + 8))) &&
			alEq(xaAirVOpTag(nth(3, as)), alSym("var")) &&
			alTruthy(func() any {
				blim := xaAirR2vF64LimScan(xaAirVValFacts(nth(0, pendSt), vt), -1, nil)
				return ((blim > 0) && (nth(1, pendSt) >= 11) && (alWrap((nth(1, pendSt) + 16)) <= blim))
			}()) &&
			(!(alGet(pairM, alCat(nth(2, pendSt), alCat("|", xaAirVOpArg1(nth(3, as))))) == nil))) {
			vv := alGet(pairM, alCat(nth(2, pendSt), alCat("|", xaAirVOpArg1(nth(3, as)))))
			vst := xaAirMkInst(
				nil,
				"v.store",
				[]any{
					[]any{alSym("imm-type"), v2ty},
					nth(1, as),
					[]any{alSym("imm-i"), nth(1, pendSt)},
					[]any{alSym("var"), vv},
				},
				nil,
				nil,
				nil,
			)
			return xaAirR2vBlkLoop(
				insts,
				alWrap((i + 1)),
				n,
				p0M,
				p1M,
				wantBin,
				vt,
				taken,
				laneM,
				pairM,
				skipB,
				binM,
				nil,
				fwdM,
				subM,
				alCons(vst, acc),
				true,
			)
		} else if (alEqual(op, "l.store") &&
			(xaListLen(as) == 4) &&
			(xaAirInstAttrs(ins0) == nil) &&
			(xaAirInstFacts(ins0) == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, as))), "f64") &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2, as)))) &&
			(xaAirVOpArg1(nth(2, as)) >= 0) &&
			alEq(xaAirVOpTag(nth(3, as)), alSym("var"))) {
			acc1 := func() any { if (pendSt == nil) { return acc }; return alCons(nth(3, pendSt), acc) }()
			return xaAirR2vBlkLoop(
				insts,
				alWrap((i + 1)),
				n,
				p0M,
				p1M,
				wantBin,
				vt,
				taken,
				laneM,
				pairM,
				skipB,
				binM,
				[]any{xaAirVOpArg1(nth(1, as)), xaAirVOpArg1(nth(2, as)), xaAirVOpArg1(nth(3, as)), ins0},
				fwdM,
				subM,
				acc1,
				chg,
			)
		} else if (!(pendSt == nil)) {
			return xaAirR2vBlkLoop(
				insts,
				i,
				n,
				p0M,
				p1M,
				wantBin,
				vt,
				taken,
				laneM,
				pairM,
				skipB,
				binM,
				nil,
				fwdM,
				subM,
				alCons(nth(3, pendSt), acc),
				chg,
			)
		} else if (alTruthy(one) && alEqual(op, "l.load") && alHas(p0M, dnm)) {
			p1 := alGet(p0M, dnm)
			vnm := xaAirOptLoopFreshBlk("_slp_ld", "", i, vt, taken)
			vld := xaAirMkInst(
				[]any{[]any{vnm, v2ty}},
				"v.load",
				[]any{[]any{alSym("imm-type"), v2ty}, nth(1, as), nth(2, as)},
				nil,
				nil,
				nil,
			)
			e0 := xaAirOptLoopFreshBlk("_slp_e0_", "", i, vt, alPut(taken, vnm, true))
			e1 := xaAirOptLoopFreshBlk("_slp_e1_", "", i, vt, alPut(alPut(taken, vnm, true), e0, true))
			ex0 := xaAirMkInst(
				[]any{[]any{e0, "f64"}},
				"v.extract",
				[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), vnm}, []any{alSym("imm-i"), 0}},
				nil,
				nil,
				nil,
			)
			ex1 := xaAirMkInst(
				[]any{[]any{e1, "f64"}},
				"v.extract",
				[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), vnm}, []any{alSym("imm-i"), 1}},
				nil,
				nil,
				nil,
			)
			lm1 := alPut(alPut(alPut(alPut(laneM, dnm, []any{vnm, 0}), p1, []any{vnm, 1}), e0, []any{vnm, 0}), e1, []any{vnm, 1})
			pm1 := alPut(alPut(pairM, alCat(dnm, alCat("|", p1)), vnm), alCat(e0, alCat("|", e1)), vnm)
			tk1 := alPut(alPut(alPut(taken, vnm, true), e0, true), e1, true)
			fm1 := alPut(alPut(fwdM, dnm, []any{alSym("var"), e0}), p1, []any{alSym("var"), e1})
			sm1 := alPut(alPut(subM, dnm, []any{alSym("var"), e0}), p1, []any{alSym("var"), e1})
			return xaAirR2vBlkLoop(
				insts,
				alWrap((i + 1)),
				n,
				p0M,
				p1M,
				wantBin,
				vt,
				tk1,
				lm1,
				pm1,
				skipB,
				binM,
				nil,
				fm1,
				sm1,
				alCons(ex1, alCons(ex0, alCons(vld, acc))),
				true,
			)
		} else if (alTruthy(one) && ((alEqual(op, "l.load") && alHas(p1M, dnm)) || alHas(skipB, dnm))) {
			return xaAirR2vBlkLoop(
				insts,
				alWrap((i + 1)),
				n,
				p0M,
				p1M,
				wantBin,
				vt,
				taken,
				laneM,
				pairM,
				skipB,
				binM,
				nil,
				fwdM,
				subM,
				acc,
				true,
			)
		} else if (alTruthy(one) &&
			alHas(wantBin, dnm) &&
			alTruthy(func() any {
				wb := alGet(wantBin, dnm)
				ra := xaAirR2vPairReady(nth(2, wb), nth(4, wb), laneM, pairM)
				rb := xaAirR2vPairReady(nth(3, wb), nth(5, wb), laneM, pairM)
				return ((!(ra == nil)) &&
					(!(rb == nil)) &&
					(alEq(alHead(ra), alSym("vec")) || alEq(alHead(rb), alSym("vec"))))
			}())) {
			wb := alGet(wantBin, dnm)
			bnm := nth(0, wb)
			bop := nth(1, wb)
			ra := xaAirR2vPairReady(nth(2, wb), nth(4, wb), laneM, pairM)
			rb := xaAirR2vPairReady(nth(3, wb), nth(5, wb), laneM, pairM)
			ea := xaAirR2vEmitVecOp(ra, v2ty, alCat("_slp_a", alStr(i)), vt, taken, acc)
			eb := xaAirR2vEmitVecOp(rb, v2ty, alCat("_slp_b", alStr(i)), vt, nth(2, ea), nth(1, ea))
			vnm := xaAirOptLoopFreshBlk("_slp_v", "", i, vt, nth(2, eb))
			vins := xaAirMkInst(
				[]any{[]any{vnm, v2ty}},
				xaAirR2vFop(bop),
				[]any{nth(0, ea), nth(0, eb)},
				nil,
				nil,
				nil,
			)
			e0 := xaAirOptLoopFreshBlk("_slp_x0_", "", i, vt, alPut(nth(2, eb), vnm, true))
			e1 := xaAirOptLoopFreshBlk("_slp_x1_", "", i, vt, alPut(alPut(nth(2, eb), vnm, true), e0, true))
			ex0 := xaAirMkInst(
				[]any{[]any{e0, "f64"}},
				"v.extract",
				[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), vnm}, []any{alSym("imm-i"), 0}},
				nil,
				nil,
				nil,
			)
			ex1 := xaAirMkInst(
				[]any{[]any{e1, "f64"}},
				"v.extract",
				[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), vnm}, []any{alSym("imm-i"), 1}},
				nil,
				nil,
				nil,
			)
			tk1 := alPut(alPut(alPut(nth(2, eb), vnm, true), e0, true), e1, true)
			lm1 := alPut(alPut(alPut(alPut(laneM, dnm, []any{vnm, 0}), bnm, []any{vnm, 1}), e0, []any{vnm, 0}), e1, []any{vnm, 1})
			pm1 := alPut(alPut(pairM, alCat(dnm, alCat("|", bnm)), vnm), alCat(e0, alCat("|", e1)), vnm)
			fm1 := alPut(alPut(fwdM, dnm, []any{alSym("var"), e0}), bnm, []any{alSym("var"), e1})
			sm1 := alPut(alPut(subM, dnm, []any{alSym("var"), e0}), bnm, []any{alSym("var"), e1})
			return xaAirR2vBlkLoop(
				insts,
				alWrap((i + 1)),
				n,
				p0M,
				p1M,
				wantBin,
				vt,
				tk1,
				lm1,
				pm1,
				alPut(skipB, bnm, true),
				binM,
				nil,
				fm1,
				sm1,
				alCons(ex1, alCons(ex0, alCons(vins, nth(1, eb)))),
				true,
			)
		} else if (alTruthy(one) &&
			(!(xaAirR2vFop(op) == nil)) &&
			(xaListLen(as) == 2) &&
			(xaAirInstAttrs(ins0) == nil) &&
			(xaAirInstFacts(ins0) == nil)) {
			a0 := nth(0, as)
			a1 := nth(1, as)
			k0a := xaAirR2vLkey(a0, laneM, 0)
			k0b := xaAirR2vLkey(a1, laneM, 0)
			k1a := xaAirR2vLkey(a0, laneM, 1)
			k1b := xaAirR2vLkey(a1, laneM, 1)
			hasV0 := ((!(k0a == nil)) &&
				(!(k0b == nil)) &&
				(alEq(alHead(k0a), alSym("vec")) || alEq(alHead(k0b), alSym("vec"))))
			hasV1 := ((!(k1a == nil)) &&
				(!(k1b == nil)) &&
				(alEq(alHead(k1a), alSym("vec")) || alEq(alHead(k1b), alSym("vec"))))
			bkey1 := func() any { if alTruthy(hasV1) { return alCat(op, alCat(":", alCat(alStr(alHead(k1a)), alCat(":", alCat(alTail(k1a), alCat("|", alCat(alStr(alHead(k1b)), alCat(":", alTail(k1b))))))))) }; return nil }()
			hit0 := func() any { if (bkey1 == nil) { return nil }; return alGet(binM, bkey1) }()
			if (!(hit0 == nil)) {
				ea := xaAirR2vEmitVecOp(k1a, v2ty, alCat("_slp_a", alStr(i)), vt, taken, acc)
				eb := xaAirR2vEmitVecOp(k1b, v2ty, alCat("_slp_b", alStr(i)), vt, nth(2, ea), nth(1, ea))
				vnm := xaAirOptLoopFreshBlk("_slp_v", "", i, vt, nth(2, eb))
				vins := xaAirMkInst(
					[]any{[]any{vnm, v2ty}},
					xaAirR2vFop(op),
					[]any{nth(0, ea), nth(0, eb)},
					nil,
					nil,
					nil,
				)
				e0 := xaAirOptLoopFreshBlk("_slp_x0_", "", i, vt, alPut(nth(2, eb), vnm, true))
				e1 := xaAirOptLoopFreshBlk("_slp_x1_", "", i, vt, alPut(alPut(nth(2, eb), vnm, true), e0, true))
				ex0 := xaAirMkInst(
					[]any{[]any{e0, "f64"}},
					"v.extract",
					[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), vnm}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				)
				ex1 := xaAirMkInst(
					[]any{[]any{e1, "f64"}},
					"v.extract",
					[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), vnm}, []any{alSym("imm-i"), 1}},
					nil,
					nil,
					nil,
				)
				tk1 := alPut(alPut(alPut(nth(2, eb), vnm, true), e0, true), e1, true)
				lm1 := alPut(alPut(alPut(alPut(laneM, hit0, []any{vnm, 0}), dnm, []any{vnm, 1}), e0, []any{vnm, 0}), e1, []any{vnm, 1})
				pm1 := alPut(alPut(pairM, alCat(hit0, alCat("|", dnm)), vnm), alCat(e0, alCat("|", e1)), vnm)
				fm1 := alPut(alPut(fwdM, hit0, []any{alSym("var"), e0}), dnm, []any{alSym("var"), e1})
				sm1 := alPut(subM, dnm, []any{alSym("var"), e1})
				return xaAirR2vBlkLoop(
					insts,
					alWrap((i + 1)),
					n,
					p0M,
					p1M,
					wantBin,
					vt,
					tk1,
					lm1,
					pm1,
					skipB,
					alDel(binM, bkey1),
					nil,
					fm1,
					sm1,
					alCons(ex1, alCons(ex0, alCons(vins, nth(1, eb)))),
					true,
				)
			} else if alTruthy(hasV0) {
				bkey0 := alCat(op, alCat(":", alCat(alStr(alHead(k0a)), alCat(":", alCat(alTail(k0a), alCat("|", alCat(alStr(alHead(k0b)), alCat(":", alTail(k0b)))))))))
				return xaAirR2vBlkLoop(
					insts,
					alWrap((i + 1)),
					n,
					p0M,
					p1M,
					wantBin,
					vt,
					taken,
					laneM,
					pairM,
					skipB,
					alPut(binM, bkey0, dnm),
					nil,
					fwdM,
					subM,
					alCons(ins0, acc),
					chg,
				)
			} else {
				return xaAirR2vBlkLoop(
					insts,
					alWrap((i + 1)),
					n,
					p0M,
					p1M,
					wantBin,
					vt,
					taken,
					laneM,
					pairM,
					skipB,
					binM,
					nil,
					fwdM,
					subM,
					alCons(ins0, acc),
					chg,
				)
			}
		} else {
			return xaAirR2vBlkLoop(
				insts,
				alWrap((i + 1)),
				n,
				p0M,
				p1M,
				wantBin,
				vt,
				taken,
				laneM,
				pairM,
				skipB,
				binM,
				nil,
				fwdM,
				subM,
				alCons(ins0, acc),
				chg,
			)
		}
	}
}

// local
func xaAirR2vBlks(blocks []any, b int64, nb int64, vt any, taken any, subM any, acc any, chg any) any {
	if (b >= nb) {
		return []any{xaAirListToVec(reverse(acc)), subM, chg}
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		ni := alLen(iv)
		seeds := func() any { if (ni >= 8) { return xaAirR2vStoreSeeds(iv, 0, ni, nil) }; return nil }()
		dp := func() any { if (seeds == nil) { return nil }; return xaAirR2vDefPos(iv, 0, ni, map[any]any{}, map[any]any{}) }()
		wr := func() any {
			if (dp == nil) {
				return nil
			} else {
				return xaAirR2vWantWalk(
					seeds,
					alHead(dp),
					alTail(dp),
					map[any]any{},
					map[any]any{},
					map[any]any{},
					256,
				)
			}
		}()
		wantLd := func() any { if (wr == nil) { return nil }; return alHead(wr) }()
		wantBin := func() any { if (wr == nil) { return nil }; return alTail(wr) }()
		ldms := func() any { if ((!(wantLd == nil)) && (alLen(wantLd) > 0)) { return xaAirR2vBuildLdMaps(mapKeys(wantLd), wantLd, alTail(dp), iv, vt, map[any]any{}, map[any]any{}) }; return nil }()
		r := func() any {
			if ((!(ldms == nil)) && (alLen(alHead(ldms)) > 0)) {
				return xaAirR2vBlkLoop(
					iv,
					0,
					ni,
					alHead(ldms),
					alTail(ldms),
					wantBin,
					vt,
					taken,
					map[any]any{},
					map[any]any{},
					map[any]any{},
					map[any]any{},
					nil,
					map[any]any{},
					map[any]any{},
					nil,
					nil,
				)
			} else {
				return []any{iv, taken, map[any]any{}, nil}
			}
		}()
		nblk := func() any {
			if alTruthy(nth(3, r)) {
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
		sm1 := func() any { if (alLen(nth(2, r)) == 0) { return subM }; return xaAirR2mMergeMap(mapKeys(nth(2, r)), nth(2, r), subM) }()
		return xaAirR2vBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			vt,
			nth(1, r),
			sm1,
			alCons(nblk, acc),
			alOr(chg, func() any { return nth(3, r) }),
		)
	}
}

func xaAirOptR2Slp2Fn(fn any) any {
	if ((!alTruthy(xaAirOptLoopEnabledP(fn))) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "opt-size"))) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		r := xaAirR2vBlks(blocks, 0, nb, xaAirFnValtbl(fn), map[any]any{}, map[any]any{}, nil, nil)
		if (!(alTruthy(nth(2, r)))) {
			return fn
		} else {
			blks1 := nth(0, r)
			sm := nth(1, r)
			if ((alLen(sm) > 0) && (!(alTruthy(xaAirR2uFactsCleanP(fn, blocks, sm))))) {
				return fn
			} else {
				blks2 := func() any { if (alLen(sm) == 0) { return blks1 }; return xaAirOptApplySubstBlks(blks1, 0, nb, sm, nil) }()
				return xaAirOptLCfgDce(xaAirOptRebuildFn(fn, blks2))
			}
		}
	}
}

// Record derived-bound (`ubv:`/`ub8v:`) and dominating `ult` (`ul:`/`um:`) facts along one branch edge in dom-prop `ptr-m`.
func xaAirOptDpRelEdge(cinfo any, pol any, ptrM any, srng any) any {
	if (!pairp(cinfo)) {
		return ptrM
	} else {
		op0 := alHead(cinfo)
		op := func() any { if alTruthy(pol) { return op0 }; return xaAirOptLDpNegCmp(op0) }()
		a := nth(1, cinfo)
		b := nth(2, cinfo)
		if (alEqual(op, "l.ult") &&
			alEq(xaAirVOpTag(a), alSym("var")) &&
			alEq(xaAirVOpTag(b), alSym("var"))) {
			ia := xaAirVOpArg1(a)
			lb := xaAirVOpArg1(b)
			p1 := alPut(ptrM, alCat("ul:", alCat(ia, alCat(":", lb))), true)
			ak := alGet(ptrM, alCat("ak:", ia))
			br := func() any { if (ak == nil) { return nil }; return alGet(srng, alHead(ak)) }()
			if ((!(ak == nil)) &&
				pairp(br) &&
				(!(alHead(br) == nil)) &&
				(alHead(br) >= 0) &&
				(!(alTail(br) == nil)) &&
				(alTail(br) <= 4611686018427387903)) {
				mk := alCat("um:", alCat(alHead(ak), alCat(":", lb)))
				old := alGet(p1, mk)
				p2 := alPut(p1, alCat("ul:", alCat(alHead(ak), alCat(":", lb))), true)
				if (numberp(old) && (old >= alTail(ak))) {
					return p2
				} else {
					return alPut(p2, mk, alTail(ak))
				}
			} else {
				return p1
			}
		} else if (alEqual(op, "l.le") || alEqual(op, "l.lt") || alEqual(op, "l.ge") || alEqual(op, "l.gt")) {
			sw := (alEqual(op, "l.ge") || alEqual(op, "l.gt"))
			loOp := func() any { if alTruthy(sw) { return b }; return a }()
			hiOp := func() any { if alTruthy(sw) { return a }; return b }()
			stP := (alEqual(op, "l.lt") || alEqual(op, "l.gt"))
			if (!(alEq(xaAirVOpTag(loOp), alSym("var")) && alEq(xaAirVOpTag(hiOp), alSym("var")))) {
				return ptrM
			} else {
				an := xaAirVOpArg1(loOp)
				bn := xaAirVOpArg1(hiOp)
				ra := alGet(srng, an)
				if (!(pairp(ra) && (!(alHead(ra) == nil)) && (alHead(ra) >= 0))) {
					return ptrM
				} else {
					b8 := alGet(ptrM, alCat("lb8:", bn))
					bu := alGet(ptrM, alCat("lb:", bn))
					if (pairp(b8) &&
						(alWrap((alTail(b8) + func() any { if alTruthy(stP) { return 1 }; return 0 }())) >= 1)) {
						return alPut(ptrM, alCat("ub8v:", an), alCons(alHead(b8), alWrap((alTail(b8) + func() any { if alTruthy(stP) { return 1 }; return 0 }()))))
					} else if (pairp(bu) &&
						(alWrap((alTail(bu) + func() any { if alTruthy(stP) { return 1 }; return 0 }())) >= 1)) {
						return alPut(ptrM, alCat("ubv:", an), alCons(alHead(bu), alWrap((alTail(bu) + func() any { if alTruthy(stP) { return 1 }; return 0 }()))))
					} else {
						return ptrM
					}
				}
			}
		} else {
			return ptrM
		}
	}
}

// True when `iv[i..end-1]` consists exclusively of strictly pure, non-trapping scalar instructions.
// local
func xaAirR2tcPurePrefixP(iv []any, i int64, end int64) any {
	if (i >= end) {
		return true
	} else {
		op := alStr(xaAirInstOp(alVecRef(iv, i)))
		if (alEqual(op, "l.val.bits") ||
			alEqual(op, "l.eq") ||
			alEqual(op, "l.ne") ||
			alEqual(op, "l.lt") ||
			alEqual(op, "l.le") ||
			alEqual(op, "l.gt") ||
			alEqual(op, "l.ge") ||
			alEqual(op, "l.add") ||
			alEqual(op, "l.sub") ||
			alEqual(op, "l.bitcast") ||
			alEqual(op, "h.const")) {
			return xaAirR2tcPurePrefixP(iv, alWrap((i + 1)), end)
		} else {
			return nil
		}
	}
}

// True when every operand in `ops` is an immediate or a direct `(var p)` belonging to entry parameter set `pset`.
// local
func xaAirR2tcArgsInParamsP(ops any, pset any) any {
	if (ops == nil) {
		return true
	} else {
		tg := xaAirVOpTag(alHead(ops))
		if (alEq(tg, alSym("imm-i")) ||
			alEq(tg, alSym("imm-f")) ||
			alEq(tg, alSym("imm-nil")) ||
			alEq(tg, alSym("imm-t")) ||
			alEq(tg, alSym("imm-sym")) ||
			(alEq(tg, alSym("var")) && alHas(pset, xaAirVOpArg1(alHead(ops))))) {
			return xaAirR2tcArgsInParamsP(alTail(ops), pset)
		} else {
			return nil
		}
	}
}

// Match a self-recursive function whose entry block has a strictly pure prefix ending in `br (l.eq (l.val.bits p_k) K) base rec`
// where `base` is empty and ends in `tailcall`/`tailcall.u` using ONLY entry parameters or immediates.
// local
func xaAirR2tcMatch(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	bi := xaAirFnBlkidx(fn)
	if ((nb < 3) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "opt-size")) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "wproof-body"))) {
		return nil
	} else {
		b0 := alVecRef(blocks, 0)
		iv0 := xaAirBlkInsts(b0)
		n0 := alLen(iv0)
		tm0 := xaAirBlkTerm(b0)
		if ((tm0 == nil) ||
			(!(alEqual(alStr(xaAirTermOp(tm0)), "br"))) ||
			(!(xaAirTermAttrs(tm0) == nil)) ||
			(n0 < 2) ||
			(n0 > 4) ||
			(!(alTruthy(xaAirR2tcPurePrefixP(iv0, 0, alWrap((n0 - 1))))))) {
			return nil
		} else {
			ci := alVecRef(iv0, alWrap((n0 - 1)))
			cop := alStr(xaAirInstOp(ci))
			cas := xaAirInstArgs(ci)
			tas := xaAirTermArgs(tm0)
			ok := alAnd(
				alEqual(cop, "l.eq"),
				func() any {
					return alAnd(
						(xaListLen(cas) == 2),
						func() any {
							return alAnd(
								alEq(xaAirVOpTag(nth(0, cas)), alSym("var")),
								func() any {
									return alAnd(
										alEq(xaAirVOpTag(nth(1, cas)), alSym("imm-i")),
										func() any {
											return alAnd(
												xaAirS3FixnumP(xaAirVOpArg1(nth(1, cas))),
												func() any {
													return ((xaListLen(tas) >= 3) &&
														alEq(xaAirVOpTag(nth(0, tas)), alSym("var")) &&
														alEqual(xaAirVOpArg1(nth(0, tas)), xaAirVDstName(alHead(xaAirInstDsts(ci)))) &&
														alEq(xaAirVOpTag(nth(1, tas)), alSym("blk-ref")) &&
														(nth(2, nth(1, tas)) == nil))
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
			bid := func() any { if alTruthy(ok) { return alGet(bi, alStr(xaAirVOpArg1(nth(1, tas)))) }; return nil }()
			bb := func() any { if (bid == nil) { return nil }; return alVecRef(blocks, bid) }()
			tmb := func() any { if (bb == nil) { return nil }; return xaAirBlkTerm(bb) }()
			tcop := func() any { if (tmb == nil) { return "" }; return alStr(xaAirTermOp(tmb)) }()
			pset := xaAirOptLoopDset(xaAirBlkParams(b0), map[any]any{})
			tcOk := alAnd(
				(!(bb == nil)),
				func() any {
					return alAnd(
						(alLen(xaAirBlkInsts(bb)) == 0),
						func() any {
							return alAnd(
								(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bb), "handler")))),
								func() any {
									return alAnd(
										(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bb), "loop-header")))),
										func() any {
											return alAnd(
												(alEqual(tcop, "tailcall") || alEqual(tcop, "tailcall.u")),
												func() any {
													return alAnd(
														pairp(xaAirTermArgs(tmb)),
														func() any {
															return alAnd(
																alEq(xaAirVOpTag(alHead(xaAirTermArgs(tmb))), alSym("imm-sym")),
																func() any {
																	return alAnd(
																		(!(alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(tmb)))), alStr(xaAirFnName(fn))))),
																		func() any {
																			return xaAirR2tcArgsInParamsP(alTail(xaAirTermArgs(tmb)), pset)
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
			pidx := func() any { if alTruthy(tcOk) { return xaAirR2rlParamOf(xaAirVOpArg1(nth(0, cas)), xaAirBlkParams(b0), iv0, iv0, 0) }; return -1 }()
			if (pidx < 0) {
				return nil
			} else {
				return []any{
					pidx,
					xaAirVOpArg1(nth(1, cas)),
					xaAirTermArgs(tmb),
					xaAirTermAttrs(tmb),
					bid,
					func() any { if alEqual(tcop, "tailcall.u") { return "call.u" }; return "call" }(),
				}
			}
		}
	}
}

// local
func xaAirR2tcFindCall(blocks []any, b int64, nb int64, fname any, np int64, nret int64, skipB int64, instTgts any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		if ((b == skipB) ||
			alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
			alHas(instTgts, alStr(xaAirBlkName(blk))) ||
			(!(alTruthy(xaAirR2rlNoRegP(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk))))))) {
			return xaAirR2tcFindCall(blocks, alWrap((b + 1)), nb, fname, np, nret, skipB, instTgts)
		} else {
			iv := xaAirBlkInsts(blk)
			hit := xaAirR2tcFindInst(iv, 0, alLen(iv), fname, np, nret)
			if (hit == nil) {
				return xaAirR2tcFindCall(blocks, alWrap((b + 1)), nb, fname, np, nret, skipB, instTgts)
			} else {
				return alCons(b, hit)
			}
		}
	}
}

// local
func xaAirR2tcFindInst(insts []any, i int64, n int64, fname any, np int64, nret int64) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		if ((alEqual(op, "call") || alEqual(op, "call.u")) &&
			(xaListLen(ds) == nret) &&
			(xaAirInstFacts(ins) == nil) &&
			pairp(as) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(as))), fname) &&
			(xaListLen(alTail(as)) == np)) {
			return []any{i, ins}
		} else {
			return xaAirR2tcFindInst(insts, alWrap((i + 1)), n, fname, np, nret)
		}
	}
}

// local
func xaAirR2tcFreshDsts(ds any, pfx any, k int64, vt any, taken any, dacc any, vacc any) any {
	if (ds == nil) {
		return []any{reverse(dacc), reverse(vacc), taken}
	} else {
		d := alHead(ds)
		nm := xaAirOptLoopFreshBlk(pfx, "", k, vt, taken)
		return xaAirR2tcFreshDsts(
			alTail(ds),
			pfx,
			alWrap((k + 1)),
			vt,
			alPut(taken, nm, true),
			alCons([]any{nm, xaAirVDstType(d)}, dacc),
			alCons([]any{alSym("var"), nm}, vacc),
		)
	}
}

func xaAirOptR2RecTcPeelFn(fn any) any {
	sp := xaAirR2tcMatch(fn)
	if (sp == nil) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		vt := xaAirFnValtbl(fn)
		bi := xaAirFnBlkidx(fn)
		instTgts := xaAirDbpInstTgtsBlks(blocks, 0, nb, map[any]any{})
		site := xaAirR2tcFindCall(
			blocks,
			1,
			nb,
			alStr(xaAirFnName(fn)),
			xaListLen(xaAirFnParams(fn)),
			xaListLen(xaAirFnRets(fn)),
			nth(4, sp),
			instTgts,
		)
		if ((site == nil) || alHas(instTgts, alStr(xaAirBlkName(alVecRef(blocks, nth(4, sp)))))) {
			return fn
		} else {
			pidx := nth(0, sp)
			kval := nth(1, sp)
			tcArgs := nth(2, sp)
			tcAttrs := nth(3, sp)
			bid := nth(0, site)
			idx := nth(1, site)
			cins := nth(2, site)
			cds := xaAirInstDsts(cins)
			cargs := alTail(xaAirInstArgs(cins))
			blk := alVecRef(blocks, bid)
			iv := xaAirBlkInsts(blk)
			ni := alLen(iv)
			ps0 := xaAirBlkParams(alVecRef(blocks, 0))
			pmap := xaAirR2jBindParams(ps0, cargs, map[any]any{})
			if (!(alTruthy(xaAirR2uFactsCleanP(fn, blocks, pmap)))) {
				return fn
			} else {
				argk := nth(pidx, cargs)
				isVal := alEqual(alStr(xaAirVParamType(nth(pidx, ps0))), "val")
				vb := xaAirOptLoopFreshBlk("_tcb_", "", 0, vt, map[any]any{})
				cm := xaAirOptLoopFreshBlk("_tcc_", "", 0, vt, alPut(map[any]any{}, vb, true))
				tk0 := alPut(alPut(map[any]any{}, vb, true), cm, true)
				df := xaAirR2tcFreshDsts(cds, "_tcf_", 0, vt, tk0, nil, nil)
				ds := xaAirR2tcFreshDsts(cds, "_tcs_", 0, vt, nth(2, df), nil, nil)
				fnm := xaAirOptLoopFreshBlk("tc_fast_", "", 0, bi, map[any]any{})
				snm := xaAirOptLoopFreshBlk("tc_slow_", "", 0, bi, alPut(map[any]any{}, fnm, true))
				cnm := xaAirOptLoopFreshBlk("tc_cont_", "", 0, bi, alPut(alPut(map[any]any{}, fnm, true), snm, true))
				preIs := reverse(xaAirOptGvnPrefix(iv, 0, idx, nil))
				chkIs := func() any {
					if alTruthy(isVal) {
						return []any{
							xaAirMkInst([]any{[]any{vb, "i64"}}, "l.val.bits", []any{argk}, nil, nil, nil),
							xaAirMkInst(
								[]any{[]any{cm, "b1"}},
								"l.eq",
								[]any{[]any{alSym("var"), vb}, []any{alSym("imm-i"), kval}},
								nil,
								nil,
								nil,
							),
						}
					} else {
						return []any{
							xaAirMkInst(
								[]any{[]any{cm, "b1"}},
								"l.eq",
								[]any{argk, []any{alSym("imm-i"), kval}},
								nil,
								nil,
								nil,
							),
						}
					}
				}()
				nbHd := xaAirMkBlk(
					bid,
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					xaAirListToVec(xaAppendFast(preIs, chkIs)),
					xaAirMkTerm(
						"br",
						[]any{
							[]any{alSym("var"), cm},
							[]any{alSym("blk-ref"), fnm, nil},
							[]any{alSym("blk-ref"), snm, nil},
						},
						nil,
						nil,
					),
					xaAirBlkAttrs(blk),
				)
				fArgs := alCons(alHead(tcArgs), xaAirOptSubstOps(alTail(tcArgs), pmap, nil))
				fAttrs := func() any {
					mva := xaAirVGetAttr(xaAirInstAttrs(cins), "mv-exact")
					if ((mva == nil) || (!(xaAirVGetAttr(tcAttrs, "mv-exact") == nil))) {
						return tcAttrs
					} else {
						return alCons([]any{"mv-exact", mva}, tcAttrs)
					}
				}()
				nbF := xaAirMkBlk(
					-1,
					fnm,
					nil,
					xaAirListToVec([]any{xaAirMkInst(nth(0, df), nth(5, sp), fArgs, nil, xaAirInstSrc(cins), fAttrs)}),
					xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), cnm, nth(1, df)}}, nil, nil),
					nil,
				)
				nbS := xaAirMkBlk(
					-1,
					snm,
					nil,
					xaAirListToVec(
						[]any{
							xaAirMkInst(
								nth(0, ds),
								xaAirInstOp(cins),
								xaAirInstArgs(cins),
								xaAirInstFacts(cins),
								xaAirInstSrc(cins),
								xaAirInstAttrs(cins),
							),
						},
					),
					xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), cnm, nth(1, ds)}}, nil, nil),
					nil,
				)
				nbC := xaAirMkBlk(
					-1,
					cnm,
					cds,
					xaAirR1VecSlice(iv, alWrap((idx + 1)), ni, nil),
					xaAirBlkTerm(blk),
					xaAirR2uStripLh(xaAirBlkAttrs(blk), nil),
				)
				blks1 := xaAirR2ApplyEdits(blocks, 0, nb, alPut(map[any]any{}, bid, nbHd), nil)
				return xaAirOptLFnCore(xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(blks1, 0, nb, []any{nbF, nbS, nbC}, nil)))
			}
		}
	}
}

func xaAirR2uRenHeInsts(iv []any, i int64, n int64, vren any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(iv, i)
		return xaAirR2uRenHeInsts(
			iv,
			alWrap((i + 1)),
			n,
			vren,
			alCons(xaAirMkInst(
				xaAirInstDsts(ins),
				xaAirInstOp(ins),
				xaAirR2uRenOps(xaAirInstArgs(ins), vren, map[any]any{}, "", "", "", nil),
				xaAirInstFacts(ins),
				xaAirInstSrc(ins),
				xaAirInstAttrs(ins),
			), acc),
		)
	}
}

// True when any target in `he-blk`'s terminator jumps back into `lset` (must reject in-place `he-clone-p`).
// local
func xaAirR2uHeReentersOps(ops any, lset any, bi any) any {
	if (ops == nil) {
		return nil
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("blk-ref")) {
		bid := alGet(bi, alStr(xaAirVOpArg1(alHead(ops))))
		if ((!(bid == nil)) && alHas(lset, bid)) {
			return true
		} else {
			return xaAirR2uHeReentersOps(alTail(ops), lset, bi)
		}
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("sw-arm")) {
		return xaAirR2uHeReentersOps(alCons(nth(2, alHead(ops)), alTail(ops)), lset, bi)
	} else {
		return xaAirR2uHeReentersOps(alTail(ops), lset, bi)
	}
}

func xaAirR2uHeReentersP(heBlk any, lset any, bi any) any {
	tm := xaAirBlkTerm(heBlk)
	if (tm == nil) {
		return nil
	} else {
		return xaAirR2uHeReentersOps(xaAirTermArgs(tm), lset, bi)
	}
}

