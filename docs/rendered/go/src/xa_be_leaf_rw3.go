// [Alien pure view (go) | 234 fns, 0 structs | 0 effectful]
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

// Analysis AV of operand o at the block defining-or-using name bn (via the current ref analysis an).
func xaBeLeafRwAv(an any, bn any, o any) any {
	bi := xaBeLeafIvBidx(an, bn)
	if (bi == nil) {
		return xaBeLeafIvTop()
	} else {
		return xaBeLeafIvAt(an, bi, o)
	}
}

// Cold-call instruction of an R3 diamond: `(call.rt ...)` alone, or 1 cold-sunk pure fixnum offset (`h.const (i k)`
// or `l.fix.word w`), or 2 cold-sunk ops (`l.add/l.sub w (i 8*d)` + `l.fix.word`) used solely as the call's arg 2.
func xaBeLeafRwR3ColdCall(ref any, cb any) any {
	ci := func() any { if (alTruthy(cb) && alTruthy(xaBeLeafRwColdP(cb))) { return xaBeLeafRbInsts(cb) }; return nil }()
	if (pairp(ci) &&
		(alTail(ci) == nil) &&
		((xaListLen(xaAirInstArgs(alHead(ci))) == 3) ||
			((xaListLen(xaAirInstArgs(alHead(ci))) == 2) &&
				alEqual(xaBeLeafRwRtSym(alHead(ci)), "rt_i64_to_val")))) {
		return alHead(ci)
	} else if (pairp(ci) && pairp(alTail(ci)) && (alTail(alTail(ci)) == nil)) {
		c0 := alHead(ci)
		call := nth(1, ci)
		ds := xaAirInstDsts(c0)
		cn := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		op0 := xaBeLeafRwOp(c0)
		a0 := func() any { if (xaListLen(xaAirInstArgs(c0)) == 1) { return xaBeLeafRwArg(c0, 0) }; return nil }()
		c0Ok := alOr(
			alAnd(
				alEqual(op0, "h.const"),
				func() any {
					return alAnd(
						pairp(a0),
						func() any {
							return alAnd(
								alEq(alHead(a0), alSym("imm-i")),
								func() any {
									return alAnd(numberp(nth(1, a0)), func() any { return xaBeLeafIvFixP(nth(1, a0)) })
								},
							)
						},
					)
				},
			),
			func() any {
				return (alEqual(op0, "l.fix.word") && pairp(a0) && alEq(alHead(a0), alSym("var")))
			},
		)
		if (alTruthy(cn) &&
			alTruthy(c0Ok) &&
			(xaListLen(xaAirInstArgs(call)) == 3) &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(call, 2), cn)) &&
			(xaBeLeafRwNuses(ref, cn) == 1)) {
			return call
		} else {
			return nil
		}
	} else if (pairp(ci) &&
		pairp(alTail(ci)) &&
		pairp(alTail(alTail(ci))) &&
		(alTail(alTail(alTail(ci))) == nil)) {
		c0 := alHead(ci)
		c1 := nth(1, ci)
		call := nth(2, ci)
		op0 := xaBeLeafRwOp(c0)
		n0 := xaBeLeafRwD0(c0)
		n1 := xaBeLeafRwD0(c1)
		a00 := xaBeLeafRwArg(c0, 0)
		a01 := xaBeLeafRwArg(c0, 1)
		if (alTruthy(n0) &&
			alTruthy(n1) &&
			(alEqual(op0, "l.add") || alEqual(op0, "l.sub")) &&
			(xaListLen(xaAirInstArgs(c0)) == 2) &&
			pairp(a00) &&
			alEq(alHead(a00), alSym("var")) &&
			pairp(a01) &&
			alEq(alHead(a01), alSym("imm-i")) &&
			numberp(nth(1, a01)) &&
			(!(f64p(nth(1, a01)))) &&
			(xaBeLeafRwNuses(ref, n0) == 1) &&
			alEqual(xaBeLeafRwOp(c1), "l.fix.word") &&
			(xaListLen(xaAirInstArgs(c1)) == 1) &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(c1, 0), n0)) &&
			(xaBeLeafRwNuses(ref, n1) == 1) &&
			(xaListLen(xaAirInstArgs(call)) == 3) &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(call, 2), n1))) {
			return call
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Match the R3 transaction at join block jn: `(L O C sym w ld lb fits-names pv offv)` or nil.
func xaBeLeafRwR3Match(ref any, jn any) any {
	jb := xaBeLeafRwBlk(ref, jn)
	rs := func() any { if alTruthy(jb) { return xaBeLeafRwRefsTo(ref, jn) }; return nil }()
	two := alAnd(
		jb,
		func() any {
			return ((xaListLen(xaBeLeafRbParams(jb)) == 1) && (xaListLen(rs) == 2))
		},
	)
	c1 := func() any { if alTruthy(two) { return xaBeLeafRwBlk(ref, nth(0, alHead(rs))) }; return nil }()
	coldFirst := alAnd(c1, func() any { return xaBeLeafRwColdP(c1) })
	cn := func() any { if alTruthy(two) { return nth(0, func() any { if alTruthy(coldFirst) { return alHead(rs) }; return nth(1, rs) }()) }; return nil }()
	on := func() any { if alTruthy(two) { return nth(0, func() any { if alTruthy(coldFirst) { return nth(1, rs) }; return alHead(rs) }()) }; return nil }()
	cb := func() any { if alTruthy(cn) { return xaBeLeafRwBlk(ref, cn) }; return nil }()
	call := xaBeLeafRwR3ColdCall(ref, cb)
	sym := func() any { if alTruthy(call) { return xaBeLeafRwRtSym(call) }; return "" }()
	crs := func() any { if alTruthy(cn) { return xaBeLeafRwRefsTo(ref, cn) }; return nil }()
	ln := func() any { if (pairp(crs) && (alTail(crs) == nil) && (nth(1, alHead(crs)) == 2)) { return nth(0, alHead(crs)) }; return nil }()
	if (alTruthy(ln) &&
		alTruthy(call) &&
		(alEqual(sym, "rt_ffi_read_i64") ||
			alEqual(sym, "rt_ffi_read_u64_be") ||
			alEqual(sym, "rt_i64_to_val")) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, on, ln, 1)) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, cn, ln, 2)) &&
		alEqual(xaBeLeafRwJumpTgt(xaBeLeafRbTerm(cb), xaBeLeafRwD0(call)), jn)) {
		return xaBeLeafRwR3MatchLoad(ref, jn, ln, on, cn, sym, call)
	} else {
		return nil
	}
}

// Match the load block ln, the exact pure `ffok_` arm on, the fits test and the load/address/endian flow.
func xaBeLeafRwR3MatchLoad(ref any, jn any, ln any, on any, cn any, sym any, call any) any {
	boxP := alEqual(sym, "rt_i64_to_val")
	signedP := alOr(boxP, func() any { return alEqual(sym, "rt_ffi_read_i64") })
	lb := xaBeLeafRwBlk(ref, ln)
	lta := xaAirTermArgs(xaBeLeafRbTerm(lb))
	fits := func() any { if alEqual(xaBeLeafRwTop(lb), "br") { return xaBeLeafRwVname(alHead(lta)) }; return nil }()
	fi := func() any { if alTruthy(fits) { return xaBeLeafRwDinst(ref, fits) }; return nil }()
	ob := xaBeLeafRwBlk(ref, on)
	oi := xaBeLeafRbInsts(ob)
	x := xaBeLeafRwFfokX(ref, oi, signedP)
	w := func() any {
		if (fi == nil) {
			return nil
		} else if alTruthy(signedP) {
			return xaBeLeafRwFitsI64W(ref, fi, alHead(oi))
		} else if (alEqual(xaBeLeafRwOp(fi), "l.ult") &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(fi, 1), 1152921504606846976))) {
			return xaBeLeafRwVname(xaBeLeafRwArg(fi, 0))
		} else {
			return nil
		}
	}()
	ld := func() any {
		if (w == nil) {
			return nil
		} else if alTruthy(signedP) {
			return w
		} else {
			bs := xaBeLeafRwDop(ref, w, "l.bswap")
			if alTruthy(bs) {
				return xaBeLeafRwVname(xaBeLeafRwArg(bs, 0))
			} else {
				return nil
			}
		}
	}()
	boxOk := alOr(
		(!alTruthy(boxP)),
		func() any {
			return alAnd(w, func() any { return xaBeLeafRwVarP(xaBeLeafRwArg(call, 1), w) })
		},
	)
	u64ArmOk := alOr(
		signedP,
		func() any {
			return alAnd(x, func() any { return xaBeLeafRwVarP(xaBeLeafRwArg(alHead(oi), 0), w) })
		},
	)
	if (alTruthy(x) &&
		alTruthy(w) &&
		alTruthy(ld) &&
		alTruthy(boxOk) &&
		alTruthy(u64ArmOk) &&
		alTruthy(xaBeLeafRwJumpTgt(xaBeLeafRbTerm(ob), x)) &&
		alEqual(xaBeLeafRwJumpTgt(xaBeLeafRbTerm(ob), x), jn) &&
		(nth(2, nth(1, lta)) == nil) &&
		(nth(2, nth(2, lta)) == nil)) {
		return []any{
			ln,
			on,
			cn,
			func() any { if alTruthy(boxP) { return "rt_ffi_read_i64" }; return sym }(),
			w,
			ld,
			fits,
			func() any { if alTruthy(boxP) { return alSym("raw-box") }; return xaBeLeafRwArg(call, 1) }(),
			func() any { if alTruthy(boxP) { return nil }; return xaBeLeafRwArg(call, 2) }(),
		}
	} else {
		return nil
	}
}

// The `ffok_` arm body is EXACTLY `(= x (l.fix.word h))` (i64) or `(= h' (l.shl w 3)) (= x (l.fix.word h'))` (u64-be);
// returns x or nil (the `tag0` attribute is never trusted).
func xaBeLeafRwFfokX(ref any, oi any, signedP any) any {
	if (alTruthy(signedP) &&
		pairp(oi) &&
		(alTail(oi) == nil) &&
		alEqual(xaBeLeafRwOp(alHead(oi)), "l.fix.word")) {
		return xaBeLeafRwD0(alHead(oi))
	} else if ((!alTruthy(signedP)) &&
		pairp(oi) &&
		pairp(alTail(oi)) &&
		(alTail(alTail(oi)) == nil) &&
		alEqual(xaBeLeafRwOp(alHead(oi)), "l.shl") &&
		alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(alHead(oi), 1), 3)) &&
		alEqual(xaBeLeafRwOp(nth(1, oi)), "l.fix.word") &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(nth(1, oi), 0), xaBeLeafRwD0(alHead(oi))))) {
		return xaBeLeafRwD0(nth(1, oi))
	} else {
		return nil
	}
}

// `rt_ffi_read_i64` fits test `(l.eq (l.sar h 3) w)` with `h = (l.shl w 3)` that the `ffok_` fix.word boxes; returns w.
func xaBeLeafRwFitsI64W(ref any, fi any, fx any) any {
	s := func() any { if alEqual(xaBeLeafRwOp(fi), "l.eq") { return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(fi, 0)), "l.sar") }; return nil }()
	h := func() any { if (alTruthy(s) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(s, 1), 3))) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(s, 0)), "l.shl") }; return nil }()
	w := func() any { if (alTruthy(h) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(h, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(h, 0)) }; return nil }()
	if (alTruthy(w) &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(fi, 1), w)) &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(fx, 0), xaBeLeafRwVname(xaBeLeafRwArg(s, 0))))) {
		return w
	} else {
		return nil
	}
}

