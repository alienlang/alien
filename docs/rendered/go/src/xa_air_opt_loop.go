// [Alien pure view (go) | 169 fns, 0 structs | 0 effectful]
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

// True when the function carries the `loop-opt` attribute that enables this pass.
func xaAirOptLoopEnabledP(fn any) any {
	return xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")
}

// True when an operand is a block reference.
func xaAirOptLoopRefP(a any) any {
	return (pairp(a) && alEq(alHead(a), alSym("blk-ref")))
}

// Integer value of an `imm-i` operand, or nil.
func xaAirOptLoopImm(a any) any {
	if (pairp(a) &&
		alEq(alHead(a), alSym("imm-i")) &&
		pairp(alTail(a)) &&
		numberp(nth(1, a)) &&
		(!(f64p(nth(1, a))))) {
		return nth(1, a)
	} else {
		return nil
	}
}

// Instruction defining SSA value `vn` (validated against the blocks), or nil for parameters and unknown names.
func xaAirOptLoopDef(vn any, fx any) any {
	site := xaAirOptLicmSite(vn, alVecRef(fx, 2), alVecRef(fx, 0))
	if (site == nil) {
		return nil
	} else {
		return nth(1, site)
	}
}

// Defining block id of SSA value `vn`, or nil.
func xaAirOptLoopDblk(vn any, fx any) any {
	site := xaAirOptLicmSite(vn, alVecRef(fx, 2), alVecRef(fx, 0))
	if (site == nil) {
		return nil
	} else {
		return nth(0, site)
	}
}

// Opcode string of the instruction defining operand `a`, or nil.
func xaAirOptLoopDefOp(a any, fx any) any {
	ins := func() any { if alTruthy(xaAirOptLicmVarP(a)) { return xaAirOptLoopDef(nth(1, a), fx) }; return nil }()
	if (ins == nil) {
		return nil
	} else {
		return xaAirOptLicmOpstr(xaAirInstOp(ins))
	}
}

// Operand list of the instruction defining operand `a`, or nil.
func xaAirOptLoopDefArgs(a any, fx any) any {
	ins := func() any { if alTruthy(xaAirOptLicmVarP(a)) { return xaAirOptLoopDef(nth(1, a), fx) }; return nil }()
	if (ins == nil) {
		return nil
	} else {
		return xaAirInstArgs(ins)
	}
}

// True when a fact list carries `(kind k)` for the kind string `k`.
func xaAirOptLoopKindP(facts any, k any) any {
	if (facts == nil) {
		return nil
	} else if (pairp(alHead(facts)) &&
		alEqual(alStr(alHead(alHead(facts))), "kind") &&
		pairp(alTail(alHead(facts))) &&
		alEqual(alStr(nth(1, alHead(facts))), k)) {
		return true
	} else {
		return xaAirOptLoopKindP(alTail(facts), k)
	}
}

// Index of the parameter named `vn` in a parameter list, or -1.
func xaAirOptLoopParamIdx(params any, vn any, k int64) any {
	if (params == nil) {
		return -1
	} else if alEqual(nth(0, alHead(params)), vn) {
		return k
	} else {
		return xaAirOptLoopParamIdx(alTail(params), vn, alWrap((k + 1)))
	}
}

// Fresh block name `base` + `sfx` + n not present in the block index or the `taken` map.
func xaAirOptLoopFreshBlk(base any, sfx any, n int64, blkidx any, taken any) any {
	cand := alCat(base, alCat(sfx, alStr(n)))
	if (alHas(blkidx, cand) || alHas(taken, cand)) {
		return xaAirOptLoopFreshBlk(base, sfx, alWrap((n + 1)), blkidx, taken)
	} else {
		return cand
	}
}

// Variable operands naming each parameter of a parameter list, in order.
func xaAirOptLoopParamVars(params any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopParamVars(alTail(params), alCons([]any{alSym("var"), nth(0, alHead(params))}, acc))
	}
}

// Number of code-emitting instructions (free re-tags and constants excluded) of the blocks `bids`.
func xaAirOptLoopNinsts(bids any, blocks any, acc int64) any {
	if (bids == nil) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, alHead(bids)))
		return xaAirOptLoopNinsts(alTail(bids), blocks, xaAirOptLoopNcost(insts, 0, alLen(insts), acc))
	}
}

// Adds the code-emitting instructions of insts[i..n) to a count.
func xaAirOptLoopNcost(insts any, i int64, n int64, acc int64) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirOptLoopNcost(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(xaAirOptLicmFreeOpP(xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i))))) { return acc }; return alWrap((acc + 1)) }(),
		)
	}
}

// Facts of a fact list without `len-of` entries (which would name values of another scope).
func xaAirOptLoopLocalFacts(facts any, acc any) any {
	if (facts == nil) {
		return reverse(acc)
	} else if (pairp(alHead(facts)) && alEqual(alStr(alHead(alHead(facts))), "len-of")) {
		return xaAirOptLoopLocalFacts(alTail(facts), acc)
	} else {
		return xaAirOptLoopLocalFacts(alTail(facts), alCons(alHead(facts), acc))
	}
}

// Block references of a terminator operand list (`blk-ref` operands and `sw-arm` targets), in order.
func xaAirOptLoopRefs(args any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		r := func() any {
			if alTruthy(xaAirOptLoopRefP(a)) {
				return a
			} else if (pairp(a) && alEq(alHead(a), alSym("sw-arm"))) {
				return nth(2, a)
			} else {
				return nil
			}
		}()
		return xaAirOptLoopRefs(
			alTail(args),
			func() any { if alTruthy(xaAirOptLoopRefP(r)) { return alCons(r, acc) }; return acc }(),
		)
	}
}

// Block references of a block's terminator.
func xaAirOptLoopBlkRefs(blk any) any {
	term := xaAirBlkTerm(blk)
	if (term == nil) {
		return nil
	} else {
		return xaAirOptLoopRefs(xaAirTermArgs(term), nil)
	}
}

// Block references among `refs` that target block `name`.
func xaAirOptLoopRefsTo(refs any, name any, acc any) any {
	if (refs == nil) {
		return reverse(acc)
	} else if alEqual(nth(1, alHead(refs)), name) {
		return xaAirOptLoopRefsTo(alTail(refs), name, alCons(alHead(refs), acc))
	} else {
		return xaAirOptLoopRefsTo(alTail(refs), name, acc)
	}
}

// Edge arguments of the single edge from block `blk` to block `name`, or 'no when there is not exactly one.
func xaAirOptLoopEdgeArgs(blk any, name any) any {
	rs := xaAirOptLoopRefsTo(xaAirOptLoopBlkRefs(blk), name, nil)
	if (pairp(rs) && (alTail(rs) == nil)) {
		return nth(2, alHead(rs))
	} else {
		return alSym("no")
	}
}

// Rewrites one block reference: its target renamed through `bmap`, and `extra` appended to its arguments when it
// targets `ext-name`.
func xaAirOptLoopRtRef(r any, bmap any, extName any, extra any) any {
	args := func() any { if alEqual(nth(1, r), extName) { return append(nth(2, r), extra) }; return nth(2, r) }()
	return []any{
		alSym("blk-ref"),
		func() any { if alHas(bmap, nth(1, r)) { return alGet(bmap, nth(1, r)) }; return nth(1, r) }(),
		args,
	}
}

// Rewrites the block references of a terminator operand list (see xa-air-opt-loop-rt-ref).
func xaAirOptLoopRtArgs(args any, bmap any, extName any, extra any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		na := func() any {
			if alTruthy(xaAirOptLoopRefP(a)) {
				return xaAirOptLoopRtRef(a, bmap, extName, extra)
			} else if (pairp(a) && alEq(alHead(a), alSym("sw-arm")) && alTruthy(xaAirOptLoopRefP(nth(2, a)))) {
				return []any{alSym("sw-arm"), nth(1, a), xaAirOptLoopRtRef(nth(2, a), bmap, extName, extra)}
			} else {
				return a
			}
		}()
		return xaAirOptLoopRtArgs(alTail(args), bmap, extName, extra, alCons(na, acc))
	}
}

// Terminator with its targets renamed through `bmap` and `extra` arguments appended on the edge to `ext-name`.
func xaAirOptLoopRtTerm(term any, bmap any, extName any, extra any) any {
	if (term == nil) {
		return term
	} else {
		return xaAirMkTerm(
			xaAirTermOp(term),
			xaAirOptLoopRtArgs(xaAirTermArgs(term), bmap, extName, extra, nil),
			xaAirTermSrc(term),
			xaAirTermAttrs(term),
		)
	}
}

// Block with a replaced instruction vector and terminator.
func xaAirOptLoopWith(blk any, insts any, term any) any {
	return xaAirMkBlk(
		xaAirBlkId(blk),
		xaAirBlkName(blk),
		xaAirBlkParams(blk),
		insts,
		term,
		xaAirBlkAttrs(blk),
	)
}

// Block whose terminator is renamed through `bmap` (see xa-air-opt-loop-rt-term).
func xaAirOptLoopRetarget(blk any, bmap any, extName any, extra any) any {
	return xaAirOptLoopWith(
		blk,
		xaAirBlkInsts(blk),
		xaAirOptLoopRtTerm(xaAirBlkTerm(blk), bmap, extName, extra),
	)
}

// `jump` terminator along block reference `r`.
func xaAirOptLoopJump(r any) any {
	return xaAirMkTerm("jump", []any{r}, nil, nil)
}

// True when every successor of the blocks `bids` other than the header lies in the loop body.
func xaAirOptLoopClosedP(bids any, h any, body any, blocks any, blkidx any) any {
	if (bids == nil) {
		return true
	} else if (alHead(bids) == h) {
		return xaAirOptLoopClosedP(alTail(bids), h, body, blocks, blkidx)
	} else if alTruthy(xaAirOptLoopRefsInP(xaAirOptLoopBlkRefs(alVecRef(blocks, alHead(bids))), body, blkidx)) {
		return xaAirOptLoopClosedP(alTail(bids), h, body, blocks, blkidx)
	} else {
		return nil
	}
}

// True when every block reference targets a body block.
func xaAirOptLoopRefsInP(refs any, body any, blkidx any) any {
	if (refs == nil) {
		return true
	} else if alHas(body, alGet(blkidx, nth(1, alHead(refs)))) {
		return xaAirOptLoopRefsInP(alTail(refs), body, blkidx)
	} else {
		return nil
	}
}

// Function context #(blocks blkidx valtbl preds-m rpo idom hm rn), or nil when the function has no natural loop.
func xaAirOptLoopFcx(fn any) any {
	blocks := xaAirFnBlocks(fn)
	blkidx := xaAirFnBlkidx(fn)
	pri := xaAirOptBlksPri(blocks, blkidx)
	rpo := nth(1, pri)
	idom := nth(2, pri)
	hm := xaAirOptLicmBackedges(rpo, blocks, blkidx, idom, map[any]any{})
	if (alLen(hm) == 0) {
		return nil
	} else {
		return []any{
			blocks,
			blkidx,
			xaAirFnValtbl(fn),
			nth(0, pri),
			rpo,
			idom,
			hm,
			xaAirOptBuildRpoNum(rpo, 0, map[any]any{}),
		}
	}
}

// True when a non-header block of `bids` is itself a loop header (the loop is not innermost).
func xaAirOptLoopNestedP(bids any, h any, hm any) any {
	if (bids == nil) {
		return nil
	} else if ((!(alHead(bids) == h)) && alHas(hm, alHead(bids))) {
		return true
	} else {
		return xaAirOptLoopNestedP(alTail(bids), h, hm)
	}
}

// Canonical innermost loop #(h body bids latch pre hname latch-args pre-args) for header `h`, or nil. `pre` is the
// unique outside predecessor, or 'entry for an entry-block header (which needs a preheader before any rewrite).
func xaAirOptLoopRec(h any, fx any) any {
	blocks := alVecRef(fx, 0)
	predsM := alVecRef(fx, 3)
	latches := alGet(alVecRef(fx, 6), h)
	body := xaAirOptLicmBodyWl(latches, alPut(map[any]any{}, h, true), predsM, alVecRef(fx, 7))
	bids := xaAirOptLicmBodyOrder(alVecRef(fx, 4), body, nil)
	outs := xaAirOptLicmOutsidePreds(alGet(predsM, h), body, nil)
	hname := xaAirBlkName(alVecRef(blocks, h))
	pre := func() any {
		if (h == 0) {
			if (outs == nil) {
				return alSym("entry")
			} else {
				return nil
			}
		} else if (pairp(outs) && (alTail(outs) == nil)) {
			return alHead(outs)
		} else {
			return nil
		}
	}()
	la := func() any { if (pairp(latches) && (alTail(latches) == nil)) { return xaAirOptLoopEdgeArgs(alVecRef(blocks, alHead(latches)), hname) }; return alSym("no") }()
	pa := func() any { if numberp(pre) { return xaAirOptLoopEdgeArgs(alVecRef(blocks, pre), hname) }; return nil }()
	if ((pre == nil) ||
		alEq(la, alSym("no")) ||
		alEq(pa, alSym("no")) ||
		(xaListLen(bids) > 24) ||
		alTruthy(xaAirOptLoopNestedP(bids, h, alVecRef(fx, 6)))) {
		return nil
	} else {
		return []any{h, body, bids, alHead(latches), pre, hname, la, pa}
	}
}

// True when header parameter `vn` (at index k) is passed back unchanged by the latch.
func xaAirOptLoopInvParamP(vn any, lp any, fx any) any {
	k := xaAirOptLoopParamIdx(xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0))), vn, 0)
	return ((k >= 0) && alEqual(nth(k, alVecRef(lp, 6)), []any{alSym("var"), vn}))
}

// Fresh materialization state over the `taken` name map.
func xaAirOptLoopMs(taken any) any {
	return []any{nil, taken, map[any]any{}}
}

// Appends `(= (fresh dty) (op args...))` to the state: returns (operand . state).
func xaAirOptLoopEmit(ms any, base any, dty any, op any, args any, fx any) any {
	nn := xaAirOptLicmFresh(base, "_lv", 0, alVecRef(fx, 2), alVecRef(ms, 1))
	return alCons([]any{alSym("var"), nn}, []any{
		alCons(xaAirMkInst([]any{[]any{nn, dty}}, op, args, nil, nil, nil), alVecRef(ms, 0)),
		alPut(alVecRef(ms, 1), nn, true),
		alVecRef(ms, 2),
	})
}

// Appends a two-destination instruction `(= (fresh1 dty1) (fresh2 dty2) (op args...))` to the state: returns
// (list op1 op2 state).
func xaAirOptLoopEmit2(ms any, b1 any, t1 any, b2 any, t2 any, op any, args any, fx any) any {
	n1 := xaAirOptLicmFresh(b1, "_lv", 0, alVecRef(fx, 2), alVecRef(ms, 1))
	tk1 := alPut(alVecRef(ms, 1), n1, true)
	n2 := xaAirOptLicmFresh(b2, "_lv", 0, alVecRef(fx, 2), tk1)
	return []any{
		[]any{alSym("var"), n1},
		[]any{alSym("var"), n2},
		[]any{
			alCons(xaAirMkInst([]any{[]any{n1, t1}, []any{n2, t2}}, op, args, nil, nil, nil), alVecRef(ms, 0)),
			alPut(tk1, n2, true),
			alVecRef(ms, 2),
		},
	}
}

// True when `b` is a `b1` value and emits `(= (notb b1) (l.eq (l.zext i64 b) 0))`: returns (operand . state).
func xaAirOptLoopNotB1(b any, ms any, fx any) any {
	z := xaAirOptLoopEmit(ms, "lv_ovz", "i64", "l.zext", []any{[]any{alSym("imm-type"), "i64"}, b}, fx)
	return xaAirOptLoopEmit(
		alTail(z),
		"lv_no",
		"b1",
		"l.eq",
		[]any{alHead(z), []any{alSym("imm-i"), 0}},
		fx,
	)
}

