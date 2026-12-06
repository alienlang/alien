// [Alien pure view (go) | 91 fns, 0 structs | 0 effectful]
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

// Normalizes an AIR opcode (string or symbol) to its string spelling.
func xaAirOptLicmOpstr(op any) any {
	if stringp(op) {
		return op
	} else {
		return alStr(op)
	}
}

// Linear string membership over a short constant list.
func xaAirOptLicmStrInP(s any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaAirOptLicmStrInP(s, alTail(xs))
	}
}

// Total, effect-free, non-trapping opcodes whose speculative execution in a preheader is always safe.
func xaAirOptLicmPureOps() any {
	return []any{
		"l.add",
		"l.sub",
		"l.mul",
		"l.and",
		"l.or",
		"l.xor",
		"l.shl",
		"l.shr",
		"l.sar",
		"l.neg",
		"l.not",
		"l.mulh",
		"l.umulh",
		"l.select",
		"l.zext",
		"l.sext",
		"l.trunc",
		"l.val.bits",
		"l.fix.word",
		"l.fadd",
		"l.fsub",
		"l.fmul",
		"l.fdiv",
		"l.fsqrt",
		"l.fma",
		"l.fmin",
		"l.fmax",
		"l.cvt.i64.f64",
		"l.cvt.f64.i64",
		"l.cvt.f32.f64",
		"l.cvt.f64.f32",
		"l.bitcast",
		"l.popcnt",
		"l.clz",
		"l.ctz",
		"l.bswap",
		"l.rotr32",
		"l.ptr.add",
		"l.sym.addr",
		"h.const",
	}
}

// True when an AIR fact list proves a packed typed vector kind (whose +8 length word is immutable forever).
func xaAirOptLicmPvecKindP(facts any) any {
	if (facts == nil) {
		return nil
	} else if (pairp(alHead(facts)) && alEqual(alHead(alHead(facts)), "kind") && pairp(alTail(alHead(facts)))) {
		k := nth(1, alHead(facts))
		if (alEqual(k, "i64-vec") ||
			alEqual(k, "f64-vec") ||
			alEqual(k, "i32-vec") ||
			alEqual(k, "f32-vec") ||
			alEqual(k, "u8-vec")) {
			return true
		} else {
			return xaAirOptLicmPvecKindP(alTail(facts))
		}
	} else {
		return xaAirOptLicmPvecKindP(alTail(facts))
	}
}

// True when `l.tc.load` reads the immutable process-wide `sandbox` slot.
func xaAirOptLicmSandboxTcP(op any, args any) any {
	return (alEqual(op, "l.tc.load") &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEq(alHead(nth(1, args)), alSym("imm-sym")) &&
		alEqual(alStr(nth(1, nth(1, args))), "sandbox"))
}