// Address flow of load ld: `(base-word offset-word-or-nil disp-n)` for `(l.load i64 ptr d)` / `(l.loadx i64 ptr off 1 d)`
// with `ptr = (l.i64.to.ptr (l.shr wp 3))` carrying `("cap" "ffi")`, or nil.
func xaBeLeafRwLoadAddr(ref any, ld any) any {
	li := xaBeLeafRwDinst(ref, ld)
	op := func() any { if alTruthy(li) { return xaBeLeafRwOp(li) }; return "" }()
	pi := func() any {
		if (alTruthy(li) &&
			alTruthy(xaBeLeafOpTyP(xaBeLeafRwArg(li, 0), "i64")) &&
			alEqual(xaBeLeafRwDty(li), "i64")) {
			return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(li, 1)), "l.i64.to.ptr")
		} else {
			return nil
		}
	}()
	cap_2 := func() any { if alTruthy(pi) { return xaAirVGetAttr(xaAirInstAttrs(pi), "cap") }; return nil }()
	bi := func() any { if (alTruthy(pi) && alTruthy(cap_2) && alEqual(alStr(alTail(cap_2)), "ffi")) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(pi, 0)), "l.shr") }; return nil }()
	wp := func() any { if (alTruthy(bi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(bi, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(bi, 0)) }; return nil }()
	if (wp == nil) {
		return nil
	} else if (alEqual(op, "l.load") &&
		(xaListLen(xaAirInstArgs(li)) == 3) &&
		pairp(xaBeLeafRwArg(li, 2)) &&
		alEq(alHead(xaBeLeafRwArg(li, 2)), alSym("imm-i"))) {
		return []any{wp, nil, nth(1, xaBeLeafRwArg(li, 2))}
	} else if (alEqual(op, "l.loadx") &&
		(xaListLen(xaAirInstArgs(li)) == 5) &&
		alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(li, 3), 1)) &&
		pairp(xaBeLeafRwArg(li, 4)) &&
		alEq(alHead(xaBeLeafRwArg(li, 4)), alSym("imm-i")) &&
		numberp(nth(1, xaBeLeafRwArg(li, 4))) &&
		(!(f64p(nth(1, xaBeLeafRwArg(li, 4)))))) {
		oi := xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(li, 2)), "l.sar")
		ow := func() any { if (alTruthy(oi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(oi, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(oi, 0)) }; return nil }()
		if alTruthy(ow) {
			return []any{wp, ow, nth(1, xaBeLeafRwArg(li, 4))}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Proven-Z congruence key for R3/R3w address matching: unwraps `(l.fix.word w)` strictly when `Z(w)` holds at `lbn`.
func xaBeLeafRwZkey(cfg any, an any, lbn any, nm any) any {
	return xaBeLeafRwZkeyF(cfg, an, lbn, nm, 16)
}

func xaBeLeafRwZkeyF(cfg any, an any, lbn any, nm any, fuel any) any {
	k := xaBeLeafIvCkey(cfg, nm)
	ins := func() any { if (fuel > 0) { return xaBeLeafIvDef(cfg, k) }; return nil }()
	w := func() any { if (alTruthy(ins) && alEqual(alStr(xaAirInstOp(ins)), "l.fix.word")) { return xaBeLeafIvA0var(ins) }; return nil }()
	if (alTruthy(w) && alTruthy(xaBeLeafIvZ(xaBeLeafRwAv(an, lbn, []any{alSym("var"), w})))) {
		return xaBeLeafRwZkeyF(cfg, an, lbn, w, alWrap((fuel - 1)))
	} else {
		return k
	}
}

// Match `ovn` (after unwrapping `l.fix.word` / congruence) against `(wo + 8*disp)` when `l.loadx` carries non-zero `disp`.
// `l.fix.word` may live in the cold block (`cb`, not dominating `lbn`), so unwrap it directly on `ovn`; `Z(wo)` is
// then verified at `lbn` by `xa-be-leaf-rw-addr-safe-p` (implying `Z(wo + 8*disp)` since `8*disp` has low 3 bits zero).
func xaBeLeafRwR3OffDispOkP(ref any, cfg any, an any, lbn any, wo any, disp any, ovn any) any {
	fi := xaBeLeafRwDop(ref, ovn, "l.fix.word")
	ok := func() any { if alTruthy(fi) { return xaBeLeafRwVname(xaBeLeafRwArg(fi, 0)) }; return xaBeLeafRwZkey(cfg, an, lbn, ovn) }()
	ai := func() any { if alTruthy(ok) { return xaBeLeafRwDinst(ref, ok) }; return nil }()
	aop := func() any { if alTruthy(ai) { return xaBeLeafRwOp(ai) }; return "" }()
	a0 := func() any { if (alTruthy(ai) && (alEqual(aop, "l.add") || alEqual(aop, "l.sub"))) { return xaBeLeafRwArg(ai, 0) }; return nil }()
	a1 := func() any { if alTruthy(a0) { return xaBeLeafRwArg(ai, 1) }; return nil }()
	delta := func() any { if (pairp(a1) && alEq(alHead(a1), alSym("imm-i")) && numberp(nth(1, a1)) && (!(f64p(nth(1, a1))))) { return func() any { if alEqual(aop, "l.add") { return nth(1, a1) }; return (0 - nth(1, a1)) }() }; return nil }()
	return alAnd(
		delta,
		func() any {
			return (pairp(a0) &&
				alEq(alHead(a0), alSym("var")) &&
				(delta == (8 * disp)) &&
				alEqual(xaBeLeafRwZkey(cfg, an, lbn, nth(1, a0)), xaBeLeafRwZkey(cfg, an, lbn, wo)))
		},
	)
}

// Nontrapping address proof (N1)-(N3) at block lbn for address tuple `(wp wo disp)` against cold call `(pv ov)`:
// tag-0 base and offset words, base `lo >= 8`, and exact sum in `[8, 2^63 - 8]` or a dominating positive `l.add`.
func xaBeLeafRwAddrSafeP(ref any, an any, lbn any, ad any, pv any, ov any) any {
	cfg := alGet(an, "cfg")
	pvn := xaBeLeafRwVname(pv)
	ovn := xaBeLeafRwVname(ov)
	oc := func() any { if alTruthy(ovn) { return xaBeLeafRwDop(ref, ovn, "h.const") }; return nil }()
	cn := func() any {
		if (alTruthy(oc) &&
			pairp(xaBeLeafRwArg(oc, 0)) &&
			alEq(alHead(xaBeLeafRwArg(oc, 0)), alSym("imm-i"))) {
			return nth(1, xaBeLeafRwArg(oc, 0))
		} else {
			return nil
		}
	}()
	disp := func() any { if alTruthy(ad) { return nth(2, ad) }; return nil }()
	addrOk := alAnd(
		ad,
		func() any {
			return alAnd(
				pvn,
				func() any {
					return alAnd(
						ovn,
						func() any {
							return alAnd(
								alEqual(xaBeLeafRwZkey(cfg, an, lbn, nth(0, ad)), xaBeLeafRwZkey(cfg, an, lbn, pvn)),
								func() any {
									return func() any {
										if (nth(1, ad) == nil) {
											return alAnd(cn, func() any { return alAnd(xaBeLeafIvFixP(cn), func() any { return (cn == disp) }) })
										} else if ((disp == nil) || (disp == 0)) {
											return alEqual(xaBeLeafRwZkey(cfg, an, lbn, nth(1, ad)), xaBeLeafRwZkey(cfg, an, lbn, ovn))
										} else {
											return xaBeLeafRwR3OffDispOkP(ref, cfg, an, lbn, nth(1, ad), disp, ovn)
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
	awp := func() any { if alTruthy(addrOk) { return xaBeLeafRwAv(an, lbn, []any{alSym("var"), nth(0, ad)}) }; return nil }()
	awo := func() any {
		if (!alTruthy(addrOk)) {
			return nil
		} else if (nth(1, ad) == nil) {
			return xaBeLeafIvConst((8 * cn))
		} else {
			return xaBeLeafRwAv(an, lbn, []any{alSym("var"), nth(1, ad)})
		}
	}()
	d8 := func() any { if (alTruthy(addrOk) && alTruthy(nth(1, ad)) && numberp(disp)) { return (8 * disp) }; return 0 }()
	return alAnd(
		addrOk,
		func() any {
			return alAnd(
				xaBeLeafIvZ(awp),
				func() any {
					return alAnd(
						xaBeLeafIvZ(awo),
						func() any {
							return alAnd(
								(xaBeLeafIvLo(awp) >= 8),
								func() any {
									return alOr(
										((((xaBeLeafIvLo(awp) + xaBeLeafIvLo(awo)) + d8) >= 8) &&
											(((xaBeLeafIvHi(awp) + xaBeLeafIvHi(awo)) + d8) <= (xaBeLeafIvP63() - 8))),
										func() any {
											return alAnd(
												(d8 == 0),
												func() any {
													return xaBeLeafRwSumGuardP(
														ref,
														an,
														lbn,
														nth(0, ad),
														nth(1, ad),
														func() any { if (nth(1, ad) == nil) { return (8 * cn) }; return nil }(),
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

// Nontrapping-read proof (N1)-(N3) at the load block (N0 is Invariant I1). When the cold arm is a pure
// `rt_i64_to_val(w)` boxing of the already-loaded word (`'raw-box`), no memory re-read occurs and verifying the
// FFI load provenance is sufficient.
func xaBeLeafRwR3SafeP(ref any, an any, m any) any {
	ld := nth(5, m)
	ad := xaBeLeafRwLoadAddr(ref, ld)
	if alEq(nth(7, m), alSym("raw-box")) {
		return (!(ad == nil))
	} else {
		lbn := alHead(xaBeLeafRwDef(ref, ld))
		return xaBeLeafRwAddrSafeP(ref, an, lbn, ad, nth(7, m), nth(8, m))
	}
}

// True when some `(= s (l.add a b))` with a congruent to the base word and b congruent to the offset word (or the
// immediate 8n), defined in a block that DOMINATES the load block, has `S(s) lo > 0` at the load block (a surviving
// dominating `(l.gt sum 0)` true edge). A sum computed in a sibling block carries that block's path refinement (for
// example `off > 0`), which never holds at a load the sibling does not dominate (Neon R1 CRITICAL-4).
func xaBeLeafRwSumGuardP(ref any, an any, lbn any, wp any, wo any, k any) any {
	return xaBeLeafRwSumGuardNs(ref, an, lbn, wp, wo, k, alGet(ref, "order"))
}

func xaBeLeafRwSumGuardNs(ref any, an any, lbn any, wp any, wo any, k any, ns any) any {
	if (ns == nil) {
		return nil
	} else if (alTruthy(func() any {
			bidx := xaBeLeafIvBidx(an, alHead(ns))
			lidx := xaBeLeafIvBidx(an, lbn)
			return alAnd(
				bidx,
				func() any {
					return alAnd(lidx, func() any { return xaBeLeafIvDomP(alGet(an, "idom"), bidx, lidx) })
				},
			)
		}()) &&
		alTruthy(xaBeLeafRwSumGuardIs(ref, an, lbn, wp, wo, k, xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns)))))) {
		return true
	} else {
		return xaBeLeafRwSumGuardNs(ref, an, lbn, wp, wo, k, alTail(ns))
	}
}

func xaBeLeafRwSumGuardIs(ref any, an any, lbn any, wp any, wo any, k any, is any) any {
	if (is == nil) {
		return nil
	} else if alTruthy(func() any {
		i := alHead(is)
		cfg := alGet(an, "cfg")
		a := xaBeLeafRwArg(i, 0)
		b := xaBeLeafRwArg(i, 1)
		return alAnd(
			alEqual(xaBeLeafRwOp(i), "l.add"),
			func() any {
				return alAnd(
					xaBeLeafRwVname(a),
					func() any {
						return alAnd(
							alEqual(xaBeLeafRwZkey(cfg, an, lbn, xaBeLeafRwVname(a)), xaBeLeafRwZkey(cfg, an, lbn, wp)),
							func() any {
								return alAnd(
									func() any {
										if (wo == nil) {
											return xaBeLeafRwImmP(b, k)
										} else {
											return alAnd(
												xaBeLeafRwVname(b),
												func() any {
													return alEqual(xaBeLeafRwZkey(cfg, an, lbn, xaBeLeafRwVname(b)), xaBeLeafRwZkey(cfg, an, lbn, wo))
												},
											)
										}
									}(),
									func() any {
										return (xaBeLeafIvLo(xaBeLeafRwAv(an, lbn, []any{alSym("var"), xaBeLeafRwD0(i)})) > 0)
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xaBeLeafRwSumGuardIs(ref, an, lbn, wp, wo, k, alTail(is))
	}
}

// Collect EVERY `int` type guard on word w across ref's blocks (unlike `int-guard` which stops at the first).
func xaBeLeafRwIntGuardsAll(ref any, w any) any {
	return xaBeLeafRwIgaNs(ref, alGet(ref, "order"), w, nil)
}

func xaBeLeafRwIgaNs(ref any, ns any, w any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		m := xaBeLeafRwIntGuardAt(ref, alHead(ns), w)
		return xaBeLeafRwIgaNs(
			ref,
			alTail(ns),
			w,
			func() any { if alTruthy(m) { return alCons(m, acc) }; return acc }(),
		)
	}
}

// Exact constant operand key for R3-eq false-arm equivalence: `('imm . k)` for `(imm-i k)` or `(h.const (imm-i k))`,
// `'nil` for `(h.const (imm-nil))`, else nil.
func xaBeLeafRwR3eqConst(ref any, o any) any {
	if (pairp(o) && alEq(alHead(o), alSym("imm-i")) && numberp(nth(1, o))) {
		return alCons(alSym("imm"), nth(1, o))
	} else if alTruthy(xaBeLeafRwVname(o)) {
		hi := xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "h.const")
		a0 := func() any { if alTruthy(hi) { return xaBeLeafRwArg(hi, 0) }; return nil }()
		if (pairp(a0) &&
			alEq(alHead(a0), alSym("imm-i")) &&
			numberp(nth(1, a0)) &&
			alTruthy(xaBeLeafIvFixP(nth(1, a0)))) {
			return alCons(alSym("imm"), nth(1, a0))
		} else if (pairp(a0) && alEq(alHead(a0), alSym("imm-nil"))) {
			return nil
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Match the `rt_b_num_eq` cold arm `cb` of an R3-eq diamond on carrier `r`: returns `(k ne-nm)` or nil.
func xaBeLeafRwR3eqCold(ref any, cb any, r any, signedP any) any {
	hit := xaBeLeafRwR3eqColdScan(ref, xaBeLeafRbInsts(cb), r, nil, nil, nil)
	if ((hit == nil) || alEq(hit, alSym("fail"))) {
		return nil
	} else {
		k := nth(0, hit)
		ne := nth(1, hit)
		if (numberp(k) && alTruthy(xaBeLeafIvFixP(k)) && (alTruthy(signedP) || (k >= 0)) && alTruthy(ne)) {
			return []any{k, ne}
		} else {
			return nil
		}
	}
}

func xaBeLeafRwR3eqColdScan(ref any, is any, r any, call any, rb any, ne any) any {
	if (is == nil) {
		if (alTruthy(call) && alTruthy(rb) && alTruthy(ne)) {
			return []any{alHead(call), ne}
		} else {
			return nil
		}
	} else {
		i := alHead(is)
		op := xaBeLeafRwOp(i)
		rs := xaBeLeafRwRtSym(i)
		if ((call == nil) && alEqual(rs, "rt_b_num_eq") && (xaListLen(xaAirInstArgs(i)) == 3)) {
			a1 := xaBeLeafRwArg(i, 1)
			a2 := xaBeLeafRwArg(i, 2)
			ko := func() any {
				if alTruthy(xaBeLeafRwVarP(a1, r)) {
					return a2
				} else if alTruthy(xaBeLeafRwVarP(a2, r)) {
					return a1
				} else {
					return nil
				}
			}()
			kc := func() any { if alTruthy(ko) { return xaBeLeafRwR3eqConst(ref, ko) }; return nil }()
			if (pairp(kc) && alEq(alHead(kc), alSym("imm"))) {
				return xaBeLeafRwR3eqColdScan(ref, alTail(is), r, alCons(alTail(kc), xaBeLeafRwD0(i)), rb, ne)
			} else {
				return alSym("fail")
			}
		} else if (!alTruthy(xaBeLeafRwPureP(i))) {
			return alSym("fail")
		} else if (alTruthy(call) &&
			(rb == nil) &&
			alEqual(op, "l.val.bits") &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), alTail(call)))) {
			return xaBeLeafRwR3eqColdScan(ref, alTail(is), r, call, xaBeLeafRwD0(i), ne)
		} else if (alTruthy(rb) &&
			(ne == nil) &&
			alEqual(op, "l.ne") &&
			((alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), rb)) &&
					alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 7))) ||
				(alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 1), rb)) &&
					alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i, 0), 7))))) {
			return xaBeLeafRwR3eqColdScan(ref, alTail(is), r, call, rb, xaBeLeafRwD0(i))
		} else {
			return xaBeLeafRwR3eqColdScan(ref, alTail(is), r, call, rb, ne)
		}
	}
}

// Match `cmp = (l.eq w (imm-i 8*k))` (either order) in fast arm `fb` with NO other reads of `w` or `r`: returns `cmp-ins` or nil.
func xaBeLeafRwR3eqFastCmp(ref any, fb any, r any, w any, k any) any {
	hit := xaBeLeafRwR3eqFcScan(xaBeLeafRbInsts(fb), r, w, (8 * k), nil)
	if (alTruthy(hit) &&
		(!(alEq(hit, alSym("fail")))) &&
		(xaBeLeafRwCountOps(xaAirTermArgs(xaBeLeafRbTerm(fb)), r, 0) == 0) &&
		(xaBeLeafRwCountOps(xaAirTermArgs(xaBeLeafRbTerm(fb)), w, 0) == 0)) {
		return hit
	} else {
		return nil
	}
}

func xaBeLeafRwR3eqFcScan(is any, r any, w any, k8 any, found any) any {
	if (is == nil) {
		return found
	} else {
		i := alHead(is)
		op := xaBeLeafRwOp(i)
		as := xaAirInstArgs(i)
		if (!alTruthy(xaBeLeafRwPureP(i))) {
			return alSym("fail")
		} else if ((found == nil) &&
			alEqual(op, "l.eq") &&
			(xaListLen(as) == 2) &&
			((alTruthy(xaBeLeafRwVarP(alHead(as), w)) && alTruthy(xaBeLeafRwImmP(nth(1, as), k8))) ||
				(alTruthy(xaBeLeafRwVarP(nth(1, as), w)) && alTruthy(xaBeLeafRwImmP(alHead(as), k8))))) {
			return xaBeLeafRwR3eqFcScan(alTail(is), r, w, k8, i)
		} else if ((xaBeLeafRwCountOps(as, r, 0) > 0) || (xaBeLeafRwCountOps(as, w, 0) > 0)) {
			return alSym("fail")
		} else {
			return xaBeLeafRwR3eqFcScan(alTail(is), r, w, k8, found)
		}
	}
}

// Unwrap optional `(l.fix.word (l.shl sel 3))` around a `l.select` return value for R3-eq `"ret"` arm matching.
func xaBeLeafRwR3eqRetSel(ref any, o any) any {
	vn := xaBeLeafRwVname(o)
	i0 := func() any { if alTruthy(vn) { return xaBeLeafRwDinst(ref, vn) }; return nil }()
	if (i0 == nil) {
		return nil
	} else if alEqual(xaBeLeafRwOp(i0), "l.select") {
		return i0
	} else if alEqual(xaBeLeafRwOp(i0), "l.fix.word") {
		s1 := xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(i0, 0)), "l.shl")
		v2 := func() any { if (alTruthy(s1) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(s1, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(s1, 0)) }; return nil }()
		if alTruthy(v2) {
			return xaBeLeafRwDop(ref, v2, "l.select")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verify false-case equivalence between fast arm `fb` (condition `fc`) and cold arm `cb` (condition `cc`).
func xaBeLeafRwR3eqFalseEqP(ref any, fb any, fc any, cb any, cc any) any {
	ft := xaBeLeafRwTop(fb)
	ct := xaBeLeafRwTop(cb)
	fta := xaAirTermArgs(xaBeLeafRbTerm(fb))
	cta := xaAirTermArgs(xaBeLeafRbTerm(cb))
	if (alEqual(ft, "br") &&
		alEqual(ct, "br") &&
		alTruthy(xaBeLeafRwVarP(alHead(fta), fc)) &&
		alTruthy(xaBeLeafRwVarP(alHead(cta), cc)) &&
		alEqual(nth(2, fta), nth(2, cta))) {
		return true
	} else if (alEqual(ft, "jump") &&
		alEqual(ct, "jump") &&
		pairp(fta) &&
		pairp(cta) &&
		alEqual(nth(1, alHead(fta)), nth(1, alHead(cta))) &&
		(xaListLen(nth(2, alHead(fta))) == 1) &&
		(xaListLen(nth(2, alHead(cta))) == 1)) {
		sf := xaBeLeafRwR3eqRetSel(ref, alHead(nth(2, alHead(fta))))
		sc := xaBeLeafRwR3eqRetSel(ref, alHead(nth(2, alHead(cta))))
		fv := func() any { if (alTruthy(sf) && alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(sf, 0), fc))) { return xaBeLeafRwR3eqConst(ref, xaBeLeafRwArg(sf, 2)) }; return nil }()
		cv := func() any { if (alTruthy(sc) && alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(sc, 0), cc))) { return xaBeLeafRwR3eqConst(ref, xaBeLeafRwArg(sc, 2)) }; return nil }()
		return ((!(fv == nil)) && alEqual(fv, cv))
	} else if (alEqual(ft, "ret") &&
		alEqual(ct, "ret") &&
		pairp(fta) &&
		pairp(cta) &&
		(alTail(fta) == nil) &&
		(alTail(cta) == nil)) {
		sf := xaBeLeafRwR3eqRetSel(ref, alHead(fta))
		sc := xaBeLeafRwR3eqRetSel(ref, alHead(cta))
		fv := func() any { if (alTruthy(sf) && alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(sf, 0), fc))) { return xaBeLeafRwR3eqConst(ref, xaBeLeafRwArg(sf, 2)) }; return nil }()
		cv := func() any { if (alTruthy(sc) && alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(sc, 0), cc))) { return xaBeLeafRwR3eqConst(ref, xaBeLeafRwArg(sc, 2)) }; return nil }()
		return ((!(fv == nil)) && alEqual(fv, cv))
	} else {
		return nil
	}
}

// Match a tag-guarded fixnum-constant equality diamond headed by `hn` on wide-read carrier `r` (word `w`):
// returns `(hn fn cn n1 tr cmp-ins k tn c0 g1)` or nil.
func xaBeLeafRwR3eqAt(ref any, hn any, r any, w any, signedP any) any {
	h := xaBeLeafRwBlk(ref, hn)
	ta := func() any { if (alTruthy(h) && alEqual(xaBeLeafRwTop(h), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(h)) }; return nil }()
	c0 := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	ci := xaBeLeafRwDop(ref, c0, "l.eq")
	tn := func() any { if (alTruthy(ci) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0))) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
	ti := xaBeLeafRwDop(ref, tn, "l.and")
	fn := func() any {
		if (alTruthy(ti) &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1), 7)) &&
			alTruthy(xaBeLeafRwWordEqP(ref, xaBeLeafRwVname(xaBeLeafRwArg(ti, 0)), w))) {
			return nth(1, nth(1, ta))
		} else {
			return nil
		}
	}()
	n1c := func() any { if alTruthy(fn) { return nth(1, nth(2, ta)) }; return nil }()
	fb := func() any { if alTruthy(fn) { return xaBeLeafRwBlk(ref, fn) }; return nil }()
	nb := func() any { if alTruthy(n1c) { return xaBeLeafRwBlk(ref, n1c) }; return nil }()
	if (!(alTruthy(fb) &&
		alTruthy(nb) &&
		(!(alEqual(fn, n1c))) &&
		(nth(2, nth(1, ta)) == nil) &&
		(nth(2, nth(2, ta)) == nil) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, fn, hn, 1)) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, n1c, hn, 2)))) {
		return nil
	} else {
		directCold := xaBeLeafRwColdP(nb)
		nta := func() any { if ((!alTruthy(directCold)) && alEqual(xaBeLeafRwTop(nb), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(nb)) }; return nil }()
		g1 := func() any { if alTruthy(nta) { return xaBeLeafRwVname(alHead(nta)) }; return nil }()
		g1i := xaBeLeafRwDop(ref, g1, "l.eq")
		n1Ok := alAnd(
			(!alTruthy(directCold)),
			func() any {
				return alAnd(
					g1i,
					func() any {
						return alAnd(
							xaBeLeafRwVarP(xaBeLeafRwArg(g1i, 0), tn),
							func() any {
								return alAnd(
									xaBeLeafRwImmP(xaBeLeafRwArg(g1i, 1), 6),
									func() any {
										return (alEqual(xaBeLeafRbInsts(nb), []any{g1i}) &&
											(xaBeLeafRwNuses(ref, g1) == 1) &&
											(nth(2, nth(1, nta)) == nil) &&
											(nth(2, nth(2, nta)) == nil))
									},
								)
							},
						)
					},
				)
			},
		)
		cn := func() any {
			if alTruthy(directCold) {
				return n1c
			} else if alTruthy(n1Ok) {
				return nth(1, nth(1, nta))
			} else {
				return nil
			}
		}()
		tr := func() any { if alTruthy(n1Ok) { return nth(1, nth(2, nta)) }; return nil }()
		cb := func() any { if alTruthy(cn) { return xaBeLeafRwBlk(ref, cn) }; return nil }()
		trb := func() any { if alTruthy(tr) { return xaBeLeafRwBlk(ref, tr) }; return nil }()
		trOk := alOr(
			directCold,
			func() any {
				return alAnd(
					trb,
					func() any {
						return alAnd(
							xaBeLeafRwColdP(trb),
							func() any {
								return alAnd(
									(xaBeLeafRbInsts(trb) == nil),
									func() any {
										return alAnd(
											xaBeLeafRwTypeTrapP(xaBeLeafRbTerm(trb)),
											func() any {
												return alAnd(
													xaBeLeafRwSingleEntryP(ref, tr, n1c, 2),
													func() any {
														return xaBeLeafRwSingleEntryP(ref, cn, n1c, 1)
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
		cm := func() any {
			if (alTruthy(cb) &&
				alTruthy(trOk) &&
				alTruthy(xaBeLeafRwColdP(cb)) &&
				alTruthy(xaBeLeafRwLocalDefsP(ref, cb))) {
				return xaBeLeafRwR3eqCold(ref, cb, r, signedP)
			} else {
				return nil
			}
		}()
		cmp := func() any { if alTruthy(cm) { return xaBeLeafRwR3eqFastCmp(ref, fb, r, w, nth(0, cm)) }; return nil }()
		if (alTruthy(cmp) && alTruthy(xaBeLeafRwR3eqFalseEqP(ref, fb, xaBeLeafRwD0(cmp), cb, nth(1, cm)))) {
			return []any{
				hn,
				fn,
				cn,
				func() any { if alTruthy(directCold) { return nil }; return n1c }(),
				tr,
				cmp,
				nth(0, cm),
				tn,
				c0,
				g1,
			}
		} else {
			return nil
		}
	}
}

// Collect all matched R3-eq diamonds on `(r, w)` across ref's blocks.
func xaBeLeafRwR3eqAll(ref any, r any, w any, signedP any) any {
	return xaBeLeafRwR3eqAllNs(ref, alGet(ref, "order"), r, w, signedP, nil)
}

func xaBeLeafRwR3eqAllNs(ref any, ns any, r any, w any, signedP any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		m := xaBeLeafRwR3eqAt(ref, alHead(ns), r, w, signedP)
		return xaBeLeafRwR3eqAllNs(
			ref,
			alTail(ns),
			r,
			w,
			signedP,
			func() any { if alTruthy(m) { return alCons(m, acc) }; return acc }(),
		)
	}
}

// True when cold block `cbn` is the cold arm of a matched R3-eq diamond on `r`.
func xaBeLeafRwR3eqColdP(ref any, cbn any, r any, signedP any) any {
	prs := xaBeLeafRwRefsTo(ref, cbn)
	return alAnd(
		pairp(prs),
		func() any {
			return alAnd(
				(alTail(prs) == nil),
				func() any {
					return func() any {
						p0 := nth(0, alHead(prs))
						prs2 := xaBeLeafRwRefsTo(ref, p0)
						return alOr(
							xaBeLeafRwR3eqAtAnywP(ref, p0, r, cbn, signedP),
							func() any {
								return alAnd(
									pairp(prs2),
									func() any {
										return alAnd(
											(alTail(prs2) == nil),
											func() any {
												return xaBeLeafRwR3eqAtAnywP(ref, nth(0, alHead(prs2)), r, cbn, signedP)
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
}

func xaBeLeafRwR3eqAtAnywP(ref any, hn any, r any, cbn any, signedP any) any {
	h := xaBeLeafRwBlk(ref, hn)
	ta := func() any { if (alTruthy(h) && alEqual(xaBeLeafRwTop(h), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(h)) }; return nil }()
	c0 := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	ci := xaBeLeafRwDop(ref, c0, "l.eq")
	tn := func() any { if (alTruthy(ci) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0))) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
	ti := xaBeLeafRwDop(ref, tn, "l.and")
	w := func() any { if (alTruthy(ti) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1), 7))) { return xaBeLeafRwVname(xaBeLeafRwArg(ti, 0)) }; return nil }()
	m := func() any { if (alTruthy(w) && alTruthy(xaBeLeafRwWordOfP(ref, w, r))) { return xaBeLeafRwR3eqAt(ref, hn, r, w, signedP) }; return nil }()
	return alAnd(m, func() any { return alEqual(nth(2, m), cbn) })
}

// Apply all matched R3-eq diamonds `(hn fn cn n1 tr cmp k tn c0 g1)` using raw loaded word `raw-w`.
func xaBeLeafRwR3eqApplyAll(ref any, eqs any, rawW any) any {
	if (eqs == nil) {
		return ref
	} else {
		e := alHead(eqs)
		hn := nth(0, e)
		fn := nth(1, e)
		cn := nth(2, e)
		n1 := nth(3, e)
		tr := nth(4, e)
		cmp := nth(5, e)
		k := nth(6, e)
		dead := xaAppendFast([]any{cn}, func() any { if alTruthy(n1) { return []any{n1, tr} }; return nil }())
		r1 := func() any {
			if alTruthy(xaBeLeafRwBlk(ref, hn)) {
				ni := xaAirMkInst(
					xaAirInstDsts(cmp),
					"l.eq",
					[]any{[]any{alSym("var"), rawW}, []any{alSym("imm-i"), k}},
					xaAirInstFacts(cmp),
					xaAirInstSrc(cmp),
					xaAirInstAttrs(cmp),
				)
				ra := xaBeLeafRwReplInst(ref, fn, cmp, ni)
				rb := xaBeLeafRwSetTerm(
					ra,
					hn,
					xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), fn, nil}}, nil, nil),
				)
				return xaBeLeafRwPrune(xaBeLeafRwRmBlks(rb, dead))
			} else {
				return ref
			}
		}()
		return xaBeLeafRwR3eqApplyAll(r1, alTail(eqs), rawW)
	}
}

// Classify the reads of the join parameter r: `ret`, edge arguments into pass-through parameters, the exact
// `-> int` return-guard exemption, R3-eq fixnum-constant equality diamonds, an R4 diamond head, or the cold
// `rt_w1d_val_to_low_u64` arm of an R4 diamond. Returns `(guards words tags eqs)` or 'fail.
func xaBeLeafRwR3ClosureT(ref any, pset any, r any, ss any, gs any, ws any, ts any, eqs any, signedP any) any {
	if (ss == nil) {
		return []any{gs, ws, ts, eqs}
	} else {
		s := alHead(ss)
		i := nth(2, s)
		if alTruthy(xaBeLeafRwEdgeSiteP(ref, s, r, pset)) {
			return xaBeLeafRwR3ClosureT(ref, pset, r, alTail(ss), gs, ws, ts, eqs, signedP)
		} else if (alEq(nth(1, s), alSym("term")) && alEqual(alStr(xaAirTermOp(i)), "ret")) {
			return xaBeLeafRwR3ClosureT(ref, pset, r, alTail(ss), gs, ws, ts, eqs, signedP)
		} else if (alEq(nth(1, s), alSym("inst")) &&
			alEqual(xaBeLeafRwOp(i), "call.rt") &&
			alEqual(xaBeLeafRwRtSym(i), "rt_w1d_val_to_low_u64")) {
			return xaBeLeafRwR3ClosureT(ref, pset, r, alTail(ss), gs, ws, ts, eqs, signedP)
		} else if (alEq(nth(1, s), alSym("inst")) &&
			alEqual(xaBeLeafRwOp(i), "call.rt") &&
			alEqual(xaBeLeafRwRtSym(i), "rt_b_num_eq") &&
			alTruthy(xaBeLeafRwR3eqColdP(ref, nth(0, s), r, signedP))) {
			return xaBeLeafRwR3ClosureT(ref, pset, r, alTail(ss), gs, ws, ts, eqs, signedP)
		} else if (alEq(nth(1, s), alSym("inst")) && alEqual(xaBeLeafRwOp(i), "l.val.bits")) {
			w := xaBeLeafRwD0(i)
			gs1 := xaBeLeafRwIntGuardsAll(ref, w)
			eqs1 := xaBeLeafRwR3eqAll(ref, r, w, signedP)
			wt := xaBeLeafRwU64W(ref, w, xaBeLeafRwSites(ref, w), nil)
			if ((gs1 == nil) && (eqs1 == nil) && alEq(wt, alSym("fail"))) {
				return alSym("fail")
			} else {
				return xaBeLeafRwR3ClosureT(
					ref,
					pset,
					r,
					alTail(ss),
					xaAppendFast(gs1, gs),
					alCons(w, ws),
					xaAppendFast(
						func() any { if alEq(wt, alSym("fail")) { return nil }; return wt }(),
						xaAppendFast(xaBeLeafRwR3eqTags(eqs1, nil), ts),
					),
					xaAppendFast(eqs1, eqs),
					signedP,
				)
			}
		} else {
			return alSym("fail")
		}
	}
}

func xaBeLeafRwR3eqTags(eqs any, acc any) any {
	if (eqs == nil) {
		return acc
	} else {
		return xaBeLeafRwR3eqTags(alTail(eqs), alCons(nth(7, alHead(eqs)), acc))
	}
}

// (R3) Wide-read collapse at join jn: replace the join parameter by the raw loaded word (sort `i64-raw`, return
// provenance signed for `rt_ffi_read_i64`, unsigned for `rt_ffi_read_u64_be`), delete the pure `ffok_` arm and the
// cold reread (unobservable under the stable-storage precondition and the nontrapping-read proof), and consume every
// use of the parameter in the same transaction.
func xaBeLeafRwR3(ref any, jn any) any {
	m := xaBeLeafRwR3Match(ref, jn)
	if (m == nil) {
		return alSym("fail")
	} else {
		ra := xaBeLeafRwAn(ref)
		ref1 := alHead(ra)
		an := alTail(ra)
		r := func() any { if alEq(an, alSym("fail")) { return nil }; return alHead(alHead(xaBeLeafRbParams(xaBeLeafRwBlk(ref1, jn)))) }()
		signedP := alEqual(nth(3, m), "rt_ffi_read_i64")
		pset := func() any { if alTruthy(r) { return xaBeLeafRwPassClosure(ref1, []any{r}) }; return nil }()
		cl := func() any { if (alTruthy(r) && alTruthy(xaBeLeafRwR3SafeP(ref1, an, m))) { return xaBeLeafRwR3ClosureT(ref1, pset, r, xaBeLeafRwSites(ref1, r), nil, nil, nil, nil, signedP) }; return alSym("fail") }()
		if alEq(cl, alSym("fail")) {
			return alSym("fail")
		} else {
			w := nth(4, m)
			r0 := xaBeLeafRwR3eqApplyAll(ref1, nth(3, cl), w)
			r1 := xaBeLeafRwFoldGuards(r0, nth(0, cl))
			kp := xaBeLeafRwR3KeepP(nth(3, m), alGet(r1, "cret"))
			r2k := func() any { if alTruthy(kp) { return xaBeLeafRwCollapseQKeep(r1, r, xaBeLeafRwDiamondHeads(r1, r, alGet(r1, "order"), nil, nil), nil) }; return alCons(xaBeLeafRwCollapseQ(r1, r, xaBeLeafRwDiamondHeads(r1, r, alGet(r1, "order"), nil, nil)), nil) }()
			r2 := alHead(r2k)
			sw := xaAppendFast(xaBeLeafRwTagEqs(ref1, nth(2, cl), nil), xaAppendFast(nth(2, cl), nth(1, cl)))
			r3 := func() any { if alEq(r2, alSym("fail")) { return alSym("fail") }; return xaBeLeafRwSweep(xaBeLeafRwR3Apply(r2, jn, m, r, w), sw) }()
			if (alEq(r3, alSym("fail")) ||
				(!(alTruthy(xaBeLeafRwClosureEmptyP(r3, alCons(w, xaBeLeafRwListRm(pset, r))))))) {
				return alSym("fail")
			} else {
				return xaBeLeafRwDirty(
					xaBeLeafRwLog(
						alPut(xaBeLeafRwRetypeAll(r3, xaBeLeafRwListRm(pset, r), "i64"), "rp", xaBeLeafRwRpAll(
							xaBeLeafRwRpAll(
								alGet(r3, "rp"),
								alCons(w, xaBeLeafRwListRm(pset, r)),
								func() any { if alTruthy(signedP) { return alSym("signed") }; return alSym("unsigned") }(),
							),
							alTail(r2k),
							alSym("unsigned"),
						)),
						[]any{alSym("r3"), jn, nth(3, m)},
					),
				)
			}
		}
	}
}

// True when R3 keeps the R4 joins on its read word: a signed `rt_ffi_read_i64` read under C `-> u64` only.
func xaBeLeafRwR3KeepP(rsym any, cret any) any {
	return (alEqual(rsym, "rt_ffi_read_i64") && alEqual(cret, "u64"))
}

// R3 under C `-> u64` on a signed `rt_ffi_read_i64` word: collapse each R4 diamond on q as `collapse-q` does, but keep
// the join parameter J (retyped `i64`, fed by the raw word on the head's new `(jump J q)`) so the `val_to_low_u64`
// result keeps its own `'unsigned` provenance (the low 64 bits of the signed word, the same bits). `rp` records how a
// `ret` consumer reads a raw word, and only R5/R5u64 (unsigned boxes) put a kept parameter under a `ret`. Returns
// `(ref . kept-params)`, or `('fail)` (also when a join would be the entry block).
func xaBeLeafRwCollapseQKeep(ref any, q any, heads any, acc any) any {
	if (heads == nil) {
		return alCons(ref, acc)
	} else {
		m := xaBeLeafRwR4Match(ref, alHead(heads), q)
		if ((m == nil) || alEqual(nth(2, m), alHead(alGet(ref, "order")))) {
			return alCons(alSym("fail"), nil)
		} else {
			hn := alHead(heads)
			jn := nth(2, m)
			pn := alHead(alHead(xaBeLeafRbParams(xaBeLeafRwBlk(ref, jn))))
			r1 := xaBeLeafRwRetypeParam(ref, pn, "i64")
			r2 := xaBeLeafRwSetTerm(
				r1,
				hn,
				xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), jn, []any{[]any{alSym("var"), q}}}}, nil, nil),
			)
			r3 := xaBeLeafRwRmBlks(r2, []any{nth(0, m), nth(1, m)})
			return xaBeLeafRwCollapseQKeep(
				xaBeLeafRwLog(r3, []any{alSym("r4k"), hn, jn}),
				q,
				alTail(heads),
				alCons(pn, acc),
			)
		}
	}
}

func xaBeLeafRwRpAll(m any, ns any, v any) any {
	if (ns == nil) {
		return m
	} else {
		return xaBeLeafRwRpAll(alPut(m, alHead(ns), v), alTail(ns), v)
	}
}

func xaBeLeafRwFoldGuards(ref any, gs any) any {
	if (gs == nil) {
		return ref
	} else {
		g := alHead(gs)
		return xaBeLeafRwFoldGuards(
			func() any { if (alTruthy(xaBeLeafRwBlk(ref, nth(0, g))) && alTruthy(xaBeLeafRwBlk(ref, nth(1, g)))) { return xaBeLeafRwGuardFoldKeep(ref, g) }; return ref }(),
			alTail(gs),
		)
	}
}

// Apply the matched R3 footprint: L jumps to J, O and C are deleted, J's parameter becomes the word w, and the dead
// fits chain and the parameter's dead words are swept.
func xaBeLeafRwR3Apply(ref any, jn any, m any, r any, w any) any {
	jb := xaBeLeafRwBlk(ref, jn)
	r1 := xaBeLeafRwPutBlk(
		ref,
		xaBeLeafRbMk(jn, nil, xaBeLeafRbInsts(jb), xaBeLeafRbTerm(jb), xaBeLeafRbAttrs(jb)),
	)
	r2 := xaBeLeafRwSetTerm(
		r1,
		nth(0, m),
		xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), jn, nil}}, nil, nil),
	)
	r3 := xaBeLeafRwRmBlks(r2, []any{nth(1, m), nth(2, m)})
	r4 := xaBeLeafRwSubst(r3, r, []any{alSym("var"), w})
	return xaBeLeafRwSweep(r4, xaBeLeafRwR3Chain(r4, nth(6, m), nil))
}

// The fits compare and its pure operand chain (sar/shl of w), collected by name.
func xaBeLeafRwR3Chain(ref any, fits any, acc any) any {
	i := func() any { if alTruthy(fits) { return xaBeLeafRwDinst(ref, fits) }; return nil }()
	if ((i == nil) ||
		(!alTruthy(xaBeLeafRwPureP(i))) ||
		alTruthy(member(fits, acc)) ||
		(xaListLen(acc) > 4)) {
		return acc
	} else {
		return xaBeLeafRwR3Chain(ref, xaBeLeafRwVname(xaBeLeafRwArg(i, 0)), alCons(fits, acc))
	}
}

// Cold write call of an R3w cold block `cb`: `(call.rt ...)` (4 args) alone, or 1 cold-sunk pure fixnum offset
// (`h.const (i k)` or `l.fix.word w`), or 2 cold-sunk ops (`l.add/l.sub w (i 8*d)` + `l.fix.word`) used solely as
// arg 2 (`offv`), with all defs strictly local to `cb` (checked in O(1) after the 1..3-inst shape matches).
func xaBeLeafRwR3wColdCall(ref any, cb any) any {
	ci := func() any { if (alTruthy(cb) && alTruthy(xaBeLeafRwColdP(cb))) { return xaBeLeafRbInsts(cb) }; return nil }()
	call := func() any {
		if (pairp(ci) && (alTail(ci) == nil) && (xaListLen(xaAirInstArgs(alHead(ci))) == 4)) {
			return alHead(ci)
		} else if (pairp(ci) && pairp(alTail(ci)) && (alTail(alTail(ci)) == nil)) {
			c0 := alHead(ci)
			call := nth(1, ci)
			ds := xaAirInstDsts(c0)
			cn := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
			op0 := xaBeLeafRwOp(c0)
			a0 := func() any { if (xaListLen(xaAirInstArgs(c0)) == 1) { return xaBeLeafRwArg(c0, 0) }; return nil }()
			c0Ok := alOr(
				alAnd(
					alEqual(op0, "h.const"),
					func() any {
						return alAnd(
							pairp(a0),
							func() any {
								return alAnd(
									alEq(alHead(a0), alSym("imm-i")),
									func() any {
										return alAnd(
											numberp(nth(1, a0)),
											func() any {
												return alAnd((!(f64p(nth(1, a0)))), func() any { return xaBeLeafIvFixP(nth(1, a0)) })
											},
										)
									},
								)
							},
						)
					},
				),
				func() any {
					return (alEqual(op0, "l.fix.word") && pairp(a0) && alEq(alHead(a0), alSym("var")))
				},
			)
			if (alTruthy(cn) &&
				alTruthy(c0Ok) &&
				(xaListLen(xaAirInstArgs(call)) == 4) &&
				alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(call, 2), cn)) &&
				(xaBeLeafRwNuses(ref, cn) == 1)) {
				return call
			} else {
				return nil
			}
		} else if (pairp(ci) &&
			pairp(alTail(ci)) &&
			pairp(alTail(alTail(ci))) &&
			(alTail(alTail(alTail(ci))) == nil)) {
			c0 := alHead(ci)
			c1 := nth(1, ci)
			call := nth(2, ci)
			op0 := xaBeLeafRwOp(c0)
			n0 := xaBeLeafRwD0(c0)
			n1 := xaBeLeafRwD0(c1)
			a00 := xaBeLeafRwArg(c0, 0)
			a01 := xaBeLeafRwArg(c0, 1)
			if (alTruthy(n0) &&
				alTruthy(n1) &&
				(alEqual(op0, "l.add") || alEqual(op0, "l.sub")) &&
				(xaListLen(xaAirInstArgs(c0)) == 2) &&
				pairp(a00) &&
				alEq(alHead(a00), alSym("var")) &&
				pairp(a01) &&
				alEq(alHead(a01), alSym("imm-i")) &&
				numberp(nth(1, a01)) &&
				(!(f64p(nth(1, a01)))) &&
				(xaBeLeafRwNuses(ref, n0) == 1) &&
				alEqual(xaBeLeafRwOp(c1), "l.fix.word") &&
				(xaListLen(xaAirInstArgs(c1)) == 1) &&
				alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(c1, 0), n0)) &&
				(xaBeLeafRwNuses(ref, n1) == 1) &&
				(xaListLen(xaAirInstArgs(call)) == 4) &&
				alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(call, 2), n1))) {
				return call
			} else {
				return nil
			}
		} else {
			return nil
		}
	}()
	if (alTruthy(call) && alTruthy(xaBeLeafRwLocalDefsP(ref, cb))) {
		return call
	} else {
		return nil
	}
}

// True when edge arg lists `sas` and `cas` agree on every parameter `p` of `ps` (allowing unused non-entry params).
func xaBeLeafRwR3wArgsEqP(ref any, ps any, sas any, cas any, allowDeadP any) any {
	if ((ps == nil) && (sas == nil) && (cas == nil)) {
		return true
	} else if ((ps == nil) || (sas == nil) || (cas == nil)) {
		return nil
	} else if ((alTruthy(allowDeadP) && (xaBeLeafRwNuses(ref, alHead(alHead(ps))) == 0)) ||
		alEqual(alHead(sas), alHead(cas))) {
		return xaBeLeafRwR3wArgsEqP(ref, alTail(ps), alTail(sas), alTail(cas), allowDeadP)
	} else {
		return nil
	}
}

// True when none of block parameters `ps` is referenced anywhere in operand list `os`.
func xaBeLeafRwR3wNoParamP(ps any, os any) any {
	if (ps == nil) {
		return true
	} else if (xaBeLeafRwCountOps(os, alHead(alHead(ps)), 0) > 0) {
		return nil
	} else {
		return xaBeLeafRwR3wNoParamP(alTail(ps), os)
	}
}

// Effective return of terminator `tm`: `(ret . args)` when `tm` is `(ret args)` or a 1-hop `(jump jn jargs)` into
// an empty block `jn` ending in `(ret rargs)` that reads none of `jn`'s parameters; else nil.
func xaBeLeafRwR3wEffRet(ref any, tm any) any {
	op := alStr(xaAirTermOp(tm))
	ta := xaAirTermArgs(tm)
	if alEqual(op, "ret") {
		return alCons(alSym("ret"), ta)
	} else if (alEqual(op, "jump") &&
		pairp(ta) &&
		(alTail(ta) == nil) &&
		pairp(alHead(ta)) &&
		alEq(alHead(alHead(ta)), alSym("blk-ref"))) {
		jb := xaBeLeafRwBlk(ref, nth(1, alHead(ta)))
		jps := func() any { if alTruthy(jb) { return xaBeLeafRbParams(jb) }; return nil }()
		jtm := func() any {
			if (alTruthy(jb) &&
				(xaBeLeafRbInsts(jb) == nil) &&
				alEqual(xaBeLeafRwTop(jb), "ret") &&
				(xaListLen(jps) == xaListLen(nth(2, alHead(ta))))) {
				return xaBeLeafRbTerm(jb)
			} else {
				return nil
			}
		}()
		rargs := func() any { if alTruthy(jtm) { return xaAirTermArgs(jtm) }; return nil }()
		if (alTruthy(jtm) && alTruthy(xaBeLeafRwR3wNoParamP(jps, rargs))) {
			return alCons(alSym("ret"), rargs)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when store-block terminator `stm` and cold-block terminator `ctm` have equivalent exits: either both `jump`
// to the same (possibly shared) join block passing identical args on every used parameter, or both resolve to an
// identical `ret` (directly or through a 1-hop empty `ret` block).
func xaBeLeafRwR3wSameExitP(ref any, stm any, ctm any) any {
	sop := alStr(xaAirTermOp(stm))
	cop := alStr(xaAirTermOp(ctm))
	sta := xaAirTermArgs(stm)
	cta := xaAirTermArgs(ctm)
	if (alEqual(sop, "jump") &&
		alEqual(cop, "jump") &&
		pairp(sta) &&
		(alTail(sta) == nil) &&
		pairp(cta) &&
		(alTail(cta) == nil) &&
		pairp(alHead(sta)) &&
		alEq(alHead(alHead(sta)), alSym("blk-ref")) &&
		pairp(alHead(cta)) &&
		alEq(alHead(alHead(cta)), alSym("blk-ref")) &&
		alEqual(nth(1, alHead(sta)), nth(1, alHead(cta)))) {
		jn := nth(1, alHead(sta))
		jb := xaBeLeafRwBlk(ref, jn)
		ord := alGet(ref, "order")
		return alAnd(
			jb,
			func() any {
				return xaBeLeafRwR3wArgsEqP(
					ref,
					xaBeLeafRbParams(jb),
					nth(2, alHead(sta)),
					nth(2, alHead(cta)),
					(pairp(ord) && (!(alEqual(jn, alHead(ord))))),
				)
			},
		)
	} else {
		rs := xaBeLeafRwR3wEffRet(ref, stm)
		rc := xaBeLeafRwR3wEffRet(ref, ctm)
		return alAnd(rs, func() any { return alAnd(rc, func() any { return alEqual(rs, rc) }) })
	}
}

// Address and value operand of an `i64` `l.store`/`l.storex` instruction: `(wp wo-or-nil disp val-op)` or nil.
func xaBeLeafRwStoreAddr(ref any, st any) any {
	op := xaBeLeafRwOp(st)
	as := xaAirInstArgs(st)
	pi := func() any {
		if ((alEqual(op, "l.store") || alEqual(op, "l.storex")) &&
			alTruthy(xaBeLeafOpTyP(nth(0, as), "i64"))) {
			return xaBeLeafRwDop(ref, xaBeLeafRwVname(nth(1, as)), "l.i64.to.ptr")
		} else {
			return nil
		}
	}()
	cap_2 := func() any { if alTruthy(pi) { return xaAirVGetAttr(xaAirInstAttrs(pi), "cap") }; return nil }()
	bi := func() any { if (alTruthy(pi) && alTruthy(cap_2) && alEqual(alStr(alTail(cap_2)), "ffi")) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(pi, 0)), "l.shr") }; return nil }()
	wp := func() any { if (alTruthy(bi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(bi, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(bi, 0)) }; return nil }()
	if (wp == nil) {
		return nil
	} else if (alEqual(op, "l.store") &&
		(xaListLen(as) == 4) &&
		pairp(nth(2, as)) &&
		alEq(alHead(nth(2, as)), alSym("imm-i")) &&
		numberp(nth(1, nth(2, as))) &&
		(!(f64p(nth(1, nth(2, as)))))) {
		return []any{wp, nil, nth(1, nth(2, as)), nth(3, as)}
	} else if (alEqual(op, "l.storex") &&
		(xaListLen(as) == 6) &&
		alTruthy(xaBeLeafRwImmP(nth(3, as), 1)) &&
		pairp(nth(4, as)) &&
		alEq(alHead(nth(4, as)), alSym("imm-i")) &&
		numberp(nth(1, nth(4, as))) &&
		(!(f64p(nth(1, nth(4, as)))))) {
		oi := xaBeLeafRwDop(ref, xaBeLeafRwVname(nth(2, as)), "l.sar")
		ow := func() any { if (alTruthy(oi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(oi, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(oi, 0)) }; return nil }()
		if alTruthy(ow) {
			return []any{wp, ow, nth(1, nth(4, as)), nth(5, as)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Single effect instruction of block sb (must be an `l.store`/`l.storex`, all other instructions pure), else nil.
func xaBeLeafRwR3wOnlyStore(is any, found any) any {
	if (is == nil) {
		return found
	} else if (alEqual(xaBeLeafRwOp(alHead(is)), "l.store") || alEqual(xaBeLeafRwOp(alHead(is)), "l.storex")) {
		if alTruthy(found) {
			return nil
		} else {
			return xaBeLeafRwR3wOnlyStore(alTail(is), alHead(is))
		}
	} else if alTruthy(xaBeLeafRwPureP(alHead(is))) {
		return xaBeLeafRwR3wOnlyStore(alTail(is), found)
	} else {
		return nil
	}
}

// Unboxed word `(raw-name . box-name)` of a boxed value `val-v` (`rt_w1d_u64_to_val` / `rt_w1d_i64_to_val`),
// verified within the value domain of write builtin sym at block ffo; nil when unprovable.
func xaBeLeafRwR3wRaw(ref any, an any, ffo any, sym any, valV any) any {
	vn := xaBeLeafRwVname(valV)
	vi := func() any { if alTruthy(vn) { return xaBeLeafRwDinst(ref, vn) }; return nil }()
	rs := func() any { if alTruthy(vi) { return xaBeLeafRwRtSym(vi) }; return "" }()
	rw := func() any { if (alTruthy(vi) && (xaListLen(xaAirInstArgs(vi)) == 2)) { return xaBeLeafRwVname(xaBeLeafRwArg(vi, 1)) }; return nil }()
	av := func() any { if (alTruthy(rw) && alEqual(xaBeLeafRwTy(ref, rw), "i64")) { return xaBeLeafRwAv(an, ffo, []any{alSym("var"), rw}) }; return nil }()
	if (av == nil) {
		return nil
	} else if (alEqual(sym, "rt_ffi_write_i64") && alEqual(rs, "rt_w1d_i64_to_val")) {
		return alCons(rw, vn)
	} else if (alEqual(sym, "rt_ffi_write_i64") &&
		alEqual(rs, "rt_w1d_u64_to_val") &&
		(xaBeLeafIvUhi(av) <= xaBeLeafIvSmax())) {
		return alCons(rw, vn)
	} else if (alEqual(sym, "rt_ffi_write_u64_be") && alEqual(rs, "rt_w1d_u64_to_val")) {
		return alCons(rw, vn)
	} else if (alEqual(sym, "rt_ffi_write_u64_be") &&
		alEqual(rs, "rt_w1d_i64_to_val") &&
		(xaBeLeafIvLo(av) >= 0)) {
		return alCons(rw, vn)
	} else {
		return nil
	}
}

// Rebuild store instruction `st` with ONLY its stored value operand replaced by `(var rw)`.
func xaBeLeafRwR3wStoreReplVal(st any, rw any) any {
	as := xaAirInstArgs(st)
	return xaAirMkInst(
		xaAirInstDsts(st),
		xaAirInstOp(st),
		func() any { if alEqual(xaBeLeafRwOp(st), "l.store") { return []any{nth(0, as), nth(1, as), nth(2, as), []any{alSym("var"), rw}} }; return []any{nth(0, as), nth(1, as), nth(2, as), nth(3, as), nth(4, as), []any{alSym("var"), rw}} }(),
		nil,
		xaAirInstSrc(st),
		xaAirInstAttrs(st),
	)
}

// Store-block-keyed structural match at non-entry store block `sbn`: O(1) CFG/cold-sibling checks reject non-matching
// blocks (`pc[sbn] == 1`, 0 params, single slot-1 `br` predecessor `pn`, single-entry slot-2 cold sibling `cn` calling
// `rt_ffi_write_i64` or `rt_ffi_write_u64_be`, and exit equivalence) before the O(I_sb) scan of `sb` (`only-store`,
// `store-addr`, and `useb`-indexed `local-defs-p`). Returns `(pn cn call sym st ad)` or nil.
func xaBeLeafRwR3wHead(ref any, sbn any) any {
	ord := alGet(ref, "order")
	pc := alGet(ref, "pc")
	sb := func() any { if (pairp(ord) && (!(alEqual(sbn, alHead(ord)))) && alHas(pc, sbn) && (alGet(pc, sbn) == 1)) { return xaBeLeafRwBlk(ref, sbn) }; return nil }()
	stm := func() any { if (alTruthy(sb) && (xaBeLeafRbParams(sb) == nil)) { return xaBeLeafRbTerm(sb) }; return nil }()
	sbrs := func() any { if alTruthy(stm) { return xaBeLeafRwRefsTo(ref, sbn) }; return nil }()
	pn := func() any { if (pairp(sbrs) && (alTail(sbrs) == nil) && (nth(1, alHead(sbrs)) == 1)) { return nth(0, alHead(sbrs)) }; return nil }()
	pb := func() any { if alTruthy(pn) { return xaBeLeafRwBlk(ref, pn) }; return nil }()
	pta := func() any { if (alTruthy(pb) && alEqual(xaBeLeafRwTop(pb), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(pb)) }; return nil }()
	cn := func() any {
		if (alTruthy(pta) &&
			alEqual(nth(1, nth(1, pta)), sbn) &&
			(nth(2, nth(1, pta)) == nil) &&
			(nth(2, nth(2, pta)) == nil)) {
			return nth(1, nth(2, pta))
		} else {
			return nil
		}
	}()
	cb := func() any {
		if (alTruthy(cn) &&
			(!(alEqual(cn, sbn))) &&
			(!(alEqual(cn, alHead(ord)))) &&
			alTruthy(xaBeLeafRwSingleEntryP(ref, cn, pn, 2))) {
			return xaBeLeafRwBlk(ref, cn)
		} else {
			return nil
		}
	}()
	call := func() any { if alTruthy(cb) { return xaBeLeafRwR3wColdCall(ref, cb) }; return nil }()
	sym := func() any { if alTruthy(call) { return xaBeLeafRwRtSym(call) }; return "" }()
	st := func() any {
		if ((alEqual(sym, "rt_ffi_write_i64") || alEqual(sym, "rt_ffi_write_u64_be")) &&
			alTruthy(xaBeLeafRwR3wSameExitP(ref, stm, xaBeLeafRbTerm(cb)))) {
			return xaBeLeafRwR3wOnlyStore(xaBeLeafRbInsts(sb), nil)
		} else {
			return nil
		}
	}()
	ad := func() any { if alTruthy(st) { return xaBeLeafRwStoreAddr(ref, st) }; return nil }()
	if (alTruthy(ad) && alTruthy(xaBeLeafRwLocalDefsP(ref, sb))) {
		return []any{pn, cn, call, sym, st, ad}
	} else {
		return nil
	}
}

// Match `rt_ffi_write_i64` shape from store-block head `hd`: `ffo -(fvf)-> sbn, cn -> shared exit`.
func xaBeLeafRwR3wI64(ref any, an any, sbn any, hd any) any {
	ffo := nth(0, hd)
	call := nth(2, hd)
	st := nth(4, hd)
	ad := nth(5, hd)
	valV := xaBeLeafRwArg(call, 3)
	fvf := xaBeLeafRwR3wTagBr(ref, ffo, xaBeLeafRwVname(valV))
	shi := xaBeLeafRwDop(ref, xaBeLeafRwVname(nth(3, ad)), "l.sar")
	shOk := alAnd(
		shi,
		func() any {
			return alAnd(
				xaBeLeafRwImmP(xaBeLeafRwArg(shi, 1), 3),
				func() any {
					return xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(shi, 0)), xaBeLeafRwVname(valV))
				},
			)
		},
	)
	raw := func() any {
		if (alTruthy(fvf) &&
			alTruthy(shOk) &&
			alTruthy(xaBeLeafRwAddrSafeP(ref, an, sbn, ad, xaBeLeafRwArg(call, 1), xaBeLeafRwArg(call, 2)))) {
			return xaBeLeafRwR3wRaw(ref, an, ffo, "rt_ffi_write_i64", valV)
		} else {
			return nil
		}
	}()
	if alTruthy(raw) {
		return []any{ffo, sbn, st, xaBeLeafRwD0(shi), nil, alHead(raw), alTail(raw), fvf}
	} else {
		return nil
	}
}

// Match `rt_ffi_write_u64_be` shape from store-block head `hd`: `ffo -(fvf)-> ffv, c0; ffv -(ffq: fvw >= 0)-> sbn, c1 -> shared exit`.
func xaBeLeafRwR3wU64be(ref any, an any, sbn any, hd any) any {
	ffv := nth(0, hd)
	c1 := nth(1, hd)
	k1 := nth(2, hd)
	st := nth(4, hd)
	ad := nth(5, hd)
	ord := alGet(ref, "order")
	pc := alGet(ref, "pc")
	vb := func() any { if (pairp(ord) && (!(alEqual(ffv, alHead(ord)))) && alHas(pc, ffv) && (alGet(pc, ffv) == 1)) { return xaBeLeafRwBlk(ref, ffv) }; return nil }()
	vi := func() any { if (alTruthy(vb) && (xaBeLeafRbParams(vb) == nil)) { return xaBeLeafRbInsts(vb) }; return nil }()
	viOk := alAnd(
		pairp(vi),
		func() any {
			return alAnd(
				(alTail(vi) == nil),
				func() any {
					return alAnd(
						alEqual(xaBeLeafRwOp(alHead(vi)), "l.ge"),
						func() any {
							return alAnd(
								xaBeLeafRwImmP(xaBeLeafRwArg(alHead(vi), 1), 0),
								func() any {
									return alAnd(
										xaBeLeafRwVarP(alHead(xaAirTermArgs(xaBeLeafRbTerm(vb))), xaBeLeafRwD0(alHead(vi))),
										func() any {
											return xaBeLeafRwLocalDefsP(ref, vb)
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
	vrs := func() any { if alTruthy(viOk) { return xaBeLeafRwRefsTo(ref, ffv) }; return nil }()
	ffo := func() any { if (pairp(vrs) && (alTail(vrs) == nil) && (nth(1, alHead(vrs)) == 1)) { return nth(0, alHead(vrs)) }; return nil }()
	ob := func() any { if (alTruthy(ffo) && (!(alEqual(ffo, ffv))) && (!(alEqual(ffo, sbn)))) { return xaBeLeafRwBlk(ref, ffo) }; return nil }()
	ota := func() any { if (alTruthy(ob) && alEqual(xaBeLeafRwTop(ob), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(ob)) }; return nil }()
	c0 := func() any {
		if (alTruthy(ota) &&
			alEqual(nth(1, nth(1, ota)), ffv) &&
			(nth(2, nth(1, ota)) == nil) &&
			(nth(2, nth(2, ota)) == nil)) {
			return nth(1, nth(2, ota))
		} else {
			return nil
		}
	}()
	b0 := func() any {
		if (alTruthy(c0) &&
			(!(alEqual(c0, c1))) &&
			(!(alEqual(c0, sbn))) &&
			(!(alEqual(c0, ffv))) &&
			(!(alEqual(c0, alHead(ord)))) &&
			alTruthy(xaBeLeafRwSingleEntryP(ref, c0, ffo, 2))) {
			return xaBeLeafRwBlk(ref, c0)
		} else {
			return nil
		}
	}()
	k0 := func() any { if alTruthy(b0) { return xaBeLeafRwR3wColdCall(ref, b0) }; return nil }()
	valV := func() any {
		if (alTruthy(k0) &&
			alEqual(xaBeLeafRwRtSym(k0), "rt_ffi_write_u64_be") &&
			alEqual(xaBeLeafRwArg(k0, 1), xaBeLeafRwArg(k1, 1)) &&
			alEqual(xaBeLeafRwArg(k0, 3), xaBeLeafRwArg(k1, 3)) &&
			alTruthy(xaBeLeafRwR3wSameExitP(ref, xaBeLeafRbTerm(xaBeLeafRwBlk(ref, sbn)), xaBeLeafRbTerm(b0)))) {
			return xaBeLeafRwArg(k0, 3)
		} else {
			return nil
		}
	}()
	ffq := func() any {
		if (alTruthy(valV) &&
			alTruthy(xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(alHead(vi), 0)), xaBeLeafRwVname(valV)))) {
			return xaBeLeafRwD0(alHead(vi))
		} else {
			return nil
		}
	}()
	bsn := func() any { if alTruthy(ffq) { return xaBeLeafRwVname(nth(3, ad)) }; return nil }()
	bsi := func() any { if alTruthy(bsn) { return xaBeLeafRwDop(ref, bsn, "l.bswap") }; return nil }()
	bsd := func() any { if alTruthy(bsi) { return xaBeLeafRwDef(ref, bsn) }; return nil }()
	bsOk := alAnd(
		bsd,
		func() any {
			return (alEqual(alHead(bsd), sbn) && (xaBeLeafRwNuses(ref, bsn) == 1))
		},
	)
	shi := func() any { if alTruthy(bsOk) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(bsi, 0)), "l.shr") }; return nil }()
	shOk := alAnd(
		shi,
		func() any {
			return alAnd(
				xaBeLeafRwImmP(xaBeLeafRwArg(shi, 1), 3),
				func() any {
					return xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(shi, 0)), xaBeLeafRwVname(valV))
				},
			)
		},
	)
	fvf := func() any { if alTruthy(shOk) { return xaBeLeafRwR3wTagBr(ref, ffo, xaBeLeafRwVname(valV)) }; return nil }()
	raw := func() any {
		if (alTruthy(fvf) &&
			alTruthy(xaBeLeafRwAddrSafeP(ref, an, sbn, ad, xaBeLeafRwArg(k0, 1), xaBeLeafRwArg(k0, 2))) &&
			alTruthy(xaBeLeafRwAddrSafeP(ref, an, sbn, ad, xaBeLeafRwArg(k1, 1), xaBeLeafRwArg(k1, 2)))) {
			return xaBeLeafRwR3wRaw(ref, an, ffo, "rt_ffi_write_u64_be", valV)
		} else {
			return nil
		}
	}()
	if alTruthy(raw) {
		return []any{ffo, sbn, st, xaBeLeafRwD0(shi), bsi, alHead(raw), alTail(raw), alCons(ffq, fvf)}
	} else {
		return nil
	}
}

// Match `br (l.eq (l.and (l.val.bits vn) 7) 0)` at block ffo; returns `(fvf fvt fvw)` or nil.
func xaBeLeafRwR3wTagBr(ref any, ffo any, vn any) any {
	b := xaBeLeafRwBlk(ref, ffo)
	ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
	c := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	ci := xaBeLeafRwDop(ref, c, "l.eq")
	t1 := func() any { if (alTruthy(ci) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0))) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
	ti := xaBeLeafRwDop(ref, t1, "l.and")
	w := func() any { if (alTruthy(ti) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1), 7))) { return xaBeLeafRwVname(xaBeLeafRwArg(ti, 0)) }; return nil }()
	if (alTruthy(vn) && alTruthy(w) && alTruthy(xaBeLeafRwWordOfP(ref, w, vn))) {
		return []any{c, t1, w}
	} else {
		return nil
	}
}

// (R3w) Store-block-keyed wide-write collapse at store block `sbn`: replace the stored word directly by `raw_w`,
// fold `ffo` to `(jump sbn)`, prune the cold write copy(s) and dead value checks, and delete/log the now-dead
// `rt_w1d_u64_to_val`/`rt_w1d_i64_to_val` box. Supports private joins, shared multi-predecessor joins, and shared returns.
func xaBeLeafRwR3w(ref any, sbn any) any {
	hd := xaBeLeafRwR3wHead(ref, sbn)
	if (hd == nil) {
		return alSym("fail")
	} else {
		ra := xaBeLeafRwAn(ref)
		ref1 := alHead(ra)
		an := alTail(ra)
		m := func() any {
			if alEq(an, alSym("fail")) {
				return nil
			} else if alEqual(nth(3, hd), "rt_ffi_write_i64") {
				return xaBeLeafRwR3wI64(ref1, an, sbn, hd)
			} else {
				return xaBeLeafRwR3wU64be(ref1, an, sbn, hd)
			}
		}()
		if (m == nil) {
			return alSym("fail")
		} else {
			ffo := nth(0, m)
			st := nth(2, m)
			shn := nth(3, m)
			bsi := nth(4, m)
			rw := nth(5, m)
			boxn := nth(6, m)
			sw := nth(7, m)
			r1 := func() any {
				if alTruthy(bsi) {
					return xaBeLeafRwReplInst(
						ref1,
						sbn,
						bsi,
						xaAirMkInst(
							xaAirInstDsts(bsi),
							xaAirInstOp(bsi),
							[]any{[]any{alSym("var"), rw}},
							nil,
							xaAirInstSrc(bsi),
							xaAirInstAttrs(bsi),
						),
					)
				} else {
					return xaBeLeafRwReplInst(ref1, sbn, st, xaBeLeafRwR3wStoreReplVal(st, rw))
				}
			}()
			r2 := xaBeLeafRwPrune(
				xaBeLeafRwSetTerm(
					r1,
					ffo,
					xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), sbn, nil}}, nil, nil),
				),
			)
			r3 := xaBeLeafRwSweep(r2, alCons(shn, sw))
			r4 := func() any { if (xaBeLeafRwNuses(r3, boxn) == 0) { return xaBeLeafRwDelDef(r3, boxn, alSym("r3w")) }; return r3 }()
			return xaBeLeafRwDirty(xaBeLeafRwLog(r4, []any{alSym("r3w"), sbn}))
		}
	}
}

// (R5) `(ret (call.rt (sym rt_w1d_u64_to_val) r))` whose box is read only by that `ret` of a C `-> u64` export:
// return r (sort `i64-raw`, `rp = unsigned`), declining if r already carries conflicting `'signed` provenance.
func xaBeLeafRwR5(ref any, bn any) any {
	b := xaBeLeafRwBlk(ref, bn)
	ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "ret")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
	v := func() any { if (alTruthy(ta) && (alTail(ta) == nil)) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	ci := func() any { if alTruthy(v) { return xaBeLeafRwDinst(ref, v) }; return nil }()
	x := func() any {
		if (alTruthy(ci) &&
			alEqual(alGet(ref, "cret"), "u64") &&
			alEqual(xaBeLeafRwRtSym(ci), "rt_w1d_u64_to_val") &&
			(xaListLen(xaAirInstArgs(ci)) == 2) &&
			(xaBeLeafRwNuses(ref, v) == 1)) {
			return xaBeLeafRwArg(ci, 1)
		} else {
			return nil
		}
	}()
	xn := func() any { if alTruthy(x) { return xaBeLeafRwVname(x) }; return nil }()
	rp := alGet(ref, "rp")
	if ((xn == nil) || (alHas(rp, xn) && (!(alEq(alGet(rp, xn), alSym("unsigned")))))) {
		return alSym("fail")
	} else {
		return xaBeLeafRwDirty(
			xaBeLeafRwLog(
				alPut(xaBeLeafRwDelDef(
					xaBeLeafRwSetTerm(ref, bn, xaAirMkTerm("ret", []any{x}, nil, nil)),
					v,
					alSym("r5"),
				), "rp", alPut(rp, xn, alSym("unsigned"))),
				[]any{alSym("r5"), bn},
			),
		)
	}
}

// (R5u) Interval-proved fixnum lowering of `(= (dn val) (call.rt (sym rt_w1d_u64_to_val|rt_u64_to_val) x))`:
// when `U(x) <= 2^60 - 1`, the fast path ALWAYS returns `(l.fix.word (l.shl x 3))` (or `(h.const (i u))` for an
// immediate operand) without allocating (`rt_w1d_i64_to_val` stays hot per Section 3.4 / Test #5).
func xaBeLeafRwU64BoxSymP(s any) any {
	return (alEqual(s, "rt_w1d_u64_to_val") || alEqual(s, "rt_u64_to_val"))
}

func xaBeLeafRwR5u(ref any, dn any) any {
	d := xaBeLeafRwDef(ref, dn)
	ci := func() any { if (alTruthy(d) && (!(alEq(alTail(d), alSym("param"))))) { return alTail(d) }; return nil }()
	xo := func() any {
		if (alTruthy(ci) &&
			alTruthy(xaBeLeafRwU64BoxSymP(xaBeLeafRwRtSym(ci))) &&
			(xaListLen(xaAirInstArgs(ci)) == 2)) {
			return xaBeLeafRwArg(ci, 1)
		} else {
			return nil
		}
	}()
	xn := func() any { if alTruthy(xo) { return xaBeLeafRwVname(xo) }; return nil }()
	immU := func() any { if (alTruthy(xo) && pairp(xo) && alEq(alHead(xo), alSym("imm-i")) && numberp(nth(1, xo))) { return alTail(xaBeLeafIvWord(nth(1, xo))) }; return nil }()
	if ((!(immU == nil)) && (immU <= 1152921504606846975)) {
		r1 := xaBeLeafRwReplInst(
			ref,
			alHead(d),
			ci,
			xaBeLeafRwMk(dn, "val", "h.const", []any{[]any{alSym("imm-i"), immU}}),
		)
		return xaBeLeafRwDirty(xaBeLeafRwLog(r1, []any{alSym("r5u"), alHead(d), dn, "call.rt"}))
	} else if (!(alTruthy(xn) && alEqual(xaBeLeafRwTy(ref, xn), "i64"))) {
		return alSym("fail")
	} else {
		ra := xaBeLeafRwAn(ref)
		ref1 := alHead(ra)
		an := alTail(ra)
		av := func() any { if alEq(an, alSym("fail")) { return nil }; return xaBeLeafRwAv(an, alHead(d), xo) }()
		if ((av == nil) || (xaBeLeafIvUhi(av) > 1152921504606846975)) {
			return alSym("fail")
		} else {
			fr := xaBeLeafRwFresh(ref1, alCat(dn, "_fx"))
			sh := alHead(fr)
			i1 := xaBeLeafRwMk(sh, "i64", "l.shl", []any{xo, []any{alSym("imm-i"), 3}})
			i2 := xaBeLeafRwMk(dn, "val", "l.fix.word", []any{[]any{alSym("var"), sh}})
			r1 := xaBeLeafRwReplInstMany(alTail(fr), alHead(d), ci, []any{i1, i2})
			return xaBeLeafRwDirty(xaBeLeafRwLog(r1, []any{alSym("r5u"), alHead(d), dn, "call.rt"}))
		}
	}
}

// Non-negative fixnum or static `u64` BigInt constant operand `(h.const ...)` -> `(imm-i s64)`, else nil.
func xaBeLeafRwU64Const(ref any, n any) any {
	i := xaBeLeafRwDop(ref, n, "h.const")
	a0 := func() any { if (alTruthy(i) && alEqual(xaBeLeafRwDty(i), "val")) { return xaBeLeafRwArg(i, 0) }; return nil }()
	bigs := alGet(ref, "bigs")
	if (pairp(a0) &&
		alEq(alHead(a0), alSym("imm-i")) &&
		numberp(nth(1, a0)) &&
		(nth(1, a0) >= 0) &&
		(nth(1, a0) <= 1152921504606846975)) {
		return []any{alSym("imm-i"), nth(1, a0)}
	} else if (pairp(a0) &&
		alEq(alHead(a0), alSym("imm-data")) &&
		mapp(bigs) &&
		alHas(bigs, alStr(nth(1, a0)))) {
		b := alGet(bigs, alStr(nth(1, a0)))
		if (numberp(b) && (!f64p(b)) && (b >= 0) && (b <= alBigInt("18446744073709551615"))) {
			return []any{alSym("imm-i"), alHead(xaBeLeafIvWord(b))}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Collect all fresh `u64` box calls `dn = (call.rt rt_w1d_u64_to_val|rt_u64_to_val xo)` (variable `i64` or immediate
// `(imm-i s64)`) into map `dn -> xo`.
func xaBeLeafRwR5u64Boxes(ref any, ns any, m any) any {
	if (ns == nil) {
		return m
	} else {
		return xaBeLeafRwR5u64Boxes(
			ref,
			alTail(ns),
			xaBeLeafRwR5u64BoxesIs(ref, xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), m),
		)
	}
}

func xaBeLeafRwR5u64BoxesIs(ref any, is any, m any) any {
	if (is == nil) {
		return m
	} else {
		i := alHead(is)
		xo := func() any {
			if (alTruthy(xaBeLeafRwU64BoxSymP(xaBeLeafRwRtSym(i))) &&
				alEqual(xaBeLeafRwDty(i), "val") &&
				(xaListLen(xaAirInstArgs(i)) == 2)) {
				return xaBeLeafRwArg(i, 1)
			} else {
				return nil
			}
		}()
		nv := func() any {
			if (alTruthy(xo) &&
				alTruthy(xaBeLeafRwVname(xo)) &&
				alEqual(xaBeLeafRwTy(ref, xaBeLeafRwVname(xo)), "i64")) {
				return xo
			} else if (alTruthy(xo) &&
				pairp(xo) &&
				alEq(alHead(xo), alSym("imm-i")) &&
				numberp(nth(1, xo)) &&
				(!(f64p(nth(1, xo))))) {
				return []any{alSym("imm-i"), alHead(xaBeLeafIvWord(nth(1, xo)))}
			} else {
				return nil
			}
		}()
		return xaBeLeafRwR5u64BoxesIs(
			ref,
			alTail(is),
			func() any { if alTruthy(nv) { return alPut(m, xaBeLeafRwD0(i), nv) }; return m }(),
		)
	}
}

// Canonical raw `i64` operand of an admitted `u64` value relative to network `cm` and box map `bm`, or nil.
func xaBeLeafRwR5u64Op(ref any, cm any, bm any, o any) any {
	n := xaBeLeafRwVname(o)
	if (n == nil) {
		return nil
	} else if (alHas(cm, n) && alHas(bm, n)) {
		if alTruthy(xaBeLeafRwVname(alGet(bm, n))) {
			return alGet(bm, n)
		} else {
			return o
		}
	} else if alHas(cm, n) {
		return o
	} else {
		return xaBeLeafRwU64Const(ref, n)
	}
}

// Grow candidate `u64` network `cm` from boxes `bm`: adds `val` `l.select`s and non-entry `val` block params whose
// every incoming value is in `cm` or a non-negative fixnum constant.
func xaBeLeafRwR5u64Seed(ks any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaBeLeafRwR5u64Seed(alTail(ks), alPut(m, alHead(ks), alSym("box")))
	}
}

func xaBeLeafRwR5u64Grow(ref any, bm any, cm any) any {
	cm1 := xaBeLeafRwR5u64GrowNs(ref, bm, alGet(ref, "order"), cm)
	if (alLen(cm1) == alLen(cm)) {
		return cm
	} else {
		return xaBeLeafRwR5u64Grow(ref, bm, cm1)
	}
}

func xaBeLeafRwR5u64GrowNs(ref any, bm any, ns any, cm any) any {
	if (ns == nil) {
		return cm
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		c1 := xaBeLeafRwR5u64GrowIs(ref, bm, xaBeLeafRbInsts(b), cm)
		c2 := func() any { if alEqual(bn, alHead(alGet(ref, "order"))) { return c1 }; return xaBeLeafRwR5u64GrowPs(ref, bm, xaBeLeafRbParams(b), 0, xaBeLeafRwRefsTo(ref, bn), c1) }()
		return xaBeLeafRwR5u64GrowNs(ref, bm, alTail(ns), c2)
	}
}

func xaBeLeafRwR5u64GrowIs(ref any, bm any, is any, cm any) any {
	if (is == nil) {
		return cm
	} else if alTruthy(func() any {
		i := alHead(is)
		return alAnd(
			alEqual(xaBeLeafRwOp(i), "l.select"),
			func() any {
				return alAnd(
					alEqual(xaBeLeafRwDty(i), "val"),
					func() any {
						return alAnd(
							(!(alHas(cm, xaBeLeafRwD0(i)))),
							func() any {
								return alAnd(
									xaBeLeafRwR5u64Op(ref, cm, bm, xaBeLeafRwArg(i, 1)),
									func() any {
										return xaBeLeafRwR5u64Op(ref, cm, bm, xaBeLeafRwArg(i, 2))
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeLeafRwR5u64GrowIs(ref, bm, alTail(is), alPut(cm, xaBeLeafRwD0(alHead(is)), alSym("sel")))
	} else {
		return xaBeLeafRwR5u64GrowIs(ref, bm, alTail(is), cm)
	}
}

func xaBeLeafRwR5u64GrowPs(ref any, bm any, ps any, j any, rs any, cm any) any {
	if (ps == nil) {
		return cm
	} else if alTruthy(func() any {
		pn := alHead(alHead(ps))
		return alAnd(
			pairp(rs),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirVParamType(alHead(ps))), "val"),
					func() any {
						return alAnd(
							(!(alHas(cm, pn))),
							func() any {
								return alAnd(
									(xaBeLeafRwNuses(ref, pn) > 0),
									func() any {
										return xaBeLeafRwR5u64ArgsOkP(ref, cm, bm, rs, j)
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeLeafRwR5u64GrowPs(
			ref,
			bm,
			alTail(ps),
			alWrap((j + 1)),
			rs,
			alPut(cm, alHead(alHead(ps)), alSym("param")),
		)
	} else {
		return xaBeLeafRwR5u64GrowPs(ref, bm, alTail(ps), alWrap((j + 1)), rs, cm)
	}
}

func xaBeLeafRwR5u64ArgsOkP(ref any, cm any, bm any, rs any, j any) any {
	if (rs == nil) {
		return true
	} else if alTruthy(xaBeLeafRwR5u64Op(ref, cm, bm, nth(j, nth(2, alHead(rs))))) {
		return xaBeLeafRwR5u64ArgsOkP(ref, cm, bm, alTail(rs), j)
	} else {
		return nil
	}
}

// Match unsigned `< 0` comparison diamond headed by `hn` on `u64` carrier `v`: returns `(F C F_ref c tt w)` or nil.
func xaBeLeafRwU64Lt0Match(ref any, hn any, v any) any {
	h := xaBeLeafRwBlk(ref, hn)
	ta := func() any { if (alTruthy(h) && alEqual(xaBeLeafRwTop(h), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(h)) }; return nil }()
	c := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	ci := xaBeLeafRwDop(ref, c, "l.eq")
	tt := func() any { if (alTruthy(ci) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0))) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
	ti := xaBeLeafRwDop(ref, tt, "l.and")
	w := func() any { if (alTruthy(ti) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1), 7))) { return xaBeLeafRwVname(xaBeLeafRwArg(ti, 0)) }; return nil }()
	fn := func() any { if alTruthy(ta) { return nth(1, nth(1, ta)) }; return nil }()
	cn := func() any { if alTruthy(ta) { return nth(1, nth(2, ta)) }; return nil }()
	fb := func() any { if alTruthy(fn) { return xaBeLeafRwBlk(ref, fn) }; return nil }()
	cb := func() any { if alTruthy(cn) { return xaBeLeafRwBlk(ref, cn) }; return nil }()
	if (!(alTruthy(w) &&
		alTruthy(xaBeLeafRwWordOfP(ref, w, v)) &&
		alTruthy(fb) &&
		alTruthy(cb) &&
		(!(alEqual(fn, cn))) &&
		(nth(2, nth(1, ta)) == nil) &&
		(nth(2, nth(2, ta)) == nil) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, fn, hn, 1)) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, cn, hn, 2)) &&
		alTruthy(xaBeLeafRwColdP(cb)) &&
		alTruthy(xaBeLeafRwLocalDefsP(ref, fb)) &&
		alTruthy(xaBeLeafRwLocalDefsP(ref, cb)) &&
		alEqual(xaBeLeafRwTop(fb), "br") &&
		alEqual(xaBeLeafRwTop(cb), "br"))) {
		return nil
	} else {
		fis := xaBeLeafRbInsts(fb)
		fta := xaAirTermArgs(xaBeLeafRbTerm(fb))
		cis := xaBeLeafRbInsts(cb)
		cta := xaAirTermArgs(xaBeLeafRbTerm(cb))
		fOk := alAnd(
			pairp(fis),
			func() any {
				return alAnd(
					(alTail(fis) == nil),
					func() any {
						return alAnd(
							alEqual(xaBeLeafRwOp(alHead(fis)), "l.lt"),
							func() any {
								return alAnd(
									xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(alHead(fis), 0)), v),
									func() any {
										return alAnd(
											xaBeLeafRwImmP(xaBeLeafRwArg(alHead(fis), 1), 0),
											func() any {
												return xaBeLeafRwVarP(alHead(fta), xaBeLeafRwD0(alHead(fis)))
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
		cOk := alAnd(
			fOk,
			func() any {
				return alAnd(
					alEqual(nth(1, fta), nth(1, cta)),
					func() any {
						return alAnd(
							alEqual(nth(2, fta), nth(2, cta)),
							func() any {
								return xaBeLeafRwU64Lt0ColdP(ref, cis, cta, v)
							},
						)
					},
				)
			},
		)
		if alTruthy(cOk) {
			return []any{fn, cn, nth(2, fta), c, tt, w}
		} else {
			return nil
		}
	}
}

func xaBeLeafRwU64Lt0ColdP(ref any, cis any, cta any, v any) any {
	n := xaListLen(cis)
	i0 := func() any {
		if (n == 3) {
			return nth(0, cis)
		} else if (n == 4) {
			return nth(1, cis)
		} else {
			return nil
		}
	}()
	i1 := func() any {
		if (n == 3) {
			return nth(1, cis)
		} else if (n == 4) {
			return nth(2, cis)
		} else {
			return nil
		}
	}()
	i2 := func() any {
		if (n == 3) {
			return nth(2, cis)
		} else if (n == 4) {
			return nth(3, cis)
		} else {
			return nil
		}
	}()
	z := func() any {
		if (alTruthy(i0) &&
			alEqual(xaBeLeafRwRtSym(i0), "rt_b_lt") &&
			(xaListLen(xaAirInstArgs(i0)) == 3) &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i0, 1), v))) {
			return xaBeLeafRwVname(xaBeLeafRwArg(i0, 2))
		} else {
			return nil
		}
	}()
	zc := func() any { if alTruthy(z) { return xaBeLeafRwU64Const(ref, z) }; return nil }()
	c0Ok := ((n == 3) || ((n == 4) && alEqual(xaBeLeafRwD0(nth(0, cis)), z)))
	return alAnd(
		zc,
		func() any {
			return alAnd(
				(nth(1, zc) == 0),
				func() any {
					return alAnd(
						c0Ok,
						func() any {
							return alAnd(
								alEqual(xaBeLeafRwOp(i1), "l.val.bits"),
								func() any {
									return alAnd(
										xaBeLeafRwVarP(xaBeLeafRwArg(i1, 0), xaBeLeafRwD0(i0)),
										func() any {
											return alAnd(
												alEqual(xaBeLeafRwOp(i2), "l.ne"),
												func() any {
													return alAnd(
														alOr(
															alAnd(
																xaBeLeafRwVarP(xaBeLeafRwArg(i2, 0), xaBeLeafRwD0(i1)),
																func() any {
																	return xaBeLeafRwImmP(xaBeLeafRwArg(i2, 1), 7)
																},
															),
															func() any {
																return alAnd(
																	xaBeLeafRwVarP(xaBeLeafRwArg(i2, 1), xaBeLeafRwD0(i1)),
																	func() any {
																		return xaBeLeafRwImmP(xaBeLeafRwArg(i2, 0), 7)
																	},
																)
															},
														),
														func() any {
															return xaBeLeafRwVarP(alHead(cta), xaBeLeafRwD0(i2))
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

// Match positive-fixnum `rt_mod2` diamond headed by `hn` on `u64` carrier `v` under analysis `an`:
// `hn` tests `((w_v | w_d) & 7) == 0` -> `(fn, cn)` where `fn` is either the fast `l.srem` block jumping to `jn`
// (2-arm) OR a zero-test block `(br (l.ne wd 0) fn2 cn2)` preserved by `keep-w2` (3-arm, both `fn2` and cold `cn2`
// jumping to `jn`), `d` proven positive fixnum (`Z(d) && lo(d) >= 8`) with W1 constant or W2 witness.
// Returns `(dead-blks jn d k-or-nil c tt mv wv)` or nil.
func xaBeLeafRwU64ModMatch(ref any, an any, hn any, v any) any {
	h := xaBeLeafRwBlk(ref, hn)
	ta := func() any { if (alTruthy(h) && alEqual(xaBeLeafRwTop(h), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(h)) }; return nil }()
	c := func() any { if alTruthy(ta) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	ci := xaBeLeafRwDop(ref, c, "l.eq")
	tt := func() any { if (alTruthy(ci) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0))) { return xaBeLeafRwVname(xaBeLeafRwArg(ci, 0)) }; return nil }()
	ti := xaBeLeafRwDop(ref, tt, "l.and")
	mv := func() any { if (alTruthy(ti) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1), 7))) { return xaBeLeafRwVname(xaBeLeafRwArg(ti, 0)) }; return nil }()
	oi := xaBeLeafRwDop(ref, mv, "l.or")
	directP := alAnd(
		(oi == nil),
		func() any {
			return alAnd(mv, func() any { return xaBeLeafRwWordOfP(ref, mv, v) })
		},
	)
	fn := func() any { if alTruthy(ta) { return nth(1, nth(1, ta)) }; return nil }()
	cn := func() any { if alTruthy(ta) { return nth(1, nth(2, ta)) }; return nil }()
	fb := func() any { if alTruthy(fn) { return xaBeLeafRwBlk(ref, fn) }; return nil }()
	cb := func() any { if alTruthy(cn) { return xaBeLeafRwBlk(ref, cn) }; return nil }()
	if (!((alTruthy(oi) || alTruthy(directP)) &&
		alTruthy(fb) &&
		alTruthy(cb) &&
		(!(alEqual(fn, cn))) &&
		(nth(2, nth(1, ta)) == nil) &&
		(nth(2, nth(2, ta)) == nil) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, fn, hn, 1)) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, cn, hn, 2)) &&
		alTruthy(xaBeLeafRwColdP(cb)) &&
		alTruthy(xaBeLeafRwLocalDefsP(ref, fb)) &&
		alTruthy(xaBeLeafRwLocalDefsP(ref, cb)))) {
		return nil
	} else {
		call := xaBeLeafRwU64ModCold(ref, cb, v)
		dn := func() any { if alTruthy(call) { return xaBeLeafRwVname(xaBeLeafRwArg(call, 2)) }; return nil }()
		jn := func() any { if alTruthy(call) { return xaBeLeafRwJumpTgt(xaBeLeafRbTerm(cb), xaBeLeafRwD0(call)) }; return nil }()
		jb := func() any { if alTruthy(jn) { return xaBeLeafRwBlk(ref, jn) }; return nil }()
		o0 := func() any { if alTruthy(oi) { return xaBeLeafRwVname(xaBeLeafRwArg(oi, 0)) }; return nil }()
		o1 := func() any { if alTruthy(oi) { return xaBeLeafRwVname(xaBeLeafRwArg(oi, 1)) }; return nil }()
		wv := func() any {
			if alTruthy(directP) {
				return mv
			} else if (alTruthy(xaBeLeafRwWordOfP(ref, o0, v)) && alTruthy(xaBeLeafRwWordOfP(ref, o1, dn))) {
				return o0
			} else if (alTruthy(xaBeLeafRwWordOfP(ref, o1, v)) && alTruthy(xaBeLeafRwWordOfP(ref, o0, dn))) {
				return o1
			} else {
				return nil
			}
		}()
		wd := func() any {
			if (!alTruthy(wv)) {
				return nil
			} else if alTruthy(directP) {
				return alOr(
					xaBeLeafRwU64ModFindWd(xaBeLeafRbInsts(h), dn),
					func() any {
						return xaBeLeafRwU64ModFindWdDom(ref, an, hn, dn)
					},
				)
			} else {
				if alEqual(wv, o0) {
					return o1
				} else {
					return o0
				}
			}
		}()
		avd := func() any { if (alTruthy(dn) && (!(alEq(an, alSym("fail"))))) { return xaBeLeafRwAv(an, hn, []any{alSym("var"), dn}) }; return nil }()
		dc := func() any { if alTruthy(dn) { return xaBeLeafRwU64Const(ref, dn) }; return nil }()
		dk := func() any { if (alTruthy(dc) && (nth(1, dc) >= 1)) { return nth(1, dc) }; return nil }()
		witOk := alAnd(
			avd,
			func() any {
				return alAnd(
					xaBeLeafIvZ(avd),
					func() any {
						return ((xaBeLeafIvLo(avd) >= 8) && ((!(dk == nil)) || (!(wd == nil))))
					},
				)
			},
		)
		arms := func() any { if (alTruthy(wv) && alTruthy(witOk) && alTruthy(jb) && (xaListLen(xaBeLeafRbParams(jb)) == 1)) { return xaBeLeafRwU64ModArms(ref, fn, fb, cn, jn, v, dn, dk) }; return nil }()
		if alTruthy(arms) {
			return []any{
				arms,
				jn,
				dn,
				dk,
				c,
				tt,
				func() any { if alTruthy(directP) { return nil }; return mv }(),
				wv,
			}
		} else {
			return nil
		}
	}
}

func xaBeLeafRwU64ModFindWd(is any, dn any) any {
	if (is == nil) {
		return nil
	} else if (alEqual(xaBeLeafRwOp(alHead(is)), "l.val.bits") &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(alHead(is), 0), dn))) {
		return xaBeLeafRwD0(alHead(is))
	} else {
		return xaBeLeafRwU64ModFindWd(alTail(is), dn)
	}
}

// Find an LICM-hoisted dominating `(l.val.bits dn)` with a W2 nonzero witness at `hn`, or nil.
func xaBeLeafRwU64ModFindWdDom(ref any, an any, hn any, dn any) any {
	hbi := func() any { if (alEq(an, alSym("fail")) || (dn == nil)) { return nil }; return xaBeLeafIvBidx(an, hn) }()
	if (hbi == nil) {
		return nil
	} else {
		return xaBeLeafRwU64ModFwdLoop(ref, an, hn, hbi, alGet(an, "idom"), xaBeLeafRwSites(ref, dn))
	}
}

func xaBeLeafRwU64ModFwdLoop(ref any, an any, hn any, hbi any, idom any, ss any) any {
	if (ss == nil) {
		return nil
	} else {
		s := alHead(ss)
		i := nth(2, s)
		dbi := xaBeLeafIvBidx(an, nth(0, s))
		w := func() any {
			if (alEq(nth(1, s), alSym("inst")) &&
				alEqual(xaBeLeafRwOp(i), "l.val.bits") &&
				alTruthy(dbi) &&
				alTruthy(xaBeLeafIvDomP(idom, dbi, hbi))) {
				return xaBeLeafRwD0(i)
			} else {
				return nil
			}
		}()
		if alTruthy(w) {
			return w
		} else {
			return xaBeLeafRwU64ModFwdLoop(ref, an, hn, hbi, idom, alTail(ss))
		}
	}
}

// Follow up to `fuel` single-entry pure 0-arg `jump` hops from `(cur . acc)` before matching the fast `l.srem` arm.
func xaBeLeafRwU64ModArms(ref any, fn any, fb any, cn any, jn any, v any, dn any, dk any) any {
	return xaBeLeafRwU64ModHop(ref, fn, fb, cn, jn, v, dn, dk, nil, 4)
}

func xaBeLeafRwU64ModHop(ref any, fn any, fb any, cn any, jn any, v any, dn any, dk any, trail any, fuel any) any {
	top := xaBeLeafRwTop(fb)
	jrefs := xaListLen(xaBeLeafRwRefsTo(ref, jn))
	if (alEqual(top, "jump") && (jrefs == 2)) {
		fta := xaAirTermArgs(xaBeLeafRbTerm(fb))
		tgt := func() any { if (pairp(fta) && pairp(alHead(fta)) && alEq(alHead(alHead(fta)), alSym("blk-ref"))) { return nth(1, alHead(fta)) }; return nil }()
		targs := func() any { if alTruthy(tgt) { return nth(2, alHead(fta)) }; return nil }()
		if (alEqual(tgt, jn) && (xaListLen(targs) == 1)) {
			fm := xaBeLeafRwU64ModFastEq(ref, alHead(targs), v, dn, dk)
			if (alTruthy(fm) && alTruthy(xaBeLeafRwU64ModFastOkP(xaBeLeafRbInsts(fb), alTail(fm)))) {
				return xaAppendFast(reverse(alCons(fn, trail)), []any{cn})
			} else {
				return nil
			}
		} else if (alTruthy(tgt) &&
			(targs == nil) &&
			(fuel > 0) &&
			(!(alEqual(tgt, cn))) &&
			(!(alTruthy(member(tgt, trail)))) &&
			alTruthy(xaBeLeafRwSingleEntryP(ref, tgt, fn, 0)) &&
			alTruthy(xaBeLeafRwAllPureP(xaBeLeafRbInsts(fb))) &&
			alTruthy(xaBeLeafRwLocalDefsP(ref, fb))) {
			tb := xaBeLeafRwBlk(ref, tgt)
			if (alTruthy(tb) && (!alTruthy(xaBeLeafRwColdP(tb))) && alTruthy(xaBeLeafRwLocalDefsP(ref, tb))) {
				return xaBeLeafRwU64ModHop(ref, tgt, tb, cn, jn, v, dn, dk, alCons(fn, trail), alWrap((fuel - 1)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(top, "br") && (jrefs == 3) && alTruthy(xaBeLeafRwAllPureP(xaBeLeafRbInsts(fb)))) {
		fta := xaAirTermArgs(xaBeLeafRbTerm(fb))
		c2v := func() any { if pairp(fta) { return xaBeLeafRwVname(alHead(fta)) }; return nil }()
		c2i := xaBeLeafRwDop(ref, c2v, "l.ne")
		nzOk := alAnd(
			c2i,
			func() any {
				return alOr(
					alAnd(
						xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(c2i, 0)), dn),
						func() any {
							return xaBeLeafRwImmP(xaBeLeafRwArg(c2i, 1), 0)
						},
					),
					func() any {
						return alAnd(
							xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(c2i, 1)), dn),
							func() any {
								return xaBeLeafRwImmP(xaBeLeafRwArg(c2i, 0), 0)
							},
						)
					},
				)
			},
		)
		f2 := nth(1, nth(1, fta))
		c2 := nth(1, nth(2, fta))
		fb2 := xaBeLeafRwBlk(ref, f2)
		cb2 := xaBeLeafRwBlk(ref, c2)
		k2 := func() any { if (alTruthy(nzOk) && alTruthy(cb2) && alTruthy(xaBeLeafRwColdP(cb2))) { return xaBeLeafRwU64ModCold(ref, cb2, v) }; return nil }()
		fchain := func() any {
			if (alTruthy(k2) &&
				alTruthy(fb2) &&
				(!alTruthy(xaBeLeafRwColdP(fb2))) &&
				(!(alEqual(f2, c2))) &&
				(!(alEqual(c2, cn))) &&
				(nth(2, nth(1, fta)) == nil) &&
				(nth(2, nth(2, fta)) == nil) &&
				alTruthy(xaBeLeafRwSingleEntryP(ref, f2, fn, 1)) &&
				alTruthy(xaBeLeafRwSingleEntryP(ref, c2, fn, 2)) &&
				alTruthy(xaBeLeafRwLocalDefsP(ref, fb2)) &&
				alTruthy(xaBeLeafRwLocalDefsP(ref, cb2)) &&
				alEqual(xaBeLeafRwVname(xaBeLeafRwArg(k2, 2)), dn) &&
				alEqual(xaBeLeafRwJumpTgt(xaBeLeafRbTerm(cb2), xaBeLeafRwD0(k2)), jn)) {
				return xaBeLeafRwU64ModFchain(ref, f2, fb2, cn, c2, jn, v, dn, dk, nil, 4)
			} else {
				return nil
			}
		}()
		if alTruthy(fchain) {
			return xaAppendFast(reverse(alCons(fn, trail)), xaAppendFast(fchain, []any{cn, c2}))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Follow up to `fuel` single-entry pure 0-arg jump hops on the 3-arm inner fast branch and verify exact mod equivalence.
func xaBeLeafRwU64ModFchain(ref any, fn any, fb any, cn any, c2 any, jn any, v any, dn any, dk any, trail any, fuel any) any {
	if (!(alEqual(xaBeLeafRwTop(fb), "jump"))) {
		return nil
	} else {
		fta := xaAirTermArgs(xaBeLeafRbTerm(fb))
		tgt := func() any { if (pairp(fta) && pairp(alHead(fta)) && alEq(alHead(alHead(fta)), alSym("blk-ref"))) { return nth(1, alHead(fta)) }; return nil }()
		targs := func() any { if alTruthy(tgt) { return nth(2, alHead(fta)) }; return nil }()
		if (alEqual(tgt, jn) && (xaListLen(targs) == 1)) {
			fm := xaBeLeafRwU64ModFastEq(ref, alHead(targs), v, dn, dk)
			if (alTruthy(fm) && alTruthy(xaBeLeafRwU64ModFastOkP(xaBeLeafRbInsts(fb), alTail(fm)))) {
				return reverse(alCons(fn, trail))
			} else {
				return nil
			}
		} else if (alTruthy(tgt) &&
			(targs == nil) &&
			(fuel > 0) &&
			(!(alEqual(tgt, cn))) &&
			(!(alEqual(tgt, c2))) &&
			(!(alTruthy(member(tgt, trail)))) &&
			alTruthy(xaBeLeafRwSingleEntryP(ref, tgt, fn, 0)) &&
			alTruthy(xaBeLeafRwAllPureP(xaBeLeafRbInsts(fb))) &&
			alTruthy(xaBeLeafRwLocalDefsP(ref, fb))) {
			tb := xaBeLeafRwBlk(ref, tgt)
			if (alTruthy(tb) && (!alTruthy(xaBeLeafRwColdP(tb))) && alTruthy(xaBeLeafRwLocalDefsP(ref, tb))) {
				return xaBeLeafRwU64ModFchain(
					ref,
					tgt,
					tb,
					cn,
					c2,
					jn,
					v,
					dn,
					dk,
					alCons(fn, trail),
					alWrap((fuel - 1)),
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

func xaBeLeafRwU64ModCold(ref any, cb any, v any) any {
	cis := xaBeLeafRbInsts(cb)
	if (pairp(cis) &&
		(alTail(cis) == nil) &&
		alEqual(xaBeLeafRwRtSym(alHead(cis)), "rt_mod2") &&
		(xaListLen(xaAirInstArgs(alHead(cis))) == 3) &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(alHead(cis), 1), v))) {
		return alHead(cis)
	} else if (pairp(cis) &&
		pairp(alTail(cis)) &&
		(alTail(alTail(cis)) == nil) &&
		alEqual(xaBeLeafRwRtSym(nth(1, cis)), "rt_mod2") &&
		(xaListLen(xaAirInstArgs(nth(1, cis))) == 3) &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(nth(1, cis), 1), v)) &&
		alTruthy(xaBeLeafRwU64Const(ref, xaBeLeafRwD0(alHead(cis)))) &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(nth(1, cis), 2), xaBeLeafRwD0(alHead(cis))))) {
		return nth(1, cis)
	} else {
		return nil
	}
}

// Verify every instruction in the fast mod arm is pure or the single matched `l.srem` destination `srem-nm`.
func xaBeLeafRwU64ModFastOkP(is any, sremNm any) any {
	if (is == nil) {
		return true
	} else if alTruthy(xaBeLeafRwPureP(alHead(is))) {
		return xaBeLeafRwU64ModFastOkP(alTail(is), sremNm)
	} else if (alTruthy(sremNm) &&
		alEqual(xaBeLeafRwOp(alHead(is)), "l.srem") &&
		alEqual(xaBeLeafRwD0(alHead(is)), sremNm)) {
		return xaBeLeafRwU64ModFastOkP(alTail(is), sremNm)
	} else {
		return nil
	}
}

// True when operand o unboxes fixnum carrier nm via `(l.sar w 3)` on a word of nm.
func xaBeLeafRwU64ModUnboxP(ref any, o any, nm any) any {
	si := xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "l.sar")
	return alAnd(
		si,
		func() any {
			return alAnd(
				xaBeLeafRwImmP(xaBeLeafRwArg(si, 1), 3),
				func() any {
					return xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(si, 0)), nm)
				},
			)
		},
	)
}

// True when operand o is the exact unboxed divisor for `(dn, dk)`: `(l.sar wd 3)` or constant `dk`.
func xaBeLeafRwU64ModDivOpP(ref any, o any, dn any, dk any) any {
	return alOr(
		xaBeLeafRwU64ModUnboxP(ref, o, dn),
		func() any {
			return alAnd((!(dk == nil)), func() any { return xaBeLeafRwU64ModImmkP(ref, o, dk) })
		},
	)
}

// Return the signed 64-bit immediate value of operand o, or nil.
func xaBeLeafRwU64ModImm(o any) any {
	w := xaBeLeafIvImmw(o)
	if alTruthy(w) {
		return alHead(w)
	} else {
		return nil
	}
}

// True when `flr` matches `rem + adj` for constant or variable positive-divisor floored-mod sign adjustment.
func xaBeLeafRwU64ModAdjP(ref any, rem any, adj any, dn any, dk any) any {
	ai := xaBeLeafRwDop(ref, adj, "l.and")
	a0 := func() any { if alTruthy(ai) { return xaBeLeafRwArg(ai, 0) }; return nil }()
	a1 := func() any { if alTruthy(ai) { return xaBeLeafRwArg(ai, 1) }; return nil }()
	if (ai == nil) {
		return nil
	} else {
		return alOr(
			alAnd(
				xaBeLeafRwU64ModDivOpP(ref, a1, dn, dk),
				func() any {
					return xaBeLeafRwU64ModMaskP(ref, xaBeLeafRwVname(a0), rem, a1, dn, dk)
				},
			),
			func() any {
				return alAnd(
					xaBeLeafRwU64ModDivOpP(ref, a0, dn, dk),
					func() any {
						return xaBeLeafRwU64ModMaskP(ref, xaBeLeafRwVname(a1), rem, a0, dn, dk)
					},
				)
			},
		)
	}
}

// True when `mn` is the constant-divisor mask `(l.sar rem 63)` or variable-divisor mask `(((rem ^ sign) - sign) >> 63)`
// (accepting both `(l.sar bu 63)` and `-O2`-folded `(l.sar wd 63)` since `sign(wd >> 3) == sign(wd)`).
func xaBeLeafRwU64ModMaskP(ref any, mn any, rem any, bu any, dn any, dk any) any {
	mi := xaBeLeafRwDop(ref, mn, "l.sar")
	if (!(alTruthy(mi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(mi, 1), 63)))) {
		return nil
	} else {
		src := xaBeLeafRwVname(xaBeLeafRwArg(mi, 0))
		di := xaBeLeafRwDop(ref, src, "l.sub")
		flp := func() any { if alTruthy(di) { return xaBeLeafRwVname(xaBeLeafRwArg(di, 0)) }; return nil }()
		sgn := func() any { if alTruthy(di) { return xaBeLeafRwVname(xaBeLeafRwArg(di, 1)) }; return nil }()
		fi := xaBeLeafRwDop(ref, flp, "l.xor")
		si := xaBeLeafRwDop(ref, sgn, "l.sar")
		return alOr(
			alEqual(src, rem),
			func() any {
				return alAnd(
					fi,
					func() any {
						return alAnd(
							si,
							func() any {
								return alAnd(
									xaBeLeafRwImmP(xaBeLeafRwArg(si, 1), 63),
									func() any {
										return alAnd(
											alOr(
												alEqual(xaBeLeafRwArg(si, 0), bu),
												func() any {
													return xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(si, 0)), dn)
												},
											),
											func() any {
												return alOr(
													alAnd(
														xaBeLeafRwVarP(xaBeLeafRwArg(fi, 0), rem),
														func() any {
															return xaBeLeafRwVarP(xaBeLeafRwArg(fi, 1), sgn)
														},
													),
													func() any {
														return alAnd(
															xaBeLeafRwVarP(xaBeLeafRwArg(fi, 1), rem),
															func() any {
																return xaBeLeafRwVarP(xaBeLeafRwArg(fi, 0), sgn)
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

// Strip optional floored-mod sign adjustment from `flrn`, returning the underlying truncated-remainder SSA name.
func xaBeLeafRwU64ModUnfloor(ref any, flrn any, dn any, dk any) any {
	ai := xaBeLeafRwDop(ref, flrn, "l.add")
	if (ai == nil) {
		return flrn
	} else {
		n0 := xaBeLeafRwVname(xaBeLeafRwArg(ai, 0))
		n1 := xaBeLeafRwVname(xaBeLeafRwArg(ai, 1))
		if (alTruthy(n0) && alTruthy(n1) && alTruthy(xaBeLeafRwU64ModAdjP(ref, n0, n1, dn, dk))) {
			return n0
		} else if (alTruthy(n0) && alTruthy(n1) && alTruthy(xaBeLeafRwU64ModAdjP(ref, n1, n0, dn, dk))) {
			return n1
		} else {
			return flrn
		}
	}
}

// True when `qd` matches the `-O2` power-of-2 strength-reduced quotient `q << p` for `au srem dk` (`dk = 2^p >= 2`).
func xaBeLeafRwU64ModSrPow2P(ref any, qd any, au any, dk any) any {
	sh := xaBeLeafRwDop(ref, qd, "l.shl")
	p := func() any { if alTruthy(sh) { return xaBeLeafIvShcnt(xaBeLeafRwArg(sh, 1)) }; return nil }()
	qi := func() any { if (alTruthy(p) && (p >= 1) && (p <= 59) && (dk == xaBeLeafIvPow2(p))) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(sh, 0)), "l.sar") }; return nil }()
	ai := func() any { if (alTruthy(qi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(qi, 1), p))) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(qi, 0)), "l.add") }; return nil }()
	bias := func() any {
		if (ai == nil) {
			return nil
		} else if alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(ai, 0), au)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ai, 1))
		} else if alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(ai, 1), au)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ai, 0))
		} else {
			return nil
		}
	}()
	bi := xaBeLeafRwDop(ref, bias, "l.shr")
	if (bi == nil) {
		return nil
	} else if (p == 1) {
		return alAnd(
			xaBeLeafRwVarP(xaBeLeafRwArg(bi, 0), au),
			func() any {
				return xaBeLeafRwImmP(xaBeLeafRwArg(bi, 1), 63)
			},
		)
	} else {
		si := xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(bi, 0)), "l.sar")
		return alAnd(
			si,
			func() any {
				return alAnd(
					xaBeLeafRwImmP(xaBeLeafRwArg(bi, 1), alWrap((64 - p))),
					func() any {
						return alAnd(
							xaBeLeafRwVarP(xaBeLeafRwArg(si, 0), au),
							func() any {
								return xaBeLeafRwImmP(xaBeLeafRwArg(si, 1), 63)
							},
						)
					},
				)
			},
		)
	}
}

// True when `qd` matches the `-O2` signed Granlund-Montgomery strength-reduced `q * dk` for `0 <= au <= 2^60 - 1`.
func xaBeLeafRwU64ModSrGmP(ref any, qd any, au any, dk any) any {
	mi := xaBeLeafRwDop(ref, qd, "l.mul")
	q := func() any {
		if (mi == nil) {
			return xaBeLeafRwU64ModShlkQ(ref, qd, dk)
		} else if alTruthy(xaBeLeafRwU64ModImmkP(ref, xaBeLeafRwArg(mi, 1), dk)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(mi, 0))
		} else if alTruthy(xaBeLeafRwU64ModImmkP(ref, xaBeLeafRwArg(mi, 0), dk)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(mi, 1))
		} else {
			return nil
		}
	}()
	qi := xaBeLeafRwDop(ref, q, "l.add")
	v2 := func() any { if alTruthy(qi) { return xaBeLeafRwU64ModGmStripSgn(ref, xaBeLeafRwArg(qi, 0), xaBeLeafRwArg(qi, 1), au) }; return nil }()
	si := xaBeLeafRwDop(ref, v2, "l.sar")
	s := func() any { if alTruthy(si) { return xaBeLeafIvShcnt(xaBeLeafRwArg(si, 1)) }; return 0 }()
	v1 := func() any { if (alTruthy(si) && (!(s == nil)) && (s >= 1)) { return xaBeLeafRwVname(xaBeLeafRwArg(si, 0)) }; return v2 }()
	shn := func() any { if (alTruthy(si) && (!(s == nil)) && (s >= 1)) { return s }; return 0 }()
	ai := xaBeLeafRwDop(ref, v1, "l.add")
	t0 := func() any {
		if (ai == nil) {
			return v1
		} else if alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(ai, 1), au)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ai, 0))
		} else if alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(ai, 0), au)) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ai, 1))
		} else {
			return nil
		}
	}()
	addP := ((!(ai == nil)) && (!(t0 == nil)))
	hi := xaBeLeafRwDop(ref, t0, "l.mulh")
	ms := func() any {
		if (hi == nil) {
			return nil
		} else if alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(hi, 0), au)) {
			return xaBeLeafRwU64ModImm(xaBeLeafRwArg(hi, 1))
		} else if alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(hi, 1), au)) {
			return xaBeLeafRwU64ModImm(xaBeLeafRwArg(hi, 0))
		} else {
			return nil
		}
	}()
	if ((!(ms == nil)) && alEq(addP, (ms < 0))) {
		m := func() any { if alTruthy(addP) { return (ms + xaBeLeafIvP64()) }; return ms }()
		p := xaBeLeafIvPow2(alWrap((64 + shn)))
		md := (m * dk)
		return ((m > 0) &&
			(md >= p) &&
			(((xaBeLeafIvFdiv(1152921504606846975, dk) * (md - p)) + ((dk - 1) * m)) < p))
	} else {
		return nil
	}
}

// True when operand o is the constant dk: `(imm-i dk)` or an `-O2` wide-constant materialization `(l.add (i dk) (i 0))`.
func xaBeLeafRwU64ModImmkP(ref any, o any, dk any) any {
	return alOr(
		xaBeLeafRwImmP(o, dk),
		func() any {
			return func() any {
				ci := xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "l.add")
				return alAnd(
					ci,
					func() any {
						return alOr(
							alAnd(
								xaBeLeafRwImmP(xaBeLeafRwArg(ci, 0), dk),
								func() any {
									return xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), 0)
								},
							),
							func() any {
								return alAnd(
									xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1), dk),
									func() any {
										return xaBeLeafRwImmP(xaBeLeafRwArg(ci, 0), 0)
									},
								)
							},
						)
					},
				)
			}()
		},
	)
}