// True when `(l.load (type i64) V (i off))` reads the immutable length word of a packed vector (off 3) or string
// (off 6) whose kind V's facts prove.
func xaAirOptLoopLenLoadP(op any, args any, fx any) any {
	return alAnd(
		alEqual(op, "l.load"),
		func() any {
			return alAnd(
				(xaListLen(args) == 3),
				func() any {
					return alAnd(
						pairp(nth(0, args)),
						func() any {
							return alAnd(
								alEq(alHead(nth(0, args)), alSym("imm-type")),
								func() any {
									return alAnd(
										alEqual(alStr(nth(1, nth(0, args))), "i64"),
										func() any {
											return alAnd(
												xaAirOptLicmVarP(nth(1, args)),
												func() any {
													return func() any {
														f := xaAirOptLicmFactsOf(nth(1, nth(1, args)), alVecRef(fx, 2))
														off := xaAirOptLoopImm(nth(2, args))
														return alOr(
															alAnd(alEqual(off, 3), func() any { return xaAirOptLicmPvecKindP(f) }),
															func() any {
																return alAnd(alEqual(off, 6), func() any { return xaAirOptLoopKindP(f, "string") })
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
}

// True when a fact list carries `(len-of V)` where V is a proven packed vector or string that is loop invariant.
func xaAirOptLoopLenFactP(facts any, lp any, fx any) any {
	if (facts == nil) {
		return nil
	} else if (pairp(alHead(facts)) &&
		alEqual(alStr(alHead(alHead(facts))), "len-of") &&
		pairp(alTail(alHead(facts)))) {
		vn := nth(1, alHead(facts))
		vf := xaAirOptLicmFactsOf(vn, alVecRef(fx, 2))
		if ((alTruthy(xaAirOptLicmPvecKindP(vf)) || alTruthy(xaAirOptLoopKindP(vf, "string"))) &&
			alTruthy(xaAirOptLoopInvP([]any{alSym("var"), vn}, lp, fx))) {
			return true
		} else {
			return xaAirOptLoopLenFactP(alTail(facts), lp, fx)
		}
	} else {
		return xaAirOptLoopLenFactP(alTail(facts), lp, fx)
	}
}

// True when variable operand `n` is an immutable length word of a loop-invariant packed vector or string (either
// directly loaded or carrying a propagated `(len-of V)` fact).
func xaAirOptLoopLenP(n any, lp any, fx any) any {
	return alAnd(
		xaAirOptLicmVarP(n),
		func() any {
			return alAnd(
				func() any {
					ni := xaAirOptLoopDef(nth(1, n), fx)
					return alOr(
						alAnd(
							(!(ni == nil)),
							func() any {
								return xaAirOptLoopLenLoadP(xaAirOptLicmOpstr(xaAirInstOp(ni)), xaAirInstArgs(ni), fx)
							},
						),
						func() any {
							return xaAirOptLoopLenFactP(xaAirOptLicmFactsOf(nth(1, n), alVecRef(fx, 2)), lp, fx)
						},
					)
				}(),
				func() any {
					return xaAirOptLoopInvP(n, lp, fx)
				},
			)
		},
	)
}

// Materializes operand `a` at the loop entry: (operand . state), or nil when `a` varies in the loop.
func xaAirOptLoopMat(a any, lp any, fx any, am any, ms any, d int64) any {
	if (!alTruthy(xaAirOptLicmVarP(a))) {
		return alCons(a, ms)
	} else if (d > 6) {
		return nil
	} else if alHas(alVecRef(ms, 2), nth(1, a)) {
		return alCons(alGet(alVecRef(ms, 2), nth(1, a)), ms)
	} else {
		return xaAirOptLoopMatVar(nth(1, a), lp, fx, am, ms, d)
	}
}

// Variable case of xa-air-opt-loop-mat: outside values stay, invariant header parameters map through `am`, and pure
// or length-word instructions of the body are re-emitted over materialized operands.
func xaAirOptLoopMatVar(vn any, lp any, fx any, am any, ms any, d any) any {
	site := xaAirOptLicmSite(vn, alVecRef(fx, 2), alVecRef(fx, 0))
	if (site == nil) {
		return nil
	} else if (!(alHas(alVecRef(lp, 1), nth(0, site)))) {
		return alCons([]any{alSym("var"), vn}, ms)
	} else if (!(nth(1, site) == nil)) {
		return xaAirOptLoopMatIns(nth(1, site), lp, fx, am, ms, d)
	} else if ((nth(0, site) == alVecRef(lp, 0)) &&
		alHas(am, vn) &&
		alTruthy(xaAirOptLoopInvParamP(vn, lp, fx))) {
		return alCons(alGet(am, vn), ms)
	} else {
		return nil
	}
}

// True unless `(l.val.bits A)` reads a `val` not proven a non-pointer in a loop with a safepoint (or an unknown or
// region op): the raw bits of a heap pointer taken at the loop entry go stale once the loop moves the object, the
// same rule as LICM (xa-air-opt-licm-stable-p hoists raw `val` bits out of safepoint loops only for non-pointers).
func xaAirOptLoopBitsOkP(op any, args any, lp any, fx any) any {
	return alOr(
		(!(alEqual(op, "l.val.bits"))),
		func() any {
			return alOr(
				alAnd(
					pairp(args),
					func() any {
						return alAnd(
							xaAirOptLicmVarP(alHead(args)),
							func() any {
								return xaAirOptLicmNonptrFactsP(xaAirOptLicmFactsOf(nth(1, alHead(args)), alVecRef(fx, 2)))
							},
						)
					},
				),
				func() any {
					return func() any {
						blocks := alVecRef(fx, 0)
						sum := xaAirOptLicmSummary(
							alVecRef(lp, 2),
							xaAirOptLicmBmInit(blocks, 0, alLen(blocks), map[any]any{}),
							blocks,
							[]any{nil, nil, nil},
						)
						return (!(alTruthy(nth(0, sum)) || alTruthy(nth(2, sum))))
					}()
				},
			)
		},
	)
}

// Instruction case of xa-air-opt-loop-mat (single non-`b1`, non-`ptr` result; total pure op or length word; raw
// bits only of a proven non-pointer).
func xaAirOptLoopMatIns(ins any, lp any, fx any, am any, ms any, d any) any {
	op := xaAirOptLicmOpstr(xaAirInstOp(ins))
	dsts := xaAirInstDsts(ins)
	dty := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return nth(1, alHead(dsts)) }; return nil }()
	args := xaAirInstArgs(ins)
	if (!(stringp(dty) &&
		(!(alEqual(dty, "b1"))) &&
		(!(alEqual(dty, "ptr"))) &&
		alTruthy(xaAirOptLoopBitsOkP(op, args, lp, fx)) &&
		(alEq(xaAirOptLicmOpClass(op), alSym("pure")) || alTruthy(xaAirOptLoopLenLoadP(op, args, fx))))) {
		return nil
	} else {
		r := xaAirOptLoopMatArgs(args, lp, fx, am, ms, alWrap((d + 1)), nil)
		if (r == nil) {
			return nil
		} else {
			e := xaAirOptLoopEmit(alTail(r), nth(0, alHead(dsts)), dty, xaAirInstOp(ins), alHead(r), fx)
			ms2 := alTail(e)
			return alCons(alHead(e), []any{
				alVecRef(ms2, 0),
				alVecRef(ms2, 1),
				alPut(alVecRef(ms2, 2), nth(0, alHead(dsts)), alHead(e)),
			})
		}
	}
}

// Materializes an operand list: (operands . state), or nil when any operand varies.
func xaAirOptLoopMatArgs(args any, lp any, fx any, am any, ms any, d any, acc any) any {
	if (args == nil) {
		return alCons(reverse(acc), ms)
	} else {
		r := xaAirOptLoopMat(alHead(args), lp, fx, am, ms, d)
		if (r == nil) {
			return nil
		} else {
			return xaAirOptLoopMatArgs(alTail(args), lp, fx, am, alTail(r), d, alCons(alHead(r), acc))
		}
	}
}

// True when operand `a` is loop invariant (a dry materialization succeeds).
func xaAirOptLoopInvP(a any, lp any, fx any) any {
	return (!(xaAirOptLoopMat(a, lp, fx, xaAirOptLoopIdentityAm(lp, fx), xaAirOptLoopMs(map[any]any{}), 0) == nil))
}

// Parameter map sending each header parameter to itself (for invariance probes).
func xaAirOptLoopIdentityAm(lp any, fx any) any {
	return xaAirOptLoopAmFrom(
		xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0))),
		xaAirOptLoopParamVars(xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0))), nil),
		map[any]any{},
	)
}

// Map from each parameter name to the operand at the same position of `ops`.
func xaAirOptLoopAmFrom(params any, ops any, m any) any {
	if ((params == nil) || (ops == nil)) {
		return m
	} else {
		return xaAirOptLoopAmFrom(alTail(params), alTail(ops), alPut(m, nth(0, alHead(params)), alHead(ops)))
	}
}

// Header guard (cname x-opnd l-opnd t-ref e-ref): `br c T E` ending the header with c = `l.lt X L` (or `l.gt L X`)
// defined in the header, T in the body with the header as its only predecessor, E outside, L invariant; else nil.
func xaAirOptLoopGuard(lp any, fx any) any {
	h := alVecRef(lp, 0)
	term := xaAirBlkTerm(alVecRef(alVecRef(fx, 0), h))
	args := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if (!((!(term == nil)) &&
		alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
		(xaListLen(args) == 3) &&
		alTruthy(xaAirOptLicmVarP(nth(0, args))) &&
		alTruthy(xaAirOptLoopRefP(nth(1, args))) &&
		alTruthy(xaAirOptLoopRefP(nth(2, args))))) {
		return nil
	} else {
		blkidx := alVecRef(fx, 1)
		ti := alGet(blkidx, nth(1, nth(1, args)))
		ei := alGet(blkidx, nth(1, nth(2, args)))
		cn := nth(1, nth(0, args))
		cop := func() any { if alEqual(xaAirOptLoopDblk(cn, fx), h) { return xaAirOptLoopDefOp(nth(0, args), fx) }; return nil }()
		ca := xaAirOptLoopDefArgs(nth(0, args), fx)
		tps := func() any { if numberp(ti) { return alGet(alVecRef(fx, 3), ti) }; return nil }()
		xl := func() any {
			if alEqual(cop, "l.lt") {
				return []any{nth(0, ca), nth(1, ca)}
			} else if alEqual(cop, "l.gt") {
				return []any{nth(1, ca), nth(0, ca)}
			} else {
				return nil
			}
		}()
		if ((!(xl == nil)) &&
			numberp(ti) &&
			numberp(ei) &&
			alHas(alVecRef(lp, 1), ti) &&
			(!(alHas(alVecRef(lp, 1), ei))) &&
			pairp(tps) &&
			(alTail(tps) == nil) &&
			(alHead(tps) == h) &&
			alTruthy(xaAirOptLoopInvP(nth(1, xl), lp, fx))) {
			return []any{cn, nth(0, xl), nth(1, xl), nth(1, args), nth(2, args)}
		} else {
			return nil
		}
	}
}

// True when operand `a` is the IV value X of parameter `p`: `(l.val.bits p)` for a tagged p, p itself otherwise.
func xaAirOptLoopXP(a any, p any, pval any, fx any) any {
	if alTruthy(pval) {
		return (alEqual(xaAirOptLoopDefOp(a, fx), "l.val.bits") &&
			alEqual(alHead(xaAirOptLoopDefArgs(a, fx)), []any{alSym("var"), p}))
	} else {
		return alEqual(a, []any{alSym("var"), p})
	}
}

// Step c of `(l.add X (i c))` or `(l.add (i c) X)` over the IV value of `p`, or nil (c > 0, below 2^20, a
// multiple of 8 when p is tagged).
func xaAirOptLoopAddStep(op any, args any, p any, pval any, fx any) any {
	c0 := func() any { if (xaListLen(args) == 2) { return xaAirOptLoopImm(nth(1, args)) }; return nil }()
	c1 := func() any { if (xaListLen(args) == 2) { return xaAirOptLoopImm(nth(0, args)) }; return nil }()
	c := func() any {
		if (numberp(c0) && alTruthy(xaAirOptLoopXP(nth(0, args), p, pval, fx))) {
			return c0
		} else if (numberp(c1) && alTruthy(xaAirOptLoopXP(nth(1, args), p, pval, fx))) {
			return c1
		} else {
			return nil
		}
	}()
	if ((alEqual(op, "l.add") || alEqual(op, "l.add.ovf")) &&
		numberp(c) &&
		(c > 0) &&
		(c < 1048576) &&
		((!alTruthy(pval)) || ((c & 7) == 0))) {
		return c
	} else {
		return nil
	}
}

// Step of a plain-add latch value `u` of the IV `p`: `(l.add X (i c))`, or `(l.fix.word w)` of one for tagged p.
func xaAirOptLoopPlainStep(u any, p any, pval any, fx any) any {
	if (!alTruthy(xaAirOptLicmVarP(u))) {
		return nil
	} else if (!alTruthy(pval)) {
		if alEqual(xaAirOptLoopDefOp(u, fx), "l.add") {
			return xaAirOptLoopAddStep("l.add", xaAirOptLoopDefArgs(u, fx), p, nil, fx)
		} else {
			return nil
		}
	} else if alEqual(xaAirOptLoopDefOp(u, fx), "l.fix.word") {
		w := alHead(xaAirOptLoopDefArgs(u, fx))
		if alEqual(xaAirOptLoopDefOp(w, fx), "l.add") {
			return xaAirOptLoopAddStep("l.add", xaAirOptLoopDefArgs(w, fx), p, true, fx)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Classifies one incoming edge `q -> M` of an overflow-merge latch value: ('fast c flag) for `(l.fix.word w)` of a
// `l.add.ovf` result, ('slow r flag) when q is reached only from the true arm of `br flag` in block r, else nil.
func xaAirOptLoopOvfEdge(q any, mname any, j any, lp any, p any, fx any) any {
	blocks := alVecRef(fx, 0)
	al := xaAirOptLoopEdgeArgs(alVecRef(blocks, q), mname)
	a := func() any { if (alEq(al, alSym("no")) || (j >= xaListLen(al))) { return nil }; return nth(j, al) }()
	w := func() any { if alEqual(xaAirOptLoopDefOp(a, fx), "l.fix.word") { return alHead(xaAirOptLoopDefArgs(a, fx)) }; return nil }()
	wi := func() any { if alTruthy(xaAirOptLicmVarP(w)) { return xaAirOptLoopDef(nth(1, w), fx) }; return nil }()
	wds := func() any { if (wi == nil) { return nil }; return xaAirInstDsts(wi) }()
	qps := alGet(alVecRef(fx, 3), q)
	if ((!(wi == nil)) &&
		(xaListLen(wds) == 2) &&
		alEqual(nth(0, alHead(wds)), nth(1, w)) &&
		numberp(xaAirOptLoopAddStep(xaAirOptLicmOpstr(xaAirInstOp(wi)), xaAirInstArgs(wi), p, true, fx)) &&
		alEqual(xaAirOptLicmOpstr(xaAirInstOp(wi)), "l.add.ovf")) {
		return []any{
			alSym("fast"),
			xaAirOptLoopAddStep("l.add.ovf", xaAirInstArgs(wi), p, true, fx),
			nth(0, nth(1, wds)),
		}
	} else if (pairp(qps) &&
		(alTail(qps) == nil) &&
		alHas(alVecRef(lp, 1), alHead(qps)) &&
		(!(alHead(qps) == alVecRef(lp, 0)))) {
		return xaAirOptLoopSlowEdge(q, alHead(qps), blocks)
	} else {
		return nil
	}
}

// ('slow r flag) when block r ends in `br flag Q X` whose true arm is block q and false arm another block.
func xaAirOptLoopSlowEdge(q any, r any, blocks any) any {
	term := xaAirBlkTerm(alVecRef(blocks, r))
	args := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	qn := xaAirBlkName(alVecRef(blocks, q))
	if ((!(term == nil)) &&
		alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
		(xaListLen(args) == 3) &&
		alTruthy(xaAirOptLicmVarP(nth(0, args))) &&
		alTruthy(xaAirOptLoopRefP(nth(1, args))) &&
		alTruthy(xaAirOptLoopRefP(nth(2, args))) &&
		alEqual(nth(1, nth(1, args)), qn) &&
		(!(alEqual(nth(1, nth(2, args)), qn)))) {
		return []any{alSym("slow"), r, nth(1, nth(0, args))}
	} else {
		return nil
	}
}

// Folds the edge classes of an overflow-merge latch value into (c flag slow-rs), or nil when inconsistent.
func xaAirOptLoopOvfFold(qs any, mname any, j any, lp any, p any, fx any, c any, flag any, rs any) any {
	if (qs == nil) {
		if (numberp(c) && (!(flag == nil))) {
			return []any{c, flag, rs}
		} else {
			return nil
		}
	} else {
		e := func() any { if alHas(alVecRef(lp, 1), alHead(qs)) { return xaAirOptLoopOvfEdge(alHead(qs), mname, j, lp, p, fx) }; return nil }()
		if (e == nil) {
			return nil
		} else if alEq(nth(0, e), alSym("fast")) {
			if (((c == nil) || alEqual(c, nth(1, e))) && ((flag == nil) || alEqual(flag, nth(2, e)))) {
				return xaAirOptLoopOvfFold(alTail(qs), mname, j, lp, p, fx, nth(1, e), nth(2, e), rs)
			} else {
				return nil
			}
		} else if ((flag == nil) || alEqual(flag, nth(2, e))) {
			return xaAirOptLoopOvfFold(alTail(qs), mname, j, lp, p, fx, c, nth(2, e), alCons(nth(1, e), rs))
		} else {
			return nil
		}
	}
}

// Overflow-merge step (c slow-rs) of a tagged latch value `u` that is a body block parameter, or nil.
func xaAirOptLoopOvfStep(u any, lp any, p any, fx any) any {
	site := func() any { if alTruthy(xaAirOptLicmVarP(u)) { return xaAirOptLicmSite(nth(1, u), alVecRef(fx, 2), alVecRef(fx, 0)) }; return nil }()
	m := func() any { if (pairp(site) && (nth(1, site) == nil)) { return nth(0, site) }; return nil }()
	if ((m == nil) || (m == alVecRef(lp, 0)) || (!(alHas(alVecRef(lp, 1), m)))) {
		return nil
	} else {
		mblk := alVecRef(alVecRef(fx, 0), m)
		j := xaAirOptLoopParamIdx(xaAirBlkParams(mblk), nth(1, u), 0)
		r := xaAirOptLoopOvfFold(alGet(alVecRef(fx, 3), m), xaAirBlkName(mblk), j, lp, p, fx, nil, nil, nil)
		if (r == nil) {
			return nil
		} else {
			return []any{nth(0, r), nth(2, r)}
		}
	}
}

// Induction record #(pidx pname pval x l c t-ref e-ref form slow-rs cname) of a canonical loop, or nil. A tagged IV
// must carry the `fix` fact: its raw bits then never move under a GC, so every `(l.val.bits p)` agrees.
func xaAirOptLoopIv(lp any, fx any) any {
	g := xaAirOptLoopGuard(lp, fx)
	h := alVecRef(lp, 0)
	hps := xaAirBlkParams(alVecRef(alVecRef(fx, 0), h))
	x := func() any { if (g == nil) { return nil }; return nth(1, g) }()
	xop := xaAirOptLoopDefOp(x, fx)
	pv := func() any {
		if (!alTruthy(xaAirOptLicmVarP(x))) {
			return nil
		} else if alEqual(xop, "l.val.bits") {
			return alHead(xaAirOptLoopDefArgs(x, fx))
		} else {
			return x
		}
	}()
	pn := func() any { if alTruthy(xaAirOptLicmVarP(pv)) { return nth(1, pv) }; return nil }()
	k := func() any { if (pn == nil) { return -1 }; return xaAirOptLoopParamIdx(hps, pn, 0) }()
	pty := func() any { if (k < 0) { return nil }; return nth(1, nth(k, hps)) }()
	pval := alEqual(pty, "val")
	if ((k < 0) ||
		(!(alTruthy(pval) || alEqual(pty, "i64"))) ||
		(alTruthy(pval) &&
			(!(alEqual(xop, "l.val.bits") && alTruthy(xaAirOptLicmTagP(nth(2, nth(k, hps)), "fix")))))) {
		return nil
	} else {
		u := nth(k, alVecRef(lp, 6))
		c0 := xaAirOptLoopPlainStep(u, pn, pval, fx)
		ov := func() any { if (numberp(c0) || (!alTruthy(pval))) { return nil }; return xaAirOptLoopOvfStep(u, lp, pn, fx) }()
		if numberp(c0) {
			return []any{k, pn, pval, x, nth(2, g), c0, nth(3, g), nth(4, g), alSym("add"), nil, nth(0, g)}
		} else if pairp(ov) {
			return []any{
				k,
				pn,
				pval,
				x,
				nth(2, g),
				nth(0, ov),
				nth(3, g),
				nth(4, g),
				alSym("ovf"),
				nth(1, ov),
				nth(0, g),
			}
		} else {
			return nil
		}
	}
}

// Adds fresh names for the parameters or instruction destinations `ds` to the value map: returns (vmap . taken).
func xaAirOptLoopNameVals(ds any, fx any, vmap any, taken any) any {
	if (ds == nil) {
		return alCons(vmap, taken)
	} else {
		nn := xaAirOptLicmFresh(nth(0, alHead(ds)), "_lc", 0, alVecRef(fx, 2), taken)
		return xaAirOptLoopNameVals(
			alTail(ds),
			fx,
			alPut(vmap, nth(0, alHead(ds)), []any{alSym("var"), nn}),
			alPut(taken, nn, true),
		)
	}
}

// Adds fresh names for the destinations of insts[i..n) to the value map: returns (vmap . taken).
func xaAirOptLoopNameInsts(insts any, i int64, n int64, fx any, vmap any, taken any) any {
	if (i >= n) {
		return alCons(vmap, taken)
	} else {
		r := xaAirOptLoopNameVals(xaAirInstDsts(alVecRef(insts, i)), fx, vmap, taken)
		return xaAirOptLoopNameInsts(insts, alWrap((i + 1)), n, fx, alHead(r), alTail(r))
	}
}

// Fresh block and value names for a clone of `blks` (block records): returns #(bmap vmap taken).
func xaAirOptLoopNameBlks(blks any, fx any, sfx any, bmap any, vmap any, taken any) any {
	if (blks == nil) {
		return []any{bmap, vmap, taken}
	} else {
		blk := alHead(blks)
		bn := xaAirOptLoopFreshBlk(xaAirBlkName(blk), sfx, 0, alVecRef(fx, 1), taken)
		r1 := xaAirOptLoopNameVals(xaAirBlkParams(blk), fx, vmap, alPut(taken, bn, true))
		insts := xaAirBlkInsts(blk)
		r2 := xaAirOptLoopNameInsts(insts, 0, alLen(insts), fx, alHead(r1), alTail(r1))
		return xaAirOptLoopNameBlks(
			alTail(blks),
			fx,
			sfx,
			alPut(bmap, xaAirBlkName(blk), bn),
			alHead(r2),
			alTail(r2),
		)
	}
}

// Destinations or parameters renamed through the value map.
func xaAirOptLoopRenDs(ds any, vmap any, acc any) any {
	if (ds == nil) {
		return reverse(acc)
	} else {
		d := alHead(ds)
		return xaAirOptLoopRenDs(
			alTail(ds),
			vmap,
			alCons(func() any { if alHas(vmap, nth(0, d)) { return alCons(nth(1, alGet(vmap, nth(0, d))), alTail(d)) }; return d }(), acc),
		)
	}
}

// Block parameters renamed through the value map, their `len-of` facts rewritten too.
func xaAirOptLoopRenParams(ps any, vmap any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		nn := func() any { if alHas(vmap, nth(0, p)) { return nth(1, alGet(vmap, nth(0, p))) }; return nth(0, p) }()
		return xaAirOptLoopRenParams(
			alTail(ps),
			vmap,
			alCons(func() any { if pairp(alTail(alTail(p))) { return []any{nn, nth(1, p), xaAirOptSubstFacts(nth(2, p), vmap, nil)} }; return alCons(nn, alTail(p)) }(), acc),
		)
	}
}

// Instructions of a cloned block: operands substituted and destinations renamed.
func xaAirOptLoopRenInsts(insts any, i int64, n int64, vmap any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := xaAirOptSubstInst(alVecRef(insts, i), vmap)
		return xaAirOptLoopRenInsts(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			alCons(xaAirMkInst(
				xaAirOptLoopRenDs(xaAirInstDsts(ins), vmap, nil),
				xaAirInstOp(ins),
				xaAirInstArgs(ins),
				xaAirInstFacts(ins),
				xaAirInstSrc(ins),
				xaAirInstAttrs(ins),
			), acc),
		)
	}
}

// Clone of one block under (bmap vmap): renamed parameters, instructions, edge arguments and in-loop targets.
func xaAirOptLoopCloneBlk(blk any, bmap any, vmap any) any {
	insts := xaAirBlkInsts(blk)
	return xaAirMkBlk(
		-1,
		alGet(bmap, xaAirBlkName(blk)),
		xaAirOptLoopRenParams(xaAirBlkParams(blk), vmap, nil),
		xaAirOptLoopRenInsts(insts, 0, alLen(insts), vmap, nil),
		xaAirOptLoopRtTerm(xaAirOptSubstTerm(xaAirBlkTerm(blk), vmap), bmap, nil, nil),
		xaAirBlkAttrs(blk),
	)
}

// Clones the blocks `blks`: returns #(new-blocks bmap vmap taken), new blocks in the order of `blks`.
func xaAirOptLoopClone(blks any, fx any, sfx any, taken any) any {
	nm := xaAirOptLoopNameBlks(blks, fx, sfx, map[any]any{}, map[any]any{}, taken)
	return []any{
		xaAirOptLoopCloneList(blks, alVecRef(nm, 0), alVecRef(nm, 1), nil),
		alVecRef(nm, 0),
		alVecRef(nm, 1),
		alVecRef(nm, 2),
	}
}

// Tail-recursive list loop of xa-air-opt-loop-clone.
func xaAirOptLoopCloneList(blks any, bmap any, vmap any, acc any) any {
	if (blks == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopCloneList(
			alTail(blks),
			bmap,
			vmap,
			alCons(xaAirOptLoopCloneBlk(alHead(blks), bmap, vmap), acc),
		)
	}
}

// Current block records of `bids` from the working replacement map `rm` (falling back to the original blocks).
func xaAirOptLoopCurBlks(bids any, rm any, blocks any, acc any) any {
	if (bids == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopCurBlks(
			alTail(bids),
			rm,
			blocks,
			alCons(func() any { if alHas(rm, alHead(bids)) { return alGet(rm, alHead(bids)) }; return alVecRef(blocks, alHead(bids)) }(), acc),
		)
	}
}

// Replaces, in a block list, the block named `name` by the block record `nblk`.
func xaAirOptLoopReplaceNamed(blks any, name any, nblk any, acc any) any {
	if (blks == nil) {
		return reverse(acc)
	} else if alEqual(xaAirBlkName(alHead(blks)), name) {
		return xaAirOptLoopReplaceNamed(alTail(blks), name, nblk, alCons(nblk, acc))
	} else {
		return xaAirOptLoopReplaceNamed(alTail(blks), name, nblk, alCons(alHead(blks), acc))
	}
}

// Block named `name` in a block list, or nil.
func xaAirOptLoopFindNamed(blks any, name any) any {
	if (blks == nil) {
		return nil
	} else if alEqual(xaAirBlkName(alHead(blks)), name) {
		return alHead(blks)
	} else {
		return xaAirOptLoopFindNamed(alTail(blks), name)
	}
}

// Dispatch skeleton #(dname dparams am taken): fresh copies of the header parameters (facts kept) mapping each header
// parameter name to its copy.
func xaAirOptLoopDisp(lp any, fx any, taken any) any {
	hps := xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0)))
	dn := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_lvd", 0, alVecRef(fx, 1), taken)
	r := xaAirOptLoopNameVals(hps, fx, map[any]any{}, alPut(taken, dn, true))
	dps := xaAirOptLoopRenParams(hps, alHead(r), nil)
	return []any{
		dn,
		dps,
		xaAirOptLoopAmFrom(hps, xaAirOptLoopParamVars(dps, nil), map[any]any{}),
		alTail(r),
	}
}

// New function from the original blocks with replacements `rm` (id -> block) and appended blocks `extra`; the
// preheader's edge to the header is redirected to the block named `dname`.
func xaAirOptLoopAssemble(fn any, fx any, lp any, rm any, extra any, dname any) any {
	pre := alVecRef(lp, 4)
	pblk := func() any { if alHas(rm, pre) { return alGet(rm, pre) }; return alVecRef(alVecRef(fx, 0), pre) }()
	rm2 := alPut(rm, pre, xaAirOptLoopRetarget(pblk, alPut(map[any]any{}, alVecRef(lp, 5), dname), nil, nil))
	return xaAirOptRebuildFn(
		fn,
		xaAirListToVec(xaAirOptLoopBlkList(alVecRef(fx, 0), 0, alLen(alVecRef(fx, 0)), rm2, extra, nil)),
	)
}

// Tail-recursive block list builder of xa-air-opt-loop-assemble.
func xaAirOptLoopBlkList(blocks any, i int64, n int64, rm any, extra any, acc any) any {
	if (i >= n) {
		return xaRevPrepend(acc, extra)
	} else {
		return xaAirOptLoopBlkList(
			blocks,
			alWrap((i + 1)),
			n,
			rm,
			extra,
			alCons(func() any { if alHas(rm, i) { return alGet(rm, i) }; return alVecRef(blocks, i) }(), acc),
		)
	}
}

// Dispatch block from a skeleton, the materialization state's instructions and a terminator.
func xaAirOptLoopDispBlk(dk any, ms any, term any) any {
	return xaAirMkBlk(
		-1,
		alVecRef(dk, 0),
		alVecRef(dk, 1),
		xaAirListToVec(reverse(alVecRef(ms, 0))),
		term,
		nil,
	)
}

// Entry IV value B0 at the dispatch block: the raw bits of the entry operand of a tagged IV, the operand otherwise.
func xaAirOptLoopB0(iv any, dk any, ms any, fx any) any {
	a0 := alGet(alVecRef(dk, 2), alVecRef(iv, 1))
	if alTruthy(alVecRef(iv, 2)) {
		return xaAirOptLoopEmit(ms, "lv_b0", "i64", "l.val.bits", []any{a0}, fx)
	} else {
		return alCons(a0, ms)
	}
}

// Conjunction of `b1` operands as one `b1` value: zero-extended, and-ed, compared with 0. Returns (operand . state).
func xaAirOptLoopAll(cs any, ms any, fx any) any {
	if (alTail(cs) == nil) {
		return alCons(alHead(cs), ms)
	} else {
		z := xaAirOptLoopZexts(cs, ms, fx, nil)
		a := xaAirOptLoopAnds(alTail(alHead(z)), alHead(alHead(z)), alTail(z), fx)
		return xaAirOptLoopEmit(
			alTail(a),
			"lv_ok",
			"b1",
			"l.ne",
			[]any{alHead(a), []any{alSym("imm-i"), 0}},
			fx,
		)
	}
}

// Zero-extends each `b1` operand to `i64`: returns (operands . state).
func xaAirOptLoopZexts(cs any, ms any, fx any, acc any) any {
	if (cs == nil) {
		return alCons(reverse(acc), ms)
	} else {
		e := xaAirOptLoopEmit(
			ms,
			"lv_z",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, alHead(cs)},
			fx,
		)
		return xaAirOptLoopZexts(alTail(cs), alTail(e), fx, alCons(alHead(e), acc))
	}
}

// Bitwise and of `i64` operands onto an accumulator operand: returns (operand . state).
func xaAirOptLoopAnds(zs any, acc any, ms any, fx any) any {
	if (zs == nil) {
		return alCons(acc, ms)
	} else {
		e := xaAirOptLoopEmit(ms, "lv_a", "i64", "l.and", []any{acc, alHead(zs)}, fx)
		return xaAirOptLoopAnds(alTail(zs), alHead(e), alTail(e), fx)
	}
}

// True when every latch block in `latches` passes `(var pname)` unchanged at parameter index `k` of header `hname`.
func xaAirOptLoopAllLatchesInvP(latches any, hname any, pname any, k int64, blocks any) any {
	if (latches == nil) {
		return true
	} else {
		al := xaAirOptLoopEdgeArgs(alVecRef(blocks, alHead(latches)), hname)
		if ((!(alEq(al, alSym("no")))) &&
			(k < xaListLen(al)) &&
			alEqual(nth(k, al), []any{alSym("var"), pname})) {
			return xaAirOptLoopAllLatchesInvP(alTail(latches), hname, pname, k, blocks)
		} else {
			return nil
		}
	}
}

// Common variable name passed at parameter index `k` by all outside predecessors `outs` into `hname`, or nil.
func xaAirOptLoopOutsSameVar(outs any, hname any, k int64, blocks any, cur any) any {
	if (outs == nil) {
		return cur
	} else {
		al := xaAirOptLoopEdgeArgs(alVecRef(blocks, alHead(outs)), hname)
		a := func() any { if ((!(alEq(al, alSym("no")))) && (k < xaListLen(al))) { return nth(k, al) }; return nil }()
		if (alTruthy(xaAirOptLicmVarP(a)) && ((cur == nil) || alEqual(cur, nth(1, a)))) {
			return xaAirOptLoopOutsSameVar(alTail(outs), hname, k, blocks, nth(1, a))
		} else {
			return nil
		}
	}
}

// True when fact `f` is already present in `facts`.
func xaAirOptLoopFactMemP(f any, facts any) any {
	if (facts == nil) {
		return nil
	} else if alEqual(alHead(facts), f) {
		return true
	} else {
		return xaAirOptLoopFactMemP(f, alTail(facts))
	}
}

// Merges propagatable facts (`fix`, `kind`, and dominating `len-of`) from `src-facts` into `dst-facts`.
func xaAirOptLoopMergeFacts(srcFacts any, dstFacts any, pty any, h any, fx any, changed any) any {
	if (srcFacts == nil) {
		return alCons(dstFacts, changed)
	} else {
		f := alHead(srcFacts)
		ok := func() any {
			if alTruthy(xaAirOptLoopFactMemP(f, dstFacts)) {
				return nil
			} else if (alEqual(pty, "val") && alEqual(alStr(f), "fix")) {
				return true
			} else if (alEqual(pty, "val") && pairp(f) && alEqual(alStr(alHead(f)), "kind")) {
				return true
			} else if (alEqual(pty, "i64") && pairp(f) && alEqual(alStr(alHead(f)), "len-of") && pairp(alTail(f))) {
				vb := xaAirOptLoopDblk(nth(1, f), fx)
				return alAnd(numberp(vb), func() any { return xaAirVDomP(vb, h, alVecRef(fx, 5)) })
			} else {
				return nil
			}
		}()
		return xaAirOptLoopMergeFacts(
			alTail(srcFacts),
			func() any { if alTruthy(ok) { return alCons(f, dstFacts) }; return dstFacts }(),
			pty,
			h,
			fx,
			alOr(changed, func() any { return ok }),
		)
	}
}

// Propagates invariant facts into the parameters of one loop header `h`: returns (new-params extra-fm changed-p).
func xaAirOptLoopPropParams(ps any, k int64, h any, hname any, latches any, outs any, fx any, fm any, acc any, changed any) any {
	if (ps == nil) {
		return []any{reverse(acc), fm, changed}
	} else {
		p := alHead(ps)
		pn := nth(0, p)
		pty := nth(1, p)
		pfs := func() any { if pairp(alTail(alTail(p))) { return nth(2, p) }; return nil }()
		src := func() any {
			if ((alEqual(pty, "val") || alEqual(pty, "i64")) &&
				alTruthy(xaAirOptLoopAllLatchesInvP(latches, hname, pn, k, alVecRef(fx, 0)))) {
				return xaAirOptLoopOutsSameVar(outs, hname, k, alVecRef(fx, 0), nil)
			} else {
				return nil
			}
		}()
		sfs := func() any {
			if (src == nil) {
				return nil
			} else if alHas(fm, src) {
				return alGet(fm, src)
			} else {
				return xaAirOptLicmFactsOf(src, alVecRef(fx, 2))
			}
		}()
		mg := func() any { if (sfs == nil) { return alCons(pfs, nil) }; return xaAirOptLoopMergeFacts(sfs, pfs, pty, h, fx, nil) }()
		np := func() any { if alTruthy(alTail(mg)) { return []any{pn, pty, alHead(mg)} }; return p }()
		fm2 := func() any { if alTruthy(alTail(mg)) { return alPut(fm, pn, alHead(mg)) }; return fm }()
		return xaAirOptLoopPropParams(
			alTail(ps),
			alWrap((k + 1)),
			h,
			hname,
			latches,
			outs,
			fx,
			fm2,
			alCons(np, acc),
			alOr(changed, func() any { return alTail(mg) }),
		)
	}
}

// Walks RPO headers (outer before inner) propagating invariant `kind`, `fix` and `len-of` facts across nested loops.
func xaAirOptLoopPropHdrs(rpo any, fx any, rm any, fm any, changed any) any {
	if (rpo == nil) {
		return alCons(rm, changed)
	} else {
		h := alHead(rpo)
		if (!(alHas(alVecRef(fx, 6), h))) {
			return xaAirOptLoopPropHdrs(alTail(rpo), fx, rm, fm, changed)
		} else {
			blocks := alVecRef(fx, 0)
			latches := alGet(alVecRef(fx, 6), h)
			body := xaAirOptLicmBodyWl(latches, alPut(map[any]any{}, h, true), alVecRef(fx, 3), alVecRef(fx, 7))
			outs := xaAirOptLicmOutsidePreds(alGet(alVecRef(fx, 3), h), body, nil)
			hblk := alVecRef(blocks, h)
			res := func() any {
				if (outs == nil) {
					return nil
				} else {
					return xaAirOptLoopPropParams(
						xaAirBlkParams(hblk),
						0,
						h,
						xaAirBlkName(hblk),
						latches,
						outs,
						fx,
						fm,
						nil,
						nil,
					)
				}
			}()
			if ((!(res == nil)) && alTruthy(nth(2, res))) {
				h2 := xaAirMkBlk(
					h,
					xaAirBlkName(hblk),
					nth(0, res),
					xaAirBlkInsts(hblk),
					xaAirBlkTerm(hblk),
					xaAirBlkAttrs(hblk),
				)
				return xaAirOptLoopPropHdrs(alTail(rpo), fx, alPut(rm, h, h2), nth(1, res), true)
			} else {
				return xaAirOptLoopPropHdrs(
					alTail(rpo),
					fx,
					rm,
					func() any { if (res == nil) { return fm }; return nth(1, res) }(),
					changed,
				)
			}
		}
	}
}

// Propagates invariant vector/string `kind`, `fix`, and dominating `len-of` facts across nested loop headers.
func xaAirOptLoopPropFacts(fn any) any {
	fx := xaAirOptLoopFcx(fn)
	if (fx == nil) {
		return fn
	} else {
		r := xaAirOptLoopPropHdrs(alVecRef(fx, 4), fx, map[any]any{}, map[any]any{}, nil)
		if (!alTruthy(alTail(r))) {
			return fn
		} else {
			return xaAirOptRebuildFn(
				fn,
				xaAirListToVec(xaAirOptLoopBlkList(alVecRef(fx, 0), 0, alLen(alVecRef(fx, 0)), alHead(r), nil, nil)),
			)
		}
	}
}

// True when operand `a` is the untagged IV `u`: `(l.sar X 3)` for a tagged IV, `(var pn)` otherwise.
func xaAirOptLoopUP(a any, pn any, pval any, fx any) any {
	if alTruthy(pval) {
		return alAnd(
			alEqual(xaAirOptLoopDefOp(a, fx), "l.sar"),
			func() any {
				return alAnd(
					alEqual(nth(1, xaAirOptLoopDefArgs(a, fx)), []any{alSym("imm-i"), 3}),
					func() any {
						return xaAirOptLoopXP(nth(0, xaAirOptLoopDefArgs(a, fx)), pn, true, fx)
					},
				)
			},
		)
	} else {
		return alEqual(a, []any{alSym("var"), pn})
	}
}

// True when operand `k` is a loop-invariant `i64` constant or variable.
func xaAirOptLoopInvI64P(k any, lp any, fx any) any {
	return alOr(
		numberp(xaAirOptLoopImm(k)),
		func() any {
			return alAnd(
				xaAirOptLicmVarP(k),
				func() any {
					return alAnd(
						alEqual(xaAirOptLicmTypeOf(nth(1, k), alVecRef(fx, 2)), "i64"),
						func() any {
							return xaAirOptLoopInvP(k, lp, fx)
						},
					)
				},
			)
		},
	)
}

// Constant stride `s` in 2..16 of an untagged product `u * s` or `u << sh`, or nil.
func xaAirOptLoopAffineMul(a any, pn any, pval any, fx any) any {
	op := xaAirOptLoopDefOp(a, fx)
	args := xaAirOptLoopDefArgs(a, fx)
	if (alEqual(op, "l.mul") && (xaListLen(args) == 2)) {
		c0 := xaAirOptLoopImm(nth(1, args))
		c1 := xaAirOptLoopImm(nth(0, args))
		if (numberp(c0) && (c0 >= 2) && (c0 <= 16) && alTruthy(xaAirOptLoopUP(nth(0, args), pn, pval, fx))) {
			return c0
		} else if (numberp(c1) && (c1 >= 2) && (c1 <= 16) && alTruthy(xaAirOptLoopUP(nth(1, args), pn, pval, fx))) {
			return c1
		} else {
			return nil
		}
	} else if (alEqual(op, "l.shl") && (xaListLen(args) == 2)) {
		sh := xaAirOptLoopImm(nth(1, args))
		if (numberp(sh) && (sh >= 1) && (sh <= 4) && alTruthy(xaAirOptLoopUP(nth(0, args), pn, pval, fx))) {
			return alWrap(alShl(1, sh))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Constant stride `s` in 2..16 of a tagged product `X * s`, `u * (8*s)` or `X << sh`, or nil.
func xaAirOptLoopAffineTmul(a any, pn any, fx any) any {
	op := xaAirOptLoopDefOp(a, fx)
	args := xaAirOptLoopDefArgs(a, fx)
	if (alEqual(op, "l.mul") && (xaListLen(args) == 2)) {
		c0 := xaAirOptLoopImm(nth(1, args))
		c1 := xaAirOptLoopImm(nth(0, args))
		if (numberp(c0) && (c0 >= 2) && (c0 <= 16) && alTruthy(xaAirOptLoopXP(nth(0, args), pn, true, fx))) {
			return c0
		} else if (numberp(c1) && (c1 >= 2) && (c1 <= 16) && alTruthy(xaAirOptLoopXP(nth(1, args), pn, true, fx))) {
			return c1
		} else if (numberp(c0) &&
			(c0 >= 16) &&
			(c0 <= 128) &&
			((c0 & 7) == 0) &&
			alTruthy(xaAirOptLoopUP(nth(0, args), pn, true, fx))) {
			return alWrap(alDiv(c0, 8))
		} else if (numberp(c1) &&
			(c1 >= 16) &&
			(c1 <= 128) &&
			((c1 & 7) == 0) &&
			alTruthy(xaAirOptLoopUP(nth(1, args), pn, true, fx))) {
			return alWrap(alDiv(c1, 8))
		} else {
			return nil
		}
	} else if (alEqual(op, "l.shl") && (xaListLen(args) == 2)) {
		sh := xaAirOptLoopImm(nth(1, args))
		if (numberp(sh) && (sh >= 1) && (sh <= 4) && alTruthy(xaAirOptLoopXP(nth(0, args), pn, true, fx))) {
			return alWrap(alShl(1, sh))
		} else if (numberp(sh) && (sh >= 4) && (sh <= 7) && alTruthy(xaAirOptLoopUP(nth(0, args), pn, true, fx))) {
			return alWrap(alShl(1, alWrap((sh - 3))))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Matches an untagged affine expression of `u`: `(tag stride k-opnd nil)`, or nil.
func xaAirOptLoopAffineUntagged(i any, lp any, pn any, pval any, fx any) any {
	op := xaAirOptLoopDefOp(i, fx)
	args := xaAirOptLoopDefArgs(i, fx)
	if alTruthy(xaAirOptLoopUP(i, pn, pval, fx)) {
		return []any{alSym("id"), 1, []any{alSym("imm-i"), 0}, nil}
	} else if (alEqual(op, "l.add") && (xaListLen(args) == 2)) {
		a := nth(0, args)
		b := nth(1, args)
		if (alTruthy(xaAirOptLoopUP(a, pn, pval, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("add"), 1, b, nil}
		} else if (alTruthy(xaAirOptLoopUP(b, pn, pval, fx)) && alTruthy(xaAirOptLoopInvI64P(a, lp, fx))) {
			return []any{alSym("add"), 1, a, nil}
		} else if (numberp(xaAirOptLoopAffineMul(a, pn, pval, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("mul-add"), xaAirOptLoopAffineMul(a, pn, pval, fx), b, nil}
		} else if (numberp(xaAirOptLoopAffineMul(b, pn, pval, fx)) && alTruthy(xaAirOptLoopInvI64P(a, lp, fx))) {
			return []any{alSym("mul-add"), xaAirOptLoopAffineMul(b, pn, pval, fx), a, nil}
		} else {
			return nil
		}
	} else if (alEqual(op, "l.sub") && (xaListLen(args) == 2)) {
		a := nth(0, args)
		b := nth(1, args)
		if (alTruthy(xaAirOptLoopUP(a, pn, pval, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("sub"), 1, b, nil}
		} else if (alTruthy(xaAirOptLoopInvI64P(a, lp, fx)) && alTruthy(xaAirOptLoopUP(b, pn, pval, fx))) {
			return []any{alSym("rsub"), 1, a, nil}
		} else if (numberp(xaAirOptLoopAffineMul(a, pn, pval, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("mul-sub"), xaAirOptLoopAffineMul(a, pn, pval, fx), b, nil}
		} else {
			return nil
		}
	} else if numberp(xaAirOptLoopAffineMul(i, pn, pval, fx)) {
		return []any{alSym("mul"), xaAirOptLoopAffineMul(i, pn, pval, fx), []any{alSym("imm-i"), 0}, nil}
	} else {
		return nil
	}
}

// Matches a tagged affine expression `W` inside `(l.sar W 3)`: `(tag stride k-opnd t)`, or nil.
func xaAirOptLoopAffineTagged(w any, lp any, pn any, fx any) any {
	op := xaAirOptLoopDefOp(w, fx)
	args := xaAirOptLoopDefArgs(w, fx)
	if (alEqual(op, "l.add") && (xaListLen(args) == 2)) {
		a := nth(0, args)
		b := nth(1, args)
		if (alTruthy(xaAirOptLoopXP(a, pn, true, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("add"), 1, b, true}
		} else if (alTruthy(xaAirOptLoopXP(b, pn, true, fx)) && alTruthy(xaAirOptLoopInvI64P(a, lp, fx))) {
			return []any{alSym("add"), 1, a, true}
		} else if (numberp(xaAirOptLoopAffineTmul(a, pn, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("mul-add"), xaAirOptLoopAffineTmul(a, pn, fx), b, true}
		} else if (numberp(xaAirOptLoopAffineTmul(b, pn, fx)) && alTruthy(xaAirOptLoopInvI64P(a, lp, fx))) {
			return []any{alSym("mul-add"), xaAirOptLoopAffineTmul(b, pn, fx), a, true}
		} else {
			return nil
		}
	} else if (alEqual(op, "l.sub") && (xaListLen(args) == 2)) {
		a := nth(0, args)
		b := nth(1, args)
		if (alTruthy(xaAirOptLoopXP(a, pn, true, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("sub"), 1, b, true}
		} else if (alTruthy(xaAirOptLoopInvI64P(a, lp, fx)) && alTruthy(xaAirOptLoopXP(b, pn, true, fx))) {
			return []any{alSym("rsub"), 1, a, true}
		} else if (numberp(xaAirOptLoopAffineTmul(a, pn, fx)) && alTruthy(xaAirOptLoopInvI64P(b, lp, fx))) {
			return []any{alSym("mul-sub"), xaAirOptLoopAffineTmul(a, pn, fx), b, true}
		} else {
			return nil
		}
	} else if numberp(xaAirOptLoopAffineTmul(w, pn, fx)) {
		return []any{alSym("mul"), xaAirOptLoopAffineTmul(w, pn, fx), []any{alSym("imm-i"), 0}, true}
	} else {
		return nil
	}
}

// Classifies bounds-check index `i` as an affine function of the IV: `(tag stride k-opnd tagged-p)`, or nil.
func xaAirOptLoopAffineIdx(i any, lp any, iv any, fx any) any {
	pn := alVecRef(iv, 1)
	pval := alVecRef(iv, 2)
	u0 := xaAirOptLoopAffineUntagged(i, lp, pn, pval, fx)
	if (!(u0 == nil)) {
		return u0
	} else if (alTruthy(pval) &&
		alEqual(xaAirOptLoopDefOp(i, fx), "l.sar") &&
		alEqual(nth(1, xaAirOptLoopDefArgs(i, fx)), []any{alSym("imm-i"), 3})) {
		return xaAirOptLoopAffineTagged(nth(0, xaAirOptLoopDefArgs(i, fx)), lp, pn, fx)
	} else {
		return nil
	}
}

// Bounds check `(bid cname n-opnd spec)` of body block `b`: it ends in `br (l.ult I N) ...` defined in b, with I an
// affine expression of the IV and N an invariant length word; else nil.
func xaAirOptLoopCheck(b any, lp any, iv any, fx any) any {
	term := xaAirBlkTerm(alVecRef(alVecRef(fx, 0), b))
	args := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	c := func() any {
		if ((!(term == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
			(xaListLen(args) == 3) &&
			alTruthy(xaAirOptLicmVarP(nth(0, args)))) {
			return nth(0, args)
		} else {
			return nil
		}
	}()
	ca := func() any {
		if ((!(c == nil)) &&
			alEqual(xaAirOptLoopDblk(nth(1, c), fx), b) &&
			alEqual(xaAirOptLoopDefOp(c, fx), "l.ult")) {
			return xaAirOptLoopDefArgs(c, fx)
		} else {
			return nil
		}
	}()
	i := func() any { if pairp(ca) { return nth(0, ca) }; return nil }()
	n := func() any { if pairp(ca) { return nth(1, ca) }; return nil }()
	sp := func() any { if pairp(ca) { return xaAirOptLoopAffineIdx(i, lp, iv, fx) }; return nil }()
	if ((!(sp == nil)) && alTruthy(xaAirOptLoopLenP(n, lp, fx))) {
		return []any{b, nth(1, c), n, sp}
	} else {
		return nil
	}
}

// Bounds checks of the non-header, non-cold body blocks `bids` (at most 8). Cold negative-index wraparound blocks
// (e.g. `i + len <u len`) are skipped so they never pollute the fast-path dispatch conjunction.
func xaAirOptLoopChecks(bids any, lp any, iv any, fx any, acc any) any {
	if ((bids == nil) || (xaListLen(acc) >= 8)) {
		return reverse(acc)
	} else if ((alHead(bids) == alVecRef(lp, 0)) ||
		alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(alVecRef(alVecRef(fx, 0), alHead(bids))), "cold"))) {
		return xaAirOptLoopChecks(alTail(bids), lp, iv, fx, acc)
	} else {
		ck := xaAirOptLoopCheck(alHead(bids), lp, iv, fx)
		return xaAirOptLoopChecks(
			alTail(bids),
			lp,
			iv,
			fx,
			func() any { if (ck == nil) { return acc }; return alCons(ck, acc) }(),
		)
	}
}

// Emits `(l.sar v 3)` when `tagged-p` is true, else returns `v` unchanged: `(operand . state)`.
func xaAirOptLoopUntagIf(v any, taggedP any, ms any, fx any) any {
	if alTruthy(taggedP) {
		return xaAirOptLoopEmit(ms, "lv_ix", "i64", "l.sar", []any{v, []any{alSym("imm-i"), 3}}, fx)
	} else {
		return alCons(v, ms)
	}
}

// Emits overflow-safe range check for `(op a1 b1)` and `(op a2 b2)` (op = `l.add.ovf`/`l.sub.ovf`) against `[0, mn)`:
// returns `(conds . state)`.
func xaAirOptLoopOvfBounds(op any, a1 any, b1 any, a2 any, b2 any, taggedP any, mn any, ms any, fx any, acc any) any {
	e1 := xaAirOptLoopEmit2(ms, "lv_lo", "i64", "lv_o1", "b1", op, []any{a1, b1}, fx)
	e2 := xaAirOptLoopEmit2(nth(2, e1), "lv_hi", "i64", "lv_o2", "b1", op, []any{a2, b2}, fx)
	no1 := xaAirOptLoopNotB1(nth(1, e1), nth(2, e2), fx)
	no2 := xaAirOptLoopNotB1(nth(1, e2), alTail(no1), fx)
	ilo := xaAirOptLoopUntagIf(nth(0, e1), taggedP, alTail(no2), fx)
	ihi := xaAirOptLoopUntagIf(nth(0, e2), taggedP, alTail(ilo), fx)
	c_ge := xaAirOptLoopEmit(
		alTail(ihi),
		"lv_ge",
		"b1",
		"l.ge",
		[]any{alHead(ilo), []any{alSym("imm-i"), 0}},
		fx,
	)
	c_lt := xaAirOptLoopEmit(alTail(c_ge), "lv_lt", "b1", "l.lt", []any{alHead(ihi), mn}, fx)
	return alCons(alCons(alHead(no1), alCons(alHead(no2), alCons(alHead(c_ge), alCons(alHead(c_lt), acc)))), alTail(c_lt))
}

// Emits dispatch condition terms for one affine check `(bid cname n-opnd spec)` given endpoints `#(b0 xhi ulo uhi)`:
// returns `(conds . state)` or nil.
func xaAirOptLoopOneCond(ck any, lp any, fx any, am any, ep any, ms any, acc any) any {
	rn := xaAirOptLoopMat(nth(2, ck), lp, fx, am, ms, 0)
	sp := nth(3, ck)
	tag := nth(0, sp)
	s := nth(1, sp)
	kop := nth(2, sp)
	tp := nth(3, sp)
	lo := func() any { if alTruthy(tp) { return alVecRef(ep, 0) }; return alVecRef(ep, 2) }()
	hi := func() any { if alTruthy(tp) { return alVecRef(ep, 1) }; return alVecRef(ep, 3) }()
	if (rn == nil) {
		return nil
	} else if alEq(tag, alSym("id")) {
		c_ge := xaAirOptLoopEmit(
			alTail(rn),
			"lv_ge",
			"b1",
			"l.ge",
			[]any{alVecRef(ep, 2), []any{alSym("imm-i"), 0}},
			fx,
		)
		c_lt := xaAirOptLoopEmit(alTail(c_ge), "lv_ck", "b1", "l.lt", []any{alVecRef(ep, 3), alHead(rn)}, fx)
		return alCons(alCons(alHead(c_ge), alCons(alHead(c_lt), acc)), alTail(c_lt))
	} else if alEq(tag, alSym("mul")) {
		c_ge := xaAirOptLoopEmit(
			alTail(rn),
			"lv_ge",
			"b1",
			"l.ge",
			[]any{alVecRef(ep, 2), []any{alSym("imm-i"), 0}},
			fx,
		)
		c_sm := xaAirOptLoopEmit(
			alTail(c_ge),
			"lv_sm",
			"b1",
			"l.lt",
			[]any{alVecRef(ep, 3), []any{alSym("imm-i"), 36028797018963968}},
			fx,
		)
		phi := xaAirOptLoopEmit(
			alTail(c_sm),
			"lv_ph",
			"i64",
			"l.mul",
			[]any{alVecRef(ep, 3), []any{alSym("imm-i"), s}},
			fx,
		)
		c_lt := xaAirOptLoopEmit(alTail(phi), "lv_ck", "b1", "l.lt", []any{alHead(phi), alHead(rn)}, fx)
		return alCons(alCons(alHead(c_ge), alCons(alHead(c_sm), alCons(alHead(c_lt), acc))), alTail(c_lt))
	} else {
		rk := xaAirOptLoopMat(kop, lp, fx, am, alTail(rn), 0)
		if (rk == nil) {
			return nil
		} else if alEq(tag, alSym("add")) {
			return xaAirOptLoopOvfBounds(
				"l.add.ovf",
				lo,
				alHead(rk),
				hi,
				alHead(rk),
				tp,
				alHead(rn),
				alTail(rk),
				fx,
				acc,
			)
		} else if alEq(tag, alSym("sub")) {
			return xaAirOptLoopOvfBounds(
				"l.sub.ovf",
				lo,
				alHead(rk),
				hi,
				alHead(rk),
				tp,
				alHead(rn),
				alTail(rk),
				fx,
				acc,
			)
		} else if alEq(tag, alSym("rsub")) {
			return xaAirOptLoopOvfBounds(
				"l.sub.ovf",
				alHead(rk),
				hi,
				alHead(rk),
				lo,
				tp,
				alHead(rn),
				alTail(rk),
				fx,
				acc,
			)
		} else {
			c_ge := xaAirOptLoopEmit(
				alTail(rk),
				"lv_ge",
				"b1",
				"l.ge",
				[]any{alVecRef(ep, 2), []any{alSym("imm-i"), 0}},
				fx,
			)
			c_sm := xaAirOptLoopEmit(
				alTail(c_ge),
				"lv_sm",
				"b1",
				"l.lt",
				[]any{alVecRef(ep, 3), []any{alSym("imm-i"), 36028797018963968}},
				fx,
			)
			ms0 := func() any { if alTruthy(tp) { return alWrap((s * 8)) }; return s }()
			plo := xaAirOptLoopEmit(
				alTail(c_sm),
				"lv_pl",
				"i64",
				"l.mul",
				[]any{alVecRef(ep, 2), []any{alSym("imm-i"), ms0}},
				fx,
			)
			phi := xaAirOptLoopEmit(
				alTail(plo),
				"lv_ph",
				"i64",
				"l.mul",
				[]any{alVecRef(ep, 3), []any{alSym("imm-i"), ms0}},
				fx,
			)
			oop := func() any { if alEq(tag, alSym("mul-add")) { return "l.add.ovf" }; return "l.sub.ovf" }()
			return xaAirOptLoopOvfBounds(
				oop,
				alHead(plo),
				alHead(rk),
				alHead(phi),
				alHead(rk),
				tp,
				alHead(rn),
				alTail(phi),
				fx,
				alCons(alHead(c_ge), alCons(alHead(c_sm), acc)),
			)
		}
	}
}

// Dispatch condition terms for all affine checks: returns `(conds . state)` or nil.
func xaAirOptLoopCheckConds(cks any, lp any, fx any, am any, ep any, ms any, acc any) any {
	if (cks == nil) {
		return alCons(acc, ms)
	} else {
		r := xaAirOptLoopOneCond(alHead(cks), lp, fx, am, ep, ms, acc)
		if (r == nil) {
			return nil
		} else {
			return xaAirOptLoopCheckConds(alTail(cks), lp, fx, am, ep, alTail(r), alHead(r))
		}
	}
}

// Builds the BCE dispatch state: `B0 < L`, `L + c > L` and the per-check affine endpoint bounds, conjoined. Returns
// (cond-operand . state) or nil.
func xaAirOptLoopBceCond(cks any, lp any, iv any, fx any, dk any) any {
	am := alVecRef(dk, 2)
	pval := alVecRef(iv, 2)
	b0 := xaAirOptLoopB0(iv, dk, xaAirOptLoopMs(alVecRef(dk, 3)), fx)
	ml := xaAirOptLoopMat(alVecRef(iv, 4), lp, fx, am, alTail(b0), 0)
	if (ml == nil) {
		return nil
	} else {
		c_tr := xaAirOptLoopEmit(alTail(ml), "lv_tr", "b1", "l.lt", []any{alHead(b0), alHead(ml)}, fx)
		lc := xaAirOptLoopEmit(
			alTail(c_tr),
			"lv_lc",
			"i64",
			"l.add",
			[]any{alHead(ml), []any{alSym("imm-i"), alVecRef(iv, 5)}},
			fx,
		)
		c_nw := xaAirOptLoopEmit(alTail(lc), "lv_nw", "b1", "l.gt", []any{alHead(lc), alHead(ml)}, fx)
		lm1 := xaAirOptLoopEmit(
			alTail(c_nw),
			"lv_lm1",
			"i64",
			"l.sub",
			[]any{alHead(ml), []any{alSym("imm-i"), 1}},
			fx,
		)
		xhi := func() any {
			if alTruthy(pval) {
				return xaAirOptLoopEmit(
					alTail(lm1),
					"lv_xh",
					"i64",
					"l.and",
					[]any{alHead(lm1), []any{alSym("imm-i"), -8}},
					fx,
				)
			} else {
				return lm1
			}
		}()
		ulo := func() any {
			if alTruthy(pval) {
				return xaAirOptLoopEmit(
					alTail(xhi),
					"lv_ul",
					"i64",
					"l.sar",
					[]any{alHead(b0), []any{alSym("imm-i"), 3}},
					fx,
				)
			} else {
				return alCons(alHead(b0), alTail(xhi))
			}
		}()
		uhi := func() any {
			if alTruthy(pval) {
				return xaAirOptLoopEmit(
					alTail(ulo),
					"lv_uh",
					"i64",
					"l.sar",
					[]any{alHead(lm1), []any{alSym("imm-i"), 3}},
					fx,
				)
			} else {
				return alCons(alHead(lm1), alTail(ulo))
			}
		}()
		ep := []any{alHead(b0), alHead(xhi), alHead(ulo), alHead(uhi)}
		cc := xaAirOptLoopCheckConds(cks, lp, fx, am, ep, alTail(uhi), nil)
		if (cc == nil) {
			return nil
		} else {
			return xaAirOptLoopAll(alCons(alHead(c_tr), alCons(alHead(c_nw), alHead(cc))), alTail(cc), fx)
		}
	}
}

// Names of the values defined in the blocks `bids` (parameters and instruction destinations) as a set.
func xaAirOptLoopDefs(bids any, blocks any, m any) any {
	if (bids == nil) {
		return m
	} else {
		blk := alVecRef(blocks, alHead(bids))
		return xaAirOptLoopDefs(
			alTail(bids),
			blocks,
			xaAirOptLoopDsetInsts(
				xaAirBlkInsts(blk),
				0,
				alLen(xaAirBlkInsts(blk)),
				xaAirOptLoopDset(xaAirBlkParams(blk), m),
			),
		)
	}
}

// Adds the destination names of insts[i..n) to a set.
func xaAirOptLoopDsetInsts(insts any, i int64, n int64, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirOptLoopDsetInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirOptLoopDset(xaAirInstDsts(alVecRef(insts, i)), m),
		)
	}
}

// Adds the names of parameters or destinations to a set.
func xaAirOptLoopDset(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		return xaAirOptLoopDset(alTail(ds), alPut(m, nth(0, alHead(ds)), true))
	}
}

// Adds to `acc` (a set) the names of `defs` read by the operands, edge arguments or `len-of` facts in `ops`.
func xaAirOptLoopUsesOps(ops any, defs any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		a := alHead(ops)
		if alTruthy(xaAirOptLoopRefP(a)) {
			return xaAirOptLoopUsesOps(append(nth(2, a), alTail(ops)), defs, acc)
		} else if (pairp(a) && alEq(alHead(a), alSym("sw-arm"))) {
			return xaAirOptLoopUsesOps(alCons(nth(2, a), alTail(ops)), defs, acc)
		} else if (alTruthy(xaAirOptLicmVarP(a)) && alHas(defs, nth(1, a))) {
			return xaAirOptLoopUsesOps(alTail(ops), defs, alPut(acc, nth(1, a), true))
		} else if (pairp(a) && alEqual(alStr(alHead(a)), "len-of") && pairp(alTail(a)) && alHas(defs, nth(1, a))) {
			return xaAirOptLoopUsesOps(alTail(ops), defs, alPut(acc, nth(1, a), true))
		} else {
			return xaAirOptLoopUsesOps(alTail(ops), defs, acc)
		}
	}
}

// Adds the uses of `defs` by insts[i..n) to a set.
func xaAirOptLoopUsesInsts(insts any, i int64, n int64, defs any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptLoopUsesInsts(
			insts,
			alWrap((i + 1)),
			n,
			defs,
			xaAirOptLoopUsesOps(
				xaAirInstFacts(ins),
				defs,
				xaAirOptLoopUsesOps(xaAirInstArgs(ins), defs, acc),
			),
		)
	}
}

// Set of loop-defined names used by blocks outside the loop body (blocks b..nb-1).
func xaAirOptLoopOutUses(blocks any, b int64, nb int64, body any, defs any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		acc1 := func() any {
			if alHas(body, b) {
				return acc
			} else {
				return xaAirOptLoopUsesOps(
					func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }(),
					defs,
					xaAirOptLoopUsesInsts(
						xaAirBlkInsts(blk),
						0,
						alLen(xaAirBlkInsts(blk)),
						defs,
						xaAirOptLoopUsesParams(xaAirBlkParams(blk), defs, acc),
					),
				)
			}
		}()
		return xaAirOptLoopOutUses(blocks, alWrap((b + 1)), nb, body, defs, acc1)
	}
}

// Adds the uses of `defs` by the `len-of` facts of block parameters to a set.
func xaAirOptLoopUsesParams(ps any, defs any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		return xaAirOptLoopUsesParams(
			alTail(ps),
			defs,
			func() any { if pairp(alTail(alTail(alHead(ps)))) { return xaAirOptLoopUsesOps(nth(2, alHead(ps)), defs, acc) }; return acc }(),
		)
	}
}

// Exit parameters for the loop values `us` used after the loop: returns (params subst taken) with fresh names, the
// values' types and their facts minus `len-of`.
func xaAirOptLoopExitParams(us any, fx any, taken any, ps any, subst any) any {
	if (us == nil) {
		return []any{reverse(ps), subst, taken}
	} else {
		u := alHead(us)
		nn := xaAirOptLicmFresh(u, "_lx", 0, alVecRef(fx, 2), taken)
		fs := xaAirOptLoopLocalFacts(xaAirOptLicmFactsOf(u, alVecRef(fx, 2)), nil)
		return xaAirOptLoopExitParams(
			alTail(us),
			fx,
			alPut(taken, nn, true),
			alCons([]any{nn, xaAirOptLicmTypeOf(u, alVecRef(fx, 2)), fs}, ps),
			alPut(subst, u, []any{alSym("var"), nn}),
		)
	}
}

// Rewrites every block outside the loop body through `subst`, into the replacement map.
func xaAirOptLoopSubstOut(blocks any, b int64, nb int64, body any, subst any, rm any) any {
	if (b >= nb) {
		return rm
	} else {
		blk := func() any { if alHas(rm, b) { return alGet(rm, b) }; return alVecRef(blocks, b) }()
		one := xaAirOptApplySubstBlks([]any{blk}, 0, 1, subst, nil)
		return xaAirOptLoopSubstOut(
			blocks,
			alWrap((b + 1)),
			nb,
			body,
			subst,
			func() any { if alHas(body, b) { return rm }; return alPut(rm, b, alVecRef(one, 0)) }(),
		)
	}
}

// Exit SSA repair for versioning region `rg` = (set . ids): loop values used outside it become new parameters of the
// header-only exit E passed by both copies. Returns (replacements . taken), or 'no for other exits or E predecessors.
func xaAirOptLoopLcssa(lp any, iv any, fx any, rg any, taken any) any {
	blocks := alVecRef(fx, 0)
	h := alVecRef(lp, 0)
	defs := xaAirOptLoopDefs(alTail(rg), blocks, map[any]any{})
	us := mapKeys(xaAirOptLoopOutUses(blocks, 0, alLen(blocks), alHead(rg), defs, map[any]any{}))
	en := nth(1, alVecRef(iv, 7))
	ei := alGet(alVecRef(fx, 1), en)
	eps := alGet(alVecRef(fx, 3), ei)
	if (us == nil) {
		return alCons(map[any]any{}, taken)
	} else if (!(pairp(eps) &&
		(alTail(eps) == nil) &&
		(alHead(eps) == h) &&
		alTruthy(xaAirOptLoopClosedP(alTail(rg), h, alHead(rg), blocks, alVecRef(fx, 1))) &&
		alTruthy(xaAirOptLoopAllInP(us, h, fx)))) {
		return alSym("no")
	} else {
		ep := xaAirOptLoopExitParams(us, fx, taken, nil, map[any]any{})
		eblk := alVecRef(blocks, ei)
		rm0 := xaAirOptLoopSubstOut(blocks, 0, alLen(blocks), alHead(rg), nth(1, ep), map[any]any{})
		e2 := alGet(rm0, ei)
		hblk := alVecRef(blocks, h)
		return alCons(alPut(alPut(rm0, ei, xaAirMkBlk(
			xaAirBlkId(eblk),
			en,
			append(xaAirBlkParams(eblk), nth(0, ep)),
			xaAirBlkInsts(e2),
			xaAirBlkTerm(e2),
			xaAirBlkAttrs(eblk),
		)), h, xaAirOptLoopRetarget(hblk, map[any]any{}, en, xaAirOptLoopNameVars(us, nil))), nth(2, ep))
	}
}

// Variable operands of a name list.
func xaAirOptLoopNameVars(ns any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopNameVars(alTail(ns), alCons([]any{alSym("var"), alHead(ns)}, acc))
	}
}

// True when every name is defined in block `h`.
func xaAirOptLoopAllInP(ns any, h any, fx any) any {
	if (ns == nil) {
		return true
	} else if alEqual(xaAirOptLoopDblk(alHead(ns), fx), h) {
		return xaAirOptLoopAllInP(alTail(ns), h, fx)
	} else {
		return nil
	}
}

// Turns, in the cloned blocks, the terminator of the clone of each block id in `bids` from `br c A B` into a jump
// along arm `arm` (1 = true arm, 2 = false arm).
func xaAirOptLoopForce(cblks any, bids any, blocks any, bmap any, arm any) any {
	if (bids == nil) {
		return cblks
	} else {
		cn := alGet(bmap, xaAirBlkName(alVecRef(blocks, alHead(bids))))
		cb := xaAirOptLoopFindNamed(cblks, cn)
		term := xaAirBlkTerm(cb)
		brP := ((!(term == nil)) && alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "br"))
		return xaAirOptLoopForce(
			func() any {
				if alTruthy(brP) {
					return xaAirOptLoopReplaceNamed(
						cblks,
						cn,
						xaAirOptLoopWith(cb, xaAirBlkInsts(cb), xaAirOptLoopJump(nth(arm, xaAirTermArgs(term)))),
						nil,
					)
				} else {
					return cblks
				}
			}(),
			alTail(bids),
			blocks,
			bmap,
			arm,
		)
	}
}

// Block ids of a check list.
func xaAirOptLoopCkBids(cks any, acc any) any {
	if (cks == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopCkBids(alTail(cks), alCons(nth(0, alHead(cks)), acc))
	}
}

// Loop BCE versioning of one canonical loop: returns (new-fn . header-names) or nil.
func xaAirOptLoopBce(fn any, fx any, lp any, iv any) any {
	cks := xaAirOptLoopChecks(alVecRef(lp, 2), lp, iv, fx, nil)
	if (cks == nil) {
		return nil
	} else {
		rg := xaAirOptLoopRegion(lp, fx)
		lc := xaAirOptLoopLcssa(lp, iv, fx, rg, map[any]any{})
		if alEq(lc, alSym("no")) {
			return nil
		} else {
			dk := xaAirOptLoopDisp(lp, fx, alTail(lc))
			cr := xaAirOptLoopBceCond(cks, lp, iv, fx, dk)
			if (cr == nil) {
				return nil
			} else {
				return xaAirOptLoopBceApply(fn, fx, lp, iv, cks, alHead(lc), dk, cr, alTail(rg))
			}
		}
	}
}

// Versioned region (set . ids): every block the header dominates when that subtree is small (its values are used
// nowhere else, so cloning it needs no SSA repair), else the loop body plus the terminal exits entered only from it.
func xaAirOptLoopRegion(lp any, fx any) any {
	dt := xaAirOptLoopDomtree(alVecRef(fx, 4), alVecRef(lp, 0), fx, map[any]any{}, nil, 0)
	if pairp(dt) {
		return dt
	} else {
		return xaAirOptLoopSinks(alVecRef(lp, 2), lp, fx, alVecRef(lp, 1), reverse(alVecRef(lp, 2)))
	}
}

// Blocks of `rpo` dominated by `h` as (set . ids), or nil above 40 blocks or 400 instructions.
func xaAirOptLoopDomtree(rpo any, h any, fx any, set any, rev any, ni int64) any {
	if ((xaListLen(rev) > 40) || (ni > 400)) {
		return nil
	} else if (rpo == nil) {
		return alCons(set, reverse(rev))
	} else if alTruthy(xaAirVDomP(h, alHead(rpo), alVecRef(fx, 5))) {
		return xaAirOptLoopDomtree(
			alTail(rpo),
			h,
			fx,
			alPut(set, alHead(rpo), true),
			alCons(alHead(rpo), rev),
			alWrap((ni + alLen(xaAirBlkInsts(alVecRef(alVecRef(fx, 0), alHead(rpo)))))),
		)
	} else {
		return xaAirOptLoopDomtree(alTail(rpo), h, fx, set, rev, ni)
	}
}

// Tail-recursive scan of xa-air-opt-loop-region over the body ids.
func xaAirOptLoopSinks(bids any, lp any, fx any, set any, rev any) any {
	if (bids == nil) {
		return alCons(set, reverse(rev))
	} else {
		r := xaAirOptLoopSinksRefs(
			xaAirOptLoopBlkRefs(alVecRef(alVecRef(fx, 0), alHead(bids))),
			lp,
			fx,
			set,
			rev,
		)
		return xaAirOptLoopSinks(alTail(bids), lp, fx, alHead(r), alTail(r))
	}
}

// Adds the terminal targets among `refs` whose predecessors all lie in the body to the region: returns (set . ids-rev).
// A sink also reached from outside the body would stay reachable from the clone through that path.
func xaAirOptLoopSinksRefs(refs any, lp any, fx any, set any, rev any) any {
	if (refs == nil) {
		return alCons(set, rev)
	} else {
		s := alGet(alVecRef(fx, 1), nth(1, alHead(refs)))
		if (numberp(s) &&
			(!(alHas(set, s))) &&
			(xaListLen(rev) < 32) &&
			(xaAirOptLoopBlkRefs(alVecRef(alVecRef(fx, 0), s)) == nil) &&
			alTruthy(xaAirOptLoopAllInSetP(alGet(alVecRef(fx, 3), s), alVecRef(lp, 1)))) {
			return xaAirOptLoopSinksRefs(alTail(refs), lp, fx, alPut(set, s, true), alCons(s, rev))
		} else {
			return xaAirOptLoopSinksRefs(alTail(refs), lp, fx, set, rev)
		}
	}
}

// True when every id of a list is in the set.
func xaAirOptLoopAllInSetP(ids any, set any) any {
	if (ids == nil) {
		return true
	} else if alHas(set, alHead(ids)) {
		return xaAirOptLoopAllInSetP(alTail(ids), set)
	} else {
		return nil
	}
}

// Rewriting half of xa-air-opt-loop-bce: clones the loop (after the exit repair `rm`), forces the checks and the IV
// overflow branches of the clone, and routes the preheader through the dispatch block.
func xaAirOptLoopBceApply(fn any, fx any, lp any, iv any, cks any, rm any, dk any, cr any, rids any) any {
	blocks := alVecRef(fx, 0)
	cl := xaAirOptLoopClone(
		xaAirOptLoopCurBlks(rids, rm, blocks, nil),
		fx,
		"_lf",
		alVecRef(alTail(cr), 1),
	)
	bmap := alVecRef(cl, 1)
	cb1 := xaAirOptLoopForce(alVecRef(cl, 0), xaAirOptLoopCkBids(cks, nil), blocks, bmap, 1)
	cb2 := xaAirOptLoopForce(cb1, alVecRef(iv, 9), blocks, bmap, 2)
	hn := alVecRef(lp, 5)
	fh := alGet(bmap, hn)
	dps := xaAirOptLoopParamVars(alVecRef(dk, 1), nil)
	dterm := xaAirMkTerm(
		"br",
		[]any{alHead(cr), []any{alSym("blk-ref"), fh, dps}, []any{alSym("blk-ref"), hn, dps}},
		nil,
		nil,
	)
	dblk := xaAirOptLoopDispBlk(dk, alTail(cr), dterm)
	return alCons(xaAirOptLoopAssemble(fn, fx, lp, rm, alCons(dblk, cb2), alVecRef(dk, 0)), []any{hn, fh})
}

// Strength-reduction spec of an instruction, or nil: ('b K) for X * K or X << s (K = 2^s, or an invariant `i64` K),
// ('s K) for (l.sar X 3) * K with K an integer multiple of 8 (tagged fixnum IV).
func xaAirOptLoopSrSpec(ins any, lp any, iv any, fx any) any {
	op := xaAirOptLicmOpstr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	ds := xaAirInstDsts(ins)
	if (!(pairp(ds) &&
		(alTail(ds) == nil) &&
		alEqual(nth(1, alHead(ds)), "i64") &&
		(xaListLen(args) == 2))) {
		return nil
	} else if alEqual(op, "l.mul") {
		r := xaAirOptLoopSrMul(nth(0, args), nth(1, args), lp, iv, fx)
		if (r == nil) {
			return xaAirOptLoopSrMul(nth(1, args), nth(0, args), lp, iv, fx)
		} else {
			return r
		}
	} else if alEqual(op, "l.shl") {
		s := xaAirOptLoopImm(nth(1, args))
		if (numberp(s) && (s >= 1) && (s <= 30)) {
			return xaAirOptLoopSrMul(nth(0, args), []any{alSym("imm-i"), xaAirOptPow2Val(s, 1)}, lp, iv, fx)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Multiplier spec of `x * k` (see xa-air-opt-loop-sr-spec), or nil.
func xaAirOptLoopSrMul(x any, k any, lp any, iv any, fx any) any {
	pn := alVecRef(iv, 1)
	pval := alVecRef(iv, 2)
	kc := xaAirOptLoopImm(k)
	kok := (numberp(kc) && (kc < 2147483648) && (kc > -2147483648) && (!(kc == 0)) && (!(kc == 1)))
	xa := xaAirOptLoopDefArgs(x, fx)
	if alTruthy(xaAirOptLoopXP(x, pn, pval, fx)) {
		if alTruthy(kok) {
			return []any{alSym("b"), kc}
		} else if (alTruthy(xaAirOptLicmVarP(k)) &&
			alEqual(xaAirOptLicmTypeOf(nth(1, k), alVecRef(fx, 2)), "i64") &&
			alTruthy(xaAirOptLoopInvP(k, lp, fx))) {
			return []any{alSym("b"), k}
		} else {
			return nil
		}
	} else if (alTruthy(pval) &&
		alTruthy(kok) &&
		((kc & 7) == 0) &&
		alEqual(xaAirOptLoopDefOp(x, fx), "l.sar") &&
		alEqual(nth(1, xa), []any{alSym("imm-i"), 3}) &&
		alTruthy(xaAirOptLoopXP(nth(0, xa), pn, true, fx)) &&
		alTruthy(xaAirOptLoopFixParamP(pn, lp, fx))) {
		return []any{alSym("s"), kc}
	} else {
		return nil
	}
}

// True when header parameter `pn` carries the `fix` fact (every value a tagged fixnum, raw bits a multiple of 8).
func xaAirOptLoopFixParamP(pn any, lp any, fx any) any {
	hps := xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0)))
	k := xaAirOptLoopParamIdx(hps, pn, 0)
	return alAnd((k >= 0), func() any { return xaAirOptLicmTagP(nth(2, nth(k, hps)), "fix") })
}

// Strength-reduction candidates (dst-name spec) of the loop blocks, at most `room`.
func xaAirOptLoopSrCands(bids any, lp any, iv any, fx any, room int64, acc any) any {
	if ((bids == nil) || (room <= xaListLen(acc))) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(alVecRef(fx, 0), alHead(bids)))
		return xaAirOptLoopSrCands(
			alTail(bids),
			lp,
			iv,
			fx,
			room,
			xaAirOptLoopSrCandsInsts(insts, 0, alLen(insts), lp, iv, fx, room, acc),
		)
	}
}

// Candidate scan over insts[i..n) of one block.
func xaAirOptLoopSrCandsInsts(insts any, i int64, n int64, lp any, iv any, fx any, room int64, acc any) any {
	if ((i >= n) || (room <= xaListLen(acc))) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		sp := xaAirOptLoopSrSpec(ins, lp, iv, fx)
		return xaAirOptLoopSrCandsInsts(
			insts,
			alWrap((i + 1)),
			n,
			lp,
			iv,
			fx,
			room,
			func() any { if (sp == nil) { return acc }; return alCons([]any{nth(0, alHead(xaAirInstDsts(ins))), sp}, acc) }(),
		)
	}
}

// Emits the entry value Q0 and the step S of one candidate at the dispatch block: returns ((q0 s) . state).
func xaAirOptLoopSrInit(cand any, b0 any, lp any, iv any, fx any, am any, ms any) any {
	sp := nth(1, cand)
	k := nth(1, sp)
	c := alVecRef(iv, 5)
	x0 := func() any { if alEq(nth(0, sp), alSym("s")) { return xaAirOptLoopEmit(ms, "lv_x0", "i64", "l.sar", []any{b0, []any{alSym("imm-i"), 3}}, fx) }; return alCons(b0, ms) }()
	km := func() any { if numberp(k) { return alCons([]any{alSym("imm-i"), k}, alTail(x0)) }; return xaAirOptLoopMat(k, lp, fx, am, alTail(x0), 0) }()
	q0 := xaAirOptLoopEmit(alTail(km), "lv_q0", "i64", "l.mul", []any{alHead(x0), alHead(km)}, fx)
	cs := func() any { if alEq(nth(0, sp), alSym("s")) { return alWrap(alDiv(c, 8)) }; return c }()
	st := func() any {
		if numberp(k) {
			return alCons([]any{alSym("imm-i"), alWrap((cs * k))}, alTail(q0))
		} else {
			return xaAirOptLoopEmit(
				alTail(q0),
				"lv_qs",
				"i64",
				"l.mul",
				[]any{alHead(km), []any{alSym("imm-i"), cs}},
				fx,
			)
		}
	}()
	return alCons([]any{alHead(q0), alHead(st)}, alTail(st))
}

// Emits Q0 and S for every candidate: returns (((q0 s) ...) . state).
func xaAirOptLoopSrInits(cands any, b0 any, lp any, iv any, fx any, am any, ms any, acc any) any {
	if (cands == nil) {
		return alCons(reverse(acc), ms)
	} else {
		r := xaAirOptLoopSrInit(alHead(cands), b0, lp, iv, fx, am, ms)
		return xaAirOptLoopSrInits(alTail(cands), b0, lp, iv, fx, am, alTail(r), alCons(alHead(r), acc))
	}
}

// New header parameters (q i64), latch increments `(= (qn i64) (l.add q s))`, the latch's extra edge arguments and
// the substitution candidate-dst -> q, as (params incs latch-args subst taken).
func xaAirOptLoopSrNames(cands any, qs any, fx any, taken any, ps any, incs any, las any, subst any) any {
	if (cands == nil) {
		return []any{reverse(ps), reverse(incs), reverse(las), subst, taken}
	} else {
		q := xaAirOptLicmFresh("lv_q", "_", 0, alVecRef(fx, 2), taken)
		qn := xaAirOptLicmFresh("lv_qn", "_", 0, alVecRef(fx, 2), alPut(taken, q, true))
		return xaAirOptLoopSrNames(
			alTail(cands),
			alTail(qs),
			fx,
			alPut(alPut(taken, q, true), qn, true),
			alCons([]any{q, "i64"}, ps),
			alCons(xaAirMkInst(
				[]any{[]any{qn, "i64"}},
				"l.add",
				[]any{[]any{alSym("var"), q}, nth(1, alHead(qs))},
				nil,
				nil,
				nil,
			), incs),
			alCons([]any{alSym("var"), qn}, las),
			alPut(subst, nth(0, alHead(cands)), []any{alSym("var"), q}),
		)
	}
}

// Removes the instructions whose single destination is in `dead` from insts[i..n).
func xaAirOptLoopDrop(insts any, i int64, n int64, dead any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		hit := (pairp(ds) && (alTail(ds) == nil) && alHas(dead, nth(0, alHead(ds))))
		return xaAirOptLoopDrop(
			insts,
			alWrap((i + 1)),
			n,
			dead,
			func() any { if alTruthy(hit) { return acc }; return alCons(ins, acc) }(),
		)
	}
}

// Strength reduction of one canonical plain-add loop: returns (new-fn . header-names) or nil.
func xaAirOptLoopLsr(fn any, fx any, lp any, iv any) any {
	hps := xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0)))
	room := func() any { if alEq(alVecRef(iv, 8), alSym("add")) { return func() any { if (xaListLen(hps) < 8) { return 2 }; return alWrap((10 - xaListLen(hps))) }() }; return 0 }()
	cands := func() any { if (room > 0) { return reverse(xaAirOptLoopSrCands(alVecRef(lp, 2), lp, iv, fx, room, nil)) }; return nil }()
	if (cands == nil) {
		return nil
	} else {
		dk := xaAirOptLoopDisp(lp, fx, map[any]any{})
		b0 := xaAirOptLoopB0(iv, dk, xaAirOptLoopMs(alVecRef(dk, 3)), fx)
		ir := xaAirOptLoopSrInits(cands, alHead(b0), lp, iv, fx, alVecRef(dk, 2), alTail(b0), nil)
		return xaAirOptLoopLsrApply(fn, fx, lp, cands, dk, ir)
	}
}

// Rewriting half of xa-air-opt-loop-lsr: adds the Q header parameters and latch increments, drops the candidates,
// substitutes their uses by Q, and enters through a dispatch block that jumps to the header with Q0.
func xaAirOptLoopLsrApply(fn any, fx any, lp any, cands any, dk any, ir any) any {
	blocks := alVecRef(fx, 0)
	h := alVecRef(lp, 0)
	la := alVecRef(lp, 3)
	ms := alTail(ir)
	nm := xaAirOptLoopSrNames(cands, alHead(ir), fx, alVecRef(ms, 1), nil, nil, nil, map[any]any{})
	dead := xaAirOptLoopCandSet(cands, map[any]any{})
	hblk := alVecRef(blocks, h)
	lblk := alVecRef(blocks, la)
	lins := xaAirBlkInsts(lblk)
	h2 := xaAirMkBlk(
		h,
		xaAirBlkName(hblk),
		append(xaAirBlkParams(hblk), nth(0, nm)),
		xaAirBlkInsts(hblk),
		xaAirBlkTerm(hblk),
		xaAirBlkAttrs(hblk),
	)
	l2 := xaAirOptLoopWith(
		lblk,
		xaAirListToVec(append(xaAirOptLoopDrop(lins, 0, alLen(lins), dead, nil), nth(1, nm))),
		xaAirOptLoopRtTerm(xaAirBlkTerm(lblk), map[any]any{}, alVecRef(lp, 5), nth(2, nm)),
	)
	rm := xaAirOptLoopDropBlks(alVecRef(lp, 2), blocks, dead, alPut(alPut(map[any]any{}, la, l2), h, h2))
	dterm := xaAirOptLoopJump(
		[]any{
			alSym("blk-ref"),
			alVecRef(lp, 5),
			append(xaAirOptLoopParamVars(alVecRef(dk, 1), nil), xaAirOptLoopQ0s(alHead(ir), nil)),
		},
	)
	dblk := xaAirOptLoopDispBlk(dk, []any{alVecRef(ms, 0), nth(4, nm), alVecRef(ms, 2)}, dterm)
	f1 := xaAirOptLoopAssemble(fn, fx, lp, rm, []any{dblk}, alVecRef(dk, 0))
	bs := xaAirFnBlocks(f1)
	return alCons(xaAirOptRebuildFn(f1, xaAirOptApplySubstBlks(bs, 0, alLen(bs), nth(3, nm), nil)), []any{alVecRef(lp, 5)})
}

// Entry values Q0 of the candidate inits.
func xaAirOptLoopQ0s(inits any, acc any) any {
	if (inits == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopQ0s(alTail(inits), alCons(nth(0, alHead(inits)), acc))
	}
}

// Set of candidate destination names.
func xaAirOptLoopCandSet(cands any, m any) any {
	if (cands == nil) {
		return m
	} else {
		return xaAirOptLoopCandSet(alTail(cands), alPut(m, nth(0, alHead(cands)), true))
	}
}

// Drops the candidate instructions from every loop block into the replacement map (keeping prior replacements).
func xaAirOptLoopDropBlks(bids any, blocks any, dead any, rm any) any {
	if (bids == nil) {
		return rm
	} else {
		blk := func() any { if alHas(rm, alHead(bids)) { return alGet(rm, alHead(bids)) }; return alVecRef(blocks, alHead(bids)) }()
		insts := xaAirBlkInsts(blk)
		return xaAirOptLoopDropBlks(
			alTail(bids),
			blocks,
			dead,
			alPut(rm, alHead(bids), xaAirOptLoopWith(
				blk,
				xaAirListToVec(xaAirOptLoopDrop(insts, 0, alLen(insts), dead, nil)),
				xaAirBlkTerm(blk),
			)),
		)
	}
}

// True when no loop block is `cold` (tiny hot loops only).
func xaAirOptLoopNoColdP(bids any, blocks any) any {
	if (bids == nil) {
		return true
	} else if alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(alVecRef(blocks, alHead(bids))), "cold")) {
		return nil
	} else {
		return xaAirOptLoopNoColdP(alTail(bids), blocks)
	}
}

