// [Alien pure view (go) | 184 fns, 0 structs | 0 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Straight-line proof that caller-saved GPR `r` (`0..7`) is overwritten before read at the start of `xs` (never crosses branches/calls/labels).
// local
func xaBeA64SwRegDeadBodyP(xs any, r any, fuel any) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alTruthy(xaBeA64PeepKillsGprP(ins, r)) {
			return true
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbnz"), alSym("cbz-far"), alSym("cbnz-far"), alSym("tbz"), alSym("tbnz"), alSym("tbz-far"), alSym("tbnz-far"), alSym("bl"), alSym("blr"), alSym("br"), alSym("ret"), alSym("svc"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return nil
		} else if alTruthy(xaBeA64PeepNotReadsGprP(ins, r)) {
			return xaBeA64SwRegDeadBodyP(alTail(xs), r, alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// Skip leading labels at a target tail and test whether caller-saved GPR `r` is overwritten before any read.
// local
func xaBeA64SwRegDeadAtP(xs any, r any) any {
	body := xaBeA64PeepFirstNonlblTail(xs)
	if (body == nil) {
		return nil
	} else {
		return xaBeA64SwRegDeadBodyP(body, r, 8)
	}
}

// Return true if any restore `(mov-rr _ s)` in `rs` reads GPR `r`.
// local
func xaBeA64SwRestoresReadP(rs any, r any) any {
	if (rs == nil) {
		return nil
	} else if (alEq(alHead(alHead(rs)), alSym("mov-rr")) && (nth(2, alHead(rs)) == r)) {
		return true
	} else {
		return xaBeA64SwRestoresReadP(alTail(rs), r)
	}
}

// Drop dead caller-saved (`x0..x7`) rename restores whose destination is proven overwritten before read at `target-xs`.
// local
func xaBeA64SwPruneRestores(rs any, targetXs any, acc any) any {
	if (rs == nil) {
		return reverse(acc)
	} else if (targetXs == nil) {
		return xaAppendFast(reverse(acc), rs)
	} else {
		ins := alHead(rs)
		r1 := alTail(rs)
		if (alEq(alHead(ins), alSym("mov-rr")) &&
			(nth(1, ins) >= 0) &&
			(nth(1, ins) <= 7) &&
			(!(alTruthy(xaBeA64SwRestoresReadP(r1, nth(1, ins))))) &&
			alTruthy(xaBeA64SwRegDeadAtP(targetXs, nth(1, ins)))) {
			return xaBeA64SwPruneRestores(r1, targetXs, acc)
		} else {
			return xaBeA64SwPruneRestores(r1, targetXs, alCons(ins, acc))
		}
	}
}

// Emit rewritten hoisted prefix, shared `.Lsw_*` / `.Lswp_*` direct, split, 2-way, inverted-split, and framed stubs.
// If a `'framed` branch targets `rem-lbl` (with identical `restores`), it jumps directly to shared `fall-lbl` on `pro`.
func xaBeA64SwRewritePfx(xs any, pro any, remLbl any, fallLbl any, fallRestores any, fullRest any, stubLblM any, hrefM any, cmod any, pfxAcc any, stubsAcc any) any {
	if (xs == nil) {
		return []any{reverse(pfxAcc), reverse(stubsAcc), hrefM, cmod}
	} else {
		it := alHead(xs)
		if alEq(alHead(it), alSym("sw-br")) {
			brIns := nth(1, it)
			tgt := nth(2, it)
			stub := nth(3, it)
			stag := func() any { if pairp(stub) { return alHead(stub) }; return nil }()
			hc := alGet(hrefM, tgt)
			href1 := func() any { if alEq(stag, alSym("framed")) { return hrefM }; return alPut(hrefM, tgt, func() any { if (hc == nil) { return 1 }; return alWrap((hc + 1)) }()) }()
			if alEq(stag, alSym("framed")) {
				if ((!(remLbl == nil)) &&
					(!(fallLbl == nil)) &&
					alEqual(nth(1, stub), remLbl) &&
					alEqual(nth(2, stub), fallRestores)) {
					return xaBeA64SwRewritePfx(
						alTail(xs),
						pro,
						remLbl,
						fallLbl,
						fallRestores,
						fullRest,
						stubLblM,
						href1,
						cmod,
						alCons(xaBeA64SwRetargetBr(brIns, fallLbl), pfxAcc),
						stubsAcc,
					)
				} else {
					lp := xaCmodLabel(".Lswp_", cmod)
					plbl := alHead(lp)
					cmod1 := alTail(lp)
					rm1 := xaBeA64SwPruneRestores(nth(2, stub), xaBeA64SwFindLblTail(fullRest, nth(1, stub)), nil)
					st1 := alCons([]any{alSym("b"), nth(1, stub)}, xaRevPrepend(rm1, xaRevPrepend(pro, alCons([]any{alSym("lbl"), plbl}, stubsAcc))))
					return xaBeA64SwRewritePfx(
						alTail(xs),
						pro,
						remLbl,
						fallLbl,
						fallRestores,
						fullRest,
						stubLblM,
						href1,
						cmod1,
						alCons(xaBeA64SwRetargetBr(brIns, plbl), pfxAcc),
						st1,
					)
				}
			} else if alEq(stag, alSym("split")) {
				lp := xaCmodLabel(".Lsw_", cmod)
				slbl := alHead(lp)
				cmod1 := alTail(lp)
				lp2 := xaCmodLabel(".Lswp_", cmod1)
				plbl := alHead(lp2)
				cmod2 := alTail(lp2)
				rm1 := xaBeA64SwPruneRestores(nth(5, stub), xaBeA64SwFindLblTail(fullRest, nth(3, stub)), nil)
				st1 := xaRevPrepend(
					nth(4, stub),
					alCons(xaBeA64SwRetargetBr(nth(2, stub), plbl), xaRevPrepend(nth(1, stub), alCons([]any{alSym("lbl"), slbl}, stubsAcc))),
				)
				st2 := alCons([]any{alSym("b"), nth(3, stub)}, xaRevPrepend(rm1, xaRevPrepend(pro, alCons([]any{alSym("lbl"), plbl}, st1))))
				return xaBeA64SwRewritePfx(
					alTail(xs),
					pro,
					remLbl,
					fallLbl,
					fallRestores,
					fullRest,
					stubLblM,
					href1,
					cmod2,
					alCons(xaBeA64SwRetargetBr(brIns, slbl), pfxAcc),
					st2,
				)
			} else if alEq(stag, alSym("exit2")) {
				lp := xaCmodLabel(".Lsw_", cmod)
				slbl := alHead(lp)
				cmod1 := alTail(lp)
				em := xaBeA64SwEmitSteps(
					nth(1, stub),
					pro,
					cmod1,
					map[any]any{},
					[]any{[]any{alSym("lbl"), slbl}},
					stubsAcc,
				)
				st1 := xaRevPrepend(nth(2, stub), nth(0, em))
				sa1 := xaAppendFast(st1, nth(1, em))
				return xaBeA64SwRewritePfx(
					alTail(xs),
					pro,
					remLbl,
					fallLbl,
					fallRestores,
					fullRest,
					stubLblM,
					href1,
					nth(2, em),
					alCons(xaBeA64SwRetargetBr(brIns, slbl), pfxAcc),
					sa1,
				)
			} else if alEq(stag, alSym("inv-split")) {
				lp := xaCmodLabel(".Lsw_", cmod)
				slbl := alHead(lp)
				cmod1 := alTail(lp)
				lp2 := xaCmodLabel(".Lswp_", cmod1)
				plbl := alHead(lp2)
				cmod2 := alTail(lp2)
				rm1 := xaBeA64SwPruneRestores(nth(3, stub), xaBeA64SwFindLblTail(fullRest, nth(1, stub)), nil)
				em := xaBeA64SwEmitSteps(
					nth(2, stub),
					pro,
					cmod2,
					map[any]any{},
					[]any{[]any{alSym("lbl"), slbl}},
					stubsAcc,
				)
				st1 := alCons([]any{alSym("b"), plbl}, nth(0, em))
				sa1 := xaAppendFast(st1, nth(1, em))
				sa2 := alCons([]any{alSym("b"), nth(1, stub)}, xaRevPrepend(rm1, xaRevPrepend(pro, alCons([]any{alSym("lbl"), plbl}, sa1))))
				return xaBeA64SwRewritePfx(
					alTail(xs),
					pro,
					remLbl,
					fallLbl,
					fallRestores,
					fullRest,
					stubLblM,
					href1,
					nth(2, em),
					alCons(xaBeA64SwRetargetBr(brIns, slbl), pfxAcc),
					sa2,
				)
			} else {
				key := alCons(tgt, stub)
				if alHas(stubLblM, key) {
					return xaBeA64SwRewritePfx(
						alTail(xs),
						pro,
						remLbl,
						fallLbl,
						fallRestores,
						fullRest,
						stubLblM,
						href1,
						cmod,
						alCons(xaBeA64SwRetargetBr(brIns, alGet(stubLblM, key)), pfxAcc),
						stubsAcc,
					)
				} else {
					lp := xaCmodLabel(".Lsw_", cmod)
					slbl := alHead(lp)
					cmod1 := alTail(lp)
					st1 := xaRevPrepend(stub, alCons([]any{alSym("lbl"), slbl}, stubsAcc))
					return xaBeA64SwRewritePfx(
						alTail(xs),
						pro,
						remLbl,
						fallLbl,
						fallRestores,
						fullRest,
						alPut(stubLblM, key, slbl),
						href1,
						cmod1,
						alCons(xaBeA64SwRetargetBr(brIns, slbl), pfxAcc),
						st1,
					)
				}
			}
		} else {
			return xaBeA64SwRewritePfx(
				alTail(xs),
				pro,
				remLbl,
				fallLbl,
				fallRestores,
				fullRest,
				stubLblM,
				hrefM,
				cmod,
				alCons(it, pfxAcc),
				stubsAcc,
			)
		}
	}
}

// Build the set of original exit labels rendered completely dead after hoisting (all refs hoisted, no fall-in, no inner lbl).
func xaBeA64SwDeadLbls(ks any, hrefM any, refM any, fallM any, cleanM any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		l := alHead(ks)
		hc := alGet(hrefM, l)
		rc := alGet(refM, l)
		eb := alGet(cleanM, l)
		return xaBeA64SwDeadLbls(
			alTail(ks),
			hrefM,
			refM,
			fallM,
			cleanM,
			func() any {
				if (alTruthy(xaBeA64PeepLocalLblP(l)) &&
					(!(alHas(fallM, l))) &&
					(!(eb == nil)) &&
					(alEq(nth(0, eb), alSym("ret")) ||
						alEq(nth(0, eb), alSym("tail")) ||
						alEq(nth(0, eb), alSym("trap"))) &&
					(!(alTruthy(nth(4, eb)))) &&
					(!(hc == nil)) &&
					(!(rc == nil)) &&
					(hc == rc)) {
					return alPut(acc, l, true)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Strip completely dead single-block exit bodies for labels in `dead-m` from `rem`, stopping before any other `(lbl ...)`.
func xaBeA64SwDropDeadExits(xs any, deadM any, skipping any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alTruthy(skipping) && alEq(op, alSym("lbl"))) {
			if alHas(deadM, nth(1, ins)) {
				return xaBeA64SwDropDeadExits(alTail(xs), deadM, true, acc)
			} else {
				return xaBeA64SwDropDeadExits(alTail(xs), deadM, nil, alCons(ins, acc))
			}
		} else if alTruthy(skipping) {
			isEnd := (alEq(op, alSym("ret")) ||
				alEq(op, alSym("b")) ||
				alEq(op, alSym("b-far")) ||
				alEq(op, alSym("brk")) ||
				alEq(op, alSym("br")))
			return xaBeA64SwDropDeadExits(alTail(xs), deadM, (!alTruthy(isEnd)), acc)
		} else if (alEq(op, alSym("lbl")) && alHas(deadM, nth(1, ins))) {
			return xaBeA64SwDropDeadExits(alTail(xs), deadM, true, acc)
		} else {
			return xaBeA64SwDropDeadExits(alTail(xs), deadM, nil, alCons(ins, acc))
		}
	}
}

// Scan a pure entry loop starting at `(lbl hdr)` up to `(b hdr)` (<= 32 pure ops, zero `x16`/`x17`/`x19..x28`),
// returning `(list loop-insns int-lbl-m br-tgts)` or nil.
func xaBeA64SwScanPureLoop(xs any, hdr any, k any, intM any, tgts any, acc any) any {
	if ((xs == nil) || (k > 32)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alEq(op, alSym("b")) && alEqual(nth(1, ins), hdr)) {
			return []any{reverse(alCons(ins, acc)), intM, tgts}
		} else if (alEq(op, alSym("lbl")) && alTruthy(xaBeA64PeepLocalLblP(nth(1, ins)))) {
			return xaBeA64SwScanPureLoop(
				alTail(xs),
				hdr,
				alWrap((k + 1)),
				alPut(intM, nth(1, ins), true),
				tgts,
				alCons(ins, acc),
			)
		} else if (!(xaBeA64SwBrInfo(ins) == nil)) {
			bi := xaBeA64SwBrInfo(ins)
			rr := nth(1, bi)
			tgt := nth(2, bi)
			if ((!alTruthy(xaBeA64PeepLocalLblP(tgt))) ||
				((rr >= 0) && (!((alWrap(alShl(1, rr)) & 536805376) == 0)))) {
				return nil
			} else {
				return xaBeA64SwScanPureLoop(
					alTail(xs),
					hdr,
					alWrap((k + 1)),
					intM,
					alCons(tgt, tgts),
					alCons(ins, acc),
				)
			}
		} else {
			pi := xaBeA64SwPureInfo(ins)
			if ((!(pi == nil)) && ((alHead(pi) & 536805376) == 0) && ((alTail(pi) & 536805376) == 0)) {
				return xaBeA64SwScanPureLoop(alTail(xs), hdr, alWrap((k + 1)), intM, tgts, alCons(ins, acc))
			} else {
				return nil
			}
		}
	}
}

// Find the instruction list immediately following `(lbl tgt)` in `xs`, or nil.
func xaBeA64SwFindLblTail(xs any, tgt any) any {
	if (xs == nil) {
		return nil
	} else if (alEq(alHead(alHead(xs)), alSym("lbl")) && alEqual(nth(1, alHead(xs)), tgt)) {
		return alTail(xs)
	} else {
		return xaBeA64SwFindLblTail(alTail(xs), tgt)
	}
}

// Classify every branch target of a pure entry loop into internal, frameless exit (direct, `'exit2`, or `'inv-split`),
// or framed target (`<= 2`); returns `(list ok-p exit-stubs-m framed-lbls)` or nil.
func xaBeA64SwClassifyLoopTgts(tgts any, intM any, ex2M any, fullRest any, x16Ok any, x17Ok any, exitM any, frM any, frCnt any) any {
	if (tgts == nil) {
		if ((alLen(exitM) >= 1) && (frCnt <= 2)) {
			return []any{true, exitM, frM}
		} else {
			return nil
		}
	} else {
		tgt := alHead(tgts)
		if (alHas(intM, tgt) || alHas(exitM, tgt) || alHas(frM, tgt)) {
			return xaBeA64SwClassifyLoopTgts(alTail(tgts), intM, ex2M, fullRest, x16Ok, x17Ok, exitM, frM, frCnt)
		} else if alHas(ex2M, tgt) {
			st := xaBeA64SwBuildStubR6(alGet(ex2M, tgt), map[any]any{}, nil, 536608768, nil, nil)
			if (st == nil) {
				return nil
			} else {
				return xaBeA64SwClassifyLoopTgts(
					alTail(tgts),
					intM,
					ex2M,
					fullRest,
					x16Ok,
					x17Ok,
					alPut(exitM, tgt, st),
					frM,
					frCnt,
				)
			}
		} else {
			ltail := func() any {
				if ((alTruthy(x16Ok) || alTruthy(xaBeA64SwLblScratchDeadP(fullRest, tgt, 16))) &&
					(alTruthy(x17Ok) || alTruthy(xaBeA64SwLblScratchDeadP(fullRest, tgt, 17)))) {
					return xaBeA64SwFindLblTail(fullRest, tgt)
				} else {
					return nil
				}
			}()
			inv := func() any { if (ltail == nil) { return nil }; return xaBeA64SwParseInvSplit(tgt, ltail, 0, nil, nil, 0, ex2M) }()
			invSt := func() any { if (inv == nil) { return nil }; return xaBeA64SwBuildStubR6(inv, map[any]any{}, nil, 536608768, nil, nil) }()
			if (!(invSt == nil)) {
				return xaBeA64SwClassifyLoopTgts(
					alTail(tgts),
					intM,
					ex2M,
					fullRest,
					x16Ok,
					x17Ok,
					alPut(exitM, tgt, invSt),
					frM,
					frCnt,
				)
			} else if ((frCnt < 2) && (!(ltail == nil))) {
				return xaBeA64SwClassifyLoopTgts(
					alTail(tgts),
					intM,
					ex2M,
					fullRest,
					x16Ok,
					x17Ok,
					exitM,
					alPut(frM, tgt, true),
					alWrap((frCnt + 1)),
				)
			} else {
				return nil
			}
		}
	}
}

// Allocate fresh `.Lswl_*`/`.Lsw_*`/`.Lswp_*` labels for a cloned pure entry loop.
func xaBeA64SwAllocLblMap(ks any, pfx any, cmod any, m any) any {
	if (ks == nil) {
		return alCons(m, cmod)
	} else {
		lp := xaCmodLabel(pfx, cmod)
		nl := alHead(lp)
		return xaBeA64SwAllocLblMap(alTail(ks), pfx, alTail(lp), alPut(m, alHead(ks), nl))
	}
}

// Rewrite labels and branch targets inside a cloned pure entry loop using `lmap`.
func xaBeA64SwCloneLoopInsns(xs any, lmap any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEq(op, alSym("lbl")) {
			return xaBeA64SwCloneLoopInsns(
				alTail(xs),
				lmap,
				alCons([]any{alSym("lbl"), alGet(lmap, nth(1, ins))}, acc),
			)
		} else if alEq(op, alSym("b")) {
			return xaBeA64SwCloneLoopInsns(
				alTail(xs),
				lmap,
				alCons([]any{alSym("b"), alGet(lmap, nth(1, ins))}, acc),
			)
		} else if (!(xaBeA64SwBrInfo(ins) == nil)) {
			tgt := nth(2, xaBeA64SwBrInfo(ins))
			return xaBeA64SwCloneLoopInsns(
				alTail(xs),
				lmap,
				alCons(xaBeA64SwRetargetBr(ins, alGet(lmap, tgt)), acc),
			)
		} else {
			return xaBeA64SwCloneLoopInsns(alTail(xs), lmap, alCons(ins, acc))
		}
	}
}

// Emit frameless exit stubs (flat, `'exit2`, or `'inv-split`) for a cloned pure entry loop; returns `(cons insns cmod)`.
func xaBeA64SwEmitLoopExits(ks any, exitM any, lmap any, pro any, cmod any, acc any) any {
	if (ks == nil) {
		return alCons(reverse(acc), cmod)
	} else {
		k := alHead(ks)
		slbl := alGet(lmap, k)
		stub := alGet(exitM, k)
		stag := func() any { if pairp(stub) { return alHead(stub) }; return nil }()
		if alEq(stag, alSym("exit2")) {
			em := xaBeA64SwEmitSteps(
				nth(1, stub),
				pro,
				cmod,
				map[any]any{},
				[]any{[]any{alSym("lbl"), slbl}},
				acc,
			)
			st1 := xaRevPrepend(nth(2, stub), nth(0, em))
			sa1 := xaAppendFast(st1, nth(1, em))
			return xaBeA64SwEmitLoopExits(alTail(ks), exitM, lmap, pro, nth(2, em), sa1)
		} else if alEq(stag, alSym("inv-split")) {
			steps := nth(2, stub)
			s0 := alHead(steps)
			inv0 := func() any {
				if (pairp(s0) &&
					pairp(alTail(steps)) &&
					pairp(nth(2, s0)) &&
					(!(alEq(alHead(nth(2, s0)), alSym("exit2")))) &&
					(xaListLen(nth(2, s0)) <= 4)) {
					return xaBeA64PeepInvertBr(nth(1, s0), 0)
				} else {
					return nil
				}
			}()
			if (!(inv0 == nil)) {
				lp1 := xaCmodLabel(".Lsw_", cmod)
				rlbl := alHead(lp1)
				lp2 := xaCmodLabel(".Lswp_", alTail(lp1))
				plbl := alHead(lp2)
				em := xaBeA64SwEmitSteps(
					alTail(steps),
					pro,
					alTail(lp2),
					map[any]any{},
					[]any{[]any{alSym("lbl"), rlbl}},
					acc,
				)
				fast := xaRevPrepend(
					nth(2, s0),
					alCons(xaBeA64SwRetargetBr(inv0, rlbl), xaRevPrepend(nth(0, s0), []any{[]any{alSym("lbl"), slbl}})),
				)
				restB := alCons([]any{alSym("b"), plbl}, nth(0, em))
				sa1 := xaAppendFast(restB, xaAppendFast(fast, nth(1, em)))
				sa2 := alCons([]any{alSym("b"), nth(1, stub)}, xaRevPrepend(pro, alCons([]any{alSym("lbl"), plbl}, sa1)))
				return xaBeA64SwEmitLoopExits(alTail(ks), exitM, lmap, pro, nth(2, em), sa2)
			} else {
				lp2 := xaCmodLabel(".Lswp_", cmod)
				plbl := alHead(lp2)
				em := xaBeA64SwEmitSteps(
					steps,
					pro,
					alTail(lp2),
					map[any]any{},
					[]any{[]any{alSym("lbl"), slbl}},
					acc,
				)
				st1 := alCons([]any{alSym("b"), plbl}, nth(0, em))
				sa1 := xaAppendFast(st1, nth(1, em))
				sa2 := alCons([]any{alSym("b"), nth(1, stub)}, xaRevPrepend(pro, alCons([]any{alSym("lbl"), plbl}, sa1)))
				return xaBeA64SwEmitLoopExits(alTail(ks), exitM, lmap, pro, nth(2, em), sa2)
			}
		} else {
			return xaBeA64SwEmitLoopExits(
				alTail(ks),
				exitM,
				lmap,
				pro,
				cmod,
				xaRevPrepend(stub, alCons([]any{alSym("lbl"), slbl}, acc)),
			)
		}
	}
}

// Emit framed transition stubs `<pro>; (b L_fr)` for a cloned pure entry loop.
func xaBeA64SwEmitLoopFrs(ks any, pro any, lmap any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xaBeA64SwEmitLoopFrs(
			alTail(ks),
			pro,
			lmap,
			alCons([]any{alSym("b"), k}, xaRevPrepend(pro, alCons([]any{alSym("lbl"), alGet(lmap, k)}, acc))),
		)
	}
}

// Pure entry-loop frameless shrink-wrap (for flat-list loops like `bm-count-list`): clones a pure caller-saved-only
// entry loop before `pro`, exiting framelessly on base cases and materializing `pro` lazily on the first framed branch.
func xaBeA64SwTryPureLoop(prePro any, pro any, rest any, ex2M any, x16Ok any, x17Ok any, cmod any) any {
	if ((rest == nil) ||
		(!(alEq(alHead(alHead(rest)), alSym("lbl")))) ||
		(!(alTruthy(xaBeA64PeepLocalLblP(nth(1, alHead(rest)))))) ||
		(xaListLen(pro) > 16)) {
		return nil
	} else {
		hdr := nth(1, alHead(rest))
		sc := xaBeA64SwScanPureLoop(
			alTail(rest),
			hdr,
			0,
			alPut(map[any]any{}, hdr, true),
			nil,
			[]any{alHead(rest)},
		)
		if (sc == nil) {
			return nil
		} else {
			cl := xaBeA64SwClassifyLoopTgts(
				nth(2, sc),
				nth(1, sc),
				ex2M,
				rest,
				x16Ok,
				x17Ok,
				map[any]any{},
				map[any]any{},
				0,
			)
			if (cl == nil) {
				return nil
			} else {
				exitM := nth(1, cl)
				frM := nth(2, cl)
				r1 := xaBeA64SwAllocLblMap(mapKeys(nth(1, sc)), ".Lswl_", cmod, map[any]any{})
				r2 := xaBeA64SwAllocLblMap(mapKeys(exitM), ".Lsw_", alTail(r1), alHead(r1))
				r3 := xaBeA64SwAllocLblMap(mapKeys(frM), ".Lswp_", alTail(r2), alHead(r2))
				lmap := alHead(r3)
				cloop := xaBeA64SwCloneLoopInsns(nth(0, sc), lmap, nil)
				exPr := xaBeA64SwEmitLoopExits(mapKeys(exitM), exitM, lmap, pro, alTail(r3), nil)
				frInsns := xaBeA64SwEmitLoopFrs(mapKeys(frM), pro, lmap, nil)
				ir1 := xaAppendFast(
					prePro,
					xaAppendFast(cloop, xaAppendFast(alHead(exPr), xaAppendFast(rest, frInsns))),
				)
				return alCons(ir1, alTail(exPr))
			}
		}
	}
}

// Verify a framed function has no escaping `x29` addresses, no `[sp, ...]` outgoing arg stores, and at least one SV `bl`
// candidate for sibling tail-call optimization.
func xaBeA64TcoFnOkP(xs any, svM any, hasCand any) any {
	if (xs == nil) {
		return hasCand
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("bl"):
			tgt := nth(1, ins)
			if (stringp(tgt) && alTruthy(xaBeA64StrPfxP(tgt, "rt_acr_"))) {
				return nil
			} else {
				cand := alAnd(
					stringp(tgt),
					func() any {
						return alAnd(
							(!alTruthy(xaBeA64PeepNoreturnTrapP(tgt))),
							func() any {
								return alOr(
									xaBeA64TcoRtOkP(tgt),
									func() any {
										return ((!(svM == nil)) && (!(alEq(svM, true))) && alHas(svM, tgt))
									},
								)
							},
						)
					},
				)
				return xaBeA64TcoFnOkP(alTail(xs), svM, alOr(hasCand, func() any { return cand }))
			}
		case alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"):
			if alEqual(nth(2, ins), 29) {
				return nil
			} else {
				return xaBeA64TcoFnOkP(alTail(xs), svM, hasCand)
			}
		case alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-ext"), alSym("sub-ext"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
			if (alEqual(nth(2, ins), 29) ||
				alEqual(nth(3, ins), 29) ||
				alEqual(nth(2, ins), 31) ||
				alEqual(nth(3, ins), 31)) {
				return nil
			} else {
				return xaBeA64TcoFnOkP(alTail(xs), svM, hasCand)
			}
		case alSym("mov-rr"):
			if (alEqual(nth(2, ins), 29) && (!(alEqual(nth(1, ins), 31)))) {
				return nil
			} else {
				return xaBeA64TcoFnOkP(alTail(xs), svM, hasCand)
			}
		case alSym("str-x"), alSym("stur-x"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"), alSym("str-d"), alSym("stur-d"), alSym("str-s"), alSym("stur-s"), alSym("str-q"), alSym("stur-q"):
			if alEqual(nth(2, ins), 31) {
				return nil
			} else {
				return xaBeA64TcoFnOkP(alTail(xs), svM, hasCand)
			}
		case alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"):
			if alEqual(nth(3, ins), 31) {
				return nil
			} else {
				return xaBeA64TcoFnOkP(alTail(xs), svM, hasCand)
			}
		default:
			return xaBeA64TcoFnOkP(alTail(xs), svM, hasCand)
		}
	}
}

// Parse a canonical framed epilogue `[optional str xzr,[x28,#224]]; 0..8 cs restores; mov sp,x29; ldp x29,x30; ret`
// (or 1-hop `b L_epi` via `epi-m`), returning `(cons forward-epi-without-ret-or-mvclr tail)` or nil.
func xaBeA64TcoMatchEpi(xs any, nrest any, seenClr any, epiM any, acc any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((!alTruthy(seenClr)) && (nrest == 0) && alEqual(ins, []any{alSym("str-x"), 31, 28, 224})) {
			return xaBeA64TcoMatchEpi(alTail(xs), nrest, true, epiM, acc)
		} else if ((nrest < 8) &&
			alEq(op, alSym("ldur-x")) &&
			alEqual(nth(2, ins), 29) &&
			(nth(3, ins) < 0) &&
			(nth(1, ins) >= 19) &&
			(nth(1, ins) <= 25)) {
			return xaBeA64TcoMatchEpi(alTail(xs), alWrap((nrest + 1)), seenClr, epiM, alCons(ins, acc))
		} else if ((nrest < 8) &&
			alEq(op, alSym("ldp-off")) &&
			alEqual(nth(3, ins), 29) &&
			(nth(4, ins) < 0) &&
			(nth(1, ins) >= 19) &&
			(nth(1, ins) <= 25) &&
			(nth(2, ins) >= 19) &&
			(nth(2, ins) <= 25)) {
			return xaBeA64TcoMatchEpi(alTail(xs), alWrap((nrest + 1)), seenClr, epiM, alCons(ins, acc))
		} else if ((nrest < 8) &&
			alEq(op, alSym("ldur-d")) &&
			alEqual(nth(2, ins), 29) &&
			(nth(3, ins) < 0) &&
			(nth(1, ins) >= 8) &&
			(nth(1, ins) <= 15)) {
			return xaBeA64TcoMatchEpi(alTail(xs), alWrap((nrest + 1)), seenClr, epiM, alCons(ins, acc))
		} else if ((nrest < 8) &&
			alEq(op, alSym("ldp-d-off")) &&
			alEqual(nth(3, ins), 29) &&
			(nth(4, ins) < 0) &&
			(nth(1, ins) >= 8) &&
			(nth(1, ins) <= 15) &&
			(nth(2, ins) >= 8) &&
			(nth(2, ins) <= 15)) {
			return xaBeA64TcoMatchEpi(alTail(xs), alWrap((nrest + 1)), seenClr, epiM, alCons(ins, acc))
		} else if (alEqual(ins, []any{alSym("mov-rr"), 31, 29}) &&
			pairp(alTail(xs)) &&
			alEqual(nth(1, xs), []any{alSym("ldp-post"), 29, 30, 31, 2}) &&
			pairp(alTail(alTail(xs))) &&
			alEq(alHead(nth(2, xs)), alSym("ret"))) {
			return alCons(reverse(alCons([]any{alSym("ldp-post"), 29, 30, 31, 2}, alCons([]any{alSym("mov-rr"), 31, 29}, acc))), alTail(alTail(alTail(xs))))
		} else if ((nrest == 0) && alEq(op, alSym("b")) && (!(epiM == nil)) && alHas(epiM, nth(1, ins))) {
			return alCons(alGet(epiM, nth(1, ins)), alTail(xs))
		} else {
			return nil
		}
	}
}