// Quotient q of `-O2` strength-reduced `q * dk`: `(l.sub (l.shl q k) q)` for `dk = 2^k - 1` or `(l.add (l.shl q k) q)` for `dk = 2^k + 1`.
func xaBeLeafRwU64ModShlkQ(ref any, qd any, dk any) any {
	si := xaBeLeafRwDop(ref, qd, "l.sub")
	ai := func() any { if alTruthy(si) { return nil }; return xaBeLeafRwDop(ref, qd, "l.add") }()
	if alTruthy(si) {
		sh := xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(si, 0)), "l.shl")
		k := func() any { if alTruthy(sh) { return xaBeLeafIvShcnt(xaBeLeafRwArg(sh, 1)) }; return nil }()
		q := func() any { if alTruthy(sh) { return xaBeLeafRwVname(xaBeLeafRwArg(sh, 0)) }; return nil }()
		if (alTruthy(k) &&
			alTruthy(q) &&
			(k >= 2) &&
			(k <= 60) &&
			(dk == (xaBeLeafIvPow2(k) - 1)) &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(si, 1), q))) {
			return q
		} else {
			return nil
		}
	} else if alTruthy(ai) {
		s0 := xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(ai, 0)), "l.shl")
		s1 := xaBeLeafRwDop(ref, xaBeLeafRwVname(xaBeLeafRwArg(ai, 1)), "l.shl")
		sh := func() any { if alTruthy(s0) { return s0 }; return s1 }()
		oth := func() any { if alTruthy(s0) { return xaBeLeafRwArg(ai, 1) }; return xaBeLeafRwArg(ai, 0) }()
		k := func() any { if alTruthy(sh) { return xaBeLeafIvShcnt(xaBeLeafRwArg(sh, 1)) }; return nil }()
		q := func() any { if alTruthy(sh) { return xaBeLeafRwVname(xaBeLeafRwArg(sh, 0)) }; return nil }()
		if (alTruthy(k) &&
			alTruthy(q) &&
			(k >= 1) &&
			(k <= 59) &&
			(dk == (xaBeLeafIvPow2(k) + 1)) &&
			alTruthy(xaBeLeafRwVarP(oth, q))) {
			return q
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Strip `+ (l.shr au 63)` from `(l.add o0 o1)` (either order), returning the sibling var name or nil.
func xaBeLeafRwU64ModGmStripSgn(ref any, o0 any, o1 any, au any) any {
	i0 := xaBeLeafRwDop(ref, xaBeLeafRwVname(o0), "l.shr")
	i1 := xaBeLeafRwDop(ref, xaBeLeafRwVname(o1), "l.shr")
	if (alTruthy(i1) &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i1, 0), au)) &&
		alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i1, 1), 63))) {
		return xaBeLeafRwVname(o0)
	} else if (alTruthy(i0) &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i0, 0), au)) &&
		alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i0, 1), 63))) {
		return xaBeLeafRwVname(o1)
	} else {
		return nil
	}
}

