// [Alien pure view (go) | 51 fns, 0 structs | 1 effectful]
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

// Unforgeable marker function tagging the base type of a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
func xaeT21aNtbaseTag() any {
	return nil
}

// True when `x` is a carrier base wrapper `(<xae-t21a-ntbase-tag> Base)`.
func xaeT21aNtbaseP(x any) bool {
	return (pairp(x) &&
		alEq(alHead(x), xaeT21aNtbaseTag) &&
		pairp(alTail(x)) &&
		(alTail(alTail(x)) == nil))
}

// True when a struct field-spec list `r2` is a single newtype carrier field `((field (<tag> Base)))`.
func xaeT21aCarrierR2P(r2 any) bool {
	return (pairp(r2) &&
		(alTail(r2) == nil) &&
		alTruthy(func() any {
			f0 := alHead(r2)
			return alAnd(
				pairp(f0),
				func() any {
					return alAnd(
						symbolp(alHead(f0)),
						func() any {
							return alAnd(
								(!(alHead(f0) == nil)),
								func() any {
									return alAnd(
										pairp(alTail(f0)),
										func() any {
											return alAnd((alTail(alTail(f0)) == nil), func() any { return xaeT21aNtbaseP(alHead(alTail(f0))) })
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

// True when `args` of a `(struct ...)` form is a desugared newtype carrier `(Hdr (field (<tag> Base)))`.
func xaeT21aCarrierArgsP(args any) bool {
	return (pairp(args) && alTruthy(xaeT21aCarrierR2P(alTail(args))))
}

// True when top-level form `f` is a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
func xaeT21aCarrierP(f any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		(!(alHead(f) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(f))), "struct") &&
		alTruthy(xaeT21aCarrierArgsP(alTail(f))))
}

// Unwrap a carrier field list `((field (<tag> Base)))` to `((field Base))` for generic struct field readers.
func xaeT21aUnwrapCarrierR2(r2 any) any {
	f0 := alHead(r2)
	return []any{[]any{alHead(f0), alHead(alTail(alHead(alTail(f0))))}}
}

// Record newtype base metadata into `smap` during type prescanning when `f` is a desugared newtype carrier.
func xaeT21aPrescanCarrier(f any, nm string, tps any, smap any) any {
	if (!alTruthy(xaeT21aCarrierP(f))) {
		return smap
	} else {
		f0 := nth(2, f)
		field := alHead(f0)
		base := alHead(alTail(alHead(alTail(f0))))
		prev := alMapGetOr(smap, alSym("__nt_names"), nil)
		return alPut(alPut(smap, alSym(alCat("__nt_base:", nm)), []any{tps, base, field}), alSym("__nt_names"), alCons(nm, prev))
	}
}

// Rejects non-symbols, booleans, keywords, `!`-prefixed names, reader forms, and internal prefixes.
// local
func xaeT21aValidSymP(s any) bool {
	if ((symbolp(s) == nil) || (s == nil) || alEq(s, true)) {
		return nil
	} else {
		low := stringDowncase(alStr(s))
		n := alLen(low)
		if (n == 0) {
			return nil
		} else if (alEqual(low, "nil") || alEqual(low, "t")) {
			return nil
		} else if ((alAt(low, 0) == 58) || (alAt(low, 0) == 33)) {
			return nil
		} else if (alEqual(low, "&rest") ||
			alEqual(low, "quote") ||
			alEqual(low, "quasiquote") ||
			alEqual(low, "unquote") ||
			alEqual(low, "unquote-splicing")) {
			return nil
		} else if (alTruthy(xaeStrPfxP(low, "__xa_")) ||
			alTruthy(xaeStrPfxP(low, "__xam_")) ||
			alTruthy(xaeStrPfxP(low, "xa-std-"))) {
			return nil
		} else {
			return true
		}
	}
}

// Restricts `xae-t21a-valid-sym-p` to unqualified local binder names (no `/`).
// local
func xaeT21aValidBinderP(s any) bool {
	return (alTruthy(xaeT21aValidSymP(s)) && (stringFind(alStr(s), "/", 0) < 0))
}

// Legal user type or type-parameter identifier: excludes builtins, `_`, and declaration keywords.
// local
func xaeT21aValidTypeIdentP(s any) bool {
	return (alTruthy(xaeT21aValidBinderP(s)) &&
		alTruthy(func() any {
			low := stringDowncase(alStr(s))
			return ((stringFind(low, "|", 0) >= 0) ||
				(stringFind(
					"|any|t|nil|_|?|or|tuple|future|i64|int|num|number|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|strbuf|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|defstruct|data|type|newtype|trait|impl|record|dyn|pack-dyn|module|import|export|",
					alCat("|", low, "|"),
					0,
				) < 0))
		}()))
}

// Legal `!e` effect parameter in a newtype header (excludes capabilities, `!pure`, `!unique`, and FBIP bases).
// local
func xaeT21aValidEffParamP(s any) bool {
	return (symbolp(s) &&
		(!(s == nil)) &&
		(!(alEq(s, true))) &&
		alTruthy(func() any {
			low := stringDowncase(alStr(s))
			n := alLen(low)
			return alAnd(
				(n > 1),
				func() any {
					return alAnd(
						(alAt(low, 0) == 33),
						func() any {
							return alAnd(
								(stringFind(low, "/", 0) < 0),
								func() any {
									return func() any {
										tail := alSub(low, 1, n)
										return alAnd(
											(!(alEqual(tail, "pure"))),
											func() any {
												return alAnd(
													(!(alEqual(tail, "unique"))),
													func() any {
														return alAnd(
															(!alTruthy(xaeCapNameValidP(tail))),
															func() any {
																return alAnd(
																	(!alTruthy(xaeTypeFbipBaseP(tail))),
																	func() any {
																		return alAnd(
																			(!(alEqual(tail, "record"))),
																			func() any {
																				return alAnd((!(alEqual(tail, "strbuf"))), func() any { return xaeT21aValidBinderP(alSym(tail)) })
																			},
																		)
																	},
																)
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
		}()))
}

// Legal base-type symbol: plain or qualified non-reserved symbols, or `!`-prefixed valid symbols (rejecting `!nil`, `!123`).
// local
func xaeT21aValidTypeSymP(s any) bool {
	return (symbolp(s) &&
		(!(s == nil)) &&
		(!(alEq(s, true))) &&
		alTruthy(func() any {
			low := stringDowncase(alStr(s))
			n := alLen(low)
			return alAnd(
				(n > 0),
				func() any {
					return alAnd(
						(!(alEqual(low, "_"))),
						func() any {
							return alAnd(
								(!(alAt(low, 0) == 47)),
								func() any {
									return alAnd(
										(!(alAt(low, alWrap((n - 1))) == 47)),
										func() any {
											return func() any {
												if (alAt(low, 0) == 33) {
													return alAnd(
														(n > 1),
														func() any {
															return func() any {
																base := alSub(low, 1, n)
																p := tryParseLisp(base)
																return alAnd(
																	(!(alEqual(base, "_"))),
																	func() any {
																		return alAnd(
																			(!(alAt(base, 0) == 47)),
																			func() any {
																				return alAnd(
																					alEq(alAt(p, 0), alSym("ok")),
																					func() any {
																						return alAnd(
																							alEqual(alAt(p, 1), []any{alSym(base)}),
																							func() any {
																								return xaeT21aValidSymP(alSym(base))
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															}()
														},
													)
												} else {
													return xaeT21aValidSymP(s)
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
		}()))
}

// Validates newtype header parameters and rejects duplicates (case-insensitively, including the type name).
// local
func xaeT21aCheckTparams(ps any, seen any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		tp := alHead(ps)
		ok := alOr(xaeT21aValidTypeIdentP(tp), func() any { return xaeT21aValidEffParamP(tp) })
		low := func() any { if alTruthy(ok) { return stringDowncase(alStr(tp)) }; return xaeRaise(alCat("newtype: invalid type parameter ", xaeFormatSexp(tp))) }()
		if alHas(seen, low) {
			return xaeRaise(alCat("newtype: duplicate type parameter ", xaeFormatSexp(tp)))
		} else {
			return xaeT21aCheckTparams(alTail(ps), alPut(seen, low, true), alCons(low, acc))
		}
	}
}

// Validates a newtype header (`Name` or `(Name tp1 ...)`), returning the list of lowercased parameter names.
// local
func xaeT21aCheckHdr(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil))) {
		if alTruthy(xaeT21aValidTypeIdentP(hdr)) {
			return nil
		} else {
			return xaeRaise(alCat("newtype: invalid type name ", xaeFormatSexp(hdr)))
		}
	} else if (pairp(hdr) && alTruthy(xaeProperListP(hdr)) && alTruthy(xaeT21aValidTypeIdentP(alHead(hdr)))) {
		if pairp(alTail(hdr)) {
			return xaeT21aCheckTparams(
				alTail(hdr),
				alPut(map[any]any{}, stringDowncase(alStr(alHead(hdr))), true),
				nil,
			)
		} else {
			return xaeRaise(alCat("newtype: generic type header expects at least 1 type parameter ", xaeFormatSexp(hdr)))
		}
	} else {
		return xaeRaise(alCat("newtype: invalid type header ", xaeFormatSexp(hdr)))
	}
}

// Raises message 17 if any symbol inside a vector length expression names a header type parameter in `tpset`.
// local
func xaeT21aChkLenExpr(e any, tpset any) bool {
	if (symbolp(e) && (!(e == nil))) {
		low := stringDowncase(alStr(e))
		if alHas(tpset, low) {
			return xaeRaise(alCat("newtype: length parameter ", low, " is not supported in a newtype header"))
		} else {
			return true
		}
	} else if pairp(e) {
		xaeT21aChkLenExpr(alHead(e), tpset)
		return xaeT21aChkLenExpr(alTail(e), tpset)
	} else {
		return true
	}
}

// Recursively scans a newtype base type for any header type parameter used as a vector length index (message 17).
// local
func xaeT21aChkNoLenParam(ty any, tpset any) bool {
	if (!(pairp(ty) && alTruthy(xaeProperListP(ty)) && symbolp(alHead(ty)) && (!(alHead(ty) == nil)))) {
		return true
	} else {
		hs := xaeUnbangTypeStr(alHead(ty))
		args := alTail(ty)
		n := xaeProperListLenLoop(args, 0)
		if ((alEqual(hs, "vec") || alEqual(hs, "vector")) && (n == 2)) {
			xaeT21aChkNoLenParam(alHead(args), tpset)
			return xaeT21aChkLenExpr(alHead(alTail(args)), tpset)
		} else if (alTruthy(xaeTypedVecHeadP(hs)) && (n == 1)) {
			return xaeT21aChkLenExpr(alHead(args), tpset)
		} else {
			return xaeT21aChkNoLenList(args, tpset)
		}
	}
}

// Helper walking child type expressions for `xae-t21a-chk-no-len-param`.
// local
func xaeT21aChkNoLenList(xs any, tpset any) bool {
	if (!pairp(xs)) {
		return true
	} else {
		xaeT21aChkNoLenParam(alHead(xs), tpset)
		return xaeT21aChkNoLenList(alTail(xs), tpset)
	}
}

// Validates a `(newtype Hdr Base [field])` form (messages 1-8 and 17) and emits `(struct Hdr (field (<tag> Base)))`.
// local
func xaeT21aDesugarOne(f any) any {
	if ((!alTruthy(xaeProperListP(f))) || (!pairp(alTail(f))) || (!pairp(alTail(alTail(f))))) {
		return xaeRaise("newtype: expected (newtype Name BaseType [field-name])")
	} else {
		hdr := alHead(alTail(f))
		base := nth(2, f)
		rest := alTail(alTail(alTail(f)))
		tps := xaeT21aCheckHdr(hdr)
		_bt := func() any {
			if (alTruthy(xaeT21aValidTypeSymP(base)) ||
				(pairp(base) &&
					alTruthy(xaeProperListP(base)) &&
					alTruthy(xaeT21aValidTypeSymP(alHead(base))) &&
					pairp(alTail(base)))) {
				return true
			} else {
				return xaeRaise(alCat("newtype: invalid base type ", xaeFormatSexp(base)))
			}
		}()
		field := func() any {
			if (rest == nil) {
				return alSym("val")
			} else if (pairp(rest) && (alTail(rest) == nil)) {
				fn := alHead(rest)
				if (alTruthy(xaeT21aValidBinderP(fn)) &&
					(!(alEqual(alStr(fn), "_"))) &&
					(!(alEqual(stringDowncase(alStr(fn)), "p")))) {
					return fn
				} else {
					return xaeRaise(alCat("newtype: invalid field name ", xaeFormatSexp(fn)))
				}
			} else {
				return xaeRaise("newtype: expected (newtype Name BaseType [field-name])")
			}
		}()
		_nl := func() any { if (tps == nil) { return true }; return xaeT21aChkNoLenParam(base, xaeTparamSet(tps, map[any]any{})) }()
		return []any{alSym("struct"), hdr, []any{field, []any{xaeT21aNtbaseTag, base}}}
	}
}

// True when `hd` names `newtype`, `macros/newtype`, or `<alias>/newtype` for an active `macros` alias in `maliases`.
// local
func xaeT21aNewtypeHeadP(hd any, maliases any) bool {
	return (symbolp(hd) &&
		(!(hd == nil)) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(hd))
			return (alEqual(s, "newtype") ||
				((alLen(s) > 8) &&
					alEqual(alSub(s, alWrap((alLen(s) - 8)), alLen(s)), "/newtype") &&
					alHas(maliases, alSub(s, 0, alWrap((alLen(s) - 8))))))
		}()))
}

// True when `forms` defines an explicit `(module macros ...)` declaration.
// local
func xaeT21aHasMacrosModP(forms any) bool {
	if (!pairp(forms)) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(!(alHead(f) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f))) &&
			(!(alHead(alTail(f)) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(alTail(f)))), "macros")) {
			return true
		} else {
			return xaeT21aHasMacrosModP(alTail(forms))
		}
	}
}

// Extract the `:as` alias from an `(import macros ...)` form, returning `(is-macros-import . alias-or-nil)`.
// local
func xaeT21aParseMacrosImport(f any) any {
	if (pairp(f) &&
		symbolp(alHead(f)) &&
		(!(alHead(f) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(f))), "import") &&
		pairp(alTail(f)) &&
		symbolp(alHead(alTail(f))) &&
		(!(alHead(alTail(f)) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(alTail(f)))), "macros") &&
		alTruthy(xaeProperListP(f))) {
		return alCons(true, xaeT21aFindAsAlias(alTail(alTail(f))))
	} else {
		return alCons(nil, nil)
	}
}

// Scan import option list for `:as <sym>` and return the lowercased alias string or nil.
// local
func xaeT21aFindAsAlias(opts any) any {
	if (!pairp(opts)) {
		return nil
	} else if (symbolp(alHead(opts)) &&
		(!(alHead(opts) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(opts))), ":as") &&
		pairp(alTail(opts)) &&
		symbolp(alHead(alTail(opts))) &&
		(!(alHead(alTail(opts)) == nil))) {
		return stringDowncase(alStr(alHead(alTail(opts))))
	} else {
		return xaeT21aFindAsAlias(alTail(opts))
	}
}

// Walk `let`/`let*`/`par-let` binding initializers (skipping binding pair heads like `(newtype 5)`) for `xae-t21a-chk-nested`.
// local
func xaeT21aChkNestedBnds(bnds any, maliases any) bool {
	if (!pairp(bnds)) {
		return true
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			xaeT21aChkNestedList(alTail(b), maliases)
		} else {
			_ = true
		}
		return xaeT21aChkNestedBnds(alTail(bnds), maliases)
	}
}

// Reject any nested `(newtype Name Base ...)` declaration (2+ args) in expression position (message 9),
// while allowing binders, parameters, and 1-arg forms named `newtype`.
// local
func xaeT21aChkNested(e any, maliases any) bool {
	if (!pairp(e)) {
		return true
	} else {
		hd := alHead(e)
		if (symbolp(hd) && (!(hd == nil))) {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") ||
				alEqual(hn, "quasiquote") ||
				alEqual(hn, "__xa_vec_lit") ||
				alEqual(hn, "defmacro") ||
				alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type")) {
				return true
			} else if ((alEqual(hn, "def") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "defun-local")) &&
				pairp(alTail(e)) &&
				pairp(alTail(alTail(e)))) {
				return xaeT21aChkNestedList(alTail(alTail(alTail(e))), maliases)
			} else if (alEqual(hn, "lambda") && pairp(alTail(e))) {
				return xaeT21aChkNestedList(alTail(alTail(e)), maliases)
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) && pairp(alTail(e))) {
				xaeT21aChkNestedBnds(alHead(alTail(e)), maliases)
				return xaeT21aChkNestedList(alTail(alTail(e)), maliases)
			} else if (alTruthy(xaeT21aNewtypeHeadP(hd, maliases)) && pairp(alTail(e)) && pairp(alTail(alTail(e)))) {
				return xaeRaise("newtype: a newtype declaration is only allowed at top level or directly inside a module")
			} else {
				return xaeT21aChkNestedList(alTail(e), maliases)
			}
		} else {
			xaeT21aChkNested(hd, maliases)
			return xaeT21aChkNestedList(alTail(e), maliases)
		}
	}
}

// Walk a list of sub-expressions for `xae-t21a-chk-nested`.
// local
func xaeT21aChkNestedList(xs any, maliases any) bool {
	if (!pairp(xs)) {
		return true
	} else {
		xaeT21aChkNested(alHead(xs), maliases)
		return xaeT21aChkNestedList(alTail(xs), maliases)
	}
}

// Desugar one scope's forms (top level or module body), returning `(values out-forms found-newtype-p)`.
// local
func xaeT21aDesugarScope(forms any, maliases any, hasMm bool, inMod bool, acc any, found bool) (any, any) {
	if (!pairp(forms)) {
		return reverse(acc), found
	} else {
		f := alHead(forms)
		if (!pairp(f)) {
			return xaeT21aDesugarScope(alTail(forms), maliases, hasMm, inMod, alCons(f, acc), found)
		} else if alTruthy(xaeT21aNewtypeHeadP(alHead(f), maliases)) {
			return xaeT21aDesugarScope(
				alTail(forms),
				maliases,
				hasMm,
				inMod,
				alCons(xaeT21aDesugarOne(f), acc),
				true,
			)
		} else if ((!alTruthy(inMod)) &&
			symbolp(alHead(f)) &&
			(!(alHead(f) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			alTruthy(xaeProperListP(f))) {
			mbody, mfound := xaeT21aDesugarScope(
	alTail(alTail(f)),
	alPut(map[any]any{}, "macros", true),
	hasMm,
	true,
	nil,
	nil,
)
			mbody2 := func() any { if (alTruthy(mfound) && (!alTruthy(hasMm))) { return xaeT21aStripMacrosImports(mbody, nil) }; return mbody }()
			return xaeT21aDesugarScope(
				alTail(forms),
				maliases,
				hasMm,
				inMod,
				alCons(alCons(alHead(f), alCons(alHead(alTail(f)), mbody2)), acc),
				alOr(found, func() any { return mfound }),
			)
		} else {
			mi := xaeT21aParseMacrosImport(f)
			if alTruthy(alHead(mi)) {
				ma2 := func() any { if (alTail(mi) == nil) { return maliases }; return alPut(maliases, alTail(mi), true) }()
				return xaeT21aDesugarScope(alTail(forms), ma2, hasMm, inMod, alCons(f, acc), found)
			} else {
				xaeT21aChkNested(f, maliases)
				return xaeT21aDesugarScope(alTail(forms), maliases, hasMm, inMod, alCons(f, acc), found)
			}
		}
	}
}

// Drop synthetic `(import macros ...)` directives when no `(module macros ...)` is defined and newtype was used.
// local
func xaeT21aStripMacrosImports(forms any, acc any) any {
	if (!pairp(forms)) {
		return reverse(acc)
	} else {
		mi := xaeT21aParseMacrosImport(alHead(forms))
		return xaeT21aStripMacrosImports(
			alTail(forms),
			func() any { if alTruthy(alHead(mi)) { return acc }; return alCons(alHead(forms), acc) }(),
		)
	}
}

// Entry point called by `xae-eval-program` to desugar compiler-native `newtype` declarations across top level and modules.
func xaeT21aDesugarForms(forms any) any {
	hasMm := xaeT21aHasMacrosModP(forms)
	out, found := xaeT21aDesugarScope(forms, alPut(map[any]any{}, "macros", true), hasMm, nil, nil, nil)
	if (alTruthy(found) && (!alTruthy(hasMm))) {
		return xaeT21aStripMacrosImports(out, nil)
	} else {
		return out
	}
}

// Extract the base target newtype name of `ty` (unwrapping refinements, `!`, and type aliases), or nil if non-newtype.
// local
func xaeT21aBaseTarget(ty any, tpset any, smap any, depth int64) any {
	if (depth > 32) {
		return nil
	} else if (symbolp(ty) && (!(ty == nil))) {
		s := xaeUnbangTypeStr(ty)
		if alHas(tpset, s) {
			return nil
		} else if alHas(smap, alSym(alCat("__nt_base:", s))) {
			return s
		} else if (!(xaeLookupAlias(s, smap) == nil)) {
			ar := xaeLookupAlias(s, smap)
			if (alAt(ar, 0) == nil) {
				return xaeT21aBaseTarget(alAt(ar, 1), map[any]any{}, smap, alWrap((depth + 1)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (pairp(ty) && symbolp(alHead(ty)) && (!(alHead(ty) == nil))) {
		hs := xaeUnbangTypeStr(alHead(ty))
		if alHas(smap, alSym(alCat("__nt_base:", hs))) {
			return hs
		} else if alTruthy(xaeT12RefineP(ty, smap, tpset)) {
			return xaeT21aBaseTarget(alHead(ty), tpset, smap, alWrap((depth + 1)))
		} else if (!(xaeLookupAlias(hs, smap) == nil)) {
			ar := xaeLookupAlias(hs, smap)
			return xaeT21aBaseTarget(
				alAt(ar, 1),
				xaeTparamSet(alAt(ar, 0), map[any]any{}),
				smap,
				alWrap((depth + 1)),
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Slice an ordered cycle path starting at `target`, returning `("a" "b" ... "a")`.
// local
func xaeT21aCycleSlice(path XaeStrList, target string) XaeStrList {
	if (!pairp(path)) {
		return []any{target}
	} else if alEqual(alHead(path), target) {
		return append(path, []any{target})
	} else {
		return xaeT21aCycleSlice(alTail(path), target)
	}
}

// True when `target` already appears in `path`.
// local
func xaeT21aInPathP(path XaeStrList, target string) bool {
	return (pairp(path) &&
		(alEqual(alHead(path), target) || alTruthy(xaeT21aInPathP(alTail(path), target))))
}

// Follow newtype base links from `nm`, raising message 16 on any cycle.
// local
func xaeT21aCheckOneCycle(nm string, path XaeStrList, smap any) bool {
	rec := alGet(smap, alSym(alCat("__nt_base:", nm)))
	if (rec == nil) {
		return true
	} else {
		tpset := xaeTparamSet(alAt(rec, 0), map[any]any{})
		nxt := xaeT21aBaseTarget(alAt(rec, 1), tpset, smap, 0)
		if (nxt == nil) {
			return true
		} else if alTruthy(xaeT21aInPathP(path, nxt)) {
			return xaeRaise(alCat("newtype: cyclic newtype definition ", stringJoin(xaeT21aCycleSlice(path, nxt), " -> ")))
		} else {
			return xaeT21aCheckOneCycle(nxt, append(path, []any{nxt}), smap)
		}
	}
}

// True when a newtype's raw base (or chain target) is `!`-prefixed (affine newtype).
// local
func xaeT21aBaseAffineP(ty any, tpset any, smap any, depth int64) bool {
	if (depth > 32) {
		return nil
	} else if (symbolp(ty) && (!(ty == nil))) {
		return (alTruthy(xaeSymBangP(ty)) ||
			alTruthy(func() any {
				s := stringDowncase(alStr(ty))
				if alHas(tpset, s) {
					return nil
				} else {
					rec := alGet(smap, alSym(alCat("__nt_base:", s)))
					if (rec == nil) {
						return nil
					} else {
						return xaeT21aBaseAffineP(
							alAt(rec, 1),
							xaeTparamSet(alAt(rec, 0), map[any]any{}),
							smap,
							alWrap((depth + 1)),
						)
					}
				}
			}()))
	} else if (pairp(ty) && symbolp(alHead(ty)) && (!(alHead(ty) == nil))) {
		return (alTruthy(xaeSymBangP(alHead(ty))) ||
			alTruthy(func() any {
				hs := stringDowncase(alStr(alHead(ty)))
				rec := alGet(smap, alSym(alCat("__nt_base:", hs)))
				if (rec == nil) {
					return nil
				} else {
					return xaeT21aBaseAffineP(
						alAt(rec, 1),
						xaeTparamSet(alAt(rec, 0), map[any]any{}),
						smap,
						alWrap((depth + 1)),
					)
				}
			}()))
	} else {
		return nil
	}
}

// Compute and memoize the erased runtime descriptor `__nt_erased:<nm>` for one newtype (after cycle checks).
// local
func xaeT21aEraseOne(nm string, smap any) any {
	ek := alSym(alCat("__nt_erased:", nm))
	if alHas(smap, ek) {
		return smap
	} else {
		rec := alGet(smap, alSym(alCat("__nt_base:", nm)))
		if (rec == nil) {
			return smap
		} else {
			tpset := xaeTparamSet(alAt(rec, 0), map[any]any{})
			base := alAt(rec, 1)
			nxt := xaeT21aBaseTarget(base, tpset, smap, 0)
			sm1 := func() any { if (nxt == nil) { return smap }; return xaeT21aEraseOne(nxt, smap) }()
			pt := xaeNormType(base, tpset, sm1)
			aff := xaeT21aBaseAffineP(base, tpset, sm1, 0)
			return alPut(alPut(sm1, ek, pt), alSym(alCat("__nt_affine:", nm)), aff)
		}
	}
}

// Check all prescanned newtypes for cycles (message 16) and populate `__nt_erased:<n>` and `__nt_affine:<n>`.
func xaeT21aFinalizePrescan(ntNames any, smap any) any {
	if (ntNames == nil) {
		return smap
	} else {
		_chk := xaeT21aCheckCyclesAll(ntNames, smap)
		return xaeT21aEraseAll(ntNames, smap)
	}
}

// Helper running cycle detection over all prescanned newtype names.
// local
func xaeT21aCheckCyclesAll(nms any, smap any) bool {
	if (!pairp(nms)) {
		return true
	} else {
		xaeT21aCheckOneCycle(alHead(nms), []any{alHead(nms)}, smap)
		return xaeT21aCheckCyclesAll(alTail(nms), smap)
	}
}

// Helper computing erased runtime descriptors for all prescanned newtype names.
// local
func xaeT21aEraseAll(nms any, smap any) any {
	if (!pairp(nms)) {
		return smap
	} else {
		return xaeT21aEraseAll(alTail(nms), xaeT21aEraseOne(alHead(nms), smap))
	}
}

// True when `x` is a `&`-prefixed borrow type symbol (`&Buf`, `&Ids`), excluding `&rest` and `&open`.
func xaeT21aSymAmpP(x any) bool {
	return (symbolp(x) &&
		(!(x == nil)) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(x))
			return ((alLen(s) > 1) && (alAt(s, 0) == 38) && (!(alEqual(s, "&rest"))) && (!(alEqual(s, "&open"))))
		}()))
}

// True when `hd` is a `!`- or `&`-prefixed symbol whose tail names a declared newtype in `smap`.
func xaeT21aQualNtHeadP(hd any, smap any) bool {
	return ((alTruthy(xaeSymBangP(hd)) || alTruthy(xaeT21aSymAmpP(hd))) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(hd))
			return ((alLen(s) > 1) && alHas(smap, alSym(alCat("__nt_erased:", alSub(s, 1, alLen(s))))))
		}()))
}

// Human-readable erased base name of declared newtype `nm` in `smap` for diagnostics 14 and 15.
func xaeT21aErasedName(nm string, smap any) string {
	pt := alGet(smap, alSym(alCat("__nt_erased:", nm)))
	if alEqual(pt, 1) {
		return "i64"
	} else if alEqual(pt, 0) {
		return "any"
	} else if pairp(pt) {
		if alTruthy(xaeOrPtP(pt)) {
			return "or"
		} else if alTruthy(xaeOptPtP(pt)) {
			return "?"
		} else {
			return alStr(alHead(pt))
		}
	} else if stringp(pt) {
		if alTruthy(xaeStrPfxP(pt, "opt:")) {
			return alCat("(? ", alSub(pt, 4, alLen(pt)), ")")
		} else if alTruthy(xaeStrPfxP(pt, "tup:")) {
			return "tuple"
		} else if alTruthy(xaeStrPfxP(pt, "sym:")) {
			return alCat("'", alSub(pt, 4, alLen(pt)))
		} else {
			return pt
		}
	} else {
		return "any"
	}
}

// Raise diagnostic 14 (`!N`) or 15 (`&N`) when newtype `tail` does not erase to an FBIP container base.
// local
func xaeT21aRaiseBadQual(isAmp bool, tail string, smap any) any {
	bn := xaeT21aErasedName(tail, smap)
	if alTruthy(isAmp) {
		return xaeRaise(alCat("Type error: &", tail, " is not a borrow type: newtype ", tail, " erases to ", bn, ", which has no borrowed form"))
	} else {
		return xaeRaise(alCat("Type error: !", tail, " is not a unique type: newtype ", tail, " erases to ", bn, ", which has no unique form"))
	}
}

// Validate a bare `!N` or `&N` newtype annotation, enforcing FBIP base eligibility, top-level placement, and 0-arity.
func xaeT21aValidateQualSym(isAmp bool, tail string, smap any, intarg any) bool {
	if ((!alTruthy(isAmp)) && alTruthy(intarg)) {
		return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level")
	} else if (alTruthy(isAmp) && alTruthy(intarg)) {
		return xaeRaise(alCat("Type error: unknown type &", tail))
	} else if (!(alTruthy(xaeT21aQualNtOkP(isAmp, tail, smap)))) {
		return xaeT21aRaiseBadQual(isAmp, tail, smap)
	} else {
		ar := xaeLookupTdeclArity(tail, smap)
		if ((!(ar == nil)) && (ar == 0)) {
			return true
		} else {
			return xaeRaise(alCat("Type error: type ", tail, " expects ", alStr(ar), func() any { if (ar == 1) { return " type argument, got 0" }; return " type arguments, got 0" }()))
		}
	}
}

// Validate a parameterized `(!N a ...)` or `(&N a ...)` newtype annotation, enforcing FBIP base, arity, and args.
func xaeT21aValidateQualApp(isAmp bool, tail string, args any, smap any, tpset any, effset any, intarg any) bool {
	if ((!alTruthy(isAmp)) && alTruthy(intarg)) {
		return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level")
	} else if (alTruthy(isAmp) && alTruthy(intarg)) {
		return xaeRaise(alCat("Type error: unknown parameterized type &", tail))
	} else if (!(alTruthy(xaeT21aQualNtOkP(isAmp, tail, smap)))) {
		return xaeT21aRaiseBadQual(isAmp, tail, smap)
	} else {
		ar := xaeLookupTdeclArity(tail, smap)
		n := xaeProperListLenLoop(args, 0)
		if ((ar == nil) || (!(n == ar))) {
			return xaeRaise(alCat("Type error: type ", tail, " expects ", alStr(ar), func() any { if (ar == 1) { return " type argument, got " }; return " type arguments, got " }(), alStr(n)))
		} else {
			return xaeValidateTargListPos(args, xaeLookupTdeclParams(tail, smap), nil, tail, smap, tpset, effset)
		}
	}
}

// Rewrite a `!`- or `&`-prefixed type symbol inside a module, qualifying non-builtin user newtype names.
func xaeT21aModRwQualSym(texpr any, tpset any, env any) any {
	s := alStr(texpr)
	low := stringDowncase(s)
	n := alLen(s)
	if ((n <= 1) || alHas(tpset, low)) {
		return texpr
	} else {
		pfx := alSub(s, 0, 1)
		tail := alSub(s, 1, n)
		tlow := alSub(low, 1, n)
		if (alTruthy(xaeTypeFbipBaseP(tlow)) ||
			alEqual(tlow, "record") ||
			alEqual(tlow, "strbuf") ||
			alEqual(tlow, "rest") ||
			alEqual(tlow, "open") ||
			alEqual(tlow, "pure") ||
			alTruthy(xaeCapNameValidP(tlow))) {
			return texpr
		} else {
			rw := xaeModRwSym(alSym(tail), tpset, true, env)
			if alEqual(stringDowncase(alStr(rw)), tlow) {
				return texpr
			} else {
				return alSym(alCat(pfx, alStr(rw)))
			}
		}
	}
}

// Extract a let/let* typed binding variable while permitting `!N` / `(!N ...)` newtypes validated by `smap`.
func xaeT21aExtractBindLhs(lhs any, smap any) any {
	if symbolp(lhs) {
		return lhs
	} else if (pairp(lhs) && symbolp(alHead(lhs)) && pairp(alTail(lhs)) && (alTail(alTail(lhs)) == nil)) {
		ty := alHead(alTail(lhs))
		if ((symbolp(ty) && alTruthy(xaeT21aQualNtHeadP(ty, smap))) ||
			(pairp(ty) && symbolp(alHead(ty)) && alTruthy(xaeT21aQualNtHeadP(alHead(ty), smap)))) {
			return alHead(lhs)
		} else {
			return xaeExtractBindLhs(lhs)
		}
	} else {
		return nil
	}
}

// True when `s` (without leading `!`) names a declared newtype whose erased base is an FBIP container type.
func xaeT21aBangNtOkP(s string, smap any) bool {
	if (!(alHas(smap, alSym(alCat("__nt_erased:", s))))) {
		return nil
	} else {
		pt := alGet(smap, alSym(alCat("__nt_erased:", s)))
		return (stringp(pt) &&
			(alTruthy(xaeTypeFbipBaseP(pt)) ||
				alEqual(pt, "strbuf") ||
				alTruthy(xaeStrPfxP(pt, "rec:")) ||
				alTruthy(xaeStrPfxP(pt, "vecn:")) ||
				alTruthy(xaeStrPfxP(pt, "i64vn:")) ||
				alTruthy(xaeStrPfxP(pt, "f64vn:")) ||
				alTruthy(xaeStrPfxP(pt, "f32vn:")) ||
				alTruthy(xaeStrPfxP(pt, "i32vn:")) ||
				alTruthy(xaeStrPfxP(pt, "u8vn:"))))
	}
}

// True when `!N` (an affine container base) or `&N` (any container base with a borrowed form, affine or plain)
// is admissible for newtype `s`, matching the compiler's messages 14 and 15.
func xaeT21aQualNtOkP(isAmp bool, s string, smap any) bool {
	return (alTruthy(xaeT21aBangNtOkP(s, smap)) &&
		(alTruthy(isAmp) || (!(alMapGetOr(smap, alSym(alCat("__nt_affine:", s)), nil) == nil))))
}

// True when lowercase name `low` is a declared newtype in `smap`.
func xaeT21aIsNewtypeP(low string, smap any) bool {
	return alHas(smap, alSym(alCat("__nt_erased:", low)))
}

// Evaluates a type-pattern runtime test `(: p N)` for declared newtype `low` using its erased base representation
// (strict `bool` matching `xae-t18-leaf-test`, `t` when base erases to `any`, else `xae-type-ok-p`).
func xaeT21aTypePatTest(low string, val any, smap any) bool {
	pt := alGet(smap, alSym(alCat("__nt_erased:", low)))
	if (alEqual(pt, "bool") || alEqual(pt, "opt:bool")) {
		return (alEq(val, true) || (val == nil))
	} else {
		return xaeTypeOkP(pt, val, smap)
	}
}

// Internal evaluator form `(__xae_b_nt_ok_p base-pt expr)` implementing `<n>-p` as the base representation test.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeT21aEvalNtOkP(args any, lenv any, genv any, d int64) (any, any) {
	v, ng1 := xaeEvalNtD(alHead(alTail(args)), lenv, genv, d)
	return xaeTypeOkP(alHead(args), v, xaeGenvStructs(ng1)), ng1
}

// Evaluates a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`, binding erased guarded identity helpers.
func xaeT21aEvalNewtype(args any, genv any) (any, any) {
	hinfo := xaeParseTypeHdr(alHead(args), "Struct error")
	nstr := alAt(hinfo, 0)
	_dchk := xaeChkStructRedecl(nstr, xaeGenvStructs(genv))
	ntparams := alAt(hinfo, 1)
	tparams := alAt(hinfo, 2)
	tpset := xaeTparamSet(tparams, map[any]any{})
	sname := alSym(nstr)
	f0 := alHead(alTail(args))
	fieldSym := alHead(f0)
	fstr := stringDowncase(alStr(fieldSym))
	base := alHead(alTail(alHead(alTail(f0))))
	smap := xaeGenvStructs(genv)
	smap0 := xaeSmapAddAllTparams(
		alPut(alPut(alPut(smap, alSym(alCat("__typ_decl:", nstr)), ntparams), alSym(alCat("__typ_params:", nstr)), tparams), alSym(alCat("__stype:", nstr)), true),
		tparams,
	)
	rawFields := []any{[]any{fieldSym, base}}
	_vbase := xaeStripParamTypes(rawFields, "newtype", smap0, tpset)
	basePt := func() any { if alHas(smap0, alSym(alCat("__nt_erased:", nstr))) { return alGet(smap0, alSym(alCat("__nt_erased:", nstr))) }; return xaeNormType(base, tpset, smap0) }()
	isAff := alMapGetOr(smap0, alSym(alCat("__nt_affine:", nstr)), xaeT21aBaseAffineP(base, tpset, smap0, 0))
	freqs := xaeT12FieldReqs(rawFields, []any{fieldSym}, smap0, tpset)
	fupds := xaeT12FieldUpdReqs(rawFields, smap0, tpset)
	fens := xaeT12PredsFor(base, smap0, tpset, alSym("result"))
	tsc := xaeT12Tscope(tpset)
	mp := xaeSplitModPrefix(nstr)
	mksym := alSym(alCat(alHead(mp), "make-", alTail(mp)))
	accsym := alSym(alCat(nstr, "-", fstr))
	updsym := alSym(alCat(nstr, "-with-", fstr))
	predsym := alSym(alCat(nstr, "-p"))
	_rm := xaeChkReservedName(mksym)
	_ra := xaeChkReservedName(accsym)
	_ru := xaeChkReservedName(updsym)
	_rp := xaeChkReservedName(predsym)
	g1 := xaeGenvWithStructs(genv, smap0)
	g2 := xaeEnvDefineGlobal(
		mksym,
		xaeMakeCloT(
			[]any{fieldSym},
			[]any{fieldSym},
			tsc,
			g1,
			alStr(mksym),
			freqs,
			nil,
			nil,
			xaeOptPts([]any{basePt}),
			nil,
		),
		g1,
	)
	g3 := xaeEnvDefineGlobal(
		accsym,
		xaeMakeCloT(
			[]any{alSym("__xa_sv")},
			[]any{alSym("__xa_sv")},
			tsc,
			g2,
			alStr(accsym),
			nil,
			fens,
			nil,
			xaeOptPts([]any{basePt}),
			nil,
		),
		g2,
	)
	g4 := xaeEnvDefineGlobal(
		updsym,
		xaeMakeCloT(
			[]any{alSym("__xa_sv"), alSym("__xa_snv")},
			[]any{alSym("__xa_snv")},
			tsc,
			g3,
			alStr(updsym),
			func() any { if pairp(fupds) { return alHead(fupds) }; return nil }(),
			nil,
			nil,
			xaeOptPts([]any{basePt, basePt}),
			nil,
		),
		g3,
	)
	g5 := func() any {
		if alTruthy(isAff) {
			return g4
		} else {
			return xaeEnvDefineGlobal(
				predsym,
				xaeMakeClo(
					[]any{alSym("v")},
					[]any{[]any{alSym("__xae_b_nt_ok_p"), basePt, alSym("v")}},
					nil,
					g4,
					alStr(predsym),
				),
				g4,
			)
		}
	}()
	return sname, g5
}

