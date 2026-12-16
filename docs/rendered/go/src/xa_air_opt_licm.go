// [Alien pure view (go) | 250 fns, 0 structs | 0 effectful]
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

// Normalizes an AIR opcode (string or symbol) to its string spelling.
func xaAirOptLicmOpstr(op any) any {
	if stringp(op) {
		return op
	} else {
		return alStr(op)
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
		"l.ffloor",
		"l.fceil",
		"l.ftrunc",
		"l.fma",
		"l.fmsub",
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
		"l.ptr.from.i64",
		"l.i64.to.ptr",
		"l.ptr.to.i64",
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

// True when `l.load` reads an immutable length word: offset 3 (+8 untagged) of a `val` with proven packed-vector
// kind, or offset 6 (+8 under the string tag) of a `val` with proven string kind.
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
																numberp(nth(1, nth(2, args))),
																func() any {
																	return func() any {
																		off := nth(1, nth(2, args))
																		facts := xaAirOptLicmFactsOf(nth(1, nth(1, args)), valtbl)
																		if alEqual(off, 3) {
																			return xaAirOptLicmPvecKindP(facts)
																		} else if alEqual(off, 6) {
																			return xaAirOptLicmStrKindP(facts)
																		} else {
																			return nil
																		}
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
		},
	)
}

// True when an AIR fact list proves a string (whose +8 length word never changes once the object is a string).
func xaAirOptLicmStrKindP(facts any) any {
	if (facts == nil) {
		return nil
	} else if (pairp(alHead(facts)) &&
		alEqual(alHead(alHead(facts)), "kind") &&
		pairp(alTail(alHead(facts))) &&
		alEqual(nth(1, alHead(facts)), "string")) {
		return true
	} else {
		return xaAirOptLicmStrKindP(alTail(facts))
	}
}

// Classifies an opcode as 'pure, 'div (traps only on a zero divisor), 'load (may fault), 'tc-load or nil.
func xaAirOptLicmOpClass(op any) any {
	if alTruthy(xaAirDualStrMemP(op, xaAirOptLicmPureOps())) {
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

// Zero-alloc terminator scan: true when any `blk-ref`/`sw-arm` target in `ops` has block id `<= b`.
// local
func xaAirOptLicmOpsRetreatP(ops any, b int64, blkidx any) any {
	if (ops == nil) {
		return nil
	} else {
		o := alHead(ops)
		tg := xaAirVOpTag(o)
		if alEq(tg, alSym("blk-ref")) {
			tid := alGet(blkidx, xaAirVOpArg1(o))
			if (numberp(tid) && (tid <= b)) {
				return true
			} else {
				return xaAirOptLicmOpsRetreatP(alTail(ops), b, blkidx)
			}
		} else if alEq(tg, alSym("sw-arm")) {
			return xaAirOptLicmOpsRetreatP(alCons(nth(2, o), alTail(ops)), b, blkidx)
		} else {
			return xaAirOptLicmOpsRetreatP(alTail(ops), b, blkidx)
		}
	}
}

// Cheap necessary condition for a natural loop: some terminator edge retreats in block order (zero allocations).
func xaAirOptLicmHasRetreatP(blocks any, b int64, nb int64, blkidx any) any {
	if ((b >= nb) || (blkidx == nil)) {
		return nil
	} else {
		tm := xaAirBlkTerm(alVecRef(blocks, b))
		if ((!(tm == nil)) && alTruthy(xaAirOptLicmOpsRetreatP(xaAirTermArgs(tm), b, blkidx))) {
			return true
		} else {
			return xaAirOptLicmHasRetreatP(blocks, alWrap((b + 1)), nb, blkidx)
		}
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

// Collects the header -> latches map over all reachable blocks in RPO (precomputing O(1) Euler dominance once when `nb > 4`).
func xaAirOptLicmBackedges(rpo any, blocks any, blkidx any, idom any, hm any) any {
	if (rpo == nil) {
		return hm
	} else {
		dom := func() any { if (mapp(idom) && vecp(blocks) && (alLen(blocks) > 4)) { return xaAirVDomEuler(idom, alLen(blocks)) }; return idom }()
		b := alHead(rpo)
		return xaAirOptLicmBackedges(
			alTail(rpo),
			blocks,
			blkidx,
			dom,
			xaAirOptLicmBeSuccs(xaAirOptBlkSuccsOpt(alVecRef(blocks, b), blkidx, nil), b, dom, hm),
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

// Grows a loop body backwards from its latches, stopping at blocks already in the body (the header first).
func xaAirOptLicmBodyWl(wl any, body any, predsM any, rn any) any {
	if (wl == nil) {
		return body
	} else if alHas(body, alHead(wl)) {
		return xaAirOptLicmBodyWl(alTail(wl), body, predsM, rn)
	} else {
		b := alHead(wl)
		return xaAirOptLicmBodyWl(
			xaAirSroaBxSeeds(alGet(predsM, b), rn, alTail(wl)),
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

// Folds one opcode into a loop summary `(sp mem bar call)`: safepoint/alloc, memory write/call/volatile, region
// barrier, and any call (including the safepoint-free raw C calls, which still clobber every caller-saved register).
// A three-element summary (the counted-loop pass's) reads its missing `call` slot as nil.
func xaAirOptLicmSumOp(op any, sum any) any {
	info := xaAirOpInfo(op)
	call := alOr(
		nth(3, sum),
		func() any {
			return ((alLen(op) >= 4) &&
				(alAt(op, 0) == 99) &&
				(alAt(op, 1) == 97) &&
				(alAt(op, 2) == 108) &&
				(alAt(op, 3) == 108))
		},
	)
	if (info == nil) {
		return []any{nth(0, sum), nth(1, sum), true, call}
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
			call,
		}
	}
}

// Folds every instruction of one block into a loop summary (`rt_w1d_hash_seed` is an inline pure read).
func xaAirOptLicmSumInsts(insts any, i int64, n int64, sum any) any {
	if (i >= n) {
		return sum
	} else {
		ins := alVecRef(insts, i)
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		return xaAirOptLicmSumInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (alEqual(op, "call.rt") && alEqual(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_w1d_hash_seed")) { return sum }; return xaAirOptLicmSumOp(op, sum) }(),
		)
	}
}

// Summary `(sp mem bar call hot-call)` of all loop body blocks; a terminator with effects counts as a barrier, and
// `hot-call` marks a call outside the `cold` blocks (whose calls save the caller-saved registers around themselves).
func xaAirOptLicmSummary(bids any, bm any, blocks any, sum any) any {
	if (bids == nil) {
		return sum
	} else {
		b := alHead(bids)
		insts := alGet(bm, b)
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		tinfo := func() any { if (term == nil) { return nil }; return xaAirOpInfo(xaAirOptLicmOpstr(xaAirTermOp(term))) }()
		tbar := ((tinfo == nil) || (!(nth(4, tinfo) == 0)))
		s1 := xaAirOptLicmSumInsts(insts, 0, alLen(insts), []any{nth(0, sum), nth(1, sum), nth(2, sum), nil})
		hot := alOr(
			nth(4, sum),
			func() any {
				return alAnd(
					nth(3, s1),
					func() any {
						return (!(alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold"))))
					},
				)
			},
		)
		return xaAirOptLicmSummary(
			alTail(bids),
			bm,
			blocks,
			[]any{
				nth(0, s1),
				nth(1, s1),
				alOr(tbar, func() any { return nth(2, s1) }),
				alOr(nth(3, sum), func() any { return nth(3, s1) }),
				hot,
			},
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
// preheader edge (same type, facts holding at `pre`), or the parameter itself for a new entry preheader.
func xaAirOptLicmInvParams(params any, k int64, latchArgs any, preArgs any, entryP any, pre any, blocks any, blkidx any, predsM any, idom any, valtbl any, ps any) any {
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
												return xaAirOptLicmFactsAtPreP(nth(2, p), nth(1, x), pre, blocks, blkidx, predsM, idom, valtbl)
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
			pre,
			blocks,
			blkidx,
			predsM,
			idom,
			valtbl,
			func() any { if alTruthy(ok) { return alPut(ps, pn, x) }; return ps }(),
		)
	}
}

// Loop context: (vec body hoist-overrides param-subst valtbl blocks sp mem jump-p merged blkidx call hot-call), where
// `merged` maps every hoisted duplicate merged so far (section 6b) to the operand of the copy that replaced it, `call`
// marks a loop with any call and `hot-call` one with a call outside its `cold` blocks.
// Loop context with optional immutable-string in-bounds context `cstr-cx` (`(cons ib-m slen-m)`).
func xaAirOptLicmMkCxEx(body any, ovr any, ps any, valtbl any, blocks any, sp any, mem any, jumpP any, merged any, blkidx any, call any, hotCall any, cstrCx any) any {
	return []any{body, ovr, ps, valtbl, blocks, sp, mem, jumpP, merged, blkidx, call, hotCall, cstrCx}
}

// Name `vn` resolved through the merged-duplicate map (at most 64 hops, as xa-air-opt-subst-resolve).
func xaAirOptLicmResolve(vn any, merged any, k int64) any {
	if ((k >= 64) || (!(alHas(merged, vn)))) {
		return vn
	} else {
		return xaAirOptLicmResolve(nth(1, alGet(merged, vn)), merged, alWrap((k + 1)))
	}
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

// Rewrites one operand through the merged-duplicate and invariant-parameter maps, or returns 'no when it is not
// loop invariant.
func xaAirOptLicmMapOpnd(a any, cx any, sel any) any {
	if (!alTruthy(xaAirOptLicmVarP(a))) {
		return a
	} else {
		vn0 := nth(1, a)
		merged := alVecRef(cx, 8)
		vn := func() any { if (alLen(merged) == 0) { return vn0 }; return xaAirOptLicmResolve(vn0, merged, 0) }()
		a1 := func() any { if alEq(vn, vn0) { return a }; return []any{alSym("var"), vn} }()
		ps := alVecRef(cx, 2)
		if alHas(ps, vn) {
			return alGet(ps, vn)
		} else if alHas(sel, vn) {
			return a1
		} else if alTruthy(xaAirOptLicmOutsideP(vn, cx)) {
			return a1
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
// and immutable length words (xa-air-opt-licm-vec-len-args-p) of invariant packed vectors and strings: from the
// header's load prefix, or from any block of a loop without calls outside its cold blocks (across a hot call the
// moved length would only trade the load from the object for a reload of its spill slot).
func xaAirOptLicmCandOp(ins any, dsts any, dty any, op any, cx any, sel any, prefixOk any) any {
	cls := xaAirOptLicmOpClass(op)
	args := xaAirInstArgs(ins)
	hsP := (alEqual(op, "call.rt") &&
		alEqual(dty, "i64") &&
		(xaListLen(args) == 1) &&
		alEqual(xaAirVCalleeName(args), "rt_w1d_hash_seed"))
	sbP := alAnd(
		(!(alTruthy(alVecRef(cx, 5)))),
		func() any {
			return alAnd(alEq(cls, alSym("tc-load")), func() any { return xaAirOptLicmSandboxTcP(op, args) })
		},
	)
	vlP := alAnd(
		alEqual(op, "l.load"),
		func() any {
			return alAnd(
				alEqual(dty, "i64"),
				func() any {
					return alAnd(
						xaAirOptLicmVecLenArgsP(args, alVecRef(cx, 3)),
						func() any {
							return ((!(alTruthy(alVecRef(cx, 11)))) ||
								((xaListLen(args) == 3) &&
									alEq(xaAirVOpTag(nth(2, args)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(2, args)), 6)))
						},
					)
				},
			)
		},
	)
	clxP := alAnd(
		alEqual(op, "l.loadx"),
		func() any {
			return alAnd(
				alEqual(dty, "i8"),
				func() any {
					return alAnd(
						(!(alTruthy(xaAirOptLicmTagP(xaAirInstAttrs(ins), "volatile")))),
						func() any {
							return xaAirOptLicmCstrLoadxOkP(args, cx)
						},
					)
				},
			)
		},
	)
	if (((cls == nil) && (!alTruthy(hsP)) && (!alTruthy(clxP))) ||
		((!alTruthy(hsP)) &&
			(!alTruthy(sbP)) &&
			(!alTruthy(vlP)) &&
			(!alTruthy(clxP)) &&
			(!(alTruthy(xaAirOptLicmClassOkP(cls, args, dty, cx, prefixOk))))) ||
		(!(alTruthy(xaAirOptLicmFactsOkP(xaAirInstFacts(ins), cx, sel))))) {
		return nil
	} else {
		nargs := xaAirOptLicmMapArgs(args, cx, sel, nil)
		if alEq(nargs, alSym("no")) {
			return nil
		} else if (alTruthy(vlP) &&
			(!(alTruthy(xaAirOptLicmVecLenArgsP(nargs, alVecRef(cx, 3))))) &&
			(!(alHas(alVecRef(cx, 2), nth(1, nth(1, args)))))) {
			return nil
		} else if ((!alTruthy(hsP)) &&
			(!alTruthy(sbP)) &&
			(!alTruthy(vlP)) &&
			(!alTruthy(clxP)) &&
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
// State `st` is (list sel-rev sel-set want-set late-set); `skip-p` marks a cold block (only constant computations
// considered). `want-set` collects the `f64` constants that move on their own (xa-air-opt-licm-fconst-p) out of a
// non-cold block of a loop without calls or safepoints, `late-set` the length loads moved from outside the header's
// load prefix; both kinds are optional under the register budget (xa-air-opt-licm-budget).
func xaAirOptLicmSelInsts(insts any, i int64, n int64, cx any, st any, prefixOk any, skipP any) any {
	if (i >= n) {
		return st
	} else {
		ins := alVecRef(insts, i)
		constP := xaAirOptLicmNoVarsP(xaAirInstArgs(ins))
		c := func() any { if (alTruthy(skipP) && (!alTruthy(constP))) { return nil }; return xaAirOptLicmCand(ins, cx, nth(1, st), prefixOk) }()
		dn := func() any { if (c == nil) { return nil }; return nth(0, alHead(xaAirInstDsts(ins))) }()
		want := xaAirOptLicmWantP(c, skipP, cx)
		late := ((!(c == nil)) &&
			(!alTruthy(prefixOk)) &&
			alEq(xaAirOptLicmOpClass(xaAirOptLicmOpstr(xaAirInstOp(c))), alSym("load")))
		st1 := func() any {
			if (c == nil) {
				return st
			} else {
				return []any{
					alCons(c, nth(0, st)),
					alPut(nth(1, st), dn, true),
					func() any { if alTruthy(want) { return alPut(nth(2, st), dn, true) }; return nth(2, st) }(),
					func() any { if alTruthy(late) { return alPut(nth(3, st), dn, true) }; return nth(3, st) }(),
				}
			}
		}()
		pok := alAnd(
			prefixOk,
			func() any {
				return alOr((!(c == nil)), func() any { return xaAirOptLicmPrefixSafeP(ins) })
			},
		)
		return xaAirOptLicmSelInsts(insts, alWrap((i + 1)), n, cx, st1, pok, skipP)
	}
}

// True for an `f64` constant materialization `(l.bitcast (type f64) (i bits))`: a two-instruction immediate load on
// x86-64 (`movabs` + `movq`) that a loop repeats on every iteration unless it moves to the preheader.
func xaAirOptLicmFconstP(ins any) any {
	dsts := xaAirInstDsts(ins)
	return alAnd(
		pairp(dsts),
		func() any {
			return alAnd(
				alEqual(nth(1, alHead(dsts)), "f64"),
				func() any {
					return alAnd(
						alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.bitcast"),
						func() any {
							return xaAirOptLicmNoVarsP(xaAirInstArgs(ins))
						},
					)
				},
			)
		},
	)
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
// kept instruction uses them as an operand or `len-of` fact, or when they are wanted on their own (`want`, see
// xa-air-opt-licm-sel-insts). Loads are never free, since dropping one would let a later kept load move ahead of it.
// Returns the kept instructions in original order.
func xaAirOptLicmKeep(selRev any, need any, acc any, want any) any {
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
						return alAnd(
							alOr(xaAirOptLicmNoVarsP(args), func() any { return xaAirOptLicmFreeOpP(op) }),
							func() any {
								return (!(alHas(want, dn)))
							},
						)
					},
				)
			},
		)
		if (alTruthy(free) && (!(alHas(need, dn)))) {
			return xaAirOptLicmKeep(alTail(selRev), need, acc, want)
		} else {
			return xaAirOptLicmKeep(
				alTail(selRev),
				xaAirOptLicmAddFactUses(xaAirInstFacts(ins), xaAirOptLicmAddUses(args, need)),
				alCons(ins, acc),
				want,
			)
		}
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

// Appends a list to the elements of a vector, returning a new vector.
func xaAirOptLicmVecAppend(v any, i int64, n int64, tail any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(xaRevPrepend(acc, tail))
	} else {
		return xaAirOptLicmVecAppend(v, alWrap((i + 1)), n, tail, alCons(alVecRef(v, i), acc))
	}
}

// Loop analysis for header `h` (9-arg wrapper without dominator-guard fact recovery).
func xaAirOptLicmLoopInfo(h any, hm any, predsM any, rn any, rpo any, bm any, blocks any, blkidx any, valtbl any) any {
	return xaAirOptLicmLoopInfoDom(h, hm, predsM, rn, rpo, nil, bm, blocks, blkidx, valtbl)
}

// Loop analysis for header `h` with dominator tree `idom`: `(body bids pre ps sp mem call hot-call)`.
func xaAirOptLicmLoopInfoDom(h any, hm any, predsM any, rn any, rpo any, idom any, bm any, blocks any, blkidx any, valtbl any) any {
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
	sum := xaAirOptLicmSummary(bids, bm, blocks, []any{nil, nil, nil, nil, nil})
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
				pre,
				blocks,
				blkidx,
				predsM,
				idom,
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
		nth(3, sum),
		nth(4, sum),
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

// True when any instruction in list `xs` references SSA var `vn`.
// local
func xaAirOptLicmListUsesP(xs any, vn any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaAirOptSbHotArgsUsesP(xaAirInstArgs(alHead(xs)), vn)) {
		return true
	} else {
		return xaAirOptLicmListUsesP(alTail(xs), vn)
	}
}

// Appends `kept` to preheader vector `pv`, placing it before a final `b1` compare that feeds `blk`'s `br` so
// backend `cmp + br` fusion is never split by hoisted instructions.
// local
func xaAirOptLicmAppendPre(pv any, blk any, kept any) any {
	n := alLen(pv)
	tm := xaAirBlkTerm(blk)
	brVar := func() any {
		if ((n > 0) &&
			(!(tm == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "br") &&
			pairp(xaAirTermArgs(tm)) &&
			alTruthy(xaAirOptLicmVarP(alHead(xaAirTermArgs(tm))))) {
			return nth(1, alHead(xaAirTermArgs(tm)))
		} else {
			return nil
		}
	}()
	last := func() any { if (brVar == nil) { return nil }; return alVecRef(pv, alWrap((n - 1))) }()
	ldsts := func() any { if (last == nil) { return nil }; return xaAirInstDsts(last) }()
	keepLast := ((!(brVar == nil)) &&
		pairp(ldsts) &&
		(alTail(ldsts) == nil) &&
		alEqual(nth(0, alHead(ldsts)), brVar) &&
		alEqual(alStr(nth(1, alHead(ldsts))), "b1") &&
		(!(alTruthy(xaAirOptLicmListUsesP(kept, brVar)))))
	if alTruthy(keepLast) {
		return xaAirOptLicmVecAppend(pv, 0, alWrap((n - 1)), xaAppendFast(kept, []any{last}), nil)
	} else {
		return xaAirOptLicmVecAppend(pv, 0, n, kept, nil)
	}
}

// Processes one loop. State `gs` is (vec bm overrides entry-hoisted count merged); returns the updated state.
func xaAirOptLicmOne(h any, hm any, predsM any, rn any, rpo any, idom any, blocks any, blkidx any, valtbl any, gs any) any {
	bm := alVecRef(gs, 0)
	dm := alVecRef(gs, 1)
	li := xaAirOptLicmLoopInfoDom(h, hm, predsM, rn, rpo, idom, bm, blocks, blkidx, valtbl)
	pre := nth(2, li)
	if (pre == nil) {
		return gs
	} else {
		cstrCx := xaAirOptLicmCstrCtx(pre, nth(1, li), predsM, blocks, bm)
		cx := xaAirOptLicmMkCxEx(
			nth(0, li),
			dm,
			nth(3, li),
			valtbl,
			blocks,
			nth(4, li),
			nth(5, li),
			xaAirOptLicmPreJumpP(pre, blocks),
			alVecRef(gs, 4),
			blkidx,
			nth(6, li),
			nth(7, li),
			cstrCx,
		)
		st := xaAirOptLicmSelBlks(
			nth(1, li),
			h,
			bm,
			blocks,
			cx,
			[]any{nil, map[any]any{}, map[any]any{}, map[any]any{}},
		)
		kept := xaAirOptLicmKeep(nth(0, st), map[any]any{}, nil, nth(2, st))
		if (kept == nil) {
			return gs
		} else {
			dd := xaAirOptLicmDedupe(kept, map[any]any{}, map[any]any{}, map[any]any{}, nil)
			nomv := alAnd(
				(alLen(gs) > 5),
				func() any {
					return alAnd(alVecRef(gs, 5), func() any { return (!(alTruthy(alVecRef(cx, 11)))) })
				},
			)
			late1 := func() any { if alTruthy(nomv) { return xaAirOptLicmDropVlLate(nth(0, dd), nth(3, st), alVecRef(cx, 3)) }; return nth(3, st) }()
			return xaAirOptLicmCommit(
				pre,
				nth(1, li),
				dd,
				xaAirOptLicmOptional(nth(0, dd), nth(2, st), late1),
				bm,
				cx,
				gs,
			)
		}
	}
}

// Removes immutable vector/string length loads from the optional `late` set in call-free `sv-nomv` loops.
// local
func xaAirOptLicmDropVlLate(insts any, late any, valtbl any) any {
	if ((insts == nil) || (alLen(late) == 0)) {
		return late
	} else {
		ins := alHead(insts)
		ds := xaAirInstDsts(ins)
		dn := func() any { if pairp(ds) { return nth(0, alHead(ds)) }; return nil }()
		isVl := alAnd(
			(!(dn == nil)),
			func() any {
				return alAnd(
					alHas(late, dn),
					func() any {
						return alAnd(
							alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.load"),
							func() any {
								return xaAirOptLicmVecLenArgsP(xaAirInstArgs(ins), valtbl)
							},
						)
					},
				)
			},
		)
		return xaAirOptLicmDropVlLate(
			alTail(insts),
			func() any { if alTruthy(isVl) { return alDel(late, dn) }; return late }(),
			valtbl,
		)
	}
}

// Names of the optional moves of a deduplicated kept list: the new-kind length loads (`late`) and the wanted `f64`
// constants (`want`) that no other kept instruction reads (after merging, so a constant whose duplicate is read is
// not optional), i.e. those the original cost model would have left in the loop.
func xaAirOptLicmOptional(kept any, want any, late any) any {
	need := xaAirOptLicmNeedSet(kept, map[any]any{})
	return xaAirOptLicmOptionalLoop(
		mapKeys(want),
		need,
		func() any { if (alLen(late) == 0) { return map[any]any{} }; return xaObjX64StrSet(mapKeys(late), map[any]any{}) }(),
	)
}

// Adds every wanted constant not in `need` to the optional set.
func xaAirOptLicmOptionalLoop(ws any, need any, opt any) any {
	if (ws == nil) {
		return opt
	} else if alHas(need, alHead(ws)) {
		return xaAirOptLicmOptionalLoop(alTail(ws), need, opt)
	} else {
		return xaAirOptLicmOptionalLoop(alTail(ws), need, alPut(opt, alHead(ws), true))
	}
}

// Names read (as operands or `len-of` facts) by the instructions of a list.
func xaAirOptLicmNeedSet(insts any, need any) any {
	if (insts == nil) {
		return need
	} else {
		return xaAirOptLicmNeedSet(
			alTail(insts),
			xaAirOptLicmAddFactUses(
				xaAirInstFacts(alHead(insts)),
				xaAirOptLicmAddUses(xaAirInstArgs(alHead(insts)), need),
			),
		)
	}
}

// Applies one loop's budgeted hoist (xa-air-opt-licm-budget over the merged list `dd` of xa-air-opt-licm-dedupe,
// with the optional names `opt`): drops the moved instructions and their merged duplicates from the body, appends
// the moved ones to the preheader (or records them for the new entry preheader), points their def-block overrides at
// it and records the merges.
func xaAirOptLicmCommit(pre any, bids any, dd any, opt any, bm any, cx any, gs any) any {
	groups := nth(2, dd)
	opt1 := xaAirOptLicmTrimOpt(nth(0, dd), groups, nth(1, dd), opt, bids, bm, cx)
	us := xaAirOptLicmBudget(nth(0, dd), groups, nth(1, dd), opt1, bids, bm, cx)
	if (us == nil) {
		return gs
	} else {
		names := xaAirOptLicmDstNames(us, groups, nil)
		bm1 := xaAirOptLicmDropBlks(bids, bm, xaObjX64StrSet(names, map[any]any{}))
		merged := xaAirOptLicmMergeKept(us, groups, alVecRef(gs, 4))
		cnt := alWrap((alVecRef(gs, 3) + xaListLen(names)))
		if alEq(pre, alSym("entry")) {
			return []any{
				bm1,
				alVecRef(gs, 1),
				us,
				cnt,
				merged,
				func() any { if (alLen(gs) > 5) { return alVecRef(gs, 5) }; return nil }(),
			}
		} else {
			pv := alGet(bm1, pre)
			return []any{
				alPut(bm1, pre, xaAirOptLicmAppendPre(pv, alVecRef(alVecRef(cx, 4), pre), us)),
				xaAirSroaCloAliasPs(names, pre, alVecRef(gs, 1)),
				alVecRef(gs, 2),
				cnt,
				merged,
				func() any { if (alLen(gs) > 5) { return alVecRef(gs, 5) }; return nil }(),
			}
		}
	}
}

// Runs xa-air-opt-licm-one over the headers (inner loops first, the entry loop last).
func xaAirOptLicmLoops(hdrs any, hm any, predsM any, rn any, rpo any, idom any, blocks any, blkidx any, valtbl any, gs any) any {
	if (hdrs == nil) {
		return gs
	} else {
		return xaAirOptLicmLoops(
			alTail(hdrs),
			hm,
			predsM,
			rn,
			rpo,
			idom,
			blocks,
			blkidx,
			valtbl,
			xaAirOptLicmOne(alHead(hdrs), hm, predsM, rn, rpo, idom, blocks, blkidx, valtbl, gs),
		)
	}
}

// Initial block -> instructions map.
// !unique: bm: !map, -> !map
func xaAirOptLicmBmInit(blocks any, b int64, nb int64, bm map[any]any) map[any]any {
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
		[]any{[]any{alSym("blk-ref"), xaAirBlkName(old), xaAirSroaParamVars(params, nil)}},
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
			idom,
			blocks,
			blkidx,
			valtbl,
			[]any{
				xaAirOptLicmBmInit(blocks, 0, nb, map[any]any{}),
				map[any]any{},
				nil,
				0,
				map[any]any{},
				xaAirVHasAttrP(xaAirFnAttrs(fn), "sv-nomv"),
			},
		)
		if (alVecRef(gs, 3) == 0) {
			return fn
		} else {
			blks := xaAirOptLicmBlksFromBm(blocks, 0, nb, alVecRef(gs, 0), nil)
			blks2 := func() any { if (alVecRef(gs, 2) == nil) { return blks }; return xaAirOptLicmEntryPre(blks, alVecRef(gs, 2), blkidx, valtbl) }()
			bv := xaAirListToVec(blks2)
			merged := alVecRef(gs, 4)
			return xaAirOptRebuildFn(
				fn,
				func() any { if (alLen(merged) == 0) { return bv }; return xaAirOptApplySubstBlks(bv, 0, alLen(bv), merged, nil) }(),
			)
		}
	}
}

// Zero-alloc scan for `h.case` across blocks `b..nb-1` (avoids allocating `iota` list in `xa-air-opt-licm-fn`).
// local
func xaAirOptLicmBlksHcaseP(blocks []any, b int64, nb int64) bool {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		is := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirOptInstsHasHcaseP(is, 0, alLen(is))
	}()) {
		return true
	} else {
		return xaAirOptLicmBlksHcaseP(blocks, alWrap((b + 1)), nb)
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
	} else if alTruthy(xaAirOptLicmBlksHcaseP(blocks, 0, nb)) {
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

// Merge key of a hoisted instruction: opcode, preheader operands (GVN fragments, xa-air-opt-gvn-arith-key), result
// type, facts and attributes; nil (never merged) when an operand is neither a variable nor a plain immediate.
func xaAirOptLicmDdKey(ins any) any {
	k := xaAirOptGvnArithKey(xaAirInstArgs(ins), alCat(xaAirOptLicmOpstr(xaAirInstOp(ins)), "|"))
	ty := nth(1, alHead(xaAirInstDsts(ins)))
	facts := xaAirInstFacts(ins)
	attrs := xaAirInstAttrs(ins)
	if (k == nil) {
		return nil
	} else {
		return alCat(k, "|", func() any { if stringp(ty) { return ty }; return formatSexp(ty) }(), "|", func() any { if (facts == nil) { return "" }; return formatSexp(facts) }(), "|", func() any { if (attrs == nil) { return "" }; return formatSexp(attrs) }())
	}
}

// Merges identical instructions of the kept list in order (operands first rewritten through the merges so far):
// returns `(unique subst groups)`, where `subst` maps each merged duplicate to `(var first-copy)` and `groups` maps a
// first copy to its duplicates. Both copies compute the same invariant value in the same preheader.
func xaAirOptLicmDedupe(kept any, seen any, subst any, groups any, acc any) any {
	if (kept == nil) {
		return []any{reverse(acc), subst, groups}
	} else {
		ins := func() any { if (alLen(subst) == 0) { return alHead(kept) }; return xaAirOptSubstInst(alHead(kept), subst) }()
		dn := nth(0, alHead(xaAirInstDsts(ins)))
		key := xaAirOptLicmDdKey(ins)
		first := func() any { if (key == nil) { return nil }; return alGet(seen, key) }()
		if (first == nil) {
			return xaAirOptLicmDedupe(
				alTail(kept),
				func() any { if (key == nil) { return seen }; return alPut(seen, key, dn) }(),
				subst,
				groups,
				alCons(ins, acc),
			)
		} else {
			return xaAirOptLicmDedupe(
				alTail(kept),
				seen,
				alPut(subst, dn, []any{alSym("var"), first}),
				alPut(groups, first, alCons(dn, alGet(groups, first))),
				acc,
			)
		}
	}
}

// Destination names of the moved instructions `us` followed by their merged duplicates (from `groups`).
func xaAirOptLicmDstNames(us any, groups any, acc any) any {
	if (us == nil) {
		return acc
	} else {
		dn := nth(0, alHead(xaAirInstDsts(alHead(us))))
		return xaAirOptLicmDstNames(alTail(us), groups, alCons(dn, xaAppendFast(alGet(groups, dn), acc)))
	}
}

// Adds the duplicates of every moved instruction of `us` to the function-wide merge map (duplicate -> `(var copy)`).
func xaAirOptLicmMergeKept(us any, groups any, merged any) any {
	if (us == nil) {
		return merged
	} else {
		dn := nth(0, alHead(xaAirInstDsts(alHead(us))))
		return xaAirOptLicmMergeKept(alTail(us), groups, xaAirOptLicmMergeDups(alGet(groups, dn), dn, merged))
	}
}

// Maps each duplicate name to `(var dn)`.
func xaAirOptLicmMergeDups(dups any, dn any, merged any) any {
	if (dups == nil) {
		return merged
	} else {
		return xaAirOptLicmMergeDups(alTail(dups), dn, alPut(merged, alHead(dups), []any{alSym("var"), dn}))
	}
}

// Peak live-value caps of a loop for optional moves: x86-64 keeps hot-loop values in its 8 caller-saved GPRs (the
// 3 callee-saved root registers serve values live across calls, and cold calls save caller-saved registers around
// themselves), and has 15 SysV XMMs but only 6 on Win64, so both caps keep a margin on every target.
func xaAirOptLicmGpCap() int64 {
	return 9
}

// FP register cap (see xa-air-opt-licm-gp-cap).
func xaAirOptLicmFpCap() int64 {
	return 8
}

// Register class of a value type: 'fp for floats and SIMD vectors, nil for `b1` (flags) and unknown types, 'gp else.
func xaAirOptLicmRclass(ty any) any {
	if pairp(ty) {
		return alSym("fp")
	} else if (!stringp(ty)) {
		return nil
	} else if (alEqual(ty, "f64") || alEqual(ty, "f32")) {
		return alSym("fp")
	} else if alEqual(ty, "b1") {
		return nil
	} else {
		return alSym("gp")
	}
}

// Variable names read by terminator operands: the condition and every edge argument (a worklist, so edge argument
// lists are scanned without recursion).
func xaAirOptLicmTermVars(args any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		a := alHead(args)
		if alTruthy(xaAirOptLicmVarP(a)) {
			return xaAirOptLicmTermVars(alTail(args), alCons(nth(1, a), acc))
		} else if (pairp(a) && alEq(alHead(a), alSym("blk-ref"))) {
			return xaAirOptLicmTermVars(xaAppendFast(nth(2, a), alTail(args)), acc)
		} else if (pairp(a) &&
			alEq(alHead(a), alSym("sw-arm")) &&
			pairp(nth(2, a)) &&
			alEq(alHead(nth(2, a)), alSym("blk-ref"))) {
			return xaAirOptLicmTermVars(xaAppendFast(nth(2, nth(2, a)), alTail(args)), acc)
		} else {
			return xaAirOptLicmTermVars(alTail(args), acc)
		}
	}
}

// True when an instruction moves out of the loop (its single destination is in the hoisted set `hs`).
func xaAirOptLicmMovedP(ins any, hs any) any {
	dsts := xaAirInstDsts(ins)
	return (pairp(dsts) && (alTail(dsts) == nil) && alHas(hs, nth(0, alHead(dsts))))
}

// Forward scan of a block's staying instructions: names read before any definition in the block are added to
// `uses` (resolved through the merge map `msub`), destinations to `defs`. Returns `(uses defs)`.
func xaAirOptLicmLvInsts(insts any, i int64, n int64, hs any, msub any, uses any, defs any) any {
	if (i >= n) {
		return []any{uses, defs}
	} else {
		ins := alVecRef(insts, i)
		if alTruthy(xaAirOptLicmMovedP(ins, hs)) {
			return xaAirOptLicmLvInsts(insts, alWrap((i + 1)), n, hs, msub, uses, defs)
		} else {
			return xaAirOptLicmLvInsts(
				insts,
				alWrap((i + 1)),
				n,
				hs,
				msub,
				xaAirOptLicmLvAddUses(xaAirOptLicmTermVars(xaAirInstArgs(ins), nil), msub, uses, defs),
				xaObjX64StrSet(xaFfiCstrUcLbls(xaAirInstDsts(ins), nil), defs),
			)
		}
	}
}

// Adds the names of `vs` (resolved through `msub`) that `defs` does not define to `uses`.
func xaAirOptLicmLvAddUses(vs any, msub any, uses any, defs any) any {
	if (vs == nil) {
		return uses
	} else {
		v := xaAirOptLicmResolve(alHead(vs), msub, 0)
		return xaAirOptLicmLvAddUses(
			alTail(vs),
			msub,
			func() any { if alHas(defs, v) { return uses }; return alPut(uses, v, true) }(),
			defs,
		)
	}
}

// Liveness summary `(vec uses defs succs exits)` of block `b` with the instructions of `hs` moved out: the names it
// reads before defining them, its parameters and staying destinations, and its successor ids inside and outside the
// loop `body`.
func xaAirOptLicmLvBlk(b any, bm any, blocks any, blkidx any, body any, hs any, msub any) any {
	blk := alVecRef(blocks, b)
	insts := alGet(bm, b)
	term := xaAirBlkTerm(blk)
	r := xaAirOptLicmLvInsts(
		insts,
		0,
		alLen(insts),
		hs,
		msub,
		map[any]any{},
		xaObjX64StrSet(xaFfiCstrUcLbls(xaAirBlkParams(blk), nil), map[any]any{}),
	)
	uses := xaAirOptLicmLvAddUses(
		func() any { if (term == nil) { return nil }; return xaAirOptLicmTermVars(xaAirTermArgs(term), nil) }(),
		msub,
		nth(0, r),
		nth(1, r),
	)
	ss := xaAirOptBlkSuccsOpt(blk, blkidx, nil)
	return []any{
		uses,
		nth(1, r),
		xaAirOptLicmLvSplit(ss, body, true, nil),
		xaAirOptLicmLvSplit(ss, body, nil, nil),
	}
}

// Successor ids inside (`in-p`) or outside the loop body.
func xaAirOptLicmLvSplit(ss any, body any, inP any, acc any) any {
	if (ss == nil) {
		return acc
	} else if alEq(alHas(body, alHead(ss)), inP) {
		return xaAirOptLicmLvSplit(alTail(ss), body, inP, alCons(alHead(ss), acc))
	} else {
		return xaAirOptLicmLvSplit(alTail(ss), body, inP, acc)
	}
}

// Liveness summaries of the body blocks `bids` (map id -> summary), plus the exit blocks' read-before-definition
// sets under 'exit keys (map id -> uses), one level of the code after the loop.
func xaAirOptLicmLvSums(bids any, bm any, blocks any, blkidx any, body any, hs any, msub any, sums any) any {
	if (bids == nil) {
		return sums
	} else {
		s := xaAirOptLicmLvBlk(alHead(bids), bm, blocks, blkidx, body, hs, msub)
		return xaAirOptLicmLvSums(
			alTail(bids),
			bm,
			blocks,
			blkidx,
			body,
			hs,
			msub,
			xaAirOptLicmLvExits(
				alVecRef(s, 3),
				bm,
				blocks,
				blkidx,
				body,
				msub,
				alPut(sums, alHead(bids), s),
			),
		)
	}
}

// Records the read-before-definition set of every exit block not yet summarized (negative key -1 - id).
func xaAirOptLicmLvExits(es any, bm any, blocks any, blkidx any, body any, msub any, sums any) any {
	if (es == nil) {
		return sums
	} else if alHas(sums, alWrap((-1 - alHead(es)))) {
		return xaAirOptLicmLvExits(alTail(es), bm, blocks, blkidx, body, msub, sums)
	} else {
		return xaAirOptLicmLvExits(
			alTail(es),
			bm,
			blocks,
			blkidx,
			body,
			msub,
			alPut(sums, alWrap((-1 - alHead(es))), alVecRef(xaAirOptLicmLvBlk(alHead(es), bm, blocks, blkidx, body, map[any]any{}, msub), 0)),
		)
	}
}

// Unions every key of `src` not in `minus` into `dst` via expected-O(|src|) unordered `map-fold` (zero `map-keys` sort).
func xaAirOptLicmLvFoldDiff(src any, minus any, dst any) any {
	if ((src == nil) || (alLen(src) == 0)) {
		return dst
	} else {
		return alMapFold(func(d any, k any, _v any) any {
			if (alHas(minus, k) || alHas(d, k)) {
				return d
			} else {
				return alPut(d, k, true)
			}
		}, dst, src)
	}
}

// Live-out set of a block: the live-in sets of its body successors and the uses of its exit blocks.
func xaAirOptLicmLvOut(succs any, exits any, sums any, lin any, acc any) any {
	if (!(succs == nil)) {
		li := alGet(lin, alHead(succs))
		return xaAirOptLicmLvOut(
			alTail(succs),
			exits,
			sums,
			lin,
			func() any { if (li == nil) { return acc }; return xaAirOptLicmLvFoldDiff(li, map[any]any{}, acc) }(),
		)
	} else if (!(exits == nil)) {
		eu := alGet(sums, alWrap((-1 - alHead(exits))))
		return xaAirOptLicmLvOut(
			nil,
			alTail(exits),
			sums,
			lin,
			func() any { if (eu == nil) { return acc }; return xaAirOptLicmLvFoldDiff(eu, map[any]any{}, acc) }(),
		)
	} else {
		return acc
	}
}

// One backward pass over the body (`rbids`, reverse RPO): live-in = uses + (live-out - defs). Returns
// `(lin changed)`; sets only grow, so a size change is a change.
func xaAirOptLicmLvPass(rbids any, sums any, lin any, chg any) any {
	if (rbids == nil) {
		return []any{lin, chg}
	} else {
		b := alHead(rbids)
		s := alGet(sums, b)
		old := alGet(lin, b)
		out := xaAirOptLicmLvOut(alVecRef(s, 2), alVecRef(s, 3), sums, lin, map[any]any{})
		li := xaAirOptLicmLvFoldDiff(out, alVecRef(s, 1), alVecRef(s, 0))
		grew := ((old == nil) || (!(alLen(li) == alLen(old))))
		return xaAirOptLicmLvPass(
			alTail(rbids),
			sums,
			alPut(lin, b, li),
			alOr(chg, func() any { return grew }),
		)
	}
}

// Iterates xa-air-opt-licm-lv-pass to a fixpoint (at most 24 passes).
func xaAirOptLicmLvFix(rbids any, sums any, lin any, k int64) any {
	r := xaAirOptLicmLvPass(rbids, sums, lin, nil)
	if ((!(alTruthy(nth(1, r)))) || (k >= 24)) {
		return nth(0, r)
	} else {
		return xaAirOptLicmLvFix(rbids, sums, nth(0, r), alWrap((k + 1)))
	}
}

// Pressure counters `(vec live gp fp gpk fpk)` after making the names `vs` (resolved through `msub`) live.
func xaAirOptLicmPkAdd(vs any, msub any, valtbl any, pk any) any {
	if (vs == nil) {
		return pk
	} else {
		v := xaAirOptLicmResolve(alHead(vs), msub, 0)
		return xaAirOptLicmPkAdd(
			alTail(vs),
			msub,
			valtbl,
			func() any {
				if alHas(alVecRef(pk, 0), v) {
					return pk
				} else {
					c := xaAirOptLicmRclass(xaAirOptLicmTypeOf(v, valtbl))
					return []any{
						alPut(alVecRef(pk, 0), v, true),
						func() any { if alEq(c, alSym("gp")) { return alWrap((alVecRef(pk, 1) + 1)) }; return alVecRef(pk, 1) }(),
						func() any { if alEq(c, alSym("fp")) { return alWrap((alVecRef(pk, 2) + 1)) }; return alVecRef(pk, 2) }(),
						alVecRef(pk, 3),
						alVecRef(pk, 4),
					}
				}
			}(),
		)
	}
}

// Pressure counters after killing the destinations `ds` (not live above their definition).
func xaAirOptLicmPkKill(ds any, valtbl any, pk any) any {
	if (ds == nil) {
		return pk
	} else {
		return xaAirOptLicmPkKill(
			alTail(ds),
			valtbl,
			func() any {
				if (!(alHas(alVecRef(pk, 0), alHead(ds)))) {
					return pk
				} else {
					c := xaAirOptLicmRclass(xaAirOptLicmTypeOf(alHead(ds), valtbl))
					return []any{
						alDel(alVecRef(pk, 0), alHead(ds)),
						func() any { if alEq(c, alSym("gp")) { return alWrap((alVecRef(pk, 1) - 1)) }; return alVecRef(pk, 1) }(),
						func() any { if alEq(c, alSym("fp")) { return alWrap((alVecRef(pk, 2) - 1)) }; return alVecRef(pk, 2) }(),
						alVecRef(pk, 3),
						alVecRef(pk, 4),
					}
				}
			}(),
		)
	}
}

// Records the current counts in the peaks.
func xaAirOptLicmPkMark(pk any) any {
	return []any{
		alVecRef(pk, 0),
		alVecRef(pk, 1),
		alVecRef(pk, 2),
		func() any { if (alVecRef(pk, 1) > alVecRef(pk, 3)) { return alVecRef(pk, 1) }; return alVecRef(pk, 3) }(),
		func() any { if (alVecRef(pk, 2) > alVecRef(pk, 4)) { return alVecRef(pk, 2) }; return alVecRef(pk, 4) }(),
	}
}

// Backward walk over a block's staying instructions from index `i`, measuring the live counts above each one.
func xaAirOptLicmPkBack(insts any, i int64, hs any, msub any, valtbl any, pk any) any {
	if (i < 0) {
		return pk
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptLicmPkBack(
			insts,
			alWrap((i - 1)),
			hs,
			msub,
			valtbl,
			func() any {
				if alTruthy(xaAirOptLicmMovedP(ins, hs)) {
					return pk
				} else {
					return xaAirOptLicmPkMark(
						xaAirOptLicmPkAdd(
							xaAirOptLicmTermVars(xaAirInstArgs(ins), nil),
							msub,
							valtbl,
							xaAirOptLicmPkKill(xaFfiCstrUcLbls(xaAirInstDsts(ins), nil), valtbl, pk),
						),
					)
				}
			}(),
		)
	}
}

// Adds every live-out key of map `out` directly into pressure counters `pk` via unordered `map-fold` (zero `map-keys` sort).
// local
func xaAirOptLicmPkAddMap(out any, valtbl any, pk any) any {
	if ((out == nil) || (alLen(out) == 0)) {
		return pk
	} else {
		return alMapFold(func(cur any, v any, _val any) any {
			if alHas(alVecRef(cur, 0), v) {
				return cur
			} else {
				c := xaAirOptLicmRclass(xaAirOptLicmTypeOf(v, valtbl))
				return []any{
					alPut(alVecRef(cur, 0), v, true),
					func() any { if alEq(c, alSym("gp")) { return alWrap((alVecRef(cur, 1) + 1)) }; return alVecRef(cur, 1) }(),
					func() any { if alEq(c, alSym("fp")) { return alWrap((alVecRef(cur, 2) + 1)) }; return alVecRef(cur, 2) }(),
					alVecRef(cur, 3),
					alVecRef(cur, 4),
				}
			}
		}, pk, out)
	}
}

// Peak GP/FP live counts `(gp . fp)` over the non-cold body blocks, from each block's live-out set backwards.
func xaAirOptLicmPkBlks(bids any, bm any, blocks any, sums any, lin any, hs any, msub any, valtbl any, gpk int64, fpk int64) any {
	if (bids == nil) {
		return alCons(gpk, fpk)
	} else {
		b := alHead(bids)
		blk := alVecRef(blocks, b)
		if alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) {
			return xaAirOptLicmPkBlks(alTail(bids), bm, blocks, sums, lin, hs, msub, valtbl, gpk, fpk)
		} else {
			s := alGet(sums, b)
			out := xaAirOptLicmLvOut(alVecRef(s, 2), alVecRef(s, 3), sums, lin, map[any]any{})
			term := xaAirBlkTerm(blk)
			pk0 := xaAirOptLicmPkMark(
				xaAirOptLicmPkAddMap(
					out,
					valtbl,
					xaAirOptLicmPkAdd(
						func() any { if (term == nil) { return nil }; return xaAirOptLicmTermVars(xaAirTermArgs(term), nil) }(),
						msub,
						valtbl,
						[]any{map[any]any{}, 0, 0, 0, 0},
					),
				),
			)
			insts := alGet(bm, b)
			pk := xaAirOptLicmPkBack(insts, alWrap((alLen(insts) - 1)), hs, msub, valtbl, pk0)
			return xaAirOptLicmPkBlks(
				alTail(bids),
				bm,
				blocks,
				sums,
				lin,
				hs,
				msub,
				valtbl,
				func() any { if (alVecRef(pk, 3) > gpk) { return alVecRef(pk, 3) }; return gpk }(),
				func() any { if (alVecRef(pk, 4) > fpk) { return alVecRef(pk, 4) }; return fpk }(),
			)
		}
	}
}

// Peak register pressure `(gp . fp)` of a loop whose instructions named in `hs` move out: a backward liveness
// fixpoint over the body (an invariant read anywhere in the loop is live around the whole cycle) and the largest
// number of simultaneously live GP and FP values at any point of a non-cold block.
func xaAirOptLicmPressure(bids any, bm any, blocks any, blkidx any, body any, hs any, msub any, valtbl any) any {
	amap := xaAirOptLicmAliasMap(bids, bm, blocks, hs, msub)
	sums := xaAirOptLicmLvSums(bids, bm, blocks, blkidx, body, hs, amap, map[any]any{})
	lin := xaAirOptLicmLvFix(reverse(bids), sums, map[any]any{}, 0)
	return xaAirOptLicmPkBlks(bids, bm, blocks, sums, lin, hs, amap, valtbl, 0, 0)
}

// Indices (from the front) of the last `want` optional instructions of `rev` (the moved list reversed, `i` the index
// of its head) whose register class is `cls` and whose value the loop still reads (`need`), latest first.
func xaAirOptLicmVictims(rev any, i int64, cls any, want int64, opt any, need any, valtbl any, acc any) any {
	if ((rev == nil) || (want <= 0)) {
		return acc
	} else {
		dn := nth(0, alHead(xaAirInstDsts(alHead(rev))))
		hit := (alHas(opt, dn) &&
			alHas(need, dn) &&
			alEq(xaAirOptLicmRclass(xaAirOptLicmTypeOf(dn, valtbl)), cls))
		return xaAirOptLicmVictims(
			alTail(rev),
			alWrap((i - 1)),
			cls,
			func() any { if alTruthy(hit) { return alWrap((want - 1)) }; return want }(),
			opt,
			need,
			valtbl,
			func() any { if alTruthy(hit) { return alPut(acc, i, true) }; return acc }(),
		)
	}
}

// True when an instruction reads a name of the set `dropped`.
func xaAirOptLicmReadsP(args any, dropped any) any {
	if (args == nil) {
		return nil
	} else if (alTruthy(xaAirOptLicmVarP(alHead(args))) && alHas(dropped, nth(1, alHead(args)))) {
		return true
	} else {
		return xaAirOptLicmReadsP(alTail(args), dropped)
	}
}

// True when a fact list carries a `(len-of vn)` naming a value in `dropped`.
func xaAirOptLicmFactsReadP(facts any, dropped any) any {
	if (facts == nil) {
		return nil
	} else if (pairp(alHead(facts)) &&
		alEqual(alHead(alHead(facts)), "len-of") &&
		pairp(alTail(alHead(facts))) &&
		alHas(dropped, nth(1, alHead(facts)))) {
		return true
	} else {
		return xaAirOptLicmFactsReadP(alTail(facts), dropped)
	}
}

// True when an instruction names a value in `dropped` as an operand or through a `len-of` fact: a moved
// instruction must never name a value that stays in the loop, which would not dominate it.
func xaAirOptLicmUsesDroppedP(ins any, dropped any) any {
	return alOr(
		xaAirOptLicmReadsP(xaAirInstArgs(ins), dropped),
		func() any {
			return xaAirOptLicmFactsReadP(xaAirInstFacts(ins), dropped)
		},
	)
}

// The moved list without the instructions whose index is in `idx` and every later instruction that reads a dropped
// value (an instruction can move only with all its moved operands).
func xaAirOptLicmDropIdx(us any, i int64, idx any, dropped any, acc any) any {
	if (us == nil) {
		return reverse(acc)
	} else {
		ins := alHead(us)
		drop := alOr(alHas(idx, i), func() any { return xaAirOptLicmUsesDroppedP(ins, dropped) })
		return xaAirOptLicmDropIdx(
			alTail(us),
			alWrap((i + 1)),
			idx,
			func() any { if alTruthy(drop) { return alPut(dropped, nth(0, alHead(xaAirInstDsts(ins))), true) }; return dropped }(),
			func() any { if alTruthy(drop) { return acc }; return alCons(ins, acc) }(),
		)
	}
}

// Register-pressure budget over the merged hoist list `us`: the loop's peak GP and FP pressure with `us` and its
// duplicates moved out (xa-air-opt-licm-pressure) is compared with the caps, and for each register over a cap the
// latest optional move (`opt`: a new-kind length load or a constant moved on its own) of that class whose value the
// loop reads stays in the loop instead (each one moved back frees a register around the whole cycle), together with
// every later move reading it. The other moves always happen: an invariant chain moved out saves its work on every
// iteration even when its result is spilled (one reload per use). Loops over the size bound
// (xa-air-opt-licm-small-p) drop every optional move without measuring: their pressure is high and one saved load
// is little next to their body. Returns the instructions to move, in order.
func xaAirOptLicmBudget(us any, groups any, subst any, opt any, bids any, bm any, cx any) any {
	if ((us == nil) || (alLen(opt) == 0)) {
		return us
	} else if (!(alTruthy(xaAirOptLicmSmallHotP(bids, bm, alVecRef(cx, 4), 0, 0)))) {
		return xaAirOptLicmDropOpt(us, opt, map[any]any{}, nil)
	} else {
		return xaAirOptLicmBudgetMeasure(us, groups, subst, opt, bids, bm, cx)
	}
}

// True for a loop of at most 32 blocks and 320 instructions, the size the pressure liveness is computed for.
func xaAirOptLicmSmallP(bids any, bm any, nb int64, ni int64) any {
	if ((nb > 32) || (ni > 320)) {
		return nil
	} else if (bids == nil) {
		return true
	} else {
		return xaAirOptLicmSmallP(
			alTail(bids),
			bm,
			alWrap((nb + 1)),
			alWrap((ni + alLen(alGet(bm, alHead(bids))))),
		)
	}
}

// The moved list without optional instructions (retaining immutable `(kind string)` length loads) and their dependents.
func xaAirOptLicmDropOpt(us any, opt any, dropped any, acc any) any {
	if (us == nil) {
		return reverse(acc)
	} else {
		ins := alHead(us)
		dn := nth(0, alHead(xaAirInstDsts(ins)))
		slenP := alAnd(
			alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.load"),
			func() any {
				return func() any {
					as := xaAirInstArgs(ins)
					return ((xaListLen(as) == 3) &&
						alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
						alEqual(xaAirVOpArg1(nth(2, as)), 6))
				}()
			},
		)
		drop := alOr(
			(alHas(opt, dn) && (!alTruthy(slenP))),
			func() any {
				return xaAirOptLicmUsesDroppedP(ins, dropped)
			},
		)
		return xaAirOptLicmDropOpt(
			alTail(us),
			opt,
			func() any { if alTruthy(drop) { return alPut(dropped, dn, true) }; return dropped }(),
			func() any { if alTruthy(drop) { return acc }; return alCons(ins, acc) }(),
		)
	}
}

// Measuring half of xa-air-opt-licm-budget for a small loop.
func xaAirOptLicmBudgetMeasure(us any, groups any, subst any, opt any, bids any, bm any, cx any) any {
	us0 := func() any { if (alTruthy(alVecRef(cx, 5)) && (xaAirOptLicmCntOptDconst(us, opt, map[any]any{}) > 2)) { return xaAirOptLicmDropOptDconst(us, opt, map[any]any{}, nil) }; return us }()
	valtbl := alVecRef(cx, 3)
	msub := xaAirOptLicmMergeSubst(subst, alVecRef(cx, 8))
	hs := xaObjX64StrSet(xaAirOptLicmDstNames(us0, groups, nil), map[any]any{})
	pk := xaAirOptLicmPressure(
		bids,
		bm,
		alVecRef(cx, 4),
		alVecRef(cx, 9),
		alVecRef(cx, 0),
		hs,
		msub,
		valtbl,
	)
	gpx := alWrap((alHead(pk) - xaAirOptLicmGpCap()))
	fpx := alWrap((alTail(pk) - xaAirOptLicmFpCap()))
	if ((gpx <= 0) && (fpx <= 0)) {
		return us0
	} else {
		need := xaAirOptLicmLoopReads(bids, bm, hs, msub, alVecRef(cx, 4), map[any]any{})
		rev := reverse(us0)
		top := alWrap((xaListLen(us0) - 1))
		vi := xaAirOptLicmVictims(
			rev,
			top,
			alSym("fp"),
			fpx,
			opt,
			need,
			valtbl,
			xaAirOptLicmVictims(rev, top, alSym("gp"), gpx, opt, need, valtbl, map[any]any{}),
		)
		if (alLen(vi) == 0) {
			return us0
		} else {
			return xaAirOptLicmDropIdx(us0, 0, vi, map[any]any{}, nil)
		}
	}
}

// Names read (resolved through `msub`) by the staying instructions and terminators of the non-cold body blocks.
func xaAirOptLicmLoopReads(bids any, bm any, hs any, msub any, blocks any, acc any) any {
	if (bids == nil) {
		return acc
	} else {
		blk := alVecRef(blocks, alHead(bids))
		insts := alGet(bm, alHead(bids))
		term := xaAirBlkTerm(blk)
		return xaAirOptLicmLoopReads(
			alTail(bids),
			bm,
			hs,
			msub,
			blocks,
			func() any {
				if alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) {
					return acc
				} else {
					return xaAirOptLicmLvAddUses(
						func() any { if (term == nil) { return nil }; return xaAirOptLicmTermVars(xaAirTermArgs(term), nil) }(),
						msub,
						xaAirOptLicmReadsInsts(insts, 0, alLen(insts), hs, msub, acc),
						map[any]any{},
					)
				}
			}(),
		)
	}
}

// Adds the names read by a block's staying instructions to `acc`.
func xaAirOptLicmReadsInsts(insts any, i int64, n int64, hs any, msub any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptLicmReadsInsts(
			insts,
			alWrap((i + 1)),
			n,
			hs,
			msub,
			func() any { if alTruthy(xaAirOptLicmMovedP(ins, hs)) { return acc }; return xaAirOptLicmLvAddUses(xaAirOptLicmTermVars(xaAirInstArgs(ins), nil), msub, acc, map[any]any{}) }(),
		)
	}
}

// The merge map of this loop's duplicates (`subst`) layered over the function-wide one.
func xaAirOptLicmMergeSubst(subst any, merged any) any {
	if (alLen(subst) == 0) {
		return merged
	} else {
		return xaAirR2mMergeMap(mapKeys(subst), subst, merged)
	}
}

// True when an operand is `(var name)`.
func xaAirOptLicmSinkVarIsP(op any, name any) any {
	return (alEq(xaAirVOpTag(op), alSym("var")) && alEqual(xaAirVOpArg1(op), name))
}

// True when an operand is the integer immediate `(i k)`.
func xaAirOptLicmSinkImmIsP(op any, k any) any {
	return (alEq(xaAirVOpTag(op), alSym("imm-i")) && alEqual(xaAirVOpArg1(op), k))
}

// Single destination `(name type ...)` of an instruction, or nil.
func xaAirOptLicmSinkDst(ins any) any {
	ds := xaAirInstDsts(ins)
	if (pairp(ds) && (alTail(ds) == nil)) {
		return alHead(ds)
	} else {
		return nil
	}
}

// Box triple starting at insts[j] (see the section header): returns `(R . P)`, the box and its raw pointer, or nil.
func xaAirOptLicmSinkBoxAt(insts []any, j int64, n int64) any {
	a := func() any { if (alWrap((j + 3)) > n) { return nil }; return alVecRef(insts, j) }()
	ad := func() any { if (a == nil) { return nil }; return xaAirOptLicmSinkDst(a) }()
	aa := func() any { if (ad == nil) { return nil }; return xaAirInstArgs(a) }()
	if (!((!(ad == nil)) &&
		alEqual(xaAirOptLicmOpstr(xaAirInstOp(a)), "l.alloc") &&
		alEqual(alStr(xaAirVParamType(ad)), "ptr") &&
		(xaAirInstFacts(a) == nil) &&
		(xaListLen(aa) == 2) &&
		alTruthy(xaAirOptLicmSinkImmIsP(alHead(aa), 16)) &&
		alTruthy(xaAirOptLicmSinkImmIsP(nth(1, aa), 4312)))) {
		return nil
	} else {
		p := xaAirVDstName(ad)
		s := alVecRef(insts, alWrap((j + 1)))
		sa := xaAirInstArgs(s)
		tg := alVecRef(insts, alWrap((j + 2)))
		td := xaAirOptLicmSinkDst(tg)
		ta := xaAirInstArgs(tg)
		if (alEqual(xaAirOptLicmOpstr(xaAirInstOp(s)), "l.store") &&
			(xaAirInstDsts(s) == nil) &&
			(xaListLen(sa) == 4) &&
			alEq(xaAirVOpTag(alHead(sa)), alSym("imm-type")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(sa))), "f64") &&
			alTruthy(xaAirOptLicmSinkVarIsP(nth(1, sa), p)) &&
			alTruthy(xaAirOptLicmSinkImmIsP(nth(2, sa), 8)) &&
			(!(td == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirInstOp(tg)), "l.tag") &&
			alEqual(alStr(xaAirVParamType(td)), "val") &&
			(xaListLen(ta) == 2) &&
			alTruthy(xaAirOptLicmSinkVarIsP(alHead(ta), p)) &&
			alTruthy(xaAirOptLicmSinkImmIsP(nth(1, ta), 5))) {
			return alCons(xaAirVDstName(td), p)
		} else {
			return nil
		}
	}
}

// True for an op that opens, closes or dispatches a region the sinking pass must not cross (`h.case`, catch, arena).
func xaAirOptLicmSinkBadOpP(opstr any) any {
	return alOr(
		stringEqAt(opstr, 0, "h.case"),
		func() any {
			return alOr(stringEqAt(opstr, 0, "h.catch"), func() any { return stringEqAt(opstr, 0, "h.arena") })
		},
	)
}

// Adds every `ptr`-typed destination of dsts to pm (name -> defining block b).
func xaAirOptLicmSinkPdefs(dsts any, b int64, pm any) any {
	if (!pairp(dsts)) {
		return pm
	} else if alEqual(alStr(xaAirVParamType(alHead(dsts))), "ptr") {
		return xaAirOptLicmSinkPdefs(alTail(dsts), b, alPut(pm, xaAirVDstName(alHead(dsts)), b))
	} else {
		return xaAirOptLicmSinkPdefs(alTail(dsts), b, pm)
	}
}

// Scan of insts[i..n) of block b; st = `(cands bad pm)`: prepends `(R P b j)` for each box triple to cands, records
// `ptr` definitions in pm, and sets bad on a region op or a `young` fact.
func xaAirOptLicmSinkScanInsts(insts []any, i int64, n int64, b int64, st any) any {
	if ((i >= n) || alTruthy(nth(1, st))) {
		return st
	} else {
		ins := alVecRef(insts, i)
		opstr := xaAirOptLicmOpstr(xaAirInstOp(ins))
		bx := func() any { if alTruthy(xaAirOptLicmSinkAllocOpP(opstr)) { return xaAirOptLicmSinkBoxAt(insts, i, n) }; return nil }()
		return xaAirOptLicmSinkScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			[]any{
				func() any { if (bx == nil) { return nth(0, st) }; return alCons([]any{alHead(bx), alTail(bx), b, i}, nth(0, st)) }(),
				alOr(
					alAnd(
						(alLen(opstr) > 2),
						func() any {
							return alAnd((alAt(opstr, 0) == 104), func() any { return xaAirOptLicmSinkBadOpP(opstr) })
						},
					),
					func() any {
						return xaAirOptLicmTagP(xaAirInstFacts(ins), "young")
					},
				),
				xaAirOptLicmSinkPdefs(xaAirInstDsts(ins), b, nth(2, st)),
			},
		)
	}
}

// True for the `l.alloc` opcode, tested by length and third character before the string comparison.
func xaAirOptLicmSinkAllocOpP(opstr any) any {
	return ((alLen(opstr) == 7) && (alAt(opstr, 2) == 97) && alEqual(opstr, "l.alloc"))
}

// True when insts[i..n) hold a box triple (see xa-air-opt-licm-sink-box-at).
func xaAirOptLicmSinkHasBoxInstsP(insts []any, i int64, n int64) any {
	if (i >= n) {
		return nil
	} else if (alTruthy(xaAirOptLicmSinkAllocOpP(xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i))))) &&
		(!(xaAirOptLicmSinkBoxAt(insts, i, n) == nil))) {
		return true
	} else {
		return xaAirOptLicmSinkHasBoxInstsP(insts, alWrap((i + 1)), n)
	}
}

// True when some block of blocks[b..nb) holds a box triple: the cheap gate before the full scan.
func xaAirOptLicmSinkHasBoxP(blocks []any, b int64, nb int64) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirOptLicmSinkHasBoxInstsP(insts, 0, alLen(insts))
	}()) {
		return true
	} else {
		return xaAirOptLicmSinkHasBoxP(blocks, alWrap((b + 1)), nb)
	}
}

// True when a parameter list carries a `young` fact.
func xaAirOptLicmSinkYoungParamsP(ps any) any {
	if (ps == nil) {
		return nil
	} else if alTruthy(xaAirOptLicmTagP(xaAirVParamFacts(alHead(ps)), "young")) {
		return true
	} else {
		return xaAirOptLicmSinkYoungParamsP(alTail(ps))
	}
}

// Function-wide scan of blocks[b..nb) (see xa-air-opt-licm-sink-scan-insts); block parameters add `ptr`
// definitions and `young` facts.
func xaAirOptLicmSinkScan(blocks []any, b int64, nb int64, st any) any {
	if ((b >= nb) || alTruthy(nth(1, st))) {
		return st
	} else {
		blk := alVecRef(blocks, b)
		ps := xaAirBlkParams(blk)
		insts := xaAirBlkInsts(blk)
		st1 := []any{nth(0, st), xaAirOptLicmSinkYoungParamsP(ps), xaAirOptLicmSinkPdefs(ps, b, nth(2, st))}
		return xaAirOptLicmSinkScan(
			blocks,
			alWrap((b + 1)),
			nb,
			xaAirOptLicmSinkScanInsts(insts, 0, alLen(insts), b, st1),
		)
	}
}

// Operands naming the referents of the `len-of` facts of a fact list, prepended to acc.
func xaAirOptLicmSinkFactOps(facts any, acc any) any {
	if (!pairp(facts)) {
		return acc
	} else if (pairp(alHead(facts)) &&
		alEqual(alStr(alHead(alHead(facts))), "len-of") &&
		pairp(alTail(alHead(facts)))) {
		return xaAirOptLicmSinkFactOps(alTail(facts), alCons([]any{alSym("var"), nth(1, alHead(facts))}, acc))
	} else {
		return xaAirOptLicmSinkFactOps(alTail(facts), acc)
	}
}

// Records the reads in block b of the names of `want` among operands ops (nested `blk-ref` and `sw-arm` arguments
// included) into um (name -> list of reading blocks), and flags a `ptr` of pm read outside its defining block.
// Returns `(um . bad)`.
func xaAirOptLicmSinkOps(ops any, b int64, want any, pm any, um any, bad any) any {
	if (ops == nil) {
		return alCons(um, bad)
	} else {
		op := alHead(ops)
		if (!pairp(op)) {
			return xaAirOptLicmSinkOps(alTail(ops), b, want, pm, um, bad)
		} else if alEq(alHead(op), alSym("var")) {
			v := nth(1, op)
			return xaAirOptLicmSinkOps(
				alTail(ops),
				b,
				want,
				pm,
				func() any { if alHas(want, v) { return alPut(um, v, alCons(b, alGet(um, v))) }; return um }(),
				alOr(bad, func() any { return (alHas(pm, v) && (!(alEqual(alGet(pm, v), b)))) }),
			)
		} else if alEq(alHead(op), alSym("blk-ref")) {
			return xaAirOptLicmSinkOps(xaRevPrepend(nth(2, op), alTail(ops)), b, want, pm, um, bad)
		} else if alEq(alHead(op), alSym("sw-arm")) {
			return xaAirOptLicmSinkOps(alCons(nth(2, op), alTail(ops)), b, want, pm, um, bad)
		} else {
			return xaAirOptLicmSinkOps(alTail(ops), b, want, pm, um, bad)
		}
	}
}

// xa-air-opt-licm-sink-ops over the operands and `len-of` facts of insts[i..n) of block b; st = `(um . bad)`.
func xaAirOptLicmSinkUseInsts(insts []any, i int64, n int64, b int64, want any, pm any, st any) any {
	if ((i >= n) || alTruthy(alTail(st))) {
		return st
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptLicmSinkUseInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			want,
			pm,
			xaAirOptLicmSinkOps(
				xaAirOptLicmSinkFactOps(xaAirInstFacts(ins), xaAirInstArgs(ins)),
				b,
				want,
				pm,
				alHead(st),
				nil,
			),
		)
	}
}

// Reads of the `want` names over every block's parameter facts, instructions and terminator; st = `(um . bad)`.
func xaAirOptLicmSinkUses(blocks []any, b int64, nb int64, want any, pm any, st any) any {
	if ((b >= nb) || alTruthy(alTail(st))) {
		return st
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		st1 := xaAirOptLicmSinkUseInsts(
			insts,
			0,
			alLen(insts),
			b,
			want,
			pm,
			xaAirOptLicmSinkOps(
				xaAirOptLicmSinkPfactOps(xaAirBlkParams(blk), nil),
				b,
				want,
				pm,
				alHead(st),
				nil,
			),
		)
		st2 := func() any { if (alTruthy(alTail(st1)) || (term == nil)) { return st1 }; return xaAirOptLicmSinkOps(xaAirTermArgs(term), b, want, pm, alHead(st1), nil) }()
		return xaAirOptLicmSinkUses(blocks, alWrap((b + 1)), nb, want, pm, st2)
	}
}

// Operands naming the `len-of` referents of a parameter list's facts, prepended to acc.
func xaAirOptLicmSinkPfactOps(ps any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		return xaAirOptLicmSinkPfactOps(alTail(ps), xaAirOptLicmSinkFactOps(xaAirVParamFacts(alHead(ps)), acc))
	}
}

// Nearest common dominator of block d and the blocks of us (all reachable), or -1.
func xaAirOptLicmSinkNca(d int64, us any, idom any, rn any, fuel int64) int64 {
	if ((us == nil) || (d < 0)) {
		return d
	} else if (xaAirOptRnGet(rn, alHead(us)) == nil) {
		return -1
	} else {
		return xaAirOptLicmSinkNca(xaAirOptJtIsect(d, alHead(us), idom, rn, fuel), alTail(us), idom, rn, fuel)
	}
}

// True when a worklist walk over successors from wl reaches block d without entering block b: some cycle through d
// avoids b.
func xaAirOptLicmSinkCycP(wl any, d int64, b int64, seen any, blocks []any, blkidx any) any {
	if (wl == nil) {
		return nil
	} else if (alHead(wl) == d) {
		return true
	} else if ((alHead(wl) == b) || alHas(seen, alHead(wl))) {
		return xaAirOptLicmSinkCycP(alTail(wl), d, b, seen, blocks, blkidx)
	} else {
		return xaAirOptLicmSinkCycP(
			xaRevPrepend(xaAirOptBlkSuccsOpt(alVecRef(blocks, alHead(wl)), blkidx, nil), alTail(wl)),
			d,
			b,
			alPut(seen, alHead(wl), true),
			blocks,
			blkidx,
		)
	}
}

// Sink target of box candidate c = `(R P b j)` under the use map um: the nearest common dominator D of R's reading
// blocks when P has exactly its store and tag reads, D lies strictly below b, D can take the box at its top (no raw
// pointer bits live there: D is not in the set unsafe, see xa-air-pwf-gc-unsafe), some hot path from b avoids
// D, and every cycle through D passes through b; else -1.
func xaAirOptLicmSinkTarget(c any, um any, idom any, rn any, blocks []any, blkidx any, fuel int64, unsafe any) int64 {
	us := alGet(um, nth(0, c))
	b := nth(2, c)
	d := func() any {
		if ((us == nil) ||
			(!(alTruthy(xaAirOptLicmSinkPtrOkP(c, um)))) ||
			(xaAirOptRnGet(rn, alHead(us)) == nil)) {
			return -1
		} else {
			return xaAirOptLicmSinkNca(alHead(us), alTail(us), idom, rn, fuel)
		}
	}()
	if ((d < 0) || (d == b) || (xaAirOptRnGet(rn, b) == nil) || alHas(unsafe, d)) {
		return -1
	} else if (!(alTruthy(xaAirOptJtDomP(b, d, idom, fuel)))) {
		return -1
	} else if (!(alTruthy(xaAirOptLicmSinkEntryOkP(alVecRef(blocks, d), nth(0, c))))) {
		return -1
	} else if (!(alTruthy(xaAirOptLicmSinkAvoidP(
		xaAirOptBlkSuccsOpt(alVecRef(blocks, b), blkidx, nil),
		d,
		b,
		map[any]any{},
		blocks,
		blkidx,
	)))) {
		return -1
	} else if alTruthy(xaAirOptLicmSinkCycP(
		xaAirOptBlkSuccsOpt(alVecRef(blocks, d), blkidx, nil),
		d,
		b,
		map[any]any{},
		blocks,
		blkidx,
	)) {
		return -1
	} else {
		return d
	}
}

// True when the raw pointer of candidate c has exactly its two reads (the store and the tag), both in c's block.
func xaAirOptLicmSinkPtrOkP(c any, um any) any {
	pu := alGet(um, nth(1, c))
	return ((xaListLen(pu) == 2) && (alHead(pu) == nth(2, c)) && (nth(1, pu) == nth(2, c)))
}

// True when block blk can receive box r at its top: no parameter fact and no instruction of its pinned `h.refine`
// prefix reads r (the triple goes after that prefix).
func xaAirOptLicmSinkEntryOkP(blk any, r any) any {
	insts := xaAirBlkInsts(blk)
	k := xaAirOptLicmSinkPfx(insts, 0, alLen(insts))
	w := alPut(map[any]any{}, r, true)
	return ((alGet(alHead(xaAirOptLicmSinkOps(
			xaAirOptLicmSinkPfactOps(xaAirBlkParams(blk), nil),
			0,
			w,
			map[any]any{},
			map[any]any{},
			nil,
		)), r) == nil) &&
		(alGet(alHead(xaAirOptLicmSinkUseInsts(insts, 0, k, 0, w, map[any]any{}, alCons(map[any]any{}, nil))), r) == nil))
}

// True when some hot path from the successors wl of block b avoids block d and either returns to b or leaves the
// function through a `ret` or tail call: only then does moving b's box into d save allocations. `cold` blocks and
// paths ending in a trap do not count, since they rarely run; when every hot path from b passes through d, the box
// is still made on (nearly) every run of b, and moving it would only reorder the code.
func xaAirOptLicmSinkAvoidP(wl any, d int64, b int64, seen any, blocks []any, blkidx any) any {
	if (wl == nil) {
		return nil
	} else if (alHead(wl) == b) {
		return true
	} else if ((alHead(wl) == d) || alHas(seen, alHead(wl))) {
		return xaAirOptLicmSinkAvoidP(alTail(wl), d, b, seen, blocks, blkidx)
	} else {
		blk := alVecRef(blocks, alHead(wl))
		ss := func() any { if alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) { return nil }; return xaAirOptBlkSuccsOpt(blk, blkidx, nil) }()
		if ((ss == nil) &&
			(!(alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")))) &&
			alTruthy(xaAirOptLicmSinkRetP(blk))) {
			return true
		} else {
			return xaAirOptLicmSinkAvoidP(
				xaRevPrepend(ss, alTail(wl)),
				d,
				b,
				alPut(seen, alHead(wl), true),
				blocks,
				blkidx,
			)
		}
	}
}

// True when a block leaves the function normally (`ret` or a tail call), not through a trap.
func xaAirOptLicmSinkRetP(blk any) any {
	term := xaAirBlkTerm(blk)
	top := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
	return alOr(alEqual(top, "ret"), func() any { return stringEqAt(top, 0, "tailcall") })
}

// rm (block -> index -> count of instructions removed from that index) with n instructions removed at block b, index i.
func xaAirOptLicmSinkRmAdd(rm any, b int64, i int64, n int64) any {
	return alPut(rm, b, alPut(func() any {
		bm := alGet(rm, b)
		if (bm == nil) {
			return map[any]any{}
		} else {
			return bm
		}
	}(), i, n))
}

// Targets of the candidates, in order: `(c . d)` with d the block c's box moves to, -2 when the box is deleted (each
// of its reads is a forwarded unboxing read, set fw, or it has none) and -1 when it stays.
func xaAirOptLicmSinkTargets(cands any, um any, fw any, idom any, rn any, blocks []any, blkidx any, fuel int64, unsafe any, acc any) any {
	if (cands == nil) {
		return reverse(acc)
	} else {
		c := alHead(cands)
		r := nth(0, c)
		d := func() any {
			if ((alHas(fw, r) || (alGet(um, r) == nil)) && alTruthy(xaAirOptLicmSinkPtrOkP(c, um))) {
				return -2
			} else if alHas(fw, r) {
				return -1
			} else {
				return xaAirOptLicmSinkTarget(c, um, idom, rn, blocks, blkidx, fuel, unsafe)
			}
		}()
		return xaAirOptLicmSinkTargets(
			alTail(cands),
			um,
			fw,
			idom,
			rn,
			blocks,
			blkidx,
			fuel,
			unsafe,
			alCons(alCons(c, d), acc),
		)
	}
}

// Allocation index -> batch leader index of the coalesced allocation runs of insts (xa-air-opt-l-scan-coalesce): the
// allocations of one batch share one heap-limit check. An allocation outside every batch has no entry.
func xaAirOptLicmSinkLeaders(insts []any) any {
	n := alLen(insts)
	return xaAirOptLicmSinkLeadersLoop(
		0,
		n,
		xaAirOptLScanCoalesce(insts, 0, n, -1, nil, 0, nil),
		-1,
		map[any]any{},
	)
}

// Tail-recursive walk backing xa-air-opt-licm-sink-leaders over the batch map bm (leader -> size, follower -> member).
func xaAirOptLicmSinkLeadersLoop(i int64, n int64, bm any, ld int64, acc any) any {
	v := func() any { if ((bm == nil) || (i >= n)) { return nil }; return alGet(bm, i) }()
	if (i >= n) {
		return acc
	} else if (v == nil) {
		return xaAirOptLicmSinkLeadersLoop(alWrap((i + 1)), n, bm, ld, acc)
	} else if alEq(v, alSym("member")) {
		return xaAirOptLicmSinkLeadersLoop(alWrap((i + 1)), n, bm, ld, alPut(acc, i, ld))
	} else {
		return xaAirOptLicmSinkLeadersLoop(alWrap((i + 1)), n, bm, i, alPut(acc, i, i))
	}
}

// Per-block maps of the targets tg: `(tm . lms)`, tm block -> allocation index -> target and lms block -> batch
// leaders (xa-air-opt-licm-sink-leaders).
func xaAirOptLicmSinkTmaps(tg any, blocks []any, tm any, lms any) any {
	if (tg == nil) {
		return alCons(tm, lms)
	} else {
		c := alHead(alHead(tg))
		b := nth(2, c)
		bm := alGet(tm, b)
		return xaAirOptLicmSinkTmaps(
			alTail(tg),
			blocks,
			alPut(tm, b, alPut(func() any { if (bm == nil) { return map[any]any{} }; return bm }(), nth(3, c), alTail(alHead(tg)))),
			func() any { if alHas(lms, b) { return lms }; return alPut(lms, b, xaAirOptLicmSinkLeaders(xaAirBlkInsts(alVecRef(blocks, b)))) }(),
		)
	}
}

// Allocation indices among ks whose batch leader in lm is ld, prepended to acc.
func xaAirOptLicmSinkBatchOf(ks any, lm any, ld int64, acc any) any {
	if (ks == nil) {
		return acc
	} else if (alGet(lm, alHead(ks)) == ld) {
		return xaAirOptLicmSinkBatchOf(alTail(ks), lm, ld, alCons(alHead(ks), acc))
	} else {
		return xaAirOptLicmSinkBatchOf(alTail(ks), lm, ld, acc)
	}
}

// True when every allocation index of ks is a candidate box that is deleted or also moves to d (index -> target map bt).
func xaAirOptLicmSinkBatchWithP(ks any, d int64, bt any) any {
	if (ks == nil) {
		return true
	} else if alTruthy(func() any {
		x := alGet(bt, alHead(ks))
		return ((!(x == nil)) && ((x == d) || (x == -2)))
	}()) {
		return xaAirOptLicmSinkBatchWithP(alTail(ks), d, bt)
	} else {
		return nil
	}
}

// True when block d surely runs less often than block b: d is `cold`, ends in a trap, or lies off every cycle while b
// is on one (a loop exit; every cycle through d would pass through b).
func xaAirOptLicmSinkColderP(b int64, d int64, blocks []any, blkidx any) any {
	blk := alVecRef(blocks, d)
	return alOr(
		xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold"),
		func() any {
			return alOr(
				((xaAirOptBlkSuccsOpt(blk, blkidx, nil) == nil) && (!alTruthy(xaAirOptLicmSinkRetP(blk)))),
				func() any {
					return alAnd(
						xaAirOptLicmSinkCycP(
							xaAirOptBlkSuccsOpt(alVecRef(blocks, b), blkidx, nil),
							b,
							-1,
							map[any]any{},
							blocks,
							blkidx,
						),
						func() any {
							return (!(alTruthy(xaAirOptLicmSinkCycP(
								xaAirOptBlkSuccsOpt(blk, blkidx, nil),
								d,
								-1,
								map[any]any{},
								blocks,
								blkidx,
							))))
						},
					)
				},
			)
		},
	)
}

// Batch rule for moving candidate c's box to d: kept when the box is not coalesced with another allocation of its
// block (leaders lm), when d surely runs less often (xa-air-opt-licm-sink-colder-p), or when its whole batch is deleted
// or moves to d (block target map bt). Otherwise the move would split the batch: the block keeps its heap-limit check
// and d pays a second one on each run that still takes it.
func xaAirOptLicmSinkBatchOkP(c any, d int64, lm any, bt any, blocks []any, blkidx any) any {
	ld := alGet(lm, nth(3, c))
	ks := func() any { if (ld == nil) { return nil }; return xaAirOptLicmSinkBatchOf(mapKeys(lm), lm, ld, nil) }()
	return alOr(
		(alTail(ks) == nil),
		func() any {
			return alOr(
				xaAirOptLicmSinkColderP(nth(2, c), d, blocks, blkidx),
				func() any {
					return xaAirOptLicmSinkBatchWithP(ks, d, bt)
				},
			)
		},
	)
}

// Plan of the moves and deletions over the targets tg: `(rm . ins)`, rm removing each moved or deleted triple (see
// xa-air-opt-licm-sink-rm-add) and ins mapping each target block to its reversed list of arriving triples (allocation
// marks stripped), in candidate order; tms = `(tm . lms)` from xa-air-opt-licm-sink-tmaps.
func xaAirOptLicmSinkPlan(tg any, tms any, blocks []any, blkidx any, rm any, ins any) any {
	if (tg == nil) {
		return alCons(rm, ins)
	} else {
		c := alHead(alHead(tg))
		d := alTail(alHead(tg))
		b := nth(2, c)
		j := nth(3, c)
		if (d == -2) {
			return xaAirOptLicmSinkPlan(alTail(tg), tms, blocks, blkidx, xaAirOptLicmSinkRmAdd(rm, b, j, 3), ins)
		} else if ((d < 0) ||
			(!(alTruthy(xaAirOptLicmSinkBatchOkP(c, d, alGet(alTail(tms), b), alGet(alHead(tms), b), blocks, blkidx))))) {
			return xaAirOptLicmSinkPlan(alTail(tg), tms, blocks, blkidx, rm, ins)
		} else {
			insts := xaAirBlkInsts(alVecRef(blocks, b))
			tri := []any{
				xaAirOptLClearBatchInst(alVecRef(insts, j)),
				alVecRef(insts, alWrap((j + 1))),
				alVecRef(insts, alWrap((j + 2))),
			}
			return xaAirOptLicmSinkPlan(
				alTail(tg),
				tms,
				blocks,
				blkidx,
				xaAirOptLicmSinkRmAdd(rm, b, j, 3),
				alPut(ins, d, alCons(tri, alGet(ins, d))),
			)
		}
	}
}

// Number of leading pinned instructions (such as `h.refine`) of insts[i..n).
func xaAirOptLicmSinkPfx(insts []any, i int64, n int64) int64 {
	if ((i < n) && alTruthy(xaAirR1PinnedInstP(alVecRef(insts, i)))) {
		return xaAirOptLicmSinkPfx(insts, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// insts[i..n), reversed onto acc, without the instructions bm (index -> count) removes and with the triples tris (in
// order) placed at index k (after the refinement prefix). Allocation marks are stripped for recoalescing.
func xaAirOptLicmSinkRwInsts(insts []any, i int64, n int64, bm any, k int64, tris any, acc any) any {
	cnt := func() any { if ((bm == nil) || (i >= n)) { return nil }; return alGet(bm, i) }()
	if (i == k) {
		return xaAirOptLicmSinkRwInsts(insts, i, n, bm, -1, nil, xaAirOptLicmSinkPushTris(tris, acc))
	} else if (i >= n) {
		return acc
	} else if (!(cnt == nil)) {
		return xaAirOptLicmSinkRwInsts(insts, alWrap((i + cnt)), n, bm, k, tris, acc)
	} else {
		return xaAirOptLicmSinkRwInsts(
			insts,
			alWrap((i + 1)),
			n,
			bm,
			k,
			tris,
			alCons(xaAirOptLClearBatchInst(alVecRef(insts, i)), acc),
		)
	}
}

// Prepends the instructions of the triples tris, in order, to the reversed list acc.
func xaAirOptLicmSinkPushTris(tris any, acc any) any {
	if (tris == nil) {
		return acc
	} else {
		t3 := alHead(tris)
		return xaAirOptLicmSinkPushTris(
			alTail(tris),
			alCons(nth(2, t3), alCons(nth(1, t3), alCons(nth(0, t3), acc))),
		)
	}
}

// Rewritten block: the instructions bm removes dropped, arriving triples placed after its refinement prefix, and its
// allocation batches recomputed.
func xaAirOptLicmSinkRwBlk(blk any, bm any, tris any) any {
	insts := xaAirBlkInsts(blk)
	n := alLen(insts)
	k := func() any { if (tris == nil) { return -1 }; return xaAirOptLicmSinkPfx(insts, 0, n) }()
	ni := xaAirListToVec(reverse(xaAirOptLicmSinkRwInsts(insts, 0, n, bm, k, tris, nil)))
	return alHead(xaAirOptLCoalesceBlk(
		xaAirMkBlk(
			xaAirBlkId(blk),
			xaAirBlkName(blk),
			xaAirBlkParams(blk),
			ni,
			xaAirBlkTerm(blk),
			xaAirBlkAttrs(blk),
		),
	))
}

// Applies `(rm . ins)` to blocks[b..nb): only the blocks losing or gaining instructions change.
func xaAirOptLicmSinkApply(blocks []any, b int64, nb int64, rm any, ins any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		bm := alGet(rm, b)
		tris := reverse(alGet(ins, b))
		return xaAirOptLicmSinkApply(
			blocks,
			alWrap((b + 1)),
			nb,
			rm,
			ins,
			alCons(func() any { if ((!(bm == nil)) || (!(tris == nil))) { return xaAirOptLicmSinkRwBlk(blk, bm, tris) }; return blk }(), acc),
		)
	}
}

// Name set of the boxes and raw pointers of the candidates.
func xaAirOptLicmSinkWant(cands any, acc any) any {
	if (cands == nil) {
		return acc
	} else {
		return xaAirOptLicmSinkWant(
			alTail(cands),
			alPut(alPut(acc, nth(0, alHead(cands)), true), nth(1, alHead(cands)), true),
		)
	}
}

// Box -> raw payload operand map of the candidates whose stored value is an SSA variable.
func xaAirOptLicmSinkXmap(cands any, blocks []any, acc any) any {
	if (cands == nil) {
		return acc
	} else {
		c := alHead(cands)
		x := nth(
			3,
			xaAirInstArgs(alVecRef(xaAirBlkInsts(alVecRef(blocks, nth(2, c))), alWrap((nth(3, c) + 1)))),
		)
		return xaAirOptLicmSinkXmap(
			alTail(cands),
			blocks,
			func() any { if alEq(xaAirVOpTag(x), alSym("var")) { return alPut(acc, nth(0, c), x) }; return acc }(),
		)
	}
}

// Box R of xm an instruction unboxes, `(= (U f64) (l.load (type f64) R (i 3)))` (or `l.load.imm`), or nil.
func xaAirOptLicmSinkUnboxOf(ins any, xm any) any {
	ds := xaAirOptLicmSinkDst(ins)
	args := func() any { if (ds == nil) { return nil }; return xaAirInstArgs(ins) }()
	op := func() any { if (ds == nil) { return "" }; return xaAirOptLicmOpstr(xaAirInstOp(ins)) }()
	if ((alEqual(op, "l.load") || alEqual(op, "l.load.imm")) &&
		alEqual(alStr(xaAirVParamType(ds)), "f64") &&
		(xaListLen(args) == 3) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(alHead(args))), "f64") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
		alTruthy(xaAirOptLicmSinkImmIsP(nth(2, args), 3)) &&
		alHas(xm, xaAirVOpArg1(nth(1, args)))) {
		return xaAirVOpArg1(nth(1, args))
	} else {
		return nil
	}
}

// Unboxing-read scan of insts[i..n) of block b: prepends `(R U b i)` to acc for each read U of a box R of xm.
func xaAirOptLicmSinkFwdInsts(insts []any, i int64, n int64, b int64, xm any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		r := xaAirOptLicmSinkUnboxOf(ins, xm)
		return xaAirOptLicmSinkFwdInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			xm,
			func() any { if (r == nil) { return acc }; return alCons([]any{r, xaAirVDstName(xaAirOptLicmSinkDst(ins)), b, i}, acc) }(),
		)
	}
}

// xa-air-opt-licm-sink-fwd-insts over blocks[b..nb).
func xaAirOptLicmSinkFwd(blocks []any, b int64, nb int64, xm any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirOptLicmSinkFwd(
			blocks,
			alWrap((b + 1)),
			nb,
			xm,
			xaAirOptLicmSinkFwdInsts(insts, 0, alLen(insts), b, xm, acc),
		)
	}
}

