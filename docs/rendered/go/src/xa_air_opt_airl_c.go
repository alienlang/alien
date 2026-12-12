// [Alien pure view (go) | 112 fns, 0 structs | 0 effectful]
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

// Mask limit 2^58 (strictly inside 61-bit positive fixnums so all mask ops stay fixnum-exact).
// local
func xaAirOptLDmLim() any {
	return 288230376151711744
}

// Trailing-zero bitmask `(2^k - 1)` for non-negative `i64` constant `c` (`0 < c < 2^58`); 0 for odd, `2^58 - 1` for 0.
// True when `v` is an unboxed Alien fixnum integer (never an f64 or bignum, safe for `fx*` ops).
// local
func xaAirOptLDmFxP(v any) any {
	return alAnd(
		numberp(v),
		func() any {
			return alAnd((!f64p(v)), func() any { return xaAirLFixnumFits(v) })
		},
	)
}

// Bitmask of guaranteed trailing zeros of constant `c` within `[0, 2^58)`, or `0` otherwise.
// local
func xaAirOptLDmTzm(c any) any {
	if (!alTruthy(xaAirOptLDmFxP(c))) {
		return 0
	} else if (c == 0) {
		return alWrap((xaAirOptLDmLim() - 1))
	} else if ((c < 0) || (c >= xaAirOptLDmLim())) {
		return 0
	} else {
		return alWrap(((c & alWrap((0 - c))) - 1))
	}
}

// Fill all bits below MSB of positive mask `m < 2^58` -> `(2^(msb(m)+1) - 1)`, or `'all` if outside range.
// local
func xaAirOptLDmFillLow(m any) any {
	if alEq(m, alSym("all")) {
		return alSym("all")
	} else if (m == 0) {
		return 0
	} else if ((m < 0) || (m >= xaAirOptLDmLim())) {
		return alSym("all")
	} else {
		x1 := (m | alShr(m, 1))
		x2 := (x1 | alShr(x1, 2))
		x3 := (x2 | alShr(x2, 4))
		x4 := (x3 | alShr(x3, 8))
		x5 := (x4 | alShr(x4, 16))
		return (x5 | alShr(x5, 32))
	}
}

// Trailing-zero mask of operand `opnd` from `lzm`, or 0.
// local
func xaAirOptLDmOpLz(opnd any, lzm any) any {
	tg := xaAirVOpTag(opnd)
	if alEq(tg, alSym("imm-i")) {
		return xaAirOptLDmTzm(xaAirVOpArg1(opnd))
	} else if alEq(tg, alSym("var")) {
		z := alGet(lzm, xaAirVOpArg1(opnd))
		if numberp(z) {
			return z
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// True when fact list `fl` contains any `(range ...)` fact (so narrow demand must not drop high-bit masks).
// local
func xaAirOptLDmHasRangeP(fl any) any {
	if (fl == nil) {
		return nil
	} else if (pairp(alHead(fl)) && alEqual(alHead(alHead(fl)), "range")) {
		return true
	} else {
		return xaAirOptLDmHasRangeP(alTail(fl))
	}
}

// Forward pass over instructions `i..n-1` recording guaranteed trailing-zero masks in `lzm`.
// local
func xaAirOptLDmLzInsts(insts any, i any, n any, valtbl any, lzm any) any {
	if (i >= n) {
		return lzm
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirInstArgs(ins)
		d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return alHead(dsts) }; return nil }()
		dnm := func() any { if (d0 == nil) { return nil }; return xaAirVDstName(d0) }()
		dty := func() any { if (d0 == nil) { return "" }; return alStr(xaAirVDstType(d0)) }()
		z := func() any {
			if (dnm == nil) {
				return 0
			} else if (alEqual(op, "l.fix.word") && alEqual(dty, "val") && pairp(args)) {
				return (xaAirOptLDmOpLz(alHead(args), lzm) | 7)
			} else if (alEqual(op, "l.select") &&
				(alEqual(dty, "i64") || alEqual(dty, "val")) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				pairp(alTail(alTail(args)))) {
				return (xaAirOptLDmOpLz(nth(1, args), lzm) & xaAirOptLDmOpLz(nth(2, args), lzm))
			} else if (!(alEqual(dty, "i64"))) {
				return 0
			} else if (alEqual(op, "l.val.bits") && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
				z0 := xaAirOptLDmOpLz(alHead(args), lzm)
				fxp := xaAirVHasFactP(xaAirVValFacts(xaAirVOpArg1(alHead(args)), valtbl), "fix")
				if alTruthy(fxp) {
					return (z0 | 7)
				} else {
					return z0
				}
			} else if ((alEqual(op, "l.add") || alEqual(op, "l.sub") || alEqual(op, "l.or") || alEqual(op, "l.xor")) &&
				pairp(args) &&
				pairp(alTail(args))) {
				return (xaAirOptLDmOpLz(nth(0, args), lzm) & xaAirOptLDmOpLz(nth(1, args), lzm))
			} else if (alEqual(op, "l.mul") && pairp(args) && pairp(alTail(args))) {
				return (xaAirOptLDmOpLz(nth(0, args), lzm) | xaAirOptLDmOpLz(nth(1, args), lzm))
			} else if (alEqual(op, "l.and") && pairp(args) && pairp(alTail(args))) {
				return (xaAirOptLDmOpLz(nth(0, args), lzm) | xaAirOptLDmOpLz(nth(1, args), lzm))
			} else if (alEqual(op, "l.shl") &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
				k := xaAirVOpArg1(nth(1, args))
				if (alTruthy(xaAirOptLDmFxP(k)) && (k >= 0) && (k < 57)) {
					lim1 := alWrap((xaAirOptLDmLim() - 1))
					z0 := xaAirOptLDmOpLz(nth(0, args), lzm)
					low := alWrap((alWrap(alShl(1, k)) - 1))
					hi := alWrap(alShl((z0 & alShr(lim1, k)), k))
					return (low | hi)
				} else {
					return 0
				}
			} else {
				return 0
			}
		}()
		return xaAirOptLDmLzInsts(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			func() any { if (z > 0) { return alPut(lzm, dnm, z) }; return lzm }(),
		)
	}
}

// If block `blk` ends in a fixnum entry-guard (`l.and x 7 == 0` branching to `next` vs `trap`), record `x -> 7` in `lzm`.
// local
func xaAirOptLDmLzGuard(blk any, blocks any, blkidx any, lzm any) any {
	g := xaAirOptLSlFixGuard(blk, blocks, blkidx)
	if (g == nil) {
		return lzm
	} else {
		d0 := alHead(xaAirInstDsts(nth(2, g)))
		return alPut(lzm, xaAirVDstName(d0), 7)
	}
}

// Compute forward trailing-zero map across all blocks `b..nb-1`.
// local
func xaAirOptLDmLzBlks(blocks any, b any, nb any, blkidx any, valtbl any, lzm any) any {
	if (b >= nb) {
		return lzm
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		__th_1 := lzm
		__th_2 := xaAirOptLDmLzInsts(insts, 0, alLen(insts), valtbl, __th_1)
		__th_3 := xaAirOptLDmLzGuard(blk, blocks, blkidx, __th_2)
		return xaAirOptLDmLzBlks(blocks, alWrap((b + 1)), nb, blkidx, valtbl, __th_3)
	}
}

// Merge demand `d` into demand map `dm` for SSA var `nm` (`'all` dominates); returns `(dm . changed)`.
// local
func xaAirOptLDmAdd(dm any, nm any, d any, chg any) any {
	cur := alGet(dm, nm)
	if alEq(cur, alSym("all")) {
		return alCons(dm, chg)
	} else if alEq(d, alSym("all")) {
		return alCons(alPut(dm, nm, alSym("all")), true)
	} else if (d == 0) {
		return alCons(dm, chg)
	} else if (cur == nil) {
		return alCons(alPut(dm, nm, d), true)
	} else {
		nv := (cur | d)
		if (nv == cur) {
			return alCons(dm, chg)
		} else {
			return alCons(alPut(dm, nm, nv), true)
		}
	}
}

// Merge demand `d` onto a flat list of `'var` operands `vs` (used inside `'blk-ref` args).
// local
func xaAirOptLDmMarkVars(vs any, d any, dm any, chg any) any {
	if (vs == nil) {
		return alCons(dm, chg)
	} else {
		o := alHead(vs)
		if alEq(xaAirVOpTag(o), alSym("var")) {
			r := xaAirOptLDmAdd(dm, xaAirVOpArg1(o), d, chg)
			return xaAirOptLDmMarkVars(alTail(vs), d, alHead(r), alTail(r))
		} else {
			return xaAirOptLDmMarkVars(alTail(vs), d, dm, chg)
		}
	}
}

// Merge demand `d` onto all `'var` operands in `ops`; returns `(dm . changed)`.
// local
func xaAirOptLDmMarkOps(ops any, d any, dm any, chg any) any {
	if (ops == nil) {
		return alCons(dm, chg)
	} else {
		o := alHead(ops)
		tg := xaAirVOpTag(o)
		if alEq(tg, alSym("var")) {
			r := xaAirOptLDmAdd(dm, xaAirVOpArg1(o), d, chg)
			return xaAirOptLDmMarkOps(alTail(ops), d, alHead(r), alTail(r))
		} else if alEq(tg, alSym("blk-ref")) {
			r := xaAirOptLDmMarkVars(nth(2, o), d, dm, chg)
			return xaAirOptLDmMarkOps(alTail(ops), d, alHead(r), alTail(r))
		} else if (alEq(tg, alSym("sw-arm")) && pairp(nth(2, o)) && alEq(alHead(nth(2, o)), alSym("blk-ref"))) {
			r := xaAirOptLDmMarkVars(nth(2, nth(2, o)), d, dm, chg)
			return xaAirOptLDmMarkOps(alTail(ops), d, alHead(r), alTail(r))
		} else {
			return xaAirOptLDmMarkOps(alTail(ops), d, dm, chg)
		}
	}
}

// Propagate backward bit demand across one instruction `ins`; returns `(dm . changed)`.
// local
func xaAirOptLDmBackInst(ins any, valtbl any, dm any, chg any) any {
	dsts := xaAirInstDsts(ins)
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	args := xaAirInstArgs(ins)
	d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return alHead(dsts) }; return nil }()
	dnm := func() any { if (d0 == nil) { return nil }; return xaAirVDstName(d0) }()
	dty := func() any { if (d0 == nil) { return "" }; return alStr(xaAirVDstType(d0)) }()
	od0 := func() any {
		if (dnm == nil) {
			return alSym("all")
		} else {
			v := alGet(dm, dnm)
			if (v == nil) {
				return 0
			} else {
				return v
			}
		}
	}()
	od := func() any { if (stringp(dnm) && alTruthy(xaAirOptLDmHasRangeP(xaAirVValFacts(dnm, valtbl)))) { return alSym("all") }; return od0 }()
	if (dnm == nil) {
		return xaAirOptLDmMarkOps(args, alSym("all"), dm, chg)
	} else if (alEqual(op, "l.fix.word") && alEqual(dty, "val") && pairp(args)) {
		nd := func() any { if numberp(od) { return (od | 7) }; return alSym("all") }()
		return xaAirOptLDmMarkOps([]any{nth(0, args)}, nd, dm, chg)
	} else if (alEqual(op, "l.val.bits") && alEqual(dty, "i64") && pairp(args)) {
		return xaAirOptLDmMarkOps([]any{nth(0, args)}, od, dm, chg)
	} else if (alEqual(op, "l.select") &&
		(alEqual(dty, "i64") || alEqual(dty, "val")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		pairp(alTail(alTail(args)))) {
		r1 := xaAirOptLDmMarkOps([]any{nth(0, args)}, alSym("all"), dm, chg)
		return xaAirOptLDmMarkOps(alTail(args), od, alHead(r1), alTail(r1))
	} else if (!(alEqual(dty, "i64"))) {
		return xaAirOptLDmMarkOps(args, alSym("all"), dm, chg)
	} else if (alEqual(op, "l.and") &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
		c := xaAirVOpArg1(nth(1, args))
		if (alTruthy(xaAirOptLDmFxP(c)) && (c >= 0) && (c < xaAirOptLDmLim())) {
			nd := func() any { if alEq(od, alSym("all")) { return c }; return (od & c) }()
			return xaAirOptLDmMarkOps([]any{nth(0, args)}, nd, dm, chg)
		} else {
			return xaAirOptLDmMarkOps(args, alSym("all"), dm, chg)
		}
	} else if ((alEqual(op, "l.or") || alEqual(op, "l.xor")) && pairp(args) && pairp(alTail(args))) {
		return xaAirOptLDmMarkOps(args, od, dm, chg)
	} else if ((alEqual(op, "l.add") || alEqual(op, "l.sub") || alEqual(op, "l.mul") || alEqual(op, "l.neg")) &&
		pairp(args)) {
		return xaAirOptLDmMarkOps(args, xaAirOptLDmFillLow(od), dm, chg)
	} else if (alEqual(op, "l.shl") &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
		k := xaAirVOpArg1(nth(1, args))
		if (alTruthy(xaAirOptLDmFxP(k)) && (k >= 0) && (k < 58) && numberp(od)) {
			return xaAirOptLDmMarkOps([]any{nth(0, args)}, alShr(od, k), dm, chg)
		} else {
			return xaAirOptLDmMarkOps(args, alSym("all"), dm, chg)
		}
	} else {
		return xaAirOptLDmMarkOps(args, alSym("all"), dm, chg)
	}
}

// Backward pass over instructions `i` down to `0`; returns `(dm . changed)`.
// local
func xaAirOptLDmBackInsts(insts any, i any, valtbl any, dm any, chg any) any {
	if (i < 0) {
		return alCons(dm, chg)
	} else {
		r := xaAirOptLDmBackInst(alVecRef(insts, i), valtbl, dm, chg)
		return xaAirOptLDmBackInsts(insts, alWrap((i - 1)), valtbl, alHead(r), alTail(r))
	}
}

// Backward pass over blocks `b` down to `0`; returns `(dm . changed)`.
// local
func xaAirOptLDmBackBlks(blocks any, b any, valtbl any, dm any, chg any) any {
	if (b < 0) {
		return alCons(dm, chg)
	} else {
		blk := alVecRef(blocks, b)
		tm := xaAirBlkTerm(blk)
		r1 := func() any { if (tm == nil) { return alCons(dm, chg) }; return xaAirOptLDmMarkOps(xaAirTermArgs(tm), alSym("all"), dm, chg) }()
		insts := xaAirBlkInsts(blk)
		r2 := xaAirOptLDmBackInsts(insts, alWrap((alLen(insts) - 1)), valtbl, alHead(r1), alTail(r1))
		return xaAirOptLDmBackBlks(blocks, alWrap((b - 1)), valtbl, alHead(r2), alTail(r2))
	}
}