// Collect local shared-epilogue labels (`L -> forward-epi-insns`) for sibling TCO.
func xaBeA64TcoCollectEpis(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		if (alEq(alHead(ins), alSym("lbl")) && alTruthy(xaBeA64PeepLocalLblP(nth(1, ins)))) {
			ep := xaBeA64TcoMatchEpi(alTail(xs), 0, nil, nil, nil)
			return xaBeA64TcoCollectEpis(
				alTail(xs),
				func() any { if (ep == nil) { return m }; return alPut(m, nth(1, ins), alHead(ep)) }(),
			)
		} else {
			return xaBeA64TcoCollectEpis(alTail(xs), m)
		}
	}
}

// Rewrite `bl sv-callee; [str xzr,[x28,#224]]; <epi>; ret` into `<epi>; b sv-callee`.
func xaBeA64TcoRewrite(xs any, svM any, epiM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if (alEq(alHead(ins), alSym("bl")) &&
			alTruthy(func() any {
				tgt := nth(1, ins)
				return alAnd(
					stringp(tgt),
					func() any {
						return alAnd(
							(!alTruthy(xaBeA64PeepNoreturnTrapP(tgt))),
							func() any {
								return alOr(
									xaBeA64TcoRtOkP(tgt),
									func() any {
										return ((!(svM == nil)) && (!(alEq(svM, true))) && alHas(svM, tgt))
									},
								)
							},
						)
					},
				)
			}())) {
			ep := xaBeA64TcoMatchEpi(alTail(xs), 0, nil, epiM, nil)
			if (ep == nil) {
				return xaBeA64TcoRewrite(alTail(xs), svM, epiM, alCons(ins, acc))
			} else {
				return xaBeA64TcoRewrite(
					alTail(ep),
					svM,
					epiM,
					alCons([]any{alSym("b"), nth(1, ins)}, xaRevPrepend(alHead(ep), acc)),
				)
			}
		} else {
			return xaBeA64TcoRewrite(alTail(xs), svM, epiM, alCons(ins, acc))
		}
	}
}

// Runtime helpers the sibling TCO may tail-jump to: single-value allocators (`xa-be-a64-peep-rt-sv-p`) whose only
// failure, out of memory, is a fatal exit. Every other helper can raise a catchable error (`vec-ref` out of bounds,
// `car` of a non-pair, a non-fixnum `+`), whose backtrace would lose the frame of the function that tail-jumped, the one
// whose operation failed; x86-64 keeps that call a call, so both targets print the same frames.
func xaBeA64TcoRtOkP(lbl any) any {
	return (stringp(lbl) &&
		(alEqual(lbl, "rt_alloc") || alEqual(lbl, "rt_alloc_slow") || alEqual(lbl, "rt_b_cons")))
}

// Sibling tail-call optimization for framed non-profiled functions without escaping `x29` or stack args:
// turns `bl sv-callee; [str xzr,[x28,#224]]; <canonical epilogue>; ret` into `<canonical epilogue>; b sv-callee`.
func xaBeA64PeepSiblingTco(ir any, fr any, hasFpGetP any, svM any) any {
	if ((ir == nil) ||
		alTruthy(xaBeA64FrFramelessP(fr)) ||
		(!(xaBeA64FrProfFid(fr) == nil)) ||
		(xaBeA64FrAllocaBase(fr) < 0) ||
		alTruthy(hasFpGetP)) {
		return ir
	} else if (!(alTruthy(xaBeA64TcoFnOkP(ir, svM, nil)))) {
		return ir
	} else {
		epiM := xaBeA64TcoCollectEpis(ir, map[any]any{})
		return xaBeA64TcoRewrite(ir, svM, epiM, nil)
	}
}

// Identify cold slow-path runtime helpers eligible for cold-call frameless hot-path shrink-wrapping.
func xaBeA64CcswColdCalleeP(lbl any) any {
	return (stringp(lbl) &&
		(alLen(lbl) >= 6) &&
		(alAt(lbl, 0) == 114) &&
		(alAt(lbl, 1) == 116) &&
		(alAt(lbl, 2) == 95) &&
		(alEqual(lbl, "rt_b_char_code_at") ||
			alEqual(lbl, "rt_b_vec_ref") ||
			alEqual(lbl, "rt_b_string_ref") ||
			alEqual(lbl, "rt_alloc") ||
			alEqual(lbl, "rt_alloc_slow") ||
			alEqual(lbl, "rt_alloc_big") ||
			alEqual(lbl, "rt_add2") ||
			alEqual(lbl, "rt_sub2") ||
			alEqual(lbl, "rt_mul2") ||
			alEqual(lbl, "rt_div2") ||
			alEqual(lbl, "rt_add2_fold") ||
			alEqual(lbl, "rt_sub2_fold") ||
			alEqual(lbl, "rt_mul2_fold") ||
			alEqual(lbl, "rt_mod2") ||
			alEqual(lbl, "rt_neg") ||
			alEqual(lbl, "rt_cmp") ||
			alEqual(lbl, "rt_b_lt") ||
			alEqual(lbl, "rt_b_gt") ||
			alEqual(lbl, "rt_b_le") ||
			alEqual(lbl, "rt_b_ge") ||
			alEqual(lbl, "rt_b_num_eq") ||
			alEqual(lbl, "rt_b_at") ||
			alEqual(lbl, "rt_rem_slot") ||
			alEqual(lbl, "rt_b_bytes_skip_ws") ||
			alEqual(lbl, "rt_b_bytes_scan_atom") ||
			alEqual(lbl, "rt_b_bytes_find_byte") ||
			alEqual(lbl, "rt_b_error")))
}

// True if `ins` reads NZCV flags.
func xaBeA64CcswReadsFlagsP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("bcond"), alSym("bcond-far"), alSym("cset"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("ccmp-i"), alSym("fcsel-d"):
		return true
	default:
		return nil
	}
}

// Check whether straight-line `xs` reads `x16` or `x17` before defining it, or reads NZCV before defining it.
func xaBeA64CcswSetupOkP(xs any, d16 any, d17 any, df any) any {
	if (xs == nil) {
		return true
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((!alTruthy(df)) && alTruthy(xaBeA64CcswReadsFlagsP(ins))) {
			return nil
		} else if ((!alTruthy(d16)) && (!(alTruthy(xaBeA64PeepNotReadsGprP(ins, 16))))) {
			return nil
		} else if ((!alTruthy(d17)) && (!(alTruthy(xaBeA64PeepNotReadsGprP(ins, 17))))) {
			return nil
		} else {
			return xaBeA64CcswSetupOkP(
				alTail(xs),
				alOr(d16, func() any { return xaBeA64PeepKillsGprP(ins, 16) }),
				alOr(d17, func() any { return xaBeA64PeepKillsGprP(ins, 17) }),
				alOr(df, func() any { return xaBeA64PeepFlagSinkP(op) }),
			)
		}
	}
}

// Split a cold block starting right after `(lbl L_cold)` into a cold-block spec:
// - `(list 'trap lbl setup callee rest-after bl-ins)` for noreturn trap blocks, or
// - `(list 'cold lbl setup callee post term-ins uses-fp-p rest-after bl-ins)` for single cold-call blocks, or nil
// (`bl-ins` the original call instruction, re-emitted as the same object; `callee` is it while parsing).
func xaBeA64CcswParseColdBlk(lbl any, xs any, seenBl any, setupRev any, callee any, postRev any, usesFp any, k any) any {
	if ((xs == nil) || (k > 26)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if alEq(op, alSym("lbl")) {
			return nil
		} else if ((!alTruthy(seenBl)) && alEq(op, alSym("bl"))) {
			tgt := nth(1, ins)
			if ((!alTruthy(usesFp)) &&
				alTruthy(xaBeA64PeepNoreturnTrapP(tgt)) &&
				pairp(r1) &&
				alEq(alHead(alHead(r1)), alSym("brk"))) {
				if alTruthy(xaBeA64CcswSetupOkP(reverse(setupRev), nil, nil, nil)) {
					return []any{alSym("trap"), lbl, reverse(setupRev), tgt, alTail(r1), ins}
				} else {
					return nil
				}
			} else if alTruthy(xaBeA64CcswColdCalleeP(tgt)) {
				setup := reverse(setupRev)
				if alTruthy(xaBeA64CcswSetupOkP(setup, nil, nil, nil)) {
					return xaBeA64CcswParseColdBlk(lbl, r1, true, setup, ins, nil, usesFp, alWrap((k + 1)))
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if (alTruthy(seenBl) && alEq(op, alSym("b")) && alTruthy(xaBeA64PeepLocalLblP(nth(1, ins)))) {
			return []any{alSym("cold"), lbl, setupRev, nth(1, callee), reverse(postRev), ins, usesFp, r1, callee}
		} else if (alTruthy(seenBl) &&
			alEqual(ins, []any{alSym("mov-rr"), 31, 29}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("ldp-post"), 29, 30, 31, 2}) &&
			pairp(alTail(r1)) &&
			(alEq(alHead(nth(1, r1)), alSym("ret")) ||
				(alEq(alHead(nth(1, r1)), alSym("b")) &&
					(!(alTruthy(xaBeA64PeepLocalLblP(nth(1, nth(1, r1))))))))) {
			return []any{
				alSym("cold"),
				lbl,
				setupRev,
				nth(1, callee),
				reverse(postRev),
				nth(1, r1),
				usesFp,
				alTail(alTail(r1)),
				callee,
			}
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("bl"), alSym("blr"), alSym("br"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("brk"), alSym("svc"), alSym("stp-pre"), alSym("ldp-post"):
				return true
			default:
				return nil
			}
		}()) {
			return nil
		} else if (!alTruthy(xaBeA64RcsKnownOpP(op))) {
			return nil
		} else if (alEq(op, alSym("adr-lbl")) && alTruthy(xaBeA64PeepLocalLblP(nth(2, ins)))) {
			return nil
		} else if (alTruthy(seenBl) &&
			alEq(op, alSym("ldur-x")) &&
			alEqual(nth(2, ins), 29) &&
			(nth(1, ins) >= 19) &&
			(nth(1, ins) <= 25)) {
			return xaBeA64CcswParseColdBlk(lbl, r1, true, setupRev, callee, postRev, usesFp, alWrap((k + 1)))
		} else if (alTruthy(seenBl) &&
			alEq(op, alSym("ldp-off")) &&
			alEqual(nth(3, ins), 29) &&
			(nth(1, ins) >= 19) &&
			(nth(1, ins) <= 25) &&
			(nth(2, ins) >= 19) &&
			(nth(2, ins) <= 25)) {
			return xaBeA64CcswParseColdBlk(lbl, r1, true, setupRev, callee, postRev, usesFp, alWrap((k + 1)))
		} else if alTruthy(xaBeA64RcsUsesFpSpLrP(ins)) {
			if (((alEq(op, alSym("stur-x")) || alEq(op, alSym("ldur-x"))) &&
					alEqual(nth(2, ins), 29) &&
					(nth(3, ins) < -8) &&
					(nth(1, ins) < 29)) ||
				((alEq(op, alSym("stp-off")) || alEq(op, alSym("ldp-off"))) &&
					alEqual(nth(3, ins), 29) &&
					(nth(4, ins) < -1) &&
					(nth(1, ins) < 29) &&
					(nth(2, ins) < 29))) {
				return xaBeA64CcswParseColdBlk(
					lbl,
					r1,
					seenBl,
					func() any { if alTruthy(seenBl) { return setupRev }; return alCons(ins, setupRev) }(),
					callee,
					func() any { if alTruthy(seenBl) { return alCons(ins, postRev) }; return postRev }(),
					true,
					alWrap((k + 1)),
				)
			} else {
				return nil
			}
		} else {
			if ((!alTruthy(seenBl)) && (!((alShr(xaBeA64PeepLiveUd(ins, 0, 0, nil), 29) & 66584576) == 0))) {
				return nil
			} else {
				return xaBeA64CcswParseColdBlk(
					lbl,
					r1,
					seenBl,
					func() any { if alTruthy(seenBl) { return setupRev }; return alCons(ins, setupRev) }(),
					callee,
					func() any { if alTruthy(seenBl) { return alCons(ins, postRev) }; return postRev }(),
					usesFp,
					alWrap((k + 1)),
				)
			}
		}
	}
}

// Skip a canonical framed hot epilogue `0..8 cs restores; mov sp,x29; ldp x29,x30; (ret | b ext)`,
// returning `(cons term-ins tail)` or nil.
func xaBeA64CcswMatchHotEpi(xs any, nrest any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((nrest < 8) &&
			alEq(op, alSym("ldur-x")) &&
			alEqual(nth(2, ins), 29) &&
			(nth(3, ins) < 0) &&
			(nth(1, ins) >= 19) &&
			(nth(1, ins) <= 25)) {
			return xaBeA64CcswMatchHotEpi(alTail(xs), alWrap((nrest + 1)))
		} else if ((nrest < 8) &&
			alEq(op, alSym("ldp-off")) &&
			alEqual(nth(3, ins), 29) &&
			(nth(4, ins) < 0) &&
			(nth(1, ins) >= 19) &&
			(nth(1, ins) <= 25) &&
			(nth(2, ins) >= 19) &&
			(nth(2, ins) <= 25)) {
			return xaBeA64CcswMatchHotEpi(alTail(xs), alWrap((nrest + 1)))
		} else if (alEqual(ins, []any{alSym("mov-rr"), 31, 29}) &&
			pairp(alTail(xs)) &&
			alEqual(nth(1, xs), []any{alSym("ldp-post"), 29, 30, 31, 2}) &&
			pairp(alTail(alTail(xs))) &&
			alTruthy(func() any {
				tm := nth(2, xs)
				return (alEq(alHead(tm), alSym("ret")) ||
					(alEq(alHead(tm), alSym("b")) && (!(alTruthy(xaBeA64PeepLocalLblP(nth(1, tm)))))))
			}())) {
			return alCons(nth(2, xs), alTail(alTail(alTail(xs))))
		} else {
			return nil
		}
	}
}

// Partition `rest` into hot items (ordinary insns + `'epi-term` stripped epilogues + `'cold-blk` specs),
// returning `(list ok-p items-rev n-cold any-cold-fp)` or `(list nil nil 0 nil)`.
func xaBeA64CcswPartition(xs any, prevTerm any, nCold any, anyFp any, acc any) any {
	if (xs == nil) {
		return []any{((nCold >= 1) && (nCold <= 12)), reverse(acc), nCold, anyFp}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if (!alTruthy(xaBeA64RcsKnownOpP(op))) {
			return []any{nil, nil, 0, nil}
		} else if (alEq(op, alSym("blr")) ||
			alEq(op, alSym("br")) ||
			alEq(op, alSym("svc")) ||
			alEq(op, alSym("stp-pre")) ||
			alEq(op, alSym("ldp-post"))) {
			return []any{nil, nil, 0, nil}
		} else if (alEq(op, alSym("adr-lbl")) && alTruthy(xaBeA64PeepLocalLblP(nth(2, ins)))) {
			return []any{nil, nil, 0, nil}
		} else if (alTruthy(prevTerm) && alEq(op, alSym("lbl")) && alTruthy(xaBeA64PeepLocalLblP(nth(1, ins)))) {
			cb := xaBeA64CcswParseColdBlk(nth(1, ins), r1, nil, nil, nil, nil, nil, 0)
			if (!(cb == nil)) {
				isTrap := alEq(nth(0, cb), alSym("trap"))
				return xaBeA64CcswPartition(
					func() any { if alTruthy(isTrap) { return nth(4, cb) }; return nth(7, cb) }(),
					true,
					func() any { if alTruthy(isTrap) { return nCold }; return alWrap((nCold + 1)) }(),
					alOr(anyFp, func() any { return alAnd((!alTruthy(isTrap)), func() any { return nth(6, cb) }) }),
					alCons(cb, acc),
				)
			} else {
				return xaBeA64CcswPartition(r1, nil, nCold, anyFp, alCons(ins, acc))
			}
		} else if alEq(op, alSym("bl")) {
			return []any{nil, nil, 0, nil}
		} else if alTruthy(xaBeA64RcsUsesFpSpLrP(ins)) {
			ep := xaBeA64CcswMatchHotEpi(xs, 0)
			if (ep == nil) {
				return []any{nil, nil, 0, nil}
			} else {
				return xaBeA64CcswPartition(alTail(ep), true, nCold, anyFp, alCons(alHead(ep), acc))
			}
		} else {
			pt := (alEq(op, alSym("b")) ||
				alEq(op, alSym("b-far")) ||
				alEq(op, alSym("ret")) ||
				alEq(op, alSym("brk")))
			return xaBeA64CcswPartition(r1, pt, nCold, anyFp, alCons(ins, acc))
		}
	}
}

// Return the exact argument GPR bitmask for known cold slow-path runtime helpers, defaulting conservatively to 255 (`x0..x7`).
func xaBeA64CcswRtArgMask(lbl any) any {
	if alEqual(lbl, "rt_neg") {
		return 1
	} else if (alEqual(lbl, "rt_b_char_code_at") ||
		alEqual(lbl, "rt_b_vec_ref") ||
		alEqual(lbl, "rt_b_string_ref") ||
		alEqual(lbl, "rt_add2") ||
		alEqual(lbl, "rt_sub2") ||
		alEqual(lbl, "rt_mul2") ||
		alEqual(lbl, "rt_div2") ||
		alEqual(lbl, "rt_mod2") ||
		alEqual(lbl, "rt_add2_fold") ||
		alEqual(lbl, "rt_sub2_fold") ||
		alEqual(lbl, "rt_mul2_fold") ||
		alEqual(lbl, "rt_cmp") ||
		alEqual(lbl, "rt_b_lt") ||
		alEqual(lbl, "rt_b_gt") ||
		alEqual(lbl, "rt_b_le") ||
		alEqual(lbl, "rt_b_ge") ||
		alEqual(lbl, "rt_b_num_eq") ||
		alEqual(lbl, "rt_b_at")) {
		return 3
	} else if (alEqual(lbl, "rt_b_bytes_skip_ws") || alEqual(lbl, "rt_b_bytes_scan_atom")) {
		return 7
	} else if alEqual(lbl, "rt_b_bytes_find_byte") {
		return 15
	} else {
		return 255
	}
}

// Collect the 29-bit mask of all GPRs touched across partitioned items (including call argument masks for cold `bl`s).
func xaBeA64CcswItemsMask(items any, callUseM any, mask any) any {
	if (items == nil) {
		return mask
	} else {
		it := alHead(items)
		tag := alHead(it)
		if alEq(tag, alSym("trap")) {
			m1 := xaBeA64CcswInsnsMask(nth(2, it), callUseM, mask)
			return xaBeA64CcswItemsMask(alTail(items), callUseM, (m1 | 1))
		} else if alEq(tag, alSym("cold")) {
			m1 := xaBeA64CcswInsnsMask(nth(2, it), callUseM, mask)
			cm := func() any {
				if ((!(callUseM == nil)) && alHas(callUseM, nth(3, it))) {
					v := alGet(callUseM, nth(3, it))
					if pairp(v) {
						return alHead(v)
					} else {
						return v
					}
				} else {
					return xaBeA64CcswRtArgMask(nth(3, it))
				}
			}()
			m2 := xaBeA64CcswInsnsMask(nth(4, it), callUseM, (m1 | (cm | 1)))
			return xaBeA64CcswItemsMask(alTail(items), callUseM, m2)
		} else {
			ud := xaBeA64PeepLiveUd(it, 0, 0, callUseM)
			m1 := (mask | ((ud & 536870911) | alShr(ud, 29)))
			return xaBeA64CcswItemsMask(alTail(items), callUseM, m1)
		}
	}
}

// Accumulate 29-bit touched GPR mask over a flat instruction list.
func xaBeA64CcswInsnsMask(xs any, callUseM any, mask any) any {
	if (xs == nil) {
		return mask
	} else {
		ud := xaBeA64PeepLiveUd(alHead(xs), 0, 0, callUseM)
		m1 := (mask | ((ud & 536870911) | alShr(ud, 29)))
		return xaBeA64CcswInsnsMask(alTail(xs), callUseM, m1)
	}
}

// Collect leading entry copies `(mov-rr cs arg_r)` (stopping on duplicate `cs`) at start of
// `items`, returning `(cons entry-copy-alist remaining-items)`.
func xaBeA64CcswEntryCopies(items any, acc any) any {
	if (items == nil) {
		return alCons(reverse(acc), nil)
	} else {
		it := alHead(items)
		if (alEq(alHead(it), alSym("mov-rr")) &&
			(nth(1, it) >= 19) &&
			(nth(1, it) <= 25) &&
			(nth(2, it) >= 0) &&
			(nth(2, it) <= 7) &&
			(xaBeA64PeepAlGet(nth(1, it), acc) == nil)) {
			return xaBeA64CcswEntryCopies(alTail(items), alCons(alCons(nth(1, it), nth(2, it)), acc))
		} else {
			return alCons(reverse(acc), items)
		}
	}
}

// Extract sorted list of callee-saved GPR ids `19..25` present in 29-bit mask `m`.
func xaBeA64CcswCsList(m any, r any, acc any) any {
	if (r > 25) {
		return reverse(acc)
	} else if (!((m & alWrap(alShl(1, r))) == 0)) {
		return xaBeA64CcswCsList(m, alWrap((r + 1)), alCons(r, acc))
	} else {
		return xaBeA64CcswCsList(m, alWrap((r + 1)), acc)
	}
}

// Bitmask of non-`x0` argument registers (`x1..x7`) read by leading entry copies in `ec-al`.
// local
func xaBeA64CcswEcSrcMask(ecAl any, m any) any {
	if (ecAl == nil) {
		return m
	} else {
		r := alTail(alHead(ecAl))
		return xaBeA64CcswEcSrcMask(
			alTail(ecAl),
			func() any { if (r >= 1) { return (m | alWrap(alShl(1, r))) }; return m }(),
		)
	}
}

// Pass 1 of register assignment: coalesce `cs -> ec` (`1 <= ec <= 7`, dropped as a NOP) when untouched in `rest-mask`.
// local
func xaBeA64CcswAssignPrefs(csList any, ecAl any, restMask any, usedM any, remapM any) any {
	if (csList == nil) {
		return alCons(usedM, remapM)
	} else {
		cs := alHead(csList)
		ec := xaBeA64PeepAlGet(cs, ecAl)
		ok := ((!(ec == nil)) && (ec >= 1) && (((restMask | usedM) & alWrap(alShl(1, ec))) == 0))
		return xaBeA64CcswAssignPrefs(
			alTail(csList),
			ecAl,
			restMask,
			func() any { if alTruthy(ok) { return (usedM | alWrap(alShl(1, ec))) }; return usedM }(),
			func() any { if alTruthy(ok) { return alPut(remapM, cs, ec) }; return remapM }(),
		)
	}
}

// Pass 2 of register assignment: allocate distinct caller-saved GPRs avoiding `forbid-m` (body + entry-copy sources).
// local
func xaBeA64CcswAssignRest(csList any, forbidM any, usedM any, remapM any) any {
	if (csList == nil) {
		return remapM
	} else if alHas(remapM, alHead(csList)) {
		return xaBeA64CcswAssignRest(alTail(csList), forbidM, usedM, remapM)
	} else {
		tr := xaBeA64RcsPickFree((forbidM | usedM), []any{9, 10, 11, 12, 13, 14, 15, 8, 7, 6, 5, 4, 3, 2, 1})
		if (tr < 0) {
			return nil
		} else {
			return xaBeA64CcswAssignRest(
				alTail(csList),
				forbidM,
				(usedM | alWrap(alShl(1, tr))),
				alPut(remapM, alHead(csList), tr),
			)
		}
	}
}

// Assign distinct unused caller-saved GPRs (`x9..x15, x8..x1`, never `x0`) to each `cs` in `cs-list`,
// coalescing self-moves first and keeping fallback targets disjoint from entry-copy source regs. Returns `remap-m` or nil.
func xaBeA64CcswAssign(csList any, ecAl any, restMask any, usedM any, remapM any) any {
	p1 := xaBeA64CcswAssignPrefs(csList, ecAl, restMask, usedM, remapM)
	return xaBeA64CcswAssignRest(
		csList,
		(restMask | xaBeA64CcswEcSrcMask(ecAl, 0)),
		alHead(p1),
		alTail(p1),
	)
}

