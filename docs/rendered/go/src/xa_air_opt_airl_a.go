// [Alien pure view (go) | 80 fns, 0 structs | 0 effectful]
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Tag-0 & constant-i64 helpers
// Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
func xaAirOptLOpTag0P(opnd any, tag0M any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-i")) {
			return (alMod(nth(1, opnd), 8) == 0)
		} else if alEq(tag, alSym("var")) {
			return alHas(tag0M, nth(1, opnd))
		} else {
			return nil
		}
	}
}

// Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
func xaAirOptU64Pow2ExpLoop(n any, p any, k any) any {
	if (k > 63) {
		return -1
	} else if (n == p) {
		return k
	} else if (n < p) {
		return -1
	} else {
		return xaAirOptU64Pow2ExpLoop(n, (p * 2), alWrap((k + 1)))
	}
}

// Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
func xaAirOptU64Pow2Exp(n any) any {
	if ((!numberp(n)) || f64p(n) || (n < 2)) {
		return -1
	} else {
		return xaAirOptU64Pow2ExpLoop(n, 2, 1)
	}
}

// Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
func xaAirOptCeilLog2Pair(d any, p any, k any) any {
	if (d < p) {
		return alCons(k, p)
	} else {
		return xaAirOptCeilLog2Pair(d, (p * 2), alWrap((k + 1)))
	}
}

// Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
func xaAirOptU64Wrap(n any) any {
	if (n < 0) {
		return (n + alBigInt("18446744073709551616"))
	} else {
		return n
	}
}

// Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
func xaAirOptI64Wrap(n any) any {
	if (n >= alBigInt("9223372036854775808")) {
		return (n - alBigInt("18446744073709551616"))
	} else {
		return n
	}
}

// Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
func xaAirOptFreshVar(pfx any, id any, valtbl any) any {
	cand := alCat(pfx, alStr(id))
	if ((!(valtbl == nil)) && alHas(valtbl, cand)) {
		return xaAirOptFreshVar(pfx, alWrap((id + 1)), valtbl)
	} else {
		return alCons(cand, alWrap((id + 1)))
	}
}

// Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
func xaAirOptValKind(opnd any, defM any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-nil")) {
			return alSym("k-nil")
		} else if (alEq(tag, alSym("imm-t")) ||
			alEq(tag, alSym("imm-sym")) ||
			alEq(tag, alSym("imm-i")) ||
			alEq(tag, alSym("imm-f")) ||
			alEq(tag, alSym("imm-str")) ||
			alEq(tag, alSym("imm-data"))) {
			return alSym("k-non-nil")
		} else if alEq(tag, alSym("var")) {
			d := alGet(defM, nth(1, opnd))
			if (d == nil) {
				return nil
			} else if alEq(alHead(d), alSym("const-nil")) {
				return alSym("k-nil")
			} else if (alEq(alHead(d), alSym("const-fix")) ||
				alEq(alHead(d), alSym("const-non-nil")) ||
				alEq(alHead(d), alSym("fix-word"))) {
				return alSym("k-non-nil")
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
func xaAirOptMatchEq7Var(opstr any, args any) any {
	if ((alEqual(opstr, "l.eq") || alEqual(opstr, "l.ne")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		(alTail(alTail(args)) == nil)) {
		a0 := nth(0, args)
		a1 := nth(1, args)
		if (alEq(xaAirVOpTag(a0), alSym("var")) &&
			alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
			(xaAirVOpArg1(a1) == 7)) {
			return xaAirVOpArg1(a0)
		} else if (alEq(xaAirVOpTag(a1), alSym("var")) &&
			alEq(xaAirVOpTag(a0), alSym("imm-i")) &&
			(xaAirVOpArg1(a0) == 7)) {
			return xaAirVOpArg1(a1)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
func xaAirOptLOpConstI64(opnd any, ci64M any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-i")) {
			return alCons(true, nth(1, opnd))
		} else if alEq(tag, alSym("var")) {
			return xaSbGet(nth(1, opnd), ci64M)
		} else {
			return nil
		}
	}
}

// Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops (61-bit fast path + full 64-bit bitwise/shift).
func xaAirOptLEvalBin(opstr any, a any, b any) any {
	if (!(alTruthy(xaAirLFixnumFits(a)) && alTruthy(xaAirLFixnumFits(b)))) {
		return xaAirOptLEvalBin64(opstr, a, b)
	} else if alEqual(opstr, "l.add") {
		r := (a + b)
		if alTruthy(xaAirLFixnumFits(r)) {
			return alCons(true, r)
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.sub") {
		r := (a - b)
		if alTruthy(xaAirLFixnumFits(r)) {
			return alCons(true, r)
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.mul") {
		r := (a * b)
		if alTruthy(xaAirLFixnumFits(r)) {
			return alCons(true, r)
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.and") {
		return alCons(true, (a & b))
	} else if alEqual(opstr, "l.or") {
		return alCons(true, (a | b))
	} else if alEqual(opstr, "l.xor") {
		return alCons(true, (a ^ b))
	} else if alEqual(opstr, "l.sar") {
		return alCons(true, alShr(a, (b & 63)))
	} else if alEqual(opstr, "l.shr") {
		if (a >= 0) {
			return alCons(true, alShr(a, (b & 63)))
		} else {
			return xaAirOptLEvalBin64(opstr, a, b)
		}
	} else if alEqual(opstr, "l.shl") {
		s := (b & 63)
		if (s == 0) {
			return alCons(true, a)
		} else if (a == 0) {
			return alCons(true, 0)
		} else if (s > 60) {
			return xaAirOptLEvalBin64(opstr, a, b)
		} else {
			r := (a * xaAirOptPow2Val(s, 1))
			if alTruthy(xaAirLFixnumFits(r)) {
				return alCons(true, r)
			} else {
				return xaAirOptLEvalBin64(opstr, a, b)
			}
		}
	} else {
		return nil
	}
}

// Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
func xaAirOptLEvalCmp(opstr any, a any, b any) any {
	if alEqual(opstr, "l.eq") {
		return alCons(true, (a == b))
	} else if alEqual(opstr, "l.ne") {
		return alCons(true, (!(a == b)))
	} else if alEqual(opstr, "l.lt") {
		return alCons(true, (a < b))
	} else if alEqual(opstr, "l.le") {
		return alCons(true, (a <= b))
	} else if alEqual(opstr, "l.gt") {
		return alCons(true, (a > b))
	} else if alEqual(opstr, "l.ge") {
		return alCons(true, (a >= b))
	} else if alEqual(opstr, "l.ult") {
		return alCons(true, xaAirOptU64Lt(a, b))
	} else if alEqual(opstr, "l.ule") {
		return alCons(true, alOr((a == b), func() any { return xaAirOptU64Lt(a, b) }))
	} else if alEqual(opstr, "l.ugt") {
		return alCons(true, xaAirOptU64Lt(b, a))
	} else if alEqual(opstr, "l.uge") {
		return alCons(true, alOr((a == b), func() any { return xaAirOptU64Lt(b, a) }))
	} else {
		return nil
	}
}

// Returns the static boolean truth value for reflexive integer comparisons (x op x).
func xaAirOptLSameCmpTruth(opstr any) any {
	if (alEqual(opstr, "l.eq") ||
		alEqual(opstr, "l.le") ||
		alEqual(opstr, "l.ge") ||
		alEqual(opstr, "l.ule") ||
		alEqual(opstr, "l.uge")) {
		return alCons(true, true)
	} else if (alEqual(opstr, "l.ne") ||
		alEqual(opstr, "l.lt") ||
		alEqual(opstr, "l.gt") ||
		alEqual(opstr, "l.ult") ||
		alEqual(opstr, "l.ugt")) {
		return alCons(true, nil)
	} else {
		return nil
	}
}

// Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
func xaAirOptLB1FoldInst(dsts any, src any, attrs any, truthP any) any {
	rhs := func() any { if alTruthy(truthP) { return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}} }; return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 1}} }()
	return xaAirMkInst(dsts, "l.eq", rhs, nil, src, attrs)
}

// Recognizes values that have a fixnum fact or are made by l.fix.word, which masks off the tag bits.
func xaAirOptLValHasFixP(opnd any, valtbl any, blocks any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		vn := xaAirVOpArg1(opnd)
		ent := xaAirVValEntry(vn, valtbl)
		if (ent == nil) {
			return nil
		} else if alTruthy(xaAirVHasFactP(nth(2, ent), "fix")) {
			return true
		} else {
			op0 := nth(5, ent)
			op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
			return alOr(
				alEqual(op, "l.fix.word"),
				func() any {
					return alAnd(
						(alEqual(op, "h.refine") || alEqual(op, "h.check")),
						func() any {
							return xaAirVChainHasFactLoop(vn, "fix", valtbl, blocks, map[any]any{}, 0)
						},
					)
				},
			)
		}
	}
}

// Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
func xaAirOptLBinOpP(opstr any) any {
	if ((alLen(opstr) < 3) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		c2 := alAt(opstr, 2)
		if (c2 == 97) {
			return (alEqual(opstr, "l.add") || alEqual(opstr, "l.and"))
		} else if (c2 == 109) {
			return alEqual(opstr, "l.mul")
		} else if (c2 == 111) {
			return alEqual(opstr, "l.or")
		} else if (c2 == 115) {
			return (alEqual(opstr, "l.sub") ||
				alEqual(opstr, "l.shl") ||
				alEqual(opstr, "l.sar") ||
				alEqual(opstr, "l.shr"))
		} else if (c2 == 120) {
			return alEqual(opstr, "l.xor")
		} else {
			return nil
		}
	}
}

// Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
func xaAirOptLCmpOpP(opstr any) any {
	if ((alLen(opstr) < 3) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		c2 := alAt(opstr, 2)
		if (c2 == 101) {
			return alEqual(opstr, "l.eq")
		} else if (c2 == 103) {
			return (alEqual(opstr, "l.gt") || alEqual(opstr, "l.ge"))
		} else if (c2 == 108) {
			return (alEqual(opstr, "l.lt") || alEqual(opstr, "l.le"))
		} else if (c2 == 110) {
			return alEqual(opstr, "l.ne")
		} else if (c2 == 117) {
			return (alEqual(opstr, "l.ult") ||
				alEqual(opstr, "l.ule") ||
				alEqual(opstr, "l.ugt") ||
				alEqual(opstr, "l.uge"))
		} else {
			return nil
		}
	}
}

// Identify comparison results that the native backends already materialize as full-width 0 or 1.
func xaAirOptLCmpResultP(op any, valtbl any) any {
	return alAnd(
		alEq(xaAirVOpTag(op), alSym("var")),
		func() any {
			return func() any {
				defOp := alStr(nth(5, xaAirVValEntry(xaAirVOpArg1(op), valtbl)))
				return alOr(xaAirOptLCmpOpP(defOp), func() any { return alEqual(defOp, "l.fcmp") })
			}()
		},
	)
}

// Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
// including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
func xaAirOptLUnmaskShiftCount(op any, valtbl any, blocks any) any {
	if (!(alEq(xaAirVOpTag(op), alSym("var")))) {
		return op
	} else {
		ent := xaAirVValEntry(xaAirVOpArg1(op), valtbl)
		if (!(alEqual(alStr(nth(5, ent)), "l.and"))) {
			return op
		} else {
			blk := xaAirVBlkAt(blocks, nth(3, ent))
			ins := xaAirVInstAt(xaAirBlkInsts(blk), nth(4, ent))
			args := xaAirInstArgs(ins)
			a := nth(0, args)
			b := nth(1, args)
			if alEqual(a, []any{alSym("imm-i"), 63}) {
				return b
			} else if alEqual(b, []any{alSym("imm-i"), 63}) {
				return a
			} else {
				return op
			}
		}
	}
}

// Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
func xaAirOptRemoveNearbyBlock(ord any, bid any, budget any, prefix any) any {
	if ((ord == nil) || (budget == 0)) {
		return nil
	} else if (alHead(ord) == bid) {
		return alCons(true, xaRevPrepend(prefix, alTail(ord)))
	} else {
		return xaAirOptRemoveNearbyBlock(alTail(ord), bid, alWrap((budget - 1)), alCons(alHead(ord), prefix))
	}
}

// Recognize a hot single-block loop whose body can fall through to the condition.
// Leave the exit immediately after the condition so the only loop branch is the backedge.
func xaAirOptLoopLayoutBody(head any, ord any, blks any, bmap any) any {
	term := xaAirBlkTerm(head)
	args := xaAirTermArgs(term)
	take := nth(1, args)
	if (alEqual(alStr(xaAirTermOp(term)), "br") && (xaAirVOpArg2(take) == nil)) {
		bodyId := alGet(bmap, xaAirVOpArg1(take))
		exitId := alGet(bmap, xaAirVOpArg1(nth(2, args)))
		rest := func() any { if ((bodyId == nil) || (bodyId == 0)) { return nil }; return xaAirOptRemoveNearbyBlock(ord, bodyId, 8, nil) }()
		if (pairp(alTail(rest)) && alEqual(alHead(alTail(rest)), exitId)) {
			body := xaAirVBlkAt(blks, bodyId)
			attrs := xaAirBlkAttrs(body)
			back := xaAirBlkTerm(body)
			if ((xaAirBlkParams(body) == nil) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "cold")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "handler")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "loop-header")))) &&
				alEqual(alStr(xaAirTermOp(back)), "jump") &&
				alEqual(xaAirVOpArg1(alHead(xaAirTermArgs(back))), xaAirBlkName(head))) {
				return alCons(bodyId, alTail(rest))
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

// Rotate native block layout while leaving every CFG edge and its copies in place.
// Record new loop-body alignment in the returned map for the x86-64 emitter.
func xaAirOptLoopLayout(ord any, blks any, bmap any, acc any, alignM any) any {
	if (ord == nil) {
		return alCons(reverse(acc), alignM)
	} else {
		bid := alHead(ord)
		blk := xaAirVBlkAt(blks, bid)
		attrs := xaAirBlkAttrs(blk)
		rot := func() any {
			if ((bid > 0) &&
				pairp(attrs) &&
				alTruthy(xaAirVHasAttrP(attrs, "loop-header")) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "cold")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "handler"))))) {
				return xaAirOptLoopLayoutBody(blk, alTail(ord), blks, bmap)
			} else {
				return nil
			}
		}()
		if (rot == nil) {
			return xaAirOptLoopLayout(alTail(ord), blks, bmap, alCons(bid, acc), alignM)
		} else {
			m := func() any { if (alignM == nil) { return map[any]any{} }; return alignM }()
			return xaAirOptLoopLayout(
				alTail(rot),
				blks,
				bmap,
				alCons(bid, alCons(alHead(rot), acc)),
				alPut(alPut(m, bid, alSym("head")), alHead(rot), alSym("body")),
			)
		}
	}
}

// Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
func xaAirOptLFactFit61P(f any) any {
	if alEqual(f, "fix") {
		return true
	} else if (pairp(f) && alEqual(alHead(f), "range") && pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
		return alAnd(xaAirLFixnumFits(nth(1, f)), func() any { return xaAirLFixnumFits(nth(2, f)) })
	} else {
		return nil
	}
}

// Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
func xaAirOptLFactsFit61P(flist any) any {
	if (flist == nil) {
		return nil
	} else if alTruthy(xaAirOptLFactFit61P(alHead(flist))) {
		return true
	} else {
		return xaAirOptLFactsFit61P(alTail(flist))
	}
}

// Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
func xaAirOptLOpFit61P(opnd any, fit61M any, valtbl any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-i")) {
			return xaAirLFixnumFits(nth(1, opnd))
		} else if alEq(tag, alSym("var")) {
			vn := nth(1, opnd)
			return alOr(alHas(fit61M, vn), func() any { return xaAirOptLFactsFit61P(xaAirVValFacts(vn, valtbl)) })
		} else {
			return nil
		}
	}
}

// Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
func xaAirOptLSrKillsMemP(ins any) any {
	op := xaAirInstOp(ins)
	opstr := alStr(op)
	info := xaAirOpInfo(op)
	if (info == nil) {
		return true
	} else {
		eff := xaAirOptInstEffWithInfo(ins, info)
		return alOr(
			xaAirVAnyCallOpP(opstr),
			func() any {
				return (alEqual(opstr, "h.mv.call") ||
					alEqual(opstr, "l.alloc.fill") ||
					alEqual(opstr, "l.store") ||
					alEqual(opstr, "l.storex") ||
					alEqual(opstr, "l.store.wb") ||
					alEqual(opstr, "l.store.rel") ||
					alEqual(opstr, "l.store.sc") ||
					alEqual(opstr, "l.memcpy") ||
					alEqual(opstr, "l.memset") ||
					alEqual(opstr, "l.tc.store") ||
					alEqual(opstr, "v.store") ||
					alEqual(opstr, "l.cas") ||
					alEqual(opstr, "l.xchg") ||
					alEqual(opstr, "l.xadd") ||
					alEqual(opstr, "l.sys") ||
					alEqual(opstr, "h.arena.enter") ||
					alEqual(opstr, "h.arena.exit") ||
					alEqual(opstr, "h.catch.enter") ||
					alEqual(opstr, "h.catch.exit") ||
					((!(alEqual(opstr, "l.alloc"))) && (!((eff & 130) == 0))))
			},
		)
	}
}

// Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
func xaAirOptLMatchTagValbits(xOp any, defM any) any {
	if (!(alEq(xaAirVOpTag(xOp), alSym("var")))) {
		return nil
	} else {
		dx := alGet(defM, xaAirVOpArg1(xOp))
		if ((!(dx == nil)) &&
			alEq(alHead(dx), alSym("val-bits")) &&
			alEq(xaAirVOpTag(nth(1, dx)), alSym("var"))) {
			dv := alGet(defM, xaAirVOpArg1(nth(1, dx)))
			if ((!(dv == nil)) && alEq(alHead(dv), alSym("tag"))) {
				return alCons(true, nth(2, dv))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
func xaAirOptLMatchAddImm(opstr any, a0 any, a1 any, ca any, cb any, defM any) any {
	if ((alEqual(opstr, "l.add") || alEqual(opstr, "l.sub")) &&
		alEq(xaAirVOpTag(a0), alSym("var")) &&
		(!(cb == nil)) &&
		numberp(alTail(cb)) &&
		(!f64p(alTail(cb)))) {
		da := alGet(defM, xaAirVOpArg1(a0))
		if ((!(da == nil)) && alEq(alHead(da), alSym("add-imm"))) {
			d1 := nth(2, da)
			k2 := alTail(cb)
			comb := func() any { if alEqual(opstr, "l.add") { return (d1 + k2) }; return (d1 - k2) }()
			if ((comb >= -2147483648) && (comb <= 2147483647)) {
				return []any{nth(1, da), comb}
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(opstr, "l.add") &&
		alEq(xaAirVOpTag(a1), alSym("var")) &&
		(!(ca == nil)) &&
		numberp(alTail(ca)) &&
		(!f64p(alTail(ca)))) {
		db := alGet(defM, xaAirVOpArg1(a1))
		if ((!(db == nil)) && alEq(alHead(db), alSym("add-imm"))) {
			comb := (nth(2, db) + alTail(ca))
			if ((comb >= -2147483648) && (comb <= 2147483647)) {
				return []any{nth(1, db), comb}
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

// Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
func xaAirOptLMatchF64Load(args any, valtbl any, defM any, fstoreM any) any {
	mops := xaAirVMemOperands(args)
	mty := nth(0, mops)
	baseOp := nth(1, mops)
	offOp := nth(2, mops)
	if (((mty == nil) || alEqual(alStr(mty), "f64")) &&
		alEq(xaAirVOpTag(baseOp), alSym("var")) &&
		alEq(xaAirVOpTag(offOp), alSym("imm-i"))) {
		bname := xaAirVOpArg1(baseOp)
		loff := xaAirVOpArg1(offOp)
		dh := alGet(fstoreM, bname)
		if ((!(dh == nil)) && (loff == alHead(dh))) {
			return alTail(dh)
		} else {
			dv := alGet(defM, bname)
			if ((!(dv == nil)) &&
				alEq(alHead(dv), alSym("tag")) &&
				alEq(xaAirVOpTag(nth(1, dv)), alSym("var"))) {
				th := alGet(fstoreM, xaAirVOpArg1(nth(1, dv)))
				if ((!(th == nil)) && ((loff + nth(2, dv)) == alHead(th))) {
					return alTail(th)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
func xaAirOptLUpdateFstore(args any, valtbl any, allocM any) any {
	if (allocM == nil) {
		return nil
	} else {
		mops := xaAirVMemOperands(args)
		mty := nth(0, mops)
		baseOp := nth(1, mops)
		offOp := nth(2, mops)
		valOp := nth(3, mops)
		if (((mty == nil) || alEqual(alStr(mty), "f64")) &&
			(!(valOp == nil)) &&
			alEqual(alStr(xaAirVOpType(valOp, valtbl)), "f64") &&
			alEq(xaAirVOpTag(baseOp), alSym("var")) &&
			alEq(xaAirVOpTag(offOp), alSym("imm-i")) &&
			alHas(allocM, xaAirVOpArg1(baseOp))) {
			return alPut(map[any]any{}, xaAirVOpArg1(baseOp), alCons(xaAirVOpArg1(offOp), valOp))
		} else {
			return nil
		}
	}
}

// Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
func xaAirOptLCopyToOp(d0 any, repOp any, d0ty any, valtbl any, tag0M any, ci64M any, defM any, fit61M any, subst any) any {
	isVar := alEq(xaAirVOpTag(repOp), alSym("var"))
	sameTy := alAnd(isVar, func() any { return alEqual(alStr(xaAirVOpType(repOp, valtbl)), d0ty) })
	isI64Imm := (alEqual(d0ty, "i64") && alEq(xaAirVOpTag(repOp), alSym("imm-i")))
	isF64Imm := (alEqual(d0ty, "f64") && alEq(xaAirVOpTag(repOp), alSym("imm-f")))
	canSubst := alOr(sameTy, func() any { return alOr(isI64Imm, func() any { return isF64Imm }) })
	nsubst := func() any { if alTruthy(canSubst) { return alPut(subst, d0, repOp) }; return subst }()
	ntag0 := func() any { if (alEqual(d0ty, "i64") && alTruthy(xaAirOptLOpTag0P(repOp, tag0M))) { return alPut(tag0M, d0, true) }; return tag0M }()
	rc := xaAirOptLOpConstI64(repOp, ci64M)
	nci64 := func() any { if (alEqual(d0ty, "i64") && (!(rc == nil))) { return alPut(ci64M, d0, alTail(rc)) }; return ci64M }()
	ndef := func() any {
		if alTruthy(isVar) {
			d := alGet(defM, xaAirVOpArg1(repOp))
			if (d == nil) {
				return defM
			} else {
				return alPut(defM, d0, d)
			}
		} else {
			return defM
		}
	}()
	nfit := func() any { if (alEqual(d0ty, "i64") && alTruthy(xaAirOptLOpFit61P(repOp, fit61M, valtbl))) { return alPut(fit61M, d0, true) }; return fit61M }()
	return []any{nsubst, ntag0, nci64, ndef, nfit}
}

// Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
// l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
func xaAirOptLEmitUdivremSr(isRem any, dsts any, a0 any, d any, facts any, src any, attrs any, valtbl any, tmpId any, acc any) any {
	p2k := xaAirOptU64Pow2Exp(d)
	if (p2k >= 1) {
		nins := func() any { if alTruthy(isRem) { return xaAirMkInst(dsts, "l.and", []any{a0, []any{alSym("imm-i"), (d - 1)}}, facts, src, attrs) }; return xaAirMkInst(dsts, "l.shr", []any{a0, []any{alSym("imm-i"), p2k}}, facts, src, attrs) }()
		return alCons(alCons(nins, acc), tmpId)
	} else {
		lp := xaAirOptCeilLog2Pair(d, 2, 1)
		l := alHead(lp)
		pL := alTail(lp)
		s := alWrap((l - 1))
		pS := alDiv(pL, 2)
		w64 := alBigInt("18446744073709551616")
		p64s := (w64 * pS)
		r2 := (d - alMod(p64s, d))
		nworst := ((w64 - 1) - alMod(w64, d))
		use2op := ((nworst * r2) < p64s)
		qr := func() any { if alTruthy(isRem) { return xaAirOptFreshVar("_sr_q_", tmpId, valtbl) }; return alCons(nil, tmpId) }()
		qv := alHead(qr)
		id1 := alTail(qr)
		qDsts := func() any { if alTruthy(isRem) { return []any{[]any{qv, "i64"}} }; return dsts }()
		qFacts := func() any { if alTruthy(isRem) { return nil }; return facts }()
		qAttrs := func() any { if alTruthy(isRem) { return nil }; return attrs }()
		qres := func() any {
			if alTruthy(use2op) {
				m2 := (alDiv(p64s, d) + 1)
				tr1 := xaAirOptFreshVar("_sr_t_", id1, valtbl)
				t1 := alHead(tr1)
				id2 := alTail(tr1)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.umulh",
					[]any{a0, []any{alSym("imm-i"), m2}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst(
					qDsts,
					"l.shr",
					[]any{[]any{alSym("var"), t1}, []any{alSym("imm-i"), s}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i2, alCons(i1, acc)), id2)
			} else {
				m1 := (alDiv((w64 * (pL - d)), d) + 1)
				tr1 := xaAirOptFreshVar("_sr_t_", id1, valtbl)
				t1 := alHead(tr1)
				tr2 := xaAirOptFreshVar("_sr_t_", alTail(tr1), valtbl)
				t2 := alHead(tr2)
				tr3 := xaAirOptFreshVar("_sr_t_", alTail(tr2), valtbl)
				t3 := alHead(tr3)
				tr4 := xaAirOptFreshVar("_sr_t_", alTail(tr3), valtbl)
				t4 := alHead(tr4)
				id2 := alTail(tr4)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.umulh",
					[]any{a0, []any{alSym("imm-i"), m1}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst([]any{[]any{t2, "i64"}}, "l.sub", []any{a0, []any{alSym("var"), t1}}, nil, src, nil)
				i3 := xaAirMkInst(
					[]any{[]any{t3, "i64"}},
					"l.shr",
					[]any{[]any{alSym("var"), t2}, []any{alSym("imm-i"), 1}},
					nil,
					src,
					nil,
				)
				i4 := xaAirMkInst(
					[]any{[]any{t4, "i64"}},
					"l.add",
					[]any{[]any{alSym("var"), t1}, []any{alSym("var"), t3}},
					nil,
					src,
					nil,
				)
				i5 := xaAirMkInst(
					qDsts,
					"l.shr",
					[]any{[]any{alSym("var"), t4}, []any{alSym("imm-i"), s}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i5, alCons(i4, alCons(i3, alCons(i2, alCons(i1, acc))))), id2)
			}
		}()
		if (!alTruthy(isRem)) {
			return qres
		} else {
			qdr := xaAirOptFreshVar("_sr_qd_", alTail(qres), valtbl)
			qd := alHead(qdr)
			ir1 := xaAirMkInst(
				[]any{[]any{qd, "i64"}},
				"l.mul",
				[]any{[]any{alSym("var"), qv}, []any{alSym("imm-i"), d}},
				nil,
				src,
				nil,
			)
			ir2 := xaAirMkInst(dsts, "l.sub", []any{a0, []any{alSym("var"), qd}}, facts, src, attrs)
			return alCons(alCons(ir2, alCons(ir1, alHead(qres))), alTail(qdr))
		}
	}
}

// Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
func xaAirOptSdivMagicLoop(d any, anc any, p any, p2 any) any {
	r := alMod(p2, d)
	e := (d - r)
	if ((p >= 127) || ((e * anc) < p2)) {
		return alCons(alWrap((p - 64)), alDiv((p2 + e), d))
	} else {
		return xaAirOptSdivMagicLoop(d, anc, alWrap((p + 1)), (p2 * 2))
	}
}

// Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
func xaAirOptSdivMagic(d any) any {
	h := alBigInt("9223372036854775808")
	anc := ((h - 1) - alMod(h, d))
	return xaAirOptSdivMagicLoop(d, anc, 64, alBigInt("18446744073709551616"))
}

// Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
func xaAirOptTruncSdiv(a any, d any) any {
	if (a >= 0) {
		return alDiv(a, d)
	} else {
		return (0 - alDiv((0 - a), d))
	}
}

// Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
func xaAirOptTruncSrem(a any, d any) any {
	if (a >= 0) {
		return alMod(a, d)
	} else {
		return (0 - alMod((0 - a), d))
	}
}

// Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
// sign-correction sequences (with a - q*d subtraction for remainder).
func xaAirOptLEmitSdivremSr(isRem any, dsts any, a0 any, d any, facts any, src any, attrs any, valtbl any, tmpId any, acc any) any {
	p2k := xaAirOptU64Pow2Exp(d)
	qr := func() any { if alTruthy(isRem) { return xaAirOptFreshVar("_sr_sq_", tmpId, valtbl) }; return alCons(nil, tmpId) }()
	qv := alHead(qr)
	id1 := alTail(qr)
	qDsts := func() any { if alTruthy(isRem) { return []any{[]any{qv, "i64"}} }; return dsts }()
	qFacts := func() any { if alTruthy(isRem) { return nil }; return facts }()
	qAttrs := func() any { if alTruthy(isRem) { return nil }; return attrs }()
	if (p2k >= 1) {
		qres := func() any {
			if (p2k == 1) {
				tr1 := xaAirOptFreshVar("_sr_st_", id1, valtbl)
				t1 := alHead(tr1)
				tr2 := xaAirOptFreshVar("_sr_st_", alTail(tr1), valtbl)
				t2 := alHead(tr2)
				id2 := alTail(tr2)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.shr",
					[]any{a0, []any{alSym("imm-i"), 63}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst([]any{[]any{t2, "i64"}}, "l.add", []any{a0, []any{alSym("var"), t1}}, nil, src, nil)
				i3 := xaAirMkInst(
					qDsts,
					"l.sar",
					[]any{[]any{alSym("var"), t2}, []any{alSym("imm-i"), 1}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i3, alCons(i2, alCons(i1, acc))), id2)
			} else {
				tr1 := xaAirOptFreshVar("_sr_st_", id1, valtbl)
				t1 := alHead(tr1)
				tr2 := xaAirOptFreshVar("_sr_st_", alTail(tr1), valtbl)
				t2 := alHead(tr2)
				tr3 := xaAirOptFreshVar("_sr_st_", alTail(tr2), valtbl)
				t3 := alHead(tr3)
				id2 := alTail(tr3)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.sar",
					[]any{a0, []any{alSym("imm-i"), 63}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst(
					[]any{[]any{t2, "i64"}},
					"l.shr",
					[]any{[]any{alSym("var"), t1}, []any{alSym("imm-i"), alWrap((64 - p2k))}},
					nil,
					src,
					nil,
				)
				i3 := xaAirMkInst([]any{[]any{t3, "i64"}}, "l.add", []any{a0, []any{alSym("var"), t2}}, nil, src, nil)
				i4 := xaAirMkInst(
					qDsts,
					"l.sar",
					[]any{[]any{alSym("var"), t3}, []any{alSym("imm-i"), p2k}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i4, alCons(i3, alCons(i2, alCons(i1, acc)))), id2)
			}
		}()
		if (!alTruthy(isRem)) {
			return qres
		} else {
			qdr := xaAirOptFreshVar("_sr_sqd_", alTail(qres), valtbl)
			qd := alHead(qdr)
			ir1 := xaAirMkInst(
				[]any{[]any{qd, "i64"}},
				"l.shl",
				[]any{[]any{alSym("var"), qv}, []any{alSym("imm-i"), p2k}},
				nil,
				src,
				nil,
			)
			ir2 := xaAirMkInst(dsts, "l.sub", []any{a0, []any{alSym("var"), qd}}, facts, src, attrs)
			return alCons(alCons(ir2, alCons(ir1, alHead(qres))), alTail(qdr))
		}
	} else {
		mg := xaAirOptSdivMagic(d)
		s := alHead(mg)
		ms := xaAirOptI64Wrap(alTail(mg))
		tr0 := xaAirOptFreshVar("_sr_sm_", id1, valtbl)
		t0 := alHead(tr0)
		id2 := alTail(tr0)
		i0 := xaAirMkInst(
			[]any{[]any{t0, "i64"}},
			"l.mulh",
			[]any{a0, []any{alSym("imm-i"), ms}},
			nil,
			src,
			nil,
		)
		acc0 := alCons(i0, acc)
		fixPair := func() any {
			if (ms < 0) {
				tr1 := xaAirOptFreshVar("_sr_sm_", id2, valtbl)
				t1 := alHead(tr1)
				ia := xaAirMkInst([]any{[]any{t1, "i64"}}, "l.add", []any{[]any{alSym("var"), t0}, a0}, nil, src, nil)
				return []any{t1, alCons(ia, acc0), alTail(tr1)}
			} else {
				return []any{t0, acc0, id2}
			}
		}()
		v1 := nth(0, fixPair)
		acc1 := nth(1, fixPair)
		id3 := nth(2, fixPair)
		shPair := func() any {
			if (s > 0) {
				tr2 := xaAirOptFreshVar("_sr_sm_", id3, valtbl)
				t2 := alHead(tr2)
				ish := xaAirMkInst(
					[]any{[]any{t2, "i64"}},
					"l.sar",
					[]any{[]any{alSym("var"), v1}, []any{alSym("imm-i"), s}},
					nil,
					src,
					nil,
				)
				return []any{t2, alCons(ish, acc1), alTail(tr2)}
			} else {
				return []any{v1, acc1, id3}
			}
		}()
		v2 := nth(0, shPair)
		acc2 := nth(1, shPair)
		id4 := nth(2, shPair)
		trs := xaAirOptFreshVar("_sr_ss_", id4, valtbl)
		ts := alHead(trs)
		id5 := alTail(trs)
		isgn := xaAirMkInst(
			[]any{[]any{ts, "i64"}},
			"l.shr",
			[]any{a0, []any{alSym("imm-i"), 63}},
			nil,
			src,
			nil,
		)
		iq := xaAirMkInst(
			qDsts,
			"l.add",
			[]any{[]any{alSym("var"), v2}, []any{alSym("var"), ts}},
			qFacts,
			src,
			qAttrs,
		)
		qres := alCons(alCons(iq, alCons(isgn, acc2)), id5)
		if (!alTruthy(isRem)) {
			return qres
		} else {
			qdr := xaAirOptFreshVar("_sr_sqd_", alTail(qres), valtbl)
			qd := alHead(qdr)
			ir1 := xaAirMkInst(
				[]any{[]any{qd, "i64"}},
				"l.mul",
				[]any{[]any{alSym("var"), qv}, []any{alSym("imm-i"), d}},
				nil,
				src,
				nil,
			)
			ir2 := xaAirMkInst(dsts, "l.sub", []any{a0, []any{alSym("var"), qd}}, facts, src, attrs)
			return alCons(alCons(ir2, alCons(ir1, alHead(qres))), alTail(qdr))
		}
	}
}

// Finds the b1 underlying an i64 zero-extension tested against a bit constant.
func xaAirOptLMatchZextB1(op any, a any, b any, ca any, cb any, defM any) any {
	if (alEqual(op, "l.eq") || alEqual(op, "l.ne")) {
		rhsConst := ((!(cb == nil)) && alEq(xaAirVOpTag(a), alSym("var")))
		lhsConst := ((!(ca == nil)) && alEq(xaAirVOpTag(b), alSym("var")))
		d := func() any {
			if alTruthy(rhsConst) {
				return alGet(defM, xaAirVOpArg1(a))
			} else if alTruthy(lhsConst) {
				return alGet(defM, xaAirVOpArg1(b))
			} else {
				return nil
			}
		}()
		k := func() any { if alTruthy(rhsConst) { return cb }; return ca }()
		if (pairp(d) &&
			alEq(alHead(d), alSym("zext-b1")) &&
			(!(k == nil)) &&
			((alTail(k) == 0) || (alTail(k) == 1))) {
			return alCons(nth(1, d), alEq(alEqual(op, "l.eq"), (alTail(k) == 1)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
func xaAirOptLSrAcc(insts any, i any, ins any, acc any, chg any, newChg any) any {
	if alTruthy(chg) {
		return alCons(ins, acc)
	} else if alTruthy(newChg) {
		return alCons(ins, xaAirOptGvnPrefix(insts, 0, i, nil))
	} else {
		return nil
	}
}

// Carries tag0 through overflow arithmetic without rewriting the instruction.
// local
func xaAirOptLSrOverflow(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, accKeep any, nchgKeep any, opstr any, args any, d0 any) any {
	t0A := xaAirOptLOpTag0P(nth(0, args), tag0M)
	t0B := xaAirOptLOpTag0P(nth(1, args), tag0M)
	isT0 := func() any { if alEqual(opstr, "l.mul.ovf") { return alOr(t0A, func() any { return t0B }) }; return alAnd(t0A, func() any { return t0B }) }()
	ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
	return xaAirOptLSrInsts(
		insts,
		alWrap((i + 1)),
		n,
		valtbl,
		blocks,
		ntag0,
		ci64M,
		cb1M,
		notB1M,
		defM,
		subst,
		ext1,
		tmpId,
		accKeep,
		nchgKeep,
	)
}

// Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
// tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
func xaAirOptLSrInsts(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext any, tmpId any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			nth(0, ext),
			tmpId,
			chg,
			((!(nth(1, ext) == nil)) && alHas(nth(1, ext), "__hcase__")),
		}
	} else {
		orig := alVecRef(insts, i)
		ins := func() any { if (alLen(subst) == 0) { return orig }; return xaAirOptSubstInst(orig, subst) }()
		subChg := (!(alEq(ins, orig)))
		dsts := xaAirInstDsts(ins)
		iop := xaAirInstOp(ins)
		iargs := xaAirInstArgs(ins)
		ifacts := xaAirInstFacts(ins)
		isrc := xaAirInstSrc(ins)
		iattrs := xaAirInstAttrs(ins)
		d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		fit61M := nth(0, ext)
		allocM := nth(1, ext)
		fstoreM := nth(2, ext)
		if (!stringp(d0)) {
			return xaAirOptLSrVoidInst(
				insts,
				i,
				n,
				valtbl,
				blocks,
				tag0M,
				ci64M,
				cb1M,
				notB1M,
				defM,
				subst,
				ext,
				tmpId,
				acc,
				chg,
				iop,
				iargs,
				ifacts,
				isrc,
				iattrs,
				ins,
				subChg,
				fit61M,
				allocM,
				fstoreM,
			)
		} else {
			op := iop
			opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
			olen := alLen(opstr)
			c0 := func() any { if (olen >= 3) { return alAt(opstr, 0) }; return 0 }()
			c2 := func() any { if (olen >= 3) { return alAt(opstr, 2) }; return 0 }()
			args0 := iargs
			count0 := func() any {
				if ((c0 == 108) &&
					(c2 == 115) &&
					(alEqual(opstr, "l.shl") || alEqual(opstr, "l.shr") || alEqual(opstr, "l.sar"))) {
					return nth(1, args0)
				} else {
					return nil
				}
			}()
			count1 := func() any { if (count0 == nil) { return nil }; return xaAirOptLUnmaskShiftCount(count0, valtbl, blocks) }()
			args := func() any { if alEq(count0, count1) { return args0 }; return []any{alHead(args0), xaAirOptSubstOp(count1, subst)} }()
			facts := ifacts
			attrs := iattrs
			subChg_2 := alOr(subChg, func() any { return (!(alEq(args, args0))) })
			ins_2 := func() any { if alEq(args, args0) { return ins }; return xaAirMkInst(dsts, op, args, facts, isrc, attrs) }()
			fstore1 := func() any { if ((!(fstoreM == nil)) && alTruthy(xaAirOptLSrKillsMemP(ins_2))) { return nil }; return fstoreM }()
			ext1 := func() any { if alEq(fstore1, fstoreM) { return ext }; return []any{fit61M, allocM, fstore1} }()
			accKeep := xaAirOptLSrAcc(insts, i, ins_2, acc, chg, subChg_2)
			nchgKeep := alOr(chg, func() any { return subChg_2 })
			if (c0 == 104) {
				return xaAirOptLSrHigh(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					op,
					opstr,
					c2,
					args,
					facts,
					isrc,
					attrs,
					ins_2,
					subChg_2,
					fit61M,
					allocM,
					fstore1,
				)
			} else if (!(c0 == 108)) {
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
					defM,
					subst,
					ext1,
					tmpId,
					accKeep,
					nchgKeep,
				)
			} else if ((c2 == 118) && alEqual(opstr, "l.val.bits") && pairp(args)) {
				return xaAirOptLSrValBits(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					args,
					facts,
					isrc,
					attrs,
					ins_2,
					fit61M,
					allocM,
					fstore1,
				)
			} else if ((c2 == 102) && alEqual(opstr, "l.fix.word") && pairp(args)) {
				return xaAirOptLSrFixWord(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					op,
					args,
					facts,
					isrc,
					attrs,
					ins_2,
					subChg_2,
					fit61M,
				)
			} else if ((c2 == 97) && alEqual(opstr, "l.alloc")) {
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
					defM,
					subst,
					[]any{
						fit61M,
						alPut(func() any { if (allocM == nil) { return map[any]any{} }; return allocM }(), d0, true),
						fstore1,
					},
					tmpId,
					accKeep,
					nchgKeep,
				)
			} else if ((c2 == 116) &&
				alEqual(opstr, "l.tag") &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
				ndef := alPut(defM, d0, []any{alSym("tag"), nth(0, args), xaAirVOpArg1(nth(1, args))})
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
					accKeep,
					nchgKeep,
				)
			} else if ((c2 == 108) &&
				alEqual(opstr, "l.load") &&
				(!(fstore1 == nil)) &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "f64") &&
				pairp(args)) {
				return xaAirOptLSrF64Load(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					args,
					ins_2,
					fit61M,
					fstore1,
				)
			} else if ((c2 == 108) &&
				alEqual(opstr, "l.load") &&
				alTruthy(xaAirVTypeIsP(xaAirVDstType(alHead(dsts)), "i64")) &&
				pairp(alTail(alTail(args))) &&
				alTruthy(xaAirOptLSrLenLoadFit61P(args, valtbl))) {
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
					defM,
					subst,
					[]any{alPut(fit61M, d0, true), allocM, fstore1},
					tmpId,
					accKeep,
					nchgKeep,
				)
			} else if ((c2 == 108) && alEqual(opstr, "l.loadx") && pairp(args)) {
				lxf0 := xaAirOptLFoldLoadxInst(dsts, args, facts, isrc, attrs, ci64M)
				lxf := func() any { if (lxf0 == nil) { return xaWordLFoldLoadxAdd(dsts, args, facts, isrc, attrs, defM) }; return lxf0 }()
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
					defM,
					subst,
					ext1,
					tmpId,
					func() any { if (lxf == nil) { return accKeep }; return xaAirOptLSrAcc(insts, i, lxf, acc, chg, true) }(),
					alOr(nchgKeep, func() any { return (!(lxf == nil)) }),
				)
			} else if ((c2 == 117) &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				(alEqual(opstr, "l.udiv") || alEqual(opstr, "l.urem") || alEqual(opstr, "l.umulh")) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alEqual(alStr(xaAirVOpType(nth(0, args), valtbl)), "i64")) {
				return xaAirOptLSrUnsignedDivrem(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					opstr,
					args,
					facts,
					isrc,
					attrs,
					fit61M,
					allocM,
					fstore1,
				)
			} else if ((c2 == 115) &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				(alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem")) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alEqual(alStr(xaAirVOpType(nth(0, args), valtbl)), "i64")) {
				return xaAirOptLSrSignedDivrem(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					opstr,
					args,
					facts,
					isrc,
					attrs,
					fit61M,
					allocM,
					fstore1,
				)
			} else if (alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alTruthy(xaAirOptLBinOpP(opstr))) {
				return xaAirOptLSrBinop(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					opstr,
					args,
					facts,
					isrc,
					attrs,
					ins_2,
					fit61M,
					allocM,
					fstore1,
				)
			} else if ((alEqual(opstr, "l.add.ovf") || alEqual(opstr, "l.sub.ovf") || alEqual(opstr, "l.mul.ovf")) &&
				pairp(args) &&
				pairp(alTail(args))) {
				return xaAirOptLSrOverflow(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					accKeep,
					nchgKeep,
					opstr,
					args,
					d0,
				)
			} else if (pairp(args) && pairp(alTail(args)) && alTruthy(xaAirOptLCmpOpP(opstr))) {
				return xaAirOptLSrCompare(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					opstr,
					args,
					isrc,
					attrs,
					ins_2,
					fit61M,
				)
			} else if ((c2 == 115) &&
				alEqual(opstr, "l.select") &&
				pairp(args) &&
				pairp(alTail(args)) &&
				pairp(alTail(alTail(args)))) {
				return xaAirOptLSrSelect(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					args,
					ins_2,
					fit61M,
					allocM,
					fstore1,
				)
			} else if ((c2 == 122) &&
				alEqual(opstr, "l.zext") &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				pairp(args)) {
				return xaAirOptLSrZext(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					acc,
					chg,
					accKeep,
					nchgKeep,
					d0,
					dsts,
					args,
					facts,
					isrc,
					attrs,
					fit61M,
					allocM,
					fstore1,
				)
			} else if ((c2 == 115) &&
				alEqual(opstr, "l.sext") &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				pairp(args)) {
				return xaAirOptLSrSext(
					insts,
					i,
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					accKeep,
					nchgKeep,
					d0,
					args,
					fit61M,
					allocM,
					fstore1,
				)
			} else if (alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				pairp(args) &&
				(alEqual(opstr, "l.ctz") || alEqual(opstr, "l.not"))) {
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
					alPut(defM, d0, []any{
						func() any { if alEqual(opstr, "l.ctz") { return alSym("ctz") }; return alSym("not") }(),
						nth(0, args),
					}),
					subst,
					ext1,
					tmpId,
					accKeep,
					nchgKeep,
				)
			} else {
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
					defM,
					subst,
					ext1,
					tmpId,
					accKeep,
					nchgKeep,
				)
			}
		}
	}
}

// Records high-level constant definitions and marks blocks containing h.case.
// local
func xaAirOptLSrHigh(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, op any, opstr any, c2 any, args any, facts any, isrc any, attrs any, ins any, subChg any, fit61M any, allocM any, fstore1 any) any {
	if ((c2 == 99) && alEqual(opstr, "h.const") && pairp(args)) {
		a0 := nth(0, args)
		atag := xaAirVOpTag(a0)
		if (alEq(atag, alSym("imm-i")) && alTruthy(xaAirLFixnumFits(xaAirVOpArg1(a0)))) {
			nval := xaAirVOpArg1(a0)
			nfacts := xaAirOptFactsAdd(facts, "fix")
			fchg := (!(alEqual(nfacts, facts)))
			nins := func() any { if alTruthy(fchg) { return xaAirMkInst(dsts, op, args, nfacts, isrc, attrs) }; return ins }()
			ndef := alPut(defM, d0, []any{alSym("const-fix"), nval})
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
				xaAirOptLSrAcc(insts, i, nins, acc, chg, alOr(subChg, func() any { return fchg })),
				alOr(nchgKeep, func() any { return fchg }),
			)
		} else if alEq(atag, alSym("imm-nil")) {
			ndef := alPut(defM, d0, []any{alSym("const-nil")})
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
				accKeep,
				nchgKeep,
			)
		} else if (alEq(atag, alSym("imm-t")) ||
			alEq(atag, alSym("imm-sym")) ||
			alEq(atag, alSym("imm-i")) ||
			alEq(atag, alSym("imm-f")) ||
			alEq(atag, alSym("imm-str")) ||
			alEq(atag, alSym("imm-data"))) {
			ndef := alPut(defM, d0, []any{alSym("const-non-nil")})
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
				accKeep,
				nchgKeep,
			)
		} else {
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
				defM,
				subst,
				ext1,
				tmpId,
				accKeep,
				nchgKeep,
			)
		}
	} else if ((c2 == 99) && alEqual(opstr, "h.case")) {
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
			defM,
			subst,
			[]any{
				fit61M,
				alPut(func() any { if (allocM == nil) { return map[any]any{} }; return allocM }(), "__hcase__", true),
				fstore1,
			},
			tmpId,
			accKeep,
			nchgKeep,
		)
	} else {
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
			defM,
			subst,
			ext1,
			tmpId,
			accKeep,
			nchgKeep,
		)
	}
}

// Folds fixnum and nil bit patterns and records facts for remaining l.val.bits.
// local
func xaAirOptLSrValBits(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, args any, facts any, isrc any, attrs any, ins any, fit61M any, allocM any, fstore1 any) any {
	a0 := nth(0, args)
	a0IsVar := alEq(xaAirVOpTag(a0), alSym("var"))
	d := func() any { if alTruthy(a0IsVar) { return alGet(defM, xaAirVOpArg1(a0)) }; return nil }()
	if ((!(d == nil)) && alEq(alHead(d), alSym("fix-word"))) {
		wOp := nth(1, d)
		if alTruthy(xaAirOptLOpTag0P(wOp, tag0M)) {
			cr := xaAirOptLCopyToOp(d0, wOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
			next := []any{nth(4, cr), allocM, fstore1}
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
				next,
				tmpId,
				xaAirOptLSrAcc(insts, i, ins, acc, chg, true),
				true,
			)
		} else {
			return xaAirOptLSrInsts(
				insts,
				alWrap((i + 1)),
				n,
				valtbl,
				blocks,
				alPut(tag0M, d0, true),
				ci64M,
				cb1M,
				notB1M,
				alPut(defM, d0, []any{alSym("val-bits"), a0}),
				subst,
				ext1,
				tmpId,
				accKeep,
				nchgKeep,
			)
		}
	} else if ((!(d == nil)) && alEq(alHead(d), alSym("const-fix"))) {
		w := (nth(1, d) * 8)
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), w}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), w})
		nci64 := alPut(ci64M, d0, w)
		ntag0 := alPut(tag0M, d0, true)
		nfit := func() any { if alTruthy(xaAirLFixnumFits(w)) { return alPut(fit61M, d0, true) }; return fit61M }()
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if (alEq(xaAirVOpTag(a0), alSym("imm-nil")) ||
		((!(d == nil)) && alEq(alHead(d), alSym("const-nil")))) {
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), 7}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), 7})
		nci64 := alPut(ci64M, d0, 7)
		nfit := alPut(fit61M, d0, true)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			tag0M,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if alTruthy(xaAirOptLValHasFixP(a0, valtbl, blocks)) {
		ntag0 := alPut(tag0M, d0, true)
		ndef := alPut(defM, d0, []any{alSym("val-bits"), a0})
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
			ci64M,
			cb1M,
			notB1M,
			ndef,
			subst,
			ext1,
			tmpId,
			accKeep,
			nchgKeep,
		)
	} else {
		ndef := alPut(defM, d0, []any{alSym("val-bits"), a0})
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
			accKeep,
			nchgKeep,
		)
	}
}