// Unroll factor of a canonical loop with induction record `iv`: 4, 2, or 0 when the loop is not a tiny pure loop.
func xaAirOptLoopFactor(lp any, iv any, fx any) any {
	blocks := alVecRef(fx, 0)
	bids := alVecRef(lp, 2)
	n := xaAirOptLoopNinsts(bids, blocks, 0)
	sum := xaAirOptLicmSummary(
		bids,
		xaAirOptLicmBmInit(blocks, 0, alLen(blocks), map[any]any{}),
		blocks,
		[]any{nil, nil, nil},
	)
	if ((xaListLen(bids) > 4) ||
		(n > 16) ||
		alTruthy(nth(0, sum)) ||
		alTruthy(nth(1, sum)) ||
		alTruthy(nth(2, sum))) {
		return 0
	} else if (!(alTruthy(xaAirOptLoopNoColdP(bids, blocks)))) {
		return 0
	} else if (!(alTruthy(xaAirOptLoopClosedP(bids, alVecRef(lp, 0), alVecRef(lp, 1), blocks, alVecRef(fx, 1))))) {
		return 0
	} else if (n <= 10) {
		return 4
	} else {
		return 2
	}
}

// Clones the loop `f` times: returns (copies . taken) with copies a list of #(blocks bmap vmap).
func xaAirOptLoopCopies(blks any, fx any, f int64, taken any, acc any) any {
	if (f <= 0) {
		return alCons(reverse(acc), taken)
	} else {
		cl := xaAirOptLoopClone(blks, fx, "_lu", taken)
		return xaAirOptLoopCopies(blks, fx, alWrap((f - 1)), alVecRef(cl, 3), alCons(cl, acc))
	}
}

