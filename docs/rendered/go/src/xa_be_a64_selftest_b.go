// [Alien pure view (go) | 63 fns, 0 structs | 0 effectful]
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Regression: GPR moves to or from the 16-byte FP parcopy temps (`mem-16tmp`/`mem-simd`) lower to 8-byte `ldur`/`stur`
// instead of being dropped, so mixed GPR/FP cycles closed through shared raw slots deliver every value.
func xaBeA64ParcopyMixedSelftest() any {
	fr := []any{
		alSym("a64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		nil,
		nil,
		alPut(alPut(map[any]any{}, 0, -96), 1, -104),
		-32,
		-48,
		-64,
		-80,
		112,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		nil,
		nil,
		nil,
		nil,
		map[any]any{},
	}
	s0 := []any{nil, nil, nil}
	c1 := []any{
		alCons("d3", []any{alSym("raw-slot"), 0}),
		alCons([]any{alSym("raw-slot"), 0}, "x5"),
		alCons("x5", "d3"),
	}
	c2 := []any{
		alCons("x5", []any{alSym("raw-slot"), 0}),
		alCons([]any{alSym("raw-slot"), 0}, "d3"),
		alCons("d3", "x5"),
	}
	c3 := []any{
		alCons("x5", []any{alSym("raw-slot"), 1}),
		alCons([]any{alSym("raw-slot"), 1}, "d2"),
		alCons("d2", []any{alSym("raw-slot"), 0}),
		alCons([]any{alSym("raw-slot"), 0}, "x5"),
		alCons("x6", "x7"),
		alCons("x7", "x6"),
	}
	return alAnd(
		alEqual(alHead(xaBeA64MovXloc(alCons(alSym("gpr"), 5), alCons(alSym("mem-16tmp"), -32), fr, s0)), []any{[]any{alSym("ldur-x"), 5, 29, -32}}),
		func() any {
			return alAnd(
				alEqual(alHead(xaBeA64MovXloc(alCons(alSym("mem-16tmp"), -48), alCons(alSym("gpr"), 6), fr, s0)), []any{[]any{alSym("stur-x"), 6, 29, -48}}),
				func() any {
					return alAnd(
						alEqual(alHead(xaBeA64MovXloc(alCons(alSym("gpr"), 7), alCons(alSym("mem-simd"), -64), fr, s0)), []any{[]any{alSym("ldur-x"), 7, 29, -64}}),
						func() any {
							return alAnd(
								alEqual(alHead(xaBeA64MovXloc(alCons(alSym("mem-simd"), -80), alCons(alSym("gpr"), 8), fr, s0)), []any{[]any{alSym("stur-x"), 8, 29, -80}}),
								func() any {
									return alAnd(
										xaBeA64PcmixRun(c1, fr),
										func() any {
											return alAnd(xaBeA64PcmixRun(c2, fr), func() any { return xaBeA64PcmixRun(c3, fr) })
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

// Peephole a single `and-bm x9, x10, #1; cmp x9, #0` test followed by `tail` (and a `.Lc0` flag-dead exit).
func xaBeA64Cmp0TstCase(tail any) any {
	return xaBeA64Peephole(
		append(
			[]any{
				[]any{alSym("lbl"), "cmp0_fn"},
				[]any{alSym("and-bm"), 9, 10, 0, 0},
				[]any{alSym("cmp-i"), 9, 0},
			},
			tail,
		),
	)
}

// Regression: the forward pass drops label 34's repeated `cmp x9, x23` (its only edge already set those flags), so
// the backward pass must keep `lsl + cmp + b.le 34` unfused: a swapped `cmp-r-lsl` would invert what 34's reader sees.
func xaBeA64ShcmpReuseSelftest() any {
	out := xaBeA64Peephole(
		[]any{
			[]any{alSym("lbl"), "shcmp_reuse"},
			[]any{alSym("ldur-x"), 4, 19, 3},
			[]any{alSym("ubfm"), 9, 4, 61, 60},
			[]any{alSym("cmp-r"), 9, 23},
			[]any{alSym("bcond"), "le", 34},
			[]any{alSym("movn"), 0, 63, 0},
			[]any{alSym("b"), 44},
			[]any{alSym("lbl"), 34},
			[]any{alSym("cmp-r"), 9, 23},
			[]any{alSym("bcond"), "lt", 35},
			[]any{alSym("movn"), 0, 31, 0},
			[]any{alSym("b"), 44},
			[]any{alSym("lbl"), 35},
			[]any{alSym("movz"), 0, 8, 0},
			[]any{alSym("lbl"), 44},
			[]any{alSym("ret")},
		},
	)
	if ((!(alTruthy(xaBeA64IrHasOpP(out, alSym("cmp-r-lsl"))))) &&
		alTruthy(xaBeA64IrHasExactOpP(out, []any{alSym("cmp-r"), 9, 23})) &&
		alTruthy(xaBeA64IrHasExactOpP(out, []any{alSym("bcond"), "le", 34}))) {
		return true
	} else {
		panic(alCat("a64 shifted-compare flag-reuse selftest failed: ", formatSexp(out)))
	}
}

// Regression: `and-bm d; cmp-i d 0` -> `tst-bm` clears C (cmp #0 leaves C=1), so it must not fire before a
// carry-dependent reader (b.hi/b.ls/b.hs/b.lo, cset/csel) or a branch whose local target reads the flags.
func xaBeA64Cmp0TstSelftest() any {
	exitTail := []any{
		[]any{alSym("movz"), 0, 1, 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), ".Lc0"},
		[]any{alSym("movz"), 0, 2, 0},
		[]any{alSym("ret")},
	}
	rHi := xaBeA64Cmp0TstCase(alCons([]any{alSym("bcond"), "hi", ".Lc0"}, exitTail))
	rLs := xaBeA64Cmp0TstCase(alCons([]any{alSym("bcond"), "ls", ".Lc0"}, exitTail))
	rHs := xaBeA64Cmp0TstCase(alCons([]any{alSym("bcond"), "hs", ".Lc0"}, exitTail))
	rLo := xaBeA64Cmp0TstCase(alCons([]any{alSym("bcond"), "lo", ".Lc0"}, exitTail))
	rCset := xaBeA64Cmp0TstCase([]any{[]any{alSym("cset"), 0, "hs"}, []any{alSym("ret")}})
	rCsel := xaBeA64Cmp0TstCase([]any{[]any{alSym("csel"), 0, 1, 2, "hi"}, []any{alSym("ret")}})
	rTgt := xaBeA64Cmp0TstCase(
		[]any{
			[]any{alSym("bcond"), "gt", ".Lc1"},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), ".Lc1"},
			[]any{alSym("cset"), 0, "hi"},
			[]any{alSym("ret")},
		},
	)
	rGt := xaBeA64Cmp0TstCase(alCons([]any{alSym("bcond"), "gt", ".Lc0"}, exitTail))
	rCsNe := xaBeA64Cmp0TstCase([]any{[]any{alSym("cset"), 0, "ne"}, []any{alSym("ret")}})
	bad := func() any {
		if alTruthy(xaBeA64IrHasOpP(rHi, alSym("tst-bm"))) {
			return alSym("hi")
		} else if alTruthy(xaBeA64IrHasOpP(rLs, alSym("tst-bm"))) {
			return alSym("ls")
		} else if alTruthy(xaBeA64IrHasOpP(rHs, alSym("tst-bm"))) {
			return alSym("hs")
		} else if alTruthy(xaBeA64IrHasOpP(rLo, alSym("tst-bm"))) {
			return alSym("lo")
		} else if alTruthy(xaBeA64IrHasOpP(rCset, alSym("tst-bm"))) {
			return alSym("cset-hs")
		} else if alTruthy(xaBeA64IrHasOpP(rCsel, alSym("tst-bm"))) {
			return alSym("csel-hi")
		} else if alTruthy(xaBeA64IrHasOpP(rTgt, alSym("tst-bm"))) {
			return alSym("target-hi")
		} else if (!(alTruthy(xaBeA64IrHasExactOpP(rGt, []any{alSym("tst-bm"), 10, 0, 0})))) {
			return alSym("gt-fold")
		} else if (!(alEqual(rCsNe, []any{[]any{alSym("lbl"), "cmp0_fn"}, []any{alSym("and-bm"), 0, 10, 0, 0}, []any{alSym("ret")}}))) {
			return alSym("cset-ne-fold")
		} else {
			return nil
		}
	}()
	if (bad == nil) {
		return true
	} else {
		panic(alCat("a64 cmp0->tst carry selftest failed: ", formatSexp([]any{bad, rHi, rLs, rHs, rLo, rCset, rCsel, rTgt, rGt, rCsNe})))
	}
}

// Add one write to each of `k` consecutive 8-byte frame slots starting at offset `off` in the write-count map `m`.
func xaBeA64R11NilBump(m any, off any, k any) any {
	if (k <= 0) {
		return m
	} else {
		c := alGet(m, off)
		return xaBeA64R11NilBump(
			alPut(m, off, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			alWrap((off + 8)),
			alWrap((k - 1)),
		)
	}
}

// Record the slots one entry nil-init store writes for nil GPR `nreg` and address scratch `areg` (`16`/`17`);
// returns `(cons m abase)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
// local
func xaBeA64R11NilMarkReg(ins any, m any, abase any, nreg any, areg any) any {
	op := alHead(ins)
	if (alEq(op, alSym("stur-x")) &&
		alEqual(nth(1, ins), nreg) &&
		alEqual(nth(2, ins), 29) &&
		(nth(3, ins) >= -256) &&
		(nth(3, ins) <= 255)) {
		return alCons(xaBeA64R11NilBump(m, nth(3, ins), 1), abase)
	} else if (alEq(op, alSym("stp-off")) &&
		alEqual(nth(1, ins), nreg) &&
		alEqual(nth(2, ins), nreg) &&
		alEqual(nth(3, ins), 29) &&
		(nth(4, ins) >= -64) &&
		(nth(4, ins) <= 63)) {
		return alCons(xaBeA64R11NilBump(m, alWrap((nth(4, ins) * 8)), 2), abase)
	} else if (alEq(op, alSym("stp-q-off")) &&
		alEqual(nth(1, ins), 31) &&
		alEqual(nth(2, ins), 31) &&
		alEqual(nth(3, ins), 29) &&
		(nth(4, ins) >= -64) &&
		(nth(4, ins) <= 63)) {
		return alCons(xaBeA64R11NilBump(m, alWrap((nth(4, ins) * 16)), 4), abase)
	} else if (alEq(op, alSym("sub-i")) && alEqual(nth(1, ins), areg) && alEqual(nth(2, ins), 29)) {
		return alCons(m, alWrap((0 - nth(3, ins))))
	} else if (alEq(op, alSym("str-x")) &&
		alEqual(nth(1, ins), nreg) &&
		alEqual(nth(2, ins), areg) &&
		(!(abase == nil))) {
		return alCons(xaBeA64R11NilBump(m, alWrap((abase + nth(3, ins))), 1), abase)
	} else {
		return nil
	}
}

// Record the slots one entry nil-init store writes, tracking the `x17 = x29 - k` base of large offsets; returns
// `(cons m x17)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
func xaBeA64R11NilMark(ins any, m any, x17 any) any {
	return xaBeA64R11NilMarkReg(ins, m, x17, 16, 17)
}

// Walk emitted nil-init instructions for nil GPR `nreg` and address scratch `areg`, requiring broadcast before `stp-q`.
// local
func xaBeA64R11NilWalkReg(xs any, m any, abase any, dup any, nreg any, areg any) any {
	if (xs == nil) {
		return m
	} else if alEqual(alHead(xs), []any{alSym("v-dup-gpr"), alSym("d2"), 31, nreg}) {
		return xaBeA64R11NilWalkReg(alTail(xs), m, abase, true, nreg, areg)
	} else if (alEq(alHead(alHead(xs)), alSym("stp-q-off")) && (!alTruthy(dup))) {
		return nil
	} else {
		r := xaBeA64R11NilMarkReg(alHead(xs), m, abase, nreg, areg)
		if (r == nil) {
			return nil
		} else {
			return xaBeA64R11NilWalkReg(alTail(xs), alHead(r), alTail(r), dup, nreg, areg)
		}
	}
}

// Walk emitted nil-init instructions in order, requiring the nil broadcast before any vector pair store.
// Returns the slot write-count map, or nil when any instruction is rejected.
func xaBeA64R11NilWalk(xs any, m any, x17 any, dup any) any {
	return xaBeA64R11NilWalkReg(xs, m, x17, dup, 16, 17)
}

// True when counted slots `idx..lim-1` each have exactly one write in `m`.
func xaBeA64R11NilOnceP(m any, idx any, lim any) any {
	if (idx >= lim) {
		return true
	} else if alEqual(alGet(m, xaBeA64GcSlotOff(idx)), 1) {
		return xaBeA64R11NilOnceP(m, alWrap((idx + 1)), lim)
	} else {
		return nil
	}
}

// True when nil initialization of slots `idx..lim-1` (both `x16` and `x17` nil-register paths) writes each slot once
// and nothing else: no `N % 4` tail is missed and no store lands past the counted frame.
func xaBeA64R11NilExactP(idx any, lim any) any {
	m16 := xaBeA64R11NilWalkReg(
		reverse(nth(0, xaBeA64InitNilSlots(idx, lim, []any{nil, nil, nil}))),
		map[any]any{},
		nil,
		nil,
		16,
		17,
	)
	m17 := xaBeA64R11NilWalkReg(
		reverse(nth(0, xaBeA64InitNilSlotsReg(17, idx, lim, []any{nil, nil, nil}))),
		map[any]any{},
		nil,
		nil,
		17,
		16,
	)
	return alAnd(
		(!(m16 == nil)),
		func() any {
			return alAnd(
				(alLen(m16) == alWrap((lim - idx))),
				func() any {
					return alAnd(
						xaBeA64R11NilOnceP(m16, idx, lim),
						func() any {
							return alAnd(
								(!(m17 == nil)),
								func() any {
									return alAnd(
										(alLen(m17) == alWrap((lim - idx))),
										func() any {
											return xaBeA64R11NilOnceP(m17, idx, lim)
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

// Check every root-slot start `idx..9` against every frame size from `lim` through 140 (past the 127-slot imm7 edge).
func xaBeA64R11NilSweep(idx any, lim any) any {
	if (idx > 9) {
		return true
	} else if (lim > 140) {
		return xaBeA64R11NilSweep(alWrap((idx + 1)), alWrap((idx + 1)))
	} else if alTruthy(xaBeA64R11NilExactP(idx, lim)) {
		return xaBeA64R11NilSweep(idx, alWrap((lim + 1)))
	} else {
		return nil
	}
}

// Build `n` placeholder instructions so latch-search bounds can be exercised.
func xaBeA64R11Nops(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaBeA64R11Nops(alWrap((n - 1)), alCons([]any{alSym("nop")}, acc))
	}
}

// Exercise branch-to-select acceptance for every arm form and each rejection guard (al/nv, cbz, non-unit or SP
// adds, shifted or wide constants, SP destinations and arms longer than one instruction).
func xaBeA64R11SelectEdgeP() any {
	j := []any{[]any{alSym("lbl"), 12}}
	return (alEqual(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "lt", 12},
			alCons([]any{alSym("mov-rr"), 3, 4}, j),
			12,
		), []any{alSym("csel"), 3, 3, 4, "lt"}) &&
		alEqual(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "hi", 12},
			alCons([]any{alSym("neg-r"), 3, 4}, j),
			12,
		), []any{alSym("csneg"), 3, 3, 4, "hi"}) &&
		alEqual(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "vs", 12},
			alCons([]any{alSym("mvn-r"), 3, 3}, j),
			12,
		), []any{alSym("csinv"), 3, 3, 3, "vs"}) &&
		alEqual(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "mi", 12},
			alCons([]any{alSym("movz"), 5, 0, 0}, j),
			12,
		), []any{alSym("csel"), 5, 5, 31, "mi"}) &&
		alEqual(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "pl", 12},
			alCons([]any{alSym("movz"), 5, 1, 0}, j),
			12,
		), []any{alSym("csinc"), 5, 5, 31, "pl"}) &&
		alEqual(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "ne", 12},
			[]any{[]any{alSym("mov-rr"), 3, 4}, []any{alSym("lbl"), 13}, []any{alSym("lbl"), 12}},
			12,
		), []any{alSym("csel"), 3, 3, 4, "ne"}) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "al", 12},
			alCons([]any{alSym("mov-rr"), 3, 4}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "nv", 12},
			alCons([]any{alSym("mov-rr"), 3, 4}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect([]any{alSym("cbz"), 3, 12}, alCons([]any{alSym("mov-rr"), 3, 4}, j), 12) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			alCons([]any{alSym("add-i"), 3, 4, 2}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			alCons([]any{alSym("add-i"), 3, 31, 1}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			alCons([]any{alSym("mov-rr"), 31, 4}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			alCons([]any{alSym("movz"), 3, 1, 1}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			alCons([]any{alSym("movz"), 3, 2, 0}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			alCons([]any{alSym("movn"), 3, 1, 0}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			alCons([]any{alSym("sub-i"), 3, 4, 1}, j),
			12,
		) == nil) &&
		(xaBeA64PeepBranchSelect(
			[]any{alSym("bcond"), "eq", 12},
			[]any{[]any{alSym("mov-rr"), 3, 4}, []any{alSym("add-i"), 3, 3, 1}, []any{alSym("lbl"), 12}},
			12,
		) == nil))
}

// Exercise loop rotation for cbz tests and terminator predecessors, and its al, compare-fuel, foreign-label,
// latch-adjacency and latch-distance guards.
func xaBeA64R11RotateEdgeP() any {
	cbzIr := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("movz"), 0, 3, 0},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cbz"), 0, 12},
		[]any{alSym("lbl"), 11},
		[]any{alSym("sub-i"), 0, 0, 1},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	cbzOut := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("movz"), 0, 3, 0},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 11},
		[]any{alSym("sub-i"), 0, 0, 1},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cbnz"), 0, 11},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	retIr := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cmp-i"), 0, 3},
		[]any{alSym("bcond"), "ge", 12},
		[]any{alSym("lbl"), 11},
		[]any{alSym("add-i"), 0, 0, 1},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	retOut := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 11},
		[]any{alSym("add-i"), 0, 0, 1},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cmp-i"), 0, 3},
		[]any{alSym("bcond"), "lt", 11},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	alIr := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cmp-i"), 0, 3},
		[]any{alSym("bcond"), "al", 12},
		[]any{alSym("lbl"), 11},
		[]any{alSym("add-i"), 0, 0, 1},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	fuelIr := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cmp-i"), 0, 3},
		[]any{alSym("cmp-i"), 1, 3},
		[]any{alSym("tst-r"), 0, 1},
		[]any{alSym("bcond"), "ge", 12},
		[]any{alSym("lbl"), 11},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	extIr := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cmp-i"), 0, 3},
		[]any{alSym("bcond"), "ge", 12},
		[]any{alSym("lbl"), 11},
		[]any{alSym("lbl"), "g"},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	gapIr := []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cmp-i"), 0, 3},
		[]any{alSym("bcond"), "ge", 12},
		[]any{alSym("lbl"), 11},
		[]any{alSym("b"), 10},
		[]any{alSym("nop")},
		[]any{alSym("lbl"), 12},
		[]any{alSym("ret")},
	}
	farIr := alCons([]any{alSym("lbl"), "f"}, alCons([]any{alSym("lbl"), 10}, alCons([]any{alSym("cbz"), 0, 12}, alCons([]any{alSym("lbl"), 11}, xaBeA64R11Nops(96, []any{[]any{alSym("b"), 10}, []any{alSym("lbl"), 12}, []any{alSym("ret")}})))))
	return (alEqual(xaBeA64PeepRotateLoops(cbzIr, nil), cbzOut) &&
		alEqual(xaBeA64PeepRotateLoops(retIr, nil), retOut) &&
		alEqual(xaBeA64PeepRotateLoops(alIr, nil), alIr) &&
		alEqual(xaBeA64PeepRotateLoops(fuelIr, nil), fuelIr) &&
		alEqual(xaBeA64PeepRotateLoops(extIr, nil), extIr) &&
		alEqual(xaBeA64PeepRotateLoops(gapIr, nil), gapIr) &&
		alEqual(xaBeA64PeepRotateLoops(farIr, nil), farIr))
}

// Exercise address folding across an independent load against aliasing middles (writes to an address component,
// index reads of the temporary, stores), a stored address, nonzero displacements and a shift/width mismatch.
func xaBeA64R11AddrEdgeP() any {
	adr := []any{alSym("add-r"), 13, 8, 12}
	mem := []any{alSym("ldur-x"), 15, 13, 0}
	return (alEqual(xaBeA64PeepBwdFoldAddrMiddle(adr, []any{alSym("ldur-x"), 14, 9, 8}, mem, 0), []any{alSym("ldr-rx"), 15, 8, 12, 0}) &&
		(xaBeA64PeepBwdFoldAddrMiddle(adr, []any{alSym("ldur-x"), 12, 9, 8}, mem, 0) == nil) &&
		(xaBeA64PeepBwdFoldAddrMiddle(adr, []any{alSym("ldur-x"), 13, 9, 8}, mem, 0) == nil) &&
		(xaBeA64PeepBwdFoldAddrMiddle(adr, []any{alSym("ldr-rx"), 14, 9, 13, 1}, mem, 0) == nil) &&
		(xaBeA64PeepBwdFoldAddrMiddle(adr, []any{alSym("str-x"), 14, 9, 8}, mem, 0) == nil) &&
		(xaBeA64PeepBwdFoldAddrMiddle(
			adr,
			[]any{alSym("ldur-x"), 14, 9, 8},
			[]any{alSym("stur-x"), 13, 13, 0},
			0,
		) == nil) &&
		(xaBeA64PeepBwdFoldAddrMiddle(
			adr,
			[]any{alSym("ldur-x"), 14, 9, 8},
			[]any{alSym("ldur-x"), 15, 13, 8},
			0,
		) == nil) &&
		(xaBeA64PeepBwdFoldAddrMiddle(
			[]any{alSym("add-r-lsl"), 13, 8, 12, 2},
			[]any{alSym("ldur-x"), 14, 9, 8},
			mem,
			0,
		) == nil))
}

// Exercise adjacent frame reload removal against register, width, pair-slot, header-word and alloca-floor mismatches.
func xaBeA64R11ReloadEdgeP() any {
	keep := []any{
		[]any{alSym("stur-x"), 0, 29, -24},
		[]any{alSym("ldur-x"), 1, 29, -24},
		[]any{alSym("stur-w"), 2, 29, -32},
		[]any{alSym("ldur-x"), 2, 29, -32},
		[]any{alSym("stp-off"), 3, 4, 29, -6},
		[]any{alSym("ldur-x"), 3, 29, -40},
		[]any{alSym("stur-x"), 5, 29, -8},
		[]any{alSym("ldur-x"), 5, 29, -8},
		[]any{alSym("stur-x"), 6, 29, -72},
		[]any{alSym("ldur-x"), 6, 29, -72},
		[]any{alSym("ret")},
	}
	drop := []any{
		[]any{alSym("stp-off"), 3, 3, 29, -6},
		[]any{alSym("ldur-x"), 3, 29, -40},
		[]any{alSym("ldur-x"), 3, 29, -48},
		[]any{alSym("ret")},
	}
	return (alEqual(xaBeA64PeepFinalReloads(keep, -64, nil), keep) &&
		alEqual(xaBeA64PeepFinalReloads(drop, -64, nil), []any{[]any{alSym("stp-off"), 3, 3, 29, -6}, []any{alSym("ret")}}))
}

// Exhaustive and edge-case checks for the R5 late peepholes; returns the name of the first failing family, or nil.
func xaBeA64R11PeepEdgeSelftest() any {
	if (!(alTruthy(xaBeA64R11NilSweep(0, 0)))) {
		return "nil-init sweep"
	} else if (!(alTruthy(xaBeA64R11NilExactP(0, 257)) &&
		alTruthy(xaBeA64R11NilExactP(3, 300)) &&
		alTruthy(xaBeA64R11NilExactP(119, 127)) &&
		alTruthy(xaBeA64R11NilExactP(122, 140)) &&
		alTruthy(xaBeA64R11NilExactP(126, 131)) &&
		alTruthy(xaBeA64R11NilExactP(127, 135)))) {
		return "nil-init edges"
	} else if (!alTruthy(xaBeA64R11SelectEdgeP())) {
		return "branch-select"
	} else if (!alTruthy(xaBeA64R11RotateEdgeP())) {
		return "loop rotation"
	} else if (!alTruthy(xaBeA64R11AddrEdgeP())) {
		return "address folding"
	} else if (!alTruthy(xaBeA64R11ReloadEdgeP())) {
		return "frame reloads"
	} else {
		return nil
	}
}

// Round 6 AArch64 selftest covering branch-sensitive const/tag propagation, signed range-check fusion,
// 3-insn mul+pure+add -> madd, movz sinking, CFG [x28+224] MV-clear DSE, sibling TCO, and cold-call shrink-wrapping.
func xaBeA64R6CodegenSelftest() any {
	_branchSensitiveConstTagVals := xaBeA64R6CodegenSelftestBranchSensitiveConstTag()
	ktOut := alHead(_branchSensitiveConstTagVals)
	tagOut := nth(1, _branchSensitiveConstTagVals)
	rngOut := nth(2, _branchSensitiveConstTagVals)
	rng2Out := nth(3, _branchSensitiveConstTagVals)
	rngBadOut := nth(4, _branchSensitiveConstTagVals)
	maddOut := nth(5, _branchSensitiveConstTagVals)
	sinkOut := nth(6, _branchSensitiveConstTagVals)
	mvFwdOut := nth(7, _branchSensitiveConstTagVals)
	mvBwdOut := nth(8, _branchSensitiveConstTagVals)
	mvKeepOut := nth(9, _branchSensitiveConstTagVals)
	frTco := nth(10, _branchSensitiveConstTagVals)
	tcoOut := nth(11, _branchSensitiveConstTagVals)
	tcoEscOut := xaBeA64R6CodegenSelftestTcoEscOut(frTco)
	_coldCallShrinkWrapVals := xaBeA64R6CodegenSelftestColdCallShrinkWrap(
		ktOut,
		tagOut,
		rngOut,
		rng2Out,
		rngBadOut,
		maddOut,
		sinkOut,
		mvFwdOut,
		mvBwdOut,
		mvKeepOut,
		frTco,
		tcoOut,
		tcoEscOut,
	)
	okKt := alHead(_coldCallShrinkWrapVals)
	okTag := nth(1, _coldCallShrinkWrapVals)
	okRng := nth(2, _coldCallShrinkWrapVals)
	okRng2 := nth(3, _coldCallShrinkWrapVals)
	okRngBad := nth(4, _coldCallShrinkWrapVals)
	okMadd := nth(5, _coldCallShrinkWrapVals)
	okSink := nth(6, _coldCallShrinkWrapVals)
	okMv := nth(7, _coldCallShrinkWrapVals)
	okTco := nth(8, _coldCallShrinkWrapVals)
	okCc := nth(9, _coldCallShrinkWrapVals)
	okAdv := nth(10, _coldCallShrinkWrapVals)
	if (alTruthy(okKt) &&
		alTruthy(okTag) &&
		alTruthy(okRng) &&
		alTruthy(okRng2) &&
		alTruthy(okRngBad) &&
		alTruthy(okMadd) &&
		alTruthy(okSink) &&
		alTruthy(okMv) &&
		alTruthy(okTco) &&
		alTruthy(okCc) &&
		alTruthy(okAdv)) {
		return true
	} else {
		panic(alCat("a64 R6 codegen selftest failed: ", formatSexp(
	[]any{
		alSym("kt"),
		okKt,
		alSym("tag"),
		okTag,
		alSym("rng"),
		okRng,
		alSym("rng2"),
		okRng2,
		alSym("rbad"),
		okRngBad,
		alSym("madd"),
		okMadd,
		alSym("sink"),
		okSink,
		alSym("mv"),
		okMv,
		alSym("tco"),
		okTco,
		alSym("cc"),
		okCc,
		alSym("adv"),
		okAdv,
	},
)))
	}
}

// Check segment of `xa-be-a64-r6-codegen-selftest`: Branch-sensitive const/tag folding + negative back-edge check
// Evaluates bindings `kt-ir` through `tco-out` in order and returns the list (kt-out tag-out rng-out rng2-out rng-bad-out madd-out sink-out mv-fwd-out mv-bwd-out mv-keep-out fr-tco tco-out) consumed by later checks.
// local
func xaBeA64R6CodegenSelftestBranchSensitiveConstTag() any {
	ktIr := []any{
		[]any{alSym("lbl"), "r6_kt"},
		[]any{alSym("cbz"), 0, 10},
		[]any{alSym("cmp-i"), 0, 0},
		[]any{alSym("bcond"), "eq", 20},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("movz"), 0, 0, 0},
		[]any{alSym("cbz"), 0, 20},
		[]any{alSym("movz"), 0, 9, 0},
		[]any{alSym("lbl"), 20},
		[]any{alSym("ret")},
	}
	ktOut := xaBeA64Peephole(ktIr)
	tagIr := []any{
		[]any{alSym("lbl"), "r6_tag"},
		[]any{alSym("and-bm"), 1, 19, 0, 2},
		[]any{alSym("cmp-i"), 1, 1},
		[]any{alSym("bcond"), "ne", 10},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("cmp-i"), 19, 7},
		[]any{alSym("bcond"), "eq", 10},
		[]any{alSym("movz"), 0, 1, 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("movz"), 0, 7, 0},
		[]any{alSym("ret")},
	}
	tagOut := xaBeA64Peephole(tagIr)
	rngIr := []any{
		[]any{alSym("lbl"), "r6_rng"},
		[]any{alSym("cmp-i"), 0, 384},
		[]any{alSym("bcond"), "lt", 20},
		[]any{alSym("cmp-i"), 0, 456},
		[]any{alSym("bcond"), "le", 30},
		[]any{alSym("lbl"), 20},
		[]any{alSym("movz"), 0, 7, 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 30},
		[]any{alSym("movz"), 0, 8, 0},
		[]any{alSym("ret")},
	}
	rngOut := xaBeA64Peephole(rngIr)
	rng2Ir := []any{
		[]any{alSym("lbl"), "r6_rng2"},
		[]any{alSym("cmp-i"), 2, 776},
		[]any{alSym("bcond"), "ge", 10},
		[]any{alSym("b"), 20},
		[]any{alSym("lbl"), 10},
		[]any{alSym("cmp-i"), 2, 976},
		[]any{alSym("bcond"), "le", 30},
		[]any{alSym("lbl"), 20},
		[]any{alSym("movz"), 0, 7, 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 30},
		[]any{alSym("movz"), 0, 8, 0},
		[]any{alSym("ret")},
	}
	rng2Out := xaBeA64Peephole(rng2Ir)
	rngBadIr := []any{
		[]any{alSym("lbl"), "r6_rng_bad"},
		[]any{alSym("movz"), 16, 99, 0},
		[]any{alSym("cmp-i"), 0, 384},
		[]any{alSym("bcond"), "lt", 20},
		[]any{alSym("cmp-i"), 0, 456},
		[]any{alSym("bcond"), "le", 30},
		[]any{alSym("lbl"), 20},
		[]any{alSym("mov-rr"), 0, 16},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 30},
		[]any{alSym("mov-rr"), 0, 16},
		[]any{alSym("ret")},
	}
	rngBadOut := xaBeA64Peephole(rngBadIr)
	maddIr := []any{
		[]any{alSym("lbl"), "r6_madd"},
		[]any{alSym("mul"), 9, 2, 3},
		[]any{alSym("sub-i"), 10, 10, 384},
		[]any{alSym("add-r"), 0, 9, 10},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ret")},
	}
	maddOut := xaBeA64Peephole(maddIr)
	sinkIr := []any{
		[]any{alSym("lbl"), "r6_sink"},
		[]any{alSym("movz"), 0, 16, 0},
		[]any{alSym("cbz"), 1, 10},
		[]any{alSym("mov-rr"), 0, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("mov-rr"), 1, 0},
		[]any{alSym("mov-rr"), 0, 2},
		[]any{alSym("bl"), "rt_b_vec_ref"},
		[]any{alSym("ret")},
	}
	sinkOut := xaBeA64Peephole(sinkIr)
	mvFwdIr := []any{
		[]any{alSym("lbl"), "r6_mvf"},
		[]any{alSym("cbz"), 0, 10},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("b"), 20},
		[]any{alSym("lbl"), 10},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("lbl"), 20},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ret")},
	}
	mvFwdOut := xaBeA64PeepMvclrOpt(mvFwdIr, nil)
	mvBwdIr := []any{
		[]any{alSym("lbl"), "r6_mvb"},
		[]any{alSym("bl"), "xfn_foo"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("bl"), "xfn_bar"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ret")},
	}
	mvBwdOut := xaBeA64PeepMvclrOpt(mvBwdIr, nil)
	mvKeepIr := []any{
		[]any{alSym("lbl"), "r6_mvk"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("bl"), "xfn_mv"},
		[]any{alSym("ldr-x"), 16, 28, 224},
		[]any{alSym("ret")},
	}
	mvKeepOut := xaBeA64PeepMvclrOpt(mvKeepIr, nil)
	frTco := []any{
		alSym("fr"),
		true,
		nil,
		1,
		0,
		1,
		0,
		nil,
		[]any{alCons("x19", -16)},
		nil,
		nil,
		nil,
		0,
		0,
		0,
		0,
		16,
		nil,
		nil,
		nil,
		nil,
		0,
		0,
		nil,
		0,
		nil,
	}
	tcoIr := []any{
		[]any{alSym("lbl"), "r6_tco"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
	}
	tcoOut := xaBeA64PeepSiblingTco(tcoIr, frTco, nil, nil)
	return []any{
		ktOut,
		tagOut,
		rngOut,
		rng2Out,
		rngBadOut,
		maddOut,
		sinkOut,
		mvFwdOut,
		mvBwdOut,
		mvKeepOut,
		frTco,
		tcoOut,
	}
}

// Runs `tco-esc-ir` (an escaping `x29`) and `tco-raise-ir` (a runtime callee that can raise, whose backtrace needs the
// caller's frame) through the sibling TCO for `xa-be-a64-r6-codegen-selftest`, returning both outputs appended.
// local
func xaBeA64R6CodegenSelftestTcoEscOut(frTco any) any {
	tcoEscIr := []any{
		[]any{alSym("lbl"), "r6_tco_esc"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("add-i"), 0, 29, 16},
		[]any{alSym("bl"), "rt_b_cons"},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
	}
	tcoRaiseIr := []any{
		[]any{alSym("lbl"), "r6_tco_raise"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("bl"), "rt_b_vec_ref"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
	}
	tcoEscOut := xaBeA64PeepSiblingTco(tcoEscIr, frTco, nil, nil)
	return xaAppendFast(tcoEscOut, xaBeA64PeepSiblingTco(tcoRaiseIr, frTco, nil, nil))
}

// Check segment of `xa-be-a64-r6-codegen-selftest`: Cold-call shrink-wrap (positive frameless hot path + negative cold-setup cs-write guard)
// Evaluates bindings `cc-ok-ir` through `ok-adv` in order and returns the list (ok-kt ok-tag ok-rng ok-rng2 ok-rng-bad ok-madd ok-sink ok-mv ok-tco ok-cc ok-adv) consumed by later checks.
// local
func xaBeA64R6CodegenSelftestColdCallShrinkWrap(ktOut any, tagOut any, rngOut any, rng2Out any, rngBadOut any, maddOut any, sinkOut any, mvFwdOut any, mvBwdOut any, mvKeepOut any, frTco any, tcoOut any, tcoEscOut any) any {
	ccOkIr := []any{
		[]any{alSym("lbl"), "r6_cc_ok"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 16},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("stur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 19, 0},
		[]any{alSym("cbz"), 1, 10},
		[]any{alSym("mov-rr"), 0, 19},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("mov-rr"), 0, 19},
		[]any{alSym("bl"), "rt_b_char_code_at"},
		[]any{alSym("add-r"), 0, 0, 19},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
	}
	ccOkOut := xaBeA64ColdCallSw(ccOkIr, frTco, nil, nil, nil, xaCmodNew())
	ccBadIr := []any{
		[]any{alSym("lbl"), "r6_cc_bad"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 16},
		[]any{alSym("movz"), 16, 1, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("stur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 19, 0},
		[]any{alSym("cbz"), 1, 10},
		[]any{alSym("mov-rr"), 0, 19},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("add-i"), 19, 19, 8},
		[]any{alSym("mov-rr"), 0, 19},
		[]any{alSym("bl"), "rt_b_char_code_at"},
		[]any{alSym("mov-rr"), 0, 19},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
	}
	ccBadOut := xaBeA64ColdCallSw(ccBadIr, frTco, nil, nil, nil, xaCmodNew())
	x16EdgeIr := []any{
		[]any{alSym("lbl"), "r6_x16e"},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("cbz"), 0, 10},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("mov-rr"), 0, 16},
		[]any{alSym("ret")},
	}
	x16EdgeOut := xaBeA64Peephole(x16EdgeIr)
	ccX16Ir := []any{
		[]any{alSym("lbl"), "r6_cc_x16"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 16},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stur-x"), 16, 29, -8},
		[]any{alSym("mul"), 0, 0, 16},
		[]any{alSym("cbz"), 1, 10},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("bl"), "rt_b_char_code_at"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
	}
	ccX16Out := xaBeA64ColdCallSw(ccX16Ir, frTco, nil, nil, nil, xaCmodNew())
	invFlagM := alPut(map[any]any{}, 20, []any{alSym("ret"), nil, nil, true, nil})
	invFlagBad := xaBeA64SwParseInvSplit(
		10,
		[]any{
			[]any{alSym("bcond"), "le", 20},
			[]any{alSym("cmp-i"), 0, 5},
			[]any{alSym("bcond"), "eq", 20},
		},
		0,
		nil,
		nil,
		0,
		invFlagM,
	)
	mvFtIr := []any{
		[]any{alSym("lbl"), "r6_mvft"},
		[]any{alSym("cbz"), 0, 10},
		[]any{alSym("bl"), "xfn_maybe_mv"},
		[]any{alSym("lbl"), 10},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ret")},
	}
	mvFtOut := xaBeA64PeepMvclrOpt(mvFtIr, nil)
	ren0 := alPut(alPut(map[any]any{}, 0, 10), 3, 11)
	stRet := xaBeA64SwBuildDirectStub([]any{alSym("ret"), nil, nil, true, nil}, map[any]any{}, ren0, 0, nil)
	stTail := xaBeA64SwBuildDirectStub(
		[]any{alSym("tail"), nil, "xfn_g", nil, nil},
		map[any]any{},
		ren0,
		0,
		nil,
	)
	okKt := alAnd(
		(!(alTruthy(xaBeA64IrHasExactOpP(ktOut, []any{alSym("cmp-i"), 0, 0})))),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasExactOpP(ktOut, []any{alSym("movz"), 0, 0, 0})))),
				func() any {
					return xaBeA64IrHasExactOpP(ktOut, []any{alSym("b"), 20})
				},
			)
		},
	)
	okTag := (!(alTruthy(xaBeA64IrHasExactOpP(tagOut, []any{alSym("cmp-i"), 19, 7}))))
	okRng := alAnd(
		xaBeA64IrHasExactOpP(rngOut, []any{alSym("sub-i"), 16, 0, 384}),
		func() any {
			return xaBeA64IrHasExactOpP(rngOut, []any{alSym("cmp-i"), 16, 72})
		},
	)
	okRng2 := alAnd(
		xaBeA64IrHasExactOpP(rng2Out, []any{alSym("sub-i"), 16, 2, 776}),
		func() any {
			return xaBeA64IrHasExactOpP(rng2Out, []any{alSym("cmp-i"), 16, 200})
		},
	)
	okRngBad := (!(alTruthy(xaBeA64IrHasExactOpP(rngBadOut, []any{alSym("sub-i"), 16, 0, 384}))))
	okMadd := xaBeA64IrHasExactOpP(maddOut, []any{alSym("madd"), 0, 2, 3, 10})
	okSink := alAnd(
		xaBeA64IrHasExactOpP(sinkOut, []any{alSym("movz"), 1, 16, 0}),
		func() any {
			return (!(alTruthy(xaBeA64IrHasExactOpP(sinkOut, []any{alSym("movz"), 0, 16, 0}))))
		},
	)
	okMv := ((xaBeA64IrCountOpLoop(mvFwdOut, alSym("str-x"), 0) == 1) &&
		(xaBeA64IrCountOpLoop(mvBwdOut, alSym("str-x"), 0) == 1) &&
		(xaBeA64IrCountOpLoop(mvKeepOut, alSym("str-x"), 0) == 1))
	okTco := alAnd(
		xaBeA64IrHasExactOpP(tcoOut, []any{alSym("b"), "rt_b_cons"}),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasOpP(tcoOut, alSym("bl"))))),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(tcoEscOut, []any{alSym("bl"), "rt_b_cons"}),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(tcoEscOut, []any{alSym("bl"), "rt_b_vec_ref"}),
								func() any {
									return (!(alTruthy(xaBeA64IrHasExactOpP(tcoEscOut, []any{alSym("b"), "rt_b_vec_ref"}))))
								},
							)
						},
					)
				},
			)
		},
	)
	okCc := alAnd(
		(!(alEqual(nth(1, ccOkOut), []any{alSym("stp-pre"), 29, 30, 31, -2}))),
		func() any {
			return alAnd(
				xaBeA64IrHasOpP(ccOkOut, alSym("stp-pre")),
				func() any {
					return alEqual(ccBadOut, ccBadIr)
				},
			)
		},
	)
	okAdv := alAnd(
		xaBeA64IrHasExactOpP(x16EdgeOut, []any{alSym("movz"), 0, 7, 0}),
		func() any {
			return alAnd(
				alEqual(ccX16Out, ccX16Ir),
				func() any {
					return alAnd(
						(invFlagBad == nil),
						func() any {
							return alAnd(
								(xaBeA64IrCountOpLoop(mvFtOut, alSym("str-x"), 0) == 1),
								func() any {
									return alAnd(
										xaBeA64IrHasExactOpP(stRet, []any{alSym("mov-rr"), 0, 10}),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeA64IrHasExactOpP(stRet, []any{alSym("mov-rr"), 3, 11})))),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(stTail, []any{alSym("mov-rr"), 0, 10}),
														func() any {
															return xaBeA64IrHasExactOpP(stTail, []any{alSym("mov-rr"), 3, 11})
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
	return []any{okKt, okTag, okRng, okRng2, okRngBad, okMadd, okSink, okMv, okTco, okCc, okAdv}
}

// Scan instructions after an AArch64 unwind landing pad to confirm `x19..x22` are reloaded from
// `[x29, -16..-40]` before the first `bl` call.
func xaBeA64PadReloadsRootsScan(xs any, mask any) any {
	if (xs == nil) {
		return (mask == 15)
	} else if alEq(alHead(alHead(xs)), alSym("bl")) {
		return (mask == 15)
	} else if alEqual(alHead(xs), []any{alSym("ldur-x"), 19, 29, -16}) {
		return xaBeA64PadReloadsRootsScan(alTail(xs), (mask | 1))
	} else if alEqual(alHead(xs), []any{alSym("ldur-x"), 20, 29, -24}) {
		return xaBeA64PadReloadsRootsScan(alTail(xs), (mask | 2))
	} else if alEqual(alHead(xs), []any{alSym("ldur-x"), 21, 29, -32}) {
		return xaBeA64PadReloadsRootsScan(alTail(xs), (mask | 4))
	} else if alEqual(alHead(xs), []any{alSym("ldur-x"), 22, 29, -40}) {
		return xaBeA64PadReloadsRootsScan(alTail(xs), (mask | 8))
	} else {
		return xaBeA64PadReloadsRootsScan(alTail(xs), mask)
	}
}

// Locate unwind landing pad `lbl` in trampoline IR and verify `x19..x22` reload before any `bl`.
func xaBeA64PadReloadsRootsP(ir any, lbl any) any {
	if (ir == nil) {
		return nil
	} else if alEqual(alHead(ir), []any{alSym("lbl"), lbl}) {
		return xaBeA64PadReloadsRootsScan(alTail(ir), 0)
	} else {
		return xaBeA64PadReloadsRootsP(alTail(ir), lbl)
	}
}

// Verify Round-12 AArch64 codegen wins (`ccmp-i` encoding/checker, monotonic `ccmp-i`/`csel` MV receive,
// non-faulting diamond-to-`csel` folding with RAW/`x16`/NZCV/refcount guards, and known-condition jump threading).
func xaBeA64R12Selftest() any {
	wCcmpEq := xaBeA64InstWord([]any{alSym("ccmp-i"), 17, 1, 4, "eq"}, 0, map[any]any{})
	wCcmpGt := xaBeA64InstWord([]any{alSym("ccmp-i"), 17, 2, 4, "gt"}, 0, map[any]any{})
	chkOk := alHead(xaBeA64CheckIrFull(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("ccmp-i"), 17, 1, 4, "eq"}, []any{alSym("ret")}},
		nil,
		0,
		true,
		0,
	))
	chkBadImm := (alHead(xaBeA64CheckIrFull(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("ccmp-i"), 17, 32, 4, "eq"}, []any{alSym("ret")}},
		nil,
		0,
		true,
		0,
	)) == nil)
	chkBadNzcv := (alHead(xaBeA64CheckIrFull(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("ccmp-i"), 17, 1, 16, "eq"}, []any{alSym("ret")}},
		nil,
		0,
		true,
		0,
	)) == nil)
	frMv := []any{
		alSym("a64-frame"),
		true,
		nil,
		2,
		0,
		3,
		2,
		[]any{"x19", "x20"},
		nil,
		nil,
		nil,
		map[any]any{},
		-48,
		-64,
		-80,
		-96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		32,
		map[any]any{},
	}
	mv3Ir := reverse(
		nth(
			0,
			xaBeA64EmitMvGprRecvCore(
				[]any{"x0", "x1", "x2"},
				[]any{alCons(alSym("gpr"), 0), alCons(alSym("gpr"), 1), alCons(alSym("gpr"), 2)},
				[]any{true, true, true},
				frMv,
				nil,
				[]any{nil, nil, xaCmodNew()},
			),
		),
	)
	mv4sIr := reverse(
		nth(
			0,
			xaBeA64EmitMvGprRecvCore(
				[]any{"x0", "x1", "x2", "x3"},
				[]any{
					alCons(alSym("gpr"), 0),
					alCons(alSym("gpr"), 1),
					alCons(alSym("gpr"), 2),
					alCons(alSym("gpr"), 3),
				},
				[]any{true, nil, true, true},
				frMv,
				nil,
				[]any{nil, nil, xaCmodNew()},
			),
		),
	)
	mv3Ok := alAnd(
		xaBeA64IrHasExactOpP(mv3Ir, []any{alSym("ldp-off"), 17, 16, 28, 27}),
		func() any {
			return alAnd(
				xaBeA64IrHasExactOpP(mv3Ir, []any{alSym("ccmp-i"), 17, 1, 4, "eq"}),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(mv3Ir, []any{alSym("ccmp-i"), 17, 2, 4, "gt"}),
						func() any {
							return alAnd(
								(xaBeA64IrCountOpLoop(mv3Ir, alSym("csel"), 0) == 2),
								func() any {
									return alAnd(
										(!(alTruthy(xaBeA64IrHasOpP(mv3Ir, alSym("bcond"))))),
										func() any {
											return alAnd(
												xaBeA64IrHasExactOpP(mv4sIr, []any{alSym("ldp-off"), 17, 16, 28, 27}),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(mv4sIr, []any{alSym("ccmp-i"), 17, 2, 4, "eq"}),
														func() any {
															return alAnd(
																xaBeA64IrHasExactOpP(mv4sIr, []any{alSym("ccmp-i"), 17, 3, 4, "gt"}),
																func() any {
																	return ((xaBeA64IrCountOpLoop(mv4sIr, alSym("csel"), 0) == 2) &&
																		(!(alTruthy(xaBeA64IrHasOpP(mv4sIr, alSym("bcond"))))))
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
	diaBool := xaBeA64Peephole(
		[]any{
			[]any{alSym("cmp-r"), 1, 2},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("movz"), 0, 7, 0},
			[]any{alSym("b"), 11},
			[]any{alSym("lbl"), 10},
			[]any{alSym("adr-ldr-x"), 0, "xsym_t"},
			[]any{alSym("lbl"), 11},
			[]any{alSym("ret")},
		},
	)
	diaAlu := xaBeA64Peephole(
		[]any{
			[]any{alSym("cmp-i"), 1, 0},
			[]any{alSym("bcond"), "gt", 10},
			[]any{alSym("add-i"), 0, 0, 8},
			[]any{alSym("b"), 11},
			[]any{alSym("lbl"), 10},
			[]any{alSym("sub-i"), 0, 0, 8},
			[]any{alSym("lbl"), 11},
			[]any{alSym("ret")},
		},
	)
	diaCbz := xaBeA64Peephole(
		[]any{
			[]any{alSym("cbz"), 1, 10},
			[]any{alSym("mov-rr"), 0, 2},
			[]any{alSym("b"), 11},
			[]any{alSym("lbl"), 10},
			[]any{alSym("mov-rr"), 0, 3},
			[]any{alSym("lbl"), 11},
			[]any{alSym("ret")},
		},
	)
	diaHeapNo := xaBeA64Peephole(
		[]any{
			[]any{alSym("cmp-i"), 1, 0},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("movz"), 0, 7, 0},
			[]any{alSym("b"), 11},
			[]any{alSym("lbl"), 10},
			[]any{alSym("ldur-x"), 0, 2, 7},
			[]any{alSym("lbl"), 11},
			[]any{alSym("ret")},
		},
	)
	diaNzcvNo := xaBeA64Peephole(
		[]any{
			[]any{alSym("cmp-i"), 4, 5},
			[]any{alSym("cbz"), 1, 10},
			[]any{alSym("mov-rr"), 0, 2},
			[]any{alSym("b"), 11},
			[]any{alSym("lbl"), 10},
			[]any{alSym("mov-rr"), 0, 3},
			[]any{alSym("lbl"), 11},
			[]any{alSym("csel"), 0, 0, 4, "eq"},
			[]any{alSym("ret")},
		},
	)
	diaOk := alAnd(
		xaBeA64IrHasOpP(diaBool, alSym("csel")),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasOpP(diaBool, alSym("bcond"))))),
				func() any {
					return alAnd(
						xaBeA64IrHasOpP(diaAlu, alSym("csel")),
						func() any {
							return alAnd(
								(!(alTruthy(xaBeA64IrHasOpP(diaAlu, alSym("bcond"))))),
								func() any {
									return alAnd(
										xaBeA64IrHasExactOpP(diaCbz, []any{alSym("csel"), 0, 3, 2, "eq"}),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeA64IrHasOpP(diaCbz, alSym("cbz"))))),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeA64IrHasOpP(diaHeapNo, alSym("csel"))))),
														func() any {
															return alAnd(
																xaBeA64IrHasOpP(diaHeapNo, alSym("cbz")),
																func() any {
																	return xaBeA64IrHasOpP(diaNzcvNo, alSym("cbz"))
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
	thrIr := xaBeA64PeepThreadJmps(
		[]any{
			[]any{alSym("cbnz"), 0, 10},
			[]any{alSym("cbz"), 0, 10},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("cbz"), 0, 20},
			[]any{alSym("lbl"), 11},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 20},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	thrBpIr := xaBeA64PeepThreadJmpsBp(
		[]any{
			[]any{alSym("tbnz"), 23, 63, 10},
			[]any{alSym("tbnz"), 23, 63, 30},
			[]any{alSym("tbnz"), 23, 63, 40},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("tbnz"), 23, 63, 20},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 30},
			[]any{alSym("tbnz"), 23, 63, 20},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 40},
			[]any{alSym("tbnz"), 23, 63, 10},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 20},
			[]any{alSym("ret")},
		},
		alPut(map[any]any{}, 10, true),
	)
	thrOk := alAnd(
		xaBeA64IrHasExactOpP(thrIr, []any{alSym("cbnz"), 0, 11}),
		func() any {
			return alAnd(
				xaBeA64IrHasExactOpP(thrIr, []any{alSym("cbz"), 0, 20}),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(thrBpIr, []any{alSym("tbnz"), 23, 63, 10}),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(thrBpIr, []any{alSym("tbnz"), 23, 63, 20}),
								func() any {
									return xaBeA64IrHasExactOpP(thrBpIr, []any{alSym("tbnz"), 23, 63, 40})
								},
							)
						},
					)
				},
			)
		},
	)
	smOut := xaBeA64Peephole(
		[]any{
			[]any{alSym("movz"), 5, 7, 0},
			[]any{alSym("cbnz"), 9, 11},
			[]any{alSym("and-r"), 5, 8, 19},
			[]any{alSym("b"), 12},
			[]any{alSym("lbl"), 13},
			[]any{alSym("sub-i"), 5, 0, 1},
			[]any{alSym("lbl"), 11},
			[]any{alSym("lbl"), 12},
			[]any{alSym("ret")},
		},
	)
	smRev := xaBeA64Peephole(
		[]any{
			[]any{alSym("movz"), 5, 7, 0},
			[]any{alSym("cbnz"), 9, 11},
			[]any{alSym("and-r"), 5, 8, 19},
			[]any{alSym("b"), 12},
			[]any{alSym("lbl"), 13},
			[]any{alSym("sub-i"), 5, 0, 1},
			[]any{alSym("lbl"), 12},
			[]any{alSym("lbl"), 11},
			[]any{alSym("ret")},
		},
	)
	smEnt := xaBeA64Peephole(
		[]any{
			[]any{alSym("lbl"), 11},
			[]any{alSym("add-r"), 0, 0, 5},
			[]any{alSym("cbz"), 0, 12},
			[]any{alSym("movz"), 5, 7, 0},
			[]any{alSym("cbnz"), 9, 11},
			[]any{alSym("movz"), 5, 9, 0},
			[]any{alSym("lbl"), 12},
			[]any{alSym("ret")},
		},
	)
	smOk := ((xaBeA64IrIndexExact(smOut, []any{alSym("movz"), 5, 7, 0}, 0) >= 0) &&
		(xaBeA64IrIndexExact(smOut, []any{alSym("movz"), 5, 7, 0}, 0) < xaBeA64IrIndexExact(smOut, []any{alSym("cbnz"), 9, 12}, 0)) &&
		(xaBeA64IrIndexExact(smRev, []any{alSym("movz"), 5, 7, 0}, 0) >= 0) &&
		(xaBeA64IrIndexExact(smRev, []any{alSym("movz"), 5, 7, 0}, 0) < xaBeA64IrIndexExact(smRev, []any{alSym("cbnz"), 9, 11}, 0)) &&
		(xaBeA64IrIndexExact(smEnt, []any{alSym("movz"), 5, 7, 0}, 0) > xaBeA64IrIndexExact(smEnt, []any{alSym("add-r"), 0, 0, 5}, 0)))
	if (alEqual(wCcmpEq, 4198566436) &&
		alEqual(wCcmpGt, 4198681124) &&
		alTruthy(chkOk) &&
		alTruthy(chkBadImm) &&
		alTruthy(chkBadNzcv) &&
		alTruthy(mv3Ok) &&
		alTruthy(diaOk) &&
		alTruthy(thrOk) &&
		alTruthy(smOk)) {
		return true
	} else {
		panic(alCat("a64 r12 selftest failed: ", formatSexp(
	[]any{
		alSym("weq"),
		wCcmpEq,
		alSym("wgt"),
		wCcmpGt,
		alSym("chk"),
		chkOk,
		alSym("bimm"),
		chkBadImm,
		alSym("bnzcv"),
		chkBadNzcv,
		alSym("mv3"),
		mv3Ok,
		alSym("dia"),
		diaOk,
		alSym("thr"),
		thrOk,
		alSym("sm"),
		smOk,
		alSym("dbool"),
		diaBool,
		alSym("dalu"),
		diaAlu,
		alSym("dcbz"),
		diaCbz,
		alSym("dheap"),
		diaHeapNo,
		alSym("dnzcv"),
		diaNzcvNo,
		alSym("smout"),
		smOut,
		alSym("smrev"),
		smRev,
		alSym("sment"),
		smEnt,
	},
)))
	}
}

// Decode the low word of a small ELF fixture's 64-bit header field using the Stage-0 reader primitives.
// local
func xaBeA64TestReadU32(s any, i any) any {
	return (alAt(s, i) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | (alWrap(alShl(alAt(s, alWrap((i + 2))), 16)) | alWrap(alShl(alAt(s, alWrap((i + 3))), 24)))))
}

// Exercise file/memory sizes and a data relocation to a moved standalone buffer.
// local
func xaBeA64AcrBssSelftest() any {
	forms := []any{[]any{alSym("lbl"), "_start"}}
	ch := xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(forms, 0, xaBeA64StreamNew(0, nil)))
	rtData := []any{[]any{alSym("lbl"), "rt_unix_fd_tab"}, []any{alSym("zeros"), 32768}}
	userData := []any{[]any{alSym("lbl"), "ptr"}, []any{alSym("addr"), "rt_unix_fd_tab"}}
	elf := xaBeA64LinkAcrPacked([]any{ch}, rtData, userData)
	s := xaChunksToBytes(alTail(elf))
	dataOff := xaBeA64TestReadU32(s, 128)
	dataVa := xaBeA64TestReadU32(s, 136)
	return ((xaBeA64TestReadU32(s, 152) == 8) &&
		(xaBeA64TestReadU32(s, 160) == 32784) &&
		(alLen(s) == alWrap((dataOff + 8))) &&
		(xaBeA64TestReadU32(s, dataOff) == alWrap((dataVa + 16))))
}

// Exercise a split pair, both GPR dependencies, and the signed scaled offset limits.
// local
func xaBeA64R16PairSelftest() any {
	split := []any{
		[]any{alSym("ldur-x"), 1, 29, -16},
		[]any{alSym("add-i"), 5, 2, 1},
		[]any{alSym("add-i"), 6, 1, 2},
		[]any{alSym("ldur-x"), 2, 29, -8},
	}
	blocked := []any{
		[]any{alSym("ldur-x"), 1, 29, -16},
		[]any{alSym("add-i"), 5, 1, 1},
		[]any{alSym("add-i"), 6, 2, 2},
		[]any{alSym("ldur-x"), 2, 29, -8},
	}
	outOfRange := []any{
		[]any{alSym("ldr-x"), 1, 0, 512},
		[]any{alSym("movz"), 4, 1, 0},
		[]any{alSym("movz"), 5, 1, 0},
		[]any{alSym("ldr-x"), 2, 0, 520},
	}
	baseChanged := []any{
		[]any{alSym("str-x"), 1, 3, 0},
		[]any{alSym("add-i"), 3, 3, 8},
		[]any{alSym("movz"), 4, 1, 0},
		[]any{alSym("str-x"), 2, 3, 8},
	}
	return (alEqual(xaBeA64PeepPairLdst(split, nil), []any{
			[]any{alSym("add-i"), 5, 2, 1},
			[]any{alSym("ldp-off"), 1, 2, 29, -2},
			[]any{alSym("add-i"), 6, 1, 2},
		}) &&
		alEqual(xaBeA64PeepPairLdst(blocked, nil), blocked) &&
		alEqual(xaBeA64PeepPairLdst(baseChanged, nil), baseChanged) &&
		alEqual(xaBeA64PeepPairLdst(outOfRange, nil), outOfRange) &&
		alEqual(xaBeA64PeepPairLdst(
			[]any{
				[]any{alSym("ldr-x"), 1, 0, 512},
				[]any{alSym("movz"), 4, 1, 0},
				[]any{alSym("movz"), 5, 1, 0},
				[]any{alSym("ldr-x"), 2, 0, 504},
			},
			nil,
		), []any{
			[]any{alSym("movz"), 4, 1, 0},
			[]any{alSym("movz"), 5, 1, 0},
			[]any{alSym("ldp-off"), 2, 1, 0, 63},
		}))
}

// Place one branch at an exact signed displacement and check both streaming and non-streaming layout.
// local
func xaBeA64R16BranchLimit(op any, farOp any, limit any, delta any) any {
	bitP := alEq(op, alSym("tbz"))
	br := func() any { if alTruthy(bitP) { return []any{op, 0, 63, 2} }; return []any{op, 0, 2} }()
	forms := func() any {
		if (delta < 0) {
			return []any{
				[]any{alSym("lbl"), 2},
				[]any{alSym("ret")},
				[]any{alSym("zeros"), alWrap((alWrap((0 - delta)) - 4))},
				br,
				[]any{alSym("ret")},
			}
		} else {
			return []any{
				br,
				[]any{alSym("zeros"), alWrap((delta - 4))},
				[]any{alSym("lbl"), 2},
				[]any{alSym("ret")},
			}
		}
	}()
	layout := xaBeA64FnLayoutFixpoint(forms, 0, 4194304, map[any]any{}, nil)
	raw := xaBeA64LayoutCodeFixpoint(forms, 0, 4194304)
	expected := func() any { if ((delta >= alWrap((0 - limit))) && (delta < limit)) { return op }; return farOp }()
	pos := func() any { if (delta < 0) { return 3 }; return 0 }()
	return (alEq(alHead(nth(pos, nth(4, layout))), expected) &&
		alEq(alHead(nth(pos, nth(2, raw))), expected))
}

// Check both endpoints, and require a second layout round when a long CBZ pushes TBZ out of range.
// local
func xaBeA64R16BranchSelftest() any {
	cascade := []any{
		[]any{alSym("tbz"), 0, 63, 1},
		[]any{alSym("cbnz"), 1, 2},
		[]any{alSym("zeros"), 32756},
		[]any{alSym("lbl"), 1},
		[]any{alSym("ret")},
		[]any{alSym("zeros"), 1048576},
		[]any{alSym("lbl"), 2},
		[]any{alSym("ret")},
	}
	wide := nth(4, xaBeA64FnLayoutFixpoint(cascade, 0, 4194304, map[any]any{}, nil))
	wideRaw := nth(2, xaBeA64LayoutCodeFixpoint(cascade, 0, 4194304))
	return alAnd(
		xaBeA64R16BranchLimit(alSym("tbz"), alSym("tbz-far"), 32768, 32764),
		func() any {
			return alAnd(
				xaBeA64R16BranchLimit(alSym("tbz"), alSym("tbz-far"), 32768, 32768),
				func() any {
					return alAnd(
						xaBeA64R16BranchLimit(alSym("tbz"), alSym("tbz-far"), 32768, -32768),
						func() any {
							return alAnd(
								xaBeA64R16BranchLimit(alSym("tbz"), alSym("tbz-far"), 32768, -32772),
								func() any {
									return alAnd(
										xaBeA64R16BranchLimit(alSym("cbnz"), alSym("cbnz-far"), 1048576, 1048572),
										func() any {
											return alAnd(
												xaBeA64R16BranchLimit(alSym("cbnz"), alSym("cbnz-far"), 1048576, 1048576),
												func() any {
													return alAnd(
														xaBeA64R16BranchLimit(alSym("cbnz"), alSym("cbnz-far"), 1048576, -1048576),
														func() any {
															return alAnd(
																xaBeA64R16BranchLimit(alSym("cbnz"), alSym("cbnz-far"), 1048576, -1048580),
																func() any {
																	return (alEqual(alHead(wide), []any{alSym("tbz-far"), 0, 63, 1}) &&
																		alEqual(alHead(alTail(wide)), []any{alSym("cbnz-far"), 1, 2}) &&
																		alEqual(wideRaw, wide))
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

// Verify `xa-be-a64-cold-call-sw` never clobbers a later entry-copy source register (`x1..x7`)
// when remapping an earlier callee-saved register (e.g. `(mov-rr 19 0) (mov-rr 20 7)`).
func xaBeA64CcswEcClobberSelftest() any {
	fr2 := []any{
		alSym("a64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		[]any{alCons("x19", -16), alCons("x20", -24)},
		nil,
		nil,
		nil,
		-48,
		-64,
		-80,
		-96,
		32,
		nil,
		nil,
		nil,
		nil,
		0,
		0,
		nil,
		24,
		nil,
		0,
		nil,
	}
	fr3 := []any{
		alSym("a64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		[]any{alCons("x19", -16), alCons("x20", -24), alCons("x21", -32)},
		nil,
		nil,
		nil,
		-48,
		-64,
		-80,
		-96,
		32,
		nil,
		nil,
		nil,
		nil,
		0,
		0,
		nil,
		32,
		nil,
		0,
		nil,
	}
	body := []any{
		[]any{alSym("add-i"), 8, 1, 1},
		[]any{alSym("add-i"), 9, 2, 1},
		[]any{alSym("add-i"), 10, 3, 1},
		[]any{alSym("add-i"), 11, 4, 1},
		[]any{alSym("add-i"), 12, 4, 2},
		[]any{alSym("add-r"), 13, 8, 9},
		[]any{alSym("add-r"), 14, 10, 11},
		[]any{alSym("add-r"), 15, 12, 13},
		[]any{alSym("add-r"), 0, 14, 15},
		[]any{alSym("cbnz"), 1, 99},
	}
	ir2 := xaAppendFast(
		[]any{
			[]any{alSym("lbl"), "ccsw_ec2"},
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("sub-i"), 31, 31, 32},
			[]any{alSym("stur-x"), 31, 29, -8},
			[]any{alSym("stur-x"), 19, 29, -16},
			[]any{alSym("stur-x"), 20, 29, -24},
			[]any{alSym("mov-rr"), 19, 0},
			[]any{alSym("mov-rr"), 20, 7},
		},
		xaAppendFast(
			body,
			[]any{
				[]any{alSym("add-r"), 0, 19, 20},
				[]any{alSym("str-x"), 31, 28, 224},
				[]any{alSym("ldur-x"), 19, 29, -16},
				[]any{alSym("ldur-x"), 20, 29, -24},
				[]any{alSym("mov-rr"), 31, 29},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
				[]any{alSym("lbl"), 99},
				[]any{alSym("mov-rr"), 0, 19},
				[]any{alSym("mov-rr"), 1, 20},
				[]any{alSym("bl"), "rt_add2"},
				[]any{alSym("add-r"), 0, 0, 19},
				[]any{alSym("add-r"), 0, 0, 20},
				[]any{alSym("str-x"), 31, 28, 224},
				[]any{alSym("ldur-x"), 19, 29, -16},
				[]any{alSym("ldur-x"), 20, 29, -24},
				[]any{alSym("mov-rr"), 31, 29},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
			},
		),
	)
	out2 := xaBeA64ColdCallSw(ir2, fr2, nil, nil, nil, xaCmodNew())
	ok2 := alAnd(
		xaBeA64IrHasExactOpP(out2, []any{alSym("mov-rr"), 6, 0}),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasExactOpP(out2, []any{alSym("mov-rr"), 7, 0})))),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeA64IrHasExactOpP(out2, []any{alSym("mov-rr"), 6, 7})))),
						func() any {
							return xaBeA64IrHasExactOpP(out2, []any{alSym("add-r"), 0, 6, 7})
						},
					)
				},
			)
		},
	)
	ir3 := xaAppendFast(
		[]any{
			[]any{alSym("lbl"), "ccsw_ec3"},
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("sub-i"), 31, 31, 32},
			[]any{alSym("stur-x"), 31, 29, -8},
			[]any{alSym("stur-x"), 19, 29, -16},
			[]any{alSym("stur-x"), 20, 29, -24},
			[]any{alSym("stur-x"), 21, 29, -32},
			[]any{alSym("mov-rr"), 19, 0},
			[]any{alSym("mov-rr"), 20, 7},
			[]any{alSym("mov-rr"), 21, 7},
		},
		xaAppendFast(
			body,
			[]any{
				[]any{alSym("add-r"), 0, 19, 20},
				[]any{alSym("add-r"), 0, 0, 21},
				[]any{alSym("str-x"), 31, 28, 224},
				[]any{alSym("ldur-x"), 19, 29, -16},
				[]any{alSym("ldur-x"), 20, 29, -24},
				[]any{alSym("ldur-x"), 21, 29, -32},
				[]any{alSym("mov-rr"), 31, 29},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
				[]any{alSym("lbl"), 99},
				[]any{alSym("mov-rr"), 0, 19},
				[]any{alSym("mov-rr"), 1, 20},
				[]any{alSym("bl"), "rt_add2"},
				[]any{alSym("add-r"), 0, 0, 21},
				[]any{alSym("str-x"), 31, 28, 224},
				[]any{alSym("ldur-x"), 19, 29, -16},
				[]any{alSym("ldur-x"), 20, 29, -24},
				[]any{alSym("ldur-x"), 21, 29, -32},
				[]any{alSym("mov-rr"), 31, 29},
				[]any{alSym("ldp-post"), 29, 30, 31, 2},
				[]any{alSym("ret")},
			},
		),
	)
	out3 := xaBeA64ColdCallSw(ir3, fr3, nil, nil, nil, xaCmodNew())
	ok3 := alAnd(
		(!(alTruthy(xaBeA64IrHasExactOpP(out3, []any{alSym("mov-rr"), 7, 0})))),
		func() any {
			return alAnd(
				xaBeA64IrHasExactOpP(out3, []any{alSym("mov-rr"), 6, 0}),
				func() any {
					return xaBeA64IrHasExactOpP(out3, []any{alSym("mov-rr"), 5, 7})
				},
			)
		},
	)
	return alAnd(ok2, func() any { return ok3 })
}

// Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
// full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
func xaBeA64Selftest() any {
	_encoderBitPatternSpotVals := xaBeA64SelftestEncoderBitPatternSpot()
	lmod := alHead(_encoderBitPatternSpotVals)
	cmod0 := nth(1, _encoderBitPatternSpotVals)
	fmap := nth(2, _encoderBitPatternSpotVals)
	irs := nth(3, _encoderBitPatternSpotVals)
	irArith := nth(4, _encoderBitPatternSpotVals)
	irReg := nth(5, _encoderBitPatternSpotVals)
	mfr := nth(6, _encoderBitPatternSpotVals)
	mfn := nth(7, _encoderBitPatternSpotVals)
	casIr := nth(8, _encoderBitPatternSpotVals)
	_rawStringDataRecordsVals := xaBeA64SelftestRawStringDataRecords(cmod0, fmap, casIr)
	badChk := alHead(_rawStringDataRecordsVals)
	badBig := nth(1, _rawStringDataRecordsVals)
	badStl := nth(2, _rawStringDataRecordsVals)
	badOrd := nth(3, _rawStringDataRecordsVals)
	m4bSysOk := nth(4, _rawStringDataRecordsVals)
	irAl := nth(5, _rawStringDataRecordsVals)
	irFl := nth(6, _rawStringDataRecordsVals)
	irSy := nth(7, _rawStringDataRecordsVals)
	trIr := nth(8, _rawStringDataRecordsVals)
	trStubs := nth(9, _rawStringDataRecordsVals)
	_auditBackstopsRootGatingVals := xaBeA64SelftestAuditBackstopsRootGating(
		cmod0,
		fmap,
		mfr,
		m4bSysOk,
		irAl,
		irFl,
		irSy,
		trIr,
		trStubs,
	)
	shkU := alHead(_auditBackstopsRootGatingVals)
	m4bOk := nth(1, _auditBackstopsRootGatingVals)
	limOk := nth(2, _auditBackstopsRootGatingVals)
	erNojit := nth(3, _auditBackstopsRootGatingVals)
	gateOk := nth(4, _auditBackstopsRootGatingVals)
	rxVm := nth(5, _auditBackstopsRootGatingVals)
	rxLm := nth(6, _auditBackstopsRootGatingVals)
	rxL64 := nth(7, _auditBackstopsRootGatingVals)
	rxL32 := nth(8, _auditBackstopsRootGatingVals)
	rxL1 := nth(9, _auditBackstopsRootGatingVals)
	rxLf64 := nth(10, _auditBackstopsRootGatingVals)
	rxS64 := nth(11, _auditBackstopsRootGatingVals)
	rxS32 := nth(12, _auditBackstopsRootGatingVals)
	rxD16 := nth(13, _auditBackstopsRootGatingVals)
	rxSc3 := nth(14, _auditBackstopsRootGatingVals)
	shiftOk := nth(15, _auditBackstopsRootGatingVals)
	_r3ChecksCombinedRtVals := xaBeA64SelftestR3ChecksCombinedRt(shkU, rxL64, rxL32, rxL1, rxLf64, rxS64, rxS32, rxD16, rxSc3)
	rxOk := alHead(_r3ChecksCombinedRtVals)
	cbzLbls := nth(1, _r3ChecksCombinedRtVals)
	wCbz := nth(2, _r3ChecksCombinedRtVals)
	wCbnz := nth(3, _r3ChecksCombinedRtVals)
	wCbzFar := nth(4, _r3ChecksCombinedRtVals)
	badCbz := nth(5, _r3ChecksCombinedRtVals)
	widenCbz := nth(6, _r3ChecksCombinedRtVals)
	rtFullPr := nth(7, _r3ChecksCombinedRtVals)
	rtShkPr := nth(8, _r3ChecksCombinedRtVals)
	r3Mod := nth(9, _r3ChecksCombinedRtVals)
	_r4PerfCodegenChecksVals := xaBeA64SelftestR4PerfCodegenChecks(
		lmod,
		cmod0,
		fmap,
		irs,
		irArith,
		irReg,
		mfn,
		trIr,
		cbzLbls,
		wCbz,
		wCbnz,
		wCbzFar,
		badCbz,
		widenCbz,
		rtFullPr,
		rtShkPr,
		r3Mod,
	)
	irLeafOk := alHead(_r4PerfCodegenChecksVals)
	irLeafFr := nth(1, _r4PerfCodegenChecksVals)
	irMem := nth(2, _r4PerfCodegenChecksVals)
	lfId2p := nth(3, _r4PerfCodegenChecksVals)
	r4Ok := nth(4, _r4PerfCodegenChecksVals)
	r3Ok := nth(5, _r4PerfCodegenChecksVals)
	sbTrIr := nth(6, _r4PerfCodegenChecksVals)
	irClo := nth(4, irs)
	abiF64str := xaBeA64RtAbi("rt_f64_to_str_raw")
	bm0 := xaBeA64EncodeBitmask(6148914691236517205)
	immBm0 := reverse(xaBeA64EmitImm64Onto(0, 6148914691236517205, nil))
	_r5IrsVals := xaBeA64SelftestR5Irs(cmod0, mfr, rxVm, rxLm)
	peepOut := alHead(_r5IrsVals)
	sd16Ir := nth(1, _r5IrsVals)
	ovfAddR := nth(2, _r5IrsVals)
	addcNegR := nth(3, _r5IrsVals)
	fmaIr := nth(4, _r5IrsVals)
	r5Mod := nth(5, _r5IrsVals)
	r5Irs := nth(6, _r5IrsVals)
	irR5Tst := nth(0, r5Irs)
	r5Ok := xaBeA64SelftestR5Ok(
		cmod0,
		erNojit,
		sbTrIr,
		irClo,
		abiF64str,
		bm0,
		immBm0,
		peepOut,
		sd16Ir,
		ovfAddR,
		addcNegR,
		fmaIr,
		r5Mod,
		r5Irs,
		irR5Tst,
	)
	_adversarialAuditRegressionsBjoinVals := xaBeA64SelftestAdversarialAuditRegressionsBjoin(cmod0, sbTrIr)
	r15Ok := alHead(_adversarialAuditRegressionsBjoinVals)
	advOk := nth(1, _adversarialAuditRegressionsBjoinVals)
	if (alTruthy(xaBeA64FarUnconditionalSelftest()) &&
		alTruthy(xaBeA64NeonSelftest()) &&
		alTruthy(xaBeA64W256Selftest()) &&
		alTruthy(xaBeA64ScalarDensSelftest()) &&
		alTruthy(xaBeA64OptCodegenSelftest()) &&
		alTruthy(xaBeA64P4CodegenSelftest()) &&
		alTruthy(xaBeA64R2CodegenSelftest()) &&
		alTruthy(xaBeA64R3CodegenSelftest()) &&
		alTruthy(xaBeA64Cmp0TstSelftest()) &&
		alTruthy(xaBeA64ShcmpReuseSelftest()) &&
		alTruthy(xaBeA64R12Selftest()) &&
		alTruthy(xaBeA64CcswEcClobberSelftest()) &&
		stringp(xaBeA64LeafSelftest()) &&
		(alHead(badChk) == nil) &&
		(alHead(badBig) == nil) &&
		(alHead(badStl) == nil) &&
		(alHead(badOrd) == nil) &&
		alTruthy(m4bOk) &&
		alTruthy(limOk) &&
		alTruthy(gateOk) &&
		alTruthy(rxOk) &&
		alTruthy(shiftOk) &&
		alTruthy(r3Ok) &&
		alTruthy(r4Ok) &&
		alTruthy(r5Ok) &&
		alTruthy(advOk)) {
		return true
	} else {
		panic(alCat("a64 selftest failed: ", formatSexp(
	[]any{
		alSym("m4b"),
		m4bOk,
		alSym("lim"),
		limOk,
		alSym("gate"),
		gateOk,
		alSym("rx"),
		rxOk,
		alSym("shift"),
		shiftOk,
		alSym("r3"),
		r3Ok,
		alSym("r4"),
		r4Ok,
		alSym("r5"),
		r5Ok,
		alSym("r15"),
		r15Ok,
		alSym("wcbz"),
		wCbz,
		alSym("wcbnz"),
		wCbnz,
		alSym("wcfar"),
		wCbzFar,
		alSym("badcbz"),
		alHead(badCbz),
		alSym("widen"),
		xaBeA64IrHasOpP(nth(2, widenCbz), alSym("cbz-far")),
		alSym("reg-stp"),
		xaBeA64IrHasOpP(irReg, alSym("stp-pre")),
		alSym("leaf-stp"),
		xaBeA64IrHasOpP(irLeafOk, alSym("stp-pre")),
		alSym("lfr-stp"),
		xaBeA64IrHasOpP(irLeafFr, alSym("stp-pre")),
		alSym("lfid"),
		lfId2p,
		alSym("c0id"),
		xaCmodXcmid(cmod0),
		alSym("arith-csel"),
		xaBeA64IrHasOpP(irArith, alSym("csel")),
		alSym("leaf-csel"),
		xaBeA64IrHasOpP(irLeafOk, alSym("csel")),
		alSym("leaf-ir"),
		irLeafOk,
		alSym("mem-ir"),
		irMem,
		alSym("w64"),
		xaBeA64InstWord([]any{alSym("ldr-rx"), 0, 1, 2, 1}, 0, map[any]any{}),
		alSym("w32"),
		xaBeA64InstWord([]any{alSym("ldrsw-rx"), 0, 1, 2, 1}, 0, map[any]any{}),
		alSym("ws64"),
		xaBeA64InstWord([]any{alSym("str-rx"), 0, 1, 2, 0}, 0, map[any]any{}),
		alSym("l64"),
		rxL64,
		alSym("l32"),
		rxL32,
		alSym("l1"),
		rxL1,
		alSym("lf64"),
		rxLf64,
		alSym("s64"),
		rxS64,
		alSym("s32"),
		rxS32,
		alSym("d16"),
		rxD16,
		alSym("sc3"),
		rxSc3,
	},
)))
	}
}

// Verify AArch64 `raw-mv` peephole/liveness/RCS invariants: `(str-x 31 28 224)` after an unknown call must NEVER kill
// live `x1..x7` return lanes, enable `ret1-m` `fold-mov-cmp-br`, or narrow the RCS/peephole `ret` exit-live masks.
// Every case also runs the legacy (`raw-mv-p = nil`) path and requires it to differ, so no check passes vacuously.
func xaBeA64RawMvPeepSelftest() any {
	dceIr := []any{
		[]any{alSym("lbl"), "rmv_dce"},
		[]any{alSym("bl"), "xfn_rmv_callee"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("movz"), 1, 5, 0},
		[]any{alSym("movz"), 2, 7, 0},
		[]any{alSym("ret")},
	}
	dceRmv := xaBeA64PeepholeCoreSvEx(dceIr, -1000000000, true, nil, nil, true)
	dceSv := xaBeA64PeepholeCoreSvEx(dceIr, -1000000000, true, nil, nil, nil)
	r1Ir := []any{
		[]any{alSym("lbl"), "rmv_ret1"},
		[]any{alSym("mov-rr"), 1, 0},
		[]any{alSym("cmp-i"), 1, 0},
		[]any{alSym("bcond"), "eq", 10},
		[]any{alSym("movz"), 1, 9, 0},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 10},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ret")},
	}
	r1Rmv := xaBeA64PeepholeCoreSvEx(r1Ir, -1000000000, true, nil, nil, true)
	r1Sv := xaBeA64PeepholeCoreSvEx(r1Ir, -1000000000, true, nil, nil, nil)
	exIr := []any{
		[]any{alSym("lbl"), "rmv_ex"},
		[]any{alSym("bl"), "xfn_rmv_callee"},
		[]any{alSym("str-x"), 31, 28, 224},
		[]any{alSym("ret")},
	}
	pbRmv := alHead(nth(
		0,
		xaBeA64PeepSplitBlksEx(
			exIr,
			0,
			nil,
			nil,
			nil,
			0,
			0,
			477630463,
			477626369,
			nil,
			true,
			nil,
			map[any]any{},
			nil,
		),
	))
	pbSv := alHead(nth(
		0,
		xaBeA64PeepSplitBlksEx(
			exIr,
			0,
			nil,
			nil,
			nil,
			0,
			0,
			477630463,
			477626369,
			nil,
			nil,
			nil,
			map[any]any{},
			nil,
		),
	))
	rbRmv := alHead(alHead(xaBeA64RcsSplitBlksEx(exIr, 0, nil, nil, nil, 0, 0, 0, nil, true, map[any]any{}, nil)))
	rbSv := alHead(alHead(xaBeA64RcsSplitBlksEx(exIr, 0, nil, nil, nil, 0, 0, 0, nil, nil, map[any]any{}, nil)))
	return alAnd(
		xaBeA64IrHasExactOpP(dceRmv, []any{alSym("movz"), 1, 5, 0}),
		func() any {
			return alAnd(
				xaBeA64IrHasExactOpP(dceRmv, []any{alSym("movz"), 2, 7, 0}),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeA64IrHasExactOpP(dceSv, []any{alSym("movz"), 1, 5, 0})))),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(r1Rmv, []any{alSym("mov-rr"), 1, 0}),
								func() any {
									return ((!(alTruthy(xaBeA64IrHasExactOpP(r1Sv, []any{alSym("mov-rr"), 1, 0})))) &&
										(nth(5, pbRmv) == 536346879) &&
										(nth(5, pbSv) == 536346625) &&
										(nth(5, rbRmv) == 536346879) &&
										(nth(5, rbSv) == 536346625))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Check segment of `xa-be-a64-selftest`: Encoder bit-pattern spot checks
// Evaluates bindings `_r16-pair` through `_e4d` in order and returns the list (lmod cmod0 fmap irs ir-arith ir-reg mfr mfn cas-ir) consumed by later checks.
// local
func xaBeA64SelftestEncoderBitPatternSpot() any {
	_r16Pair := func() any { if alTruthy(xaBeA64R16PairSelftest()) { return true }; return func() any { panic("a64 R16 pairing selftest failed") }() }()
	_r16Branch := func() any { if alTruthy(xaBeA64R16BranchSelftest()) { return true }; return func() any { panic("a64 R16 branch range selftest failed") }() }()
	_rawMvPeep := func() any { if alTruthy(xaBeA64RawMvPeepSelftest()) { return true }; return func() any { panic("a64 raw-mv peephole selftest failed") }() }()
	_acrBssCheck := func() any { if alTruthy(xaBeA64AcrBssSelftest()) { return true }; return func() any { panic("a64 ACR BSS layout selftest failed") }() }()
	_tailFrameCheck := xaBeX64TailFrameSelftest(true)
	_localPeepCheck := func() any { if alTruthy(xaBeA64R5LocalPeepSelftest()) { return true }; return func() any { panic("a64 R5 local peephole selftest failed") }() }()
	_pcMixedCheck := func() any { if alTruthy(xaBeA64ParcopyMixedSelftest()) { return true }; return func() any { panic("a64 mixed GPR/FP parcopy selftest failed") }() }()
	_cmp0TstCheck := xaBeA64Cmp0TstSelftest()
	_p9PeepCheck := xaBeA64P9PeepSelftest()
	_rotateCheck := xaBeA64RotateSelftest()
	_mmioCheck := xaBeA64MmioSelftest()
	_r11PeepFail := xaBeA64R11PeepEdgeSelftest()
	_r11PeepCheck := func() any { if (_r11PeepFail == nil) { return true }; return func() any { panic(alCat("a64 R11 peephole edge selftest failed: ", _r11PeepFail)) }() }()
	_r6Check := func() any { if alTruthy(xaBeA64R6CodegenSelftest()) { return true }; return func() any { panic("a64 R6 codegen selftest failed") }() }()
	wRet := xaBeA64InstWord([]any{alSym("ret")}, 4194480, nil)
	wSvc := xaBeA64InstWord([]any{alSym("svc"), 0}, 4194480, nil)
	wCmpAsr63 := xaBeA64InstWord([]any{alSym("cmp-r-asr63"), 16, 0}, 4194480, nil)
	wCmpsp := xaBeA64InstWord([]any{alSym("cmp-sp"), 31, 16}, 4194480, nil)
	wCnt := xaBeA64InstWord([]any{alSym("cnt-8b"), 31, 31}, 4194480, nil)
	wAddext := xaBeA64InstWord([]any{alSym("add-ext"), 31, 31, 16}, 4194480, nil)
	wSubext := xaBeA64InstWord([]any{alSym("sub-ext"), 31, 31, 16}, 4194480, nil)
	wBrk := xaBeA64InstWord([]any{alSym("brk"), 1}, 4194480, nil)
	wDccvau := xaBeA64InstWord([]any{alSym("dc-cvau"), 16}, 4194480, nil)
	wIcivau := xaBeA64InstWord([]any{alSym("ic-ivau"), 16}, 4194480, nil)
	wCtr := xaBeA64InstWord([]any{alSym("mrs-ctr-el0"), 11}, 4194480, nil)
	lblsT := alPut(map[any]any{}, "t", alCons(4259840, nil))
	wAdrp := xaBeA64AdrpWords(0, "t", 4194480, lblsT)
	encOk := ((wRet == 3596551104) &&
		(wSvc == 3556769793) &&
		(wCmpAsr63 == 3951099423) &&
		(wCmpsp == 3945817087) &&
		(wCnt == 237001727) &&
		(wAddext == 2335204351) &&
		(wSubext == 3408946175) &&
		(wBrk == 3558866976) &&
		(wDccvau == 3574299440) &&
		(wIcivau == 3574297904) &&
		(wCtr == 3577413675) &&
		(alHead(wAdrp) == 2415919232) &&
		(alTail(wAdrp) == 2432696320))
	_e1 := func() any { if alTruthy(encOk) { return nil }; return func() any { panic(alCat("enc-ok failed: cmp-asr63=", alStr(wCmpAsr63))) }() }()
	rawElf := xaBeA64EmitRawElf(
		[]any{
			[]any{alSym("label"), "_start"},
			[]any{alSym("movz"), 0, 42, 0},
			[]any{alSym("movz"), 8, 93, 0},
			[]any{alSym("svc"), 0},
			[]any{alSym("ret")},
		},
	)
	seg2Elf := xaBeA64EmitElf(
		[]any{
			[]any{alSym("lbl"), "_start"},
			[]any{alSym("adr-lbl"), 0, "msg"},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("movz"), 8, 94, 0},
			[]any{alSym("svc"), 0},
		},
		[]any{[]any{alSym("lbl"), "msg"}, []any{alSym("bytes"), "ok"}, []any{alSym("zeros"), 6}},
		0,
	)
	_e2 := func() any {
		if ((alHead(rawElf) > 120) &&
			(alHead(seg2Elf) > 176) &&
			(alHead(seg2Elf) < 65536) &&
			alEqual(xaBeA64DataSegLayout(290001, 4194304), alCons(290016, 4549856)) &&
			alEqual(xaBeA64DataSegLayout(65536, 4194304), alCons(65536, 4259840))) {
			return nil
		} else {
			panic("elf size check failed")
		}
	}()
	pr := xaAirParseStr(xaBeA64SelftestSrc())
	hmod := func() any { if alTruthy(alHead(pr)) { return alTail(pr) }; return func() any { panic(alCat("selftest parse error: ", alTail(pr))) }() }()
	lr := xaAirH2lMod(hmod)
	lmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	cmod0 := xaCmodNew()
	fmap := alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, "reg_fixes", []any{"xfn_reg_fixes", "xclo_reg_fixes", 3}), "m3_features", []any{"xfn_m3_features", "xclo_m3_features", 2}), "tail_fp_swap", []any{"xfn_tail_fp_swap", "xclo_tail_fp_swap", 2}), "tail_fp_target", []any{"xfn_tail_fp_target", "xclo_tail_fp_target", 2}), "sys_demo", []any{"xfn_sys_demo", "xclo_sys_demo", 3}), "arena_catch_mv", []any{"xfn_arena_catch_mv", "xclo_arena_catch_mv", 2}), "simd_mem", []any{"xfn_simd_mem", "xclo_simd_mem", 2}), "fp10_mix", []any{"xfn_fp10_mix", "xclo_fp10_mix", 11}), "arith_ops", []any{"xfn_arith_ops", "xclo_arith_ops", 4}), "helper", []any{"xfn_helper", "xclo_helper", 7})
	crFull := xaBeA64CompileModOpts(lmod, fmap, cmod0, nil, nil)
	crFast := xaBeA64CompileModOpts(lmod, fmap, cmod0, true, nil)
	_fullChk := func() any { if alTruthy(xaAirErrP(crFull)) { return func() any { panic(alTail(crFull)) }() }; return nil }()
	_fastChk := func() any { if alTruthy(xaAirErrP(crFast)) { return func() any { panic(alTail(crFast)) }() }; return nil }()
	prPriv := xaAirParseStr(xaBeA64SelftestPrivSrc())
	privMod := func() any { if alTruthy(alHead(prPriv)) { return alTail(prPriv) }; return func() any { panic(alCat("priv parse error: ", alTail(prPriv))) }() }()
	crPriv := xaBeA64CompileModOpts(privMod, fmap, cmod0, nil, true)
	_privChk := func() any { if alTruthy(xaAirErrP(crPriv)) { return func() any { panic(alTail(crPriv)) }() }; return nil }()
	irs := nth(0, alTail(crFull))
	pirs := nth(0, alTail(crPriv))
	irArith := nth(1, irs)
	irReg := nth(8, irs)
	irSys := nth(0, pirs)
	irOk := alAnd(
		xaBeA64IrHasOpP(irArith, alSym("smulh")),
		func() any {
			return alAnd(
				xaBeA64IrHasOpP(irArith, alSym("cmp-r-asr63")),
				func() any {
					return alAnd(
						xaBeA64IrHasLblRefP(irArith, "rt_sb_stack_err"),
						func() any {
							return alAnd(
								xaBeA64IrHasOpP(irArith, alSym("fadd-d")),
								func() any {
									return alAnd(
										xaBeA64IrHasOpP(irArith, alSym("fcvtzs-xd")),
										func() any {
											return alAnd(
												xaBeA64IrHasOpP(irSys, alSym("svc")),
												func() any {
													return alAnd(
														xaBeA64IrHasLblDefP(irSys, "my_sys_alias"),
														func() any {
															return alAnd(
																(!(alTruthy(xaBeA64IrHasLblRefP(irSys, "rt_sb_stack_err")))),
																func() any {
																	return alAnd(
																		xaBeA64IrHasExactOpP(irReg, []any{alSym("fmov-dx"), 30, 17}),
																		func() any {
																			return ((!(alTruthy(xaBeA64IrHasExactOpP(irReg, []any{alSym("fmov-dx"), 30, 16})))) &&
																				(xaBeA64IrCountOpLoop(irReg, alSym("fcvt-ds"), 0) == 1))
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
	_e3 := func() any { if alTruthy(irOk) { return nil }; return func() any { panic("ir-ok check failed") }() }()
	mfr := []any{
		alSym("a64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		nil,
		nil,
		alPut(map[any]any{}, 0, -32),
		-48,
		-64,
		-80,
		-96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		nil,
		map[any]any{},
	}
	mfn := xaAirMkFn("m", nil, nil, nil, nil, nil, map[any]any{}, nil, map[any]any{}, nil)
	cvtVm := alPut(alPut(map[any]any{}, "fx", 1), "d", 0)
	cvtLm := alPut(alPut(map[any]any{}, 1, "d0"), 0, []any{alSym("raw-slot"), 0})
	cvtCtx := []any{
		fmap,
		map[any]any{},
		cvtLm,
		cvtVm,
		mfr,
		nil,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
	}
	cvtIns := xaAirMkInst(
		[]any{[]any{"d", "i64"}},
		"l.cvt.i64.f64",
		[]any{[]any{alSym("var"), "fx"}},
		nil,
		nil,
		nil,
	)
	cvtIr := reverse(nth(0, xaBeA64LowerInst(cvtIns, 0, mfn, cvtCtx, []any{nil, nil, cmod0})))
	cvtOk := alAnd(
		xaBeA64IrHasExactOpP(cvtIr, []any{alSym("adds-i"), 31, 17, 1}),
		func() any {
			return (!(alTruthy(xaBeA64IrHasExactOpP(cvtIr, []any{alSym("adds-i"), 17, 17, 1}))))
		},
	)
	_e4a := func() any { if alTruthy(cvtOk) { return nil }; return func() any { panic("l.cvt.i64.f64 spilled dst check failed") }() }()
	casVm := alPut(alPut(alPut(alPut(alPut(map[any]any{}, "n", 4), "o", 3), "p", 2), "ok", 1), "d", 0)
	casLm := alPut(alPut(alPut(alPut(alPut(map[any]any{}, 4, "x3"), 3, "x2"), 2, "x11"), 1, "x1"), 0, "x0")
	casIr := reverse(
		nth(
			0,
			xaBeA64EmitAtomic(
				"cas",
				"i64",
				[]any{[]any{"d", "i64"}, []any{"ok", "b1"}},
				[]any{
					[]any{alSym("var"), "p"},
					[]any{alSym("i"), 0},
					[]any{alSym("var"), "o"},
					[]any{alSym("var"), "n"},
				},
				casLm,
				casVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	casOk := ((!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 11, 29, -48})))) &&
		(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 11, 29, -64})))) &&
		(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 11, 29, -80})))) &&
		(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("str-x"), 11, 31, 0})))))
	_e4b := func() any { if alTruthy(casOk) { return nil }; return func() any { panic("l.cas x11 preservation check failed") }() }()
	lepSt := xaBeA64LoadExtraParams(true, nil, mfr, []any{nil, nil, cmod0})
	_e4c := func() any { if alTruthy(xaBeA64IrHasExactOpP(nth(0, lepSt), []any{alSym("str-x"), 31, 28, 200})) { return nil }; return func() any { panic("load-extra-params stale [x28+200] check failed") }() }()
	qfR := xaBeA64InitQval(f64(1.5), 0, 0, cmod0, nil)
	qvR := xaBeA64InitQval(xaBeA64NormQval([]any{10, []any{20, 30}}), 0, 0, cmod0, nil)
	_e4d := func() any {
		if (pairp(nth(2, qfR)) &&
			alTruthy(func() any {
				qfi := alHead(nth(2, qfR))
				return (alEq(alHead(qfi), alSym("adr-lbl-add")) && alEqual(nth(1, qfi), 0) && alEqual(nth(3, qfi), 5))
			}()) &&
			(nth(0, qvR) >= 4)) {
			return nil
		} else {
			panic("init-qval f64/nested-vec check failed")
		}
	}()
	return []any{lmod, cmod0, fmap, irs, irArith, irReg, mfr, mfn, casIr}
}

// Check segment of `xa-be-a64-selftest`: Raw string .data records (rt_d_w2p_proc_task "/proc/self/task/" is 16 bytes) must end 8...
// Evaluates bindings `sg17-ir` through `tr-stubs` in order and returns the list (bad-chk bad-big bad-stl bad-ord m4b-sys-ok ir-al ir-fl ir-sy tr-ir tr-stubs) consumed by later checks.
// local
func xaBeA64SelftestRawStringDataRecords(cmod0 any, fmap any, casIr any) any {
	sg17Ir := reverse(nth(0, xaBeA64StoreGpr(alCons(alSym("mem"), -300), 17, []any{nil, nil, cmod0})))
	_e4e := func() any {
		if (alTruthy(xaBeA64IrHasExactOpP(sg17Ir, []any{alSym("str-x"), 16, 31, 0})) &&
			alTruthy(xaBeA64IrHasExactOpP(sg17Ir, []any{alSym("ldr-x"), 16, 31, 0})) &&
			alTruthy(xaBeA64IrHasExactOpP(sg17Ir, []any{alSym("str-x"), 17, 16, 0}))) {
			return nil
		} else {
			panic("store-gpr x17 deep-slot x16 save/restore check failed")
		}
	}()
	_e4f := func() any {
		if (alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stp-pre"), 14, 15, 31, -2})) &&
			alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("ldp-post"), 14, 15, 31, 2})) &&
			(!(alTruthy(xaBeA64IrHasExactOpP(casIr, []any{alSym("stur-x"), 14, 29, -80}))))) {
			return nil
		} else {
			panic("emit-atomic t2/t3 stack save check failed")
		}
	}()
	spOffIr := reverse(xaBeA64EmitStoreOffOnto(alSym("x"), 17, 31, -300, 31, nil))
	_e4g := func() any { if alTruthy(xaBeA64IrHasExactOpP(spOffIr, []any{alSym("sub-i"), 15, 31, 284})) { return nil }; return func() any { panic("emit-store-off-onto rn=31 offset adjust check failed") }() }()
	_e4h := func() any { if (alTruthy(xaBeA64RawStrAlignOkP(24)) && alTruthy(xaBeA64BcloAlignOkP())) { return nil }; return func() any { panic("raw string / static closure .data 8-byte alignment check failed") }() }()
	badChk := xaBeA64CheckIrOpts([]any{[]any{alSym("lbl"), "f"}, []any{alSym("ret")}}, nil, 0, nil)
	badBig := xaBeA64CheckIrOpts(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("movz"), 0, alBigInt("184467440737095516160"), 0},
			[]any{alSym("ret")},
		},
		nil,
		0,
		true,
	)
	badStl := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("stlxr-x"), 8, 8, 9}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	badOrd := xaBeA64CheckIrOpts(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("ret")},
		},
		true,
		0,
		true,
	)
	m4bSysOk := (alEqual(xaBeA64SysNum("fchmod"), 52) &&
		alEqual(xaBeA64SysNum("fchmodat"), 53) &&
		alEqual(xaBeA64SysNum("prctl"), 167) &&
		alEqual(xaBeA64SysNum("accept4"), 242) &&
		alEqual(xaBeA64SysNum("prlimit64"), 261) &&
		alEqual(xaBeA64SysNum("seccomp"), 277) &&
		alEqual(xaBeA64SysNum("statx"), 291) &&
		alEqual(xaBeA64SysNum("close_range"), 436))
	m4bSrc := "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))"
	m4bPr := xaAirParseStr(m4bSrc)
	m4bMod := func() any { if alTruthy(alHead(m4bPr)) { return alTail(m4bPr) }; return func() any { panic(alCat("m4b a64 parse: ", alTail(m4bPr))) }() }()
	m4bCr := xaBeA64CompileModOpts(m4bMod, fmap, cmod0, nil, true)
	_m4bChk := func() any { if alTruthy(xaAirErrP(m4bCr)) { return func() any { panic(alTail(m4bCr)) }() }; return nil }()
	m4bIrs := nth(0, alTail(m4bCr))
	irAl := nth(0, m4bIrs)
	irFl := nth(1, m4bIrs)
	irSy := nth(2, m4bIrs)
	trIr := xaBeA64TrampolineIr()
	trStubs := []any{
		[]any{alSym("lbl"), "rt_sigaction_ign_pipe"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_init_main_stk"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w1s_init_heap"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_intern_buf"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "xa_init_program"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_freeze_const_globals"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w1s_str_from_cstr"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_cons"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_sandbox_worker_main"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_find_export"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_string_to_number"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_parse_lisp"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_args_list"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_car"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_cdr"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_reverse"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_apply_list"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_format_sexp"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_write_cstr"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_gc_run"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_notfn"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_arity"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_arity_clo"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_type"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_i64_val"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_not_vec"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_sb_stack_err"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_err_catch_depth"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_arena_unwind_to"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_arena_unwind_to_depth"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_b_vec"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_fatal_str"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_file_arg"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_aln_file_arg"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_aln_manifest"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_env_telemetry"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_validate_flags"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_run_repl"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_run_comp_daemon"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_cli_emit_result"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_print_profile"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w2s_jit_cli_exec"},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), "rt_w2s_jit_cli_cleanup"},
		[]any{alSym("ret")},
	}
	return []any{badChk, badBig, badStl, badOrd, m4bSysOk, irAl, irFl, irSy, trIr, trStubs}
}

