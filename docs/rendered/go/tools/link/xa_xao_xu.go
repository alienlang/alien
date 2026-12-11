// [Alien pure view (go) | 52 fns, 0 structs | 0 effectful]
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

// Tests whether a lowercase head names a Wave-T18E record.
func xalXuHeadP(h string) bool {
	return xalT15MemberP(
		h,
		[]any{"__xa_pimpl_meta", "__xa_pimpl_none", "__xa_tdef_meta", "__xa_tdef_none"},
	)
}

// The z-encoding of the shared naming contract (`xa-tr-zenc`): `z` doubles to `zz`, other lowercase letters and
// digits stay and every other byte becomes `z<hh>`.
func xalXuZenc(s string) string {
	low := stringDowncase(s)
	return xalXuZencLoop(low, 0, alLen(low), nil)
}

// Byte loop of `xal-xu-zenc`.
func xalXuZencLoop(s string, i int64, n int64, acc XalStrlist) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		return xalXuZencLoop(
			s,
			alWrap((i + 1)),
			n,
			alCons(func() any {
				if (c == 122) {
					return "zz"
				} else if (((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57))) {
					return alSub(s, i, alWrap((i + 1)))
				} else {
					return alCat("z", alCat(xalXuHex(alShr(c, 4)), xalXuHex((c & 15))))
				}
			}(), acc),
		)
	}
}

// Lowercase hex digit of a nibble.
func xalXuHex(v int64) string {
	return alSub("0123456789abcdef", v, alWrap((v + 1)))
}

// Base name of a possibly module-qualified name.
func xalXuBase(nm string) string {
	sl := xalXifLastSlash(nm, 0, alLen(nm), -1)
	if (sl < 0) {
		return nm
	} else {
		return alSub(nm, alWrap((sl + 1)), alLen(nm))
	}
}

// Name prefix of the method templates of one parameterized impl, `__xat_bimpl_<trait>_<comp>_`.
func xalXuBimplPfx(tlow string, comp string) string {
	return alCat("__xat_bimpl_", alCat(xalXuZenc(tlow), alCat("_", alCat(comp, "_"))))
}

// Name of the default-method template of one trait method, `__xat_tdef_<trait>_<method>`.
func xalXuTdefName(tlow string, m string) string {
	return alCat("__xat_tdef_", alCat(xalXuZenc(tlow), alCat("_", xalXuZenc(xalXuBase(m)))))
}

