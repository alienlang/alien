// [Alien pure view (go) | 213 fns, 0 structs | 0 effectful]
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

// Seed `s61-m` with every `i64` param whose `(range lo hi)` fact lies inside signed 61-bit `[-2^60, 2^60-1]`.
// local
func xaAirR22SeedS61Ps(ps any, m any) any {
	if (ps == nil) {
		return m
	} else {
		p := alHead(ps)
		nm := xaAirVParamName(p)
		ty := alStr(xaAirVParamType(p))
		rg := xaAirR18rfRangeFact(xaAirVParamFacts(p))
		return xaAirR22SeedS61Ps(
			alTail(ps),
			func() any {
				if (alEqual(ty, "i64") &&
					pairp(rg) &&
					(alHead(rg) >= -1152921504606846976) &&
					(alTail(rg) <= 1152921504606846975)) {
					return alPut(m, nm, true)
				} else {
					return m
				}
			}(),
		)
	}
}

// Scan instructions of one block to mark every `i64` value guaranteed in `[-2^60, 2^60-1]` (`l.sar >= 3`, `l.sext`/`l.zext i32`).
// local
func xaAirR22S61Iv(iv []any, i int64, n int64, vt any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		ok := alAnd(
			pairp(ds),
			func() any {
				return alAnd(
					(alTail(ds) == nil),
					func() any {
						return alAnd(
							alEqual(alStr(xaAirVParamType(alHead(ds))), "i64"),
							func() any {
								return alAnd(
									(xaListLen(as) == 2),
									func() any {
										return alOr(
											alAnd(
												alEqual(op, "l.sar"),
												func() any {
													return alAnd(
														alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")),
														func() any {
															return alAnd(
																xaAirS3FixnumP(xaAirVOpArg1(nth(1, as))),
																func() any {
																	return ((xaAirVOpArg1(nth(1, as)) >= 3) && (xaAirVOpArg1(nth(1, as)) <= 63))
																},
															)
														},
													)
												},
											),
											func() any {
												return ((alEqual(op, "l.sext") || alEqual(op, "l.zext")) &&
													alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
													alEqual(alStr(xaAirVOpArg1(nth(0, as))), "i64") &&
													alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
													alEqual(alStr(xaAirVOpType(nth(1, as), vt)), "i32"))
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		return xaAirR22S61Iv(
			iv,
			alWrap((i + 1)),
			n,
			vt,
			func() any { if alTruthy(ok) { return alPut(m, xaAirVDstName(alHead(ds)), true) }; return m }(),
		)
	}
}

// Scan all blocks to collect initial `s61-m` and all block names targeted by any instruction-level `blk-ref`.
// local
func xaAirR22S61Blks(blks []any, b int64, nb int64, vt any, m any) any {
	if (b >= nb) {
		return m
	} else {
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		m1 := xaAirR22SeedS61Ps(xaAirBlkParams(blk), m)
		return xaAirR22S61Blks(blks, alWrap((b + 1)), nb, vt, xaAirR22S61Iv(iv, 0, alLen(iv), vt, m1))
	}
}

// Collect instruction-level `blk-ref` targets across `ops`.
// local
func xaAirR22IrefOps(ops any, m any) any {
	if (ops == nil) {
		return m
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("blk-ref")) {
		return xaAirR22IrefOps(alTail(ops), alPut(m, alStr(xaAirVOpArg1(alHead(ops))), true))
	} else {
		return xaAirR22IrefOps(alTail(ops), m)
	}
}

// Collect instruction-level `blk-ref` targets across one block's instructions.
// local
func xaAirR22IrefIv(iv []any, i int64, n int64, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirR22IrefIv(iv, alWrap((i + 1)), n, xaAirR22IrefOps(xaAirInstArgs(alVecRef(iv, i)), m))
	}
}

// Collect instruction-level `blk-ref` targets across all blocks.
// local
func xaAirR22IrefBlks(blks []any, b int64, nb int64, m any) any {
	if (b >= nb) {
		return m
	} else {
		iv := xaAirBlkInsts(alVecRef(blks, b))
		return xaAirR22IrefBlks(blks, alWrap((b + 1)), nb, xaAirR22IrefIv(iv, 0, alLen(iv), m))
	}
}

// Check whether every incoming terminator edge to `(bnm, pidx)` passes a value in `s61-m` (or fixnum imm or self `pnm`).
// Returns `(cons ok-p non-self-p)`.
// local
func xaAirR22InOps(ops any, bnm string, pidx int64, pnm string, s61M any, ok any, nself any) any {
	if ((!alTruthy(ok)) || (ops == nil)) {
		return alCons(ok, nself)
	} else {
		a := alHead(ops)
		if (alEq(xaAirVOpTag(a), alSym("blk-ref")) && alEqual(alStr(xaAirVOpArg1(a)), bnm)) {
			ea := xaAirVOpArg2(a)
			if (xaListLen(ea) <= pidx) {
				return alCons(nil, nil)
			} else {
				v := nth(pidx, ea)
				tg := xaAirVOpTag(v)
				if (alEq(tg, alSym("var")) && alEqual(xaAirVOpArg1(v), pnm)) {
					return xaAirR22InOps(alTail(ops), bnm, pidx, pnm, s61M, ok, nself)
				} else if (alEq(tg, alSym("var")) && alHas(s61M, xaAirVOpArg1(v))) {
					return xaAirR22InOps(alTail(ops), bnm, pidx, pnm, s61M, ok, true)
				} else if (alEq(tg, alSym("imm-i")) && alTruthy(xaAirS3FixnumP(xaAirVOpArg1(v)))) {
					return xaAirR22InOps(alTail(ops), bnm, pidx, pnm, s61M, ok, true)
				} else {
					return alCons(nil, nil)
				}
			}
		} else if alEq(xaAirVOpTag(a), alSym("sw-arm")) {
			return xaAirR22InOps(alCons(nth(2, a), alTail(ops)), bnm, pidx, pnm, s61M, ok, nself)
		} else {
			return xaAirR22InOps(alTail(ops), bnm, pidx, pnm, s61M, ok, nself)
		}
	}
}

// Walk all blocks' terminators checking incoming args for param `(bnm, pidx, pnm)`.
// local
func xaAirR22ParamS61P(blks []any, b int64, nb int64, bnm string, pidx int64, pnm string, s61M any, nself any) bool {
	if (b >= nb) {
		return nself
	} else {
		tm := xaAirBlkTerm(alVecRef(blks, b))
		r := func() any { if (tm == nil) { return alCons(true, nself) }; return xaAirR22InOps(xaAirTermArgs(tm), bnm, pidx, pnm, s61M, true, nself) }()
		if (!alTruthy(alHead(r))) {
			return nil
		} else {
			return xaAirR22ParamS61P(blks, alWrap((b + 1)), nb, bnm, pidx, pnm, s61M, alTail(r))
		}
	}
}

// Promote block params of `blk` whose every incoming edge is already in `s61-m`.
// local
func xaAirR22S61BlkPs(ps any, pidx int64, bnm string, blks []any, nb int64, s61M any) any {
	if (ps == nil) {
		return s61M
	} else {
		p := alHead(ps)
		nm := xaAirVParamName(p)
		ty := alStr(xaAirVParamType(p))
		return xaAirR22S61BlkPs(
			alTail(ps),
			alWrap((pidx + 1)),
			bnm,
			blks,
			nb,
			func() any {
				if (alEqual(ty, "i64") &&
					(!(alHas(s61M, nm))) &&
					alTruthy(xaAirR22ParamS61P(blks, 0, nb, bnm, pidx, nm, s61M, nil))) {
					return alPut(s61M, nm, true)
				} else {
					return s61M
				}
			}(),
		)
	}
}

// Promote `s61-m` across all non-handler blocks without instruction-level `blk-ref`s.
// local
func xaAirR22S61Params(blks []any, b int64, nb int64, irefM any, s61M any) any {
	if (b >= nb) {
		return s61M
	} else {
		blk := alVecRef(blks, b)
		bnm := alStr(xaAirBlkName(blk))
		s1 := func() any { if ((b == 0) || alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) || alHas(irefM, bnm)) { return s61M }; return xaAirR22S61BlkPs(xaAirBlkParams(blk), 0, bnm, blks, nb, s61M) }()
		return xaAirR22S61Params(blks, alWrap((b + 1)), nb, irefM, s1)
	}
}

// True when `T` is a scalar memory type supported by alias-free `l.store -> l.load` forwarding / self-store DSE.
// local
func xaAirR22MtyP(ty string) bool {
	return (alEqual(ty, "i8") ||
		alEqual(ty, "i16") ||
		alEqual(ty, "i32") ||
		alEqual(ty, "i64") ||
		alEqual(ty, "f64") ||
		alEqual(ty, "val"))
}

// Derive sole-predecessor edge state `(list eq-m ne-m nn-m ld-m st-m)` for block `b` from `out-m`.
// Inherits `eq-m`/`ne-m`/`nn-m` from `idom[b]`; inherits `ld-m`/`st-m` ONLY along a sole non-handler pred edge.
// local
func xaAirR22EdgeSt(b int64, blks []any, bi any, predsM any, defM any, vt any, irefM any, outM any, idom any) any {
	idb := alGet(idom, b)
	idSt := func() any { if ((b > 0) && (!(idb == nil)) && alHas(outM, idb)) { return alGet(outM, idb) }; return nil }()
	eq0 := func() any { if (idSt == nil) { return map[any]any{} }; return nth(0, idSt) }()
	ne0 := func() any { if (idSt == nil) { return map[any]any{} }; return nth(1, idSt) }()
	nn0 := func() any { if (idSt == nil) { return map[any]any{} }; return nth(2, idSt) }()
	ps := alGet(predsM, b)
	bblk := func() any { if (b > 0) { return alVecRef(blks, b) }; return nil }()
	bnm := func() any { if (bblk == nil) { return "" }; return alStr(xaAirBlkName(bblk)) }()
	soleP := ((b > 0) &&
		pairp(ps) &&
		(alTail(ps) == nil) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bblk), "handler")))) &&
		(!(alHas(irefM, bnm))))
	pSt := func() any { if (alTruthy(soleP) && alHas(outM, alHead(ps))) { return alGet(outM, alHead(ps)) }; return nil }()
	ld0 := func() any { if (pSt == nil) { return map[any]any{} }; return nth(3, pSt) }()
	st0 := func() any { if (pSt == nil) { return map[any]any{} }; return nth(4, pSt) }()
	if (!alTruthy(soleP)) {
		return []any{eq0, ne0, nn0, ld0, st0}
	} else {
		p := alHead(ps)
		pblk := alVecRef(blks, p)
		tm := xaAirBlkTerm(pblk)
		tas := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if (!((!(tm == nil)) &&
			alEqual(alStr(xaAirTermOp(tm)), "br") &&
			(xaListLen(tas) == 3) &&
			alEq(xaAirVOpTag(nth(0, tas)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, tas)), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(nth(2, tas)), alSym("blk-ref")))) {
			return []any{eq0, ne0, nn0, ld0, st0}
		} else {
			tb := alGet(bi, alStr(xaAirVOpArg1(nth(1, tas))))
			fb := alGet(bi, alStr(xaAirVOpArg1(nth(2, tas))))
			if ((tb == nil) || (fb == nil) || (tb == fb) || ((!(b == tb)) && (!(b == fb)))) {
				return []any{eq0, ne0, nn0, ld0, st0}
			} else {
				isT := (b == tb)
				ci := alGet(defM, xaAirVOpArg1(nth(0, tas)))
				cop := func() any { if (ci == nil) { return "" }; return alStr(xaAirInstOp(ci)) }()
				cas := func() any { if (ci == nil) { return nil }; return xaAirInstArgs(ci) }()
				if (!((xaListLen(cas) == 2) &&
					alEq(xaAirVOpTag(nth(0, cas)), alSym("var")) &&
					alEqual(alStr(xaAirVOpType(nth(0, cas), vt)), "i64") &&
					alEq(xaAirVOpTag(nth(1, cas)), alSym("imm-i")) &&
					alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, cas)))))) {
					return []any{eq0, ne0, nn0, ld0, st0}
				} else {
					x := xaAirVOpArg1(nth(0, cas))
					k := xaAirVOpArg1(nth(1, cas))
					eq1 := func() any { if ((alEqual(cop, "l.eq") && alTruthy(isT)) || (alEqual(cop, "l.ne") && (!alTruthy(isT)))) { return alPut(eq0, x, k) }; return eq0 }()
					neOld := alGet(ne0, x)
					ne1 := func() any {
						if (((alEqual(cop, "l.eq") && (!alTruthy(isT))) || (alEqual(cop, "l.ne") && alTruthy(isT))) &&
							(!(alTruthy(xaAirR17spMemI(neOld, k)))) &&
							(xaListLen(neOld) < 8)) {
							return alPut(ne0, x, alCons(k, neOld))
						} else {
							return ne0
						}
					}()
					nn1 := func() any {
						if ((alEqual(cop, "l.lt") && (!alTruthy(isT)) && (k >= 0)) ||
							(alEqual(cop, "l.ge") && alTruthy(isT) && (k >= 0)) ||
							(alEqual(cop, "l.le") && (!alTruthy(isT)) && (k >= -1)) ||
							(alEqual(cop, "l.gt") && alTruthy(isT) && (k >= -1)) ||
							(alEqual(cop, "l.ult") && alTruthy(isT) && (k > 0)) ||
							(alEqual(cop, "l.ule") && alTruthy(isT) && (k >= 0))) {
							return alPut(nn0, x, true)
						} else {
							return nn0
						}
					}()
					return []any{eq1, ne1, nn1, ld0, st0}
				}
			}
		}
	}
}

// Rewrite one block's instructions for R22-A (eq/ne folding, sub-zero fold, 61-bit sar-shl unbox, self-store DSE & fwd).
// local
func xaAirR22FoldIv(iv []any, i int64, n int64, vt any, defM any, hrefM any, s61M any, eqM any, neM any, nnM any, ldM any, stM any, subM any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return iv }(),
			defM,
			ldM,
			stM,
			subM,
			chg,
		}
	} else {
		ins := alVecRef(iv, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		plain := ((xaAirInstAttrs(ins) == nil) && (xaAirInstFacts(ins) == nil))
		oneD := alAnd(plain, func() any { return (pairp(ds) && (alTail(ds) == nil)) })
		dnm := func() any { if alTruthy(oneD) { return xaAirVDstName(alHead(ds)) }; return "" }()
		dty := func() any { if alTruthy(oneD) { return alStr(xaAirVParamType(alHead(ds))) }; return "" }()
		if (alTruthy(plain) &&
			alEqual(op, "l.store") &&
			(xaListLen(as) == 4) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alTruthy(xaAirR22MtyP(alStr(xaAirVOpArg1(nth(0, as))))) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2, as)))) &&
			(xaAirVOpArg1(nth(2, as)) >= 0)) {
			ty := alStr(xaAirVOpArg1(nth(0, as)))
			b := xaAirVOpArg1(nth(1, as))
			off := xaAirVOpArg1(nth(2, as))
			vop := xaAirOptSubstResolve(nth(3, as), subM, 0)
			key := alCat(ty, "|", b, "|", alStr(off))
			vnm := func() any { if alEq(xaAirVOpTag(vop), alSym("var")) { return xaAirVOpArg1(vop) }; return "" }()
			vOk := ((!(alEqual(vnm, ""))) && alEqual(alStr(xaAirVOpType(vop, vt)), ty))
			if (alTruthy(vOk) && alEqual(alGet(ldM, vnm), key)) {
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					defM,
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					ldM,
					stM,
					subM,
					acc,
					true,
				)
			} else {
				st1 := func() any { if alTruthy(vOk) { return alPut(map[any]any{}, key, alCons(vop, ty)) }; return map[any]any{} }()
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					defM,
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					map[any]any{},
					st1,
					subM,
					alCons(ins, acc),
					chg,
				)
			}
		} else if (alTruthy(oneD) &&
			alEqual(op, "l.load") &&
			(xaListLen(as) == 3) &&
			alTruthy(xaAirR22MtyP(dty)) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, as))), dty) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2, as)))) &&
			(xaAirVOpArg1(nth(2, as)) >= 0)) {
			key := alCat(dty, "|", xaAirVOpArg1(nth(1, as)), "|", alStr(xaAirVOpArg1(nth(2, as))))
			hit := alGet(stM, key)
			if (pairp(hit) && alEqual(alTail(hit), dty) && (!(alHas(hrefM, dnm)))) {
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					defM,
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					ldM,
					stM,
					alPut(subM, dnm, alHead(hit)),
					acc,
					true,
				)
			} else {
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					defM,
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					alPut(ldM, dnm, key),
					alPut(stM, key, alCons([]any{alSym("var"), dnm}, dty)),
					subM,
					alCons(ins, acc),
					chg,
				)
			}
		} else if (alTruthy(oneD) &&
			(alEqual(op, "l.eq") || alEqual(op, "l.ne")) &&
			alEqual(dty, "b1") &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEqual(alStr(xaAirVOpType(nth(0, as), vt)), "i64") &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, as))))) {
			x0 := xaAirVOpArg1(nth(0, as))
			k0 := xaAirVOpArg1(nth(1, as))
			xi := func() any { if (k0 == 0) { return alGet(defM, x0) }; return nil }()
			xop := func() any { if (xi == nil) { return "" }; return alStr(xaAirInstOp(xi)) }()
			xas := func() any { if (xi == nil) { return nil }; return xaAirInstArgs(xi) }()
			subOk := alAnd(
				alEqual(xop, "l.sub"),
				func() any {
					return alAnd(
						(xaAirInstAttrs(xi) == nil),
						func() any {
							return alAnd(
								(xaAirInstFacts(xi) == nil),
								func() any {
									return alAnd(
										(xaListLen(xas) == 2),
										func() any {
											return alAnd(
												alEq(xaAirVOpTag(nth(0, xas)), alSym("var")),
												func() any {
													return alAnd(
														alEqual(alStr(xaAirVOpType(nth(0, xas), vt)), "i64"),
														func() any {
															return alAnd(
																alEq(xaAirVOpTag(nth(1, xas)), alSym("imm-i")),
																func() any {
																	return xaAirS3FixnumP(xaAirVOpArg1(nth(1, xas)))
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
			x := func() any { if alTruthy(subOk) { return xaAirVOpArg1(nth(0, xas)) }; return x0 }()
			k := func() any { if alTruthy(subOk) { return xaAirVOpArg1(nth(1, xas)) }; return k0 }()
			isEq := alEqual(op, "l.eq")
			foldV := func() any {
				if ((alHas(eqM, x) && (alGet(eqM, x) == k)) ||
					(alTruthy(subOk) && alHas(eqM, x0) && (alGet(eqM, x0) == 0))) {
					if alTruthy(isEq) {
						return alSym("b1-t")
					} else {
						return alSym("b1-f")
					}
				} else if (alHas(eqM, x) ||
					alTruthy(xaAirR17spMemI(alGet(neM, x), k)) ||
					(alTruthy(subOk) && (alHas(eqM, x0) || alTruthy(xaAirR17spMemI(alGet(neM, x0), 0))))) {
					if alTruthy(isEq) {
						return alSym("b1-f")
					} else {
						return alSym("b1-t")
					}
				} else {
					return nil
				}
			}()
			if (!(foldV == nil)) {
				ni := xaAirMkInst(
					ds,
					"l.eq",
					func() any { if alEq(foldV, alSym("b1-t")) { return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}} }; return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 1}} }(),
					nil,
					xaAirInstSrc(ins),
					nil,
				)
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					alPut(defM, dnm, ni),
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					ldM,
					stM,
					subM,
					alCons(ni, acc),
					true,
				)
			} else if alTruthy(subOk) {
				ni := xaAirMkInst(ds, op, []any{nth(0, xas), nth(1, xas)}, nil, xaAirInstSrc(ins), nil)
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					alPut(defM, dnm, ni),
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					ldM,
					stM,
					subM,
					alCons(ni, acc),
					true,
				)
			} else {
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					defM,
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					ldM,
					stM,
					subM,
					alCons(ins, acc),
					chg,
				)
			}
		} else if (alTruthy(oneD) &&
			alEqual(op, "l.sar") &&
			alEqual(dty, "i64") &&
			(xaListLen(as) == 2) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, as)), 3)) {
			xi := alGet(defM, xaAirVOpArg1(nth(0, as)))
			xop := func() any { if (xi == nil) { return "" }; return alStr(xaAirInstOp(xi)) }()
			xas := func() any { if (xi == nil) { return nil }; return xaAirInstArgs(xi) }()
			ni := func() any {
				if ((alEqual(xop, "l.sub") || alEqual(xop, "l.add")) &&
					(xaListLen(xas) == 2) &&
					alEq(xaAirVOpTag(nth(0, xas)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(1, xas)), alSym("imm-i")) &&
					alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, xas))))) {
					k2 := xaAirVOpArg1(nth(1, xas))
					shi := alGet(defM, xaAirVOpArg1(nth(0, xas)))
					if (((k2 & 7) == 0) &&
						(k2 >= -8192) &&
						(k2 <= 8192) &&
						(!(shi == nil)) &&
						alEqual(alStr(xaAirInstOp(shi)), "l.shl") &&
						(xaListLen(xaAirInstArgs(shi)) == 2) &&
						alEq(xaAirVOpTag(nth(0, xaAirInstArgs(shi))), alSym("var")) &&
						alEq(xaAirVOpTag(nth(1, xaAirInstArgs(shi))), alSym("imm-i")) &&
						alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(shi))), 3)) {
						wnm := xaAirVOpArg1(nth(0, xaAirInstArgs(shi)))
						dk := alShr(k2, 3)
						delta := func() any { if alEqual(xop, "l.sub") { return alWrap((0 - dk)) }; return dk }()
						if (alHas(s61M, wnm) && ((delta == 0) || ((delta < 0) && (delta >= -1024) && alHas(nnM, wnm)))) {
							return xaAirMkInst(
								ds,
								xop,
								[]any{[]any{alSym("var"), wnm}, []any{alSym("imm-i"), dk}},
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
				} else {
					return nil
				}
			}()
			if (!(ni == nil)) {
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					alPut(defM, dnm, ni),
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					ldM,
					stM,
					subM,
					alCons(ni, acc),
					true,
				)
			} else {
				return xaAirR22FoldIv(
					iv,
					alWrap((i + 1)),
					n,
					vt,
					defM,
					hrefM,
					s61M,
					eqM,
					neM,
					nnM,
					ldM,
					stM,
					subM,
					alCons(ins, acc),
					chg,
				)
			}
		} else if (alTruthy(xaAirR17spPureOpP(op)) || alEqual(op, "l.load") || alEqual(op, "l.loadx")) {
			return xaAirR22FoldIv(
				iv,
				alWrap((i + 1)),
				n,
				vt,
				defM,
				hrefM,
				s61M,
				eqM,
				neM,
				nnM,
				ldM,
				stM,
				subM,
				alCons(ins, acc),
				chg,
			)
		} else {
			return xaAirR22FoldIv(
				iv,
				alWrap((i + 1)),
				n,
				vt,
				defM,
				hrefM,
				s61M,
				eqM,
				neM,
				nnM,
				map[any]any{},
				map[any]any{},
				subM,
				alCons(ins, acc),
				chg,
			)
		}
	}
}

// RPO walk for R22-A across all blocks of a function.
// local
func xaAirR22Rpo(rpo any, blks []any, bi any, predsM any, idom any, vt any, defM any, hrefM any, irefM any, s61M any, nb int64, outM any, subM any, edits any, chg any) any {
	if (rpo == nil) {
		return []any{xaAirR2ApplyEdits(blks, 0, nb, edits, nil), subM, chg}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blks, b)
		iv := xaAirBlkInsts(blk)
		es := xaAirR22EdgeSt(b, blks, bi, predsM, defM, vt, irefM, outM, idom)
		r := xaAirR22FoldIv(
			iv,
			0,
			alLen(iv),
			vt,
			defM,
			hrefM,
			s61M,
			nth(0, es),
			nth(1, es),
			nth(2, es),
			nth(3, es),
			nth(4, es),
			subM,
			nil,
			nil,
		)
		bchg := nth(5, r)
		edits1 := func() any {
			if alTruthy(bchg) {
				return alPut(edits, b, xaAirMkBlk(
					b,
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					nth(0, r),
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
				))
			} else {
				return edits
			}
		}()
		ost := []any{nth(0, es), nth(1, es), nth(2, es), nth(2, r), nth(3, r)}
		return xaAirR22Rpo(
			alTail(rpo),
			blks,
			bi,
			predsM,
			idom,
			vt,
			nth(1, r),
			hrefM,
			irefM,
			s61M,
			nb,
			alPut(outM, b, ost),
			nth(4, r),
			edits1,
			alOr(chg, func() any { return bchg }),
		)
	}
}

// Extract `(len-is N)` when facts list `fs` carries both `(kind i32-vec)` and `(len-is N)` (`N > 0`), else -1.
// local
func xaAirR22FactsI32len(fs any, hasK any, n int64) int64 {
	if (fs == nil) {
		if (alTruthy(hasK) && (n > 0)) {
			return n
		} else {
			return -1
		}
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "kind") &&
		pairp(alTail(alHead(fs))) &&
		alEqual(alStr(alHead(alTail(alHead(fs)))), "i32-vec")) {
		return xaAirR22FactsI32len(alTail(fs), true, n)
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "len-is") &&
		pairp(alTail(alHead(fs))) &&
		alTruthy(xaAirS3FixnumP(alHead(alTail(alHead(fs))))) &&
		(alHead(alTail(alHead(fs))) > 0)) {
		return xaAirR22FactsI32len(alTail(fs), hasK, alHead(alTail(alHead(fs))))
	} else {
		return xaAirR22FactsI32len(alTail(fs), hasK, n)
	}
}

// Find `(kind i32-vec) (len-is N)` in parameter list `ps` for `base`, else -1.
// local
func xaAirR22ParamI32len(ps any, base string) int64 {
	if (ps == nil) {
		return -1
	} else if alEqual(xaAirVParamName(alHead(ps)), base) {
		return xaAirR22FactsI32len(xaAirVParamFacts(alHead(ps)), nil, -1)
	} else {
		return xaAirR22ParamI32len(alTail(ps), base)
	}
}

// Proven `i32-vec` length of `base` dominating block `b1`, or -1.
// local
func xaAirR22I32vLen(fn any, blks []any, base string, b1 int64, vt any, defM any, idom any, nb int64) int64 {
	pl := xaAirR22ParamI32len(xaAirFnParams(fn), base)
	if (pl > 0) {
		return pl
	} else {
		ve := alGet(vt, base)
		db := func() any { if (ve == nil) { return -1 }; return nth(3, ve) }()
		if ((!numberp(db)) || (db < 0) || (!((db == b1) || alTruthy(xaAirR1DomP(db, b1, idom, nb))))) {
			return -1
		} else {
			bpl := xaAirR22ParamI32len(xaAirBlkParams(alVecRef(blks, db)), base)
			if (bpl > 0) {
				return bpl
			} else {
				ins := alGet(defM, base)
				if (ins == nil) {
					return -1
				} else {
					return xaAirR22FactsI32len(xaAirInstFacts(ins), nil, -1)
				}
			}
		}
	}
}

// True when instruction `ins` in `B2` is safe to speculate into `B1` (pure non-trapping ALU/cast or proven-in-bounds `i32-vec` load).
// local
func xaAirR22ZaInstOkP(ins any, fn any, blks []any, b1 int64, vt any, defM any, idom any, nb int64, rm any) bool {
	op := alStr(xaAirInstOp(ins))
	as := xaAirInstArgs(ins)
	if ((!(xaAirInstAttrs(ins) == nil)) || (!(xaAirInstFacts(ins) == nil))) {
		return nil
	} else if (alEqual(op, "l.sext") ||
		alEqual(op, "l.zext") ||
		alEqual(op, "l.trunc") ||
		alEqual(op, "l.add") ||
		alEqual(op, "l.sub") ||
		alEqual(op, "l.and") ||
		alEqual(op, "l.or") ||
		alEqual(op, "l.xor") ||
		alEqual(op, "l.shl") ||
		alEqual(op, "l.sar") ||
		alEqual(op, "l.shr") ||
		alEqual(op, "l.eq") ||
		alEqual(op, "l.ne")) {
		return true
	} else if (alEqual(op, "l.load") &&
		(xaListLen(as) == 3) &&
		alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(nth(0, as))), "i32") &&
		alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
		alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2, as))))) {
		disp := xaAirVOpArg1(nth(2, as))
		blen := xaAirR22I32vLen(fn, blks, xaAirVOpArg1(nth(1, as)), b1, vt, defM, idom, nb)
		return ((blen > 0) &&
			(blen <= 268435455) &&
			(disp >= 11) &&
			((alWrap((disp - 11)) & 3) == 0) &&
			(alShr(alWrap((disp - 11)), 2) < blen))
	} else if (alEqual(op, "l.loadx") &&
		(xaListLen(as) == 5) &&
		alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(nth(0, as))), "i32") &&
		alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(2, as)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(3, as)), alSym("imm-i")) &&
		alEqual(xaAirVOpArg1(nth(3, as)), 4) &&
		alEq(xaAirVOpTag(nth(4, as)), alSym("imm-i")) &&
		alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(4, as))))) {
		disp := xaAirVOpArg1(nth(4, as))
		blen := xaAirR22I32vLen(fn, blks, xaAirVOpArg1(nth(1, as)), b1, vt, defM, idom, nb)
		irg := alGet(rm, xaAirVOpArg1(nth(2, as)))
		return ((blen > 0) &&
			(blen <= 268435455) &&
			(disp >= 11) &&
			((alWrap((disp - 11)) & 3) == 0) &&
			pairp(irg) &&
			(alHead(irg) >= 0) &&
			(alTail(irg) <= 268435455) &&
			(alWrap((alShr(alWrap((disp - 11)), 2) + alTail(irg))) < blen))
	} else {
		return nil
	}
}

// Check all instructions `i..lim-1` in `iv` are safe to speculate into `b1`.
// local
func xaAirR22ZaIvOkP(iv []any, i int64, lim int64, fn any, blks []any, b1 int64, vt any, defM any, idom any, nb int64, rm any) bool {
	if (i >= lim) {
		return true
	} else if (!(alTruthy(xaAirR22ZaInstOkP(alVecRef(iv, i), fn, blks, b1, vt, defM, idom, nb, rm)))) {
		return nil
	} else {
		return xaAirR22ZaIvOkP(iv, alWrap((i + 1)), lim, fn, blks, b1, vt, defM, idom, nb, rm)
	}
}

// Extract `v` when `ins` is plain `(= (cnm b1) (l.eq v (i 0)))` with `v` an `i64` var, else `""`.
// local
func xaAirR22ZaEq0Var(ins any, cnm string, vt any) string {
	ds := xaAirInstDsts(ins)
	as := xaAirInstArgs(ins)
	if ((xaAirInstAttrs(ins) == nil) &&
		(xaAirInstFacts(ins) == nil) &&
		alEqual(alStr(xaAirInstOp(ins)), "l.eq") &&
		pairp(ds) &&
		(alTail(ds) == nil) &&
		alEqual(xaAirVDstName(alHead(ds)), cnm) &&
		alEqual(alStr(xaAirVParamType(alHead(ds))), "b1") &&
		(xaListLen(as) == 2) &&
		alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
		alEqual(alStr(xaAirVOpType(nth(0, as), vt)), "i64") &&
		alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
		alEqual(xaAirVOpArg1(nth(1, as)), 0)) {
		return xaAirVOpArg1(nth(0, as))
	} else {
		return ""
	}
}

// Collect elements `i..lim-1` of `iv` onto `acc`, replacing `(l.sext (type i64) x_i32)` with `(l.zext (type i64) x_i32)`
// in-place when its dest equals `ztarget` (and `ztarget` has single use, so x86-64 fuses directly into `op 42`/`135`!).
// local
func xaAirR22ZaTakeZ(iv []any, i int64, lim int64, ztarget string, vt any, acc any) any {
	if (i >= lim) {
		return acc
	} else {
		ins := alVecRef(iv, i)
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		ni := func() any {
			if ((!(alEqual(ztarget, ""))) &&
				(xaAirInstAttrs(ins) == nil) &&
				(xaAirInstFacts(ins) == nil) &&
				alEqual(alStr(xaAirInstOp(ins)), "l.sext") &&
				pairp(ds) &&
				(alTail(ds) == nil) &&
				alEqual(xaAirVDstName(alHead(ds)), ztarget) &&
				(xaListLen(as) == 2) &&
				alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
				alEqual(alStr(xaAirVOpArg1(nth(0, as))), "i64") &&
				alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
				alEqual(alStr(xaAirVOpType(nth(1, as), vt)), "i32")) {
				return xaAirMkInst(ds, "l.zext", as, nil, xaAirInstSrc(ins), nil)
			} else {
				return ins
			}
		}()
		return xaAirR22ZaTakeZ(iv, alWrap((i + 1)), lim, ztarget, vt, alCons(ni, acc))
	}
}

// True when `b1` is itself a non-entry continuation of a short-circuit chain targeting `f-op`
// (sole pred `p0` ends in `(br _ (blk b1) f-op)`), preserving the primary fast filter on `p0`.
// local
func xaAirR22ZaChainedP(b1 int64, blks []any, predsM any, fOp any) bool {
	ps1 := alGet(predsM, b1)
	if (!(pairp(ps1) && (alTail(ps1) == nil))) {
		return nil
	} else {
		p0 := alHead(ps1)
		tm0 := xaAirBlkTerm(alVecRef(blks, p0))
		tas0 := func() any { if (tm0 == nil) { return nil }; return xaAirTermArgs(tm0) }()
		return ((!(tm0 == nil)) &&
			alEqual(alStr(xaAirTermOp(tm0)), "br") &&
			(xaListLen(tas0) == 3) &&
			alEqual(nth(2, tas0), fOp))
	}
}

