// [Alien pure view (go) | 256 fns, 0 structs | 0 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Apply one script step `(round rule a b)` to ref through its checked applier, returning the new ref or 'fail. A step
// of a later round first discards the cached analysis, so every round re-proves on a fresh post-fixpoint.
func xaBeLeafUbStep(ref any, step any) any {
	rnd := nth(0, step)
	rule := nth(1, step)
	a := nth(2, step)
	b := nth(3, step)
	ref0 := func() any {
		r0 := func() any { if (rnd > alGet(ref, "round")) { return xaBeLeafRwDirty(alPut(ref, "round", rnd)) }; return ref }()
		if (alEq(rule, alSym("r6")) || (alGet(r0, "r6-an") == nil)) {
			return r0
		} else {
			return alPut(alPut(r0, "r6-an", nil), "r6-tch", nil)
		}
	}()
	if (rnd < alGet(ref, "round")) {
		return alSym("fail")
	} else if alEq(rule, alSym("r0")) {
		return xaBeLeafRwR0(ref0, a)
	} else if alEq(rule, alSym("r1")) {
		return xaBeLeafRwR1(ref0, a)
	} else if alEq(rule, alSym("r1b")) {
		return xaBeLeafRwR1b(ref0, a)
	} else if alEq(rule, alSym("r1bt")) {
		return xaBeLeafRwR1bt(ref0, a)
	} else if alEq(rule, alSym("r2")) {
		return xaBeLeafRwR2(ref0, a)
	} else if alEq(rule, alSym("r2z")) {
		return xaBeLeafRwR2z(ref0, a)
	} else if alEq(rule, alSym("r3")) {
		return xaBeLeafRwR3(ref0, a)
	} else if alEq(rule, alSym("r3w")) {
		return xaBeLeafRwR3w(ref0, a)
	} else if alEq(rule, alSym("r5")) {
		return xaBeLeafRwR5(ref0, a)
	} else if alEq(rule, alSym("r5u")) {
		return xaBeLeafRwR5u(ref0, a)
	} else if alEq(rule, alSym("r5u64")) {
		return xaBeLeafRwR5u64(ref0)
	} else if alEq(rule, alSym("r5u64a")) {
		return xaBeLeafRwR5u64a(ref0)
	} else if alEq(rule, alSym("r5f")) {
		return xaBeLeafRwR5f(ref0)
	} else if alEq(rule, alSym("r5s")) {
		return xaBeLeafRwR5s(ref0, a)
	} else if alEq(rule, alSym("r5a")) {
		return xaBeLeafRwR5a(ref0, a)
	} else if alEq(rule, alSym("r6")) {
		return xaBeLeafRwR6(ref0, a)
	} else if alEq(rule, alSym("r6final")) {
		return xaBeLeafRwR6Final(ref0)
	} else if alEq(rule, alSym("r7")) {
		return xaBeLeafRwR7(ref0, a)
	} else if alEq(rule, alSym("r7b")) {
		return xaBeLeafRwR7b(ref0)
	} else if alEq(rule, alSym("r8")) {
		return xaBeLeafRwR8(ref0, a)
	} else if alEq(rule, alSym("r8nc")) {
		return xaBeLeafRwR8nc(ref0, a)
	} else if alEq(rule, alSym("r8edge")) {
		return xaBeLeafRwR8edge(ref0, a, b)
	} else if alEq(rule, alSym("r8e")) {
		return xaBeLeafRwR8e(ref0, a)
	} else if alEq(rule, alSym("r8ncro")) {
		return xaBeLeafRwR8ncRo(ref0, a)
	} else if alEq(rule, alSym("r9g")) {
		return xaBeLeafRwR9g(ref0, a)
	} else if alEq(rule, alSym("r9")) {
		return xaBeLeafRwR9(ref0, a)
	} else if alEq(rule, alSym("r10")) {
		return xaBeLeafRwR10(ref0, a)
	} else if alEq(rule, alSym("r10p")) {
		return xaBeLeafRwR10p(ref0, a, b)
	} else if alEq(rule, alSym("r10s")) {
		return xaBeLeafRwR10s(ref0, a)
	} else if alEq(rule, alSym("r10m")) {
		return xaBeLeafRwR10m(ref0, a)
	} else if alEq(rule, alSym("r11u")) {
		return xaBeLeafRwR11U64(ref0, a)
	} else if alEq(rule, alSym("r11b")) {
		return xaBeLeafRwR11Bool(ref0, a)
	} else if alEq(rule, alSym("r11bj")) {
		return xaBeLeafRwR11BoolJoint(ref0)
	} else if alEq(rule, alSym("r11f")) {
		return xaBeLeafRwR11F64(ref0)
	} else if alEq(rule, alSym("r11p")) {
		return xaBeLeafRwR11Ptr(ref0, a)
	} else if alEq(rule, alSym("r16")) {
		return xaBeLeafRwR16(ref0, a)
	} else if alEq(rule, alSym("r12")) {
		return xaBeLeafRwR12Opt(ref0, a, nil)
	} else if alEq(rule, alSym("r12g")) {
		return xaBeLeafRwR12Opt(ref0, a, true)
	} else if alEq(rule, alSym("r12w")) {
		return xaBeLeafRwDirty(ref0)
	} else if alEq(rule, alSym("r13")) {
		return xaBeLeafRwR13(ref0, a)
	} else if alEq(rule, alSym("r14")) {
		return xaBeLeafRwR14(ref0, a)
	} else if alEq(rule, alSym("r15")) {
		return xaBeLeafRwR15(ref0, a)
	} else if alEq(rule, alSym("r17")) {
		return xaBeLeafRwR17(ref0, a)
	} else {
		return alSym("fail")
	}
}

// Search state `(ref script-rev applied-p budget)`: try step while budget > 0; on success record it.
func xaBeLeafUbTry(s any, step any) any {
	rem := nth(3, s)
	if (rem <= 0) {
		return s
	} else {
		r := xaBeLeafUbStep(nth(0, s), step)
		if alEq(r, alSym("fail")) {
			return []any{nth(0, s), nth(1, s), nth(2, s), alWrap((rem - 1))}
		} else {
			return []any{r, alCons(step, nth(1, s)), true, alWrap((rem - 1))}
		}
	}
}

// Try `(rnd rule x)` for every x of xs, stopping early if the global work budget is exhausted.
func xaBeLeafUbTryEach(s any, rnd any, rule any, xs any) any {
	if ((xs == nil) || (nth(3, s) <= 0)) {
		return s
	} else {
		return xaBeLeafUbTryEach(xaBeLeafUbTry(s, []any{rnd, rule, alHead(xs)}), rnd, rule, alTail(xs))
	}
}

// xa-be-leaf-ub-try-each that also stops once the clone exceeds the post-unbox block cap: each checked R6 return adds
// blocks and no later finish pass removes any, so such a clone can only decline and further analysis is wasted.
func xaBeLeafUbTryEachCapped(s any, rnd any, rule any, xs any) any {
	if ((xs == nil) ||
		(nth(3, s) <= 0) ||
		(xaListLen(alGet(nth(0, s), "order")) > xaBeLeafUbMaxBlks())) {
		return s
	} else {
		return xaBeLeafUbTryEachCapped(xaBeLeafUbTry(s, []any{rnd, rule, alHead(xs)}), rnd, rule, alTail(xs))
	}
}

// Blocks of ref carrying `cold` with at least two incoming references (Step 3b candidates; O(N) via `pc`).
func xaBeLeafUbSharedCold(ref any, ns any) any {
	return xaBeLeafUbSharedColdAcc(ref, ns, xaBeLeafRwPredCounts(ref), nil)
}

