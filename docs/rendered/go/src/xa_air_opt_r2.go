// [Alien pure view (go) | 105 fns, 0 structs | 0 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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

// Runs R2 typed-vector/counted-loop cleanups, GC-safe commutative GVN, and same-block `l.select` CSE + sinking.
func xaAirOptR2SchedSelFn(fn any) any {
	fn0 := xaAirOptR2GvnFn(xaAirOptR2TvecCleanFn(fn))
	if ((!alTruthy(xaAirOptLoopEnabledP(fn0))) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn0), "ffi-export"))) {
		return fn0
	} else {
		blocks := xaAirFnBlocks(fn0)
		nb := alLen(blocks)
		r := xaAirR2ssBlks(blocks, 0, nb, map[any]any{}, nil, nil)
		if (!(alTruthy(nth(2, r)))) {
			return fn0
		} else {
			blks1 := nth(0, r)
			sm := nth(1, r)
			if ((alLen(sm) > 0) && (!(alTruthy(xaAirR2uFactsCleanP(fn0, blocks, sm))))) {
				return fn0
			} else {
				blks2 := func() any { if (alLen(sm) == 0) { return blks1 }; return xaAirOptApplySubstBlks(blks1, 0, nb, sm, nil) }()
				return xaAirOptRebuildFn(fn0, blks2)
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

// True when SSA name is a hoisted or CSE'd 64-bit constant (`_lhk_*` or `_c64_*`) that must never be folded back inline.
func xaAirOptR2HoistedVarP(name any) any {
	return alAnd(
		stringp(name),
		func() any {
			return alAnd(
				(alLen(name) >= 5),
				func() any {
					return alOr(stringEqAt(name, 0, "_lhk_"), func() any { return stringEqAt(name, 0, "_c64_") })
				},
			)
		},
	)
}

// True when AIR operand references a hoisted 64-bit constant variable (`_lhk_*` or `_c64_*`).
func xaAirOptR2HoistedOpP(opnd any) any {
	return alAnd(
		alEq(xaAirVOpTag(opnd), alSym("var")),
		func() any {
			return xaAirOptR2HoistedVarP(xaAirVOpArg1(opnd))
		},
	)
}

// Base-2 exponent in 1..63 for exact wrapping 64-bit powers of two (including -2^63 === 2^63 mod 2^64), else -1.
func xaAirOptR2Pow2Exp64(n any) int64 {
	if ((!numberp(n)) || f64p(n)) {
		return -1
	} else if (n == -9223372036854775808) {
		return 63
	} else if (n < 2) {
		return -1
	} else {
		return xaAirOptU64Pow2Exp(n)
	}
}

// Wrapping signed 64-bit constant evaluation for l.add, l.sub, and l.mul using exact arbitrary-precision arithmetic.
func xaAirOptR2EvalBin64Arith(opstr any, a any, b any) any {
	if (!(alTruthy(xaAirOptKbWordP(a)) && alTruthy(xaAirOptKbWordP(b)))) {
		return nil
	} else if alEqual(opstr, "l.mul") {
		return alCons(true, xaAirOptKbWrap((a * b)))
	} else if alEqual(opstr, "l.add") {
		return alCons(true, xaAirOptKbWrap((a + b)))
	} else if alEqual(opstr, "l.sub") {
		return alCons(true, xaAirOptKbWrap((a - b)))
	} else {
		return nil
	}
}

// Records non-hoisted wrapping `l.mul x C` shapes into `def-m` for downstream constant-multiply reassociation.
func xaAirOptR2RecMulDef(defM any, d0 any, opstr any, a0 any, a1 any, ca any, cb any, valtbl any) any {
	if (!(alEqual(opstr, "l.mul"))) {
		return defM
	} else if (alEq(xaAirVOpTag(a0), alSym("var")) &&
		(!(cb == nil)) &&
		alTruthy(xaAirOptKbWordP(alTail(cb))) &&
		(!alTruthy(xaAirOptR2HoistedOpP(a1))) &&
		alEqual(alStr(xaAirVOpType(a0, valtbl)), "i64")) {
		return alPut(defM, d0, []any{alSym("mul-imm"), a0, alTail(cb)})
	} else if (alEq(xaAirVOpTag(a1), alSym("var")) &&
		(!(ca == nil)) &&
		alTruthy(xaAirOptKbWordP(alTail(ca))) &&
		(!alTruthy(xaAirOptR2HoistedOpP(a0))) &&
		alEqual(alStr(xaAirVOpType(a1, valtbl)), "i64")) {
		return alPut(defM, d0, []any{alSym("mul-imm"), a1, alTail(ca)})
	} else {
		return defM
	}
}

// Classifies combined wrapping 64-bit multiplier `c` on `x-op` into `'const`, `'copy`, `'neg`, `'shl`, or `'mul`.
// local
func xaAirOptR2MulCombine(xOp any, c any) any {
	if (c == 0) {
		return []any{alSym("const"), nil, 0}
	} else if (c == 1) {
		return []any{alSym("copy"), xOp, 0}
	} else if (c == -1) {
		return []any{alSym("neg"), xOp, 0}
	} else {
		k := xaAirOptR2Pow2Exp64(c)
		if (k >= 1) {
			return []any{alSym("shl"), xOp, k}
		} else {
			return []any{alSym("mul"), xOp, c}
		}
	}
}

// Matches wrapping 64-bit `(l.mul (l.mul x C1) C2)`, `(l.mul (l.shl x k) C2)`, and `(l.mul x -1)`.
// Never touches hoisted `_lhk_*`/`_c64_*` constants or attributed instructions.
func xaAirOptR2MatchMulReassoc(opstr any, a0 any, a1 any, ca any, cb any, defM any, attrs any) any {
	if ((!(alEqual(opstr, "l.mul"))) ||
		(!(attrs == nil)) ||
		alTruthy(xaAirOptR2HoistedOpP(a0)) ||
		alTruthy(xaAirOptR2HoistedOpP(a1))) {
		return nil
	} else {
		vf := alAnd(
			alEq(xaAirVOpTag(a0), alSym("var")),
			func() any {
				return alAnd((!(cb == nil)), func() any { return xaAirOptKbWordP(alTail(cb)) })
			},
		)
		vs := alAnd(
			(!alTruthy(vf)),
			func() any {
				return alAnd(
					alEq(xaAirVOpTag(a1), alSym("var")),
					func() any {
						return alAnd((!(ca == nil)), func() any { return xaAirOptKbWordP(alTail(ca)) })
					},
				)
			},
		)
		vop := func() any {
			if alTruthy(vf) {
				return a0
			} else if alTruthy(vs) {
				return a1
			} else {
				return nil
			}
		}()
		k2 := func() any {
			if alTruthy(vf) {
				return alTail(cb)
			} else if alTruthy(vs) {
				return alTail(ca)
			} else {
				return nil
			}
		}()
		dv := func() any { if (vop == nil) { return nil }; return alGet(defM, xaAirVOpArg1(vop)) }()
		if (vop == nil) {
			return nil
		} else if (pairp(dv) && alEq(alHead(dv), alSym("mul-imm"))) {
			return xaAirOptR2MulCombine(nth(1, dv), xaAirOptKbWrap((nth(2, dv) * k2)))
		} else if (pairp(dv) && alEq(alHead(dv), alSym("shl")) && (nth(2, dv) >= 1) && (nth(2, dv) <= 63)) {
			c := xaAirOptKbWrap((xaAirOptKbPow2(nth(2, dv)) * k2))
			pk := xaAirOptR2Pow2Exp64(c)
			if (c == 0) {
				return []any{alSym("const"), nil, 0}
			} else if (pk >= 1) {
				return []any{alSym("shl"), nth(1, dv), pk}
			} else if ((nth(2, dv) < 3) && alTruthy(xaAirOptKbImm32P(c))) {
				return []any{alSym("mul"), nth(1, dv), c}
			} else {
				return nil
			}
		} else if (k2 == -1) {
			return []any{alSym("neg"), vop, 0}
		} else {
			return nil
		}
	}
}

// Emits a matched wrapping constant-mul rewrite (`const`/`copy`/`neg`/`shl`/`mul`) and resumes `xa-air-opt-l-sr-insts`.
func xaAirOptR2EmitMulReassoc(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, d0 any, dsts any, facts any, isrc any, attrs any, ins any, fit61M any, allocM any, fstore1 any, mr any) any {
	mk := alHead(mr)
	mx := nth(1, mr)
	mv := nth(2, mr)
	if alEq(mk, alSym("const")) {
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), mv}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			func() any { if (alMod(mv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }(),
			alPut(ci64M, d0, mv),
			cb1M,
			notB1M,
			defM,
			alPut(subst, d0, []any{alSym("imm-i"), mv}),
			[]any{
				func() any { if alTruthy(xaAirLFixnumFits(mv)) { return alPut(fit61M, d0, true) }; return fit61M }(),
				allocM,
				fstore1,
			},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if alEq(mk, alSym("copy")) {
		cr := xaAirOptLCopyToOp(d0, mx, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			nth(1, cr),
			nth(2, cr),
			cb1M,
			notB1M,
			nth(3, cr),
			nth(0, cr),
			[]any{nth(4, cr), allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, ins, acc, chg, true),
			true,
		)
	} else if alEq(mk, alSym("neg")) {
		nins := xaAirMkInst(dsts, "l.sub", []any{[]any{alSym("imm-i"), 0}, mx}, facts, isrc, attrs)
		ndef := func() any { if (alEq(xaAirVOpTag(mx), alSym("var")) && alEqual(alStr(xaAirVOpType(mx, valtbl)), "i64")) { return alPut(defM, d0, []any{alSym("mul-imm"), mx, -1}) }; return defM }()
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			ndef,
			subst,
			ext1,
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if alEq(mk, alSym("shl")) {
		nins := xaAirMkInst(dsts, "l.shl", []any{mx, []any{alSym("imm-i"), mv}}, facts, isrc, attrs)
		nt0 := func() any { if ((mv >= 3) || alTruthy(xaAirOptLOpTag0P(mx, tag0M))) { return alPut(tag0M, d0, true) }; return tag0M }()
		d1 := alPut(defM, d0, []any{alSym("shl"), mx, mv})
		ndef := func() any { if (mv == 3) { return alPut(d1, "!s3!", true) }; return d1 }()
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			nt0,
			ci64M,
			cb1M,
			notB1M,
			ndef,
			subst,
			ext1,
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else {
		nins := xaAirMkInst(dsts, "l.mul", []any{mx, []any{alSym("imm-i"), mv}}, facts, isrc, attrs)
		nt0 := func() any { if ((alMod(mv, 8) == 0) || alTruthy(xaAirOptLOpTag0P(mx, tag0M))) { return alPut(tag0M, d0, true) }; return tag0M }()
		ndef := alPut(defM, d0, []any{alSym("mul-imm"), mx, mv})
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			nt0,
			ci64M,
			cb1M,
			notB1M,
			ndef,
			subst,
			ext1,
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	}
}

// True when operand `op` has a cheap local witness of trailing zero bits for triggering KB analysis on `l.mul`.
// local
func xaAirOptR2KbTzArgP(op any, valtbl any, blocks any) any {
	tg := xaAirVOpTag(op)
	if alEq(tg, alSym("imm-i")) {
		k := xaAirVOpArg1(op)
		return (numberp(k) && (!f64p(k)) && (alMod(k, 2) == 0))
	} else if alEq(tg, alSym("var")) {
		vn := xaAirVOpArg1(op)
		if alTruthy(xaAirOptR2HoistedVarP(vn)) {
			return nil
		} else {
			d := xaAirOptKbDefOf(op, valtbl, blocks)
			return alAnd(
				pairp(d),
				func() any {
					return func() any {
						dop := alHead(d)
						return (alEqual(dop, "l.shl") ||
							alEqual(dop, "l.mul") ||
							alEqual(dop, "l.and") ||
							alEqual(dop, "l.val.bits"))
					}()
				},
			)
		}
	} else {
		return nil
	}
}

// Cheap KB scan trigger: returns t when `l.mul` has BOTH operands with trailing zeros so KB can fold `tz(a)+tz(b) >= 64` to 0.
func xaAirOptR2KbMulTrigP(opstr any, c2 int64, ins any, valtbl any, blocks any) any {
	if (!((c2 == 109) && alEqual(opstr, "l.mul"))) {
		return nil
	} else {
		args := xaAirInstArgs(ins)
		return alAnd(
			pairp(args),
			func() any {
				return alAnd(
					pairp(alTail(args)),
					func() any {
						return alAnd(
							xaAirOptR2KbTzArgP(alHead(args), valtbl, blocks),
							func() any {
								return xaAirOptR2KbTzArgP(nth(1, args), valtbl, blocks)
							},
						)
					},
				)
			},
		)
	}
}

// Lexicographic `a < b` comparison on strings in pure Stage-0 Lisp for deterministic commutative operand ordering.
// local
func xaAirR2gStrLt(a string, b string, i int64, na int64, nb int64) bool {
	if (i >= na) {
		return (na < nb)
	} else if (i >= nb) {
		return nil
	} else {
		ca := alAt(a, i)
		cb := alAt(b, i)
		if (ca < cb) {
			return true
		} else if (ca > cb) {
			return nil
		} else {
			return xaAirR2gStrLt(a, b, alWrap((i + 1)), na, nb)
		}
	}
}

// Self-delimiting key fragment for one scalar AIR-L operand (`var` or `imm-i`), else nil.
// local
func xaAirR2gOpndKey(o any) any {
	tg := xaAirVOpTag(o)
	if alEq(tg, alSym("var")) {
		vn := xaAirVOpArg1(o)
		if stringp(vn) {
			return alCat("v", alStr(alLen(vn)), ":", vn)
		} else {
			return nil
		}
	} else if alEq(tg, alSym("imm-i")) {
		v := xaAirVOpArg1(o)
		if (numberp(v) && (!f64p(v))) {
			return alCat("i", alStr(v), ";")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when binary scalar op is commutative (`l.mul`, `l.xor`, `l.or`, `l.and`, `l.add`, `l.eq`, `l.ne`).
// local
func xaAirR2gCommP(op any) any {
	return (alEqual(op, "l.mul") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.add") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne"))
}

// Canonical GVN key for same-block `b1` comparisons (`l.eq`/`l.ne`/`l.lt`..`l.uge`) feeding `l.select` CSE.
// local
func xaAirR2gCmpKey(op any, args any) any {
	if (!((xaListLen(args) == 2) &&
		(alEqual(op, "l.eq") ||
			alEqual(op, "l.ne") ||
			alEqual(op, "l.lt") ||
			alEqual(op, "l.le") ||
			alEqual(op, "l.gt") ||
			alEqual(op, "l.ge") ||
			alEqual(op, "l.ult") ||
			alEqual(op, "l.ule") ||
			alEqual(op, "l.ugt") ||
			alEqual(op, "l.uge")))) {
		return nil
	} else {
		k0 := xaAirR2gOpndKey(nth(0, args))
		k1 := xaAirR2gOpndKey(nth(1, args))
		if ((k0 == nil) || (k1 == nil)) {
			return nil
		} else if (alTruthy(xaAirR2gCommP(op)) && alTruthy(xaAirR2gStrLt(k1, k0, 0, alLen(k1), alLen(k0)))) {
			return alCat("#cmp|", op, "|", k1, "|", k0)
		} else {
			return alCat("#cmp|", op, "|", k0, "|", k1)
		}
	}
}

// Canonical GVN key for `l.mul`, `l.xor`, `l.or`, `l.and`, `l.shl`, `l.shr`, `l.sar`, `l.add`, `l.sub`, or `l.select`.
func xaAirR2gExprKey(op any, args any, allowAddSel any) any {
	if (alTruthy(allowAddSel) && alEqual(op, "l.select") && (xaListLen(args) == 3)) {
		k0 := xaAirR2gOpndKey(nth(0, args))
		k1 := xaAirR2gOpndKey(nth(1, args))
		k2 := xaAirR2gOpndKey(nth(2, args))
		if ((k0 == nil) || (k1 == nil) || (k2 == nil)) {
			return nil
		} else {
			return alCat("#sel|", k0, "|", k1, "|", k2)
		}
	} else if (!(xaListLen(args) == 2)) {
		return nil
	} else if (!(alEqual(op, "l.mul") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.shl") ||
		alEqual(op, "l.shr") ||
		alEqual(op, "l.sar") ||
		(alTruthy(allowAddSel) && (alEqual(op, "l.add") || alEqual(op, "l.sub"))))) {
		return nil
	} else if (alEqual(op, "l.add") &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("imm-i")) &&
		alEqual(nth(1, args), []any{alSym("imm-i"), 0})) {
		return nil
	} else {
		k0 := xaAirR2gOpndKey(nth(0, args))
		k1 := xaAirR2gOpndKey(nth(1, args))
		if ((k0 == nil) || (k1 == nil)) {
			return nil
		} else if (alTruthy(xaAirR2gCommP(op)) && alTruthy(xaAirR2gStrLt(k1, k0, 0, alLen(k1), alLen(k0)))) {
			return alCat("#bw|", op, "|", k1, "|", k0)
		} else {
			return alCat("#bw|", op, "|", k0, "|", k1)
		}
	}
}

// Dom-prop fast-sub hook extending AIR-L GVN to `l.mul`, `l.xor`, `l.or`, `l.shr` (commutative canonicalized).
// Leaves `l.shl`/`l.sar`/`l.and` intact for pre-R2 `uiv2`/`r1-bce-win`/`r2-post-dom` pattern matchers; all 7 ops
// (`l.mul`, `l.xor`, `l.shr`, `l.shl`, `l.or`, `l.and`, `l.sar`) are GVN'd post-`uiv2` by `xa-air-opt-r2-gvn-fn`.
func xaAirOptR2DpBwMulSub(op any, args any, valtbl any, addM0 any) any {
	if (!(alEqual(op, "l.mul") || alEqual(op, "l.xor") || alEqual(op, "l.or") || alEqual(op, "l.shr"))) {
		return nil
	} else {
		k := xaAirR2gExprKey(op, args, nil)
		if (k == nil) {
			return nil
		} else {
			hit := alGet(addM0, k)
			if (hit == nil) {
				return alCons(alSym("rec"), k)
			} else {
				return alCons(alSym("hit"), hit)
			}
		}
	}
}

// Intersects two availability maps, retaining `k -> v` only when both maps bind `k` to the exact same SSA name `v`.
// local
func xaAirR2gInterKs(ks any, m1 any, m2 any, out any) any {
	if (ks == nil) {
		return out
	} else {
		k := alHead(ks)
		v1 := alGet(m1, k)
		v2 := alGet(m2, k)
		return xaAirR2gInterKs(
			alTail(ks),
			m1,
			m2,
			func() any { if ((!(v2 == nil)) && alEqual(v1, v2)) { return alPut(out, k, v1) }; return out }(),
		)
	}
}

// Joins predecessor exit availability maps for a non-loop-header block; returns `(map)` if any predecessor is unvisited.
// local
func xaAirR2gJoinPreds(ps any, exitM any, acc any) any {
	if (ps == nil) {
		if (acc == nil) {
			return map[any]any{}
		} else {
			return acc
		}
	} else {
		em := alGet(exitM, alHead(ps))
		if ((em == nil) || (alLen(em) == 0)) {
			return map[any]any{}
		} else if (acc == nil) {
			return xaAirR2gJoinPreds(alTail(ps), exitM, em)
		} else {
			n1 := alLen(acc)
			n2 := alLen(em)
			nx := func() any { if (n1 <= n2) { return xaAirR2gInterKs(mapKeys(acc), acc, em, map[any]any{}) }; return xaAirR2gInterKs(mapKeys(em), em, acc, map[any]any{}) }()
			if (alLen(nx) == 0) {
				return map[any]any{}
			} else {
				return xaAirR2gJoinPreds(alTail(ps), exitM, nx)
			}
		}
	}
}

// Scans one block for GC-call-free commutative bitwise/mul/shift/select GVN; wipes `av` and `b1-av` at every call/alloc/safepoint.
// local
func xaAirR2gInsts(insts []any, i int64, n int64, av any, b1Av any, subst any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			av,
			subst,
			chg,
		}
	} else {
		ins0 := alVecRef(insts, i)
		ins := func() any { if (alLen(subst) == 0) { return ins0 }; return xaAirOptSubstInst(ins0, subst) }()
		subChg := (!(alEq(ins, ins0)))
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		attrs := xaAirInstAttrs(ins)
		facts := xaAirInstFacts(ins)
		dsts := xaAirInstDsts(ins)
		one := (pairp(dsts) && (alTail(dsts) == nil))
		d0 := func() any { if alTruthy(one) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		dty := func() any { if alTruthy(one) { return alStr(xaAirVDstType(alHead(dsts))) }; return "" }()
		keepAcc := func() any {
			if alTruthy(chg) {
				return alCons(ins, acc)
			} else if alTruthy(subChg) {
				return alCons(ins, xaAirOptGvnPrefix(insts, 0, i, nil))
			} else {
				return nil
			}
		}()
		if (!(alTruthy(xaAirOptLDpNoncallNogcP(op, attrs)))) {
			return xaAirR2gInsts(
				insts,
				alWrap((i + 1)),
				n,
				map[any]any{},
				map[any]any{},
				subst,
				keepAcc,
				alOr(chg, func() any { return subChg }),
			)
		} else if (alTruthy(one) &&
			alEqual(dty, "i64") &&
			(facts == nil) &&
			(attrs == nil) &&
			(!alTruthy(xaAirOptR2HoistedVarP(d0)))) {
			k := xaAirR2gExprKey(op, xaAirInstArgs(ins), true)
			hit := func() any { if (k == nil) { return nil }; return alGet(av, k) }()
			if (!(hit == nil)) {
				return xaAirR2gInsts(
					insts,
					alWrap((i + 1)),
					n,
					av,
					b1Av,
					alPut(subst, d0, []any{alSym("var"), hit}),
					func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
					true,
				)
			} else if (!(k == nil)) {
				return xaAirR2gInsts(
					insts,
					alWrap((i + 1)),
					n,
					alPut(av, k, d0),
					b1Av,
					subst,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			} else {
				return xaAirR2gInsts(
					insts,
					alWrap((i + 1)),
					n,
					av,
					b1Av,
					subst,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			}
		} else if (alTruthy(one) && alEqual(dty, "b1") && (facts == nil) && (attrs == nil)) {
			k := xaAirR2gCmpKey(op, xaAirInstArgs(ins))
			hit := func() any { if (k == nil) { return nil }; return alGet(b1Av, k) }()
			if (!(hit == nil)) {
				return xaAirR2gInsts(
					insts,
					alWrap((i + 1)),
					n,
					av,
					b1Av,
					alPut(subst, d0, []any{alSym("var"), hit}),
					func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
					true,
				)
			} else if (!(k == nil)) {
				return xaAirR2gInsts(
					insts,
					alWrap((i + 1)),
					n,
					av,
					alPut(b1Av, k, d0),
					subst,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			} else {
				return xaAirR2gInsts(
					insts,
					alWrap((i + 1)),
					n,
					av,
					b1Av,
					subst,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			}
		} else {
			return xaAirR2gInsts(
				insts,
				alWrap((i + 1)),
				n,
				av,
				b1Av,
				subst,
				keepAcc,
				alOr(chg, func() any { return subChg }),
			)
		}
	}
}

// Walks RPO blocks running `xa-air-r2g-insts` on non-cold blocks without ever stretching raw `i64` across calls/GC.
// local
func xaAirR2gRpo(rpo any, blocks []any, predsM any, instTgts any, exitM any, subst any, edits any, chg any) any {
	if (rpo == nil) {
		return []any{edits, subst, chg}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		bat := xaAirBlkAttrs(blk)
		bnm := alStr(xaAirBlkName(blk))
		coldP := alOr(xaAirVHasAttrP(bat, "cold"), func() any { return xaAirVHasAttrP(bat, "pwf-cold") })
		resetP := alOr(
			(b == 0),
			func() any {
				return alOr(
					coldP,
					func() any {
						return alOr(
							xaAirVHasAttrP(bat, "handler"),
							func() any {
								return alOr(xaAirVHasAttrP(bat, "loop-header"), func() any { return alHas(instTgts, bnm) })
							},
						)
					},
				)
			},
		)
		av0 := func() any { if alTruthy(resetP) { return map[any]any{} }; return xaAirR2gJoinPreds(alGet(predsM, b), exitM, nil) }()
		iv := xaAirBlkInsts(blk)
		if alTruthy(coldP) {
			return xaAirR2gRpo(
				alTail(rpo),
				blocks,
				predsM,
				instTgts,
				alPut(exitM, b, map[any]any{}),
				subst,
				edits,
				chg,
			)
		} else {
			r := xaAirR2gInsts(iv, 0, alLen(iv), av0, map[any]any{}, subst, nil, nil)
			tm0 := xaAirBlkTerm(blk)
			tm1 := func() any { if ((tm0 == nil) || (alLen(nth(2, r)) == 0)) { return tm0 }; return xaAirOptSubstTerm(tm0, nth(2, r)) }()
			bchg := alOr(nth(3, r), func() any { return (!(alEq(tm1, tm0))) })
			ed1 := func() any { if alTruthy(bchg) { return alPut(edits, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0, r), tm1, bat)) }; return edits }()
			return xaAirR2gRpo(
				alTail(rpo),
				blocks,
				predsM,
				instTgts,
				alPut(exitM, b, nth(1, r)),
				nth(2, r),
				ed1,
				alOr(chg, func() any { return bchg }),
			)
		}
	}
}

// Post-`uiv2`/post-`r2u` R2 AIR-L GVN for commutative `l.mul`/`l.xor`/`l.or`/`l.and`/`l.add` + shifts/sub/select.
// Strictly restricts cross-block reuse to GC-call-free dominating paths (R1-safe on x86-64 and AArch64).
func xaAirOptR2GvnFn(fn any) any {
	if ((!alTruthy(xaAirOptLoopEnabledP(fn))) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "ffi-export"))) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		if (nb == 0) {
			return fn
		} else {
			blkidx := xaAirFnBlkidx(fn)
			pri := func() any { if (nb == 1) { return []any{map[any]any{}, []any{0}, alPut(map[any]any{}, 0, 0)} }; return xaAirOptBlksPri(blocks, blkidx) }()
			instTgts := xaAirDbpInstTgtsBlks(blocks, 0, nb, map[any]any{})
			r := xaAirR2gRpo(
				nth(1, pri),
				blocks,
				nth(0, pri),
				instTgts,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				nil,
			)
			if (!(alTruthy(nth(2, r)))) {
				return fn
			} else {
				sm := nth(1, r)
				if ((alLen(sm) > 0) && (!(alTruthy(xaAirR2uFactsCleanP(fn, blocks, sm))))) {
					return fn
				} else {
					b0 := xaAirOptHMergeBlks(blocks, 0, nb, nth(0, r), nil)
					b1 := func() any { if (alLen(sm) == 0) { return b0 }; return xaAirOptApplySubstBlks(b0, 0, nb, sm, nil) }()
					return xaAirOptDceFn(xaAirOptRebuildFnBi(fn, b1, blkidx))
				}
			}
		}
	}
}

// Collects single-dst instruction defs (`def-m`) and packed-vector length loads (`plen-m`) across all blocks.
// local
func xaAirR2tPrescanIs(insts []any, i int64, n int64, valtbl any, defM any, plenM any) any {
	if (i >= n) {
		return alCons(defM, plenM)
	} else {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		one := (pairp(ds) && (alTail(ds) == nil))
		d0 := func() any { if alTruthy(one) { return xaAirVDstName(alHead(ds)) }; return nil }()
		op := func() any { if alTruthy(one) { return xaAirOptLicmOpstr(xaAirInstOp(ins)) }; return "" }()
		args := func() any { if alTruthy(one) { return xaAirInstArgs(ins) }; return nil }()
		dm1 := func() any { if alTruthy(one) { return alPut(defM, d0, ins) }; return defM }()
		isPlen := alAnd(
			one,
			func() any {
				return alAnd(
					alEqual(op, "l.load"),
					func() any {
						return alAnd(
							(xaListLen(args) == 3),
							func() any {
								return alAnd(
									alEq(xaAirVOpTag(nth(0, args)), alSym("imm-type")),
									func() any {
										return alAnd(
											alEqual(alStr(xaAirVOpArg1(nth(0, args))), "i64"),
											func() any {
												return alAnd(
													alEq(xaAirVOpTag(nth(1, args)), alSym("var")),
													func() any {
														return alAnd(
															alEqual(nth(2, args), []any{alSym("imm-i"), 3}),
															func() any {
																return xaAirOptLicmPvecKindP(xaAirVValFacts(xaAirVOpArg1(nth(1, args)), valtbl))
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
		return xaAirR2tPrescanIs(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			dm1,
			func() any { if alTruthy(isPlen) { return alPut(plenM, d0, true) }; return plenM }(),
		)
	}
}

// Block loop for `xa-air-r2t-prescan-is`.
// local
func xaAirR2tPrescan(blocks []any, b int64, nb int64, valtbl any, defM any, plenM any) any {
	if (b >= nb) {
		return alCons(defM, plenM)
	} else {
		iv := xaAirBlkInsts(alVecRef(blocks, b))
		r := xaAirR2tPrescanIs(iv, 0, alLen(iv), valtbl, defM, plenM)
		return xaAirR2tPrescan(blocks, alWrap((b + 1)), nb, valtbl, alHead(r), alTail(r))
	}
}

// True when `vn` is provably bounded `|vn| <= lim` (used for overflow-free `(x + 8*k) >> 3` and narrowing folds).
// local
func xaAirR2tBoundedP(vn any, defM any, valtbl any, bndM any, lim any) any {
	if alHas(bndM, vn) {
		return (lim >= 1125899906842624)
	} else {
		ins := alGet(defM, vn)
		if (ins == nil) {
			return nil
		} else {
			op := xaAirOptLicmOpstr(xaAirInstOp(ins))
			as := xaAirInstArgs(ins)
			if ((alEqual(op, "l.zext") || alEqual(op, "l.sext")) && (xaListLen(as) == 2)) {
				w := xaAirOptKbWidth(xaAirVOpType(nth(1, as), valtbl))
				return ((w > 0) && (lim >= 4294967295))
			} else if (alEqual(op, "l.and") && (xaListLen(as) == 2)) {
				k := func() any {
					if alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) {
						return xaAirVOpArg1(nth(1, as))
					} else if alEq(xaAirVOpTag(nth(0, as)), alSym("imm-i")) {
						return xaAirVOpArg1(nth(0, as))
					} else {
						return nil
					}
				}()
				return (numberp(k) && (!f64p(k)) && (k >= 0) && (k <= lim))
			} else if (alEqual(op, "l.val.bits") && pairp(as) && alEq(xaAirVOpTag(alHead(as)), alSym("var"))) {
				fs := xaAirVValFacts(xaAirVOpArg1(alHead(as)), valtbl)
				rg := func() any { if alTruthy(xaAirVHasFactP(fs, "fix")) { return xaAirOptKbParamRng(fs) }; return nil }()
				return (pairp(rg) && ((alHead(rg) * 8) >= (0 - lim)) && ((alTail(rg) * 8) <= lim))
			} else if (alEqual(op, "l.shl") &&
				(xaListLen(as) == 2) &&
				alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
				alEqual(nth(1, as), []any{alSym("imm-i"), 3})) {
				return xaAirR2tBoundedP(xaAirVOpArg1(nth(0, as)), defM, valtbl, bndM, alDiv(lim, 8))
			} else {
				return nil
			}
		}
	}
}

// True when `vn` is provably in signed `i32` (`[-2^31, 2^31-1]`) or unsigned `[0, hi]` range.
// local
func xaAirR2tInRangeP(vn any, defM any, valtbl any, signedI32 any, hi any) any {
	ins := alGet(defM, vn)
	if (ins == nil) {
		return nil
	} else {
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if (alEqual(op, "l.zext") && (xaListLen(as) == 2)) {
			w := xaAirOptKbWidth(xaAirVOpType(nth(1, as), valtbl))
			return ((w > 0) && ((xaAirOptKbPow2(w) - 1) <= hi))
		} else if (alTruthy(signedI32) && alEqual(op, "l.sext") && (xaListLen(as) == 2)) {
			w := xaAirOptKbWidth(xaAirVOpType(nth(1, as), valtbl))
			return ((w > 0) && (w <= 32))
		} else if (alEqual(op, "l.and") && (xaListLen(as) == 2)) {
			k := func() any {
				if alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) {
					return xaAirVOpArg1(nth(1, as))
				} else if alEq(xaAirVOpTag(nth(0, as)), alSym("imm-i")) {
					return xaAirVOpArg1(nth(0, as))
				} else {
					return nil
				}
			}()
			return (numberp(k) && (!f64p(k)) && (k >= 0) && (k <= hi))
		} else {
			return nil
		}
	}
}

// True when `vn` has low 3 bits provably zero (`l.and _ (8*m)` or `l.val.bits` of `fix`).
// local
func xaAirR2tTag0P(vn any, defM any, valtbl any) any {
	ins := alGet(defM, vn)
	if (ins == nil) {
		return nil
	} else {
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if (alEqual(op, "l.val.bits") && pairp(as) && alEq(xaAirVOpTag(alHead(as)), alSym("var"))) {
			return xaAirVHasFactP(xaAirVValFacts(xaAirVOpArg1(alHead(as)), valtbl), "fix")
		} else if (alEqual(op, "l.and") && (xaListLen(as) == 2)) {
			k := func() any {
				if alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) {
					return xaAirVOpArg1(nth(1, as))
				} else if alEq(xaAirVOpTag(nth(0, as)), alSym("imm-i")) {
					return xaAirVOpArg1(nth(0, as))
				} else {
					return nil
				}
			}()
			return (numberp(k) && (!f64p(k)) && (alMod(k, 8) == 0))
		} else {
			return nil
		}
	}
}

// Matches `(l.add (var x) (i c))` / `(l.add (i c) (var x))` / `(l.sub (var x) (i c))` with `c = 8*k`, `|c| <= 2^56`.
// Returns `(cons xn k)` or nil.
// local
func xaAirR2tMatchAdd8k(ins any) any {
	if (ins == nil) {
		return nil
	} else {
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if (!((alEqual(op, "l.add") || alEqual(op, "l.sub")) && (xaListLen(as) == 2))) {
			return nil
		} else {
			a0 := nth(0, as)
			a1 := nth(1, as)
			p := func() any {
				if (alEq(xaAirVOpTag(a0), alSym("var")) && alEq(xaAirVOpTag(a1), alSym("imm-i"))) {
					return alCons(xaAirVOpArg1(a0), func() any { if alEqual(op, "l.sub") { return (0 - xaAirVOpArg1(a1)) }; return xaAirVOpArg1(a1) }())
				} else if (alEqual(op, "l.add") &&
					alEq(xaAirVOpTag(a1), alSym("var")) &&
					alEq(xaAirVOpTag(a0), alSym("imm-i"))) {
					return alCons(xaAirVOpArg1(a1), xaAirVOpArg1(a0))
				} else {
					return nil
				}
			}()
			if (pairp(p) &&
				numberp(alTail(p)) &&
				(!f64p(alTail(p))) &&
				(alMod(alTail(p), 8) == 0) &&
				(alTail(p) >= -72057594037927936) &&
				(alTail(p) <= 72057594037927936)) {
				return alCons(alHead(p), alDiv(alTail(p), 8))
			} else {
				return nil
			}
		}
	}
}

// Counts all uses of SSA variable `vn` across instructions and terminators of `blocks[b..nb)`.
// local
func xaAirR2tTotalUses(blocks []any, b int64, nb int64, vn any, acc int64) int64 {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		a1 := xaAirR2tUsesIs(iv, 0, alLen(iv), vn, acc)
		tm := xaAirBlkTerm(blk)
		a2 := func() any { if (tm == nil) { return a1 }; return xaAirUivCountOps(xaAirTermArgs(tm), vn, a1) }()
		return xaAirR2tTotalUses(blocks, alWrap((b + 1)), nb, vn, a2)
	}
}

// Counts uses of `vn` across `insts[i..n)`.
// local
func xaAirR2tUsesIs(insts []any, i int64, n int64, vn any, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		return xaAirR2tUsesIs(
			insts,
			alWrap((i + 1)),
			n,
			vn,
			xaAirUivCountOps(xaAirInstArgs(alVecRef(insts, i)), vn, acc),
		)
	}
}

// True when instruction `ins` is a single-occurrence foldable `l.loadx`/`l.storex` index use of `vn` with `0 <= d + k*sc <= 4095`.
// local
func xaAirR2tFoldableMemxP(ins any, vn any, k any) bool {
	op := xaAirOptLicmOpstr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	al := xaListLen(args)
	isLd := alEqual(op, "l.loadx")
	isSt := alEqual(op, "l.storex")
	return ((alTruthy(isLd) || alTruthy(isSt)) &&
		(xaAirInstFacts(ins) == nil) &&
		(xaAirInstAttrs(ins) == nil) &&
		alTruthy(func() any { if alTruthy(isLd) { return ((al == 4) || (al == 5)) }; return ((al == 5) || (al == 6)) }()) &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("imm-type")) &&
		alEq(xaAirVOpTag(nth(2, args)), alSym("var")) &&
		alEqual(xaAirVOpArg1(nth(2, args)), vn) &&
		alEq(xaAirVOpTag(nth(3, args)), alSym("imm-i")) &&
		(!(alTruthy(xaAirUivOpsMentionP([]any{nth(1, args)}, vn, "__none__")))) &&
		(alTruthy(isLd) ||
			(!(alTruthy(xaAirUivOpsMentionP(
				[]any{func() any { if (al == 6) { return nth(5, args) }; return nth(4, args) }()},
				vn,
				"__none__",
			))))) &&
		alTruthy(func() any {
			sc := xaAirVOpArg1(nth(3, args))
			hasD := func() any { if alTruthy(isLd) { return (al == 5) }; return (al == 6) }()
			d := func() any {
				if (!alTruthy(hasD)) {
					return 0
				} else if alEq(xaAirVOpTag(nth(4, args)), alSym("imm-i")) {
					return xaAirVOpArg1(nth(4, args))
				} else {
					return -1
				}
			}()
			return (numberp(sc) &&
				(!f64p(sc)) &&
				((sc == 1) || (sc == 2) || (sc == 4) || (sc == 8)) &&
				numberp(d) &&
				(!f64p(d)) &&
				((d + (k * sc)) >= 0) &&
				((d + (k * sc)) <= 4095))
		}()))
}

// Scans `insts[i..n)` stopping at the first call/GC barrier; returns `(cons count hit-barrier-p)` (`-1` on non-foldable use).
// local
func xaAirR2tGcfreeIs(insts []any, i int64, n int64, vn any, k any, acc int64) any {
	if (i >= n) {
		return alCons(acc, nil)
	} else {
		ins := alVecRef(insts, i)
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		if (!(alTruthy(xaAirOptLDpNoncallNogcP(op, xaAirInstAttrs(ins))))) {
			return alCons(acc, true)
		} else if (!(alTruthy(xaAirUivOpsMentionP(xaAirInstArgs(ins), vn, "__none__")))) {
			return xaAirR2tGcfreeIs(insts, alWrap((i + 1)), n, vn, k, acc)
		} else if alTruthy(xaAirR2tFoldableMemxP(ins, vn, k)) {
			return xaAirR2tGcfreeIs(insts, alWrap((i + 1)), n, vn, k, alWrap((acc + 1)))
		} else {
			return alCons(-1, true)
		}
	}
}

// Walks single-pred GC-free successor blocks from `(cur-b, cur-i)` counting foldable `l.loadx`/`l.storex` uses of `vn`.
// local
func xaAirR2tGcfreeWl(wl any, blocks []any, blkidx any, predsM any, vn any, k any, acc int64, fuel int64) int64 {
	if ((wl == nil) || (fuel <= 0)) {
		return acc
	} else {
		it := alHead(wl)
		b := alHead(it)
		i0 := alTail(it)
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		sr := xaAirR2tGcfreeIs(iv, i0, alLen(iv), vn, k, acc)
		if (alHead(sr) < 0) {
			return -1
		} else if alTruthy(alTail(sr)) {
			return xaAirR2tGcfreeWl(alTail(wl), blocks, blkidx, predsM, vn, k, alHead(sr), alWrap((fuel - 1)))
		} else {
			tm := xaAirBlkTerm(blk)
			top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
			tas := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
			nwl := xaAirR2tPushSpSuccs(top, tas, blocks, blkidx, predsM, alTail(wl))
			return xaAirR2tGcfreeWl(nwl, blocks, blkidx, predsM, vn, k, alHead(sr), alWrap((fuel - 1)))
		}
	}
}

// Pushes single-pred non-loop non-cold `jump`/`br` target blocks onto worklist `wl`.
// local
func xaAirR2tPushSpSuccs(top any, tas any, blocks []any, blkidx any, predsM any, wl any) any {
	refs := func() any {
		if (alEqual(top, "jump") && pairp(tas)) {
			return []any{alHead(tas)}
		} else if (alEqual(top, "br") && (xaListLen(tas) >= 3)) {
			return []any{nth(1, tas), nth(2, tas)}
		} else {
			return nil
		}
	}()
	return xaAirR2tPushRefs(refs, blocks, blkidx, predsM, wl)
}

// Appends eligible single-pred target blocks from `refs` onto `wl`.
// local
func xaAirR2tPushRefs(refs any, blocks []any, blkidx any, predsM any, wl any) any {
	if (refs == nil) {
		return wl
	} else {
		r := alHead(refs)
		tid := func() any { if alEq(xaAirVOpTag(r), alSym("blk-ref")) { return alGet(blkidx, alStr(xaAirVOpArg1(r))) }; return nil }()
		ps := func() any { if (tid == nil) { return nil }; return alGet(predsM, tid) }()
		ok := alAnd(
			(!(tid == nil)),
			func() any {
				return alAnd(
					pairp(ps),
					func() any {
						return alAnd(
							(alTail(ps) == nil),
							func() any {
								return func() any {
									at := xaAirBlkAttrs(alVecRef(blocks, tid))
									return ((!(alTruthy(xaAirVHasAttrP(at, "cold")))) &&
										(!(alTruthy(xaAirVHasAttrP(at, "pwf-cold")))) &&
										(!(alTruthy(xaAirVHasAttrP(at, "handler")))) &&
										(!(alTruthy(xaAirVHasAttrP(at, "loop-header")))))
								}()
							},
						)
					},
				)
			},
		)
		return xaAirR2tPushRefs(
			alTail(refs),
			blocks,
			blkidx,
			predsM,
			func() any { if alTruthy(ok) { return alCons(alCons(tid, 0), wl) }; return wl }(),
		)
	}
}

// True iff every use of `vn` in the whole function is a foldable `l.loadx`/`l.storex` index reachable without crossing a call/GC.
// local
func xaAirR2tAllMemxUsesP(blocks []any, nb int64, curB int64, curI int64, blkidx any, predsM any, vn any, k any) bool {
	tot := xaAirR2tTotalUses(blocks, 0, nb, vn, 0)
	if (tot <= 0) {
		return nil
	} else {
		return (xaAirR2tGcfreeWl([]any{alCons(curB, alWrap((curI + 1)))}, blocks, blkidx, predsM, vn, k, 0, 12) == tot)
	}
}

// Matches `(= (d0 i64) (l.sar (var a) (i 3)))` where `a = x + 8*k` (defined in GC-free `ng-def`) and `x` cannot wrap 64-bit signed.
// Returns `(list new-insts-rev tmp-id sar3-av1 addk-m1)` or nil.
// local
func xaAirR2tTrySar3Add(d0 any, dsts any, isrc any, args any, blocks []any, nb int64, curB int64, curI int64, blkidx any, predsM any, defM any, ngDef any, valtbl any, bndM any, sar3Av any, addkM any, tmp int64) any {
	if (!((xaListLen(args) == 2) &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("var")) &&
		alEqual(nth(1, args), []any{alSym("imm-i"), 3}))) {
		return nil
	} else {
		ak := xaAirR2tMatchAdd8k(alGet(ngDef, xaAirVOpArg1(nth(0, args))))
		if ((ak == nil) ||
			(!(alTruthy(xaAirR2tBoundedP(alHead(ak), defM, valtbl, bndM, 1152921504606846975))))) {
			return nil
		} else {
			xn := alHead(ak)
			k := alTail(ak)
			dxNg := alGet(ngDef, xn)
			dx := alGet(defM, xn)
			dxopNg := func() any { if (dxNg == nil) { return "" }; return xaAirOptLicmOpstr(xaAirInstOp(dxNg)) }()
			dxasNg := func() any { if (dxNg == nil) { return nil }; return xaAirInstArgs(dxNg) }()
			dxop := func() any { if (dx == nil) { return "" }; return xaAirOptLicmOpstr(xaAirInstOp(dx)) }()
			hit := alGet(sar3Av, xn)
			if (alEqual(dxopNg, "l.shl") &&
				(xaListLen(dxasNg) == 2) &&
				alEq(xaAirVOpTag(nth(0, dxasNg)), alSym("var")) &&
				alEqual(nth(1, dxasNg), []any{alSym("imm-i"), 3}) &&
				alTruthy(xaAirR2tBoundedP(xaAirVOpArg1(nth(0, dxasNg)), defM, valtbl, bndM, 144115188075855871))) {
				yn := xaAirVOpArg1(nth(0, dxasNg))
				ni := xaAirMkInst(
					dsts,
					"l.add",
					[]any{[]any{alSym("var"), yn}, []any{alSym("imm-i"), k}},
					nil,
					isrc,
					nil,
				)
				return []any{[]any{ni}, tmp, sar3Av, alPut(addkM, d0, alCons(yn, k))}
			} else if (!(hit == nil)) {
				ni := xaAirMkInst(
					dsts,
					"l.add",
					[]any{[]any{alSym("var"), hit}, []any{alSym("imm-i"), k}},
					nil,
					isrc,
					nil,
				)
				return []any{[]any{ni}, tmp, sar3Av, alPut(addkM, d0, alCons(hit, k))}
			} else if (alEqual(dxopNg, "l.and") &&
				(xaListLen(dxasNg) == 2) &&
				alEq(xaAirVOpTag(nth(0, dxasNg)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, dxasNg)), alSym("imm-i")) &&
				alTruthy(func() any {
					m := xaAirVOpArg1(nth(1, dxasNg))
					return (numberp(m) && (!f64p(m)) && (m >= 0) && (m <= 1152921504606846975) && (alMod(m, 8) == 0))
				}()) &&
				alTruthy(xaAirR2tAllMemxUsesP(blocks, nb, curB, curI, blkidx, predsM, d0, k))) {
				zn := xaAirVOpArg1(nth(0, dxasNg))
				m := xaAirVOpArg1(nth(1, dxasNg))
				dz := alGet(ngDef, zn)
				dzop := func() any { if (dz == nil) { return "" }; return xaAirOptLicmOpstr(xaAirInstOp(dz)) }()
				dzas := func() any { if (dz == nil) { return nil }; return xaAirInstArgs(dz) }()
				if (alEqual(dzop, "l.sar") &&
					(xaListLen(dzas) == 2) &&
					alEq(xaAirVOpTag(nth(0, dzas)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(1, dzas)), alSym("imm-i")) &&
					alTruthy(func() any {
						s := xaAirVOpArg1(nth(1, dzas))
						return (numberp(s) && (!f64p(s)) && (s >= 1) && (s <= 60))
					}())) {
					s := xaAirVOpArg1(nth(1, dzas))
					fr1 := xaAirOptFreshVar("_r2ts_", tmp, valtbl)
					fr2 := xaAirOptFreshVar("_r2tm_", alTail(fr1), valtbl)
					i1 := xaAirMkInst(
						[]any{[]any{alHead(fr1), "i64"}},
						"l.sar",
						[]any{nth(0, dzas), []any{alSym("imm-i"), alWrap((s + 3))}},
						nil,
						isrc,
						nil,
					)
					i2 := xaAirMkInst(
						[]any{[]any{alHead(fr2), "i64"}},
						"l.and",
						[]any{[]any{alSym("var"), alHead(fr1)}, []any{alSym("imm-i"), alDiv(m, 8)}},
						nil,
						isrc,
						nil,
					)
					i3 := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("var"), alHead(fr2)}, []any{alSym("imm-i"), k}},
						nil,
						isrc,
						nil,
					)
					return []any{
						[]any{i3, i2, i1},
						alTail(fr2),
						alPut(sar3Av, xn, alHead(fr2)),
						alPut(addkM, d0, alCons(alHead(fr2), k)),
					}
				} else {
					return nil
				}
			} else if (alEqual(dxop, "l.val.bits") &&
				alTruthy(xaAirR2tAllMemxUsesP(blocks, nb, curB, curI, blkidx, predsM, d0, k))) {
				fr := xaAirOptFreshVar("_r2tu_", tmp, valtbl)
				i1 := xaAirMkInst(
					[]any{[]any{alHead(fr), "i64"}},
					"l.sar",
					[]any{[]any{alSym("var"), xn}, []any{alSym("imm-i"), 3}},
					nil,
					isrc,
					nil,
				)
				i2 := xaAirMkInst(
					dsts,
					"l.add",
					[]any{[]any{alSym("var"), alHead(fr)}, []any{alSym("imm-i"), k}},
					nil,
					isrc,
					nil,
				)
				return []any{
					[]any{i2, i1},
					alTail(fr),
					alPut(sar3Av, xn, alHead(fr)),
					alPut(addkM, d0, alCons(alHead(fr), k)),
				}
			} else {
				return nil
			}
		}
	}
}

// Folds `(l.loadx/l.storex T base (var idx) sc [d] [val])` when `idx -> (base_idx . k)` in `addk-m` and `0 <= d+k*sc <= 4095`.
// local
func xaAirR2tFoldMemx(ins any, op any, args any, addkM any) any {
	isLd := alEqual(op, "l.loadx")
	n := xaListLen(args)
	okN := func() any { if alTruthy(isLd) { return ((n == 4) || (n == 5)) }; return ((n == 5) || (n == 6)) }()
	if (!(alTruthy(okN) &&
		(xaAirInstFacts(ins) == nil) &&
		(xaAirInstAttrs(ins) == nil) &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("imm-type")) &&
		alEq(xaAirVOpTag(nth(2, args)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(3, args)), alSym("imm-i")))) {
		return nil
	} else {
		hit := alGet(addkM, xaAirVOpArg1(nth(2, args)))
		sc := xaAirVOpArg1(nth(3, args))
		hasD := func() any { if alTruthy(isLd) { return (n == 5) }; return (n == 6) }()
		d := func() any {
			if (!alTruthy(hasD)) {
				return 0
			} else if alEq(xaAirVOpTag(nth(4, args)), alSym("imm-i")) {
				return xaAirVOpArg1(nth(4, args))
			} else {
				return nil
			}
		}()
		if ((hit == nil) ||
			(d == nil) ||
			(!numberp(sc)) ||
			f64p(sc) ||
			(!((sc == 1) || (sc == 2) || (sc == 4) || (sc == 8)))) {
			return nil
		} else {
			nd := (d + (alTail(hit) * sc))
			if ((nd >= 0) && (nd <= 4095)) {
				return xaAirMkInst(
					xaAirInstDsts(ins),
					op,
					func() any {
						if alTruthy(isLd) {
							return []any{
								nth(0, args),
								nth(1, args),
								[]any{alSym("var"), alHead(hit)},
								nth(3, args),
								[]any{alSym("imm-i"), nd},
							}
						} else {
							return []any{
								nth(0, args),
								nth(1, args),
								[]any{alSym("var"), alHead(hit)},
								nth(3, args),
								[]any{alSym("imm-i"), nd},
								func() any { if alTruthy(hasD) { return nth(5, args) }; return nth(4, args) }(),
							}
						}
					}(),
					nil,
					xaAirInstSrc(ins),
					nil,
				)
			} else {
				return nil
			}
		}
	}
}

// Rewrites signed compare `(cmp (l.shl narrow 3) tag0_var)` -> `(cmp narrow tag0_sar3)` when `tag0_sar3` already exists.
// local
func xaAirR2tTryCmpShl3(ins any, op any, args any, defM any, valtbl any, bndM any, sar3Av any) any {
	if (!((alEqual(op, "l.eq") ||
			alEqual(op, "l.ne") ||
			alEqual(op, "l.lt") ||
			alEqual(op, "l.le") ||
			alEqual(op, "l.gt") ||
			alEqual(op, "l.ge")) &&
		(xaListLen(args) == 2) &&
		(xaAirInstFacts(ins) == nil) &&
		alTruthy(xaAirOptLSrCmpAttrsOkP(xaAirInstAttrs(ins))) &&
		alEq(xaAirVOpTag(nth(0, args)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")))) {
		return nil
	} else {
		v0 := xaAirVOpArg1(nth(0, args))
		v1 := xaAirVOpArg1(nth(1, args))
		d0 := alGet(defM, v0)
		d1 := alGet(defM, v1)
		s0 := ((!(d0 == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirInstOp(d0)), "l.shl") &&
			(xaListLen(xaAirInstArgs(d0)) == 2) &&
			alEq(xaAirVOpTag(nth(0, xaAirInstArgs(d0))), alSym("var")) &&
			alEqual(nth(1, xaAirInstArgs(d0)), []any{alSym("imm-i"), 3}))
		s1 := ((!alTruthy(s0)) &&
			(!(d1 == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirInstOp(d1)), "l.shl") &&
			(xaListLen(xaAirInstArgs(d1)) == 2) &&
			alEq(xaAirVOpTag(nth(0, xaAirInstArgs(d1))), alSym("var")) &&
			alEqual(nth(1, xaAirInstArgs(d1)), []any{alSym("imm-i"), 3}))
		if (alTruthy(s0) && alTruthy(xaAirR2tTag0P(v1, defM, valtbl)) && alHas(sar3Av, v1)) {
			n0 := xaAirVOpArg1(nth(0, xaAirInstArgs(d0)))
			if alTruthy(xaAirR2tBoundedP(n0, defM, valtbl, bndM, 1152921504606846975)) {
				return xaAirMkInst(
					xaAirInstDsts(ins),
					op,
					[]any{[]any{alSym("var"), n0}, []any{alSym("var"), alGet(sar3Av, v1)}},
					nil,
					xaAirInstSrc(ins),
					nil,
				)
			} else {
				return nil
			}
		} else if (alTruthy(s1) && alTruthy(xaAirR2tTag0P(v0, defM, valtbl)) && alHas(sar3Av, v0)) {
			n1 := xaAirVOpArg1(nth(0, xaAirInstArgs(d1)))
			if alTruthy(xaAirR2tBoundedP(n1, defM, valtbl, bndM, 1152921504606846975)) {
				return xaAirMkInst(
					xaAirInstDsts(ins),
					op,
					[]any{[]any{alSym("var"), alGet(sar3Av, v0)}, []any{alSym("var"), n1}},
					nil,
					xaAirInstSrc(ins),
					nil,
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Redundant width-mask / ext-of-trunc elimination (`l.and (l.zext narrow) full_mask`, `l.trunc (l.and x full_mask)`,
// `l.sext/l.zext (l.trunc x)` when `x` already fits). Returns `('sub . var)`, `('inst . nins)`, or nil.
// local
func xaAirR2tTryNarrow(ins any, op any, args any, dty any, defM any, valtbl any, andM any, trM any) any {
	if ((!(xaAirInstFacts(ins) == nil)) || (!(xaAirInstAttrs(ins) == nil))) {
		return nil
	} else if (alEqual(op, "l.and") && alEqual(dty, "i64") && (xaListLen(args) == 2)) {
		a0 := nth(0, args)
		a1 := nth(1, args)
		pr := func() any {
			if (alEq(xaAirVOpTag(a0), alSym("var")) && alEq(xaAirVOpTag(a1), alSym("imm-i"))) {
				return alCons(xaAirVOpArg1(a0), xaAirVOpArg1(a1))
			} else if (alEq(xaAirVOpTag(a1), alSym("var")) && alEq(xaAirVOpTag(a0), alSym("imm-i"))) {
				return alCons(xaAirVOpArg1(a1), xaAirVOpArg1(a0))
			} else {
				return nil
			}
		}()
		di := func() any { if (pr == nil) { return nil }; return alGet(defM, alHead(pr)) }()
		if ((!(di == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirInstOp(di)), "l.zext") &&
			(xaListLen(xaAirInstArgs(di)) == 2)) {
			w := xaAirOptKbWidth(xaAirVOpType(nth(1, xaAirInstArgs(di)), valtbl))
			full := func() any { if (w > 0) { return (xaAirOptKbPow2(w) - 1) }; return 0 }()
			if ((w > 0) && alTruthy(xaAirOptKbWordP(alTail(pr))) && (xaAirOptKbAnd(alTail(pr), full) == full)) {
				return alCons(alSym("sub"), alHead(pr))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(op, "l.trunc") &&
		(xaListLen(args) == 2) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var"))) {
		w := xaAirOptKbWidth(dty)
		hit := func() any { if (w > 0) { return alGet(andM, xaAirVOpArg1(nth(1, args))) }; return nil }()
		full := func() any { if (w > 0) { return (xaAirOptKbPow2(w) - 1) }; return 0 }()
		if (pairp(hit) && (xaAirOptKbAnd(alTail(hit), full) == full)) {
			return alCons(alSym("inst"), xaAirMkInst(
				xaAirInstDsts(ins),
				"l.trunc",
				[]any{nth(0, args), []any{alSym("var"), alHead(hit)}},
				nil,
				xaAirInstSrc(ins),
				nil,
			))
		} else {
			return nil
		}
	} else if ((alEqual(op, "l.sext") || alEqual(op, "l.zext")) &&
		alEqual(dty, "i64") &&
		(xaListLen(args) == 2) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var"))) {
		hit := alGet(trM, xaAirVOpArg1(nth(1, args)))
		if (hit == nil) {
			return nil
		} else {
			tw := alHead(hit)
			xv := alTail(hit)
			if (alEqual(op, "l.sext") &&
				(tw == 32) &&
				alTruthy(xaAirR2tInRangeP(xv, defM, valtbl, true, 2147483647))) {
				return alCons(alSym("sub"), xv)
			} else if (alEqual(op, "l.zext") && (tw == 8) && alTruthy(xaAirR2tInRangeP(xv, defM, valtbl, nil, 255))) {
				return alCons(alSym("sub"), xv)
			} else if (alEqual(op, "l.zext") &&
				(tw == 32) &&
				alTruthy(xaAirR2tInRangeP(xv, defM, valtbl, nil, 4294967295))) {
				return alCons(alSym("sub"), xv)
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Single-block instruction pass for `xa-air-opt-r2-tvec-clean-fn` (wipes GC-sensitive state on any call/safepoint).
// local
func xaAirR2tInsts(insts []any, i int64, n int64, blocks []any, nb int64, curB int64, blkidx any, predsM any, defM any, ngDef any, valtbl any, bndM any, sar3Av any, addkM any, andM any, trM any, subst any, tmp int64, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			ngDef,
			sar3Av,
			addkM,
			andM,
			trM,
			subst,
			tmp,
			chg,
		}
	} else {
		ins0 := alVecRef(insts, i)
		ins := func() any { if (alLen(subst) == 0) { return ins0 }; return xaAirOptSubstInst(ins0, subst) }()
		subChg := (!(alEq(ins, ins0)))
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		attrs := xaAirInstAttrs(ins)
		facts := xaAirInstFacts(ins)
		dsts := xaAirInstDsts(ins)
		one := (pairp(dsts) && (alTail(dsts) == nil))
		d0 := func() any { if alTruthy(one) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		dty := func() any { if alTruthy(one) { return alStr(xaAirVDstType(alHead(dsts))) }; return "" }()
		ng1 := func() any { if alTruthy(one) { return alPut(ngDef, d0, ins) }; return ngDef }()
		keepAcc := func() any {
			if alTruthy(chg) {
				return alCons(ins, acc)
			} else if alTruthy(subChg) {
				return alCons(ins, xaAirOptGvnPrefix(insts, 0, i, nil))
			} else {
				return nil
			}
		}()
		if (!(alTruthy(xaAirOptLDpNoncallNogcP(op, attrs)))) {
			return xaAirR2tInsts(
				insts,
				alWrap((i + 1)),
				n,
				blocks,
				nb,
				curB,
				blkidx,
				predsM,
				defM,
				map[any]any{},
				valtbl,
				bndM,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				subst,
				tmp,
				keepAcc,
				alOr(chg, func() any { return subChg }),
			)
		} else if (alTruthy(one) &&
			alEqual(op, "l.sar") &&
			alEqual(dty, "i64") &&
			(facts == nil) &&
			(attrs == nil)) {
			sr := xaAirR2tTrySar3Add(
				d0,
				dsts,
				xaAirInstSrc(ins),
				args,
				blocks,
				nb,
				curB,
				i,
				blkidx,
				predsM,
				defM,
				ngDef,
				valtbl,
				bndM,
				sar3Av,
				addkM,
				tmp,
			)
			if (!(sr == nil)) {
				pfx := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ngDef,
					valtbl,
					bndM,
					nth(2, sr),
					nth(3, sr),
					andM,
					trM,
					subst,
					nth(1, sr),
					xaAppendFast(nth(0, sr), pfx),
					true,
				)
			} else {
				s1 := func() any {
					if ((xaListLen(args) == 2) &&
						alEq(xaAirVOpTag(nth(0, args)), alSym("var")) &&
						alEqual(nth(1, args), []any{alSym("imm-i"), 3})) {
						return alPut(sar3Av, xaAirVOpArg1(nth(0, args)), d0)
					} else {
						return sar3Av
					}
				}()
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ng1,
					valtbl,
					bndM,
					s1,
					addkM,
					andM,
					trM,
					subst,
					tmp,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			}
		} else if ((alEqual(op, "l.loadx") || alEqual(op, "l.storex")) && (alLen(addkM) > 0)) {
			mf := xaAirR2tFoldMemx(ins, op, args, addkM)
			if (!(mf == nil)) {
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ng1,
					valtbl,
					bndM,
					sar3Av,
					addkM,
					andM,
					trM,
					subst,
					tmp,
					alCons(mf, func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()),
					true,
				)
			} else {
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ng1,
					valtbl,
					bndM,
					sar3Av,
					addkM,
					andM,
					trM,
					subst,
					tmp,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			}
		} else if (alTruthy(one) && alEqual(dty, "b1") && (alLen(sar3Av) > 0)) {
			cf := xaAirR2tTryCmpShl3(ins, op, args, ngDef, valtbl, bndM, sar3Av)
			if (!(cf == nil)) {
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ng1,
					valtbl,
					bndM,
					sar3Av,
					addkM,
					andM,
					trM,
					subst,
					tmp,
					alCons(cf, func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()),
					true,
				)
			} else {
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ng1,
					valtbl,
					bndM,
					sar3Av,
					addkM,
					andM,
					trM,
					subst,
					tmp,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			}
		} else if (alTruthy(one) &&
			(alEqual(op, "l.and") ||
				alEqual(op, "l.trunc") ||
				alEqual(op, "l.sext") ||
				alEqual(op, "l.zext"))) {
			nr := xaAirR2tTryNarrow(ins, op, args, dty, ngDef, valtbl, andM, trM)
			if (pairp(nr) && alEq(alHead(nr), alSym("sub"))) {
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ngDef,
					valtbl,
					bndM,
					sar3Av,
					addkM,
					andM,
					trM,
					alPut(subst, d0, []any{alSym("var"), alTail(nr)}),
					tmp,
					func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
					true,
				)
			} else if (pairp(nr) && alEq(alHead(nr), alSym("inst"))) {
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ng1,
					valtbl,
					bndM,
					sar3Av,
					addkM,
					andM,
					trM,
					subst,
					tmp,
					alCons(alTail(nr), func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()),
					true,
				)
			} else {
				and1 := func() any {
					if (alEqual(op, "l.and") &&
						alEqual(dty, "i64") &&
						(xaListLen(args) == 2) &&
						alEq(xaAirVOpTag(nth(0, args)), alSym("var")) &&
						alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
						alTruthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1, args))))) {
						return alPut(andM, d0, alCons(xaAirVOpArg1(nth(0, args)), xaAirVOpArg1(nth(1, args))))
					} else {
						return andM
					}
				}()
				tr1 := func() any {
					if (alEqual(op, "l.trunc") &&
						(xaListLen(args) == 2) &&
						alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
						alEqual(alStr(xaAirVOpType(nth(1, args), valtbl)), "i64") &&
						(xaAirOptKbWidth(dty) > 0)) {
						return alPut(trM, d0, alCons(xaAirOptKbWidth(dty), xaAirVOpArg1(nth(1, args))))
					} else {
						return trM
					}
				}()
				return xaAirR2tInsts(
					insts,
					alWrap((i + 1)),
					n,
					blocks,
					nb,
					curB,
					blkidx,
					predsM,
					defM,
					ng1,
					valtbl,
					bndM,
					sar3Av,
					addkM,
					and1,
					tr1,
					subst,
					tmp,
					keepAcc,
					alOr(chg, func() any { return subChg }),
				)
			}
		} else {
			ak1 := func() any {
				if (alTruthy(one) &&
					alEqual(dty, "i64") &&
					(facts == nil) &&
					(attrs == nil) &&
					(alEqual(op, "l.add") || alEqual(op, "l.sub")) &&
					(xaListLen(args) == 2)) {
					a0 := nth(0, args)
					a1 := nth(1, args)
					if (alEq(xaAirVOpTag(a0), alSym("var")) &&
						alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
						alTruthy(xaAirS3FixnumP(xaAirVOpArg1(a1)))) {
						return alPut(addkM, d0, alCons(xaAirVOpArg1(a0), func() any { if alEqual(op, "l.sub") { return (0 - xaAirVOpArg1(a1)) }; return xaAirVOpArg1(a1) }()))
					} else if (alEqual(op, "l.add") &&
						alEq(xaAirVOpTag(a1), alSym("var")) &&
						alEq(xaAirVOpTag(a0), alSym("imm-i")) &&
						alTruthy(xaAirS3FixnumP(xaAirVOpArg1(a0)))) {
						return alPut(addkM, d0, alCons(xaAirVOpArg1(a1), xaAirVOpArg1(a0)))
					} else {
						return addkM
					}
				} else {
					return addkM
				}
			}()
			return xaAirR2tInsts(
				insts,
				alWrap((i + 1)),
				n,
				blocks,
				nb,
				curB,
				blkidx,
				predsM,
				defM,
				ng1,
				valtbl,
				bndM,
				sar3Av,
				ak1,
				andM,
				trM,
				subst,
				tmp,
				keepAcc,
				alOr(chg, func() any { return subChg }),
			)
		}
	}
}

// Propagates `l.ult x pvec_len` bounds along a single-predecessor `br` true edge into `bnd-m`.
// local
func xaAirR2tEdgeBnd(pblk any, bnm any, defM any, plenM any, bndM any) any {
	tm := xaAirBlkTerm(pblk)
	if (!((!(tm == nil)) &&
		alEqual(alStr(xaAirTermOp(tm)), "br") &&
		(xaListLen(xaAirTermArgs(tm)) >= 3) &&
		alEq(xaAirVOpTag(nth(0, xaAirTermArgs(tm))), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, xaAirTermArgs(tm))), alSym("blk-ref")) &&
		alEqual(alStr(xaAirVOpArg1(nth(1, xaAirTermArgs(tm)))), bnm) &&
		(!(alEqual(alStr(xaAirVOpArg1(nth(2, xaAirTermArgs(tm)))), bnm))))) {
		return bndM
	} else {
		ci := alGet(defM, xaAirVOpArg1(nth(0, xaAirTermArgs(tm))))
		if ((!(ci == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirInstOp(ci)), "l.ult") &&
			(xaListLen(xaAirInstArgs(ci)) == 2) &&
			alEq(xaAirVOpTag(nth(0, xaAirInstArgs(ci))), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, xaAirInstArgs(ci))), alSym("var")) &&
			alHas(plenM, xaAirVOpArg1(nth(1, xaAirInstArgs(ci))))) {
			return alPut(bndM, xaAirVOpArg1(nth(0, xaAirInstArgs(ci))), true)
		} else {
			return bndM
		}
	}
}

// RPO walk for `xa-air-opt-r2-tvec-clean-fn` inheriting GC-free state only across single-pred non-loop non-cold edges.
// local
func xaAirR2tRpo(rpo any, blocks []any, blkidx any, predsM any, instTgts any, defM any, plenM any, valtbl any, exM any, subst any, tmp int64, edits any, chg any) any {
	if (rpo == nil) {
		return []any{edits, subst, chg}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		bat := xaAirBlkAttrs(blk)
		bnm := alStr(xaAirBlkName(blk))
		coldP := alOr(xaAirVHasAttrP(bat, "cold"), func() any { return xaAirVHasAttrP(bat, "pwf-cold") })
		ps := alGet(predsM, b)
		sp := func() any {
			if ((b > 0) &&
				(!alTruthy(coldP)) &&
				(!(alTruthy(xaAirVHasAttrP(bat, "handler")))) &&
				(!(alTruthy(xaAirVHasAttrP(bat, "loop-header")))) &&
				(!(alHas(instTgts, bnm))) &&
				pairp(ps) &&
				(alTail(ps) == nil)) {
				return alHead(ps)
			} else {
				return -1
			}
		}()
		pst := func() any { if (sp >= 0) { return alGet(exM, sp) }; return nil }()
		bnd0 := func() any { if (pst == nil) { return map[any]any{} }; return xaAirR2tEdgeBnd(alVecRef(blocks, sp), bnm, defM, plenM, nth(0, pst)) }()
		ng0 := func() any { if (pst == nil) { return map[any]any{} }; return nth(1, pst) }()
		sar0 := func() any { if (pst == nil) { return map[any]any{} }; return nth(2, pst) }()
		ak0 := func() any { if (pst == nil) { return map[any]any{} }; return nth(3, pst) }()
		and0 := func() any { if (pst == nil) { return map[any]any{} }; return nth(4, pst) }()
		tr0 := func() any { if (pst == nil) { return map[any]any{} }; return nth(5, pst) }()
		if alTruthy(coldP) {
			return xaAirR2tRpo(
				alTail(rpo),
				blocks,
				blkidx,
				predsM,
				instTgts,
				defM,
				plenM,
				valtbl,
				exM,
				subst,
				tmp,
				edits,
				chg,
			)
		} else {
			iv := xaAirBlkInsts(blk)
			r := xaAirR2tInsts(
				iv,
				0,
				alLen(iv),
				blocks,
				alLen(blocks),
				b,
				blkidx,
				predsM,
				defM,
				ng0,
				valtbl,
				bnd0,
				sar0,
				ak0,
				and0,
				tr0,
				subst,
				tmp,
				nil,
				nil,
			)
			tm0 := xaAirBlkTerm(blk)
			tm1 := func() any { if ((tm0 == nil) || (alLen(nth(6, r)) == 0)) { return tm0 }; return xaAirOptSubstTerm(tm0, nth(6, r)) }()
			bchg := alOr(nth(8, r), func() any { return (!(alEq(tm1, tm0))) })
			ed1 := func() any { if alTruthy(bchg) { return alPut(edits, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0, r), tm1, bat)) }; return edits }()
			ex1 := alPut(exM, b, []any{bnd0, nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(5, r)})
			return xaAirR2tRpo(
				alTail(rpo),
				blocks,
				blkidx,
				predsM,
				instTgts,
				defM,
				plenM,
				valtbl,
				ex1,
				nth(6, r),
				nth(7, r),
				ed1,
				alOr(chg, func() any { return bchg }),
			)
		}
	}
}

// General-purpose typed-vector / counted-loop AIR-L cleanup: `(x + 8*k) >> 3` folding into `l.loadx`/`l.storex`
// displacements, `(l.shl narrow 3)` vs `tag0` compare untagging, and redundant width-mask/ext-of-trunc elimination.
func xaAirOptR2TvecCleanFn(fn any) any {
	if ((!alTruthy(xaAirOptLoopEnabledP(fn))) ||
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "ffi-export"))) {
		return fn
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		if (nb == 0) {
			return fn
		} else {
			blkidx := xaAirFnBlkidx(fn)
			valtbl := xaAirFnValtbl(fn)
			pri := func() any { if (nb == 1) { return []any{map[any]any{}, []any{0}, alPut(map[any]any{}, 0, 0)} }; return xaAirOptBlksPri(blocks, blkidx) }()
			ps := xaAirR2tPrescan(blocks, 0, nb, valtbl, map[any]any{}, map[any]any{})
			instTgts := xaAirDbpInstTgtsBlks(blocks, 0, nb, map[any]any{})
			r := xaAirR2tRpo(
				nth(1, pri),
				blocks,
				blkidx,
				nth(0, pri),
				instTgts,
				alHead(ps),
				alTail(ps),
				valtbl,
				map[any]any{},
				map[any]any{},
				0,
				map[any]any{},
				nil,
			)
			if (!(alTruthy(nth(2, r)))) {
				return fn
			} else {
				sm := nth(1, r)
				if ((alLen(sm) > 0) && (!(alTruthy(xaAirR2uFactsCleanP(fn, blocks, sm))))) {
					return fn
				} else {
					b0 := xaAirOptHMergeBlks(blocks, 0, nb, nth(0, r), nil)
					b1 := func() any { if (alLen(sm) == 0) { return b0 }; return xaAirOptApplySubstBlks(b0, 0, nb, sm, nil) }()
					return xaAirOptDceFn(xaAirOptRebuildFnBi(fn, b1, blkidx))
				}
			}
		}
	}
}

// Build a valid verified AIR-L 2-load window fixture whose `b3` has a backedge from `b4` (`lh-attr` toggles `loop-header`).
// local
func xaAirOptR2StL2Src(lhAttr string) any {
	return alCat("(air-module r2_l2_back\n", "  (func l2_back ((m val ((kind u8-vec))) (x i64) (lim i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((m val ((kind u8-vec))) (x i64) (lim i64))\n", "      (= (ln i64) (l.load (type i64) m (i 3)))\n", "      (= (c1 b1) (l.ult x ln)) (br c1 (b2 x) (trapb)))\n", "    (block b2 ((p1 i64))\n", "      (= (ld1 i8) (l.loadx (type i8) m p1 (i 1) (i 11)))\n", "      (= (ex1 i64) (l.zext (type i64) ld1))\n", "      (= (x2 i64) (l.add x (i 1))) (= (c2 b1) (l.ult x2 ln)) (br c2 (b3 x2) (trapb)))\n", "    (block b3 ((p2 i64)) ", lhAttr, "\n", "      (= (ld2 i8) (l.loadx (type i8) m p2 (i 1) (i 11)))\n", "      (= (ex2 i64) (l.zext (type i64) ld2))\n", "      (= (sum i64) (l.add ex1 ex2)) (= (done b1) (l.ge sum lim)) (br done (exit sum) (b4)))\n", "    (block b4 () (= (nx i64) (l.and ex2 (i 7))) (jump (b3 nx)))\n", "    (block exit ((res i64)) (ret res))\n", "    (block trapb () (attrs cold) (trap (sym bounds)))))\n")
}

// Check that `xa-air-opt-r1-load2-win-fn` rejects a `b3` with a backedge and keeps `xa-air-verify-mod` clean.
// local
func xaAirOptR2StL2OkP(lhAttr string) any {
	p := xaAirParseStr(xaAirOptR2StL2Src(lhAttr))
	m0 := func() any { if alTruthy(xaAirErrP(p)) { return nil }; return alTail(p) }()
	v0 := func() any { if (m0 == nil) { return nil }; return xaAirVerifyMod(m0) }()
	f0 := func() any { if (m0 == nil) { return nil }; return alHead(xaAirModFuncs(m0)) }()
	f1 := func() any { if (f0 == nil) { return nil }; return xaAirOptR1Load2WinFn(f0) }()
	v1 := func() any { if (f1 == nil) { return nil }; return xaAirVerifyMod(xaAirMkMod("r2_l2_back", nil, []any{f1}, nil)) }()
	return ((!(v0 == nil)) &&
		(!(alHead(v0) == nil)) &&
		(!(v1 == nil)) &&
		(!(alHead(v1) == nil)) &&
		(alLen(xaAirFnBlocks(f1)) == alLen(xaAirFnBlocks(f0))))
}

// Check that `xa-air-opt-r3-sink-dom-fn` preserves leading `h.refine` pinned-op prefix when sinking into a block.
// local
func xaAirOptR2StR3sdOkP() any {
	s := alCat("(air-module r2_r3sd_pin\n", "  (func sink_pin ((v val) (x i64) (c b1)) -> (i64) (attrs (effects read) loop-opt)\n", "    (block entry ((v val) (x i64) (c b1))\n", "      (= (k i64) (l.add x (i 7))) (br c (hot) (cold)))\n", "    (block hot ()\n", "      (= (vr val) (h.refine v (fact (kind vec))))\n", "      (= (ln i64) (l.load (type i64) vr (i 3)))\n", "      (= (res i64) (l.add ln k)) (ret res))\n", "    (block cold () (ret (i 0)))))\n")
	p := xaAirParseStr(s)
	m0 := func() any { if alTruthy(xaAirErrP(p)) { return nil }; return alTail(p) }()
	v0 := func() any { if (m0 == nil) { return nil }; return xaAirVerifyMod(m0) }()
	f0 := func() any { if (m0 == nil) { return nil }; return alHead(xaAirModFuncs(m0)) }()
	f1 := func() any { if (f0 == nil) { return nil }; return xaAirOptR3SinkDomFn(f0) }()
	v1 := func() any { if (f1 == nil) { return nil }; return xaAirVerifyMod(xaAirMkMod("r2_r3sd_pin", nil, []any{f1}, nil)) }()
	return ((!(v0 == nil)) && (!(alHead(v0) == nil)) && (!(v1 == nil)) && (!(alHead(v1) == nil)))
}

// Soundness regressions: (1) SROA `l.shr` by 60/61/63 on non-negative fixnums folds to 0 without 61-bit wrap or div-by-zero,
// (2) R1-H `load2-win` rejects loop-header/backedge `B3` blocks so `B2` dominance of `nb3` stays intact, and
// (3) R3-W1B `sink-dom` inserts sunk defs after leading `h.refine` pinned ops instead of breaking the pinned prefix.
func xaAirOptR2Selftest() any {
	sroaUOk := ((xaAirSroaPow2(59, 1) == 576460752303423488) &&
		(xaAirSroaPow2(60, 1) == 1152921504606846976) &&
		(xaAirSroaPow2(61, 1) == 2305843009213693952) &&
		alEqual(xaAirSroaFoldI64(
			"l.shr",
			[]any{[]any{alSym("imm-i"), 1152921504606846975}, []any{alSym("imm-i"), 59}},
			map[any]any{},
		), 1) &&
		alEqual(xaAirSroaFoldI64(
			"l.shr",
			[]any{[]any{alSym("imm-i"), 104}, []any{alSym("imm-i"), 60}},
			map[any]any{},
		), 0) &&
		alEqual(xaAirSroaFoldI64(
			"l.shr",
			[]any{[]any{alSym("imm-i"), 1152921504606846975}, []any{alSym("imm-i"), 60}},
			map[any]any{},
		), 0) &&
		alEqual(xaAirSroaFoldI64(
			"l.shr",
			[]any{[]any{alSym("imm-i"), 1152921504606846975}, []any{alSym("imm-i"), 61}},
			map[any]any{},
		), 0) &&
		alEqual(xaAirSroaFoldI64(
			"l.shr",
			[]any{[]any{alSym("imm-i"), 1152921504606846975}, []any{alSym("imm-i"), 63}},
			map[any]any{},
		), 0))
	sSr := alCat("(air-module r2_sroa_shr\n", "  (func sroa_shr61 ((x val)) -> (i64) (attrs (effects read alloc) loop-opt)\n", "    (block entry ((x val))\n", "      (= (v val) (h.vec.new x))\n", "      (= (hdr i64) (l.load (type i64) v (i -5)))\n", "      (= (q60 i64) (l.shr hdr (i 60))) (= (q61 i64) (l.shr hdr (i 61)))\n", "      (= (c0 b1) (l.eq q60 (i 0))) (br c0 (ok) (bad)))\n", "    (block ok () (ret q61))\n", "    (block bad () (ret (i 99)))))\n")
	pSr := xaAirParseStr(sSr)
	mSr := func() any { if alTruthy(xaAirErrP(pSr)) { return nil }; return alTail(pSr) }()
	fSr := func() any { if (mSr == nil) { return nil }; return xaAirOptSroaFn(alHead(xaAirModFuncs(mSr))) }()
	vSr := func() any { if (fSr == nil) { return nil }; return xaAirVerifyMod(xaAirMkMod("r2_sroa_shr", nil, []any{fSr}, nil)) }()
	sroaOk := alAnd(sroaUOk, func() any { return ((!(vSr == nil)) && (!(alHead(vSr) == nil))) })
	l2LhOk := xaAirOptR2StL2OkP("(attrs loop-header)")
	l2BeOk := xaAirOptR2StL2OkP("")
	sdPinOk := xaAirOptR2StR3sdOkP()
	return xaAirOptLicmStFails(
		[]any{
			xaAirOptLicmStCheck(sroaOk, "sroa-shr60-shr61-no-wrap-div0"),
			xaAirOptLicmStCheck(l2LhOk, "r1-l2-reject-loop-header-b3"),
			xaAirOptLicmStCheck(l2BeOk, "r1-l2-reject-unmarked-backedge-b3"),
			xaAirOptLicmStCheck(sdPinOk, "r3-sink-dom-after-pinned-refine"),
		},
		nil,
	)
}

// Self-test guards for R2 typed-vec trunc width check and R3 dom-NCA sinking past pinned `h.refine` prefixes.
func xaAirOptR2StGuardsP() any {
	s1 := "(air-module r2_trm (func f ((x i8)) -> (i64) (attrs loop-opt) (block entry ((x i8)) (= (a i32) (l.zext (type i32) x)) (= (b i8) (l.trunc (type i8) a)) (= (c i64) (l.zext (type i64) b)) (ret c))))"
	p1 := xaAirParseStr(s1)
	f1 := func() any { if alTruthy(xaAirErrP(p1)) { return nil }; return xaAirOptR2TvecCleanFn(alHead(xaAirModFuncs(alTail(p1)))) }()
	v1 := func() any { if (f1 == nil) { return nil }; return xaAirVerifyMod(xaAirMkMod("r2_trm", nil, []any{f1}, nil)) }()
	s2 := alCat("(air-module r3_ref (func f ((c b1) (p val) (k i64)) -> (i64) (attrs loop-opt) ", "(block entry ((c b1) (p val) (k i64)) (= (s i64) (l.select c (i 8) (i 0))) (= (g b1) (l.eq k (i 0))) (br g t_blk f_blk)) ", "(block t_blk () (= (pr val) (h.refine p (fact fix))) (= (pb i64) (l.val.bits pr)) (= (r i64) (l.add pb s)) (ret r)) ", "(block f_blk () (ret (i 0)))))")
	p2 := xaAirParseStr(s2)
	f2 := func() any { if alTruthy(xaAirErrP(p2)) { return nil }; return xaAirOptR3SinkDomFn(alHead(xaAirModFuncs(alTail(p2)))) }()
	v2 := func() any { if (f2 == nil) { return nil }; return xaAirVerifyMod(xaAirMkMod("r3_ref", nil, []any{f2}, nil)) }()
	return ((!(v1 == nil)) && (!(alHead(v1) == nil)) && (!(v2 == nil)) && (!(alHead(v2) == nil)))
}

// If `av` is defined by `(l.fix.word (var w))` in a block dominating `b`, return `w`, else nil.
func xaAirUiv2FixwordSrc(av any, b int64, valtbl any, blocks any, idom any) any {
	st := xaAirOptLicmSite(av, valtbl, blocks)
	if ((st == nil) || (nth(1, st) == nil) || (!(alTruthy(xaAirVDomP(nth(0, st), b, idom))))) {
		return nil
	} else {
		ins := nth(1, st)
		as := xaAirInstArgs(ins)
		if (alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.fix.word") &&
			pairp(as) &&
			(alTail(as) == nil) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("var"))) {
			return xaAirVOpArg1(alHead(as))
		} else {
			return nil
		}
	}
}

// Find an existing `(= (dn i64) (l.sar (var bn) (i 3)))` in instruction vector `iv[i..n)`, else nil.
func xaAirUiv2FindSar3(iv []any, i int64, n int64, bn any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(iv, i)
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		if (alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.sar") &&
			pairp(ds) &&
			pairp(as) &&
			pairp(alTail(as)) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(as)), bn) &&
			alEq(xaAirVOpTag(alHead(alTail(as))), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(alHead(alTail(as))), 3)) {
			return xaAirVDstName(alHead(ds))
		} else {
			return xaAirUiv2FindSar3(iv, alWrap((i + 1)), n, bn)
		}
	}
}