// Rewrites copy j of the unrolled body: its header ends in `br (l.lt X_j Lm) T_j H` for j = 0 and in a jump to T_j
// otherwise, and its latch edge enters the header of the next copy (copy 0 after the last).
func xaAirOptLoopUnrollCopy(cl any, nextHn any, lp any, iv any, fx any, lm any, cu any) any {
	bmap := alVecRef(cl, 1)
	vmap := alVecRef(cl, 2)
	hn := alGet(bmap, alVecRef(lp, 5))
	ln := alGet(bmap, xaAirBlkName(alVecRef(alVecRef(fx, 0), alVecRef(lp, 3))))
	hb := xaAirOptLoopFindNamed(alVecRef(cl, 0), hn)
	tref := nth(1, xaAirTermArgs(xaAirBlkTerm(hb)))
	hb2 := func() any { if (cu == nil) { return xaAirOptLoopWith(hb, xaAirBlkInsts(hb), xaAirOptLoopJump(tref)) }; return xaAirOptLoopUnrollHead(hb, tref, lp, iv, vmap, lm, cu) }()
	b0 := xaAirOptLoopReplaceNamed(alVecRef(cl, 0), hn, hb2, nil)
	b1 := func() any { if (cu == nil) { return b0 }; return xaAirOptLoopMoveTick(b0, hn, nth(1, tref)) }()
	lb := xaAirOptLoopFindNamed(b1, ln)
	return xaAirOptLoopReplaceNamed(
		b1,
		ln,
		xaAirOptLoopRetarget(lb, alPut(map[any]any{}, hn, nextHn), nil, nil),
		nil,
	)
}