func xaBeLeafUbSharedColdAcc(ref any, ns any, pc any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else if (alHas(pc, alHead(ns)) &&
		(alGet(pc, alHead(ns)) >= 2) &&
		alTruthy(xaBeLeafRwColdP(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return xaBeLeafUbSharedColdAcc(ref, alTail(ns), pc, alCons(alHead(ns), acc))
	} else {
		return xaBeLeafUbSharedColdAcc(ref, alTail(ns), pc, acc)
	}
}

// Names of blocks of ref ending in `br` / `ret`, and of cold-or-trap blocks.
func xaBeLeafUbBlksByTop(ref any, ns any, top any) any {
	return xaBeLeafUbBlksByTopAcc(ref, ns, top, nil)
}

func xaBeLeafUbBlksByTopAcc(ref any, ns any, top any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else if alEqual(xaBeLeafRwTop(xaBeLeafRwBlk(ref, alHead(ns))), top) {
		return xaBeLeafUbBlksByTopAcc(ref, alTail(ns), top, alCons(alHead(ns), acc))
	} else {
		return xaBeLeafUbBlksByTopAcc(ref, alTail(ns), top, acc)
	}
}

// True when `ref` has at least one static 64-bit BigInt constant in `[-2^63, 2^64 - 1]` (candidate for `R5u64a`).
func xaBeLeafUbHasU64BigP(ref any) any {
	return xaBeLeafUbHasU64BigKs(alGet(ref, "bigs"), mapKeys(alGet(ref, "bigs")))
}

func xaBeLeafUbHasU64BigKs(bm any, ks any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(func() any {
		bv := alGet(bm, alHead(ks))
		return (numberp(bv) && (bv >= -9223372036854775808) && (bv <= alBigInt("18446744073709551615")))
	}()) {
		return true
	} else {
		return xaBeLeafUbHasU64BigKs(bm, alTail(ks))
	}
}

// True when block `b` contains a fresh `l.alloc`, static 64-bit BigInt constant, or 64-bit arithmetic fallback on a
// BigInt/u64 carrier that `R5s`/`R5u64a` may lower once ordinary cold fallbacks and error arms are pruned first.
func xaBeLeafUbDeferR8U64P(ref any, b any) any {
	return xaBeLeafUbDeferIsP(ref, xaBeLeafRbInsts(b), xaBeLeafUbHasU64BigP(ref))
}

func xaBeLeafUbDeferIsP(ref any, is any, hasBigs any) any {
	if (is == nil) {
		return nil
	} else if alTruthy(func() any {
		i := alHead(is)
		op := xaBeLeafRwOp(i)
		rs := xaBeLeafRwRtSym(i)
		a0 := func() any { if alEqual(op, "h.const") { return xaBeLeafRwArg(i, 0) }; return nil }()
		return alOr(
			alEqual(op, "l.alloc"),
			func() any {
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
													xaBeLeafRwR17SymP(rs),
													func() any {
														return alAnd(
															hasBigs,
															func() any {
																return alOr(
																	alAnd(
																		pairp(a0),
																		func() any {
																			return alAnd(
																				alEq(alHead(a0), alSym("imm-data")),
																				func() any {
																					return func() any {
																						bv := alGet(alGet(ref, "bigs"), alStr(nth(1, a0)))
																						return (numberp(bv) && (bv >= -9223372036854775808) && (bv <= alBigInt("18446744073709551615")))
																					}()
																				},
																			)
																		},
																	),
																	func() any {
																		return alAnd(
																			(alEqual(rs, "rt_div2") ||
																				alEqual(rs, "rt_sub2") ||
																				alEqual(rs, "rt_mul2") ||
																				alEqual(rs, "rt_add2")),
																			func() any {
																				return alAnd(
																					(xaListLen(xaAirInstArgs(i)) == 3),
																					func() any {
																						return alOr(
																							xaBeLeafRwR5u64aBig(ref, xaBeLeafRwVname(xaBeLeafRwArg(i, 1))),
																							func() any {
																								return xaBeLeafRwR5u64aBig(ref, xaBeLeafRwVname(xaBeLeafRwArg(i, 2)))
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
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
		return true
	} else {
		return xaBeLeafUbDeferIsP(ref, alTail(is), hasBigs)
	}
}

func xaBeLeafUbBailCandsTch(ref any, ns any, tch any, acc any) any {
	all := xaBeLeafUbBailCandsRaw(ref, ns, tch, nil)
	nonDef := xaBeLeafUbR8ncNondef(ref, all, nil)
	if pairp(nonDef) {
		return alCons(true, nonDef)
	} else {
		return alCons(nil, nil)
	}
}

func xaBeLeafUbBailCandsRaw(ref any, ns any, tch any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else if alTruthy(func() any {
		b := xaBeLeafRwBlk(ref, alHead(ns))
		return alAnd(
			(!(alHas(tch, alHead(ns)))),
			func() any {
				return alAnd(
					(!alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))),
					func() any {
						return alAnd(
							alOr(xaBeLeafRwColdP(b), func() any { return alEqual(xaBeLeafRwTop(b), "trap") }),
							func() any {
								return xaBeLeafRwR8BodyOkP(ref, b)
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeLeafUbBailCandsRaw(ref, alTail(ns), tch, alCons(alHead(ns), acc))
	} else {
		return xaBeLeafUbBailCandsRaw(ref, alTail(ns), tch, acc)
	}
}

// Iterate R8 bailouts within the current round, refreshing conservative `tch` (reusing cached `an`, zero extra
// `iv-analyze` calls) whenever bailing cold blocks remove outgoing edges that un-touch downstream cold blocks;
// yields back to the next round once non-deferred cold blocks finish and only deferred BigInt/alloc blocks remain.
func xaBeLeafUbBailStep(s any, r any) any {
	return xaBeLeafUbBailFix(s, r, 64, nil)
}

func xaBeLeafUbBailFix(s any, r any, fuel any, didNondef any) any {
	if ((fuel <= 0) || (nth(3, s) <= 0)) {
		return s
	} else {
		ref0 := func() any { if alTruthy(alGet(nth(0, s), "tch-stale")) { return alPut(alPut(nth(0, s), "tch", nil), "tch-stale", nil) }; return nth(0, s) }()
		rt := xaBeLeafRwTouchedRes(ref0)
		ref1 := alHead(rt)
		tch := alTail(rt)
		cr := xaBeLeafUbBailCandsTch(ref1, alGet(ref1, "order"), tch, nil)
		ndP := alHead(cr)
		cs := alTail(cr)
		if ((cs == nil) || (alTruthy(didNondef) && (!alTruthy(ndP)))) {
			return []any{ref1, nth(1, s), nth(2, s), nth(3, s)}
		} else {
			s1 := xaBeLeafUbTryEach([]any{ref1, nth(1, s), nil, nth(3, s)}, r, alSym("r8"), cs)
			s2 := []any{nth(0, s1), nth(1, s1), alOr(nth(2, s), func() any { return nth(2, s1) }), nth(3, s1)}
			over := (xaBeLeafUbCountBails(nth(0, s2), alGet(nth(0, s2), "order"), 0) >= 96)
			if ((!(alTruthy(nth(2, s1)))) || alTruthy(over) || (!(alTruthy(alGet(nth(0, s2), "tch-stale"))))) {
				return s2
			} else {
				return xaBeLeafUbBailFix(s2, r, alWrap((fuel - 1)), alOr(didNondef, func() any { return ndP }))
			}
		}
	}
}

// O(N) candidate pre-filters for R3, R3w, R5u, R7b, R5f (avoiding full-graph failed applier scans per round).
func xaBeLeafUbHasRtsymP(ref any, ns any, syms any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafUbIsRtsymP(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), syms)) {
		return true
	} else {
		return xaBeLeafUbHasRtsymP(ref, alTail(ns), syms)
	}
}

func xaBeLeafUbIsRtsymP(is any, syms any) any {
	if (is == nil) {
		return nil
	} else if alTruthy(xaBeX64LeafInP(xaBeLeafRwRtSym(alHead(is)), syms)) {
		return true
	} else {
		return xaBeLeafUbIsRtsymP(alTail(is), syms)
	}
}

func xaBeLeafUbR3Cands(ref any) any {
	if (!(alTruthy(xaBeLeafUbHasRtsymP(
		ref,
		alGet(ref, "order"),
		[]any{"rt_ffi_read_i64", "rt_ffi_read_u64_be", "rt_i64_to_val"},
	)))) {
		return nil
	} else {
		return xaBeLeafUbR3CandsAcc(ref, alGet(ref, "order"), xaBeLeafRwPredCounts(ref), nil)
	}
}

func xaBeLeafUbR3CandsAcc(ref any, ns any, pc any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else if (alHas(pc, alHead(ns)) &&
		(alGet(pc, alHead(ns)) == 2) &&
		(xaListLen(xaBeLeafRbParams(xaBeLeafRwBlk(ref, alHead(ns)))) == 1)) {
		return xaBeLeafUbR3CandsAcc(ref, alTail(ns), pc, alCons(alHead(ns), acc))
	} else {
		return xaBeLeafUbR3CandsAcc(ref, alTail(ns), pc, acc)
	}
}

func xaBeLeafUbR3wCands(ref any) any {
	ord := alGet(ref, "order")
	if ((ord == nil) ||
		(!(alTruthy(xaBeLeafUbHasRtsymP(ref, ord, []any{"rt_ffi_write_i64", "rt_ffi_write_u64_be"}))))) {
		return nil
	} else {
		return xaBeLeafUbR3wCandsAcc(ref, alTail(ord), xaBeLeafRwPredCounts(ref), nil)
	}
}

func xaBeLeafUbR3wCandsAcc(ref any, ns any, pc any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else if alTruthy(func() any {
		b := xaBeLeafRwBlk(ref, alHead(ns))
		return (alHas(pc, alHead(ns)) &&
			(alGet(pc, alHead(ns)) == 1) &&
			(xaBeLeafRbParams(b) == nil) &&
			(!(xaBeLeafRwR3wOnlyStore(xaBeLeafRbInsts(b), nil) == nil)))
	}()) {
		return xaBeLeafUbR3wCandsAcc(ref, alTail(ns), pc, alCons(alHead(ns), acc))
	} else {
		return xaBeLeafUbR3wCandsAcc(ref, alTail(ns), pc, acc)
	}
}

func xaBeLeafUbR5uCands(ref any, ns any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbR5uCands(
			ref,
			alTail(ns),
			xaBeLeafUbR5uIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), acc),
		)
	}
}

func xaBeLeafUbR5uIs(is any, acc any) any {
	if (is == nil) {
		return acc
	} else if (alTruthy(xaBeLeafRwU64BoxSymP(xaBeLeafRwRtSym(alHead(is)))) &&
		alEqual(xaBeLeafRwDty(alHead(is)), "val")) {
		return xaBeLeafUbR5uIs(alTail(is), alCons(xaBeLeafRwD0(alHead(is)), acc))
	} else {
		return xaBeLeafUbR5uIs(alTail(is), acc)
	}
}

func xaBeLeafUbHasBoolSeedP(ref any) any {
	return alOr(
		(mapp(alGet(ref, "vb")) && (alLen(alGet(ref, "vb")) > 0)),
		func() any {
			return xaBeLeafUbHasBconstNs(ref, alGet(ref, "order"))
		},
	)
}

func xaBeLeafUbHasBconstNs(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafUbHasBconstIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return true
	} else {
		return xaBeLeafUbHasBconstNs(ref, alTail(ns))
	}
}

func xaBeLeafUbHasBconstIs(is any) any {
	if (is == nil) {
		return nil
	} else if (alEqual(xaBeLeafRwOp(alHead(is)), "h.const") &&
		(alEqual(xaBeLeafRwArg(alHead(is), 0), []any{alSym("imm-t")}) ||
			alEqual(xaBeLeafRwArg(alHead(is), 0), []any{alSym("imm-nil")}))) {
		return true
	} else {
		return xaBeLeafUbHasBconstIs(alTail(is))
	}
}

func xaBeLeafUbHasF64BoxP(ref any) any {
	return alOr(
		(mapp(alGet(ref, "f64s")) && (alLen(alGet(ref, "f64s")) > 0)),
		func() any {
			return xaBeLeafUbHasFboxNs(ref, alGet(ref, "order"))
		},
	)
}

func xaBeLeafUbHasFboxNs(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafUbHasFboxIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return true
	} else {
		return xaBeLeafUbHasFboxNs(ref, alTail(ns))
	}
}

func xaBeLeafUbHasFboxIs(is any) any {
	if (is == nil) {
		return nil
	} else if (alEqual(xaBeLeafRwRtSym(alHead(is)), "rt_f64_box") ||
		(alEqual(xaBeLeafRwOp(alHead(is)), "l.alloc") &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(alHead(is), 0), 16)) &&
			alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(alHead(is), 1), 4312)))) {
		return true
	} else {
		return xaBeLeafUbHasFboxIs(alTail(is))
	}
}

// Destinations of every `val` select (R7 candidates) and every division (R9 candidates).
func xaBeLeafUbInstsWhere(ref any, ns any, ops any, ty any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbInstsWhere(
			ref,
			alTail(ns),
			ops,
			ty,
			xaBeLeafUbIw(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), ops, ty, acc),
		)
	}
}

func xaBeLeafUbIw(is any, ops any, ty any, acc any) any {
	if (is == nil) {
		return acc
	} else if (alTruthy(member(xaBeLeafRwOp(alHead(is)), ops)) &&
		((ty == nil) || alEqual(xaBeLeafRwDty(alHead(is)), ty))) {
		return xaBeLeafUbIw(alTail(is), ops, ty, alCons(xaBeLeafRwD0(alHead(is)), acc))
	} else {
		return xaBeLeafUbIw(alTail(is), ops, ty, acc)
	}
}

// Unused parameters `(blk . j)` of non-entry blocks (R10p all-edge prune candidates), highest index first, via O(1) `uc`.
func xaBeLeafUbDeadParams(ref any, ns any, acc any) any {
	return xaBeLeafUbDeadParamsUc(ref, ns, xaBeLeafRwUseCounts(ref), acc)
}

func xaBeLeafUbDeadParamsUc(ref any, ns any, uc any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		return xaBeLeafUbDeadParamsUc(
			ref,
			alTail(ns),
			uc,
			xaBeLeafUbDp(uc, alHead(ns), xaBeLeafRbParams(xaBeLeafRwBlk(ref, alHead(ns))), 0, acc),
		)
	}
}

func xaBeLeafUbDp(uc any, bn any, ps any, j any, acc any) any {
	if (ps == nil) {
		return acc
	} else if (!(alHas(uc, alHead(alHead(ps))))) {
		return xaBeLeafUbDp(uc, bn, alTail(ps), alWrap((j + 1)), alCons(alCons(bn, j), acc))
	} else {
		return xaBeLeafUbDp(uc, bn, alTail(ps), alWrap((j + 1)), acc)
	}
}

func xaBeLeafUbTryDps(s any, rnd any, dps any) any {
	if ((dps == nil) || (nth(3, s) <= 0)) {
		return s
	} else {
		return xaBeLeafUbTryDps(
			xaBeLeafUbTry(s, []any{rnd, alSym("r10p"), alHead(alHead(dps)), alTail(alHead(dps))}),
			rnd,
			alTail(dps),
		)
	}
}

// Collect dead pure instruction destination names in reverse order using the incremental `uc` map.
func xaBeLeafUbDeadDsts(ref any) any {
	return xaBeLeafUbDdBlks(ref, alGet(ref, "order"), xaBeLeafRwUseCounts(ref), nil)
}

func xaBeLeafUbDdBlks(ref any, ns any, uc any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		return xaBeLeafUbDdBlks(
			ref,
			alTail(ns),
			uc,
			xaBeLeafUbDdIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), uc, acc),
		)
	}
}

func xaBeLeafUbDdIs(is any, uc any, acc any) any {
	if (is == nil) {
		return acc
	} else if (alTruthy(xaBeLeafRwPureP(alHead(is))) &&
		alTruthy(xaBeLeafUbDdAllZeroP(xaAirInstDsts(alHead(is)), uc)) &&
		alTruthy(xaBeLeafRwD0(alHead(is)))) {
		return xaBeLeafUbDdIs(alTail(is), uc, alCons(xaBeLeafRwD0(alHead(is)), acc))
	} else {
		return xaBeLeafUbDdIs(alTail(is), uc, acc)
	}
}

func xaBeLeafUbDdAllZeroP(ds any, uc any) any {
	if (ds == nil) {
		return true
	} else if alHas(uc, xaAirVDstName(alHead(ds))) {
		return nil
	} else {
		return xaBeLeafUbDdAllZeroP(alTail(ds), uc)
	}
}

// R10 to a fixpoint over every dead pure instruction: index lookups (`defm`/`uc`/`useb`) are O(1), while
// `xa-be-leaf-rw-del-def` / `xa-be-leaf-rw-rm-inst` scans and rebuilds the block's instruction-list prefix
// (O(I) per deletion, so up to O(I^2) for I dead defs in one block).
func xaBeLeafUbDce(s any, rnd any, fuel any) any {
	ds := func() any { if (nth(3, s) <= 0) { return nil }; return xaBeLeafUbDeadDsts(nth(0, s)) }()
	s1 := func() any { if (ds == nil) { return []any{nth(0, s), nth(1, s), nil, nth(3, s)} }; return xaBeLeafUbTryEach([]any{nth(0, s), nth(1, s), nil, nth(3, s)}, rnd, alSym("r10"), ds) }()
	if ((!(alTruthy(nth(2, s1)))) || (fuel <= 0) || (nth(3, s1) <= 0)) {
		return []any{nth(0, s1), nth(1, s1), alOr(nth(2, s), func() any { return nth(2, s1) }), nth(3, s1)}
	} else {
		return xaBeLeafUbDce([]any{nth(0, s1), nth(1, s1), true, nth(3, s1)}, rnd, alWrap((fuel - 1)))
	}
}

// Phase 0 (Steps 3b, 3a, R11 carriers): split shared cold blocks, try each parameter carrier, the joint `raw-bool`
// and `raw-f64` batches, the I1 sandbox folds (both `br` and loop-versioning `l.zext`), and box-only R5f.
func xaBeLeafUbPhase0(s any) any {
	ref := nth(0, s)
	s1 := xaBeLeafUbTryEach(s, 0, alSym("r0"), xaBeLeafUbSharedCold(ref, alGet(ref, "order")))
	s2 := xaBeLeafUbCarriers(s1, 0, alGet(nth(0, s1), "params"))
	s2b := func() any { if pairp(xaBeLeafRwPendingBool(nth(0, s2), alGet(nth(0, s2), "params"))) { return xaBeLeafUbTry(s2, []any{0, alSym("r11bj")}) }; return s2 }()
	s3 := func() any { if pairp(xaBeLeafRwPendingF64(nth(0, s2b), alGet(nth(0, s2b), "params"))) { return xaBeLeafUbTry(s2b, []any{0, alSym("r11f")}) }; return s2b }()
	s4 := xaBeLeafUbTryEach(
		s3,
		0,
		alSym("r2"),
		xaBeLeafUbBlksByTop(nth(0, s3), alGet(nth(0, s3), "order"), "br"),
	)
	s4z := xaBeLeafUbTryEach(
		s4,
		0,
		alSym("r2z"),
		xaBeLeafUbInstsWhere(nth(0, s4), alGet(nth(0, s4), "order"), []any{"l.zext"}, "i64", nil),
	)
	if alTruthy(xaBeLeafUbHasF64BoxP(nth(0, s4z))) {
		return xaBeLeafUbTry(s4z, []any{0, alSym("r5f")})
	} else {
		return s4z
	}
}

func xaBeLeafUbCarriers(s any, r any, ps any) any {
	if ((ps == nil) || (nth(3, s) <= 0)) {
		return s
	} else {
		pn := alHead(alHead(ps))
		tg := alGet(alGet(nth(0, s), "tags"), pn)
		return xaBeLeafUbCarriers(
			func() any {
				if alEqual(tg, "val-bool-pending") {
					return xaBeLeafUbTry(s, []any{r, alSym("r11b"), pn})
				} else if (alEqual(tg, "tagged-60-unsigned") || alEqual(tg, "tagged-61-signed")) {
					return xaBeLeafUbTry(s, []any{r, alSym("r11u"), pn})
				} else {
					return s
				}
			}(),
			r,
			alTail(ps),
		)
	}
}

// Warm the cached analysis of search state s once (so failed `try` steps never discard `an` and re-run `iv-analyze`).
func xaBeLeafUbWarm(s any) any {
	return []any{alHead(xaBeLeafRwAn(nth(0, s))), nth(1, s), nth(2, s), nth(3, s)}
}

// Precompute once per round the set of `br` blocks `tn` that are the SOLE surviving W2 nonzero witness for some
// reachable integer division in `ref` AND whose failing edge targets a cold block eligible for R8 bailout: R1 skips
// folding `tn` in the search so the 1-cycle zero-test survives for R9 and both MIR verifiers. Cost separates into
// `iv-analyze`, O(V) W2 index construction (`single-entry-p` fast-rejects multi-pred joins via `pc`), and per-division
// classification (`alias-src`, `idom` walks in `xa-be-leaf-iv-dom-p`, and cold-arm body checks).
func xaBeLeafUbKeepW2Map(ref any) any {
	if (!alTruthy(xaBeLeafRwHasDivP(ref))) {
		return map[any]any{}
	} else {
		ra := xaBeLeafRwAn(ref)
		ref1 := alHead(ra)
		an := alTail(ra)
		if alEq(an, alSym("fail")) {
			return map[any]any{}
		} else {
			return xaBeLeafUbKw2Blks(ref1, an, xaBeLeafRwW2Index(ref1, an), alGet(ref1, "order"), map[any]any{})
		}
	}
}

func xaBeLeafUbKw2Blks(ref any, an any, wm any, ns any, km any) any {
	if (ns == nil) {
		return km
	} else {
		return xaBeLeafUbKw2Blks(
			ref,
			an,
			wm,
			alTail(ns),
			xaBeLeafUbKw2Is(ref, an, wm, alHead(ns), xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), km),
		)
	}
}

func xaBeLeafUbKw2Is(ref any, an any, wm any, dbn any, is any, km any) any {
	if (is == nil) {
		return km
	} else {
		i := alHead(is)
		op := xaBeLeafRwOp(i)
		dv := func() any {
			if ((alEqual(op, "l.sdiv") ||
					alEqual(op, "l.srem") ||
					alEqual(op, "l.udiv") ||
					alEqual(op, "l.urem")) &&
				alEqual(xaBeLeafRwDty(i), "i64")) {
				return xaBeLeafRwVname(xaBeLeafRwArg(i, 1))
			} else {
				return nil
			}
		}()
		dv0 := func() any { if alTruthy(dv) { return xaBeLeafRwAliasSrc(ref, dv, 8) }; return nil }()
		sole := func() any { if alTruthy(dv0) { return xaBeLeafRwW2SoleWm(ref, an, wm, dbn, dv0) }; return nil }()
		km1 := func() any { if (alTruthy(sole) && (!(alHas(km, sole))) && alTruthy(xaBeLeafUbKw2ArmOkP(ref, sole))) { return alPut(km, sole, true) }; return km }()
		return xaBeLeafUbKw2Is(ref, an, wm, dbn, alTail(is), km1)
	}
}

func xaBeLeafUbKw2ArmOkP(ref any, bn any) any {
	b := xaBeLeafRwBlk(ref, bn)
	ta := func() any { if (alTruthy(b) && alEqual(xaBeLeafRwTop(b), "br")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
	ci := func() any { if alTruthy(ta) { return xaBeLeafRwDinst(ref, xaBeLeafRwVname(alHead(ta))) }; return nil }()
	cm := xaBeLeafRwW2Cmp(ci)
	fsl := func() any { if alTruthy(cm) { return func() any { if (alTail(cm) == 1) { return 2 }; return 1 }() }; return nil }()
	fb := func() any { if alTruthy(fsl) { return xaBeLeafRwBlk(ref, nth(1, nth(fsl, ta))) }; return nil }()
	return alAnd(
		fb,
		func() any {
			return alAnd(
				xaBeLeafRwColdP(fb),
				func() any {
					return alOr(
						xaBeLeafRwBailTermP(xaBeLeafRbTerm(fb)),
						func() any {
							return xaBeLeafRwR8BodyOkP(ref, fb)
						},
					)
				},
			)
		},
	)
}

// Non-entry blocks with non-empty params and pred-count == 1 (R10s single-predecessor param elimination candidates).
func xaBeLeafUbSpBlks(ref any) any {
	return xaBeLeafUbSpLoop(ref, alTail(alGet(ref, "order")), xaBeLeafRwPredCounts(ref), nil)
}

func xaBeLeafUbSpLoop(ref any, ns any, pc any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		hit := (pairp(xaBeLeafRbParams(b)) && alHas(pc, bn) && (alGet(pc, bn) == 1))
		return xaBeLeafUbSpLoop(
			ref,
			alTail(ns),
			pc,
			func() any { if alTruthy(hit) { return alCons(bn, acc) }; return acc }(),
		)
	}
}

// One-pass collector returning `(r5a-cands . r17-cands)` for a round (skips `R17` when `ffi` cap is absent).
func xaBeLeafUbR5a17Cands(ref any, ns any, is any, ffiP any, a5 any, a17 any) any {
	if pairp(is) {
		if (!(alEqual(xaBeLeafRwOp(alHead(is)), "call.rt"))) {
			return xaBeLeafUbR5a17Cands(ref, ns, alTail(is), ffiP, a5, a17)
		} else {
			rs := xaBeLeafRwRtSym(alHead(is))
			if (alEqual(rs, "rt_b_u8_vec_make") ||
				alEqual(rs, "rt_b_i32_vec_make") ||
				alEqual(rs, "rt_b_i64_vec_make") ||
				alEqual(rs, "rt_b_f64_vec_make")) {
				return xaBeLeafUbR5a17Cands(ref, ns, alTail(is), ffiP, alCons(xaBeLeafRwD0(alHead(is)), a5), a17)
			} else if (alTruthy(ffiP) && alTruthy(xaBeLeafRwR17SymP(rs))) {
				return xaBeLeafUbR5a17Cands(ref, ns, alTail(is), ffiP, a5, alCons(xaBeLeafRwD0(alHead(is)), a17))
			} else {
				return xaBeLeafUbR5a17Cands(ref, ns, alTail(is), ffiP, a5, a17)
			}
		}
	} else if (ns == nil) {
		return alCons(reverse(a5), reverse(a17))
	} else {
		return xaBeLeafUbR5a17Cands(
			ref,
			alTail(ns),
			xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))),
			ffiP,
			a5,
			a17,
		)
	}
}

// One Step 3e round r: fold proven-constant branches (prune), fold constant-BigInt comparisons (R1b), collapse wide
// reads and wide writes, return boxes and fixnum-range u64/i64 boxes, booleans (single select and closed networks),
// fresh f64 boxes, fresh non-escaping pair/struct SRA (R5s), small stack-scratch promotion (R5a), single-pred param
// elim (R10s), delete dead code, then rewrite every cold/trap block strictly inside PRE to `(trap "leaf_bail")`.
func xaBeLeafUbRound(s any, r any) any {
	s0 := xaBeLeafUbWarm([]any{xaBeLeafRwDirty(alPut(nth(0, s), "round", r)), nth(1, s), nil, nth(3, s)})
	km := xaBeLeafUbKeepW2Map(nth(0, s0))
	s1 := xaBeLeafUbTryEach(
		s0,
		r,
		alSym("r1"),
		xaBeLeafRwUnseen(xaBeLeafUbBlksByTop(nth(0, s0), alGet(nth(0, s0), "order"), "br"), km, nil),
	)
	hasSa := ((alLen(alGet(nth(0, s1), "bigs")) > 0) ||
		pairp(xaBeLeafUbInstsWhere(nth(0, s1), alGet(nth(0, s1), "order"), []any{"l.alloc"}, "ptr", nil)))
	s1s := func() any { if alTruthy(hasSa) { return xaBeLeafUbTryEach(s1, r, alSym("r10s"), xaBeLeafUbSpBlks(nth(0, s1))) }; return s1 }()
	s1a := xaBeLeafUbTryEach(
		s1s,
		r,
		alSym("r5s"),
		xaBeLeafUbInstsWhere(nth(0, s1s), alGet(nth(0, s1s), "order"), []any{"l.alloc"}, "ptr", nil),
	)
	r517 := func() any {
		if ((r > 1) && alTruthy(alGet(nth(0, s1a), "no-r5a17"))) {
			return alCons(nil, nil)
		} else {
			return xaBeLeafUbR5a17Cands(
				nth(0, s1a),
				alGet(nth(0, s1a), "order"),
				nil,
				xaAirCapAllowedP(
					xaAirCapBit("ffi"),
					func() any {
						c := alGet(nth(0, s1a), "caps")
						if (c == nil) {
							return 0
						} else {
							return c
						}
					}(),
				),
				nil,
				nil,
			)
		}
	}()
	s1a1 := func() any { if ((alHead(r517) == nil) && (alTail(r517) == nil)) { return []any{alPut(nth(0, s1a), "no-r5a17", true), nth(1, s1a), nth(2, s1a), nth(3, s1a)} }; return s1a }()
	s1a2 := func() any { if pairp(alHead(r517)) { return xaBeLeafUbTryEach(s1a1, r, alSym("r5a"), alHead(r517)) }; return s1a1 }()
	s1a30 := func() any { if pairp(alTail(r517)) { return xaBeLeafUbTryEach(s1a2, r, alSym("r17"), alTail(r517)) }; return s1a2 }()
	s1a3 := func() any { if alEq(nth(1, s1a30), nth(1, s1a2)) { return s1a30 }; return xaBeLeafUbCarriers(s1a30, r, alGet(nth(0, s1a30), "params")) }()
	s1u := func() any { if (alLen(alGet(nth(0, s1a3), "bigs")) > 0) { return xaBeLeafUbTry(s1a3, []any{r, alSym("r5u64a")}) }; return s1a3 }()
	s1b := func() any {
		if (alLen(alGet(nth(0, s1u), "bigs")) > 0) {
			return xaBeLeafUbTryEach(
				s1u,
				r,
				alSym("r1b"),
				xaBeLeafUbBlksByTop(nth(0, s1u), alGet(nth(0, s1u), "order"), "br"),
			)
		} else {
			return s1u
		}
	}()
	s1bt := func() any {
		if ((!(alTruthy(nth(2, s1u)))) && (alLen(alGet(nth(0, s1b), "bigs")) > 0)) {
			return xaBeLeafUbTryEach(
				s1b,
				r,
				alSym("r1bt"),
				xaBeLeafUbBlksByTop(nth(0, s1b), alGet(nth(0, s1b), "order"), "br"),
			)
		} else {
			return s1b
		}
	}()
	s2 := xaBeLeafUbTryEach(s1bt, r, alSym("r3"), xaBeLeafUbR3Cands(nth(0, s1bt)))
	s2w := xaBeLeafUbTryEach(s2, r, alSym("r3w"), xaBeLeafUbR3wCands(nth(0, s2)))
	s3 := func() any {
		if alEqual(alGet(nth(0, s2w), "cret"), "u64") {
			return xaBeLeafUbTryEach(
				s2w,
				r,
				alSym("r5"),
				xaBeLeafUbBlksByTop(nth(0, s2w), alGet(nth(0, s2w), "order"), "ret"),
			)
		} else {
			return s2w
		}
	}()
	s3u := xaBeLeafUbTryEach(
		s3,
		r,
		alSym("r5u"),
		xaBeLeafUbR5uCands(nth(0, s3), alGet(nth(0, s3), "order"), nil),
	)
	s3u64 := func() any { if pairp(xaBeLeafUbR5uCands(nth(0, s3u), alGet(nth(0, s3u), "order"), nil)) { return xaBeLeafUbTry(s3u, []any{r, alSym("r5u64")}) }; return s3u }()
	s4 := xaBeLeafUbTryEach(
		s3u64,
		r,
		alSym("r7"),
		xaBeLeafUbInstsWhere(
			nth(0, s3u64),
			alGet(nth(0, s3u64), "order"),
			[]any{"l.select"},
			"val",
			nil,
		),
	)
	s4b := func() any { if alTruthy(xaBeLeafUbHasBoolSeedP(nth(0, s4))) { return xaBeLeafUbTry(s4, []any{r, alSym("r7b")}) }; return s4 }()
	s5 := func() any { if alTruthy(xaBeLeafUbHasF64BoxP(nth(0, s4b))) { return xaBeLeafUbTry(s4b, []any{r, alSym("r5f")}) }; return s4b }()
	s6 := xaBeLeafUbDce(s5, r, 128)
	s7 := xaBeLeafUbTryDps(
		s6,
		r,
		xaBeLeafUbDeadParams(nth(0, s6), alTail(alGet(nth(0, s6), "order")), nil),
	)
	s8 := func() any { if (alTruthy(hasSa) && alTruthy(nth(2, s7))) { return s7 }; return xaBeLeafUbBailStep(s7, r) }()
	if (((r == 1) || alTruthy(nth(2, s8))) &&
		pairp(xaBeLeafRwPendingF64(nth(0, s8), alGet(nth(0, s8), "params")))) {
		return xaBeLeafUbTry(s8, []any{r, alSym("r11f")})
	} else {
		return s8
	}
}

// Candidate jump blocks whose target has incoming pred-count == 1 (bottom-up over block order).
func xaBeLeafUbMergeCands(ref any) any {
	return xaBeLeafUbMcLoop(ref, alGet(ref, "order"), xaBeLeafRwPredCounts(ref), nil)
}

func xaBeLeafUbMcLoop(ref any, ns any, pc any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		ta := func() any { if ((!alTruthy(xaBeLeafRwColdP(b))) && alEqual(xaBeLeafRwTop(b), "jump")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
		tgt := func() any { if (pairp(ta) && pairp(alHead(ta)) && alEq(alHead(alHead(ta)), alSym("blk-ref"))) { return nth(1, alHead(ta)) }; return nil }()
		hit := alAnd(
			tgt,
			func() any {
				return ((!(alEqual(tgt, bn))) &&
					(!(alEqual(tgt, alHead(alGet(ref, "order"))))) &&
					alHas(pc, tgt) &&
					(alGet(pc, tgt) == 1))
			},
		)
		return xaBeLeafUbMcLoop(
			ref,
			alTail(ns),
			pc,
			func() any { if alTruthy(hit) { return alCons(bn, acc) }; return acc }(),
		)
	}
}

// Collapse single-predecessor straight-line jump chains to a fixpoint (only runs when block count > 96).
func xaBeLeafUbMerge(s any, rnd any, fuel any) any {
	cs := func() any { if (nth(3, s) <= 0) { return nil }; return xaBeLeafUbMergeCands(nth(0, s)) }()
	s1 := func() any { if (cs == nil) { return []any{nth(0, s), nth(1, s), nil, nth(3, s)} }; return xaBeLeafUbTryEach([]any{nth(0, s), nth(1, s), nil, nth(3, s)}, rnd, alSym("r10m"), cs) }()
	if ((!(alTruthy(nth(2, s1)))) || (fuel <= 1) || (nth(3, s1) <= 0)) {
		return []any{nth(0, s1), nth(1, s1), alOr(nth(2, s), func() any { return nth(2, s1) }), nth(3, s1)}
	} else {
		return xaBeLeafUbMerge([]any{nth(0, s1), nth(1, s1), true, nth(3, s1)}, rnd, alWrap((fuel - 1)))
	}
}

// Count `(trap "leaf_bail")` blocks in ref (used for the >= 96 batch-end cutoff heuristic).
func xaBeLeafUbCountBails(ref any, ns any, acc any) any {
	if (ns == nil) {
		return acc
	} else if alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return xaBeLeafUbCountBails(ref, alTail(ns), alWrap((acc + 1)))
	} else {
		return xaBeLeafUbCountBails(ref, alTail(ns), acc)
	}
}

// O(N) estimate of post-R10m block count: total blocks minus non-cold non-entry non-trap single-pred jump targets.
func xaBeLeafUbIrredCount(ref any) any {
	ns := alGet(ref, "order")
	return xaBeLeafUbIcLoop(ref, ns, alHead(ns), xaBeLeafRwPredCounts(ref), xaListLen(ns))
}

func xaBeLeafUbIcLoop(ref any, ns any, entry any, pc any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		ta := func() any { if ((!alTruthy(xaBeLeafRwColdP(b))) && alEqual(xaBeLeafRwTop(b), "jump")) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
		tgt := func() any { if (pairp(ta) && pairp(alHead(ta)) && alEq(alHead(alHead(ta)), alSym("blk-ref"))) { return nth(1, alHead(ta)) }; return nil }()
		tb := func() any {
			if (alTruthy(tgt) &&
				(!(alEqual(tgt, bn))) &&
				(!(alEqual(tgt, entry))) &&
				alHas(pc, tgt) &&
				(alGet(pc, tgt) == 1)) {
				return xaBeLeafRwBlk(ref, tgt)
			} else {
				return nil
			}
		}()
		mOk := alAnd(
			tb,
			func() any {
				return ((!alTruthy(xaBeLeafRwColdP(tb))) && (!(alEqual(xaBeLeafRwTop(tb), "trap"))))
			},
		)
		return xaBeLeafUbIcLoop(
			ref,
			alTail(ns),
			entry,
			pc,
			func() any { if alTruthy(mOk) { return alWrap((acc - 1)) }; return acc }(),
		)
	}
}

// Iterate Step 3e rounds until fixpoint, round cap `cap`, applier-attempt budget exhaustion, >= 96 `leaf_bail`
// batch-end cutoff heuristic (not a proof of permanence since later CFG pruning can remove a bailout), or
// non-convergence (`r >= 3`, post-merge estimate > `max-blks`, and < 25% reduction of excess above `max-blks`).
// Collapses straight-line jump chains via R10m after round 1 when block count > 96. The `1024 + 12 * (blks + insts)`
// cap bounds applier attempts, not total work per attempt (R1 and R8 still prune via a CFG walk per successful step).
func xaBeLeafUbRounds(s any, r any, cap_2 any, prevIr any) any {
	s1 := xaBeLeafUbRound(s, r)
	s2 := func() any {
		if ((r <= 8) &&
			alTruthy(nth(2, s1)) &&
			(nth(3, s1) > 0) &&
			(xaListLen(alGet(nth(0, s1), "order")) > 96)) {
			return xaBeLeafUbMerge(s1, r, 16)
		} else {
			return s1
		}
	}()
	ref2 := nth(0, s2)
	curIr := xaBeLeafUbIrredCount(ref2)
	maxb := xaBeLeafUbMaxBlks()
	overBail := (xaBeLeafUbCountBails(ref2, alGet(ref2, "order"), 0) >= 96)
	stalled := ((r >= 3) &&
		(curIr > maxb) &&
		(alWrap((4 * alWrap((prevIr - curIr)))) < alWrap((prevIr - maxb))))
	if (alTruthy(overBail) || alTruthy(stalled)) {
		return alCons([]any{ref2, nth(1, s2), nth(2, s2), 0}, r)
	} else if ((!(alTruthy(nth(2, s2)))) || (r >= cap_2) || (nth(3, s2) <= 0)) {
		return alCons(s2, r)
	} else {
		return xaBeLeafUbRounds(s2, alWrap((r + 1)), cap_2, curIr)
	}
}

// Step 3d tail and Step 3e division work in the final round f: per-`ret` conversions, the uniform return type, raw-bool
// select fusion (R15, on its own attempt counter), the untagging passes (R11p, R16, R12, R13, and the loop-raw R14 / R12g
// variant), guarded W2 injection (`R9g`) for un-witnessed divisions at `touched == false`, `u32` stripping /
// witnessed `nz`, and dead-code removal.
func xaBeLeafUbFinish(s any, f any, usedNc any) any {
	sm := func() any { if ((nth(3, s) > 0) && (xaListLen(alGet(nth(0, s), "order")) > xaBeLeafUbMaxBlks())) { return xaBeLeafUbMerge(s, f, 16) }; return s }()
	s0 := xaBeLeafUbWarm([]any{xaBeLeafRwDirty(alPut(nth(0, sm), "round", f)), nth(1, sm), nil, nth(3, sm)})
	s0r := []any{xaBeLeafRwR6Seed(nth(0, s0)), nth(1, s0), nth(2, s0), nth(3, s0)}
	s1 := xaBeLeafUbTryEachCapped(
		s0r,
		f,
		alSym("r6"),
		xaBeLeafUbBlksByTop(nth(0, s0r), alGet(nth(0, s0r), "order"), "ret"),
	)
	s2r := xaBeLeafUbTry(s1, []any{f, alSym("r6final")})
	s2 := xaBeLeafUbR15Pass(s2r, f)
	if alTruthy(alGet(nth(0, s2), "no-untag")) {
		return xaBeLeafUbFinishTail(s2, f)
	} else if alTruthy(alGet(nth(0, s2), "no-loopraw")) {
		return xaBeLeafUbFinishPick(s2, xaBeLeafUbUntag(s2, f, nil), f, usedNc)
	} else {
		return xaBeLeafUbFinishLoopraw(s2, f, usedNc)
	}
}

// Final-round completion with the two untagging variants: the base variant (R11p, R16, R12, R13) completed through
// `xa-be-leaf-ub-finish-pick`, and the loop-raw variant (R11p, R14 raw loop carriers, R12g generalized distribution,
// R13), carried past R14 only when R14 applied and completed only when its live cost could still win. The loop-raw
// completion is kept only when it passes every completion check with no more bailout blocks and a loop-weighted
// instruction cost (`xa-be-leaf-ub-cost`) lower by at least one loop instruction (16); otherwise the base result
// stands, so code the new rules cannot clearly improve is unchanged. A kept loop-raw state carries the base state rb as
// a fifth element, the base-variant result the drivers compare it against at machine level.
func xaBeLeafUbFinishLoopraw(s2 any, f any, usedNc any) any {
	s1p := xaBeLeafUbUntagR11p(s2, f)
	if alTruthy(xaBeLeafUbUntagIdleP(s2, s1p)) {
		return xaBeLeafUbFinishTail(s2, f)
	} else {
		return xaBeLeafUbFinishVariants(s2, s1p, f, usedNc)
	}
}

// R15 over every select of s2 on its own attempt counter (one attempt per select), so it never spends the global search
// budget; the result carries s2's remaining budget unchanged.
func xaBeLeafUbR15Pass(s2 any, f any) any {
	cs := xaBeLeafUbInstsWhere(nth(0, s2), alGet(nth(0, s2), "order"), []any{"l.select"}, nil, nil)
	r := func() any { if (cs == nil) { return s2 }; return xaBeLeafUbTryEach([]any{nth(0, s2), nth(1, s2), nth(2, s2), xaListLen(cs)}, f, alSym("r15"), cs) }()
	return []any{nth(0, r), nth(1, r), nth(2, r), nth(3, s2)}
}

// True when no untagging pass can fire on s2 (R11p applied nothing in s1p, and there are no R16, R12, R13 or R14
// candidates), so both variants would complete exactly as the tail on s2 (a search-side shortcut; the replay replays
// the recorded steps).
func xaBeLeafUbUntagIdleP(s2 any, s1p any) any {
	ref := nth(0, s1p)
	return (alEq(nth(1, s1p), nth(1, s2)) &&
		(xaBeLeafUbR16Cands(ref) == nil) &&
		(xaBeLeafUbR12Cands(ref, alGet(ref, "order"), nil, nil) == nil) &&
		(xaBeLeafUbIv8Cands(ref, alTail(alGet(ref, "order")), nil) == nil) &&
		((!alTruthy(xaBeLeafUbBackEdgeP(ref))) ||
			(xaBeLeafUbR14Cands(ref, alTail(alGet(ref, "order")), nil) == nil)))
}

// True when some block reference targets a block at or before its source in block order (every CFG cycle has one).
func xaBeLeafUbBackEdgeP(ref any) any {
	return xaBeLeafUbBackEdgeNs(
		ref,
		alGet(ref, "order"),
		xaBeLeafUbPosMap(alGet(ref, "order"), 0, map[any]any{}),
	)
}

func xaBeLeafUbPosMap(ns any, k any, m any) any {
	if (ns == nil) {
		return m
	} else {
		return xaBeLeafUbPosMap(alTail(ns), alWrap((k + 1)), alPut(m, alHead(ns), k))
	}
}

func xaBeLeafUbBackEdgeNs(ref any, ns any, pos any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafUbBackRs(
		xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(ns)))),
		alGet(pos, alHead(ns)),
		pos,
	)) {
		return true
	} else {
		return xaBeLeafUbBackEdgeNs(ref, alTail(ns), pos)
	}
}