// RPO pass collapsing `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` across sole-pred pure/in-bounds `B1 -> B2`
// when `B1` is already a chained arm (`A && B && C` -> `A && ((B | C) == 0)`), rewriting single-use `l.sext(i32)`
// in-place to zero-extending `l.zext(i32)` so x86-64 emits 1-cycle zero-STLF `op 42`/`op 135`.
// local
func xaAirR22ZaRpo(rpo any, fn any, blks []any, bi any, predsM any, idom any, vt any, defM any, ucM any, irefM any, nb int64, rmEntry any, outRmM any, edits any, merged any, fid int64, chg any) any {
	if (rpo == nil) {
		return alCons(func() any { if alTruthy(chg) { return xaAirR2ApplyEdits(blks, 0, nb, edits, nil) }; return blks }(), chg)
	} else {
		b1 := alHead(rpo)
		blk1 := alVecRef(blks, b1)
		iv1 := xaAirBlkInsts(blk1)
		n1 := alLen(iv1)
		rmIn := func() any { if (b1 == 0) { return rmEntry }; return xaAirR20RfEdgeRm(b1, blks, bi, predsM, defM, vt, outRmM, idom) }()
		rm0 := xaAirR18rfSeedParams(xaAirBlkParams(blk1), rmIn)
		tm1 := xaAirBlkTerm(blk1)
		tas1 := func() any { if (tm1 == nil) { return nil }; return xaAirTermArgs(tm1) }()
		ok1 := alAnd(
			(!(alHas(merged, b1))),
			func() any {
				return alAnd(
					(n1 >= 1),
					func() any {
						return alAnd(
							(!(tm1 == nil)),
							func() any {
								return alAnd(
									alEqual(alStr(xaAirTermOp(tm1)), "br"),
									func() any {
										return alAnd(
											(xaListLen(tas1) == 3),
											func() any {
												return alAnd(
													alEq(xaAirVOpTag(nth(0, tas1)), alSym("var")),
													func() any {
														return alAnd(
															alEq(xaAirVOpTag(nth(1, tas1)), alSym("blk-ref")),
															func() any {
																return alAnd(
																	(xaAirVOpArg2(nth(1, tas1)) == nil),
																	func() any {
																		return alAnd(
																			alEq(xaAirVOpTag(nth(2, tas1)), alSym("blk-ref")),
																			func() any {
																				return xaAirR22ZaChainedP(b1, blks, predsM, nth(2, tas1))
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		c1nm := func() any { if alTruthy(ok1) { return xaAirVOpArg1(nth(0, tas1)) }; return "" }()
		v1nm := func() any { if (alTruthy(ok1) && alEqual(alGet(ucM, c1nm), 1)) { return xaAirR22ZaEq0Var(alVecRef(iv1, alWrap((n1 - 1))), c1nm, vt) }; return "" }()
		b2 := func() any { if (!(alEqual(v1nm, ""))) { return alGet(bi, alStr(xaAirVOpArg1(nth(1, tas1)))) }; return nil }()
		ps2 := func() any { if (b2 == nil) { return nil }; return alGet(predsM, b2) }()
		blk2 := func() any {
			if ((!(b2 == nil)) &&
				(!(b2 == b1)) &&
				(!(alHas(merged, b2))) &&
				pairp(ps2) &&
				(alTail(ps2) == nil) &&
				(alHead(ps2) == b1)) {
				return alVecRef(blks, b2)
			} else {
				return nil
			}
		}()
		b2nm := func() any { if (blk2 == nil) { return "" }; return alStr(xaAirBlkName(blk2)) }()
		iv2 := func() any { if (blk2 == nil) { return nil }; return xaAirBlkInsts(blk2) }()
		n2 := func() any { if (iv2 == nil) { return 0 }; return alLen(iv2) }()
		tm2 := func() any { if (blk2 == nil) { return nil }; return xaAirBlkTerm(blk2) }()
		tas2 := func() any { if (tm2 == nil) { return nil }; return xaAirTermArgs(tm2) }()
		ok2 := ((!(blk2 == nil)) &&
			(xaAirBlkParams(blk2) == nil) &&
			(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk2), "handler")))) &&
			(!(alHas(irefM, b2nm))) &&
			(n2 >= 1) &&
			(n2 <= 4) &&
			(!(tm2 == nil)) &&
			alEqual(alStr(xaAirTermOp(tm2)), "br") &&
			(xaListLen(tas2) == 3) &&
			alEq(xaAirVOpTag(nth(0, tas2)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, tas2)), alSym("blk-ref")) &&
			alEqual(nth(2, tas2), nth(2, tas1)) &&
			(!(alEqual(alStr(xaAirVOpArg1(nth(1, tas2))), b2nm))))
		c2nm := func() any { if alTruthy(ok2) { return xaAirVOpArg1(nth(0, tas2)) }; return "" }()
		v2nm := func() any { if (alTruthy(ok2) && alEqual(alGet(ucM, c2nm), 1)) { return xaAirR22ZaEq0Var(alVecRef(iv2, alWrap((n2 - 1))), c2nm, vt) }; return "" }()
		fire := alAnd(
			(!(alEqual(v2nm, ""))),
			func() any {
				return xaAirR22ZaIvOkP(iv2, 0, alWrap((n2 - 1)), fn, blks, b1, vt, defM, idom, nb, rm0)
			},
		)
		if (!alTruthy(fire)) {
			return xaAirR22ZaRpo(
				alTail(rpo),
				fn,
				blks,
				bi,
				predsM,
				idom,
				vt,
				defM,
				ucM,
				irefM,
				nb,
				rmEntry,
				alPut(outRmM, b1, rm0),
				edits,
				merged,
				fid,
				chg,
			)
		} else {
			src2 := xaAirInstSrc(alVecRef(iv2, alWrap((n2 - 1))))
			z1 := func() any { if alEqual(alGet(ucM, v1nm), 1) { return v1nm }; return "" }()
			z2 := func() any { if alEqual(alGet(ucM, v2nm), 1) { return v2nm }; return "" }()
			p1 := xaAirR22ZaTakeZ(iv1, 0, alWrap((n1 - 1)), z1, vt, nil)
			p2 := xaAirR22ZaTakeZ(iv2, 0, alWrap((n2 - 1)), z2, vt, p1)
			fr := xaAirOptFreshVar("_r22zo_", fid, vt)
			ornm := alHead(fr)
			fid1 := alTail(fr)
			iOr := xaAirMkInst(
				[]any{[]any{ornm, "i64"}},
				"l.or",
				[]any{[]any{alSym("var"), v1nm}, []any{alSym("var"), v2nm}},
				nil,
				src2,
				nil,
			)
			iEq := xaAirMkInst(
				[]any{[]any{c2nm, "b1"}},
				"l.eq",
				[]any{[]any{alSym("var"), ornm}, []any{alSym("imm-i"), 0}},
				nil,
				src2,
				nil,
			)
			niv1 := xaAirListToVec(reverse(alCons(iEq, alCons(iOr, p2))))
			nb1 := xaAirMkBlk(b1, xaAirBlkName(blk1), xaAirBlkParams(blk1), niv1, tm2, xaAirBlkAttrs(blk1))
			return xaAirR22ZaRpo(
				alTail(rpo),
				fn,
				blks,
				bi,
				predsM,
				idom,
				vt,
				defM,
				ucM,
				irefM,
				nb,
				rmEntry,
				alPut(outRmM, b1, rm0),
				alPut(edits, b1, nb1),
				alPut(alPut(merged, b1, true), b2, true),
				fid1,
				true,
			)
		}
	}
}

// General-purpose AIR-L branchless zero-and pass: collapses `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` when
// `B2` contains only pure ALU/cast or proven-in-bounds `i32-vec` loads (up to `rem` rounds).
// local
func xaAirR22ZaRounds(fn any, rem int64) any {
	if ((rem <= 0) || (!alTruthy(xaAirOptLoopEnabledP(fn)))) {
		return fn
	} else {
		blks := xaAirFnBlocks(fn)
		nb := alLen(blks)
		vt := xaAirFnValtbl(fn)
		bi := xaAirFnBlkidx(fn)
		pri := xaAirOptBlksPri(blks, bi)
		predsM := nth(0, pri)
		rpo := nth(1, pri)
		idom := nth(2, pri)
		if (!(xaListLen(rpo) == nb)) {
			return fn
		} else {
			defM := nth(0, xaAirR1ScanBlks(blks, 0, nb, map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}))
			ucM := xaAirOptCountUsesBlks(blks, 0, nb, map[any]any{})
			irefM := xaAirR22IrefBlks(blks, 0, nb, map[any]any{})
			rm0 := xaAirR18rfSeedParams(xaAirFnParams(fn), map[any]any{})
			r := xaAirR22ZaRpo(
				rpo,
				fn,
				blks,
				bi,
				predsM,
				idom,
				vt,
				defM,
				ucM,
				irefM,
				nb,
				rm0,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				0,
				nil,
			)
			if (!alTruthy(alTail(r))) {
				return fn
			} else {
				return xaAirR22ZaRounds(
					xaAirOptLCfgDce(xaAirOptLFnCore(xaAirOptRebuildFn(fn, alHead(r)))),
					alWrap((rem - 1)),
				)
			}
		}
	}
}

// General-purpose AIR-L R22 pass: dominated `l.eq`/`l.ne` folding, `(l.sub x C) == 0 -> x == C`,
// 61-bit all-`sar-3` loop-param unbox, alias-free self-store DSE / forwarding, and branchless zero-and collapse.
func xaAirOptR22Fn(fn any) any {
	f1 := func() any {
		if (!alTruthy(xaAirOptLoopEnabledP(fn))) {
			return fn
		} else {
			blks := xaAirFnBlocks(fn)
			nb := alLen(blks)
			vt := xaAirFnValtbl(fn)
			bi := xaAirFnBlkidx(fn)
			pri := xaAirOptBlksPri(blks, bi)
			predsM := nth(0, pri)
			rpo := nth(1, pri)
			idom := nth(2, pri)
			if (!(xaListLen(rpo) == nb)) {
				return fn
			} else {
				defM := nth(0, xaAirR1ScanBlks(blks, 0, nb, map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}))
				hrefM := xaAirR18HrefBlks(blks, 0, nb, map[any]any{})
				irefM := xaAirR22IrefBlks(blks, 0, nb, map[any]any{})
				s610 := xaAirR22S61Blks(blks, 0, nb, vt, xaAirR22SeedS61Ps(xaAirFnParams(fn), map[any]any{}))
				s61M := xaAirR22S61Params(blks, 0, nb, irefM, s610)
				r := xaAirR22Rpo(
					rpo,
					blks,
					bi,
					predsM,
					idom,
					vt,
					defM,
					hrefM,
					irefM,
					s61M,
					nb,
					map[any]any{},
					map[any]any{},
					map[any]any{},
					nil,
				)
				if (!(alTruthy(nth(2, r)))) {
					return fn
				} else {
					__th_1 := func() any { if (alLen(nth(1, r)) == 0) { return nth(0, r) }; return xaAirOptApplySubstBlks(nth(0, r), 0, nb, nth(1, r), nil) }()
					__th_2 := xaAirOptRebuildFn(fn, __th_1)
					__th_3 := xaAirOptLFnCore(__th_2)
					return xaAirOptLCfgDce(__th_3)
				}
			}
		}
	}()
	return xaAirR22ZaRounds(f1, 2)
}

// Tail-recursive worklist walk over `br` condition conjuncts (`l.ne _ 0`, `l.and`, `l.zext`), recording
// `i64` `(l.gt (l.add y 8*m) y)` (`m >= 1`) and `(l.lt (l.sub z 8*d) z)` (`d >= 1`) overflow guards true at `tid` in `ovf-m`.
// local
func xaAirR1OvfWalk(wl any, tid int64, defM any, vt any, ovfM any) any {
	if (wl == nil) {
		return ovfM
	} else {
		it := alHead(wl)
		rest := alTail(wl)
		cn := alHead(it)
		d := alTail(it)
		ins := func() any { if (d <= 0) { return nil }; return alGet(defM, cn) }()
		if (ins == nil) {
			return xaAirR1OvfWalk(rest, tid, defM, vt, ovfM)
		} else {
			op := alStr(xaAirInstOp(ins))
			as := xaAirInstArgs(ins)
			d1 := alWrap((d - 1))
			if (alEqual(op, "l.ne") &&
				(xaListLen(as) == 2) &&
				alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
				alEqual(nth(1, as), []any{alSym("imm-i"), 0})) {
				return xaAirR1OvfWalk(alCons(alCons(xaAirVOpArg1(nth(0, as)), d1), rest), tid, defM, vt, ovfM)
			} else if (alEqual(op, "l.zext") && (xaListLen(as) == 2) && alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
				return xaAirR1OvfWalk(alCons(alCons(xaAirVOpArg1(nth(1, as)), d1), rest), tid, defM, vt, ovfM)
			} else if (alEqual(op, "l.and") && (xaListLen(as) == 2)) {
				w1 := func() any { if alEq(xaAirVOpTag(nth(1, as)), alSym("var")) { return alCons(alCons(xaAirVOpArg1(nth(1, as)), d1), rest) }; return rest }()
				w2 := func() any { if alEq(xaAirVOpTag(nth(0, as)), alSym("var")) { return alCons(alCons(xaAirVOpArg1(nth(0, as)), d1), w1) }; return w1 }()
				return xaAirR1OvfWalk(w2, tid, defM, vt, ovfM)
			} else if (alEqual(op, "l.gt") &&
				(xaListLen(as) == 2) &&
				alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
				ai := alGet(defM, xaAirVOpArg1(nth(0, as)))
				y := xaAirVOpArg1(nth(1, as))
				aas := func() any {
					if ((!(ai == nil)) &&
						alEqual(alStr(xaAirInstOp(ai)), "l.add") &&
						alEqual(alStr(xaAirVParamType(alHead(xaAirInstDsts(ai)))), "i64") &&
						alEqual(alStr(xaAirVValType(y, vt)), "i64")) {
						return xaAirInstArgs(ai)
					} else {
						return nil
					}
				}()
				m1 := func() any {
					if ((xaListLen(aas) == 2) &&
						alEq(xaAirVOpTag(nth(0, aas)), alSym("var")) &&
						alEqual(xaAirVOpArg1(nth(0, aas)), y) &&
						alEq(xaAirVOpTag(nth(1, aas)), alSym("imm-i")) &&
						alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, aas)))) &&
						(xaAirVOpArg1(nth(1, aas)) > 0) &&
						((xaAirVOpArg1(nth(1, aas)) & 7) == 0)) {
						return alPut(ovfM, y, alCons([]any{alSym("gt"), tid, alShr(xaAirVOpArg1(nth(1, aas)), 3)}, alGet(ovfM, y)))
					} else {
						return ovfM
					}
				}()
				return xaAirR1OvfWalk(rest, tid, defM, vt, m1)
			} else if (alEqual(op, "l.lt") &&
				(xaListLen(as) == 2) &&
				alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, as)), alSym("var"))) {
				y := xaAirVOpArg1(nth(0, as))
				z := xaAirVOpArg1(nth(1, as))
				si := alGet(defM, y)
				sas := func() any {
					if ((!(si == nil)) &&
						alEqual(alStr(xaAirInstOp(si)), "l.sub") &&
						alEqual(alStr(xaAirVParamType(alHead(xaAirInstDsts(si)))), "i64") &&
						alEqual(alStr(xaAirVValType(z, vt)), "i64")) {
						return xaAirInstArgs(si)
					} else {
						return nil
					}
				}()
				m1 := func() any {
					if ((xaListLen(sas) == 2) &&
						alEq(xaAirVOpTag(nth(0, sas)), alSym("var")) &&
						alEqual(xaAirVOpArg1(nth(0, sas)), z) &&
						alEq(xaAirVOpTag(nth(1, sas)), alSym("imm-i")) &&
						alTruthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1, sas)))) &&
						(xaAirVOpArg1(nth(1, sas)) > 0) &&
						((xaAirVOpArg1(nth(1, sas)) & 7) == 0)) {
						return alPut(ovfM, y, alCons([]any{alSym("sub"), tid, alShr(xaAirVOpArg1(nth(1, sas)), 3), z}, alGet(ovfM, y)))
					} else {
						return ovfM
					}
				}()
				return xaAirR1OvfWalk(rest, tid, defM, vt, m1)
			} else {
				return xaAirR1OvfWalk(rest, tid, defM, vt, ovfM)
			}
		}
	}
}

// Collect single-pred signed `l.lt` branch facts (`x -> (list (tid . y) ...)`) and overflow guards into `(lt-m . ovf-m)`.
func xaAirR1CollectLt(blocks []any, b int64, nb int64, blkidx any, predCnt any, defM any, vt any, m8M any, swM any, ltM any, ovfM any) any {
	if (b >= nb) {
		return alCons(ltM, ovfM)
	} else {
		blk := alVecRef(blocks, b)
		tm := xaAirBlkTerm(blk)
		if ((tm == nil) || (!(alEqual(alStr(xaAirTermOp(tm)), "br")))) {
			return xaAirR1CollectLt(blocks, alWrap((b + 1)), nb, blkidx, predCnt, defM, vt, m8M, swM, ltM, ovfM)
		} else {
			tas := xaAirTermArgs(tm)
			ok := ((xaListLen(tas) == 3) &&
				alEq(xaAirVOpTag(nth(0, tas)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, tas)), alSym("blk-ref")))
			tid := func() any { if alTruthy(ok) { return alGet(blkidx, xaAirVOpArg1(nth(1, tas))) }; return nil }()
			if ((tid == nil) || (!(alEqual(alGet(predCnt, tid), 1)))) {
				return xaAirR1CollectLt(blocks, alWrap((b + 1)), nb, blkidx, predCnt, defM, vt, m8M, swM, ltM, ovfM)
			} else {
				cn := xaAirVOpArg1(nth(0, tas))
				ci := alGet(defM, cn)
				ovf1 := xaAirR1OvfWalk([]any{alCons(cn, 10)}, tid, defM, vt, ovfM)
				lt1 := func() any {
					if ((!(ci == nil)) &&
						alEqual(alStr(xaAirInstOp(ci)), "l.lt") &&
						(xaListLen(xaAirInstArgs(ci)) == 2) &&
						alEq(xaAirVOpTag(nth(0, xaAirInstArgs(ci))), alSym("var")) &&
						alEq(xaAirVOpTag(nth(1, xaAirInstArgs(ci))), alSym("var"))) {
						vx := xaAirVOpArg1(nth(0, xaAirInstArgs(ci)))
						vy := xaAirVOpArg1(nth(1, xaAirInstArgs(ci)))
						if (alEqual(alStr(xaAirVValType(vx, vt)), "i64") &&
							alEqual(alStr(xaAirVValType(vy, vt)), "i64") &&
							(alHas(m8M, vy) || (xaAirR1OpSw([]any{alSym("var"), vy}, swM) <= 61))) {
							return alPut(ltM, vx, alCons(alCons(tid, vy), alGet(ltM, vx)))
						} else {
							return ltM
						}
					} else {
						return ltM
					}
				}()
				return xaAirR1CollectLt(blocks, alWrap((b + 1)), nb, blkidx, predCnt, defM, vt, m8M, swM, lt1, ovf1)
			}
		}
	}
}

// Proven positive signed headroom (in raw fixnum steps `k >= 1`) for `y` at block `b` from `ovf-m` (depth-bounded).
// On raw path (`raw-p` true), only look up `ovf-m` (8x tagged units) after unwrapping explicit `i64` `(l.sar y0 3)`.
// local
func xaAirR1YHeadroom(y any, b int64, rawP any, defM any, ovfM any, idom any, nb int64, d int64) any {
	if (d <= 0) {
		return 1
	} else {
		yi := func() any { if alTruthy(rawP) { return alGet(defM, y) }; return nil }()
		yas := func() any {
			if ((!(yi == nil)) &&
				alEqual(alStr(xaAirInstOp(yi)), "l.sar") &&
				alEqual(alStr(xaAirVParamType(alHead(xaAirInstDsts(yi)))), "i64")) {
				return xaAirInstArgs(yi)
			} else {
				return nil
			}
		}()
		y0 := func() any {
			if (!alTruthy(rawP)) {
				return y
			} else if ((xaListLen(yas) == 2) &&
				alEq(xaAirVOpTag(nth(0, yas)), alSym("var")) &&
				alEqual(nth(1, yas), []any{alSym("imm-i"), 3})) {
				return xaAirVOpArg1(nth(0, yas))
			} else {
				return nil
			}
		}()
		if (y0 == nil) {
			return 1
		} else {
			return xaAirR1YhScan(alGet(ovfM, y0), b, defM, ovfM, idom, nb, d, 1)
		}
	}
}

// Scan `ovf-m` entries for tagged `y0`, taking the maximum signed headroom proven by dominating guards.
// local
func xaAirR1YhScan(es any, b int64, defM any, ovfM any, idom any, nb int64, d int64, best int64) any {
	if (es == nil) {
		return best
	} else {
		e := alHead(es)
		tag := nth(0, e)
		tb := nth(1, e)
		if (!(alTruthy(xaAirR1DomP(tb, b, idom, nb)))) {
			return xaAirR1YhScan(alTail(es), b, defM, ovfM, idom, nb, d, best)
		} else {
			h := func() any { if alEq(tag, alSym("gt")) { return alWrap((nth(2, e) + 1)) }; return alWrap((nth(2, e) + xaAirR1YHeadroom(nth(3, e), b, nil, defM, ovfM, idom, nb, alWrap((d - 1))))) }()
			return xaAirR1YhScan(
				alTail(es),
				b,
				defM,
				ovfM,
				idom,
				nb,
				d,
				func() any { if (h > best) { return h }; return best }(),
			)
		}
	}
}

// True when `v` has a dominating `(l.lt v y)` at block `b` with proven signed headroom `>= k`.
// On raw path (`raw-p` true), require `sw(y) <= 61` (never accept `m8-m`-only tagged bounds).
func xaAirR1LtOkP(es any, k int64, b int64, rawP any, swM any, defM any, ovfM any, idom any, nb int64) any {
	if (es == nil) {
		return nil
	} else if alTruthy(func() any {
		vy := alTail(alHead(es))
		return alAnd(
			xaAirR1DomP(alHead(alHead(es)), b, idom, nb),
			func() any {
				return (((!alTruthy(rawP)) || (xaAirR1OpSw([]any{alSym("var"), vy}, swM) <= 61)) &&
					((k == 1) ||
						((!alTruthy(rawP)) && (xaAirR1OpSw([]any{alSym("var"), vy}, swM) <= 61)) ||
						(xaAirR1YHeadroom(vy, b, rawP, defM, ovfM, idom, nb, 3) >= k)))
			},
		)
	}()) {
		return true
	} else {
		return xaAirR1LtOkP(alTail(es), k, b, rawP, swM, defM, ovfM, idom, nb)
	}
}

// True when `v` is proven `0 <= v < obj_len < 2^56` at block `b` via a dominating single-pred `l.ult` true branch.
// local
func xaAirR1UltDomP(v any, b int64, ultM any, idom any, nb int64) any {
	tb := alGet(ultM, v)
	return alAnd((!(tb == nil)), func() any { return xaAirR1DomP(tb, b, idom, nb) })
}

// Look up an existing dominating `(l.sar v 3)` result before `(b, idx)` without extending live ranges across unrelated blocks.
// local
func xaAirR1DomS3List(es any, b int64, idx int64, selfDn any, ctx any) any {
	if (es == nil) {
		return nil
	} else {
		e := alHead(es)
		dn := nth(0, e)
		db := nth(1, e)
		di := nth(2, e)
		idom := alVecRef(ctx, 4)
		nb := alVecRef(ctx, 6)
		buseM := alVecRef(ctx, 8)
		predCnt := alVecRef(ctx, 9)
		domOk := alAnd(
			(!(alEqual(dn, selfDn))),
			func() any {
				return func() any { if (db == b) { return (di < idx) }; return xaAirR1DomP(db, b, idom, nb) }()
			},
		)
		nearOk := ((db == b) ||
			(db == 0) ||
			alHas(alGet(buseM, b), dn) ||
			(alEqual(alGet(idom, b), db) && alEqual(alGet(predCnt, b), 1)))
		if (alTruthy(domOk) && alTruthy(nearOk)) {
			return dn
		} else {
			return xaAirR1DomS3List(alTail(es), b, idx, selfDn, ctx)
		}
	}
}

// Look up any strictly dominating `i64` `(l.sar v 3)` result for `cmp` untagging (replaces already-live `v`).
func xaAirR1AnyDomS3(es any, b int64, idx int64, defM any, idom any, nb int64) any {
	if (es == nil) {
		return nil
	} else {
		e := alHead(es)
		dn := nth(0, e)
		db := nth(1, e)
		di := nth(2, e)
		ins := alGet(defM, dn)
		if ((!(ins == nil)) &&
			alEqual(alStr(xaAirVParamType(alHead(xaAirInstDsts(ins)))), "i64") &&
			alTruthy(func() any { if (db == b) { return (di < idx) }; return xaAirR1DomP(db, b, idom, nb) }())) {
			return dn
		} else {
			return xaAirR1AnyDomS3(alTail(es), b, idx, defM, idom, nb)
		}
	}
}

// Shorthand lookup of a nearby dominating `(l.sar v 3)` in `ctx`.
// local
func xaAirR1DomS3(v any, b int64, idx int64, selfDn any, ctx any) any {
	return xaAirR1DomS3List(alGet(alVecRef(ctx, 3), v), b, idx, selfDn, ctx)
}

// Look up a dominating `(l.sar (l.add bv 8*k1) 3)` with proven `0 <= s1 < obj_len` to reuse via `(l.add s1 (k - k1))`.
// local
func xaAirR1DomS3aList(es any, k int64, b int64, idx int64, selfDn any, ctx any) any {
	if (es == nil) {
		return nil
	} else {
		e := alHead(es)
		s1 := nth(0, e)
		k1 := nth(1, e)
		db := nth(2, e)
		di := nth(3, e)
		dk := alWrap((k - k1))
		domOk := alAnd(
			(!(alEqual(s1, selfDn))),
			func() any {
				return func() any { if (db == b) { return (di < idx) }; return xaAirR1DomP(db, b, alVecRef(ctx, 4), alVecRef(ctx, 6)) }()
			},
		)
		if (alTruthy(domOk) &&
			(dk >= 1) &&
			(dk <= 16) &&
			alTruthy(xaAirR1UltDomP(s1, b, alVecRef(ctx, 5), alVecRef(ctx, 4), alVecRef(ctx, 6)))) {
			return []any{alSym("bin"), "l.add", []any{alSym("var"), s1}, []any{alSym("imm"), dk}}
		} else {
			return xaAirR1DomS3aList(alTail(es), k, b, idx, selfDn, ctx)
		}
	}
}

// Coefficient `k` when `op` is a linear constant multiple `qv * k` (`l.mul`, `l.shl`, or `l.add`/`l.sub`).
func xaAirOptLvLinMul(op any, qv any, cx any, d int64) any {
	r := xaAirOptLvURes(op, alVecRef(cx, 3), 0)
	fx_2 := alVecRef(cx, 1)
	if (d > 4) {
		return nil
	} else if alEqual(r, qv) {
		return 1
	} else if (!alTruthy(xaAirOptLicmVarP(r))) {
		return nil
	} else {
		return xaAirOptLvLinMulOp(xaAirOptLoopDefOp(r, fx_2), xaAirOptLoopDefArgs(r, fx_2), qv, cx, d)
	}
}

// Mutual helper for `xa-air-opt-lv-lin-mul` over binary arithmetic/shift ops.
// local
func xaAirOptLvLinMulOp(iop any, as any, qv any, cx any, d int64) any {
	if (!(xaListLen(as) == 2)) {
		return nil
	} else {
		a0 := xaAirOptLvURes(nth(0, as), alVecRef(cx, 3), 0)
		a1 := xaAirOptLvURes(nth(1, as), alVecRef(cx, 3), 0)
		c0 := xaAirOptLvI64Const(nth(0, as), cx)
		c1 := xaAirOptLvI64Const(nth(1, as), cx)
		if alEqual(iop, "l.mul") {
			if (alEqual(a0, qv) && numberp(c1)) {
				return c1
			} else if (alEqual(a1, qv) && numberp(c0)) {
				return c0
			} else {
				return nil
			}
		} else if alEqual(iop, "l.shl") {
			if (alEqual(a0, qv) && numberp(c1) && (c1 >= 0) && (c1 <= 30)) {
				return alWrap(alShl(1, c1))
			} else {
				return nil
			}
		} else if (alEqual(iop, "l.add") || alEqual(iop, "l.sub")) {
			k0 := xaAirOptLvLinMul(nth(0, as), qv, cx, alWrap((d + 1)))
			k1 := xaAirOptLvLinMul(nth(1, as), qv, cx, alWrap((d + 1)))
			if (numberp(k0) && numberp(k1)) {
				if alEqual(iop, "l.add") {
					return (k0 + k1)
				} else {
					return (k0 - k1)
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Candidate variable leaf inside a `lin-mul` expression `pr`.
func xaAirOptLvLinMulRoot(pr any, cx any, d int64) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	if ((d > 4) || (!alTruthy(xaAirOptLicmVarP(pr)))) {
		return nil
	} else {
		iop := xaAirOptLoopDefOp(pr, fx_2)
		as := xaAirOptLoopDefArgs(pr, fx_2)
		if (alEqual(iop, "l.mul") && (xaListLen(as) == 2)) {
			return xaAirOptLvURes(
				nth(func() any { if numberp(xaAirOptLvI64Const(nth(1, as), cx)) { return 0 }; return 1 }(), as),
				pb,
				0,
			)
		} else if (alEqual(iop, "l.shl") && (xaListLen(as) == 2)) {
			return xaAirOptLvURes(nth(0, as), pb, 0)
		} else if ((alEqual(iop, "l.add") || alEqual(iop, "l.sub")) && (xaListLen(as) == 2)) {
			return xaAirOptLvLinMulRoot(xaAirOptLvURes(nth(0, as), pb, 0), cx, alWrap((d + 1)))
		} else {
			return pr
		}
	}
}

// Match 64-bit `trunc_sdiv(x, d)` (`l.sdiv`, `l.mulh` magic multiply, or pow2 shift): returns `(x . d)` or nil.
func xaAirOptLvMatchSdiv(r any, cx any) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	iop := func() any { if alTruthy(xaAirOptLicmVarP(r)) { return xaAirOptLoopDefOp(r, fx_2) }; return "" }()
	as := func() any { if alTruthy(xaAirOptLicmVarP(r)) { return xaAirOptLoopDefArgs(r, fx_2) }; return nil }()
	if (alEqual(iop, "l.sdiv") && (xaListLen(as) == 2)) {
		d := xaAirOptLvI64Const(nth(1, as), cx)
		if (numberp(d) && (d >= 2) && (d <= 2147483647)) {
			return alCons(xaAirOptLvURes(nth(0, as), pb, 0), d)
		} else {
			return nil
		}
	} else if (alEqual(iop, "l.add") && (xaListLen(as) == 2)) {
		a0 := xaAirOptLvURes(nth(0, as), pb, 0)
		a1 := xaAirOptLvURes(nth(1, as), pb, 0)
		s0 := alAnd(
			xaAirOptLicmVarP(a0),
			func() any {
				return (alEqual(xaAirOptLoopDefOp(a0, fx_2), "l.shr") &&
					alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(a0, fx_2)), cx), 63))
			},
		)
		s1 := alAnd(
			xaAirOptLicmVarP(a1),
			func() any {
				return (alEqual(xaAirOptLoopDefOp(a1, fx_2), "l.shr") &&
					alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(a1, fx_2)), cx), 63))
			},
		)
		if alTruthy(s1) {
			return xaAirOptLvMatchSdivMulh(a0, xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(a1, fx_2)), pb, 0), cx)
		} else if alTruthy(s0) {
			return xaAirOptLvMatchSdivMulh(a1, xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(a0, fx_2)), pb, 0), cx)
		} else {
			return nil
		}
	} else if (alEqual(iop, "l.sar") && (xaListLen(as) == 2)) {
		k := xaAirOptLvI64Const(nth(1, as), cx)
		sum := xaAirOptLvURes(nth(0, as), pb, 0)
		if (numberp(k) &&
			(k >= 1) &&
			(k <= 30) &&
			alTruthy(xaAirOptLicmVarP(sum)) &&
			alEqual(xaAirOptLoopDefOp(sum, fx_2), "l.add")) {
			return xaAirOptLvMatchSdivP2(xaAirOptLoopDefArgs(sum, fx_2), k, cx)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Recover and verify constant divisor `d` from the `l.mulh` + opt `l.add x` + opt `l.sar s` half of `trunc_sdiv(x, d)`.
// local
func xaAirOptLvMatchSdivMulh(sh any, x any, cx any) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	sop := func() any { if alTruthy(xaAirOptLicmVarP(sh)) { return xaAirOptLoopDefOp(sh, fx_2) }; return "" }()
	sas := func() any { if alTruthy(xaAirOptLicmVarP(sh)) { return xaAirOptLoopDefArgs(sh, fx_2) }; return nil }()
	hasS := (alEqual(sop, "l.sar") && (xaListLen(sas) == 2) && numberp(xaAirOptLvI64Const(nth(1, sas), cx)))
	s := func() any { if alTruthy(hasS) { return xaAirOptLvI64Const(nth(1, sas), cx) }; return 0 }()
	mid := func() any { if alTruthy(hasS) { return xaAirOptLvURes(nth(0, sas), pb, 0) }; return sh }()
	mas := func() any { if (alTruthy(xaAirOptLicmVarP(mid)) && alEqual(xaAirOptLoopDefOp(mid, fx_2), "l.add")) { return xaAirOptLoopDefArgs(mid, fx_2) }; return nil }()
	addX := ((xaListLen(mas) == 2) &&
		(alEqual(xaAirOptLvURes(nth(0, mas), pb, 0), x) ||
			alEqual(xaAirOptLvURes(nth(1, mas), pb, 0), x)))
	mh := func() any {
		if (!alTruthy(addX)) {
			return mid
		} else if alEqual(xaAirOptLvURes(nth(0, mas), pb, 0), x) {
			return xaAirOptLvURes(nth(1, mas), pb, 0)
		} else {
			return xaAirOptLvURes(nth(0, mas), pb, 0)
		}
	}()
	if (!((s >= 0) &&
		(s <= 62) &&
		alTruthy(xaAirOptLicmVarP(mh)) &&
		alEqual(xaAirOptLoopDefOp(mh, fx_2), "l.mulh"))) {
		return nil
	} else {
		ha := xaAirOptLoopDefArgs(mh, fx_2)
		h0 := xaAirOptLvURes(nth(0, ha), pb, 0)
		h1 := xaAirOptLvURes(nth(1, ha), pb, 0)
		ms := func() any {
			if alEqual(h0, x) {
				return xaAirOptLvI64Const(h1, cx)
			} else if alEqual(h1, x) {
				return xaAirOptLvI64Const(h0, cx)
			} else {
				return nil
			}
		}()
		if ((!numberp(ms)) || (!(alEq((ms < 0), addX)))) {
			return nil
		} else {
			mu := func() any { if (ms < 0) { return (ms + alBigInt("18446744073709551616")) }; return ms }()
			d := func() any { if (mu > 0) { return alDiv((xaAirOptLvPow2(alWrap((64 + s)), 1) + (mu - 1)), mu) }; return 0 }()
			mg := func() any { if ((d >= 3) && (d <= 2147483647)) { return xaAirOptSdivMagic(d) }; return nil }()
			if (pairp(mg) && (alHead(mg) == s) && (xaAirOptI64Wrap(alTail(mg)) == ms)) {
				return alCons(x, d)
			} else {
				return nil
			}
		}
	}
}

// Match power-of-2 `trunc_sdiv(x, 2^k)` sign-rounding addend.
// local
func xaAirOptLvMatchSdivP2(as any, k int64, cx any) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	a0 := xaAirOptLvURes(nth(0, as), pb, 0)
	a1 := xaAirOptLvURes(nth(1, as), pb, 0)
	if alTruthy(xaAirOptLvSdivP2Adj(a1, a0, k, fx_2, pb, cx)) {
		return alCons(a0, alWrap(alShl(1, k)))
	} else if alTruthy(xaAirOptLvSdivP2Adj(a0, a1, k, fx_2, pb, cx)) {
		return alCons(a1, alWrap(alShl(1, k)))
	} else {
		return nil
	}
}