// Compute `live_after_bl` for every cold block label in `rest` via exact 29-bit liveness; returns `cold-live-m` or nil
// if any callee-saved reg is live at entry or any caller-saved `x1..x17` is live across a cold `bl`.
func xaBeA64CcswSolveColdLives(rest any, csMask any, csOffM any, coldLblM any, callUseM any, rawMvP any) any {
	irM := xaBeA64RcsMaskSr(rest, csOffM, nil)
	sp := xaBeA64RcsSplitBlksEx(irM, 0, nil, nil, nil, 0, 0, csMask, callUseM, rawMvP, map[any]any{}, nil)
	revBlks := alHead(sp)
	lblM := alTail(sp)
	if (revBlks == nil) {
		return nil
	} else {
		linM := xaBeA64RcsLiveSolve(revBlks, lblM, map[any]any{}, csMask, callUseM, 12)
		if (linM == nil) {
			return nil
		} else {
			e0 := alGet(linM, 0)
			if (!((func() any { if (e0 == nil) { return 0 }; return e0 }() & csMask) == 0)) {
				return nil
			} else {
				return xaBeA64CcswExtractBlLives(revBlks, lblM, linM, csMask, coldLblM, callUseM, map[any]any{})
			}
		}
	}
}

// Walk one reversed cold block backward from `lout` to find the exact 29-bit mask live immediately after its `bl`.
func xaBeA64CcswFindBlLive(revInsns any, live any, callUseM any) any {
	if (revInsns == nil) {
		return nil
	} else {
		ins := alHead(revInsns)
		op := alHead(ins)
		if alEq(op, alSym("bl")) {
			return live
		} else if (alEq(op, alSym("ldp-post")) || alEqual(ins, []any{alSym("mov-rr"), 31, 29})) {
			return xaBeA64CcswFindBlLive(alTail(revInsns), live, callUseM)
		} else {
			ud := xaBeA64PeepLiveUd(ins, 469766143, 469762049, callUseM)
			nlive := ((live & (536870911 ^ alShr(ud, 29))) | (ud & 536870911))
			return xaBeA64CcswFindBlLive(alTail(revInsns), nlive, callUseM)
		}
	}
}

// Extract `L_cold -> live_after_bl` for all cold call blocks, failing closed if any `x1..x17` (`262142`) is live after `bl`.
func xaBeA64CcswExtractBlLives(revBlks any, lblM any, linM any, csMask any, coldLblM any, callUseM any, acc any) any {
	if (revBlks == nil) {
		return acc
	} else {
		blk := alHead(revBlks)
		rins := nth(1, blk)
		fwd0 := reverse(rins)
		lbl := func() any { if (pairp(fwd0) && alEq(alHead(alHead(fwd0)), alSym("lbl"))) { return nth(1, alHead(fwd0)) }; return nil }()
		if ((!(lbl == nil)) && alHas(coldLblM, lbl)) {
			bid := nth(0, blk)
			lout := xaBeA64RcsBlkLiveOut(
				nth(4, blk),
				nth(5, blk),
				nth(6, blk),
				alWrap((bid + 1)),
				lblM,
				linM,
				csMask,
				callUseM,
			)
			blLive := xaBeA64CcswFindBlLive(rins, lout, callUseM)
			if ((blLive == nil) || (!((blLive & 262142) == 0))) {
				return nil
			} else {
				return xaBeA64CcswExtractBlLives(
					alTail(revBlks),
					lblM,
					linM,
					csMask,
					coldLblM,
					callUseM,
					alPut(acc, lbl, blLive),
				)
			}
		} else {
			return xaBeA64CcswExtractBlLives(alTail(revBlks), lblM, linM, csMask, coldLblM, callUseM, acc)
		}
	}
}

// Collect local labels of all `'cold` specs into a lookup set.
func xaBeA64CcswColdLblSet(items any, m any) any {
	if (items == nil) {
		return m
	} else {
		it := alHead(items)
		return xaBeA64CcswColdLblSet(
			alTail(items),
			func() any { if alEq(alHead(it), alSym("cold")) { return alPut(m, nth(1, it), true) }; return m }(),
		)
	}
}

// Build a list of `(cons remapped-reg slot-off)` for live regs in `cs-list` starting at `off0` (stepping by -8).
func xaBeA64CcswSlotPairs(csList any, liveM any, remapM any, off any, acc any) any {
	if (csList == nil) {
		return alCons(reverse(acc), off)
	} else {
		r := alHead(csList)
		if (!((liveM & alWrap(alShl(1, r))) == 0)) {
			return xaBeA64CcswSlotPairs(
				alTail(csList),
				liveM,
				remapM,
				alWrap((off - 8)),
				alCons(alCons(alGet(remapM, r), off), acc),
			)
		} else {
			return xaBeA64CcswSlotPairs(alTail(csList), liveM, remapM, off, acc)
		}
	}
}

// Emit `(stur-x r 29 off)` for every `(r . off)` pair onto reversed accumulator `acc`.
func xaBeA64CcswEmitSaves(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		return xaBeA64CcswEmitSaves(
			alTail(pairs),
			alCons([]any{alSym("stur-x"), alHead(p), 29, alTail(p)}, acc),
		)
	}
}

// Emit `(ldur-x r 29 off)` for every `(r . off)` pair onto reversed accumulator `acc`.
func xaBeA64CcswEmitLoads(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		return xaBeA64CcswEmitLoads(
			alTail(pairs),
			alCons([]any{alSym("ldur-x"), alHead(p), 29, alTail(p)}, acc),
		)
	}
}

// Emit `k` nil initializations `(stur-x 16 29 off)` starting at `off` (stepping by -8) onto reversed `acc`.
func xaBeA64CcswEmitNils(k any, off any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaBeA64CcswEmitNils(
			alWrap((k - 1)),
			alWrap((off - 8)),
			alCons([]any{alSym("stur-x"), 16, 29, off}, acc),
		)
	}
}

// Substitute `remap-m` across a forward instruction list onto reversed accumulator `acc` (dropping self-moves).
func xaBeA64CcswSubstList(xs any, remapM any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		rw := xaBeA64RcsSubstIns(alHead(xs), remapM)
		return xaBeA64CcswSubstList(
			alTail(xs),
			remapM,
			func() any { if alEq(rw, alSym("drop")) { return acc }; return alCons(rw, acc) }(),
		)
	}
}

// Emit one Case-A cold-call bridge block (with counted GC header/nil-fills when `counted-p`) onto reversed `acc`.
func xaBeA64CcswEmitBridgeA(cb any, fr any, csGc any, csRaw any, remapM any, liveAfter any, acc any) any {
	lbl := nth(1, cb)
	setup := nth(2, cb)
	callee := nth(3, cb)
	post := nth(4, cb)
	term := nth(5, cb)
	countedP := xaBeA64FrCountedP(fr)
	nTot := func() any { if alTruthy(countedP) { return xaBeA64FrNTot(fr) }; return 0 }()
	gcPr := func() any { if alTruthy(countedP) { return xaBeA64CcswSlotPairs(csGc, liveAfter, remapM, -16, nil) }; return alCons(nil, -16) }()
	gcSaves := alHead(gcPr)
	nGcUsed := xaListLen(gcSaves)
	nNil := func() any { if alTruthy(countedP) { return alWrap((nTot - nGcUsed)) }; return 0 }()
	rawOff0 := alWrap((-16 - alWrap((8 * nTot))))
	rawPr := xaBeA64CcswSlotPairs(csRaw, liveAfter, remapM, rawOff0, nil)
	rawSaves := alHead(rawPr)
	totSlots := alWrap((nTot + xaListLen(rawSaves)))
	frameSz := xaBeA64AlignUp(alWrap((8 + alWrap((8 * totSlots)))), 16)
	a0 := alCons([]any{alSym("sub-i"), 31, 31, frameSz}, alCons([]any{alSym("mov-rr"), 29, 31}, alCons([]any{alSym("stp-pre"), 29, 30, 31, -2}, alCons([]any{alSym("lbl"), lbl}, acc))))
	a1 := func() any { if (nTot > 0) { return alCons([]any{alSym("stur-x"), 16, 29, -8}, alCons([]any{alSym("movz"), 16, nTot, 0}, a0)) }; return alCons([]any{alSym("stur-x"), 31, 29, -8}, a0) }()
	a2 := xaBeA64CcswEmitSaves(gcSaves, a1)
	__th_1 := func() any { if (nNil > 0) { return xaBeA64CcswEmitNils(nNil, alTail(gcPr), alCons([]any{alSym("movz"), 16, 7, 0}, a2)) }; return a2 }()
	__th_2 := xaBeA64CcswEmitSaves(rawSaves, __th_1)
	__th_3 := xaBeA64CcswSubstList(setup, remapM, __th_2)
	__th_4 := alCons(xaBeA64CcswBl(cb, 8), __th_3)
	__th_5 := xaBeA64CcswEmitLoads(gcSaves, __th_4)
	__th_6 := xaBeA64CcswEmitLoads(rawSaves, __th_5)
	__th_7 := xaBeA64CcswSubstList(post, remapM, __th_6)
	__th_8 := alCons([]any{alSym("mov-rr"), 31, 29}, __th_7)
	__th_9 := alCons([]any{alSym("ldp-post"), 29, 30, 31, 2}, __th_8)
	return alCons(term, __th_9)
}

// The call instruction of cold-block spec `cb`: its original object (element `k`) when kept, else a fresh
// `bl callee` (the dump evidence binds calls by object identity).
func xaBeA64CcswBl(cb any, k any) any {
	o := func() any { if (xaListLen(cb) > k) { return nth(k, cb) }; return nil }()
	if pairp(o) {
		return o
	} else {
		return []any{alSym("bl"), nth(3, cb)}
	}
}

// Emit all partitioned hot items and cold bridges onto reversed accumulator `acc`.
func xaBeA64CcswEmitItems(items any, fr any, pro any, anyFp any, csGc any, csRaw any, remapM any, coldLiveM any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		tag := alHead(it)
		if alEq(tag, alSym("trap")) {
			a0 := xaBeA64CcswSubstList(nth(2, it), remapM, alCons([]any{alSym("lbl"), nth(1, it)}, acc))
			a1 := alCons([]any{alSym("brk"), 0}, alCons(xaBeA64CcswBl(it, 5), alCons([]any{alSym("mov-rr"), 29, 31}, alCons([]any{alSym("stp-pre"), 29, 30, 31, -2}, a0))))
			return xaBeA64CcswEmitItems(alTail(items), fr, pro, anyFp, csGc, csRaw, remapM, coldLiveM, a1)
		} else if alEq(tag, alSym("cold")) {
			if alTruthy(anyFp) {
				a0 := xaRevPrepend(pro, alCons([]any{alSym("lbl"), nth(1, it)}, acc))
				a1 := xaRevPrepend(nth(2, it), a0)
				a2 := alCons(xaBeA64CcswBl(it, 8), a1)
				a3 := xaRevPrepend(nth(4, it), a2)
				a4 := alCons(nth(5, it), alCons([]any{alSym("ldp-post"), 29, 30, 31, 2}, alCons([]any{alSym("mov-rr"), 31, 29}, a3)))
				return xaBeA64CcswEmitItems(alTail(items), fr, pro, anyFp, csGc, csRaw, remapM, coldLiveM, a4)
			} else {
				a1 := xaBeA64CcswEmitBridgeA(it, fr, csGc, csRaw, remapM, alGet(coldLiveM, nth(1, it)), acc)
				return xaBeA64CcswEmitItems(alTail(items), fr, pro, anyFp, csGc, csRaw, remapM, coldLiveM, a1)
			}
		} else {
			rw := func() any { if (alLen(remapM) == 0) { return it }; return xaBeA64RcsSubstIns(it, remapM) }()
			return xaBeA64CcswEmitItems(
				alTail(items),
				fr,
				pro,
				anyFp,
				csGc,
				csRaw,
				remapM,
				coldLiveM,
				func() any { if alEq(rw, alSym("drop")) { return acc }; return alCons(rw, acc) }(),
			)
		}
	}
}

// Cold-call frameless hot-path shrink-wrapping: when a framed function's ONLY calls are cold slow-path runtime helpers
// (`rt_b_vec_ref`, `rt_b_char_code_at`, `rt_alloc`, `rt_add2`, etc.) or noreturn traps and its hot path uses zero
// stack slots, strip the function prologue/epilogue completely, remap callee-saved `x19..x25` into free caller-saved
// GPRs on the hot path, and materialize counted GC-safe bridge frames strictly inside each cold call block.
func xaBeA64ColdCallSwEx(ir any, fr any, cloSelfVids any, hasFpGetP any, callUseM any, rawMvP any, cmod any) any {
	if ((ir == nil) ||
		alTruthy(xaBeA64FrFramelessP(fr)) ||
		(!(xaBeA64FrProfFid(fr) == nil)) ||
		alTruthy(xaBeA64FrHasSimd(fr)) ||
		(!(xaBeA64FrSavedFpsave(fr) == nil)) ||
		(xaBeA64FrAllocaBase(fr) < 0) ||
		alTruthy(hasFpGetP) ||
		alTruthy(xaCmodSandboxP(cmod)) ||
		(xaBeA64FrTotBelow(fr) > 4095) ||
		(xaBeA64FrNTot(fr) > 24)) {
		return ir
	} else {
		sp := xaBeA64SwSplitPro(ir, 0, nil, nil, nil, nil, 0, 0)
		if ((sp == nil) || (!(nth(3, sp) == 0))) {
			return ir
		} else {
			prePro := nth(0, sp)
			pro := nth(1, sp)
			rest := nth(2, sp)
			part := xaBeA64CcswPartition(rest, nil, 0, nil, nil)
			ue1617 := func() any { if alTruthy(nth(0, part)) { return alOr(xaBeA64PeepRegUeP(rest, 16, true), func() any { return xaBeA64PeepRegUeP(rest, 17, true) }) }; return true }()
			if (alTruthy(ue1617) || (!(alTruthy(nth(0, part))))) {
				return ir
			} else {
				items := nth(1, part)
				anyFp := nth(3, part)
				allMask := xaBeA64CcswItemsMask(items, callUseM, 0)
				csUsed := xaBeA64CcswCsList(allMask, 19, nil)
				if (alTruthy(anyFp) && (!(csUsed == nil))) {
					return ir
				} else if (csUsed == nil) {
					return xaAppendFast(
						prePro,
						xaBeA64CcswEmitItems(items, fr, pro, anyFp, nil, nil, map[any]any{}, map[any]any{}, nil),
					)
				} else {
					countedP := xaBeA64FrCountedP(fr)
					csGc := func() any { if alTruthy(countedP) { return xaBeA64CcswCsList((allMask & 7864320), 19, nil) }; return nil }()
					csRaw := func() any { if alTruthy(countedP) { return xaBeA64CcswCsList((allMask & 58720256), 23, nil) }; return csUsed }()
					ecPr := xaBeA64CcswEntryCopies(items, nil)
					restMask := xaBeA64CcswItemsMask(
						alTail(ecPr),
						callUseM,
						func() any { if pairp(cloSelfVids) { return 512 }; return 0 }(),
					)
					remapM := func() any { if (alTruthy(countedP) && (xaListLen(csGc) > xaBeA64FrNTot(fr))) { return nil }; return xaBeA64CcswAssign(csUsed, alHead(ecPr), restMask, 0, map[any]any{}) }()
					if (remapM == nil) {
						return ir
					} else {
						rawOffs := xaAppendFast(xaBeA64FrSavedRawOffs(fr), xaBeA64FrSavedRawsave(fr))
						sb := xaBeA64RcsBuildSaved(rawOffs, nil, map[any]any{}, 0)
						csOffM := nth(1, sb)
						csMask := (allMask & 66584576)
						coldLblM := xaBeA64CcswColdLblSet(items, map[any]any{})
						coldLiveM := xaBeA64CcswSolveColdLives(rest, csMask, csOffM, coldLblM, callUseM, rawMvP)
						if (coldLiveM == nil) {
							return ir
						} else {
							return xaAppendFast(
								prePro,
								xaBeA64CcswEmitItems(items, fr, pro, nil, csGc, csRaw, remapM, coldLiveM, nil),
							)
						}
					}
				}
			}
		}
	}
}

// Legacy wrapper for `xa-be-a64-cold-call-sw-ex` (`raw-mv-p = nil`).
func xaBeA64ColdCallSw(ir any, fr any, cloSelfVids any, hasFpGetP any, callUseM any, cmod any) any {
	return xaBeA64ColdCallSwEx(ir, fr, cloSelfVids, hasFpGetP, callUseM, nil, cmod)
}

// Early-exit AArch64 prologue shrink-wrapping: hoists pure entry checks, temp-renamed checks (`x10..x15, x8`),
// framed-target prefix branches, direct/1-hop-split/2-way/inverted-split early exits, and pure entry loops above
// `stp x29, x30, [sp, #-16]!` while keeping exact 16-byte `sp` alignment and `BTBL` backtraces on trap stubs.
func xaBeA64ShrinkWrap(ir any, fr any, noguardP any, hasFpGetP any, cmod any) any {
	if ((ir == nil) ||
		alTruthy(xaBeA64FrFramelessP(fr)) ||
		(!(xaBeA64FrProfFid(fr) == nil)) ||
		(xaBeA64FrAllocaBase(fr) < 0) ||
		alTruthy(hasFpGetP) ||
		alTruthy(xaCmodSandboxP(cmod))) {
		return alCons(ir, cmod)
	} else {
		sp := xaBeA64SwSplitPro(ir, 0, nil, nil, nil, nil, 0, 0)
		if (sp == nil) {
			return alCons(ir, cmod)
		} else {
			prePro := nth(0, sp)
			pro := nth(1, sp)
			rest := nth(2, sp)
			spillM := nth(3, sp)
			forbidWm := (536608768 | spillM)
			proLen := xaListLen(pro)
			allowSplit := (proLen <= 16)
			mayPloop := alAnd(
				(spillM == 0),
				func() any {
					return alAnd(
						allowSplit,
						func() any {
							return alAnd(
								pairp(rest),
								func() any {
									return alAnd(
										alEq(alHead(alHead(rest)), alSym("lbl")),
										func() any {
											return xaBeA64PeepLocalLblP(alHead(alTail(alHead(rest))))
										},
									)
								},
							)
						},
					)
				},
			)
			ploopSc := func() any {
				if alTruthy(mayPloop) {
					hdr := alHead(alTail(alHead(rest)))
					return xaBeA64SwScanPureLoop(
						alTail(rest),
						hdr,
						0,
						alPut(map[any]any{}, hdr, true),
						nil,
						[]any{alHead(rest)},
					)
				} else {
					return nil
				}
			}()
			candM := func() any { if (!(ploopSc == nil)) { return nil }; return xaBeA64SwPrefixCands(rest, map[any]any{}, map[any]any{}, forbidWm, nil, nil, nil, nil) }()
			if ((ploopSc == nil) && (candM == nil)) {
				return alCons(ir, cmod)
			} else {
				epiLblM := xaBeA64SwCollectEpiLbls(rest, map[any]any{})
				allExitM := xaBeA64SwCollectAllExits(rest, epiLblM, map[any]any{})
				ex2M := func() any { if alTruthy(allowSplit) { return xaBeA64SwCollectExit2s(rest, allExitM, epiLblM, allExitM) }; return allExitM }()
				ue1617 := xaBeA64PeepRegs1617UeLoop(rest, nil, nil, 0)
				x16Ok := ((ue1617 & 1) == 0)
				x17Ok := ((ue1617 & 2) == 0)
				ploop := func() any { if (!(ploopSc == nil)) { return xaBeA64SwTryPureLoop(prePro, pro, rest, ex2M, x16Ok, x17Ok, cmod) }; return nil }()
				if (!(ploop == nil)) {
					return ploop
				} else {
					candM1 := func() any { if (candM == nil) { return xaBeA64SwPrefixCands(rest, map[any]any{}, map[any]any{}, forbidWm, nil, nil, nil, nil) }; return candM }()
					if (candM1 == nil) {
						return alCons(ir, cmod)
					} else {
						es := xaBeA64SwScanExits(
							rest,
							rest,
							candM1,
							epiLblM,
							ex2M,
							allowSplit,
							x16Ok,
							x17Ok,
							nil,
							map[any]any{},
							map[any]any{},
							map[any]any{},
						)
						cleanM := nth(0, es)
						refM := nth(1, es)
						fallM := nth(2, es)
						if (alLen(cleanM) == 0) {
							return alCons(ir, cmod)
						} else {
							st := []any{rest, cleanM, allowSplit, x16Ok, x17Ok, proLen}
							cut := xaBeA64SwScanPrefixR6(
								rest,
								st,
								map[any]any{},
								map[any]any{},
								nil,
								forbidWm,
								0,
								0,
								nil,
								0,
								nil,
								nil,
								nil,
								nil,
								nil,
							)
							if (cut == nil) {
								return alCons(ir, cmod)
							} else {
								restores := nth(1, cut)
								rem0 := nth(2, cut)
								joinLbl := nth(3, cut)
								joinOrig := nth(4, cut)
								remLbl := func() any { if (pairp(rem0) && alEq(alHead(alHead(rem0)), alSym("lbl"))) { return nth(1, alHead(rem0)) }; return nil }()
								flp := func() any { if (!(remLbl == nil)) { return xaCmodLabel(".Lswf_", cmod) }; return alCons(nil, cmod) }()
								fallLbl := alHead(flp)
								cmod0 := alTail(flp)
								rw := xaBeA64SwRewritePfx(
									reverse(nth(0, cut)),
									pro,
									remLbl,
									fallLbl,
									restores,
									rest,
									map[any]any{},
									map[any]any{},
									cmod0,
									nil,
									nil,
								)
								pfxRw := nth(0, rw)
								stubs := nth(1, rw)
								hrefM := nth(2, rw)
								cmod1 := nth(3, rw)
								proWithFl := func() any { if (fallLbl == nil) { return pro }; return alCons([]any{alSym("lbl"), fallLbl}, pro) }()
								restores1 := xaBeA64SwPruneRestores(restores, rem0, nil)
								if (!(joinLbl == nil)) {
									lp := xaCmodLabel(".Lswb_", cmod1)
									blbl := alHead(lp)
									cmod2 := alTail(lp)
									tail0 := func() any { if (stubs == nil) { return rem0 }; return xaAppendFast(rem0, stubs) }()
									afterPro := xaAppendFast(
										restores1,
										alCons([]any{alSym("b"), blbl}, xaAppendFast(joinOrig, alCons([]any{alSym("lbl"), blbl}, tail0))),
									)
									ir1 := xaAppendFast(prePro, xaAppendFast(pfxRw, xaAppendFast(proWithFl, afterPro)))
									return alCons(ir1, cmod2)
								} else {
									deadM := xaBeA64SwDeadLbls(mapKeys(hrefM), hrefM, refM, fallM, cleanM, map[any]any{})
									rem1 := func() any { if (alLen(deadM) > 0) { return xaBeA64SwDropDeadExits(rem0, deadM, nil, nil) }; return rem0 }()
									tail := func() any { if (stubs == nil) { return rem1 }; return xaAppendFast(rem1, stubs) }()
									body1 := func() any { if (restores1 == nil) { return tail }; return xaAppendFast(restores1, tail) }()
									ir1 := xaAppendFast(prePro, xaAppendFast(pfxRw, xaAppendFast(proWithFl, body1)))
									return alCons(ir1, cmod1)
								}
							}
						}
					}
				}
			}
		}
	}
}

// Allocate one direct string alias label (`xjtb_*`) for an edge-copy-free jump-table target block.
func xaBeA64JtblRegBref(bref0 any, airFn any, ctx0 any, jmap any, cmod any) any {
	bjoinM := alAt(ctx0, 9)
	bref := func() any { if (bjoinM == nil) { return bref0 }; return xaBeA64ResolveBref(bref0, bjoinM, 6) }()
	dstBid := alGet(alAt(ctx0, 7), xaAirVOpArg1(bref))
	if ((dstBid == nil) ||
		alHas(jmap, dstBid) ||
		alTruthy(xaBeA64EdgeHasConstP(xaAirVOpArg2(bref))) ||
		pairp(xaBeA64BrefEdgeMovs(bref, airFn, ctx0))) {
		return alCons(jmap, cmod)
	} else {
		lp := xaCmodNextId(cmod)
		cm1 := alTail(lp)
		lbl := xaObjSym("xjtb_", alHead(lp), cm1)
		return alCons(alPut(jmap, dstBid, lbl), cm1)
	}
}

// Register direct jump-table block labels for all arms of one dense switch.
func xaBeA64JtblRegArms(arms any, airFn any, ctx0 any, jmap any, cmod any) any {
	if (arms == nil) {
		return alCons(jmap, cmod)
	} else {
		r := xaBeA64JtblRegBref(xaAirVOpArg2(alHead(arms)), airFn, ctx0, jmap, cmod)
		return xaBeA64JtblRegArms(alTail(arms), airFn, ctx0, alHead(r), alTail(r))
	}
}

// Scan a function's blocks once to assign direct string labels to edge-copy-free jump-table target blocks.
func xaBeA64CollectJtblBlks(blks any, i any, n any, airFn any, ctx0 any, jmap any, cmod any) any {
	if (i >= n) {
		return alCons(jmap, cmod)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		if ((!(tm == nil)) && alEqual(xaBeA64OpStr(xaAirTermOp(tm)), "switch")) {
			jinfo := xaBeA64SwitchJtblInfo(xaAirTermArgs(tm), xaAirFnValtbl(airFn))
			if (jinfo == nil) {
				return xaBeA64CollectJtblBlks(blks, alWrap((i + 1)), n, airFn, ctx0, jmap, cmod)
			} else {
				r1 := xaBeA64JtblRegBref(nth(5, jinfo), airFn, ctx0, jmap, cmod)
				r2 := xaBeA64JtblRegArms(nth(4, jinfo), airFn, ctx0, alHead(r1), alTail(r1))
				return xaBeA64CollectJtblBlks(blks, alWrap((i + 1)), n, airFn, ctx0, alHead(r2), alTail(r2))
			}
		} else {
			return xaBeA64CollectJtblBlks(blks, alWrap((i + 1)), n, airFn, ctx0, jmap, cmod)
		}
	}
}

// Scan emitted block order for cold single-GPR 0-FP `ret` blocks that can share a framed epilogue
// without adding branches to any hot return path. Returns `(host-bid . cold-map)` or nil.
func xaBeA64FindSharedEpi(ord any, blks any, rets any, valtbl any, hotBid any, firstCold any, coldM any) any {
	if (ord == nil) {
		host := func() any { if (!(hotBid == nil)) { return hotBid }; return firstCold }()
		nc := alLen(coldM)
		if ((!(host == nil)) && (((!(hotBid == nil)) && (nc >= 1)) || (nc >= 2))) {
			return alCons(host, coldM)
		} else {
			return nil
		}
	} else {
		bid := alHead(ord)
		blk := xaAirVBlkAt(blks, bid)
		tm := xaAirBlkTerm(blk)
		if ((!(tm == nil)) && alEqual(xaBeA64OpStr(xaAirTermOp(tm)), "ret")) {
			part := xaBeA64PartitionRetArgs(xaAirTermArgs(tm), rets, valtbl, nil, nil)
			if ((alTail(part) == nil) && (xaListLen(alHead(part)) <= 1)) {
				coldP := xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")
				if alTruthy(coldP) {
					return xaBeA64FindSharedEpi(
						alTail(ord),
						blks,
						rets,
						valtbl,
						hotBid,
						func() any { if (firstCold == nil) { return bid }; return firstCold }(),
						alPut(coldM, bid, true),
					)
				} else {
					return xaBeA64FindSharedEpi(
						alTail(ord),
						blks,
						rets,
						valtbl,
						func() any { if (hotBid == nil) { return bid }; return hotBid }(),
						firstCold,
						coldM,
					)
				}
			} else {
				return xaBeA64FindSharedEpi(alTail(ord), blks, rets, valtbl, hotBid, firstCold, coldM)
			}
		} else {
			return xaBeA64FindSharedEpi(alTail(ord), blks, rets, valtbl, hotBid, firstCold, coldM)
		}
	}
}