// Attribute list without `loop-header` items.
func xaAirOptLoopNoLh(attrs any, acc any) any {
	if (attrs == nil) {
		return reverse(acc)
	} else if alEqual(alStr(alHead(attrs)), "loop-header") {
		return xaAirOptLoopNoLh(alTail(attrs), acc)
	} else {
		return xaAirOptLoopNoLh(alTail(attrs), alCons(alHead(attrs), acc))
	}
}

// Moves the `loop-header` mark of copy 0 from its header `hn` to its guard's true block `tn`: the sandbox fuel tick then runs
// once per iteration, and a failing guard reaches the original header (which ticks) without a second tick. A header
// without the mark leaves `blks` unchanged.
func xaAirOptLoopMoveTick(blks any, hn any, tn any) any {
	hb := xaAirOptLoopFindNamed(blks, hn)
	tb := xaAirOptLoopFindNamed(blks, tn)
	if (!(alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(hb), "loop-header")))) {
		return blks
	} else {
		h2 := xaAirMkBlk(
			-1,
			xaAirBlkName(hb),
			xaAirBlkParams(hb),
			xaAirBlkInsts(hb),
			xaAirBlkTerm(hb),
			xaAirOptLoopNoLh(xaAirBlkAttrs(hb), nil),
		)
		t2 := xaAirMkBlk(
			-1,
			tn,
			xaAirBlkParams(tb),
			xaAirBlkInsts(tb),
			xaAirBlkTerm(tb),
			alCons("loop-header", xaAirOptLoopNoLh(xaAirBlkAttrs(tb), nil)),
		)
		return xaAirOptLoopReplaceNamed(xaAirOptLoopReplaceNamed(blks, hn, h2, nil), tn, t2, nil)
	}
}