// Run backward demand propagation to fixpoint (up to `left` sweeps); returns converged map or nil if unconverged.
// local
func xaAirOptLDmBackFix(blocks any, nb any, valtbl any, dm any, left any) any {
	if (left <= 0) {
		return nil
	} else {
		r := xaAirOptLDmBackBlks(blocks, alWrap((nb - 1)), valtbl, dm, nil)
		if (alTail(r) == nil) {
			return alHead(r)
		} else {
			return xaAirOptLDmBackFix(blocks, nb, valtbl, alHead(r), alWrap((left - 1)))
		}
	}
}

// Find the FIRST redundant `(= (v i64) (l.and x (i M)))` in `insts[i..n-1]`; returns `(cons vnm x-op)` or nil.
// Committing one mask removal per sweep and recomputing `lzm`/`dm` prevents simultaneous removals from invalidating each other.
// local
func xaAirOptLDmFindOneInsts(insts any, i any, n any, lzm any, dm any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirInstArgs(ins)
		if (alEqual(op, "l.and") &&
			pairp(dsts) &&
			(alTail(dsts) == nil) &&
			alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
			pairp(args) &&
			pairp(alTail(args)) &&
			alEq(xaAirVOpTag(nth(0, args)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
			vnm := xaAirVDstName(alHead(dsts))
			m := xaAirVOpArg1(nth(1, args))
			d := alGet(dm, vnm)
			if (alTruthy(xaAirOptLDmFxP(m)) &&
				(m > 0) &&
				(m < xaAirOptLDmLim()) &&
				numberp(d) &&
				(d > 0) &&
				(d < xaAirOptLDmLim())) {
				cleared := alWrap((d - (d & m)))
				lzx := xaAirOptLDmOpLz(nth(0, args), lzm)
				if ((cleared & lzx) == cleared) {
					return alCons(vnm, nth(0, args))
				} else {
					return xaAirOptLDmFindOneInsts(insts, alWrap((i + 1)), n, lzm, dm)
				}
			} else {
				return xaAirOptLDmFindOneInsts(insts, alWrap((i + 1)), n, lzm, dm)
			}
		} else {
			return xaAirOptLDmFindOneInsts(insts, alWrap((i + 1)), n, lzm, dm)
		}
	}
}

// Find the FIRST redundant mask across blocks `b..nb-1`; returns `(cons vnm x-op)` or nil.
// local
func xaAirOptLDmFindOneBlks(blocks any, b any, nb any, lzm any, dm any) any {
	if (b >= nb) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		hit := xaAirOptLDmFindOneInsts(insts, 0, alLen(insts), lzm, dm)
		if (!(hit == nil)) {
			return hit
		} else {
			return xaAirOptLDmFindOneBlks(blocks, alWrap((b + 1)), nb, lzm, dm)
		}
	}
}

// Drop the single dead `(= (vnm ...) ...)` definition across blocks `b..nb-1` immediately after substituting `vnm -> x`.
// local
func xaAirOptLDmDropDefInsts(insts any, i any, n any, vnm any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		matchP := (pairp(dsts) && (alTail(dsts) == nil) && alEqual(xaAirVDstName(alHead(dsts)), vnm))
		return xaAirOptLDmDropDefInsts(
			insts,
			alWrap((i + 1)),
			n,
			vnm,
			func() any { if alTruthy(matchP) { return acc }; return alCons(ins, acc) }(),
		)
	}
}

// local
func xaAirOptLDmDropDefBlks(blocks any, b any, nb any, vnm any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		ni := xaAirOptLDmDropDefInsts(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), vnm, nil)
		return xaAirOptLDmDropDefBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			vnm,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				ni,
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Iterate single-mask removals up to `rem` sweeps, recomputing `lzm` and `dm` fresh after every removal.
// local
func xaAirOptLDmElimIter(blocks any, nb any, blkidx any, vt any, rem any, chg any) any {
	if (rem <= 0) {
		return alCons(blocks, chg)
	} else {
		lzm := xaAirOptLDmLzBlks(blocks, 0, nb, blkidx, vt, map[any]any{})
		dm1 := xaAirOptLDmBackFix(blocks, nb, vt, map[any]any{}, 8)
		hit := func() any { if (dm1 == nil) { return nil }; return xaAirOptLDmFindOneBlks(blocks, 0, nb, lzm, dm1) }()
		if (hit == nil) {
			return alCons(blocks, chg)
		} else {
			rep := alPut(map[any]any{}, alHead(hit), alTail(hit))
			b1 := xaAirOptLSlApplySm(blocks, 0, nb, rep, nil)
			b2 := xaAirOptLDmDropDefBlks(b1, 0, nb, alHead(hit), nil)
			return xaAirOptLDmElimIter(b2, nb, blkidx, vt, alWrap((rem - 1)), true)
		}
	}
}

// Stamp `(attr tag0 t)` onto any `(l.fix.word x)` lacking `tag0` whose input `x` has proven `lz >= 7` in `lzm`.
// local
func xaAirOptLDmTag0Insts(insts any, i any, n any, lzm any, acc any, chg any) any {
	if (i >= n) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(), chg)
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirInstArgs(ins)
		at := xaAirInstAttrs(ins)
		addT0 := (alEqual(op, "l.fix.word") &&
			pairp(args) &&
			(!(alTruthy(xaAirVHasAttrP(at, "tag0")))) &&
			((xaAirOptLDmOpLz(alHead(args), lzm) & 7) == 7))
		nins := func() any {
			if alTruthy(addT0) {
				return xaAirMkInst(
					xaAirInstDsts(ins),
					op0,
					args,
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					alCons([]any{"tag0", true}, at),
				)
			} else {
				return ins
			}
		}()
		return xaAirOptLDmTag0Insts(
			insts,
			alWrap((i + 1)),
			n,
			lzm,
			alCons(nins, acc),
			alOr(chg, func() any { return addT0 }),
		)
	}
}

// Apply `xa-air-opt-l-dm-tag0-insts` across blocks `b..nb-1`; returns `(blocks1 . changed)`.
// local
func xaAirOptLDmTag0Blks(blocks any, b any, nb any, lzm any, acc any, chg any) any {
	if (b >= nb) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return blocks }(), chg)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		r := xaAirOptLDmTag0Insts(insts, 0, alLen(insts), lzm, nil, nil)
		nblk := func() any {
			if alTruthy(alTail(r)) {
				return xaAirMkBlk(
					xaAirBlkId(blk),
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
		return xaAirOptLDmTag0Blks(
			blocks,
			alWrap((b + 1)),
			nb,
			lzm,
			alCons(nblk, acc),
			alOr(chg, func() any { return alTail(r) }),
		)
	}
}

// Public AIR-L pass: eliminate `i64` `l.and x (i M)` masks one-at-a-time with fresh demand/known-zero recomputation,
// then compute fresh `lzm` on the rewritten IR before re-stamping proven `(attr tag0 t)` on `l.fix.word`.
func xaAirOptLDemandedMaskFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if (nb <= 0) {
		return fn
	} else {
		vt := xaAirFnValtbl(fn)
		bi := xaAirFnBlkidx(fn)
		er := xaAirOptLDmElimIter(blocks, nb, bi, vt, 64, nil)
		b1 := alHead(er)
		lzmFinal := xaAirOptLDmLzBlks(b1, 0, nb, bi, vt, map[any]any{})
		t0r := xaAirOptLDmTag0Blks(b1, 0, nb, lzmFinal, nil, nil)
		if ((alTail(er) == nil) && (alTail(t0r) == nil)) {
			return fn
		} else {
			return xaAirOptDceFn(xaAirOptRebuildFnBi(fn, alHead(t0r), bi))
		}
	}
}

// Check if block `blk` is a pure 3-inst fixnum type-guard (`l.val.bits p; l.and 7; l.eq 0; br c next trap`).
// Returns `(list pnm next-id bits-inst m1-nm c2-nm)` or nil.
// local
func xaAirOptLSlFixGuard(blk any, blks any, blkidx any) any {
	insts := xaAirBlkInsts(blk)
	tm := xaAirBlkTerm(blk)
	if ((!(alLen(insts) == 3)) ||
		(tm == nil) ||
		alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")) ||
		(!(alEqual(alStr(xaAirTermOp(tm)), "br")))) {
		return nil
	} else {
		i0 := alVecRef(insts, 0)
		i1 := alVecRef(insts, 1)
		i2 := alVecRef(insts, 2)
		targs := xaAirTermArgs(tm)
		if (alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") &&
			alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
			alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
			(xaListLen(targs) == 3) &&
			alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) &&
			(nth(2, nth(1, targs)) == nil) &&
			alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref")) &&
			(nth(2, nth(2, targs)) == nil) &&
			pairp(xaAirInstArgs(i0)) &&
			alEq(xaAirVOpTag(alHead(xaAirInstArgs(i0))), alSym("var"))) {
			b0 := xaAirVDstName(alHead(xaAirInstDsts(i0)))
			a1 := xaAirInstArgs(i1)
			m1 := xaAirVDstName(alHead(xaAirInstDsts(i1)))
			a2 := xaAirInstArgs(i2)
			c2 := xaAirVDstName(alHead(xaAirInstDsts(i2)))
			tid := alGet(blkidx, nth(1, nth(1, targs)))
			fid := alGet(blkidx, nth(1, nth(2, targs)))
			if (pairp(a1) &&
				pairp(alTail(a1)) &&
				alEqual(nth(0, a1), []any{alSym("var"), b0}) &&
				alEqual(nth(1, a1), []any{alSym("imm-i"), 7}) &&
				pairp(a2) &&
				pairp(alTail(a2)) &&
				alEqual(nth(0, a2), []any{alSym("var"), m1}) &&
				alEqual(nth(1, a2), []any{alSym("imm-i"), 0}) &&
				alEqual(nth(0, targs), []any{alSym("var"), c2}) &&
				numberp(tid) &&
				numberp(fid) &&
				alTruthy(func() any {
					fb := alVecRef(blks, fid)
					ft := xaAirBlkTerm(fb)
					return ((alLen(xaAirBlkInsts(fb)) == 0) && (!(ft == nil)) && alEqual(alStr(xaAirTermOp(ft)), "trap"))
				}())) {
				return []any{xaAirVOpArg1(alHead(xaAirInstArgs(i0))), tid, i0, m1, c2}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// True when none of the dropped peeled-guard temporary SSA names in `drops` are referenced by `insts` or `rv`.
// local
func xaAirOptLSlDropsUnusedP(drops any, insts any, rv any) any {
	if (drops == nil) {
		return true
	} else if (alTruthy(xaAirOptLIcOpsUseP([]any{rv}, alHead(drops))) ||
		alTruthy(xaAirOptLIcVecUsesP(insts, 0, alLen(insts), alHead(drops)))) {
		return nil
	} else {
		return xaAirOptLSlDropsUnusedP(alTail(drops), insts, rv)
	}
}

// Walk linear fixnum entry-guard blocks from `bid` to a single pure straight-line body block.
// Returns `(list body-blk guarded-pnames-set hoisted-bits-insts-fwd)` or nil.
// local
func xaAirOptLSlPeelGuards(bid any, blks any, blkidx any, left any, gpM any, bitsAcc any, drops any) any {
	if (left <= 0) {
		return nil
	} else {
		blk := alVecRef(blks, bid)
		rv := xaAirOptLIcRet1(blk)
		if (!(rv == nil)) {
			insts := xaAirBlkInsts(blk)
			if ((alLen(insts) <= 280) &&
				alEq(xaAirVOpTag(rv), alSym("var")) &&
				(!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))) &&
				alTruthy(xaAirOptLIcArmOkP(insts, 0, alLen(insts))) &&
				alTruthy(xaAirOptLSlDropsUnusedP(drops, insts, rv))) {
				return []any{blk, gpM, reverse(bitsAcc)}
			} else {
				return nil
			}
		} else {
			g := xaAirOptLSlFixGuard(blk, blks, blkidx)
			if (g == nil) {
				return nil
			} else {
				return xaAirOptLSlPeelGuards(
					nth(1, g),
					blks,
					blkidx,
					alWrap((left - 1)),
					alPut(gpM, nth(0, g), true),
					alCons(nth(2, g), bitsAcc),
					alCons(nth(3, g), alCons(nth(4, g), drops)),
				)
			}
		}
	}
}

// True when fact list `fs` contains only `"fix"` and/or `("range" lo hi)` facts (never var-referencing facts like `len-of`).
// local
func xaAirOptLSlFactsOkP(fs any) any {
	if (fs == nil) {
		return true
	} else if alEqual(alStr(alHead(fs)), "fix") {
		return xaAirOptLSlFactsOkP(alTail(fs))
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "range") &&
		pairp(alTail(alHead(fs))) &&
		pairp(alTail(alTail(alHead(fs)))) &&
		numberp(nth(1, alHead(fs))) &&
		numberp(nth(2, alHead(fs)))) {
		return xaAirOptLSlFactsOkP(alTail(fs))
	} else {
		return nil
	}
}

// Seed `gp-m` with every parameter in `ps` that carries `"fix"`, returning `'reject` on any non-fix/non-range fact.
// local
func xaAirOptLSlSeedParamFix(ps any, gpM any) any {
	if (ps == nil) {
		return gpM
	} else {
		p := alHead(ps)
		fs := xaAirVParamFacts(p)
		if (fs == nil) {
			return xaAirOptLSlSeedParamFix(alTail(ps), gpM)
		} else if alTruthy(xaAirOptLSlFactsOkP(fs)) {
			return xaAirOptLSlSeedParamFix(
				alTail(ps),
				func() any { if alTruthy(xaAirVHasFactP(fs, "fix")) { return alPut(gpM, xaAirVParamName(p), true) }; return gpM }(),
			)
		} else {
			return alSym("reject")
		}
	}
}

// True when every parameter in `ps` carries only plain, `(fix)`, or `(range lo hi)` facts.
// local
func xaAirOptLSlParamsFixOnlyP(ps any) any {
	return (!(alEq(xaAirOptLSlSeedParamFix(ps, map[any]any{}), alSym("reject"))))
}