// True when `adj` is the sign-rounding bias of `trunc_sdiv(x, 2^k)`.
// local
func xaAirOptLvSdivP2Adj(adj any, x any, k int64, fx_2 any, pb any, cx any) any {
	if (!(alTruthy(xaAirOptLicmVarP(adj)) && alEqual(xaAirOptLoopDefOp(adj, fx_2), "l.shr"))) {
		return nil
	} else {
		as := xaAirOptLoopDefArgs(adj, fx_2)
		sh := xaAirOptLvI64Const(nth(1, as), cx)
		in := xaAirOptLvURes(nth(0, as), pb, 0)
		return alOr(
			((k == 1) && alEqual(sh, 63) && alEqual(in, x)),
			func() any {
				return alAnd(
					(k >= 2),
					func() any {
						return alAnd(
							alEqual(sh, alWrap((64 - k))),
							func() any {
								return alAnd(
									xaAirOptLicmVarP(in),
									func() any {
										return (alEqual(xaAirOptLoopDefOp(in, fx_2), "l.sar") &&
											alEqual(xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(in, fx_2)), pb, 0), x) &&
											alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(in, fx_2)), cx), 63))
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

// Match untagged `floor_div(x, d)` = `q_t + ((x - q_t * d) >>s 63)`: returns `(x . d)` or nil.
func xaAirOptLvMatchFdiv(r any, cx any) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	if (!(alTruthy(xaAirOptLicmVarP(r)) && alEqual(xaAirOptLoopDefOp(r, fx_2), "l.add"))) {
		return nil
	} else {
		as := xaAirOptLoopDefArgs(r, fx_2)
		a0 := xaAirOptLvURes(nth(0, as), pb, 0)
		a1 := xaAirOptLvURes(nth(1, as), pb, 0)
		r1 := xaAirOptLvMatchFdivPair(a0, a1, cx)
		if alTruthy(r1) {
			return r1
		} else {
			return xaAirOptLvMatchFdivPair(a1, a0, cx)
		}
	}
}

// Helper for `xa-air-opt-lv-match-fdiv` testing `(q_t, adj)` in one order.
// local
func xaAirOptLvMatchFdivPair(qt any, adj any, cx any) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	if (!(alTruthy(xaAirOptLicmVarP(adj)) &&
		alEqual(xaAirOptLoopDefOp(adj, fx_2), "l.sar") &&
		alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(adj, fx_2)), cx), 63))) {
		return nil
	} else {
		sr := xaAirOptLvMatchSrem(xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(adj, fx_2)), pb, 0), cx)
		if (pairp(sr) && alEqual(nth(2, sr), qt)) {
			return alCons(nth(0, sr), nth(1, sr))
		} else {
			return nil
		}
	}
}

// Match `floor_mod(x, d)` = `rem + ((rem >>s 63) & d)` or `x - fdiv(x, d) * d`: returns `(x . d)` or nil.
func xaAirOptLvMatchFmod(r any, tagP any, cx any) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	iop := func() any { if alTruthy(xaAirOptLicmVarP(r)) { return xaAirOptLoopDefOp(r, fx_2) }; return "" }()
	as := func() any { if alTruthy(xaAirOptLicmVarP(r)) { return xaAirOptLoopDefArgs(r, fx_2) }; return nil }()
	if ((!alTruthy(tagP)) && alEqual(iop, "l.add") && (xaListLen(as) == 2)) {
		a0 := xaAirOptLvURes(nth(0, as), pb, 0)
		a1 := xaAirOptLvURes(nth(1, as), pb, 0)
		m1 := xaAirOptLvMatchFmodPair(a0, a1, cx)
		if alTruthy(m1) {
			return m1
		} else {
			return xaAirOptLvMatchFmodPair(a1, a0, cx)
		}
	} else if (alEqual(iop, "l.sub") && (xaListLen(as) == 2)) {
		x := xaAirOptLvURes(nth(0, as), pb, 0)
		pr := xaAirOptLvURes(nth(1, as), pb, 0)
		qv0 := xaAirOptLvLinMulRoot(pr, cx, 0)
		sh3 := alAnd(
			tagP,
			func() any {
				return alAnd(
					xaAirOptLicmVarP(qv0),
					func() any {
						return (alEqual(xaAirOptLoopDefOp(qv0, fx_2), "l.shl") &&
							alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(qv0, fx_2)), cx), 3))
					},
				)
			},
		)
		qv := func() any { if alTruthy(sh3) { return xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(qv0, fx_2)), pb, 0) }; return qv0 }()
		fd := func() any { if (qv == nil) { return nil }; return xaAirOptLvMatchFdiv(qv, cx) }()
		xm := alAnd(
			pairp(fd),
			func() any {
				return func() any {
					if (!alTruthy(tagP)) {
						return alEqual(alHead(fd), x)
					} else {
						return alOr(
							alAnd(
								xaAirOptLicmVarP(alHead(fd)),
								func() any {
									return (alEqual(xaAirOptLoopDefOp(alHead(fd), fx_2), "l.sar") &&
										alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(alHead(fd), fx_2)), cx), 3) &&
										alEqual(xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(alHead(fd), fx_2)), pb, 0), x))
								},
							),
							func() any {
								return alAnd(
									xaAirOptLicmVarP(x),
									func() any {
										return (alEqual(xaAirOptLoopDefOp(x, fx_2), "l.shl") &&
											alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(x, fx_2)), cx), 3) &&
											alEqual(xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(x, fx_2)), pb, 0), alHead(fd)))
									},
								)
							},
						)
					}
				}()
			},
		)
		want := func() any { if pairp(fd) { return func() any { if (alTruthy(tagP) && (!alTruthy(sh3))) { return (8 * alTail(fd)) }; return alTail(fd) }() }; return nil }()
		if (alTruthy(xm) && alEqual(xaAirOptLvLinMul(pr, qv0, cx, 0), want)) {
			return alCons(x, alTail(fd))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Helper for `xa-air-opt-lv-match-fmod` testing `(rem, (rem >>s 63) & d)` in one order.
// local
func xaAirOptLvMatchFmodPair(rem any, adj any, cx any) any {
	fx_2 := alVecRef(cx, 1)
	pb := alVecRef(cx, 3)
	if (!(alTruthy(xaAirOptLicmVarP(adj)) && alEqual(xaAirOptLoopDefOp(adj, fx_2), "l.and"))) {
		return nil
	} else {
		aa := xaAirOptLoopDefArgs(adj, fx_2)
		sr := xaAirOptLvMatchSrem(rem, cx)
		d := func() any { if pairp(sr) { return nth(1, sr) }; return nil }()
		a0 := xaAirOptLvURes(nth(0, aa), pb, 0)
		a1 := xaAirOptLvURes(nth(1, aa), pb, 0)
		sgn := func() any {
			if (numberp(d) && alEqual(xaAirOptLvI64Const(a1, cx), d)) {
				return a0
			} else if (numberp(d) && alEqual(xaAirOptLvI64Const(a0, cx), d)) {
				return a1
			} else {
				return nil
			}
		}()
		if ((!(sgn == nil)) &&
			alTruthy(xaAirOptLicmVarP(sgn)) &&
			alEqual(xaAirOptLoopDefOp(sgn, fx_2), "l.sar") &&
			alEqual(xaAirOptLvURes(nth(0, xaAirOptLoopDefArgs(sgn, fx_2)), pb, 0), rem) &&
			alEqual(xaAirOptLvI64Const(nth(1, xaAirOptLoopDefArgs(sgn, fx_2)), cx), 63)) {
			return alCons(nth(0, sr), d)
		} else {
			return nil
		}
	}
}

// Unwrap any nested `'idg` wrappers to get the inner node.
func xaAirOptLvI32Unwrap(nd any) any {
	if (pairp(nd) && alEq(alHead(nd), alSym("idg"))) {
		return xaAirOptLvI32Unwrap(nth(2, nd))
	} else {
		return nd
	}
}

// Interval `(lo . hi)` of `nd` from `ivmap` (falling back to `[-2^31, 2^31-1]`).
func xaAirOptLvI32GetIv(nd any, ivmap any) any {
	if (pairp(nd) && alEq(alHead(nd), alSym("ic"))) {
		return alCons(nth(1, nd), nth(1, nd))
	} else if (pairp(nd) && alEq(alHead(nd), alSym("idg")) && (!(ivmap == nil)) && alHas(ivmap, nth(1, nd))) {
		return alGet(ivmap, nth(1, nd))
	} else if ((!(ivmap == nil)) && alHas(ivmap, alCat("iv:", alStr(nd)))) {
		return alGet(ivmap, alCat("iv:", alStr(nd)))
	} else {
		return alCons(-2147483648, 2147483647)
	}
}

// Deduplicated trace load names in order from load leaves `ls`.
func xaAirOptLvI32Lnames(ls any, acc any, seen any) any {
	if (ls == nil) {
		return reverse(acc)
	} else if alHas(seen, nth(8, alHead(ls))) {
		return xaAirOptLvI32Lnames(alTail(ls), acc, seen)
	} else {
		return xaAirOptLvI32Lnames(
			alTail(ls),
			alCons(nth(8, alHead(ls)), acc),
			alPut(seen, nth(8, alHead(ls)), true),
		)
	}
}

// Emit small-range unsigned `floor(x / d)` via `(x * M) >>> k` when exact for `[0, hi]`, else nil.
func xaAirOptLvSvSmallDiv(vx any, hi any, d any, ks any, vty any, ms any, fx_2 any) any {
	if (ks == nil) {
		return nil
	} else {
		k := alHead(ks)
		p2 := alWrap(alShl(1, k))
		m := alDiv((p2 + (d - 1)), d)
		rem := ((m * d) - p2)
		if (((hi * m) < 4294967296) && ((hi * rem) < p2)) {
			cm := xaAirOptLvSvIc(m, vty, ms, fx_2)
			pr := xaAirOptLoopEmit(alTail(cm), "lv_dm", vty, "v.mul", []any{vx, alHead(cm)}, fx_2)
			return xaAirOptLoopEmit(
				alTail(pr),
				"lv_ds",
				vty,
				"v.shr",
				[]any{alHead(pr), []any{alSym("imm-i"), k}},
				fx_2,
			)
		} else {
			return xaAirOptLvSvSmallDiv(vx, hi, d, alTail(ks), vty, ms, fx_2)
		}
	}
}

// True when block `b` has the `loop-header` attribute.
// local
func xaR8mlLhP(blk any) any {
	return xaAirVHasAttrP(xaAirBlkAttrs(blk), "loop-header")
}

// Count loop-header blocks in `blocks[i..n)` (fast O(N) skip gate).
// local
func xaR8mlCountLh(blocks []any, i int64, n int64, c int64) any {
	if (i >= n) {
		return c
	} else if alTruthy(xaR8mlLhP(alVecRef(blocks, i))) {
		return xaR8mlCountLh(blocks, alWrap((i + 1)), n, alWrap((c + 1)))
	} else {
		return xaR8mlCountLh(blocks, alWrap((i + 1)), n, c)
	}
}

// Collect single-dst `l.sub`/`l.add`/`l.ptr.add` definitions across `blocks[i..n)` into `m`.
// local
func xaR8mlDefsInsts(insts []any, i int64, n int64, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		op := alStr(xaAirInstOp(ins))
		if (pairp(ds) &&
			(alTail(ds) == nil) &&
			(xaAirInstAttrs(ins) == nil) &&
			(alEqual(op, "l.sub") ||
				alEqual(op, "l.add") ||
				alEqual(op, "l.ptr.add") ||
				alEqual(op, "l.trunc"))) {
			return xaR8mlDefsInsts(insts, alWrap((i + 1)), n, alPut(m, xaAirVDstName(alHead(ds)), ins))
		} else {
			return xaR8mlDefsInsts(insts, alWrap((i + 1)), n, m)
		}
	}
}

// Scan all blocks for `xa-r8ml-defs-insts` and compute predecessor counts `pc-m` per block name.
// local
func xaR8mlScanBlks(blocks []any, i int64, n int64, defM any, pcM any) any {
	if (i >= n) {
		return alCons(defM, pcM)
	} else {
		blk := alVecRef(blocks, i)
		iv := xaAirBlkInsts(blk)
		dm1 := xaR8mlDefsInsts(iv, 0, alLen(iv), defM)
		tm := xaAirBlkTerm(blk)
		pc1 := func() any { if (tm == nil) { return pcM }; return xaR8mlCountTermPreds(xaAirTermArgs(tm), pcM) }()
		return xaR8mlScanBlks(blocks, alWrap((i + 1)), n, dm1, pc1)
	}
}

// Increment predecessor counts for each `blk-ref` target (including `sw-arm` targets) in terminator args `xs`.
// local
func xaR8mlCountTermPreds(xs any, pcM any) any {
	if (xs == nil) {
		return pcM
	} else {
		a := alHead(xs)
		tg := func() any { if pairp(a) { return xaAirVOpTag(a) }; return nil }()
		if alEq(tg, alSym("blk-ref")) {
			tn := xaAirVOpArg1(a)
			return xaR8mlCountTermPreds(
				alTail(xs),
				alPut(pcM, tn, alWrap((func() any { if alHas(pcM, tn) { return alGet(pcM, tn) }; return 0 }() + 1))),
			)
		} else if alEq(tg, alSym("sw-arm")) {
			return xaR8mlCountTermPreds(alCons(nth(2, a), alTail(xs)), pcM)
		} else {
			return xaR8mlCountTermPreds(alTail(xs), pcM)
		}
	}
}

// True when any operand in worklist `wl` references variable name `vn`.
// local
func xaR8mlOpsUseP(wl any, vn any) any {
	if (wl == nil) {
		return nil
	} else {
		a := alHead(wl)
		r := alTail(wl)
		tg := func() any { if pairp(a) { return xaAirVOpTag(a) }; return nil }()
		if (alEq(tg, alSym("var")) && alEqual(xaAirVOpArg1(a), vn)) {
			return true
		} else if alEq(tg, alSym("blk-ref")) {
			return xaR8mlOpsUseP(xaAppendFast(xaAirVOpArg2(a), r), vn)
		} else if alEq(tg, alSym("sw-arm")) {
			return xaR8mlOpsUseP(alCons(nth(2, a), r), vn)
		} else {
			return xaR8mlOpsUseP(r, vn)
		}
	}
}

// True when variable `vn` is used anywhere in `blocks[i..n)` outside block-name set `skip-m`.
// local
func xaR8mlUsedOutsideP(blocks []any, i int64, n int64, skipM any, vn any) any {
	if (i >= n) {
		return nil
	} else {
		blk := alVecRef(blocks, i)
		if alHas(skipM, xaAirBlkName(blk)) {
			return xaR8mlUsedOutsideP(blocks, alWrap((i + 1)), n, skipM, vn)
		} else {
			iv := xaAirBlkInsts(blk)
			tm := xaAirBlkTerm(blk)
			hit := alOr(
				xaR8mlInstsUseP(iv, 0, alLen(iv), vn),
				func() any {
					return alAnd((!(tm == nil)), func() any { return xaR8mlOpsUseP(xaAirTermArgs(tm), vn) })
				},
			)
			if alTruthy(hit) {
				return true
			} else {
				return xaR8mlUsedOutsideP(blocks, alWrap((i + 1)), n, skipM, vn)
			}
		}
	}
}

// True when any instruction in `insts[i..n)` uses variable `vn`.
// local
func xaR8mlInstsUseP(insts []any, i int64, n int64, vn any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaR8mlOpsUseP(xaAirInstArgs(alVecRef(insts, i)), vn)) {
		return true
	} else {
		return xaR8mlInstsUseP(insts, alWrap((i + 1)), n, vn)
	}
}

// Decode an address `(base-op . disp)` indexed by IV `iv` (scale 1, `0 <= disp <= 65536`) for `l.load`/`l.store`/`l.loadx`/`l.storex`.
// local
func xaR8mlAddr(op any, args any, iv any, ldefM any) any {
	if (alEqual(op, "l.loadx") || alEqual(op, "l.storex")) {
		bp := nth(1, args)
		ix := nth(2, args)
		sc := nth(3, args)
		dp := nth(4, args)
		if (alEq(xaAirVOpTag(bp), alSym("var")) &&
			alEq(xaAirVOpTag(ix), alSym("var")) &&
			alEqual(xaAirVOpArg1(ix), iv) &&
			alEqual(sc, []any{alSym("imm-i"), 1}) &&
			alEq(xaAirVOpTag(dp), alSym("imm-i")) &&
			(xaAirVOpArg1(dp) >= 0) &&
			(xaAirVOpArg1(dp) <= 65536)) {
			return alCons(bp, xaAirVOpArg1(dp))
		} else {
			return nil
		}
	} else if (alEqual(op, "l.load") || alEqual(op, "l.store")) {
		bp := nth(1, args)
		of := nth(2, args)
		if (alEq(xaAirVOpTag(bp), alSym("var")) &&
			alEq(xaAirVOpTag(of), alSym("var")) &&
			alEqual(xaAirVOpArg1(of), iv)) {
			return alCons(bp, 0)
		} else if (alEq(xaAirVOpTag(bp), alSym("var")) &&
			alEq(xaAirVOpTag(of), alSym("var")) &&
			alHas(ldefM, xaAirVOpArg1(of))) {
			ai := alGet(ldefM, xaAirVOpArg1(of))
			aa := xaAirInstArgs(ai)
			if (!(alEqual(alStr(xaAirInstOp(ai)), "l.add"))) {
				return nil
			} else if (alEq(xaAirVOpTag(nth(0, aa)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, aa)), iv) &&
				alEq(xaAirVOpTag(nth(1, aa)), alSym("imm-i")) &&
				(xaAirVOpArg1(nth(1, aa)) >= 0) &&
				(xaAirVOpArg1(nth(1, aa)) <= 65536)) {
				return alCons(bp, xaAirVOpArg1(nth(1, aa)))
			} else if (alEq(xaAirVOpTag(nth(1, aa)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(1, aa)), iv) &&
				alEq(xaAirVOpTag(nth(0, aa)), alSym("imm-i")) &&
				(xaAirVOpArg1(nth(0, aa)) >= 0) &&
				(xaAirVOpArg1(nth(0, aa)) <= 65536)) {
				return alCons(bp, xaAirVOpArg1(nth(0, aa)))
			} else {
				return nil
			}
		} else if (alEq(xaAirVOpTag(bp), alSym("var")) &&
			alEq(xaAirVOpTag(of), alSym("imm-i")) &&
			(xaAirVOpArg1(of) >= 0) &&
			(xaAirVOpArg1(of) <= 65536) &&
			alHas(ldefM, xaAirVOpArg1(bp))) {
			pi := alGet(ldefM, xaAirVOpArg1(bp))
			pa := xaAirInstArgs(pi)
			if (alEqual(alStr(xaAirInstOp(pi)), "l.ptr.add") &&
				alEq(xaAirVOpTag(nth(0, pa)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, pa)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(1, pa)), iv)) {
				return alCons(nth(0, pa), xaAirVOpArg1(of))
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

// Match header `blk` of an 8-byte loop `(wh ((iv i64)) ... (br c wb (exit iv)))` returning `(list iv N wb-nm exit-bref step-var)` or nil.
// Recognizes both `(l.le iv (l.sub N 8))` and `(l.le (l.add iv 8) N)`.
// local
func xaR8mlMatchQhdr(blk any, defM any) any {
	ps := xaAirBlkParams(blk)
	tm := xaAirBlkTerm(blk)
	iv := xaAirBlkInsts(blk)
	ni := alLen(iv)
	if (!(alTruthy(xaR8mlLhP(blk)) &&
		pairp(ps) &&
		(alTail(ps) == nil) &&
		alEqual(alStr(xaAirVParamType(alHead(ps))), "i64") &&
		(!(tm == nil)) &&
		alEqual(alStr(xaAirTermOp(tm)), "br") &&
		(ni >= 1) &&
		(ni <= 2))) {
		return nil
	} else {
		pnm := xaAirVParamName(alHead(ps))
		targs := xaAirTermArgs(tm)
		cOp := nth(0, targs)
		tb := nth(1, targs)
		fb := nth(2, targs)
		ci := alVecRef(iv, alWrap((ni - 1)))
		cds := xaAirInstDsts(ci)
		cas := xaAirInstArgs(ci)
		if (!(alEq(xaAirVOpTag(cOp), alSym("var")) &&
			pairp(cds) &&
			(alTail(cds) == nil) &&
			alEqual(xaAirVDstName(alHead(cds)), xaAirVOpArg1(cOp)) &&
			alEqual(alStr(xaAirInstOp(ci)), "l.le") &&
			(xaAirVOpArg2(tb) == nil) &&
			alEqual(xaAirVOpArg2(fb), []any{[]any{alSym("var"), pnm}}))) {
			return nil
		} else {
			c0 := nth(0, cas)
			c1 := nth(1, cas)
			if ((ni == 1) &&
				alEq(xaAirVOpTag(c0), alSym("var")) &&
				alEqual(xaAirVOpArg1(c0), pnm) &&
				alEq(xaAirVOpTag(c1), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(c1)) &&
				(!f64p(xaAirVOpArg1(c1))) &&
				(xaAirVOpArg1(c1) >= 0) &&
				(xaAirVOpArg1(c1) <= 2147483639)) {
				return []any{pnm, []any{alSym("imm-i"), (xaAirVOpArg1(c1) + 8)}, xaAirVOpArg1(tb), fb, nil}
			} else if ((ni == 1) &&
				alEq(xaAirVOpTag(c0), alSym("var")) &&
				alEqual(xaAirVOpArg1(c0), pnm) &&
				alEq(xaAirVOpTag(c1), alSym("var")) &&
				alHas(defM, xaAirVOpArg1(c1))) {
				si := alGet(defM, xaAirVOpArg1(c1))
				sa := xaAirInstArgs(si)
				if (alEqual(alStr(xaAirInstOp(si)), "l.sub") && alEqual(nth(1, sa), []any{alSym("imm-i"), 8})) {
					return []any{pnm, nth(0, sa), xaAirVOpArg1(tb), fb, nil}
				} else {
					return nil
				}
			} else if (ni == 2) {
				a0 := alVecRef(iv, 0)
				a0d := xaAirInstDsts(a0)
				a0a := xaAirInstArgs(a0)
				if (alEqual(alStr(xaAirInstOp(a0)), "l.add") &&
					pairp(a0d) &&
					(alTail(a0d) == nil) &&
					alEq(xaAirVOpTag(c0), alSym("var")) &&
					alEqual(xaAirVOpArg1(c0), xaAirVDstName(alHead(a0d))) &&
					((alEq(xaAirVOpTag(nth(0, a0a)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, a0a)), pnm) &&
							alEqual(nth(1, a0a), []any{alSym("imm-i"), 8})) ||
						(alEq(xaAirVOpTag(nth(1, a0a)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(1, a0a)), pnm) &&
							alEqual(nth(0, a0a), []any{alSym("imm-i"), 8})))) {
					return []any{pnm, c1, xaAirVOpArg1(tb), fb, xaAirVDstName(alHead(a0d))}
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Match header `blk` of a 1-byte tail loop `(wh ((jv i64)) (l.lt jv N) (br c wb exit))`, returning `(list jv wb-nm exit-bref)` or nil.
// local
func xaR8mlMatchBhdr(blk any, wantN any) any {
	ps := xaAirBlkParams(blk)
	tm := xaAirBlkTerm(blk)
	iv := xaAirBlkInsts(blk)
	if (!(alTruthy(xaR8mlLhP(blk)) &&
		pairp(ps) &&
		(alTail(ps) == nil) &&
		alEqual(alStr(xaAirVParamType(alHead(ps))), "i64") &&
		(!(tm == nil)) &&
		alEqual(alStr(xaAirTermOp(tm)), "br") &&
		(alLen(iv) == 1))) {
		return nil
	} else {
		pnm := xaAirVParamName(alHead(ps))
		targs := xaAirTermArgs(tm)
		ci := alVecRef(iv, 0)
		cds := xaAirInstDsts(ci)
		cas := xaAirInstArgs(ci)
		if (alEq(xaAirVOpTag(nth(0, targs)), alSym("var")) &&
			pairp(cds) &&
			(alTail(cds) == nil) &&
			alEqual(xaAirVDstName(alHead(cds)), xaAirVOpArg1(nth(0, targs))) &&
			alEqual(alStr(xaAirInstOp(ci)), "l.lt") &&
			alEq(xaAirVOpTag(nth(0, cas)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, cas)), pnm) &&
			alEqual(nth(1, cas), wantN) &&
			(xaAirVOpArg2(nth(1, targs)) == nil)) {
			return []any{pnm, xaAirVOpArg1(nth(1, targs)), nth(2, targs)}
		} else {
			return nil
		}
	}
}

// Inspect a single copy-loop body `blk` of width `mty` (`"i64"` / `"i8"`) and stride `step`: returns `(list src dsrc dst ddst)` or nil.
// local
func xaR8mlMatchCopyBody(blk any, hdrNm any, iv any, mty any, step int64) any {
	tm := xaAirBlkTerm(blk)
	insts := xaAirBlkInsts(blk)
	if (!((xaAirBlkParams(blk) == nil) && (!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "jump"))) {
		return nil
	} else {
		jb := nth(0, xaAirTermArgs(tm))
		ja := xaAirVOpArg2(jb)
		ldef := xaR8mlDefsInsts(insts, 0, alLen(insts), map[any]any{})
		if (!(alEqual(xaAirVOpArg1(jb), hdrNm) &&
			pairp(ja) &&
			(alTail(ja) == nil) &&
			alEq(xaAirVOpTag(alHead(ja)), alSym("var")) &&
			alHas(ldef, xaAirVOpArg1(alHead(ja))))) {
			return nil
		} else {
			si := alGet(ldef, xaAirVOpArg1(alHead(ja)))
			sa := xaAirInstArgs(si)
			stepOk := (alEqual(alStr(xaAirInstOp(si)), "l.add") &&
				((alEq(xaAirVOpTag(nth(0, sa)), alSym("var")) &&
						alEqual(xaAirVOpArg1(nth(0, sa)), iv) &&
						alEqual(nth(1, sa), []any{alSym("imm-i"), step})) ||
					(alEq(xaAirVOpTag(nth(1, sa)), alSym("var")) &&
						alEqual(xaAirVOpArg1(nth(1, sa)), iv) &&
						alEqual(nth(0, sa), []any{alSym("imm-i"), step}))))
			if (!alTruthy(stepOk)) {
				return nil
			} else {
				return xaR8mlScanCopyBody(insts, 0, alLen(insts), iv, mty, ldef, nil, nil)
			}
		}
	}
}

// Walk instructions of a copy body: allow pure `l.add`/`l.ptr.add`, one `mty` load, and one `mty` store of that load.
// local
func xaR8mlScanCopyBody(insts []any, i int64, n int64, iv any, mty any, ldef any, ldInfo any, stInfo any) any {
	if (i >= n) {
		if ((!(ldInfo == nil)) && (!(stInfo == nil))) {
			return []any{nth(1, ldInfo), nth(2, ldInfo), alHead(stInfo), alTail(stInfo)}
		} else {
			return nil
		}
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		ds := xaAirInstDsts(ins)
		if (!(xaAirInstAttrs(ins) == nil)) {
			return nil
		} else if (alEqual(op, "l.add") || alEqual(op, "l.ptr.add")) {
			return xaR8mlScanCopyBody(insts, alWrap((i + 1)), n, iv, mty, ldef, ldInfo, stInfo)
		} else if ((alEqual(op, "l.load") || alEqual(op, "l.loadx")) &&
			(ldInfo == nil) &&
			(stInfo == nil) &&
			pairp(ds) &&
			(alTail(ds) == nil) &&
			alEqual(alStr(xaAirVParamType(alHead(ds))), mty)) {
			ad := xaR8mlAddr(op, as, iv, ldef)
			if (ad == nil) {
				return nil
			} else {
				return xaR8mlScanCopyBody(
					insts,
					alWrap((i + 1)),
					n,
					iv,
					mty,
					ldef,
					[]any{xaAirVDstName(alHead(ds)), alHead(ad), alTail(ad)},
					nil,
				)
			}
		} else if ((alEqual(op, "l.store") || alEqual(op, "l.storex")) &&
			(!(ldInfo == nil)) &&
			(stInfo == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, as))), mty)) {
			vop := func() any { if alEqual(op, "l.store") { return nth(3, as) }; return nth(5, as) }()
			ad := xaR8mlAddr(op, as, iv, ldef)
			if ((!(ad == nil)) &&
				alEq(xaAirVOpTag(vop), alSym("var")) &&
				alEqual(xaAirVOpArg1(vop), nth(0, ldInfo))) {
				return xaR8mlScanCopyBody(insts, alWrap((i + 1)), n, iv, mty, ldef, ldInfo, ad)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// True when operand `v` is constant zero (either `(imm-i 0)` or `l.trunc` of `(imm-i 0)` in `ldef`).
// local
func xaR8mlZeroValP(v any, ldef any) any {
	if alEqual(v, []any{alSym("imm-i"), 0}) {
		return true
	} else if (alEq(xaAirVOpTag(v), alSym("var")) && alHas(ldef, xaAirVOpArg1(v))) {
		ti := alGet(ldef, xaAirVOpArg1(v))
		return (alEqual(alStr(xaAirInstOp(ti)), "l.trunc") &&
			alEqual(nth(1, xaAirInstArgs(ti)), []any{alSym("imm-i"), 0}))
	} else {
		return nil
	}
}

// Inspect a single zero-fill loop body `blk` of width `mty` and stride `step`: returns `(dst-op . disp)` or nil.
// local
func xaR8mlMatchZeroBody(blk any, hdrNm any, iv any, mty any, step int64, hdrStepVar any) any {
	tm := xaAirBlkTerm(blk)
	insts := xaAirBlkInsts(blk)
	if (!((xaAirBlkParams(blk) == nil) && (!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "jump"))) {
		return nil
	} else {
		jb := nth(0, xaAirTermArgs(tm))
		ja := xaAirVOpArg2(jb)
		ldef := xaR8mlDefsInsts(insts, 0, alLen(insts), map[any]any{})
		if (!(alEqual(xaAirVOpArg1(jb), hdrNm) &&
			pairp(ja) &&
			(alTail(ja) == nil) &&
			alEq(xaAirVOpTag(alHead(ja)), alSym("var")))) {
			return nil
		} else {
			jnm := xaAirVOpArg1(alHead(ja))
			stepOk := alOr(
				((!(hdrStepVar == nil)) && alEqual(jnm, hdrStepVar)),
				func() any {
					return alAnd(
						alHas(ldef, jnm),
						func() any {
							return func() any {
								si := alGet(ldef, jnm)
								sa := xaAirInstArgs(si)
								return (alEqual(alStr(xaAirInstOp(si)), "l.add") &&
									((alEq(xaAirVOpTag(nth(0, sa)), alSym("var")) &&
											alEqual(xaAirVOpArg1(nth(0, sa)), iv) &&
											alEqual(nth(1, sa), []any{alSym("imm-i"), step})) ||
										(alEq(xaAirVOpTag(nth(1, sa)), alSym("var")) &&
											alEqual(xaAirVOpArg1(nth(1, sa)), iv) &&
											alEqual(nth(0, sa), []any{alSym("imm-i"), step}))))
							}()
						},
					)
				},
			)
			if (!alTruthy(stepOk)) {
				return nil
			} else {
				return xaR8mlScanZeroBody(insts, 0, alLen(insts), iv, mty, ldef, nil)
			}
		}
	}
}

// Walk instructions of a zero-fill body: allow pure `l.add`/`l.ptr.add`/`l.trunc` and one `mty` zero store.
// local
func xaR8mlScanZeroBody(insts []any, i int64, n int64, iv any, mty any, ldef any, stInfo any) any {
	if (i >= n) {
		return stInfo
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if (!(xaAirInstAttrs(ins) == nil)) {
			return nil
		} else if (alEqual(op, "l.add") || alEqual(op, "l.ptr.add") || alEqual(op, "l.trunc")) {
			return xaR8mlScanZeroBody(insts, alWrap((i + 1)), n, iv, mty, ldef, stInfo)
		} else if ((alEqual(op, "l.store") || alEqual(op, "l.storex")) &&
			(stInfo == nil) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, as))), mty)) {
			vop := func() any { if alEqual(op, "l.store") { return nth(3, as) }; return nth(5, as) }()
			ad := xaR8mlAddr(op, as, iv, ldef)
			if ((!(ad == nil)) && (alTail(ad) == 0) && alTruthy(xaR8mlZeroValP(vop, ldef))) {
				return xaR8mlScanZeroBody(insts, alWrap((i + 1)), n, iv, mty, ldef, ad)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Safe predecessor-count lookup in `pc-m`, returning 0 for unreachable blocks absent from `pc-m`.
// local
func xaR8mlPc(pcM any, bn any) any {
	if alHas(pcM, bn) {
		return alGet(pcM, bn)
	} else {
		return 0
	}
}

// Redirect a single `blk-ref` to `old-nm` (with optional `want-zero-p` match) to `new-nm`.
// local
func xaR8mlRedirBref(opnd any, oldNm any, newNm any, wantZeroP any) any {
	if (pairp(opnd) && alEq(xaAirVOpTag(opnd), alSym("blk-ref")) && alEqual(xaAirVOpArg1(opnd), oldNm)) {
		if (alTruthy(wantZeroP) && (!(alEqual(xaAirVOpArg2(opnd), []any{[]any{alSym("imm-i"), 0}})))) {
			return opnd
		} else {
			return []any{
				alSym("blk-ref"),
				newNm,
				func() any { if alTruthy(wantZeroP) { return nil }; return xaAirVOpArg2(opnd) }(),
			}
		}
	} else {
		return opnd
	}
}

// Redirect every non-backedge `blk-ref` (including inside `sw-arm`) to `old-nm` to `new-nm`.
// local
func xaR8mlRedirOp(opnd any, oldNm any, newNm any, wantZeroP any) any {
	if (pairp(opnd) && alEq(xaAirVOpTag(opnd), alSym("sw-arm"))) {
		return []any{alSym("sw-arm"), nth(1, opnd), xaR8mlRedirBref(nth(2, opnd), oldNm, newNm, wantZeroP)}
	} else {
		return xaR8mlRedirBref(opnd, oldNm, newNm, wantZeroP)
	}
}

// Apply `xa-r8ml-redir-op` across a terminator's argument list.
// local
func xaR8mlRedirArgs(xs any, oldNm any, newNm any, wantZeroP any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaR8mlRedirArgs(
			alTail(xs),
			oldNm,
			newNm,
			wantZeroP,
			alCons(xaR8mlRedirOp(alHead(xs), oldNm, newNm, wantZeroP), acc),
		)
	}
}

// Rewrite non-backedge terminators in `blocks[i..n)` (skipping `skip-nm`) targeting `old-nm` -> `new-nm`.
// local
func xaR8mlRedirBlks(blocks []any, i int64, n int64, skipNm any, oldNm any, newNm any, wantZeroP any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, i)
		bn := xaAirBlkName(blk)
		tm := xaAirBlkTerm(blk)
		if (alEqual(bn, skipNm) || (tm == nil)) {
			return xaR8mlRedirBlks(blocks, alWrap((i + 1)), n, skipNm, oldNm, newNm, wantZeroP, alCons(blk, acc))
		} else {
			nargs := xaR8mlRedirArgs(xaAirTermArgs(tm), oldNm, newNm, wantZeroP, nil)
			return xaR8mlRedirBlks(
				blocks,
				alWrap((i + 1)),
				n,
				skipNm,
				oldNm,
				newNm,
				wantZeroP,
				alCons(xaAirMkBlk(
					xaAirBlkId(blk),
					bn,
					xaAirBlkParams(blk),
					xaAirBlkInsts(blk),
					xaAirMkTerm(xaAirTermOp(tm), nargs, xaAirTermSrc(tm), xaAirTermAttrs(tm)),
					xaAirBlkAttrs(blk),
				), acc),
			)
		}
	}
}

// Stamp `"cold"` on block `idx` (when absent) so x86-64 block layout places fast paths as straight-line fallthroughs.
// local
func xaR8mlMarkCold(blocks []any, idx int64) any {
	b := alVecRef(blocks, idx)
	at := xaAirBlkAttrs(b)
	if alTruthy(xaAirVHasAttrP(at, "cold")) {
		return blocks
	} else {
		return vecSet(
			blocks,
			idx,
			xaAirMkBlk(
				xaAirBlkId(b),
				xaAirBlkName(b),
				xaAirBlkParams(b),
				xaAirBlkInsts(b),
				xaAirBlkTerm(b),
				alCons("cold", at),
			),
		)
	}
}

// Replace `(l.le iv old-lim)` in `wh_q` (`idx`) with `(l.le iv new-lim)` defined in the cold fallback preheader `fb`,
// preserving exact signed semantics while freeing `old-lim`'s register on the fast path so the leaf stays frame-free.
// local
func xaR8mlRebindQhdr(blocks []any, idx int64, iv any, newLim any) any {
	b := alVecRef(blocks, idx)
	insts := xaAirBlkInsts(b)
	if (!(alLen(insts) == 1)) {
		return blocks
	} else {
		ci := alVecRef(insts, 0)
		i1 := xaAirMkInst(
			xaAirInstDsts(ci),
			"l.le",
			[]any{[]any{alSym("var"), iv}, []any{alSym("var"), newLim}},
			xaAirInstFacts(ci),
			xaAirInstSrc(ci),
			xaAirInstAttrs(ci),
		)
		return vecSet(
			blocks,
			idx,
			xaAirMkBlk(
				xaAirBlkId(b),
				xaAirBlkName(b),
				xaAirBlkParams(b),
				xaAirListToVec([]any{i1}),
				xaAirBlkTerm(b),
				xaAirBlkAttrs(b),
			),
		)
	}
}

// Emit non-overlapping tail-first copy instructions for exact constant `16 <= C <= 64` (tail remainder first, then 16B
// chunks down to offset 0, hiding store-buffer drain latency on freshly written buffer heads).
// local
func xaR8mlConstCopyTail(src any, dsrc int64, dst any, ddst int64, off int64, rem int64, pfx any, k int64, acc any) any {
	if (rem <= 0) {
		return acc
	} else {
		w := func() any {
			if (rem >= 8) {
				return 8
			} else if (rem >= 4) {
				return 4
			} else if (rem >= 2) {
				return 2
			} else {
				return 1
			}
		}()
		mty := func() any {
			if (w == 8) {
				return "i64"
			} else if (w == 4) {
				return "i32"
			} else if (w == 2) {
				return "i16"
			} else {
				return "i8"
			}
		}()
		vn := alCat(pfx, alCat("t", alStr(k)))
		ld := xaAirMkInst(
			[]any{[]any{vn, mty}},
			"l.load",
			[]any{[]any{alSym("imm-type"), mty}, src, []any{alSym("imm-i"), alWrap((dsrc + off))}},
			nil,
			nil,
			nil,
		)
		st := xaAirMkInst(
			nil,
			"l.store",
			[]any{
				[]any{alSym("imm-type"), mty},
				dst,
				[]any{alSym("imm-i"), alWrap((ddst + off))},
				[]any{alSym("var"), vn},
			},
			nil,
			nil,
			nil,
		)
		return xaR8mlConstCopyTail(
			src,
			dsrc,
			dst,
			ddst,
			alWrap((off + w)),
			alWrap((rem - w)),
			pfx,
			alWrap((k + 1)),
			alCons(st, alCons(ld, acc)),
		)
	}
}

// Emit 16-byte SIMD copy chunks in descending order `off = hi16, hi16 - 16, ..., 0`.
// local
func xaR8mlConstCopyV16(src any, dsrc int64, dst any, ddst int64, off int64, pfx any, k int64, acc any) any {
	if (off < 0) {
		return reverse(acc)
	} else {
		vt := []any{alSym("vec"), "i8", 16}
		it := []any{alSym("imm-type"), vt}
		vn := alCat(pfx, alCat("v", alStr(k)))
		ld := xaAirMkInst(
			[]any{[]any{vn, vt}},
			"v.load",
			[]any{it, src, []any{alSym("imm-i"), alWrap((dsrc + off))}},
			nil,
			nil,
			nil,
		)
		st := xaAirMkInst(
			nil,
			"v.store",
			[]any{it, dst, []any{alSym("imm-i"), alWrap((ddst + off))}, []any{alSym("var"), vn}},
			nil,
			nil,
			nil,
		)
		return xaR8mlConstCopyV16(
			src,
			dsrc,
			dst,
			ddst,
			alWrap((off - 16)),
			pfx,
			alWrap((k + 1)),
			alCons(st, alCons(ld, acc)),
		)
	}
}

// Build blocks for a disjoint-guarded 16-byte SIMD copy: exact non-overlapping tail-first chunks for constant
// `16 <= N <= 64`, else general tail-first 16B SIMD + overlapping head/tail for runtime `N >= 16`.
// local
func xaR8mlBuildCopyBlks(tag any, nOp any, src any, dsrc any, dst any, ddst any, whQNm any, exitBref any, valtbl any) any {
	p := alCat("mlc", alStr(tag), "_")
	constN := func() any {
		if (alEq(xaAirVOpTag(nOp), alSym("imm-i")) &&
			numberp(xaAirVOpArg1(nOp)) &&
			(!f64p(xaAirVOpArg1(nOp))) &&
			(xaAirVOpArg1(nOp) >= 16) &&
			(xaAirVOpArg1(nOp) <= 64)) {
			return xaAirVOpArg1(nOp)
		} else {
			return nil
		}
	}()
	vt := []any{alSym("vec"), "i8", 16}
	it := []any{alSym("imm-type"), vt}
	bnChk := alCat(p, "chk")
	bnAl := alCat(p, "al")
	bnVi := alCat(p, "vi")
	bnV16 := alCat(p, "v16")
	bnTl := alCat(p, "tl")
	bnFb := alCat(p, "fb")
	vN16 := alCat(p, "n16")
	vCn := alCat(p, "cn")
	vSp := alCat(p, "sp")
	vDp := alCat(p, "dp")
	vSi := alCat(p, "si")
	vDi := alCat(p, "di")
	vDf := alCat(p, "df")
	vKd := alCat(p, "kd")
	vSh := alCat(p, "sh")
	vNm1 := alCat(p, "nm1")
	vSn := alCat(p, "sn")
	vDj := alCat(p, "dj")
	vV0 := alCat(p, "v0")
	vC32 := alCat(p, "c32")
	vLm := alCat(p, "lm")
	vVi := alCat(p, "vi")
	vVl := alCat(p, "vl")
	vVi1 := alCat(p, "vi1")
	vCv := alCat(p, "cv")
	vVt := alCat(p, "vt")
	fb := []any{alSym("blk-ref"), bnFb, nil}
	spOp := func() any { if (dsrc == 0) { return src }; return []any{alSym("var"), vSp} }()
	dpOp := func() any { if (ddst == 0) { return dst }; return []any{alSym("var"), vDp} }()
	dk := alWrap((alWrap((ddst - dsrc)) - 1))
	bFb := xaAirMkBlk(
		0,
		bnFb,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vLm, "i64"}},
					"l.sub",
					[]any{nOp, []any{alSym("imm-i"), 8}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), whQNm, []any{[]any{alSym("imm-i"), 0}}}},
			nil,
			nil,
		),
		[]any{"cold"},
	)
	if (!(constN == nil)) {
		rem := (constN & 15)
		c16 := alWrap((constN - rem))
		bAl := xaAirMkBlk(
			0,
			bnAl,
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst([]any{[]any{vDi, "i64"}}, "l.ptr.to.i64", []any{dst}, nil, nil, nil),
					xaAirMkInst([]any{[]any{vSi, "i64"}}, "l.ptr.to.i64", []any{src}, nil, nil, nil),
					xaAirMkInst(
						[]any{[]any{vDf, "i64"}},
						"l.sub",
						[]any{[]any{alSym("var"), vDi}, []any{alSym("var"), vSi}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vSh, "i64"}},
						"l.add",
						[]any{[]any{alSym("var"), vDf}, []any{alSym("imm-i"), alWrap((constN + dk))}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vDj, "b1"}},
						"l.ule",
						[]any{[]any{alSym("var"), vSh}, []any{alSym("imm-i"), alWrap((2 * alWrap((constN - 1))))}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{[]any{alSym("var"), vDj}, fb, []any{alSym("blk-ref"), bnVi, nil}},
				nil,
				nil,
			),
			nil,
		)
		tis := xaR8mlConstCopyTail(src, dsrc, dst, ddst, c16, rem, p, 0, nil)
		vis := xaR8mlConstCopyV16(src, dsrc, dst, ddst, alWrap((c16 - 16)), p, 0, tis)
		bVi := xaAirMkBlk(
			0,
			bnVi,
			nil,
			xaAirListToVec(vis),
			xaAirMkTerm("jump", []any{exitBref}, nil, nil),
			nil,
		)
		return []any{bnAl, vLm, []any{bAl, bVi, bFb}}
	} else {
		bChk := xaAirMkBlk(
			0,
			bnChk,
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{vCn, "b1"}},
						"l.lt",
						[]any{nOp, []any{alSym("imm-i"), 16}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{[]any{alSym("var"), vCn}, fb, []any{alSym("blk-ref"), alCat(p, "hi"), nil}},
				nil,
				nil,
			),
			nil,
		)
		bHi := xaAirMkBlk(
			0,
			alCat(p, "hi"),
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{alCat(p, "ch"), "b1"}},
						"l.gt",
						[]any{nOp, []any{alSym("imm-i"), 2147483647}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{[]any{alSym("var"), alCat(p, "ch")}, fb, []any{alSym("blk-ref"), bnAl, nil}},
				nil,
				nil,
			),
			nil,
		)
		bAl := xaAirMkBlk(
			0,
			bnAl,
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst([]any{[]any{vDi, "i64"}}, "l.ptr.to.i64", []any{dst}, nil, nil, nil),
					xaAirMkInst([]any{[]any{vSi, "i64"}}, "l.ptr.to.i64", []any{src}, nil, nil, nil),
					xaAirMkInst(
						[]any{[]any{vDf, "i64"}},
						"l.sub",
						[]any{[]any{alSym("var"), vDi}, []any{alSym("var"), vSi}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vKd, "i64"}},
						"l.add",
						[]any{nOp, []any{alSym("imm-i"), dk}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vSh, "i64"}},
						"l.add",
						[]any{[]any{alSym("var"), vDf}, []any{alSym("var"), vKd}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vNm1, "i64"}},
						"l.sub",
						[]any{nOp, []any{alSym("imm-i"), 1}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vSn, "i64"}},
						"l.shl",
						[]any{[]any{alSym("var"), vNm1}, []any{alSym("imm-i"), 1}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vDj, "b1"}},
						"l.ule",
						[]any{[]any{alSym("var"), vSh}, []any{alSym("var"), vSn}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{[]any{alSym("var"), vDj}, fb, []any{alSym("blk-ref"), bnVi, nil}},
				nil,
				nil,
			),
			nil,
		)
		viIs0 := []any{
			xaAirMkInst(
				[]any{[]any{vN16, "i64"}},
				"l.sub",
				[]any{nOp, []any{alSym("imm-i"), 16}},
				nil,
				nil,
				nil,
			),
			xaAirMkInst(
				[]any{[]any{vVt, vt}},
				"v.load",
				[]any{it, spOp, []any{alSym("var"), vN16}},
				nil,
				nil,
				nil,
			),
			xaAirMkInst(
				nil,
				"v.store",
				[]any{it, dpOp, []any{alSym("var"), vN16}, []any{alSym("var"), vVt}},
				nil,
				nil,
				nil,
			),
			xaAirMkInst(
				[]any{[]any{vC32, "b1"}},
				"l.gt",
				[]any{[]any{alSym("var"), vN16}, []any{alSym("imm-i"), 16}},
				nil,
				nil,
				nil,
			),
		}
		viIs1 := func() any {
			if (ddst == 0) {
				return viIs0
			} else {
				return alCons(xaAirMkInst(
					[]any{[]any{vDp, "ptr"}},
					"l.ptr.add",
					[]any{dst, []any{alSym("imm-i"), ddst}},
					nil,
					nil,
					nil,
				), viIs0)
			}
		}()
		viIs2 := func() any {
			if (dsrc == 0) {
				return viIs1
			} else {
				return alCons(xaAirMkInst(
					[]any{[]any{vSp, "ptr"}},
					"l.ptr.add",
					[]any{src, []any{alSym("imm-i"), dsrc}},
					nil,
					nil,
					nil,
				), viIs1)
			}
		}()
		bnV2 := alCat(p, "v2")
		vV2 := alCat(p, "v2")
		vC48 := alCat(p, "c48")
		bVi := xaAirMkBlk(
			0,
			bnVi,
			nil,
			xaAirListToVec(viIs2),
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), vC32},
					[]any{alSym("blk-ref"), bnV2, nil},
					[]any{alSym("blk-ref"), bnTl, nil},
				},
				nil,
				nil,
			),
			nil,
		)
		bV2 := xaAirMkBlk(
			0,
			bnV2,
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{vV2, vt}},
						"v.load",
						[]any{it, spOp, []any{alSym("imm-i"), 16}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						nil,
						"v.store",
						[]any{it, dpOp, []any{alSym("imm-i"), 16}, []any{alSym("var"), vV2}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vC48, "b1"}},
						"l.gt",
						[]any{[]any{alSym("var"), vN16}, []any{alSym("imm-i"), 32}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), vC48},
					[]any{alSym("blk-ref"), bnV16, []any{[]any{alSym("imm-i"), 32}}},
					[]any{alSym("blk-ref"), bnTl, nil},
				},
				nil,
				nil,
			),
			nil,
		)
		bV16 := xaAirMkBlk(
			0,
			bnV16,
			[]any{[]any{vVi, "i64"}},
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{vVl, vt}},
						"v.load",
						[]any{it, spOp, []any{alSym("var"), vVi}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						nil,
						"v.store",
						[]any{it, dpOp, []any{alSym("var"), vVi}, []any{alSym("var"), vVl}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vVi1, "i64"}},
						"l.add",
						[]any{[]any{alSym("var"), vVi}, []any{alSym("imm-i"), 16}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vCv, "b1"}},
						"l.lt",
						[]any{[]any{alSym("var"), vVi1}, []any{alSym("var"), vN16}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{
					[]any{alSym("var"), vCv},
					[]any{alSym("blk-ref"), bnV16, []any{[]any{alSym("var"), vVi1}}},
					[]any{alSym("blk-ref"), bnTl, nil},
				},
				nil,
				nil,
			),
			[]any{"loop-header", "cold"},
		)
		bTl := xaAirMkBlk(
			0,
			bnTl,
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{vV0, vt}},
						"v.load",
						[]any{it, spOp, []any{alSym("imm-i"), 0}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						nil,
						"v.store",
						[]any{it, dpOp, []any{alSym("imm-i"), 0}, []any{alSym("var"), vV0}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm("jump", []any{exitBref}, nil, nil),
			nil,
		)
		return []any{bnChk, vLm, []any{bChk, bHi, bAl, bVi, bV2, bV16, bTl, bFb}}
	}
}