// Check segment of `xa-be-a64-selftest`: Audit backstops, root gating, and reg-offset loadx/storex checks
// Evaluates bindings `tr-elf` through `shift-ok` in order and returns the list (shk-u m4b-ok lim-ok er-nojit gate-ok rx-vm rx-lm rx-l64 rx-l32 rx-l1 rx-lf64 rx-s64 rx-s32 rx-d16 rx-sc3 shift-ok) consumed by later checks.
// local
func xaBeA64SelftestAuditBackstopsRootGating(cmod0 any, fmap any, mfr any, m4bSysOk any, irAl any, irFl any, irSy any, trIr any, trStubs any) any {
	trElf := xaBeA64EmitElf(
		xaAppendFast(trIr, trStubs),
		xaAppendFast(
			xaBeA64RtDataFor(nil),
			[]any{
				[]any{alSym("lbl"), "xa_exports_table"},
				[]any{alSym("u64"), 0},
				[]any{alSym("u64"), 0},
				[]any{alSym("u64"), 0},
				[]any{alSym("lbl"), "xa_prof_table"},
				[]any{alSym("u64"), 0},
			},
		),
		0,
	)
	shkUPr := xaAirParseStr("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))")
	shkU := func() any { if alTruthy(alHead(shkUPr)) { return alTail(shkUPr) }; return func() any { panic("shk_u parse") }() }()
	shkRt := xaBeA64ShakeRtFns(shkU, xaAirRtCoreMod("aarch64"), nil)
	shkFns := xaAirModFuncs(shkRt)
	m4bOk := alAnd(
		m4bSysOk,
		func() any {
			return alAnd(
				xaBeA64IrHasOpP(irAl, alSym("stp-pre")),
				func() any {
					return alAnd(
						xaBeA64IrHasOpP(irAl, alSym("sub-i")),
						func() any {
							return alAnd(
								alHead(xaBeA64CheckIrOpts(irAl, nil, 0, nil)),
								func() any {
									return alAnd(
										xaBeA64IrHasOpP(irFl, alSym("mrs-ctr-el0")),
										func() any {
											return alAnd(
												xaBeA64IrHasOpP(irFl, alSym("dc-cvau")),
												func() any {
													return alAnd(
														xaBeA64IrHasOpP(irFl, alSym("dsb-ish")),
														func() any {
															return alAnd(
																xaBeA64IrHasOpP(irFl, alSym("ic-ivau")),
																func() any {
																	return alAnd(
																		xaBeA64IrHasOpP(irFl, alSym("isb")),
																		func() any {
																			return alAnd(
																				alHead(xaBeA64CheckIrOpts(irFl, nil, 0, nil)),
																				func() any {
																					return alAnd(
																						xaBeA64IrHasOpP(irSy, alSym("svc")),
																						func() any {
																							return alAnd(
																								alHead(xaBeA64CheckIrOpts(irSy, nil, 0, nil)),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasLblDefP(trIr, "rt_call_clo"),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasLblDefP(trIr, "rt_tail_guard"),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasLblDefP(trIr, "rt_tail_guard_chk"),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasLblDefP(trIr, "rt_call_clo_vec"),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasLblDefP(trIr, "rt_clone_thread"),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasLblDefP(trIr, "rt_jit_invoke_tramp"),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasLblDefP(trIr, "rt_sb_longjmp"),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasLblDefP(trIr, "rt_b_xa_try"),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasLblDefP(trIr, "rt_try_catch"),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasLblDefP(trIr, "rt_unwind_return"),
																																												func() any {
																																													return alAnd(
																																														(alHead(trElf) > 176),
																																														func() any {
																																															return alAnd(
																																																nth(3, xaBeA64RtAbi("rt_b_i64_vec_ref")),
																																																func() any {
																																																	return alAnd(
																																																		alEqual(nth(1, xaBeA64RtAbi("rt_call_clo_vec")), 2),
																																																		func() any {
																																																			return alAnd(
																																																				alEqual(nth(1, xaBeA64RtAbi("rt_clone_thread")), 4),
																																																				func() any {
																																																					return alAnd(
																																																						alEqual(nth(1, xaBeA64RtAbi("rt_jit_invoke_tramp")), 7),
																																																						func() any {
																																																							return alAnd(
																																																								alEqual(nth(1, xaBeA64RtAbi("rt_sb_longjmp")), 1),
																																																								func() any {
																																																									return alAnd(
																																																										(!(xaAirRtFindFn(shkFns, "rt_b_cons") == nil)),
																																																										func() any {
																																																											return alAnd(
																																																												(!(xaAirRtFindFn(shkFns, "rt_gc_run") == nil)),
																																																												func() any {
																																																													return alAnd(
																																																														(xaAirRtFindFn(shkFns, "rt_b_reverse") == nil),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64IrHasExactOpP(trIr, []any{alSym("movz"), 17, 65520, 0}),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaBeA64IrHasExactOpP(trIr, []any{alSym("movk"), 17, 253, 1}),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaBeA64IrHasExactOpP(trIr, []any{alSym("str-x"), 17, 16, 4040}),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaBeA64IrHasExactOpP(trIr, []any{alSym("mov-rr"), 17, 31}),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaBeA64IrHasExactOpP(trIr, []any{alSym("cmp-r"), 16, 17}),
																																																																								func() any {
																																																																									return alAnd(
																																																																										(!(alTruthy(xaBeA64IrHasExactOpP(trIr, []any{alSym("cmp-r"), 16, 31})))),
																																																																										func() any {
																																																																											return alAnd(
																																																																												xaBeA64IrHasLblDefP(trIr, ".La_ccv_nomv"),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaBeA64IrHasLblDefP(trIr, ".La_ccv_stk_ok"),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaBeA64IrHasLblDefP(trIr, ".La_cli_chk_raw"),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaBeA64IrHasLblDefP(xaBeA64RtDataFor(nil), "rt_opt_sbworker"),
																																																																																		func() any {
																																																																																			return xaBeA64IrHasExactOpP(
																																																																																				alTail(xaBeA64InitProgramIr(cmod0, "helper", fmap)),
																																																																																				[]any{alSym("bcond"), "ne", ".La_skip_top"},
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
	limOk := alAnd(
		xaBeA64MvOffOkP(11),
		func() any {
			return alAnd(
				(!alTruthy(xaBeA64MvOffOkP(12))),
				func() any {
					return alAnd(
						xaBeA64FpRetCountOkP(8),
						func() any {
							return alAnd(
								(!alTruthy(xaBeA64FpRetCountOkP(9))),
								func() any {
									return alAnd(
										xaBeA64ExtraArgSlotOkP(1023, alSym("gpr")),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeA64ExtraArgSlotOkP(1024, alSym("gpr"))))),
												func() any {
													return alAnd(
														xaBeA64ExtraArgSlotOkP(1022, alSym("simd")),
														func() any {
															return (!(alTruthy(xaBeA64ExtraArgSlotOkP(1023, alSym("simd")))))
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
	erNojit := xaBeA64ExtraRoots(cmod0, nil, nil)
	erJit := xaBeA64ExtraRoots(cmod0, nil, true)
	stubsNj := xaBeA64UnusedJitCliStubs(shkRt)
	gateOk := alAnd(
		(!(alTruthy(xaBeA64InListP("rt_sandbox_worker_main", erNojit)))),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64InListP("rt_w2s_jit_cli_exec", erNojit)))),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeA64InListP("rt_w2s_jit_cli_cleanup", erNojit)))),
						func() any {
							return alAnd(
								xaBeA64InListP("rt_cli_file_arg", erNojit),
								func() any {
									return alAnd(
										xaBeA64InListP("rt_cli_aln_file_arg", erNojit),
										func() any {
											return alAnd(
												xaBeA64InListP("rt_cli_emit_result", erNojit),
												func() any {
													return alAnd(
														xaBeA64InListP("rt_b_format_sexp", erNojit),
														func() any {
															return alAnd(
																xaBeA64InListP("rt_b_parse_lisp", erNojit),
																func() any {
																	return alAnd(
																		xaBeA64InListP("rt_cli_args_list", erNojit),
																		func() any {
																			return alAnd(
																				xaBeA64InListP("rt_sandbox_worker_main", erJit),
																				func() any {
																					return alAnd(
																						xaBeA64InListP("rt_w2s_jit_cli_exec", erJit),
																						func() any {
																							return alAnd(
																								xaBeA64InListP("rt_w2s_jit_cli_cleanup", erJit),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasLblDefP(stubsNj, "rt_sandbox_worker_main"),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_exec"),
																												func() any {
																													return xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_cleanup")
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
	rxVm := alPut(alPut(alPut(map[any]any{}, "v", 2), "i", 1), "b", 0)
	rxLm := alPut(alPut(alPut(map[any]any{}, 2, "x2"), 1, "x1"), 0, "x0")
	rxL64 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxL32 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i32"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 4},
					[]any{alSym("imm-i"), 0},
				},
				"i32",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxL1 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxLf64 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("fpr"), 0),
				[]any{
					[]any{alSym("imm-type"), "f64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
				},
				"f64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxS64 := reverse(
		nth(
			0,
			xaBeA64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 0},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxS32 := reverse(
		nth(
			0,
			xaBeA64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i32"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 4},
					[]any{alSym("imm-i"), 0},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxD16 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 16},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	rxSc3 := reverse(
		nth(
			0,
			xaBeA64EmitLoadx(
				alCons(alSym("gpr"), 2),
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 3},
					[]any{alSym("imm-i"), 0},
				},
				"i64",
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	shiftB := []any{alSym("var"), "b"}
	shiftD := alCons(alSym("gpr"), 2)
	shift5 := []any{alSym("imm-i"), 5}
	shiftSt := []any{nil, nil, cmod0}
	shiftOk := (alEqual(alHead(xaBeA64EmitShift("shl", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{[]any{alSym("ubfm"), 2, 0, 59, 58}}) &&
		alEqual(alHead(xaBeA64EmitShift("shr", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{[]any{alSym("ubfm"), 2, 0, 5, 63}}) &&
		alEqual(alHead(xaBeA64EmitShift("sar", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{[]any{alSym("sbfm"), 2, 0, 5, 63}}) &&
		alEqual(alHead(xaBeA64EmitShift("sar", "i8", shiftD, shiftB, shift5, rxLm, rxVm, mfr, map[any]any{}, shiftSt)), []any{
			[]any{alSym("sbfm"), 2, 2, 0, 7},
			[]any{alSym("sbfm"), 2, 2, 5, 63},
			[]any{alSym("sbfm"), 2, 2, 0, 7},
			[]any{alSym("mov-rr"), 2, 0},
		}) &&
		alEqual(alHead(xaBeA64EmitShift(
			"shl",
			"i64",
			shiftD,
			shiftB,
			[]any{alSym("imm-i"), 64},
			rxLm,
			rxVm,
			mfr,
			map[any]any{},
			shiftSt,
		)), []any{[]any{alSym("mov-rr"), 2, 0}}))
	return []any{
		shkU,
		m4bOk,
		limOk,
		erNojit,
		gateOk,
		rxVm,
		rxLm,
		rxL64,
		rxL32,
		rxL1,
		rxLf64,
		rxS64,
		rxS32,
		rxD16,
		rxSc3,
		shiftOk,
	}
}

// Check segment of `xa-be-a64-selftest`: R3 checks: combined rt APIs, 2-pass frameless leaf, cbz/cbnz + far, csel, 8B memcpy/mem...
// Evaluates bindings `rx-ok` through `r3-mod` in order and returns the list (rx-ok cbz-lbls w-cbz w-cbnz w-cbz-far bad-cbz widen-cbz rt-full-pr rt-shk-pr r3-mod) consumed by later checks.
// local
func xaBeA64SelftestR3ChecksCombinedRt(shkU any, rxL64 any, rxL32 any, rxL1 any, rxLf64 any, rxS64 any, rxS32 any, rxD16 any, rxSc3 any) any {
	rxOk := alAnd(
		alEqual(xaBeA64InstWord([]any{alSym("ldr-rx"), 0, 1, 2, 1}, 0, map[any]any{}), 4167202848),
		func() any {
			return alAnd(
				alEqual(xaBeA64InstWord([]any{alSym("ldrsw-rx"), 0, 1, 2, 1}, 0, map[any]any{}), 3097655328),
				func() any {
					return alAnd(
						alEqual(xaBeA64InstWord([]any{alSym("str-rx"), 0, 1, 2, 0}, 0, map[any]any{}), 4163004448),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(rxL64, []any{alSym("ldr-rx"), 2, 0, 1, 1}),
								func() any {
									return alAnd(
										(xaListLen(rxL64) == 1),
										func() any {
											return alAnd(
												xaBeA64IrHasExactOpP(rxL32, []any{alSym("ldrsw-rx"), 2, 0, 1, 1}),
												func() any {
													return alAnd(
														(xaBeA64IrCountOpLoop(rxL32, alSym("sbfm"), 0) == 0),
														func() any {
															return alAnd(
																xaBeA64IrHasExactOpP(rxL1, []any{alSym("ldr-rx"), 2, 0, 1, 0}),
																func() any {
																	return alAnd(
																		xaBeA64IrHasExactOpP(rxLf64, []any{alSym("ldr-rd"), 0, 0, 1, 1}),
																		func() any {
																			return alAnd(
																				xaBeA64IrHasExactOpP(rxS64, []any{alSym("str-rx"), 2, 0, 1, 1}),
																				func() any {
																					return alAnd(
																						(xaListLen(rxS64) == 1),
																						func() any {
																							return alAnd(
																								xaBeA64IrHasExactOpP(rxS32, []any{alSym("str-rw"), 2, 0, 1, 1}),
																								func() any {
																									return alAnd(
																										(xaListLen(rxS32) == 1),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasExactOpP(rxD16, []any{alSym("add-i"), 16, 0, 16}),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasExactOpP(rxD16, []any{alSym("ldr-rx"), 2, 16, 1, 1}),
																														func() any {
																															return alAnd(
																																(!(alTruthy(xaBeA64IrHasOpP(rxSc3, alSym("ldr-rx"))))),
																																func() any {
																																	return alAnd(
																																		alHead(xaBeA64CheckIrOpts(
																																			alCons([]any{alSym("lbl"), "f"}, xaAppendFast(rxL64, []any{[]any{alSym("ret")}})),
																																			nil,
																																			0,
																																			true,
																																		)),
																																		func() any {
																																			return alAnd(
																																				alHead(xaBeA64CheckIrOpts(
																																					alCons([]any{alSym("lbl"), "f"}, xaAppendFast(rxL32, []any{[]any{alSym("ret")}})),
																																					nil,
																																					0,
																																					true,
																																				)),
																																				func() any {
																																					return alHead(xaBeA64CheckIrOpts(
																																						alCons([]any{alSym("lbl"), "f"}, xaAppendFast(rxS64, []any{[]any{alSym("ret")}})),
																																						nil,
																																						0,
																																						true,
																																					))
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
	cbzLbls := alPut(map[any]any{}, "t", alCons(4194488, true))
	wCbz := xaBeA64InstWord([]any{alSym("cbz"), 0, "t"}, 4194480, cbzLbls)
	wCbnz := xaBeA64InstWord([]any{alSym("cbnz"), 1, "t"}, 4194480, cbzLbls)
	wCbzFar := xaBeA64CbzFarWords(nil, 0, "t", 4194480, cbzLbls)
	badCbz := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("cbz"), 31, "f"}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	widenCbz := xaBeA64LayoutCodeFixpoint(
		[]any{
			[]any{alSym("lbl"), "s"},
			[]any{alSym("cbz"), 0, "far"},
			[]any{alSym("zeros"), 1048580},
			[]any{alSym("lbl"), "far"},
			[]any{alSym("ret")},
		},
		0,
		0,
	)
	rtFullPr := xaAirRtFullModAndLblMap("aarch64")
	rtShkPr := xaAirRtShakenModAndLblMapOpts("aarch64", shkU, nil, nil)
	r3Src := "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x ptr) (y i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((x ptr) (y i64))\n                  (= (h i64) (l.loadx (type i64) x y (i 3) (i 0)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))"
	r3Pr := xaAirParseStr(r3Src)
	r3Mod := func() any { if alTruthy(alHead(r3Pr)) { return alTail(r3Pr) }; return func() any { panic(alCat("r3 parse: ", alTail(r3Pr))) }() }()
	return []any{rxOk, cbzLbls, wCbz, wCbnz, wCbzFar, badCbz, widenCbz, rtFullPr, rtShkPr, r3Mod}
}

// Check segment of `xa-be-a64-selftest`: R4 perf & codegen checks:
// Evaluates bindings `r3-fmap` through `sb-tr-ir` in order and returns the list (ir-leaf-ok ir-leaf-fr ir-mem lf-id-2p r4-ok r3-ok sb-tr-ir) consumed by later checks.
// local
func xaBeA64SelftestR4PerfCodegenChecks(lmod any, cmod0 any, fmap any, irs any, irArith any, irReg any, mfn any, trIr any, cbzLbls any, wCbz any, wCbnz any, wCbzFar any, badCbz any, widenCbz any, rtFullPr any, rtShkPr any, r3Mod any) any {
	r3Fmap := alPut(alPut(alPut(alPut(alPut(map[any]any{}, "mem_ops", []any{"xfn_mem_ops", "xclo_mem_ops", 3}), "tbz_demo", []any{"xfn_tbz_demo", "xclo_tbz_demo", 2}), "leaf_mulh", []any{"xfn_leaf_mulh", "xclo_leaf_mulh", 2}), "leaf_need_frame", []any{"xfn_leaf_need_frame", "xclo_leaf_need_frame", 2}), "leaf_ok", []any{"xfn_leaf_ok", "xclo_leaf_ok", 3})
	r3Cr := xaBeA64CompileModOpts(r3Mod, r3Fmap, cmod0, nil, true)
	_r3Chk := func() any { if alTruthy(xaAirErrP(r3Cr)) { return func() any { panic(alTail(r3Cr)) }() }; return nil }()
	r3Irs := nth(0, alTail(r3Cr))
	irLeafOk := nth(0, r3Irs)
	irLeafFr := nth(1, r3Irs)
	irLeafMulh := nth(2, r3Irs)
	irTbz := nth(3, r3Irs)
	irMem := nth(4, r3Irs)
	lfFn := nth(1, xaAirModFuncs(r3Mod))
	lf2p := xaBeA64CompileFnOpts(lfFn, r3Fmap, map[any]any{}, cmod0, nil, true)
	lfId2p := xaCmodXcmid(nth(1, alTail(lf2p)))
	irHelper := nth(0, irs)
	skipForms := []any{
		[]any{alSym("lbl"), "s"},
		[]any{alSym("bcond"), "eq", "e"},
		[]any{alSym("zeros"), 4096},
		[]any{alSym("lbl"), "e"},
		[]any{alSym("ret")},
	}
	skipLay := xaBeA64LayoutCodeFixpoint(skipForms, 0, 0)
	wTbz := xaBeA64InstWord([]any{alSym("tbz"), 0, 3, "t"}, 4194480, cbzLbls)
	wTbnz := xaBeA64InstWord([]any{alSym("tbnz"), 1, 35, "t"}, 4194480, cbzLbls)
	wTbzFar := xaBeA64TbzFarWords(nil, 0, 3, "t", 4194480, cbzLbls)
	badTbz := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("tbz"), 0, 64, "f"}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	badNumlbl := xaBeA64CheckIrOpts(
		[]any{[]any{alSym("lbl"), "f"}, []any{alSym("b"), 999999}, []any{alSym("ret")}},
		nil,
		0,
		true,
	)
	widenTbz := xaBeA64LayoutCodeFixpoint(
		[]any{
			[]any{alSym("lbl"), "s"},
			[]any{alSym("tbz"), 0, 3, "far"},
			[]any{alSym("zeros"), 32772},
			[]any{alSym("lbl"), "far"},
			[]any{alSym("ret")},
		},
		0,
		0,
	)
	lblNewR := xaBeA64NewLbl(".Ltst_", []any{nil, nil, cmod0})
	blkLblR := xaBeA64AllocBlkLbls(0, 2, map[any]any{}, cmod0)
	xaoTbzLoc := xaBeA64EncTextXao(
		[]any{
			[]any{alSym("lbl"), "fn_t"},
			[]any{alSym("lbl"), 12345},
			[]any{alSym("tbz"), 0, 3, 12345},
			[]any{alSym("ret")},
		},
	)
	xaoTbzExt := xaBeA64EncTextXao([]any{[]any{alSym("lbl"), "fn_e"}, []any{alSym("tbnz"), 1, 33, "ext_tgt"}, []any{alSym("ret")}})
	mhVm := alPut(alPut(alPut(map[any]any{}, "b", 2), "a", 1), "d", 0)
	mhLm := alPut(alPut(alPut(map[any]any{}, 2, []any{alSym("raw-slot"), 2}), 1, []any{alSym("raw-slot"), 1}), 0, []any{alSym("raw-slot"), 0})
	mhFr := []any{
		alSym("a64-frame"),
		nil,
		nil,
		0,
		0,
		0,
		0,
		nil,
		nil,
		nil,
		nil,
		alPut(alPut(alPut(map[any]any{}, 2, -32), 1, -24), 0, -16),
		-48,
		-64,
		-80,
		-96,
		96,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		0,
		0,
		map[any]any{},
		nil,
		map[any]any{},
	}
	mhCtx := []any{
		fmap,
		map[any]any{},
		mhLm,
		mhVm,
		mhFr,
		nil,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
	}
	mhIns := xaAirMkInst(
		[]any{[]any{"d", "i64"}},
		"l.umulh",
		[]any{[]any{alSym("var"), "a"}, []any{alSym("var"), "b"}},
		nil,
		nil,
		nil,
	)
	mhIr := reverse(nth(0, xaBeA64LowerInst(mhIns, 0, mfn, mhCtx, []any{nil, nil, cmod0})))
	mirNoHnd := xaBeA64BuildMir(nth(0, xaAirModFuncs(r3Mod)), xaAirRaTargetA64())
	mirWHnd := xaBeA64BuildMir(nth(4, xaAirModFuncs(lmod)), xaAirRaTargetA64())
	r4Ok := alAnd(
		alEq(nth(2, skipLay), skipForms),
		func() any {
			return alAnd(
				numberp(alHead(lblNewR)),
				func() any {
					return alAnd(
						numberp(alGet(alHead(blkLblR), 0)),
						func() any {
							return alAnd(
								numberp(alGet(alHead(blkLblR), 1)),
								func() any {
									return alAnd(
										alEqual(nth(2, xaoTbzLoc), []any{alCons("fn_t", 0)}),
										func() any {
											return alAnd(
												(nth(3, xaoTbzLoc) == nil),
												func() any {
													return alAnd(
														alEqual(nth(3, xaoTbzExt), []any{[]any{"TEXT_REL_A64_JUMP26", 4, "ext_tgt"}}),
														func() any {
															return alAnd(
																(alHead(badTbz) == nil),
																func() any {
																	return alAnd(
																		(alHead(badNumlbl) == nil),
																		func() any {
																			return alAnd(
																				(wTbz == 907542592),
																				func() any {
																					return alAnd(
																						(wTbnz == 3071803457),
																						func() any {
																							return alAnd(
																								(alHead(wTbzFar) == 924319808),
																								func() any {
																									return alAnd(
																										(alTail(wTbzFar) == 335544321),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasOpP(nth(2, widenTbz), alSym("tbz-far")),
																												func() any {
																													return alAnd(
																														(!(alTruthy(xaBeA64IrHasOpP(irLeafMulh, alSym("stp-pre"))))),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasOpP(irLeafMulh, alSym("smulh")),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasOpP(irLeafMulh, alSym("umulh")),
																																		func() any {
																																			return alAnd(
																																				(!(alTruthy(xaBeA64IrHasOpP(irLeafMulh, alSym("stur-x"))))),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasExactOpP(mhIr, []any{alSym("ldur-x"), 16, 29, -24}),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasExactOpP(mhIr, []any{alSym("ldur-x"), 17, 29, -32}),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasExactOpP(mhIr, []any{alSym("umulh"), 16, 16, 17}),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasExactOpP(mhIr, []any{alSym("stur-x"), 16, 29, -16}),
																																												func() any {
																																													return alAnd(
																																														(xaListLen(mhIr) == 4),
																																														func() any {
																																															return alAnd(
																																																(!(alTruthy(xaBeA64IrHasExactOpP(mhIr, []any{alSym("stur-x"), 11, 29, -48})))),
																																																func() any {
																																																	return alAnd(
																																																		xaBeA64IrHasExactOpP(irLeafOk, []any{alSym("str-x"), 31, 28, 224}),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeA64IrHasExactOpP(irHelper, []any{alSym("str-x"), 16, 28, 224}),
																																																				func() any {
																																																					return alAnd(
																																																						xaBeA64IrHasOpP(irHelper, alSym("stp-off")),
																																																						func() any {
																																																							return alAnd(
																																																								xaBeA64IrHasOpP(irHelper, alSym("ldp-off")),
																																																								func() any {
																																																									return alAnd(
																																																										(!(alTruthy(xaBeA64IrHasOpP(irTbz, alSym("and-bm"))))),
																																																										func() any {
																																																											return alAnd(
																																																												xaBeA64IrHasOpP(irTbz, alSym("tbnz")),
																																																												func() any {
																																																													return alAnd(
																																																														xaBeA64IrHasOpP(irTbz, alSym("tbz")),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64IrHasExactOpP(trIr, []any{alSym("movz"), 21, 64, 1}),
																																																																func() any {
																																																																	return ((!(nth(0, mirNoHnd) == nil)) && (!(nth(0, mirWHnd) == nil)))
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
	r3Ok := alAnd(
		(wCbz == 3019898944),
		func() any {
			return alAnd(
				(wCbnz == 3036676161),
				func() any {
					return alAnd(
						(alHead(wCbzFar) == 3036676160),
						func() any {
							return alAnd(
								(alTail(wCbzFar) == 335544321),
								func() any {
									return alAnd(
										(alHead(badCbz) == nil),
										func() any {
											return alAnd(
												xaBeA64IrHasOpP(nth(2, widenCbz), alSym("cbz-far")),
												func() any {
													return alAnd(
														alHas(alTail(rtFullPr), "rt_call_clo_vec"),
														func() any {
															return alAnd(
																(!(xaAirRtFindFn(xaAirModFuncs(alHead(rtShkPr)), "rt_b_cons") == nil)),
																func() any {
																	return alAnd(
																		alHas(alTail(rtShkPr), "rt_gc_entry"),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xaBeA64IrHasOpP(irReg, alSym("stp-pre"))))),
																				func() any {
																					return alAnd(
																						(!(alTruthy(xaBeA64IrHasOpP(irLeafOk, alSym("stp-pre"))))),
																						func() any {
																							return alAnd(
																								xaBeA64IrHasOpP(irLeafFr, alSym("stp-pre")),
																								func() any {
																									return alAnd(
																										(lfId2p == (xaCmodXcmid(cmod0) + 3)),
																										func() any {
																											return alAnd(
																												alOr(
																													xaBeA64IrHasOpP(irLeafOk, alSym("cbz")),
																													func() any {
																														return xaBeA64IrHasOpP(irLeafOk, alSym("cbnz"))
																													},
																												),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasOpP(irArith, alSym("csel")),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasOpP(irLeafOk, alSym("csel")),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasExactOpP(irLeafOk, []any{alSym("csel"), 0, 16, 31, "ne"}),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasOpP(irMem, alSym("ldr-x")),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasOpP(irMem, alSym("str-x")),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasOpP(irMem, alSym("cbz")),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasOpP(irMem, alSym("subs-i")),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasOpP(irMem, alSym("ldr-b")),
																																												func() any {
																																													return alAnd(
																																														xaBeA64IrHasOpP(irMem, alSym("str-b")),
																																														func() any {
																																															return alAnd(
																																																xaBeA64RtNogcP("rt_b_lt"),
																																																func() any {
																																																	return alAnd(
																																																		xaBeA64RtNogcP("rt_b_gt"),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeA64RtNogcP("rt_b_le"),
																																																				func() any {
																																																					return alAnd(
																																																						xaBeA64RtNogcP("rt_b_ge"),
																																																						func() any {
																																																							return alAnd(
																																																								xaBeA64RtNogcP("rt_b_num_eq"),
																																																								func() any {
																																																									return alAnd(
																																																										xaBeA64RtNogcP("rt_b_nth"),
																																																										func() any {
																																																											return alAnd(
																																																												xaBeA64RtNogcP("rt_f64_both"),
																																																												func() any {
																																																													return alAnd(
																																																														xaBeA64RtNogcP("rt_big_cmp_abs"),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64RtNogcP("rt_el_core"),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaBeA64RtNogcP("rt_ryu_ent_mv"),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaBeA64RtNogcP("rt_ffi_read_i64_fx"),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaBeA64RtNogcP("rt_ffi_read_leb128_to"),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaBeA64RtNogcP("rt_b_f64_vec_dot_u"),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaBeA64RtNogcP("rt_b_f64_vec_sum_u"),
																																																																										func() any {
																																																																											return ((!alTruthy(xaBeA64RtNogcP("rt_fbip_f64_vec_axpy_u"))) &&
																																																																												(!alTruthy(xaBeA64RtNogcP("rt_b_int"))) &&
																																																																												(!alTruthy(xaBeA64RtNogcP("rt_b_f64_to_int"))) &&
																																																																												(!alTruthy(xaBeA64RtNogcP("rt_b_string_to_number"))) &&
																																																																												(!alTruthy(xaBeA64RtNogcP("rt_b_string_ref"))) &&
																																																																												(!alTruthy(xaBeA64RtNogcP("rt_b_elt"))))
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
	sbTrIr := xaBeA64TrampSbIr()
	return []any{irLeafOk, irLeafFr, irMem, lfId2p, r4Ok, r3Ok, sbTrIr}
}

// Runs bindings `peep-in` through `r5-irs` of `xa-be-a64-selftest` in order and returns the list (peep-out sd16-ir ovf-add-r addc-neg-r fma-ir r5-mod r5-irs) consumed by later checks.
// local
func xaBeA64SelftestR5Irs(cmod0 any, mfr any, rxVm any, rxLm any) any {
	peepIn := []any{
		[]any{alSym("lbl"), "fn"},
		[]any{alSym("mov-rr"), 0, 0},
		[]any{alSym("add-i"), 1, 1, 0},
		[]any{alSym("sub-i"), 2, 2, 0},
		[]any{alSym("b"), 10},
		[]any{alSym("lbl"), 10},
		[]any{alSym("stur-x"), 2, 29, -16},
		[]any{alSym("ldur-x"), 3, 29, -16},
		[]any{alSym("mov-rr"), 3, 2},
		[]any{alSym("mov-rr"), 2, 3},
		[]any{alSym("stur-x"), 4, 29, -24},
		[]any{alSym("ldur-x"), 4, 29, -24},
		[]any{alSym("stur-x"), 31, 29, -16},
		[]any{alSym("ldur-x"), 0, 29, -16},
		[]any{alSym("ret")},
	}
	peepOut := xaBeA64Peephole(peepIn)
	sd16Ir := reverse(
		nth(
			0,
			xaBeA64EmitStorex(
				[]any{
					[]any{alSym("imm-type"), "i64"},
					[]any{alSym("var"), "b"},
					[]any{alSym("var"), "i"},
					[]any{alSym("imm-i"), 8},
					[]any{alSym("imm-i"), 16},
					[]any{alSym("var"), "v"},
				},
				map[any]any{},
				rxLm,
				rxVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	ovfAddR := xaBeA64EmitAluOvfCore(
		alSym("add-ovf"),
		alCons(alSym("gpr"), 0),
		nil,
		nil,
		[]any{alSym("var"), "b"},
		[]any{alSym("imm-i"), 42},
		rxLm,
		rxVm,
		mfr,
		map[any]any{},
		[]any{nil, nil, cmod0},
	)
	addcNegR := xaBeA64EmitAluOvfCore(
		alSym("add-c"),
		alCons(alSym("gpr"), 0),
		nil,
		nil,
		[]any{alSym("var"), "b"},
		[]any{alSym("imm-i"), -1},
		rxLm,
		rxVm,
		mfr,
		map[any]any{},
		[]any{nil, nil, cmod0},
	)
	fmaVm := alPut(alPut(alPut(alPut(map[any]any{}, "c", 3), "b", 2), "a", 1), "d", 0)
	fmaLm := alPut(alPut(alPut(alPut(map[any]any{}, 3, []any{alSym("raw-slot"), 0}), 2, "d2"), 1, "d1"), 0, "d0")
	fmaIr := reverse(
		nth(
			0,
			xaBeA64EmitFma(
				alCons(alSym("gpr"), -1),
				"f64",
				[]any{alSym("var"), "a"},
				[]any{alSym("var"), "b"},
				[]any{alSym("var"), "c"},
				fmaLm,
				fmaVm,
				mfr,
				map[any]any{},
				[]any{nil, nil, cmod0},
			),
		),
	)
	r5Src := "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))"
	r5Pr := xaAirParseStr(r5Src)
	r5Mod := func() any { if alTruthy(alHead(r5Pr)) { return alTail(r5Pr) }; return func() any { panic(alCat("r5 parse: ", alTail(r5Pr))) }() }()
	r5Fmap := alPut(alPut(alPut(alPut(alPut(map[any]any{}, "r5_trap_leaf", []any{"xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1}), "r5_f64str", []any{"xfn_r5_f64str", "xclo_r5_f64str", 1}), "r5_mcp_big", []any{"xfn_r5_mcp_big", "xclo_r5_mcp_big", 2}), "r5_mcp24", []any{"xfn_r5_mcp24", "xclo_r5_mcp24", 2}), "r5_tst", []any{"xfn_r5_tst", "xclo_r5_tst", 1})
	r5Cr := xaBeA64CompileModOpts(r5Mod, r5Fmap, cmod0, nil, true)
	_r5Chk := func() any { if alTruthy(xaAirErrP(r5Cr)) { return func() any { panic(alTail(r5Cr)) }() }; return nil }()
	r5Irs := nth(0, alTail(r5Cr))
	return []any{peepOut, sd16Ir, ovfAddR, addcNegR, fmaIr, r5Mod, r5Irs}
}

// Check segment of `xa-be-a64-selftest`: The packed writer leaves no zero padding between the code and data segments.
// Evaluates bindings `ir-r5-mcp` through `r5-ok` in order and returns `r5-ok`.
// local
func xaBeA64SelftestR5Ok(cmod0 any, erNojit any, sbTrIr any, irClo any, abiF64str any, bm0 any, immBm0 any, peepOut any, sd16Ir any, ovfAddR any, addcNegR any, fmaIr any, r5Mod any, r5Irs any, irR5Tst any) any {
	irR5Mcp := nth(1, r5Irs)
	irR5McpBig := nth(2, r5Irs)
	irR5F64 := nth(3, r5Irs)
	irR5Trap := nth(4, r5Irs)
	shkF64 := xaBeA64ShakeRtFns(r5Mod, xaAirRtFullMod("aarch64"), nil)
	r1Src := "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))"
	r1Pr := xaAirParseStr(r1Src)
	r1Mod := func() any { if alTruthy(alHead(r1Pr)) { return alTail(r1Pr) }; return func() any { panic(alCat("r1 parse: ", alTail(r1Pr))) }() }()
	r1Fmap := alPut(alPut(alPut(alPut(map[any]any{}, "r1_udiv32", []any{"xfn_r1_udiv32", "xclo_r1_udiv32", 2}), "r1_urem16", []any{"xfn_r1_urem16", "xclo_r1_urem16", 2}), "r1_udiv8", []any{"xfn_r1_udiv8", "xclo_r1_udiv8", 2}), "r1_cret", []any{"xfn_r1_cret", "xclo_r1_cret", 2})
	r1Cr := xaBeA64CompileModOpts(r1Mod, r1Fmap, cmod0, nil, true)
	_r1Chk := func() any { if alTruthy(xaAirErrP(r1Cr)) { return func() any { panic(alTail(r1Cr)) }() }; return nil }()
	r1Irs := nth(0, alTail(r1Cr))
	irR1Cr := nth(0, r1Irs)
	irR1U8 := nth(1, r1Irs)
	irR1R16 := nth(2, r1Irs)
	irR1U32 := nth(3, r1Irs)
	r1AuwIdx := xaBeA64IrIndexExact(irR1Cr, []any{alSym("bl"), "rt_arena_unwind_to"}, 0)
	r1MvcIdx := xaBeA64IrIndexExact(irR1Cr, []any{alSym("str-x"), 16, 28, 216}, 0)
	r1MvmIdx := xaBeA64IrIndexExact(irR1Cr, []any{alSym("str-x"), 16, 28, 224}, 0)
	wbOnlyPr := xaAirParseStr("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))")
	wbOnlyMod := func() any { if alTruthy(alHead(wbOnlyPr)) { return alTail(wbOnlyPr) }; return func() any { panic(alCat("wb parse: ", alTail(wbOnlyPr))) }() }()
	wbOnlyRefs := xaBeA64ShakeScanModFns(xaAirModFuncs(wbOnlyMod), nil)
	r1Ok := alAnd(
		(r1AuwIdx >= 0),
		func() any {
			return alAnd(
				(r1AuwIdx < r1MvcIdx),
				func() any {
					return alAnd(
						(r1AuwIdx < r1MvmIdx),
						func() any {
							return alAnd(
								xaBeA64InListP("rt_rem_slot", wbOnlyRefs),
								func() any {
									return ((xaBeA64IrIndexOp(irR1U8, alSym("udiv"), 0) >= 0) &&
										(xaBeA64IrIndexOp(irR1U8, alSym("udiv"), 0) < xaBeA64IrIndexOp(irR1U8, alSym("sbfm"), 0)) &&
										(xaBeA64IrIndexOp(irR1R16, alSym("msub"), 0) >= 0) &&
										(xaBeA64IrIndexOp(irR1R16, alSym("msub"), 0) < xaBeA64IrIndexOp(irR1R16, alSym("sbfm"), 0)) &&
										(xaBeA64IrIndexOp(irR1U32, alSym("udiv"), 0) >= 0) &&
										(xaBeA64IrIndexOp(irR1U32, alSym("udiv"), 0) < xaBeA64IrIndexOp(irR1U32, alSym("sbfm"), 0)))
								},
							)
						},
					)
				},
			)
		},
	)
	btblA64 := xaBeA64X86dataToA64Loop(
		[]any{[]any{0, "xa_exports_table"}, []any{46, 0}, []any{46, 1112817986}, []any{46, 0}},
		nil,
	)
	pkSst := xaBeA64StreamAddFnIr(
		[]any{
			[]any{alSym("lbl"), "_start"},
			[]any{alSym("lbl"), 1},
			[]any{alSym("adr-lbl"), 0, "msg"},
			[]any{alSym("cbz"), 0, 1},
			[]any{alSym("bcond"), "eq", "ext_miss"},
			[]any{alSym("movz"), 8, 93, 0},
			[]any{alSym("svc"), 0},
		},
		0,
		xaBeA64StreamNew(0, nil),
	)
	pkCh0 := xaBeA64StreamFinishChunk(pkSst)
	pkCh1 := xaBeA64StreamFinishChunk(
		xaBeA64StreamAddFnIr(
			[]any{[]any{alSym("lbl"), "ext_miss"}, []any{alSym("ret")}},
			0,
			xaBeA64StreamNew(0, nil),
		),
	)
	pkElf := xaBeA64ParMergePacked(
		[]any{pkCh0, pkCh1},
		[]any{[]any{alSym("lbl"), "msg"}, []any{alSym("bytes"), "ok"}, []any{alSym("zeros"), 6}},
		0,
	)
	r5Ok := alAnd(
		xaBeA64PackedFarUnconditionalSelftest(),
		func() any {
			return alAnd(
				xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("ldur-x"), 0, 29, -240}),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("bl"), "rt_arena_unwind_to_depth"}),
						func() any {
							return alAnd(
								(!(alTruthy(xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("bl"), "rt_arena_unwind_to"})))),
								func() any {
									return alAnd(
										xaBeA64InListP("rt_arena_unwind_to_depth", erNojit),
										func() any {
											return alAnd(
												xaBeA64IrHasExactOpP(irClo, []any{alSym("blr"), 16}),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(irClo, []any{alSym("bl"), "rt_call_clo"}),
														func() any {
															return alAnd(
																alEqual(nth(1, abiF64str), 1),
																func() any {
																	return alAnd(
																		(nth(2, abiF64str) == nil),
																		func() any {
																			return alAnd(
																				alEqual(nth(3, abiF64str), true),
																				func() any {
																					return alAnd(
																						(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_f64_to_str_raw") == nil)),
																						func() any {
																							return alAnd(
																								(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_ryu_format") == nil)),
																								func() any {
																									return alAnd(
																										alEqual(xaBeA64InstWord([]any{alSym("madd"), 0, 1, 2, 3}, 0, map[any]any{}), 2600602656),
																										func() any {
																											return alAnd(
																												(!(bm0 == nil)),
																												func() any {
																													return alAnd(
																														(nth(0, bm0) == 0),
																														func() any {
																															return alAnd(
																																(xaListLen(immBm0) == 1),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasOpP(immBm0, alSym("orr-bm0")),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasExactOpP(peepOut, []any{alSym("mov-rr"), 3, 2}),
																																				func() any {
																																					return alAnd(
																																						(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("mov-rr"), 0, 0})))),
																																						func() any {
																																							return alAnd(
																																								(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("mov-rr"), 2, 3})))),
																																								func() any {
																																									return alAnd(
																																										(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("add-i"), 1, 1, 0})))),
																																										func() any {
																																											return alAnd(
																																												(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("b"), 10})))),
																																												func() any {
																																													return alAnd(
																																														(!(alTruthy(xaBeA64IrHasExactOpP(peepOut, []any{alSym("ldur-x"), 4, 29, -24})))),
																																														func() any {
																																															return alAnd(
																																																xaBeA64IrHasExactOpP(peepOut, []any{alSym("stur-x"), 31, 29, -16}),
																																																func() any {
																																																	return alAnd(
																																																		xaBeA64IrHasExactOpP(peepOut, []any{alSym("ldur-x"), 0, 29, -16}),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeA64IrHasExactOpP(sd16Ir, []any{alSym("add-i"), 16, 0, 16}),
																																																				func() any {
																																																					return alAnd(
																																																						xaBeA64IrHasExactOpP(sd16Ir, []any{alSym("str-rx"), 2, 16, 1, 1}),
																																																						func() any {
																																																							return alAnd(
																																																								xaBeA64IrHasOpP(reverse(nth(0, alTail(ovfAddR))), alSym("adds-i")),
																																																								func() any {
																																																									return alAnd(
																																																										(!(alTruthy(xaBeA64IrHasOpP(reverse(nth(0, alTail(addcNegR))), alSym("subs-i"))))),
																																																										func() any {
																																																											return alAnd(
																																																												(!(alTruthy(xaBeA64IrHasOpP(fmaIr, alSym("stur-d"))))),
																																																												func() any {
																																																													return alAnd(
																																																														xaBeA64IrHasExactOpP(fmaIr, []any{alSym("fmadd-d"), 30, 1, 2, 30}),
																																																														func() any {
																																																															return alAnd(
																																																																xaBeA64IrHasOpP(irR5Tst, alSym("tst-bm")),
																																																																func() any {
																																																																	return alAnd(
																																																																		(!(alTruthy(xaBeA64IrHasOpP(irR5Tst, alSym("and-bm"))))),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaBeA64IrHasOpP(irR5Mcp, alSym("ldp-off")),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaBeA64IrHasOpP(irR5Mcp, alSym("stp-off")),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaBeA64IrHasOpP(irR5Mcp, alSym("ldr-x")),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaBeA64IrHasOpP(irR5Mcp, alSym("str-x")),
																																																																										func() any {
																																																																											return alAnd(
																																																																												(!(alTruthy(xaBeA64IrHasOpP(irR5Mcp, alSym("cmp-i"))))),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaBeA64IrHasOpP(irR5McpBig, alSym("cmp-i")),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaBeA64IrHasExactOpP(irR5F64, []any{alSym("bl"), "rt_f64_to_str_raw"}),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("stp-pre"), 29, 30, 31, -2}),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("mov-rr"), 29, 31}),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("bl"), "rt_err_i64_val"}),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								xaBeA64IrHasExactOpP(irR5Trap, []any{alSym("brk"), 0}),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_print_backtrace") == nil)),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_any") == nil)),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														(!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_tbl") == nil)),
																																																																																														func() any {
																																																																																															return alAnd(
																																																																																																alEqual(nth(2, btblA64), []any{alSym("u64"), 1112817986}),
																																																																																																func() any {
																																																																																																	return alAnd(
																																																																																																		(alHead(pkElf) > 176),
																																																																																																		func() any {
																																																																																																			return alAnd((alHead(pkElf) < 65536), func() any { return r1Ok })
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
	return r5Ok
}

// Check segment of `xa-be-a64-selftest`: Adversarial audit regressions (bjoin live-edge fusion, cmp-i 0 flag lookahead)
// Evaluates bindings `bj-pr` through `adv-ok` in order and returns the list (r15-ok adv-ok) consumed by later checks.
// local
func xaBeA64SelftestAdversarialAuditRegressionsBjoin(cmod0 any, sbTrIr any) any {
	bjPr := xaAirParseStr("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))")
	bjMod := func() any { if alTruthy(alHead(bjPr)) { return alTail(bjPr) }; return func() any { panic(alCat("a64 bj parse: ", alTail(bjPr))) }() }()
	bjFmap := alPut(map[any]any{}, "bj_bug", []any{"xfn_bj_bug", "xclo_bj_bug", 2})
	bjCr := xaBeA64CompileModOpts(bjMod, bjFmap, cmod0, nil, true)
	bjIr := func() any { if alTruthy(xaAirErrP(bjCr)) { return nil }; return nth(0, nth(0, alTail(bjCr))) }()
	flPeep := xaBeA64Peephole(
		[]any{
			[]any{alSym("cmp-i"), 0, 0},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("mov-rr"), 2, 3},
			[]any{alSym("csel"), 2, 1, 0, "eq"},
			[]any{alSym("lbl"), 10},
		},
	)
	bigfPr := xaAirParseStr("(air-module bigf_mod (attrs privileged)\n                       (func bigf_alloca ((x i64)) -> (i64)\n                         (attrs (effects read write) (caps))\n                         (block entry ((x i64))\n                           (= (buf ptr) (l.alloca (i 8192)))\n                           (l.store (type i64) buf (i 0) x)\n                           (= (v i64) (l.load (type i64) buf (i 0)))\n                           (ret v))))")
	bigfMod := func() any { if alTruthy(alHead(bigfPr)) { return alTail(bigfPr) }; return func() any { panic(alCat("a64 bigf parse: ", alTail(bigfPr))) }() }()
	bigfFmap := alPut(map[any]any{}, "bigf_alloca", []any{"xfn_bigf_alloca", "xclo_bigf_alloca", 1})
	bigfCr := xaBeA64CompileModOpts(bigfMod, bigfFmap, cmod0, nil, true)
	bigfIr := func() any { if alTruthy(xaAirErrP(bigfCr)) { return nil }; return nth(0, nth(0, alTail(bigfCr))) }()
	tryTrIr := xaBeA64TrampTryIr()
	badSgFast := xaBeA64CheckIrFull(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("ldr-x"), 16, 28, 504},
			[]any{alSym("cmp-sp"), 31, 16},
			[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
			[]any{alSym("ret")},
		},
		nil,
		0,
		nil,
		8208,
	)
	badSgSmall := xaBeA64CheckIrFull(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("ldr-x"), 16, 28, 504},
			[]any{alSym("cbz"), 16, ".Lsg_0"},
			[]any{alSym("movz"), 17, 4112, 0},
			[]any{alSym("adds-r"), 16, 16, 17},
			[]any{alSym("bcond"), "cs", "rt_sb_stack_err"},
			[]any{alSym("cmp-sp"), 31, 16},
			[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
			[]any{alSym("lbl"), ".Lsg_0"},
			[]any{alSym("ret")},
		},
		nil,
		0,
		nil,
		8208,
	)
	badSgSkip := xaBeA64CheckIrFull(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("ldr-x"), 16, 28, 504},
			[]any{alSym("cbz"), 16, ".Lwrong"},
			[]any{alSym("movz"), 17, 8208, 0},
			[]any{alSym("adds-r"), 16, 16, 17},
			[]any{alSym("bcond"), "cs", "rt_sb_stack_err"},
			[]any{alSym("cmp-sp"), 31, 16},
			[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
			[]any{alSym("lbl"), ".Lsg_0"},
			[]any{alSym("ret")},
		},
		nil,
		0,
		nil,
		8208,
	)
	okSgBig := xaBeA64CheckIrFull(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("ldr-x"), 16, 28, 504},
			[]any{alSym("cbz"), 16, ".Lsg_0"},
			[]any{alSym("movz"), 17, 8208, 0},
			[]any{alSym("adds-r"), 16, 16, 17},
			[]any{alSym("bcond"), "cs", "rt_sb_stack_err"},
			[]any{alSym("cmp-sp"), 31, 16},
			[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
			[]any{alSym("lbl"), ".Lsg_0"},
			[]any{alSym("ret")},
		},
		nil,
		0,
		nil,
		8208,
	)
	r15Ok := alAnd(
		xaBeA64PadReloadsRootsP(tryTrIr, "rt_try_catch"),
		func() any {
			return alAnd(
				xaBeA64PadReloadsRootsP(sbTrIr, "rt_sb_catch_a64"),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("add-i12"), 10, 28, 16}),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("add-i"), 10, 10, 1088}),
								func() any {
									return alAnd(
										xaBeA64IrHasExactOpP(sbTrIr, []any{alSym("add-i12"), 11, 28, 17}),
										func() any {
											return alAnd(
												(!alTruthy(xaAirErrP(bigfCr))),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(bigfIr, []any{alSym("adds-r"), 16, 16, 17}),
														func() any {
															return alAnd(
																xaBeA64IrHasExactOpP(bigfIr, []any{alSym("bcond"), "cs", "rt_sb_stack_err"}),
																func() any {
																	return alAnd(
																		xaBeA64IrHasExactOpP(bigfIr, []any{alSym("cmp-sp"), 31, 16}),
																		func() any {
																			return alAnd(
																				xaBeA64IrHasExactOpP(bigfIr, []any{alSym("bcond"), "ls", "rt_sb_stack_err"}),
																				func() any {
																					return alAnd(
																						(alHead(badSgFast) == nil),
																						func() any {
																							return alAnd(
																								(alHead(badSgSmall) == nil),
																								func() any {
																									return alAnd((alHead(badSgSkip) == nil), func() any { return alHead(okSgBig) })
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
	advOk := alAnd(
		(!alTruthy(xaAirErrP(bjCr))),
		func() any {
			return alAnd(
				xaBeA64IrHasOpP(bjIr, alSym("cset")),
				func() any {
					return alAnd(xaBeA64IrHasExactOpP(flPeep, []any{alSym("cmp-i"), 0, 0}), func() any { return r15Ok })
				},
			)
		},
	)
	return []any{r15Ok, advOk}
}

// Counts of the 64-bit rotates `(ror-i64 rd rn k)` in an AArch64 IR list, in order.
// local
func xaBeA64StRor64Cnts(ir any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else if (pairp(alHead(ir)) && alEq(alHead(alHead(ir)), alSym("ror-i64"))) {
		return xaBeA64StRor64Cnts(alTail(ir), alCons(nth(3, alHead(ir)), acc))
	} else {
		return xaBeA64StRor64Cnts(alTail(ir), acc)
	}
}

// The rotate idiom of `xa-be-x64-rot-selftest-src` lowers to one `ror xd, xn, #(64-k)` (EXTR, full and fast RA)
// and the near misses (BigInt shift counts included, Neon 98cef53d MEDIUM-1) get none; the EXTR words match GNU
// objdump and clang for sample registers and counts.
func xaBeA64RotateSelftest() any {
	pr := xaAirParseStr(xaBeX64RotSelftestSrc())
	full := func() any { if alTruthy(alHead(pr)) { return xaBeA64CompileModOpts(alTail(pr), map[any]any{}, xaCmodNew(), nil, true) }; return xaAirErr("rot parse") }()
	fast := func() any { if alTruthy(alHead(pr)) { return xaBeA64CompileModOpts(alTail(pr), map[any]any{}, xaCmodNew(), true, true) }; return xaAirErr("rot parse") }()
	fi := func() any { if alTruthy(xaAirErrP(full)) { return nil }; return nth(0, alTail(full)) }()
	ai := func() any { if alTruthy(xaAirErrP(fast)) { return nil }; return nth(0, alTail(fast)) }()
	if ((!alTruthy(xaAirErrP(full))) &&
		(!alTruthy(xaAirErrP(fast))) &&
		alEqual(xaBeA64StRor64Cnts(nth(0, fi), nil), []any{33}) &&
		alEqual(xaBeA64StRor64Cnts(nth(1, fi), nil), []any{1}) &&
		alEqual(xaBeA64StRor64Cnts(nth(2, fi), nil), []any{57}) &&
		alEqual(xaBeA64StRor64Cnts(nth(0, ai), nil), []any{33}) &&
		alEqual(xaBeA64StRor64Cnts(nth(2, ai), nil), []any{57}) &&
		(xaBeA64StRor64Cnts(nth(3, fi), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(4, fi), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(5, fi), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(6, fi), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(7, fi), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(8, fi), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(9, fi), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(8, ai), nil) == nil) &&
		(xaBeA64StRor64Cnts(nth(9, ai), nil) == nil) &&
		(xaBeA64InstWord([]any{alSym("ror-i64"), 0, 1, 33}, 0, nil) == 2478933024) &&
		(xaBeA64InstWord([]any{alSym("ror-i64"), 28, 28, 1}, 0, nil) == 2480670620) &&
		(xaBeA64InstWord([]any{alSym("ror-i64"), 5, 30, 63}, 0, nil) == 2480865221) &&
		(xaBeA64InstWord([]any{alSym("ror-i64"), 17, 16, 32}, 0, nil) == 2479915537)) {
		return true
	} else {
		panic("a64 selftest: 64-bit rotate idiom (ror/EXTR) regression")
	}
}

// Count non-x29/non-x28 64-bit loads (`ldr-x`/`ldur-x`) or stores (`str-x`/`stur-x`) in an AArch64 IR list.
// local
func xaBeA64StNonfpMemCnt(ir any, storeP any, n any) any {
	if (ir == nil) {
		return n
	} else {
		ins := alHead(ir)
		op := alHead(ins)
		rn := func() any { if (pairp(alTail(ins)) && pairp(alTail(alTail(ins)))) { return nth(2, ins) }; return -1 }()
		hit := alAnd(
			func() any { if alTruthy(storeP) { return (alEq(op, alSym("str-x")) || alEq(op, alSym("stur-x"))) }; return (alEq(op, alSym("ldr-x")) || alEq(op, alSym("ldur-x"))) }(),
			func() any {
				return ((!(alEqual(rn, 29))) && (!(alEqual(rn, 28))))
			},
		)
		return xaBeA64StNonfpMemCnt(
			alTail(ir),
			storeP,
			func() any { if alTruthy(hit) { return alWrap((n + 1)) }; return n }(),
		)
	}
}

// Verify AArch64 lowering, non-pairing volatile guard, and barrier encodings for MMIO ops and hardware I/O fences.
func xaBeA64MmioSelftest() any {
	pr := xaAirParseStr(xaBeX64MmioSelftestSrc())
	full := func() any { if alTruthy(alHead(pr)) { return xaBeA64CompileModOpts(alTail(pr), map[any]any{}, xaCmodNew(), nil, true) }; return xaAirErr("mmio parse") }()
	fast := func() any { if alTruthy(alHead(pr)) { return xaBeA64CompileModOpts(alTail(pr), map[any]any{}, xaCmodNew(), true, true) }; return xaAirErr("mmio parse") }()
	fi := func() any { if alTruthy(xaAirErrP(full)) { return nil }; return nth(0, alTail(full)) }()
	ai := func() any { if alTruthy(xaAirErrP(fast)) { return nil }; return nth(0, alTail(fast)) }()
	rw32 := func() any { if (fi == nil) { return nil }; return nth(0, fi) }()
	rw64 := func() any { if (fi == nil) { return nil }; return nth(1, fi) }()
	pair64 := func() any { if (fi == nil) { return nil }; return nth(2, fi) }()
	leg := func() any { if (fi == nil) { return nil }; return nth(3, fi) }()
	rw32F := func() any { if (ai == nil) { return nil }; return nth(0, ai) }()
	rw64F := func() any { if (ai == nil) { return nil }; return nth(1, ai) }()
	if ((!alTruthy(xaAirErrP(full))) &&
		(!alTruthy(xaAirErrP(fast))) &&
		(alTruthy(xaBeA64IrHasOpP(rw32, alSym("str-w"))) ||
			alTruthy(xaBeA64IrHasOpP(rw32, alSym("stur-w")))) &&
		(alTruthy(xaBeA64IrHasOpP(rw32, alSym("ldr-w"))) ||
			alTruthy(xaBeA64IrHasOpP(rw32, alSym("ldur-w")))) &&
		alTruthy(xaBeA64IrHasOpP(rw32, alSym("dmb-osh"))) &&
		alTruthy(xaBeA64IrHasOpP(rw32, alSym("dmb-oshld"))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw32, alSym("dmb-ish"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw32, alSym("dmb-ishld"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw32, alSym("dsb-sy"))))) &&
		alTruthy(xaBeA64IrHasOpP(rw32F, alSym("dmb-osh"))) &&
		alTruthy(xaBeA64IrHasOpP(rw32F, alSym("dmb-oshld"))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw32F, alSym("dmb-ish"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw32F, alSym("dmb-ishld"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw32F, alSym("dsb-sy"))))) &&
		alTruthy(xaBeA64IrHasOpP(rw64, alSym("dsb-sy"))) &&
		alTruthy(xaBeA64IrHasOpP(rw64F, alSym("dsb-sy"))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw64, alSym("dmb-osh"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw64, alSym("dmb-oshld"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw64, alSym("dmb-ish"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw64, alSym("dmb-ishld"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(rw64, alSym("stp-off"))))) &&
		(xaBeA64StNonfpMemCnt(rw64, true, 0) == 2) &&
		(xaBeA64StNonfpMemCnt(rw64, nil, 0) == 2) &&
		(!(alTruthy(xaBeA64IrHasOpP(pair64, alSym("ldp-off"))))) &&
		(xaBeA64StNonfpMemCnt(pair64, nil, 0) == 2) &&
		alTruthy(xaBeA64IrHasOpP(leg, alSym("dmb-ish"))) &&
		(!(alTruthy(xaBeA64IrHasOpP(leg, alSym("dmb-osh"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(leg, alSym("dmb-oshld"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(leg, alSym("dmb-ishld"))))) &&
		(!(alTruthy(xaBeA64IrHasOpP(leg, alSym("dsb-sy"))))) &&
		alTruthy(xaBeA64RcsKnownOpP(alSym("dmb-oshld"))) &&
		alTruthy(xaBeA64RcsKnownOpP(alSym("dmb-osh"))) &&
		(xaBeA64ChkOneInst([]any{alSym("dmb-oshld")}, 0, nil) == nil) &&
		(xaBeA64ChkOneInst([]any{alSym("dmb-osh")}, 0, nil) == nil) &&
		(xaBeA64ChkOneInst([]any{alSym("dsb-sy")}, 0, nil) == nil) &&
		(xaBeA64InstWord([]any{alSym("dmb-oshld")}, 0, nil) == 3573756351) &&
		(xaBeA64InstWord([]any{alSym("dmb-osh")}, 0, nil) == 3573756863) &&
		(xaBeA64InstWord([]any{alSym("dmb-ishld")}, 0, nil) == 3573758399) &&
		(xaBeA64InstWord([]any{alSym("dmb-ish")}, 0, nil) == 3573758911) &&
		(xaBeA64InstWord([]any{alSym("dsb-sy")}, 0, nil) == 3573759903)) {
		return true
	} else {
		panic("a64 selftest: MMIO volatile load/store and hardware I/O fence regression")
	}
}

// AIR-L fixture of one function `nm` whose cold block holds the call instruction text `call` (defining `r`), with
// `x` and `y` live across it; `blk-attr` is the cold block's attribute text (`cold`, or `handler` for the negative).
func xaBeA64W13aFnSrc(nm any, call any, blkAttr any) any {
	return alCat("(func ", alCat(nm, alCat(" ((x val) (y val) (n i64)) -> (val) (attrs (effects read write alloc move hp trap div)) ", alCat("(block entry ((x val) (y val) (n i64)) (= (c b1) (l.eq n (i 0))) (br c slow fast)) ", alCat("(block slow () (attrs ", alCat(blkAttr, alCat(") ", alCat(call, alCat(" (jump j r)) ", alCat("(block fast () (jump j y)) ", "(block j ((p val)) (= (lp i64) (l.val.bits p)) (= (s i64) (l.add lp n)) (= (q val) (l.fix.word s)) (ret x)))"))))))))))
}

// Parsed AIR-L function of xa-be-a64-w13a-fn-src.
func xaBeA64W13aFn(nm any, call any, blkAttr any) any {
	return alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaBeA64W13aFnSrc(nm, call, blkAttr)))))
}

// MIR flags of the first instruction named `op` across the MIR blocks `blks` from block `i`, or -1.
func xaBeA64W13aOpFlags(blks any, i any, op any) any {
	if (i >= alLen(blks)) {
		return -1
	} else {
		r := xaBeA64W13aOpFlagsInsts(alVecRef(alVecRef(blks, i), 4), 0, op)
		if (r >= 0) {
			return r
		} else {
			return xaBeA64W13aOpFlags(blks, alWrap((i + 1)), op)
		}
	}
}

// MIR flags of the first instruction named `op` in minsts from `j`, or -1.
func xaBeA64W13aOpFlagsInsts(ms any, j any, op any) any {
	if (j >= alLen(ms)) {
		return -1
	} else if alEqual(alVecRef(alVecRef(ms, j), 0), op) {
		return alVecRef(alVecRef(ms, j), 4)
	} else {
		return xaBeA64W13aOpFlagsInsts(ms, alWrap((j + 1)), op)
	}
}

// MIR flags of the call `op` of fixture function `f` built with NHR callee map `nhr-m`.
func xaBeA64W13aCallFlags(f any, op any, nhrM any) any {
	mir := xaBeA64BuildMirWithScanNhr(f, xaAirRaTargetA64(), map[any]any{}, nhrM)
	return xaBeA64W13aOpFlags(alVecRef(nth(0, mir), 3), 0, op)
}

// True when the call `op` of `f` is (`want-p`) or is not a MIR cold safepoint (flag 256).
func xaBeA64W13aCspIsP(f any, op any, nhrM any, wantP any) any {
	fl := xaBeA64W13aCallFlags(f, op, nhrM)
	return alAnd(
		(fl >= 0),
		func() any {
			return func() any { if alTruthy(wantP) { return ((fl & 259) == 259) }; return ((fl & 256) == 0) }()
		},
	)
}

// MIR conversion checks: a safepoint `call.rt` / `call` in a cold block becomes a cold safepoint; a `nogc` runtime
// call, a `call.clo`, an NHR-demoted call, a hot-block call and any call of a function with a handler block stay
// ordinary. Returns nil or the first failing label.
func xaBeA64W13aMirChecks() any {
	rt := xaBeA64W13aFn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold")
	ng := xaBeA64W13aFn("f_ng", "(= (r val) (call.rt (sym rt_b_ge) x y))", "cold")
	cl := xaBeA64W13aFn("f_cl", "(= (r val) (call.clo y x))", "cold")
	us := xaBeA64W13aFn("f_us", "(= (r val) (call (sym g) x y))", "cold")
	hd := xaBeA64W13aFn("f_hd", "(= (r val) (call.rt (sym rt_add2) x y))", "handler")
	ht := xaBeA64W13aFn("f_ht", "(= (r val) (call.rt (sym rt_add2) x y))", "loop-header")
	if (!(alTruthy(xaBeA64W13aCspIsP(rt, "call.rt", nil, true)))) {
		return "cold call.rt is not a cold safepoint"
	} else if (!(alTruthy(xaBeA64W13aCspIsP(us, "call", nil, true)))) {
		return "cold call is not a cold safepoint"
	} else if (!(alTruthy(xaBeA64W13aCspIsP(ng, "call.rt", nil, nil)))) {
		return "nogc call.rt became a cold safepoint"
	} else if (!(alTruthy(xaBeA64W13aCspIsP(cl, "call.clo", nil, nil)))) {
		return "call.clo became a cold safepoint"
	} else if (!(alTruthy(xaBeA64W13aCspIsP(us, "call", alPut(map[any]any{}, "g", true), nil)))) {
		return "NHR-demoted call became a cold safepoint"
	} else if alTruthy(xaBeA64ColdCspOkP(hd)) {
		return "handler function admitted cold safepoints"
	} else if (!(alTruthy(xaBeA64W13aCspIsP(ht, "call.rt", nil, nil)))) {
		return "hot-block call became a cold safepoint"
	} else if (!(alTruthy(xaAirRaTgtColdCallsP(xaAirRaTargetA64())) &&
		alTruthy(xaAirRaTgtColdCallsP(xaAirRaTargetX64())) &&
		(!alTruthy(xaAirRaTgtColdCallsP(xaAirRaTargetX64Nhr()))))) {
		return "loop-exit cold-call target predicate"
	} else {
		return nil
	}
}

// Instruction list of the compiled fixture function `f` (checked; `fast-p` selects the O(N) allocator), or nil on a
// compile error.
func xaBeA64W13aCompile(f any, fastP any) any {
	r := xaBeA64CompileFnWithTgt(
		f,
		map[any]any{},
		map[any]any{},
		xaCmodNew(),
		fastP,
		true,
		xaAirRaTargetA64(),
	)
	if alTruthy(xaAirErrP(r)) {
		return nil
	} else {
		return nth(0, alTail(r))
	}
}

// Emission and evidence checks on the compiled `f_rt` fixture: the cold block saves every value live across the call,
// reloads it after the result capture and scrubs its GC slot, and the `csp-v1` evidence records the frame, every call
// and the site. Returns nil or the first failing label.
func xaBeA64W13aEmitChecks() any {
	fRt := xaBeA64W13aFn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold")
	ir := xaBeA64W13aCompile(fRt, nil)
	irFast := xaBeA64W13aCompile(fRt, true)
	v := func() any { if (ir == nil) { return []any{} }; return xaAirListToVec(ir) }()
	ev := func() any { if (ir == nil) { return "" }; return xaBeA64CspEvText(v) }()
	pr := xaStdParseLisp(ev)
	if (ir == nil) {
		return "f_rt fixture failed to compile"
	} else if (irFast == nil) {
		return "f_rt fixture failed to compile (and pass the post-RA check) with the O(N) allocator"
	} else if (stringFind(ev, "(site ", 0) < 0) {
		return alCat("no site record in the evidence: ", ev)
	} else if (stringFind(ev, "(call \"rt_add2\") 1)", 0) < 0) {
		return alCat("rt_add2 call record missing: ", ev)
	} else if (!(pairp(pr) && (xaListLen(alHead(pr)) >= 7))) {
		return alCat("evidence does not parse: ", ev)
	} else if (stringFind(xaBeA64MirDumpEv(nil, ir), " (ev 1 (csp-v1 ", 0) < 0) {
		return "dump evidence element shape"
	} else if (!(alEqual(xaBeA64MirDumpRoot(), "xa-air-a64-mir-dump-v2"))) {
		return "dump root is not -v2"
	} else if (stringFind(
		xaBeA64MirDumpHead("a64-alien-s", nil, nil),
		"(xa-air-a64-mir-dump-v2 \"a64-alien-s\" nil nil",
		0,
	) < 0) {
		return "Typed Alien-S dump head"
	} else if alTruthy(xaBeA64CspModeOkP(xaCmodNew(), true, nil)) {
		return "fast-RA / sandbox compile admitted cold safepoints"
	} else if alTruthy(xaBeA64CspModeOkP(
		xaCmodNew(),
		nil,
		xaSbPut("__acr_b_self", []any{"rt_acr_self", "rt_acr_clo_self", 0}, map[any]any{}),
	)) {
		return "ACR compile admitted cold safepoints"
	} else if (!(alTruthy(xaBeA64CspModeOkP(xaCmodNew(), nil, nil)))) {
		return "stock compile refused cold safepoints"
	} else {
		return nil
	}
}

// Evidence fixture: a counted frame (N = 3), a saved x1 around `bl rt_add2` with reload and scrub, and a noreturn trap.
func xaBeA64W13aEvFixture() any {
	return []any{
		[]any{alSym("lbl"), "f"},
		[]any{alSym("stp-pre"), 29, 30, 31, -2},
		[]any{alSym("mov-rr"), 29, 31},
		[]any{alSym("sub-i"), 31, 31, 32},
		[]any{alSym("movz"), 16, 3, 0},
		[]any{alSym("stp-off"), 19, 16, 29, -2},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stp-off"), 16, 16, 29, -4},
		[]any{alSym("cbz"), 0, 9},
		[]any{alSym("stur-x"), 1, 29, -32},
		[]any{alSym("mov-rr"), 0, 19},
		[]any{alSym("bl"), "rt_add2"},
		[]any{alSym("mov-rr"), 2, 0},
		[]any{alSym("ldur-x"), 1, 29, -32},
		[]any{alSym("movz"), 16, 7, 0},
		[]any{alSym("stur-x"), 16, 29, -32},
		[]any{alSym("mov-rr"), 0, 1},
		[]any{alSym("ldur-x"), 19, 29, -16},
		[]any{alSym("mov-rr"), 31, 29},
		[]any{alSym("ldp-post"), 29, 30, 31, 2},
		[]any{alSym("ret")},
		[]any{alSym("lbl"), 9},
		[]any{alSym("bl"), "rt_err_type"},
		[]any{alSym("brk"), 0},
	}
}

// Producer checks on the hand fixture: frame `(N . PEND)`, call origins and the recognized `val` site.
func xaBeA64W13aEvChecks() any {
	v := xaAirListToVec(xaBeA64W13aEvFixture())
	ev := xaBeA64CspEvText(v)
	want := alCat("(csp-v1 3 7 (imap) (def) (use) (calls (11 (call \"rt_add2\") 1) (22 (rt trap) 0))", " (site 11 (plan (\"x1\" val -32))))")
	if alEqual(ev, want) {
		return nil
	} else {
		return alCat("fixture evidence ", ev, " != ", want)
	}
}

// W13-A selftest: MIR conversion, emission, producer evidence and the AArch64 RA cold-safepoint group; t on success,
// else an error naming the first failing check.
func xaBeA64W13aCspSelftest() any {
	e1 := xaBeA64W13aMirChecks()
	if (!(e1 == nil)) {
		panic(alCat("w13a csp selftest (MIR): ", e1))
	} else {
		e2 := xaBeA64W13aEmitChecks()
		if (!(e2 == nil)) {
			panic(alCat("w13a csp selftest (emit): ", e2))
		} else {
			e3 := xaBeA64W13aEvChecks()
			if (!(e3 == nil)) {
				panic(alCat("w13a csp selftest (evidence): ", e3))
			} else {
				return true
			}
		}
	}
}

// Minimal dual-width `lv-avx2` AIR-L module (`f64` add map) for `xa-be-a64-w256-selftest`.
// local
func xaBeA64W256SelftestSrc() any {
	return alCat("(air-module a64_w256\n", "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n", "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n", "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n      (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n", "      (= (vr (vec f64 4)) (v.add va vb))\n      (v.store (type (vec f64 4)) d o4 vr)\n", "      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n", "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done i2)))\n", "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n      (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n", "      (= (vr2 (vec f64 2)) (v.add va2 vb2))\n      (v.store (type (vec f64 2)) d o2 vr2)\n", "      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n", "    (block done ((ix i64))\n      (ret d))))\n")
}

// Mismatched-exit `lv-avx2` fixture (vz exits to `done`, h2 exits to `done2`): must fail closed to 128-bit strip.
// local
func xaBeA64W256BadExitSrc() any {
	return alCat("(air-module a64_w256_bad\n", "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n", "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n", "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n", "      (v.store (type (vec f64 4)) d o4 va)\n      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n", "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done2 i2)))\n", "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n", "      (v.store (type (vec f64 2)) d o2 va2)\n      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n", "    (block done ((ix i64))\n      (ret d))\n", "    (block done2 ((iy i64))\n      (ret a))))\n")
}

// Preheader-chained `lv-avx2` fixture with intra-header `(len-of d2)` param fact and `v.div` f32 fixture.
// local
func xaBeA64W256LenofSrc() any {
	return alCat("(air-module a64_w256_lf\n", "  (func w256_lf ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx p4 p2))\n", "    (block p4 () (jump (h4 (i 0) d)))\n", "    (block h4 ((i4 i64 ((len-of d4))) (d4 val ((kind f64-vec)))) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11))) (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d4 o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump (h4 n4 d4)))\n", "    (block vz () (v.zeroupper) (jump (done i4)))\n", "    (block p2 () (jump (h2 (i 0) d)))\n", "    (block h2 ((i2 i64 ((len-of d2))) (d2 val ((kind f64-vec)))) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11))) (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d2 o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump (h2 n2 d2)))\n", "    (block done ((ix i64)) (ret d)))\n", "  (func f32_vdiv ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n", "    (attrs (effects read write) loop-opt)\n", "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n", "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11))) (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n", "      (= (vr (vec f32 4)) (v.div va vb)) (v.store (type (vec f32 4)) d (i 11) vr) (ret d))))\n")
}

// Self-test for AArch64 dual-128-bit NEON legalization (`xa-be-a64-neon-w256-fn`), `f32` quieting, and `ldp`/`stp q`.
func xaBeA64W256Selftest() any {
	fwd := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
		},
		nil,
		nil,
	)
	rev := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("ldr-rq"), 0, 20, 2, 0},
			[]any{alSym("ldr-rq"), 1, 20, 1, 0},
		},
		nil,
		nil,
	)
	dupLd := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 0, 20, 2, 0},
		},
		nil,
		nil,
	)
	dupSt := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("str-rq"), 0, 19, 1, 0},
			[]any{alSym("str-rq"), 0, 19, 2, 0},
		},
		nil,
		nil,
	)
	clob := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("add-i"), 1, 1, 8},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
		},
		nil,
		nil,
	)
	clobLdp := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("ldp-post"), 5, 6, 1, 16},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
		},
		nil,
		nil,
	)
	clobStp := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("stp-pre"), 5, 6, 1, -16},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
		},
		nil,
		nil,
	)
	vol := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
		},
		nil,
		true,
	)
	live16 := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("movz"), 16, 42, 0},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
			[]any{alSym("add-r"), 0, 0, 16},
			[]any{alSym("ret")},
		},
		nil,
		nil,
	)
	live16Br := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("movz"), 16, 42, 0},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
			[]any{alSym("b"), ".Luse16"},
			[]any{alSym("lbl"), ".Luse16"},
			[]any{alSym("add-r"), 0, 0, 16},
			[]any{alSym("ret")},
		},
		nil,
		nil,
	)
	dead16Ok := xaBeA64PeepPairLdstEx(
		[]any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("movz"), 16, 42, 0},
			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
			[]any{alSym("movz"), 16, 99, 0},
			[]any{alSym("add-r"), 0, 0, 16},
			[]any{alSym("ret")},
		},
		nil,
		nil,
	)
	pr := xaAirParseStr(xaBeA64W256SelftestSrc())
	fn0 := func() any { if alTruthy(alHead(pr)) { return alHead(xaAirModFuncs(alTail(pr))) }; return nil }()
	fn1 := func() any { if (fn0 == nil) { return nil }; return xaBeA64NeonW256Fn(fn0) }()
	bpr := xaAirParseStr(xaBeA64W256BadExitSrc())
	bfn0 := func() any { if alTruthy(alHead(bpr)) { return alHead(xaAirModFuncs(alTail(bpr))) }; return nil }()
	bfn1 := func() any { if (bfn0 == nil) { return nil }; return xaBeA64NeonW256Fn(bfn0) }()
	bStrip := func() any { if (bfn1 == nil) { return nil }; return alEqual(xaAirBlkName(alVecRef(xaAirFnBlocks(bfn1), 1)), "sel") }()
	bNoH4 := func() any { if (bfn1 == nil) { return nil }; return (alGet(xaAirFnBlkidx(bfn1), "h4") == nil) }()
	lpr := xaAirParseStr(xaBeA64W256LenofSrc())
	lf0 := func() any { if alTruthy(alHead(lpr)) { return nth(0, xaAirModFuncs(alTail(lpr))) }; return nil }()
	lf1 := func() any { if (lf0 == nil) { return nil }; return xaBeA64NeonW256Fn(lf0) }()
	lp2 := func() any {
		if (lf1 == nil) {
			return nil
		} else {
			pi := alGet(xaAirFnBlkidx(lf1), "p2")
			if numberp(pi) {
				return alVecRef(xaAirFnBlocks(lf1), pi)
			} else {
				return nil
			}
		}
	}()
	lfOk := ((!(lp2 == nil)) &&
		alEqual(xaAirVParamFacts(alHead(xaAirBlkParams(lp2))), []any{[]any{"len-of", xaAirVParamName(nth(1, xaAirBlkParams(lp2)))}}))
	dv0 := func() any { if alTruthy(alHead(lpr)) { return nth(1, xaAirModFuncs(alTail(lpr))) }; return nil }()
	dv1 := func() any { if (dv0 == nil) { return nil }; return xaBeA64NeonF32QuietFn(dv0) }()
	dvOk := ((!(dv1 == nil)) &&
		(alLen(xaAirBlkInsts(alVecRef(xaAirFnBlocks(dv1), 0))) > alLen(xaAirBlkInsts(alVecRef(xaAirFnBlocks(dv0), 0)))))
	cr := func() any { if (fn0 == nil) { return xaAirErr("parse") }; return xaBeA64CompileModOpts(alTail(pr), map[any]any{}, xaCmodNew(), nil, true) }()
	ir := func() any { if alTruthy(xaAirErrP(cr)) { return nil }; return alHead(nth(0, alTail(cr))) }()
	ok := alAnd(
		alEqual(fwd, []any{
			[]any{alSym("add-i"), 2, 1, 16},
			[]any{alSym("add-r"), 16, 20, 1},
			[]any{alSym("ldp-q-off"), 0, 1, 16, 0},
		}),
		func() any {
			return alAnd(
				alEqual(rev, []any{
					[]any{alSym("add-i"), 2, 1, 16},
					[]any{alSym("add-r"), 16, 20, 1},
					[]any{alSym("ldp-q-off"), 1, 0, 16, 0},
				}),
				func() any {
					return alAnd(
						alEqual(dupLd, []any{
							[]any{alSym("add-i"), 2, 1, 16},
							[]any{alSym("ldr-rq"), 0, 20, 1, 0},
							[]any{alSym("ldr-rq"), 0, 20, 2, 0},
						}),
						func() any {
							return alAnd(
								alEqual(dupSt, []any{
									[]any{alSym("add-i"), 2, 1, 16},
									[]any{alSym("add-r"), 16, 19, 1},
									[]any{alSym("stp-q-off"), 0, 0, 16, 0},
								}),
								func() any {
									return alAnd(
										alEqual(clob, []any{
											[]any{alSym("add-i"), 2, 1, 16},
											[]any{alSym("add-i"), 1, 1, 8},
											[]any{alSym("ldr-rq"), 0, 20, 1, 0},
											[]any{alSym("ldr-rq"), 1, 20, 2, 0},
										}),
										func() any {
											return alAnd(
												alEqual(clobLdp, []any{
													[]any{alSym("add-i"), 2, 1, 16},
													[]any{alSym("ldp-post"), 5, 6, 1, 16},
													[]any{alSym("ldr-rq"), 0, 20, 1, 0},
													[]any{alSym("ldr-rq"), 1, 20, 2, 0},
												}),
												func() any {
													return alAnd(
														alEqual(clobStp, []any{
															[]any{alSym("add-i"), 2, 1, 16},
															[]any{alSym("stp-pre"), 5, 6, 1, -16},
															[]any{alSym("ldr-rq"), 0, 20, 1, 0},
															[]any{alSym("ldr-rq"), 1, 20, 2, 0},
														}),
														func() any {
															return alAnd(
																alEqual(vol, []any{
																	[]any{alSym("add-i"), 2, 1, 16},
																	[]any{alSym("ldr-rq"), 0, 20, 1, 0},
																	[]any{alSym("ldr-rq"), 1, 20, 2, 0},
																}),
																func() any {
																	return alAnd(
																		alEqual(live16, []any{
																			[]any{alSym("add-i"), 2, 1, 16},
																			[]any{alSym("movz"), 16, 42, 0},
																			[]any{alSym("ldr-rq"), 0, 20, 1, 0},
																			[]any{alSym("ldr-rq"), 1, 20, 2, 0},
																			[]any{alSym("add-r"), 0, 0, 16},
																			[]any{alSym("ret")},
																		}),
																		func() any {
																			return alAnd(
																				alEqual(live16Br, []any{
																					[]any{alSym("add-i"), 2, 1, 16},
																					[]any{alSym("movz"), 16, 42, 0},
																					[]any{alSym("ldr-rq"), 0, 20, 1, 0},
																					[]any{alSym("ldr-rq"), 1, 20, 2, 0},
																					[]any{alSym("b"), ".Luse16"},
																					[]any{alSym("lbl"), ".Luse16"},
																					[]any{alSym("add-r"), 0, 0, 16},
																					[]any{alSym("ret")},
																				}),
																				func() any {
																					return alAnd(
																						alEqual(dead16Ok, []any{
																							[]any{alSym("add-i"), 2, 1, 16},
																							[]any{alSym("movz"), 16, 42, 0},
																							[]any{alSym("add-r"), 16, 20, 1},
																							[]any{alSym("ldp-q-off"), 0, 1, 16, 0},
																							[]any{alSym("movz"), 16, 99, 0},
																							[]any{alSym("add-r"), 0, 0, 16},
																							[]any{alSym("ret")},
																						}),
																						func() any {
																							return alAnd(
																								(!(fn1 == nil)),
																								func() any {
																									return alAnd(
																										(!alTruthy(xaAirOptLvAvx2P(fn1))),
																										func() any {
																											return alAnd(
																												(!(bfn1 == nil)),
																												func() any {
																													return alAnd(
																														(!alTruthy(xaAirOptLvAvx2P(bfn1))),
																														func() any {
																															return alAnd(
																																bStrip,
																																func() any {
																																	return alAnd(
																																		bNoH4,
																																		func() any {
																																			return alAnd(
																																				lfOk,
																																				func() any {
																																					return alAnd(
																																						dvOk,
																																						func() any {
																																							return alAnd(
																																								(!(ir == nil)),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasOpP(ir, alSym("ldp-q-off")),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasOpP(ir, alSym("stp-q-off")),
																																												func() any {
																																													return xaBeA64IrHasOpP(ir, alSym("v-fadd"))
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
		return true
	} else {
		panic(alCat("w256 selftest: ", formatSexp(
	[]any{
		alSym("pr"),
		alHead(pr),
		alSym("fn1"),
		(!(fn1 == nil)),
		alSym("avx2"),
		func() any { if alTruthy(fn1) { return xaAirOptLvAvx2P(fn1) }; return alSym("no") }(),
		alSym("bpr"),
		alHead(bpr),
		alSym("b-no-h4"),
		bNoH4,
		alSym("lf-ok"),
		lfOk,
		alSym("dv-ok"),
		dvOk,
		alSym("clob-ldp"),
		clobLdp,
		alSym("clob-stp"),
		clobStp,
		alSym("cr"),
		func() any { if alTruthy(xaAirErrP(cr)) { return cr }; return alSym("ok") }(),
		alSym("ldp"),
		func() any { if alTruthy(ir) { return xaBeA64IrHasOpP(ir, alSym("ldp-q-off")) }; return nil }(),
		alSym("stp"),
		func() any { if alTruthy(ir) { return xaBeA64IrHasOpP(ir, alSym("stp-q-off")) }; return nil }(),
		alSym("fadd"),
		func() any { if alTruthy(ir) { return xaBeA64IrHasOpP(ir, alSym("v-fadd")) }; return nil }(),
	},
)))
	}
}

// Self-test for branchless boolean/select compaction, tail-diamond hoisting, suffix-aware epilogue merging,
// dual-imm/x17 store pairing, 1-bit compare merging, narrow-load mask unscaling, and multi-array idx11 sharing.
func xaBeA64ScalarDensSelftest() any {
	csetOrr := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f1"},
			[]any{alSym("cmp-i"), 0, 1},
			[]any{alSym("cset"), 23, "eq"},
			[]any{alSym("adds-r"), 2, 0, 1},
			[]any{alSym("cset"), 9, "vs"},
			[]any{alSym("orr-r"), 23, 23, 9},
			[]any{alSym("mov-rr"), 0, 23},
			[]any{alSym("ret")},
		},
	)
	csetAndNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f2"},
			[]any{alSym("cmp-i"), 0, 1},
			[]any{alSym("cset"), 9, "eq"},
			[]any{alSym("and-r"), 1, 1, 9},
			[]any{alSym("mov-rr"), 0, 1},
			[]any{alSym("ret")},
		},
	)
	csetTst := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f3"},
			[]any{alSym("cmp-i"), 0, 1},
			[]any{alSym("cset"), 4, "eq"},
			[]any{alSym("cmp-i"), 2, 3},
			[]any{alSym("cset"), 9, "lt"},
			[]any{alSym("tst-r"), 4, 9},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	csetSink := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f4"},
			[]any{alSym("cmp-r"), 2, 3},
			[]any{alSym("cset"), 9, "cc"},
			[]any{alSym("ubfm"), 2, 2, 61, 60},
			[]any{alSym("cbnz"), 9, 10},
			[]any{alSym("bl"), "rt_prim_oob"},
			[]any{alSym("brk"), 0},
			[]any{alSym("lbl"), 10},
			[]any{alSym("mov-rr"), 0, 2},
			[]any{alSym("ret")},
		},
	)
	cmp1b := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f5"},
			[]any{alSym("cmp-i"), 0, 65},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("cmp-i"), 0, 97},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
		},
	)
	cmp1bNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f6"},
			[]any{alSym("cmp-i"), 0, 65},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("cmp-i"), 0, 68},
			[]any{alSym("bcond"), "eq", 10},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
		},
	)
	td := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f7"},
			[]any{alSym("cbz"), 0, 10},
			[]any{alSym("mov-rr"), 1, 2},
			[]any{alSym("b"), 11},
			[]any{alSym("lbl"), 10},
			[]any{alSym("neg-r"), 2, 2},
			[]any{alSym("mov-rr"), 1, 2},
			[]any{alSym("lbl"), 11},
			[]any{alSym("mov-rr"), 0, 1},
			[]any{alSym("ret")},
		},
	)
	epiMix := xaBeA64PeepPairLdst(
		[]any{
			[]any{alSym("lbl"), "xfn_em"},
			[]any{alSym("cbz"), 0, 10},
			[]any{alSym("str-x"), 31, 28, 224},
			[]any{alSym("mov-rr"), 31, 29},
			[]any{alSym("ldp-post"), 29, 30, 31, 2},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 7, 0},
			[]any{alSym("mov-rr"), 31, 29},
			[]any{alSym("ldp-post"), 29, 30, 31, 2},
			[]any{alSym("ret")},
		},
		nil,
	)
	st2Ok := xaBeA64PeepPairLdst(
		[]any{
			[]any{alSym("lbl"), "f8"},
			[]any{alSym("movz"), 16, 1, 0},
			[]any{alSym("stur-x"), 16, 0, 0},
			[]any{alSym("movz"), 16, 2, 0},
			[]any{alSym("stur-x"), 16, 0, 8},
			[]any{alSym("movz"), 17, 0, 0},
			[]any{alSym("ret")},
		},
		nil,
	)
	st2TcNeg := xaBeA64PeepPairLdst(
		[]any{
			[]any{alSym("lbl"), "f9"},
			[]any{alSym("movz"), 16, 1, 0},
			[]any{alSym("str-x"), 16, 28, 216},
			[]any{alSym("movz"), 16, 2, 0},
			[]any{alSym("str-x"), 16, 28, 224},
			[]any{alSym("movz"), 17, 0, 0},
			[]any{alSym("ret")},
		},
		nil,
	)
	idx11 := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f10"},
			[]any{alSym("add-i"), 16, 20, 11},
			[]any{alSym("ldr-rd"), 0, 16, 0, 0},
			[]any{alSym("add-i"), 16, 21, 11},
			[]any{alSym("ldr-rd"), 1, 16, 0, 0},
			[]any{alSym("fadd-d"), 0, 0, 1},
			[]any{alSym("add-i"), 16, 22, 11},
			[]any{alSym("str-rd"), 0, 16, 0, 0},
			[]any{alSym("movz"), 16, 0, 0},
			[]any{alSym("ret")},
		},
	)
	unscBm := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f11"},
			[]any{alSym("ldr-rb"), 9, 2, 3, 0},
			[]any{alSym("ubfm"), 9, 9, 61, 60},
			[]any{alSym("and-bm"), 9, 9, 55, 1},
			[]any{alSym("cmp-i"), 9, 1024},
			[]any{alSym("bcond"), "ne", 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
		},
	)
	unscB63Neg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f11b"},
			[]any{alSym("ldrsw-x"), 9, 2, 0},
			[]any{alSym("ubfm"), 9, 9, 61, 60},
			[]any{alSym("tst-bm"), 9, 1, 0},
			[]any{alSym("bcond"), "mi", 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
		},
	)
	mul3 := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f12"},
			[]any{alSym("ubfm"), 9, 0, 62, 61},
			[]any{alSym("sub-r"), 9, 9, 0},
			[]any{alSym("mov-rr"), 0, 9},
			[]any{alSym("movz"), 9, 0, 0},
			[]any{alSym("ret")},
		},
	)
	csId := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f13"},
			[]any{alSym("csel"), 0, 2, 2, "eq"},
			[]any{alSym("orr-r"), 0, 0, 0},
			[]any{alSym("ret")},
		},
	)
	movkNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f14"},
			[]any{alSym("movz"), 13, 1, 0},
			[]any{alSym("movk"), 13, 1, 1},
			[]any{alSym("cmp-i"), 1, 2},
			[]any{alSym("cset"), 14, "lt"},
			[]any{alSym("and-r"), 9, 13, 14},
			[]any{alSym("mov-rr"), 0, 9},
			[]any{alSym("ret")},
		},
	)
	unkNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f15"},
			[]any{alSym("movz"), 13, 1, 0},
			[]any{alSym("crc32cx"), 13, 13, 1},
			[]any{alSym("cmp-i"), 1, 2},
			[]any{alSym("cset"), 14, "lt"},
			[]any{alSym("and-r"), 9, 13, 14},
			[]any{alSym("mov-rr"), 0, 9},
			[]any{alSym("ret")},
		},
	)
	msrNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f16"},
			[]any{alSym("cmp-r"), 2, 3},
			[]any{alSym("cset"), 9, "cc"},
			[]any{alSym("msr-sysreg"), 2, 0},
			[]any{alSym("cbnz"), 9, 10},
			[]any{alSym("bl"), "rt_prim_oob"},
			[]any{alSym("brk"), 0},
			[]any{alSym("lbl"), 10},
			[]any{alSym("mov-rr"), 0, 2},
			[]any{alSym("ret")},
		},
	)
	x30SinkNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f17"},
			[]any{alSym("and-bm"), 9, 30, 0, 0},
			[]any{alSym("mov-rr"), 30, 0},
			[]any{alSym("cbnz"), 9, 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	x29SinkNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f18"},
			[]any{alSym("and-bm"), 9, 29, 0, 0},
			[]any{alSym("ldp-post"), 29, 30, 31, 2},
			[]any{alSym("cbnz"), 9, 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	stppreB1Neg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f19"},
			[]any{alSym("movz"), 1, 1, 0},
			[]any{alSym("stp-pre"), 5, 6, 1, -16},
			[]any{alSym("cmp-i"), 2, 3},
			[]any{alSym("cset"), 9, "eq"},
			[]any{alSym("orr-r"), 0, 1, 9},
			[]any{alSym("ret")},
		},
	)
	stppreAndNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f20"},
			[]any{alSym("and-bm"), 9, 1, 0, 0},
			[]any{alSym("stp-pre"), 5, 6, 1, -16},
			[]any{alSym("cbnz"), 9, 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	stppreIdxNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f21"},
			[]any{alSym("add-i"), 16, 20, 11},
			[]any{alSym("ldr-rd"), 0, 16, 1, 0},
			[]any{alSym("stp-pre"), 5, 6, 1, -16},
			[]any{alSym("add-i"), 16, 21, 11},
			[]any{alSym("ldr-rd"), 1, 16, 1, 0},
			[]any{alSym("fadd-d"), 0, 0, 1},
			[]any{alSym("movz"), 16, 0, 0},
			[]any{alSym("ret")},
		},
	)
	c16HdrNeg := xaBeA64PeepPairLdst(
		[]any{
			[]any{alSym("lbl"), "f22"},
			[]any{alSym("ldur-x"), 16, 29, -40},
			[]any{alSym("stur-x"), 16, 29, -16},
			[]any{alSym("ldur-x"), 16, 29, -32},
			[]any{alSym("stur-x"), 16, 29, -8},
			[]any{alSym("movz"), 16, 0, 0},
			[]any{alSym("movz"), 17, 0, 0},
			[]any{alSym("ret")},
		},
		nil,
	)
	x18BlNeg := xaBeA64PeepPost(
		[]any{
			[]any{alSym("lbl"), "f23"},
			[]any{alSym("movz"), 18, 1, 0},
			[]any{alSym("bl"), "foo"},
			[]any{alSym("cmp-i"), 2, 3},
			[]any{alSym("cset"), 9, "eq"},
			[]any{alSym("orr-r"), 0, 18, 9},
			[]any{alSym("ret")},
		},
	)
	ok := alAnd(
		xaBeA64IrHasExactOpP(csetOrr, []any{alSym("csinc"), 23, 23, 31, "vc"}),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasOpP(csetAndNeg, alSym("csel"))))),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(csetTst, []any{alSym("ccmp-i"), 4, 0, 4, "lt"}),
						func() any {
							return alAnd(
								(!(alTruthy(xaBeA64IrHasOpP(csetSink, alSym("cset"))))),
								func() any {
									return alAnd(
										xaBeA64IrHasExactOpP(csetSink, []any{alSym("bcond"), "cc", 10}),
										func() any {
											return alAnd(
												xaBeA64IrHasExactOpP(cmp1b, []any{alSym("orr-bm"), 16, 0, 59, 0}),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(cmp1b, []any{alSym("cmp-i"), 16, 97}),
														func() any {
															return alAnd(
																(!(alTruthy(xaBeA64IrHasOpP(cmp1bNeg, alSym("orr-bm"))))),
																func() any {
																	return alAnd(
																		xaBeA64IrHasExactOpP(td, []any{alSym("cbnz"), 0, 10}),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xaBeA64IrHasOpP(td, alSym("b"))))),
																				func() any {
																					return alAnd(
																						xaBeA64IrHasExactOpP(epiMix, []any{alSym("lbl"), ".Ltm_xfn_em_0"}),
																						func() any {
																							return alAnd(
																								xaBeA64IrHasExactOpP(epiMix, []any{alSym("b"), ".Ltm_xfn_em_0"}),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasExactOpP(st2Ok, []any{alSym("stp-off"), 17, 16, 0, 0}),
																										func() any {
																											return alAnd(
																												(!(alTruthy(xaBeA64IrHasOpP(st2TcNeg, alSym("stp-off"))))),
																												func() any {
																													return alAnd(
																														xaBeA64IrHasExactOpP(idx11, []any{alSym("add-i"), 16, 0, 11}),
																														func() any {
																															return alAnd(
																																xaBeA64IrHasExactOpP(idx11, []any{alSym("ldr-rd"), 1, 21, 16, 0}),
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasExactOpP(idx11, []any{alSym("str-rd"), 0, 22, 16, 0}),
																																		func() any {
																																			return alAnd(
																																				(!(alTruthy(xaBeA64IrHasOpP(unscBm, alSym("ubfm"))))),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasExactOpP(unscBm, []any{alSym("and-bm"), 9, 9, 58, 1}),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasExactOpP(unscBm, []any{alSym("cmp-i"), 9, 128}),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasExactOpP(unscB63Neg, []any{alSym("tst-bm"), 9, 1, 0}),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasExactOpP(mul3, []any{alSym("add-r-lsl"), 0, 0, 0, 1}),
																																												func() any {
																																													return alAnd(
																																														alEqual(csId, []any{[]any{alSym("lbl"), "f13"}, []any{alSym("mov-rr"), 0, 2}, []any{alSym("ret")}}),
																																														func() any {
																																															return alAnd(
																																																(!(alTruthy(xaBeA64IrHasOpP(movkNeg, alSym("csel"))))),
																																																func() any {
																																																	return alAnd(
																																																		(!(alTruthy(xaBeA64IrHasOpP(unkNeg, alSym("csel"))))),
																																																		func() any {
																																																			return alAnd(
																																																				xaBeA64IrHasOpP(msrNeg, alSym("cset")),
																																																				func() any {
																																																					return ((!(alTruthy(xaBeA64IrHasOpP(x30SinkNeg, alSym("tbnz"))))) &&
																																																						(!(alTruthy(xaBeA64IrHasOpP(x29SinkNeg, alSym("tbnz"))))) &&
																																																						(!(alTruthy(xaBeA64IrHasOpP(stppreB1Neg, alSym("csinc"))))) &&
																																																						(!(alTruthy(xaBeA64IrHasOpP(stppreAndNeg, alSym("tbnz"))))) &&
																																																						(!(alTruthy(xaBeA64IrHasExactOpP(stppreIdxNeg, []any{alSym("add-i"), 16, 1, 11})))) &&
																																																						(!(alTruthy(xaBeA64IrHasOpP(c16HdrNeg, alSym("stp-off"))))) &&
																																																						(!(alTruthy(xaBeA64IrHasOpP(x18BlNeg, alSym("csinc"))))))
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
		return true
	} else {
		panic(alCat("a64 scalar-dens selftest failed: ", formatSexp(
	[]any{
		alSym("orr"),
		csetOrr,
		alSym("and-neg"),
		csetAndNeg,
		alSym("tst"),
		csetTst,
		alSym("sink"),
		csetSink,
		alSym("c1b"),
		cmp1b,
		alSym("c1b-neg"),
		cmp1bNeg,
		alSym("td"),
		td,
		alSym("epi"),
		epiMix,
		alSym("st2"),
		st2Ok,
		alSym("st2-neg"),
		st2TcNeg,
		alSym("idx11"),
		idx11,
		alSym("unsc"),
		unscBm,
		alSym("mul3"),
		mul3,
		alSym("cs-id"),
		csId,
	},
)))
	}
}

// Unit & adversarial tests for AArch64 mul.ovf strength reduction, tbz/cbz loop rotation, chunk-local external
// branch veneer reuse, ubfiz/cset-csel/cset-cbz/and-cmp0/tail-merge peepholes, and NEON i64x2/f64x2 reduce.
func xaBeA64OptCodegenSelftest() any {
	src := "(air-module opt_cg\n                (func mul8_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 8)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mulm1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i -1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func mul0_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 0)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul3_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 3)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func red_v2 ((a (vec i64 2)) (b (vec f64 2))) -> (f64)\n                  (attrs (effects) (caps))\n                  (block entry ((a (vec i64 2)) (b (vec f64 2)))\n                    (= (m i64) (v.reduce (sym mul) (type (vec i64 2)) a))\n                    (= (d f64) (v.reduce (sym mul) (type (vec f64 2)) b))\n                    (= (fm f64) (l.cvt.f64.i64 m))\n                    (= (r f64) (l.fadd fm d))\n                    (ret r))))"
	pr := xaAirParseStr(src)
	m := func() any { if alTruthy(alHead(pr)) { return alTail(pr) }; return func() any { panic(alCat("opt-cg parse: ", alTail(pr))) }() }()
	fm := alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, "red_v2", []any{"xfn_red_v2", "xclo_red_v2", 2}), "mul3_ovf", []any{"xfn_mul3_ovf", "xclo_mul3_ovf", 1}), "mul1_ovf", []any{"xfn_mul1_ovf", "xclo_mul1_ovf", 1}), "mul0_ovf", []any{"xfn_mul0_ovf", "xclo_mul0_ovf", 1}), "mulm1_ovf", []any{"xfn_mulm1_ovf", "xclo_mulm1_ovf", 1}), "mul8_ovf", []any{"xfn_mul8_ovf", "xclo_mul8_ovf", 1})
	cr := xaBeA64CompileModOpts(m, fm, xaCmodNew(), nil, true)
	_chk := func() any { if alTruthy(xaAirErrP(cr)) { return func() any { panic(alTail(cr)) }() }; return nil }()
	irs := nth(0, alTail(cr))
	irM8 := nth(0, irs)
	irMm1 := nth(1, irs)
	irM0 := nth(2, irs)
	irM1 := nth(3, irs)
	irM3 := nth(4, irs)
	irRv := nth(5, irs)
	vfn1 := []any{
		[]any{alSym("lbl"), "f1"},
		[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
		[]any{alSym("ret")},
	}
	vfn2 := []any{
		[]any{alSym("lbl"), "f2"},
		[]any{alSym("bcond"), "ls", "rt_sb_stack_err"},
		[]any{alSym("ret")},
	}
	s0 := xaBeA64StreamNew(0, map[any]any{})
	s1 := xaBeA64StreamAddFnIr(vfn1, 4194304, s0)
	s2 := xaBeA64StreamAddFnIr(vfn2, 4194304, s1)
	sFar0 := []any{950000, nth(1, s1), nil, nil, 0, nil}
	sFar1 := xaBeA64StreamAddFnIr(vfn2, 4194304, sFar0)
	venOk := ((nth(0, s1) == 12) &&
		(nth(0, s2) == 20) &&
		(nth(0, sFar1) == 950012) &&
		alHas(nth(1, s1), ".L_a64ven_rt_sb_stack_err") &&
		(!(alTruthy(xaBeA64IrHasOpP(nth(5, s1), ".L_a64ven_rt_sb_stack_err")))))
	rotIr := xaBeA64RotRun(
		[]any{
			[]any{alSym("lbl"), "rf"},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("lbl"), 10},
			[]any{alSym("tbz"), 1, 63, 20},
			[]any{alSym("add-i"), 1, 1, 1},
			[]any{alSym("b"), 10},
			[]any{alSym("lbl"), 20},
			[]any{alSym("ret")},
		},
	)
	pUbf := xaBeA64Peephole(
		[]any{
			[]any{alSym("lbl"), "pu"},
			[]any{alSym("ubfm"), 0, 0, 61, 60},
			[]any{alSym("and-bm"), 0, 0, 0, 7},
			[]any{alSym("ret")},
		},
	)
	pM17 := xaBeA64Peephole(
		[]any{
			[]any{alSym("lbl"), "pm"},
			[]any{alSym("mov-rr"), 17, 16},
			[]any{alSym("stur-x"), 17, 29, -16},
			[]any{alSym("ret")},
		},
	)
	pEpi := xaBeA64Peephole(
		[]any{
			[]any{alSym("lbl"), "pe"},
			[]any{alSym("cbz"), 0, 10},
			[]any{alSym("adr-ldr-x"), 0, "xsym_a"},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("adr-ldr-x"), 0, "xsym_a"},
			[]any{alSym("ret")},
		},
	)
	pXq := xaBeA64Peephole(
		[]any{
			[]any{alSym("lbl"), "px"},
			[]any{alSym("cbz"), 0, 10},
			[]any{alSym("adr-ldr-x"), 0, "xq_0"},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("adr-ldr-x"), 0, "xq_0"},
			[]any{alSym("ret")},
		},
	)
	ppCneg := xaBeA64PostPeep(
		[]any{
			[]any{alSym("lbl"), "pc"},
			[]any{alSym("cmp-i"), 1, 0},
			[]any{alSym("neg-r"), 4, 1},
			[]any{alSym("cset"), 3, "lt"},
			[]any{alSym("cmp-i"), 3, 0},
			[]any{alSym("csel"), 1, 4, 1, "ne"},
			[]any{alSym("mov-rr"), 0, 1},
			[]any{alSym("str-x"), 31, 28, 224},
			[]any{alSym("ret")},
		},
		map[any]any{},
		nil,
		nil,
	)
	ppUbw := xaBeA64PostPeep(
		[]any{
			[]any{alSym("lbl"), "pw"},
			[]any{alSym("ubfm"), 2, 0, 0, 31},
			[]any{alSym("stur-w"), 2, 1, 32},
			[]any{alSym("str-x"), 31, 28, 224},
			[]any{alSym("ret")},
		},
		map[any]any{},
		nil,
		nil,
	)
	ppUbwMv := xaBeA64PostPeep(
		[]any{
			[]any{alSym("lbl"), "pw2"},
			[]any{alSym("ubfm"), 2, 0, 0, 31},
			[]any{alSym("stur-w"), 2, 1, 32},
			[]any{alSym("str-x"), 31, 28, 224},
			[]any{alSym("ret")},
		},
		map[any]any{},
		nil,
		true,
	)
	ok := alAnd(
		xaBeA64IrHasExactOpP(irM8, []any{alSym("cmp-r-asr"), 0, 16, 3}),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasOpP(irM8, alSym("smulh"))))),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeA64IrHasOpP(irM8, alSym("stp-pre"))))),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(irMm1, []any{alSym("subs-r"), 0, 31, 0}),
								func() any {
									return alAnd(
										(!(alTruthy(xaBeA64IrHasOpP(irMm1, alSym("smulh"))))),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeA64IrHasOpP(irM0, alSym("cmp-r"))))),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeA64IrHasOpP(irM0, alSym("smulh"))))),
														func() any {
															return alAnd(
																(xaBeA64IrCountOpLoop(irM0, alSym("bcond"), 0) == 1),
																func() any {
																	return alAnd(
																		(!(alTruthy(xaBeA64IrHasOpP(irM1, alSym("cmp-r"))))),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xaBeA64IrHasOpP(irM1, alSym("smulh"))))),
																				func() any {
																					return alAnd(
																						(xaBeA64IrCountOpLoop(irM1, alSym("bcond"), 0) == 1),
																						func() any {
																							return alAnd(
																								(!(alTruthy(xaBeA64IrHasOpP(irM3, alSym("stp-pre"))))),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasOpP(irRv, alSym("v-umov-d")),
																										func() any {
																											return alAnd(
																												xaBeA64IrHasOpP(irRv, alSym("v-dup-d")),
																												func() any {
																													return alAnd(
																														(!(alTruthy(xaBeA64IrHasOpP(irRv, alSym("stur-q"))))),
																														func() any {
																															return alAnd(
																																venOk,
																																func() any {
																																	return alAnd(
																																		xaBeA64IrHasExactOpP(rotIr, []any{alSym("tbnz"), 1, 63, 10}),
																																		func() any {
																																			return alAnd(
																																				xaBeA64IrHasExactOpP(pUbf, []any{alSym("ubfm"), 0, 0, 61, 4}),
																																				func() any {
																																					return alAnd(
																																						(!(alTruthy(xaBeA64IrHasOpP(pUbf, alSym("and-bm"))))),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasExactOpP(pM17, []any{alSym("stur-x"), 16, 29, -16}),
																																								func() any {
																																									return alAnd(
																																										(xaBeA64IrCountOpLoop(pEpi, alSym("adr-ldr-x"), 0) == 1),
																																										func() any {
																																											return alAnd(
																																												(xaBeA64IrCountOpLoop(pXq, alSym("adr-ldr-x"), 0) == 2),
																																												func() any {
																																													return alAnd(
																																														xaBeA64IrHasExactOpP(ppCneg, []any{alSym("csneg"), 1, 1, 1, "ge"}),
																																														func() any {
																																															return alAnd(
																																																(!(alTruthy(xaBeA64IrHasOpP(ppCneg, alSym("cset"))))),
																																																func() any {
																																																	return alAnd(
																																																		xaBeA64IrHasExactOpP(ppUbw, []any{alSym("stur-w"), 0, 1, 32}),
																																																		func() any {
																																																			return alAnd(
																																																				(!(alTruthy(xaBeA64IrHasOpP(ppUbw, alSym("ubfm"))))),
																																																				func() any {
																																																					return xaBeA64IrHasOpP(ppUbwMv, alSym("ubfm"))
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
		return true
	} else {
		panic(alCat("a64 opt-codegen selftest failed: ", formatSexp(
	[]any{
		alSym("m8"),
		irM8,
		alSym("mm1"),
		irMm1,
		alSym("m3"),
		irM3,
		alSym("rv"),
		irRv,
		alSym("ven"),
		venOk,
		alSym("rot"),
		rotIr,
		alSym("ubf"),
		pUbf,
		alSym("m17"),
		pM17,
		alSym("epi"),
		pEpi,
		alSym("xq"),
		pXq,
		alSym("cneg"),
		ppCneg,
		alSym("ubw"),
		ppUbw,
		alSym("mv"),
		ppUbwMv,
	},
)))
	}
}