// Cancels a proven fixnum bit round-trip or records the l.fix.word definition.
// local
func xaAirOptLSrFixWord(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, op any, args any, facts any, isrc any, attrs any, ins any, subChg any, fit61M any) any {
	a0 := nth(0, args)
	a0IsVar := alEq(xaAirVOpTag(a0), alSym("var"))
	d := func() any { if alTruthy(a0IsVar) { return alGet(defM, xaAirVOpArg1(a0)) }; return nil }()
	if ((!(d == nil)) &&
		alEq(alHead(d), alSym("val-bits")) &&
		alTruthy(xaAirOptLValHasFixP(nth(1, d), valtbl, blocks))) {
		xOp := nth(1, d)
		cr := xaAirOptLCopyToOp(d0, xOp, "val", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
			ext1,
			tmpId,
			xaAirOptLSrAcc(insts, i, ins, acc, chg, true),
			true,
		)
	} else if alTruthy(xaAirOptLOpTag0P(a0, tag0M)) {
		hasT0 := xaAirOptTagsHasP(attrs, "tag0")
		nattrs := func() any { if alTruthy(hasT0) { return attrs }; return xaAirOptAttrsSet(attrs, "tag0", true) }()
		nins := func() any { if alTruthy(hasT0) { return ins }; return xaAirMkInst(dsts, op, args, facts, isrc, nattrs) }()
		ndef := alPut(defM, d0, []any{alSym("fix-word"), a0})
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
			xaAirOptLSrAcc(insts, i, nins, acc, chg, alOr(subChg, func() any { return (!alTruthy(hasT0)) })),
			alOr(nchgKeep, func() any { return (!alTruthy(hasT0)) }),
		)
	} else {
		ndef := alPut(defM, d0, []any{alSym("fix-word"), a0})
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
			accKeep,
			nchgKeep,
		)
	}
}

// Forwards a tracked f64 box store to a matching load when available.
// local
func xaAirOptLSrF64Load(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, args any, ins any, fit61M any, fstore1 any) any {
	fwd := xaAirOptLMatchF64Load(args, valtbl, defM, fstore1)
	if (fwd == nil) {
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
			defM,
			subst,
			ext1,
			tmpId,
			accKeep,
			nchgKeep,
		)
	} else {
		cr := xaAirOptLCopyToOp(d0, fwd, "f64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
			ext1,
			tmpId,
			xaAirOptLSrAcc(insts, i, ins, acc, chg, true),
			true,
		)
	}
}