// Emit exact non-overlapping zero stores for constant range `[off, off + rem)` (`1 <= rem <= 64`).
// local
func xaR8mlConstZeroInsts(dst any, off int64, rem int64, pfx any, k int64, acc any) any {
	if (rem <= 0) {
		return reverse(acc)
	} else {
		w := func() any {
			if (rem >= 8) {
				return 8
			} else if (rem >= 4) {
				return 4
			} else if (rem >= 2) {
				return 2
			} else {
				return 1
			}
		}()
		mty := func() any {
			if (w == 8) {
				return "i64"
			} else if (w == 4) {
				return "i32"
			} else if (w == 2) {
				return "i16"
			} else {
				return "i8"
			}
		}()
		vn := alCat(pfx, alCat("z", alStr(k)))
		acc1 := func() any {
			if (w == 8) {
				return alCons(xaAirMkInst(
					nil,
					"l.store",
					[]any{
						[]any{alSym("imm-type"), "i64"},
						dst,
						[]any{alSym("imm-i"), off},
						[]any{alSym("imm-i"), 0},
					},
					nil,
					nil,
					nil,
				), acc)
			} else {
				return alCons(xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), mty}, dst, []any{alSym("imm-i"), off}, []any{alSym("var"), vn}},
					nil,
					nil,
					nil,
				), alCons(xaAirMkInst(
					[]any{[]any{vn, mty}},
					"l.trunc",
					[]any{[]any{alSym("imm-type"), mty}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				), acc))
			}
		}()
		return xaR8mlConstZeroInsts(dst, alWrap((off + w)), alWrap((rem - w)), pfx, alWrap((k + 1)), acc1)
	}
}

// Return the unique constant `imm-i` entry argument passed into `hq-nm` across all non-backedge preds, or nil.
// local
func xaR8mlConstEntryArg(blocks []any, i int64, n int64, skipNm any, hqNm any, found any) any {
	if (i >= n) {
		if alEq(found, alSym("none")) {
			return nil
		} else {
			return found
		}
	} else {
		blk := alVecRef(blocks, i)
		tm := xaAirBlkTerm(blk)
		if (alEqual(xaAirBlkName(blk), skipNm) || (tm == nil)) {
			return xaR8mlConstEntryArg(blocks, alWrap((i + 1)), n, skipNm, hqNm, found)
		} else {
			nf := xaR8mlConstEntryInArgs(xaAirTermArgs(tm), hqNm, found)
			if (nf == nil) {
				return nil
			} else {
				return xaR8mlConstEntryArg(blocks, alWrap((i + 1)), n, skipNm, hqNm, nf)
			}
		}
	}
}

// Scan terminator args `xs` (including `sw-arm` targets) for `(blk-ref hq-nm ((imm-i C)))` consistency.
// local
func xaR8mlConstEntryInArgs(xs any, hqNm any, found any) any {
	if (xs == nil) {
		return found
	} else {
		a := alHead(xs)
		tg := func() any { if pairp(a) { return xaAirVOpTag(a) }; return nil }()
		if (alEq(tg, alSym("blk-ref")) && alEqual(xaAirVOpArg1(a), hqNm)) {
			ea := xaAirVOpArg2(a)
			if (pairp(ea) &&
				(alTail(ea) == nil) &&
				alEq(xaAirVOpTag(alHead(ea)), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(alHead(ea))) &&
				(!f64p(xaAirVOpArg1(alHead(ea))))) {
				v := xaAirVOpArg1(alHead(ea))
				if (alEq(found, alSym("none")) || (found == v)) {
					return xaR8mlConstEntryInArgs(alTail(xs), hqNm, v)
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alEq(tg, alSym("sw-arm")) {
			return xaR8mlConstEntryInArgs(alCons(nth(2, a), alTail(xs)), hqNm, found)
		} else {
			return xaR8mlConstEntryInArgs(alTail(xs), hqNm, found)
		}
	}
}

// Build blocks for overlapping 8B/4B/2B/1B + 16B SIMD zero-fill; returns `(cons entry-nm new-blks)`.
// For constant `16 <= N <= 2^31-1`, tests `(zk - (N - 16)) u<= 8` first in one branch for the hot `8..16`B tail.
// local
func xaR8mlBuildZeroBlks(tag any, nOp any, dst any, whZqNm any, exitBref any) any {
	p := alCat("mlz", alStr(tag), "_")
	vt := []any{alSym("vec"), "i8", 16}
	it := []any{alSym("imm-type"), vt}
	constN := func() any {
		if (alEq(xaAirVOpTag(nOp), alSym("imm-i")) &&
			numberp(xaAirVOpArg1(nOp)) &&
			(!f64p(xaAirVOpArg1(nOp))) &&
			(xaAirVOpArg1(nOp) >= 16) &&
			(xaAirVOpArg1(nOp) <= 2147483647)) {
			return xaAirVOpArg1(nOp)
		} else {
			return nil
		}
	}()
	bnFast := alCat(p, "f8")
	bnChk := alCat(p, "chk")
	bnRem := alCat(p, "rem")
	bnGe8 := alCat(p, "ge8")
	bn816 := alCat(p, "816")
	bnBig := alCat(p, "big")
	bnVi := alCat(p, "vi")
	bnV16 := alCat(p, "v16")
	bnVtl := alCat(p, "vtl")
	bnLt8 := alCat(p, "lt8")
	bn17 := alCat(p, "17")
	bn47 := alCat(p, "47")
	bn13 := alCat(p, "13")
	bn23 := alCat(p, "23")
	bn1 := alCat(p, "1")
	vZk := alCat(p, "zk")
	vCd := alCat(p, "cd")
	vRm := alCat(p, "rm")
	vG8 := alCat(p, "g8")
	vL16 := alCat(p, "l16")
	vFsub := alCat(p, "fs")
	vFok := alCat(p, "fo")
	vN8 := alCat(p, "n8")
	vOk := alCat(p, "ok")
	vVz := alCat(p, "vz")
	vN16 := alCat(p, "n16")
	vZi := alCat(p, "zi")
	vZi1 := alCat(p, "zi1")
	vCz := alCat(p, "cz")
	vNg := alCat(p, "ng")
	vG4 := alCat(p, "g4")
	vZ32 := alCat(p, "z32")
	vN4 := alCat(p, "n4")
	vG2 := alCat(p, "g2")
	vZ16 := alCat(p, "z16")
	vN2 := alCat(p, "n2")
	vZ8 := alCat(p, "z8")
	fb := []any{alSym("blk-ref"), whZqNm, []any{[]any{alSym("var"), vZk}}}
	jex := xaAirMkTerm("jump", []any{exitBref}, nil, nil)
	bFast := func() any {
		if (constN == nil) {
			return nil
		} else {
			return xaAirMkBlk(
				0,
				bnFast,
				[]any{[]any{vZk, "i64"}},
				xaAirListToVec(
					[]any{
						xaAirMkInst(
							[]any{[]any{vFsub, "i64"}},
							"l.sub",
							[]any{[]any{alSym("var"), vZk}, []any{alSym("imm-i"), alWrap((constN - 16))}},
							nil,
							nil,
							nil,
						),
						xaAirMkInst(
							[]any{[]any{vFok, "b1"}},
							"l.ule",
							[]any{[]any{alSym("var"), vFsub}, []any{alSym("imm-i"), 8}},
							nil,
							nil,
							nil,
						),
					},
				),
				xaAirMkTerm(
					"br",
					[]any{
						[]any{alSym("var"), vFok},
						[]any{alSym("blk-ref"), bn816, nil},
						[]any{alSym("blk-ref"), bnChk, nil},
					},
					nil,
					nil,
				),
				nil,
			)
		}
	}()
	bChk := xaAirMkBlk(
		0,
		bnChk,
		func() any { if (constN == nil) { return []any{[]any{vZk, "i64"}} }; return nil }(),
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vCd, "b1"}},
					"l.ge",
					[]any{[]any{alSym("var"), vZk}, nOp},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{[]any{alSym("var"), vCd}, exitBref, []any{alSym("blk-ref"), bnRem, nil}},
			nil,
			nil,
		),
		func() any { if (constN == nil) { return nil }; return []any{"cold"} }(),
	)
	bRem := xaAirMkBlk(
		0,
		bnRem,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vRm, "i64"}},
					"l.sub",
					[]any{nOp, []any{alSym("var"), vZk}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					[]any{[]any{vG8, "b1"}},
					"l.ge",
					[]any{[]any{alSym("var"), vRm}, []any{alSym("imm-i"), 8}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), vG8},
				[]any{alSym("blk-ref"), bnGe8, nil},
				[]any{alSym("blk-ref"), bnLt8, nil},
			},
			nil,
			nil,
		),
		func() any { if (constN == nil) { return nil }; return []any{"cold"} }(),
	)
	bGe8 := xaAirMkBlk(
		0,
		bnGe8,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vL16, "b1"}},
					"l.ule",
					[]any{[]any{alSym("var"), vRm}, []any{alSym("imm-i"), 16}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), vL16},
				[]any{alSym("blk-ref"), bn816, nil},
				[]any{alSym("blk-ref"), bnBig, nil},
			},
			nil,
			nil,
		),
		func() any { if (constN == nil) { return nil }; return []any{"cold"} }(),
	)
	b816 := xaAirMkBlk(
		0,
		bn816,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), "i64"}, dst, []any{alSym("var"), vZk}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					[]any{[]any{vN8, "i64"}},
					"l.sub",
					[]any{nOp, []any{alSym("imm-i"), 8}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), "i64"}, dst, []any{alSym("var"), vN8}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				),
			},
		),
		jex,
		nil,
	)
	bBig := xaAirMkBlk(
		0,
		bnBig,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vOk, "b1"}},
					"l.ule",
					[]any{[]any{alSym("var"), vRm}, []any{alSym("imm-i"), 2147483631}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{[]any{alSym("var"), vOk}, []any{alSym("blk-ref"), bnVi, nil}, fb},
			nil,
			nil,
		),
		[]any{"cold"},
	)
	bVi := xaAirMkBlk(
		0,
		bnVi,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vVz, vt}},
					"v.broadcast",
					[]any{it, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					[]any{[]any{vN16, "i64"}},
					"l.sub",
					[]any{nOp, []any{alSym("imm-i"), 16}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), bnV16, []any{[]any{alSym("var"), vZk}}}},
			nil,
			nil,
		),
		[]any{"cold"},
	)
	bV16 := xaAirMkBlk(
		0,
		bnV16,
		[]any{[]any{vZi, "i64"}},
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					nil,
					"v.store",
					[]any{it, dst, []any{alSym("var"), vZi}, []any{alSym("var"), vVz}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					[]any{[]any{vZi1, "i64"}},
					"l.add",
					[]any{[]any{alSym("var"), vZi}, []any{alSym("imm-i"), 16}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					[]any{[]any{vCz, "b1"}},
					"l.le",
					[]any{[]any{alSym("var"), vZi1}, []any{alSym("var"), vN16}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), vCz},
				[]any{alSym("blk-ref"), bnV16, []any{[]any{alSym("var"), vZi1}}},
				[]any{alSym("blk-ref"), bnVtl, nil},
			},
			nil,
			nil,
		),
		[]any{"loop-header", "cold"},
	)
	bVtl := xaAirMkBlk(
		0,
		bnVtl,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					nil,
					"v.store",
					[]any{it, dst, []any{alSym("var"), vN16}, []any{alSym("var"), vVz}},
					nil,
					nil,
					nil,
				),
			},
		),
		jex,
		[]any{"cold"},
	)
	bLt8 := xaAirMkBlk(
		0,
		bnLt8,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vNg, "b1"}},
					"l.le",
					[]any{[]any{alSym("var"), vRm}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{[]any{alSym("var"), vNg}, fb, []any{alSym("blk-ref"), bn17, nil}},
			nil,
			nil,
		),
		[]any{"cold"},
	)
	b17 := xaAirMkBlk(
		0,
		bn17,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vG4, "b1"}},
					"l.ge",
					[]any{[]any{alSym("var"), vRm}, []any{alSym("imm-i"), 4}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), vG4},
				[]any{alSym("blk-ref"), bn47, nil},
				[]any{alSym("blk-ref"), bn13, nil},
			},
			nil,
			nil,
		),
		[]any{"cold"},
	)
	b47 := xaAirMkBlk(
		0,
		bn47,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vZ32, "i32"}},
					"l.trunc",
					[]any{[]any{alSym("imm-type"), "i32"}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), "i32"}, dst, []any{alSym("var"), vZk}, []any{alSym("var"), vZ32}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					[]any{[]any{vN4, "i64"}},
					"l.sub",
					[]any{nOp, []any{alSym("imm-i"), 4}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), "i32"}, dst, []any{alSym("var"), vN4}, []any{alSym("var"), vZ32}},
					nil,
					nil,
					nil,
				),
			},
		),
		jex,
		[]any{"cold"},
	)
	b13 := xaAirMkBlk(
		0,
		bn13,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vG2, "b1"}},
					"l.ge",
					[]any{[]any{alSym("var"), vRm}, []any{alSym("imm-i"), 2}},
					nil,
					nil,
					nil,
				),
			},
		),
		xaAirMkTerm(
			"br",
			[]any{
				[]any{alSym("var"), vG2},
				[]any{alSym("blk-ref"), bn23, nil},
				[]any{alSym("blk-ref"), bn1, nil},
			},
			nil,
			nil,
		),
		[]any{"cold"},
	)
	b23 := xaAirMkBlk(
		0,
		bn23,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vZ16, "i16"}},
					"l.trunc",
					[]any{[]any{alSym("imm-type"), "i16"}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), "i16"}, dst, []any{alSym("var"), vZk}, []any{alSym("var"), vZ16}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					[]any{[]any{vN2, "i64"}},
					"l.sub",
					[]any{nOp, []any{alSym("imm-i"), 2}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), "i16"}, dst, []any{alSym("var"), vN2}, []any{alSym("var"), vZ16}},
					nil,
					nil,
					nil,
				),
			},
		),
		jex,
		[]any{"cold"},
	)
	b1_2 := xaAirMkBlk(
		0,
		bn1,
		nil,
		xaAirListToVec(
			[]any{
				xaAirMkInst(
					[]any{[]any{vZ8, "i8"}},
					"l.trunc",
					[]any{[]any{alSym("imm-type"), "i8"}, []any{alSym("imm-i"), 0}},
					nil,
					nil,
					nil,
				),
				xaAirMkInst(
					nil,
					"l.store",
					[]any{[]any{alSym("imm-type"), "i8"}, dst, []any{alSym("var"), vZk}, []any{alSym("var"), vZ8}},
					nil,
					nil,
					nil,
				),
			},
		),
		jex,
		[]any{"cold"},
	)
	tailBlks := []any{bChk, bRem, bGe8, b816, bBig, bVi, bV16, bVtl, bLt8, b17, b47, b13, b23, b1_2}
	if (constN == nil) {
		return alCons(bnChk, tailBlks)
	} else {
		return alCons(bnFast, alCons(bFast, tailBlks))
	}
}

// Scan loop headers `i..nb-1` for matching 8B+1B copy or zero-fill loop pairs and apply one rewrite at a time.
// local
func xaR8mlScanRound(fn any, i int64, tag int64, defM any, pcM any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	bidx := xaAirFnBlkidx(fn)
	if (i >= nb) {
		return nil
	} else {
		hq := alVecRef(blocks, i)
		hqNm := xaAirBlkName(hq)
		qh := func() any { if (alTruthy(xaR8mlLhP(hq)) && (!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(hq), "ml-done"))))) { return xaR8mlMatchQhdr(hq, defM) }; return nil }()
		if (qh == nil) {
			return xaR8mlScanRound(fn, alWrap((i + 1)), tag, defM, pcM)
		} else {
			iv := nth(0, qh)
			nOp := nth(1, qh)
			wbqNm := nth(2, qh)
			hbRef := nth(3, qh)
			stepV := nth(4, qh)
			hbNm := xaAirVOpArg1(hbRef)
			wbqI := alGet(bidx, wbqNm)
			hbI := alGet(bidx, hbNm)
			bh := func() any {
				if ((!(wbqI == nil)) &&
					(!(hbI == nil)) &&
					(xaR8mlPc(pcM, wbqNm) == 1) &&
					(xaR8mlPc(pcM, hbNm) == 2)) {
					return xaR8mlMatchBhdr(alVecRef(blocks, hbI), nOp)
				} else {
					return nil
				}
			}()
			wbbNm := func() any { if (bh == nil) { return nil }; return nth(1, bh) }()
			wbbI := func() any { if (wbbNm == nil) { return nil }; return alGet(bidx, wbbNm) }()
			okSh := ((!(wbbI == nil)) && (xaR8mlPc(pcM, wbbNm) == 1))
			if (!alTruthy(okSh)) {
				return xaR8mlScanRound(fn, alWrap((i + 1)), tag, defM, pcM)
			} else {
				jv := nth(0, bh)
				exRef := nth(2, bh)
				skip := alPut(alPut(alPut(alPut(map[any]any{}, hqNm, true), wbqNm, true), hbNm, true), wbbNm, true)
				exUsesIv := xaR8mlOpsUseP(xaAirVOpArg2(exRef), iv)
				exUsesJv := xaR8mlOpsUseP(xaAirVOpArg2(exRef), jv)
				valtbl := xaAirFnValtbl(fn)
				deadIvs := alAnd(
					(!alTruthy(exUsesIv)),
					func() any {
						return alAnd(
							(!(alTruthy(xaR8mlUsedOutsideP(blocks, 0, nb, skip, iv)))),
							func() any {
								return alAnd(
									(!(alTruthy(xaR8mlUsedOutsideP(blocks, 0, nb, skip, jv)))),
									func() any {
										return alAnd(
											xaR8mlBlkDefsDeadP(
												xaAirBlkInsts(alVecRef(blocks, i)),
												0,
												alLen(xaAirBlkInsts(alVecRef(blocks, i))),
												blocks,
												nb,
												skip,
											),
											func() any {
												return xaR8mlBlkDefsDeadP(
													xaAirBlkInsts(alVecRef(blocks, hbI)),
													0,
													alLen(xaAirBlkInsts(alVecRef(blocks, hbI))),
													blocks,
													nb,
													skip,
												)
											},
										)
									},
								)
							},
						)
					},
				)
				cpExRef := func() any { if alTruthy(exUsesJv) { return xaR8mlSubstExRef(exRef, jv, nOp) }; return exRef }()
				cpQ := func() any { if (alTruthy(deadIvs) && (xaR8mlPc(pcM, hqNm) == 2)) { return xaR8mlMatchCopyBody(alVecRef(blocks, wbqI), hqNm, iv, "i64", 8) }; return nil }()
				cpB := func() any { if (cpQ == nil) { return nil }; return xaR8mlMatchCopyBody(alVecRef(blocks, wbbI), hbNm, jv, "i8", 1) }()
				cpOk := alAnd(
					(!(cpB == nil)),
					func() any {
						return alAnd(
							alEqual(cpQ, cpB),
							func() any {
								return alAnd(
									alEqual(alStr(xaAirVOpType(nth(0, cpQ), valtbl)), "ptr"),
									func() any {
										return alAnd(
											alEqual(alStr(xaAirVOpType(nth(2, cpQ), valtbl)), "ptr"),
											func() any {
												return xaR8mlHasZeroEntryP(blocks, 0, nb, wbqNm, hqNm)
											},
										)
									},
								)
							},
						)
					},
				)
				zrQ := func() any { if (alTruthy(deadIvs) && (!alTruthy(exUsesJv)) && (!alTruthy(cpOk))) { return xaR8mlMatchZeroBody(alVecRef(blocks, wbqI), hqNm, iv, "i64", 8, stepV) }; return nil }()
				zrB := func() any { if (zrQ == nil) { return nil }; return xaR8mlMatchZeroBody(alVecRef(blocks, wbbI), hbNm, jv, "i8", 1, nil) }()
				zrOk := ((!(zrB == nil)) &&
					alEqual(zrQ, zrB) &&
					alEqual(alStr(xaAirVOpType(alHead(zrQ), valtbl)), "ptr"))
				if alTruthy(cpOk) {
					built := xaR8mlBuildCopyBlks(
						tag,
						nOp,
						nth(0, cpQ),
						nth(1, cpQ),
						nth(2, cpQ),
						nth(3, cpQ),
						hqNm,
						cpExRef,
						xaAirFnValtbl(fn),
					)
					b0 := xaR8mlRebindQhdr(xaR8mlMarkDone(blocks, i), i, iv, nth(1, built))
					b1 := xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkCold(b0, i), wbqI), hbI), wbbI)
					b2 := xaR8mlRedirBlks(b1, 0, nb, wbqNm, hqNm, nth(0, built), true, nil)
					return xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(b2, 0, nb, nth(2, built), nil))
				} else if alTruthy(zrOk) {
					ck := xaR8mlConstEntryArg(blocks, 0, nb, wbqNm, hqNm, alSym("none"))
					cn := func() any {
						if ((!(ck == nil)) &&
							alEq(xaAirVOpTag(nOp), alSym("imm-i")) &&
							numberp(xaAirVOpArg1(nOp)) &&
							(!f64p(xaAirVOpArg1(nOp)))) {
							return xaAirVOpArg1(nOp)
						} else {
							return nil
						}
					}()
					built := func() any {
						if ((!(cn == nil)) && (ck >= 0) && (cn > ck) && ((cn - ck) <= 64)) {
							p := alCat("mlz", alStr(tag), "_")
							bn := alCat(p, "cz")
							zb := xaAirMkBlk(
								0,
								bn,
								[]any{[]any{alCat(p, "zk"), "i64"}},
								xaAirListToVec(xaR8mlConstZeroInsts(alHead(zrQ), ck, (cn - ck), p, 0, nil)),
								xaAirMkTerm("jump", []any{exRef}, nil, nil),
								nil,
							)
							return alCons(bn, []any{zb})
						} else {
							return xaR8mlBuildZeroBlks(tag, nOp, alHead(zrQ), hqNm, exRef)
						}
					}()
					b1 := xaR8mlMarkCold(
						xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkCold(xaR8mlMarkDone(blocks, i), i), wbqI), hbI),
						wbbI,
					)
					b2 := xaR8mlRedirBlks(b1, 0, nb, wbqNm, hqNm, alHead(built), nil, nil)
					return xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(b2, 0, nb, alTail(built), nil))
				} else {
					return xaR8mlScanRound(fn, alWrap((i + 1)), tag, defM, pcM)
				}
			}
		}
	}
}