// True when `l.load` reads offset 3 (+8 untagged length word) of a `val` with proven packed-vector kind.
func xaAirOptLicmVecLenArgsP(args any, valtbl any) any {
	return alAnd(
		pairp(args),
		func() any {
			return alAnd(
				pairp(alTail(args)),
				func() any {
					return alAnd(
						pairp(alTail(alTail(args))),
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
													return alAnd(
														alEq(alHead(nth(2, args)), alSym("imm-i")),
														func() any {
															return alAnd(
																(nth(1, nth(2, args)) == 3),
																func() any {
																	return xaAirOptLicmPvecKindP(xaAirOptLicmFactsOf(nth(1, nth(1, args)), valtbl))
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

// Classifies an opcode as 'pure, 'div (traps only on a zero divisor), 'load (may fault), 'tc-load or nil.
func xaAirOptLicmOpClass(op any) any {
	if alTruthy(xaAirOptLicmStrInP(op, xaAirOptLicmPureOps())) {
		return alSym("pure")
	} else if (alEqual(op, "l.sdiv") ||
		alEqual(op, "l.udiv") ||
		alEqual(op, "l.srem") ||
		alEqual(op, "l.urem")) {
		return alSym("div")
	} else if (alEqual(op, "l.load") || alEqual(op, "l.load.imm")) {
		return alSym("load")
	} else if alEqual(op, "l.tc.load") {
		return alSym("tc-load")
	} else {
		return nil
	}
}

// Free re-tags that cost no machine work; like constants they move only to feed another hoisted instruction.
func xaAirOptLicmFreeOpP(op any) any {
	return (alEqual(op, "h.const") || alEqual(op, "l.val.bits") || alEqual(op, "l.fix.word"))
}

// True when an operand is an SSA variable reference.
func xaAirOptLicmVarP(opnd any) any {
	return (pairp(opnd) && alEq(alHead(opnd), alSym("var")))
}

// True when an operand list holds no SSA variable reference (an all-immediate constant computation).
func xaAirOptLicmNoVarsP(args any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaAirOptLicmVarP(alHead(args))) {
		return nil
	} else {
		return xaAirOptLicmNoVarsP(alTail(args))
	}
}

// Bit mask of an integer type narrower than 64 bits, 0 for `i64` (full width) and -1 for any other type.
func xaAirOptLicmWidthMask(dty any) any {
	if alEqual(dty, "i8") {
		return 255
	} else if alEqual(dty, "i16") {
		return 65535
	} else if alEqual(dty, "i32") {
		return 4294967295
	} else if alEqual(dty, "i64") {
		return 0
	} else {
		return -1
	}
}

// True when the divisor operand of a `dty` division is an integer immediate that stays non-zero after truncation
// to the `dty` width (so `(i 256)` divides an `i8` by zero and is rejected). Non-integer types, float immediates
// and narrow-type immediates outside +-2^32 are conservatively rejected.
func xaAirOptLicmNonzeroImmP(opnd any, dty any) any {
	mask := xaAirOptLicmWidthMask(dty)
	n := func() any { if (pairp(opnd) && alEq(alHead(opnd), alSym("imm-i")) && pairp(alTail(opnd))) { return nth(1, opnd) }; return nil }()
	if ((!numberp(n)) || f64p(n) || (mask == -1)) {
		return nil
	} else if (mask == 0) {
		return (!(n == 0))
	} else if ((n < -4294967296) || (n > 4294967296)) {
		return nil
	} else {
		return (!((n & mask) == 0))
	}
}

// True when an item list (attributes, facts) contains a bare or keyed entry named `key`.
func xaAirOptLicmTagP(items any, key any) any {
	if (!pairp(items)) {
		return nil
	} else if alEqual(alStr(func() any { if pairp(alHead(items)) { return alHead(alHead(items)) }; return alHead(items) }()), key) {
		return true
	} else {
		return xaAirOptLicmTagP(alTail(items), key)
	}
}

// Fact list of an SSA value from the value table, or nil.
func xaAirOptLicmFactsOf(vn any, valtbl any) any {
	e := func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, vn) }()
	if pairp(e) {
		return nth(2, e)
	} else {
		return nil
	}
}

// Type of an SSA value from the value table, or nil.
func xaAirOptLicmTypeOf(vn any, valtbl any) any {
	e := func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, vn) }()
	if pairp(e) {
		return nth(1, e)
	} else {
		return nil
	}
}

// True when every fact of `need` also appears in `have` (structural equality).
func xaAirOptLicmFactsSubP(need any, have any) any {
	if (need == nil) {
		return true
	} else if alTruthy(xaAirOptListHasEqP(have, alHead(need))) {
		return xaAirOptLicmFactsSubP(alTail(need), have)
	} else {
		return nil
	}
}

// True when a fact list proves its value a non-pointer word (fixnum, or tag 0 / tag 7 immediate).
func xaAirOptLicmNonptrFactsP(facts any) any {
	if (facts == nil) {
		return nil
	} else if alEqual(alHead(facts), "fix") {
		return true
	} else if alEqual(alHead(facts), []any{"tag", 0}) {
		return true
	} else if alEqual(alHead(facts), []any{"tag", 7}) {
		return true
	} else {
		return xaAirOptLicmNonptrFactsP(alTail(facts))
	}
}

// Fresh name `base` + `sfx` + n (n >= 0) not present in valtbl or the `taken` map.
func xaAirOptLicmFresh(base any, sfx any, n int64, valtbl any, taken any) any {
	cand := alCat(base, alCat(sfx, alStr(n)))
	if (alHas(valtbl, cand) || alHas(taken, cand)) {
		return xaAirOptLicmFresh(base, sfx, alWrap((n + 1)), valtbl, taken)
	} else {
		return cand
	}
}

// Fresh block name `pfx` + n not present in the block-name index.
func xaAirOptLicmFreshBlk(pfx any, n int64, blkidx any) any {
	cand := alCat(pfx, alStr(n))
	if alHas(blkidx, cand) {
		return xaAirOptLicmFreshBlk(pfx, alWrap((n + 1)), blkidx)
	} else {
		return cand
	}
}

// True when an instruction defines a word that is never a heap pointer: `l.fix.word`, or `h.const` of an integer
// or nil immediate.
func xaAirOptLicmNonptrDefP(op any, args any) any {
	if alEqual(op, "l.fix.word") {
		return true
	} else if alEqual(op, "h.const") {
		a := func() any { if pairp(args) { return alHead(args) }; return nil }()
		return (pairp(a) && (alEq(alHead(a), alSym("imm-i")) || alEq(alHead(a), alSym("imm-nil"))))
	} else {
		return nil
	}
}

// True when some id in a successor list is at or before block `b` (every CFG cycle has such an edge).
func xaAirOptLicmAnyLeP(ss any, b int64) any {
	if (ss == nil) {
		return nil
	} else if (alHead(ss) <= b) {
		return true
	} else {
		return xaAirOptLicmAnyLeP(alTail(ss), b)
	}
}

// Cheap necessary condition for a natural loop: some terminator edge retreats in block order.
func xaAirOptLicmHasRetreatP(blocks any, b int64, nb int64, blkidx any) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(xaAirOptLicmAnyLeP(xaAirOptBlkSuccsOpt(alVecRef(blocks, b), blkidx, nil), b)) {
		return true
	} else {
		return xaAirOptLicmHasRetreatP(blocks, alWrap((b + 1)), nb, blkidx)
	}
}

// Adds the backedges `b -> s` (s dominates b) of one block to the header -> latches map.
func xaAirOptLicmBeSuccs(ss any, b any, idom any, hm any) any {
	if (ss == nil) {
		return hm
	} else if alTruthy(xaAirVDomP(alHead(ss), b, idom)) {
		h := alHead(ss)
		return xaAirOptLicmBeSuccs(alTail(ss), b, idom, alPut(hm, h, alCons(b, alGet(hm, h))))
	} else {
		return xaAirOptLicmBeSuccs(alTail(ss), b, idom, hm)
	}
}

// Collects the header -> latches map over all reachable blocks in RPO.
func xaAirOptLicmBackedges(rpo any, blocks any, blkidx any, idom any, hm any) any {
	if (rpo == nil) {
		return hm
	} else {
		b := alHead(rpo)
		return xaAirOptLicmBackedges(
			alTail(rpo),
			blocks,
			blkidx,
			idom,
			xaAirOptLicmBeSuccs(xaAirOptBlkSuccsOpt(alVecRef(blocks, b), blkidx, nil), b, idom, hm),
		)
	}
}

// Loop headers in reverse RPO, so inner loops are processed before the loops that contain them.
func xaAirOptLicmHeaders(rpo any, hm any, acc any) any {
	if (rpo == nil) {
		return acc
	} else if alHas(hm, alHead(rpo)) {
		return xaAirOptLicmHeaders(alTail(rpo), hm, alCons(alHead(rpo), acc))
	} else {
		return xaAirOptLicmHeaders(alTail(rpo), hm, acc)
	}
}

// Pushes the reachable predecessors of a block onto a worklist.
func xaAirOptLicmPushPreds(ps any, rn any, wl any) any {
	if (ps == nil) {
		return wl
	} else if alHas(rn, alHead(ps)) {
		return xaAirOptLicmPushPreds(alTail(ps), rn, alCons(alHead(ps), wl))
	} else {
		return xaAirOptLicmPushPreds(alTail(ps), rn, wl)
	}
}

// Grows a loop body backwards from its latches, stopping at blocks already in the body (the header first).
func xaAirOptLicmBodyWl(wl any, body any, predsM any, rn any) any {
	if (wl == nil) {
		return body
	} else if alHas(body, alHead(wl)) {
		return xaAirOptLicmBodyWl(alTail(wl), body, predsM, rn)
	} else {
		b := alHead(wl)
		return xaAirOptLicmBodyWl(
			xaAirOptLicmPushPreds(alGet(predsM, b), rn, alTail(wl)),
			alPut(body, b, true),
			predsM,
			rn,
		)
	}
}

// Body blocks in RPO order.
func xaAirOptLicmBodyOrder(rpo any, body any, acc any) any {
	if (rpo == nil) {
		return reverse(acc)
	} else if alHas(body, alHead(rpo)) {
		return xaAirOptLicmBodyOrder(alTail(rpo), body, alCons(alHead(rpo), acc))
	} else {
		return xaAirOptLicmBodyOrder(alTail(rpo), body, acc)
	}
}

// Predecessors of the header that lie outside the loop body (reachable or not).
func xaAirOptLicmOutsidePreds(ps any, body any, acc any) any {
	if (ps == nil) {
		return acc
	} else if alHas(body, alHead(ps)) {
		return xaAirOptLicmOutsidePreds(alTail(ps), body, acc)
	} else {
		return xaAirOptLicmOutsidePreds(alTail(ps), body, alCons(alHead(ps), acc))
	}
}

// Folds one opcode into a loop summary `(sp mem bar)`: safepoint/alloc, memory write/call/volatile, region barrier.
func xaAirOptLicmSumOp(op any, sum any) any {
	info := xaAirOpInfo(op)
	if (info == nil) {
		return []any{nth(0, sum), nth(1, sum), true}
	} else {
		eff := nth(4, info)
		fl := nth(5, info)
		sp := ((!((fl & 1) == 0)) || (!((eff & 28) == 0)))
		mem := ((!((eff & 130) == 0)) || (!((fl & 514) == 0)))
		bar := (!((fl & 480) == 0))
		return []any{
			alOr(sp, func() any { return nth(0, sum) }),
			alOr(mem, func() any { return nth(1, sum) }),
			alOr(bar, func() any { return nth(2, sum) }),
		}
	}
}

// Folds every instruction of one block into a loop summary.
func xaAirOptLicmSumInsts(insts any, i int64, n int64, sum any) any {
	if (i >= n) {
		return sum
	} else {
		return xaAirOptLicmSumInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirOptLicmSumOp(xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i))), sum),
		)
	}
}