func xaBeLeafUbBackRs(rs any, k any, pos any) any {
	if (rs == nil) {
		return nil
	} else if (alHas(pos, nth(1, alHead(rs))) && (alGet(pos, nth(1, alHead(rs))) <= k)) {
		return true
	} else {
		return xaBeLeafUbBackRs(alTail(rs), k, pos)
	}
}

// Both untagging variants after the shared R11p state s1p (see `xa-be-leaf-ub-finish-loopraw`).
func xaBeLeafUbFinishVariants(s2 any, s1p any, f any, usedNc any) any {
	rb := xaBeLeafUbFinishPick(s2, xaBeLeafUbUntagRest(s1p, s2, f, nil), f, usedNc)
	sa := xaBeLeafUbUntagRest(s1p, s2, f, true)
	if ((!(alTruthy(xaBeLeafUbRuleInP(nth(1, sa), alSym("r14"))))) ||
		(alWrap((xaBeLeafUbLiveCost(nth(0, sa)) + 16)) > xaBeLeafUbCost(nth(0, rb)))) {
		return rb
	} else {
		ra := xaBeLeafUbFinishTail(sa, f)
		if (alTruthy(xaBeLeafUbFinishOkP(ra, usedNc)) &&
			(xaBeLeafUbCountBails(nth(0, ra), alGet(nth(0, ra), "order"), 0) <= xaBeLeafUbCountBails(nth(0, rb), alGet(nth(0, rb), "order"), 0)) &&
			(alWrap((xaBeLeafUbCost(nth(0, ra)) + 16)) <= xaBeLeafUbCost(nth(0, rb)))) {
			return []any{nth(0, ra), nth(1, ra), nth(2, ra), nth(3, ra), rb}
		} else {
			return rb
		}
	}
}

// Loop-weighted static instruction cost of ref: every code-emitting instruction counts 1, or 16 inside a block on a
// CFG cycle (the dynamic count a loop-carried rewrite saves dominates the entry and exit code it adds).
func xaBeLeafUbCost(ref any) any {
	return xaBeLeafUbCostNs(ref, alGet(ref, "order"), 0)
}

func xaBeLeafUbCostNs(ref any, ns any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		k := xaBeLeafUbRealInsts(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), 0)
		return xaBeLeafUbCostNs(
			ref,
			alTail(ns),
			alWrap((acc + func() any { if alTruthy(xaBeLeafUbCyclicP(ref, alHead(ns))) { return alWrap((16 * k)) }; return k }())),
		)
	}
}

// Loop-weighted cost of the instructions of ref whose results are read (or that have no result), an estimate of the
// cost after dead-code removal used to skip completing a loop-raw variant that cannot win.
func xaBeLeafUbLiveCost(ref any) any {
	return xaBeLeafUbLiveCostNs(ref, alGet(ref, "order"), 0)
}

func xaBeLeafUbLiveCostNs(ref any, ns any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		k := xaBeLeafUbLiveInsts(ref, xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), 0)
		return xaBeLeafUbLiveCostNs(
			ref,
			alTail(ns),
			alWrap((acc + func() any { if alTruthy(xaBeLeafUbCyclicP(ref, alHead(ns))) { return alWrap((16 * k)) }; return k }())),
		)
	}
}

func xaBeLeafUbLiveInsts(ref any, is any, n any) any {
	if (is == nil) {
		return n
	} else if (alTruthy(func() any {
			o := xaBeLeafRwOp(alHead(is))
			return (alEqual(o, "l.val.bits") ||
				alEqual(o, "l.fix.word") ||
				alEqual(o, "l.i64.to.ptr") ||
				alEqual(o, "h.const"))
		}()) ||
		(alTruthy(xaBeLeafRwD0(alHead(is))) &&
			alTruthy(xaBeLeafRwPureP(alHead(is))) &&
			(xaBeLeafRwNuses(ref, xaBeLeafRwD0(alHead(is))) == 0))) {
		return xaBeLeafUbLiveInsts(ref, alTail(is), n)
	} else {
		return xaBeLeafUbLiveInsts(ref, alTail(is), alWrap((n + 1)))
	}
}

// Number of instructions of is that emit machine code (`l.val.bits`, `l.fix.word`, `l.i64.to.ptr` and `h.const` are
// representation views or folded immediates and cost nothing).
func xaBeLeafUbRealInsts(is any, n any) any {
	if (is == nil) {
		return n
	} else if alTruthy(func() any {
		o := xaBeLeafRwOp(alHead(is))
		return (alEqual(o, "l.val.bits") ||
			alEqual(o, "l.fix.word") ||
			alEqual(o, "l.i64.to.ptr") ||
			alEqual(o, "h.const"))
	}()) {
		return xaBeLeafUbRealInsts(alTail(is), n)
	} else {
		return xaBeLeafUbRealInsts(alTail(is), alWrap((n + 1)))
	}
}

// True when block bn reaches itself through CFG successors (a visited-set walk).
func xaBeLeafUbCyclicP(ref any, bn any) any {
	return xaBeLeafUbReachP(ref, bn, xaBeLeafUbSuccs(ref, bn), map[any]any{})
}

func xaBeLeafUbReachP(ref any, target any, work any, seen any) any {
	if (work == nil) {
		return nil
	} else if alEqual(alHead(work), target) {
		return true
	} else if alHas(seen, alHead(work)) {
		return xaBeLeafUbReachP(ref, target, alTail(work), seen)
	} else {
		return xaBeLeafUbReachP(
			ref,
			target,
			xaAppendFast(xaBeLeafUbSuccs(ref, alHead(work)), alTail(work)),
			alPut(seen, alHead(work), true),
		)
	}
}

func xaBeLeafUbSuccs(ref any, bn any) any {
	return xaBeLeafUbSuccNames(xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, bn))), nil)
}

func xaBeLeafUbSuccNames(rs any, acc any) any {
	if (rs == nil) {
		return acc
	} else {
		return xaBeLeafUbSuccNames(alTail(rs), alCons(nth(1, alHead(rs)), acc))
	}
}

// Completion of the final round from the pre-untag state s2 and its untagged successor s2u: the tail on s2u when no
// untagging step applied or its result passes every completion check, else the tail on s2 (the result without
// untagging, so untagging never turns a qualifying clone into a decline). When the untagged result is Tier 2 through
// an R9g bailout, the result without untagging wins if it has no bailout at all (a strictly better tier).
func xaBeLeafUbFinishPick(s2 any, s2u any, f any, usedNc any) any {
	r := xaBeLeafUbFinishTail(s2u, f)
	if alEq(nth(1, s2u), nth(1, s2)) {
		return r
	} else if (!(alTruthy(xaBeLeafUbFinishOkP(r, usedNc)))) {
		return xaBeLeafUbFinishTail(s2, f)
	} else if alTruthy(xaBeLeafUbR9gBailP(r)) {
		return xaBeLeafUbFinishBetter(s2, r, f, usedNc)
	} else {
		return r
	}
}

// True when finished state r holds a `(trap "leaf_bail")` block and its script an R9g step (untagging may have cost a
// division witness, so the clone without untagging can be Tier 1 where r is Tier 2).
func xaBeLeafUbR9gBailP(r any) any {
	return alAnd(
		xaBeLeafUbRuleInP(nth(1, r), alSym("r9g")),
		func() any {
			return (xaBeLeafUbCountBails(nth(0, r), alGet(nth(0, r), "order"), 0) > 0)
		},
	)
}

// The completion without untagging when it passes every check with no bailout block (a strictly better tier than the
// untagged r), else r.
func xaBeLeafUbFinishBetter(s2 any, r any, f any, usedNc any) any {
	r0 := xaBeLeafUbFinishTail(s2, f)
	if (alTruthy(xaBeLeafUbFinishOkP(r0, usedNc)) &&
		(xaBeLeafUbCountBails(nth(0, r0), alGet(nth(0, r0), "order"), 0) == 0)) {
		return r0
	} else {
		return r
	}
}

// Final-round tail after the untagging passes: guarded W2 injection (`R9g`) and witnessed `nz` / `u32` stripping
// (`R9`) on the final untagged IR, then dead-code and dead-parameter removal (and dead code once more when a pruned
// parameter leaves its edge arguments dead).
func xaBeLeafUbFinishTail(s2 any, f any) any {
	s2g := xaBeLeafUbTryEach(
		xaBeLeafUbWarm(s2),
		f,
		alSym("r9g"),
		xaBeLeafUbInstsWhere(
			nth(0, s2),
			alGet(nth(0, s2), "order"),
			[]any{"l.sdiv", "l.srem", "l.udiv", "l.urem"},
			nil,
			nil,
		),
	)
	s2w := xaBeLeafUbWarm(s2g)
	s3 := xaBeLeafUbTryEach(
		s2w,
		f,
		alSym("r9"),
		xaBeLeafUbInstsWhere(
			nth(0, s2w),
			alGet(nth(0, s2w), "order"),
			[]any{"l.sdiv", "l.srem", "l.udiv", "l.urem"},
			nil,
			nil,
		),
	)
	s4 := xaBeLeafUbDce(s3, f, 128)
	s5 := xaBeLeafUbTryDps(
		s4,
		f,
		xaBeLeafUbDeadParams(nth(0, s4), alTail(alGet(nth(0, s4), "order")), nil),
	)
	if alEq(nth(1, s5), nth(1, s4)) {
		return s5
	} else {
		return xaBeLeafUbDce(s5, f, 128)
	}
}

// True when finished search state s passes the completion checks of `xa-be-leaf-ub-search-data` (budget left, block
// cap, R8nc profitability when used-nc, re-derived final obligations, clone size cap).
func xaBeLeafUbFinishOkP(s any, usedNc any) any {
	ref := nth(0, s)
	return alAnd(
		(nth(3, s) > 0),
		func() any {
			return alAnd(
				(xaListLen(alGet(ref, "order")) <= xaBeLeafUbMaxBlks()),
				func() any {
					return alAnd(
						alOr((!alTruthy(usedNc)), func() any { return xaBeLeafUbR8ncProfitableP(ref) }),
						func() any {
							return alAnd(xaBeLeafUbFinalOkP(ref), func() any { return xaBeLeafUbSizeOkP(xaBeLeafUbMkUnpriv(ref)) })
						},
					)
				},
			)
		},
	)
}

// Untagging passes of the final round f, after R6final and before R9g/R9 so division witnesses are computed on the
// untagged IR: R11p raw `c-ptr` carriers, R16 return words, R12 shift-pair cancellation to a fixpoint, R13 scaled
// induction-variable descale. They draw on their own attempt counter (the global budget is restored afterwards), and
// `xa-be-leaf-ub-finish` falls back to the tail without them when the untagged completion fails any check, so they
// never turn a qualifying clone into a decline.
func xaBeLeafUbUntag(s any, f any, g any) any {
	return xaBeLeafUbUntagRest(xaBeLeafUbUntagR11p(s, f), s, f, g)
}

// The R11p transactions of the untagging passes (shared by both variants of `xa-be-leaf-ub-finish-loopraw`).
func xaBeLeafUbUntagR11p(s any, f any) any {
	return xaBeLeafUbTryEach(
		s,
		f,
		alSym("r11p"),
		xaBeLeafUbPtrParams(nth(0, s), alGet(nth(0, s), "params"), nil),
	)
}

// The untagging passes after R11p (state s1p) on the pre-untag state s. The loop-raw variant (g) stops right after
// R14 when R14 applied nothing: its caller then discards it.
// R16 candidates: `i64` words of a structurally `Z` fix.word, in block order.
func xaBeLeafUbR16Cands(ref any) any {
	return xaBeLeafUbR16Keep(
		ref,
		xaBeLeafUbInstsWhere(ref, alGet(ref, "order"), []any{"l.val.bits"}, "i64", nil),
		nil,
	)
}

func xaBeLeafUbR16Keep(ref any, ws any, acc any) any {
	if (ws == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbR16Keep(
			ref,
			alTail(ws),
			func() any { if alTruthy(xaBeLeafRwR16X(ref, alHead(ws))) { return alCons(alHead(ws), acc) }; return acc }(),
		)
	}
}

func xaBeLeafUbUntagRest(s1p any, s any, f any, g any) any {
	c14 := func() any { if (alTruthy(g) && alTruthy(xaBeLeafUbBackEdgeP(nth(0, s1p)))) { return xaBeLeafUbR14Cands(nth(0, s1p), alTail(alGet(nth(0, s1p), "order")), nil) }; return nil }()
	s1 := func() any { if (c14 == nil) { return s1p }; return xaBeLeafUbTryEach(s1p, f, alSym("r14"), c14) }()
	if (alTruthy(g) && (!(alTruthy(xaBeLeafUbRuleInP(nth(1, s1), alSym("r14")))))) {
		return []any{nth(0, s1), nth(1, s1), nth(2, s1), nth(3, s)}
	} else {
		s16 := xaBeLeafUbTryEach(s1, f, alSym("r16"), xaBeLeafUbR16Cands(nth(0, s1)))
		s2 := xaBeLeafUbR12Fix(s16, f, func() any { if alTruthy(g) { return 8 }; return 4 }(), g)
		c13 := xaBeLeafUbIv8Cands(nth(0, s2), alTail(alGet(nth(0, s2), "order")), nil)
		s3 := func() any { if (c13 == nil) { return s2 }; return xaBeLeafUbTryEachW(s2, f, alSym("r13"), c13) }()
		return []any{nth(0, s3), nth(1, s3), nth(2, s3), nth(3, s)}
	}
}

// `xa-be-leaf-ub-try-each` that warms the cached analysis before every attempt (a no-op unless the previous success
// dirtied it), so a failed attempt never discards a freshly computed analysis and the next one recomputes it. The
// analysis is computed on the same program state the validator's replay computes it on (failed attempts change
// nothing), so search and replay decide identically.
func xaBeLeafUbTryEachW(s any, rnd any, rule any, xs any) any {
	if ((xs == nil) || (nth(3, s) <= 0)) {
		return s
	} else {
		return xaBeLeafUbTryEachW(
			xaBeLeafUbTry(xaBeLeafUbWarm(s), []any{rnd, rule, alHead(xs)}),
			rnd,
			rule,
			alTail(xs),
		)
	}
}

// `val` parameters of non-entry blocks (R14 seeds), block order.
func xaBeLeafUbR14Cands(ref any, ns any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbR14Cands(
			ref,
			alTail(ns),
			xaBeLeafUbR14Ps(xaBeLeafRbParams(xaBeLeafRwBlk(ref, alHead(ns))), acc),
		)
	}
}

func xaBeLeafUbR14Ps(ps any, acc any) any {
	if (ps == nil) {
		return acc
	} else if alEqual(alStr(xaAirVParamType(alHead(ps))), "val") {
		return xaBeLeafUbR14Ps(alTail(ps), alCons(alHead(alHead(ps)), acc))
	} else {
		return xaBeLeafUbR14Ps(alTail(ps), acc)
	}
}

// Function parameters still carrying `tagged-56-ptr` (R11p candidates), in parameter order.
func xaBeLeafUbPtrParams(ref any, ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if alEqual(alGet(alGet(ref, "tags"), alHead(alHead(ps))), "tagged-56-ptr") {
		return xaBeLeafUbPtrParams(ref, alTail(ps), alCons(alHead(alHead(ps)), acc))
	} else {
		return xaBeLeafUbPtrParams(ref, alTail(ps), acc)
	}
}

// `i64` parameters of non-entry blocks read by some `(l.sar p (i 3))` (R13 seeds), block order.
func xaBeLeafUbIv8Cands(ref any, ns any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbIv8Cands(
			ref,
			alTail(ns),
			xaBeLeafUbIv8Ps(ref, xaBeLeafRbParams(xaBeLeafRwBlk(ref, alHead(ns))), acc),
		)
	}
}

func xaBeLeafUbIv8Ps(ref any, ps any, acc any) any {
	if (ps == nil) {
		return acc
	} else if (alEqual(alStr(xaAirVParamType(alHead(ps))), "i64") &&
		alTruthy(xaBeLeafUbSar3SiteP(xaBeLeafRwSites(ref, alHead(alHead(ps))), alHead(alHead(ps))))) {
		return xaBeLeafUbIv8Ps(ref, alTail(ps), alCons(alHead(alHead(ps)), acc))
	} else {
		return xaBeLeafUbIv8Ps(ref, alTail(ps), acc)
	}
}

func xaBeLeafUbSar3SiteP(ss any, n any) any {
	if (ss == nil) {
		return nil
	} else if (alEq(nth(1, alHead(ss)), alSym("inst")) &&
		alEqual(xaBeLeafRwOp(nth(2, alHead(ss))), "l.sar") &&
		alTruthy(xaBeLeafRwVarP(xaBeLeafRwArg(nth(2, alHead(ss)), 0), n)) &&
		alTruthy(xaBeLeafRwImmP(xaBeLeafRwArg(nth(2, alHead(ss)), 1), 3))) {
		return true
	} else {
		return xaBeLeafUbSar3SiteP(alTail(ss), n)
	}
}

// True when some operand of os is an `l.sar` or `l.shr` result (an R12 mask-arm candidate).
func xaBeLeafUbR12ShrReadP(ref any, os any) any {
	if (os == nil) {
		return nil
	} else if alTruthy(func() any {
		y := xaBeLeafRwVname(alHead(os))
		return alAnd(
			y,
			func() any {
				return alOr(xaBeLeafRwDop(ref, y, "l.sar"), func() any { return xaBeLeafRwDop(ref, y, "l.shr") })
			},
		)
	}()) {
		return true
	} else {
		return xaBeLeafUbR12ShrReadP(ref, alTail(os))
	}
}

// R12 passes to a fixpoint (at most fuel passes), each over the candidates of the current ref; an R12g pass starts with
// an explicit `R12w` analysis refresh when a prior `R12g` step has not yet been refreshed (a script step, so the replay
// refreshes at the same point), because R12g's distributions keep the cached analysis within a pass, and a g fixpoint
// that ends with an R12g step after its last `R12w` (stopped by fuel or budget, or by a pass with no candidates) closes
// with one more `R12w`, budget or not, so the later rules never read an analysis older than the last R12g step.
func xaBeLeafUbR12Fix(s any, rnd any, fuel any, g any) any {
	cs := func() any { if (nth(3, s) <= 0) { return nil }; return xaBeLeafUbR12Cands(nth(0, s), alGet(nth(0, s), "order"), nil, g) }()
	s0 := func() any { if (alTruthy(g) && alTruthy(cs) && alTruthy(xaBeLeafUbR12wPendingP(nth(1, s)))) { return xaBeLeafUbTry([]any{nth(0, s), nth(1, s), nil, nth(3, s)}, []any{rnd, alSym("r12w")}) }; return []any{nth(0, s), nth(1, s), nil, nth(3, s)} }()
	s1 := func() any {
		if (cs == nil) {
			return s0
		} else {
			return xaBeLeafUbTryEachW(
				[]any{nth(0, s0), nth(1, s0), nil, nth(3, s0)},
				rnd,
				func() any { if alTruthy(g) { return alSym("r12g") }; return alSym("r12") }(),
				cs,
			)
		}
	}()
	if ((!(alTruthy(nth(2, s1)))) || (fuel <= 1) || (nth(3, s1) <= 0)) {
		s2 := func() any { if (alTruthy(g) && alTruthy(xaBeLeafUbR12wPendingP(nth(1, s1)))) { return xaBeLeafUbR12wClose(s1, rnd) }; return s1 }()
		return []any{nth(0, s2), nth(1, s2), alOr(nth(2, s), func() any { return nth(2, s1) }), nth(3, s2)}
	} else {
		return xaBeLeafUbR12Fix([]any{nth(0, s1), nth(1, s1), true, nth(3, s1)}, rnd, alWrap((fuel - 1)), g)
	}
}

// True when script sc (newest step first) has an R12g step after its last R12w step: the cached analysis predates it.
func xaBeLeafUbR12wPendingP(sc any) any {
	if (sc == nil) {
		return nil
	} else if alEq(nth(1, alHead(sc)), alSym("r12w")) {
		return nil
	} else if alEq(nth(1, alHead(sc)), alSym("r12g")) {
		return true
	} else {
		return xaBeLeafUbR12wPendingP(alTail(sc))
	}
}

// Close an R12g fixpoint with an `R12w` refresh step regardless of the remaining budget, through the shared step
// dispatcher (R12w only marks the analysis dirty and cannot fail; the replay applies it at the same point).
func xaBeLeafUbR12wClose(s any, rnd any) any {
	step := []any{rnd, alSym("r12w")}
	return []any{xaBeLeafUbStep(nth(0, s), step), alCons(step, nth(1, s)), nth(2, s), nth(3, s)}
}

// Destinations of `l.sar`/`l.shr`/`l.add`/`l.sub`/compare instructions reading a `(l.shl x (i a))` word and of `l.shl` instructions
// reading a `(l.sar x (i a))` word, `a <= 3` (R12 candidates), block order.
func xaBeLeafUbR12Cands(ref any, ns any, acc any, g any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbR12Cands(
			ref,
			alTail(ns),
			xaBeLeafUbR12Is(ref, xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))), acc, g),
			g,
		)
	}
}