// Header of copy 0: appends `(= (cu b1) (l.lt X_0 Lm))` and branches to T_0 or to the original header.
func xaAirOptLoopUnrollHead(hb any, tref any, lp any, iv any, vmap any, lm any, cu any) any {
	x := alVecRef(iv, 3)
	x0 := func() any { if alHas(vmap, nth(1, x)) { return alGet(vmap, nth(1, x)) }; return x }()
	ci := xaAirMkInst([]any{[]any{cu, "b1"}}, "l.lt", []any{x0, lm}, nil, nil, nil)
	insts := xaAirBlkInsts(hb)
	return xaAirOptLoopWith(
		hb,
		xaAirOptLicmVecAppend(insts, 0, alLen(insts), []any{ci}, nil),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), cu},
				tref,
				[]any{alSym("blk-ref"), alVecRef(lp, 5), xaAirOptLoopParamVars(xaAirBlkParams(hb), nil)},
			},
			nil,
			nil,
		),
	)
}

// Rewrites every copy (j = 0..f-1, `hs` the headers from copy j on, `h0` the header of copy 0) and concatenates
// their blocks.
func xaAirOptLoopUnrollAll(cls any, hs any, h0 any, lp any, iv any, fx any, lm any, cu any, j int64, acc any) any {
	if (cls == nil) {
		return acc
	} else {
		next := func() any { if (alTail(hs) == nil) { return h0 }; return nth(1, hs) }()
		return xaAirOptLoopUnrollAll(
			alTail(cls),
			alTail(hs),
			h0,
			lp,
			iv,
			fx,
			lm,
			cu,
			alWrap((j + 1)),
			append(
				acc,
				xaAirOptLoopUnrollCopy(
					alHead(cls),
					next,
					lp,
					iv,
					fx,
					lm,
					func() any { if (j == 0) { return cu }; return nil }(),
				),
			),
		)
	}
}

