// [Alien pure view (go) | 43 fns, 0 structs | 4 effectful]
// effects: pmap=2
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
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
}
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
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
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

// True when every entry of a `__xa_newtype_meta` type-parameter list is a non-empty lowercase string.
// local
func xalT21aTparamsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (alTruthy(xalT15NameP(alHead(xs))) && alEqual(alHead(xs), stringDowncase(alHead(xs)))) {
		return xalT21aTparamsP(alTail(xs))
	} else {
		return nil
	}
}

// True when a raw base type slot is a non-boolean symbol or a non-empty proper list.
// local
func xalT21aRawTypeP(x any) bool {
	return ((symbolp(x) && (!(x == nil)) && (!(alEq(x, true)))) ||
		(pairp(x) && alTruthy(xalXifProperListP(x))))
}

// Explicit-stack check that a serialized predicate list has no improper tails, no `__xa_` symbols, and <= 4096 nodes.
// local
func xalT21aCleanP(stk []any, n int64) bool {
	if (stk == nil) {
		return true
	} else if (n > 4096) {
		return nil
	} else if pairp(alHead(stk)) {
		if alTruthy(xalXifProperListP(alHead(stk))) {
			return xalT21aCleanP(append(alHead(stk), alTail(stk)), alWrap((n + 1)))
		} else {
			panic("non-exhaustive")
		}
	} else if (symbolp(alHead(stk)) &&
		(!(alHead(stk) == nil)) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(alHead(stk)))
			return ((alLen(s) >= 5) && alEqual(alSub(s, 0, 5), "__xa_"))
		}())) {
		return nil
	} else {
		return xalT21aCleanP(alTail(stk), alWrap((n + 1)))
	}
}

