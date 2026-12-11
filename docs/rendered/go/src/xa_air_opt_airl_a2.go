// [Alien pure view (go) | 97 fns, 0 structs | 0 effectful]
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

// Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
// Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
func xaAirOptLConstAllocSize(ins any) any {
	op := xaAirInstOp(ins)
	if alEqual(func() any { if stringp(op) { return op }; return alStr(op) }(), "l.alloc") {
		args := xaAirInstArgs(ins)
		if (pairp(args) &&
			pairp(alTail(args)) &&
			alEq(xaAirVOpTag(nth(0, args)), alSym("imm-i")) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
			sz := xaAirVOpArg1(nth(0, args))
			if ((sz >= 8) && (sz <= xaAirYoungMax()) && (alMod(sz, 8) == 0)) {
				return sz
			} else {
				return -1
			}
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
func xaAirOptLCoalesceBarrierP(ins any) any {
	op := xaAirInstOp(ins)
	opstr := alStr(op)
	info := xaAirOpInfo(op)
	if (info == nil) {
		return true
	} else {
		flags := xaAirVOpFlags(info)
		eff := xaAirOptInstEffWithInfo(ins, info)
		return alOr(
			(!((eff & 508) == 0)),
			func() any {
				return alOr(
					(!((flags & 1001) == 0)),
					func() any {
						return alOr(
							xaAirVAnyCallOpP(opstr),
							func() any {
								return (alEqual(opstr, "h.mv.call") ||
									alEqual(opstr, "l.alloc") ||
									alEqual(opstr, "l.alloc.fill") ||
									alEqual(opstr, "l.store.wb") ||
									alEqual(opstr, "l.memcpy") ||
									alEqual(opstr, "l.memset") ||
									alEqual(opstr, "l.tc.store") ||
									alEqual(opstr, "l.sys") ||
									alEqual(opstr, "h.arena.enter") ||
									alEqual(opstr, "h.arena.exit") ||
									alEqual(opstr, "h.catch.enter") ||
									alEqual(opstr, "h.catch.exit") ||
									alEqual(opstr, "h.fuel"))
							},
						)
					},
				)
			},
		)
	}
}

// Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
func xaAirOptLStripBatchAttrs(attrs any) any {
	return xaAirOptAttrsDel(xaAirOptAttrsDel(attrs, "alloc-batch-total"), "alloc-batch-member")
}

// Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
func xaAirOptLClearBatchInst(ins any) any {
	if alEqual(alStr(xaAirInstOp(ins)), "l.alloc") {
		return xaAirMkInst(
			xaAirInstDsts(ins),
			xaAirInstOp(ins),
			xaAirInstArgs(ins),
			xaAirInstFacts(ins),
			xaAirInstSrc(ins),
			xaAirOptLStripBatchAttrs(xaAirInstAttrs(ins)),
		)
	} else {
		return ins
	}
}

// Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
func xaAirOptLMarkBatchInsts(insts any, i any, n any, batchMap any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := xaAirOptLClearBatchInst(alVecRef(insts, i))
		bval := alGet(batchMap, i)
		nins := func() any {
			if (bval == nil) {
				return ins
			} else {
				nattrs := func() any { if alEq(bval, alSym("member")) { return xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-member", true) }; return xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-total", bval) }()
				return xaAirMkInst(
					xaAirInstDsts(ins),
					xaAirInstOp(ins),
					xaAirInstArgs(ins),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					nattrs,
				)
			}
		}()
		return xaAirOptLMarkBatchInsts(insts, alWrap((i + 1)), n, batchMap, alCons(nins, acc))
	}
}

// Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
func xaAirOptLFlushBatch(leaderIdx any, members any, total any, batchMap any) any {
	if ((leaderIdx < 0) || (members == nil)) {
		return batchMap
	} else {
		return xaAirOptLFlushMembers(
			members,
			alPut(func() any { if (batchMap == nil) { return map[any]any{} }; return batchMap }(), leaderIdx, total),
		)
	}
}

// Marks every follower instruction index of a coalesced allocation batch as 'member.
func xaAirOptLFlushMembers(members any, batchMap any) any {
	if (members == nil) {
		return batchMap
	} else {
		return xaAirOptLFlushMembers(alTail(members), alPut(batchMap, alHead(members), alSym("member")))
	}
}

// Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
func xaAirOptLScanCoalesce(insts any, i any, n any, leaderIdx any, members any, total any, batchMap any) any {
	if (i >= n) {
		return xaAirOptLFlushBatch(leaderIdx, members, total, batchMap)
	} else {
		ins := alVecRef(insts, i)
		sz := xaAirOptLConstAllocSize(ins)
		if (sz > 0) {
			if ((leaderIdx >= 0) && ((total + sz) <= xaAirYoungMax())) {
				return xaAirOptLScanCoalesce(
					insts,
					alWrap((i + 1)),
					n,
					leaderIdx,
					alCons(i, members),
					(total + sz),
					batchMap,
				)
			} else {
				bm1 := xaAirOptLFlushBatch(leaderIdx, members, total, batchMap)
				return xaAirOptLScanCoalesce(insts, alWrap((i + 1)), n, i, nil, sz, bm1)
			}
		} else if ((leaderIdx >= 0) && alTruthy(xaAirOptLCoalesceBarrierP(ins))) {
			bm1 := xaAirOptLFlushBatch(leaderIdx, members, total, batchMap)
			return xaAirOptLScanCoalesce(insts, alWrap((i + 1)), n, -1, nil, 0, bm1)
		} else {
			return xaAirOptLScanCoalesce(insts, alWrap((i + 1)), n, leaderIdx, members, total, batchMap)
		}
	}
}

// Annotates coalesced allocation batches within a single basic block.
func xaAirOptLCoalesceBlk(blk any) any {
	insts := xaAirBlkInsts(blk)
	n := alLen(insts)
	if (n < 2) {
		return alCons(blk, nil)
	} else {
		bm := xaAirOptLScanCoalesce(insts, 0, n, -1, nil, 0, nil)
		if (bm == nil) {
			return alCons(blk, nil)
		} else {
			ninsts := xaAirOptLMarkBatchInsts(insts, 0, n, bm, nil)
			return alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				ninsts,
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), true)
		}
	}
}

// Runs allocation-coalescing batch annotation across every block in a block vector.
func xaAirOptLCoalesceBlks(blocks any, b any, nb any, acc any, changed any) any {
	if (b >= nb) {
		if (changed == nil) {
			return alCons(blocks, nil)
		} else {
			return alCons(xaAirListToVec(reverse(acc)), true)
		}
	} else {
		br := xaAirOptLCoalesceBlk(alVecRef(blocks, b))
		return xaAirOptLCoalesceBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			alCons(alHead(br), acc),
			alOr(changed, func() any { return alTail(br) }),
		)
	}
}

// Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
func xaAirOptLCoalesce(fn any) any {
	blocks := xaAirFnBlocks(fn)
	cr := xaAirOptLCoalesceBlks(blocks, 0, alLen(blocks), nil, nil)
	if (alTail(cr) == nil) {
		return fn
	} else {
		return xaAirMkFn(
			xaAirFnName(fn),
			xaAirFnParams(fn),
			xaAirFnRets(fn),
			xaAirFnEffects(fn),
			xaAirFnCaps(fn),
			alHead(cr),
			xaAirFnValtbl(fn),
			xaAirFnValord(fn),
			xaAirFnBlkidx(fn),
			xaAirFnAttrs(fn),
		)
	}
}

// L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
// Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
func xaAirOptLPassthruTarget(blk any) any {
	bparams := xaAirBlkParams(blk)
	binsts := xaAirBlkInsts(blk)
	if ((xaAirBlkId(blk) == 0) || pairp(bparams) || (!(alLen(binsts) == 0))) {
		return nil
	} else {
		term := xaAirBlkTerm(blk)
		battrs := xaAirBlkAttrs(blk)
		targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
		if ((!(term == nil)) &&
			alTruthy(func() any {
				top := xaAirTermOp(term)
				return alEqual(func() any { if stringp(top) { return top }; return alStr(top) }(), "jump")
			}()) &&
			pairp(targs) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "handler")))) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "loop-header"))))) {
			tgt := alHead(targs)
			if (alEq(xaAirVOpTag(tgt), alSym("blk-ref")) && (!(alEqual(xaAirVOpArg1(tgt), xaAirBlkName(blk))))) {
				return tgt
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Finds a branch-join shape and its required single-use names before scanning any uses.
func xaAirOptLCbrCandidate(blk any) any {
	bparams := xaAirBlkParams(blk)
	insts := xaAirBlkInsts(blk)
	if ((xaAirBlkId(blk) == 0) || (!pairp(bparams)) || pairp(alTail(bparams)) || (alLen(insts) > 2)) {
		return nil
	} else {
		bname := xaAirBlkName(blk)
		battrs := xaAirBlkAttrs(blk)
		term := xaAirBlkTerm(blk)
		if ((!(term == nil)) &&
			alTruthy(func() any {
				top := xaAirTermOp(term)
				return alEqual(func() any { if stringp(top) { return top }; return alStr(top) }(), "br")
			}()) &&
			pairp(xaAirTermArgs(term)) &&
			pairp(alTail(xaAirTermArgs(term))) &&
			pairp(alTail(alTail(xaAirTermArgs(term)))) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "handler")))) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "loop-header"))))) {
			targs := xaAirTermArgs(term)
			cOp := nth(0, targs)
			tRef := nth(1, targs)
			fRef := nth(2, targs)
			if (alEq(xaAirVOpTag(cOp), alSym("var")) &&
				alEq(xaAirVOpTag(tRef), alSym("blk-ref")) &&
				alEq(xaAirVOpTag(fRef), alSym("blk-ref")) &&
				(!(alEqual(xaAirVOpArg1(tRef), bname))) &&
				(!(alEqual(xaAirVOpArg1(fRef), bname)))) {
				p := xaAirVParamName(alHead(bparams))
				pty := alStr(xaAirVParamType(alHead(bparams)))
				cname := xaAirVOpArg1(cOp)
				ni := alLen(insts)
				if ((ni == 0) && alEqual(pty, "b1") && alEqual(cname, p)) {
					return alCons([]any{alSym("b1-direct"), tRef, fRef}, []any{p})
				} else if ((ni == 2) && alEqual(pty, "val")) {
					i0 := alVecRef(insts, 0)
					i1 := alVecRef(insts, 1)
					d0s := xaAirInstDsts(i0)
					d1s := xaAirInstDsts(i1)
					if (alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") &&
						pairp(d0s) &&
						(alTail(d0s) == nil) &&
						alEqual(alStr(xaAirVDstType(alHead(d0s))), "i64") &&
						alEqual(xaAirInstArgs(i0), []any{[]any{alSym("var"), p}}) &&
						pairp(d1s) &&
						(alTail(d1s) == nil) &&
						alEqual(xaAirVDstName(alHead(d1s)), cname)) {
						v1 := xaAirVDstName(alHead(d0s))
						op1 := alStr(xaAirInstOp(i1))
						eq7v := xaAirOptMatchEq7Var(op1, xaAirInstArgs(i1))
						if alEqual(eq7v, v1) {
							return alCons([]any{
								func() any { if alEqual(op1, "l.eq") { return alSym("val-is-nil") }; return alSym("val-not-nil") }(),
								tRef,
								fRef,
							}, []any{p, v1, cname})
						} else {
							return nil
						}
					} else {
						return nil
					}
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
}

// Tests only the SSA names whose single-use status matters for a threading candidate.
func xaAirOptLCbrSingleUsesP(names any, usesM any) any {
	return alOr(
		(names == nil),
		func() any {
			return alAnd(
				alEqual(alGet(usesM, alHead(names)), 1),
				func() any {
					return xaAirOptLCbrSingleUsesP(alTail(names), usesM)
				},
			)
		},
	)
}

// Shares a whole-function use count lazily across the structurally eligible branch joins.
func xaAirOptLBuildPtCbrMaps(blocks any, b any, nb any, usesM any, ptM any, cbrM any) any {
	if (b >= nb) {
		return alCons(ptM, cbrM)
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		pt := xaAirOptLPassthruTarget(blk)
		npt := func() any { if (pt == nil) { return ptM }; return alPut(ptM, bname, pt) }()
		cand := func() any { if (pt == nil) { return xaAirOptLCbrCandidate(blk) }; return nil }()
		nu := func() any { if ((!(cand == nil)) && (usesM == nil)) { return xaAirOptCountUsesBlks(blocks, 0, nb, map[any]any{}) }; return usesM }()
		ncbr := func() any { if ((!(cand == nil)) && alTruthy(xaAirOptLCbrSingleUsesP(alTail(cand), nu))) { return alPut(cbrM, bname, alHead(cand)) }; return cbrM }()
		return xaAirOptLBuildPtCbrMaps(blocks, alWrap((b + 1)), nb, nu, npt, ncbr)
	}
}

// First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
// `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
// Returns `(pt-m cands-rev want nw)`.
func xaAirOptLPtCbrScan(blocks any, b any, nb any, ptM any, cands any, want any, nw int64) any {
	if (b >= nb) {
		return []any{ptM, cands, want, nw}
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		pt := xaAirOptLPassthruTarget(blk)
		cand := func() any { if (pt == nil) { return xaAirOptLCbrCandidate(blk) }; return nil }()
		if (!(pt == nil)) {
			return xaAirOptLPtCbrScan(blocks, alWrap((b + 1)), nb, alPut(ptM, bname, pt), cands, want, nw)
		} else if (cand == nil) {
			return xaAirOptLPtCbrScan(blocks, alWrap((b + 1)), nb, ptM, cands, want, nw)
		} else {
			wr := xaAirOptLCbrWantNames(alTail(cand), want, nw)
			return xaAirOptLPtCbrScan(
				blocks,
				alWrap((b + 1)),
				nb,
				ptM,
				alCons(alCons(bname, cand), cands),
				alHead(wr),
				alTail(wr),
			)
		}
	}
}

// Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
func xaAirOptLCbrWantNames(names any, want any, nw int64) any {
	if (names == nil) {
		return alCons(want, nw)
	} else if alHas(want, alHead(names)) {
		return xaAirOptLCbrWantNames(alTail(names), want, nw)
	} else {
		return xaAirOptLCbrWantNames(alTail(names), alPut(want, alHead(names), nw), alWrap((nw + 1)))
	}
}

// Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
// xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirOptLCbrCountOps(wl any, want any, cnt []int64) []int64 {
	if (wl == nil) {
		return cnt
	} else {
		op := alHead(wl)
		rem := alTail(wl)
		if (!pairp(op)) {
			return xaAirOptLCbrCountOps(rem, want, cnt)
		} else {
			tag := alHead(op)
			if alEq(tag, alSym("var")) {
				k := alGet(want, alHead(alTail(op)))
				if (k == nil) {
					return xaAirOptLCbrCountOps(rem, want, cnt)
				} else {
					return xaAirOptLCbrCountOps(rem, want, i64VecSet(cnt, k, alWrap((alVecRef(cnt, k) + 1))))
				}
			} else if alEq(tag, alSym("blk-ref")) {
				args := nth(2, op)
				return xaAirOptLCbrCountOps(
					func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
					want,
					cnt,
				)
			} else if alEq(tag, alSym("sw-arm")) {
				bref := nth(2, op)
				if (pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))) {
					args := nth(2, bref)
					return xaAirOptLCbrCountOps(
						func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
						want,
						cnt,
					)
				} else {
					return xaAirOptLCbrCountOps(rem, want, cnt)
				}
			} else {
				return xaAirOptLCbrCountOps(rem, want, cnt)
			}
		}
	}
}