// Number of reads of each box among the unboxing reads rs, as a box -> count map.
func xaAirOptLicmSinkFwdCounts(rs any, acc any) any {
	if (rs == nil) {
		return acc
	} else {
		return xaAirOptLicmSinkFwdCounts(
			alTail(rs),
			alPut(acc, alHead(alHead(rs)), func() any {
				k := alGet(acc, alHead(alHead(rs)))
				if (k == nil) {
					return 1
				} else {
					return alWrap((k + 1))
				}
			}()),
		)
	}
}

// Forwarding plan over the unboxing reads rs: `(fw subst rm)`. A box every read of which (per the use map um) is an
// unboxing read joins fw; each of its reads is removed in rm and its result maps to the raw payload in subst (exact:
// the box is immutable and holds those very bits), so the box itself becomes dead. A box with any other read keeps its
// reads: forwarding them would only stretch the raw value's live range, across calls included.
func xaAirOptLicmSinkFwdPlan(rs any, cnt any, um any, xm any, st any) any {
	if (rs == nil) {
		return st
	} else {
		r := alHead(rs)
		box := nth(0, r)
		return xaAirOptLicmSinkFwdPlan(
			alTail(rs),
			cnt,
			um,
			xm,
			func() any {
				if (alGet(cnt, box) == xaListLen(alGet(um, box))) {
					return []any{
						alPut(nth(0, st), box, true),
						alPut(nth(1, st), nth(1, r), alGet(xm, box)),
						xaAirOptLicmSinkRmAdd(nth(2, st), nth(2, r), nth(3, r), 1),
					}
				} else {
					return st
				}
			}(),
		)
	}
}