// Emit one function's prologue, entry parameter setup, lowered blocks, shared cold epilogue, and cold stubs.
func xaBeA64EmitFnBodyEx(airLFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, fnLblMap any, dataMap any, blkLblMap any, bmap any, useCntM any, bjoinM any, emitOrd any, hasSwP any, cmod1 any, evP any) any {
	fname := xaAirFnName(airLFn)
	fnLbl := xaBeA64FnLbl(fname, fnLblMap)
	fattrs := xaAirFnAttrs(airLFn)
	noguardP := xaAirVHasAttrP(fattrs, "noguard")
	entryAliases := xaBeA64FnEntryAliases(fattrs, nil)
	splanM := xaBeA64SavePlanMap(xaAirRaResSavePlan(raRes), map[any]any{})
	ctx0 := []any{fnLblMap, dataMap, locMap, vmap, fr, raRes, blkLblMap, bmap, useCntM, bjoinM, splanM}
	blks := xaAirFnBlocks(airLFn)
	jres := func() any { if alTruthy(hasSwP) { return xaBeA64CollectJtblBlks(blks, 0, xaAirVNblks(blks), airLFn, ctx0, map[any]any{}, cmod1) }; return alCons(nil, cmod1) }()
	cmod2 := alTail(jres)
	epiHit := func() any {
		if ((!alTruthy(xaBeA64FrFramelessP(fr))) && (xaBeA64FrProfFid(fr) == nil)) {
			return xaBeA64FindSharedEpi(
				emitOrd,
				blks,
				xaAirFnRets(airLFn),
				xaAirFnValtbl(airLFn),
				nil,
				nil,
				map[any]any{},
			)
		} else {
			return nil
		}
	}()
	epiR := func() any { if (epiHit == nil) { return alCons(nil, cmod2) }; return xaCmodLabel(".Lepi_", cmod2) }()
	epiInfo := func() any { if (epiHit == nil) { return nil }; return []any{alHead(epiHit), alHead(epiR), alTail(epiHit)} }()
	noTcP := xaBeA64FnNoTcP(airLFn)
	ctx := []any{
		fnLblMap,
		dataMap,
		locMap,
		vmap,
		fr,
		raRes,
		blkLblMap,
		bmap,
		useCntM,
		bjoinM,
		splanM,
		alHead(jres),
		epiInfo,
		cmod1,
		noTcP,
		evP,
	}
	st0 := []any{nil, nil, xaDwsX64Reset(alTail(epiR))}
	st1 := xaBeA64EmitPrologueOpts(fnLbl, entryAliases, noguardP, fr, st0)
	st2 := xaBeA64EmitEntryParams(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, st1)
	st3 := xaBeA64LowerBlksLoop(emitOrd, airLFn, ctx, st2)
	cold := reverse(nth(1, st3))
	irList := xaRevPrepend(
		nth(0, st3),
		func() any { if alTruthy(evP) { return alCons([]any{alSym("air-mark"), alSym("cold")}, cold) }; return cold }(),
	)
	return alCons(irList, xaDwsA64SaveMap(nth(2, st3), xaDwsX64Map(st3)))
}

// Emit one function's lowered AArch64 IR using default switch and bool-join settings.
func xaBeA64EmitFnBody(airLFn any, raRes any, locMap any, vmap any, fr any, target any, cloSelfVids any, fnLblMap any, dataMap any, blkLblMap any, bmap any, useCntM any, emitOrd any, cmod1 any) any {
	return xaBeA64EmitFnBodyEx(
		airLFn,
		raRes,
		locMap,
		vmap,
		fr,
		target,
		cloSelfVids,
		fnLblMap,
		dataMap,
		blkLblMap,
		bmap,
		useCntM,
		nil,
		emitOrd,
		true,
		cmod1,
		nil,
	)
}

// Scan one AIR-L function's block terminators to check single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
func xaBeA64SvScanBlks(blks any, i any, n any, fnLblMap any, deps any) any {
	if (i >= n) {
		return alCons(true, deps)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		if (tm == nil) {
			return xaBeA64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
		} else {
			top := xaBeA64OpStr(xaAirTermOp(tm))
			targs := xaAirTermArgs(tm)
			if alEqual(top, "ret") {
				if (xaListLen(targs) > 1) {
					return alCons(nil, nil)
				} else {
					return xaBeA64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
				}
			} else if (alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) {
				flbl := xaBeA64FnLbl(xaAirVCalleeName(targs), fnLblMap)
				return xaBeA64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, alCons(flbl, deps))
			} else if alEqual(top, "tailcall.rt") {
				rnm := xaAirVCalleeName(targs)
				if alTruthy(xaBeA64PeepRtSvP(rnm)) {
					return xaBeA64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
				} else {
					return alCons(nil, nil)
				}
			} else if (alEqual(top, "tailcall.clo") || alEqual(top, "h.catch-ret")) {
				return alCons(nil, nil)
			} else {
				return xaBeA64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
			}
		}
	}
}

// Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
// `raw-mv` functions omit `[x28+224]` clears on `ret`, so they never enter `sv-m`.
func xaBeA64SvInitLoop(funcs any, fnLblMap any, svM any, deps any) any {
	if (funcs == nil) {
		return alCons(svM, deps)
	} else {
		fn := alHead(funcs)
		blks := xaAirFnBlocks(fn)
		flbl := xaBeA64FnLbl(xaAirFnName(fn), fnLblMap)
		sr := func() any { if alTruthy(xaAirFnNoSvClearP(fn)) { return alCons(nil, nil) }; return xaBeA64SvScanBlks(blks, 0, xaAirVNblks(blks), fnLblMap, nil) }()
		if alTruthy(alHead(sr)) {
			return xaBeA64SvInitLoop(
				alTail(funcs),
				fnLblMap,
				alPut(svM, flbl, true),
				func() any { if (alTail(sr) == nil) { return deps }; return alCons(alCons(flbl, alTail(sr)), deps) }(),
			)
		} else {
			return xaBeA64SvInitLoop(alTail(funcs), fnLblMap, svM, deps)
		}
	}
}

// Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
func xaBeA64SvDepsOkP(ds any, svM any) any {
	if (ds == nil) {
		return true
	} else if (!(alHas(svM, alHead(ds)))) {
		return nil
	} else {
		return xaBeA64SvDepsOkP(alTail(ds), svM)
	}
}

// One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
func xaBeA64SvPrunePass(deps any, svM any, keep any, chg any) any {
	if (deps == nil) {
		return []any{svM, keep, chg}
	} else {
		ent := alHead(deps)
		flbl := alHead(ent)
		if (!(alHas(svM, flbl))) {
			return xaBeA64SvPrunePass(alTail(deps), svM, keep, chg)
		} else if alTruthy(xaBeA64SvDepsOkP(alTail(ent), svM)) {
			return xaBeA64SvPrunePass(alTail(deps), svM, alCons(ent, keep), chg)
		} else {
			return xaBeA64SvPrunePass(alTail(deps), alDel(svM, flbl), keep, true)
		}
	}
}

// Iterate single-value tailcall pruning to a fixed point.
func xaBeA64SvFixpoint(deps any, svM any) any {
	pr := xaBeA64SvPrunePass(deps, svM, nil, nil)
	if alTruthy(nth(2, pr)) {
		return xaBeA64SvFixpoint(nth(1, pr), nth(0, pr))
	} else {
		return nth(0, pr)
	}
}

// Compute the exact set of module function labels guaranteed to return with `[x28 + 224] == 0`.
func xaBeA64ComputeSvLbls(funcs any, fnLblMap any) any {
	ir := xaBeA64SvInitLoop(funcs, fnLblMap, map[any]any{}, nil)
	if (alTail(ir) == nil) {
		return alHead(ir)
	} else {
		return xaBeA64SvFixpoint(alTail(ir), alHead(ir))
	}
}

// Zero-alloc prescan checking whether `xs` contains any fallthrough `(b L); (lbl L)` or adjacent same-reg reload.
// local
func xaBeA64PeepHasFinalReloadP(xs any, safeSlotMin any, prev any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alEq(op, alSym("b")) &&
			pairp(alTail(xs)) &&
			alEq(alHead(alHead(alTail(xs))), alSym("lbl")) &&
			alEqual(alHead(alTail(ins)), alHead(alTail(alHead(alTail(xs)))))) {
			return true
		} else if ((safeSlotMin < -8) &&
			alEq(op, alSym("ldur-x")) &&
			alEqual(nth(2, ins), 29) &&
			(alHead(alTail(ins)) < 29) &&
			(nth(3, ins) < -8) &&
			(nth(3, ins) >= safeSlotMin) &&
			(!(prev == nil)) &&
			alTruthy(func() any {
				__xar_case_k := alHead(prev)
				switch __xar_case_k {
				case alSym("stur-x"):
					return alEqual(alTail(prev), alTail(ins))
				case alSym("stp-off"):
					return alAnd(
						alEqual(nth(3, prev), 29),
						func() any {
							return func() any {
								off := alWrap((nth(4, prev) * 8))
								rt := alHead(alTail(ins))
								return ((alEqual(nth(3, ins), off) && alEqual(alHead(alTail(prev)), rt)) ||
									(alEqual(nth(3, ins), alWrap((off + 8))) && alEqual(nth(2, prev), rt)))
							}()
						},
					)
				default:
					return nil
				}
			}())) {
			return true
		} else {
			return xaBeA64PeepHasFinalReloadP(alTail(xs), safeSlotMin, ins)
		}
	}
}

// Scan IR once to gather saturated label reference counts, non-fallthrough local labels, and whether any sinkable `mov-rr` exists.
// local
func xaBeA64ScmScan(xs any, prevTerm any, refM any, nfM any, hasCand any) any {
	if (xs == nil) {
		return []any{refM, nfM, hasCand}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			l := alHead(alTail(ins))
			nf1 := func() any { if (alTruthy(prevTerm) && alTruthy(xaBeA64PeepLocalLblP(l))) { return alPut(nfM, l, true) }; return nfM }()
			return xaBeA64ScmScan(alTail(xs), nil, refM, nf1, hasCand)
		case alSym("b"), alSym("b-far"):
			return xaBeA64ScmScan(alTail(xs), true, xaBeA64PeepBumpRef(refM, alHead(alTail(ins))), nfM, hasCand)
		case alSym("br"), alSym("ret"), alSym("brk"):
			return xaBeA64ScmScan(alTail(xs), true, refM, nfM, hasCand)
		case alSym("u64-lbl"), alSym("addr"):
			return xaBeA64ScmScan(alTail(xs), nil, xaBeA64PeepBumpRef(refM, alHead(alTail(ins))), nfM, hasCand)
		case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"):
			return xaBeA64ScmScan(alTail(xs), nil, xaBeA64PeepBumpRef(refM, nth(2, ins)), nfM, hasCand)
		case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("adr-str-x"):
			return xaBeA64ScmScan(alTail(xs), nil, xaBeA64PeepBumpRef(refM, nth(3, ins)), nfM, hasCand)
		case alSym("mov-rr"):
			d := alHead(alTail(ins))
			s := nth(2, ins)
			ok := alOr(
				hasCand,
				func() any {
					return ((d >= 0) &&
						(d <= 28) &&
						(s >= 0) &&
						(s <= 28) &&
						(!(d == s)) &&
						(!(d == 16)) &&
						(!(d == 17)) &&
						(!(s == 16)) &&
						(!(s == 17)))
				},
			)
			return xaBeA64ScmScan(alTail(xs), nil, refM, nfM, ok)
		default:
			return xaBeA64ScmScan(alTail(xs), nil, refM, nfM, hasCand)
		}
	}
}

// Prove GPR bit `dbit` is unconditionally overwritten before any read within `fuel` straight-line fallthrough ops.
// local
func xaBeA64ScmDeadFtP(xs any, dbit any, fuel any) any {
	if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbnz"), alSym("cbz-far"), alSym("cbnz-far"), alSym("tbz"), alSym("tbnz"), alSym("tbz-far"), alSym("tbnz-far"), alSym("bl"), alSym("blr"), alSym("br"), alSym("ret"), alSym("svc"), alSym("brk"):
			return nil
		default:
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			use := (ud & 536870911)
			def_2 := alShr(ud, 29)
			if (!((use & dbit) == 0)) {
				return nil
			} else if (!((def_2 & dbit) == 0)) {
				return true
			} else {
				return xaBeA64ScmDeadFtP(alTail(xs), dbit, alWrap((fuel - 1)))
			}
		}
	}
}

// Match `(mov-rr d s)` followed by 0..4 non-conflicting ops and a conditional branch to a single-pred non-fallthrough label
// where `d` is killed on the fallthrough path; returns the target label or nil.
// local
func xaBeA64ScmMatch(xs any, d any, dbit any, sbit any, refM any, nfM any, insM any, fuel any) any {
	if ((xs == nil) || (fuel < 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bl"), alSym("blr"), alSym("br"), alSym("ret"), alSym("svc"), alSym("brk"):
			return nil
		case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
			isTb := (alEq(op, alSym("tbz")) ||
				alEq(op, alSym("tbz-far")) ||
				alEq(op, alSym("tbnz")) ||
				alEq(op, alSym("tbnz-far")))
			isBc := (alEq(op, alSym("bcond")) || alEq(op, alSym("bcond-far")))
			tgt := func() any { if alTruthy(isTb) { return nth(3, ins) }; return nth(2, ins) }()
			if ((alTruthy(isBc) || (!(alHead(alTail(ins)) == d))) &&
				alTruthy(xaBeA64PeepLocalLblP(tgt)) &&
				alEqual(alGet(refM, tgt), 1) &&
				alHas(nfM, tgt) &&
				(!(alHas(insM, tgt))) &&
				alTruthy(xaBeA64ScmDeadFtP(alTail(xs), dbit, 5))) {
				return tgt
			} else {
				return nil
			}
		default:
			if (fuel == 0) {
				return nil
			} else {
				ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
				use := (ud & 536870911)
				def_2 := alShr(ud, 29)
				if ((((use | def_2) & dbit) == 0) && ((def_2 & sbit) == 0)) {
					return xaBeA64ScmMatch(alTail(xs), d, dbit, sbit, refM, nfM, insM, alWrap((fuel - 1)))
				} else {
					return nil
				}
			}
		}
	}
}

// Collect `(drop-m . ins-m)` maps of hot-path `mov-rr` instructions safe to sink into single-pred cold targets.
// local
func xaBeA64ScmCollect(xs any, idx any, refM any, nfM any, dropM any, insM any) any {
	if (xs == nil) {
		return alCons(dropM, insM)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEq(op, alSym("mov-rr")) {
			d := alHead(alTail(ins))
			s := nth(2, ins)
			if ((d >= 0) &&
				(d <= 28) &&
				(s >= 0) &&
				(s <= 28) &&
				(!(d == s)) &&
				(!(d == 16)) &&
				(!(d == 17)) &&
				(!(s == 16)) &&
				(!(s == 17))) {
				tgt := xaBeA64ScmMatch(alTail(xs), d, xaBeA64PeepGbit(d), xaBeA64PeepGbit(s), refM, nfM, insM, 4)
				if (tgt == nil) {
					return xaBeA64ScmCollect(alTail(xs), alWrap((idx + 1)), refM, nfM, dropM, insM)
				} else {
					return xaBeA64ScmCollect(
						alTail(xs),
						alWrap((idx + 1)),
						refM,
						nfM,
						alPut(dropM, idx, true),
						alPut(insM, tgt, ins),
					)
				}
			} else {
				return xaBeA64ScmCollect(alTail(xs), alWrap((idx + 1)), refM, nfM, dropM, insM)
			}
		} else {
			return xaBeA64ScmCollect(alTail(xs), alWrap((idx + 1)), refM, nfM, dropM, insM)
		}
	}
}

// Rewrite `xs` by dropping sunk `mov-rr` instructions at their original indices and inserting them at their target labels.
// local
func xaBeA64ScmApply(xs any, idx any, dropM any, insM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if alHas(dropM, idx) {
			return xaBeA64ScmApply(alTail(xs), alWrap((idx + 1)), dropM, insM, acc)
		} else if (alEq(alHead(ins), alSym("lbl")) && alHas(insM, alHead(alTail(ins)))) {
			return xaBeA64ScmApply(
				alTail(xs),
				alWrap((idx + 1)),
				dropM,
				insM,
				alCons(alGet(insM, alHead(alTail(ins))), alCons(ins, acc)),
			)
		} else {
			return xaBeA64ScmApply(alTail(xs), alWrap((idx + 1)), dropM, insM, alCons(ins, acc))
		}
	}
}

// Zero-alloc lookahead checking whether a `mov-rr d s` is followed within 0..4 ops by a local conditional branch
// whose fallthrough kills `d`.
// local
func xaBeA64ScmQuickHitP(xs any, d any, dbit any, sbit any, fuel any) any {
	if ((xs == nil) || (fuel < 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bl"), alSym("blr"), alSym("br"), alSym("ret"), alSym("svc"), alSym("brk"):
			return nil
		case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
			isTb := (alEq(op, alSym("tbz")) ||
				alEq(op, alSym("tbz-far")) ||
				alEq(op, alSym("tbnz")) ||
				alEq(op, alSym("tbnz-far")))
			isBc := (alEq(op, alSym("bcond")) || alEq(op, alSym("bcond-far")))
			tgt := func() any { if alTruthy(isTb) { return nth(3, ins) }; return nth(2, ins) }()
			return alAnd(
				alOr(isBc, func() any { return (!(alHead(alTail(ins)) == d)) }),
				func() any {
					return alAnd(xaBeA64PeepLocalLblP(tgt), func() any { return xaBeA64ScmDeadFtP(alTail(xs), dbit, 5) })
				},
			)
		default:
			if (fuel == 0) {
				return nil
			} else {
				ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
				use := (ud & 536870911)
				def_2 := alShr(ud, 29)
				if ((((use | def_2) & dbit) == 0) && ((def_2 & sbit) == 0)) {
					return xaBeA64ScmQuickHitP(alTail(xs), d, dbit, sbit, alWrap((fuel - 1)))
				} else {
					return nil
				}
			}
		}
	}
}