// Replace `(var jv)` with `n-op` in `ex-ref`'s block arguments (sound on the fast SIMD copy path where `n >= 16 > 0`).
// local
func xaR8mlSubstExArgs(args any, jv any, nOp any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		return xaR8mlSubstExArgs(
			alTail(args),
			jv,
			nOp,
			alCons(func() any { if (pairp(a) && alEq(xaAirVOpTag(a), alSym("var")) && alEqual(xaAirVOpArg1(a), jv)) { return nOp }; return a }(), acc),
		)
	}
}

// Rewrite `ex-ref = (blk-ref nm args)` replacing `(var jv)` with `n-op`.
// local
func xaR8mlSubstExRef(exRef any, jv any, nOp any) any {
	return []any{
		alSym("blk-ref"),
		xaAirVOpArg1(exRef),
		xaR8mlSubstExArgs(xaAirVOpArg2(exRef), jv, nOp, nil),
	}
}

// True when the non-backedge incoming edge into `hq-nm` passes constant `(imm-i 0)`.
// local
func xaR8mlHasZeroEntryP(blocks []any, i int64, n int64, skipNm any, hqNm any) any {
	if (i >= n) {
		return nil
	} else {
		blk := alVecRef(blocks, i)
		tm := xaAirBlkTerm(blk)
		if (alEqual(xaAirBlkName(blk), skipNm) || (tm == nil)) {
			return xaR8mlHasZeroEntryP(blocks, alWrap((i + 1)), n, skipNm, hqNm)
		} else if alTruthy(xaR8mlArgsHasZeroRefP(xaAirTermArgs(tm), hqNm)) {
			return true
		} else {
			return xaR8mlHasZeroEntryP(blocks, alWrap((i + 1)), n, skipNm, hqNm)
		}
	}
}

// True when terminator arg list `xs` contains `(blk-ref hq-nm ((imm-i 0)))`.
// local
func xaR8mlArgsHasZeroRefP(xs any, hqNm any) any {
	if (xs == nil) {
		return nil
	} else if (pairp(alHead(xs)) &&
		alEq(xaAirVOpTag(alHead(xs)), alSym("blk-ref")) &&
		alEqual(xaAirVOpArg1(alHead(xs)), hqNm) &&
		alEqual(xaAirVOpArg2(alHead(xs)), []any{[]any{alSym("imm-i"), 0}})) {
		return true
	} else {
		return xaR8mlArgsHasZeroRefP(alTail(xs), hqNm)
	}
}

// Stamp `"ml-done"` on block `idx` so a rewritten loop pair is never matched again.
// local
func xaR8mlMarkDone(blocks []any, idx int64) any {
	b := alVecRef(blocks, idx)
	nb := xaAirMkBlk(
		xaAirBlkId(b),
		xaAirBlkName(b),
		xaAirBlkParams(b),
		xaAirBlkInsts(b),
		xaAirBlkTerm(b),
		alCons("ml-done", xaAirBlkAttrs(b)),
	)
	return vecSet(blocks, idx, nb)
}

// Fuse adjacent constant-size copy (`mlc*_al -> mlc*_vi -> mlz*_cz`) on the same `dst`: when `mlz*_cz` stores
// zero to `[dst+z_off, dst+z_end)` with `z_off >= ddst + C`, extend the disjoint guard to `dst_end - ddst` and
// place the constant zero stores before the final head `[0..15]` `v.load` to hide store-buffer drain latency.
// local
func xaR8mlSchedCopyZero(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	bidx := xaAirFnBlkidx(fn)
	return xaR8mlSczScan(fn, blocks, 0, nb, bidx)
}

// Scan `blocks[i..nb)` for a `mlc*_al` block guarding a constant copy `mlc*_vi` jumping into `mlz*_cz`.
// local
func xaR8mlSczScan(fn any, blocks []any, i int64, nb int64, bidx any) any {
	if (i >= nb) {
		return fn
	} else {
		al := alVecRef(blocks, i)
		an := xaAirBlkName(al)
		tm := xaAirBlkTerm(al)
		if (!((alLen(an) >= 7) &&
			alTruthy(stringEqAt(an, 0, "mlc")) &&
			(!(tm == nil)) &&
			alEqual(alStr(xaAirTermOp(tm)), "br"))) {
			return xaR8mlSczScan(fn, blocks, alWrap((i + 1)), nb, bidx)
		} else {
			targs := xaAirTermArgs(tm)
			viNm := xaAirVOpArg1(nth(2, targs))
			viI := alGet(bidx, viNm)
			vi := func() any { if (viI == nil) { return nil }; return alVecRef(blocks, viI) }()
			vtm := func() any { if (vi == nil) { return nil }; return xaAirBlkTerm(vi) }()
			czNm := func() any { if ((!(vtm == nil)) && alEqual(alStr(xaAirTermOp(vtm)), "jump")) { return xaAirVOpArg1(alHead(xaAirTermArgs(vtm))) }; return nil }()
			czI := func() any { if ((!(czNm == nil)) && (alLen(czNm) >= 7) && alTruthy(stringEqAt(czNm, 0, "mlz"))) { return alGet(bidx, czNm) }; return nil }()
			if ((czI == nil) || (!(alTruthy(xaR8mlSczOkP(al, vi, alVecRef(blocks, czI)))))) {
				return xaR8mlSczScan(fn, blocks, alWrap((i + 1)), nb, bidx)
			} else {
				return xaR8mlSczApply(fn, blocks, i, viI, czI)
			}
		}
	}
}

// Verify `al` is a 5-inst disjoint check, `vi` ends in head `v.load`+`v.store`, and `cz` is pure constant zero stores.
// local
func xaR8mlSczOkP(al any, vi any, cz any) any {
	ais := xaAirBlkInsts(al)
	vis := xaAirBlkInsts(vi)
	zis := xaAirBlkInsts(cz)
	return ((alLen(ais) == 5) &&
		(alLen(vis) >= 4) &&
		(alLen(zis) >= 1) &&
		(alLen(zis) <= 12) &&
		alEqual(alStr(xaAirInstOp(alVecRef(ais, 3))), "l.add") &&
		alEqual(alStr(xaAirInstOp(alVecRef(ais, 4))), "l.ule") &&
		alEqual(alStr(xaAirInstOp(alVecRef(vis, alWrap((alLen(vis) - 2))))), "v.load") &&
		alEqual(alStr(xaAirInstOp(alVecRef(vis, alWrap((alLen(vis) - 1))))), "v.store") &&
		(!(xaAirBlkTerm(cz) == nil)) &&
		alEqual(alStr(xaAirTermOp(xaAirBlkTerm(cz))), "jump") &&
		(!(xaR8mlSczZspan(
			zis,
			0,
			alLen(zis),
			nth(1, xaAirInstArgs(alVecRef(vis, alWrap((alLen(vis) - 1))))),
			2147483647,
			-1,
		) == nil)))
}

// Return `(min-off . max-end)` of constant zero stores in `zis` targeting `dst`, or nil if invalid.
// local
func xaR8mlSczZspan(zis []any, i int64, n int64, dst any, mn int64, mx int64) any {
	if (i >= n) {
		if (mx > 0) {
			return alCons(mn, mx)
		} else {
			return nil
		}
	} else {
		ins := alVecRef(zis, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		if alEqual(op, "l.trunc") {
			return xaR8mlSczZspan(zis, alWrap((i + 1)), n, dst, mn, mx)
		} else if (alEqual(op, "l.store") &&
			alEqual(nth(1, as), dst) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i"))) {
			ty := alStr(xaAirVOpArg1(nth(0, as)))
			w := func() any {
				if alEqual(ty, "i64") {
					return 8
				} else if alEqual(ty, "i32") {
					return 4
				} else if alEqual(ty, "i16") {
					return 2
				} else if alEqual(ty, "i8") {
					return 1
				} else {
					return 0
				}
			}()
			o := xaAirVOpArg1(nth(2, as))
			e := alWrap((o + w))
			if (w == 0) {
				return nil
			} else {
				return xaR8mlSczZspan(
					zis,
					alWrap((i + 1)),
					n,
					dst,
					func() any { if (o < mn) { return o }; return mn }(),
					func() any { if (e > mx) { return e }; return mx }(),
				)
			}
		} else {
			return nil
		}
	}
}

// Extend disjointness span in `al` to cover `z_end` and insert `cz`'s zero stores right before `vi`'s head `v.load`/`v.store`.
// local
func xaR8mlSczApply(fn any, blocks []any, alI int64, viI int64, czI int64) any {
	al := alVecRef(blocks, alI)
	vi := alVecRef(blocks, viI)
	cz := alVecRef(blocks, czI)
	ais := xaAirBlkInsts(al)
	vis := xaAirBlkInsts(vi)
	zis := xaAirBlkInsts(cz)
	nv := alLen(vis)
	nz := alLen(zis)
	stH := alVecRef(vis, alWrap((nv - 1)))
	ldH := alVecRef(vis, alWrap((nv - 2)))
	ddst := xaAirVOpArg1(nth(2, xaAirInstArgs(stH)))
	dsrc := xaAirVOpArg1(nth(2, xaAirInstArgs(ldH)))
	zsp := xaR8mlSczZspan(zis, 0, nz, nth(1, xaAirInstArgs(stH)), 2147483647, -1)
	zmin := alHead(zsp)
	zend := alTail(zsp)
	oldSpan := xaAirVOpArg1(nth(1, xaAirInstArgs(alVecRef(ais, 4))))
	cSrc := alWrap((alShr(oldSpan, 1) + 1))
	cDst := alWrap((zend - ddst))
	newK := alWrap((alWrap((alWrap((ddst - dsrc)) + cDst)) - 1))
	newSpan := alWrap((alWrap((cDst + cSrc)) - 2))
	if (!((zmin >= alWrap((ddst + cSrc))) && (cDst >= cSrc) && (newSpan <= 4096))) {
		return fn
	} else {
		a3 := alVecRef(ais, 3)
		a4 := alVecRef(ais, 4)
		na3 := xaAirMkInst(
			xaAirInstDsts(a3),
			"l.add",
			[]any{nth(0, xaAirInstArgs(a3)), []any{alSym("imm-i"), newK}},
			nil,
			nil,
			nil,
		)
		na4 := xaAirMkInst(
			xaAirInstDsts(a4),
			"l.ule",
			[]any{nth(0, xaAirInstArgs(a4)), []any{alSym("imm-i"), newSpan}},
			nil,
			nil,
			nil,
		)
		nal := xaAirMkBlk(
			xaAirBlkId(al),
			xaAirBlkName(al),
			xaAirBlkParams(al),
			vecSet(vecSet(ais, 3, na3), 4, na4),
			xaAirBlkTerm(al),
			xaAirBlkAttrs(al),
		)
		nvis := xaR8mlSczMergeVi(
			vis,
			0,
			alWrap((nv - 2)),
			zis,
			0,
			nz,
			ldH,
			stH,
			map[any]any{},
			xaAirFnValtbl(fn),
			map[any]any{},
			nil,
		)
		__th_1 := xaAirMkBlk(
			xaAirBlkId(vi),
			xaAirBlkName(vi),
			xaAirBlkParams(vi),
			nvis,
			xaAirBlkTerm(cz),
			xaAirBlkAttrs(vi),
		)
		__th_2 := vecSet(vecSet(blocks, alI, nal), viI, __th_1)
		__th_3 := xaAirOptRebuildFn(fn, __th_2)
		return xaAirOptLFnCore(__th_3)
	}
}

// Allocate a fresh SSA name `(cat pfx (str tag))` absent from `vt` and `taken`; returns `(list nm next-tag taken1)`.
// local
func xaR8FreshVar(pfx string, tag int64, vt any, taken any) any {
	cand := alCat(pfx, alStr(tag))
	if ((mapp(vt) && alHas(vt, cand)) || alHas(taken, cand)) {
		return xaR8FreshVar(pfx, alWrap((tag + 1)), vt, taken)
	} else {
		return []any{cand, alWrap((tag + 1)), alPut(taken, cand, true)}
	}
}

// Pick the smallest `tag >= tag0` whose `mlc<tag>_` and `mlz<tag>_` prefixes are absent from `vt` and `bidx`.
// local
func xaR8mlPickTag(tag int64, vt any, bidx any) int64 {
	s := alStr(tag)
	pc := alCat("mlc", alCat(s, "_"))
	pz := alCat("mlz", alCat(s, "_"))
	if (((!mapp(vt)) || (alTruthy(xaAirOptBwPfxFreeM(vt, pc)) && alTruthy(xaAirOptBwPfxFreeM(vt, pz)))) &&
		((!mapp(bidx)) ||
			(alTruthy(xaAirOptBwPfxFreeM(bidx, pc)) && alTruthy(xaAirOptBwPfxFreeM(bidx, pz))))) {
		return tag
	} else {
		return xaR8mlPickTag(alWrap((tag + 1)), vt, bidx)
	}
}

// Splice `vis[0..nv2)`, then freshly-named copy of `zis[0..nz)`, then `ld-h`, `st-h` into one instruction vector.
// local
func xaR8mlSczMergeVi(vis []any, i int64, nv2 int64, zis []any, j int64, nz int64, ldH any, stH any, rmap any, vt any, taken any, acc any) any {
	if (i < nv2) {
		return xaR8mlSczMergeVi(
			vis,
			alWrap((i + 1)),
			nv2,
			zis,
			j,
			nz,
			ldH,
			stH,
			rmap,
			vt,
			taken,
			alCons(alVecRef(vis, i), acc),
		)
	} else if (j < nz) {
		zi := xaAirOptSubstInst(alVecRef(zis, j), rmap)
		ds := xaAirInstDsts(zi)
		if (pairp(ds) && (alTail(ds) == nil)) {
			old := xaAirVDstName(alHead(ds))
			fr := xaR8FreshVar(alCat("scz_", alCat(old, "_")), 0, vt, taken)
			nw := nth(0, fr)
			nzi := xaAirMkInst(
				[]any{[]any{nw, xaAirVParamType(alHead(ds))}},
				xaAirInstOp(zi),
				xaAirInstArgs(zi),
				xaAirInstFacts(zi),
				xaAirInstSrc(zi),
				xaAirInstAttrs(zi),
			)
			return xaR8mlSczMergeVi(
				vis,
				i,
				nv2,
				zis,
				alWrap((j + 1)),
				nz,
				ldH,
				stH,
				alPut(rmap, old, []any{alSym("var"), nw}),
				vt,
				nth(2, fr),
				alCons(nzi, acc),
			)
		} else {
			return xaR8mlSczMergeVi(
				vis,
				i,
				nv2,
				zis,
				alWrap((j + 1)),
				nz,
				ldH,
				stH,
				rmap,
				vt,
				taken,
				alCons(zi, acc),
			)
		}
	} else {
		return xaAirListToVec(reverse(alCons(stH, alCons(ldH, acc))))
	}
}

// Iterate `xa-r8ml-scan-round` up to `rem` times (scheduling copy+zero before `fn-core` merges block names).
// local
func xaR8mlRounds(fn any, tag int64, rem int64, chg any) any {
	if (rem <= 0) {
		if alTruthy(chg) {
			return xaAirOptLFnCore(xaAirOptDceFn(xaR8mlSchedCopyZero(fn)))
		} else {
			return fn
		}
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		sc := xaR8mlScanBlks(blocks, 0, nb, map[any]any{}, map[any]any{})
		tag1 := xaR8mlPickTag(tag, xaAirFnValtbl(fn), xaAirFnBlkidx(fn))
		nf := xaR8mlScanRound(fn, 0, tag1, alHead(sc), alTail(sc))
		if (nf == nil) {
			if alTruthy(chg) {
				return xaAirOptLFnCore(xaAirOptDceFn(xaR8mlSchedCopyZero(fn)))
			} else {
				return fn
			}
		} else {
			return xaR8mlRounds(nf, alWrap((tag1 + 1)), alWrap((rem - 1)), true)
		}
	}
}

// True when no instruction result in `insts[i..n)` is referenced outside `skip` blocks.
// local
func xaR8mlBlkDefsDeadP(insts []any, i int64, n int64, blocks []any, nb int64, skip any) any {
	if (i >= n) {
		return true
	} else {
		ds := xaAirInstDsts(alVecRef(insts, i))
		if (pairp(ds) && alTruthy(xaR8mlUsedOutsideP(blocks, 0, nb, skip, xaAirVDstName(alHead(ds))))) {
			return nil
		} else {
			return xaR8mlBlkDefsDeadP(insts, alWrap((i + 1)), n, blocks, nb, skip)
		}
	}
}

// Count existing `mlc`/`mlz`-prefixed blocks in `blocks[i..nb)` so re-entering memloop always allocates fresh block names.
// local
func xaR8mlCountMlBlks(blocks []any, i int64, nb int64, acc int64) any {
	if (i >= nb) {
		return acc
	} else {
		bn := xaAirBlkName(alVecRef(blocks, i))
		return xaR8mlCountMlBlks(
			blocks,
			alWrap((i + 1)),
			nb,
			func() any {
				if (stringp(bn) &&
					(alLen(bn) >= 3) &&
					(alTruthy(stringEqAt(bn, 0, "mlc")) || alTruthy(stringEqAt(bn, 0, "mlz")))) {
					return alWrap((acc + 1))
				} else {
					return acc
				}
			}(),
		)
	}
}

// General-purpose AIR-L pass accelerating canonical 8B+1B copy and zero-fill loop pairs via 16B SIMD + overlapping tails.
func xaAirOptR8MemloopFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	attrs := xaAirFnAttrs(fn)
	if ((nb < 4) ||
		(xaAirFnBlkidx(fn) == nil) ||
		(!(alTruthy(xaAirVHasAttrP(attrs, "noguard")))) ||
		alTruthy(xaAirVHasAttrP(attrs, "isr")) ||
		alTruthy(xaAirVHasAttrP(attrs, "tgt-wasm")) ||
		alTruthy(xaAirVHasAttrP(attrs, "no-loop-vec")) ||
		alTruthy(xaAirVHasAttrP(attrs, "opt-size")) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb)) ||
		(xaR8mlCountLh(blocks, 0, nb, 0) < 2)) {
		return fn
	} else {
		return xaR8mlRounds(fn, xaR8mlCountMlBlks(blocks, 0, nb, 0), 4, nil)
	}
}

// Fold intra-block `(l.load T base (l.add idx K))` and `(l.load T (l.ptr.add base idx) K)` (and matching `l.store`)
// into single-instruction indexed `l.loadx` / `l.storex` (scale 1, disp K) for clean `ptr` accesses.
// local
func xaR8imInsts(insts []any, i int64, n int64, addM any, paddM any, valtbl any, acc any, chg any) any {
	if (i >= n) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(), chg)
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		at := xaAirInstAttrs(ins)
		d0 := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return xaAirVDstName(alHead(ds)) }; return nil }()
		if ((!(d0 == nil)) && (at == nil) && alEqual(op, "l.add") && pairp(as) && pairp(alTail(as))) {
			a0 := nth(0, as)
			a1 := nth(1, as)
			if (alEq(xaAirVOpTag(a0), alSym("var")) &&
				alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
				(xaAirVOpArg1(a1) >= 0) &&
				(xaAirVOpArg1(a1) <= 2147483647)) {
				return xaR8imInsts(
					insts,
					alWrap((i + 1)),
					n,
					alPut(addM, d0, alCons(a0, xaAirVOpArg1(a1))),
					paddM,
					valtbl,
					alCons(ins, acc),
					chg,
				)
			} else if (alEq(xaAirVOpTag(a1), alSym("var")) &&
				alEq(xaAirVOpTag(a0), alSym("imm-i")) &&
				(xaAirVOpArg1(a0) >= 0) &&
				(xaAirVOpArg1(a0) <= 2147483647)) {
				return xaR8imInsts(
					insts,
					alWrap((i + 1)),
					n,
					alPut(addM, d0, alCons(a1, xaAirVOpArg1(a0))),
					paddM,
					valtbl,
					alCons(ins, acc),
					chg,
				)
			} else {
				return xaR8imInsts(insts, alWrap((i + 1)), n, addM, paddM, valtbl, alCons(ins, acc), chg)
			}
		} else if ((!(d0 == nil)) &&
			(at == nil) &&
			alEqual(op, "l.ptr.add") &&
			pairp(as) &&
			pairp(alTail(as)) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("var")) &&
			(alEq(xaAirVOpTag(nth(1, as)), alSym("var")) ||
				(alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
					(xaAirVOpArg1(nth(1, as)) >= 0) &&
					(xaAirVOpArg1(nth(1, as)) <= 65536)))) {
			return xaR8imInsts(
				insts,
				alWrap((i + 1)),
				n,
				addM,
				alPut(paddM, d0, alCons(nth(0, as), nth(1, as))),
				valtbl,
				alCons(ins, acc),
				chg,
			)
		} else if ((at == nil) &&
			alEqual(op, "v.load") &&
			(xaListLen(as) == 3) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
			alHas(paddM, xaAirVOpArg1(nth(1, as))) &&
			alEq(xaAirVOpTag(alTail(alGet(paddM, xaAirVOpArg1(nth(1, as))))), alSym("imm-i"))) {
			pr := alGet(paddM, xaAirVOpArg1(nth(1, as)))
			c := (xaAirVOpArg1(alTail(pr)) + xaAirVOpArg1(nth(2, as)))
			rw := func() any {
				if ((c >= 0) && (c <= 2147483647)) {
					return xaAirMkInst(
						ds,
						"v.load",
						[]any{nth(0, as), alHead(pr), []any{alSym("imm-i"), c}},
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						nil,
					)
				} else {
					return nil
				}
			}()
			return xaR8imInsts(
				insts,
				alWrap((i + 1)),
				n,
				addM,
				paddM,
				valtbl,
				alCons(func() any { if (rw == nil) { return ins }; return rw }(), acc),
				alOr(chg, func() any { return (!(rw == nil)) }),
			)
		} else if ((at == nil) &&
			alEqual(op, "v.store") &&
			(xaListLen(as) == 4) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, as)), alSym("imm-i")) &&
			alHas(paddM, xaAirVOpArg1(nth(1, as))) &&
			alEq(xaAirVOpTag(alTail(alGet(paddM, xaAirVOpArg1(nth(1, as))))), alSym("imm-i"))) {
			pr := alGet(paddM, xaAirVOpArg1(nth(1, as)))
			c := (xaAirVOpArg1(alTail(pr)) + xaAirVOpArg1(nth(2, as)))
			rw := func() any {
				if ((c >= 0) && (c <= 2147483647)) {
					return xaAirMkInst(
						nil,
						"v.store",
						[]any{nth(0, as), alHead(pr), []any{alSym("imm-i"), c}, nth(3, as)},
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						nil,
					)
				} else {
					return nil
				}
			}()
			return xaR8imInsts(
				insts,
				alWrap((i + 1)),
				n,
				addM,
				paddM,
				valtbl,
				alCons(func() any { if (rw == nil) { return ins }; return rw }(), acc),
				alOr(chg, func() any { return (!(rw == nil)) }),
			)
		} else if ((at == nil) &&
			alEqual(op, "l.load") &&
			(xaListLen(as) == 3) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEqual(alStr(xaAirVOpType(nth(1, as), valtbl)), "ptr")) {
			bp := nth(1, as)
			of := nth(2, as)
			rw := func() any {
				if (alEq(xaAirVOpTag(of), alSym("var")) && alHas(addM, xaAirVOpArg1(of))) {
					pr := alGet(addM, xaAirVOpArg1(of))
					return xaAirMkInst(
						ds,
						"l.loadx",
						[]any{nth(0, as), bp, alHead(pr), []any{alSym("imm-i"), 1}, []any{alSym("imm-i"), alTail(pr)}},
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						nil,
					)
				} else if (alEq(xaAirVOpTag(of), alSym("imm-i")) &&
					(xaAirVOpArg1(of) >= 0) &&
					(xaAirVOpArg1(of) <= 2147483647) &&
					alHas(paddM, xaAirVOpArg1(bp)) &&
					alEq(xaAirVOpTag(alTail(alGet(paddM, xaAirVOpArg1(bp)))), alSym("var"))) {
					pr := alGet(paddM, xaAirVOpArg1(bp))
					return xaAirMkInst(
						ds,
						"l.loadx",
						[]any{nth(0, as), alHead(pr), alTail(pr), []any{alSym("imm-i"), 1}, of},
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						nil,
					)
				} else {
					return nil
				}
			}()
			return xaR8imInsts(
				insts,
				alWrap((i + 1)),
				n,
				addM,
				paddM,
				valtbl,
				alCons(func() any { if (rw == nil) { return ins }; return rw }(), acc),
				alOr(chg, func() any { return (!(rw == nil)) }),
			)
		} else if ((at == nil) &&
			alEqual(op, "l.store") &&
			(xaListLen(as) == 4) &&
			alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
			(!(alEqual(alStr(xaAirVOpArg1(nth(0, as))), "i16"))) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
			alEqual(alStr(xaAirVOpType(nth(1, as), valtbl)), "ptr")) {
			bp := nth(1, as)
			of := nth(2, as)
			val := nth(3, as)
			rw := func() any {
				if (alEq(xaAirVOpTag(of), alSym("var")) && alHas(addM, xaAirVOpArg1(of))) {
					pr := alGet(addM, xaAirVOpArg1(of))
					return xaAirMkInst(
						nil,
						"l.storex",
						[]any{
							nth(0, as),
							bp,
							alHead(pr),
							[]any{alSym("imm-i"), 1},
							[]any{alSym("imm-i"), alTail(pr)},
							val,
						},
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						nil,
					)
				} else if (alEq(xaAirVOpTag(of), alSym("imm-i")) &&
					(xaAirVOpArg1(of) >= 0) &&
					(xaAirVOpArg1(of) <= 2147483647) &&
					alHas(paddM, xaAirVOpArg1(bp)) &&
					alEq(xaAirVOpTag(alTail(alGet(paddM, xaAirVOpArg1(bp)))), alSym("var"))) {
					pr := alGet(paddM, xaAirVOpArg1(bp))
					return xaAirMkInst(
						nil,
						"l.storex",
						[]any{nth(0, as), alHead(pr), alTail(pr), []any{alSym("imm-i"), 1}, of, val},
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						nil,
					)
				} else {
					return nil
				}
			}()
			return xaR8imInsts(
				insts,
				alWrap((i + 1)),
				n,
				addM,
				paddM,
				valtbl,
				alCons(func() any { if (rw == nil) { return ins }; return rw }(), acc),
				alOr(chg, func() any { return (!(rw == nil)) }),
			)
		} else {
			return xaR8imInsts(insts, alWrap((i + 1)), n, addM, paddM, valtbl, alCons(ins, acc), chg)
		}
	}
}

// Fold intra-block `l.load`/`l.store` with `(l.add idx K)` or `(l.ptr.add base idx)` across all blocks of `fn`.
// local
func xaR8imBlks(blocks []any, b int64, nb int64, valtbl any, acc any, chg any) any {
	if (b >= nb) {
		return alCons(func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return blocks }(), chg)
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		r := xaR8imInsts(iv, 0, alLen(iv), map[any]any{}, map[any]any{}, valtbl, nil, nil)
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
		return xaR8imBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			valtbl,
			alCons(nblk, acc),
			alOr(chg, func() any { return alTail(r) }),
		)
	}
}

// General-purpose pass folding intra-block `ptr` base+index+disp `l.load`/`l.store` into `l.loadx`/`l.storex`.
func xaAirOptR8FoldIdxMemFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	attrs := xaAirFnAttrs(fn)
	if ((nb == 0) ||
		(!(alTruthy(xaAirVHasAttrP(attrs, "noguard")))) ||
		alTruthy(xaAirVHasAttrP(attrs, "tgt-wasm"))) {
		return fn
	} else {
		r := xaR8imBlks(blocks, 0, nb, xaAirFnValtbl(fn), nil, nil)
		if alTruthy(alTail(r)) {
			return xaAirOptDceFn(xaAirOptRebuildFn(fn, alHead(r)))
		} else {
			return fn
		}
	}
}

// True when terminator arg list `xs` contains a `blk-ref` (or `sw-arm` target) targeting `tgt-nm`.
// local
func xaR8cpArgsTargetP(xs any, tgtNm any) any {
	if (xs == nil) {
		return nil
	} else {
		a := alHead(xs)
		tg := func() any { if pairp(a) { return xaAirVOpTag(a) }; return nil }()
		if (alEq(tg, alSym("blk-ref")) && alEqual(xaAirVOpArg1(a), tgtNm)) {
			return true
		} else if alEq(tg, alSym("sw-arm")) {
			return xaR8cpArgsTargetP(alCons(nth(2, a), alTail(xs)), tgtNm)
		} else {
			return xaR8cpArgsTargetP(alTail(xs), tgtNm)
		}
	}
}

// True when any block in `blks[i..nb)` has a terminator branching back to entry block `entry-nm`.
// local
func xaR8cpEntryHasPredP(blks []any, i int64, nb int64, entryNm any) any {
	if (i >= nb) {
		return nil
	} else {
		tm := xaAirBlkTerm(alVecRef(blks, i))
		if ((!(tm == nil)) && alTruthy(xaR8cpArgsTargetP(xaAirTermArgs(tm), entryNm))) {
			return true
		} else {
			return xaR8cpEntryHasPredP(blks, alWrap((i + 1)), nb, entryNm)
		}
	}
}