// Candidates whose raw pointer has exactly its store and tag reads (xa-air-opt-licm-sink-ptr-ok-p) and whose payload
// is not tainted: only such a box holds its payload for good and has no alias, so it may move, die or be forwarded.
func xaAirOptLicmSinkCleanCands(cands any, um any, tm any, blocks []any, acc any) any {
	if (cands == nil) {
		return reverse(acc)
	} else {
		c := alHead(cands)
		x := nth(
			3,
			xaAirInstArgs(alVecRef(xaAirBlkInsts(alVecRef(blocks, nth(2, c))), alWrap((nth(3, c) + 1)))),
		)
		return xaAirOptLicmSinkCleanCands(
			alTail(cands),
			um,
			tm,
			blocks,
			func() any { if (alTruthy(xaAirOptLicmSinkPtrOkP(c, um)) && (!(alTruthy(xaAirLR1wTaintedOpP(x, tm))))) { return alCons(c, acc) }; return acc }(),
		)
	}
}

// Analysis and rewrite of a function with box candidates (see the section header). Only clean candidates count
// (xa-air-opt-licm-sink-clean-cands); memo edges that need not carry a box pass nil (xa-air-pwf-memo-run), then
// xa-air-opt-licm-sink-finish forwards, deletes and moves boxes. No new allocation lands where raw pointer bits are
// live (xa-air-pwf-gc-unsafe).
func xaAirOptLicmSinkRun(fn any, blocks0 []any, nb int64, cands0 any, pm any) any {
	blkidx := xaAirFnBlkidx(fn)
	us0 := xaAirOptLicmSinkUses(
		blocks0,
		0,
		nb,
		xaAirOptLicmSinkWant(cands0, map[any]any{}),
		pm,
		alCons(map[any]any{}, nil),
	)
	if alTruthy(alTail(us0)) {
		return fn
	} else {
		valtbl := xaAirFnValtbl(fn)
		pri := xaAirOptBlksPri(blocks0, blkidx)
		tm := xaAirPwfGcTaint(
			blocks0,
			nb,
			xaAirPwfGcNpBlks(blocks0, 0, nb, map[any]any{}),
			valtbl,
			blkidx,
			map[any]any{},
		)
		unsafe := func() any { if (alLen(tm) == 0) { return map[any]any{} }; return xaAirPwfGcUnsafe(nth(1, pri), blocks0, blkidx, tm) }()
		cands := xaAirOptLicmSinkCleanCands(cands0, alHead(us0), tm, blocks0, nil)
		blocks := func() any { if (cands == nil) { return blocks0 }; return xaAirPwfMemoRun(blocks0, nb, cands, blkidx, valtbl, unsafe) }()
		us := func() any {
			if alEq(blocks, blocks0) {
				return us0
			} else {
				return xaAirOptLicmSinkUses(
					blocks,
					0,
					nb,
					xaAirOptLicmSinkWant(cands, map[any]any{}),
					pm,
					alCons(map[any]any{}, nil),
				)
			}
		}()
		if ((cands == nil) || alTruthy(alTail(us))) {
			return fn
		} else {
			return xaAirOptLicmSinkFinish(
				fn,
				blocks,
				(!(alEq(blocks, blocks0))),
				nb,
				cands,
				alHead(us),
				pri,
				unsafe,
			)
		}
	}
}