// Validates a 7-element `(__xa_newtype_meta name ntparams tparams base-raw field preds)` XIF1 record.
func xalT21aMetaP(m string, f any) bool {
	return (alTruthy(stringEqAt(m, 0, "(__xa_newtype_meta ")) &&
		(xalListLen(f) == 7) &&
		alTruthy(func() any {
			nm := nth(1, f)
			ntp := nth(2, f)
			tps := nth(3, f)
			base := nth(4, f)
			fld := nth(5, f)
			preds := nth(6, f)
			return alAnd(
				xalT15NameP(nm),
				func() any {
					return alAnd(
						alEqual(nm, stringDowncase(nm)),
						func() any {
							return alAnd(
								numberp(ntp),
								func() any {
									return alAnd(
										(!f64p(ntp)),
										func() any {
											return alAnd(
												(ntp >= 0),
												func() any {
													return alAnd(
														xalXifProperListP(tps),
														func() any {
															return alAnd(
																(xalListLen(tps) == ntp),
																func() any {
																	return alAnd(
																		xalT21aTparamsP(tps),
																		func() any {
																			return alAnd(
																				xalT21aRawTypeP(base),
																				func() any {
																					return alAnd(
																						xalT21aCleanP([]any{base}, 0),
																						func() any {
																							return alAnd(
																								xalT15NameP(fld),
																								func() any {
																									return alOr(
																										(preds == nil),
																										func() any {
																											return alAnd(
																												pairp(preds),
																												func() any {
																													return alAnd(xalXifProperListP(preds), func() any { return xalT21aCleanP([]any{preds}, 0) })
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		}()))
}

// Duplicate-detection key `(cons "nt" <name>)` for a `__xa_newtype_meta` record, or nil if unparseable.
func xalT21aDupKey(m string) any {
	nm := xalXifMetaName(m)
	if (nm == nil) {
		return nil
	} else {
		return alCons("nt", nm)
	}
}

// Duplicate-walker step handling both newtype full-payload comparison and legacy unique-owner checks.
// Identical `__xa_newtype_meta` payloads for one name merge across units; different payloads fail with
// `cross-unit newtype mismatch: <n>`. Collisions between a newtype and a struct/data/type fail as duplicates.
func xalT21aDupStep(m string, kn any, idx int64, paths XalStrlist, seen map[string]any) struct{ Head any; Tail map[string]any } {
	kind := alHead(kn)
	nm := alTail(kn)
	key := alCat(kind, ":", nm)
	prev := seen[key]
	if alEqual(kind, "nt") {
		tprev := seen[alCat("typ:", nm)]
		if ((!(tprev == nil)) && (!(tprev == idx))) {
			return struct{ Head any; Tail map[string]any }{Head: alCat("Link error: cross-unit newtype mismatch: ", nm, " (conflicts with type in ", nth(tprev, paths), " and ", nth(idx, paths), ")"), Tail: seen}
		} else if (prev == nil) {
			return struct{ Head any; Tail map[string]any }{Head: nil, Tail: alPut(seen, key, alCons(idx, m))}
		} else if alEqual(alTail(prev), m) {
			return struct{ Head any; Tail map[string]any }{Head: nil, Tail: seen}
		} else {
			return struct{ Head any; Tail map[string]any }{Head: alCat("Link error: cross-unit newtype mismatch: ", nm, " (defined differently in ", nth(alHead(prev), paths), " and ", nth(idx, paths), ")"), Tail: seen}
		}
	} else if (alEqual(kind, "typ") && alHas(seen, alCat("nt:", nm))) {
		nprev := seen[alCat("nt:", nm)]
		if (!(alHead(nprev) == idx)) {
			return struct{ Head any; Tail map[string]any }{Head: alCat("Link error: cross-unit newtype mismatch: ", nm, " (conflicts with type in ", nth(alHead(nprev), paths), " and ", nth(idx, paths), ")"), Tail: seen}
		} else {
			return struct{ Head any; Tail map[string]any }{Head: nil, Tail: alPut(seen, key, idx)}
		}
	} else if ((!(prev == nil)) && (!(prev == idx))) {
		return struct{ Head any; Tail map[string]any }{Head: alCat(xalXifDupKindMsg(kind), nm, " defined in both ", nth(prev, paths), " and ", nth(idx, paths)), Tail: seen}
	} else {
		return struct{ Head any; Tail map[string]any }{Head: nil, Tail: alPut(seen, key, idx)}
	}
}

// Strips a single leading `!` or `&` sigil from a lowercased type name token.
// local
func xalT21aStripSigil(s string) string {
	if ((alLen(s) > 1) && ((alAt(s, 0) == 33) || (alAt(s, 0) == 38))) {
		return alSub(s, 1, alLen(s))
	} else {
		return s
	}
}

// True for the five packed vector family base names (after sigil stripping).
// local
func xalT21aPackedVecP(s string) bool {
	return (alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Collects the set of all lowercase newtype names declared by `__xa_newtype_meta` across all units in `imap`.
// local
func xalT21aCollectNtMetas(ms XalStrlist, acc XalStrset) XalStrset {
	if (ms == nil) {
		return acc
	} else {
		m := alHead(ms)
		nm := func() any { if alEqual(xalT15MetaHead(m), "__xa_newtype_meta") { return xalXifMetaName(m) }; return nil }()
		return xalT21aCollectNtMetas(
			alTail(ms),
			func() any { if alTruthy(nm) { return alPut(acc, stringDowncase(nm), true) }; return acc }(),
		)
	}
}

// Walks every unit index in `ks` to union all declared newtype names in `imap`.
// local
func xalT21aNtNamesLoop(ks XalIntlist, imap XalIdxvecmap, acc XalStrset) XalStrset {
	if (ks == nil) {
		return acc
	} else {
		rec := alGet(imap, alHead(ks))
		return xalT21aNtNamesLoop(
			alTail(ks),
			imap,
			func() any { if (rec == nil) { return acc }; return xalT21aCollectNtMetas(alAt(rec, 1), acc) }(),
		)
	}
}

// Set of all lowercase newtype names declared anywhere in `imap`.
func xalT21aNtNames(imap XalIdxvecmap) XalStrset {
	return xalT21aNtNamesLoop(mapKeys(imap), imap, map[any]any{})
}

// Explicit-stack check whether any parsed type expression in `stk` mentions a known newtype or a compound vector length.
// local
func xalT21aTypeNeedsT21P(stk []any, ntNames XalStrset, n int64) bool {
	if ((stk == nil) || (n > 100000)) {
		return nil
	} else if (symbolp(alHead(stk)) && (!(alHead(stk) == nil))) {
		low := xalT21aStripSigil(stringDowncase(alStr(alHead(stk))))
		if alHas(ntNames, low) {
			return true
		} else {
			return xalT21aTypeNeedsT21P(alTail(stk), ntNames, alWrap((n + 1)))
		}
	} else if pairp(alHead(stk)) {
		x := alHead(stk)
		if (alTruthy(xalXifProperListP(x)) && symbolp(alHead(x)) && (!(alHead(x) == nil))) {
			hlow := xalT21aStripSigil(stringDowncase(alStr(alHead(x))))
			ln := xalListLen(x)
			if alHas(ntNames, hlow) {
				return true
			} else if (alEqual(hlow, "vec") && (ln == 3) && pairp(nth(2, x))) {
				return true
			} else if (alTruthy(xalT21aPackedVecP(hlow)) && (ln == 2) && pairp(nth(1, x))) {
				return true
			} else {
				return xalT21aTypeNeedsT21P(xalXifPushElems(alTail(x), alTail(stk)), ntNames, alWrap((n + 1)))
			}
		} else {
			return xalT21aTypeNeedsT21P(xalXifPushElems(x, alTail(stk)), ntNames, alWrap((n + 1)))
		}
	} else {
		return xalT21aTypeNeedsT21P(alTail(stk), ntNames, alWrap((n + 1)))
	}
}

// True when one XIF1 `M` metadata record requires the `t21` feature marker.
func xalT21aMetaNeedsT21P(m string, ntNames XalStrset) bool {
	h := xalT15MetaHead(m)
	if alEqual(h, "__xa_newtype_meta") {
		return true
	} else if (alEqual(h, "__xa_xif_feat") ||
		alEqual(h, "__xa_mod_meta") ||
		alEqual(h, "__xa_data_base") ||
		alEqual(h, "__xa_tgen_retry") ||
		alEqual(h, "__xa_tgen_none")) {
		return nil
	} else {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && pairp(alHead(alAt(r, 1))))) {
			return nil
		} else {
			f := alHead(alAt(r, 1))
			if (alEqual(h, "__xa_struct_meta") && (xalListLen(f) >= 6)) {
				return xalT21aTypeNeedsT21P([]any{nth(5, f)}, ntNames, 0)
			} else if (alEqual(h, "__xa_data_meta") && (xalListLen(f) >= 7)) {
				return xalT21aTypeNeedsT21P([]any{nth(6, f)}, ntNames, 0)
			} else if (alEqual(h, "__xa_type_meta") && (xalListLen(f) >= 5)) {
				return xalT21aTypeNeedsT21P([]any{nth(4, f)}, ntNames, 0)
			} else if (alEqual(h, "__xa_trait_meta") ||
				alEqual(h, "__xa_trait_meta2") ||
				alEqual(h, "__xa_impl_meta") ||
				alEqual(h, "__xa_impl_meta2") ||
				alEqual(h, "__xa_tgen_meta")) {
				return xalT21aTypeNeedsT21P([]any{alTail(f)}, ntNames, 0)
			} else {
				return nil
			}
		}
	}
}

// True when any metadata entry of a unit requires the `t21` feature marker.
// local
func xalT21aMetasNeedT21P(ms XalStrlist, ntNames XalStrset) bool {
	if (ms == nil) {
		return nil
	} else if alTruthy(xalT21aMetaNeedsT21P(alHead(ms), ntNames)) {
		return true
	} else {
		return xalT21aMetasNeedT21P(alTail(ms), ntNames)
	}
}

// True when one XIF1 `S` signature stub mentions a known newtype or a compound vector length in type positions.
func xalT21aSigNeedsT21P(stub string, ntNames XalStrset) bool {
	r := tryParseLisp(stub)
	if (!(alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && pairp(alHead(alAt(r, 1))))) {
		return nil
	} else {
		f := alHead(alAt(r, 1))
		if (pairp(alTail(f)) && pairp(alTail(alTail(f))) && pairp(alTail(alTail(alTail(f))))) {
			return xalT21aTypeNeedsT21P(
				xalXifStubParamTypes(nth(2, f), []any{alTail(alTail(alTail(f)))}),
				ntNames,
				0,
			)
		} else {
			panic("non-exhaustive")
		}
	}
}

// True when any signature record of a unit requires the `t21` feature marker.
// local
func xalT21aSigsNeedT21P(sigs XalVeclist, ntNames XalStrset) bool {
	if (sigs == nil) {
		return nil
	} else if alTruthy(xalT21aSigNeedsT21P(alAt(alHead(sigs), 2), ntNames)) {
		return true
	} else {
		return xalT21aSigsNeedT21P(alTail(sigs), ntNames)
	}
}

// Precomputes per-producer Wave-T21 status `(vec has-t21-marker needs-t21 err-or-nil)` for every unit in `imap`;
// `needs-t21` covers Pillar A newtype records and mentions and the Pillar C compound-length and `#L:` scans.
// local
func xalT21aBuildPmap(ks XalIntlist, imap XalIdxvecmap, ntNames XalStrset, acc XalIdxvecmap) XalIdxvecmap {
	if (ks == nil) {
		return acc
	} else {
		u := alHead(ks)
		rec := alGet(imap, u)
		metas := func() any { if (rec == nil) { return nil }; return alAt(rec, 1) }()
		sigs := func() any { if (rec == nil) { return nil }; return alAt(rec, 2) }()
		hasMk := xalT15MemberP("(__xa_xif_feat \"t21\")", metas)
		needs := alOr(
			xalT21aMetasNeedT21P(metas, ntNames),
			func() any {
				return alOr(
					xalT21aSigsNeedT21P(sigs, ntNames),
					func() any {
						return alOr(xalT21MetasNeedMarkerP(metas), func() any { return xalT21SigsNeedMarkerP(sigs) })
					},
				)
			},
		)
		err := func() any { if (alTruthy(needs) && (!alTruthy(hasMk))) { return alCat("cross-unit interface of ", alStr(u), " uses Wave-T21 records without the t21 marker") }; return nil }()
		return xalT21aBuildPmap(alTail(ks), imap, ntNames, alPut(acc, u, []any{hasMk, needs, err}))
	}
}

// Builds cached Wave-T21 context `(vec nt-names pmap)` stored at slot 6 of `ictx`.
func xalT21aBuildInfo(imap XalIdxvecmap) []any {
	ntNames := xalT21aNtNames(imap)
	return []any{ntNames, xalT21aBuildPmap(mapKeys(imap), imap, ntNames, map[any]any{})}
}

// Retrieves cached Wave-T21 info from `ictx` slot 6, building on demand for contexts without slot 6.
func xalT21aInfoOf(ictx []any) []any {
	cached := alVecGetOr(ictx, 6, nil)
	if (cached == nil) {
		return xalT21aBuildInfo(alAt(ictx, 0))
	} else {
		return cached
	}
}

// Runs an incremental build pipeline thunk under `xa-try`, turning a Wave-T21 producer-check trap into a pipeline error.
// !caps: (!io !fs !exec !actors !try)
func xalT21aRunPipe(thunk func() []any) []any {
	r := xaTry(thunk)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return []any{nil, nil, 0, 0, alStr(alAt(r, 1)), nil}
	}
}

// Validates producer unit `pidx` against its own `(__xa_xif_feat "t21")` marker; traps with the exact Section 7.1
// diagnostic if its metadata or signatures use Wave-T21 records without the marker.
func xalT21aChkProducer(pidx int64, ictx []any) bool {
	pmap := alAt(xalT21aInfoOf(ictx), 1)
	pinfo := alGet(pmap, pidx)
	if (alTruthy(pinfo) && alTruthy(alAt(pinfo, 2))) {
		panic(alAt(pinfo, 2))
	} else {
		return true
	}
}

// True when a producer in `pids` publishes Wave-T21 records without the `t21` marker (its producer check would trap).
// local
func xalT21aPidsPendingP(pids XalIntlist, pmap XalIdxvecmap) bool {
	if (pids == nil) {
		return nil
	} else {
		pinfo := alGet(pmap, alHead(pids))
		if (alTruthy(pinfo) && alTruthy(alAt(pinfo, 2))) {
			return true
		} else {
			return xalT21aPidsPendingP(alTail(pids), pmap)
		}
	}
}

// True when some unit's isolated interface names a sibling newtype without the `t21` marker it gains only from its
// own phase-2 re-derivation.
func xalT21aAnyPendingP(ictx []any) bool {
	pmap := alAt(xalT21aInfoOf(ictx), 1)
	return xalT21aPidsPendingP(mapKeys(pmap), pmap)
}

// Marks every pending producer of `pmap` as carrying the marker (status `(vec t needs nil)`).
// local
func xalT21aRelaxPmap(ks XalIntlist, pmap XalIdxvecmap) XalIdxvecmap {
	if (ks == nil) {
		return pmap
	} else {
		pinfo := alGet(pmap, alHead(ks))
		return xalT21aRelaxPmap(
			alTail(ks),
			func() any { if (alTruthy(pinfo) && alTruthy(alAt(pinfo, 2))) { return alPut(pmap, alHead(ks), []any{true, alAt(pinfo, 1), nil}) }; return pmap }(),
		)
	}
}

// Phase-2-only interface context in which pending producers' groups count as marked: every unit of the build comes
// from the same compiler, and the strict context is still used for the final interfaces and every object compile.
func xalT21aRelaxPending(ictx []any) []any {
	info := xalT21aInfoOf(ictx)
	return []any{
		alAt(ictx, 0),
		alAt(ictx, 1),
		alAt(ictx, 2),
		alAt(ictx, 3),
		alVecGetOr(ictx, 4, nil),
		alVecGetOr(ictx, 5, nil),
		[]any{alAt(info, 0), xalT21aRelaxPmap(mapKeys(alAt(info, 1)), alAt(info, 1))},
	}
}

// True when producer `pidx` carries `(__xa_xif_feat "t21")`.
// local
func xalT21aProdHasMarkerP(pidx int64, ictx []any) bool {
	pinfo := alGet(alAt(xalT21aInfoOf(ictx), 1), pidx)
	if (pinfo == nil) {
		return nil
	} else {
		return alAt(pinfo, 0)
	}
}

// True when any producer in `pids` has either Wave-T21 records or the `t21` feature marker.
func xalT21aAnyT21ProducerP(pids XalIntlist, ictx []any) bool {
	if (pids == nil) {
		return nil
	} else {
		pinfo := alGet(alAt(xalT21aInfoOf(ictx), 1), alHead(pids))
		if (alTruthy(pinfo) && (alTruthy(alAt(pinfo, 0)) || alTruthy(alAt(pinfo, 1)))) {
			return true
		} else {
			return xalT21aAnyT21ProducerP(alTail(pids), ictx)
		}
	}
}

// True when a `__xa_newtype_meta` record's base type mentions a sibling trigger outside its own type parameters.
// local
func xalT21aNtMetaNeedsP(m string, self int64, tmap map[string]XalIntlist) bool {
	r := tryParseLisp(m)
	if (!(alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && pairp(alHead(alAt(r, 1))))) {
		return nil
	} else {
		f := alHead(alAt(r, 1))
		if (xalListLen(f) == 7) {
			return xalXifSymsHitSib(xalXifSymsLoop([]any{nth(4, f)}, nil), nth(3, f), self, tmap)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Checks whether any `__xa_newtype_meta` in `metas` depends on a sibling trigger.
// local
func xalT21aNtMetasRefineP(metas XalStrlist, self int64, tmap map[string]XalIntlist) bool {
	if (metas == nil) {
		return nil
	} else if (alTruthy(stringEqAt(alHead(metas), 0, "(__xa_newtype_meta ")) &&
		alTruthy(xalT21aNtMetaNeedsP(alHead(metas), self, tmap))) {
		return true
	} else {
		return xalT21aNtMetasRefineP(alTail(metas), self, tmap)
	}
}

// Checks whether any signature of unit `self` mentions a newtype declared by a sibling unit (triggering phase-2 refinement).
// local
func xalT21aSigsRefineP(sigs XalVeclist, self int64, ntNames XalStrset, tmap map[string]XalIntlist) bool {
	if (sigs == nil) {
		return nil
	} else if alTruthy(func() any {
		stub := alAt(alHead(sigs), 2)
		return alAnd(
			xalT21aSigNeedsT21P(stub, ntNames),
			func() any {
				return xalXifSymsHitSib(xalXifMetaTrigSyms(stub), nil, self, tmap)
			},
		)
	}()) {
		return true
	} else {
		return xalT21aSigsRefineP(alTail(sigs), self, ntNames, tmap)
	}
}

// Phase-2 refinement gate for Wave-T21: re-derive unit `self` when its newtypes or signatures reference sibling newtypes.
func xalT21aNeedsRefineP(self int64, rec []any, ictx []any) bool {
	ntNames := alAt(xalT21aInfoOf(ictx), 0)
	tmap := alAt(ictx, 1)
	return (alTruthy(xalT21aNtMetasRefineP(alAt(rec, 1), self, tmap)) ||
		((alLen(ntNames) > 0) && alTruthy(xalT21aSigsRefineP(alAt(rec, 2), self, ntNames, tmap))))
}

// Adds every signature's producer index `(at (get smap nm) 0)` to producer set `acc`.
// local
func xalT21aSigProds(snames XalStrlist, smap XalVecmap, acc XalIdxset) XalIdxset {
	if (snames == nil) {
		return acc
	} else {
		rec := alGet(smap, alHead(snames))
		return xalT21aSigProds(
			alTail(snames),
			smap,
			func() any { if alTruthy(rec) { return alPut(acc, alAt(rec, 0), true) }; return acc }(),
		)
	}
}

// Filters sorted signature names `snames` to those produced by unit `pidx`, preserving sorted order.
// local
func xalT21aSigsForProd(snames XalStrlist, pidx int64, smap XalVecmap, acc XalStrlist) XalStrlist {
	if (snames == nil) {
		return reverse(acc)
	} else {
		rec := alGet(smap, alHead(snames))
		return xalT21aSigsForProd(
			alTail(snames),
			pidx,
			smap,
			func() any { if (alTruthy(rec) && (alAt(rec, 0) == pidx)) { return alCons(alHead(snames), acc) }; return acc }(),
		)
	}
}

// Prepends `xs` onto `acc` in reverse order (so reversing `acc` yields `xs` in original order).
// local
func xalT21aPushRev(xs XalStrlist, acc XalStrlist) XalStrlist {
	if (xs == nil) {
		return acc
	} else {
		return xalT21aPushRev(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Emits per-producer `(xif-unit <idx> <t21-p>)` boundary, that producer's metadata (if in `mods`), and its signatures
// in sorted name order, accumulating items in reverse order into `acc`.
// local
func xalT21aGroupItemsLoop(pids XalIntlist, mods XalIdxset, snames XalStrlist, ictx []any, acc XalStrlist) XalStrlist {
	if (pids == nil) {
		return acc
	} else {
		p := alHead(pids)
		_chk := xalT21aChkProducer(p, ictx)
		mRev := func() any { if alHas(mods, p) { return xalXifMetaItemsOne(alAt(alGet(alAt(ictx, 0), p), 1), nil) }; return nil }()
		psigs := xalT21aSigsForProd(snames, p, alAt(ictx, 2), nil)
		sRev := xalXifSigItems(psigs, alAt(ictx, 2), nil)
		if ((mRev == nil) && (sRev == nil)) {
			return xalT21aGroupItemsLoop(alTail(pids), mods, snames, ictx, acc)
		} else {
			bnd := alCat("(xif-unit ", alStr(p), " ", func() any { if alTruthy(xalT21aProdHasMarkerP(p, ictx)) { return "t" }; return "nil" }(), ")\n")
			__th_1 := acc
			__th_2 := alCons(bnd, __th_1)
			__th_3 := xalT21aPushRev(reverse(mRev), __th_2)
			__th_4 := xalT21aPushRev(reverse(sRev), __th_3)
			return xalT21aGroupItemsLoop(alTail(pids), mods, snames, ictx, __th_4)
		}
	}
}

// Formats `xal-xif-meta-text-for` output: uses `(xif-unit <idx> <t21-p>)` groups when any selected producer carries
// Wave-T21 records or the `t21` marker, and keeps byte-identical flat output otherwise.
func xalT21aMetaTextFor(mods XalIdxset, ictx []any) string {
	midx := xalXifSortFx(mapKeys(mods))
	if (midx == nil) {
		return ""
	} else if alTruthy(xalT21aAnyT21ProducerP(midx, ictx)) {
		items := xalT21aGroupItemsLoop(midx, mods, nil, ictx, nil)
		if (items == nil) {
			return ""
		} else {
			return bytesConcat(alCons("(", append(reverse(items), []any{")\n"})))
		}
	} else {
		mItems := xalXifMetaItems(midx, ictx, nil)
		if (mItems == nil) {
			return ""
		} else {
			return bytesConcat(alCons("(", append(reverse(mItems), []any{")\n"})))
		}
	}
}

// Formats `xal-xif-text-of` output: groups metadata and signatures per producer behind `(xif-unit <idx> <t21-p>)`
// when any selected producer carries Wave-T21 records or `t21`, with `(xif-ustd ...)` outside all groups after the last.
func xalT21aTextOf(mods XalIdxset, snames XalStrlist, ustd XalStrset, ictx []any) string {
	pAll := xalT21aSigProds(snames, alAt(ictx, 2), mods)
	pids := xalXifSortFx(mapKeys(pAll))
	uItems := xalXifUstdItems(xalSortStrList(mapKeys(ustd)), nil)
	if alTruthy(xalT21aAnyT21ProducerP(pids, ictx)) {
		gItems := xalT21aGroupItemsLoop(pids, mods, snames, ictx, nil)
		if ((gItems == nil) && (uItems == nil)) {
			return ""
		} else {
			return bytesConcat(alCons("(", append(reverse(gItems), append(reverse(uItems), []any{")\n"}))))
		}
	} else {
		midx := xalXifSortFx(mapKeys(mods))
		mItems := xalXifMetaItems(midx, ictx, nil)
		sItems := xalXifSigItems(snames, alAt(ictx, 2), nil)
		if ((mItems == nil) && (sItems == nil) && (uItems == nil)) {
			return ""
		} else {
			return bytesConcat(alCons("(", append(reverse(mItems), append(reverse(sItems), append(reverse(uItems), []any{")\n"})))))
		}
	}
}

// Runs a thunk under `xa-try` and verifies it traps with a message containing `needle`; returns nil on match or failure text.
// local
// !caps: !try
func xalT21aStExpectErr(label string, needle string, thunk func() any) *string {
	r := xaTry(thunk)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alCat("Self-test failed: t21a ", label, ": expected error containing ", needle, ", got ok")
	} else if (stringFind(alStr(alAt(r, 1)), needle, 0) >= 0) {
		return nil
	} else {
		return alCat("Self-test failed: t21a ", label, ": expected ", needle, ", got ", alStr(alAt(r, 1)))
	}
}

// Checks feature marker validation, 7-element `__xa_newtype_meta` validation, scanner version, header key, and `&` triggers.
// local
func xalT21aStRecords() *string {
	nt1 := "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
	nt2 := "(__xa_newtype_meta \"id\" 1 (\"a\") i64 \"val\" nil)"
	nt3 := "(__xa_newtype_meta \"cb\" 1 (\"!e\") (fn (i64) i64 !e) \"val\" nil)"
	nt4 := "(__xa_newtype_meta \"port\" 0 () i64 \"val\" ((and (>= p 1) (<= p 65535))))"
	nt5 := "(__xa_newtype_meta \"acct/userid\" 0 () i64 \"val\" nil)"
	bad := []any{
		"(__xa_xif_feat \"t99\")",
		"(__xa_newtype_meta \"userid\" 0 () i64 \"val\")",
		"(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil extra)",
		"(__XA_NEWTYPE_META \"userid\" 0 () i64 \"val\" nil)",
		"(__xa_newtype_meta \"UserId\" 0 () i64 \"val\" nil)",
		"(__xa_newtype_meta \"userid\" -1 () i64 \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 1 () i64 \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 1 (123) i64 \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 1 (\"A\") i64 \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 1 (a) i64 \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 0 () nil \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 0 () __xa_evil \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 0 () (vec __xa_evil) \"val\" nil)",
		"(__xa_newtype_meta \"userid\" 0 () i64 42 nil)",
		"(__xa_newtype_meta \"userid\" 0 () i64 \"val\" ((__xa_bad 1)))",
	}
	dh1 := alAt(xalScanSigs("(newtype UserId i64)\n"), 7)
	dh2 := alAt(xalScanSigs("(newtype UserId f64)\n"), 7)
	tmap := alPut(map[any]any{}, "buf", []any{0})
	hk1, may1 := xalIfaceHeaderKey("(newtype UserId i64)\n", "0123456789abcdef")
	hk2, may2 := xalIfaceHeaderKey("(newtype UserId f64)\n", "fedcba9876543210")
	if (!(alEqual(xalSigScannerVer(), "xsg8-scan-v10"))) {
		return "Self-test failed: t21a xal-sig-scanner-ver is not xsg8-scan-v10"
	} else if (!(alMapGetOr(alAt(xalScanSigs("(def f-rec ((r (!record (:x i64)))) -> i64 1)"), 8), "f-rec", 0) == 1)) {
		return "Self-test failed: xal-scan-sigs missed !record uniqueness bit"
	} else if (!(alTruthy(xalXifValidMetaP("(__xa_xif_feat \"t21\")")) &&
		(xalXifMetaDupKey("(__xa_xif_feat \"t21\")") == nil))) {
		return "Self-test failed: t21a feature marker validation or dup key"
	} else if (!(alTruthy(xalXifValidMetaP(nt1)) &&
		alTruthy(xalXifValidMetaP(nt2)) &&
		alTruthy(xalXifValidMetaP(nt3)) &&
		alTruthy(xalXifValidMetaP(nt4)) &&
		alTruthy(xalXifValidMetaP(nt5)))) {
		return "Self-test failed: t21a rejected a valid 7-element __xa_newtype_meta"
	} else if alTruthy(xalStAnyValidMetaP(bad)) {
		return "Self-test failed: t21a accepted a malformed __xa_newtype_meta or t99 marker"
	} else if ((!alTruthy(may1)) || (!alTruthy(may2)) || (alLen(hk1) == 0) || alEqual(hk1, hk2)) {
		return "Self-test failed: t21a xal-iface-header-key missed declaration-only newtype"
	} else if ((alLen(dh1) == 0) || alEqual(dh1, dh2)) {
		return "Self-test failed: t21a xal-scan-sigs did not hash newtype declaration"
	} else if (!(alEqual(xalXifTrigIdxs("&buf", tmap), []any{0}) &&
		alEqual(xalXifTrigIdxs("!buf", tmap), []any{0}))) {
		return "Self-test failed: t21a xal-xif-trig-idxs did not strip leading &"
	} else {
		return nil
	}
}

// Checks duplicate walker payload comparison: identical merge, conflicting payload rejection, and struct collision.
// local
func xalT21aStDups() *string {
	ntI := "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
	ntF := "(__xa_newtype_meta \"userid\" 0 () f64 \"val\" nil)"
	stU := "(__xa_struct_meta \"userid\" 1 (1) 0 (i64) nil)"
	paths := []any{"a.aln", "b.aln"}
	imapSame := alPut(alPut(map[any]any{}, 0, []any{nil, []any{ntI}, nil}), 1, []any{nil, []any{ntI}, nil})
	imapDiff := alPut(alPut(map[any]any{}, 0, []any{nil, []any{ntI}, nil}), 1, []any{nil, []any{ntF}, nil})
	imapColl := alPut(alPut(map[any]any{}, 0, []any{nil, []any{stU}, nil}), 1, []any{nil, []any{ntI}, nil})
	errSame := xalXifDupCheck(0, 2, imapSame, paths, map[any]any{})
	errDiff := xalXifDupCheck(0, 2, imapDiff, paths, map[any]any{})
	errColl := xalXifDupCheck(0, 2, imapColl, paths, map[any]any{})
	if (!(errSame == nil)) {
		return alCat("Self-test failed: t21a identical newtype metas did not merge: ", alStr(errSame))
	} else if ((errDiff == nil) || (stringFind(errDiff, "cross-unit newtype mismatch: userid", 0) < 0)) {
		return alCat("Self-test failed: t21a conflicting newtype metas not rejected: ", alStr(errDiff))
	} else if ((errColl == nil) || (stringFind(errColl, "cross-unit newtype mismatch: userid", 0) < 0)) {
		return alCat("Self-test failed: t21a newtype/struct collision not rejected: ", alStr(errColl))
	} else {
		return nil
	}
}

// Checks per-producer `t21` marker validation on metadata, signature-only producers, compound lengths, and both unit orders.
// local
// !caps: !try
func xalT21aStProducers() *string {
	mk := "(__xa_xif_feat \"t21\")"
	nt := "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
	sgNt := []any{"use-id", 1, "(def use-id ((u UserId)) -> i64 nil)"}
	sgOk := []any{"plain", 1, "(def plain ((x i64)) -> i64 nil)"}
	sgCl := []any{"grow", 1, "(def (grow N) ((v (vec i64 (+ N 1)))) -> i64 nil)"}
	imNomk := alPut(alPut(map[any]any{}, 0, []any{[]any{"userid"}, []any{nt}, nil}), 1, []any{nil, nil, nil})
	icNomk := xalXifContext(imNomk, 2, map[any]any{})
	imSigOk := alPut(alPut(alPut(map[any]any{}, 0, []any{[]any{"userid"}, []any{mk, nt}, nil}), 1, []any{nil, []any{mk}, []any{sgNt}}), 2, []any{nil, nil, nil})
	icSigOk := xalXifContext(imSigOk, 3, map[any]any{})
	imSigBad := alPut(alPut(alPut(map[any]any{}, 0, []any{[]any{"userid"}, []any{mk, nt}, nil}), 1, []any{nil, nil, []any{sgNt}}), 2, []any{nil, nil, nil})
	icSigBad := xalXifContext(imSigBad, 3, map[any]any{})
	imRevBad := alPut(alPut(alPut(map[any]any{}, 0, []any{nil, nil, []any{sgNt}}), 1, []any{[]any{"userid"}, []any{mk, nt}, nil}), 2, []any{nil, nil, nil})
	icRevBad := xalXifContext(imRevBad, 3, map[any]any{})
	imAbOk := alPut(alPut(alPut(map[any]any{}, 0, []any{[]any{"userid"}, []any{mk, nt}, nil}), 1, []any{nil, nil, []any{sgOk}}), 2, []any{nil, nil, nil})
	icAbOk := xalXifContext(imAbOk, 3, map[any]any{})
	imBaOk := alPut(alPut(alPut(map[any]any{}, 0, []any{nil, nil, []any{sgOk}}), 1, []any{[]any{"userid"}, []any{mk, nt}, nil}), 2, []any{nil, nil, nil})
	icBaOk := xalXifContext(imBaOk, 3, map[any]any{})
	imClBad := alPut(alPut(map[any]any{}, 0, []any{nil, nil, []any{sgCl}}), 1, []any{nil, nil, nil})
	icClBad := xalXifContext(imClBad, 2, map[any]any{})
	cUid := bytesConcat([]any{bytesU32(6), "userid"})
	cUse := bytesConcat([]any{bytesU32(6), "use-id"})
	cBoth := bytesConcat([]any{bytesU32(6), "userid", bytesU32(5), "plain"})
	cGrow := bytesConcat([]any{bytesU32(4), "grow"})
	return alOr(
		xalT21aStExpectErr(
			"meta-without-marker",
			"cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
			func() any {
				return xalXifMetaTextFor(1, cUid, "", "", icNomk)
			},
		),
		func() any {
			return alOr(
				xalT21aStExpectErr(
					"sig-only-without-marker",
					"cross-unit interface of 1 uses Wave-T21 records without the t21 marker",
					func() any {
						return xalXifTextFor(2, cUse, "", "", icSigBad)
					},
				),
				func() any {
					return alOr(
						xalT21aStExpectErr(
							"two-prods-ba-rej",
							"cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
							func() any {
								return xalXifTextFor(2, cUse, "", "", icRevBad)
							},
						),
						func() any {
							return alOr(
								xalT21aStExpectErr(
									"compound-len-without-marker",
									"cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
									func() any {
										return xalXifTextFor(1, cGrow, "", "", icClBad)
									},
								),
								func() any {
									return func() any {
										ok1 := xalXifTextFor(2, cUse, "", "", icSigOk)
										ok2 := xalXifTextFor(2, cBoth, "", "", icAbOk)
										ok3 := xalXifTextFor(2, cBoth, "", "", icBaOk)
										if ((stringFind(ok1, "(xif-unit 0 t)\n", 0) < 0) ||
											(stringFind(ok1, "(xif-unit 1 t)\n", 0) < 0) ||
											(stringFind(ok1, "(xif-sig \"use-id\"", 0) < 0)) {
											return alCat("Self-test failed: t21a sig-only producer grouping: ", ok1)
										} else if ((stringFind(ok2, "(xif-unit 0 t)\n", 0) < 0) || (stringFind(ok2, "(xif-unit 1 nil)\n", 0) < 0)) {
											return alCat("Self-test failed: t21a two-producers AB grouping: ", ok2)
										} else if ((stringFind(ok3, "(xif-unit 0 nil)\n", 0) < 0) || (stringFind(ok3, "(xif-unit 1 t)\n", 0) < 0)) {
											return alCat("Self-test failed: t21a two-producers BA grouping: ", ok3)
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
}

// Checks grouping layout: legacy units keep zero boundaries, T21 units emit per-producer groups, `xif-ustd` and pins
// stay outside after the last group, and `xal-xif-meta-text-for` uses the same grouped format.
// local
func xalT21aStGrouping() *string {
	mk := "(__xa_xif_feat \"t21\")"
	nt := "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
	st := "(__xa_struct_meta \"pt\" 1 (1) 0 (i64) nil)"
	sgA := []any{"alpha", 1, "(def alpha ((u UserId)) -> i64 nil)"}
	sgB := []any{"beta", 1, "(def beta ((x i64)) -> i64 nil)"}
	imLeg := alPut(alPut(map[any]any{}, 0, []any{[]any{"pt"}, []any{st}, []any{sgB}}), 1, []any{nil, nil, nil})
	icLeg := xalXifContext(imLeg, 2, map[any]any{})
	cLeg := bytesConcat([]any{bytesU32(2), "pt", bytesU32(4), "beta"})
	tLeg := xalXifTextFor(1, cLeg, "", "", icLeg)
	mLeg := xalXifMetaTextFor(1, cLeg, "", "", icLeg)
	imT21 := alPut(alPut(alPut(map[any]any{}, 0, []any{[]any{"userid"}, []any{mk, nt}, []any{sgA}}), 1, []any{nil, nil, []any{sgB}}), 2, []any{nil, nil, nil})
	icT21 := xalXifContext(imT21, 3, alPut(map[any]any{}, "my-std", true))
	cT21 := bytesConcat([]any{bytesU32(6), "userid", bytesU32(5), "alpha", bytesU32(4), "beta", bytesU32(6), "my-std"})
	tT21 := xalXifTextFor(2, cT21, "", "", icT21)
	tPin := xalXifItemsWithPins(tT21, "(xif-meta (__xa_data_base \"d\" 1000))")
	mT21 := xalXifMetaTextFor(2, cT21, "", "", icT21)
	pU0 := stringFind(tPin, "(xif-unit 0 t)\n", 0)
	pNt := stringFind(tPin, "(xif-meta (__xa_newtype_meta", 0)
	pAl := stringFind(tPin, "(xif-sig \"alpha\"", 0)
	pU1 := stringFind(tPin, "(xif-unit 1 nil)\n", 0)
	pBe := stringFind(tPin, "(xif-sig \"beta\"", 0)
	pUs := stringFind(tPin, "(xif-ustd \"my-std\")", 0)
	pDb := stringFind(tPin, "(xif-meta (__xa_data_base", 0)
	if ((stringFind(tLeg, "xif-unit", 0) >= 0) || (stringFind(mLeg, "xif-unit", 0) >= 0)) {
		return "Self-test failed: t21a legacy non-T21 output emitted xif-unit boundary"
	} else if (!((pU0 >= 0) &&
		(pNt > pU0) &&
		(pAl > pNt) &&
		(pU1 > pAl) &&
		(pBe > pU1) &&
		(pUs > pBe) &&
		(pDb > pUs))) {
		return alCat("Self-test failed: t21a grouped output order wrong: ", tPin)
	} else if ((stringFind(mT21, "(xif-unit 0 t)\n", 0) < 0) ||
		(stringFind(mT21, "(xif-meta (__xa_newtype_meta", 0) < 0) ||
		(stringFind(mT21, "xif-sig", 0) >= 0)) {
		return alCat("Self-test failed: t21a meta-text-for grouping wrong: ", mT21)
	} else if (!(alTruthy(xalT21aNeedsRefineP(1, []any{nil, nil, []any{sgA}}, icT21)))) {
		return "Self-test failed: t21a phase-2 refine gate missed signature mentioning sibling newtype"
	} else {
		return nil
	}
}

// Runs all Wave-T21 Pillar A linker self-tests, returning the first failure message or nil.
// !caps: !try
func xalRunSelfTestT21a() *string {
	return alOr(
		xalT21aStRecords(),
		func() any {
			return alOr(
				xalT21aStDups(),
				func() any {
					return alOr(xalT21aStProducers(), func() any { return xalT21aStGrouping() })
				},
			)
		},
	)
}