// Zero-alloc prescan checking whether `ir` has any potential cold-branch `mov-rr` candidate before building label maps.
// local
func xaBeA64ScmQuickP(xs any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		if (alEq(alHead(ins), alSym("mov-rr")) &&
			alTruthy(func() any {
				d := alHead(alTail(ins))
				s := nth(2, ins)
				return alAnd(
					(d >= 0),
					func() any {
						return alAnd(
							(d <= 28),
							func() any {
								return alAnd(
									(s >= 0),
									func() any {
										return alAnd(
											(s <= 28),
											func() any {
												return alAnd(
													(!(d == s)),
													func() any {
														return alAnd(
															(!(d == 16)),
															func() any {
																return alAnd(
																	(!(d == 17)),
																	func() any {
																		return alAnd(
																			(!(s == 16)),
																			func() any {
																				return alAnd(
																					(!(s == 17)),
																					func() any {
																						return xaBeA64ScmQuickHitP(alTail(xs), d, xaBeA64PeepGbit(d), xaBeA64PeepGbit(s), 4)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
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
			return true
		} else {
			return xaBeA64ScmQuickP(alTail(xs))
		}
	}
}

// Sink hot-path `mov-rr` instructions across 0..4 non-conflicting ops and a conditional branch into single-predecessor
// non-fallthrough target blocks whenever the destination register is killed on the fallthrough path.
func xaBeA64PeepSinkColdMov(ir any) any {
	if ((ir == nil) || (!alTruthy(xaBeA64ScmQuickP(ir)))) {
		return ir
	} else {
		sc := xaBeA64ScmScan(ir, nil, map[any]any{}, map[any]any{}, nil)
		refM := nth(0, sc)
		nfM := nth(1, sc)
		hasCand := nth(2, sc)
		if ((!alTruthy(hasCand)) || (alLen(nfM) == 0)) {
			return ir
		} else {
			cm := xaBeA64ScmCollect(ir, 0, refM, nfM, map[any]any{}, map[any]any{})
			if (alLen(alHead(cm)) == 0) {
				return ir
			} else {
				return xaBeA64ScmApply(ir, 0, alHead(cm), alTail(cm), nil)
			}
		}
	}
}

// Drop unreachable dead `(b L)` (and its preceding unreferenced local labels) after an unconditional control transfer.
// local
func xaBeA64PeepDropDeadJmps(xs any, refM any, dead any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEq(op, alSym("lbl")) {
			l := alHead(alTail(ins))
			if (alTruthy(xaBeA64PeepLocalLblP(l)) && (!(alHas(refM, l)))) {
				return xaBeA64PeepDropDeadJmps(alTail(xs), refM, dead, acc)
			} else {
				return xaBeA64PeepDropDeadJmps(alTail(xs), refM, nil, alCons(ins, acc))
			}
		} else if (alTruthy(dead) && alEq(op, alSym("b"))) {
			return xaBeA64PeepDropDeadJmps(alTail(xs), refM, true, acc)
		} else if (alEq(op, alSym("b")) ||
			alEq(op, alSym("b-far")) ||
			alEq(op, alSym("br")) ||
			alEq(op, alSym("ret")) ||
			alEq(op, alSym("brk"))) {
			return xaBeA64PeepDropDeadJmps(alTail(xs), refM, true, alCons(ins, acc))
		} else {
			return xaBeA64PeepDropDeadJmps(alTail(xs), refM, nil, alCons(ins, acc))
		}
	}
}

// Fast single-purpose scan collecting only local `L: b M` mappings (zero `cond-m` map allocation) and fallthrough `b L`.
// local
func xaBeA64PeepBuildJmpOnly(xs any, jmpM any, hasFt any) any {
	if (xs == nil) {
		return alCons(jmpM, hasFt)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		if (alEq(op, alSym("lbl")) && alTruthy(xaBeA64PeepLocalLblP(alHead(alTail(ins))))) {
			l := alHead(alTail(ins))
			tl := xaBeA64PeepFirstNonlblTail(r1)
			nxt := func() any { if (tl == nil) { return nil }; return alHead(tl) }()
			if ((!(nxt == nil)) &&
				alEq(alHead(nxt), alSym("b")) &&
				alTruthy(xaBeA64PeepLocalLblP(alHead(alTail(nxt)))) &&
				(!(alEqual(alHead(alTail(nxt)), l)))) {
				return xaBeA64PeepBuildJmpOnly(r1, alPut(jmpM, l, alHead(alTail(nxt))), hasFt)
			} else {
				return xaBeA64PeepBuildJmpOnly(r1, jmpM, hasFt)
			}
		} else if ((!alTruthy(hasFt)) &&
			alEq(op, alSym("b")) &&
			alTruthy(xaBeA64PeepLeadingLblP(r1, alHead(alTail(ins))))) {
			return xaBeA64PeepBuildJmpOnly(r1, jmpM, true)
		} else {
			return xaBeA64PeepBuildJmpOnly(r1, jmpM, hasFt)
		}
	}
}

// Fast late jump-threading pass after shrink-wrap/DCE: threads local `L: b M` chains (preserving `bp-lbls`) and drops orphaned `b M`.
// local
func xaBeA64PeepThreadJmpsLate(irList any, bpLbls any) any {
	r := xaBeA64PeepBuildJmpOnly(irList, map[any]any{}, nil)
	jm := xaBeA64PeepDropKeys(alHead(r), bpLbls)
	hasJm := (alLen(jm) > 0)
	if (!(alTruthy(hasJm) || alTruthy(alTail(r)))) {
		return irList
	} else {
		rw := xaBeA64PeepRewriteJmpsEx(
			irList,
			func() any { if alTruthy(hasJm) { return jm }; return nil }(),
			nil,
			nil,
		)
		refs := func() any { if alTruthy(hasJm) { return xaBeA64PeepCountRefs(rw, map[any]any{}) }; return nil }()
		if (refs == nil) {
			return rw
		} else {
			return xaBeA64PeepDropDeadJmps(rw, refs, nil, nil)
		}
	}
}

// Drop an adjacent same-register reload of a private frame slot or a fallthrough `(b L); (lbl L)` after late passes.
// Keep the store (including GC roots), and never cross a label, call, or other instruction.
func xaBeA64PeepFinalReloads(xs any, safeSlotMin any, acc any) any {
	if ((acc == nil) && (!(alTruthy(xaBeA64PeepHasFinalReloadP(xs, safeSlotMin, nil))))) {
		return xs
	} else {
		return xaBeA64PeepFinalReloadsLoop(xs, safeSlotMin, acc)
	}
}

// Rewriting loop for `xa-be-a64-peep-final-reloads` invoked only when at least one reload or fallthrough jump exists.
// local
func xaBeA64PeepFinalReloadsLoop(xs any, safeSlotMin any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		previous := func() any { if (acc == nil) { return nil }; return alHead(acc) }()
		if (alEq(alHead(ins), alSym("b")) &&
			pairp(alTail(xs)) &&
			alEq(alHead(alHead(alTail(xs))), alSym("lbl")) &&
			alEqual(alHead(alTail(ins)), alHead(alTail(alHead(alTail(xs)))))) {
			return xaBeA64PeepFinalReloadsLoop(alTail(xs), safeSlotMin, acc)
		} else if ((safeSlotMin < -8) &&
			alEq(alHead(ins), alSym("ldur-x")) &&
			alEqual(nth(2, ins), 29) &&
			(alHead(alTail(ins)) < 29) &&
			(nth(3, ins) < -8) &&
			(nth(3, ins) >= safeSlotMin) &&
			(!(previous == nil)) &&
			alTruthy(func() any {
				__xar_case_k := alHead(previous)
				switch __xar_case_k {
				case alSym("stur-x"):
					return alEqual(alTail(previous), alTail(ins))
				case alSym("stp-off"):
					return alAnd(
						alEqual(nth(3, previous), 29),
						func() any {
							return func() any {
								off := alWrap((nth(4, previous) * 8))
								rt := alHead(alTail(ins))
								return ((alEqual(nth(3, ins), off) && alEqual(alHead(alTail(previous)), rt)) ||
									(alEqual(nth(3, ins), alWrap((off + 8))) && alEqual(nth(2, previous), rt)))
							}()
						},
					)
				default:
					return nil
				}
			}())) {
			return xaBeA64PeepFinalReloadsLoop(alTail(xs), safeSlotMin, acc)
		} else {
			return xaBeA64PeepFinalReloadsLoop(alTail(xs), safeSlotMin, alCons(ins, acc))
		}
	}
}

// Check whether one block contains any volatile memory op (`l.load.vol` or `l.store.vol`).
// local
func xaBeA64BlkHasVolP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		op := xaAirInstOp(xaAirVInstAt(insts, i))
		return (alEq(op, alSym("l.load.vol")) ||
			alEqual(op, "l.load.vol") ||
			alEq(op, alSym("l.store.vol")) ||
			alEqual(op, "l.store.vol"))
	}()) {
		return true
	} else {
		return xaBeA64BlkHasVolP(insts, alWrap((i + 1)), n)
	}
}

// Check whether any block in `blks` contains a volatile load or store, so post-peephole LDP/STP pairing stays frame-only.
// local
func xaBeA64FnHasVolP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, i))
		if alTruthy(xaBeA64BlkHasVolP(insts, 0, xaAirVNinsts(insts))) {
			return true
		} else {
			return xaBeA64FnHasVolP(blks, alWrap((i + 1)), n)
		}
	}
}

// Bit `(1 << r)` for allocatable caller-saved AArch64 GPRs `x0..x15`, or 0 for callee-saved/reserved registers.
// local
func xaBeA64IpraRbit(r any) any {
	if (numberp(r) && (!f64p(r)) && (r >= 0) && (r < 16)) {
		return alWrap(alShl(1, r))
	} else {
		return 0
	}
}

// String labels defined in one AArch64 function IR list (its entry label and aliases).
// local
func xaBeA64IpraOwnLbls(ir any, m any) any {
	if (ir == nil) {
		return m
	} else if (alEq(alHead(alHead(ir)), alSym("lbl")) && stringp(nth(1, alHead(ir)))) {
		return xaBeA64IpraOwnLbls(alTail(ir), alPut(m, nth(1, alHead(ir)), true))
	} else {
		return xaBeA64IpraOwnLbls(alTail(ir), m)
	}
}

// Map every string label defined in `ir` to `mask`.
// local
func xaBeA64IpraPutLbls(ir any, mask any, m any) any {
	if (ir == nil) {
		return m
	} else if (alEq(alHead(alHead(ir)), alSym("lbl")) && stringp(nth(1, alHead(ir)))) {
		return xaBeA64IpraPutLbls(alTail(ir), mask, alPut(m, nth(1, alHead(ir)), mask))
	} else {
		return xaBeA64IpraPutLbls(alTail(ir), mask, m)
	}
}

// Caller-saved GPR clobber mask contributed by one AArch64 instruction, or -1 if outside the audited integer set.
// local
func xaBeA64IpraInsMask(ins any, own any, lblM any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"), alSym("align8"), alSym("align16"), alSym("align32"), alSym("nop"), alSym("ret"), alSym("brk"), alSym("dmb-ish"), alSym("dmb-ishld"), alSym("dmb-osh"), alSym("dmb-oshld"), alSym("dsb-ish"), alSym("dsb-ishst"), alSym("dsb-sy"), alSym("isb"), alSym("wfi"), alSym("yield"), alSym("clrex"), alSym("cmp-r"), alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("cmp-i"), alSym("cmp-i12"), alSym("cmn-i"), alSym("cmn-i12"), alSym("ccmp-i"), alSym("tst-r"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"), alSym("tst-bm"), alSym("tst-bm0"), alSym("str-x"), alSym("stur-x"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"), alSym("stp-off"):
		return 0
	case alSym("stp-pre"):
		if (nth(3, ins) == 31) {
			return 0
		} else {
			return -1
		}
	case alSym("b"), alSym("bl"):
		return xaBeX64IpraTgtMask(alHead(alTail(ins)), own, lblM)
	case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"):
		return xaBeX64IpraTgtMask(nth(2, ins), own, lblM)
	case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
		return xaBeX64IpraTgtMask(nth(3, ins), own, lblM)
	case alSym("ldp-off"):
		return (xaBeA64IpraRbit(nth(1, ins)) | xaBeA64IpraRbit(nth(2, ins)))
	case alSym("ldp-post"):
		if (nth(3, ins) == 31) {
			return (xaBeA64IpraRbit(nth(1, ins)) | xaBeA64IpraRbit(nth(2, ins)))
		} else {
			return -1
		}
	case alSym("mov-rr"), alSym("movz"), alSym("movn"), alSym("movk"), alSym("neg-r"), alSym("mvn-r"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"), alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-ext"), alSym("sub-ext"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("madd"), alSym("msub"), alSym("sdiv"), alSym("udiv"), alSym("udiv32"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("ror-i32"), alSym("ror-i64"), alSym("ubfm"), alSym("sbfm"), alSym("rbit"), alSym("clz"), alSym("rev"), alSym("rev32"), alSym("cset"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("mrs-cntvct"), alSym("ldr-x"), alSym("ldur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldar-h"), alSym("ldar-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"), alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"):
		return xaBeA64IpraRbit(nth(1, ins))
	case alSym("adr-str-x"), alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
		return xaBeA64IpraRbit(nth(2, ins))
	default:
		return -1
	}
}

// Union of caller-saved `x0..x15` clobber bits across `ir`, or -1 if any instruction is outside the audited set.
// local
func xaBeA64IpraIrMask(ir any, own any, lblM any, acc any) any {
	if (ir == nil) {
		return (acc & 65535)
	} else {
		m := xaBeA64IpraInsMask(alHead(ir), own, lblM)
		if (m < 0) {
			return -1
		} else {
			return xaBeA64IpraIrMask(alTail(ir), own, lblM, (acc | m))
		}
	}
}

// True when instruction slice i..n-1 of one AIR block has no calls, safepoints, or GC ops (true leaf check).
// local
func xaBeA64IpraInstsNogcP(insts any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		attrs := xaAirInstAttrs(ins)
		if (alTruthy(xaAirVHasAttrP(attrs, "safepoint")) ||
			alEqual(op, "l.gc.check") ||
			alEqual(op, "l.store.wb") ||
			alEqual(op, "h.case") ||
			alEqual(op, "h.catch.enter") ||
			alEqual(op, "call") ||
			alEqual(op, "call.u") ||
			alEqual(op, "call.ind") ||
			alEqual(op, "call.rt") ||
			alEqual(op, "call.clo") ||
			((alLen(op) >= 7) && alTruthy(stringEqAt(op, 0, "h.alloc")))) {
			return nil
		} else {
			return xaBeA64IpraInstsNogcP(insts, alWrap((i + 1)), n)
		}
	}
}

// True when every block in `blks` has no calls, tailcalls, safepoints, or GC ops (transitively GC-free leaf).
// local
func xaBeA64IpraBlksNogcP(blks any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		blk := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		if ((!(alEqual(top, "tailcall"))) &&
			(!(alEqual(top, "tailcall.u"))) &&
			(!(alEqual(top, "tailcall.rt"))) &&
			(!(alEqual(top, "tailcall.clo"))) &&
			(!(alEqual(top, "h.catch-ret"))) &&
			alTruthy(xaBeA64IpraInstsNogcP(insts, 0, xaAirVNinsts(insts)))) {
			return xaBeA64IpraBlksNogcP(blks, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Collect eligible GC-free `no-tc` integer/pointer leaf names in `funcs`.
// local
func xaBeA64IpraLeafSet(funcs any, m any) any {
	if (funcs == nil) {
		return m
	} else if alTruthy(func() any {
		fn := alHead(funcs)
		return alAnd(
			xaAirVHasAttrP(xaAirFnAttrs(fn), "no-tc"),
			func() any {
				return alAnd(
					xaBeX64IpraIntParamsP(xaAirFnParams(fn)),
					func() any {
						return alAnd(
							xaBeX64IpraIntTysP(xaAirFnRets(fn)),
							func() any {
								return func() any {
									blks := xaAirFnBlocks(fn)
									return xaBeA64IpraBlksNogcP(blks, 0, xaAirVNblks(blks))
								}()
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeA64IpraLeafSet(alTail(funcs), alPut(m, xaAirFnName(alHead(funcs)), true))
	} else {
		return xaBeA64IpraLeafSet(alTail(funcs), m)
	}
}

// Initialize module IPRA state `(vec leaf-m fn-mask-m lbl-mask-m called-m)` for AArch64 `no-tc` modules, or nil.
// local
func xaBeA64IpraInit(funcs any) any {
	leafM := xaBeA64IpraLeafSet(funcs, map[any]any{})
	if (alLen(leafM) == 0) {
		return nil
	} else {
		return []any{leafM, map[any]any{}, map[any]any{}, xaBeX64IpraCallees(funcs, leafM, map[any]any{})}
	}
}

// Record one compiled eligible leaf's exact `x0..x15` clobber mask under its name and entry labels.
// local
func xaBeA64IpraRecord(ipra any, fn any, ir any) any {
	if ((ipra == nil) || (!(alHas(alVecRef(ipra, 0), xaAirFnName(fn))))) {
		return ipra
	} else {
		mask := xaBeA64IpraIrMask(ir, xaBeA64IpraOwnLbls(ir, map[any]any{}), alVecRef(ipra, 2), 0)
		if (mask < 0) {
			return ipra
		} else {
			return []any{
				alVecRef(ipra, 0),
				alPut(alVecRef(ipra, 1), xaAirFnName(fn), mask),
				xaBeA64IpraPutLbls(ir, mask, alVecRef(ipra, 2)),
				alVecRef(ipra, 3),
			}
		}
	}
}

// Prepend `(align32)` before any raw leaf called by another function in the module.
// local
func xaBeA64IpraAlign(ir any, fn any, ipra any) any {
	if ((!(ipra == nil)) && alHas(alVecRef(ipra, 3), xaAirFnName(fn))) {
		return alCons([]any{alSym("align32")}, ir)
	} else {
		return ir
	}
}

// Map AArch64 caller-saved GPR number `0..15` to its RA register name.
// local
func xaBeA64IpraGprName(r any) any {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "x0"
	case 1:
		return "x1"
	case 2:
		return "x2"
	case 3:
		return "x3"
	case 4:
		return "x4"
	case 5:
		return "x5"
	case 6:
		return "x6"
	case 7:
		return "x7"
	case 8:
		return "x8"
	case 9:
		return "x9"
	case 10:
		return "x10"
	case 11:
		return "x11"
	case 12:
		return "x12"
	case 13:
		return "x13"
	case 14:
		return "x14"
	case 15:
		return "x15"
	default:
		return nil
	}
}

// Build the RA clobber name list for bits set in `mask` across `0..15`.
// local
func xaBeA64IpraMaskNames(r any, mask any, acc any) any {
	if (r >= 16) {
		return reverse(acc)
	} else if ((mask & alWrap(alShl(1, r))) == 0) {
		return xaBeA64IpraMaskNames(alWrap((r + 1)), mask, acc)
	} else {
		return xaBeA64IpraMaskNames(alWrap((r + 1)), mask, alCons(xaBeA64IpraGprName(r), acc))
	}
}

// Eligible AArch64 IPRA call-site clobber mask (callee mask | arg regs | x0), or -1 if ineligible.
// local
func xaBeA64IpraSiteMask(ins any, mi any, ipraM any, valtbl any) any {
	args := xaAirInstArgs(ins)
	callee := func() any { if pairp(args) { return xaAirVCalleeName(args) }; return nil }()
	nargs := func() any { if pairp(args) { return xaListLen(alTail(args)) }; return 0 }()
	if (stringp(callee) &&
		alHas(ipraM, callee) &&
		(alVecRef(mi, 4) == 2) &&
		(nargs <= 8) &&
		alTruthy(xaBeX64IpraIntArgsP(alTail(args), valtbl)) &&
		alTruthy(xaBeX64IpraIntDstsP(xaAirInstDsts(ins))) &&
		alTruthy(xaBeX64LeafCallP(alStr(xaAirInstOp(ins)), callee, xaAirInstAttrs(ins), ipraM))) {
		return (alGet(ipraM, callee) | (1 | alWrap((alWrap(alShl(1, nargs)) - 1))))
	} else {
		return -1
	}
}

// Narrow clobbers on eligible leaf call minsts inside one block.
// local
func xaBeA64IpraApplyInsts(insts any, j any, n any, minsts any, ipraM any, valtbl any) any {
	if (j >= n) {
		return minsts
	} else {
		mi := alVecRef(minsts, j)
		mask := xaBeA64IpraSiteMask(xaAirVInstAt(insts, j), mi, ipraM, valtbl)
		return xaBeA64IpraApplyInsts(
			insts,
			alWrap((j + 1)),
			n,
			func() any {
				if (mask >= 0) {
					return vecSet(
						minsts,
						j,
						xaAirRaMkMinst(
							alVecRef(mi, 0),
							alVecRef(mi, 1),
							alVecRef(mi, 2),
							alCons("flags", xaBeA64IpraMaskNames(0, mask, nil)),
							0,
						),
					)
				} else {
					return minsts
				}
			}(),
			ipraM,
			valtbl,
		)
	}
}

// Narrow clobbers across all MIR blocks for AArch64 IPRA.
// local
func xaBeA64IpraApplyBlks(blocks any, i any, n any, mblks any, ipraM any, valtbl any) any {
	if (i >= n) {
		return mblks
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blocks, i))
		mb := alVecRef(mblks, i)
		ms := xaAirRaMblkMinsts(mb)
		ms1 := xaBeA64IpraApplyInsts(insts, 0, xaAirVNinsts(insts), ms, ipraM, valtbl)
		return xaBeA64IpraApplyBlks(
			blocks,
			alWrap((i + 1)),
			n,
			func() any { if alEq(ms1, ms) { return mblks }; return vecSet(mblks, i, vecSet(mb, 4, ms1)) }(),
			ipraM,
			valtbl,
		)
	}
}

// Apply AArch64 IPRA narrowed call clobbers to a `xa-be-a64-build-mir-with-scan` result (skipped with catch handlers).
// local
func xaBeA64IpraApply(mir any, airFn any, ipraM any) any {
	blocks := xaAirFnBlocks(airFn)
	if ((ipraM == nil) ||
		(alLen(ipraM) == 0) ||
		alTruthy(xaAirRaBlocksHaveHandlerP(blocks, 0, xaAirVNblks(blocks)))) {
		return mir
	} else {
		mfn := nth(0, mir)
		return alCons(vecSet(
			mfn,
			3,
			xaBeA64IpraApplyBlks(
				blocks,
				0,
				xaAirVNblks(blocks),
				xaAirRaMfnBlks(mfn),
				ipraM,
				xaAirFnValtbl(airFn),
			),
		), alTail(mir))
	}
}

// Patch `call-use-m` entries for recorded IPRA callees into `(cons arg-use-mask clobber-def-mask)` pairs.
// local
func xaBeA64IpraPatchCuseLoop(ks any, cuse any, ipraLblM any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		u := alGet(cuse, k)
		return xaBeA64IpraPatchCuseLoop(
			alTail(ks),
			cuse,
			ipraLblM,
			func() any { if ((!pairp(u)) && alHas(ipraLblM, k)) { return alPut(acc, k, alCons(u, ((alGet(ipraLblM, k) | 1) | 196608))) }; return acc }(),
		)
	}
}

// Return `call-use-m` enriched with exact IPRA clobber masks for downstream peephole/liveness passes.
// local
func xaBeA64IpraPatchCuse(cuse any, ipraLblM any) any {
	if ((cuse == nil) || (ipraLblM == nil) || (alLen(ipraLblM) == 0)) {
		return cuse
	} else {
		return xaBeA64IpraPatchCuseLoop(mapKeys(cuse), cuse, ipraLblM, cuse)
	}
}

// True when GPR `r` is dead at label `lbl` using `lbl-m` and `lin-m` (dense `i64-vec` or map) from AArch64 liveness.
// local
func xaBeA64PpDeadAtLblP(r any, lbl any, lblM any, linM any) any {
	return alAnd(
		alHas(lblM, lbl),
		func() any {
			return func() any {
				bid := alGet(lblM, lbl)
				lm := func() any {
					if (!mapp(linM)) {
						if ((bid >= 0) && (bid < alLen(linM))) {
							return alVecRef(linM, bid)
						} else {
							return 536870911
						}
					} else if alHas(linM, bid) {
						return alGet(linM, bid)
					} else {
						return 536870911
					}
				}()
				return ((lm >= 0) && ((lm & alWrap(alShl(1, r))) == 0))
			}()
		},
	)
}

// True when GPR `r` (`0..25`) is provably dead immediately before `xs` using bounded forward scan + `lbl-m`/`lin-m`.
// At `ret`, only `x0` is live for single-return `no-tc` functions (`single-ret-p`), else all `x0..x7` stay live.
// local
func xaBeA64PpDeadAfterP(r any, xs any, lblM any, linM any, callUseM any, singleRetP any, fuel any) any {
	if ((xs == nil) || (fuel <= 0) || (r < 0) || (r > 25)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		rb := alWrap(alShl(1, r))
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("ret"):
			if alTruthy(singleRetP) {
				return (!(r == 0))
			} else {
				return (r > 7)
			}
		case alSym("brk"):
			return true
		case alSym("b"), alSym("b-far"):
			return xaBeA64PpDeadAtLblP(r, alHead(alTail(ins)), lblM, linM)
		case alSym("lbl"):
			return xaBeA64PpDeadAfterP(r, alTail(xs), lblM, linM, callUseM, singleRetP, alWrap((fuel - 1)))
		case alSym("bcond"), alSym("bcond-far"):
			return alAnd(
				xaBeA64PpDeadAtLblP(r, nth(2, ins), lblM, linM),
				func() any {
					return xaBeA64PpDeadAfterP(r, alTail(xs), lblM, linM, callUseM, singleRetP, alWrap((fuel - 1)))
				},
			)
		case alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"):
			return alAnd(
				(!(alHead(alTail(ins)) == r)),
				func() any {
					return alAnd(
						xaBeA64PpDeadAtLblP(r, nth(2, ins), lblM, linM),
						func() any {
							return xaBeA64PpDeadAfterP(r, alTail(xs), lblM, linM, callUseM, singleRetP, alWrap((fuel - 1)))
						},
					)
				},
			)
		case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
			return alAnd(
				(!(alHead(alTail(ins)) == r)),
				func() any {
					return alAnd(
						xaBeA64PpDeadAtLblP(r, nth(3, ins), lblM, linM),
						func() any {
							return xaBeA64PpDeadAfterP(r, alTail(xs), lblM, linM, callUseM, singleRetP, alWrap((fuel - 1)))
						},
					)
				},
			)
		default:
			ud := xaBeA64PeepLiveUd(ins, 477630463, 477626369, callUseM)
			u := (ud & 536870911)
			d := alShr(ud, 29)
			if (!((u & rb) == 0)) {
				return nil
			} else if (!((d & rb) == 0)) {
				return true
			} else {
				return xaBeA64PpDeadAfterP(r, alTail(xs), lblM, linM, callUseM, singleRetP, alWrap((fuel - 1)))
			}
		}
	}
}

// Bit width stored by a narrow/integer AArch64 store opcode (`8`, `16`, `32`, `64`), or `0` otherwise.
// local
func xaBeA64PpStoreBits(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("stur-b"), alSym("str-b"), alSym("str-rb"):
		return 8
	case alSym("stur-h"), alSym("str-h"), alSym("str-rh"):
		return 16
	case alSym("stur-w"), alSym("str-w"), alSym("str-rw"):
		return 32
	case alSym("stur-x"), alSym("str-x"), alSym("str-rx"):
		return 64
	default:
		return 0
	}
}

// Rewrite the stored value register of an AArch64 store instruction from `old-r` to `new-r` (only if not an address reg).
// local
func xaBeA64PpRetgtStore(st any, oldR any, newR any) any {
	op := alHead(st)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("stur-x"), alSym("str-x"), alSym("stur-w"), alSym("str-w"), alSym("stur-h"), alSym("str-h"), alSym("stur-b"), alSym("str-b"):
		if ((nth(1, st) == oldR) && (!(nth(2, st) == oldR))) {
			return []any{op, newR, nth(2, st), nth(3, st)}
		} else {
			return nil
		}
	case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"):
		if ((nth(1, st) == oldR) && (!(nth(2, st) == oldR)) && (!(nth(3, st) == oldR))) {
			return []any{op, newR, nth(2, st), nth(3, st), nth(4, st)}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Post-liveness AArch64 micro-peepholes (`mvn+and -> bic`, dead `sbfm`/`movz 0` before narrow store, `cmp+bcond+sub -> subs+bcond`).
// local
func xaBeA64PostPeepLoop(xs any, lblM any, linM any, callUseM any, singleRetP any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		if (alEq(op, alSym("mvn-r")) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("and-r")) &&
			alTruthy(func() any {
				r := nth(1, ins)
				d := nth(1, alHead(r1))
				a := nth(2, alHead(r1))
				b := nth(3, alHead(r1))
				return alAnd(
					((a == r) || (b == r)),
					func() any {
						return alAnd(
							(!((a == r) && (b == r))),
							func() any {
								return alOr(
									(d == r),
									func() any {
										return xaBeA64PpDeadAfterP(r, alTail(r1), lblM, linM, callUseM, singleRetP, 12)
									},
								)
							},
						)
					},
				)
			}())) {
			r := nth(1, ins)
			s := nth(2, ins)
			a2 := alHead(r1)
			other := func() any { if (nth(3, a2) == r) { return nth(2, a2) }; return nth(3, a2) }()
			return xaBeA64PostPeepLoop(
				alTail(r1),
				lblM,
				linM,
				callUseM,
				singleRetP,
				alCons([]any{alSym("bic-r"), nth(1, a2), other, s}, acc),
			)
		} else if (alEq(op, alSym("sbfm")) &&
			(nth(3, ins) == 0) &&
			(nth(2, ins) < 31) &&
			((nth(4, ins) == 7) || (nth(4, ins) == 15) || (nth(4, ins) == 31)) &&
			pairp(r1) &&
			alTruthy(func() any {
				sb := xaBeA64PpStoreBits(alHead(alHead(r1)))
				return alAnd(
					(sb > 0),
					func() any {
						return alAnd(
							(sb <= alWrap((nth(4, ins) + 1))),
							func() any {
								return alAnd(
									(!(xaBeA64PpRetgtStore(alHead(r1), nth(1, ins), nth(2, ins)) == nil)),
									func() any {
										return xaBeA64PpDeadAfterP(nth(1, ins), alTail(r1), lblM, linM, callUseM, singleRetP, 12)
									},
								)
							},
						)
					},
				)
			}())) {
			nst := xaBeA64PpRetgtStore(alHead(r1), nth(1, ins), nth(2, ins))
			return xaBeA64PostPeepLoop(alTail(r1), lblM, linM, callUseM, singleRetP, alCons(nst, acc))
		} else if (alEq(op, alSym("movz")) &&
			alEqual(nth(2, ins), 0) &&
			alEqual(nth(3, ins), 0) &&
			pairp(r1) &&
			(!(xaBeA64PpRetgtStore(alHead(r1), nth(1, ins), 31) == nil)) &&
			alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), alTail(r1), lblM, linM, callUseM, singleRetP, 12))) {
			nst := xaBeA64PpRetgtStore(alHead(r1), nth(1, ins), 31)
			return xaBeA64PostPeepLoop(alTail(r1), lblM, linM, callUseM, singleRetP, alCons(nst, acc))
		} else if (alEq(op, alSym("cmp-i")) &&
			(nth(1, ins) < 31) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("bcond")) &&
			pairp(alTail(r1)) &&
			alTruthy(func() any {
				sins := alHead(alTail(r1))
				r := nth(1, ins)
				k := nth(2, ins)
				return alAnd(
					alEq(alHead(sins), alSym("sub-i")),
					func() any {
						return alAnd(
							(nth(1, sins) == r),
							func() any {
								return alAnd(
									(nth(2, sins) == r),
									func() any {
										return alAnd(
											alEqual(nth(3, sins), k),
											func() any {
												return xaBeA64PpDeadAtLblP(r, nth(2, alHead(r1)), lblM, linM)
											},
										)
									},
								)
							},
						)
					},
				)
			}())) {
			r := nth(1, ins)
			k := nth(2, ins)
			br := alHead(r1)
			return xaBeA64PostPeepLoop(
				alTail(alTail(r1)),
				lblM,
				linM,
				callUseM,
				singleRetP,
				alCons(br, alCons([]any{alSym("subs-i"), r, r, k}, acc)),
			)
		} else if ((alEq(op, alSym("add-i")) || alEq(op, alSym("neg-r")) || alEq(op, alSym("mvn-r"))) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("csel")) &&
			(!(xaBeA64PeepFoldCselOp(ins, alHead(r1)) == nil)) &&
			(alEqual(nth(1, alHead(r1)), nth(1, ins)) ||
				alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), alTail(r1), lblM, linM, callUseM, singleRetP, 12)))) {
			return xaBeA64PostPeepLoop(
				alTail(r1),
				lblM,
				linM,
				callUseM,
				singleRetP,
				alCons(xaBeA64PeepFoldCselOp(ins, alHead(r1)), acc),
			)
		} else if (alEq(op, alSym("add-i")) &&
			alEqual(nth(3, ins), 16) &&
			(nth(1, ins) < 26) &&
			alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), r1, lblM, linM, callUseM, singleRetP, 48))) {
			return xaBeA64PostPeepLoop(r1, lblM, linM, callUseM, singleRetP, acc)
		} else {
			return xaBeA64PostPeepLoop(r1, lblM, linM, callUseM, singleRetP, alCons(ins, acc))
		}
	}
}

// Count `(cons all-refs uncond-b-refs)` per label across an AArch64 IR list (including inline data label refs).
// local
func xaBeA64RotCountRefs(xs any, allM any, bM any) any {
	if (xs == nil) {
		return alCons(allM, bM)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		tgt := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"), alSym("bl"), alSym("u64-lbl"), alSym("addr"):
				return alHead(alTail(ins))
			case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"):
				return nth(2, ins)
			case alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("adr-str-x"):
				return nth(3, ins)
			default:
				return nil
			}
		}()
		return xaBeA64RotCountRefs(
			alTail(xs),
			func() any { if (tgt == nil) { return allM }; return alPut(allM, tgt, alWrap((func() any { if alHas(allM, tgt) { return alGet(allM, tgt) }; return 0 }() + 1))) }(),
			func() any { if (alEq(op, alSym("b")) && (!(tgt == nil))) { return alPut(bM, tgt, alWrap((func() any { if alHas(bM, tgt) { return alGet(bM, tgt) }; return 0 }() + 1))) }; return bM }(),
		)
	}
}

// True when `ins` is a side-effect-free single-instruction flag setter safe to rotate to a loop back-edge.
// local
func xaBeA64RotCmpP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("cmp-r"), alSym("cmp-i"), alSym("cmn-i"), alSym("cmp-i12"), alSym("cmn-i12"), alSym("tst-r"), alSym("tst-bm"):
		return true
	default:
		return nil
	}
}

// True when `op` is an unconditional terminator so the next `(lbl ...)` is NOT entered by fallthrough.
// local
func xaBeA64RotUncondTermP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("b"), alSym("b-far"), alSym("br"), alSym("ret"), alSym("brk"):
		return true
	default:
		return nil
	}
}

// True when `xs` contains `(b tgt)` later in the IR list (ensures `tgt` is a genuine loop back-edge).
// local
func xaBeA64RotHasBAfterP(xs any, tgt any) any {
	if (xs == nil) {
		return nil
	} else if (alEq(alHead(alHead(xs)), alSym("b")) && alEqual(alHead(alTail(alHead(xs))), tgt)) {
		return true
	} else {
		return xaBeA64RotHasBAfterP(alTail(xs), tgt)
	}
}