// Strictly verify fast-arm join operand `arg0` computes exact reboxed `(v mod d)` for non-negative fixnum `v` and
// positive fixnum `(dn, dk)`: returns `(t . srem-name-or-nil)` or nil.
func xaBeLeafRwU64ModFastEq(ref any, arg0 any, v any, dn any, dk any) any {
	rv := xaBeLeafRwVname(arg0)
	fwi := xaBeLeafRwDop(ref, rv, "l.fix.word")
	hc := func() any { if alTruthy(fwi) { return nil }; return xaBeLeafRwU64Const(ref, rv) }()
	if (rv == nil) {
		return nil
	} else if ((!(dk == nil)) &&
		(dk == 1) &&
		((alTruthy(fwi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(fwi, 0), 0))) ||
			(alTruthy(hc) && (nth(1, hc) == 0)))) {
		return alCons(true, nil)
	} else if (fwi == nil) {
		return nil
	} else {
		fwn := xaBeLeafRwVname(xaBeLeafRwArg(fwi, 0))
		p2Ok := alAnd(
			(!(dk == nil)),
			func() any {
				return alAnd(
					(dk >= 2),
					func() any {
						return alAnd(
							(xaBeLeafIvBcm((dk - 1), 0) == (dk - 1)),
							func() any {
								return func() any {
									andi := xaBeLeafRwDop(ref, fwn, "l.and")
									msk := (8 * (dk - 1))
									return alAnd(
										andi,
										func() any {
											return alOr(
												alAnd(
													xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(andi, 0)), v),
													func() any {
														return xaBeLeafRwImmP(xaBeLeafRwArg(andi, 1), msk)
													},
												),
												func() any {
													return alAnd(
														xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(andi, 1)), v),
														func() any {
															return xaBeLeafRwImmP(xaBeLeafRwArg(andi, 0), msk)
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
		shi := func() any { if alTruthy(p2Ok) { return nil }; return xaBeLeafRwDop(ref, fwn, "l.shl") }()
		flrn := func() any { if (alTruthy(shi) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(shi, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(shi, 0)) }; return nil }()
		remn := func() any { if alTruthy(flrn) { return xaBeLeafRwU64ModUnfloor(ref, flrn, dn, dk) }; return nil }()
		sri := xaBeLeafRwDop(ref, remn, "l.srem")
		subi := func() any { if alTruthy(sri) { return nil }; return xaBeLeafRwDop(ref, remn, "l.sub") }()
		if alTruthy(p2Ok) {
			return alCons(true, nil)
		} else if (alTruthy(sri) &&
			alTruthy(xaBeLeafRwU64ModUnboxP(ref, xaBeLeafRwArg(sri, 0), v)) &&
			alTruthy(xaBeLeafRwU64ModDivOpP(ref, xaBeLeafRwArg(sri, 1), dn, dk))) {
			return alCons(true, remn)
		} else if (alTruthy(subi) &&
			(!(dk == nil)) &&
			(dk >= 2) &&
			alTruthy(xaBeLeafRwU64ModUnboxP(ref, xaBeLeafRwArg(subi, 0), v)) &&
			alTruthy(func() any {
				au := xaBeLeafRwVname(xaBeLeafRwArg(subi, 0))
				qd := xaBeLeafRwVname(xaBeLeafRwArg(subi, 1))
				return alAnd(
					au,
					func() any {
						return alAnd(
							qd,
							func() any {
								return alOr(
									xaBeLeafRwU64ModSrPow2P(ref, qd, au, dk),
									func() any {
										return xaBeLeafRwU64ModSrGmP(ref, qd, au, dk)
									},
								)
							},
						)
					},
				)
			}())) {
			return alCons(true, nil)
		} else {
			return nil
		}
	}
}

// Prune candidate `u64` network `cm` to the greatest closed subset whose every member has only admitted producers and
// consumers (R4, bare `rt_w1d_val_to_low_u64`, exempt `int` guard, unsigned `< 0`, positive `rt_mod2`, `ret -> u64`,
// admitted params/selects).
func xaBeLeafRwR5u64Prune(ref any, an any, bm any, cm any) any {
	cm1 := xaBeLeafRwR5u64Keep(ref, an, bm, cm, mapKeys(cm), map[any]any{})
	if (alLen(cm1) == alLen(cm)) {
		return cm
	} else {
		return xaBeLeafRwR5u64Prune(ref, an, bm, cm1)
	}
}

// True when returning `u64` carrier `v` under C `-> u64` does not conflict with an existing `'signed` `rp` on its raw word.
func xaBeLeafRwR5u64RetOkP(ref any, bm any, v any) any {
	rp := alGet(ref, "rp")
	rn := func() any { if (alHas(bm, v) && alTruthy(xaBeLeafRwVname(alGet(bm, v)))) { return xaBeLeafRwVname(alGet(bm, v)) }; return v }()
	return (alEqual(alGet(ref, "cret"), "u64") &&
		((rn == nil) || (!(alHas(rp, rn))) || alEq(alGet(rp, rn), alSym("unsigned"))))
}

func xaBeLeafRwR5u64Keep(ref any, an any, bm any, cm any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		v := alHead(ks)
		return xaBeLeafRwR5u64Keep(
			ref,
			an,
			bm,
			cm,
			alTail(ks),
			func() any {
				if (alTruthy(xaBeLeafRwR5u64ProdOkP(ref, bm, cm, v)) &&
					alTruthy(xaBeLeafRwR5u64UsesOkP(ref, an, bm, cm, v, xaBeLeafRwSites(ref, v)))) {
					return alPut(acc, v, alGet(cm, v))
				} else {
					return acc
				}
			}(),
		)
	}
}

func xaBeLeafRwR5u64ProdOkP(ref any, bm any, cm any, v any) any {
	k := alGet(cm, v)
	d := xaBeLeafRwDef(ref, v)
	if alEq(k, alSym("box")) {
		return alAnd(d, func() any { return alHas(bm, v) })
	} else if (d == nil) {
		return nil
	} else if alEq(k, alSym("param")) {
		b := xaBeLeafRwBlk(ref, alHead(d))
		j := xaBeLeafRwPidx(xaBeLeafRbParams(b), v, 0)
		return alAnd(
			j,
			func() any {
				return xaBeLeafRwR5u64ArgsOkP(ref, cm, bm, xaBeLeafRwRefsTo(ref, alHead(d)), j)
			},
		)
	} else {
		return alAnd(
			xaBeLeafRwR5u64Op(ref, cm, bm, xaBeLeafRwArg(alTail(d), 1)),
			func() any {
				return xaBeLeafRwR5u64Op(ref, cm, bm, xaBeLeafRwArg(alTail(d), 2))
			},
		)
	}
}

func xaBeLeafRwR5u64UsesOkP(ref any, an any, bm any, cm any, v any, ss any) any {
	if (ss == nil) {
		return true
	} else {
		s := alHead(ss)
		bn := nth(0, s)
		i := nth(2, s)
		op := func() any { if alEq(nth(1, s), alSym("inst")) { return xaBeLeafRwOp(i) }; return "" }()
		rsym := func() any { if alEq(nth(1, s), alSym("inst")) { return xaBeLeafRwRtSym(i) }; return "" }()
		ks := mapKeys(cm)
		return alAnd(
			func() any {
				if alTruthy(xaBeLeafRwEdgeSiteP(ref, s, v, ks)) {
					return true
				} else if (alEqual(op, "l.select") &&
					alHas(cm, xaBeLeafRwD0(i)) &&
					(!(alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), v))))) {
					return true
				} else if (alEq(nth(1, s), alSym("term")) &&
					alEqual(alStr(xaAirTermOp(i)), "ret") &&
					alTruthy(xaBeLeafRwR5u64RetOkP(ref, bm, v))) {
					return true
				} else if alEqual(rsym, "rt_w1d_val_to_low_u64") {
					return true
				} else if alEqual(rsym, "rt_b_lt") {
					prs := xaBeLeafRwRefsTo(ref, bn)
					return (pairp(prs) &&
						(alTail(prs) == nil) &&
						(!(xaBeLeafRwU64Lt0Match(ref, nth(0, alHead(prs)), v) == nil)))
				} else if alEqual(rsym, "rt_mod2") {
					prs := xaBeLeafRwRefsTo(ref, bn)
					return alAnd(
						pairp(prs),
						func() any {
							return alAnd(
								(alTail(prs) == nil),
								func() any {
									return func() any {
										p0 := nth(0, alHead(prs))
										prs2 := xaBeLeafRwRefsTo(ref, p0)
										return ((!(xaBeLeafRwU64ModMatch(ref, an, p0, v) == nil)) ||
											(pairp(prs2) &&
												(alTail(prs2) == nil) &&
												(!(xaBeLeafRwU64ModMatch(ref, an, nth(0, alHead(prs2)), v) == nil))))
									}()
								},
							)
						},
					)
				} else if alEqual(op, "l.val.bits") {
					return xaBeLeafRwR5u64WOkP(ref, an, v, xaBeLeafRwD0(i), xaBeLeafRwSites(ref, xaBeLeafRwD0(i)))
				} else {
					return nil
				}
			}(),
			func() any {
				return xaBeLeafRwR5u64UsesOkP(ref, an, bm, cm, v, alTail(ss))
			},
		)
	}
}

// Verify every use of `w = (l.val.bits v)` is strictly consumed by a matched R4, lt0, mod, or `int`-guard rewrite.
func xaBeLeafRwR5u64WOkP(ref any, an any, v any, w any, ss any) any {
	if (ss == nil) {
		return true
	} else if alTruthy(func() any {
		s := alHead(ss)
		bn := nth(0, s)
		i := nth(2, s)
		op := func() any { if alEq(nth(1, s), alSym("inst")) { return xaBeLeafRwOp(i) }; return "" }()
		return alOr(
			alAnd(
				alEqual(op, "l.sar"),
				func() any {
					return alAnd(
						xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), w),
						func() any {
							return alAnd(
								xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 3),
								func() any {
									return xaBeLeafRwR5u64SarOkP(ref, an, v, bn)
								},
							)
						},
					)
				},
			),
			func() any {
				return alOr(
					alAnd(
						alEqual(op, "l.lt"),
						func() any {
							return alAnd(
								xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), w),
								func() any {
									return alAnd(
										xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 0),
										func() any {
											return xaBeLeafRwR5u64LtOkP(ref, v, bn)
										},
									)
								},
							)
						},
					),
					func() any {
						return alOr(
							alAnd(
								alEqual(op, "l.and"),
								func() any {
									return alAnd(
										xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), w),
										func() any {
											return alAnd(
												xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 7),
												func() any {
													return xaBeLeafRwR5u64TagOkP(ref, an, v, w, xaBeLeafRwD0(i))
												},
											)
										},
									)
								},
							),
							func() any {
								return alOr(
									alAnd(
										alEqual(op, "l.and"),
										func() any {
											return alAnd(
												xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), w),
												func() any {
													return xaBeLeafRwR5u64ModBlkP(ref, an, v, bn, bn, 5)
												},
											)
										},
									),
									func() any {
										return alAnd(
											alEqual(op, "l.or"),
											func() any {
												return xaBeLeafRwR5u64OrModP(ref, an, v, xaBeLeafRwD0(i))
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
	}()) {
		return xaBeLeafRwR5u64WOkP(ref, an, v, w, alTail(ss))
	} else {
		return nil
	}
}

// True when `bn` sits inside the fast arm of a matched R4 diamond or positive-divisor `u64-mod-match` on `v`.
func xaBeLeafRwR5u64SarOkP(ref any, an any, v any, bn any) any {
	prs := xaBeLeafRwRefsTo(ref, bn)
	return alAnd(
		pairp(prs),
		func() any {
			return alAnd(
				(alTail(prs) == nil),
				func() any {
					return func() any {
						m4 := xaBeLeafRwR4Match(ref, nth(0, alHead(prs)), v)
						return alOr(
							alAnd(m4, func() any { return alEqual(nth(0, m4), bn) }),
							func() any {
								return xaBeLeafRwR5u64ModBlkP(ref, an, v, bn, bn, 5)
							},
						)
					}()
				},
			)
		},
	)
}

// Walk up to `fuel` single-predecessor hops from `cur` to confirm `bn` is in `dead-blks` of a matched `u64-mod-match`.
func xaBeLeafRwR5u64ModBlkP(ref any, an any, v any, bn any, cur any, fuel any) any {
	if (fuel <= 0) {
		return nil
	} else {
		prs := xaBeLeafRwRefsTo(ref, cur)
		if (!(pairp(prs) && (alTail(prs) == nil))) {
			return nil
		} else {
			p0 := nth(0, alHead(prs))
			mm := xaBeLeafRwU64ModMatch(ref, an, p0, v)
			if (alTruthy(mm) && alTruthy(member(bn, nth(0, mm)))) {
				return true
			} else {
				return xaBeLeafRwR5u64ModBlkP(ref, an, v, bn, p0, alWrap((fuel - 1)))
			}
		}
	}
}

// True when `bn` is the fast arm of a matched `u64-lt0-match` on `v`.
func xaBeLeafRwR5u64LtOkP(ref any, v any, bn any) any {
	prs := xaBeLeafRwRefsTo(ref, bn)
	return alAnd(
		pairp(prs),
		func() any {
			return alAnd(
				(alTail(prs) == nil),
				func() any {
					return func() any {
						m := xaBeLeafRwU64Lt0Match(ref, nth(0, alHead(prs)), v)
						return alAnd(m, func() any { return alEqual(nth(0, m), bn) })
					}()
				},
			)
		},
	)
}

// True when every use of tag `tn = (l.and w 7)` is `(l.eq tn 0|6)` feeding ONLY matched guard / lt0 / mod / R4 `br`s.
func xaBeLeafRwR5u64TagOkP(ref any, an any, v any, w any, tn any) any {
	return xaBeLeafRwR5u64TagSsP(ref, an, v, w, tn, xaBeLeafRwSites(ref, tn))
}

func xaBeLeafRwR5u64TagSsP(ref any, an any, v any, w any, tn any, ss any) any {
	if (ss == nil) {
		return true
	} else {
		s := alHead(ss)
		i := nth(2, s)
		ok := alAnd(
			alEq(nth(1, s), alSym("inst")),
			func() any {
				return alAnd(
					alEqual(xaBeLeafRwOp(i), "l.eq"),
					func() any {
						return alAnd(
							xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), tn),
							func() any {
								return func() any {
									if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 0)) {
										return xaBeLeafRwR5u64Eq0BrsP(ref, an, v, w, xaBeLeafRwSites(ref, xaBeLeafRwD0(i)))
									} else if alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 6)) {
										return xaBeLeafRwR5u64Eq6BrsP(ref, w, xaBeLeafRwSites(ref, xaBeLeafRwD0(i)))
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
		return alAnd(ok, func() any { return xaBeLeafRwR5u64TagSsP(ref, an, v, w, tn, alTail(ss)) })
	}
}

func xaBeLeafRwR5u64Eq0BrsP(ref any, an any, v any, w any, ss any) any {
	if (ss == nil) {
		return true
	} else {
		s := alHead(ss)
		hn := nth(0, s)
		tm := nth(2, s)
		return alAnd(
			alEq(nth(1, s), alSym("term")),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirTermOp(tm)), "br"),
					func() any {
						return alAnd(
							((!(xaBeLeafRwIntGuardAt(ref, hn, w) == nil)) ||
								(!(xaBeLeafRwU64Lt0Match(ref, hn, v) == nil)) ||
								(!(xaBeLeafRwU64ModMatch(ref, an, hn, v) == nil)) ||
								(!(xaBeLeafRwR4Match(ref, hn, v) == nil))),
							func() any {
								return xaBeLeafRwR5u64Eq0BrsP(ref, an, v, w, alTail(ss))
							},
						)
					},
				)
			},
		)
	}
}

func xaBeLeafRwR5u64Eq6BrsP(ref any, w any, ss any) any {
	if (ss == nil) {
		return true
	} else {
		s := alHead(ss)
		n1 := nth(0, s)
		tm := nth(2, s)
		prs := xaBeLeafRwRefsTo(ref, n1)
		g := func() any { if (pairp(prs) && (alTail(prs) == nil)) { return xaBeLeafRwIntGuardAt(ref, nth(0, alHead(prs)), w) }; return nil }()
		return alAnd(
			alEq(nth(1, s), alSym("term")),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirTermOp(tm)), "br"),
					func() any {
						return alAnd(
							g,
							func() any {
								return alAnd(alEqual(nth(1, g), n1), func() any { return xaBeLeafRwR5u64Eq6BrsP(ref, w, alTail(ss)) })
							},
						)
					},
				)
			},
		)
	}
}

func xaBeLeafRwR5u64OrModP(ref any, an any, v any, ov any) any {
	ss := xaBeLeafRwSites(ref, ov)
	ti := func() any {
		if (pairp(ss) &&
			(alTail(ss) == nil) &&
			alEq(nth(1, alHead(ss)), alSym("inst")) &&
			alEqual(xaBeLeafRwOp(nth(2, alHead(ss))), "l.and") &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(nth(2, alHead(ss)), 1), 7))) {
			return xaBeLeafRwD0(nth(2, alHead(ss)))
		} else {
			return nil
		}
	}()
	cs := func() any { if alTruthy(ti) { return xaBeLeafRwSites(ref, ti) }; return nil }()
	ci := func() any {
		if (pairp(cs) &&
			(alTail(cs) == nil) &&
			alEq(nth(1, alHead(cs)), alSym("inst")) &&
			alEqual(xaBeLeafRwOp(nth(2, alHead(cs))), "l.eq") &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(nth(2, alHead(cs)), 1), 0))) {
			return xaBeLeafRwD0(nth(2, alHead(cs)))
		} else {
			return nil
		}
	}()
	bs := func() any { if alTruthy(ci) { return xaBeLeafRwSites(ref, ci) }; return nil }()
	return (pairp(bs) &&
		(alTail(bs) == nil) &&
		alEq(nth(1, alHead(bs)), alSym("term")) &&
		(!(xaBeLeafRwU64ModMatch(ref, an, nth(0, alHead(bs)), v) == nil)))
}

// Apply all consumer rewrites for `v` in `cm`: exempt `int` guards, unsigned `< 0` diamonds, positive `rt_mod2`
// diamonds, R4 `rt_w1d_val_to_low_u64` diamonds, and bare `rt_w1d_val_to_low_u64` calls.
func xaBeLeafRwR5u64Consumers(ref any, an any, ks any) any {
	if (ks == nil) {
		return ref
	} else {
		r1 := xaBeLeafRwR5u64ConsV(ref, an, alHead(ks))
		if alEq(r1, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeLeafRwR5u64Consumers(r1, an, alTail(ks))
		}
	}
}