// Rewrite stage of xa-air-opt-licm-sink-run over blocks (memo edges already applied, memo-p when that changed
// them) and the use map um: a box read only by unboxing reads is deleted with its reads forwarded to the raw payload
// (xa-air-opt-licm-sink-fwd-plan), then the other boxes are deleted (no read) or moved. The rewrite is kept only when
// every reachable use is still dominated by its definition (xa-air-opt-loop-fn-ok-p, a structural net).
func xaAirOptLicmSinkFinish(fn any, blocks []any, memoP any, nb int64, cands any, um any, pri any, unsafe any) any {
	blkidx := xaAirFnBlkidx(fn)
	xm := xaAirOptLicmSinkXmap(cands, blocks, map[any]any{})
	rs := xaAirOptLicmSinkFwd(blocks, 0, nb, xm, nil)
	fp := xaAirOptLicmSinkFwdPlan(
		rs,
		xaAirOptLicmSinkFwdCounts(rs, map[any]any{}),
		um,
		xm,
		[]any{map[any]any{}, map[any]any{}, map[any]any{}},
	)
	rn := xaAirOptBuildRpoNum(nth(1, pri), 0, map[any]any{})
	tg := xaAirOptLicmSinkTargets(
		cands,
		um,
		nth(0, fp),
		nth(2, pri),
		rn,
		blocks,
		blkidx,
		alWrap((nb + 2)),
		unsafe,
		nil,
	)
	pl := xaAirOptLicmSinkPlan(
		tg,
		xaAirOptLicmSinkTmaps(tg, blocks, map[any]any{}, map[any]any{}),
		blocks,
		blkidx,
		nth(2, fp),
		map[any]any{},
	)
	if ((alLen(alHead(pl)) == 0) && (!alTruthy(memoP))) {
		return fn
	} else {
		nfn := xaAirOptRebuildFnBi(
			fn,
			xaAirOptApplySubstBlks(
				xaAirOptLicmSinkApply(blocks, 0, nb, alHead(pl), alTail(pl), nil),
				0,
				nb,
				nth(1, fp),
				nil,
			),
			blkidx,
		)
		if alTruthy(xaAirOptLoopFnOkP(nfn)) {
			return nfn
		} else {
			return fn
		}
	}
}

// Public cold-path `f64` box sinking over one function (see the section header): returns the rewritten function,
// or fn itself when it is not `loop-opt`, has no box triple, or nothing changes.
func xaAirOptLicmSinkFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	st := func() any {
		if ((nb <= 1) ||
			(xaAirFnBlkidx(fn) == nil) ||
			(!(alTruthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")))) ||
			(!(alTruthy(xaAirOptLicmSinkHasBoxP(blocks, 0, nb))))) {
			return nil
		} else {
			return xaAirOptLicmSinkScan(blocks, 0, nb, []any{nil, nil, map[any]any{}})
		}
	}()
	if ((st == nil) ||
		(nth(0, st) == nil) ||
		alTruthy(nth(1, st)) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb))) {
		return fn
	} else {
		return xaAirOptLicmSinkRun(fn, blocks, nb, reverse(nth(0, st)), nth(2, st))
	}
}

// Function record named `fname` in an AIR module, or nil.
func xaAirOptLicmStFindFn(mod any, fname any) any {
	return xaAirRtFindFn(xaAirModFuncs(mod), fname)
}