// Rotate single-pred top-tested loops into bottom-tested form: handles both `(b Lb) (lbl Lh) CMP (bcond cc Lx) (lbl Lb)`
// (shrink-wrapped) and fallthrough `(lbl Lh) CMP (bcond cc Lx) ... (b Lh)`.
// local
func xaBeA64RotCollect(xs any, allRefs any, bRefs any, rotM any, acc any) any {
	if (xs == nil) {
		return alCons(reverse(acc), rotM)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		if (alEq(alHead(ins), alSym("b")) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("lbl")) &&
			alTruthy(func() any {
				lh := alHead(alTail(alHead(r1)))
				return alAnd(
					xaBeA64PeepLocalLblP(lh),
					func() any {
						return (alHas(allRefs, lh) && (alGet(allRefs, lh) == 1) && alHas(bRefs, lh) && (alGet(bRefs, lh) == 1))
					},
				)
			}()) &&
			pairp(alTail(r1)) &&
			alTruthy(xaBeA64RotCmpP(alHead(alTail(r1)))) &&
			pairp(alTail(alTail(r1))) &&
			alEq(alHead(nth(2, r1)), alSym("bcond")) &&
			pairp(alTail(alTail(alTail(r1)))) &&
			alEq(alHead(nth(3, r1)), alSym("lbl")) &&
			alEqual(alHead(alTail(ins)), alHead(alTail(nth(3, r1)))) &&
			(!(alEqual(alHead(alTail(alHead(r1))), alHead(alTail(ins))))) &&
			(!(alEqual(alHead(alTail(alHead(r1))), nth(2, nth(2, r1))))) &&
			alTruthy(func() any {
				cc := nth(1, nth(2, r1))
				return ((!(alEqual(cc, "al"))) && (!(alEqual(cc, "nv"))))
			}())) {
			lh := alHead(alTail(alHead(r1)))
			cmpIns := alHead(alTail(r1))
			brIns := nth(2, r1)
			lb := alHead(alTail(ins))
			invCc := xaBeA64InvertCc(nth(1, brIns))
			lx := nth(2, brIns)
			return xaBeA64RotCollect(
				alTail(alTail(alTail(r1))),
				allRefs,
				bRefs,
				alPut(rotM, lh, []any{cmpIns, []any{alSym("bcond"), invCc, lb}, []any{alSym("b"), lx}}),
				acc,
			)
		} else if (alEq(alHead(ins), alSym("lbl")) &&
			pairp(acc) &&
			(!alTruthy(xaBeA64RotUncondTermP(alHead(alHead(acc))))) &&
			alTruthy(func() any {
				lh := alHead(alTail(ins))
				return alAnd(
					xaBeA64PeepLocalLblP(lh),
					func() any {
						return (alHas(allRefs, lh) && (alGet(allRefs, lh) == 1) && alHas(bRefs, lh) && (alGet(bRefs, lh) == 1))
					},
				)
			}()) &&
			pairp(r1) &&
			alTruthy(xaBeA64RotCmpP(alHead(r1))) &&
			pairp(alTail(r1)) &&
			alEq(alHead(alHead(alTail(r1))), alSym("bcond")) &&
			alTruthy(func() any {
				cc := nth(1, alHead(alTail(r1)))
				lh := alHead(alTail(ins))
				return alAnd(
					(!(alEqual(cc, "al"))),
					func() any {
						return alAnd(
							(!(alEqual(cc, "nv"))),
							func() any {
								return alAnd(
									(!(alEqual(lh, nth(2, alHead(alTail(r1)))))),
									func() any {
										return xaBeA64RotHasBAfterP(alTail(alTail(r1)), lh)
									},
								)
							},
						)
					},
				)
			}())) {
			lh := alHead(alTail(ins))
			cmpIns := alHead(r1)
			brIns := alHead(alTail(r1))
			invCc := xaBeA64InvertCc(nth(1, brIns))
			lx := nth(2, brIns)
			return xaBeA64RotCollect(
				alTail(alTail(r1)),
				allRefs,
				bRefs,
				alPut(rotM, lh, []any{cmpIns, []any{alSym("bcond"), invCc, lh}, []any{alSym("b"), lx}}),
				alCons(ins, alCons(brIns, alCons(cmpIns, acc))),
			)
		} else {
			return xaBeA64RotCollect(r1, allRefs, bRefs, rotM, alCons(ins, acc))
		}
	}
}

// Substitute rotated `(b Lh)` back-edges using `rot-m` from `xa-be-a64-rot-collect`.
// local
func xaBeA64RotApply(xs any, rotM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if (alEq(alHead(ins), alSym("b")) && alHas(rotM, alHead(alTail(ins)))) {
			rep := alGet(rotM, alHead(alTail(ins)))
			return xaBeA64RotApply(
				alTail(xs),
				rotM,
				alCons(nth(2, rep), alCons(nth(1, rep), alCons(nth(0, rep), acc))),
			)
		} else {
			return xaBeA64RotApply(alTail(xs), rotM, alCons(ins, acc))
		}
	}
}

// True when `tgt` is a non-GC-walking immediate fatal exit trap (never scans `[x29, #-8]` or unwinds catch frames).
// local
func xaBeA64CompactExitTrapP(tgt any) any {
	return (stringp(tgt) &&
		(alEqual(tgt, "rt_prim_oob") ||
			alEqual(tgt, "rt_prim_oob_val") ||
			alEqual(tgt, "rt_div_zero") ||
			alEqual(tgt, "rt_fx_ovf") ||
			alEqual(tgt, "rt_err_i64raw_ovf") ||
			alEqual(tgt, "rt_err_type") ||
			alEqual(tgt, "rt_err_pair") ||
			alEqual(tgt, "rt_err_not_num") ||
			alEqual(tgt, "rt_err_i64_val") ||
			alEqual(tgt, "rt_err_arity") ||
			alEqual(tgt, "rt_sb_stack_err") ||
			alEqual(tgt, "rt_sb_cap_err") ||
			alEqual(tgt, "rt_sandbox_fuel_err") ||
			alEqual(tgt, "rt_gc_oom")))
}

// Validate a spill-free `no-tc` + `noguard` AArch64 IR list for empty 16B GC-header compaction:
// requires exactly one paired `(sub-i 31 31 16); (stur-x 31 29 -8)` prologue, zero other `sp`/`x29` uses,
// no `blr`/`svc`, and every `bl` targeting a proven call-free GC-free leaf in `ipra-lbl-m` or a non-walking exit trap.
// local
func xaBeA64CompactScan(xs any, ipraLblM any, proCnt any) any {
	if (xs == nil) {
		return (proCnt == 1)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		if (alEqual(ins, []any{alSym("sub-i"), 31, 31, 16}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("stur-x"), 31, 29, -8})) {
			if (proCnt == 0) {
				return xaBeA64CompactScan(alTail(r1), ipraLblM, 1)
			} else {
				return nil
			}
		} else if (alEqual(ins, []any{alSym("mov-rr"), 31, 29}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("ldp-post"), 29, 30, 31, 2})) {
			if (proCnt == 1) {
				return xaBeA64CompactScan(alTail(r1), ipraLblM, proCnt)
			} else {
				return nil
			}
		} else if (alEqual(ins, []any{alSym("mov-rr"), 29, 31}) ||
			alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) ||
			alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2})) {
			return xaBeA64CompactScan(r1, ipraLblM, proCnt)
		} else if (alEq(op, alSym("blr")) || alEq(op, alSym("svc"))) {
			return nil
		} else if alEq(op, alSym("bl")) {
			tgt := alHead(alTail(ins))
			if (alTruthy(xaBeA64CompactExitTrapP(tgt)) || ((!(ipraLblM == nil)) && alHas(ipraLblM, tgt))) {
				return xaBeA64CompactScan(r1, ipraLblM, proCnt)
			} else {
				return nil
			}
		} else if alTruthy(xaBeA64ChkNegFpP(ins)) {
			return nil
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("sub-i"), alSym("add-i"), alSym("sub-i12"), alSym("add-i12"):
				return (alEqual(nth(1, ins), 31) ||
					alEqual(nth(2, ins), 31) ||
					alEqual(nth(1, ins), 29) ||
					alEqual(nth(2, ins), 29))
			case alSym("ldr-x"), alSym("ldur-x"), alSym("str-x"), alSym("stur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("str-w"), alSym("stur-w"), alSym("ldr-h"), alSym("ldur-h"), alSym("str-h"), alSym("stur-h"), alSym("ldr-b"), alSym("ldur-b"), alSym("str-b"), alSym("stur-b"), alSym("ldr-d"), alSym("ldur-d"), alSym("str-d"), alSym("stur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("str-s"), alSym("stur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("str-q"), alSym("stur-q"):
				return (alEqual(nth(2, ins), 31) || alEqual(nth(2, ins), 29))
			case alSym("stp-off"), alSym("ldp-off"), alSym("stp-pre"), alSym("ldp-post"), alSym("stp-d-off"), alSym("ldp-d-off"), alSym("stp-q-off"), alSym("ldp-q-off"):
				return (alEqual(nth(3, ins), 31) || alEqual(nth(3, ins), 29))
			case alSym("mov-rr"):
				return (alEqual(nth(1, ins), 31) ||
					alEqual(nth(2, ins), 31) ||
					alEqual(nth(1, ins), 29) ||
					alEqual(nth(2, ins), 29))
			default:
				return nil
			}
		}()) {
			return nil
		} else {
			return xaBeA64CompactScan(r1, ipraLblM, proCnt)
		}
	}
}

// Strip the validated paired prologue `(sub-i 31 31 16); (stur-x 31 29 -8)` and matching epilogue `(mov-rr 31 29)`
// before `(ldp-post 29 30 31 2)` only after the prologue has matched.
// local
func xaBeA64CompactStripLoop(xs any, proSeen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		if ((!alTruthy(proSeen)) &&
			alEqual(ins, []any{alSym("sub-i"), 31, 31, 16}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("stur-x"), 31, 29, -8})) {
			return xaBeA64CompactStripLoop(alTail(r1), true, acc)
		} else if (alTruthy(proSeen) &&
			alEqual(ins, []any{alSym("mov-rr"), 31, 29}) &&
			pairp(r1) &&
			alEqual(alHead(r1), []any{alSym("ldp-post"), 29, 30, 31, 2})) {
			return xaBeA64CompactStripLoop(r1, proSeen, acc)
		} else {
			return xaBeA64CompactStripLoop(r1, proSeen, alCons(ins, acc))
		}
	}
}

// Compact empty 16-byte frames in spill-free GC-free `no-tc` + `noguard` leaves: elide the entire `x29`/`x30`
// frame for pure zero-call leaves, or strip the empty 16B slot down to bare `stp/mov x29,sp ... ldp/ret`.
// local
func xaBeA64CompactRawFrame(ir any, noTcP any, noguardP any, countedP any, hasFp any, ipraLblM any) any {
	ir0 := xaBeA64ElidePureLeafFrame(ir, noTcP, noguardP, countedP, hasFp)
	if (!(alEq(ir0, ir))) {
		return ir0
	} else if (alTruthy(noTcP) &&
		alTruthy(noguardP) &&
		(!alTruthy(countedP)) &&
		(!alTruthy(hasFp)) &&
		alTruthy(xaBeA64CompactScan(ir, ipraLblM, 0))) {
		return xaBeA64CompactStripLoop(ir, nil, nil)
	} else {
		return ir
	}
}

// True when no block in `blks` forwards multi-value returns via tailcall or `h.catch-ret`.
// local
func xaBeA64NoMvFwdBlksP(blks any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, i))
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		if (alEqual(top, "tailcall") ||
			alEqual(top, "tailcall.u") ||
			alEqual(top, "tailcall.rt") ||
			alEqual(top, "tailcall.clo") ||
			alEqual(top, "h.catch-ret")) {
			return nil
		} else {
			return xaBeA64NoMvFwdBlksP(blks, alWrap((i + 1)), n)
		}
	}
}

// Narrow `ret` exit-live from `x0..x7` (`536346879`) to `x0` only (`536346625`) for single-return `no-tc` functions.
// local
func xaBeA64PpFixRetLive(rblks any, acc any) any {
	if (rblks == nil) {
		return reverse(acc)
	} else {
		b := alHead(rblks)
		return xaBeA64PpFixRetLive(
			alTail(rblks),
			alCons(func() any { if (nth(5, b) == 536346879) { return []any{nth(0, b), nth(1, b), nth(2, b), nth(3, b), nth(4, b), 536346625, nth(6, b)} }; return b }(), acc),
		)
	}
}

// Run AArch64 post-peepholes (`bic-r`, narrow-store `sbfm`/`movz 0` elision, `subs-i`, and bottom-tested loop rotation).
// local
func xaBeA64PostPeep(ir any, callUseM any, singleRetP any, rawMvP any) any {
	sp := xaBeA64PeepSplitBlksEx(
		ir,
		0,
		nil,
		nil,
		nil,
		0,
		0,
		477630463,
		477626369,
		callUseM,
		rawMvP,
		nil,
		map[any]any{},
		nil,
	)
	revBlks0 := nth(0, sp)
	revBlks := func() any { if alTruthy(singleRetP) { return xaBeA64PpFixRetLive(revBlks0, nil) }; return revBlks0 }()
	lblM := nth(1, sp)
	ladrP := nth(2, sp)
	linM := func() any { if alTruthy(ladrP) { return map[any]any{} }; return xaBeA64PeepLiveSolve(revBlks, lblM, map[any]any{}, 477626369, callUseM, 8) }()
	ir1 := func() any { if alTruthy(ladrP) { return ir }; return xaBeA64PostPeepLoop(ir, lblM, linM, callUseM, singleRetP, nil) }()
	if alTruthy(ladrP) {
		return ir1
	} else {
		refs := xaBeA64RotCountRefs(ir1, map[any]any{}, map[any]any{})
		rc := xaBeA64RotCollect(ir1, alHead(refs), alTail(refs), map[any]any{}, nil)
		if (alLen(alTail(rc)) == 0) {
			return ir1
		} else {
			return xaBeA64RotApply(alHead(rc), alTail(rc), nil)
		}
	}
}

// Recover the ordered vector inputs of one scalarized fused-subtract lane. None of the erased SSA names may escape.
// local
func xaBeA64FmlsLane(is any, i any, k any, ety any, dst any, off any, uses any) any {
	ia := alVecRef(is, i)
	ib := alVecRef(is, alWrap((i + 1)))
	ic := alVecRef(is, alWrap((i + 2)))
	f := alVecRef(is, alWrap((i + 3)))
	st := alVecRef(is, alWrap((i + 4)))
	a := xaBeA64FmlsExtract(ia, k, ety, uses)
	b := xaBeA64FmlsExtract(ib, k, ety, uses)
	c := xaBeA64FmlsExtract(ic, k, ety, uses)
	sd := xaBeA64FmlsSingleDst(f, ety, uses)
	delta := alWrap((k * func() any { if alEqual(ety, "f64") { return 8 }; return 4 }()))
	if (alTruthy(a) &&
		alTruthy(b) &&
		alTruthy(c) &&
		alTruthy(sd) &&
		alEqual(xaAirInstOp(f), "l.fmsub") &&
		alEqual(xaAirInstArgs(f), []any{alTail(a), alTail(b), alTail(c)}) &&
		alEqual(xaAirInstOp(st), "l.storex") &&
		(xaAirInstAttrs(st) == nil) &&
		alEqual(xaAirInstArgs(st), []any{
			[]any{alSym("imm-type"), ety},
			dst,
			off,
			[]any{alSym("imm-i"), 1},
			[]any{alSym("imm-i"), delta},
			sd,
		})) {
		return []any{alHead(a), alHead(b), alHead(c)}
	} else {
		return nil
	}
}

// Match one scalar destination consumed exactly once, so deleting or retyping it cannot affect another use.
// local
func xaBeA64FmlsSingleDst(ins any, ety any, uses any) any {
	ds := xaAirInstDsts(ins)
	nm := xaAirVDstName(alHead(ds))
	if (pairp(ds) &&
		(alTail(ds) == nil) &&
		alEqual(xaAirVDstType(alHead(ds)), ety) &&
		alEqual(alGet(uses, nm), 1)) {
		return []any{alSym("var"), nm}
	} else {
		return nil
	}
}