func xaBeLeafRwR5u64ConsV(ref any, an any, v any) any {
	ws := xaBeLeafRwR5u64Words(xaBeLeafRwSites(ref, v), nil)
	gs := xaBeLeafRwR5u64Guards(ref, ws, nil)
	r1 := xaBeLeafRwFoldGuards(ref, gs)
	r2 := xaBeLeafRwR5u64Lt0s(r1, v, alGet(r1, "order"))
	r3 := xaBeLeafRwR5u64Mods(r2, an, v, alGet(r2, "order"))
	r4 := func() any { if alEq(r3, alSym("fail")) { return alSym("fail") }; return xaBeLeafRwCollapseQ(r3, v, xaBeLeafRwDiamondHeads(r3, v, alGet(r3, "order"), nil, nil)) }()
	r5 := func() any { if alEq(r4, alSym("fail")) { return alSym("fail") }; return xaBeLeafRwR5u64BareUnbox(r4, v, xaBeLeafRwSites(r4, v)) }()
	if alEq(r5, alSym("fail")) {
		return alSym("fail")
	} else {
		ts := xaBeLeafRwR5u64Wtags(r5, ws, nil)
		sw := xaAppendFast(xaBeLeafRwTagEqs(r5, ts, nil), xaAppendFast(ts, ws))
		return xaBeLeafRwSweep(r5, sw)
	}
}

func xaBeLeafRwR5u64Words(ss any, acc any) any {
	if (ss == nil) {
		return acc
	} else if (alEq(nth(1, alHead(ss)), alSym("inst")) &&
		alEqual(xaBeLeafRwOp(nth(2, alHead(ss))), "l.val.bits")) {
		return xaBeLeafRwR5u64Words(alTail(ss), alCons(xaBeLeafRwD0(nth(2, alHead(ss))), acc))
	} else {
		return xaBeLeafRwR5u64Words(alTail(ss), acc)
	}
}

func xaBeLeafRwR5u64Guards(ref any, ws any, acc any) any {
	if (ws == nil) {
		return acc
	} else {
		g := xaBeLeafRwIntGuard(ref, alHead(ws))
		return xaBeLeafRwR5u64Guards(
			ref,
			alTail(ws),
			func() any { if (alTruthy(g) && (!(alTruthy(xaAirAttrHasKeyP(acc, nth(0, g)))))) { return alCons(g, acc) }; return acc }(),
		)
	}
}

func xaBeLeafRwR5u64Lt0s(ref any, v any, ns any) any {
	if (ns == nil) {
		return ref
	} else {
		m := xaBeLeafRwU64Lt0Match(ref, alHead(ns), v)
		if (m == nil) {
			return xaBeLeafRwR5u64Lt0s(ref, v, alTail(ns))
		} else {
			r1 := xaBeLeafRwSetTerm(ref, alHead(ns), xaAirMkTerm("jump", []any{nth(2, m)}, nil, nil))
			r2 := xaBeLeafRwSweep(xaBeLeafRwPrune(r1), []any{nth(3, m), nth(4, m), nth(5, m)})
			return xaBeLeafRwR5u64Lt0s(xaBeLeafRwLog(r2, []any{alSym("r5u64lt0"), alHead(ns)}), v, alTail(ns))
		}
	}
}

// Dominating hoisted unboxed divisor `(l.sar (l.val.bits dn) 3)` live at `hn`, or nil.
func xaBeLeafRwR5u64Hdiv(ref any, an any, hbi any, idom any, ws any, sars any, dblks any) any {
	if pairp(sars) {
		s := alHead(sars)
		bn := nth(0, s)
		i := nth(2, s)
		bi := xaBeLeafIvBidx(an, bn)
		if (alEq(nth(1, s), alSym("inst")) &&
			alEqual(xaBeLeafRwOp(i), "l.sar") &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 3)) &&
			(!(alTruthy(member(bn, dblks)))) &&
			alTruthy(bi) &&
			alTruthy(xaBeLeafIvDomP(idom, bi, hbi))) {
			return xaBeLeafRwD0(i)
		} else {
			return xaBeLeafRwR5u64Hdiv(ref, an, hbi, idom, ws, alTail(sars), dblks)
		}
	} else if (ws == nil) {
		return nil
	} else {
		s := alHead(ws)
		i := nth(2, s)
		return xaBeLeafRwR5u64Hdiv(
			ref,
			an,
			hbi,
			idom,
			alTail(ws),
			func() any { if (alEq(nth(1, s), alSym("inst")) && alEqual(xaBeLeafRwOp(i), "l.val.bits")) { return xaBeLeafRwSites(ref, xaBeLeafRwD0(i)) }; return nil }(),
			dblks,
		)
	}
}

func xaBeLeafRwR5u64Mods(ref any, an any, v any, ns any) any {
	if (ns == nil) {
		return ref
	} else {
		m := xaBeLeafRwU64ModMatch(ref, an, alHead(ns), v)
		if (m == nil) {
			return xaBeLeafRwR5u64Mods(ref, an, v, alTail(ns))
		} else {
			hn := alHead(ns)
			hb := xaBeLeafRwBlk(ref, hn)
			dblks := nth(0, m)
			jn := nth(1, m)
			dn := nth(2, m)
			dk := nth(3, m)
			hbi := func() any { if (dk == nil) { return xaBeLeafIvBidx(an, hn) }; return nil }()
			hdiv := func() any { if alTruthy(hbi) { return xaBeLeafRwR5u64Hdiv(ref, an, hbi, alGet(an, "idom"), xaBeLeafRwSites(ref, dn), nil, dblks) }; return nil }()
			fr := xaBeLeafRwFreshes(
				ref,
				[]any{
					alCat(hn, "_umw"),
					alCat(hn, "_umd"),
					alCat(hn, "_umr"),
					alCat(hn, "_ums"),
					alCat(hn, "_umf"),
				},
				nil,
			)
			dw := nth(0, alHead(fr))
			di := nth(1, alHead(fr))
			rm := nth(2, alHead(fr))
			sh := nth(3, alHead(fr))
			fx := nth(4, alHead(fr))
			addIs := func() any {
				if (!(dk == nil)) {
					return []any{
						xaBeLeafRwMk(rm, "i64", "l.urem", []any{[]any{alSym("var"), v}, []any{alSym("imm-i"), dk}}),
						xaBeLeafRwMk(sh, "i64", "l.shl", []any{[]any{alSym("var"), rm}, []any{alSym("imm-i"), 3}}),
						xaBeLeafRwMk(fx, "val", "l.fix.word", []any{[]any{alSym("var"), sh}}),
					}
				} else if alTruthy(hdiv) {
					return []any{
						xaBeLeafRwMk(rm, "i64", "l.urem", []any{[]any{alSym("var"), v}, []any{alSym("var"), hdiv}}),
						xaBeLeafRwMk(sh, "i64", "l.shl", []any{[]any{alSym("var"), rm}, []any{alSym("imm-i"), 3}}),
						xaBeLeafRwMk(fx, "val", "l.fix.word", []any{[]any{alSym("var"), sh}}),
					}
				} else {
					return []any{
						xaBeLeafRwMk(dw, "i64", "l.val.bits", []any{[]any{alSym("var"), dn}}),
						xaBeLeafRwMk(di, "i64", "l.sar", []any{[]any{alSym("var"), dw}, []any{alSym("imm-i"), 3}}),
						xaBeLeafRwMk(rm, "i64", "l.urem", []any{[]any{alSym("var"), v}, []any{alSym("var"), di}}),
						xaBeLeafRwMk(sh, "i64", "l.shl", []any{[]any{alSym("var"), rm}, []any{alSym("imm-i"), 3}}),
						xaBeLeafRwMk(fx, "val", "l.fix.word", []any{[]any{alSym("var"), sh}}),
					}
				}
			}()
			r1 := xaBeLeafRwPutBlk(
				alTail(fr),
				xaBeLeafRbMk(
					hn,
					xaBeLeafRbParams(hb),
					xaAppendFast(xaBeLeafRbInsts(hb), addIs),
					xaAirMkTerm(
						"jump",
						[]any{[]any{alSym("blk-ref"), jn, []any{[]any{alSym("var"), fx}}}},
						nil,
						nil,
					),
					xaBeLeafRbAttrs(hb),
				),
			)
			r2 := xaBeLeafRwSweep(xaBeLeafRwRmBlks(r1, dblks), xaBeLeafRwR5u64ModsSw(m))
			return xaBeLeafRwR5u64Mods(
				xaBeLeafRwLog(r2, []any{alSym("r5u64add"), hn, rm, "l.urem", alSym("add")}),
				an,
				v,
				alTail(ns),
			)
		}
	}
}

func xaBeLeafRwR5u64ModsSw(m any) any {
	base := []any{nth(4, m), nth(5, m), nth(7, m)}
	if alTruthy(nth(6, m)) {
		return alCons(nth(6, m), base)
	} else {
		return base
	}
}

func xaBeLeafRwR5u64BareUnbox(ref any, v any, ss any) any {
	if (ss == nil) {
		return ref
	} else {
		s := alHead(ss)
		i := nth(2, s)
		if (alEq(nth(1, s), alSym("inst")) &&
			alEqual(xaBeLeafRwRtSym(i), "rt_w1d_val_to_low_u64") &&
			(xaListLen(xaAirInstArgs(i)) == 2) &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 1), v))) {
			dn := xaBeLeafRwD0(i)
			return xaBeLeafRwR5u64BareUnbox(
				xaBeLeafRwDelDef(xaBeLeafRwSubst(ref, dn, []any{alSym("var"), v}), dn, alSym("r5u64")),
				v,
				alTail(ss),
			)
		} else {
			return xaBeLeafRwR5u64BareUnbox(ref, v, alTail(ss))
		}
	}
}

func xaBeLeafRwR5u64Wtags(ref any, ws any, acc any) any {
	if (ws == nil) {
		return acc
	} else {
		return xaBeLeafRwR5u64Wtags(
			ref,
			alTail(ws),
			xaBeLeafRwR5u64WtSites(xaBeLeafRwSites(ref, alHead(ws)), acc),
		)
	}
}

func xaBeLeafRwR5u64WtSites(ss any, acc any) any {
	if (ss == nil) {
		return acc
	} else if (alEq(nth(1, alHead(ss)), alSym("inst")) &&
		(alEqual(xaBeLeafRwOp(nth(2, alHead(ss))), "l.and") ||
			alEqual(xaBeLeafRwOp(nth(2, alHead(ss))), "l.or"))) {
		return xaBeLeafRwR5u64WtSites(alTail(ss), alCons(xaBeLeafRwD0(nth(2, alHead(ss))), acc))
	} else {
		return xaBeLeafRwR5u64WtSites(alTail(ss), acc)
	}
}

// Rewrite non-negative `h.const` edge args into `cm` params, retype `cm` params/selects to `i64`, and substitute/delete boxes.
func xaBeLeafRwR5u64Edges(ref any, cm any, bm any, ns any) any {
	if (ns == nil) {
		return ref
	} else {
		bn := alHead(ns)
		tm := xaBeLeafRbTerm(xaBeLeafRwBlk(ref, bn))
		ntm := xaAirMkTerm(
			xaAirTermOp(tm),
			xaBeLeafRwR5u64Eops(ref, cm, bm, xaAirTermArgs(tm), nil),
			xaAirTermSrc(tm),
			xaAirTermAttrs(tm),
		)
		return xaBeLeafRwR5u64Edges(xaBeLeafRwSetTerm(ref, bn, ntm), cm, bm, alTail(ns))
	}
}

func xaBeLeafRwR5u64Eops(ref any, cm any, bm any, os any, acc any) any {
	if (os == nil) {
		return reverse(acc)
	} else if (pairp(alHead(os)) && alEq(alHead(alHead(os)), alSym("blk-ref"))) {
		b := xaBeLeafRwBlk(ref, nth(1, alHead(os)))
		return xaBeLeafRwR5u64Eops(
			ref,
			cm,
			bm,
			alTail(os),
			alCons([]any{
				alSym("blk-ref"),
				nth(1, alHead(os)),
				xaBeLeafRwR5u64Eargs(ref, cm, bm, nth(2, alHead(os)), xaBeLeafRbParams(b), nil),
			}, acc),
		)
	} else if (pairp(alHead(os)) &&
		alEq(alHead(alHead(os)), alSym("sw-arm")) &&
		pairp(nth(2, alHead(os))) &&
		alEq(alHead(nth(2, alHead(os))), alSym("blk-ref"))) {
		br := nth(2, alHead(os))
		b := xaBeLeafRwBlk(ref, nth(1, br))
		return xaBeLeafRwR5u64Eops(
			ref,
			cm,
			bm,
			alTail(os),
			alCons([]any{
				alSym("sw-arm"),
				nth(1, alHead(os)),
				[]any{
					alSym("blk-ref"),
					nth(1, br),
					xaBeLeafRwR5u64Eargs(ref, cm, bm, nth(2, br), xaBeLeafRbParams(b), nil),
				},
			}, acc),
		)
	} else {
		return xaBeLeafRwR5u64Eops(ref, cm, bm, alTail(os), alCons(alHead(os), acc))
	}
}

func xaBeLeafRwR5u64Eargs(ref any, cm any, bm any, as any, ps any, acc any) any {
	if ((as == nil) || (ps == nil)) {
		return reverse(acc)
	} else {
		a := alHead(as)
		pn := alHead(alHead(ps))
		na := func() any {
			if alHas(cm, pn) {
				c := xaBeLeafRwR5u64Op(ref, cm, bm, a)
				if alTruthy(c) {
					return c
				} else {
					return a
				}
			} else {
				return a
			}
		}()
		return xaBeLeafRwR5u64Eargs(ref, cm, bm, alTail(as), alTail(ps), alCons(na, acc))
	}
}

func xaBeLeafRwR5u64Retype(ref any, cm any, bm any, ks any) any {
	if (ks == nil) {
		return ref
	} else {
		v := alHead(ks)
		k := alGet(cm, alHead(ks))
		return xaBeLeafRwR5u64Retype(
			func() any {
				if alEq(k, alSym("param")) {
					return xaBeLeafRwRetypeParam(ref, v, "i64")
				} else if alEq(k, alSym("sel")) {
					si := xaBeLeafRwDinst(ref, v)
					return xaBeLeafRwRetypeDst(
						ref,
						v,
						"i64",
						[]any{
							xaBeLeafRwArg(si, 0),
							xaBeLeafRwR5u64Op(ref, cm, bm, xaBeLeafRwArg(si, 1)),
							xaBeLeafRwR5u64Op(ref, cm, bm, xaBeLeafRwArg(si, 2)),
						},
					)
				} else {
					return ref
				}
			}(),
			cm,
			bm,
			alTail(ks),
		)
	}
}

func xaBeLeafRwR5u64DelBoxes(ref any, cm any, bm any, ks any) any {
	if (ks == nil) {
		return ref
	} else {
		v := alHead(ks)
		d := xaBeLeafRwDef(ref, v)
		if (alEq(alGet(cm, v), alSym("box")) && alTruthy(d) && (!(alEq(alTail(d), alSym("param"))))) {
			xo := alGet(bm, v)
			if alTruthy(xaBeLeafRwVname(xo)) {
				return xaBeLeafRwR5u64DelBoxes(
					xaBeLeafRwDelDef(xaBeLeafRwSubst(ref, v, xo), v, alSym("r5u64")),
					cm,
					bm,
					alTail(ks),
				)
			} else {
				ni := xaBeLeafRwMk(v, "i64", "l.add", []any{xo, []any{alSym("imm-i"), 0}})
				r1 := xaBeLeafRwLog(
					xaBeLeafRwReplInst(ref, alHead(d), alTail(d), ni),
					[]any{alSym("r5u64"), alHead(d), v, "call.rt"},
				)
				return xaBeLeafRwR5u64DelBoxes(r1, cm, bm, alTail(ks))
			}
		} else {
			return xaBeLeafRwR5u64DelBoxes(ref, cm, bm, alTail(ks))
		}
	}
}

func xaBeLeafRwR5u64Rp(rp any, cm any, bm any, ks any) any {
	if (ks == nil) {
		return rp
	} else {
		v := alHead(ks)
		k := alGet(cm, v)
		rn := func() any {
			if (alEq(k, alSym("box")) && alTruthy(xaBeLeafRwVname(alGet(bm, v)))) {
				return xaBeLeafRwVname(alGet(bm, v))
			} else {
				return v
			}
		}()
		return xaBeLeafRwR5u64Rp(
			func() any { if (alTruthy(rn) && (!(alHas(rp, rn)))) { return alPut(rp, rn, alSym("unsigned")) }; return rp }(),
			cm,
			bm,
			alTail(ks),
		)
	}
}

// (R5u64) Promote the maximal closed network of `rt_w1d_u64_to_val`/`rt_u64_to_val` boxes, `val` block parameters,
// and `val` selects whose every use is an R4 `rt_w1d_val_to_low_u64` diamond, bare `rt_w1d_val_to_low_u64`, exempt
// `int` guard, unsigned `< 0` diamond, positive-fixnum `rt_mod2` diamond (with W1/W2 witness), or C `-> u64` `ret`.
func xaBeLeafRwR5u64(ref any) any {
	bm := xaBeLeafRwR5u64Boxes(ref, alGet(ref, "order"), map[any]any{})
	if (alLen(bm) == 0) {
		return alSym("fail")
	} else {
		ra := xaBeLeafRwAn(ref)
		ref1 := alHead(ra)
		an := alTail(ra)
		cm0 := xaBeLeafRwR5u64Grow(ref1, bm, xaBeLeafRwR5u64Seed(mapKeys(bm), map[any]any{}))
		cm := func() any { if alEq(an, alSym("fail")) { return map[any]any{} }; return xaBeLeafRwR5u64Prune(ref1, an, bm, cm0) }()
		if (alLen(cm) == 0) {
			return alSym("fail")
		} else {
			ks := mapKeys(cm)
			r1 := xaBeLeafRwR5u64Consumers(ref1, an, ks)
			r2 := func() any { if alEq(r1, alSym("fail")) { return alSym("fail") }; return xaBeLeafRwR5u64Edges(r1, cm, bm, alGet(r1, "order")) }()
			r3 := func() any { if alEq(r2, alSym("fail")) { return alSym("fail") }; return xaBeLeafRwR5u64Retype(r2, cm, bm, ks) }()
			c3 := alAnd((!(alEq(r3, alSym("fail")))), func() any { return xaBeLeafRwClosureEmptyP(r3, ks) })
			r4 := func() any { if alTruthy(c3) { return xaBeLeafRwR5u64DelBoxes(r3, cm, bm, ks) }; return alSym("fail") }()
			if (alEq(r4, alSym("fail")) ||
				(!(alTruthy(xaBeLeafRwClosureEmptyP(r4, xaBeLeafRwF64Live(r4, ks)))))) {
				return alSym("fail")
			} else {
				return xaBeLeafRwDirty(
					xaBeLeafRwLog(
						alPut(r4, "rp", xaBeLeafRwR5u64Rp(alGet(r4, "rp"), cm, bm, ks)),
						[]any{alSym("r5u64"), ks},
					),
				)
			}
		}
	}
}

// Canonical `val-bool` immediate of a `h.const t` / `h.const nil` value name, or nil.
func xaBeLeafRwBoolConst(ref any, n any) any {
	i := xaBeLeafRwDop(ref, n, "h.const")
	if (i == nil) {
		return nil
	} else if alEqual(xaBeLeafRwArg(i, 0), []any{alSym("imm-t")}) {
		return []any{alSym("imm-i"), 1}
	} else if alEqual(xaBeLeafRwArg(i, 0), []any{alSym("imm-nil")}) {
		return []any{alSym("imm-i"), 0}
	} else {
		return nil
	}
}

// Canonical operand of a `val-bool` producer operand o (constant or member of the `val-bool` set), or nil.
func xaBeLeafRwVbOp(ref any, o any) any {
	n := xaBeLeafRwVname(o)
	if (n == nil) {
		return nil
	} else if alTruthy(xaBeLeafRwBoolConst(ref, n)) {
		return xaBeLeafRwBoolConst(ref, n)
	} else if alHas(func() any { if (alGet(ref, "vb") == nil) { return map[any]any{} }; return alGet(ref, "vb") }(), n) {
		return o
	} else {
		return nil
	}
}

// (R7) Canonicalize the `val` select sn of two `val-bool` operands to an `i64` select of `{0, 1}` words, rewriting its
// whole consumer closure (`ret`, truthiness tests) in the same transaction.
func xaBeLeafRwR7(ref any, sn any) any {
	si := xaBeLeafRwDop(ref, sn, "l.select")
	o1 := func() any { if alTruthy(si) { return xaBeLeafRwVbOp(ref, xaBeLeafRwArg(si, 1)) }; return nil }()
	o2 := func() any { if alTruthy(si) { return xaBeLeafRwVbOp(ref, xaBeLeafRwArg(si, 2)) }; return nil }()
	ws := func() any { if (alTruthy(o1) && alTruthy(o2) && alEqual(xaBeLeafRwDty(si), "val")) { return xaBeLeafRwBoolClosure(ref, []any{sn}, []any{sn}, nil) }; return alSym("fail") }()
	if alEq(ws, alSym("fail")) {
		return alSym("fail")
	} else {
		r1 := xaBeLeafRwRetypeDst(ref, sn, "i64", []any{xaBeLeafRwArg(si, 0), o1, o2})
		r2 := xaBeLeafRwTruthyRewrite(r1, ws)
		if (!(alTruthy(xaBeLeafRwClosureEmptyP(r2, []any{sn})))) {
			return alSym("fail")
		} else {
			return xaBeLeafRwDirty(
				xaBeLeafRwLog(
					alPut(r2, "vb", xaBeLeafRwSetAdd(alGet(r2, "vb"), []any{sn})),
					[]any{alSym("r7"), sn},
				),
			)
		}
	}
}

// Canonical `val-bool` operand relative to candidate set C (`h.const t`/`nil`, `vb`, or in C), or nil.
func xaBeLeafRwR7bOp(ref any, cm any, o any) any {
	n := xaBeLeafRwVname(o)
	if (n == nil) {
		return nil
	} else if alTruthy(xaBeLeafRwBoolConst(ref, n)) {
		return xaBeLeafRwBoolConst(ref, n)
	} else if alHas(cm, n) {
		return o
	} else if alHas(func() any { if (alGet(ref, "vb") == nil) { return map[any]any{} }; return alGet(ref, "vb") }(), n) {
		return o
	} else {
		return nil
	}
}

// Grow candidate `val-bool` set C: `val` `l.select` of two `val-bool` operands, and non-entry `val` block parameters
// with `>= 1` use whose EVERY incoming reference passes a `val-bool` operand.
func xaBeLeafRwR7bGrow(ref any, cm any) any {
	cm1 := xaBeLeafRwR7bGrowNs(ref, alGet(ref, "order"), cm)
	if (alLen(cm1) == alLen(cm)) {
		return cm
	} else {
		return xaBeLeafRwR7bGrow(ref, cm1)
	}
}

func xaBeLeafRwR7bGrowNs(ref any, ns any, cm any) any {
	if (ns == nil) {
		return cm
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		c1 := xaBeLeafRwR7bGrowIs(ref, xaBeLeafRbInsts(b), cm)
		c2 := func() any { if alEqual(bn, alHead(alGet(ref, "order"))) { return c1 }; return xaBeLeafRwR7bGrowPs(ref, xaBeLeafRbParams(b), 0, xaBeLeafRwRefsTo(ref, bn), c1) }()
		return xaBeLeafRwR7bGrowNs(ref, alTail(ns), c2)
	}
}