// Counts wanted-name uses over one block's instruction arguments.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirOptLCbrCountInsts(insts any, i int64, n int64, want any, cnt []int64) []int64 {
	if (i >= n) {
		return cnt
	} else {
		return xaAirOptLCbrCountInsts(
			insts,
			alWrap((i + 1)),
			n,
			want,
			xaAirOptLCbrCountOps(xaAirInstArgs(alVecRef(insts, i)), want, cnt),
		)
	}
}

// Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirOptLCbrCountBlks(blocks any, b int64, nb int64, want any, cnt []int64) []int64 {
	if (b >= nb) {
		return cnt
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		return xaAirOptLCbrCountBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			want,
			xaAirOptLCbrCountOps(
				func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }(),
				want,
				xaAirOptLCbrCountInsts(insts, 0, alLen(insts), want, cnt),
			),
		)
	}
}

// True when every name of a candidate has exactly one use in the counter slots.
func xaAirOptLCbrSingleSlotsP(names any, want any, cnt any) any {
	return alOr(
		(names == nil),
		func() any {
			return alAnd(
				(alVecRef(cnt, alGet(want, alHead(names))) == 1),
				func() any {
					return xaAirOptLCbrSingleSlotsP(alTail(names), want, cnt)
				},
			)
		},
	)
}

// Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
func xaAirOptLCbrCollect(candsRev any, want any, cnt any, cbrM any) any {
	if (candsRev == nil) {
		return cbrM
	} else {
		c := alHead(candsRev)
		return xaAirOptLCbrCollect(
			alTail(candsRev),
			want,
			cnt,
			func() any { if alTruthy(xaAirOptLCbrSingleSlotsP(alTail(alTail(c)), want, cnt)) { return alPut(cbrM, alHead(c), alHead(alTail(c))) }; return cbrM }(),
		)
	}
}

// Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
// only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
func xaAirOptLPtCbrMaps(blocks any, nb int64) any {
	sc := xaAirOptLPtCbrScan(blocks, 0, nb, map[any]any{}, nil, map[any]any{}, 0)
	cands := nth(1, sc)
	nw := nth(3, sc)
	if (cands == nil) {
		return alCons(nth(0, sc), map[any]any{})
	} else if (nw > xaAirOptDenseCap()) {
		return xaAirOptLBuildPtCbrMaps(blocks, 0, nb, nil, map[any]any{}, map[any]any{})
	} else {
		cnt := xaAirOptLCbrCountBlks(
			blocks,
			0,
			nb,
			nth(2, sc),
			i64VecMake(func() any { if (nw == 0) { return 1 }; return nw }(), 0),
		)
		return alCons(nth(0, sc), xaAirOptLCbrCollect(cands, nth(2, sc), cnt, map[any]any{}))
	}
}

// Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
func xaAirOptLScanPredSelects(insts any, i any, n any, defM any, selM any, argOp any) any {
	if (i >= n) {
		kind := xaAirOptValKind(argOp, defM)
		if alEq(kind, alSym("k-nil")) {
			return alSym("nil-val")
		} else if alEq(kind, alSym("k-non-nil")) {
			return alSym("non-nil-val")
		} else {
			return alGet(selM, xaAirVOpArg1(argOp))
		}
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		if (!stringp(d0)) {
			return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, selM, argOp)
		} else if (alEqual(opstr, "h.const") && pairp(args)) {
			atag := xaAirVOpTag(nth(0, args))
			if alEq(atag, alSym("imm-nil")) {
				return xaAirOptLScanPredSelects(
					insts,
					alWrap((i + 1)),
					n,
					alPut(defM, d0, []any{alSym("const-nil")}),
					selM,
					argOp,
				)
			} else if (alEq(atag, alSym("imm-t")) ||
				alEq(atag, alSym("imm-sym")) ||
				alEq(atag, alSym("imm-i")) ||
				alEq(atag, alSym("imm-f")) ||
				alEq(atag, alSym("imm-str")) ||
				alEq(atag, alSym("imm-data"))) {
				return xaAirOptLScanPredSelects(
					insts,
					alWrap((i + 1)),
					n,
					alPut(defM, d0, []any{alSym("const-non-nil")}),
					selM,
					argOp,
				)
			} else {
				return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, selM, argOp)
			}
		} else if alEqual(opstr, "l.tag") {
			return xaAirOptLScanPredSelects(
				insts,
				alWrap((i + 1)),
				n,
				alPut(defM, d0, []any{alSym("const-non-nil")}),
				selM,
				argOp,
			)
		} else if (alEqual(opstr, "l.select") &&
			pairp(args) &&
			pairp(alTail(args)) &&
			pairp(alTail(alTail(args)))) {
			cOp := nth(0, args)
			tk := xaAirOptValKind(nth(1, args), defM)
			fk := xaAirOptValKind(nth(2, args), defM)
			nsel := func() any { if (alEq(xaAirVOpTag(cOp), alSym("var")) && (!(tk == nil)) && (!(fk == nil)) && (!(alEq(tk, fk)))) { return alPut(selM, d0, []any{cOp, alEq(tk, alSym("k-non-nil"))}) }; return selM }()
			return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, nsel, argOp)
		} else {
			return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, selM, argOp)
		}
	}
}

// Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
func xaAirOptLResolveBlkref(bref any, ptM any, visited any, steps any) any {
	if ((steps >= 32) || (!(pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))))) {
		return bref
	} else {
		bname := nth(1, bref)
		bargs := nth(2, bref)
		if ((!(bargs == nil)) || alHas(visited, bname)) {
			return bref
		} else {
			tgt := alGet(ptM, bname)
			if (tgt == nil) {
				return bref
			} else {
				return xaAirOptLResolveBlkref(tgt, ptM, alPut(visited, bname, true), alWrap((steps + 1)))
			}
		}
	}
}

// Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
func xaAirOptLThreadOp(opnd any, ptM any) any {
	if (!pairp(opnd)) {
		return alCons(opnd, nil)
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("blk-ref")) {
			res := xaAirOptLResolveBlkref(opnd, ptM, map[any]any{}, 0)
			return alCons(res, (!(alEq(res, opnd))))
		} else if alEq(tag, alSym("sw-arm")) {
			bref := nth(2, opnd)
			res := xaAirOptLResolveBlkref(bref, ptM, map[any]any{}, 0)
			if alEq(res, bref) {
				return alCons(opnd, nil)
			} else {
				return alCons([]any{alSym("sw-arm"), nth(1, opnd), res}, true)
			}
		} else {
			return alCons(opnd, nil)
		}
	}
}

// Threads passthrough targets across an operand list for terminators or h.case instructions.
func xaAirOptLThreadOps(ops any, ptM any, acc any, chg any) any {
	if (ops == nil) {
		return alCons(reverse(acc), chg)
	} else {
		r := xaAirOptLThreadOp(alHead(ops), ptM)
		return xaAirOptLThreadOps(
			alTail(ops),
			ptM,
			alCons(alHead(r), acc),
			alOr(chg, func() any { return alTail(r) }),
		)
	}
}

// Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
func xaAirOptLThreadBrArm(bref any, cname any, truthP any, ptM any, cbrM any) any {
	if (!(alEq(xaAirVOpTag(bref), alSym("blk-ref")))) {
		return alCons(bref, nil)
	} else {
		bname := xaAirVOpArg1(bref)
		bargs := xaAirVOpArg2(bref)
		if (pairp(bargs) &&
			(alTail(bargs) == nil) &&
			alEq(xaAirVOpTag(alHead(bargs)), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(bargs)), cname)) {
			cbr := alGet(cbrM, bname)
			if ((!(cbr == nil)) && alEq(nth(0, cbr), alSym("b1-direct"))) {
				raw := func() any { if alTruthy(truthP) { return nth(1, cbr) }; return nth(2, cbr) }()
				res := func() any { if (alLen(ptM) == 0) { return raw }; return xaAirOptLResolveBlkref(raw, ptM, map[any]any{}, 0) }()
				return alCons(res, true)
			} else {
				return alCons(bref, nil)
			}
		} else {
			return alCons(bref, nil)
		}
	}
}

// Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
func xaAirOptLThreadCbrTerm(term any, insts any, ptM any, cbrM any) any {
	if ((term == nil) || (alLen(cbrM) == 0)) {
		return alCons(term, nil)
	} else {
		top := alStr(xaAirTermOp(term))
		targs := xaAirTermArgs(term)
		if (alEqual(top, "br") &&
			pairp(targs) &&
			pairp(alTail(targs)) &&
			pairp(alTail(alTail(targs))) &&
			alEq(xaAirVOpTag(nth(0, targs)), alSym("var"))) {
			cname := xaAirVOpArg1(nth(0, targs))
			tr := xaAirOptLThreadBrArm(nth(1, targs), cname, true, ptM, cbrM)
			fr := xaAirOptLThreadBrArm(nth(2, targs), cname, nil, ptM, cbrM)
			if (alTruthy(alTail(tr)) || alTruthy(alTail(fr))) {
				return alCons(xaAirMkTerm(
					"br",
					[]any{nth(0, targs), alHead(tr), alHead(fr)},
					xaAirTermSrc(term),
					xaAirTermAttrs(term),
				), true)
			} else {
				return alCons(term, nil)
			}
		} else if (!(alEqual(top, "jump") &&
			pairp(targs) &&
			(alTail(targs) == nil) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref")))) {
			return alCons(term, nil)
		} else {
			bref := alHead(targs)
			bname := xaAirVOpArg1(bref)
			bargs := xaAirVOpArg2(bref)
			cbr := func() any { if (pairp(bargs) && (alTail(bargs) == nil)) { return alGet(cbrM, bname) }; return nil }()
			if (cbr == nil) {
				return alCons(term, nil)
			} else {
				argOp := alHead(bargs)
				ckind := nth(0, cbr)
				tRef0 := nth(1, cbr)
				fRef0 := nth(2, cbr)
				tRef := func() any { if (alLen(ptM) == 0) { return tRef0 }; return xaAirOptLResolveBlkref(tRef0, ptM, map[any]any{}, 0) }()
				fRef := func() any { if (alLen(ptM) == 0) { return fRef0 }; return xaAirOptLResolveBlkref(fRef0, ptM, map[any]any{}, 0) }()
				if (!(alEq(xaAirVOpTag(argOp), alSym("var")))) {
					return alCons(term, nil)
				} else if alEq(ckind, alSym("b1-direct")) {
					return alCons(xaAirMkTerm("br", []any{argOp, tRef, fRef}, xaAirTermSrc(term), xaAirTermAttrs(term)), true)
				} else {
					si := xaAirOptLScanPredSelects(insts, 0, alLen(insts), map[any]any{}, map[any]any{}, argOp)
					wantNonNilForT := alEq(ckind, alSym("val-not-nil"))
					if (si == nil) {
						return alCons(term, nil)
					} else if (alEq(si, alSym("nil-val")) || alEq(si, alSym("non-nil-val"))) {
						target := func() any { if alEq(alEq(si, alSym("non-nil-val")), wantNonNilForT) { return tRef }; return fRef }()
						return alCons(xaAirMkTerm("jump", []any{target}, xaAirTermSrc(term), xaAirTermAttrs(term)), true)
					} else {
						flagOp := nth(0, si)
						flagToT := alEq(nth(1, si), wantNonNilForT)
						return alCons(xaAirMkTerm(
							"br",
							[]any{
								flagOp,
								func() any { if alTruthy(flagToT) { return tRef }; return fRef }(),
								func() any { if alTruthy(flagToT) { return fRef }; return tRef }(),
							},
							xaAirTermSrc(term),
							xaAirTermAttrs(term),
						), true)
					}
				}
			}
		}
	}
}

// Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
func xaAirOptLThreadTerm(term any, insts any, ptM any, cbrM any) any {
	if (term == nil) {
		return alCons(nil, nil)
	} else {
		cr := xaAirOptLThreadCbrTerm(term, insts, ptM, cbrM)
		t1 := alHead(cr)
		cchg := alTail(cr)
		if (!(cchg == nil)) {
			return alCons(xaAirOptCollapseSameBr(t1), true)
		} else {
			opstr := alStr(xaAirTermOp(t1))
			if ((alLen(ptM) > 0) &&
				(alEqual(opstr, "jump") || alEqual(opstr, "br") || alEqual(opstr, "switch"))) {
				r := xaAirOptLThreadOps(xaAirTermArgs(t1), ptM, nil, nil)
				if (alTail(r) == nil) {
					return alCons(t1, nil)
				} else {
					nt := xaAirMkTerm(xaAirTermOp(t1), alHead(r), xaAirTermSrc(t1), xaAirTermAttrs(t1))
					return alCons(func() any { if alEqual(opstr, "br") { return xaAirOptCollapseSameBr(nt) }; return nt }(), true)
				}
			} else {
				return alCons(t1, nil)
			}
		}
	}
}

// Threads passthrough block references embedded inside h.case instructions within a block.
func xaAirOptLThreadInsts(insts any, i any, n any, ptM any, acc any, chg any) any {
	if ((i >= n) || (alLen(ptM) == 0)) {
		if ((chg == nil) || (alLen(ptM) == 0)) {
			return alCons(insts, nil)
		} else {
			return alCons(xaAirListToVec(reverse(acc)), chg)
		}
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		ir := func() any {
			if (alEqual(op, "h.case") || alEq(op, alSym("h.case"))) {
				r := xaAirOptLThreadOps(xaAirInstArgs(ins), ptM, nil, nil)
				if (alTail(r) == nil) {
					return alCons(ins, nil)
				} else {
					return alCons(xaAirMkInst(
						xaAirInstDsts(ins),
						op,
						alHead(r),
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						xaAirInstAttrs(ins),
					), true)
				}
			} else {
				return alCons(ins, nil)
			}
		}()
		return xaAirOptLThreadInsts(
			insts,
			alWrap((i + 1)),
			n,
			ptM,
			alCons(alHead(ir), acc),
			alOr(chg, func() any { return alTail(ir) }),
		)
	}
}

// Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
func xaAirOptLThreadBlksOpt(blocks any, b any, nb any, ptM any, cbrM any, scanInstsP any, acc any, chg any) any {
	if (b >= nb) {
		return alCons(xaAirListToVec(reverse(acc)), chg)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ir := func() any { if alTruthy(scanInstsP) { return xaAirOptLThreadInsts(insts, 0, alLen(insts), ptM, nil, nil) }; return alCons(insts, nil) }()
		tr := xaAirOptLThreadTerm(xaAirBlkTerm(blk), insts, ptM, cbrM)
		bchg := alOr(alTail(ir), func() any { return alTail(tr) })
		nblk := func() any {
			if (bchg == nil) {
				return blk
			} else {
				return xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					alHead(ir),
					alHead(tr),
					xaAirBlkAttrs(blk),
				)
			}
		}()
		return xaAirOptLThreadBlksOpt(
			blocks,
			alWrap((b + 1)),
			nb,
			ptM,
			cbrM,
			scanInstsP,
			alCons(nblk, acc),
			alOr(chg, func() any { return bchg }),
		)
	}
}