func xaBeLeafUbR12Is(ref any, is any, acc any, g any) any {
	if (is == nil) {
		return acc
	} else if alTruthy(func() any {
		op := xaBeLeafRwOp(alHead(is))
		return alAnd(
			xaBeLeafRwD0(alHead(is)),
			func() any {
				return alOr(
					alAnd(
						alOr(
							alEqual(op, "l.sar"),
							func() any {
								return alOr(
									alEqual(op, "l.shr"),
									func() any {
										return alOr(
											alEqual(op, "l.add"),
											func() any {
												return alOr(
													alEqual(op, "l.sub"),
													func() any {
														return alOr(
															xaBeLeafIvCmpOpP(op),
															func() any {
																return alAnd(
																	g,
																	func() any {
																		return (alEqual(op, "l.and") || alEqual(op, "l.or") || alEqual(op, "l.xor"))
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						),
						func() any {
							return xaBeLeafUbR12ReadsP(ref, xaAirInstArgs(alHead(is)))
						},
					),
					func() any {
						return alOr(
							alAnd(
								g,
								func() any {
									return alAnd(
										alEqual(op, "l.and"),
										func() any {
											return xaBeLeafUbR12ShrReadP(ref, xaAirInstArgs(alHead(is)))
										},
									)
								},
							),
							func() any {
								return alAnd(
									alEqual(op, "l.shl"),
									func() any {
										return xaBeLeafRwSarSrc(ref, xaBeLeafRwVname(xaBeLeafRwArg(alHead(is), 0)))
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return xaBeLeafUbR12Is(ref, alTail(is), alCons(xaBeLeafRwD0(alHead(is)), acc), g)
	} else {
		return xaBeLeafUbR12Is(ref, alTail(is), acc, g)
	}
}

func xaBeLeafUbR12ReadsP(ref any, os any) any {
	if (os == nil) {
		return nil
	} else if alTruthy(xaBeLeafRwShlSrc(ref, xaBeLeafRwVname(alHead(os)))) {
		return true
	} else {
		return xaBeLeafUbR12ReadsP(ref, alTail(os))
	}
}

// Audited AIR-L allowlist of unified leaf clones (Section 3.3): pure scalar ops, scalar FP, `ffi`-capable foreign
// memory ops, carry/overflow, and division (destination `i64`). Every other opcode fails closed.
func xaBeLeafUbOpOkP(op any) any {
	return alOr(
		xaBeX64LeafAirOpOkP(op),
		func() any {
			return xaSetHas(
				op,
				" l.fadd l.fsub l.fmul l.fdiv l.fsqrt l.ffloor l.fceil l.ftrunc l.fmin l.fmax l.fcmp l.cvt.f64.i64 l.bitcast l.i64.to.ptr l.alloca l.load l.loadx l.store l.storex l.memcpy l.cvt.f64.f32 l.cvt.f32.f64 l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.sdiv l.srem l.udiv l.urem ",
			)
		},
	)
}

// True when `l.load`/`l.store`/`l.loadx`/`l.storex` instruction `i` in block `bn` accesses an `l.alloca (i N)` base
// strictly within `[0, N)` as proven by analysis `an` (so stack scratch can never overwrite frame/caller memory).
func xaBeLeafUbAllocaMemOkP(ref any, an any, bn any, i any) any {
	op := xaBeLeafRwOp(i)
	as := xaAirInstArgs(i)
	ty := func() any { if (pairp(as) && pairp(alHead(as)) && alEq(alHead(alHead(as)), alSym("imm-type"))) { return alStr(nth(1, alHead(as))) }; return "" }()
	sz := func() any {
		if alEqual(ty, "i8") {
			return 1
		} else if alEqual(ty, "i16") {
			return 2
		} else if (alEqual(ty, "i32") || alEqual(ty, "f32")) {
			return 4
		} else if (alEqual(ty, "i64") || alEqual(ty, "f64")) {
			return 8
		} else {
			return 0
		}
	}()
	ai := func() any { if ((sz > 0) && pairp(alTail(as))) { return xaBeLeafRwDop(ref, xaBeLeafRwVname(nth(1, as)), "l.alloca") }; return nil }()
	a0 := func() any { if alTruthy(ai) { return xaBeLeafRwArg(ai, 0) }; return nil }()
	asz := func() any {
		if (pairp(a0) &&
			alEq(alHead(a0), alSym("imm-i")) &&
			numberp(nth(1, a0)) &&
			(!(f64p(nth(1, a0)))) &&
			(nth(1, a0) >= 1) &&
			(nth(1, a0) <= 2048)) {
			return nth(1, a0)
		} else {
			return nil
		}
	}()
	if (asz == nil) {
		return nil
	} else if (alEqual(op, "l.load") || alEqual(op, "l.store")) {
		return (pairp(nth(2, as)) &&
			alEq(alHead(nth(2, as)), alSym("imm-i")) &&
			numberp(nth(1, nth(2, as))) &&
			(!(f64p(nth(1, nth(2, as))))) &&
			(nth(1, nth(2, as)) >= 0) &&
			((nth(1, nth(2, as)) + sz) <= asz))
	} else if ((alEqual(op, "l.loadx") || alEqual(op, "l.storex")) &&
		alTruthy(bn) &&
		(!(alEq(an, alSym("fail")))) &&
		pairp(nth(3, as)) &&
		alEq(alHead(nth(3, as)), alSym("imm-i")) &&
		numberp(nth(1, nth(3, as))) &&
		(!(f64p(nth(1, nth(3, as))))) &&
		pairp(nth(4, as)) &&
		alEq(alHead(nth(4, as)), alSym("imm-i")) &&
		numberp(nth(1, nth(4, as))) &&
		(!(f64p(nth(1, nth(4, as)))))) {
		sc := nth(1, nth(3, as))
		disp := nth(1, nth(4, as))
		av := xaBeLeafRwAv(an, bn, nth(2, as))
		return ((sc > 0) &&
			(sc <= 8) &&
			vecp(av) &&
			(((sc * xaBeLeafIvLo(av)) + disp) >= 0) &&
			((((sc * xaBeLeafIvHi(av)) + disp) + sz) <= asz))
	} else {
		return nil
	}
}

// True when operand o names a `ptr-raw` value (produced by `l.i64.to.ptr`).
func xaBeLeafUbPtrP(ref any, o any) any {
	return (!(xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "l.i64.to.ptr") == nil))
}

// True when every site in `ss` is a proven in-bounds read-only load on immutable `.rodata` entry `re` via `(var nm)`.
// Byte-buffer LUTs (`'str`, `'u8v`) admit `i8`/`i16`/`i32`/`i64` loads (`bytes-u16-at`, `bytes-u32-at`, `bytes-i64-at`,
// `bytes-u64-at`), and all LUT kinds admit constant base offsets `disp >= base` (`C + idx`) proven strictly in `[0, n*eb)`.
func xaBeLeafUbRoSitesOkP(an any, nm any, re any, ss any) any {
	if (ss == nil) {
		return true
	} else {
		s := alHead(ss)
		instP := alEq(nth(1, s), alSym("inst"))
		bn := nth(0, s)
		i := nth(2, s)
		op := func() any { if alTruthy(instP) { return xaBeLeafRwOp(i) }; return "" }()
		as := func() any { if alTruthy(instP) { return xaAirInstArgs(i) }; return nil }()
		k := alHead(re)
		n := nth(1, re)
		na := xaListLen(as)
		ty := func() any { if (pairp(as) && pairp(alHead(as)) && alEq(alHead(alHead(as)), alSym("imm-type"))) { return alStr(nth(1, alHead(as))) }; return "" }()
		md := func() any {
			if alEq(k, alSym("str")) {
				return []any{"i8", 1, 6, 14}
			} else if alEq(k, alSym("vec")) {
				return []any{"val", 8, 3, 11}
			} else if alEq(k, alSym("u8v")) {
				return []any{"i8", 1, 3, 11}
			} else if alEq(k, alSym("i32v")) {
				return []any{"i32", 4, 3, 11}
			} else {
				return []any{"i64", 8, 3, 11}
			}
		}()
		ety := nth(0, md)
		eb := nth(1, md)
		loOff := nth(2, md)
		base := nth(3, md)
		byteP := (alEq(k, alSym("str")) || alEq(k, alSym("u8v")))
		aw := func() any {
			if alEqual(ty, ety) {
				return eb
			} else if alTruthy(byteP) {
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
		}()
		ok := func() any {
			if (alEqual(op, "l.load") &&
				(na == 3) &&
				alTruthy(xaBeLeafRwVarP(nth(1, as), nm)) &&
				pairp(nth(2, as)) &&
				alEq(alHead(nth(2, as)), alSym("imm-i")) &&
				numberp(nth(1, nth(2, as))) &&
				(!(f64p(nth(1, nth(2, as)))))) {
				off := nth(1, nth(2, as))
				return alOr(
					(alEqual(ty, "i64") && (off == loOff)),
					func() any {
						return alAnd(
							(aw > 0),
							func() any {
								return alAnd(
									(off >= base),
									func() any {
										return alAnd(
											(((off - base) + aw) <= (n * eb)),
											func() any {
												return alOr(byteP, func() any { return (((off - base) & alWrap((eb - 1))) == 0) })
											},
										)
									},
								)
							},
						)
					},
				)
			} else if (alEqual(op, "l.loadx") &&
				(na == 5) &&
				alTruthy(xaBeLeafRwVarP(nth(1, as), nm)) &&
				(aw > 0) &&
				pairp(nth(3, as)) &&
				alEq(alHead(nth(3, as)), alSym("imm-i")) &&
				numberp(nth(1, nth(3, as))) &&
				(!(f64p(nth(1, nth(3, as))))) &&
				pairp(nth(4, as)) &&
				alEq(alHead(nth(4, as)), alSym("imm-i")) &&
				numberp(nth(1, nth(4, as))) &&
				(!(f64p(nth(1, nth(4, as)))))) {
				sc := nth(1, nth(3, as))
				disp := nth(1, nth(4, as))
				av := func() any { if alEq(an, alSym("fail")) { return nil }; return xaBeLeafRwAv(an, bn, nth(2, as)) }()
				return alAnd(
					vecp(av),
					func() any {
						return alAnd(
							(disp >= base),
							func() any {
								return func() any {
									if alTruthy(byteP) {
										return (((sc == 1) || (sc == 2) || (sc == 4) || (sc == 8)) &&
											(((sc * xaBeLeafIvLo(av)) + (disp - base)) >= 0) &&
											((((sc * xaBeLeafIvHi(av)) + (disp - base)) + aw) <= n))
									} else {
										return alAnd(
											((disp - base) <= (n * eb)),
											func() any {
												return alAnd(
													(((disp - base) & alWrap((eb - 1))) == 0),
													func() any {
														return alOr(
															((sc == eb) &&
																(((sc * xaBeLeafIvLo(av)) + (disp - base)) >= 0) &&
																((((sc * xaBeLeafIvHi(av)) + (disp - base)) + eb) <= (n * eb))),
															func() any {
																return alAnd(
																	(eb == 8),
																	func() any {
																		return alAnd(
																			(sc == 1),
																			func() any {
																				return alAnd(
																					xaBeLeafIvZ(av),
																					func() any {
																						return (((xaBeLeafIvLo(av) + (disp - base)) >= 0) &&
																							(((xaBeLeafIvHi(av) + (disp - base)) + 8) <= (n * 8)))
																					},
																				)
																			},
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
							},
						)
					},
				)
			} else {
				return nil
			}
		}()
		return alAnd(ok, func() any { return xaBeLeafUbRoSitesOkP(an, nm, re, alTail(ss)) })
	}
}

// True when SSA name `nm` is an immutable `.rodata` LUT `val` (`val-ro`) whose EVERY use is a proven in-bounds
// read-only load (never escapes to `ret`, stores, calls, or block-param edges).
func xaBeLeafUbRoValP(ref any, an any, nm any) any {
	ro := alGet(ref, "ro")
	i := func() any { if (mapp(ro) && (alLen(ro) > 0) && alTruthy(nm)) { return xaBeLeafRwDop(ref, nm, "h.const") }; return nil }()
	a0 := func() any { if (alTruthy(i) && alEqual(xaBeLeafRwDty(i), "val")) { return xaBeLeafRwArg(i, 0) }; return nil }()
	re := func() any { if (pairp(a0) && alEq(alHead(a0), alSym("imm-data")) && alHas(ro, alStr(nth(1, a0)))) { return alGet(ro, alStr(nth(1, a0))) }; return nil }()
	return alAnd(
		re,
		func() any {
			return alAnd(
				(!(alEq(an, alSym("fail")))),
				func() any {
					return xaBeLeafUbRoSitesOkP(an, nm, re, xaBeLeafRwSites(ref, nm))
				},
			)
		},
	)
}

// Per-instruction obligation: allowlisted op; `h.const` an in-range fixnum `val` or non-escaping `val-ro` LUT;
// foreign memory on `ptr-raw` bases (or read-only `val-ro` LUT bases); `l.memcpy` length `0 <= k <= 64`;
// `l.i64.to.ptr` carrying `("cap" "ffi")`; no residual `"u32"` on a division; overflow/division destinations `i64`.
func xaBeLeafUbInstOkAnP(ref any, an any, bn any, i any) any {
	op := xaBeLeafRwOp(i)
	a0 := xaBeLeafRwArg(i, 0)
	as := xaAirInstArgs(i)
	return alAnd(
		xaBeLeafUbOpOkP(op),
		func() any {
			return func() any {
				if alEqual(op, "h.const") {
					return alAnd(
						alEqual(xaBeLeafRwDty(i), "val"),
						func() any {
							return alAnd(
								pairp(a0),
								func() any {
									return alOr(
										alAnd(alEq(alHead(a0), alSym("imm-i")), func() any { return xaBeLeafIvFixP(nth(1, a0)) }),
										func() any {
											return alAnd(
												alEq(alHead(a0), alSym("imm-data")),
												func() any {
													return xaBeLeafUbRoValP(ref, an, xaBeLeafRwD0(i))
												},
											)
										},
									)
								},
							)
						},
					)
				} else if alEqual(op, "l.alloca") {
					return (alEqual(xaBeLeafRwDty(i), "ptr") &&
						pairp(a0) &&
						alEq(alHead(a0), alSym("imm-i")) &&
						numberp(nth(1, a0)) &&
						(!(f64p(nth(1, a0)))) &&
						(nth(1, a0) >= 1) &&
						(nth(1, a0) <= 2048) &&
						(xaBeLeafRwR5aTa(ref, alGet(ref, "order"), nil, 0) <= 2048))
				} else if (alEqual(op, "l.load") || alEqual(op, "l.loadx")) {
					return alAnd(
						pairp(a0),
						func() any {
							return alAnd(
								alEq(alHead(a0), alSym("imm-type")),
								func() any {
									return alAnd(
										func() any {
											ty := alStr(nth(1, a0))
											return (alEqual(ty, "i8") ||
												alEqual(ty, "i16") ||
												alEqual(ty, "i32") ||
												alEqual(ty, "i64") ||
												alEqual(ty, "f32") ||
												alEqual(ty, "f64") ||
												alEqual(ty, "val"))
										}(),
										func() any {
											return alOr(
												alAnd(
													(!(alEqual(alStr(nth(1, a0)), "val"))),
													func() any {
														return xaBeLeafUbPtrP(ref, xaBeLeafRwArg(i, 1))
													},
												),
												func() any {
													return alOr(
														alAnd(
															(!(alGet(ref, "ro") == nil)),
															func() any {
																return xaBeLeafUbRoValP(ref, an, xaBeLeafRwVname(xaBeLeafRwArg(i, 1)))
															},
														),
														func() any {
															return alAnd(alGet(ref, "has-alloca"), func() any { return xaBeLeafUbAllocaMemOkP(ref, an, bn, i) })
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				} else if (alEqual(op, "l.store") || alEqual(op, "l.storex")) {
					return alAnd(
						pairp(a0),
						func() any {
							return alAnd(
								alEq(alHead(a0), alSym("imm-type")),
								func() any {
									return alAnd(
										func() any {
											ty := alStr(nth(1, a0))
											return (alEqual(ty, "i8") ||
												alEqual(ty, "i16") ||
												alEqual(ty, "i32") ||
												alEqual(ty, "i64") ||
												alEqual(ty, "f32") ||
												alEqual(ty, "f64"))
										}(),
										func() any {
											return alOr(
												xaBeLeafUbPtrP(ref, xaBeLeafRwArg(i, 1)),
												func() any {
													return alAnd(alGet(ref, "has-alloca"), func() any { return xaBeLeafUbAllocaMemOkP(ref, an, bn, i) })
												},
											)
										},
									)
								},
							)
						},
					)
				} else if alEqual(op, "l.memcpy") {
					return alAnd(
						(xaListLen(as) == 3),
						func() any {
							return alAnd(
								xaBeLeafUbPtrP(ref, nth(0, as)),
								func() any {
									return alAnd(
										xaBeLeafUbPtrP(ref, nth(1, as)),
										func() any {
											return (pairp(nth(2, as)) &&
												alEq(alHead(nth(2, as)), alSym("imm-i")) &&
												(nth(1, nth(2, as)) >= 0) &&
												(nth(1, nth(2, as)) <= 64))
										},
									)
								},
							)
						},
					)
				} else if alEqual(op, "l.i64.to.ptr") {
					c := xaAirVGetAttr(xaAirInstAttrs(i), "cap")
					return alAnd(c, func() any { return alEqual(alStr(alTail(c)), "ffi") })
				} else if (alEqual(op, "l.sdiv") ||
					alEqual(op, "l.srem") ||
					alEqual(op, "l.udiv") ||
					alEqual(op, "l.urem")) {
					return (alEqual(xaBeLeafRwDty(i), "i64") && (xaAirVGetAttr(xaAirInstAttrs(i), "u32") == nil))
				} else {
					return true
				}
			}()
		},
	)
}

// Every instruction of every block satisfies its obligation.
func xaBeLeafUbInstsOkAnP(ref any, an any, ns any) any {
	if (ns == nil) {
		return true
	} else if alTruthy(xaBeLeafUbIsOkAnP(ref, an, alHead(ns), xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return xaBeLeafUbInstsOkAnP(ref, an, alTail(ns))
	} else {
		return nil
	}
}

func xaBeLeafUbIsOkAnP(ref any, an any, bn any, is any) any {
	if (is == nil) {
		return true
	} else if alTruthy(xaBeLeafUbInstOkAnP(ref, an, bn, alHead(is))) {
		return xaBeLeafUbIsOkAnP(ref, an, bn, alTail(is))
	} else {
		return nil
	}
}

func xaBeLeafUbInstsOkP(ref any, ns any) any {
	ra := xaBeLeafRwAn(ref)
	return xaBeLeafUbInstsOkAnP(alHead(ra), alTail(ra), ns)
}

// Terminator obligation: `jump`, `br`, `switch`, `ret`, or `(trap "leaf_bail")` with zero extra operands;
// strict bailouts require strict `touched-effect == false` (`tch`), and only per-site verified `R8e` blocks
// in `r8eb` may use read-only `wr-touched == false` (`wtch`).
func xaBeLeafUbTermsOkP(ref any, ns any, tch any, wtch any, r8eb any) any {
	if (ns == nil) {
		return true
	} else if alTruthy(func() any {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		op := xaBeLeafRwTop(b)
		return alOr(
			alEqual(op, "jump"),
			func() any {
				return alOr(
					alEqual(op, "br"),
					func() any {
						return alOr(
							alEqual(op, "switch"),
							func() any {
								return alOr(
									alEqual(op, "ret"),
									func() any {
										return alAnd(
											xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)),
											func() any {
												return (!(alHas(func() any { if (mapp(r8eb) && alHas(r8eb, bn)) { return wtch }; return tch }(), bn)))
											},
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
		return xaBeLeafUbTermsOkP(ref, alTail(ns), tch, wtch, r8eb)
	} else {
		return nil
	}
}

// Closed-sort obligation for every `val` value (instruction destinations and block/function parameters): it must be
// `val-fx` (re-derived `Z` at its definition); any `val` with no sort (nil, BigInt, heap, boxes) declines.
func xaBeLeafUbValsFxP(ref any, an any, ns any) any {
	if (ns == nil) {
		return true
	} else if alTruthy(xaBeLeafUbBlkValsFxP(ref, an, alHead(ns))) {
		return xaBeLeafUbValsFxP(ref, an, alTail(ns))
	} else {
		return nil
	}
}

func xaBeLeafUbBlkValsFxP(ref any, an any, bn any) any {
	b := xaBeLeafRwBlk(ref, bn)
	return alAnd(
		xaBeLeafUbNamesFxP(ref, an, bn, xaBeLeafUbValNames(xaBeLeafRbParams(b), nil)),
		func() any {
			return xaBeLeafUbNamesFxP(ref, an, bn, xaBeLeafUbValDsts(xaBeLeafRbInsts(b), nil))
		},
	)
}

func xaBeLeafUbValNames(ps any, acc any) any {
	if (ps == nil) {
		return acc
	} else if alEqual(alStr(xaAirVParamType(alHead(ps))), "val") {
		return xaBeLeafUbValNames(alTail(ps), alCons(alHead(alHead(ps)), acc))
	} else {
		return xaBeLeafUbValNames(alTail(ps), acc)
	}
}

func xaBeLeafUbValDsts(is any, acc any) any {
	if (is == nil) {
		return acc
	} else {
		return xaBeLeafUbValDsts(alTail(is), xaBeLeafUbValNames(xaAirInstDsts(alHead(is)), acc))
	}
}

func xaBeLeafUbNamesFxP(ref any, an any, bn any, ns any) any {
	if (ns == nil) {
		return true
	} else if (alTruthy(xaBeLeafIvZ(xaBeLeafRwAv(an, bn, []any{alSym("var"), alHead(ns)}))) ||
		alTruthy(xaBeLeafUbRoValP(ref, an, alHead(ns)))) {
		return xaBeLeafUbNamesFxP(ref, an, bn, alTail(ns))
	} else {
		return nil
	}
}

// Representation tags are final and agree with the parameter carriers: `val` for `tagged-*`/`raw-i32`/`raw-u32`,
// `i64` for `raw-u64-mod`/`raw-bool`/`raw-ptr56`, `f64` for `raw-f64`.
func xaBeLeafUbTagsOkP(ref any, ps any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(func() any {
		tg := alGet(alGet(ref, "tags"), alHead(alHead(ps)))
		ty := alStr(xaAirVParamType(alHead(ps)))
		if (alEqual(tg, "tagged-61-signed") ||
			alEqual(tg, "tagged-60-unsigned") ||
			alEqual(tg, "tagged-56-ptr") ||
			alEqual(tg, "raw-i32") ||
			alEqual(tg, "raw-u32")) {
			return alEqual(ty, "val")
		} else if (alEqual(tg, "raw-u64-mod") || alEqual(tg, "raw-bool") || alEqual(tg, "raw-ptr56")) {
			return alEqual(ty, "i64")
		} else if alEqual(tg, "raw-f64") {
			return alEqual(ty, "f64")
		} else {
			return nil
		}
	}()) {
		return xaBeLeafUbTagsOkP(ref, alTail(ps))
	} else {
		return nil
	}
}

// True when ref contains a `(trap "leaf_bail")`.
func xaBeLeafUbHasBailP(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return true
	} else {
		return xaBeLeafUbHasBailP(ref, alTail(ns))
	}
}

// True when some instruction of ref is `l.i64.to.ptr`.
func xaBeLeafUbHasI2pP(ref any) any {
	return pairp(xaBeLeafUbInstsWhere(ref, alGet(ref, "order"), []any{"l.i64.to.ptr"}, nil, nil))
}

// Re-derived final obligations on ref (shared by the unboxer and the validator): the final post-fixpoint exists,
// tags and carriers agree, every instruction and terminator is admitted (Step 3f), every `val` is `val-fx`, the
// return type is the uniform type, and `(caps ffi)` covers every `l.i64.to.ptr`.
func xaBeLeafUbFinalOkP(ref any) any {
	ra := xaBeLeafRwAn(ref)
	ref1 := alHead(ra)
	an := alTail(ra)
	ns := alGet(ref1, "order")
	r8eb := alGet(ref1, "ro-err-blks")
	hasR8e := (mapp(r8eb) && (alLen(r8eb) > 0))
	tch := alTail(xaBeLeafRwTouchedCore(ref1, nil))
	wtch := func() any { if alTruthy(hasR8e) { return alTail(xaBeLeafRwTouchedCore(ref1, true)) }; return tch }()
	return alAnd(
		(!(alEq(an, alSym("fail")))),
		func() any {
			return alAnd(
				xaBeLeafUbTagsOkP(ref1, alGet(ref1, "params")),
				func() any {
					return alAnd(
						alEqual(alGet(ref1, "rets"), []any{xaBeLeafRwUniformRet(alGet(ref1, "cret"))}),
						func() any {
							return alAnd(
								xaBeLeafUbInstsOkAnP(ref1, an, ns),
								func() any {
									return alAnd(
										xaBeLeafUbTermsOkP(ref1, ns, tch, wtch, r8eb),
										func() any {
											return alAnd(
												xaBeLeafUbValsFxP(ref1, an, ns),
												func() any {
													return alOr(
														(!alTruthy(xaBeLeafUbHasI2pP(ref1))),
														func() any {
															return xaAirCapAllowedP(
																xaAirCapBit("ffi"),
																func() any {
																	c := alGet(ref1, "caps")
																	if (c == nil) {
																		return 0
																	} else {
																		return c
																	}
																}(),
															)
														},
													)
												},
											)
										},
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

// Used effect mask of AIR function f (body ops plus the loop `div` bit, as `xa-air-v-check-caps-and-effects`).
func xaBeLeafUbUsedEff(f any) any {
	blks := xaAirFnBlocks(f)
	res := xaAirVCapsEffBlks(
		blks,
		0,
		xaAirVNblks(blks),
		nil,
		xaAirFnCaps(f),
		map[any]any{},
		xaAirFnName(f),
		0,
		nil,
	)
	cfg := xaBeLeafIvCfg(f)
	rpo := func() any { if alEq(cfg, alSym("fail")) { return nil }; return xaBeLeafIvRpo(cfg) }()
	pos := xaBeLeafIvRpoPos(rpo, 0, map[any]any{})
	loopP := alAnd((!(alEq(cfg, alSym("fail")))), func() any { return xaBeLeafUbRetreatP(cfg, rpo, pos) })
	return (alHead(res) | func() any { if (alTruthy(loopP) && (xaAirVHasAttrP(xaAirFnAttrs(f), "total") == nil)) { return 64 }; return 0 }())
}

func xaBeLeafUbRetreatP(cfg any, rpo any, pos any) any {
	if (rpo == nil) {
		return nil
	} else if alTruthy(xaBeLeafUbRetreatRs(xaBeLeafIvSuccs(cfg, alHead(rpo)), alHead(rpo), pos)) {
		return true
	} else {
		return xaBeLeafUbRetreatP(cfg, alTail(rpo), pos)
	}
}

func xaBeLeafUbRetreatRs(rs any, b any, pos any) any {
	if (rs == nil) {
		return nil
	} else if (alGet(pos, nth(1, alHead(rs))) <= alGet(pos, b)) {
		return true
	} else {
		return xaBeLeafUbRetreatRs(alTail(rs), b, pos)
	}
}

// Build the unprivileged clone function from ref: recomputed `used-eff`, caps verbatim, fn-pre attributes, and NO
// `"no-tc"` / `"noguard"`.
func xaBeLeafUbMkUnpriv(ref any) any {
	f0 := xaBeLeafRwToFn(ref)
	ue := xaBeLeafUbUsedEff(f0)
	return xaAirMkFn(
		xaAirFnName(f0),
		xaAirFnParams(f0),
		xaAirFnRets(f0),
		ue,
		xaAirFnCaps(f0),
		xaAirFnBlocks(f0),
		xaAirFnValtbl(f0),
		xaAirFnValord(f0),
		xaAirFnBlkidx(f0),
		xaAirFnAttrs(f0),
	)
}

// Comparable form of an instruction: destinations, op, operands, attributes (facts and source spans excluded).
func xaBeLeafUbInstKey(i any) any {
	return []any{xaAirInstDsts(i), alStr(xaAirInstOp(i)), xaAirInstArgs(i), xaAirInstAttrs(i)}
}

func xaBeLeafUbTermKey(tm any) any {
	return []any{alStr(xaAirTermOp(tm)), xaAirTermArgs(tm)}
}

func xaBeLeafUbInstsKey(is any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeLeafUbInstsKey(is, alWrap((i + 1)), n, alCons(xaBeLeafUbInstKey(xaAirVInstAt(is, i)), acc))
	}
}

func xaBeLeafUbBlkKey(b any) any {
	return []any{
		xaAirBlkName(b),
		xaAirBlkParams(b),
		xaBeLeafUbInstsKey(xaAirBlkInsts(b), 0, xaAirVNinsts(xaAirBlkInsts(b)), nil),
		xaBeLeafUbTermKey(xaAirBlkTerm(b)),
		xaAirBlkAttrs(b),
	}
}

func xaBeLeafUbBlksKey(bs any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaBeLeafUbBlksKey(bs, alWrap((i + 1)), n, alCons(xaBeLeafUbBlkKey(xaAirVBlkAt(bs, i)), acc))
	}
}

// Exact equality of two AIR functions in name, parameters, return types, function attributes, `used-eff`, caps, and
// every block (labels, block parameters, ordered instructions with operands and attributes, terminators).
func xaBeLeafUbFnEqualP(a any, b any) any {
	return alAnd(
		alEqual(alStr(xaAirFnName(a)), alStr(xaAirFnName(b))),
		func() any {
			return alAnd(
				alEqual(xaAirFnParams(a), xaAirFnParams(b)),
				func() any {
					return alAnd(
						alEqual(xaAirFnRets(a), xaAirFnRets(b)),
						func() any {
							return alAnd(
								alEqual(xaAirFnAttrs(a), xaAirFnAttrs(b)),
								func() any {
									return alAnd(
										alEqual(xaAirFnEffects(a), xaAirFnEffects(b)),
										func() any {
											return alAnd(
												alEqual(xaAirFnCaps(a), xaAirFnCaps(b)),
												func() any {
													return func() any {
														ba := xaAirFnBlocks(a)
														bb := xaAirFnBlocks(b)
														return ((xaAirVNblks(ba) == xaAirVNblks(bb)) &&
															alEqual(xaBeLeafUbBlksKey(ba, 0, xaAirVNblks(ba), nil), xaBeLeafUbBlksKey(bb, 0, xaAirVNblks(bb), nil)))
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

// Effect trace of a block: in-order `(op . dst)` of its allocation, memory, TC, call, division, and FP instructions.
func xaBeLeafUbEffects(is any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := xaAirVInstAt(is, i)
		return xaBeLeafUbEffects(
			is,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(xaBeLeafRwEffectOpP(xaBeLeafRwOp(ins))) { return alCons(alCons(xaBeLeafRwOp(ins), xaBeLeafRwD0(ins)), acc) }; return acc }(),
		)
	}
}

// Suffix non-nil destination names of effect list es with sfx (preserving destination-less stores verbatim).
func xaBeLeafUbEffSfx(es any, sfx any, acc any) any {
	if (es == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbEffSfx(
			alTail(es),
			sfx,
			alCons(alCons(alHead(alHead(es)), func() any { if alTruthy(alTail(alHead(es))) { return alCat(alTail(alHead(es)), sfx) }; return nil }()), acc),
		)
	}
}

// Seed expected effect map `bn -> effects(bn)` from fn-pre blocks.
func xaBeLeafUbEffInit(bs any, i any, n any, em any) any {
	if (i >= n) {
		return em
	} else {
		b := xaAirVBlkAt(bs, i)
		return xaBeLeafUbEffInit(
			bs,
			alWrap((i + 1)),
			n,
			alPut(em, xaAirBlkName(b), xaBeLeafUbEffects(xaAirBlkInsts(b), 0, xaAirVNinsts(xaAirBlkInsts(b)), nil)),
		)
	}
}

// Duplicate origin effect trace into each R0 split copy with its suffix.
func xaBeLeafUbEffR0(orig any, copies any, base any, em any) any {
	if (copies == nil) {
		return em
	} else {
		c := alHead(copies)
		sfx := alSub(c, alLen(orig), alLen(c))
		return xaBeLeafUbEffR0(orig, alTail(copies), base, alPut(em, c, xaBeLeafUbEffSfx(base, sfx, nil)))
	}
}

// Replay chronological (oldest-first) log entries onto `(em . r8)` in O((|log| + total_split_copies) * max_blk_eff)
// (plus constant work per entry/copy when traces are empty; each `R0` entry fans out across all split copies in that
// entry, and the 4096-inst pre-unbox cap bounds input instructions rather than total copied trace volume): tracks exact
// ordered effects per block across R0 splits, R8 bailouts, R10m merges, fresh R6 blocks, and 4-tuple deletions;
// returns 'fail if any merge or deletion misses a block/effect.
func xaBeLeafUbEffReplay(es any, em any, r8 any) any {
	if (es == nil) {
		return alCons(em, r8)
	} else {
		e := alHead(es)
		tag := func() any { if pairp(e) { return nth(0, e) }; return nil }()
		if (alEq(tag, alSym("r0")) && pairp(nth(2, e))) {
			if (!(alHas(em, nth(1, e)))) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(
					alTail(es),
					alDel(xaBeLeafUbEffR0(nth(1, e), nth(2, e), alGet(em, nth(1, e)), em), nth(1, e)),
					r8,
				)
			}
		} else if ((alEq(tag, alSym("r0")) && alEq(nth(2, e), alSym("bail"))) || alEq(tag, alSym("r6ok"))) {
			return xaBeLeafUbEffReplay(alTail(es), alPut(em, nth(1, e), nil), r8)
		} else if alEq(tag, alSym("r8")) {
			return xaBeLeafUbEffReplay(alTail(es), alPut(em, nth(1, e), nil), alPut(r8, nth(1, e), true))
		} else if alEq(tag, alSym("r8edge")) {
			if alHas(em, nth(1, e)) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(alTail(es), alPut(em, nth(1, e), nil), alPut(r8, nth(1, e), true))
			}
		} else if alEq(tag, alSym("r10m")) {
			if ((!(alHas(em, nth(1, e)))) || (!(alHas(em, nth(2, e))))) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(
					alTail(es),
					alDel(alPut(em, nth(1, e), xaAppendFast(alGet(em, nth(1, e)), alGet(em, nth(2, e)))), nth(2, e)),
					r8,
				)
			}
		} else if alEq(tag, alSym("r5u64add")) {
			bn := func() any { if pairp(alTail(e)) { return nth(1, e) }; return nil }()
			if (!((xaListLen(e) == 5) &&
				(alEqual(nth(3, e), "l.urem") || alEqual(nth(3, e), "l.udiv")) &&
				alEq(nth(4, e), alSym("add")) &&
				alHas(em, bn))) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(
					alTail(es),
					alPut(em, bn, xaAppendFast(alGet(em, bn), []any{alCons(nth(3, e), nth(2, e))})),
					r8,
				)
			}
		} else if alEq(tag, alSym("r5aswap")) {
			bn := nth(1, e)
			dn := nth(2, e)
			sptr := nth(3, e)
			nst := nth(4, e)
			rep := func() any {
				if alHas(em, bn) {
					return xaBeLeafUbEffR5a(
						alGet(em, bn),
						alCons("call.rt", dn),
						alCons(alCons("l.alloca", sptr), xaBeLeafUbEffNst(nst, nil)),
						nil,
					)
				} else {
					return nil
				}
			}()
			if (rep == nil) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(alTail(es), alPut(em, bn, rep), r8)
			}
		} else if alEq(tag, alSym("r5aloop")) {
			bn := nth(1, e)
			idn := nth(2, e)
			dn := nth(3, e)
			sptr := nth(4, e)
			ih := nth(5, e)
			ib := nth(6, e)
			sp := func() any { if (alHas(em, bn) && (!(alHas(em, idn)))) { return xaBeLeafUbEffSplit(alGet(em, bn), dn, nil) }; return nil }()
			if (sp == nil) {
				return alSym("fail")
			} else {
				em1 := alPut(alPut(alPut(alPut(em, bn, xaAppendFast(alHead(sp), []any{alCons("l.alloca", sptr)})), ih, nil), ib, []any{alCons("l.storex", nil)}), idn, alTail(alTail(sp)))
				return xaBeLeafUbEffReplay(alTail(es), em1, r8)
			}
		} else if alEq(tag, alSym("r5fadd")) {
			bn := nth(1, e)
			dn := nth(2, e)
			op := nth(3, e)
			pos := nth(4, e)
			if (!(alHas(em, bn) && alEqual(op, "l.bitcast") && numberp(pos) && (pos >= 0))) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(
					alTail(es),
					alPut(em, bn, xaBeLeafUbEffInsAt(alGet(em, bn), pos, alCons(op, dn), nil)),
					r8,
				)
			}
		} else if alEq(tag, alSym("r17")) {
			bn := nth(1, e)
			jn := nth(2, e)
			dn := nth(3, e)
			peffs := nth(4, e)
			beffs := nth(5, e)
			bail := nth(6, e)
			sp := func() any { if (alHas(em, bn) && (!(alHas(em, jn)))) { return xaBeLeafUbEffSplit(alGet(em, bn), dn, nil) }; return nil }()
			if (sp == nil) {
				return alSym("fail")
			} else {
				em1 := alPut(alPut(em, bn, xaAppendFast(alHead(sp), peffs)), jn, alTail(alTail(sp)))
				em2 := xaBeLeafUbEffPutAll(beffs, em1)
				r81 := func() any { if alTruthy(bail) { return alPut(r8, bail, true) }; return r8 }()
				return xaBeLeafUbEffReplay(alTail(es), em2, r81)
			}
		} else if alEq(tag, alSym("r9g")) {
			dbn := nth(1, e)
			okn := nth(2, e)
			bln := nth(3, e)
			dn := nth(4, e)
			sp := func() any { if (alHas(em, dbn) && (!(alHas(em, okn))) && (!(alHas(em, bln)))) { return func() any { if alEq(dn, alSym("after-pure")) { return alCons(nil, alGet(em, dbn)) }; return xaBeLeafUbEffSplit(alGet(em, dbn), dn, nil) }() }; return nil }()
			if (sp == nil) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(
					alTail(es),
					alPut(alPut(alPut(em, dbn, alHead(sp)), okn, alTail(sp)), bln, nil),
					alPut(r8, bln, true),
				)
			}
		} else if (pairp(e) && (xaListLen(e) == 4) && alTruthy(xaBeLeafRwEffectOpP(nth(3, e)))) {
			bn := nth(1, e)
			it := alCons(nth(3, e), nth(2, e))
			if ((!(alHas(em, bn))) || (!(alTruthy(member(it, alGet(em, bn)))))) {
				return alSym("fail")
			} else {
				return xaBeLeafUbEffReplay(alTail(es), alPut(em, bn, xaBeLeafRwListRm(alGet(em, bn), it)), r8)
			}
		} else {
			return xaBeLeafUbEffReplay(alTail(es), em, r8)
		}
	}
}

// Complete, ordered effect accounting (Section 3.4 (b)), checked independently of the appliers: replays the log
// chronologically over `fn-pre`'s per-block effect traces (handling R0 splits, R8 bailouts, R10m merges, and every
// logged footprint deletion) and requires every surviving clone block to match its exact ordered effect list.
func xaBeLeafUbEffectsOkP(fnPre any, lfn any, log any) any {
	pb := xaAirFnBlocks(fnPre)
	em0 := xaBeLeafUbEffInit(pb, 0, xaAirVNblks(pb), map[any]any{})
	rep := xaBeLeafUbEffReplay(reverse(log), em0, map[any]any{})
	lb := xaAirFnBlocks(lfn)
	if alEq(rep, alSym("fail")) {
		return nil
	} else {
		return xaBeLeafUbEffectsChk(alHead(rep), alTail(rep), lb, 0, xaAirVNblks(lb))
	}
}

func xaBeLeafUbBlkIndex(bs any, i any, m any) any {
	if (i >= xaAirVNblks(bs)) {
		return m
	} else {
		return xaBeLeafUbBlkIndex(
			bs,
			alWrap((i + 1)),
			alPut(m, xaAirBlkName(xaAirVBlkAt(bs, i)), xaAirVBlkAt(bs, i)),
		)
	}
}

func xaBeLeafUbEffectsChk(em any, r8 any, lb any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		b := xaAirVBlkAt(lb, i)
		bn := xaAirBlkName(b)
		le := xaBeLeafUbEffects(xaAirBlkInsts(b), 0, xaAirVNinsts(xaAirBlkInsts(b)), nil)
		return alAnd(
			alHas(em, bn),
			func() any {
				return alAnd(
					alEqual(alGet(em, bn), le),
					func() any {
						return alAnd(
							alOr((!(alHas(r8, bn))), func() any { return xaBeLeafRwBailTermP(xaAirBlkTerm(b)) }),
							func() any {
								return xaBeLeafUbEffectsChk(em, r8, lb, alWrap((i + 1)), n)
							},
						)
					},
				)
			},
		)
	}
}

// Split effect list `es` at the first `(op . dn)` entry: returns `(pre . post)` or nil.
func xaBeLeafUbEffSplit(es any, dn any, pre any) any {
	if (es == nil) {
		return nil
	} else if alEqual(alTail(alHead(es)), dn) {
		return alCons(reverse(pre), es)
	} else {
		return xaBeLeafUbEffSplit(alTail(es), dn, alCons(alHead(es), pre))
	}
}

func xaBeLeafUbEffNst(k any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaBeLeafUbEffNst(alWrap((k - 1)), alCons(alCons("l.store", nil), acc))
	}
}

func xaBeLeafUbEffR5a(es any, old any, news any, pre any) any {
	if (es == nil) {
		return nil
	} else if alEqual(alHead(es), old) {
		return xaRevPrepend(pre, xaAppendFast(news, alTail(es)))
	} else {
		return xaBeLeafUbEffR5a(alTail(es), old, news, alCons(alHead(es), pre))
	}
}

func xaBeLeafUbEffPutAll(ps any, em any) any {
	if (ps == nil) {
		return em
	} else {
		return xaBeLeafUbEffPutAll(alTail(ps), alPut(em, alHead(alHead(ps)), alTail(alHead(ps))))
	}
}

// Insert one effect record `item` at index `k` of block effect list `es` (for `R5fadd` bitcast replay).
func xaBeLeafUbEffInsAt(es any, k any, item any, pre any) any {
	if ((k <= 0) || (es == nil)) {
		return xaRevPrepend(pre, alCons(item, es))
	} else {
		return xaBeLeafUbEffInsAt(alTail(es), alWrap((k - 1)), item, alCons(alHead(es), pre))
	}
}

// Single O(|log|) pass building `(mm rm r0s r8m)` maps for O(N + |log|) exit accounting.
func xaBeLeafUbExitMaps(es any, mm any, rm any, r0s any, r8m any) any {
	if (es == nil) {
		return []any{mm, rm, r0s, r8m}
	} else {
		e := alHead(es)
		tag := func() any { if pairp(e) { return nth(0, e) }; return nil }()
		if alEq(tag, alSym("r10m")) {
			return xaBeLeafUbExitMaps(
				alTail(es),
				func() any { if alHas(mm, nth(2, e)) { return mm }; return alPut(mm, nth(2, e), nth(1, e)) }(),
				rm,
				r0s,
				r8m,
			)
		} else if alEq(tag, alSym("r9g")) {
			return xaBeLeafUbExitMaps(
				alTail(es),
				func() any { if alHas(mm, nth(1, e)) { return mm }; return alPut(mm, nth(1, e), nth(2, e)) }(),
				rm,
				r0s,
				alPut(r8m, nth(3, e), true),
			)
		} else if alEq(tag, alSym("r5aloop")) {
			return xaBeLeafUbExitMaps(
				alTail(es),
				func() any { if alHas(mm, nth(1, e)) { return mm }; return alPut(mm, nth(1, e), nth(2, e)) }(),
				rm,
				r0s,
				r8m,
			)
		} else if alEq(tag, alSym("r17")) {
			return xaBeLeafUbExitMaps(
				alTail(es),
				func() any { if alHas(mm, nth(1, e)) { return mm }; return alPut(mm, nth(1, e), nth(2, e)) }(),
				rm,
				r0s,
				func() any { if alTruthy(nth(6, e)) { return alPut(r8m, nth(6, e), true) }; return r8m }(),
			)
		} else if alEq(tag, alSym("prune")) {
			return xaBeLeafUbExitMaps(alTail(es), mm, alPut(rm, nth(1, e), true), r0s, r8m)
		} else if (alEq(tag, alSym("r0")) && pairp(nth(2, e))) {
			return xaBeLeafUbExitMaps(alTail(es), mm, alPut(rm, nth(1, e), true), alPut(r0s, nth(1, e), true), r8m)
		} else if (alEq(tag, alSym("r8")) || alEq(tag, alSym("r8edge"))) {
			return xaBeLeafUbExitMaps(alTail(es), mm, rm, r0s, alPut(r8m, nth(1, e), true))
		} else {
			return xaBeLeafUbExitMaps(alTail(es), mm, rm, r0s, r8m)
		}
	}
}

// Follow R10m owner chain with path-compression memoization (`(owner . memo1)`), bounded at 1024 hops.
func xaBeLeafUbOwnerMemo(mm any, memo any, bn any) any {
	if alHas(memo, bn) {
		return alCons(alGet(memo, bn), memo)
	} else {
		return xaBeLeafUbOwnerWalk(mm, memo, bn, nil, 1024)
	}
}

func xaBeLeafUbOwnerWalk(mm any, memo any, cur any, trail any, fuel any) any {
	if alHas(memo, cur) {
		return alCons(alGet(memo, cur), xaBeLeafUbMemoFill(memo, trail, alGet(memo, cur)))
	} else if (fuel <= 0) {
		return alCons(cur, memo)
	} else if (!(alHas(mm, cur))) {
		return alCons(cur, xaBeLeafUbMemoFill(memo, alCons(cur, trail), cur))
	} else {
		return xaBeLeafUbOwnerWalk(mm, memo, alGet(mm, cur), alCons(cur, trail), alWrap((fuel - 1)))
	}
}

func xaBeLeafUbMemoFill(memo any, trail any, root any) any {
	if (trail == nil) {
		return memo
	} else {
		return xaBeLeafUbMemoFill(alPut(memo, alHead(trail), root), alTail(trail), root)
	}
}

// Exit accounting (Section 3.4 (b)), O(N + |log|): every `ret` / `trap` exit block of fn-pre appears in the clone
// in the same (or R10m-merged owning) block (`ret` stays `ret` or becomes R6 `br`; `trap` becomes R8
// `(trap "leaf_bail")`), or the log proves its block removed; non-exit blocks skip owner walks.
func xaBeLeafUbExitsOkP(fnPre any, lfn any, log any) any {
	ems := xaBeLeafUbExitMaps(reverse(log), map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{})
	return xaBeLeafUbExitsBlks(
		xaAirFnBlocks(fnPre),
		0,
		xaBeLeafUbBlkIndex(xaAirFnBlocks(lfn), 0, map[any]any{}),
		nth(0, ems),
		nth(1, ems),
		nth(2, ems),
		nth(3, ems),
		map[any]any{},
	)
}

func xaBeLeafUbExitsBlks(bs any, i any, lm any, mm any, rm any, r0s any, r8m any, memo any) any {
	if (i >= xaAirVNblks(bs)) {
		return true
	} else {
		b := xaAirVBlkAt(bs, i)
		op := alStr(xaAirTermOp(xaAirBlkTerm(b)))
		if (!(alEqual(op, "ret") || alEqual(op, "trap"))) {
			return xaBeLeafUbExitsBlks(bs, alWrap((i + 1)), lm, mm, rm, r0s, r8m, memo)
		} else {
			bn := xaAirBlkName(b)
			om := xaBeLeafUbOwnerMemo(mm, memo, bn)
			ow := alHead(om)
			memo1 := alTail(om)
			c := func() any { if alHas(lm, ow) { return alGet(lm, ow) }; return nil }()
			cop := func() any { if alTruthy(c) { return alStr(xaAirTermOp(xaAirBlkTerm(c))) }; return "" }()
			return alAnd(
				func() any {
					if (c == nil) {
						return (alHas(rm, bn) || alHas(rm, ow) || alHas(r0s, bn))
					} else if alEqual(op, "ret") {
						return alOr(
							alEqual(cop, "ret"),
							func() any {
								return alOr(
									alEqual(cop, "br"),
									func() any {
										return alAnd(xaBeLeafRwBailTermP(xaAirBlkTerm(c)), func() any { return alHas(r8m, ow) })
									},
								)
							},
						)
					} else {
						return alAnd(
							xaBeLeafRwBailTermP(xaAirBlkTerm(c)),
							func() any {
								return alOr(alHas(r8m, ow), func() any { return xaBeLeafRwBailTermP(xaAirBlkTerm(b)) })
							},
						)
					}
				}(),
				func() any {
					return xaBeLeafUbExitsBlks(bs, alWrap((i + 1)), lm, mm, rm, r0s, r8m, memo1)
				},
			)
		}
	}
}

// Replay script steps from ref, returning the final ref or 'fail at the first step that fails to re-prove or
// transitively prunes an `R8ncro`-excluded `div0`/scalar-FFI block tracked in `(get ref "r8ncro-excl")`.
func xaBeLeafUbReplay(ref any, steps any) any {
	if alTruthy(xaBeLeafRwExclMissingP(ref, alGet(ref, "r8ncro-excl"))) {
		return alSym("fail")
	} else if (steps == nil) {
		return ref
	} else {
		r := xaBeLeafUbStep(ref, alHead(steps))
		if alEq(r, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeLeafUbReplay(r, alTail(steps))
		}
	}
}

// Build packed module static-data descriptor `#(leaf-mod-data v-data-map bigs-map ro-map ro-vdm f64s-map)` once per module.
func xaBeLeafModDataPack(modData any) any {
	vr := func() any { if (modData == nil) { return alCons(map[any]any{}, nil) }; return xaAirVBuildDataMapOpts(modData, map[any]any{}, nil, nil) }()
	ro0 := xaBeLeafModRo(modData, map[any]any{})
	rv0 := func() any { if alHas(alHead(vr), "__leaf_crc32c_t0") { return map[any]any{} }; return alPut(map[any]any{}, "__leaf_crc32c_t0", "i32-vec") }()
	rvdm := xaBeLeafMdRoVdmKs(alHead(vr), mapKeys(ro0), rv0)
	if (!(alTail(vr) == nil)) {
		return nil
	} else {
		return []any{
			alSym("leaf-mod-data"),
			alHead(vr),
			xaBeLeafModBigs(modData, map[any]any{}),
			ro0,
			rvdm,
			xaBeLeafModF64s(modData, map[any]any{}),
		}
	}
}

// Collect static module `f64` constants (`label -> f64`) for compile-time `f64-vec` fill & `R5f` unboxing.
func xaBeLeafModF64s(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		d := alHead(ds)
		lbl := alStr(nth(0, d))
		kind := alStr(nth(1, d))
		pl := func() any { if (pairp(alTail(d)) && pairp(alTail(alTail(d)))) { return nth(2, d) }; return nil }()
		return xaBeLeafModF64s(
			alTail(ds),
			func() any { if (alEqual(kind, "f64") && f64p(pl)) { return alPut(m, lbl, pl) }; return m }(),
		)
	}
}

func xaBeLeafModBigs(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		d := alHead(ds)
		lbl := alStr(nth(0, d))
		kind := alStr(nth(1, d))
		pl := func() any { if (pairp(alTail(d)) && pairp(alTail(alTail(d)))) { return nth(2, d) }; return nil }()
		return xaBeLeafModBigs(
			alTail(ds),
			func() any { if (alEqual(kind, "bigint") && numberp(pl) && (!f64p(pl)) && (!alTruthy(xaBeLeafIvFixP(pl)))) { return alPut(m, lbl, pl) }; return m }(),
		)
	}
}

// Collect read-only LUT entries (`string`/`bytes` <= 16384 B; all-fixnum `vec`, `u8-vec`/`i32-vec`/`i64-vec` <= 1024 elems).
// Skips internal data (`rt_*`, `xbx_*`, `m4b_*`, `__leaf_*`) and checks `vec-len <= 1024` BEFORE list conversion (O(1)).
func xaBeLeafModRo(ds any, m any) any {
	if (ds == nil) {
		return m
	} else {
		d := alHead(ds)
		kind := alStr(nth(1, d))
		sP := (alEqual(kind, "string") || alEqual(kind, "bytes"))
		vP := ((!alTruthy(sP)) &&
			(alEqual(kind, "vec") ||
				alEqual(kind, "u8-vec") ||
				alEqual(kind, "i32-vec") ||
				alEqual(kind, "i64-vec")))
		if (!(alTruthy(sP) || alTruthy(vP))) {
			return xaBeLeafModRo(alTail(ds), m)
		} else {
			lbl := alStr(nth(0, d))
			pl := func() any { if (pairp(alTail(d)) && pairp(alTail(alTail(d)))) { return nth(2, d) }; return nil }()
			ent := func() any {
				if (alTruthy(xaBeLeafMdPrefixP(lbl, "rt_")) ||
					alTruthy(xaBeLeafMdPrefixP(lbl, "xbx_")) ||
					alTruthy(xaBeLeafMdPrefixP(lbl, "m4b_")) ||
					alTruthy(xaBeLeafMdPrefixP(lbl, "__leaf_"))) {
					return nil
				} else if (alTruthy(sP) && stringp(pl) && (alLen(pl) >= 1) && (alLen(pl) <= 16384)) {
					return []any{alSym("str"), alLen(pl), pl}
				} else if (alTruthy(vP) && ((vecp(pl) && (alLen(pl) >= 1) && (alLen(pl) <= 1024)) || pairp(pl))) {
					xs := xaBeX64VecToList(pl)
					n := xaListLen(xs)
					k := func() any {
						if alEqual(kind, "vec") {
							return alSym("vec")
						} else if alEqual(kind, "u8-vec") {
							return alSym("u8v")
						} else if alEqual(kind, "i32-vec") {
							return alSym("i32v")
						} else {
							return alSym("i64v")
						}
					}()
					if ((n >= 1) && (n <= 1024)) {
						return xaBeLeafModRoChk(xs, k, n, nil, nil)
					} else {
						return nil
					}
				} else {
					return nil
				}
			}()
			return xaBeLeafModRo(
				alTail(ds),
				func() any { if alTruthy(ent) { return alPut(m, lbl, ent) }; return m }(),
			)
		}
	}
}

func xaBeLeafModRoChk(xs any, k any, n any, mn any, mx any) any {
	r := xaBeLeafModRoLoop(xs, k, mn, mx, nil)
	if (r == nil) {
		return nil
	} else if alEq(k, alSym("vec")) {
		return []any{alSym("vec"), n, nth(0, r), nth(1, r), nth(2, r)}
	} else {
		return []any{k, n, nth(2, r)}
	}
}

func xaBeLeafModRoLoop(xs any, k any, mn any, mx any, acc any) any {
	if (xs == nil) {
		return []any{mn, mx, reverse(acc)}
	} else {
		e := alHead(xs)
		if (numberp(e) &&
			(!f64p(e)) &&
			alTruthy(func() any {
				if alEq(k, alSym("vec")) {
					return xaBeLeafIvFixP(e)
				} else if alEq(k, alSym("u8v")) {
					return ((e >= 0) && (e <= 255))
				} else if alEq(k, alSym("i32v")) {
					return ((e >= -2147483648) && (e <= 2147483647))
				} else {
					return ((e >= -9223372036854775808) && (e <= 9223372036854775807))
				}
			}())) {
			return xaBeLeafModRoLoop(
				alTail(xs),
				k,
				func() any { if ((mn == nil) || (e < mn)) { return e }; return mn }(),
				func() any { if ((mx == nil) || (e > mx)) { return e }; return mx }(),
				alCons(e, acc),
			)
		} else {
			return nil
		}
	}
}

func xaBeLeafMdVdm(md any) any {
	if (vecp(md) && (alLen(md) >= 3) && alEq(alVecRef(md, 0), alSym("leaf-mod-data"))) {
		return alVecRef(md, 1)
	} else {
		return map[any]any{}
	}
}

func xaBeLeafMdBigs(md any) any {
	if (vecp(md) && (alLen(md) >= 3) && alEq(alVecRef(md, 0), alSym("leaf-mod-data"))) {
		return alVecRef(md, 2)
	} else {
		return map[any]any{}
	}
}

func xaBeLeafMdRo(md any) any {
	if (vecp(md) && (alLen(md) >= 4) && alEq(alVecRef(md, 0), alSym("leaf-mod-data"))) {
		return alVecRef(md, 3)
	} else {
		return map[any]any{}
	}
}

// Return verified read-only data-type map for `mdata` (empty when `mdata` is nil).
func xaBeLeafMdRoVdm(mdata any) any {
	if (vecp(mdata) && (alLen(mdata) >= 5) && alEq(alVecRef(mdata, 0), alSym("leaf-mod-data"))) {
		return alVecRef(mdata, 4)
	} else {
		return map[any]any{}
	}
}

func xaBeLeafMdRoVdmKs(vdm any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaBeLeafMdRoVdmKs(
			vdm,
			alTail(ks),
			func() any { if alHas(vdm, alHead(ks)) { return alPut(acc, alHead(ks), alGet(vdm, alHead(ks))) }; return acc }(),
		)
	}
}

// Collect distinct `imm-data` label names referenced in AIR function `f` that exist in `mdata`'s read-only map.
func xaBeLeafFnRoLbls(f any, mdata any) any {
	ro := xaBeLeafMdRo(mdata)
	crcOk := alHas(xaBeLeafMdRoVdm(mdata), "__leaf_crc32c_t0")
	roP := (mapp(ro) && (alLen(ro) > 0))
	if ((!alTruthy(roP)) &&
		((!alTruthy(crcOk)) || (!(alTruthy(xaBeLeafFnHasOpP(f, []any{"l.loadx"})))))) {
		return nil
	} else {
		return mapKeys(xaBeLeafFnRoBlks(xaAirFnBlocks(f), 0, 0, ro, crcOk, map[any]any{}))
	}
}

func xaBeLeafFnRoBlks(bs any, i any, k any, ro any, crcOk any, acc any) any {
	if (i >= xaAirVNblks(bs)) {
		return acc
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(bs, i))
		if (k >= xaAirVNinsts(is)) {
			return xaBeLeafFnRoBlks(bs, alWrap((i + 1)), 0, ro, crcOk, acc)
		} else {
			ins := xaAirVInstAt(is, k)
			a0 := func() any { if alEqual(xaBeLeafRwOp(ins), "h.const") { return xaBeLeafRwArg(ins, 0) }; return nil }()
			nm := func() any { if (pairp(a0) && alEq(alHead(a0), alSym("imm-data"))) { return alStr(nth(1, a0)) }; return nil }()
			return xaBeLeafFnRoBlks(
				bs,
				i,
				alWrap((k + 1)),
				ro,
				crcOk,
				func() any { if (alTruthy(nm) && (alHas(ro, nm) || (alTruthy(crcOk) && alEqual(nm, "__leaf_crc32c_t0")))) { return alPut(acc, nm, true) }; return acc }(),
			)
		}
	}
}

// Canonical static `.rodata` symbol, clone `data-map` enrichment, and allowed label set.
func xaBeLeafRoAddDm(dm any, lbls any, ro any) any {
	if (lbls == nil) {
		return dm
	} else {
		l := alHead(lbls)
		re := func() any { if alHas(ro, l) { return alGet(ro, l) }; return []any{alSym("i32v"), 256, nil} }()
		return xaBeLeafRoAddDm(alPut(dm, l, []any{"leaf-ro", alCat("xa_lf_ro_", l), re}), alTail(lbls), ro)
	}
}

func xaBeLeafRoSymSet(lbls any, acc any) any {
	if (lbls == nil) {
		return acc
	} else {
		return xaBeLeafRoSymSet(alTail(lbls), alPut(acc, alCat("xa_lf_ro_", alHead(lbls)), true))
	}
}

// Scan `exp-ir` for referenced `xa_lf_ro_*` symbols and emit each referenced immutable `.rodata` table once.
func xaBeLeafCmodAddRo(expIr any, mdata any, cm any, isa any) any {
	if (expIr == nil) {
		return cm
	} else {
		used := xaBeLeafScanRoIr(expIr, isa, map[any]any{})
		if (alLen(used) == 0) {
			return cm
		} else {
			return xaBeLeafCmodEmitRoKs(mapKeys(used), xaBeLeafMdRo(mdata), cm)
		}
	}
}

func xaBeLeafScanRoIr(xs any, isa any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		ins := alHead(xs)
		lbl := func() any {
			if (pairp(ins) &&
				stringp(nth(2, ins)) &&
				((alEqual(isa, "x86-64") && alEqual(alHead(ins), 15)) ||
					((!(alEqual(isa, "x86-64"))) &&
						(alEq(alHead(ins), alSym("adr-lbl-add")) || alEq(alHead(ins), alSym("adr-lbl")))))) {
				return nth(2, ins)
			} else {
				return nil
			}
		}()
		return xaBeLeafScanRoIr(
			alTail(xs),
			isa,
			func() any { if (alTruthy(lbl) && alTruthy(xaBeLeafMdPrefixP(lbl, "xa_lf_ro_"))) { return alPut(acc, alSub(lbl, 9, alLen(lbl)), true) }; return acc }(),
		)
	}
}

func xaBeLeafCmodEmitRoKs(ks any, ro any, cm any) any {
	if (ks == nil) {
		return cm
	} else {
		l := alHead(ks)
		re := func() any {
			if alEqual(l, "__leaf_crc32c_t0") {
				return xaBeLeafCrc32cLoop(0, 0, 8, nil)
			} else if (mapp(ro) && alHas(ro, l)) {
				return alGet(ro, l)
			} else {
				return nil
			}
		}()
		if (re == nil) {
			return xaBeLeafCmodEmitRoKs(alTail(ks), ro, cm)
		} else {
			k := alHead(re)
			n := nth(1, re)
			dlbl := alCat("xa_lf_ro_", l)
			md := func() any {
				if alEq(k, alSym("str")) {
					return []any{16, 1, 17}
				} else if alEq(k, alSym("vec")) {
					return []any{104, 8, 16}
				} else if alEq(k, alSym("u8v")) {
					return []any{248, 1, 16}
				} else if alEq(k, alSym("i32v")) {
					return []any{184, 4, 16}
				} else {
					return []any{136, 8, 16}
				}
			}()
			al := xaBeX64AlignUp((nth(2, md) + (n * nth(1, md))), 8)
			cm1 := func() any {
				__th_1 := cm
				__th_2 := xaCmodEmitData([]any{50}, __th_1)
				__th_3 := xaCmodEmitData([]any{0, dlbl}, __th_2)
				__th_4 := xaCmodEmitData([]any{46, (nth(0, md) + (al * 256))}, __th_3)
				return xaCmodEmitData([]any{46, n}, __th_4)
			}()
			cm2 := func() any {
				if alEq(k, alSym("str")) {
					return xaCmodEmitData(
						[]any{49, alWrap((al - alWrap((16 + n))))},
						xaCmodEmitData([]any{48, nth(2, re)}, cm1),
					)
				} else if alEq(k, alSym("vec")) {
					return xaBeLeafEmitFixWords(nth(4, re), cm1)
				} else if alEq(k, alSym("u8v")) {
					return xaBeX64EmitByteListData(nth(2, re), cm1)
				} else if alEq(k, alSym("i32v")) {
					return xaBeX64EmitI32ListData(nth(2, re), cm1)
				} else {
					return xaBeX64EmitI64ListData(nth(2, re), cm1)
				}
			}()
			return xaBeLeafCmodEmitRoKs(alTail(ks), ro, cm2)
		}
	}
}

func xaBeLeafEmitFixWords(xs any, cm any) any {
	if (xs == nil) {
		return cm
	} else {
		return xaBeLeafEmitFixWords(alTail(xs), xaCmodEmitData([]any{46, (alHead(xs) * 8)}, cm))
	}
}

// Extract packed module data from leaf index `idx` (under symbol key `'xa-leaf-mod-data`), or nil.
func xaBeLeafIdxModData(idx any) any {
	if (mapp(idx) && alHas(idx, alSym("xa-leaf-mod-data"))) {
		return alGet(idx, alSym("xa-leaf-mod-data"))
	} else {
		return nil
	}
}

// Translation validator with optional packed module data `mdata`, returning final replay state `ref` or nil.
func xaBeLeafUbVerifyFnRefData(fnPre any, lfnUnpriv any, cps any, cret any, script any, mdata any) any {
	return xaBeLeafUbVerifyFnRefFrom(fnPre, lfnUnpriv, cps, cret, script, mdata, nil)
}

// The same, with pre `(k . ref-k)` (or nil) the replay of script's first k steps from fn-pre, computed once and shared by
// two scripts with that common prefix (replay is a pure function of the steps, so replaying the rest from ref-k is
// the replay of the whole script).
func xaBeLeafUbVerifyFnRefFrom(fnPre any, lfnUnpriv any, cps any, cret any, script any, mdata any, pre any) any {
	ref := func() any {
		if (!(alTruthy(xaBeLeafUbPreSizeOkP(fnPre)) && alTruthy(xaBeLeafUbSizeOkP(lfnUnpriv)))) {
			return alSym("fail")
		} else if pairp(pre) {
			if alEq(alTail(pre), alSym("fail")) {
				return alSym("fail")
			} else {
				return xaBeLeafUbReplay(alTail(pre), xaBeLeafUbDrop(script, alHead(pre)))
			}
		} else {
			return xaBeLeafUbReplay(
				xaBeLeafRwOfFnEx(
					fnPre,
					cps,
					cret,
					[]any{
						alSym("bigs-ro"),
						xaBeLeafMdBigs(mdata),
						xaBeLeafMdRo(mdata),
						alHas(xaBeLeafMdRoVdm(mdata), "__leaf_crc32c_t0"),
						func() any { if (vecp(mdata) && (alLen(mdata) >= 6)) { return alVecRef(mdata, 5) }; return map[any]any{} }(),
					},
				),
				script,
			)
		}
	}()
	if ((!(alEq(ref, alSym("fail")))) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(lfnUnpriv), "no-tc")))) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(lfnUnpriv), "noguard")))) &&
		alTruthy(xaBeLeafUbFinalOkP(ref)) &&
		alTruthy(func() any {
			rf := xaBeLeafUbMkUnpriv(ref)
			de := func() any {
				e := xaAirFnEffects(fnPre)
				if (e == nil) {
					return 0
				} else {
					return e
				}
			}()
			allow := (de | func() any { if alTruthy(xaBeLeafUbHasBailP(ref, alGet(ref, "order"))) { return 288 }; return 0 }())
			ue := xaAirFnEffects(rf)
			return alAnd(
				((ue & allow) == ue),
				func() any {
					return alAnd(
						xaBeLeafUbFnEqualP(rf, lfnUnpriv),
						func() any {
							return alAnd(
								xaBeLeafUbEffectsOkP(fnPre, lfnUnpriv, alGet(ref, "log")),
								func() any {
									return xaBeLeafUbExitsOkP(fnPre, lfnUnpriv, alGet(ref, "log"))
								},
							)
						},
					)
				},
			)
		}())) {
		return ref
	} else {
		return nil
	}
}

// Per-division witness table of clone f in AIR order (blocks, then instructions): one record `(name kind . val)` per AIR
// division keyed by its SSA destination name (the identity the selector tags its MIR division with in a clone context),
// with the validator's re-derived R9 witness `('w1 . u)` / `('w2 . sar-p)` from replay map nz, or `('none . nil)` for a
// division without one (Section 3.4: the validator passes the MIR verifier, per division, the witness kind and the
// expected copy-chain shape).
func xaBeLeafUbWits(f any, nz any) any {
	return xaBeLeafUbWitsB(
		xaAirFnBlocks(f),
		0,
		func() any { if (nz == nil) { return map[any]any{} }; return nz }(),
		nil,
	)
}

func xaBeLeafUbWitsB(bs any, i any, nz any, acc any) any {
	if (i >= xaAirVNblks(bs)) {
		return reverse(acc)
	} else {
		return xaBeLeafUbWitsB(
			bs,
			alWrap((i + 1)),
			nz,
			xaBeLeafUbWitsIs(xaAirBlkInsts(xaAirVBlkAt(bs, i)), 0, nz, acc),
		)
	}
}

func xaBeLeafUbWitsIs(is any, k any, nz any, acc any) any {
	if (k >= xaAirVNinsts(is)) {
		return acc
	} else {
		ins := xaAirVInstAt(is, k)
		d := xaBeLeafRwD0(ins)
		return xaBeLeafUbWitsIs(
			is,
			alWrap((k + 1)),
			nz,
			func() any {
				if alTruthy(func() any {
					o := xaBeLeafRwOp(ins)
					return (alEqual(o, "l.sdiv") || alEqual(o, "l.srem") || alEqual(o, "l.udiv") || alEqual(o, "l.urem"))
				}()) {
					return alCons(alCons(d, func() any { if (alTruthy(d) && alHas(nz, d) && pairp(alGet(nz, d))) { return alGet(nz, d) }; return alCons(alSym("none"), nil) }()), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Verify an AIR function unprivileged through `xa-air-v-verify-fn-opts2` with data-map `dm` and `allow-leaf-bail-p`.
func xaBeLeafUbVerifyAirDmP(f any, dm any, allowLeafBailP any) any {
	return alHead(xaAirVVerifyFnOpts2(
		f,
		nil,
		alPut(map[any]any{}, xaAirFnName(f), f),
		func() any { if mapp(dm) { return dm }; return map[any]any{} }(),
		nil,
		allowLeafBailP,
	))
}

// Verify an AIR function unprivileged against empty data-map (soundness backstop guaranteeing zero `imm-data` survives
// in `lfn-unpriv`; cold/dead static data in `fn-pre` pruned by R1/R8 or deleted by R10 is permitted before search).
func xaBeLeafUbVerifyAirP(f any, allowLeafBailP any) any {
	return xaBeLeafUbVerifyAirDmP(f, map[any]any{}, allowLeafBailP)
}

// Pre-unbox admission caps (paired with O(1) incremental def/use/pred index lookups, O(V + E) worklist touched
// propagation after NON_PRE seed classification, indexed W2 witness lookup, and a `1024 + 12 * (blks + insts)`
// applier-attempt cap; the cap bounds attempts, not per-attempt work such as R1/R8 CFG pruning) and tight post-unbox
// emitted-clone caps (Section 6.3, enforced on `lfn-unpriv` after dead cold-block pruning, DCE, and R10m merging).
func xaBeLeafUbPreMaxBlks() any {
	return 768
}

func xaBeLeafUbPreMaxInsts() any {
	return 4096
}

func xaBeLeafUbMaxBlks() any {
	return 384
}

func xaBeLeafUbMaxInsts() any {
	return 3072
}

func xaBeLeafUbNinsts(bs any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaBeLeafUbNinsts(
			bs,
			alWrap((i + 1)),
			n,
			alWrap((acc + xaAirVNinsts(xaAirBlkInsts(xaAirVBlkAt(bs, i))))),
		)
	}
}

func xaBeLeafUbPreSizeOkP(f any) any {
	bs := xaAirFnBlocks(f)
	nb := xaAirVNblks(bs)
	return ((nb <= xaBeLeafUbPreMaxBlks()) && (xaBeLeafUbNinsts(bs, 0, nb, 0) <= xaBeLeafUbPreMaxInsts()))
}

func xaBeLeafUbSizeOkP(f any) any {
	bs := xaAirFnBlocks(f)
	nb := xaAirVNblks(bs)
	return ((nb <= xaBeLeafUbMaxBlks()) && (xaBeLeafUbNinsts(bs, 0, nb, 0) <= xaBeLeafUbMaxInsts()))
}

// True when every C parameter type and the C return type are in the unified leaf signature gate (Section 3.1).
func xaBeLeafUbSigP(cps any, cret any) any {
	return alAnd(
		(alEqual(cret, "i64") ||
			alEqual(cret, "int") ||
			alEqual(cret, "u64") ||
			alEqual(cret, "i32") ||
			alEqual(cret, "u32") ||
			alEqual(cret, "bool") ||
			alEqual(cret, "void") ||
			alEqual(cret, "f64")),
		func() any {
			return xaBeLeafUbCpsOkP(cps)
		},
	)
}

func xaBeLeafUbCpsOkP(cps any) any {
	if (cps == nil) {
		return true
	} else if alTruthy(func() any {
		ty := xaBeX64ParamFty(alHead(cps))
		return (alEqual(ty, "i64") ||
			alEqual(ty, "int") ||
			alEqual(ty, "u64") ||
			alEqual(ty, "c-ptr") ||
			alEqual(ty, "i32") ||
			alEqual(ty, "u32") ||
			alEqual(ty, "bool") ||
			alEqual(ty, "f64"))
	}()) {
		return xaBeLeafUbCpsOkP(alTail(cps))
	} else {
		return nil
	}
}

// Collect non-entry `touched == false` blocks still holding an irreducible instruction, non-bail trap, or a NON_PRE
// instruction (such as an un-witnessed slow-path division) that strictly dominates a remaining irreducible block.
// Deepest non-entry `touched == false` strict dominator of any `touched == true` irreducible block in `ibs` (avoids
// bailing a live fast-path `l.alloc` when a sibling slow arm holds `touched == true` irreducible code).
func xaBeLeafUbR8ncIdomScan(ref any, an any, ns any, tch any, ibs any, best any) any {
	if (ns == nil) {
		if alTruthy(best) {
			return []any{best}
		} else {
			return nil
		}
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		bi := xaBeLeafIvBidx(an, bn)
		hit := alAnd(
			bi,
			func() any {
				return alAnd(
					(!(alHas(tch, bn))),
					func() any {
						return alAnd(
							(!alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))),
							func() any {
								return xaBeLeafUbDomAnyTchP(ref, an, alGet(an, "idom"), bi, tch, ibs)
							},
						)
					},
				)
			},
		)
		return xaBeLeafUbR8ncIdomScan(
			ref,
			an,
			alTail(ns),
			tch,
			ibs,
			func() any { if alTruthy(hit) { return bn }; return best }(),
		)
	}
}

func xaBeLeafUbDomAnyTchP(ref any, an any, idom any, bi any, tch any, ibs any) any {
	if (ibs == nil) {
		return nil
	} else {
		ti := alHead(ibs)
		tn := xaAirBlkName(xaAirVBlkAt(alGet(alGet(an, "cfg"), "blks"), ti))
		if (alHas(tch, tn) && (!(bi == ti)) && alTruthy(xaBeLeafIvDomP(idom, bi, ti))) {
			return true
		} else {
			return xaBeLeafUbDomAnyTchP(ref, an, idom, bi, tch, alTail(ibs))
		}
	}
}

func xaBeLeafUbR8ncCands(ref any) any {
	rt := xaBeLeafRwTouchedRes(ref)
	ref0 := alHead(rt)
	tch := alTail(rt)
	ra0 := xaBeLeafRwAn(ref0)
	ref1 := alHead(ra0)
	an := alTail(ra0)
	ord := alGet(ref1, "order")
	direct0 := func() any { if pairp(ord) { return xaBeLeafUbR8ncScan(ref1, alTail(ord), tch, nil) }; return nil }()
	nonDef := xaBeLeafUbR8ncNondef(ref1, direct0, nil)
	if pairp(nonDef) {
		return alCons(ref1, nonDef)
	} else {
		ibs := func() any { if alEq(an, alSym("fail")) { return nil }; return xaBeLeafUbIrredBidxs(ref1, an, alTail(ord), nil) }()
		doms := func() any { if (ibs == nil) { return nil }; return xaBeLeafUbR8ncDomScan(ref1, an, alTail(ord), tch, ibs, nil) }()
		idoms := func() any { if (pairp(doms) || (ibs == nil)) { return nil }; return xaBeLeafUbR8ncIdomScan(ref1, an, alTail(ord), tch, ibs, nil) }()
		if pairp(doms) {
			return alCons(ref1, doms)
		} else if pairp(idoms) {
			return alCons(ref1, idoms)
		} else if pairp(direct0) {
			return alCons(ref1, []any{alHead(reverse(direct0))})
		} else {
			return alCons(ref1, nil)
		}
	}
}

func xaBeLeafUbR8ncNondef(ref any, bs any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else {
		b := xaBeLeafRwBlk(ref, alHead(bs))
		return xaBeLeafUbR8ncNondef(
			ref,
			alTail(bs),
			func() any { if (alTruthy(b) && alTruthy(xaBeLeafUbDeferR8U64P(ref, b))) { return acc }; return alCons(alHead(bs), acc) }(),
		)
	}
}

func xaBeLeafUbR8ncScan(ref any, ns any, tch any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		hit := alAnd(
			(!(alHas(tch, bn))),
			func() any {
				return alAnd(
					(!alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))),
					func() any {
						return xaBeLeafRwHasIrredP(ref, b)
					},
				)
			},
		)
		return xaBeLeafUbR8ncScan(
			ref,
			alTail(ns),
			tch,
			func() any { if alTruthy(hit) { return alCons(bn, acc) }; return acc }(),
		)
	}
}

func xaBeLeafUbIrredBidxs(ref any, an any, ns any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		bi := xaBeLeafIvBidx(an, bn)
		return xaBeLeafUbIrredBidxs(
			ref,
			an,
			alTail(ns),
			func() any { if (alTruthy(bi) && alTruthy(xaBeLeafRwHasIrredP(ref, b))) { return alCons(bi, acc) }; return acc }(),
		)
	}
}

func xaBeLeafUbDomAnyP(idom any, bi any, ibs any) any {
	if (ibs == nil) {
		return nil
	} else if ((!(bi == alHead(ibs))) && alTruthy(xaBeLeafIvDomP(idom, bi, alHead(ibs)))) {
		return true
	} else {
		return xaBeLeafUbDomAnyP(idom, bi, alTail(ibs))
	}
}

func xaBeLeafUbR8ncDomScan(ref any, an any, ns any, tch any, ibs any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		bi := xaBeLeafIvBidx(an, bn)
		hit := alAnd(
			bi,
			func() any {
				return alAnd(
					(!(alHas(tch, bn))),
					func() any {
						return alAnd(
							(!alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))),
							func() any {
								return alAnd(
									xaBeLeafRwNonpreBlkAtP(ref, an, bn, b),
									func() any {
										return xaBeLeafUbDomAnyP(alGet(an, "idom"), bi, ibs)
									},
								)
							},
						)
					},
				)
			},
		)
		return xaBeLeafUbR8ncDomScan(
			ref,
			an,
			alTail(ns),
			tch,
			ibs,
			func() any { if alTruthy(hit) { return alCons(bn, acc) }; return acc }(),
		)
	}
}

// Scan non-entry blocks for `R8e` terminal cold-error candidates (`wr-touched[bn] == false`).
func xaBeLeafUbR8eScan(ref any, ns any, wt any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		hit := alAnd((!(alHas(wt, bn))), func() any { return xaBeLeafRwR8eBlkOkP(ref, b) })
		return xaBeLeafUbR8eScan(
			ref,
			alTail(ns),
			wt,
			func() any { if alTruthy(hit) { return alCons(bn, acc) }; return acc }(),
		)
	}
}

// True when any reachable block ends in a non-bail, non-`div0` `trap` terminator (triggers late `R8e` outlining
// even when all instructions in the function are already leaf-admissible, e.g. bare `(trap bounds)` after a load).
func xaBeLeafUbHasR8eTrapP(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafRwR8eTrapP(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return true
	} else {
		return xaBeLeafUbHasR8eTrapP(ref, alTail(ns))
	}
}

// Enqueue unvisited predecessor block names `prs` onto reverse-BFS worklist `wl` and visited map `vis`.
// local
func xaBeLeafUbRevEnq(prs any, wl any, vis any) any {
	if (prs == nil) {
		return alCons(wl, vis)
	} else if alHas(vis, alHead(prs)) {
		return xaBeLeafUbRevEnq(alTail(prs), wl, vis)
	} else {
		return xaBeLeafUbRevEnq(alTail(prs), alCons(alHead(prs), wl), alPut(vis, alHead(prs), true))
	}
}

// Reverse CFG BFS over `ref["preds"]` from seed list `wl`: returns map of every block that can reach a seed (`O(B+E)`).
// local
func xaBeLeafUbRevBfs(ref any, wl any, vis any) any {
	if (wl == nil) {
		return vis
	} else {
		pr := alGet(ref, "preds")
		prs := func() any { if alHas(pr, alHead(wl)) { return mapKeys(alGet(pr, alHead(wl))) }; return nil }()
		nx := xaBeLeafUbRevEnq(prs, alTail(wl), vis)
		return xaBeLeafUbRevBfs(ref, alHead(nx), alTail(nx))
	}
}

// Single-pass scan collecting irreducible-op and `"lv-bce-fh"` seeds as `(list ir-wl ir-vis lv-wl lv-vis)`.
// local
func xaBeLeafUbR8edgeSeeds(ref any, ns any, irWl any, irVis any, lvWl any, lvVis any) any {
	if (ns == nil) {
		return []any{irWl, irVis, lvWl, lvVis}
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		isIr := alAnd(b, func() any { return xaBeLeafRwHasIrredP(ref, b) })
		isLv := alAnd(b, func() any { return xaAirVHasAttrP(xaBeLeafRbAttrs(b), "lv-bce-fh") })
		return xaBeLeafUbR8edgeSeeds(
			ref,
			alTail(ns),
			func() any { if alTruthy(isIr) { return alCons(bn, irWl) }; return irWl }(),
			func() any { if alTruthy(isIr) { return alPut(irVis, bn, true) }; return irVis }(),
			func() any { if alTruthy(isLv) { return alCons(bn, lvWl) }; return lvWl }(),
			func() any { if alTruthy(isLv) { return alPut(lvVis, bn, true) }; return lvVis }(),
		)
	}
}

// True when an `"lv-bce-fh"` fast loop header is reachable within `fuel` `jump`/`br` hops from `wl` (`O(1)`).
// local
func xaBeLeafUbHasLvfhP(ref any, wl any, vis any, fuel any) any {
	if ((wl == nil) || (fuel <= 0)) {
		return nil
	} else {
		bn := alHead(wl)
		b := xaBeLeafRwBlk(ref, bn)
		if (b == nil) {
			return xaBeLeafUbHasLvfhP(ref, alTail(wl), vis, fuel)
		} else if alTruthy(xaAirVHasAttrP(xaBeLeafRbAttrs(b), "lv-bce-fh")) {
			return true
		} else {
			top := xaBeLeafRwTop(b)
			nx := func() any { if (alEqual(top, "jump") || alEqual(top, "br")) { return xaBeLeafUbCanRetEnq(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), alTail(wl), vis) }; return alCons(alTail(wl), vis) }()
			return xaBeLeafUbHasLvfhP(ref, alHead(nx), alTail(nx), alWrap((fuel - 1)))
		}
	}
}

// Check whether `R8edge` may bail PRE `br` arm `t-self` using precomputed `rir` and multi-source `rlv` (`O(1)`).
// local
func xaBeLeafUbR8edgeArmP(ref any, rir any, rlv any, tSelf any, tSib any) any {
	tb := xaBeLeafRwBlk(ref, tSelf)
	if (!(alTruthy(tb) &&
		alHas(rir, tSelf) &&
		(!alTruthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(tb)))) &&
		(!(alTruthy(xaAirVHasAttrP(xaBeLeafRbAttrs(tb), "lv-bce-fh")))))) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaBeLeafRbAttrs(tb), "loop-header")) {
		return true
	} else if ((alLen(rlv) == 0) || alHas(rlv, tSelf) || (!(alHas(rlv, tSib)))) {
		return nil
	} else {
		return xaBeLeafUbHasLvfhP(ref, []any{tSib}, alPut(map[any]any{}, tSib, true), 4)
	}
}

// Walk PRE `br` blocks in `ns` using precomputed `rir` and `rlv`, accumulating `(bn . slot)` `R8edge` candidates.
// local
func xaBeLeafUbR8edgeWalk(ref any, an any, ns any, tch any, rir any, rlv any, acc any) any {
	if (ns == nil) {
		return reverse(acc)
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		ok := alAnd(
			b,
			func() any {
				return ((!(alHas(tch, bn))) &&
					alEqual(xaBeLeafRwTop(b), "br") &&
					(!(alTruthy(xaBeLeafRwNonpreBlkAtP(ref, an, bn, b)))))
			},
		)
		ta := func() any { if alTruthy(ok) { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
		t1 := func() any { if (alTruthy(ok) && (xaListLen(ta) == 3)) { return nth(1, nth(1, ta)) }; return nil }()
		t2 := func() any { if (alTruthy(ok) && (xaListLen(ta) == 3)) { return nth(1, nth(2, ta)) }; return nil }()
		diff := alAnd(t1, func() any { return alAnd(t2, func() any { return (!(alEqual(t1, t2))) }) })
		acc1 := func() any { if (alTruthy(diff) && alTruthy(xaBeLeafUbR8edgeArmP(ref, rir, rlv, t1, t2))) { return alCons(alCons(bn, 1), acc) }; return acc }()
		acc2 := func() any { if (alTruthy(diff) && alTruthy(xaBeLeafUbR8edgeArmP(ref, rir, rlv, t2, t1))) { return alCons(alCons(bn, 2), acc1) }; return acc1 }()
		return xaBeLeafUbR8edgeWalk(ref, an, alTail(ns), tch, rir, rlv, acc2)
	}
}

// Scan PRE `br` blocks for `R8edge` bailout candidates in strict `O(B+E+I)` via two multi-source reverse BFS passes.
// local
func xaBeLeafUbR8edgeScan(ref any, an any, ns any, tch any, acc any) any {
	sd := xaBeLeafUbR8edgeSeeds(ref, ns, nil, map[any]any{}, nil, map[any]any{})
	rir := xaBeLeafUbRevBfs(ref, nth(0, sd), nth(1, sd))
	if (alLen(rir) == 0) {
		return nil
	} else {
		rlv := xaBeLeafUbRevBfs(ref, nth(2, sd), nth(3, sd))
		return xaBeLeafUbR8edgeWalk(ref, an, ns, tch, rir, rlv, acc)
	}
}

// Attempt each `(bn . slot)` `R8edge` candidate in `es` against state `s` until fuel runs out.
// local
func xaBeLeafUbTryR8edge(s any, rnd any, es any) any {
	if ((es == nil) || (nth(3, s) <= 0)) {
		return s
	} else {
		return xaBeLeafUbTryR8edge(
			xaBeLeafUbTry(s, []any{rnd, alSym("r8edge"), alHead(alHead(es)), alTail(alHead(es))}),
			rnd,
			alTail(es),
		)
	}
}

// Late `R8nc`/`R8e`/`R8ncro`/`R8edge` phase (up to `fuel` iterations): only runs after standard rounds stall with irreducible
// ops or `R8e`-eligible non-`div0` traps remaining; priority order: (1) direct `touched == false` non-deferred `R8nc`,
// (2) `wr-touched == false` terminal cold-error/trap blocks (`R8e`), (3) direct `wr-touched == false` non-deferred
// `R8ncro` (so cold arms after a hot load bail directly without bailing any hot dominating load block),
// (4) strict `touched == false` `R8nc` dominator/deferred fallback, (5) direct deferred `wr-touched == false` `R8ncro`
// (never runs `dom-scan`, so hot dominating load blocks are not selected solely for dominating an irreducible block).
func xaBeLeafUbR8ncPhase(s any, r any, cap_2 any, fuel any, usedP any) any {
	ref := nth(0, s)
	ord0 := alGet(ref, "order")
	if ((fuel <= 0) ||
		(nth(3, s) <= 0) ||
		(xaListLen(ord0) > xaBeLeafUbPreMaxBlks()) ||
		(alTruthy(xaBeLeafUbInstsOkP(ref, ord0)) && (!(alTruthy(xaBeLeafUbHasR8eTrapP(ref, ord0)))))) {
		return []any{s, r, usedP}
	} else {
		rt := xaBeLeafRwTouchedRes(ref)
		ref0 := alHead(rt)
		tch := alTail(rt)
		ord := alGet(ref0, "order")
		d0 := func() any { if pairp(ord) { return xaBeLeafUbR8ncScan(ref0, alTail(ord), tch, nil) }; return nil }()
		nd := xaBeLeafUbR8ncNondef(ref0, d0, nil)
		t1 := func() any { if pairp(nd) { return xaBeLeafUbTryEach([]any{ref0, nth(1, s), nil, nth(3, s)}, alWrap((r + 1)), alSym("r8nc"), nd) }; return nil }()
		if (alTruthy(t1) && alTruthy(nth(2, t1))) {
			return xaBeLeafUbR8ncStep(t1, alWrap((r + 1)), cap_2, fuel)
		} else {
			r0 := func() any { if alTruthy(t1) { return alWrap((r + 1)) }; return r }()
			s0 := func() any { if alTruthy(t1) { return t1 }; return []any{ref0, nth(1, s), nil, nth(3, s)} }()
			re := xaBeLeafRwTouchedCore(nth(0, s0), true)
			rref := alHead(re)
			wt := alTail(re)
			rord := alGet(rref, "order")
			es := func() any { if pairp(rord) { return xaBeLeafUbR8eScan(rref, alTail(rord), wt, nil) }; return nil }()
			t2 := func() any { if pairp(es) { return xaBeLeafUbTryEach([]any{rref, nth(1, s0), nil, nth(3, s0)}, alWrap((r0 + 1)), alSym("r8e"), es) }; return nil }()
			if (alTruthy(t2) && alTruthy(nth(2, t2))) {
				return xaBeLeafUbR8ncStep(t2, alWrap((r0 + 1)), cap_2, fuel)
			} else {
				r1 := func() any { if alTruthy(t2) { return alWrap((r0 + 1)) }; return r0 }()
				s1 := func() any { if alTruthy(t2) { return t2 }; return []any{rref, nth(1, s0), nil, nth(3, s0)} }()
				re1 := xaBeLeafRwTouchedCore(nth(0, s1), true)
				rref1 := alHead(re1)
				wt1 := alTail(re1)
				ro1 := alGet(rref1, "order")
				dr0 := func() any { if pairp(ro1) { return xaBeLeafUbR8ncScan(rref1, alTail(ro1), wt1, nil) }; return nil }()
				ndr := xaBeLeafUbR8ncNondef(rref1, dr0, nil)
				t3 := func() any {
					if pairp(ndr) {
						return xaBeLeafUbTryEach(
							[]any{rref1, nth(1, s1), nil, nth(3, s1)},
							alWrap((r1 + 1)),
							alSym("r8ncro"),
							ndr,
						)
					} else {
						return nil
					}
				}()
				if (alTruthy(t3) && alTruthy(nth(2, t3))) {
					res3 := xaBeLeafUbR8ncStepRo(t3, alWrap((r1 + 1)), cap_2, fuel)
					if alTruthy(res3) {
						return res3
					} else {
						return []any{s1, r1, usedP}
					}
				} else {
					r2 := func() any { if alTruthy(t3) { return alWrap((r1 + 1)) }; return r1 }()
					s2 := func() any { if alTruthy(t3) { return t3 }; return []any{rref1, nth(1, s1), nil, nth(3, s1)} }()
					rt2 := xaBeLeafRwTouchedRes(nth(0, s2))
					ra2 := xaBeLeafRwAn(alHead(rt2))
					es2 := func() any { if alEq(alTail(ra2), alSym("fail")) { return nil }; return xaBeLeafUbR8edgeScan(alHead(ra2), alTail(ra2), alGet(alHead(ra2), "order"), alTail(rt2), nil) }()
					t3b := func() any { if pairp(es2) { return xaBeLeafUbTryR8edge([]any{alHead(ra2), nth(1, s2), nil, nth(3, s2)}, alWrap((r2 + 1)), es2) }; return nil }()
					if (alTruthy(t3b) && alTruthy(nth(2, t3b))) {
						return xaBeLeafUbR8ncStep(t3b, alWrap((r2 + 1)), cap_2, fuel)
					} else {
						r2b := func() any { if alTruthy(t3b) { return alWrap((r2 + 1)) }; return r2 }()
						s2b := func() any { if alTruthy(t3b) { return t3b }; return []any{alHead(ra2), nth(1, s2), nil, nth(3, s2)} }()
						rc := xaBeLeafUbR8ncCands(nth(0, s2b))
						cs := alTail(rc)
						t4 := func() any {
							if pairp(cs) {
								return xaBeLeafUbTryEach(
									[]any{alHead(rc), nth(1, s2b), nil, nth(3, s2b)},
									alWrap((r2b + 1)),
									alSym("r8nc"),
									cs,
								)
							} else {
								return nil
							}
						}()
						if (alTruthy(t4) && alTruthy(nth(2, t4))) {
							return xaBeLeafUbR8ncStep(t4, alWrap((r2b + 1)), cap_2, fuel)
						} else {
							r3 := func() any { if alTruthy(t4) { return alWrap((r2b + 1)) }; return r2b }()
							s3 := func() any { if alTruthy(t4) { return t4 }; return []any{alHead(rc), nth(1, s2b), nil, nth(3, s2b)} }()
							re2 := xaBeLeafRwTouchedCore(nth(0, s3), true)
							rref2 := alHead(re2)
							wt2 := alTail(re2)
							ro2 := alGet(rref2, "order")
							cs2 := func() any { if pairp(ro2) { return xaBeLeafUbR8ncScan(rref2, alTail(ro2), wt2, nil) }; return nil }()
							t5 := func() any {
								if pairp(cs2) {
									return xaBeLeafUbTryEach(
										[]any{rref2, nth(1, s3), nil, nth(3, s3)},
										alWrap((r3 + 1)),
										alSym("r8ncro"),
										cs2,
									)
								} else {
									return nil
								}
							}()
							if (alTruthy(t5) && alTruthy(nth(2, t5))) {
								res5 := xaBeLeafUbR8ncStepRo(t5, alWrap((r3 + 1)), cap_2, fuel)
								if alTruthy(res5) {
									return res5
								} else {
									return []any{s3, r3, usedP}
								}
							} else {
								return []any{
									func() any { if alTruthy(t5) { return t5 }; return []any{rref2, nth(1, s3), nil, nth(3, s3)} }(),
									func() any { if alTruthy(t5) { return alWrap((r3 + 1)) }; return r3 }(),
									usedP,
								}
							}
						}
					}
				}
			}
		}
	}
}

// Resume standard unbox rounds after a successful `R8nc`/`R8e` step and recurse with `fuel - 1`.
func xaBeLeafUbR8ncStep(s1 any, r1 any, cap_2 any, fuel any) any {
	rr := xaBeLeafUbRounds(s1, alWrap((r1 + 1)), alWrap((r1 + 16)), xaBeLeafUbIrredCount(nth(0, s1)))
	return xaBeLeafUbR8ncPhase(alHead(rr), alTail(rr), cap_2, alWrap((fuel - 1)), true)
}

// Same as `xa-be-leaf-ub-r8nc-step` for `R8ncro`, verifying across resumed rounds AND subsequent late steps that no
// excluded `div0`/`rt_div_zero`/scalar-FFI block recorded in `"r8ncro-excl"` was transitively pruned.
func xaBeLeafUbR8ncStepRo(s1 any, r1 any, cap_2 any, fuel any) any {
	rr := xaBeLeafUbRounds(s1, alWrap((r1 + 1)), alWrap((r1 + 16)), xaBeLeafUbIrredCount(nth(0, s1)))
	s2 := alHead(rr)
	if alTruthy(xaBeLeafRwExclMissingP(nth(0, s2), alGet(nth(0, s2), "r8ncro-excl"))) {
		return nil
	} else {
		res := xaBeLeafUbR8ncPhase(s2, alTail(rr), cap_2, alWrap((fuel - 1)), true)
		if alTruthy(xaBeLeafRwExclMissingP(nth(0, nth(0, res)), alGet(nth(0, nth(0, res)), "r8ncro-excl"))) {
			return nil
		} else {
			return res
		}
	}
}

// Search-only profitability gate for `R8nc`-assisted clones: rejects degenerate error-only stubs that ONLY return
// negative error constants/phis with zero return-reaching foreign memory ops and zero non-negative fast-path returns.
func xaBeLeafUbR8ncProfitableP(ref any) any {
	return alOr(
		xaBeLeafUbHasRetMemOpP(ref, alGet(ref, "order")),
		func() any {
			return func() any {
				ra := xaBeLeafRwAn(ref)
				an := alTail(ra)
				return alAnd(
					(!(alEq(an, alSym("fail")))),
					func() any {
						return xaBeLeafUbHasGoodRetP(alHead(ra), an, alGet(ref, "order"), nil)
					},
				)
			}()
		},
	)
}

// True when at least one `ret` block is reachable in the CFG from block `bn` (rejects dead-load-then-always-bail stubs).
func xaBeLeafUbCanRetP(ref any, bn any) any {
	return xaBeLeafUbCanRetWl(ref, []any{bn}, alPut(map[any]any{}, bn, true))
}

func xaBeLeafUbCanRetWl(ref any, wl any, vis any) any {
	if (wl == nil) {
		return nil
	} else {
		bn := alHead(wl)
		b := xaBeLeafRwBlk(ref, bn)
		if (b == nil) {
			return xaBeLeafUbCanRetWl(ref, alTail(wl), vis)
		} else if alEqual(xaBeLeafRwTop(b), "ret") {
			return true
		} else {
			nx := xaBeLeafUbCanRetEnq(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), alTail(wl), vis)
			return xaBeLeafUbCanRetWl(ref, alHead(nx), alTail(nx))
		}
	}
}

func xaBeLeafUbCanRetEnq(rs any, wl any, vis any) any {
	if (rs == nil) {
		return alCons(wl, vis)
	} else {
		t1 := nth(1, alHead(rs))
		return xaBeLeafUbCanRetEnq(
			alTail(rs),
			func() any { if alHas(vis, t1) { return wl }; return alCons(t1, wl) }(),
			alPut(vis, t1, true),
		)
	}
}

func xaBeLeafUbHasRetMemOpP(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if (alTruthy(xaBeLeafUbIsMemP(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))))) &&
		alTruthy(xaBeLeafUbCanRetP(ref, alHead(ns)))) {
		return true
	} else {
		return xaBeLeafUbHasRetMemOpP(ref, alTail(ns))
	}
}

func xaBeLeafUbHasMemOpP(ref any, ns any) any {
	if (ns == nil) {
		return nil
	} else if alTruthy(xaBeLeafUbIsMemP(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, alHead(ns))))) {
		return true
	} else {
		return xaBeLeafUbHasMemOpP(ref, alTail(ns))
	}
}

func xaBeLeafUbIsMemP(is any) any {
	if (is == nil) {
		return nil
	} else if alTruthy(func() any {
		o := xaBeLeafRwOp(alHead(is))
		return (alEqual(o, "l.load") ||
			alEqual(o, "l.loadx") ||
			alEqual(o, "l.store") ||
			alEqual(o, "l.storex") ||
			alEqual(o, "l.memcpy"))
	}()) {
		return true
	} else {
		return xaBeLeafUbIsMemP(alTail(is))
	}
}

func xaBeLeafUbHasGoodRetP(ref any, an any, ns any, seenNonneg any) any {
	if (ns == nil) {
		return (xaListLen(seenNonneg) >= 2)
	} else {
		bn := alHead(ns)
		b := xaBeLeafRwBlk(ref, bn)
		ta := func() any { if alEqual(xaBeLeafRwTop(b), "ret") { return xaAirTermArgs(xaBeLeafRbTerm(b)) }; return nil }()
		o := func() any { if pairp(ta) { return alHead(ta) }; return nil }()
		if (o == nil) {
			return xaBeLeafUbHasGoodRetP(ref, an, alTail(ns), seenNonneg)
		} else if (pairp(o) && alEq(alHead(o), alSym("var"))) {
			if (xaBeLeafIvHi(xaBeLeafRwAv(an, bn, o)) >= 0) {
				return true
			} else {
				return xaBeLeafUbHasGoodRetP(ref, an, alTail(ns), seenNonneg)
			}
		} else if (pairp(o) && alEq(alHead(o), alSym("imm-i")) && numberp(nth(1, o)) && (nth(1, o) >= 0)) {
			return xaBeLeafUbHasGoodRetP(
				ref,
				an,
				alTail(ns),
				func() any { if alTruthy(member(nth(1, o), seenNonneg)) { return seenNonneg }; return alCons(nth(1, o), seenNonneg) }(),
			)
		} else {
			return xaBeLeafUbHasGoodRetP(ref, an, alTail(ns), seenNonneg)
		}
	}
}

// Run the unboxer search on fn-pre with optional packed module data `mdata`: `(lfn-unpriv script ref)` or nil.
func xaBeLeafUbSearchData(fnPre any, cps any, cret any, mdata any) any {
	return xaBeLeafUbSearchDataOpt(fnPre, cps, cret, mdata, true)
}

// The unboxer search with the untagging passes enabled only when untag-p: t tries both untagging variants, 'base
// only the base variant (R11p, R16, R12, R13, no loop-raw R14 / R12g), nil none.
func xaBeLeafUbSearchDataOpt(fnPre any, cps any, cret any, mdata any, untagP any) any {
	bs := xaAirFnBlocks(fnPre)
	nb0 := xaAirVNblks(bs)
	ni0 := xaBeLeafUbNinsts(bs, 0, nb0, 0)
	budget := alWrap((1024 + alWrap((12 * alWrap((nb0 + ni0))))))
	ref0 := alPut(alPut(xaBeLeafRwOfFnEx(
		fnPre,
		cps,
		cret,
		[]any{
			alSym("bigs-ro"),
			xaBeLeafMdBigs(mdata),
			xaBeLeafMdRo(mdata),
			alHas(xaBeLeafMdRoVdm(mdata), "__leaf_crc32c_t0"),
			func() any { if (vecp(mdata) && (alLen(mdata) >= 6)) { return alVecRef(mdata, 5) }; return map[any]any{} }(),
		},
	), "no-untag", (!alTruthy(untagP))), "no-loopraw", alEq(untagP, alSym("base")))
	s0 := xaBeLeafUbPhase0([]any{ref0, nil, nil, budget})
	cap_2 := xaBeLeafIvMin(64, alWrap((xaListLen(alGet(nth(0, s0), "order")) + 8)))
	rr0 := xaBeLeafUbRounds(s0, 1, cap_2, xaBeLeafUbIrredCount(nth(0, s0)))
	nc := func() any {
		if ((nth(3, alHead(rr0)) > 0) &&
			alTruthy(func() any {
				r0 := nth(0, alHead(rr0))
				o0 := alGet(nth(0, alHead(rr0)), "order")
				return alOr(
					(!(alTruthy(xaBeLeafUbInstsOkP(r0, o0)))),
					func() any {
						return xaBeLeafUbHasR8eTrapP(r0, o0)
					},
				)
			}())) {
			return xaBeLeafUbR8ncPhase(alHead(rr0), alTail(rr0), cap_2, 8, nil)
		} else {
			return []any{alHead(rr0), alTail(rr0), nil}
		}
	}()
	sNc := nth(0, nc)
	rNc := nth(1, nc)
	usedNc := nth(2, nc)
	sm := func() any { if ((nth(3, sNc) > 0) && (xaListLen(alGet(nth(0, sNc), "order")) > xaBeLeafUbMaxBlks())) { return xaBeLeafUbMerge(sNc, alWrap((rNc + 1)), 16) }; return sNc }()
	s1 := func() any { if ((nth(3, sm) <= 0) || (xaListLen(alGet(nth(0, sm), "order")) > xaBeLeafUbMaxBlks())) { return sm }; return xaBeLeafUbFinish(sm, alWrap((rNc + 2)), usedNc) }()
	out := xaBeLeafUbSearchOut(s1, usedNc)
	if (alTruthy(out) && alTruthy(xaBeLeafUbRuleInP(nth(1, out), alSym("r14"))) && (xaListLen(s1) > 4)) {
		return []any{nth(0, out), nth(1, out), nth(2, out), xaBeLeafUbSearchOut(nth(4, s1), usedNc)}
	} else {
		return out
	}
}

// Final checks of a finished search state: `(u script ref)` or nil.
func xaBeLeafUbSearchOut(s1 any, usedNc any) any {
	ref := nth(0, s1)
	if ((nth(3, s1) > 0) &&
		(xaListLen(alGet(ref, "order")) <= xaBeLeafUbMaxBlks()) &&
		((!alTruthy(usedNc)) || alTruthy(xaBeLeafUbR8ncProfitableP(ref))) &&
		alTruthy(xaBeLeafUbFinalOkP(ref))) {
		u := xaBeLeafUbMkUnpriv(ref)
		if alTruthy(xaBeLeafUbSizeOkP(u)) {
			return []any{u, reverse(nth(1, s1)), ref}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Unified AIR-L leaf pipeline (Section 3.1 Steps 2-4) with optional packed module data `mdata`:
// returns `(lfn lfn-unpriv script tags wits)` with `lfn = lfn-unpriv + ("no-tc" "noguard")` and the tags and per-division
// witnesses re-derived by the validator's replay, or nil to decline cleanly.
func xaBeLeafUnifyData(fn any, cps any, cret any, mdata any) any {
	return xaBeLeafUnifyDataOpt(fn, cps, cret, mdata, true)
}

// The unified pipeline with the untagging passes enabled only when untag-p (t, 'base or nil, as in
// `xa-be-leaf-ub-search-data-opt`). A search whose clone the unprivileged verifier or the replay rejects is redone
// with the base variant when it carried a loop-raw R14 step, and otherwise without untagging (the drivers likewise
// retry when an untagged clone declines in the backend), so untagging never costs an export its leaf.
func xaBeLeafUnifyDataOpt(fn any, cps any, cret any, mdata any, untagP any) any {
	if ((!(alTruthy(xaBeLeafUbSigP(cps, cret)))) ||
		(!(xaListLen(xaAirFnParams(fn)) == xaListLen(cps))) ||
		(!alTruthy(xaBeLeafUbPreSizeOkP(fn))) ||
		(!(alTruthy(xaBeLeafUbVerifyAirDmP(fn, xaBeLeafMdVdm(mdata), nil))))) {
		return nil
	} else {
		sr := xaBeLeafUbSearchDataOpt(fn, cps, cret, mdata, untagP)
		pre := func() any { if (alTruthy(sr) && pairp(nth(3, sr))) { return xaBeLeafUbSharedPre(fn, cps, cret, mdata, nth(1, sr), nth(1, nth(3, sr))) }; return nil }()
		r := func() any { if alTruthy(sr) { return xaBeLeafUnifyCheck(fn, sr, cps, cret, mdata, pre) }; return nil }()
		if pairp(r) {
			if alTruthy(nth(3, sr)) {
				return xaAppendFast(r, []any{xaBeLeafUnifyCheck(fn, nth(3, sr), cps, cret, mdata, pre)})
			} else {
				return r
			}
		} else if alEq(r, alSym("bad")) {
			return nil
		} else if (alTruthy(sr) && alEq(untagP, true) && alTruthy(xaBeLeafUbRuleInP(nth(1, sr), alSym("r14")))) {
			return xaBeLeafUnifyDataOpt(fn, cps, cret, mdata, alSym("base"))
		} else if (alTruthy(sr) && alTruthy(untagP) && alTruthy(xaBeLeafUbUntagScriptP(nth(1, sr)))) {
			return xaBeLeafUnifyDataOpt(fn, cps, cret, mdata, nil)
		} else {
			return nil
		}
	}
}

// Shared prefix replay `(k . ref-k)` of scripts a and b: k their common prefix length and ref-k the replay of those
// steps from fn ('fail when the prefix fails), so the loop-raw and base results each replay only their own suffix.
func xaBeLeafUbSharedPre(fn any, cps any, cret any, mdata any, a any, b any) any {
	k := xaBeLeafUbCommonLen(a, b, 0)
	return alCons(k, xaBeLeafUbReplayN(
		xaBeLeafRwOfFnEx(
			fn,
			cps,
			cret,
			[]any{
				alSym("bigs-ro"),
				xaBeLeafMdBigs(mdata),
				xaBeLeafMdRo(mdata),
				alHas(xaBeLeafMdRoVdm(mdata), "__leaf_crc32c_t0"),
				func() any { if (vecp(mdata) && (alLen(mdata) >= 6)) { return alVecRef(mdata, 5) }; return map[any]any{} }(),
			},
		),
		a,
		k,
	))
}

// Length of the common prefix of step lists a and b.
func xaBeLeafUbCommonLen(a any, b any, k any) any {
	if (pairp(a) && pairp(b) && alEqual(alHead(a), alHead(b))) {
		return xaBeLeafUbCommonLen(alTail(a), alTail(b), alWrap((k + 1)))
	} else {
		return k
	}
}

// Replay the first n steps of steps on ref: the resulting ref, or 'fail (enforcing `"r8ncro-excl"` across prefixes).
func xaBeLeafUbReplayN(ref any, steps any, n any) any {
	if alTruthy(xaBeLeafRwExclMissingP(ref, alGet(ref, "r8ncro-excl"))) {
		return alSym("fail")
	} else if ((n <= 0) || (steps == nil)) {
		return ref
	} else {
		r := xaBeLeafUbStep(ref, alHead(steps))
		if alEq(r, alSym("fail")) {
			return alSym("fail")
		} else {
			return xaBeLeafUbReplayN(r, alTail(steps), alWrap((n - 1)))
		}
	}
}

// steps without its first n elements.
func xaBeLeafUbDrop(steps any, n any) any {
	if ((n <= 0) || (steps == nil)) {
		return steps
	} else {
		return xaBeLeafUbDrop(alTail(steps), alWrap((n - 1)))
	}
}

// Verify and replay one search result sr `(u script ref ...)`: `(lfn u script tags wits)`, nil when the unprivileged
// verifier or the replay rejects it, or 'bad when only the final attribute check fails. pre is the shared prefix
// replay of `xa-be-leaf-ub-verify-fn-ref-from` (or nil).
func xaBeLeafUnifyCheck(fn any, sr any, cps any, cret any, mdata any, pre any) any {
	vref := func() any { if (alTruthy(sr) && alTruthy(xaBeLeafUbVerifyAirDmP(nth(0, sr), xaBeLeafMdRoVdm(mdata), true))) { return xaBeLeafUbVerifyFnRefFrom(fn, nth(0, sr), cps, cret, nth(1, sr), mdata, pre) }; return nil }()
	if (vref == nil) {
		return nil
	} else {
		u := nth(0, sr)
		lfn := xaAirMkFn(
			xaAirFnName(u),
			xaAirFnParams(u),
			xaAirFnRets(u),
			xaAirFnEffects(u),
			xaAirFnCaps(u),
			xaAirFnBlocks(u),
			xaAirFnValtbl(u),
			xaAirFnValord(u),
			xaAirFnBlkidx(u),
			xaAppendFast(xaAirFnAttrs(u), []any{"no-tc", "noguard"}),
		)
		if alTruthy(xaBeLeafUbAttrsDeltaP(lfn, u)) {
			w0 := xaBeLeafUbWits(u, alGet(vref, "nz"))
			r8eb := alGet(vref, "ro-err-blks")
			return []any{
				lfn,
				u,
				nth(1, sr),
				alGet(vref, "tags"),
				func() any { if (mapp(r8eb) && (alLen(r8eb) > 0)) { return alCons(alCons(alSym("ro-err"), r8eb), w0) }; return w0 }(),
			}
		} else {
			return alSym("bad")
		}
	}
}

func xaBeLeafUnify(fn any, cps any, cret any) any {
	return xaBeLeafUnifyData(fn, cps, cret, nil)
}

// `lfn` differs from `lfn-unpriv` in exactly the two function attributes `"no-tc"` and `"noguard"` and nothing else.
func xaBeLeafUbAttrsDeltaP(lfn any, u any) any {
	return (alEqual(xaAirFnAttrs(lfn), xaAppendFast(xaAirFnAttrs(u), []any{"no-tc", "noguard"})) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(u), "no-tc")))) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(u), "noguard")))) &&
		alEqual(xaAirFnParams(lfn), xaAirFnParams(u)) &&
		alEqual(xaAirFnRets(lfn), xaAirFnRets(u)) &&
		alEq(xaAirFnBlocks(lfn), xaAirFnBlocks(u)) &&
		alEqual(xaAirFnEffects(lfn), xaAirFnEffects(u)) &&
		alEqual(xaAirFnCaps(lfn), xaAirFnCaps(u)))
}

// True when AIR function f contains a `(trap "leaf_bail")` terminator.
func xaBeLeafFnHasBailP(f any) any {
	return xaBeLeafFnBailBlks(xaAirFnBlocks(f), 0)
}

func xaBeLeafFnBailBlks(bs any, i any) any {
	if (i >= xaAirVNblks(bs)) {
		return nil
	} else if alTruthy(xaBeLeafRwBailTermP(xaAirBlkTerm(xaAirVBlkAt(bs, i)))) {
		return true
	} else {
		return xaBeLeafFnBailBlks(bs, alWrap((i + 1)))
	}
}

// Representation tags of the C parameters in order, from the unified result's tag map.
func xaBeLeafUbTagList(fps any, m any) any {
	return xaBeLeafUbTagListAcc(fps, m, nil)
}

func xaBeLeafUbTagListAcc(fps any, m any, acc any) any {
	if (fps == nil) {
		return reverse(acc)
	} else {
		return xaBeLeafUbTagListAcc(alTail(fps), m, alCons(alGet(m, xaAirVParamName(alHead(fps))), acc))
	}
}

// Backend entry: the unified clone `(lfn . tags)` (tags in C parameter order) of export fn, or nil. These f64 entries
// compile one clone with no machine-level variant choice, so they use the base untagging variant.
func xaBeLeafUnboxAirTags(fn any, params any, retTy any) any {
	r := xaBeLeafUnifyDataOpt(fn, params, retTy, nil, alSym("base"))
	if (r == nil) {
		return nil
	} else {
		return alCons(nth(0, r), xaBeLeafUbTagList(xaAirFnParams(fn), nth(3, r)))
	}
}

// Unified AIR-L leaf pipeline with optional Wave 4A-2 helper splicing (Section 3.1 Step 2) and module static data:
// when fn contains direct module-local calls/tailcalls, splices the acyclic helper DAG from fn-map into `fn-pre`
// first, then runs Step 3-4.
func xaBeLeafUnifyModData(fn any, fnMap any, cps any, cret any, mdata any) any {
	return xaBeLeafUnifyModDataOpt(fn, fnMap, cps, cret, mdata, true)
}

// The same with the untagging passes enabled only when untag-p.
func xaBeLeafUnifyModDataOpt(fn any, fnMap any, cps any, cret any, mdata any, untagP any) any {
	fnPre := xaBeLeafSpliceHelpers(fn, fnMap)
	if (fnPre == nil) {
		return nil
	} else {
		return xaBeLeafUnifyDataOpt(fnPre, cps, cret, mdata, untagP)
	}
}

// Backend entry of the unified clone drivers with optional helper splicing and module static data: `(lfn tags wits)` or nil.
func xaBeLeafUnboxAirWitsModData(fn any, fnMap any, params any, retTy any, mdata any) any {
	return xaBeLeafUnboxAirWitsModDataOpt(fn, fnMap, params, retTy, mdata, true)
}

// The same with the untagging passes enabled only when untag-p: `(lfn tags wits retry)`, retry non-nil when the
// replayed script applied an untagging step (R11p, R16, R12, R13), so a backend decline of this clone is retried without
// them (a clone that qualifies is never compiled twice); retry is 'r9g when the script also has a guarded W2 injection
// (R9g), the one way untagging can add a bailout and so turn a Tier-1 clone into a Tier-2 one, and 'loopraw when it
// has a loop-raw R14 step, so the driver also compiles the base variant and keeps the better machine code.
func xaBeLeafUnboxAirWitsModDataOpt(fn any, fnMap any, params any, retTy any, mdata any, untagP any) any {
	r := xaBeLeafUnifyModDataOpt(fn, fnMap, params, retTy, mdata, untagP)
	return xaBeLeafUnboxWitsOf(fn, r)
}

// Driver view `(lfn tags wits retry [base])` of a unified result r (nil passes through); base is the driver view of the
// base-variant result r carries as its sixth element, when present.
func xaBeLeafUnboxWitsOf(fn any, r any) any {
	if (r == nil) {
		return nil
	} else {
		return xaAppendFast(
			xaBeLeafUnboxWits1(fn, r),
			func() any { if pairp(nth(5, r)) { return []any{xaBeLeafUnboxWits1(fn, nth(5, r))} }; return nil }(),
		)
	}
}

// Driver view `(lfn tags wits retry)` of one unified result r.
func xaBeLeafUnboxWits1(fn any, r any) any {
	return []any{
		nth(0, r),
		xaBeLeafUbTagList(xaAirFnParams(fn), nth(3, r)),
		nth(4, r),
		func() any {
			if (!(alTruthy(xaBeLeafUbUntagScriptP(nth(2, r))))) {
				return nil
			} else if alTruthy(xaBeLeafUbRuleInP(nth(2, r), alSym("r14"))) {
				return alSym("loopraw")
			} else if alTruthy(xaBeLeafUbRuleInP(nth(2, r), alSym("r9g"))) {
				return alSym("r9g")
			} else {
				return true
			}
		}(),
	}
}

// Retry marker of a driver attempt on driver view u: `('loopraw . base-view)` for a loop-raw clone (base-view the
// precomputed base-variant view, or nil to recompute it), else u's retry (nil, t or 'r9g).
func xaBeLeafURetry(u any) any {
	if (!pairp(u)) {
		return nil
	} else if alEq(nth(3, u), alSym("loopraw")) {
		return alCons(alSym("loopraw"), nth(4, u))
	} else {
		return nth(3, u)
	}
}

// True when retry marker m names a loop-raw clone.
func xaBeLeafLooprawRetryP(m any) any {
	return (pairp(m) && alEq(alHead(m), alSym("loopraw")))
}

// Machine-level choice between a loop-raw clone a and the base-variant clone b (each `#(leaf-clone fast desc tier
// ...)`, or a non-vector for a decline): a only when it is a clone of no higher tier whose fast body has a strictly
// lower loop-weighted machine cost (`xa-be-leaf-mc-cost`), so the loop-raw variant never makes an export worse.
// Target td with the test-only `"leaf-force-loopraw"` tag keeps any loop-raw clone a (live tests of rejected clones).
func xaBeLeafPickLooprawTd(a any, b any, td any) any {
	if (vecp(a) && pairp(td) && alTruthy(xaTgtImplHasP(nth(7, td), "leaf-force-loopraw"))) {
		return a
	} else {
		return xaBeLeafPickLoopraw(a, b)
	}
}

func xaBeLeafPickLoopraw(a any, b any) any {
	if (!vecp(a)) {
		return b
	} else if (!vecp(b)) {
		return a
	} else if ((alVecRef(a, 3) <= alVecRef(b, 3)) &&
		(xaBeLeafMcCost(alVecRef(a, 1)) < xaBeLeafMcCost(alVecRef(b, 1)))) {
		return a
	} else {
		return b
	}
}

// Loop-weighted machine cost of a fast body (x86-64 or AArch64 instruction list): every instruction counts 1 and 16
// inside a loop, a span from a label to a later branch back to it (labels are `(0 name)` or `(lbl name)` items).
func xaBeLeafMcCost(is any) any {
	v := xaAirListToVec(is)
	return xaBeLeafMcCostAt(v, 0, alLen(v), xaBeLeafMcLoops(v, 0, alLen(v), map[any]any{}, nil), 0)
}

// True when instruction x is a label item.
func xaBeLeafMcLblP(x any) any {
	return (pairp(x) &&
		(alEqual(alHead(x), 0) || alEq(alHead(x), alSym("lbl"))) &&
		pairp(alTail(x)) &&
		stringp(nth(1, x)))
}

// Loop spans `(start . end)` of v: a non-label item at i whose last operand names a label already seen at j < i.
func xaBeLeafMcLoops(v any, i any, n any, seen any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		x := alVecRef(v, i)
		lp := xaBeLeafMcLblP(x)
		tl := func() any { if (pairp(x) && (!alTruthy(lp))) { return xaBeLeafMcLast(x) }; return nil }()
		j := func() any { if stringp(tl) { return alGet(seen, tl) }; return nil }()
		return xaBeLeafMcLoops(
			v,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(lp) { return alPut(seen, nth(1, x), i) }; return seen }(),
			func() any { if (j == nil) { return acc }; return alCons(alCons(j, i), acc) }(),
		)
	}
}

// Last element of list x.
func xaBeLeafMcLast(x any) any {
	if (alTail(x) == nil) {
		return alHead(x)
	} else {
		return xaBeLeafMcLast(alTail(x))
	}
}

// Sum of item costs of v from i: labels 0, items inside a loop span 16, others 1.
func xaBeLeafMcCostAt(v any, i any, n any, spans any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaBeLeafMcCostAt(
			v,
			alWrap((i + 1)),
			n,
			spans,
			alWrap((acc + func() any {
				if alTruthy(xaBeLeafMcLblP(alVecRef(v, i))) {
					return 0
				} else if alTruthy(xaBeLeafMcInSpanP(i, spans)) {
					return 16
				} else {
					return 1
				}
			}())),
		)
	}
}

// True when position i lies in one of spans.
func xaBeLeafMcInSpanP(i any, spans any) any {
	if (spans == nil) {
		return nil
	} else if ((i >= alHead(alHead(spans))) && (i <= alTail(alHead(spans)))) {
		return true
	} else {
		return xaBeLeafMcInSpanP(i, alTail(spans))
	}
}

// True when script sc holds a step of rule.
func xaBeLeafUbRuleInP(sc any, rule any) any {
	if (sc == nil) {
		return nil
	} else if alEq(nth(1, alHead(sc)), rule) {
		return true
	} else {
		return xaBeLeafUbRuleInP(alTail(sc), rule)
	}
}

// True when script sc holds an R11p, R12 or R13 step.
func xaBeLeafUbUntagScriptP(sc any) any {
	if (sc == nil) {
		return nil
	} else if alTruthy(func() any {
		__xar_case_k := nth(1, alHead(sc))
		switch __xar_case_k {
		case alSym("r11p"), alSym("r12"), alSym("r12g"), alSym("r13"), alSym("r14"), alSym("r16"):
			return true
		default:
			return nil
		}
	}()) {
		return true
	} else {
		return xaBeLeafUbUntagScriptP(alTail(sc))
	}
}

// True when tags only use the representations the shared legacy (freestanding) leaf entries pack identically.
func xaBeLeafLegacyTagsP(tags any) any {
	if (tags == nil) {
		return true
	} else if alTruthy(func() any {
		tg := alHead(tags)
		return (alEqual(tg, "tagged-61-signed") ||
			alEqual(tg, "tagged-60-unsigned") ||
			alEqual(tg, "raw-i32") ||
			alEqual(tg, "raw-u32") ||
			alEqual(tg, "raw-f64"))
	}()) {
		return xaBeLeafLegacyTagsP(alTail(tags))
	} else {
		return nil
	}
}

// Entry-packing view of C parameters under representation tags: `raw-u64-mod` -> "leaf-raw64" (no check, raw
// register), `raw-bool` -> "leaf-rawbool" (`zext(low8 != 0)`), `tagged-56-ptr` -> "leaf-ptr56" (`x >> 56 == 0`, `shl 3`),
// `raw-ptr56` -> "leaf-rawptr56" (`x >> 56 == 0`, raw register); every other parameter keeps its C type.
func xaBeLeafEntryParams(params any, tags any) any {
	return xaBeLeafEntryParamsAcc(params, tags, nil)
}

func xaBeLeafEntryParamsAcc(params any, tags any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		tg := func() any { if pairp(tags) { return alHead(tags) }; return nil }()
		nm := func() any { if pairp(alHead(params)) { return alHead(alHead(params)) }; return "p" }()
		return xaBeLeafEntryParamsAcc(
			alTail(params),
			func() any { if pairp(tags) { return alTail(tags) }; return nil }(),
			alCons(func() any {
				if alEqual(tg, "raw-u64-mod") {
					return alCons(nm, "leaf-raw64")
				} else if alEqual(tg, "raw-bool") {
					return alCons(nm, "leaf-rawbool")
				} else if alEqual(tg, "tagged-56-ptr") {
					return alCons(nm, "leaf-ptr56")
				} else if alEqual(tg, "raw-ptr56") {
					return alCons(nm, "leaf-rawptr56")
				} else {
					return alHead(params)
				}
			}(), acc),
		)
	}
}

// True when entry-packed parameter type fty holds a tagged fixnum after packing.
func xaBeLeafTaggedFtyP(fty any) any {
	return alOr(xaBeX64LeafIntFtyP(fty), func() any { return alEqual(fty, "leaf-ptr56") })
}

// MIR return-conversion selector of a unified clone: none (`"raw"`) for the uniform `i64`, `"f64"` for `f64`.
func xaBeLeafCloneRetTy(lfn any) any {
	if alEqual(xaAirFnRets(lfn), []any{"f64"}) {
		return "f64"
	} else {
		return "raw"
	}
}