func xaBeLeafRwR7bGrowIs(ref any, is any, cm any) any {
	if (is == nil) {
		return cm
	} else if alTruthy(func() any {
		i := alHead(is)
		return alAnd(
			alEqual(xaBeLeafRwOp(i), "l.select"),
			func() any {
				return alAnd(
					alEqual(xaBeLeafRwDty(i), "val"),
					func() any {
						return alAnd(
							(!(alHas(cm, xaBeLeafRwD0(i)))),
							func() any {
								return alAnd(
									xaBeLeafRwR7bOp(ref, cm, xaBeLeafRwArg(i, 1)),
									func() any {
										return xaBeLeafRwR7bOp(ref, cm, xaBeLeafRwArg(i, 2))
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeLeafRwR7bGrowIs(ref, alTail(is), alPut(cm, xaBeLeafRwD0(alHead(is)), alSym("sel")))
	} else {
		return xaBeLeafRwR7bGrowIs(ref, alTail(is), cm)
	}
}

func xaBeLeafRwR7bGrowPs(ref any, ps any, j any, rs any, cm any) any {
	if (ps == nil) {
		return cm
	} else if alTruthy(func() any {
		pn := alHead(alHead(ps))
		return alAnd(
			pairp(rs),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirVParamType(alHead(ps))), "val"),
					func() any {
						return alAnd(
							(!(alHas(cm, pn))),
							func() any {
								return alAnd(
									(xaBeLeafRwNuses(ref, pn) > 0),
									func() any {
										return xaBeLeafRwR7bArgsOkP(ref, cm, rs, j)
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeLeafRwR7bGrowPs(
			ref,
			alTail(ps),
			alWrap((j + 1)),
			rs,
			alPut(cm, alHead(alHead(ps)), alSym("param")),
		)
	} else {
		return xaBeLeafRwR7bGrowPs(ref, alTail(ps), alWrap((j + 1)), rs, cm)
	}
}

func xaBeLeafRwR7bArgsOkP(ref any, cm any, rs any, j any) any {
	if (rs == nil) {
		return true
	} else if alTruthy(xaBeLeafRwR7bOp(ref, cm, nth(j, nth(2, alHead(rs))))) {
		return xaBeLeafRwR7bArgsOkP(ref, cm, alTail(rs), j)
	} else {
		return nil
	}
}

// Prune C to the greatest closed subset whose every member has ONLY admitted `val-bool` producers and consumers.
func xaBeLeafRwR7bPrune(ref any, cm any) any {
	cm1 := xaBeLeafRwR7bKeep(ref, cm, mapKeys(cm), map[any]any{})
	if (alLen(cm1) == alLen(cm)) {
		return cm
	} else {
		return xaBeLeafRwR7bPrune(ref, cm1)
	}
}

func xaBeLeafRwR7bKeep(ref any, cm any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		v := alHead(ks)
		return xaBeLeafRwR7bKeep(
			ref,
			cm,
			alTail(ks),
			func() any {
				if (alTruthy(xaBeLeafRwR7bProdOkP(ref, cm, v)) &&
					alTruthy(xaBeLeafRwR7bUsesOkP(ref, cm, v, xaBeLeafRwSites(ref, v)))) {
					return alPut(acc, v, alGet(cm, v))
				} else {
					return acc
				}
			}(),
		)
	}
}

func xaBeLeafRwR7bProdOkP(ref any, cm any, v any) any {
	d := xaBeLeafRwDef(ref, v)
	if (d == nil) {
		return nil
	} else if alEq(alTail(d), alSym("param")) {
		b := xaBeLeafRwBlk(ref, alHead(d))
		j := xaBeLeafRwPidx(xaBeLeafRbParams(b), v, 0)
		return alAnd(
			j,
			func() any {
				return xaBeLeafRwR7bArgsOkP(ref, cm, xaBeLeafRwRefsTo(ref, alHead(d)), j)
			},
		)
	} else {
		return alAnd(
			xaBeLeafRwR7bOp(ref, cm, xaBeLeafRwArg(alTail(d), 1)),
			func() any {
				return xaBeLeafRwR7bOp(ref, cm, xaBeLeafRwArg(alTail(d), 2))
			},
		)
	}
}

func xaBeLeafRwR7bUsesOkP(ref any, cm any, v any, ss any) any {
	if (ss == nil) {
		return true
	} else {
		s := alHead(ss)
		i := nth(2, s)
		op := func() any { if alEq(nth(1, s), alSym("inst")) { return xaBeLeafRwOp(i) }; return "" }()
		ks := mapKeys(cm)
		return alAnd(
			func() any {
				if alTruthy(xaBeLeafRwEdgeSiteP(ref, s, v, ks)) {
					return true
				} else if (alEqual(op, "l.select") &&
					alHas(cm, xaBeLeafRwD0(i)) &&
					(!(alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), v))))) {
					return true
				} else if (alEq(nth(1, s), alSym("term")) &&
					alEqual(alStr(xaAirTermOp(i)), "ret") &&
					(alEqual(alGet(ref, "cret"), "bool") || alEqual(alGet(ref, "cret"), "void"))) {
					return true
				} else if (alEqual(op, "l.val.bits") &&
					alTruthy(xaBeLeafRwBoolWordOkP(ref, ks, xaBeLeafRwSites(ref, xaBeLeafRwD0(i)), xaBeLeafRwD0(i)))) {
					return true
				} else {
					return nil
				}
			}(),
			func() any {
				return xaBeLeafRwR7bUsesOkP(ref, cm, v, alTail(ss))
			},
		)
	}
}

// Collect `(v . w)` for every `l.val.bits` word reading any v in ks.
func xaBeLeafRwR7bWords(ref any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaBeLeafRwR7bWords(
			ref,
			alTail(ks),
			xaBeLeafRwR7bWordsV(alHead(ks), xaBeLeafRwSites(ref, alHead(ks)), acc),
		)
	}
}

func xaBeLeafRwR7bWordsV(v any, ss any, acc any) any {
	if (ss == nil) {
		return acc
	} else if (alEq(nth(1, alHead(ss)), alSym("inst")) &&
		alEqual(xaBeLeafRwOp(nth(2, alHead(ss))), "l.val.bits")) {
		return xaBeLeafRwR7bWordsV(v, alTail(ss), alCons(alCons(v, xaBeLeafRwD0(nth(2, alHead(ss)))), acc))
	} else {
		return xaBeLeafRwR7bWordsV(v, alTail(ss), acc)
	}
}

// Rewrite `h.const t` / `h.const nil` edge arguments targeting block parameters in cm across all terminators.
func xaBeLeafRwR7bEdges(ref any, cm any, ns any) any {
	if (ns == nil) {
		return ref
	} else {
		bn := alHead(ns)
		tm := xaBeLeafRbTerm(xaBeLeafRwBlk(ref, bn))
		ntm := xaAirMkTerm(
			xaAirTermOp(tm),
			xaBeLeafRwR7bEops(ref, cm, xaAirTermArgs(tm), nil),
			xaAirTermSrc(tm),
			xaAirTermAttrs(tm),
		)
		return xaBeLeafRwR7bEdges(xaBeLeafRwSetTerm(ref, bn, ntm), cm, alTail(ns))
	}
}

func xaBeLeafRwR7bEops(ref any, cm any, os any, acc any) any {
	if (os == nil) {
		return reverse(acc)
	} else if (pairp(alHead(os)) && alEq(alHead(alHead(os)), alSym("blk-ref"))) {
		b := xaBeLeafRwBlk(ref, nth(1, alHead(os)))
		return xaBeLeafRwR7bEops(
			ref,
			cm,
			alTail(os),
			alCons([]any{
				alSym("blk-ref"),
				nth(1, alHead(os)),
				xaBeLeafRwR7bEargs(ref, cm, nth(2, alHead(os)), xaBeLeafRbParams(b), nil),
			}, acc),
		)
	} else if (pairp(alHead(os)) &&
		alEq(alHead(alHead(os)), alSym("sw-arm")) &&
		pairp(nth(2, alHead(os))) &&
		alEq(alHead(nth(2, alHead(os))), alSym("blk-ref"))) {
		br := nth(2, alHead(os))
		b := xaBeLeafRwBlk(ref, nth(1, br))
		return xaBeLeafRwR7bEops(
			ref,
			cm,
			alTail(os),
			alCons([]any{
				alSym("sw-arm"),
				nth(1, alHead(os)),
				[]any{
					alSym("blk-ref"),
					nth(1, br),
					xaBeLeafRwR7bEargs(ref, cm, nth(2, br), xaBeLeafRbParams(b), nil),
				},
			}, acc),
		)
	} else {
		return xaBeLeafRwR7bEops(ref, cm, alTail(os), alCons(alHead(os), acc))
	}
}

func xaBeLeafRwR7bEargs(ref any, cm any, as any, ps any, acc any) any {
	if ((as == nil) || (ps == nil)) {
		return reverse(acc)
	} else {
		a := alHead(as)
		pn := alHead(alHead(ps))
		na := func() any {
			if alHas(cm, pn) {
				c := xaBeLeafRwR7bOp(ref, cm, a)
				if alTruthy(c) {
					return c
				} else {
					return a
				}
			} else {
				return a
			}
		}()
		return xaBeLeafRwR7bEargs(ref, cm, alTail(as), alTail(ps), alCons(na, acc))
	}
}

// Retype every `l.select` and block parameter in cm to `i64` (rewriting select const operands to 0/1).
func xaBeLeafRwR7bRetype(ref any, cm any, ks any) any {
	if (ks == nil) {
		return ref
	} else {
		v := alHead(ks)
		k := alGet(cm, alHead(ks))
		return xaBeLeafRwR7bRetype(
			func() any {
				if alEq(k, alSym("param")) {
					return xaBeLeafRwRetypeParam(ref, v, "i64")
				} else {
					si := xaBeLeafRwDinst(ref, v)
					return xaBeLeafRwRetypeDst(
						ref,
						v,
						"i64",
						[]any{
							xaBeLeafRwArg(si, 0),
							xaBeLeafRwR7bOp(ref, cm, xaBeLeafRwArg(si, 1)),
							xaBeLeafRwR7bOp(ref, cm, xaBeLeafRwArg(si, 2)),
						},
					)
				}
			}(),
			cm,
			alTail(ks),
		)
	}
}

// (R7b) Promote the maximal closed `val-bool` network of `val` `l.select`s and non-entry `val` block parameters to
// canonical `{0, 1}` `i64` words (unlocking `-> bool` joins, boolean helpers, and `eq` of booleans without `rt_val_t`).
func xaBeLeafRwR7b(ref any) any {
	cm := xaBeLeafRwR7bPrune(ref, xaBeLeafRwR7bGrow(ref, map[any]any{}))
	if (alLen(cm) == 0) {
		return alSym("fail")
	} else {
		ks := mapKeys(cm)
		ws := xaBeLeafRwR7bWords(ref, ks, nil)
		r1 := xaBeLeafRwR7bEdges(ref, cm, alGet(ref, "order"))
		r2 := xaBeLeafRwR7bRetype(r1, cm, ks)
		r3 := xaBeLeafRwBoolWordsRw(r2, ks, ws)
		if (!(alTruthy(xaBeLeafRwClosureEmptyP(r3, ks)))) {
			return alSym("fail")
		} else {
			return xaBeLeafRwDirty(xaBeLeafRwLog(alPut(r3, "vb", xaBeLeafRwSetAdd(alGet(r3, "vb"), ks)), []any{alSym("r7b"), ks}))
		}
	}
}

// Uniform AIR return type of C return type cret: `"f64"` for `f64`, `"i64"` for every other admitted type.
func xaBeLeafRwUniformRet(cret any) any {
	if alEqual(cret, "f64") {
		return "f64"
	} else {
		return "i64"
	}
}

// AIR type of SSA name n in ref ("" when unknown).
func xaBeLeafRwTy(ref any, n any) any {
	d := xaBeLeafRwDef(ref, n)
	if (d == nil) {
		return ""
	} else if alEq(alTail(d), alSym("param")) {
		return alStr(xaAirVParamType(xaBeLeafRwFindParam(xaBeLeafRbParams(xaBeLeafRwBlk(ref, alHead(d))), n)))
	} else {
		return xaBeLeafRwDty(alTail(d))
	}
}

// Sort class of the `ret` operand name v at block bn: `('fx n-or-nil av)` (`val-fx`, with the constant n of an
// in-range `h.const`), `('vb)`, `('bool k)` (a `t`/`nil` constant), `('raw rp av)` (`i64-raw` with provenance),
// `('f64)`, or nil (no sort: declines).
func xaBeLeafRwRetClass(ref any, an any, bn any, v any) any {
	ty := xaBeLeafRwTy(ref, v)
	hc := xaBeLeafRwDop(ref, v, "h.const")
	av := xaBeLeafRwAv(an, bn, []any{alSym("var"), v})
	if alEqual(ty, "f64") {
		return []any{alSym("f64")}
	} else if (alEqual(ty, "i64") &&
		alHas(func() any { if (alGet(ref, "vb") == nil) { return map[any]any{} }; return alGet(ref, "vb") }(), v)) {
		return []any{alSym("vb")}
	} else if alEqual(ty, "i64") {
		if alHas(alGet(ref, "rp"), v) {
			return []any{alSym("raw"), alGet(alGet(ref, "rp"), v), av}
		} else {
			return nil
		}
	} else if (alEqual(ty, "val") && alTruthy(hc) && alTruthy(xaBeLeafRwBoolConst(ref, v))) {
		return []any{alSym("bool"), nth(1, xaBeLeafRwBoolConst(ref, v))}
	} else if (alEqual(ty, "val") &&
		alTruthy(hc) &&
		pairp(xaBeLeafRwArg(hc, 0)) &&
		alEq(alHead(xaBeLeafRwArg(hc, 0)), alSym("imm-i")) &&
		alTruthy(xaBeLeafIvFixP(nth(1, xaBeLeafRwArg(hc, 0))))) {
		return []any{alSym("fx"), nth(1, xaBeLeafRwArg(hc, 0)), av}
	} else if (alEqual(ty, "val") && alTruthy(xaBeLeafIvZ(av))) {
		return []any{alSym("fx"), nil, av}
	} else {
		return nil
	}
}

// Conversion plan of class cl for C return type cret: `('imm n)`, `('var)`, `('sar)`, `('chk-sar lo hi)` (tagged
// word range then `sar 3`), `('chk-s lo hi)` / `('chk-u hi)` (raw word range), or nil (declines).
func xaBeLeafRwR6Plan(cl any, cret any) any {
	k := func() any { if pairp(cl) { return alHead(cl) }; return nil }()
	if (k == nil) {
		if alEqual(cret, "void") {
			return []any{alSym("imm"), 0}
		} else {
			return nil
		}
	} else if alEqual(cret, "void") {
		return []any{alSym("imm"), 0}
	} else if alEqual(cret, "f64") {
		if alEq(k, alSym("f64")) {
			return []any{alSym("var")}
		} else {
			return nil
		}
	} else if alEqual(cret, "bool") {
		if alEq(k, alSym("vb")) {
			return []any{alSym("var")}
		} else if alEq(k, alSym("fx")) {
			return []any{alSym("imm"), 1}
		} else if alEq(k, alSym("bool")) {
			return []any{alSym("imm"), nth(1, cl)}
		} else {
			return nil
		}
	} else if alEq(k, alSym("fx")) {
		return xaBeLeafRwR6Fx(nth(1, cl), nth(2, cl), cret)
	} else if alEq(k, alSym("raw")) {
		return xaBeLeafRwR6Raw(nth(1, cl), nth(2, cl), cret)
	} else {
		return nil
	}
}

func xaBeLeafRwR6Fx(n any, av any, cret any) any {
	rng := func() any {
		if (alEqual(cret, "i64") || alEqual(cret, "int")) {
			return []any{xaBeLeafIvSmin(), xaBeLeafIvSmax()}
		} else if alEqual(cret, "u64") {
			return []any{0, xaBeLeafIvSmax()}
		} else if alEqual(cret, "i32") {
			return []any{(0 - xaBeLeafIvPow2(34)), (xaBeLeafIvPow2(34) - 8)}
		} else if alEqual(cret, "u32") {
			return []any{0, (xaBeLeafIvPow2(35) - 8)}
		} else {
			return nil
		}
	}()
	lo := func() any { if alTruthy(rng) { return nth(0, rng) }; return 0 }()
	hi := func() any { if alTruthy(rng) { return nth(1, rng) }; return 0 }()
	if (rng == nil) {
		return nil
	} else if (alTruthy(n) && ((8 * n) >= lo) && ((8 * n) <= hi)) {
		return []any{alSym("imm"), n}
	} else if ((xaBeLeafIvLo(av) >= lo) && (xaBeLeafIvHi(av) <= hi)) {
		return []any{alSym("sar")}
	} else {
		return []any{alSym("chk-sar"), lo, hi}
	}
}

func xaBeLeafRwSInP(av any, lo any, hi any) any {
	return ((xaBeLeafIvLo(av) >= lo) && (xaBeLeafIvHi(av) <= hi))
}

func xaBeLeafRwR6Raw(rp any, av any, cret any) any {
	m63 := xaBeLeafIvSmax()
	m31 := (xaBeLeafIvPow2(31) - 1)
	m32 := (xaBeLeafIvPow2(32) - 1)
	n31 := (0 - xaBeLeafIvPow2(31))
	if (alEqual(cret, "i64") || alEqual(cret, "int")) {
		if alEq(rp, alSym("signed")) {
			return []any{alSym("var")}
		} else if (xaBeLeafIvUhi(av) <= m63) {
			return []any{alSym("var")}
		} else {
			return []any{alSym("chk-u"), m63}
		}
	} else if alEqual(cret, "u64") {
		if alEq(rp, alSym("unsigned")) {
			return []any{alSym("var")}
		} else if (xaBeLeafIvLo(av) >= 0) {
			return []any{alSym("var")}
		} else {
			return []any{alSym("chk-u"), m63}
		}
	} else if alEqual(cret, "i32") {
		if alEq(rp, alSym("signed")) {
			if alTruthy(xaBeLeafRwSInP(av, n31, m31)) {
				return []any{alSym("var")}
			} else {
				return []any{alSym("chk-s"), n31, m31}
			}
		} else if (xaBeLeafIvUhi(av) <= m31) {
			return []any{alSym("var")}
		} else {
			return []any{alSym("chk-u"), m31}
		}
	} else if alEqual(cret, "u32") {
		if alTruthy(func() any { if alEq(rp, alSym("signed")) { return xaBeLeafRwSInP(av, 0, m32) }; return (xaBeLeafIvUhi(av) <= m32) }()) {
			return []any{alSym("var")}
		} else {
			return []any{alSym("chk-u"), m32}
		}
	} else {
		return nil
	}
}

// Fresh names `(n1 n2 ...)` from bases, threading ref: returns `(names . ref)`.
func xaBeLeafRwFreshes(ref any, bases any, acc any) any {
	if (bases == nil) {
		return alCons(reverse(acc), ref)
	} else {
		r := xaBeLeafRwFresh(ref, alHead(bases))
		return xaBeLeafRwFreshes(alTail(r), alTail(bases), alCons(alHead(r), acc))
	}
}

// Instruction `(= (d ty) (op args...))`.
func xaBeLeafRwMk(d any, ty any, op any, args any) any {
	return xaAirMkInst([]any{[]any{d, ty}}, op, args, nil, nil, nil)
}

// Range-check instructions on word operand x for `x in [lo, hi]` (signed view; `lo = 0` folds to one unsigned
// compare) or unsigned `x <= hi` (lo nil): `(insts . ck-name)`, threading fresh names from base.
func xaBeLeafRwChkInsts(ref any, base any, x any, lo any, hi any) any {
	fr := xaBeLeafRwFreshes(ref, []any{alCat(base, "_rca"), alCat(base, "_rck")}, nil)
	a := nth(0, alHead(fr))
	ck := nth(1, alHead(fr))
	if ((lo == nil) || (lo == 0)) {
		return []any{
			alTail(fr),
			[]any{xaBeLeafRwMk(ck, "b1", "l.ule", []any{x, []any{alSym("imm-i"), hi}})},
			ck,
		}
	} else {
		return []any{
			alTail(fr),
			[]any{
				xaBeLeafRwMk(a, "i64", "l.sub", []any{x, []any{alSym("imm-i"), lo}}),
				xaBeLeafRwMk(ck, "b1", "l.ule", []any{[]any{alSym("var"), a}, []any{alSym("imm-i"), (hi - lo)}}),
			},
			ck,
		}
	}
}

// (R6) Lower the C-ABI return conversion of the reachable `ret` of block bn in that block (Section 3.4 return matrix);
// an unproven range inserts a `PRE` range check whose failure edge enters a fresh cold `(trap "leaf_bail")` block
// (the R0 bail block), legal only at `touched-effect == false`.
func xaBeLeafRwR6(ref any, bn any) any {
	cached := alGet(ref, "r6-an")
	ctch := func() any { if (!(cached == nil)) { return alGet(ref, "r6-tch") }; return nil }()
	ra := func() any { if (!(cached == nil)) { return alCons(ref, cached) }; return xaBeLeafRwAn(ref) }()
	ref1 := alHead(ra)
	an := alTail(ra)
	b := xaBeLeafRwBlk(ref1, bn)
	ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "ret")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
	v := func() any { if (alTruthy(ta) && (alTail(ta) == nil)) { return xaBeLeafRwVname(alHead(ta)) }; return nil }()
	done := alHas(func() any { if (alGet(ref1, "conv") == nil) { return map[any]any{} }; return alGet(ref1, "conv") }(), bn)
	cret := alGet(ref1, "cret")
	plan := func() any {
		if (alTruthy(v) && (!alTruthy(done)) && (!(alEq(an, alSym("fail"))))) {
			return xaBeLeafRwR6Plan(xaBeLeafRwRetClass(ref1, an, bn, v), cret)
		} else if (alTruthy(ta) && (!alTruthy(done)) && alEqual(cret, "void")) {
			return []any{alSym("imm"), 0}
		} else {
			return nil
		}
	}()
	chkP := alAnd(
		plan,
		func() any {
			return ((alLen(alStr(alHead(plan))) >= 3) && alEqual(alSub(alStr(alHead(plan)), 0, 3), "chk"))
		},
	)
	tm := func() any {
		if (!alTruthy(chkP)) {
			return nil
		} else if (!(ctch == nil)) {
			return ctch
		} else {
			return xaBeLeafRwTouched(ref1)
		}
	}()
	if (plan == nil) {
		return alSym("fail")
	} else if (alTruthy(chkP) && (alHas(tm, bn) || alTruthy(xaBeLeafRwNonpreBlkAtP(ref1, an, bn, b)))) {
		return alSym("fail")
	} else {
		r2 := xaBeLeafRwDirty(
			xaBeLeafRwLog(
				xaBeLeafRwConvAdd(xaBeLeafRwR6Apply(ref1, bn, b, v, plan), bn),
				[]any{alSym("r6"), bn, alHead(plan)},
			),
		)
		if alEq(an, alSym("fail")) {
			return r2
		} else {
			return alPut(alPut(r2, "r6-an", an), "r6-tch", func() any { if (tm == nil) { return ctch }; return tm }())
		}
	}
}

// Seed the R6 caches of ref once before a run of R6 attempts: the interval analysis and the touched-effect map of the
// current CFG, so attempts the gate rejects (which keep the previous state) do not recompute them.
func xaBeLeafRwR6Seed(ref any) any {
	ra := xaBeLeafRwAn(ref)
	r1 := alHead(ra)
	an := alTail(ra)
	if alEq(an, alSym("fail")) {
		return r1
	} else {
		tr := xaBeLeafRwTouchedRes(r1)
		return alPut(alPut(alHead(tr), "r6-an", an), "r6-tch", alTail(tr))
	}
}

// Apply conversion plan to ret block bn returning v.
func xaBeLeafRwR6Apply(ref any, bn any, b any, v any, plan any) any {
	k := alHead(plan)
	is := xaBeLeafRbInsts(b)
	if alEq(k, alSym("imm")) {
		return xaBeLeafRwSetTerm(
			ref,
			bn,
			xaAirMkTerm("ret", []any{[]any{alSym("imm-i"), nth(1, plan)}}, nil, nil),
		)
	} else if alEq(k, alSym("var")) {
		return ref
	} else if alEq(k, alSym("sar")) {
		fr := xaBeLeafRwFreshes(ref, []any{alCat(bn, "_rcw"), alCat(bn, "_rcd")}, nil)
		w := nth(0, alHead(fr))
		d := nth(1, alHead(fr))
		return xaBeLeafRwPutBlk(
			alTail(fr),
			xaBeLeafRbMk(
				bn,
				xaBeLeafRbParams(b),
				xaAppendFast(
					is,
					[]any{
						xaBeLeafRwMk(w, "i64", "l.val.bits", []any{[]any{alSym("var"), v}}),
						xaBeLeafRwMk(d, "i64", "l.sar", []any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 3}}),
					},
				),
				xaAirMkTerm("ret", []any{[]any{alSym("var"), d}}, nil, nil),
				xaBeLeafRbAttrs(b),
			),
		)
	} else {
		return xaBeLeafRwR6Chk(ref, bn, b, v, plan)
	}
}

// Range-checked conversion: block bn ends `br ck ok bail`, `ok` returns the converted word, `bail` is cold
// `(trap "leaf_bail")`.
func xaBeLeafRwR6Chk(ref any, bn any, b any, v any, plan any) any {
	sarP := alEq(alHead(plan), alSym("chk-sar"))
	fr := xaBeLeafRwFreshes(
		ref,
		[]any{alCat(bn, "_rcw"), alCat(bn, "_rcd"), alCat(bn, "_rok"), alCat(bn, "_rbail")},
		nil,
	)
	w := nth(0, alHead(fr))
	d := nth(1, alHead(fr))
	okn := nth(2, alHead(fr))
	bln := nth(3, alHead(fr))
	x := func() any { if alTruthy(sarP) { return []any{alSym("var"), w} }; return []any{alSym("var"), v} }()
	ci := xaBeLeafRwChkInsts(
		alTail(fr),
		bn,
		x,
		func() any { if alEq(alHead(plan), alSym("chk-u")) { return nil }; return nth(1, plan) }(),
		func() any { if alEq(alHead(plan), alSym("chk-u")) { return nth(1, plan) }; return nth(2, plan) }(),
	)
	pre := func() any { if alTruthy(sarP) { return []any{xaBeLeafRwMk(w, "i64", "l.val.bits", []any{[]any{alSym("var"), v}})} }; return nil }()
	r1 := xaBeLeafRwPutBlk(
		nth(0, ci),
		xaBeLeafRbMk(
			bn,
			xaBeLeafRbParams(b),
			xaAppendFast(xaBeLeafRbInsts(b), xaAppendFast(pre, nth(1, ci))),
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), nth(2, ci)},
					[]any{alSym("blk-ref"), okn, nil},
					[]any{alSym("blk-ref"), bln, nil},
				},
				nil,
				nil,
			),
			xaBeLeafRbAttrs(b),
		),
	)
	r2 := xaBeLeafRwPutBlk(
		r1,
		xaBeLeafRbMk(
			okn,
			nil,
			func() any { if alTruthy(sarP) { return []any{xaBeLeafRwMk(d, "i64", "l.sar", []any{[]any{alSym("var"), w}, []any{alSym("imm-i"), 3}})} }; return nil }(),
			xaAirMkTerm(
				"ret",
				[]any{func() any { if alTruthy(sarP) { return []any{alSym("var"), d} }; return []any{alSym("var"), v} }()},
				nil,
				nil,
			),
			nil,
		),
	)
	r3 := xaBeLeafRwPutBlk(r2, xaBeLeafRbMk(bln, nil, nil, xaBeLeafRwBailTerm(), []any{"cold"}))
	return xaBeLeafRwConvAdd(
		xaBeLeafRwLog(
			xaBeLeafRwLog(
				alPut(r3, "order", xaBeLeafRwSplice(alGet(r3, "order"), bn, []any{bn, okn, bln})),
				[]any{alSym("r0"), bln, alSym("bail")},
			),
			[]any{alSym("r6ok"), okn},
		),
		okn,
	)
}

// Mark ret block bn converted.
func xaBeLeafRwConvAdd(ref any, bn any) any {
	return alPut(ref, "conv", alPut(func() any { if (alGet(ref, "conv") == nil) { return map[any]any{} }; return alGet(ref, "conv") }(), bn, true))
}

// Ret blocks of ref, in order.
func xaBeLeafRwRetBlks(ref any, ns any) any {
	return xaBeLeafRwRetBlksAcc(ref, ns, nil)
}

func xaBeLeafRwRetBlksAcc(ref any, ns any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else if alEqual(xaBeLeafRwTop(xaBeLeafRwBlk(ref, alHead(ns))), "ret") {
		return xaBeLeafRwRetBlksAcc(ref, alTail(ns), alCons(alHead(ns), acc))
	} else {
		return xaBeLeafRwRetBlksAcc(ref, alTail(ns), acc)
	}
}

// True when the ret operand of block bn has the uniform type ty.
func xaBeLeafRwRetTyOkP(ref any, bn any, ty any) any {
	ta := xaAirTermArgs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, bn)))
	o := func() any { if pairp(ta) { return alHead(ta) }; return nil }()
	return alAnd(
		pairp(ta),
		func() any {
			return alAnd(
				(alTail(ta) == nil),
				func() any {
					return func() any {
						if (pairp(o) && alEq(alHead(o), alSym("imm-i"))) {
							return alEqual(ty, "i64")
						} else if alTruthy(xaBeLeafRwVname(o)) {
							return alEqual(xaBeLeafRwTy(ref, xaBeLeafRwVname(o)), ty)
						} else {
							return nil
						}
					}()
				},
			)
		},
	)
}

// (R6, final) Once every reachable `ret` is converted, the function return type becomes the uniform type.
func xaBeLeafRwR6Final(ref any) any {
	ty := xaBeLeafRwUniformRet(alGet(ref, "cret"))
	rb := xaBeLeafRwRetBlks(ref, alGet(ref, "order"))
	conv := func() any { if (alGet(ref, "conv") == nil) { return map[any]any{} }; return alGet(ref, "conv") }()
	if (pairp(rb) && alTruthy(xaBeLeafRwAllConvP(ref, rb, conv, ty))) {
		return xaBeLeafRwDirty(xaBeLeafRwLog(alPut(ref, "rets", []any{ty}), []any{alSym("r6"), alSym("final"), ty}))
	} else {
		return alSym("fail")
	}
}

func xaBeLeafRwAllConvP(ref any, rb any, conv any, ty any) any {
	if (rb == nil) {
		return true
	} else if (alHas(conv, alHead(rb)) && alTruthy(xaBeLeafRwRetTyOkP(ref, alHead(rb), ty))) {
		return xaBeLeafRwAllConvP(ref, alTail(rb), conv, ty)
	} else {
		return nil
	}
}

// Instruction attrs without keys ks.
func xaBeLeafRwAttrsRm(as any, ks any) any {
	return xaBeLeafRwAttrsRmAcc(as, ks, nil)
}

func xaBeLeafRwAttrsRmAcc(as any, ks any, acc any) any {
	if (as == nil) {
		return reverse(acc)
	} else if (pairp(alHead(as)) && alTruthy(member(alStr(alHead(alHead(as))), ks))) {
		return xaBeLeafRwAttrsRmAcc(alTail(as), ks, acc)
	} else if alTruthy(member(alStr(alHead(as)), ks)) {
		return xaBeLeafRwAttrsRmAcc(alTail(as), ks, acc)
	} else {
		return xaBeLeafRwAttrsRmAcc(alTail(as), ks, alCons(alHead(as), acc))
	}
}

// Flip an integer compare opcode when swapping operands `(imm op x) -> (x op' imm)`.
func xaBeLeafRwSwapCmp(op any) any {
	if alEqual(op, "l.eq") {
		return "l.eq"
	} else if alEqual(op, "l.ne") {
		return "l.ne"
	} else if alEqual(op, "l.lt") {
		return "l.gt"
	} else if alEqual(op, "l.le") {
		return "l.ge"
	} else if alEqual(op, "l.gt") {
		return "l.lt"
	} else if alEqual(op, "l.ge") {
		return "l.le"
	} else if alEqual(op, "l.ult") {
		return "l.ugt"
	} else if alEqual(op, "l.ule") {
		return "l.uge"
	} else if alEqual(op, "l.ugt") {
		return "l.ult"
	} else if alEqual(op, "l.uge") {
		return "l.ule"
	} else {
		return ""
	}
}

// Branch slot (`1` true edge, `2` false edge, or nil) of `(op x (imm-i k))` that proves 64-bit `x != 0`, restricted
// to immediate bounds lowered directly by x86-64 `cmp r, i32` / `test r, r` and AArch64 `cmp-i`/`cmn-i`/`cbz`/`tbz`.
// For `l.ne`/`l.eq` against 0, matches full-width zero tests; for ordered compares against small signed 32-bit
// immediates, matches exact sign/range proofs (`x > c >= 0`, `x >= c >= 1`, `x < c <= 0`, `x <= c <= -1`, `u(x) > u`,
// `u(x) >= u >= 1`) that both MIR verifiers independently re-verify on the final post-peephole machine stream.
func xaBeLeafRwW2Slot(op any, k any) any {
	w := xaBeLeafIvWord(k)
	s := alHead(w)
	u := alTail(w)
	i32P := ((s >= -2147483648) && (s <= 2147483647))
	if (alEqual(op, "l.ne") && (u == 0)) {
		return 1
	} else if (alEqual(op, "l.eq") && (u == 0)) {
		return 2
	} else if (!alTruthy(i32P)) {
		return nil
	} else if (alEqual(op, "l.gt") && (s >= 0)) {
		return 1
	} else if (alEqual(op, "l.gt") && (s <= -1)) {
		return 2
	} else if (alEqual(op, "l.le") && (s >= 0)) {
		return 2
	} else if (alEqual(op, "l.le") && (s <= -1)) {
		return 1
	} else if (alEqual(op, "l.ge") && (s >= 1)) {
		return 1
	} else if (alEqual(op, "l.ge") && (s <= 0)) {
		return 2
	} else if (alEqual(op, "l.lt") && (s <= 0)) {
		return 1
	} else if (alEqual(op, "l.lt") && (s >= 1)) {
		return 2
	} else if alEqual(op, "l.ugt") {
		return 1
	} else if alEqual(op, "l.ule") {
		return 2
	} else if (alEqual(op, "l.uge") && (u >= 1)) {
		return 1
	} else if (alEqual(op, "l.ult") && (u >= 1)) {
		return 2
	} else {
		return nil
	}
}