// True when `fn` is an eligible non-recursive loopy `noguard no-tc` leaf for constant-argument specialization.
// local
func xaR8cpCalleeOkP(fn any) any {
	at := xaAirFnAttrs(fn)
	nm := alStr(xaAirFnName(fn))
	blks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blks) { return alLen(blks) }; return 0 }()
	return alAnd(
		(nb >= 4),
		func() any {
			return alAnd(
				(nb <= 80),
				func() any {
					return alAnd(
						(xaR8mlCountLh(blks, 0, nb, 0) > 0),
						func() any {
							return alAnd(
								(!(alTruthy(xaR8cpEntryHasPredP(blks, 0, nb, xaAirBlkName(alVecRef(blks, 0)))))),
								func() any {
									return alAnd(
										(!(alTruthy(xaBeX64FnHasVolP(blks, 0, nb)))),
										func() any {
											return alAnd(
												xaAirVHasAttrP(at, "noguard"),
												func() any {
													return alAnd(
														xaAirVHasAttrP(at, "no-tc"),
														func() any {
															return ((!(alTruthy(xaAirVHasAttrP(at, "isr")))) &&
																(!(alTruthy(xaAirVHasAttrP(at, "entry")))) &&
																(!(alTruthy(xaAirVHasAttrP(at, "ffi-export")))) &&
																(!(alTruthy(xaAirVHasAttrP(at, "opt-size")))) &&
																(!((alLen(nm) >= 3) && alTruthy(stringEqAt(nm, 0, "rt_")))) &&
																(!(alTruthy(xaAirOptHasHandlerP(blks, 0, nb)))))
														},
													)
												},
											)
										},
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

// Build a map of parameter name -> param index for `i64` parameters of `fn`.
// local
func xaR8cpParamIdx(ps any, k int64, m any) any {
	if (ps == nil) {
		return m
	} else {
		p := alHead(ps)
		return xaR8cpParamIdx(
			alTail(ps),
			alWrap((k + 1)),
			func() any { if alEqual(alStr(xaAirVParamType(p)), "i64") { return alPut(m, xaAirVParamName(p), k) }; return m }(),
		)
	}
}

// True when `i64` param `pnm` is directly used by any comparison (`l.eq`..`l.uge`) or `l.add`/`l.sub` in `fn`.
// local
func xaR8cpUsedInCmpInsts(insts []any, i int64, n int64, pnm any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		if ((alTruthy(xaAirOptLCmpOpP(op)) || alEqual(op, "l.add") || alEqual(op, "l.sub")) &&
			alTruthy(xaR8mlOpsUseP(xaAirInstArgs(ins), pnm))) {
			return true
		} else {
			return xaR8cpUsedInCmpInsts(insts, alWrap((i + 1)), n, pnm)
		}
	}
}

// Block walk for `xa-r8cp-used-in-cmp-insts`.
// local
func xaR8cpUsedInCmpBlks(blocks []any, b int64, nb int64, pnm any) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		iv := xaAirBlkInsts(alVecRef(blocks, b))
		return xaR8cpUsedInCmpInsts(iv, 0, alLen(iv), pnm)
	}()) {
		return true
	} else {
		return xaR8cpUsedInCmpBlks(blocks, alWrap((b + 1)), nb, pnm)
	}
}

// Collect `((param-idx . const-val) ...)` for constant `imm-i` args in `args` matching interesting `i64` params of `callee`.
// local
func xaR8cpMatchArgs(args any, ps any, k int64, cblks any, cnb any, acc any) any {
	if ((args == nil) || (ps == nil)) {
		return reverse(acc)
	} else {
		a := alHead(args)
		p := alHead(ps)
		hit := alAnd(
			alEqual(alStr(xaAirVParamType(p)), "i64"),
			func() any {
				return alAnd(
					alEq(xaAirVOpTag(a), alSym("imm-i")),
					func() any {
						return alAnd(
							numberp(xaAirVOpArg1(a)),
							func() any {
								return alAnd(
									(!f64p(xaAirVOpArg1(a))),
									func() any {
										return xaR8cpUsedInCmpBlks(cblks, 0, cnb, xaAirVParamName(p))
									},
								)
							},
						)
					},
				)
			},
		)
		return xaR8cpMatchArgs(
			alTail(args),
			alTail(ps),
			alWrap((k + 1)),
			cblks,
			cnb,
			func() any { if alTruthy(hit) { return alCons(alCons(k, xaAirVOpArg1(a)), acc) }; return acc }(),
		)
	}
}

// Build a unique string key `"callee|k1=v1|..."` for deduplicating specialized clones.
// local
func xaR8cpKey(cnm any, pairs any, acc any) any {
	if (pairs == nil) {
		return alCat(cnm, acc)
	} else {
		return xaR8cpKey(
			cnm,
			alTail(pairs),
			alCat(acc, alCat("|", alCat(alStr(alHead(alHead(pairs))), alCat("=", alStr(alTail(alHead(pairs))))))),
		)
	}
}

// Build substitution map `{param-name -> (imm-i val)}` from `pairs` and `fn`'s entry block params.
// local
func xaR8cpSubstMap(ps any, k int64, pairs any, m any) any {
	if ((ps == nil) || (pairs == nil)) {
		return m
	} else if (k == alHead(alHead(pairs))) {
		return xaR8cpSubstMap(
			alTail(ps),
			alWrap((k + 1)),
			alTail(pairs),
			alPut(m, xaAirVParamName(alHead(ps)), []any{alSym("imm-i"), alTail(alHead(pairs))}),
		)
	} else {
		return xaR8cpSubstMap(alTail(ps), alWrap((k + 1)), pairs, m)
	}
}

// Substitute constant parameters across all instructions and terminators of `blocks[b..nb)`.
// local
func xaR8cpSubstBlks(blocks []any, b int64, nb int64, sm any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		niv := xaR8cpSubstInsts(iv, 0, alLen(iv), sm, nil)
		tm := xaAirBlkTerm(blk)
		ntm := func() any { if (tm == nil) { return nil }; return xaAirOptSubstTerm(tm, sm) }()
		return xaR8cpSubstBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			sm,
			alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				niv,
				ntm,
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Substitute constant parameters across `insts[i..n)`.
// local
func xaR8cpSubstInsts(insts []any, i int64, n int64, sm any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaR8cpSubstInsts(
			insts,
			alWrap((i + 1)),
			n,
			sm,
			alCons(xaAirOptSubstInst(alVecRef(insts, i), sm), acc),
		)
	}
}

// Specialize `callee` (pre-memloop IR) into fresh clone `clone-nm` with `pairs` substituted and run `xa-air-opt-l-fn-pre`.
// local
func xaR8cpMakeClone(callee any, cloneNm any, pairs any) any {
	blks := xaAirFnBlocks(callee)
	nb := alLen(blks)
	sm := xaR8cpSubstMap(xaAirBlkParams(alVecRef(blks, 0)), 0, pairs, map[any]any{})
	nblks := xaR8cpSubstBlks(blks, 0, nb, sm, nil)
	f0 := xaAirMkFn(
		cloneNm,
		xaAirFnParams(callee),
		xaAirFnRets(callee),
		xaAirFnEffects(callee),
		xaAirFnCaps(callee),
		nblks,
		nil,
		nil,
		nil,
		xaAirFnAttrs(callee),
	)
	return xaAirOptLFnPre(xaAirOptRebuildFn(f0, nblks))
}

// Pick a fresh `xfn_<cnm>__cp<cid>` clone name that does not collide with any existing function or label in `all-names`.
// local
func xaR8cpFreshName(cnm any, cid int64, allNames any) any {
	cand := alCat("xfn_", alCat(cnm, alCat("__cp", alStr(cid))))
	if ((!(alHas(allNames, cand))) && (!(alHas(allNames, alSub(cand, 4, alLen(cand)))))) {
		return alCons(cand, alWrap((cid + 1)))
	} else {
		return xaR8cpFreshName(cnm, alWrap((cid + 1)), allNames)
	}
}

// Rewrite eligible constant-arg `call.rt` sites in `insts[i..n)` of caller `caller-nm`, adding clones to state `st = (vec clones-rev key-map cid)`.
// local
func xaR8cpRwInsts(insts []any, i int64, n int64, callerNm any, fnMap any, allNames any, st any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			st,
			chg,
		}
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		as := xaAirInstArgs(ins)
		cid := alAt(st, 2)
		cnm := func() any { if (alEqual(op, "call.rt") && pairp(as) && alEq(xaAirVOpTag(alHead(as)), alSym("imm-sym"))) { return alStr(xaAirVOpArg1(alHead(as))) }; return nil }()
		callee := func() any { if ((!(cnm == nil)) && (!(alEqual(cnm, callerNm))) && (cid < 8) && alHas(fnMap, cnm)) { return alGet(fnMap, cnm) }; return nil }()
		pairs := func() any {
			if (callee == nil) {
				return nil
			} else {
				cblks := xaAirFnBlocks(callee)
				return xaR8cpMatchArgs(alTail(as), xaAirFnParams(callee), 0, cblks, alLen(cblks), nil)
			}
		}()
		if (pairs == nil) {
			return xaR8cpRwInsts(insts, alWrap((i + 1)), n, callerNm, fnMap, allNames, st, alCons(ins, acc), chg)
		} else {
			key := xaR8cpKey(cnm, pairs, "")
			km := alAt(st, 1)
			existing := func() any { if alHas(km, key) { return alGet(km, key) }; return nil }()
			fr := func() any { if (!(existing == nil)) { return alCons(existing, cid) }; return xaR8cpFreshName(cnm, cid, allNames) }()
			clNm := alHead(fr)
			st1 := func() any {
				if (!(existing == nil)) {
					return st
				} else {
					clFn := xaR8cpMakeClone(callee, clNm, pairs)
					return []any{alCons(clFn, alAt(st, 0)), alPut(km, key, clNm), alTail(fr)}
				}
			}()
			nins := xaAirMkInst(
				xaAirInstDsts(ins),
				"call.rt",
				alCons([]any{alSym("imm-sym"), clNm}, alTail(as)),
				xaAirInstFacts(ins),
				xaAirInstSrc(ins),
				xaAirInstAttrs(ins),
			)
			return xaR8cpRwInsts(
				insts,
				alWrap((i + 1)),
				n,
				callerNm,
				fnMap,
				allNames,
				st1,
				alCons(nins, acc),
				true,
			)
		}
	}
}

// Rewrite eligible constant-arg `call.rt` sites across all blocks of caller `fn`.
// local
func xaR8cpRwBlks(blocks []any, b int64, nb int64, callerNm any, fnMap any, allNames any, st any, acc any, chg any) any {
	if (b >= nb) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return blocks }(),
			st,
			chg,
		}
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		r := xaR8cpRwInsts(iv, 0, alLen(iv), callerNm, fnMap, allNames, st, nil, nil)
		nblk := func() any {
			if alTruthy(nth(2, r)) {
				return xaAirMkBlk(
					xaAirBlkId(blk),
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
		return xaR8cpRwBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			callerNm,
			fnMap,
			allNames,
			nth(1, r),
			alCons(nblk, acc),
			alOr(chg, func() any { return nth(2, r) }),
		)
	}
}

// Index eligible `noguard no-tc` callees (`name -> fn`) without allocating `all-names` when no callee qualifies.
// local
func xaR8cpIndexCallees(fns any, m any) any {
	if (fns == nil) {
		return m
	} else {
		f := alHead(fns)
		return xaR8cpIndexCallees(
			alTail(fns),
			func() any { if alTruthy(xaR8cpCalleeOkP(f)) { return alPut(m, alStr(xaAirFnName(f)), f) }; return m }(),
		)
	}
}

// Collect all function names in `fns` into set `m` (only invoked when at least one callee qualifies for cloning).
// local
func xaR8cpAllNames(fns any, m any) any {
	if (fns == nil) {
		return m
	} else {
		return xaR8cpAllNames(alTail(fns), alPut(m, alStr(xaAirFnName(alHead(fns))), true))
	}
}

// Pre-index eligible `noguard no-tc` callees before per-function pre-loop so unoptimized `fns0` is not retained.
func xaAirOptR8ConstpropIndex(origFns any) any {
	fnMap := xaR8cpIndexCallees(origFns, map[any]any{})
	if (alLen(fnMap) == 0) {
		return nil
	} else {
		return alCons(fnMap, xaR8cpAllNames(origFns, map[any]any{}))
	}
}

// Walk all module functions rewriting constant-arg `call.rt` sites to specialized clones (emitting clones first for IPRA).
// local
func xaR8cpWalkFns(fns any, fnMap any, allNames any, st any, acc any) any {
	if (fns == nil) {
		return xaAppendFast(reverse(alAt(st, 0)), reverse(acc))
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		nb := func() any { if vecp(blks) { return alLen(blks) }; return 0 }()
		at := xaAirFnAttrs(fn)
		if ((nb == 0) || (!(alTruthy(xaAirVHasAttrP(at, "no-tc"))))) {
			return xaR8cpWalkFns(alTail(fns), fnMap, allNames, st, alCons(fn, acc))
		} else {
			r := xaR8cpRwBlks(blks, 0, nb, alStr(xaAirFnName(fn)), fnMap, allNames, st, nil, nil)
			nfn := func() any { if alTruthy(nth(2, r)) { return xaAirOptRebuildFn(fn, nth(0, r)) }; return fn }()
			return xaR8cpWalkFns(alTail(fns), fnMap, allNames, nth(1, r), alCons(nfn, acc))
		}
	}
}

// Module-level intra-module constant-argument cloning pass for `noguard no-tc` leaves (matching `-fipa-cp-clone`).
// Takes pre-indexed `(cons fn-map all-names)` (or nil) from `xa-air-opt-r8-constprop-index` to avoid retaining `orig-fns`.
func xaAirOptR8ConstpropMod(fns any, cpIdx any) any {
	if (cpIdx == nil) {
		return fns
	} else {
		return xaR8cpWalkFns(fns, alHead(cpIdx), alTail(cpIdx), []any{nil, map[any]any{}, 0}, nil)
	}
}

// Collect all block indices `b` where variable `vn` is referenced in `blocks[i..nb)` (stopping once `> 2`).
// local
func xaR8seUseBlks(blocks []any, i int64, nb int64, vn any, acc any) any {
	if (i >= nb) {
		return acc
	} else if (xaListLen(acc) > 2) {
		return acc
	} else {
		blk := alVecRef(blocks, i)
		iv := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		hit := alOr(
			xaR8mlInstsUseP(iv, 0, alLen(iv), vn),
			func() any {
				return alAnd((!(tm == nil)), func() any { return xaR8mlOpsUseP(xaAirTermArgs(tm), vn) })
			},
		)
		return xaR8seUseBlks(
			blocks,
			alWrap((i + 1)),
			nb,
			vn,
			func() any { if alTruthy(hit) { return alCons(i, acc) }; return acc }(),
		)
	}
}

// Count total instruction+terminator occurrences of `vn` in `wl` (including `blk-ref` and `sw-arm` args).
// local
func xaR8seCntOps(wl any, vn any, c int64) any {
	if (wl == nil) {
		return c
	} else {
		a := alHead(wl)
		r := alTail(wl)
		tg := func() any { if pairp(a) { return xaAirVOpTag(a) }; return nil }()
		if (alEq(tg, alSym("var")) && alEqual(xaAirVOpArg1(a), vn)) {
			return xaR8seCntOps(r, vn, alWrap((c + 1)))
		} else if alEq(tg, alSym("blk-ref")) {
			return xaR8seCntOps(xaAppendFast(xaAirVOpArg2(a), r), vn, c)
		} else if alEq(tg, alSym("sw-arm")) {
			return xaR8seCntOps(alCons(nth(2, a), r), vn, c)
		} else {
			return xaR8seCntOps(r, vn, c)
		}
	}
}

// Count uses of `vn` across `blocks[i..nb)`.
// local
func xaR8seUses(blocks []any, i int64, nb int64, vn any, c int64) any {
	if ((i >= nb) || (c > 2)) {
		return c
	} else {
		blk := alVecRef(blocks, i)
		iv := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		c1 := xaR8seUsesInsts(iv, 0, alLen(iv), vn, c)
		c2 := func() any { if (tm == nil) { return c1 }; return xaR8seCntOps(xaAirTermArgs(tm), vn, c1) }()
		return xaR8seUses(blocks, alWrap((i + 1)), nb, vn, c2)
	}
}

// Count uses of `vn` in `insts[i..n)`.
// local
func xaR8seUsesInsts(insts []any, i int64, n int64, vn any, c int64) any {
	if (i >= n) {
		return c
	} else {
		return xaR8seUsesInsts(
			insts,
			alWrap((i + 1)),
			n,
			vn,
			xaR8seCntOps(xaAirInstArgs(alVecRef(insts, i)), vn, c),
		)
	}
}

// Prepend freshly-renamed copies of `(i-shr i-and)` into exclusive single-pred child `ub`, rewrite uses, and mark `cold`.
// Returns `(list blocks1 next-tag taken1)` with SSA names proven absent from `vt` and `taken`.
// local
func xaR8seSpliceInto(blocks []any, ub int64, iShr any, iAnd any, shrNm any, andNm any, tag int64, vt any, taken any) any {
	blk := alVecRef(blocks, ub)
	iv := xaAirBlkInsts(blk)
	tm := xaAirBlkTerm(blk)
	fs := xaR8FreshVar(alCat(shrNm, "_sk"), tag, vt, taken)
	ns := nth(0, fs)
	fa := xaR8FreshVar(alCat(andNm, "_sk"), tag, vt, nth(2, fs))
	na := nth(0, fa)
	nt := func() any { if (nth(1, fs) > nth(1, fa)) { return nth(1, fs) }; return nth(1, fa) }()
	i1 := xaAirMkInst([]any{[]any{ns, "i64"}}, "l.shr", xaAirInstArgs(iShr), nil, nil, nil)
	i2 := xaAirMkInst(
		[]any{[]any{na, "i64"}},
		"l.and",
		[]any{[]any{alSym("var"), ns}, nth(1, xaAirInstArgs(iAnd))},
		nil,
		nil,
		nil,
	)
	sm := alPut(map[any]any{}, andNm, []any{alSym("var"), na})
	niv := xaR8seRwInsts(iv, 0, alLen(iv), sm, []any{i2, i1})
	ntm := func() any { if (tm == nil) { return nil }; return xaAirOptSubstTerm(tm, sm) }()
	at := xaAirBlkAttrs(blk)
	nat := func() any { if alTruthy(xaAirVHasAttrP(at, "cold")) { return at }; return alCons("cold", at) }()
	return []any{
		vecSet(
			blocks,
			ub,
			xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), niv, ntm, nat),
		),
		nt,
		nth(2, fa),
	}
}

// Substitute `sm` across `insts[i..n)` onto reversed prefix `acc`.
// local
func xaR8seRwInsts(insts []any, i int64, n int64, sm any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaR8seRwInsts(
			insts,
			alWrap((i + 1)),
			n,
			sm,
			alCons(xaAirOptSubstInst(alVecRef(insts, i), sm), acc),
		)
	}
}

// True when every block in `ubs` is a non-entry single-pred non-loop block distinct from `src-b`.
// local
func xaR8seUbsOkP(ubs any, srcB int64, blocks []any, pcM any) any {
	if (ubs == nil) {
		return true
	} else if ((alHead(ubs) <= 0) ||
		(alHead(ubs) == srcB) ||
		alTruthy(func() any {
			b := alVecRef(blocks, alHead(ubs))
			return alOr(xaR8mlLhP(b), func() any { return (!(xaR8mlPc(pcM, xaAirBlkName(b)) == 1)) })
		}())) {
		return nil
	} else {
		return xaR8seUbsOkP(alTail(ubs), srcB, blocks, pcM)
	}
}

// Scan block `b` for a leading `(l.shr x K); (l.and shr M)` pair unused in `b` and used only in 1..2 single-pred
// non-loop descendant blocks; sink it into those blocks so the hot non-matching branch skips the extract.
// local
func xaR8seScan(fn any, blocks []any, b int64, nb int64, pcM any, tag int64) any {
	if (b >= nb) {
		return fn
	} else {
		blk := alVecRef(blocks, b)
		iv := xaAirBlkInsts(blk)
		ni := alLen(iv)
		if ((ni < 3) || alTruthy(xaR8mlLhP(blk))) {
			return xaR8seScan(fn, blocks, alWrap((b + 1)), nb, pcM, tag)
		} else {
			i0 := alVecRef(iv, 0)
			i1 := alVecRef(iv, 1)
			d0 := xaAirInstDsts(i0)
			d1 := xaAirInstDsts(i1)
			a0 := xaAirInstArgs(i0)
			a1 := xaAirInstArgs(i1)
			ok0 := (alEqual(alStr(xaAirInstOp(i0)), "l.shr") &&
				alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
				(xaAirInstAttrs(i0) == nil) &&
				(xaAirInstAttrs(i1) == nil) &&
				pairp(d0) &&
				(alTail(d0) == nil) &&
				pairp(d1) &&
				(alTail(d1) == nil) &&
				alEqual(alStr(xaAirVParamType(alHead(d0))), "i64") &&
				alEqual(alStr(xaAirVParamType(alHead(d1))), "i64") &&
				alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) &&
				alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, a1)), xaAirVDstName(alHead(d0))) &&
				alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")))
			if (!alTruthy(ok0)) {
				return xaR8seScan(fn, blocks, alWrap((b + 1)), nb, pcM, tag)
			} else {
				sn := xaAirVDstName(alHead(d0))
				an := xaAirVDstName(alHead(d1))
				ubs := func() any { if (xaR8seUses(blocks, 0, nb, sn, 0) == 1) { return xaR8seUseBlks(blocks, 0, nb, an, nil) }; return nil }()
				if ((ubs == nil) || (xaListLen(ubs) > 2) || (!(alTruthy(xaR8seUbsOkP(ubs, b, blocks, pcM))))) {
					return xaR8seScan(fn, blocks, alWrap((b + 1)), nb, pcM, tag)
				} else {
					niv := xaR8seRwInsts(iv, 2, ni, map[any]any{}, nil)
					b0 := vecSet(
						blocks,
						b,
						xaAirMkBlk(
							xaAirBlkId(blk),
							xaAirBlkName(blk),
							xaAirBlkParams(blk),
							niv,
							xaAirBlkTerm(blk),
							xaAirBlkAttrs(blk),
						),
					)
					sr := xaR8seSpliceAll(ubs, b0, i0, i1, sn, an, tag, xaAirFnValtbl(fn), map[any]any{})
					nfn := xaAirOptRebuildFn(fn, nth(0, sr))
					return xaR8seScan(nfn, xaAirFnBlocks(nfn), alWrap((b + 1)), nb, pcM, nth(1, sr))
				}
			}
		}
	}
}

// Splice `(i0, i1)` into each target block in `ubs`; returns `(list blocks1 next-tag taken1)`.
// local
func xaR8seSpliceAll(ubs any, blocks []any, i0 any, i1 any, sn any, an any, tag int64, vt any, taken any) any {
	if (ubs == nil) {
		return []any{blocks, tag, taken}
	} else {
		r := xaR8seSpliceInto(blocks, alHead(ubs), i0, i1, sn, an, tag, vt, taken)
		return xaR8seSpliceAll(alTail(ubs), nth(0, r), i0, i1, sn, an, nth(1, r), vt, nth(2, r))
	}
}

// General-purpose pass sinking unused leading bitfield extracts out of branch headers into exclusive cold children.
func xaAirOptR8SinkExtractFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	at := xaAirFnAttrs(fn)
	if ((nb < 4) ||
		(!(alTruthy(xaAirVHasAttrP(at, "noguard")))) ||
		alTruthy(xaAirVHasAttrP(at, "opt-size")) ||
		alTruthy(xaAirVHasAttrP(at, "isr")) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb))) {
		return fn
	} else {
		pcM := alTail(xaR8mlScanBlks(blocks, 0, nb, map[any]any{}, map[any]any{}))
		return xaR8seScan(fn, blocks, 0, nb, pcM, 0)
	}
}

// True when `blk` is an empty zero-param non-header block whose terminator is `(ret (i K))`, returning `K` or nil.
// local
func xaR8crRetConst(blk any) any {
	iv := xaAirBlkInsts(blk)
	tm := xaAirBlkTerm(blk)
	at := xaAirBlkAttrs(blk)
	if ((xaAirBlkParams(blk) == nil) &&
		(func() any { if vecp(iv) { return alLen(iv) }; return 0 }() == 0) &&
		(!(alTruthy(xaAirVHasAttrP(at, "loop-header")))) &&
		(!(alTruthy(xaAirVHasAttrP(at, "handler")))) &&
		(!(tm == nil)) &&
		alEqual(alStr(xaAirTermOp(tm)), "ret") &&
		alTruthy(func() any {
			as := xaAirTermArgs(tm)
			return (pairp(as) &&
				(alTail(as) == nil) &&
				pairp(alHead(as)) &&
				alEq(xaAirVOpTag(alHead(as)), alSym("imm-i")))
		}())) {
		return xaAirVOpArg1(alHead(xaAirTermArgs(tm)))
	} else {
		return nil
	}
}

// Scan `blocks[i..n)` collecting `{const-val -> canonical-bname}`, `{old-bname -> canonical-bname}`,
// whether any loop header exists, and whether any positive/other return exists.
// local
func xaR8crScan(blocks any, i int64, n int64, canonM any, redirM any, hasLh any, hasOther any) any {
	if (i >= n) {
		return []any{canonM, redirM, hasLh, hasOther}
	} else {
		blk := alVecRef(blocks, i)
		at := xaAirBlkAttrs(blk)
		lh1 := alOr(hasLh, func() any { return xaAirVHasAttrP(at, "loop-header") })
		k := func() any { if (i == 0) { return nil }; return xaR8crRetConst(blk) }()
		if (k == nil) {
			tm := xaAirBlkTerm(blk)
			oth1 := alOr(hasOther, func() any { return ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "ret")) })
			return xaR8crScan(blocks, alWrap((i + 1)), n, canonM, redirM, lh1, oth1)
		} else {
			bn := xaAirBlkName(blk)
			oth1 := alOr(hasOther, func() any { return (k > 0) })
			if alHas(canonM, k) {
				return xaR8crScan(blocks, alWrap((i + 1)), n, canonM, alPut(redirM, bn, alGet(canonM, k)), lh1, oth1)
			} else {
				return xaR8crScan(blocks, alWrap((i + 1)), n, alPut(canonM, k, bn), redirM, lh1, oth1)
			}
		}
	}
}

// Rewrite `blk-ref` targets (including inside `sw-arm`) in terminator arg list `args` using `redir-m`.
// local
func xaR8crRwArgs(args any, redirM any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		tg := func() any { if pairp(a) { return xaAirVOpTag(a) }; return nil }()
		return xaR8crRwArgs(
			alTail(args),
			redirM,
			alCons(func() any {
				if (alEq(tg, alSym("blk-ref")) && alHas(redirM, xaAirVOpArg1(a))) {
					return []any{alSym("blk-ref"), alGet(redirM, xaAirVOpArg1(a)), xaAirVOpArg2(a)}
				} else if (alEq(tg, alSym("sw-arm")) &&
					pairp(nth(2, a)) &&
					alEq(xaAirVOpTag(nth(2, a)), alSym("blk-ref")) &&
					alHas(redirM, xaAirVOpArg1(nth(2, a)))) {
					return []any{
						alSym("sw-arm"),
						nth(1, a),
						[]any{alSym("blk-ref"), alGet(redirM, xaAirVOpArg1(nth(2, a))), xaAirVOpArg2(nth(2, a))},
					}
				} else {
					return a
				}
			}(), acc),
		)
	}
}

// Rewrite terminator `tm` targets via `redir-m`, and mark canonical `<= 0` return blocks `cold` in `cold-m`.
// local
func xaR8crRewrite(blocks any, i int64, n int64, oid int64, redirM any, coldM any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, i)
		bn := xaAirBlkName(blk)
		if alHas(redirM, bn) {
			return xaR8crRewrite(blocks, alWrap((i + 1)), n, oid, redirM, coldM, acc)
		} else {
			tm := xaAirBlkTerm(blk)
			ntm := func() any {
				if (tm == nil) {
					return tm
				} else {
					return xaAirMkTerm(
						xaAirTermOp(tm),
						xaR8crRwArgs(xaAirTermArgs(tm), redirM, nil),
						xaAirTermSrc(tm),
						xaAirTermAttrs(tm),
					)
				}
			}()
			at := xaAirBlkAttrs(blk)
			nat := func() any { if (alHas(coldM, bn) && (!(alTruthy(xaAirVHasAttrP(at, "cold"))))) { return alCons("cold", at) }; return at }()
			nb := xaAirMkBlk(oid, bn, xaAirBlkParams(blk), xaAirBlkInsts(blk), ntm, nat)
			return xaR8crRewrite(blocks, alWrap((i + 1)), n, alWrap((oid + 1)), redirM, coldM, alCons(nb, acc))
		}
	}
}

// Build `{bname -> t}` of canonical `k <= 0` constant-return blocks to mark cold when `has-other` is true.
// local
func xaR8crColdSet(ks any, canonM any, hasOther any, m any) any {
	if (ks == nil) {
		return m
	} else {
		k := alHead(ks)
		return xaR8crColdSet(
			alTail(ks),
			canonM,
			hasOther,
			func() any { if (alTruthy(hasOther) && (k <= 0)) { return alPut(m, alGet(canonM, k), true) }; return m }(),
		)
	}
}

// General-purpose AIR-L pass merging duplicate empty `(ret (i K))` exit blocks and sinking `K <= 0` error returns
// out of loop bodies into the cold tail of loopy `noguard` functions (eliminates inline error epilogues & trampolines).
func xaAirOptR8ColdRetFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	at := xaAirFnAttrs(fn)
	if ((nb < 6) ||
		(!(alTruthy(xaAirVHasAttrP(at, "noguard")))) ||
		alTruthy(xaAirVHasAttrP(at, "isr")) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb))) {
		return fn
	} else {
		sc := xaR8crScan(blocks, 0, nb, map[any]any{}, map[any]any{}, nil, nil)
		canonM := nth(0, sc)
		redirM := nth(1, sc)
		hasLh := nth(2, sc)
		hasOther := nth(3, sc)
		if ((!alTruthy(hasLh)) || (alLen(redirM) < 2)) {
			return fn
		} else {
			coldM := xaR8crColdSet(mapKeys(canonM), canonM, hasOther, map[any]any{})
			nblks := xaR8crRewrite(blocks, 0, nb, 0, redirM, coldM, nil)
			return xaAirOptRebuildFn(fn, nblks)
		}
	}
}

// True when `args-t` and `args-f` are equal except at one slot where `args-f` has `v-op` and `args-t` has `(var v1)`.
// local
func xaR8icArgsMatch(at any, af any, vOp any, v1 any, hits any) any {
	if ((at == nil) && (af == nil)) {
		return (hits == 1)
	} else if ((at == nil) || (af == nil)) {
		return nil
	} else if alEqual(alHead(at), alHead(af)) {
		return xaR8icArgsMatch(alTail(at), alTail(af), vOp, v1, hits)
	} else if (alEqual(alHead(af), vOp) &&
		pairp(alHead(at)) &&
		alEq(xaAirVOpTag(alHead(at)), alSym("var")) &&
		alEqual(xaAirVOpArg1(alHead(at)), v1)) {
		return xaR8icArgsMatch(alTail(at), alTail(af), vOp, v1, alWrap((hits + 1)))
	} else {
		return nil
	}
}

// Inspect single-pred empty-param block `inc-blk` for `(= (v1 i64) (l.add v (imm-i 1))); (jump (blk-ref jnm args-t))`.
// local
func xaR8icMatchArm(incBlk any, jref any) any {
	iv := xaAirBlkInsts(incBlk)
	tm := xaAirBlkTerm(incBlk)
	at := xaAirBlkAttrs(incBlk)
	if (!((xaAirBlkParams(incBlk) == nil) &&
		(alLen(iv) == 1) &&
		(!(alTruthy(xaAirVHasAttrP(at, "loop-header")))) &&
		(!(alTruthy(xaAirVHasAttrP(at, "handler")))) &&
		(!(tm == nil)) &&
		alEqual(alStr(xaAirTermOp(tm)), "jump") &&
		alTruthy(func() any {
			tas := xaAirTermArgs(tm)
			return (pairp(tas) &&
				(alTail(tas) == nil) &&
				alEq(xaAirVOpTag(alHead(tas)), alSym("blk-ref")) &&
				alEqual(xaAirVOpArg1(alHead(tas)), xaAirVOpArg1(jref)))
		}()))) {
		return nil
	} else {
		ins := alVecRef(iv, 0)
		op := alStr(xaAirInstOp(ins))
		ds := xaAirInstDsts(ins)
		as := xaAirInstArgs(ins)
		argsT := xaAirVOpArg2(alHead(xaAirTermArgs(tm)))
		argsF := xaAirVOpArg2(jref)
		if (alEqual(op, "l.add") &&
			pairp(ds) &&
			(alTail(ds) == nil) &&
			alEqual(alStr(xaAirVParamType(alHead(ds))), "i64") &&
			pairp(as) &&
			pairp(alTail(as)) &&
			(alTail(alTail(as)) == nil) &&
			pairp(nth(1, as)) &&
			alEq(xaAirVOpTag(nth(1, as)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, as)), 1) &&
			alTruthy(xaR8icArgsMatch(argsT, argsF, nth(0, as), xaAirVParamName(alHead(ds)), 0))) {
			return []any{xaAirVParamName(alHead(ds)), nth(0, as), argsT}
		} else {
			return nil
		}
	}
}

// Scan blocks rewriting `(br cmp (blk-ref B_inc nil) (blk-ref B_join args-f))` into branchless `l.zext` + `l.add`.
// local
func xaR8icScan(blocks any, i int64, n int64, bidx any, pcM any, vt any, dropM any, tag int64, taken any, acc any, chg any) any {
	if (i >= n) {
		if alTruthy(chg) {
			return alCons(xaR8icPrune(reverse(acc), dropM, 0, nil), true)
		} else {
			return alCons(blocks, nil)
		}
	} else {
		blk := alVecRef(blocks, i)
		bn := xaAirBlkName(blk)
		tm := xaAirBlkTerm(blk)
		if (alHas(dropM, bn) || (tm == nil) || (!(alEqual(alStr(xaAirTermOp(tm)), "br")))) {
			return xaR8icScan(blocks, alWrap((i + 1)), n, bidx, pcM, vt, dropM, tag, taken, alCons(blk, acc), chg)
		} else {
			tas := xaAirTermArgs(tm)
			cOp := nth(0, tas)
			tref := nth(1, tas)
			fref := nth(2, tas)
			tnm := xaAirVOpArg1(tref)
			tid := func() any {
				if ((xaAirVOpArg2(tref) == nil) &&
					alHas(pcM, tnm) &&
					(alGet(pcM, tnm) == 1) &&
					(!(alEqual(tnm, bn))) &&
					alHas(bidx, tnm)) {
					return alGet(bidx, tnm)
				} else {
					return -1
				}
			}()
			m := func() any { if (tid > 0) { return xaR8icMatchArm(alVecRef(blocks, tid), fref) }; return nil }()
			if (m == nil) {
				return xaR8icScan(blocks, alWrap((i + 1)), n, bidx, pcM, vt, dropM, tag, taken, alCons(blk, acc), chg)
			} else {
				v1 := nth(0, m)
				vOp := nth(1, m)
				argsT := nth(2, m)
				fr := xaR8FreshVar("_r8ic_", tag, vt, taken)
				vz := nth(0, fr)
				iZ := xaAirMkInst(
					[]any{[]any{vz, "i64"}},
					"l.zext",
					[]any{[]any{alSym("imm-type"), "i64"}, cOp},
					nil,
					nil,
					nil,
				)
				iA := xaAirMkInst(
					[]any{[]any{v1, "i64"}},
					"l.add",
					[]any{vOp, []any{alSym("var"), vz}},
					nil,
					nil,
					nil,
				)
				iv := xaAirBlkInsts(blk)
				niv := xaAirOptLicmVecAppend(iv, 0, alLen(iv), []any{iZ, iA}, nil)
				ntm := xaAirMkTerm(
					"jump",
					[]any{[]any{alSym("blk-ref"), xaAirVOpArg1(fref), argsT}},
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				)
				nblk := xaAirMkBlk(xaAirBlkId(blk), bn, xaAirBlkParams(blk), niv, ntm, xaAirBlkAttrs(blk))
				return xaR8icScan(
					blocks,
					alWrap((i + 1)),
					n,
					bidx,
					pcM,
					vt,
					alPut(dropM, tnm, true),
					nth(1, fr),
					nth(2, fr),
					alCons(nblk, acc),
					true,
				)
			}
		}
	}
}

// Drop eliminated `B_inc` blocks in `drop-m` and renumber block IDs sequentially.
// local
func xaR8icPrune(xs any, dropM any, oid int64, acc any) any {
	if (xs == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := alHead(xs)
		if alHas(dropM, xaAirBlkName(b)) {
			return xaR8icPrune(alTail(xs), dropM, oid, acc)
		} else {
			return xaR8icPrune(
				alTail(xs),
				dropM,
				alWrap((oid + 1)),
				alCons(xaAirMkBlk(
					oid,
					xaAirBlkName(b),
					xaAirBlkParams(b),
					xaAirBlkInsts(b),
					xaAirBlkTerm(b),
					xaAirBlkAttrs(b),
				), acc),
			)
		}
	}
}