// Copy header names of the clone list.
func xaAirOptLoopCopyHns(cls any, hn any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopCopyHns(alTail(cls), hn, alCons(alGet(alVecRef(alHead(cls), 1), hn), acc))
	}
}

// Unrolling of one tiny canonical loop: returns (new-fn . header-names) or nil.
func xaAirOptLoopUnroll(fn any, fx any, lp any, iv any) any {
	f := xaAirOptLoopFactor(lp, iv, fx)
	k := alWrap((alWrap((f - 1)) * alVecRef(iv, 5)))
	if ((f == 0) || (k >= 1048576)) {
		return nil
	} else {
		dk := xaAirOptLoopDisp(lp, fx, map[any]any{})
		ml := xaAirOptLoopMat(alVecRef(iv, 4), lp, fx, alVecRef(dk, 2), xaAirOptLoopMs(alVecRef(dk, 3)), 0)
		if (ml == nil) {
			return nil
		} else {
			lm := xaAirOptLoopEmit(
				alTail(ml),
				"lv_lm",
				"i64",
				"l.sub",
				[]any{alHead(ml), []any{alSym("imm-i"), k}},
				fx,
			)
			ok := xaAirOptLoopEmit(alTail(lm), "lv_uk", "b1", "l.lt", []any{alHead(lm), alHead(ml)}, fx)
			return xaAirOptLoopUnrollApply(fn, fx, lp, iv, f, dk, alHead(lm), ok)
		}
	}
}

// Rewriting half of xa-air-opt-loop-unroll: builds the copies, chains them, and dispatches on the wrap test.
func xaAirOptLoopUnrollApply(fn any, fx any, lp any, iv any, f any, dk any, lm any, ok any) any {
	blocks := alVecRef(fx, 0)
	ms := alTail(ok)
	cp := xaAirOptLoopCopies(
		xaAirOptLoopCurBlks(alVecRef(lp, 2), map[any]any{}, blocks, nil),
		fx,
		f,
		alVecRef(ms, 1),
		nil,
	)
	cu := xaAirOptLicmFresh("lv_cu", "_", 0, alVecRef(fx, 2), alTail(cp))
	hns := xaAirOptLoopCopyHns(alHead(cp), alVecRef(lp, 5), nil)
	cblks := xaAirOptLoopUnrollAll(alHead(cp), hns, alHead(hns), lp, iv, fx, lm, cu, 0, nil)
	dps := xaAirOptLoopParamVars(alVecRef(dk, 1), nil)
	dterm := xaAirMkTerm(
		"br",
		[]any{
			alHead(ok),
			[]any{alSym("blk-ref"), alHead(hns), dps},
			[]any{alSym("blk-ref"), alVecRef(lp, 5), dps},
		},
		nil,
		nil,
	)
	dblk := xaAirOptLoopDispBlk(dk, ms, dterm)
	return alCons(xaAirOptLoopAssemble(fn, fx, lp, map[any]any{}, alCons(dblk, cblks), alVecRef(dk, 0)), alCons(alVecRef(lp, 5), hns))
}

// True when operand `a` (a variable, edge reference or switch arm, recursively) only reads values that dominate
// position `i` of reachable block `b` (block parameters sit at position -1) and every edge matches its target's arity.
func xaAirOptLoopDomOpsP(ops any, b any, i int64, fx any) any {
	if (ops == nil) {
		return true
	} else {
		a := alHead(ops)
		if alTruthy(xaAirOptLoopRefP(a)) {
			return alAnd(
				xaAirOptLoopArityP(a, fx),
				func() any {
					return xaAirOptLoopDomOpsP(append(nth(2, a), alTail(ops)), b, i, fx)
				},
			)
		} else if (pairp(a) && alEq(alHead(a), alSym("sw-arm"))) {
			return xaAirOptLoopDomOpsP(alCons(nth(2, a), alTail(ops)), b, i, fx)
		} else if (!alTruthy(xaAirOptLicmVarP(a))) {
			return xaAirOptLoopDomOpsP(alTail(ops), b, i, fx)
		} else if alTruthy(xaAirOptLoopDomUseP(alGet(alVecRef(fx, 2), nth(1, a)), b, i, fx)) {
			return xaAirOptLoopDomOpsP(alTail(ops), b, i, fx)
		} else {
			return nil
		}
	}
}

// True when block reference `r` names an existing block and passes one argument of the right type per parameter.
func xaAirOptLoopArityP(r any, fx any) any {
	t0 := alGet(alVecRef(fx, 1), nth(1, r))
	return alAnd(
		numberp(t0),
		func() any {
			return alAnd(
				(xaListLen(nth(2, r)) == xaListLen(xaAirBlkParams(alVecRef(alVecRef(fx, 0), t0)))),
				func() any {
					return xaAirOptLoopArgTypesP(nth(2, r), xaAirBlkParams(alVecRef(alVecRef(fx, 0), t0)), fx)
				},
			)
		},
	)
}

// True when every variable edge argument has its target parameter's type (immediates are not checked).
func xaAirOptLoopArgTypesP(args any, ps any, fx any) any {
	if ((args == nil) || (ps == nil)) {
		return true
	} else if (alTruthy(xaAirOptLicmVarP(alHead(args))) &&
		(!(alEqual(xaAirOptLicmTypeOf(nth(1, alHead(args)), alVecRef(fx, 2)), nth(1, alHead(ps)))))) {
		return nil
	} else {
		return xaAirOptLoopArgTypesP(alTail(args), alTail(ps), fx)
	}
}

// True when the value-table entry `e` of a used value defines it before position `i` of block `b` or in a dominator.
func xaAirOptLoopDomUseP(e any, b any, i int64, fx any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				numberp(nth(3, e)),
				func() any {
					return alAnd(
						numberp(nth(4, e)),
						func() any {
							return func() any { if (nth(3, e) == b) { return (nth(4, e) < i) }; return xaAirVDomP(nth(3, e), b, alVecRef(fx, 5)) }()
						},
					)
				},
			)
		},
	)
}

// True when every instruction and the terminator of reachable block `b` read only dominating values.
func xaAirOptLoopDomInstsP(insts any, i int64, n int64, b any, fx any) any {
	if (i >= n) {
		return true
	} else {
		return alAnd(
			xaAirOptLoopDomOpsP(xaAirInstArgs(alVecRef(insts, i)), b, i, fx),
			func() any {
				return xaAirOptLoopDomInstsP(insts, alWrap((i + 1)), n, b, fx)
			},
		)
	}
}

// SSA safety net over the reachable blocks `rpo` of a rewritten function: every use is dominated by its definition.
func xaAirOptLoopSsaOkP(rpo any, fx any) any {
	if (rpo == nil) {
		return true
	} else {
		blk := alVecRef(alVecRef(fx, 0), alHead(rpo))
		insts := xaAirBlkInsts(blk)
		n := alLen(insts)
		term := xaAirBlkTerm(blk)
		return alAnd(
			xaAirOptLoopDomInstsP(insts, 0, n, alHead(rpo), fx),
			func() any {
				return alAnd(
					xaAirOptLoopDomOpsP(
						func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }(),
						alHead(rpo),
						n,
						fx,
					),
					func() any {
						return xaAirOptLoopSsaOkP(alTail(rpo), fx)
					},
				)
			},
		)
	}
}

// True when a rewritten function keeps SSA dominance on its reachable blocks (checked before it is accepted).
func xaAirOptLoopFnOkP(fn any) any {
	blocks := xaAirFnBlocks(fn)
	blkidx := xaAirFnBlkidx(fn)
	pri := xaAirOptBlksPri(blocks, blkidx)
	fx := []any{blocks, blkidx, xaAirFnValtbl(fn), nth(0, pri), nth(1, pri), nth(2, pri), nil, nil}
	return xaAirOptLoopSsaOkP(nth(1, pri), fx)
}

// Applies transformation `kind` ('bce, 'lsr or 'unroll) to a canonical loop: (new-fn . header-names) or nil.
func xaAirOptLoopApply(kind any, fn any, fx any, lp any, iv any) any {
	if alEq(kind, alSym("bce")) {
		return xaAirOptLoopBce(fn, fx, lp, iv)
	} else if alEq(kind, alSym("lsr")) {
		return xaAirOptLoopLsr(fn, fx, lp, iv)
	} else {
		return xaAirOptLoopUnroll(fn, fx, lp, iv)
	}
}

// Marks `kind` done for every header name.
func xaAirOptLoopMark(kind any, names any, done any) any {
	if (names == nil) {
		return done
	} else {
		return xaAirOptLoopMark(
			kind,
			alTail(names),
			alPut(done, alCat(alStr(kind), alCat(":", alHead(names))), true),
		)
	}
}

// Gives an entry-block loop header a fresh empty preheader so the header has a unique outside predecessor.
func xaAirOptLoopCanonEntry(fn any, fx any) any {
	blks := xaAirOptLicmVecToList(alVecRef(fx, 0), alWrap((alLen(alVecRef(fx, 0)) - 1)), nil)
	return xaAirOptRebuildFn(
		fn,
		xaAirListToVec(xaAirOptLicmEntryPre(blks, nil, alVecRef(fx, 1), alVecRef(fx, 2))),
	)
}

// Tries `kind` on the headers `hdrs` (inner loops first): returns (fn done real-p), or nil when no header is left.
func xaAirOptLoopTry(kind any, hdrs any, fn any, fx any, done any) any {
	if (hdrs == nil) {
		return nil
	} else {
		h := alHead(hdrs)
		hn := xaAirBlkName(alVecRef(alVecRef(fx, 0), h))
		key := alCat(alStr(kind), alCat(":", hn))
		lp := func() any { if alHas(done, key) { return nil }; return xaAirOptLoopRec(h, fx) }()
		iv := func() any { if (lp == nil) { return nil }; return xaAirOptLoopIv(lp, fx) }()
		if alHas(done, key) {
			return xaAirOptLoopTry(kind, alTail(hdrs), fn, fx, done)
		} else if (iv == nil) {
			return xaAirOptLoopTry(kind, alTail(hdrs), fn, fx, alPut(done, key, true))
		} else if alEq(alVecRef(lp, 4), alSym("entry")) {
			return []any{xaAirOptLoopCanonEntry(fn, fx), done, nil}
		} else {
			r := xaAirOptLoopApply(kind, fn, fx, lp, iv)
			if ((r == nil) || (!alTruthy(xaAirOptLoopFnOkP(alHead(r))))) {
				return xaAirOptLoopTry(kind, alTail(hdrs), fn, fx, alPut(done, key, true))
			} else {
				return []any{alHead(r), xaAirOptLoopMark(kind, alTail(r), alPut(done, key, true)), true}
			}
		}
	}
}

// Runs `kind` until no loop is left, the budget is spent or the function has grown past 600 blocks: (fn done count).
func xaAirOptLoopPhase(kind any, fn any, done any, cnt int64, left int64) any {
	fx := func() any { if ((left <= 0) || (alLen(xaAirFnBlocks(fn)) > 600)) { return nil }; return xaAirOptLoopFcx(fn) }()
	if (fx == nil) {
		return []any{fn, done, cnt}
	} else {
		r := xaAirOptLoopTry(kind, xaAirOptLicmHeaders(alVecRef(fx, 4), alVecRef(fx, 6), nil), fn, fx, done)
		if (r == nil) {
			return []any{fn, done, cnt}
		} else {
			return xaAirOptLoopPhase(
				kind,
				nth(0, r),
				nth(1, r),
				func() any { if alTruthy(nth(2, r)) { return alWrap((cnt + 1)) }; return cnt }(),
				alWrap((left - 1)),
			)
		}
	}
}