// Applies instruction and terminator jump threading across every block in a function.
func xaAirOptLThreadBlks(blocks any, b any, nb any, ptM any, cbrM any, acc any, chg any) any {
	return xaAirOptLThreadBlksOpt(blocks, b, nb, ptM, cbrM, true, acc, chg)
}

// Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
func xaAirOptLJumpThreadCoreOpt(blocks any, scanInstsP any) any {
	nb := alLen(blocks)
	maps := xaAirOptLPtCbrMaps(blocks, nb)
	ptM := alHead(maps)
	cbrM := alTail(maps)
	if ((alLen(ptM) == 0) && (alLen(cbrM) == 0)) {
		return alCons(blocks, nil)
	} else {
		return xaAirOptLThreadBlksOpt(blocks, 0, nb, ptM, cbrM, scanInstsP, nil, nil)
	}
}

// Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
func xaAirOptLJumpThreadCore(blocks any) any {
	return xaAirOptLJumpThreadCoreOpt(blocks, true)
}

// Standalone AIR-L jump-threading pass on a function.
func xaAirOptLJumpThread(fn any) any {
	tr := xaAirOptLJumpThreadCore(xaAirFnBlocks(fn))
	if (alTail(tr) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, alHead(tr))
	}
}

// Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
func xaAirOptLCfgDce(fn any) any {
	blocks0 := xaAirFnBlocks(fn)
	blkidx0 := xaAirFnBlkidx(fn)
	tr := xaAirOptLJumpThreadCore(blocks0)
	pr := xaAirOptPruneUnreachableCore(alHead(tr), blkidx0)
	dr := xaAirOptDceCore(nth(0, pr), nth(1, pr))
	if (alTruthy(alTail(tr)) || alTruthy(nth(2, pr)) || alTruthy(alTail(dr))) {
		return xaAirOptRebuildFn(fn, alHead(dr))
	} else {
		return fn
	}
}

// True for FFI runtime calls that enforce the Tier-1 `sandbox == 2` trap on entry and never mutate TC[sandbox].
func xaAirOptLSbposRtGatedP(rtn any) any {
	return (alEqual(rtn, "rt_ffi_find_json_special") ||
		alEqual(rtn, "rt_ffi_skip_json_ws") ||
		alEqual(rtn, "rt_ffi_span_eq") ||
		alEqual(rtn, "rt_ffi_memeq") ||
		alEqual(rtn, "rt_ffi_copy_at") ||
		alEqual(rtn, "rt_ffi_memcpy") ||
		alEqual(rtn, "rt_ffi_memset") ||
		alEqual(rtn, "rt_ffi_read_u8") ||
		alEqual(rtn, "rt_ffi_write_u8") ||
		alEqual(rtn, "rt_ffi_read_i64") ||
		alEqual(rtn, "rt_ffi_read_i64_fx") ||
		alEqual(rtn, "rt_ffi_write_i64") ||
		alEqual(rtn, "rt_ffi_read_i32") ||
		alEqual(rtn, "rt_ffi_read_u32") ||
		alEqual(rtn, "rt_ffi_write_i32") ||
		alEqual(rtn, "rt_ffi_read_u32_be") ||
		alEqual(rtn, "rt_ffi_write_u32_be") ||
		alEqual(rtn, "rt_ffi_read_u64_be") ||
		alEqual(rtn, "rt_ffi_write_u64_be") ||
		alEqual(rtn, "rt_ffi_read_f64") ||
		alEqual(rtn, "rt_ffi_write_f64") ||
		alEqual(rtn, "rt_ffi_read_f32") ||
		alEqual(rtn, "rt_ffi_write_f32") ||
		alEqual(rtn, "rt_ffi_f64_dot_ptr_u") ||
		alEqual(rtn, "rt_ffi_parse_f64_to") ||
		alEqual(rtn, "rt_ffi_scan_copy_json_str") ||
		alEqual(rtn, "rt_ffi_parse_i64_to") ||
		alEqual(rtn, "rt_ffi_read_leb128_to") ||
		alEqual(rtn, "rt_ffi_read_zigzag_to") ||
		alEqual(rtn, "rt_ffi_read_zigzag_array") ||
		alEqual(rtn, "rt_ffi_write_leb128") ||
		alEqual(rtn, "rt_ffi_write_zigzag") ||
		alEqual(rtn, "rt_ffi_write_zigzag_from") ||
		alEqual(rtn, "rt_ffi_write_zigzag_array") ||
		alEqual(rtn, "rt_ffi_write_bytes") ||
		alEqual(rtn, "rt_ffi_write_i64_dec"))
}

// True for verified call.rt targets that cannot mutate TC[sandbox] (Tier-1 FFI, read-only scan/string, pure numeric).
func xaAirOptLSbposRtPureP(rtn any) any {
	return alOr(
		xaAirOptLSbposRtGatedP(rtn),
		func() any {
			return (alEqual(rtn, "rt_b_bytes_find_json_special") ||
				alEqual(rtn, "rt_b_bytes_skip_json_ws") ||
				alEqual(rtn, "rt_b_bytes_find_byte") ||
				alEqual(rtn, "rt_b_bytes_find_byte_in") ||
				alEqual(rtn, "rt_b_bytes_find_html_special") ||
				alEqual(rtn, "rt_b_bytes_u32_at") ||
				alEqual(rtn, "rt_b_string_eq_at") ||
				alEqual(rtn, "rt_b_char_code_at") ||
				alEqual(rtn, "rt_add2") ||
				alEqual(rtn, "rt_sub2") ||
				alEqual(rtn, "rt_mul2") ||
				alEqual(rtn, "rt_add2_fold") ||
				alEqual(rtn, "rt_sub2_fold") ||
				alEqual(rtn, "rt_mul2_fold") ||
				alEqual(rtn, "rt_b_lt") ||
				alEqual(rtn, "rt_b_le") ||
				alEqual(rtn, "rt_b_gt") ||
				alEqual(rtn, "rt_b_ge") ||
				alEqual(rtn, "rt_b_eq") ||
				alEqual(rtn, "rt_f64_unbox"))
		},
	)
}

// Allowlist of non-call AIR-L/AIR-H instructions that cannot mutate TC[sandbox] (all stores/calls clear by default).
func xaAirOptLSbposSafeOpP(op any) any {
	if (alLen(op) < 3) {
		return nil
	} else {
		c0 := alAt(op, 0)
		c2 := alAt(op, 2)
		if (c0 == 104) {
			return (alEqual(op, "h.const") ||
				alEqual(op, "h.refine") ||
				alEqual(op, "h.check") ||
				alEqual(op, "h.is") ||
				alEqual(op, "h.copy"))
		} else if (!(c0 == 108)) {
			return nil
		} else if (c2 == 97) {
			return (alEqual(op, "l.add") || alEqual(op, "l.add.ovf") || alEqual(op, "l.and"))
		} else if (c2 == 98) {
			return (alEqual(op, "l.bits.f64") || alEqual(op, "l.bitcast") || alEqual(op, "l.bswap"))
		} else if (c2 == 99) {
			return (alEqual(op, "l.copy") ||
				alEqual(op, "l.clz") ||
				alEqual(op, "l.ctz") ||
				alEqual(op, "l.cvt.f64.f32") ||
				alEqual(op, "l.cvt.f32.f64") ||
				alEqual(op, "l.cvt.f64.i64") ||
				alEqual(op, "l.cvt.i64.f64"))
		} else if (c2 == 101) {
			return alEqual(op, "l.eq")
		} else if (c2 == 102) {
			return (alEqual(op, "l.fix.word") ||
				alEqual(op, "l.fadd") ||
				alEqual(op, "l.fsub") ||
				alEqual(op, "l.fmul") ||
				alEqual(op, "l.fdiv") ||
				alEqual(op, "l.feq") ||
				alEqual(op, "l.flt") ||
				alEqual(op, "l.fle") ||
				alEqual(op, "l.fgt") ||
				alEqual(op, "l.fge") ||
				alEqual(op, "l.fne") ||
				alEqual(op, "l.f64.to.i64") ||
				alEqual(op, "l.f64.bits") ||
				alEqual(op, "l.fmin") ||
				alEqual(op, "l.fmax") ||
				alEqual(op, "l.fcmp") ||
				alEqual(op, "l.fsqrt") ||
				alEqual(op, "l.fma") ||
				alEqual(op, "l.fmsub"))
		} else if (c2 == 103) {
			return (alEqual(op, "l.gt") || alEqual(op, "l.ge"))
		} else if (c2 == 105) {
			return (alEqual(op, "l.i64.to.ptr") || alEqual(op, "l.i64.to.f64"))
		} else if (c2 == 108) {
			return (alEqual(op, "l.load") ||
				alEqual(op, "l.loadx") ||
				alEqual(op, "l.load.imm") ||
				alEqual(op, "l.lt") ||
				alEqual(op, "l.le"))
		} else if (c2 == 109) {
			return (alEqual(op, "l.mul") || alEqual(op, "l.mul.ovf") || alEqual(op, "l.memcpy"))
		} else if (c2 == 110) {
			return (alEqual(op, "l.ne") || alEqual(op, "l.neg") || alEqual(op, "l.not") || alEqual(op, "l.nop"))
		} else if (c2 == 111) {
			return alEqual(op, "l.or")
		} else if (c2 == 112) {
			return (alEqual(op, "l.ptr.to.i64") || alEqual(op, "l.popcnt"))
		} else if (c2 == 115) {
			return (alEqual(op, "l.sub") ||
				alEqual(op, "l.sub.ovf") ||
				alEqual(op, "l.shl") ||
				alEqual(op, "l.shr") ||
				alEqual(op, "l.sar") ||
				alEqual(op, "l.select") ||
				alEqual(op, "l.sext") ||
				alEqual(op, "l.store") ||
				alEqual(op, "l.storex"))
		} else if (c2 == 116) {
			return (alEqual(op, "l.tag") || alEqual(op, "l.tc.load") || alEqual(op, "l.trunc"))
		} else if (c2 == 117) {
			return (alEqual(op, "l.untag") ||
				alEqual(op, "l.ult") ||
				alEqual(op, "l.ule") ||
				alEqual(op, "l.ugt") ||
				alEqual(op, "l.uge"))
		} else if (c2 == 118) {
			return alEqual(op, "l.val.bits")
		} else if (c2 == 120) {
			return alEqual(op, "l.xor")
		} else if (c2 == 122) {
			return alEqual(op, "l.zext")
		} else {
			return nil
		}
	}
}

// True when an instruction is a canonical unindexed `(l.tc.load (type i64) (sym sandbox))` with no special attrs.
func xaAirOptLSbposTcSbP(op any, args any, attrs any) any {
	return (alEqual(op, "l.tc.load") &&
		(attrs == nil) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		(alTail(alTail(args)) == nil) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(alHead(args))), "i64") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-sym")) &&
		alEqual(alStr(xaAirVOpArg1(nth(1, args))), "sandbox"))
}