// Match a lane extraction precisely; using bitcasts or a different lane number is not equivalent.
// local
func xaBeA64FmlsExtract(ins any, k any, ety any, uses any) any {
	if alEqual(xaAirInstOp(ins), "v.extract") {
		as := xaAirInstArgs(ins)
		v := nth(1, as)
		d := xaBeA64FmlsSingleDst(ins, ety, uses)
		if (alTruthy(d) &&
			alEq(xaAirVOpTag(v), alSym("var")) &&
			alEqual(as, []any{[]any{alSym("imm-type"), ety}, v, []any{alSym("imm-i"), k}})) {
			return alCons(v, d)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Require the same ordered inputs, base and offset for all contiguous lane stores.
// local
func xaBeA64FmlsLanesP(is any, i any, k any, n any, ety any, dst any, off any, uses any, args any) any {
	return alOr(
		(k == n),
		func() any {
			return alAnd(
				alEqual(xaBeA64FmlsLane(is, i, k, ety, dst, off, uses), args),
				func() any {
					return xaBeA64FmlsLanesP(is, alWrap((i + 5)), alWrap((k + 1)), n, ety, dst, off, uses, args)
				},
			)
		},
	)
}

// Keep the portable AIR scalarized. AArch64 can combine exactly 16 bytes into FMLS + STR Q on an Alien vector.
// local
func xaBeA64FmlsGroup(is any, i any, vt any, uses any) any {
	f := alVecRef(is, alWrap((i + 3)))
	st := alVecRef(is, alWrap((i + 4)))
	sa := xaAirInstArgs(st)
	ety := xaAirVDstType(alHead(xaAirInstDsts(f)))
	n := func() any {
		if alEqual(ety, "f64") {
			return 2
		} else if alEqual(ety, "f32") {
			return 4
		} else {
			return 0
		}
	}()
	ty := []any{alSym("vec"), ety, n}
	dst := nth(1, sa)
	off := nth(2, sa)
	as := func() any {
		if ((n > 0) &&
			(alWrap((i + alWrap((n * 5)))) <= alLen(is)) &&
			alTruthy(xaAirVTypeIsP(xaAirVOpType(dst, vt), "val")) &&
			alTruthy(xaAirVTypeIsP(xaAirVOpType(off, vt), "i64"))) {
			return xaBeA64FmlsLane(is, i, 0, ety, dst, off, uses)
		} else {
			return nil
		}
	}()
	if (alTruthy(as) &&
		alTruthy(xaAirTypeEqP(xaAirVOpType(nth(0, as), vt), ty)) &&
		alTruthy(xaAirTypeEqP(xaAirVOpType(nth(1, as), vt), ty)) &&
		alTruthy(xaAirTypeEqP(xaAirVOpType(nth(2, as), vt), ty)) &&
		alTruthy(xaBeA64FmlsLanesP(is, alWrap((i + 5)), 1, n, ety, dst, off, uses, as))) {
		nm := xaAirVDstName(alHead(xaAirInstDsts(f)))
		op := xaAirMkInst([]any{[]any{nm, ty}}, "v.a64.fmls", as, nil, xaAirInstSrc(f), nil)
		ss := xaAirMkInst(
			nil,
			"v.store",
			[]any{[]any{alSym("imm-type"), ty}, dst, off, []any{alSym("var"), nm}},
			nil,
			nil,
			nil,
		)
		return []any{alWrap((n * 5)), op, ss}
	} else {
		return nil
	}
}

// Cheap prefilter for the first lane; exact validation happens before the backend changes any instruction.
// local
func xaBeA64FmlsCandidateP(is any, i any) any {
	return ((alWrap((i + 10)) <= alLen(is)) &&
		alEqual(xaAirInstOp(alVecRef(is, i)), "v.extract") &&
		alEqual(xaAirInstOp(alVecRef(is, alWrap((i + 3)))), "l.fmsub"))
}

// Rebuild only changed blocks, and compute function-wide use counts lazily on the first candidate.
// local
func xaBeA64FmlsWalk(bs any, b any, i any, vt any, uses any, changed any) any {
	if (b == alLen(bs)) {
		if alTruthy(changed) {
			return bs
		} else {
			return nil
		}
	} else {
		blk := alVecRef(bs, b)
		is := xaAirBlkInsts(blk)
		if (i == alLen(is)) {
			return xaBeA64FmlsWalk(bs, alWrap((b + 1)), 0, vt, uses, changed)
		} else if (!(alTruthy(xaBeA64FmlsCandidateP(is, i)))) {
			return xaBeA64FmlsWalk(bs, b, alWrap((i + 1)), vt, uses, changed)
		} else {
			um := func() any { if alTruthy(uses) { return uses }; return xaAirOptCountUsesBlks(bs, 0, alLen(bs), map[any]any{}) }()
			r := xaBeA64FmlsGroup(is, i, vt, um)
			if (r == nil) {
				return xaBeA64FmlsWalk(bs, b, alWrap((i + 1)), vt, um, changed)
			} else {
				out := xaBeA64FmlsReplace(is, i, r)
				bb := xaAirMkBlk(
					b,
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					out,
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
				)
				return xaBeA64FmlsWalk(vecSet(bs, b, bb), b, alWrap((i + 2)), vt, um, true)
			}
		}
	}
}

// Replace the verified run and retain the surrounding instruction order.
// local
func xaBeA64FmlsReplace(is any, i any, r any) any {
	return xaAirListToVec(
		xaRevPrepend(
			xaAirOptVecToRevList(is, 0, i, nil),
			alCons(nth(1, r), alCons(nth(2, r), reverse(xaAirOptVecToRevList(is, alWrap((i + alHead(r))), alLen(is), nil)))),
		),
	)
}

// Run the combine before allocation so all three packed inputs and any spilled result get correct live ranges.
// local
func xaBeA64FmlsCombine(fn any) any {
	bs := xaAirFnBlocks(fn)
	out := xaBeA64FmlsWalk(bs, 0, 0, xaAirFnValtbl(fn), nil, nil)
	if alTruthy(out) {
		return xaAirOptRebuildFnBi(fn, out, xaAirFnBlkidx(fn))
	} else {
		return fn
	}
}

// MIR build plus allocation `(air-fn mir-res ra-res)` with optional NHR non-safepoint map and AArch64 IPRA leaf clobbers,
// after every dual-width `lv-avx2` arm is legalized into paired 2x128-bit NEON ops (xa-be-a64-neon-w256-fn, falling back
// to xa-air-opt-lv-avx2-strip-fn on unsupported shapes) and the GC-root rule R1 product tag legalization (xa-air-l-r1w-fn).
func xaBeA64RaRematNhrIpra(airFn00 any, fastRaP any, checkP any, target any, fnLblMap any, nhrM any, ipraM any, cspOn any) any {
	airFn0 := xaBeA64NeonF32QuietFn(xaBeA64FmlsCombine(xaAirLR1wFn(xaBeA64NeonW256Fn(airFn00))))
	airFn := func() any { if alTruthy(fastRaP) { return airFn0 }; return xaAirRaRematPresplit(airFn0, target) }()
	mir0 := xaBeA64IpraApply(
		xaBeA64BuildMirWithScanNhrCsp(airFn, target, fnLblMap, nhrM, cspOn),
		airFn,
		ipraM,
	)
	ra0 := func() any { if alTruthy(fastRaP) { return xaAirRaAllocateFastOpts(nth(0, mir0), target, checkP) }; return xaAirRaAllocateOpts(nth(0, mir0), target, checkP) }()
	fn1 := func() any { if alTruthy(fastRaP) { return nil }; return xaAirRaRematFn(airFn, nth(0, mir0), ra0, target) }()
	if (fn1 == nil) {
		return []any{airFn, mir0, ra0}
	} else {
		mir1 := xaBeA64IpraApply(xaBeA64BuildMirWithScanNhrCsp(fn1, target, fnLblMap, nhrM, cspOn), fn1, ipraM)
		ra1 := xaAirRaAllocateOpts(nth(0, mir1), target, checkP)
		if alTruthy(xaAirRaRematBetterP(ra0, ra1)) {
			return []any{fn1, mir1, ra1}
		} else {
			return []any{airFn, mir0, ra0}
		}
	}
}

// `xa-be-a64-ra-remat` lowering direct calls to members of the NHR callee map `nhr-m` as non-safepoint calls.
func xaBeA64RaRematNhr(airFn0 any, fastRaP any, checkP any, target any, fnLblMap any, nhrM any) any {
	return xaBeA64RaRematNhrIpra(airFn0, fastRaP, checkP, target, fnLblMap, nhrM, nil, true)
}

// MIR build plus allocation `(air-fn mir-res ra-res)` with optional AArch64 IPRA narrowed leaf call clobbers.
func xaBeA64RaRematIpra(airFn0 any, fastRaP any, checkP any, target any, fnLblMap any, ipraM any) any {
	return xaBeA64RaRematNhrIpra(airFn0, fastRaP, checkP, target, fnLblMap, nil, ipraM, true)
}

// MIR build plus allocation `(air-fn mir-res ra-res)`: small constants live across a safepoint are first cloned at
// their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function is re-lowered once with the
// spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no larger. The O(N) fast
// allocator does neither.
func xaBeA64RaRemat(airFn0 any, fastRaP any, checkP any, target any, fnLblMap any) any {
	return xaBeA64RaRematIpra(airFn0, fastRaP, checkP, target, fnLblMap, nil)
}

// True when every RA remat fixture source rematerializes through both real backend MIR builders with a smaller frame.
func xaBeA64RematStLoop(srcs any, tx any, ta any) any {
	if (srcs == nil) {
		return true
	} else {
		f := alTail(xaAirParseFunc(alHead(xaStdParseLisp(alHead(srcs)))))
		if (alTruthy(xaAirRaBsRematOkP(f, xaBeX64BuildMir(f, tx), xaBeX64RaRemat(f, nil, true, tx, nil), tx)) &&
			alTruthy(xaAirRaBsRematOkP(
				f,
				xaBeA64BuildMirWithScan(f, ta, nil),
				xaBeA64RaRemat(f, nil, true, ta, nil),
				ta,
			))) {
			return xaBeA64RematStLoop(alTail(srcs), tx, ta)
		} else {
			return nil
		}
	}
}

// Backend-level remat gate (`--call xa-be-a64-remat-selftest`): `(t "remat" 2)` when both fixtures pass on both targets.
func xaBeA64RematSelftest() any {
	srcs := []any{xaAirRaBsRematSrc(), xaAirRaBsRematSrc2()}
	return []any{
		xaBeA64RematStLoop(srcs, xaAirRaTargetX64(), xaAirRaTargetA64()),
		"remat",
		xaListLen(srcs),
	}
}

// `xa-be-a64-compile-fn-with-tgt-sv` with no-heap-regs facts `nhr` and optional module IPRA state `ipra`.
func xaBeA64CompileFnWithTgtSvNhrIpra(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, nhr any, ipra any) any {
	fattrs := xaAirFnAttrs(airLFn0)
	if alTruthy(xaAirVHasAttrP(fattrs, "a64-aead-hw")) {
		fname := xaAirFnName(airLFn0)
		return xaAirOk(
			[]any{
				xaA64AeadLeafIr(fname, xaBeA64FnLbl(fname, fnLblMap)),
				cmod,
				[]any{0, 0, 0, alSym("fast")},
			},
		)
	} else if alTruthy(xaAirVHasAttrP(fattrs, "a64-media-hw")) {
		fname := xaAirFnName(airLFn0)
		return xaAirOk(
			[]any{
				xaA64MediaLeafIr(fname, xaBeA64FnLbl(fname, fnLblMap)),
				cmod,
				[]any{0, 0, 0, alSym("fast")},
			},
		)
	} else if (alTruthy(xaAirVHasAttrP(fattrs, "hw-sha1")) &&
		alTruthy(xaAirVHasAttrP(fattrs, "noguard")) &&
		alEqual(xaAirFnName(airLFn0), "rt_sha1_blocks_shani")) {
		return xaAirOk(
			[]any{
				xaA64Sha1HwIr(xaBeA64FnLbl("rt_sha1_blocks_shani", fnLblMap)),
				cmod,
				[]any{0, 0, 0, alSym("fast")},
			},
		)
	} else {
		return xaBeA64CompileAirFnSvIpra(
			airLFn0,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			target,
			svM,
			nhr,
			ipra,
			nil,
		)
	}
}

// Dump-evidence compile of one AIR-L function (checked, no IPRA): the payload of xa-be-a64-compile-fn-with-tgt-sv-nhr
// extended with the entry's ` (ev 1 ...)` text bound to the compiled AIR-L function (xa-be-a64-csp-bind-ev) and that
// function itself, which the dump prints as its AIR-L.
func xaBeA64CompileFnEv(airLFn0 any, fnLblMap any, dataMap any, cmod any, target any, svM any, nhr any) any {
	fattrs := xaAirFnAttrs(airLFn0)
	if alTruthy(xaAirVHasAttrP(fattrs, "a64-aead-hw")) {
		fname := xaAirFnName(airLFn0)
		ir := xaA64AeadLeafIr(fname, xaBeA64FnLbl(fname, fnLblMap))
		return xaAirOk([]any{ir, cmod, []any{0, 0, 0, alSym("fast")}, xaBeA64MirDumpEv(airLFn0, ir), airLFn0})
	} else if alTruthy(xaAirVHasAttrP(fattrs, "a64-media-hw")) {
		fname := xaAirFnName(airLFn0)
		ir := xaA64MediaLeafIr(fname, xaBeA64FnLbl(fname, fnLblMap))
		return xaAirOk([]any{ir, cmod, []any{0, 0, 0, alSym("fast")}, xaBeA64MirDumpEv(airLFn0, ir), airLFn0})
	} else if (alTruthy(xaAirVHasAttrP(fattrs, "hw-sha1")) &&
		alTruthy(xaAirVHasAttrP(fattrs, "noguard")) &&
		alEqual(xaAirFnName(airLFn0), "rt_sha1_blocks_shani")) {
		ir := xaA64Sha1HwIr(xaBeA64FnLbl("rt_sha1_blocks_shani", fnLblMap))
		return xaAirOk([]any{ir, cmod, []any{0, 0, 0, alSym("fast")}, xaBeA64MirDumpEv(airLFn0, ir), airLFn0})
	} else {
		return xaBeA64CompileAirFnSvIpra(
			airLFn0,
			fnLblMap,
			dataMap,
			cmod,
			nil,
			true,
			target,
			svM,
			nhr,
			nil,
			true,
		)
	}
}

// `xa-be-a64-compile-fn-with-tgt-sv` with no-heap-regs facts `nhr` (nil, `'local`, or a module NHR map).
func xaBeA64CompileFnWithTgtSvNhr(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, nhr any) any {
	return xaBeA64CompileFnWithTgtSvNhrIpra(
		airLFn0,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		svM,
		nhr,
		nil,
	)
}

// Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target, optional `sv-m`, and optional IPRA state.
func xaBeA64CompileFnWithTgtIpra(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, ipra any) any {
	return xaBeA64CompileFnWithTgtSvNhrIpra(
		airLFn0,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		svM,
		nil,
		ipra,
	)
}

// Compile one AIR-L function body to peephole-optimized AArch64 IR with resolved NHR call facts `nhr` and optional IPRA state.
// local
func xaBeA64CompileAirFnSvIpra(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, nhr any, ipra any, evP any) any {
	airLFn0b := func() any { if alTruthy(fastRaP) { return airLFn0 }; return xaBeA64HoistLoopConsts(airLFn0) }()
	ipraM := func() any { if (ipra == nil) { return nil }; return alVecRef(ipra, 1) }()
	ipraLblM := func() any { if (ipra == nil) { return nil }; return alVecRef(ipra, 2) }()
	rm := xaBeA64RaRematNhrIpra(
		airLFn0b,
		fastRaP,
		checkP,
		target,
		fnLblMap,
		xaBeA64NhrResolve(nhr, airLFn0b, cmod, fastRaP),
		ipraM,
		xaBeA64CspModeOkP(cmod, fastRaP, fnLblMap),
	)
	airLFn := nth(0, rm)
	mirRes := nth(1, rm)
	mfn := nth(0, mirRes)
	vmap := nth(1, mirRes)
	bmap := nth(3, mirRes)
	cloSelfVids := nth(4, mirRes)
	fscan := nth(5, mirRes)
	callUseM := xaBeA64IpraPatchCuse(nth(6, mirRes), ipraLblM)
	raRes := nth(2, rm)
	raChk := func() any { if alTruthy(checkP) { return xaAirRaCheckResult(mfn, target, raRes) }; return []any{true, nil} }()
	if (nth(0, raChk) == nil) {
		return xaAirErr(alCat("Post-RA check failed in ", alCat(xaAirFnName(airLFn), alCat(": ", xaBeA64JoinErrs(nth(1, raChk))))))
	} else {
		fname := xaAirFnName(airLFn)
		noguardP := xaAirVHasAttrP(xaAirFnAttrs(airLFn), "noguard")
		blks := xaAirFnBlocks(airLFn)
		nblks := xaAirVNblks(blks)
		blRes := xaBeA64ReserveBlkLbls(nblks, cmod)
		blkLblMap := alHead(blRes)
		cmod1 := alTail(blRes)
		locMap := alOr(xaAirRaResLocVec(raRes), func() any { return xaAirRaResLocMap(raRes) })
		nVregs := alLen(xaAirRaMfnVregs(mfn))
		useCntM := alCons(vmap, xaBeA64CountFnUsesV(blks, nblks, vmap, nVregs))
		hasSw := nth(2, fscan)
		hasFp := nth(3, fscan)
		bjoinM0 := xaBeA64BuildBoolJoins(blks, 0, nblks, useCntM, map[any]any{})
		bjoinM := func() any { if (alLen(bjoinM0) == 0) { return nil }; return bjoinM0 }()
		emitOrd0 := xaBeA64PartitionColdOrderEx(xaAirRaResOrder(raRes), blks, bjoinM, nil, nil)
		emitOrd := alHead(xaAirOptLoopLayout(emitOrd0, blks, bmap, nil, nil))
		fr0 := xaBeA64BuildFrameWithScan(airLFn, mfn, raRes, nth(2, mirRes), fscan, nil)
		em0r := xaBeA64EmitFnBodyEx(
			airLFn,
			raRes,
			locMap,
			vmap,
			fr0,
			target,
			cloSelfVids,
			fnLblMap,
			dataMap,
			blkLblMap,
			bmap,
			useCntM,
			bjoinM,
			emitOrd,
			hasSw,
			cmod1,
			evP,
		)
		em0 := xaBeA64EvStripEm(evP, em0r)
		needRetry := alAnd(xaBeA64FrFramelessP(fr0), func() any { return xaBeA64IrUsesNegFpP(alHead(em0)) })
		fr := func() any { if alTruthy(needRetry) { return xaBeA64BuildFrameWithScan(airLFn, mfn, raRes, nth(2, mirRes), fscan, true) }; return fr0 }()
		emr := func() any {
			if alTruthy(needRetry) {
				return xaBeA64EmitFnBodyEx(
					airLFn,
					raRes,
					locMap,
					vmap,
					fr,
					target,
					cloSelfVids,
					fnLblMap,
					dataMap,
					blkLblMap,
					bmap,
					useCntM,
					bjoinM,
					emitOrd,
					hasSw,
					cmod1,
					evP,
				)
			} else {
				return em0r
			}
		}()
		em := func() any { if alTruthy(needRetry) { return xaBeA64EvStripEm(evP, emr) }; return em0 }()
		safeSlotMin := func() any {
			if alTruthy(hasFp) {
				return 0
			} else if (xaBeA64FrAllocaBase(fr) < 0) {
				return xaBeA64FrTmp3(fr)
			} else {
				return -1000000000
			}
		}()
		isrP := xaAirVHasAttrP(xaAirFnAttrs(airLFn), "isr")
		rawMvP := xaAirIntFnRawMvP(airLFn)
		bpLbls := xaBeA64BpLblMap(blks, 0, nblks, blkLblMap, map[any]any{})
		irPre := func() any { if alTruthy(isrP) { return alHead(em) }; return xaBeA64PeepPre(alHead(em)) }()
		irPeep := func() any { if alTruthy(isrP) { return irPre }; return xaBeA64PeepholeCoreSvBp(irPre, safeSlotMin, hasSw, callUseM, svM, rawMvP, bpLbls) }()
		irTco := func() any { if (alTruthy(isrP) || alTruthy(rawMvP)) { return irPeep }; return xaBeA64PeepSiblingTco(irPeep, fr, hasFp, svM) }()
		irRcs := func() any { if alTruthy(isrP) { return irTco }; return xaBeA64RemapCalleeSavedEx(irTco, fr, cloSelfVids, hasFp, callUseM, rawMvP) }()
		irDss := func() any { if alTruthy(isrP) { return irRcs }; return xaBeA64DeadSlotStores(irRcs, fr, safeSlotMin, hasFp) }()
		irTrim := xaBeA64TrimFrame(irDss, fr)
		irCcsw := func() any { if alTruthy(isrP) { return irTrim }; return xaBeA64ColdCallSwEx(irTrim, fr, cloSelfVids, hasFp, callUseM, rawMvP, alTail(em)) }()
		swRes := func() any {
			if (alTruthy(isrP) ||
				(alTruthy(rawMvP) && alTruthy(xaBeA64IrHasExactOpP(irCcsw, []any{alSym("str-x"), 31, 28, 224})))) {
				return alCons(irCcsw, alTail(em))
			} else {
				return xaBeA64ShrinkWrap(irCcsw, fr, noguardP, hasFp, alTail(em))
			}
		}()
		irScm := func() any { if alTruthy(isrP) { return alHead(swRes) }; return xaBeA64PeepSinkColdMov(alHead(swRes)) }()
		irThr := xaBeA64PeepThreadJmpsLate(irScm, bpLbls)
		hasVol := xaBeA64FnHasVolP(blks, 0, nblks)
		irPost := func() any { if alTruthy(isrP) { return irThr }; return xaBeA64PeepPost(irThr) }()
		irPair := xaBeA64PeepPairLdstBp(irPost, alOr(hasVol, func() any { return isrP }), bpLbls)
		irRelo := func() any { if alTruthy(isrP) { return irPair }; return xaBeA64PeepFinalReloads(irPair, safeSlotMin, nil) }()
		noTcP := xaAirVHasAttrP(xaAirFnAttrs(airLFn), "no-tc")
		singleRetP := alAnd(
			noTcP,
			func() any {
				return alAnd(
					(!alTruthy(rawMvP)),
					func() any {
						return alAnd(
							(xaListLen(xaAirFnRets(airLFn)) <= 1),
							func() any {
								return xaBeA64NoMvFwdBlksP(blks, 0, nblks)
							},
						)
					},
				)
			},
		)
		irPp := func() any { if alTruthy(isrP) { return irRelo }; return xaBeA64StripSvNomv(xaBeA64PostPeep(irRelo, callUseM, singleRetP, rawMvP), airLFn) }()
		newCmod := alTail(swRes)
		nGcSlots := xaBeA64FrNTot(fr)
		totBytes := xaBeA64FrTotBelow(fr)
		irList := func() any { if alTruthy(isrP) { return irPp }; return xaBeA64CompactRawFrame(irPp, noTcP, noguardP, xaBeA64FrCountedP(fr), hasFp, ipraLblM) }()
		minGuard := func() any { if alTruthy(xaBeA64FrFramelessP(fr)) { return 0 }; return alWrap((totBytes + 16)) }()
		chk := func() any { if alTruthy(checkP) { return xaBeA64CheckIrFull(irList, xaBeA64FrCountedP(fr), nGcSlots, noguardP, minGuard) }; return alCons(true, nil) }()
		dfin := xaDwsA64FinishFn(
			irList,
			alTail(em),
			xaBeA64FnLbl(fname, fnLblMap),
			airLFn,
			locMap,
			vmap,
			fr,
			(!(alEq(irRcs, irTco))),
			(!(alEq(irList, irPp))),
			newCmod,
			evP,
		)
		if (alHead(chk) == nil) {
			return xaAirErr(alCat("Post-emission A64 IR check failed in ", alCat(fname, alCat(": ", xaBeA64JoinErrs(alTail(chk))))))
		} else {
			return xaAirOk(
				xaBeA64EvPayload(
					evP,
					alHead(dfin),
					alTail(dfin),
					[]any{nVregs, nGcSlots, totBytes, xaAirRaResMode(raRes)},
					[]any{
						airLFn,
						mfn,
						raRes,
						emitOrd,
						fnLblMap,
						alHead(emr),
						alHead(em),
						vmap,
						locMap,
						blkLblMap,
						xaBeA64OwnChain(
							evP,
							func() any { if alTruthy(evP) { return alTail(xaBeA64EvSplit(alHead(emr), -1, -1, nil, nil, nil, nil)) }; return nil }(),
							[]any{
								alHead(em),
								irPre,
								irPeep,
								irTco,
								irRcs,
								irDss,
								irTrim,
								irCcsw,
								alHead(swRes),
								irScm,
								irThr,
								irPost,
								irPair,
								irRelo,
								irPp,
								irList,
							},
						),
						nil,
						fr,
					},
				),
			)
		}
	}
}

// Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target and optional `sv-m`.
func xaBeA64CompileFnWithTgtSv(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any) any {
	return xaBeA64CompileFnWithTgtIpra(airLFn0, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, nil)
}

// Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target: MIR build,
// full or fast RA, optimistic frameless emission with automatic framed retry, and optional IR check.
func xaBeA64CompileFnWithTgt(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any) any {
	return xaBeA64CompileFnWithTgtSv(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil)
}

// Compile one AIR-L function to peephole-optimized AArch64 IR using a fresh AArch64 RA target.
func xaBeA64CompileFnOpts(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any) any {
	return xaBeA64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetA64())
}

// Compile one AIR-L function to AArch64 IR with post-RA and post-emission checks enabled.
func xaBeA64CompileFn(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any) any {
	return xaBeA64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, true)
}

// Build a lookup map from AIR module `(data name kind payload)` declarations.
func xaBeA64BuildDataMapLoop(entries any, dm any) any {
	if (entries == nil) {
		return dm
	} else {
		d := alHead(entries)
		return xaBeA64BuildDataMapLoop(
			alTail(entries),
			alPut(dm, alStr(nth(0, d)), []any{alStr(nth(1, d)), nth(2, d)}),
		)
	}
}

// Compile a list of AIR-L functions sequentially with a hoisted RA target and optional module IPRA while threading `cmod`.
// local
func xaBeA64CompileModLoopIpra(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, ipra any, acc any) any {
	if (funcs == nil) {
		return xaAirOk([]any{reverse(acc), cmod})
	} else {
		fn := alHead(funcs)
		res := xaBeA64CompileFnWithTgtIpra(fn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil, ipra)
		if alTruthy(xaAirErrP(res)) {
			return res
		} else {
			payload := alTail(res)
			fnIr := nth(0, payload)
			cmod1 := nth(1, payload)
			ipra1 := xaBeA64IpraRecord(ipra, fn, fnIr)
			return xaBeA64CompileModLoopIpra(
				alTail(funcs),
				fnLblMap,
				dataMap,
				cmod1,
				fastRaP,
				checkP,
				target,
				ipra1,
				alCons(xaBeA64IpraAlign(fnIr, fn, ipra), acc),
			)
		}
	}
}

// Compile a list of AIR-L functions sequentially with a hoisted RA target while threading `cmod`.
func xaBeA64CompileModLoopWithTgt(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, acc any) any {
	return xaBeA64CompileModLoopIpra(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		xaBeA64IpraInit(funcs),
		acc,
	)
}

// Compile a list of AIR-L functions sequentially while hoisting the AArch64 RA target once.
func xaBeA64CompileModLoopOpts(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, acc any) any {
	return xaBeA64CompileModLoopWithTgt(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		xaAirRaTargetA64(),
		acc,
	)
}

// Compile a module's functions sequentially with post-RA and post-emission checks enabled.
func xaBeA64CompileModLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, acc any) any {
	return xaBeA64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, true, acc)
}

// Fork a clean per-worker `cmod` with a disjoint label-id base and empty local intern logs for parallel compilation.
func xaBeA64CmodChunkInit(mod any, baseId any) any {
	v := alTail(alTail(alTail(mod)))
	nv := alPut(alPut(alPut(alPut(alPut(alPut(alPut(v, 5, nil), 7, nil), 9, nil), 11, nil), 12, nil), 13, nil), 23, xaDwsDbgWorker(alAt(v, 23), baseId))
	return alCons(nil, alCons(nil, alCons(baseId, nv)))
}

// Write merged symbol/string/bigint/quote/data intern tables and advanced id counter back into `cmod`.
func xaBeA64CmodMergeFinal(mod any, newId any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	v := alTail(alTail(alTail(mod)))
	v1 := alPut(alPut(alPut(alPut(v, 6, syms), 7, symord), 8, strs), 9, strord)
	v2 := alPut(alPut(alPut(alPut(v1, 10, bigs), 11, bigord), 12, quos), 13, data)
	return alCons(nil, alCons(nil, alCons(newId, alPut(v2, 5, nil))))
}

// Split the first `k` items off a work list to partition functions across parallel compiler workers.
func xaBeA64ParTakeDrop(xs any, k any, acc any) any {
	if ((k <= 0) || (xs == nil)) {
		return alCons(reverse(acc), xs)
	} else {
		return xaBeA64ParTakeDrop(alTail(xs), (k - 1), alCons(alHead(xs), acc))
	}
}

// Merge a worker's newly interned symbol, string, or bigint entries into the master lookup map.
func xaBeA64ParMergeIntern(ord any, tbl any) any {
	if (ord == nil) {
		return tbl
	} else {
		it := alHead(ord)
		t0 := func() any { if (tbl == nil) { return map[any]any{} }; return tbl }()
		if (!(alHas(t0, alTail(it)))) {
			return xaBeA64ParMergeIntern(alTail(ord), alPut(t0, alTail(it), alHead(it)))
		} else {
			return xaBeA64ParMergeIntern(alTail(ord), t0)
		}
	}
}

// Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges and optional `sv-m`.
func xaBeA64ParSplitTasksSv(funcs any, k any, nworkers any, q any, r any, id0 any, idStep any, cmod any, fnLblMap any, dataMap any, fastRaP any, checkP any, svM any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := (q + func() any { if (k < r) { return 1 }; return 0 }())
		pr := xaBeA64ParTakeDrop(funcs, ck, nil)
		task := []any{(id0 + ((k + 1) * idStep)), alHead(pr), cmod, fnLblMap, dataMap, fastRaP, checkP, svM}
		return xaBeA64ParSplitTasksSv(
			alTail(pr),
			(k + 1),
			nworkers,
			q,
			r,
			id0,
			idStep,
			cmod,
			fnLblMap,
			dataMap,
			fastRaP,
			checkP,
			svM,
			alCons(task, acc),
		)
	}
}

// Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges.
func xaBeA64ParSplitTasks(funcs any, k any, nworkers any, q any, r any, id0 any, idStep any, cmod any, fnLblMap any, dataMap any, fastRaP any, checkP any, acc any) any {
	return xaBeA64ParSplitTasksSv(
		funcs,
		k,
		nworkers,
		q,
		r,
		id0,
		idStep,
		cmod,
		fnLblMap,
		dataMap,
		fastRaP,
		checkP,
		nil,
		acc,
	)
}

// Worker entry point compiling one chunk of AIR-L functions to AArch64 IR lists.
func xaBeA64ParCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	cmod := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	fastRaP := nth(5, task)
	checkP := nth(6, task)
	m0 := xaBeA64CmodChunkInit(cmod, baseId)
	return xaBeA64CompileModLoopOpts(chunkFuncs, fnLblMap, dataMap, m0, fastRaP, checkP, nil)
}

// Merge parallel worker IR lists and intern tables back into deterministic order.
func xaBeA64ParMergeRes(resVec any, idx any, nchunks any, cmod any, newId any, irsRev any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(irsRev),
				xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data),
			},
		)
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			pl := alTail(cr)
			cirs := nth(0, pl)
			cm := nth(1, pl)
			csymord := xaCmodXcmsymord(cm)
			cstrord := xaCmodXcmstrord(cm)
			cbigord := xaCmodXcmbigord(cm)
			cquos := xaCmodXcmquos(cm)
			cdata := xaCmodXcmdata(cm)
			return xaBeA64ParMergeRes(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				xaDwsMergeDbgCm(cmod, cm),
				newId,
				xaRevPrepend(cirs, irsRev),
				xaBeA64ParMergeIntern(csymord, syms),
				xaAppendFast(csymord, symord),
				xaBeA64ParMergeIntern(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaBeA64ParMergeIntern(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(cquos, quos),
				xaAppendFast(cdata, data),
			)
		}
	}
}

// Compile AIR-L functions on 8 `pmap-vec` workers when `nfuncs >= 32` (quote labels pre-registered), else sequentially.
func xaBeA64CompileModPar(funcs any, fnLblMap any, dataMap any, cmod0 any, fastRaP any, checkP any) any {
	nfuncs := xaListLen(funcs)
	cmod := func() any { if (nfuncs < 32) { return cmod0 }; return xaCmodPreregQuoteDm(dataMap, cmod0) }()
	if (nfuncs < 32) {
		return xaBeA64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, nil)
	} else {
		nworkers := 8
		q := alDiv(nfuncs, nworkers)
		r := alMod(nfuncs, nworkers)
		id0 := xaCmodXcmid(cmod)
		idStep := 10000000
		tasks := xaBeA64ParSplitTasks(
			funcs,
			0,
			nworkers,
			q,
			r,
			id0,
			idStep,
			cmod,
			fnLblMap,
			dataMap,
			fastRaP,
			checkP,
			nil,
		)
		resVec := pmapVec(xaBeA64ParCompileChunk, tasks)
		newId := (id0 + ((nworkers + 1) * idStep))
		return xaBeA64ParMergeRes(
			resVec,
			0,
			nworkers,
			cmod,
			newId,
			nil,
			xaCmodXcmsyms(cmod),
			xaCmodXcmsymord(cmod),
			xaCmodXcmstrs(cmod),
			xaCmodXcmstrord(cmod),
			xaCmodXcmbigs(cmod),
			xaCmodXcmbigord(cmod),
			xaCmodXcmquos(cmod),
			xaCmodXcmdata(cmod),
		)
	}
}

// Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk using optional module `sv-m`.
func xaBeA64CompileFnsPackedLoopSv(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, sst any, svM any) any {
	return xaBeA64CompileFnsPackedLoopNhr(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		sst,
		svM,
		nil,
	)
}

// `xa-be-a64-compile-fns-packed-loop-sv` threading no-heap-regs facts `nhr` (see `xa-be-a64-nhr-resolve`).
func xaBeA64CompileFnsPackedLoopNhr(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, sst any, svM any, nhr any) any {
	if (funcs == nil) {
		return xaAirOk([]any{xaBeA64StreamFinishChunk(sst), cmod})
	} else {
		res := xaBeA64CompileFnWithTgtSvNhr(
			alHead(funcs),
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			target,
			svM,
			nhr,
		)
		if alTruthy(xaAirErrP(res)) {
			return res
		} else {
			payload := alTail(res)
			cmod1 := nth(1, payload)
			fnIr := xaBeA64QsGuardFnIr(nth(0, payload), cmod1, cmod)
			sst1 := xaBeA64StreamAddFnIr(fnIr, 0, sst)
			return xaBeA64CompileFnsPackedLoopNhr(
				alTail(funcs),
				fnLblMap,
				dataMap,
				cmod1,
				fastRaP,
				checkP,
				target,
				sst1,
				svM,
				nhr,
			)
		}
	}
}

// Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk to bound peak memory.
func xaBeA64CompileFnsPackedLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, sst any) any {
	return xaBeA64CompileFnsPackedLoopSv(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, target, sst, nil)
}

// Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
func xaBeA64ParCompilePackedChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	cmod := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	fastRaP := nth(5, task)
	checkP := nth(6, task)
	svM := func() any { if (xaListLen(task) > 7) { return nth(7, task) }; return nil }()
	nhr := func() any { if (xaListLen(task) > 8) { return nth(8, task) }; return nil }()
	m0 := xaBeA64CmodChunkInit(cmod, baseId)
	return xaBeA64CompileFnsPackedLoopNhr(
		chunkFuncs,
		fnLblMap,
		dataMap,
		m0,
		fastRaP,
		checkP,
		xaAirRaTargetA64(),
		xaBeA64StreamNew(0, nil),
		svM,
		nhr,
	)
}

// Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
func xaBeA64ParMergePackedRes(resVec any, idx any, nchunks any, cmod any, newId any, chunksRev any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(chunksRev),
				xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data),
			},
		)
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			pl := alTail(cr)
			ch := nth(0, pl)
			cm := nth(1, pl)
			csymord := xaCmodXcmsymord(cm)
			cstrord := xaCmodXcmstrord(cm)
			cbigord := xaCmodXcmbigord(cm)
			cquos := xaCmodXcmquos(cm)
			cdata := xaCmodXcmdata(cm)
			return xaBeA64ParMergePackedRes(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				xaDwsMergeDbgCm(cmod, cm),
				newId,
				alCons(ch, chunksRev),
				xaBeA64ParMergeIntern(csymord, syms),
				xaAppendFast(csymord, symord),
				xaBeA64ParMergeIntern(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaBeA64ParMergeIntern(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(cquos, quos),
				xaAppendFast(cdata, data),
			)
		}
	}
}

// Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
func xaBeA64CompileModPackedPar(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any) any {
	return xaBeA64CompileModPackedParNhr(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, nil)
}

// `xa-be-a64-compile-mod-packed-par` with no-heap-regs facts `nhr` (nil for runtime modules, a module map for user code).
func xaBeA64CompileModPackedParNhr(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, nhr any) any {
	nfuncs := xaListLen(funcs)
	svM := xaBeA64ComputeSvLbls(funcs, fnLblMap)
	if ((nfuncs < 32) || (!(xaCmodSandboxP(cmod) == nil))) {
		r := xaBeA64CompileFnsPackedLoopNhr(
			funcs,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			xaAirRaTargetA64(),
			xaBeA64StreamNew(0, nil),
			svM,
			nhr,
		)
		if alTruthy(xaAirErrP(r)) {
			return r
		} else {
			return xaAirOk([]any{[]any{nth(0, alTail(r))}, nth(1, alTail(r))})
		}
	} else {
		nworkers := 8
		q := alDiv(nfuncs, nworkers)
		r := alMod(nfuncs, nworkers)
		id0 := xaCmodXcmid(cmod)
		idStep := 10000000
		tasks := xaBeA64ParTasksAddNhr(
			xaBeA64ParSplitTasksSv(
				funcs,
				0,
				nworkers,
				q,
				r,
				id0,
				idStep,
				cmod,
				fnLblMap,
				dataMap,
				fastRaP,
				checkP,
				svM,
				nil,
			),
			0,
			nworkers,
			nhr,
		)
		resVec := pmapVec(xaBeA64ParCompilePackedChunk, tasks)
		newId := (id0 + ((nworkers + 1) * idStep))
		return xaBeA64ParMergePackedRes(
			resVec,
			0,
			nworkers,
			cmod,
			newId,
			nil,
			xaCmodXcmsyms(cmod),
			xaCmodXcmsymord(cmod),
			xaCmodXcmstrs(cmod),
			xaCmodXcmstrord(cmod),
			xaCmodXcmbigs(cmod),
			xaCmodXcmbigord(cmod),
			xaCmodXcmquos(cmod),
			xaCmodXcmdata(cmod),
		)
	}
}

// Analyze only the raw forms that can affect the single-value return summary. The lowered worker audit
// below makes this prediction safe even if a future Alien-S construct is not recognized here.
// local
func xaBeA64RtSvBody(xs any, next any, deps any, fnLblMap any) any {
	if (xs == nil) {
		if (next == nil) {
			return alCons(true, deps)
		} else {
			return xaBeA64RtSvBody(alHead(next), alTail(next), deps, fnLblMap)
		}
	} else if (!pairp(alHead(xs))) {
		return xaBeA64RtSvBody(alTail(xs), next, deps, fnLblMap)
	} else {
		f := alHead(xs)
		op := alHead(f)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("ret"):
			if pairp(alTail(alTail(f))) {
				return nil
			} else {
				return xaBeA64RtSvBody(alTail(xs), next, deps, fnLblMap)
			}
		case alSym("tailcall-clo"):
			return nil
		case alSym("tailcall"):
			nm := xaAirRtLblStr(alHead(alTail(f)))
			if alTruthy(xaAirRtNogcExtP(nm)) {
				if alTruthy(xaBeA64PeepRtSvP(nm)) {
					return xaBeA64RtSvBody(alTail(xs), next, deps, fnLblMap)
				} else {
					return nil
				}
			} else {
				return xaBeA64RtSvBody(alTail(xs), next, alCons(xaBeA64FnLbl(nm, fnLblMap), deps), fnLblMap)
			}
		case alSym("impl"):
			return xaBeA64RtSvBody(xaAirRtPickImpl(alTail(f), "aarch64"), alCons(alTail(xs), next), deps, fnLblMap)
		default:
			return xaBeA64RtSvBody(f, alCons(alTail(xs), next), deps, fnLblMap)
		}
	}
}