// Summary `(sp mem bar)` of all loop body blocks; a terminator with effects counts as a barrier.
func xaAirOptLicmSummary(bids any, bm any, blocks any, sum any) any {
	if (bids == nil) {
		return sum
	} else {
		b := alHead(bids)
		insts := alGet(bm, b)
		term := xaAirBlkTerm(alVecRef(blocks, b))
		tinfo := func() any { if (term == nil) { return nil }; return xaAirOpInfo(xaAirOptLicmOpstr(xaAirTermOp(term))) }()
		tbar := ((tinfo == nil) || (!(nth(4, tinfo) == 0)))
		s1 := xaAirOptLicmSumInsts(insts, 0, alLen(insts), sum)
		return xaAirOptLicmSummary(
			alTail(bids),
			bm,
			blocks,
			func() any { if alTruthy(tbar) { return []any{nth(0, s1), nth(1, s1), true} }; return s1 }(),
		)
	}
}

// Edge-argument lists of every `blk-ref` / `sw-arm` operand of a terminator that targets block `hname`.
func xaAirOptLicmRefsTo(args any, hname any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		a := alHead(args)
		r := func() any {
			if (pairp(a) && alEq(alHead(a), alSym("blk-ref"))) {
				return a
			} else if (pairp(a) && alEq(alHead(a), alSym("sw-arm"))) {
				return nth(2, a)
			} else {
				return nil
			}
		}()
		if (pairp(r) && alEq(alHead(r), alSym("blk-ref")) && alEqual(nth(1, r), hname)) {
			return xaAirOptLicmRefsTo(alTail(args), hname, alCons(nth(2, r), acc))
		} else {
			return xaAirOptLicmRefsTo(alTail(args), hname, acc)
		}
	}
}

// Edge-argument lists of every edge from the blocks `bids` into the header `hname`.
func xaAirOptLicmEdgeArgs(bids any, blocks any, hname any, acc any) any {
	if (bids == nil) {
		return acc
	} else {
		term := xaAirBlkTerm(alVecRef(blocks, alHead(bids)))
		return xaAirOptLicmEdgeArgs(
			alTail(bids),
			blocks,
			hname,
			func() any { if (term == nil) { return acc }; return xaAirOptLicmRefsTo(xaAirTermArgs(term), hname, acc) }(),
		)
	}
}

// True when argument `k` of every edge-argument list is exactly the variable `pname`.
func xaAirOptLicmAllPassP(argLists any, k int64, pname any) any {
	if (argLists == nil) {
		return true
	} else if alEqual(nth(k, alHead(argLists)), []any{alSym("var"), pname}) {
		return xaAirOptLicmAllPassP(alTail(argLists), k, pname)
	} else {
		return nil
	}
}

// True when argument `k` of every edge-argument list equals the operand `x`.
func xaAirOptLicmAllSameP(argLists any, k int64, x any) any {
	if (argLists == nil) {
		return true
	} else if alEqual(nth(k, alHead(argLists)), x) {
		return xaAirOptLicmAllSameP(alTail(argLists), k, x)
	} else {
		return nil
	}
}

