// [Alien pure view (go) | 83 fns, 0 structs | 0 effectful]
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

// True when dual entries may be built: not for an `.xao` unit (other units call its names directly), the sandbox (its
// step budget counts calls), `--profile` (counters are kept per name) or `--check-contracts`.
func xaAirLDualOnP(cmod any) any {
	op := xaCmodXcmobjpfx(cmod)
	return (((op == nil) || alEqual(alLen(op), 0)) &&
		(xaCmodXcmprof(cmod) == nil) &&
		(!alTruthy(xaCmodSandboxP(cmod))) &&
		(!alTruthy(xaCmodContractsP(cmod))))
}

// Name of the raw worker of dual-entry function `nm`.
func xaAirLDualWname(nm any) any {
	return alCat("__air_lam_", alCat(nm, "_f64"))
}

// Worker the signature `sig` of a dual-entry function sends direct calls to (slots 6..7 `'dual W`), else nil.
func xaAirLDualTarget(sig any) any {
	if alEq(xaAirLNthOrNil(sig, 6), alSym("dual")) {
		return xaAirLNthOrNil(sig, 7)
	} else {
		return nil
	}
}

// Lambda-lifting root of definition `fname`: a dual-entry worker lifts its lambdas as its wrapper's own, so they get
// the wrapper's labels and backtrace name.
func xaAirLDualRoot(fname any, fnSigs any) any {
	o := func() any { if stringp(fname) { return xaAirLamOwner(fname) }; return nil }()
	if (stringp(o) && alEqual(xaAirLDualTarget(xaSbGetVal(o, fnSigs)), fname)) {
		return o
	} else {
		return fname
	}
}