// Folds or lowers unsigned division and remainder by supported positive constants.
// local
func xaAirOptLSrUnsignedDivrem(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, opstr any, args any, facts any, isrc any, attrs any, fit61M any, allocM any, fstore1 any) any {
	a0 := nth(0, args)
	a1 := nth(1, args)
	ca := xaAirOptLOpConstI64(a0, ci64M)
	cb := xaAirOptLOpConstI64(a1, ci64M)
	d := func() any { if (cb == nil) { return nil }; return alTail(cb) }()
	dOk := ((!(d == nil)) && numberp(d) && (!f64p(d)) && (d > 0) && (d < alBigInt("18446744073709551616")))
	isRem := alEqual(opstr, "l.urem")
	if alEqual(opstr, "l.umulh") {
		return xaWordLSrUmulhStep(
			insts,
			i,
			n,
			valtbl,
			blocks,
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			ext1,
			tmpId,
			acc,
			chg,
			accKeep,
			nchgKeep,
			d0,
			dsts,
			a0,
			a1,
			ca,
			cb,
			facts,
			isrc,
			attrs,
			fit61M,
			allocM,
			fstore1,
		)
	} else if (!alTruthy(dOk)) {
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
			defM,
			subst,
			ext1,
			tmpId,
			accKeep,
			nchgKeep,
		)
	} else if ((!(ca == nil)) &&
		numberp(alTail(ca)) &&
		(!f64p(alTail(ca))) &&
		(xaAirOptU64Wrap(alTail(ca)) >= 0) &&
		(xaAirOptU64Wrap(alTail(ca)) < alBigInt("18446744073709551616"))) {
		ua := xaAirOptU64Wrap(alTail(ca))
		urv := func() any { if alTruthy(isRem) { return alMod(ua, d) }; return alDiv(ua, d) }()
		rv := xaAirOptI64Wrap(urv)
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
		nci64 := alPut(ci64M, d0, rv)
		ntag0 := func() any { if (alMod(rv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }()
		nfit := func() any { if alTruthy(xaAirLFixnumFits(rv)) { return alPut(fit61M, d0, true) }; return fit61M }()
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if (d == 1) {
		if alTruthy(isRem) {
			nins := xaAirMkInst(
				dsts,
				"l.add",
				[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
				facts,
				isrc,
				attrs,
			)
			nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
			nci64 := alPut(ci64M, d0, 0)
			ntag0 := alPut(tag0M, d0, true)
			nfit := alPut(fit61M, d0, true)
			return xaAirOptLSrInsts(
				insts,
				alWrap((i + 1)),
				n,
				valtbl,
				blocks,
				ntag0,
				nci64,
				cb1M,
				notB1M,
				defM,
				nsubst,
				[]any{nfit, allocM, fstore1},
				tmpId,
				xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
				true,
			)
		} else {
			nins := xaAirMkInst(dsts, "l.add", []any{a0, []any{alSym("imm-i"), 0}}, facts, isrc, attrs)
			cr := xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
				xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
				true,
			)
		}
	} else {
		acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
		sr := xaAirOptLEmitUdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0)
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
			defM,
			subst,
			ext1,
			alTail(sr),
			alHead(sr),
			true,
		)
	}
}

// Folds or lowers signed division and remainder by supported positive constants.
// local
func xaAirOptLSrSignedDivrem(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, opstr any, args any, facts any, isrc any, attrs any, fit61M any, allocM any, fstore1 any) any {
	a0 := nth(0, args)
	a1 := nth(1, args)
	ca := xaAirOptLOpConstI64(a0, ci64M)
	cb := xaAirOptLOpConstI64(a1, ci64M)
	d := func() any { if (cb == nil) { return nil }; return xaAirOptI64Wrap(alTail(cb)) }()
	dOk := ((!(d == nil)) && numberp(d) && (!f64p(d)) && (d > 0) && (d < alBigInt("9223372036854775808")))
	isRem := alEqual(opstr, "l.srem")
	if (!alTruthy(dOk)) {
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
			defM,
			subst,
			ext1,
			tmpId,
			accKeep,
			nchgKeep,
		)
	} else if ((!(ca == nil)) && numberp(alTail(ca)) && (!f64p(alTail(ca)))) {
		sa := xaAirOptI64Wrap(alTail(ca))
		rv := func() any { if alTruthy(isRem) { return xaAirOptTruncSrem(sa, d) }; return xaAirOptTruncSdiv(sa, d) }()
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
		nci64 := alPut(ci64M, d0, rv)
		ntag0 := func() any { if (alMod(rv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }()
		nfit := func() any { if alTruthy(xaAirLFixnumFits(rv)) { return alPut(fit61M, d0, true) }; return fit61M }()
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if (d == 1) {
		if alTruthy(isRem) {
			nins := xaAirMkInst(
				dsts,
				"l.add",
				[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
				facts,
				isrc,
				attrs,
			)
			nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
			nci64 := alPut(ci64M, d0, 0)
			ntag0 := alPut(tag0M, d0, true)
			nfit := alPut(fit61M, d0, true)
			return xaAirOptLSrInsts(
				insts,
				alWrap((i + 1)),
				n,
				valtbl,
				blocks,
				ntag0,
				nci64,
				cb1M,
				notB1M,
				defM,
				nsubst,
				[]any{nfit, allocM, fstore1},
				tmpId,
				xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
				true,
			)
		} else {
			nins := xaAirMkInst(dsts, "l.add", []any{a0, []any{alSym("imm-i"), 0}}, facts, isrc, attrs)
			cr := xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
				xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
				true,
			)
		}
	} else {
		acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
		sr := xaAirOptLEmitSdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0)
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
			defM,
			subst,
			ext1,
			alTail(sr),
			alHead(sr),
			true,
		)
	}
}

// Tracks tag0, defining operations, and fit61 on binops left unchanged.
// local
func xaAirOptLSrBinopFacts(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, accKeep any, nchgKeep any, d0 any, opstr any, fit61M any, allocM any, fstore1 any, a0 any, a1 any, ca any, cb any) any {
	isT0 := func() any {
		if alEqual(opstr, "l.shl") {
			return alOr(
				alAnd(
					(!(cb == nil)),
					func() any {
						return alAnd(xaAirLFixnumFits(alTail(cb)), func() any { return ((alTail(cb) & 63) >= 3) })
					},
				),
				func() any {
					return xaAirOptLOpTag0P(a0, tag0M)
				},
			)
		} else if (alEqual(opstr, "l.mul") || alEqual(opstr, "l.and")) {
			return alOr(
				xaAirOptLOpTag0P(a0, tag0M),
				func() any {
					return alOr(
						xaAirOptLOpTag0P(a1, tag0M),
						func() any {
							return (((!(ca == nil)) && (alMod(alTail(ca), 8) == 0)) ||
								((!(cb == nil)) && (alMod(alTail(cb), 8) == 0)))
						},
					)
				},
			)
		} else if (alEqual(opstr, "l.add") ||
			alEqual(opstr, "l.sub") ||
			alEqual(opstr, "l.or") ||
			alEqual(opstr, "l.xor")) {
			return alAnd(xaAirOptLOpTag0P(a0, tag0M), func() any { return xaAirOptLOpTag0P(a1, tag0M) })
		} else {
			return nil
		}
	}()
	ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
	ndef := func() any {
		if (alEqual(opstr, "l.shl") && (!(cb == nil)) && alTruthy(xaAirLFixnumFits(alTail(cb)))) {
			sh := (alTail(cb) & 63)
			if (sh == 3) {
				return alPut(alPut(defM, d0, []any{alSym("shl"), a0, sh}), "!s3!", true)
			} else {
				return alPut(defM, d0, []any{alSym("shl"), a0, sh})
			}
		} else if (alEqual(opstr, "l.add") &&
			alEq(xaAirVOpTag(a0), alSym("var")) &&
			(!(cb == nil)) &&
			numberp(alTail(cb)) &&
			(!f64p(alTail(cb))) &&
			alEqual(alStr(xaAirVOpType(a0, valtbl)), "i64")) {
			return alPut(defM, d0, []any{alSym("add-imm"), a0, alTail(cb)})
		} else if (alEqual(opstr, "l.add") &&
			alEq(xaAirVOpTag(a1), alSym("var")) &&
			(!(ca == nil)) &&
			numberp(alTail(ca)) &&
			(!f64p(alTail(ca))) &&
			alEqual(alStr(xaAirVOpType(a1, valtbl)), "i64")) {
			return alPut(defM, d0, []any{alSym("add-imm"), a1, alTail(ca)})
		} else if (alEqual(opstr, "l.sub") &&
			alEq(xaAirVOpTag(a0), alSym("var")) &&
			(!(cb == nil)) &&
			numberp(alTail(cb)) &&
			(!f64p(alTail(cb))) &&
			alEqual(alStr(xaAirVOpType(a0, valtbl)), "i64")) {
			return alPut(defM, d0, []any{alSym("add-imm"), a0, (0 - alTail(cb))})
		} else {
			return xaAirOptLSrRecordBitDef(defM, d0, opstr, a0, a1, ca, cb, valtbl)
		}
	}()
	isF61 := func() any {
		if alEqual(opstr, "l.sar") {
			return alAnd(
				(!(cb == nil)),
				func() any {
					return alAnd(xaAirLFixnumFits(alTail(cb)), func() any { return ((alTail(cb) & 63) >= 3) })
				},
			)
		} else if alEqual(opstr, "l.shr") {
			return alAnd(
				(!(cb == nil)),
				func() any {
					return alAnd(xaAirLFixnumFits(alTail(cb)), func() any { return ((alTail(cb) & 63) >= 4) })
				},
			)
		} else if alEqual(opstr, "l.and") {
			return alOr(
				((!(ca == nil)) && (alTail(ca) >= 0) && (alTail(ca) <= 1152921504606846975)),
				func() any {
					return alOr(
						((!(cb == nil)) && (alTail(cb) >= 0) && (alTail(cb) <= 1152921504606846975)),
						func() any {
							return alAnd(
								xaAirOptLOpFit61P(a0, fit61M, valtbl),
								func() any {
									return xaAirOptLOpFit61P(a1, fit61M, valtbl)
								},
							)
						},
					)
				},
			)
		} else if (alEqual(opstr, "l.or") || alEqual(opstr, "l.xor")) {
			return alAnd(
				xaAirOptLOpFit61P(a0, fit61M, valtbl),
				func() any {
					return xaAirOptLOpFit61P(a1, fit61M, valtbl)
				},
			)
		} else {
			return nil
		}
	}()
	nfit := func() any { if alTruthy(isF61) { return alPut(fit61M, d0, true) }; return fit61M }()
	next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
	return xaAirOptLSrInsts(
		insts,
		alWrap((i + 1)),
		n,
		valtbl,
		blocks,
		ntag0,
		ci64M,
		cb1M,
		notB1M,
		ndef,
		subst,
		next,
		tmpId,
		accKeep,
		nchgKeep,
	)
}