// Maps each header parameter that every latch passes back unchanged to its preheader value: the variable on every
// preheader edge (same type, facts covering the parameter's facts), or the parameter itself for a new entry preheader.
func xaAirOptLicmInvParams(params any, k int64, latchArgs any, preArgs any, entryP any, valtbl any, ps any) any {
	if (params == nil) {
		return ps
	} else {
		p := alHead(params)
		pn := nth(0, p)
		pass := xaAirOptLicmAllPassP(latchArgs, k, pn)
		x := func() any {
			if (!alTruthy(pass)) {
				return nil
			} else if alTruthy(entryP) {
				return []any{alSym("var"), pn}
			} else if (preArgs == nil) {
				return nil
			} else {
				return nth(k, alHead(preArgs))
			}
		}()
		ok := alAnd(
			(!(x == nil)),
			func() any {
				return alOr(
					entryP,
					func() any {
						return alAnd(
							xaAirOptLicmVarP(x),
							func() any {
								return alAnd(
									xaAirOptLicmAllSameP(preArgs, k, x),
									func() any {
										return alAnd(
											alEqual(xaAirOptLicmTypeOf(nth(1, x), valtbl), nth(1, p)),
											func() any {
												return xaAirOptLicmFactsSubP(nth(2, p), xaAirOptLicmFactsOf(nth(1, x), valtbl))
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
		return xaAirOptLicmInvParams(
			alTail(params),
			alWrap((k + 1)),
			latchArgs,
			preArgs,
			entryP,
			valtbl,
			func() any { if alTruthy(ok) { return alPut(ps, pn, x) }; return ps }(),
		)
	}
}

// Loop context: (vec body hoist-overrides param-subst valtbl blocks sp mem jump-p).
func xaAirOptLicmMkCx(body any, ovr any, ps any, valtbl any, blocks any, sp any, mem any, jumpP any) any {
	return []any{body, ovr, ps, valtbl, blocks, sp, mem, jumpP}
}

// True when a block parameter list declares `vn`.
func xaAirOptLicmParamHasP(params any, vn any) any {
	if (params == nil) {
		return nil
	} else if alEqual(nth(0, alHead(params)), vn) {
		return true
	} else {
		return xaAirOptLicmParamHasP(alTail(params), vn)
	}
}

// Validated definition site `(blk inst-or-nil)` of `vn`: the value-table coordinates, accepted only when the
// parameter list or instruction found there in the original blocks really defines `vn`; nil otherwise.
func xaAirOptLicmSite(vn any, valtbl any, blocks any) any {
	e := func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, vn) }()
	if (!(pairp(e) &&
		numberp(nth(3, e)) &&
		numberp(nth(4, e)) &&
		(nth(3, e) >= 0) &&
		(nth(3, e) < alLen(blocks)))) {
		return nil
	} else {
		blk := alVecRef(blocks, nth(3, e))
		i := nth(4, e)
		if (i < 0) {
			if alTruthy(xaAirOptLicmParamHasP(xaAirBlkParams(blk), vn)) {
				return []any{nth(3, e), nil}
			} else {
				return nil
			}
		} else if (i >= alLen(xaAirBlkInsts(blk))) {
			return nil
		} else {
			ins := alVecRef(xaAirBlkInsts(blk), i)
			if alTruthy(xaAirOptLicmParamHasP(xaAirInstDsts(ins), vn)) {
				return []any{nth(3, e), ins}
			} else {
				return nil
			}
		}
	}
}

// Defining block of `vn`: the preheader it was hoisted into, else its validated site, else nil (loop variant).
func xaAirOptLicmDblk(vn any, cx any) any {
	if alHas(alVecRef(cx, 1), vn) {
		return alGet(alVecRef(cx, 1), vn)
	} else {
		site := xaAirOptLicmSite(vn, alVecRef(cx, 3), alVecRef(cx, 4))
		if (site == nil) {
			return nil
		} else {
			return nth(0, site)
		}
	}
}

// True when `vn` is defined outside the loop body.
func xaAirOptLicmOutsideP(vn any, cx any) any {
	db := xaAirOptLicmDblk(vn, cx)
	return (numberp(db) && (!(alHas(alVecRef(cx, 0), db))))
}

// True when the instruction defining `vn` yields a non-pointer word (see xa-air-opt-licm-nonptr-def-p).
func xaAirOptLicmNonptrVnP(vn any, cx any) any {
	site := xaAirOptLicmSite(vn, alVecRef(cx, 3), alVecRef(cx, 4))
	ins := func() any { if (site == nil) { return nil }; return nth(1, site) }()
	return alAnd(
		(!(ins == nil)),
		func() any {
			return xaAirOptLicmNonptrDefP(xaAirOptLicmOpstr(xaAirInstOp(ins)), xaAirInstArgs(ins))
		},
	)
}

// Rewrites one operand through the invariant-parameter map, or returns 'no when it is not loop invariant.
func xaAirOptLicmMapOpnd(a any, cx any, sel any) any {
	if (!alTruthy(xaAirOptLicmVarP(a))) {
		return a
	} else {
		vn := nth(1, a)
		ps := alVecRef(cx, 2)
		if alHas(ps, vn) {
			return alGet(ps, vn)
		} else if alHas(sel, vn) {
			return a
		} else if alTruthy(xaAirOptLicmOutsideP(vn, cx)) {
			return a
		} else {
			return alSym("no")
		}
	}
}

// Rewrites an operand list for the preheader, or returns 'no when any operand varies inside the loop.
func xaAirOptLicmMapArgs(args any, cx any, sel any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		m := xaAirOptLicmMapOpnd(alHead(args), cx, sel)
		if alEq(m, alSym("no")) {
			return alSym("no")
		} else {
			return xaAirOptLicmMapArgs(alTail(args), cx, sel, alCons(m, acc))
		}
	}
}

// True when every `len-of` fact names a value available in the preheader.
func xaAirOptLicmFactsOkP(facts any, cx any, sel any) any {
	if (facts == nil) {
		return true
	} else if (pairp(alHead(facts)) && alEqual(alHead(alHead(facts)), "len-of")) {
		vn := nth(1, alHead(facts))
		if (alHas(sel, vn) || (alTruthy(xaAirOptLicmOutsideP(vn, cx)) && (!(alHas(alVecRef(cx, 2), vn))))) {
			return xaAirOptLicmFactsOkP(alTail(facts), cx, sel)
		} else {
			return nil
		}
	} else {
		return xaAirOptLicmFactsOkP(alTail(facts), cx, sel)
	}
}

// True when an operand of type `val` is a proven non-pointer, so its raw bits survive a moving GC.
func xaAirOptLicmStableP(orig any, mapped any, cx any) any {
	valtbl := alVecRef(cx, 3)
	return alOr(
		(!alTruthy(xaAirOptLicmVarP(mapped))),
		func() any {
			return alOr(
				(!(alEqual(xaAirOptLicmTypeOf(nth(1, mapped), valtbl), "val"))),
				func() any {
					return alOr(
						xaAirOptLicmNonptrVnP(nth(1, mapped), cx),
						func() any {
							return alOr(
								xaAirOptLicmNonptrVnP(nth(1, orig), cx),
								func() any {
									return alOr(
										xaAirOptLicmNonptrFactsP(xaAirOptLicmFactsOf(nth(1, orig), valtbl)),
										func() any {
											return xaAirOptLicmNonptrFactsP(xaAirOptLicmFactsOf(nth(1, mapped), valtbl))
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

// True when every original/mapped operand pair is GC-stable (see xa-air-opt-licm-stable-p).
func xaAirOptLicmAllStableP(origs any, mapped any, cx any) any {
	if (origs == nil) {
		return true
	} else if alTruthy(xaAirOptLicmStableP(alHead(origs), alHead(mapped), cx)) {
		return xaAirOptLicmAllStableP(alTail(origs), alTail(mapped), cx)
	} else {
		return nil
	}
}

// True when the opcode class and loop summary allow executing the instruction once in the preheader.
func xaAirOptLicmClassOkP(cls any, args any, dty any, cx any, prefixOk any) any {
	if alEq(cls, alSym("pure")) {
		return true
	} else if alEq(cls, alSym("div")) {
		return alAnd(
			pairp(args),
			func() any {
				return alAnd(pairp(alTail(args)), func() any { return xaAirOptLicmNonzeroImmP(nth(1, args), dty) })
			},
		)
	} else if alEq(cls, alSym("load")) {
		return alAnd(
			prefixOk,
			func() any {
				return alAnd(
					alVecRef(cx, 7),
					func() any {
						return ((!(alTruthy(alVecRef(cx, 5)))) && (!(alTruthy(alVecRef(cx, 6)))))
					},
				)
			},
		)
	} else {
		return nil
	}
}

// The preheader copy of a loop-invariant instruction (operands rewritten through invariant parameters), or nil.
// The cheap destination test runs before the opcode classification.
func xaAirOptLicmCand(ins any, cx any, sel any, prefixOk any) any {
	dsts := xaAirInstDsts(ins)
	d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return alHead(dsts) }; return nil }()
	dty := func() any { if pairp(d0) { return nth(1, d0) }; return nil }()
	if ((!stringp(dty)) || alEqual(dty, "b1") || (alEqual(dty, "ptr") && alTruthy(alVecRef(cx, 5)))) {
		return nil
	} else {
		return xaAirOptLicmCandOp(ins, dsts, dty, xaAirOptLicmOpstr(xaAirInstOp(ins)), cx, sel, prefixOk)
	}
}

// Second half of xa-air-opt-licm-cand for a single-result, non-`b1` instruction with opcode string `op`.
// Also hoists `(l.tc.load i64 sandbox)` when the loop has no non-nogc calls (so sandbox mode cannot toggle),
// and immutable packed-vector lengths `(l.load i64 v 3)` when `prefix-ok` and `v` has a proven packed-vector kind.
func xaAirOptLicmCandOp(ins any, dsts any, dty any, op any, cx any, sel any, prefixOk any) any {
	cls := xaAirOptLicmOpClass(op)
	args := xaAirInstArgs(ins)
	sbP := alAnd(
		(!(alTruthy(alVecRef(cx, 5)))),
		func() any {
			return alAnd(alEq(cls, alSym("tc-load")), func() any { return xaAirOptLicmSandboxTcP(op, args) })
		},
	)
	vlP := alAnd(
		prefixOk,
		func() any {
			return alAnd(
				alEqual(op, "l.load"),
				func() any {
					return alAnd(alEqual(dty, "i64"), func() any { return xaAirOptLicmVecLenArgsP(args, alVecRef(cx, 3)) })
				},
			)
		},
	)
	if ((cls == nil) ||
		((!alTruthy(sbP)) &&
			(!alTruthy(vlP)) &&
			(!(alTruthy(xaAirOptLicmClassOkP(cls, args, dty, cx, prefixOk))))) ||
		(!(alTruthy(xaAirOptLicmFactsOkP(xaAirInstFacts(ins), cx, sel))))) {
		return nil
	} else {
		nargs := xaAirOptLicmMapArgs(args, cx, sel, nil)
		if alEq(nargs, alSym("no")) {
			return nil
		} else if (alTruthy(vlP) && (!(alTruthy(xaAirOptLicmVecLenArgsP(nargs, alVecRef(cx, 3)))))) {
			return nil
		} else if ((!alTruthy(sbP)) &&
			(!alTruthy(vlP)) &&
			alTruthy(alVecRef(cx, 5)) &&
			(!(alEqual(dty, "val"))) &&
			(!(alTruthy(xaAirOptLicmAllStableP(args, nargs, cx))))) {
			return nil
		} else {
			return xaAirMkInst(
				dsts,
				xaAirInstOp(ins),
				nargs,
				xaAirInstFacts(ins),
				xaAirInstSrc(ins),
				xaAirInstAttrs(ins),
			)
		}
	}
}

// True when an instruction cannot fault or have effects, so a later header load may still be hoisted past it.
func xaAirOptLicmPrefixSafeP(ins any) any {
	op := xaAirOptLicmOpstr(xaAirInstOp(ins))
	info := xaAirOpInfo(op)
	return ((!(info == nil)) && (nth(4, info) == 0) && (!(alEq(xaAirOptLicmOpClass(op), alSym("load")))))
}

// Walks one body block's instructions, collecting preheader copies of invariant instructions in order.
// State `st` is (list sel-rev sel-set); `skip-p` marks a cold block (only constant computations considered).
func xaAirOptLicmSelInsts(insts any, i int64, n int64, cx any, st any, prefixOk any, skipP any) any {
	if (i >= n) {
		return st
	} else {
		ins := alVecRef(insts, i)
		constP := xaAirOptLicmNoVarsP(xaAirInstArgs(ins))
		c := func() any { if (alTruthy(skipP) && (!alTruthy(constP))) { return nil }; return xaAirOptLicmCand(ins, cx, nth(1, st), prefixOk) }()
		st1 := func() any { if (c == nil) { return st }; return []any{alCons(c, nth(0, st)), alPut(nth(1, st), nth(0, alHead(xaAirInstDsts(ins))), true)} }()
		pok := alAnd(
			prefixOk,
			func() any {
				return alOr((!(c == nil)), func() any { return xaAirOptLicmPrefixSafeP(ins) })
			},
		)
		return xaAirOptLicmSelInsts(insts, alWrap((i + 1)), n, cx, st1, pok, skipP)
	}
}

// Walks the loop body in RPO; only the header starts with an open load prefix.
func xaAirOptLicmSelBlks(bids any, hdr any, bm any, blocks any, cx any, st any) any {
	if (bids == nil) {
		return st
	} else {
		b := alHead(bids)
		insts := alGet(bm, b)
		cold := xaAirOptLicmTagP(xaAirBlkAttrs(alVecRef(blocks, b)), "cold")
		return xaAirOptLicmSelBlks(
			alTail(bids),
			hdr,
			bm,
			blocks,
			cx,
			xaAirOptLicmSelInsts(insts, 0, alLen(insts), cx, st, (b == hdr), cold),
		)
	}
}

// Adds the variable operands of an instruction to a name set.
func xaAirOptLicmAddUses(args any, need any) any {
	if (args == nil) {
		return need
	} else if alTruthy(xaAirOptLicmVarP(alHead(args))) {
		return xaAirOptLicmAddUses(alTail(args), alPut(need, nth(1, alHead(args)), true))
	} else {
		return xaAirOptLicmAddUses(alTail(args), need)
	}
}

// Adds the variables named by `len-of` facts to a name set (a hoisted fact must keep its referent dominating it).
func xaAirOptLicmAddFactUses(facts any, need any) any {
	if (facts == nil) {
		return need
	} else if (pairp(alHead(facts)) &&
		alEqual(alHead(alHead(facts)), "len-of") &&
		pairp(alTail(alHead(facts)))) {
		return xaAirOptLicmAddFactUses(alTail(facts), alPut(need, nth(1, alHead(facts)), true))
	} else {
		return xaAirOptLicmAddFactUses(alTail(facts), need)
	}
}

// Cost filter over the selection in reverse order (users before defs): constants and free re-tags stay only when a
// kept instruction uses them as an operand or `len-of` fact. Loads are never free, since dropping one would let a
// later kept load move ahead of it. Returns the kept instructions in original order.
func xaAirOptLicmKeep(selRev any, need any, acc any) any {
	if (selRev == nil) {
		return acc
	} else {
		ins := alHead(selRev)
		args := xaAirInstArgs(ins)
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		dn := nth(0, alHead(xaAirInstDsts(ins)))
		free := alAnd(
			(!(alEq(xaAirOptLicmOpClass(op), alSym("load")))),
			func() any {
				return alAnd(
					(!(alEq(xaAirOptLicmOpClass(op), alSym("tc-load")))),
					func() any {
						return alOr(xaAirOptLicmNoVarsP(args), func() any { return xaAirOptLicmFreeOpP(op) })
					},
				)
			},
		)
		if (alTruthy(free) && (!(alHas(need, dn)))) {
			return xaAirOptLicmKeep(alTail(selRev), need, acc)
		} else {
			return xaAirOptLicmKeep(
				alTail(selRev),
				xaAirOptLicmAddFactUses(xaAirInstFacts(ins), xaAirOptLicmAddUses(args, need)),
				alCons(ins, acc),
			)
		}
	}
}

// Name set of the destinations of a list of instructions.
func xaAirOptLicmDstSet(insts any, m any) any {
	if (insts == nil) {
		return m
	} else {
		return xaAirOptLicmDstSet(alTail(insts), alPut(m, nth(0, alHead(xaAirInstDsts(alHead(insts)))), true))
	}
}

// Copies the instructions of a block whose single destination is not in the hoisted set.
func xaAirOptLicmDropInsts(insts any, i int64, n int64, hs any, acc any, changed any) any {
	if (i >= n) {
		if alTruthy(changed) {
			return xaAirListToVec(reverse(acc))
		} else {
			return insts
		}
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		hit := (pairp(dsts) && (alTail(dsts) == nil) && alHas(hs, nth(0, alHead(dsts))))
		return xaAirOptLicmDropInsts(
			insts,
			alWrap((i + 1)),
			n,
			hs,
			func() any { if alTruthy(hit) { return acc }; return alCons(ins, acc) }(),
			alOr(changed, func() any { return hit }),
		)
	}
}

// Removes hoisted instructions from every body block in the block -> instructions map.
func xaAirOptLicmDropBlks(bids any, bm any, hs any) any {
	if (bids == nil) {
		return bm
	} else {
		insts := alGet(bm, alHead(bids))
		return xaAirOptLicmDropBlks(
			alTail(bids),
			alPut(bm, alHead(bids), xaAirOptLicmDropInsts(insts, 0, alLen(insts), hs, nil, nil)),
			hs,
		)
	}
}

// Points the def-block entries of hoisted destinations at the preheader.
func xaAirOptLicmMoveDefs(kept any, pre any, dm any) any {
	if (kept == nil) {
		return dm
	} else {
		return xaAirOptLicmMoveDefs(
			alTail(kept),
			pre,
			alPut(dm, nth(0, alHead(xaAirInstDsts(alHead(kept)))), pre),
		)
	}
}

// Appends a list to the elements of a vector, returning a new vector.
func xaAirOptLicmVecAppend(v any, i int64, n int64, tail any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(xaRevPrepend(acc, tail))
	} else {
		return xaAirOptLicmVecAppend(v, alWrap((i + 1)), n, tail, alCons(alVecRef(v, i), acc))
	}
}

// Loop analysis for header `h`: `(bids pre ps sp mem bar)` with pre = preheader id, 'entry or nil (not transformable).
func xaAirOptLicmLoopInfo(h any, hm any, predsM any, rn any, rpo any, bm any, blocks any, blkidx any, valtbl any) any {
	body := xaAirOptLicmBodyWl(alGet(hm, h), alPut(map[any]any{}, h, true), predsM, rn)
	bids := xaAirOptLicmBodyOrder(rpo, body, nil)
	outs := xaAirOptLicmOutsidePreds(alGet(predsM, h), body, nil)
	entryP := (h == 0)
	pre := func() any {
		if alTruthy(entryP) {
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
	sum := xaAirOptLicmSummary(bids, bm, blocks, []any{nil, nil, nil})
	hblk := alVecRef(blocks, h)
	hname := xaAirBlkName(hblk)
	latchArgs := xaAirOptLicmEdgeArgs(alGet(hm, h), blocks, hname, nil)
	preArgs := func() any { if numberp(pre) { return xaAirOptLicmEdgeArgs([]any{pre}, blocks, hname, nil) }; return nil }()
	ps := func() any {
		if ((pre == nil) || alTruthy(nth(2, sum))) {
			return map[any]any{}
		} else {
			return xaAirOptLicmInvParams(
				xaAirBlkParams(hblk),
				0,
				latchArgs,
				preArgs,
				entryP,
				valtbl,
				map[any]any{},
			)
		}
	}()
	return []any{
		body,
		bids,
		func() any { if alTruthy(nth(2, sum)) { return nil }; return pre }(),
		ps,
		nth(0, sum),
		nth(1, sum),
	}
}

// True when the preheader's terminator is an unconditional `jump` (so its only successor is the header).
func xaAirOptLicmPreJumpP(pre any, blocks any) any {
	if alEq(pre, alSym("entry")) {
		return true
	} else {
		term := xaAirBlkTerm(alVecRef(blocks, pre))
		return ((!(term == nil)) && alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "jump"))
	}
}

// Processes one loop. State `gs` is (vec bm overrides entry-hoisted count); returns the updated state.
func xaAirOptLicmOne(h any, hm any, predsM any, rn any, rpo any, blocks any, blkidx any, valtbl any, gs any) any {
	bm := alVecRef(gs, 0)
	dm := alVecRef(gs, 1)
	li := xaAirOptLicmLoopInfo(h, hm, predsM, rn, rpo, bm, blocks, blkidx, valtbl)
	pre := nth(2, li)
	if (pre == nil) {
		return gs
	} else {
		cx := xaAirOptLicmMkCx(
			nth(0, li),
			dm,
			nth(3, li),
			valtbl,
			blocks,
			nth(4, li),
			nth(5, li),
			xaAirOptLicmPreJumpP(pre, blocks),
		)
		st := xaAirOptLicmSelBlks(nth(1, li), h, bm, blocks, cx, []any{nil, map[any]any{}})
		kept := xaAirOptLicmKeep(nth(0, st), map[any]any{}, nil)
		if (kept == nil) {
			return gs
		} else {
			hs := xaAirOptLicmDstSet(kept, map[any]any{})
			bm1 := xaAirOptLicmDropBlks(nth(1, li), bm, hs)
			cnt := alWrap((alVecRef(gs, 3) + xaListLen(kept)))
			if alEq(pre, alSym("entry")) {
				return []any{bm1, dm, kept, cnt}
			} else {
				pv := alGet(bm1, pre)
				return []any{
					alPut(bm1, pre, xaAirOptLicmVecAppend(pv, 0, alLen(pv), kept, nil)),
					xaAirOptLicmMoveDefs(kept, pre, dm),
					alVecRef(gs, 2),
					cnt,
				}
			}
		}
	}
}

// Runs xa-air-opt-licm-one over the headers (inner loops first, the entry loop last).
func xaAirOptLicmLoops(hdrs any, hm any, predsM any, rn any, rpo any, blocks any, blkidx any, valtbl any, gs any) any {
	if (hdrs == nil) {
		return gs
	} else {
		return xaAirOptLicmLoops(
			alTail(hdrs),
			hm,
			predsM,
			rn,
			rpo,
			blocks,
			blkidx,
			valtbl,
			xaAirOptLicmOne(alHead(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, gs),
		)
	}
}

// Initial block -> instructions map.
func xaAirOptLicmBmInit(blocks any, b int64, nb int64, bm any) any {
	if (b >= nb) {
		return bm
	} else {
		return xaAirOptLicmBmInit(
			blocks,
			alWrap((b + 1)),
			nb,
			alPut(bm, b, xaAirBlkInsts(alVecRef(blocks, b))),
		)
	}
}

// Rebuilds the block vector from the instruction map (blocks whose instructions did not change are reused).
func xaAirOptLicmBlksFromBm(blocks any, b int64, nb int64, bm any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(blocks, b)
		insts := alGet(bm, b)
		nblk := func() any {
			if alEq(insts, xaAirBlkInsts(blk)) {
				return blk
			} else {
				return xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					insts,
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
				)
			}
		}()
		return xaAirOptLicmBlksFromBm(blocks, alWrap((b + 1)), nb, bm, alCons(nblk, acc))
	}
}

// Renames the old entry parameters to fresh names: returns `(new-params subst taken)`.
func xaAirOptLicmRenameParams(params any, valtbl any, taken any, subst any, acc any) any {
	if (params == nil) {
		return []any{reverse(acc), subst, taken}
	} else {
		p := alHead(params)
		pn := nth(0, p)
		nn := xaAirOptLicmFresh(pn, "_lh", 0, valtbl, taken)
		return xaAirOptLicmRenameParams(
			alTail(params),
			valtbl,
			alPut(taken, nn, true),
			alPut(subst, pn, []any{alSym("var"), nn}),
			alCons(alCons(nn, alTail(p)), acc),
		)
	}
}

// Variable operands passing each entry parameter unchanged (the new preheader's jump arguments).
func xaAirOptLicmParamVars(params any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLicmParamVars(alTail(params), alCons([]any{alSym("var"), nth(0, alHead(params))}, acc))
	}
}

// Creates the entry preheader holding `kept`: the new block 0 takes the function parameters and jumps to the old
// entry, whose parameters (and every use of them) are renamed. Returns the new block list.
func xaAirOptLicmEntryPre(blks any, kept any, blkidx any, valtbl any) any {
	old := alHead(blks)
	params := xaAirBlkParams(old)
	rn := xaAirOptLicmRenameParams(params, valtbl, map[any]any{}, map[any]any{}, nil)
	renamed := xaAirMkBlk(
		xaAirBlkId(old),
		xaAirBlkName(old),
		nth(0, rn),
		xaAirBlkInsts(old),
		xaAirBlkTerm(old),
		xaAirBlkAttrs(old),
	)
	bv := xaAirListToVec(alCons(renamed, alTail(blks)))
	sv := xaAirOptApplySubstBlks(bv, 0, alLen(bv), nth(1, rn), nil)
	pname := xaAirOptLicmFreshBlk("licm_pre", 0, blkidx)
	pterm := xaAirMkTerm(
		"jump",
		[]any{[]any{alSym("blk-ref"), xaAirBlkName(old), xaAirOptLicmParamVars(params, nil)}},
		nil,
		nil,
	)
	pblk := xaAirMkBlk(-1, pname, params, xaAirListToVec(kept), pterm, nil)
	return alCons(pblk, xaAirOptLicmVecToList(sv, alWrap((alLen(sv) - 1)), nil))
}

// Converts a vector to a list.
func xaAirOptLicmVecToList(v any, i int64, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaAirOptLicmVecToList(v, alWrap((i - 1)), alCons(alVecRef(v, i), acc))
	}
}

// Full analysis and rewrite of a multi-block function known to contain a retreating edge.
func xaAirOptLicmRun(fn any, blocks any, blkidx any, valtbl any) any {
	nb := alLen(blocks)
	pri := xaAirOptBlksPri(blocks, blkidx)
	predsM := nth(0, pri)
	rpo := nth(1, pri)
	idom := nth(2, pri)
	hm := xaAirOptLicmBackedges(rpo, blocks, blkidx, idom, map[any]any{})
	if (alLen(hm) == 0) {
		return fn
	} else {
		rn := xaAirOptBuildRpoNum(rpo, 0, map[any]any{})
		gs := xaAirOptLicmLoops(
			xaAirOptLicmHeaders(rpo, hm, nil),
			hm,
			predsM,
			rn,
			rpo,
			blocks,
			blkidx,
			valtbl,
			[]any{xaAirOptLicmBmInit(blocks, 0, nb, map[any]any{}), map[any]any{}, nil, 0},
		)
		if (alVecRef(gs, 3) == 0) {
			return fn
		} else {
			blks := xaAirOptLicmBlksFromBm(blocks, 0, nb, alVecRef(gs, 0), nil)
			blks2 := func() any { if (alVecRef(gs, 2) == nil) { return blks }; return xaAirOptLicmEntryPre(blks, alVecRef(gs, 2), blkidx, valtbl) }()
			return xaAirOptRebuildFn(fn, xaAirListToVec(blks2))
		}
	}
}

// Public AIR-L LICM entry point: hoists loop-invariant, speculation-safe instructions into loop preheaders.
// Returns the input function unchanged when nothing moves; skips handler and `h.case` functions entirely.
func xaAirOptLicmFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	blkidx := xaAirFnBlkidx(fn)
	if (nb <= 1) {
		return fn
	} else if (blkidx == nil) {
		return fn
	} else if (!(alTruthy(xaAirOptLicmHasRetreatP(blocks, 0, nb, blkidx)))) {
		return fn
	} else if alTruthy(xaAirOptHasHandlerP(blocks, 0, nb)) {
		return fn
	} else if alTruthy(xaAirOptRpoHasHcaseP(xaAirOptLicmIota(0, nb, nil), blocks)) {
		return fn
	} else {
		return xaAirOptLicmRun(fn, blocks, blkidx, xaAirFnValtbl(fn))
	}
}

// Block id list `[i, n)` in descending construction order (reversed back to ascending).
func xaAirOptLicmIota(i int64, n int64, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirOptLicmIota(alWrap((i + 1)), n, alCons(i, acc))
	}
}

// Applies xa-air-opt-licm-fn to every function of an AIR-L module record (verification is the caller's job).
func xaAirOptLicmMod(lmod any) any {
	return xaAirMkMod(
		xaAirModName(lmod),
		xaAirModData(lmod),
		xaAirOptLicmFns(xaAirModFuncs(lmod), nil),
		xaAirModAttrs(lmod),
	)
}

// Tail-recursive function-list loop backing xa-air-opt-licm-mod.
func xaAirOptLicmFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLicmFns(alTail(fns), alCons(xaAirOptLicmFn(alHead(fns)), acc))
	}
}

// Self-test assertion: nil on pass, the check name on failure.
func xaAirOptLicmStCheck(ok any, name any) any {
	if alTruthy(ok) {
		return nil
	} else {
		return name
	}
}

// Failing check names of a self-test result list, in order.
func xaAirOptLicmStFails(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alHead(xs) == nil) {
		return xaAirOptLicmStFails(alTail(xs), acc)
	} else {
		return xaAirOptLicmStFails(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Function record named `fname` in a module's function list, or nil.
func xaAirOptLicmStFindFnLoop(fns any, fname any) any {
	if (fns == nil) {
		return nil
	} else if alEqual(xaAirFnName(alHead(fns)), fname) {
		return alHead(fns)
	} else {
		return xaAirOptLicmStFindFnLoop(alTail(fns), fname)
	}
}

// Function record named `fname` in an AIR module, or nil.
func xaAirOptLicmStFindFn(mod any, fname any) any {
	return xaAirOptLicmStFindFnLoop(xaAirModFuncs(mod), fname)
}

// True when an instruction vector defines `dn`.
func xaAirOptLicmStInstsDefP(insts any, i int64, n int64, dn any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirOptLicmParamHasP(xaAirInstDsts(alVecRef(insts, i)), dn)) {
		return true
	} else {
		return xaAirOptLicmStInstsDefP(insts, alWrap((i + 1)), n, dn)
	}
}

// Name of the block defining SSA value `dn` (parameter or instruction) among blocks `b..nb-1`, or nil.
func xaAirOptLicmStDefLoop(blocks any, b int64, nb int64, dn any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		if (alTruthy(xaAirOptLicmParamHasP(xaAirBlkParams(blk), dn)) ||
			alTruthy(xaAirOptLicmStInstsDefP(insts, 0, alLen(insts), dn))) {
			return xaAirBlkName(blk)
		} else {
			return xaAirOptLicmStDefLoop(blocks, alWrap((b + 1)), nb, dn)
		}
	}
}

// Name of the block defining SSA value `dn` in a function, or nil.
func xaAirOptLicmStDefBlk(fn any, dn any) any {
	blocks := xaAirFnBlocks(fn)
	return xaAirOptLicmStDefLoop(blocks, 0, alLen(blocks), dn)
}

// Positive fixtures: simple, entry-header, nested, constant-divisor, header-load and fixnum-bits hoisting.
func xaAirOptLicmStPosSrc() any {
	return alCat("  (func licm_simple ((n i64) (k i64)) -> (i64)\n", "    (attrs (effects trap div))\n", "    (block entry ((n i64) (k i64))\n", "      (= (k3 i64) (l.mul k (i 3)))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (kk i64) (l.mul k (i 7)))\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (t1 i64) (l.add kk k3))\n", "      (= (q5 i64) (l.sdiv t1 (i 5)))\n", "      (= (t2 i64) (l.add acc q5))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 t2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_entry ((i i64) (n i64) (a i64) (acc i64)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((i i64) (n i64) (a i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (a2 i64) (l.mul a a))\n", "      (= (a3 i64) (l.add a2 (i 5)))\n", "      (= (s i64) (l.add acc a3))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (entry i2 n a s)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_nested ((n i64) (m i64) (k i64)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((n i64) (m i64) (k i64))\n", "      (jump (oh (i 0) (i 0))))\n", "    (block oh ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c opre done))\n", "    (block opre ()\n", "      (jump (ih (i 0) acc)))\n", "    (block ih ((j i64) (acc2 i64)) (attrs loop-header)\n", "      (= (c2 b1) (l.lt j m))\n", "      (br c2 ibody olatch))\n", "    (block ibody ()\n", "      (= (kk i64) (l.mul k (i 9)))\n", "      (= (ik i64) (l.mul i kk))\n", "      (= (s i64) (l.add acc2 ik))\n", "      (= (j2 i64) (l.add j (i 1)))\n", "      (jump (ih j2 s)))\n", "    (block olatch ()\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (oh i2 acc2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_load ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read div))\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (ln i64) (l.load (type i64) p (i 8)))\n", "      (= (q ptr) (l.ptr.add p (i 16)))\n", "      (= (c b1) (l.lt i ln))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (w i64) (l.load (type i64) q (i 0)))\n", "      (= (s i64) (l.add acc w))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 s)))\n", "    (block done ()\n", "      (ret acc)))\n")
}

// Negative fixtures: guarded/zero division, loads across a store or call, missing preheader, GC-moved pointer bits.
func xaAirOptLicmStNegSrc() any {
	return alCat("  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps))\n", "    (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n", "  (func licm_div ((n i64) (d i64)) -> (i64)\n", "    (attrs (effects trap div))\n", "    (block entry ((n i64) (d i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c chk done))\n", "    (block chk ()\n", "      (= (nz b1) (l.ne d (i 0)))\n", "      (br nz dv skip))\n", "    (block dv ()\n", "      (= (qd i64) (l.sdiv n d))\n", "      (= (q0 i64) (l.sdiv n (i 0)))\n", "      (= (s i64) (l.add qd q0))\n", "      (jump (lt s)))\n", "    (block skip ()\n", "      (jump (lt acc)))\n", "    (block lt ((a2 i64))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_store ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read write div))\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (ln i64) (l.load (type i64) p (i 8)))\n", "      (= (c b1) (l.lt i ln))\n", "      (br c body done))\n", "    (block body ()\n", "      (l.store (type i64) p (i 8) i)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n", "  (func licm_call ((x val) (fx val (fix)) (n i64)) -> (i64)\n", "    (attrs (effects read alloc move hp trap div))\n", "    (block entry ((x val) (fx val (fix)) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (ln i64) (l.load (type i64) x (i 7)))\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (xb i64) (l.val.bits x))\n", "      (= (xm i64) (l.and xb (i 4095)))\n", "      (= (fb i64) (l.val.bits fx))\n", "      (= (fm i64) (l.sar fb (i 3)))\n", "      (= (r val) (call helper x))\n", "      (= (s1 i64) (l.add acc xm))\n", "      (= (s2 i64) (l.add s1 fm))\n", "      (= (s i64) (l.add s2 ln))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 s)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_nopre ((n i64) (k i64) (f b1)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((n i64) (k i64) (f b1))\n", "      (br f a b))\n", "    (block a ()\n", "      (jump (hdr (i 0))))\n", "    (block b ()\n", "      (jump (hdr (i 1))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (kk i64) (l.mul k (i 7)))\n", "      (= (i2 i64) (l.add i kk))\n", "      (= (c b1) (l.lt i2 n))\n", "      (br c (hdr i2) done))\n", "    (block done ()\n", "      (ret i)))\n")
}

// Round-2 regression fixtures: narrow divisors that truncate to zero, a hoisted `len-of` fact whose referent is a
// free re-tag, and an all-immediate header load ahead of a variable header load.
func xaAirOptLicmStR2Src() any {
	return alCat("  (func licm_divw ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64)) -> (i64)\n", "    (attrs (effects trap div))\n", "    (block entry ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (q8 i8) (l.sdiv x8 (i 256)))\n", "      (= (q16 i16) (l.udiv x16 (i 65536)))\n", "      (= (q32 i32) (l.srem x32 (i 4294967296)))\n", "      (= (q8n i8) (l.urem x8 (i -256)))\n", "      (= (q8ok i8) (l.sdiv x8 (i 3)))\n", "      (= (q64ok i64) (l.sdiv x64 (i 4294967296)))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n", "  (func licm_lenof ((x val) (k i64) (n i64)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((x val) (k i64) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (xb i64) (l.val.bits x))\n", "      (= (y i64) (l.and k (i 7)) (facts (len-of xb)))\n", "      (= (i2 i64) (l.add i y))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n", "  (func licm_ldimm ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read div))\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (g i64) (l.load (type i64) (data licm_d) (i 0)))\n", "      (= (ln i64) (l.load (type i64) p (i 8)))\n", "      (= (c b1) (l.lt i ln))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n")
}

// Parses, hoists and verifies the privileged fixture module, returning `(fn-or-nil verify-ok)` lookups by name.
func xaAirOptLicmStMod() any {
	src := alCat("(air-module licm_st (attrs privileged) (data licm_d string \"abcdefgh\")\n", alCat(xaAirOptLicmStPosSrc(), alCat(xaAirOptLicmStNegSrc(), alCat(xaAirOptLicmStR2Src(), ")\n"))))
	pr := xaAirParseStr(src)
	if alTruthy(xaAirErrP(pr)) {
		return nil
	} else {
		m := xaAirOptLicmMod(alTail(pr))
		v0 := xaAirVerifyModOpts(alTail(pr), true)
		v1 := xaAirVerifyModOpts(m, true)
		return []any{m, (!(alHead(v0) == nil)), (!(alHead(v1) == nil))}
	}
}

// True when SSA value `dn` of function `fname` is defined in a block named `bname` (nil `bname`: any block 0).
func xaAirOptLicmStAtP(m any, fname any, dn any, bname any) any {
	fn := xaAirOptLicmStFindFn(m, fname)
	return ((!(fn == nil)) &&
		alEqual(xaAirOptLicmStDefBlk(fn, dn), func() any { if (bname == nil) { return xaAirBlkName(alVecRef(xaAirFnBlocks(fn), 0)) }; return bname }()))
}

// Round-2 checks over the transformed module `m`: truncated-zero divisors stay, non-zero ones move, a `len-of`
// referent moves with its user, and an immediate header load stays ordered before the variable load it precedes.
func xaAirOptLicmStR2Checks(m any) any {
	return []any{
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q8", "body"), "licm-div-i8-256"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q16", "body"), "licm-div-i16-65536"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q32", "body"), "licm-div-i32-2^32"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q8n", "body"), "licm-div-i8-neg256"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q8ok", "entry"), "licm-div-i8-3"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q64ok", "entry"), "licm-div-i64-2^32"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_lenof", "y", "entry"), "licm-lenof-user"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_lenof", "xb", "entry"), "licm-lenof-referent"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_ldimm", "g", "entry"), "licm-ldimm-kept"),
		xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_ldimm", "ln", "entry"), "licm-ldimm-next"),
	}
}

// Runs the LICM self-test: positive hoists land in the expected preheaders, every negative stays put, and the
// transformed module passes the privileged AIR verifier. Returns nil on success or a list of failing check names.
func xaAirOptLicmSelftest() any {
	r := xaAirOptLicmStMod()
	if (r == nil) {
		return []any{"licm-parse"}
	} else {
		m := nth(0, r)
		entryFn := xaAirOptLicmStFindFn(m, "licm_entry")
		checks := []any{
			xaAirOptLicmStCheck(nth(1, r), "licm-fixture-verify"),
			xaAirOptLicmStCheck(nth(2, r), "licm-out-verify"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "kk", "entry"), "licm-simple-kk"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "t1", "entry"), "licm-simple-t1"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "q5", "entry"), "licm-simple-div5"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "c", "hdr"), "licm-simple-b1-stays"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "i2", "body"), "licm-simple-iv-stays"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_entry", "a3", nil), "licm-entry-a3"),
			xaAirOptLicmStCheck(
				((!(entryFn == nil)) &&
					(!(alEqual(xaAirBlkName(alVecRef(xaAirFnBlocks(entryFn), 0)), "entry")))),
				"licm-entry-preheader",
			),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_nested", "kk", "entry"), "licm-nested-outer"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_nested", "ik", "opre"), "licm-nested-inner"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_load", "ln", "entry"), "licm-load-hdr"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_load", "q", "entry"), "licm-ptr-add"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_load", "w", "body"), "licm-load-body-stays"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_div", "qd", "dv"), "licm-div-guarded"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_div", "q0", "dv"), "licm-div-zero"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_store", "ln", "hdr"), "licm-load-store"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_call", "ln", "hdr"), "licm-load-call"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_call", "xm", "body"), "licm-gc-ptr-bits"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_call", "fm", "entry"), "licm-gc-fix-bits"),
			xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_nopre", "kk", "hdr"), "licm-no-preheader"),
		}
		return xaAirOptLicmStFails(append(checks, xaAirOptLicmStR2Checks(m)), nil)
	}
}