// True if every instruction in pure header `insts` is a single-dst trap-free scalar op safe to duplicate on entry.
// local
func xaAirOptLHdrPureInstsP(insts any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		ds := xaAirInstDsts(ins)
		if (pairp(ds) &&
			(alTail(ds) == nil) &&
			(alEqual(op, "l.val.bits") ||
				alEqual(op, "l.fix.word") ||
				alEqual(op, "h.const") ||
				alEqual(op, "l.add") ||
				alEqual(op, "l.sub") ||
				alEqual(op, "l.and") ||
				alEqual(op, "l.or") ||
				alEqual(op, "l.xor") ||
				alEqual(op, "l.shl") ||
				alEqual(op, "l.shr") ||
				alEqual(op, "l.sar") ||
				alEqual(op, "l.lt") ||
				alEqual(op, "l.le") ||
				alEqual(op, "l.gt") ||
				alEqual(op, "l.ge") ||
				alEqual(op, "l.eq") ||
				alEqual(op, "l.ne") ||
				alEqual(op, "l.ult") ||
				alEqual(op, "l.ule") ||
				alEqual(op, "l.ugt") ||
				alEqual(op, "l.uge"))) {
			return xaAirOptLHdrPureInstsP(insts, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Clones pure header instructions with fresh SSA dst names and param/def substitution `sm`, returning `(vec . sm)`.
// local
func xaAirOptLHdrCloneInsts(insts any, i any, n any, dpfx any, sm any, acc any) any {
	if (i >= n) {
		return alCons(xaAirListToVec(reverse(acc)), sm)
	} else {
		ins := alVecRef(insts, i)
		d0 := alHead(xaAirInstDsts(ins))
		onm := xaAirVDstName(d0)
		nnm := alCat(dpfx, alStr(i))
		nargs := xaAirOptLFdSubstOps(xaAirInstArgs(ins), sm, nil)
		nins := xaAirMkInst(
			[]any{[]any{nnm, xaAirVParamType(d0)}},
			xaAirInstOp(ins),
			nargs,
			nil,
			xaAirInstSrc(ins),
			xaAirInstAttrs(ins),
		)
		return xaAirOptLHdrCloneInsts(
			insts,
			alWrap((i + 1)),
			n,
			dpfx,
			alPut(sm, onm, []any{alSym("var"), nnm}),
			alCons(nins, acc),
		)
	}
}

// Checks if block `b-body` (with 0 params) ends with a Tier-1 sandbox guard `(tc.load sandbox == 2) -> trap`
// preceded only by pure trap-free scalar ops (`xa-air-opt-l-hdr-pure-insts-p`).
// local
func xaAirOptLHdrSbBodyP(blocks any, blkidx any, bBody any) any {
	if ((bBody == nil) || (bBody <= 0)) {
		return nil
	} else {
		blk := alVecRef(blocks, bBody)
		insts := xaAirBlkInsts(blk)
		ni := alLen(insts)
		term := xaAirBlkTerm(blk)
		if ((!(xaAirBlkParams(blk) == nil)) ||
			(ni < 2) ||
			(ni > 8) ||
			(term == nil) ||
			(!(alEqual(alStr(xaAirTermOp(term)), "br"))) ||
			(!(alTruthy(xaAirOptLHdrPureInstsP(insts, 0, alWrap((ni - 2))))))) {
			return nil
		} else {
			i0 := alVecRef(insts, alWrap((ni - 2)))
			i1 := alVecRef(insts, alWrap((ni - 1)))
			d0s := xaAirInstDsts(i0)
			d1s := xaAirInstDsts(i1)
			vsb := func() any { if (pairp(d0s) && (alTail(d0s) == nil)) { return xaAirVDstName(alHead(d0s)) }; return nil }()
			veq := func() any { if (pairp(d1s) && (alTail(d1s) == nil)) { return xaAirVDstName(alHead(d1s)) }; return nil }()
			ta := xaAirTermArgs(term)
			c0 := nth(0, ta)
			bt := nth(1, ta)
			bf := nth(2, ta)
			return alAnd(
				(!(vsb == nil)),
				func() any {
					return alAnd(
						(!(veq == nil)),
						func() any {
							return alAnd(
								xaAirOptLSbposTcSbP(alStr(xaAirInstOp(i0)), xaAirInstArgs(i0), xaAirInstAttrs(i0)),
								func() any {
									return alAnd(
										alEqual(alStr(xaAirInstOp(i1)), "l.eq"),
										func() any {
											return alAnd(
												alEqual(xaAirOptLSbposVarImm(xaAirInstArgs(i1), 2), vsb),
												func() any {
													return alAnd(
														alEq(xaAirVOpTag(c0), alSym("var")),
														func() any {
															return alAnd(
																alEqual(xaAirVOpArg1(c0), veq),
																func() any {
																	return alAnd(
																		alEq(xaAirVOpTag(bt), alSym("blk-ref")),
																		func() any {
																			return alAnd(
																				alEq(xaAirVOpTag(bf), alSym("blk-ref")),
																				func() any {
																					return xaAirOptLSbposIsSbtrapBlkP(blocks, alGet(blkidx, xaAirVOpArg1(bt)))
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
	}
}

// True if `b-exit` is a 0-inst 0-param `(ret v)` block safe to clone onto the peeled 0-trip exit edge.
// local
func xaAirOptLHdrSimpleRetP(blocks any, bExit any) any {
	if ((bExit == nil) || (bExit <= 0)) {
		return nil
	} else {
		blk := alVecRef(blocks, bExit)
		tm := xaAirBlkTerm(blk)
		return ((xaAirBlkParams(blk) == nil) &&
			(alLen(xaAirBlkInsts(blk)) == 0) &&
			(!(tm == nil)) &&
			alEqual(alStr(xaAirTermOp(tm)), "ret") &&
			(xaListLen(xaAirTermArgs(tm)) == 1))
	}
}

// W13B: 0-trip-safe 1-hop counted-loop sandbox peeling: when pure loop header `B_hdr` has mixed `sb=nil`/`sb=t`
// preds and branches to a 0-inst `ret` exit vs a sandbox-checked loop body, peel `B_pre_hdr -> (ret | B_pre_sb -> B_hdr)`.
func xaAirOptLSbposTrySplitHdr(rpo any, blocks any, preds any, inM any, outM any, blkidx any, info any, nb any) any {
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
			return xaAirOptLSbposTrySplitHdr(alTail(rpo), blocks, preds, inM, outM, blkidx, info, nb)
		} else {
			blk := alVecRef(blocks, b)
			bn := xaAirBlkName(blk)
			insts := xaAirBlkInsts(blk)
			ni := alLen(insts)
			term := xaAirBlkTerm(blk)
			hnm := alCat("__sbhdr_", alStr(nb))
			pnm := alCat("__sbpre_", alStr(nb))
			tnm := alCat("__sbtrp_", alStr(nb))
			enm := alCat("__sbex_", alStr(nb))
			hpfx := alCat("__sbh_", alStr(nb), "_")
			ppfx := alCat("__sbp_", alStr(nb), "_")
			dpfx := alCat("__sbd_", alStr(nb), "_")
			vsb := alCat("__sbv_", alStr(nb))
			veq := alCat("__sbe_", alStr(nb))
			if ((ni > 8) ||
				(term == nil) ||
				(!(alEqual(alStr(xaAirTermOp(term)), "br"))) ||
				alHas(blkidx, hnm) ||
				alHas(blkidx, pnm) ||
				alHas(blkidx, tnm) ||
				alHas(blkidx, enm) ||
				alTruthy(xaAirOptLSbposSsaClashP(blocks, 0, nb, hpfx, alLen(hpfx), vsb, veq)) ||
				alTruthy(xaAirOptLSbposSsaClashP(blocks, 0, nb, ppfx, alLen(ppfx), vsb, veq)) ||
				alTruthy(xaAirOptLSbposSsaClashP(blocks, 0, nb, dpfx, alLen(dpfx), vsb, veq)) ||
				(!(alTruthy(xaAirOptLHdrPureInstsP(insts, 0, ni)))) ||
				(xaAirOptLSbposPredSbMix(ps, b, blocks, outM, blkidx, info, nil, nil) == nil)) {
				return xaAirOptLSbposTrySplitHdr(alTail(rpo), blocks, preds, inM, outM, blkidx, info, nb)
			} else {
				ta := xaAirTermArgs(term)
				cOp := nth(0, ta)
				btOp := nth(1, ta)
				bfOp := nth(2, ta)
				bt := func() any { if alEq(xaAirVOpTag(btOp), alSym("blk-ref")) { return alGet(blkidx, xaAirVOpArg1(btOp)) }; return nil }()
				bf := func() any { if alEq(xaAirVOpTag(bfOp), alSym("blk-ref")) { return alGet(blkidx, xaAirVOpArg1(bfOp)) }; return nil }()
				bodyT := alAnd(
					(!(alEqual(bt, b))),
					func() any {
						return alAnd(
							(!(alEqual(bf, b))),
							func() any {
								return alAnd(
									(!(alEqual(bt, bf))),
									func() any {
										return alAnd(
											(xaAirVOpArg2(btOp) == nil),
											func() any {
												return alAnd(
													(xaAirVOpArg2(bfOp) == nil),
													func() any {
														return alAnd(
															xaAirOptLHdrSbBodyP(blocks, blkidx, bt),
															func() any {
																return xaAirOptLHdrSimpleRetP(blocks, bf)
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
				bodyF := alAnd(
					(!alTruthy(bodyT)),
					func() any {
						return alAnd(
							(!(alEqual(bt, b))),
							func() any {
								return alAnd(
									(!(alEqual(bf, b))),
									func() any {
										return alAnd(
											(!(alEqual(bt, bf))),
											func() any {
												return alAnd(
													(xaAirVOpArg2(btOp) == nil),
													func() any {
														return alAnd(
															(xaAirVOpArg2(bfOp) == nil),
															func() any {
																return alAnd(
																	xaAirOptLHdrSbBodyP(blocks, blkidx, bf),
																	func() any {
																		return xaAirOptLHdrSimpleRetP(blocks, bt)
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
				if (!(alTruthy(bodyT) || alTruthy(bodyF))) {
					return xaAirOptLSbposTrySplitHdr(alTail(rpo), blocks, preds, inM, outM, blkidx, info, nb)
				} else {
					bEx := func() any { if alTruthy(bodyT) { return bf }; return bt }()
					bps := xaAirBlkParams(blk)
					hp := xaAirOptLSbposMkPreParams(bps, hpfx, 0, nil, nil)
					pp := xaAirOptLSbposMkPreParams(bps, ppfx, 0, nil, nil)
					sm0 := xaAirR2jBindParams(bps, alTail(hp), map[any]any{})
					cl := xaAirOptLHdrCloneInsts(insts, 0, ni, dpfx, sm0, nil)
					cPre := xaAirOptSubstOp(cOp, alTail(cl))
					exTm := xaAirBlkTerm(alVecRef(blocks, bEx))
					exRet := xaAirOptSubstOp(alHead(xaAirTermArgs(exTm)), alTail(cl))
					refSb := []any{alSym("blk-ref"), pnm, alTail(hp)}
					refEx := []any{alSym("blk-ref"), enm, nil}
					bPhdr := xaAirMkBlk(
						nb,
						hnm,
						alHead(hp),
						alHead(cl),
						xaAirMkTerm(
							"br",
							[]any{
								cPre,
								func() any { if alTruthy(bodyT) { return refSb }; return refEx }(),
								func() any { if alTruthy(bodyT) { return refEx }; return refSb }(),
							},
							nil,
							nil,
						),
						nil,
					)
					bPsb := xaAirMkBlk(
						alWrap((nb + 1)),
						pnm,
						alHead(pp),
						xaAirListToVec(
							[]any{
								xaAirMkInst(
									[]any{[]any{vsb, "i64"}},
									"l.tc.load",
									[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
									nil,
									nil,
									nil,
								),
								xaAirMkInst(
									[]any{[]any{veq, "b1"}},
									"l.eq",
									[]any{[]any{alSym("var"), vsb}, []any{alSym("imm-i"), 2}},
									nil,
									nil,
									nil,
								),
							},
						),
						xaAirMkTerm(
							"br",
							[]any{
								[]any{alSym("var"), veq},
								[]any{alSym("blk-ref"), tnm, nil},
								[]any{alSym("blk-ref"), bn, alTail(pp)},
							},
							nil,
							nil,
						),
						nil,
					)
					bTrp := xaAirMkBlk(
						alWrap((nb + 2)),
						tnm,
						nil,
						xaAirListToVec(nil),
						xaAirMkTerm("trap", []any{[]any{alSym("imm-sym"), "cap"}}, nil, nil),
						[]any{"cold"},
					)
					bPex := xaAirMkBlk(
						alWrap((nb + 3)),
						enm,
						nil,
						xaAirListToVec(nil),
						xaAirMkTerm("ret", []any{exRet}, xaAirTermSrc(exTm), xaAirTermAttrs(exTm)),
						nil,
					)
					bm0 := xaAirOptLSbposRedirPreds(ps, b, hnm, blocks, outM, blkidx, info, map[any]any{})
					merged := xaAirOptHMergeBlks(blocks, 0, nb, bm0, nil)
					return xaAirOptLAppendBlks(merged, 0, nb, []any{bPhdr, bPsb, bTrp, bPex}, nil)
				}
			}
		}
	}
}

// Return `(idx . ln)` when variable `cn` is defined as `(l.ult (var idx) (var ln))`, else nil.
// local
func xaAirNiUltPair(cn any, valtbl any, blocks any) any {
	site := xaAirOptLicmSite(cn, valtbl, blocks)
	if ((site == nil) || (nth(1, site) == nil)) {
		return nil
	} else {
		ins := nth(1, site)
		as := xaAirInstArgs(ins)
		if (alEqual(alStr(xaAirInstOp(ins)), "l.ult") &&
			pairp(as) &&
			pairp(alTail(as)) &&
			(alTail(alTail(as)) == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
			return alCons(xaAirVOpArg1(nth(0, as)), xaAirVOpArg1(nth(1, as)))
		} else {
			return nil
		}
	}
}

// True when `v` is defined in `blk` as `(l.add (var a) (var b))` (either order).
// local
func xaAirNiDefAddInP(v any, a any, b any, blk any) any {
	insts := xaAirBlkInsts(blk)
	n := alLen(insts)
	return xaAirNiDefAddLoop(insts, 0, n, v, a, b)
}

// local
func xaAirNiDefAddLoop(insts []any, i int64, n int64, v any, a any, b any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		if (pairp(ds) &&
			(alTail(ds) == nil) &&
			alEqual(xaAirVDstName(alHead(ds)), v) &&
			alEqual(alStr(xaAirInstOp(ins)), "l.add") &&
			pairp(as) &&
			pairp(alTail(as)) &&
			(alTail(alTail(as)) == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alTruthy(func() any {
				x := xaAirVOpArg1(nth(0, as))
				y := xaAirVOpArg1(nth(1, as))
				return ((alEqual(x, a) && alEqual(y, b)) || (alEqual(x, b) && alEqual(y, a)))
			}())) {
			return true
		} else {
			return xaAirNiDefAddLoop(insts, alWrap((i + 1)), n, v, a, b)
		}
	}
}

// True when block `p1` contains ONLY `idx2 = l.add idx ln` and `c1 = l.ult idx2 ln` (zero side effects)
// and ends with `br c1 (jnm idx2) oob` (`oob != jnm`).
// local
func xaAirNiNegStepP(p1 any, idx any, ln any, jnm any, valtbl any, blocks any) any {
	tm := xaAirBlkTerm(p1)
	insts := xaAirBlkInsts(p1)
	if ((tm == nil) || (!(alEqual(alStr(xaAirTermOp(tm)), "br"))) || (!(alLen(insts) == 2))) {
		return nil
	} else {
		as := xaAirTermArgs(tm)
		if ((!pairp(as)) ||
			(!pairp(alTail(as))) ||
			(!pairp(alTail(alTail(as)))) ||
			(!(alEq(xaAirVOpTag(nth(0, as)), alSym("var"))))) {
			return nil
		} else {
			cn := xaAirVOpArg1(nth(0, as))
			up := xaAirNiUltPair(cn, valtbl, blocks)
			tr := nth(1, as)
			fr := nth(2, as)
			ta := func() any { if alEq(xaAirVOpTag(tr), alSym("blk-ref")) { return xaAirVOpArg2(tr) }; return nil }()
			i0 := alVecRef(insts, 0)
			i1 := alVecRef(insts, 1)
			d0 := func() any {
				ds := xaAirInstDsts(i0)
				if (pairp(ds) && (alTail(ds) == nil)) {
					return xaAirVDstName(alHead(ds))
				} else {
					return nil
				}
			}()
			d1 := func() any {
				ds := xaAirInstDsts(i1)
				if (pairp(ds) && (alTail(ds) == nil)) {
					return xaAirVDstName(alHead(ds))
				} else {
					return nil
				}
			}()
			return alAnd(
				(!(up == nil)),
				func() any {
					return alAnd(
						alEqual(alTail(up), ln),
						func() any {
							return alAnd(
								alEq(xaAirVOpTag(tr), alSym("blk-ref")),
								func() any {
									return alAnd(
										alEqual(xaAirVOpArg1(tr), jnm),
										func() any {
											return alAnd(
												pairp(ta),
												func() any {
													return alAnd(
														(alTail(ta) == nil),
														func() any {
															return alAnd(
																alEq(xaAirVOpTag(alHead(ta)), alSym("var")),
																func() any {
																	return alAnd(
																		alEqual(xaAirVOpArg1(alHead(ta)), alHead(up)),
																		func() any {
																			return alAnd(
																				alEq(xaAirVOpTag(fr), alSym("blk-ref")),
																				func() any {
																					return alAnd(
																						(!(alEqual(xaAirVOpArg1(fr), jnm))),
																						func() any {
																							return alAnd(
																								((alEqual(d0, alHead(up)) && alEqual(d1, cn)) || (alEqual(d1, alHead(up)) && alEqual(d0, cn))),
																								func() any {
																									return xaAirNiDefAddInP(alHead(up), idx, ln, p1)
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
	}
}

// Check if `(p0, p1)` forms a normalized-index join into `jblk` (`((jidx i64))`); returns `(list idx ln jidx)` or nil.
// local
func xaAirNiTryJoinPair(p0Id any, p1Id any, jblk any, predCnt any, blocks any, blkidx any, valtbl any) any {
	p0 := alVecRef(blocks, p0Id)
	p1 := alVecRef(blocks, p1Id)
	tm0 := xaAirBlkTerm(p0)
	jnm := xaAirBlkName(jblk)
	p1nm := xaAirBlkName(p1)
	if ((tm0 == nil) ||
		(!(alEqual(alStr(xaAirTermOp(tm0)), "br"))) ||
		(!(alEqual(alGet(predCnt, p1Id), 1)))) {
		return nil
	} else {
		as := xaAirTermArgs(tm0)
		if ((!pairp(as)) ||
			(!pairp(alTail(as))) ||
			(!pairp(alTail(alTail(as)))) ||
			(!(alEq(xaAirVOpTag(nth(0, as)), alSym("var"))))) {
			return nil
		} else {
			up := xaAirNiUltPair(xaAirVOpArg1(nth(0, as)), valtbl, blocks)
			tr := nth(1, as)
			fr := nth(2, as)
			ta := func() any { if alEq(xaAirVOpTag(tr), alSym("blk-ref")) { return xaAirVOpArg2(tr) }; return nil }()
			if ((!(up == nil)) &&
				alEq(xaAirVOpTag(tr), alSym("blk-ref")) &&
				alEqual(xaAirVOpArg1(tr), jnm) &&
				pairp(ta) &&
				(alTail(ta) == nil) &&
				alEq(xaAirVOpTag(alHead(ta)), alSym("var")) &&
				alEqual(xaAirVOpArg1(alHead(ta)), alHead(up)) &&
				alEq(xaAirVOpTag(fr), alSym("blk-ref")) &&
				alEqual(xaAirVOpArg1(fr), p1nm) &&
				(xaAirVOpArg2(fr) == nil) &&
				alTruthy(xaAirNiNegStepP(p1, alHead(up), alTail(up), jnm, valtbl, blocks))) {
				return []any{alHead(up), alTail(up), xaAirVDstName(alHead(xaAirBlkParams(jblk)))}
			} else {
				return nil
			}
		}
	}
}

// Scan all blocks for 2-pred normalized-index joins `bid -> (list idx ln jidx)`.
// local
func xaAirNiScanJoins(blocks []any, b int64, nb int64, predsM any, predCnt any, blkidx any, valtbl any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		ps := xaAirBlkParams(blk)
		pr := func() any {
			if (pairp(ps) &&
				(alTail(ps) == nil) &&
				alEqual(alStr(xaAirVParamType(alHead(ps))), "i64") &&
				alEqual(alGet(predCnt, b), 2)) {
				return alGet(predsM, b)
			} else {
				return nil
			}
		}()
		hit := func() any {
			if (pairp(pr) && pairp(alTail(pr)) && (alTail(alTail(pr)) == nil)) {
				h0 := xaAirNiTryJoinPair(nth(0, pr), nth(1, pr), blk, predCnt, blocks, blkidx, valtbl)
				if (!(h0 == nil)) {
					return h0
				} else {
					return xaAirNiTryJoinPair(nth(1, pr), nth(0, pr), blk, predCnt, blocks, blkidx, valtbl)
				}
			} else {
				return nil
			}
		}()
		return xaAirNiScanJoins(
			blocks,
			alWrap((b + 1)),
			nb,
			predsM,
			predCnt,
			blkidx,
			valtbl,
			func() any { if (hit == nil) { return acc }; return alPut(acc, b, hit) }(),
		)
	}
}

// Return `(sar-src)` when `v` is defined as `(l.sar (var x) (i 3))`, else nil.
// local
func xaAirNiSar3Src(v any, valtbl any, blocks any) any {
	site := xaAirOptLicmSite(v, valtbl, blocks)
	if ((site == nil) || (nth(1, site) == nil)) {
		return nil
	} else {
		ins := nth(1, site)
		as := xaAirInstArgs(ins)
		if (alEqual(alStr(xaAirInstOp(ins)), "l.sar") &&
			pairp(as) &&
			pairp(alTail(as)) &&
			(alTail(alTail(as)) == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, as)), 3)) {
			return xaAirVOpArg1(nth(0, as))
		} else {
			return nil
		}
	}
}

// True when `v` of type `T` (`"i32"`) is mathematically guaranteed to fit signed `i32`.
// local
func xaAirNiValFitsP(v any, ty any, valtbl any, blocks any) any {
	site := xaAirOptLicmSite(v, valtbl, blocks)
	if ((site == nil) || (nth(1, site) == nil)) {
		return nil
	} else {
		ins := nth(1, site)
		as := xaAirInstArgs(ins)
		if (!(alEqual(alStr(xaAirInstOp(ins)), "l.trunc") &&
			pairp(as) &&
			pairp(alTail(as)) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")))) {
			return nil
		} else {
			src := xaAirVOpArg1(nth(1, as))
			ss := xaAirOptLicmSite(src, valtbl, blocks)
			sins := func() any { if pairp(ss) { return nth(1, ss) }; return nil }()
			if (sins == nil) {
				return nil
			} else {
				sop := alStr(xaAirInstOp(sins))
				sas := xaAirInstArgs(sins)
				if alEqual(ty, "i32") {
					return alOr(
						alAnd(
							alEqual(sop, "l.sext"),
							func() any {
								return alAnd(
									pairp(sas),
									func() any {
										return alAnd(
											pairp(alTail(sas)),
											func() any {
												return alAnd(
													alEq(xaAirVOpTag(nth(1, sas)), alSym("var")),
													func() any {
														return func() any {
															st := xaAirVValType(xaAirVOpArg1(nth(1, sas)), valtbl)
															return alOr(
																xaAirVTypeIsP(st, "i32"),
																func() any {
																	return alOr(xaAirVTypeIsP(st, "i16"), func() any { return xaAirVTypeIsP(st, "i8") })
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
						),
						func() any {
							return alOr(
								alAnd(
									alEqual(sop, "l.zext"),
									func() any {
										return alAnd(
											pairp(sas),
											func() any {
												return alAnd(
													pairp(alTail(sas)),
													func() any {
														return alAnd(
															alEq(xaAirVOpTag(nth(1, sas)), alSym("var")),
															func() any {
																return func() any {
																	st := xaAirVValType(xaAirVOpArg1(nth(1, sas)), valtbl)
																	return alOr(xaAirVTypeIsP(st, "i16"), func() any { return xaAirVTypeIsP(st, "i8") })
																}()
															},
														)
													},
												)
											},
										)
									},
								),
								func() any {
									return alAnd(
										alEqual(sop, "l.sar"),
										func() any {
											return alAnd(
												pairp(sas),
												func() any {
													return alAnd(
														pairp(alTail(sas)),
														func() any {
															return alAnd(
																alEq(xaAirVOpTag(nth(0, sas)), alSym("var")),
																func() any {
																	return alAnd(
																		alEq(xaAirVOpTag(nth(1, sas)), alSym("imm-i")),
																		func() any {
																			return alAnd(
																				alEqual(xaAirVOpArg1(nth(1, sas)), 3),
																				func() any {
																					return func() any {
																						ms := xaAirOptLicmSite(xaAirVOpArg1(nth(0, sas)), valtbl, blocks)
																						mi := func() any { if pairp(ms) { return nth(1, ms) }; return nil }()
																						return alAnd(
																							(!(mi == nil)),
																							func() any {
																								return alAnd(
																									alEqual(alStr(xaAirInstOp(mi)), "l.and"),
																									func() any {
																										return alAnd(
																											pairp(xaAirInstArgs(mi)),
																											func() any {
																												return alAnd(
																													pairp(alTail(xaAirInstArgs(mi))),
																													func() any {
																														return alAnd(
																															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(mi))), alSym("imm-i")),
																															func() any {
																																return func() any {
																																	m := xaAirVOpArg1(nth(1, xaAirInstArgs(mi)))
																																	return (numberp(m) && (!f64p(m)) && (m >= 0) && (m <= 2147483640))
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
						},
					)
				} else {
					return nil
				}
			}
		}
	}
}

// Canonical source key for a truncated value `v` (used to verify `B_fast` and `ptw_cv` store the exact same value).
// local
func xaAirNiTruncKey(v any, valtbl any, blocks any) any {
	site := xaAirOptLicmSite(v, valtbl, blocks)
	if ((site == nil) || (nth(1, site) == nil)) {
		return alCat("v:", v)
	} else {
		ins := nth(1, site)
		as := xaAirInstArgs(ins)
		if (alEqual(alStr(xaAirInstOp(ins)), "l.trunc") &&
			pairp(as) &&
			pairp(alTail(as)) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
			src := xaAirVOpArg1(nth(1, as))
			s3 := xaAirNiSar3Src(src, valtbl, blocks)
			if (s3 == nil) {
				return alCat("t:", src)
			} else {
				return alCat("s3:", s3)
			}
		} else {
			return alCat("v:", v)
		}
	}
}

// Extract `(base . k)` if `v` is defined by `(l.add (var base) (imm-i k))`, else nil.
// local
func xaAirNiAddk(v any, valtbl any, blocks any) any {
	site := xaAirOptLicmSite(v, valtbl, blocks)
	if ((site == nil) || (nth(1, site) == nil)) {
		return nil
	} else {
		ins := nth(1, site)
		as := xaAirInstArgs(ins)
		if (alEqual(alStr(xaAirInstOp(ins)), "l.add") &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i"))) {
			return alCons(xaAirVOpArg1(nth(0, as)), xaAirVOpArg1(nth(1, as)))
		} else {
			return nil
		}
	}
}

// True when `ci` and `idx` denote the exact same i64 index expression (same var, same `sar3`, or same `l.add base k`).
// local
func xaAirNiSameIdxP(ci any, idx any, valtbl any, blocks any) any {
	return alOr(
		alEqual(ci, idx),
		func() any {
			return alOr(
				func() any {
					s1 := xaAirNiSar3Src(ci, valtbl, blocks)
					s2 := xaAirNiSar3Src(idx, valtbl, blocks)
					return ((!(s1 == nil)) && alEqual(s1, s2))
				}(),
				func() any {
					return func() any {
						a1 := xaAirNiAddk(ci, valtbl, blocks)
						a2 := xaAirNiAddk(idx, valtbl, blocks)
						return ((!(a1 == nil)) && alEqual(a1, a2))
					}()
				},
			)
		},
	)
}

// Inspect `B_fast` for a single pure `l.storex` using `idx` (or `idx = base + k` folded into `disp = disp0 + k*sc`).
// local
func xaAirNiFastStore(blk any, idx any, valtbl any, blocks any) any {
	insts := xaAirBlkInsts(blk)
	ak := xaAirNiAddk(idx, valtbl, blocks)
	return xaAirNiFastStoreLoop(insts, 0, alLen(insts), idx, ak, nil)
}

// local
func xaAirNiFastStoreLoop(insts []any, i int64, n int64, idx any, ak any, found any) any {
	if (i >= n) {
		return found
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if alEqual(op, "l.storex") {
			if ((!(found == nil)) ||
				(!(xaListLen(as) == 6)) ||
				(!(alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")))) ||
				(!(alEq(xaAirVOpTag(nth(1, as)), alSym("var")))) ||
				(!(alEq(xaAirVOpTag(nth(2, as)), alSym("var")))) ||
				(!(alEq(xaAirVOpTag(nth(3, as)), alSym("imm-i")))) ||
				(!(alEq(xaAirVOpTag(nth(4, as)), alSym("imm-i")))) ||
				(!(alEq(xaAirVOpTag(nth(5, as)), alSym("var"))))) {
				return nil
			} else {
				iv := xaAirVOpArg1(nth(2, as))
				sc := xaAirVOpArg1(nth(3, as))
				dp := xaAirVOpArg1(nth(4, as))
				ndp := func() any {
					if alEqual(iv, idx) {
						return dp
					} else if (pairp(ak) && alEqual(iv, alHead(ak)) && numberp(sc) && numberp(dp) && numberp(alTail(ak))) {
						return (dp - (alTail(ak) * sc))
					} else {
						return nil
					}
				}()
				if (ndp == nil) {
					return nil
				} else {
					return xaAirNiFastStoreLoop(
						insts,
						alWrap((i + 1)),
						n,
						idx,
						ak,
						[]any{
							i,
							alStr(xaAirVOpArg1(nth(0, as))),
							xaAirVOpArg1(nth(1, as)),
							sc,
							ndp,
							xaAirVOpArg1(nth(5, as)),
						},
					)
				}
			}
		} else if (alEqual(op, "l.sar") ||
			alEqual(op, "l.trunc") ||
			alEqual(op, "l.and") ||
			alEqual(op, "l.val.bits")) {
			if alTruthy(xaAirW13bFlatOpsHasVarP(as, idx)) {
				return nil
			} else {
				return xaAirNiFastStoreLoop(insts, alWrap((i + 1)), n, idx, ak, found)
			}
		} else {
			return nil
		}
	}
}

// Verify `ptw_st` matches `B_fast`'s `(ty base sc disp val)` store and exact same terminator.
// local
func xaAirNiCheckPtwSt(stBlk any, biNm any, fInfo any, fTerm any, valtbl any, blocks any) any {
	insts := xaAirBlkInsts(stBlk)
	tm := xaAirBlkTerm(stBlk)
	return alAnd(
		(alLen(insts) == 1),
		func() any {
			return alAnd(
				(!(tm == nil)),
				func() any {
					return alAnd(
						(!(fTerm == nil)),
						func() any {
							return alAnd(
								alEqual(alStr(xaAirTermOp(tm)), alStr(xaAirTermOp(fTerm))),
								func() any {
									return alAnd(
										alEqual(xaAirTermArgs(tm), xaAirTermArgs(fTerm)),
										func() any {
											return func() any {
												ins := alVecRef(insts, 0)
												as := xaAirInstArgs(ins)
												return (alEqual(alStr(xaAirInstOp(ins)), "l.storex") &&
													(xaListLen(as) == 6) &&
													alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
													alEqual(alStr(xaAirVOpArg1(nth(0, as))), nth(1, fInfo)) &&
													alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
													alEqual(xaAirVOpArg1(nth(1, as)), nth(2, fInfo)) &&
													alEq(xaAirVOpTag(nth(2, as)), alSym("var")) &&
													alEqual(xaAirVOpArg1(nth(2, as)), biNm) &&
													alEq(xaAirVOpTag(nth(3, as)), alSym("imm-i")) &&
													alEqual(xaAirVOpArg1(nth(3, as)), nth(3, fInfo)) &&
													alEq(xaAirVOpTag(nth(4, as)), alSym("imm-i")) &&
													alEqual(xaAirVOpArg1(nth(4, as)), nth(4, fInfo)) &&
													alEq(xaAirVOpTag(nth(5, as)), alSym("var")) &&
													alEqual(xaAirNiTruncKey(xaAirVOpArg1(nth(5, as)), valtbl, blocks), xaAirNiTruncKey(nth(5, fInfo), valtbl, blocks)))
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
}

// True when every instruction in `blk` is strictly pure (zero memory/call/trap side effects).
// local
func xaAirNiBlkPureP(blk any) any {
	insts := xaAirBlkInsts(blk)
	return xaAirNiBlkPureLoop(insts, 0, alLen(insts))
}

// local
func xaAirNiBlkPureLoop(insts []any, i int64, n int64) any {
	if (i >= n) {
		return true
	} else {
		op := alStr(xaAirInstOp(alVecRef(insts, i)))
		if (alEqual(op, "l.sar") ||
			alEqual(op, "l.ult") ||
			alEqual(op, "l.lt") ||
			alEqual(op, "l.add") ||
			alEqual(op, "l.val.bits") ||
			alEqual(op, "l.trunc") ||
			alEqual(op, "l.sext") ||
			alEqual(op, "l.zext") ||
			alEqual(op, "l.eq")) {
			return xaAirNiBlkPureLoop(insts, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// True when `ng-blk`'s branch condition `cn` is literally `(l.lt (var ci) (i 0))`.
// local
func xaAirNiLt0P(cn any, ci any, valtbl any, blocks any) any {
	site := xaAirOptLicmSite(cn, valtbl, blocks)
	if ((site == nil) || (nth(1, site) == nil)) {
		return nil
	} else {
		ins := nth(1, site)
		as := xaAirInstArgs(ins)
		return (alEqual(alStr(xaAirInstOp(ins)), "l.lt") &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, as)), ci) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, as)), 0))
	}
}

// True when `cv-blk`'s branch condition `cn` is literally `(l.eq sx iv)` where `sx = (l.sext i64 tr)` and
// `tr = (l.trunc i32 iv)` (exact i32 roundtrip range check on the stored value `st-val`).
// local
func xaAirNiI32RokP(cn any, stVal any, valtbl any, blocks any) any {
	site := xaAirOptLicmSite(cn, valtbl, blocks)
	if ((site == nil) || (nth(1, site) == nil)) {
		return nil
	} else {
		ins := nth(1, site)
		as := xaAirInstArgs(ins)
		if (!(alEqual(alStr(xaAirInstOp(ins)), "l.eq") &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")))) {
			return nil
		} else {
			v0 := xaAirVOpArg1(nth(0, as))
			v1 := xaAirVOpArg1(nth(1, as))
			s0 := xaAirOptLicmSite(v0, valtbl, blocks)
			i0 := func() any { if pairp(s0) { return nth(1, s0) }; return nil }()
			s1 := xaAirOptLicmSite(v1, valtbl, blocks)
			i1 := func() any { if pairp(s1) { return nth(1, s1) }; return nil }()
			sxi := func() any {
				if ((!(i0 == nil)) && alEqual(alStr(xaAirInstOp(i0)), "l.sext")) {
					return alCons(i0, v1)
				} else if ((!(i1 == nil)) && alEqual(alStr(xaAirInstOp(i1)), "l.sext")) {
					return alCons(i1, v0)
				} else {
					return nil
				}
			}()
			sxAs := func() any { if (sxi == nil) { return nil }; return xaAirInstArgs(alHead(sxi)) }()
			trNm := func() any { if (pairp(sxAs) && pairp(alTail(sxAs)) && alEq(xaAirVOpTag(nth(1, sxAs)), alSym("var"))) { return xaAirVOpArg1(nth(1, sxAs)) }; return nil }()
			ts := func() any { if (trNm == nil) { return nil }; return xaAirOptLicmSite(trNm, valtbl, blocks) }()
			ti := func() any { if pairp(ts) { return nth(1, ts) }; return nil }()
			tas := func() any { if (ti == nil) { return nil }; return xaAirInstArgs(ti) }()
			return ((!(trNm == nil)) &&
				alEqual(trNm, stVal) &&
				(!(ti == nil)) &&
				alEqual(alStr(xaAirInstOp(ti)), "l.trunc") &&
				(xaListLen(tas) == 2) &&
				alEq(xaAirVOpTag(nth(1, tas)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(1, tas)), alTail(sxi)))
		}
	}
}

// Verify `ptw_neg -> ptw_ng2 -> ptw_cv -> ptw_st` tail matches `B_fast` (shared by 2-hop `B_cold` and direct `ptw_neg`).
// local
func xaAirNiPtwNegTailOkP(ngBlk any, ci any, ln any, cvId0 any, fInfo any, fTerm any, blocks any, blkidx any, valtbl any) any {
	ngTm := xaAirBlkTerm(ngBlk)
	ngAs := func() any { if (ngTm == nil) { return nil }; return xaAirTermArgs(ngTm) }()
	ng2Id := func() any {
		if (alTruthy(xaAirNiBlkPureP(ngBlk)) &&
			(!(ngTm == nil)) &&
			alEqual(alStr(xaAirTermOp(ngTm)), "br") &&
			pairp(ngAs) &&
			pairp(alTail(ngAs)) &&
			alEq(xaAirVOpTag(nth(0, ngAs)), alSym("var")) &&
			alTruthy(xaAirNiLt0P(xaAirVOpArg1(nth(0, ngAs)), ci, valtbl, blocks)) &&
			alEq(xaAirVOpTag(nth(1, ngAs)), alSym("blk-ref"))) {
			return alGet(blkidx, xaAirVOpArg1(nth(1, ngAs)))
		} else {
			return nil
		}
	}()
	ng2Blk := func() any { if (ng2Id == nil) { return nil }; return alVecRef(blocks, ng2Id) }()
	ng2Tm := func() any { if (ng2Blk == nil) { return nil }; return xaAirBlkTerm(ng2Blk) }()
	ng2As := func() any { if (ng2Tm == nil) { return nil }; return xaAirTermArgs(ng2Tm) }()
	cvId := func() any {
		if (!(cvId0 == nil)) {
			return cvId0
		} else if ((!(ng2Tm == nil)) &&
			alEqual(alStr(xaAirTermOp(ng2Tm)), "br") &&
			pairp(ng2As) &&
			pairp(alTail(ng2As)) &&
			alEq(xaAirVOpTag(nth(1, ng2As)), alSym("blk-ref"))) {
			return alGet(blkidx, xaAirVOpArg1(nth(1, ng2As)))
		} else {
			return nil
		}
	}()
	if ((ng2Blk == nil) || (cvId == nil)) {
		return nil
	} else {
		cvBlk := alVecRef(blocks, cvId)
		cvPs := xaAirBlkParams(cvBlk)
		biNm := func() any { if (pairp(cvPs) && (alTail(cvPs) == nil)) { return xaAirVDstName(alHead(cvPs)) }; return nil }()
		cvTm := xaAirBlkTerm(cvBlk)
		cvOp := func() any { if (cvTm == nil) { return "" }; return alStr(xaAirTermOp(cvTm)) }()
		cvAs := func() any { if (cvTm == nil) { return nil }; return xaAirTermArgs(cvTm) }()
		stId := func() any {
			if (alEqual(cvOp, "br") &&
				pairp(cvAs) &&
				pairp(alTail(cvAs)) &&
				alEq(xaAirVOpTag(nth(0, cvAs)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, cvAs)), alSym("blk-ref")) &&
				alTruthy(xaAirNiValFitsP(nth(5, fInfo), nth(1, fInfo), valtbl, blocks))) {
				return alGet(blkidx, xaAirVOpArg1(nth(1, cvAs)))
			} else if (alEqual(cvOp, "jump") && pairp(cvAs) && alEq(xaAirVOpTag(nth(0, cvAs)), alSym("blk-ref"))) {
				return alGet(blkidx, xaAirVOpArg1(nth(0, cvAs)))
			} else {
				return nil
			}
		}()
		stBlk := func() any { if (stId == nil) { return nil }; return alVecRef(blocks, stId) }()
		return alAnd(
			(!(stBlk == nil)),
			func() any {
				return alAnd(
					(!(biNm == nil)),
					func() any {
						return alAnd(
							xaAirNiBlkPureP(cvBlk),
							func() any {
								return alAnd(
									xaAirNiNegStepP(ng2Blk, ci, ln, xaAirBlkName(cvBlk), valtbl, blocks),
									func() any {
										return alAnd(
											xaAirNiCheckPtwSt(stBlk, biNm, fInfo, fTerm, valtbl, blocks),
											func() any {
												return alOr(
													alEqual(cvOp, "jump"),
													func() any {
														return func() any {
															stAs := xaAirInstArgs(alVecRef(xaAirBlkInsts(stBlk), 0))
															return xaAirNiI32RokP(xaAirVOpArg1(nth(0, cvAs)), xaAirVOpArg1(nth(5, stAs)), valtbl, blocks)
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
}

// Verify cold PTW fallback chain (`B_cold -> ptw_neg -> ...` OR direct `ptw_neg -> ...`) is strictly pure & matches `B_fast`.
// local
func xaAirNiPtwColdOkP(cBlk any, idx any, ln any, fInfo any, fTerm any, blocks any, blkidx any, valtbl any) any {
	tm := xaAirBlkTerm(cBlk)
	if ((tm == nil) ||
		(!(alEqual(alStr(xaAirTermOp(tm)), "br"))) ||
		(!alTruthy(xaAirNiBlkPureP(cBlk)))) {
		return nil
	} else {
		as := xaAirTermArgs(tm)
		if ((!pairp(as)) ||
			(!pairp(alTail(as))) ||
			(!pairp(alTail(alTail(as)))) ||
			(!(alEq(xaAirVOpTag(nth(0, as)), alSym("var"))))) {
			return nil
		} else {
			cn := xaAirVOpArg1(nth(0, as))
			up := xaAirNiUltPair(cn, valtbl, blocks)
			if ((!(up == nil)) &&
				alEqual(alTail(up), ln) &&
				alTruthy(xaAirNiSameIdxP(alHead(up), idx, valtbl, blocks)) &&
				alEq(xaAirVOpTag(nth(1, as)), alSym("blk-ref")) &&
				alEq(xaAirVOpTag(nth(2, as)), alSym("blk-ref"))) {
				cvId := alGet(blkidx, xaAirVOpArg1(nth(1, as)))
				ngId := alGet(blkidx, xaAirVOpArg1(nth(2, as)))
				return alAnd(
					(!(cvId == nil)),
					func() any {
						return alAnd(
							(!(ngId == nil)),
							func() any {
								return xaAirNiPtwNegTailOkP(
									alVecRef(blocks, ngId),
									alHead(up),
									ln,
									cvId,
									fInfo,
									fTerm,
									blocks,
									blkidx,
									valtbl,
								)
							},
						)
					},
				)
			} else if alTruthy(xaAirNiLt0P(cn, idx, valtbl, blocks)) {
				return xaAirNiPtwNegTailOkP(cBlk, idx, ln, nil, fInfo, fTerm, blocks, blkidx, valtbl)
			} else {
				return nil
			}
		}
	}
}

// Rewrite index (and canonical `disp`) of `l.storex` at `si` in `blk` to `jidx`.
// local
func xaAirNiRwFastBlk(blk any, si int64, jidx any, disp any) any {
	insts := xaAirBlkInsts(blk)
	ins := alVecRef(insts, si)
	as := xaAirInstArgs(ins)
	nas := []any{
		nth(0, as),
		nth(1, as),
		[]any{alSym("var"), jidx},
		nth(3, as),
		[]any{alSym("imm-i"), disp},
		nth(5, as),
	}
	nins := xaAirMkInst(nil, "l.storex", nas, xaAirInstFacts(ins), xaAirInstSrc(ins), xaAirInstAttrs(ins))
	ninsts := xaAirListToVec(xaAirNiVecSetList(insts, 0, alLen(insts), si, nins, nil))
	return xaAirMkBlk(
		xaAirBlkId(blk),
		xaAirBlkName(blk),
		xaAirBlkParams(blk),
		ninsts,
		xaAirBlkTerm(blk),
		xaAirBlkAttrs(blk),
	)
}

// local
func xaAirNiVecSetList(v []any, i int64, n int64, si int64, nv any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirNiVecSetList(
			v,
			alWrap((i + 1)),
			n,
			si,
			nv,
			alCons(func() any { if (i == si) { return nv }; return alVecRef(v, i) }(), acc),
		)
	}
}

// RPO dominator walk rewriting dominated `*-vec-ref` diamonds and `*-vec-set` fast+ptw_neg pairs.
// local
func xaAirNiRpo(rpo any, blocks any, blkidx any, predCnt any, idom any, valtbl any, joinM any, envM any, edits any) any {
	if (rpo == nil) {
		return edits
	} else {
		b := alHead(rpo)
		blk := func() any { if alHas(edits, b) { return alGet(edits, b) }; return alVecRef(blocks, b) }()
		id := func() any { if (b > 0) { return alGet(idom, b) }; return nil }()
		env0 := func() any {
			if (id == nil) {
				return map[any]any{}
			} else {
				ev := alGet(envM, id)
				if (ev == nil) {
					return map[any]any{}
				} else {
					return ev
				}
			}
		}()
		jh := alGet(joinM, b)
		env := func() any { if (jh == nil) { return env0 }; return alPut(env0, alCat(alStr(alLen(nth(0, jh))), ":", nth(0, jh), ":", nth(1, jh)), nth(2, jh)) }()
		tm := xaAirBlkTerm(blk)
		nedits := func() any {
			if ((alLen(env) == 0) || (tm == nil) || (!(alEqual(alStr(xaAirTermOp(tm)), "br")))) {
				return edits
			} else {
				as := xaAirTermArgs(tm)
				if ((!pairp(as)) ||
					(!pairp(alTail(as))) ||
					(!pairp(alTail(alTail(as)))) ||
					(!(alEq(xaAirVOpTag(nth(0, as)), alSym("var"))))) {
					return edits
				} else {
					up := xaAirNiUltPair(xaAirVOpArg1(nth(0, as)), valtbl, blocks)
					jidx := func() any { if (up == nil) { return nil }; return alGet(env, alCat(alStr(alLen(alHead(up))), ":", alHead(up), ":", alTail(up))) }()
					tr := nth(1, as)
					fr := nth(2, as)
					if (jidx == nil) {
						return edits
					} else if (alEq(xaAirVOpTag(tr), alSym("blk-ref")) &&
						alEq(xaAirVOpTag(fr), alSym("blk-ref")) &&
						(xaAirVOpArg2(fr) == nil) &&
						alTruthy(func() any {
							ta := xaAirVOpArg2(tr)
							fid := alGet(blkidx, xaAirVOpArg1(fr))
							return alAnd(
								pairp(ta),
								func() any {
									return alAnd(
										(alTail(ta) == nil),
										func() any {
											return alAnd(
												alEq(xaAirVOpTag(alHead(ta)), alSym("var")),
												func() any {
													return alAnd(
														alEqual(xaAirVOpArg1(alHead(ta)), alHead(up)),
														func() any {
															return alAnd(
																(!(fid == nil)),
																func() any {
																	return alAnd(
																		alEqual(alGet(predCnt, fid), 1),
																		func() any {
																			return xaAirNiNegStepP(alVecRef(blocks, fid), alHead(up), alTail(up), xaAirVOpArg1(tr), valtbl, blocks)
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
						}())) {
						nt := xaAirMkTerm(
							"jump",
							[]any{[]any{alSym("blk-ref"), xaAirVOpArg1(tr), []any{[]any{alSym("var"), jidx}}}},
							xaAirTermSrc(tm),
							xaAirTermAttrs(tm),
						)
						return alPut(edits, b, xaAirMkBlk(
							b,
							xaAirBlkName(blk),
							xaAirBlkParams(blk),
							xaAirBlkInsts(blk),
							nt,
							xaAirBlkAttrs(blk),
						))
					} else if (alEq(xaAirVOpTag(tr), alSym("blk-ref")) &&
						(xaAirVOpArg2(tr) == nil) &&
						alEq(xaAirVOpTag(fr), alSym("blk-ref")) &&
						(xaAirVOpArg2(fr) == nil)) {
						tid := alGet(blkidx, xaAirVOpArg1(tr))
						fid := alGet(blkidx, xaAirVOpArg1(fr))
						fblk := func() any { if ((!(tid == nil)) && alEqual(alGet(predCnt, tid), 1) && (!(alHas(edits, tid)))) { return alVecRef(blocks, tid) }; return nil }()
						cblk := func() any { if ((!(fid == nil)) && alEqual(alGet(predCnt, fid), 1)) { return alVecRef(blocks, fid) }; return nil }()
						finfo := func() any { if ((!(fblk == nil)) && (!(cblk == nil))) { return xaAirNiFastStore(fblk, alHead(up), valtbl, blocks) }; return nil }()
						if ((!(finfo == nil)) &&
							alTruthy(xaAirNiPtwColdOkP(
								cblk,
								alHead(up),
								alTail(up),
								finfo,
								xaAirBlkTerm(fblk),
								blocks,
								blkidx,
								valtbl,
							))) {
							nt := xaAirMkTerm(
								"jump",
								[]any{[]any{alSym("blk-ref"), xaAirVOpArg1(tr), nil}},
								xaAirTermSrc(tm),
								xaAirTermAttrs(tm),
							)
							return alPut(alPut(edits, tid, xaAirNiRwFastBlk(fblk, nth(0, finfo), jidx, nth(4, finfo))), b, xaAirMkBlk(
								b,
								xaAirBlkName(blk),
								xaAirBlkParams(blk),
								xaAirBlkInsts(blk),
								nt,
								xaAirBlkAttrs(blk),
							))
						} else {
							return edits
						}
					} else {
						return edits
					}
				}
			}
		}()
		return xaAirNiRpo(
			alTail(rpo),
			blocks,
			blkidx,
			predCnt,
			idom,
			valtbl,
			joinM,
			alPut(envM, b, env),
			nedits,
		)
	}
}

// Public entry: Normalized-index domination over `-O2` functions.
// O(nb) terminator-only pre-check for `l-norm-idx-fn`: exact necessary shape of `xa-air-ni-try-join-pair`/`neg-step-p`:
// `p0` ends `(br (var _) (jnm (var _)) (p1nm))` where `jnm` has 1 `i64` param and `p1nm` has 2 insts ending `(br _ (jnm _) _)`.
// local
func xaAirNiHasCandBrP(blocks []any, b int64, nb int64, blkidx any) bool {
	if (b >= nb) {
		return nil
	} else {
		tm := xaAirBlkTerm(alVecRef(blocks, b))
		ok := alAnd(
			(!(tm == nil)),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirTermOp(tm)), "br"),
					func() any {
						return func() any {
							as := xaAirTermArgs(tm)
							return alAnd(
								pairp(as),
								func() any {
									return alAnd(
										pairp(alTail(as)),
										func() any {
											return alAnd(
												pairp(alTail(alTail(as))),
												func() any {
													return alAnd(
														alEq(xaAirVOpTag(nth(0, as)), alSym("var")),
														func() any {
															return func() any {
																tr := nth(1, as)
																fr := nth(2, as)
																return alAnd(
																	alEq(xaAirVOpTag(tr), alSym("blk-ref")),
																	func() any {
																		return alAnd(
																			alEq(xaAirVOpTag(fr), alSym("blk-ref")),
																			func() any {
																				return func() any {
																					ta := xaAirVOpArg2(tr)
																					fa := xaAirVOpArg2(fr)
																					return alAnd(
																						pairp(ta),
																						func() any {
																							return alAnd(
																								(alTail(ta) == nil),
																								func() any {
																									return alAnd(
																										alEq(xaAirVOpTag(alHead(ta)), alSym("var")),
																										func() any {
																											return alAnd(
																												(fa == nil),
																												func() any {
																													return func() any {
																														jnm := xaAirVOpArg1(tr)
																														jid := alGet(blkidx, jnm)
																														p1id := alGet(blkidx, xaAirVOpArg1(fr))
																														return alAnd(
																															(!(jid == nil)),
																															func() any {
																																return alAnd(
																																	(!(p1id == nil)),
																																	func() any {
																																		return func() any {
																																			jps := xaAirBlkParams(alVecRef(blocks, jid))
																																			p1b := alVecRef(blocks, p1id)
																																			tm1 := xaAirBlkTerm(p1b)
																																			as1 := func() any { if (tm1 == nil) { return nil }; return xaAirTermArgs(tm1) }()
																																			return (pairp(jps) &&
																																				(alTail(jps) == nil) &&
																																				alEqual(alStr(xaAirVParamType(alHead(jps))), "i64") &&
																																				(alLen(xaAirBlkInsts(p1b)) == 2) &&
																																				(!(tm1 == nil)) &&
																																				alEqual(alStr(xaAirTermOp(tm1)), "br") &&
																																				pairp(as1) &&
																																				pairp(alTail(as1)) &&
																																				alEq(xaAirVOpTag(nth(1, as1)), alSym("blk-ref")) &&
																																				alEqual(xaAirVOpArg1(nth(1, as1)), jnm))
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
						}()
					},
				)
			},
		)
		if alTruthy(ok) {
			return true
		} else {
			return xaAirNiHasCandBrP(blocks, alWrap((b + 1)), nb, blkidx)
		}
	}
}

// Fast CFG + constant-branch cleanup between rounds of multi-round passes (`r3wg`, `r5ua`):
// runs `l-sr` -> `jump-thread` -> `simp-cfg` -> `sc-sr-cascade` -> `prune-unreachable` -> `!map` `dce` -> `coalesce`,
// deferring heavy `kb`/`kd`/`dom-prop`/`gvn` to one final `xa-air-opt-l-fn-core` after the round loop converges.
func xaAirOptLFnFastCfg(fn any) any {
	blocks0 := xaAirFnBlocks(fn)
	valtbl0 := xaAirFnValtbl(fn)
	blkidx0 := xaAirFnBlkidx(fn)
	nb := alLen(blocks0)
	hasHnd := func() any { if (nb <= 1) { return nil }; return xaAirOptHasHandlerP(blocks0, 0, nb) }()
	wasmP := xaAirOptWasmDivP(fn)
	sr := xaAirOptLSrWithRpoOptTgt(blocks0, valtbl0, blkidx0, hasHnd, wasmP)
	srBlks := nth(0, sr)
	srChg := nth(1, sr)
	srRr := nth(2, sr)
	hasHcase := nth(3, sr)
	tr := func() any { if (nb <= 1) { return alCons(srBlks, nil) }; return xaAirOptLJumpThreadCoreOpt(srBlks, hasHcase) }()
	rr0 := func() any { if (alTruthy(alTail(tr)) || alTruthy(hasHcase)) { return nil }; return srRr }()
	sc0 := func() any {
		if (nb <= 1) {
			return []any{
				alHead(tr),
				blkidx0,
				nil,
				func() any { if (nb == 1) { return alCons([]any{0}, alPut(map[any]any{}, 0, 0)) }; return nil }(),
			}
		} else {
			return xaAirOptLSimpCfgCore(
				alHead(tr),
				blocks0,
				blkidx0,
				valtbl0,
				rr0,
				alOr(hasHnd, func() any { return hasHcase }),
				hasHcase,
			)
		}
	}()
	o2P := xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt")
	sc := func() any {
		if (alTruthy(o2P) && alTruthy(nth(2, sc0)) && (alLen(nth(0, sc0)) > 1)) {
			return xaAirOptLScSrCascadeTgt(
				nth(0, sc0),
				nth(1, sc0),
				valtbl0,
				nth(3, sc0),
				hasHnd,
				hasHcase,
				true,
				6,
				wasmP,
			)
		} else {
			return sc0
		}
	}()
	scBlks := nth(0, sc)
	scBlkidx := nth(1, sc)
	scChg := nth(2, sc)
	pr := xaAirOptPruneUnreachableWithRpo(scBlks, scBlkidx, nil)
	dr := xaAirOptDceAfterPrune(pr, alOr(hasHnd, func() any { return hasHcase }))
	cr := xaAirOptLCoalesceBlks(alHead(dr), 0, alLen(alHead(dr)), nil, nil)
	if (alTruthy(srChg) ||
		alTruthy(alTail(tr)) ||
		alTruthy(scChg) ||
		alTruthy(nth(2, pr)) ||
		alTruthy(alTail(dr)) ||
		alTruthy(alTail(cr))) {
		return xaAirOptRebuildFnBi(fn, alHead(cr), nth(1, pr))
	} else {
		return fn
	}
}

// Lightweight cleanup for `r3wg-once` inter-round CFG+GVN folding (`dom-prop` + `sr` + `jt` + `simp-cfg` + `gvn` +
// `fuse-diamonds` + `prune` + `!map` `dce` + `post-dce-cascade` + `coalesce`), skipping `kb-f64`/`kb`/`kd`/`sb-pos`/2nd `dom-prop`.
func xaAirOptLFnCoreLight(fn0 any) any {
	fn := xaAirOptLDomPropFn(fn0)
	blocks0 := xaAirFnBlocks(fn)
	valtbl0 := xaAirFnValtbl(fn)
	blkidx0 := xaAirFnBlkidx(fn)
	nb := alLen(blocks0)
	hasHnd := func() any { if (nb <= 1) { return nil }; return xaAirOptHasHandlerP(blocks0, 0, nb) }()
	wasmP := xaAirOptWasmDivP(fn)
	sr := xaAirOptLSrWithRpoOptTgt(blocks0, valtbl0, blkidx0, hasHnd, wasmP)
	srBlks := nth(0, sr)
	srChg := nth(1, sr)
	srRr := nth(2, sr)
	hasHcase := nth(3, sr)
	tr := func() any { if (nb <= 1) { return alCons(srBlks, nil) }; return xaAirOptLJumpThreadCoreOpt(srBlks, hasHcase) }()
	rr0 := func() any { if (alTruthy(alTail(tr)) || alTruthy(hasHcase)) { return nil }; return srRr }()
	sc0 := func() any {
		if (nb <= 1) {
			return []any{
				alHead(tr),
				blkidx0,
				nil,
				func() any { if (nb == 1) { return alCons([]any{0}, alPut(map[any]any{}, 0, 0)) }; return nil }(),
			}
		} else {
			return xaAirOptLSimpCfgCore(
				alHead(tr),
				blocks0,
				blkidx0,
				valtbl0,
				rr0,
				alOr(hasHnd, func() any { return hasHcase }),
				hasHcase,
			)
		}
	}()
	o2P := xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt")
	sc := func() any {
		if (alTruthy(o2P) && alTruthy(nth(2, sc0)) && (alLen(nth(0, sc0)) > 1)) {
			return xaAirOptLScSrCascadeTgt(
				nth(0, sc0),
				nth(1, sc0),
				valtbl0,
				nth(3, sc0),
				hasHnd,
				hasHcase,
				true,
				6,
				wasmP,
			)
		} else {
			return sc0
		}
	}()
	scBlks := nth(0, sc)
	scBlkidx := nth(1, sc)
	scChg := nth(2, sc)
	valtbl3 := func() any {
		if alEq(sc, sc0) {
			return valtbl0
		} else {
			vr3 := xaAirOptRebuildVtLoop(scBlks, 0, alLen(scBlks), map[any]any{}, nil, 0)
			if (vr3 == nil) {
				return valtbl0
			} else {
				return nth(0, vr3)
			}
		}
	}()
	gv := xaAirOptGvnJtV(scBlks, scBlkidx, nth(3, sc), nil, valtbl3, hasHnd, hasHcase, o2P)
	tr1 := func() any { if alTruthy(nth(2, gv)) { return xaAirOptLJumpThreadCoreOpt(alHead(gv), hasHcase) }; return alCons(alHead(gv), nil) }()
	fd := xaAirOptLFuseDiamondsCore(alHead(tr1), scBlkidx, hasHnd, hasHcase)
	pr := xaAirOptPruneUnreachableWithRpo(
		alHead(fd),
		scBlkidx,
		func() any { if (alTruthy(alTail(tr1)) || alTruthy(alTail(fd))) { return nil }; return nth(3, gv) }(),
	)
	dr := xaAirOptDceAfterPrune(pr, alOr(hasHnd, func() any { return hasHcase }))
	pc := func() any {
		if (alTruthy(o2P) &&
			alTruthy(nth(2, gv)) &&
			alTruthy(alTail(dr)) &&
			alTruthy(xaAirOptLCanCascadeP(alHead(dr), 1, alLen(alHead(dr))))) {
			return xaAirOptLPostDceCascade(alHead(dr), nth(1, pr), nil, hasHnd, hasHcase, 2)
		} else {
			return []any{alHead(dr), nth(1, pr), nil}
		}
	}()
	cr := xaAirOptLCoalesceBlks(nth(0, pc), 0, alLen(nth(0, pc)), nil, nil)
	if (alTruthy(srChg) ||
		alTruthy(alTail(tr)) ||
		alTruthy(scChg) ||
		alTruthy(nth(1, gv)) ||
		alTruthy(alTail(tr1)) ||
		alTruthy(alTail(fd)) ||
		alTruthy(nth(2, pr)) ||
		alTruthy(alTail(dr)) ||
		alTruthy(nth(2, pc)) ||
		alTruthy(alTail(cr))) {
		return xaAirOptRebuildFnBi(fn, alHead(cr), nth(1, pc))
	} else {
		return fn
	}
}

// Collect all candidate `(list k bstr off)` from non-ret `(l.store i32 bstr off _)` ONCE per function for `r17sp`.
// local
func xaAirR17spAllStIv(iv []any, i int64, n int64, doneM any, seen any, acc any) any {
	if (i >= n) {
		return alCons(seen, acc)
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if (alEqual(op, "l.store") &&
			(xaListLen(as) == 4) &&
			(xaAirInstAttrs(ins) == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, as))), "i32") &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2, as))))) {
			bstr := xaAirVOpArg1(nth(1, as))
			off := xaAirVOpArg1(nth(2, as))
			k := alCat(bstr, alCat(":", alStr(off)))
			if (alHas(doneM, k) || alHas(seen, k)) {
				return xaAirR17spAllStIv(iv, alWrap((i + 1)), n, doneM, seen, acc)
			} else {
				return xaAirR17spAllStIv(
					iv,
					alWrap((i + 1)),
					n,
					doneM,
					alPut(seen, k, true),
					alCons([]any{k, bstr, off}, acc),
				)
			}
		} else {
			return xaAirR17spAllStIv(iv, alWrap((i + 1)), n, doneM, seen, acc)
		}
	}
}

func xaAirR17spAllStBlks(blks []any, b int64, nb int64, doneM any, seen any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blks, b)
		tm := xaAirBlkTerm(blk)
		isRet := ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "ret"))
		if alTruthy(isRet) {
			return xaAirR17spAllStBlks(blks, alWrap((b + 1)), nb, doneM, seen, acc)
		} else {
			iv := xaAirBlkInsts(blk)
			r := xaAirR17spAllStIv(iv, 0, alLen(iv), doneM, seen, acc)
			return xaAirR17spAllStBlks(blks, alWrap((b + 1)), nb, doneM, alHead(r), alTail(r))
		}
	}
}

// Fast O(nb) pre-check for `r18lp`/`r18al`: true when every `ret` returns a single `var`, every `tailcall`/`tailcall.u`
// calls `self-nm` or a member of `lp-m` with a `var` arg1, and no `tailcall.ind`/`tailcall.rt` exists.
func xaAirR18RetTermsOkP(blocks []any, b int64, nb int64, selfNm string, lpM any) bool {
	if (b >= nb) {
		return true
	} else {
		tm := xaAirBlkTerm(alVecRef(blocks, b))
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		if alEqual(top, "ret") {
			as := xaAirTermArgs(tm)
			if (pairp(as) && (alTail(as) == nil) && alEq(xaAirVOpTag(alHead(as)), alSym("var"))) {
				return xaAirR18RetTermsOkP(blocks, alWrap((b + 1)), nb, selfNm, lpM)
			} else {
				panic("non-exhaustive")
			}
		} else if (alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) {
			as := xaAirTermArgs(tm)
			if ((xaListLen(as) >= 2) &&
				alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
				alTruthy(func() any {
					cnm := alStr(xaAirVOpArg1(alHead(as)))
					return (alEqual(cnm, selfNm) || alHas(lpM, cnm))
				}()) &&
				alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
				return xaAirR18RetTermsOkP(blocks, alWrap((b + 1)), nb, selfNm, lpM)
			} else {
				panic("non-exhaustive")
			}
		} else if (alEqual(top, "tailcall.ind") || alEqual(top, "tailcall.rt")) {
			return nil
		} else {
			return xaAirR18RetTermsOkP(blocks, alWrap((b + 1)), nb, selfNm, lpM)
		}
	}
}

// Collect direct `call`/`call.u`/`tailcall`/`tailcall.u` callee names of a function for incremental `r18lp` rounds.
// local
func xaAirR18CalleesIv(iv []any, i int64, n int64, seen any, acc any) any {
	if (i >= n) {
		return alCons(seen, acc)
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if ((alEqual(op, "call") || alEqual(op, "call.u")) &&
			pairp(as) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym"))) {
			cnm := alStr(xaAirVOpArg1(alHead(as)))
			if alHas(seen, cnm) {
				return xaAirR18CalleesIv(iv, alWrap((i + 1)), n, seen, acc)
			} else {
				return xaAirR18CalleesIv(iv, alWrap((i + 1)), n, alPut(seen, cnm, true), alCons(cnm, acc))
			}
		} else {
			return xaAirR18CalleesIv(iv, alWrap((i + 1)), n, seen, acc)
		}
	}
}

// local
func xaAirR18CalleesBlks(blks []any, b int64, nb int64, seen any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		r := xaAirR18CalleesIv(iv, 0, alLen(iv), seen, acc)
		seen1 := alHead(r)
		acc1 := alTail(r)
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		as := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if ((alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) &&
			pairp(as) &&
			alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym"))) {
			cnm := alStr(xaAirVOpArg1(alHead(as)))
			if alHas(seen1, cnm) {
				return xaAirR18CalleesBlks(blks, alWrap((b + 1)), nb, seen1, acc1)
			} else {
				return xaAirR18CalleesBlks(blks, alWrap((b + 1)), nb, alPut(seen1, cnm, true), alCons(cnm, acc1))
			}
		} else {
			return xaAirR18CalleesBlks(blks, alWrap((b + 1)), nb, seen1, acc1)
		}
	}
}

func xaAirR18BuildCallees(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		return xaAirR18BuildCallees(
			alTail(fns),
			alPut(acc, alStr(xaAirFnName(fn)), xaAirR18CalleesBlks(blks, 0, alLen(blks), map[any]any{}, nil)),
		)
	}
}

func xaAirR18CallsAnyP(cs any, m any) any {
	if (cs == nil) {
		return nil
	} else if alHas(m, alHead(cs)) {
		return true
	} else {
		return xaAirR18CallsAnyP(alTail(cs), m)
	}
}

func xaAirOptLNormIdxFn(fn any) any {
	attrs := xaAirFnAttrs(fn)
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((nb < 4) ||
		(!(alTruthy(xaAirVHasAttrP(attrs, "loop-opt")) ||
			alTruthy(xaAirVHasAttrP(attrs, "no-tc")) ||
			alTruthy(xaAirVHasAttrP(attrs, "noguard")))) ||
		(!(alTruthy(xaAirNiHasCandBrP(blocks, 0, nb, xaAirFnBlkidx(fn)))))) {
		return fn
	} else {
		blkidx := xaAirFnBlkidx(fn)
		valtbl := xaAirFnValtbl(fn)
		pri := xaAirOptBlksPri(blocks, blkidx)
		predsM := nth(0, pri)
		rpo := nth(1, pri)
		idom := nth(2, pri)
		predCnt := xaAirOptLDpPredCounts(blocks, 0, nb, blkidx, map[any]any{})
		joinM := xaAirNiScanJoins(blocks, 0, nb, predsM, predCnt, blkidx, valtbl, map[any]any{})
		if (alLen(joinM) == 0) {
			return fn
		} else {
			edits := xaAirNiRpo(rpo, blocks, blkidx, predCnt, idom, valtbl, joinM, map[any]any{}, map[any]any{})
			if (alLen(edits) == 0) {
				return fn
			} else {
				return xaAirOptLCfgDce(xaAirOptRebuildFnBi(fn, xaAirOptHMergeBlks(blocks, 0, nb, edits, nil), blkidx))
			}
		}
	}
}

// Stamp `"fix"` (and `(range k k)` when `stamp-rng` is true) onto any `val` param with singleton tagged-fixnum seed `(w . w)`.
// local
func xaAirOptKdStampFixPs(ps any, tup any, stampRng any, acc any, chg any) any {
	if ((ps == nil) || (tup == nil)) {
		return alCons(reverse(acc), chg)
	} else {
		p := alHead(ps)
		iv := alHead(tup)
		fs := xaAirVParamFacts(p)
		isFixPt := (pairp(iv) &&
			alEqual(alStr(xaAirVParamType(p)), "val") &&
			(alHead(iv) == alTail(iv)) &&
			(xaAirOptKbAnd(alHead(iv), 7) == 0))
		k := func() any { if alTruthy(isFixPt) { return alDiv(alHead(iv), 8) }; return 0 }()
		kOk := alAnd(
			stampRng,
			func() any {
				return alAnd(
					isFixPt,
					func() any {
						return ((k >= -1152921504606846976) && (k <= 1152921504606846975))
					},
				)
			},
		)
		addF := alAnd(isFixPt, func() any { return (!(alTruthy(xaAirVHasFactP(fs, "fix")))) })
		fs1 := func() any { if alTruthy(addF) { return alCons("fix", fs) }; return fs }()
		addR := alAnd(kOk, func() any { return (xaAirKdParamRngFact("val", fs1) == nil) })
		fs2 := func() any { if alTruthy(addR) { return alCons([]any{"range", k, k}, fs1) }; return fs1 }()
		addP := alOr(addF, func() any { return addR })
		np := func() any { if alTruthy(addP) { return []any{xaAirVParamName(p), xaAirVParamType(p), fs2} }; return p }()
		return xaAirOptKdStampFixPs(
			alTail(ps),
			alTail(tup),
			stampRng,
			alCons(np, acc),
			alOr(chg, func() any { return addP }),
		)
	}
}

// Sync proven singleton-fixnum KD entry seeds onto `fn` and entry-block params when entry has no internal predecessors.
func xaAirOptKdStampFixFn(fn any, tup any) any {
	blks := xaAirFnBlocks(fn)
	nb := alLen(blks)
	if ((nb == 0) || alTruthy(xaAirOptHInlineEntryHasPredP(blks, 0, nb, xaAirFnBlkidx(fn)))) {
		return fn
	} else {
		b0 := alVecRef(blks, 0)
		stampRng := xaAirOptLoopEnabledP(fn)
		fp := xaAirOptKdStampFixPs(xaAirFnParams(fn), tup, stampRng, nil, nil)
		bp := xaAirOptKdStampFixPs(xaAirBlkParams(b0), tup, stampRng, nil, nil)
		if ((!alTruthy(alTail(fp))) && (!alTruthy(alTail(bp)))) {
			return fn
		} else {
			nb0 := xaAirMkBlk(
				0,
				xaAirBlkName(b0),
				alHead(bp),
				xaAirBlkInsts(b0),
				xaAirBlkTerm(b0),
				xaAirBlkAttrs(b0),
			)
			nblks := xaAirOptHMergeBlks(blks, 0, nb, alPut(map[any]any{}, 0, nb0), nil)
			fn1 := xaAirMkFn(
				xaAirFnName(fn),
				alHead(fp),
				xaAirFnRets(fn),
				xaAirFnEffects(fn),
				xaAirFnCaps(fn),
				nblks,
				map[any]any{},
				nil,
				map[any]any{},
				xaAirFnAttrs(fn),
			)
			return xaAirOptRebuildFn(fn1, nblks)
		}
	}
}

// True when operand `o` is a constant or SSA var defined outside `dset` (strictly dominating `h`).
func xaAirR8usInvOpP(o any, dset any, h int64, cx []any) bool {
	tg := xaAirVOpTag(o)
	if (alEq(tg, alSym("imm-i")) || alEq(tg, alSym("imm-nil")) || alEq(tg, alSym("imm-bool"))) {
		return true
	} else if alEq(tg, alSym("var")) {
		ent := xaAirVValEntry(xaAirVOpArg1(o), alVecRef(cx, 1))
		db := func() any { if pairp(ent) { return nth(3, ent) }; return nil }()
		return (numberp(db) &&
			((db < 0) ||
				((!(alHas(dset, db))) && alTruthy(xaAirR1DomP(db, h, alVecRef(cx, 3), alVecRef(cx, 10))))))
	} else {
		return nil
	}
}

// Resolve `(kind . root)` for `len_v` without `l.shl`: `'pvec-len` or `'inv-var`, else nil.
// local
func xaAirR8usLenRoot0(vn any, dset any, h int64, cx []any) any {
	ins := alGet(alVecRef(cx, 8), vn)
	rv := func() any { if (ins == nil) { return nil }; return xaAirR8Load3Var(ins, nil) }()
	if ((!(rv == nil)) &&
		alTruthy(xaAirR8usInvOpP([]any{alSym("var"), rv}, dset, h, cx)) &&
		alTruthy(xaAirR8FixedPvecP(xaAirVValFacts(rv, alVecRef(cx, 1))))) {
		return alCons(alSym("pvec-len"), rv)
	} else if alTruthy(xaAirR8usInvOpP([]any{alSym("var"), vn}, dset, h, cx)) {
		return alCons(alSym("inv-var"), vn)
	} else {
		return nil
	}
}

// Resolve `(kind . root)` for `len_v`, optionally peeling `(l.shl _ (i 3))` when `shl-ok` is true.
// local
func xaAirR8usLenRoot(vn any, dset any, h int64, cx []any, shlOk bool) any {
	ins := func() any { if alTruthy(shlOk) { return alGet(alVecRef(cx, 8), vn) }; return nil }()
	if ((!(ins == nil)) &&
		alEqual(xaAirR8Opstr(ins), "l.shl") &&
		alTruthy(func() any {
			as := xaAirInstArgs(ins)
			return ((xaListLen(as) == 2) &&
				alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
				alEqual(nth(1, as), []any{alSym("imm-i"), 3}))
		}())) {
		inner := xaAirR8usLenRoot0(xaAirVOpArg1(nth(0, xaAirInstArgs(ins))), dset, h, cx)
		if (pairp(inner) && alEq(alHead(inner), alSym("pvec-len"))) {
			return alCons(alSym("pvec-len8"), alTail(inner))
		} else if (pairp(inner) && alEq(alHead(inner), alSym("inv-var"))) {
			return alCons(alSym("inv-len8"), alTail(inner))
		} else {
			return nil
		}
	} else {
		return xaAirR8usLenRoot0(vn, dset, h, cx)
	}
}

// Compute proven signed upper bound for SSA var `vn` from `(range lo hi)` on `val (fix)` params + small `l.add` offset.
// local
func xaAirR8usHiAcc(vn any, cx []any, d int64, off int64) any {
	if ((d > 4) || (off > 1024)) {
		return nil
	} else {
		vt := alVecRef(cx, 1)
		r0 := xaAirKdParamRngFact(alStr(xaAirVValType(vn, vt)), xaAirVValFacts(vn, vt))
		if pairp(r0) {
			if (alTail(r0) <= 4611686018427387904) {
				return (alTail(r0) + off)
			} else {
				return nil
			}
		} else {
			ins := alGet(alVecRef(cx, 8), vn)
			if (ins == nil) {
				return nil
			} else {
				op := xaAirR8Opstr(ins)
				as := xaAirInstArgs(ins)
				if ((alEqual(op, "l.val.bits") || alEqual(op, "h.refine")) &&
					pairp(as) &&
					alEq(xaAirVOpTag(alHead(as)), alSym("var"))) {
					return xaAirR8usHiAcc(xaAirVOpArg1(alHead(as)), cx, alWrap((d + 1)), off)
				} else if (alEqual(op, "l.add") && (xaListLen(as) == 2)) {
					vk := func() any {
						if (alEq(xaAirVOpTag(nth(0, as)), alSym("var")) && alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i"))) {
							return alCons(xaAirVOpArg1(nth(0, as)), xaAirVOpArg1(nth(1, as)))
						} else if (alEq(xaAirVOpTag(nth(1, as)), alSym("var")) && alEq(xaAirVOpTag(nth(0, as)), alSym("imm-i"))) {
							return alCons(xaAirVOpArg1(nth(1, as)), xaAirVOpArg1(nth(0, as)))
						} else {
							return nil
						}
					}()
					if ((vk == nil) ||
						(!alTruthy(xaAirOptKbWordP(alTail(vk)))) ||
						(alTail(vk) < 0) ||
						(alTail(vk) > 1024)) {
						return nil
					} else {
						return xaAirR8usHiAcc(alHead(vk), cx, alWrap((d + 1)), alWrap((off + alTail(vk))))
					}
				} else {
					return nil
				}
			}
		}
	}
}

// True for binary integer comparison opcodes eligible for loop-invariant unswitching.
// local
func xaAirR8usCmpOpP(op any) any {
	return (alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.ult") ||
		alEqual(op, "l.ule") ||
		alEqual(op, "l.ugt") ||
		alEqual(op, "l.uge"))
}

// Match constant-index bounds compare against a loop-invariant length: returns `(list min-k-excl len-root pol)` or nil.
// local
func xaAirR8usMatchUltC(op any, a0 any, a1 any, dset any, h int64, cx []any) any {
	t0 := xaAirVOpTag(a0)
	t1 := xaAirVOpTag(a1)
	m := func() any {
		if (alEqual(op, "l.ult") &&
			alEq(t0, alSym("imm-i")) &&
			alEq(t1, alSym("var")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(a0))) &&
			(xaAirVOpArg1(a0) >= 0)) {
			return []any{xaAirVOpArg1(a0), xaAirVOpArg1(a1), true}
		} else if ((alEqual(op, "l.ugt") || alEqual(op, "l.ule")) &&
			alEq(t0, alSym("var")) &&
			alEq(t1, alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(a1))) &&
			(xaAirVOpArg1(a1) >= 0)) {
			return []any{xaAirVOpArg1(a1), xaAirVOpArg1(a0), alEqual(op, "l.ugt")}
		} else if (alEqual(op, "l.uge") &&
			alEq(t0, alSym("var")) &&
			alEq(t1, alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(a1))) &&
			(xaAirVOpArg1(a1) >= 1)) {
			return []any{alWrap((xaAirVOpArg1(a1) - 1)), xaAirVOpArg1(a0), true}
		} else {
			return nil
		}
	}()
	if (m == nil) {
		return nil
	} else {
		lr := xaAirR8usLenRoot(nth(1, m), dset, h, cx, nil)
		if (lr == nil) {
			return nil
		} else {
			return []any{nth(0, m), lr, nth(2, m)}
		}
	}
}

// Peel pure `(l.val.bits v)` if its base `v` strictly dominates `h`; returns `(kind . op)` or nil.
// local
func xaAirR8usInvPeel(o any, dset any, h int64, cx []any) any {
	if alTruthy(xaAirR8usInvOpP(o, dset, h, cx)) {
		return alCons(alSym("direct"), o)
	} else if alEq(xaAirVOpTag(o), alSym("var")) {
		ins := alGet(alVecRef(cx, 8), xaAirVOpArg1(o))
		if ((!(ins == nil)) &&
			alEqual(xaAirR8Opstr(ins), "l.val.bits") &&
			alTruthy(func() any {
				as := xaAirInstArgs(ins)
				return alAnd(
					pairp(as),
					func() any {
						return alAnd(
							(alTail(as) == nil),
							func() any {
								return alAnd(
									alEq(xaAirVOpTag(alHead(as)), alSym("var")),
									func() any {
										return xaAirR8usInvOpP(alHead(as), dset, h, cx)
									},
								)
							},
						)
					},
				)
			}())) {
			return alCons(alSym("vbits"), alHead(xaAirInstArgs(ins)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Scan non-cold body blocks collecting Mode-1 (`ult-m`), Mode-2 (`inv-m`), and Mode-3 (`bnd-m`) candidate counts.
// local
func xaAirR8usScanBody(bids any, i int64, hd any, cx []any, ms any) any {
	if (bids == nil) {
		return ms
	} else {
		blk := alVecRef(alVecRef(cx, 9), alHead(bids))
		at := xaAirBlkAttrs(blk)
		iv := xaAirBlkInsts(blk)
		if (((i == 0) &&
				(alTruthy(xaAirOptTagsHasP(at, "cold")) || alTruthy(xaAirOptTagsHasP(at, "pwf-cold")))) ||
			(i >= alLen(iv))) {
			return xaAirR8usScanBody(alTail(bids), 0, hd, cx, ms)
		} else {
			ins := alVecRef(iv, i)
			op := xaAirR8Opstr(ins)
			as := xaAirInstArgs(ins)
			ds := xaAirInstDsts(ins)
			if (!(alTruthy(xaAirR8usCmpOpP(op)) &&
				(xaListLen(as) == 2) &&
				pairp(ds) &&
				(alTail(ds) == nil) &&
				alEqual(alStr(xaAirVParamType(alHead(ds))), "b1"))) {
				return xaAirR8usScanBody(bids, alWrap((i + 1)), hd, cx, ms)
			} else {
				h := alHead(hd)
				dset := alTail(hd)
				a0 := nth(0, as)
				a1 := nth(1, as)
				t0 := xaAirVOpTag(a0)
				t1 := xaAirVOpTag(a1)
				um := nth(0, ms)
				im := nth(1, ms)
				bm := nth(2, ms)
				uc := xaAirR8usMatchUltC(op, a0, a1, dset, h, cx)
				u1 := func() any {
					if (uc == nil) {
						return um
					} else {
						k := nth(0, uc)
						lr := nth(1, uc)
						key := alCat(alStr(alHead(lr)), ":", alTail(lr))
						old := alGet(um, key)
						return alPut(um, key, []any{
							func() any { if (old == nil) { return 1 }; return alWrap((nth(0, old) + 1)) }(),
							func() any {
								if (old == nil) {
									return k
								} else if (k > nth(1, old)) {
									return k
								} else {
									return nth(1, old)
								}
							}(),
							lr,
						})
					}
				}()
				p0 := func() any {
					if ((alEqual(op, "l.eq") || alEqual(op, "l.ne")) &&
						(alEq(t0, alSym("var")) || alEq(t1, alSym("var")))) {
						return xaAirR8usInvPeel(a0, dset, h, cx)
					} else {
						return nil
					}
				}()
				p1 := func() any { if (p0 == nil) { return nil }; return xaAirR8usInvPeel(a1, dset, h, cx) }()
				i1 := func() any {
					if (p1 == nil) {
						return im
					} else {
						k := alCat(op, "|", alCat(alStr(p0), alCat("|", alStr(p1))))
						old := alGet(im, k)
						return alPut(im, k, []any{
							func() any { if (old == nil) { return 1 }; return alWrap((nth(0, old) + 1)) }(),
							op,
							p0,
							p1,
						})
					}
				}()
				b1 := func() any {
					if (alEqual(op, "l.lt") &&
						alEq(t0, alSym("var")) &&
						alEq(t1, alSym("var")) &&
						(!(alTruthy(xaAirR8usInvOpP(a0, dset, h, cx))))) {
						hi := xaAirR8usHiAcc(xaAirVOpArg1(a0), cx, 0, 0)
						lr := func() any { if (hi == nil) { return nil }; return xaAirR8usLenRoot(xaAirVOpArg1(a1), dset, h, cx, true) }()
						if ((lr == nil) ||
							(!(alEq(alHead(lr), alSym("pvec-len8")) ||
								alEq(alHead(lr), alSym("inv-len8")) ||
								alEq(alHead(lr), alSym("inv-var"))))) {
							return bm
						} else {
							key := alCat(alStr(alHead(lr)), ":", alTail(lr))
							old := alGet(bm, key)
							return alPut(bm, key, []any{
								func() any { if (old == nil) { return 1 }; return alWrap((nth(0, old) + 1)) }(),
								func() any {
									if (old == nil) {
										return hi
									} else if (hi > nth(1, old)) {
										return hi
									} else {
										return nth(1, old)
									}
								}(),
								lr,
							})
						}
					} else {
						return bm
					}
				}()
				return xaAirR8usScanBody(bids, alWrap((i + 1)), hd, cx, []any{u1, i1, b1})
			}
		}
	}
}

// Pick highest-count candidate from map `m` meeting threshold `min-c` (returns entry or nil).
// local
func xaAirR8usPickM(ks any, m any, minC int64, best any, bestC int64) any {
	if (ks == nil) {
		return best
	} else {
		e := alGet(m, alHead(ks))
		c := nth(0, e)
		if ((c >= minC) && (c > bestC)) {
			return xaAirR8usPickM(alTail(ks), m, minC, e, c)
		} else {
			return xaAirR8usPickM(alTail(ks), m, minC, best, bestC)
		}
	}
}

// Pick single-site `(l.eq inv (i 7))` nil-boolean guard from `inv-m` for loops with >= 2 f64 stores.
// local
func xaAirR8usPickNil(ks any, invM any) any {
	if (ks == nil) {
		return nil
	} else {
		e := alGet(invM, alHead(ks))
		if (alEqual(nth(1, e), "l.eq") && alEqual(nth(3, e), []any{alSym("direct"), alSym("imm-i"), 7})) {
			return e
		} else {
			return xaAirR8usPickNil(alTail(ks), invM)
		}
	}
}

// Fold matching unswitched guards inside one block's instruction vector for `lc = #(h dset spec pol)`.
// local
func xaAirR8usFoldIv(iv []any, i int64, n int64, lc []any, cx []any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(iv, i)
		op := xaAirR8Opstr(ins)
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		h := alVecRef(lc, 0)
		dset := alVecRef(lc, 1)
		spec := alVecRef(lc, 2)
		pol := alVecRef(lc, 3)
		mode := nth(0, spec)
		fval := func() any {
			if ((!(xaListLen(as) == 2)) || (!pairp(ds)) || (!(alTail(ds) == nil))) {
				return alSym("none")
			} else if (alEq(mode, alSym("ult-c")) && alTruthy(pol)) {
				uc := xaAirR8usMatchUltC(op, nth(0, as), nth(1, as), dset, h, cx)
				if ((!(uc == nil)) && (nth(0, uc) <= nth(1, spec)) && alEqual(nth(1, uc), nth(2, spec))) {
					if alTruthy(nth(2, uc)) {
						return alSym("true")
					} else {
						return alSym("false")
					}
				} else {
					return alSym("none")
				}
			} else if (alEq(mode, alSym("eq-inv")) && alEqual(op, nth(1, spec))) {
				if (alEqual(xaAirR8usInvPeel(nth(0, as), dset, h, cx), nth(2, spec)) &&
					alEqual(xaAirR8usInvPeel(nth(1, as), dset, h, cx), nth(3, spec))) {
					if alTruthy(pol) {
						return alSym("true")
					} else {
						return alSym("false")
					}
				} else {
					return alSym("none")
				}
			} else if (alEq(mode, alSym("lt-bnd")) &&
				alTruthy(pol) &&
				alEqual(op, "l.lt") &&
				alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
				hi := xaAirR8usHiAcc(xaAirVOpArg1(nth(0, as)), cx, 0, 0)
				if (numberp(hi) &&
					(hi <= nth(1, spec)) &&
					alEqual(xaAirR8usLenRoot(xaAirVOpArg1(nth(1, as)), dset, h, cx, true), nth(2, spec))) {
					return alSym("true")
				} else {
					return alSym("none")
				}
			} else {
				return alSym("none")
			}
		}()
		ni := func() any { if alEq(fval, alSym("none")) { return ins }; return xaAirOptLB1FoldInst(ds, xaAirInstSrc(ins), xaAirInstAttrs(ins), alEq(fval, alSym("true"))) }()
		return xaAirR8usFoldIv(iv, alWrap((i + 1)), n, lc, cx, alCons(ni, acc))
	}
}

// Clone `dset` blocks for the fast (`pol = t`) arm using `lc = #(h dset spec body)` and `ren = #(vren bset-n sfx)`.
// local
func xaAirR8usClone(bids any, lc []any, cx []any, ren []any, acc any) any {
	if (bids == nil) {
		return reverse(acc)
	} else {
		b := alHead(bids)
		blk := alVecRef(alVecRef(cx, 9), b)
		iv0 := xaAirBlkInsts(blk)
		iv1 := func() any {
			if alHas(alVecRef(lc, 3), b) {
				return xaAirR8usFoldIv(
					iv0,
					0,
					alLen(iv0),
					[]any{alVecRef(lc, 0), alVecRef(lc, 1), alVecRef(lc, 2), true},
					cx,
					nil,
				)
			} else {
				return iv0
			}
		}()
		return xaAirR8usClone(
			alTail(bids),
			lc,
			cx,
			ren,
			alCons(xaAirR8RenBlk(
				blk,
				iv1,
				alVecRef(ren, 0),
				alVecRef(ren, 1),
				alVecRef(ren, 2),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Fold false-arm predicates on original `dset` blocks for Mode `'eq-inv` (leaving `'ult-c`/`'lt-bnd` cold fallback intact).
// local
func xaAirR8usMarkOrig(b int64, pre int64, npre any, lc []any, cx []any, acc any) any {
	if (b >= alVecRef(cx, 10)) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(alVecRef(cx, 9), b)
		at := xaAirBlkAttrs(blk)
		h := alVecRef(lc, 0)
		dset := alVecRef(lc, 1)
		spec := alVecRef(lc, 2)
		isEq := alEq(nth(0, spec), alSym("eq-inv"))
		cat1 := func() any { if (alTruthy(isEq) || alTruthy(xaAirVHasAttrP(at, "cold"))) { return at }; return alCons("cold", at) }()
		iv0 := xaAirBlkInsts(blk)
		iv1 := func() any { if (alTruthy(isEq) && alHas(alVecRef(lc, 3), b)) { return xaAirR8usFoldIv(iv0, 0, alLen(iv0), []any{h, dset, spec, nil}, cx, nil) }; return iv0 }()
		nbk := func() any {
			if (b == pre) {
				return npre
			} else if (b == h) {
				return xaAirMkBlk(
					b,
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					iv1,
					xaAirBlkTerm(blk),
					alCons("r8us-done", cat1),
				)
			} else if alHas(dset, b) {
				return xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), iv1, xaAirBlkTerm(blk), cat1)
			} else {
				return blk
			}
		}()
		return xaAirR8usMarkOrig(alWrap((b + 1)), pre, npre, lc, cx, alCons(nbk, acc))
	}
}

// Build fresh dispatch-block params cloning types and facts of `hb-ps` with unique names against `vt`.
func xaAirR8usFreshPs(ps any, pfx any, id int64, vt any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		fr := xaAirOptFreshVar(pfx, id, vt)
		return xaAirR8usFreshPs(
			alTail(ps),
			pfx,
			alTail(fr),
			alPut(vt, alHead(fr), true),
			alCons(alCons(alHead(fr), alTail(p)), acc),
		)
	}
}

// Build preheader dispatch block `dp-nm` evaluating `spec` and branching to `fnm` (true) / `hnm` (false).
// local
func xaAirR8usMkDisp(dpNm any, hnm any, fnm any, hbPs any, spec any, vt any) any {
	mode := nth(0, spec)
	dpPs := xaAirR8usFreshPs(hbPs, alCat(dpNm, "_p"), 0, vt, nil)
	dpAs := xaAirSroaParamVars(dpPs, nil)
	lv := xaAirOptLoopFreshBlk("_r8us_l", "", 0, vt, map[any]any{})
	l8 := xaAirOptLoopFreshBlk("_r8us_s", "", 0, vt, alPut(map[any]any{}, lv, true))
	cn := xaAirOptLoopFreshBlk("_r8us_c", "", 0, vt, alPut(alPut(map[any]any{}, lv, true), l8, true))
	is := func() any {
		if alEq(mode, alSym("eq-inv")) {
			p0 := nth(2, spec)
			p1 := nth(3, spec)
			vb0 := alEq(alHead(p0), alSym("vbits"))
			vb1 := alEq(alHead(p1), alSym("vbits"))
			i0 := func() any { if alTruthy(vb0) { return []any{xaAirR8Mk(lv, "i64", "l.val.bits", []any{alTail(p0)})} }; return nil }()
			i1 := func() any { if alTruthy(vb1) { return []any{xaAirR8Mk(l8, "i64", "l.val.bits", []any{alTail(p1)})} }; return nil }()
			return xaAppendFast(
				i0,
				xaAppendFast(
					i1,
					[]any{
						xaAirR8Mk(
							cn,
							"b1",
							nth(1, spec),
							[]any{
								func() any { if alTruthy(vb0) { return []any{alSym("var"), lv} }; return alTail(p0) }(),
								func() any { if alTruthy(vb1) { return []any{alSym("var"), l8} }; return alTail(p1) }(),
							},
						),
					},
				),
			)
		} else {
			lr := nth(2, spec)
			k := alHead(lr)
			rv := alTail(lr)
			cop := func() any { if alEq(mode, alSym("ult-c")) { return "l.ult" }; return "l.lt" }()
			needLd := (alEq(k, alSym("pvec-len")) || alEq(k, alSym("pvec-len8")))
			needSh := (alEq(k, alSym("pvec-len8")) || alEq(k, alSym("inv-len8")))
			ild := func() any {
				if alTruthy(needLd) {
					return []any{
						xaAirR8Mk(
							lv,
							"i64",
							"l.load",
							[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), rv}, []any{alSym("imm-i"), 3}},
						),
					}
				} else {
					return nil
				}
			}()
			src := func() any { if alTruthy(needLd) { return lv }; return rv }()
			ish := func() any { if alTruthy(needSh) { return []any{xaAirR8Mk(l8, "i64", "l.shl", []any{[]any{alSym("var"), src}, []any{alSym("imm-i"), 3}})} }; return nil }()
			cmpV := func() any { if alTruthy(needSh) { return l8 }; return src }()
			return xaAppendFast(
				ild,
				xaAppendFast(
					ish,
					[]any{xaAirR8Mk(cn, "b1", cop, []any{[]any{alSym("imm-i"), nth(1, spec)}, []any{alSym("var"), cmpV}})},
				),
			)
		}
	}()
	return xaAirMkBlk(
		-1,
		dpNm,
		dpPs,
		xaAirListToVec(is),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), cn},
				[]any{alSym("blk-ref"), fnm, dpAs},
				[]any{alSym("blk-ref"), hnm, dpAs},
			},
			nil,
			nil,
		),
		nil,
	)
}

// Find the unique non-body predecessor block ID of loop header `h`, or -1.
func xaAirR8usFindPre(ps any, body any, found any) any {
	if (ps == nil) {
		return found
	} else if alHas(body, alHead(ps)) {
		return xaAirR8usFindPre(alTail(ps), body, found)
	} else if (found >= 0) {
		return -1
	} else {
		return xaAirR8usFindPre(alTail(ps), body, alHead(ps))
	}
}

// True when total instruction count across loop blocks `dks` stays within `lim` (prevents cloning huge loops).
// local
func xaAirR8usDsetOkP(dks any, blocks any, acc int64, lim int64) bool {
	if (acc > lim) {
		return nil
	} else if (dks == nil) {
		return true
	} else {
		return xaAirR8usDsetOkP(
			alTail(dks),
			blocks,
			alWrap((acc + alLen(xaAirBlkInsts(alVecRef(blocks, alHead(dks)))))),
			lim,
		)
	}
}

// Try unswitching one loop header from `hdrs`; returns updated `fn` or `nil`.
// local
func xaAirR8usTryHdrs(hdrs any, fn any, cx []any) any {
	if (hdrs == nil) {
		return nil
	} else {
		h := alHead(hdrs)
		blocks := alVecRef(cx, 9)
		nb := alVecRef(cx, 10)
		hb := alVecRef(blocks, h)
		hd := xaAirR8HdrDset(h, cx, "r8us-done", 260)
		body := func() any { if (hd == nil) { return nil }; return nth(0, hd) }()
		pre := func() any { if (hd == nil) { return -1 }; return nth(1, hd) }()
		dset := func() any { if (hd == nil) { return nil }; return nth(3, hd) }()
		dks0 := func() any { if (hd == nil) { return nil }; return mapKeys(dset) }()
		szOk := alAnd((!(hd == nil)), func() any { return xaAirR8usDsetOkP(dks0, blocks, 0, 480) })
		sc := func() any {
			if (!alTruthy(szOk)) {
				return nil
			} else {
				return xaAirR8usScanBody(
					mapKeys(body),
					0,
					alCons(h, dset),
					cx,
					[]any{map[any]any{}, map[any]any{}, map[any]any{}},
				)
			}
		}()
		f64P := func() any { if (sc == nil) { return nil }; return xaAirR8Has2f64stP(blocks, 0, nb, 0, 0) }()
		u0 := func() any { if (sc == nil) { return nil }; return xaAirR8usPickM(mapKeys(nth(0, sc)), nth(0, sc), 3, nil, 0) }()
		uh := func() any { if ((!(u0 == nil)) && (alTruthy(f64P) || alEq(alHead(nth(2, u0)), alSym("pvec-len")))) { return u0 }; return nil }()
		ih := func() any {
			if ((sc == nil) || (!(uh == nil))) {
				return nil
			} else {
				h2 := xaAirR8usPickM(mapKeys(nth(1, sc)), nth(1, sc), 4, nil, 0)
				if (!(h2 == nil)) {
					return h2
				} else if alTruthy(f64P) {
					return xaAirR8usPickNil(mapKeys(nth(1, sc)), nth(1, sc))
				} else {
					return nil
				}
			}
		}()
		bh := func() any { if ((sc == nil) || (!(uh == nil)) || (!(ih == nil))) { return nil }; return xaAirR8usPickM(mapKeys(nth(2, sc)), nth(2, sc), 4, nil, 0) }()
		spec := func() any {
			if (!(uh == nil)) {
				return []any{alSym("ult-c"), nth(1, uh), nth(2, uh)}
			} else if (!(ih == nil)) {
				return []any{alSym("eq-inv"), nth(1, ih), nth(2, ih), nth(3, ih)}
			} else if (!(bh == nil)) {
				return []any{alSym("lt-bnd"), nth(1, bh), nth(2, bh)}
			} else {
				return nil
			}
		}()
		dks := func() any { if (spec == nil) { return nil }; return dks0 }()
		db := func() any { if (spec == nil) { return nil }; return xaAirR3wgDset(dks, -1, 0, blocks, map[any]any{}, map[any]any{}) }()
		if (!((!(db == nil)) &&
			alTruthy(xaAirR2uNoEsc(blocks, 0, nb, dset, alHead(db))) &&
			alTruthy(xaAirR2uFactsCleanP(fn, blocks, alHead(db))))) {
			return xaAirR8usTryHdrs(alTail(hdrs), fn, cx)
		} else {
			bi := alVecRef(cx, 0)
			vt := alVecRef(cx, 1)
			hnm := alStr(xaAirBlkName(hb))
			sfx := xaAirR2PickSfx("_r8us", mapKeys(alHead(db)), mapKeys(alTail(db)), vt, bi, 0)
			vren := xaAirR2uBuildVren(mapKeys(alHead(db)), sfx, map[any]any{})
			dpNm := xaAirOptLoopFreshBlk(alCat(hnm, "_usd"), "", h, bi, map[any]any{})
			dpBlk := xaAirR8usMkDisp(dpNm, hnm, alCat(hnm, sfx), xaAirBlkParams(hb), spec, vt)
			lc := []any{h, dset, spec, body}
			fblks := xaAirR8usClone(dks, lc, cx, []any{vren, alTail(db), sfx}, nil)
			npre := xaAirOptLoopRetarget(alVecRef(blocks, pre), alPut(map[any]any{}, hnm, dpNm), nil, nil)
			oblks := xaAirR8usMarkOrig(0, pre, npre, lc, cx, nil)
			f0r := xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(oblks, 0, nb, alCons(dpBlk, fblks), nil))
			sc0 := xaAirOptLSimpCfgCore(
				xaAirFnBlocks(f0r),
				xaAirFnBlocks(f0r),
				xaAirFnBlkidx(f0r),
				xaAirFnValtbl(f0r),
				nil,
				nil,
				nil,
			)
			f1d := xaAirOptLCfgDce(xaAirOptLDomPropFn(xaAirOptRebuildFnBi(f0r, nth(0, sc0), nth(1, sc0))))
			cr1 := xaAirOptLCoalesceBlks(xaAirFnBlocks(f1d), 0, alLen(xaAirFnBlocks(f1d)), nil, nil)
			f1 := func() any { if alTruthy(alTail(cr1)) { return xaAirOptRebuildFn(f1d, alHead(cr1)) }; return f1d }()
			if alTruthy(xaAirOptLoopFnOkP(f1)) {
				return f1
			} else {
				return xaAirR8usTryHdrs(alTail(hdrs), fn, cx)
			}
		}
	}
}

// Run up to `rem` rounds of loop-invariant guard unswitching on `fn`.
// local
func xaAirR8usRounds(fn any, rem int64) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	at := xaAirFnAttrs(fn)
	if ((rem <= 0) ||
		(nb < 4) ||
		(nb > 560) ||
		(!alTruthy(xaAirOptLoopEnabledP(fn))) ||
		alTruthy(xaAirPtwColdWrapP(fn)) ||
		alTruthy(xaAirVHasAttrP(at, "opt-size")) ||
		alTruthy(xaAirVHasAttrP(at, "tgt-wasm")) ||
		alTruthy(xaAirVHasAttrP(at, "wproof-body")) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb)) ||
		(!(alTruthy(xaAirOptLicmHasRetreatP(blocks, 0, nb, xaAirFnBlkidx(fn))))) ||
		((!(alTruthy(xaAirR8Has2f64stP(blocks, 0, nb, 0, 0)))) &&
			(xaAirR8CntLoad3(blocks, 0, nb, 0) < 2))) {
		return fn
	} else {
		cx := xaAirR8LoopCtx(fn, blocks, nb, nil)
		if (cx == nil) {
			return fn
		} else {
			hit := xaAirR8usTryHdrs(alVecRef(cx, 5), fn, cx)
			if (hit == nil) {
				return fn
			} else {
				return xaAirR8usRounds(hit, alWrap((rem - 1)))
			}
		}
	}
}

// Public entry: unswitch up to 2 high-value loop-invariant guards per `-O2` loop function.
func xaAirR8UnswitchLoopFn(fn any) any {
	return xaAirR8usRounds(fn, 2)
}

// True when `rtn` is a fixed-length packed-vector element-set runtime routine preserving arg-0 length.
// local
func xaAirR8PvecSetRtP(rtn any) any {
	return (alEqual(rtn, "rt_fbip_f64_vec_set") ||
		alEqual(rtn, "rt_b_f64_vec_set") ||
		alEqual(rtn, "rt_fbip_i64_vec_set") ||
		alEqual(rtn, "rt_b_i64_vec_set") ||
		alEqual(rtn, "rt_fbip_i32_vec_set") ||
		alEqual(rtn, "rt_b_i32_vec_set") ||
		alEqual(rtn, "rt_fbip_f32_vec_set") ||
		alEqual(rtn, "rt_b_f32_vec_set"))
}

// True when `fs` carries a fixed-length packed-vector kind (`f64-vec`/`i64-vec`/`i32-vec`/`f32-vec`).
func xaAirR8FixedPvecP(fs any) any {
	if (fs == nil) {
		return nil
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "kind") &&
		pairp(alTail(alHead(fs))) &&
		alTruthy(func() any {
			k := alStr(nth(1, alHead(fs)))
			return (alEqual(k, "f64-vec") ||
				alEqual(k, "i64-vec") ||
				alEqual(k, "i32-vec") ||
				alEqual(k, "f32-vec"))
		}())) {
		return true
	} else {
		return xaAirR8FixedPvecP(alTail(fs))
	}
}

// Check `blks` for zero handlers, zero `h.case`, and zero length-header (`off == 3`) stores.
func xaAirR8HdrCleanBlks(blks []any, b int64, nb int64, i int64) bool {
	if (b >= nb) {
		return true
	} else {
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		if ((i == 0) && alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler"))) {
			return nil
		} else if (i >= alLen(iv)) {
			return xaAirR8HdrCleanBlks(blks, alWrap((b + 1)), nb, 0)
		} else {
			ins := alVecRef(iv, i)
			op := xaAirR8Opstr(ins)
			as := xaAirInstArgs(ins)
			if (alEqual(op, "h.case") ||
				alEqual(op, "h.catch.enter") ||
				((alEqual(op, "l.store") || alEqual(op, "l.store.vol") || alEqual(op, "l.store.wb")) &&
					(xaListLen(as) >= 3) &&
					alEqual(nth(2, as), []any{alSym("imm-i"), 3}))) {
				return nil
			} else {
				return xaAirR8HdrCleanBlks(blks, b, nb, alWrap((i + 1)))
			}
		}
	}
}

// Collect non-entry `val`-typed block params `(pn idx edges)` into `bpl` and seed `bp-m`.
// local
func xaAirR8GfpBplBlks(blks []any, b int64, nb int64, ps any, idx int64, edges any, inM any, bpl any, bpM any) any {
	if pairp(ps) {
		p := alHead(ps)
		if alEqual(alStr(xaAirVParamType(p)), "val") {
			pn := xaAirVParamName(p)
			return xaAirR8GfpBplBlks(
				blks,
				b,
				nb,
				alTail(ps),
				alWrap((idx + 1)),
				edges,
				inM,
				alCons([]any{pn, idx, edges}, bpl),
				alPut(bpM, pn, true),
			)
		} else {
			return xaAirR8GfpBplBlks(blks, b, nb, alTail(ps), alWrap((idx + 1)), edges, inM, bpl, bpM)
		}
	} else if (b >= nb) {
		return alCons(reverse(bpl), bpM)
	} else {
		blk := alVecRef(blks, b)
		bps := xaAirBlkParams(blk)
		return xaAirR8GfpBplBlks(
			blks,
			alWrap((b + 1)),
			nb,
			bps,
			0,
			func() any { if (bps == nil) { return nil }; return alGet(inM, alStr(xaAirBlkName(blk))) }(),
			inM,
			bpl,
			bpM,
		)
	}
}

// Collect length-preserving instruction rules `(dn . src)` (unary) or `(dn s1 s2)` (`l.select`) across `blks`.
// local
func xaAirR8GfpRulesBlks(blks []any, b int64, nb int64, i int64, self any, lpres any, acc any) any {
	if (b >= nb) {
		return reverse(acc)
	} else {
		iv := xaAirBlkInsts(alVecRef(blks, b))
		n := alLen(iv)
		if (i >= n) {
			return xaAirR8GfpRulesBlks(blks, alWrap((b + 1)), nb, 0, self, lpres, acc)
		} else {
			ins := alVecRef(iv, i)
			ds := xaAirInstDsts(ins)
			dn := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
			if (dn == nil) {
				return xaAirR8GfpRulesBlks(blks, b, nb, alWrap((i + 1)), self, lpres, acc)
			} else {
				op := xaAirR8Opstr(ins)
				as := xaAirInstArgs(ins)
				rule := func() any {
					if (alEqual(op, "h.refine") && pairp(as) && alEq(xaAirVOpTag(alHead(as)), alSym("var"))) {
						return alCons(dn, xaAirVOpArg1(alHead(as)))
					} else if (alEqual(op, "h.check") &&
						pairp(as) &&
						pairp(alTail(as)) &&
						alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
						return alCons(dn, xaAirVOpArg1(nth(1, as)))
					} else if (alEqual(op, "l.select") &&
						(xaListLen(as) == 3) &&
						alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
						alEq(xaAirVOpTag(nth(2, as)), alSym("var"))) {
						return []any{dn, xaAirVOpArg1(nth(1, as)), xaAirVOpArg1(nth(2, as))}
					} else if (alEqual(op, "call.rt") &&
						pairp(as) &&
						pairp(alTail(as)) &&
						alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
						alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
						alTruthy(xaAirR8PvecSetRtP(alStr(xaAirVOpArg1(alHead(as)))))) {
						return alCons(dn, xaAirVOpArg1(nth(1, as)))
					} else if ((alEqual(op, "call") || alEqual(op, "call.u")) &&
						pairp(as) &&
						pairp(alTail(as)) &&
						alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
						alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
						alTruthy(func() any {
							cn := alStr(xaAirVOpArg1(alHead(as)))
							return (alEqual(cn, self) || alHas(lpres, cn))
						}())) {
						return alCons(dn, xaAirVOpArg1(nth(1, as)))
					} else {
						return nil
					}
				}()
				return xaAirR8GfpRulesBlks(
					blks,
					b,
					nb,
					alWrap((i + 1)),
					self,
					lpres,
					func() any { if (rule == nil) { return acc }; return alCons(rule, acc) }(),
				)
			}
		}
	}
}

// Propagate `cm` across pre-collected `rules` up to `rem` fixpoint rounds.
// local
func xaAirR8GfpProp(cur any, all any, cm any, chg any, rem int64) any {
	if (cur == nil) {
		if (alTruthy(chg) && (rem > 1)) {
			return xaAirR8GfpProp(all, all, cm, nil, alWrap((rem - 1)))
		} else {
			return cm
		}
	} else {
		r := alHead(cur)
		dn := alHead(r)
		if alHas(cm, dn) {
			return xaAirR8GfpProp(alTail(cur), all, cm, chg, rem)
		} else {
			rhs := alTail(r)
			ok := func() any { if pairp(rhs) { return (alHas(cm, alHead(rhs)) && alHas(cm, alHead(alTail(rhs)))) }; return alHas(cm, rhs) }()
			return xaAirR8GfpProp(
				alTail(cur),
				all,
				func() any { if alTruthy(ok) { return alPut(cm, dn, true) }; return cm }(),
				alOr(chg, func() any { return ok }),
				rem,
			)
		}
	}
}

// True when every incoming edge arg at `idx` is a var in `cm`.
// local
func xaAirR8GfpEdgesOk(edges any, idx int64, cm any) any {
	if (edges == nil) {
		return true
	} else if (idx >= xaListLen(alHead(edges))) {
		return nil
	} else if alTruthy(func() any {
		a := nth(idx, alHead(edges))
		return (alEq(xaAirVOpTag(a), alSym("var")) && alHas(cm, xaAirVOpArg1(a)))
	}()) {
		return xaAirR8GfpEdgesOk(alTail(edges), idx, cm)
	} else {
		return nil
	}
}

// Prune any block param in `bpl` whose incoming edges fail `xa-air-r8-gfp-edges-ok`.
// local
func xaAirR8GfpPruneBpl(bpl any, cm any, bpCm any, keep any, dropped any) any {
	if (bpl == nil) {
		return []any{bpCm, reverse(keep), dropped}
	} else {
		e := alHead(bpl)
		pn := nth(0, e)
		idx := nth(1, e)
		edges := nth(2, e)
		if (pairp(edges) && alTruthy(xaAirR8GfpEdgesOk(edges, idx, cm))) {
			return xaAirR8GfpPruneBpl(alTail(bpl), cm, bpCm, alCons(e, keep), dropped)
		} else {
			return xaAirR8GfpPruneBpl(alTail(bpl), cm, alDel(bpCm, pn), keep, true)
		}
	}
}

// Compute exact GFP set of SSA vars with the same length as entry param `root`.
func xaAirR8GfpLoop(rules any, bpl any, b0Edges any, bpCm any, ridx int64, rem int64) any {
	cm := func() any { if (rules == nil) { return bpCm }; return xaAirR8GfpProp(rules, rules, bpCm, nil, 4) }()
	b0Ok := alOr((b0Edges == nil), func() any { return xaAirR8GfpEdgesOk(b0Edges, ridx, cm) })
	if (!alTruthy(b0Ok)) {
		return map[any]any{}
	} else {
		pr := xaAirR8GfpPruneBpl(bpl, cm, bpCm, nil, nil)
		if (!(alTruthy(nth(2, pr)))) {
			return cm
		} else if (rem <= 1) {
			return map[any]any{}
		} else {
			return xaAirR8GfpLoop(rules, nth(1, pr), b0Edges, nth(0, pr), ridx, alWrap((rem - 1)))
		}
	}
}

// Precompute `(rules bpl bp0-m b0-edges)` once per function for GFP queries.
func xaAirR8GfpPrep(blks []any, nb int64, self any, lpres any, inM any) any {
	bp := xaAirR8GfpBplBlks(blks, 1, nb, nil, 0, nil, inM, nil, map[any]any{})
	rules := xaAirR8GfpRulesBlks(blks, 0, nb, 0, self, lpres, nil)
	b0Edges := alGet(inM, alStr(xaAirBlkName(alVecRef(blks, 0))))
	return []any{rules, alHead(bp), alTail(bp), b0Edges}
}

// Collect incoming edge args per block name from `ops` into `in-m`.
// local
func xaAirR8LrAddOps(ops any, inM any) any {
	if (ops == nil) {
		return inM
	} else {
		o := alHead(ops)
		tg := xaAirVOpTag(o)
		if alEq(tg, alSym("blk-ref")) {
			bn := alStr(xaAirVOpArg1(o))
			return xaAirR8LrAddOps(alTail(ops), alPut(inM, bn, alCons(xaAirVOpArg2(o), alGet(inM, bn))))
		} else if alEq(tg, alSym("sw-arm")) {
			return xaAirR8LrAddOps(alCons(nth(2, o), alTail(ops)), inM)
		} else {
			return xaAirR8LrAddOps(alTail(ops), inM)
		}
	}
}

// Collect incoming edge args per block name across `blks[b..nb)` into `in-m`.
func xaAirR8LrInBlks(blks []any, b int64, nb int64, inM any) any {
	if (b >= nb) {
		return inM
	} else {
		tm := xaAirBlkTerm(alVecRef(blks, b))
		return xaAirR8LrInBlks(
			blks,
			alWrap((b + 1)),
			nb,
			func() any { if (tm == nil) { return inM }; return xaAirR8LrAddOps(xaAirTermArgs(tm), inM) }(),
		)
	}
}

// Verify every `ret` / `tailcall` of `fn` preserves arg-0 root under GFP map `cm`.
// local
func xaAirR8LpresTermsOk(blks []any, b int64, nb int64, self any, lpres any, cm any, sawRet any) any {
	if (b >= nb) {
		return sawRet
	} else {
		tm := xaAirBlkTerm(alVecRef(blks, b))
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		tas := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if alEqual(top, "ret") {
			if (pairp(tas) &&
				(alTail(tas) == nil) &&
				alEq(xaAirVOpTag(alHead(tas)), alSym("var")) &&
				alHas(cm, xaAirVOpArg1(alHead(tas)))) {
				return xaAirR8LpresTermsOk(blks, alWrap((b + 1)), nb, self, lpres, cm, true)
			} else {
				return nil
			}
		} else if (alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) {
			if (pairp(tas) &&
				pairp(alTail(tas)) &&
				alEq(xaAirVOpTag(alHead(tas)), alSym("imm-sym")) &&
				alEq(xaAirVOpTag(nth(1, tas)), alSym("var")) &&
				alTruthy(func() any {
					cn := alStr(xaAirVOpArg1(alHead(tas)))
					return (alEqual(cn, self) || alHas(lpres, cn))
				}()) &&
				alHas(cm, xaAirVOpArg1(nth(1, tas)))) {
				return xaAirR8LpresTermsOk(blks, alWrap((b + 1)), nb, self, lpres, cm, true)
			} else {
				return nil
			}
		} else if (alEqual(top, "jump") ||
			alEqual(top, "br") ||
			alEqual(top, "switch") ||
			alEqual(top, "trap") ||
			alEqual(top, "unreachable")) {
			return xaAirR8LpresTermsOk(blks, alWrap((b + 1)), nb, self, lpres, cm, sawRet)
		} else {
			return nil
		}
	}
}

// Fast pre-filter: true only when `blks` has a packed-vec `set` runtime call or a direct call/tailcall to `lpres`.
// local
func xaAirR8LpresRelBlks(blks []any, b int64, nb int64, i int64, lpres any) bool {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		n := alLen(iv)
		if (i < n) {
			ins := alVecRef(iv, i)
			op := xaAirR8Opstr(ins)
			as := xaAirInstArgs(ins)
			if (alEqual(op, "call.rt") &&
				pairp(as) &&
				alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
				alTruthy(xaAirR8PvecSetRtP(alStr(xaAirVOpArg1(alHead(as)))))) {
				return true
			} else if ((alEqual(op, "call") || alEqual(op, "call.u")) &&
				pairp(as) &&
				alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym")) &&
				alHas(lpres, alStr(xaAirVOpArg1(alHead(as))))) {
				return true
			} else {
				return xaAirR8LpresRelBlks(blks, b, nb, alWrap((i + 1)), lpres)
			}
		} else {
			tm := xaAirBlkTerm(blk)
			top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
			tas := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
			if ((alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) &&
				pairp(tas) &&
				alEq(xaAirVOpTag(alHead(tas)), alSym("imm-sym")) &&
				alHas(lpres, alStr(xaAirVOpArg1(alHead(tas))))) {
				return true
			} else {
				return xaAirR8LpresRelBlks(blks, alWrap((b + 1)), nb, 0, lpres)
			}
		}
	}
}

// Fixpoint passes collecting arg-0 length-preserving functions across `all` (up to `rem` rounds).
// local
func xaAirR8LpresPass(cur any, all any, lpres any, chg any, rem int64) any {
	if (cur == nil) {
		if (alTruthy(chg) && (rem > 1)) {
			return xaAirR8LpresPass(all, all, lpres, nil, alWrap((rem - 1)))
		} else {
			return lpres
		}
	} else {
		fn := alHead(cur)
		nm := alStr(xaAirFnName(fn))
		ps := xaAirFnParams(fn)
		rs := xaAirFnRets(fn)
		blks := xaAirFnBlocks(fn)
		nb := func() any { if vecp(blks) { return alLen(blks) }; return 0 }()
		if (alHas(lpres, nm) ||
			(nb == 0) ||
			(ps == nil) ||
			(!(xaListLen(rs) == 1)) ||
			(!(alEqual(alStr(alHead(rs)), "val"))) ||
			(!(alEqual(alStr(xaAirVParamType(alHead(ps))), "val"))) ||
			(nb > 128) ||
			(!(alTruthy(xaAirR8LpresRelBlks(blks, 0, nb, 0, lpres)))) ||
			(!(alTruthy(xaAirR8HdrCleanBlks(blks, 0, nb, 0))))) {
			return xaAirR8LpresPass(alTail(cur), all, lpres, chg, rem)
		} else {
			p0 := xaAirVParamName(alHead(ps))
			prep := xaAirR8GfpPrep(blks, nb, nm, lpres, xaAirR8LrInBlks(blks, 0, nb, map[any]any{}))
			cm := xaAirR8GfpLoop(nth(0, prep), nth(1, prep), nth(3, prep), alPut(nth(2, prep), p0, true), 0, 32)
			ok := alAnd(
				(alLen(cm) > 0),
				func() any {
					return xaAirR8LpresTermsOk(blks, 0, nb, nm, lpres, cm, nil)
				},
			)
			return xaAirR8LpresPass(
				alTail(cur),
				all,
				func() any { if alTruthy(ok) { return alPut(lpres, nm, true) }; return lpres }(),
				alOr(chg, func() any { return ok }),
				rem,
			)
		}
	}
}

// Collect arg-0 length-preserving functions across `fns` (up to 3 fixpoint rounds).
func xaAirR8CollectHLpres(fns any) any {
	return xaAirR8LpresPass(fns, fns, map[any]any{}, nil, 3)
}