// Applies tag and shift rewrites before falling back to binop fact tracking.
// local
func xaAirOptLSrBinopBits(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, opstr any, facts any, isrc any, attrs any, ins any, fit61M any, allocM any, fstore1 any, a0 any, a1 any, ca any, cb any) any {
	if (alEqual(opstr, "l.and") &&
		(((!(cb == nil)) && (alTail(cb) == 7) && (!(xaAirOptLMatchTagValbits(a0, defM) == nil))) ||
			((!(ca == nil)) && (alTail(ca) == 7) && (!(xaAirOptLMatchTagValbits(a1, defM) == nil))))) {
		tv := func() any { if ((!(cb == nil)) && (alTail(cb) == 7)) { return xaAirOptLMatchTagValbits(a0, defM) }; return xaAirOptLMatchTagValbits(a1, defM) }()
		rv := alTail(tv)
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
		nci64 := alPut(ci64M, d0, rv)
		nfit := alPut(fit61M, d0, true)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			tag0M,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if (alEqual(opstr, "l.and") &&
		(((!(cb == nil)) &&
				(alTail(cb) >= 0) &&
				(alTail(cb) <= 7) &&
				alTruthy(xaAirOptLOpTag0P(a0, tag0M))) ||
			((!(ca == nil)) &&
				(alTail(ca) >= 0) &&
				(alTail(ca) <= 7) &&
				alTruthy(xaAirOptLOpTag0P(a1, tag0M))))) {
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
		nci64 := alPut(ci64M, d0, 0)
		ntag0 := alPut(tag0M, d0, true)
		nfit := alPut(fit61M, d0, true)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if (alEqual(opstr, "l.sar") &&
		(!(cb == nil)) &&
		(alTail(cb) == 3) &&
		alEq(xaAirVOpTag(a0), alSym("var")) &&
		alTruthy(func() any {
			da0 := alGet(defM, xaAirVOpArg1(a0))
			return alAnd(
				(!(da0 == nil)),
				func() any {
					return alAnd(
						alEq(alHead(da0), alSym("shl")),
						func() any {
							return alAnd((nth(2, da0) == 3), func() any { return xaAirOptLOpFit61P(nth(1, da0), fit61M, valtbl) })
						},
					)
				},
			)
		}())) {
		xOp := nth(1, alGet(defM, xaAirVOpArg1(a0)))
		cr := xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
	} else if (alEqual(opstr, "l.sar") &&
		(!(cb == nil)) &&
		(alTail(cb) == 3) &&
		(!(xaAirOptLMatchSar3Add(a0, defM, valtbl, blocks) == nil))) {
		mr := xaAirOptLMatchSar3Add(a0, defM, valtbl, blocks)
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{alHead(mr), []any{alSym("imm-i"), alTail(mr)}},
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
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			alPut(defM, d0, []any{alSym("add-imm"), alHead(mr), alTail(mr)}),
			subst,
			[]any{alPut(fit61M, d0, true), allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if (alEqual(opstr, "l.mul") &&
		(((!(cb == nil)) && (xaAirOptPow2Exp(alTail(cb)) >= 1)) ||
			((!(ca == nil)) && (xaAirOptPow2Exp(alTail(ca)) >= 1)))) {
		rightP := ((!(cb == nil)) && (xaAirOptPow2Exp(alTail(cb)) >= 1))
		xOp := func() any { if alTruthy(rightP) { return a0 }; return a1 }()
		k := xaAirOptPow2Exp(func() any { if alTruthy(rightP) { return alTail(cb) }; return alTail(ca) }())
		nins := xaAirMkInst(dsts, "l.shl", []any{xOp, []any{alSym("imm-i"), k}}, facts, isrc, attrs)
		isT0 := alOr((k >= 3), func() any { return xaAirOptLOpTag0P(xOp, tag0M) })
		ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
		ndef := alPut(defM, d0, []any{alSym("shl"), xOp, k})
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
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
	} else if (!(xaAirOptLMatchMulK(opstr, a0, a1, ca, cb, defM, tag0M) == nil)) {
		return xaAirOptLSrMulK(
			insts,
			i,
			n,
			valtbl,
			blocks,
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			ext1,
			tmpId,
			acc,
			chg,
			d0,
			dsts,
			facts,
			isrc,
			attrs,
			xaAirOptLMatchMulK(opstr, a0, a1, ca, cb, defM, tag0M),
		)
	} else if (!(xaAirOptLMatchBitReassoc(opstr, a0, a1, ca, cb, defM, tag0M) == nil)) {
		br := xaAirOptLMatchBitReassoc(opstr, a0, a1, ca, cb, defM, tag0M)
		bk := alHead(br)
		bx := nth(1, br)
		bv := nth(2, br)
		if alEq(bk, alSym("const")) {
			nins := xaAirMkInst(
				dsts,
				"l.add",
				[]any{[]any{alSym("imm-i"), bv}, []any{alSym("imm-i"), 0}},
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
				func() any { if (alMod(bv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }(),
				alPut(ci64M, d0, bv),
				cb1M,
				notB1M,
				defM,
				alPut(subst, d0, []any{alSym("imm-i"), bv}),
				[]any{
					func() any { if alTruthy(xaAirLFixnumFits(bv)) { return alPut(fit61M, d0, true) }; return fit61M }(),
					allocM,
					fstore1,
				},
				tmpId,
				xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
				true,
			)
		} else if alEq(bk, alSym("copy")) {
			cr := xaAirOptLCopyToOp(d0, bx, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
		} else {
			nins := xaAirMkInst(dsts, opstr, []any{bx, []any{alSym("imm-i"), bv}}, facts, isrc, attrs)
			ndef := xaAirOptLSrRecordBitDef(
				defM,
				d0,
				opstr,
				bx,
				[]any{alSym("imm-i"), bv},
				nil,
				alCons(true, bv),
				valtbl,
			)
			nt0 := func() any { if ((alEqual(opstr, "l.shl") && (bv >= 3)) || (alEqual(opstr, "l.and") && (alMod(bv, 8) == 0))) { return alPut(tag0M, d0, true) }; return tag0M }()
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
	} else if (!(xaAirOptLMatchCtzBit(opstr, a0, a1, defM, valtbl) == nil)) {
		cm := xaAirOptLMatchCtzBit(opstr, a0, a1, defM, valtbl)
		wOp := alTail(cm)
		tr := xaAirOptFreshVar("_sr_bt_", tmpId, valtbl)
		tv := alHead(tr)
		i1 := xaAirMkInst(
			[]any{[]any{tv, "i64"}},
			func() any { if alEq(alHead(cm), alSym("set-low0")) { return "l.add" }; return "l.sub" }(),
			[]any{wOp, []any{alSym("imm-i"), 1}},
			nil,
			isrc,
			nil,
		)
		i2 := xaAirMkInst(dsts, opstr, []any{wOp, []any{alSym("var"), tv}}, facts, isrc, attrs)
		acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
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
			defM,
			subst,
			ext1,
			alTail(tr),
			alCons(i2, alCons(i1, acc0)),
			true,
		)
	} else {
		return xaAirOptLSrBinopFacts(
			insts,
			i,
			n,
			valtbl,
			blocks,
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			ext1,
			tmpId,
			accKeep,
			nchgKeep,
			d0,
			opstr,
			fit61M,
			allocM,
			fstore1,
			a0,
			a1,
			ca,
			cb,
		)
	}
}

// Folds raw integer binops and applies algebraic identities and reassociation first.
// local
func xaAirOptLSrBinop(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, opstr any, args any, facts any, isrc any, attrs any, ins any, fit61M any, allocM any, fstore1 any) any {
	a0 := nth(0, args)
	a1 := nth(1, args)
	ca := xaAirOptLOpConstI64(a0, ci64M)
	cb := xaAirOptLOpConstI64(a1, ci64M)
	cfold := func() any { if ((!(ca == nil)) && (!(cb == nil))) { return xaAirOptLEvalBin(opstr, alTail(ca), alTail(cb)) }; return nil }()
	addRe := func() any { if ((cfold == nil) && (alEqual(opstr, "l.add") || alEqual(opstr, "l.sub"))) { return xaAirOptLMatchAddImm(opstr, a0, a1, ca, cb, defM) }; return nil }()
	if (!(cfold == nil)) {
		rv := alTail(cfold)
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
		nci64 := alPut(ci64M, d0, rv)
		ntag0 := func() any { if (alMod(rv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }()
		nfit := func() any { if alTruthy(xaAirLFixnumFits(rv)) { return alPut(fit61M, d0, true) }; return fit61M }()
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if ((alEqual(opstr, "l.mul") &&
			(((!(ca == nil)) && (alTail(ca) == 0)) || ((!(cb == nil)) && (alTail(cb) == 0)))) ||
		(alEqual(opstr, "l.and") &&
			(((!(ca == nil)) && (alTail(ca) == 0)) || ((!(cb == nil)) && (alTail(cb) == 0)))) ||
		((alEqual(opstr, "l.sub") || alEqual(opstr, "l.xor")) &&
			alEq(xaAirVOpTag(a0), alSym("var")) &&
			alEq(xaAirVOpTag(a1), alSym("var")) &&
			alEqual(xaAirVOpArg1(a0), xaAirVOpArg1(a1)))) {
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
		nci64 := alPut(ci64M, d0, 0)
		ntag0 := alPut(tag0M, d0, true)
		nfit := alPut(fit61M, d0, true)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			ntag0,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else if (((alEqual(opstr, "l.add") ||
				alEqual(opstr, "l.sub") ||
				alEqual(opstr, "l.or") ||
				alEqual(opstr, "l.xor")) &&
			(!(cb == nil)) &&
			(alTail(cb) == 0)) ||
		((alEqual(opstr, "l.shl") || alEqual(opstr, "l.sar") || alEqual(opstr, "l.shr")) &&
			(!(cb == nil)) &&
			alTruthy(xaAirLFixnumFits(alTail(cb))) &&
			((alTail(cb) & 63) == 0)) ||
		(alEqual(opstr, "l.mul") && (!(cb == nil)) && (alTail(cb) == 1)) ||
		(alEqual(opstr, "l.and") && (!(cb == nil)) && (alTail(cb) == -1)) ||
		((alEqual(opstr, "l.and") || alEqual(opstr, "l.or")) &&
			alEq(xaAirVOpTag(a0), alSym("var")) &&
			alEq(xaAirVOpTag(a1), alSym("var")) &&
			alEqual(xaAirVOpArg1(a0), xaAirVOpArg1(a1)))) {
		cr := xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
	} else if (((alEqual(opstr, "l.add") || alEqual(opstr, "l.or") || alEqual(opstr, "l.xor")) &&
			(!(ca == nil)) &&
			(alTail(ca) == 0)) ||
		(alEqual(opstr, "l.mul") && (!(ca == nil)) && (alTail(ca) == 1)) ||
		(alEqual(opstr, "l.and") && (!(ca == nil)) && (alTail(ca) == -1))) {
		cr := xaAirOptLCopyToOp(d0, a1, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
	} else if (!(addRe == nil)) {
		xOp := nth(0, addRe)
		comb := nth(1, addRe)
		if (comb == 0) {
			cr := xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
		} else {
			useSub := ((comb < 0) && (comb >= -2147483647))
			nins := func() any { if alTruthy(useSub) { return xaAirMkInst(dsts, "l.sub", []any{xOp, []any{alSym("imm-i"), (0 - comb)}}, facts, isrc, attrs) }; return xaAirMkInst(dsts, "l.add", []any{xOp, []any{alSym("imm-i"), comb}}, facts, isrc, attrs) }()
			isT0 := alAnd(xaAirOptLOpTag0P(xOp, tag0M), func() any { return (alMod(comb, 8) == 0) })
			ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
			ndef := alPut(defM, d0, []any{alSym("add-imm"), xOp, comb})
			return xaAirOptLSrInsts(
				insts,
				alWrap((i + 1)),
				n,
				valtbl,
				blocks,
				ntag0,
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
	} else {
		return xaAirOptLSrBinopBits(
			insts,
			i,
			n,
			valtbl,
			blocks,
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			ext1,
			tmpId,
			acc,
			chg,
			accKeep,
			nchgKeep,
			d0,
			dsts,
			opstr,
			facts,
			isrc,
			attrs,
			ins,
			fit61M,
			allocM,
			fstore1,
			a0,
			a1,
			ca,
			cb,
		)
	}
}

// Folds integer comparisons and tracks direct or negated b1 equivalents.
// local
func xaAirOptLSrCompare(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, opstr any, args any, isrc any, attrs any, ins any, fit61M any) any {
	a0 := nth(0, args)
	a1 := nth(1, args)
	ca := xaAirOptLOpConstI64(a0, ci64M)
	cb := xaAirOptLOpConstI64(a1, ci64M)
	res := func() any {
		if (alEq(xaAirVOpTag(a0), alSym("var")) &&
			alEq(xaAirVOpTag(a1), alSym("var")) &&
			alEqual(xaAirVOpArg1(a0), xaAirVOpArg1(a1))) {
			return xaAirOptLSameCmpTruth(opstr)
		} else if ((!(ca == nil)) &&
			(!(cb == nil)) &&
			alTruthy(xaAirLFixnumFits(alTail(ca))) &&
			alTruthy(xaAirLFixnumFits(alTail(cb)))) {
			return xaAirOptLEvalCmp(opstr, alTail(ca), alTail(cb))
		} else {
			return nil
		}
	}()
	if (!(res == nil)) {
		truth := alTail(res)
		nins := xaAirOptLB1FoldInst(dsts, isrc, attrs, truth)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			tag0M,
			ci64M,
			alPut(cb1M, d0, func() any { if alTruthy(truth) { return alSym("true") }; return alSym("false") }()),
			notB1M,
			defM,
			subst,
			ext1,
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	} else {
		zb := xaAirOptLMatchZextB1(opstr, a0, a1, ca, cb, defM)
		eq7v := func() any { if (zb == nil) { return xaAirOptMatchEq7Var(opstr, args) }; return nil }()
		vb := func() any { if (eq7v == nil) { return nil }; return alGet(defM, eq7v) }()
		selOp := func() any {
			if ((!(vb == nil)) &&
				alEq(alHead(vb), alSym("val-bits")) &&
				alEq(xaAirVOpTag(nth(1, vb)), alSym("var"))) {
				return alGet(defM, xaAirVOpArg1(nth(1, vb)))
			} else {
				return nil
			}
		}()
		shl3R := func() any { if ((zb == nil) && (selOp == nil) && (alLen(opstr) == 4) && alHas(defM, "!s3!")) { return xaAirOptLSrCmpShl3(opstr, a0, a1, ca, cb, attrs, defM, fit61M, valtbl, blocks) }; return nil }()
		defM1 := func() any { if pairp(shl3R) { return alHead(shl3R) }; return defM }()
		shl3 := func() any { if pairp(shl3R) { return alTail(shl3R) }; return nil }()
		if (pairp(zb) && alTruthy(alTail(zb))) {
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
				defM,
				alPut(subst, d0, alHead(zb)),
				ext1,
				tmpId,
				xaAirOptLSrAcc(insts, i, ins, acc, chg, true),
				true,
			)
		} else if pairp(zb) {
			return xaAirOptLSrInsts(
				insts,
				alWrap((i + 1)),
				n,
				valtbl,
				blocks,
				tag0M,
				ci64M,
				cb1M,
				alPut(notB1M, d0, alHead(zb)),
				defM,
				subst,
				ext1,
				tmpId,
				accKeep,
				nchgKeep,
			)
		} else if ((!(selOp == nil)) &&
			alEq(alHead(selOp), alSym("select-bool")) &&
			alEq(xaAirVOpTag(nth(1, selOp)), alSym("var"))) {
			flagOp := nth(1, selOp)
			tIsNil := nth(2, selOp)
			isEq := alEqual(opstr, "l.eq")
			if alEq(isEq, tIsNil) {
				cr := xaAirOptLCopyToOp(d0, flagOp, "b1", valtbl, tag0M, ci64M, defM, fit61M, subst)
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
					ext1,
					tmpId,
					xaAirOptLSrAcc(insts, i, ins, acc, chg, true),
					true,
				)
			} else {
				return xaAirOptLSrInsts(
					insts,
					alWrap((i + 1)),
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					alPut(notB1M, d0, flagOp),
					defM,
					subst,
					ext1,
					tmpId,
					accKeep,
					nchgKeep,
				)
			}
		} else if (pairp(shl3) && alEq(alHead(shl3), alSym("const"))) {
			return xaAirOptLSrInsts(
				insts,
				alWrap((i + 1)),
				n,
				valtbl,
				blocks,
				tag0M,
				ci64M,
				alPut(cb1M, d0, func() any { if alTruthy(alTail(shl3)) { return alSym("true") }; return alSym("false") }()),
				notB1M,
				defM1,
				subst,
				ext1,
				tmpId,
				xaAirOptLSrAcc(insts, i, xaAirOptLB1FoldInst(dsts, isrc, nil, alTail(shl3)), acc, chg, true),
				true,
			)
		} else if (pairp(shl3) && alEq(alHead(shl3), alSym("cmp"))) {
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
				defM1,
				subst,
				ext1,
				tmpId,
				xaAirOptLSrAcc(
					insts,
					i,
					xaAirMkInst(dsts, nth(1, shl3), []any{nth(2, shl3), nth(3, shl3)}, nil, isrc, nil),
					acc,
					chg,
					true,
				),
				true,
			)
		} else {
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
				defM1,
				subst,
				ext1,
				tmpId,
				accKeep,
				nchgKeep,
			)
		}
	}
}

// Eliminates constant selects or records boolean and fit61 facts about their arms.
// local
func xaAirOptLSrSelect(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, args any, ins any, fit61M any, allocM any, fstore1 any) any {
	cOp := nth(0, args)
	cv := func() any { if alEq(xaAirVOpTag(cOp), alSym("var")) { return alGet(cb1M, xaAirVOpArg1(cOp)) }; return nil }()
	if (!(cv == nil)) {
		arm := func() any { if alEq(cv, alSym("true")) { return nth(1, args) }; return nth(2, args) }()
		cr := xaAirOptLCopyToOp(
			d0,
			arm,
			alStr(xaAirVDstType(alHead(dsts))),
			valtbl,
			tag0M,
			ci64M,
			defM,
			fit61M,
			subst,
		)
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
	} else {
		tk := xaAirOptValKind(nth(1, args), defM)
		fk := xaAirOptValKind(nth(2, args), defM)
		ndef := func() any { if ((!(tk == nil)) && (!(fk == nil)) && (!(alEq(tk, fk)))) { return alPut(defM, d0, []any{alSym("select-bool"), cOp, alEq(tk, alSym("k-nil"))}) }; return defM }()
		nfit := func() any {
			if (alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				alTruthy(xaAirOptLOpFit61P(nth(1, args), fit61M, valtbl)) &&
				alTruthy(xaAirOptLOpFit61P(nth(2, args), fit61M, valtbl))) {
				return alPut(fit61M, d0, true)
			} else {
				return fit61M
			}
		}()
		next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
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
			next,
			tmpId,
			accKeep,
			nchgKeep,
		)
	}
}

// Folds zero-extended b1 constants and tracks the width of narrow extensions.
// local
func xaAirOptLSrZext(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, acc any, chg any, accKeep any, nchgKeep any, d0 any, dsts any, args any, facts any, isrc any, attrs any, fit61M any, allocM any, fstore1 any) any {
	sOp := func() any { if alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) { return nth(1, args) }; return alHead(args) }()
	cv := func() any { if ((!(sOp == nil)) && alEq(xaAirVOpTag(sOp), alSym("var"))) { return alGet(cb1M, xaAirVOpArg1(sOp)) }; return nil }()
	if (cv == nil) {
		sty := func() any { if (sOp == nil) { return nil }; return alStr(xaAirVOpType(sOp, valtbl)) }()
		isSmall := (alEqual(sty, "b1") || alEqual(sty, "i8") || alEqual(sty, "i16") || alEqual(sty, "i32"))
		nfit := func() any { if alTruthy(isSmall) { return alPut(fit61M, d0, true) }; return fit61M }()
		ndef := func() any { if (alEqual(sty, "b1") && alEq(xaAirVOpTag(sOp), alSym("var"))) { return alPut(defM, d0, []any{alSym("zext-b1"), sOp}) }; return defM }()
		next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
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
			next,
			tmpId,
			accKeep,
			nchgKeep,
		)
	} else {
		rv := func() any { if alEq(cv, alSym("true")) { return 1 }; return 0 }()
		nins := xaAirMkInst(
			dsts,
			"l.add",
			[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
			facts,
			isrc,
			attrs,
		)
		nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
		nci64 := alPut(ci64M, d0, rv)
		nfit := alPut(fit61M, d0, true)
		return xaAirOptLSrInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			blocks,
			tag0M,
			nci64,
			cb1M,
			notB1M,
			defM,
			nsubst,
			[]any{nfit, allocM, fstore1},
			tmpId,
			xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
			true,
		)
	}
}

// Marks narrow sign extensions as fitting within a signed fixnum.
// local
func xaAirOptLSrSext(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext1 any, tmpId any, accKeep any, nchgKeep any, d0 any, args any, fit61M any, allocM any, fstore1 any) any {
	sOp := func() any { if alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) { return nth(1, args) }; return alHead(args) }()
	sty := func() any { if (sOp == nil) { return nil }; return alStr(xaAirVOpType(sOp, valtbl)) }()
	isSmall := (alEqual(sty, "i8") || alEqual(sty, "i16") || alEqual(sty, "i32"))
	nfit := func() any { if alTruthy(isSmall) { return alPut(fit61M, d0, true) }; return fit61M }()
	next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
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
		defM,
		subst,
		next,
		tmpId,
		accKeep,
		nchgKeep,
	)
}

// Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
func xaAirOptLSrTerm(term any, notB1M any, cb1M any) any {
	t1 := func() any {
		if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br") && (alLen(notB1M) > 0)) {
			args := xaAirTermArgs(term)
			cOp := nth(0, args)
			if alEq(xaAirVOpTag(cOp), alSym("var")) {
				origC := alGet(notB1M, xaAirVOpArg1(cOp))
				if (origC == nil) {
					return term
				} else {
					return xaAirMkTerm(
						"br",
						[]any{origC, nth(2, args), nth(1, args)},
						xaAirTermSrc(term),
						xaAirTermAttrs(term),
					)
				}
			} else {
				return term
			}
		} else {
			return term
		}
	}()
	return xaAirOptCfoldTerm(t1, cb1M)
}

// Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
func xaAirOptLSrRpoLoop(rpo any, blocks any, valtbl any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, fit61M any, subst any, tmpId any, blksM any, cfgChg any, hasHcase any) any {
	if (rpo == nil) {
		return []any{subst, blksM, cfgChg, hasHcase}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		bparams := xaAirBlkParams(blk)
		insts := xaAirBlkInsts(blk)
		origTerm := xaAirBlkTerm(blk)
		battrs := xaAirBlkAttrs(blk)
		ir := xaAirOptLSrInsts(
			insts,
			0,
			alLen(insts),
			valtbl,
			blocks,
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			[]any{fit61M, nil, nil},
			tmpId,
			nil,
			nil,
		)
		ir1 := alTail(ir)
		nt0 := alHead(ir1)
		ir2 := alTail(ir1)
		nci := alHead(ir2)
		ir3 := alTail(ir2)
		ncb1 := alHead(ir3)
		ir4 := alTail(ir3)
		nnotb1 := alHead(ir4)
		ir5 := alTail(ir4)
		ndef := alHead(ir5)
		ir6 := alTail(ir5)
		nsubst := alHead(ir6)
		ir7 := alTail(ir6)
		nfit := alHead(ir7)
		ir8 := alTail(ir7)
		ntmp := alHead(ir8)
		ir9 := alTail(ir8)
		ichg := alHead(ir9)
		nhcase := alOr(hasHcase, func() any { return alHead(alTail(ir9)) })
		term0 := func() any { if (alLen(nsubst) == 0) { return origTerm }; return xaAirOptSubstTerm(origTerm, nsubst) }()
		nterm := xaAirOptLSrTerm(term0, nnotb1, ncb1)
		tchg := (!(alEq(nterm, term0)))
		bchg := alOr(ichg, func() any { return (!(alEq(nterm, origTerm))) })
		nblksM := func() any { if alTruthy(bchg) { return alPut(blksM, b, xaAirMkBlk(b, bname, bparams, nth(0, ir), nterm, battrs)) }; return blksM }()
		return xaAirOptLSrRpoLoop(
			alTail(rpo),
			blocks,
			valtbl,
			nt0,
			nci,
			ncb1,
			nnotb1,
			ndef,
			nfit,
			nsubst,
			ntmp,
			nblksM,
			alOr(cfgChg, func() any { return tchg }),
			nhcase,
		)
	}
}

// Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
// Returns (blocks changed rpo-pair has-hcase).
func xaAirOptLSrWithRpoOpt(blocks any, valtbl any, blkidx any, hasHnd any) any {
	nb := alLen(blocks)
	if (nb <= 0) {
		return []any{blocks, nil, nil, nil}
	} else {
		rpoPair := func() any { if (nb == 1) { return alCons([]any{0}, alPut(map[any]any{}, 0, 0)) }; return xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) }()
		rpo := alHead(rpoPair)
		rr := xaAirOptLSrRpoLoop(
			rpo,
			blocks,
			valtbl,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			0,
			map[any]any{},
			nil,
			nil,
		)
		subst := nth(0, rr)
		blksM := nth(1, rr)
		cfgChg := nth(2, rr)
		hasHcase := nth(3, rr)
		if ((alLen(blksM) == 0) && (alLen(subst) == 0)) {
			return []any{blocks, nil, rpoPair, hasHcase}
		} else {
			blks0 := func() any { if (alLen(blksM) == 0) { return blocks }; return xaAirOptHMergeBlks(blocks, 0, nb, blksM, nil) }()
			allVis := (xaAirOptRnCount(alTail(rpoPair)) == nb)
			blks1 := func() any { if ((alLen(subst) == 0) || alTruthy(allVis)) { return blks0 }; return xaAirOptApplySubstBlks(blks0, 0, alLen(blks0), subst, nil) }()
			return []any{
				blks1,
				true,
				func() any { if alTruthy(cfgChg) { return nil }; return rpoPair }(),
				hasHcase,
			}
		}
	}
}

// Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
func xaAirOptLSrWithRpo(blocks any, valtbl any, blkidx any) any {
	nb := alLen(blocks)
	return xaAirOptLSrWithRpoOpt(
		blocks,
		valtbl,
		blkidx,
		func() any { if (nb <= 1) { return nil }; return xaAirOptHasHandlerP(blocks, 0, nb) }(),
	)
}

// Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
func xaAirOptLSrCore(blocks any, valtbl any, blkidx any) any {
	sr := xaAirOptLSrWithRpo(blocks, valtbl, blkidx)
	return alCons(nth(0, sr), nth(1, sr))
}

// Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
func xaAirOptLSr(fn any) any {
	sr := xaAirOptLSrCore(xaAirFnBlocks(fn), xaAirFnValtbl(fn), xaAirFnBlkidx(fn))
	if (alTail(sr) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, alHead(sr))
	}
}

// True when some entry block parameter of `ps` has type `"val"`.
// local
func xaAirPwfPtwValParamP(ps any) any {
	if (ps == nil) {
		return nil
	} else if alEqual(alStr(xaAirVParamType(alHead(ps))), "val") {
		return true
	} else {
		return xaAirPwfPtwValParamP(alTail(ps))
	}
}

// Cheap AIR-H header screen matching `xa-air-ptw-analyze-fn` and `xa-air-ptw-forbid-attr-p` invariants.
// local
func xaAirPwfPtwEligP(fn any) any {
	nm := xaAirFnName(fn)
	nl := alLen(nm)
	at := xaAirFnAttrs(fn)
	bs := xaAirFnBlocks(fn)
	return alAnd(
		vecp(bs),
		func() any {
			return alAnd(
				(alLen(bs) >= 1),
				func() any {
					return alAnd(
						xaAirVHasAttrP(at, "loop-opt"),
						func() any {
							return alAnd(
								(!(alTruthy(xaAirVHasAttrP(at, "entry")))),
								func() any {
									return alAnd(
										(!(alTruthy(xaAirVHasAttrP(at, "acr-preempt")))),
										func() any {
											return alAnd(
												(!(alTruthy(xaAirVHasAttrP(at, "wproof-calls")))),
												func() any {
													return alAnd(
														(!(alTruthy(xaAirVHasAttrP(at, "ffi-export")))),
														func() any {
															return alAnd(
																(!alTruthy(xaAirPtwForbidAttrP(fn))),
																func() any {
																	return alAnd(
																		(!((nl >= 5) && alTruthy(stringEqAt(nm, alWrap((nl - 5)), "__pwf")))),
																		func() any {
																			return xaAirPwfPtwValParamP(xaAirBlkParams(alVecRef(bs, 0)))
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

// Scan AIR-H instructions `i..n-1` for packed-vector FBIP writes and direct call or closure-capture targets.
// local
func xaAirPwfPtwScanInsts(insts any, i any, n any, fb any, cs any) any {
	if (i >= n) {
		return alCons(fb, cs)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirPwfOp(ins)
		args := xaAirInstArgs(ins)
		if alEqual(op, "call.rt") {
			k := xaAirPwfRtKind(xaAirVCalleeName(args))
			return xaAirPwfPtwScanInsts(
				insts,
				alWrap((i + 1)),
				n,
				alOr(fb, func() any { return ((!(k == nil)) && (!(alEq(k, alSym("strbuf"))))) }),
				cs,
			)
		} else if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "h.clo.new")) {
			cn := xaAirVCalleeName(args)
			return xaAirPwfPtwScanInsts(
				insts,
				alWrap((i + 1)),
				n,
				fb,
				func() any { if stringp(cn) { return alCons(cn, cs) }; return cs }(),
			)
		} else {
			return xaAirPwfPtwScanInsts(insts, alWrap((i + 1)), n, fb, cs)
		}
	}
}

// Scan AIR-H blocks `b..nb-1` for packed-vector FBIP writes and direct/tailcall/closure targets.
// local
func xaAirPwfPtwScanBlks(blks any, b any, nb any, fb any, cs any) any {
	if (b >= nb) {
		return alCons(fb, cs)
	} else {
		blk := alVecRef(blks, b)
		ins := xaAirBlkInsts(blk)
		ir := xaAirPwfPtwScanInsts(ins, 0, xaAirVNinsts(ins), fb, cs)
		term := xaAirBlkTerm(blk)
		cn := func() any { if ((!(term == nil)) && alTruthy(xaAirVCallOpP(alStr(xaAirTermOp(term))))) { return xaAirVCalleeName(xaAirTermArgs(term)) }; return nil }()
		return xaAirPwfPtwScanBlks(
			blks,
			alWrap((b + 1)),
			nb,
			alHead(ir),
			func() any { if stringp(cn) { return alCons(cn, alTail(ir)) }; return alTail(ir) }(),
		)
	}
}

// Record `caller` in the reverse-call adjacency map `rev` for each callee in `cs`.
// local
func xaAirPwfPtwAddRev(cs any, caller any, rev any) any {
	if (cs == nil) {
		return rev
	} else {
		c := alHead(cs)
		old := alGet(rev, c)
		return xaAirPwfPtwAddRev(
			alTail(cs),
			caller,
			alPut(rev, c, alCons(caller, func() any { if (old == nil) { return nil }; return old }())),
		)
	}
}

// Single-pass AIR-H module scan: builds `(all-names rev-calls fbip-seeds)` in O(insts).
// local
func xaAirPwfPtwScanAll(fns any, allM any, rev any, seeds any) any {
	if (fns == nil) {
		return []any{allM, rev, seeds}
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		am := alPut(allM, nm, true)
		if (!alTruthy(xaAirPwfPtwEligP(fn))) {
			return xaAirPwfPtwScanAll(alTail(fns), am, rev, seeds)
		} else {
			bs := xaAirFnBlocks(fn)
			sr := xaAirPwfPtwScanBlks(bs, 0, alLen(bs), nil, nil)
			return xaAirPwfPtwScanAll(
				alTail(fns),
				am,
				xaAirPwfPtwAddRev(alTail(sr), nm, rev),
				func() any { if alTruthy(alHead(sr)) { return alCons(nm, seeds) }; return seeds }(),
			)
		}
	}
}

// Reverse-call BFS from packed-vector FBIP seeds, excluding names whose `<name>__pwf` collides with `all-m` or `flm0`.
// local
func xaAirPwfPtwBfs(wl any, rev any, allM any, flm0 any, sel any) any {
	if (wl == nil) {
		return sel
	} else {
		x := alHead(wl)
		tw := alCat(x, "__pwf")
		if (alHas(sel, x) || alHas(allM, tw) || (!(xaSbGet(tw, flm0) == nil))) {
			return xaAirPwfPtwBfs(alTail(wl), rev, allM, flm0, sel)
		} else {
			return xaAirPwfPtwBfs(xaRevPrepend(alGet(rev, x), alTail(wl)), rev, allM, flm0, alPut(sel, x, true))
		}
	}
}

// Partition `fns` into `(ptw-fns . rest-fns)` by membership in `sel`, preserving module order.
// local
func xaAirPwfPtwPart(fns any, sel any, pacc any, racc any) any {
	if (fns == nil) {
		return alCons(reverse(pacc), reverse(racc))
	} else {
		fn := alHead(fns)
		if alHas(sel, xaAirFnName(fn)) {
			return xaAirPwfPtwPart(alTail(fns), sel, alCons(fn, pacc), racc)
		} else {
			return xaAirPwfPtwPart(alTail(fns), sel, pacc, alCons(fn, racc))
		}
	}
}

// True when unique-param list `pu` names a packed-vector base type (or external `!any`).
// local
func xaAirPwfPuPvecP(pu any) any {
	if (!pairp(pu)) {
		return nil
	} else {
		x := alHead(pu)
		if (stringp(x) &&
			(alEqual(x, "i64-vec") ||
				alEqual(x, "f64-vec") ||
				alEqual(x, "i32-vec") ||
				alEqual(x, "f32-vec") ||
				alEqual(x, "u8-vec") ||
				alEqual(x, "!any"))) {
			return true
		} else {
			return xaAirPwfPuPvecP(alTail(pu))
		}
	}
}

// True when any function in `ks` declares a packed-vector `!`-parameter in `utbl`.
// local
func xaAirPwfUtblKsP(ks any, utbl any) any {
	if (ks == nil) {
		return nil
	} else {
		ent := xaSbGetVal(alHead(ks), utbl)
		if (pairp(ent) && alTruthy(xaAirPwfPuPvecP(alHead(ent)))) {
			return true
		} else {
			return xaAirPwfUtblKsP(alTail(ks), utbl)
		}
	}
}

// True when `utbl` declares at least one packed-vector `!`-parameter (fast-skips `!strbuf`/`!vec`/`!map`-only modules).
func xaAirPwfUtblPvecP(utbl any) any {
	if (!alTruthy(xaUqUtblNonemptyP(utbl))) {
		return nil
	} else {
		return xaAirPwfUtblKsP(
			func() any { if alTruthy(xaSbHasP(" ?saw_fnmeta", utbl)) { return xaSbGetVal(" ?uq_pfns", utbl) }; return mapKeys(utbl) }(),
			utbl,
		)
	}
}

// Map of newly emitted twin names in `fns` (names absent from `all-m`), plus `nm -> fn` lookup from `pre`.
// local
func xaAirPwfPtwFnMap(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaAirPwfPtwFnMap(alTail(fns), alPut(acc, xaAirFnName(alHead(fns)), alHead(fns)))
	}
}

// Mark twin `nm` and every callee in `cs` that is also in `twm` as chained twins in `acc`.
// local
func xaAirPwfPtwMarkCs(cs any, nm any, twm any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		c := alHead(cs)
		return xaAirPwfPtwMarkCs(
			alTail(cs),
			nm,
			twm,
			func() any { if alHas(twm, c) { return alPut(alPut(acc, nm, true), c, true) }; return acc }(),
		)
	}
}

// Keep only twins participating in a multi-callee/recursive twin call edge (drops standalone single-fn self-loops).
// local
func xaAirPwfPtwChained(fns any, twm any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		if (!(alHas(twm, nm))) {
			return xaAirPwfPtwChained(alTail(fns), twm, acc)
		} else {
			bs := xaAirFnBlocks(fn)
			sr := xaAirPwfPtwScanBlks(bs, 0, alLen(bs), nil, nil)
			return xaAirPwfPtwChained(alTail(fns), twm, xaAirPwfPtwMarkCs(alTail(sr), nm, twm, acc))
		}
	}
}

// Keep wrapped originals for twins in `keep` (restoring unwrapped `prem` fns for dropped standalone twins) and tag
// kept twins with `("ipa-owner" orig)` for exact backtraces and `-g` symbols. Returns `(marked-fns . new-twins)`.
// local
func xaAirPwfPtwFilterMark(fns any, allM any, keep any, prem any, macc any, tacc any) any {
	if (fns == nil) {
		return alCons(reverse(macc), reverse(tacc))
	} else {
		fn := alHead(fns)
		nm := xaAirFnName(fn)
		if alHas(allM, nm) {
			return xaAirPwfPtwFilterMark(
				alTail(fns),
				allM,
				keep,
				prem,
				alCons(func() any { if alHas(keep, alCat(nm, "__pwf")) { return fn }; return alGet(prem, nm) }(), macc),
				tacc,
			)
		} else if (!(alHas(keep, nm))) {
			return xaAirPwfPtwFilterMark(alTail(fns), allM, keep, prem, macc, tacc)
		} else {
			at := xaAirFnAttrs(fn)
			nl := alLen(nm)
			fn1 := func() any {
				if ((xaAirVGetAttr(at, "ipa-owner") == nil) &&
					(nl > 5) &&
					alTruthy(stringEqAt(nm, alWrap((nl - 5)), "__pwf"))) {
					return xaAirMkFn(
						nm,
						xaAirFnParams(fn),
						xaAirFnRets(fn),
						xaAirFnEffects(fn),
						xaAirFnCaps(fn),
						xaAirFnBlocks(fn),
						xaAirFnValtbl(fn),
						xaAirFnValord(fn),
						xaAirFnBlkidx(fn),
						alCons([]any{"ipa-owner", alSub(nm, 0, alWrap((nl - 5)))}, at),
					)
				} else {
					return fn
				}
			}()
			return xaAirPwfPtwFilterMark(alTail(fns), allM, keep, prem, alCons(fn1, macc), alCons(fn1, tacc))
		}
	}
}

// Set of newly emitted twin names in `fns` (names absent from `all-m`).
// local
func xaAirPwfPtwTwinSet(fns any, allM any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		nm := xaAirFnName(alHead(fns))
		return xaAirPwfPtwTwinSet(
			alTail(fns),
			allM,
			func() any { if alHas(allM, nm) { return acc }; return alPut(acc, nm, true) }(),
		)
	}
}

// Wrap pre-lowered AIR-L functions `lfns` with `'ptw-l` tags so fused M4b workers run only `xa-air-opt-l-fn-post`.
func xaAirPwfPtwTag(lfns any, acc any) any {
	if (lfns == nil) {
		return reverse(acc)
	} else {
		return xaAirPwfPtwTag(alTail(lfns), alCons(alCons(alSym("ptw-l"), alHead(lfns)), acc))
	}
}

// Selective module-wide PTW pre-pass for parallel M4b `-O2` builds: pre-screens AIR-H functions in O(insts), lowers
// only the reverse-call closure of packed-vector FBIP sites (via `pmap-vec` when >= 16 fns), runs `xa-air-ptw-mod-pass-safe`,
// retains multi-callee/recursive twins with `ipa-owner`, and returns `(list hfuncs nil nil)` when zero twins remain.
func xaAirPwfPtwParPrep(hfuncs any, dataKinds any, modData any, flm0 any) any {
	sc := xaAirPwfPtwScanAll(hfuncs, map[any]any{}, map[any]any{}, nil)
	seeds := nth(2, sc)
	if (seeds == nil) {
		return []any{hfuncs, nil, nil}
	} else {
		allM := nth(0, sc)
		sel := xaAirPwfPtwBfs(seeds, nth(1, sc), allM, flm0, map[any]any{})
		if (alLen(sel) == 0) {
			return []any{hfuncs, nil, nil}
		} else {
			pt := xaAirPwfPtwPart(hfuncs, sel, nil, nil)
			pfns := alHead(pt)
			tg := xaAirOptParTagAll(pfns, 0, nil, 0)
			pre := func() any {
				if ((nth(1, tg) < 16) || (nth(2, tg) < 200)) {
					return xaAirOptHlFnsLoop(pfns, dataKinds, nil, nil)
				} else {
					bks := xaAirOptParLptBuckets(nth(0, tg), xaAirChooseNchunks(nth(1, tg), nil))
					ts := xaAirOptParMkTasks(bks, alCons(dataKinds, nil), nil)
					m := xaAirOptParMergeRes(pmapVec(xaAirOptHlParChunk, ts))
					return xaAirOptParStripIdx(alTail(m), nil)
				}
			}()
			mid := xaAirPtwModPassSafe(pre, modData)
			if alEq(mid, pre) {
				return []any{hfuncs, nil, nil}
			} else {
				keep := xaAirPwfPtwChained(mid, xaAirPwfPtwTwinSet(mid, allM, map[any]any{}), map[any]any{})
				if (alLen(keep) == 0) {
					return []any{hfuncs, nil, nil}
				} else {
					mk := xaAirPwfPtwFilterMark(mid, allM, keep, xaAirPwfPtwFnMap(pre, map[any]any{}), nil, nil)
					return []any{alTail(pt), alHead(mk), alTail(mk)}
				}
			}
		}
	}
}

// True for the `__xa_vec_lit` / `__xa_map_lit` heads that make a quoted pair a vector or map literal.
func xaQsMarkerP(hd any) any {
	return alAnd(
		symbolp(hd),
		func() any {
			return alAnd(
				(!(hd == nil)),
				func() any {
					return func() any {
						s := alStr(hd)
						return (alEqual(s, "__xa_vec_lit") || alEqual(s, "__xa_map_lit"))
					}()
				},
			)
		},
	)
}

// Route a module with pending W-proof proposals or `-O2` packed-vector `!` signatures through AIR-H lowering and
// `xa-air-m4b-finish-hmod-par` so `xa-air-wproof-certify-fns-opt` and `xa-air-pwf-ptw-par-prep` both run.
func xaAirM4bWproofRoute(cmod any, topFn any, prof any, chk any) any {
	sr := xaAirLScanCmod(cmod, topFn, nil)
	sigs := func() any { if alTruthy(xaAirErrP(sr)) { return func() any { panic(alTail(sr)) }() }; return nth(0, alTail(sr)) }()
	hd := xaAirM4bLowerDefsPar(nth(1, alTail(sr)), sigs, topFn, xaAirLCmodPureCloP(cmod, true))
	hf := func() any {
		if (alTruthy(xaCmodO2P(cmod)) &&
			(!(alTruthy(xaAirM4bNoInlineP(cmod, prof)))) &&
			(!alTruthy(xaAirWproofModuleProposalsP(cmod)))) {
			return xaAirOptHKnownCloLocal(alHead(hd))
		} else {
			return alHead(hd)
		}
	}()
	return xaAirM4bFinishHmodPar(cmod, topFn, prof, hf, alTail(hd), chk)
}