// A published trait name: non-empty, lowercase, outside `__xat_`, without spaces, and a plain name or one
// `mod/name` qualifier whose module part is a valid module name (the compiler's `xa-trxu-tname-p`).
func xalXuTnameP(s any) bool {
	return (stringp(s) &&
		(alLen(s) > 0) &&
		alEqual(s, stringDowncase(s)) &&
		(stringFind(s, "__xat_", 0) < 0) &&
		(stringFind(s, " ", 0) < 0) &&
		alTruthy(func() any {
			sl := stringFind(s, "/", 0)
			return alOr(
				(sl < 0),
				func() any {
					return alAnd(
						(sl > 0),
						func() any {
							return alAnd(
								(sl < alWrap((alLen(s) - 1))),
								func() any {
									return alAnd(
										(stringFind(s, "/", alWrap((sl + 1))) < 0),
										func() any {
											return xalXuModnameP(alSub(s, 0, sl))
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

// A module name: 1..64 bytes of dot-separated segments, each a letter or `_` followed by letters, digits, `_` or
// `-` (the compiler's `xa-mod-valid-name-p`).
func xalXuModnameP(s string) bool {
	return ((alLen(s) >= 1) &&
		(alLen(s) <= 64) &&
		(xalXuCountByte(s, 46, 0, 0) <= 7) &&
		alTruthy(xalXuModnameLoop(s, 0, alLen(s), true)))
}

// Number of bytes `b` in `s` from `i`.
func xalXuCountByte(s string, b int64, i int64, acc int64) int64 {
	if (i >= alLen(s)) {
		return acc
	} else {
		return xalXuCountByte(
			s,
			b,
			alWrap((i + 1)),
			func() any { if (alAt(s, i) == b) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Byte loop of `xal-xu-modname-p`; `start` is true at the first byte of a segment.
func xalXuModnameLoop(s string, i int64, n int64, start bool) bool {
	if (i >= n) {
		return (!alTruthy(start))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if alTruthy(start) {
				return nil
			} else {
				return xalXuModnameLoop(s, alWrap((i + 1)), n, true)
			}
		} else if (((c >= 97) && (c <= 122)) || (c == 95)) {
			return xalXuModnameLoop(s, alWrap((i + 1)), n, nil)
		} else if ((!alTruthy(start)) && (((c >= 48) && (c <= 57)) || (c == 45))) {
			return xalXuModnameLoop(s, alWrap((i + 1)), n, nil)
		} else {
			return nil
		}
	}
}

// Every string of a list is a valid published trait name.
func xalXuTnamesP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xalXuTnameP(alHead(xs)))) {
		return xalXuTnamesP(alTail(xs))
	} else {
		return nil
	}
}

// The mangled component of a target list (the compiler's `xa-trxu-targets-comp`): per position `zv` for an impl
// variable, the z-encoded name of a named type, the z-encoded head of a constructor pattern, joined by `__`; nil
// for any other shape.
func xalXuTargetsComp(ts any, ivs XalStrlist, acc any) any {
	if (!pairp(ts)) {
		return acc
	} else {
		t0 := alHead(ts)
		c := func() any {
			if (symbolp(t0) && (!(t0 == nil)) && alTruthy(xalT15MemberP(stringDowncase(alStr(t0)), ivs))) {
				return "zv"
			} else if (symbolp(t0) && (!(t0 == nil))) {
				return xalXuZenc(alStr(t0))
			} else if (pairp(t0) && symbolp(alHead(t0)) && (!(alHead(t0) == nil))) {
				return xalXuZenc(alStr(alHead(t0)))
			} else {
				return nil
			}
		}()
		if (c == nil) {
			return nil
		} else {
			return xalXuTargetsComp(
				alTail(ts),
				ivs,
				func() any { if (acc == nil) { return c }; return alCat(acc, alCat("__", c)) }(),
			)
		}
	}
}

// A mangled component: non-empty lowercase letters, digits and `_`.
func xalXuCompP(s any) bool {
	return (stringp(s) && (alLen(s) > 0) && alTruthy(xalXuCompLoop(s, 0, alLen(s))))
}

// Byte loop of `xal-xu-comp-p`.
func xalXuCompLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		c := alAt(s, i)
		return (((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57)) || (c == 95))
	}()) {
		return xalXuCompLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// A default-method name: a non-empty lowercase base name outside `__xat_`.
func xalXuMethP(s any) bool {
	return (stringp(s) &&
		(alLen(s) > 0) &&
		alEqual(s, stringDowncase(s)) &&
		(stringFind(s, "/", 0) < 0) &&
		(stringFind(s, "__xat_", 0) < 0))
}

// An owner slot: "" (a top-level impl) or a lowercase module name.
func xalXuOwnerP(s any) bool {
	return (stringp(s) &&
		(alEqual(s, "") || (alEqual(s, stringDowncase(s)) && alTruthy(xalXuModnameP(s)))))
}

// Impl variable slot: proper lists of non-empty lowercase strings with distinct unqualified variable names, each
// constraint a valid trait name.
func xalXuIvarsP(es any, seen XalStrset) bool {
	if (es == nil) {
		return true
	} else if (!pairp(es)) {
		return nil
	} else if (pairp(alHead(es)) &&
		alTruthy(xalXifProperListP(alHead(es))) &&
		alTruthy(xalXuLstrsP(alHead(es))) &&
		(!(alHas(seen, alHead(alHead(es))))) &&
		alTruthy(xalXuMethP(alHead(alHead(es)))) &&
		alTruthy(xalXuTnamesP(alTail(alHead(es))))) {
		return xalXuIvarsP(alTail(es), alPut(seen, alHead(alHead(es)), true))
	} else {
		return nil
	}
}

// A proper list of non-empty lowercase strings.
func xalXuLstrsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) &&
		stringp(alHead(xs)) &&
		(alLen(alHead(xs)) > 0) &&
		alEqual(alHead(xs), stringDowncase(alHead(xs)))) {
		return xalXuLstrsP(alTail(xs))
	} else {
		return nil
	}
}

// One parameterized-impl method template: a proper definition whose header names a template of this impl over
// valid generic parameters (constrained or not), with proper parameters and a body.
func xalXuBdefP(f any, pfx string) bool {
	return (pairp(f) &&
		alTruthy(xalXifProperListP(f)) &&
		(xalListLen(f) >= 4) &&
		symbolp(alHead(f)) &&
		(!(alHead(f) == nil)) &&
		alTruthy(xalT15MemberP(stringDowncase(alStr(alHead(f))), []any{"def", "def-", "defun", "defun-local"})) &&
		alTruthy(func() any {
			hdr := nth(1, f)
			return alAnd(
				pairp(hdr),
				func() any {
					return alAnd(
						xalXifProperListP(hdr),
						func() any {
							return alAnd(
								symbolp(alHead(hdr)),
								func() any {
									return alAnd(
										(!(alHead(hdr) == nil)),
										func() any {
											return alAnd(
												pairp(alTail(hdr)),
												func() any {
													return alAnd(
														func() any {
															nm := stringDowncase(alStr(alHead(hdr)))
															return alAnd(
																(alLen(nm) > alLen(pfx)),
																func() any {
																	return alAnd(
																		stringEqAt(nm, 0, pfx),
																		func() any {
																			return xalXuCompP(alSub(nm, alLen(pfx), alLen(nm)))
																		},
																	)
																},
															)
														}(),
														func() any {
															return xalXuTpsP(alTail(hdr))
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		}()) &&
		alTruthy(xalXifProperListP(nth(2, f))) &&
		alTruthy(xalTgenHasBodyP(alTail(alTail(alTail(f))))))
}

// Generic parameters of a method template header: bare or constrained entries, or a `:where` tail.
func xalXuTpsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && symbolp(alHead(xs)) && alEqual(stringDowncase(alStr(alHead(xs))), ":where")) {
		return xalT15WhereP(alTail(xs))
	} else if (pairp(xs) && alTruthy(xalTgenTpP(alHead(xs)))) {
		return xalXuTpsP(alTail(xs))
	} else {
		return nil
	}
}

// Every template of a group, with distinct names.
func xalXuBdefsP(ds any, pfx string, seen XalStrset) bool {
	if (ds == nil) {
		return true
	} else if (!pairp(ds)) {
		return nil
	} else if (alTruthy(xalXuBdefP(alHead(ds), pfx)) &&
		(!(alHas(seen, stringDowncase(alStr(alHead(nth(1, alHead(ds))))))))) {
		return xalXuBdefsP(
			alTail(ds),
			pfx,
			alPut(seen, stringDowncase(alStr(alHead(nth(1, alHead(ds))))), true),
		)
	} else {
		return nil
	}
}

// A transported group's link list: Wave-T14 entries (`xal-tgen-links-p` per entry, against its own module), and a
// private entry only for a module-qualified function of the owning module.
func xalXuLinksP(ls any, own string) bool {
	if (ls == nil) {
		return true
	} else if (!pairp(ls)) {
		return nil
	} else if (pairp(alHead(ls)) &&
		alTruthy(xalXifProperListP(alHead(ls))) &&
		(xalListLen(alHead(ls)) == 6) &&
		alTruthy(xalTgenNameP(nth(0, alHead(ls)))) &&
		alTruthy(xalTgenLinksP([]any{alHead(ls)}, xalTgenModOf(nth(0, alHead(ls))))) &&
		(alEq(nth(4, alHead(ls)), true) ||
			((alLen(own) > 0) && alEqual(xalTgenModOf(nth(0, alHead(ls))), own)))) {
		return xalXuLinksP(alTail(ls), own)
	} else {
		return nil
	}
}

// A non-empty proper list of type expressions.
func xalXuTargetsP(ts any) bool {
	return (pairp(ts) && alTruthy(xalXifProperListP(ts)) && alTruthy(xalT15TyxP([]any{ts})))
}

// `xal-xif-valid-meta-p` arm for the Wave-T18E heads (mirrors `xa-trxu-valid-meta-p` in the compiler); every
// record must be spelled in the compiler's lowercase.
func xalXuValidP(h string, m string, f any) bool {
	return (alTruthy(stringEqAt(m, 0, alCat("(", alCat(h, " ")))) &&
		alTruthy(xalXuTnameP(nth(1, f))) &&
		alTruthy(func() any {
			if alEqual(h, "__xa_pimpl_meta") {
				return alAnd(
					(xalListLen(f) == 9),
					func() any {
						return alAnd(
							xalXuCompP(nth(2, f)),
							func() any {
								return alAnd(
									xalXuTargetsP(nth(3, f)),
									func() any {
										return alAnd(
											xalXifProperListP(nth(4, f)),
											func() any {
												return alAnd(
													xalXuIvarsP(nth(4, f), map[any]any{}),
													func() any {
														return alAnd(
															xalXuOwnerP(nth(5, f)),
															func() any {
																return alAnd(
																	xalT15IvarsUsedP(xalT15IvarNames(nth(4, f), nil), nth(3, f)),
																	func() any {
																		return alAnd(
																			alEqual(xalXuTargetsComp(nth(3, f), xalT15IvarNames(nth(4, f), nil), nil), nth(2, f)),
																			func() any {
																				return alAnd(
																					pairp(nth(6, f)),
																					func() any {
																						return alAnd(
																							xalXuBdefsP(nth(6, f), xalXuBimplPfx(nth(1, f), nth(2, f)), map[any]any{}),
																							func() any {
																								return alAnd(xalXuLinksP(nth(7, f), nth(5, f)), func() any { return xalTgenFreesP(nth(8, f)) })
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			} else if alEqual(h, "__xa_tdef_meta") {
				return alAnd(
					(xalListLen(f) == 7),
					func() any {
						return alAnd(
							xalXuMethP(nth(2, f)),
							func() any {
								return alAnd(
									xalXuOwnerP(nth(3, f)),
									func() any {
										return alAnd(
											alEqual(nth(3, f), xalTgenModOf(nth(1, f))),
											func() any {
												return alAnd(
													xalTgenDefP(nth(4, f), xalXuTdefName(nth(1, f), nth(2, f))),
													func() any {
														return alAnd(xalXuLinksP(nth(5, f), nth(3, f)), func() any { return xalTgenFreesP(nth(6, f)) })
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			} else if alEqual(h, "__xa_pimpl_none") {
				return alAnd(
					(xalListLen(f) == 4),
					func() any {
						return alAnd(
							xalXuCompP(nth(2, f)),
							func() any {
								return (stringp(nth(3, f)) && (alLen(nth(3, f)) > 0))
							},
						)
					},
				)
			} else if alEqual(h, "__xa_tdef_none") {
				return alAnd(
					(xalListLen(f) == 4),
					func() any {
						return alAnd(
							xalXuMethP(nth(2, f)),
							func() any {
								return (stringp(nth(3, f)) && (alLen(nth(3, f)) > 0))
							},
						)
					},
				)
			} else {
				return nil
			}
		}()))
}

// Parses one metadata text into its form, or nil.
func xalXuParse(m string) any {
	r := tryParseLisp(m)
	if (alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) {
		return alHead(alAt(r, 1))
	} else {
		return nil
	}
}

// The Wave-T14 import shape `(__xa_tgen_meta <name> t <def> <links> <frees>)` of the templates of one Wave-T18E
// record text, prepended to `acc` (refusals carry none), so `xal-tgen-tokens` and `xal-tgen-link-map` see them.
func xalXuTgenForms(m string, acc []any) []any {
	h := xalT15MetaHead(m)
	f := func() any { if (alEqual(h, "__xa_pimpl_meta") || alEqual(h, "__xa_tdef_meta")) { return xalXuParse(m) }; return nil }()
	if (!pairp(f)) {
		return acc
	} else if alEqual(h, "__xa_tdef_meta") {
		return alCons([]any{alSym("__xa_tgen_meta"), "", true, nth(4, f), nth(5, f), nth(6, f)}, acc)
	} else {
		return alCons([]any{alSym("__xa_tgen_meta"), "", true, nil, nth(7, f), nth(8, f)}, acc)
	}
}

// Duplicate key of a Wave-T18E record: one transport (or refusal) per parameterized impl component and per trait
// default method in the manifest.
func xalXuDupKey(m string) any {
	h := xalT15MetaHead(m)
	f := xalXuParse(m)
	if (!(pairp(f) && (xalListLen(f) >= 3) && stringp(nth(1, f)) && stringp(nth(2, f)))) {
		return nil
	} else if (alEqual(h, "__xa_pimpl_meta") || alEqual(h, "__xa_pimpl_none")) {
		return alCons("pimpl", alCat(nth(1, f), alCat(" at ", nth(2, f))))
	} else {
		return alCons("tdef", alCat(nth(1, f), alCat(" method ", nth(2, f))))
	}
}

// Mangled method names of the impl records of one trait in one unit's metadata texts.
func xalXuImplNames(ms XalStrlist, tlow string, acc XalStrset) XalStrset {
	if (ms == nil) {
		return acc
	} else {
		h := xalT15MetaHead(alHead(ms))
		f := func() any { if (alEqual(h, "__xa_impl_meta") || alEqual(h, "__xa_impl_meta2")) { return xalXuParse(alHead(ms)) }; return nil }()
		return xalXuImplNames(
			alTail(ms),
			tlow,
			func() any { if (pairp(f) && (xalListLen(f) >= 4) && alEqual(nth(1, f), tlow)) { return xalXuMangled(nth(3, f), acc) }; return acc }(),
		)
	}
}

// Adds the mangled names of a `(("<m>" "<mangled>") ...)` list.
func xalXuMangled(ps any, acc XalStrset) XalStrset {
	if (!pairp(ps)) {
		return acc
	} else if (pairp(alHead(ps)) && pairp(alTail(alHead(ps))) && stringp(nth(1, alHead(ps)))) {
		return xalXuMangled(alTail(ps), alPut(acc, nth(1, alHead(ps)), true))
	} else {
		return xalXuMangled(alTail(ps), acc)
	}
}

// Tests whether some template of a group is named by an impl record of the same unit.
func xalXuSomeNamedP(ds any, names XalStrset) bool {
	if (!pairp(ds)) {
		return nil
	} else if alHas(names, stringDowncase(alStr(alHead(nth(1, alHead(ds)))))) {
		return true
	} else {
		return xalXuSomeNamedP(alTail(ds), names)
	}
}

// One overlap target `(vec trait patterns display unit-index)` of a parameterized-impl transport record: its
// targets with every declared variable as a pattern variable and every other position a constructor pattern or
// a concrete key, the shape `xal-t15-overlap-p` compares.
func xalXuTarget(f any, idx int64) any {
	return []any{
		nth(1, f),
		xalXuPats(nth(3, f), xalT15IvarNames(nth(4, f), nil), nil),
		xalT15PatsShow(nth(3, f), nil),
		idx,
	}
}

// Pattern form of a target list.
func xalXuPats(ts any, ivs XalStrlist, acc []any) []any {
	if (!pairp(ts)) {
		return reverse(acc)
	} else {
		t0 := alHead(ts)
		return xalXuPats(
			alTail(ts),
			ivs,
			alCons(func() any {
				if (symbolp(t0) && (!(t0 == nil)) && alTruthy(xalT15MemberP(stringDowncase(alStr(t0)), ivs))) {
					return t0
				} else if (pairp(t0) && symbolp(alHead(t0))) {
					return t0
				} else if symbolp(t0) {
					return stringDowncase(alStr(t0))
				} else {
					return formatSexp(t0)
				}
			}(), acc),
		)
	}
}

// Checks every Wave-T18E record of one unit against what that unit itself publishes, so no unit can speak for
// another unit's trait, impl or module. A parameterized-impl transport must name only method templates of its
// trait (`xal-xu-tmpl-names-ok-p`), at least one of them listed by an impl record of the same unit, with an owner
// module the unit defines; a parameterized-impl refusal must match an impl record of the unit; a default-method
// record or refusal must come from the unit that publishes the trait, for a method the trait declares (and, for a
// `meta2` trait, lists as defaulted). Returns `(error . targets)` with the transport targets added.
func xalXuUnit(ms XalStrlist, all XalStrlist, idx int64, prev []any, paths XalStrlist, tm map[string]any, mods XalStrset, sn XalStrset) any {
	if (ms == nil) {
		return alCons(nil, prev)
	} else {
		h := xalT15MetaHead(alHead(ms))
		f := func() any { if (alTruthy(xalXuHeadP(h)) || alEqual(h, "__xa_tgen_meta")) { return xalXuParse(alHead(ms)) }; return nil }()
		e := func() any {
			if (!pairp(f)) {
				return nil
			} else if alEqual(h, "__xa_tgen_meta") {
				return xalXuTgenErr(f, mods, sn)
			} else {
				return xalXuOwnErr(h, f, all, idx, tm, mods, sn)
			}
		}()
		if (!pairp(f)) {
			return xalXuUnit(alTail(ms), all, idx, prev, paths, tm, mods, sn)
		} else if alTruthy(e) {
			return alCons(alCat("Link error: ", alCat(h, alCat(" record of ", alCat(nth(1, f), alCat(" in ", alCat(nth(idx, paths), alCat(": ", e))))))), prev)
		} else if (!(alEqual(h, "__xa_pimpl_meta"))) {
			return xalXuUnit(alTail(ms), all, idx, prev, paths, tm, mods, sn)
		} else {
			tg := xalXuTarget(f, idx)
			oe := xalT15OverlapOne(tg, prev, paths)
			if alTruthy(oe) {
				return alCons(oe, prev)
			} else {
				return xalXuUnit(alTail(ms), all, idx, alCons(tg, prev), paths, tm, mods, sn)
			}
		}
	}
}

// Ownership error of the link list of a template record published by one unit, or nil. Every function a template
// of a unit calls is a function of that unit, so an entry claiming a public function must name one of the unit's
// `S` signatures, and a private entry must name a function of the record's home module `home`, which the unit
// must define: a forged entry can name no other unit's function, public flag or not.
func xalXuLinksErr(ls any, home string, mods XalStrset, sn XalStrset) any {
	if (!pairp(ls)) {
		return nil
	} else if alEq(nth(4, alHead(ls)), true) {
		if alHas(sn, nth(0, alHead(ls))) {
			return xalXuLinksErr(alTail(ls), home, mods, sn)
		} else {
			return alCat("link entry ", alCat(nth(0, alHead(ls)), " is not a public function of that unit"))
		}
	} else if ((alLen(home) > 0) && alHas(mods, home) && alEqual(xalTgenModOf(nth(0, alHead(ls))), home)) {
		return xalXuLinksErr(alTail(ls), home, mods, sn)
	} else {
		return alCat("link entry ", alCat(nth(0, alHead(ls)), " is not a function of a module that unit defines"))
	}
}

// Ownership error of a Wave-T14 `__xa_tgen_meta` record: a module-qualified template must belong to a module its
// unit defines, and its link list obeys `xal-xu-links-err`.
func xalXuTgenErr(f any, mods XalStrset, sn XalStrset) any {
	home := xalTgenModOf(nth(1, f))
	if ((alLen(home) > 0) && (!(alHas(mods, home)))) {
		return "its module is not defined by that unit"
	} else {
		return xalXuLinksErr(nth(4, f), home, mods, sn)
	}
}

// Lowercase names of a unit's `S` signatures.
func xalXuSigNames(sigs XalVeclist, acc XalStrset) XalStrset {
	if (sigs == nil) {
		return acc
	} else {
		return xalXuSigNames(alTail(sigs), alPut(acc, stringDowncase(alAt(alHead(sigs), 0)), true))
	}
}

// Ownership error of one parsed Wave-T18E record of unit `idx`, or nil.
func xalXuOwnErr(h string, f any, all XalStrlist, idx int64, tm map[string]any, mods XalStrset, sn XalStrset) any {
	tr := tm[nth(1, f)]
	if alEqual(h, "__xa_pimpl_meta") {
		if (!(alEqual(nth(5, f), "") || alHas(mods, nth(5, f)))) {
			return "its owner module is not defined by that unit"
		} else if alTruthy(xalXuLinksErr(nth(7, f), nth(5, f), mods, sn)) {
			return xalXuLinksErr(nth(7, f), nth(5, f), mods, sn)
		} else if (tr == nil) {
			return "no unit publishes the trait"
		} else if (!(alTruthy(xalXuTmplNamesOkP(nth(6, f), xalXuBimplPfx(nth(1, f), nth(2, f)), alAt(tr, 1))))) {
			return "a template is not a method of the trait at that impl"
		} else if (!(alTruthy(xalXuSomeNamedP(nth(6, f), xalXuImplNames(all, nth(1, f), map[any]any{}))))) {
			return "it matches no impl record of that unit"
		} else {
			return nil
		}
	} else if alEqual(h, "__xa_pimpl_none") {
		if alTruthy(xalXuPfxNamedP(
			mapKeys(xalXuImplNames(all, nth(1, f), map[any]any{})),
			xalXuBimplPfx(nth(1, f), nth(2, f)),
		)) {
			return nil
		} else {
			return "it matches no impl record of that unit"
		}
	} else if ((tr == nil) || (!(alAt(tr, 0) == idx))) {
		return "that unit does not publish the trait"
	} else if (!(alTruthy(xalT15MemberP(nth(2, f), alAt(tr, 1))))) {
		return "the trait declares no such method"
	} else if (alEqual(h, "__xa_tdef_meta") &&
		(!(alEq(alAt(tr, 2), alSym("any")))) &&
		(!(alTruthy(xalT15MemberP(nth(2, f), alAt(tr, 2)))))) {
		return "the trait declares no default for that method"
	} else if alEqual(h, "__xa_tdef_meta") {
		return xalXuLinksErr(nth(5, f), nth(3, f), mods, sn)
	} else {
		return nil
	}
}

// Tests whether every template of a group is named `<prefix><method>` for a method of the trait.
func xalXuTmplNamesOkP(ds any, pfx string, ms XalStrlist) bool {
	if (!pairp(ds)) {
		return true
	} else if alTruthy(func() any {
		nm := stringDowncase(alStr(alHead(nth(1, alHead(ds)))))
		return alAnd(
			stringEqAt(nm, 0, pfx),
			func() any {
				return xalXuZencMemberP(alSub(nm, alLen(pfx), alLen(nm)), ms)
			},
		)
	}()) {
		return xalXuTmplNamesOkP(alTail(ds), pfx, ms)
	} else {
		return nil
	}
}

// Tests whether a mangled method component is the z-encoding of a method base name of a list.
func xalXuZencMemberP(c string, ms XalStrlist) bool {
	if (ms == nil) {
		return nil
	} else if alEqual(xalXuZenc(alHead(ms)), c) {
		return true
	} else {
		return xalXuZencMemberP(c, alTail(ms))
	}
}

// Tests whether some name of a list starts with `pfx`.
func xalXuPfxNamedP(ns XalStrlist, pfx string) bool {
	if (ns == nil) {
		return nil
	} else if alTruthy(stringEqAt(alHead(ns), 0, pfx)) {
		return true
	} else {
		return xalXuPfxNamedP(alTail(ns), pfx)
	}
}

// Every trait record of the manifest, `trait -> (vec unit-index method-base-names defaulted-base-names-or-any)`:
// a `meta2` record lists its defaulted methods, an old-shape record does not (`any`).
func xalXuTraitMap(i int64, n int64, imap XalIdxvecmap, acc map[string]any) map[string]any {
	if (i >= n) {
		return acc
	} else {
		return xalXuTraitMap(alWrap((i + 1)), n, imap, xalXuUnitTraits(alAt(alGet(imap, i), 1), i, acc))
	}
}

// Adds one unit's trait records to a trait map.
func xalXuUnitTraits(ms XalStrlist, idx int64, acc map[string]any) map[string]any {
	if (ms == nil) {
		return acc
	} else {
		h := xalT15MetaHead(alHead(ms))
		f := func() any { if (alEqual(h, "__xa_trait_meta") || alEqual(h, "__xa_trait_meta2")) { return xalXuParse(alHead(ms)) }; return nil }()
		return xalXuUnitTraits(
			alTail(ms),
			idx,
			func() any {
				if (pairp(f) && (xalListLen(f) >= 5) && stringp(nth(1, f))) {
					return alPut(acc, nth(1, f), []any{
						idx,
						xalXuMethBases(nth(4, f), nil),
						func() any { if alEqual(h, "__xa_trait_meta2") { return xalXuStrBases(nth(7, f), nil) }; return alSym("any") }(),
					})
				} else {
					return acc
				}
			}(),
		)
	}
}

// Lowercase base names of the method tuples of a trait record.
func xalXuMethBases(ms any, acc XalStrlist) XalStrlist {
	if (!pairp(ms)) {
		return acc
	} else if (pairp(alHead(ms)) && stringp(alHead(alHead(ms)))) {
		return xalXuMethBases(alTail(ms), alCons(stringDowncase(xalXuBase(alHead(alHead(ms)))), acc))
	} else {
		return xalXuMethBases(alTail(ms), acc)
	}
}

// Lowercase base names of a list of strings.
func xalXuStrBases(xs any, acc XalStrlist) XalStrlist {
	if (!pairp(xs)) {
		return acc
	} else if stringp(alHead(xs)) {
		return xalXuStrBases(alTail(xs), alCons(stringDowncase(xalXuBase(alHead(xs))), acc))
	} else {
		return xalXuStrBases(alTail(xs), acc)
	}
}

// Names of the modules a unit defines (its `__xa_mod_meta` records).
func xalXuUnitMods(ms XalStrlist, acc XalStrset) XalStrset {
	if (ms == nil) {
		return acc
	} else {
		f := func() any { if alEqual(xalT15MetaHead(alHead(ms)), "__xa_mod_meta") { return xalXuParse(alHead(ms)) }; return nil }()
		return xalXuUnitMods(
			alTail(ms),
			func() any { if (pairp(f) && stringp(nth(1, f))) { return alPut(acc, stringDowncase(nth(1, f)), true) }; return acc }(),
		)
	}
}

// Collects the impl targets every unit publishes (`xal-t15-impl-target`) into one list.
func xalXuAllTargets(i int64, n int64, imap XalIdxvecmap, acc []any) []any {
	if (i >= n) {
		return acc
	} else {
		return xalXuAllTargets(alWrap((i + 1)), n, imap, xalXuUnitTargets(alAt(alGet(imap, i), 1), i, acc))
	}
}

// Adds one unit's impl targets.
func xalXuUnitTargets(ms XalStrlist, idx int64, acc []any) []any {
	if (ms == nil) {
		return acc
	} else {
		tg := xalT15ImplTarget(alHead(ms), idx)
		return xalXuUnitTargets(
			alTail(ms),
			idx,
			func() any { if (tg == nil) { return acc }; return alCons(tg, acc) }(),
		)
	}
}

// Manifest-wide Wave-T18E check, run after the Wave-T15 overlap pass: every Wave-T18E record is owned by the unit
// that publishes it (`xal-xu-own-err`), and every transport's targets overlap no impl target (concrete or pattern,
// transport targets included) of another unit. Returns an error string or nil.
func xalXuCheck(i int64, n int64, imap XalIdxvecmap, paths XalStrlist, prev []any, tm map[string]any) any {
	if (i >= n) {
		return nil
	} else {
		ms := alAt(alGet(imap, i), 1)
		r := xalXuUnit(
			ms,
			ms,
			i,
			prev,
			paths,
			tm,
			xalXuUnitMods(ms, map[any]any{}),
			xalXuSigNames(
				func() any { if (alLen(alGet(imap, i)) > 2) { return alAt(alGet(imap, i), 2) }; return nil }(),
				map[any]any{},
			),
		)
		if alTruthy(alHead(r)) {
			return alHead(r)
		} else {
			return xalXuCheck(alWrap((i + 1)), n, imap, paths, alTail(r), tm)
		}
	}
}

// Wave-T15 overlap pass followed by the Wave-T18E check (`xal-xif-dup-check`).
func xalXuCoherence(n int64, imap XalIdxvecmap, paths XalStrlist) any {
	e := xalT15OverlapCheck(0, n, imap, paths, nil)
	if alTruthy(e) {
		return e
	} else {
		return xalXuCheck(
			0,
			n,
			imap,
			paths,
			xalXuAllTargets(0, n, imap, nil),
			xalXuTraitMap(0, n, imap, map[any]any{}),
		)
	}
}

// Wave-T18E linker checks: well-formed transport and refusal records accepted and forged ones rejected (slot counts,
// components, template names of another impl or trait, private links outside the owning module, a mismatched owner,
// duplicate variables, a capitalized head); the import shape handing link lists to callers; one transport per key;
// a transport naming no impl record of its unit or overlapping another unit's impl rejected; and COMDAT folding of
// transported instances (equal identities fold, a differing member identity fails the link).
func xalRunSelfTestXu() *string {
	def1 := "(defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a)) (y (list a))) -> i64 (m/count x 0))"
	stub := "(defun (m/count a) ((xs (list a)) (n i64)) -> i64 nil)"
	lk := alCat("((\"m/count\" 2 0 0 nil ", stub, "))")
	pm := alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " (\"null\"))")
	tdef := "(defun (__xat_tdef_mz2ford_gt (a m/ord)) ((x a) (y a)) -> bool (> (m/cmp x y) 0))"
	td := alCat("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" ", tdef, " () (\">\"))")
	ok := []any{
		pm,
		td,
		"(__xa_pimpl_none \"m/ord\" \"list\" \"it calls hid\")",
		"(__xa_tdef_none \"m/ord\" \"gt\" \"it calls hid\")",
	}
	bad := []any{
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, ")"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"LIST\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"vec\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/eq\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"q\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\") (\"a\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" () ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" () ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, " ", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" ((defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a))) -> i64)) ", lk, " ())"),
		alCat("(__XA_PIMPL_META \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_tdef_meta \"m/ord\" \"lt\" \"m\" ", tdef, " () ())"),
		alCat("(__xa_tdef_meta \"m/ord\" \"gt\" \"\" ", tdef, " () ())"),
		alCat("(__xa_tdef_meta \"m/ord\" \"m/gt\" \"m\" ", tdef, " () ())"),
		"(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" (defun (__xat_tdef_mz2ford_gt a) ((x a)) -> bool t) () ())",
		alCat("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" ", tdef, " ((\"q/count\" 2 0 0 nil (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"not a trait\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\") (\"b\")) \"m\" (", def1, ") ", lk, " ())"),
		alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m..x\" (", def1, ") ", lk, " ())"),
		"(__xa_pimpl_none \"m/ord\" \"list\" \"\")",
		"(__xa_tdef_none \"m/ord\" \"gt\")",
	}
	fs := xalTgenForms([]any{pm, td}, nil)
	im := "(__xa_impl_meta \"m/ord\" \"list\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))"
	tr := "(__xa_trait_meta \"m/ord\" \"m/ord\" \"a\" ((\"m/cmp\" ((\"x\" a) (\"y\" a)) i64 nil) (\"m/gt\" ((\"x\" a) (\"y\" a)) bool nil)))"
	md := "(__xa_mod_meta \"m\" (\"ord\" \"cmp\" \"gt\") nil nil nil)"
	sq := "(__xa_trait_meta2 \"m/seq\" \"Seq\" (\"c\") ((\"seq-len\" ((\"xs\" c)) i64 nil nil) (\"seq-empty\" ((\"xs\" c)) bool nil nil)) () () (\"seq-empty\"))"
	tdl := "(__xa_tdef_meta \"m/seq\" \"seq-len\" \"m\" (defun (__xat_tdef_mz2fseq_seqz2dlen (c m/seq)) ((xs c)) -> i64 0) () ())"
	rogue := alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, " (defun (__xat_bimpl_mz2ford_list_rogue (a m/ord)) ((x (list a))) -> i64 0)) ", lk, " ())")
	u0 := []any{tr, md, im, pm, td}
	pubq := alCat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ((\"q/count\" 2 0 0 t (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())")
	tg := "(__xa_tgen_meta \"q/sort\" t (defun (q/sort (a m/ord)) ((xs (list a))) -> (list a) xs) () ())"
	imv := "(__xa_impl_meta \"m/ord\" \"vec\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))"
	paths := []any{"a.xao", "b.xao"}
	inst := "xfn:__xat_impl_mz2ford_list_p_cmp"
	gid := alPut(map[any]any{}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 41)
	o1 := xalStDupObj("o11111111_", []any{inst}, gid)
	o2 := xalStDupObj("o22222222_", []any{inst}, gid)
	o3 := xalStDupObj(
		"o33333333_",
		[]any{inst},
		alPut(map[any]any{}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 42),
	)
	if (!(alEqual(xalXuZenc("m/ord"), "mz2ford") && alEqual(xalXuZenc("zed"), "zzed"))) {
		return "Self-test failed: Wave-T18E z-encoding differs from the compiler's naming contract"
	} else if (!(alTruthy(xalXifValidMetaP(nth(0, ok))) &&
		alTruthy(xalXifValidMetaP(nth(1, ok))) &&
		alTruthy(xalXifValidMetaP(nth(2, ok))) &&
		alTruthy(xalXifValidMetaP(nth(3, ok))))) {
		return "Self-test failed: XIF1 rejected a well-formed Wave-T18E transport or refusal record"
	} else if alTruthy(xalStAnyValidMetaP(bad)) {
		return alCat("Self-test failed: XIF1 accepted a malformed or forged Wave-T18E record ", xalXuFirstValid(bad))
	} else if (!((xalListLen(fs) == 2) &&
		alHas(xalTgenLinkMap(fs, map[any]any{}), "m/count") &&
		alHas(xalTgenTokens(fs, map[any]any{}, map[any]any{}), ">") &&
		alHas(xalTgenTokens(fs, map[any]any{}, map[any]any{}), "null"))) {
		return "Self-test failed: Wave-T18E link and free lists do not reach the caller's externs and references"
	} else if (!(alEqual(xalXifMetaDupKey(pm), alCons("pimpl", "m/ord at list")))) {
		return "Self-test failed: Wave-T18E duplicate key"
	} else if (!(xalXuCoherence(1, alPut(map[any]any{}, 0, []any{nil, u0}), paths) == nil)) {
		return alCat("Self-test failed: records owned by their unit were rejected: ", alStr(xalXuCoherence(1, alPut(map[any]any{}, 0, []any{nil, u0}), paths)))
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(1, alPut(map[any]any{}, 0, []any{nil, []any{tr, md, pm}}), paths),
		"matches no impl record",
	)))) {
		return "Self-test failed: a transport without an impl record of its unit was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(
			2,
			alPut(alPut(map[any]any{}, 0, []any{nil, []any{tr, md, imv, pm}}), 1, []any{nil, []any{im}}),
			paths,
		),
		"overlapping impls of trait m/ord",
	)))) {
		return "Self-test failed: a transport overlapping another unit's impl was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(
			2,
			alPut(alPut(map[any]any{}, 0, []any{nil, []any{tr, md}}), 1, []any{nil, []any{im, pm}}),
			paths,
		),
		"owner module is not defined by that unit",
	)))) {
		return "Self-test failed: a transport naming another unit's module as its owner was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(
			2,
			alPut(alPut(map[any]any{}, 0, []any{nil, []any{tr, md}}), 1, []any{nil, []any{td}}),
			paths,
		),
		"does not publish the trait",
	)))) {
		return "Self-test failed: a default-method record published by a unit that does not own the trait was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(
			2,
			alPut(alPut(map[any]any{}, 0, []any{nil, []any{tr, md}}), 1, []any{nil, []any{nth(3, ok)}}),
			paths,
		),
		"does not publish the trait",
	)))) {
		return "Self-test failed: a default-method refusal published by a unit that does not own the trait was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(
			2,
			alPut(alPut(map[any]any{}, 0, []any{nil, []any{tr, md, im}}), 1, []any{nil, []any{nth(2, ok)}}),
			paths,
		),
		"matches no impl record",
	)))) {
		return "Self-test failed: a parameterized-impl refusal published by a unit without that impl was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(1, alPut(map[any]any{}, 0, []any{nil, []any{sq, md, tdl}}), paths),
		"declares no default",
	)))) {
		return "Self-test failed: a default-method record for a method without a default was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(1, alPut(map[any]any{}, 0, []any{nil, []any{tr, md, im, rogue}}), paths),
		"not a method of the trait",
	)))) {
		return "Self-test failed: a transport smuggling a template that is no method of the trait was accepted"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(1, alPut(map[any]any{}, 0, []any{nil, []any{tr, md, im, pubq}}), paths),
		"q/count is not a public function",
	)))) {
		return "Self-test failed: a transport link entry claiming another unit's function public was accepted"
	} else if (!(xalXuCoherence(
		1,
		alPut(map[any]any{}, 0, []any{nil, []any{tr, md, im, pubq}, []any{[]any{"q/count", 2, ""}}}),
		paths,
	) == nil)) {
		return "Self-test failed: a transport link entry naming a public function of its unit was rejected"
	} else if (!(alTruthy(xalStHasP(
		xalXuCoherence(1, alPut(map[any]any{}, 0, []any{nil, []any{md, tg}}), paths),
		"its module is not defined by that unit",
	)))) {
		return "Self-test failed: a template record of a module its unit does not define was accepted"
	} else if (!(xalCheckDupSyms([]any{alCons(0, o1), alCons(1, o2)}) == nil)) {
		return "Self-test failed: equal transported impl instances in two units were not folded"
	} else if (!(alTruthy(xalStHasP(xalCheckDupSyms([]any{alCons(0, o1), alCons(1, o3)}), "differs between")))) {
		return "Self-test failed: transported impl instances with different identities were folded"
	} else {
		return nil
	}
}

// First metadata text of a list that `xal-xif-valid-meta-p` accepts, or "" (self-test diagnostics).
func xalXuFirstValid(ms XalStrlist) string {
	if (ms == nil) {
		return ""
	} else if alTruthy(xalXifValidMetaP(alHead(ms))) {
		return alHead(ms)
	} else {
		return xalXuFirstValid(alTail(ms))
	}
}