// Extract `(x-name . nz-slot)` from a 64-bit compare instruction ci against an immediate proving `x != 0`, or nil.
func xaBeLeafRwW2Cmp(ci any) any {
	op := func() any { if alTruthy(ci) { return xaBeLeafRwOp(ci) }; return "" }()
	as := func() any { if alTruthy(ci) { return xaAirInstArgs(ci) }; return nil }()
	a0 := func() any { if pairp(as) { return alHead(as) }; return nil }()
	a1 := func() any { if (pairp(as) && pairp(alTail(as))) { return nth(1, as) }; return nil }()
	if (alTruthy(xaBeLeafRwVname(a0)) &&
		pairp(a1) &&
		alEq(alHead(a1), alSym("imm-i")) &&
		numberp(nth(1, a1))) {
		sl := xaBeLeafRwW2Slot(op, nth(1, a1))
		if alTruthy(sl) {
			return alCons(xaBeLeafRwVname(a0), sl)
		} else {
			return nil
		}
	} else if (alTruthy(xaBeLeafRwVname(a1)) &&
		pairp(a0) &&
		alEq(alHead(a0), alSym("imm-i")) &&
		numberp(nth(1, a0))) {
		sl := xaBeLeafRwW2Slot(xaBeLeafRwSwapCmp(op), nth(1, a0))
		if alTruthy(sl) {
			return alCons(xaBeLeafRwVname(a1), sl)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// W2 witness of divisor dv at block dbn: a surviving nonzero compare (`l.ne`/`l.eq` 0, or ordered nonzero compare
// `l.gt`/`l.le`/`l.ge`/`l.lt`/`l.ugt`/`l.ule`/`l.uge`/`l.ult` against a signed 32-bit immediate) on a word congruent
// to dv itself, or on a word w with `Z(w)` and `dv = (l.sar w' 3)` (w, w' congruent), whose nonzero-edge target has
// that single incoming reference and dominates dbn. Returns `('w2 . sar-p)` or nil.
func xaBeLeafRwW2(ref any, an any, dbn any, dv any) any {
	return xaBeLeafRwW2Ns(ref, an, dbn, dv, alGet(ref, "order"))
}

func xaBeLeafRwW2Ns(ref any, an any, dbn any, dv any, ns any) any {
	if (ns == nil) {
		return nil
	} else {
		r := xaBeLeafRwW2At(ref, an, dbn, dv, alHead(ns))
		if alTruthy(r) {
			return r
		} else {
			return xaBeLeafRwW2Ns(ref, an, dbn, dv, alTail(ns))
		}
	}
}

func xaBeLeafRwW2At(ref any, an any, dbn any, dv any, tn any) any {
	b := xaBeLeafRwBlk(ref, tn)
	ta := func() any { if alEqual(xaBeLeafRwTop(b), "br") { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
	ci := func() any { if alTruthy(ta) { return xaBeLeafRwDinst(ref, xaBeLeafRwVname(alHead(ta))) }; return nil }()
	cm := xaBeLeafRwW2Cmp(ci)
	x := func() any { if alTruthy(cm) { return alHead(cm) }; return nil }()
	sl := func() any { if alTruthy(cm) { return alTail(cm) }; return nil }()
	nz := func() any { if alTruthy(sl) { return nth(1, nth(sl, ta)) }; return nil }()
	cfg := func() any { if alEq(an, alSym("fail")) { return nil }; return alGet(an, "cfg") }()
	dirP := alAnd(
		x,
		func() any {
			return alAnd(
				cfg,
				func() any {
					return (alEqual(x, dv) || alEqual(xaBeLeafIvCkey(cfg, x), xaBeLeafIvCkey(cfg, dv)))
				},
			)
		},
	)
	si := func() any { if alTruthy(dirP) { return nil }; return xaBeLeafRwDop(ref, dv, "l.sar") }()
	sarP := alAnd(
		x,
		func() any {
			return alAnd(
				cfg,
				func() any {
					return alAnd(
						si,
						func() any {
							return alAnd(
								xaBeLeafRwImmP(xaBeLeafRwArg(si, 1), 3),
								func() any {
									return alAnd(
										xaBeLeafRwVname(xaBeLeafRwArg(si, 0)),
										func() any {
											return alAnd(
												alEqual(xaBeLeafIvCkey(cfg, x), xaBeLeafIvCkey(cfg, xaBeLeafRwVname(xaBeLeafRwArg(si, 0)))),
												func() any {
													return xaBeLeafIvZ(xaBeLeafRwAv(an, tn, []any{alSym("var"), x}))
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
	if (alTruthy(nz) &&
		alTruthy(cfg) &&
		(alTruthy(dirP) || alTruthy(sarP)) &&
		alTruthy(xaBeLeafRwSingleEntryP(ref, nz, tn, sl)) &&
		alTruthy(xaBeLeafIvBidx(an, nz)) &&
		alTruthy(xaBeLeafIvBidx(an, dbn)) &&
		alTruthy(xaBeLeafIvDomP(alGet(an, "idom"), xaBeLeafIvBidx(an, nz), xaBeLeafIvBidx(an, dbn)))) {
		return alCons(alSym("w2"), sarP)
	} else {
		return nil
	}
}

// Index of candidate W2 nonzero-branch witnesses `ckey(x) -> list of (tn nz-bidx x sl)` under analysis an:
// walks `order` in O(V) checking `single-entry-p` (O(1) fast-reject on multi-pred blocks via `pc[nz] == 1`).
func xaBeLeafRwW2Index(ref any, an any) any {
	if alEq(an, alSym("fail")) {
		return map[any]any{}
	} else {
		return xaBeLeafRwW2iNs(ref, an, alGet(an, "cfg"), alGet(ref, "order"), map[any]any{})
	}
}

func xaBeLeafRwW2iNs(ref any, an any, cfg any, ns any, wm any) any {
	if (ns == nil) {
		return wm
	} else {
		tn := alHead(ns)
		b := xaBeLeafRwBlk(ref, tn)
		ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
		ci := func() any { if alTruthy(ta) { return xaBeLeafRwDinst(ref, xaBeLeafRwVname(alHead(ta))) }; return nil }()
		cm := xaBeLeafRwW2Cmp(ci)
		x := func() any { if alTruthy(cm) { return alHead(cm) }; return nil }()
		sl := func() any { if alTruthy(cm) { return alTail(cm) }; return nil }()
		nz := func() any { if alTruthy(sl) { return nth(1, nth(sl, ta)) }; return nil }()
		nzbi := func() any { if (alTruthy(nz) && alTruthy(xaBeLeafRwSingleEntryP(ref, nz, tn, sl))) { return xaBeLeafIvBidx(an, nz) }; return nil }()
		if alTruthy(nzbi) {
			k := xaBeLeafIvCkey(cfg, x)
			e := []any{tn, nzbi, x, sl}
			wm1 := alPut(wm, k, alCons(e, func() any { if alHas(wm, k) { return alGet(wm, k) }; return nil }()))
			return xaBeLeafRwW2iNs(ref, an, cfg, alTail(ns), wm1)
		} else {
			return xaBeLeafRwW2iNs(ref, an, cfg, alTail(ns), wm)
		}
	}
}

// Indexed W2 lookup for divisor dv at block dbn via `wm` (walks `idom` in `xa-be-leaf-iv-dom-p` per candidate): returns `('w2 . sar-p)` or nil.
func xaBeLeafRwW2Wm(ref any, an any, wm any, dbn any, dv any) any {
	dbi := func() any { if alEq(an, alSym("fail")) { return nil }; return xaBeLeafIvBidx(an, dbn) }()
	if (dbi == nil) {
		return nil
	} else {
		cfg := alGet(an, "cfg")
		idom := alGet(an, "idom")
		dk := xaBeLeafIvCkey(cfg, dv)
		dHit := func() any { if alHas(wm, dk) { return xaBeLeafRwW2iHit(an, idom, dbi, alGet(wm, dk), nil) }; return nil }()
		if alTruthy(dHit) {
			return alCons(alSym("w2"), nil)
		} else {
			si := xaBeLeafRwDop(ref, dv, "l.sar")
			v0 := func() any { if (alTruthy(si) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(si, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(si, 0)) }; return nil }()
			sk := func() any { if alTruthy(v0) { return xaBeLeafIvCkey(cfg, v0) }; return nil }()
			if (alTruthy(sk) &&
				alHas(wm, sk) &&
				alTruthy(xaBeLeafRwW2iHit(an, idom, dbi, alGet(wm, sk), true))) {
				return alCons(alSym("w2"), true)
			} else {
				return nil
			}
		}
	}
}

func xaBeLeafRwW2iHit(an any, idom any, dbi any, es any, needZ any) any {
	if (es == nil) {
		return nil
	} else if alTruthy(func() any {
		e := alHead(es)
		return alAnd(
			xaBeLeafIvDomP(idom, nth(1, e), dbi),
			func() any {
				return alOr(
					(!alTruthy(needZ)),
					func() any {
						return xaBeLeafIvZ(xaBeLeafRwAv(an, nth(0, e), []any{alSym("var"), nth(2, e)}))
					},
				)
			},
		)
	}()) {
		return nth(0, alHead(es))
	} else {
		return xaBeLeafRwW2iHit(an, idom, dbi, alTail(es), needZ)
	}
}

// Return the SOLE W2 witness block name `tn` for divisor dv at block dbn via `wm` (walks `idom` per candidate), or nil when 0 or >= 2.
func xaBeLeafRwW2SoleWm(ref any, an any, wm any, dbn any, dv any) any {
	dbi := func() any { if alEq(an, alSym("fail")) { return nil }; return xaBeLeafIvBidx(an, dbn) }()
	if (dbi == nil) {
		return nil
	} else {
		cfg := alGet(an, "cfg")
		idom := alGet(an, "idom")
		dk := xaBeLeafIvCkey(cfg, dv)
		acc1 := func() any { if alHas(wm, dk) { return xaBeLeafRwW2iCollect(an, idom, dbi, alGet(wm, dk), nil, nil) }; return nil }()
		if (pairp(acc1) && pairp(alTail(acc1))) {
			return nil
		} else {
			si := xaBeLeafRwDop(ref, dv, "l.sar")
			v0 := func() any { if (alTruthy(si) && alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(si, 1), 3))) { return xaBeLeafRwVname(xaBeLeafRwArg(si, 0)) }; return nil }()
			sk := func() any { if alTruthy(v0) { return xaBeLeafIvCkey(cfg, v0) }; return nil }()
			acc2 := func() any { if (alTruthy(sk) && alHas(wm, sk)) { return xaBeLeafRwW2iCollect(an, idom, dbi, alGet(wm, sk), true, acc1) }; return acc1 }()
			if (pairp(acc2) && (alTail(acc2) == nil)) {
				return alHead(acc2)
			} else {
				return nil
			}
		}
	}
}

func xaBeLeafRwW2iCollect(an any, idom any, dbi any, es any, needZ any, acc any) any {
	if ((es == nil) || (pairp(acc) && pairp(alTail(acc)))) {
		return acc
	} else if alTruthy(func() any {
		e := alHead(es)
		return alAnd(
			(!(alTruthy(member(nth(0, e), acc)))),
			func() any {
				return alAnd(
					xaBeLeafIvDomP(idom, nth(1, e), dbi),
					func() any {
						return alOr(
							(!alTruthy(needZ)),
							func() any {
								return xaBeLeafIvZ(xaBeLeafRwAv(an, nth(0, e), []any{alSym("var"), nth(2, e)}))
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeLeafRwW2iCollect(an, idom, dbi, alTail(es), needZ, alCons(nth(0, alHead(es)), acc))
	} else {
		return xaBeLeafRwW2iCollect(an, idom, dbi, alTail(es), needZ, acc)
	}
}

// Indexed W1/W2 divisor witness derivation using precomputed `wm`.
func xaBeLeafRwDivWitWm(ref any, an any, wm any, dbn any, i any) any {
	op := func() any { if alTruthy(i) { return xaBeLeafRwOp(i) }; return "" }()
	if (!(alTruthy(i) &&
		alTruthy(xaBeX64LeafInP(op, []any{"l.sdiv", "l.srem", "l.udiv", "l.urem"})) &&
		alEqual(xaBeLeafRwDty(i), "i64"))) {
		return nil
	} else {
		dvo := xaBeLeafRwArg(i, 1)
		w1 := (pairp(dvo) &&
			alEq(alHead(dvo), alSym("imm-i")) &&
			numberp(nth(1, dvo)) &&
			(!(alTail(xaBeLeafIvWord(nth(1, dvo))) == 0)))
		if alTruthy(w1) {
			return alCons(alSym("w1"), alTail(xaBeLeafIvWord(nth(1, dvo))))
		} else if ((!(alEq(an, alSym("fail")))) && alTruthy(xaBeLeafRwVname(dvo))) {
			return xaBeLeafRwW2Wm(ref, an, wm, dbn, xaBeLeafRwAliasSrc(ref, xaBeLeafRwVname(dvo), 8))
		} else {
			return nil
		}
	}
}

// Shared W1/W2 divisor witness derivation for a 64-bit integer division instruction `i` in block `dbn` of `ref`:
// returns `('w1 . u)` (u nonzero normalized word), `('w2 . sar-p)`, or nil.
func xaBeLeafRwDivWit(ref any, an any, dbn any, i any) any {
	op := func() any { if alTruthy(i) { return xaBeLeafRwOp(i) }; return "" }()
	if (!(alTruthy(i) &&
		alTruthy(xaBeX64LeafInP(op, []any{"l.sdiv", "l.srem", "l.udiv", "l.urem"})) &&
		alEqual(xaBeLeafRwDty(i), "i64"))) {
		return nil
	} else {
		dvo := xaBeLeafRwArg(i, 1)
		w1 := (pairp(dvo) &&
			alEq(alHead(dvo), alSym("imm-i")) &&
			numberp(nth(1, dvo)) &&
			(!(alTail(xaBeLeafIvWord(nth(1, dvo))) == 0)))
		if alTruthy(w1) {
			return alCons(alSym("w1"), alTail(xaBeLeafIvWord(nth(1, dvo))))
		} else if ((!(alEq(an, alSym("fail")))) && alTruthy(xaBeLeafRwVname(dvo))) {
			return xaBeLeafRwW2(ref, an, dbn, xaBeLeafRwAliasSrc(ref, xaBeLeafRwVname(dvo), 8))
		} else {
			return nil
		}
	}
}

// The divisor value itself through single-source block parameters (a non-entry parameter every incoming reference
// of which passes the same SSA value is that value).
func xaBeLeafRwAliasSrc(ref any, nm any, fuel any) any {
	d := xaBeLeafRwDef(ref, nm)
	src := func() any {
		if (alTruthy(d) &&
			alEq(alTail(d), alSym("param")) &&
			(!(alEqual(alHead(d), alHead(alGet(ref, "order"))))) &&
			(fuel > 0)) {
			return xaBeLeafRwSingleSrc(
				xaBeLeafRwRefsTo(ref, alHead(d)),
				xaBeLeafRwPidx(xaBeLeafRbParams(xaBeLeafRwBlk(ref, alHead(d))), nm, 0),
				nil,
			)
		} else {
			return nil
		}
	}()
	if alTruthy(src) {
		return xaBeLeafRwAliasSrc(ref, src, alWrap((fuel - 1)))
	} else {
		return nm
	}
}

func xaBeLeafRwSingleSrc(rs any, j any, acc any) any {
	if (rs == nil) {
		return acc
	} else if alTruthy(func() any {
		a := xaBeLeafRwVname(nth(j, nth(2, alHead(rs))))
		return alAnd(a, func() any { return ((acc == nil) || alEqual(a, acc)) })
	}()) {
		return xaBeLeafRwSingleSrc(alTail(rs), j, xaBeLeafRwVname(nth(j, nth(2, alHead(rs)))))
	} else {
		return nil
	}
}

// (R9) Strip every `"u32"` attribute from division dn and attach `(attr nz t)` only with a re-derived full-width
// witness (inherited `"nz"` is never trusted). Records the witness for the MIR verifier: `('w1 . u)` with u the
// normalized nonzero divisor word, or `('w2 . sar-p)`.
func xaBeLeafRwR9(ref any, dn any) any {
	ra := xaBeLeafRwAn(ref)
	ref1 := alHead(ra)
	an := alTail(ra)
	d := xaBeLeafRwDef(ref1, dn)
	i := func() any { if (alTruthy(d) && (!(alEq(alTail(d), alSym("param"))))) { return alTail(d) }; return nil }()
	op := func() any { if alTruthy(i) { return xaBeLeafRwOp(i) }; return "" }()
	if ((i == nil) ||
		(!(alTruthy(xaBeX64LeafInP(op, []any{"l.sdiv", "l.srem", "l.udiv", "l.urem"})))) ||
		(!(alEqual(xaBeLeafRwDty(i), "i64")))) {
		return alSym("fail")
	} else {
		wit := xaBeLeafRwDivWit(ref1, an, alHead(d), i)
		as := xaBeLeafRwAttrsRm(xaAirInstAttrs(i), []any{"u32", "nz"})
		ni := xaAirMkInst(
			xaAirInstDsts(i),
			xaAirInstOp(i),
			xaAirInstArgs(i),
			xaAirInstFacts(i),
			xaAirInstSrc(i),
			func() any { if alTruthy(wit) { return xaAppendFast(as, []any{[]any{"nz", true}}) }; return as }(),
		)
		return xaBeLeafRwLog(
			alPut(xaBeLeafRwReplInst(ref1, alHead(d), i, ni), "nz", alPut(func() any { if (alGet(ref1, "nz") == nil) { return map[any]any{} }; return alGet(ref1, "nz") }(), dn, func() any { if alTruthy(wit) { return wit }; return alSym("none") }())),
			[]any{
				alSym("r9"),
				dn,
				func() any { if alTruthy(wit) { return alHead(wit) }; return alSym("none") }(),
			},
		)
	}
}

// Split instruction list `is` at target instruction `ins`: returns `(pre . post)` with `(car post) == ins`, or nil.
func xaBeLeafRwR9gSplit(is any, ins any, pre any) any {
	if (is == nil) {
		return nil
	} else if alEq(alHead(is), ins) {
		return alCons(reverse(pre), is)
	} else {
		return xaBeLeafRwR9gSplit(alTail(is), ins, alCons(alHead(is), pre))
	}
}

// True when every instruction in `pre` is replayable in PRE under `ref` and `an` (PRE_OPS, `bigs`, or witnessed division).
func xaBeLeafRwR9gPreOkP(ref any, an any, dbn any, pre any) any {
	if (pre == nil) {
		return true
	} else if (alTruthy(xaBeLeafRwPreInstP(alHead(pre))) ||
		alTruthy(xaBeLeafRwPreBigP(ref, alHead(pre))) ||
		alTruthy(xaBeLeafRwPreRoP(ref, alHead(pre))) ||
		alTruthy(xaBeLeafRwPreMemP(ref, an, dbn, alHead(pre))) ||
		((!(alEq(an, alSym("fail")))) && (!(xaBeLeafRwDivWit(ref, an, dbn, alHead(pre)) == nil)))) {
		return xaBeLeafRwR9gPreOkP(ref, an, dbn, alTail(pre))
	} else {
		return nil
	}
}

// True when a `('w2 . t)` witness on `dv = (l.sar w 3)` either comes from a loop-header parameter (where MIR `zwalk`
// fails closed on revisited loop labels) OR its `l.sar` is defined in a block NOT dominated by the W2 branch (so the
// `sar` is hoisted above the zero-test and MIR `wwalk` walks past the test on the shifted register).
func xaBeLeafRwR9gSarLoopP(ref any, an any, dbn any, dv any) any {
	dv0 := xaBeLeafRwAliasSrc(ref, dv, 8)
	sd := xaBeLeafRwDef(ref, dv0)
	si := func() any { if (alTruthy(sd) && (!(alEq(alTail(sd), alSym("param"))))) { return alTail(sd) }; return nil }()
	w := func() any {
		if (alTruthy(si) &&
			alEqual(xaBeLeafRwOp(si), "l.sar") &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(si, 1), 3))) {
			return xaBeLeafRwVname(xaBeLeafRwArg(si, 0))
		} else {
			return nil
		}
	}()
	cfg := func() any { if (alTruthy(w) && (!(alEq(an, alSym("fail"))))) { return alGet(an, "cfg") }; return nil }()
	k := func() any { if alTruthy(cfg) { return xaBeLeafIvCkey(cfg, w) }; return nil }()
	d := func() any { if alTruthy(k) { return xaBeLeafRwDef(ref, k) }; return nil }()
	bi := func() any { if (alTruthy(d) && alEq(alTail(d), alSym("param"))) { return xaBeLeafIvBidx(an, alHead(d)) }; return nil }()
	sbi := func() any { if (alTruthy(cfg) && alTruthy(sd)) { return xaBeLeafIvBidx(an, alHead(sd)) }; return nil }()
	w2Ok := alAnd(sbi, func() any { return xaBeLeafRwR9gW2DomsSarP(ref, an, sbi, dbn, dv0) })
	return alOr(
		alAnd(bi, func() any { return alHas(alGet(an, "loops"), bi) }),
		func() any {
			return (!alTruthy(w2Ok))
		},
	)
}

func xaBeLeafRwR9gW2DomsSarP(ref any, an any, sbi any, dbn any, dv0 any) any {
	return xaBeLeafRwR9gW2dsNs(ref, an, sbi, dbn, dv0, alGet(ref, "order"))
}

func xaBeLeafRwR9gW2dsNs(ref any, an any, sbi any, dbn any, dv0 any, ns any) any {
	if (ns == nil) {
		return nil
	} else {
		tn := alHead(ns)
		m := xaBeLeafRwW2At(ref, an, dbn, dv0, tn)
		tbi := func() any { if alTruthy(m) { return xaBeLeafIvBidx(an, tn) }; return nil }()
		if (alTruthy(m) && alTruthy(tbi) && alTruthy(xaBeLeafIvDomP(alGet(an, "idom"), tbi, sbi))) {
			return true
		} else {
			return xaBeLeafRwR9gW2dsNs(ref, an, sbi, dbn, dv0, alTail(ns))
		}
	}
}

// Split block `sbn` at `(pre . post)` into `(br (l.ne dv 0) ok bail)` and log `'R9g` with effect marker `ek`.
func xaBeLeafRwR9gEmit(ref any, sbn any, b any, pre any, post any, dv any, dn any, ek any) any {
	fr := xaBeLeafRwFreshes(ref, []any{alCat(dn, "_r9gc"), alCat(dn, "_r9go"), alCat(dn, "_r9gb")}, nil)
	cn := nth(0, alHead(fr))
	okn := nth(1, alHead(fr))
	bln := nth(2, alHead(fr))
	ci := xaBeLeafRwMk(cn, "b1", "l.ne", []any{[]any{alSym("var"), dv}, []any{alSym("imm-i"), 0}})
	r1 := xaBeLeafRwPutBlk(
		alTail(fr),
		xaBeLeafRbMk(
			sbn,
			xaBeLeafRbParams(b),
			xaAppendFast(pre, []any{ci}),
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), cn},
					[]any{alSym("blk-ref"), okn, nil},
					[]any{alSym("blk-ref"), bln, nil},
				},
				nil,
				nil,
			),
			xaBeLeafRbAttrs(b),
		),
	)
	r2 := xaBeLeafRwPutBlk(r1, xaBeLeafRbMk(okn, nil, post, xaBeLeafRbTerm(b), nil))
	r3 := xaBeLeafRwPutBlk(r2, xaBeLeafRbMk(bln, nil, nil, xaBeLeafRwBailTerm(), []any{"cold"}))
	r4 := xaBeLeafRwExclSplit(
		alPut(r3, "order", xaBeLeafRwSplice(alGet(r3, "order"), sbn, []any{sbn, okn, bln})),
		sbn,
		okn,
	)
	return xaBeLeafRwDirty(xaBeLeafRwLog(r4, []any{alSym("r9g"), sbn, okn, bln, ek}))
}

// True when every instruction in `is` is pure (zero effect entries in `em`).
func xaBeLeafRwR9gNoEffP(is any) any {
	if (is == nil) {
		return true
	} else if alTruthy(xaBeLeafRwEffectOpP(xaBeLeafRwOp(alHead(is)))) {
		return nil
	} else {
		return xaBeLeafRwR9gNoEffP(alTail(is))
	}
}

// (R9g) Guarded division W2 injection at `touched-effect == false` for 64-bit `l.sdiv`/`l.srem`/`l.udiv`/`l.urem` `dn`
// whose variable divisor `dv` has no W1/W2 witness (or a loop-header / hoisted-sar `('w2 . t)` witness whose MIR
// `wwalk`/`zwalk` fails closed): splits `dbn` right before `dn` when `dbn` is untouched, OR splits `dv`'s strictly
// dominating untouched definition block right after `dv` (hoisting the 1-cycle zero-test out of loops into PRE).
func xaBeLeafRwR9g(ref any, dn any) any {
	ra := xaBeLeafRwAn(ref)
	ref1 := alHead(ra)
	an := alTail(ra)
	d := xaBeLeafRwDef(ref1, dn)
	dbn := func() any { if (alTruthy(d) && (!(alEq(alTail(d), alSym("param"))))) { return alHead(d) }; return nil }()
	ins := func() any { if alTruthy(dbn) { return alTail(d) }; return nil }()
	op := func() any { if alTruthy(ins) { return xaBeLeafRwOp(ins) }; return "" }()
	dv := func() any {
		if (alTruthy(ins) &&
			alTruthy(xaBeX64LeafInP(op, []any{"l.sdiv", "l.srem", "l.udiv", "l.urem"})) &&
			alEqual(xaBeLeafRwDty(ins), "i64")) {
			return xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))
		} else {
			return nil
		}
	}()
	wit := func() any { if alTruthy(dv) { return xaBeLeafRwDivWit(ref1, an, dbn, ins) }; return nil }()
	need := alAnd(
		dv,
		func() any {
			return alOr(
				(wit == nil),
				func() any {
					return alAnd(
						alEq(alHead(wit), alSym("w2")),
						func() any {
							return alAnd(alTail(wit), func() any { return xaBeLeafRwR9gSarLoopP(ref1, an, dbn, dv) })
						},
					)
				},
			)
		},
	)
	b := func() any { if alTruthy(need) { return xaBeLeafRwBlk(ref1, dbn) }; return nil }()
	sp := func() any { if alTruthy(b) { return xaBeLeafRwR9gSplit(xaBeLeafRbInsts(b), ins, nil) }; return nil }()
	tch := func() any { if alTruthy(sp) { return xaBeLeafRwTouched(ref1) }; return nil }()
	if (sp == nil) {
		return alSym("fail")
	} else if ((!(alHas(tch, dbn))) && alTruthy(xaBeLeafRwR9gPreOkP(ref1, an, dbn, alHead(sp)))) {
		return xaBeLeafRwR9gEmit(ref1, dbn, b, alHead(sp), alTail(sp), dv, dn, dn)
	} else {
		vd := xaBeLeafRwDef(ref1, dv)
		vbn := func() any { if pairp(vd) { return alHead(vd) }; return nil }()
		dbi := xaBeLeafIvBidx(an, dbn)
		vbi := func() any { if alTruthy(vbn) { return xaBeLeafIvBidx(an, vbn) }; return nil }()
		vb := func() any {
			if (alTruthy(vbn) &&
				(!(alEqual(vbn, dbn))) &&
				(!(alHas(tch, vbn))) &&
				alTruthy(dbi) &&
				alTruthy(vbi) &&
				alTruthy(xaBeLeafIvDomP(alGet(an, "idom"), vbi, dbi))) {
				return xaBeLeafRwBlk(ref1, vbn)
			} else {
				return nil
			}
		}()
		vsp := func() any {
			if (vb == nil) {
				return nil
			} else if alEq(alTail(vd), alSym("param")) {
				return alCons(nil, xaBeLeafRbInsts(vb))
			} else {
				s0 := xaBeLeafRwR9gSplit(xaBeLeafRbInsts(vb), alTail(vd), nil)
				if alTruthy(s0) {
					return alCons(xaAppendFast(alHead(s0), []any{alHead(alTail(s0))}), alTail(alTail(s0)))
				} else {
					return nil
				}
			}
		}()
		if (alTruthy(vsp) &&
			alTruthy(xaBeLeafRwR9gPreOkP(ref1, an, vbn, alHead(vsp))) &&
			alTruthy(xaBeLeafRwR9gNoEffP(alHead(vsp)))) {
			return xaBeLeafRwR9gEmit(ref1, vbn, vb, alHead(vsp), alTail(vsp), dv, dn, alSym("after-pure"))
		} else {
			return alSym("fail")
		}
	}
}

// (R15) Fuse the raw 0/1 selects R7b leaves for a let-bound compound bool phi. Every form is exact on `i64` / `b1`
// values (no analysis needed): `nm = (l.select c (i 1) (i 0))` becomes `(l.zext (type i64) c)`; a range pair
// `nm = (l.select c1 y (i 0))` with y the single-use 0/1 of c2 and `{c1, c2} = {x >= lo, x <= hi}` (signed, lo <= hi)
// becomes `(l.zext (type i64) (l.ule (l.sub x lo) (hi - lo)))` (the signed interval maps onto [0, hi - lo] under the
// wrapping subtraction); and `nm = (l.select (l.eq t (i 0)) a b)` with t the single-use 0/1 of c (and the test read
// once) becomes `(l.select c b a)` (ne keeps the arm order). Returns the new ref (analysis dirtied, names from `xa-be-leaf-rw-fresh`) or 'fail.
func xaBeLeafRwR15(ref any, nm any) any {
	d := xaBeLeafRwDef(ref, nm)
	ins := func() any { if (pairp(d) && (!(alEq(alTail(d), alSym("param"))))) { return alTail(d) }; return nil }()
	sel := alAnd(
		ins,
		func() any {
			return (alEqual(xaBeLeafRwOp(ins), "l.select") && (xaListLen(xaAirInstArgs(ins)) == 3))
		},
	)
	c := func() any { if alTruthy(sel) { return xaBeLeafRwR15B1(ref, xaBeLeafRwArg(ins, 0)) }; return nil }()
	if (c == nil) {
		return alSym("fail")
	} else if alTruthy(xaBeLeafRwR15Eqz(ref, c)) {
		return xaBeLeafRwR15Swap(ref, alHead(d), ins, nm, xaBeLeafRwR15Eqz(ref, c))
	} else if (!(alEqual(xaBeLeafRwDty(ins), "i64"))) {
		return alSym("fail")
	} else if (alTruthy(xaBeLeafRwR15ImmEq(xaBeLeafRwArg(ins, 1), 1)) &&
		alTruthy(xaBeLeafRwR15ImmEq(xaBeLeafRwArg(ins, 2), 0))) {
		return xaBeLeafRwR15Set(ref, alHead(d), ins, nm, nil, c)
	} else if alTruthy(xaBeLeafRwR15ImmEq(xaBeLeafRwArg(ins, 2), 0)) {
		return xaBeLeafRwR15Range(ref, alHead(d), ins, nm, c)
	} else {
		return alSym("fail")
	}
}

// The `b1` variable name of operand o, else nil.
func xaBeLeafRwR15B1(ref any, o any) any {
	v := xaBeLeafRwVname(o)
	if (alTruthy(v) && alEqual(xaBeLeafRwTy(ref, v), "b1")) {
		return v
	} else {
		return nil
	}
}

// The `b1` c when `i64` t is `(l.zext (type i64) c)` or `(l.select c (i 1) (i 0))`, else nil.
func xaBeLeafRwR1501(ref any, t any) any {
	i := func() any { if alTruthy(t) { return xaBeLeafRwDinst(ref, t) }; return nil }()
	if ((i == nil) || (!(alEqual(xaBeLeafRwDty(i), "i64")))) {
		return nil
	} else if (alEqual(xaBeLeafRwOp(i), "l.zext") && alTruthy(xaBeLeafRwR15ZextB1(ref, i))) {
		return xaBeLeafRwR15ZextB1(ref, i)
	} else if (alEqual(xaBeLeafRwOp(i), "l.select") &&
		(xaListLen(xaAirInstArgs(i)) == 3) &&
		alTruthy(xaBeLeafRwR15ImmEq(xaBeLeafRwArg(i, 1), 1)) &&
		alTruthy(xaBeLeafRwR15ImmEq(xaBeLeafRwArg(i, 2), 0))) {
		return xaBeLeafRwR15B1(ref, xaBeLeafRwArg(i, 0))
	} else if alTruthy(t) {
		return nil
	} else {
		return nil
	}
}

// The `b1` source of `(l.zext (type i64) c)` instruction i, else nil.
func xaBeLeafRwR15ZextB1(ref any, i any) any {
	as := xaAirInstArgs(i)
	if ((xaListLen(as) == 2) &&
		pairp(alHead(as)) &&
		alEq(alHead(alHead(as)), alSym("imm-type")) &&
		alEqual(alStr(nth(1, alHead(as))), "i64")) {
		return xaBeLeafRwR15B1(ref, nth(1, as))
	} else {
		return nil
	}
}

// `(c . eq-p)` when `b1` e is `(l.eq t (i 0))` / `(l.ne t (i 0))` (either order) with t the 0/1 of c, e and t each
// read once (so the test and the 0/1 both die once the select reads c), else nil.
func xaBeLeafRwR15Eqz(ref any, e any) any {
	i := xaBeLeafRwDinst(ref, e)
	op := func() any { if alTruthy(i) { return xaBeLeafRwOp(i) }; return "" }()
	ok := alAnd(
		i,
		func() any {
			return ((alEqual(op, "l.eq") || alEqual(op, "l.ne")) && (xaListLen(xaAirInstArgs(i)) == 2))
		},
	)
	a0 := func() any { if alTruthy(ok) { return xaBeLeafRwArg(i, 0) }; return nil }()
	a1 := func() any { if alTruthy(ok) { return xaBeLeafRwArg(i, 1) }; return nil }()
	t0 := func() any {
		if (!alTruthy(ok)) {
			return nil
		} else if alTruthy(xaBeLeafRwR15ImmEq(a1, 0)) {
			return xaBeLeafRwVname(a0)
		} else if alTruthy(xaBeLeafRwR15ImmEq(a0, 0)) {
			return xaBeLeafRwVname(a1)
		} else {
			return nil
		}
	}()
	c := func() any { if (alTruthy(t0) && (xaBeLeafRwNuses(ref, e) == 1) && (xaBeLeafRwNuses(ref, t0) == 1)) { return xaBeLeafRwR1501(ref, t0) }; return nil }()
	if alTruthy(c) {
		return alCons(c, alEqual(op, "l.eq"))
	} else {
		return nil
	}
}

// True when operand o is an immediate whose signed 64-bit word is k.
func xaBeLeafRwR15ImmEq(o any, k any) any {
	w := xaBeLeafRwImmS(o)
	return alAnd(w, func() any { return (w == k) })
}

// Replace the select ins (nm, block bn) by `(l.select c b a)` for an eq test, `(l.select c a b)` for ne.
func xaBeLeafRwR15Swap(ref any, bn any, ins any, nm any, ce any) any {
	a := xaBeLeafRwArg(ins, 1)
	b := xaBeLeafRwArg(ins, 2)
	return xaBeLeafRwDirty(
		xaBeLeafRwLog(
			xaBeLeafRwReplInst(
				ref,
				bn,
				ins,
				xaAirMkInst(
					xaAirInstDsts(ins),
					"l.select",
					[]any{
						[]any{alSym("var"), alHead(ce)},
						func() any { if alTruthy(alTail(ce)) { return b }; return a }(),
						func() any { if alTruthy(alTail(ce)) { return a }; return b }(),
					},
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				),
			),
			[]any{alSym("r15"), bn, nm},
		),
	)
}

// Replace ins (nm, block bn) by `[pre...] nm = (l.zext (type i64) c)`.
func xaBeLeafRwR15Set(ref any, bn any, ins any, nm any, pre any, c any) any {
	return xaBeLeafRwDirty(
		xaBeLeafRwLog(
			xaBeLeafRwReplInstMany(
				ref,
				bn,
				ins,
				xaAppendFast(
					pre,
					[]any{
						xaAirMkInst(
							xaAirInstDsts(ins),
							"l.zext",
							[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), c}},
							nil,
							xaAirInstSrc(ins),
							nil,
						),
					},
				),
			),
			[]any{alSym("r15"), bn, nm},
		),
	)
}

// Range pair: nm = (l.select c1 y (i 0)) with y single-use and the 0/1 of c2, c1 and c2 a lower and an upper signed
// bound on the same `i64` x with lo <= hi; unless lo is 0, c1 or c2 must be single-use, so the fold never grows the
// clone (the two-instruction `l.sub` / `l.ule` replaces y and a dying compare).
func xaBeLeafRwR15Range(ref any, bn any, ins any, nm any, c1 any) any {
	y := xaBeLeafRwVname(xaBeLeafRwArg(ins, 1))
	c2 := func() any { if (alTruthy(y) && (xaBeLeafRwNuses(ref, y) == 1)) { return xaBeLeafRwR1501(ref, y) }; return nil }()
	b1 := func() any { if alTruthy(c2) { return xaBeLeafRwR15Bound(ref, c1) }; return nil }()
	b2 := func() any { if alTruthy(c2) { return xaBeLeafRwR15Bound(ref, c2) }; return nil }()
	lo := func() any {
		if ((b1 == nil) || (b2 == nil)) {
			return nil
		} else if (alEq(nth(1, b1), alSym("lo")) && alEq(nth(1, b2), alSym("hi"))) {
			return nth(2, b1)
		} else if (alEq(nth(1, b1), alSym("hi")) && alEq(nth(1, b2), alSym("lo"))) {
			return nth(2, b2)
		} else {
			return nil
		}
	}()
	hi := func() any {
		if (lo == nil) {
			return nil
		} else if alEq(nth(1, b1), alSym("hi")) {
			return nth(2, b1)
		} else {
			return nth(2, b2)
		}
	}()
	if ((lo == nil) ||
		(!(alEqual(alHead(b1), alHead(b2)))) ||
		(lo > hi) ||
		(!((lo == 0) || (xaBeLeafRwNuses(ref, c1) == 1) || (xaBeLeafRwNuses(ref, c2) == 1)))) {
		return alSym("fail")
	} else {
		r := xaBeLeafRwChkInsts(ref, nm, []any{alSym("var"), alHead(b1)}, lo, hi)
		is := xaBeLeafRwR15Norm(nth(1, r), nil)
		return xaBeLeafRwR15Set(nth(0, r), bn, ins, nm, is, nth(2, r))
	}
}

// Word-normalize the immediates of the range-check instructions is (`xa-be-leaf-iv-word`).
func xaBeLeafRwR15Norm(is any, acc any) any {
	if (is == nil) {
		return reverse(acc)
	} else {
		i := alHead(is)
		return xaBeLeafRwR15Norm(
			alTail(is),
			alCons(xaAirMkInst(
				xaAirInstDsts(i),
				xaAirInstOp(i),
				xaBeLeafRwR15Wargs(xaAirInstArgs(i), nil),
				nil,
				nil,
				nil,
			), acc),
		)
	}
}

func xaBeLeafRwR15Wargs(as any, acc any) any {
	if (as == nil) {
		return reverse(acc)
	} else if (pairp(alHead(as)) && alEq(alHead(alHead(as)), alSym("imm-i"))) {
		return xaBeLeafRwR15Wargs(
			alTail(as),
			alCons([]any{alSym("imm-i"), alHead(xaBeLeafIvWord(nth(1, alHead(as))))}, acc),
		)
	} else {
		return xaBeLeafRwR15Wargs(alTail(as), alCons(alHead(as), acc))
	}
}

// `(x side k)` for a `b1` signed bound c on `i64` variable x: side 'lo for `x >= k` (`x > k - 1`, `k <= x`, ...), 'hi
// for `x <= k`, with k the bound's signed word (an exclusive bound at the end of the signed range fails), else nil.
func xaBeLeafRwR15Bound(ref any, c any) any {
	i := xaBeLeafRwDinst(ref, c)
	op := func() any { if alTruthy(i) { return xaBeLeafRwOp(i) }; return "" }()
	ok := alAnd(
		i,
		func() any {
			return ((xaListLen(xaAirInstArgs(i)) == 2) && alEqual(xaBeLeafRwDty(i), "b1"))
		},
	)
	a0 := func() any { if alTruthy(ok) { return xaBeLeafRwArg(i, 0) }; return nil }()
	a1 := func() any { if alTruthy(ok) { return xaBeLeafRwArg(i, 1) }; return nil }()
	xv := func() any {
		if (!alTruthy(ok)) {
			return nil
		} else if (alTruthy(xaBeLeafRwImmS(a1)) && alTruthy(xaBeLeafRwVname(a0))) {
			return xaBeLeafRwVname(a0)
		} else if (alTruthy(xaBeLeafRwImmS(a0)) && alTruthy(xaBeLeafRwVname(a1))) {
			return xaBeLeafRwVname(a1)
		} else {
			return nil
		}
	}()
	left := alAnd(
		xv,
		func() any {
			return alAnd(xaBeLeafRwVname(a0), func() any { return alEqual(xaBeLeafRwVname(a0), xv) })
		},
	)
	k := func() any { if alTruthy(xv) { return func() any { if alTruthy(left) { return xaBeLeafRwImmS(a1) }; return xaBeLeafRwImmS(a0) }() }; return nil }()
	sop := func() any {
		if (xv == nil) {
			return ""
		} else if alTruthy(left) {
			return op
		} else if alEqual(op, "l.ge") {
			return "l.le"
		} else if alEqual(op, "l.le") {
			return "l.ge"
		} else if alEqual(op, "l.gt") {
			return "l.lt"
		} else if alEqual(op, "l.lt") {
			return "l.gt"
		} else {
			return ""
		}
	}()
	if ((xv == nil) || (!(alEqual(xaBeLeafRwTy(ref, xv), "i64")))) {
		return nil
	} else if alEqual(sop, "l.ge") {
		return []any{xv, alSym("lo"), k}
	} else if alEqual(sop, "l.le") {
		return []any{xv, alSym("hi"), k}
	} else if (alEqual(sop, "l.gt") && (k < xaBeLeafIvSmax())) {
		return []any{xv, alSym("lo"), (k + 1)}
	} else if (alEqual(sop, "l.lt") && (k > (0 - xaBeLeafIvSmax() - 1))) {
		return []any{xv, alSym("hi"), (k - 1)}
	} else {
		return nil
	}
}

// (R16) A tagged word `(= (w i64) (l.val.bits y))` of a fix.word `(l.fix.word x)` becomes x itself when x's low 3
// bits are structurally zero (`xa-be-leaf-rw-r14-zs-p`): the fix.word's bits are then x on every reading. y may also be
// the parameter of a block with exactly one incoming edge that passes such a fix.word (that edge's source dominates
// the block, so x dominates w). Exact; removes the word reads R6 leaves on read-result returns so R12 can cancel them.
func xaBeLeafRwR16(ref any, w any) any {
	x := xaBeLeafRwR16X(ref, w)
	if alTruthy(x) {
		return xaBeLeafRwDirty(
			xaBeLeafRwLog(
				xaBeLeafRwDelDef(xaBeLeafRwSubst(ref, w, []any{alSym("var"), x}), w, alSym("r16")),
				[]any{alSym("r16"), w},
			),
		)
	} else {
		return alSym("fail")
	}
}

// The structurally `Z` fix.word operand x that R16 substitutes for word w, else nil (also the R16 candidate filter).
func xaBeLeafRwR16X(ref any, w any) any {
	i := xaBeLeafRwDop(ref, w, "l.val.bits")
	wd := xaBeLeafRwDef(ref, w)
	wbn := func() any { if pairp(wd) { return alHead(wd) }; return nil }()
	x := func() any {
		if (alTruthy(i) &&
			alTruthy(wbn) &&
			(xaListLen(xaAirInstArgs(i)) == 1) &&
			alEqual(xaBeLeafRwDty(i), "i64")) {
			return xaBeLeafRwR16Src(ref, xaBeLeafRwVname(xaBeLeafRwArg(i, 0)), wbn)
		} else {
			return nil
		}
	}()
	if (alTruthy(x) &&
		alTruthy(xaBeLeafRwR14ZsP(ref, x)) &&
		alTruthy(xaBeLeafRwR16RetP(ref, w, wbn, xaBeLeafRwSites(ref, w)))) {
		return x
	} else {
		return nil
	}
}

// True when w's only read is one `(l.sar|l.shr w (i 3))` in w's block wbn whose only read is wbn's `ret` (an R6
// return conversion).
func xaBeLeafRwR16RetP(ref any, w any, wbn any, ss any) any {
	s := func() any {
		if (pairp(ss) &&
			(alTail(ss) == nil) &&
			alEq(nth(1, alHead(ss)), alSym("inst")) &&
			alEqual(nth(0, alHead(ss)), wbn)) {
			return alHead(ss)
		} else {
			return nil
		}
	}()
	t1 := func() any { if alTruthy(s) { return xaBeLeafRwD0(nth(2, s)) }; return nil }()
	s2 := func() any { if (alTruthy(t1) && alTruthy(xaBeLeafRwSarAUsesP(ss, w, 3, nil))) { return xaBeLeafRwSites(ref, t1) }; return nil }()
	return (pairp(s2) &&
		(alTail(s2) == nil) &&
		alEq(nth(1, alHead(s2)), alSym("term")) &&
		alEqual(nth(0, alHead(s2)), wbn) &&
		alEqual(alStr(xaAirTermOp(nth(2, alHead(s2)))), "ret"))
}

// The fix.word operand x of y, else nil. y is w's only use and either the fix.word itself, defined in w's block wbn or
// in wbn's single predecessor, or wbn's parameter fed by the single incoming edge with a fix.word defined in that
// edge's source; the fix.word has no other use. So the word dies with the rewrite and no raw value is stretched past
// wbn and its predecessor.
func xaBeLeafRwR16Src(ref any, y any, wbn any) any {
	d := func() any { if alTruthy(y) { return xaBeLeafRwDef(ref, y) }; return nil }()
	rs := func() any { if alEqual(wbn, alHead(alGet(ref, "order"))) { return nil }; return xaBeLeafRwRefsTo(ref, wbn) }()
	pb := func() any { if (pairp(rs) && (alTail(rs) == nil) && (!(alEqual(nth(0, alHead(rs)), wbn)))) { return nth(0, alHead(rs)) }; return nil }()
	j := func() any { if (alTruthy(pb) && pairp(d) && alEq(alTail(d), alSym("param")) && alEqual(alHead(d), wbn)) { return xaBeLeafRwPidx(xaBeLeafRbParams(xaBeLeafRwBlk(ref, wbn)), y, 0) }; return nil }()
	z := func() any {
		if alTruthy(j) {
			return xaBeLeafRwVname(nth(j, nth(2, alHead(rs))))
		} else if (pairp(d) && (!(alEq(alTail(d), alSym("param"))))) {
			return y
		} else {
			return nil
		}
	}()
	zd := func() any { if alTruthy(z) { return xaBeLeafRwDef(ref, z) }; return nil }()
	if (pairp(zd) &&
		(xaBeLeafRwNuses(ref, y) == 1) &&
		(xaBeLeafRwNuses(ref, z) == 1) &&
		alTruthy(func() any {
			if alTruthy(j) {
				return alEqual(alHead(zd), pb)
			} else {
				return alOr(
					alEqual(alHead(zd), wbn),
					func() any {
						return alAnd(pb, func() any { return alEqual(alHead(zd), pb) })
					},
				)
			}
		}())) {
		return xaBeLeafRwR14Fixw(ref, z)
	} else {
		return nil
	}
}

// Match `(call.rt (sym rt_b_{u8,i32,i64,f64}_vec_make) k-op init-op)` for destination `dn`, `1 <= k*eb <= 2048` cumulative.
func xaBeLeafRwR5aTa(ref any, ns any, is any, acc any) any {
	if pairp(is) {
		i := alHead(is)
		return xaBeLeafRwR5aTa(
			ref,
			ns,
			alTail(is),
			func() any {
				if (alEqual(xaBeLeafRwOp(i), "l.alloca") &&
					pairp(xaAirInstArgs(i)) &&
					alEq(alHead(xaBeLeafRwArg(i, 0)), alSym("imm-i"))) {
					return alWrap((acc + xaBeLeafAlign16(nth(1, xaBeLeafRwArg(i, 0)))))
				} else {
					return acc
				}
			}(),
		)
	} else if (ns == nil) {
		return acc
	} else {
		return xaBeLeafRwR5aTa(ref, alTail(ns), xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), acc)
	}
}

func xaBeLeafRwR5aConst(ref any, o any) any {
	hi := xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "h.const")
	a0 := func() any { if (alTruthy(hi) && alEqual(xaBeLeafRwDty(hi), "val")) { return xaBeLeafRwArg(hi, 0) }; return nil }()
	if (pairp(a0) &&
		alEq(alHead(a0), alSym("imm-i")) &&
		numberp(nth(1, a0)) &&
		(!(f64p(nth(1, a0)))) &&
		alTruthy(xaBeLeafIvFixP(nth(1, a0)))) {
		return nth(1, a0)
	} else {
		return nil
	}
}

// Constant initial fill bits for `rt_b_f64_vec_make`: accepts an exact IEEE-754 integer `h.const (i n)` (`|n| <= 2^53`,
// identical under all 4 rounding modes with zero `FE_INEXACT`; generic `>=`/`<=` safely declines BigInts) or a static `f64`.
func xaBeLeafRwR5aF64Init(ref any, o any) any {
	hi := xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "h.const")
	a0 := func() any { if (alTruthy(hi) && alEqual(xaBeLeafRwDty(hi), "val")) { return xaBeLeafRwArg(hi, 0) }; return nil }()
	f64s := alGet(ref, "f64s")
	if (pairp(a0) &&
		alEq(alHead(a0), alSym("imm-i")) &&
		numberp(nth(1, a0)) &&
		(!(f64p(nth(1, a0)))) &&
		(nth(1, a0) >= -9007199254740992) &&
		(nth(1, a0) <= 9007199254740992)) {
		return xaBeA64F64ToBits(f64(nth(1, a0)))
	} else if (mapp(f64s) &&
		pairp(a0) &&
		alEq(alHead(a0), alSym("imm-data")) &&
		alHas(f64s, alStr(nth(1, a0)))) {
		return xaBeA64F64ToBits(alGet(f64s, alStr(nth(1, a0))))
	} else {
		return nil
	}
}

func xaBeLeafRwR5aMakeInfo(ref any, dn any) any {
	d := xaBeLeafRwDef(ref, dn)
	abn := func() any { if (alTruthy(d) && (!(alEq(alTail(d), alSym("param"))))) { return alHead(d) }; return nil }()
	ci := func() any { if alTruthy(abn) { return alTail(d) }; return nil }()
	rs := func() any { if alTruthy(ci) { return xaBeLeafRwRtSym(ci) }; return "" }()
	spec := func() any {
		if alEqual(rs, "rt_b_u8_vec_make") {
			return []any{
				"i8",
				1,
				"rt_fbip_u8_vec_set",
				"rt_b_u8_vec_set",
				"rt_b_u8_vec_ref",
				"rt_b_u8_vec_len",
				248,
			}
		} else if alEqual(rs, "rt_b_i32_vec_make") {
			return []any{
				"i32",
				4,
				"rt_fbip_i32_vec_set",
				"rt_b_i32_vec_set",
				"rt_b_i32_vec_ref",
				"rt_b_i32_vec_len",
				184,
			}
		} else if alEqual(rs, "rt_b_i64_vec_make") {
			return []any{
				"i64",
				8,
				"rt_fbip_i64_vec_set",
				"rt_b_i64_vec_set",
				"rt_b_i64_vec_ref",
				"rt_b_i64_vec_len",
				136,
			}
		} else if alEqual(rs, "rt_b_f64_vec_make") {
			return []any{
				"f64",
				8,
				"rt_fbip_f64_vec_set",
				"rt_b_f64_vec_set",
				"rt_b_f64_vec_ref",
				"rt_b_f64_vec_len",
				56,
			}
		} else {
			return nil
		}
	}()
	f64P := alAnd(spec, func() any { return alEqual(nth(0, spec), "f64") })
	k := func() any { if (alTruthy(spec) && (xaListLen(xaAirInstArgs(ci)) == 3)) { return xaBeLeafRwR5aConst(ref, xaBeLeafRwArg(ci, 1)) }; return nil }()
	init := func() any { if alTruthy(k) { return func() any { if alTruthy(f64P) { return xaBeLeafRwR5aF64Init(ref, xaBeLeafRwArg(ci, 2)) }; return xaBeLeafRwR5aConst(ref, xaBeLeafRwArg(ci, 2)) }() }; return nil }()
	eb := func() any { if alTruthy(spec) { return nth(1, spec) }; return 0 }()
	kOk := alAnd(
		spec,
		func() any {
			return (numberp(k) && (!f64p(k)) && (k >= 1) && (k <= alWrap(alDiv(2048, eb))))
		},
	)
	rawB := func() any { if alTruthy(kOk) { return alWrap((k * eb)) }; return 0 }()
	alB := func() any { if (rawB > 0) { return xaBeLeafAlign16(rawB) }; return 0 }()
	initOk := alAnd(
		(!(init == nil)),
		func() any {
			return func() any {
				if alTruthy(f64P) {
					return true
				} else if (eb == 1) {
					return ((init >= 0) && (init <= 255))
				} else if (eb == 4) {
					return ((init >= -2147483648) && (init <= 2147483647))
				} else {
					return true
				}
			}()
		},
	)
	if (alTruthy(kOk) &&
		alTruthy(initOk) &&
		(rawB <= 2048) &&
		(alWrap((xaBeLeafRwR5aTa(ref, alGet(ref, "order"), nil, 0) + alB)) <= 2048)) {
		return []any{abn, ci, nth(0, spec), eb, k, init, alB, spec}
	} else {
		return nil
	}
}

// Greatest-fixpoint closed SSA value network `vset` from `dn`.
func xaBeLeafRwR5aEdgeP(rs any, j any, vset any, allP any) any {
	if (rs == nil) {
		return allP
	} else {
		vn := xaBeLeafRwVname(nth(j, nth(2, alHead(rs))))
		in := alAnd(vn, func() any { return alHas(vset, vn) })
		if (alTruthy(allP) && (!alTruthy(in))) {
			return nil
		} else if ((!alTruthy(allP)) && alTruthy(in)) {
			return true
		} else {
			return xaBeLeafRwR5aEdgeP(alTail(rs), j, vset, allP)
		}
	}
}

// Extra `u8-vec` multi-byte word setter/getter symbols admitted on stack-scratch `u8-vec` allocations.
func xaBeLeafRwR5aU8SetP(rs any) any {
	return (alEqual(rs, "rt_fbip_u8_vec_set_u16") ||
		alEqual(rs, "rt_b_u8_vec_set_u16") ||
		alEqual(rs, "rt_fbip_u8_vec_set_u32") ||
		alEqual(rs, "rt_b_u8_vec_set_u32") ||
		alEqual(rs, "rt_fbip_u8_vec_set_u56") ||
		alEqual(rs, "rt_b_u8_vec_set_u56"))
}

func xaBeLeafRwR5aU8GetP(rs any) any {
	return (alEqual(rs, "rt_b_u8_vec_u16_at") ||
		alEqual(rs, "rt_b_u8_vec_u32_at") ||
		alEqual(rs, "rt_b_u8_vec_u56_at"))
}

// Byte width of an element or multi-byte `u8-vec` load/store type `ty` against `spec`, or `0` when disallowed.
func xaBeLeafRwR5aMemW(spec any, ty any) any {
	if alEqual(ty, nth(0, spec)) {
		return nth(1, spec)
	} else if ((nth(1, spec) == 1) && alEqual(nth(0, spec), "i8")) {
		if alEqual(ty, "i16") {
			return 2
		} else if alEqual(ty, "i32") {
			return 4
		} else if alEqual(ty, "i64") {
			return 8
		} else {
			return 0
		}
	} else {
		return 0
	}
}

func xaBeLeafRwR5aGrow(ref any, spec any, ns any, ps any, j any, rs any, b any, is any, vset any, chg any) any {
	if pairp(ps) {
		pn := alHead(alHead(ps))
		hit := alAnd(
			(!(alHas(vset, pn))),
			func() any {
				return alAnd(
					pairp(rs),
					func() any {
						return alAnd(
							alEqual(alStr(xaAirVParamType(alHead(ps))), "val"),
							func() any {
								return xaBeLeafRwR5aEdgeP(rs, j, vset, nil)
							},
						)
					},
				)
			},
		)
		return xaBeLeafRwR5aGrow(
			ref,
			spec,
			ns,
			alTail(ps),
			alWrap((j + 1)),
			rs,
			b,
			is,
			func() any { if alTruthy(hit) { return alPut(vset, pn, true) }; return vset }(),
			alOr(chg, func() any { return hit }),
		)
	} else if pairp(is) {
		i := alHead(is)
		d0 := xaBeLeafRwD0(i)
		op := xaBeLeafRwOp(i)
		sym := xaBeLeafRwRtSym(i)
		hit := alAnd(
			d0,
			func() any {
				return alAnd(
					(!(alHas(vset, d0))),
					func() any {
						return alOr(
							(alEqual(op, "h.refine") && alHas(vset, xaBeLeafRwVname(xaBeLeafRwArg(i, 0)))),
							func() any {
								return alAnd(
									xaBeLeafRwColdP(b),
									func() any {
										return alAnd(
											alOr(
												alEqual(sym, nth(2, spec)),
												func() any {
													return alOr(
														alEqual(sym, nth(3, spec)),
														func() any {
															return alAnd((nth(1, spec) == 1), func() any { return xaBeLeafRwR5aU8SetP(sym) })
														},
													)
												},
											),
											func() any {
												return ((xaListLen(xaAirInstArgs(i)) == 4) && alHas(vset, xaBeLeafRwVname(xaBeLeafRwArg(i, 1))))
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
		return xaBeLeafRwR5aGrow(
			ref,
			spec,
			ns,
			nil,
			0,
			nil,
			b,
			alTail(is),
			func() any { if alTruthy(hit) { return alPut(vset, d0, true) }; return vset }(),
			alOr(chg, func() any { return hit }),
		)
	} else if pairp(ns) {
		bn := alHead(ns)
		nb := xaBeLeafRwBlk(ref, bn)
		ent := alEqual(bn, alHead(alGet(ref, "order")))
		return xaBeLeafRwR5aGrow(
			ref,
			spec,
			alTail(ns),
			func() any { if alTruthy(ent) { return nil }; return xaBeLeafRbParams(nb) }(),
			0,
			func() any { if alTruthy(ent) { return nil }; return xaBeLeafRwRefsTo(ref, bn) }(),
			nb,
			xaBeLeafRbInsts(nb),
			vset,
			chg,
		)
	} else if alTruthy(chg) {
		return xaBeLeafRwR5aGrow(ref, spec, alGet(ref, "order"), nil, 0, nil, nil, nil, vset, nil)
	} else {
		return xaBeLeafRwR5aPrune(ref, spec, mapKeys(vset), vset, map[any]any{})
	}
}

func xaBeLeafRwR5aPidx(ps any, v any, i any) any {
	if (ps == nil) {
		return -1
	} else if alEqual(alHead(alHead(ps)), v) {
		return i
	} else {
		return xaBeLeafRwR5aPidx(alTail(ps), v, alWrap((i + 1)))
	}
}

func xaBeLeafRwR5aPrune(ref any, spec any, ks any, vset any, acc any) any {
	if (ks == nil) {
		if (alLen(acc) == alLen(vset)) {
			return vset
		} else {
			return xaBeLeafRwR5aPrune(ref, spec, mapKeys(acc), acc, map[any]any{})
		}
	} else {
		v := alHead(ks)
		d := xaBeLeafRwDef(ref, v)
		ok := func() any {
			if (d == nil) {
				return nil
			} else if alEq(alTail(d), alSym("param")) {
				bn := alHead(d)
				j := xaBeLeafRwR5aPidx(xaBeLeafRbParams(xaBeLeafRwBlk(ref, bn)), v, 0)
				rs := xaBeLeafRwRefsTo(ref, bn)
				return alAnd(
					(!(alEqual(bn, alHead(alGet(ref, "order"))))),
					func() any {
						return alAnd(
							(j >= 0),
							func() any {
								return alAnd(pairp(rs), func() any { return xaBeLeafRwR5aEdgeP(rs, j, vset, true) })
							},
						)
					},
				)
			} else {
				i := alTail(d)
				op := xaBeLeafRwOp(alTail(d))
				rs := xaBeLeafRwRtSym(alTail(d))
				return alOr(
					alEqual(rs, "rt_b_u8_vec_make"),
					func() any {
						return alOr(
							alEqual(rs, "rt_b_i32_vec_make"),
							func() any {
								return alOr(
									alEqual(rs, "rt_b_i64_vec_make"),
									func() any {
										return alOr(
											alEqual(rs, "rt_b_f64_vec_make"),
											func() any {
												return alOr(
													(alEqual(op, "h.refine") && alHas(vset, xaBeLeafRwVname(xaBeLeafRwArg(i, 0)))),
													func() any {
														return alAnd(
															alOr(
																alEqual(rs, nth(2, spec)),
																func() any {
																	return alOr(
																		alEqual(rs, nth(3, spec)),
																		func() any {
																			return alAnd((nth(1, spec) == 1), func() any { return xaBeLeafRwR5aU8SetP(rs) })
																		},
																	)
																},
															),
															func() any {
																return alHas(vset, xaBeLeafRwVname(xaBeLeafRwArg(i, 1)))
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
		}()
		return xaBeLeafRwR5aPrune(
			ref,
			spec,
			alTail(ks),
			vset,
			func() any { if alTruthy(ok) { return alPut(acc, v, true) }; return acc }(),
		)
	}
}

// Classify every use of every value in `vset` (`ctx = #(ref spec ety eb k vset vks)`, `acc` map keys 0..6, or `'fail`).
func xaBeLeafRwR5aClassify(ctx any, ks any, ss any, v any, acc any) any {
	if pairp(ss) {
		ref := alVecRef(ctx, 0)
		spec := alVecRef(ctx, 1)
		ety := alVecRef(ctx, 2)
		eb := alVecRef(ctx, 3)
		k := alVecRef(ctx, 4)
		vset := alVecRef(ctx, 5)
		vks := alVecRef(ctx, 6)
		s := alHead(ss)
		bn := nth(0, s)
		i := nth(2, s)
		instP := alEq(nth(1, s), alSym("inst"))
		op := func() any { if alTruthy(instP) { return xaBeLeafRwOp(i) }; return "" }()
		rs := func() any { if alTruthy(instP) { return xaBeLeafRwRtSym(i) }; return "" }()
		as := func() any { if alTruthy(instP) { return xaAirInstArgs(i) }; return nil }()
		na := xaListLen(as)
		mty := func() any { if (pairp(as) && pairp(alHead(as)) && alEq(alHead(alHead(as)), alSym("imm-type"))) { return alStr(nth(1, alHead(as))) }; return "" }()
		mw := xaBeLeafRwR5aMemW(spec, mty)
		nx := func() any {
			if (alTruthy(xaBeLeafRwEdgeSiteP(ref, s, v, vks)) ||
				(alEqual(op, "h.refine") && alHas(vset, xaBeLeafRwD0(i)))) {
				return acc
			} else if (alEqual(op, "l.load") &&
				(na == 3) &&
				alTruthy(xaBeLeafOpTyP(nth(0, as), "i64")) &&
				alTruthy(xaBeLeafRwVarP(nth(1, as), v)) &&
				(alTruthy(xaBeLeafRwImmP(nth(2, as), 3)) || alTruthy(xaBeLeafRwImmP(nth(2, as), -5)))) {
				sl := func() any { if alTruthy(xaBeLeafRwImmP(nth(2, as), 3)) { return 0 }; return 5 }()
				return alPut(acc, sl, alCons(alCons(bn, i), alGet(acc, sl)))
			} else if (((alEqual(op, "l.load") && (na == 3)) ||
					(alEqual(op, "l.store") && (na == 4) && (!(alTruthy(xaBeLeafRwVarP(nth(3, as), v)))))) &&
				(mw > 0) &&
				alTruthy(xaBeLeafRwVarP(nth(1, as), v)) &&
				pairp(nth(2, as)) &&
				alEq(alHead(nth(2, as)), alSym("imm-i")) &&
				numberp(nth(1, nth(2, as))) &&
				(!(f64p(nth(1, nth(2, as))))) &&
				alTruthy(func() any {
					off := (nth(1, nth(2, as)) - 11)
					return ((off >= 0) && ((off + mw) <= (k * eb)) && ((eb == 1) || ((off & alWrap((eb - 1))) == 0)))
				}())) {
				return alPut(acc, 2, alCons(alCons(bn, i), alGet(acc, 2)))
			} else if (((alEqual(op, "l.loadx") && (na == 5)) ||
					(alEqual(op, "l.storex") && (na == 6) && (!(alTruthy(xaBeLeafRwVarP(nth(5, as), v)))))) &&
				(mw > 0) &&
				alTruthy(xaBeLeafRwVarP(nth(1, as), v)) &&
				pairp(nth(3, as)) &&
				alEq(alHead(nth(3, as)), alSym("imm-i")) &&
				numberp(nth(1, nth(3, as))) &&
				(!(f64p(nth(1, nth(3, as))))) &&
				((nth(1, nth(3, as)) == eb) || ((eb == 8) && (nth(1, nth(3, as)) == 1))) &&
				pairp(nth(4, as)) &&
				alEq(alHead(nth(4, as)), alSym("imm-i")) &&
				numberp(nth(1, nth(4, as))) &&
				(!(f64p(nth(1, nth(4, as))))) &&
				(nth(1, nth(4, as)) >= 11) &&
				((nth(1, nth(4, as)) - 11) <= 2147483647)) {
				return alPut(acc, 2, alCons(alCons(bn, i), alGet(acc, 2)))
			} else if (alEqual(op, "l.val.bits") && alTruthy(xaBeLeafRwVarP(nth(0, as), v))) {
				wc := xaBeLeafRwR5aWritChain(
					ref,
					xaBeLeafRwD0(i),
					xaBeLeafRwSites(ref, xaBeLeafRwD0(i)),
					nil,
					nil,
					nil,
					nil,
					nil,
				)
				if alEq(wc, alSym("fail")) {
					return alSym("fail")
				} else {
					return alPut(alPut(alPut(acc, 1, xaAppendFast(nth(0, wc), alGet(acc, 1))), 4, alCons(xaBeLeafRwD0(i), xaAppendFast(nth(1, wc), alGet(acc, 4)))), 6, xaAppendFast(nth(2, wc), alGet(acc, 6)))
				}
			} else if (alTruthy(xaBeLeafRwColdP(xaBeLeafRwBlk(ref, bn))) &&
				(alTruthy(xaBeX64LeafInP(rs, []any{nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec)})) ||
					((eb == 1) && (alTruthy(xaBeLeafRwR5aU8SetP(rs)) || alTruthy(xaBeLeafRwR5aU8GetP(rs))))) &&
				alTruthy(xaBeLeafRwVarP(nth(1, as), v))) {
				if alTruthy(member(bn, alGet(acc, 3))) {
					return acc
				} else {
					return alPut(acc, 3, alCons(bn, alGet(acc, 3)))
				}
			} else {
				return alSym("fail")
			}
		}()
		if alEq(nx, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeLeafRwR5aClassify(ctx, ks, alTail(ss), v, nx)
		}
	} else if (ks == nil) {
		return acc
	} else {
		return xaBeLeafRwR5aClassify(
			ctx,
			alTail(ks),
			xaBeLeafRwSites(alVecRef(ctx, 0), alHead(ks)),
			alHead(ks),
			acc,
		)
	}
}

func xaBeLeafRwR5aWritChain(ref any, w any, ss any, subSs any, sn any, writs any, subs any, tags any) any {
	if pairp(subSs) {
		s := alHead(subSs)
		i := nth(2, s)
		if (alEq(nth(1, s), alSym("inst")) &&
			alEqual(xaBeLeafRwRtSym(i), "rt_w1d_vec_writable") &&
			(xaListLen(xaAirInstArgs(i)) == 2) &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 1), sn))) {
			return xaBeLeafRwR5aWritChain(
				ref,
				w,
				ss,
				alTail(subSs),
				sn,
				alCons(alCons(nth(0, s), i), writs),
				subs,
				tags,
			)
		} else {
			return alSym("fail")
		}
	} else if (ss == nil) {
		return []any{writs, subs, tags}
	} else {
		s := alHead(ss)
		i := nth(2, s)
		if (alEq(nth(1, s), alSym("inst")) &&
			alEqual(xaBeLeafRwOp(i), "l.sub") &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), w)) &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 5))) {
			nsn := xaBeLeafRwD0(i)
			return xaBeLeafRwR5aWritChain(
				ref,
				w,
				alTail(ss),
				xaBeLeafRwSites(ref, nsn),
				nsn,
				writs,
				alCons(nsn, subs),
				tags,
			)
		} else if (alEq(nth(1, s), alSym("inst")) &&
			alEqual(xaBeLeafRwOp(i), "l.and") &&
			alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(i, 0), w)) &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(i, 1), 7))) {
			return xaBeLeafRwR5aWritChain(
				ref,
				w,
				alTail(ss),
				nil,
				nil,
				writs,
				subs,
				alCons(alCons(nth(0, s), i), tags),
			)
		} else {
			return alSym("fail")
		}
	}
}

// Build `M` 8-byte `(l.store i64 sptr off w)` init stores.
func xaBeLeafRwR5aInitStores(sptr any, off any, lim any, w any, acc any) any {
	if (off >= lim) {
		return reverse(acc)
	} else {
		return xaBeLeafRwR5aInitStores(
			sptr,
			alWrap((off + 8)),
			lim,
			w,
			alCons(xaAirMkInst(
				nil,
				"l.store",
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), sptr},
					[]any{alSym("imm-i"), off},
					[]any{alSym("imm-i"), w},
				},
				nil,
				nil,
				nil,
			), acc),
		)
	}
}

// Replace length/header/writable/tag-check instructions with `(l.add (i val-k) (i 0))` (log when `op-str` non-nil).
func xaBeLeafRwR5aFoldConst(ref any, pairs any, valK any, opStr any) any {
	if (pairs == nil) {
		return ref
	} else {
		bn := alHead(alHead(pairs))
		ins := alTail(alHead(pairs))
		d0 := xaBeLeafRwD0(ins)
		ni := xaBeLeafRwMk(d0, "i64", "l.add", []any{[]any{alSym("imm-i"), valK}, []any{alSym("imm-i"), 0}})
		r1 := func() any {
			if alTruthy(xaBeLeafRwBlk(ref, bn)) {
				r0 := xaBeLeafRwReplInst(ref, bn, ins, ni)
				if alTruthy(opStr) {
					return xaBeLeafRwLog(r0, []any{alSym("r5a"), bn, d0, opStr})
				} else {
					return r0
				}
			} else {
				return ref
			}
		}()
		return xaBeLeafRwR5aFoldConst(r1, alTail(pairs), valK, opStr)
	}
}

// Fold newly-constant branches to a fixpoint via `R1` so dead cold fallback blocks prune away.
func xaBeLeafRwR5aFoldBrs(ref any, ns any, chg any, fuel any) any {
	if pairp(ns) {
		r := func() any { if alTruthy(xaBeLeafRwBlk(ref, alHead(ns))) { return xaBeLeafRwR1(ref, alHead(ns)) }; return alSym("fail") }()
		return xaBeLeafRwR5aFoldBrs(
			func() any { if alEq(r, alSym("fail")) { return ref }; return r }(),
			alTail(ns),
			alOr(chg, func() any { return (!(alEq(r, alSym("fail")))) }),
			fuel,
		)
	} else if ((!alTruthy(chg)) || (fuel <= 0)) {
		return ref
	} else {
		ra := xaBeLeafRwAn(xaBeLeafRwDirty(ref))
		if alEq(alTail(ra), alSym("fail")) {
			return alHead(ra)
		} else {
			return xaBeLeafRwR5aFoldBrs(alHead(ra), alGet(alHead(ra), "order"), nil, alWrap((fuel - 1)))
		}
	}
}

// Rewrite surviving cold fallback blocks on `vset` to `(trap "leaf_bail")` strictly when `touched == false`, else `'fail`.
func xaBeLeafRwR5aBailColds(ref any, colds any, tch any) any {
	if (colds == nil) {
		return ref
	} else if (xaBeLeafRwBlk(ref, alHead(colds)) == nil) {
		return xaBeLeafRwR5aBailColds(ref, alTail(colds), tch)
	} else if alHas(tch, alHead(colds)) {
		return alSym("fail")
	} else {
		cbn := alHead(colds)
		cb := xaBeLeafRwBlk(ref, cbn)
		r1 := xaBeLeafRwPutBlk(
			ref,
			xaBeLeafRbMk(cbn, xaBeLeafRbParams(cb), nil, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(cb)),
		)
		return xaBeLeafRwR5aBailColds(xaBeLeafRwLog(r1, []any{alSym("r8"), cbn}), alTail(colds), tch)
	}
}

// Rewrite every element `l.load`/`l.store`/`l.loadx`/`l.storex` on `vset` to base `sptr` with offset shifted by `-11`.
// Lower indexed `f64` stores to `l.bitcast i64` + `l.storex i64` so x86-64 emits a direct SIB store (`45`/`188`)
// instead of an untrackable dynamic `lea`+`movsd` pair.
func xaBeLeafRwR5aRwMems(ref any, mems any, sptr any) any {
	if (mems == nil) {
		return ref
	} else {
		bn := alHead(alHead(mems))
		ins := alTail(alHead(mems))
		if (xaBeLeafRwBlk(ref, bn) == nil) {
			return xaBeLeafRwR5aRwMems(ref, alTail(mems), sptr)
		} else {
			op := xaBeLeafRwOp(ins)
			as := xaAirInstArgs(ins)
			idxP := (alEqual(op, "l.loadx") || alEqual(op, "l.storex"))
			f64Sx := alAnd(alEqual(op, "l.storex"), func() any { return xaBeLeafOpTyP(nth(0, as), "f64") })
			if alTruthy(f64Sx) {
				fr := xaBeLeafRwFresh(ref, "r5f")
				b := alHead(fr)
				r0 := alTail(fr)
				epos := xaBeLeafRwEffPos(xaBeLeafRbInsts(xaBeLeafRwBlk(r0, bn)), ins, 0)
				i0 := xaBeLeafRwMk(b, "i64", "l.bitcast", []any{[]any{alSym("imm-type"), "i64"}, nth(5, as)})
				i1 := xaAirMkInst(
					nil,
					"l.storex",
					[]any{
						[]any{alSym("imm-type"), "i64"},
						[]any{alSym("var"), sptr},
						nth(2, as),
						nth(3, as),
						[]any{alSym("imm-i"), (nth(1, nth(4, as)) - 11)},
						[]any{alSym("var"), b},
					},
					nil,
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				)
				return xaBeLeafRwR5aRwMems(
					xaBeLeafRwLog(
						xaBeLeafRwReplInstMany(r0, bn, ins, []any{i0, i1}),
						[]any{alSym("r5fadd"), bn, b, "l.bitcast", epos},
					),
					alTail(mems),
					sptr,
				)
			} else {
				nas := func() any { if alTruthy(idxP) { return alCons(nth(0, as), alCons([]any{alSym("var"), sptr}, alCons(nth(2, as), alCons(nth(3, as), alCons([]any{alSym("imm-i"), (nth(1, nth(4, as)) - 11)}, func() any { if alEqual(op, "l.storex") { return []any{nth(5, as)} }; return nil }()))))) }; return alCons(nth(0, as), alCons([]any{alSym("var"), sptr}, alCons([]any{alSym("imm-i"), (nth(1, nth(2, as)) - 11)}, func() any { if alEqual(op, "l.store") { return []any{nth(3, as)} }; return nil }()))) }()
				ni := xaAirMkInst(
					xaAirInstDsts(ins),
					xaAirInstOp(ins),
					nas,
					nil,
					xaAirInstSrc(ins),
					xaAirInstAttrs(ins),
				)
				return xaBeLeafRwR5aRwMems(xaBeLeafRwReplInst(ref, bn, ins, ni), alTail(mems), sptr)
			}
		}
	}
}

// Drop `h.refine` in `vset` and simultaneously drop every non-entry block param in `vset` + its incoming `blk-ref` args.
func xaBeLeafRwR5aDrIs(ref any, vset any, ns any, is any) any {
	if pairp(is) {
		i := alHead(is)
		return xaBeLeafRwR5aDrIs(
			func() any { if (alEqual(xaBeLeafRwOp(i), "h.refine") && alHas(vset, xaBeLeafRwD0(i))) { return xaBeLeafRwDelDef(ref, xaBeLeafRwD0(i), alSym("r5a")) }; return ref }(),
			vset,
			ns,
			alTail(is),
		)
	} else if (ns == nil) {
		return ref
	} else {
		return xaBeLeafRwR5aDrIs(ref, vset, alTail(ns), xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))))
	}
}

func xaBeLeafRwR5aDrop(ref any, vset any) any {
	r1 := xaBeLeafRwR5aDrIs(ref, vset, alGet(ref, "order"), nil)
	ord := alGet(r1, "order")
	mm := xaBeLeafRwR5aBuildMasks(r1, vset, alTail(ord), map[any]any{})
	if (alLen(mm) == 0) {
		return r1
	} else {
		return xaBeLeafRwR5aDpBlks(r1, mm, ord)
	}
}

func xaBeLeafRwR5aFilterBy(xs any, mask any, acc any) any {
	if ((xs == nil) || (mask == nil)) {
		return reverse(acc)
	} else {
		return xaBeLeafRwR5aFilterBy(
			alTail(xs),
			alTail(mask),
			func() any { if alTruthy(alHead(mask)) { return alCons(alHead(xs), acc) }; return acc }(),
		)
	}
}

func xaBeLeafRwR5aKm(ps any, vset any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwR5aKm(alTail(ps), vset, alCons((!(alHas(vset, alHead(alHead(ps))))), acc))
	}
}

func xaBeLeafRwR5aBuildMasks(ref any, vset any, ns any, m any) any {
	if (ns == nil) {
		return m
	} else {
		bn := alHead(ns)
		mk := xaBeLeafRwR5aKm(xaBeLeafRbParams(xaBeLeafRwBlk(ref, bn)), vset, nil)
		return xaBeLeafRwR5aBuildMasks(
			ref,
			vset,
			alTail(ns),
			func() any { if alTruthy(member(nil, mk)) { return alPut(m, bn, mk) }; return m }(),
		)
	}
}

func xaBeLeafRwR5aRwBref(op any, mm any) any {
	if (pairp(op) && alEq(alHead(op), alSym("blk-ref")) && alHas(mm, nth(1, op))) {
		return []any{
			alSym("blk-ref"),
			nth(1, op),
			xaBeLeafRwR5aFilterBy(nth(2, op), alGet(mm, nth(1, op)), nil),
		}
	} else {
		return op
	}
}

func xaBeLeafRwR5aRwBrefs(xs any, mm any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafRwR5aRwBrefs(alTail(xs), mm, alCons(xaBeLeafRwR5aRwBref(alHead(xs), mm), acc))
	}
}

func xaBeLeafRwR5aRwOps(os any, mm any, acc any) any {
	if (os == nil) {
		return reverse(acc)
	} else if (pairp(alHead(os)) && alEq(alHead(alHead(os)), alSym("sw-arm"))) {
		return xaBeLeafRwR5aRwOps(
			alTail(os),
			mm,
			alCons(alCons(alSym("sw-arm"), alCons(nth(1, alHead(os)), xaBeLeafRwR5aRwBrefs(alTail(alTail(alHead(os))), mm, nil))), acc),
		)
	} else {
		return xaBeLeafRwR5aRwOps(alTail(os), mm, alCons(xaBeLeafRwR5aRwBref(alHead(os), mm), acc))
	}
}

func xaBeLeafRwR5aDpBlks(ref any, mm any, ns any) any {
	if (ns == nil) {
		return ref
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		tm := xaBeLeafRbTerm(b)
		nps := func() any { if alHas(mm, bn) { return xaBeLeafRwR5aFilterBy(xaBeLeafRbParams(b), alGet(mm, bn), nil) }; return xaBeLeafRbParams(b) }()
		ntm := xaAirMkTerm(
			xaAirTermOp(tm),
			xaBeLeafRwR5aRwOps(xaAirTermArgs(tm), mm, nil),
			xaAirTermSrc(tm),
			xaAirTermAttrs(tm),
		)
		return xaBeLeafRwR5aDpBlks(
			xaBeLeafRwPutBlk(ref, xaBeLeafRbMk(bn, nps, xaBeLeafRbInsts(b), ntm, xaBeLeafRbAttrs(b))),
			mm,
			alTail(ns),
		)
	}
}

// Replace `ci` in `abn` with `(l.alloca (i al-b))` plus either unrolled 8-byte stores (`al-b <= 256`) or a
// compact 3-block bounds-proven init loop (`al-b > 256`, avoiding code bloat up to 2048 B); returns `(ref . log-entry)`.
func xaBeLeafRwR5aEmitAlloc(ref any, abn any, ci any, dn any, sptr any, alB any, iw any) any {
	alI := xaBeLeafRwMk(sptr, "ptr", "l.alloca", []any{[]any{alSym("imm-i"), alB}})
	if (alB <= 256) {
		stIs := xaBeLeafRwR5aInitStores(sptr, 0, alB, iw, nil)
		return alCons(xaBeLeafRwReplInstMany(ref, abn, ci, alCons(alI, stIs)), []any{alSym("r5aswap"), abn, dn, sptr, xaListLen(stIs)})
	} else {
		b := xaBeLeafRwBlk(ref, abn)
		sp := xaBeLeafRwR9gSplit(xaBeLeafRbInsts(b), ci, nil)
		fr := xaBeLeafRwFresh(ref, alCat(dn, "_il"))
		p := alHead(fr)
		r0 := alTail(fr)
		ih := alCat(p, "_h")
		ib := alCat(p, "_b")
		id := alCat(p, "_d")
		ii := alCat(p, "_i")
		ic := alCat(p, "_c")
		in := alCat(p, "_n")
		nw := alShr(alB, 3)
		b0 := xaBeLeafRbMk(
			abn,
			xaBeLeafRbParams(b),
			xaAppendFast(alHead(sp), []any{alI}),
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), ih, []any{[]any{alSym("imm-i"), 0}}}},
				nil,
				nil,
			),
			xaBeLeafRbAttrs(b),
		)
		bh := xaBeLeafRbMk(
			ih,
			[]any{[]any{ii, "i64", nil}},
			[]any{xaBeLeafRwMk(ic, "b1", "l.lt", []any{[]any{alSym("var"), ii}, []any{alSym("imm-i"), nw}})},
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), ic},
					[]any{alSym("blk-ref"), ib, nil},
					[]any{alSym("blk-ref"), id, nil},
				},
				nil,
				nil,
			),
			nil,
		)
		bb := xaBeLeafRbMk(
			ib,
			nil,
			[]any{
				xaAirMkInst(
					nil,
					"l.storex",
					[]any{
						[]any{alSym("imm-type"), "i64"},
						[]any{alSym("var"), sptr},
						[]any{alSym("var"), ii},
						[]any{alSym("imm-i"), 8},
						[]any{alSym("imm-i"), 0},
						[]any{alSym("imm-i"), iw},
					},
					nil,
					nil,
					nil,
				),
				xaBeLeafRwMk(in, "i64", "l.add", []any{[]any{alSym("var"), ii}, []any{alSym("imm-i"), 1}}),
			},
			xaAirMkTerm(
				"jump",
				[]any{[]any{alSym("blk-ref"), ih, []any{[]any{alSym("var"), in}}}},
				nil,
				nil,
			),
			nil,
		)
		bd := xaBeLeafRbMk(id, nil, alTail(alTail(sp)), xaBeLeafRbTerm(b), nil)
		r1 := xaBeLeafRwPutBlk(xaBeLeafRwPutBlk(xaBeLeafRwPutBlk(xaBeLeafRwPutBlk(r0, b0), bh), bb), bd)
		r2 := xaBeLeafRwExclSplit(
			alPut(r1, "order", xaBeLeafRwSplice(alGet(r1, "order"), abn, []any{abn, ih, ib, id})),
			abn,
			id,
		)
		return alCons(r2, []any{alSym("r5aloop"), abn, id, dn, sptr, ih, ib})
	}
}

// Prove every surviving indexed `l.loadx`/`l.storex` in `ms` stays within the exact logical byte payload `[0, lim)`
// (`lim = k * eb`, NOT the 16-byte-rounded `al-b` frame slot) before `R5a` commits the rewrite.
func xaBeLeafRwR5aIdxOkP(ref any, an any, ms any, spec any, lim any) any {
	if (ms == nil) {
		return true
	} else {
		bn := alHead(alHead(ms))
		i := alTail(alHead(ms))
		op := xaBeLeafRwOp(i)
		liveP := ((!(xaBeLeafRwBlk(ref, bn) == nil)) && (alEqual(op, "l.loadx") || alEqual(op, "l.storex")))
		if (!alTruthy(liveP)) {
			return xaBeLeafRwR5aIdxOkP(ref, an, alTail(ms), spec, lim)
		} else {
			as := xaAirInstArgs(i)
			mty := func() any { if (pairp(as) && pairp(alHead(as)) && alEq(alHead(alHead(as)), alSym("imm-type"))) { return alStr(nth(1, alHead(as))) }; return "" }()
			mw := xaBeLeafRwR5aMemW(spec, mty)
			sc := nth(1, nth(3, as))
			disp := (nth(1, nth(4, as)) - 11)
			av := func() any { if alEq(an, alSym("fail")) { return nil }; return xaBeLeafRwAv(an, bn, nth(2, as)) }()
			return alAnd(
				(mw > 0),
				func() any {
					return alAnd(
						vecp(av),
						func() any {
							return alAnd(
								(((sc * xaBeLeafIvLo(av)) + disp) >= 0),
								func() any {
									return alAnd(
										((((sc * xaBeLeafIvHi(av)) + disp) + mw) <= lim),
										func() any {
											return xaBeLeafRwR5aIdxOkP(ref, an, alTail(ms), spec, lim)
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

func xaBeLeafRwR5a(ref any, dn any) any {
	info := xaBeLeafRwR5aMakeInfo(ref, dn)
	if (info == nil) {
		return alSym("fail")
	} else {
		abn := nth(0, info)
		ci := nth(1, info)
		ety := nth(2, info)
		eb := nth(3, info)
		k := nth(4, info)
		init := nth(5, info)
		alB := nth(6, info)
		spec := nth(7, info)
		hdr := (nth(6, spec) + (xaBeX64AlignUp((16 + (k * eb)), 8) * 256))
		vset := xaBeLeafRwR5aGrow(
			ref,
			spec,
			alGet(ref, "order"),
			nil,
			0,
			nil,
			nil,
			nil,
			alPut(map[any]any{}, dn, true),
			nil,
		)
		vks := mapKeys(vset)
		cl := xaBeLeafRwR5aClassify([]any{ref, spec, ety, eb, k, vset, vks}, vks, nil, nil, map[any]any{})
		if alEq(cl, alSym("fail")) {
			return alSym("fail")
		} else {
			r0a := xaBeLeafRwR5aFoldConst(ref, alGet(cl, 0), k, "l.load")
			r0b := xaBeLeafRwR5aFoldConst(r0a, alGet(cl, 5), hdr, "l.load")
			r1 := xaBeLeafRwR5aFoldConst(r0b, alGet(cl, 6), 5, nil)
			r2 := xaBeLeafRwR5aFoldConst(r1, alGet(cl, 1), 1, "call.rt")
			r3 := xaBeLeafRwR5aFoldBrs(r2, nil, true, 8)
			r4 := xaBeLeafRwR5aBailColds(r3, alGet(cl, 3), xaBeLeafRwTouched(r3))
			if (alEq(r4, alSym("fail")) || (xaBeLeafRwBlk(r4, abn) == nil)) {
				return alSym("fail")
			} else {
				ra := xaBeLeafRwAn(r4)
				r4a := alHead(ra)
				an4 := alTail(ra)
				if (!(alTruthy(xaBeLeafRwR5aIdxOkP(r4a, an4, alGet(cl, 2), spec, (k * eb))))) {
					return alSym("fail")
				} else {
					fr := xaBeLeafRwFresh(r4a, alCat(dn, "_stk"))
					sptr := alHead(fr)
					iw := func() any {
						if alEqual(ety, "f64") {
							return init
						} else if (init == 0) {
							return 0
						} else if (eb == 1) {
							return alHead(xaBeLeafIvWord((init * 72340172838076673)))
						} else if (eb == 4) {
							u := func() any { if (init < 0) { return (init + 4294967296) }; return init }()
							return alHead(xaBeLeafIvWord((u + (u * 4294967296))))
						} else {
							return init
						}
					}()
					r5 := xaBeLeafRwR5aRwMems(alTail(fr), alGet(cl, 2), sptr)
					ea := xaBeLeafRwR5aEmitAlloc(r5, abn, ci, dn, sptr, alB, iw)
					r8 := xaBeLeafRwR5aDrop(xaBeLeafRwSweep(alHead(ea), alGet(cl, 4)), vset)
					if (!(alTruthy(xaBeLeafRwClosureEmptyP(r8, mapKeys(vset))))) {
						return alSym("fail")
					} else {
						return xaBeLeafRwDirty(alPut(xaBeLeafRwLog(r8, alTail(ea)), "has-alloca", true))
					}
				}
			}
		}
	}
}