// General-purpose if-conversion of single-instruction conditional `+1` increments (`if (c) x += 1`) into `l.zext + l.add`.
func xaAirOptR8IfconvIncFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blocks) { return alLen(blocks) }; return 0 }()
	bidx := xaAirFnBlkidx(fn)
	at := xaAirFnAttrs(fn)
	if ((nb < 3) ||
		(bidx == nil) ||
		(!(alTruthy(xaAirVHasAttrP(at, "noguard")))) ||
		alTruthy(xaAirVHasAttrP(at, "isr")) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb))) {
		return fn
	} else {
		pcM := alTail(xaR8mlScanBlks(blocks, 0, nb, map[any]any{}, map[any]any{}))
		r := xaR8icScan(
			blocks,
			0,
			nb,
			bidx,
			pcM,
			xaAirFnValtbl(fn),
			map[any]any{},
			0,
			map[any]any{},
			nil,
			nil,
		)
		if alTruthy(alTail(r)) {
			return xaAirOptRebuildFn(fn, alHead(r))
		} else {
			return fn
		}
	}
}

// Lexicographical `<` on two ASCII identifier strings for canonicalizing commutative sum atoms.
// local
func xaAirRtSStrLtLoop(a any, b any, i int64, na int64, nb int64) any {
	if (i >= na) {
		return (na < nb)
	} else if (i >= nb) {
		return nil
	} else if (!(alAt(a, i) == alAt(b, i))) {
		return (alAt(a, i) < alAt(b, i))
	} else {
		return xaAirRtSStrLtLoop(a, b, alWrap((i + 1)), na, nb)
	}
}

// Canonical synthetic DBM atom name `"xa-s-sum|a|b"` (with `a <= b`) representing wrapping 64-bit `(+ a b)`.
func xaAirRtSSumAtom(a any, b any) any {
	if alTruthy(xaAirRtSStrLtLoop(a, b, 0, alLen(a), alLen(b))) {
		return alCat("xa-s-sum|", alCat(a, alCat("|", b)))
	} else {
		return alCat("xa-s-sum|", alCat(b, alCat("|", a)))
	}
}

// True when DBM atom `s` is a synthetic sum atom `"xa-s-sum|a|b"`.
func xaAirRtSSumAtomP(s any) any {
	return ((alLen(s) > 10) && alEqual(alSub(s, 0, 9), "xa-s-sum|"))
}

// Extracts `(a . b)` from synthetic sum atom `"xa-s-sum|a|b"`, or nil if malformed (or containing an extra `'|'`).
func xaAirRtSSumParts(s any) any {
	if (!alTruthy(xaAirRtSSumAtomP(s))) {
		return nil
	} else {
		bar := xaAirRtSFindBar(s, 9, alLen(s))
		if ((bar < 0) || (xaAirRtSFindBar(s, alWrap((bar + 1)), alLen(s)) >= 0)) {
			return nil
		} else {
			return alCons(alSub(s, 9, bar), alSub(s, alWrap((bar + 1)), alLen(s)))
		}
	}
}

// Finds the first `'|'` (ASCII 124) in `s[i..n)`, or -1.
// local
func xaAirRtSFindBar(s any, i int64, n int64) any {
	if (i >= n) {
		return -1
	} else if (alAt(s, i) == 124) {
		return i
	} else {
		return xaAirRtSFindBar(s, alWrap((i + 1)), n)
	}
}

// True when identifier string `s` contains no `'|'` delimiter (safe for `"xa-s-sum|a|b"` encoding).
// local
func xaAirRtSNoBarP(s any) any {
	return (xaAirRtSFindBar(s, 0, alLen(s)) < 0)
}

// Collects every `"xa-s-sum|a|b"` atom in `atoms` where either `a == nm` or `b == nm`.
func xaAirRtSSumAtomsFor(atoms any, nm any, acc any) any {
	if (atoms == nil) {
		return acc
	} else {
		a := alHead(atoms)
		ps := xaAirRtSSumParts(a)
		hit := ((!(ps == nil)) && (alEqual(alHead(ps), nm) || alEqual(alTail(ps), nm)))
		return xaAirRtSSumAtomsFor(
			alTail(atoms),
			nm,
			func() any { if alTruthy(hit) { return alCons(a, acc) }; return acc }(),
		)
	}
}

// Returns true when `(a + b)` is provably nonnegative and free of signed 64-bit overflow under `fs`.
// Holds either via constant upper bounds `ha + hb <= INT64_MAX`, or via the exact signed nonneg sum theorem:
// if `0 <= a`, `0 <= b`, and `0 <= (a +_64 b)`, then `a + b <= 2^64 - 2` cannot lie in `[2^63, 2^64 - 2]`, so `a + b <= INT64_MAX`.
func xaAirRtSSumNoovfP(fs any, a any, b any) any {
	if (!(alTruthy(xaAirRtSNoBarP(a)) && alTruthy(xaAirRtSNoBarP(b)))) {
		return nil
	} else {
		z := xaAirRtSZero()
		la := xaAirRtSBound(fs, z, a)
		lb := xaAirRtSBound(fs, z, b)
		if (!((!(la == nil)) && (la <= 0) && (!(lb == nil)) && (lb <= 0))) {
			return nil
		} else {
			ls := xaAirRtSBound(fs, z, xaAirRtSSumAtom(a, b))
			if ((!(ls == nil)) && (ls <= 0)) {
				return true
			} else {
				ha := xaAirRtSBound(fs, a, z)
				hb := xaAirRtSBound(fs, b, z)
				return ((!(ha == nil)) && (!(hb == nil)) && ((ha + hb) <= 9223372036854775807))
			}
		}
	}
}

// Propagates lower-bound facts `other + lo_v <= sum` for every overflow-free `"xa-s-sum|a|b"` mentioning `v`.
func xaAirRtSPropSumLb(atoms any, v any, fs any) any {
	if (atoms == nil) {
		return fs
	} else {
		sa := alHead(atoms)
		ps := xaAirRtSSumParts(sa)
		fs1 := func() any {
			if ((!(ps == nil)) && alTruthy(xaAirRtSSumNoovfP(fs, alHead(ps), alTail(ps)))) {
				z := xaAirRtSZero()
				other := func() any { if alEqual(alHead(ps), v) { return alTail(ps) }; return alHead(ps) }()
				lv := xaAirRtSBound(fs, z, v)
				if ((!(lv == nil)) && (lv <= 0) && alTruthy(xaAirRtSSmallP(lv))) {
					return xaAirRtSFactAdd(fs, other, sa, lv)
				} else {
					return fs
				}
			} else {
				return fs
			}
		}()
		return xaAirRtSPropSumLb(alTail(atoms), v, fs1)
	}
}

// When checking slice access at `idx = (+ a k)` (nonneg), checks whether some `"xa-s-sum|a|b"` in `fs` has
// `k - b <= -w` and `xa-s-sum|a|b <= n` (with overflow-free `a + b`), proving `0 <= a + k <= n - w`.
func xaAirRtSSumInboundsP(idx any, n any, w any, env any, fs any) any {
	if (!(alTruthy(xaAirRtSFormP(idx, 3)) &&
		alEq(alHead(idx), alSym("+")) &&
		symbolp(nth(1, idx)) &&
		symbolp(nth(2, idx)))) {
		return nil
	} else {
		a := alStr(nth(1, idx))
		b := alStr(nth(2, idx))
		z := xaAirRtSZero()
		if (!(alEq(xaSbGetVal(a, env), alSym("i64")) &&
			alEq(xaSbGetVal(b, env), alSym("i64")) &&
			alTruthy(xaAirRtSProve(fs, z, a, 0)) &&
			alTruthy(xaAirRtSProve(fs, z, b, 0)))) {
			return nil
		} else {
			return xaAirRtSSumInbScan(xaAirRtSAtoms(fs, nil), a, b, n, w, fs)
		}
	}
}

// Scans DBM atoms for a sum atom sharing one operand with `a + b` whose other operand dominates by at least `w`.
// local
func xaAirRtSSumInbScan(atoms any, a any, b any, n any, w any, fs any) any {
	if (atoms == nil) {
		return nil
	} else {
		sa := alHead(atoms)
		ps := xaAirRtSSumParts(sa)
		if ((!(ps == nil)) &&
			alTruthy(xaAirRtSSumNoovfP(fs, alHead(ps), alTail(ps))) &&
			alTruthy(xaAirRtSProve(fs, sa, n, 0)) &&
			((alEqual(alHead(ps), a) && alTruthy(xaAirRtSProve(fs, b, alTail(ps), (0 - w)))) ||
				(alEqual(alTail(ps), a) && alTruthy(xaAirRtSProve(fs, b, alHead(ps), (0 - w)))) ||
				(alEqual(alHead(ps), b) && alTruthy(xaAirRtSProve(fs, a, alTail(ps), (0 - w)))) ||
				(alEqual(alTail(ps), b) && alTruthy(xaAirRtSProve(fs, a, alHead(ps), (0 - w)))))) {
			return true
		} else {
			return xaAirRtSSumInbScan(alTail(atoms), a, b, n, w, fs)
		}
	}
}