// Runs nested fact propagation, BCE, 128-bit SIMD vectorization (skipped on targets without 128-bit SIMD such as
// wasm32, marked `no-loop-vec`), strength-reduction and unrolling phases: returns (fn count).
func xaAirOptLoopPhases(fn any) any {
	f0 := xaAirOptLoopPropFacts(fn)
	p1 := xaAirOptLoopPhase(alSym("bce"), f0, map[any]any{}, 0, 6)
	f1 := func() any { if (nth(2, p1) > 0) { return xaAirOptLFnCore(nth(0, p1)) }; return nth(0, p1) }()
	noVec := xaAirOptLicmTagP(xaAirFnAttrs(f1), "no-loop-vec")
	pv := func() any { if alTruthy(noVec) { return []any{f1, nth(1, p1), nth(2, p1)} }; return xaAirOptLoopVecPhase(f1, nth(1, p1), nth(2, p1), 4) }()
	f2 := func() any { if (nth(2, pv) > nth(2, p1)) { return xaAirOptLFnCore(nth(0, pv)) }; return nth(0, pv) }()
	p2 := xaAirOptLoopPhase(alSym("lsr"), f2, nth(1, pv), nth(2, pv), 6)
	p3 := xaAirOptLoopPhase(alSym("unroll"), nth(0, p2), nth(1, p2), nth(2, p2), 6)
	return []any{nth(0, p3), nth(2, p3)}
}

// Public AIR-L loop pass: loop BCE versioning, IV strength reduction and selective unrolling on `loop-opt`
// functions, followed by the AIR-L core cleanup and LICM. Returns the input function unchanged when nothing applies.
func xaAirOptLoopFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	blkidx := xaAirFnBlkidx(fn)
	if ((nb <= 1) || (nb > 400) || (blkidx == nil)) {
		return fn
	} else if (!alTruthy(xaAirOptLoopEnabledP(fn))) {
		return fn
	} else if (!(alTruthy(xaAirOptLicmHasRetreatP(blocks, 0, nb, blkidx)))) {
		return fn
	} else if alTruthy(xaAirOptHasHandlerP(blocks, 0, nb)) {
		return fn
	} else if alTruthy(xaAirOptRpoHasHcaseP(xaAirOptLicmIota(0, nb, nil), blocks)) {
		return fn
	} else {
		r := xaAirOptLoopPhases(fn)
		if (nth(1, r) == 0) {
			return fn
		} else {
			return xaAirOptLicmFn(xaAirOptLFnCore(nth(0, r)))
		}
	}
}

// Applies xa-air-opt-loop-fn to every function of an AIR-L module record.
func xaAirOptLoopMod(lmod any) any {
	return xaAirMkMod(
		xaAirModName(lmod),
		xaAirModData(lmod),
		xaAirOptLoopFns(xaAirModFuncs(lmod), nil),
		xaAirModAttrs(lmod),
	)
}

// Tail-recursive function-list loop backing xa-air-opt-loop-mod.
func xaAirOptLoopFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLoopFns(alTail(fns), alCons(xaAirOptLoopFn(alHead(fns)), acc))
	}
}

// Loop BCE fixtures: a tagged-IV vector loop (versioned), a loop-varying vector (kept), a long exit continuation
// reading header values (exit repair), and a shared exit path (cloned with the header's dominator subtree).
func xaAirOptLoopStBceSrc() any {
	return alCat("  (func lp_bce ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix))) -> (val)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix)))\n", "      (jump (hdr i acc)))\n", "    (block hdr ((bi val (fix)) (ba val (fix))) (attrs loop-header)\n", "      (= (x i64) (l.val.bits bi))\n", "      (= (lim i64) (l.val.bits n))\n", "      (= (c b1) (l.lt x lim))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (x8 i64) (l.add x (i 8)))\n", "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n", "      (= (ix i64) (l.sar x (i 3)))\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult ix ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (w i64) (l.loadx (type i64) v ix (i 8) (i 11)))\n", "      (= (ws i64) (l.shl w (i 3)))\n", "      (= (ab i64) (l.val.bits ba))\n", "      (= (s i64) (l.add ab ws))\n", "      (= (na val) (l.fix.word s) (attr tag0 t))\n", "      (jump (hdr nx na)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret ba)))\n", "  (func lp_var ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64))\n", "      (jump (hdr (i 0) (i 0) v)))\n", "    (block hdr ((i i64) (acc i64) (cv val ((kind i64-vec)))) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ln i64) (l.load (type i64) cv (i 3)))\n", "      (= (ok b1) (l.ult i ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) cv i (i 8) (i 11)))\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2 w)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_exit ((v val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult i ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) v i (i 8) (i 11)))\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (= (r i64) (l.add acc i))\n", "      (jump (lc0 r)))\n", xaAirOptLoopStChain(0, 44, ""), "    (block fin ((r2 i64))\n", "      (ret r2)))\n", "  (func lp_pass ((v val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult i ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) v i (i 8) (i 11)))\n", "      (= (z b1) (l.eq e (i 0)))\n", "      (br z pass cont))\n", "    (block pass ()\n", "      (jump done))\n", "    (block cont ()\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret acc)))\n")
}

// A chain of `n` pass-through blocks `lc<k>` forwarding one `i64` to `fin`, so the exit continuation of `lp_exit` is
// too large to clone and the exit-parameter repair runs instead.
func xaAirOptLoopStChain(k int64, n int64, acc any) any {
	if (k >= n) {
		return acc
	} else {
		nxt := func() any { if (alWrap((k + 1)) == n) { return "fin" }; return alCat("lc", alStr(alWrap((k + 1)))) }()
		return xaAirOptLoopStChain(
			alWrap((k + 1)),
			n,
			alCat(acc, alCat("    (block lc", alCat(alStr(k), alCat(" ((x", alCat(alStr(k), alCat(" i64))\n      (jump (", alCat(nxt, alCat(" x", alCat(alStr(k), ")))\n"))))))))),
		)
	}
}

// Strength-reduction and unrolling fixtures: `i * 24` beside a store (reduced, not unrolled), the variant `i * i`
// beside a store (kept), a tiny pure loop (unrolled 4x), and a zero-step loop (untouched).
func xaAirOptLoopStSrSrc() any {
	return alCat("  (func lp_lsr ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read write trap div noreturn) loop-opt)\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (tm i64) (l.mul i (i 24)))\n", "      (= (a2 i64) (l.add acc tm))\n", "      (l.store (type i64) p (i 0) a2)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_sqr ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read write trap div noreturn) loop-opt)\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (tm i64) (l.mul i i))\n", "      (= (a2 i64) (l.add acc tm))\n", "      (l.store (type i64) p (i 0) a2)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_unroll ((n i64)) -> (i64)\n", "    (attrs (effects div) loop-opt)\n", "    (block entry ((n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (sq i64) (l.mul i i))\n", "      (= (a2 i64) (l.add acc sq))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_step0 ((n i64)) -> (i64)\n", "    (attrs (effects div) loop-opt)\n", "    (block entry ((n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (sq i64) (l.mul i i))\n", "      (= (a2 i64) (l.add acc sq))\n", "      (= (i2 i64) (l.add i (i 0)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n")
}

// Number of instructions with opcode `op` in insts[i..n).
func xaAirOptLoopStNopInsts(insts any, i int64, n int64, op any, acc int64) any {
	if (i >= n) {
		return acc
	} else if alEqual(xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i))), op) {
		return xaAirOptLoopStNopInsts(insts, alWrap((i + 1)), n, op, alWrap((acc + 1)))
	} else {
		return xaAirOptLoopStNopInsts(insts, alWrap((i + 1)), n, op, acc)
	}
}

// Number of instructions with opcode `op` (a string) or blocks with attribute `op` (a symbol) in blocks b..nb-1.
func xaAirOptLoopStCount(blocks any, b int64, nb int64, op any, acc int64) any {
	if (b >= nb) {
		return acc
	} else {
		return xaAirOptLoopStCount(
			blocks,
			alWrap((b + 1)),
			nb,
			op,
			xaAirOptLoopStBlkCount(alVecRef(blocks, b), op, acc),
		)
	}
}

// Adds one block's share of xa-air-opt-loop-st-count to a count.
func xaAirOptLoopStBlkCount(blk any, op any, acc int64) any {
	if stringp(op) {
		return xaAirOptLoopStNopInsts(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), op, acc)
	} else if alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), alStr(op))) {
		return alWrap((acc + 1))
	} else {
		return acc
	}
}

// Count of `op` (see xa-air-opt-loop-st-count) in function `fname` of module `m`, or -1 when it is missing.
func xaAirOptLoopStN(m any, fname any, op any) any {
	fn := xaAirOptLicmStFindFn(m, fname)
	if (fn == nil) {
		return -1
	} else {
		return xaAirOptLoopStCount(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), op, 0)
	}
}

// P9 loop-v2 fixtures: nested loop `kind`+`len-of` propagation, affine reverse scan `n-1-i`, and direct `f64-vec` sub map.
func xaAirOptLoopStV2Src() any {
	return alCat("  (func lp_nested ((v val ((kind i64-vec))) (rows i64) (cols i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (rows i64) (cols i64))\n", "      (= (ln0 i64) (l.load (type i64) v (i 3)) (facts (len-of v)))\n", "      (jump (ohdr (i 0) (i 0) v ln0)))\n", "    (block ohdr ((r i64) (acc i64) (ov val) (oln i64)) (attrs loop-header)\n", "      (= (oc b1) (l.lt r rows))\n", "      (br oc op_in odone))\n", "    (block op_in ()\n", "      (= (base i64) (l.mul r cols))\n", "      (jump (ihdr (i 0) acc ov oln)))\n", "    (block ihdr ((c i64) (iacc i64) (iv val) (iln i64)) (attrs loop-header)\n", "      (= (ic b1) (l.lt c cols))\n", "      (br ic ibody idon))\n", "    (block ibody ()\n", "      (= (idx i64) (l.add base c))\n", "      (= (ok b1) (l.ult idx iln))\n", "      (br ok ird ioob))\n", "    (block ird ()\n", "      (= (e i64) (l.loadx (type i64) iv idx (i 8) (i 11)))\n", "      (= (ia2 i64) (l.add iacc e))\n", "      (= (c2 i64) (l.add c (i 1)))\n", "      (jump (ihdr c2 ia2 iv iln)))\n", "    (block ioob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block idon ()\n", "      (= (r2 i64) (l.add r (i 1)))\n", "      (jump (ohdr r2 iacc ov oln)))\n", "    (block odone ()\n", "      (ret acc)))\n", "  (func lp_rev ((v val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (n i64))\n", "      (= (nm1 i64) (l.sub n (i 1)))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ri i64) (l.sub nm1 i))\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult ri ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) v ri (i 8) (i 11)))\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_fsub ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write trap div noreturn) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (xa f64) (l.loadx (type f64) a i (i 8) (i 11)))\n", "      (= (xb f64) (l.loadx (type f64) b i (i 8) (i 11)))\n", "      (= (df f64) (l.fsub xa xb))\n", "      (l.storex (type f64) d i (i 8) (i 11) df)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret d)))\n")
}

// Parses the fixtures, runs the loop pass and verifies both modules: returns (m0 m verify-in verify-out), or the
// parse error message.
func xaAirOptLoopStMod() any {
	src := alCat("(air-module loop_st (attrs privileged)\n", alCat(xaAirOptLoopStBceSrc(), alCat(xaAirOptLoopStSrSrc(), alCat(xaAirOptLoopStV2Src(), ")\n"))))
	pr := xaAirParseStr(src)
	if alTruthy(xaAirErrP(pr)) {
		return alTail(pr)
	} else {
		m := xaAirOptLoopMod(alTail(pr))
		v0 := xaAirVerifyModOpts(alTail(pr), true)
		v1 := xaAirVerifyModOpts(m, true)
		return []any{alTail(pr), m, (!(alHead(v0) == nil)), (!(alHead(v1) == nil))}
	}
}

// The `lp_bce` fixture without its `loop-opt` attribute is returned unchanged.
func xaAirOptLoopStNoattr(m0 any) any {
	fn := xaAirOptLicmStFindFn(m0, "lp_bce")
	bare := func() any {
		if (fn == nil) {
			return nil
		} else {
			return xaAirMkFn(
				xaAirFnName(fn),
				xaAirFnParams(fn),
				xaAirFnRets(fn),
				xaAirFnEffects(fn),
				xaAirFnCaps(fn),
				xaAirFnBlocks(fn),
				xaAirFnValtbl(fn),
				xaAirFnValord(fn),
				xaAirFnBlkidx(fn),
				nil,
			)
		}
	}()
	return ((!(bare == nil)) && alEq(xaAirOptLoopFn(bare), bare))
}

// True when adding `extra-attr` to fixture `fname` prevents `xa-air-opt-loop-fn` from emitting `op`.
func xaAirOptLoopStAttrNovec(m0 any, fname any, extraAttr any, op any) any {
	fn := xaAirOptLicmStFindFn(m0, fname)
	fn1 := func() any {
		if (fn == nil) {
			return nil
		} else {
			return xaAirMkFn(
				xaAirFnName(fn),
				xaAirFnParams(fn),
				xaAirFnRets(fn),
				xaAirFnEffects(fn),
				xaAirFnCaps(fn),
				xaAirFnBlocks(fn),
				xaAirFnValtbl(fn),
				xaAirFnValord(fn),
				xaAirFnBlkidx(fn),
				alCons(extraAttr, xaAirFnAttrs(fn)),
			)
		}
	}()
	out := func() any { if (fn1 == nil) { return nil }; return xaAirOptLoopFn(fn1) }()
	return ((!(out == nil)) &&
		(xaAirOptLoopStCount(xaAirFnBlocks(out), 0, alLen(xaAirFnBlocks(out)), op, 0) == 0))
}

// Runs the loop-pass self-test: versioned, reduced and unrolled fixtures change as expected, the negative ones stay,
// and the transformed module passes the privileged AIR verifier. Returns nil on success or the failing check names.
func xaAirOptLoopSelftest() any {
	r := xaAirOptLoopStMod()
	if (!pairp(r)) {
		return []any{alCat("loop-parse: ", alStr(r))}
	} else {
		m0 := nth(0, r)
		m := nth(1, r)
		return xaAirOptLicmStFails(
			[]any{
				xaAirOptLicmStCheck(nth(2, r), "loop-fixture-verify"),
				xaAirOptLicmStCheck(nth(3, r), "loop-out-verify"),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_bce", "l.ult") == 1), "loop-bce-check-gone"),
				xaAirOptLicmStCheck(
					(xaAirOptLoopStN(m, "lp_bce", alSym("loop-header")) == 3),
					"loop-bce-versioned-unrolled",
				),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_bce", "v.add") == 1), "loop-bce-vec-add"),
				xaAirOptLicmStCheck(
					(xaAirOptLoopStN(m, "lp_var", alSym("loop-header")) == 1),
					"loop-bce-variant-vec",
				),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_exit", "l.ult") == 1), "loop-bce-exit-repair"),
				xaAirOptLicmStCheck(
					(xaAirOptLoopStN(m, "lp_exit", alSym("loop-header")) == 3),
					"loop-bce-exit-versioned",
				),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_exit", "v.add") == 1), "loop-bce-exit-vec-add"),
				xaAirOptLicmStCheck(xaAirOptLoopStNoattr(m0), "loop-no-attr"),
				xaAirOptLicmStCheck(
					(xaAirOptLoopStN(m, "lp_pass", alSym("loop-header")) == 2),
					"loop-bce-shared-exit-cloned",
				),
				xaAirOptLicmStCheck(
					(xaAirOptLoopStN(m, "lp_pass", "l.ult") == 1),
					"loop-bce-shared-exit-check-gone",
				),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_lsr", "l.mul") == 1), "loop-lsr-mul-reduced"),
				xaAirOptLicmStCheck(
					(xaAirOptLoopStN(m, "lp_lsr", alSym("loop-header")) == 1),
					"loop-lsr-no-unroll",
				),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_sqr", "l.mul") == 1), "loop-lsr-variant-kept"),
				xaAirOptLicmStCheck(
					(xaAirOptLoopStN(m, "lp_unroll", alSym("loop-header")) == 5),
					"loop-unroll-4x",
				),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_unroll", "l.mul") == 5), "loop-unroll-body"),
				xaAirOptLicmStCheck(
					alEq(xaAirOptLicmStFindFn(m, "lp_step0"), xaAirOptLicmStFindFn(m0, "lp_step0")),
					"loop-step0-untouched",
				),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_nested", "l.ult") == 1), "loop-nested-len-prop-bce"),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_rev", "l.ult") == 1), "loop-affine-rev-bce"),
				xaAirOptLicmStCheck((xaAirOptLoopStN(m, "lp_fsub", "v.sub") == 1), "loop-vec-fsub"),
				xaAirOptLicmStCheck(
					xaAirOptLoopStAttrNovec(m0, "lp_bce", "no-loop-vec", "v.add"),
					"loop-novec-red",
				),
				xaAirOptLicmStCheck(
					xaAirOptLoopStAttrNovec(m0, "lp_fsub", "no-loop-vec", "v.sub"),
					"loop-novec-map",
				),
				xaAirOptLicmStCheck(
					xaAirOptLoopStAttrNovec(m0, "lp_fsub", "acr-preempt", "v.sub"),
					"loop-acr-nomap",
				),
			},
			nil,
		)
	}
}