// Collect `l.fix.word` and fixnum `h.const` definitions across `insts[i..n-1]` into `gp`.
// local
func xaAirOptLSlFixInsts(insts any, i any, n any, gp any) any {
	if (i >= n) {
		return gp
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return alHead(dsts) }; return nil }()
		dnm := func() any { if (d0 == nil) { return nil }; return xaAirVDstName(d0) }()
		isFx := alAnd(
			stringp(dnm),
			func() any {
				return alOr(
					alEqual(op, "l.fix.word"),
					func() any {
						return alAnd(
							alEqual(op, "h.const"),
							func() any {
								return alAnd(
									pairp(args),
									func() any {
										return alAnd(
											alEq(xaAirVOpTag(alHead(args)), alSym("imm-i")),
											func() any {
												return alAnd(
													numberp(xaAirVOpArg1(alHead(args))),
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
		return xaAirOptLSlFixInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(isFx) { return alPut(gp, dnm, true) }; return gp }(),
		)
	}
}

// Collect `l.fix.word` and fixnum `h.const` definitions across `blks[b..nb-1]` into `gp`.
// local
func xaAirOptLSlFixBlks(blks any, b any, nb any, gp any) any {
	if (b >= nb) {
		return gp
	} else {
		insts := xaAirBlkInsts(alVecRef(blks, b))
		return xaAirOptLSlFixBlks(blks, alWrap((b + 1)), nb, xaAirOptLSlFixInsts(insts, 0, alLen(insts), gp))
	}
}

// Candidate descriptor `(list fn body-blk gp-m bits-insts)` for a straight-line pure helper, or nil.
// local
func xaAirOptLSlCandDesc(fn any) any {
	blks := xaAirFnBlocks(fn)
	nb := alLen(blks)
	vt := xaAirFnValtbl(fn)
	if ((nb <= 0) ||
		(!mapp(xaAirFnBlkidx(fn))) ||
		(!mapp(vt)) ||
		(!(alEqual(xaAirFnCaps(fn), 0))) ||
		alTruthy(xaAirOptHInlineFnForbiddenAttrP(fn)) ||
		(!(alTruthy(xaAirOptHInlineParamsOkP(xaAirFnParams(fn), vt)))) ||
		(!(xaListLen(xaAirFnRets(fn)) == 1))) {
		return nil
	} else {
		ep := xaAirBlkParams(alVecRef(blks, 0))
		bps := func() any { if (ep == nil) { return xaAirFnParams(fn) }; return ep }()
		gp0 := xaAirOptLSlSeedParamFix(bps, map[any]any{})
		if alEq(gp0, alSym("reject")) {
			return nil
		} else {
			r := xaAirOptLSlPeelGuards(0, blks, xaAirFnBlkidx(fn), 8, gp0, nil, nil)
			if (r == nil) {
				return nil
			} else {
				return []any{fn, nth(0, r), nth(1, r), nth(2, r)}
			}
		}
	}
}

// Index pure straight-line helpers (incl. guarded `ffi-export` helpers) by function name.
// local
func xaAirOptLSlCollect(fns any, m any) any {
	if (fns == nil) {
		return m
	} else {
		d := xaAirOptLSlCandDesc(alHead(fns))
		return xaAirOptLSlCollect(
			alTail(fns),
			func() any { if (d == nil) { return m }; return alPut(m, alStr(xaAirFnName(alHead(fns))), d) }(),
		)
	}
}

// Check that every caller argument's type in `caller-vt` matches its corresponding callee parameter type.
// local
func xaAirOptLSlArgsTyOkP(ps any, args any, callerVt any) any {
	if ((ps == nil) && (args == nil)) {
		return true
	} else if ((ps == nil) || (args == nil)) {
		return nil
	} else {
		aty := xaAirVOpType(alHead(args), callerVt)
		if ((!(aty == nil)) && alEqual(alStr(aty), alStr(xaAirVParamType(alHead(ps))))) {
			return xaAirOptLSlArgsTyOkP(alTail(ps), alTail(args), callerVt)
		} else {
			return nil
		}
	}
}

// Walk linear fixnum entry-guard prefix from `bid` in a caller; returns map of guarded parameter names (proven `fix` at every non-guard call site).
// local
func xaAirOptLSlCallerGuards(bid any, blks any, blkidx any, left any, gpM any) any {
	if (left <= 0) {
		return gpM
	} else {
		g := xaAirOptLSlFixGuard(alVecRef(blks, bid), blks, blkidx)
		if (g == nil) {
			return gpM
		} else {
			return xaAirOptLSlCallerGuards(
				nth(1, g),
				blks,
				blkidx,
				alWrap((left - 1)),
				alPut(gpM, nth(0, g), true),
			)
		}
	}
}

// Check that every guarded or `(fix)`-annotated parameter in `gp-m` receives a caller argument proven `fix` in `caller-vt` or `caller-gp`.
// local
func xaAirOptLSlArgsFixP(ps any, args any, gpM any, callerVt any, callerGp any) any {
	if ((ps == nil) || (args == nil)) {
		return true
	} else if alHas(gpM, xaAirVParamName(alHead(ps))) {
		if (alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
			alTruthy(func() any {
				anm := xaAirVOpArg1(alHead(args))
				return alOr(
					alHas(callerGp, anm),
					func() any {
						return xaAirVHasFactP(xaAirVValFacts(anm, callerVt), "fix")
					},
				)
			}())) {
			return xaAirOptLSlArgsFixP(alTail(ps), alTail(args), gpM, callerVt, callerGp)
		} else {
			return nil
		}
	} else {
		return xaAirOptLSlArgsFixP(alTail(ps), alTail(args), gpM, callerVt, callerGp)
	}
}

// Substitute one AIR operand through var-replacement map `sm` (var-name -> operand).
// local
func xaAirOptLSlSubOp(o any, sm any) any {
	tg := xaAirVOpTag(o)
	if alEq(tg, alSym("var")) {
		h := alGet(sm, xaAirVOpArg1(o))
		if (h == nil) {
			return o
		} else {
			return h
		}
	} else if alEq(tg, alSym("blk-ref")) {
		return []any{alSym("blk-ref"), nth(1, o), xaAirOptLSlSubOps(nth(2, o), sm, nil)}
	} else if (alEq(tg, alSym("sw-arm")) && pairp(nth(2, o)) && alEq(alHead(nth(2, o)), alSym("blk-ref"))) {
		br := nth(2, o)
		return []any{
			alSym("sw-arm"),
			nth(1, o),
			[]any{alSym("blk-ref"), nth(1, br), xaAirOptLSlSubOps(nth(2, br), sm, nil)},
		}
	} else {
		return o
	}
}

// Substitute an operand list through `sm`.
// local
func xaAirOptLSlSubOps(ops any, sm any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLSlSubOps(alTail(ops), sm, alCons(xaAirOptLSlSubOp(alHead(ops), sm), acc))
	}
}

// Seed parameter substitution map `p_i -> arg_i`.
// local
func xaAirOptLSlBindParams(ps any, args any, sm any) any {
	if ((ps == nil) || (args == nil)) {
		return sm
	} else {
		return xaAirOptLSlBindParams(
			alTail(ps),
			alTail(args),
			alPut(sm, xaAirVParamName(alHead(ps)), alHead(args)),
		)
	}
}

// Splice renamed callee instructions `i..n-1` onto `acc`, extending local rename map `lm`.
// local
func xaAirOptLSlSplice(cinsts any, i any, n any, pfx any, lm any, acc any) any {
	if (i >= n) {
		return alCons(acc, lm)
	} else {
		ins := alVecRef(cinsts, i)
		d0 := alHead(xaAirInstDsts(ins))
		onm := xaAirVDstName(d0)
		nnm := alCat(pfx, onm)
		nargs := xaAirOptLSlSubOps(xaAirInstArgs(ins), lm, nil)
		nins := xaAirMkInst(
			[]any{[]any{nnm, xaAirVDstType(d0)}},
			xaAirInstOp(ins),
			nargs,
			xaAirInstFacts(ins),
			xaAirInstSrc(ins),
			xaAirInstAttrs(ins),
		)
		return xaAirOptLSlSplice(
			cinsts,
			alWrap((i + 1)),
			n,
			pfx,
			alPut(lm, onm, []any{alSym("var"), nnm}),
			alCons(nins, acc),
		)
	}
}

// Splice renamed callee list instructions onto `acc`, extending local rename map `lm`.
// local
func xaAirOptLSlSpliceList(xs any, pfx any, lm any, acc any) any {
	if (xs == nil) {
		return alCons(acc, lm)
	} else {
		ins := alHead(xs)
		d0 := alHead(xaAirInstDsts(ins))
		onm := xaAirVDstName(d0)
		nnm := alCat(pfx, onm)
		nargs := xaAirOptLSlSubOps(xaAirInstArgs(ins), lm, nil)
		nins := xaAirMkInst(
			[]any{[]any{nnm, xaAirVDstType(d0)}},
			xaAirInstOp(ins),
			nargs,
			xaAirInstFacts(ins),
			xaAirInstSrc(ins),
			xaAirInstAttrs(ins),
		)
		return xaAirOptLSlSpliceList(
			alTail(xs),
			pfx,
			alPut(lm, onm, []any{alSym("var"), nnm}),
			alCons(nins, acc),
		)
	}
}

// True when no key in `ks` starts with string prefix `pfx`.
// local
func xaAirOptLSlPfxFreeKeysP(ks any, pfx any, plen any) any {
	if (ks == nil) {
		return true
	} else if alTruthy(func() any {
		k := alHead(ks)
		return alAnd(
			stringp(k),
			func() any {
				return alAnd((alLen(k) >= plen), func() any { return stringEqAt(k, 0, pfx) })
			},
		)
	}()) {
		return nil
	} else {
		return xaAirOptLSlPfxFreeKeysP(alTail(ks), pfx, plen)
	}
}

// Choose a fresh prefix `<base><k>_` guaranteed unused as a prefix of any SSA var or block label in `fn`.
// local
func xaAirOptLSlFreshPfx(base any, vks any, bks any, k any) any {
	pfx := alCat(base, alCat(alStr(k), "_"))
	if (alTruthy(xaAirOptLSlPfxFreeKeysP(vks, pfx, alLen(pfx))) &&
		alTruthy(xaAirOptLSlPfxFreeKeysP(bks, pfx, alLen(pfx)))) {
		return pfx
	} else {
		return xaAirOptLSlFreshPfx(base, vks, bks, alWrap((k + 1)))
	}
}

// True when a direct `call`/`call.u` instruction has no attributes or ownership facts blocking AIR-L splicing.
// local
func xaAirOptLSlCallAttrsOkP(ins any, callerVt any) any {
	attrs := xaAirInstAttrs(ins)
	return alAnd(
		xaAirIpaCallOkP(ins, callerVt),
		func() any {
			return ((!(alTruthy(xaAirVHasAttrP(attrs, "abi")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "handler")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "safepoint")))))
		},
	)
}

// True when any parameter in `ps` carries declared AIR facts that caller arguments must cover.
// local
func xaAirOptLSlParamsHaveFactsP(ps any) any {
	if (ps == nil) {
		return nil
	} else if (!(xaAirVParamFacts(alHead(ps)) == nil)) {
		return true
	} else {
		return xaAirOptLSlParamsHaveFactsP(alTail(ps))
	}
}

// Proven AIR facts for call-site argument `a`: `ll-arg-facts` plus `caller-gp` `"fix"` and fixnum `h.const` `(range k k)`.
// local
func xaAirOptLSlArgFacts(a any, callerVt any, callerBlks any, callerGp any) any {
	fs0 := xaAirOptLlArgFacts(a, callerVt, callerBlks)
	tg := xaAirVOpTag(a)
	if (!(alEq(tg, alSym("var")))) {
		return fs0
	} else {
		anm := xaAirVOpArg1(a)
		fs1 := func() any { if alHas(callerGp, anm) { return xaAirOptFactsAdd(fs0, "fix") }; return fs0 }()
		ve := xaAirVValEntry(anm, callerVt)
		b := func() any { if (ve == nil) { return -1 }; return nth(3, ve) }()
		idx := func() any { if (ve == nil) { return -1 }; return nth(4, ve) }()
		if (numberp(b) && (b >= 0) && numberp(idx) && (idx >= 0)) {
			ins := alVecRef(xaAirBlkInsts(alVecRef(callerBlks, b)), idx)
			op := xaAirOptLicmOpstr(xaAirInstOp(ins))
			ias := xaAirInstArgs(ins)
			if (alEqual(op, "h.const") &&
				pairp(ias) &&
				alEq(xaAirVOpTag(alHead(ias)), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(alHead(ias))) &&
				alTruthy(xaAirLFixnumFits(xaAirVOpArg1(alHead(ias))))) {
				k := xaAirVOpArg1(alHead(ias))
				return xaAirOptFactsAdd(xaAirOptFactsAdd(fs1, "fix"), []any{"range", k, k})
			} else {
				return fs1
			}
		} else {
			return fs1
		}
	}
}

// Verify caller arguments cover every declared callee parameter fact (including `caller-gp` fixnum proofs).
// local
func xaAirOptLSlPfsOkLoop(bps any, cargs any, callerVt any, callerBlks any, callerGp any) any {
	if ((bps == nil) && (cargs == nil)) {
		return true
	} else if ((bps == nil) || (cargs == nil)) {
		return nil
	} else {
		pfs := xaAirVParamFacts(alHead(bps))
		if ((pfs == nil) ||
			alTruthy(xaAirOptLicmFactsSubP(pfs, xaAirOptLSlArgFacts(alHead(cargs), callerVt, callerBlks, callerGp)))) {
			return xaAirOptLSlPfsOkLoop(alTail(bps), alTail(cargs), callerVt, callerBlks, callerGp)
		} else {
			return nil
		}
	}
}

// Verify caller arguments cover callee parameter facts (when any parameter declares facts).
// local
func xaAirOptLSlPfsOkP(bps any, cargs any, callerVt any, callerBlks any, callerGp any) any {
	if (!alTruthy(xaAirOptLSlParamsHaveFactsP(bps))) {
		return true
	} else {
		return xaAirOptLSlPfsOkLoop(bps, cargs, callerVt, callerBlks, callerGp)
	}
}

// True when `need` destination facts on a call are covered by the callee's return operand or its substituted caller var.
// local
func xaAirOptLSlRetFactsOkP(need any, rvCal any, rvSub any, calleeVt any, callerVt any) any {
	if (need == nil) {
		return true
	} else if (alEq(xaAirVOpTag(rvCal), alSym("var")) &&
		alTruthy(xaAirOptLicmFactsSubP(need, xaAirVValFacts(xaAirVOpArg1(rvCal), calleeVt)))) {
		return true
	} else if (alEq(xaAirVOpTag(rvSub), alSym("var")) &&
		alTruthy(xaAirOptLicmFactsSubP(need, xaAirVValFacts(xaAirVOpArg1(rvSub), callerVt)))) {
		return true
	} else {
		return nil
	}
}

// Scan one block's instructions `i..n-1`, splicing calls to straight-line pure helpers in `cands`.
// local
func xaAirOptLSlBlkInsts(insts any, i any, n any, cands any, selfNm any, callerVt any, callerBlks any, callerGp0 any, callerGp any, compactP any, pfx0 any, sm any, cnt any, acc any, chg any) any {
	if (i >= n) {
		return []any{xaAirListToVec(reverse(acc)), sm, cnt, chg}
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		calNm := func() any {
			if ((alEqual(op, "call") || alEqual(op, "call.u")) &&
				pairp(dsts) &&
				(alTail(dsts) == nil) &&
				pairp(args) &&
				alTruthy(xaAirOptLSlCallAttrsOkP(ins, callerVt))) {
				return xaAirVCalleeName(args)
			} else {
				return nil
			}
		}()
		desc := func() any { if (stringp(calNm) && (!(alEqual(calNm, selfNm)))) { return alGet(cands, calNm) }; return nil }()
		callee := func() any { if (desc == nil) { return nil }; return nth(0, desc) }()
		cargs := func() any { if (desc == nil) { return nil }; return xaAirOptLSlSubOps(alTail(args), sm, nil) }()
		bps := func() any {
			if (desc == nil) {
				return nil
			} else {
				cb0 := alVecRef(xaAirFnBlocks(callee), 0)
				ep := xaAirBlkParams(cb0)
				if (ep == nil) {
					return xaAirFnParams(callee)
				} else {
					return ep
				}
			}
		}()
		bodyB := func() any { if (desc == nil) { return nil }; return nth(1, desc) }()
		rv0 := func() any { if (bodyB == nil) { return nil }; return xaAirOptLIcRet1(bodyB) }()
		needF := xaAirInstFacts(ins)
		useGp := func() any { if (alTruthy(compactP) && (!(desc == nil)) && pairp(nth(3, desc))) { return callerGp0 }; return callerGp }()
		if ((!(desc == nil)) &&
			(xaListLen(cargs) == xaListLen(bps)) &&
			alEqual(alStr(xaAirVDstType(alHead(dsts))), alStr(alHead(xaAirFnRets(callee)))) &&
			alTruthy(xaAirOptLSlArgsTyOkP(bps, alTail(args), callerVt)) &&
			alTruthy(xaAirOptLSlArgsFixP(bps, cargs, nth(2, desc), callerVt, useGp)) &&
			alTruthy(xaAirOptLSlPfsOkP(bps, cargs, callerVt, callerBlks, useGp)) &&
			alTruthy(xaAirOptLSlRetFactsOkP(
				needF,
				rv0,
				xaAirOptLSlSubOp(rv0, xaAirOptLSlBindParams(bps, cargs, map[any]any{})),
				xaAirFnValtbl(callee),
				callerVt,
			))) {
			lm0 := xaAirOptLSlBindParams(bps, cargs, map[any]any{})
			pfx := alCat(pfx0, alCat(alStr(cnt), "_"))
			sp0 := xaAirOptLSlSpliceList(nth(3, desc), pfx, lm0, acc)
			sp := xaAirOptLSlSplice(
				xaAirBlkInsts(bodyB),
				0,
				alLen(xaAirBlkInsts(bodyB)),
				pfx,
				alTail(sp0),
				alHead(sp0),
			)
			rv := xaAirOptLSlSubOp(rv0, alTail(sp))
			if alEq(xaAirVOpTag(rv), alSym("var")) {
				return xaAirOptLSlBlkInsts(
					insts,
					alWrap((i + 1)),
					n,
					cands,
					selfNm,
					callerVt,
					callerBlks,
					callerGp0,
					callerGp,
					compactP,
					pfx0,
					alPut(sm, xaAirVDstName(alHead(dsts)), rv),
					alWrap((cnt + 1)),
					alHead(sp),
					true,
				)
			} else {
				nins := func() any {
					if (alLen(sm) == 0) {
						return ins
					} else {
						return xaAirMkInst(
							dsts,
							op0,
							xaAirOptLSlSubOps(args, sm, nil),
							needF,
							xaAirInstSrc(ins),
							xaAirInstAttrs(ins),
						)
					}
				}()
				return xaAirOptLSlBlkInsts(
					insts,
					alWrap((i + 1)),
					n,
					cands,
					selfNm,
					callerVt,
					callerBlks,
					callerGp0,
					callerGp,
					compactP,
					pfx0,
					sm,
					cnt,
					alCons(nins, acc),
					chg,
				)
			}
		} else {
			nins := func() any {
				if (alLen(sm) == 0) {
					return ins
				} else {
					return xaAirMkInst(
						dsts,
						op0,
						xaAirOptLSlSubOps(args, sm, nil),
						needF,
						xaAirInstSrc(ins),
						xaAirInstAttrs(ins),
					)
				}
			}()
			return xaAirOptLSlBlkInsts(
				insts,
				alWrap((i + 1)),
				n,
				cands,
				selfNm,
				callerVt,
				callerBlks,
				callerGp0,
				callerGp,
				compactP,
				pfx0,
				sm,
				cnt,
				alCons(nins, acc),
				chg,
			)
		}
	}
}

// Apply accumulated substitution `sm` across all blocks of `fn` when any splice occurred.
// local
func xaAirOptLSlApplySm(blocks any, b any, nb any, sm any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ni := alLen(insts)
		ninsts := xaAirOptLSlApplyInsts(insts, 0, ni, sm, nil)
		tm := xaAirBlkTerm(blk)
		ntm := func() any {
			if (tm == nil) {
				return nil
			} else {
				return xaAirMkTerm(
					xaAirTermOp(tm),
					xaAirOptLSlSubOps(xaAirTermArgs(tm), sm, nil),
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				)
			}
		}()
		return xaAirOptLSlApplySm(
			blocks,
			alWrap((b + 1)),
			nb,
			sm,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				ninsts,
				ntm,
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Helper for `xa-air-opt-l-sl-apply-sm` over one block's instructions.
// local
func xaAirOptLSlApplyInsts(insts any, i any, n any, sm any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptLSlApplyInsts(
			insts,
			alWrap((i + 1)),
			n,
			sm,
			alCons(xaAirMkInst(
				xaAirInstDsts(ins),
				xaAirInstOp(ins),
				xaAirOptLSlSubOps(xaAirInstArgs(ins), sm, nil),
				xaAirInstFacts(ins),
				xaAirInstSrc(ins),
				xaAirInstAttrs(ins),
			), acc),
		)
	}
}

// Inline a plain `tailcall`/`tailcall.u` terminator (no `ret-guard`/ABI/handler attrs) into `blk` if its callee is in `cands`.
// local
func xaAirOptLSlTryTail(blk any, cands any, selfNm any, callerVt any, callerBlks any, callerGp0 any, callerGp any, compactP any, callerRet any, pfx0 any, sm any, cnt any) any {
	tm := xaAirBlkTerm(blk)
	top := func() any {
		if (tm == nil) {
			return ""
		} else {
			o := xaAirTermOp(tm)
			if stringp(o) {
				return o
			} else {
				return alStr(o)
			}
		}
	}()
	targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
	if (!((alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) &&
		(xaAirTermAttrs(tm) == nil) &&
		pairp(targs) &&
		stringp(callerRet))) {
		return nil
	} else {
		calNm := xaAirVCalleeName(targs)
		desc := func() any { if (stringp(calNm) && (!(alEqual(calNm, selfNm)))) { return alGet(cands, calNm) }; return nil }()
		callee := func() any { if (desc == nil) { return nil }; return nth(0, desc) }()
		cargs := func() any { if (desc == nil) { return nil }; return xaAirOptLSlSubOps(alTail(targs), sm, nil) }()
		bps := func() any {
			if (desc == nil) {
				return nil
			} else {
				cb0 := alVecRef(xaAirFnBlocks(callee), 0)
				ep := xaAirBlkParams(cb0)
				if (ep == nil) {
					return xaAirFnParams(callee)
				} else {
					return ep
				}
			}
		}()
		useGp := func() any { if (alTruthy(compactP) && (!(desc == nil)) && pairp(nth(3, desc))) { return callerGp0 }; return callerGp }()
		if ((!(desc == nil)) &&
			(xaListLen(cargs) == xaListLen(bps)) &&
			alEqual(callerRet, alStr(alHead(xaAirFnRets(callee)))) &&
			alTruthy(xaAirOptLSlArgsTyOkP(bps, alTail(targs), callerVt)) &&
			alTruthy(xaAirOptLSlArgsFixP(bps, cargs, nth(2, desc), callerVt, useGp)) &&
			alTruthy(xaAirOptLSlPfsOkP(bps, cargs, callerVt, callerBlks, useGp))) {
			bodyB := nth(1, desc)
			lm0 := xaAirOptLSlBindParams(bps, cargs, map[any]any{})
			pfx := alCat(pfx0, alCat(alStr(cnt), "_"))
			curI := xaAirBlkInsts(blk)
			acc0 := xaAirOptLIcPushVec(curI, 0, alLen(curI), nil)
			sp0 := xaAirOptLSlSpliceList(nth(3, desc), pfx, lm0, acc0)
			sp := xaAirOptLSlSplice(
				xaAirBlkInsts(bodyB),
				0,
				alLen(xaAirBlkInsts(bodyB)),
				pfx,
				alTail(sp0),
				alHead(sp0),
			)
			rv := xaAirOptLSlSubOp(xaAirOptLIcRet1(bodyB), alTail(sp))
			nblk := xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				xaAirListToVec(reverse(alHead(sp))),
				xaAirMkTerm("ret", []any{rv}, xaAirTermSrc(tm), nil),
				xaAirBlkAttrs(blk),
			)
			return []any{nblk, alWrap((cnt + 1)), true}
		} else {
			return nil
		}
	}
}

// Transitively resolve variable substitution chain `sm` (so out-of-order block vectors `[entry, use, def]` never leave dangling deleted defs).
// local
func xaAirOptLSlResOp(o any, sm any, left any) any {
	if (!(alEq(xaAirVOpTag(o), alSym("var")))) {
		return o
	} else {
		h := alGet(sm, xaAirVOpArg1(o))
		if (h == nil) {
			return o
		} else if (left <= 0) {
			return nil
		} else {
			return xaAirOptLSlResOp(h, sm, alWrap((left - 1)))
		}
	}
}

// Flatten `sm` so every mapped key resolves directly to its final non-deleted operand.
// local
func xaAirOptLSlFlattenSm(ks any, sm any, lim any, out any) any {
	if (ks == nil) {
		return out
	} else {
		rv := xaAirOptLSlResOp(alGet(sm, alHead(ks)), sm, lim)
		if (rv == nil) {
			return nil
		} else {
			return xaAirOptLSlFlattenSm(alTail(ks), sm, lim, alPut(out, alHead(ks), rv))
		}
	}
}

// Inline straight-line pure-ALU helpers across one caller function, then run demanded-mask cleanup.
// local
func xaAirOptLSlInlineFn(fn any, cands any) any {
	if ((!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt")))) ||
		(!mapp(xaAirFnValtbl(fn))) ||
		(!mapp(xaAirFnBlkidx(fn)))) {
		return fn
	} else {
		blks := xaAirFnBlocks(fn)
		nb := alLen(blks)
		selfNm := alStr(xaAirFnName(fn))
		callerVt := xaAirFnValtbl(fn)
		callerBi := xaAirFnBlkidx(fn)
		compactP := xaAirVHasAttrP(xaAirFnAttrs(fn), "wasm-compact")
		callerGp0 := func() any { if (nb > 0) { return xaAirOptLSlCallerGuards(0, blks, callerBi, 8, map[any]any{}) }; return map[any]any{} }()
		callerGp := xaAirOptLSlFixBlks(blks, 0, nb, callerGp0)
		rets := xaAirFnRets(fn)
		callerRet := func() any { if (pairp(rets) && (alTail(rets) == nil)) { return alStr(alHead(rets)) }; return nil }()
		pfx0 := xaAirOptLSlFreshPfx("_sl", mapKeys(callerVt), mapKeys(callerBi), 0)
		r := xaAirOptLSlBlks(
			blks,
			0,
			nb,
			cands,
			selfNm,
			callerVt,
			callerGp0,
			callerGp,
			compactP,
			callerRet,
			pfx0,
			map[any]any{},
			0,
			nil,
			nil,
		)
		if (nth(2, r) == nil) {
			return fn
		} else {
			b1 := xaAirListToVec(reverse(nth(0, r)))
			sm0 := nth(1, r)
			smN := alLen(sm0)
			sm1 := func() any { if (smN == 0) { return sm0 }; return xaAirOptLSlFlattenSm(mapKeys(sm0), sm0, alWrap((smN + 1)), map[any]any{}) }()
			if (sm1 == nil) {
				return fn
			} else {
				b2 := func() any { if (smN == 0) { return b1 }; return xaAirOptLSlApplySm(b1, 0, nb, sm1, nil) }()
				return xaAirOptLDemandedMaskFn(xaAirOptLFnCore(xaAirOptRebuildFnBi(fn, b2, callerBi)))
			}
		}
	}
}

// Loop over blocks `b..nb-1` splicing calls and tailcalls to straight-line pure helpers.
// local
func xaAirOptLSlBlks(blks any, b any, nb any, cands any, selfNm any, callerVt any, callerGp0 any, callerGp any, compactP any, callerRet any, pfx0 any, sm any, cnt any, acc any, chg any) any {
	if (b >= nb) {
		return []any{acc, sm, chg}
	} else {
		blk := alVecRef(blks, b)
		r := xaAirOptLSlBlkInsts(
			xaAirBlkInsts(blk),
			0,
			alLen(xaAirBlkInsts(blk)),
			cands,
			selfNm,
			callerVt,
			blks,
			callerGp0,
			callerGp,
			compactP,
			pfx0,
			sm,
			cnt,
			nil,
			nil,
		)
		nblk0 := xaAirMkBlk(
			xaAirBlkId(blk),
			xaAirBlkName(blk),
			xaAirBlkParams(blk),
			nth(0, r),
			xaAirBlkTerm(blk),
			xaAirBlkAttrs(blk),
		)
		tr := xaAirOptLSlTryTail(
			nblk0,
			cands,
			selfNm,
			callerVt,
			blks,
			callerGp0,
			callerGp,
			compactP,
			callerRet,
			pfx0,
			nth(1, r),
			nth(2, r),
		)
		nblk := func() any { if (tr == nil) { return nblk0 }; return nth(0, tr) }()
		cnt1 := func() any { if (tr == nil) { return nth(2, r) }; return nth(1, tr) }()
		chg1 := alOr(chg, func() any { return alOr(nth(3, r), func() any { return (!(tr == nil)) }) })
		return xaAirOptLSlBlks(
			blks,
			alWrap((b + 1)),
			nb,
			cands,
			selfNm,
			callerVt,
			callerGp0,
			callerGp,
			compactP,
			callerRet,
			pfx0,
			nth(1, r),
			cnt1,
			alCons(nblk, acc),
			chg1,
		)
	}
}

// One sweep of straight-line pure-ALU helper inlining across `fns`; returns `(fns1 . changed)`.
// local
func xaAirOptLSlModSweep(fns any, cands any, acc any, chg any) any {
	if (fns == nil) {
		return alCons(reverse(acc), chg)
	} else {
		f0 := alHead(fns)
		f1 := xaAirOptLSlInlineFn(f0, cands)
		return xaAirOptLSlModSweep(
			alTail(fns),
			cands,
			alCons(f1, acc),
			alOr(chg, func() any { return (!(alEq(f1, f0))) }),
		)
	}
}

// Verify all blocks `bi..nb-1` of a pure-scalar loop candidate contain only pure ALU ops, plain/fix params, and `jump`/`br`/`ret1` terms.
// local
func xaAirOptLSlLoopBlksOkP(blks any, bi any, nb any, tot any, maxIns any) any {
	if (bi >= nb) {
		return (tot <= maxIns)
	} else {
		blk := alVecRef(blks, bi)
		insts := xaAirBlkInsts(blk)
		ni := alLen(insts)
		tm := xaAirBlkTerm(blk)
		top := func() any {
			if (tm == nil) {
				return ""
			} else {
				o := xaAirTermOp(tm)
				if stringp(o) {
					return o
				} else {
					return alStr(o)
				}
			}
		}()
		targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		tok := ((alEqual(top, "ret") && pairp(targs) && (alTail(targs) == nil)) ||
			(alEqual(top, "jump") &&
				pairp(targs) &&
				(alTail(targs) == nil) &&
				alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref"))) ||
			(alEqual(top, "br") &&
				(xaListLen(targs) == 3) &&
				alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) &&
				alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref"))))
		if (alTruthy(tok) &&
			alTruthy(xaAirOptLIcArmOkP(insts, 0, ni)) &&
			alTruthy(xaAirOptLSlParamsFixOnlyP(xaAirBlkParams(blk))) &&
			(!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler"))))) {
			return xaAirOptLSlLoopBlksOkP(blks, alWrap((bi + 1)), nb, alWrap((tot + ni)), maxIns)
		} else {
			return nil
		}
	}
}

// Increment call-site count for `nm` in `cm`.
// local
func xaAirOptLSlCcInc(cm any, nm any) any {
	if (!stringp(nm)) {
		return cm
	} else {
		v := alGet(cm, nm)
		return alPut(cm, nm, func() any { if (v == nil) { return 1 }; return alWrap((v + 1)) }())
	}
}

// Count direct calls across `insts[i..n-1]`.
// local
func xaAirOptLSlCcInsts(insts any, i any, n any, cm any) any {
	if (i >= n) {
		return cm
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		cm1 := func() any { if (alEqual(op, "call") || alEqual(op, "call.u")) { return xaAirOptLSlCcInc(cm, xaAirVCalleeName(xaAirInstArgs(ins))) }; return cm }()
		return xaAirOptLSlCcInsts(insts, alWrap((i + 1)), n, cm1)
	}
}

// Count direct calls and tailcalls across `blks[b..nb-1]`.
// local
func xaAirOptLSlCcBlks(blks any, b any, nb any, cm any) any {
	if (b >= nb) {
		return cm
	} else {
		blk := alVecRef(blks, b)
		insts := xaAirBlkInsts(blk)
		cm1 := xaAirOptLSlCcInsts(insts, 0, alLen(insts), cm)
		tm := xaAirBlkTerm(blk)
		top := func() any {
			if (tm == nil) {
				return ""
			} else {
				o := xaAirTermOp(tm)
				if stringp(o) {
					return o
				} else {
					return alStr(o)
				}
			}
		}()
		cm2 := func() any { if (alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) { return xaAirOptLSlCcInc(cm1, xaAirVCalleeName(xaAirTermArgs(tm))) }; return cm1 }()
		return xaAirOptLSlCcBlks(blks, alWrap((b + 1)), nb, cm2)
	}
}

// Count total direct call/tailcall sites per callee across `fns`.
// local
func xaAirOptLSlCallCounts(fns any, cm any) any {
	if (fns == nil) {
		return cm
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaAirOptLSlCallCounts(alTail(fns), xaAirOptLSlCcBlks(blks, 0, alLen(blks), cm))
	}
}

// Collect pure-scalar multi-block loop helpers for tail/single-site splicing (`<= 36` blks for single-site, `<= 16` otherwise).
// local
func xaAirOptLSlLoopCollect(fns any, cc any, m any) any {
	if (fns == nil) {
		return m
	} else {
		f := alHead(fns)
		nm := alStr(xaAirFnName(f))
		blks := xaAirFnBlocks(f)
		nb := alLen(blks)
		at := xaAirFnAttrs(f)
		vt := xaAirFnValtbl(f)
		cnt := func() any {
			v := alGet(cc, nm)
			if (v == nil) {
				return 0
			} else {
				return v
			}
		}()
		singleP := (cnt == 1)
		maxB := func() any { if alTruthy(singleP) { return 36 }; return 16 }()
		maxI := func() any { if alTruthy(singleP) { return 280 }; return 140 }()
		bps := func() any { if (nb <= 0) { return nil }; return xaAirOptLSlCalleeBps(f) }()
		gpM := func() any { if (nb >= 2) { return xaAirOptLSlSeedParamFix(bps, map[any]any{}) }; return alSym("reject") }()
		ok := alAnd(
			(nb >= 2),
			func() any {
				return alAnd(
					(nb <= maxB),
					func() any {
						return alAnd(
							mapp(vt),
							func() any {
								return alAnd(
									(!(alEq(gpM, alSym("reject")))),
									func() any {
										return alAnd(
											alEqual(xaAirFnCaps(f), 0),
											func() any {
												return alAnd(
													(!alTruthy(xaAirOptHInlineFnForbiddenAttrP(f))),
													func() any {
														return alAnd(
															(!(alTruthy(xaAirVHasAttrP(at, "ffi-export")))),
															func() any {
																return alAnd(
																	xaAirOptHInlineParamsOkP(xaAirFnParams(f), vt),
																	func() any {
																		return alAnd(
																			(xaListLen(xaAirFnRets(f)) == 1),
																			func() any {
																				return xaAirOptLSlLoopBlksOkP(blks, 0, nb, 0, maxI)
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
		return xaAirOptLSlLoopCollect(
			alTail(fns),
			cc,
			func() any { if alTruthy(ok) { return alPut(m, nm, []any{f, singleP, bps, gpM}) }; return m }(),
		)
	}
}

// Prefix block-ref target names (with disjoint `"b_"` namespace) and SSA var names across an operand for loop splicing.
// local
func xaAirOptLSlRenOp(o any, pfx any) any {
	tg := xaAirVOpTag(o)
	if alEq(tg, alSym("var")) {
		return []any{alSym("var"), alCat(pfx, xaAirVOpArg1(o))}
	} else if alEq(tg, alSym("blk-ref")) {
		return []any{
			alSym("blk-ref"),
			alCat(pfx, alCat("b_", nth(1, o))),
			xaAirOptLSlRenOps(nth(2, o), pfx, nil),
		}
	} else {
		return o
	}
}

// Prefix all operands in `ops` with `pfx`.
// local
func xaAirOptLSlRenOps(ops any, pfx any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLSlRenOps(alTail(ops), pfx, alCons(xaAirOptLSlRenOp(alHead(ops), pfx), acc))
	}
}

// Prefix all parameter names in `ps` with `pfx`, preserving only verified `"fix"` facts (never unverified `(range ...)`).
// local
func xaAirOptLSlRenParams(ps any, pfx any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		nnm := alCat(pfx, xaAirVParamName(p))
		ty := xaAirVParamType(p)
		fs := xaAirVParamFacts(p)
		np := func() any { if alTruthy(xaAirVHasFactP(fs, "fix")) { return []any{nnm, ty, []any{"fix"}} }; return []any{nnm, ty} }()
		return xaAirOptLSlRenParams(alTail(ps), pfx, alCons(np, acc))
	}
}

// Prefix dst names and operand names across `insts[i..n-1]`.
// local
func xaAirOptLSlRenInsts(insts any, i any, n any, pfx any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		d0 := alHead(xaAirInstDsts(ins))
		nins := xaAirMkInst(
			[]any{[]any{alCat(pfx, xaAirVDstName(d0)), xaAirVDstType(d0)}},
			xaAirInstOp(ins),
			xaAirOptLSlRenOps(xaAirInstArgs(ins), pfx, nil),
			xaAirInstFacts(ins),
			xaAirInstSrc(ins),
			xaAirInstAttrs(ins),
		)
		return xaAirOptLSlRenInsts(insts, alWrap((i + 1)), n, pfx, alCons(nins, acc))
	}
}

// Clone callee blocks `bi..nb-1` with prefix `pfx` and IDs from `next-id`; if `ret-cont` is non-nil, rewrite `ret v` -> `jump ret-cont v`.
// local
func xaAirOptLSlCloneLoopBlks(cblks any, bi any, nb any, pfx any, fnPs any, retCont any, nextId any, acc any) any {
	if (bi >= nb) {
		return reverse(acc)
	} else {
		b := alVecRef(cblks, bi)
		bps0 := func() any { if ((bi == 0) && (xaAirBlkParams(b) == nil)) { return fnPs }; return xaAirBlkParams(b) }()
		nbps := xaAirOptLSlRenParams(bps0, pfx, nil)
		ninsts := xaAirOptLSlRenInsts(xaAirBlkInsts(b), 0, alLen(xaAirBlkInsts(b)), pfx, nil)
		tm := xaAirBlkTerm(b)
		top0 := xaAirTermOp(tm)
		top := func() any { if stringp(top0) { return top0 }; return alStr(top0) }()
		rargs := xaAirOptLSlRenOps(xaAirTermArgs(tm), pfx, nil)
		ntm := func() any { if (stringp(retCont) && alEqual(top, "ret")) { return xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), retCont, rargs}}, xaAirTermSrc(tm), nil) }; return xaAirMkTerm(top0, rargs, xaAirTermSrc(tm), xaAirTermAttrs(tm)) }()
		nb1 := xaAirMkBlk(
			nextId,
			alCat(pfx, alCat("b_", xaAirBlkName(b))),
			nbps,
			ninsts,
			ntm,
			xaAirBlkAttrs(b),
		)
		return xaAirOptLSlCloneLoopBlks(
			cblks,
			alWrap((bi + 1)),
			nb,
			pfx,
			fnPs,
			retCont,
			alWrap((nextId + 1)),
			alCons(nb1, acc),
		)
	}
}

// Copy slice `insts[i..end-1]` into a vector.
// local
func xaAirOptLSlSliceInsts(insts any, i any, end any, acc any) any {
	if (i >= end) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirOptLSlSliceInsts(insts, alWrap((i + 1)), end, alCons(alVecRef(insts, i), acc))
	}
}

// True when any instruction in `insts[i..n-1]` opens/closes a catch/arena region or is an `h.case`.
// local
func xaAirOptLSlInstsRegionP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		o := xaAirInstOp(alVecRef(insts, i))
		s := func() any { if stringp(o) { return o }; return alStr(o) }()
		return alOr(
			alEqual(s, "h.case"),
			func() any {
				return alOr(stringEqAt(s, 0, "h.catch"), func() any { return stringEqAt(s, 0, "h.arena") })
			},
		)
	}()) {
		return true
	} else {
		return xaAirOptLSlInstsRegionP(insts, alWrap((i + 1)), n)
	}
}

// True when any block in `blks[b..nb-1]` contains a catch/arena region or `h.case` instruction.
// local
func xaAirOptLSlHasRegionP(blks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blks, b))
		if alTruthy(xaAirOptLSlInstsRegionP(insts, 0, alLen(insts))) {
			return true
		} else {
			return xaAirOptLSlHasRegionP(blks, alWrap((b + 1)), nb)
		}
	}
}

// Return entry block parameters of `callee`, falling back to function-level parameters when entry block omits them.
// local
func xaAirOptLSlCalleeBps(callee any) any {
	ep := xaAirBlkParams(alVecRef(xaAirFnBlocks(callee), 0))
	if (ep == nil) {
		return xaAirFnParams(callee)
	} else {
		return ep
	}
}

// Verify every `ret` operand across `cblks[bi..cnb-1]` covers `need` facts after `ren-params` cloning.
// local
func xaAirOptLSlLoopRetsOkP(cblks any, bi any, cnb any, calleeVt any, need any) any {
	if ((need == nil) || (bi >= cnb)) {
		return true
	} else {
		rv := xaAirOptLIcRet1(alVecRef(cblks, bi))
		if (rv == nil) {
			return xaAirOptLSlLoopRetsOkP(cblks, alWrap((bi + 1)), cnb, calleeVt, need)
		} else if alEq(xaAirVOpTag(rv), alSym("var")) {
			ve := xaAirVValEntry(xaAirVOpArg1(rv), calleeVt)
			fs := func() any { if (ve == nil) { return nil }; return nth(2, ve) }()
			idx := func() any { if (ve == nil) { return -1 }; return nth(4, ve) }()
			pfs := func() any {
				if (numberp(idx) && (idx >= 0)) {
					return fs
				} else if alTruthy(xaAirVHasFactP(fs, "fix")) {
					return []any{"fix"}
				} else {
					return nil
				}
			}()
			if alTruthy(xaAirOptLicmFactsSubP(need, pfs)) {
				return xaAirOptLSlLoopRetsOkP(cblks, alWrap((bi + 1)), cnb, calleeVt, need)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Find the first non-tail `(call (sym single-site-loop) ...)` in `insts[i..n-1]`; returns `(list i callee dst args facts)` or nil.
// local
func xaAirOptLSlFindNtLoop(insts any, i any, n any, lcands any, selfNm any, callerVt any, callerBlks any, callerGp any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		if ((alEqual(op, "call") || alEqual(op, "call.u")) &&
			pairp(dsts) &&
			(alTail(dsts) == nil) &&
			pairp(args) &&
			alTruthy(xaAirOptLSlCallAttrsOkP(ins, callerVt))) {
			cnm := xaAirVCalleeName(args)
			ent := func() any { if (stringp(cnm) && (!(alEqual(cnm, selfNm)))) { return alGet(lcands, cnm) }; return nil }()
			d0 := alHead(dsts)
			if (pairp(ent) &&
				(!(nth(1, ent) == nil)) &&
				alTruthy(func() any {
					cfn := nth(0, ent)
					bps := nth(2, ent)
					gpM := nth(3, ent)
					cblks := xaAirFnBlocks(cfn)
					return alAnd(
						(xaListLen(alTail(args)) == xaListLen(bps)),
						func() any {
							return alAnd(
								alEqual(alStr(xaAirVDstType(d0)), alStr(alHead(xaAirFnRets(cfn)))),
								func() any {
									return alAnd(
										xaAirOptLSlArgsTyOkP(bps, alTail(args), callerVt),
										func() any {
											return alAnd(
												xaAirOptLSlArgsFixP(bps, alTail(args), gpM, callerVt, callerGp),
												func() any {
													return alAnd(
														xaAirOptLSlPfsOkP(bps, alTail(args), callerVt, callerBlks, callerGp),
														func() any {
															return xaAirOptLSlLoopRetsOkP(cblks, 0, alLen(cblks), xaAirFnValtbl(cfn), xaAirInstFacts(ins))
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
				return []any{i, nth(0, ent), d0, alTail(args), xaAirInstFacts(ins)}
			} else {
				return xaAirOptLSlFindNtLoop(insts, alWrap((i + 1)), n, lcands, selfNm, callerVt, callerBlks, callerGp)
			}
		} else {
			return xaAirOptLSlFindNtLoop(insts, alWrap((i + 1)), n, lcands, selfNm, callerVt, callerBlks, callerGp)
		}
	}
}

// Merge effects of all spliced cyclic callees in `cfns` onto `fn` (including `div` bit 64 unless `fn` is `total`).
// local
func xaAirOptLSlMergeEffs(fn any, cfns any) any {
	if (cfns == nil) {
		return fn
	} else {
		return xaAirOptLSlMergeEffs(xaAirOptLlMergeEff(fn, alHead(cfns)), alTail(cfns))
	}
}

// Splice pure-scalar multi-block loop tailcalls and single-site non-tail loop calls into `fn`.
// local
func xaAirOptLSlTailLoopFn(fn any, lcands any) any {
	blks := xaAirFnBlocks(fn)
	nb := alLen(blks)
	if ((!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt")))) ||
		(!mapp(xaAirFnValtbl(fn))) ||
		(!mapp(xaAirFnBlkidx(fn))) ||
		(nb > 56) ||
		alTruthy(xaAirOptHasHandlerP(blks, 0, nb)) ||
		alTruthy(xaAirOptLSlHasRegionP(blks, 0, nb))) {
		return fn
	} else {
		selfNm := alStr(xaAirFnName(fn))
		callerVt := xaAirFnValtbl(fn)
		callerBi := xaAirFnBlkidx(fn)
		callerGp := xaAirOptLSlFixBlks(
			blks,
			0,
			nb,
			func() any { if (nb > 0) { return xaAirOptLSlCallerGuards(0, blks, callerBi, 8, map[any]any{}) }; return map[any]any{} }(),
		)
		rets := xaAirFnRets(fn)
		cret := func() any { if (pairp(rets) && (alTail(rets) == nil)) { return alStr(alHead(rets)) }; return nil }()
		pfx0 := xaAirOptLSlFreshPfx("_lp", mapKeys(callerVt), mapKeys(callerBi), 0)
		r := xaAirOptLSlTlScan(
			blks,
			0,
			nb,
			lcands,
			selfNm,
			callerVt,
			callerGp,
			cret,
			pfx0,
			nb,
			0,
			nil,
			nil,
			nil,
		)
		if (nth(2, r) == nil) {
			return fn
		} else {
			allB := xaAirListToVec(xaAppendFast(reverse(nth(0, r)), nth(1, r)))
			fn1 := xaAirOptLSlMergeEffs(xaAirOptRebuildFn(fn, allB), nth(2, r))
			return xaAirOptLDemandedMaskFn(xaAirOptLFnCore(fn1))
		}
	}
}

// Scan blocks `b..nb-1` for single-site non-tail loop calls or plain tailcall loops; returns `(list upd-blks-rev appended-blks-fwd spliced-callees)`.
// local
func xaAirOptLSlTlScan(blks any, b any, nb any, lcands any, selfNm any, callerVt any, callerGp any, cret any, pfx0 any, nextId any, cnt any, bacc any, appAcc any, cfns any) any {
	if (b >= nb) {
		return []any{bacc, appAcc, cfns}
	} else {
		blk := alVecRef(blks, b)
		insts := xaAirBlkInsts(blk)
		ni := alLen(insts)
		nt := func() any { if (nextId < 60) { return xaAirOptLSlFindNtLoop(insts, 0, ni, lcands, selfNm, callerVt, blks, callerGp) }; return nil }()
		if (!(nt == nil)) {
			ci := nth(0, nt)
			callee := nth(1, nt)
			d0 := nth(2, nt)
			cargs := nth(3, nt)
			dfacts := nth(4, nt)
			cblks := xaAirFnBlocks(callee)
			cnb := alLen(cblks)
			pfx := alCat(pfx0, alCat(alStr(cnt), "_"))
			contNm := alCat(pfx, "_cont")
			cloned := xaAirOptLSlCloneLoopBlks(cblks, 0, cnb, pfx, xaAirFnParams(callee), contNm, nextId, nil)
			b0Nm := alCat(pfx, alCat("b_", xaAirBlkName(alVecRef(cblks, 0))))
			bPre := xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				xaAirOptLSlSliceInsts(insts, 0, ci, nil),
				xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), b0Nm, cargs}}, nil, nil),
				xaAirBlkAttrs(blk),
			)
			cparam := func() any { if (dfacts == nil) { return []any{xaAirVDstName(d0), xaAirVDstType(d0)} }; return []any{xaAirVDstName(d0), xaAirVDstType(d0), dfacts} }()
			bCont := xaAirMkBlk(
				alWrap((nextId + cnb)),
				contNm,
				[]any{cparam},
				xaAirOptLSlSliceInsts(insts, alWrap((ci + 1)), ni, nil),
				xaAirBlkTerm(blk),
				nil,
			)
			return xaAirOptLSlTlScan(
				blks,
				alWrap((b + 1)),
				nb,
				lcands,
				selfNm,
				callerVt,
				callerGp,
				cret,
				pfx0,
				alWrap((alWrap((nextId + cnb)) + 1)),
				alWrap((cnt + 1)),
				alCons(bPre, bacc),
				xaAppendFast(appAcc, xaAppendFast(cloned, []any{bCont})),
				alCons(callee, cfns),
			)
		} else {
			tm := xaAirBlkTerm(blk)
			top := func() any {
				if (tm == nil) {
					return ""
				} else {
					o := xaAirTermOp(tm)
					if stringp(o) {
						return o
					} else {
						return alStr(o)
					}
				}
			}()
			targs := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
			calNm := func() any {
				if ((alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) &&
					(xaAirTermAttrs(tm) == nil) &&
					pairp(targs) &&
					stringp(cret)) {
					return xaAirVCalleeName(targs)
				} else {
					return nil
				}
			}()
			ent := func() any { if (stringp(calNm) && (!(alEqual(calNm, selfNm))) && (nextId < 60)) { return alGet(lcands, calNm) }; return nil }()
			callee := func() any { if pairp(ent) { return nth(0, ent) }; return nil }()
			bps := func() any { if pairp(ent) { return nth(2, ent) }; return nil }()
			gpM := func() any { if pairp(ent) { return nth(3, ent) }; return nil }()
			if ((!(callee == nil)) &&
				(xaListLen(alTail(targs)) == xaListLen(bps)) &&
				alEqual(cret, alStr(alHead(xaAirFnRets(callee)))) &&
				alTruthy(xaAirOptLSlArgsTyOkP(bps, alTail(targs), callerVt)) &&
				alTruthy(xaAirOptLSlArgsFixP(bps, alTail(targs), gpM, callerVt, callerGp)) &&
				alTruthy(xaAirOptLSlPfsOkP(bps, alTail(targs), callerVt, blks, callerGp))) {
				cblks := xaAirFnBlocks(callee)
				cnb := alLen(cblks)
				pfx := alCat(pfx0, alCat(alStr(cnt), "_"))
				cloned := xaAirOptLSlCloneLoopBlks(cblks, 0, cnb, pfx, xaAirFnParams(callee), nil, nextId, nil)
				b0Nm := alCat(pfx, alCat("b_", xaAirBlkName(alVecRef(cblks, 0))))
				nblk := xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					insts,
					xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), b0Nm, alTail(targs)}}, xaAirTermSrc(tm), nil),
					xaAirBlkAttrs(blk),
				)
				return xaAirOptLSlTlScan(
					blks,
					alWrap((b + 1)),
					nb,
					lcands,
					selfNm,
					callerVt,
					callerGp,
					cret,
					pfx0,
					alWrap((nextId + cnb)),
					alWrap((cnt + 1)),
					alCons(nblk, bacc),
					xaAppendFast(appAcc, cloned),
					alCons(callee, cfns),
				)
			} else {
				return xaAirOptLSlTlScan(
					blks,
					alWrap((b + 1)),
					nb,
					lcands,
					selfNm,
					callerVt,
					callerGp,
					cret,
					pfx0,
					nextId,
					cnt,
					alCons(blk, bacc),
					appAcc,
					cfns,
				)
			}
		}
	}
}

// One sweep of loop splicing across `fns`.
// local
func xaAirOptLSlTlSweep(fns any, lcands any, acc any, chg any) any {
	if (fns == nil) {
		return alCons(reverse(acc), chg)
	} else {
		f0 := alHead(fns)
		f1 := xaAirOptLSlTailLoopFn(f0, lcands)
		return xaAirOptLSlTlSweep(
			alTail(fns),
			lcands,
			alCons(f1, acc),
			alOr(chg, func() any { return (!(alEq(f1, f0))) }),
		)
	}
}

// Bounded loop splice fixpoint (up to `rem` sweeps so nested pure loops collapse into their entry export).
// local
func xaAirOptLSlTlIter(fns any, rem any) any {
	if (rem <= 0) {
		return fns
	} else {
		cc := xaAirOptLSlCallCounts(fns, map[any]any{})
		lc := xaAirOptLSlLoopCollect(fns, cc, map[any]any{})
		if (alLen(lc) == 0) {
			return fns
		} else {
			r := xaAirOptLSlTlSweep(fns, lc, nil, nil)
			if (alTail(r) == nil) {
				return alHead(r)
			} else {
				return xaAirOptLSlTlIter(alHead(r), alWrap((rem - 1)))
			}
		}
	}
}

// Module pass: inline pure-ALU straight-line helpers (up to 2 sweeps) and pure-scalar loops (up to 4 sweeps).
func xaAirOptLInlineStraightMod(fns any) any {
	cands0 := xaAirOptLSlCollect(fns, map[any]any{})
	fns1 := func() any {
		if (alLen(cands0) == 0) {
			return fns
		} else {
			s1 := xaAirOptLSlModSweep(fns, cands0, nil, nil)
			if (alTail(s1) == nil) {
				return alHead(s1)
			} else {
				cands1 := xaAirOptLSlCollect(alHead(s1), map[any]any{})
				if (alLen(cands1) == 0) {
					return alHead(s1)
				} else {
					return alHead(xaAirOptLSlModSweep(alHead(s1), cands1, nil, nil))
				}
			}
		}
	}()
	return xaAirOptLSlTlIter(fns1, 4)
}

// Whitelist of pure, trap-free, cheap scalar ALU opcodes safe to speculate across a branch into `l.select`.
// local
func xaAirOptLIcOpOkP(op any) any {
	return (alEqual(op, "h.const") ||
		alEqual(op, "l.val.bits") ||
		alEqual(op, "l.fix.word") ||
		alEqual(op, "l.select") ||
		alEqual(op, "l.add") ||
		alEqual(op, "l.sub") ||
		alEqual(op, "l.mul") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.shl") ||
		alEqual(op, "l.shr") ||
		alEqual(op, "l.sar") ||
		alEqual(op, "l.neg") ||
		alEqual(op, "l.not") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.ult") ||
		alEqual(op, "l.ule") ||
		alEqual(op, "l.ugt") ||
		alEqual(op, "l.uge") ||
		alEqual(op, "l.zext") ||
		alEqual(op, "l.sext") ||
		alEqual(op, "l.trunc"))
}

// Scalar value types accepted by `l.select` across x86-64, AArch64, and Wasm32 backends.
// local
func xaAirOptLIcSelTyP(ty any) any {
	ts := func() any { if stringp(ty) { return ty }; return alStr(ty) }()
	return (alEqual(ts, "i64") ||
		alEqual(ts, "i32") ||
		alEqual(ts, "i16") ||
		alEqual(ts, "i8") ||
		alEqual(ts, "b1") ||
		alEqual(ts, "val") ||
		alEqual(ts, "ptr") ||
		alEqual(ts, "f64") ||
		alEqual(ts, "f32"))
}

// True when `op` is an integer comparison whose output fuses with an immediately following `l.select`.
// local
func xaAirOptLIcCmpOpP(op any) any {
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

// Verify all instructions `i..n-1` of a candidate arm are pure, single-dst, trap-free scalar ALU ops.
// local
func xaAirOptLIcArmOkP(insts any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		if (!(pairp(dsts) && (alTail(dsts) == nil))) {
			return nil
		} else if (!alTruthy(xaAirOptLIcOpOkP(op))) {
			return nil
		} else if alEqual(op, "h.const") {
			a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
			if (pairp(a0) &&
				(alEq(alHead(a0), alSym("imm-i")) ||
					alEq(alHead(a0), alSym("imm-nil")) ||
					alEq(alHead(a0), alSym("imm-t")))) {
				return xaAirOptLIcArmOkP(insts, alWrap((i + 1)), n)
			} else {
				return nil
			}
		} else if (alEqual(op, "l.shl") || alEqual(op, "l.shr") || alEqual(op, "l.sar")) {
			a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
			if (pairp(a1) &&
				alEq(alHead(a1), alSym("imm-i")) &&
				alTruthy(xaAirOptLDmFxP(nth(1, a1))) &&
				(nth(1, a1) >= 0) &&
				(nth(1, a1) < 64)) {
				return xaAirOptLIcArmOkP(insts, alWrap((i + 1)), n)
			} else {
				return nil
			}
		} else {
			return xaAirOptLIcArmOkP(insts, alWrap((i + 1)), n)
		}
	}
}

// Strip branch-predicated facts/attrs from hoisted instructions (except unconditional `h.const` facts).
// local
func xaAirOptLIcStripInst(ins any) any {
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	if alEqual(op, "h.const") {
		return ins
	} else {
		return xaAirMkInst(xaAirInstDsts(ins), op0, xaAirInstArgs(ins), nil, xaAirInstSrc(ins), nil)
	}
}

// True when any operand in `ops` is `(var nm)`.
// local
func xaAirOptLIcOpsUseP(ops any, nm any) any {
	if (ops == nil) {
		return nil
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("var")) && alEqual(xaAirVOpArg1(alHead(ops)), nm)) {
		return true
	} else {
		return xaAirOptLIcOpsUseP(alTail(ops), nm)
	}
}

// True when any instruction in `insts[i..n-1]` uses `(var nm)`.
// local
func xaAirOptLIcVecUsesP(insts any, i any, n any, nm any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirOptLIcOpsUseP(xaAirInstArgs(alVecRef(insts, i)), nm)) {
		return true
	} else {
		return xaAirOptLIcVecUsesP(insts, alWrap((i + 1)), n, nm)
	}
}

// Collect single-dst type bindings from an arm instruction vector into `tm`.
// local
func xaAirOptLIcArmTypes(insts any, i any, n any, tm any) any {
	if (i >= n) {
		return tm
	} else {
		d0 := alHead(xaAirInstDsts(alVecRef(insts, i)))
		return xaAirOptLIcArmTypes(
			insts,
			alWrap((i + 1)),
			n,
			alPut(tm, xaAirVDstName(d0), alStr(xaAirVDstType(d0))),
		)
	}
}

// Resolve type string of `'var` operand `opnd` from `valtbl` or hoisted-arm type map `tm`, else nil.
// local
func xaAirOptLIcVarTy(opnd any, valtbl any, tm any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		nm := xaAirVOpArg1(opnd)
		t0 := alGet(tm, nm)
		if stringp(t0) {
			return t0
		} else {
			ty := xaAirVOpType(opnd, valtbl)
			if (ty == nil) {
				return nil
			} else if stringp(ty) {
				return ty
			} else {
				return alStr(ty)
			}
		}
	}
}

// First fresh SSA name `ic_s_<n>` absent from `valtbl`, `blkidx`, and `used`.
// local
func xaAirOptLIcFresh(n any, valtbl any, blkidx any, used any) any {
	nm := alCat("ic_s_", alStr(n))
	if ((!(alGet(valtbl, nm) == nil)) || (!(alGet(blkidx, nm) == nil)) || alHas(used, nm)) {
		return xaAirOptLIcFresh(alWrap((n + 1)), valtbl, blkidx, used)
	} else {
		return alCons(nm, alWrap((n + 1)))
	}
}

// True when `opnd` is proven `fix` in `valtbl` or `fm` (from `l.fix.word` / integer `h.const`).
// local
func xaAirOptLIcFixP(opnd any, valtbl any, fm any) any {
	return alAnd(
		alEq(xaAirVOpTag(opnd), alSym("var")),
		func() any {
			return func() any {
				nm := xaAirVOpArg1(opnd)
				return alOr(alHas(fm, nm), func() any { return xaAirVHasFactP(xaAirVValFacts(nm, valtbl), "fix") })
			}()
		},
	)
}

// Collect proven-`fix` dst names from pure arm instructions `i..n-1` into `fm`.
// local
func xaAirOptLIcArmFix(insts any, i any, n any, valtbl any, fm any) any {
	if (i >= n) {
		return fm
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dnm := xaAirVDstName(alHead(xaAirInstDsts(ins)))
		args := xaAirInstArgs(ins)
		isFx := alOr(
			alEqual(op, "l.fix.word"),
			func() any {
				return alOr(
					alAnd(
						alEqual(op, "h.const"),
						func() any {
							return alAnd(
								pairp(args),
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
					),
					func() any {
						return alAnd(
							alEqual(op, "l.select"),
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
														return alAnd(
															xaAirOptLIcFixP(nth(1, args), valtbl, fm),
															func() any {
																return xaAirOptLIcFixP(nth(2, args), valtbl, fm)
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
		return xaAirOptLIcArmFix(
			insts,
			alWrap((i + 1)),
			n,
			valtbl,
			func() any { if alTruthy(isFx) { return alPut(fm, dnm, true) }; return fm }(),
		)
	}
}

// Build select instructions and final arg list for join parameters `jps`, true-args `tas`, false-args `fas`.
// Returns `(list sel-insts-fwd final-args next-n used1)` or nil if any operand pair is incompatible.
// local
func xaAirOptLIcBuildSels(cOp any, jps any, tas any, fas any, src any, valtbl any, blkidx any, tm any, fm any, n any, used any, sels any, args any) any {
	if (jps == nil) {
		return []any{reverse(sels), reverse(args), n, used}
	} else if ((tas == nil) || (fas == nil)) {
		return nil
	} else {
		ta := alHead(tas)
		fa := alHead(fas)
		pty := func() any { if stringp(alHead(jps)) { return alHead(jps) }; return alStr(xaAirVParamType(alHead(jps))) }()
		if alEqual(ta, fa) {
			return xaAirOptLIcBuildSels(
				cOp,
				alTail(jps),
				alTail(tas),
				alTail(fas),
				src,
				valtbl,
				blkidx,
				tm,
				fm,
				n,
				used,
				sels,
				alCons(ta, args),
			)
		} else {
			tt := xaAirOptLIcVarTy(ta, valtbl, tm)
			ft := xaAirOptLIcVarTy(fa, valtbl, tm)
			if (stringp(tt) &&
				stringp(ft) &&
				alEqual(tt, pty) &&
				alEqual(ft, pty) &&
				alTruthy(xaAirOptLIcSelTyP(pty))) {
				fr := xaAirOptLIcFresh(n, valtbl, blkidx, used)
				snm := alHead(fr)
				fcts := func() any {
					if (alEqual(pty, "val") &&
						alTruthy(xaAirOptLIcFixP(ta, valtbl, fm)) &&
						alTruthy(xaAirOptLIcFixP(fa, valtbl, fm))) {
						return []any{"fix"}
					} else {
						return nil
					}
				}()
				si := xaAirMkInst([]any{[]any{snm, pty}}, "l.select", []any{cOp, ta, fa}, fcts, src, nil)
				return xaAirOptLIcBuildSels(
					cOp,
					alTail(jps),
					alTail(tas),
					alTail(fas),
					src,
					valtbl,
					blkidx,
					tm,
					func() any { if pairp(fcts) { return alPut(fm, snm, true) }; return fm }(),
					alTail(fr),
					alPut(used, snm, true),
					alCons(si, sels),
					alCons([]any{alSym("var"), snm}, args),
				)
			} else {
				return nil
			}
		}
	}
}

// Append stripped instructions from `vec[i..n-1]` onto reversed accumulator `acc`.
// local
func xaAirOptLIcPushArm(v any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirOptLIcPushArm(v, alWrap((i + 1)), n, alCons(xaAirOptLIcStripInst(alVecRef(v, i)), acc))
	}
}

// Push list `xs` in order onto reversed accumulator `acc`.
// local
func xaAirOptLIcPushList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirOptLIcPushList(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Push vector slice `v[i..n-1]` verbatim onto reversed accumulator `acc`.
// local
func xaAirOptLIcPushVec(v any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirOptLIcPushVec(v, alWrap((i + 1)), n, alCons(alVecRef(v, i), acc))
	}
}

// Combine `p-insts` with hoisted `t-insts`/`e-insts` and `sel-insts`, placing arms before a trailing `c = l.<cmp>`
// when neither arm references `c` so backends fuse `cmp` + `cmovcc`/`csel` directly.
// local
func xaAirOptLIcSpliceInsts(pInsts any, cName any, tInsts any, eInsts any, selInsts any) any {
	np := alLen(pInsts)
	nt := func() any { if (tInsts == nil) { return 0 }; return alLen(tInsts) }()
	ne := func() any { if (eInsts == nil) { return 0 }; return alLen(eInsts) }()
	lastI := func() any { if (np > 0) { return alVecRef(pInsts, alWrap((np - 1))) }; return nil }()
	lDsts := func() any { if (lastI == nil) { return nil }; return xaAirInstDsts(lastI) }()
	lOp := func() any {
		if (lastI == nil) {
			return ""
		} else {
			o := xaAirInstOp(lastI)
			if stringp(o) {
				return o
			} else {
				return alStr(o)
			}
		}
	}()
	hoistBeforeCmp := alAnd(
		(np > 0),
		func() any {
			return alAnd(
				pairp(lDsts),
				func() any {
					return alAnd(
						(alTail(lDsts) == nil),
						func() any {
							return alAnd(
								alEqual(xaAirVDstName(alHead(lDsts)), cName),
								func() any {
									return alAnd(
										xaAirOptLIcCmpOpP(lOp),
										func() any {
											return (((nt == 0) || (!(alTruthy(xaAirOptLIcVecUsesP(tInsts, 0, nt, cName))))) &&
												((ne == 0) || (!(alTruthy(xaAirOptLIcVecUsesP(eInsts, 0, ne, cName))))))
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
	if alTruthy(hoistBeforeCmp) {
		a0 := xaAirOptLIcPushVec(pInsts, 0, alWrap((np - 1)), nil)
		a1 := func() any { if (nt == 0) { return a0 }; return xaAirOptLIcPushArm(tInsts, 0, nt, a0) }()
		__th_1 := func() any { if (ne == 0) { return a1 }; return xaAirOptLIcPushArm(eInsts, 0, ne, a1) }()
		__th_2 := alCons(lastI, __th_1)
		__th_3 := xaAirOptLIcPushList(selInsts, __th_2)
		__th_4 := reverse(__th_3)
		return xaAirListToVec(__th_4)
	} else {
		a0 := xaAirOptLIcPushVec(pInsts, 0, np, nil)
		a1 := func() any { if (nt == 0) { return a0 }; return xaAirOptLIcPushArm(tInsts, 0, nt, a0) }()
		__th_1 := func() any { if (ne == 0) { return a1 }; return xaAirOptLIcPushArm(eInsts, 0, ne, a1) }()
		__th_2 := xaAirOptLIcPushList(selInsts, __th_1)
		__th_3 := reverse(__th_2)
		return xaAirListToVec(__th_3)
	}
}

// True when block `blk` (id `bid`) is a valid single-predecessor pure-ALU arm (`<= 5` insts, no params/attrs).
// local
func xaAirOptLIcValidArmP(blk any, bid any, pId any, ic any, dead any, modM any) any {
	return alAnd(
		(!(bid == pId)),
		func() any {
			return alAnd(
				(!(bid == 0)),
				func() any {
					return alAnd(
						(!(alHas(dead, bid))),
						func() any {
							return alAnd(
								(!(alHas(modM, bid))),
								func() any {
									return alAnd(
										alEqual(alGet(ic, bid), 1),
										func() any {
											return alAnd(
												(xaAirBlkParams(blk) == nil),
												func() any {
													return alAnd(
														xaAirOptLFdPlainBlkP(blk),
														func() any {
															return func() any {
																ni := alLen(xaAirBlkInsts(blk))
																return alAnd((ni <= 18), func() any { return xaAirOptLIcArmOkP(xaAirBlkInsts(blk), 0, ni) })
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
}

// If `blk` is a shared (`ic > 1`) plain 0-param block whose sole instruction is `(= (d val) (h.const (i K)))`
// ending in `(ret d)`, clone that single const instruction with a fresh SSA name; returns `(list insts-vec ret-op next-n used1)` or nil.
// local
func xaAirOptLIcSharedCret(blk any, bid any, pId any, dead any, modM any, valtbl any, blkidx any, n any, used any) any {
	if ((bid == pId) ||
		(bid == 0) ||
		alHas(dead, bid) ||
		alHas(modM, bid) ||
		(!(xaAirBlkParams(blk) == nil)) ||
		(!alTruthy(xaAirOptLFdPlainBlkP(blk)))) {
		return nil
	} else {
		rv := xaAirOptLIcRet1(blk)
		insts := xaAirBlkInsts(blk)
		if ((!(rv == nil)) && alEq(xaAirVOpTag(rv), alSym("var")) && (alLen(insts) == 1)) {
			ins := alVecRef(insts, 0)
			dsts := xaAirInstDsts(ins)
			op0 := xaAirInstOp(ins)
			op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
			args := xaAirInstArgs(ins)
			if (alEqual(op, "h.const") &&
				pairp(dsts) &&
				(alTail(dsts) == nil) &&
				alEqual(xaAirVDstName(alHead(dsts)), xaAirVOpArg1(rv)) &&
				pairp(args) &&
				alEq(alHead(alHead(args)), alSym("imm-i"))) {
				fr := xaAirOptLIcFresh(n, valtbl, blkidx, used)
				fnm := alHead(fr)
				nins := xaAirMkInst(
					[]any{[]any{fnm, xaAirVDstType(alHead(dsts))}},
					xaAirInstOp(ins),
					args,
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				)
				return []any{xaAirListToVec([]any{nins}), []any{alSym("var"), fnm}, alTail(fr), alPut(used, fnm, true)}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Handle 2-ret if-conversion where at least one arm is a shared 1-inst `h.const` ret block (cloned with a fresh SSA name).
// local
func xaAirOptLIcTryRet2Shared(blk any, b any, bt any, be any, tId any, eId any, tOk any, eOk any, cOp any, cName any, src any, valtbl any, blkidx any, dead any, modM any, n any, used any) any {
	vt0 := func() any { if alTruthy(tOk) { return xaAirOptLIcRet1(bt) }; return nil }()
	ve0 := func() any { if alTruthy(eOk) { return xaAirOptLIcRet1(be) }; return nil }()
	ct := func() any { if (!(vt0 == nil)) { return nil }; return xaAirOptLIcSharedCret(bt, tId, b, dead, modM, valtbl, blkidx, n, used) }()
	n1 := func() any { if (ct == nil) { return n }; return nth(2, ct) }()
	u1 := func() any { if (ct == nil) { return used }; return nth(3, ct) }()
	ce := func() any { if (!(ve0 == nil)) { return nil }; return xaAirOptLIcSharedCret(be, eId, b, dead, modM, valtbl, blkidx, n1, u1) }()
	if ((tId == eId) || ((vt0 == nil) && (ct == nil)) || ((ve0 == nil) && (ce == nil))) {
		return nil
	} else {
		ti := func() any { if (ct == nil) { return xaAirBlkInsts(bt) }; return nth(0, ct) }()
		ei := func() any { if (ce == nil) { return xaAirBlkInsts(be) }; return nth(0, ce) }()
		vt := func() any { if (ct == nil) { return vt0 }; return nth(1, ct) }()
		ve := func() any { if (ce == nil) { return ve0 }; return nth(1, ce) }()
		n2 := func() any { if (ce == nil) { return n1 }; return nth(2, ce) }()
		u2 := func() any { if (ce == nil) { return u1 }; return nth(3, ce) }()
		dids := xaAppendFast(
			func() any { if (ct == nil) { return []any{tId} }; return nil }(),
			func() any { if (ce == nil) { return []any{eId} }; return nil }(),
		)
		if (alWrap((alLen(ti) + alLen(ei))) > 28) {
			return nil
		} else {
			tm1 := xaAirOptLIcArmTypes(ei, 0, alLen(ei), xaAirOptLIcArmTypes(ti, 0, alLen(ti), map[any]any{}))
			fm1 := xaAirOptLIcArmFix(
				ei,
				0,
				alLen(ei),
				valtbl,
				xaAirOptLIcArmFix(ti, 0, alLen(ti), valtbl, map[any]any{}),
			)
			rty := xaAirOptLIcVarTy(vt, valtbl, tm1)
			sr := func() any {
				if stringp(rty) {
					return xaAirOptLIcBuildSels(
						cOp,
						[]any{rty},
						[]any{vt},
						[]any{ve},
						src,
						valtbl,
						blkidx,
						tm1,
						fm1,
						n2,
						u2,
						nil,
						nil,
					)
				} else {
					return nil
				}
			}()
			if (sr == nil) {
				return nil
			} else {
				ninsts := xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, ti, ei, nth(0, sr))
				nterm := xaAirMkTerm("ret", nth(1, sr), src, nil)
				return []any{
					xaAirMkBlk(
						xaAirBlkId(blk),
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						ninsts,
						nterm,
						xaAirBlkAttrs(blk),
					),
					dids,
					nth(2, sr),
					nth(3, sr),
				}
			}
		}
	}
}

// Single-value `ret` operand of `blk`, or nil.
// local
func xaAirOptLIcRet1(blk any) any {
	tm := xaAirBlkTerm(blk)
	op := func() any {
		if (tm == nil) {
			return ""
		} else {
			o := xaAirTermOp(tm)
			if stringp(o) {
				return o
			} else {
				return alStr(o)
			}
		}
	}()
	args := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
	if (alEqual(op, "ret") && pairp(args) && (alTail(args) == nil)) {
		return alHead(args)
	} else {
		return nil
	}
}

// Attempt to if-convert block `b` into straight-line `l.select` (diamond to J, triangle to J, or 2-ret diamond).
// Returns `(list new-blk dead-ids next-n used1)` or nil.
// local
func xaAirOptLIcTryBlk(blk any, b any, blocks any, blkidx any, valtbl any, ic any, dead any, modM any, n any, used any) any {
	tm := xaAirBlkTerm(blk)
	op := func() any {
		if (tm == nil) {
			return ""
		} else {
			o := xaAirTermOp(tm)
			if stringp(o) {
				return o
			} else {
				return alStr(o)
			}
		}
	}()
	targs := func() any { if alEqual(op, "br") { return xaAirTermArgs(tm) }; return nil }()
	if (!(pairp(targs) &&
		(xaListLen(targs) == 3) &&
		alEq(xaAirVOpTag(nth(0, targs)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) &&
		alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref")))) {
		return nil
	} else {
		cOp := nth(0, targs)
		cName := xaAirVOpArg1(cOp)
		tRef := nth(1, targs)
		eRef := nth(2, targs)
		tId := alGet(blkidx, nth(1, tRef))
		eId := alGet(blkidx, nth(1, eRef))
		tEa := nth(2, tRef)
		eEa := nth(2, eRef)
		src := xaAirTermSrc(tm)
		if ((tId == nil) || (eId == nil) || (tId == b) || (eId == b)) {
			return nil
		} else {
			bt := alVecRef(blocks, tId)
			be := alVecRef(blocks, eId)
			tOk := alAnd((tEa == nil), func() any { return xaAirOptLIcValidArmP(bt, tId, b, ic, dead, modM) })
			eOk := alAnd((eEa == nil), func() any { return xaAirOptLIcValidArmP(be, eId, b, ic, dead, modM) })
			tj := func() any { if alTruthy(tOk) { return xaAirOptLFdJump(bt, blkidx) }; return nil }()
			ej := func() any { if alTruthy(eOk) { return xaAirOptLFdJump(be, blkidx) }; return nil }()
			if (alTruthy(tOk) &&
				alTruthy(eOk) &&
				(!(tId == eId)) &&
				(!(tj == nil)) &&
				(!(ej == nil)) &&
				(alHead(tj) == alHead(ej))) {
				jId := alHead(tj)
				bj := alVecRef(blocks, jId)
				jps := xaAirBlkParams(bj)
				ti := xaAirBlkInsts(bt)
				ei := xaAirBlkInsts(be)
				if ((!(jId == b)) &&
					(!(jId == 0)) &&
					(!(jId == tId)) &&
					(!(jId == eId)) &&
					pairp(jps) &&
					(xaListLen(jps) <= 2) &&
					(alWrap((alLen(ti) + alLen(ei))) <= 14)) {
					tm1 := xaAirOptLIcArmTypes(ei, 0, alLen(ei), xaAirOptLIcArmTypes(ti, 0, alLen(ti), map[any]any{}))
					fm1 := xaAirOptLIcArmFix(
						ei,
						0,
						alLen(ei),
						valtbl,
						xaAirOptLIcArmFix(ti, 0, alLen(ti), valtbl, map[any]any{}),
					)
					sr := xaAirOptLIcBuildSels(
						cOp,
						jps,
						alTail(tj),
						alTail(ej),
						src,
						valtbl,
						blkidx,
						tm1,
						fm1,
						n,
						used,
						nil,
						nil,
					)
					if (sr == nil) {
						return nil
					} else {
						ninsts := xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, ti, ei, nth(0, sr))
						nterm := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), xaAirBlkName(bj), nth(1, sr)}}, src, nil)
						return []any{
							xaAirMkBlk(
								xaAirBlkId(blk),
								xaAirBlkName(blk),
								xaAirBlkParams(blk),
								ninsts,
								nterm,
								xaAirBlkAttrs(blk),
							),
							[]any{tId, eId},
							nth(2, sr),
							nth(3, sr),
						}
					}
				} else {
					return nil
				}
			} else if ((tEa == nil) &&
				(eEa == nil) &&
				(!(tId == eId)) &&
				(!(xaAirOptLIcRet1(bt) == nil)) &&
				(!(xaAirOptLIcRet1(be) == nil))) {
				return xaAirOptLIcTryRet2Shared(
					blk,
					b,
					bt,
					be,
					tId,
					eId,
					tOk,
					eOk,
					cOp,
					cName,
					src,
					valtbl,
					blkidx,
					dead,
					modM,
					n,
					used,
				)
			} else if (alTruthy(tOk) && (!(tj == nil)) && (alHead(tj) == eId) && (!(eId == 0))) {
				bj := be
				jps := xaAirBlkParams(bj)
				ti := xaAirBlkInsts(bt)
				if (pairp(jps) && (xaListLen(jps) <= 2)) {
					tm1 := xaAirOptLIcArmTypes(ti, 0, alLen(ti), map[any]any{})
					fm1 := xaAirOptLIcArmFix(ti, 0, alLen(ti), valtbl, map[any]any{})
					sr := xaAirOptLIcBuildSels(
						cOp,
						jps,
						alTail(tj),
						eEa,
						src,
						valtbl,
						blkidx,
						tm1,
						fm1,
						n,
						used,
						nil,
						nil,
					)
					if (sr == nil) {
						return nil
					} else {
						ninsts := xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, ti, nil, nth(0, sr))
						nterm := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), xaAirBlkName(bj), nth(1, sr)}}, src, nil)
						return []any{
							xaAirMkBlk(
								xaAirBlkId(blk),
								xaAirBlkName(blk),
								xaAirBlkParams(blk),
								ninsts,
								nterm,
								xaAirBlkAttrs(blk),
							),
							[]any{tId},
							nth(2, sr),
							nth(3, sr),
						}
					}
				} else {
					return nil
				}
			} else if (alTruthy(eOk) && (!(ej == nil)) && (alHead(ej) == tId) && (!(tId == 0))) {
				bj := bt
				jps := xaAirBlkParams(bj)
				ei := xaAirBlkInsts(be)
				if (pairp(jps) && (xaListLen(jps) <= 2)) {
					tm1 := xaAirOptLIcArmTypes(ei, 0, alLen(ei), map[any]any{})
					fm1 := xaAirOptLIcArmFix(ei, 0, alLen(ei), valtbl, map[any]any{})
					sr := xaAirOptLIcBuildSels(
						cOp,
						jps,
						tEa,
						alTail(ej),
						src,
						valtbl,
						blkidx,
						tm1,
						fm1,
						n,
						used,
						nil,
						nil,
					)
					if (sr == nil) {
						return nil
					} else {
						ninsts := xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, nil, ei, nth(0, sr))
						nterm := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), xaAirBlkName(bj), nth(1, sr)}}, src, nil)
						return []any{
							xaAirMkBlk(
								xaAirBlkId(blk),
								xaAirBlkName(blk),
								xaAirBlkParams(blk),
								ninsts,
								nterm,
								xaAirBlkAttrs(blk),
							),
							[]any{eId},
							nth(2, sr),
							nth(3, sr),
						}
					}
				} else {
					return nil
				}
			} else if ((tId == eId) && (!(tId == 0))) {
				bj := bt
				jps := xaAirBlkParams(bj)
				if (pairp(jps) && (xaListLen(jps) <= 2)) {
					sr := xaAirOptLIcBuildSels(
						cOp,
						jps,
						tEa,
						eEa,
						src,
						valtbl,
						blkidx,
						map[any]any{},
						map[any]any{},
						n,
						used,
						nil,
						nil,
					)
					if (sr == nil) {
						return nil
					} else {
						ninsts := xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, nil, nil, nth(0, sr))
						nterm := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), xaAirBlkName(bj), nth(1, sr)}}, src, nil)
						return []any{
							xaAirMkBlk(
								xaAirBlkId(blk),
								xaAirBlkName(blk),
								xaAirBlkParams(blk),
								ninsts,
								nterm,
								xaAirBlkAttrs(blk),
							),
							nil,
							nth(2, sr),
							nth(3, sr),
						}
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Add block IDs in `ids` to map `m`.
// local
func xaAirOptLIcMarkDead(ids any, m any) any {
	if (ids == nil) {
		return m
	} else {
		return xaAirOptLIcMarkDead(alTail(ids), alPut(m, alHead(ids), true))
	}
}

// Compute incoming edge count map across all blocks `b..nb-1`.
// local
func xaAirOptLIcIncnts(blocks any, b any, nb any, blkidx any, ic any) any {
	if (b >= nb) {
		return ic
	} else {
		tm := xaAirBlkTerm(alVecRef(blocks, b))
		return xaAirOptLIcIncnts(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			func() any { if (tm == nil) { return ic }; return xaAirOptLFdIncntOps(xaAirTermArgs(tm), blkidx, ic) }(),
		)
	}
}

// Scan all blocks for one if-conversion pass: `(list blks-m changed)`.
// local
func xaAirOptLIcScan(blocks any, b any, nb any, blkidx any, valtbl any, ic any, dead any, modM any, n any, used any, chg any) any {
	if (b >= nb) {
		return alCons(modM, chg)
	} else if alHas(dead, b) {
		return xaAirOptLIcScan(blocks, alWrap((b + 1)), nb, blkidx, valtbl, ic, dead, modM, n, used, chg)
	} else {
		r := xaAirOptLIcTryBlk(alVecRef(blocks, b), b, blocks, blkidx, valtbl, ic, dead, modM, n, used)
		if (r == nil) {
			return xaAirOptLIcScan(blocks, alWrap((b + 1)), nb, blkidx, valtbl, ic, dead, modM, n, used, chg)
		} else {
			return xaAirOptLIcScan(
				blocks,
				alWrap((b + 1)),
				nb,
				blkidx,
				valtbl,
				ic,
				xaAirOptLIcMarkDead(nth(1, r), dead),
				alPut(modM, b, nth(0, r)),
				nth(2, r),
				nth(3, r),
				true,
			)
		}
	}
}

// One bounded fixpoint iteration of pure-ALU diamond/triangle/2-ret if-conversion on `fn`.
// True when any block in `blocks[b..nb-1]` contains an `h.case` body-edge instruction.
// local
func xaAirOptLIcInstsHcaseP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		o := xaAirInstOp(alVecRef(insts, i))
		return alEqual(func() any { if stringp(o) { return o }; return alStr(o) }(), "h.case")
	}()) {
		return true
	} else {
		return xaAirOptLIcInstsHcaseP(insts, alWrap((i + 1)), n)
	}
}

// local
func xaAirOptLIcHasHcaseP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		if alTruthy(xaAirOptLIcInstsHcaseP(insts, 0, alLen(insts))) {
			return true
		} else {
			return xaAirOptLIcHasHcaseP(blocks, alWrap((b + 1)), nb)
		}
	}
}

// local
func xaAirOptLIfconvIter(fn any, left any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((left <= 0) ||
		(nb < 3) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb)) ||
		alTruthy(xaAirOptLIcHasHcaseP(blocks, 0, nb))) {
		return fn
	} else {
		blkidx := xaAirFnBlkidx(fn)
		valtbl := xaAirFnValtbl(fn)
		ic := xaAirOptLIcIncnts(blocks, 0, nb, blkidx, map[any]any{})
		r := xaAirOptLIcScan(
			blocks,
			0,
			nb,
			blkidx,
			valtbl,
			ic,
			map[any]any{},
			map[any]any{},
			0,
			map[any]any{},
			nil,
		)
		if (alTail(r) == nil) {
			return fn
		} else {
			nblks := xaAirOptLFdRebuild(blocks, 0, nb, alHead(r), nil)
			fn1 := xaAirOptLFnCore(xaAirOptPruneUnreachable(xaAirOptRebuildFnBi(fn, nblks, blkidx)))
			return xaAirOptLIfconvIter(fn1, alWrap((left - 1)))
		}
	}
}

// Public AIR-L pass: convert small pure-ALU diamonds, triangles, and 2-ret diamonds into branchless `l.select`.
func xaAirOptLIfconvFn(fn any) any {
	if (!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt")))) {
		return fn
	} else {
		return xaAirOptLIfconvIter(fn, 6)
	}
}

// Self-test Cycle 3 AIR-L straight-line/loop-splice guards: forged `(fix)` param facts and immediate-return identity calls stay sound.
func xaAirOptLC3Selftest() any {
	s1 := alCat("(air-module c3_sl_fix\n", "  (func h_fix ((x val (fix))) -> (val) (attrs loop-opt)\n", "    (block e ((x val (fix))) (= (b i64) (l.val.bits x)) (= (r val) (l.fix.word b) (attr tag0 t)) (ret r)))\n", "  (func id_i ((x i64)) -> (i64) (attrs loop-opt)\n", "    (block e ((x i64)) (ret x)))\n", "  (func lp_fix ((x val (fix)) (n i64)) -> (val) (attrs (effects div) loop-opt)\n", "    (block e ((x val (fix)) (n i64)) (jump (h x n)))\n", "    (block h ((px val (fix)) (pn i64)) (attrs loop-header) (= (c b1) (l.le pn (i 0))) (br c d s))\n", "    (block s () (= (nn i64) (l.sub pn (i 1))) (jump (h px nn)))\n", "    (block d () (ret px)))\n", "  (func caller ((v val) (c b1) (y i64) (n i64)) -> (val) (attrs (effects trap div) loop-opt)\n", "    (block e ((v val) (c b1) (y i64) (n i64))\n", "      (= (a val) (call (sym h_fix) v))\n", "      (= (k i64) (call (sym id_i) (i 42)))\n", "      (= (z i64) (l.select c k y))\n", "      (= (b val) (call (sym lp_fix) a z))\n", "      (ret b))))\n")
	p1 := xaAirParseStr(s1)
	fns1 := func() any { if alTruthy(xaAirErrP(p1)) { return nil }; return xaAirOptLInlineStraightMod(xaAirModFuncs(alTail(p1))) }()
	fc := func() any { if (fns1 == nil) { return nil }; return xaAirOptStFindFnLoop(fns1, "caller") }()
	vr := func() any { if (fns1 == nil) { return nil }; return xaAirVerifyMod(xaAirMkMod("c3_sl_fix", nil, fns1, nil)) }()
	ok := ((!(fc == nil)) &&
		(!(vr == nil)) &&
		(!(alHead(vr) == nil)) &&
		(xaAirOptStCountCallee(fc, "h_fix") == 1) &&
		(xaAirOptStCountCallee(fc, "id_i") == 1) &&
		(xaAirOptStCountCallee(fc, "lp_fix") == 1))
	return xaAirOptLicmStFails([]any{xaAirOptLicmStCheck(ok, "c3-sl-fix-imm-loop-guards")}, nil)
}