// Returns the SSA var name when `args` holds one `'var` and one `(imm-i want)` in either order, else nil.
func xaAirOptLSbposVarImm(args any, want any) any {
	if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		a := alHead(args)
		b := nth(1, args)
		if (alEq(xaAirVOpTag(a), alSym("var")) &&
			alEq(xaAirVOpTag(b), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(b), want)) {
			return xaAirVOpArg1(a)
		} else if (alEq(xaAirVOpTag(b), alSym("var")) &&
			alEq(xaAirVOpTag(a), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(a), want)) {
			return xaAirVOpArg1(b)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Returns the SSA var name `v` for `(l.gt v (i 0))` or `(l.lt (i 0) v)`, else nil.
func xaAirOptLSbposGt0Var(op any, args any) any {
	if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		a := alHead(args)
		b := nth(1, args)
		if (alEqual(op, "l.gt") &&
			alEq(xaAirVOpTag(a), alSym("var")) &&
			alEq(xaAirVOpTag(b), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(b), 0)) {
			return xaAirVOpArg1(a)
		} else if (alEqual(op, "l.lt") &&
			alEq(xaAirVOpTag(a), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(a), 0) &&
			alEq(xaAirVOpTag(b), alSym("var"))) {
			return xaAirVOpArg1(b)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extracts an SSA var name from `(nth k args)` when the operand is `'var`, else nil. Used to record proven
// non-null pointer slots on return from verified FFI runtime calls.
func xaAirOptLSbposNthVarName(args any, k any) any {
	n := xaListLen(args)
	if (k < n) {
		a := nth(k, args)
		if ((!(a == nil)) && alEq(xaAirVOpTag(a), alSym("var"))) {
			return xaAirVOpArg1(a)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Puts `v` into `m` when `v` is non-nil; returns `m` unchanged otherwise.
func xaAirOptLSbposMaybePut(m any, v any) any {
	if (v == nil) {
		return m
	} else {
		return alPut(m, v, true)
	}
}

// Records proven (val.bits p) > 0 on canonical user-space platforms (< 2^63); never populate with weaker !=0 facts pointer arguments guaranteed on normal return from verified FFI runtime calls.
func xaAirOptLSbposRtNzArgs(rtn any, args any, zeroM any, nzM any) any {
	a1 := func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }()
	p1 := func() any { if ((!(a1 == nil)) && alEq(xaAirVOpTag(a1), alSym("var"))) { return xaAirVOpArg1(a1) }; return nil }()
	if (p1 == nil) {
		return nzM
	} else if (alEqual(rtn, "rt_ffi_find_json_special") ||
		alEqual(rtn, "rt_ffi_skip_json_ws") ||
		alEqual(rtn, "rt_ffi_span_eq") ||
		alEqual(rtn, "rt_ffi_memset")) {
		return alPut(nzM, p1, true)
	} else if alEqual(rtn, "rt_ffi_memcpy") {
		m1 := alPut(nzM, p1, true)
		a2 := func() any { if pairp(alTail(alTail(args))) { return nth(2, args) }; return nil }()
		if ((!(a2 == nil)) && alEq(xaAirVOpTag(a2), alSym("var"))) {
			return alPut(m1, xaAirVOpArg1(a2), true)
		} else {
			return m1
		}
	} else if (alEqual(rtn, "rt_ffi_copy_at") ||
		alEqual(rtn, "rt_ffi_memeq") ||
		alEqual(rtn, "rt_ffi_write_zigzag_from") ||
		alEqual(rtn, "rt_ffi_write_zigzag_array")) {
		m1 := alPut(nzM, p1, true)
		a3 := func() any { if (pairp(alTail(alTail(args))) && pairp(alTail(alTail(alTail(args))))) { return nth(3, args) }; return nil }()
		if ((!(a3 == nil)) && alEq(xaAirVOpTag(a3), alSym("var"))) {
			return alPut(m1, xaAirVOpArg1(a3), true)
		} else {
			return m1
		}
	} else if (alEqual(rtn, "rt_ffi_scan_copy_json_str") ||
		alEqual(rtn, "rt_ffi_parse_i64_to") ||
		alEqual(rtn, "rt_ffi_parse_f64_to") ||
		alEqual(rtn, "rt_ffi_read_leb128_to") ||
		alEqual(rtn, "rt_ffi_read_zigzag_to") ||
		alEqual(rtn, "rt_ffi_read_zigzag_array")) {
		m1 := alPut(nzM, p1, true)
		return xaAirOptLSbposMaybePut(m1, xaAirOptLSbposNthVarName(args, 4))
	} else if (alEqual(rtn, "rt_ffi_read_u8") ||
		alEqual(rtn, "rt_ffi_write_u8") ||
		alEqual(rtn, "rt_ffi_read_i64") ||
		alEqual(rtn, "rt_ffi_read_i64_fx") ||
		alEqual(rtn, "rt_ffi_write_i64") ||
		alEqual(rtn, "rt_ffi_read_i32") ||
		alEqual(rtn, "rt_ffi_read_u32") ||
		alEqual(rtn, "rt_ffi_write_i32") ||
		alEqual(rtn, "rt_ffi_read_u32_be") ||
		alEqual(rtn, "rt_ffi_write_u32_be") ||
		alEqual(rtn, "rt_ffi_read_u64_be") ||
		alEqual(rtn, "rt_ffi_write_u64_be") ||
		alEqual(rtn, "rt_ffi_read_f64") ||
		alEqual(rtn, "rt_ffi_write_f64") ||
		alEqual(rtn, "rt_ffi_read_f32") ||
		alEqual(rtn, "rt_ffi_write_f32") ||
		alEqual(rtn, "rt_ffi_write_leb128") ||
		alEqual(rtn, "rt_ffi_write_zigzag") ||
		alEqual(rtn, "rt_ffi_write_bytes") ||
		alEqual(rtn, "rt_ffi_write_i64_dec") ||
		alEqual(rtn, "rt_ffi_ptr_add")) {
		return alPut(nzM, p1, true)
	} else {
		return nzM
	}
}

// True when a `call.rt` target is verified to return a tagged fixnum on every normal-return path.
func xaAirOptLSbposRtFixRetP(rtn any) any {
	return (alEqual(rtn, "rt_ffi_read_u8") ||
		alEqual(rtn, "rt_ffi_read_i64_fx") ||
		alEqual(rtn, "rt_ffi_read_i32") ||
		alEqual(rtn, "rt_ffi_read_u32") ||
		alEqual(rtn, "rt_ffi_read_u32_be") ||
		alEqual(rtn, "rt_ffi_scan_copy_json_str") ||
		alEqual(rtn, "rt_ffi_parse_i64_to") ||
		alEqual(rtn, "rt_ffi_parse_f64_to") ||
		alEqual(rtn, "rt_ffi_read_leb128_to") ||
		alEqual(rtn, "rt_ffi_read_zigzag_to") ||
		alEqual(rtn, "rt_ffi_read_zigzag_array") ||
		alEqual(rtn, "rt_ffi_write_leb128") ||
		alEqual(rtn, "rt_ffi_write_zigzag") ||
		alEqual(rtn, "rt_ffi_write_zigzag_from") ||
		alEqual(rtn, "rt_ffi_write_zigzag_array") ||
		alEqual(rtn, "rt_ffi_write_bytes") ||
		alEqual(rtn, "rt_ffi_write_i64_dec") ||
		alEqual(rtn, "rt_ffi_find_json_special") ||
		alEqual(rtn, "rt_ffi_skip_json_ws"))
}

// True when operand `opnd` is a proven fixnum SSA variable under `fix-v` (raw `'imm-i` immediates are never
// treated as tagged `val` fixnums, preventing any unboxed-immediate confusion on `l.select` or block edges).
func xaAirOptLSbposOpIsFixP(opnd any, ptype any, fixV any) any {
	return (alEq(xaAirVOpTag(opnd), alSym("var")) && alHas(fixV, xaAirVOpArg1(opnd)))
}

// True for instruction forms that introduce a fresh provably-fix-tagged value: `l.fix.word`, any
// instruction whose refinement facts already carry the "fix" bit, fixnum `h.const` / copy / refine / select,
// or single-dst `call.rt` to a runtime routine proven to always return a tagged fixnum on normal return.
func xaAirOptLSbposDefAddsFixP(op any, ins any, fixV any) any {
	if alEqual(op, "l.fix.word") {
		return true
	} else if alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "fix")) {
		return true
	} else if alEqual(op, "h.const") {
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		return alAnd(
			pairp(dsts),
			func() any {
				return alAnd(
					(alTail(dsts) == nil),
					func() any {
						return alAnd(
							pairp(args),
							func() any {
								return alAnd(
									(alTail(args) == nil),
									func() any {
										return alAnd(
											alEqual(alStr(xaAirVDstType(alHead(dsts))), "val"),
											func() any {
												return alAnd(
													alEq(xaAirVOpTag(alHead(args)), alSym("imm-i")),
													func() any {
														return xaAirLFixnumFits(xaAirVOpArg1(alHead(args)))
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
	} else if (alEqual(op, "h.refine") || alEqual(op, "h.copy") || alEqual(op, "l.copy")) {
		args := xaAirInstArgs(ins)
		return (pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
			alHas(fixV, xaAirVOpArg1(alHead(args))))
	} else if alEqual(op, "l.select") {
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		return alAnd(
			pairp(dsts),
			func() any {
				return alAnd(
					(alTail(dsts) == nil),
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
												return func() any {
													dty := xaAirVDstType(alHead(dsts))
													return alAnd(
														alEqual(alStr(dty), "val"),
														func() any {
															return alAnd(
																xaAirOptLSbposOpIsFixP(nth(1, args), dty, fixV),
																func() any {
																	return xaAirOptLSbposOpIsFixP(nth(2, args), dty, fixV)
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
			},
		)
	} else if alEqual(op, "call.rt") {
		args := xaAirInstArgs(ins)
		a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
		return alAnd(
			(!(a0 == nil)),
			func() any {
				return alAnd(
					alEq(xaAirVOpTag(a0), alSym("imm-sym")),
					func() any {
						return xaAirOptLSbposRtFixRetP(alStr(xaAirVOpArg1(a0)))
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Seeds the entry fix-v set from function parameters (block 0's params) that carry the "fix" refinement fact,
// so closed-world guard-elided `i64`/fixnum params participate in the `(l.gt (l.val.bits p) 0)` fold.
func xaAirOptLSbposInitFixVParams(params any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		p := alHead(params)
		return xaAirOptLSbposInitFixVParams(
			alTail(params),
			func() any { if alTruthy(xaAirVHasFactP(xaAirVParamFacts(p), "fix")) { return alPut(acc, xaAirVParamName(p), true) }; return acc }(),
		)
	}
}

// Unified in-place `!map` prescan over reachable blocks in RPO order, tracking `has-cand` and `has-sb` (`l.tc.load sandbox`).
// local
// !unique: zeroM: !map, vbM: !map, a7M: !map, fixM: !map, nfixM: !map, gt0M: !map
func xaAirOptLSbposPrescanU(rpo any, blocks []any, insts any, i int64, ni int64, hasCand any, hasSb any, zeroM map[any]any, vbM map[any]any, a7M map[any]any, fixM map[any]any, nfixM map[any]any, gt0M map[any]any) any {
	if (i < ni) {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		c0 := func() any { if (alLen(op) > 2) { return alAt(op, 0) }; return 0 }()
		c2 := func() any { if (alLen(op) > 2) { return alAt(op, 2) }; return 0 }()
		if (!(((c0 == 104) && (c2 == 99)) ||
			((c0 == 108) &&
				((c2 == 118) ||
					(c2 == 97) ||
					(c2 == 101) ||
					(c2 == 110) ||
					(c2 == 103) ||
					(c2 == 108) ||
					(c2 == 116))))) {
			return xaAirOptLSbposPrescanU(
				rpo,
				blocks,
				insts,
				alWrap((i + 1)),
				ni,
				hasCand,
				hasSb,
				zeroM,
				vbM,
				a7M,
				fixM,
				nfixM,
				gt0M,
			)
		} else {
			dsts := xaAirInstDsts(ins)
			d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return xaAirVDstName(alHead(dsts)) }; return nil }()
			args := xaAirInstArgs(ins)
			zHit := ((!(d0 == nil)) &&
				(c0 == 104) &&
				alEqual(op, "h.const") &&
				pairp(args) &&
				(alTail(args) == nil) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(alHead(args)), 0))
			vbHit := ((!(d0 == nil)) &&
				(c2 == 118) &&
				alEqual(op, "l.val.bits") &&
				pairp(args) &&
				(alTail(args) == nil) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("var")))
			var vb1 map[any]any = func() any { if alTruthy(vbHit) { return alPut(vbM, d0, xaAirVOpArg1(alHead(args))) }; return vbM }() // !unique
			a7v := func() any { if ((!(d0 == nil)) && (c2 == 97) && alEqual(op, "l.and")) { return xaAirOptLSbposVarImm(args, 7) }; return nil }()
			var a71 map[any]any = func() any { if ((!(a7v == nil)) && alHas(vb1, a7v)) { return alPut(a7M, d0, alGet(vb1, a7v)) }; return a7M }() // !unique
			eq0v := func() any { if ((!(d0 == nil)) && (c2 == 101) && alEqual(op, "l.eq")) { return xaAirOptLSbposVarImm(args, 0) }; return nil }()
			fixVal := func() any { if (!(eq0v == nil)) { return alGet(a71, eq0v) }; return nil }()
			fixHit := (!(fixVal == nil))
			ne0v := func() any { if ((!(d0 == nil)) && (c2 == 110) && alEqual(op, "l.ne")) { return xaAirOptLSbposVarImm(args, 0) }; return nil }()
			nfixVal := func() any { if (!(ne0v == nil)) { return alGet(a71, ne0v) }; return nil }()
			nfixHit := (!(nfixVal == nil))
			gtv := func() any { if (((c2 == 103) || (c2 == 108)) && (!(d0 == nil))) { return xaAirOptLSbposGt0Var(op, args) }; return nil }()
			sbHit := alAnd((c2 == 116), func() any { return xaAirOptLSbposTcSbP(op, args, xaAirInstAttrs(ins)) })
			return xaAirOptLSbposPrescanU(
				rpo,
				blocks,
				insts,
				alWrap((i + 1)),
				ni,
				alOr(
					hasCand,
					func() any {
						return alOr(
							sbHit,
							func() any {
								return alOr((!(gtv == nil)), func() any { return alOr(fixHit, func() any { return nfixHit }) })
							},
						)
					},
				),
				alOr(hasSb, func() any { return sbHit }),
				func() any { if alTruthy(zHit) { return alPut(zeroM, d0, true) }; return zeroM }(),
				vb1,
				a71,
				func() any { if alTruthy(fixHit) { return alPut(fixM, d0, fixVal) }; return fixM }(),
				func() any { if alTruthy(nfixHit) { return alPut(nfixM, d0, nfixVal) }; return nfixM }(),
				func() any { if (!(gtv == nil)) { return alPut(gt0M, d0, gtv) }; return gt0M }(),
			)
		}
	} else if (rpo == nil) {
		return []any{hasCand, zeroM, vbM, fixM, nfixM, gt0M, hasSb}
	} else {
		nis := xaAirBlkInsts(alVecRef(blocks, alHead(rpo)))
		return xaAirOptLSbposPrescanU(
			alTail(rpo),
			blocks,
			nis,
			0,
			alLen(nis),
			hasCand,
			hasSb,
			zeroM,
			vbM,
			a7M,
			fixM,
			nfixM,
			gt0M,
		)
	}
}

// Prescans all reachable blocks in RPO order using in-place `!map`s so every SSA def is seen before its uses.
func xaAirOptLSbposPrescanRpo(rpo any, blocks any, hasCand any, zeroM any, vbM any, a7M any, fixM any, nfixM any, gt0M any) any {
	return xaAirOptLSbposPrescanU(
		rpo,
		blocks,
		nil,
		0,
		0,
		hasCand,
		nil,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
	)
}

// Intersects keys of `ks` against `other`, accumulating matching entries into `acc`.
func xaAirOptLSbposMapInterLoop(ks any, other any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaAirOptLSbposMapInterLoop(
			alTail(ks),
			other,
			func() any { if alHas(other, k) { return alPut(acc, k, true) }; return acc }(),
		)
	}
}

// True when every key of the boolean fact map `m1` is in `m2`: one native unsorted merge, no sorted `map-keys`.
func xaAirOptLSbposSubP(m1 any, m2 any) any {
	return (alEq(m1, m2) || (alLen(mapMerge(m2, m1)) == alLen(m2)))
}

// Computes the key intersection of two boolean fact maps (every value is `t`): an operand contained in the other is
// the result as is; otherwise the smaller map's keys are scanned.
func xaAirOptLSbposMapInter(m1 any, m2 any) any {
	n1 := alLen(m1)
	n2 := alLen(m2)
	if alEq(m1, m2) {
		return m1
	} else if ((n1 == 0) || (n2 == 0)) {
		return map[any]any{}
	} else if (n1 <= n2) {
		if alTruthy(xaAirOptLSbposSubP(m1, m2)) {
			return m1
		} else {
			return xaAirOptLSbposMapInterLoop(mapKeys(m1), m2, map[any]any{})
		}
	} else if alTruthy(xaAirOptLSbposSubP(m2, m1)) {
		return m2
	} else {
		return xaAirOptLSbposMapInterLoop(mapKeys(m2), m1, map[any]any{})
	}
}

// True when two boolean fact maps contain the exact same key set.
func xaAirOptLSbposMapEqP(m1 any, m2 any) any {
	return alAnd((alLen(m1) == alLen(m2)), func() any { return xaAirOptLSbposSubP(m1, m2) })
}

// Lattice bottom state: nothing known about TC[sandbox] or positive/fixnum SSA values.
func xaAirOptLSbposBot() any {
	return []any{nil, map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}}
}

// Lattice meet of two dataflow states (`'top` is the identity element).
func xaAirOptLSbposMeet(s1 any, s2 any) any {
	if (alEq(s1, alSym("top")) || alEq(s1, s2)) {
		return s2
	} else if alEq(s2, alSym("top")) {
		return s1
	} else {
		return []any{
			alAnd(nth(0, s1), func() any { return nth(0, s2) }),
			xaAirOptLSbposMapInter(nth(1, s1), nth(1, s2)),
			xaAirOptLSbposMapInter(nth(2, s1), nth(2, s2)),
			xaAirOptLSbposMapInter(nth(3, s1), nth(3, s2)),
			xaAirOptLSbposMapInter(nth(4, s1), nth(4, s2)),
		}
	}
}

// Exact structural equality on two concrete dataflow states (for fixpoint convergence).
func xaAirOptLSbposStateEqP(s1 any, s2 any) any {
	if alEq(s1, s2) {
		return true
	} else if (alEq(s1, alSym("top")) || alEq(s2, alSym("top"))) {
		return nil
	} else {
		return alAnd(
			alEq(nth(0, s1), nth(0, s2)),
			func() any {
				return alAnd(
					xaAirOptLSbposMapEqP(nth(1, s1), nth(1, s2)),
					func() any {
						return alAnd(
							xaAirOptLSbposMapEqP(nth(2, s1), nth(2, s2)),
							func() any {
								return alAnd(
									xaAirOptLSbposMapEqP(nth(3, s1), nth(3, s2)),
									func() any {
										return xaAirOptLSbposMapEqP(nth(4, s1), nth(4, s2))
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

// Transfers `(sb-not2 pos-m pos-v nz-v fix-v)` plus intra-block `sb-loads`/`sb-eq2s` across one block's instructions.
func xaAirOptLSbposXferInsts(insts any, i any, n any, sb any, posM any, posV any, nzV any, fixV any, sbLoads any, sbEq2s any, zeroM any) any {
	if (i >= n) {
		return alCons([]any{sb, posM, posV, nzV, fixV}, sbEq2s)
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		args := xaAirInstArgs(ins)
		attrs := xaAirInstAttrs(ins)
		fixV_2 := func() any { if ((!(d0 == nil)) && alTruthy(xaAirOptLSbposDefAddsFixP(op, ins, fixV))) { return alPut(fixV, d0, true) }; return fixV }()
		if ((!(d0 == nil)) &&
			alEqual(op, "call.rt") &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
			rtn := alStr(xaAirVOpArg1(alHead(args)))
			nz1 := xaAirOptLSbposRtNzArgs(rtn, args, zeroM, nzV)
			if alTruthy(xaAirOptLSbposRtGatedP(rtn)) {
				return xaAirOptLSbposXferInsts(
					insts,
					alWrap((i + 1)),
					n,
					true,
					posM,
					posV,
					nz1,
					fixV_2,
					sbLoads,
					sbEq2s,
					zeroM,
				)
			} else if alTruthy(xaAirOptLSbposRtPureP(rtn)) {
				return xaAirOptLSbposXferInsts(
					insts,
					alWrap((i + 1)),
					n,
					sb,
					posM,
					posV,
					nz1,
					fixV_2,
					sbLoads,
					sbEq2s,
					zeroM,
				)
			} else {
				return xaAirOptLSbposXferInsts(
					insts,
					alWrap((i + 1)),
					n,
					nil,
					posM,
					posV,
					nz1,
					fixV_2,
					map[any]any{},
					map[any]any{},
					zeroM,
				)
			}
		} else if ((!(d0 == nil)) && alTruthy(xaAirOptLSbposTcSbP(op, args, attrs))) {
			return xaAirOptLSbposXferInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				alPut(sbLoads, d0, true),
				sbEq2s,
				zeroM,
			)
		} else if ((!(d0 == nil)) && alEqual(op, "l.eq")) {
			sbm := xaAirOptLSbposVarImm(args, 2)
			eq1 := func() any { if ((!(sbm == nil)) && alHas(sbLoads, sbm)) { return alPut(sbEq2s, d0, true) }; return sbEq2s }()
			return xaAirOptLSbposXferInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				sbLoads,
				eq1,
				zeroM,
			)
		} else if alTruthy(xaAirOptLSbposSafeOpP(op)) {
			return xaAirOptLSbposXferInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				sbLoads,
				sbEq2s,
				zeroM,
			)
		} else {
			return xaAirOptLSbposXferInsts(
				insts,
				alWrap((i + 1)),
				n,
				nil,
				posM,
				posV,
				nzV,
				fixV_2,
				map[any]any{},
				map[any]any{},
				zeroM,
			)
		}
	}
}

// Removes all block-parameter names in `params` from `fix-v` (conservative fallback for unmatched/mismatched edges).
func xaAirOptLSbposDelParams(params any, fixV any) any {
	if (params == nil) {
		return fixV
	} else {
		pn := xaAirVParamName(alHead(params))
		return xaAirOptLSbposDelParams(
			alTail(params),
			func() any { if alHas(fixV, pn) { return alDel(fixV, pn) }; return fixV }(),
		)
	}
}

// Simultaneously binds `params` from incoming `eargs` against snapshot `old-fix`, setting proven-fix params and
// clearing non-fix params so backedges cannot retain stale loop-header facts from prior fixpoint iterations.
func xaAirOptLSbposBindParamsLoop(params any, eargs any, oldFix any, curFix any) any {
	if (params == nil) {
		return curFix
	} else {
		p := alHead(params)
		pn := xaAirVParamName(p)
		pt := xaAirVParamType(p)
		ok := alOr(
			xaAirVHasFactP(xaAirVParamFacts(p), "fix"),
			func() any {
				return xaAirOptLSbposOpIsFixP(alHead(eargs), pt, oldFix)
			},
		)
		nf := func() any {
			if alTruthy(ok) {
				return alPut(curFix, pn, true)
			} else if alHas(curFix, pn) {
				return alDel(curFix, pn)
			} else {
				return curFix
			}
		}()
		return xaAirOptLSbposBindParamsLoop(alTail(params), alTail(eargs), oldFix, nf)
	}
}

// Applies incoming edge argument list `eargs` to target block parameters `bparams` on state `st`.
func xaAirOptLSbposWithEdgeParams(st any, bparams any, eargs any) any {
	if (bparams == nil) {
		return st
	} else {
		oldFx := nth(4, st)
		newFx := func() any { if (xaListLen(bparams) == xaListLen(eargs)) { return xaAirOptLSbposBindParamsLoop(bparams, eargs, oldFx, oldFx) }; return xaAirOptLSbposDelParams(bparams, oldFx) }()
		return []any{nth(0, st), nth(1, st), nth(2, st), nth(3, st), newFx}
	}
}

// Conservatively clears all `bparams` from `st`'s `fix-v` when no matching edge-argument list is available.
func xaAirOptLSbposClearEdgeParams(st any, bparams any) any {
	if (bparams == nil) {
		return st
	} else {
		return []any{
			nth(0, st),
			nth(1, st),
			nth(2, st),
			nth(3, st),
			xaAirOptLSbposDelParams(bparams, nth(4, st)),
		}
	}
}

// Refines a `br` predecessor's exit state for its true (`is-true-p=t`) or false arm when `bt != bf`.
func xaAirOptLSbposBrArmState(outPair any, cOp any, isTrueP any, bt any, bf any, info any) any {
	st := alHead(outPair)
	sbEq2s := alTail(outPair)
	if ((!(alEq(xaAirVOpTag(cOp), alSym("var")))) || (bt == nil) || (bf == nil) || (bt == bf)) {
		return st
	} else {
		cn := xaAirVOpArg1(cOp)
		sb := nth(0, st)
		posM := nth(1, st)
		posV := nth(2, st)
		nzV := nth(3, st)
		fixV := nth(4, st)
		vbM := nth(2, info)
		fixM := nth(3, info)
		gt0M := nth(5, info)
		if (!alTruthy(isTrueP)) {
			if alHas(sbEq2s, cn) {
				return []any{true, posM, posV, nzV, fixV}
			} else {
				return st
			}
		} else {
			gv := alGet(gt0M, cn)
			gp := func() any { if (gv == nil) { return nil }; return alGet(vbM, gv) }()
			pos1 := func() any { if (gv == nil) { return posM }; return alPut(posM, gv, true) }()
			pv1 := func() any { if (gp == nil) { return posV }; return alPut(posV, gp, true) }()
			nz1 := func() any { if (gp == nil) { return nzV }; return alPut(nzV, gp, true) }()
			fp := alGet(fixM, cn)
			fx1 := func() any { if (fp == nil) { return fixV }; return alPut(fixV, fp, true) }()
			return []any{sb, pos1, pv1, nz1, fx1}
		}
	}
}

// Meets all `switch` outgoing arms targeting `dst-b` (with their edge argument lists) into `acc`, returning `(cons acc hit-p)`.
func xaAirOptLSbposMeetSwEdges(sargs any, st any, blkidx any, dstB any, bparams any, acc any, hitP any) any {
	if (sargs == nil) {
		return alCons(acc, hitP)
	} else {
		a := alHead(sargs)
		tag := xaAirVOpTag(a)
		bref := func() any {
			if alEq(tag, alSym("blk-ref")) {
				return a
			} else if alEq(tag, alSym("sw-arm")) {
				return xaAirVOpArg2(a)
			} else {
				return nil
			}
		}()
		if ((!(bref == nil)) &&
			alEq(xaAirVOpTag(bref), alSym("blk-ref")) &&
			alEqual(alGet(blkidx, xaAirVOpArg1(bref)), dstB)) {
			return xaAirOptLSbposMeetSwEdges(
				alTail(sargs),
				st,
				blkidx,
				dstB,
				bparams,
				xaAirOptLSbposMeet(acc, xaAirOptLSbposWithEdgeParams(st, bparams, xaAirVOpArg2(bref))),
				true,
			)
		} else {
			return xaAirOptLSbposMeetSwEdges(alTail(sargs), st, blkidx, dstB, bparams, acc, hitP)
		}
	}
}

// Meets every outgoing CFG edge from one predecessor `term` targeting `dst-b`, refining branch guards before
// binding `bparams` from each edge's argument list (handling multi-edge `br`/`switch` joins soundly).
func xaAirOptLSbposMeetPredEdges(outPair any, term any, blkidx any, info any, dstB any, bparams any, acc any) any {
	st := alHead(outPair)
	top := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
	targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if (alEqual(top, "jump") &&
		pairp(targs) &&
		alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref")) &&
		alEqual(alGet(blkidx, xaAirVOpArg1(alHead(targs))), dstB)) {
		return xaAirOptLSbposMeet(acc, xaAirOptLSbposWithEdgeParams(st, bparams, xaAirVOpArg2(alHead(targs))))
	} else if (alEqual(top, "br") && pairp(targs) && pairp(alTail(targs)) && pairp(alTail(alTail(targs)))) {
		cOp := nth(0, targs)
		btOp := nth(1, targs)
		bfOp := nth(2, targs)
		bt := func() any { if alEq(xaAirVOpTag(btOp), alSym("blk-ref")) { return alGet(blkidx, xaAirVOpArg1(btOp)) }; return nil }()
		bf := func() any { if alEq(xaAirVOpTag(bfOp), alSym("blk-ref")) { return alGet(blkidx, xaAirVOpArg1(bfOp)) }; return nil }()
		hitT := alEqual(bt, dstB)
		hitF := alEqual(bf, dstB)
		acc1 := func() any {
			if alTruthy(hitT) {
				return xaAirOptLSbposMeet(
					acc,
					xaAirOptLSbposWithEdgeParams(
						xaAirOptLSbposBrArmState(outPair, cOp, true, bt, bf, info),
						bparams,
						xaAirVOpArg2(btOp),
					),
				)
			} else {
				return acc
			}
		}()
		acc2 := func() any {
			if alTruthy(hitF) {
				return xaAirOptLSbposMeet(
					acc1,
					xaAirOptLSbposWithEdgeParams(
						xaAirOptLSbposBrArmState(outPair, cOp, nil, bt, bf, info),
						bparams,
						xaAirVOpArg2(bfOp),
					),
				)
			} else {
				return acc1
			}
		}()
		if (alTruthy(hitT) || alTruthy(hitF)) {
			return acc2
		} else {
			return xaAirOptLSbposMeet(acc, xaAirOptLSbposClearEdgeParams(st, bparams))
		}
	} else if (alEqual(top, "switch") && pairp(targs)) {
		r := xaAirOptLSbposMeetSwEdges(alTail(targs), st, blkidx, dstB, bparams, acc, nil)
		if alTruthy(alTail(r)) {
			return alHead(r)
		} else {
			return xaAirOptLSbposMeet(acc, xaAirOptLSbposClearEdgeParams(st, bparams))
		}
	} else {
		return xaAirOptLSbposMeet(acc, xaAirOptLSbposClearEdgeParams(st, bparams))
	}
}

// Meets incoming edge states from predecessor list `ps` into accumulator `acc` (`'top` until a visited pred is seen).
func xaAirOptLSbposMeetPreds(ps any, dstB any, bparams any, blocks any, outM any, blkidx any, info any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		p := alHead(ps)
		op := alGet(outM, p)
		if (op == nil) {
			return xaAirOptLSbposMeetPreds(alTail(ps), dstB, bparams, blocks, outM, blkidx, info, acc)
		} else {
			return xaAirOptLSbposMeetPreds(
				alTail(ps),
				dstB,
				bparams,
				blocks,
				outM,
				blkidx,
				info,
				xaAirOptLSbposMeetPredEdges(
					op,
					xaAirBlkTerm(alVecRef(blocks, p)),
					blkidx,
					info,
					dstB,
					bparams,
					acc,
				),
			)
		}
	}
}

// Entry/handler/unreachable fallback: carries the per-fn `init-fix-v` seeded from (facts fix) params so
// immutable parameter facts hold on every reachable block including handlers.
func xaAirOptLSbposBotInit(initFixV any) any {
	return []any{nil, map[any]any{}, map[any]any{}, map[any]any{}, initFixV}
}

// Fast transfer over one block when `has-sb == nil` and `gt0-m` is empty: only tracks `fix-v` additions (zero map allocs).
// local
func xaAirOptLSbposXferFixOnly(insts any, i int64, n int64, fixV any) any {
	if (i >= n) {
		return fixV
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		if (d0 == nil) {
			return xaAirOptLSbposXferFixOnly(insts, alWrap((i + 1)), n, fixV)
		} else {
			op0 := xaAirInstOp(ins)
			op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
			return xaAirOptLSbposXferFixOnly(
				insts,
				alWrap((i + 1)),
				n,
				func() any { if alTruthy(xaAirOptLSbposDefAddsFixP(op, ins, fixV)) { return alPut(fixV, d0, true) }; return fixV }(),
			)
		}
	}
}

// Fused `!map` (`in-m`) bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps).
// local
// !unique: inM: !map
func xaAirOptLSbposFixU(iter any, maxIter any, fullRpo any, rpo any, blocks any, preds any, blkidx any, info any, initBot any, inM map[any]any, outM any, chg any) any {
	if (rpo == nil) {
		if (!alTruthy(chg)) {
			return alCons(inM, outM)
		} else if (alWrap((iter + 1)) >= maxIter) {
			return nil
		} else {
			return xaAirOptLSbposFixU(
				alWrap((iter + 1)),
				maxIter,
				fullRpo,
				fullRpo,
				blocks,
				preds,
				blkidx,
				info,
				initBot,
				inM,
				outM,
				nil,
			)
		}
	} else {
		b := alHead(rpo)
		ps := alGet(preds, b)
		bparams := func() any { if (b == 0) { return nil }; return xaAirBlkParams(alVecRef(blocks, b)) }()
		stIn0 := func() any {
			if ((b == 0) || alEq(ps, alSym("handler")) || (ps == nil)) {
				return initBot
			} else {
				m := xaAirOptLSbposMeetPreds(ps, b, bparams, blocks, outM, blkidx, info, alSym("top"))
				if alEq(m, alSym("top")) {
					return initBot
				} else {
					return m
				}
			}
		}()
		stIn := func() any {
			if (bparams == nil) {
				return stIn0
			} else {
				return []any{
					nth(0, stIn0),
					nth(1, stIn0),
					nth(2, stIn0),
					nth(3, stIn0),
					xaAirOptLSbposInitFixVParams(bparams, nth(4, stIn0)),
				}
			}
		}()
		prevIn := alGet(inM, b)
		bchg := ((prevIn == nil) || (!(alTruthy(xaAirOptLSbposStateEqP(prevIn, stIn)))))
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		fixOnly := ((!(alTruthy(nth(6, info)))) && (alLen(nth(5, info)) == 0))
		outPair := func() any {
			if (alTruthy(bchg) || (alGet(outM, b) == nil)) {
				if alTruthy(fixOnly) {
					fx1 := xaAirOptLSbposXferFixOnly(insts, 0, alLen(insts), nth(4, stIn))
					return alCons(func() any { if alEq(fx1, nth(4, stIn)) { return stIn }; return []any{nil, nth(1, stIn), nth(2, stIn), nth(3, stIn), fx1} }(), map[any]any{})
				} else {
					return xaAirOptLSbposXferInsts(
						insts,
						0,
						alLen(insts),
						nth(0, stIn),
						nth(1, stIn),
						nth(2, stIn),
						nth(3, stIn),
						nth(4, stIn),
						map[any]any{},
						map[any]any{},
						nth(1, info),
					)
				}
			} else {
				return alGet(outM, b)
			}
		}()
		return xaAirOptLSbposFixU(
			iter,
			maxIter,
			fullRpo,
			alTail(rpo),
			blocks,
			preds,
			blkidx,
			info,
			initBot,
			func() any { if alTruthy(bchg) { return alPut(inM, b, stIn) }; return inM }(),
			func() any { if alTruthy(bchg) { return alPut(outM, b, outPair) }; return outM }(),
			alOr(chg, func() any { return bchg }),
		)
	}
}

// Bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps); returns `(cons in-m out-m)` or nil.
func xaAirOptLSbposFixpoint(iter any, maxIter any, rpo any, blocks any, preds any, blkidx any, info any, initBot any, inM any, outM any) any {
	if (iter >= maxIter) {
		return nil
	} else {
		return xaAirOptLSbposFixU(
			iter,
			maxIter,
			rpo,
			rpo,
			blocks,
			preds,
			blkidx,
			info,
			initBot,
			func() any { if (alLen(inM) == 0) { return map[any]any{} }; return xaAirCopyToUmap(mapKeys(inM), inM, map[any]any{}) }(),
			outM,
			nil,
		)
	}
}

// True when `(signed-i64 v) > 0` is guaranteed by `pos-m`, `pos-v`, or `nz-v` + `fix-v`.
func xaAirOptLSbposPosProvenP(v any, posM any, posV any, nzV any, fixV any, vbM any) any {
	if alHas(posM, v) {
		return true
	} else {
		p := alGet(vbM, v)
		if (p == nil) {
			return nil
		} else {
			return (alHas(posV, p) || (alHas(nzV, p) && alHas(fixV, p)))
		}
	}
}

// Rewrites one block's instructions using the converged entry state, folding proven `sandbox == 2` and `v > 0` tests.
func xaAirOptLSbposRwInsts(insts any, i any, n any, sb any, posM any, posV any, nzV any, fixV any, sbLoads any, info any, foldedB1 any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			foldedB1,
			chg,
		}
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		args := xaAirInstArgs(ins)
		attrs := xaAirInstAttrs(ins)
		zeroM := nth(1, info)
		vbM := nth(2, info)
		fixV_2 := func() any { if ((!(d0 == nil)) && alTruthy(xaAirOptLSbposDefAddsFixP(op, ins, fixV))) { return alPut(fixV, d0, true) }; return fixV }()
		if ((!(d0 == nil)) &&
			alTruthy(sb) &&
			alEqual(op, "l.eq") &&
			alTruthy(func() any {
				sbm := xaAirOptLSbposVarImm(args, 2)
				return ((!(sbm == nil)) && alHas(sbLoads, sbm))
			}())) {
			acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
			nins := xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, nil)
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				sbLoads,
				info,
				alPut(foldedB1, d0, alSym("false")),
				alCons(nins, acc0),
				true,
			)
		} else if ((!(d0 == nil)) &&
			alTruthy(func() any {
				gv := xaAirOptLSbposGt0Var(op, args)
				return alAnd(
					(!(gv == nil)),
					func() any {
						return xaAirOptLSbposPosProvenP(gv, posM, posV, nzV, fixV_2, vbM)
					},
				)
			}())) {
			acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
			nins := xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, true)
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				sbLoads,
				info,
				alPut(foldedB1, d0, alSym("true")),
				alCons(nins, acc0),
				true,
			)
		} else if ((!(d0 == nil)) &&
			alTruthy(func() any {
				fixM := nth(3, info)
				fv := alGet(fixM, d0)
				return ((!(fv == nil)) && alHas(fixV_2, fv))
			}())) {
			acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
			nins := xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, true)
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				sbLoads,
				info,
				alPut(foldedB1, d0, alSym("true")),
				alCons(nins, acc0),
				true,
			)
		} else if ((!(d0 == nil)) &&
			alTruthy(func() any {
				nfixM := nth(4, info)
				nfv := alGet(nfixM, d0)
				return ((!(nfv == nil)) && alHas(fixV_2, nfv))
			}())) {
			acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
			nins := xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, nil)
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				sbLoads,
				info,
				alPut(foldedB1, d0, alSym("false")),
				alCons(nins, acc0),
				true,
			)
		} else if ((!(d0 == nil)) &&
			alEqual(op, "call.rt") &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
			rtn := alStr(xaAirVOpArg1(alHead(args)))
			nz1 := xaAirOptLSbposRtNzArgs(rtn, args, zeroM, nzV)
			sb1 := func() any {
				if alTruthy(xaAirOptLSbposRtGatedP(rtn)) {
					return true
				} else if alTruthy(xaAirOptLSbposRtPureP(rtn)) {
					return sb
				} else {
					return nil
				}
			}()
			sl1 := func() any { if alTruthy(xaAirOptLSbposRtPureP(rtn)) { return sbLoads }; return map[any]any{} }()
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb1,
				posM,
				posV,
				nz1,
				fixV_2,
				sl1,
				info,
				foldedB1,
				func() any { if alTruthy(chg) { return alCons(ins, acc) }; return acc }(),
				chg,
			)
		} else if ((!(d0 == nil)) && alTruthy(xaAirOptLSbposTcSbP(op, args, attrs))) {
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				alPut(sbLoads, d0, true),
				info,
				foldedB1,
				func() any { if alTruthy(chg) { return alCons(ins, acc) }; return acc }(),
				chg,
			)
		} else if alTruthy(xaAirOptLSbposSafeOpP(op)) {
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				sb,
				posM,
				posV,
				nzV,
				fixV_2,
				sbLoads,
				info,
				foldedB1,
				func() any { if alTruthy(chg) { return alCons(ins, acc) }; return acc }(),
				chg,
			)
		} else {
			return xaAirOptLSbposRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				nil,
				posM,
				posV,
				nzV,
				fixV_2,
				map[any]any{},
				info,
				foldedB1,
				func() any { if alTruthy(chg) { return alCons(ins, acc) }; return acc }(),
				chg,
			)
		}
	}
}

// Rewrites all reachable blocks in RPO order using the converged dataflow states and folds `br` on folded b1s.
func xaAirOptLSbposRwRpo(rpo any, blocks any, inM any, info any, foldedB1 any, blksM any) any {
	if (rpo == nil) {
		return blksM
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		st := alGet(inM, b)
		insts := xaAirBlkInsts(blk)
		rr := xaAirOptLSbposRwInsts(
			insts,
			0,
			alLen(insts),
			nth(0, st),
			nth(1, st),
			nth(2, st),
			nth(3, st),
			nth(4, st),
			map[any]any{},
			info,
			foldedB1,
			nil,
			nil,
		)
		ninsts := nth(0, rr)
		fb1 := nth(1, rr)
		ichg := nth(2, rr)
		term := xaAirBlkTerm(blk)
		nterm := func() any { if (alLen(fb1) == 0) { return term }; return xaAirOptCfoldTerm(term, fb1) }()
		tchg := (!(alEq(nterm, term)))
		bm1 := func() any {
			if (alTruthy(ichg) || alTruthy(tchg)) {
				return alPut(blksM, b, xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					ninsts,
					nterm,
					xaAirBlkAttrs(blk),
				))
			} else {
				return blksM
			}
		}()
		return xaAirOptLSbposRwRpo(alTail(rpo), blocks, inM, info, fb1, bm1)
	}
}

// Builds a block-name -> block-index map across `blocks[i..n)`.
func xaAirOptLBuildBlkidx(blocks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirOptLBuildBlkidx(
			blocks,
			alWrap((i + 1)),
			n,
			alPut(acc, xaAirBlkName(alVecRef(blocks, i)), i),
		)
	}
}

// Copies `blocks[0..nb)` into a list with `extra` appended.
func xaAirOptLAppendBlks(blocks any, i any, nb any, extra any, acc any) any {
	if (i >= nb) {
		return xaAirListToVec(xaAppendFast(reverse(acc), extra))
	} else {
		return xaAirOptLAppendBlks(blocks, alWrap((i + 1)), nb, extra, alCons(alVecRef(blocks, i), acc))
	}
}

// True when operand list `ops` references SSA name `v1` or `v2` (strictly tail-recursive worklist).
func xaAirOptLSbposOpsUse2P(ops any, v1 any, v2 any) any {
	if (ops == nil) {
		return nil
	} else {
		o := alHead(ops)
		tg := xaAirVOpTag(o)
		if (alEq(tg, alSym("var")) &&
			alTruthy(func() any {
				nm := xaAirVOpArg1(o)
				return (alEqual(nm, v1) || alEqual(nm, v2))
			}())) {
			return true
		} else if alEq(tg, alSym("blk-ref")) {
			return xaAirOptLSbposOpsUse2P(xaAppendFast(xaAirVOpArg2(o), alTail(ops)), v1, v2)
		} else if alEq(tg, alSym("sw-arm")) {
			return xaAirOptLSbposOpsUse2P(alCons(xaAirVOpArg2(o), alTail(ops)), v1, v2)
		} else {
			return xaAirOptLSbposOpsUse2P(alTail(ops), v1, v2)
		}
	}
}

// True when any instruction in `insts[i..n)` references SSA name `v1` or `v2`.
// local
func xaAirOptLSbposInstsUse2P(insts any, i any, n any, v1 any, v2 any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirOptLSbposOpsUse2P(xaAirInstArgs(alVecRef(insts, i)), v1, v2)) {
		return true
	} else {
		return xaAirOptLSbposInstsUse2P(insts, alWrap((i + 1)), n, v1, v2)
	}
}

// True when any name in `(name ...)` entry list `es` starts with `pfx` or equals `v1` or `v2` (allocation-free prefix
// test: this scan runs over every SSA definition once per sandbox-peeling candidate header).
// local
func xaAirOptLSbposEntriesHitP(es any, pfx any, pn any, v1 any, v2 any) any {
	if (es == nil) {
		return nil
	} else {
		nm := alHead(alHead(es))
		if (alEqual(nm, v1) ||
			alEqual(nm, v2) ||
			(stringp(nm) && (alLen(nm) >= pn) && alTruthy(stringEqAt(nm, 0, pfx)))) {
			return true
		} else {
			return xaAirOptLSbposEntriesHitP(alTail(es), pfx, pn, v1, v2)
		}
	}
}

// True when any instruction in `insts[i..n)` defines a name hitting `pfx`/`v1`/`v2`.
// local
func xaAirOptLSbposInstsDefHitP(insts any, i any, n any, pfx any, pn any, v1 any, v2 any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirOptLSbposEntriesHitP(xaAirInstDsts(alVecRef(insts, i)), pfx, pn, v1, v2)) {
		return true
	} else {
		return xaAirOptLSbposInstsDefHitP(insts, alWrap((i + 1)), n, pfx, pn, v1, v2)
	}
}

// True when any block in `blocks[i..nb)` defines an SSA param/dst colliding with `pfx`/`v1`/`v2`.
func xaAirOptLSbposSsaClashP(blocks any, i any, nb any, pfx any, pn any, v1 any, v2 any) any {
	if (i >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, i)
		insts := xaAirBlkInsts(blk)
		if (alTruthy(xaAirOptLSbposEntriesHitP(xaAirBlkParams(blk), pfx, pn, v1, v2)) ||
			alTruthy(xaAirOptLSbposInstsDefHitP(insts, 0, alLen(insts), pfx, pn, v1, v2))) {
			return true
		} else {
			return xaAirOptLSbposSsaClashP(blocks, alWrap((i + 1)), nb, pfx, pn, v1, v2)
		}
	}
}

// True when any block other than `skip-b` references `v1` or `v2`.
func xaAirOptLSbposUsedOtherP(blocks any, i any, nb any, skipB any, v1 any, v2 any) any {
	if (i >= nb) {
		return nil
	} else if (i == skipB) {
		return xaAirOptLSbposUsedOtherP(blocks, alWrap((i + 1)), nb, skipB, v1, v2)
	} else {
		blk := alVecRef(blocks, i)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		if (alTruthy(xaAirOptLSbposInstsUse2P(insts, 0, alLen(insts), v1, v2)) ||
			((!(term == nil)) && alTruthy(xaAirOptLSbposOpsUse2P(xaAirTermArgs(term), v1, v2)))) {
			return true
		} else {
			return xaAirOptLSbposUsedOtherP(blocks, alWrap((i + 1)), nb, skipB, v1, v2)
		}
	}
}

// Scans `insts[i..n)` skipping pure ops (`xa-air-opt-l-sbpos-safe-op-p`) for a leading sandbox-gated `call.rt`.
// local
func xaAirOptLSbposLeadGatedCallP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		if ((alEqual(op, "call.rt") || alEqual(op, "tailcall.rt")) &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) {
			return xaAirOptLSbposRtGatedP(alStr(xaAirVOpArg1(alHead(args))))
		} else if alTruthy(xaAirOptLSbposSafeOpP(op)) {
			return xaAirOptLSbposLeadGatedCallP(insts, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// True when block `lt-idx` unconditionally raises a Tier-1 sandbox capability trap when `sandbox == 2`.
func xaAirOptLSbposIsSbtrapBlkP(blocks any, ltIdx any) any {
	if (ltIdx == nil) {
		return nil
	} else {
		blk := alVecRef(blocks, ltIdx)
		insts := xaAirBlkInsts(blk)
		n := alLen(insts)
		term := xaAirBlkTerm(blk)
		if ((n == 0) &&
			(!(term == nil)) &&
			alEqual(alStr(xaAirTermOp(term)), "trap") &&
			pairp(xaAirTermArgs(term)) &&
			alEq(xaAirVOpTag(alHead(xaAirTermArgs(term))), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(term)))), "cap")) {
			return true
		} else if (n >= 1) {
			return xaAirOptLSbposLeadGatedCallP(insts, 0, n)
		} else {
			return nil
		}
	}
}

// Inspects all incoming edges from `ps` into `dst-b`: returns `(cons has-t has-nil)` if every edge is `jump`/`br`
// with computed exit state, else `nil`.
func xaAirOptLSbposPredSbMix(ps any, dstB any, blocks any, outM any, blkidx any, info any, hasT any, hasNil any) any {
	if (ps == nil) {
		if (alTruthy(hasT) && alTruthy(hasNil)) {
			return alCons(hasT, hasNil)
		} else {
			return nil
		}
	} else {
		p := alHead(ps)
		op := alGet(outM, p)
		term := xaAirBlkTerm(alVecRef(blocks, p))
		top := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
		if (op == nil) {
			return nil
		} else if (alEqual(top, "jump") &&
			pairp(targs) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref")) &&
			alEqual(alGet(blkidx, xaAirVOpArg1(alHead(targs))), dstB)) {
			sb := nth(0, alHead(op))
			return xaAirOptLSbposPredSbMix(
				alTail(ps),
				dstB,
				blocks,
				outM,
				blkidx,
				info,
				alOr(hasT, func() any { return sb }),
				alOr(hasNil, func() any { return (!alTruthy(sb)) }),
			)
		} else if (alEqual(top, "br") && pairp(targs) && pairp(alTail(targs)) && pairp(alTail(alTail(targs)))) {
			cOp := nth(0, targs)
			bt := func() any { if alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) { return alGet(blkidx, xaAirVOpArg1(nth(1, targs))) }; return nil }()
			bf := func() any { if alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref")) { return alGet(blkidx, xaAirVOpArg1(nth(2, targs))) }; return nil }()
			ht := alEqual(bt, dstB)
			hf := alEqual(bf, dstB)
			sbt := func() any { if alTruthy(ht) { return nth(0, xaAirOptLSbposBrArmState(op, cOp, true, bt, bf, info)) }; return nil }()
			sbf := func() any { if alTruthy(hf) { return nth(0, xaAirOptLSbposBrArmState(op, cOp, nil, bt, bf, info)) }; return nil }()
			if (!(alTruthy(ht) || alTruthy(hf))) {
				return nil
			} else {
				return xaAirOptLSbposPredSbMix(
					alTail(ps),
					dstB,
					blocks,
					outM,
					blkidx,
					info,
					alOr(
						hasT,
						func() any {
							return alOr(
								alAnd(ht, func() any { return sbt }),
								func() any {
									return alAnd(hf, func() any { return sbf })
								},
							)
						},
					),
					alOr(
						hasNil,
						func() any {
							return alOr(
								alAnd(ht, func() any { return (!alTruthy(sbt)) }),
								func() any {
									return alAnd(hf, func() any { return (!alTruthy(sbf)) })
								},
							)
						},
					),
				)
			}
		} else {
			return nil
		}
	}
}

// Builds fresh pre-check block params and forwarding var args mirroring `bparams`.
func xaAirOptLSbposMkPreParams(bparams any, pfx any, k any, pacc any, aacc any) any {
	if (bparams == nil) {
		return alCons(reverse(pacc), reverse(aacc))
	} else {
		p := alHead(bparams)
		qnm := alCat(pfx, alStr(k))
		pt := xaAirVParamType(p)
		pf := xaAirVParamFacts(p)
		qp := func() any { if (pf == nil) { return []any{qnm, pt} }; return []any{qnm, pt, pf} }()
		return xaAirOptLSbposMkPreParams(
			alTail(bparams),
			pfx,
			alWrap((k + 1)),
			alCons(qp, pacc),
			alCons([]any{alSym("var"), qnm}, aacc),
		)
	}
}

// Redirects `sb == nil` edges targeting `dst-b` inside predecessor `p` to `pre-name`.
func xaAirOptLSbposRedirPreds(ps any, dstB any, preName any, blocks any, outM any, blkidx any, info any, blksM any) any {
	if (ps == nil) {
		return blksM
	} else {
		p := alHead(ps)
		blk := func() any {
			m := alGet(blksM, p)
			if (m == nil) {
				return alVecRef(blocks, p)
			} else {
				return m
			}
		}()
		op := alGet(outM, p)
		term := xaAirBlkTerm(blk)
		top := alStr(xaAirTermOp(term))
		targs := xaAirTermArgs(term)
		nterm := func() any {
			if alEqual(top, "jump") {
				if (alTruthy(nth(0, alHead(op))) ||
					(!(pairp(targs) &&
						alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref")) &&
						alEqual(alGet(blkidx, xaAirVOpArg1(alHead(targs))), dstB)))) {
					return term
				} else {
					return xaAirMkTerm(
						"jump",
						[]any{[]any{alSym("blk-ref"), preName, xaAirVOpArg2(alHead(targs))}},
						xaAirTermSrc(term),
						xaAirTermAttrs(term),
					)
				}
			} else if alEqual(top, "br") {
				cOp := nth(0, targs)
				btOp := nth(1, targs)
				bfOp := nth(2, targs)
				bt := alGet(blkidx, xaAirVOpArg1(btOp))
				bf := alGet(blkidx, xaAirVOpArg1(bfOp))
				rt := (alEqual(bt, dstB) &&
					(!(alTruthy(nth(0, xaAirOptLSbposBrArmState(op, cOp, true, bt, bf, info))))))
				rf := (alEqual(bf, dstB) &&
					(!(alTruthy(nth(0, xaAirOptLSbposBrArmState(op, cOp, nil, bt, bf, info))))))
				if (alTruthy(rt) || alTruthy(rf)) {
					return xaAirMkTerm(
						"br",
						[]any{
							cOp,
							func() any { if alTruthy(rt) { return []any{alSym("blk-ref"), preName, xaAirVOpArg2(btOp)} }; return btOp }(),
							func() any { if alTruthy(rf) { return []any{alSym("blk-ref"), preName, xaAirVOpArg2(bfOp)} }; return bfOp }(),
						},
						xaAirTermSrc(term),
						xaAirTermAttrs(term),
					)
				} else {
					return term
				}
			} else {
				return term
			}
		}()
		return xaAirOptLSbposRedirPreds(
			alTail(ps),
			dstB,
			preName,
			blocks,
			outM,
			blkidx,
			info,
			func() any {
				if alEq(nterm, term) {
					return blksM
				} else {
					return alPut(blksM, p, xaAirMkBlk(
						xaAirBlkId(blk),
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						xaAirBlkInsts(blk),
						nterm,
						xaAirBlkAttrs(blk),
					))
				}
			}(),
		)
	}
}

// Finds the first loop-header sandbox-check block with mixed `sb == nil` (entry) and `sb == t` (back-edge)
// predecessors and peels a pre-check block on entry edges so back-edges skip `tc.load sandbox` (W12C).
// local
func xaAirOptLSbposTrySplitLoop(rpo any, blocks any, preds any, inM any, outM any, blkidx any, info any, nb any) any {
	if (rpo == nil) {
		return nil
	} else {
		b := alHead(rpo)
		st := alGet(inM, b)
		ps := alGet(preds, b)
		if ((b == 0) ||
			(st == nil) ||
			alTruthy(nth(0, st)) ||
			alEq(ps, alSym("handler")) ||
			(!pairp(ps)) ||
			(!pairp(alTail(ps)))) {
			return xaAirOptLSbposTrySplitLoop(alTail(rpo), blocks, preds, inM, outM, blkidx, info, nb)
		} else {
			blk := alVecRef(blocks, b)
			bn := xaAirBlkName(blk)
			insts := xaAirBlkInsts(blk)
			term := xaAirBlkTerm(blk)
			preName := alCat("__sbpre_", alStr(nb))
			trpName := alCat("__sbtrp_", alStr(nb))
			ppfx := alCat("__sbp_", alStr(nb), "_")
			vSb2 := alCat("__sbv_", alStr(nb))
			vEq2 := alCat("__sbe_", alStr(nb))
			if ((!(alLen(insts) == 2)) ||
				(term == nil) ||
				(!(alEqual(alStr(xaAirTermOp(term)), "br"))) ||
				alHas(blkidx, preName) ||
				alHas(blkidx, trpName)) {
				return xaAirOptLSbposTrySplitLoop(alTail(rpo), blocks, preds, inM, outM, blkidx, info, nb)
			} else {
				i0 := alVecRef(insts, 0)
				i1 := alVecRef(insts, 1)
				d0s := xaAirInstDsts(i0)
				d1s := xaAirInstDsts(i1)
				vsb := func() any { if (pairp(d0s) && (alTail(d0s) == nil)) { return xaAirVDstName(alHead(d0s)) }; return nil }()
				veq := func() any { if (pairp(d1s) && (alTail(d1s) == nil)) { return xaAirVDstName(alHead(d1s)) }; return nil }()
				targs := xaAirTermArgs(term)
				cOp := nth(0, targs)
				btOp := nth(1, targs)
				bfOp := nth(2, targs)
				if ((!(vsb == nil)) &&
					(!(veq == nil)) &&
					alTruthy(xaAirOptLSbposTcSbP(alStr(xaAirInstOp(i0)), xaAirInstArgs(i0), xaAirInstAttrs(i0))) &&
					alEqual(alStr(xaAirInstOp(i1)), "l.eq") &&
					alEqual(xaAirOptLSbposVarImm(xaAirInstArgs(i1), 2), vsb) &&
					alEq(xaAirVOpTag(cOp), alSym("var")) &&
					alEqual(xaAirVOpArg1(cOp), veq) &&
					alEq(xaAirVOpTag(btOp), alSym("blk-ref")) &&
					alEq(xaAirVOpTag(bfOp), alSym("blk-ref")) &&
					(!(alEqual(xaAirVOpArg1(btOp), bn))) &&
					(!(alEqual(xaAirVOpArg1(bfOp), bn))) &&
					(!(alEqual(xaAirVOpArg1(btOp), xaAirVOpArg1(bfOp)))) &&
					alTruthy(xaAirOptLSbposIsSbtrapBlkP(blocks, alGet(blkidx, xaAirVOpArg1(btOp)))) &&
					(!(alTruthy(xaAirOptLSbposOpsUse2P(xaAirVOpArg2(btOp), vsb, veq)))) &&
					(!(alTruthy(xaAirOptLSbposOpsUse2P(xaAirVOpArg2(bfOp), vsb, veq)))) &&
					(!(alTruthy(xaAirOptLSbposUsedOtherP(blocks, 0, nb, b, vsb, veq)))) &&
					(!(xaAirOptLSbposPredSbMix(ps, b, blocks, outM, blkidx, info, nil, nil) == nil)) &&
					(!(alTruthy(xaAirOptLSbposSsaClashP(blocks, 0, nb, ppfx, alLen(ppfx), vSb2, vEq2))))) {
					pp := xaAirOptLSbposMkPreParams(xaAirBlkParams(blk), ppfx, 0, nil, nil)
					pi0 := xaAirMkInst(
						[]any{[]any{vSb2, "i64"}},
						"l.tc.load",
						[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
						nil,
						nil,
						nil,
					)
					pi1 := xaAirMkInst(
						[]any{[]any{vEq2, "b1"}},
						"l.eq",
						[]any{[]any{alSym("var"), vSb2}, []any{alSym("imm-i"), 2}},
						nil,
						nil,
						nil,
					)
					pterm := xaAirMkTerm(
						"br",
						[]any{
							[]any{alSym("var"), vEq2},
							[]any{alSym("blk-ref"), trpName, nil},
							[]any{alSym("blk-ref"), bn, alTail(pp)},
						},
						nil,
						nil,
					)
					bPre := xaAirMkBlk(nb, preName, alHead(pp), xaAirListToVec([]any{pi0, pi1}), pterm, nil)
					bTrp := xaAirMkBlk(
						alWrap((nb + 1)),
						trpName,
						nil,
						xaAirListToVec(nil),
						xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "cap"}}, nil, nil),
						[]any{"cold"},
					)
					bNew := xaAirMkBlk(
						xaAirBlkId(blk),
						bn,
						xaAirBlkParams(blk),
						xaAirListToVec(nil),
						xaAirMkTerm("jump", []any{bfOp}, xaAirTermSrc(term), xaAirTermAttrs(term)),
						xaAirBlkAttrs(blk),
					)
					bm0 := xaAirOptLSbposRedirPreds(
						ps,
						b,
						preName,
						blocks,
						outM,
						blkidx,
						info,
						alPut(map[any]any{}, b, bNew),
					)
					merged := xaAirOptHMergeBlks(blocks, 0, nb, bm0, nil)
					return xaAirOptLAppendBlks(merged, 0, nb, []any{bPre, bTrp}, nil)
				} else {
					return xaAirOptLSbposTrySplitLoop(alTail(rpo), blocks, preds, inM, outM, blkidx, info, nb)
				}
			}
		}
	}
}

// Forward dataflow pass folding dominated `sandbox == 2` and `wp > 0` guards to compile-time b1 constants,
// plus W12C loop-header sandbox pre-check peeling when entry has `sb=nil` and back-edges prove `sb=t`.
func xaAirOptLSbPosCore(blocks any, blkidx any, rrOpt any, hasHnd any, hasHcase any) any {
	nb := alLen(blocks)
	if ((nb <= 1) || alTruthy(hasHcase)) {
		return alCons(blocks, nil)
	} else {
		rr := func() any { if (rrOpt == nil) { return xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) }; return rrOpt }()
		rpo := alHead(rr)
		info := xaAirOptLSbposPrescanRpo(
			rpo,
			blocks,
			nil,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
		)
		if (!(alTruthy(nth(0, info)))) {
			return alCons(blocks, nil)
		} else {
			preds := xaAirOptGvnPredsOpt(
				rpo,
				blocks,
				blkidx,
				map[any]any{},
				alOr(hasHnd, func() any { return hasHcase }),
			)
			if (preds == nil) {
				return alCons(blocks, nil)
			} else {
				initFixV := xaAirOptLSbposInitFixVParams(xaAirBlkParams(alVecRef(blocks, 0)), map[any]any{})
				initBot := xaAirOptLSbposBotInit(initFixV)
				fxp := xaAirOptLSbposFixpoint(
					0,
					12,
					rpo,
					blocks,
					preds,
					blkidx,
					info,
					initBot,
					map[any]any{},
					map[any]any{},
				)
				if (fxp == nil) {
					return alCons(blocks, nil)
				} else {
					inM := alHead(fxp)
					outM := alTail(fxp)
					blksM := xaAirOptLSbposRwRpo(rpo, blocks, inM, info, map[any]any{}, map[any]any{})
					if (alLen(blksM) > 0) {
						return alCons(xaAirOptHMergeBlks(blocks, 0, nb, blksM, nil), true)
					} else if (!(alTruthy(nth(6, info)))) {
						return alCons(blocks, nil)
					} else {
						cands := xaAirOptLSbposSplitCands(rpo, blocks, preds, inM, outM, blkidx, info, nil)
						s1 := func() any { if (cands == nil) { return nil }; return xaAirOptLSbposTrySplitLoop(cands, blocks, preds, inM, outM, blkidx, info, nb) }()
						sblks := func() any { if (alTruthy(s1) || (cands == nil)) { return s1 }; return xaAirOptLSbposTrySplitHdr(cands, blocks, preds, inM, outM, blkidx, info, nb) }()
						if (sblks == nil) {
							return alCons(blocks, nil)
						} else {
							return alCons(sblks, true)
						}
					}
				}
			}
		}
	}
}

// Find 0-based parameter slot index of `pname` in `bparams`, or -1 if absent.
// local
func xaAirOptLScParamPos(bparams any, pname any, j any) any {
	if (bparams == nil) {
		return -1
	} else if alEqual(xaAirVParamName(alHead(bparams)), pname) {
		return j
	} else {
		return xaAirOptLScParamPos(alTail(bparams), pname, alWrap((j + 1)))
	}
}

// Push every incoming `'var` argument at slot `j` across `edges` onto `(wl . m)` when not yet visited.
// local
func xaAirOptLScPushEdges(edges any, j any, wl any, m any) any {
	if (edges == nil) {
		return alCons(wl, m)
	} else {
		ea := alHead(edges)
		arg := func() any { if (j < xaListLen(ea)) { return nth(j, ea) }; return nil }()
		if ((!(arg == nil)) && alEq(xaAirVOpTag(arg), alSym("var"))) {
			an := xaAirVOpArg1(arg)
			if alHas(m, an) {
				return xaAirOptLScPushEdges(alTail(edges), j, wl, m)
			} else {
				return xaAirOptLScPushEdges(alTail(edges), j, alCons(an, wl), alPut(m, an, true))
			}
		} else {
			return xaAirOptLScPushEdges(alTail(edges), j, wl, m)
		}
	}
}

// Full O(V+E) backward worklist closure from mutating base vars across both `h.refine` origins and CFG block-param
// edges (`in-edges-m`), guaranteeing no single or composed substitution can feed an immutable value to `l.store.wb`,
// `l.memcpy`, or `l.memset`.
// local
func xaAirOptLScMutWl(wl any, m any, valtbl any, origBlocks any, inEdgesM any) any {
	if (wl == nil) {
		return m
	} else {
		vn := alHead(wl)
		rest := alTail(wl)
		ri := xaAirVRefineInfo(vn, valtbl, origBlocks)
		p1 := func() any { if ((!(ri == nil)) && (!(alHead(ri) == nil)) && (!(alHas(m, alHead(ri))))) { return alCons(alCons(alHead(ri), rest), alPut(m, alHead(ri), true)) }; return alCons(rest, m) }()
		ve := alGet(valtbl, vn)
		if ((!(ve == nil)) && alEqual(alStr(nth(5, ve)), "param")) {
			b := nth(3, ve)
			edges := alGet(inEdgesM, b)
			j := func() any { if (edges == nil) { return -1 }; return xaAirOptLScParamPos(xaAirBlkParams(alVecRef(origBlocks, b)), vn, 0) }()
			p2 := func() any { if (j >= 0) { return xaAirOptLScPushEdges(edges, j, alHead(p1), alTail(p1)) }; return p1 }()
			return xaAirOptLScMutWl(alHead(p2), alTail(p2), valtbl, origBlocks, inEdgesM)
		} else {
			return xaAirOptLScMutWl(alHead(p1), alTail(p1), valtbl, origBlocks, inEdgesM)
		}
	}
}

// Collect direct `'var` base operands of `l.store.wb`/`l.memcpy`/`l.memset` in instructions `[i, ni)` onto `(wl . m)`.
// local
func xaAirOptLScSeedInsts(insts any, i any, ni any, wl any, m any) any {
	if (i >= ni) {
		return alCons(wl, m)
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		args := xaAirInstArgs(ins)
		base := func() any {
			if alEqual(op, "l.store.wb") {
				return nth(1, xaAirVMemOperands(args))
			} else if (alEqual(op, "l.memcpy") || alEqual(op, "l.memset")) {
				if pairp(args) {
					return alHead(args)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		if ((!(base == nil)) && alEq(xaAirVOpTag(base), alSym("var"))) {
			bn := xaAirVOpArg1(base)
			if alHas(m, bn) {
				return xaAirOptLScSeedInsts(insts, alWrap((i + 1)), ni, wl, m)
			} else {
				return xaAirOptLScSeedInsts(insts, alWrap((i + 1)), ni, alCons(bn, wl), alPut(m, bn, true))
			}
		} else {
			return xaAirOptLScSeedInsts(insts, alWrap((i + 1)), ni, wl, m)
		}
	}
}

// Scan all blocks `[b, nb)` once to collect initial mutating base seeds.
// local
func xaAirOptLScSeedBlks(blocks any, b any, nb any, wl any, m any) any {
	if (b >= nb) {
		return alCons(wl, m)
	} else {
		is := xaAirBlkInsts(alVecRef(blocks, b))
		p := xaAirOptLScSeedInsts(is, 0, alLen(is), wl, m)
		return xaAirOptLScSeedBlks(blocks, alWrap((b + 1)), nb, alHead(p), alTail(p))
	}
}

// Compute once per function the backward closure of all SSA vars that can reach `l.store.wb`/`l.memcpy`/`l.memset`.
func xaAirOptLScBuildMutSet(origBlocks any, inEdgesM any, valtbl any) any {
	seeds := xaAirOptLScSeedBlks(origBlocks, 0, alLen(origBlocks), nil, map[any]any{})
	if (alHead(seeds) == nil) {
		return alTail(seeds)
	} else {
		return xaAirOptLScMutWl(alHead(seeds), alTail(seeds), valtbl, origBlocks, inEdgesM)
	}
}

// True when substituting `pname` with `root-nm` preserves AIR verifier immutability rules: always true for non-immutable
// values, and also true for immediate fixnum constants (`(facts fix)`) provided `pname` is not in `mut-m`.
func xaAirOptLScImmOkP(pname any, rootNm any, ve any, valtbl any, origBlocks any, mutM any) any {
	if (!(alTruthy(xaAirVValImmutableP(rootNm, valtbl, origBlocks)))) {
		return true
	} else {
		return alAnd(xaAirOptTagsHasP(nth(2, ve), "fix"), func() any { return (!(alHas(mutM, pname))) })
	}
}