// Matches `(+ s1 s2)` where both operands are pipe-free i64 locals in `env`, returning `(sum-atom . 0)` or nil.
func xaAirRtSLinSumAtom(x any, env any) any {
	if (alTruthy(xaAirRtSFormP(x, 3)) &&
		alEq(alHead(x), alSym("+")) &&
		symbolp(nth(1, x)) &&
		symbolp(nth(2, x))) {
		a := alStr(nth(1, x))
		b := alStr(nth(2, x))
		ea := xaSbGet(a, env)
		eb := xaSbGet(b, env)
		if ((!(ea == nil)) &&
			alEq(alTail(ea), alSym("i64")) &&
			(!(eb == nil)) &&
			alEq(alTail(eb), alSym("i64")) &&
			alTruthy(xaAirRtSNoBarP(a)) &&
			alTruthy(xaAirRtSNoBarP(b)) &&
			alTruthy(xaAirRtSRelP(a, env)) &&
			alTruthy(xaAirRtSRelP(b, env))) {
			return alCons(xaAirRtSSumAtom(a, b), 0)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Propagates sum lower-bound relations for one operand atom `v` (either a local or a `"xa-s-sum|a|b"` atom).
// local
func xaAirRtSPostCmpOne(l any, fs any) any {
	if (l == nil) {
		return fs
	} else {
		a := alHead(l)
		ps := xaAirRtSSumParts(a)
		if (!(ps == nil)) {
			return xaAirRtSPropSumLb([]any{a}, alTail(ps), xaAirRtSPropSumLb([]any{a}, alHead(ps), fs))
		} else if (!(alEqual(a, xaAirRtSZero()))) {
			sas := xaAirRtSSumAtomsFor(xaAirRtSAtoms(fs, nil), a, nil)
			if (sas == nil) {
				return fs
			} else {
				return xaAirRtSPropSumLb(sas, a, fs)
			}
		} else {
			return fs
		}
	}
}

// Propagates overflow-free sum lower-bound facts after comparison facts on `(la, lb)` are recorded in `fs`.
func xaAirRtSPostCmpSums(la any, lb any, fs any) any {
	return xaAirRtSPostCmpOne(lb, xaAirRtSPostCmpOne(la, fs))
}

// Eliminates every `"xa-s-sum|..."` atom mentioning `x` from `fs` before `x` is overwritten or shifted.
func xaAirRtSElimSums(fs any, x any) any {
	sas := xaAirRtSSumAtomsFor(xaAirRtSAtoms(fs, nil), x, nil)
	if (sas == nil) {
		return fs
	} else {
		return xaAirRtSElimOnes(fs, sas)
	}
}

// True when synthetic sum atom `a` mentions local name `x` as either addend.
func xaAirRtSSumHasP(a any, x any) any {
	ps := xaAirRtSSumParts(a)
	return ((!(ps == nil)) && (alEqual(alHead(ps), x) || alEqual(alTail(ps), x)))
}

// True when `e` is `(+ sym K)` or `(+ K sym)` with small integer literal `K` and `(str sym) == nm`, returning `K` or nil.
// local
func xaAirRtSMatchSymAdd(e any, nm any) any {
	if (alTruthy(xaAirRtSFormP(e, 3)) && alEq(alHead(e), alSym("+"))) {
		if (symbolp(nth(1, e)) &&
			alEqual(alStr(nth(1, e)), nm) &&
			numberp(nth(2, e)) &&
			(!(f64p(nth(2, e)))) &&
			alTruthy(xaAirRtSSmallP(nth(2, e)))) {
			return nth(2, e)
		} else if (symbolp(nth(2, e)) &&
			alEqual(alStr(nth(2, e)), nm) &&
			numberp(nth(1, e)) &&
			(!(f64p(nth(1, e)))) &&
			alTruthy(xaAirRtSSmallP(nth(1, e)))) {
			return nth(1, e)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when any `let` binding in `bs` shadows one of the tracked local names `a`, `b`, `c`, `sn`, or `bnd`.
// local
func xaAirRtSSum3BindsAny(bs any, a any, b any, c any, sn any, bnd any) any {
	if (bs == nil) {
		return nil
	} else if (pairp(alHead(bs)) &&
		symbolp(alHead(alHead(bs))) &&
		alTruthy(func() any {
			nm := alStr(alHead(alHead(bs)))
			return (alEqual(nm, a) ||
				alEqual(nm, b) ||
				alEqual(nm, c) ||
				alEqual(nm, bnd) ||
				((!(sn == nil)) && alEqual(nm, sn)))
		}())) {
		return true
	} else {
		return xaAirRtSSum3BindsAny(alTail(bs), a, b, c, sn, bnd)
	}
}

// True when `cond` proves `(< c E)` (either directly `(< c E)` or `(and (< c E) ...)`), returning atom name of `E` or nil.
// local
func xaAirRtSSum3LtBound(condE any, c any) any {
	if (alTruthy(xaAirRtSFormP(condE, 3)) &&
		alEq(alHead(condE), alSym("<")) &&
		symbolp(nth(1, condE)) &&
		alEqual(alStr(nth(1, condE)), c) &&
		symbolp(nth(2, condE))) {
		return alStr(nth(2, condE))
	} else if (pairp(condE) && alEq(alHead(condE), alSym("and")) && pairp(alTail(condE))) {
		return xaAirRtSSum3LtBound(nth(1, condE), c)
	} else {
		return nil
	}
}

// Extract `(c . bnd)` from `(< c bnd)` or `(and (< c bnd) ...)`, or nil.
// local
func xaAirRtSSum3LtPair(condE any) any {
	if (alTruthy(xaAirRtSFormP(condE, 3)) &&
		alEq(alHead(condE), alSym("<")) &&
		symbolp(nth(1, condE)) &&
		symbolp(nth(2, condE))) {
		return alCons(alStr(nth(1, condE)), alStr(nth(2, condE)))
	} else if (pairp(condE) && alEq(alHead(condE), alSym("and")) && pairp(alTail(condE))) {
		return xaAirRtSSum3LtPair(nth(1, condE))
	} else {
		return nil
	}
}

// True when inner `while` body is strictly a single `(set! c (+ c 1))` statement (cannot overshoot `bnd`).
// local
func xaAirRtSSum3InnerOk(xs any, c any) any {
	return alAnd(
		pairp(xs),
		func() any {
			return alAnd(
				(alTail(xs) == nil),
				func() any {
					return alAnd(
						xaAirRtSFormP(alHead(xs), 3),
						func() any {
							return (alEq(alHead(alHead(xs)), alSym("set!")) &&
								symbolp(nth(1, alHead(xs))) &&
								alEqual(alStr(nth(1, alHead(xs))), c) &&
								alEqual(xaAirRtSMatchSymAdd(nth(2, alHead(xs)), c), 1))
						},
					)
				},
			)
		},
	)
}

// Abstract-step `(a + b) - c` invariant state `st = (delta . (sn . cstep))` across statement list `xs`.
// local
func xaAirRtSSum3Stmts(xs any, a any, b any, c any, bnd any, st any) any {
	if ((xs == nil) || alEq(st, alSym("exit")) || alEq(st, alSym("bad"))) {
		return st
	} else {
		return xaAirRtSSum3Stmts(alTail(xs), a, b, c, bnd, xaAirRtSSum3Stmt(alHead(xs), a, b, c, bnd, st))
	}
}

// Handle `(set! v e)` for `xa-air-rt-s-sum3-stmt` (tracks exact mod-2^64 `(a + b) - c` offset and non-wrap `cstep`).
// local
func xaAirRtSSum3Set(v any, e any, a any, b any, c any, st any) any {
	vn := alStr(v)
	d := alHead(st)
	sn := alHead(alTail(st))
	cs := alTail(alTail(st))
	if alEqual(vn, c) {
		k := xaAirRtSMatchSymAdd(e, c)
		if (!(alEqual(k, 1) && (cs == 0))) {
			return alSym("bad")
		} else if (numberp(d) && (!(sn == nil)) && alEqual(d, 0)) {
			return alCons(alSym("snap"), alCons(sn, 1))
		} else if numberp(d) {
			return alCons((d - 1), alCons(nil, 1))
		} else {
			return alSym("bad")
		}
	} else if alEqual(vn, b) {
		if (alEqual(e, 0) && numberp(d)) {
			return alCons(alSym("b0"), alCons(sn, cs))
		} else if (numberp(d) &&
			alTruthy(func() any {
				k := xaAirRtSMatchSymAdd(e, b)
				return ((!(k == nil)) && (k >= 0))
			}())) {
			return alCons((d + xaAirRtSMatchSymAdd(e, b)), alCons(sn, cs))
		} else if (alEq(d, alSym("snap")) &&
			(!(sn == nil)) &&
			alTruthy(xaAirRtSFormP(e, 3)) &&
			alEq(alHead(e), alSym("+")) &&
			symbolp(nth(1, e)) &&
			alEqual(alStr(nth(1, e)), b) &&
			alTruthy(xaAirRtSFormP(nth(2, e), 3)) &&
			alEq(alHead(nth(2, e)), alSym("-")) &&
			symbolp(nth(1, nth(2, e))) &&
			alEqual(alStr(nth(1, nth(2, e))), c) &&
			symbolp(nth(2, nth(2, e))) &&
			alEqual(alStr(nth(2, nth(2, e))), sn)) {
			return alCons(0, alCons(nil, cs))
		} else {
			return alSym("bad")
		}
	} else if alEqual(vn, a) {
		k := xaAirRtSMatchSymAdd(e, c)
		if (alEq(d, alSym("b0")) && (!(k == nil)) && (k >= 0)) {
			return alCons(k, alCons(nil, cs))
		} else {
			return alSym("bad")
		}
	} else if ((!(sn == nil)) && alEqual(vn, sn)) {
		if numberp(d) {
			return alCons(d, alCons(nil, cs))
		} else {
			return alSym("bad")
		}
	} else {
		return st
	}
}

// Abstract-step `(a + b) - c` across one Typed Alien-S statement.
// local
func xaAirRtSSum3Stmt(s any, a any, b any, c any, bnd any, st any) any {
	if (!(pairp(s) && alTruthy(xaAirProperListP(s)))) {
		return alSym("bad")
	} else {
		op := alHead(s)
		n := xaListLen(s)
		d := alHead(st)
		sn := alHead(alTail(st))
		cs := alTail(alTail(st))
		if alEq(op, alSym("return")) {
			return alSym("exit")
		} else if alEq(op, alSym("break")) {
			if alEqual(d, 0) {
				return alSym("exit")
			} else {
				return alSym("bad")
			}
		} else if alEq(op, alSym("progn")) {
			return xaAirRtSSum3Stmts(alTail(s), a, b, c, bnd, st)
		} else if (alEq(op, alSym("if")) && ((n == 3) || (n == 4))) {
			rt := xaAirRtSSum3Stmts([]any{nth(2, s)}, a, b, c, bnd, st)
			re := func() any { if (n == 4) { return xaAirRtSSum3Stmts([]any{nth(3, s)}, a, b, c, bnd, st) }; return st }()
			if alEq(rt, alSym("bad")) {
				return alSym("bad")
			} else if alEq(re, alSym("bad")) {
				return alSym("bad")
			} else if alEq(rt, alSym("exit")) {
				return re
			} else if alEq(re, alSym("exit")) {
				return rt
			} else if (pairp(rt) &&
				pairp(re) &&
				alEqual(alHead(rt), alHead(re)) &&
				alEqual(alHead(alTail(rt)), alHead(alTail(re)))) {
				return alCons(alHead(rt), alCons(alHead(alTail(rt)), func() any { if (alTail(alTail(rt)) > alTail(alTail(re))) { return alTail(alTail(rt)) }; return alTail(alTail(re)) }()))
			} else {
				return alSym("bad")
			}
		} else if ((alEq(op, alSym("let")) || alEq(op, alSym("let*"))) &&
			(n >= 3) &&
			alTruthy(xaAirProperListP(nth(1, s)))) {
			bs := nth(1, s)
			if alTruthy(xaAirRtSSum3BindsAny(bs, a, b, c, sn, bnd)) {
				return alSym("bad")
			} else if ((xaListLen(bs) == 1) &&
				alTruthy(xaAirRtSFormP(alHead(bs), 3)) &&
				symbolp(alHead(alHead(bs))) &&
				symbolp(nth(2, alHead(bs))) &&
				alEqual(alStr(nth(2, alHead(bs))), c) &&
				alEqual(d, 0)) {
				r := xaAirRtSSum3Stmts(
					alTail(alTail(s)),
					a,
					b,
					c,
					bnd,
					alCons(0, alCons(alStr(alHead(alHead(bs))), cs)),
				)
				if (pairp(r) && numberp(alHead(r))) {
					return alCons(alHead(r), alCons(nil, alTail(alTail(r))))
				} else if alEq(r, alSym("exit")) {
					return alSym("exit")
				} else {
					return alSym("bad")
				}
			} else {
				return xaAirRtSSum3Stmts(alTail(alTail(s)), a, b, c, bnd, st)
			}
		} else if (alEq(op, alSym("while")) && (n >= 3)) {
			if ((!(sn == nil)) &&
				(alEqual(d, 0) || alEq(d, alSym("snap"))) &&
				alEqual(xaAirRtSSum3LtBound(nth(1, s), c), bnd) &&
				alTruthy(xaAirRtSSum3InnerOk(alTail(alTail(s)), c))) {
				return alCons(alSym("snap"), alCons(sn, 1))
			} else {
				return alSym("bad")
			}
		} else if (alEq(op, alSym("set!")) && (n == 3) && symbolp(nth(1, s))) {
			return xaAirRtSSum3Set(nth(1, s), nth(2, s), a, b, c, st)
		} else if alTruthy(xaAirRtInListP(
			op,
			[]any{
				alSym("put!"),
				alSym("put-u16!"),
				alSym("put-u32!"),
				alSym("put-u64!"),
				alSym("field-put!"),
			},
		)) {
			return st
		} else {
			return alSym("bad")
		}
	}
}

// Collect candidate `(a b c)` triples from `assigned` where entry facts prove `0 <= a`, `a == c`, and `b == 0`.
// local
func xaAirRtSSum3CandsC(cs any, a any, b any, fs any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		c := alHead(cs)
		return xaAirRtSSum3CandsC(
			alTail(cs),
			a,
			b,
			fs,
			func() any {
				if ((!(alEqual(c, a))) &&
					(!(alEqual(c, b))) &&
					alTruthy(xaAirRtSProve(fs, a, c, 0)) &&
					alTruthy(xaAirRtSProve(fs, c, a, 0))) {
					return alCons([]any{a, b, c}, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Inner loop over `b` (`b == 0`) for `xa-air-rt-s-sum3-cands`.
// local
func xaAirRtSSum3CandsB(bs any, a any, assigned any, fs any, acc any) any {
	if (bs == nil) {
		return acc
	} else {
		b := alHead(bs)
		z := xaAirRtSZero()
		return xaAirRtSSum3CandsB(
			alTail(bs),
			a,
			assigned,
			fs,
			func() any {
				if ((!(alEqual(b, a))) &&
					alTruthy(xaAirRtSProve(fs, z, b, 0)) &&
					alTruthy(xaAirRtSProve(fs, b, z, 0))) {
					return xaAirRtSSum3CandsC(assigned, a, b, fs, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Outer loop over `a` (`0 <= a`) collecting `(a b c)` triples for exact sum-invariant verification.
// local
func xaAirRtSSum3Cands(as any, assigned any, fs any, acc any) any {
	if (as == nil) {
		return acc
	} else {
		a := alHead(as)
		z := xaAirRtSZero()
		return xaAirRtSSum3Cands(
			alTail(as),
			assigned,
			fs,
			func() any { if alTruthy(xaAirRtSProve(fs, z, a, 0)) { return xaAirRtSSum3CandsB(assigned, a, assigned, fs, acc) }; return acc }(),
		)
	}
}

// Verify each `(a b c)` triple over `(while cond body)` (requiring loop-invariant `bnd`) and inject `0 <= b`, `c <= bnd`, `xa-s-sum|a|b == c`.
// local
func xaAirRtSSum3Check(triples any, condE any, body any, assigned any, entryFs any, outFs any) any {
	if (triples == nil) {
		return outFs
	} else {
		t0 := alHead(triples)
		a := nth(0, t0)
		b := nth(1, t0)
		c := nth(2, t0)
		z := xaAirRtSZero()
		bnd := xaAirRtSSum3LtBound(condE, c)
		ok := alAnd(
			(!(bnd == nil)),
			func() any {
				return alAnd(
					xaAirRtSNoBarP(a),
					func() any {
						return alAnd(
							xaAirRtSNoBarP(b),
							func() any {
								return alAnd(
									(!(alTruthy(xaAirRtInListP(bnd, assigned)))),
									func() any {
										return alAnd(
											xaAirRtSProve(entryFs, c, bnd, 0),
											func() any {
												return alAnd(
													xaAirRtSProve(outFs, z, a, 0),
													func() any {
														return alAnd(
															xaAirRtSProve(outFs, z, c, 0),
															func() any {
																return func() any {
																	r := xaAirRtSSum3Stmts(body, a, b, c, bnd, alCons(0, alCons(nil, 0)))
																	return (alEq(r, alSym("exit")) || (pairp(r) && alEqual(alHead(r), 0)))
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
		nfs := func() any {
			if alTruthy(ok) {
				sa := xaAirRtSSumAtom(a, b)
				f1 := xaAirRtSFactAdd(outFs, z, b, 0)
				f2 := xaAirRtSFactAdd(f1, c, bnd, 0)
				f3 := xaAirRtSFactAdd(f2, sa, c, 0)
				return xaAirRtSFactAdd(f3, c, sa, 0)
			} else {
				return outFs
			}
		}()
		return xaAirRtSSum3Check(alTail(triples), condE, body, assigned, entryFs, nfs)
	}
}

// Entry point called on loop exit: proves `a + b == c` triples across `(while cond body)` and seeds `xa-s-sum|a|b == c`.
func xaAirRtSSum3AfterWhile(condE any, body any, assigned any, entryFs any, outFs any) any {
	if (xaListLen(assigned) < 3) {
		return outFs
	} else {
		ts := xaAirRtSSum3Cands(assigned, assigned, entryFs, nil)
		if (ts == nil) {
			return outFs
		} else {
			return xaAirRtSSum3Check(ts, condE, body, assigned, entryFs, outFs)
		}
	}
}

// True when disjunction `g` holds on the zero-trip state (some disjunct is `(= v K)` where `entry-fs` proves `v == K`).
// local
func xaAirRtSZtwMatch(g any, entryFs any) any {
	z := xaAirRtSZero()
	if (alTruthy(xaAirRtSFormP(g, 3)) &&
		alEq(alHead(g), alSym("=")) &&
		symbolp(nth(1, g)) &&
		numberp(nth(2, g)) &&
		(!(f64p(nth(2, g)))) &&
		alTruthy(xaAirRtSSmallP(nth(2, g)))) {
		v := alStr(nth(1, g))
		k := nth(2, g)
		return alAnd(
			xaAirRtSProve(entryFs, v, z, k),
			func() any {
				return xaAirRtSProve(entryFs, z, v, (0 - k))
			},
		)
	} else if (pairp(g) && alEq(alHead(g), alSym("or"))) {
		return xaAirRtSZtwAny(alTail(g), entryFs)
	} else {
		return nil
	}
}

// Scan disjuncts of `(or ...)` for `xa-air-rt-s-ztw-match`.
// local
func xaAirRtSZtwAny(xs any, entryFs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaAirRtSZtwMatch(alHead(xs), entryFs)) {
		return true
	} else {
		return xaAirRtSZtwAny(alTail(xs), entryFs)
	}
}

// True when DBM atom `a` (including synthetic `"xa-s-sum|x|y"` sum atoms) has no component in `assigned`.
// local
func xaAirRtSAtomInvP(a any, assigned any) any {
	if alTruthy(xaAirRtInListP(a, assigned)) {
		return nil
	} else {
		ps := xaAirRtSSumParts(a)
		if (ps == nil) {
			return true
		} else {
			return ((!(alTruthy(xaAirRtInListP(alHead(ps), assigned)))) &&
				(!(alTruthy(xaAirRtInListP(alTail(ps), assigned)))))
		}
	}
}

// Add `iv <= bnd - 1` for every loop-invariant atom `iv` that equaled `c` on loop entry.
// local
func xaAirRtSZtwAddInv(atoms any, c any, bnd any, assigned any, entryFs any, fs any) any {
	if (atoms == nil) {
		return fs
	} else {
		a := alHead(atoms)
		ok := alAnd(
			(!(alEqual(a, c))),
			func() any {
				return alAnd(
					(!(alEqual(a, bnd))),
					func() any {
						return alAnd(
							xaAirRtSAtomInvP(a, assigned),
							func() any {
								return alAnd(xaAirRtSProve(entryFs, a, c, 0), func() any { return xaAirRtSProve(entryFs, c, a, 0) })
							},
						)
					},
				)
			},
		)
		return xaAirRtSZtwAddInv(
			alTail(atoms),
			c,
			bnd,
			assigned,
			entryFs,
			func() any { if alTruthy(ok) { return xaAirRtSFactAdd(fs, a, bnd, -1) }; return fs }(),
		)
	}
}

// Re-propagate lower bounds for any `"xa-s-sum|x|y"` atom in `fs` whose non-overflow proof just became true.
// local
func xaAirRtSSumRevive(atoms any, fs any) any {
	if (atoms == nil) {
		return fs
	} else {
		a := alHead(atoms)
		ps := xaAirRtSSumParts(a)
		return xaAirRtSSumRevive(
			alTail(atoms),
			func() any { if (ps == nil) { return fs }; return xaAirRtSPropSumLb([]any{a}, alTail(ps), xaAirRtSPropSumLb([]any{a}, alHead(ps), fs)) }(),
		)
	}
}

// Zero-Trip Witness: when `(while (< c bnd) body)` (with loop-invariant `bnd`) is followed by `(if g (return ...))`
// that exits on the zero-trip state (`v == K` from `entry-fs`), the continuation ran >= 1 trip (`c_entry < bnd`, `1 <= bnd`).
func xaAirRtSWhileNonzeroTrip(wh any, ifSt any, entryFs any, fs2 any) any {
	if (!(pairp(wh) &&
		alEq(alHead(wh), alSym("while")) &&
		pairp(alTail(wh)) &&
		alTruthy(xaAirRtSFormP(ifSt, 3)) &&
		alEq(alHead(ifSt), alSym("if")) &&
		pairp(nth(2, ifSt)) &&
		alEq(alHead(nth(2, ifSt)), alSym("return")) &&
		alTruthy(xaAirRtSZtwMatch(nth(1, ifSt), entryFs)))) {
		return fs2
	} else {
		lp := xaAirRtSSum3LtPair(nth(1, wh))
		if (lp == nil) {
			return fs2
		} else {
			c := alHead(lp)
			bnd := alTail(lp)
			z := xaAirRtSZero()
			if (!(alTruthy(xaAirRtSProve(entryFs, z, c, 0)))) {
				return fs2
			} else {
				assigned := xaAirRtSAssigned(alTail(alTail(wh)), nil)
				if alTruthy(xaAirRtInListP(bnd, assigned)) {
					return fs2
				} else {
					f1 := xaAirRtSFactAdd(fs2, z, bnd, -1)
					f2 := xaAirRtSZtwAddInv(xaAirRtSAtoms(entryFs, nil), c, bnd, assigned, entryFs, f1)
					f3 := xaAirRtSSumRevive(xaAirRtSAtoms(f2, nil), f2)
					efs1 := xaAirRtSFactAdd(entryFs, c, bnd, -1)
					return xaAirRtSSum3AfterWhile(nth(1, wh), alTail(alTail(wh)), assigned, efs1, f3)
				}
			}
		}
	}
}

// True when any instruction in `is[i..n)` is a region, catch, or `h.case` op (disables trap dedup).
// local
func xaAirDtUnsafeInstsP(is any, i int64, n int64) any {
	if (i >= n) {
		return nil
	} else {
		op := alStr(xaAirInstOp(alVecRef(is, i)))
		if (alEqual(op, "h.arena.enter") ||
			alEqual(op, "h.arena.exit") ||
			alEqual(op, "h.catch.enter") ||
			alEqual(op, "h.catch.exit") ||
			alEqual(op, "h.case")) {
			return true
		} else {
			return xaAirDtUnsafeInstsP(is, alWrap((i + 1)), n)
		}
	}
}

// True when function blocks `blks[bi..nb)` contain handlers, regions, or `h.case` (disables trap block dedup).
func xaAirDtUnsafeP(blks any, bi int64, nb int64) any {
	if (bi >= nb) {
		return nil
	} else {
		b := alVecRef(blks, bi)
		is := xaAirBlkInsts(b)
		if (alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler")) ||
			(vecp(is) && alTruthy(xaAirDtUnsafeInstsP(is, 0, alLen(is))))) {
			return true
		} else {
			return xaAirDtUnsafeP(blks, alWrap((bi + 1)), nb)
		}
	}
}

// Canonical signature key for a pure cold trap block `b` (0-param trap/unreachable/const-user-err, or 1-val-param i64 trap).
// local
func xaAirDtBlkKey(b any) any {
	ps := xaAirBlkParams(b)
	is := xaAirBlkInsts(b)
	ni := func() any { if vecp(is) { return alLen(is) }; return 0 }()
	tm := xaAirBlkTerm(b)
	if (tm == nil) {
		return nil
	} else {
		top := alStr(xaAirTermOp(tm))
		ta := xaAirTermArgs(tm)
		if (ps == nil) {
			if ((ni == 0) && alEqual(top, "unreachable")) {
				return "unr"
			} else if ((ni == 0) &&
				alEqual(top, "trap") &&
				(xaListLen(ta) == 1) &&
				alEq(xaAirVOpTag(alHead(ta)), alSym("imm-sym"))) {
				return alCat("t0:", alStr(xaAirVOpArg1(alHead(ta))))
			} else if ((ni == 0) &&
				alEqual(top, "trap") &&
				(xaListLen(ta) == 2) &&
				alEq(xaAirVOpTag(alHead(ta)), alSym("imm-sym")) &&
				alEqual(alStr(xaAirVOpArg1(alHead(ta))), "user") &&
				alEq(xaAirVOpTag(nth(1, ta)), alSym("imm-data"))) {
				return alCat("u1:", alStr(xaAirVOpArg1(nth(1, ta))))
			} else if ((ni == 1) &&
				alEqual(top, "trap") &&
				(xaListLen(ta) == 2) &&
				alEq(xaAirVOpTag(alHead(ta)), alSym("imm-sym")) &&
				alEqual(alStr(xaAirVOpArg1(alHead(ta))), "user") &&
				alEq(xaAirVOpTag(nth(1, ta)), alSym("var"))) {
				i0 := alVecRef(is, 0)
				ds := xaAirInstDsts(i0)
				ia := xaAirInstArgs(i0)
				if (alEqual(alStr(xaAirInstOp(i0)), "h.const") &&
					pairp(ds) &&
					(alTail(ds) == nil) &&
					alEqual(nth(0, alHead(ds)), xaAirVOpArg1(nth(1, ta))) &&
					(xaListLen(ia) == 1) &&
					alEq(xaAirVOpTag(alHead(ia)), alSym("imm-data"))) {
					return alCat("u1:", alStr(xaAirVOpArg1(alHead(ia))))
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if (pairp(ps) &&
			(alTail(ps) == nil) &&
			alEqual(alStr(nth(1, alHead(ps))), "val") &&
			(xaAirVParamFacts(alHead(ps)) == nil) &&
			(ni == 0) &&
			alEqual(top, "trap") &&
			(xaListLen(ta) == 2) &&
			alEq(xaAirVOpTag(alHead(ta)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(ta))), "i64") &&
			alEq(xaAirVOpTag(nth(1, ta)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, ta)), nth(0, alHead(ps)))) {
			return "i64p"
		} else {
			return nil
		}
	}
}

// Build redirect map `dup-bname -> canon-bname` scanning `blks` backward so highest-index cold copy stays canonical.
// local
func xaAirDtScan(blks any, bi int64, seen any, redir any) any {
	if (bi <= 0) {
		return redir
	} else {
		b := alVecRef(blks, bi)
		k := xaAirDtBlkKey(b)
		if (k == nil) {
			return xaAirDtScan(blks, alWrap((bi - 1)), seen, redir)
		} else {
			bn := xaAirBlkName(b)
			c := alGet(seen, k)
			if (c == nil) {
				return xaAirDtScan(blks, alWrap((bi - 1)), alPut(seen, k, bn), redir)
			} else {
				return xaAirDtScan(blks, alWrap((bi - 1)), seen, alPut(redir, bn, c))
			}
		}
	}
}

// Rewrite `'blk-ref` and `'sw-arm` targets inside terminator operand list `ops` via `redir`.
// local
func xaAirDtRwOps(ops any, redir any, acc any, chg any) any {
	if (ops == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		o := alHead(ops)
		tg := func() any { if pairp(o) { return alHead(o) }; return nil }()
		if alEq(tg, alSym("blk-ref")) {
			nt := alGet(redir, nth(1, o))
			if (nt == nil) {
				return xaAirDtRwOps(alTail(ops), redir, alCons(o, acc), chg)
			} else {
				return xaAirDtRwOps(alTail(ops), redir, alCons([]any{alSym("blk-ref"), nt, nth(2, o)}, acc), true)
			}
		} else if alEq(tg, alSym("sw-arm")) {
			br := nth(2, o)
			nt := alGet(redir, nth(1, br))
			if (nt == nil) {
				return xaAirDtRwOps(alTail(ops), redir, alCons(o, acc), chg)
			} else {
				return xaAirDtRwOps(
					alTail(ops),
					redir,
					alCons([]any{alSym("sw-arm"), nth(1, o), []any{alSym("blk-ref"), nt, nth(2, br)}}, acc),
					true,
				)
			}
		} else {
			return xaAirDtRwOps(alTail(ops), redir, alCons(o, acc), chg)
		}
	}
}

// Drop redirected trap blocks and rewrite remaining terminator targets across `blks[bi..nb)`.
// local
func xaAirDtApply(blks any, bi int64, nb int64, redir any, acc any) any {
	if (bi >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := alVecRef(blks, bi)
		bn := xaAirBlkName(b)
		if alHas(redir, bn) {
			return xaAirDtApply(blks, alWrap((bi + 1)), nb, redir, acc)
		} else {
			tm := xaAirBlkTerm(b)
			na := func() any { if (tm == nil) { return nil }; return xaAirDtRwOps(xaAirTermArgs(tm), redir, nil, nil) }()
			nb1 := func() any {
				if (na == nil) {
					return b
				} else {
					return xaAirMkBlk(
						xaAirBlkId(b),
						bn,
						xaAirBlkParams(b),
						xaAirBlkInsts(b),
						xaAirMkTerm(xaAirTermOp(tm), na, xaAirTermSrc(tm), xaAirTermAttrs(tm)),
						xaAirBlkAttrs(b),
					)
				}
			}()
			return xaAirDtApply(blks, alWrap((bi + 1)), nb, redir, alCons(nb1, acc))
		}
	}
}

// Deduplicate identical cold trap blocks (zero-arg traps, const-message user errors, parameterized i64 traps)
// in region/handler-free AIR-L functions after inlining and CFG optimizations (`-Os` and Wasm32).
// Intentionally merges equivalent cold traps across distinct source locations; debug attribution uses the survivor.
func xaAirOptDedupTrapsFn(fn any) any {
	blks := xaAirFnBlocks(fn)
	nb := func() any { if vecp(blks) { return alLen(blks) }; return 0 }()
	if ((nb <= 2) || alTruthy(xaAirDtUnsafeP(blks, 0, nb))) {
		return fn
	} else {
		redir := xaAirDtScan(blks, alWrap((nb - 1)), map[any]any{}, map[any]any{})
		if (alLen(redir) == 0) {
			return fn
		} else {
			return xaAirOptRebuildFn(fn, xaAirDtApply(blks, 0, nb, redir, nil))
		}
	}
}

// Construct a single-dst AIR instruction with no facts/src/attrs.
func xaAirR8Mk(vn any, ty any, op any, args any) any {
	return xaAirMkInst([]any{[]any{vn, ty}}, op, args, nil, nil, nil)
}

// Return the string opcode of `ins` without allocating when already a string.
func xaAirR8Opstr(ins any) any {
	o := xaAirInstOp(ins)
	if stringp(o) {
		return o
	} else {
		return alStr(o)
	}
}

// Return base var name when `ins` is `(l.load (type i64) (var v) (i 3))` (`no-fa` also requires null facts & 1 dst), else nil.
func xaAirR8Load3Var(ins any, noFa any) any {
	as := xaAirInstArgs(ins)
	ds := xaAirInstDsts(ins)
	if (alEqual(xaAirR8Opstr(ins), "l.load") &&
		(xaListLen(as) == 3) &&
		(xaAirInstAttrs(ins) == nil) &&
		((!alTruthy(noFa)) || ((xaAirInstFacts(ins) == nil) && pairp(ds) && (alTail(ds) == nil))) &&
		alEq(xaAirVOpTag(nth(0, as)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(nth(0, as))), "i64") &&
		alEq(xaAirVOpTag(nth(1, as)), alSym("var")) &&
		alEqual(nth(2, as), []any{alSym("imm-i"), 3})) {
		return xaAirVOpArg1(nth(1, as))
	} else {
		return nil
	}
}

// Collect terminator edge arg lists targeting `hnm` (tagged `(pb . eargs)` when `pb >= 0`, else bare `eargs`).
func xaAirR8TermEdges(ops any, hnm any, pb int64, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		o := alHead(ops)
		tg := xaAirVOpTag(o)
		if (alEq(tg, alSym("blk-ref")) && alEqual(alStr(xaAirVOpArg1(o)), hnm)) {
			ea := xaAirVOpArg2(o)
			return xaAirR8TermEdges(
				alTail(ops),
				hnm,
				pb,
				alCons(func() any { if (pb >= 0) { return alCons(pb, ea) }; return ea }(), acc),
			)
		} else if alEq(tg, alSym("sw-arm")) {
			return xaAirR8TermEdges(alCons(nth(2, o), alTail(ops)), hnm, pb, acc)
		} else {
			return xaAirR8TermEdges(alTail(ops), hnm, pb, acc)
		}
	}
}

// Rename `blk` with pre-folded instructions `iv1`, suffix `sfx`, and attributes `nat`.
func xaAirR8RenBlk(blk any, iv1 any, vren any, bsetN any, sfx any, nat any) any {
	nis := xaAirR2uRenInsts(iv1, 0, alLen(iv1), vren, bsetN, "", "", sfx, nil)
	nps := xaAirR2uRenDsts(xaAirBlkParams(blk), vren, nil)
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
	return xaAirMkBlk(-1, alCat(alStr(xaAirBlkName(blk)), sfx), nps, nis, ntm, nat)
}

// Emit `z = l.zext i64 cvar; ok = l.and acc-ok z`, returning `(list okn next-id new-acc-is)`.
func xaAirR8EmitZand(cvar any, accOk any, id int64, vt any, accIs any) any {
	fz := xaAirOptFreshVar("_cd_z", id, vt)
	zn := alHead(fz)
	fa := xaAirOptFreshVar("_cd_a", alTail(fz), vt)
	an := alHead(fa)
	return []any{
		an,
		alTail(fa),
		alCons(xaAirR8Mk(an, "i64", "l.and", []any{[]any{alSym("var"), accOk}, []any{alSym("var"), zn}}), alCons(xaAirR8Mk(
			zn,
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), cvar}},
		), accIs)),
	}
}

// Allocate `n` fresh SSA names with prefix `pfx` against `vt`: returns `(names-list . next-id)`.
func xaAirR8FreshN(n int64, pfx any, id int64, vt any, acc any) any {
	if (n <= 0) {
		return alCons(reverse(acc), id)
	} else {
		f := xaAirOptFreshVar(pfx, id, vt)
		return xaAirR8FreshN(alWrap((n - 1)), pfx, alTail(f), vt, alCons(alHead(f), acc))
	}
}

// Build shared loop-analysis context `#(bi vt preds-m idom hm hdrs rn it def-m blocks nb pc)` for `r8us`/`r8cd`, else nil.
func xaAirR8LoopCtx(fn any, blocks []any, nb int64, needPc any) any {
	bi := xaAirFnBlkidx(fn)
	vt := xaAirFnValtbl(fn)
	pri := xaAirOptBlksPri(blocks, bi)
	predsM := nth(0, pri)
	rpo := nth(1, pri)
	idom := nth(2, pri)
	if ((!(xaListLen(rpo) == nb)) || alTruthy(xaAirOptRpoHasHcaseP(rpo, blocks))) {
		return nil
	} else {
		hm := xaAirOptLicmBackedges(rpo, blocks, bi, idom, map[any]any{})
		hdrs := xaAirOptLicmHeaders(rpo, hm, nil)
		if (hdrs == nil) {
			return nil
		} else {
			return []any{
				bi,
				vt,
				predsM,
				idom,
				hm,
				hdrs,
				xaAirOptBuildRpoNum(rpo, 0, map[any]any{}),
				xaAirDbpInstTgtsBlks(blocks, 0, nb, map[any]any{}),
				nth(
					0,
					xaAirR1ScanBlks(blocks, 0, nb, map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}),
				),
				blocks,
				nb,
				func() any { if alTruthy(needPc) { return xaAirOptLDpPredCounts(blocks, 0, nb, bi, map[any]any{}) }; return nil }(),
			}
		}
	}
}

// Compute `(list body pre ptm dset)` for unvisited non-cold loop header `h > 0` with unique clean preheader, else nil.
func xaAirR8HdrDset(h int64, cx []any, flag any, maxD int64) any {
	blocks := alVecRef(cx, 9)
	hat := xaAirBlkAttrs(alVecRef(blocks, h))
	if ((h <= 0) || alTruthy(xaAirVHasAttrP(hat, "cold")) || alTruthy(xaAirVHasAttrP(hat, flag))) {
		return nil
	} else {
		predsM := alVecRef(cx, 2)
		body := xaAirOptLicmBodyWl(
			alGet(alVecRef(cx, 4), h),
			alPut(map[any]any{}, h, true),
			predsM,
			alVecRef(cx, 6),
		)
		pre := xaAirR8usFindPre(alGet(predsM, h), body, -1)
		ptm := func() any { if (pre >= 0) { return xaAirBlkTerm(alVecRef(blocks, pre)) }; return nil }()
		if ((ptm == nil) || (!(xaAirTermAttrs(ptm) == nil))) {
			return nil
		} else {
			dsr := xaAirR3wgDomSet(
				blocks,
				0,
				alVecRef(cx, 10),
				h,
				alVecRef(cx, 3),
				alVecRef(cx, 7),
				map[any]any{},
				0,
			)
			if ((!(dsr == nil)) && (alTail(dsr) <= maxD)) {
				return []any{body, pre, ptm, alHead(dsr)}
			} else {
				return nil
			}
		}
	}
}

// Collect all live backedges `(pb . eargs)` targeting header `h` across `rpo`.
func xaAirKdSecBacks(rpo any, blocks []any, rn any, hr int64, hnm any, liveM any, acc any) any {
	if (rpo == nil) {
		return acc
	} else {
		pb := alHead(rpo)
		pr := xaAirOptRnGet(rn, pb)
		if ((!(alHas(liveM, pb))) || (pr == nil) || (pr < hr)) {
			return xaAirKdSecBacks(alTail(rpo), blocks, rn, hr, hnm, liveM, acc)
		} else {
			tm := xaAirBlkTerm(alVecRef(blocks, pb))
			return xaAirKdSecBacks(
				alTail(rpo),
				blocks,
				rn,
				hr,
				hnm,
				liveM,
				func() any { if (tm == nil) { return acc }; return xaAirR8TermEdges(xaAirTermArgs(tm), hnm, pb, acc) }(),
			)
		}
	}
}

// True when `h` dominates every live backedge source `pb` in `backs` (`h == 0` dominates all).
// local
func xaAirKdSecDomOkP(h int64, backs any, idom any) any {
	if ((backs == nil) || (h == 0)) {
		return true
	} else if (!(alTruthy(xaAirVDomP(h, alHead(alHead(backs)), idom)))) {
		return nil
	} else {
		return xaAirKdSecDomOkP(h, alTail(backs), idom)
	}
}

// Inspect backedge affine steps for param `(idx, pn)`; returns `(d-min . d-max)` or nil.
// local
func xaAirKdSecStep(backs any, idx int64, pn any, mulM any, dmin any, dmax any) any {
	if (backs == nil) {
		if (dmin == nil) {
			return nil
		} else {
			return alCons(dmin, dmax)
		}
	} else {
		ea := alTail(alHead(backs))
		if (idx >= xaListLen(ea)) {
			return nil
		} else {
			p := xaAirOptKdAffOf(nth(idx, ea), mulM)
			if ((p == nil) || (!(alEqual(alHead(p), pn))) || (alTail(p) < 0) || (alTail(p) > 1048576)) {
				return nil
			} else {
				d := alTail(p)
				return xaAirKdSecStep(
					alTail(backs),
					idx,
					pn,
					mulM,
					func() any { if ((dmin == nil) || (d < dmin)) { return d }; return dmin }(),
					func() any { if ((dmax == nil) || (d > dmax)) { return d }; return dmax }(),
				)
			}
		}
	}
}

// Find smallest verified max trip count `M` from any constant-positive-step primary IV of `h`.
// local
func xaAirKdSecTrips(params any, idx int64, fwdJ any, seenJ any, backs any, mulM any, best any) any {
	if ((params == nil) || (fwdJ == nil) || (seenJ == nil)) {
		return best
	} else {
		pn := xaAirVParamName(alHead(params))
		fj := alHead(fwdJ)
		sj := alHead(seenJ)
		st := func() any {
			if (pairp(fj) &&
				(alHead(fj) == alTail(fj)) &&
				pairp(sj) &&
				(alHead(sj) == alHead(fj)) &&
				(alTail(sj) >= alHead(fj))) {
				return xaAirKdSecStep(backs, idx, pn, mulM, nil, nil)
			} else {
				return nil
			}
		}()
		m := func() any {
			if (pairp(st) &&
				(alHead(st) > 0) &&
				(alHead(st) == alTail(st)) &&
				((alTail(sj) + alHead(st)) <= xaAirOptKdMax64())) {
				t0 := alDiv((alTail(sj) - alHead(fj)), alHead(st))
				if ((t0 >= 0) && (t0 <= 100000000)) {
					return t0
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		return xaAirKdSecTrips(
			alTail(params),
			alWrap((idx + 1)),
			alTail(fwdJ),
			alTail(seenJ),
			backs,
			mulM,
			func() any { if ((!(m == nil)) && ((best == nil) || (m < best))) { return m }; return best }(),
		)
	}
}

// Record tight secondary-IV bounds `p_k in [k0_lo, k0_hi + M * d_max]` for header `h` into `sec-m`.
// local
func xaAirKdSecFill(h int64, params any, idx int64, fwdJ any, seenJ any, backs any, mulM any, m any, secM any) any {
	if ((params == nil) || (fwdJ == nil)) {
		return secM
	} else {
		pn := xaAirVParamName(alHead(params))
		fj := alHead(fwdJ)
		sj := func() any { if pairp(seenJ) { return alHead(seenJ) }; return nil }()
		st := func() any { if pairp(fj) { return xaAirKdSecStep(backs, idx, pn, mulM, nil, nil) }; return nil }()
		nr := func() any {
			if (pairp(st) && (alTail(st) > 0)) {
				lo := alHead(fj)
				hi := (alTail(fj) + (m * alTail(st)))
				if ((lo >= (xaAirOptKdMin64() + 67108864)) && (hi <= (xaAirOptKdMax64() - 67108864))) {
					return xaAirOptKdMk(lo, hi)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		tighter := ((!(nr == nil)) && ((sj == nil) || (alTail(sj) > alTail(nr)) || (alHead(sj) < alHead(nr))))
		return xaAirKdSecFill(
			h,
			alTail(params),
			alWrap((idx + 1)),
			alTail(fwdJ),
			func() any { if pairp(seenJ) { return alTail(seenJ) }; return nil }(),
			backs,
			mulM,
			m,
			func() any { if alTruthy(tighter) { return alPut(secM, alCat(alStr(h), alCat("#", alStr(idx))), nr) }; return secM }(),
		)
	}
}

// Walk headers `hdrs` computing proven secondary-IV bounds from verified `wr1`.
// local
func xaAirKdSecHdrs(hdrs any, rpo any, blocks any, blkidx any, rn any, specM any, entrySeed any, liveM any, seenM any, pendM any, mulM any, idom any, acc any) any {
	if (hdrs == nil) {
		return acc
	} else {
		h := alHead(hdrs)
		blk := alVecRef(blocks, h)
		params := xaAirBlkParams(blk)
		seenJ := alGet(seenM, h)
		f0 := alGet(pendM, h)
		fedges := func() any { if ((h == 0) && (!(entrySeed == nil))) { return alCons(entrySeed, f0) }; return f0 }()
		ok0 := (pairp(params) &&
			pairp(seenJ) &&
			pairp(fedges) &&
			(!alTruthy(xaAirOptKbAnyTopP(fedges))) &&
			(!(alHas(specM, h))) &&
			(!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))))
		hr := func() any { if alTruthy(ok0) { return xaAirOptRnGet(rn, h) }; return nil }()
		backs := func() any { if (hr == nil) { return nil }; return xaAirKdSecBacks(rpo, blocks, rn, hr, alStr(xaAirBlkName(blk)), liveM, nil) }()
		idom1 := func() any { if (pairp(backs) && (h > 0) && (idom == nil)) { return nth(2, xaAirOptBlksPri(blocks, blkidx)) }; return idom }()
		if ((backs == nil) || (!(alTruthy(xaAirKdSecDomOkP(h, backs, idom1))))) {
			return xaAirKdSecHdrs(
				alTail(hdrs),
				rpo,
				blocks,
				blkidx,
				rn,
				specM,
				entrySeed,
				liveM,
				seenM,
				pendM,
				mulM,
				idom1,
				acc,
			)
		} else {
			fwdJ := xaAirOptKdJoinEdges(params, fedges, nil)
			m := xaAirKdSecTrips(params, 0, fwdJ, seenJ, backs, mulM, nil)
			return xaAirKdSecHdrs(
				alTail(hdrs),
				rpo,
				blocks,
				blkidx,
				rn,
				specM,
				entrySeed,
				liveM,
				seenM,
				pendM,
				mulM,
				idom1,
				func() any { if (m == nil) { return acc }; return xaAirKdSecFill(h, params, 0, fwdJ, seenJ, backs, mulM, m, acc) }(),
			)
		}
	}
}

// Entry point called by `xa-air-opt-kd-fn-seeded` after `wr1` converges to derive secondary-IV bounds.
func xaAirOptKdSecBounds(rpo any, blocks any, blkidx any, rn any, backM any, specM any, idom any, entrySeed any, wr1 any) any {
	return xaAirKdSecHdrs(
		mapKeys(backM),
		rpo,
		blocks,
		blkidx,
		rn,
		specM,
		entrySeed,
		nth(3, wr1),
		nth(4, wr1),
		nth(6, wr1),
		nth(8, wr1),
		idom,
		map[any]any{},
	)
}

// True when any block in `blks[b..nb)` still contains a direct self-`tailcall` to `nm`.
func xaAirKdHasSelfTcP(blks []any, b int64, nb int64, nm any) any {
	if (b >= nb) {
		return nil
	} else {
		tm := xaAirBlkTerm(alVecRef(blks, b))
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		tas := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
		if ((alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) &&
			pairp(tas) &&
			alEq(xaAirVOpTag(alHead(tas)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(tas))), nm)) {
			return true
		} else {
			return xaAirKdHasSelfTcP(blks, alWrap((b + 1)), nb, nm)
		}
	}
}

// Extract `(lo . hi)` tagged-bits (for `val (fix)`) or raw `i64` interval from parameter fact list `fs`, else nil.
func xaAirKdParamRngFact(ty any, fs any) any {
	if (fs == nil) {
		return nil
	} else if (pairp(alHead(fs)) &&
		alEqual(alStr(alHead(alHead(fs))), "range") &&
		pairp(alTail(alHead(fs))) &&
		pairp(alTail(alTail(alHead(fs))))) {
		lo := nth(1, alHead(fs))
		hi := nth(2, alHead(fs))
		if ((!numberp(lo)) || f64p(lo) || (!numberp(hi)) || f64p(hi) || (lo > hi)) {
			return nil
		} else if (alEqual(ty, "val") &&
			alTruthy(xaAirVHasFactP(fs, "fix")) &&
			(lo >= -1152921504606846976) &&
			(hi <= 1152921504606846975)) {
			return xaAirOptKdMk((lo * 8), (hi * 8))
		} else if alEqual(ty, "i64") {
			return xaAirOptKdMk(lo, hi)
		} else {
			return nil
		}
	} else {
		return xaAirKdParamRngFact(ty, alTail(fs))
	}
}

// Merge block-0 verified `(range lo hi)` parameter facts with optional caller seed tuple `tup`.
// local
func xaAirKdMergeB0Ps(ps any, tup any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		r0 := xaAirKdParamRngFact(alStr(xaAirVParamType(p)), xaAirVParamFacts(p))
		t0 := func() any { if pairp(tup) { return alHead(tup) }; return nil }()
		m := func() any {
			if (r0 == nil) {
				return t0
			} else if (t0 == nil) {
				return r0
			} else {
				return xaAirOptKdMeet(r0, t0)
			}
		}()
		return xaAirKdMergeB0Ps(
			alTail(ps),
			func() any { if pairp(tup) { return alTail(tup) }; return nil }(),
			alCons(m, acc),
		)
	}
}

// Build merged entry-seed interval tuple for block 0 of `fn` from `tup` and block-0 `(range ...)` facts.
func xaAirKdMergeB0Seed(fn any, tup any) any {
	blks := xaAirFnBlocks(fn)
	if (alLen(blks) == 0) {
		return tup
	} else {
		ps := xaAirBlkParams(alVecRef(blks, 0))
		if (ps == nil) {
			return nil
		} else {
			return xaAirKdMergeB0Ps(
				ps,
				func() any { if (pairp(tup) && (xaListLen(tup) == xaListLen(ps))) { return tup }; return nil }(),
				nil,
			)
		}
	}
}

// Match `(l.add`/`l.sub` `var imm)` step definition for `vn`, returning `(base . imm)` or nil.
// local
func xaAirKdModStepDef(vn any, defM any) any {
	ins := alGet(defM, vn)
	if (ins == nil) {
		return nil
	} else {
		op := xaAirR8Opstr(ins)
		as := xaAirInstArgs(ins)
		if ((alEqual(op, "l.add") || alEqual(op, "l.sub")) && pairp(as) && pairp(alTail(as))) {
			a0 := nth(0, as)
			a1 := nth(1, as)
			if (alEq(xaAirVOpTag(a0), alSym("var")) && alEq(xaAirVOpTag(a1), alSym("imm-i"))) {
				return alCons(xaAirVOpArg1(a0), xaAirVOpArg1(a1))
			} else if (alEqual(op, "l.add") &&
				alEq(xaAirVOpTag(a1), alSym("var")) &&
				alEq(xaAirVOpTag(a0), alSym("imm-i"))) {
				return alCons(xaAirVOpArg1(a1), xaAirVOpArg1(a0))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// True when every forward/back edge at slot `idx` preserves `0 (mod 8)` for `pn`.
// local
func xaAirKdParamMod8Edges(edges any, idx int64, pn any, defM any, valtbl any, isBack any) any {
	if (edges == nil) {
		return true
	} else if (idx >= xaListLen(alHead(edges))) {
		return nil
	} else {
		a := nth(idx, alHead(edges))
		tg := xaAirVOpTag(a)
		ok := func() any {
			if alTruthy(isBack) {
				return alAnd(
					alEq(tg, alSym("var")),
					func() any {
						return func() any {
							sd := xaAirKdModStepDef(xaAirVOpArg1(a), defM)
							return (pairp(sd) &&
								alEqual(alHead(sd), pn) &&
								numberp(alTail(sd)) &&
								(!f64p(alTail(sd))) &&
								(alMod(alTail(sd), 8) == 0))
						}()
					},
				)
			} else {
				return alOr(
					(alEq(tg, alSym("imm-i")) &&
						numberp(xaAirVOpArg1(a)) &&
						(!f64p(xaAirVOpArg1(a))) &&
						(alMod(xaAirVOpArg1(a), 8) == 0)),
					func() any {
						return alAnd(
							alEq(tg, alSym("var")),
							func() any {
								return xaAirOptTagsHasP(xaAirVValFacts(xaAirVOpArg1(a), valtbl), "fix")
							},
						)
					},
				)
			}
		}()
		if alTruthy(ok) {
			return xaAirKdParamMod8Edges(alTail(edges), idx, pn, defM, valtbl, isBack)
		} else {
			return nil
		}
	}
}

// Collect syntactic `(fwd-edges . back-edges)` targeting `hnm` across `rpo`.
// local
func xaAirKdMod8Collect(rpo any, blocks []any, rn any, hr int64, hnm any, fwd any, back any) any {
	if (rpo == nil) {
		return alCons(fwd, back)
	} else {
		b := alHead(rpo)
		tm := xaAirBlkTerm(alVecRef(blocks, b))
		br := xaAirOptRnGet(rn, b)
		if ((tm == nil) || (br == nil)) {
			return xaAirKdMod8Collect(alTail(rpo), blocks, rn, hr, hnm, fwd, back)
		} else {
			isB := (br >= hr)
			return xaAirKdMod8Collect(
				alTail(rpo),
				blocks,
				rn,
				hr,
				hnm,
				func() any { if alTruthy(isB) { return fwd }; return xaAirR8TermEdges(xaAirTermArgs(tm), hnm, -1, fwd) }(),
				func() any { if alTruthy(isB) { return xaAirR8TermEdges(xaAirTermArgs(tm), hnm, -1, back) }; return back }(),
			)
		}
	}
}

// Mark `i64` header params of `h` that are unconditionally `0 (mod 8)` into `acc`.
// local
func xaAirKdMod8Params(params any, idx int64, fwd any, back any, defM any, valtbl any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		p := alHead(params)
		pn := xaAirVParamName(p)
		ok := alAnd(
			alEqual(alStr(xaAirVParamType(p)), "i64"),
			func() any {
				return alAnd(
					xaAirKdParamMod8Edges(fwd, idx, pn, defM, valtbl, nil),
					func() any {
						return xaAirKdParamMod8Edges(back, idx, pn, defM, valtbl, true)
					},
				)
			},
		)
		return xaAirKdMod8Params(
			alTail(params),
			alWrap((idx + 1)),
			fwd,
			back,
			defM,
			valtbl,
			func() any { if alTruthy(ok) { return alPut(acc, alCat("m8:", pn), true) }; return acc }(),
		)
	}
}

// Scan all loop headers in `hdrs` for unconditionally `0 (mod 8)` unboxed `i64` IV parameters.
// local
func xaAirKdMod8Hdrs(hdrs any, rpo any, blocks []any, rn any, defM any, valtbl any, acc any) any {
	if (hdrs == nil) {
		return acc
	} else {
		h := alHead(hdrs)
		blk := alVecRef(blocks, h)
		ps := xaAirBlkParams(blk)
		hr := func() any { if ((h > 0) && pairp(ps)) { return xaAirOptRnGet(rn, h) }; return nil }()
		if (hr == nil) {
			return xaAirKdMod8Hdrs(alTail(hdrs), rpo, blocks, rn, defM, valtbl, acc)
		} else {
			fb := xaAirKdMod8Collect(rpo, blocks, rn, hr, alStr(xaAirBlkName(blk)), nil, nil)
			nacc := func() any { if (pairp(alHead(fb)) && pairp(alTail(fb))) { return xaAirKdMod8Params(ps, 0, alHead(fb), alTail(fb), defM, valtbl, acc) }; return acc }()
			return xaAirKdMod8Hdrs(alTail(hdrs), rpo, blocks, rn, defM, valtbl, nacc)
		}
	}
}

// Fast check: true when any non-entry header `h > 0` in `hdrs` carries an `i64` parameter.
// local
func xaAirKdHdrsHasI64P(hdrs any, ps any, blocks []any) bool {
	if pairp(ps) {
		if alEqual(alStr(xaAirVParamType(alHead(ps))), "i64") {
			return true
		} else {
			return xaAirKdHdrsHasI64P(hdrs, alTail(ps), blocks)
		}
	} else if (hdrs == nil) {
		return nil
	} else if (alHead(hdrs) > 0) {
		return xaAirKdHdrsHasI64P(alTail(hdrs), xaAirBlkParams(alVecRef(blocks, alHead(hdrs))), blocks)
	} else {
		return xaAirKdHdrsHasI64P(alTail(hdrs), nil, blocks)
	}
}

// Build `mod8-m` (`var -> t`) for unboxed `i64` loop-header IVs that are unconditionally multiples of 8.
func xaAirKdBuildMod8M(rpo any, blocks []any, rn any, backM any, valtbl any) any {
	hdrs := func() any { if (alLen(backM) == 0) { return nil }; return mapKeys(backM) }()
	if ((hdrs == nil) || (!(alTruthy(xaAirKdHdrsHasI64P(hdrs, nil, blocks))))) {
		return map[any]any{}
	} else {
		return xaAirKdMod8Hdrs(
			hdrs,
			rpo,
			blocks,
			rn,
			nth(
				0,
				xaAirR1ScanBlks(
					blocks,
					0,
					alLen(blocks),
					map[any]any{},
					map[any]any{},
					map[any]any{},
					map[any]any{},
				),
			),
			valtbl,
			map[any]any{},
		)
	}
}

// Stamp converged KD `(range lo hi)` facts onto `val (fix)` loop-header params for downstream `dom-prop`.
// local
func xaAirKdStampPs(ps any, vals any, acc any, chg any) any {
	if ((ps == nil) || (vals == nil)) {
		return alCons(reverse(xaRevPrepend(ps, acc)), chg)
	} else {
		p := alHead(ps)
		rv := alHead(vals)
		fs := xaAirVParamFacts(p)
		ok := alAnd(
			pairp(rv),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirVParamType(p)), "val"),
					func() any {
						return alAnd(xaAirVHasFactP(fs, "fix"), func() any { return (xaAirKdParamRngFact("val", fs) == nil) })
					},
				)
			},
		)
		lo0 := func() any { if alTruthy(ok) { return alHead(rv) }; return 0 }()
		hi0 := func() any { if alTruthy(ok) { return alTail(rv) }; return 0 }()
		lo := func() any { if alTruthy(ok) { return func() any { if ((lo0 < 0) && (!(alMod(lo0, 8) == 0))) { return (alDiv(lo0, 8) - 1) }; return alDiv(lo0, 8) }() }; return 0 }()
		hi := func() any { if alTruthy(ok) { return func() any { if ((hi0 > 0) && (!(alMod(hi0, 8) == 0))) { return (alDiv(hi0, 8) + 1) }; return alDiv(hi0, 8) }() }; return 0 }()
		addP := alAnd(
			ok,
			func() any {
				return ((lo <= hi) &&
					(lo >= -1152921504606846976) &&
					(hi <= 1152921504606846975) &&
					((lo > -1152921504606846976) || (hi < 1152921504606846975)))
			},
		)
		np := func() any { if alTruthy(addP) { return []any{xaAirVParamName(p), xaAirVParamType(p), alCons([]any{"range", lo, hi}, fs)} }; return p }()
		return xaAirKdStampPs(alTail(ps), alTail(vals), alCons(np, acc), alOr(chg, func() any { return addP }))
	}
}

// Build initial `blks-m` stamping proven `(range ...)` facts onto non-entry loop headers `h > 0`.
func xaAirKdStampHdrRngs(hdrs any, blocks []any, seenM any, blksM any) any {
	if (hdrs == nil) {
		return blksM
	} else {
		h := alHead(hdrs)
		blk := alVecRef(blocks, h)
		vals := alGet(seenM, h)
		if ((h <= 0) || (vals == nil) || alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler"))) {
			return xaAirKdStampHdrRngs(alTail(hdrs), blocks, seenM, blksM)
		} else {
			pr := xaAirKdStampPs(xaAirBlkParams(blk), vals, nil, nil)
			return xaAirKdStampHdrRngs(
				alTail(hdrs),
				blocks,
				seenM,
				func() any {
					if alTruthy(alTail(pr)) {
						return alPut(blksM, h, xaAirMkBlk(
							xaAirBlkId(blk),
							xaAirBlkName(blk),
							alHead(pr),
							xaAirBlkInsts(blk),
							xaAirBlkTerm(blk),
							xaAirBlkAttrs(blk),
						))
					} else {
						return blksM
					}
				}(),
			)
		}
	}
}