// True when definition `d` is a dual-entry candidate: visible outside its module, neither the entry, a main
// definition nor a runtime hook, with an `f64` parameter guard or a single `f64` return guard, string parameter names,
// a worker name free both as a definition and as a parameter (the wrapper's call of the worker would reach the
// parameter), no local binding of an f64 builtin name (xa-air-l-dual-shadow-p), and not an -O2 inlinable struct field
// accessor (7c inlines those instead).
func xaAirLDualCandP(d any, locals any, exports any, fnSigs any, cmod any, tfn any) any {
	nm := nth(0, d)
	rg := nth(7, d)
	return alAnd(
		stringp(nm),
		func() any {
			return alAnd(
				(nth(5, d) == nil),
				func() any {
					return alAnd(
						(!(alEqual(nm, tfn))),
						func() any {
							return alAnd(
								alOr((!(alTruthy(xaSbGetVal(nm, locals)))), func() any { return xaSbHasP(nm, exports) }),
								func() any {
									return alAnd(
										(!alTruthy(xaAirLCwHookNameP(nm))),
										func() any {
											return alAnd(
												alOr(
													xaAirLDualF64P(nth(6, d)),
													func() any {
														return (alEqual(nth(2, d), 1) && pairp(rg) && (alTail(rg) == nil) && alEqual(alHead(rg), "f64"))
													},
												),
												func() any {
													return alAnd(
														xaAirLDualNamesP(nth(9, d), xaListLen(nth(1, d))),
														func() any {
															return ((!(alTruthy(xaSbHasP(xaAirLDualWname(nm), fnSigs)))) &&
																(!(alTruthy(xaSbHasP(
																	xaAirLDualWname(nm),
																	xaAirLDualBindNames(nth(9, d), xaAirLDualBindNames(nth(1, d), map[any]any{})),
																)))) &&
																(!alTruthy(xaAirLDualShadowP(d))) &&
																(!(alTruthy(xaCmodO2P(cmod)) &&
																	(!(xaCmodTyptbl(cmod) == nil)) &&
																	(!(xaAirLSaccEntry(d, fnSigs, cmod) == nil)))))
														},
													)
												},
											)
										},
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

// True when `d` binds the name of an f64 builtin the unboxed convention reads as an unboxed use
// (xa-air-l-rcc-f64-op-class) as a parameter, a `let`/`let*`/`bind`/`mv-let`/`lambda` binder or a `match` pattern
// variable: a call of that local would get a raw parameter re-boxed, a new object in place of the caller's.
func xaAirLDualShadowP(d any) any {
	return alOr(
		xaAirLDualBindersOpP(nth(9, d)),
		func() any {
			return alOr(
				xaAirLDualBindersOpP(nth(1, d)),
				func() any {
					return xaAirLDualShadowScan(func() any { if pairp(nth(4, d)) { return nth(4, d) }; return nil }())
				},
			)
		},
	)
}

// True when a symbol or string anywhere in the worklist `stk` (a `match` pattern, deep) names an f64 builtin.
func xaAirLDualOpNamesP(stk any) any {
	if (stk == nil) {
		return nil
	} else if pairp(alHead(stk)) {
		return xaAirLDualOpNamesP(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))))
	} else if alTruthy(xaAirLDualOpNameP(alHead(stk))) {
		return true
	} else {
		return xaAirLDualOpNamesP(alTail(stk))
	}
}

// True when binder `b` (a string or symbol) names an f64 builtin the unboxed convention reads as an unboxed use.
func xaAirLDualOpNameP(b any) any {
	h := func() any {
		if stringp(b) {
			return xaBiName(b)
		} else if (symbolp(b) && (!(b == nil))) {
			return xaBiName(alStr(b))
		} else {
			return nil
		}
	}()
	return (stringp(h) &&
		((xaAirLRccF64OpClass(h, nil) > 0) ||
			alEqual(h, "f64-vec-set") ||
			alEqual(h, "f32-vec-set") ||
			alEqual(h, "ffi-write-f64") ||
			alEqual(h, "ffi-write-f32")))
}

// True when a form of the worklist `stk` binds an f64 builtin name (xa-air-l-dual-shadow-p).
func xaAirLDualShadowScan(stk any) any {
	if (stk == nil) {
		return nil
	} else if (!pairp(alHead(stk))) {
		return xaAirLDualShadowScan(alTail(stk))
	} else {
		e := alHead(stk)
		h := func() any { if (symbolp(alHead(e)) && (!(alHead(e) == nil))) { return alStr(alHead(e)) }; return "" }()
		if ((alEqual(h, "let") ||
				alEqual(h, "let*") ||
				alEqual(h, "bind") ||
				alEqual(h, "mv-let") ||
				alEqual(h, "lambda")) &&
			pairp(alTail(e)) &&
			alTruthy(xaAirLDualBindersOpP(nth(1, e)))) {
			return true
		} else if (alEqual(h, "match") &&
			alTruthy(xaAirLDualPatternsOpP(func() any { if pairp(alTail(e)) { return alTail(alTail(e)) }; return nil }()))) {
			return true
		} else {
			return xaAirLDualShadowScan(xaAirLDualPushAll(e, alTail(stk)))
		}
	}
}

// True when a binder list `bs` (names, `(name init)` or `((name type) init)` forms) names an f64 builtin.
func xaAirLDualBindersOpP(bs any) any {
	if (!pairp(bs)) {
		return xaAirLDualOpNameP(bs)
	} else if alTruthy(xaAirLDualOpNameP(
		func() any {
			if (!pairp(alHead(bs))) {
				return alHead(bs)
			} else if pairp(alHead(alHead(bs))) {
				return alHead(alHead(alHead(bs)))
			} else {
				return alHead(alHead(bs))
			}
		}(),
	)) {
		return true
	} else {
		return xaAirLDualBindersOpP(alTail(bs))
	}
}

// True when the pattern of a `match` clause of `cls` holds an f64 builtin name (a pattern variable).
func xaAirLDualPatternsOpP(cls any) any {
	if (!pairp(cls)) {
		return nil
	} else if (pairp(alHead(cls)) && alTruthy(xaAirLDualOpNamesP([]any{alHead(alHead(cls))}))) {
		return true
	} else {
		return xaAirLDualPatternsOpP(alTail(cls))
	}
}

// Worklist `stk` plus the elements of the (possibly improper) list `xs`.
func xaAirLDualPushAll(xs any, stk any) any {
	if pairp(xs) {
		return xaAirLDualPushAll(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return stk
	}
}

// True when a guard list holds an `f64` scalar guard.
func xaAirLDualF64P(gs any) any {
	if (!pairp(gs)) {
		return nil
	} else if alEqual(alHead(gs), "f64") {
		return true
	} else {
		return xaAirLDualF64P(alTail(gs))
	}
}

// True when `names` is a list of exactly `n` strings.
func xaAirLDualNamesP(names any, n any) any {
	if (names == nil) {
		return (n == 0)
	} else if ((!pairp(names)) || (!stringp(alHead(names)))) {
		return nil
	} else {
		return xaAirLDualNamesP(alTail(names), alWrap((n - 1)))
	}
}

// Dual-entry candidates of `defs` (none in `cands`, the closed-world candidates), each mapped to its guard kinds as
// xa-air-l-cw-cands maps a candidate.
func xaAirLDualCands(defs any, locals any, exports any, fnSigs any, cmod any, tfn any, cands any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		return xaAirLDualCands(
			alTail(defs),
			locals,
			exports,
			fnSigs,
			cmod,
			tfn,
			cands,
			func() any {
				if (stringp(nth(0, d)) &&
					(!(alTruthy(xaSbHasP(nth(0, d), cands)))) &&
					(!(alTruthy(xaSbHasP(nth(0, d), acc)))) &&
					alTruthy(xaAirLDualCandP(d, locals, exports, fnSigs, cmod, tfn))) {
					return xaSbPut(nth(0, d), xaAirLCwGuards(d), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Map `m` with the entries of `src` named by `ks` added.
func xaAirLDualMerge(ks any, src any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaAirLDualMerge(alTail(ks), src, xaSbPut(alHead(ks), xaSbGetVal(alHead(ks), src), m))
	}
}

// Set `acc` plus each key of `ks` that set `b` holds (`in-p` true) or lacks (`in-p` nil).
func xaAirLDualFilter(ks any, b any, inP any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaAirLDualFilter(
			alTail(ks),
			b,
			inP,
			func() any { if alEq((!(alTruthy(xaSbHasP(alHead(ks), b)))), (!alTruthy(inP))) { return xaSbPut(alHead(ks), true, acc) }; return acc }(),
		)
	}
}

// Closed-world context `ctx` with escaped set (slot 3) `esc`, boxed-return set (slot 13) `noraw` and set (slot 14)
// `skip` of the functions only ever entered from outside (xa-air-l-rcc-tail-map).
func xaAirLDualCtx(ctx any, esc any, noraw any, skip any) any {
	return []any{
		alVecRef(ctx, 0),
		alVecRef(ctx, 1),
		alVecRef(ctx, 2),
		esc,
		alVecRef(ctx, 4),
		alVecRef(ctx, 5),
		alVecRef(ctx, 6),
		alVecRef(ctx, 7),
		alVecRef(ctx, 8),
		alVecRef(ctx, 9),
		alVecRef(ctx, 10),
		alVecRef(ctx, 11),
		alVecRef(ctx, 12),
		noraw,
		skip,
	}
}

// True when context `ctx` keeps dual-entry candidate `nm` boxed-return (used as a value, or not always fresh).
func xaAirLDualNorawP(nm any, ctx any) any {
	return alAnd((alLen(ctx) > 13), func() any { return xaSbHasP(nm, alVecRef(ctx, 13)) })
}

// The set of functions only ever entered from outside that context `ctx` carries (slot 14), else nil.
func xaAirLDualSkip(ctx any) any {
	if (alLen(ctx) > 14) {
		return alVecRef(ctx, 14)
	} else {
		return nil
	}
}

// Representations and rewritten definitions for the closed-world scan result `sr` (`(ctx . body-kinds)`) with the
// dual-entry candidates of `dset` that have a direct call live (one only ever entered from outside gains nothing and,
// when fresh, constrains no raw return, xa-air-l-rcc-tail-map), each one given a raw position split into its wrapper
// and worker. A possibly shared definition that a candidate reaches through tail calls (`tr`) keeps a boxed return, as
// the boxed candidate's tail call forces without dual entries. `sqs` are the definitions' setq sets
// (xa-cwh-apply-defs). Returns `(fn-sigs defs)`.
func xaAirLDualFinish(defs any, sqs any, sr any, dset any, fnSigs any, cmod any, tfn any) any {
	ctx := alHead(sr)
	esc := alVecRef(ctx, 3)
	rel := xaAirLDualRelevant(defs, mapKeys(dset))
	sh := xaAirLDualSharedSet(rel)
	tr := xaAirLDualTailReach(
		mapKeys(dset),
		xaAirLDualTailCallees(rel, fnSigs, map[any]any{}),
		map[any]any{},
	)
	eu := xaAirLDualFilter(mapKeys(dset), esc, nil, esc)
	live := xaAirLDualFilter(mapKeys(dset), alVecRef(ctx, 12), true, map[any]any{})
	outer := xaAirLDualFilter(
		mapKeys(xaAirLDualFilter(mapKeys(dset), alVecRef(ctx, 12), nil, map[any]any{})),
		esc,
		nil,
		map[any]any{},
	)
	fs := xaAirLRccApply(
		defs,
		xaAirLDualCtx(
			ctx,
			xaAirLDualFilter(mapKeys(eu), live, nil, map[any]any{}),
			xaAirLDualFilter(
				mapKeys(tr),
				sh,
				true,
				xaAirLDualFilter(
					mapKeys(live),
					sh,
					true,
					xaAirLDualFilter(mapKeys(esc), live, true, map[any]any{}),
				),
			),
			xaAirLDualFilter(mapKeys(outer), sh, nil, map[any]any{}),
		),
		xaAirLRccFpCap(cmod),
		fnSigs,
	)
	duals := xaAirLDualChosen(mapKeys(live), fs, map[any]any{})
	wctx := xaAirLDualCtx(
		ctx,
		xaAirLDualFilter(mapKeys(eu), duals, nil, map[any]any{}),
		map[any]any{},
		map[any]any{},
	)
	rdefs := xaCwhApplyDefs(
		xaAirLCwRewriteDefs(defs, wctx, alTail(sr), cmod, tfn, nil),
		sqs,
		alVecRef(ctx, 10),
		nil,
	)
	if (alLen(duals) == 0) {
		return []any{fs, rdefs}
	} else {
		return []any{xaAirLDualSigs(mapKeys(duals), fs), xaAirLDualSplit(defs, rdefs, duals, cmod, nil)}
	}
}

// Map of each string definition name of `defs` to the set of definitions its body tail-calls (xa-air-l-rcc-tails).
func xaAirLDualTailCallees(defs any, fnSigs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		nm := nth(0, alHead(defs))
		return xaAirLDualTailCallees(
			alTail(defs),
			fnSigs,
			func() any {
				if stringp(nm) {
					return xaSbPut(
						nm,
						xaAirLRccTails(xaAirLRccPushLast(nth(4, alHead(defs)), nil), fnSigs, map[any]any{}),
						acc,
					)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Set `seen` plus the names of worklist `ks` and, transitively, the definitions they tail-call (`tm`,
// xa-air-l-dual-tail-callees).
func xaAirLDualTailReach(ks any, tm any, seen any) any {
	if (ks == nil) {
		return seen
	} else if alTruthy(xaSbHasP(alHead(ks), seen)) {
		return xaAirLDualTailReach(alTail(ks), tm, seen)
	} else {
		cs := xaSbGetVal(alHead(ks), tm)
		return xaAirLDualTailReach(
			func() any { if (cs == nil) { return alTail(ks) }; return xaAppendFast(mapKeys(cs), alTail(ks)) }(),
			tm,
			xaSbPut(alHead(ks), true, seen),
		)
	}
}

// The names among `ks` that the representation table `fs` gives a raw parameter or return, as a set.
func xaAirLDualChosen(ks any, fs any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaAirLDualChosen(
			alTail(ks),
			fs,
			func() any { if (xaAirLRccOf(alHead(ks), fs) == nil) { return acc }; return xaSbPut(alHead(ks), true, acc) }(),
		)
	}
}

// Signatures with each dual-entry function `nm` of `ks` boxed again, its slots 6..7 (`'dual W`) sending direct calls
// to the worker `W`, which carries `nm`'s representation.
func xaAirLDualSigs(ks any, fs any) any {
	if (ks == nil) {
		return fs
	} else {
		nm := alHead(ks)
		sig := xaSbGetVal(nm, fs)
		w := xaAirLDualWname(nm)
		return xaAirLDualSigs(
			alTail(ks),
			xaSbPut(
				nm,
				[]any{nth(0, sig), nth(1, sig), nth(2, sig), nth(3, sig), nth(4, sig), nil, alSym("dual"), w},
				xaSbPut(w, sig, fs),
			),
		)
	}
}

// Definitions `rdefs` (rewritten from `defs`, in order) with each dual-entry function replaced by its wrapper and then
// its worker, so the worker's code directly follows the wrapper's; the worker passes the shared W13-C guard-elision hook.
func xaAirLDualSplit(defs any, rdefs any, duals any, cmod any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		d := alHead(defs)
		nd := alHead(rdefs)
		return xaAirLDualSplit(
			alTail(defs),
			alTail(rdefs),
			duals,
			cmod,
			func() any { if (stringp(nth(0, d)) && alTruthy(xaSbHasP(nth(0, d), duals))) { return alCons(xaAirLWorkerDropGuards(alCons(xaAirLDualWname(nth(0, d)), alTail(nd))), alCons(xaAirLDualWrapper(d, cmod), acc)) }; return alCons(nd, acc) }(),
		)
	}
}

// Boxed wrapper of dual-entry definition `d`: its parameters and scalar guards, its struct guards (field 12) around one
// call of the worker, and no return guard (the worker's result is checked or proven; a raw one is boxed here).
func xaAirLDualWrapper(d any, cmod any) any {
	call := []any{alCons(alSym(xaAirLDualWname(nth(0, d))), xaAirLDualSyms(nth(9, d), nil))}
	sgi := func() any { if (xaListLen(d) > 12) { return nth(12, d) }; return nil }()
	body := func() any { if (sgi == nil) { return call }; return xaAirLCwRewrapBody([]any{call, nth(1, sgi), nth(2, sgi), nth(3, sgi), nth(4, sgi)}, nil, cmod) }()
	return xaDwsDefKeep(
		d,
		[]any{
			nth(0, d),
			nth(1, d),
			nth(2, d),
			nth(3, d),
			body,
			nil,
			nth(6, d),
			nil,
			nth(8, d),
			nth(9, d),
			nil,
			nil,
		},
	)
}

// Symbols of parameter names, in order.
func xaAirLDualSyms(names any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaAirLDualSyms(alTail(names), alCons(alSym(alHead(names)), acc))
	}
}

// Set of the definitions of `defs` whose result may be an existing object (class not empty): the least fixpoint of the
// classes, so a cycle of definitions with fresh leaves stays fresh. When the fuel runs out every definition counts.
func xaAirLDualSharedSet(defs any) any {
	dn := xaAirLDualDefSet(defs, map[any]any{})
	lk := xaAirLDualLeakMap(defs, dn, map[any]any{})
	cls := xaAirLDualClassFix(defs, dn, lk, map[any]any{}, alWrap((alWrap((2 * xaListLen(defs))) + 4)))
	return xaAirLDualFilter(mapKeys(cls), cls, true, map[any]any{})
}

// The definitions of `defs` whose classes those of the definitions named `ks` can depend on: those and, transitively,
// every definition whose name occurs in their bodies.
func xaAirLDualRelevant(defs any, ks any) any {
	dm := xaAirLDualBodyMap(defs, map[any]any{})
	return xaAirLDualKeepDefs(defs, xaAirLDualReach(ks, dm, map[any]any{}), nil)
}

// Map of each string definition name of `defs` to the list of its bodies (a name may be defined twice).
func xaAirLDualBodyMap(defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else if stringp(nth(0, alHead(defs))) {
		return xaAirLDualBodyMap(
			alTail(defs),
			xaSbPut(
				nth(0, alHead(defs)),
				alCons(nth(4, alHead(defs)), xaSbGetVal(nth(0, alHead(defs)), acc)),
				acc,
			),
		)
	} else {
		return xaAirLDualBodyMap(alTail(defs), acc)
	}
}

// Set `seen` plus the names of worklist `ks` and, transitively, every definition name of `dm` in their bodies.
func xaAirLDualReach(ks any, dm any, seen any) any {
	if (ks == nil) {
		return seen
	} else if (alTruthy(xaSbHasP(alHead(ks), seen)) || (!(alTruthy(xaSbHasP(alHead(ks), dm))))) {
		return xaAirLDualReach(alTail(ks), dm, seen)
	} else {
		return xaAirLDualReach(
			xaAirLDualNamesIn(xaSbGetVal(alHead(ks), dm), dm, seen, alTail(ks)),
			dm,
			xaSbPut(alHead(ks), true, seen),
		)
	}
}

// Worklist `ks` plus each definition name of `dm` not yet `seen` that occurs anywhere in the forms of worklist `stk`.
func xaAirLDualNamesIn(stk any, dm any, seen any, ks any) any {
	if (stk == nil) {
		return ks
	} else if pairp(alHead(stk)) {
		return xaAirLDualNamesIn(xaAirLDualPushAll(alHead(stk), alTail(stk)), dm, seen, ks)
	} else if (symbolp(alHead(stk)) && (!(alHead(stk) == nil))) {
		n := alStr(alHead(stk))
		return xaAirLDualNamesIn(
			alTail(stk),
			dm,
			seen,
			func() any { if (alTruthy(xaSbHasP(n, dm)) && (!(alTruthy(xaSbHasP(n, seen))))) { return alCons(n, ks) }; return ks }(),
		)
	} else {
		return xaAirLDualNamesIn(alTail(stk), dm, seen, ks)
	}
}

// The definitions of `defs` named in set `keep`, in order.
func xaAirLDualKeepDefs(defs any, keep any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else if (stringp(nth(0, alHead(defs))) && alTruthy(xaSbHasP(nth(0, alHead(defs)), keep))) {
		return xaAirLDualKeepDefs(alTail(defs), keep, alCons(alHead(defs), acc))
	} else {
		return xaAirLDualKeepDefs(alTail(defs), keep, acc)
	}
}

// Set of the string names of `defs`.
func xaAirLDualDefSet(defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else if stringp(nth(0, alHead(defs))) {
		return xaAirLDualDefSet(alTail(defs), xaSbPut(nth(0, alHead(defs)), true, acc))
	} else {
		return xaAirLDualDefSet(alTail(defs), acc)
	}
}

// Iterate xa-air-l-dual-class-round over `defs` (names `dn`, leaky parameters `lk`) until no class `cls` (name ->
// non-empty index list or `'all`) grows.
func xaAirLDualClassFix(defs any, dn any, lk any, cls any, fuel any) any {
	r := xaAirLDualClassRound(defs, dn, lk, cls, nil)
	if (alTail(r) == nil) {
		return alHead(r)
	} else if (fuel <= 0) {
		return xaAirLDualAllMap(mapKeys(dn), map[any]any{})
	} else {
		return xaAirLDualClassFix(defs, dn, lk, alHead(r), alWrap((fuel - 1)))
	}
}

// Map of every name of `ks` to `'all`.
func xaAirLDualAllMap(ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaAirLDualAllMap(alTail(ks), xaSbPut(alHead(ks), alSym("all"), acc))
	}
}

// One round: reclass each definition of `defs` from the classes `cls` (`'all` for one that binds an f64 builtin name,
// which the use counts of xa-air-l-dual-clear-p would misread). Returns `(cls . changed)`.
func xaAirLDualClassRound(defs any, dn any, lk any, cls any, changed any) any {
	if (defs == nil) {
		return alCons(cls, changed)
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		old := func() any { if stringp(nm) { return xaSbGetVal(nm, cls) }; return nil }()
		new_2 := func() any {
			if ((!stringp(nm)) || alEq(old, alSym("all"))) {
				return old
			} else if ((!(alEqual(nth(3, d), 0))) || alTruthy(xaAirLDualShadowP(d))) {
				return alSym("all")
			} else {
				return xaAirLDualUnleaked(xaAirLDualClassP(xaAirLDualTailItems(d), dn, cls, old), xaSbGetVal(nm, lk))
			}
		}()
		grew := (!(alEqual(new_2, old)))
		return xaAirLDualClassRound(
			alTail(defs),
			dn,
			lk,
			func() any { if alTruthy(grew) { return xaSbPut(nm, new_2, cls) }; return cls }(),
			alOr(changed, func() any { return grew }),
		)
	}
}

// Class `c`, or `'all` when it may hand back a parameter of `leaky` (indices, xa-air-l-dual-leak-map).
func xaAirLDualUnleaked(c any, leaky any) any {
	if (pairp(c) && alTruthy(xaAirLDualAnyIxP(c, leaky))) {
		return alSym("all")
	} else {
		return c
	}
}

// True when an index of list `xs` is in list `ys`.
func xaAirLDualAnyIxP(xs any, ys any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaAirLDualHasIxP(alHead(xs), ys)) {
		return true
	} else {
		return xaAirLDualAnyIxP(alTail(xs), ys)
	}
}

// Map of each string definition name of `defs` to the indices of the parameters its body may keep or pass on (a use
// that is neither a tail result, an unboxed f64 operand nor an argument of a tail call of a definition of `dn`).
func xaAirLDualLeakMap(defs any, dn any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		nm := nth(0, d)
		return xaAirLDualLeakMap(
			alTail(defs),
			dn,
			func() any {
				if stringp(nm) {
					return xaSbPut(
						nm,
						xaAirLDualLeaky(
							nth(9, d),
							func() any { if pairp(nth(4, d)) { return nth(4, d) }; return nil }(),
							dn,
							0,
							xaSbGetVal(nm, acc),
						),
						acc,
					)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Indices from `i` of the names of `names` with another use in the forms `body` (xa-air-l-dual-leak-map), onto `acc`.
func xaAirLDualLeaky(names any, body any, dn any, i any, acc any) any {
	if (!pairp(names)) {
		return acc
	} else {
		return xaAirLDualLeaky(
			alTail(names),
			body,
			dn,
			alWrap((i + 1)),
			func() any {
				if (stringp(alHead(names)) &&
					(!(xaAirLDualOcc(body, alHead(names), 0) == alWrap((xaAirLDualSafe(body, alHead(names), dn, 0) + alWrap((xaAirLDualTailc(xaAirLDualPushLast(body, nil), alHead(names), 0) + xaAirLDualTailargs(xaAirLDualPushLast(body, nil), alHead(names), dn, 0)))))))) {
					return alCons(i, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Arguments that are the symbol named `n` of the calls of definitions of `dn` in the tail positions of worklist `stk`
// that end the function (not a `cond` test or an `and`/`or` operand before the last), onto `acc`: such a call hands
// the argument back only as its callee's class says.
func xaAirLDualTailargs(stk any, n any, dn any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		h := func() any { if (pairp(e) && symbolp(alHead(e)) && (!(alHead(e) == nil))) { return alStr(alHead(e)) }; return "" }()
		args := func() any { if pairp(e) { return alTail(e) }; return nil }()
		if (!pairp(e)) {
			return xaAirLDualTailargs(rem, n, dn, acc)
		} else if alEqual(h, "if") {
			return xaAirLDualTailargs(
				xaAirLDualPushAll(func() any { if pairp(args) { return alTail(args) }; return nil }(), rem),
				n,
				dn,
				acc,
			)
		} else if alEqual(h, "cond") {
			return xaAirLDualTailargs(xaAirLDualBodyLasts(args, rem), n, dn, acc)
		} else if alEqual(h, "case") {
			return xaAirLDualTailargs(
				xaAirLDualBodyLasts(func() any { if pairp(args) { return alTail(args) }; return nil }(), rem),
				n,
				dn,
				acc,
			)
		} else if (alEqual(h, "progn") || alEqual(h, "and") || alEqual(h, "or")) {
			return xaAirLDualTailargs(xaAirLDualPushLast(args, rem), n, dn, acc)
		} else if (alEqual(h, "when") || alEqual(h, "unless") || alEqual(h, "let") || alEqual(h, "let*")) {
			return xaAirLDualTailargs(
				xaAirLDualPushLast(func() any { if pairp(args) { return alTail(args) }; return nil }(), rem),
				n,
				dn,
				acc,
			)
		} else if (alEqual(h, "mv-let") || alEqual(h, "bind")) {
			return xaAirLDualTailargs(
				xaAirLDualPushLast(
					func() any { if (pairp(args) && pairp(alTail(args))) { return alTail(alTail(args)) }; return nil }(),
					rem,
				),
				n,
				dn,
				acc,
			)
		} else if alTruthy(xaSbHasP(h, dn)) {
			return xaAirLDualTailargs(rem, n, dn, xaAirLDualOccArgs(args, n, acc))
		} else {
			return xaAirLDualTailargs(rem, n, dn, acc)
		}
	}
}

// Worklist `stk` plus the last form of each clause of `cls` that has a body (a test-only `cond` clause has none).
func xaAirLDualBodyLasts(cls any, stk any) any {
	if (!pairp(cls)) {
		return stk
	} else if (pairp(alHead(cls)) && pairp(alTail(alHead(cls)))) {
		return xaAirLDualBodyLasts(alTail(cls), alCons(alHead(reverse(alHead(cls))), stk))
	} else {
		return xaAirLDualBodyLasts(alTail(cls), stk)
	}
}

// Worklist `((form . bound))` of definition `d`: its last body form, with each parameter bound to `(index . guard)`.
func xaAirLDualTailItems(d any) any {
	if pairp(nth(4, d)) {
		return []any{alCons(alHead(reverse(nth(4, d))), xaAirLDualParamGuards(nth(9, d), nth(6, d), 0, xaAirLDualBindNames(nth(1, d), map[any]any{})))}
	} else {
		return nil
	}
}

// Map `acc` plus each parameter name of `names` (from index `i`) bound to `(i . guard)` (guard `t` when it has none).
func xaAirLDualParamGuards(names any, gs any, i any, acc any) any {
	if (!pairp(names)) {
		return acc
	} else {
		return xaAirLDualParamGuards(
			alTail(names),
			func() any { if pairp(gs) { return alTail(gs) }; return nil }(),
			alWrap((i + 1)),
			func() any {
				if stringp(alHead(names)) {
					return xaSbPut(
						alHead(names),
						alCons(i, func() any { if (pairp(gs) && stringp(alHead(gs))) { return alHead(gs) }; return true }()),
						acc,
					)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Map `acc` plus the binder names of `xs` (strings, symbols, `(name init)` or `((name type) init)` forms) bound to `t`.
func xaAirLDualBindNames(xs any, acc any) any {
	if (!pairp(xs)) {
		return acc
	} else {
		return xaAirLDualBindNames(alTail(xs), xaAirLDualBindOne(alHead(xs), acc))
	}
}

// Map `acc` plus the name binder `b` introduces.
func xaAirLDualBindOne(b any, acc any) any {
	if stringp(b) {
		return xaSbPut(b, true, acc)
	} else if (symbolp(b) && (!(b == nil))) {
		return xaSbPut(alStr(b), true, acc)
	} else if pairp(b) {
		return xaAirLDualBindOne(alHead(b), acc)
	} else {
		return acc
	}
}

// Class of the values the worklist `stk` of `(form . bound)` items may return, joined onto `acc` (an index list, or
// `'all`), given the definition names `dn` and the classes `cls`; `bound` maps the names in scope (a parameter to
// `(index . guard)`, a clear `let` local to `('let init . bound)` (xa-air-l-dual-let-binds), any other binder to `t`),
// which also shadow call heads.
func xaAirLDualClassP(stk any, dn any, cls any, acc any) any {
	if ((stk == nil) || alEq(acc, alSym("all"))) {
		return acc
	} else {
		e := alHead(alHead(stk))
		bd := alTail(alHead(stk))
		hd := func() any { if (pairp(e) && symbolp(alHead(e)) && (!(alHead(e) == nil))) { return alStr(alHead(e)) }; return nil }()
		bn := func() any { if (hd == nil) { return nil }; return xaBiName(hd) }()
		if (numberp(e) || f64p(e)) {
			return alSym("all")
		} else if symbolp(e) {
			v := func() any { if (e == nil) { return nil }; return xaSbGetVal(alStr(e), bd) }()
			if (pairp(v) && numberp(alHead(v))) {
				return xaAirLDualClassP(alTail(stk), dn, cls, xaAirLDualAddIx(alHead(v), acc))
			} else if (pairp(v) && alEq(alHead(v), alSym("let"))) {
				return xaAirLDualClassP(alCons(alTail(v), alTail(stk)), dn, cls, acc)
			} else {
				return alSym("all")
			}
		} else if ((hd == nil) || alTruthy(xaSbHasP(hd, bd))) {
			return alSym("all")
		} else if alTruthy(xaSbHasP(hd, dn)) {
			c := xaSbGetVal(hd, cls)
			if alEq(c, alSym("all")) {
				return alSym("all")
			} else {
				return xaAirLDualClassP(xaAirLDualArgItems(c, alTail(e), bd, alTail(stk)), dn, cls, acc)
			}
		} else if alTruthy(xaAirLDualFreshOpP(bn)) {
			return xaAirLDualClassP(alTail(stk), dn, cls, acc)
		} else if alEqual(bn, "f64") {
			return xaAirLDualClassP(
				func() any { if alTruthy(xaAirLDualIntP(xaAirLNthOrNil(e, 1), bd, dn)) { return alTail(stk) }; return alCons(alCons(xaAirLNthOrNil(e, 1), bd), alTail(stk)) }(),
				dn,
				cls,
				acc,
			)
		} else {
			ks := xaAirLDualTails(e, bn, bd, dn)
			if alEq(ks, alSym("bad")) {
				return alSym("all")
			} else {
				return xaAirLDualClassP(xaAppendFast(ks, alTail(stk)), dn, cls, acc)
			}
		}
	}
}

// Index list `acc` with `i` added.
func xaAirLDualAddIx(i any, acc any) any {
	if alTruthy(xaAirLDualHasIxP(i, acc)) {
		return acc
	} else {
		return alCons(i, acc)
	}
}

// True when index `i` is in list `xs`.
func xaAirLDualHasIxP(i any, xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) == i) {
		return true
	} else {
		return xaAirLDualHasIxP(i, alTail(xs))
	}
}

// Worklist `stk` plus an item for each argument of `args` at an index of `ix` (a callee may hand those back).
func xaAirLDualArgItems(ix any, args any, bd any, stk any) any {
	if (ix == nil) {
		return stk
	} else {
		return xaAirLDualArgItems(
			alTail(ix),
			args,
			bd,
			alCons(alCons(xaAirLNthOrNil(args, alHead(ix)), bd), stk),
		)
	}
}

// True for a builtin whose every result is a newly boxed float, or that never returns (`error`).
func xaAirLDualFreshOpP(bn any) any {
	return (stringp(bn) &&
		(alEqual(bn, "f64+") ||
			alEqual(bn, "f64-") ||
			alEqual(bn, "f64*") ||
			alEqual(bn, "f64/") ||
			alEqual(bn, "f64sqrt") ||
			alEqual(bn, "f64-vec-ref") ||
			alEqual(bn, "f32-vec-ref") ||
			alEqual(bn, "f64-vec-dot") ||
			alEqual(bn, "f32-vec-dot") ||
			alEqual(bn, "f32-vec-dot-at") ||
			alEqual(bn, "f64-vec-sum") ||
			alEqual(bn, "f32-vec-sum") ||
			alEqual(bn, "__xa_raw_f64_ref") ||
			alEqual(bn, "bits->f64") ||
			alEqual(bn, "bytes-f64-at") ||
			alEqual(bn, "ffi-read-f64") ||
			alEqual(bn, "ffi-read-f32") ||
			alEqual(bn, "ffi-f64-dot-ptr") ||
			alEqual(bn, "error")))
}

// True when `x` is never a float (so `(f64 x)` boxes a new one rather than returning `x`): an integer literal, a
// parameter guarded as an integer, or a fixnum builtin call (no local or user definition `dn` of that name).
func xaAirLDualIntP(x any, bd any, dn any) any {
	if numberp(x) {
		return true
	} else if symbolp(x) {
		v := func() any { if (x == nil) { return nil }; return xaSbGetVal(alStr(x), bd) }()
		return (pairp(v) &&
			numberp(alHead(v)) &&
			(alEqual(alTail(v), "i64") || alEqual(alTail(v), "fix") || alEqual(alTail(v), "int")))
	} else if (pairp(x) &&
		symbolp(alHead(x)) &&
		(!(alHead(x) == nil)) &&
		(!(alTruthy(xaSbHasP(alStr(alHead(x)), bd)))) &&
		(alTruthy(xaBiAliasP(alStr(alHead(x)))) || (!(alTruthy(xaSbHasP(alStr(alHead(x)), dn)))))) {
		h := xaBiName(alStr(alHead(x)))
		return (alEqual(h, "fx+") ||
			alEqual(h, "fx-") ||
			alEqual(h, "fx*") ||
			alEqual(h, "fx/") ||
			alEqual(h, "fxmod") ||
			alEqual(h, "len"))
	} else {
		return nil
	}
}

// Worklist items for the values form `e` (builtin head name `bn`, bound names `bd`, definition names `dn`) may return,
// or `'bad` for a form this walk does not follow.
func xaAirLDualTails(e any, bn any, bd any, dn any) any {
	if alEqual(bn, "if") {
		if (xaListLen(e) == 4) {
			return []any{alCons(nth(2, e), bd), alCons(nth(3, e), bd)}
		} else {
			return alSym("bad")
		}
	} else if alEqual(bn, "cond") {
		return xaAirLDualClauseTails(alTail(e), bd, true, nil)
	} else if alEqual(bn, "case") {
		return xaAirLDualClauseTails(
			func() any { if pairp(alTail(e)) { return alTail(alTail(e)) }; return nil }(),
			bd,
			nil,
			nil,
		)
	} else if alEqual(bn, "progn") {
		return xaAirLDualLast(alTail(e), bd)
	} else if (alEqual(bn, "when") || alEqual(bn, "unless")) {
		return xaAirLDualLast(
			func() any { if pairp(alTail(e)) { return alTail(alTail(e)) }; return nil }(),
			bd,
		)
	} else if (alEqual(bn, "let") || alEqual(bn, "let*")) {
		body := func() any { if pairp(alTail(e)) { return alTail(alTail(e)) }; return nil }()
		return xaAirLDualLast(body, xaAirLDualLetBinds(nth(1, e), body, alEqual(bn, "let*"), bd, bd, dn))
	} else if (alEqual(bn, "mv-let") || alEqual(bn, "bind")) {
		return xaAirLDualLast(
			func() any { if (xaListLen(e) >= 3) { return alTail(alTail(alTail(e))) }; return nil }(),
			xaAirLDualBindNames(nth(1, e), bd),
		)
	} else if (alEqual(bn, "and") || alEqual(bn, "or")) {
		return xaAirLDualItems(alTail(e), bd, nil)
	} else if alEqual(bn, "->>") {
		if (!pairp(alTail(e))) {
			return alSym("bad")
		} else if (alTail(alTail(e)) == nil) {
			return []any{alCons(nth(1, e), bd)}
		} else {
			s := alHead(reverse(e))
			return []any{alCons(func() any { if symbolp(s) { return []any{s} }; return s }(), bd)}
		}
	} else {
		return alSym("bad")
	}
}

// Items for the last forms of `cond` (`test-p`: a clause without a body yields its test) or `case` clauses `cls`.
func xaAirLDualClauseTails(cls any, bd any, testP any, acc any) any {
	if (cls == nil) {
		return acc
	} else if ((!pairp(alHead(cls))) || ((!alTruthy(testP)) && (!pairp(alTail(alHead(cls)))))) {
		return alSym("bad")
	} else {
		return xaAirLDualClauseTails(
			alTail(cls),
			bd,
			testP,
			alCons(alCons(alHead(reverse(alHead(cls))), bd), acc),
		)
	}
}

// One item for the last form of body `forms`, or `'bad` when it is empty.
func xaAirLDualLast(forms any, bd any) any {
	if pairp(forms) {
		return []any{alCons(alHead(reverse(forms)), bd)}
	} else {
		return alSym("bad")
	}
}

// Items for every form of `xs` (each operand of `and`/`or` may be its value).
func xaAirLDualItems(xs any, bd any, acc any) any {
	if pairp(xs) {
		return xaAirLDualItems(alTail(xs), bd, alCons(alCons(alHead(xs), bd), acc))
	} else {
		return acc
	}
}

// Bound map for the body `body` of a `let` (or, with `star`, a `let*`) with binders `bs`, extending `bd` (`bd0` is the
// map outside the form): a binder clear in its scope (xa-air-l-dual-clear-p) maps to `('let init . bound)`, so a
// result through it is its initial form's, any other to `t`.
func xaAirLDualLetBinds(bs any, body any, star any, bd0 any, bd any, dn any) any {
	if (!pairp(bs)) {
		return bd
	} else {
		b := alHead(bs)
		n := xaAirLDualBinderName(b)
		v := func() any {
			if (stringp(n) &&
				pairp(b) &&
				pairp(alTail(b)) &&
				(alTail(alTail(b)) == nil) &&
				alTruthy(xaAirLDualClearP(n, xaAppendFast(alTail(bs), body), body, dn))) {
				return alCons(alSym("let"), alCons(nth(1, b), func() any { if alTruthy(star) { return bd }; return bd0 }()))
			} else {
				return true
			}
		}()
		return xaAirLDualLetBinds(
			alTail(bs),
			body,
			star,
			bd0,
			func() any { if stringp(n) { return xaSbPut(n, v, bd) }; return bd }(),
			dn,
		)
	}
}

// Name a binder (`name`, `(name init)` or `((name type) init)`) introduces, or nil.
func xaAirLDualBinderName(b any) any {
	if stringp(b) {
		return b
	} else if (symbolp(b) && (!(b == nil))) {
		return alStr(b)
	} else if pairp(b) {
		return xaAirLDualBinderName(alHead(b))
	} else {
		return nil
	}
}

// True when every occurrence of the variable named `n` in the forms `scope` (the later binders and the body) is a
// tail result of `body` or a direct operand of an unboxed f64 builtin, so its object can leave only as the result. Any
// other use, a rebinding included, counts against it.
func xaAirLDualClearP(n any, scope any, body any, dn any) any {
	return (xaAirLDualOcc(scope, n, 0) == alWrap((xaAirLDualSafe(scope, n, dn, 0) + xaAirLDualTailc(xaAirLDualPushLast(body, nil), n, 0))))
}

// Occurrences of the symbol named `n` anywhere in the forms of worklist `stk`, onto `acc`.
func xaAirLDualOcc(stk any, n any, acc any) any {
	if (stk == nil) {
		return acc
	} else if pairp(alHead(stk)) {
		return xaAirLDualOcc(xaAirLDualPushAll(alHead(stk), alTail(stk)), n, acc)
	} else if alTruthy(xaAirLDualSymIsP(alHead(stk), n)) {
		return xaAirLDualOcc(alTail(stk), n, alWrap((acc + 1)))
	} else {
		return xaAirLDualOcc(alTail(stk), n, acc)
	}
}

// Occurrences of the symbol named `n` in the forms of worklist `stk` as a direct operand of an f64 builtin that the
// unboxed convention consumes unboxed (xa-air-l-rcc-f64-op-class) and that neither keeps nor returns it.
func xaAirLDualSafe(stk any, n any, dn any, acc any) any {
	if (stk == nil) {
		return acc
	} else if (!pairp(alHead(stk))) {
		return xaAirLDualSafe(alTail(stk), n, dn, acc)
	} else {
		e := alHead(stk)
		hd := func() any { if (symbolp(alHead(e)) && (!(alHead(e) == nil))) { return alStr(alHead(e)) }; return nil }()
		k := func() any { if (stringp(hd) && (!(alTruthy(xaSbHasP(hd, dn)))) && (xaAirLRccF64OpClass(xaBiName(hd), nil) > 0)) { return xaAirLDualOccArgs(alTail(e), n, 0) }; return 0 }()
		return xaAirLDualSafe(xaAirLDualPushAll(e, alTail(stk)), n, dn, alWrap((acc + k)))
	}
}

// Elements of `xs` that are the symbol named `n`, onto `acc`.
func xaAirLDualOccArgs(xs any, n any, acc any) any {
	if (!pairp(xs)) {
		return acc
	} else {
		return xaAirLDualOccArgs(
			alTail(xs),
			n,
			func() any { if alTruthy(xaAirLDualSymIsP(alHead(xs), n)) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// True when `x` is the symbol named `n`.
func xaAirLDualSymIsP(x any, n any) any {
	return (symbolp(x) && (!(x == nil)) && alEqual(alStr(x), n))
}

// Tail results of the forms of worklist `stk` that are the symbol named `n`, onto `acc` (the tail positions of
// xa-air-l-dual-tails).
func xaAirLDualTailc(stk any, n any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		h := func() any { if (pairp(e) && symbolp(alHead(e)) && (!(alHead(e) == nil))) { return alStr(alHead(e)) }; return "" }()
		args := func() any { if pairp(e) { return alTail(e) }; return nil }()
		if (!pairp(e)) {
			return xaAirLDualTailc(
				rem,
				n,
				func() any { if alTruthy(xaAirLDualSymIsP(e, n)) { return alWrap((acc + 1)) }; return acc }(),
			)
		} else if alEqual(h, "if") {
			return xaAirLDualTailc(
				xaAirLDualPushAll(func() any { if pairp(args) { return alTail(args) }; return nil }(), rem),
				n,
				acc,
			)
		} else if alEqual(h, "cond") {
			return xaAirLDualTailc(xaAirLDualClauseLasts(args, rem), n, acc)
		} else if alEqual(h, "case") {
			return xaAirLDualTailc(
				xaAirLDualClauseLasts(func() any { if pairp(args) { return alTail(args) }; return nil }(), rem),
				n,
				acc,
			)
		} else if alEqual(h, "progn") {
			return xaAirLDualTailc(xaAirLDualPushLast(args, rem), n, acc)
		} else if (alEqual(h, "when") || alEqual(h, "unless") || alEqual(h, "let") || alEqual(h, "let*")) {
			return xaAirLDualTailc(
				xaAirLDualPushLast(func() any { if pairp(args) { return alTail(args) }; return nil }(), rem),
				n,
				acc,
			)
		} else if (alEqual(h, "mv-let") || alEqual(h, "bind")) {
			return xaAirLDualTailc(
				xaAirLDualPushLast(
					func() any { if (pairp(args) && pairp(alTail(args))) { return alTail(alTail(args)) }; return nil }(),
					rem,
				),
				n,
				acc,
			)
		} else if (alEqual(h, "and") || alEqual(h, "or")) {
			return xaAirLDualTailc(xaAirLDualPushAll(args, rem), n, acc)
		} else if (alEqual(h, "->>") && pairp(args) && (alTail(args) == nil)) {
			return xaAirLDualTailc(alCons(alHead(args), rem), n, acc)
		} else {
			return xaAirLDualTailc(rem, n, acc)
		}
	}
}

// Worklist `stk` plus the last form of each clause of `cls` (its test when it has no body).
func xaAirLDualClauseLasts(cls any, stk any) any {
	if (!pairp(cls)) {
		return stk
	} else if pairp(alHead(cls)) {
		return xaAirLDualClauseLasts(alTail(cls), alCons(alHead(reverse(alHead(cls))), stk))
	} else {
		return xaAirLDualClauseLasts(alTail(cls), stk)
	}
}

// Worklist `stk` plus the last form of `forms`.
func xaAirLDualPushLast(forms any, stk any) any {
	if pairp(forms) {
		return alCons(alHead(reverse(forms)), stk)
	} else {
		return stk
	}
}

// GPR argument registers the direct conventions fill before TC `extra-args` (8 on AArch64, 6 on x86-64).
func xaAirIntGprArgCount(target any) any {
	if (vecp(target) && alEqual(xaAirRaTgtName(target), "aarch64")) {
		return 8
	} else {
		return 6
	}
}

// FP argument registers the direct conventions fill before TC `extra-args`: the first 8 FP registers of `target`, or
// all of them when it has fewer (6 on Win64).
func xaAirIntFpArgCount(target any) any {
	n := xaListLen(xaAirRaTgtFp(target))
	if (n < 8) {
		return n
	} else {
		return 8
	}
}

// Argument entries `(gpr I)`, `(fp REG)` or `(extra E RK)` of the ordered reps `reps`, onto `acc` (reversed).
func xaAirIntArgEntries(reps any, target any, gidx any, fidx any, eidx any, acc any) any {
	if (reps == nil) {
		return acc
	} else {
		rk := xaAirRaRepKind(xaAirRaNormRep(alHead(reps)))
		fpP := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		if (alTruthy(fpP) && (fidx < xaAirIntFpArgCount(target))) {
			return xaAirIntArgEntries(
				alTail(reps),
				target,
				gidx,
				alWrap((fidx + 1)),
				eidx,
				alCons([]any{alSym("fp"), nth(fidx, xaAirRaTgtFp(target))}, acc),
			)
		} else if alTruthy(fpP) {
			return xaAirIntArgEntries(
				alTail(reps),
				target,
				gidx,
				alWrap((fidx + 1)),
				alWrap((eidx + func() any { if alEq(rk, alSym("simd")) { return 2 }; return 1 }())),
				alCons([]any{alSym("extra"), eidx, rk}, acc),
			)
		} else if (gidx < xaAirIntGprArgCount(target)) {
			return xaAirIntArgEntries(
				alTail(reps),
				target,
				alWrap((gidx + 1)),
				fidx,
				eidx,
				alCons([]any{alSym("gpr"), gidx}, acc),
			)
		} else {
			return xaAirIntArgEntries(
				alTail(reps),
				target,
				alWrap((gidx + 1)),
				fidx,
				alWrap((eidx + 1)),
				alCons([]any{alSym("extra"), eidx, alSym("gpr")}, acc),
			)
		}
	}
}

// Result entries `(gpr R)`, `(fp REG)` or `(mv-root K)` of the ordered result reps `reps`, onto `acc` (reversed).
func xaAirIntRetEntries(reps any, target any, gidx any, fidx any, acc any) any {
	if (reps == nil) {
		return acc
	} else {
		rk := xaAirRaRepKind(xaAirRaNormRep(alHead(reps)))
		fpP := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
		trets := xaAirRaTgtRets(target)
		if alTruthy(fpP) {
			return xaAirIntRetEntries(
				alTail(reps),
				target,
				gidx,
				alWrap((fidx + 1)),
				alCons(func() any { if (fidx < xaAirIntFpArgCount(target)) { return []any{alSym("fp"), nth(fidx, xaAirRaTgtFp(target))} }; return []any{alSym("fp-overflow"), fidx} }(), acc),
			)
		} else if (gidx < xaListLen(trets)) {
			return xaAirIntRetEntries(
				alTail(reps),
				target,
				alWrap((gidx + 1)),
				fidx,
				alCons([]any{alSym("gpr"), nth(gidx, trets)}, acc),
			)
		} else {
			return xaAirIntRetEntries(
				alTail(reps),
				target,
				alWrap((gidx + 1)),
				fidx,
				alCons([]any{alSym("mv-root"), alWrap((gidx - xaListLen(trets)))}, acc),
			)
		}
	}
}

// Layout `(args-vec rets-vec (n-fp-reg m-tier2 n-fp-ret))` of a signature under convention `conv` (`legacy`,
// `raw-f64-v2`, `raw-mv`); the stub ignores `conv` and returns today's layout for every convention.
func xaAirIntArgLayout(target any, conv any, preps any, rreps any) any {
	return []any{
		xaAirListToVec(reverse(xaAirIntArgEntries(preps, target, 0, 0, 0, nil))),
		xaAirListToVec(reverse(xaAirIntRetEntries(rreps, target, 0, 0, nil))),
		[]any{8, 0, 8},
	}
}

// Argument entry of position `pos` in layout `lay`.
func xaAirIntArgSlot(lay any, pos any) any {
	return alVecRef(nth(0, lay), pos)
}

// Result entry of position `pos` in layout `lay`.
func xaAirIntRetSlot(lay any, pos any) any {
	return alVecRef(nth(1, lay), pos)
}

// True when the `fidx`-th FP/SIMD-class argument travels in an FP register under layout `lay` (nil: today's rule).
func xaAirIntFpArgRegP(lay any, fidx any) bool {
	return (fidx < func() any { if (lay == nil) { return 8 }; return nth(0, nth(2, lay)) }())
}

// True when the `fidx`-th FP/SIMD-class result returns in an FP register under layout `lay` (nil: today's rule).
func xaAirIntFpRetRegP(lay any, fidx any) bool {
	return (fidx < func() any { if (lay == nil) { return 8 }; return nth(2, nth(2, lay)) }())
}

// Layout a call-side consumer derives from the call instruction `ins` alone (its reserved `(abi ...)` clause), or nil
// for today's convention. No instruction carries the clause until W13-B, so the stub always answers nil.
func xaAirIntCallLayout(ins any, target any) any {
	return nil
}

// Declared types of the AIR parameters `params` (untyped ones as "val"), onto `acc` (reversed).
func xaAirIntParamTypes(params any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		pty := xaAirVParamType(alHead(params))
		return xaAirIntParamTypes(
			alTail(params),
			alCons(func() any { if (pty == nil) { return "val" }; return pty }(), acc),
		)
	}
}

// Representations of the entry-block parameter vreg ids `params` in `vregs` (unknown ones as "val"), onto `acc`.
func xaAirIntMfnParamReps(vregs any, params any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		rep := xaAirRaVidRep(vregs, alHead(params))
		return xaAirIntMfnParamReps(
			vregs,
			alTail(params),
			alCons(func() any { if (rep == nil) { return "val" }; return rep }(), acc),
		)
	}
}

// Layout of the own signature of `fn` (an AIR function: parameters and results; an RA `ra-mfn`: its entry-block
// parameters) under `target`, read by entry, return and RA-preference consumers; nil without a function or target.
// The stub derives today's legacy layout, so every consumer keeps its current registers.
func xaAirIntFnLayout(fn any, target any) any {
	if (!vecp(target)) {
		return nil
	} else if (pairp(fn) && alEq(alHead(fn), alSym("air-fn"))) {
		return xaAirIntArgLayout(
			target,
			alSym("legacy"),
			reverse(xaAirIntParamTypes(xaAirFnParams(fn), nil)),
			xaAirFnRets(fn),
		)
	} else if (vecp(fn) && (alLen(fn) > 3) && alEq(alVecRef(fn, 0), alSym("ra-mfn"))) {
		blks := alVecRef(fn, 3)
		return xaAirIntArgLayout(
			target,
			alSym("legacy"),
			func() any { if (alLen(blks) > 0) { return reverse(xaAirIntMfnParamReps(alVecRef(fn, 2), alVecRef(alVecRef(blks, 0), 3), nil)) }; return nil }(),
			nil,
		)
	} else {
		return nil
	}
}

// Layout a block terminator `tm` (op `tm-op`) passes its operands under: the function's own layout `fn-lay` for `ret`,
// the call layout for `tailcall` / `tailcall.u`, else nil (today's convention).
func xaAirIntTermLayout(tm any, tmOp any, fnLay any, target any) any {
	if alEqual(tmOp, "ret") {
		return fnLay
	} else if (alEqual(tmOp, "tailcall") || alEqual(tmOp, "tailcall.u")) {
		return xaAirIntCallLayout(tm, target)
	} else {
		return nil
	}
}

// XAO object `obj` (XAO1 text or XAO7 bytes per `xao7-p`) of module `cmod` extended with one `(abi-desc ...)` record per
// finalized guard-eliding worker of the AIR-L module `lmod` (ordered params and rets with rep, class and location, and
// the dropped guards), called through xa-xao-abi-desc-emit. No worker exists yet, so `obj` is returned unchanged.
func xaAirDualAbiDesc(cmod any, lmod any, xao7P any, obj any) any {
	return obj
}