// Seed the shared return map and tail dependencies with the original (not lowered) runtime form order.
// local
func xaBeA64RtSvInit(rforms any, fnLblMap any, svM any, deps any) any {
	if (rforms == nil) {
		return xaBeA64SvFixpoint(deps, svM)
	} else {
		hdr := xaAirRtParseRoutineHdr(alHead(rforms))
		nm := xaBeA64FnLbl(alHead(hdr), fnLblMap)
		r := xaBeA64RtSvBody(nth(4, hdr), nil, nil, fnLblMap)
		if (r == nil) {
			return xaBeA64RtSvInit(alTail(rforms), fnLblMap, svM, deps)
		} else {
			return xaBeA64RtSvInit(
				alTail(rforms),
				fnLblMap,
				alPut(svM, nm, true),
				func() any { if (alTail(r) == nil) { return deps }; return alCons(alCons(nm, alTail(r)), deps) }(),
			)
		}
	}
}

// Confirm global predictions against each lowered AIR-L function and the same tail dependency relation.
// local
func xaBeA64RtSvMatchesP(fns any, fnLblMap any, svM any) any {
	if (fns == nil) {
		return true
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		nm := xaBeA64FnLbl(xaAirFnName(fn), fnLblMap)
		r := xaBeA64SvScanBlks(blks, 0, xaAirVNblks(blks), fnLblMap, nil)
		ok := alAnd(alHead(r), func() any { return xaBeA64SvDepsOkP(alTail(r), svM) })
		return alAnd(
			alEqual((!(ok == nil)), alHas(svM, nm)),
			func() any {
				return xaBeA64RtSvMatchesP(alTail(fns), fnLblMap, svM)
			},
		)
	}
}

// Build round-robin balanced AArch64 runtime worker tasks from bucket map `bmap`.
// local
func xaBeA64RrRtTasks(bmap any, k any, nworkers any, id0 any, idStep any, cmod any, fnLblMap any, dataMap any, fastP any, shared any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaBeA64RrRtTasks(
			bmap,
			alWrap((k + 1)),
			nworkers,
			id0,
			idStep,
			cmod,
			fnLblMap,
			dataMap,
			fastP,
			shared,
			alCons([]any{
				(id0 + ((k + 1) * idStep)),
				reverse(xaSbGetVal(k, bmap)),
				cmod,
				fnLblMap,
				dataMap,
				fastP,
				nil,
				shared,
			}, acc),
		)
	}
}

// Lower and assemble one trusted runtime slice on the same worker, keeping AIR-L off the handoff path.
// local
func xaBeA64FullRtChunk(task any) any {
	rtLbls := nth(3, task)
	shared := nth(7, task)
	fns := xaAirRtLowerRoutines(nth(1, task), "aarch64", alHead(shared))
	svM := alTail(shared)
	cm := xaBeA64CmodChunkInit(nth(2, task), alHead(task))
	if alTruthy(xaBeA64RtSvMatchesP(fns, rtLbls, svM)) {
		return xaBeA64CompileFnsPackedLoopSv(
			fns,
			rtLbls,
			nth(4, task),
			cm,
			nth(5, task),
			nil,
			xaAirRaTargetA64(),
			xaBeA64StreamNew(0, nil),
			svM,
		)
	} else {
		return nil
	}
}

// A prediction mismatch discards every packed worker result before linking.
// local
func xaBeA64FullRtLoweredP(chunks any, i any, n any) any {
	return alOr(
		(i >= n),
		func() any {
			return alAnd(
				(!(alAt(chunks, i) == nil)),
				func() any {
					return xaBeA64FullRtLoweredP(chunks, alWrap((i + 1)), n)
				},
			)
		},
	)
}

// Partition runtime forms round-robin across workers, exchanging packed code instead of lowered AIR-L.
func xaBeA64CompileFullRtPacked(rforms any, sigs any, fnLblMap any, dataMap any, cmod any) any {
	n := xaListLen(rforms)
	nworkers := func() any { if (n >= 120) { return 8 }; return 4 }()
	id0 := xaCmodXcmid(cmod)
	idStep := 10000000
	svM := xaBeA64RtSvInit(rforms, fnLblMap, map[any]any{}, nil)
	if ((n < 48) || (!(xaCmodSandboxP(cmod) == nil))) {
		return xaBeA64CompileModPackedPar(
			xaAirRtLowerRoutines(rforms, "aarch64", sigs),
			fnLblMap,
			dataMap,
			cmod,
			nil,
			nil,
		)
	} else {
		bmap := xaAirRrDealLoop(rforms, 0, nworkers, map[any]any{})
		tasks := xaBeA64RrRtTasks(
			bmap,
			0,
			nworkers,
			id0,
			idStep,
			cmod,
			fnLblMap,
			dataMap,
			nil,
			alCons(sigs, svM),
			nil,
		)
		resVec := pmapVec(xaBeA64FullRtChunk, tasks)
		newId := alWrap((id0 + alWrap((alWrap((nworkers + 1)) * idStep))))
		if alTruthy(xaBeA64FullRtLoweredP(resVec, 0, nworkers)) {
			return xaBeA64ParMergePackedRes(
				resVec,
				0,
				nworkers,
				cmod,
				newId,
				nil,
				xaCmodXcmsyms(cmod),
				xaCmodXcmsymord(cmod),
				xaCmodXcmstrs(cmod),
				xaCmodXcmstrord(cmod),
				xaCmodXcmbigs(cmod),
				xaCmodXcmbigord(cmod),
				xaCmodXcmquos(cmod),
				xaCmodXcmdata(cmod),
			)
		} else {
			return xaBeA64CompileModPackedPar(
				xaAirRtLowerRoutines(rforms, "aarch64", sigs),
				fnLblMap,
				dataMap,
				cmod,
				nil,
				nil,
			)
		}
	}
}

// Return true for known single-value Alien builtins guaranteed to return 1 value with `[x28+224] == 0`.
func xaBeA64AstSvBuiltinP(bn any) any {
	return (stringp(bn) &&
		(alLen(bn) >= 1) &&
		(alEqual(bn, "+") ||
			alEqual(bn, "-") ||
			alEqual(bn, "*") ||
			alEqual(bn, "/") ||
			alEqual(bn, "mod") ||
			alEqual(bn, "fx+") ||
			alEqual(bn, "fx-") ||
			alEqual(bn, "fx*") ||
			alEqual(bn, "fx/") ||
			alEqual(bn, "fxmod") ||
			alEqual(bn, "fxand") ||
			alEqual(bn, "fxor") ||
			alEqual(bn, "fxxor") ||
			alEqual(bn, "fxshl") ||
			alEqual(bn, "fxshr") ||
			alEqual(bn, "fx=") ||
			alEqual(bn, "fx<") ||
			alEqual(bn, "fx<=") ||
			alEqual(bn, "fx>") ||
			alEqual(bn, "fx>=") ||
			alEqual(bn, "=") ||
			alEqual(bn, "<") ||
			alEqual(bn, "<=") ||
			alEqual(bn, ">") ||
			alEqual(bn, ">=") ||
			alEqual(bn, "eq") ||
			alEqual(bn, "equal") ||
			alEqual(bn, "null") ||
			alEqual(bn, "not") ||
			alEqual(bn, "pairp") ||
			alEqual(bn, "symbolp") ||
			alEqual(bn, "stringp") ||
			alEqual(bn, "numberp") ||
			alEqual(bn, "f64p") ||
			alEqual(bn, "vecp") ||
			alEqual(bn, "mapp") ||
			alEqual(bn, "car") ||
			alEqual(bn, "cdr") ||
			alEqual(bn, "cadr") ||
			alEqual(bn, "cddr") ||
			alEqual(bn, "caar") ||
			alEqual(bn, "cdar") ||
			alEqual(bn, "cons") ||
			alEqual(bn, "list") ||
			alEqual(bn, "vec") ||
			alEqual(bn, "len") ||
			alEqual(bn, "length") ||
			alEqual(bn, "at") ||
			alEqual(bn, "put") ||
			alEqual(bn, "get") ||
			alEqual(bn, "get-or") ||
			alEqual(bn, "has") ||
			alEqual(bn, "del") ||
			alEqual(bn, "cat") ||
			alEqual(bn, "sub") ||
			alEqual(bn, "byte") ||
			alEqual(bn, "char-code") ||
			alEqual(bn, "char-code-at") ||
			alEqual(bn, "substring") ||
			alEqual(bn, "reverse") ||
			alEqual(bn, "string-append") ||
			alEqual(bn, "string-downcase") ||
			alEqual(bn, "bytes-concat") ||
			alEqual(bn, "bytes-skip-ws") ||
			alEqual(bn, "bytes-scan-atom") ||
			alEqual(bn, "bytes-find-byte") ||
			alEqual(bn, "bytes-find-html-special") ||
			alEqual(bn, "str-range-to-sym") ||
			alEqual(bn, "str-range-to-str") ||
			alEqual(bn, "slice") ||
			alEqual(bn, "vec-ref") ||
			alEqual(bn, "vec-len") ||
			alEqual(bn, "map") ||
			alEqual(bn, "make-map") ||
			alEqual(bn, "map-get") ||
			alEqual(bn, "map-put") ||
			alEqual(bn, "map-get-or") ||
			alEqual(bn, "map-has") ||
			alEqual(bn, "map-del") ||
			alEqual(bn, "map-keys") ||
			alEqual(bn, "map-len") ||
			alEqual(bn, "int") ||
			alEqual(bn, "str") ||
			alEqual(bn, "sym") ||
			alEqual(bn, "format-sexp") ||
			alEqual(bn, "string-to-symbol") ||
			alEqual(bn, "symbol-to-string") ||
			alEqual(bn, "string-to-number") ||
			alEqual(bn, "number-to-string") ||
			alEqual(bn, "error") ||
			alEqual(bn, "string-ref") ||
			alEqual(bn, "append") ||
			alEqual(bn, "assoc") ||
			alEqual(bn, "nth") ||
			alEqual(bn, "elt") ||
			alEqual(bn, "member")))
}

// Push tail expression of every `cond` clause onto the AST single-value scan stack.
func xaBeA64AstSvPushCond(cls any, env any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaAirProperListP(cl))) {
			tl := func() any { if pairp(alTail(cl)) { return alHead(reverse(alTail(cl))) }; return alHead(cl) }()
			return xaBeA64AstSvPushCond(alTail(cls), env, alCons(alCons(tl, env), stk))
		} else {
			return xaBeA64AstSvPushCond(alTail(cls), env, stk)
		}
	}
}

// Push tail expression of every `case` clause onto the AST single-value scan stack.
func xaBeA64AstSvPushCase(cls any, env any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaAirProperListP(cl)) && pairp(alTail(cl))) {
			return xaBeA64AstSvPushCase(alTail(cls), env, alCons(alCons(alHead(reverse(alTail(cl))), env), stk))
		} else {
			return xaBeA64AstSvPushCase(alTail(cls), env, stk)
		}
	}
}

// Push every expression in `es` onto the AST single-value scan stack (used for `or`, where any arm may return).
func xaBeA64AstSvPushAll(es any, env any, stk any) any {
	if (es == nil) {
		return stk
	} else {
		return xaBeA64AstSvPushAll(alTail(es), env, alCons(alCons(alHead(es), env), stk))
	}
}

// Iteratively scan tail AST expressions of one function to verify single-value return; returns `(cons ok-p dep-lbls)`.
func xaBeA64AstSvExprLoop(stk any, fnSigs any, fnLblMap any, deps any) any {
	if (stk == nil) {
		return alCons(true, deps)
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		env := alTail(it)
		if ((!pairp(e)) || (!alTruthy(xaAirProperListP(e)))) {
			return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
		} else if (!symbolp(alHead(e))) {
			return alCons(nil, nil)
		} else {
			hn0 := alStr(alHead(e))
			isAli := xaBiAliasP(hn0)
			hn := func() any { if alTruthy(isAli) { return xaBiName(hn0) }; return hn0 }()
			args := alTail(e)
			if (alEqual(hn, "quote") ||
				alEqual(hn, "lambda") ||
				alEqual(hn, "__xa_vec_lit") ||
				alEqual(hn, "__xa_while") ||
				alEqual(hn, "__xa_setq") ||
				alEqual(hn, "__xa_raw_f64_struct") ||
				alEqual(hn, "__xa_raw_f64_ref") ||
				alEqual(hn, "__xa_raw_i64_struct") ||
				alEqual(hn, "__xa_raw_i64_ref") ||
				alEqual(hn, "__xa_plain_vec_p") ||
				alEqual(hn, "__xa_raw_f64_struct_p") ||
				alEqual(hn, "__xa_raw_i64_struct_p")) {
				return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
			} else if alEqual(hn, "values") {
				if (xaListLen(args) == 1) {
					return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
				} else {
					return alCons(nil, nil)
				}
			} else if alEqual(hn, "__xa_uniq") {
				return xaBeA64AstSvExprLoop(
					func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), env), rem) }; return rem }(),
					fnSigs,
					fnLblMap,
					deps,
				)
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena") || alEqual(hn, "and")) {
				return xaBeA64AstSvExprLoop(
					func() any { if (args == nil) { return rem }; return alCons(alCons(alHead(reverse(args)), env), rem) }(),
					fnSigs,
					fnLblMap,
					deps,
				)
			} else if alEqual(hn, "or") {
				return xaBeA64AstSvExprLoop(xaBeA64AstSvPushAll(args, env, rem), fnSigs, fnLblMap, deps)
			} else if alEqual(hn, "if") {
				if (alTail(args) == nil) {
					return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
				} else {
					s1 := alCons(alCons(nth(1, args), env), rem)
					s2 := func() any { if pairp(alTail(alTail(args))) { return alCons(alCons(nth(2, args), env), s1) }; return s1 }()
					return xaBeA64AstSvExprLoop(s2, fnSigs, fnLblMap, deps)
				}
			} else if alEqual(hn, "cond") {
				return xaBeA64AstSvExprLoop(xaBeA64AstSvPushCond(args, env, rem), fnSigs, fnLblMap, deps)
			} else if alEqual(hn, "case") {
				if (args == nil) {
					return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
				} else {
					return xaBeA64AstSvExprLoop(xaBeA64AstSvPushCase(alTail(args), env, rem), fnSigs, fnLblMap, deps)
				}
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				if ((args == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return alCons(nil, nil)
				} else {
					nenv := xaAirLBindLetNames(alHead(args), env)
					bdy := alTail(args)
					return xaBeA64AstSvExprLoop(
						func() any { if (bdy == nil) { return rem }; return alCons(alCons(alHead(reverse(bdy)), nenv), rem) }(),
						fnSigs,
						fnLblMap,
						deps,
					)
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((args == nil) || (alTail(args) == nil) || (!alTruthy(xaAirProperListP(alHead(args))))) {
					return alCons(nil, nil)
				} else {
					nenv := xaAirLBindSymNames(alHead(args), env)
					bdy := alTail(alTail(args))
					return xaBeA64AstSvExprLoop(
						func() any { if (bdy == nil) { return rem }; return alCons(alCons(alHead(reverse(bdy)), nenv), rem) }(),
						fnSigs,
						fnLblMap,
						deps,
					)
				}
			} else if alEqual(hn, "apply") {
				if (pairp(args) &&
					symbolp(alHead(args)) &&
					alTruthy(func() any {
						an0 := alStr(alHead(args))
						aAli := xaBiAliasP(an0)
						an := func() any { if alTruthy(aAli) { return xaBiName(an0) }; return an0 }()
						return alAnd(
							alOr(aAli, func() any { return (!(alTruthy(xaSbHasP(an0, env)))) }),
							func() any {
								return (alEqual(an, "+") ||
									alEqual(an, "*") ||
									alEqual(an, "list") ||
									alEqual(an, "vec") ||
									alEqual(an, "append") ||
									alEqual(an, "string-append"))
							},
						)
					}())) {
					return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
				} else {
					return alCons(nil, nil)
				}
			} else if (alEqual(hn, "catch-return") || alEqual(hn, "return-val") || alEqual(hn, "->>")) {
				return alCons(nil, nil)
			} else if alTruthy(isAli) {
				if alTruthy(xaBeA64AstSvBuiltinP(hn)) {
					return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
				} else {
					return alCons(nil, nil)
				}
			} else if alTruthy(xaSbHasP(hn, env)) {
				return alCons(nil, nil)
			} else if alTruthy(xaSbHasP(hn, fnSigs)) {
				return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, alCons(xaBeA64FnLbl(hn, fnLblMap), deps))
			} else if alTruthy(xaBeA64AstSvBuiltinP(hn)) {
				return xaBeA64AstSvExprLoop(rem, fnSigs, fnLblMap, deps)
			} else {
				return alCons(nil, nil)
			}
		}
	}
}

// Initial scan of parsed top-level AST defs for single-value return eligibility in the fused parallel pipeline.
func xaBeA64AstSvInit(defs any, fnSigs any, fnLblMap any, svM any, deps any) any {
	if (defs == nil) {
		return alCons(svM, deps)
	} else {
		d := alHead(defs)
		fname := nth(0, d)
		sig := xaSbGetVal(fname, fnSigs)
		body := nth(4, d)
		isMain := nth(5, d)
		if ((!alTruthy(isMain)) && (!(sig == nil)) && (!(nth(1, sig) > 1)) && pairp(body)) {
			flbl := xaBeA64FnLbl(fname, fnLblMap)
			env0 := xaAirLSeedParamNamesSet(nth(9, d), map[any]any{})
			sr := xaBeA64AstSvExprLoop([]any{alCons(alHead(reverse(body)), env0)}, fnSigs, fnLblMap, nil)
			if alTruthy(alHead(sr)) {
				return xaBeA64AstSvInit(
					alTail(defs),
					fnSigs,
					fnLblMap,
					alPut(svM, flbl, true),
					func() any { if (alTail(sr) == nil) { return deps }; return alCons(alCons(flbl, alTail(sr)), deps) }(),
				)
			} else {
				return xaBeA64AstSvInit(alTail(defs), fnSigs, fnLblMap, svM, deps)
			}
		} else {
			return xaBeA64AstSvInit(alTail(defs), fnSigs, fnLblMap, svM, deps)
		}
	}
}

// Compute the conservative set of top-level user function labels guaranteed to return with `[x28+224] == 0`
// for the fused parallel AArch64 pipeline (`>=64` defs).
func xaBeA64ComputeAstSvLbls(defs any, fnSigs any, fnLblMap any) any {
	ir := xaBeA64AstSvInit(defs, fnSigs, fnLblMap, map[any]any{}, nil)
	if (alTail(ir) == nil) {
		return alHead(ir)
	} else {
		return xaBeA64SvFixpoint(alTail(ir), alHead(ir))
	}
}

// Partition top-level AST definitions into parallel tasks with disjoint label-id and data-id ranges
// for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` and `sv-m` ride along).
func xaBeA64SplitFusedChunksLoop(items any, k any, nworkers any, q any, r any, id0 any, cmodp any, fnSigs any, fnLblMap0 any, topFn any, prof any, svM any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := (q + func() any { if (k < r) { return 1 }; return 0 }())
		pr := xaBeA64ParTakeDrop(items, ck, nil)
		task := []any{
			k,
			(id0 + ((k + 1) * 10000000)),
			((k + 1) * 1000000),
			alHead(pr),
			cmodp,
			fnSigs,
			fnLblMap0,
			topFn,
			prof,
			svM,
		}
		return xaBeA64SplitFusedChunksLoop(
			alTail(pr),
			(k + 1),
			nworkers,
			q,
			r,
			id0,
			cmodp,
			fnSigs,
			fnLblMap0,
			topFn,
			prof,
			svM,
			alCons(task, acc),
		)
	}
}

// Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks.
func xaBeA64DedupRefsLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return alCons(seen, acc)
	} else {
		x := alHead(xs)
		if (stringp(x) && (!(alHas(seen, x)))) {
			return xaBeA64DedupRefsLoop(alTail(xs), alPut(seen, x, true), alCons(x, acc))
		} else {
			return xaBeA64DedupRefsLoop(alTail(xs), seen, acc)
		}
	}
}

// Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
// scanning, AArch64 codegen (with module `sv-m`), and streaming assembly in one fused pass.
func xaBeA64ParFusedChunkLoop(hfuncs any, dataKinds any, funs any, topFn any, prof any, svM any, fnLblMap any, dataMap any, bcloTbl any, mod any, sst any, target any, jitP any, bcloSeen any, bcloAcc any, rtSeen any, rtAcc any) any {
	if (hfuncs == nil) {
		return []any{mod, sst, jitP, bcloSeen, bcloAcc, rtAcc}
	} else {
		afn1 := xaAirOptHFnDk(alHead(hfuncs), dataKinds)
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
		afn4 := func() any { if (prof == nil) { return afn3 }; return xaAirAttachProfFidOne(afn3, funs, topFn) }()
		blks := xaAirFnBlocks(afn4)
		nb := xaAirVNblks(blks)
		fnRefs := func() any { if alTruthy(jitP) { return nil }; return xaAirRtShakeScanBlks(blks, 0, nb, nil) }()
		br := func() any { if alTruthy(jitP) { return alCons(bcloSeen, bcloAcc) }; return xaAirRtCollectBlksBclos(blks, 0, nb, bcloTbl, bcloSeen, bcloAcc) }()
		nbSeen := alHead(br)
		nbAcc := alTail(br)
		jit1 := alOr(
			jitP,
			func() any {
				return alOr(
					xaAirRtJitFnNameP(xaAirFnName(afn4)),
					func() any {
						return alOr(
							xaAirM4bAnyFullRuntimeRefP(fnRefs),
							func() any {
								return alAnd((!(alEq(nbAcc, bcloAcc))), func() any { return xaAirM4bAnyFullRuntimeRefP(nbAcc) })
							},
						)
					},
				)
			},
		)
		rr := func() any { if alTruthy(jit1) { return alCons(rtSeen, rtAcc) }; return xaBeA64DedupRefsLoop(fnRefs, rtSeen, rtAcc) }()
		res := xaBeA64CompileFnWithTgtSvNhr(
			afn4,
			fnLblMap,
			dataMap,
			mod,
			nil,
			nil,
			target,
			svM,
			alSym("local"),
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			newMod := nth(1, payload)
			fnIr := xaBeA64QsGuardFnIr(nth(0, payload), newMod, mod)
			nsst := xaBeA64StreamAddFnIr(fnIr, 0, sst)
			return xaBeA64ParFusedChunkLoop(
				alTail(hfuncs),
				dataKinds,
				funs,
				topFn,
				prof,
				svM,
				fnLblMap,
				dataMap,
				bcloTbl,
				xaBeA64CmodResetCode(newMod),
				nsst,
				target,
				jit1,
				nbSeen,
				nbAcc,
				alHead(rr),
				alTail(rr),
			)
		}
	}
}

// Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
// and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
func xaBeA64ParFusedChunk(task any) any {
	k := nth(0, task)
	baseId := nth(1, task)
	baseDid := nth(2, task)
	chunkDefs := nth(3, task)
	cmodp := nth(4, task)
	fnSigs := nth(5, task)
	fnLblMap0 := nth(6, task)
	topFn := nth(7, task)
	prof := nth(8, task)
	svM := func() any { if (xaListLen(task) > 9) { return nth(9, task) }; return nil }()
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, true, nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataMap := xaAirBuildDataMapLoop(chunkData, map[any]any{})
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		objpfx := alCat("_c", alCat(alStr(k), "_"))
		fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs, fnLblMap0, objpfx, 0)
		m0a := xaBeA64CmodChunkInit(cmodp, baseId)
		m0 := xaBeA64CmodSetData(
			m0a,
			xaAirEmitLamClosLoop(hfuncs, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)),
		)
		bcloTbl := xaAirRtBcloTable()
		target := xaAirRaTargetA64()
		res := xaBeA64ParFusedChunkLoop(
			hfuncs,
			dataKinds,
			xaCmodXcmfuns(m0),
			topFn,
			prof,
			svM,
			fnLblMap,
			dataMap,
			bcloTbl,
			m0,
			xaBeA64StreamNew(0, nil),
			target,
			nil,
			map[any]any{},
			nil,
			map[any]any{},
			nil,
		)
		mf := nth(0, res)
		csst := nth(1, res)
		jit0 := nth(2, res)
		bseen0 := nth(3, res)
		bacc0 := nth(4, res)
		rtRefs := nth(5, res)
		chunk := xaBeA64StreamFinishChunk(csst)
		b1 := func() any { if alTruthy(jit0) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0) }()
		b2 := func() any { if alTruthy(jit0) { return b1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, alHead(b1), alTail(b1)) }()
		b3 := func() any { if alTruthy(jit0) { return b2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, alHead(b2), alTail(b2)) }()
		bcloRefs := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
		usesJitP := alOr(jit0, func() any { return xaAirM4bAnyFullRuntimeRefP(bcloRefs) })
		uRefs := func() any { if alTruthy(usesJitP) { return nil }; return rtRefs }()
		return xaAirOk([]any{chunk, mf, uRefs, bcloRefs, usesJitP})
	}
}

// Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
func xaBeA64ParMergeFusedRes(resVec any, idx any, nchunks any, cmod any, newId any, chunksRev any, urefsRev any, bcloRefs any, usesJitP any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(chunksRev),
				xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data),
				reverse(urefsRev),
				bcloRefs,
				usesJitP,
			},
		)
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			pl := alTail(cr)
			ch := nth(0, pl)
			cm := nth(1, pl)
			curefs := nth(2, pl)
			cbclos := nth(3, pl)
			cjit := nth(4, pl)
			csymord := xaCmodXcmsymord(cm)
			cstrord := xaCmodXcmstrord(cm)
			cbigord := xaCmodXcmbigord(cm)
			cquos := xaCmodXcmquos(cm)
			cdata := xaCmodXcmdata(cm)
			return xaBeA64ParMergeFusedRes(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				xaDwsMergeDbgCm(cmod, cm),
				newId,
				alCons(ch, chunksRev),
				xaRevPrepend(curefs, urefsRev),
				xaBeA64MergeBclos(bcloRefs, cbclos),
				alOr(usesJitP, func() any { return cjit }),
				xaBeA64ParMergeIntern(csymord, syms),
				xaAppendFast(csymord, symord),
				xaBeA64ParMergeIntern(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaBeA64ParMergeIntern(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(cquos, quos),
				xaAppendFast(cdata, data),
			)
		}
	}
}

// Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
func xaBeA64CompileModParOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any, verifyP any, checkP any) any {
	vres := func() any { if alTruthy(verifyP) { return xaAirVerifyModOpts(airLMod, allowPrivP) }; return []any{true, nil} }()
	if (nth(0, vres) == nil) {
		return xaAirErr(alCat("AIR module verification failed: ", xaBeA64JoinErrs(nth(1, vres))))
	} else {
		dm := xaBeA64BuildDataMapLoop(xaAirModData(airLMod), map[any]any{})
		return xaBeA64CompileModPar(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP)
	}
}

// Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
func xaBeA64CompileModFullOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any, verifyP any, checkP any) any {
	vres := func() any { if alTruthy(verifyP) { return xaAirVerifyModOpts(airLMod, allowPrivP) }; return []any{true, nil} }()
	if (nth(0, vres) == nil) {
		return xaAirErr(alCat("AIR module verification failed: ", xaBeA64JoinErrs(nth(1, vres))))
	} else {
		dm := xaBeA64BuildDataMapLoop(xaAirModData(airLMod), map[any]any{})
		return xaBeA64CompileModLoopOpts(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP, nil)
	}
}

// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
func xaBeA64CompileModOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any) any {
	return xaBeA64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, true, true)
}

// Public entry point to verify and compile a standard AIR-L module to AArch64 IR lists.
func xaBeA64CompileMod(airLMod any, fnLblMap any, cmod any, fastRaP any) any {
	return xaBeA64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, nil)
}

