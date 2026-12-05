// [Alien pure view (go) | 849 fns, 0 structs | 88 effectful]
// effects: sys-exec=25, spawn=2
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Hygienic Result short-circuiting binders for (cons t val) / (cons nil err).
// macro
func xaoLetOk(bnds any, body ...any) any {
	if (bnds == nil) {
		if (body == nil) {
			return nil
		} else if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alSym("res#"), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xao-let-ok"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Hygienic Result short-circuiting binder that invokes a custom error handler on failure.
// macro
func xaoLetOkOr(errFn any, bnds any, body ...any) any {
	if (bnds == nil) {
		if (body == nil) {
			return nil
		} else if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alList(alUnquote(errFn), alList(alSym("cdr"), alSym("res#"))), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xao-let-ok-or"), alUnquote(errFn), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Checked fixnum binary constant-folding helper (single-eval, zero capture).
// macro
func xaoFoldFxBin(op any, a any, b any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("a#"), alUnquote(a)), alList(alSym("b#"), alUnquote(b))), alList(alSym("if"), alList(alSym("and"), alList(alSym("xao-fixnum-fits"), alSym("a#")), alList(alSym("xao-fixnum-fits"), alSym("b#"))), alList(alSym("xao-fold-fixnum-result"), alList(alUnquote(op), alSym("a#"), alSym("b#"))), alList(alSym("cons"), nil, nil))))
}

// Concise law builder: quotes name, vars, lhs, rhs, fwd-pure, bwd-pure.
// macro
func xaoDefLaw(name any, isBidi any, vars any, lhs any, rhs any, opts ...any) any {
	fp := alListHeadOr(opts, nil)
	bp := func() any { if (pairp(opts) && pairp(alTail(opts))) { return alHead(alTail(opts)) }; return nil }()
	fr := func() any { if (pairp(opts) && pairp(alTail(opts)) && pairp(alTail(alTail(opts)))) { return nth(2, opts) }; return nil }()
	br := func() any {
		if (pairp(opts) &&
			pairp(alTail(opts)) &&
			pairp(alTail(alTail(opts))) &&
			pairp(alTail(alTail(alTail(opts))))) {
			return nth(3, opts)
		} else {
			return nil
		}
	}()
	return alQuasiquote(alList(alSym("xao-make-law-ex"), alList(alSym("quote"), alUnquote(name)), alUnquote(isBidi), alList(alSym("quote"), alUnquote(vars)), alList(alSym("quote"), alUnquote(lhs)), alList(alSym("quote"), alUnquote(rhs)), alList(alSym("quote"), alUnquote(fp)), alList(alSym("quote"), alUnquote(bp)), alUnquote(fr), alUnquote(br)))
}

// Eager self-test runner (runs every form without short-circuiting) + kept check.
// macro
func xaoAllPass(forms ...any) any {
	if (forms == nil) {
		return alQuasiquote(alList(alSym("not"), nil))
	} else if (alTail(forms) == nil) {
		return alHead(forms)
	} else {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("ok#"), alUnquote(alHead(forms))), alList(alSym("rest#"), alList(alSym("xao-all-pass"), alUnquoteSplice(alTail(forms))))), alList(alSym("and"), alSym("ok#"), alSym("rest#"))))
	}
}

// Self-test helper asserting that an expression survives optimization unchanged.
// macro
func xaoStKept(name any, expr any, laws any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("e#"), alUnquote(expr))), alList(alSym("xao-st-check-opt"), alUnquote(name), alSym("e#"), alSym("e#"), alUnquote(laws))))
}

// Discovered pure macro (via alien-fmt --discover-macros)
// Check that a form is a proper list of an exact length.
// macro
func xaoListLenEq(xs any, n any) any {
	return alQuasiquote(alList(alSym("fx="), alList(alSym("xao-proper-list-len"), alUnquote(xs)), alUnquote(n)))
}

// List of strings.
type XaoStrList = []string

// List of symbols.
type XaoSymList = []AlSym

// List of integer e-node / e-class IDs.
type XaoIntList = []int64

// List of rewrite guard requirements ((var . kind) pairs).
type XaoReqList = []struct{ Head AlSym; Tail AlSym }

// Set of string keys (type parameter scopes, seen theorem/binder names, visited module paths).
type XaoStrSet = map[string]bool

// Unique linear builder for string sets.
type XaoUniqStrSet = map[string]bool

// Set of symbol keys (built-in law names, relevant ops, impure functions, macro names).
type XaoSymSet = map[AlSym]bool

// Unique linear builder for symbol sets.
type XaoUniqSymSet = map[AlSym]bool

// Lexical/top-level shadow set: key present means the name is not the builtin; value `t` marks a genuine value
// binding, `'type` a struct/ADT type name that names no runtime value (referencing it traps).
type XaoShadowSet = map[any]any

// Unique linear builder for lexical/top-level shadow sets (same `t` vs `'type` value convention).
type XaoUniqShadowSet = map[any]any

// Set of integer node/class IDs (reduced markers, visited extraction classes).
type XaoIntSet = map[int64]bool

// Unique linear builder for integer ID sets.
type XaoUniqIntSet = map[int64]bool

// Union-find parent table mapping e-node/e-class IDs to parent IDs.
type XaoIntMap = map[int64]int64

// Unique linear builder for union-find parent tables.
type XaoUniqIntMap = map[int64]int64

// Substitution environment mapping pattern variable symbols to e-class/e-node IDs.
type XaoSymIntMap = map[AlSym]int64

// Unique linear builder for pattern-variable-to-ID environments.
type XaoUniqSymIntMap = map[AlSym]int64

// Symbol-keyed map to strings (Lean 4 certificate variable-to-term environment).
type XaoSymStrMap = map[AlSym]string

// Symbol-keyed map to arbitrary values (known int/fix/list var info, sexp substitution envs, pred envs).
type XaoSymAnyMap = map[AlSym]any

// Name-indexed map of compiled rewrite law vectors.
type XaoLawMap = map[AlSym][]any

// Unique linear builder for name-indexed law maps.
type XaoUniqLawMap = map[AlSym][]any

// E-graph raw node table mapping e-node IDs to node-data vectors.
type XaoRawTable = map[int64][]any

// E-graph hash-cons table mapping canonical e-nodes to canonical e-node IDs.
type XaoHconsMap = map[any]int64

// Unique linear builder for e-graph hash-cons tables.
type XaoUniqHconsMap = map[any]int64

// E-graph class membership table mapping root class IDs to member node ID lists.
type XaoClassMap = map[int64]XaoIntList

// Unique linear builder for e-graph class membership tables.
type XaoUniqClassMap = map[int64]XaoIntList

// Operator index mapping operator symbols to lists of canonical e-node IDs.
type XaoOpnidsMap = map[AlSym]XaoIntList

// Unique linear builder for operator-to-node-ID indices.
type XaoUniqOpnidsMap = map[AlSym]XaoIntList

// Operator index mapping operator symbols to lists of directed rewrite rule vectors.
type XaoOpRulesMap = map[AlSym][][]any

// Sparse extraction costs for graphs too large for the packed table.
type XaoSparseCosts = map[int64]struct{ Head int64; Tail int64 }

// Unique builder preserves the same cost and node tie-breaks beyond the packed capacity.
type XaoUniqSparseCosts = map[int64]struct{ Head int64; Tail int64 }

// Proof-graph adjacency table mapping e-node IDs to incident edge records.
type XaoAdjMap = map[int64][][]any

// Unique linear builder for proof-graph adjacency tables.
type XaoUniqAdjMap = map[int64][][]any

// BFS parent table mapping visited e-node IDs to (parent-nid . (fwd-p . edge)) records.
type XaoBfsParMap = map[int64]struct{ Head int64; Tail struct{ Head bool; Tail []any } }

// Unique linear builder for BFS parent tables.
type XaoUniqBfsParMap = map[int64]struct{ Head int64; Tail struct{ Head bool; Tail []any } }

// Module export table mapping lowercased module names to exported shadow symbol sets.
type XaoModExports = map[string]XaoShadowSet

// CLI options map keyed by option name strings.
type XaoOptsMap = map[string]any

// Write text to stdout without duplicating a trailing newline.
// !caps: !io
func xaoWriteStdout(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, -1) == 10) {
		return print(alSub(s, 0, alWrap((n - 1))))
	} else {
		return print(s)
	}
}

// Write text to stderr, falling back to stdout if /dev/stderr is absent.
// !caps: (!io !fs)
func xaoWriteStderr(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (!(sysStat("/dev/stderr") == nil)) {
		if (alAt(s, -1) == 10) {
			return printErr(alSub(s, 0, alWrap((n - 1))))
		} else {
			return printErr(s)
		}
	} else {
		return xaoWriteStdout(s)
	}
}

// Report a fatal xa_opt CLI error to stderr and return exit code 1.
// !caps: (!io !fs)
func xaoErr(msg string) int64 {
	xaoWriteStderr(alCat("xa_opt: error: ", msg, "\n"))
	return 1
}

// Tail-recursively prepend reversed list elements onto a tail (proper list or dotted atom) without stack growth.
func xaoRevAppend(rxs any, tail any) any {
	if (rxs == nil) {
		return tail
	} else {
		return xaoRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Concatenate two proper lists in O(n) via tail-recursive reverse-append.
func xaoAppendFast[A any](xs []A, ys []A) []A {
	return xaoRevAppend(reverse(xs), ys)
}

// Check that a value is a proper list whose every element satisfies a checked predicate.
func xaoProperListAllP(xs any, pred func(any) bool) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(pred(alHead(xs)))) {
		return xaoProperListAllP(alTail(xs), pred)
	} else {
		return nil
	}
}

// Tail-recursive proper-list length counter returning -1 on dotted lists.
func xaoProperListLenLoop(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaoProperListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Return the length of a proper list, or -1 if the value is improper/dotted.
func xaoProperListLen(xs any) int64 {
	return xaoProperListLenLoop(xs, 0)
}

// Return true if a value is a non-nil symbol.
func xaoNonNilSymP(x any) bool {
	return (symbolp(x) && (!(x == nil)))
}

// Verify that every element of a proper list is a symbol (used for law variable lists).
func xaoAllSymbolsP(xs any) bool {
	return xaoProperListAllP(xs, symbolp)
}

// Verify that every element of a proper list is a non-nil symbol (for function and type parameter headers).
func xaoAllNonNilSymsP(xs any) bool {
	return xaoProperListAllP(xs, xaoNonNilSymP)
}

// Return true if a symbol is a valid effect parameter (!e, not a builtin cap, !pure, unique base, or containing '/').
func xaoEparamSymP(x any) bool {
	return alAnd(
		xaoNonNilSymP(x),
		func() any {
			return func() any {
				raw := alStr(x)
				return alAnd(
					(alLen(raw) > 1),
					func() any {
						return alAnd(
							(alAt(raw, 0) == 33),
							func() any {
								return alAnd(
									(!alTruthy(xaoStrHasSlash(raw))),
									func() any {
										return func() any {
											low := stringDowncase(alSub(raw, 1, alLen(raw)))
											return ((!alTruthy(xaoCapNameValidP(low))) &&
												(!(alEqual(low, "pure"))) &&
												(!alTruthy(xaoTypeFbipBaseP(low))))
										}()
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

// Trait names name a Wave-T9C trait, never a builtin type, effect sigil or module-qualified symbol, so a constraint
// naming one of those is malformed and must fail closed rather than silently type-check.
func xaoTraitNameP(x any) bool {
	return alAnd(
		xaoNonNilSymP(x),
		func() any {
			return func() any {
				low := stringDowncase(alStr(x))
				return ((alLen(low) > 0) &&
					(!(alAt(low, 0) == 33)) &&
					(!alTruthy(xaoStrHasSlash(low))) &&
					(!alTruthy(xaoReservedTypeAliasNameP(low))))
			}()
		},
	)
}

// Validate every trait name in a constrained generic binder `(tyvar Trait1 Trait2 ...)`, rejecting
// non-trait names and duplicate trait bounds on the same type variable.
// local
func xaoTraitNamesValidLoop(xs any, seen any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (!alTruthy(xaoTraitNameP(alHead(xs)))) {
		return nil
	} else {
		low := stringDowncase(alStr(alHead(xs)))
		if alHas(seen, low) {
			return nil
		} else {
			return xaoTraitNamesValidLoop(alTail(xs), alPut(seen, low, true))
		}
	}
}

// Recognize a Wave-T9C constrained generic binder `(tyvar Trait1 ...)` in a def header tail; empty or
// 1-element lists, non-symbol members, builtin types in trait position, or duplicate trait bounds are rejected.
func xaoFnHdrConstraintP(x any) bool {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(
				xaoProperListP(x),
				func() any {
					return alAnd(
						pairp(alTail(x)),
						func() any {
							return alAnd(
								xaoNonNilSymP(alHead(x)),
								func() any {
									return xaoTraitNamesValidLoop(alTail(x), map[any]any{})
								},
							)
						},
					)
				},
			)
		},
	)
}

// Reduce a header-tail entry to the binder it introduces: the tyvar of a `(tyvar TraitName)` constraint, else itself.
func xaoFnHdrParamBinder(p any) any {
	if pairp(p) {
		return alHead(p)
	} else {
		return p
	}
}

// Validate generic type, constrained `(tyvar TraitName)`, and effect parameter symbols in a function header,
// rejecting empty, duplicate, and invalid ! names.
func xaoFnHdrParamsValidLoop(xs any, seen any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else {
		p0 := alHead(xs)
		cstr := pairp(p0)
		p := xaoFnHdrParamBinder(p0)
		if ((alTruthy(cstr) && (!alTruthy(xaoFnHdrConstraintP(p0)))) || (!alTruthy(xaoNonNilSymP(p)))) {
			return nil
		} else {
			low := stringDowncase(alStr(p))
			if (alLen(low) == 0) {
				return nil
			} else if alTruthy(xaoStrHasSlash(low)) {
				return nil
			} else if alHas(seen, low) {
				return nil
			} else if (alAt(low, 0) == 33) {
				if ((!alTruthy(cstr)) && alTruthy(xaoEparamSymP(p))) {
					return xaoFnHdrParamsValidLoop(alTail(xs), alPut(seen, low, true))
				} else {
					panic("non-exhaustive")
				}
			} else if alTruthy(xaoReservedTypeAliasNameP(low)) {
				return nil
			} else {
				return xaoFnHdrParamsValidLoop(alTail(xs), alPut(seen, low, true))
			}
		}
	}
}

// Tail-recursively extract either value type params (want-eff=nil) or effect params (want-eff=t) from a header tail,
// reporting a constrained `(tyvar TraitName)` binder as the plain value type param `tyvar`.
func xaoFnHdrFilterParamsLoop(xs any, wantEff bool, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		p0 := alHead(xs)
		isEff := alAnd((!pairp(p0)), func() any { return xaoSymBangP(p0) })
		return xaoFnHdrFilterParamsLoop(
			alTail(xs),
			wantEff,
			func() any { if alEq(isEff, wantEff) { return alCons(xaoFnHdrParamBinder(p0), acc) }; return acc }(),
		)
	}
}

// Validate a def/def-/defun/defun-local header: a non-empty symbol or (name p1 ...) of unique type, constrained
// `(tyvar TraitName)`, and effect params.
func xaoFnHdrValidP(hdr any) any {
	if (alTruthy(xaoNonNilSymP(hdr)) && (alLen(alStr(hdr)) > 0)) {
		return true
	} else if (pairp(hdr) &&
		alTruthy(xaoProperListP(hdr)) &&
		alTruthy(xaoNonNilSymP(alHead(hdr))) &&
		(alLen(alStr(alHead(hdr))) > 0) &&
		pairp(alTail(hdr)) &&
		alTruthy(xaoFnHdrParamsValidLoop(alTail(hdr), map[any]any{}))) {
		return true
	} else {
		return nil
	}
}

// Extract the function name symbol from a plain or parameterized (name p1 ...) function header, or nil if invalid.
func xaoFnHdrName(hdr any) any {
	if alTruthy(xaoFnHdrValidP(hdr)) {
		if pairp(hdr) {
			return alHead(hdr)
		} else {
			return hdr
		}
	} else {
		return nil
	}
}

// Extract value type parameters (excluding !e effect params, constrained binders reduced to their tyvar) from a
// parameterized function header, or nil.
func xaoFnHdrTparams(hdr any) any {
	if (pairp(hdr) && alTruthy(xaoFnHdrValidP(hdr))) {
		return xaoFnHdrFilterParamsLoop(alTail(hdr), nil, nil)
	} else {
		return nil
	}
}

// Extract !e effect parameters from a parameterized function header, or nil.
func xaoFnHdrEparams(hdr any) any {
	if (pairp(hdr) && alTruthy(xaoFnHdrValidP(hdr))) {
		return xaoFnHdrFilterParamsLoop(alTail(hdr), true, nil)
	} else {
		return nil
	}
}

// Prepend an element onto a list only if not already present (preserving membership uniqueness).
func xaoAddUniqElem[A any](x A, xs []A) []A {
	if alTruthy(member(x, xs)) {
		return xs
	} else {
		return alCons(x, xs)
	}
}

// Prepend a symbol onto a list only if not already present.
func xaoAddUniqSym(s AlSym, xs XaoSymList) XaoSymList {
	return xaoAddUniqElem(s, xs)
}

// Check whether an integer falls within Alien's signed 61-bit tagged fixnum range.
func xaoFixnumFits(n any) any {
	return (numberp(n) && (n >= -1152921504606846976) && (n <= 1152921504606846975))
}

// Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
// !caps: !io
func xaoMsSince(t0 any) any {
	dt := (sysTimeNs() - t0)
	if (dt < 0) {
		return 0
	} else {
		return alDiv(dt, 1000000)
	}
}

// Format a nanosecond duration as milliseconds with one decimal place.
func xaoFormatMs(dtNs any) any {
	safeDt := func() any { if (dtNs < 0) { return 0 }; return dtNs }()
	tenths := alDiv((safeDt + 50000), 100000)
	whole := alDiv(tenths, 10)
	frac := alMod(tenths, 10)
	return alCat(alStr(whole), ".", alStr(frac))
}

// Accumulate an unsigned decimal integer from ASCII digit bytes, returning nil on invalid bytes.
func xaoParseUintLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaoParseUintLoop(s, alWrap((i + 1)), n, ((acc * 10) + alWrap((c - 48))))
		} else {
			return nil
		}
	}
}

// Parse a non-empty unsigned decimal string for CLI integer flags (--iters, --node-cap).
func xaoParseUint(s any) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		return xaoParseUintLoop(s, 0, n, 0)
	}
}

// Find the index of the final '/' byte in a path string, or -1 if none.
func xaoLastSlash(s any, i any) any {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 47) {
		return i
	} else {
		return xaoLastSlash(s, alWrap((i - 1)))
	}
}

// Return the parent directory of a file path (used to locate sibling imported modules).
func xaoDirname(path any) any {
	n := alLen(path)
	idx := xaoLastSlash(path, alWrap((n - 1)))
	if (idx < 0) {
		return "."
	} else if (idx == 0) {
		return "/"
	} else {
		return alSub(path, 0, idx)
	}
}

// Join a directory path and filename with a single slash separator.
func xaoPathJoin(dir any, name any) any {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, -1) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Return true if path exists and is not a directory according to sys-stat.
// !caps: !fs-ro
func xaoRegularFileP(path any) any {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))))
}

// Stat a path safely under xa-try, returning #(ok stat) on success or #(err msg) on I/O errors (EACCES/ELOOP).
// !caps: (!fs-ro !try)
func xaoTryStat(path string) any {
	return xaTry(
		func() any {
			return sysStat(path)
		},
	)
}

// Probe whether path is an existing regular file, returning t, nil, or 'err on a stat I/O failure.
// !caps: (!fs-ro !try)
func xaoModFileProbe(path string) any {
	r := xaoTryStat(path)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return alSym("err")
	} else {
		st := alAt(r, 1)
		return ((!(st == nil)) && ((nth(2, st) & 61440) == 32768))
	}
}

// Return true if path exists and is a regular file (S_IFREG) according to sys-stat.
// !caps: (!fs-ro !try)
func xaoModFileP(path string) bool {
	return alEq(xaoModFileProbe(path), true)
}

// Return true if path exists and is a directory according to sys-stat, failing closed on stat I/O errors.
// !caps: (!fs-ro !try)
func xaoDirP(path string) bool {
	r := xaoTryStat(path)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		st := alAt(r, 1)
		return ((!(st == nil)) && (!(nth(3, st) == nil)))
	}
}

// Byte-scan loop checking for ASCII control bytes (< 32 or 127) in CLI paths.
func xaoHasBadPathCtrlLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if ((c < 32) || (c == 127)) {
			return true
		} else {
			return xaoHasBadPathCtrlLoop(s, alWrap((i + 1)), n)
		}
	}
}

// Return true if a CLI path contains ASCII control bytes.
func xaoHasBadPathCtrlP(s string) bool {
	return xaoHasBadPathCtrlLoop(s, 0, alLen(s))
}

// Validate every --lib-dir entry is non-empty, control-char-free, and an existing directory; return nil or an error message.
// !caps: (!fs-ro !try)
func xaoValidateLibDirs(dirs XaoStrList) any {
	if (dirs == nil) {
		return nil
	} else {
		ld := alHead(dirs)
		if ((alLen(ld) == 0) || alTruthy(xaoHasBadPathCtrlP(ld))) {
			return alCat("--lib-dir is invalid: ", ld)
		} else if (!alTruthy(xaoDirP(ld))) {
			return alCat("--lib-dir is not an existing directory: ", ld)
		} else {
			return xaoValidateLibDirs(alTail(dirs))
		}
	}
}

// Return true if path is a regular file with at least one execute permission bit set.
// !caps: !fs-ro
func xaoExecutableP(path any) any {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Push vector elements in reverse index order onto an explicit traversal stack.
func xaoPushVecElems[A any](v []A, idx int64, stk []A) []A {
	if (idx < 0) {
		return stk
	} else {
		return xaoPushVecElems(v, alWrap((idx - 1)), alCons(alAt(v, idx), stk))
	}
}

// Count atom children directly and queue only nested lists, treating a dotted tail as another atom.
func xaoAstSizeSpine(xs any, stk any, acc int64) int64 {
	if (xs == nil) {
		return xaoAstSizeLoop(stk, acc)
	} else if (!pairp(xs)) {
		return xaoAstSizeLoop(stk, alWrap((acc + 1)))
	} else {
		e := alHead(xs)
		if (pairp(e) && (!(alEq(alHead(e), alSym("quote"))))) {
			return xaoAstSizeSpine(alTail(xs), alCons(e, stk), acc)
		} else {
			return xaoAstSizeSpine(alTail(xs), stk, alWrap((acc + 1)))
		}
	}
}

// Count queued, unquoted lists without allocating worklist cells for their atoms.
func xaoAstSizeLoop(stk any, acc int64) int64 {
	if (stk == nil) {
		return acc
	} else {
		return xaoAstSizeSpine(alHead(stk), alTail(stk), acc)
	}
}

// Compute the AST node count of a single expression for cost and stats reporting.
func xaoAstSize(expr any) int64 {
	if (pairp(expr) && (!(alEq(alHead(expr), alSym("quote"))))) {
		return xaoAstSizeSpine(expr, nil, 0)
	} else {
		return 1
	}
}

// Sum AST node counts across a list of top-level forms.
func xaoProgAstSizeLoop(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		return xaoProgAstSizeLoop(alTail(forms), alWrap((acc + xaoAstSize(alHead(forms)))))
	}
}

// Compute total AST node count across an entire program for --stats.
func xaoProgAstSize(forms any) any {
	return xaoProgAstSizeLoop(forms, 0)
}

// f64 literals. The e-graph hash-conses leaves with `equal`, which identifies 0.0 with -0.0 (and never matches NaN), so
// a raw f64 atom would let two different literals share one e-class. Literals are therefore carried through the
// optimizer as the pure private call (%f64 "<canonical text>") -- distinct text, distinct leaf -- and turned back into
// f64 atoms by xao-fl-dec before anything is printed. No built-in law rewrites an f64 expression: every arithmetic law
// demands a proven fixnum/integer operand, and the folder only folds integer literals.
func xaoFlEnc(s any) any {
	return []any{alSym("%f64"), f64ToStr(f64(s))}
}

// Recognize the internal (%f64 "<text>") wrapper used to keep float leaves distinct in the e-graph.
func xaoFlFormP(x any) any {
	return (pairp(x) &&
		alEq(alHead(x), alSym("%f64")) &&
		pairp(alTail(x)) &&
		stringp(alHead(alTail(x))) &&
		(alTail(alTail(x)) == nil))
}

// The encoding must be unforgeable: user symbols whose name starts with "%f64" are escaped by inserting a "~" after that
// prefix ("%f64" -> "%f64~", "%f64~" -> "%f64~~", "%f64x" -> "%f64~x"), so the bare symbol %f64 (and the print-time
// sentinels %f64pinf / %f64ninf) can only ever come from the encoder itself. Escaping is injective and undone on decode.
func xaoF64PfxP(n any, k any) any {
	return (stringp(n) &&
		(alLen(n) >= k) &&
		(alAt(n, 0) == 37) &&
		(alAt(n, 1) == 102) &&
		(alAt(n, 2) == 54) &&
		(alAt(n, 3) == 52) &&
		((k == 4) || (alAt(n, 4) == 126)))
}

// Fast byte-scan helper looking for any `%f64` substring starting at `i` via `bytes-find-byte` on `'%'`.
func xaoStrHasF64PfxLoop(s any, i any, n any) any {
	if (alWrap((i + 4)) > n) {
		return nil
	} else {
		hit := bytesFindByte(s, i, 37)
		if ((hit < 0) || (alWrap((hit + 4)) > n)) {
			return nil
		} else if ((alAt(s, alWrap((hit + 1))) == 102) &&
			(alAt(s, alWrap((hit + 2))) == 54) &&
			(alAt(s, alWrap((hit + 3))) == 52)) {
			return true
		} else {
			return xaoStrHasF64PfxLoop(s, alWrap((hit + 1)), n)
		}
	}
}

// Quick pre-check for whether serialized text contains `%f64` so the print-mode float fixup pass can be skipped when absent.
func xaoStrHasF64PfxP(s any) any {
	return xaoStrHasF64PfxLoop(s, 0, alLen(s))
}

// Escape user symbols starting with "%f64" by inserting '~' so the internal float wrapper is unforgeable.
func xaoEscSym(x any) any {
	n := alStr(x)
	if alTruthy(xaoF64PfxP(n, 4)) {
		return alSym(alCat("%f64~", alSub(n, 4, alLen(n))))
	} else {
		return x
	}
}

// Undo the "%f64~" escape on user symbols when decoding ASTs back to external form.
func xaoUnescSym(x any) any {
	n := alStr(x)
	if alTruthy(xaoF64PfxP(n, 5)) {
		return alSym(alCat("%f64", alSub(n, 5, alLen(n))))
	} else {
		return x
	}
}

// Decoders. mode 1 ("compare"): real f64 atoms (inf included), symbols unescaped -- equals the compiler reader's output.
// mode 0 ("print"): +-inf become the symbols %f64pinf / %f64ninf and escaped symbols stay escaped; xao-format-out then
// prints and rewrites those tokens to the literals 1e999 / -1e999 (format-program would print a bare, unreadable inf).
func xaoFlLit(text any, mode any) any {
	if ((mode == 0) && alEqual(text, "inf")) {
		return alSym("%f64pinf")
	} else if ((mode == 0) && alEqual(text, "-inf")) {
		return alSym("%f64ninf")
	} else {
		return f64(text)
	}
}

// Check whether any element of a vector AST node requires float-wrapper decoding or `%f64~` symbol unescaping.
func xaoNeedsDecVecP(v any, i any, mode any) any {
	if (i < 0) {
		return nil
	} else if alTruthy(xaoNeedsDecLoop([]any{alAt(v, i)}, mode)) {
		return true
	} else {
		return xaoNeedsDecVecP(v, alWrap((i - 1)), mode)
	}
}

// Worklist scan checking whether an AST contains any `%f64` float wrapper (or escaped `%f64~` symbol in compare mode) so unchanged trees avoid rebuilding.
func xaoNeedsDecLoop(stk any, mode any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaoFlFormP(x)) {
			return true
		} else if pairp(x) {
			return xaoNeedsDecLoop(alCons(alHead(x), alCons(alTail(x), rem)), mode)
		} else if vecp(x) {
			if alTruthy(xaoNeedsDecVecP(x, alWrap((alLen(x) - 1)), mode)) {
				return true
			} else {
				return xaoNeedsDecLoop(rem, mode)
			}
		} else if ((mode == 1) && symbolp(x) && alTruthy(xaoF64PfxP(alStr(x), 5))) {
			return true
		} else {
			return xaoNeedsDecLoop(rem, mode)
		}
	}
}

// Decode (%f64 ...) wrappers and escaped symbols across a proper or dotted list.
func xaoFlDecList(x any, acc any, mode any) any {
	if alTruthy(xaoFlFormP(x)) {
		return xaoRevAppend(acc, xaoFlLit(alHead(alTail(x)), mode))
	} else if pairp(x) {
		return xaoFlDecList(alTail(x), alCons(xaoFlDecMCore(alHead(x), mode), acc), mode)
	} else {
		return xaoRevAppend(acc, xaoFlDecMCore(x, mode))
	}
}

// Decode (%f64 ...) wrappers and escaped symbols across every element of a vector literal.
func xaoFlDecVec(v any, i any, acc any, mode any) any {
	if (i < 0) {
		return alApply(vec, acc)
	} else {
		return xaoFlDecVec(v, alWrap((i - 1)), alCons(xaoFlDecMCore(alAt(v, i), mode), acc), mode)
	}
}

// Recursively decode `(%f64 <text>)` wrappers back into `f64` literals (or print sentinels) and unescape `%f64~` symbols in compare mode.
func xaoFlDecMCore(x any, mode any) any {
	if alTruthy(xaoFlFormP(x)) {
		return xaoFlLit(alHead(alTail(x)), mode)
	} else if pairp(x) {
		return xaoFlDecList(x, nil, mode)
	} else if vecp(x) {
		return xaoFlDecVec(x, alWrap((alLen(x) - 1)), nil, mode)
	} else if ((mode == 1) && symbolp(x)) {
		return xaoUnescSym(x)
	} else {
		return x
	}
}

// Recursively decode internal float wrappers and symbol escapes in compare (1) or print (0) mode.
func xaoFlDecM(x any, mode any) any {
	if alTruthy(xaoNeedsDecLoop([]any{x}, mode)) {
		return xaoFlDecMCore(x, mode)
	} else {
		return x
	}
}

// Decode an optimizer AST back into compiler-equivalent S-expressions with real f64 atoms.
func xaoFlDec(x any) any {
	return xaoFlDecM(x, 1)
}

// ---- print-back: format-program on the print-mode tree, then a string/|sym|-aware token rewrite ----
// Return true if a byte delimits S-expression atoms during print-back token fixup.
func xaoTokDelimP(c any) any {
	return ((c == 32) ||
		(c == 9) ||
		(c == 10) ||
		(c == 13) ||
		(c == 40) ||
		(c == 41) ||
		(c == 59) ||
		(c == 34) ||
		(c == 39) ||
		(c == 44) ||
		(c == 96))
}

// Advance past a line comment up to the terminating newline or end of text.
func xaoSkipComment(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else if (alAt(s, i) == 10) {
		return i
	} else {
		return xaoSkipComment(s, alWrap((i + 1)), n)
	}
}

// Scan forward to the next delimiter byte to isolate one printed atom token.
func xaoTokEnd(s any, i any, n any) any {
	if ((i < n) && (!(alTruthy(xaoTokDelimP(alAt(s, i)))))) {
		return xaoTokEnd(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Scan past a double-quoted string literal (honoring backslash escapes) during print-back fixup.
func xaoStrEnd(s any, i any, n any) any {
	if (i >= n) {
		return n
	} else if (alAt(s, i) == 92) {
		return xaoStrEnd(s, alWrap((i + 2)), n)
	} else if (alAt(s, i) == 34) {
		return alWrap((i + 1))
	} else {
		return xaoStrEnd(s, alWrap((i + 1)), n)
	}
}

// Scan past a |...| bar-quoted symbol (honoring backslash escapes), returning -1 if unterminated.
func xaoBarEnd(s any, i any, n any) any {
	if (i >= n) {
		return -1
	} else if (alAt(s, i) == 92) {
		return xaoBarEnd(s, alWrap((i + 2)), n)
	} else if (alAt(s, i) == 124) {
		return alWrap((i + 1))
	} else {
		return xaoBarEnd(s, alWrap((i + 1)), n)
	}
}

// Rewrite print-mode inf sentinels to readable 1e999/-1e999 literals and unescape %f64~ atoms.
func xaoRewriteAtom(tok any) any {
	if alEqual(tok, "%f64pinf") {
		return "1e999"
	} else if alEqual(tok, "%f64ninf") {
		return "-1e999"
	} else if alTruthy(xaoF64PfxP(tok, 5)) {
		return alCat("%f64", alSub(tok, 5, alLen(tok)))
	} else {
		return tok
	}
}

// Append the pending unmodified source slice followed by a rewritten token into the string-builder accumulator.
func xaoFixupFlush(s any, start any, end any, repl any, acc any) any {
	acc1 := func() any { if (end > start) { return alCons(alSub(s, start, end), acc) }; return acc }()
	return alCons(repl, acc1)
}

// String- and |sym|-aware post-pass rewriting print-mode float sentinels without altering literal text.
func xaoFixupLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (start == 0)) {
			return s
		} else {
			acc1 := func() any { if (start < n) { return alCons(alSub(s, start, n), acc) }; return acc }()
			return bytesConcat(reverse(acc1))
		}
	} else {
		c := alAt(s, i)
		if (c == 34) {
			return xaoFixupLoop(s, xaoStrEnd(s, alWrap((i + 1)), n), n, start, acc)
		} else if (c == 59) {
			return xaoFixupLoop(s, xaoSkipComment(s, alWrap((i + 1)), n), n, start, acc)
		} else if (c == 124) {
			e := xaoBarEnd(s, alWrap((i + 1)), n)
			if (e < 0) {
				return xaoFixupLoop(s, n, n, start, acc)
			} else if ((alWrap((e - i)) >= 7) &&
				(alAt(s, alWrap((i + 1))) == 37) &&
				(alAt(s, alWrap((i + 2))) == 102) &&
				(alAt(s, alWrap((i + 3))) == 54) &&
				(alAt(s, alWrap((i + 4))) == 52) &&
				(alAt(s, alWrap((i + 5))) == 126)) {
				repl := alCat("|%f64", alSub(s, alWrap((i + 6)), alWrap((e - 1))), "|")
				return xaoFixupLoop(s, e, n, e, xaoFixupFlush(s, start, i, repl, acc))
			} else {
				return xaoFixupLoop(s, e, n, start, acc)
			}
		} else if alTruthy(xaoTokDelimP(c)) {
			return xaoFixupLoop(s, alWrap((i + 1)), n, start, acc)
		} else if (c == 37) {
			e := xaoTokEnd(s, i, n)
			tok := alSub(s, i, e)
			rtok := xaoRewriteAtom(tok)
			if alEq(rtok, tok) {
				return xaoFixupLoop(s, e, n, start, acc)
			} else {
				return xaoFixupLoop(s, e, n, e, xaoFixupFlush(s, start, i, rtok, acc))
			}
		} else {
			return xaoFixupLoop(s, xaoTokEnd(s, i, n), n, start, acc)
		}
	}
}

// Render optimized AST forms to readable Alien source with exact f64 and escaped-symbol round-tripping.
func xaoFormatOut(forms any) any {
	txt := formatProgram(xaoFlDecM(forms, 0))
	if alTruthy(xaoStrHasF64PfxP(txt)) {
		return xaoFixupLoop(txt, 0, alLen(txt), 0, nil)
	} else {
		return txt
	}
}

// Reader: the compiler's own builtin parse-lisp (authoritative: |...| symbols, strings, comments, #( ), quotes, dots and
// f64 literals all tokenize exactly as the compiler does). f64 atoms are then carried as (%f64 "text") leaves (see above).
func xaoNeedsEncVecP(v any, i any, checkSym any) any {
	if (i < 0) {
		return nil
	} else if alTruthy(xaoNeedsEncLoop([]any{alAt(v, i)}, checkSym)) {
		return true
	} else {
		return xaoNeedsEncVecP(v, alWrap((i - 1)), checkSym)
	}
}

// Worklist scan checking whether an AST contains any `f64` value (or `%f64`-prefixed symbol when `check-sym` is set) so float-free trees skip encoding.
func xaoNeedsEncLoop(stk any, checkSym any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if pairp(x) {
			return xaoNeedsEncLoop(alCons(alHead(x), alCons(alTail(x), rem)), checkSym)
		} else if f64p(x) {
			return true
		} else if (alTruthy(checkSym) && symbolp(x)) {
			if alTruthy(xaoF64PfxP(alStr(x), 4)) {
				return true
			} else {
				return xaoNeedsEncLoop(rem, checkSym)
			}
		} else if vecp(x) {
			if alTruthy(xaoNeedsEncVecP(x, alWrap((alLen(x) - 1)), checkSym)) {
				return true
			} else {
				return xaoNeedsEncLoop(rem, checkSym)
			}
		} else {
			return xaoNeedsEncLoop(rem, checkSym)
		}
	}
}

// Encode raw f64 atoms and %f64-prefixed symbols across proper and dotted lists after parsing.
func xaoEncList(x any, acc any) any {
	if pairp(x) {
		return xaoEncList(alTail(x), alCons(xaoEncCore(alHead(x)), acc))
	} else {
		return xaoRevAppend(acc, func() any { if f64p(x) { return xaoFlEnc(x) }; return xaoEncCore(x) }())
	}
}

// Encode raw f64 atoms and %f64-prefixed symbols across every element of a parsed vector.
func xaoEncVec(v any, i any, acc any) any {
	if (i < 0) {
		return alApply(vec, acc)
	} else {
		return xaoEncVec(v, alWrap((i - 1)), alCons(xaoEncCore(alAt(v, i)), acc))
	}
}

// Recursively wrap `f64` literals as `(%f64 <text>)` and escape `%f64`-prefixed user symbols so floats stay exact and unforgeable in the e-graph.
func xaoEncCore(x any) any {
	if pairp(x) {
		return xaoEncList(x, nil)
	} else if vecp(x) {
		return xaoEncVec(x, alWrap((alLen(x) - 1)), nil)
	} else if f64p(x) {
		return []any{alSym("%f64"), f64ToStr(x)}
	} else if symbolp(x) {
		return xaoEscSym(x)
	} else {
		return x
	}
}

// Encode an AST for e-graph rewriting only when a fast pre-scan finds floats or (if `check-sym`) `%f64`-prefixed symbols.
func xaoEncWithHint(x any, checkSym any) any {
	if alTruthy(xaoNeedsEncLoop([]any{x}, checkSym)) {
		return xaoEncCore(x)
	} else {
		return x
	}
}

// Walk parsed S-expressions to wrap f64 atoms in (%f64 text) and escape colliding %f64 symbols.
func xaoEnc(x any) any {
	return xaoEncWithHint(x, true)
}

// Unquoted dotted code (a . b) is not a program the optimizer can walk: return the first offending form, else nil.
func xaoProperListP(l any) any {
	if (l == nil) {
		return true
	} else if pairp(l) {
		return xaoProperListP(alTail(l))
	} else {
		return nil
	}
}

// Push the elements of a list onto the improper-check worklist as (form . qq-depth) items.
func xaoImproperPush(xs any, d int64, stk any) any {
	if pairp(xs) {
		return xaoImproperPush(alTail(xs), d, alCons(alCons(alHead(xs), d), stk))
	} else {
		return stk
	}
}

// Push the elements of a vector (quasiquote templates evaluate unquotes inside #(...)) at qq depth d.
func xaoImproperPushVec(v any, i int64, d int64, stk any) any {
	if (i < 0) {
		return stk
	} else {
		return xaoImproperPushVec(v, alWrap((i - 1)), d, alCons(alCons(alAt(v, i), d), stk))
	}
}

// True when a code list spine is proper and does not end in an encoded dotted float tail (the reader's (a . 1.5)).
func xaoCodeSpineOkP(l any) bool {
	if (l == nil) {
		return true
	} else if (!pairp(l)) {
		return nil
	} else if alTruthy(xaoFlFormP(l)) {
		return nil
	} else {
		return xaoCodeSpineOkP(alTail(l))
	}
}

// Accept a defmacro parameter list that is proper or ends in a dotted rest symbol `(a . rest)`, as the compiler does
// (an encoded dotted float tail `(a . 1.5)` is not a rest symbol).
func xaoMacroParamsOkP(ps any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(xaoFlFormP(ps)) {
		return nil
	} else if pairp(ps) {
		return xaoMacroParamsOkP(alTail(ps))
	} else {
		return (symbolp(ps) && (!(alEq(ps, true))))
	}
}

// Push case/match/recv-match clauses as code while skipping their data slots (case keys, match patterns); a
// recv-match `((:after ms) ...)` head is code. Returns the new worklist, or (nil . clause) for a malformed clause.
func xaoImproperPushClauses(cls any, kind AlSym, stk any) any {
	if (!pairp(cls)) {
		return alCons(true, stk)
	} else if (!pairp(alHead(cls))) {
		return xaoImproperPushClauses(alTail(cls), kind, stk)
	} else {
		cl := alHead(cls)
		afterP := (alEq(kind, alSym("recv-match")) &&
			pairp(alHead(cl)) &&
			symbolp(alHead(alHead(cl))) &&
			alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after"))
		if (!alTruthy(xaoCodeSpineOkP(cl))) {
			return alCons(nil, cl)
		} else {
			return xaoImproperPushClauses(
				alTail(cls),
				kind,
				xaoImproperPush(func() any { if alTruthy(afterP) { return cl }; return alTail(cl) }(), 0, stk),
			)
		}
	}
}

// Check one quasiquote template node at depth d >= 1: dotted data is fine, (unquote x) at depth 1 is code again.
func xaoImproperQq(x any, d int64, rest any, macros any) any {
	hd := alHead(x)
	if alEq(hd, alSym("quasiquote")) {
		if alTruthy(xaoCodeSpineOkP(alTail(x))) {
			return xaoImproperLoop(xaoImproperPush(alTail(x), alWrap((d + 1)), rest), macros)
		} else {
			return x
		}
	} else if (alEq(hd, alSym("unquote")) || alEq(hd, alSym("unquote-splicing"))) {
		if alTruthy(xaoCodeSpineOkP(alTail(x))) {
			return xaoImproperLoop(xaoImproperPush(alTail(x), alWrap((d - 1)), rest), macros)
		} else {
			return x
		}
	} else {
		return xaoImproperLoop(alCons(alCons(alHead(x), d), alCons(alCons(alTail(x), d), rest)), macros)
	}
}

// Iterative worklist of (form . qq-depth) items: depth 0 is code where dotted lists are rejected, depth > 0 is
// quasiquote template data (dotted allowed). Data slots are skipped: quote, case keys, match patterns, defmacro rest
// params and the arguments of calls headed by a name in `macros`.
func xaoImproperLoop(stack any, macros any) any {
	if (stack == nil) {
		return nil
	} else {
		it := alHead(stack)
		x := alHead(it)
		d := alTail(it)
		rest := alTail(stack)
		if vecp(x) {
			return xaoImproperLoop(
				func() any { if (d > 0) { return xaoImproperPushVec(x, alWrap((alLen(x) - 1)), d, rest) }; return rest }(),
				macros,
			)
		} else if (!pairp(x)) {
			return xaoImproperLoop(rest, macros)
		} else if alTruthy(xaoFlFormP(x)) {
			return xaoImproperLoop(rest, macros)
		} else if (d > 0) {
			return xaoImproperQq(x, d, rest, macros)
		} else if alEq(alHead(x), alSym("quote")) {
			if alTruthy(xaoCodeSpineOkP(alTail(x))) {
				return xaoImproperLoop(rest, macros)
			} else {
				return x
			}
		} else if alEq(alHead(x), alSym("quasiquote")) {
			return xaoImproperQq(x, 0, rest, macros)
		} else if (alEq(alHead(x), alSym("defmacro")) &&
			alTruthy(xaoCodeSpineOkP(x)) &&
			pairp(alTail(x)) &&
			pairp(alTail(alTail(x)))) {
			if alTruthy(xaoMacroParamsOkP(nth(2, x))) {
				return xaoImproperLoop(xaoImproperPush(alTail(alTail(alTail(x))), 0, rest), macros)
			} else {
				return nth(2, x)
			}
		} else if (alEq(alHead(x), alSym("case")) ||
			alEq(alHead(x), alSym("match")) ||
			alEq(alHead(x), alSym("recv-match"))) {
			if (!alTruthy(xaoCodeSpineOkP(x))) {
				return x
			} else {
				recv := alEq(alHead(x), alSym("recv-match"))
				stk1 := func() any { if ((!alTruthy(recv)) && pairp(alTail(x))) { return alCons(alCons(alHead(alTail(x)), 0), rest) }; return rest }()
				pc := xaoImproperPushClauses(
					func() any {
						if alTruthy(recv) {
							return alTail(x)
						} else if pairp(alTail(x)) {
							return alTail(alTail(x))
						} else {
							return nil
						}
					}(),
					alHead(x),
					stk1,
				)
				if alTruthy(alHead(pc)) {
					return xaoImproperLoop(alTail(pc), macros)
				} else {
					return alTail(pc)
				}
			}
		} else if (symbolp(alHead(x)) && alTruthy(xaoReaderMacroP(alHead(x), macros))) {
			if alTruthy(xaoCodeSpineOkP(x)) {
				return xaoImproperLoop(rest, macros)
			} else {
				return x
			}
		} else {
			return xaoImproperWalk(x, rest, x, macros)
		}
	}
}

// Traverse one code list spine looking for a non-nil dotted tail outside quote.
func xaoImproperWalk(l any, rest any, whole any, macros any) any {
	if pairp(l) {
		if alTruthy(xaoFlFormP(l)) {
			return whole
		} else {
			return xaoImproperWalk(alTail(l), alCons(alCons(alHead(l), 0), rest), whole, macros)
		}
	} else if (l == nil) {
		return xaoImproperLoop(rest, macros)
	} else {
		return whole
	}
}

// Return the first improper (dotted) code form in a program treating calls to `macros` as data, or nil if none.
func xaoImproperCodeM(forms []any, macros any) any {
	return xaoImproperLoop(xaoImproperPush(forms, 0, nil), macros)
}

// Return the first unquoted improper (dotted) code form in a program (no macro knowledge), or nil if none.
func xaoImproperCode(forms any) any {
	return xaoImproperCodeM(forms, map[any]any{})
}

// the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
func xaoLcFirst(msg any) any {
	if (stringp(msg) && (alLen(msg) > 0)) {
		return alCat(stringDowncase(alSub(msg, 0, 1)), alSub(msg, 1, alLen(msg)))
	} else {
		return msg
	}
}

// Parse Alien source via pure builtin try-parse-lisp and encode f64 leaves for the e-graph.
func xaoParseLisp(src string) struct{ Head bool; Tail any } {
	r := tryParseLisp(src)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alCons(true, xaoEncWithHint(alAt(r, 1), (bytesFindByte(src, 0, 37) >= 0)))
	} else {
		return alCons(nil, xaoLcFirst(alAt(r, 1)))
	}
}

// Thread-last (->>) step heads the compiler's xa-mac-thread-bad-head-p rejects (One Reader parity; a bound `t` is a
// valid step, only `nil` is refused separately).
func xaoThreadBadHeadP(hn string) bool {
	return (alEqual(hn, "quote") ||
		alEqual(hn, "__xa_vec_lit") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "module") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "defvar") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "map") ||
		alEqual(hn, "->>") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "defmacro"))
}

// Validate ->> steps across a list of expressions, returning the first error string or nil.
func xaoCheckThreadList(xs any, macros any) any {
	if (xs == nil) {
		return nil
	} else {
		err := xaoCheckThreadExpr(alHead(xs), macros)
		if (err == nil) {
			return xaoCheckThreadList(alTail(xs), macros)
		} else {
			return err
		}
	}
}

// Validate ->> steps inside unquoted expressions nested within a quasiquoted vector literal.
func xaoCheckThreadQqVec(v any, i int64, n int64, depth int64, macros any) any {
	if (i >= n) {
		return nil
	} else {
		err := xaoCheckThreadQq(alAt(v, i), depth, macros)
		if (err == nil) {
			return xaoCheckThreadQqVec(v, alWrap((i + 1)), n, depth, macros)
		} else {
			return err
		}
	}
}

// Validate ->> steps inside unquoted expressions nested within a quasiquoted list.
func xaoCheckThreadQqList(xs any, depth int64, macros any) any {
	if (xs == nil) {
		return nil
	} else {
		err := xaoCheckThreadQq(alHead(xs), depth, macros)
		if (err == nil) {
			return xaoCheckThreadQqList(alTail(xs), depth, macros)
		} else {
			return err
		}
	}
}

// Track quasiquote nesting depth and validate ->> forms only when unquoted back to depth 0.
func xaoCheckThreadQq(e any, depth int64, macros any) any {
	if vecp(e) {
		return xaoCheckThreadQqVec(e, 0, alLen(e), depth, macros)
	} else if (!pairp(e)) {
		return nil
	} else if alTruthy(xaoFlFormP(e)) {
		return nil
	} else if (symbolp(alHead(e)) && alEq(alHead(e), alSym("quasiquote"))) {
		if alTruthy(xaoProperListP(alTail(e))) {
			return xaoCheckThreadQqList(alTail(e), alWrap((depth + 1)), macros)
		} else {
			return nil
		}
	} else if (symbolp(alHead(e)) &&
		(alEq(alHead(e), alSym("unquote")) || alEq(alHead(e), alSym("unquote-splicing")))) {
		if alTruthy(xaoProperListP(alTail(e))) {
			if (depth <= 1) {
				return xaoCheckThreadList(alTail(e), macros)
			} else {
				return xaoCheckThreadQqList(alTail(e), alWrap((depth - 1)), macros)
			}
		} else {
			return nil
		}
	} else {
		err := xaoCheckThreadQq(alHead(e), depth, macros)
		if (err == nil) {
			return xaoCheckThreadQq(alTail(e), depth, macros)
		} else {
			return err
		}
	}
}

// Validate every pipeline step of a ->> form against forbidden heads and malformed step shapes. The compiler never
// macro-expands a step head, so step arguments are code even when the head names a macro.
func xaoCheckThreadSteps(steps any, macros any) any {
	if (steps == nil) {
		return nil
	} else {
		st := alHead(steps)
		if symbolp(st) {
			if ((st == nil) || alTruthy(xaoThreadBadHeadP(stringDowncase(alStr(st))))) {
				return alCat("Invalid ->> step: ", formatSexp(xaoFlDec(st)))
			} else {
				return xaoCheckThreadSteps(alTail(steps), macros)
			}
		} else if (pairp(st) && (!alTruthy(xaoFlFormP(st))) && alTruthy(xaoProperListP(st))) {
			shd := alHead(st)
			if ((pairp(shd) && (!alTruthy(xaoFlFormP(shd)))) ||
				(symbolp(shd) && (!(shd == nil)) && (!alTruthy(xaoThreadBadHeadP(stringDowncase(alStr(shd))))))) {
				err := xaoCheckThreadList(st, macros)
				if (err == nil) {
					return xaoCheckThreadSteps(alTail(steps), macros)
				} else {
					return err
				}
			} else {
				return alCat("Invalid ->> step: ", formatSexp(xaoFlDec(st)))
			}
		} else {
			return alCat("Invalid ->> step: ", formatSexp(xaoFlDec(st)))
		}
	}
}

// Validate ->> steps in the RHS expressions of let/let*/par-let bindings.
func xaoCheckThreadBnds(bnds any, macros any) any {
	if (bnds == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if (pairp(b) && alTruthy(xaoProperListP(b)) && (xaoProperListLen(b) == 2)) {
			err := xaoCheckThreadExpr(alHead(alTail(b)), macros)
			if (err == nil) {
				return xaoCheckThreadBnds(alTail(bnds), macros)
			} else {
				return err
			}
		} else {
			return xaoCheckThreadBnds(alTail(bnds), macros)
		}
	}
}

// Validate ->> steps across all clauses of a cond form.
func xaoCheckThreadCond(cls any, macros any) any {
	if (cls == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaoProperListP(cl))) {
			err := xaoCheckThreadList(cl, macros)
			if (err == nil) {
				return xaoCheckThreadCond(alTail(cls), macros)
			} else {
				return err
			}
		} else {
			return xaoCheckThreadCond(alTail(cls), macros)
		}
	}
}

// Validate ->> steps across case branch bodies while skipping match key lists.
func xaoCheckThreadCase(cls any, macros any) any {
	if (cls == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaoProperListP(cl))) {
			err := xaoCheckThreadList(alTail(cl), macros)
			if (err == nil) {
				return xaoCheckThreadCase(alTail(cls), macros)
			} else {
				return err
			}
		} else {
			return xaoCheckThreadCase(alTail(cls), macros)
		}
	}
}

// Validate ->> steps across match :when guards and clause bodies while skipping patterns.
func xaoCheckThreadMatch(cls any, macros any) any {
	if (cls == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl))) {
			rest := alTail(cl)
			if (symbolp(alHead(rest)) &&
				alEqual(stringDowncase(alStr(alHead(rest))), ":when") &&
				pairp(alTail(rest)) &&
				pairp(alTail(alTail(rest)))) {
				err := xaoCheckThreadExpr(alHead(alTail(rest)), macros)
				if (err == nil) {
					err2 := xaoCheckThreadList(alTail(alTail(rest)), macros)
					if (err2 == nil) {
						return xaoCheckThreadMatch(alTail(cls), macros)
					} else {
						return err2
					}
				} else {
					return err
				}
			} else {
				err := xaoCheckThreadList(rest, macros)
				if (err == nil) {
					return xaoCheckThreadMatch(alTail(cls), macros)
				} else {
					return err
				}
			}
		} else {
			return xaoCheckThreadMatch(alTail(cls), macros)
		}
	}
}

// Validate ->> steps across recv-match timeout expressions, :when guards, and branch bodies.
func xaoCheckThreadRecv(cls any, macros any) any {
	if (cls == nil) {
		return nil
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xaoProperListP(cl)))) {
			return xaoCheckThreadRecv(alTail(cls), macros)
		} else if (pairp(alHead(cl)) &&
			symbolp(alHead(alHead(cl))) &&
			alTruthy(func() any {
				kw := stringDowncase(alStr(alHead(alHead(cl))))
				return (alEqual(kw, ":after") || alEqual(kw, ":timeout"))
			}())) {
			err := func() any { if pairp(alTail(alHead(cl))) { return xaoCheckThreadExpr(alHead(alTail(alHead(cl))), macros) }; return nil }()
			if (err == nil) {
				err2 := xaoCheckThreadList(alTail(cl), macros)
				if (err2 == nil) {
					return xaoCheckThreadRecv(alTail(cls), macros)
				} else {
					return err2
				}
			} else {
				return err
			}
		} else {
			err := xaoCheckThreadMatch([]any{cl}, macros)
			if (err == nil) {
				return xaoCheckThreadRecv(alTail(cls), macros)
			} else {
				return err
			}
		}
	}
}

// Validate ->> forms recursively within an expression, respecting quoting and special binding forms; the
// arguments of a known macro call are unevaluated syntax handed to the macro, so they are never checked.
func xaoCheckThreadExpr(expr any, macros any) any {
	if (!pairp(expr)) {
		return nil
	} else if alTruthy(xaoFlFormP(expr)) {
		return nil
	} else if (!alTruthy(xaoProperListP(expr))) {
		return nil
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return xaoCheckThreadList(expr, macros)
		} else if alTruthy(xaoReaderMacroP(hd, macros)) {
			return nil
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return nil
			} else if alEqual(hn, "quasiquote") {
				if pairp(args) {
					return xaoCheckThreadQq(alHead(args), 1, macros)
				} else {
					return nil
				}
			} else if alEqual(hn, "->>") {
				if (args == nil) {
					return "Syntax error: ->> requires at least 1 argument"
				} else {
					err := xaoCheckThreadExpr(alHead(args), macros)
					if (err == nil) {
						return xaoCheckThreadSteps(alTail(args), macros)
					} else {
						return err
					}
				}
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				pairp(args) &&
				alTruthy(xaoProperListP(alHead(args)))) {
				err := xaoCheckThreadBnds(alHead(args), macros)
				if (err == nil) {
					return xaoCheckThreadList(alTail(args), macros)
				} else {
					return err
				}
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) && pairp(args) && pairp(alTail(args))) {
				err := xaoCheckThreadExpr(alHead(alTail(args)), macros)
				if (err == nil) {
					return xaoCheckThreadList(alTail(alTail(args)), macros)
				} else {
					return err
				}
			} else if (alEqual(hn, "lambda") && pairp(args)) {
				rest := alTail(args)
				if (pairp(rest) &&
					symbolp(alHead(rest)) &&
					alEqual(stringDowncase(alStr(alHead(rest))), "->") &&
					pairp(alTail(rest)) &&
					pairp(alTail(alTail(rest)))) {
					return xaoCheckThreadList(alTail(alTail(rest)), macros)
				} else {
					return xaoCheckThreadList(rest, macros)
				}
			} else if alEqual(hn, "cond") {
				return xaoCheckThreadCond(args, macros)
			} else if (alEqual(hn, "case") && pairp(args)) {
				err := xaoCheckThreadExpr(alHead(args), macros)
				if (err == nil) {
					return xaoCheckThreadCase(alTail(args), macros)
				} else {
					return err
				}
			} else if (alEqual(hn, "match") && pairp(args)) {
				err := xaoCheckThreadExpr(alHead(args), macros)
				if (err == nil) {
					return xaoCheckThreadMatch(alTail(args), macros)
				} else {
					return err
				}
			} else if alEqual(hn, "recv-match") {
				return xaoCheckThreadRecv(args, macros)
			} else {
				return xaoCheckThreadList(args, macros)
			}
		}
	}
}

// Validate ->> steps inside inline parameter refinement predicates.
func xaoCheckThreadParams(ps any, macros any) any {
	if (ps == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) && alTruthy(xaoProperListP(p)) && (xaoProperListLen(p) == 3)) {
			err := xaoCheckThreadExpr(nth(2, p), macros)
			if (err == nil) {
				return xaoCheckThreadParams(alTail(ps), macros)
			} else {
				return err
			}
		} else {
			return xaoCheckThreadParams(alTail(ps), macros)
		}
	}
}

// Validate ->> steps in a defun tail with in-scope type/effect params: at most one `-> ret` (its refinement predicate
// checked) and one capability slot are skipped exactly like xao-split-def-parts, then the whole remaining tail is code.
func xaoCheckThreadDefRestWithEff(rest any, tpset any, epset any, macros any) any {
	hasRet := (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(stringDowncase(alStr(alHead(rest))), "->") &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest))))
	pred := func() any { if alTruthy(hasRet) { return alTail(xaoSplitRetRefinementWithEff(alHead(alTail(rest)), tpset, epset)) }; return nil }()
	err0 := func() any { if (pred == nil) { return nil }; return xaoCheckThreadExpr(pred, macros) }()
	rem0 := func() any { if alTruthy(hasRet) { return alTail(alTail(rest)) }; return rest }()
	rem1 := func() any { if (pairp(rem0) && pairp(alTail(rem0)) && alTruthy(xaoCapSlotP(alHead(rem0)))) { return alTail(rem0) }; return rem0 }()
	if (err0 == nil) {
		return xaoCheckThreadList(rem1, macros)
	} else {
		return err0
	}
}

// Validate ->> steps in a defun tail without enclosing effect parameters.
func xaoCheckThreadDefRestWith(rest any, tpset any, macros any) any {
	return xaoCheckThreadDefRestWithEff(rest, tpset, nil, macros)
}

// Validate ->> steps across all top-level and module forms, skipping type/struct/data/import/export declarations
// and the unevaluated arguments of calls to the known macros in `macros`.
func xaoCheckThreadTop(forms any, macros any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		err := func() any {
			if ((!pairp(f)) || (!alTruthy(xaoProperListP(f))) || (!symbolp(alHead(f)))) {
				return xaoCheckThreadExpr(f, macros)
			} else {
				hn := stringDowncase(alStr(alHead(f)))
				if (alEqual(hn, "struct") ||
					alEqual(hn, "defstruct") ||
					alEqual(hn, "data") ||
					alEqual(hn, "type") ||
					alEqual(hn, "import") ||
					alEqual(hn, "export")) {
					return nil
				} else if (alEqual(hn, "module") && pairp(alTail(f))) {
					return xaoCheckThreadTop(alTail(alTail(f)), macros)
				} else if ((alEqual(hn, "def") ||
						alEqual(hn, "defun") ||
						alEqual(hn, "def-") ||
						alEqual(hn, "defun-local")) &&
					(xaoProperListLen(f) >= 4) &&
					alTruthy(xaoFnHdrValidP(alHead(alTail(f)))) &&
					alTruthy(xaoProperListP(nth(2, f)))) {
					tpset := xaoTparamsSet(xaoFnHdrTparams(alHead(alTail(f))), map[any]any{})
					epset := xaoEparamsSet(xaoFnHdrEparams(alHead(alTail(f))), map[any]any{})
					pe := xaoCheckThreadParams(nth(2, f), macros)
					if (pe == nil) {
						return xaoCheckThreadDefRestWithEff(alTail(alTail(alTail(f))), tpset, epset, macros)
					} else {
						return pe
					}
				} else if (alEqual(hn, "defmacro") && (xaoProperListLen(f) >= 4)) {
					return xaoCheckThreadList(alTail(alTail(alTail(f))), macros)
				} else if ((alEqual(hn, "law") || alEqual(hn, "bidi-law") || alEqual(hn, "verify-theorem")) &&
					(xaoProperListLen(f) >= 5)) {
					return xaoCheckThreadList(alTail(alTail(alTail(f))), macros)
				} else if (alEqual(hn, "defvar") && (xaoProperListLen(f) == 3)) {
					return xaoCheckThreadExpr(nth(2, f), macros)
				} else {
					return xaoCheckThreadExpr(f, macros)
				}
			}
		}()
		if (err == nil) {
			return xaoCheckThreadTop(alTail(forms), macros)
		} else {
			return err
		}
	}
}

// Clean error message for the first improper (dotted) code form found by xao-improper-code-m.
func xaoImproperMsg(bad any) string {
	if (pairp(bad) && alEq(alHead(bad), alSym("quote"))) {
		return "malformed quote: improper argument list"
	} else {
		return alCat("improper (dotted) list outside quote: ", formatSexp(xaoFlDec(bad)))
	}
}

// The lenient reader treats every non-reserved symbol in the input as a possible macro head.
// Check that case on demand rather than collecting, sorting and filtering the whole symbol set.
func xaoReaderMacroP(hd any, macros any) bool {
	if (macros == nil) {
		return ((!(hd == nil)) && (!alTruthy(xaoMacroReservedP(hd))))
	} else {
		return alHas(macros, hd)
	}
}

// Reader core: builtin parse plus a first, lenient dotted-code check (any non-reserved head may be a macro, so only
// special-form structure is checked), enough for import resolution to walk the forms safely.
func xaoParseProgramRaw(src string) struct{ Head bool; Tail any } {
	r := xaoParseLisp(src)
	if (alHead(r) == nil) {
		return r
	} else {
		bad := xaoImproperCodeM(alTail(r), nil)
		if (bad == nil) {
			return r
		} else {
			return alCons(nil, xaoImproperMsg(bad))
		}
	}
}

// Names the compiler refuses as defmacro names (xa-umac-reserved-p), so a call headed by one is never a macro call.
func xaoMacroReservedP(s any) bool {
	hn := stringDowncase(alStr(s))
	n := alLen(hn)
	return (alEqual(hn, "nil") ||
		alEqual(hn, "t") ||
		alEqual(hn, "quote") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "defmacro") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "module") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "law") ||
		alEqual(hn, "bidi-law") ||
		alEqual(hn, "verify-theorem") ||
		alEqual(hn, "requires") ||
		alEqual(hn, "ensures") ||
		alEqual(hn, "decreases") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "defvar") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "map") ||
		alEqual(hn, "->>") ||
		((n >= 5) && alEqual(alSub(hn, 0, 5), "__xa_")) ||
		((n >= 6) && alEqual(alSub(hn, 0, 6), "__xam_")) ||
		((n >= 7) && alEqual(alSub(hn, 0, 7), "xa-std-")))
}

// Post-resolution source checks (dotted code, then ->> shapes) outside macro-call arguments; returns an error or nil.
// When the guard keeps the program verbatim (unresolved import, external or local strict mode) any non-reserved head
// may be an unseen macro, so only special-form structure is checked.
func xaoCheckRes(forms []any, src string, res []any) any {
	sc := xaoMgScanToplevel(forms, nil, alAt(res, 0))
	fc := alOr(alAt(res, 1), func() any { return alOr(alAt(res, 4), func() any { return alHead(sc) }) })
	macros := func() any { if alTruthy(fc) { return nil }; return alTail(sc) }()
	bad := func() any { if alTruthy(fc) { return nil }; return xaoImproperCodeM(forms, macros) }()
	if (!(bad == nil)) {
		return xaoImproperMsg(bad)
	} else if (!(alTruthy(xaoStrContainsP(src, ">>")) || alTruthy(xaoStrContainsP(src, "|")))) {
		return nil
	} else {
		return xaoCheckThreadTop(forms, macros)
	}
}

// Program reader: like xao-parse-lisp, but unquoted dotted code and malformed ->> are clean errors. File-system
// free: in-file macros are known and any import counts as unresolved (the CLI uses xao-parse-program-file).
func xaoParseProgram(src string) struct{ Head bool; Tail any } {
	r := xaoParseProgramRaw(src)
	if (alHead(r) == nil) {
		return r
	} else {
		forms := alTail(r)
		res := []any{
			xaoMgCollect(forms, nil, nil, map[any]any{}),
			(!(xaoMgImports(forms, nil) == nil)),
			nil,
			nil,
			nil,
		}
		err := xaoCheckRes(forms, src, res)
		if (err == nil) {
			return r
		} else {
			return alCons(nil, err)
		}
	}
}

// Conservative pure (non-effectful) allowlist: ops with no side effects,
// I/O, actor, JIT, or mutation. Totality / trap-freedom is tracked separately
// by xao-total-expr-p so partial pure ops (car, f32-vec-ref, *-get-or,
// list-head-or, try-parse-lisp, etc.) are never dropped or reordered across traps.
func xaoPureOpP(sym any) any {
	__xar_case_k := sym
	switch __xar_case_k {
	case alSym("+"):
		return true
	case alSym("-"):
		return true
	case alSym("*"):
		return true
	case alSym("fx+"):
		return true
	case alSym("fx-"):
		return true
	case alSym("fx*"):
		return true
	case alSym("fxand"):
		return true
	case alSym("fxor"):
		return true
	case alSym("fxxor"):
		return true
	case alSym("fxshl"):
		return true
	case alSym("fxshr"):
		return true
	case alSym("fx<"):
		return true
	case alSym("fx>"):
		return true
	case alSym("fx<="):
		return true
	case alSym("fx>="):
		return true
	case alSym("fx="):
		return true
	case alSym("<"):
		return true
	case alSym(">"):
		return true
	case alSym("<="):
		return true
	case alSym(">="):
		return true
	case alSym("="):
		return true
	case alSym("eq"):
		return true
	case alSym("equal"):
		return true
	case alSym("not"):
		return true
	case alSym("null"):
		return true
	case alSym("pairp"):
		return true
	case alSym("numberp"):
		return true
	case alSym("stringp"):
		return true
	case alSym("symbolp"):
		return true
	case alSym("vecp"):
		return true
	case alSym("mapp"):
		return true
	case alSym("pidp"):
		return true
	case alSym("cons"):
		return true
	case alSym("list"):
		return true
	case alSym("vec"):
		return true
	case alSym("car"):
		return true
	case alSym("cdr"):
		return true
	case alSym("len"):
		return true
	case alSym("length"):
		return true
	case alSym("string-length"):
		return true
	case alSym("vec-len"):
		return true
	case alSym("map-len"):
		return true
	case alSym("map-get-or"):
		return true
	case alSym("get-or"):
		return true
	case alSym("vec-get-or"):
		return true
	case alSym("pvec-get-or"):
		return true
	case alSym("list-head-or"):
		return true
	case alSym("try-parse-lisp"):
		return true
	case alSym("f64"):
		return true
	case alSym("%f64"):
		return true
	case alSym("f64+"):
		return true
	case alSym("f64-"):
		return true
	case alSym("f64*"):
		return true
	case alSym("f64<"):
		return true
	case alSym("f64>"):
		return true
	case alSym("f64="):
		return true
	case alSym("f32-vec-make"):
		return true
	case alSym("f32-vec-from-list"):
		return true
	case alSym("f32-vecp"):
		return true
	case alSym("f64-vecp"):
		return true
	case alSym("f32-vec-len"):
		return true
	case alSym("f32-vec-ref"):
		return true
	case alSym("f32-vec-set"):
		return true
	case alSym("f32-vec-dot"):
		return true
	case alSym("f32-vec-add"):
		return true
	case alSym("f32-vec-scale"):
		return true
	case alSym("f32-vec-sum"):
		return true
	case alSym("i32-vec-make"):
		return true
	case alSym("i32-vec-from-list"):
		return true
	case alSym("i32-vecp"):
		return true
	case alSym("i32-vec-len"):
		return true
	case alSym("i32-vec-ref"):
		return true
	case alSym("i32-vec-set"):
		return true
	case alSym("i32-vec-add"):
		return true
	case alSym("i32-vec-dot"):
		return true
	case alSym("i32-vec-sum"):
		return true
	case alSym("u8-vec-make"):
		return true
	case alSym("u8-vec-from-list"):
		return true
	case alSym("u8-vecp"):
		return true
	case alSym("u8-vec-len"):
		return true
	case alSym("u8-vec-ref"):
		return true
	case alSym("u8-vec-set"):
		return true
	case alSym("u8-vec-find"):
		return true
	case alSym("u8-vec-sum"):
		return true
	default:
		return nil
	}
}

// Return true if a symbol starts with '!' (capability tag or linear type sigil).
func xaoSymBangP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return ((alLen(s) > 0) && (alAt(s, 0) == 33))
			}()
		},
	)
}

// Check whether a type annotation names an integer type (i64, int, or fixnum).
func xaoIntTypeP(ty any) any {
	return alAnd(
		symbolp(ty),
		func() any {
			return func() any {
				s := stringDowncase(alStr(ty))
				return (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum"))
			}()
		},
	)
}

// Check whether a type annotation names a list type (bare list or parameterized (list T)).
func xaoListTypeP(ty any) any {
	return ((symbolp(ty) && alEqual(stringDowncase(alStr(ty)), "list")) ||
		(pairp(ty) && symbolp(alHead(ty)) && alEqual(stringDowncase(alStr(alHead(ty))), "list")))
}

// Extract the bound variable symbol from an untyped or typed let/let* binding pair (rejecting `&rest` and malformed shapes).
func xaoBindVarSym(b any) any {
	if (!pairp(b)) {
		return nil
	} else if (alHead(b) == nil) {
		return alSym("__xa_nil_sym")
	} else if (symbolp(alHead(b)) && (!alTruthy(xaoRestKwP(alHead(b))))) {
		return alHead(b)
	} else if (pairp(alHead(b)) && alTruthy(xaoListLenEq(alHead(b), 2)) && (alHead(alHead(b)) == nil)) {
		return alSym("__xa_nil_sym")
	} else if (pairp(alHead(b)) &&
		alTruthy(xaoListLenEq(alHead(b), 2)) &&
		symbolp(alHead(alHead(b))) &&
		(!alTruthy(xaoRestKwP(alHead(alHead(b)))))) {
		return alHead(alHead(b))
	} else {
		return nil
	}
}

// Extract the optional type annotation from a typed let/let* binding pair.
func xaoBindVarType(b any) any {
	if (pairp(b) && pairp(alHead(b)) && pairp(alTail(alHead(b))) && (alTail(alTail(alHead(b))) == nil)) {
		return alHead(alTail(alHead(b)))
	} else {
		return nil
	}
}

// Return true if a form is the `&rest` variadic parameter keyword symbol.
func xaoRestKwP(x any) bool {
	return alAnd(xaoNonNilSymP(x), func() any { return alEqual(stringDowncase(alStr(x)), "&rest") })
}

// Return true if a declared type annotation is non-empty and not a plain integer type (i64, int, fixnum).
func xaoNonIntTypeP(ty any) bool {
	return ((!(ty == nil)) && (!alTruthy(xaoIntTypeP(ty))))
}

// Extract the parameter symbol from a bare, typed, or refined function parameter spec, skipping `&rest`.
func xaoParamSym(p any) any {
	if (p == nil) {
		return alSym("__xa_nil_sym")
	} else if alTruthy(xaoRestKwP(p)) {
		return nil
	} else if symbolp(p) {
		return p
	} else if (pairp(p) &&
		((alHead(p) == nil) || symbolp(alHead(p))) &&
		(!alTruthy(xaoRestKwP(alHead(p)))) &&
		pairp(alTail(p)) &&
		((alTail(alTail(p)) == nil) || (pairp(alTail(alTail(p))) && (alTail(alTail(alTail(p))) == nil)))) {
		if (alHead(p) == nil) {
			return alSym("__xa_nil_sym")
		} else {
			return alHead(p)
		}
	} else {
		return nil
	}
}

// Extract the optional type annotation from a typed or refined function parameter spec.
func xaoParamType(p any) any {
	if (pairp(p) &&
		((alHead(p) == nil) || symbolp(alHead(p))) &&
		(!alTruthy(xaoRestKwP(alHead(p)))) &&
		pairp(alTail(p)) &&
		((alTail(alTail(p)) == nil) || (pairp(alTail(alTail(p))) && (alTail(alTail(alTail(p))) == nil)))) {
		return alHead(alTail(p))
	} else {
		return nil
	}
}

// Record all parameter names from a parameter list into the lexical shadow map.
func xaoShadowAddParams(params []any, shadow XaoShadowSet) XaoShadowSet {
	if (params == nil) {
		return shadow
	} else {
		ps := xaoParamSym(alHead(params))
		if (ps == nil) {
			return xaoShadowAddParams(alTail(params), shadow)
		} else {
			return xaoShadowAddParams(alTail(params), alPut(shadow, ps, true))
		}
	}
}

// Record a list of bound variable symbols (including nil sentinel) into the lexical shadow map.
func xaoShadowAddSyms(syms []any, shadow XaoShadowSet) XaoShadowSet {
	if (syms == nil) {
		return shadow
	} else {
		s := alHead(syms)
		if (s == nil) {
			return xaoShadowAddSyms(alTail(syms), alPut(shadow, alSym("__xa_nil_sym"), true))
		} else if symbolp(s) {
			return xaoShadowAddSyms(alTail(syms), alPut(shadow, s, true))
		} else {
			return xaoShadowAddSyms(alTail(syms), shadow)
		}
	}
}

// Remove shadowed symbols from the known integer/list/non-int type environment.
func xaoIntvarsDelSyms(syms []any, iv XaoSymAnyMap) XaoSymAnyMap {
	if (syms == nil) {
		return iv
	} else {
		s := alHead(syms)
		if symbolp(s) {
			return xaoIntvarsDelSyms(alTail(syms), alDel(iv, s))
		} else {
			return xaoIntvarsDelSyms(alTail(syms), iv)
		}
	}
}

// Mark setq-mutated symbols as `'non-int` so mutation invalidates integer/list facts and blocks i64 laws on reassigned variables.
func xaoIntvarsDelMutSyms(syms []any, iv XaoSymAnyMap) XaoSymAnyMap {
	if (syms == nil) {
		return iv
	} else {
		s := alHead(syms)
		if symbolp(s) {
			return xaoIntvarsDelMutSyms(alTail(syms), alPut(iv, s, alSym("non-int")))
		} else {
			return xaoIntvarsDelMutSyms(alTail(syms), iv)
		}
	}
}

// Mark a list of newly bound pattern or binder symbols as `'non-int` in the type environment.
func xaoIntvarsMarkNonIntSyms(syms []any, iv XaoSymAnyMap) XaoSymAnyMap {
	if (syms == nil) {
		return iv
	} else {
		s := alHead(syms)
		if symbolp(s) {
			return xaoIntvarsMarkNonIntSyms(alTail(syms), alPut(iv, s, alSym("non-int")))
		} else {
			return xaoIntvarsMarkNonIntSyms(alTail(syms), iv)
		}
	}
}

// Remove parameter names from the known integer/list type environment on inner binder entry.
func xaoIntvarsDelParams(params []any, iv XaoSymAnyMap) XaoSymAnyMap {
	if (params == nil) {
		return iv
	} else {
		ps := xaoParamSym(alHead(params))
		if (ps == nil) {
			return xaoIntvarsDelParams(alTail(params), iv)
		} else {
			return xaoIntvarsDelParams(alTail(params), alDel(iv, ps))
		}
	}
}

// Tail-recursive binder parameter environment updater tracking `&rest` so both typed and bare rest params are marked `'non-int`.
func xaoIntvarsUpdateBinderParamsLoop(params []any, iv XaoSymAnyMap, afterRest bool) XaoSymAnyMap {
	if (params == nil) {
		return iv
	} else {
		p := alHead(params)
		if alTruthy(xaoRestKwP(p)) {
			return xaoIntvarsUpdateBinderParamsLoop(alTail(params), iv, true)
		} else {
			ps := xaoParamSym(p)
			pt := xaoParamType(p)
			if (ps == nil) {
				return xaoIntvarsUpdateBinderParamsLoop(alTail(params), iv, afterRest)
			} else {
				return xaoIntvarsUpdateBinderParamsLoop(
					alTail(params),
					func() any { if (alTruthy(afterRest) || alTruthy(xaoNonIntTypeP(pt))) { return alPut(iv, ps, alSym("non-int")) }; return alDel(iv, ps) }(),
					afterRest,
				)
			}
		}
	}
}

// Update the type environment on lambda or bind/mv-let entry: drop outer facts and mark rest or non-int binders as `'non-int`.
func xaoIntvarsUpdateBinderParams(params []any, iv XaoSymAnyMap) XaoSymAnyMap {
	return xaoIntvarsUpdateBinderParamsLoop(params, iv, nil)
}

// Collect variable symbols bound by a match/recv-match pattern, skipping wildcards and literals. A bare
// top-level `else` clause head is the catch-all and binds nothing; an `else` nested in a pattern is a variable.
func xaoCollectMatchPatVars(pat any, acc any) any {
	if alEq(pat, alSym("else")) {
		return acc
	} else {
		return xaoCollectMatchSubpatVars(pat, acc)
	}
}

// Collect variable symbols bound by a (sub-)pattern, where every symbol except `_`, `nil` and `t` binds.
func xaoCollectMatchSubpatVars(pat any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		if alEq(pat, alSym("_")) {
			return acc
		} else {
			return alCons(pat, acc)
		}
	} else if pairp(pat) {
		if (symbolp(alHead(pat)) &&
			(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
			return acc
		} else {
			return xaoCollectMatchPatVarsList(alTail(pat), acc)
		}
	} else {
		return acc
	}
}

// Collect bound pattern variables across a proper or dotted list of sub-patterns.
func xaoCollectMatchPatVarsList(pats any, acc any) any {
	if (pats == nil) {
		return acc
	} else if pairp(pats) {
		return xaoCollectMatchPatVarsList(alTail(pats), xaoCollectMatchSubpatVars(alHead(pats), acc))
	} else {
		return xaoCollectMatchSubpatVars(pats, acc)
	}
}

// Iteratively scan expressions (skipping quote) for variables mutated by setq so type facts are invalidated.
func xaoCollectSetqVarsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!pairp(e)) {
			return xaoCollectSetqVarsLoop(rem, acc)
		} else {
			hd := alHead(e)
			if (!symbolp(hd)) {
				return xaoCollectSetqVarsLoop(xaoPushVecOrPair(e, rem), acc)
			} else if (alEq(hd, alSym("setq")) && pairp(alTail(e)) && symbolp(alHead(alTail(e)))) {
				return xaoCollectSetqVarsLoop(xaoPushVecOrPair(alTail(alTail(e)), rem), alCons(alHead(alTail(e)), acc))
			} else {
				return xaoCollectSetqVarsLoop(xaoPushVecOrPair(alTail(e), rem), acc)
			}
		}
	}
}

// Push elements of a list or dotted pair onto an iterative traversal stack.
func xaoPushVecOrPair(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaoPushVecOrPair(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return alCons(xs, stk)
	}
}

// Collect all variable symbols targeted by setq anywhere within a single expression.
func xaoCollectSetqVars(expr any, acc any) any {
	return xaoCollectSetqVarsLoop([]any{expr}, acc)
}

// Collect all variable symbols targeted by setq across a sequence of expressions.
func xaoCollectSetqVarsList(exprs any, acc any) any {
	return xaoCollectSetqVarsLoop(xaoPushVecOrPair(exprs, nil), acc)
}

// Recognize built-in Alien type names to distinguish them from user-defined structs.
func xaoBuiltinTypeNameP(s any) any {
	return (alEqual(s, "any") ||
		alEqual(s, "val") ||
		alEqual(s, "t") ||
		alEqual(s, "nil") ||
		alEqual(s, "i64") ||
		alEqual(s, "int") ||
		alEqual(s, "fixnum") ||
		alEqual(s, "f64") ||
		alEqual(s, "float") ||
		alEqual(s, "bool") ||
		alEqual(s, "boolean") ||
		alEqual(s, "str") ||
		alEqual(s, "string") ||
		alEqual(s, "sym") ||
		alEqual(s, "symbol") ||
		alEqual(s, "slice") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec") ||
		alEqual(s, "vec") ||
		alEqual(s, "vector") ||
		alEqual(s, "pvec") ||
		alEqual(s, "map") ||
		alEqual(s, "pid") ||
		alEqual(s, "pair") ||
		alEqual(s, "list") ||
		alEqual(s, "fn") ||
		alEqual(s, "function") ||
		alEqual(s, "values") ||
		alEqual(s, "struct") ||
		alEqual(s, "future") ||
		alEqual(s, "tuple") ||
		alEqual(s, "?") ||
		alEqual(s, "or"))
}

// Recognize container base types eligible for the ! uniqueness prefix.
func xaoTypeFbipBaseP(s any) any {
	return (alEqual(s, "vec") ||
		alEqual(s, "map") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Recognize specialized typed-vector constructors eligible for a length literal argument N.
// local
func xaoTypedVecCtorP(s string) bool {
	return (alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Recognize unique (!-prefixed) specialized typed-vector constructors eligible for a length literal argument N.
// local
func xaoUniqTypedVecCtorP(s string) bool {
	return (alEqual(s, "!i64-vec") ||
		alEqual(s, "!f64-vec") ||
		alEqual(s, "!f32-vec") ||
		alEqual(s, "!i32-vec") ||
		alEqual(s, "!u8-vec"))
}

// Return true if a form is an exact non-negative integer literal within the length-indexed vector bound (0..1048576).
// local
func xaoValidVecLenP(x any) bool {
	return (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= 1048576))
}

// Recognize built-in parameterized type constructors including length-indexed typed vectors.
func xaoBuiltinTypeCtorP(s any) any {
	return alOr(
		alEqual(s, "vec"),
		func() any {
			return alOr(
				alEqual(s, "!vec"),
				func() any {
					return alOr(
						alEqual(s, "list"),
						func() any {
							return alOr(
								alEqual(s, "pvec"),
								func() any {
									return alOr(
										alEqual(s, "map"),
										func() any {
											return alOr(
												alEqual(s, "!map"),
												func() any {
													return alOr(
														alEqual(s, "pair"),
														func() any {
															return alOr(
																alEqual(s, "values"),
																func() any {
																	return alOr(
																		alEqual(s, "fn"),
																		func() any {
																			return alOr(
																				alEqual(s, "struct"),
																				func() any {
																					return alOr(
																						alEqual(s, "?"),
																						func() any {
																							return alOr(
																								alEqual(s, "tuple"),
																								func() any {
																									return alOr(
																										alEqual(s, "future"),
																										func() any {
																											return alOr(
																												alEqual(s, "pid"),
																												func() any {
																													return alOr(
																														alEqual(s, "or"),
																														func() any {
																															return alOr(xaoTypedVecCtorP(s), func() any { return xaoUniqTypedVecCtorP(s) })
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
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

// Extract the effect-parameter set from a bare `epset` map, a `(epset . aliases)` pair, or a `#(tctx epset aliases tpset)` vector.
func xaoTctxEpset(tctx any) any {
	if (vecp(tctx) && (alLen(tctx) == 4) && alEq(alAt(tctx, 0), alSym("tctx"))) {
		return alAt(tctx, 1)
	} else if pairp(tctx) {
		return alHead(tctx)
	} else {
		return tctx
	}
}

// Extract the type-declaration map from a type context pair or vector, or nil for a bare `epset` map.
func xaoTctxAliases(tctx any) any {
	if (vecp(tctx) && (alLen(tctx) == 4) && alEq(alAt(tctx, 0), alSym("tctx"))) {
		return alAt(tctx, 2)
	} else if pairp(tctx) {
		return alTail(tctx)
	} else {
		return nil
	}
}

// Extract the enclosing value type-parameter set from a `#(tctx epset aliases tpset)` vector, or nil otherwise.
// local
func xaoTctxTpset(tctx any) any {
	if (vecp(tctx) && (alLen(tctx) == 4) && alEq(alAt(tctx, 0), alSym("tctx"))) {
		return alAt(tctx, 3)
	} else {
		return nil
	}
}

// Build a compact `(epset . aliases)` type context pair (nil when both components are absent).
func xaoMakeTctx(epset any, aliases any) any {
	if ((epset == nil) && (aliases == nil)) {
		return nil
	} else {
		return alCons(epset, aliases)
	}
}

// Build a full type context carrying effect params, top-level type declarations, and enclosing value type params.
// local
func xaoMakeTctxFull(epset any, aliases any, tpset any) any {
	if ((epset == nil) && (aliases == nil) && (tpset == nil)) {
		return nil
	} else if (tpset == nil) {
		return alCons(epset, aliases)
	} else {
		return []any{alSym("tctx"), epset, aliases, tpset}
	}
}

// Iterative worklist checking that an `(or ...)` union contains at least one non-nil member after flattening nested `(or ...)`.
func xaoOrHasNonNilLoop(stk any) bool {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (e == nil) {
			return xaoOrHasNonNilLoop(rem)
		} else if (pairp(e) &&
			alTruthy(xaoProperListP(e)) &&
			symbolp(alHead(e)) &&
			(!(alHead(e) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(e))), "or")) {
			return xaoOrHasNonNilLoop(xaoAppendFast(alTail(e), rem))
		} else {
			return true
		}
	}
}

// Return true if a union member list contains at least one non-nil type member (rejecting all-nil `(or nil nil)`).
func xaoOrHasNonNilP(args any) bool {
	return xaoOrHasNonNilLoop(args)
}

// Lowercase a list of type-parameter symbols into a string list for generic alias instantiation.
func xaoLowerSymsLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaoLowerSymsLoop(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	}
}

// Push type arguments onto an explicit validation worklist tagged with inner-argument context.
func xaoPushTargsTag[A any, B any](xs []A, tag B, stk []struct{ Head A; Tail B }) []struct{ Head A; Tail B } {
	if (xs == nil) {
		return stk
	} else {
		return xaoPushTargsTag(alTail(xs), tag, alCons(alCons(alHead(xs), tag), stk))
	}
}

// Push type arguments onto the alias-aware validation worklist, preserving each item's subst, visiting set, depth, and active decl table.
func xaoPushTargsCtx(xs any, tag any, subst any, visiting any, depth int64, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaoPushTargsCtx(
			alTail(xs),
			tag,
			subst,
			visiting,
			depth,
			alCons([]any{alHead(xs), tag, subst, visiting, depth, nil}, stk),
		)
	}
}

// Push type arguments onto the alias-aware worklist with an explicit active declaration table `cur-al`.
// local
func xaoPushTargsCtxAl(xs any, tag any, subst any, visiting any, depth int64, curAl any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaoPushTargsCtxAl(
			alTail(xs),
			tag,
			subst,
			visiting,
			depth,
			curAl,
			alCons([]any{alHead(xs), tag, subst, visiting, depth, curAl}, stk),
		)
	}
}

// Convert a legacy `(expr . intarg)` stack list into alias-aware worklist entries.
func xaoLiftTargsStk(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		it := alHead(xs)
		return xaoLiftTargsStk(
			alTail(xs),
			alCons([]any{alHead(it), alTail(it), nil, map[any]any{}, 0, nil}, acc),
		)
	}
}

// Validate a single effect symbol (concrete cap or in-scope/substituted effect variable) under `epset` and alias `subst`.
// local
func xaoValidEffSymCtxP(sym any, epset any, subst any, depth int64) bool {
	if alTruthy(xaoValidCapSymP(sym)) {
		return true
	} else if (!alTruthy(xaoEparamSymP(sym))) {
		return nil
	} else {
		low := stringDowncase(alStr(sym))
		if ((!(subst == nil)) && alHas(subst, low)) {
			if (depth >= 32) {
				return nil
			} else {
				bnd := alGet(subst, low)
				if alEq(alAt(bnd, 3), alSym("eff")) {
					return xaoValidFnEffSpecCtxP(alAt(bnd, 0), epset, alAt(bnd, 1), alWrap((depth + 1)))
				} else {
					panic("non-exhaustive")
				}
			}
		} else if ((!(epset == nil)) && alHas(epset, low)) {
			return true
		} else {
			return nil
		}
	}
}

// Validate every entry of a parenthesized effect list `(!io !e ...)` under `epset` and alias `subst`.
// local
func xaoValidEffListCtxP(xs any, epset any, subst any, depth int64) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xaoValidEffSymCtxP(alHead(xs), epset, subst, depth))) {
		return xaoValidEffListCtxP(alTail(xs), epset, subst, depth)
	} else {
		return nil
	}
}

// Validate an effect spec (`()`, `!pure`, `!cap`, in-scope/substituted `!e`, or `(!c1 !e ...)`) under `epset` and alias `subst`.
// local
func xaoValidFnEffSpecCtxP(eff any, epset any, subst any, depth int64) bool {
	if (eff == nil) {
		return true
	} else if (symbolp(eff) && alEqual(stringDowncase(alStr(eff)), "!pure")) {
		return true
	} else if alTruthy(xaoValidEffSymCtxP(eff, epset, subst, depth)) {
		return true
	} else if (pairp(eff) && alTruthy(xaoValidEffListCtxP(eff, epset, subst, depth))) {
		return true
	} else {
		return nil
	}
}

// Push union arguments onto the substitution-aware non-nil union checker worklist.
// local
func xaoPushOrCtxArgs(xs any, subst any, visiting any, depth int64, aliases any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaoPushOrCtxArgs(
			alTail(xs),
			subst,
			visiting,
			depth,
			aliases,
			alCons([]any{alHead(xs), subst, visiting, depth, aliases}, stk),
		)
	}
}

// Bind alias parameters for substitution-aware union non-nil checking without mutating caller state.
// local
func xaoBindOrSubst(aparams any, args any, callerSubst any, callerVis any, callerAl any, acc any) any {
	if ((aparams == nil) || (args == nil)) {
		return acc
	} else {
		ap := alHead(aparams)
		kind := func() any { if ((alLen(ap) > 0) && (alAt(ap, 0) == 33)) { return alSym("eff") }; return alSym("val") }()
		return xaoBindOrSubst(
			alTail(aparams),
			alTail(args),
			callerSubst,
			callerVis,
			callerAl,
			alPut(acc, ap, []any{alHead(args), callerSubst, callerVis, kind, callerAl}),
		)
	}
}

// Iterative worklist checking that an `(or ...)` union contains at least one non-nil member after alias and subst expansion.
// local
func xaoOrHasNonNilCtxLoop(stk any) bool {
	if (stk == nil) {
		return nil
	} else {
		it := alHead(stk)
		e := alAt(it, 0)
		subst := alAt(it, 1)
		visiting := alAt(it, 2)
		depth := alAt(it, 3)
		aliases := alAt(it, 4)
		rem := alTail(stk)
		if (e == nil) {
			return xaoOrHasNonNilCtxLoop(rem)
		} else if (symbolp(e) && (!(e == nil))) {
			s := stringDowncase(alStr(e))
			if ((!(subst == nil)) && alHas(subst, s)) {
				if (depth >= 32) {
					return nil
				} else {
					bnd := alGet(subst, s)
					return xaoOrHasNonNilCtxLoop(alCons([]any{alAt(bnd, 0), alAt(bnd, 1), alAt(bnd, 2), alWrap((depth + 1)), alAt(bnd, 4)}, rem))
				}
			} else if ((!(aliases == nil)) && alHas(aliases, s)) {
				entry := alGet(aliases, s)
				if (alEq(alAt(entry, 0), alSym("alias")) && (alAt(entry, 1) == nil)) {
					if ((depth >= 32) || alHas(visiting, s)) {
						return nil
					} else {
						eal := func() any { if ((alLen(entry) > 3) && (!(alAt(entry, 3) == nil))) { return alAt(entry, 3) }; return aliases }()
						return xaoOrHasNonNilCtxLoop(alCons([]any{alAt(entry, 2), nil, alPut(visiting, s, true), alWrap((depth + 1)), eal}, rem))
					}
				} else {
					return true
				}
			} else {
				return true
			}
		} else if (pairp(e) && alTruthy(xaoProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil))) {
			s := stringDowncase(alStr(alHead(e)))
			args := alTail(e)
			if alEqual(s, "or") {
				return xaoOrHasNonNilCtxLoop(xaoPushOrCtxArgs(reverse(args), subst, visiting, depth, aliases, rem))
			} else if ((!(aliases == nil)) && alHas(aliases, s)) {
				entry := alGet(aliases, s)
				if (alEq(alAt(entry, 0), alSym("alias")) &&
					(!(alAt(entry, 1) == nil)) &&
					(xaoProperListLen(args) == xaoProperListLen(alAt(entry, 1)))) {
					if ((depth >= 32) || alHas(visiting, s)) {
						return nil
					} else {
						bs := xaoBindOrSubst(alAt(entry, 1), args, subst, visiting, aliases, map[any]any{})
						eal := func() any { if ((alLen(entry) > 3) && (!(alAt(entry, 3) == nil))) { return alAt(entry, 3) }; return aliases }()
						return xaoOrHasNonNilCtxLoop(alCons([]any{alAt(entry, 2), bs, alPut(visiting, s, true), alWrap((depth + 1)), eal}, rem))
					}
				} else {
					return true
				}
			} else {
				return true
			}
		} else {
			return true
		}
	}
}

// Return true if a union member list contains at least one non-nil member after expanding aliases and generic substitutions.
// local
func xaoOrHasNonNilCtxP(args any, subst any, visiting any, depth int64, aliases any) bool {
	return xaoOrHasNonNilCtxLoop(xaoPushOrCtxArgs(reverse(args), subst, visiting, depth, aliases, nil))
}

// Bind generic alias parameters to concrete arguments, validating `!e` slots as effect specs and queueing value slots for eager validation in the caller's scope.
// local
func xaoBindAliasSubstEff(aparams any, args any, epset any, callerSubst any, callerVis any, callerAl any, depth int64, acc any, stk any) any {
	if ((aparams == nil) && (args == nil)) {
		return []any{true, acc, stk}
	} else if ((aparams == nil) || (args == nil)) {
		return []any{nil, acc, stk}
	} else {
		ap := alHead(aparams)
		arg := alHead(args)
		if ((alLen(ap) > 0) && (alAt(ap, 0) == 33)) {
			if alTruthy(xaoValidFnEffSpecCtxP(arg, epset, callerSubst, depth)) {
				return xaoBindAliasSubstEff(
					alTail(aparams),
					alTail(args),
					epset,
					callerSubst,
					callerVis,
					callerAl,
					depth,
					alPut(acc, ap, []any{arg, callerSubst, callerVis, alSym("eff"), callerAl}),
					stk,
				)
			} else {
				return []any{nil, acc, stk}
			}
		} else {
			return xaoBindAliasSubstEff(
				alTail(aparams),
				alTail(args),
				epset,
				callerSubst,
				callerVis,
				callerAl,
				depth,
				alPut(acc, ap, []any{arg, callerSubst, callerVis, alSym("val"), callerAl}),
				alCons([]any{arg, true, callerSubst, callerVis, alWrap((depth + 1)), callerAl}, stk),
			)
		}
	}
}

// Validate concrete arguments against a declared struct/data parameter list, checking `!e` slots as effect specs and queueing value slots.
// local
func xaoPushNominalArgs(aparams any, args any, epset any, subst any, visiting any, curAl any, depth int64, stk any) any {
	if ((aparams == nil) && (args == nil)) {
		return alCons(true, stk)
	} else if ((aparams == nil) || (args == nil)) {
		return alCons(nil, stk)
	} else {
		ap := alHead(aparams)
		arg := alHead(args)
		if ((alLen(ap) > 0) && (alAt(ap, 0) == 33)) {
			if alTruthy(xaoValidFnEffSpecCtxP(arg, epset, subst, depth)) {
				return xaoPushNominalArgs(alTail(aparams), alTail(args), epset, subst, visiting, curAl, depth, stk)
			} else {
				return alCons(nil, stk)
			}
		} else {
			return xaoPushNominalArgs(
				alTail(aparams),
				alTail(args),
				epset,
				subst,
				visiting,
				curAl,
				depth,
				alCons([]any{arg, true, subst, visiting, depth, curAl}, stk),
			)
		}
	}
}

// Bind generic alias parameters to their concrete argument expressions, capturing the caller's substitution map per arg.
func xaoBindAliasSubst(aparams any, args any, callerSubst any, acc any) any {
	r := xaoBindAliasSubstEff(aparams, args, nil, callerSubst, map[any]any{}, nil, 0, acc, nil)
	return alCons(alAt(r, 0), alAt(r, 1))
}

// Follow top-level `(type ...)` aliases (with cycle and depth guard) to test whether a type resolves to `list` or `(list T)`.
func xaoExpandAliasForListLoop(ty any, aliases any, visiting any, depth int64) bool {
	if alTruthy(xaoListTypeP(ty)) {
		return true
	} else if ((aliases == nil) || (depth >= 32)) {
		return nil
	} else if (symbolp(ty) && (!(ty == nil))) {
		s := stringDowncase(alStr(ty))
		if (alHas(visiting, s) || (!(alHas(aliases, s)))) {
			return nil
		} else {
			entry := alGet(aliases, s)
			if (alEq(alAt(entry, 0), alSym("alias")) && (alAt(entry, 1) == nil)) {
				eal := func() any { if ((alLen(entry) > 3) && (!(alAt(entry, 3) == nil))) { return alAt(entry, 3) }; return aliases }()
				return xaoExpandAliasForListLoop(alAt(entry, 2), eal, alPut(visiting, s, true), alWrap((depth + 1)))
			} else {
				panic("non-exhaustive")
			}
		}
	} else if (pairp(ty) && alTruthy(xaoProperListP(ty)) && symbolp(alHead(ty)) && (!(alHead(ty) == nil))) {
		s := stringDowncase(alStr(alHead(ty)))
		argc := xaoProperListLen(alTail(ty))
		if (alHas(visiting, s) || (!(alHas(aliases, s)))) {
			return nil
		} else {
			entry := alGet(aliases, s)
			if (alEq(alAt(entry, 0), alSym("alias")) && (argc == xaoProperListLen(alAt(entry, 1)))) {
				eal := func() any { if ((alLen(entry) > 3) && (!(alAt(entry, 3) == nil))) { return alAt(entry, 3) }; return aliases }()
				return xaoExpandAliasForListLoop(alAt(entry, 2), eal, alPut(visiting, s, true), alWrap((depth + 1)))
			} else {
				panic("non-exhaustive")
			}
		}
	} else {
		return nil
	}
}

// Return true when `ty` is directly a list type or expands via `aliases` to `list` or `(list T)`.
func xaoExpandAliasForListP(ty any, aliases any) bool {
	return xaoExpandAliasForListLoop(ty, aliases, map[any]any{}, 0)
}

// Return true if a lowercased name is reserved and cannot be redefined by `(type ...)`, `(struct ...)`, or `(data ...)`.
func xaoReservedTypeAliasNameP(s string) bool {
	return alOr(
		xaoBuiltinTypeNameP(s),
		func() any {
			return alOr(
				xaoBuiltinTypeCtorP(s),
				func() any {
					return (alEqual(s, "_") ||
						alEqual(s, "data") ||
						alEqual(s, "module") ||
						alEqual(s, "import") ||
						alEqual(s, "type"))
				},
			)
		},
	)
}

// Explicit-stack validator checking well-formedness, arity, effect specs, length-indexed vectors, and declaration-aware expansion.
func xaoTypeExprLoopEffCtx(stk any, tpset any, epset any, allowUser any, aliases any) any {
	if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		expr := alAt(item, 0)
		intarg := alAt(item, 1)
		subst := alAt(item, 2)
		visiting := alAt(item, 3)
		depth := alAt(item, 4)
		curAl := func() any { if ((alLen(item) > 5) && (!(alAt(item, 5) == nil))) { return alAt(item, 5) }; return aliases }()
		rem := alTail(stk)
		if alTruthy(xaoFlFormP(expr)) {
			return nil
		} else if (expr == nil) {
			if (alEq(intarg, alSym("or")) || alEq(intarg, alSym("uarg")) || alEq(intarg, alSym("field"))) {
				return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
			} else {
				return nil
			}
		} else if (symbolp(expr) && (!(expr == nil))) {
			s := stringDowncase(alStr(expr))
			if ((!(subst == nil)) && alHas(subst, s)) {
				if (depth >= 32) {
					return nil
				} else {
					bnd := alGet(subst, s)
					bkind := alAt(bnd, 3)
					effIntarg := func() any {
						if (alEq(bkind, alSym("val")) && alEq(intarg, alSym("uarg"))) {
							return true
						} else if (alEq(bkind, alSym("eff")) && (!(alEq(intarg, alSym("uarg"))))) {
							return alSym("bad")
						} else {
							return intarg
						}
					}()
					if alEq(effIntarg, alSym("bad")) {
						return nil
					} else {
						return xaoTypeExprLoopEffCtx(
							alCons([]any{alAt(bnd, 0), effIntarg, alAt(bnd, 1), alAt(bnd, 2), alWrap((depth + 1)), alAt(bnd, 4)}, rem),
							tpset,
							epset,
							allowUser,
							aliases,
						)
					}
				}
			} else if ((alLen(s) >= 1) && (alAt(s, 0) == 33)) {
				if ((intarg == nil) && (alLen(s) > 1) && alTruthy(xaoTypeFbipBaseP(alSub(s, 1, alLen(s))))) {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				} else if (alEq(intarg, alSym("uarg")) && alTruthy(xaoValidFnEffSpecCtxP(expr, epset, subst, depth))) {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				} else {
					return nil
				}
			} else if alTruthy(xaoBuiltinTypeNameP(s)) {
				if (alEqual(s, "values") ||
					alEqual(s, "struct") ||
					alEqual(s, "t") ||
					alEqual(s, "nil") ||
					alEqual(s, "?") ||
					alEqual(s, "tuple") ||
					alEqual(s, "or")) {
					return nil
				} else {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				}
			} else if ((!(tpset == nil)) && alHas(tpset, s)) {
				return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
			} else if ((!(curAl == nil)) && alHas(curAl, s)) {
				entry := alGet(curAl, s)
				if (!(alAt(entry, 1) == nil)) {
					return nil
				} else if alEq(alAt(entry, 0), alSym("alias")) {
					if ((depth >= 32) || alHas(visiting, s)) {
						return nil
					} else {
						eal := func() any { if ((alLen(entry) > 3) && (!(alAt(entry, 3) == nil))) { return alAt(entry, 3) }; return curAl }()
						return xaoTypeExprLoopEffCtx(
							alCons([]any{alAt(entry, 2), intarg, nil, alPut(visiting, s, true), alWrap((depth + 1)), eal}, rem),
							tpset,
							epset,
							allowUser,
							aliases,
						)
					}
				} else {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				}
			} else if (alTruthy(allowUser) &&
				(alLen(s) > 0) &&
				(!alTruthy(xaoStrHasSlash(s))) &&
				(!(alEqual(s, "_"))) &&
				(!(alEqual(s, "data"))) &&
				(!(alEqual(s, "module"))) &&
				(!(alEqual(s, "import"))) &&
				(!(alEqual(s, "type")))) {
				return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
			} else {
				return nil
			}
		} else if (pairp(expr) &&
			alTruthy(xaoProperListP(expr)) &&
			symbolp(alHead(expr)) &&
			(!(alHead(expr) == nil))) {
			hd := alHead(expr)
			s := stringDowncase(alStr(hd))
			args := alTail(expr)
			argc := xaoProperListLen(args)
			if (alEq(intarg, alSym("uarg")) &&
				alTruthy(xaoSymBangP(hd)) &&
				(!(alEqual(s, "!vec"))) &&
				(!(alEqual(s, "!map"))) &&
				(!alTruthy(xaoUniqTypedVecCtorP(s)))) {
				if alTruthy(xaoValidFnEffSpecCtxP(expr, epset, subst, depth)) {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				} else {
					return nil
				}
			} else if alEqual(s, "!vec") {
				if ((intarg == nil) && (argc == 1)) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), true, subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else if ((intarg == nil) && (argc == 2) && alTruthy(xaoValidVecLenP(alHead(alTail(args))))) {
					return xaoTypeExprLoopEffCtx(
						alCons([]any{alHead(args), true, subst, visiting, depth, curAl}, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if alEqual(s, "!map") {
				if ((intarg == nil) && (argc == 2)) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), true, subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if alTruthy(xaoUniqTypedVecCtorP(s)) {
				if ((intarg == nil) && (argc == 1) && alTruthy(xaoValidVecLenP(alHead(args)))) {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				} else {
					return nil
				}
			} else if alEqual(s, "vec") {
				if (argc == 1) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), true, subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else if ((argc == 2) && alTruthy(xaoValidVecLenP(alHead(alTail(args))))) {
					return xaoTypeExprLoopEffCtx(
						alCons([]any{alHead(args), true, subst, visiting, depth, curAl}, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if alTruthy(xaoTypedVecCtorP(s)) {
				if ((argc == 1) && alTruthy(xaoValidVecLenP(alHead(args)))) {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				} else {
					return nil
				}
			} else if (alEqual(s, "list") ||
				alEqual(s, "pvec") ||
				alEqual(s, "?") ||
				alEqual(s, "future") ||
				alEqual(s, "pid")) {
				if (argc == 1) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), true, subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if alEqual(s, "or") {
				if ((argc >= 2) && alTruthy(xaoOrHasNonNilCtxP(args, subst, visiting, depth, curAl))) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), alSym("or"), subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if (alEqual(s, "map") || alEqual(s, "pair")) {
				if (argc == 2) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), true, subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if alEqual(s, "values") {
				if ((intarg == nil) && (argc >= 1)) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), true, subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if alEqual(s, "tuple") {
				if (argc >= 1) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(reverse(args), true, subst, visiting, depth, curAl, rem),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if alEqual(s, "struct") {
				if ((argc == 1) &&
					symbolp(alHead(args)) &&
					(!(alHead(args) == nil)) &&
					(alLen(alStr(alHead(args))) > 0) &&
					(!alTruthy(xaoSymBangP(alHead(args))))) {
					return xaoTypeExprLoopEffCtx(rem, tpset, epset, allowUser, aliases)
				} else {
					return nil
				}
			} else if alEqual(s, "fn") {
				if ((argc == 2) && alTruthy(xaoProperListP(alHead(args)))) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(
							reverse(alHead(args)),
							true,
							subst,
							visiting,
							depth,
							curAl,
							alCons([]any{alHead(alTail(args)), true, subst, visiting, depth, curAl}, rem),
						),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else if ((argc == 3) &&
					alTruthy(xaoProperListP(alHead(args))) &&
					alTruthy(xaoValidFnEffSpecCtxP(nth(2, args), epset, subst, depth))) {
					return xaoTypeExprLoopEffCtx(
						xaoPushTargsCtxAl(
							reverse(alHead(args)),
							true,
							subst,
							visiting,
							depth,
							curAl,
							alCons([]any{alHead(alTail(args)), true, subst, visiting, depth, curAl}, rem),
						),
						tpset,
						epset,
						allowUser,
						aliases,
					)
				} else {
					return nil
				}
			} else if ((!(curAl == nil)) && alHas(curAl, s)) {
				entry := alGet(curAl, s)
				aparams := alAt(entry, 1)
				if (aparams == nil) {
					return nil
				} else if alEq(alAt(entry, 0), alSym("alias")) {
					if ((depth >= 32) || alHas(visiting, s)) {
						return nil
					} else {
						bs := xaoBindAliasSubstEff(aparams, args, epset, subst, visiting, curAl, depth, map[any]any{}, rem)
						if (alAt(bs, 0) == nil) {
							return nil
						} else {
							eal := func() any { if ((alLen(entry) > 3) && (!(alAt(entry, 3) == nil))) { return alAt(entry, 3) }; return curAl }()
							return xaoTypeExprLoopEffCtx(
								alCons([]any{alAt(entry, 2), intarg, alAt(bs, 1), alPut(visiting, s, true), alWrap((depth + 1)), eal}, alAt(bs, 2)),
								tpset,
								epset,
								allowUser,
								aliases,
							)
						}
					}
				} else {
					nr := xaoPushNominalArgs(aparams, args, epset, subst, visiting, curAl, depth, rem)
					if (alHead(nr) == nil) {
						return nil
					} else {
						return xaoTypeExprLoopEffCtx(alTail(nr), tpset, epset, allowUser, aliases)
					}
				}
			} else if (alTruthy(allowUser) &&
				(argc >= 1) &&
				(alLen(s) > 0) &&
				(!alTruthy(xaoStrHasSlash(s))) &&
				(!(alAt(s, 0) == 33)) &&
				(!alTruthy(xaoBuiltinTypeNameP(s))) &&
				(!(alEqual(s, "_"))) &&
				(!(alEqual(s, "data"))) &&
				(!(alEqual(s, "module"))) &&
				(!(alEqual(s, "import"))) &&
				(!(alEqual(s, "type"))) &&
				(!alTruthy(xaoRetPredHeadP(expr))) &&
				(!alTruthy(xaoPureOpP(hd))) &&
				(!alTruthy(xaoSpecialOpaqueHeadP(hd))) &&
				(!alTruthy(xaoDefunHeadP(hd))) &&
				(!(alEq(hd, alSym("if"))))) {
				return xaoTypeExprLoopEffCtx(
					xaoPushTargsCtxAl(reverse(args), alSym("uarg"), subst, visiting, depth, curAl, rem),
					tpset,
					epset,
					allowUser,
					aliases,
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Explicit-stack validator checking syntactic well-formedness, arity, and effect specs of surface type expressions (accepting bare `epset`, `(epset . aliases)`, or full `tctx`).
func xaoTypeExprLoopEff(stk any, tpset any, tctx any, allowUser any) any {
	effTpset := func() any { if (tpset == nil) { return xaoTctxTpset(tctx) }; return tpset }()
	return xaoTypeExprLoopEffCtx(
		xaoLiftTargsStk(stk, nil),
		effTpset,
		xaoTctxEpset(tctx),
		allowUser,
		xaoTctxAliases(tctx),
	)
}

// Explicit-stack validator checking syntactic well-formedness and arity of surface type expressions without effect vars.
func xaoTypeExprLoop(stk any, tpset any, allowUser any) any {
	return xaoTypeExprLoopEff(stk, tpset, nil, allowUser)
}

// Check whether an expression is a well-formed surface type within type-parameter scope `tpset` and effect/alias context `tctx`.
func xaoTypeExprPWithEff(expr any, tpset any, tctx any, allowUser any) any {
	return xaoTypeExprLoopEff([]any{alCons(expr, nil)}, tpset, tctx, allowUser)
}

// Check whether an expression is a well-formed built-in/parameterized type within type-parameter scope `tpset`.
func xaoTypeExprPWith(expr any, tpset any, allowUser any) any {
	return xaoTypeExprLoopEff([]any{alCons(expr, nil)}, tpset, nil, allowUser)
}

// Split a list of lowercased header parameter strings into `(tpset . epset)` string sets.
// local
func xaoSplitParamSetsLoop(ps any, tpset any, epset any) any {
	if (ps == nil) {
		return alCons(tpset, epset)
	} else {
		p := alHead(ps)
		if ((alLen(p) > 0) && (alAt(p, 0) == 33)) {
			return xaoSplitParamSetsLoop(alTail(ps), tpset, alPut(epset, p, true))
		} else {
			return xaoSplitParamSetsLoop(alTail(ps), alPut(tpset, p, true), epset)
		}
	}
}

// Extract struct field specs while recognizing declared type aliases and nominal types in single-field forms.
// local
func xaoExtractStructFieldsWithAliases(r2 any, tpset XaoStrSet, aliases any) any {
	if (r2 == nil) {
		return nil
	} else if ((alTail(r2) == nil) && (alHead(r2) == nil)) {
		return nil
	} else if ((alTail(r2) == nil) && pairp(alHead(r2))) {
		f0 := alHead(r2)
		if pairp(alHead(f0)) {
			return f0
		} else if (alTruthy(xaoListLenEq(f0, 2)) &&
			(alTruthy(xaoKnownFieldTypeP(alHead(alTail(f0)))) ||
				(symbolp(alHead(alTail(f0))) &&
					alTruthy(func() any {
						low := stringDowncase(alStr(alHead(alTail(f0))))
						return (alHas(tpset, low) || ((!(aliases == nil)) && alHas(aliases, low)))
					}())))) {
			return r2
		} else {
			return f0
		}
	} else {
		return r2
	}
}

// Validate every field spec in a struct or ADT variant under `(tpset, epset)` and `aliases`, rejecting duplicates and unique fields.
// local
func xaoValidateFieldSpecsLoop(fields any, tpset any, epset any, aliases any, seen any) bool {
	if (fields == nil) {
		return true
	} else if (!pairp(fields)) {
		return nil
	} else {
		sp := alHead(fields)
		if alTruthy(xaoNonNilSymP(sp)) {
			fnm := stringDowncase(alStr(sp))
			if ((alLen(fnm) == 0) || alHas(seen, fnm)) {
				return nil
			} else {
				return xaoValidateFieldSpecsLoop(alTail(fields), tpset, epset, aliases, alPut(seen, fnm, true))
			}
		} else if (pairp(sp) && alTruthy(xaoListLenEq(sp, 2)) && alTruthy(xaoNonNilSymP(alHead(sp)))) {
			fnm := stringDowncase(alStr(alHead(sp)))
			if ((alLen(fnm) == 0) || alHas(seen, fnm)) {
				return nil
			} else if alTruthy(xaoTypeExprLoopEffCtx(
				[]any{[]any{alHead(alTail(sp)), alSym("field"), nil, map[any]any{}, 0, nil}},
				tpset,
				epset,
				true,
				aliases,
			)) {
				return xaoValidateFieldSpecsLoop(alTail(fields), tpset, epset, aliases, alPut(seen, fnm, true))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Validate every variant and its field type annotations in a `(data ...)` declaration, rejecting reserved, duplicate, or >64 variants.
// local
func xaoValidateDataVariantsLoop(vs any, tpset any, epset any, aliases any, seenVars any, idx int64) any {
	if (vs == nil) {
		return alCons(true, seenVars)
	} else if ((!pairp(vs)) || (idx >= 64)) {
		return alCons(nil, seenVars)
	} else {
		v := alHead(vs)
		if alTruthy(xaoNonNilSymP(v)) {
			vname := stringDowncase(alStr(v))
			if ((alLen(vname) == 0) ||
				alEqual(vname, "nil") ||
				alEqual(vname, "t") ||
				alEqual(vname, "_") ||
				alHas(seenVars, vname)) {
				return alCons(nil, seenVars)
			} else {
				return xaoValidateDataVariantsLoop(
					alTail(vs),
					tpset,
					epset,
					aliases,
					alPut(seenVars, vname, true),
					alWrap((idx + 1)),
				)
			}
		} else if (pairp(v) && alTruthy(xaoProperListP(v)) && alTruthy(xaoNonNilSymP(alHead(v)))) {
			vname := stringDowncase(alStr(alHead(v)))
			if ((alLen(vname) == 0) ||
				alEqual(vname, "nil") ||
				alEqual(vname, "t") ||
				alEqual(vname, "_") ||
				alHas(seenVars, vname)) {
				return alCons(nil, seenVars)
			} else if alTruthy(xaoValidateFieldSpecsLoop(alTail(v), tpset, epset, aliases, map[any]any{})) {
				return xaoValidateDataVariantsLoop(
					alTail(vs),
					tpset,
					epset,
					aliases,
					alPut(seenVars, vname, true),
					alWrap((idx + 1)),
				)
			} else {
				return alCons(nil, seenVars)
			}
		} else {
			return alCons(nil, seenVars)
		}
	}
}

// Collect local `(type ...)`, `(struct ...)`, `(defstruct ...)`, and `(data ...)` declarations in one scope, rejecting duplicate names per scope.
// local
func xaoCollectTypeDeclsLoop(forms any, aliases any, decls any, seen any) any {
	if (forms == nil) {
		return []any{true, aliases, reverse(decls), seen}
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hd := alHead(f)
			if alEq(hd, alSym("type")) {
				if (!(alTruthy(xaoProperListP(f)) &&
					alTruthy(xaoListLenEq(f, 3)) &&
					alTruthy(xaoTypeHdrValidP(alHead(alTail(f)))))) {
					return []any{nil, aliases, nil, seen}
				} else {
					hdr := alHead(alTail(f))
					name := stringDowncase(alStr(xaoTypeHdrName(hdr)))
					aps := xaoLowerSymsLoop(xaoTypeHdrParams(hdr), nil)
					ent := []any{alSym("alias"), aps, nth(2, f)}
					if (alTruthy(xaoReservedTypeAliasNameP(name)) ||
						alTruthy(xaoStrHasSlash(name)) ||
						alHas(seen, name)) {
						return []any{nil, aliases, nil, seen}
					} else {
						return xaoCollectTypeDeclsLoop(
							alTail(forms),
							alPut(aliases, name, ent),
							alCons(alCons(name, ent), decls),
							alPut(seen, name, true),
						)
					}
				}
			} else if (alEq(hd, alSym("struct")) || alEq(hd, alSym("defstruct"))) {
				if (!(alTruthy(xaoProperListP(f)) &&
					(xaoProperListLen(f) >= 2) &&
					alTruthy(xaoTypeHdrValidP(alHead(alTail(f)))))) {
					return []any{nil, aliases, nil, seen}
				} else {
					hdr := alHead(alTail(f))
					name := stringDowncase(alStr(xaoTypeHdrName(hdr)))
					aps := xaoLowerSymsLoop(xaoTypeHdrParams(hdr), nil)
					ent := []any{alSym("nominal"), aps, alTail(alTail(f)), alSym("struct")}
					if (alTruthy(xaoReservedTypeAliasNameP(name)) ||
						alTruthy(xaoStrHasSlash(name)) ||
						alHas(seen, name)) {
						return []any{nil, aliases, nil, seen}
					} else {
						return xaoCollectTypeDeclsLoop(
							alTail(forms),
							alPut(aliases, name, ent),
							alCons(alCons(name, ent), decls),
							alPut(seen, name, true),
						)
					}
				}
			} else if alEq(hd, alSym("data")) {
				if (!(alTruthy(xaoProperListP(f)) &&
					(xaoProperListLen(f) >= 2) &&
					alTruthy(xaoTypeHdrValidP(alHead(alTail(f)))))) {
					return []any{nil, aliases, nil, seen}
				} else {
					hdr := alHead(alTail(f))
					name := stringDowncase(alStr(xaoTypeHdrName(hdr)))
					aps := xaoLowerSymsLoop(xaoTypeHdrParams(hdr), nil)
					ent := []any{alSym("nominal"), aps, alTail(alTail(f)), alSym("data")}
					if (alTruthy(xaoReservedTypeAliasNameP(name)) ||
						alTruthy(xaoStrHasSlash(name)) ||
						alHas(seen, name)) {
						return []any{nil, aliases, nil, seen}
					} else {
						return xaoCollectTypeDeclsLoop(
							alTail(forms),
							alPut(aliases, name, ent),
							alCons(alCons(name, ent), decls),
							alPut(seen, name, true),
						)
					}
				}
			} else {
				return xaoCollectTypeDeclsLoop(alTail(forms), aliases, decls, seen)
			}
		} else {
			return xaoCollectTypeDeclsLoop(alTail(forms), aliases, decls, seen)
		}
	}
}

// Collect top-level `(type ...)`, `(struct ...)`, `(defstruct ...)`, and `(data ...)` declarations into a declaration map.
func xaoCollectTypeAliasesLoop(forms any, aliases any) any {
	r := xaoCollectTypeDeclsLoop(forms, aliases, nil, map[any]any{})
	return alCons(alAt(r, 0), alAt(r, 1))
}

// Build a lowercased string set from a list of lowercased type-parameter names.
func xaoStrListToSet(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaoStrListToSet(alTail(xs), alPut(acc, alHead(xs), true))
	}
}

// Validate every collected `(type ...)`, `(struct ...)`, `(defstruct ...)`, and `(data ...)` body under its own `(tpset, epset)` and per-scope variant tracking.
// local
func xaoValidateTypeDeclsLoop(decls any, aliases any, seenVars any) bool {
	if (decls == nil) {
		return true
	} else {
		d := alHead(decls)
		k := alHead(d)
		entry := alTail(d)
		psets := xaoSplitParamSetsLoop(alAt(entry, 1), map[any]any{}, map[any]any{})
		tpset := alHead(psets)
		epset := alTail(psets)
		if alEq(alAt(entry, 0), alSym("alias")) {
			if alTruthy(xaoTypeExprLoopEffCtx(
				[]any{[]any{alAt(entry, 2), nil, nil, alPut(map[any]any{}, k, true), 0, nil}},
				tpset,
				epset,
				true,
				aliases,
			)) {
				return xaoValidateTypeDeclsLoop(alTail(decls), aliases, seenVars)
			} else {
				panic("non-exhaustive")
			}
		} else if alEq(alAt(entry, 3), alSym("struct")) {
			fields := xaoExtractStructFieldsWithAliases(alAt(entry, 2), tpset, aliases)
			if alTruthy(xaoValidateFieldSpecsLoop(fields, tpset, epset, aliases, map[any]any{})) {
				return xaoValidateTypeDeclsLoop(alTail(decls), aliases, seenVars)
			} else {
				panic("non-exhaustive")
			}
		} else {
			vr := xaoValidateDataVariantsLoop(alAt(entry, 2), tpset, epset, aliases, seenVars, 0)
			if alTruthy(alHead(vr)) {
				return xaoValidateTypeDeclsLoop(alTail(decls), aliases, alTail(vr))
			} else {
				panic("non-exhaustive")
			}
		}
	}
}

// Validate every collected declaration entry in `aliases` by key list.
func xaoValidateTypeAliasesLoop(ks any, aliases any) bool {
	if (ks == nil) {
		return true
	} else {
		k := alHead(ks)
		entry := alGet(aliases, k)
		if alTruthy(xaoValidateTypeDeclsLoop([]any{alCons(k, entry)}, aliases, map[any]any{})) {
			return xaoValidateTypeAliasesLoop(alTail(ks), aliases)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Project one module's validated local type declarations onto its export set, capturing local alias scope on exported aliases.
// local
func xaoProjectExportedTdeclsLoop(ks any, al any, hasExp any, expMap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		ok := ((hasExp == nil) || alHas(expMap, alSym(k)))
		if (!alTruthy(ok)) {
			return xaoProjectExportedTdeclsLoop(alTail(ks), al, hasExp, expMap, acc)
		} else {
			ent := alGet(al, k)
			e2 := func() any { if alEq(alAt(ent, 0), alSym("alias")) { return []any{alSym("alias"), alAt(ent, 1), alAt(ent, 2), al} }; return ent }()
			return xaoProjectExportedTdeclsLoop(alTail(ks), al, hasExp, expMap, alPut(acc, k, e2))
		}
	}
}

// Insert qualified `pfx/tname` entries for every exported type declaration in `tmap` into `aliases`.
// local
func xaoPutPrefixedTdeclsLoop(ks any, tmap any, pfx string, aliases any) any {
	if (ks == nil) {
		return aliases
	} else {
		k := alHead(ks)
		return xaoPutPrefixedTdeclsLoop(
			alTail(ks),
			tmap,
			pfx,
			alPut(aliases, alCat(pfx, "/", k), alGet(tmap, k)),
		)
	}
}

// Insert unqualified entries for every exported type declaration in `tmap` into `aliases`.
// local
func xaoPutUnqualTdeclsLoop(ks any, tmap any, aliases any) any {
	if (ks == nil) {
		return aliases
	} else {
		k := alHead(ks)
		return xaoPutUnqualTdeclsLoop(alTail(ks), tmap, alPut(aliases, k, alGet(tmap, k)))
	}
}

// Insert unqualified entries only for names listed in an `(import M :only (...))` list.
// local
func xaoPutOnlyTdeclsLoop(xs any, tmap any, aliases any) any {
	if (xs == nil) {
		return aliases
	} else if symbolp(alHead(xs)) {
		k := stringDowncase(alStr(alHead(xs)))
		if alHas(tmap, k) {
			return xaoPutOnlyTdeclsLoop(alTail(xs), tmap, alPut(aliases, k, alGet(tmap, k)))
		} else {
			return xaoPutOnlyTdeclsLoop(alTail(xs), tmap, aliases)
		}
	} else {
		return xaoPutOnlyTdeclsLoop(alTail(xs), tmap, aliases)
	}
}

// Register qualified `mname/tname` entries for all modules present in `mod-tdecls`.
// local
func xaoSeedModQualifiedTdeclsLoop(mks any, modTdecls any, aliases any) any {
	if (mks == nil) {
		return aliases
	} else {
		mn := alHead(mks)
		tm := alGet(modTdecls, mn)
		return xaoSeedModQualifiedTdeclsLoop(
			alTail(mks),
			modTdecls,
			xaoPutPrefixedTdeclsLoop(mapKeys(tm), tm, mn, aliases),
		)
	}
}

// Apply all `(import ...)` forms in `forms` against `mod-tdecls` to bring imported type declarations into `aliases`.
// local
func xaoApplyImportsTdeclsLoop(forms any, modTdecls any, aliases any) any {
	if (forms == nil) {
		return aliases
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("import")) && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
			mname := stringDowncase(alStr(alHead(alTail(f))))
			opts := func() any { if alTruthy(xaoProperListP(alTail(alTail(f)))) { return xaoParseImportOptsStrict(alTail(alTail(f)), nil, nil, nil) }; return []any{nil, nil, nil, nil} }()
			optsOk := alAt(opts, 0)
			alias := alAt(opts, 1)
			hasOnly := alAt(opts, 2)
			onlyList := alAt(opts, 3)
			if ((optsOk == nil) || (modTdecls == nil) || (!(alHas(modTdecls, mname)))) {
				return xaoApplyImportsTdeclsLoop(alTail(forms), modTdecls, aliases)
			} else {
				tm := alGet(modTdecls, mname)
				ks := mapKeys(tm)
				al1 := func() any {
					if (!(alias == nil)) {
						return xaoPutPrefixedTdeclsLoop(ks, tm, alias, aliases)
					} else if alTruthy(hasOnly) {
						return xaoPutOnlyTdeclsLoop(onlyList, tm, aliases)
					} else {
						return xaoPutUnqualTdeclsLoop(ks, tm, aliases)
					}
				}()
				return xaoApplyImportsTdeclsLoop(alTail(forms), modTdecls, al1)
			}
		} else {
			return xaoApplyImportsTdeclsLoop(alTail(forms), modTdecls, aliases)
		}
	}
}

// Collect and validate exported type declarations for every in-file `(module M ...)` form into `mod-tdecls`.
// local
func xaoCollectInFileModTdeclsLoop(forms any, baseAliases any, modTdecls any) any {
	if (forms == nil) {
		return alCons(true, modTdecls)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			(xaoProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			mname := stringDowncase(alStr(alHead(alTail(f))))
			mbody := alTail(alTail(f))
			mr := xaoCollectAndValidateAliasesWith(mbody, baseAliases, modTdecls)
			if (alAt(mr, 0) == nil) {
				return alCons(nil, modTdecls)
			} else {
				mal := alAt(mr, 1)
				mseen := alAt(mr, 3)
				er := xaoCollectModBodyExps(mbody, map[any]any{}, nil)
				exptm := xaoProjectExportedTdeclsLoop(mapKeys(mseen), mal, alHead(er), alTail(er), map[any]any{})
				return xaoCollectInFileModTdeclsLoop(alTail(forms), baseAliases, alPut(modTdecls, mname, exptm))
			}
		} else {
			return xaoCollectInFileModTdeclsLoop(alTail(forms), baseAliases, modTdecls)
		}
	}
}

// Collect and validate all `(type ...)`, `(struct ...)`, `(defstruct ...)`, `(data ...)`, and module-exported declarations over `base-aliases` and `mod-tdecls`.
// local
func xaoCollectAndValidateAliasesWith(forms any, baseAliases any, modTdecls any) any {
	baseAl := func() any { if (baseAliases == nil) { return map[any]any{} }; return baseAliases }()
	mt0 := func() any { if (modTdecls == nil) { return map[any]any{} }; return modTdecls }()
	mr := xaoCollectInFileModTdeclsLoop(forms, baseAl, mt0)
	if (alHead(mr) == nil) {
		return []any{nil, baseAl, mt0, map[any]any{}}
	} else {
		mt1 := alTail(mr)
		al0 := xaoSeedModQualifiedTdeclsLoop(mapKeys(mt1), mt1, baseAl)
		al1 := xaoApplyImportsTdeclsLoop(forms, mt1, al0)
		r := xaoCollectTypeDeclsLoop(forms, al1, nil, map[any]any{})
		if (alAt(r, 0) == nil) {
			return []any{nil, alAt(r, 1), mt1, alAt(r, 3)}
		} else {
			al2 := alAt(r, 1)
			decls := alAt(r, 2)
			seen := alAt(r, 3)
			if alTruthy(xaoValidateTypeDeclsLoop(decls, al2, map[any]any{})) {
				return []any{true, al2, mt1, seen}
			} else {
				return []any{nil, al2, mt1, seen}
			}
		}
	}
}

// Collect and validate all `(type ...)`, `(struct ...)`, `(defstruct ...)`, and `(data ...)` declarations in `forms` over `base-aliases`, returning `(ok-p . aliases)`.
func xaoCollectAndValidateAliases(forms any, baseAliases any) any {
	r := xaoCollectAndValidateAliasesWith(forms, baseAliases, map[any]any{})
	return alCons(alAt(r, 0), alAt(r, 1))
}

// Explicit-stack walk checking whether an expression contains an unquoted reference to `result` (excluding `(Result T ...)` ADT type heads under `tpset`/`epset`).
// local
func xaoRetMentionsResultLoopWith(stk any, tpset any, epset any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (symbolp(expr) && (!(expr == nil))) {
			if alEqual(stringDowncase(alStr(expr)), "result") {
				return true
			} else {
				return xaoRetMentionsResultLoopWith(rem, tpset, epset)
			}
		} else if pairp(expr) {
			hd := alHead(expr)
			if (symbolp(hd) &&
				(!(hd == nil)) &&
				alTruthy(func() any {
					hs := stringDowncase(alStr(hd))
					return (alEqual(hs, "quote") || alEqual(hs, "__xa_vec_lit") || alEqual(hs, "%f64"))
				}())) {
				return xaoRetMentionsResultLoopWith(rem, tpset, epset)
			} else if (symbolp(hd) &&
				(!(hd == nil)) &&
				alEqual(stringDowncase(alStr(hd)), "result") &&
				pairp(alTail(expr)) &&
				alTruthy(xaoProperListP(alTail(expr))) &&
				alTruthy(xaoTypeExprLoopEff(xaoPushTargsTag(reverse(alTail(expr)), true, nil), tpset, epset, true))) {
				return xaoRetMentionsResultLoopWith(alCons(alTail(expr), rem), tpset, epset)
			} else {
				return xaoRetMentionsResultLoopWith(alCons(alHead(expr), alCons(alTail(expr), rem)), tpset, epset)
			}
		} else {
			return xaoRetMentionsResultLoopWith(rem, tpset, epset)
		}
	}
}

// Explicit-stack walk checking whether an expression contains an unquoted reference to `result` (excluding `(Result T ...)` ADT type heads).
func xaoRetMentionsResultLoop(stk any) any {
	return xaoRetMentionsResultLoopWith(stk, nil, nil)
}

// Return true when a return-annotation subform mentions `result` unquoted under `tpset`/`epset` (indicating a refinement predicate).
// local
func xaoRetMentionsResultWithP(expr any, tpset any, epset any) any {
	return xaoRetMentionsResultLoopWith([]any{expr}, tpset, epset)
}

// Return true when a return-annotation subform mentions `result` unquoted (indicating a refinement predicate).
func xaoRetMentionsResultP(expr any) any {
	return xaoRetMentionsResultLoopWith([]any{expr}, nil, nil)
}

// Recognize known refinement predicate heads to distinguish refinements from nested parameterized types.
func xaoRetPredHeadP(p0 any) any {
	return alAnd(
		pairp(p0),
		func() any {
			return alAnd(
				symbolp(alHead(p0)),
				func() any {
					return alAnd(
						(!(alHead(p0) == nil)),
						func() any {
							return func() any {
								s := stringDowncase(alStr(alHead(p0)))
								return (alEqual(s, "=") ||
									alEqual(s, "<") ||
									alEqual(s, ">") ||
									alEqual(s, "<=") ||
									alEqual(s, ">=") ||
									alEqual(s, "fx=") ||
									alEqual(s, "fx<") ||
									alEqual(s, "fx>") ||
									alEqual(s, "fx<=") ||
									alEqual(s, "fx>=") ||
									alEqual(s, "f64=") ||
									alEqual(s, "f64<") ||
									alEqual(s, "f64>") ||
									alEqual(s, "and") ||
									alEqual(s, "or") ||
									alEqual(s, "not") ||
									alEqual(s, "eq") ||
									alEqual(s, "equal") ||
									alEqual(s, "null") ||
									alEqual(s, "pairp") ||
									alEqual(s, "vecp") ||
									alEqual(s, "pvecp") ||
									alEqual(s, "mapp") ||
									alEqual(s, "pidp") ||
									alEqual(s, "futurep") ||
									alEqual(s, "numberp") ||
									alEqual(s, "stringp") ||
									alEqual(s, "symbolp") ||
									alEqual(s, "->>"))
							}()
						},
					)
				},
			)
		},
	)
}

// Tail-recursive check whether an `(or ...)` form contains an expression/predicate branch (including nested call arguments or defined functions in `val-env`) rather than type arguments.
func xaoOrLooksLikePredLoop(stk any, valEnv any) bool {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (numberp(e) || stringp(e) || alEq(e, true) || alTruthy(xaoFlFormP(e))) {
			return true
		} else if (e == nil) {
			return xaoOrLooksLikePredLoop(rem, valEnv)
		} else if symbolp(e) {
			if alEqual(stringDowncase(alStr(e)), "result") {
				return true
			} else {
				return xaoOrLooksLikePredLoop(rem, valEnv)
			}
		} else if (pairp(e) && alTruthy(xaoProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil))) {
			hd := alHead(e)
			hs := stringDowncase(alStr(hd))
			if alEqual(hs, "or") {
				return xaoOrLooksLikePredLoop(xaoAppendFast(alTail(e), rem), valEnv)
			} else if ((alTruthy(xaoTypedVecCtorP(hs)) || alTruthy(xaoUniqTypedVecCtorP(hs))) &&
				(!((!(valEnv == nil)) && alEq(alMapGetOr(valEnv, hd, nil), true)))) {
				return xaoOrLooksLikePredLoop(rem, valEnv)
			} else if ((alEqual(hs, "vec") || alEqual(hs, "!vec")) &&
				alTruthy(xaoListLenEq(alTail(e), 2)) &&
				alTruthy(xaoValidVecLenP(nth(2, e)))) {
				return xaoOrLooksLikePredLoop(alCons(alHead(alTail(e)), rem), valEnv)
			} else if (alTruthy(xaoRetPredHeadP(e)) ||
				alTruthy(xaoPureOpP(hd)) ||
				alTruthy(xaoSpecialOpaqueHeadP(hd)) ||
				alTruthy(xaoDefunHeadP(hd)) ||
				alEq(hd, alSym("if"))) {
				return true
			} else if alEqual(hs, "fn") {
				return xaoOrLooksLikePredLoop(rem, valEnv)
			} else if ((!(valEnv == nil)) &&
				((!alTruthy(xaoBuiltinTypeCtorP(hs))) || alTruthy(xaoTypedVecCtorP(hs))) &&
				alEq(alMapGetOr(valEnv, hd, nil), true)) {
				return true
			} else {
				return xaoOrLooksLikePredLoop(xaoAppendFast(alTail(e), rem), valEnv)
			}
		} else {
			return true
		}
	}
}

// Return true when an `(or ...)` return subform looks like a boolean refinement predicate rather than a union type.
func xaoOrLooksLikePredWithP(p0 any, valEnv any) bool {
	return xaoOrLooksLikePredLoop(alTail(p0), valEnv)
}

// Return true when an `(or ...)` return subform looks like a boolean refinement predicate without value-scope lookup.
func xaoOrLooksLikePredP(p0 any) bool {
	return xaoOrLooksLikePredLoop(alTail(p0), nil)
}

// Distinguish a refinement predicate from a nested type argument using optional `val-env` for defined predicate functions.
func xaoRetIsPredWithP(p0 any, tpset any, epset any, valEnv any) bool {
	if alTruthy(xaoRetMentionsResultWithP(p0, tpset, epset)) {
		return true
	} else if (pairp(p0) &&
		alTruthy(xaoProperListP(p0)) &&
		symbolp(alHead(p0)) &&
		(!(alHead(p0) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(p0))), "or")) {
		return xaoOrLooksLikePredWithP(p0, valEnv)
	} else {
		return xaoRetPredHeadP(p0)
	}
}

// Distinguish a refinement predicate from a nested type argument, treating type-like `(or ...)` forms as union types so invalid unions stay in the base type.
func xaoRetIsPredP(p0 any, tpset any, epset any) bool {
	return xaoRetIsPredWithP(p0, tpset, epset, nil)
}

// Validate generic type and effect parameters in a struct, data, or type header, rejecting empty, slash-containing, reserved, duplicate, and invalid `!` names.
func xaoTypeHdrParamsValidLoop(xs any, seen any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else {
		p := alHead(xs)
		if (!alTruthy(xaoNonNilSymP(p))) {
			return nil
		} else {
			low := stringDowncase(alStr(p))
			if (alLen(low) == 0) {
				return nil
			} else if alTruthy(xaoStrHasSlash(low)) {
				return nil
			} else if alHas(seen, low) {
				return nil
			} else if (alAt(low, 0) == 33) {
				if alTruthy(xaoEparamSymP(p)) {
					return xaoTypeHdrParamsValidLoop(alTail(xs), alPut(seen, low, true))
				} else {
					panic("non-exhaustive")
				}
			} else if alTruthy(xaoReservedTypeAliasNameP(low)) {
				return nil
			} else {
				return xaoTypeHdrParamsValidLoop(alTail(xs), alPut(seen, low, true))
			}
		}
	}
}

// Validate a struct, data, or type declaration header (accepting type vars and valid `!e` effect binders, rejecting invalid binders and duplicates).
func xaoTypeHdrValidP(hdr any) bool {
	if (alTruthy(xaoNonNilSymP(hdr)) && (alLen(alStr(hdr)) > 0) && (!alTruthy(xaoSymBangP(hdr)))) {
		return true
	} else if (pairp(hdr) &&
		alTruthy(xaoProperListP(hdr)) &&
		alTruthy(xaoNonNilSymP(alHead(hdr))) &&
		(alLen(alStr(alHead(hdr))) > 0) &&
		(!alTruthy(xaoSymBangP(alHead(hdr)))) &&
		pairp(alTail(hdr)) &&
		alTruthy(xaoTypeHdrParamsValidLoop(alTail(hdr), map[any]any{}))) {
		return true
	} else {
		return nil
	}
}

// Extract the type name symbol from a valid plain or generic struct/data/type header, or nil if invalid.
func xaoTypeHdrName(hdr any) any {
	if alTruthy(xaoTypeHdrValidP(hdr)) {
		if pairp(hdr) {
			return alHead(hdr)
		} else {
			return hdr
		}
	} else {
		return nil
	}
}

// Extract all header parameters (value type params and `!e` effect params in positional order) from a valid parameterized struct/data/type header.
func xaoTypeHdrParams(hdr any) any {
	if (pairp(hdr) && alTruthy(xaoTypeHdrValidP(hdr))) {
		return alTail(hdr)
	} else {
		return nil
	}
}

// Extract value type parameters (excluding `!e` effect params) from a valid parameterized struct/data/type header, or nil.
func xaoTypeHdrTparams(hdr any) any {
	if (pairp(hdr) && alTruthy(xaoTypeHdrValidP(hdr))) {
		return xaoFnHdrFilterParamsLoop(alTail(hdr), nil, nil)
	} else {
		return nil
	}
}

// Extract `!e` effect parameters from a valid parameterized struct/data/type header, or nil.
func xaoTypeHdrEparams(hdr any) any {
	if (pairp(hdr) && alTruthy(xaoTypeHdrValidP(hdr))) {
		return xaoFnHdrFilterParamsLoop(alTail(hdr), true, nil)
	} else {
		return nil
	}
}

// Split a return spec into (base-type . pred-or-nil), decoding reader float atoms and respecting parameterized containers, length-indexed vectors, effect-parameterized types, unions, pids, type/effect scopes, aliases, and defined predicate functions in `val-env`.
func xaoSplitRetRefinementWithCtx(rawret any, tpset any, epset any, valEnv any) any {
	if (pairp(rawret) &&
		alTruthy(xaoListLenEq(rawret, 2)) &&
		pairp(alHead(alTail(rawret))) &&
		(!alTruthy(xaoFlFormP(alHead(alTail(rawret)))))) {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		if (symbolp(t0) && (!(t0 == nil))) {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple") ||
				alEqual(ts, "or")) {
				return alCons(rawret, nil)
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "future") ||
				alEqual(ts, "pid")) {
				if alTruthy(xaoRetIsPredWithP(p0, tpset, epset, valEnv)) {
					return alCons(t0, p0)
				} else {
					return alCons(rawret, nil)
				}
			} else if (alTruthy(xaoSymBangP(t0)) ||
				alTruthy(xaoBuiltinTypeNameP(ts)) ||
				((!(tpset == nil)) && alHas(tpset, ts))) {
				return alCons(t0, p0)
			} else if alTruthy(xaoRetIsPredWithP(p0, tpset, epset, valEnv)) {
				return alCons(t0, p0)
			} else if (pairp(p0) &&
				symbolp(alHead(p0)) &&
				(!(alHead(p0) == nil)) &&
				(alEqual(stringDowncase(alStr(alHead(p0))), "or") ||
					alTruthy(xaoValidCapSymP(alHead(p0))) ||
					alTruthy(xaoEparamSymP(alHead(p0))))) {
				return alCons(rawret, nil)
			} else if alTruthy(xaoTypeExprLoopEff([]any{alCons(p0, true)}, tpset, epset, true)) {
				return alCons(rawret, nil)
			} else {
				return alCons(t0, p0)
			}
		} else {
			return alCons(t0, p0)
		}
	} else {
		return alCons(rawret, nil)
	}
}

// Split a return spec into (base-type . pred-or-nil), respecting parameterized containers, unions, pids, type params, and effect params.
func xaoSplitRetRefinementWithEff(rawret any, tpset any, epset any) any {
	return xaoSplitRetRefinementWithCtx(rawret, tpset, epset, nil)
}

// Split a return spec into (base-type . pred-or-nil), respecting parameterized containers and in-scope type params.
func xaoSplitRetRefinementWith(rawret any, tpset any) any {
	return xaoSplitRetRefinementWithEff(rawret, tpset, nil)
}

// Strip a refinement predicate from a return-type spec within type- and effect-parameter scopes.
func xaoSplitRetBaseTypeWithEff(rawret any, tpset any, epset any) any {
	return alHead(xaoSplitRetRefinementWithEff(rawret, tpset, epset))
}

// Strip a refinement predicate from a return-type spec within type-parameter scope `tpset`.
func xaoSplitRetBaseTypeWith(rawret any, tpset any) any {
	return alHead(xaoSplitRetRefinementWithEff(rawret, tpset, nil))
}

// Strip a refinement predicate from a return-type spec to obtain its underlying base type.
func xaoSplitRetBaseType(rawret any) any {
	return alHead(xaoSplitRetRefinementWithEff(rawret, nil, nil))
}

// Detect user-defined struct (or unresolved type-param) return types within type- and effect-parameter scopes.
func xaoUserStructRetPWithEff(retTy any, tpset any, epset any) any {
	base := xaoSplitRetBaseTypeWithEff(retTy, tpset, epset)
	if ((base == nil) || alTruthy(xaoFlFormP(base))) {
		return nil
	} else if alTruthy(xaoSymBangP(base)) {
		return nil
	} else if symbolp(base) {
		return (!alTruthy(xaoBuiltinTypeNameP(stringDowncase(alStr(base)))))
	} else if (pairp(base) && symbolp(alHead(base))) {
		hs := stringDowncase(alStr(alHead(base)))
		return (alEqual(hs, "struct") || (!alTruthy(xaoBuiltinTypeCtorP(hs))))
	} else {
		return nil
	}
}

// Detect user-defined struct (or unresolved type-param) return types whose i64 params may carry BigInts.
func xaoUserStructRetPWith(retTy any, tpset any) any {
	return xaoUserStructRetPWithEff(retTy, tpset, nil)
}

// Detect user-defined struct return types without enclosing function type parameters.
func xaoUserStructRetP(retTy any) any {
	return xaoUserStructRetPWithEff(retTy, nil, nil)
}

// True when a def header prefix carries an (ensures ...) contract.
func xaoPrefixHasEnsuresP(prefix any) bool {
	if (!pairp(prefix)) {
		return nil
	} else if (pairp(alHead(prefix)) &&
		symbolp(alHead(alHead(prefix))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(prefix)))), "ensures")) {
		return true
	} else {
		return xaoPrefixHasEnsuresP(alTail(prefix))
	}
}

// Declared return class enabling the root exception: a plain i64/int/fixnum, str/string, f64/float or sym/symbol
// return type on a non-generic def with a single body form and no ensures clause; nil otherwise.
func xaoDefRootClass(fhdr any, prefix any, body any) any {
	rt := xaoPrefixRetType(prefix)
	if ((rt == nil) ||
		(!symbolp(rt)) ||
		pairp(fhdr) ||
		(!(alTruthy(xaoListLenEq(body, 1)))) ||
		alTruthy(xaoPrefixHasEnsuresP(prefix))) {
		return nil
	} else {
		s := stringDowncase(alStr(rt))
		if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
			return alSym("i64")
		} else if (alEqual(s, "str") || alEqual(s, "string")) {
			return alSym("str")
		} else if (alEqual(s, "f64") || alEqual(s, "float")) {
			return alSym("f64")
		} else if (alEqual(s, "sym") || alEqual(s, "symbol")) {
			return alSym("sym")
		} else {
			return nil
		}
	}
}

// Optimize a single-form def body as the return-position root with declared class root-k; same result shape as
// xao-opt-expr-list.
func xaoOptRootBody(e any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, rootK any) (any, any, any, any) {
	oe, _steps, ok, chg, pcert := xaoOptimizeExprRecK(
	e,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	rootK,
)
	return []any{oe}, ok, chg, []any{pcert}
}

// Extract the declared return type after '->' from a parsed def/defun header prefix.
func xaoPrefixRetType(prefix any) any {
	if (pairp(prefix) &&
		symbolp(alHead(prefix)) &&
		alEqual(stringDowncase(alStr(alHead(prefix))), "->") &&
		pairp(alTail(prefix))) {
		return alHead(alTail(prefix))
	} else {
		return nil
	}
}

// Tail-recursive parameter info collector tracking `&rest` so both typed and bare rest params are marked `'non-int`.
func xaoSplitParamInfoLoop(params any, shadow any, iv any, allowBig any, afterRest bool) (any, any) {
	if (params == nil) {
		return shadow, iv
	} else {
		p := alHead(params)
		if alTruthy(xaoRestKwP(p)) {
			return xaoSplitParamInfoLoop(alTail(params), shadow, iv, allowBig, true)
		} else {
			ps := xaoParamSym(p)
			pt := xaoParamType(p)
			if (ps == nil) {
				return xaoSplitParamInfoLoop(alTail(params), shadow, iv, allowBig, afterRest)
			} else {
				sh1 := alPut(shadow, ps, true)
				iv1 := func() any {
					if alTruthy(afterRest) {
						return alPut(iv, ps, alSym("non-int"))
					} else if alTruthy(xaoIntTypeP(pt)) {
						return alPut(iv, ps, func() any { if alTruthy(allowBig) { return alSym("int") }; return alSym("fix") }())
					} else if alTruthy(xaoNonIntTypeP(pt)) {
						return alPut(iv, ps, alSym("non-int"))
					} else {
						return alDel(iv, ps)
					}
				}()
				return xaoSplitParamInfoLoop(alTail(params), sh1, iv1, allowBig, afterRest)
			}
		}
	}
}

// Extend lexical shadow and known integer/non-int type maps from a defun's parameter list (skipping `&rest`).
func xaoSplitParamInfo(params any, shadow any, iv any, allowBig any) any {
	return xaoSplitParamInfoLoop(params, shadow, iv, allowBig, nil)
}

// Return true if a form head introduces a top-level function definition (defun, defun-local, def, def-).
func xaoDefunHeadP(sym any) any {
	return (alEq(sym, alSym("defun")) ||
		alEq(sym, alSym("defun-local")) ||
		alEq(sym, alSym("def")) ||
		alEq(sym, alSym("def-")))
}

// Separate leading (requires ...), (ensures ...), and (decreases ...) clauses from a function body.
func xaoSplitContractsLoop(rem any, prefix any) (any, any) {
	if (pairp(rem) && pairp(alTail(rem)) && pairp(alHead(rem)) && symbolp(alHead(alHead(rem)))) {
		hn := stringDowncase(alStr(alHead(alHead(rem))))
		if (alEqual(hn, "requires") || alEqual(hn, "ensures") || alEqual(hn, "decreases")) {
			return xaoSplitContractsLoop(alTail(rem), alCons(alHead(rem), prefix))
		} else {
			return reverse(prefix), rem
		}
	} else {
		return reverse(prefix), rem
	}
}

// Check whether a lowercased capability name after '!' is a valid Alien effect capability.
func xaoCapNameValidP(low any) any {
	return (alEqual(low, "io") ||
		alEqual(low, "fs-ro") ||
		alEqual(low, "fs-rw") ||
		alEqual(low, "fs") ||
		alEqual(low, "net") ||
		alEqual(low, "exec") ||
		alEqual(low, "actors") ||
		alEqual(low, "jit") ||
		alEqual(low, "try") ||
		alEqual(low, "dyn"))
}

// Validate a single capability symbol such as !io, !fs-ro, or !dyn.
func xaoValidCapSymP(sym any) bool {
	return alAnd(
		xaoSymBangP(sym),
		func() any {
			return func() any {
				raw := alStr(sym)
				low := stringDowncase(alSub(raw, 1, alLen(raw)))
				return xaoCapNameValidP(low)
			}()
		},
	)
}

// Validate a capability symbol or an in-scope effect variable !e declared in `epset`.
func xaoValidCapSymWithP(sym any, epset any) bool {
	return alOr(
		xaoValidCapSymP(sym),
		func() any {
			return alAnd(
				xaoEparamSymP(sym),
				func() any {
					return ((!(epset == nil)) && alHas(epset, stringDowncase(alStr(sym))))
				},
			)
		},
	)
}

// Validate that every element in a parenthesized capability list is a valid builtin cap or in-scope effect variable.
func xaoValidCapListWithP(xs any, epset any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xaoValidCapSymWithP(alHead(xs), epset))) {
		return xaoValidCapListWithP(alTail(xs), epset)
	} else {
		return nil
	}
}

// Validate that every element in a parenthesized capability list is a valid builtin capability symbol.
func xaoValidCapListP(xs any) bool {
	return xaoProperListAllP(xs, xaoValidCapSymP)
}

// Recognize a valid def-header capability spec (single cap/!e or non-empty list of caps/!e) under effect scope `epset`.
func xaoValidCapSpecWithP(c0 any, epset any) bool {
	return alOr(
		xaoValidCapSymWithP(c0, epset),
		func() any {
			return alAnd(pairp(c0), func() any { return xaoValidCapListWithP(c0, epset) })
		},
	)
}

// Recognize a valid single capability symbol or list of capability symbols in a def header.
func xaoValidCapSpecP(c0 any) any {
	return xaoValidCapSpecWithP(c0, nil)
}

// Validate the 3rd-argument effect spec of (fn (A ...) R eff): (), !pure, !cap/!e, or (!c1 !e).
func xaoValidFnEffSpecP(eff any, epset any) bool {
	if (eff == nil) {
		return true
	} else if (symbolp(eff) && alEqual(stringDowncase(alStr(eff)), "!pure")) {
		return true
	} else if alTruthy(xaoValidCapSymWithP(eff, epset)) {
		return true
	} else if (pairp(eff) && alTruthy(xaoValidCapListWithP(eff, epset))) {
		return true
	} else {
		return nil
	}
}

// Capability slot exactly as the compiler's xa-defun-split-cap reads it: any `!` symbol or a list headed by one
// (invalid names are its error to report, never body expressions to optimize).
func xaoCapSlotP(c0 any) bool {
	return alOr(
		xaoSymBangP(c0),
		func() any {
			return alAnd(pairp(c0), func() any { return xaoSymBangP(alHead(c0)) })
		},
	)
}

// Return true if a parsed def header prefix includes a capability or effect-variable clause.
func xaoPrefixHasCapP(prefix any, epset any) bool {
	rem := func() any {
		if (pairp(prefix) &&
			symbolp(alHead(prefix)) &&
			alEqual(stringDowncase(alStr(alHead(prefix))), "->") &&
			pairp(alTail(prefix))) {
			return alTail(alTail(prefix))
		} else {
			return prefix
		}
	}()
	return alAnd(
		pairp(rem),
		func() any {
			return alOr(xaoValidCapSpecWithP(alHead(rem), epset), func() any { return xaoCapSlotP(alHead(rem)) })
		},
	)
}

// Split optional return type, capability spec, and contract clauses from a defun's executable body, mirroring the
// compiler's xa-split-defun-sig + xa-split-defun-contracts.
func xaoSplitDefParts(rest any) any {
	hasRet := (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(stringDowncase(alStr(alHead(rest))), "->") &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest))))
	pre0 := func() any { if alTruthy(hasRet) { return []any{alHead(alTail(rest)), alHead(rest)} }; return nil }()
	rem0 := func() any { if alTruthy(hasRet) { return alTail(alTail(rest)) }; return rest }()
	hasCap := alAnd(
		pairp(rem0),
		func() any {
			return alAnd(pairp(alTail(rem0)), func() any { return xaoCapSlotP(alHead(rem0)) })
		},
	)
	pre1 := func() any { if alTruthy(hasCap) { return alCons(alHead(rem0), pre0) }; return pre0 }()
	rem1 := func() any { if alTruthy(hasCap) { return alTail(rem0) }; return rem0 }()
	return xaoSplitContractsLoop(rem1, pre1)
}

// Split optional return type, capability/effect spec, and contract clauses from a defun's body under `epset`.
func xaoSplitDefPartsWith(rest any, _epset any) any {
	return xaoSplitDefParts(rest)
}

// Def-tail item some compiler pass may read as header syntax: `->`, a capability slot, or a contract form. The module
// rewriter (xa-mod-rw-contracts-body) peels a leading contract even when no body form follows it.
func xaoHdrLikeP(x any) bool {
	return alOr(
		(symbolp(x) && alEqual(alStr(x), "->")),
		func() any {
			return alOr(
				xaoCapSlotP(x),
				func() any {
					return alAnd(
						pairp(x),
						func() any {
							return alAnd(
								symbolp(alHead(x)),
								func() any {
									return func() any {
										hn := stringDowncase(alStr(alHead(x)))
										return (alEqual(hn, "requires") || alEqual(hn, "ensures") || alEqual(hn, "decreases"))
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

// Keep a rewritten def tail parsing as before: a first body form newly turned into header-like syntax gets the original
// first form back, and if the compiler's header split still differs the whole original body is kept.
func xaoDefBodyKeepHeader(prefix any, body any, obody any) any {
	n0 := xaoProperListLen(prefix)
	ob1 := func() any { if (pairp(obody) && alTruthy(xaoHdrLikeP(alHead(obody))) && (!alTruthy(xaoHdrLikeP(alHead(body))))) { return alCons(alHead(body), alTail(obody)) }; return obody }()
	p1, _b1 := xaoSplitDefParts(xaoAppendFast(prefix, ob1))
	if (xaoProperListLen(p1) == n0) {
		return ob1
	} else {
		ob2 := alCons(alHead(body), alTail(obody))
		p2, _b2 := xaoSplitDefParts(xaoAppendFast(prefix, ob2))
		if (xaoProperListLen(p2) == n0) {
			return ob2
		} else {
			return body
		}
	}
}

// Validate a type annotation appearing in a lambda param or bind/mv-let binder under effect scope `epset`, rejecting ! unique types.
func xaoBinderTypeOkWithP(ty any, epset any) bool {
	return xaoTypeExprLoopEff([]any{alCons(ty, true)}, nil, epset, true)
}

// Validate a type annotation appearing in a lambda param or bind/mv-let binder without effect params, rejecting ! unique types.
func xaoBinderTypeOkP(ty any) bool {
	return xaoBinderTypeOkWithP(ty, nil)
}

// Validate one bare or typed (sym T) binder for lambda or bind/mv-let under effect scope `epset` (rejecting ! unique types and `&rest`).
func xaoValidTypedBinderWithP(b any, epset any) bool {
	if ((b == nil) || (symbolp(b) && (!alTruthy(xaoRestKwP(b))))) {
		return true
	} else if (pairp(b) &&
		alTruthy(xaoListLenEq(b, 2)) &&
		((alHead(b) == nil) || (symbolp(alHead(b)) && (!alTruthy(xaoRestKwP(alHead(b))))))) {
		return xaoBinderTypeOkWithP(alHead(alTail(b)), epset)
	} else {
		return nil
	}
}

// Validate one bare or typed (sym T) binder for lambda or bind/mv-let without effect params (rejecting ! unique types).
func xaoValidTypedBinderP(b any) bool {
	return xaoValidTypedBinderWithP(b, nil)
}

// Validate a proper list of mixed bare and typed (sym T) binders under effect scope `epset`.
func xaoValidTypedBindersWithP(bs any, epset any) bool {
	if (bs == nil) {
		return true
	} else if (pairp(bs) && alTruthy(xaoValidTypedBinderWithP(alHead(bs), epset))) {
		return xaoValidTypedBindersWithP(alTail(bs), epset)
	} else {
		return nil
	}
}

// Validate a proper list of mixed bare and typed (sym T) binders for lambda or bind/mv-let without effect params.
func xaoValidTypedBindersP(bs any) bool {
	return xaoValidTypedBindersWithP(bs, nil)
}

// Validate a trailing `&rest` parameter spec (`xs`, `(xs (list T))`, `(xs list)`, aliased list types, or refined in def), rejecting `t`, `&rest`, non-list, or `!unique` types.
func xaoValidRestParamWithP(p any, allowRef bool, tpset any, epset any) bool {
	if (alTruthy(xaoNonNilSymP(p)) && (!(alEq(p, true))) && (!alTruthy(xaoRestKwP(p)))) {
		return true
	} else if (pairp(p) &&
		alTruthy(xaoProperListP(p)) &&
		alTruthy(xaoNonNilSymP(alHead(p))) &&
		(!(alEq(alHead(p), true))) &&
		(!alTruthy(xaoRestKwP(alHead(p))))) {
		n := xaoProperListLen(p)
		return alAnd(
			alOr((n == 2), func() any { return alAnd(allowRef, func() any { return (n == 3) }) }),
			func() any {
				return alAnd(
					xaoExpandAliasForListP(alHead(alTail(p)), xaoTctxAliases(epset)),
					func() any {
						return xaoTypeExprLoopEff([]any{alCons(alHead(alTail(p)), true)}, tpset, epset, true)
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Validate one fixed def/defun parameter spec (bare, typed `(sym T)`, or refined `(sym T pred)`) under type/effect scopes.
func xaoValidDefParamWithP(p any, tpset any, epset any) bool {
	if ((p == nil) || (symbolp(p) && (!alTruthy(xaoRestKwP(p))))) {
		return true
	} else if (pairp(p) &&
		alTruthy(xaoProperListP(p)) &&
		((alHead(p) == nil) || (symbolp(alHead(p)) && (!alTruthy(xaoRestKwP(alHead(p))))))) {
		n := xaoProperListLen(p)
		return alAnd(
			((n == 2) || (n == 3)),
			func() any {
				return xaoTypeExprPWithEff(alHead(alTail(p)), tpset, epset, true)
			},
		)
	} else {
		return nil
	}
}

// Check whether a parameter name duplicates a prior non-`_` parameter (case-insensitively) and extend `seen`.
func xaoParamSeenAdd(p any, seen XaoStrSet) struct{ Head bool; Tail XaoStrSet } {
	ps := xaoParamSym(p)
	if (ps == nil) {
		return alCons(nil, seen)
	} else {
		low := stringDowncase(alStr(ps))
		if alEqual(low, "_") {
			return alCons(true, seen)
		} else if alHas(seen, low) {
			return alCons(nil, seen)
		} else {
			return alCons(true, alPut(seen, low, true))
		}
	}
}

// Tail-recursive parser for fixed parameters plus an optional trailing `&rest <param>` entry, rejecting duplicate parameter names.
func xaoParseParamsLoop(rem any, allowRef bool, allowUniq bool, tpset any, epset any, seen XaoStrSet, acc any) any {
	if (rem == nil) {
		return alValues(true, reverse(acc), nil)
	} else if (!pairp(rem)) {
		return alValues(nil, nil, nil)
	} else {
		p := alHead(rem)
		if alTruthy(xaoRestKwP(p)) {
			if (pairp(alTail(rem)) &&
				(alTail(alTail(rem)) == nil) &&
				alTruthy(xaoValidRestParamWithP(alHead(alTail(rem)), allowRef, tpset, epset)) &&
				alTruthy(alHead(xaoParamSeenAdd(alHead(alTail(rem)), seen)))) {
				return alValues(true, reverse(acc), alHead(alTail(rem)))
			} else {
				return alValues(nil, nil, nil)
			}
		} else {
			ok := func() any { if alTruthy(allowUniq) { return xaoValidDefParamWithP(p, tpset, epset) }; return xaoValidTypedBinderWithP(p, epset) }()
			if (ok == nil) {
				return alValues(nil, nil, nil)
			} else {
				sr := xaoParamSeenAdd(p, seen)
				if (alHead(sr) == nil) {
					return alValues(nil, nil, nil)
				} else {
					return xaoParseParamsLoop(alTail(rem), allowRef, allowUniq, tpset, epset, alTail(sr), alCons(p, acc))
				}
			}
		}
	}
}

// Parse and validate a function or lambda parameter list into `(values ok-p fixed-params rest-param)`, accepting trailing `&rest (xs (list T))`.
func xaoParseParamsWith(params any, allowRef bool, allowUniq bool, tpset any, epset any) (any, any, any) {
	if (!alTruthy(xaoProperListP(params))) {
		return nil, nil, nil
	} else {
		return xaoParseParamsLoop(params, allowRef, allowUniq, tpset, epset, map[any]any{}, nil)
	}
}

// Parse and validate a parameter list with def-style options (refinements and top-level `!unique` allowed, trailing `&rest (xs (list T))` supported).
func xaoParseParams(params any) any {
	return xaoParseParamsWith(params, true, true, nil, nil)
}

// Validate a lambda parameter list under effect scope `epset`, accepting typed binders and optional trailing `&rest (xs (list T))`.
func xaoValidLambdaParamsWithP(params any, epset any) bool {
	ok, _fps, _rp := xaoParseParamsWith(params, nil, nil, nil, epset)
	return ok
}

// Split a lambda form into (values valid-p params ret-prefix body) under effect scope `epset`, validating typed/rest params and optional -> RetType.
func xaoSplitLambdaPartsWith(expr any, epset any) (any, any, any, any) {
	if (!(pairp(expr) &&
		alTruthy(xaoProperListP(expr)) &&
		(xaoProperListLen(expr) >= 3) &&
		alTruthy(xaoProperListP(alHead(alTail(expr)))) &&
		alTruthy(xaoValidLambdaParamsWithP(alHead(alTail(expr)), epset)))) {
		return nil, nil, nil, nil
	} else {
		params := alHead(alTail(expr))
		rest := alTail(alTail(expr))
		if (pairp(rest) && symbolp(alHead(rest)) && alEqual(stringDowncase(alStr(alHead(rest))), "->")) {
			if (pairp(alTail(rest)) &&
				pairp(alTail(alTail(rest))) &&
				alTruthy(xaoBinderTypeOkWithP(alHead(alTail(rest)), epset))) {
				return true, params, []any{alHead(rest), alHead(alTail(rest))}, alTail(alTail(rest))
			} else {
				return nil, nil, nil, nil
			}
		} else {
			return true, params, nil, rest
		}
	}
}

// Split a lambda form into (values valid-p params ret-prefix body) without enclosing effect params.
func xaoSplitLambdaParts(expr any) any {
	return xaoSplitLambdaPartsWith(expr, nil)
}

// Return true if a lambda form has valid (non-unique) typed/bare params and optional -> RetType under `epset`.
func xaoValidLambdaFormWithP(expr any, epset any) bool {
	ok, _ps, _rp, _body := xaoSplitLambdaPartsWith(expr, epset)
	return ok
}

// Return true if a lambda form has valid (non-unique) typed/bare params and a valid optional -> RetType before a non-empty body.
func xaoValidLambdaFormP(expr any) bool {
	return xaoValidLambdaFormWithP(expr, nil)
}

// Push let/par-let binding RHS expressions with their enclosing shadow map onto the purity worklist.
func xaoPushBindValsSh(binds any, sh any, stk any) any {
	if (binds == nil) {
		return stk
	} else {
		b := alHead(binds)
		if (pairp(b) && pairp(alTail(b))) {
			return xaoPushBindValsSh(alTail(binds), sh, alCons(alCons(alHead(alTail(b)), sh), stk))
		} else {
			return xaoPushBindValsSh(alTail(binds), sh, stk)
		}
	}
}

// Add all variable names bound by a let/par-let binding list to the shadow map.
func xaoExtendBindShadow(binds any, sh any) any {
	if (binds == nil) {
		return sh
	} else {
		vs := xaoBindVarSym(alHead(binds))
		if (vs == nil) {
			return xaoExtendBindShadow(alTail(binds), sh)
		} else {
			return xaoExtendBindShadow(alTail(binds), alPut(sh, vs, true))
		}
	}
}

// Push let* binding RHSes and body onto the purity worklist while incrementally updating shadowing.
func xaoPushLetstarSh(binds any, sh any, body any, stk any) any {
	if (binds == nil) {
		return xaoPushExprsSh(body, sh, stk)
	} else {
		b := alHead(binds)
		vs := xaoBindVarSym(b)
		stk1 := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(alHead(alTail(b)), sh), stk) }; return stk }()
		sh1 := func() any { if (vs == nil) { return sh }; return alPut(sh, vs, true) }()
		return xaoPushLetstarSh(alTail(binds), sh1, body, stk1)
	}
}

// Push a list of expressions paired with a shared shadow map onto the purity worklist.
func xaoPushExprsSh[A any, B any](exprs []A, sh B, stk []struct{ Head A; Tail B }) []struct{ Head A; Tail B } {
	if (exprs == nil) {
		return stk
	} else {
		return xaoPushExprsSh(alTail(exprs), sh, alCons(alCons(alHead(exprs), sh), stk))
	}
}

// Push all subexpressions of cond clauses onto the purity worklist.
func xaoPushCondClausesSh(clauses any, sh any, stk any) any {
	if (clauses == nil) {
		return stk
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl))) {
			return xaoPushCondClausesSh(alTail(clauses), sh, xaoPushExprsSh(cl, sh, stk))
		} else {
			return xaoPushCondClausesSh(alTail(clauses), sh, stk)
		}
	}
}

// Push case branch body expressions (skipping literal match keys) onto the purity worklist.
func xaoPushCaseClausesSh(clauses any, sh any, stk any) any {
	if (clauses == nil) {
		return stk
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl))) {
			return xaoPushCaseClausesSh(alTail(clauses), sh, xaoPushExprsSh(alTail(cl), sh, stk))
		} else {
			return xaoPushCaseClausesSh(alTail(clauses), sh, stk)
		}
	}
}

// Return true if an expression is a non-zero integer literal (making / and mod safe from division by zero).
func xaoNonzeroIntLitP(x any) any {
	return (numberp(x) && (!f64p(x)) && (!(x == 0)))
}

// Validate one let/let*/par-let binding pair `(var rhs)` or `((var T) rhs)` under type/effect scopes (allowing top-level `!unique`, rejecting `&rest` and invalid types).
func xaoValidLetBindWithP(b any, tpset any, epset any) bool {
	if (!(pairp(b) && alTruthy(xaoListLenEq(b, 2)))) {
		return nil
	} else {
		lhs := alHead(b)
		if ((lhs == nil) || (symbolp(lhs) && (!alTruthy(xaoRestKwP(lhs))))) {
			return true
		} else if (pairp(lhs) &&
			alTruthy(xaoListLenEq(lhs, 2)) &&
			((alHead(lhs) == nil) || (symbolp(alHead(lhs)) && (!alTruthy(xaoRestKwP(alHead(lhs))))))) {
			return xaoTypeExprPWithEff(alHead(alTail(lhs)), tpset, epset, true)
		} else {
			return nil
		}
	}
}

// Verify that a let/let*/par-let binding list has valid binder shapes and valid type annotations under `tpset`/`epset`.
func xaoValidLetBindsWithP(binds any, tpset any, epset any) bool {
	if (binds == nil) {
		return true
	} else if (!pairp(binds)) {
		return nil
	} else if alTruthy(xaoValidLetBindWithP(alHead(binds), tpset, epset)) {
		return xaoValidLetBindsWithP(alTail(binds), tpset, epset)
	} else {
		return nil
	}
}

// Verify that a let/let* binding list consists solely of well-formed 2-element (var rhs) or ((var T) rhs) entries.
func xaoValidLetBindsP(binds any) bool {
	return xaoValidLetBindsWithP(binds, nil, nil)
}

// Verify that every cond clause is a non-empty proper list.
func xaoValidCondClausesP(clauses any) any {
	if (clauses == nil) {
		return true
	} else if (!pairp(clauses)) {
		return nil
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl))) {
			return xaoValidCondClausesP(alTail(clauses))
		} else {
			return nil
		}
	}
}

// Verify that every case clause is a proper list with at least a key and body expression.
func xaoValidCaseClausesP(clauses any) any {
	if (clauses == nil) {
		return true
	} else if (!pairp(clauses)) {
		return nil
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl))) {
			return xaoValidCaseClausesP(alTail(clauses))
		} else {
			return nil
		}
	}
}

// Split a match/recv-match clause into pattern, optional :when guard, and body expressions.
func xaoSplitMatchClause(cl any) (any, any, any, any, any) {
	pat := alHead(cl)
	crest := alTail(cl)
	if (pairp(crest) &&
		symbolp(alHead(crest)) &&
		alEqual(stringDowncase(alStr(alHead(crest))), ":when") &&
		pairp(alTail(crest)) &&
		pairp(alTail(alTail(crest)))) {
		return pat, true, alHead(alTail(crest)), alTail(alTail(crest)), alHead(crest)
	} else {
		return pat, nil, nil, crest, nil
	}
}

// Verify that every match clause is well-formed, including any :when guard and body.
func xaoValidMatchClausesP(clauses any) any {
	if (clauses == nil) {
		return true
	} else if (!pairp(clauses)) {
		return nil
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl))) {
			crest := alTail(cl)
			if (pairp(crest) &&
				symbolp(alHead(crest)) &&
				alEqual(stringDowncase(alStr(alHead(crest))), ":when")) {
				if (pairp(alTail(crest)) && pairp(alTail(alTail(crest)))) {
					return xaoValidMatchClausesP(alTail(clauses))
				} else {
					return nil
				}
			} else {
				return xaoValidMatchClausesP(alTail(clauses))
			}
		} else {
			return nil
		}
	}
}

// Push match guards and bodies onto the purity worklist with pattern-bound variables shadowed.
func xaoPushMatchClausesSh(clauses any, sh any, stk any) any {
	if (clauses == nil) {
		return stk
	} else {
		cl := alHead(clauses)
		pat, hasG, guard, body, _wkw := xaoSplitMatchClause(cl)
		pvars := xaoCollectMatchPatVars(pat, nil)
		csh := xaoShadowAddSyms(pvars, sh)
		stk1 := xaoPushExprsSh(body, csh, stk)
		stk2 := func() any { if alTruthy(hasG) { return alCons(alCons(guard, csh), stk1) }; return stk1 }()
		return xaoPushMatchClausesSh(alTail(clauses), sh, stk2)
	}
}

// Iterative shadow-, impurity-, and type-context-aware classifier certifying expressions are non-effectful (totality is checked separately by xao-total-expr-ctx-p).
func xaoPureExprLoopCtx(stk any, impureFns any, tctx any) any {
	if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		expr := alHead(item)
		sh := alTail(item)
		rem := alTail(stk)
		if (!pairp(expr)) {
			return xaoPureExprLoopCtx(rem, impureFns, tctx)
		} else {
			hd := alHead(expr)
			if (!symbolp(hd)) {
				return nil
			} else if alEq(hd, alSym("quote")) {
				return xaoPureExprLoopCtx(rem, impureFns, tctx)
			} else if alEq(hd, alSym("lambda")) {
				if alTruthy(xaoValidLambdaFormWithP(expr, tctx)) {
					return xaoPureExprLoopCtx(rem, impureFns, tctx)
				} else {
					return nil
				}
			} else if (alEq(hd, alSym("recv-match")) ||
				alEq(hd, alSym("module")) ||
				alEq(hd, alSym("import")) ||
				alEq(hd, alSym("future")) ||
				alEq(hd, alSym("->>"))) {
				return nil
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) && pairp(alTail(expr))) {
				binds := alHead(alTail(expr))
				body := alTail(alTail(expr))
				if (alTruthy(xaoProperListP(binds)) &&
					alTruthy(xaoProperListP(body)) &&
					alTruthy(xaoValidLetBindsWithP(binds, nil, tctx))) {
					bsh := xaoExtendBindShadow(binds, sh)
					stk1 := xaoPushExprsSh(body, bsh, rem)
					stk2 := xaoPushBindValsSh(binds, sh, stk1)
					return xaoPureExprLoopCtx(stk2, impureFns, tctx)
				} else {
					return nil
				}
			} else if (alEq(hd, alSym("let*")) && pairp(alTail(expr))) {
				binds := alHead(alTail(expr))
				body := alTail(alTail(expr))
				if (alTruthy(xaoProperListP(binds)) &&
					alTruthy(xaoProperListP(body)) &&
					alTruthy(xaoValidLetBindsWithP(binds, nil, tctx))) {
					return xaoPureExprLoopCtx(xaoPushLetstarSh(binds, sh, body, rem), impureFns, tctx)
				} else {
					return nil
				}
			} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
				pairp(alTail(expr)) &&
				pairp(alTail(alTail(expr)))) {
				vars := alHead(alTail(expr))
				rhs := nth(2, expr)
				body := alTail(alTail(alTail(expr)))
				if (alTruthy(xaoProperListP(vars)) &&
					alTruthy(xaoProperListP(body)) &&
					pairp(body) &&
					alTruthy(xaoValidTypedBindersWithP(vars, tctx))) {
					bsh := xaoShadowAddParams(vars, sh)
					stk1 := xaoPushExprsSh(body, bsh, rem)
					return xaoPureExprLoopCtx(alCons(alCons(rhs, sh), stk1), impureFns, tctx)
				} else {
					return nil
				}
			} else if alEq(hd, alSym("cond")) {
				if (alTruthy(xaoProperListP(alTail(expr))) && alTruthy(xaoValidCondClausesP(alTail(expr)))) {
					return xaoPureExprLoopCtx(xaoPushCondClausesSh(alTail(expr), sh, rem), impureFns, tctx)
				} else {
					return nil
				}
			} else if (alEq(hd, alSym("case")) && pairp(alTail(expr))) {
				if (alTruthy(xaoProperListP(alTail(alTail(expr)))) &&
					alTruthy(xaoValidCaseClausesP(alTail(alTail(expr))))) {
					scrut := alHead(alTail(expr))
					stk1 := xaoPushCaseClausesSh(alTail(alTail(expr)), sh, rem)
					return xaoPureExprLoopCtx(alCons(alCons(scrut, sh), stk1), impureFns, tctx)
				} else {
					return nil
				}
			} else if (alEq(hd, alSym("match")) && pairp(alTail(expr))) {
				if (alTruthy(xaoProperListP(alTail(alTail(expr)))) &&
					alTruthy(xaoValidMatchClausesP(alTail(alTail(expr))))) {
					scrut := alHead(alTail(expr))
					stk1 := xaoPushMatchClausesSh(alTail(alTail(expr)), sh, rem)
					return xaoPureExprLoopCtx(alCons(alCons(scrut, sh), stk1), impureFns, tctx)
				} else {
					return nil
				}
			} else if (alEq(hd, alSym("if")) ||
				alEq(hd, alSym("and")) ||
				alEq(hd, alSym("or")) ||
				alEq(hd, alSym("progn")) ||
				alEq(hd, alSym("with-arena"))) {
				if alTruthy(xaoProperListP(alTail(expr))) {
					return xaoPureExprLoopCtx(xaoPushExprsSh(alTail(expr), sh, rem), impureFns, tctx)
				} else {
					return nil
				}
			} else if (alHas(sh, hd) || ((!(impureFns == nil)) && alHas(impureFns, hd))) {
				return nil
			} else if ((alEq(hd, alSym("/")) || alEq(hd, alSym("mod"))) &&
				alTruthy(xaoListLenEq(alTail(expr), 2)) &&
				alTruthy(xaoNonzeroIntLitP(nth(2, expr)))) {
				return xaoPureExprLoopCtx(xaoPushExprsSh(alTail(expr), sh, rem), impureFns, tctx)
			} else if alTruthy(xaoPureOpP(hd)) {
				if alTruthy(xaoProperListP(alTail(expr))) {
					return xaoPureExprLoopCtx(xaoPushExprsSh(alTail(expr), sh, rem), impureFns, tctx)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Iterative shadow- and impurity-aware classifier certifying expressions are non-effectful without extra effect/alias context.
func xaoPureExprLoop(stk any, impureFns any) any {
	return xaoPureExprLoopCtx(stk, impureFns, nil)
}

// Check expression purity under a given lexical shadow map, impure-function set, and effect/alias context `tctx`.
func xaoPureExprShCtxP(expr any, sh any, impureFns any, tctx any) any {
	return xaoPureExprLoopCtx([]any{alCons(expr, sh)}, impureFns, tctx)
}

// Check expression purity under a given lexical shadow map and interprocedural impure-function set.
func xaoPureExprShP(expr any, sh any, impureFns any) any {
	return xaoPureExprLoopCtx([]any{alCons(expr, sh)}, impureFns, nil)
}

// Check expression purity with an empty shadow map and a given interprocedural impure-function set.
func xaoPureExprWithP(expr any, impureFns any) any {
	return xaoPureExprLoopCtx([]any{alCons(expr, map[any]any{})}, impureFns, nil)
}

// Check expression purity using only built-in pure operators and empty shadowing.
func xaoPureExprP(expr any) any {
	return xaoPureExprLoopCtx([]any{alCons(expr, map[any]any{})}, nil, nil)
}

// Unwrap the active type-declaration map from either a bare map or a `#(tdecls aliases mod-tdecls)` bundle.
// local
func xaoEnvAl(env any) any {
	if (vecp(env) && (alLen(env) == 3) && alEq(alAt(env, 0), alSym("tdecls"))) {
		return alAt(env, 1)
	} else {
		return env
	}
}

// Unwrap the module type-declaration table from a `#(tdecls aliases mod-tdecls)` bundle, or nil.
// local
func xaoEnvMt(env any) any {
	if (vecp(env) && (alLen(env) == 3) && alEq(alAt(env, 0), alSym("tdecls"))) {
		return alAt(env, 2)
	} else {
		return nil
	}
}

// Pack a type-declaration map and module type-declaration table into one opaque environment bundle.
// local
func xaoPackTdecls(al any, mt any) any {
	return []any{alSym("tdecls"), al, mt}
}

// Inter-procedural impurity fixpoint across top-level def/defun forms with `(type ...)` alias scope `aliases`.
func xaoScanDefunsImpurePassModA(forms []any, modPfx any, imp XaoSymSet, chg bool, aliases any) struct{ Head bool; Tail XaoSymSet } {
	if (forms == nil) {
		return alCons(chg, imp)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			(xaoProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			mpfx := stringDowncase(alStr(alHead(alTail(f))))
			mar := xaoCollectAndValidateAliasesWith(alTail(alTail(f)), xaoEnvAl(aliases), xaoEnvMt(aliases))
			mal := func() any { if alTruthy(alAt(mar, 0)) { return xaoPackTdecls(alAt(mar, 1), alAt(mar, 2)) }; return aliases }()
			sub := xaoScanDefunsImpurePassModA(alTail(alTail(f)), mpfx, imp, chg, mal)
			return xaoScanDefunsImpurePassModA(
				alTail(forms),
				modPfx,
				alTail(sub),
				alOr(chg, func() any { return alHead(sub) }),
				aliases,
			)
		} else if (pairp(f) &&
			alTruthy(xaoDefunHeadP(alHead(f))) &&
			(xaoProperListLen(f) >= 4) &&
			alTruthy(xaoFnHdrValidP(alHead(alTail(f))))) {
			fhdr := alHead(alTail(f))
			fname := xaoFnHdrName(fhdr)
			eparams := xaoFnHdrEparams(fhdr)
			epset := xaoEparamsSet(eparams, map[any]any{})
			tpset := xaoTparamsSet(xaoFnHdrTparams(fhdr), map[any]any{})
			tctx := xaoMakeTctxFull(epset, xaoEnvAl(aliases), tpset)
			qsym := func() any { if (modPfx == nil) { return fname }; return alSym(alCat(modPfx, "/", stringDowncase(alStr(fname)))) }()
			params := nth(2, f)
			if (alHas(imp, fname) && alHas(imp, qsym)) {
				return xaoScanDefunsImpurePassModA(alTail(forms), modPfx, imp, chg, aliases)
			} else {
				pre, body := xaoSplitDefPartsWith(alTail(alTail(alTail(f))), epset)
				pok := func() any {
					ok, _fps, _rp := xaoParseParamsWith(params, true, true, tpset, tctx)
					return ok
				}()
				sh := func() any { if alTruthy(pok) { return xaoShadowAddParams(params, map[any]any{}) }; return map[any]any{} }()
				hasEff := alOr((!(eparams == nil)), func() any { return xaoPrefixHasCapP(pre, epset) })
				if (alTruthy(pok) &&
					(hasEff == nil) &&
					alTruthy(xaoPureExprLoopCtx(xaoPushExprsSh(body, sh, nil), imp, tctx))) {
					return xaoScanDefunsImpurePassModA(alTail(forms), modPfx, imp, chg, aliases)
				} else {
					return xaoScanDefunsImpurePassModA(
						alTail(forms),
						modPfx,
						alPut(alPut(imp, fname, true), qsym, true),
						true,
						aliases,
					)
				}
			}
		} else {
			return xaoScanDefunsImpurePassModA(alTail(forms), modPfx, imp, chg, aliases)
		}
	}
}

// Inter-procedural impurity fixpoint across top-level def/defun forms without pre-collected aliases.
func xaoScanDefunsImpurePassMod(forms []any, modPfx any, imp XaoSymSet, chg bool) struct{ Head bool; Tail XaoSymSet } {
	return xaoScanDefunsImpurePassModA(forms, modPfx, imp, chg, nil)
}

// Run one top-level pass marking functions with impure bodies in the interprocedural impurity map.
func xaoScanDefunsImpurePassA(forms []any, imp XaoSymSet, chg bool, aliases any) struct{ Head bool; Tail XaoSymSet } {
	return xaoScanDefunsImpurePassModA(forms, nil, imp, chg, aliases)
}

// Run one top-level pass marking functions with impure bodies without alias context.
func xaoScanDefunsImpurePass(forms []any, imp XaoSymSet, chg bool) struct{ Head bool; Tail XaoSymSet } {
	return xaoScanDefunsImpurePassModA(forms, nil, imp, chg, nil)
}

// Iterate the interprocedural impurity scan until fixed point or pass cap with alias context `aliases`.
func xaoFindImpureDefunsLoopA(forms []any, imp XaoSymSet, lim int64, aliases any) XaoSymSet {
	if (lim <= 0) {
		return imp
	} else {
		res := xaoScanDefunsImpurePassA(forms, imp, nil, aliases)
		if (alHead(res) == nil) {
			return alTail(res)
		} else {
			return xaoFindImpureDefunsLoopA(forms, alTail(res), alWrap((lim - 1)), aliases)
		}
	}
}

// Compute the set of top-level and module-qualified functions that may have side effects under `aliases`.
func xaoFindImpureDefunsWith(forms []any, aliases any) XaoSymSet {
	return xaoFindImpureDefunsLoopA(forms, map[any]any{}, 16, aliases)
}

// Compute the set of top-level and module-qualified functions that may have side effects (auto-collecting top-level aliases).
func xaoFindImpureDefuns(forms []any) XaoSymSet {
	ar := xaoCollectAndValidateAliases(forms, map[any]any{})
	return xaoFindImpureDefunsLoopA(
		forms,
		map[any]any{},
		16,
		func() any { if alTruthy(alHead(ar)) { return alTail(ar) }; return nil }(),
	)
}

// Recursively compile each argument pattern of an operator application pattern.
func xaoCompilePatArgs(args any, vars any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		return xaoCompilePatArgs(alTail(args), vars, alCons(xaoCompilePat(alHead(args), vars), acc))
	}
}

// Compile an S-expression rewrite pattern into tagged pvar, plit, and papp nodes.
func xaoCompilePat(sexp any, vars any) any {
	if (symbolp(sexp) && alTruthy(member(sexp, vars))) {
		return alCons(alSym("pvar"), sexp)
	} else if (!pairp(sexp)) {
		return alCons(alSym("plit"), sexp)
	} else if (symbolp(alHead(sexp)) && alEq(alHead(sexp), alSym("quote"))) {
		return alCons(alSym("plit"), sexp)
	} else if (symbolp(alHead(sexp)) && alTruthy(xaoProperListP(sexp))) {
		return []any{alSym("papp"), alHead(sexp), xaoCompilePatArgs(alTail(sexp), vars, nil)}
	} else {
		return alCons(alSym("plit"), sexp)
	}
}

// Collect pattern variables in left-to-right pre-order to detect reordering, duplication, or drops.
func xaoPatVarSeqLoop(stk any, acc any) any {
	if (stk == nil) {
		return reverse(acc)
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		tag := alHead(p)
		if alEq(tag, alSym("pvar")) {
			return xaoPatVarSeqLoop(rem, alCons(alTail(p), acc))
		} else if alEq(tag, alSym("papp")) {
			return xaoPatVarSeqLoop(xaoAppendFast(nth(2, p), rem), acc)
		} else {
			return xaoPatVarSeqLoop(rem, acc)
		}
	}
}

// Return the ordered sequence of pattern variable occurrences in a compiled pattern.
func xaoPatVarSeq(pat any) any {
	return xaoPatVarSeqLoop([]any{pat}, nil)
}

// Count total nodes in a compiled pattern using an explicit stack.
func xaoPatSizeLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if alEq(alHead(p), alSym("papp")) {
			return xaoPatSizeLoop(xaoAppendFast(nth(2, p), rem), alWrap((acc + 1)))
		} else {
			return xaoPatSizeLoop(rem, alWrap((acc + 1)))
		}
	}
}

// Return the AST node size of a compiled pattern for tiered rewrite scheduling.
func xaoPatSize(pat any) any {
	return xaoPatSizeLoop([]any{pat}, 0)
}

// Deduplicate a list of symbols while preserving first-occurrence order.
func xaoUniqSymsLoop(xs XaoSymList, acc XaoSymList) XaoSymList {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaoUniqSymsLoop(alTail(xs), xaoAddUniqSym(alHead(xs), acc))
	}
}

// Check that every required element appears in a list of available elements.
func xaoAllInListP[A any](need []A, have []A) bool {
	if (need == nil) {
		return true
	} else if alTruthy(member(alHead(need), have)) {
		return xaoAllInListP(alTail(need), have)
	} else {
		return nil
	}
}

// Construct a compiled 11-slot rewrite law vector with explicit purity and type/totality guards.
func xaoMakeLawEx(name AlSym, isBidi bool, vars XaoSymList, lhsSexp any, rhsSexp any, fpure XaoSymList, bpure XaoSymList, fwdReqs XaoReqList, bwdReqs XaoReqList) []any {
	plhs := xaoCompilePat(lhsSexp, vars)
	prhs := xaoCompilePat(rhsSexp, vars)
	lseq := xaoPatVarSeq(plhs)
	rseq := xaoPatVarSeq(prhs)
	luniq := xaoUniqSymsLoop(lseq, nil)
	runiq := xaoUniqSymsLoop(rseq, nil)
	allv := xaoUniqSymsLoop(xaoAppendFast(luniq, runiq), nil)
	lsz := xaoPatSize(plhs)
	rsz := xaoPatSize(prhs)
	return []any{name, isBidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, fwdReqs, bwdReqs}
}

// Build (var . total) guard requirements for every variable in `vars`.
func xaoTotalReqsForVars(vars XaoSymList, acc XaoReqList) XaoReqList {
	if (vars == nil) {
		return reverse(acc)
	} else {
		return xaoTotalReqsForVars(alTail(vars), alCons(alCons(alHead(vars), alSym("total")), acc))
	}
}

// Construct a custom rewrite law vector, requiring purity and totality for any variable reordered, dropped, or duplicated.
func xaoMakeLaw(name AlSym, isBidi bool, vars XaoSymList, lhsSexp any, rhsSexp any) []any {
	plhs := xaoCompilePat(lhsSexp, vars)
	prhs := xaoCompilePat(rhsSexp, vars)
	lseq := xaoPatVarSeq(plhs)
	rseq := xaoPatVarSeq(prhs)
	luniq := xaoUniqSymsLoop(lseq, nil)
	runiq := xaoUniqSymsLoop(rseq, nil)
	allv := xaoUniqSymsLoop(xaoAppendFast(luniq, runiq), nil)
	sameSeq := alEqual(lseq, rseq)
	fpure := func() any { if alTruthy(sameSeq) { return nil }; return allv }()
	bpure := func() any { if alTruthy(sameSeq) { return nil }; return allv }()
	treqs := func() any { if alTruthy(sameSeq) { return nil }; return xaoTotalReqsForVars(allv, nil) }()
	lsz := xaoPatSize(plhs)
	rsz := xaoPatSize(prhs)
	return []any{name, isBidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, treqs, treqs}
}

// Return the symbol name of a compiled rewrite law.
func xaoLawName(law []any) AlSym {
	return alAt(law, 0)
}

// Return true if a compiled rewrite law is bidirectional.
func xaoLawBidi(law []any) bool {
	return alAt(law, 1)
}

// Return the deduplicated pattern variable list of a compiled law.
func xaoLawVars(law []any) XaoSymList {
	return alAt(law, 2)
}

// Return the compiled LHS pattern of a rewrite law.
func xaoLawLhs(law []any) any {
	return alAt(law, 3)
}

// Return the compiled RHS pattern of a rewrite law.
func xaoLawRhs(law []any) any {
	return alAt(law, 4)
}

// Return the list of pattern variables that must be pure for forward (LHS->RHS) application.
func xaoLawFwdPure(law []any) XaoSymList {
	return alAt(law, 5)
}

// Return the list of pattern variables that must be pure for backward (RHS->LHS) application.
func xaoLawBwdPure(law []any) XaoSymList {
	return alAt(law, 6)
}

// Return the compiled LHS pattern node size.
func xaoLawLhsSz(law []any) int64 {
	return alAt(law, 7)
}

// Return the compiled RHS pattern node size.
func xaoLawRhsSz(law []any) int64 {
	return alAt(law, 8)
}

// Return type/totality guard requirements for forward (LHS->RHS) law application.
func xaoLawFwdReqs(law []any) XaoReqList {
	if (alLen(law) >= 11) {
		return alAt(law, 9)
	} else {
		panic("non-exhaustive")
	}
}

// Return type/totality guard requirements for backward (RHS->LHS) law application.
func xaoLawBwdReqs(law []any) XaoReqList {
	return alVecGetOr(law, 10, nil)
}

// Reject unsafe rewrite directions with bare-variable LHS or unbound RHS variables.
func xaoDirSafeP(pat any, repl any) bool {
	if alEq(alHead(pat), alSym("pvar")) {
		return nil
	} else {
		lv := xaoPatVarSeq(pat)
		rv := xaoPatVarSeq(repl)
		return xaoAllInListP(rv, lv)
	}
}

// Insert compiled laws into a linear HAMT map keyed by law name.
func xaoBuildLawMapLoop(laws [][]any, m XaoUniqLawMap) XaoUniqLawMap {
	if (laws == nil) {
		return m
	} else {
		law := alHead(laws)
		return xaoBuildLawMapLoop(alTail(laws), alPut(m, xaoLawName(law), law))
	}
}

// Build a name-indexed lookup map of compiled rewrite laws for the proof verifier and cert emitter.
func xaoBuildLawMap(laws [][]any) XaoLawMap {
	return xaoBuildLawMapLoop(laws, map[any]any{})
}

// Parse and structurally validate one custom (law ...) or (bidi-law ...) S-expression.
func xaoParseLawForm(form any) any {
	if (!(pairp(form) && alTruthy(xaoListLenEq(form, 5)))) {
		return alCons(nil, alCat("invalid law form (expected 5 elements): ", formatSexp(form)))
	} else {
		hd := nth(0, form)
		name := nth(1, form)
		vars := nth(2, form)
		lhs := nth(3, form)
		rhs := nth(4, form)
		if (!(alEq(hd, alSym("law")) || alEq(hd, alSym("bidi-law")))) {
			return alCons(nil, alCat("expected law or bidi-law, got: ", formatSexp(hd)))
		} else if (!symbolp(name)) {
			return alCons(nil, alCat("law name must be symbol: ", formatSexp(name)))
		} else if (!(alTruthy(xaoProperListP(vars)) && alTruthy(xaoAllSymbolsP(vars)))) {
			return alCons(nil, alCat("law vars must be symbol list: ", formatSexp(vars)))
		} else {
			isBidi := alEq(hd, alSym("bidi-law"))
			law := xaoMakeLaw(name, isBidi, vars, lhs, rhs)
			if (!(alTruthy(xaoDirSafeP(xaoLawLhs(law), xaoLawRhs(law))))) {
				return alCons(nil, alCat("unsafe law LHS->RHS (bare var or unbound RHS var): ", alStr(name)))
			} else if (alTruthy(isBidi) && (!(alTruthy(xaoDirSafeP(xaoLawRhs(law), xaoLawLhs(law)))))) {
				return alCons(nil, alCat("unsafe bidi-law RHS->LHS: ", alStr(name)))
			} else {
				return alCons(true, law)
			}
		}
	}
}

// Randomised differential sanity check for USER-SUPPLIED laws.  Both sides are evaluated
// with the runtime's integer semantics: + - * are unbounded integers, fx+ fx- fx* wrap to the signed 61-bit
// fixnum range exactly like the native fx ops, fxand/fxor/fxxor act on 61-bit values.  Variables are sampled
// from 0, +-1, small values, powers of two up to 2^62 (and +-1 around them), values around the fixnum limits and
// pseudo-random 61-bit integers.  A law whose sides are evaluable and ever differ is rejected.  Laws using any
// operator or literal we cannot evaluate here are not checked (trusted; a per-law note is printed on stderr).
// This is a sanity filter, NOT a proof.
// Compute 2^k as an exact integer for 61-bit fixnum wraparound and differential law sampling.
func xaoLsPow2(k any) any {
	if (k <= 0) {
		return 1
	} else if (k < 60) {
		return alWrap(alShl(1, k))
	} else if (k == 60) {
		return 1152921504606846976
	} else if (k == 61) {
		return 2305843009213693952
	} else if (k == 62) {
		return 4611686018427387904
	} else {
		return (2 * xaoLsPow2(alWrap((k - 1))))
	}
}

// Wrap an unbounded integer into Alien's signed 61-bit fixnum range for differential law testing.
func xaoLsFixWrap(v any) any {
	return (alMod((v + 1152921504606846976), 2305843009213693952) - 1152921504606846976)
}

// Return true if an operator is a 61-bit wrapping/bitwise fixnum op handled by the law sanity checker.
func xaoLsFixOpP(op any) any {
	return (alEq(op, alSym("fx+")) ||
		alEq(op, alSym("fx-")) ||
		alEq(op, alSym("fx*")) ||
		alEq(op, alSym("fxand")) ||
		alEq(op, alSym("fxor")) ||
		alEq(op, alSym("fxxor")))
}

// Evaluate all argument patterns under a sampled integer environment, short-circuiting if unevaluable.
func xaoLsEvalArgs(args any, env any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		r := xaoLsEval(alHead(args), env)
		if (r == nil) {
			return nil
		} else {
			return xaoLsEvalArgs(alTail(args), env, alCons(alTail(r), acc))
		}
	}
}

// Fold variadic unbounded +, -, or * across evaluated integer arguments in the law sanity checker.
func xaoLsFold(op any, xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if alEq(op, alSym("+")) {
		return xaoLsFold(op, alTail(xs), (acc + alHead(xs)))
	} else if alEq(op, alSym("-")) {
		return xaoLsFold(op, alTail(xs), (acc - alHead(xs)))
	} else if alEq(op, alSym("*")) {
		return xaoLsFold(op, alTail(xs), (acc * alHead(xs)))
	} else {
		return acc
	}
}

// Apply exact integer or 61-bit wrapping fixnum semantics during differential custom-law testing.
func xaoLsApply(op any, vs any) any {
	if (vs == nil) {
		return nil
	} else if ((alEq(op, alSym("+")) || alEq(op, alSym("-")) || alEq(op, alSym("*"))) && (alTail(vs) == nil)) {
		if alEq(op, alSym("-")) {
			return alCons(true, (0 - alHead(vs)))
		} else {
			return alCons(true, alHead(vs))
		}
	} else if (alEq(op, alSym("+")) || alEq(op, alSym("-")) || alEq(op, alSym("*"))) {
		return alCons(true, xaoLsFold(op, alTail(vs), alHead(vs)))
	} else if alTruthy(xaoLsFixOpP(op)) {
		if (pairp(alTail(vs)) && (alTail(alTail(vs)) == nil)) {
			a := xaoLsFixWrap(alHead(vs))
			b := xaoLsFixWrap(alHead(alTail(vs)))
			return alCons(true, func() any {
				if alEq(op, alSym("fx+")) {
					return xaoLsFixWrap((a + b))
				} else if alEq(op, alSym("fx-")) {
					return xaoLsFixWrap((a - b))
				} else if alEq(op, alSym("fx*")) {
					return xaoLsFixWrap((a * b))
				} else if alEq(op, alSym("fxand")) {
					return (a & b)
				} else if alEq(op, alSym("fxor")) {
					return (a | b)
				} else {
					return (a ^ b)
				}
			}())
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// pat: compiled pattern; returns (cons t int) or nil when not evaluable
func xaoLsEval(pat any, env any) any {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		v := alGet(env, alTail(pat))
		if (v == nil) {
			return nil
		} else {
			return alCons(true, alHead(v))
		}
	} else if alEq(tag, alSym("plit")) {
		if alTruthy(xaoIntLitP(alTail(pat))) {
			return alCons(true, alTail(pat))
		} else {
			return nil
		}
	} else if alEq(tag, alSym("papp")) {
		vs := xaoLsEvalArgs(nth(2, pat), env, nil)
		if ((vs == nil) && (!(nth(2, pat) == nil))) {
			return nil
		} else {
			return xaoLsApply(nth(1, pat), vs)
		}
	} else {
		return nil
	}
}

// first thing in pat the evaluator cannot handle (operator name / literal text), or nil
func xaoLsUnsupportedArgs(args any) any {
	if (args == nil) {
		return nil
	} else {
		r := xaoLsUnsupported(alHead(args))
		if alTruthy(r) {
			return r
		} else {
			return xaoLsUnsupportedArgs(alTail(args))
		}
	}
}

// Return the first operator or non-integer literal in a pattern that the differential law checker cannot evaluate.
func xaoLsUnsupported(pat any) any {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		return nil
	} else if alEq(tag, alSym("plit")) {
		if alTruthy(xaoIntLitP(alTail(pat))) {
			return nil
		} else {
			return formatSexp(alTail(pat))
		}
	} else if alEq(tag, alSym("papp")) {
		op := nth(1, pat)
		if (alEq(op, alSym("+")) ||
			alEq(op, alSym("-")) ||
			alEq(op, alSym("*")) ||
			alTruthy(xaoLsFixOpP(op))) {
			return xaoLsUnsupportedArgs(nth(2, pat))
		} else {
			return alStr(op)
		}
	} else {
		return "?"
	}
}

// value pool for sampling: index -> integer
func xaoLsSpecial(k any) any {
	m := alMod(k, 12)
	if (m == 0) {
		return 0
	} else if (m == 1) {
		return 1
	} else if (m == 2) {
		return -1
	} else if (m == 3) {
		return 1152921504606846975
	} else if (m == 4) {
		return -1152921504606846976
	} else if (m == 5) {
		return 1152921504606846974
	} else if (m == 6) {
		return -1152921504606846975
	} else if (m == 7) {
		return 2305843009213693952
	} else if (m == 8) {
		return 4611686018427387904
	} else if (m == 9) {
		return 2
	} else if (m == 10) {
		return -2
	} else {
		return 1073741824
	}
}

// Sample a single integer test value spanning small ints, fixnum boundaries, powers of two, and random 61-bit values.
func xaoLsSample(s2 any, s3 any) any {
	kind := alMod(alDiv(s2, 16), 5)
	sel := alMod(alDiv(s2, 4096), 4096)
	if (kind == 0) {
		return (alMod(sel, 41) - 20)
	} else if (kind == 1) {
		return xaoLsSpecial(sel)
	} else if (kind == 2) {
		p := xaoLsPow2(alMod(sel, 63))
		d := (alMod(alDiv(sel, 64), 3) - 1)
		v := (p + d)
		if (alMod(alDiv(sel, 256), 2) == 0) {
			return v
		} else {
			return (0 - v)
		}
	} else if (kind == 3) {
		return xaoLsFixWrap(((s3 * 1073741824) + s2))
	} else {
		return (alMod(sel, 9) - 4)
	}
}

// Generate a deterministic pseudo-random integer assignment for all pattern variables of a custom law.
func xaoLsAssign(vars any, seed any, env any) any {
	if (vars == nil) {
		return env
	} else {
		s2 := alMod(((seed * 1103515245) + 12345), 2147483648)
		s3 := alMod(((s2 * 1103515245) + 12345), 2147483648)
		v := xaoLsSample(s2, s3)
		return xaoLsAssign(alTail(vars), s3, alPut(env, alHead(vars), []any{v}))
	}
}

// Run one differential trial comparing LHS and RHS values of a custom law (1=eq, -1=differ, 0=unevaluable).
func xaoLsTrial(law any, i any) any {
	env := xaoLsAssign(xaoLawVars(law), (977 + (i * 7919)), map[any]any{})
	l := xaoLsEval(xaoLawLhs(law), env)
	r := xaoLsEval(xaoLawRhs(law), env)
	if ((l == nil) || (r == nil)) {
		return 0
	} else if (alTail(l) == alTail(r)) {
		return 1
	} else {
		return -1
	}
}

// returns nil when ok / not checkable, else an error string
func xaoLawSanityLoop(law any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		r := xaoLsTrial(law, i)
		if (r == -1) {
			return alCat("custom law ", alStr(xaoLawName(law)), " rejected: its two sides differ on an integer assignment (randomised differential check)")
		} else if (r == 0) {
			return nil
		} else {
			return xaoLawSanityLoop(law, alWrap((i + 1)), n)
		}
	}
}

// Run 512 randomized differential integer trials to reject blatantly unsound custom rewrite laws.
func xaoLawSanity(law any) any {
	return xaoLawSanityLoop(law, 0, 512)
}

// stderr note for a law the check cannot evaluate (it stays trusted)
// !caps: (!io !fs)
func xaoLawUncheckedNote(law any) any {
	u := func() any {
		a := xaoLsUnsupported(xaoLawLhs(law))
		if alTruthy(a) {
			return a
		} else {
			return xaoLsUnsupported(xaoLawRhs(law))
		}
	}()
	if (u == nil) {
		return nil
	} else {
		return xaoWriteStderr(alCat("custom law ", alStr(xaoLawName(law)), ": not checked (uses unsupported operator ", u, "); trusted\n"))
	}
}

// Parse custom law forms, rejecting built-in name collisions and laws failing the differential sanity check.
func xaoParseLawFormsLoop(forms []any, bmap XaoSymSet, acc [][]any) struct{ Head bool; Tail any } {
	if (forms == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xaoLetOk(
			law(xaoParseLawForm(alHead(forms)))(),
			func() any {
				lname := xaoLawName(law)
				if (alEq(lname, alSym("const-fold")) || alHas(bmap, lname)) {
					return alCons(nil, alCat("custom law name collides with built-in law: ", alStr(lname)))
				} else {
					bad := xaoLawSanity(law)
					if (bad == nil) {
						return xaoParseLawFormsLoop(alTail(forms), bmap, alCons(law, acc))
					} else {
						return alCons(nil, bad)
					}
				}
			}(),
		)
	}
}

// Parse and sanity-check a list of custom law forms against the built-in law name table, rejecting improper/dotted lists.
func xaoParseLawForms(forms []any) struct{ Head bool; Tail any } {
	bad := xaoImproperCode(forms)
	if (!(bad == nil)) {
		return alCons(nil, alCat("invalid law form (improper/dotted list not allowed): ", formatSexp(bad)))
	} else {
		return xaoParseLawFormsLoop(forms, xaoBuiltinLawNamesMap(), nil)
	}
}

// Read, parse, and sanity-check a custom --laws file.
// !caps: (!fs-ro !try)
func xaoLoadLawsFile(path string) struct{ Head bool; Tail any } {
	if (!alTruthy(xaoRegularFileP(path))) {
		return alCons(nil, alCat("laws file not found: ", path))
	} else {
		rd := xaTry(
			func() any {
				return readFile(path)
			},
		)
		if (!(alEq(alAt(rd, 0), alSym("ok")))) {
			return alCons(nil, alCat("cannot read file: ", path))
		} else {
			pres := xaoParseLisp(alAt(rd, 1))
			if (alHead(pres) == nil) {
				return alCons(nil, alCat("failed to parse laws file ", path, ": ", alTail(pres)))
			} else {
				return xaoParseLawForms(alTail(pres))
			}
		}
	}
}

// Emit the name-only view from the same declarations without expanding the law forms.
// macro
func xaoLawSuiteNames(laws ...any) any {
	if (laws == nil) {
		return nil
	} else {
		return alQuasiquote(alList(alSym("cons"), alList(alSym("quote"), alUnquote(alHead(alTail(alHead(laws))))), alList(alSym("xao-law-suite-names"), alUnquoteSplice(alTail(laws)))))
	}
}

// Preserve the original law construction while deriving the name list from the same declarations.
// macro
func xaoBuiltinLawSuite(bindings any, laws ...any) any {
	return alQuasiquote(alList(alSym("progn"), alList(alSym("def"), alSym("xao-builtin-law-names"), nil, alList(alSym("xao-law-suite-names"), alUnquoteSplice(laws))), alList(alSym("def"), alSym("xao-builtin-laws"), nil, alList(alSym("let"), alUnquote(bindings), alList(alSym("list"), alUnquoteSplice(laws))))))
}

func init() {
	xaoBuiltinLawSuite(
		(rxFix([]any{alCons(alSym("x"), alSym("fix"))}))(
			rxTint([]any{alCons(alSym("x"), alSym("total-int"))}),
			rxTfix([]any{alCons(alSym("x"), alSym("total-fix"))}),
			rxyFixInt([]any{alCons(alSym("x"), alSym("fix")), alCons(alSym("y"), alSym("total-int"))}),
			rxyTint([]any{alCons(alSym("x"), alSym("total-int")), alCons(alSym("y"), alSym("total-int"))}),
			rxyFix([]any{alCons(alSym("x"), alSym("fix")), alCons(alSym("y"), alSym("total-fix"))}),
			rxyTfix([]any{alCons(alSym("x"), alSym("total-fix")), alCons(alSym("y"), alSym("total-fix"))}),
			rxyzTint(
				[]any{
					alCons(alSym("x"), alSym("total-int")),
					alCons(alSym("y"), alSym("total-int")),
					alCons(alSym("z"), alSym("total-int")),
				},
			),
			rxyzTfix(
				[]any{
					alCons(alSym("x"), alSym("total-fix")),
					alCons(alSym("y"), alSym("total-fix")),
					alCons(alSym("z"), alSym("total-fix")),
				},
			),
			rcTotal([]any{alCons(alSym("c"), alSym("total"))}),
			rxsTotal([]any{alCons(alSym("xs"), alSym("total"))}),
			rabTotal([]any{alCons(alSym("a"), alSym("total")), alCons(alSym("b"), alSym("total"))}),
		),
		xaoDefLaw(addZeroR, nil, x(), (x + 0), x, nil, nil, rxFix),
		xaoDefLaw(addZeroL, nil, x(), (0 + x), x, nil, nil, rxFix),
		xaoDefLaw(subZeroR, nil, x(), (x - 0), x, nil, nil, rxFix),
		xaoDefLaw(subSelf, nil, x(), (x - x), 0, x(), nil, rxTint),
		xaoDefLaw(mulOneR, nil, x(), (x * 1), x, nil, nil, rxFix),
		xaoDefLaw(mulOneL, nil, x(), (1 * x), x, nil, nil, rxFix),
		xaoDefLaw(mulZeroR, nil, x(), (x * 0), 0, x(), nil, rxTint),
		xaoDefLaw(mulZeroL, nil, x(), (0 * x), 0, x(), nil, rxTint),
		xaoDefLaw(addSubCancel, nil, x(y), ((x - y) + y), x, y(), nil, rxyFixInt),
		xaoDefLaw(subAddCancel, nil, x(y), ((x + y) - y), x, y(), nil, rxyFixInt),
		xaoDefLaw(fxaddZeroR, nil, x(), alWrap((x + 0)), x, nil, nil, rxFix),
		xaoDefLaw(fxaddZeroL, nil, x(), alWrap((0 + x)), x, nil, nil, rxFix),
		xaoDefLaw(fxsubZeroR, nil, x(), alWrap((x - 0)), x, nil, nil, rxFix),
		xaoDefLaw(fxsubSelf, nil, x(), alWrap((x - x)), 0, x(), nil, rxTfix),
		xaoDefLaw(fxaddSubCancel, nil, x(y), alWrap((alWrap((x - y)) + y)), x, y(), nil, rxyFix),
		xaoDefLaw(fxsubAddCancel, nil, x(y), alWrap((alWrap((x + y)) - y)), x, y(), nil, rxyFix),
		xaoDefLaw(fxmulOneR, nil, x(), alWrap((x * 1)), x, nil, nil, rxFix),
		xaoDefLaw(fxmulOneL, nil, x(), alWrap((1 * x)), x, nil, nil, rxFix),
		xaoDefLaw(fxmulZeroR, nil, x(), alWrap((x * 0)), 0, x(), nil, rxTfix),
		xaoDefLaw(fxmulZeroL, nil, x(), alWrap((0 * x)), 0, x(), nil, rxTfix),
		xaoDefLaw(fxmul2R, nil, x(), alWrap((x * 2)), alWrap(alShl(x, 1))),
		xaoDefLaw(fxmul4R, nil, x(), alWrap((x * 4)), alWrap(alShl(x, 2))),
		xaoDefLaw(fxmul8R, nil, x(), alWrap((x * 8)), alWrap(alShl(x, 3))),
		xaoDefLaw(fxmul2L, nil, x(), alWrap((2 * x)), alWrap(alShl(x, 1))),
		xaoDefLaw(fxmul4L, nil, x(), alWrap((4 * x)), alWrap(alShl(x, 2))),
		xaoDefLaw(fxmul8L, nil, x(), alWrap((8 * x)), alWrap(alShl(x, 3))),
		xaoDefLaw(fxandZeroR, nil, x(), (x & 0), 0, x(), nil, rxTfix),
		xaoDefLaw(fxandZeroL, nil, x(), (0 & x), 0, x(), nil, rxTfix),
		xaoDefLaw(fxorZeroR, nil, x(), (x | 0), x, nil, nil, rxFix),
		xaoDefLaw(fxorZeroL, nil, x(), (0 | x), x, nil, nil, rxFix),
		xaoDefLaw(fxxorZeroR, nil, x(), (x ^ 0), x, nil, nil, rxFix),
		xaoDefLaw(fxxorZeroL, nil, x(), (0 ^ x), x, nil, nil, rxFix),
		xaoDefLaw(fxxorSelf, nil, x(), (x ^ x), 0, x(), nil, rxTfix),
		xaoDefLaw(fxshlZero, nil, x(), alWrap(alShl(x, 0)), x, nil, nil, rxFix),
		xaoDefLaw(fxshrZero, nil, x(), alShr(x, 0), x, nil, nil, rxFix),
		xaoDefLaw(addComm, true, x(y), (x + y), (y + x), x(y), x(y), rxyTint, rxyTint),
		xaoDefLaw(
			addAssoc,
			true,
			x(y, z),
			((x + y) + z),
			(x + (y + z)),
			x(y, z),
			x(y, z),
			rxyzTint,
			rxyzTint,
		),
		xaoDefLaw(mulComm, true, x(y), (x * y), (y * x), x(y), x(y), rxyTint, rxyTint),
		xaoDefLaw(
			mulDistrib,
			true,
			x(y, z),
			(x * (y + z)),
			((x * y) + (x * z)),
			x(y, z),
			x(y, z),
			rxyzTint,
			rxyzTint,
		),
		xaoDefLaw(fxaddComm, true, x(y), alWrap((x + y)), alWrap((y + x)), x(y), x(y), rxyTfix, rxyTfix),
		xaoDefLaw(
			fxaddAssoc,
			true,
			x(y, z),
			alWrap((alWrap((x + y)) + z)),
			alWrap((x + alWrap((y + z)))),
			x(y, z),
			x(y, z),
			rxyzTfix,
			rxyzTfix,
		),
		xaoDefLaw(fxmulComm, true, x(y), alWrap((x * y)), alWrap((y * x)), x(y), x(y), rxyTfix, rxyTfix),
		xaoDefLaw(
			fxmulDistrib,
			true,
			x(y, z),
			alWrap((x * alWrap((y + z)))),
			alWrap((alWrap((x * y)) + alWrap((x * z)))),
			x(y, z),
			x(y, z),
			rxyzTfix,
			rxyzTfix,
		),
		xaoDefLaw(ifTrue, nil, a(b), func() any { if true { return a }; return b }(), a),
		xaoDefLaw(ifFalse, nil, a(b), func() any { if alTruthy(nil) { return a }; return b }(), b),
		xaoDefLaw(
			ifSame,
			nil,
			c(a),
			func() any { if alTruthy(c) { return a }; return a }(),
			a,
			c(a),
			nil,
			rcTotal,
		),
		xaoDefLaw(andTrue, nil, x(), alAnd(true, func() any { return x }), x),
		xaoDefLaw(andFalse, nil, x(), alAnd(nil, func() any { return x }), nil),
		xaoDefLaw(orFalse, nil, x(), alOr(nil, func() any { return x }), x),
		xaoDefLaw(orTrue, nil, x(), alOr(true, func() any { return x }), true),
		xaoDefLaw(appendNilL, nil, xs(), append(nil, xs), xs, nil, nil, rxsTotal),
		xaoDefLaw(carCons, nil, a(b), alHead(alCons(a, b)), a, b(), nil, rabTotal),
		xaoDefLaw(cdrCons, nil, a(b), alTail(alCons(a, b)), b, a(), nil, rabTotal),
	)
}

// Return true if an operator supports constant folding in the e-graph and proof verifier: fixnum ops only, since the
// compiler types generic + - * results as `any` and a folded i64 literal could expose a static type error.
func xaoConstFoldOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fx+"):
		return true
	case alSym("fx-"):
		return true
	case alSym("fx*"):
		return true
	default:
		return nil
	}
}

// Folding to a boxed literal can change identity through constant pooling.
func xaoFoldFixnumResult(r any) any {
	if alTruthy(xaoFixnumFits(r)) {
		return alCons(true, r)
	} else {
		return alCons(nil, nil)
	}
}

// Evaluate a binary fixnum-op constant fold when both operands are integers and the result fits in a tagged fixnum
// (generic + - * never fold: see xao-const-fold-op-p).
func xaoEvalConstFold(op any, a any, b any) any {
	if (!(alTruthy(xaoIntLitP(a)) && alTruthy(xaoIntLitP(b)))) {
		return alCons(nil, nil)
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("fx+"):
			return xaoFoldFxBin(Plus, a, b)
		case alSym("fx-"):
			return xaoFoldFxBin(v_, a, b)
		case alSym("fx*"):
			return xaoFoldFxBin(Star, a, b)
		default:
			return alCons(nil, nil)
		}
	}
}

// Generic + - * fold for the root exception and proof emission only (the compiler types generic arithmetic as `any`,
// so a folded fixnum literal is safe only where the declared return type is i64).
func xaoEvalGenericFold(op any, a any, b any) any {
	if (!(alTruthy(xaoIntLitP(a)) && alTruthy(xaoIntLitP(b)))) {
		return alCons(nil, nil)
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("+"):
			return xaoFoldFixnumResult((a + b))
		case alSym("-"):
			return xaoFoldFixnumResult((a - b))
		case alSym("*"):
			return xaoFoldFixnumResult((a * b))
		default:
			return alCons(nil, nil)
		}
	}
}

// Match a list of compiled patterns pointwise against a list of S-expression arguments.
func xaoMatchSexpList(pats any, exprs any, env any) any {
	if ((pats == nil) && (exprs == nil)) {
		return alCons(true, env)
	} else if ((pats == nil) || (exprs == nil)) {
		return nil
	} else {
		r1 := xaoMatchSexp(alHead(pats), alHead(exprs), env)
		if (r1 == nil) {
			return nil
		} else {
			return xaoMatchSexpList(alTail(pats), alTail(exprs), alTail(r1))
		}
	}
}

// Match a compiled law pattern against a concrete S-expression for zero-trust proof step verification.
func xaoMatchSexp(pat any, expr any, env any) any {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		v := alTail(pat)
		if alHas(env, v) {
			if alEqual(alGet(env, v), expr) {
				return alCons(true, env)
			} else {
				return nil
			}
		} else {
			return alCons(true, alPut(env, v, expr))
		}
	} else if alEq(tag, alSym("plit")) {
		if alEqual(alTail(pat), expr) {
			return alCons(true, env)
		} else {
			return nil
		}
	} else if alEq(tag, alSym("papp")) {
		if (pairp(expr) &&
			symbolp(alHead(expr)) &&
			alEq(alHead(expr), nth(1, pat)) &&
			alTruthy(xaoProperListP(alTail(expr)))) {
			return xaoMatchSexpList(nth(2, pat), alTail(expr), env)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Instantiate a list of compiled argument patterns under a matched substitution environment.
func xaoSubstSexpList(pats any, env any, acc any) any {
	if (pats == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xaoLetOk(
			(v(xaoSubstSexp(alHead(pats), env)))(),
			xaoSubstSexpList(alTail(pats), env, alCons(v, acc)),
		)
	}
}

// Instantiate a compiled RHS pattern under a matched substitution environment to check a proof step.
func xaoSubstSexp(pat any, env any) any {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		v := alTail(pat)
		if alHas(env, v) {
			return alCons(true, alGet(env, v))
		} else {
			return alCons(nil, nil)
		}
	} else if alEq(tag, alSym("plit")) {
		return alCons(true, alTail(pat))
	} else if alEq(tag, alSym("papp")) {
		return xaoLetOk(
			(args(xaoSubstSexpList(nth(2, pat), env, nil)))(),
			alCons(true, alCons(nth(1, pat), args)),
		)
	} else {
		return alCons(nil, nil)
	}
}

// Return true if an expression is an exact integer literal (excluding f64 floats).
func xaoIntLitP(expr any) any {
	return (numberp(expr) && (!f64p(expr)))
}

// Return true if a variable is statically known to hold a 61-bit fixnum.
func xaoVarIsFixP(s AlSym, intVars XaoSymAnyMap) bool {
	k := alMapGetOr(intVars, s, nil)
	return (alEq(k, alSym("fix")) || alEq(k, true))
}

// Return true if a variable is statically known to hold an exact integer (fixnum or BigInt).
func xaoVarIsIntP(s AlSym, intVars XaoSymAnyMap) bool {
	k := alMapGetOr(intVars, s, nil)
	return (alEq(k, alSym("int")) || alEq(k, alSym("fix")) || alEq(k, true))
}

// Return true if a variable is statically known to hold a proper list.
func xaoVarIsListP(s AlSym, intVars XaoSymAnyMap) bool {
	return alEq(alMapGetOr(intVars, s, nil), alSym("list"))
}

// Return the final element of a non-empty proper list.
func xaoLastElem[A any](xs []A) A {
	if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaoLastElem(alTail(xs))
	}
}

// Return true if an operator is one of the 61-bit fixnum arithmetic or bitwise ops.
func xaoFixOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fx+"):
		return true
	case alSym("fx-"):
		return true
	case alSym("fx*"):
		return true
	case alSym("fxand"):
		return true
	case alSym("fxor"):
		return true
	case alSym("fxxor"):
		return true
	case alSym("fxshl"):
		return true
	case alSym("fxshr"):
		return true
	default:
		return nil
	}
}

// Return true if a unary operator always returns an integer when it does not trap.
func xaoIntRet1OpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("len"):
		return true
	case alSym("length"):
		return true
	case alSym("string-length"):
		return true
	case alSym("vec-len"):
		return true
	case alSym("map-len"):
		return true
	case alSym("char-code"):
		return true
	default:
		return nil
	}
}

// Verify that every argument expression produces an exact integer result.
func xaoIntExprListP(args any, shadow any, intVars any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaoIntResultP(alHead(args), shadow, intVars)) {
		return xaoIntExprListP(alTail(args), shadow, intVars)
	} else {
		return nil
	}
}

// Conservatively prove that an expression evaluates to an exact integer whenever it does not trap.
func xaoIntResultP(expr any, shadow any, intVars any) any {
	if alTruthy(xaoIntLitP(expr)) {
		return true
	} else if symbolp(expr) {
		return xaoVarIsIntP(expr, intVars)
	} else if (pairp(expr) && symbolp(alHead(expr)) && alTruthy(xaoProperListP(expr))) {
		op := alHead(expr)
		alen := xaoProperListLen(alTail(expr))
		if alHas(shadow, op) {
			return nil
		} else if alTruthy(xaoFixOpP(op)) {
			return ((alen == 2) || (alEq(op, alSym("fx-")) && (alen == 1)))
		} else if alTruthy(xaoIntRet1OpP(op)) {
			return (alen == 1)
		} else if (alEq(op, alSym("+")) || alEq(op, alSym("-")) || alEq(op, alSym("*"))) {
			return alAnd(
				((alen == 2) || (alEq(op, alSym("-")) && (alen == 1))),
				func() any {
					return xaoIntExprListP(alTail(expr), shadow, intVars)
				},
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Conservatively prove that an expression evaluates to a 61-bit fixnum (safe for eq identity preservation).
func xaoFixResultP(expr any, shadow any, intVars any) any {
	if alTruthy(xaoIntLitP(expr)) {
		return xaoFixnumFits(expr)
	} else if symbolp(expr) {
		return xaoVarIsFixP(expr, intVars)
	} else if (pairp(expr) && symbolp(alHead(expr)) && alTruthy(xaoProperListP(expr))) {
		op := alHead(expr)
		alen := xaoProperListLen(alTail(expr))
		return alAnd(
			(!(alHas(shadow, op))),
			func() any {
				return alAnd(
					xaoFixOpP(op),
					func() any {
						return ((alen == 2) || (alEq(op, alSym("fx-")) && (alen == 1)))
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Verify that every expression in a list is both total (trap-free) and produces a 61-bit fixnum.
func xaoTotalFixListP(args any, shadow any, intVars any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaoTotalFixP(alHead(args), shadow, intVars)) {
		return xaoTotalFixListP(alTail(args), shadow, intVars)
	} else {
		return nil
	}
}

// Prove that an expression evaluates without trapping to a 61-bit fixnum.
func xaoTotalFixP(expr any, shadow any, intVars any) any {
	if alTruthy(xaoIntLitP(expr)) {
		return xaoFixnumFits(expr)
	} else if symbolp(expr) {
		return xaoVarIsFixP(expr, intVars)
	} else if (pairp(expr) && symbolp(alHead(expr)) && alTruthy(xaoProperListP(expr))) {
		op := alHead(expr)
		args := alTail(expr)
		if (alHas(shadow, op) || (!alTruthy(xaoFixOpP(op)))) {
			return nil
		} else {
			alen := xaoProperListLen(args)
			return alAnd(
				((alen == 2) || (alEq(op, alSym("fx-")) && (alen == 1))),
				func() any {
					return xaoTotalFixListP(args, shadow, intVars)
				},
			)
		}
	} else {
		return nil
	}
}

// Verify that every expression in a list is both total (trap-free) and produces an exact integer.
func xaoTotalIntListP(args any, shadow any, intVars any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaoTotalIntP(alHead(args), shadow, intVars)) {
		return xaoTotalIntListP(alTail(args), shadow, intVars)
	} else {
		return nil
	}
}

// Prove that an expression evaluates without trapping to an exact integer.
func xaoTotalIntP(expr any, shadow any, intVars any) any {
	if alTruthy(xaoIntLitP(expr)) {
		return true
	} else if symbolp(expr) {
		return xaoVarIsIntP(expr, intVars)
	} else if (pairp(expr) && symbolp(alHead(expr)) && alTruthy(xaoProperListP(expr))) {
		op := alHead(expr)
		args := alTail(expr)
		if alHas(shadow, op) {
			return nil
		} else if (alEq(op, alSym("+")) || alEq(op, alSym("-")) || alEq(op, alSym("*"))) {
			alen := xaoProperListLen(args)
			return alAnd(
				((alen == 2) || (alEq(op, alSym("-")) && (alen == 1))),
				func() any {
					return xaoTotalIntListP(args, shadow, intVars)
				},
			)
		} else if alTruthy(xaoFixOpP(op)) {
			alen := xaoProperListLen(args)
			return alAnd(
				((alen == 2) || (alEq(op, alSym("fx-")) && (alen == 1))),
				func() any {
					return xaoTotalFixListP(args, shadow, intVars)
				},
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Conservatively prove that an expression produces a proper list whenever it does not trap.
func xaoListResultP(expr any, shadow any, intVars any) any {
	if (expr == nil) {
		return (!(alHas(shadow, alSym("__xa_nil_sym"))))
	} else if symbolp(expr) {
		return xaoVarIsListP(expr, intVars)
	} else if (pairp(expr) && symbolp(alHead(expr)) && alTruthy(xaoProperListP(expr))) {
		op := alHead(expr)
		if alEq(op, alSym("quote")) {
			return alAnd(xaoListLenEq(expr, 2), func() any { return xaoProperListP(alHead(alTail(expr))) })
		} else if alHas(shadow, op) {
			return nil
		} else if alEq(op, alSym("list")) {
			return true
		} else if alEq(op, alSym("reverse")) {
			return xaoListLenEq(alTail(expr), 1)
		} else if alEq(op, alSym("cons")) {
			return alAnd(
				xaoListLenEq(alTail(expr), 2),
				func() any {
					return xaoListResultP(nth(2, expr), shadow, intVars)
				},
			)
		} else if alEq(op, alSym("append")) {
			args := alTail(expr)
			if (args == nil) {
				return true
			} else {
				return xaoListResultP(xaoLastElem(args), shadow, intVars)
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Return true if a unary type/boolean predicate never traps on any Alien value.
func xaoTotalPred1OpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("not"):
		return true
	case alSym("null"):
		return true
	case alSym("pairp"):
		return true
	case alSym("numberp"):
		return true
	case alSym("stringp"):
		return true
	case alSym("symbolp"):
		return true
	case alSym("vecp"):
		return true
	case alSym("mapp"):
		return true
	case alSym("pidp"):
		return true
	case alSym("f64p"):
		return true
	case alSym("f32-vecp"):
		return true
	case alSym("f64-vecp"):
		return true
	case alSym("i32-vecp"):
		return true
	case alSym("u8-vecp"):
		return true
	default:
		return nil
	}
}

// Return true if an operator is a binary exact-integer comparison (<, >, <=, >=, =).
func xaoTotalCmpIntOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("<"):
		return true
	case alSym(">"):
		return true
	case alSym("<="):
		return true
	case alSym(">="):
		return true
	case alSym("="):
		return true
	default:
		return nil
	}
}

// Return true if an operator is a binary fixnum comparison (fx<, fx>, fx<=, fx>=, fx=).
func xaoTotalCmpFixOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fx<"):
		return true
	case alSym("fx>"):
		return true
	case alSym("fx<="):
		return true
	case alSym("fx>="):
		return true
	case alSym("fx="):
		return true
	default:
		return nil
	}
}

// Verify that every expression in a list is guaranteed not to trap under type/effect context `tctx`.
func xaoTotalExprListCtxP(args any, shadow any, intVars any, tctx any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaoTotalExprCtxP(alHead(args), shadow, intVars, tctx)) {
		return xaoTotalExprListCtxP(alTail(args), shadow, intVars, tctx)
	} else {
		return nil
	}
}

// Conservatively prove that an expression terminates without trapping and references only in-scope variables under `tctx`.
func xaoTotalExprCtxP(expr any, shadow any, intVars any, tctx any) any {
	if (!pairp(expr)) {
		if (symbolp(expr) && (!(alEq(expr, true))) && (!(expr == nil))) {
			ivk := alMapGetOr(intVars, expr, nil)
			return (alEq(alMapGetOr(shadow, expr, nil), true) ||
				((!(ivk == nil)) && (!(alEq(ivk, alSym("non-int"))))))
		} else {
			return true
		}
	} else if (!(symbolp(alHead(expr)) && alTruthy(xaoProperListP(expr)))) {
		return nil
	} else {
		op := alHead(expr)
		args := alTail(expr)
		if alEq(op, alSym("quote")) {
			return xaoListLenEq(args, 1)
		} else if alEq(op, alSym("if")) {
			alen := xaoProperListLen(args)
			return alAnd(
				((alen == 2) || (alen == 3)),
				func() any {
					return xaoTotalExprListCtxP(args, shadow, intVars, tctx)
				},
			)
		} else if (alEq(op, alSym("and")) || alEq(op, alSym("or")) || alEq(op, alSym("progn"))) {
			return xaoTotalExprListCtxP(args, shadow, intVars, tctx)
		} else if alHas(shadow, op) {
			return nil
		} else {
			alen := xaoProperListLen(args)
			if alTruthy(xaoTotalPred1OpP(op)) {
				return alAnd((alen == 1), func() any { return xaoTotalExprListCtxP(args, shadow, intVars, tctx) })
			} else if (alEq(op, alSym("eq")) ||
				alEq(op, alSym("equal")) ||
				alEq(op, alSym("cons")) ||
				alEq(op, alSym("append"))) {
				return alAnd((alen == 2), func() any { return xaoTotalExprListCtxP(args, shadow, intVars, tctx) })
			} else if alEq(op, alSym("reverse")) {
				return alAnd((alen == 1), func() any { return xaoTotalExprListCtxP(args, shadow, intVars, tctx) })
			} else if (alEq(op, alSym("list")) || alEq(op, alSym("vec"))) {
				return xaoTotalExprListCtxP(args, shadow, intVars, tctx)
			} else if (alEq(op, alSym("+")) || alEq(op, alSym("-")) || alEq(op, alSym("*"))) {
				return alAnd(
					((alen == 2) || (alEq(op, alSym("-")) && (alen == 1))),
					func() any {
						return xaoTotalIntListP(args, shadow, intVars)
					},
				)
			} else if alTruthy(xaoTotalCmpIntOpP(op)) {
				return alAnd((alen == 2), func() any { return xaoTotalIntListP(args, shadow, intVars) })
			} else if alTruthy(xaoFixOpP(op)) {
				return alAnd(
					((alen == 2) || (alEq(op, alSym("fx-")) && (alen == 1))),
					func() any {
						return xaoTotalFixListP(args, shadow, intVars)
					},
				)
			} else if alTruthy(xaoTotalCmpFixOpP(op)) {
				return alAnd((alen == 2), func() any { return xaoTotalFixListP(args, shadow, intVars) })
			} else {
				return nil
			}
		}
	}
}

// Conservatively prove that an expression terminates without trapping and references only in-scope variables (default empty type context).
func xaoTotalExprP(expr any, shadow any, intVars any) any {
	return xaoTotalExprCtxP(expr, shadow, intVars, nil)
}

// Dispatch a law's type/totality guard kind under type/effect context `tctx`.
func xaoExprSatisfiesReqCtxP(e any, kind any, shadow any, intVars any, tctx any) any {
	if alEq(kind, alSym("int")) {
		return xaoIntResultP(e, shadow, intVars)
	} else if alEq(kind, alSym("fix")) {
		return xaoFixResultP(e, shadow, intVars)
	} else if alEq(kind, alSym("total-int")) {
		return xaoTotalIntP(e, shadow, intVars)
	} else if alEq(kind, alSym("total-fix")) {
		return xaoTotalFixP(e, shadow, intVars)
	} else if alEq(kind, alSym("list")) {
		return xaoListResultP(e, shadow, intVars)
	} else if alEq(kind, alSym("total")) {
		return xaoTotalExprCtxP(e, shadow, intVars, tctx)
	} else {
		return nil
	}
}

// Dispatch a law's type/totality guard kind (int, fix, total-int, total-fix, list, total) on an expression.
func xaoExprSatisfiesReqP(e any, kind any, shadow any, intVars any) any {
	return xaoExprSatisfiesReqCtxP(e, kind, shadow, intVars, nil)
}

// Return true if any pattern in a list references a lexically shadowed operator or literal symbol.
func xaoPatUsesShadowListP(pats any, shadow any) any {
	if (pats == nil) {
		return nil
	} else if alTruthy(xaoPatUsesShadowP(alHead(pats), shadow)) {
		return true
	} else {
		return xaoPatUsesShadowListP(alTail(pats), shadow)
	}
}

// Check whether a compiled law pattern mentions any shadowed operator, t, or nil binding.
func xaoPatUsesShadowP(pat any, shadow any) any {
	if ((shadow == nil) || (alLen(shadow) == 0)) {
		return nil
	} else {
		tag := alHead(pat)
		if alEq(tag, alSym("papp")) {
			return alOr(
				alHas(shadow, nth(1, pat)),
				func() any {
					return xaoPatUsesShadowListP(nth(2, pat), shadow)
				},
			)
		} else if alEq(tag, alSym("plit")) {
			v := alTail(pat)
			if (v == nil) {
				return alHas(shadow, alSym("__xa_nil_sym"))
			} else if symbolp(v) {
				return alHas(shadow, v)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Verify that every matched variable requiring purity bound a pure expression under type/effect context `tctx`.
func xaoCheckEnvPureCtx(pvars any, env any, impureFns any, shadow any, tctx any) any {
	if (pvars == nil) {
		return true
	} else {
		v := alHead(pvars)
		if (!(alHas(env, v))) {
			return nil
		} else if alTruthy(xaoPureExprShCtxP(alGet(env, v), shadow, impureFns, tctx)) {
			return xaoCheckEnvPureCtx(alTail(pvars), env, impureFns, shadow, tctx)
		} else {
			return nil
		}
	}
}

// Verify that every matched variable requiring purity bound a pure expression.
func xaoCheckEnvPure(pvars any, env any, impureFns any, shadow any) any {
	return xaoCheckEnvPureCtx(pvars, env, impureFns, shadow, nil)
}

// Verify that every matched variable satisfies its law's type and totality guard requirements under `tctx`.
func xaoCheckEnvReqsCtx(reqs any, env any, shadow any, intVars any, tctx any) any {
	if (reqs == nil) {
		return true
	} else {
		rq := alHead(reqs)
		v := alHead(rq)
		kind := alTail(rq)
		if (!(alHas(env, v))) {
			return nil
		} else if alTruthy(xaoExprSatisfiesReqCtxP(alGet(env, v), kind, shadow, intVars, tctx)) {
			return xaoCheckEnvReqsCtx(alTail(reqs), env, shadow, intVars, tctx)
		} else {
			return nil
		}
	}
}

// Verify that every matched variable satisfies its law's type and totality guard requirements.
func xaoCheckEnvReqs(reqs any, env any, shadow any, intVars any) any {
	return xaoCheckEnvReqsCtx(reqs, env, shadow, intVars, nil)
}

// Built-in laws whose result is statically narrower than the redex: the compiler types and/or forms, car/cdr of a
// cons, (append nil x) and generic + - * results as `any`, while the result is a typed variable or literal, so the
// rewrite could expose a static type error in typed or dead code.
func xaoTypeNarrowingLawP(rname any) bool {
	return (alEq(rname, alSym("and-true")) ||
		alEq(rname, alSym("and-false")) ||
		alEq(rname, alSym("or-false")) ||
		alEq(rname, alSym("or-true")) ||
		alEq(rname, alSym("append-nil-l")) ||
		alEq(rname, alSym("car-cons")) ||
		alEq(rname, alSym("cdr-cons")) ||
		alEq(rname, alSym("add-zero-r")) ||
		alEq(rname, alSym("add-zero-l")) ||
		alEq(rname, alSym("sub-zero-r")) ||
		alEq(rname, alSym("sub-self")) ||
		alEq(rname, alSym("mul-one-r")) ||
		alEq(rname, alSym("mul-one-l")) ||
		alEq(rname, alSym("mul-zero-r")) ||
		alEq(rname, alSym("mul-zero-l")) ||
		alEq(rname, alSym("add-sub-cancel")) ||
		alEq(rname, alSym("sub-add-cancel")))
}

// Static class the compiler certainly gives an if branch: fixnum literals, fixnum-kind variables (i64/int/fixnum
// parameters, fixnum lets) and fixnum/length ops are i64, other literals have their own class; nil means unknown.
func xaoBranchClass(e any, shadow any, intVars XaoSymAnyMap) any {
	if alTruthy(xaoIntLitP(e)) {
		if alTruthy(xaoFixnumFits(e)) {
			return alSym("i64")
		} else {
			return alSym("bigint")
		}
	} else if symbolp(e) {
		if alEq(alMapGetOr(intVars, e, nil), alSym("fix")) {
			return alSym("i64")
		} else {
			return nil
		}
	} else if numberp(e) {
		return alSym("f64")
	} else if stringp(e) {
		return alSym("str")
	} else if alTruthy(xaoFlFormP(e)) {
		return alSym("f64")
	} else if (!(pairp(e) && symbolp(alHead(e)) && alTruthy(xaoProperListP(e)))) {
		return nil
	} else if alEq(alHead(e), alSym("quote")) {
		if (alTruthy(xaoListLenEq(e, 2)) && symbolp(alHead(alTail(e))) && (!(alHead(alTail(e)) == nil))) {
			return alSym("sym")
		} else {
			return nil
		}
	} else if alHas(shadow, alHead(e)) {
		return nil
	} else if alTruthy(xaoFixOpP(alHead(e))) {
		if (alTruthy(xaoListLenEq(e, 3)) ||
			(alEq(alHead(e), alSym("fx-")) && alTruthy(xaoListLenEq(e, 2)))) {
			return alSym("i64")
		} else {
			return nil
		}
	} else if alTruthy(xaoIntRet1OpP(alHead(e))) {
		if alTruthy(xaoListLenEq(e, 2)) {
			return alSym("i64")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// An if-true/if-false rewrite keeps the static type only when both branches are equal or share a certain class
// (the compiler types (if t a b) as the join of both branches, `any` when they differ).
func xaoIfBranchesSameClassP(a any, b any, shadow any, intVars XaoSymAnyMap) bool {
	return alOr(
		alEqual(a, b),
		func() any {
			return func() any {
				ca := xaoBranchClass(a, shadow, intVars)
				return ((!(ca == nil)) && alEq(ca, xaoBranchClass(b, shadow, intVars)))
			}()
		},
	)
}

// Literal, quoted symbol or fixnum variable: statically valid and bound, so dropping it never hides an unbound name
// or a bad call that made the original fail to compile.
func xaoTrivialTermP(e any, shadow any, intVars XaoSymAnyMap) bool {
	return alAnd(
		(!(xaoBranchClass(e, shadow, intVars) == nil)),
		func() any {
			return alOr(
				(!pairp(e)),
				func() any {
					return alOr(xaoFlFormP(e), func() any { return alEq(alHead(e), alSym("quote")) })
				},
			)
		},
	)
}

// if-true/if-false: the kept and dropped branches must share a certain class (the compiler joins them) and the dropped
// branch must be trivial, or both branches equal.
func xaoIfDropOkP(kept any, dropped any, shadow any, intVars XaoSymAnyMap) bool {
	return alOr(
		alEqual(kept, dropped),
		func() any {
			return alAnd(
				xaoTrivialTermP(dropped, shadow, intVars),
				func() any {
					return xaoIfBranchesSameClassP(kept, dropped, shadow, intVars)
				},
			)
		},
	)
}

// Root exception: at the root of a def body declaring a plain return type of class k, a narrowing rewrite whose result
// certainly has class k passes the return check, and callers only see the declaration; car/cdr-cons drop trivially.
func xaoRootNarrowOkP(rname any, env any, res any, shadow any, intVars XaoSymAnyMap, k any) bool {
	return alAnd(
		(!(k == nil)),
		func() any {
			return alAnd(
				alEq(xaoBranchClass(res, shadow, intVars), k),
				func() any {
					return func() any {
						if alEq(rname, alSym("car-cons")) {
							return alAnd(
								alHas(env, alSym("b")),
								func() any {
									return xaoTrivialTermP(alGet(env, alSym("b")), shadow, intVars)
								},
							)
						} else if alEq(rname, alSym("cdr-cons")) {
							return alAnd(
								alHas(env, alSym("a")),
								func() any {
									return xaoTrivialTermP(alGet(env, alSym("a")), shadow, intVars)
								},
							)
						} else {
							return true
						}
					}()
				},
			)
		},
	)
}

// Return true if a built-in rewrite law is an i64/integer-specific algebraic rule.
func xaoI64LawP(rname any) bool {
	return (alEq(rname, alSym("fxmul-2-r")) ||
		alEq(rname, alSym("fxmul-4-r")) ||
		alEq(rname, alSym("fxmul-8-r")) ||
		alEq(rname, alSym("fxmul-2-l")) ||
		alEq(rname, alSym("fxmul-4-l")) ||
		alEq(rname, alSym("fxmul-8-l")) ||
		alEq(rname, alSym("fxadd-zero-r")) ||
		alEq(rname, alSym("fxadd-zero-l")) ||
		alEq(rname, alSym("fxsub-zero-r")) ||
		alEq(rname, alSym("fxsub-self")) ||
		alEq(rname, alSym("fxadd-sub-cancel")) ||
		alEq(rname, alSym("fxsub-add-cancel")) ||
		alEq(rname, alSym("fxmul-one-r")) ||
		alEq(rname, alSym("fxmul-one-l")) ||
		alEq(rname, alSym("fxmul-zero-r")) ||
		alEq(rname, alSym("fxmul-zero-l")) ||
		alEq(rname, alSym("fxand-zero-r")) ||
		alEq(rname, alSym("fxand-zero-l")) ||
		alEq(rname, alSym("fxor-zero-r")) ||
		alEq(rname, alSym("fxor-zero-l")) ||
		alEq(rname, alSym("fxxor-zero-r")) ||
		alEq(rname, alSym("fxxor-zero-l")) ||
		alEq(rname, alSym("fxxor-self")) ||
		alEq(rname, alSym("fxshl-zero")) ||
		alEq(rname, alSym("fxshr-zero")) ||
		alEq(rname, alSym("fxadd-comm")) ||
		alEq(rname, alSym("fxadd-assoc")) ||
		alEq(rname, alSym("fxmul-comm")) ||
		alEq(rname, alSym("fxmul-distrib")) ||
		alEq(rname, alSym("add-zero-r")) ||
		alEq(rname, alSym("add-zero-l")) ||
		alEq(rname, alSym("sub-zero-r")) ||
		alEq(rname, alSym("sub-self")) ||
		alEq(rname, alSym("mul-one-r")) ||
		alEq(rname, alSym("mul-one-l")) ||
		alEq(rname, alSym("mul-zero-r")) ||
		alEq(rname, alSym("mul-zero-l")) ||
		alEq(rname, alSym("add-sub-cancel")) ||
		alEq(rname, alSym("sub-add-cancel")) ||
		alEq(rname, alSym("add-comm")) ||
		alEq(rname, alSym("add-assoc")) ||
		alEq(rname, alSym("mul-comm")) ||
		alEq(rname, alSym("mul-distrib")))
}

// Push a list of expressions paired with a shared `(sh, iv)` environment onto the non-int analysis worklist.
func xaoPushNiExprs(xs any, sh any, iv any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaoPushNiExprs(alTail(xs), sh, iv, alCons([]any{alHead(xs), sh, iv}, stk))
	}
}

// Push result-position cond clause tails onto the non-int worklist and report whether a catch-all clause was seen.
func xaoPushNiCond(clauses any, sh any, iv any, stk any, hasCa any) any {
	if (clauses == nil) {
		return alCons(hasCa, stk)
	} else {
		cl := alHead(clauses)
		if (!(pairp(cl) && alTruthy(xaoProperListP(cl)))) {
			return alCons(nil, nil)
		} else {
			tst := alHead(cl)
			ca := alOr(
				hasCa,
				func() any {
					return alAnd(
						symbolp(tst),
						func() any {
							return alAnd((!(alHas(sh, tst))), func() any { return xaoCondMarkerP(tst) })
						},
					)
				},
			)
			return xaoPushNiCond(alTail(clauses), sh, iv, alCons([]any{xaoLastElem(cl), sh, iv}, stk), ca)
		}
	}
}

// Push result-position case clause tails onto the non-int worklist and report whether an else/t catch-all clause was seen.
func xaoPushNiCase(clauses any, sh any, iv any, stk any, hasCa any) any {
	if (clauses == nil) {
		return alCons(hasCa, stk)
	} else {
		cl := alHead(clauses)
		if (!(pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl)))) {
			return alCons(nil, nil)
		} else {
			ca := alOr(hasCa, func() any { return (alEq(alHead(cl), alSym("else")) || alEq(alHead(cl), true)) })
			return xaoPushNiCase(alTail(clauses), sh, iv, alCons([]any{xaoLastElem(alTail(cl)), sh, iv}, stk), ca)
		}
	}
}

// Push result-position match clause tails onto the non-int worklist, marking pattern vars `'non-int` when scrutinee may be non-int.
func xaoPushNiMatch(clauses any, sh any, iv any, scrutNi bool, stk any) any {
	if (clauses == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(clauses)
		if (!(pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl)))) {
			return alCons(nil, nil)
		} else {
			pat, _hg, _g, body, _wkw := xaoSplitMatchClause(cl)
			if (body == nil) {
				return alCons(nil, nil)
			} else {
				pvars := xaoCollectMatchPatVars(pat, nil)
				csh := xaoShadowAddSyms(pvars, sh)
				civ := func() any { if alTruthy(scrutNi) { return xaoIntvarsMarkNonIntSyms(pvars, iv) }; return xaoIntvarsDelSyms(pvars, iv) }()
				return xaoPushNiMatch(
					alTail(clauses),
					sh,
					iv,
					scrutNi,
					alCons([]any{xaoLastElem(body), csh, civ}, stk),
				)
			}
		}
	}
}

// Propagate positional `'non-int` facts from `(values e1 ...)` into `bind`/`mv-let` binders.
func xaoBindMvValuesLoop(vars any, vals any, shadow any, evalIv any, targetIv any, tctx any) any {
	if (vars == nil) {
		return targetIv
	} else {
		v := alHead(vars)
		ps := xaoParamSym(v)
		pt := xaoParamType(v)
		hasVal := pairp(vals)
		nvals := func() any { if alTruthy(hasVal) { return alTail(vals) }; return nil }()
		if (ps == nil) {
			return xaoBindMvValuesLoop(alTail(vars), nvals, shadow, evalIv, targetIv, tctx)
		} else {
			iv1 := func() any {
				if (alTruthy(xaoNonIntTypeP(pt)) ||
					(!alTruthy(hasVal)) ||
					alTruthy(xaoExprMayBeNonIntCtxP(alHead(vals), shadow, evalIv, tctx))) {
					return alPut(targetIv, ps, alSym("non-int"))
				} else {
					return alDel(targetIv, ps)
				}
			}()
			return xaoBindMvValuesLoop(alTail(vars), nvals, shadow, evalIv, iv1, tctx)
		}
	}
}

// Propagate non-int status from a single-expression `bind`/`mv-let` RHS into its binders.
func xaoBindMvSingleLoop(vars any, rhsNi bool, targetIv any) any {
	if (vars == nil) {
		return targetIv
	} else {
		v := alHead(vars)
		ps := xaoParamSym(v)
		pt := xaoParamType(v)
		if (ps == nil) {
			return xaoBindMvSingleLoop(alTail(vars), rhsNi, targetIv)
		} else {
			iv1 := func() any { if (alTruthy(rhsNi) || alTruthy(xaoNonIntTypeP(pt))) { return alPut(targetIv, ps, alSym("non-int")) }; return alDel(targetIv, ps) }()
			return xaoBindMvSingleLoop(alTail(vars), rhsNi, iv1)
		}
	}
}

// Update `target-iv` for `bind`/`mv-let` binders, propagating union/pid/non-int status precisely from `(values ...)` or single-expr RHS.
func xaoBindUpdateMvIntvars(vars any, rhs any, shadow any, evalIv any, targetIv any, tctx any) any {
	if (pairp(rhs) &&
		alTruthy(xaoProperListP(rhs)) &&
		alEq(alHead(rhs), alSym("values")) &&
		(!(alHas(shadow, alSym("values"))))) {
		return xaoBindMvValuesLoop(vars, alTail(rhs), shadow, evalIv, targetIv, tctx)
	} else {
		return xaoBindMvSingleLoop(vars, xaoExprMayBeNonIntCtxP(rhs, shadow, evalIv, tctx), targetIv)
	}
}

// Conservative tail-recursive worklist checking whether an expression may evaluate to a non-integer value under type/effect context `tctx`.
func xaoExprMayBeNonIntLoopCtx(stk any, tctx any) bool {
	if (stk == nil) {
		return nil
	} else {
		item := alHead(stk)
		e := alAt(item, 0)
		sh := alAt(item, 1)
		iv := alAt(item, 2)
		rem := alTail(stk)
		if alTruthy(xaoIntLitP(e)) {
			return xaoExprMayBeNonIntLoopCtx(rem, tctx)
		} else if ((e == nil) || alEq(e, true) || stringp(e) || f64p(e) || alTruthy(xaoFlFormP(e))) {
			return true
		} else if symbolp(e) {
			k := alMapGetOr(iv, e, nil)
			if (alEq(k, alSym("non-int")) || alEq(k, alSym("list"))) {
				return true
			} else {
				return xaoExprMayBeNonIntLoopCtx(rem, tctx)
			}
		} else if (!(pairp(e) && alTruthy(xaoProperListP(e)) && symbolp(alHead(e)))) {
			return true
		} else {
			hd := alHead(e)
			args := alTail(e)
			if alTruthy(xaoIntResultP(e, sh, iv)) {
				return xaoExprMayBeNonIntLoopCtx(rem, tctx)
			} else if alHas(sh, hd) {
				return true
			} else if alEq(hd, alSym("if")) {
				if alTruthy(xaoListLenEq(args, 3)) {
					return xaoExprMayBeNonIntLoopCtx(
						alCons([]any{alHead(alTail(args)), sh, iv}, alCons([]any{nth(2, args), sh, iv}, rem)),
						tctx,
					)
				} else {
					return true
				}
			} else if (alEq(hd, alSym("progn")) || alEq(hd, alSym("with-arena")) || alEq(hd, alSym("catch-return"))) {
				if pairp(args) {
					return xaoExprMayBeNonIntLoopCtx(alCons([]any{xaoLastElem(args), sh, iv}, rem), tctx)
				} else {
					return true
				}
			} else if alEq(hd, alSym("or")) {
				if pairp(args) {
					return xaoExprMayBeNonIntLoopCtx(xaoPushNiExprs(args, sh, iv, rem), tctx)
				} else {
					return true
				}
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) &&
				(xaoProperListLen(e) >= 3) &&
				alTruthy(xaoProperListP(alHead(alTail(e)))) &&
				alTruthy(xaoValidLetBindsWithP(alHead(alTail(e)), nil, tctx))) {
				bnds := alHead(alTail(e))
				body := alTail(alTail(e))
				muts := xaoCollectSetqVarsList(body, xaoBindsRhsSetqSyms(bnds, nil))
				iv0 := xaoIntvarsDelMutSyms(muts, iv)
				bsh, biv0 := xaoLetUpdateEnvsCtx(bnds, sh, iv0, sh, iv0, tctx)
				biv := xaoIntvarsDelMutSyms(muts, biv0)
				return xaoExprMayBeNonIntLoopCtx(alCons([]any{xaoLastElem(body), bsh, biv}, rem), tctx)
			} else if (alEq(hd, alSym("let*")) &&
				(xaoProperListLen(e) >= 3) &&
				alTruthy(xaoProperListP(alHead(alTail(e)))) &&
				alTruthy(xaoValidLetBindsWithP(alHead(alTail(e)), nil, tctx))) {
				bnds := alHead(alTail(e))
				body := alTail(alTail(e))
				muts := xaoCollectSetqVarsList(body, xaoBindsRhsSetqSyms(bnds, nil))
				iv0 := xaoIntvarsDelMutSyms(muts, iv)
				bsh, biv := xaoLetstarFinalEnvsCtx(bnds, sh, iv0, muts, tctx)
				return xaoExprMayBeNonIntLoopCtx(alCons([]any{xaoLastElem(body), bsh, biv}, rem), tctx)
			} else if ((alEq(hd, alSym("bind")) || alEq(hd, alSym("mv-let"))) &&
				(xaoProperListLen(e) >= 4) &&
				alTruthy(xaoProperListP(alHead(alTail(e)))) &&
				alTruthy(xaoValidTypedBindersWithP(alHead(alTail(e)), tctx))) {
				vars := alHead(alTail(e))
				rhs := nth(2, e)
				body := alTail(alTail(alTail(e)))
				bsh := xaoShadowAddParams(vars, sh)
				iv0 := xaoIntvarsDelMutSyms(xaoCollectSetqVars(rhs, nil), iv)
				biv := xaoBindUpdateMvIntvars(vars, rhs, sh, iv, iv0, tctx)
				return xaoExprMayBeNonIntLoopCtx(alCons([]any{xaoLastElem(body), bsh, biv}, rem), tctx)
			} else if alEq(hd, alSym("cond")) {
				r := xaoPushNiCond(args, sh, iv, rem, nil)
				if alTruthy(alHead(r)) {
					return xaoExprMayBeNonIntLoopCtx(alTail(r), tctx)
				} else {
					return true
				}
			} else if (alEq(hd, alSym("case")) && pairp(args)) {
				iv0 := xaoIntvarsDelMutSyms(xaoCollectSetqVars(alHead(args), nil), iv)
				r := xaoPushNiCase(alTail(args), sh, iv0, rem, nil)
				if alTruthy(alHead(r)) {
					return xaoExprMayBeNonIntLoopCtx(alTail(r), tctx)
				} else {
					return true
				}
			} else if (alEq(hd, alSym("match")) && pairp(args) && pairp(alTail(args))) {
				scrut := alHead(args)
				scrutNi := xaoExprMayBeNonIntCtxP(scrut, sh, iv, tctx)
				iv0 := xaoIntvarsDelMutSyms(xaoCollectSetqVars(scrut, nil), iv)
				r := xaoPushNiMatch(alTail(args), sh, iv0, scrutNi, rem)
				if alTruthy(alHead(r)) {
					return xaoExprMayBeNonIntLoopCtx(alTail(r), tctx)
				} else {
					return true
				}
			} else {
				return true
			}
		}
	}
}

// Return true if an expression may evaluate to a non-i64 value under type/effect context `tctx`.
func xaoExprMayBeNonIntCtxP(e any, shadow any, intVars XaoSymAnyMap, tctx any) bool {
	return xaoExprMayBeNonIntLoopCtx([]any{[]any{e, shadow, intVars}}, tctx)
}

// Return true if an expression may evaluate to a non-i64 value (default empty type context).
func xaoExprMayBeNonIntP(e any, shadow any, intVars XaoSymAnyMap) bool {
	return xaoExprMayBeNonIntLoopCtx([]any{[]any{e, shadow, intVars}}, nil)
}

// Return true if any law-matched substitution entry maps to a potentially non-i64 expression under `shadow`, `int-vars`, and `tctx`.
func xaoEnvHasNonIntCtxP(ks any, env any, shadow any, intVars XaoSymAnyMap, tctx any) bool {
	if (ks == nil) {
		return nil
	} else if alTruthy(xaoExprMayBeNonIntCtxP(alGet(env, alHead(ks)), shadow, intVars, tctx)) {
		return true
	} else {
		return xaoEnvHasNonIntCtxP(alTail(ks), env, shadow, intVars, tctx)
	}
}

// Return true if any law-matched substitution entry maps to a potentially non-i64 expression under `shadow` and `int-vars`.
func xaoEnvHasNonIntP(ks any, env any, shadow any, intVars XaoSymAnyMap) bool {
	return xaoEnvHasNonIntCtxP(ks, env, shadow, intVars, nil)
}

// Static-type guard for one law instance under type/effect context `tctx`.
func xaoLawTypeOkKCtxP(rname any, env any, res any, shadow any, intVars XaoSymAnyMap, k any, tctx any) bool {
	if (alTruthy(xaoI64LawP(rname)) &&
		alTruthy(xaoEnvHasNonIntCtxP(mapKeys(env), env, shadow, intVars, tctx))) {
		return nil
	} else if alEq(k, alSym("untyped")) {
		return true
	} else if alTruthy(xaoTypeNarrowingLawP(rname)) {
		return xaoRootNarrowOkP(rname, env, res, shadow, intVars, k)
	} else if alEq(rname, alSym("if-true")) {
		return alAnd(
			alHas(env, alSym("a")),
			func() any {
				return alAnd(
					alHas(env, alSym("b")),
					func() any {
						return xaoIfDropOkP(alGet(env, alSym("a")), alGet(env, alSym("b")), shadow, intVars)
					},
				)
			},
		)
	} else if alEq(rname, alSym("if-false")) {
		return alAnd(
			alHas(env, alSym("a")),
			func() any {
				return alAnd(
					alHas(env, alSym("b")),
					func() any {
						return xaoIfDropOkP(alGet(env, alSym("b")), alGet(env, alSym("a")), shadow, intVars)
					},
				)
			},
		)
	} else {
		return true
	}
}

// Static-type guard for one law instance (default empty type context).
func xaoLawTypeOkKP(rname any, env any, res any, shadow any, intVars XaoSymAnyMap, k any) bool {
	return xaoLawTypeOkKCtxP(rname, env, res, shadow, intVars, k, nil)
}

// Independently verify a single root-level rewrite step (const-fold or forward/backward law) with full guards.
func xaoVerifyRootStep(subFrom any, subTo any, ruleName any, dir any, lawMap any, impureFns any, shadow any, intVars any) any {
	return xaoVerifyRootStepKCtx(
		subFrom,
		subTo,
		ruleName,
		dir,
		lawMap,
		impureFns,
		shadow,
		intVars,
		nil,
		nil,
	)
}

// Root step verifier under type mode `k` and effect/alias context `tctx`.
func xaoVerifyRootStepKCtx(subFrom any, subTo any, ruleName any, dir any, lawMap any, impureFns any, shadow any, intVars any, k any, tctx any) any {
	if alEq(ruleName, alSym("const-fold")) {
		if (alEq(dir, alSym("fwd")) &&
			pairp(subFrom) &&
			alTruthy(xaoListLenEq(subFrom, 3)) &&
			symbolp(alHead(subFrom)) &&
			(!(alHas(shadow, alHead(subFrom))))) {
			ev0 := xaoEvalConstFold(nth(0, subFrom), nth(1, subFrom), nth(2, subFrom))
			ev := func() any { if (alTruthy(alHead(ev0)) || (!(alEq(k, alSym("i64")) || alEq(k, alSym("untyped"))))) { return ev0 }; return xaoEvalGenericFold(nth(0, subFrom), nth(1, subFrom), nth(2, subFrom)) }()
			return alAnd(alHead(ev), func() any { return (numberp(subTo) && alEqual(alTail(ev), subTo)) })
		} else {
			return nil
		}
	} else if (!(alHas(lawMap, ruleName))) {
		return nil
	} else {
		law := alGet(lawMap, ruleName)
		if (alTruthy(xaoPatUsesShadowP(xaoLawLhs(law), shadow)) ||
			alTruthy(xaoPatUsesShadowP(xaoLawRhs(law), shadow))) {
			return nil
		} else if alEq(dir, alSym("fwd")) {
			m := xaoMatchSexp(xaoLawLhs(law), subFrom, map[any]any{})
			if (m == nil) {
				return nil
			} else {
				env := alTail(m)
				if (!(alTruthy(xaoCheckEnvPureCtx(xaoLawFwdPure(law), env, impureFns, shadow, tctx)) &&
					alTruthy(xaoCheckEnvReqsCtx(xaoLawFwdReqs(law), env, shadow, intVars, tctx)) &&
					alTruthy(xaoLawTypeOkKCtxP(ruleName, env, subTo, shadow, intVars, k, tctx)))) {
					return nil
				} else {
					inst := xaoSubstSexp(xaoLawRhs(law), env)
					return alAnd(alHead(inst), func() any { return alEqual(alTail(inst), subTo) })
				}
			}
		} else if (alEq(dir, alSym("bwd")) && alTruthy(xaoLawBidi(law))) {
			m := xaoMatchSexp(xaoLawRhs(law), subFrom, map[any]any{})
			if (m == nil) {
				return nil
			} else {
				env := alTail(m)
				if (!(alTruthy(xaoCheckEnvPureCtx(xaoLawBwdPure(law), env, impureFns, shadow, tctx)) &&
					alTruthy(xaoCheckEnvReqsCtx(xaoLawBwdReqs(law), env, shadow, intVars, tctx)) &&
					alTruthy(xaoLawTypeOkKCtxP(ruleName, env, subTo, shadow, intVars, k, tctx)))) {
					return nil
				} else {
					inst := xaoSubstSexp(xaoLawLhs(law), env)
					return alAnd(alHead(inst), func() any { return alEqual(alTail(inst), subTo) })
				}
			}
		} else {
			return nil
		}
	}
}

// Root step verifier under type mode k (see xao-law-type-ok-k-p) without extra effect/alias context.
func xaoVerifyRootStepK(subFrom any, subTo any, ruleName any, dir any, lawMap any, impureFns any, shadow any, intVars any, k any) any {
	return xaoVerifyRootStepKCtx(subFrom, subTo, ruleName, dir, lawMap, impureFns, shadow, intVars, k, nil)
}

// Find exact single differing pair in two equal-length lists; returns (nil) if 0 or >1 diffs,
// or (cons t (cons a b)) if exactly 1 diff.
func xaoFindSingleDiffLoop(xs any, ys any, found any) any {
	if ((xs == nil) && (ys == nil)) {
		if (found == nil) {
			return nil
		} else {
			return alCons(true, found)
		}
	} else if ((!pairp(xs)) || (!pairp(ys))) {
		return nil
	} else if alEqual(alHead(xs), alHead(ys)) {
		return xaoFindSingleDiffLoop(alTail(xs), alTail(ys), found)
	} else if (!(found == nil)) {
		return nil
	} else {
		return xaoFindSingleDiffLoop(alTail(xs), alTail(ys), alCons(alHead(xs), alHead(ys)))
	}
}

// Find the unique differing binding RHS between two structurally identical let binding lists.
func xaoFindSingleBindDiff(b1 any, b2 any, found any) any {
	if ((b1 == nil) && (b2 == nil)) {
		if (found == nil) {
			return nil
		} else {
			return alCons(true, found)
		}
	} else if ((!pairp(b1)) || (!pairp(b2))) {
		return nil
	} else {
		p1 := alHead(b1)
		p2 := alHead(b2)
		if (!(pairp(p1) &&
			pairp(p2) &&
			alTruthy(xaoListLenEq(p1, 2)) &&
			alTruthy(xaoListLenEq(p2, 2)) &&
			alEqual(alHead(p1), alHead(p2)))) {
			return nil
		} else if alEqual(alHead(alTail(p1)), alHead(alTail(p2))) {
			return xaoFindSingleBindDiff(alTail(b1), alTail(b2), found)
		} else if (!(found == nil)) {
			return nil
		} else {
			return xaoFindSingleBindDiff(alTail(b1), alTail(b2), alCons(alHead(alTail(p1)), alHead(alTail(p2))))
		}
	}
}

// Infer fix/int/list/non-int type knowledge for a binding under `tctx`, respecting declared non-int annotations and RHS non-int propagation.
func xaoBindUpdateIntvarsIntoCtx(b any, shadow any, evalIv any, targetIv any, tctx any) any {
	vs := xaoBindVarSym(b)
	if (vs == nil) {
		return targetIv
	} else {
		hasRhs := alAnd(pairp(b), func() any { return xaoListLenEq(b, 2) })
		bt := xaoBindVarType(b)
		if alTruthy(xaoNonIntTypeP(bt)) {
			if (alTruthy(hasRhs) &&
				alTruthy(xaoListTypeP(bt)) &&
				alTruthy(xaoListResultP(alHead(alTail(b)), shadow, evalIv))) {
				return alPut(targetIv, vs, alSym("list"))
			} else {
				return alPut(targetIv, vs, alSym("non-int"))
			}
		} else if (alTruthy(hasRhs) && alTruthy(xaoFixResultP(alHead(alTail(b)), shadow, evalIv))) {
			return alPut(targetIv, vs, alSym("fix"))
		} else if (alTruthy(hasRhs) && alTruthy(xaoIntResultP(alHead(alTail(b)), shadow, evalIv))) {
			return alPut(targetIv, vs, alSym("int"))
		} else if (alTruthy(hasRhs) && alTruthy(xaoListResultP(alHead(alTail(b)), shadow, evalIv))) {
			return alPut(targetIv, vs, alSym("list"))
		} else if (alTruthy(hasRhs) && alTruthy(xaoExprMayBeNonIntCtxP(alHead(alTail(b)), shadow, evalIv, tctx))) {
			return alPut(targetIv, vs, alSym("non-int"))
		} else {
			return alDel(targetIv, vs)
		}
	}
}

// Infer fix/int/list/non-int type knowledge for a binding without extra effect/alias context.
func xaoBindUpdateIntvarsInto(b any, shadow any, evalIv any, targetIv any) any {
	return xaoBindUpdateIntvarsIntoCtx(b, shadow, evalIv, targetIv, nil)
}

// Update an integer/list type environment in place from one let* binding under `tctx`.
func xaoBindUpdateIntvarsCtx(b any, shadow any, iv any, tctx any) any {
	return xaoBindUpdateIntvarsIntoCtx(b, shadow, iv, iv, tctx)
}

// Update an integer/list type environment in place from one let* binding.
func xaoBindUpdateIntvars(b any, shadow any, iv any) any {
	return xaoBindUpdateIntvarsIntoCtx(b, shadow, iv, iv, nil)
}

// Extend shadow and type environments for a parallel let/par-let body under `tctx`.
func xaoLetUpdateEnvsCtx(binds any, shadow any, iv any, bsh any, biv any, tctx any) (any, any) {
	if (binds == nil) {
		return bsh, biv
	} else {
		b := alHead(binds)
		vs := xaoBindVarSym(b)
		if (vs == nil) {
			return xaoLetUpdateEnvsCtx(alTail(binds), shadow, iv, bsh, biv, tctx)
		} else {
			return xaoLetUpdateEnvsCtx(
				alTail(binds),
				shadow,
				iv,
				alPut(bsh, vs, true),
				xaoBindUpdateIntvarsIntoCtx(b, shadow, iv, biv, tctx),
				tctx,
			)
		}
	}
}

// Extend shadow and type environments for a parallel let/par-let body using the outer evaluation scope.
func xaoLetUpdateEnvs(binds any, shadow any, iv any, bsh any, biv any) any {
	return xaoLetUpdateEnvsCtx(binds, shadow, iv, bsh, biv, nil)
}

// Advance shadow and type environments through sequential let* bindings up to a target binding.
func xaoLetstarStepEnvs(binds any, targetB any, shadow any, iv any) (any, any) {
	if (binds == nil) {
		return shadow, iv
	} else {
		b := alHead(binds)
		vs := xaoBindVarSym(b)
		if alEqual(b, targetB) {
			return shadow, iv
		} else {
			sh1 := func() any { if (vs == nil) { return shadow }; return alPut(shadow, vs, true) }()
			iv1 := xaoBindUpdateIntvars(b, shadow, iv)
			return xaoLetstarStepEnvs(alTail(binds), targetB, sh1, iv1)
		}
	}
}

// Find the single differing expression in two lists while invalidating type facts for preceding setq mutations.
func xaoFindSingleDiffPrefix(xs any, ys any, iv any, found any) any {
	if ((xs == nil) && (ys == nil)) {
		if (found == nil) {
			return nil
		} else {
			return alCons(true, found)
		}
	} else if ((!pairp(xs)) || (!pairp(ys))) {
		return nil
	} else if alEqual(alHead(xs), alHead(ys)) {
		iv1 := func() any { if (found == nil) { return xaoIntvarsDelMutSyms(xaoCollectSetqVars(alHead(xs), nil), iv) }; return iv }()
		return xaoFindSingleDiffPrefix(alTail(xs), alTail(ys), iv1, found)
	} else if (!(found == nil)) {
		return nil
	} else {
		return xaoFindSingleDiffPrefix(alTail(xs), alTail(ys), iv, []any{alHead(xs), alHead(ys), iv})
	}
}

// Find the single differing binding RHS while invalidating type facts for earlier binding setqs.
func xaoFindSingleBindDiffIv(b1 any, b2 any, iv any, found any) any {
	if ((b1 == nil) && (b2 == nil)) {
		if (found == nil) {
			return nil
		} else {
			return alCons(true, found)
		}
	} else if ((!pairp(b1)) || (!pairp(b2))) {
		return nil
	} else {
		p1 := alHead(b1)
		p2 := alHead(b2)
		if (!(pairp(p1) &&
			pairp(p2) &&
			alTruthy(xaoListLenEq(p1, 2)) &&
			alTruthy(xaoListLenEq(p2, 2)) &&
			alEqual(alHead(p1), alHead(p2)))) {
			return nil
		} else if alEqual(alHead(alTail(p1)), alHead(alTail(p2))) {
			iv1 := func() any { if (found == nil) { return xaoIntvarsDelMutSyms(xaoCollectSetqVars(alHead(alTail(p1)), nil), iv) }; return iv }()
			return xaoFindSingleBindDiffIv(alTail(b1), alTail(b2), iv1, found)
		} else if (!(found == nil)) {
			return nil
		} else {
			return xaoFindSingleBindDiffIv(
				alTail(b1),
				alTail(b2),
				iv,
				[]any{alHead(alTail(p1)), alHead(alTail(p2)), iv},
			)
		}
	}
}

// Find the single differing let* binding RHS while tracking sequential shadowing, setq invalidation, and `tctx`.
func xaoFindLetstarBindDiffCtx(b1 any, b2 any, shadow any, iv any, muts any, found any, tctx any) any {
	if ((b1 == nil) && (b2 == nil)) {
		if (found == nil) {
			return nil
		} else {
			return alCons(true, found)
		}
	} else if ((!pairp(b1)) || (!pairp(b2))) {
		return nil
	} else {
		p1 := alHead(b1)
		p2 := alHead(b2)
		if (!(pairp(p1) &&
			pairp(p2) &&
			alTruthy(xaoListLenEq(p1, 2)) &&
			alTruthy(xaoListLenEq(p2, 2)) &&
			alEqual(alHead(p1), alHead(p2)))) {
			return nil
		} else if alEqual(alHead(alTail(p1)), alHead(alTail(p2))) {
			vs := xaoBindVarSym(p1)
			sh1 := func() any { if (vs == nil) { return shadow }; return alPut(shadow, vs, true) }()
			iv0 := xaoIntvarsDelMutSyms(xaoCollectSetqVars(alHead(alTail(p1)), nil), iv)
			iv1 := xaoIntvarsDelMutSyms(muts, xaoBindUpdateIntvarsCtx(p1, shadow, iv0, tctx))
			return xaoFindLetstarBindDiffCtx(alTail(b1), alTail(b2), sh1, iv1, muts, found, tctx)
		} else if (!(found == nil)) {
			return nil
		} else {
			rec := []any{alHead(alTail(p1)), alHead(alTail(p2)), shadow, iv}
			return xaoFindLetstarBindDiffCtx(alTail(b1), alTail(b2), shadow, iv, muts, rec, tctx)
		}
	}
}

// Find the single differing let* binding RHS without extra effect/alias context.
func xaoFindLetstarBindDiff(b1 any, b2 any, shadow any, iv any, muts any, found any) any {
	return xaoFindLetstarBindDiffCtx(b1, b2, shadow, iv, muts, found, nil)
}

// Compute the shadow and type environments active in a let* body after all sequential bindings under `tctx`.
func xaoLetstarFinalEnvsCtx(binds any, shadow any, iv any, muts any, tctx any) (any, any) {
	if (binds == nil) {
		return shadow, iv
	} else {
		b := alHead(binds)
		vs := xaoBindVarSym(b)
		sh1 := func() any { if (vs == nil) { return shadow }; return alPut(shadow, vs, true) }()
		iv0 := func() any { if (pairp(b) && pairp(alTail(b))) { return xaoIntvarsDelMutSyms(xaoCollectSetqVars(alHead(alTail(b)), nil), iv) }; return iv }()
		iv1 := xaoIntvarsDelMutSyms(muts, xaoBindUpdateIntvarsCtx(b, shadow, iv0, tctx))
		return xaoLetstarFinalEnvsCtx(alTail(binds), sh1, iv1, muts, tctx)
	}
}

// Compute the shadow and type environments active in a let* body after all sequential bindings.
func xaoLetstarFinalEnvs(binds any, shadow any, iv any, muts any) any {
	return xaoLetstarFinalEnvsCtx(binds, shadow, iv, muts, nil)
}

// Collect all variables mutated by setq inside the RHS expressions of a binding list.
func xaoBindsRhsSetqSyms(binds any, acc any) any {
	if (binds == nil) {
		return acc
	} else {
		b := alHead(binds)
		if (pairp(b) && pairp(alTail(b))) {
			return xaoBindsRhsSetqSyms(alTail(binds), xaoCollectSetqVars(alHead(alTail(b)), acc))
		} else {
			return xaoBindsRhsSetqSyms(alTail(binds), acc)
		}
	}
}

// Zero-trust congruence step verifier locating the single rewritten subterm across scoping, control forms, and effect/alias context `tctx`.
func xaoVerifyOneStepCtxEff(from any, to_2 any, ruleName any, dir any, lawMap any, impureFns any, shadow any, intVars any, tctx any) any {
	if alEqual(from, to_2) {
		return nil
	} else if alTruthy(xaoVerifyRootStepKCtx(from, to_2, ruleName, dir, lawMap, impureFns, shadow, intVars, nil, tctx)) {
		return true
	} else if (!(pairp(from) &&
		pairp(to_2) &&
		alTruthy(xaoProperListP(from)) &&
		alTruthy(xaoProperListP(to_2)) &&
		symbolp(alHead(from)) &&
		alEq(alHead(from), alHead(to_2)))) {
		return nil
	} else {
		hd := alHead(from)
		if alEq(hd, alSym("quote")) {
			return nil
		} else if alEq(hd, alSym("defvar")) {
			return nil
		} else if alEq(hd, alSym("->>")) {
			return nil
		} else if (alEq(hd, alSym("future")) &&
			alTruthy(xaoListLenEq(from, 2)) &&
			alTruthy(xaoListLenEq(to_2, 2))) {
			return xaoVerifyOneStepCtxEff(
				alHead(alTail(from)),
				alHead(alTail(to_2)),
				ruleName,
				dir,
				lawMap,
				impureFns,
				shadow,
				intVars,
				tctx,
			)
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) &&
			(xaoProperListLen(from) >= 3) &&
			alTruthy(xaoListLenEq(from, xaoProperListLen(to_2)))) {
			b1 := alHead(alTail(from))
			b2 := alHead(alTail(to_2))
			body1 := alTail(alTail(from))
			body2 := alTail(alTail(to_2))
			if alEqual(b1, b2) {
				if (!(alTruthy(xaoProperListP(b1)) && alTruthy(xaoValidLetBindsWithP(b1, nil, tctx)))) {
					return nil
				} else {
					muts := xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, nil))
					iv0 := xaoIntvarsDelMutSyms(muts, intVars)
					bsh, biv0 := xaoLetUpdateEnvsCtx(b1, shadow, iv0, shadow, iv0, tctx)
					biv := xaoIntvarsDelMutSyms(muts, biv0)
					d := xaoFindSingleDiffPrefix(body1, body2, biv, nil)
					return alAnd(
						(!(d == nil)),
						func() any {
							return func() any {
								rec := alTail(d)
								return xaoVerifyOneStepCtxEff(
									alAt(rec, 0),
									alAt(rec, 1),
									ruleName,
									dir,
									lawMap,
									impureFns,
									bsh,
									alAt(rec, 2),
									tctx,
								)
							}()
						},
					)
				}
			} else if alEqual(body1, body2) {
				if (!(alTruthy(xaoProperListP(b1)) && alTruthy(xaoValidLetBindsWithP(b1, nil, tctx)))) {
					return nil
				} else {
					muts := xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, nil))
					iv0 := xaoIntvarsDelMutSyms(muts, intVars)
					d := xaoFindSingleBindDiffIv(b1, b2, iv0, nil)
					return alAnd(
						(!(d == nil)),
						func() any {
							return func() any {
								rec := alTail(d)
								return xaoVerifyOneStepCtxEff(
									alAt(rec, 0),
									alAt(rec, 1),
									ruleName,
									dir,
									lawMap,
									impureFns,
									shadow,
									alAt(rec, 2),
									tctx,
								)
							}()
						},
					)
				}
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("let*")) &&
			(xaoProperListLen(from) >= 3) &&
			alTruthy(xaoListLenEq(from, xaoProperListLen(to_2)))) {
			b1 := alHead(alTail(from))
			b2 := alHead(alTail(to_2))
			body1 := alTail(alTail(from))
			body2 := alTail(alTail(to_2))
			if alEqual(b1, b2) {
				if (!(alTruthy(xaoProperListP(b1)) && alTruthy(xaoValidLetBindsWithP(b1, nil, tctx)))) {
					return nil
				} else {
					muts := xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, nil))
					iv0 := xaoIntvarsDelMutSyms(muts, intVars)
					bsh, biv := xaoLetstarFinalEnvsCtx(b1, shadow, iv0, muts, tctx)
					d := xaoFindSingleDiffPrefix(body1, body2, biv, nil)
					return alAnd(
						(!(d == nil)),
						func() any {
							return func() any {
								rec := alTail(d)
								return xaoVerifyOneStepCtxEff(
									alAt(rec, 0),
									alAt(rec, 1),
									ruleName,
									dir,
									lawMap,
									impureFns,
									bsh,
									alAt(rec, 2),
									tctx,
								)
							}()
						},
					)
				}
			} else if alEqual(body1, body2) {
				if (!(alTruthy(xaoProperListP(b1)) && alTruthy(xaoValidLetBindsWithP(b1, nil, tctx)))) {
					return nil
				} else {
					muts := xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, nil))
					iv0 := xaoIntvarsDelMutSyms(muts, intVars)
					d := xaoFindLetstarBindDiffCtx(b1, b2, shadow, iv0, muts, nil, tctx)
					return alAnd(
						(!(d == nil)),
						func() any {
							return func() any {
								rec := alTail(d)
								return xaoVerifyOneStepCtxEff(
									alAt(rec, 0),
									alAt(rec, 1),
									ruleName,
									dir,
									lawMap,
									impureFns,
									alAt(rec, 2),
									alAt(rec, 3),
									tctx,
								)
							}()
						},
					)
				}
			} else {
				return nil
			}
		} else if alEq(hd, alSym("lambda")) {
			if (!((xaoProperListLen(from) >= 3) && alTruthy(xaoListLenEq(from, xaoProperListLen(to_2))))) {
				return nil
			} else {
				ok1, ps1, rpre1, body1 := xaoSplitLambdaPartsWith(from, tctx)
				ok2, ps2, rpre2, body2 := xaoSplitLambdaPartsWith(to_2, tctx)
				if (!(alTruthy(ok1) && alTruthy(ok2) && alEqual(ps1, ps2) && alEqual(rpre1, rpre2))) {
					return nil
				} else {
					psh := xaoShadowAddParams(ps1, shadow)
					muts := xaoCollectSetqVarsList(body1, nil)
					piv := xaoIntvarsDelMutSyms(muts, xaoIntvarsUpdateBinderParams(ps1, intVars))
					d := xaoFindSingleDiffPrefix(body1, body2, piv, nil)
					return alAnd(
						(!(d == nil)),
						func() any {
							return func() any {
								rec := alTail(d)
								return xaoVerifyOneStepCtxEff(
									alAt(rec, 0),
									alAt(rec, 1),
									ruleName,
									dir,
									lawMap,
									impureFns,
									psh,
									alAt(rec, 2),
									tctx,
								)
							}()
						},
					)
				}
			}
		} else if (alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) {
			if (!((xaoProperListLen(from) >= 4) &&
				alTruthy(xaoListLenEq(from, xaoProperListLen(to_2))) &&
				alEqual(alHead(alTail(from)), alHead(alTail(to_2))) &&
				alTruthy(xaoProperListP(alHead(alTail(from)))) &&
				alTruthy(xaoValidTypedBindersWithP(alHead(alTail(from)), tctx)))) {
				return nil
			} else {
				rhs1 := nth(2, from)
				rhs2 := nth(2, to_2)
				body1 := alTail(alTail(alTail(from)))
				body2 := alTail(alTail(alTail(to_2)))
				if alEqual(body1, body2) {
					return xaoVerifyOneStepCtxEff(rhs1, rhs2, ruleName, dir, lawMap, impureFns, shadow, intVars, tctx)
				} else if alEqual(rhs1, rhs2) {
					bsh := xaoShadowAddParams(alHead(alTail(from)), shadow)
					iv0 := xaoIntvarsDelMutSyms(xaoCollectSetqVars(rhs1, nil), intVars)
					biv := xaoBindUpdateMvIntvars(alHead(alTail(from)), rhs1, shadow, intVars, iv0, tctx)
					d := xaoFindSingleDiffPrefix(body1, body2, biv, nil)
					return alAnd(
						(!(d == nil)),
						func() any {
							return func() any {
								rec := alTail(d)
								return xaoVerifyOneStepCtxEff(
									alAt(rec, 0),
									alAt(rec, 1),
									ruleName,
									dir,
									lawMap,
									impureFns,
									bsh,
									alAt(rec, 2),
									tctx,
								)
							}()
						},
					)
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("case")) &&
			(xaoProperListLen(from) >= 2) &&
			alTruthy(xaoListLenEq(from, xaoProperListLen(to_2)))) {
			s1 := alHead(alTail(from))
			s2 := alHead(alTail(to_2))
			cs1 := alTail(alTail(from))
			cs2 := alTail(alTail(to_2))
			if alEqual(cs1, cs2) {
				return xaoVerifyOneStepCtxEff(s1, s2, ruleName, dir, lawMap, impureFns, shadow, intVars, tctx)
			} else if alEqual(s1, s2) {
				d := xaoFindSingleDiffLoop(cs1, cs2, nil)
				if (d == nil) {
					return nil
				} else {
					c1 := alHead(alTail(d))
					c2 := alTail(alTail(d))
					if (!(pairp(c1) &&
						pairp(c2) &&
						alTruthy(xaoProperListP(c1)) &&
						alTruthy(xaoProperListP(c2)) &&
						pairp(alTail(c1)) &&
						pairp(alTail(c2)) &&
						alEqual(alHead(c1), alHead(c2)))) {
						return nil
					} else {
						iv0 := xaoIntvarsDelMutSyms(xaoCollectSetqVars(s1, nil), intVars)
						db := xaoFindSingleDiffPrefix(alTail(c1), alTail(c2), iv0, nil)
						return alAnd(
							(!(db == nil)),
							func() any {
								return func() any {
									rec := alTail(db)
									return xaoVerifyOneStepCtxEff(
										alAt(rec, 0),
										alAt(rec, 1),
										ruleName,
										dir,
										lawMap,
										impureFns,
										shadow,
										alAt(rec, 2),
										tctx,
									)
								}()
							},
						)
					}
				}
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("match")) || alEq(hd, alSym("recv-match"))) &&
			(xaoProperListLen(from) >= func() any { if alEq(hd, alSym("match")) { return 2 }; return 1 }()) &&
			alTruthy(xaoListLenEq(from, xaoProperListLen(to_2)))) {
			isM := alEq(hd, alSym("match"))
			s1 := func() any { if alTruthy(isM) { return alHead(alTail(from)) }; return nil }()
			s2 := func() any { if alTruthy(isM) { return alHead(alTail(to_2)) }; return nil }()
			cs1 := func() any { if alTruthy(isM) { return alTail(alTail(from)) }; return alTail(from) }()
			cs2 := func() any { if alTruthy(isM) { return alTail(alTail(to_2)) }; return alTail(to_2) }()
			if (alTruthy(isM) && alEqual(cs1, cs2)) {
				return xaoVerifyOneStepCtxEff(s1, s2, ruleName, dir, lawMap, impureFns, shadow, intVars, tctx)
			} else if ((!alTruthy(isM)) || alEqual(s1, s2)) {
				d := xaoFindSingleDiffLoop(cs1, cs2, nil)
				if (d == nil) {
					return nil
				} else {
					c1 := alHead(alTail(d))
					c2 := alTail(alTail(d))
					if (!(pairp(c1) &&
						pairp(c2) &&
						alTruthy(xaoProperListP(c1)) &&
						alTruthy(xaoProperListP(c2)) &&
						pairp(alTail(c1)) &&
						pairp(alTail(c2)))) {
						return nil
					} else if ((!alTruthy(isM)) &&
						pairp(alHead(c1)) &&
						pairp(alHead(c2)) &&
						symbolp(alHead(alHead(c1))) &&
						alEqual(stringDowncase(alStr(alHead(alHead(c1)))), ":after") &&
						alEqual(alHead(alHead(c1)), alHead(alHead(c2)))) {
						a1 := alHead(c1)
						a2 := alHead(c2)
						if (alEqual(alTail(c1), alTail(c2)) &&
							pairp(alTail(a1)) &&
							pairp(alTail(a2)) &&
							alEqual(alTail(alTail(a1)), alTail(alTail(a2)))) {
							return xaoVerifyOneStepCtxEff(
								alHead(alTail(a1)),
								alHead(alTail(a2)),
								ruleName,
								dir,
								lawMap,
								impureFns,
								shadow,
								intVars,
								tctx,
							)
						} else if alEqual(a1, a2) {
							iv0 := xaoIntvarsDelMutSyms(xaoCollectSetqVarsList(alTail(a1), nil), intVars)
							db := xaoFindSingleDiffPrefix(alTail(c1), alTail(c2), iv0, nil)
							return alAnd(
								(!(db == nil)),
								func() any {
									return func() any {
										rec := alTail(db)
										return xaoVerifyOneStepCtxEff(
											alAt(rec, 0),
											alAt(rec, 1),
											ruleName,
											dir,
											lawMap,
											impureFns,
											shadow,
											alAt(rec, 2),
											tctx,
										)
									}()
								},
							)
						} else {
							return nil
						}
					} else if (!(alEqual(alHead(c1), alHead(c2)))) {
						return nil
					} else {
						pvars := xaoCollectMatchPatVars(alHead(c1), nil)
						csh := xaoShadowAddSyms(pvars, shadow)
						scrutNi := alOr((!alTruthy(isM)), func() any { return xaoExprMayBeNonIntCtxP(s1, shadow, intVars, tctx) })
						iv0 := func() any { if alTruthy(isM) { return xaoIntvarsDelMutSyms(xaoCollectSetqVars(s1, nil), intVars) }; return intVars }()
						civ := func() any { if alTruthy(scrutNi) { return xaoIntvarsMarkNonIntSyms(pvars, iv0) }; return xaoIntvarsDelSyms(pvars, iv0) }()
						db := xaoFindSingleDiffPrefix(alTail(c1), alTail(c2), civ, nil)
						return alAnd(
							(!(db == nil)),
							func() any {
								return alAnd(
									(!(symbolp(alHead(alAt(alTail(db), 0))) &&
										alEqual(stringDowncase(alStr(alHead(alAt(alTail(db), 0)))), ":when"))),
									func() any {
										return func() any {
											rec := alTail(db)
											return xaoVerifyOneStepCtxEff(
												alAt(rec, 0),
												alAt(rec, 1),
												ruleName,
												dir,
												lawMap,
												impureFns,
												csh,
												alAt(rec, 2),
												tctx,
											)
										}()
									},
								)
							},
						)
					}
				}
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("cond")) && alTruthy(xaoListLenEq(from, xaoProperListLen(to_2)))) {
			d := xaoFindSingleDiffPrefix(alTail(from), alTail(to_2), intVars, nil)
			if (d == nil) {
				return nil
			} else {
				drec := alTail(d)
				c1 := alAt(drec, 0)
				c2 := alAt(drec, 1)
				iv0 := alAt(drec, 2)
				if (!(pairp(c1) &&
					pairp(c2) &&
					alTruthy(xaoProperListP(c1)) &&
					alTruthy(xaoProperListP(c2)) &&
					alTruthy(xaoListLenEq(c1, xaoProperListLen(c2))))) {
					return nil
				} else {
					dc := xaoFindSingleDiffPrefix(c1, c2, iv0, nil)
					if (dc == nil) {
						return nil
					} else {
						crec := alTail(dc)
						if (alEqual(alAt(crec, 0), alHead(c1)) &&
							(alEq(alHead(c1), alSym("else")) || alEq(alHead(c1), true))) {
							return nil
						} else {
							return xaoVerifyOneStepCtxEff(
								alAt(crec, 0),
								alAt(crec, 1),
								ruleName,
								dir,
								lawMap,
								impureFns,
								shadow,
								alAt(crec, 2),
								tctx,
							)
						}
					}
				}
			}
		} else if alEq(hd, alSym("while")) {
			ivW := xaoIntvarsDelMutSyms(xaoCollectSetqVarsList(alTail(from), nil), intVars)
			d := xaoFindSingleDiffLoop(alTail(from), alTail(to_2), nil)
			return alAnd(
				(!(d == nil)),
				func() any {
					return xaoVerifyOneStepCtxEff(
						alHead(alTail(d)),
						alTail(alTail(d)),
						ruleName,
						dir,
						lawMap,
						impureFns,
						shadow,
						ivW,
						tctx,
					)
				},
			)
		} else if (alEq(hd, alSym("setq")) &&
			alTruthy(xaoListLenEq(from, 3)) &&
			alTruthy(xaoListLenEq(to_2, 3)) &&
			alEqual(alHead(alTail(from)), alHead(alTail(to_2)))) {
			return xaoVerifyOneStepCtxEff(
				nth(2, from),
				nth(2, to_2),
				ruleName,
				dir,
				lawMap,
				impureFns,
				shadow,
				intVars,
				tctx,
			)
		} else {
			d := xaoFindSingleDiffPrefix(alTail(from), alTail(to_2), intVars, nil)
			return alAnd(
				(!(d == nil)),
				func() any {
					return func() any {
						rec := alTail(d)
						return xaoVerifyOneStepCtxEff(
							alAt(rec, 0),
							alAt(rec, 1),
							ruleName,
							dir,
							lawMap,
							impureFns,
							shadow,
							alAt(rec, 2),
							tctx,
						)
					}()
				},
			)
		}
	}
}

// Zero-trust congruence step verifier without extra effect/alias context.
func xaoVerifyOneStepCtx(from any, to_2 any, ruleName any, dir any, lawMap any, impureFns any, shadow any, intVars any) any {
	return xaoVerifyOneStepCtxEff(from, to_2, ruleName, dir, lawMap, impureFns, shadow, intVars, nil)
}

// Verify a single equational rewrite step under empty lexical shadow and type environments.
func xaoVerifyOneStep(from any, to_2 any, ruleName any, dir any, lawMap any, impureFns any) any {
	return xaoVerifyOneStepCtxEff(
		from,
		to_2,
		ruleName,
		dir,
		lawMap,
		impureFns,
		map[any]any{},
		map[any]any{},
		nil,
	)
}

// Replay and verify a sequential chain of proof steps from source expression to target expression.
func xaoVerifyChainLoop(cur any, target any, steps any, lawMap any, impureFns any, shadow any, intVars any) any {
	return xaoVerifyChainLoopKCtx(cur, target, steps, lawMap, impureFns, shadow, intVars, nil, nil)
}

// Chain verifier for a def body root of declared class `k` under effect/alias context `tctx`.
func xaoVerifyChainLoopKCtx(cur any, target any, steps any, lawMap any, impureFns any, shadow any, intVars any, k any, tctx any) any {
	if (steps == nil) {
		return alEqual(cur, target)
	} else {
		st := alHead(steps)
		sfrom := nth(0, st)
		sto := nth(1, st)
		srule := nth(2, st)
		sdir := nth(3, st)
		if (!(alEqual(cur, sfrom))) {
			return nil
		} else if (!(alTruthy(xaoVerifyOneStepCtxEff(sfrom, sto, srule, sdir, lawMap, impureFns, shadow, intVars, tctx)) ||
			((!(k == nil)) &&
				alTruthy(xaoVerifyRootStepKCtx(sfrom, sto, srule, sdir, lawMap, impureFns, shadow, intVars, k, tctx))))) {
			return nil
		} else {
			return xaoVerifyChainLoopKCtx(sto, target, alTail(steps), lawMap, impureFns, shadow, intVars, k, tctx)
		}
	}
}

// Chain verifier for a def body root of declared class k without extra effect/alias context.
func xaoVerifyChainLoopK(cur any, target any, steps any, lawMap any, impureFns any, shadow any, intVars any, k any) any {
	return xaoVerifyChainLoopKCtx(cur, target, steps, lawMap, impureFns, shadow, intVars, k, nil)
}

// Independently verify an entire e-graph proof certificate under a lexical shadow and type context.
func xaoVerifyRewriteCtx(origExpr any, optExpr any, proofSteps any, laws any, impureFns any, shadow any, intVars any) any {
	if (proofSteps == nil) {
		return alEqual(origExpr, optExpr)
	} else {
		lawMap := xaoBuildLawMap(laws)
		return xaoVerifyChainLoop(origExpr, optExpr, proofSteps, lawMap, impureFns, shadow, intVars)
	}
}

// Independently verify an equational proof certificate with an interprocedural impure-function map.
func xaoVerifyRewriteWith(origExpr any, optExpr any, proofSteps any, laws any, impureFns any) any {
	return xaoVerifyRewriteCtx(
		origExpr,
		optExpr,
		proofSteps,
		laws,
		impureFns,
		map[any]any{},
		map[any]any{},
	)
}

// Independently verify an equational proof certificate under default empty environments.
func xaoVerifyRewrite(origExpr any, optExpr any, proofSteps any, laws any) any {
	return xaoVerifyRewriteCtx(origExpr, optExpr, proofSteps, laws, nil, map[any]any{}, map[any]any{})
}

// Construct an empty 8-slot HAMT-backed e-graph state vector.
func xaoEgEmpty() any {
	return []any{
		0,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
		map[any]any{},
		map[any]any{},
	}
}

// Return the next fresh e-node ID counter from an e-graph.
func xaoEgNext(eg []any) int64 {
	return alAt(eg, 0)
}

// Return the union-find parent HAMT from an e-graph.
func xaoEgUf(eg []any) XaoIntMap {
	return alAt(eg, 1)
}

// Return the node-ID to node-data HAMT from an e-graph.
func xaoEgRaw(eg []any) XaoRawTable {
	return alAt(eg, 2)
}

// Return the canonical e-node hash-consing HAMT from an e-graph.
func xaoEgHcons(eg []any) XaoHconsMap {
	return alAt(eg, 3)
}

// Return the root class-ID to member node-ID list HAMT from an e-graph.
func xaoEgClasses(eg []any) XaoClassMap {
	return alAt(eg, 4)
}

// Return the accumulated proof-edge list recording every union and congruence merge.
func xaoEgPedges(eg []any) [][]any {
	return alAt(eg, 5)
}

// Return the HAMT of node IDs marked reduced by directional rewrites (for extraction tie-breaking).
func xaoEgReduced(eg []any) XaoIntSet {
	return alAt(eg, 6)
}

// Return the operator-indexed HAMT mapping op symbols to canonical node IDs for fast e-matching.
func xaoEgOpnids(eg []any) XaoOpnidsMap {
	return alAt(eg, 7)
}

// Return the (leaf ...) or (app op args) e-node shape from a node-data record.
func xaoNdEnode(nd []any) any {
	return alAt(nd, 0)
}

// Return the concrete representative S-expression stored in a node-data record.
func xaoNdExpr(nd []any) any {
	return alAt(nd, 1)
}

// Return the cached AST size stored in a node-data record.
func xaoNdSize(nd []any) int64 {
	return alAt(nd, 2)
}

// Return the cached purity flag stored in a node-data record.
func xaoNdPure(nd []any) any {
	return alAt(nd, 3)
}

// Follow union-find parent links in the HAMT to find an e-class's canonical root ID.
func xaoFind(cid int64, uf XaoIntMap) int64 {
	par := alGet(uf, cid)
	if (par == nil) {
		return cid
	} else {
		return xaoFind(par, uf)
	}
}

// Inline fast-path exact list-length check for arities 0..3 (falling back to `xao-list-len-eq`) used heavily during e-matching.
func xaoListLenEqFast(xs any, n int64) bool {
	if (n == 2) {
		return (pairp(xs) && pairp(alTail(xs)) && (alTail(alTail(xs)) == nil))
	} else if (n == 1) {
		return (pairp(xs) && (alTail(xs) == nil))
	} else if (n == 3) {
		return (pairp(xs) &&
			pairp(alTail(xs)) &&
			pairp(alTail(alTail(xs))) &&
			(alTail(alTail(alTail(xs))) == nil))
	} else if (n == 0) {
		return (xs == nil)
	} else {
		return xaoListLenEq(xs, n)
	}
}

// Return true when every e-class ID in `args` is already a union-find root, letting e-node canonicalization skip list allocation.
func xaoCanonArgsSameP(args XaoIntList, uf XaoIntMap) bool {
	if (args == nil) {
		return true
	} else if (!(alHas(uf, alHead(args)))) {
		return xaoCanonArgsSameP(alTail(args), uf)
	} else {
		return nil
	}
}

// Canonicalize a list of child e-node IDs via union-find lookup.
func xaoCanonArgsLoop(args XaoIntList, uf XaoIntMap, acc XaoIntList) XaoIntList {
	if (args == nil) {
		return reverse(acc)
	} else {
		return xaoCanonArgsLoop(alTail(args), uf, alCons(xaoFind(alHead(args), uf), acc))
	}
}

// Canonicalize common unary and binary nodes in one root pass; retain the original key if nothing changes.
func xaoCanonEnode(enode any, uf XaoIntMap) any {
	if (alEq(alHead(enode), alSym("leaf")) || (alLen(uf) == 0)) {
		return enode
	} else {
		args := alHead(alTail(alTail(enode)))
		if (args == nil) {
			return enode
		} else if (alTail(args) == nil) {
			a := alHead(args)
			r := xaoFind(a, uf)
			if (a == r) {
				return enode
			} else {
				return []any{alSym("app"), alHead(alTail(enode)), []any{r}}
			}
		} else if (alTail(alTail(args)) == nil) {
			a := alHead(args)
			b := alHead(alTail(args))
			ra := xaoFind(a, uf)
			rb := xaoFind(b, uf)
			if ((a == ra) && (b == rb)) {
				return enode
			} else {
				return []any{alSym("app"), alHead(alTail(enode)), []any{ra, rb}}
			}
		} else if alTruthy(xaoCanonArgsSameP(args, uf)) {
			return enode
		} else {
			return []any{alSym("app"), alHead(alTail(enode)), xaoCanonArgsLoop(args, uf, nil)}
		}
	}
}

// Reconstruct argument expressions, total AST size, and combined purity from child node IDs.
func xaoBuildExprArgs(cids XaoIntList, rawtbl XaoRawTable, accExprs []any, accSz int64, allPure any) ([]any, int64, any) {
	if (cids == nil) {
		return reverse(accExprs), accSz, allPure
	} else {
		nd := alGet(rawtbl, alHead(cids))
		nsz := xaoNdSize(nd)
		np := xaoNdPure(nd)
		nextSz := func() any { if ((accSz < 0) || (nsz < 0)) { return -1 }; return alWrap((accSz + nsz)) }()
		nextP := func() any {
			if ((allPure == nil) || (np == nil)) {
				return nil
			} else if (alEq(allPure, alSym("lazy")) || alEq(np, alSym("lazy"))) {
				return alSym("lazy")
			} else {
				return true
			}
		}()
		return xaoBuildExprArgs(alTail(cids), rawtbl, alCons(xaoNdExpr(nd), accExprs), nextSz, nextP)
	}
}

// Build a node-data vector (enode, concrete expr, AST size, purity) for a newly interned e-node.
func xaoEnodeToNdata(enode any, rawtbl XaoRawTable, impureFns any, shadow XaoShadowSet) []any {
	if alEq(alHead(enode), alSym("leaf")) {
		v := alTail(enode)
		if (!pairp(v)) {
			return []any{enode, v, 1, true}
		} else {
			return []any{enode, v, -1, alSym("lazy")}
		}
	} else {
		op := nth(1, enode)
		cids := nth(2, enode)
		aexprs, asz, apure := xaoBuildExprArgs(cids, rawtbl, nil, 1, true)
		expr := alCons(op, aexprs)
		opPure := alAnd(
			(!(apure == nil)),
			func() any {
				return alAnd(
					(!(alHas(shadow, op))),
					func() any {
						return alAnd(
							(!((!(impureFns == nil)) && alHas(impureFns, op))),
							func() any {
								return alOr(
									xaoPureOpP(op),
									func() any {
										return alAnd(
											(alEq(op, alSym("/")) || alEq(op, alSym("mod"))),
											func() any {
												return alAnd(
													xaoListLenEqFast(aexprs, 2),
													func() any {
														return xaoNonzeroIntLitP(alHead(alTail(aexprs)))
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		pure := func() any { if alTruthy(opPure) { return apure }; return nil }()
		return []any{enode, expr, asz, pure}
	}
}

// Register a newly interned operator application node ID in the op-indexed HAMT.
func xaoAddOpnid(op AlSym, nid int64, opNids XaoOpnidsMap) XaoOpnidsMap {
	old := alMapGetOr(opNids, op, nil)
	return alPut(opNids, op, alCons(nid, old))
}

// Linear-map variant registering an operator node ID during congruence-closure rebuild.
func xaoAddOpnidLin(op AlSym, nid int64, opNids XaoUniqOpnidsMap) XaoUniqOpnidsMap {
	old := alMapGetOr(opNids, op, nil)
	return alPut(opNids, op, alCons(nid, old))
}

// Allocate a new e-node ID and singleton e-class when hash-consing finds no canonical match.
func xaoInternFresh(enode any, cn any, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	nid := xaoEgNext(eg)
	nd := xaoEnodeToNdata(enode, xaoEgRaw(eg), impureFns, shadow)
	nraw := alPut(xaoEgRaw(eg), nid, nd)
	nhc := alPut(xaoEgHcons(eg), cn, nid)
	ncls := alPut(xaoEgClasses(eg), nid, []any{nid})
	nop := func() any { if alEq(alHead(enode), alSym("app")) { return xaoAddOpnid(nth(1, enode), nid, xaoEgOpnids(eg)) }; return xaoEgOpnids(eg) }()
	neg := []any{alWrap((nid + 1)), xaoEgUf(eg), nraw, nhc, ncls, xaoEgPedges(eg), xaoEgReduced(eg), nop}
	return nid, neg
}

// Reuse an existing hash-consed node ID, or link a congruent concrete term with a 'cong proof edge.
func xaoInternExisting(enode any, oldnid int64, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	if alEq(alHead(enode), alSym("leaf")) {
		return oldnid, eg
	} else {
		rawtbl := xaoEgRaw(eg)
		oldnd := alGet(rawtbl, oldnid)
		if alEqual(xaoNdEnode(oldnd), enode) {
			return oldnid, eg
		} else {
			nd := xaoEnodeToNdata(enode, rawtbl, impureFns, shadow)
			if alEqual(xaoNdExpr(oldnd), xaoNdExpr(nd)) {
				return oldnid, eg
			} else {
				nid := xaoEgNext(eg)
				uf := xaoEgUf(eg)
				root := xaoFind(oldnid, uf)
				nuf := alPut(uf, nid, root)
				nraw := alPut(rawtbl, nid, nd)
				edge := []any{nid, oldnid, alSym("cong"), nil, nil}
				npf := alCons(edge, xaoEgPedges(eg))
				neg := []any{
					alWrap((nid + 1)),
					nuf,
					nraw,
					xaoEgHcons(eg),
					xaoEgClasses(eg),
					npf,
					xaoEgReduced(eg),
					xaoEgOpnids(eg),
				}
				return nid, neg
			}
		}
	}
}

// Hash-cons an e-node into the e-graph, recording a congruence proof edge when shapes differ.
func xaoInternRaw(enode any, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	cn := xaoCanonEnode(enode, xaoEgUf(eg))
	hit := alMapGetOr(xaoEgHcons(eg), cn, -1)
	if (hit >= 0) {
		return xaoInternExisting(enode, hit, eg, impureFns, shadow)
	} else {
		return xaoInternFresh(enode, cn, eg, impureFns, shadow)
	}
}

// Recognize scoping, control, quoting, and mutation forms kept as opaque leaves inside the e-graph.
func xaoSpecialOpaqueHeadP(sym any) any {
	__xar_case_k := sym
	switch __xar_case_k {
	case alSym("quote"):
		return true
	case alSym("quasiquote"):
		return true
	case alSym("unquote"):
		return true
	case alSym("unquote-splicing"):
		return true
	case alSym("let"):
		return true
	case alSym("par-let"):
		return true
	case alSym("let*"):
		return true
	case alSym("->>"):
		return true
	case alSym("future"):
		return true
	case alSym("lambda"):
		return true
	case alSym("mv-let"):
		return true
	case alSym("bind"):
		return true
	case alSym("match"):
		return true
	case alSym("recv-match"):
		return true
	case alSym("with-arena"):
		return true
	case alSym("module"):
		return true
	case alSym("import"):
		return true
	case alSym("cond"):
		return true
	case alSym("case"):
		return true
	case alSym("progn"):
		return true
	case alSym("while"):
		return true
	case alSym("catch-return"):
		return true
	case alSym("return-val"):
		return true
	case alSym("setq"):
		return true
	case alSym("defvar"):
		return true
	default:
		return nil
	}
}

// Recursively intern a list of argument expressions into the e-graph.
func xaoAddExprList(args any, eg any, impureFns any, shadow any, acc any) (any, any) {
	if (args == nil) {
		return reverse(acc), eg
	} else {
		cid, eg1 := xaoAddExpr(alHead(args), eg, impureFns, shadow)
		return xaoAddExprList(alTail(args), eg1, impureFns, shadow, alCons(cid, acc))
	}
}

// Lower a concrete S-expression bottom-up into e-nodes, stopping at opaque or shadowed heads.
func xaoAddExpr(expr any, eg any, impureFns any, shadow any) any {
	if ((!pairp(expr)) ||
		(!symbolp(alHead(expr))) ||
		(!alTruthy(xaoProperListP(expr))) ||
		alTruthy(xaoSpecialOpaqueHeadP(alHead(expr))) ||
		alHas(shadow, alHead(expr))) {
		return xaoInternRaw(alCons(alSym("leaf"), expr), eg, impureFns, shadow)
	} else {
		op := alHead(expr)
		args := alTail(expr)
		cids, eg1 := xaoAddExprList(args, eg, impureFns, shadow, nil)
		return xaoInternRaw([]any{alSym("app"), op, cids}, eg1, impureFns, shadow)
	}
}

// Link distinct, already resolved roots without repeating union-find lookups. Keep the lowest root ID.
func xaoUnionRoots(r1 int64, r2 int64, edge any, eg []any) []any {
	uf := xaoEgUf(eg)
	nuf := func() any { if (r1 < r2) { return alPut(uf, r2, r1) }; return alPut(uf, r1, r2) }()
	npf := alCons(edge, xaoEgPedges(eg))
	return []any{
		xaoEgNext(eg),
		nuf,
		xaoEgRaw(eg),
		xaoEgHcons(eg),
		xaoEgClasses(eg),
		npf,
		xaoEgReduced(eg),
		xaoEgOpnids(eg),
	}
}

// Merge congruent nodes unless an earlier merge in the same batch already linked their roots.
func xaoUnion(u int64, v int64, edge any, eg []any) []any {
	uf := xaoEgUf(eg)
	r1 := xaoFind(u, uf)
	r2 := xaoFind(v, uf)
	if (r1 == r2) {
		return eg
	} else {
		return xaoUnionRoots(r1, r2, edge, eg)
	}
}

// Congruence closure rebuild (HAMT-accelerated, 100% tail-recursive)
// Compress all union-find parent pointers directly to their canonical roots after congruence closure.
func xaoFlattenUfLoop(keys XaoIntList, uf XaoIntMap, acc XaoUniqIntMap) XaoUniqIntMap {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		r := xaoFind(k, uf)
		if (k == r) {
			return xaoFlattenUfLoop(alTail(keys), uf, acc)
		} else {
			return xaoFlattenUfLoop(alTail(keys), uf, alPut(acc, k, r))
		}
	}
}

// Enqueue a congruence merge pair when two colliding canonical e-nodes belong to different classes.
func xaoMaybeQueueMerge(kept int64, dup int64, uf XaoIntMap, merges []struct{ Head int64; Tail int64 }) []struct{ Head int64; Tail int64 } {
	r1 := xaoFind(kept, uf)
	r2 := xaoFind(dup, uf)
	if (r1 == r2) {
		return merges
	} else {
		return alCons(alCons(kept, dup), merges)
	}
}

// Re-canonicalize old keys, propagating reduced flags and collecting collisions in the same order.
// Resolving a previously resolved child is equivalent because unions only link roots.
func xaoRebuildScanLoop(keys []any, oldhc XaoHconsMap, uf XaoIntMap, newhc XaoUniqHconsMap, merges []struct{ Head int64; Tail int64 }, red XaoIntSet) (XaoHconsMap, []struct{ Head int64; Tail int64 }, XaoIntSet) {
	if (keys == nil) {
		return newhc, merges, red
	} else {
		k := alHead(keys)
		nid := alGet(oldhc, k)
		cn := xaoCanonEnode(k, uf)
		hit := alGet(newhc, cn)
		if (hit == nil) {
			return xaoRebuildScanLoop(alTail(keys), oldhc, uf, alPut(newhc, cn, nid), merges, red)
		} else if (nid < hit) {
			var newhc2 XaoUniqHconsMap = alPut(newhc, cn, nid)
			nred := func() any { if alHas(red, hit) { return alPut(red, nid, true) }; return red }()
			nmerges := xaoMaybeQueueMerge(nid, hit, uf, merges)
			return xaoRebuildScanLoop(alTail(keys), oldhc, uf, newhc2, nmerges, nred)
		} else {
			nred := func() any { if alHas(red, nid) { return alPut(red, hit, true) }; return red }()
			nmerges := xaoMaybeQueueMerge(hit, nid, uf, merges)
			return xaoRebuildScanLoop(alTail(keys), oldhc, uf, newhc, nmerges, nred)
		}
	}
}

// Union every colliding node pair discovered during rebuild with an explicit 'cong proof edge.
func xaoApplyCongMerges(merges []struct{ Head int64; Tail int64 }, eg []any) []any {
	if (merges == nil) {
		return eg
	} else {
		mp := alHead(merges)
		u := alHead(mp)
		v := alTail(mp)
		edge := []any{u, v, alSym("cong"), nil, nil}
		eg1 := xaoUnion(u, v, edge, eg)
		return xaoApplyCongMerges(alTail(merges), eg1)
	}
}

// Rebuild class and operator buckets directly from canonical keys, keeping their member order.
func xaoBuildClassesLoop(keys []any, hc XaoHconsMap, uf XaoIntMap, cls XaoUniqClassMap, opnids XaoUniqOpnidsMap) (XaoClassMap, XaoOpnidsMap) {
	if (keys == nil) {
		return cls, opnids
	} else {
		k := alHead(keys)
		nid := alGet(hc, k)
		cid := xaoFind(nid, uf)
		oldC := alGet(cls, cid)
		var ncls XaoUniqClassMap = alPut(cls, cid, alCons(nid, oldC))
		var nop XaoUniqOpnidsMap = func() any { if alEq(alHead(k), alSym("app")) { return xaoAddOpnidLin(alHead(alTail(k)), nid, opnids) }; return opnids }()
		return xaoBuildClassesLoop(alTail(keys), hc, uf, ncls, nop)
	}
}

// Restore e-graph hash-cons and congruence invariants iteratively until no new merges occur.
func xaoRebuild(eg []any) []any {
	uf := xaoEgUf(eg)
	hc := xaoEgHcons(eg)
	rawtbl := xaoEgRaw(eg)
	newhc, merges, nred := xaoRebuildScanLoop(mapKeys(hc), hc, uf, map[any]any{}, nil, xaoEgReduced(eg))
	eg1 := []any{
		xaoEgNext(eg),
		uf,
		rawtbl,
		newhc,
		xaoEgClasses(eg),
		xaoEgPedges(eg),
		nred,
		xaoEgOpnids(eg),
	}
	if (!(merges == nil)) {
		return xaoRebuild(xaoApplyCongMerges(merges, eg1))
	} else {
		flatuf := xaoFlattenUfLoop(mapKeys(uf), uf, map[any]any{})
		ncls, nop := xaoBuildClassesLoop(mapKeys(newhc), newhc, flatuf, map[any]any{}, map[any]any{})
		return []any{xaoEgNext(eg1), flatuf, rawtbl, newhc, ncls, xaoEgPedges(eg1), nred, nop}
	}
}

// E-matching (op-indexed via HAMT op-nids!)
// Bind or unify a pattern variable against an e-class ID during e-matching.
func xaoEmatchPvar(v AlSym, cid int64, env XaoSymIntMap) []XaoSymIntMap {
	hit := alGet(env, v)
	if (hit == nil) {
		return []any{alPut(env, v, cid)}
	} else if (hit == cid) {
		return []any{env}
	} else {
		return nil
	}
}

// Match a literal leaf pattern against an e-class via hash-cons lookup.
func xaoEmatchPlit(val any, cid int64, env XaoSymIntMap, eg []any) []XaoSymIntMap {
	hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), val), -1)
	if (hit < 0) {
		return nil
	} else if (xaoFind(hit, xaoEgUf(eg)) == cid) {
		return []any{env}
	} else {
		return nil
	}
}

// Extend a list of partial match environments against one argument pattern and child e-class.
func xaoEmatchArgEnvs(pat any, cid int64, envs []XaoSymIntMap, eg []any, acc []XaoSymIntMap) []XaoSymIntMap {
	if (envs == nil) {
		return acc
	} else {
		hits := xaoEmatchPat(pat, cid, alHead(envs), eg)
		return xaoEmatchArgEnvs(pat, cid, alTail(envs), eg, xaoRevAppend(hits, acc))
	}
}

// E-match a sequence of argument patterns against an e-node's child e-classes.
func xaoEmatchArgs(pats []any, cids XaoIntList, envs []XaoSymIntMap, eg []any) []XaoSymIntMap {
	if ((pats == nil) && (cids == nil)) {
		return envs
	} else if ((pats == nil) || (cids == nil) || (envs == nil)) {
		return nil
	} else if (alTail(envs) == nil) {
		pat := alHead(pats)
		tag := alHead(pat)
		env := alHead(envs)
		uf := xaoEgUf(eg)
		rc := xaoFind(alHead(cids), uf)
		if alEq(tag, alSym("pvar")) {
			v := alTail(pat)
			hit := alGet(env, v)
			if (hit == nil) {
				return xaoEmatchArgs(alTail(pats), alTail(cids), []any{alPut(env, v, rc)}, eg)
			} else if (hit == rc) {
				return xaoEmatchArgs(alTail(pats), alTail(cids), envs, eg)
			} else {
				return nil
			}
		} else if alEq(tag, alSym("plit")) {
			hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), alTail(pat)), -1)
			if ((hit >= 0) && (xaoFind(hit, uf) == rc)) {
				return xaoEmatchArgs(alTail(pats), alTail(cids), envs, eg)
			} else {
				panic("non-exhaustive")
			}
		} else {
			nenvs := xaoEmatchPat(pat, rc, env, eg)
			return xaoEmatchArgs(alTail(pats), alTail(cids), nenvs, eg)
		}
	} else {
		rc := xaoFind(alHead(cids), xaoEgUf(eg))
		nenvs := xaoEmatchArgEnvs(alHead(pats), rc, envs, eg, nil)
		return xaoEmatchArgs(alTail(pats), alTail(cids), nenvs, eg)
	}
}

// Scan member e-nodes of an e-class matching a nested operator application pattern.
func xaoEmatchAppNids(op AlSym, pargs []any, parglen int64, nids XaoIntList, env XaoSymIntMap, eg []any, acc []XaoSymIntMap) []XaoSymIntMap {
	if (nids == nil) {
		return acc
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(alGet(xaoEgRaw(eg), nid))
		if (alEq(alHead(enode), alSym("app")) &&
			alEq(nth(1, enode), op) &&
			alTruthy(xaoListLenEqFast(nth(2, enode), parglen))) {
			hits := xaoEmatchArgs(pargs, nth(2, enode), []any{env}, eg)
			return xaoEmatchAppNids(op, pargs, parglen, alTail(nids), env, eg, xaoRevAppend(hits, acc))
		} else {
			return xaoEmatchAppNids(op, pargs, parglen, alTail(nids), env, eg, acc)
		}
	}
}

// E-match a compiled pattern node against an e-class, returning all consistent variable bindings.
func xaoEmatchPat(pat any, cid int64, env XaoSymIntMap, eg []any) []XaoSymIntMap {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		return xaoEmatchPvar(alTail(pat), cid, env)
	} else if alEq(tag, alSym("plit")) {
		return xaoEmatchPlit(alTail(pat), cid, env, eg)
	} else if alEq(tag, alSym("papp")) {
		op := alHead(alTail(pat))
		pargs := alHead(alTail(alTail(pat)))
		nids := alMapGetOr(xaoEgClasses(eg), cid, nil)
		if (nids == nil) {
			return nil
		} else {
			return xaoEmatchAppNids(op, pargs, xaoProperListLen(pargs), nids, env, eg, nil)
		}
	} else {
		return nil
	}
}

// Look up existing canonical e-class IDs for every argument of a candidate RHS pattern.
func xaoRhsResolveArgs(pats []any, env XaoSymIntMap, eg []any, acc XaoIntList) struct{ Head bool; Tail XaoIntList } {
	if (pats == nil) {
		return alCons(true, reverse(acc))
	} else {
		rc := xaoRhsResolve(alHead(pats), env, eg)
		if (rc == nil) {
			return alCons(nil, nil)
		} else {
			return xaoRhsResolveArgs(alTail(pats), env, eg, alCons(rc, acc))
		}
	}
}

// Check whether a matched rewrite's RHS already exists in the e-graph so redundant matches are skipped.
func xaoRhsResolve(repl any, env XaoSymIntMap, eg []any) any {
	tag := alHead(repl)
	if alEq(tag, alSym("pvar")) {
		c := alMapGetOr(env, alTail(repl), -1)
		if (c < 0) {
			return nil
		} else {
			return xaoFind(c, xaoEgUf(eg))
		}
	} else if alEq(tag, alSym("plit")) {
		hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), alTail(repl)), -1)
		if (hit < 0) {
			return nil
		} else {
			return xaoFind(hit, xaoEgUf(eg))
		}
	} else if alEq(tag, alSym("papp")) {
		ra := xaoRhsResolveArgs(nth(2, repl), env, eg, nil)
		if (alHead(ra) == nil) {
			return nil
		} else {
			hit := alMapGetOr(xaoEgHcons(eg), []any{alSym("app"), nth(1, repl), alTail(ra)}, -1)
			if (hit < 0) {
				return nil
			} else {
				return xaoFind(hit, xaoEgUf(eg))
			}
		}
	} else {
		return nil
	}
}

// Match record: (vec cid env pat repl rname dir is-bidi pure-vars int-reqs)
func xaoQueueEnvs(envs any, cid any, pat any, repl any, rname any, dir any, isBidi any, pureVars any, reqs any, eg any, acc any) any {
	if (envs == nil) {
		return acc
	} else {
		env := alHead(envs)
		rcid := xaoRhsResolve(repl, env, eg)
		if ((!(rcid == nil)) && (rcid == cid)) {
			return xaoQueueEnvs(alTail(envs), cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, acc)
		} else {
			m := []any{cid, env, pat, repl, rname, dir, isBidi, pureVars, reqs}
			return xaoQueueEnvs(
				alTail(envs),
				cid,
				pat,
				repl,
				rname,
				dir,
				isBidi,
				pureVars,
				reqs,
				eg,
				alCons(m, acc),
			)
		}
	}
}

// Run e-matching from every op-indexed root e-node matching a law's top-level operator.
func xaoEmatchRootNids(nids any, pargs any, parglen any, pat any, repl any, rname any, dir any, isBidi any, pureVars any, reqs any, emptyEnv any, eg any, acc any) any {
	if (nids == nil) {
		return acc
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(alGet(xaoEgRaw(eg), nid))
		args := alHead(alTail(alTail(enode)))
		if alTruthy(xaoListLenEqFast(args, parglen)) {
			cid := xaoFind(nid, xaoEgUf(eg))
			envs := xaoEmatchArgs(pargs, args, []any{emptyEnv}, eg)
			nacc := xaoQueueEnvs(envs, cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, acc)
			return xaoEmatchRootNids(
				alTail(nids),
				pargs,
				parglen,
				pat,
				repl,
				rname,
				dir,
				isBidi,
				pureVars,
				reqs,
				emptyEnv,
				eg,
				nacc,
			)
		} else {
			return xaoEmatchRootNids(
				alTail(nids),
				pargs,
				parglen,
				pat,
				repl,
				rname,
				dir,
				isBidi,
				pureVars,
				reqs,
				emptyEnv,
				eg,
				acc,
			)
		}
	}
}

// Collect non-redundant matches, skipping unavailable heads or literals before scanning e-classes.
func xaoEmatchRuleDir(dr []any, emptyEnv XaoSymIntMap, eg []any, shadow XaoShadowSet) [][]any {
	pat := alAt(dr, 2)
	tag := alHead(pat)
	hc := xaoEgHcons(eg)
	repl := alAt(dr, 3)
	if alEq(tag, alSym("papp")) {
		nids := alGet(xaoEgOpnids(eg), alHead(alTail(pat)))
		if ((nids == nil) ||
			(!(alTruthy(xaoAllMatchLiteralsP(alAt(dr, 10), hc)))) ||
			(!(alTruthy(xaoMatchHeadsPresentP(alAt(dr, 11), xaoEgOpnids(eg))))) ||
			alTruthy(xaoPatUsesShadowP(pat, shadow)) ||
			alTruthy(xaoPatUsesShadowP(repl, shadow))) {
			return nil
		} else {
			return xaoEmatchRootNids(
				nids,
				alHead(alTail(alTail(pat))),
				alAt(dr, 9),
				pat,
				repl,
				alAt(dr, 4),
				alAt(dr, 5),
				alAt(dr, 6),
				alAt(dr, 7),
				alAt(dr, 8),
				emptyEnv,
				eg,
				nil,
			)
		}
	} else if alEq(tag, alSym("plit")) {
		hit := alGet(hc, alCons(alSym("leaf"), alTail(pat)))
		if ((hit == nil) ||
			alTruthy(xaoPatUsesShadowP(pat, shadow)) ||
			alTruthy(xaoPatUsesShadowP(repl, shadow))) {
			return nil
		} else {
			cid := xaoFind(hit, xaoEgUf(eg))
			return xaoQueueEnvs(
				[]any{emptyEnv},
				cid,
				pat,
				repl,
				alAt(dr, 4),
				alAt(dr, 5),
				alAt(dr, 6),
				alAt(dr, 7),
				alAt(dr, 8),
				eg,
				nil,
			)
		}
	} else {
		return nil
	}
}

// Detect symmetric binary commutativity laws (op x y) <-> (op y x) to avoid redundant backward matching.
func xaoCommSwapP(lhs any, rhs any) bool {
	if (!(alEq(alHead(lhs), alSym("papp")) &&
		alEq(alHead(rhs), alSym("papp")) &&
		alEq(nth(1, lhs), nth(1, rhs)))) {
		return nil
	} else {
		la := nth(2, lhs)
		ra := nth(2, rhs)
		return alAnd(
			xaoListLenEqFast(la, 2),
			func() any {
				return alAnd(
					xaoListLenEqFast(ra, 2),
					func() any {
						return (alEq(alHead(nth(0, la)), alSym("pvar")) &&
							alEq(alHead(nth(1, la)), alSym("pvar")) &&
							alEqual(nth(0, la), nth(1, ra)) &&
							alEqual(nth(1, la), nth(0, ra)))
					},
				)
			},
		)
	}
}

// Pre-indexed law bundle (vec 'law-idx op-rules lit-rules rel-ops law-map empty-map):
// eliminates O(|laws|) scans per saturation iteration while preserving exact rule order.
func xaoRuleTier(isBidi bool, lsz int64, rsz int64) int64 {
	if (!alTruthy(isBidi)) {
		return 1
	} else if (rsz <= lsz) {
		return 2
	} else {
		return 3
	}
}

// Record cheap atomic literal keys that must exist before an application pattern can match.
// Leave compound literals to the matcher so a precheck cannot force a deep structural lookup.
func xaoDirLiteralKeys(pats []any, acc []any) []any {
	if (pats == nil) {
		return acc
	} else {
		p := alHead(pats)
		__xar_case_k := alHead(p)
		switch __xar_case_k {
		case alSym("plit"):
			v := alTail(p)
			return xaoDirLiteralKeys(
				alTail(pats),
				func() any { if (symbolp(v) || numberp(v) || (v == nil) || alEq(v, true)) { return alCons(alCons(alSym("leaf"), v), acc) }; return acc }(),
			)
		case alSym("papp"):
			return xaoDirLiteralKeys(alTail(pats), xaoDirLiteralKeys(alHead(alTail(alTail(p))), acc))
		default:
			return xaoDirLiteralKeys(alTail(pats), acc)
		}
	}
}

// A missing literal prevents all matches; present literals still need the normal class and shadow checks.
func xaoAllMatchLiteralsP(keys []any, hc XaoHconsMap) bool {
	return alOr(
		(keys == nil),
		func() any {
			return alAnd(alHas(hc, alHead(keys)), func() any { return xaoAllMatchLiteralsP(alTail(keys), hc) })
		},
	)
}

// Record operators required by nested application patterns, not heads from the replacement.
// local
func xaoDirMatchHeads(pats []any, acc XaoSymList) XaoSymList {
	if (pats == nil) {
		return acc
	} else {
		p := alHead(pats)
		if alEq(alHead(p), alSym("papp")) {
			return xaoDirMatchHeads(
				alTail(pats),
				xaoDirMatchHeads(alHead(alTail(alTail(p))), alCons(alHead(alTail(p)), acc)),
			)
		} else {
			return xaoDirMatchHeads(alTail(pats), acc)
		}
	}
}

// A nested application cannot match unless its head occurs in some canonical e-node.
// local
func xaoMatchHeadsPresentP(heads XaoSymList, opnids XaoOpnidsMap) bool {
	return alOr(
		(heads == nil),
		func() any {
			return alAnd(
				alHas(opnids, alHead(heads)),
				func() any {
					return xaoMatchHeadsPresentP(alTail(heads), opnids)
				},
			)
		},
	)
}

// Pack one directed rewrite rule with its precomputed arity, literal keys and nested heads.
func xaoMakeDirRule(ridx int64, tier int64, pat any, repl any, rname AlSym, dir AlSym, isBidi bool, pureVars XaoSymList, reqs XaoReqList) []any {
	pargs := func() any { if alEq(alHead(pat), alSym("papp")) { return alHead(alTail(alTail(pat))) }; return nil }()
	return []any{
		ridx,
		tier,
		pat,
		repl,
		rname,
		dir,
		isBidi,
		pureVars,
		reqs,
		xaoProperListLen(pargs),
		xaoDirLiteralKeys(pargs, nil),
		xaoDirMatchHeads(pargs, nil),
	}
}

// Insert a directed rule into the operator-keyed map (for `'papp` patterns) or literal-rule list (for `'plit` patterns) and mark its head op relevant.
func xaoIndexAddDr(dr []any, opRules XaoOpRulesMap, litRules [][]any, relOps XaoSymSet) (XaoOpRulesMap, [][]any, XaoSymSet) {
	pat := alAt(dr, 2)
	tag := alHead(pat)
	if alEq(tag, alSym("papp")) {
		op := nth(1, pat)
		old := alMapGetOr(opRules, op, nil)
		return alPut(opRules, op, alCons(dr, old)), litRules, alPut(relOps, op, true)
	} else if alEq(tag, alSym("plit")) {
		return opRules, alCons(dr, litRules), relOps
	} else {
		return opRules, litRules, relOps
	}
}

// Reverse every bucket list in `src` into `dst` so indexed rules stay in original declaration order.
// !unique: dst: (!map k (list v)), -> (!map k (list v))
func xaoReverseMapLists[K any, V any](ks []K, src map[K][]V, dst map[K][]V) map[K][]V {
	if (ks == nil) {
		return dst
	} else {
		key := alHead(ks)
		return xaoReverseMapLists(alTail(ks), src, alPut(dst, key, reverse(alMapGetOr(src, key, nil))))
	}
}

// Seed the relevant-operator map with the constant-foldable fixnum ops (`fx+`, `fx-`, `fx*`) so pure fixnum
// arithmetic always enters the e-graph.
func xaoAddCfOps(m XaoSymSet) XaoSymSet {
	return alPut(alPut(alPut(m, alSym("fx+"), true), alSym("fx-"), true), alSym("fx*"), true)
}

// Compile parsed laws into forward and (for non-swap bidirectional laws) backward directed rules indexed by head operator and law name.
func xaoBuildLawIndexLoop(laws [][]any, ridx int64, opRules XaoOpRulesMap, litRules [][]any, relOps XaoSymSet, lawMap XaoUniqLawMap) []any {
	if (laws == nil) {
		revOp := xaoReverseMapLists(mapKeys(opRules), opRules, map[any]any{})
		return []any{alSym("law-idx"), revOp, reverse(litRules), xaoAddCfOps(relOps), lawMap, map[any]any{}}
	} else {
		law := alHead(laws)
		rname := xaoLawName(law)
		isBidi := xaoLawBidi(law)
		lhs := xaoLawLhs(law)
		rhs := xaoLawRhs(law)
		lsz := xaoLawLhsSz(law)
		rsz := xaoLawRhsSz(law)
		var lm1 XaoUniqLawMap = alPut(lawMap, rname, law)
		drFwd := xaoMakeDirRule(
			ridx,
			xaoRuleTier(isBidi, lsz, rsz),
			lhs,
			rhs,
			rname,
			alSym("fwd"),
			isBidi,
			xaoLawFwdPure(law),
			xaoLawFwdReqs(law),
		)
		or1, lr1, ro1 := xaoIndexAddDr(drFwd, opRules, litRules, relOps)
		if (alTruthy(isBidi) && (!(alTruthy(xaoCommSwapP(lhs, rhs))))) {
			drBwd := xaoMakeDirRule(
				alWrap((ridx + 1)),
				xaoRuleTier(true, rsz, lsz),
				rhs,
				lhs,
				rname,
				alSym("bwd"),
				true,
				xaoLawBwdPure(law),
				xaoLawBwdReqs(law),
			)
			or2, lr2, ro2 := xaoIndexAddDr(drBwd, or1, lr1, ro1)
			return xaoBuildLawIndexLoop(alTail(laws), alWrap((ridx + 2)), or2, lr2, ro2, lm1)
		} else {
			return xaoBuildLawIndexLoop(alTail(laws), alWrap((ridx + 2)), or1, lr1, ro1, lm1)
		}
	}
}

// Build the `'law-idx` dispatch structure indexing all active laws by head operator, literal patterns, relevant ops, and name.
func xaoBuildLawIndex(laws [][]any) []any {
	return xaoBuildLawIndexLoop(laws, 0, map[any]any{}, nil, map[any]any{}, map[any]any{})
}

// Return `laws` unchanged if already indexed as a `'law-idx` vector, otherwise build the index on demand.
func xaoEnsureLawIndex(laws any) []any {
	if (vecp(laws) && alEq(alAt(laws, 0), alSym("law-idx"))) {
		return laws
	} else {
		return xaoBuildLawIndex(laws)
	}
}

// Merge two rule-index-sorted directed-rule lists while preserving deterministic declaration order across operators.
func xaoMergeTwoDr(a [][]any, b [][]any, acc [][]any) [][]any {
	if (a == nil) {
		return xaoRevAppend(acc, b)
	} else if (b == nil) {
		return xaoRevAppend(acc, a)
	} else if (alAt(alHead(a), 0) < alAt(alHead(b), 0)) {
		return xaoMergeTwoDr(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaoMergeTwoDr(a, alTail(b), alCons(alHead(b), acc))
	}
}

// K-way fold that merges active per-operator directed-rule lists into one index-ordered stream.
func xaoMergeDrLists(lists [][][]any, acc [][]any) [][]any {
	if (lists == nil) {
		return acc
	} else {
		return xaoMergeDrLists(alTail(lists), xaoMergeTwoDr(acc, alHead(lists), nil))
	}
}

// Gather directed-rule buckets for unshadowed operators actually present in the current e-graph.
func xaoCollectActiveDrLists(ops XaoSymList, opRules XaoOpRulesMap, shadow XaoShadowSet, acc [][][]any) [][][]any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		if alHas(shadow, op) {
			return xaoCollectActiveDrLists(alTail(ops), opRules, shadow, acc)
		} else {
			rs := alMapGetOr(opRules, op, nil)
			if (rs == nil) {
				return xaoCollectActiveDrLists(alTail(ops), opRules, shadow, acc)
			} else {
				return xaoCollectActiveDrLists(alTail(ops), opRules, shadow, alCons(rs, acc))
			}
		}
	}
}

// Run e-matching over the active directed rules and bucket hits into shrinking (tier 1), neutral (tier 2), and expanding (tier 3) priority queues.
func xaoMatchActiveDrs(drs any, emptyEnv any, eg any, shadow any, t1 any, t2 any, t3 any) any {
	if (drs == nil) {
		if ((t1 == nil) && (t2 == nil) && (t3 == nil)) {
			return nil
		} else {
			return xaoRevAppend(t1, xaoRevAppend(t2, reverse(t3)))
		}
	} else {
		dr := alHead(drs)
		tier := alAt(dr, 1)
		hits := xaoEmatchRuleDir(dr, emptyEnv, eg, shadow)
		if (hits == nil) {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, t1, t2, t3)
		} else if (tier == 1) {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, xaoRevAppend(hits, t1), t2, t3)
		} else if (tier == 2) {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, t1, xaoRevAppend(hits, t2), t3)
		} else {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, t1, t2, xaoRevAppend(hits, t3))
		}
	}
}

// Collect all tiered e-graph rewrite matches for the current iteration using only literal rules and unshadowed operators present in `eg`.
func xaoCollectMatchesIndexed(lawIdx any, eg any, shadow any) any {
	opRules := alAt(lawIdx, 1)
	litRules := alAt(lawIdx, 2)
	emptyEnv := alAt(lawIdx, 5)
	rlists0 := func() any { if (litRules == nil) { return nil }; return []any{litRules} }()
	rlists := xaoCollectActiveDrLists(mapKeys(xaoEgOpnids(eg)), opRules, shadow, rlists0)
	if (rlists == nil) {
		return nil
	} else if (alTail(rlists) == nil) {
		return xaoMatchActiveDrs(alHead(rlists), emptyEnv, eg, shadow, nil, nil, nil)
	} else {
		merged := xaoMergeDrLists(alTail(rlists), alHead(rlists))
		return xaoMatchActiveDrs(merged, emptyEnv, eg, shadow, nil, nil, nil)
	}
}

// Concretize matched env vars -> smallest AST-size nid in each e-class
func xaoNdSizeEval(nd any) any {
	sz := xaoNdSize(nd)
	if (sz >= 0) {
		return sz
	} else {
		return xaoAstSize(xaoNdExpr(nd))
	}
}

// Select the smallest AST-size concrete node ID in an e-class (breaking ties by lower ID).
func xaoScanMinNid(nids XaoIntList, bnid int64, bsz int64, rawtbl XaoRawTable) int64 {
	if (nids == nil) {
		return bnid
	} else {
		n := alHead(nids)
		sz := xaoNdSizeEval(alGet(rawtbl, n))
		if ((sz < bsz) || ((sz == bsz) && (n < bnid))) {
			return xaoScanMinNid(alTail(nids), n, sz, rawtbl)
		} else {
			return xaoScanMinNid(alTail(nids), bnid, bsz, rawtbl)
		}
	}
}

// Pick the minimal-AST concrete representative node ID from an e-class for proof-safe instantiation.
func xaoPickMinNid(cid int64, eg []any) int64 {
	rcid := xaoFind(cid, xaoEgUf(eg))
	nids := alMapGetOr(xaoEgClasses(eg), rcid, nil)
	if (nids == nil) {
		return rcid
	} else if (alTail(nids) == nil) {
		return alHead(nids)
	} else {
		rawtbl := xaoEgRaw(eg)
		n0 := alHead(nids)
		return xaoScanMinNid(alTail(nids), n0, xaoNdSizeEval(alGet(rawtbl, n0)), rawtbl)
	}
}

// Map every matched pattern variable from its e-class ID to a minimal concrete node ID.
func xaoConcretizeEnvLoop(keys XaoSymList, env XaoSymIntMap, eg []any, acc XaoUniqSymIntMap) XaoUniqSymIntMap {
	if (keys == nil) {
		return acc
	} else {
		v := alHead(keys)
		cid := alGet(env, v)
		nid := xaoPickMinNid(cid, eg)
		return xaoConcretizeEnvLoop(alTail(keys), env, eg, alPut(acc, v, nid))
	}
}

// Verify cached purity of all concretized pattern variables required pure by a rewrite rule under `tctx`.
func xaoCheckCenvPureCtx(pvars XaoSymList, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, impureFns any, tctx any) bool {
	if (pvars == nil) {
		return true
	} else {
		v := alHead(pvars)
		nid := alMapGetOr(cenv, v, -1)
		if (nid < 0) {
			return nil
		} else {
			nd := alGet(rawtbl, nid)
			p := xaoNdPure(nd)
			if alEq(p, true) {
				return xaoCheckCenvPureCtx(alTail(pvars), cenv, rawtbl, shadow, impureFns, tctx)
			} else if ((p == nil) && (tctx == nil)) {
				return nil
			} else if alTruthy(xaoPureExprShCtxP(xaoNdExpr(nd), shadow, impureFns, tctx)) {
				return xaoCheckCenvPureCtx(alTail(pvars), cenv, rawtbl, shadow, impureFns, tctx)
			} else {
				return nil
			}
		}
	}
}

// Verify cached purity of all concretized pattern variables required pure by a rewrite rule.
func xaoCheckCenvPure(pvars XaoSymList, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, impureFns any) bool {
	return xaoCheckCenvPureCtx(pvars, cenv, rawtbl, shadow, impureFns, nil)
}

// Verify type and totality guards on the concrete expressions chosen for a matched rewrite under `tctx`.
func xaoCheckCenvReqsCtx(reqs XaoReqList, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, intVars XaoSymAnyMap, tctx any) bool {
	if (reqs == nil) {
		return true
	} else {
		rq := alHead(reqs)
		v := alHead(rq)
		kind := alTail(rq)
		nid := alMapGetOr(cenv, v, -1)
		if (nid < 0) {
			return nil
		} else {
			nd := alGet(rawtbl, nid)
			if (nd == nil) {
				return nil
			} else if alTruthy(xaoExprSatisfiesReqCtxP(xaoNdExpr(nd), kind, shadow, intVars, tctx)) {
				return xaoCheckCenvReqsCtx(alTail(reqs), cenv, rawtbl, shadow, intVars, tctx)
			} else {
				return nil
			}
		}
	}
}

// Verify type and totality guards on the concrete expressions chosen for a matched rewrite.
func xaoCheckCenvReqs(reqs XaoReqList, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, intVars XaoSymAnyMap) bool {
	return xaoCheckCenvReqsCtx(reqs, cenv, rawtbl, shadow, intVars, nil)
}

// Concrete expression of every bound law variable of a concretized e-match.
func xaoCenvExprs(ks any, cenv XaoSymIntMap, rawtbl XaoRawTable, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		nd := alGet(rawtbl, alGet(cenv, alHead(ks)))
		return xaoCenvExprs(
			alTail(ks),
			cenv,
			rawtbl,
			func() any { if (nd == nil) { return acc }; return alPut(acc, alHead(ks), xaoNdExpr(nd)) }(),
		)
	}
}

// Return true if any concretized e-match variable maps to a potentially non-i64 expression under `shadow`, `int-vars`, and `tctx`.
func xaoCenvHasNonIntCtxP(ks any, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, intVars XaoSymAnyMap, tctx any) bool {
	if (ks == nil) {
		return nil
	} else {
		nd := alGet(rawtbl, alGet(cenv, alHead(ks)))
		if ((!(nd == nil)) && alTruthy(xaoExprMayBeNonIntCtxP(xaoNdExpr(nd), shadow, intVars, tctx))) {
			return true
		} else {
			return xaoCenvHasNonIntCtxP(alTail(ks), cenv, rawtbl, shadow, intVars, tctx)
		}
	}
}

// Return true if any concretized e-match variable maps to a potentially non-i64 expression under `shadow` and `int-vars`.
func xaoCenvHasNonIntP(ks any, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, intVars XaoSymAnyMap) bool {
	return xaoCenvHasNonIntCtxP(ks, cenv, rawtbl, shadow, intVars, nil)
}

// E-graph form of xao-law-type-ok-k-ctx-p on the match's concrete expressions under `tctx`.
func xaoMatchTypeOkCtxP(rname any, repl any, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, intVars XaoSymAnyMap, k any, tctx any) bool {
	if (alTruthy(xaoI64LawP(rname)) &&
		alTruthy(xaoCenvHasNonIntCtxP(mapKeys(cenv), cenv, rawtbl, shadow, intVars, tctx))) {
		return nil
	} else if (alTruthy(xaoTypeNarrowingLawP(rname)) && (k == nil)) {
		return nil
	} else if (alTruthy(xaoTypeNarrowingLawP(rname)) ||
		alEq(rname, alSym("if-true")) ||
		alEq(rname, alSym("if-false"))) {
		xenv := xaoCenvExprs(mapKeys(cenv), cenv, rawtbl, map[any]any{})
		res := xaoSubstSexp(repl, xenv)
		return alAnd(
			alHead(res),
			func() any {
				return xaoLawTypeOkKCtxP(rname, xenv, alTail(res), shadow, intVars, k, tctx)
			},
		)
	} else {
		return true
	}
}

// E-graph form of xao-law-type-ok-k-p without extra effect/alias context.
func xaoMatchTypeOkP(rname any, repl any, cenv XaoSymIntMap, rawtbl XaoRawTable, shadow XaoShadowSet, intVars XaoSymAnyMap, k any) bool {
	return xaoMatchTypeOkCtxP(rname, repl, cenv, rawtbl, shadow, intVars, k, nil)
}

// Recursively intern substituted argument patterns into the e-graph.
func xaoInternSubstList(pats []any, cenv XaoSymIntMap, eg []any, impureFns any, shadow XaoShadowSet, acc XaoIntList) (XaoIntList, []any) {
	if (pats == nil) {
		return reverse(acc), eg
	} else {
		cid, eg1 := xaoInternSubst(alHead(pats), cenv, eg, impureFns, shadow)
		return xaoInternSubstList(alTail(pats), cenv, eg1, impureFns, shadow, alCons(cid, acc))
	}
}

// Instantiate and intern a compiled pattern under a concrete node-ID substitution.
func xaoInternSubst(pat any, cenv XaoSymIntMap, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		return alGet(cenv, alTail(pat)), eg
	} else if alEq(tag, alSym("plit")) {
		return xaoInternRaw(alCons(alSym("leaf"), alTail(pat)), eg, impureFns, shadow)
	} else if alEq(tag, alSym("papp")) {
		cids, eg1 := xaoInternSubstList(nth(2, pat), cenv, eg, impureFns, shadow, nil)
		return xaoInternRaw([]any{alSym("app"), nth(1, pat), cids}, eg1, impureFns, shadow)
	} else {
		return 0, eg
	}
}

// Tag a node's canonical hash-cons entry as reduced so extraction prefers the simplified result on cost ties.
func xaoMarkReduced(nid int64, eg []any) []any {
	nd := alGet(xaoEgRaw(eg), nid)
	cn := xaoCanonEnode(xaoNdEnode(nd), xaoEgUf(eg))
	target := alMapGetOr(xaoEgHcons(eg), cn, nid)
	return []any{
		xaoEgNext(eg),
		xaoEgUf(eg),
		xaoEgRaw(eg),
		xaoEgHcons(eg),
		xaoEgClasses(eg),
		xaoEgPedges(eg),
		alPut(xaoEgReduced(eg), target, true),
		xaoEgOpnids(eg),
	}
}

// Guard-check, concretize, intern, and union one e-match under the node cap and effect/alias context `tctx`.
func xaoApplyOneMatchCtx(m any, nodeCap any, eg any, impureFns any, shadow any, intVars any, rctx any, tctx any) (any, any) {
	hardcap := alWrap((nodeCap * 4))
	if ((nodeCap <= 0) || (xaoEgNext(eg) >= hardcap)) {
		return nil, eg
	} else {
		cid := xaoFind(alAt(m, 0), xaoEgUf(eg))
		env := alAt(m, 1)
		pat := alAt(m, 2)
		repl := alAt(m, 3)
		rname := alAt(m, 4)
		dir := alAt(m, 5)
		isBidi := alAt(m, 6)
		pvars := alAt(m, 7)
		reqs := alAt(m, 8)
		rcid := xaoRhsResolve(repl, env, eg)
		if ((!(rcid == nil)) && (rcid == cid)) {
			return nil, eg
		} else if ((rcid == nil) && (alLen(xaoEgHcons(eg)) >= nodeCap)) {
			return nil, eg
		} else {
			cenv := xaoConcretizeEnvLoop(mapKeys(env), env, eg, map[any]any{})
			if (!(alTruthy(xaoCheckCenvPureCtx(pvars, cenv, xaoEgRaw(eg), shadow, impureFns, tctx)) &&
				alTruthy(xaoCheckCenvReqsCtx(reqs, cenv, xaoEgRaw(eg), shadow, intVars, tctx)) &&
				alTruthy(xaoMatchTypeOkCtxP(
					rname,
					repl,
					cenv,
					xaoEgRaw(eg),
					shadow,
					intVars,
					func() any { if ((!(rctx == nil)) && (cid == xaoFind(alHead(rctx), xaoEgUf(eg)))) { return alTail(rctx) }; return nil }(),
					tctx,
				)))) {
				return nil, eg
			} else {
				nidl, eg1 := xaoInternSubst(pat, cenv, eg, impureFns, shadow)
				nidr, eg2 := xaoInternSubst(repl, cenv, eg1, impureFns, shadow)
				eg3 := func() any { if alTruthy(isBidi) { return eg2 }; return xaoMarkReduced(nidl, eg2) }()
				rl := xaoFind(nidl, xaoEgUf(eg3))
				rr := xaoFind(nidr, xaoEgUf(eg3))
				if (rl == rr) {
					return nil, eg3
				} else {
					edge := []any{nidl, nidr, alSym("rule"), rname, dir}
					return true, xaoUnionRoots(rl, rr, edge, eg3)
				}
			}
		}
	}
}

// Guard-check, concretize, intern, and union one e-match without extra effect/alias context.
func xaoApplyOneMatch(m any, nodeCap any, eg any, impureFns any, shadow any, intVars any, rctx any) any {
	return xaoApplyOneMatchCtx(m, nodeCap, eg, impureFns, shadow, intVars, rctx, nil)
}

// Apply a batch of tiered e-matches to the e-graph under `tctx` and report whether any union occurred.
func xaoApplyMatchesLoopCtx(matches any, nodeCap any, eg any, impureFns any, shadow any, intVars any, rctx any, tctx any, chg any) (any, any) {
	if (matches == nil) {
		return chg, eg
	} else {
		schg, eg1 := xaoApplyOneMatchCtx(alHead(matches), nodeCap, eg, impureFns, shadow, intVars, rctx, tctx)
		return xaoApplyMatchesLoopCtx(
			alTail(matches),
			nodeCap,
			eg1,
			impureFns,
			shadow,
			intVars,
			rctx,
			tctx,
			alOr(chg, func() any { return schg }),
		)
	}
}

// Apply a batch of tiered e-matches to the e-graph and report whether any union occurred.
func xaoApplyMatchesLoop(matches any, nodeCap any, eg any, impureFns any, shadow any, intVars any, rctx any, chg any) any {
	return xaoApplyMatchesLoopCtx(matches, nodeCap, eg, impureFns, shadow, intVars, rctx, nil, chg)
}

// Safe constant folding pass inside e-graph saturation
// Find an exact integer literal leaf node inside an e-class for constant folding.
func xaoFindNumNid(nids XaoIntList, rawtbl XaoRawTable) any {
	if (nids == nil) {
		return nil
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(alGet(rawtbl, nid))
		if (alEq(alHead(enode), alSym("leaf")) && alTruthy(xaoIntLitP(alTail(enode)))) {
			return nid
		} else {
			return xaoFindNumNid(alTail(nids), rawtbl)
		}
	}
}

// Constant-fold a binary arithmetic e-node when both child classes contain exact integer literals.
func xaoTryFoldNid(op AlSym, nid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet) (bool, []any) {
	return xaoTryFoldNidG(op, nid, nodeCap, eg, impureFns, shadow, nil)
}

// Constant-fold one e-node; gen selects the generic + - * evaluator (root exception only) over the fixnum one.
func xaoTryFoldNidG(op AlSym, nid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, gen any) (bool, []any) {
	if ((nodeCap <= 0) || alHas(shadow, op) || (xaoEgNext(eg) >= alWrap((nodeCap * 4)))) {
		return nil, eg
	} else {
		enode := xaoNdEnode(alGet(xaoEgRaw(eg), nid))
		args := nth(2, enode)
		if (!(alTruthy(xaoListLenEq(args, 2)))) {
			return nil, eg
		} else {
			uf := xaoEgUf(eg)
			cls := xaoEgClasses(eg)
			rawtbl := xaoEgRaw(eg)
			c1 := xaoFind(nth(0, args), uf)
			c2 := xaoFind(nth(1, args), uf)
			n1 := xaoFindNumNid(alMapGetOr(cls, c1, nil), rawtbl)
			n2 := xaoFindNumNid(alMapGetOr(cls, c2, nil), rawtbl)
			if ((n1 == nil) || (n2 == nil)) {
				return nil, eg
			} else {
				v1 := xaoNdExpr(alGet(rawtbl, n1))
				v2 := xaoNdExpr(alGet(rawtbl, n2))
				ev := func() any { if alTruthy(gen) { return xaoEvalGenericFold(op, v1, v2) }; return xaoEvalConstFold(op, v1, v2) }()
				if (alHead(ev) == nil) {
					return nil, eg
				} else {
					res := alTail(ev)
					rcid := xaoFind(nid, uf)
					hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), res), -1)
					if ((hit >= 0) && (xaoFind(hit, uf) == rcid)) {
						return nil, eg
					} else if ((hit < 0) && (alLen(xaoEgHcons(eg)) >= nodeCap)) {
						return nil, eg
					} else {
						nidl, eg1 := xaoInternRaw([]any{alSym("app"), op, []any{n1, n2}}, eg, impureFns, shadow)
						nidr, eg2 := xaoInternRaw(alCons(alSym("leaf"), res), eg1, impureFns, shadow)
						eg3 := xaoMarkReduced(nidl, eg2)
						rl := xaoFind(nidl, xaoEgUf(eg3))
						rr := xaoFind(nidr, xaoEgUf(eg3))
						if (rl == rr) {
							return nil, eg3
						} else {
							edge := []any{nidl, nidr, alSym("const-fold"), alSym("const-fold"), alSym("fwd")}
							return true, xaoUnionRoots(rl, rr, edge, eg3)
						}
					}
				}
			}
		}
	}
}

// Attempt constant folding across all e-nodes indexed under one arithmetic operator.
func xaoFoldOpNids(op AlSym, nids XaoIntList, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (nids == nil) {
		return chg, eg
	} else {
		schg, eg1 := xaoTryFoldNid(op, alHead(nids), nodeCap, eg, impureFns, shadow)
		return xaoFoldOpNids(
			op,
			alTail(nids),
			nodeCap,
			eg1,
			impureFns,
			shadow,
			alOr(chg, func() any { return schg }),
		)
	}
}

// Run constant folding across all foldable unshadowed arithmetic operators.
func xaoConstFoldOpsLoop(ops XaoSymList, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (ops == nil) {
		return chg, eg
	} else {
		op := alHead(ops)
		nids := func() any { if alHas(shadow, op) { return nil }; return alMapGetOr(xaoEgOpnids(eg), op, nil) }()
		if (nids == nil) {
			return xaoConstFoldOpsLoop(alTail(ops), nodeCap, eg, impureFns, shadow, chg)
		} else {
			schg, eg1 := xaoFoldOpNids(op, nids, nodeCap, eg, impureFns, shadow, nil)
			return xaoConstFoldOpsLoop(
				alTail(ops),
				nodeCap,
				eg1,
				impureFns,
				shadow,
				alOr(chg, func() any { return schg }),
			)
		}
	}
}

// Execute one saturation constant-folding pass over the fixnum ops fx+, fx- and fx* (see xao-const-fold-op-p).
func xaoConstFoldPass(nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet) (bool, []any) {
	return xaoConstFoldOpsLoop(
		[]any{alSym("fx+"), alSym("fx-"), alSym("fx*")},
		nodeCap,
		eg,
		impureFns,
		shadow,
		nil,
	)
}

// Generic + - * folding restricted to the root e-class of a def body root whose declared return class is i64.
func xaoRootFoldPass(rctx any, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet) (bool, []any) {
	if ((rctx == nil) || (!(alEq(alTail(rctx), alSym("i64"))))) {
		return nil, eg
	} else {
		return xaoRootFoldOps(
			[]any{alSym("+"), alSym("-"), alSym("*")},
			alHead(rctx),
			nodeCap,
			eg,
			impureFns,
			shadow,
			nil,
		)
	}
}

// Fold the root-class nodes of each unshadowed generic op in turn.
func xaoRootFoldOps(ops any, rootNid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (ops == nil) {
		return chg, eg
	} else {
		nids := func() any { if alHas(shadow, alHead(ops)) { return nil }; return alMapGetOr(xaoEgOpnids(eg), alHead(ops), nil) }()
		schg, eg1 := xaoRootFoldNids(alHead(ops), nids, rootNid, nodeCap, eg, impureFns, shadow, nil)
		return xaoRootFoldOps(
			alTail(ops),
			rootNid,
			nodeCap,
			eg1,
			impureFns,
			shadow,
			alOr(chg, func() any { return schg }),
		)
	}
}

// Fold only those nodes of one generic op that sit in the root e-class.
func xaoRootFoldNids(op AlSym, nids XaoIntList, rootNid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (nids == nil) {
		return chg, eg
	} else if (xaoFind(alHead(nids), xaoEgUf(eg)) == xaoFind(rootNid, xaoEgUf(eg))) {
		schg, eg1 := xaoTryFoldNidG(op, alHead(nids), nodeCap, eg, impureFns, shadow, true)
		return xaoRootFoldNids(
			op,
			alTail(nids),
			rootNid,
			nodeCap,
			eg1,
			impureFns,
			shadow,
			alOr(chg, func() any { return schg }),
		)
	} else {
		return xaoRootFoldNids(op, alTail(nids), rootNid, nodeCap, eg, impureFns, shadow, chg)
	}
}

// Check if an e-class already contains an unreduced leaf node (minimum possible cost).
func xaoRootConstOptLoop(nids XaoIntList, rawtbl XaoRawTable, red XaoIntSet) bool {
	if (nids == nil) {
		return nil
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(alGet(rawtbl, nid))
		if (alEq(alHead(enode), alSym("leaf")) && (!(alHas(red, nid)))) {
			return true
		} else {
			return xaoRootConstOptLoop(alTail(nids), rawtbl, red)
		}
	}
}

// Short-circuit saturation early once the root e-class contains an irreducible leaf.
func xaoRootOptimalP(rootNid int64, eg []any) bool {
	rcid := xaoFind(rootNid, xaoEgUf(eg))
	nids := alMapGetOr(xaoEgClasses(eg), rcid, nil)
	return xaoRootConstOptLoop(nids, xaoEgRaw(eg), xaoEgReduced(eg))
}

// Drive equality saturation under effect/alias context `tctx` until fixed point, leaf optimality, or cap.
func xaoSatLoopCtx(eg any, rootNid any, lawIdx any, iter any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, rctx any, tctx any) any {
	if ((maxIters <= 0) || (nodeCap <= 0) || (iter >= maxIters)) {
		return alValues(iter, eg)
	} else if alTruthy(xaoRootOptimalP(rootNid, eg)) {
		return alValues(iter, eg)
	} else {
		matches := xaoCollectMatchesIndexed(lawIdx, eg, shadow)
		fchg0, eg0 := xaoConstFoldPass(nodeCap, eg, impureFns, shadow)
		gchg, eg1 := xaoRootFoldPass(rctx, nodeCap, eg0, impureFns, shadow)
		mchg, eg2 := xaoApplyMatchesLoopCtx(matches, nodeCap, eg1, impureFns, shadow, intVars, rctx, tctx, nil)
		if (!(alTruthy(fchg0) || alTruthy(gchg) || alTruthy(mchg))) {
			return alValues(iter, eg2)
		} else {
			eg3 := xaoRebuild(eg2)
			return xaoSatLoopCtx(
				eg3,
				rootNid,
				lawIdx,
				alWrap((iter + 1)),
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				rctx,
				tctx,
			)
		}
	}
}

// Drive equality saturation without extra effect/alias context.
func xaoSatLoop(eg any, rootNid any, lawIdx any, iter any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, rctx any) any {
	return xaoSatLoopCtx(
		eg,
		rootNid,
		lawIdx,
		iter,
		maxIters,
		nodeCap,
		impureFns,
		shadow,
		intVars,
		rctx,
		nil,
	)
}

// Cost model (scaled x10 so directional reduced tie-break +1 never alters real costs):
//   leaf/constants: 10 (1)
//   fxshl/fxshr:    10 (1)
//   cheap ALU ops:  20 (2) (+, -, fx+, fx-, fxand, fxor, fxxor, not, car, cdr)
//   general calls:  30 (3)
//   expensive ops:  40 (4) (fx*, *, /, mod, fx/, fxmod, reverse, append)
func xaoOpCost(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fxshl"):
		return 10
	case alSym("fxshr"):
		return 10
	case alSym("+"):
		return 20
	case alSym("-"):
		return 20
	case alSym("fx+"):
		return 20
	case alSym("fx-"):
		return 20
	case alSym("fxand"):
		return 20
	case alSym("fxor"):
		return 20
	case alSym("fxxor"):
		return 20
	case alSym("not"):
		return 20
	case alSym("car"):
		return 20
	case alSym("cdr"):
		return 20
	case alSym("fx*"):
		return 40
	case alSym("*"):
		return 40
	case alSym("/"):
		return 40
	case alSym("mod"):
		return 40
	case alSym("fx/"):
		return 40
	case alSym("fxmod"):
		return 40
	case alSym("reverse"):
		return 40
	case alSym("append"):
		return 40
	default:
		return 30
	}
}

// Relax in the original class/member order, indexing each class's cost and chosen node in two packed slots.
// !unique: costs: !i64-vec, -> !i64-vec
func xaoCostRelaxAll(allCkeys XaoIntList, ckeys XaoIntList, nids XaoIntList, cid int64, curNid int64, curArgs XaoIntList, curAcc int64, cls XaoClassMap, costs []int64, uf XaoIntMap, rawtbl XaoRawTable, red XaoIntSet, chg bool, lim int64) []int64 {
	if (!(curArgs == nil)) {
		rc := xaoFind(alHead(curArgs), uf)
		cost := alAt(costs, alWrap((rc * 2)))
		sum := alWrap((curAcc + cost))
		if ((cost < 0) || (sum < 0)) {
			return xaoCostRelaxAll(allCkeys, ckeys, nids, cid, 0, nil, -1, cls, costs, uf, rawtbl, red, chg, lim)
		} else {
			return xaoCostRelaxAll(
				allCkeys,
				ckeys,
				nids,
				cid,
				curNid,
				alTail(curArgs),
				sum,
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		}
	} else if (curAcc >= 0) {
		slot := alWrap((cid * 2))
		cur := alAt(costs, slot)
		bestSlot := alWrap((slot + 1))
		if ((cur < 0) || (curAcc < cur) || ((curAcc == cur) && (curNid < alAt(costs, bestSlot)))) {
			var c1 []int64 = alPut(costs, slot, curAcc) // !unique
			return xaoCostRelaxAll(
				allCkeys,
				ckeys,
				nids,
				cid,
				0,
				nil,
				-1,
				cls,
				alPut(c1, bestSlot, curNid),
				uf,
				rawtbl,
				red,
				true,
				lim,
			)
		} else {
			return xaoCostRelaxAll(allCkeys, ckeys, nids, cid, 0, nil, -1, cls, costs, uf, rawtbl, red, chg, lim)
		}
	} else if (!(nids == nil)) {
		nid := alHead(nids)
		enode := xaoNdEnode(alGet(rawtbl, nid))
		pen := func() any { if alHas(red, nid) { return 1 }; return 0 }()
		if alEq(alHead(enode), alSym("leaf")) {
			return xaoCostRelaxAll(
				allCkeys,
				ckeys,
				alTail(nids),
				cid,
				nid,
				nil,
				alWrap((10 + pen)),
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		} else {
			base := alWrap((xaoOpCost(alHead(alTail(enode))) + pen))
			return xaoCostRelaxAll(
				allCkeys,
				ckeys,
				alTail(nids),
				cid,
				nid,
				alHead(alTail(alTail(enode))),
				base,
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		}
	} else if (!(ckeys == nil)) {
		ncid := alHead(ckeys)
		return xaoCostRelaxAll(
			allCkeys,
			alTail(ckeys),
			alGet(cls, ncid),
			ncid,
			0,
			nil,
			-1,
			cls,
			costs,
			uf,
			rawtbl,
			red,
			chg,
			lim,
		)
	} else if ((chg == nil) || (lim <= 1)) {
		return costs
	} else {
		return xaoCostRelaxAll(
			allCkeys,
			allCkeys,
			nil,
			0,
			0,
			nil,
			-1,
			cls,
			costs,
			uf,
			rawtbl,
			red,
			nil,
			alWrap((lim - 1)),
		)
	}
}

// Relax extraction costs for very large graphs without requiring one contiguous vector.
func xaoCostRelaxSparse(allCkeys XaoIntList, ckeys XaoIntList, nids XaoIntList, cid int64, curNid int64, curArgs XaoIntList, curAcc int64, cls XaoClassMap, costs XaoUniqSparseCosts, uf XaoIntMap, rawtbl XaoRawTable, red XaoIntSet, chg bool, lim int64) XaoUniqSparseCosts {
	if (!(curArgs == nil)) {
		rc := xaoFind(alHead(curArgs), uf)
		entry := alGet(costs, rc)
		sum := func() any { if (entry == nil) { return -1 }; return alWrap((curAcc + alHead(entry))) }()
		if (sum < 0) {
			return xaoCostRelaxSparse(
				allCkeys,
				ckeys,
				nids,
				cid,
				0,
				nil,
				-1,
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		} else {
			return xaoCostRelaxSparse(
				allCkeys,
				ckeys,
				nids,
				cid,
				curNid,
				alTail(curArgs),
				sum,
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		}
	} else if (curAcc >= 0) {
		cur := alGet(costs, cid)
		if ((cur == nil) || (curAcc < alHead(cur)) || ((curAcc == alHead(cur)) && (curNid < alTail(cur)))) {
			return xaoCostRelaxSparse(
				allCkeys,
				ckeys,
				nids,
				cid,
				0,
				nil,
				-1,
				cls,
				alPut(costs, cid, alCons(curAcc, curNid)),
				uf,
				rawtbl,
				red,
				true,
				lim,
			)
		} else {
			return xaoCostRelaxSparse(
				allCkeys,
				ckeys,
				nids,
				cid,
				0,
				nil,
				-1,
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		}
	} else if (!(nids == nil)) {
		nid := alHead(nids)
		enode := xaoNdEnode(alGet(rawtbl, nid))
		pen := func() any { if alHas(red, nid) { return 1 }; return 0 }()
		if alEq(alHead(enode), alSym("leaf")) {
			return xaoCostRelaxSparse(
				allCkeys,
				ckeys,
				alTail(nids),
				cid,
				nid,
				nil,
				alWrap((10 + pen)),
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		} else {
			base := alWrap((xaoOpCost(alHead(alTail(enode))) + pen))
			return xaoCostRelaxSparse(
				allCkeys,
				ckeys,
				alTail(nids),
				cid,
				nid,
				alHead(alTail(alTail(enode))),
				base,
				cls,
				costs,
				uf,
				rawtbl,
				red,
				chg,
				lim,
			)
		}
	} else if (!(ckeys == nil)) {
		ncid := alHead(ckeys)
		return xaoCostRelaxSparse(
			allCkeys,
			alTail(ckeys),
			alGet(cls, ncid),
			ncid,
			0,
			nil,
			-1,
			cls,
			costs,
			uf,
			rawtbl,
			red,
			chg,
			lim,
		)
	} else if ((chg == nil) || (lim <= 1)) {
		return costs
	} else {
		return xaoCostRelaxSparse(
			allCkeys,
			allCkeys,
			nil,
			0,
			0,
			nil,
			-1,
			cls,
			costs,
			uf,
			rawtbl,
			red,
			nil,
			alWrap((lim - 1)),
		)
	}
}

// Use two packed slots per node ID for ordinary graphs; keep a sparse fallback for large inputs.
func xaoComputeCosts(eg []any) any {
	cls := xaoEgClasses(eg)
	ckeys := mapKeys(cls)
	lim := alWrap((alLen(cls) + 2))
	n := xaoEgNext(eg)
	uf := xaoEgUf(eg)
	raw := xaoEgRaw(eg)
	red := xaoEgReduced(eg)
	if (n > 65536) {
		return xaoCostRelaxSparse(ckeys, ckeys, nil, 0, 0, nil, -1, cls, map[any]any{}, uf, raw, red, nil, lim)
	} else {
		var costs []int64 = i64VecMake(alWrap((n * 2)), -1) // !unique
		return xaoCostRelaxAll(ckeys, ckeys, nil, 0, 0, nil, -1, cls, costs, uf, raw, red, nil, lim)
	}
}

// Read the chosen node from either representation, or -1 when no candidate resolved.
func xaoCostBestNid(costs any, cid int64) int64 {
	if i64Vecp(costs) {
		slot := alWrap((alWrap((cid * 2)) + 1))
		if (slot < alLen(costs)) {
			return alAt(costs, slot)
		} else {
			return -1
		}
	} else {
		entry := alGet(costs, cid)
		if (entry == nil) {
			return -1
		} else {
			return alTail(entry)
		}
	}
}

// Cycle-safe recursive extraction (interns best concrete node into eg for explanation)
// Recursively extract optimal concrete child node IDs for an extracted operator application.
func xaoExtractArgsLoop(args XaoIntList, costs any, eg []any, vis XaoIntSet, impureFns any, shadow XaoShadowSet, acc XaoIntList) (XaoIntList, []any) {
	if (args == nil) {
		return reverse(acc), eg
	} else {
		bcid, eg1 := xaoExtractBest(alHead(args), costs, eg, vis, impureFns, shadow)
		return xaoExtractArgsLoop(alTail(args), costs, eg1, vis, impureFns, shadow, alCons(bcid, acc))
	}
}

// Extract a cycle-safe minimum-cost concrete node from an e-class and intern it for proof explanation.
func xaoExtractBest(cid int64, costs any, eg []any, vis XaoIntSet, impureFns any, shadow XaoShadowSet) (int64, []any) {
	rcid := xaoFind(cid, xaoEgUf(eg))
	bnid := xaoCostBestNid(costs, rcid)
	if ((bnid < 0) || alHas(vis, rcid)) {
		return xaoPickMinNid(rcid, eg), eg
	} else {
		nd := alGet(xaoEgRaw(eg), bnid)
		if (nd == nil) {
			return xaoPickMinNid(rcid, eg), eg
		} else {
			enode := xaoNdEnode(nd)
			if alEq(alHead(enode), alSym("leaf")) {
				return bnid, eg
			} else {
				vis2 := alPut(vis, rcid, true)
				bcids, eg1 := xaoExtractArgsLoop(nth(2, enode), costs, eg, vis2, impureFns, shadow, nil)
				return xaoInternRaw([]any{alSym("app"), nth(1, enode), bcids}, eg1, impureFns, shadow)
			}
		}
	}
}

// Spanning-forest proof explanation (HAMT adjacency + BFS + general N-ary congruence lifting)
// Invert a rule direction ('fwd <-> 'bwd) when traversing a proof edge in reverse.
func xaoFlipDir(dir AlSym) AlSym {
	if alEq(dir, alSym("fwd")) {
		return alSym("bwd")
	} else {
		return alSym("fwd")
	}
}

// Add a directed edge entry to the proof-graph adjacency map.
func xaoAddAdj(u int64, v int64, fwdP bool, edge []any, adj XaoAdjMap) XaoAdjMap {
	old := alMapGetOr(adj, u, nil)
	return alPut(adj, u, alCons([]any{v, fwdP, edge}, old))
}

// Linear-map variant adding a directed edge entry while constructing the proof-graph adjacency table.
func xaoAddAdjLin(u int64, v int64, fwdP bool, edge []any, adj XaoUniqAdjMap) XaoUniqAdjMap {
	old := alMapGetOr(adj, u, nil)
	return alPut(adj, u, alCons([]any{v, fwdP, edge}, old))
}

// Build an undirected adjacency HAMT from all recorded rule, const-fold, and congruence proof edges.
func xaoBuildAdjLoop(pf [][]any, adj XaoUniqAdjMap) XaoUniqAdjMap {
	if (pf == nil) {
		return adj
	} else {
		edge := alHead(pf)
		u := alAt(edge, 0)
		v := alAt(edge, 1)
		var adj1 XaoUniqAdjMap = xaoAddAdjLin(u, v, true, edge, adj)
		var adj2 XaoUniqAdjMap = xaoAddAdjLin(v, u, nil, edge, adj1)
		return xaoBuildAdjLoop(alTail(pf), adj2)
	}
}

// Reconstruct the shortest proof-edge path from BFS parent pointers.
func xaoTraceBfs(node int64, par XaoBfsParMap, acc []struct{ Head bool; Tail []any }) []struct{ Head bool; Tail []any } {
	hit := alGet(par, node)
	if (hit == nil) {
		return acc
	} else {
		return xaoTraceBfs(alHead(hit), par, alCons(alTail(hit), acc))
	}
}

// Two-stack BFS loop over the e-graph proof adjacency graph to find a shortest rewrite witness path from source to extracted e-node.
func xaoBfsStep(nbrs [][]any, cur int64, qfront XaoIntList, qback XaoIntList, dst int64, adj XaoAdjMap, vis XaoUniqIntSet, par XaoUniqBfsParMap) []struct{ Head bool; Tail []any } {
	if (!(nbrs == nil)) {
		rec := alHead(nbrs)
		nb := alAt(rec, 0)
		if alHas(vis, nb) {
			return xaoBfsStep(alTail(nbrs), cur, qfront, qback, dst, adj, vis, par)
		} else {
			var nvis XaoUniqIntSet = alPut(vis, nb, true)
			steprec := alCons(cur, alCons(alAt(rec, 1), alAt(rec, 2)))
			var npar XaoUniqBfsParMap = alPut(par, nb, steprec)
			if (nb == dst) {
				return xaoTraceBfs(dst, npar, nil)
			} else {
				return xaoBfsStep(alTail(nbrs), cur, qfront, alCons(nb, qback), dst, adj, nvis, npar)
			}
		}
	} else if (!(qfront == nil)) {
		ncur := alHead(qfront)
		return xaoBfsStep(alMapGetOr(adj, ncur, nil), ncur, alTail(qfront), qback, dst, adj, vis, par)
	} else if (!(qback == nil)) {
		nf := reverse(qback)
		return xaoBfsStep(alMapGetOr(adj, alHead(nf), nil), alHead(nf), alTail(nf), nil, dst, adj, vis, par)
	} else {
		return nil
	}
}

// Find a shortest sequence of proof edges connecting two node IDs in the proof forest.
func xaoBfsPath(src int64, dst int64, adj XaoAdjMap) []struct{ Head bool; Tail []any } {
	if (src == dst) {
		return nil
	} else {
		var v0 XaoUniqIntSet = alPut(map[any]any{}, src, true)
		return xaoBfsStep(alMapGetOr(adj, src, nil), src, nil, nil, dst, adj, v0, map[any]any{})
	}
}

// Resolve a list of e-node IDs to their concrete S-expressions for congruence step lifting.
func xaoExprsOfNids(nids any, rawtbl any, acc any) any {
	if (nids == nil) {
		return reverse(acc)
	} else {
		return xaoExprsOfNids(alTail(nids), rawtbl, alCons(xaoNdExpr(alGet(rawtbl, alHead(nids))), acc))
	}
}

// Lift sub-expression rewrite steps into an enclosing N-ary operator application context.
func xaoLiftArgSteps(op any, revPrefix any, suffix any, steps any, acc any) any {
	if (steps == nil) {
		return reverse(acc)
	} else {
		st := alHead(steps)
		sfrom := nth(0, st)
		sto := nth(1, st)
		srule := nth(2, st)
		sdir := nth(3, st)
		nfrom := alCons(op, xaoRevAppend(revPrefix, alCons(sfrom, suffix)))
		nto := alCons(op, xaoRevAppend(revPrefix, alCons(sto, suffix)))
		return xaoLiftArgSteps(
			op,
			revPrefix,
			suffix,
			alTail(steps),
			alCons([]any{nfrom, nto, srule, sdir}, acc),
		)
	}
}

// Lift only changed arguments, carrying a reversed output list so each lifted step is appended once.
func xaoExpandCongArgs(op any, aRem any, bRem any, revPrefix any, adj any, rawtbl any, depth any, revSteps any) any {
	if ((aRem == nil) || (bRem == nil)) {
		return reverse(revSteps)
	} else {
		ai := alHead(aRem)
		bi := alHead(bRem)
		tailA := alTail(aRem)
		tailB := alTail(bRem)
		sub := xaoExplainNodes(ai, bi, adj, rawtbl, alWrap((depth - 1)))
		next := func() any {
			if (sub == nil) {
				return revSteps
			} else {
				return xaoRevAppend(
					xaoLiftArgSteps(op, revPrefix, xaoExprsOfNids(tailA, rawtbl, nil), sub, nil),
					revSteps,
				)
			}
		}()
		bexpr := xaoNdExpr(alGet(rawtbl, bi))
		return xaoExpandCongArgs(op, tailA, tailB, alCons(bexpr, revPrefix), adj, rawtbl, depth, next)
	}
}

// Expand one proof-forest edge into concrete rewrite steps (direct rule/fold or congruence expansion).
func xaoExpandOneEdge(fwdP any, edge any, adj any, rawtbl any, depth any) any {
	kind := alAt(edge, 2)
	u := alAt(edge, 0)
	v := alAt(edge, 1)
	if (alEq(kind, alSym("rule")) || alEq(kind, alSym("const-fold"))) {
		src := func() any { if alTruthy(fwdP) { return u }; return v }()
		dst := func() any { if alTruthy(fwdP) { return v }; return u }()
		rname := alAt(edge, 3)
		dir := func() any { if alTruthy(fwdP) { return alAt(edge, 4) }; return xaoFlipDir(alAt(edge, 4)) }()
		tu := xaoNdExpr(alGet(rawtbl, src))
		tv := xaoNdExpr(alGet(rawtbl, dst))
		if alEqual(tu, tv) {
			return nil
		} else {
			return []any{[]any{tu, tv, rname, dir}}
		}
	} else {
		n1 := func() any { if alTruthy(fwdP) { return u }; return v }()
		n2 := func() any { if alTruthy(fwdP) { return v }; return u }()
		e1 := xaoNdEnode(alGet(rawtbl, n1))
		e2 := xaoNdEnode(alGet(rawtbl, n2))
		if (alEq(alHead(e1), alSym("app")) && alEq(alHead(e2), alSym("app"))) {
			return xaoExpandCongArgs(nth(1, e1), nth(2, e1), nth(2, e2), nil, adj, rawtbl, depth, nil)
		} else {
			return nil
		}
	}
}

// Flatten proof edges in order without re-copying the accumulated prefix on each edge.
func xaoExpandPath(path any, adj any, rawtbl any, depth any, revSteps any) any {
	if (path == nil) {
		return reverse(revSteps)
	} else {
		rec := alHead(path)
		sub := xaoExpandOneEdge(alHead(rec), alTail(rec), adj, rawtbl, depth)
		return xaoExpandPath(alTail(path), adj, rawtbl, depth, xaoRevAppend(sub, revSteps))
	}
}

// Generate an equational rewrite step sequence between two e-node IDs up to a recursion depth cap.
func xaoExplainNodes(u any, v any, adj any, rawtbl any, depth any) any {
	if ((u == v) || (depth <= 0)) {
		return nil
	} else {
		tu := xaoNdExpr(alGet(rawtbl, u))
		tv := xaoNdExpr(alGet(rawtbl, v))
		if alEqual(tu, tv) {
			return nil
		} else {
			path := xaoBfsPath(u, v, adj)
			return xaoExpandPath(path, adj, rawtbl, depth, nil)
		}
	}
}

// Locate a later proof step returning to an already-seen expression so redundant cycles can be cut.
func xaoFindLoopTail(target any, steps any) any {
	if (steps == nil) {
		return nil
	} else if alEqual(nth(1, alHead(steps)), target) {
		return alCons(true, alTail(steps))
	} else {
		return xaoFindLoopTail(target, alTail(steps))
	}
}

// Excise redundant rewrite loops from a generated proof step chain.
func xaoPruneSteps(steps any, acc any) any {
	if (steps == nil) {
		return reverse(acc)
	} else {
		st := alHead(steps)
		loop := xaoFindLoopTail(nth(0, st), steps)
		if (!(loop == nil)) {
			return xaoPruneSteps(alTail(loop), acc)
		} else {
			return xaoPruneSteps(alTail(steps), alCons(st, acc))
		}
	}
}

// Extract a pruned, shortest-path equational proof certificate between original and extracted e-nodes.
func xaoExplain(src any, dst any, eg any) any {
	adj := xaoBuildAdjLoop(xaoEgPedges(eg), map[any]any{})
	rawsteps := xaoExplainNodes(src, dst, adj, xaoEgRaw(eg), 64)
	return xaoPruneSteps(rawsteps, nil)
}

// Drop laws referencing any lexically shadowed symbol before proof verification.
func xaoFilterUnshadowedLawsLoop(laws any, shadow any, acc any) any {
	if (laws == nil) {
		return reverse(acc)
	} else {
		law := alHead(laws)
		if (alTruthy(xaoPatUsesShadowP(xaoLawLhs(law), shadow)) ||
			alTruthy(xaoPatUsesShadowP(xaoLawRhs(law), shadow))) {
			return xaoFilterUnshadowedLawsLoop(alTail(laws), shadow, acc)
		} else {
			return xaoFilterUnshadowedLawsLoop(alTail(laws), shadow, alCons(law, acc))
		}
	}
}

// Filter the law list to only unshadowed laws, short-circuiting when the shadow map is empty.
func xaoFilterUnshadowedLaws(laws any, shadow any) any {
	if ((shadow == nil) || (alLen(shadow) == 0)) {
		return laws
	} else {
		return xaoFilterUnshadowedLawsLoop(laws, shadow, nil)
	}
}

// Iterative pre-scan checking whether an expression calls any unshadowed law-indexed or constant-foldable operator so irrelevant expressions bypass e-graph building.
func xaoExprHasRelevantOpLoop(stk any, relOps any, shadow any) any {
	if (stk == nil) {
		return nil
	} else {
		cur := alHead(stk)
		rem := alTail(stk)
		if ((!pairp(cur)) ||
			(!symbolp(alHead(cur))) ||
			(!alTruthy(xaoProperListP(cur))) ||
			alTruthy(xaoSpecialOpaqueHeadP(alHead(cur))) ||
			alHas(shadow, alHead(cur))) {
			return xaoExprHasRelevantOpLoop(rem, relOps, shadow)
		} else if alHas(relOps, alHead(cur)) {
			return true
		} else {
			return xaoExprHasRelevantOpLoop(xaoRevAppend(alTail(cur), rem), relOps, shadow)
		}
	}
}

// Root-to-lambda operator paths in pre-order (quoted data skipped), one reversed head list per literal lambda.
func xaoLambdaPathsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		it := alHead(stk)
		e := alHead(it)
		path := alTail(it)
		rem := alTail(stk)
		if ((!pairp(e)) || alTruthy(xaoFlFormP(e))) {
			return xaoLambdaPathsLoop(rem, acc)
		} else if (alEq(alHead(e), alSym("quote")) || alEq(alHead(e), alSym("quasiquote"))) {
			return xaoLambdaPathsLoop(rem, acc)
		} else {
			p2 := alCons(func() any { if symbolp(alHead(e)) { return alHead(e) }; return alSym("xao-call") }(), path)
			return xaoLambdaPathsLoop(
				xaoPushPathItems(e, p2, rem),
				func() any { if alEq(alHead(e), alSym("lambda")) { return alCons(path, acc) }; return acc }(),
			)
		}
	}
}

// Push every element of a (possibly dotted) list with the same parent path onto the lambda-path worklist.
func xaoPushPathItems(xs any, path any, stk any) any {
	if pairp(xs) {
		return xaoPushPathItems(alTail(xs), path, alCons(alCons(alHead(xs), path), stk))
	} else if (xs == nil) {
		return stk
	} else {
		return alCons(alCons(xs, path), stk)
	}
}

// A rewrite must not move, duplicate, drop or create a literal `(lambda ...)`: the compiler checks literal lambdas
// statically in call heads, typed bindings and fn-typed arguments (and xa-try exempts them), so that can change compilation.
func xaoLambdaMovedP(expr any, cand any) bool {
	return (!(alEqual(xaoLambdaPathsLoop([]any{alCons(expr, nil)}, nil), xaoLambdaPathsLoop([]any{alCons(cand, nil)}, nil))))
}

// Heads whose slot 0 the compiler reads as a constructor tag: a quoted '__pvec / '__struct_* symbol or an ADT tag
// number there makes the call a pvec, struct or data value statically.
func xaoVecLikeHeadP(h any) bool {
	return (alEq(h, alSym("vec")) ||
		alEq(h, alSym("__xa_raw_f64_struct")) ||
		alEq(h, alSym("__xa_raw_i64_struct")))
}

// Literal that may act as a constructor tag (number, string, float or quoted form); variables and calls never do.
func xaoTagLitP(x any) bool {
	if pairp(x) {
		return alOr(alEq(alHead(x), alSym("quote")), func() any { return xaoFlFormP(x) })
	} else {
		return (!symbolp(x))
	}
}

// Printed keys of the literal slot-0 tags of every vec-like call (quoted data skipped), one per call.
func xaoVecTagsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if ((!pairp(e)) || alTruthy(xaoFlFormP(e))) {
			return xaoVecTagsLoop(rem, acc)
		} else if (alEq(alHead(e), alSym("quote")) || alEq(alHead(e), alSym("quasiquote"))) {
			return xaoVecTagsLoop(rem, acc)
		} else {
			return xaoVecTagsLoop(
				xaoPushVecOrPair(e, rem),
				func() any {
					if (alTruthy(xaoVecLikeHeadP(alHead(e))) &&
						pairp(alTail(e)) &&
						alTruthy(xaoTagLitP(alHead(alTail(e))))) {
						return alCons(formatSexp(alHead(alTail(e))), acc)
					} else {
						return acc
					}
				}(),
			)
		}
	}
}

// Count how many times each key occurs in a list of strings.
func xaoCountKeys(ks any, m map[string]int64) any {
	if (ks == nil) {
		return m
	} else {
		return xaoCountKeys(alTail(ks), alPut(m, alHead(ks), alWrap((alMapGetOr(m, alHead(ks), 0) + 1))))
	}
}

// True when a rewrite puts a literal into the tag slot of more vec-like calls than before (F1: a folded '__pvec,
// '__struct_* or ADT number would retype a plain (vec ...) and can break compilation).
func xaoVecTagCreatedP(expr any, cand any) bool {
	kc := xaoVecTagsLoop([]any{cand}, nil)
	return alAnd(
		(!(kc == nil)),
		func() any {
			return func() any {
				me := xaoCountKeys(xaoVecTagsLoop([]any{expr}, nil), map[any]any{})
				mc := xaoCountKeys(kc, map[any]any{})
				return xaoSomeKeyGrewP(mapKeys(mc), mc, me)
			}()
		},
	)
}

// True when some key has a larger count in `mc` than in `me`.
func xaoSomeKeyGrewP(ks any, mc any, me any) bool {
	if (ks == nil) {
		return nil
	} else if (alGet(mc, alHead(ks)) > alMapGetOr(me, alHead(ks), 0)) {
		return true
	} else {
		return xaoSomeKeyGrewP(alTail(ks), mc, me)
	}
}

// Keep a vec-like call's original slot-0 argument when its separate optimization produced a new literal (F1).
func xaoKeepVecTag(hd any, args any, oargs any) any {
	if (alTruthy(xaoVecLikeHeadP(hd)) &&
		pairp(args) &&
		pairp(oargs) &&
		alTruthy(xaoTagLitP(alHead(oargs))) &&
		(!(alEqual(alHead(oargs), alHead(args))))) {
		return alCons(alHead(args), alTail(oargs))
	} else {
		return oargs
	}
}

// Return the cheapest possible root member directly: only a leaf or zero-argument shift can cost 10.
// The smallest node ID still wins ties, exactly as in extraction. All other candidates need relaxation.
// local
func xaoCost10Member(nids XaoIntList, raw XaoRawTable, red XaoIntSet, best int64) int64 {
	if (nids == nil) {
		return best
	} else {
		nid := alHead(nids)
		if (((best >= 0) && (nid >= best)) || alHas(red, nid)) {
			return xaoCost10Member(alTail(nids), raw, red, best)
		} else {
			enode := xaoNdEnode(alGet(raw, nid))
			return xaoCost10Member(
				alTail(nids),
				raw,
				red,
				func() any {
					if (alEq(alHead(enode), alSym("leaf")) ||
						((alHead(alTail(alTail(enode))) == nil) &&
							(alEq(alHead(alTail(enode)), alSym("fxshl")) || alEq(alHead(alTail(enode)), alSym("fxshr"))))) {
						return nid
					} else {
						return best
					}
				}(),
			)
		}
	}
}

// Resolve the known lower bound without a whole-graph table; otherwise use normal cycle-safe extraction.
// local
func xaoExtractRoot(rootNid int64, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	cid := xaoFind(rootNid, xaoEgUf(eg))
	best := xaoCost10Member(alGet(xaoEgClasses(eg), cid), xaoEgRaw(eg), xaoEgReduced(eg), -1)
	if (best >= 0) {
		return best, eg
	} else {
		return xaoExtractBest(cid, xaoComputeCosts(eg), eg, map[any]any{}, impureFns, shadow)
	}
}

// Run proof-carrying e-graph saturation on a single expression (with opaque subforms already optimized)
// Returns (values opt-expr steps verified-p changed-p)
func xaoEgraphOptimizeSingle(expr any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any) any {
	return xaoEgraphOptimizeSingleK(expr, laws, maxIters, nodeCap, impureFns, shadow, intVars, nil)
}

// E-graph optimization under root class `k` and effect/alias context `tctx`.
func xaoEgraphOptimizeSingleKCtx(expr any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, k any, tctx any) (any, any, any, any) {
	if ((maxIters <= 0) ||
		(nodeCap <= 0) ||
		(!pairp(expr)) ||
		(!symbolp(alHead(expr))) ||
		(!alTruthy(xaoProperListP(expr))) ||
		alTruthy(xaoSpecialOpaqueHeadP(alHead(expr))) ||
		alHas(shadow, alHead(expr))) {
		return expr, nil, true, nil
	} else {
		lawIdx := xaoEnsureLawIndex(laws)
		litRules := alAt(lawIdx, 2)
		relOps := alAt(lawIdx, 3)
		if ((litRules == nil) && (!(alTruthy(xaoExprHasRelevantOpLoop([]any{expr}, relOps, shadow))))) {
			return expr, nil, true, nil
		} else {
			ares := func() any {
				// with-arena
				rootNid, eg1 := xaoAddExpr(expr, xaoEgEmpty(), impureFns, shadow)
				_iters, eg2 := xaoSatLoopCtx(
				eg1,
				rootNid,
				lawIdx,
				0,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				func() any { if (k == nil) { return nil }; return alCons(rootNid, k) }(),
				tctx,
			)
				if (xaoEgPedges(eg2) == nil) {
					return nil
				} else {
					bestNid, eg3 := xaoExtractRoot(rootNid, eg2, impureFns, shadow)
					nd := alGet(xaoEgRaw(eg3), bestNid)
					if (nd == nil) {
						return nil
					} else {
						cand := xaoNdExpr(nd)
						if (alEqual(cand, expr) ||
							alTruthy(xaoLambdaMovedP(expr, cand)) ||
							alTruthy(xaoVecTagCreatedP(expr, cand))) {
							return nil
						} else {
							steps := xaoExplain(rootNid, bestNid, eg3)
							ok := func() any { if (steps == nil) { return alEqual(expr, cand) }; return xaoVerifyChainLoopKCtx(expr, cand, steps, alAt(lawIdx, 4), impureFns, shadow, intVars, k, tctx) }()
							if alTruthy(ok) {
								return []any{cand, steps}
							} else {
								return 0
							}
						}
					}
				}
			}()
			if (ares == nil) {
				return expr, nil, true, nil
			} else if vecp(ares) {
				return alAt(ares, 0), alAt(ares, 1), true, true
			} else {
				return expr, nil, nil, nil
			}
		}
	}
}

// E-graph optimization where k (nil or the declared return class) marks expr as a def body root for the root exception.
func xaoEgraphOptimizeSingleK(expr any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, k any) any {
	return xaoEgraphOptimizeSingleKCtx(expr, laws, maxIters, nodeCap, impureFns, shadow, intVars, k, nil)
}

// Recursive bottom-up optimizer preserving quote, let/let* bindings, lambda params,
// mv-let vars, case keys, setq target, etc., while tracking lexical shadowing, types & proof certs.
// Extract non-nil per-binding proof certificates from a list of let/let* binding cert records.
func xaoBcertsPcerts(bcerts any, acc any) any {
	if (bcerts == nil) {
		return reverse(acc)
	} else {
		bc := alHead(bcerts)
		if ((!(bc == nil)) && (!(alAt(bc, 3) == nil))) {
			return xaoBcertsPcerts(alTail(bcerts), alCons(alAt(bc, 3), acc))
		} else {
			return xaoBcertsPcerts(alTail(bcerts), acc)
		}
	}
}

// Remove any variables mutated by `setq` inside `expr` from the known-integer-variable map (preserving `'non-int` guards).
func xaoDropSetqIv(expr any, hasSetq any, iv any) any {
	if ((hasSetq == nil) || (alLen(iv) == 0)) {
		return iv
	} else {
		return xaoIntvarsDelMutSyms(xaoCollectSetqVars(expr, nil), iv)
	}
}

// Remove variables mutated by `setq` across a list of expressions from the known-integer-variable map (preserving `'non-int` guards).
func xaoDropSetqIvList(exprs any, hasSetq any, iv any) any {
	if ((hasSetq == nil) || (alLen(iv) == 0)) {
		return iv
	} else {
		return xaoIntvarsDelMutSyms(xaoCollectSetqVarsList(exprs, nil), iv)
	}
}

// Optimize a sequence of expressions in order while invalidating type facts after any setq.
func xaoOptExprList(exprs any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, acc any, certs any, allOk any, anyChg any) (any, any, any, any) {
	if (exprs == nil) {
		return reverse(acc), allOk, anyChg, reverse(certs)
	} else {
		oe, steps, ok, chg, pcert := xaoOptimizeExprRec(
	alHead(exprs),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
		iv1 := xaoDropSetqIv(alHead(exprs), hasSetq, intVars)
		return xaoOptExprList(
			alTail(exprs),
			laws,
			maxIters,
			nodeCap,
			impureFns,
			shadow,
			iv1,
			hasSetq,
			epset,
			alCons(oe, acc),
			alCons(pcert, certs),
			alAnd(allOk, func() any { return ok }),
			alOr(anyChg, func() any { return chg }),
		)
	}
}

// Optimize parallel let/par-let binding RHS expressions and collect per-binding proof certs.
func xaoOptBindings(binds any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, acc any, bcerts any, allOk any, anyChg any) (any, any, any, any) {
	if (binds == nil) {
		return reverse(acc), allOk, anyChg, reverse(bcerts)
	} else {
		b := alHead(binds)
		if (pairp(b) && alTruthy(xaoListLenEqFast(b, 2))) {
			ov, steps, ok, chg, pcert := xaoOptimizeExprRec(
	alHead(alTail(b)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
			iv1 := xaoDropSetqIv(alHead(alTail(b)), hasSetq, intVars)
			bc := []any{xaoBindVarSym(b), alHead(alTail(b)), ov, pcert, alHead(b)}
			return xaoOptBindings(
				alTail(binds),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				iv1,
				hasSetq,
				epset,
				alCons([]any{alHead(b), ov}, acc),
				alCons(bc, bcerts),
				alAnd(allOk, func() any { return ok }),
				alOr(anyChg, func() any { return chg }),
			)
		} else {
			return xaoOptBindings(
				alTail(binds),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				hasSetq,
				epset,
				alCons(b, acc),
				alCons(nil, bcerts),
				allOk,
				anyChg,
			)
		}
	}
}

// Optimize sequential let* binding RHSes while incrementally updating lexical shadow and type maps.
func xaoOptLetstarBindings(binds any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, muts any, acc any, bcerts any, allOk any, anyChg any) (any, any, any, any) {
	if (binds == nil) {
		return reverse(acc), shadow, intVars, []any{allOk, anyChg, reverse(bcerts)}
	} else {
		b := alHead(binds)
		if (pairp(b) && alTruthy(xaoListLenEqFast(b, 2))) {
			ov, steps, ok, chg, pcert := xaoOptimizeExprRec(
	alHead(alTail(b)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
			nb := []any{alHead(b), ov}
			vs := xaoBindVarSym(nb)
			sh1 := func() any { if (vs == nil) { return shadow }; return alPut(shadow, vs, true) }()
			iv0 := xaoDropSetqIv(alHead(alTail(b)), hasSetq, intVars)
			iv1 := func() any { if (muts == nil) { return xaoBindUpdateIntvarsCtx(nb, shadow, iv0, epset) }; return xaoIntvarsDelMutSyms(muts, xaoBindUpdateIntvarsCtx(nb, shadow, iv0, epset)) }()
			bc := []any{vs, alHead(alTail(b)), ov, pcert, alHead(b)}
			return xaoOptLetstarBindings(
				alTail(binds),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				sh1,
				iv1,
				hasSetq,
				epset,
				muts,
				alCons(nb, acc),
				alCons(bc, bcerts),
				alAnd(allOk, func() any { return ok }),
				alOr(anyChg, func() any { return chg }),
			)
		} else {
			return xaoOptLetstarBindings(
				alTail(binds),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				hasSetq,
				epset,
				muts,
				alCons(b, acc),
				alCons(nil, bcerts),
				allOk,
				anyChg,
			)
		}
	}
}

// Symbols the compiler reads as a cond catch-all test (t, else, otherwise when not bound): a rewritten test must
// never become one, since an unbound `else` is an error as an expression but a catch-all as a test.
func xaoCondMarkerP(x any) bool {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := stringDowncase(alStr(x))
				return (alEqual(s, "t") || alEqual(s, "else") || alEqual(s, "otherwise"))
			}()
		},
	)
}

// The match/recv-match guard marker (`:when`, compared case-insensitively like the compiler).
func xaoWhenKwP(x any) bool {
	return (symbolp(x) && alEqual(stringDowncase(alStr(x)), ":when"))
}

// Guardless clause body after optimization: a first form rewritten into the `:when` marker would be re-read as a
// guard, so the original first form (never `:when` in a valid guardless clause) is put back.
func xaoGuardlessBodyFix(body any, obody any) any {
	if (pairp(obody) && alTruthy(xaoWhenKwP(alHead(obody))) && (!alTruthy(xaoWhenKwP(alHead(body))))) {
		return alCons(alHead(body), alTail(obody))
	} else {
		return obody
	}
}

// Optimize cond clause tests and bodies while preserving else/t markers and tracking setq mutations.
func xaoOptCondClauses(clauses any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, acc any, certs any, allOk any, anyChg any) (any, any, any, any) {
	if (clauses == nil) {
		return reverse(acc), allOk, anyChg, []any{alSym("opaque"), certs}
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl))) {
			iv1 := xaoDropSetqIvList(cl, hasSetq, intVars)
			if (pairp(alTail(cl)) && (alEq(alHead(cl), alSym("else")) || alEq(alHead(cl), true))) {
				obody, ok, chg, bcerts := xaoOptExprList(
	alTail(cl),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				return xaoOptCondClauses(
					alTail(clauses),
					laws,
					maxIters,
					nodeCap,
					impureFns,
					shadow,
					iv1,
					hasSetq,
					epset,
					alCons(alCons(alHead(cl), obody), acc),
					xaoAppendFast(bcerts, certs),
					alAnd(allOk, func() any { return ok }),
					alOr(anyChg, func() any { return chg }),
				)
			} else {
				ocl0, ok, chg0, ccerts := xaoOptExprList(
	cl,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				ocl := func() any { if ((!(alEqual(alHead(ocl0), alHead(cl)))) && alTruthy(xaoCondMarkerP(alHead(ocl0)))) { return alCons(alHead(cl), alTail(ocl0)) }; return ocl0 }()
				chg := alAnd(chg0, func() any { return (alEq(ocl, ocl0) || (!(alEqual(ocl, cl)))) })
				ccerts1 := func() any { if alEq(ocl, ocl0) { return ccerts }; return alCons(nil, alTail(ccerts)) }()
				return xaoOptCondClauses(
					alTail(clauses),
					laws,
					maxIters,
					nodeCap,
					impureFns,
					shadow,
					iv1,
					hasSetq,
					epset,
					alCons(ocl, acc),
					xaoAppendFast(ccerts1, certs),
					alAnd(allOk, func() any { return ok }),
					alOr(anyChg, func() any { return chg }),
				)
			}
		} else {
			return xaoOptCondClauses(
				alTail(clauses),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				hasSetq,
				epset,
				alCons(cl, acc),
				certs,
				allOk,
				anyChg,
			)
		}
	}
}

// Optimize case branch bodies while keeping literal dispatch keys untouched.
func xaoOptCaseClauses(clauses any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, acc any, certs any, allOk any, anyChg any) (any, any, any, any) {
	if (clauses == nil) {
		return reverse(acc), allOk, anyChg, []any{alSym("opaque"), certs}
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl))) {
			obody, ok, chg, bcerts := xaoOptExprList(
	alTail(cl),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			return xaoOptCaseClauses(
				alTail(clauses),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				hasSetq,
				epset,
				alCons(alCons(alHead(cl), obody), acc),
				xaoAppendFast(bcerts, certs),
				alAnd(allOk, func() any { return ok }),
				alOr(anyChg, func() any { return chg }),
			)
		} else {
			return xaoOptCaseClauses(
				alTail(clauses),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				hasSetq,
				epset,
				alCons(cl, acc),
				certs,
				allOk,
				anyChg,
			)
		}
	}
}

// Optimize match :when guards and bodies with pattern-bound variables shadowed (and marked `'non-int` when scrutinee may be non-int).
func xaoOptMatchClauses(clauses any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, scrutNi bool, acc any, certs any, allOk any, anyChg any) (any, any, any, any) {
	if (clauses == nil) {
		return reverse(acc), allOk, anyChg, []any{alSym("opaque"), certs}
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl)) && pairp(alTail(cl))) {
			pat, hasG, guard, body, wkw := xaoSplitMatchClause(cl)
			pvars := xaoCollectMatchPatVars(pat, nil)
			csh := xaoShadowAddSyms(pvars, shadow)
			civ := func() any { if alTruthy(scrutNi) { return xaoIntvarsMarkNonIntSyms(pvars, intVars) }; return xaoIntvarsDelSyms(pvars, intVars) }()
			if alTruthy(hasG) {
				og, _gs, ok1, chg1, gpc := xaoOptimizeExprRec(guard, laws, maxIters, nodeCap, impureFns, csh, civ, hasSetq, epset)
				civ1 := xaoDropSetqIv(guard, hasSetq, civ)
				obody, ok2, chg2, bcerts := xaoOptExprList(
	body,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	csh,
	civ1,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				return xaoOptMatchClauses(
					alTail(clauses),
					laws,
					maxIters,
					nodeCap,
					impureFns,
					shadow,
					intVars,
					hasSetq,
					epset,
					scrutNi,
					alCons(alCons(pat, alCons(wkw, alCons(og, obody))), acc),
					xaoAppendFast(alCons(gpc, bcerts), certs),
					alAnd(allOk, func() any { return alAnd(ok1, func() any { return ok2 }) }),
					alOr(anyChg, func() any { return alOr(chg1, func() any { return chg2 }) }),
				)
			} else {
				obody0, ok, chg0, bcerts := xaoOptExprList(
	body,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	csh,
	civ,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				obody := xaoGuardlessBodyFix(body, obody0)
				chg := alAnd(chg0, func() any { return (alEq(obody, obody0) || (!(alEqual(obody, body)))) })
				bcerts1 := func() any { if alEq(obody, obody0) { return bcerts }; return alCons(nil, alTail(bcerts)) }()
				return xaoOptMatchClauses(
					alTail(clauses),
					laws,
					maxIters,
					nodeCap,
					impureFns,
					shadow,
					intVars,
					hasSetq,
					epset,
					scrutNi,
					alCons(alCons(pat, obody), acc),
					xaoAppendFast(bcerts1, certs),
					alAnd(allOk, func() any { return ok }),
					alOr(anyChg, func() any { return chg }),
				)
			}
		} else {
			return xaoOptMatchClauses(
				alTail(clauses),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				hasSetq,
				epset,
				scrutNi,
				alCons(cl, acc),
				certs,
				allOk,
				anyChg,
			)
		}
	}
}

// Optimize recv-match timeout expressions, :when guards, and branch bodies while respecting pattern bindings.
func xaoOptRecvClauses(clauses any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, acc any, certs any, allOk any, anyChg any) (any, any, any, any) {
	if (clauses == nil) {
		return reverse(acc), allOk, anyChg, []any{alSym("opaque"), certs}
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaoProperListP(cl))) {
			if (pairp(alHead(cl)) &&
				symbolp(alHead(alHead(cl))) &&
				alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after")) {
				a0 := alHead(cl)
				hasTo := pairp(alTail(a0))
				if alTruthy(hasTo) {
					oto, _ts, ok1, chg1, tpc := xaoOptimizeExprRec(
	alHead(alTail(a0)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
					iv1 := xaoDropSetqIv(alHead(alTail(a0)), hasSetq, intVars)
					obody, ok2, chg2, bcerts := xaoOptExprList(
	alTail(cl),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	iv1,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
					na0 := alCons(alHead(a0), alCons(oto, alTail(alTail(a0))))
					return xaoOptRecvClauses(
						alTail(clauses),
						laws,
						maxIters,
						nodeCap,
						impureFns,
						shadow,
						intVars,
						hasSetq,
						epset,
						alCons(alCons(na0, obody), acc),
						xaoAppendFast(alCons(tpc, bcerts), certs),
						alAnd(allOk, func() any { return alAnd(ok1, func() any { return ok2 }) }),
						alOr(anyChg, func() any { return alOr(chg1, func() any { return chg2 }) }),
					)
				} else {
					obody, ok, chg, bcerts := xaoOptExprList(
	alTail(cl),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
					return xaoOptRecvClauses(
						alTail(clauses),
						laws,
						maxIters,
						nodeCap,
						impureFns,
						shadow,
						intVars,
						hasSetq,
						epset,
						alCons(alCons(a0, obody), acc),
						xaoAppendFast(bcerts, certs),
						alAnd(allOk, func() any { return ok }),
						alOr(anyChg, func() any { return chg }),
					)
				}
			} else if pairp(alTail(cl)) {
				pat, hasG, guard, body, wkw := xaoSplitMatchClause(cl)
				pvars := xaoCollectMatchPatVars(pat, nil)
				csh := xaoShadowAddSyms(pvars, shadow)
				civ := xaoIntvarsMarkNonIntSyms(pvars, intVars)
				if alTruthy(hasG) {
					og, _gs, ok1, chg1, gpc := xaoOptimizeExprRec(guard, laws, maxIters, nodeCap, impureFns, csh, civ, hasSetq, epset)
					civ1 := xaoDropSetqIv(guard, hasSetq, civ)
					obody, ok2, chg2, bcerts := xaoOptExprList(
	body,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	csh,
	civ1,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
					return xaoOptRecvClauses(
						alTail(clauses),
						laws,
						maxIters,
						nodeCap,
						impureFns,
						shadow,
						intVars,
						hasSetq,
						epset,
						alCons(alCons(pat, alCons(wkw, alCons(og, obody))), acc),
						xaoAppendFast(alCons(gpc, bcerts), certs),
						alAnd(allOk, func() any { return alAnd(ok1, func() any { return ok2 }) }),
						alOr(anyChg, func() any { return alOr(chg1, func() any { return chg2 }) }),
					)
				} else {
					obody0, ok, chg0, bcerts := xaoOptExprList(
	body,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	csh,
	civ,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
					obody := xaoGuardlessBodyFix(body, obody0)
					chg := alAnd(chg0, func() any { return (alEq(obody, obody0) || (!(alEqual(obody, body)))) })
					bcerts1 := func() any { if alEq(obody, obody0) { return bcerts }; return alCons(nil, alTail(bcerts)) }()
					return xaoOptRecvClauses(
						alTail(clauses),
						laws,
						maxIters,
						nodeCap,
						impureFns,
						shadow,
						intVars,
						hasSetq,
						epset,
						alCons(alCons(pat, obody), acc),
						xaoAppendFast(bcerts1, certs),
						alAnd(allOk, func() any { return ok }),
						alOr(anyChg, func() any { return chg }),
					)
				}
			} else {
				return xaoOptRecvClauses(
					alTail(clauses),
					laws,
					maxIters,
					nodeCap,
					impureFns,
					shadow,
					intVars,
					hasSetq,
					epset,
					alCons(cl, acc),
					certs,
					allOk,
					anyChg,
				)
			}
		} else {
			return xaoOptRecvClauses(
				alTail(clauses),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				hasSetq,
				epset,
				alCons(cl, acc),
				certs,
				allOk,
				anyChg,
			)
		}
	}
}

// Single-pass classification of a regular call's subexpressions:
//   0 = no special/shadowed descendant AND no relevant law/const-fold op (skip completely!)
//   1 = no special/shadowed descendant, HAS relevant op (run e-graph directly)
//   2 = HAS special/shadowed descendant (optimize children bottom-up first)
func xaoClassifyExprLoop(stk any, relOps any, shadow any, hasRel any) any {
	if (stk == nil) {
		if alTruthy(hasRel) {
			return 1
		} else {
			return 0
		}
	} else {
		cur := alHead(stk)
		rem := alTail(stk)
		if (!pairp(cur)) {
			return xaoClassifyExprLoop(rem, relOps, shadow, hasRel)
		} else {
			hd := alHead(cur)
			if (!symbolp(hd)) {
				return 2
			} else if alEq(hd, alSym("quote")) {
				return xaoClassifyExprLoop(rem, relOps, shadow, hasRel)
			} else if (alTruthy(xaoSpecialOpaqueHeadP(hd)) || alHas(shadow, hd)) {
				return 2
			} else if alTruthy(xaoProperListP(alTail(cur))) {
				return xaoClassifyExprLoop(
					xaoRevAppend(alTail(cur), rem),
					relOps,
					shadow,
					alOr(hasRel, func() any { return alHas(relOps, hd) }),
				)
			} else {
				return 2
			}
		}
	}
}

// Bottom-up AST optimizer preserving special forms, lexical shadowing, setq invalidation, effect scope, and proof certs.
func xaoOptimizeExprRec(expr any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any) any {
	return xaoOptimizeExprRecK(
		expr,
		laws,
		maxIters,
		nodeCap,
		impureFns,
		shadow,
		intVars,
		hasSetq,
		epset,
		nil,
	)
}

// xao-optimize-expr-rec where root-k (nil or a declared return class) applies the root exception to expr itself only;
// every nested call goes through xao-optimize-expr-rec, so no subexpression can narrow.
func xaoOptimizeExprRecK(expr any, laws any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, hasSetq any, epset any, rootK any) (any, any, any, any, any) {
	if ((!pairp(expr)) || (!alTruthy(xaoProperListP(expr)))) {
		return expr, nil, true, nil, nil
	} else {
		hd := alHead(expr)
		if (!symbolp(hd)) {
			iv1 := xaoDropSetqIv(hd, hasSetq, intVars)
			oargs, ok2, chg2, acerts := xaoOptExprList(
	alTail(expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	iv1,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			return func() any { if alTruthy(chg2) { return alCons(hd, oargs) }; return expr }(), nil, ok2, chg2, func() any { if alTruthy(chg2) { return []any{alSym("opaque"), alCons(nil, acerts)} }; return nil }()
		} else if (alEq(hd, alSym("quote")) ||
			alEq(hd, alSym("quasiquote")) ||
			alEq(hd, alSym("unquote")) ||
			alEq(hd, alSym("unquote-splicing"))) {
			return expr, nil, true, nil, nil
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) && (xaoProperListLen(expr) >= 3)) {
			if (!(alTruthy(xaoProperListP(alHead(alTail(expr)))) &&
				alTruthy(xaoValidLetBindsWithP(alHead(alTail(expr)), nil, epset)))) {
				return expr, nil, true, nil, nil
			} else {
				muts := func() any { if alTruthy(hasSetq) { return xaoCollectSetqVarsList(alTail(alTail(expr)), xaoBindsRhsSetqSyms(alHead(alTail(expr)), nil)) }; return nil }()
				iv0 := func() any { if (muts == nil) { return intVars }; return xaoIntvarsDelMutSyms(muts, intVars) }()
				obinds, ok1, chg1, bcerts := xaoOptBindings(
	alHead(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	iv0,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				bsh, biv0 := xaoLetUpdateEnvsCtx(obinds, shadow, iv0, shadow, iv0, epset)
				biv := func() any { if (muts == nil) { return biv0 }; return xaoIntvarsDelMutSyms(muts, biv0) }()
				obody, ok2, chg2, bodyCerts := xaoOptExprList(
	alTail(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	bsh,
	biv,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				anyc := alOr(chg1, func() any { return chg2 })
				pc := func() any {
					if (!alTruthy(anyc)) {
						return nil
					} else if (alEq(hd, alSym("let")) &&
						alTruthy(xaoListLenEqFast(obody, 1)) &&
						alTruthy(xaoValidLetBindsWithP(alHead(alTail(expr)), nil, epset))) {
						return []any{alSym("let"), bcerts, alHead(bodyCerts)}
					} else {
						return []any{alSym("opaque"), xaoAppendFast(xaoBcertsPcerts(bcerts, nil), bodyCerts)}
					}
				}()
				return func() any { if alTruthy(anyc) { return alCons(hd, alCons(obinds, obody)) }; return expr }(), nil, alAnd(ok1, func() any { return ok2 }), anyc, pc
			}
		} else if alEq(hd, alSym("par-let")) {
			return expr, nil, true, nil, nil
		} else if (alEq(hd, alSym("future")) && alTruthy(xaoListLenEqFast(expr, 2))) {
			obody, _fsteps, ok, chg, fpc := xaoOptimizeExprRec(
	alHead(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
			return func() any { if alTruthy(chg) { return []any{alSym("future"), obody} }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return []any{alSym("opaque"), []any{fpc}} }; return nil }()
		} else if alEq(hd, alSym("future")) {
			return expr, nil, true, nil, nil
		} else if alEq(hd, alSym("->>")) {
			return expr, nil, true, nil, nil
		} else if (alEq(hd, alSym("let*")) && (xaoProperListLen(expr) >= 3)) {
			if (!(alTruthy(xaoProperListP(alHead(alTail(expr)))) &&
				alTruthy(xaoValidLetBindsWithP(alHead(alTail(expr)), nil, epset)))) {
				return expr, nil, true, nil, nil
			} else {
				muts := func() any { if alTruthy(hasSetq) { return xaoCollectSetqVarsList(alTail(alTail(expr)), xaoBindsRhsSetqSyms(alHead(alTail(expr)), nil)) }; return nil }()
				iv0 := func() any { if (muts == nil) { return intVars }; return xaoIntvarsDelMutSyms(muts, intVars) }()
				obinds, bsh, biv, binfo := xaoOptLetstarBindings(
	alHead(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	iv0,
	hasSetq,
	epset,
	muts,
	nil,
	nil,
	true,
	nil,
)
				ok1 := alAt(binfo, 0)
				chg1 := alAt(binfo, 1)
				bcerts := alAt(binfo, 2)
				obody, ok2, chg2, bodyCerts := xaoOptExprList(
	alTail(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	bsh,
	biv,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				anyc := alOr(chg1, func() any { return chg2 })
				pc := func() any {
					if (!alTruthy(anyc)) {
						return nil
					} else if (alTruthy(xaoListLenEqFast(obody, 1)) &&
						alTruthy(xaoValidLetBindsWithP(alHead(alTail(expr)), nil, epset))) {
						return []any{alSym("let*"), bcerts, alHead(bodyCerts)}
					} else {
						return []any{alSym("opaque"), xaoAppendFast(xaoBcertsPcerts(bcerts, nil), bodyCerts)}
					}
				}()
				return func() any { if alTruthy(anyc) { return alCons(alSym("let*"), alCons(obinds, obody)) }; return expr }(), nil, alAnd(ok1, func() any { return ok2 }), anyc, pc
			}
		} else if alEq(hd, alSym("lambda")) {
			lok, params, rpre, body := xaoSplitLambdaPartsWith(expr, epset)
			if (lok == nil) {
				return expr, nil, true, nil, nil
			} else {
				psh := xaoShadowAddParams(params, shadow)
				piv0 := xaoIntvarsUpdateBinderParams(params, intVars)
				piv := xaoDropSetqIvList(body, hasSetq, piv0)
				obody0, ok, chg0, certs0 := xaoOptExprList(
	body,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	psh,
	piv,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				hijack := alAnd(
					chg0,
					func() any {
						return ((rpre == nil) &&
							pairp(obody0) &&
							symbolp(alHead(obody0)) &&
							alEqual(stringDowncase(alStr(alHead(obody0))), "->") &&
							(!(symbolp(alHead(body)) && alEqual(stringDowncase(alStr(alHead(body))), "->"))))
					},
				)
				obody := func() any { if alTruthy(hijack) { return alCons(alHead(body), alTail(obody0)) }; return obody0 }()
				chg := alAnd(chg0, func() any { return ((!alTruthy(hijack)) || (!(alEqual(obody, body)))) })
				certs := func() any { if alTruthy(hijack) { return func() any { if alTruthy(chg) { return alCons(nil, alTail(certs0)) }; return nil }() }; return certs0 }()
				return func() any { if alTruthy(chg) { return alCons(alSym("lambda"), alCons(params, xaoAppendFast(rpre, obody))) }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return []any{alSym("opaque"), certs} }; return nil }()
			}
		} else if (alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) {
			if (!((xaoProperListLen(expr) >= 4) &&
				alTruthy(xaoProperListP(alHead(alTail(expr)))) &&
				alTruthy(xaoValidTypedBindersWithP(alHead(alTail(expr)), epset)))) {
				return expr, nil, true, nil, nil
			} else {
				orhs, rsteps, ok1, chg1, rpc := xaoOptimizeExprRec(
	nth(2, expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
				bsh := xaoShadowAddParams(alHead(alTail(expr)), shadow)
				iv0 := xaoDropSetqIv(nth(2, expr), hasSetq, intVars)
				biv := xaoBindUpdateMvIntvars(alHead(alTail(expr)), nth(2, expr), shadow, intVars, iv0, epset)
				obody, ok2, chg2, bcerts := xaoOptExprList(
	alTail(alTail(alTail(expr))),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	bsh,
	biv,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				anyc := alOr(chg1, func() any { return chg2 })
				return func() any { if alTruthy(anyc) { return alCons(hd, alCons(alHead(alTail(expr)), alCons(orhs, obody))) }; return expr }(), nil, alAnd(ok1, func() any { return ok2 }), anyc, func() any { if alTruthy(anyc) { return []any{alSym("opaque"), alCons(rpc, bcerts)} }; return nil }()
			}
		} else if alEq(hd, alSym("cond")) {
			ocl, ok, chg, cpc := xaoOptCondClauses(
	alTail(expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			return func() any { if alTruthy(chg) { return alCons(alSym("cond"), ocl) }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return cpc }; return nil }()
		} else if (alEq(hd, alSym("case")) && (xaoProperListLen(expr) >= 2)) {
			oscrut, ssteps, ok1, chg1, spc := xaoOptimizeExprRec(
	alHead(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
			civ := xaoDropSetqIv(alHead(alTail(expr)), hasSetq, intVars)
			ocl, ok2, chg2, cpc := xaoOptCaseClauses(
	alTail(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	civ,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			anyc := alOr(chg1, func() any { return chg2 })
			return func() any { if alTruthy(anyc) { return alCons(alSym("case"), alCons(oscrut, ocl)) }; return expr }(), nil, alAnd(ok1, func() any { return ok2 }), anyc, func() any { if alTruthy(anyc) { return []any{alSym("opaque"), []any{spc, cpc}} }; return nil }()
		} else if (alEq(hd, alSym("match")) && (xaoProperListLen(expr) >= 2)) {
			oscrut, ssteps, ok1, chg1, spc := xaoOptimizeExprRec(
	alHead(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
			scrutNi := xaoExprMayBeNonIntCtxP(alHead(alTail(expr)), shadow, intVars, epset)
			iv0 := xaoDropSetqIv(alHead(alTail(expr)), hasSetq, intVars)
			ocl, ok2, chg2, cpc := xaoOptMatchClauses(
	alTail(alTail(expr)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	iv0,
	hasSetq,
	epset,
	scrutNi,
	nil,
	nil,
	true,
	nil,
)
			anyc := alOr(chg1, func() any { return chg2 })
			return func() any { if alTruthy(anyc) { return alCons(alSym("match"), alCons(oscrut, ocl)) }; return expr }(), nil, alAnd(ok1, func() any { return ok2 }), anyc, func() any { if alTruthy(anyc) { return []any{alSym("opaque"), []any{spc, cpc}} }; return nil }()
		} else if (alEq(hd, alSym("recv-match")) && (xaoProperListLen(expr) >= 1)) {
			ocl, ok, chg, cpc := xaoOptRecvClauses(
	alTail(expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			return func() any { if alTruthy(chg) { return alCons(alSym("recv-match"), ocl) }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return cpc }; return nil }()
		} else if (alEq(hd, alSym("module")) || alEq(hd, alSym("import"))) {
			return expr, nil, true, nil, nil
		} else if alEq(hd, alSym("while")) {
			ivW := xaoDropSetqIvList(alTail(expr), hasSetq, intVars)
			oargs, ok, chg, certs := xaoOptExprList(
	alTail(expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	ivW,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			return func() any { if alTruthy(chg) { return alCons(alSym("while"), oargs) }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return []any{alSym("opaque"), certs} }; return nil }()
		} else if (alEq(hd, alSym("progn")) ||
			alEq(hd, alSym("with-arena")) ||
			alEq(hd, alSym("catch-return")) ||
			alEq(hd, alSym("return-val"))) {
			oargs, ok, chg, certs := xaoOptExprList(
	alTail(expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			return func() any { if alTruthy(chg) { return alCons(hd, oargs) }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return []any{alSym("opaque"), certs} }; return nil }()
		} else if (alEq(hd, alSym("setq")) && alTruthy(xaoListLenEqFast(expr, 3))) {
			ov, vsteps, ok, chg, vpc := xaoOptimizeExprRec(
	nth(2, expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
)
			return func() any { if alTruthy(chg) { return []any{alSym("setq"), alHead(alTail(expr)), ov} }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return []any{alSym("opaque"), []any{vpc}} }; return nil }()
		} else if alEq(hd, alSym("defvar")) {
			return expr, nil, true, nil, nil
		} else if alHas(shadow, hd) {
			oargs0, ok, chg0, certs0 := xaoOptExprList(
	alTail(expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
			oargs := xaoKeepVecTag(hd, alTail(expr), oargs0)
			chg := alAnd(chg0, func() any { return (!(alEqual(oargs, alTail(expr)))) })
			certs := func() any { if alEq(oargs, oargs0) { return certs0 }; return alCons(nil, alTail(certs0)) }()
			return func() any { if alTruthy(chg) { return alCons(hd, oargs) }; return expr }(), nil, ok, chg, func() any { if alTruthy(chg) { return []any{alSym("opaque"), certs} }; return nil }()
		} else {
			lawIdx := xaoEnsureLawIndex(laws)
			litRules := alAt(lawIdx, 2)
			relOps := alAt(lawIdx, 3)
			cls := xaoClassifyExprLoop(alTail(expr), relOps, shadow, alHas(relOps, hd))
			if ((cls == 0) && (litRules == nil)) {
				return expr, nil, true, nil, nil
			} else if (cls == 2) {
				oargs0, ok1, chg10, argCerts0 := xaoOptExprList(
	alTail(expr),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	hasSetq,
	epset,
	nil,
	nil,
	true,
	nil,
)
				oargs := xaoKeepVecTag(hd, alTail(expr), oargs0)
				chg1 := alAnd(chg10, func() any { return (!(alEqual(oargs, alTail(expr)))) })
				argCerts := func() any { if alEq(oargs, oargs0) { return argCerts0 }; return alCons(nil, alTail(argCerts0)) }()
				rebuilt := func() any { if alTruthy(chg1) { return alCons(hd, oargs) }; return expr }()
				ivOuter := xaoDropSetqIvList(oargs, hasSetq, intVars)
				opt2, steps2, ok2, chg2 := xaoEgraphOptimizeSingleKCtx(
	rebuilt,
	lawIdx,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	ivOuter,
	rootK,
	epset,
)
				anyc := alOr(chg1, func() any { return chg2 })
				return opt2, steps2, alAnd(ok1, func() any { return ok2 }), anyc, func() any { if alTruthy(anyc) { return []any{alSym("app"), hd, alTail(expr), oargs, argCerts, steps2} }; return nil }()
			} else {
				opt1, steps1, ok1, chg1 := xaoEgraphOptimizeSingleKCtx(
	expr,
	lawIdx,
	maxIters,
	nodeCap,
	impureFns,
	shadow,
	intVars,
	rootK,
	epset,
)
				return opt1, steps1, ok1, chg1, func() any { if alTruthy(chg1) { return []any{alSym("steps"), steps1} }; return nil }()
			}
		}
	}
}

// Public single-expression entry returning (values opt-expr steps verified-p)
func xaoOptimizeExpr(expr any, laws any, maxIters any, nodeCap any) (any, any, any) {
	lawIdx := xaoEnsureLawIndex(laws)
	hasSetq := (!(xaoCollectSetqVars(expr, nil) == nil))
	opt, steps, ok, chg, _pc := xaoOptimizeExprRec(
	expr,
	lawIdx,
	maxIters,
	nodeCap,
	nil,
	map[any]any{},
	map[any]any{},
	hasSetq,
	nil,
)
	return opt, steps, ok
}

// Insert both a symbol and its lowercased form into a linear top-level shadow map.
func xaoPutSymBoth(acc XaoUniqShadowSet, s any) XaoUniqShadowSet {
	if (!symbolp(s)) {
		return acc
	} else {
		st := alStr(s)
		low := stringDowncase(st)
		return alPut(alPut(acc, s, true), alSym(low), true)
	}
}

// Insert a struct/ADT type name as a type-only shadow entry: it shadows the builtin op but names no runtime value,
// so an existing value binding `t` (a def, defvar or variant of the same name) is never downgraded to `'type`.
func xaoPutSymType(acc XaoUniqShadowSet, s any) XaoUniqShadowSet {
	if (!symbolp(s)) {
		return acc
	} else {
		low := alSym(stringDowncase(alStr(s)))
		sv := alMapGetOr(acc, s, nil)
		var m1 XaoUniqShadowSet = func() any { if alEq(sv, true) { return acc }; return alPut(acc, s, alSym("type")) }()
		lv := alMapGetOr(m1, low, nil)
		if alEq(lv, true) {
			return m1
		} else {
			return alPut(m1, low, alSym("type"))
		}
	}
}

// Add auto-generated struct accessor (S-field) and updater (S-with-field) names to the top-level shadow map.
func xaoShadowStructFields(sn string, fields []any, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (fields == nil) {
		return acc
	} else {
		fld := alHead(fields)
		fsym := func() any { if pairp(fld) { return alHead(fld) }; return fld }()
		if (!symbolp(fsym)) {
			return xaoShadowStructFields(sn, alTail(fields), acc)
		} else {
			fstr := alStr(fsym)
			var m1 XaoUniqShadowSet = xaoPutSymBoth(acc, alSym(alCat(sn, "-", fstr)))
			var m2 XaoUniqShadowSet = xaoPutSymBoth(m1, alSym(alCat(sn, "-with-", fstr)))
			return xaoShadowStructFields(sn, alTail(fields), m2)
		}
	}
}

// Add auto-generated ADT variant field accessor (V-field) names to the top-level shadow map.
func xaoShadowDataVarFields(vn string, fields []any, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (fields == nil) {
		return acc
	} else {
		fld := alHead(fields)
		fsym := func() any { if pairp(fld) { return alHead(fld) }; return fld }()
		if (!symbolp(fsym)) {
			return xaoShadowDataVarFields(vn, alTail(fields), acc)
		} else {
			return xaoShadowDataVarFields(
				vn,
				alTail(fields),
				xaoPutSymBoth(acc, alSym(alCat(vn, "-", alStr(fsym)))),
			)
		}
	}
}

// Add ADT variant constructors, predicates (V-p), and field accessors to the top-level shadow map.
func xaoShadowDataVariants(vs []any, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (vs == nil) {
		return acc
	} else {
		v := alHead(vs)
		if symbolp(v) {
			vstr := alStr(v)
			var m1 XaoUniqShadowSet = xaoPutSymBoth(acc, v)
			var m2 XaoUniqShadowSet = xaoPutSymBoth(m1, alSym(alCat(vstr, "-p")))
			return xaoShadowDataVariants(alTail(vs), m2)
		} else if (pairp(v) && symbolp(alHead(v))) {
			vstr := alStr(alHead(v))
			var m1 XaoUniqShadowSet = xaoPutSymBoth(acc, alHead(v))
			var m2 XaoUniqShadowSet = xaoPutSymBoth(m1, alSym(alCat(vstr, "-p")))
			var m3 XaoUniqShadowSet = func() any { if alTruthy(xaoProperListP(alTail(v))) { return xaoShadowDataVarFields(vstr, alTail(v), m2) }; return m2 }()
			return xaoShadowDataVariants(alTail(vs), m3)
		} else {
			return xaoShadowDataVariants(alTail(vs), acc)
		}
	}
}

// Recognize built-in field type annotations to disambiguate single-field vs parenthesized struct definitions.
func xaoKnownFieldTypeP(x any) bool {
	return alOr(
		xaoIntTypeP(x),
		func() any {
			return alOr(
				xaoListTypeP(x),
				func() any {
					return alOr(
						xaoSymBangP(x),
						func() any {
							return alOr(
								alAnd(
									symbolp(x),
									func() any {
										return func() any {
											s := stringDowncase(alStr(x))
											return (alEqual(s, "f64") ||
												alEqual(s, "float") ||
												alEqual(s, "bool") ||
												alEqual(s, "boolean") ||
												alEqual(s, "str") ||
												alEqual(s, "string") ||
												alEqual(s, "sym") ||
												alEqual(s, "symbol") ||
												alEqual(s, "any") ||
												alEqual(s, "val") ||
												alEqual(s, "map") ||
												alEqual(s, "vec") ||
												alEqual(s, "vector") ||
												alEqual(s, "pvec") ||
												alEqual(s, "i64-vec") ||
												alEqual(s, "f64-vec") ||
												alEqual(s, "f32-vec") ||
												alEqual(s, "i32-vec") ||
												alEqual(s, "u8-vec") ||
												alEqual(s, "pid") ||
												alEqual(s, "slice") ||
												alEqual(s, "pair") ||
												alEqual(s, "future") ||
												alEqual(s, "fn") ||
												alEqual(s, "function"))
										}()
									},
								),
								func() any {
									return alAnd(
										pairp(x),
										func() any {
											return alAnd(
												(!alTruthy(xaoFlFormP(x))),
												func() any {
													return alAnd(xaoProperListP(x), func() any { return (symbolp(alHead(x)) && (!(alHead(x) == nil))) })
												},
											)
										},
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

// Collect generic struct and function type parameter names into a lowercase set for field-list disambiguation and
// typing; a constrained `(tyvar TraitName)` binder registers its tyvar, so it types exactly like a plain type param.
func xaoTparamsSet(tps []any, acc XaoUniqStrSet) XaoUniqStrSet {
	if (tps == nil) {
		return acc
	} else if symbolp(alHead(tps)) {
		return xaoTparamsSet(alTail(tps), alPut(acc, stringDowncase(alStr(alHead(tps))), true))
	} else if (pairp(alHead(tps)) && alTruthy(xaoNonNilSymP(alHead(alHead(tps))))) {
		return xaoTparamsSet(alTail(tps), alPut(acc, stringDowncase(alStr(alHead(alHead(tps)))), true))
	} else {
		return xaoTparamsSet(alTail(tps), acc)
	}
}

// Collect function effect parameter names (!e) into a lowercase string set for cap and fn-effect validation.
func xaoEparamsSet(eps []any, acc XaoUniqStrSet) XaoUniqStrSet {
	return xaoTparamsSet(eps, acc)
}

// Extract the field specification list from either flat or parenthesized struct/defstruct syntax.
func xaoExtractStructFieldsWith(r2 any, tpset XaoStrSet) any {
	if (r2 == nil) {
		return nil
	} else if ((alTail(r2) == nil) && pairp(alHead(r2))) {
		f0 := alHead(r2)
		if pairp(alHead(f0)) {
			return f0
		} else if (alTruthy(xaoListLenEq(f0, 2)) &&
			(alTruthy(xaoKnownFieldTypeP(alHead(alTail(f0)))) ||
				(symbolp(alHead(alTail(f0))) && alHas(tpset, stringDowncase(alStr(alHead(alTail(f0)))))))) {
			return r2
		} else {
			return f0
		}
	} else {
		return r2
	}
}

// Extract struct field specifications with an empty generic type-parameter set.
func xaoExtractStructFields(r2 any) any {
	return xaoExtractStructFieldsWith(r2, map[any]any{})
}

// A trait method name is callable wherever the trait is in scope and dispatches to an impl, so it shadows any
// same-named builtin for the whole file; bodyless member specs contribute only their head symbol.
func xaoShadowTraitMembers(ms []any, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (ms == nil) {
		return acc
	} else {
		m := alHead(ms)
		return xaoShadowTraitMembers(
			alTail(ms),
			func() any { if (pairp(m) && alTruthy(xaoNonNilSymP(alHead(m)))) { return xaoPutSymBoth(acc, alHead(m)) }; return acc }(),
		)
	}
}

// Collect all top-level definitions (defuns, defvars, structs, ADTs, traits, and module-qualified names) that shadow builtins.
func xaoCollectTopShadow(forms []any, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (!(pairp(f) && symbolp(alHead(f)) && pairp(alTail(f)))) {
			return xaoCollectTopShadow(alTail(forms), acc)
		} else {
			hd := alHead(f)
			if (alTruthy(xaoDefunHeadP(hd)) && alTruthy(xaoFnHdrValidP(alHead(alTail(f))))) {
				return xaoCollectTopShadow(alTail(forms), xaoPutSymBoth(acc, xaoFnHdrName(alHead(alTail(f)))))
			} else if (alEq(hd, alSym("defvar")) && symbolp(alHead(alTail(f)))) {
				return xaoCollectTopShadow(alTail(forms), xaoPutSymBoth(acc, alHead(alTail(f))))
			} else if (alEq(hd, alSym("defstruct")) || alEq(hd, alSym("struct"))) {
				snSym := xaoTypeHdrName(alHead(alTail(f)))
				if (snSym == nil) {
					return xaoCollectTopShadow(alTail(forms), acc)
				} else {
					sn := alStr(snSym)
					tpset := xaoTparamsSet(xaoTypeHdrTparams(alHead(alTail(f))), map[any]any{})
					fields := xaoExtractStructFieldsWith(alTail(alTail(f)), tpset)
					var m1 XaoUniqShadowSet = xaoPutSymType(acc, snSym)
					var m2 XaoUniqShadowSet = xaoPutSymBoth(m1, alSym(alCat("make-", sn)))
					var m3 XaoUniqShadowSet = xaoPutSymBoth(m2, alSym(alCat(sn, "-p")))
					var m4 XaoUniqShadowSet = xaoShadowStructFields(sn, fields, m3)
					return xaoCollectTopShadow(alTail(forms), m4)
				}
			} else if alEq(hd, alSym("data")) {
				tnSym := xaoTypeHdrName(alHead(alTail(f)))
				if (tnSym == nil) {
					return xaoCollectTopShadow(alTail(forms), acc)
				} else {
					tn := alStr(tnSym)
					var m1 XaoUniqShadowSet = xaoPutSymType(acc, tnSym)
					var m2 XaoUniqShadowSet = xaoPutSymBoth(m1, alSym(alCat(tn, "-p")))
					var m3 XaoUniqShadowSet = func() any { if alTruthy(xaoProperListP(alTail(alTail(f)))) { return xaoShadowDataVariants(alTail(alTail(f)), m2) }; return m2 }()
					return xaoCollectTopShadow(alTail(forms), m3)
				}
			} else if (alEq(hd, alSym("module")) && symbolp(alHead(alTail(f)))) {
				mpfx := stringDowncase(alStr(alHead(alTail(f))))
				sub := xaoCollectTopShadow(alTail(alTail(f)), map[any]any{})
				var acc1 XaoUniqShadowSet = xaoShadowPrefixAll(mapKeys(sub), sub, mpfx, acc)
				return xaoCollectTopShadow(alTail(forms), acc1)
			} else if alTruthy(xaoOptTraitFormP(f)) {
				return xaoCollectTopShadow(
					alTail(forms),
					xaoShadowTraitMembers(alTail(alTail(f)), xaoPutSymType(acc, alHead(alHead(alTail(f))))),
				)
			} else if alTruthy(xaoOptImplFormP(f)) {
				return xaoCollectTopShadow(alTail(forms), xaoCollectTopShadow(alTail(alTail(f)), acc))
			} else {
				return xaoCollectTopShadow(alTail(forms), acc)
			}
		}
	}
}

// Add module-qualified (mod/sym) shadow-only entries for every symbol defined inside a module.
// Marked `'type` (non-`t`) so unexported/unimported qualified names block builtin rewrites without becoming droppable total values.
func xaoShadowPrefixAll(ks []any, sub any, mpfx string, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (ks == nil) {
		return acc
	} else {
		s := alHead(ks)
		q := alSym(alCat(mpfx, "/", stringDowncase(alStr(s))))
		return xaoShadowPrefixAll(alTail(ks), sub, mpfx, alPut(acc, q, alSym("type")))
	}
}

// Insert shadow-only (`'type`) entries from `ks` into `dst` without downgrading existing proven value bindings (`t`).
func xaoShadowMergeOpOnlyLoop(ks []any, dst XaoShadowSet) XaoShadowSet {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		return xaoShadowMergeOpOnlyLoop(
			alTail(ks),
			func() any { if alEq(alMapGetOr(dst, k, nil), true) { return dst }; return alPut(dst, k, alSym("type")) }(),
		)
	}
}

// Merge operator-shadowing entries from `extra` into `base` without claiming imported/external symbols are droppable values.
func xaoShadowMergeOpOnly(base XaoShadowSet, extra XaoShadowSet) XaoShadowSet {
	return xaoShadowMergeOpOnlyLoop(mapKeys(extra), base)
}

// Insert entries from `src` into `dst`, setting `t` for value bindings and `'type` for shadow-only entries without downgrading existing `t` bindings.
func xaoShadowMergePreserveLoop(ks []any, src XaoShadowSet, dst XaoShadowSet) XaoShadowSet {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		v := alGet(src, k)
		ndst := func() any {
			if alEq(v, true) {
				return alPut(dst, k, true)
			} else if alEq(alMapGetOr(dst, k, nil), true) {
				return dst
			} else {
				return alPut(dst, k, alSym("type"))
			}
		}()
		return xaoShadowMergePreserveLoop(alTail(ks), src, ndst)
	}
}

// Merge shadow entries from `extra` into `base`, preserving existing `t` value bindings while keeping shadow-only `'type` entries non-`t`.
func xaoShadowMergePreserveVal(base XaoShadowSet, extra XaoShadowSet) XaoShadowSet {
	return xaoShadowMergePreserveLoop(mapKeys(extra), extra, base)
}

// Copy all entries from one map into another over an explicit key list.
func xaoShadowMergeLoop[K any, V any](ks []K, src map[K]V, dst map[K]V) map[K]V {
	if (ks == nil) {
		return dst
	} else {
		return xaoShadowMergeLoop(alTail(ks), src, alPut(dst, alHead(ks), alGet(src, alHead(ks))))
	}
}

// Merge two maps without mutating either input (entries in `b` override `a`).
func xaoShadowMerge[K any, V any](a map[K]V, b map[K]V) map[K]V {
	return xaoShadowMergeLoop(mapKeys(b), b, a)
}

// Check whether a rewritten defun can emit a complete Lean 4 soundness theorem with step-replay verification under `piv`/`law-map`/`tctx`.
// local
func xaoDefunCertifiablePCtx(params any, allowBig any, origBody any, optBody any, bodyCerts any, chg any, ok any, psh any, piv any, lawMap any, bmap any, tctx any) any {
	if ((chg == nil) ||
		(ok == nil) ||
		(!(alTruthy(xaoListLenEq(origBody, 1)))) ||
		(!(alTruthy(xaoListLenEq(optBody, 1)))) ||
		(!(alTruthy(xaoListLenEq(bodyCerts, 1))))) {
		return nil
	} else {
		pok, _binders, vmap, _pmap := xaoBuildParamCertEnvs(params, allowBig, map[any]any{}, nil, map[any]any{}, map[any]any{})
		if (pok == nil) {
			return nil
		} else {
			eOrig := alHead(origBody)
			eOpt := alHead(optBody)
			pc := alHead(bodyCerts)
			return alAnd(
				(!(alEqual(eOrig, eOpt))),
				func() any {
					return xaoCertPcertOkPCtx(eOrig, eOpt, pc, vmap, psh, piv, lawMap, bmap, tctx)
				},
			)
		}
	}
}

// Check whether a rewritten defun can emit a complete Lean 4 soundness theorem
func xaoDefunCertifiableP(params any, allowBig any, origBody any, optBody any, bodyCerts any, chg any, ok any, psh any, bmap any) any {
	return xaoDefunCertifiablePCtx(
		params,
		allowBig,
		origBody,
		optBody,
		bodyCerts,
		chg,
		ok,
		psh,
		nil,
		nil,
		bmap,
		nil,
	)
}

// Gather explicitly exported symbol names from (export ...) forms inside a module body.
func xaoCollectModBodyExps(body []any, exps XaoShadowSet, hasExp bool) struct{ Head bool; Tail XaoShadowSet } {
	if (body == nil) {
		return alCons(hasExp, exps)
	} else {
		f := alHead(body)
		if (pairp(f) && alEq(alHead(f), alSym("export")) && alTruthy(xaoProperListP(f))) {
			return xaoCollectModBodyExps(alTail(body), xaoAppendSymsToMap(alTail(f), exps), true)
		} else {
			return xaoCollectModBodyExps(alTail(body), exps, hasExp)
		}
	}
}

// Shared-map variant inserting both a symbol and its lowercased spelling into a shadow/export map.
func xaoPutSymBothShared(acc XaoShadowSet, s any) XaoShadowSet {
	if (!symbolp(s)) {
		return acc
	} else {
		st := alStr(s)
		low := stringDowncase(st)
		return alPut(alPut(acc, s, true), alSym(low), true)
	}
}

// Insert a list of symbol names (both exact and lowercased) into a shared shadow/export map.
func xaoAppendSymsToMap(xs []any, acc XaoShadowSet) XaoShadowSet {
	if (xs == nil) {
		return acc
	} else if symbolp(alHead(xs)) {
		return xaoAppendSymsToMap(alTail(xs), xaoPutSymBothShared(acc, alHead(xs)))
	} else {
		return xaoAppendSymsToMap(alTail(xs), acc)
	}
}

// Re-kind one explicit export/import name against the defining module's own shadow map, returning `t` only for
// genuine defined value bindings and `'type` (shadow-only) for types or missing names.
func xaoExportKind(s any, own any) any {
	if (alEq(alMapGetOr(own, s, nil), true) ||
		alEq(alMapGetOr(own, alSym(stringDowncase(alStr(s))), nil), true)) {
		return true
	} else {
		return alSym("type")
	}
}

// Carry each key of an explicit (export ...) map over at the kind the module body actually defines it with.
func xaoRekindExportsLoop(ks []any, own any, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaoRekindExportsLoop(alTail(ks), own, alPut(acc, k, xaoExportKind(k, own)))
	}
}

// Project an explicit module export map onto the module body's definition kinds: an exported struct/ADT type name
// names no runtime value, so importers must not treat it as a bound value.
func xaoRekindExports(exps any, own any) XaoShadowSet {
	return xaoRekindExportsLoop(mapKeys(exps), own, map[any]any{})
}

// Insert an (import ... :only (...)) name list into a shadow map, marking a symbol as a bound value (`t`) only
// when the module explicitly exports it as a value; otherwise adding a shadow-only `'type` entry.
func xaoAppendOnlySyms(xs []any, emap any, acc XaoShadowSet) XaoShadowSet {
	if (xs == nil) {
		return acc
	} else if symbolp(alHead(xs)) {
		s := alHead(xs)
		low := alSym(stringDowncase(alStr(s)))
		isVal := ((!(emap == nil)) && alEq(xaoExportKind(s, emap), true))
		a1 := func() any {
			if alTruthy(isVal) {
				return alPut(acc, s, true)
			} else if alEq(alMapGetOr(acc, s, nil), true) {
				return acc
			} else {
				return alPut(acc, s, alSym("type"))
			}
		}()
		a2 := func() any {
			if alTruthy(isVal) {
				return alPut(a1, low, true)
			} else if alEq(alMapGetOr(a1, low, nil), true) {
				return a1
			} else {
				return alPut(a1, low, alSym("type"))
			}
		}()
		return xaoAppendOnlySyms(alTail(xs), emap, a2)
	} else {
		return xaoAppendOnlySyms(alTail(xs), emap, acc)
	}
}

// Collect per-module exported symbol sets while keeping exportless modules shadow-only (`'type`).
func xaoCollectModExportsWithImps(forms []any, acc XaoModExports) XaoModExports {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			(xaoProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			mname := stringDowncase(alStr(alHead(alTail(f))))
			er := xaoCollectModBodyExps(alTail(alTail(f)), map[any]any{}, nil)
			emap := func() any {
				if alTruthy(alHead(er)) {
					return xaoRekindExports(alTail(er), xaoCollectTopShadow(alTail(alTail(f)), map[any]any{}))
				} else {
					return xaoShadowMergeOpOnly(
						map[any]any{},
						xaoApplyImportsInBody(
							alTail(alTail(f)),
							acc,
							xaoCollectTopShadow(alTail(alTail(f)), map[any]any{}),
						),
					)
				}
			}()
			return xaoCollectModExportsWithImps(alTail(forms), alPut(acc, mname, emap))
		} else {
			return xaoCollectModExportsWithImps(alTail(forms), acc)
		}
	}
}

// Return true if `forms` contains a top-level `(module <mname> ...)` matching `mname` case-insensitively.
func xaoHasTopModuleP(forms []any, mname string) bool {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) &&
		alEq(alHead(alHead(forms)), alSym("module")) &&
		(xaoProperListLen(alHead(forms)) >= 2) &&
		symbolp(alHead(alTail(alHead(forms)))) &&
		alEqual(stringDowncase(alStr(alHead(alTail(alHead(forms))))), mname)) {
		return true
	} else {
		return xaoHasTopModuleP(alTail(forms), mname)
	}
}

// Merge exported symbol tables from an externally imported module file (wrapped or bare) into `mod-exps`.
func xaoCollectExtModExports(extForms []any, mname string, modExps XaoModExports) XaoModExports {
	me0 := xaoCollectModExports(extForms, modExps)
	me1 := xaoCollectModExportsWithImps(extForms, me0)
	if alTruthy(xaoHasTopModuleP(extForms, mname)) {
		return me1
	} else {
		er := xaoCollectModBodyExps(extForms, map[any]any{}, nil)
		emap := func() any {
			if alTruthy(alHead(er)) {
				return xaoRekindExports(alTail(er), xaoCollectTopShadow(extForms, map[any]any{}))
			} else {
				return xaoShadowMergeOpOnly(
					map[any]any{},
					xaoApplyImportsInBody(extForms, me1, xaoCollectTopShadow(extForms, map[any]any{})),
				)
			}
		}()
		return alPut(me1, mname, emap)
	}
}

// Map each in-file module name to its exported symbol table (keeping exportless modules shadow-only `'type`).
func xaoCollectModExports(forms []any, acc XaoModExports) XaoModExports {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			(xaoProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			mname := stringDowncase(alStr(alHead(alTail(f))))
			er := xaoCollectModBodyExps(alTail(alTail(f)), map[any]any{}, nil)
			own := xaoCollectTopShadow(alTail(alTail(f)), map[any]any{})
			emap := func() any { if alTruthy(alHead(er)) { return xaoRekindExports(alTail(er), own) }; return xaoShadowMergeOpOnly(map[any]any{}, own) }()
			return xaoCollectModExports(alTail(forms), alPut(acc, mname, emap))
		} else {
			return xaoCollectModExports(alTail(forms), acc)
		}
	}
}

// Check whether a byte is a valid leading character of a module or alias segment (ASCII letter or underscore).
func xaoModSegStartP(c int64) bool {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Check whether a byte is valid inside a module or alias segment (alphanumeric, underscore, or hyphen).
func xaoModSegCharP(c int64) bool {
	return alOr(xaoModSegStartP(c), func() any { return (((c >= 48) && (c <= 57)) || (c == 45)) })
}

// Tail-recursively validate remaining bytes of a single module alias segment.
func xaoValidModSegLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(xaoModSegCharP(alAt(s, i))) {
		return xaoValidModSegLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Validate a single module alias segment (1..64 bytes, leading letter/underscore, rest alphanumeric/_/-).
func xaoValidModSegP(s string) bool {
	n := alLen(s)
	return alAnd(
		(n >= 1),
		func() any {
			return alAnd(
				(n <= 64),
				func() any {
					return alAnd(xaoModSegStartP(alAt(s, 0)), func() any { return xaoValidModSegLoop(s, 1, n) })
				},
			)
		},
	)
}

// Tail-recursively validate 1..8 dot-separated module segments with safe identifier characters.
func xaoValidModNameLoop(s string, i int64, n int64, segLen int64, segCnt int64) bool {
	if (i >= n) {
		return ((segLen > 0) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if ((segLen == 0) || (segCnt >= 8)) {
				return nil
			} else {
				return xaoValidModNameLoop(s, alWrap((i + 1)), n, 0, alWrap((segCnt + 1)))
			}
		} else if (segLen == 0) {
			if alTruthy(xaoModSegStartP(c)) {
				return xaoValidModNameLoop(s, alWrap((i + 1)), n, 1, segCnt)
			} else {
				panic("non-exhaustive")
			}
		} else if alTruthy(xaoModSegCharP(c)) {
			return xaoValidModNameLoop(s, alWrap((i + 1)), n, alWrap((segLen + 1)), segCnt)
		} else {
			return nil
		}
	}
}

// Enforce Alien module name syntax (1..64 bytes, 1..8 dotted identifier segments), blocking path traversal.
func xaoValidModNameP(s string) bool {
	n := alLen(s)
	return alAnd(
		(n >= 1),
		func() any {
			return alAnd((n <= 64), func() any { return xaoValidModNameLoop(s, 0, n, 0, 1) })
		},
	)
}

// Tail-recursively split a validated dotted module name on '.' into relative path segments.
func xaoSplitModSegsLoop(s string, i int64, n int64, start int64, acc XaoStrList) XaoStrList {
	if (i >= n) {
		return reverse(alCons(alSub(s, start, n), acc))
	} else if (alAt(s, i) == 46) {
		return xaoSplitModSegsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(alSub(s, start, i), acc))
	} else {
		return xaoSplitModSegsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Map a validated dotted module name like "sub.evil" to its relative file path "sub/evil.aln".
func xaoModNameToRelpath(name string) string {
	return alCat(xaoJoin(xaoSplitModSegsLoop(name, 0, alLen(name), 0, nil), "/"), ".aln")
}

// Return true if every element of an :only symbol list is a symbol without a '/' separator.
func xaoAllSymsNoSlashP(xs []any) bool {
	if (xs == nil) {
		return true
	} else if (symbolp(alHead(xs)) && (!alTruthy(xaoStrHasSlash(alStr(alHead(xs)))))) {
		return xaoAllSymsNoSlashP(alTail(xs))
	} else {
		return nil
	}
}

// Strictly parse Alien (import mod [:as alias] [:only (...)]) options, returning #(ok-p alias has-only only-list).
func xaoParseImportOptsStrict(opts []any, alias any, hasOnly bool, onlyList []any) []any {
	if (opts == nil) {
		return []any{true, alias, hasOnly, onlyList}
	} else {
		k := alHead(opts)
		if (!symbolp(k)) {
			return []any{nil, nil, nil, nil}
		} else {
			ks := stringDowncase(alStr(k))
			if alEqual(ks, ":as") {
				if ((!(alias == nil)) || (!pairp(alTail(opts))) || (!symbolp(alHead(alTail(opts))))) {
					return []any{nil, nil, nil, nil}
				} else {
					al := stringDowncase(alStr(alHead(alTail(opts))))
					if alTruthy(xaoValidModSegP(al)) {
						return xaoParseImportOptsStrict(alTail(alTail(opts)), al, hasOnly, onlyList)
					} else {
						return []any{nil, nil, nil, nil}
					}
				}
			} else if alEqual(ks, ":only") {
				if (alTruthy(hasOnly) ||
					(!pairp(alTail(opts))) ||
					(!alTruthy(xaoProperListP(alHead(alTail(opts))))) ||
					(!alTruthy(xaoAllSymsNoSlashP(alHead(alTail(opts)))))) {
					return []any{nil, nil, nil, nil}
				} else {
					return xaoParseImportOptsStrict(alTail(alTail(opts)), alias, true, alHead(alTail(opts)))
				}
			} else {
				return []any{nil, nil, nil, nil}
			}
		}
	}
}

// Extend the lexical shadow map with any unqualified names brought into scope by an (import ...) form.
func xaoApplyImportShadow(impForm any, modExps XaoModExports, shadow XaoShadowSet) XaoShadowSet {
	if (!(pairp(impForm) &&
		alEq(alHead(impForm), alSym("import")) &&
		pairp(alTail(impForm)) &&
		symbolp(alHead(alTail(impForm))))) {
		return shadow
	} else {
		mname := stringDowncase(alStr(alHead(alTail(impForm))))
		opts := func() any { if alTruthy(xaoProperListP(alTail(alTail(impForm)))) { return xaoParseImportOptsStrict(alTail(alTail(impForm)), nil, nil, nil) }; return []any{nil, nil, nil, nil} }()
		optsOk := alAt(opts, 0)
		alias := alAt(opts, 1)
		hasOnly := alAt(opts, 2)
		onlyList := alAt(opts, 3)
		if (optsOk == nil) {
			return shadow
		} else if (!(alias == nil)) {
			return shadow
		} else if alTruthy(hasOnly) {
			return xaoAppendOnlySyms(onlyList, alGet(modExps, mname), shadow)
		} else {
			emap := alGet(modExps, mname)
			if (emap == nil) {
				return shadow
			} else {
				return xaoShadowMergePreserveVal(shadow, emap)
			}
		}
	}
}

// Apply all (import ...) forms inside a module body to build its effective shadow map.
func xaoApplyImportsInBody(body []any, modExps XaoModExports, shadow XaoShadowSet) XaoShadowSet {
	if (body == nil) {
		return shadow
	} else {
		f := alHead(body)
		if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xaoApplyImportsInBody(alTail(body), modExps, xaoApplyImportShadow(f, modExps, shadow))
		} else {
			return xaoApplyImportsInBody(alTail(body), modExps, shadow)
		}
	}
}

// True when some used step names a law that is not a built-in (user-supplied, unchecked).
// Verified counts carry custom-law defuns as 1000000 each; decoded in xao-optimize-program-cert-ex.
func xaoAnyCustomNameP(names XaoStrList, bmap XaoSymSet) bool {
	if (names == nil) {
		return nil
	} else if (!(alHas(bmap, alSym(alHead(names))))) {
		return true
	} else {
		return xaoAnyCustomNameP(alTail(names), bmap)
	}
}

// Return true if any proof certificate in a function's body used a non-built-in custom law.
func xaoCertsUseCustomP(certs []any, bmap XaoSymSet) bool {
	lnames, _snames := xaoPcertListCollectRules(certs, nil, nil)
	return xaoAnyCustomNameP(lnames, bmap)
}

// Filter a shadow map to ONLY symbols that Lean cert validation/proof emission can ever consult
// (the 34 ops in xao-cert-op-info plus list/let/let*/t/__xa_nil_sym and any builtin/law ops).
// Avoids copying O(N_defuns) top-shadow entries inside every cert record across pmap-vec workers!
func xaoCertShadowKeys() []any {
	return []any{
		alSym("+"),
		alSym("-"),
		alSym("*"),
		alSym("fx+"),
		alSym("fx-"),
		alSym("fx*"),
		alSym("fxand"),
		alSym("fxor"),
		alSym("fxxor"),
		alSym("fxshl"),
		alSym("fxshr"),
		alSym("fx<"),
		alSym("fx>"),
		alSym("fx<="),
		alSym("fx>="),
		alSym("fx="),
		alSym("<"),
		alSym(">"),
		alSym("<="),
		alSym(">="),
		alSym("="),
		alSym("equal"),
		alSym("not"),
		alSym("null"),
		alSym("pairp"),
		alSym("numberp"),
		alSym("car"),
		alSym("cdr"),
		alSym("reverse"),
		alSym("cons"),
		alSym("append"),
		alSym("and"),
		alSym("or"),
		alSym("if"),
		alSym("list"),
		alSym("let"),
		alSym("let*"),
		true,
		alSym("__xa_nil_sym"),
		alSym("/"),
		alSym("mod"),
		alSym("eq"),
		alSym("stringp"),
		alSym("symbolp"),
		alSym("vecp"),
		alSym("mapp"),
		alSym("pidp"),
		alSym("f64p"),
		alSym("f32-vecp"),
		alSym("f64-vecp"),
		alSym("i32-vecp"),
		alSym("u8-vecp"),
		alSym("len"),
		alSym("length"),
		alSym("string-length"),
		alSym("vec-len"),
		alSym("map-len"),
		alSym("char-code"),
		alSym("vec"),
		alSym("quote"),
		alSym("lambda"),
		alSym("progn"),
	}
}

// Retain only keys from `ks` that appear in shadow map `sh` when building a minimal certificate shadow map,
// carrying each key's kind (`t` value binding vs `'type`) across unchanged.
func xaoNarrowCertShadowLoop(ks []any, sh XaoShadowSet, acc XaoUniqShadowSet) XaoUniqShadowSet {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if alHas(sh, k) {
			return xaoNarrowCertShadowLoop(alTail(ks), sh, alPut(acc, k, alMapGetOr(sh, k, true)))
		} else {
			return xaoNarrowCertShadowLoop(alTail(ks), sh, acc)
		}
	}
}

// Project a scope's shadow map onto the fixed set of certificate-relevant operator names so Lean proof certificates stay compact.
func xaoNarrowCertShadow(sh any) XaoShadowSet {
	if ((sh == nil) || (alLen(sh) == 0)) {
		return map[any]any{}
	} else {
		return xaoNarrowCertShadowLoop(xaoCertShadowKeys(), sh, map[any]any{})
	}
}

// Check whether an already-split return base type names a user-defined struct, ADT, or type parameter.
// local
func xaoUserStructBaseWithP(base any, _tpset any) bool {
	if ((base == nil) || alTruthy(xaoFlFormP(base))) {
		return nil
	} else if alTruthy(xaoSymBangP(base)) {
		return nil
	} else if symbolp(base) {
		return (!alTruthy(xaoBuiltinTypeNameP(stringDowncase(alStr(base)))))
	} else if (pairp(base) && symbolp(alHead(base))) {
		hs := stringDowncase(alStr(alHead(base)))
		return (alEqual(hs, "struct") || (!alTruthy(xaoBuiltinTypeCtorP(hs))))
	} else {
		return nil
	}
}

// Check whether an already-split return base type names a user-defined struct, ADT, or type parameter.
func xaoUserStructBaseP(base any) bool {
	return xaoUserStructBaseWithP(base, nil)
}

// Pure per-defun optimizer with `(type ...)` alias map `aliases`, returning (values opt-form dcnt rcnt vcnt crecs-list).
func xaoOptOneDefunFormA(f any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, requireLeanCert any, bmap any, aliases any) (any, any, any, any, any) {
	kw := nth(0, f)
	fhdr := nth(1, f)
	fname := xaoFnHdrName(fhdr)
	tpset := xaoTparamsSet(xaoFnHdrTparams(fhdr), map[any]any{})
	epset := xaoEparamsSet(xaoFnHdrEparams(fhdr), map[any]any{})
	tctx := xaoMakeTctxFull(epset, xaoEnvAl(aliases), tpset)
	params := nth(2, f)
	rest := alTail(alTail(alTail(f)))
	pok, _fps, _rp := xaoParseParamsWith(params, true, true, tpset, tctx)
	if (pok == nil) {
		return f, 1, 0, 0, nil
	} else {
		prefix, body := xaoSplitDefPartsWith(rest, epset)
		rawret := xaoPrefixRetType(prefix)
		rbase := func() any { if (rawret == nil) { return nil }; return alHead(xaoSplitRetRefinementWithCtx(rawret, tpset, tctx, topShadow)) }()
		rok := alOr((rawret == nil), func() any { return xaoTypeExprPWithEff(rbase, tpset, tctx, true) })
		if (rok == nil) {
			return f, 1, 0, 0, nil
		} else {
			allowBig := xaoUserStructBaseWithP(rbase, tpset)
			psh, piv0 := xaoSplitParamInfo(params, topShadow, map[any]any{}, allowBig)
			setqVars := xaoCollectSetqVarsList(body, nil)
			hasSetq := (!(setqVars == nil))
			piv := func() any { if alTruthy(hasSetq) { return xaoIntvarsDelMutSyms(setqVars, piv0) }; return piv0 }()
			obody0, ok, chg0, bodyCerts0 := func() any {
	rootK := xaoDefRootClass(fhdr, prefix, body)
	if (rootK == nil) {
		return xaoOptExprList(
			body,
			laws,
			maxIters,
			nodeCap,
			impureFns,
			psh,
			piv,
			hasSetq,
			tctx,
			nil,
			nil,
			true,
			nil,
		)
	} else {
		return xaoOptRootBody(alHead(body), laws, maxIters, nodeCap, impureFns, psh, piv, hasSetq, tctx, rootK)
	}
}()
			obody := func() any { if alTruthy(chg0) { return xaoDefBodyKeepHeader(prefix, body, obody0) }; return obody0 }()
			chg := alAnd(chg0, func() any { return (alEq(obody, obody0) || (!(alEqual(obody, body)))) })
			bodyCerts := func() any {
				if alEq(obody, obody0) {
					return bodyCerts0
				} else if alEq(obody, body) {
					return nil
				} else {
					return alCons(nil, alTail(bodyCerts0))
				}
			}()
			certPsh := func() any { if (alTruthy(requireLeanCert) && alTruthy(chg)) { return xaoNarrowCertShadow(psh) }; return nil }()
			lawMap := func() any { if (alTruthy(requireLeanCert) && alTruthy(chg)) { return alAt(xaoEnsureLawIndex(laws), 4) }; return nil }()
			revertP := alAnd(
				requireLeanCert,
				func() any {
					return alAnd(
						chg,
						func() any {
							return (!alTruthy(xaoDefunCertifiablePCtx(
								params,
								allowBig,
								body,
								obody,
								bodyCerts,
								chg,
								ok,
								certPsh,
								piv,
								lawMap,
								bmap,
								tctx,
							)))
						},
					)
				},
			)
			useObody := func() any { if alTruthy(revertP) { return body }; return obody }()
			useCerts := func() any { if alTruthy(revertP) { return nil }; return bodyCerts }()
			useChg := func() any { if alTruthy(revertP) { return nil }; return chg }()
			useOk := func() any { if alTruthy(revertP) { return true }; return ok }()
			nf := func() any { if (alTruthy(revertP) || (chg == nil)) { return f }; return alCons(kw, alCons(fhdr, alCons(params, xaoAppendFast(prefix, useObody)))) }()
			nrcnt := func() any { if alTruthy(useChg) { return 1 }; return 0 }()
			customP := alAnd(
				useChg,
				func() any {
					return alAnd(useOk, func() any { return xaoCertsUseCustomP(bodyCerts, bmap) })
				},
			)
			nvcnt := func() any {
				if (!(alTruthy(useChg) && alTruthy(useOk))) {
					return 0
				} else if alTruthy(customP) {
					return 1000000
				} else {
					return 1
				}
			}()
			crecs := func() any { if (alTruthy(requireLeanCert) && alTruthy(useChg) && alTruthy(useOk)) { return []any{[]any{fname, params, allowBig, body, useObody, useCerts, useChg, useOk, certPsh, piv, tctx}} }; return nil }()
			return nf, 1, nrcnt, nvcnt, crecs
		}
	}
}

// Pure per-defun optimizer without pre-collected aliases.
func xaoOptOneDefunForm(f any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, requireLeanCert any, bmap any) any {
	return xaoOptOneDefunFormA(
		f,
		laws,
		maxIters,
		nodeCap,
		impureFns,
		topShadow,
		requireLeanCert,
		bmap,
		nil,
	)
}

// Optimize the `def` members of an `(impl (Trait Type) ...)` block with the per-defun optimizer, keeping every
// non-def member verbatim, and accumulate defun/rewrite/verified counts and Lean certificate records in source order.
func xaoOptImplMembersLoop(ms any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, requireLeanCert any, bmap any, aliases any, acc any, crecs any, dcnt any, rcnt any, vcnt any) (any, any, any) {
	if (ms == nil) {
		return reverse(acc), []any{dcnt, rcnt, vcnt}, reverse(crecs)
	} else {
		m := alHead(ms)
		if alTruthy(xaoOptDefunFormP(m)) {
			nm, dd, dr, dv, mcrecs := xaoOptOneDefunFormA(
	m,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	topShadow,
	requireLeanCert,
	bmap,
	aliases,
)
			return xaoOptImplMembersLoop(
				alTail(ms),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				topShadow,
				requireLeanCert,
				bmap,
				aliases,
				alCons(nm, acc),
				func() any { if (mcrecs == nil) { return crecs }; return xaoRevAppend(mcrecs, crecs) }(),
				alWrap((dcnt + dd)),
				alWrap((rcnt + dr)),
				alWrap((vcnt + dv)),
			)
		} else {
			return xaoOptImplMembersLoop(
				alTail(ms),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				topShadow,
				requireLeanCert,
				bmap,
				aliases,
				alCons(m, acc),
				crecs,
				dcnt,
				rcnt,
				vcnt,
			)
		}
	}
}

// Pure per-form optimizer with alias map `aliases`, returning (values opt-form dcnt rcnt vcnt crecs-list).
func xaoOptOneTopFormA(f any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, modExps any, requireLeanCert any, bmap any, allowPar any, aliases any) any {
	if alTruthy(xaoOptModuleFormP(f)) {
		mar := xaoCollectAndValidateAliasesWith(alTail(alTail(f)), xaoEnvAl(aliases), xaoEnvMt(aliases))
		if (alAt(mar, 0) == nil) {
			return alValues(f, xaoCountDefuns(alTail(alTail(f)), 0), 0, 0, nil)
		} else {
			modShadow := xaoShadowMerge(topShadow, xaoCollectTopShadow(alTail(alTail(f)), map[any]any{}))
			mobody, mcnts, mcrecs := xaoOptProgramLoopExA(
	alTail(alTail(f)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	modShadow,
	modExps,
	requireLeanCert,
	bmap,
	allowPar,
	xaoPackTdecls(alAt(mar, 1), alAt(mar, 2)),
)
			return alValues(alCons(alSym("module"), alCons(alHead(alTail(f)), mobody)), alAt(mcnts, 0), alAt(mcnts, 1), alAt(mcnts, 2), mcrecs)
		}
	} else if alTruthy(xaoOptImplFormP(f)) {
		implShadow := xaoShadowMerge(topShadow, xaoCollectTopShadow(alTail(alTail(f)), map[any]any{}))
		ibody, icnts, icrecs := xaoOptImplMembersLoop(
	alTail(alTail(f)),
	laws,
	maxIters,
	nodeCap,
	impureFns,
	implShadow,
	requireLeanCert,
	bmap,
	aliases,
	nil,
	nil,
	0,
	0,
	0,
)
		return alValues(alCons(alSym("impl"), alCons(alHead(alTail(f)), ibody)), alAt(icnts, 0), alAt(icnts, 1), alAt(icnts, 2), icrecs)
	} else if alTruthy(xaoOptDefunFormP(f)) {
		return xaoOptOneDefunFormA(
			f,
			laws,
			maxIters,
			nodeCap,
			impureFns,
			topShadow,
			requireLeanCert,
			bmap,
			aliases,
		)
	} else {
		return alValues(f, 0, 0, 0, nil)
	}
}

// Pure per-form optimizer returning (values opt-form dcnt rcnt vcnt crecs-list)
func xaoOptOneTopForm(f any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, modExps any, requireLeanCert any, bmap any, allowPar any) any {
	return xaoOptOneTopFormA(
		f,
		laws,
		maxIters,
		nodeCap,
		impureFns,
		topShadow,
		modExps,
		requireLeanCert,
		bmap,
		allowPar,
		nil,
	)
}

// Packed single-form task wrapper returning (vec opt-form dcnt rcnt vcnt crecs-list)
func xaoOptOneFormTask(f any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, requireLeanCert any, bmap any) any {
	nf, dd, dr, dv, fcrecs := xaoOptOneTopFormA(
	f,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	topShadow,
	map[any]any{},
	requireLeanCert,
	bmap,
	nil,
	nil,
)
	return []any{nf, dd, dr, dv, fcrecs}
}

// Sequential program loop with alias map `aliases`, returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs).
func xaoOptProgramSeqLoopMA(forms any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, modExps any, requireLeanCert any, bmap any, allowPar any, aliases any, acc any, crecs any, dcnt any, rcnt any, vcnt any) (any, any, any) {
	if (forms == nil) {
		return reverse(acc), []any{dcnt, rcnt, vcnt}, reverse(crecs)
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			nshadow := xaoApplyImportShadow(f, modExps, topShadow)
			return xaoOptProgramSeqLoopMA(
				alTail(forms),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				nshadow,
				modExps,
				requireLeanCert,
				bmap,
				allowPar,
				aliases,
				alCons(f, acc),
				crecs,
				dcnt,
				rcnt,
				vcnt,
			)
		} else {
			nf, dd, dr, dv, fcrecs := xaoOptOneTopFormA(
	f,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	topShadow,
	modExps,
	requireLeanCert,
	bmap,
	allowPar,
	aliases,
)
			return xaoOptProgramSeqLoopMA(
				alTail(forms),
				laws,
				maxIters,
				nodeCap,
				impureFns,
				topShadow,
				modExps,
				requireLeanCert,
				bmap,
				allowPar,
				aliases,
				alCons(nf, acc),
				func() any { if (fcrecs == nil) { return crecs }; return xaoRevAppend(fcrecs, crecs) }(),
				alWrap((dcnt + dd)),
				alWrap((rcnt + dr)),
				alWrap((vcnt + dv)),
			)
		}
	}
}

// Sequential program loop returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs)
func xaoOptProgramSeqLoopM(forms any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, modExps any, requireLeanCert any, bmap any, allowPar any, acc any, crecs any, dcnt any, rcnt any, vcnt any) any {
	return xaoOptProgramSeqLoopMA(
		forms,
		laws,
		maxIters,
		nodeCap,
		impureFns,
		topShadow,
		modExps,
		requireLeanCert,
		bmap,
		allowPar,
		nil,
		acc,
		crecs,
		dcnt,
		rcnt,
		vcnt,
	)
}

// Sequential whole-program optimization driver collecting in-file module exports and type declarations first.
func xaoOptProgramSeqLoop(forms any, laws any, maxIters any, nodeCap any, impureFns any, topShadow any, requireLeanCert any, bmap any, allowPar any, acc any, crecs any, dcnt any, rcnt any, vcnt any) (any, any, any) {
	ar := xaoCollectAndValidateAliasesWith(forms, map[any]any{}, map[any]any{})
	if (alAt(ar, 0) == nil) {
		return forms, []any{xaoCountDefuns(forms, 0), 0, 0}, nil
	} else {
		return xaoOptProgramSeqLoopMA(
			forms,
			xaoEnsureLawIndex(laws),
			maxIters,
			nodeCap,
			impureFns,
			topShadow,
			xaoCollectModExports(forms, map[any]any{}),
			requireLeanCert,
			bmap,
			allowPar,
			xaoPackTdecls(alAt(ar, 1), alAt(ar, 2)),
			acc,
			crecs,
			dcnt,
			rcnt,
			vcnt,
		)
	}
}

// Pre-tag each top-level form with its effective shadow map across sequential (import ...) forms
func xaoPairFormsWithShadow(forms any, shadow any, modExps any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			nshadow := xaoApplyImportShadow(f, modExps, shadow)
			return xaoPairFormsWithShadow(alTail(forms), nshadow, modExps, alCons(alCons(shadow, f), acc))
		} else {
			return xaoPairFormsWithShadow(alTail(forms), shadow, modExps, alCons(alCons(shadow, f), acc))
		}
	}
}

// Optimize a chunk of shadow-tagged top-level forms sequentially under `aliases` and accumulate counts and proof records.
func xaoOptPformsSeqLoopA(pforms any, laws any, maxIters any, nodeCap any, impureFns any, modExps any, requireLeanCert any, bmap any, aliases any, acc any, crecs any, dcnt any, rcnt any, vcnt any) (any, any, any) {
	if (pforms == nil) {
		return reverse(acc), []any{dcnt, rcnt, vcnt}, reverse(crecs)
	} else {
		pf := alHead(pforms)
		fshadow := alHead(pf)
		f := alTail(pf)
		nf, dd, dr, dv, fcrecs := xaoOptOneTopFormA(
	f,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	fshadow,
	modExps,
	requireLeanCert,
	bmap,
	nil,
	aliases,
)
		return xaoOptPformsSeqLoopA(
			alTail(pforms),
			laws,
			maxIters,
			nodeCap,
			impureFns,
			modExps,
			requireLeanCert,
			bmap,
			aliases,
			alCons(nf, acc),
			func() any { if (fcrecs == nil) { return crecs }; return xaoRevAppend(fcrecs, crecs) }(),
			alWrap((dcnt + dd)),
			alWrap((rcnt + dr)),
			alWrap((vcnt + dv)),
		)
	}
}

// Worker entrypoint optimizing one AST-weighted chunk of top-level forms under `aliases` for pmap-vec parallel execution.
func xaoOptProgramChunkA(pforms any, laws any, maxIters any, nodeCap any, impureFns any, modExps any, requireLeanCert any, bmap any, aliases any) any {
	oforms, cnts, crecs := xaoOptPformsSeqLoopA(
	pforms,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	modExps,
	requireLeanCert,
	bmap,
	aliases,
	nil,
	nil,
	0,
	0,
	0,
)
	return []any{oforms, cnts, crecs}
}

// Worker entrypoint optimizing one AST-weighted chunk of top-level forms without pre-collected aliases.
func xaoOptProgramChunk(pforms any, laws any, maxIters any, nodeCap any, impureFns any, modExps any, requireLeanCert any, bmap any) any {
	return xaoOptProgramChunkA(
		pforms,
		laws,
		maxIters,
		nodeCap,
		impureFns,
		modExps,
		requireLeanCert,
		bmap,
		nil,
	)
}

// AST-weighted 4-chunk deterministic splitter for balanced 4-core pmap-vec dispatch
// Estimate optimization work weight for a top-level form using its AST size (defuns, modules and impls weighted, others 1).
func xaoFormOptWeight(f any) int64 {
	if (pairp(f) &&
		(alTruthy(xaoDefunHeadP(alHead(f))) ||
			alEq(alHead(f), alSym("module")) ||
			alEq(alHead(f), alSym("impl")))) {
		return alWrap((xaoAstSize(f) + 1))
	} else {
		return 1
	}
}

// Annotate each item with its integer optimization weight using a checked weight function and sum the total weight.
func xaoWeighItemsLoop[A any](items []A, weightFn func(A) int64, tot int64, acc []struct{ Head int64; Tail A }) (int64, []struct{ Head int64; Tail A }) {
	if (items == nil) {
		return tot, reverse(acc)
	} else {
		it := alHead(items)
		w := weightFn(it)
		return xaoWeighItemsLoop(alTail(items), weightFn, alWrap((tot + w)), alCons(alCons(w, it), acc))
	}
}

// Strip weight prefixes from a list of weighted items.
func xaoUnwrapWformsLoop[A any, B any](wforms []struct{ Head A; Tail B }, acc []B) []B {
	if (wforms == nil) {
		return reverse(acc)
	} else {
		return xaoUnwrapWformsLoop(alTail(wforms), alCons(alTail(alHead(wforms)), acc))
	}
}

// Greedily slice a prefix of weighted items closest to a target weight budget.
func xaoTakeWeightChunk[A any](wforms []struct{ Head int64; Tail A }, target int64, curW int64, acc []A) ([]A, []struct{ Head int64; Tail A }, int64) {
	if (wforms == nil) {
		return reverse(acc), nil, curW
	} else {
		item := alHead(wforms)
		w := alHead(item)
		f := alTail(item)
		nw := alWrap((curW + w))
		if ((!(acc == nil)) && (nw > target) && (alWrap((nw - target)) > alWrap((target - curW)))) {
			return reverse(acc), wforms, curW
		} else {
			return xaoTakeWeightChunk(alTail(wforms), target, nw, alCons(f, acc))
		}
	}
}

// Partition items into 4 weight-balanced deterministic chunks using a checked weight function.
func xaoSplit4ChunksBy[A any](items []A, weightFn func(A) int64) [][]A {
	tot, wforms0 := xaoWeighItemsLoop(items, weightFn, 0, nil)
	t0 := alDiv(tot, 4)
	ch0, rem1, w0 := xaoTakeWeightChunk(wforms0, t0, 0, nil)
	remw1 := alWrap((tot - w0))
	t1 := alDiv(remw1, 3)
	ch1, rem2, w1 := xaoTakeWeightChunk(rem1, t1, 0, nil)
	remw2 := alWrap((remw1 - w1))
	t2 := alDiv(remw2, 2)
	ch2, rem3, _w2 := xaoTakeWeightChunk(rem2, t2, 0, nil)
	ch3 := xaoUnwrapWformsLoop(rem3, nil)
	return []any{ch0, ch1, ch2, ch3}
}

// Partition shadow-tagged top-level forms into 4 AST-balanced deterministic chunks for 4-core pmap-vec optimization.
func xaoSplit4Chunks(pforms []struct{ Head XaoShadowSet; Tail any }) [][]struct{ Head XaoShadowSet; Tail any } {
	return xaoSplit4ChunksBy(
		pforms,
		func(pf any) any {
			return xaoFormOptWeight(alTail(pf))
		},
	)
}

// Run a checked worker function across a vector of work chunks in parallel via pmap-vec.
func xaoPmapChunks[A any, B any](worker func(A) B, chunks []A) []B {
	return pmapVec(worker, chunks)
}

// Reassemble optimized forms, rewrite/verification counts, and Lean cert records from 4 parallel chunks in exact order.
func xaoMergeChunkResults(res [][]any) ([]any, []any, [][]any) {
	r0 := alAt(res, 0)
	r1 := alAt(res, 1)
	r2 := alAt(res, 2)
	r3 := alAt(res, 3)
	c0 := alAt(r0, 1)
	c1 := alAt(r1, 1)
	c2 := alAt(r2, 1)
	c3 := alAt(r3, 1)
	dcnt := alWrap((alWrap((alAt(c0, 0) + alAt(c1, 0))) + alWrap((alAt(c2, 0) + alAt(c3, 0)))))
	rcnt := alWrap((alWrap((alAt(c0, 1) + alAt(c1, 1))) + alWrap((alAt(c2, 1) + alAt(c3, 1)))))
	vcnt := alWrap((alWrap((alAt(c0, 2) + alAt(c1, 2))) + alWrap((alAt(c2, 2) + alAt(c3, 2)))))
	oforms := xaoAppendFast(alAt(r0, 0), xaoAppendFast(alAt(r1, 0), xaoAppendFast(alAt(r2, 0), alAt(r3, 0))))
	crecs := xaoAppendFast(alAt(r0, 2), xaoAppendFast(alAt(r1, 2), xaoAppendFast(alAt(r2, 2), alAt(r3, 2))))
	return oforms, []any{dcnt, rcnt, vcnt}, crecs
}

// Detect whether a program contains any top-level `import` form so parallel chunking knows whether per-form import shadowing must be precomputed.
func xaoHasTopImportP(forms []any) bool {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) && alEq(alHead(alHead(forms)), alSym("import"))) {
		return true
	} else {
		return xaoHasTopImportP(alTail(forms))
	}
}

// Optimize one chunk of top-level forms sharing a uniform `top-shadow` map and `aliases`.
func xaoOptFormsChunkUniformA(forms []any, laws any, maxIters int64, nodeCap int64, impureFns any, topShadow XaoShadowSet, modExps XaoModExports, requireLeanCert bool, bmap XaoSymSet, aliases any) []any {
	oforms, cnts, crecs := xaoOptProgramSeqLoopMA(
	forms,
	laws,
	maxIters,
	nodeCap,
	impureFns,
	topShadow,
	modExps,
	requireLeanCert,
	bmap,
	nil,
	aliases,
	nil,
	nil,
	0,
	0,
	0,
)
	return []any{oforms, cnts, crecs}
}

// Optimize one chunk of top-level forms sharing a uniform `top-shadow` map without pre-collected aliases.
func xaoOptFormsChunkUniform(forms []any, laws any, maxIters int64, nodeCap int64, impureFns any, topShadow XaoShadowSet, modExps XaoModExports, requireLeanCert bool, bmap XaoSymSet) []any {
	return xaoOptFormsChunkUniformA(
		forms,
		laws,
		maxIters,
		nodeCap,
		impureFns,
		topShadow,
		modExps,
		requireLeanCert,
		bmap,
		nil,
	)
}

// Partition plain top-level forms into 4 weight-balanced chunks for parallel optimization via `pmap-vec`.
func xaoSplit4ChunksPlain(forms []any) [][]any {
	return xaoSplit4ChunksBy(forms, xaoFormOptWeight)
}

// Whole-program optimizer with alias map `aliases`, returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs).
func xaoOptProgramLoopExA(forms []any, laws any, maxIters int64, nodeCap int64, impureFns any, topShadow XaoShadowSet, modExps XaoModExports, requireLeanCert bool, bmap XaoSymSet, allowPar bool, aliases any) any {
	if ((allowPar == nil) || (xaoProperListLen(forms) < 8)) {
		return xaoOptProgramSeqLoopMA(
			forms,
			laws,
			maxIters,
			nodeCap,
			impureFns,
			topShadow,
			modExps,
			requireLeanCert,
			bmap,
			allowPar,
			aliases,
			nil,
			nil,
			0,
			0,
			0,
		)
	} else if alTruthy(xaoHasTopImportP(forms)) {
		__th_1 := nil
		__th_2 := xaoPairFormsWithShadow(forms, topShadow, modExps, __th_1)
		__th_3 := xaoSplit4Chunks(__th_2)
		__th_4 := xaoPmapChunks(
			func(ch any) any {
				return xaoOptProgramChunkA(
					ch,
					laws,
					maxIters,
					nodeCap,
					impureFns,
					modExps,
					requireLeanCert,
					bmap,
					aliases,
				)
			},
			__th_3,
		)
		return xaoMergeChunkResults(__th_4)
	} else {
		__th_1 := forms
		__th_2 := xaoSplit4ChunksPlain(__th_1)
		__th_3 := xaoPmapChunks(
			func(ch any) any {
				return xaoOptFormsChunkUniformA(
					ch,
					laws,
					maxIters,
					nodeCap,
					impureFns,
					topShadow,
					modExps,
					requireLeanCert,
					bmap,
					aliases,
				)
			},
			__th_2,
		)
		return xaoMergeChunkResults(__th_3)
	}
}

// Whole-program optimizer without pre-collected aliases, returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs).
func xaoOptProgramLoopEx(forms []any, laws any, maxIters int64, nodeCap int64, impureFns any, topShadow XaoShadowSet, modExps XaoModExports, requireLeanCert bool, bmap XaoSymSet, allowPar bool) any {
	return xaoOptProgramLoopExA(
		forms,
		laws,
		maxIters,
		nodeCap,
		impureFns,
		topShadow,
		modExps,
		requireLeanCert,
		bmap,
		allowPar,
		nil,
	)
}

// Top-level program optimization loop with module-export and type-declaration resolution and parallel dispatch enabled.
func xaoOptProgramLoop(forms []any, laws any, maxIters int64, nodeCap int64, impureFns any, topShadow XaoShadowSet, requireLeanCert bool, bmap XaoSymSet) (any, any, any) {
	ar := xaoCollectAndValidateAliasesWith(forms, map[any]any{}, map[any]any{})
	if (alAt(ar, 0) == nil) {
		return forms, []any{xaoCountDefuns(forms, 0), 0, 0}, nil
	} else {
		return xaoOptProgramLoopExA(
			forms,
			laws,
			maxIters,
			nodeCap,
			impureFns,
			topShadow,
			xaoCollectModExports(forms, map[any]any{}),
			requireLeanCert,
			bmap,
			true,
			xaoPackTdecls(alAt(ar, 1), alAt(ar, 2)),
		)
	}
}

// Optimize a whole program under an initial `top-shadow`, `mod-exps`, and pre-resolved external `mod-tdecls` table.
// local
func xaoOptimizeProgramCertWithShadowExT(forms []any, laws any, maxIters int64, nodeCap int64, requireLeanCert bool, topShadow XaoShadowSet, modExps XaoModExports, modTdecls any) (any, any, any) {
	origNodes := xaoProgAstSize(forms)
	ar := xaoCollectAndValidateAliasesWith(
		forms,
		map[any]any{},
		func() any { if (modTdecls == nil) { return map[any]any{} }; return modTdecls }(),
	)
	if (alAt(ar, 0) == nil) {
		return forms, []any{xaoCountDefuns(forms, 0), 0, 0, origNodes, origNodes, 0}, nil
	} else {
		aliases := xaoPackTdecls(alAt(ar, 1), alAt(ar, 2))
		impureFns := xaoFindImpureDefunsWith(forms, aliases)
		lawIdx := xaoEnsureLawIndex(laws)
		bmap := xaoBuiltinLawNamesMap()
		oforms, cnts, crecs := xaoOptProgramLoopExA(
	forms,
	lawIdx,
	maxIters,
	nodeCap,
	impureFns,
	topShadow,
	modExps,
	requireLeanCert,
	bmap,
	true,
	aliases,
)
		rcnt := alAt(cnts, 1)
		optNodes := func() any { if (rcnt == 0) { return origNodes }; return xaoProgAstSize(oforms) }()
		return oforms, []any{
			alAt(cnts, 0),
			rcnt,
			alMod(alAt(cnts, 2), 1000000),
			origNodes,
			optNodes,
			alDiv(alAt(cnts, 2), 1000000),
		}, crecs
	}
}

// Optimize a whole program under an initial `top-shadow` map and return rewritten forms, node/rewrite statistics, and Lean certificate records.
func xaoOptimizeProgramCertWithShadowEx(forms []any, laws any, maxIters int64, nodeCap int64, requireLeanCert bool, topShadow XaoShadowSet, modExps XaoModExports) any {
	return xaoOptimizeProgramCertWithShadowExT(
		forms,
		laws,
		maxIters,
		nodeCap,
		requireLeanCert,
		topShadow,
		modExps,
		map[any]any{},
	)
}

// Optimize a whole program under a given `top-shadow` map while computing in-file module exports on demand.
func xaoOptimizeProgramCertWithShadow(forms []any, laws any, maxIters int64, nodeCap int64, requireLeanCert bool, topShadow XaoShadowSet) any {
	return xaoOptimizeProgramCertWithShadowEx(
		forms,
		laws,
		maxIters,
		nodeCap,
		requireLeanCert,
		topShadow,
		xaoCollectModExports(forms, map[any]any{}),
	)
}

// Run whole-program optimization with impurity/shadow analysis, decoding verified vs unverified-custom rewrite counts.
func xaoOptimizeProgramCertEx(forms any, laws any, maxIters any, nodeCap any, requireLeanCert any) any {
	return xaoOptimizeProgramCertWithShadow(
		forms,
		laws,
		maxIters,
		nodeCap,
		requireLeanCert,
		xaoCollectTopShadow(forms, map[any]any{}),
	)
}

// Optimize a program while enforcing Lean 4 certificateability (reverting uncertifiable rewrites).
func xaoOptimizeProgramCert(forms any, laws any, maxIters any, nodeCap any) any {
	return xaoOptimizeProgramCertEx(forms, laws, maxIters, nodeCap, true)
}

// Optimize a program without requiring Lean 4 certificate emission, returning forms and summary counts.
func xaoOptimizeProgram(forms any, laws any, maxIters any, nodeCap any) (any, any, any, any, any, any) {
	oforms, sv, _crecs := xaoOptimizeProgramCertEx(forms, laws, maxIters, nodeCap, nil)
	return oforms, alAt(sv, 0), alAt(sv, 1), alAt(sv, 2), alAt(sv, 3), alAt(sv, 4)
}

// Search byte strings with the native scanner rather than walking candidate offsets in Alien.
func xaoStrContainsP(hay string, needle string) bool {
	return ((alLen(needle) == 0) || (stringFind(hay, needle, 0) >= 0))
}

// Test a literal prefix without slicing or walking its bytes in Alien.
func xaoStrStartsWithP(s string, pfx string) bool {
	return stringEqAt(s, 0, pfx)
}

// Concatenate certificate fragments with the native separator-aware builder.
func xaoJoin(items XaoStrList, sep string) string {
	return stringJoin(items, sep)
}

// Identify Lean 4 reserved keywords and forbidden proof tokens (sorry, axiom, native_decide) for identifier escaping.
func xaoLeanKeywordP(s any) any {
	return (alEqual(s, "def") ||
		alEqual(s, "end") ||
		alEqual(s, "if") ||
		alEqual(s, "then") ||
		alEqual(s, "else") ||
		alEqual(s, "match") ||
		alEqual(s, "with") ||
		alEqual(s, "let") ||
		alEqual(s, "in") ||
		alEqual(s, "do") ||
		alEqual(s, "fun") ||
		alEqual(s, "by") ||
		alEqual(s, "where") ||
		alEqual(s, "import") ||
		alEqual(s, "namespace") ||
		alEqual(s, "theorem") ||
		alEqual(s, "lemma") ||
		alEqual(s, "inductive") ||
		alEqual(s, "structure") ||
		alEqual(s, "class") ||
		alEqual(s, "instance") ||
		alEqual(s, "return") ||
		alEqual(s, "for") ||
		alEqual(s, "partial") ||
		alEqual(s, "mutual") ||
		alEqual(s, "open") ||
		alEqual(s, "variable") ||
		alEqual(s, "section") ||
		alEqual(s, "private") ||
		alEqual(s, "protected") ||
		alEqual(s, "abbrev") ||
		alEqual(s, "axiom") ||
		alEqual(s, "opaque") ||
		alEqual(s, "example") ||
		alEqual(s, "have") ||
		alEqual(s, "show") ||
		alEqual(s, "from") ||
		alEqual(s, "calc") ||
		alEqual(s, "try") ||
		alEqual(s, "deriving") ||
		alEqual(s, "extends") ||
		alEqual(s, "true") ||
		alEqual(s, "false") ||
		alEqual(s, "type") ||
		alEqual(s, "prop") ||
		alEqual(s, "at") ||
		alEqual(s, "of") ||
		alEqual(s, "to") ||
		alEqual(s, "is") ||
		alEqual(s, "as") ||
		alEqual(s, "noncomputable") ||
		alEqual(s, "forall") ||
		alEqual(s, "exists") ||
		alEqual(s, "sorry") ||
		alEqual(s, "admit") ||
		alEqual(s, "sorryAx") ||
		alEqual(s, "unsafe") ||
		alEqual(s, "extern") ||
		alEqual(s, "implemented_by") ||
		alEqual(s, "native_decide"))
}

// Check whether a byte is valid in an ASCII Lean 4 identifier (letter, digit, or underscore).
func xaoLeanIdentCharP(c any) any {
	return (((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90)) || ((c >= 48) && (c <= 57)) || (c == 95))
}

// Map non-identifier Alien symbol punctuation to readable, injective Lean 4 identifier suffixes.
func xaoLeanSanChar(c any) any {
	if (c == 45) {
		return "_"
	} else if (c == 63) {
		return "_p"
	} else if (c == 33) {
		return "_bang"
	} else if (c == 43) {
		return "_plus"
	} else if (c == 42) {
		return "_star"
	} else if (c == 47) {
		return "_slash"
	} else if (c == 61) {
		return "_eq"
	} else if (c == 60) {
		return "_lt"
	} else if (c == 62) {
		return "_gt"
	} else {
		return alCat("_c", alStr(c), "_")
	}
}

// Sanitize every character of an Alien symbol into valid Lean 4 identifier syntax.
func xaoLeanSanLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (start == 0)) {
			return s
		} else {
			acc1 := func() any { if (start < n) { return alCons(alSub(s, start, n), acc) }; return acc }()
			return bytesConcat(reverse(acc1))
		}
	} else {
		c := alAt(s, i)
		if alTruthy(xaoLeanIdentCharP(c)) {
			return xaoLeanSanLoop(s, alWrap((i + 1)), n, start, acc)
		} else {
			acc1 := func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }()
			return xaoLeanSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xaoLeanSanChar(c), acc1))
		}
	}
}

// Convert an Alien symbol into a hygienic Lean 4 identifier avoiding keywords and internal _lv_/_xa_ prefixes.
func xaoLeanIdent(sym any) any {
	raw := func() any { if symbolp(sym) { return alStr(sym) }; return sym }()
	san := xaoLeanSanLoop(raw, 0, alLen(raw), 0, nil)
	san1 := func() any { if (alLen(san) == 0) { return "v_empty" }; return san }()
	c0 := alAt(san1, 0)
	san2 := func() any { if ((c0 >= 48) && (c0 <= 57)) { return alCat("v_", san1) }; return san1 }()
	san3 := func() any {
		if (alTruthy(xaoStrStartsWithP(san2, "_lv_")) ||
			alTruthy(xaoStrStartsWithP(san2, "_hlv_")) ||
			alTruthy(xaoStrStartsWithP(san2, "_xa_"))) {
			return alCat("u", san2)
		} else {
			return san2
		}
	}()
	if alTruthy(xaoLeanKeywordP(san3)) {
		return alCat(san3, "_v")
	} else {
		return san3
	}
}

// Sanitize a built-in law name to match its theorem name (law_<name>_sound) in alien_opt_rules.lean.
func xaoLeanLawIdent(sym any) any {
	s := alStr(sym)
	return xaoLeanSanLoop(s, 0, alLen(s), 0, nil)
}

// Format an integer literal for Lean 4, parenthesizing negative values.
func xaoLeanInt(n any) any {
	if (n < 0) {
		return alCat("(", alStr(n), ")")
	} else {
		return alStr(n)
	}
}

// Escape quotes, backslashes, and control characters for Lean 4 string literals.
func xaoLeanEscLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (start == 0)) {
			return s
		} else {
			acc1 := func() any { if (start < n) { return alCons(alSub(s, start, n), acc) }; return acc }()
			return bytesConcat(reverse(acc1))
		}
	} else {
		c := alAt(s, i)
		esc := func() any {
			__xar_case_k := c
			switch __xar_case_k {
			case 34:
				return "\\\""
			case 92:
				return "\\\\"
			case 10:
				return "\\n"
			case 13:
				return "\\r"
			case 9:
				return "\\t"
			default:
				return nil
			}
		}()
		if (esc == nil) {
			return xaoLeanEscLoop(s, alWrap((i + 1)), n, start, acc)
		} else {
			acc1 := func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }()
			return xaoLeanEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(esc, acc1))
		}
	}
}

// Format a string as a double-quoted Lean 4 literal.
func xaoLeanStr(s any) any {
	return alCat("\"", xaoLeanEscLoop(s, 0, alLen(s), 0, nil), "\"")
}

// Prepend a string to a list only if not already present (preserving manifest uniqueness).
func xaoAddUniqStr(s string, xs XaoStrList) XaoStrList {
	return xaoAddUniqElem(s, xs)
}

// Collect distinct law names and step rule names referenced in a rewrite step chain.
func xaoCollectStepsRules(steps any, lawsAcc any, stepsAcc any) (any, any) {
	if (steps == nil) {
		return lawsAcc, stepsAcc
	} else {
		st := alHead(steps)
		rname := nth(2, st)
		rs := alStr(rname)
		sacc1 := xaoAddUniqStr(rs, stepsAcc)
		lacc1 := func() any { if alEq(rname, alSym("const-fold")) { return lawsAcc }; return xaoAddUniqStr(rs, lawsAcc) }()
		return xaoCollectStepsRules(alTail(steps), lacc1, sacc1)
	}
}

// Collect used law and step names across a list of structured proof certificates.
func xaoPcertListCollectRules(pcs any, lawsAcc any, stepsAcc any) (any, any) {
	if (pcs == nil) {
		return lawsAcc, stepsAcc
	} else {
		l1, s1 := xaoPcertCollectRules(alHead(pcs), lawsAcc, stepsAcc)
		return xaoPcertListCollectRules(alTail(pcs), l1, s1)
	}
}

// Collect used law and step names from per-binding proof certificates.
func xaoBcertsCollectRules(bcerts any, lawsAcc any, stepsAcc any) (any, any) {
	if (bcerts == nil) {
		return lawsAcc, stepsAcc
	} else {
		bc := alHead(bcerts)
		if (bc == nil) {
			return xaoBcertsCollectRules(alTail(bcerts), lawsAcc, stepsAcc)
		} else {
			l1, s1 := xaoPcertCollectRules(alAt(bc, 3), lawsAcc, stepsAcc)
			return xaoBcertsCollectRules(alTail(bcerts), l1, s1)
		}
	}
}

// Recursively traverse a structured proof certificate (steps, let, let*, app, opaque) to list used rules.
func xaoPcertCollectRules(pc any, lawsAcc any, stepsAcc any) (any, any) {
	if (pc == nil) {
		return lawsAcc, stepsAcc
	} else {
		tag := alAt(pc, 0)
		if alEq(tag, alSym("steps")) {
			return xaoCollectStepsRules(alAt(pc, 1), lawsAcc, stepsAcc)
		} else if (alEq(tag, alSym("let*")) || alEq(tag, alSym("let"))) {
			l1, s1 := xaoBcertsCollectRules(alAt(pc, 1), lawsAcc, stepsAcc)
			return xaoPcertCollectRules(alAt(pc, 2), l1, s1)
		} else if alEq(tag, alSym("app")) {
			l1, s1 := xaoPcertListCollectRules(alAt(pc, 4), lawsAcc, stepsAcc)
			return xaoCollectStepsRules(alAt(pc, 5), l1, s1)
		} else if alEq(tag, alSym("opaque")) {
			return xaoPcertListCollectRules(alAt(pc, 1), lawsAcc, stepsAcc)
		} else {
			return lawsAcc, stepsAcc
		}
	}
}

// Aggregate all law and step names used across every certified defun record for the Lean 4 manifest.
func xaoCollectCrecsRules(crecs any, lawsAcc any, stepsAcc any) (any, any) {
	if (crecs == nil) {
		return reverse(lawsAcc), reverse(stepsAcc)
	} else {
		rec := alHead(crecs)
		l1, s1 := xaoPcertListCollectRules(alAt(rec, 5), lawsAcc, stepsAcc)
		return xaoCollectCrecsRules(alTail(crecs), l1, s1)
	}
}

// Insert the declared built-in law names into a linear lookup map.
func xaoBuiltinLawNamesMapLoop(names XaoSymList, m XaoUniqSymSet) XaoUniqSymSet {
	if (names == nil) {
		return m
	} else {
		return xaoBuiltinLawNamesMapLoop(alTail(names), alPut(m, alHead(names), true))
	}
}

// Build the membership map of kernel-certified built-in law names without recompiling the law suite.
func xaoBuiltinLawNamesMap() XaoSymSet {
	return xaoBuiltinLawNamesMapLoop(xaoBuiltinLawNames(), map[any]any{})
}

// Map each Alien operator supported by AlienOptRules to its arity and Lean 4 evaluator function name.
func xaoCertOpInfo(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("+"):
		return alCons(2, "evalAdd")
	case alSym("-"):
		return alCons(2, "evalSub")
	case alSym("*"):
		return alCons(2, "evalMul")
	case alSym("fx+"):
		return alCons(2, "evalFxAdd")
	case alSym("fx-"):
		return alCons(2, "evalFxSub")
	case alSym("fx*"):
		return alCons(2, "evalFxMul")
	case alSym("fxand"):
		return alCons(2, "evalFxAnd")
	case alSym("fxor"):
		return alCons(2, "evalFxOr")
	case alSym("fxxor"):
		return alCons(2, "evalFxXor")
	case alSym("fxshl"):
		return alCons(2, "evalFxShl")
	case alSym("fxshr"):
		return alCons(2, "evalFxShr")
	case alSym("fx<"):
		return alCons(2, "evalFxLt")
	case alSym("fx>"):
		return alCons(2, "evalFxGt")
	case alSym("fx<="):
		return alCons(2, "evalFxLe")
	case alSym("fx>="):
		return alCons(2, "evalFxGe")
	case alSym("fx="):
		return alCons(2, "evalFxEq")
	case alSym("<"):
		return alCons(2, "evalLt")
	case alSym(">"):
		return alCons(2, "evalGt")
	case alSym("<="):
		return alCons(2, "evalLe")
	case alSym(">="):
		return alCons(2, "evalGe")
	case alSym("="):
		return alCons(2, "evalNumEq")
	case alSym("equal"):
		return alCons(2, "evalEqual")
	case alSym("not"):
		return alCons(1, "evalNot")
	case alSym("null"):
		return alCons(1, "evalNull")
	case alSym("pairp"):
		return alCons(1, "evalPairp")
	case alSym("numberp"):
		return alCons(1, "evalNumberp")
	case alSym("car"):
		return alCons(1, "evalCar")
	case alSym("cdr"):
		return alCons(1, "evalCdr")
	case alSym("reverse"):
		return alCons(1, "evalReverse")
	case alSym("cons"):
		return alCons(2, "evalCons")
	case alSym("append"):
		return alCons(2, "evalAppend")
	case alSym("and"):
		return alCons(2, "evalAnd")
	case alSym("or"):
		return alCons(2, "evalOr")
	case alSym("if"):
		return alCons(3, "evalIf")
	default:
		return nil
	}
}

// Verify that every argument expression lies within the Lean 4 certificateable fragment.
func xaoCertExprListOkP(args any, vmap any, shadow any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaoCertExprOkP(alHead(args), vmap, shadow)) {
		return xaoCertExprListOkP(alTail(args), vmap, shadow)
	} else {
		return nil
	}
}

// Validate let/let* bindings for Lean 4 certificate emission while updating bound-variable and shadow maps.
func xaoCertLetBindsOkP(binds any, vmap any, shadow any, seqP any, vmapOut any, shadowOut any) (any, any, any) {
	if (binds == nil) {
		return true, vmapOut, shadowOut
	} else {
		b := alHead(binds)
		if (!(pairp(b) && alTruthy(xaoListLenEq(b, 2)))) {
			return nil, vmapOut, shadowOut
		} else {
			vs := xaoBindVarSym(b)
			if ((vs == nil) ||
				alEq(vs, alSym("__xa_nil_sym")) ||
				(!(alTruthy(xaoCertExprOkP(alHead(alTail(b)), vmap, shadow))))) {
				return nil, vmapOut, shadowOut
			} else {
				vm1 := alPut(vmapOut, vs, true)
				sh1 := alPut(shadowOut, vs, true)
				if alTruthy(seqP) {
					return xaoCertLetBindsOkP(alTail(binds), vm1, sh1, true, vm1, sh1)
				} else {
					return xaoCertLetBindsOkP(alTail(binds), vmap, shadow, nil, vm1, sh1)
				}
			}
		}
	}
}

// Check whether an expression can be faithfully translated into AlienOptRules Lean 4 terms.
func xaoCertExprOkP(expr any, vmap any, shadow any) any {
	if (expr == nil) {
		return (!(alHas(shadow, alSym("__xa_nil_sym"))))
	} else if alEq(expr, true) {
		return (!(alHas(shadow, true)))
	} else if alTruthy(xaoIntLitP(expr)) {
		return true
	} else if symbolp(expr) {
		return alHas(vmap, expr)
	} else if (!(pairp(expr) && alTruthy(xaoProperListP(expr)) && symbolp(alHead(expr)))) {
		return nil
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if ((alEq(hd, alSym("let")) || alEq(hd, alSym("let*"))) &&
			alTruthy(xaoListLenEq(expr, 3)) &&
			alTruthy(xaoProperListP(alHead(alTail(expr))))) {
			ok, vm2, sh2 := xaoCertLetBindsOkP(alHead(alTail(expr)), vmap, shadow, alEq(hd, alSym("let*")), vmap, shadow)
			return alAnd(ok, func() any { return xaoCertExprOkP(nth(2, expr), vm2, sh2) })
		} else if alHas(shadow, hd) {
			return nil
		} else if alEq(hd, alSym("list")) {
			return xaoCertExprListOkP(args, vmap, shadow)
		} else {
			info := xaoCertOpInfo(hd)
			return alAnd(
				(!(info == nil)),
				func() any {
					return alAnd(
						xaoListLenEq(args, alHead(info)),
						func() any {
							return xaoCertExprListOkP(args, vmap, shadow)
						},
					)
				},
			)
		}
	}
}

// Check that a single Lean certificate rewrite step replays cleanly at root or via valid single-argument congruence under `tctx`.
// local
func xaoCertOneStepReplaysP(sfrom any, sto any, srule any, sdir any, vmap any, shadow any, intVars any, lawMap any, tctx any) bool {
	vshadow := xaoShadowAddSyms(mapKeys(vmap), shadow)
	if alEqual(sfrom, sto) {
		return true
	} else if ((!(lawMap == nil)) &&
		alTruthy(xaoVerifyRootStepKCtx(
			sfrom,
			sto,
			srule,
			sdir,
			lawMap,
			nil,
			vshadow,
			intVars,
			alSym("untyped"),
			tctx,
		))) {
		return true
	} else if (!(pairp(sfrom) &&
		pairp(sto) &&
		symbolp(alHead(sfrom)) &&
		alEq(alHead(sfrom), alHead(sto)) &&
		alTruthy(xaoProperListP(alTail(sfrom))) &&
		alTruthy(xaoProperListP(alTail(sto))) &&
		(xaoProperListLen(alTail(sfrom)) == xaoProperListLen(alTail(sto))))) {
		return nil
	} else {
		a1 := alTail(sfrom)
		a2 := alTail(sto)
		sdiff := xaoFindSingleDiffLoop(a1, a2, nil)
		if (sdiff == nil) {
			return nil
		} else {
			didx := xaoFindDiffIdxLoop(a1, a2, 0)
			if (didx < 0) {
				return nil
			} else {
				return xaoCertOneStepReplaysP(
					nth(didx, a1),
					nth(didx, a2),
					srule,
					sdir,
					vmap,
					vshadow,
					intVars,
					lawMap,
					tctx,
				)
			}
		}
	}
}

// Verify that every step in a proof chain uses only built-in/const-fold rules, certificateable terms, and replays under `tctx`.
// local
func xaoCertStepsOkPCtx(steps any, vmap any, shadow any, intVars any, lawMap any, bmap any, tctx any) any {
	if (steps == nil) {
		return true
	} else {
		st := alHead(steps)
		sfrom := nth(0, st)
		sto := nth(1, st)
		srule := nth(2, st)
		sdir := nth(3, st)
		if ((alEq(srule, alSym("const-fold")) || alHas(bmap, srule)) &&
			alTruthy(xaoCertExprOkP(sfrom, vmap, shadow)) &&
			alTruthy(xaoCertExprOkP(sto, vmap, shadow)) &&
			((lawMap == nil) ||
				alTruthy(xaoCertOneStepReplaysP(sfrom, sto, srule, sdir, vmap, shadow, intVars, lawMap, tctx)))) {
			return xaoCertStepsOkPCtx(alTail(steps), vmap, shadow, intVars, lawMap, bmap, tctx)
		} else {
			return nil
		}
	}
}

// Verify that every step in a proof chain uses only built-in/const-fold rules and certificateable terms.
func xaoCertStepsOkP(steps any, vmap any, shadow any, bmap any) any {
	return xaoCertStepsOkPCtx(steps, vmap, shadow, nil, nil, bmap, nil)
}

// Verify per-argument proof certificates for a bottom-up optimized operator application under `tctx`.
// local
func xaoCertArgPcertsOkPCtx(origs any, opts any, pcs any, vmap any, shadow any, intVars any, lawMap any, bmap any, tctx any) any {
	if ((origs == nil) && (opts == nil) && (pcs == nil)) {
		return true
	} else if ((origs == nil) || (opts == nil) || (pcs == nil)) {
		return nil
	} else {
		if alTruthy(xaoCertPcertOkPCtx(
			alHead(origs),
			alHead(opts),
			alHead(pcs),
			vmap,
			shadow,
			intVars,
			lawMap,
			bmap,
			tctx,
		)) {
			return xaoCertArgPcertsOkPCtx(
				alTail(origs),
				alTail(opts),
				alTail(pcs),
				vmap,
				shadow,
				intVars,
				lawMap,
				bmap,
				tctx,
			)
		} else {
			return nil
		}
	}
}

// Verify per-argument proof certificates for a bottom-up optimized operator application.
func xaoCertArgPcertsOkP(origs any, opts any, pcs any, vmap any, shadow any, bmap any) any {
	return xaoCertArgPcertsOkPCtx(origs, opts, pcs, vmap, shadow, nil, nil, bmap, nil)
}

// Verify binding RHS proof certificates for a let or let* form under `tctx`, tracking `int-vars` for step replay.
// local
func xaoCertBcertsOkPCtx(bcerts any, vmap any, shadow any, evalIv any, seqP any, vmapOut any, shadowOut any, ivOut any, lawMap any, bmap any, tctx any) (any, any, any, any) {
	if (bcerts == nil) {
		return true, vmapOut, shadowOut, ivOut
	} else {
		bc := alHead(bcerts)
		if (bc == nil) {
			return nil, vmapOut, shadowOut, ivOut
		} else {
			vs := alAt(bc, 0)
			ro := alAt(bc, 1)
			rn := alAt(bc, 2)
			rp := alAt(bc, 3)
			if ((vs == nil) ||
				alEq(vs, alSym("__xa_nil_sym")) ||
				(!(alTruthy(xaoCertPcertOkPCtx(ro, rn, rp, vmap, shadow, evalIv, lawMap, bmap, tctx))))) {
				return nil, vmapOut, shadowOut, ivOut
			} else {
				vm1 := alPut(vmapOut, vs, true)
				sh1 := alPut(shadowOut, vs, true)
				blhs := alVecGetOr(bc, 4, vs)
				iv1 := func() any {
					if (evalIv == nil) {
						return ivOut
					} else if alTruthy(seqP) {
						return xaoBindUpdateIntvarsCtx([]any{blhs, rn}, shadow, evalIv, tctx)
					} else {
						return xaoBindUpdateIntvarsIntoCtx([]any{blhs, rn}, shadow, evalIv, ivOut, tctx)
					}
				}()
				if alTruthy(seqP) {
					return xaoCertBcertsOkPCtx(alTail(bcerts), vm1, sh1, iv1, true, vm1, sh1, iv1, lawMap, bmap, tctx)
				} else {
					return xaoCertBcertsOkPCtx(
						alTail(bcerts),
						vmap,
						shadow,
						evalIv,
						nil,
						vm1,
						sh1,
						iv1,
						lawMap,
						bmap,
						tctx,
					)
				}
			}
		}
	}
}

// Verify binding RHS proof certificates for a let or let* form before Lean 4 emission.
func xaoCertBcertsOkP(bcerts any, vmap any, shadow any, seqP any, vmapOut any, shadowOut any, bmap any) (any, any, any) {
	ok, vm2, sh2, _iv2 := xaoCertBcertsOkPCtx(bcerts, vmap, shadow, nil, seqP, vmapOut, shadowOut, nil, nil, bmap, nil)
	return ok, vm2, sh2
}

// Decide whether a structured proof certificate can be emitted as a complete sorry-free Lean 4 proof under `tctx`.
// local
func xaoCertPcertOkPCtx(orig any, opt any, pcert any, vmap any, shadow any, intVars any, lawMap any, bmap any, tctx any) any {
	if (pcert == nil) {
		return alAnd(alEqual(orig, opt), func() any { return xaoCertExprOkP(orig, vmap, shadow) })
	} else {
		tag := alAt(pcert, 0)
		if alEq(tag, alSym("steps")) {
			return alAnd(
				xaoCertExprOkP(orig, vmap, shadow),
				func() any {
					return alAnd(
						xaoCertExprOkP(opt, vmap, shadow),
						func() any {
							return xaoCertStepsOkPCtx(alAt(pcert, 1), vmap, shadow, intVars, lawMap, bmap, tctx)
						},
					)
				},
			)
		} else if (alEq(tag, alSym("let*")) || alEq(tag, alSym("let"))) {
			return alAnd(
				pairp(orig),
				func() any {
					return alAnd(
						pairp(opt),
						func() any {
							return alAnd(
								xaoListLenEq(orig, 3),
								func() any {
									return alAnd(
										xaoListLenEq(opt, 3),
										func() any {
											return func() any {
												ok, vm2, sh2, iv2 := xaoCertBcertsOkPCtx(
												alAt(pcert, 1),
												vmap,
												shadow,
												intVars,
												alEq(tag, alSym("let*")),
												vmap,
												shadow,
												intVars,
												lawMap,
												bmap,
												tctx,
											)
												return alAnd(
													ok,
													func() any {
														return xaoCertPcertOkPCtx(nth(2, orig), nth(2, opt), alAt(pcert, 2), vm2, sh2, iv2, lawMap, bmap, tctx)
													},
												)
											}()
										},
									)
								},
							)
						},
					)
				},
			)
		} else if alEq(tag, alSym("app")) {
			return alAnd(
				xaoCertExprOkP(orig, vmap, shadow),
				func() any {
					return alAnd(
						xaoCertExprOkP(opt, vmap, shadow),
						func() any {
							return alAnd(
								xaoCertArgPcertsOkPCtx(
									alAt(pcert, 2),
									alAt(pcert, 3),
									alAt(pcert, 4),
									vmap,
									shadow,
									intVars,
									lawMap,
									bmap,
									tctx,
								),
								func() any {
									return xaoCertStepsOkPCtx(alAt(pcert, 5), vmap, shadow, intVars, lawMap, bmap, tctx)
								},
							)
						},
					)
				},
			)
		} else {
			return nil
		}
	}
}

// Decide whether a structured proof certificate can be emitted as a complete sorry-free Lean 4 proof.
func xaoCertPcertOkP(orig any, opt any, pcert any, vmap any, shadow any, bmap any) any {
	return xaoCertPcertOkPCtx(orig, opt, pcert, vmap, shadow, nil, nil, bmap, nil)
}

// Return true if an inferred Lean 4 semantic predicate guarantees trap-free totality.
func xaoPredIsTotalP(pk any) any {
	return (alEq(pk, alSym("tfix")) ||
		alEq(pk, alSym("tint")) ||
		alEq(pk, alSym("tlist")) ||
		alEq(pk, alSym("total")))
}

// Return true if an inferred Lean 4 semantic predicate guarantees an integer result when ok.
func xaoPredIsIntP(pk any) any {
	return (alEq(pk, alSym("tfix")) ||
		alEq(pk, alSym("tint")) ||
		alEq(pk, alSym("fix")) ||
		alEq(pk, alSym("int")))
}

// Return true if an inferred Lean 4 semantic predicate guarantees a total integer result.
func xaoPredIsTintP(pk any) any {
	return (alEq(pk, alSym("tfix")) || alEq(pk, alSym("tint")))
}

// Return true if an inferred Lean 4 semantic predicate guarantees a 61-bit fixnum result when ok.
func xaoPredIsFixP(pk any) any {
	return (alEq(pk, alSym("tfix")) || alEq(pk, alSym("fix")))
}

// Return true if an inferred Lean 4 semantic predicate guarantees a list result when ok.
func xaoPredIsListP(pk any) any {
	return (alEq(pk, alSym("tlist")) || alEq(pk, alSym("list")))
}

// Join two branch predicates across an if-expression, preserving totality only when condition and both branches are total.
func xaoPredJoin(p1 any, p2 any, cTotal any) any {
	if (alTruthy(cTotal) && alEq(p1, alSym("tfix")) && alEq(p2, alSym("tfix"))) {
		return alSym("tfix")
	} else if (alTruthy(xaoPredIsFixP(p1)) && alTruthy(xaoPredIsFixP(p2))) {
		return alSym("fix")
	} else if (alTruthy(cTotal) && alTruthy(xaoPredIsTintP(p1)) && alTruthy(xaoPredIsTintP(p2))) {
		return alSym("tint")
	} else if (alTruthy(xaoPredIsIntP(p1)) && alTruthy(xaoPredIsIntP(p2))) {
		return alSym("int")
	} else if (alTruthy(cTotal) && alEq(p1, alSym("tlist")) && alEq(p2, alSym("tlist"))) {
		return alSym("tlist")
	} else if (alTruthy(xaoPredIsListP(p1)) && alTruthy(xaoPredIsListP(p2))) {
		return alSym("list")
	} else if (alTruthy(cTotal) && alTruthy(xaoPredIsTotalP(p1)) && alTruthy(xaoPredIsTotalP(p2))) {
		return alSym("total")
	} else {
		return nil
	}
}

// Check that every argument expression infers a total Lean 4 semantic predicate.
func xaoCertAllTotalP(args any, pmap any, shadow any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xaoPredIsTotalP(xaoCertInferPred(alHead(args), pmap, shadow))) {
		return xaoCertAllTotalP(alTail(args), pmap, shadow)
	} else {
		return nil
	}
}

// Infer the strongest AlienOptRules result predicate (tfix/fix/tint/int/tlist/list/total) for let-binding proof hygiene.
func xaoCertInferPred(expr any, pmap XaoSymAnyMap, shadow XaoShadowSet) any {
	if (expr == nil) {
		if alHas(shadow, alSym("__xa_nil_sym")) {
			return nil
		} else {
			return alSym("tlist")
		}
	} else if alEq(expr, true) {
		if alHas(shadow, true) {
			return nil
		} else {
			return alSym("total")
		}
	} else if alTruthy(xaoIntLitP(expr)) {
		if alTruthy(xaoFixnumFits(expr)) {
			return alSym("tfix")
		} else {
			return alSym("tint")
		}
	} else if symbolp(expr) {
		return alMapGetOr(pmap, expr, nil)
	} else if (!(pairp(expr) && alTruthy(xaoProperListP(expr)) && symbolp(alHead(expr)))) {
		return nil
	} else {
		op := alHead(expr)
		args := alTail(expr)
		if alHas(shadow, op) {
			return nil
		} else if alTruthy(xaoFixOpP(op)) {
			if alTruthy(xaoListLenEq(args, 2)) {
				if (alEq(xaoCertInferPred(nth(0, args), pmap, shadow), alSym("tfix")) &&
					alEq(xaoCertInferPred(nth(1, args), pmap, shadow), alSym("tfix"))) {
					return alSym("tfix")
				} else {
					return alSym("fix")
				}
			} else {
				return nil
			}
		} else if (alEq(op, alSym("+")) || alEq(op, alSym("-")) || alEq(op, alSym("*"))) {
			if alTruthy(xaoListLenEq(args, 2)) {
				p0 := xaoCertInferPred(nth(0, args), pmap, shadow)
				p1 := xaoCertInferPred(nth(1, args), pmap, shadow)
				if (alTruthy(xaoPredIsTintP(p0)) && alTruthy(xaoPredIsTintP(p1))) {
					return alSym("tint")
				} else if (alTruthy(xaoPredIsIntP(p0)) && alTruthy(xaoPredIsIntP(p1))) {
					return alSym("int")
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alEq(op, alSym("list")) {
			if alTruthy(xaoCertAllTotalP(args, pmap, shadow)) {
				return alSym("tlist")
			} else {
				return alSym("list")
			}
		} else if (alEq(op, alSym("cons")) && alTruthy(xaoListLenEq(args, 2))) {
			pa := xaoCertInferPred(nth(0, args), pmap, shadow)
			pd := xaoCertInferPred(nth(1, args), pmap, shadow)
			if (alTruthy(xaoPredIsTotalP(pa)) && alEq(pd, alSym("tlist"))) {
				return alSym("tlist")
			} else if alTruthy(xaoPredIsListP(pd)) {
				return alSym("list")
			} else if (alTruthy(xaoPredIsTotalP(pa)) && alTruthy(xaoPredIsTotalP(pd))) {
				return alSym("total")
			} else {
				return nil
			}
		} else if (alEq(op, alSym("reverse")) && alTruthy(xaoListLenEq(args, 1))) {
			if alTruthy(xaoPredIsTotalP(xaoCertInferPred(nth(0, args), pmap, shadow))) {
				return alSym("tlist")
			} else {
				return alSym("list")
			}
		} else if (alEq(op, alSym("append")) && alTruthy(xaoListLenEq(args, 2))) {
			pa := xaoCertInferPred(nth(0, args), pmap, shadow)
			pb := xaoCertInferPred(nth(1, args), pmap, shadow)
			if (alTruthy(xaoPredIsTotalP(pa)) && alEq(pb, alSym("tlist"))) {
				return alSym("tlist")
			} else if alTruthy(xaoPredIsListP(pb)) {
				return alSym("list")
			} else if (alTruthy(xaoPredIsTotalP(pa)) && alTruthy(xaoPredIsTotalP(pb))) {
				return alSym("total")
			} else {
				return nil
			}
		} else if (alEq(op, alSym("if")) && alTruthy(xaoListLenEq(args, 3))) {
			return xaoPredJoin(
				xaoCertInferPred(nth(1, args), pmap, shadow),
				xaoCertInferPred(nth(2, args), pmap, shadow),
				xaoPredIsTotalP(xaoCertInferPred(nth(0, args), pmap, shadow)),
			)
		} else if ((alEq(op, alSym("not")) ||
				alEq(op, alSym("null")) ||
				alEq(op, alSym("pairp")) ||
				alEq(op, alSym("numberp"))) &&
			alTruthy(xaoListLenEq(args, 1))) {
			if alTruthy(xaoPredIsTotalP(xaoCertInferPred(nth(0, args), pmap, shadow))) {
				return alSym("total")
			} else {
				return nil
			}
		} else if ((alEq(op, alSym("and")) || alEq(op, alSym("or")) || alEq(op, alSym("equal"))) &&
			alTruthy(xaoListLenEq(args, 2))) {
			if (alTruthy(xaoPredIsTotalP(xaoCertInferPred(nth(0, args), pmap, shadow))) &&
				alTruthy(xaoPredIsTotalP(xaoCertInferPred(nth(1, args), pmap, shadow)))) {
				return alSym("total")
			} else {
				return nil
			}
		} else if (alTruthy(xaoTotalCmpFixOpP(op)) && alTruthy(xaoListLenEq(args, 2))) {
			if (alEq(xaoCertInferPred(nth(0, args), pmap, shadow), alSym("tfix")) &&
				alEq(xaoCertInferPred(nth(1, args), pmap, shadow), alSym("tfix"))) {
				return alSym("total")
			} else {
				return nil
			}
		} else if (alTruthy(xaoTotalCmpIntOpP(op)) && alTruthy(xaoListLenEq(args, 2))) {
			if (alTruthy(xaoPredIsTintP(xaoCertInferPred(nth(0, args), pmap, shadow))) &&
				alTruthy(xaoPredIsTintP(xaoCertInferPred(nth(1, args), pmap, shadow)))) {
				return alSym("total")
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Map an internal semantic predicate tag to its Lean 4 predicate name in AlienOptRules.
func xaoCertPredLeanName(pk any) any {
	__xar_case_k := pk
	switch __xar_case_k {
	case alSym("tfix"):
		return "isTotalFixRes"
	case alSym("fix"):
		return "isFixRes"
	case alSym("tint"):
		return "isTotalIntRes"
	case alSym("int"):
		return "isIntRes"
	case alSym("tlist"):
		return "isTotalListRes"
	case alSym("list"):
		return "isListRes"
	case alSym("total"):
		return "isTotalRes"
	default:
		return nil
	}
}

// Emit Lean 4 AlienOptRules evaluation terms for a list of call arguments.
func xaoEmitCertArgs(args []any, vmap XaoSymStrMap, ctr int64, acc XaoStrList) (XaoStrList, int64) {
	if (args == nil) {
		return reverse(acc), ctr
	} else {
		s, c1 := xaoEmitCertExpr(alHead(args), vmap, ctr)
		return xaoEmitCertArgs(alTail(args), vmap, c1, alCons(s, acc))
	}
}

// Emit nested evalCons / (.ok .nil) Lean 4 terms for a (list ...) expression.
func xaoEmitCertListElems(elems []any, vmap XaoSymStrMap, ctr int64) (string, int64) {
	if (elems == nil) {
		return "(.ok .nil)", ctr
	} else {
		sh, c1 := xaoEmitCertExpr(alHead(elems), vmap, ctr)
		st, c2 := xaoEmitCertListElems(alTail(elems), vmap, c1)
		return alCat("(evalCons ", sh, " ", st, ")"), c2
	}
}

// Emit nested evalLet Lean 4 terms for sequential let* bindings with fresh _lv_ binders.
func xaoEmitCertLetstar(binds []any, body any, vmap XaoSymStrMap, ctr int64) (string, int64) {
	if (binds == nil) {
		return xaoEmitCertExpr(body, vmap, ctr)
	} else {
		b := alHead(binds)
		vs := xaoBindVarSym(b)
		lid := alCat("_lv_", alStr(ctr))
		rs, c1 := xaoEmitCertExpr(alHead(alTail(b)), vmap, alWrap((ctr + 1)))
		bs, c2 := xaoEmitCertLetstar(alTail(binds), body, alPut(vmap, vs, alCat("(.ok ", lid, ")")), c1)
		return alCat("(evalLet ", rs, " (fun ", lid, " => ", bs, "))"), c2
	}
}

// Emit nested evalLet Lean 4 terms for parallel let bindings evaluating all RHSes in the outer env.
func xaoEmitCertLet(binds []any, body any, evalVmap XaoSymStrMap, bodyVmap XaoSymStrMap, ctr int64) (string, int64) {
	if (binds == nil) {
		return xaoEmitCertExpr(body, bodyVmap, ctr)
	} else {
		b := alHead(binds)
		vs := xaoBindVarSym(b)
		lid := alCat("_lv_", alStr(ctr))
		rs, c1 := xaoEmitCertExpr(alHead(alTail(b)), evalVmap, alWrap((ctr + 1)))
		bs, c2 := xaoEmitCertLet(alTail(binds), body, evalVmap, alPut(bodyVmap, vs, alCat("(.ok ", lid, ")")), c1)
		return alCat("(evalLet ", rs, " (fun ", lid, " => ", bs, "))"), c2
	}
}

// Translate a certificateable Alien expression into its AlienOptRules Lean 4 evaluation term.
func xaoEmitCertExpr(expr any, vmap XaoSymStrMap, ctr int64) (string, int64) {
	if (expr == nil) {
		return "(.ok .nil)", ctr
	} else if alEq(expr, true) {
		return "(.ok .tVal)", ctr
	} else if alTruthy(xaoIntLitP(expr)) {
		if alTruthy(xaoFixnumFits(expr)) {
			return alCat("(.ok (ofFix ", xaoLeanInt(expr), "))"), ctr
		} else {
			return alCat("(.ok (ofInt ", xaoLeanInt(expr), "))"), ctr
		}
	} else if symbolp(expr) {
		return alGet(vmap, expr), ctr
	} else if pairp(expr) {
		hd := alHead(expr)
		args := alTail(expr)
		if alEq(hd, alSym("let*")) {
			return xaoEmitCertLetstar(alHead(args), alHead(alTail(args)), vmap, ctr)
		} else if alEq(hd, alSym("let")) {
			return xaoEmitCertLet(alHead(args), alHead(alTail(args)), vmap, vmap, ctr)
		} else if alEq(hd, alSym("list")) {
			return xaoEmitCertListElems(args, vmap, ctr)
		} else {
			info := xaoCertOpInfo(hd)
			astrs, c1 := xaoEmitCertArgs(args, vmap, ctr, nil)
			return alCat("(", alTail(info), " ", xaoJoin(astrs, " "), ")"), c1
		}
	} else {
		return "(.ok .nil)", ctr
	}
}

// Emit the Lean 4 tactic proving one root rewrite step (decide for const-fold, or apply law_*_sound).
func xaoEmitCertRootStep(srule AlSym, sdir AlSym, lawMap XaoLawMap) string {
	if alEq(srule, alSym("const-fold")) {
		return "decide"
	} else {
		law := alGet(lawMap, srule)
		thm := alCat("law_", xaoLeanLawIdent(srule), "_sound")
		reqs := func() any { if alEq(sdir, alSym("bwd")) { return xaoLawBwdReqs(law) }; return xaoLawFwdReqs(law) }()
		pfx := func() any { if alEq(sdir, alSym("bwd")) { return "symm; apply " }; return "apply " }()
		if (reqs == nil) {
			return alCat(pfx, thm)
		} else {
			return alCat(pfx, thm, " <;> opt_guard")
		}
	}
}

// Return the 0-based index of the first differing element between two lists, or -1 if identical.
func xaoFindDiffIdxLoop[A any](xs []A, ys []A, idx int64) int64 {
	if ((xs == nil) || (ys == nil)) {
		return -1
	} else if alEqual(alHead(xs), alHead(ys)) {
		return xaoFindDiffIdxLoop(alTail(xs), alTail(ys), alWrap((idx + 1)))
	} else {
		return idx
	}
}

// Emit Lean 4 call arguments with a single argument slot replaced by a congruence hole variable.
func xaoEmitCertArgsWithHole(args any, idx any, cur any, holeStr any, vmap any, ctr any, acc any) any {
	if (args == nil) {
		return alValues(reverse(acc), ctr)
	} else if (cur == idx) {
		return xaoEmitCertArgsWithHole(
			alTail(args),
			idx,
			alWrap((cur + 1)),
			holeStr,
			vmap,
			ctr,
			alCons(holeStr, acc),
		)
	} else {
		s, c1 := xaoEmitCertExpr(alHead(args), vmap, ctr)
		return xaoEmitCertArgsWithHole(alTail(args), idx, alWrap((cur + 1)), holeStr, vmap, c1, alCons(s, acc))
	}
}

// Emit nested evalCons Lean 4 terms with one list element replaced by a congruence hole variable.
func xaoEmitCertListWithHole(args any, idx any, cur any, holeStr any, vmap any, ctr any) any {
	if (args == nil) {
		return alValues("(.ok .nil)", ctr)
	} else if (cur == idx) {
		st, c1 := xaoEmitCertListWithHole(alTail(args), idx, alWrap((cur + 1)), holeStr, vmap, ctr)
		return alValues(alCat("(evalCons ", holeStr, " ", st, ")"), c1)
	} else {
		sh, c1 := xaoEmitCertExpr(alHead(args), vmap, ctr)
		st, c2 := xaoEmitCertListWithHole(alTail(args), idx, alWrap((cur + 1)), holeStr, vmap, c1)
		return alValues(alCat("(evalCons ", sh, " ", st, ")"), c2)
	}
}

// Emit the single-hole Lean 4 context lambda body for congrArg congruence lifting.
func xaoEmitCertCtxHole(op any, args any, idx any, vmap any, ctr any) (any, any) {
	if alEq(op, alSym("list")) {
		return xaoEmitCertListWithHole(args, idx, 0, "_xa_hole", vmap, ctr)
	} else {
		info := xaoCertOpInfo(op)
		astrs, c1 := xaoEmitCertArgsWithHole(args, idx, 0, "_xa_hole", vmap, ctr, nil)
		return alCat("(", alTail(info), " ", xaoJoin(astrs, " "), ")"), c1
	}
}

// Emit a Lean 4 tactic proof for one equational rewrite step under `tctx`, wrapping single-arg nested edits in congrArg.
// local
func xaoEmitCertOneStepCtx(sfrom any, sto any, srule any, sdir any, vmap any, shadow any, intVars any, lawMap any, tctx any, ctr any) any {
	vshadow := xaoShadowAddSyms(mapKeys(vmap), shadow)
	if alEqual(sfrom, sto) {
		return alValues("rfl", ctr)
	} else if alTruthy(xaoVerifyRootStepKCtx(
		sfrom,
		sto,
		srule,
		sdir,
		lawMap,
		nil,
		vshadow,
		intVars,
		alSym("untyped"),
		tctx,
	)) {
		return alValues(xaoEmitCertRootStep(srule, sdir, lawMap), ctr)
	} else if (!(pairp(sfrom) && pairp(sto) && symbolp(alHead(sfrom)) && alEq(alHead(sfrom), alHead(sto)))) {
		return alValues("rfl", ctr)
	} else {
		op := alHead(sfrom)
		a1 := alTail(sfrom)
		a2 := alTail(sto)
		didx := xaoFindDiffIdxLoop(a1, a2, 0)
		if (didx < 0) {
			return alValues("rfl", ctr)
		} else {
			ctxS, c1 := xaoEmitCertCtxHole(op, a1, didx, vmap, ctr)
			subT, c2 := xaoEmitCertOneStepCtx(
	nth(didx, a1),
	nth(didx, a2),
	srule,
	sdir,
	vmap,
	vshadow,
	intVars,
	lawMap,
	tctx,
	c1,
)
			return alValues(alCat("exact congrArg (fun _xa_hole => ", ctxS, ") (by ", subT, ")"), c2)
		}
	}
}

// Emit a Lean 4 tactic proof for one equational rewrite step, wrapping nested edits in congrArg.
func xaoEmitCertOneStep(sfrom any, sto any, srule any, sdir any, vmap any, shadow any, intVars any, lawMap any, ctr any) any {
	return xaoEmitCertOneStepCtx(sfrom, sto, srule, sdir, vmap, shadow, intVars, lawMap, nil, ctr)
}

// Accumulate Eq.trans prefixes in order under `tctx`, sharing one closing parenthesis per preceding step.
// local
func xaoEmitCertStepChainLoopCtx(steps any, vmap any, shadow any, intVars any, lawMap any, tctx any, ctr any, prefix XaoStrList, suffix XaoStrList) (any, any) {
	st := alHead(steps)
	from := alHead(st)
	to_2 := alHead(alTail(st))
	rule := alHead(alTail(alTail(st)))
	dir := alHead(alTail(alTail(alTail(st))))
	if (alTail(steps) == nil) {
		last, c1 := xaoEmitCertOneStepCtx(from, to_2, rule, dir, vmap, shadow, intVars, lawMap, tctx, ctr)
		return func() any { if (prefix == nil) { return last }; return bytesConcat(xaoRevAppend(prefix, alCons(last, suffix))) }(), c1
	} else {
		midS, c1 := xaoEmitCertExpr(to_2, vmap, ctr)
		proof, c2 := xaoEmitCertOneStepCtx(from, to_2, rule, dir, vmap, shadow, intVars, lawMap, tctx, c1)
		return xaoEmitCertStepChainLoopCtx(
			alTail(steps),
			vmap,
			shadow,
			intVars,
			lawMap,
			tctx,
			c2,
			alCons(") (by ", alCons(proof, alCons(") (by ", alCons(midS, alCons("exact Eq.trans (b := ", prefix))))),
			alCons(")", suffix),
		)
	}
}

// Chain Lean rewrite steps in one pass under `tctx` without repeatedly copying the remaining proof string.
// local
func xaoEmitCertStepChainCtx(steps any, vmap any, shadow any, intVars any, lawMap any, tctx any, ctr any) (any, any) {
	if (steps == nil) {
		return "rfl", ctr
	} else {
		return xaoEmitCertStepChainLoopCtx(steps, vmap, shadow, intVars, lawMap, tctx, ctr, nil, nil)
	}
}

// Chain Lean rewrite steps in one pass without repeatedly copying the remaining proof string.
func xaoEmitCertStepChain(steps any, vmap any, shadow any, intVars any, lawMap any, ctr any) any {
	return xaoEmitCertStepChainCtx(steps, vmap, shadow, intVars, lawMap, nil, ctr)
}

// Replace the nth element of a list (used to step arguments one by one during app congruence proof emission).
func xaoReplaceNthLoop[A any](xs []A, idx int64, val A, cur int64, acc []A) []A {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaoReplaceNthLoop(
			alTail(xs),
			idx,
			val,
			alWrap((cur + 1)),
			alCons(func() any { if (cur == idx) { return val }; return alHead(xs) }(), acc),
		)
	}
}

// Emit sequential congrArg + Eq.trans proofs under `tctx` for optimized call arguments followed by outer e-graph steps.
// local
func xaoEmitCertAppArgsCtx(op any, curArgs any, argOpts any, argPcs any, idx any, vmap any, pmap any, shadow any, intVars any, lawMap any, outerSteps any, tctx any, ctr any) (any, any) {
	if (argPcs == nil) {
		if (outerSteps == nil) {
			return "rfl", ctr
		} else {
			return xaoEmitCertStepChainCtx(outerSteps, vmap, shadow, intVars, lawMap, tctx, ctr)
		}
	} else {
		aOld := nth(idx, curArgs)
		aNew := alHead(argOpts)
		apc := alHead(argPcs)
		if alEqual(aOld, aNew) {
			return xaoEmitCertAppArgsCtx(
				op,
				curArgs,
				alTail(argOpts),
				alTail(argPcs),
				alWrap((idx + 1)),
				vmap,
				pmap,
				shadow,
				intVars,
				lawMap,
				outerSteps,
				tctx,
				ctr,
			)
		} else {
			nextArgs := xaoReplaceNthLoop(curArgs, idx, aNew, 0, nil)
			ctxS, c1 := xaoEmitCertCtxHole(op, curArgs, idx, vmap, ctr)
			subT, c2 := xaoEmitCertProofCtx(aOld, aNew, apc, vmap, pmap, shadow, intVars, lawMap, tctx, c1)
			stepT := alCat("exact congrArg (fun _xa_hole => ", ctxS, ") (by ", subT, ")")
			restT, c3 := xaoEmitCertAppArgsCtx(
	op,
	nextArgs,
	alTail(argOpts),
	alTail(argPcs),
	alWrap((idx + 1)),
	vmap,
	pmap,
	shadow,
	intVars,
	lawMap,
	outerSteps,
	tctx,
	c2,
)
			if alEqual(restT, "rfl") {
				return stepT, c3
			} else {
				midS, c4 := xaoEmitCertExpr(alCons(op, nextArgs), vmap, c3)
				return alCat("exact Eq.trans (b := ", midS, ") (by ", stepT, ") (by ", restT, ")"), c4
			}
		}
	}
}

// Emit sequential congrArg + Eq.trans proofs for optimized call arguments followed by outer e-graph steps.
func xaoEmitCertAppArgs(op any, curArgs any, argOpts any, argPcs any, idx any, vmap any, pmap any, shadow any, intVars any, lawMap any, outerSteps any, ctr any) any {
	return xaoEmitCertAppArgsCtx(
		op,
		curArgs,
		argOpts,
		argPcs,
		idx,
		vmap,
		pmap,
		shadow,
		intVars,
		lawMap,
		outerSteps,
		nil,
		ctr,
	)
}

// Unconditional AlienOptRules closure lemma for a partial fix (fx ops) or int (generic + - *) predicate, or nil.
func xaoCertClosureLemma(pk any, op any) any {
	if alEq(pk, alSym("fix")) {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("fx+"):
			return "isFixRes_evalFxAdd"
		case alSym("fx-"):
			return "isFixRes_evalFxSub"
		case alSym("fx*"):
			return "isFixRes_evalFxMul"
		case alSym("fxand"):
			return "isFixRes_evalFxAnd"
		case alSym("fxor"):
			return "isFixRes_evalFxOr"
		case alSym("fxxor"):
			return "isFixRes_evalFxXor"
		case alSym("fxshl"):
			return "isFixRes_evalFxShl"
		case alSym("fxshr"):
			return "isFixRes_evalFxShr"
		default:
			return nil
		}
	} else if alEq(pk, alSym("int")) {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("+"):
			return "isIntRes_evalAdd"
		case alSym("-"):
			return "isIntRes_evalSub"
		case alSym("*"):
			return "isIntRes_evalMul"
		default:
			return nil
		}
	} else {
		return nil
	}
}

// Tactic proving a let binding's predicate on its optimized RHS: a partial fix/int predicate of a binary fx or generic
// op uses its unconditional closure lemma directly (opt_guard's depth-first search can time out there).
func xaoCertLetGuardTactic(pk any, rn any, shadow any) string {
	lem := func() any {
		if (pairp(rn) &&
			symbolp(alHead(rn)) &&
			alTruthy(xaoListLenEq(rn, 3)) &&
			(!(alHas(shadow, alHead(rn))))) {
			return xaoCertClosureLemma(pk, alHead(rn))
		} else {
			return nil
		}
	}()
	if (lem == nil) {
		return "opt_guard"
	} else {
		return alCat("exact ", lem, " _ _")
	}
}

// Promote a binding RHS predicate to its total counterpart inside evalLet_congr_pred once evaluation succeeds.
func xaoCertPromoteLetPred(pk any) any {
	__xar_case_k := pk
	switch __xar_case_k {
	case alSym("tfix"):
		return alSym("tfix")
	case alSym("fix"):
		return alSym("tfix")
	case alSym("tint"):
		return alSym("tint")
	case alSym("int"):
		return alSym("tint")
	case alSym("tlist"):
		return alSym("tlist")
	case alSym("list"):
		return alSym("tlist")
	default:
		return alSym("total")
	}
}

// Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a sequential let* expression under `tctx`.
// local
func xaoEmitCertLetstarProofCtx(bcerts any, origBody any, optBody any, bodyPc any, vmap any, pmap any, shadow any, intVars any, lawMap any, tctx any, ctr any) (any, any) {
	if (bcerts == nil) {
		return xaoEmitCertProofCtx(origBody, optBody, bodyPc, vmap, pmap, shadow, intVars, lawMap, tctx, ctr)
	} else {
		bc := alHead(bcerts)
		vs := alAt(bc, 0)
		ro := alAt(bc, 1)
		rn := alAt(bc, 2)
		rp := alAt(bc, 3)
		lid := alCat("_lv_", alStr(ctr))
		hid := alCat("_hlv_", alStr(ctr))
		rhsT, c1 := xaoEmitCertProofCtx(ro, rn, rp, vmap, pmap, shadow, intVars, lawMap, tctx, alWrap((ctr + 1)))
		pk := xaoCertInferPred(rn, pmap, shadow)
		pname := xaoCertPredLeanName(pk)
		vm1 := alPut(vmap, vs, alCat("(.ok ", lid, ")"))
		pm1 := alPut(pmap, vs, xaoCertPromoteLetPred(pk))
		sh1 := alPut(shadow, vs, true)
		blhs := alVecGetOr(bc, 4, vs)
		iv1 := xaoBindUpdateIntvarsCtx([]any{blhs, rn}, shadow, intVars, tctx)
		restT, c2 := xaoEmitCertLetstarProofCtx(
	alTail(bcerts),
	origBody,
	optBody,
	bodyPc,
	vm1,
	pm1,
	sh1,
	iv1,
	lawMap,
	tctx,
	c1,
)
		if (!(pname == nil)) {
			return alCat("exact evalLet_congr_pred (P := ", pname, ") (by ", rhsT, ") (by ", xaoCertLetGuardTactic(pk, rn, shadow), ") (fun ", lid, " ", hid, " => by ", restT, ")"), c2
		} else {
			return alCat("exact evalLet_congr (by ", rhsT, ") (fun ", lid, " => by ", restT, ")"), c2
		}
	}
}

// Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a sequential let* expression.
func xaoEmitCertLetstarProof(bcerts any, origBody any, optBody any, bodyPc any, vmap any, pmap any, shadow any, intVars any, lawMap any, ctr any) any {
	return xaoEmitCertLetstarProofCtx(
		bcerts,
		origBody,
		optBody,
		bodyPc,
		vmap,
		pmap,
		shadow,
		intVars,
		lawMap,
		nil,
		ctr,
	)
}

// Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a parallel let expression under `tctx`.
// local
func xaoEmitCertLetProofCtx(bcerts any, origBody any, optBody any, bodyPc any, evalVm any, evalPm any, evalSh any, evalIv any, bodyVm any, bodyPm any, bodySh any, bodyIv any, lawMap any, tctx any, ctr any) (any, any) {
	if (bcerts == nil) {
		return xaoEmitCertProofCtx(
			origBody,
			optBody,
			bodyPc,
			bodyVm,
			bodyPm,
			bodySh,
			bodyIv,
			lawMap,
			tctx,
			ctr,
		)
	} else {
		bc := alHead(bcerts)
		vs := alAt(bc, 0)
		ro := alAt(bc, 1)
		rn := alAt(bc, 2)
		rp := alAt(bc, 3)
		lid := alCat("_lv_", alStr(ctr))
		hid := alCat("_hlv_", alStr(ctr))
		rhsT, c1 := xaoEmitCertProofCtx(ro, rn, rp, evalVm, evalPm, evalSh, evalIv, lawMap, tctx, alWrap((ctr + 1)))
		pk := xaoCertInferPred(rn, evalPm, evalSh)
		pname := xaoCertPredLeanName(pk)
		bvm1 := alPut(bodyVm, vs, alCat("(.ok ", lid, ")"))
		bpm1 := alPut(bodyPm, vs, xaoCertPromoteLetPred(pk))
		bsh1 := alPut(bodySh, vs, true)
		blhs := alVecGetOr(bc, 4, vs)
		biv1 := xaoBindUpdateIntvarsIntoCtx([]any{blhs, rn}, evalSh, evalIv, bodyIv, tctx)
		restT, c2 := xaoEmitCertLetProofCtx(
	alTail(bcerts),
	origBody,
	optBody,
	bodyPc,
	evalVm,
	evalPm,
	evalSh,
	evalIv,
	bvm1,
	bpm1,
	bsh1,
	biv1,
	lawMap,
	tctx,
	c1,
)
		if (!(pname == nil)) {
			return alCat("exact evalLet_congr_pred (P := ", pname, ") (by ", rhsT, ") (by ", xaoCertLetGuardTactic(pk, rn, evalSh), ") (fun ", lid, " ", hid, " => by ", restT, ")"), c2
		} else {
			return alCat("exact evalLet_congr (by ", rhsT, ") (fun ", lid, " => by ", restT, ")"), c2
		}
	}
}

// Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a parallel let expression.
func xaoEmitCertLetProof(bcerts any, origBody any, optBody any, bodyPc any, evalVm any, evalPm any, evalSh any, evalIv any, bodyVm any, bodyPm any, bodySh any, bodyIv any, lawMap any, ctr any) any {
	return xaoEmitCertLetProofCtx(
		bcerts,
		origBody,
		optBody,
		bodyPc,
		evalVm,
		evalPm,
		evalSh,
		evalIv,
		bodyVm,
		bodyPm,
		bodySh,
		bodyIv,
		lawMap,
		nil,
		ctr,
	)
}

// Dispatch Lean 4 tactic proof generation over structured proof certificates under `tctx`.
// local
func xaoEmitCertProofCtx(orig any, opt any, pcert any, vmap any, pmap any, shadow any, intVars any, lawMap any, tctx any, ctr any) (any, any) {
	if (alEqual(orig, opt) || (pcert == nil)) {
		return "rfl", ctr
	} else {
		tag := alAt(pcert, 0)
		if alEq(tag, alSym("steps")) {
			return xaoEmitCertStepChainCtx(alAt(pcert, 1), vmap, shadow, intVars, lawMap, tctx, ctr)
		} else if alEq(tag, alSym("let*")) {
			return xaoEmitCertLetstarProofCtx(
				alAt(pcert, 1),
				nth(2, orig),
				nth(2, opt),
				alAt(pcert, 2),
				vmap,
				pmap,
				shadow,
				intVars,
				lawMap,
				tctx,
				ctr,
			)
		} else if alEq(tag, alSym("let")) {
			return xaoEmitCertLetProofCtx(
				alAt(pcert, 1),
				nth(2, orig),
				nth(2, opt),
				alAt(pcert, 2),
				vmap,
				pmap,
				shadow,
				intVars,
				vmap,
				pmap,
				shadow,
				intVars,
				lawMap,
				tctx,
				ctr,
			)
		} else if alEq(tag, alSym("app")) {
			return xaoEmitCertAppArgsCtx(
				alAt(pcert, 1),
				alAt(pcert, 2),
				alAt(pcert, 3),
				alAt(pcert, 4),
				0,
				vmap,
				pmap,
				shadow,
				intVars,
				lawMap,
				alAt(pcert, 5),
				tctx,
				ctr,
			)
		} else {
			return "rfl", ctr
		}
	}
}

// Dispatch Lean 4 tactic proof generation over structured proof certificates (steps, let*, let, app).
func xaoEmitCertProof(orig any, opt any, pcert any, vmap any, pmap any, shadow any, intVars any, lawMap any, ctr any) any {
	return xaoEmitCertProofCtx(orig, opt, pcert, vmap, pmap, shadow, intVars, lawMap, nil, ctr)
}

// Build Lean 4 theorem parameter binders, value mappings, and initial semantic predicates for a defun (skipping valid `&rest`).
func xaoBuildParamCertEnvs(params []any, allowBig bool, seenLids XaoStrSet, binders XaoStrList, vmap XaoSymStrMap, pmap XaoSymAnyMap) (bool, XaoStrList, XaoSymStrMap, XaoSymAnyMap) {
	if (params == nil) {
		return true, reverse(binders), vmap, pmap
	} else {
		p := alHead(params)
		if alTruthy(xaoRestKwP(p)) {
			if (pairp(alTail(params)) &&
				(alTail(alTail(params)) == nil) &&
				(!alTruthy(xaoRestKwP(alHead(alTail(params)))))) {
				return xaoBuildParamCertEnvs(alTail(params), allowBig, seenLids, binders, vmap, pmap)
			} else {
				return nil, nil, vmap, pmap
			}
		} else {
			ps := xaoParamSym(p)
			pt := xaoParamType(p)
			if ((ps == nil) || alEq(ps, alSym("__xa_nil_sym"))) {
				return nil, nil, vmap, pmap
			} else {
				lid := alCat("p_", xaoLeanIdent(ps))
				if (alHas(seenLids, lid) || alHas(vmap, ps)) {
					return nil, nil, vmap, pmap
				} else {
					isInt := xaoIntTypeP(pt)
					bstr := func() any {
						if (alTruthy(isInt) && (allowBig == nil)) {
							return alCat("(", lid, " : BitVec 61)")
						} else if alTruthy(isInt) {
							return alCat("(", lid, " : Int)")
						} else {
							return alCat("(", lid, " : OptVal)")
						}
					}()
					vexpr := func() any {
						if (alTruthy(isInt) && (allowBig == nil)) {
							return alCat("(.ok (.fix ", lid, "))")
						} else if alTruthy(isInt) {
							return alCat("(.ok (ofInt ", lid, "))")
						} else {
							return alCat("(.ok ", lid, ")")
						}
					}()
					pk := func() any {
						if (alTruthy(isInt) && (allowBig == nil)) {
							return alSym("tfix")
						} else if alTruthy(isInt) {
							return alSym("tint")
						} else {
							return alSym("total")
						}
					}()
					return xaoBuildParamCertEnvs(
						alTail(params),
						allowBig,
						alPut(seenLids, lid, true),
						alCons(bstr, binders),
						alPut(vmap, ps, vexpr),
						alPut(pmap, ps, pk),
					)
				}
			}
		}
	}
}

// Disambiguate colliding Lean 4 theorem names by appending a numeric suffix.
func xaoPickUniqueThmNameLoop(base string, idx int64, seen XaoStrSet) string {
	cand := func() any { if (idx == 0) { return base }; return alCat(base, "_", alStr(idx)) }()
	if alHas(seen, cand) {
		return xaoPickUniqueThmNameLoop(base, alWrap((idx + 1)), seen)
	} else {
		return cand
	}
}

// Emit one Lean 4 equivalence theorem and `#print axioms` check inside a scratch arena under `tctx`.
// local
func xaoEmitDefunCertBodyCtx(tname string, bstr string, eOrig any, eOpt any, pc any, vmap XaoSymStrMap, pmap XaoSymAnyMap, psh XaoShadowSet, piv XaoSymAnyMap, lawMap XaoLawMap, tctx any) string {
	// with-arena
	sOrig, _c1 := xaoEmitCertExpr(eOrig, vmap, 0)
	sOpt, _c2 := xaoEmitCertExpr(eOpt, vmap, 0)
	sProof, _c3 := xaoEmitCertProofCtx(eOrig, eOpt, pc, vmap, pmap, psh, piv, lawMap, tctx, 0)
	return alCat("theorem ", tname, bstr, " :\n", "    ", sOrig, " =\n", "    ", sOpt, " := by\n", "  ", sProof, "\n", "#print axioms ", tname, "\n\n")
}

// Emit one Lean 4 equivalence theorem and `#print axioms` check inside a scratch arena so temporary string/proof allocations stay bounded.
func xaoEmitDefunCertBody(tname string, bstr string, eOrig any, eOpt any, pc any, vmap XaoSymStrMap, pmap XaoSymAnyMap, psh XaoShadowSet, piv XaoSymAnyMap, lawMap XaoLawMap) string {
	return xaoEmitDefunCertBodyCtx(tname, bstr, eOrig, eOpt, pc, vmap, pmap, psh, piv, lawMap, nil)
}

// Emit one complete Lean 4 soundness theorem and #print axioms check for a rewritten defun.
func xaoEmitDefunCert(rec []any, lawMap XaoLawMap, bmap XaoSymSet, seenThms XaoStrSet) (string, XaoStrSet) {
	fname := alAt(rec, 0)
	params := alAt(rec, 1)
	allowBig := alAt(rec, 2)
	origBody := alAt(rec, 3)
	optBody := alAt(rec, 4)
	bodyCerts := alAt(rec, 5)
	chg := alAt(rec, 6)
	ok := alAt(rec, 7)
	psh := alAt(rec, 8)
	piv := alAt(rec, 9)
	tctx := func() any { if (alLen(rec) > 10) { return alAt(rec, 10) }; return nil }()
	if ((chg == nil) ||
		(ok == nil) ||
		(!(alTruthy(xaoListLenEqFast(origBody, 1)))) ||
		(!(alTruthy(xaoListLenEqFast(optBody, 1)))) ||
		(!(alTruthy(xaoListLenEqFast(bodyCerts, 1))))) {
		return "", seenThms
	} else {
		pok, binders, vmap, pmap := xaoBuildParamCertEnvs(params, allowBig, map[any]any{}, nil, map[any]any{}, map[any]any{})
		if (pok == nil) {
			return "", seenThms
		} else {
			eOrig := alHead(origBody)
			eOpt := alHead(optBody)
			pc := alHead(bodyCerts)
			if (alEqual(eOrig, eOpt) ||
				(!(alTruthy(xaoCertPcertOkPCtx(eOrig, eOpt, pc, vmap, psh, piv, lawMap, bmap, tctx))))) {
				return "", seenThms
			} else {
				baseThm := alCat("opt_", xaoLeanIdent(fname), "_sound")
				tname := xaoPickUniqueThmNameLoop(baseThm, 0, seenThms)
				bstr := func() any { if (binders == nil) { return "" }; return alCat(" ", xaoJoin(binders, " ")) }()
				return xaoEmitDefunCertBodyCtx(tname, bstr, eOrig, eOpt, pc, vmap, pmap, psh, piv, lawMap, tctx), alPut(seenThms, tname, true)
			}
		}
	}
}

// Emit Lean 4 soundness theorems for all certified defun records in a program.
func xaoEmitDefunCertsLoop(crecs [][]any, lawMap XaoLawMap, bmap XaoSymSet, seenThms XaoStrSet, acc XaoStrList) string {
	if (crecs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		txt, seen2 := xaoEmitDefunCert(alHead(crecs), lawMap, bmap, seenThms)
		return xaoEmitDefunCertsLoop(
			alTail(crecs),
			lawMap,
			bmap,
			seen2,
			func() any { if (alLen(txt) == 0) { return acc }; return alCons(txt, acc) }(),
		)
	}
}

// Format a list of strings as a Lean 4 list literal for the usedLaws / usedSteps manifest.
func xaoLeanStrList(xs XaoStrList, acc XaoStrList) string {
	if (xs == nil) {
		return alCat("[", xaoJoin(reverse(acc), ", "), "]")
	} else {
		return xaoLeanStrList(alTail(xs), alCons(xaoLeanStr(alHead(xs)), acc))
	}
}

// Assemble the full AlienOptCert Lean 4 certificate file with manifest decide-theorems and per-defun proofs.
func xaoEmitLeanProofTextCore(crecs any, laws any) any {
	lawMap := xaoBuildLawMap(laws)
	bmap := xaoBuiltinLawNamesMap()
	usedLaws, usedSteps := xaoCollectCrecsRules(crecs, nil, nil)
	initSeen := alPut(alPut(map[any]any{}, "opt_cert_laws_certified", true), "opt_cert_steps_certified", true)
	thmsTxt := xaoEmitDefunCertsLoop(crecs, lawMap, bmap, initSeen, nil)
	return bytesConcat(
		[]any{
			"-- Mechanically generated proof-carrying optimization certificate by alien-opt\n",
			"-- Kernel-checked in Lean 4 against AlienOptRules (complete proof, Init only).\n",
			"import alien_opt_rules\n",
			"open AlienOptRules\n\n",
			"set_option linter.unusedVariables false\n\n",
			"namespace AlienOptCert\n\n",
			"def usedLaws : List String :=\n",
			"  ",
			xaoLeanStrList(usedLaws, nil),
			"\n\n",
			"def usedSteps : List String :=\n",
			"  ",
			xaoLeanStrList(usedSteps, nil),
			"\n\n",
			"theorem opt_cert_laws_certified : allLawsCertified usedLaws = true := by\n",
			"  decide\n",
			"#print axioms opt_cert_laws_certified\n\n",
			"theorem opt_cert_steps_certified : allStepsCertified usedSteps = true := by\n",
			"  decide\n",
			"#print axioms opt_cert_steps_certified\n\n",
			thmsTxt,
			"end AlienOptCert\n",
		},
	)
}

// Generate the complete Lean 4 optimization certificate inside a temporary allocation arena.
func xaoEmitLeanProofText(crecs any, laws any) any {
	return xaoEmitLeanProofTextCore(crecs, laws)
}

// Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
// !caps: !io
func xaoStReport(name any, ok any, detail any) any {
	print(alCat(func() any { if alTruthy(ok) { return "[PASS] " }; return "[FAIL] " }(), name, func() any { if (alLen(detail) == 0) { return "" }; return alCat(" -- ", detail) }()))
	return ok
}

// Self-test assertion verifying an expression optimizes to expected output with a verified proof.
// !caps: !io
func xaoStCheckOpt(name any, expr any, expected any, laws any) any {
	opt, steps, ok := xaoOptimizeExpr(expr, laws, 4, 250)
	pass := alAnd(ok, func() any { return alEqual(opt, expected) })
	return xaoStReport(
		name,
		pass,
		alCat(formatSexp(expr), " => ", formatSexp(opt), " (expected ", formatSexp(expected), ", steps=", alStr(xaoProperListLen(steps)), ", verified=", func() any { if alTruthy(ok) { return "t" }; return "nil" }(), ")"),
	)
}

// Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
// !caps: (!io !fs !try)
func xaoStTestCustomLaws(baseLaws any, tmpDir any) any {
	lpath := xaoPathJoin(tmpDir, "custom-laws.aln")
	lsrc := alCat("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n", "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n", "(law comb-zero (x) (comb x zero) x)\n")
	writeFile(lpath, lsrc)
	lres := xaoLoadLawsFile(lpath)
	if (alHead(lres) == nil) {
		return xaoStReport("custom-laws-load", nil, alTail(lres))
	} else {
		merged := xaoAppendFast(baseLaws, alTail(lres))
		ok1 := xaoStCheckOpt(
			"custom-law-dir",
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), 5}},
				[]any{alSym("+"), []any{alSym("sq"), alSym("n")}, []any{alSym("sq"), alSym("n")}},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("n"), 5}},
				[]any{alSym("fxshl"), []any{alSym("sq"), alSym("n")}, 1},
			},
			merged,
		)
		ok2 := xaoStCheckOpt(
			"custom-law-bidi",
			[]any{alSym("comb"), []any{alSym("comb"), alSym("a"), alSym("zero")}, alSym("b")},
			[]any{alSym("comb"), alSym("a"), alSym("b")},
			merged,
		)
		shRes := xaoParseLawForms(
			[]any{
				[]any{
					alSym("law"),
					alSym("add-zero-r"),
					[]any{alSym("x")},
					[]any{alSym("+"), alSym("x"), 0},
					999,
				},
			},
		)
		cfRes := xaoParseLawForms(
			[]any{
				[]any{
					alSym("law"),
					alSym("const-fold"),
					[]any{alSym("x")},
					[]any{alSym("+"), alSym("x"), 0},
					999,
				},
			},
		)
		ok3 := xaoStReport(
			"custom-law-builtin-collision-rejected",
			((alHead(shRes) == nil) && (alHead(cfRes) == nil)),
			"rejected custom laws colliding with add-zero-r / const-fold",
		)
		return alAnd(ok1, func() any { return alAnd(ok2, func() any { return ok3 }) })
	}
}

// Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
// !caps: !io
func xaoStTestTampered(laws any) any {
	r1 := xaoVerifyRewrite(
		[]any{alSym("+"), alSym("a"), 0},
		alSym("b"),
		[]any{[]any{[]any{alSym("+"), alSym("a"), 0}, alSym("b"), alSym("add-zero-r"), alSym("fwd")}},
		laws,
	)
	r2 := xaoVerifyRewrite(
		alSym("a"),
		[]any{alSym("+"), alSym("a"), 0},
		[]any{[]any{alSym("a"), []any{alSym("+"), alSym("a"), 0}, alSym("add-zero-r"), alSym("bwd")}},
		laws,
	)
	r3 := xaoVerifyRewrite(
		[]any{alSym("*"), []any{alSym("print"), 1}, 0},
		0,
		[]any{[]any{[]any{alSym("*"), []any{alSym("print"), 1}, 0}, 0, alSym("mul-zero-r"), alSym("fwd")}},
		laws,
	)
	r4 := xaoVerifyRewrite(
		[]any{alSym("+"), 2, 3},
		6,
		[]any{[]any{[]any{alSym("+"), 2, 3}, 6, alSym("const-fold"), alSym("fwd")}},
		laws,
	)
	r5 := xaoVerifyRewrite(
		[]any{alSym("+"), []any{alSym("+"), alSym("a"), 0}, 0},
		alSym("a"),
		[]any{[]any{[]any{alSym("+"), alSym("a"), 0}, alSym("a"), alSym("add-zero-r"), alSym("fwd")}},
		laws,
	)
	pass := ((r1 == nil) && (r2 == nil) && (r3 == nil) && (r4 == nil) && (r5 == nil))
	return xaoStReport(
		"tampered-proof-rejection",
		pass,
		func() any { if alTruthy(pass) { return "all 5 tampered proofs rejected" }; return "FAILURE: a tampered proof was accepted!" }(),
	)
}

// Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
// !caps: (!fs-ro !exec)
func xaoResolveCompiler() any {
	ex := sysExec([]any{"/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""}, "")
	path := nth(1, ex)
	sib := func() any { if ((alHead(ex) == 0) && (alLen(path) > 0) && (alAt(path, 0) == 47)) { return xaoPathJoin(xaoDirname(path), "alien-compiler") }; return nil }()
	if ((!(sib == nil)) && alTruthy(xaoExecutableP(sib))) {
		return sib
	} else if alTruthy(xaoExecutableP("build/alien-compiler")) {
		return "build/alien-compiler"
	} else {
		return nil
	}
}

// Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
// !caps: (!io !fs !exec)
func xaoStE2eParity(laws any, tmpDir any) any {
	comp := xaoResolveCompiler()
	if (comp == nil) {
		return xaoStReport("e2e-compile-parity", nil, "alien-compiler binary not found")
	} else {
		origSrcP := xaoPathJoin(tmpDir, "original.aln")
		optSrcP := xaoPathJoin(tmpDir, "optimized.aln")
		origBinP := xaoPathJoin(tmpDir, "original.elf")
		optBinP := xaoPathJoin(tmpDir, "optimized.elf")
		progTxt := alCat("(defun calc (a b c)\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n\n", "(defun list-id (x y z)\n", "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n", "(defun keep-effect (x) !io\n", "  (progn (* (print x) 0) (fx* x 4)))\n\n", "(defun bigint-id-run ()\n", "  (let ((x 1152921504606846976))\n", "    (eq x (+ x 0))))\n\n", "(defun main () !io\n", "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n")
		pres := xaoParseLisp(progTxt)
		if (alHead(pres) == nil) {
			return xaoStReport("e2e-compile-parity", nil, alTail(pres))
		} else {
			oforms, dcnt, rcnt, vcnt, onodes, nnodes := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
			optTxt := formatProgram(oforms)
			writeFile(origSrcP, progTxt)
			writeFile(optSrcP, optTxt)
			c1 := sysExec(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					origSrcP,
					"--out-elf",
					origBinP,
				},
				"",
			)
			c2 := sysExec(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					optSrcP,
					"--out-elf",
					optBinP,
				},
				"",
			)
			rc1 := nth(0, c1)
			rc2 := nth(0, c2)
			if ((!(rc1 == 0)) || (!(rc2 == 0))) {
				return xaoStReport(
					"e2e-compile-parity",
					nil,
					alCat("compile failed rc1=", alStr(rc1), " rc2=", alStr(rc2)),
				)
			} else {
				r1 := sysExec([]any{origBinP, "--call", "main"}, "")
				r2 := sysExec([]any{optBinP, "--call", "main"}, "")
				big1 := sysExec([]any{origBinP, "--call", "bigint-id-run"}, "")
				big2 := sysExec([]any{optBinP, "--call", "bigint-id-run"}, "")
				rrc1 := nth(0, r1)
				rrc2 := nth(0, r2)
				out1 := nth(1, r1)
				out2 := nth(1, r2)
				pass := ((rrc1 == 0) &&
					(rrc2 == 0) &&
					alEqual(out1, out2) &&
					(alHead(big1) == 0) &&
					(alHead(big2) == 0) &&
					alEqual(nth(1, big1), "nil\n") &&
					alEqual(big1, big2) &&
					(rcnt == 2) &&
					(vcnt == 2) &&
					(nnodes < onodes))
				return xaoStReport(
					"e2e-compile-parity",
					pass,
					alCat("defuns=", alStr(dcnt), " rewritten=", alStr(rcnt), " verified=", alStr(vcnt), " nodes=", alStr(onodes), "->", alStr(nnodes), " parity=", func() any { if alEqual(out1, out2) { return "EXACT" }; return "MISMATCH" }()),
				)
			}
		}
	}
}

// Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
// !caps: !io
func xaoStCheckProg(name any, src any, expectedForms any, laws any) any {
	pres := xaoParseLisp(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		oforms, dcnt, rcnt, vcnt, _on, _nn := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
		pass := (alEqual(oforms, expectedForms) && (rcnt == vcnt))
		return xaoStReport(
			name,
			pass,
			alCat(formatProgram(oforms), " (expected ", formatProgram(expectedForms), ")"),
		)
	}
}

// Self-test assertion checking whole-program optimization and print-back text formatting.
// !caps: !io
func xaoStCheckText(name any, src any, expectedText any, laws any) any {
	pres := xaoParseLisp(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		oforms, dcnt, rcnt, vcnt, _on, _nn := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
		out := xaoFormatOut(oforms)
		pass := (alEqual(out, expectedText) && (rcnt == vcnt))
		return xaoStReport(name, pass, alCat(out, " (expected ", expectedText, ")"))
	}
}

// f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
// 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
// !caps: !io
func xaoStTestFloatLiterals(laws any) any {
	f1 := xaoStCheckText("float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n", laws)
	f2 := xaoStCheckText(
		"float-add-zero-neg0-kept",
		"(def f (u) (+ -0.0 0))",
		"(def f (u) (+ -0.0 0))\n",
		laws,
	)
	f3 := xaoStCheckText("float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n", laws)
	f4 := xaoStCheckText(
		"float-sub-self-kept",
		"(def f (u) (- 1.5 1.5))",
		"(def f (u) (- 1.5 1.5))\n",
		laws,
	)
	f5 := xaoStCheckText(
		"float-var-laws-kept",
		"(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))",
		"(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n",
		laws,
	)
	f6 := xaoStCheckText(
		"float-signed-zero-distinct",
		"(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))",
		"(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n",
		laws,
	)
	f7 := xaoStCheckText(
		"float-quoted-signed-zero",
		"(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))",
		"(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n",
		laws,
	)
	f8 := xaoStCheckText(
		"float-if-same-and-int-fold",
		"(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))",
		"(def f (c) (list 1.5 5))\n",
		laws,
	)
	return alAnd(
		f1,
		func() any {
			return alAnd(
				f2,
				func() any {
					return alAnd(
						f3,
						func() any {
							return alAnd(
								f4,
								func() any {
									return alAnd(
										f5,
										func() any {
											return alAnd(f6, func() any { return alAnd(f7, func() any { return f8 }) })
										},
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

// Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
// !caps: !io
func xaoStTestSoundness(laws any) any {
	return xaoAllPass(
		xaoStKept("unsound-not-not-kept", []any{alSym("not"), []any{alSym("not"), alSym("x")}}, laws),
		xaoStKept("unsound-and-x-t-kept", []any{alSym("and"), alSym("x"), true}, laws),
		xaoStKept("unsound-or-x-nil-kept", []any{alSym("or"), alSym("x"), nil}, laws),
		xaoStKept("untyped-mul-zero-kept", []any{alSym("*"), alSym("x"), 0}, laws),
		xaoStKept("untyped-sub-self-kept", []any{alSym("-"), alSym("x"), alSym("x")}, laws),
		xaoStKept("untyped-add-zero-kept", []any{alSym("+"), alSym("x"), 0}, laws),
		xaoStKept("untyped-mul-one-kept", []any{alSym("*"), alSym("x"), 1}, laws),
		xaoStKept(
			"untyped-cancel-kept",
			[]any{alSym("-"), []any{alSym("+"), alSym("x"), alSym("y")}, alSym("y")},
			laws,
		),
		xaoStKept(
			"partial-vec-ref-if-same",
			[]any{
				alSym("if"),
				alSym("c"),
				[]any{alSym("vec-ref"), alSym("v"), 0},
				[]any{alSym("vec-ref"), alSym("v"), 0},
			},
			laws,
		),
		xaoStKept(
			"shadow-op-let",
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("fx*"),
						[]any{alSym("lambda"), []any{alSym("a"), alSym("b")}, []any{alSym("+"), alSym("a"), alSym("b")}},
					},
				},
				[]any{alSym("fx*"), alSym("x"), 8},
			},
			laws,
		),
		xaoStKept(
			"shadow-rhs-op-let",
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fxshl"), []any{alSym("lambda"), []any{alSym("a"), alSym("b")}, 0}}},
				[]any{alSym("fx*"), alSym("x"), 8},
			},
			laws,
		),
		xaoStCheckProg(
			"def-typed-int-laws",
			"(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f1"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("requires"), []any{alSym(">="), alSym("x"), 0}},
					0,
				},
				[]any{
					alSym("def-"),
					alSym("f2"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("x"),
				},
			},
			laws,
		),
		func() any {
			opt, _st, ok := xaoOptimizeExpr([]any{alSym("fx*"), alSym("x"), 8}, laws, 0, 0)
			return xaoStReport(
				"zero-cap-cutoff-safe",
				alAnd(ok, func() any { return alEqual(opt, []any{alSym("fx*"), alSym("x"), 8}) }),
				"cutoff preserved expr",
			)
		}(),
		xaoStKept(
			"untyped-rev-rev-kept",
			[]any{alSym("reverse"), []any{alSym("reverse"), alSym("x")}},
			laws,
		),
		xaoStKept("untyped-append-nil-r-kept", []any{alSym("append"), alSym("x"), nil}, laws),
		xaoStKept(
			"improper-list-rev-rev-kept",
			[]any{alSym("reverse"), []any{alSym("reverse"), []any{alSym("quote"), alCons(1, 2)}}},
			laws,
		),
		xaoStKept(
			"improper-list-append-nil-r-kept",
			[]any{alSym("append"), []any{alSym("quote"), alCons(1, 2)}, nil},
			laws,
		),
		xaoStKept(
			"proper-list-rev-rev-keeps-copy",
			[]any{alSym("reverse"), []any{alSym("reverse"), []any{alSym("list"), alSym("a"), alSym("b")}}},
			laws,
		),
		xaoStKept(
			"proper-list-append-keeps-copy",
			[]any{alSym("append"), []any{alSym("cons"), alSym("a"), nil}, nil},
			laws,
		),
		xaoStCheckProg(
			"list-copy-identity",
			"(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("a"), alSym("b")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("xs"), []any{alSym("list"), alSym("a"), alSym("b")}}},
						[]any{
							alSym("list"),
							[]any{alSym("eq"), alSym("xs"), []any{alSym("append"), alSym("xs"), nil}},
							[]any{alSym("eq"), alSym("xs"), []any{alSym("reverse"), []any{alSym("reverse"), alSym("xs")}}},
						},
					},
				},
			},
			laws,
		),
		xaoStKept("trapping-cond-if-same-kept", []any{alSym("if"), []any{alSym("car"), 42}, 1, 1}, laws),
		xaoStKept(
			"trapping-cdr-car-cons-kept",
			[]any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("car"), 42}}},
			laws,
		),
		xaoStKept(
			"trapping-car-cdr-cons-kept",
			[]any{alSym("cdr"), []any{alSym("cons"), []any{alSym("car"), 42}, 1}},
			laws,
		),
		xaoStKept(
			"impure-fxadd-assoc-kept",
			[]any{alSym("fx+"), []any{alSym("fx+"), alSym("a"), alSym("b")}, []any{alSym("print"), 1}},
			laws,
		),
		xaoStCheckProg(
			"bignum-fxmul-zero-kept",
			"(def f ((x i64) (y i64)) (fx* (+ x y) 0))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					[]any{alSym("fx*"), []any{alSym("+"), alSym("x"), alSym("y")}, 0},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"typed-fxmul-distrib-factor",
			"(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{
						[]any{alSym("a"), alSym("i64")},
						[]any{alSym("b"), alSym("i64")},
						[]any{alSym("c"), alSym("i64")},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), alSym("a"), []any{alSym("fx+"), alSym("b"), alSym("c")}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"bind-shadows-intvar",
			"(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					[]any{
						alSym("bind"),
						[]any{alSym("x"), alSym("y")},
						[]any{alSym("values"), "a", 1},
						[]any{alSym("fx+"), alSym("x"), 0},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"bind-preserves-outer-intvar",
			"(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("bind"), []any{alSym("a"), alSym("b")}, []any{alSym("values"), 1, 2}, alSym("x")},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"match-pat-shadows-intvar",
			"(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("p"), alSym("any")}},
					[]any{
						alSym("match"),
						alSym("p"),
						[]any{[]any{alSym("cons"), alSym("x"), alSym("y")}, []any{alSym("fx+"), alSym("x"), 0}},
						[]any{alSym("_"), 0},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"let-shadow-kills-intvar",
			"(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					[]any{alSym("let"), []any{[]any{alSym("x"), "str"}}, []any{alSym("fx+"), alSym("x"), 0}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"recv-match-pat-kills-intvar",
			"(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("!actors"),
					[]any{alSym("recv-match"), []any{alSym("x"), []any{alSym("fx+"), alSym("x"), 0}}},
				},
			},
			laws,
		),
		xaoAllPass(
			xaoStCheckProg(
				"fix-result-exact-arity-3arg-kept",
				"(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))",
				[]any{
					[]any{
						alSym("def"),
						alSym("f"),
						[]any{[]any{alSym("a"), alSym("i64")}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("y"), []any{alSym("fx+"), alSym("a"), 1, 2}}},
							[]any{alSym("fx*"), alSym("y"), 0},
						},
					},
				},
				laws,
			),
			xaoStCheckProg(
				"fix-result-exact-arity-2arg-opt",
				"(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))",
				[]any{
					[]any{
						alSym("def"),
						alSym("f"),
						[]any{[]any{alSym("a"), alSym("i64")}},
						[]any{alSym("let"), []any{[]any{alSym("y"), []any{alSym("fx+"), alSym("a"), 1}}}, 0},
					},
				},
				laws,
			),
		),
		xaoStCheckProg(
			"data-variant-top-shadow",
			"(data Foo (car (x i64))) (def f (a) (car (cons a 1)))",
			[]any{
				[]any{alSym("data"), alSym("foo"), []any{alSym("car"), []any{alSym("x"), alSym("i64")}}},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("a")},
					[]any{alSym("car"), []any{alSym("cons"), alSym("a"), 1}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"letstar-bind-verify-int",
			"(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{
						alSym("let*"),
						[]any{[]any{alSym("a"), alSym("x")}, []any{alSym("b"), alSym("a")}},
						alSym("b"),
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"list-param-rev-rev-kept",
			"(def f ((xs list)) (reverse (reverse xs)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("xs"), alSym("list")}},
					[]any{alSym("reverse"), []any{alSym("reverse"), alSym("xs")}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"list-param-append-nil-kept",
			"(def f ((xs list)) (append xs nil))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("xs"), alSym("list")}},
					[]any{alSym("append"), alSym("xs"), nil},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"unchecked-let-ann-kept",
			"(def f () (let (((x i64) \"boom\")) (fx* x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					nil,
					[]any{
						alSym("let"),
						[]any{[]any{[]any{alSym("x"), alSym("i64")}, "boom"}},
						[]any{alSym("fx*"), alSym("x"), 0},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"unchecked-letstar-ann-kept",
			"(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					nil,
					[]any{
						alSym("let*"),
						[]any{[]any{[]any{alSym("x"), alSym("i64")}, "boom"}},
						[]any{alSym("fx+"), alSym("x"), 0},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"unchecked-lambda-ann-kept",
			"(def f () (lambda ((x i64)) (fx* x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					nil,
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("i64")}},
						[]any{alSym("fx*"), alSym("x"), 0},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"lambda-param-kills-intvar",
			"(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					[]any{
						alSym("funcall"),
						[]any{alSym("lambda"), []any{alSym("x")}, []any{alSym("fx+"), alSym("x"), 0}},
						"s",
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"letstar-shadow-kills-outer-intvar",
			"(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					nil,
					[]any{
						alSym("let*"),
						[]any{[]any{alSym("x"), 1}, []any{alSym("x"), "s"}},
						[]any{alSym("fx+"), alSym("x"), 0},
					},
				},
			},
			laws,
		),
		func() any {
			t1 := xaoVerifyRewrite(
				[]any{alSym("fx+"), []any{alSym("fx/"), 1, 0}, []any{alSym("car"), 5}},
				[]any{alSym("fx+"), []any{alSym("car"), 5}, []any{alSym("fx/"), 1, 0}},
				[]any{
					[]any{
						[]any{alSym("fx+"), []any{alSym("fx/"), 1, 0}, []any{alSym("car"), 5}},
						[]any{alSym("fx+"), []any{alSym("car"), 5}, []any{alSym("fx/"), 1, 0}},
						alSym("fxadd-comm"),
						alSym("fwd"),
					},
				},
				laws,
			)
			t2 := xaoVerifyRewrite(
				[]any{alSym("+"), []any{alSym("len"), 5}, []any{alSym("car"), 5}},
				[]any{alSym("+"), []any{alSym("car"), 5}, []any{alSym("len"), 5}},
				[]any{
					[]any{
						[]any{alSym("+"), []any{alSym("len"), 5}, []any{alSym("car"), 5}},
						[]any{alSym("+"), []any{alSym("car"), 5}, []any{alSym("len"), 5}},
						alSym("add-comm"),
						alSym("fwd"),
					},
				},
				laws,
			)
			ok := ((t1 == nil) && (t2 == nil))
			return xaoStReport("comm-trap-order-guarded", ok, "fxadd-comm and add-comm reject trapping operands")
		}(),
		xaoStCheckProg(
			"allowbig-struct-ret-int-not-fix",
			"(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))",
			[]any{
				[]any{
					alSym("defstruct"),
					alSym("pair2"),
					[]any{alSym("a"), alSym("i64")},
					[]any{alSym("b"), alSym("i64")},
				},
				[]any{
					alSym("def"),
					alSym("mk"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("pair2"),
					[]any{
						alSym("make-pair2"),
						[]any{alSym("fx+"), alSym("x"), 0},
						[]any{alSym("fx*"), alSym("y"), 0},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"int-result-exact-arity-len-kept",
			"(def f (x) (let ((y (len x 1))) (fx+ y 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("x")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("y"), []any{alSym("len"), alSym("x"), 1}}},
						[]any{alSym("fx+"), alSym("y"), 0},
					},
				},
			},
			laws,
		),
		func() any {
			impLet := alCons(alSym("let"), alCons(alCons([]any{alSym("x"), []any{alSym("print"), 1}}, alSym("bad")), []any{1}))
			return xaoStReport(
				"improper-let-impure",
				(xaoPureExprP(impLet) == nil),
				"improper let rejected as impure",
			)
		}(),
		xaoStCheckProg(
			"match-pattern-preserved",
			"(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("p")},
					[]any{
						alSym("match"),
						alSym("p"),
						[]any{[]any{alSym("cons"), []any{alSym("fx+"), 1, 0}, alSym("y")}, 5},
						[]any{alSym("_"), 0},
					},
				},
			},
			laws,
		),
		func() any {
			sh := xaoCollectTopShadow(
				[]any{[]any{alSym("defstruct"), alSym("mybox"), []any{alSym("val"), alSym("i64")}}},
				map[any]any{},
			)
			ok := (alHas(sh, alSym("mybox")) &&
				alHas(sh, alSym("make-mybox")) &&
				alHas(sh, alSym("mybox-p")) &&
				alHas(sh, alSym("mybox-val")) &&
				alHas(sh, alSym("mybox-with-val")))
			return xaoStReport("struct-top-shadow-complete", ok, "struct ctor/pred/accessor/updater shadowed")
		}(),
		xaoStCheckProg(
			"shadow-t-if-true-kept",
			"(def f (t) (if t 1 2))",
			[]any{[]any{alSym("def"), alSym("f"), []any{true}, []any{alSym("if"), true, 1, 2}}},
			laws,
		),
		xaoStCheckProg(
			"shadow-nil-append-kept",
			"(def f (nil) (append nil (list 1)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{nil},
					[]any{alSym("append"), nil, []any{alSym("list"), 1}},
				},
			},
			laws,
		),
	)
}

// t1: macro-call guard, custom-law honesty
// !caps: (!io !fs-ro !try)
func xaoStTestMacroGuardAndLaws(laws any) any {
	src1 := alCat("(defmacro nm (x) (if (pairp x) (len x) -1))", "(defmacro qq (x) (quasiquote (quote (unquote x))))", "(def f ((x int)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))", "(def g ((x int)) (fx+ x 0))")
	exp1 := []any{
		[]any{
			alSym("defmacro"),
			alSym("nm"),
			[]any{alSym("x")},
			[]any{alSym("if"), []any{alSym("pairp"), alSym("x")}, []any{alSym("len"), alSym("x")}, -1},
		},
		[]any{
			alSym("defmacro"),
			alSym("qq"),
			[]any{alSym("x")},
			[]any{alSym("quasiquote"), []any{alSym("quote"), []any{alSym("unquote"), alSym("x")}}},
		},
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{[]any{alSym("x"), alSym("int")}},
			[]any{
				alSym("list"),
				[]any{alSym("nm"), []any{alSym("fx+"), 1, 2}},
				[]any{alSym("qq"), []any{alSym("fx+"), alSym("x"), 0}},
				[]any{alSym("fx+"), alSym("x"), 0},
			},
		},
		[]any{alSym("def"), alSym("g"), []any{[]any{alSym("x"), alSym("int")}}, alSym("x")},
	}
	p1 := xaoParseLisp(src1)
	r1 := func() any {
		if (alHead(p1) == nil) {
			return nil
		} else {
			of, sv, cr := xaoOptimizeProgramGuarded(alTail(p1), laws, 4, 250, nil, ".")
			return alEqual(of, exp1)
		}
	}()
	a1 := xaoStReport("macro-call-args-not-rewritten", r1, "defs calling macros are kept verbatim")
	src2 := "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))"
	exp2 := []any{
		[]any{alSym("import"), alSym("nosuchmod")},
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{[]any{alSym("x"), alSym("int")}},
			[]any{alSym("mystery"), []any{alSym("fx+"), 1, 2}},
		},
		[]any{
			alSym("def"),
			alSym("g"),
			[]any{[]any{alSym("x"), alSym("int")}},
			[]any{alSym("fx+"), alSym("x"), 0},
		},
	}
	p2 := xaoParseLisp(src2)
	r2 := func() any {
		if (alHead(p2) == nil) {
			return nil
		} else {
			of, sv, cr := xaoOptimizeProgramGuarded(alTail(p2), laws, 4, 250, nil, ".")
			return (alEqual(of, exp2) && (alAt(sv, 1) == 0) && (alAt(sv, 2) == 0) && (cr == nil))
		}
	}()
	a2 := xaoStReport(
		"unresolved-import-unknown-head-kept",
		r2,
		"unresolved import fails closed (unknown heads and builtins kept verbatim)",
	)
	bad := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("bad-inc"),
				[]any{alSym("x")},
				[]any{alSym("+"), alSym("x"), 1},
				alSym("x"),
			},
		},
	)
	a3 := xaoStReport(
		"custom-law-differential-reject",
		(alHead(bad) == nil),
		"(law bad (x) (+ x 1) x) rejected",
	)
	good := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("dsq-t1"),
				[]any{alSym("x")},
				[]any{alSym("+"), []any{alSym("*"), alSym("x"), 2}, []any{alSym("*"), alSym("x"), 2}},
				[]any{alSym("*"), alSym("x"), 4},
			},
		},
	)
	r4 := func() any {
		if (alHead(good) == nil) {
			return nil
		} else {
			p4 := xaoParseLisp("(def f ((x int)) -> int (+ (* x 2) (* x 2)))")
			of, sv, cr := xaoOptimizeProgramGuarded(alTail(p4), xaoAppendFast(laws, alTail(good)), 4, 250, nil, ".")
			return ((alAt(sv, 1) == 1) && (alAt(sv, 2) == 0) && (alAt(sv, 5) == 1))
		}
	}()
	a4 := xaoStReport(
		"custom-law-rewrite-not-counted-verified",
		r4,
		"rewritten=1 verified=0 unverified_custom=1",
	)
	src5 := alCat("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))", "(gen dm)", "(def f ((x int)) (dm (+ x 0)))", "(def g ((x int)) (+ x 0))")
	exp5 := []any{
		[]any{
			alSym("defmacro"),
			alSym("gen"),
			[]any{alSym("name")},
			[]any{
				alSym("quasiquote"),
				[]any{
					alSym("defmacro"),
					[]any{alSym("unquote"), alSym("name")},
					[]any{alSym("x")},
					[]any{alSym("quasiquote"), []any{alSym("quote"), []any{alSym("unquote"), alSym("x")}}},
				},
			},
		},
		[]any{alSym("gen"), alSym("dm")},
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{[]any{alSym("x"), alSym("int")}},
			[]any{alSym("dm"), []any{alSym("+"), alSym("x"), 0}},
		},
		[]any{
			alSym("def"),
			alSym("g"),
			[]any{[]any{alSym("x"), alSym("int")}},
			[]any{alSym("+"), alSym("x"), 0},
		},
	}
	p5 := xaoParseLisp(src5)
	r5 := func() any {
		if (alHead(p5) == nil) {
			return nil
		} else {
			of, sv, cr := xaoOptimizeProgramGuarded(alTail(p5), laws, 4, 250, true, ".")
			return (alEqual(of, exp5) &&
				(alAt(sv, 0) == 2) &&
				(alAt(sv, 1) == 0) &&
				(alAt(sv, 2) == 0) &&
				(cr == nil))
		}
	}()
	a5 := xaoStReport(
		"macro-generated-macro-args-not-rewritten",
		r5,
		"a top-level macro call fails closed: every def kept, no Lean records",
	)
	bigl := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("bigonly"),
				[]any{alSym("x")},
				[]any{alSym("fxand"), []any{alSym("*"), alSym("x"), alSym("x")}, 1024},
				0,
			},
		},
	)
	a6 := xaoStReport(
		"custom-law-big-values-rejected",
		(alHead(bigl) == nil),
		"(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)",
	)
	fxw := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("fxwrap"),
				[]any{alSym("x")},
				[]any{alSym("fx*"), alSym("x"), alSym("x")},
				[]any{alSym("*"), alSym("x"), alSym("x")},
			},
		},
	)
	a7 := xaoStReport(
		"custom-law-fx-wrap-semantics",
		(alHead(fxw) == nil),
		"fx* wraps at 61 bits, * does not",
	)
	okl := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("fxcomm2"),
				[]any{alSym("x"), alSym("y")},
				[]any{alSym("fx*"), alSym("x"), alSym("y")},
				[]any{alSym("fx*"), alSym("y"), alSym("x")},
			},
			[]any{
				alSym("law"),
				alSym("adist"),
				[]any{alSym("x"), alSym("y"), alSym("z")},
				[]any{alSym("*"), alSym("x"), []any{alSym("+"), alSym("y"), alSym("z")}},
				[]any{
					alSym("+"),
					[]any{alSym("*"), alSym("x"), alSym("y")},
					[]any{alSym("*"), alSym("x"), alSym("z")},
				},
			},
		},
	)
	a8 := xaoStReport(
		"custom-law-valid-accepted",
		(!(alHead(okl) == nil)),
		"valid fx/generic laws accepted",
	)
	lenl := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("lenlaw"),
				[]any{alSym("x")},
				[]any{alSym("len"), alSym("x")},
				[]any{alSym("len"), alSym("x")},
			},
		},
	)
	a9 := xaoStReport(
		"custom-law-unsupported-op-noted",
		((!(alHead(lenl) == nil)) && alEqual(xaoLsUnsupported(xaoLawLhs(alHead(alTail(lenl)))), "len")),
		"laws with unevaluable operators are reported as unchecked",
	)
	return alAnd(
		a1,
		func() any {
			return alAnd(
				a2,
				func() any {
					return alAnd(
						a3,
						func() any {
							return alAnd(
								a4,
								func() any {
									return alAnd(
										a5,
										func() any {
											return alAnd(
												a6,
												func() any {
													return alAnd(
														a7,
														func() any {
															return alAnd(
																a8,
																func() any {
																	return alAnd(
																		a9,
																		func() any {
																			return xaoStCheckProg(
																				"quasiquote-template-kept",
																				"(def f ((x int)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))",
																				[]any{
																					[]any{
																						alSym("def"),
																						alSym("f"),
																						[]any{[]any{alSym("x"), alSym("int")}},
																						[]any{
																							alSym("list"),
																							[]any{
																								alSym("quasiquote"),
																								[]any{
																									alSym("a"),
																									[]any{alSym("unquote"), []any{alSym("fx+"), alSym("x"), 0}},
																									[]any{alSym("fx+"), 1, 2},
																								},
																							},
																							alSym("x"),
																						},
																					},
																				},
																				laws,
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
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

// Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive.
// local
func xaoStExtractionCostOverflow() bool {
	maxCost := 1152921504606846975
	args := []any{0, 0}
	var slots []int64 = i64VecMake(4, -1) // !unique
	var slots_2 []int64 = alPut(slots, 0, maxCost) // !unique
	var sparse XaoUniqSparseCosts = alPut(map[any]any{}, 0, alCons(maxCost, 0))
	d := xaoCostRelaxAll(
		nil,
		nil,
		nil,
		1,
		1,
		args,
		10,
		map[any]any{},
		slots_2,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
		1,
	)
	s := xaoCostRelaxSparse(
		nil,
		nil,
		nil,
		1,
		1,
		args,
		10,
		map[any]any{},
		sparse,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
		1,
	)
	return ((xaoCostBestNid(d, 1) == -1) && (!(alHas(s, 1))))
}

// Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
// !caps: !io
func xaoStTestEmitLeanProof(laws any) any {
	src := alCat("(def calc ((a i64) (b i64) (c i64)) -> i64\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n", "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n", "(def app-id ((x i64)) -> i64 (fx- x x))\n", "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n", "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n")
	pres := xaoParseLisp(src)
	condSrc := "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n"
	presCond := xaoParseLisp(condSrc)
	if ((alHead(pres) == nil) || (alHead(presCond) == nil)) {
		return xaoStReport("emit-lean-proof-cert", nil, "parse failed")
	} else {
		_oforms, sv, crecs := xaoOptimizeProgramCert(alTail(pres), laws, 4, 250)
		oformsC, svC, _crecsC := xaoOptimizeProgramCert(alTail(presCond), laws, 4, 250)
		_oformsNc, _dcNc, rcntNc, _vcNc, _onNc, _nnNc := xaoOptimizeProgram(alTail(presCond), laws, 4, 250)
		rcnt := alAt(sv, 1)
		vcnt := alAt(sv, 2)
		leanTxt := xaoEmitLeanProofText(crecs, laws)
		hasImp := xaoStrContainsP(leanTxt, "import alien_opt_rules")
		hasNs := xaoStrContainsP(leanTxt, "namespace AlienOptCert")
		hasMan := xaoStrContainsP(leanTxt, "theorem opt_cert_laws_certified")
		hasCalc := xaoStrContainsP(leanTxt, "theorem opt_calc_v_sound")
		hasDead := xaoStrContainsP(leanTxt, "theorem opt_dead_br_sound")
		hasApp := xaoStrContainsP(leanTxt, "theorem opt_app_id_sound")
		hasSlet := alAnd(
			xaoStrContainsP(leanTxt, "theorem opt_strict_let_sound (p_x : OptVal)"),
			func() any {
				return alAnd(
					xaoStrContainsP(leanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)"),
					func() any {
						return xaoStrContainsP(leanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))")
					},
				)
			},
		)
		hasHy := xaoStrContainsP(
			leanTxt,
			"theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)",
		)
		hasAx := xaoStrContainsP(leanTxt, "#print axioms opt_calc_v_sound")
		noSorry := ((!(alTruthy(xaoStrContainsP(leanTxt, "sorry")))) &&
			(!(alTruthy(xaoStrContainsP(leanTxt, "admit")))) &&
			(!(alTruthy(xaoStrContainsP(leanTxt, "axiom ")))))
		condReverted := (alEqual(oformsC, alTail(presCond)) &&
			(alAt(svC, 1) == 0) &&
			(alAt(svC, 2) == 0) &&
			(rcntNc == 1))
		pass := alAnd(
			(rcnt == 5),
			func() any {
				return alAnd(
					(vcnt == 5),
					func() any {
						return alAnd(
							hasImp,
							func() any {
								return alAnd(
									hasNs,
									func() any {
										return alAnd(
											hasMan,
											func() any {
												return alAnd(
													hasCalc,
													func() any {
														return alAnd(
															hasDead,
															func() any {
																return alAnd(
																	hasApp,
																	func() any {
																		return alAnd(
																			hasSlet,
																			func() any {
																				return alAnd(
																					hasHy,
																					func() any {
																						return alAnd(
																							hasAx,
																							func() any {
																								return alAnd(
																									noSorry,
																									func() any {
																										return alAnd(condReverted, func() any { return xaoStExtractionCostOverflow() })
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		return xaoStReport(
			"emit-lean-proof-cert",
			pass,
			func() any { if alTruthy(pass) { return alCat("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, ", alStr(alLen(leanTxt)), " B)") }; return "FAILED Lean 4 certificate generation checks" }(),
		)
	}
}

// Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
// !caps: !io
func xaoStTestSprint234(laws any) any {
	vecOpsOk := alAnd(
		xaoPureOpP(alSym("f32-vec-make")),
		func() any {
			return alAnd(
				xaoPureOpP(alSym("f32-vec-from-list")),
				func() any {
					return alAnd(
						xaoPureOpP(alSym("f32-vecp")),
						func() any {
							return alAnd(
								xaoPureOpP(alSym("f32-vec-len")),
								func() any {
									return alAnd(
										xaoPureOpP(alSym("f32-vec-ref")),
										func() any {
											return alAnd(
												xaoPureOpP(alSym("f32-vec-set")),
												func() any {
													return alAnd(
														xaoPureOpP(alSym("f32-vec-dot")),
														func() any {
															return alAnd(
																xaoPureOpP(alSym("f32-vec-add")),
																func() any {
																	return alAnd(
																		xaoPureOpP(alSym("f32-vec-scale")),
																		func() any {
																			return alAnd(
																				xaoPureOpP(alSym("f32-vec-sum")),
																				func() any {
																					return alAnd(
																						xaoPureOpP(alSym("i32-vec-make")),
																						func() any {
																							return alAnd(
																								xaoPureOpP(alSym("i32-vec-from-list")),
																								func() any {
																									return alAnd(
																										xaoPureOpP(alSym("i32-vecp")),
																										func() any {
																											return alAnd(
																												xaoPureOpP(alSym("i32-vec-len")),
																												func() any {
																													return alAnd(
																														xaoPureOpP(alSym("i32-vec-ref")),
																														func() any {
																															return alAnd(
																																xaoPureOpP(alSym("i32-vec-set")),
																																func() any {
																																	return alAnd(
																																		xaoPureOpP(alSym("i32-vec-add")),
																																		func() any {
																																			return alAnd(
																																				xaoPureOpP(alSym("i32-vec-dot")),
																																				func() any {
																																					return alAnd(
																																						xaoPureOpP(alSym("i32-vec-sum")),
																																						func() any {
																																							return alAnd(
																																								xaoPureOpP(alSym("u8-vec-make")),
																																								func() any {
																																									return alAnd(
																																										xaoPureOpP(alSym("u8-vec-from-list")),
																																										func() any {
																																											return alAnd(
																																												xaoPureOpP(alSym("u8-vecp")),
																																												func() any {
																																													return alAnd(
																																														xaoPureOpP(alSym("u8-vec-len")),
																																														func() any {
																																															return alAnd(
																																																xaoPureOpP(alSym("u8-vec-ref")),
																																																func() any {
																																																	return alAnd(
																																																		xaoPureOpP(alSym("u8-vec-set")),
																																																		func() any {
																																																			return alAnd(
																																																				xaoPureOpP(alSym("u8-vec-find")),
																																																				func() any {
																																																					return alAnd(
																																																						xaoPureOpP(alSym("u8-vec-sum")),
																																																						func() any {
																																																							return alAnd(
																																																								xaoPureExprP([]any{alSym("f32-vec-dot"), alSym("a"), alSym("b")}),
																																																								func() any {
																																																									return alAnd(
																																																										xaoPureExprP([]any{alSym("i32-vec-sum"), alSym("v")}),
																																																										func() any {
																																																											return alAnd(
																																																												xaoPureExprP([]any{alSym("u8-vec-find"), alSym("buf"), 65, 0}),
																																																												func() any {
																																																													return alAnd(
																																																														xaoPureExprP([]any{alSym("with-arena"), []any{alSym("+"), alSym("x"), 0}}),
																																																														func() any {
																																																															return alAnd(
																																																																(xaoPureExprP([]any{alSym("with-arena"), []any{alSym("print"), 1}}) == nil),
																																																																func() any {
																																																																	return alAnd(
																																																																		(xaoPureExprP([]any{alSym("recv-match"), []any{alSym("_"), 1}}) == nil),
																																																																		func() any {
																																																																			return alAnd(
																																																																				(xaoPureExprP([]any{alSym("module"), alSym("m")}) == nil),
																																																																				func() any {
																																																																					return alAnd(
																																																																						(xaoPureExprP([]any{alSym("import"), alSym("m")}) == nil),
																																																																						func() any {
																																																																							return alAnd(
																																																																								(xaoPureExprP([]any{alSym("defvar"), alSym("g"), 1}) == nil),
																																																																								func() any {
																																																																									return alAnd(
																																																																										(xaoPureExprP([]any{alSym("setq"), alSym("x"), 1}) == nil),
																																																																										func() any {
																																																																											return alAnd(
																																																																												(xaoPureExprP([]any{alSym("while"), nil, 1}) == nil),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaoValidCapSpecP(alSym("!dyn")),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaoValidCapSpecP([]any{alSym("!io"), alSym("!dyn")}),
																																																																																func() any {
																																																																																	return ((xaoValidCapSpecP(alSym("!pure")) == nil) &&
																																																																																		(xaoValidCapSpecP([]any{alSym("!pure"), alSym("!io")}) == nil))
																																																																																},
																																																																															)
																																																																														},
																																																																													)
																																																																												},
																																																																											)
																																																																										},
																																																																									)
																																																																								},
																																																																							)
																																																																						},
																																																																					)
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	t1 := xaoStReport(
		"sp234-27vecs-and-purity",
		vecOpsOk,
		"27 packed vecs + with-arena/recv-match/module/cap purity checks ok",
	)
	t2 := xaoStCheckOpt(
		"sp234-pred-if-same",
		[]any{
			alSym("let"),
			[]any{[]any{alSym("c"), 1}},
			[]any{
				alSym("if"),
				alSym("c"),
				[]any{alSym("f32-vecp"), alSym("x")},
				[]any{alSym("f32-vecp"), alSym("x")},
			},
		},
		[]any{alSym("let"), []any{[]any{alSym("c"), 1}}, []any{alSym("f32-vecp"), alSym("x")}},
		laws,
	)
	t3 := alAnd(
		xaoStCheckOpt(
			"sp234-partial-vec-cond-guarded",
			[]any{alSym("if"), []any{alSym("f32-vec-ref"), alSym("v"), 0}, 1, 1},
			[]any{alSym("if"), []any{alSym("f32-vec-ref"), alSym("v"), 0}, 1, 1},
			laws,
		),
		func() any {
			return alAnd(
				xaoStCheckOpt(
					"sp234-partial-vec-carcons-guarded",
					[]any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("f32-vec-ref"), alSym("v"), 0}}},
					[]any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("f32-vec-ref"), alSym("v"), 0}}},
					laws,
				),
				func() any {
					return xaoStCheckOpt(
						"sp234-partial-vec-ifsame-opt",
						[]any{
							alSym("let"),
							[]any{[]any{alSym("c"), 1}},
							[]any{
								alSym("if"),
								alSym("c"),
								[]any{alSym("f32-vec-ref"), alSym("v"), 0},
								[]any{alSym("f32-vec-ref"), alSym("v"), 0},
							},
						},
						[]any{alSym("let"), []any{[]any{alSym("c"), 1}}, []any{alSym("f32-vec-ref"), alSym("v"), 0}},
						laws,
					)
				},
			)
		},
	)
	t4 := xaoStCheckOpt(
		"sp234-arena-recv-zero-guarded",
		[]any{
			alSym("list"),
			[]any{alSym("*"), []any{alSym("with-arena"), []any{alSym("print"), 1}}, 0},
			[]any{alSym("*"), []any{alSym("recv-match"), []any{alSym("x"), alSym("x")}}, 0},
		},
		[]any{
			alSym("list"),
			[]any{alSym("*"), []any{alSym("with-arena"), []any{alSym("print"), 1}}, 0},
			[]any{alSym("*"), []any{alSym("recv-match"), []any{alSym("x"), alSym("x")}}, 0},
		},
		laws,
	)
	progSrc := alCat("(data (Option a) (None) (Some (val a)))\n", "(struct (Box a) (val a))\n", "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n", "  (with-arena\n", "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n", "      (fx+ x 0))))\n", "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n", "  (match o\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((Some v) (fx+ v 0))\n", "    (None 0)))\n", "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n", "  (funcall f (fx+ x 0)))\n", "(def recv-opt ((k i64)) -> i64 !actors\n", "  (recv-match\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((:after (fx+ 10 5)) (fx+ k 0))))\n", "(module Geo\n", "  (export norm2 Box make-box)\n", "  (import Extra :only (helper) :as ex)\n", "  (struct (Box a) (val a))\n", "  (def norm2 ((x i64)) -> i64\n", "    (fx+ x 0)))\n")
	expForms := []any{
		[]any{
			alSym("data"),
			[]any{alSym("option"), alSym("a")},
			[]any{alSym("none")},
			[]any{alSym("some"), []any{alSym("val"), alSym("a")}},
		},
		[]any{alSym("struct"), []any{alSym("box"), alSym("a")}, []any{alSym("val"), alSym("a")}},
		[]any{
			alSym("def"),
			alSym("ref-caps"),
			[]any{
				[]any{alSym("x"), alSym("i64"), []any{alSym(">"), alSym("x"), 0}},
				[]any{alSym("v"), alSym("!f32-vec")},
			},
			alSym("->"),
			[]any{alSym("i64"), []any{alSym(">="), alSym("result"), 0}},
			[]any{alSym("!io"), alSym("!fs-ro")},
			[]any{
				alSym("with-arena"),
				[]any{
					alSym("let"),
					[]any{[]any{[]any{alSym("tmp"), alSym("!i32-vec")}, []any{alSym("i32-vec-make"), 2, 0}}},
					alSym("x"),
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("match-when-opt"),
			[]any{[]any{alSym("o"), []any{alSym("option"), alSym("i64")}}, []any{alSym("k"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("match"),
				alSym("o"),
				[]any{
					[]any{alSym("some"), alSym("v")},
					alSym(":when"),
					[]any{alSym(">"), alSym("k"), 0},
					alSym("k"),
				},
				[]any{[]any{alSym("some"), alSym("v")}, []any{alSym("fx+"), alSym("v"), 0}},
				[]any{alSym("none"), 0},
			},
		},
		[]any{
			alSym("def"),
			alSym("dyn-call"),
			[]any{
				[]any{alSym("f"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64")}},
				[]any{alSym("x"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("!io"), alSym("!dyn")},
			[]any{alSym("funcall"), alSym("f"), alSym("x")},
		},
		[]any{
			alSym("def"),
			alSym("recv-opt"),
			[]any{[]any{alSym("k"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("!actors"),
			[]any{
				alSym("recv-match"),
				[]any{
					[]any{alSym("some"), alSym("v")},
					alSym(":when"),
					[]any{alSym(">"), alSym("k"), 0},
					alSym("k"),
				},
				[]any{[]any{alSym(":after"), 15}, alSym("k")},
			},
		},
		[]any{
			alSym("module"),
			alSym("geo"),
			[]any{alSym("export"), alSym("norm2"), alSym("box"), alSym("make-box")},
			[]any{
				alSym("import"),
				alSym("extra"),
				alSym(":only"),
				[]any{alSym("helper")},
				alSym(":as"),
				alSym("ex"),
			},
			[]any{alSym("struct"), []any{alSym("box"), alSym("a")}, []any{alSym("val"), alSym("a")}},
			[]any{
				alSym("def"),
				alSym("norm2"),
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				alSym("x"),
			},
		},
	}
	t5 := xaoStCheckProg("sp234-syntax-preserve-and-opt", progSrc, expForms, laws)
	modShSrc := "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))"
	modShExp := []any{
		[]any{
			alSym("module"),
			alSym("m"),
			[]any{alSym("export"), alSym("f"), alSym("car")},
			[]any{alSym("def"), alSym("car"), []any{alSym("p")}, alSym("p")},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("a")},
				[]any{alSym("car"), []any{alSym("cons"), alSym("a"), 1}},
			},
		},
	}
	t6 := xaoStCheckProg("sp234-module-local-shadow", modShSrc, modShExp, laws)
	impShSrc := "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))"
	impShExp := []any{
		[]any{
			alSym("module"),
			alSym("m"),
			[]any{alSym("export"), alSym("car")},
			[]any{alSym("def"), alSym("car"), []any{alSym("p")}, alSym("p")},
		},
		[]any{alSym("import"), alSym("m")},
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{alSym("a")},
			[]any{alSym("car"), []any{alSym("cons"), alSym("a"), 1}},
		},
	}
	t6b := xaoStCheckProg("sp234-import-shadow", impShSrc, impShExp, laws)
	shGen := xaoCollectTopShadow(
		[]any{
			[]any{alSym("struct"), []any{alSym("box"), alSym("a")}, []any{alSym("val"), alSym("a")}},
			[]any{
				alSym("data"),
				[]any{alSym("opt"), alSym("a")},
				[]any{alSym("n")},
				[]any{alSym("s"), []any{alSym("v"), alSym("a")}},
			},
			[]any{
				alSym("module"),
				alSym("q"),
				[]any{alSym("def"), alSym("h"), []any{alSym("x")}, alSym("x")},
			},
		},
		map[any]any{},
	)
	shOk := (alHas(shGen, alSym("box")) &&
		alHas(shGen, alSym("make-box")) &&
		alHas(shGen, alSym("box-val")) &&
		alHas(shGen, alSym("opt")) &&
		alHas(shGen, alSym("opt-p")) &&
		alHas(shGen, alSym("s-v")) &&
		alHas(shGen, alSym("q/h")))
	t7 := xaoStReport(
		"sp234-generic-and-mod-shadow",
		shOk,
		"generic Box/Opt and module shadows collected",
	)
	elseSrc := alCat("(data Wrapper (WrapElse (item any)))\n", "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n")
	elseExp := []any{
		[]any{
			alSym("data"),
			alSym("wrapper"),
			[]any{alSym("wrapelse"), []any{alSym("item"), alSym("any")}},
		},
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{[]any{alSym("else"), alSym("i64")}},
			[]any{
				alSym("match"),
				[]any{alSym("wrapelse"), "s"},
				[]any{[]any{alSym("wrapelse"), alSym("else")}, []any{alSym("fx*"), alSym("else"), 0}},
				[]any{alSym("else"), alSym("else")},
			},
		},
	}
	t8 := xaoStCheckProg("sp234-nested-else-pattern-shadow", elseSrc, elseExp, laws)
	return alAnd(
		t1,
		func() any {
			return alAnd(
				t2,
				func() any {
					return alAnd(
						t3,
						func() any {
							return alAnd(
								t4,
								func() any {
									return alAnd(
										t5,
										func() any {
											return alAnd(
												t6,
												func() any {
													return alAnd(t6b, func() any { return alAnd(t7, func() any { return t8 }) })
												},
											)
										},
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

// Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
// !caps: !io
func xaoStTestParallelParity(laws any) any {
	topSrc := alCat("(struct (Pair2 a) (fst a) (snd a))\n", "(def p0 ((x i64)) -> i64 (fx+ x 0))\n", "(def- p1 ((x i64)) -> i64 (fx* x 1))\n", "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n", "(def p3 ((x i64)) -> i64 (fx* x 8))\n", "(def p4 ((x i64)) -> i64 (fx- x x))\n", "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n", "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n", "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n", "(module SubMod\n", "  (export m0 m1)\n", "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def m1 ((x i64)) -> i64 (fx* x 4))\n", "  (def m2 ((x i64)) -> i64 (fx- x x))\n", "  (def m3 ((x i64)) -> i64 (fx* x 0))\n", "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n", "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n", "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n", "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n", "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n")
	modSrc := alCat("(module BigMod\n", "  (export b0 b1)\n", "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def b1 ((x i64)) -> i64 (fx* x 1))\n", "  (def b2 ((x i64)) -> i64 (fx* x 8))\n", "  (def b3 ((x i64)) -> i64 (fx- x x))\n", "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n", "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n", "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n", "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n")
	pres1 := xaoParseLisp(topSrc)
	pres2 := xaoParseLisp(modSrc)
	if ((alHead(pres1) == nil) || (alHead(pres2) == nil)) {
		return xaoStReport("parallel-pmap-vec-parity", nil, "parse failed")
	} else {
		f1 := alTail(pres1)
		f2 := alTail(pres2)
		imp1 := xaoFindImpureDefuns(f1)
		sh1 := xaoCollectTopShadow(f1, map[any]any{})
		imp2 := xaoFindImpureDefuns(f2)
		sh2 := xaoCollectTopShadow(f2, map[any]any{})
		bmap := xaoBuiltinLawNamesMap()
		parOf1, parSv1, parCr1 := xaoOptimizeProgramCert(f1, laws, 4, 250)
		seqOf1, seqCnt1, seqCr1 := xaoOptProgramSeqLoop(f1, laws, 4, 250, imp1, sh1, true, bmap, nil, nil, nil, 0, 0, 0)
		parOf2, parSv2, parCr2 := xaoOptimizeProgramCert(f2, laws, 4, 250)
		seqOf2, seqCnt2, seqCr2 := xaoOptProgramSeqLoop(f2, laws, 4, 250, imp2, sh2, true, bmap, nil, nil, nil, 0, 0, 0)
		parOf3, _dc3, rc3, vc3, on3, nn3 := xaoOptimizeProgram(f1, laws, 4, 250)
		leanP1 := xaoEmitLeanProofText(parCr1, laws)
		leanS1 := xaoEmitLeanProofText(seqCr1, laws)
		leanP2 := xaoEmitLeanProofText(parCr2, laws)
		leanS2 := xaoEmitLeanProofText(seqCr2, laws)
		task0 := xaoOptOneFormTask(
			[]any{
				alSym("def"),
				alSym("t0"),
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("x"), 0},
			},
			laws,
			4,
			250,
			nil,
			map[any]any{},
			true,
			bmap,
		)
		pass := (alEqual(parOf1, seqOf1) &&
			(alAt(parSv1, 0) == alAt(seqCnt1, 0)) &&
			(alAt(parSv1, 1) == alAt(seqCnt1, 1)) &&
			(alAt(parSv1, 2) == alAt(seqCnt1, 2)) &&
			alEqual(leanP1, leanS1) &&
			alEqual(parOf2, seqOf2) &&
			(alAt(parSv2, 0) == alAt(seqCnt2, 0)) &&
			(alAt(parSv2, 1) == alAt(seqCnt2, 1)) &&
			(alAt(parSv2, 2) == alAt(seqCnt2, 2)) &&
			alEqual(leanP2, leanS2) &&
			(alAt(parSv1, 0) == 17) &&
			(alAt(parSv1, 1) == 15) &&
			(rc3 == 16) &&
			(vc3 == 16) &&
			(nn3 < on3) &&
			(!(alEqual(parOf3, parOf1))) &&
			(alAt(task0, 1) == 1) &&
			(alAt(task0, 2) == 1))
		return xaoStReport(
			"parallel-pmap-vec-parity",
			pass,
			func() any { if alTruthy(pass) { return "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity" }; return "FAILED parallel pmap-vec parity" }(),
		)
	}
}

// Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
// vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
// !caps: (!io !fs !exec)
func xaoStTestEncoding(laws any) any {
	e1 := xaoStCheckText(
		"enc-user-f64-form-quoted",
		"(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)",
		"(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n",
		laws,
	)
	e2 := xaoStCheckText(
		"enc-dotted-float-tail",
		"(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)",
		"(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n",
		laws,
	)
	e3 := xaoStCheckText(
		"enc-vector-and-escapes",
		"(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)",
		"(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n",
		laws,
	)
	e4 := xaoStCheckText(
		"enc-string-mentions-sentinel",
		"(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)",
		"(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n",
		laws,
	)
	e5 := xaoStCheckText(
		"inf-literals-print-back",
		"(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))",
		"(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n",
		laws,
	)
	e6 := xaoStCheckText(
		"bar-escaped-bar-sentinel-text",
		"(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)",
		"(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n",
		laws,
	)
	e7 := xaoStCheckText(
		"bar-escaped-bar-tilde-text",
		"(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)",
		"(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n",
		laws,
	)
	e8 := xaoStCheckText(
		"bar-backslash-and-string-escapes",
		"(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)",
		"(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n",
		laws,
	)
	q1 := xaoParseProgram("(def f (x) (quote . b))")
	q2 := xaoParseProgram("(def f (x) '(quote . b))")
	q3 := xaoStReport(
		"quote-improper-clean-error",
		alAnd(
			(alHead(q1) == nil),
			func() any {
				return alAnd(
					alEqual(alTail(q1), "malformed quote: improper argument list"),
					func() any {
						return alHead(q2)
					},
				)
			},
		),
		func() any { if (alHead(q1) == nil) { return alTail(q1) }; return "malformed quote accepted" }(),
	)
	g1 := xaoStReport(
		"self-test-in-dir-guard",
		((xaoSelfTestDirOkP("/tmp") == nil) &&
			(xaoSelfTestDirOkP("/nonexistent-xyz-dir") == nil) &&
			(xaoSelfTestDirOkP("") == nil)),
		"world-writable, missing and empty dirs refused",
	)
	r1 := xaoParseProgram("(def f (x) (a . b))")
	r2 := xaoParseProgram("(def f (x) '(a . b) '(c . 1.5))")
	r3 := xaoParseProgram("(def f (x) (a . 1.5))")
	p1 := alAnd(
		(alHead(r1) == nil),
		func() any {
			return alAnd(alHead(r2), func() any { return (alHead(r3) == nil) })
		},
	)
	u1 := xaoStReport(
		"dotted-code-clean-error",
		p1,
		func() any { if (alHead(r1) == nil) { return alTail(r1) }; return "dotted code accepted" }(),
	)
	return alAnd(
		e1,
		func() any {
			return alAnd(
				e2,
				func() any {
					return alAnd(
						e3,
						func() any {
							return alAnd(
								e4,
								func() any {
									return alAnd(
										e5,
										func() any {
											return alAnd(
												e6,
												func() any {
													return alAnd(
														e7,
														func() any {
															return alAnd(
																e8,
																func() any {
																	return alAnd(q3, func() any { return alAnd(g1, func() any { return u1 }) })
																},
															)
														},
													)
												},
											)
										},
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

// Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
// print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
func xaoRcSnippets() any {
	return []any{
		"(def f (x) (+ x 1) '|;| (+ x 1000))",
		"(def zz () '|nil)|) (def y () 1)",
		"(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
		"(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
		"\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
		"(a",
		"\"abc",
		"(a |b)",
		")",
		"#(a . b)",
		"'",
		"(a '(",
		"|",
	}
}

// Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
func xaoRcSame(a any, b any) any {
	return (alEqual(a, b) && alEqual(formatProgram(a), formatProgram(b)))
}

// Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
// !caps: !try
func xaoRcCheck(txt any) any {
	b := xaTry(
		func() any {
			return parseLisp(txt)
		},
	)
	m := xaoParseLisp(txt)
	if alEq(alAt(b, 0), alSym("ok")) {
		if (alHead(m) == nil) {
			return "tool rejects input the compiler accepts"
		} else if alTruthy(xaoRcSame(alAt(b, 1), xaoFlDec(alTail(m)))) {
			return nil
		} else if (!(alTruthy(xaoRcSame(alAt(b, 1), xaoFlDec(alTail(m)))))) {
			return "AST differs from the compiler's reader"
		} else {
			return nil
		}
	} else if alTruthy(alHead(m)) {
		return "tool accepts input the compiler rejects"
	} else {
		return nil
	}
}

// Run reader-parity checks across every snippet in the built-in edge-case corpus.
// !caps: !try
func xaoRcCheckAll(items any, i any) any {
	if (items == nil) {
		return nil
	} else {
		e := xaoRcCheck(alHead(items))
		if (e == nil) {
			return xaoRcCheckAll(alTail(items), alWrap((i + 1)))
		} else {
			return alCat("snippet ", alStr(i), ": ", e)
		}
	}
}

// Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
// !caps: !fs-ro
func xaoRcCorpusPath() any {
	if (!(sysStat("tests/reader_corpus.aln") == nil)) {
		return "tests/reader_corpus.aln"
	} else if (!(sysStat("../tests/reader_corpus.aln") == nil)) {
		return "../tests/reader_corpus.aln"
	} else {
		return nil
	}
}

// Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
// !caps: (!io !fs-ro !try)
func xaoStTestReaderParity(laws any) any {
	e1 := xaoRcCheckAll(xaoRcSnippets(), 0)
	cp := xaoRcCorpusPath()
	e2 := func() any { if (cp == nil) { return nil }; return xaoRcCheck(readFile(cp)) }()
	r1 := xaoStCheckText(
		"bar-symbols-kept-in-print-back",
		"(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))",
		"(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n",
		laws,
	)
	r2 := xaoStCheckText(
		"bar-symbols-and-floats-with-opt",
		"(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))",
		"(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n",
		laws,
	)
	ok := ((e1 == nil) && (e2 == nil))
	if (cp == nil) {
		print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
	} else {
		print(alCat(func() any { if (e2 == nil) { return "[PASS] " }; return "[FAIL] " }(), "reader-corpus ", cp, func() any { if (e2 == nil) { return "" }; return alCat(": ", e2) }()))
	}
	print(alCat(func() any { if (e1 == nil) { return "[PASS] " }; return "[FAIL] " }(), "reader-snippets", func() any { if (e1 == nil) { return "" }; return alCat(": ", e1) }()))
	return alAnd(ok, func() any { return alAnd(r1, func() any { return r2 }) })
}

// Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
// !caps: (!io !fs !try)
func xaoStTestR5R4Soundness(laws any, tmpDir any) any {
	mvSrc := alCat("(def ret2 () (values 10 20))\n", "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n", "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n", "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n", "(def f-tail () (append nil (ret2)))\n", "(def mv-vals () (append nil (values 1 2)))\n", "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n")
	mvExp := []any{
		[]any{alSym("def"), alSym("ret2"), nil, []any{alSym("values"), 10, 20}},
		[]any{
			alSym("def"),
			alSym("mv-append"),
			nil,
			[]any{
				alSym("bind"),
				[]any{alSym("a"), alSym("b")},
				[]any{alSym("append"), nil, []any{alSym("ret2")}},
				[]any{alSym("list"), alSym("a"), alSym("b")},
			},
		},
		[]any{
			alSym("def"),
			alSym("mv-car-cons"),
			nil,
			[]any{
				alSym("bind"),
				[]any{alSym("a"), alSym("b")},
				[]any{alSym("car"), []any{alSym("cons"), []any{alSym("ret2")}, 1}},
				[]any{alSym("list"), alSym("a"), alSym("b")},
			},
		},
		[]any{
			alSym("def"),
			alSym("mv-cdr-cons"),
			nil,
			[]any{
				alSym("bind"),
				[]any{alSym("a"), alSym("b")},
				[]any{alSym("cdr"), []any{alSym("cons"), 1, []any{alSym("ret2")}}},
				[]any{alSym("list"), alSym("a"), alSym("b")},
			},
		},
		[]any{alSym("def"), alSym("f-tail"), nil, []any{alSym("append"), nil, []any{alSym("ret2")}}},
		[]any{
			alSym("def"),
			alSym("mv-vals"),
			nil,
			[]any{alSym("append"), nil, []any{alSym("values"), 1, 2}},
		},
		[]any{
			alSym("def"),
			alSym("sv-ok"),
			[]any{alSym("xs")},
			[]any{alSym("car"), []any{alSym("cons"), []any{alSym("append"), nil, alSym("xs")}, 1}},
		},
	}
	r55 := xaoStCheckProg("r5-5-mv-truncation-safe", mvSrc, mvExp, laws)
	macSrc := alCat("(module mymac\n", "  (export quote-it)\n", "  (defmacro quote-it (e) (list 'quote e)))\n", "(import mymac :as m)\n", "(def f () (m/quote-it (fx+ 1 2)))\n", "(def g () (mymac/quote-it (fx+ 1 2)))\n", "(def h ((x i64)) -> i64 (fx+ x 0))\n")
	pmac := xaoParseProgram(macSrc)
	r56Ok := func() any {
		if alTruthy(alHead(pmac)) {
			of, _sv, _cr := xaoOptimizeProgramGuarded(alTail(pmac), laws, 4, 250, nil, tmpDir)
			return alEqual(of, []any{
				[]any{
					alSym("module"),
					alSym("mymac"),
					[]any{alSym("export"), alSym("quote-it")},
					[]any{
						alSym("defmacro"),
						alSym("quote-it"),
						[]any{alSym("e")},
						[]any{alSym("list"), []any{alSym("quote"), alSym("quote")}, alSym("e")},
					},
				},
				[]any{alSym("import"), alSym("mymac"), alSym(":as"), alSym("m")},
				[]any{alSym("def"), alSym("f"), nil, []any{alSym("m/quote-it"), []any{alSym("fx+"), 1, 2}}},
				[]any{alSym("def"), alSym("g"), nil, []any{alSym("mymac/quote-it"), []any{alSym("fx+"), 1, 2}}},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("x"),
				},
			})
		} else {
			return nil
		}
	}()
	r56 := xaoStReport(
		"r5-6-inline-mod-macro-guard",
		r56Ok,
		func() any { if alTruthy(r56Ok) { return "inline module defmacro via m/quote-it and mymac/quote-it protected" }; return "inline module macro call was rewritten" }(),
	)
	_w1 := writeFile(
		xaoPathJoin(tmpDir, "r5extmod.aln"),
		"(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n",
	)
	_w2 := writeFile(
		xaoPathJoin(tmpDir, "r5midmod.aln"),
		"(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n",
	)
	_w3 := writeFile(xaoPathJoin(tmpDir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n")
	_w4 := writeFile(xaoPathJoin(tmpDir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n")
	extSrc := "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
	midSrc := "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
	cycSrc := "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
	pext := xaoParseProgram(extSrc)
	pmid := xaoParseProgram(midSrc)
	pcyc := xaoParseProgram(cycSrc)
	r57Ok := alAnd(
		alHead(pext),
		func() any {
			return alAnd(
				alHead(pmid),
				func() any {
					return alAnd(
						alHead(pcyc),
						func() any {
							return func() any {
								of1, _sv1, _cr1 := xaoOptimizeProgramGuarded(alTail(pext), laws, 4, 250, nil, tmpDir)
								of2, _sv2, _cr2 := xaoOptimizeProgramGuarded(alTail(pmid), laws, 4, 250, nil, tmpDir)
								of3, _sv3, _cr3 := xaoOptimizeProgramGuarded(alTail(pcyc), laws, 4, 250, nil, tmpDir)
								return (alEqual(of1, []any{
										[]any{alSym("import"), alSym("r5extmod")},
										[]any{
											alSym("def"),
											alSym("f"),
											nil,
											[]any{
												alSym("let"),
												[]any{[]any{alSym("x"), []any{alSym("char-code"), "a"}}},
												[]any{alSym("fx*"), alSym("x"), 0},
											},
										},
									}) &&
									alEqual(of2, []any{
										[]any{alSym("import"), alSym("r5midmod")},
										[]any{
											alSym("def"),
											alSym("g"),
											nil,
											[]any{
												alSym("let"),
												[]any{[]any{alSym("x"), []any{alSym("char-code"), "a"}}},
												[]any{alSym("fx*"), alSym("x"), 0},
											},
										},
									}) &&
									alEqual(of3, []any{
										[]any{alSym("import"), alSym("r5cyca")},
										[]any{
											alSym("def"),
											alSym("h"),
											nil,
											[]any{
												alSym("let"),
												[]any{[]any{alSym("x"), []any{alSym("char-code"), "a"}}},
												[]any{alSym("fx*"), alSym("x"), 0},
											},
										},
									}))
							}()
						},
					)
				},
			)
		},
	)
	r57 := xaoStReport(
		"r5-7-external-import-shadow",
		r57Ok,
		func() any { if alTruthy(r57Ok) { return "direct, transitive, and cyclic bare external import exports shadow builtin tables" }; return "external import export failed to shadow char-code" }(),
	)
	c1 := alCat("(def main () !io (print (str '|a", bytesByte(1), "%f64pinf|)) (print (str '|a", bytesByte(12), "%f64~x|)) (print (str '|", bytesByte(31), "%f64ninf|)))")
	pc1 := xaoParseProgram(c1)
	r45Ok := func() any {
		if alTruthy(alHead(pc1)) {
			of, _sv, _cr := xaoOptimizeProgramGuarded(alTail(pc1), laws, 4, 250, nil, tmpDir)
			out := xaoFormatOut(of)
			re := xaoParseProgram(out)
			return alAnd(
				alHead(re),
				func() any {
					return (alEqual(alTail(re), alTail(pc1)) && (!(alTruthy(xaoStrContainsP(out, "1e999")))))
				},
			)
		} else {
			return nil
		}
	}()
	r45 := xaoStReport(
		"r4-5-ctrl-byte-f64-symbol",
		r45Ok,
		func() any { if alTruthy(r45Ok) { return "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact" }; return "control byte symbol was corrupted" }(),
	)
	tBad := ((alHead(xaoParseProgram("(def f () (->>))")) == nil) &&
		(alHead(xaoParseProgram("(def f (x) (->> x (and t)))")) == nil) &&
		(alHead(xaoParseProgram("(def f (x) (->> x nil))")) == nil) &&
		(alHead(xaoParseProgram("(def f (x) (->> x 1.5))")) == nil) &&
		(alHead(xaoParseProgram("(def f (x) (->> x 42))")) == nil) &&
		(alHead(xaoParseProgram("(def f (x) (->> x (nil 1)))")) == nil) &&
		(alHead(xaoParseProgram("(def f () (|-\\>\\>|))")) == nil) &&
		(alHead(xaoParseProgram("(def f (x) (|-\\>\\>| x if))")) == nil) &&
		(alHead(xaoParseProgram("(def f () `#(,(->>)))")) == nil) &&
		(alHead(xaoParseProgram("(def f (x) `#(,@(->> x (let ((a 1)) a))))")) == nil) &&
		(alHead(xaoParseProgram("(def f () ``(a ,,(->>)))")) == nil) &&
		(alHead(xaoParseProgram("(def f () !actors (recv-match ((:after (->>)) 0)))")) == nil))
	tGood := alAnd(
		alHead(xaoParseProgram("(def f (x) (->> x (+ 1) (* 2)))")),
		func() any {
			return alAnd(
				alHead(xaoParseProgram("(def f (x) (->> x))")),
				func() any {
					return alAnd(
						alHead(xaoParseProgram("(def f (t) (->> 1 t))")),
						func() any {
							return alAnd(
								alHead(xaoParseProgram("(def g (t) (->> 1 (t 2)))")),
								func() any {
									return alAnd(
										alHead(xaoParseProgram("(def f () '(->>))")),
										func() any {
											return alAnd(
												alHead(xaoParseProgram("(def f () '(->> x t))")),
												func() any {
													return alAnd(
														alHead(xaoParseProgram("(def f () #((->>)))")),
														func() any {
															return alAnd(
																alHead(xaoParseProgram("(def f () ``(a ,(->>)))")),
																func() any {
																	return alAnd(
																		alHead(xaoParseProgram("(def f () `#((->>)))")),
																		func() any {
																			return alHead(xaoParseProgram("(def f () ``#(,(->>)))"))
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r413 := xaoStReport(
		"r4-13-thread-shape-parity",
		alAnd(tBad, func() any { return tGood }),
		func() any { if (alTruthy(tBad) && alTruthy(tGood)) { return "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)" }; return alCat("t-bad=", func() any { if alTruthy(tBad) { return "ok" }; return "FAIL" }(), " t-good=", func() any { if alTruthy(tGood) { return "ok" }; return "FAIL" }()) }(),
	)
	return alAnd(
		r55,
		func() any {
			return alAnd(
				r56,
				func() any {
					return alAnd(r57, func() any { return alAnd(r45, func() any { return r413 }) })
				},
			)
		},
	)
}

// Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
// !caps: (!io !fs !try)
func xaoStTestW2c(laws any, tmpDir any) any {
	typeSrc := alCat("(type IntVec (vec i64))\n", "(type (PairOf a b) (pair a b))\n", "(def use-type ((x i64)) -> i64 (fx+ x 0))\n", "(module TM\n", "  (type LocalPV (pvec i64))\n", "  (type (Res ok err) (pair ok err))\n", "  (def inner ((n i64)) -> i64 (fx* n 1)))\n")
	typeExp := []any{
		[]any{alSym("type"), alSym("intvec"), []any{alSym("vec"), alSym("i64")}},
		[]any{
			alSym("type"),
			[]any{alSym("pairof"), alSym("a"), alSym("b")},
			[]any{alSym("pair"), alSym("a"), alSym("b")},
		},
		[]any{
			alSym("def"),
			alSym("use-type"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("x"),
		},
		[]any{
			alSym("module"),
			alSym("tm"),
			[]any{alSym("type"), alSym("localpv"), []any{alSym("pvec"), alSym("i64")}},
			[]any{
				alSym("type"),
				[]any{alSym("res"), alSym("ok"), alSym("err")},
				[]any{alSym("pair"), alSym("ok"), alSym("err")},
			},
			[]any{
				alSym("def"),
				alSym("inner"),
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				alSym("n"),
			},
		},
	}
	pt := xaoParseProgram(typeSrc)
	tTypeOk := alAnd(
		alHead(pt),
		func() any {
			return alAnd(
				func() any {
					of, _sv, _cr := xaoOptimizeProgramGuarded(alTail(pt), laws, 4, 250, nil, tmpDir)
					return alEqual(of, typeExp)
				}(),
				func() any {
					return (!(alHead(xaoParseProgram("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n")) == nil))
				},
			)
		},
	)
	r1 := xaoStReport(
		"w2c-type-decls-passthrough",
		tTypeOk,
		func() any { if alTruthy(tTypeOk) { return "top-level and module (type ...) passed through without strict-mode fallback" }; return "type decl passthrough or strict-mode check failed" }(),
	)
	genSrc := alCat("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n", "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n", "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n", "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n", "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n", "(module GM\n", "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n")
	genExp := []any{
		[]any{
			alSym("def"),
			[]any{alSym("swap"), alSym("a"), alSym("b")},
			[]any{[]any{alSym("x"), alSym("a")}, []any{alSym("y"), alSym("b")}},
			alSym("->"),
			[]any{alSym("pair"), alSym("b"), alSym("a")},
			[]any{alSym("cons"), alSym("y"), []any{alSym("if"), true, alSym("x"), alSym("y")}},
		},
		[]any{
			alSym("def-"),
			[]any{alSym("id"), alSym("a")},
			[]any{[]any{alSym("x"), alSym("a")}},
			alSym("->"),
			[]any{alSym("a"), []any{alSym("not"), []any{alSym("null"), alSym("result")}}},
			alSym("x"),
		},
		[]any{
			alSym("def"),
			[]any{alSym("keep-big"), alSym("a")},
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("x"), alSym("a")}},
			alSym("->"),
			alSym("a"),
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			[]any{alSym("opt-i64"), alSym("a")},
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("x"), alSym("a")}},
			alSym("->"),
			alSym("i64"),
			alSym("n"),
		},
		[]any{
			alSym("defun-local"),
			[]any{alSym("loc-id"), alSym("a")},
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("x"), alSym("a")}},
			alSym("->"),
			alSym("i64"),
			alSym("n"),
		},
		[]any{
			alSym("module"),
			alSym("gm"),
			[]any{
				alSym("def"),
				[]any{alSym("m-opt"), alSym("a")},
				[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("x"), alSym("a")}},
				alSym("->"),
				alSym("i64"),
				alSym("n"),
			},
		},
	}
	pg := xaoParseProgram(genSrc)
	genOptOk := alAnd(
		alHead(pg),
		func() any {
			return func() any {
				of, _sv, _cr := xaoOptimizeProgramGuarded(alTail(pg), laws, 4, 250, nil, tmpDir)
				return alEqual(of, genExp)
			}()
		},
	)
	genShSrc := "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n"
	genShOk := xaoStCheckProg(
		"w2c-gen-fn-shadow",
		genShSrc,
		[]any{
			[]any{
				alSym("def"),
				[]any{alSym("car"), alSym("a")},
				[]any{[]any{alSym("x"), alSym("a")}},
				alSym("->"),
				alSym("a"),
				alSym("x"),
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{alSym("x")},
				[]any{alSym("car"), []any{alSym("cons"), alSym("x"), 1}},
			},
		},
		laws,
	)
	genImpForms := alTail(xaoParseProgram("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"))
	genImpMap := xaoFindImpureDefuns(genImpForms)
	genImpOk := (alHas(genImpMap, alSym("imp")) && (!(alHas(genImpMap, alSym("ok")))))
	genMacSrc := "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n"
	genMacP := xaoParseProgram(genMacSrc)
	genMacOk := alAnd(
		alHead(genMacP),
		func() any {
			return func() any {
				of, _sv, _cr := xaoOptimizeProgramGuarded(alTail(genMacP), laws, 4, 250, nil, tmpDir)
				return alEqual(of, []any{
					[]any{alSym("defmacro"), alSym("mym"), []any{alSym("x")}, alSym("x")},
					[]any{
						alSym("def"),
						[]any{alSym("use-m"), alSym("a")},
						[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("x"), alSym("a")}},
						alSym("->"),
						alSym("i64"),
						[]any{alSym("mym"), []any{alSym("fx+"), alSym("n"), 0}},
					},
				})
			}()
		},
	)
	genCertP := xaoParseProgram("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))")
	genCertOk := alAnd(
		alHead(genCertP),
		func() any {
			return func() any {
				of, _sv, cr := xaoOptimizeProgramCertEx(alTail(genCertP), laws, 4, 250, true)
				return alAnd(
					alEqual(of, []any{
						[]any{
							alSym("def"),
							[]any{alSym("id-lean"), alSym("a")},
							[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("a")}},
							alSym("->"),
							alSym("i64"),
							alSym("x"),
						},
					}),
					func() any {
						return xaoStrContainsP(xaoEmitLeanProofText(cr, laws), "theorem opt_id_lean_sound")
					},
				)
			}()
		},
	)
	genBadP := xaoParseProgram("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n")
	genBadOk := alAnd(
		alHead(genBadP),
		func() any {
			return func() any {
				of, _sv, _cr := xaoOptimizeProgramGuarded(alTail(genBadP), laws, 4, 250, nil, tmpDir)
				return alEqual(of, []any{
					[]any{alSym("def"), []any{alSym("bad")}, []any{alSym("x")}, []any{alSym("+"), alSym("x"), 0}},
					[]any{
						alSym("def"),
						[]any{alSym("bad2"), 1},
						[]any{alSym("x")},
						[]any{alSym("+"), alSym("x"), 0},
					},
				})
			}()
		},
	)
	genThrOk := ((alHead(xaoParseProgram("(def (f a) ((x a)) -> (a (->>)) x)")) == nil) &&
		(!(alHead(xaoParseProgram("(def (f a) ((x a)) -> (a (->> result)) x)")) == nil)))
	r2 := xaoStReport(
		"w2c-gen-fn-headers",
		alAnd(
			genOptOk,
			func() any {
				return alAnd(
					genShOk,
					func() any {
						return alAnd(
							genImpOk,
							func() any {
								return alAnd(
									genMacOk,
									func() any {
										return alAnd(genCertOk, func() any { return alAnd(genBadOk, func() any { return genThrOk }) })
									},
								)
							},
						)
					},
				)
			},
		),
		"generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked",
	)
	tpA := alPut(map[any]any{}, "a", true)
	ctorsOk := alAnd(
		xaoBuiltinTypeCtorP("pvec"),
		func() any {
			return alAnd(
				xaoBuiltinTypeCtorP("!vec"),
				func() any {
					return alAnd(
						xaoBuiltinTypeCtorP("!map"),
						func() any {
							return alAnd(
								xaoBuiltinTypeCtorP("fn"),
								func() any {
									return alAnd(
										xaoKnownFieldTypeP(alSym("pvec")),
										func() any {
											return alAnd(
												xaoKnownFieldTypeP(alSym("fn")),
												func() any {
													return alAnd(
														xaoKnownFieldTypeP([]any{alSym("!vec"), alSym("i64")}),
														func() any {
															return alAnd(
																xaoKnownFieldTypeP([]any{alSym("pvec"), []any{alSym("vec"), alSym("i64")}}),
																func() any {
																	return alAnd(
																		xaoKnownFieldTypeP([]any{alSym("!map"), alSym("str"), []any{alSym("pvec"), alSym("i64")}}),
																		func() any {
																			return alAnd(
																				xaoKnownFieldTypeP([]any{alSym("fn"), []any{alSym("i64")}, alSym("i64")}),
																				func() any {
																					return alAnd(
																						xaoTypeExprPWith([]any{alSym("pvec"), alSym("i64")}, nil, nil),
																						func() any {
																							return alAnd(
																								xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64")}, nil, nil),
																								func() any {
																									return alAnd(
																										xaoTypeExprPWith([]any{alSym("!map"), alSym("str"), alSym("i64")}, nil, nil),
																										func() any {
																											return alAnd(
																												xaoTypeExprPWith([]any{alSym("pvec"), []any{alSym("vec"), alSym("i64")}}, nil, nil),
																												func() any {
																													return alAnd(
																														xaoTypeExprPWith([]any{alSym("!vec"), []any{alSym("list"), alSym("i64")}}, nil, nil),
																														func() any {
																															return alAnd(
																																xaoTypeExprPWith(
																																	[]any{alSym("!map"), alSym("str"), []any{alSym("pvec"), alSym("i64")}},
																																	nil,
																																	nil,
																																),
																																func() any {
																																	return alAnd(
																																		xaoTypeExprPWith(
																																			[]any{
																																				alSym("fn"),
																																				[]any{[]any{alSym("pvec"), alSym("a")}, alSym("i64")},
																																				[]any{alSym("pair"), alSym("a"), alSym("bool")},
																																			},
																																			tpA,
																																			nil,
																																		),
																																		func() any {
																																			return alAnd(
																																				(xaoTypeExprPWith([]any{alSym("vec"), []any{alSym("!vec"), alSym("i64")}}, nil, nil) == nil),
																																				func() any {
																																					return alAnd(
																																						(xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64"), alSym("str")}, nil, nil) == nil),
																																						func() any {
																																							return alAnd(
																																								alEqual(xaoSplitRetBaseType([]any{alSym("pvec"), []any{alSym("vec"), alSym("i64")}}), []any{alSym("pvec"), []any{alSym("vec"), alSym("i64")}}),
																																								func() any {
																																									return alAnd(
																																										alEqual(xaoSplitRetBaseType([]any{alSym("!vec"), []any{alSym("list"), alSym("i64")}}), []any{alSym("!vec"), []any{alSym("list"), alSym("i64")}}),
																																										func() any {
																																											return alAnd(
																																												alEqual(xaoSplitRetBaseType([]any{alSym("!map"), alSym("str"), []any{alSym("pvec"), alSym("i64")}}), []any{alSym("!map"), alSym("str"), []any{alSym("pvec"), alSym("i64")}}),
																																												func() any {
																																													return alAnd(
																																														alEqual(xaoSplitRetBaseType(
																																															[]any{
																																																[]any{alSym("!vec"), alSym("i64")},
																																																[]any{alSym(">"), []any{alSym("vec-len"), alSym("result")}, 0},
																																															},
																																														), []any{alSym("!vec"), alSym("i64")}),
																																														func() any {
																																															return alAnd(
																																																alEqual(xaoSplitRetBaseType(
																																																	[]any{
																																																		[]any{alSym("pvec"), alSym("i64")},
																																																		[]any{alSym(">"), []any{alSym("pvec-len"), alSym("result")}, 0},
																																																	},
																																																), []any{alSym("pvec"), alSym("i64")}),
																																																func() any {
																																																	return alAnd(
																																																		alEqual(xaoSplitRetBaseType(
																																																			[]any{
																																																				[]any{alSym("!map"), alSym("str"), alSym("i64")},
																																																				[]any{alSym(">"), []any{alSym("map-len"), alSym("result")}, 0},
																																																			},
																																																		), []any{alSym("!map"), alSym("str"), alSym("i64")}),
																																																		func() any {
																																																			return alAnd(
																																																				alEqual(xaoSplitRetBaseType(
																																																					[]any{
																																																						[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64")},
																																																						[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
																																																					},
																																																				), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64")}),
																																																				func() any {
																																																					return alAnd(
																																																						alEqual(xaoSplitRetBaseType([]any{alSym("pvec"), []any{alSym(">"), []any{alSym("pvec-len"), alSym("result")}, 0}}), alSym("pvec")),
																																																						func() any {
																																																							return alAnd(
																																																								alEqual(xaoSplitRetBaseType([]any{alSym("!vec"), []any{alSym(">"), []any{alSym("vec-len"), alSym("result")}, 0}}), alSym("!vec")),
																																																								func() any {
																																																									return alAnd(
																																																										alEqual(xaoSplitRetBaseTypeWith([]any{alSym("a"), []any{alSym(">"), alSym("result"), 0}}, tpA), alSym("a")),
																																																										func() any {
																																																											return alAnd(
																																																												alEqual(xaoSplitRetRefinementWith([]any{alSym("option"), []any{alSym("box"), alSym("i64")}}, nil), alCons([]any{alSym("option"), []any{alSym("box"), alSym("i64")}}, nil)),
																																																												func() any {
																																																													return alAnd(
																																																														alEqual(xaoSplitRetRefinementWith(
																																																															[]any{alSym("option"), []any{alSym("pairof"), alSym("i64"), alSym("str")}},
																																																															nil,
																																																														), alCons([]any{alSym("option"), []any{alSym("pairof"), alSym("i64"), alSym("str")}}, nil)),
																																																														func() any {
																																																															return alAnd(
																																																																alEqual(xaoSplitRetRefinementWith([]any{alSym("option"), []any{alSym(">"), alSym("result"), 0}}, nil), alCons(alSym("option"), []any{alSym(">"), alSym("result"), 0})),
																																																																func() any {
																																																																	return alAnd(
																																																																		alEqual(xaoSplitRetRefinementWith([]any{alSym("mybox"), []any{alSym("!vec"), alSym("i64")}}, nil), alCons(alSym("mybox"), []any{alSym("!vec"), alSym("i64")})),
																																																																		func() any {
																																																																			return alAnd(
																																																																				(xaoTypeExprLoop([]any{alCons([]any{alSym("!vec"), alSym("i64")}, true)}, nil, true) == nil),
																																																																				func() any {
																																																																					return alAnd(
																																																																						(xaoTypeExprPWith(alSym("!"), nil, true) == nil),
																																																																						func() any {
																																																																							return alAnd(
																																																																								(xaoUserStructRetP([]any{alSym("pvec"), alSym("i64")}) == nil),
																																																																								func() any {
																																																																									return alAnd(
																																																																										(xaoUserStructRetP([]any{alSym("!vec"), alSym("i64")}) == nil),
																																																																										func() any {
																																																																											return alAnd(
																																																																												(xaoUserStructRetP([]any{alSym("!map"), alSym("str"), alSym("i64")}) == nil),
																																																																												func() any {
																																																																													return alAnd(
																																																																														(xaoUserStructRetP([]any{alSym("fn"), []any{alSym("i64")}, alSym("i64")}) == nil),
																																																																														func() any {
																																																																															return alAnd(
																																																																																(xaoUserStructRetP([]any{alSym("pvec"), []any{alSym("vec"), alSym("i64")}}) == nil),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		(xaoUserStructRetP([]any{alSym("!vec"), []any{alSym("list"), alSym("i64")}}) == nil),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				(xaoUserStructRetP(
																																																																																					[]any{
																																																																																						[]any{alSym("!vec"), alSym("i64")},
																																																																																						[]any{alSym(">"), []any{alSym("vec-len"), alSym("result")}, 0},
																																																																																					},
																																																																																				) == nil),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						(xaoUserStructRetP(
																																																																																							[]any{
																																																																																								[]any{alSym("pvec"), alSym("i64")},
																																																																																								[]any{alSym(">"), []any{alSym("pvec-len"), alSym("result")}, 0},
																																																																																							},
																																																																																						) == nil),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								(xaoUserStructRetP(
																																																																																									[]any{
																																																																																										[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64")},
																																																																																										[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
																																																																																									},
																																																																																								) == nil),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										xaoUserStructRetPWith(alSym("a"), tpA),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												xaoUserStructRetP([]any{alSym("option"), alSym("i64")}),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														xaoUserStructRetP([]any{alSym("struct"), alSym("foo")}),
																																																																																														func() any {
																																																																																															return ((alHead(xaoParseProgram("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)")) == nil) &&
																																																																																																(!(alHead(xaoParseProgram("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))")) == nil)))
																																																																																														},
																																																																																													)
																																																																																												},
																																																																																											)
																																																																																										},
																																																																																									)
																																																																																								},
																																																																																							)
																																																																																						},
																																																																																					)
																																																																																				},
																																																																																			)
																																																																																		},
																																																																																	)
																																																																																},
																																																																															)
																																																																														},
																																																																													)
																																																																												},
																																																																											)
																																																																										},
																																																																									)
																																																																								},
																																																																							)
																																																																						},
																																																																					)
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	contSrc := alCat("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n", "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n", "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n", "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n", "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n", "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n")
	contExp := []any{
		[]any{
			alSym("def"),
			alSym("c1"),
			[]any{[]any{alSym("v"), []any{alSym("!vec"), alSym("i64")}}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				[]any{alSym("!vec"), alSym("i64")},
				[]any{alSym(">"), []any{alSym("vec-len"), alSym("result")}, 0},
			},
			[]any{alSym("vec-set"), alSym("v"), 0, alSym("n")},
		},
		[]any{
			alSym("def"),
			alSym("c2"),
			[]any{[]any{alSym("pv"), []any{alSym("pvec"), alSym("i64")}}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				[]any{alSym("pvec"), alSym("i64")},
				[]any{alSym(">"), []any{alSym("pvec-len"), alSym("result")}, 0},
			},
			[]any{alSym("pvec-push"), alSym("pv"), alSym("n")},
		},
		[]any{
			alSym("def"),
			alSym("c3"),
			[]any{
				[]any{alSym("m"), []any{alSym("!map"), alSym("str"), alSym("i64")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("!map"), alSym("str"), alSym("i64")},
			[]any{alSym("map-put"), alSym("m"), "k", alSym("n")},
		},
		[]any{
			alSym("def"),
			alSym("c4"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64")},
				[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
			},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("y"), alSym("i64")}},
				[]any{alSym("+"), alSym("y"), alSym("n")},
			},
		},
		[]any{
			alSym("def"),
			alSym("c5"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("pvec"), []any{alSym("vec"), alSym("i64")}},
			[]any{alSym("pvec-push"), []any{alSym("pvec-empty")}, []any{alSym("vec"), alSym("n")}},
		},
		[]any{
			alSym("def"),
			alSym("c6"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("!vec"), []any{alSym("list"), alSym("i64")}},
			[]any{alSym("vec"), []any{alSym("list"), alSym("n")}},
		},
	}
	contProgOk := xaoStCheckProg("w2c-containers-prog", contSrc, contExp, laws)
	r3 := xaoStReport(
		"w2c-param-unique-containers",
		alAnd(ctorsOk, func() any { return contProgOk }),
		"(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled",
	)
	helpersPureOk := alAnd(
		xaoPureOpP(alSym("map-get-or")),
		func() any {
			return alAnd(
				xaoPureOpP(alSym("get-or")),
				func() any {
					return alAnd(
						xaoPureOpP(alSym("vec-get-or")),
						func() any {
							return alAnd(
								xaoPureOpP(alSym("pvec-get-or")),
								func() any {
									return alAnd(
										xaoPureOpP(alSym("list-head-or")),
										func() any {
											return alAnd(
												xaoPureOpP(alSym("try-parse-lisp")),
												func() any {
													return alAnd(
														xaoPureExprP([]any{alSym("map-get-or"), alSym("m"), alSym("k"), 0}),
														func() any {
															return alAnd(
																xaoPureExprP([]any{alSym("get-or"), alSym("m"), alSym("k"), 0}),
																func() any {
																	return alAnd(
																		xaoPureExprP([]any{alSym("vec-get-or"), alSym("v"), 0, 0}),
																		func() any {
																			return alAnd(
																				xaoPureExprP([]any{alSym("pvec-get-or"), alSym("pv"), 0, 0}),
																				func() any {
																					return alAnd(
																						xaoPureExprP([]any{alSym("list-head-or"), alSym("xs"), 0}),
																						func() any {
																							return alAnd(
																								xaoPureExprP([]any{alSym("try-parse-lisp"), alSym("s")}),
																								func() any {
																									return ((xaoTotalExprP(
																											[]any{alSym("map-get-or"), alSym("m"), alSym("k"), 0},
																											map[any]any{},
																											map[any]any{},
																										) == nil) &&
																										(xaoTotalExprP([]any{alSym("get-or"), alSym("m"), alSym("k"), 0}, map[any]any{}, map[any]any{}) == nil) &&
																										(xaoTotalExprP([]any{alSym("vec-get-or"), alSym("v"), 0, 0}, map[any]any{}, map[any]any{}) == nil) &&
																										(xaoTotalExprP([]any{alSym("pvec-get-or"), alSym("pv"), 0, 0}, map[any]any{}, map[any]any{}) == nil) &&
																										(xaoTotalExprP([]any{alSym("list-head-or"), alSym("xs"), 0}, map[any]any{}, map[any]any{}) == nil) &&
																										(xaoTotalExprP([]any{alSym("try-parse-lisp"), alSym("s")}, map[any]any{}, map[any]any{}) == nil))
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	helpersSoundOk := alAnd(
		xaoStKept(
			"w2c-map-get-or-cond-kept",
			[]any{alSym("if"), []any{alSym("map-get-or"), alSym("m"), alSym("k"), 0}, 1, 1},
			laws,
		),
		func() any {
			return alAnd(
				xaoStKept(
					"w2c-get-or-carcons-kept",
					[]any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("get-or"), alSym("m"), alSym("k"), 0}}},
					laws,
				),
				func() any {
					return alAnd(
						xaoStKept(
							"w2c-vec-get-or-cdrcons-kept",
							[]any{alSym("cdr"), []any{alSym("cons"), []any{alSym("vec-get-or"), alSym("v"), 0, 0}, 1}},
							laws,
						),
						func() any {
							return alAnd(
								xaoStKept(
									"w2c-pvec-get-or-mul0-kept",
									[]any{alSym("*"), []any{alSym("pvec-get-or"), alSym("pv"), 0, 0}, 0},
									laws,
								),
								func() any {
									return alAnd(
										xaoStKept(
											"w2c-list-head-or-cond-kept",
											[]any{alSym("if"), []any{alSym("list-head-or"), alSym("xs"), 0}, 1, 1},
											laws,
										),
										func() any {
											return alAnd(
												xaoStKept(
													"w2c-try-parse-lisp-cond-kept",
													[]any{alSym("if"), []any{alSym("try-parse-lisp"), alSym("s")}, 1, 1},
													laws,
												),
												func() any {
													return alAnd(
														xaoStKept(
															"w2c-try-parse-lisp-carcons-kept",
															[]any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("try-parse-lisp"), alSym("s")}}},
															laws,
														),
														func() any {
															return alAnd(
																xaoStCheckOpt(
																	"w2c-map-get-or-ifsame",
																	[]any{
																		alSym("let"),
																		[]any{[]any{alSym("c"), 1}},
																		[]any{
																			alSym("if"),
																			alSym("c"),
																			[]any{alSym("map-get-or"), alSym("m"), alSym("k"), 0},
																			[]any{alSym("map-get-or"), alSym("m"), alSym("k"), 0},
																		},
																	},
																	[]any{
																		alSym("let"),
																		[]any{[]any{alSym("c"), 1}},
																		[]any{alSym("map-get-or"), alSym("m"), alSym("k"), 0},
																	},
																	laws,
																),
																func() any {
																	return alAnd(
																		xaoStCheckOpt(
																			"w2c-get-or-ifsame",
																			[]any{
																				alSym("let"),
																				[]any{[]any{alSym("c"), 1}},
																				[]any{
																					alSym("if"),
																					alSym("c"),
																					[]any{alSym("get-or"), alSym("m"), alSym("k"), 0},
																					[]any{alSym("get-or"), alSym("m"), alSym("k"), 0},
																				},
																			},
																			[]any{
																				alSym("let"),
																				[]any{[]any{alSym("c"), 1}},
																				[]any{alSym("get-or"), alSym("m"), alSym("k"), 0},
																			},
																			laws,
																		),
																		func() any {
																			return alAnd(
																				xaoStCheckOpt(
																					"w2c-vec-get-or-ifsame",
																					[]any{
																						alSym("let"),
																						[]any{[]any{alSym("c"), 1}},
																						[]any{
																							alSym("if"),
																							alSym("c"),
																							[]any{alSym("vec-get-or"), alSym("v"), alSym("i"), 0},
																							[]any{alSym("vec-get-or"), alSym("v"), alSym("i"), 0},
																						},
																					},
																					[]any{
																						alSym("let"),
																						[]any{[]any{alSym("c"), 1}},
																						[]any{alSym("vec-get-or"), alSym("v"), alSym("i"), 0},
																					},
																					laws,
																				),
																				func() any {
																					return alAnd(
																						xaoStCheckOpt(
																							"w2c-pvec-get-or-ifsame",
																							[]any{
																								alSym("let"),
																								[]any{[]any{alSym("c"), 1}},
																								[]any{
																									alSym("if"),
																									alSym("c"),
																									[]any{alSym("pvec-get-or"), alSym("pv"), alSym("i"), 0},
																									[]any{alSym("pvec-get-or"), alSym("pv"), alSym("i"), 0},
																								},
																							},
																							[]any{
																								alSym("let"),
																								[]any{[]any{alSym("c"), 1}},
																								[]any{alSym("pvec-get-or"), alSym("pv"), alSym("i"), 0},
																							},
																							laws,
																						),
																						func() any {
																							return alAnd(
																								xaoStCheckOpt(
																									"w2c-list-head-or-ifsame",
																									[]any{
																										alSym("let"),
																										[]any{[]any{alSym("c"), 1}},
																										[]any{
																											alSym("if"),
																											alSym("c"),
																											[]any{alSym("list-head-or"), alSym("xs"), 0},
																											[]any{alSym("list-head-or"), alSym("xs"), 0},
																										},
																									},
																									[]any{alSym("let"), []any{[]any{alSym("c"), 1}}, []any{alSym("list-head-or"), alSym("xs"), 0}},
																									laws,
																								),
																								func() any {
																									return alAnd(
																										xaoStCheckOpt(
																											"w2c-try-parse-lisp-ifsame",
																											[]any{
																												alSym("let"),
																												[]any{[]any{alSym("c"), 1}},
																												[]any{
																													alSym("if"),
																													alSym("c"),
																													[]any{alSym("try-parse-lisp"), alSym("s")},
																													[]any{alSym("try-parse-lisp"), alSym("s")},
																												},
																											},
																											[]any{alSym("let"), []any{[]any{alSym("c"), 1}}, []any{alSym("try-parse-lisp"), alSym("s")}},
																											laws,
																										),
																										func() any {
																											return alAnd(
																												xaoStKept(
																													"w2c-map-get-or-impure-arg",
																													[]any{
																														alSym("if"),
																														alSym("c"),
																														[]any{alSym("map-get-or"), []any{alSym("print"), 1}, alSym("k"), 0},
																														[]any{alSym("map-get-or"), []any{alSym("print"), 1}, alSym("k"), 0},
																													},
																													laws,
																												),
																												func() any {
																													return xaoStCheckProg(
																														"w2c-shadow-map-get-or",
																														"(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))",
																														[]any{
																															[]any{
																																alSym("def"),
																																alSym("map-get-or"),
																																[]any{alSym("m"), alSym("k"), alSym("d")},
																																alSym("!io"),
																																[]any{alSym("print"), alSym("k")},
																																alSym("d"),
																															},
																															[]any{
																																alSym("def"),
																																alSym("f"),
																																[]any{alSym("c"), alSym("m"), alSym("k")},
																																[]any{
																																	alSym("if"),
																																	alSym("c"),
																																	[]any{alSym("map-get-or"), alSym("m"), alSym("k"), 0},
																																	[]any{alSym("map-get-or"), alSym("m"), alSym("k"), 0},
																																},
																															},
																														},
																														laws,
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	helpersImpForms := alTail(xaoParseProgram("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"))
	helpersImpMap := xaoFindImpureDefuns(helpersImpForms)
	helpersImpOk := ((!(alHas(helpersImpMap, alSym("lk")))) && (!(alHas(helpersImpMap, alSym("tp")))))
	dropLres := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("drop-snd"),
				[]any{alSym("x"), alSym("y")},
				[]any{alSym("keep-first"), alSym("x"), alSym("y")},
				alSym("x"),
			},
		},
	)
	dropLaws := func() any { if alTruthy(alHead(dropLres)) { return xaoAppendFast(laws, alTail(dropLres)) }; return laws }()
	m1AddP := xaoParseProgram("(def f ((a i64) (x any)) (keep-first x (+ a 1)))")
	m1AddOk := alAnd(
		alHead(m1AddP),
		func() any {
			return func() any {
				of, sv, _cr := xaoOptimizeProgramGuarded(alTail(m1AddP), dropLaws, 4, 250, nil, tmpDir)
				return (alEqual(of, []any{
						[]any{
							alSym("def"),
							alSym("f"),
							[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("x"), alSym("any")}},
							alSym("x"),
						},
					}) &&
					(alAt(sv, 1) == 1) &&
					(alAt(sv, 2) == 0) &&
					(alAt(sv, 5) == 1))
			}()
		},
	)
	m1CustomOk := alAnd(
		alHead(dropLres),
		func() any {
			return alAnd(
				xaoStKept(
					"w2c-m1-custom-drop-map-get-or-kept",
					[]any{alSym("keep-first"), alSym("x"), []any{alSym("map-get-or"), alSym("m"), "k", 0}},
					dropLaws,
				),
				func() any {
					return alAnd(
						xaoStKept(
							"w2c-m1-custom-drop-try-parse-kept",
							[]any{alSym("keep-first"), alSym("x"), []any{alSym("try-parse-lisp"), alSym("s")}},
							dropLaws,
						),
						func() any {
							return alAnd(
								xaoStCheckOpt(
									"w2c-m1-custom-drop-lit-ok",
									[]any{alSym("let"), []any{[]any{alSym("x"), 1}}, []any{alSym("keep-first"), alSym("x"), 42}},
									[]any{alSym("let"), []any{[]any{alSym("x"), 1}}, alSym("x")},
									dropLaws,
								),
								func() any {
									return xaoStReport(
										"w2c-m1-custom-drop-total-add-ok",
										m1AddOk,
										"custom dropping law drops provably total (+ a 1) on i64 param",
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r4 := xaoStReport(
		"w2c-pure-stdlib-helpers",
		alAnd(
			helpersPureOk,
			func() any {
				return alAnd(
					helpersSoundOk,
					func() any {
						return alAnd(helpersImpOk, func() any { return m1CustomOk })
					},
				)
			},
		),
		"6 pure stdlib helpers pure/non-total classification and soundness guards verified",
	)
	return alAnd(
		r1,
		func() any {
			return alAnd(r2, func() any { return alAnd(r3, func() any { return r4 }) })
		},
	)
}

// Diamond imports (B and C both import D; the entry imports B, C and D again under alias d2): one resolution parses
// each module file once (3 cached paths for 4 imports of 3 files), stays resolved, and sees D's macro under every name.
// !caps: (!io !fs !try)
func xaoStTestR16ImportCache(tmpDir string) bool {
	root := xaoPathJoin(tmpDir, "r16dia")
	_m := sysMkdir(root)
	_d := writeFile(
		xaoPathJoin(root, "dmod.aln"),
		"(module dmod (export dval) (defmacro dmac (x) x) (def dval () 7))\n",
	)
	_b := writeFile(
		xaoPathJoin(root, "bmod.aln"),
		"(module bmod (import dmod) (export bval) (def bval () 1))\n",
	)
	_c := writeFile(
		xaoPathJoin(root, "cmod.aln"),
		"(module cmod (import dmod :as dd) (export cval) (def cval () 2))\n",
	)
	pp := xaoParseProgram("(import bmod) (import cmod) (import dmod :as d2) (def f ((x i64)) -> i64 (fx+ x 0))")
	forms := func() any { if alTruthy(alHead(pp)) { return alTail(pp) }; return nil }()
	m, unres, _me, _et, _es, vis, _mt, pc := xaoMgImportLoopT(
	xaoMgImports(forms, nil),
	forms,
	[]any{root},
	map[any]any{},
	nil,
	map[any]any{},
	map[any]any{},
	nil,
	map[any]any{},
	map[any]any{},
	map[any]any{},
)
	return xaoStReport(
		"r16-import-diamond-parse-once",
		alAnd(
			alHead(pp),
			func() any {
				return ((!alTruthy(unres)) &&
					(alLen(pc) == 3) &&
					(alLen(vis) == 3) &&
					alHas(m, alSym("dmac")) &&
					alHas(m, alSym("dmod/dmac")) &&
					alHas(m, alSym("dd/dmac")) &&
					alHas(m, alSym("d2/dmac")))
			},
		),
		"diamond imports parse each of the 3 module files once; resolution complete; macro seen under every alias",
	)
}

// Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
// !caps: (!io !fs !try)
func xaoStTestN07ImportSoundness(laws any, tmpDir any) any {
	relRoot := xaoPathJoin(tmpDir, "n07rel")
	relSub := xaoPathJoin(relRoot, "sub")
	lib1 := xaoPathJoin(tmpDir, "n07lib1")
	lib1Sub := xaoPathJoin(lib1, "sub")
	lib2 := xaoPathJoin(tmpDir, "n07lib2")
	lib2Sub := xaoPathJoin(lib2, "sub")
	emptyDir := xaoPathJoin(tmpDir, "n07empty")
	_m1 := sysMkdir(relRoot)
	_m2 := sysMkdir(relSub)
	_m3 := sysMkdir(lib1)
	_m4 := sysMkdir(lib1Sub)
	_m5 := sysMkdir(lib2)
	_m6 := sysMkdir(lib2Sub)
	_m7 := sysMkdir(emptyDir)
	evilSrc := alCat("(module sub.evil\n", "  (export fx+ fx-)\n", "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "  (def fx- (a b) 777))\n")
	sneakySrc := alCat("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "(module sub.sneaky\n", "  (export foo)\n", "  (def foo () 42))\n")
	badmidSrc := alCat("(module sub.badmid\n", "  (import sub.doesnotexist)\n", "  (export ok)\n", "  (def ok () 1))\n")
	_w1 := writeFile(xaoPathJoin(relSub, "evil.aln"), evilSrc)
	_w2 := writeFile(xaoPathJoin(relSub, "sneaky.aln"), sneakySrc)
	_w3 := writeFile(xaoPathJoin(relSub, "badmid.aln"), badmidSrc)
	_w4 := writeFile(xaoPathJoin(lib1Sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n")
	_w5 := writeFile(xaoPathJoin(lib2Sub, "evil.aln"), evilSrc)
	bodySrc := alCat("(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n")
	pBare := xaoParseProgram(alCat("(import nonexistent)\n", bodySrc))
	pDot := xaoParseProgram(alCat("(import sub.nonexistent)\n", bodySrc))
	pTrav := xaoParseProgram(alCat("(import |../evil|)\n", bodySrc))
	pBadopt := xaoParseProgram(alCat("(import sub.evil :hiding (+))\n", bodySrc))
	pTrans := xaoParseProgram(alCat("(import sub.badmid)\n", bodySrc))
	unresOk := alAnd(
		alHead(pBare),
		func() any {
			return alAnd(
				alHead(pDot),
				func() any {
					return alAnd(
						alHead(pTrav),
						func() any {
							return alAnd(
								alHead(pBadopt),
								func() any {
									return alAnd(
										alHead(pTrans),
										func() any {
											return alAnd(
												func() any {
													of1, sv1, cr1 := xaoOptimizeProgramGuardedEx(alTail(pBare), laws, 4, 250, true, emptyDir, nil)
													lean1 := xaoEmitLeanProofText(cr1, laws)
													return alAnd(
														alEqual(of1, alTail(pBare)),
														func() any {
															return alAnd(
																(alAt(sv1, 0) == 4),
																func() any {
																	return alAnd(
																		(alAt(sv1, 1) == 0),
																		func() any {
																			return alAnd(
																				(alAt(sv1, 2) == 0),
																				func() any {
																					return alAnd(
																						(cr1 == nil),
																						func() any {
																							return alAnd(
																								xaoStrContainsP(lean1, "def usedLaws : List String :=\n  []"),
																								func() any {
																									return ((!(alTruthy(xaoStrContainsP(lean1, "theorem opt_f_sound")))) &&
																										(!(alTruthy(xaoStrContainsP(lean1, "theorem opt_g_sound")))) &&
																										(!(alTruthy(xaoStrContainsP(lean1, "theorem opt_h_sound")))) &&
																										(!(alTruthy(xaoStrContainsP(lean1, "theorem opt_k_sound")))))
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												}(),
												func() any {
													return alAnd(
														func() any {
															of2, sv2, cr2 := xaoOptimizeProgramGuardedEx(alTail(pDot), laws, 4, 250, true, emptyDir, nil)
															return (alEqual(of2, alTail(pDot)) && (alAt(sv2, 1) == 0) && (alAt(sv2, 2) == 0) && (cr2 == nil))
														}(),
														func() any {
															return alAnd(
																func() any {
																	of3, sv3, cr3 := xaoOptimizeProgramGuardedEx(alTail(pTrav), laws, 4, 250, true, relRoot, nil)
																	return (alEqual(of3, alTail(pTrav)) && (alAt(sv3, 1) == 0) && (cr3 == nil))
																}(),
																func() any {
																	return alAnd(
																		func() any {
																			of4, sv4, cr4 := xaoOptimizeProgramGuardedEx(alTail(pBadopt), laws, 4, 250, true, relRoot, nil)
																			return (alEqual(of4, alTail(pBadopt)) && (alAt(sv4, 1) == 0) && (cr4 == nil))
																		}(),
																		func() any {
																			return func() any {
																				of5, sv5, cr5 := xaoOptimizeProgramGuardedEx(alTail(pTrans), laws, 4, 250, true, relRoot, nil)
																				return (alEqual(of5, alTail(pTrans)) && (alAt(sv5, 1) == 0) && (cr5 == nil))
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
				},
			)
		},
	)
	r1 := xaoStReport(
		"n07-unresolved-imports-fail-closed",
		unresOk,
		"bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0",
	)
	pEvil := xaoParseProgram(alCat("(import sub.evil)\n", bodySrc))
	expEvil := []any{
		[]any{alSym("import"), alSym("sub.evil")},
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fx+"), alSym("x"), 0},
		},
		[]any{alSym("def"), alSym("g"), nil, alSym("->"), alSym("i64"), []any{alSym("fx+"), 10, 3}},
		[]any{alSym("def"), alSym("h"), nil, alSym("->"), alSym("i64"), []any{alSym("fx-"), 5, 5}},
		[]any{
			alSym("def"),
			alSym("k"),
			[]any{[]any{alSym("y"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("y"),
		},
	}
	resRelOk := alAnd(
		alHead(pEvil),
		func() any {
			return func() any {
				of, sv, cr := xaoOptimizeProgramGuardedEx(alTail(pEvil), laws, 4, 250, true, relRoot, nil)
				leanTxt := xaoEmitLeanProofText(cr, laws)
				return alAnd(
					alEqual(of, expEvil),
					func() any {
						return alAnd(
							(alAt(sv, 1) == 1),
							func() any {
								return alAnd(
									(alAt(sv, 2) == 1),
									func() any {
										return alAnd(
											xaoStrContainsP(leanTxt, "theorem opt_k_sound"),
											func() any {
												return ((!(alTruthy(xaoStrContainsP(leanTxt, "theorem opt_f_sound")))) &&
													(!(alTruthy(xaoStrContainsP(leanTxt, "theorem opt_g_sound")))) &&
													(!(alTruthy(xaoStrContainsP(leanTxt, "theorem opt_h_sound")))))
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
	resLibdirOk := alAnd(
		alHead(pEvil),
		func() any {
			return alAnd(
				func() any {
					of0, sv0, cr0 := xaoOptimizeProgramGuardedEx(alTail(pEvil), laws, 4, 250, true, emptyDir, nil)
					return (alEqual(of0, alTail(pEvil)) && (alAt(sv0, 1) == 0) && (alAt(sv0, 2) == 0) && (cr0 == nil))
				}(),
				func() any {
					return func() any {
						of1, sv1, cr1 := xaoOptimizeProgramGuardedEx(alTail(pEvil), laws, 4, 250, true, emptyDir, []any{lib1, lib2})
						return (alEqual(of1, expEvil) && (alAt(sv1, 1) == 1) && (alAt(sv1, 2) == 1) && (!(cr1 == nil)))
					}()
				},
			)
		},
	)
	r2 := xaoStReport(
		"n07-dotted-import-rel-and-libdir",
		alAnd(resRelOk, func() any { return resLibdirOk }),
		"sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)",
	)
	pAsMiss := xaoParseProgram(alCat("(import sub.missing :as m)\n", bodySrc))
	pAsRes := xaoParseProgram(alCat("(import sub.evil :as e)\n", "(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (e/fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n"))
	pAsSneak := xaoParseProgram(alCat("(import sub.sneaky :as s)\n", "(def g () -> i64 (fx+ 10 3))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n"))
	pOnlyPlus := xaoParseProgram(alCat("(import sub.evil :only (fx+))\n", bodySrc))
	pOnlyEmpty := xaoParseProgram(alCat("(import sub.evil :only ())\n", bodySrc))
	asOnlyOk := alAnd(
		alHead(pAsMiss),
		func() any {
			return alAnd(
				alHead(pAsRes),
				func() any {
					return alAnd(
						alHead(pAsSneak),
						func() any {
							return alAnd(
								alHead(pOnlyPlus),
								func() any {
									return alAnd(
										alHead(pOnlyEmpty),
										func() any {
											return alAnd(
												func() any {
													ofm, svm, crm := xaoOptimizeProgramGuardedEx(alTail(pAsMiss), laws, 4, 250, true, emptyDir, nil)
													return (alEqual(ofm, alTail(pAsMiss)) && (alAt(svm, 1) == 0) && (alAt(svm, 2) == 0) && (crm == nil))
												}(),
												func() any {
													return alAnd(
														func() any {
															ofr, svr, _crr := xaoOptimizeProgramGuardedEx(alTail(pAsRes), laws, 4, 250, nil, relRoot, nil)
															return (alEqual(ofr, []any{
																	[]any{alSym("import"), alSym("sub.evil"), alSym(":as"), alSym("e")},
																	[]any{
																		alSym("def"),
																		alSym("f"),
																		[]any{[]any{alSym("x"), alSym("i64")}},
																		alSym("->"),
																		alSym("i64"),
																		alSym("x"),
																	},
																	[]any{alSym("def"), alSym("g"), nil, alSym("->"), alSym("i64"), []any{alSym("e/fx+"), 10, 3}},
																	[]any{alSym("def"), alSym("h"), nil, alSym("->"), alSym("i64"), 0},
																}) &&
																(alAt(svr, 1) == 2))
														}(),
														func() any {
															return alAnd(
																func() any {
																	ofs, svs, _crs := xaoOptimizeProgramGuardedEx(alTail(pAsSneak), laws, 4, 250, nil, relRoot, nil)
																	return (alEqual(ofs, []any{
																			[]any{alSym("import"), alSym("sub.sneaky"), alSym(":as"), alSym("s")},
																			[]any{alSym("def"), alSym("g"), nil, alSym("->"), alSym("i64"), []any{alSym("fx+"), 10, 3}},
																			[]any{
																				alSym("def"),
																				alSym("k"),
																				[]any{[]any{alSym("y"), alSym("i64")}},
																				alSym("->"),
																				alSym("i64"),
																				alSym("y"),
																			},
																		}) &&
																		(alAt(svs, 1) == 1))
																}(),
																func() any {
																	return alAnd(
																		func() any {
																			ofo, svo, _cro := xaoOptimizeProgramGuardedEx(alTail(pOnlyPlus), laws, 4, 250, nil, relRoot, nil)
																			return (alEqual(ofo, []any{
																					[]any{alSym("import"), alSym("sub.evil"), alSym(":only"), []any{alSym("fx+")}},
																					[]any{
																						alSym("def"),
																						alSym("f"),
																						[]any{[]any{alSym("x"), alSym("i64")}},
																						alSym("->"),
																						alSym("i64"),
																						[]any{alSym("fx+"), alSym("x"), 0},
																					},
																					[]any{alSym("def"), alSym("g"), nil, alSym("->"), alSym("i64"), []any{alSym("fx+"), 10, 3}},
																					[]any{alSym("def"), alSym("h"), nil, alSym("->"), alSym("i64"), 0},
																					[]any{
																						alSym("def"),
																						alSym("k"),
																						[]any{[]any{alSym("y"), alSym("i64")}},
																						alSym("->"),
																						alSym("i64"),
																						alSym("y"),
																					},
																				}) &&
																				(alAt(svo, 1) == 2))
																		}(),
																		func() any {
																			return func() any {
																				ofe, sve, _cre := xaoOptimizeProgramGuardedEx(alTail(pOnlyEmpty), laws, 4, 250, nil, relRoot, nil)
																				return (alEqual(ofe, []any{
																						[]any{alSym("import"), alSym("sub.evil"), alSym(":only"), nil},
																						[]any{
																							alSym("def"),
																							alSym("f"),
																							[]any{[]any{alSym("x"), alSym("i64")}},
																							alSym("->"),
																							alSym("i64"),
																							alSym("x"),
																						},
																						[]any{alSym("def"), alSym("g"), nil, alSym("->"), alSym("i64"), 13},
																						[]any{alSym("def"), alSym("h"), nil, alSym("->"), alSym("i64"), 0},
																						[]any{
																							alSym("def"),
																							alSym("k"),
																							[]any{[]any{alSym("y"), alSym("i64")}},
																							alSym("->"),
																							alSym("i64"),
																							alSym("y"),
																						},
																					}) &&
																					(alAt(sve, 1) == 4))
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
				},
			)
		},
	)
	r3 := xaoStReport(
		"n07-import-as-and-only-semantics",
		asOnlyOk,
		"unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics",
	)
	cliRes := xaoParseArgsLoop(
		[]any{"--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"},
		xaoDefaultOpts(),
	)
	cliMiss := xaoParseArgsLoop([]any{"--lib-dir"}, xaoDefaultOpts())
	cliOk := alAnd(
		alHead(cliRes),
		func() any {
			return (alEqual(reverse(alGet(alTail(cliRes), "lib-dirs")), []any{lib1, lib2}) &&
				(xaoValidateLibDirs([]any{lib1, lib2}) == nil) &&
				(!(xaoValidateLibDirs([]any{xaoPathJoin(tmpDir, "no-such-dir")}) == nil)) &&
				(alHead(cliMiss) == nil))
		},
	)
	r4 := xaoStReport(
		"n07-cli-lib-dir-flag",
		cliOk,
		"repeatable --lib-dir preserves order and validates existing directories",
	)
	return alAnd(
		r1,
		func() any {
			return alAnd(r2, func() any { return alAnd(r3, func() any { return r4 }) })
		},
	)
}

// Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
// !caps: (!io !fs !try)
func xaoStTestT7(laws any, tmpDir any) any {
	tpA := alPut(map[any]any{}, "a", true)
	epE := alPut(map[any]any{}, "!e", true)
	valTypesOk := alAnd(
		xaoTypeExprPWith([]any{alSym("values"), alSym("i64")}, nil, nil),
		func() any {
			return alAnd(
				xaoTypeExprPWith([]any{alSym("values"), alSym("i64"), alSym("str")}, nil, nil),
				func() any {
					return alAnd(
						xaoTypeExprPWith(
							[]any{
								alSym("values"),
								[]any{alSym("?"), alSym("i64")},
								[]any{alSym("tuple"), alSym("i64"), alSym("str")},
							},
							nil,
							nil,
						),
						func() any {
							return alAnd(
								(xaoTypeExprPWith(alSym("values"), nil, true) == nil),
								func() any {
									return alAnd(
										(xaoTypeExprPWith([]any{alSym("values")}, nil, true) == nil),
										func() any {
											return alAnd(
												(xaoTypeExprPWith([]any{alSym("values"), alSym("!vec")}, nil, true) == nil),
												func() any {
													return alAnd(
														(xaoTypeExprPWith(
															[]any{alSym("values"), alSym("i64"), []any{alSym("!vec"), alSym("i64")}},
															nil,
															true,
														) == nil),
														func() any {
															return alAnd(
																alEqual(xaoSplitRetRefinementWith([]any{alSym("values"), []any{alSym("list"), alSym("i64")}}, nil), alCons([]any{alSym("values"), []any{alSym("list"), alSym("i64")}}, nil)),
																func() any {
																	return alAnd(
																		(xaoUserStructRetP([]any{alSym("values"), alSym("i64"), alSym("str")}) == nil),
																		func() any {
																			return alAnd(
																				xaoValidTypedBindersP(
																					[]any{
																						alSym("a"),
																						[]any{alSym("b"), alSym("i64")},
																						[]any{alSym("c"), []any{alSym("?"), alSym("str")}},
																					},
																				),
																				func() any {
																					return ((xaoValidTypedBindersP([]any{[]any{alSym("a"), alSym("!vec")}, alSym("b")}) == nil) &&
																						(xaoValidTypedBindersP([]any{[]any{alSym("a"), []any{alSym("!vec"), alSym("i64")}}, alSym("b")}) == nil) &&
																						(xaoValidTypedBindersP([]any{[]any{alSym("a"), alSym("!map")}}) == nil) &&
																						(xaoValidTypedBindersP([]any{[]any{alSym("a"), []any{alSym("!map"), alSym("str"), alSym("i64")}}}) == nil) &&
																						(xaoValidTypedBindersP([]any{[]any{alSym("a"), alSym("!i64-vec")}}) == nil) &&
																						(xaoValidTypedBindersP([]any{[]any{alSym("a"), []any{alSym("?"), alSym("!vec")}}}) == nil) &&
																						(xaoValidTypedBindersP([]any{[]any{alSym("a"), alSym("i64"), []any{alSym(">"), alSym("a"), 0}}}) == nil))
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	bindSrc := alCat("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n", "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n", "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n", "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n", "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n", "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n")
	bindExp := []any{
		[]any{
			alSym("def"),
			alSym("b1"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("values"), alSym("i64"), alSym("str")},
			[]any{alSym("values"), alSym("n"), "ok"},
		},
		[]any{
			alSym("def"),
			alSym("b2"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("bind"),
				[]any{
					[]any{alSym("a"), alSym("i64")},
					alSym("b"),
					[]any{alSym("c"), []any{alSym("?"), alSym("str")}},
				},
				[]any{alSym("values"), alSym("n"), 2, nil},
				alSym("n"),
			},
		},
		[]any{
			alSym("def"),
			alSym("b3"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("mv-let"),
				[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("str")}},
				[]any{alSym("values"), alSym("n"), "s"},
				alSym("n"),
			},
		},
		[]any{
			alSym("def"),
			alSym("b4"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("b"), alSym("str")}},
				[]any{alSym("values"), "bad", "s"},
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
		[]any{
			alSym("def"),
			alSym("b5"),
			nil,
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("fx+"), alSym("i64")}, alSym("b")},
				[]any{alSym("values"), 1, 2},
				[]any{alSym("fx+"), 1, 2},
			},
		},
		[]any{
			alSym("def"),
			alSym("b6"),
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("v"), alSym("vec")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("a"), alSym("!vec")}, []any{alSym("b"), alSym("i64")}},
				[]any{alSym("values"), alSym("v"), []any{alSym("fx+"), alSym("n"), 0}},
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
	}
	bindProgOk := xaoStCheckProg("t7-typed-bind-prog", bindSrc, bindExp, laws)
	lmap := xaoBuildLawMap(laws)
	ivN := alPut(map[any]any{}, alSym("n"), alSym("fix"))
	bindVerOk := alAnd(
		xaoVerifyOneStepCtx(
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("a"), alSym("i64")}, alSym("b")},
				[]any{alSym("values"), []any{alSym("fx+"), alSym("n"), 0}, 1},
				[]any{alSym("fx+"), alSym("n"), 0},
			},
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("a"), alSym("i64")}, alSym("b")},
				[]any{alSym("values"), alSym("n"), 1},
				[]any{alSym("fx+"), alSym("n"), 0},
			},
			alSym("fxadd-zero-r"),
			alSym("fwd"),
			lmap,
			nil,
			map[any]any{},
			ivN,
		),
		func() any {
			return alAnd(
				xaoVerifyOneStepCtx(
					[]any{
						alSym("mv-let"),
						[]any{[]any{alSym("a"), alSym("i64")}, alSym("b")},
						[]any{alSym("values"), 1, 2},
						[]any{alSym("fx+"), alSym("n"), 0},
					},
					[]any{
						alSym("mv-let"),
						[]any{[]any{alSym("a"), alSym("i64")}, alSym("b")},
						[]any{alSym("values"), 1, 2},
						alSym("n"),
					},
					alSym("fxadd-zero-r"),
					alSym("fwd"),
					lmap,
					nil,
					map[any]any{},
					ivN,
				),
				func() any {
					return ((xaoVerifyOneStepCtx(
							[]any{
								alSym("bind"),
								[]any{[]any{alSym("a"), alSym("!vec")}, alSym("b")},
								[]any{alSym("values"), alSym("v"), 1},
								[]any{alSym("fx+"), alSym("n"), 0},
							},
							[]any{
								alSym("bind"),
								[]any{[]any{alSym("a"), alSym("!vec")}, alSym("b")},
								[]any{alSym("values"), alSym("v"), 1},
								alSym("n"),
							},
							alSym("fxadd-zero-r"),
							alSym("fwd"),
							lmap,
							nil,
							map[any]any{},
							ivN,
						) == nil) &&
						(xaoVerifyOneStepCtx(
							[]any{
								alSym("bind"),
								[]any{[]any{alSym("a"), []any{alSym("fx+"), alSym("n"), 0}}, alSym("b")},
								[]any{alSym("values"), 1, 2},
								alSym("a"),
							},
							[]any{
								alSym("bind"),
								[]any{[]any{alSym("a"), alSym("n")}, alSym("b")},
								[]any{alSym("values"), 1, 2},
								alSym("a"),
							},
							alSym("fxadd-zero-r"),
							alSym("fwd"),
							lmap,
							nil,
							map[any]any{},
							ivN,
						) == nil))
				},
			)
		},
	)
	r1 := xaoStReport(
		"t7-values-and-typed-bind",
		alAnd(valTypesOk, func() any { return alAnd(bindProgOk, func() any { return bindVerOk }) }),
		func() any { if (alTruthy(valTypesOk) && alTruthy(bindProgOk) && alTruthy(bindVerOk)) { return "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected" }; return alCat("val=", alStr(valTypesOk), " prog=", alStr(bindProgOk), " ver=", alStr(bindVerOk)) }(),
	)
	optTypesOk := alAnd(
		xaoBuiltinTypeCtorP("?"),
		func() any {
			return alAnd(
				xaoTypeExprPWith([]any{alSym("?"), alSym("i64")}, nil, nil),
				func() any {
					return alAnd(
						xaoTypeExprPWith([]any{alSym("?"), []any{alSym("list"), alSym("i64")}}, nil, nil),
						func() any {
							return alAnd(
								xaoTypeExprPWith([]any{alSym("?"), []any{alSym("?"), alSym("i64")}}, nil, nil),
								func() any {
									return alAnd(
										xaoTypeExprPWith([]any{alSym("?"), alSym("a")}, tpA, nil),
										func() any {
											return ((xaoTypeExprPWith(alSym("?"), nil, true) == nil) &&
												(xaoTypeExprPWith([]any{alSym("?")}, nil, true) == nil) &&
												(xaoTypeExprPWith([]any{alSym("?"), alSym("i64"), alSym("str")}, nil, true) == nil) &&
												(xaoTypeExprPWith([]any{alSym("?"), alSym("!vec")}, nil, true) == nil) &&
												(xaoTypeExprPWith([]any{alSym("?"), []any{alSym("!vec"), alSym("i64")}}, nil, true) == nil) &&
												(xaoTypeExprPWith([]any{alSym("?"), []any{alSym("?"), alSym("!vec")}}, nil, true) == nil) &&
												alEqual(xaoSplitRetRefinementWith([]any{alSym("?"), []any{alSym("list"), alSym("i64")}}, nil), alCons([]any{alSym("?"), []any{alSym("list"), alSym("i64")}}, nil)) &&
												alEqual(xaoSplitRetRefinementWith([]any{alSym("?"), []any{alSym("?"), alSym("i64")}}, nil), alCons([]any{alSym("?"), []any{alSym("?"), alSym("i64")}}, nil)) &&
												alEqual(xaoSplitRetRefinementWith(
													[]any{
														[]any{alSym("?"), alSym("i64")},
														[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
													},
													nil,
												), alCons([]any{alSym("?"), alSym("i64")}, []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
												alEqual(xaoSplitRetRefinementWith([]any{alSym("option"), []any{alSym("?"), alSym("i64")}}, nil), alCons([]any{alSym("option"), []any{alSym("?"), alSym("i64")}}, nil)) &&
												(xaoUserStructRetP([]any{alSym("?"), alSym("i64")}) == nil) &&
												(xaoUserStructRetP(
													[]any{
														[]any{alSym("?"), alSym("i64")},
														[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
													},
												) == nil))
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	optSrc := alCat("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n", "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n", "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n", "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n")
	optExp := []any{
		[]any{
			alSym("def"),
			alSym("q1"),
			[]any{[]any{alSym("x"), []any{alSym("?"), alSym("i64")}}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("?"), alSym("i64")},
			[]any{alSym("if"), []any{alSym("null"), alSym("x")}, nil, alSym("n")},
		},
		[]any{
			alSym("def"),
			alSym("q2"),
			[]any{[]any{alSym("x"), []any{alSym("?"), alSym("i64")}}},
			alSym("->"),
			[]any{alSym("?"), alSym("i64")},
			[]any{alSym("fx+"), alSym("x"), 0},
		},
		[]any{
			alSym("def"),
			alSym("q3"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				[]any{alSym("?"), alSym("i64")},
				[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
			},
			alSym("n"),
		},
		[]any{
			alSym("def"),
			alSym("q4"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("?"), []any{alSym("?"), alSym("i64")}},
			alSym("n"),
		},
	}
	optProgOk := xaoStCheckProg("t7-nullable-prog", optSrc, optExp, laws)
	r2 := xaoStReport(
		"t7-nullable-type",
		alAnd(optTypesOk, func() any { return optProgOk }),
		"(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected",
	)
	lamValOk := alAnd(
		xaoValidLambdaFormP(
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("i64")}, alSym("y")},
				[]any{alSym("+"), alSym("x"), alSym("y")},
			},
		),
		func() any {
			return alAnd(
				xaoValidLambdaFormP(
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("i64")}, alSym("y")},
						alSym("->"),
						alSym("i64"),
						[]any{alSym("+"), alSym("x"), alSym("y")},
					},
				),
				func() any {
					return alAnd(
						xaoValidLambdaFormP([]any{alSym("lambda"), nil, alSym("->"), []any{alSym("?"), alSym("i64")}, nil}),
						func() any {
							return alAnd(
								(xaoValidLambdaFormP(
									[]any{
										alSym("lambda"),
										[]any{[]any{alSym("f"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}}},
										alSym("->"),
										alSym("i64"),
										[]any{alSym("funcall"), alSym("f"), 1},
									},
								) == nil),
								func() any {
									return alAnd(
										xaoValidLambdaFormWithP(
											[]any{
												alSym("lambda"),
												[]any{[]any{alSym("f"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}}},
												alSym("->"),
												alSym("i64"),
												[]any{alSym("funcall"), alSym("f"), 1},
											},
											epE,
										),
										func() any {
											return alAnd(
												(xaoValidLambdaFormP([]any{alSym("lambda"), []any{[]any{alSym("x"), alSym("!vec")}}, alSym("x")}) == nil),
												func() any {
													return alAnd(
														(xaoValidLambdaFormP([]any{alSym("lambda"), []any{[]any{alSym("x"), []any{alSym("!vec"), alSym("i64")}}}, alSym("x")}) == nil),
														func() any {
															return alAnd(
																(xaoValidLambdaFormP([]any{alSym("lambda"), []any{[]any{alSym("x"), alSym("!i64-vec")}}, alSym("x")}) == nil),
																func() any {
																	return alAnd(
																		(xaoValidLambdaFormP([]any{alSym("lambda"), []any{alSym("x")}, alSym("->"), alSym("!vec"), alSym("x")}) == nil),
																		func() any {
																			return alAnd(
																				(xaoValidLambdaFormP(
																					[]any{
																						alSym("lambda"),
																						[]any{alSym("x")},
																						alSym("->"),
																						[]any{alSym("!vec"), alSym("i64")},
																						alSym("x"),
																					},
																				) == nil),
																				func() any {
																					return alAnd(
																						(xaoValidLambdaFormP([]any{alSym("lambda"), []any{alSym("x")}, alSym("->"), alSym("!i64-vec"), alSym("x")}) == nil),
																						func() any {
																							return alAnd(
																								(xaoValidLambdaFormP([]any{alSym("lambda"), []any{[]any{alSym("x"), alSym("i64")}}, alSym("->"), alSym("i64")}) == nil),
																								func() any {
																									return alAnd(
																										(xaoValidLambdaFormP(
																											[]any{
																												alSym("lambda"),
																												[]any{[]any{alSym("x"), alSym("i64")}},
																												alSym("->"),
																												alSym("?"),
																												alSym("x"),
																											},
																										) == nil),
																										func() any {
																											return alAnd(
																												(xaoValidLambdaFormP(
																													[]any{
																														alSym("lambda"),
																														[]any{[]any{alSym("x"), alSym("i64")}},
																														alSym("->"),
																														[]any{alSym("tuple")},
																														alSym("x"),
																													},
																												) == nil),
																												func() any {
																													return alAnd(
																														xaoPureExprP(
																															[]any{
																																alSym("lambda"),
																																[]any{[]any{alSym("x"), alSym("i64")}, alSym("y")},
																																alSym("->"),
																																alSym("i64"),
																																[]any{alSym("+"), alSym("x"), alSym("y")},
																															},
																														),
																														func() any {
																															return ((xaoPureExprP([]any{alSym("lambda"), []any{[]any{alSym("x"), alSym("!vec")}}, alSym("x")}) == nil) &&
																																(xaoPureExprP([]any{alSym("lambda"), []any{alSym("x")}, alSym("->"), alSym("!vec"), alSym("x")}) == nil) &&
																																(xaoTotalExprP(
																																	[]any{alSym("lambda"), []any{[]any{alSym("x"), alSym("!vec")}}, alSym("x")},
																																	map[any]any{},
																																	map[any]any{},
																																) == nil) &&
																																(xaoTotalExprP(
																																	[]any{alSym("lambda"), []any{alSym("x")}, alSym("->"), alSym("!vec"), alSym("x")},
																																	map[any]any{},
																																	map[any]any{},
																																) == nil))
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	lamSrc := alCat("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n", "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n", "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n", "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n", "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n", "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n")
	lamExp := []any{
		[]any{
			alSym("def"),
			alSym("l1"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("fn"), []any{alSym("i64"), alSym("any")}, alSym("i64")},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("i64")}, alSym("y")},
				alSym("->"),
				alSym("i64"),
				alSym("n"),
			},
		},
		[]any{
			alSym("def"),
			alSym("l2"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("fn"), []any{alSym("i64")}, []any{alSym("tuple"), alSym("i64"), alSym("str")}},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("tuple"), alSym("i64"), alSym("str")},
				[]any{alSym("vec"), alSym("n"), "a"},
			},
		},
		[]any{
			alSym("def"),
			alSym("l3"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("i64")}, alSym("y")},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("x"), 0},
			},
		},
		[]any{
			alSym("def"),
			alSym("l4"),
			nil,
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("fx+"), alSym("i64")}, alSym("y")},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), 1, 2},
			},
		},
		[]any{
			alSym("def"),
			alSym("l5"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("!vec")}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
		[]any{
			alSym("def"),
			alSym("l6"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			[]any{
				alSym("lambda"),
				[]any{alSym("x")},
				alSym("->"),
				alSym("!vec"),
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
	}
	lamProgOk := xaoStCheckProg("t7-typed-lambda-prog", lamSrc, lamExp, laws)
	lamVerOk := alAnd(
		xaoVerifyOneStepCtx(
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("i64")}, alSym("y")},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("n"), 0},
			},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("i64")}, alSym("y")},
				alSym("->"),
				alSym("i64"),
				alSym("n"),
			},
			alSym("fxadd-zero-r"),
			alSym("fwd"),
			lmap,
			nil,
			map[any]any{},
			ivN,
		),
		func() any {
			return ((xaoVerifyOneStepCtx(
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("i64")}},
						alSym("->"),
						[]any{alSym("tuple"), []any{alSym("fx+"), alSym("n"), 0}, alSym("str")},
						alSym("x"),
					},
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("i64")}},
						alSym("->"),
						[]any{alSym("tuple"), alSym("n"), alSym("str")},
						alSym("x"),
					},
					alSym("fxadd-zero-r"),
					alSym("fwd"),
					lmap,
					nil,
					map[any]any{},
					ivN,
				) == nil) &&
				(xaoVerifyOneStepCtx(
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("!vec")}},
						alSym("->"),
						alSym("i64"),
						[]any{alSym("fx+"), alSym("n"), 0},
					},
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("!vec")}},
						alSym("->"),
						alSym("i64"),
						alSym("n"),
					},
					alSym("fxadd-zero-r"),
					alSym("fwd"),
					lmap,
					nil,
					map[any]any{},
					ivN,
				) == nil) &&
				(xaoVerifyOneStepCtx(
					[]any{
						alSym("lambda"),
						[]any{alSym("x")},
						alSym("->"),
						alSym("!vec"),
						[]any{alSym("fx+"), alSym("n"), 0},
					},
					[]any{alSym("lambda"), []any{alSym("x")}, alSym("->"), alSym("!vec"), alSym("n")},
					alSym("fxadd-zero-r"),
					alSym("fwd"),
					lmap,
					nil,
					map[any]any{},
					ivN,
				) == nil) &&
				(!(alHead(xaoParseProgram("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))")) == nil)) &&
				(alHead(xaoParseProgram("(def f () (lambda ((x i64)) -> (? i64) (->>)))")) == nil))
		},
	)
	r3 := xaoStReport(
		"t7-typed-lambda",
		alAnd(lamValOk, func() any { return alAnd(lamProgOk, func() any { return lamVerOk }) }),
		"typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected",
	)
	effHdrOk := alAnd(
		xaoEparamSymP(alSym("!e")),
		func() any {
			return alAnd(
				xaoEparamSymP(alSym("!eff1")),
				func() any {
					return alAnd(
						(xaoEparamSymP(alSym("!")) == nil),
						func() any {
							return alAnd(
								(xaoEparamSymP(alSym("!io")) == nil),
								func() any {
									return alAnd(
										(xaoEparamSymP(alSym("!fs-ro")) == nil),
										func() any {
											return alAnd(
												(xaoEparamSymP(alSym("!pure")) == nil),
												func() any {
													return alAnd(
														(xaoEparamSymP(alSym("!dyn")) == nil),
														func() any {
															return alAnd(
																(xaoEparamSymP(alSym("!vec")) == nil),
																func() any {
																	return alAnd(
																		(xaoEparamSymP(alSym("!map")) == nil),
																		func() any {
																			return alAnd(
																				(xaoEparamSymP(alSym("!i64-vec")) == nil),
																				func() any {
																					return alAnd(
																						(xaoEparamSymP(alSym("!u8-vec")) == nil),
																						func() any {
																							return alAnd(
																								(xaoEparamSymP(alSym("e")) == nil),
																								func() any {
																									return alAnd(
																										xaoFnHdrValidP([]any{alSym("f"), alSym("!e")}),
																										func() any {
																											return alAnd(
																												alEqual(xaoFnHdrName([]any{alSym("f"), alSym("!e")}), alSym("f")),
																												func() any {
																													return alAnd(
																														(xaoFnHdrTparams([]any{alSym("f"), alSym("!e")}) == nil),
																														func() any {
																															return alAnd(
																																alEqual(xaoFnHdrEparams([]any{alSym("f"), alSym("!e")}), []any{alSym("!e")}),
																																func() any {
																																	return alAnd(
																																		xaoFnHdrValidP([]any{alSym("f"), alSym("a"), alSym("b"), alSym("!e1"), alSym("!e2")}),
																																		func() any {
																																			return alAnd(
																																				alEqual(xaoFnHdrTparams([]any{alSym("f"), alSym("a"), alSym("b"), alSym("!e1"), alSym("!e2")}), []any{alSym("a"), alSym("b")}),
																																				func() any {
																																					return alAnd(
																																						alEqual(xaoFnHdrEparams([]any{alSym("f"), alSym("a"), alSym("b"), alSym("!e1"), alSym("!e2")}), []any{alSym("!e1"), alSym("!e2")}),
																																						func() any {
																																							return alAnd(
																																								(xaoFnHdrValidP([]any{alSym("f"), alSym("a"), alSym("a")}) == nil),
																																								func() any {
																																									return alAnd(
																																										(xaoFnHdrValidP([]any{alSym("f"), alSym("a"), alSym("a")}) == nil),
																																										func() any {
																																											return alAnd(
																																												(xaoFnHdrValidP([]any{alSym("f"), alSym("!e"), alSym("!e")}) == nil),
																																												func() any {
																																													return alAnd(
																																														(xaoFnHdrValidP([]any{alSym("f"), alSym("!e"), alSym("!e")}) == nil),
																																														func() any {
																																															return alAnd(
																																																(xaoFnHdrValidP([]any{alSym("f"), alSym("!io")}) == nil),
																																																func() any {
																																																	return alAnd(
																																																		(xaoFnHdrValidP([]any{alSym("f"), alSym("!pure")}) == nil),
																																																		func() any {
																																																			return alAnd(
																																																				(xaoFnHdrValidP([]any{alSym("f"), alSym("!vec")}) == nil),
																																																				func() any {
																																																					return alAnd(
																																																						(xaoFnHdrValidP([]any{alSym("f"), alSym("!")}) == nil),
																																																						func() any {
																																																							return alAnd(
																																																								xaoTypeHdrValidP(alSym("box")),
																																																								func() any {
																																																									return alAnd(
																																																										xaoTypeHdrValidP([]any{alSym("box"), alSym("a")}),
																																																										func() any {
																																																											return alAnd(
																																																												xaoTypeHdrValidP([]any{alSym("box"), alSym("!e")}),
																																																												func() any {
																																																													return alAnd(
																																																														xaoTypeHdrValidP([]any{alSym("box"), alSym("a"), alSym("!e")}),
																																																														func() any {
																																																															return alAnd(
																																																																(xaoTypeHdrValidP([]any{alSym("box"), alSym("!io")}) == nil),
																																																																func() any {
																																																																	return alAnd(
																																																																		(xaoTypeHdrValidP([]any{alSym("box"), alSym("!vec")}) == nil),
																																																																		func() any {
																																																																			return alAnd(
																																																																				(xaoTypeHdrValidP([]any{alSym("box"), alSym("a"), alSym("a")}) == nil),
																																																																				func() any {
																																																																					return alAnd(
																																																																						(xaoTypeHdrValidP([]any{alSym("box")}) == nil),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaoTypeExprPWithEff([]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), nil}, nil, nil, nil),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaoTypeExprPWithEff(
																																																																											[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!pure")},
																																																																											nil,
																																																																											nil,
																																																																											nil,
																																																																										),
																																																																										func() any {
																																																																											return alAnd(
																																																																												xaoTypeExprPWithEff(
																																																																													[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!io")},
																																																																													nil,
																																																																													nil,
																																																																													nil,
																																																																												),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaoTypeExprPWithEff(
																																																																															[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), []any{alSym("!io"), alSym("!fs-ro")}},
																																																																															nil,
																																																																															nil,
																																																																															nil,
																																																																														),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaoTypeExprPWithEff(
																																																																																	[]any{alSym("fn"), []any{alSym("a")}, alSym("a"), alSym("!e")},
																																																																																	tpA,
																																																																																	epE,
																																																																																	nil,
																																																																																),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaoTypeExprPWithEff(
																																																																																			[]any{alSym("fn"), []any{alSym("a")}, alSym("a"), []any{alSym("!io"), alSym("!e")}},
																																																																																			tpA,
																																																																																			epE,
																																																																																			nil,
																																																																																		),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				(xaoTypeExprPWithEff(
																																																																																					[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
																																																																																					nil,
																																																																																					nil,
																																																																																					true,
																																																																																				) == nil),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						(xaoTypeExprPWithEff(
																																																																																							[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), []any{alSym("!io"), alSym("!e")}},
																																																																																							nil,
																																																																																							nil,
																																																																																							true,
																																																																																						) == nil),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								(xaoTypeExprPWithEff(
																																																																																									[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), []any{alSym("!pure"), alSym("!io")}},
																																																																																									nil,
																																																																																									epE,
																																																																																									true,
																																																																																								) == nil),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										(xaoTypeExprPWithEff(
																																																																																											[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!vec")},
																																																																																											nil,
																																																																																											epE,
																																																																																											true,
																																																																																										) == nil),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												(xaoTypeExprPWithEff(
																																																																																													[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("foo")},
																																																																																													nil,
																																																																																													epE,
																																																																																													true,
																																																																																												) == nil),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														xaoValidCapSpecWithP(alSym("!e"), epE),
																																																																																														func() any {
																																																																																															return alAnd(
																																																																																																xaoValidCapSpecWithP([]any{alSym("!io"), alSym("!e")}, epE),
																																																																																																func() any {
																																																																																																	return ((xaoValidCapSpecWithP(alSym("!e"), nil) == nil) &&
																																																																																																		alEqual(xaoSplitRetRefinementWithEff(
																																																																																																			[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
																																																																																																			nil,
																																																																																																			epE,
																																																																																																		), alCons([]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}, nil)) &&
																																																																																																		alEqual(xaoSplitRetRefinementWithEff(
																																																																																																			[]any{
																																																																																																				[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
																																																																																																				[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
																																																																																																			},
																																																																																																			nil,
																																																																																																			epE,
																																																																																																		), alCons([]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}, []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
																																																																																																		alEqual(xaoSplitRetRefinementWithEff(
																																																																																																			[]any{alSym("option"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
																																																																																																			nil,
																																																																																																			epE,
																																																																																																		), alCons([]any{alSym("option"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}}, nil)))
																																																																																																},
																																																																																															)
																																																																																														},
																																																																																													)
																																																																																												},
																																																																																											)
																																																																																										},
																																																																																									)
																																																																																								},
																																																																																							)
																																																																																						},
																																																																																					)
																																																																																				},
																																																																																			)
																																																																																		},
																																																																																	)
																																																																																},
																																																																															)
																																																																														},
																																																																													)
																																																																												},
																																																																											)
																																																																										},
																																																																									)
																																																																								},
																																																																							)
																																																																						},
																																																																					)
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	effSrc := alCat("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n", "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n", "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n", "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n", "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n")
	effExp := []any{
		[]any{
			alSym("def"),
			[]any{alSym("apply1"), alSym("!e")},
			[]any{
				[]any{alSym("f"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			alSym("!e"),
			[]any{alSym("funcall"), alSym("f"), alSym("n")},
		},
		[]any{
			alSym("def-"),
			[]any{alSym("apply2"), alSym("a"), alSym("!e")},
			[]any{
				[]any{alSym("f"), []any{alSym("fn"), []any{alSym("a")}, alSym("a"), alSym("!e")}},
				[]any{alSym("x"), alSym("a")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			alSym("a"),
			[]any{alSym("!io"), alSym("!e")},
			[]any{alSym("print"), []any{alSym("fx+"), alSym("n"), 0}},
			[]any{alSym("funcall"), alSym("f"), alSym("x")},
		},
		[]any{
			alSym("defun"),
			[]any{alSym("make-fn"), alSym("!e")},
			[]any{
				[]any{alSym("f"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("funcall"), alSym("f"), alSym("n")},
			},
		},
		[]any{
			alSym("def"),
			[]any{alSym("bad-cap"), alSym("!io")},
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			[]any{alSym("bad-dup"), alSym("!e"), alSym("!e")},
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fx+"), alSym("n"), 0},
		},
	}
	effProgOk := xaoStCheckProg("t7-effect-poly-prog", effSrc, effExp, laws)
	effImpForms := alTail(xaoParseProgram("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n"))
	effImpMap := xaoFindImpureDefuns(effImpForms)
	effCertP := xaoParseProgram("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))")
	effExtraOk := alAnd(
		alHas(effImpMap, alSym("poly-e")),
		func() any {
			return alAnd(
				(!(alHas(effImpMap, alSym("pure-a")))),
				func() any {
					return alAnd(
						alHead(effCertP),
						func() any {
							return alAnd(
								func() any {
									of, _sv, cr := xaoOptimizeProgramCertEx(alTail(effCertP), laws, 4, 250, true)
									return alAnd(
										alEqual(of, []any{
											[]any{
												alSym("def"),
												[]any{alSym("poly-lean"), alSym("!e")},
												[]any{[]any{alSym("n"), alSym("i64")}},
												alSym("->"),
												alSym("i64"),
												alSym("!e"),
												alSym("n"),
											},
										}),
										func() any {
											return xaoStrContainsP(xaoEmitLeanProofText(cr, laws), "theorem opt_poly_lean_sound")
										},
									)
								}(),
								func() any {
									return ((!(alHead(xaoParseProgram("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))")) == nil)) &&
										(alHead(xaoParseProgram("(def (f !e) ((x i64)) -> i64 !e (->>))")) == nil))
								},
							)
						},
					)
				},
			)
		},
	)
	r4 := xaoStReport(
		"t7-effect-fn-and-poly-headers",
		alAnd(effHdrOk, func() any { return alAnd(effProgOk, func() any { return effExtraOk }) }),
		"3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and type-header !e validation verified",
	)
	ftTypesOk := alAnd(
		xaoBuiltinTypeCtorP("future"),
		func() any {
			return alAnd(
				xaoBuiltinTypeCtorP("tuple"),
				func() any {
					return alAnd(
						xaoKnownFieldTypeP(alSym("future")),
						func() any {
							return alAnd(
								xaoTypeExprPWith(alSym("future"), nil, nil),
								func() any {
									return alAnd(
										xaoTypeExprPWith([]any{alSym("future"), alSym("i64")}, nil, nil),
										func() any {
											return alAnd(
												xaoTypeExprPWith([]any{alSym("future"), []any{alSym("list"), alSym("i64")}}, nil, nil),
												func() any {
													return alAnd(
														(xaoTypeExprPWith([]any{alSym("future")}, nil, true) == nil),
														func() any {
															return alAnd(
																(xaoTypeExprPWith([]any{alSym("future"), alSym("i64"), alSym("str")}, nil, true) == nil),
																func() any {
																	return alAnd(
																		(xaoTypeExprPWith([]any{alSym("future"), alSym("!vec")}, nil, true) == nil),
																		func() any {
																			return alAnd(
																				(xaoTypeExprPWith([]any{alSym("future"), []any{alSym("!vec"), alSym("i64")}}, nil, true) == nil),
																				func() any {
																					return alAnd(
																						xaoTypeExprPWith([]any{alSym("tuple"), alSym("i64")}, nil, nil),
																						func() any {
																							return alAnd(
																								xaoTypeExprPWith([]any{alSym("tuple"), alSym("i64"), alSym("str"), alSym("bool")}, nil, nil),
																								func() any {
																									return alAnd(
																										xaoTypeExprPWith(
																											[]any{alSym("tuple"), []any{alSym("?"), alSym("i64")}, []any{alSym("future"), alSym("str")}},
																											nil,
																											nil,
																										),
																										func() any {
																											return ((xaoTypeExprPWith(alSym("tuple"), nil, true) == nil) &&
																												(xaoTypeExprPWith([]any{alSym("tuple")}, nil, true) == nil) &&
																												(xaoTypeExprPWith([]any{alSym("tuple"), alSym("!vec")}, nil, true) == nil) &&
																												(xaoTypeExprPWith(
																													[]any{alSym("tuple"), alSym("i64"), []any{alSym("!vec"), alSym("i64")}},
																													nil,
																													true,
																												) == nil) &&
																												alEqual(xaoSplitRetRefinementWith([]any{alSym("future"), []any{alSym("list"), alSym("i64")}}, nil), alCons([]any{alSym("future"), []any{alSym("list"), alSym("i64")}}, nil)) &&
																												alEqual(xaoSplitRetRefinementWith(
																													[]any{alSym("future"), []any{alSym("not"), []any{alSym("null"), alSym("result")}}},
																													nil,
																												), alCons(alSym("future"), []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
																												alEqual(xaoSplitRetRefinementWith(
																													[]any{
																														[]any{alSym("future"), alSym("i64")},
																														[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
																													},
																													nil,
																												), alCons([]any{alSym("future"), alSym("i64")}, []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
																												alEqual(xaoSplitRetRefinementWith([]any{alSym("tuple"), []any{alSym("list"), alSym("i64")}}, nil), alCons([]any{alSym("tuple"), []any{alSym("list"), alSym("i64")}}, nil)) &&
																												alEqual(xaoSplitRetRefinementWith(
																													[]any{
																														[]any{alSym("tuple"), alSym("i64"), alSym("str")},
																														[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
																													},
																													nil,
																												), alCons([]any{alSym("tuple"), alSym("i64"), alSym("str")}, []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
																												(xaoUserStructRetP(alSym("future")) == nil) &&
																												(xaoUserStructRetP([]any{alSym("future"), alSym("i64")}) == nil) &&
																												(xaoUserStructRetP([]any{alSym("tuple"), alSym("i64"), alSym("str")}) == nil) &&
																												(xaoPureExprP([]any{alSym("future"), []any{alSym("+"), 1, 2}}) == nil) &&
																												(xaoPureExprP([]any{alSym("spawn-future"), []any{alSym("+"), 1, 2}}) == nil) &&
																												(xaoPureExprP([]any{alSym("force"), alSym("f")}) == nil))
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	ftSrc := alCat("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n", "(def f2 ((n i64)) -> future (future (fx* n 1)))\n", "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n", "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n")
	ftExp := []any{
		[]any{
			alSym("def"),
			alSym("f1"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("future"), alSym("i64")},
			[]any{alSym("future"), alSym("n")},
		},
		[]any{
			alSym("def"),
			alSym("f2"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("future"),
			[]any{alSym("future"), alSym("n")},
		},
		[]any{
			alSym("def"),
			alSym("f3"),
			[]any{
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("t1"), []any{alSym("tuple"), alSym("i64"), alSym("str")}},
			},
			alSym("->"),
			[]any{alSym("tuple"), alSym("i64"), alSym("str")},
			[]any{alSym("vec"), alSym("n"), "x"},
		},
		[]any{
			alSym("def"),
			alSym("f4"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				[]any{alSym("tuple"), alSym("i64"), alSym("i64")},
				[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
			},
			[]any{alSym("vec"), alSym("n"), alSym("n")},
		},
	}
	ftProgOk := xaoStCheckProg("t7-future-tuple-prog", ftSrc, ftExp, laws)
	r5 := xaoStReport(
		"t7-future-and-tuple-types",
		alAnd(ftTypesOk, func() any { return ftProgOk }),
		"future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized",
	)
	emptySym := alSym("")
	h1Ok := alAnd(
		(xaoFnHdrValidP([]any{alSym("f"), emptySym}) == nil),
		func() any {
			return alAnd(
				(xaoFnHdrValidP(emptySym) == nil),
				func() any {
					return alAnd(
						(xaoFnHdrValidP([]any{emptySym, alSym("a")}) == nil),
						func() any {
							return alAnd(
								(xaoTypeHdrValidP(emptySym) == nil),
								func() any {
									return alAnd(
										(xaoTypeHdrValidP([]any{alSym("box"), emptySym}) == nil),
										func() any {
											return alAnd(
												(xaoTypeHdrValidP([]any{emptySym, alSym("a")}) == nil),
												func() any {
													return func() any {
														pEmp := xaoParseProgram("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n")
														return alAnd(
															alHead(pEmp),
															func() any {
																return func() any {
																	of, _sv, _cr := xaoOptimizeProgramGuarded(alTail(pEmp), laws, 4, 250, nil, tmpDir)
																	return alEqual(of, alTail(pEmp))
																}()
															},
														)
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
	m1Src := alCat("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n", "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n", "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n", "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n", "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n")
	m1Exp := []any{
		[]any{
			alSym("def"),
			alSym("f1"),
			nil,
			[]any{
				alSym("car"),
				[]any{
					alSym("cons"),
					42,
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!undeclared")}}},
						alSym("->"),
						alSym("i64"),
						1,
					},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("f2"),
			nil,
			[]any{
				alSym("car"),
				[]any{
					alSym("cons"),
					42,
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("i64")}},
						alSym("->"),
						[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!undeclared")},
						alSym("x"),
					},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("f3"),
			nil,
			[]any{
				alSym("if"),
				[]any{
					alSym("lambda"),
					[]any{[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!undeclared")}}},
					alSym("->"),
					alSym("i64"),
					1,
				},
				42,
				42,
			},
		},
		[]any{
			alSym("def"),
			alSym("f4"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!undeclared")}}},
				[]any{alSym("values"), 1},
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
		[]any{
			alSym("def"),
			[]any{alSym("f5"), alSym("!e")},
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("!e"),
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!undeclared")}}},
				[]any{alSym("values"), 1},
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
		[]any{
			alSym("def"),
			[]any{alSym("g-poly"), alSym("!e")},
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("!e"),
			[]any{
				alSym("bind"),
				[]any{[]any{alSym("f"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}}},
				[]any{
					alSym("values"),
					[]any{
						alSym("lambda"),
						[]any{[]any{alSym("x"), alSym("i64")}},
						alSym("->"),
						alSym("i64"),
						[]any{alSym("+"), alSym("x"), 1},
					},
				},
				alSym("n"),
			},
		},
		[]any{
			alSym("def"),
			[]any{alSym("h-poly"), alSym("!e")},
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				alSym("fn"),
				[]any{[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
				alSym("i64"),
				alSym("!e"),
			},
			[]any{
				alSym("lambda"),
				[]any{[]any{alSym("f"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("funcall"), alSym("f"), alSym("n")},
			},
		},
	}
	m1Ok := alAnd(
		(xaoValidTypedBindersP([]any{[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!undeclared")}}}) == nil),
		func() any {
			return alAnd(
				xaoValidTypedBindersWithP(
					[]any{[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}}},
					epE,
				),
				func() any {
					return alAnd(
						(xaoValidLambdaFormP(
							[]any{
								alSym("lambda"),
								[]any{[]any{alSym("x"), alSym("i64")}},
								alSym("->"),
								[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!undeclared")},
								alSym("x"),
							},
						) == nil),
						func() any {
							return alAnd(
								xaoValidLambdaFormWithP(
									[]any{
										alSym("lambda"),
										[]any{[]any{alSym("x"), alSym("i64")}},
										alSym("->"),
										[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
										alSym("x"),
									},
									epE,
								),
								func() any {
									return xaoStCheckProg("t7-m1-undeclared-eff-prog", m1Src, m1Exp, laws)
								},
							)
						},
					)
				},
			)
		},
	)
	l1Ok := alAnd(
		xaoTypeExprPWith([]any{alSym("struct"), alSym("foo")}, nil, nil),
		func() any {
			return ((xaoTypeExprPWith([]any{alSym("struct"), alSym("!vec")}, nil, true) == nil) &&
				(xaoTypeExprPWith([]any{alSym("struct"), alSym("!e")}, nil, true) == nil) &&
				(xaoTypeExprPWithEff([]any{alSym("struct"), alSym("!e")}, nil, epE, true) == nil) &&
				(xaoTypeExprPWith([]any{alSym("struct"), emptySym}, nil, true) == nil))
		},
	)
	r6 := xaoStReport(
		"t7-audit-regressions-h1-m1-l1",
		alAnd(h1Ok, func() any { return alAnd(m1Ok, func() any { return l1Ok }) }),
		func() any { if (alTruthy(h1Ok) && alTruthy(m1Ok) && alTruthy(l1Ok)) { return "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified" }; return alCat("h1=", alStr(h1Ok), " m1=", alStr(m1Ok), " l1=", alStr(l1Ok)) }(),
	)
	return alAnd(
		r1,
		func() any {
			return alAnd(
				r2,
				func() any {
					return alAnd(
						r3,
						func() any {
							return alAnd(r4, func() any { return alAnd(r5, func() any { return r6 }) })
						},
					)
				},
			)
		},
	)
}

// Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
// rewritten == verified == rcnt.
// !caps: (!io !fs-ro !try)
func xaoStCheckGuarded(name any, src any, expectedForms any, rcnt int64, dir any, laws any) any {
	pres := xaoParseProgram(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		oforms, sv, _cr := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, nil, dir)
		return xaoStReport(
			name,
			(alEqual(oforms, expectedForms) && (alAt(sv, 1) == rcnt) && (alAt(sv, 2) == rcnt)),
			alCat(formatProgram(xaoFlDec(oforms)), " rewritten=", alStr(alAt(sv, 1)), " verified=", alStr(alAt(sv, 2))),
		)
	}
}

// Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
// rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
// !caps: (!io !fs-ro !try)
func xaoStKeptGuarded(name any, src any, dir any, laws any) any {
	pres := xaoParseProgram(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		of1, sv1, _c1 := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, nil, dir)
		of2, sv2, cr2 := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, true, dir)
		return xaoStReport(
			name,
			(alEqual(of1, alTail(pres)) &&
				alEqual(of2, alTail(pres)) &&
				(alAt(sv1, 1) == 0) &&
				(alAt(sv1, 2) == 0) &&
				(alAt(sv2, 1) == 0) &&
				(cr2 == nil)),
			alCat(formatProgram(xaoFlDec(of1)), " rewritten=", alStr(alAt(sv1, 1))),
		)
	}
}

// Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
// def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
// !caps: (!io !fs-ro !try)
func xaoStTestSyntaxSlots(laws any, tmpDir any) any {
	return xaoAllPass(
		xaoStKeptGuarded("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))", tmpDir, laws),
		xaoStKeptGuarded("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))", tmpDir, laws),
		xaoStKeptGuarded(
			"opt1-dyn-head-if-carcons",
			"(def f (if) ((car (cons if 0)) 10 20))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt1-dyn-head-progn",
			"(def f (progn) ((if t progn progn) 10 20))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))", tmpDir, laws),
		xaoStKeptGuarded(
			"opt1-dyn-head-values",
			"(def f (values) ((if t values values) 10 20))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))", tmpDir, laws),
		xaoStKeptGuarded(
			"opt1-dyn-head-arrow-kw",
			"(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))", tmpDir, laws),
		xaoStKeptGuarded(
			"opt1-dyn-head-literals",
			"(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt1-dyn-head-new-lambda",
			"(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt1-dyn-head-carcons-lambda",
			"(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt1-dyn-head-verbatim",
			"(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt1-dyn-head-lambda-body-kept",
			"(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))",
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"opt1-dyn-head-args-opt",
			"(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("and"), []any{alSym("y"), alSym("i64")}},
					[]any{[]any{alSym("if"), true, alSym("and"), alSym("and")}, alSym("y"), 20},
				},
			},
			1,
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt2-hdr-requires",
			"(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt2-hdr-cap-call",
			"(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt2-hdr-arrow-trap",
			"(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)", tmpDir, laws),
		xaoStKeptGuarded("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)", tmpDir, laws),
		xaoStKeptGuarded(
			"opt2-hdr-unknown-cap-list",
			"(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt2-hdr-after-ret-and-cap",
			"(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt2-hdr-after-contract",
			"(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)",
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"opt2-hdr-rest-still-opt",
			"(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))",
			[]any{
				[]any{
					alSym("def"),
					alSym("requires"),
					[]any{alSym("s")},
					alSym("!io"),
					[]any{alSym("print"), alSym("s")},
					nil,
				},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("!io"),
					[]any{alSym("if"), true, []any{alSym("requires"), "S"}, []any{alSym("requires"), "S"}},
					alSym("x"),
				},
			},
			1,
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt2-hdr-single-form-kept",
			"(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt3-match-when",
			"(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt3-match-when-2-forms",
			"(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt3-recv-match-when",
			"(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))",
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"opt3-match-rest-still-opt",
			"(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym(":when"), []any{alSym("x"), alSym("i64")}},
					[]any{
						alSym("match"),
						1,
						[]any{alSym("_"), []any{alSym("if"), true, alSym(":when"), alSym(":when")}, alSym("x"), 42},
					},
				},
			},
			1,
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"opt3-guarded-body-free",
			"(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym(":when"), []any{alSym("x"), alSym("i64")}},
					[]any{alSym("match"), 1, []any{alSym("_"), alSym(":when"), true, alSym(":when"), alSym("x")}},
				},
			},
			1,
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt3-cond-else-test",
			"(def f (c) (cond ((if c else else) 1) (t 2)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt3-cond-otherwise-test",
			"(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))",
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"opt3-cond-test-still-opt",
			"(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					[]any{alSym("cond"), []any{[]any{alSym(">"), alSym("x"), 0}, 1}, []any{true, 2}},
				},
			},
			1,
			tmpDir,
			laws,
		),
	)
}

// Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
// clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
// !caps: (!io !fs !try)
func xaoStTestMacroGuard2(laws any, tmpDir any) any {
	libd := xaoPathJoin(tmpDir, "o4lib")
	_m1 := sysMkdir(libd)
	_w1 := writeFile(xaoPathJoin(libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n")
	_w2 := writeFile(
		xaoPathJoin(tmpDir, "genmod.aln"),
		"(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n",
	)
	_w3 := writeFile(
		xaoPathJoin(tmpDir, "o5gen.aln"),
		"(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n",
	)
	_w4 := writeFile(xaoPathJoin(tmpDir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n")
	_w5 := writeFile(
		xaoPathJoin(tmpDir, "o5mm.aln"),
		"(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n",
	)
	_w6 := writeFile(
		xaoPathJoin(tmpDir, "o9mq.aln"),
		"(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n",
	)
	o9Path := xaoPathJoin(tmpDir, "o9main.aln")
	_w7 := writeFile(o9Path, "(import o9mq)\n(def main () (qi (->>)))\n")
	o9bPath := xaoPathJoin(tmpDir, "o9miss.aln")
	_w8 := writeFile(o9bPath, "(import o9nosuch)\n(def main () (foo (->>)))\n")
	o4Src := "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
	o4P := xaoParseProgram(o4Src)
	o4LeanOk := alAnd(
		alHead(o4P),
		func() any {
			return func() any {
				_of, sv, cr := xaoOptimizeProgramGuarded(alTail(o4P), laws, 4, 250, true, tmpDir)
				lean := xaoEmitLeanProofText(cr, laws)
				return ((alAt(sv, 0) == 2) &&
					(alAt(sv, 1) == 0) &&
					(alAt(sv, 2) == 0) &&
					(cr == nil) &&
					(!(alTruthy(xaoStrContainsP(lean, "theorem opt_f_sound")))))
			}()
		},
	)
	o4LibP := xaoParseProgram("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))")
	o4LibOk := alAnd(
		alHead(o4LibP),
		func() any {
			return func() any {
				of, sv, _cr := xaoOptimizeProgramGuardedEx(alTail(o4LibP), laws, 4, 250, nil, tmpDir, []any{libd})
				return (alEqual(of, []any{
						[]any{alSym("import"), alSym("o4ext")},
						[]any{
							alSym("def"),
							alSym("f"),
							[]any{[]any{alSym("x"), alSym("i64")}},
							alSym("->"),
							alSym("i64"),
							[]any{alSym("fx*"), alSym("x"), 8},
						},
						[]any{
							alSym("def"),
							alSym("g"),
							[]any{[]any{alSym("y"), alSym("i64")}},
							alSym("->"),
							alSym("i64"),
							alSym("y"),
						},
					}) &&
					(alAt(sv, 1) == 1))
			}()
		},
	)
	o9File := xaoParseProgramFile(o9Path, nil)
	o9Miss := xaoParseProgramFile(o9bPath, nil)
	bigSrc := alCat("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))", " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))")
	return xaoAllPass(
		xaoStReport(
			"opt4-strict-lean-honest",
			o4LeanOk,
			"top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem",
		),
		xaoStKeptGuarded("opt4-strict-car", o4Src, tmpDir, laws),
		xaoStKeptGuarded(
			"opt4-strict-plus",
			"(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt4-strict-fxmul",
			"(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt4-strict-in-module",
			"(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt4-strict-toplevel-expr",
			"(print 1) (def f ((x i64)) -> i64 (fx+ x 0))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt4-unresolved-import",
			"(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))",
			tmpDir,
			laws,
		),
		xaoStReport(
			"opt4-lib-dir-import-shadows",
			o4LibOk,
			"--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)",
		),
		xaoStKeptGuarded(
			"opt5-ext-module-macro-call",
			"(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt5-transitive-ext-macro-call",
			"(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt5-ext-macro-generating-macro",
			"(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt6-case-quote-clause",
			"(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt6-cond-quote-clause",
			"(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt6-let-quote-binding",
			"(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))",
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"opt6-other-defs-still-opt",
			"(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))",
			[]any{
				[]any{
					alSym("defmacro"),
					alSym("mym"),
					[]any{alSym("x")},
					[]any{alSym("list"), []any{alSym("quote"), alSym("quote")}, alSym("x")},
				},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("k")},
					[]any{
						alSym("case"),
						alSym("k"),
						[]any{alSym("quote"), []any{alSym("mym"), []any{alSym("fx+"), 1, 2}}},
						[]any{alSym("else"), 0},
					},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("y"),
				},
			},
			1,
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt7-kept-sentinel-swap",
			"(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded("opt7-kept-sentinel-bigint-neg", bigSrc, tmpDir, laws),
		xaoStCheckGuarded(
			"opt7-positional-restore",
			"(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))",
			[]any{
				[]any{alSym("defmacro"), alSym("idm"), []any{alSym("x")}, alSym("x")},
				[]any{
					alSym("module"),
					alSym("a"),
					[]any{alSym("export"), alSym("f"), alSym("g")},
					[]any{
						alSym("def"),
						alSym("f"),
						[]any{alSym("x")},
						[]any{alSym("idm"), []any{alSym("+"), alSym("x"), 1}},
					},
					[]any{
						alSym("def"),
						alSym("g"),
						[]any{[]any{alSym("y"), alSym("i64")}},
						alSym("->"),
						alSym("i64"),
						alSym("y"),
					},
				},
				[]any{
					alSym("module"),
					alSym("b"),
					[]any{alSym("export"), alSym("f")},
					[]any{alSym("def"), alSym("f"), []any{alSym("x")}, []any{alSym("idm"), alSym("x")}},
					[]any{
						alSym("def"),
						alSym("h"),
						[]any{[]any{alSym("z"), alSym("i64")}},
						alSym("->"),
						alSym("i64"),
						alSym("z"),
					},
				},
			},
			2,
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt8-dotted-qq",
			"(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt8-nested-dotted-qq",
			"(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt8-defmacro-dotted-rest",
			"(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))",
			tmpDir,
			laws,
		),
		xaoStReport(
			"opt8-improper-still-rejected",
			((alHead(xaoParseProgram("(def f (x) `(a ,(b . c)))")) == nil) &&
				(alHead(xaoParseProgram("(def f () (quote a . 1.5))")) == nil) &&
				(alHead(xaoParseProgram("(def f () `(a (unquote b . 1.5)))")) == nil) &&
				(alHead(xaoParseProgram("(defmacro m (a . 1.5) a) (def main () 1)")) == nil) &&
				(alHead(xaoParseProgram("(defmacro m (a) a . 1.5) (def main () 1)")) == nil) &&
				(alHead(xaoParseProgram("(def f (x) `(a ,@(list . x)))")) == nil) &&
				(alHead(xaoParseProgram("(defmacro m (a . 5) a)")) == nil) &&
				(alHead(xaoParseProgram("(def f (a . rest) a)")) == nil) &&
				(alHead(xaoParseProgram("(def f (x) `(a (unquote . x)))")) == nil) &&
				(alHead(xaoParseProgram("(def f (x) (quasiquote . x))")) == nil) &&
				(alHead(xaoParseProgram("quote (a . b)")) == nil) &&
				(alHead(xaoParseProgram("quasiquote (def f (x) (a . b))")) == nil)),
			"unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected",
		),
		xaoStKeptGuarded(
			"opt9-thread-in-macro-arg",
			"(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"opt9-thread-macro-in-step-args",
			"(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))",
			tmpDir,
			laws,
		),
		xaoStReport(
			"opt9-thread-macro-step-head-is-code",
			(alHead(xaoParseProgram("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))")) == nil),
			"a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does",
		),
		xaoStKeptGuarded(
			"opt9-thread-in-module-macro",
			"(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))",
			tmpDir,
			laws,
		),
		xaoStReport(
			"opt9-thread-outside-macro-rejected",
			((alHead(xaoParseProgram("(def g (x) x) (def f () (g (->>)))")) == nil) &&
				(alHead(xaoParseProgram("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))")) == nil)),
			"malformed ->> in ordinary code still rejected",
		),
		xaoStReport(
			"opt9-cli-imported-macro-and-fail-closed",
			alAnd(
				alHead(o9File),
				func() any {
					return alAnd(
						alHead(o9Miss),
						func() any {
							return func() any {
								of, _sv, _cr := xaoOptimizeProgramGuardedRes(
								alAt(alTail(o9Miss), 0),
								laws,
								4,
								250,
								nil,
								alAt(alTail(o9Miss), 1),
							)
								return alEqual(of, alAt(alTail(o9Miss), 0))
							}()
						},
					)
				},
			),
			"imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim",
		),
		xaoStReport(
			"opt9-fail-closed-still-checks-code",
			alAnd(
				(alHead(xaoParseProgram("(import o9nosuch) (def f () (->>))")) == nil),
				func() any {
					return alAnd(
						(alHead(xaoParseProgram("(mystery 1) (def f (c) (if c (->>) 0))")) == nil),
						func() any {
							return alHead(xaoParseProgram("(mystery 1) (def f (c) (if c (foo (->>)) 0))"))
						},
					)
				},
			),
			"under fail-closed guards ->> is still validated outside possible macro calls",
		),
	)
}

// Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
// contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
// reverted custom-law rewrites keep honest stats.
// !caps: (!io !fs !try)
func xaoStTestRedteamFixes(laws any, tmpDir any) any {
	_w1 := writeFile(
		xaoPathJoin(tmpDir, "o10typ.aln"),
		alCat("(module o10typ (export helper) (def helper () 1))\n", "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n"),
	)
	_w2 := writeFile(
		xaoPathJoin(tmpDir, "o11mq.aln"),
		"(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n",
	)
	o11Path := xaoPathJoin(tmpDir, "o11main.aln")
	_w3 := writeFile(o11Path, "(import o11mq)\n(def main () (cp (1 . 2)))\n")
	o11 := xaoParseProgramFile(o11Path, nil)
	cl := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("to-else"),
				[]any{alSym("x")},
				[]any{alSym("cons"), alSym("x"), 1},
				alSym("else"),
			},
			[]any{
				alSym("law"),
				alSym("to-when"),
				[]any{alSym("x")},
				[]any{alSym("cons"), alSym("x"), 2},
				alSym(":when"),
			},
		},
	)
	claws := func() any { if alTruthy(alHead(cl)) { return xaoAppendFast(laws, alTail(cl)) }; return laws }()
	csP := xaoParseProgram(alCat("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n", "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n"))
	csOk := alAnd(
		alHead(cl),
		func() any {
			return alAnd(
				alHead(csP),
				func() any {
					return func() any {
						of, sv, _cr := xaoOptimizeProgramGuarded(alTail(csP), claws, 4, 250, nil, tmpDir)
						return (alEqual(of, []any{
								[]any{
									alSym("def"),
									alSym("f"),
									[]any{[]any{alSym("x"), alSym("i64")}},
									alSym("->"),
									alSym("i64"),
									[]any{alSym("cond"), []any{[]any{alSym("cons"), 0, 1}, alSym("x")}, []any{true, 2}},
								},
								[]any{
									alSym("def"),
									alSym("g"),
									[]any{[]any{alSym("x"), alSym("i64")}},
									alSym("->"),
									alSym("i64"),
									[]any{
										alSym("match"),
										1,
										[]any{alSym("_"), []any{alSym("cons"), 0, 2}, alSym("x"), 42},
										[]any{alSym("_"), 99},
									},
								},
							}) &&
							(alAt(sv, 1) == 2) &&
							(alAt(sv, 2) == 2) &&
							(alAt(sv, 5) == 0))
					}()
				},
			)
		},
	)
	return xaoAllPass(
		xaoStKeptGuarded(
			"rev1-type-macro-local",
			"(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev1-type-macro-imported",
			"(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev1-type-macro-generates-macro",
			"(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev2-single-form-contract-in-module",
			"(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev2-single-form-requires-decreases",
			"(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev3-lambda-typed-let",
			"(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev3-lambda-ho-arg",
			"(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev3-lambda-pmap-xa-try",
			"(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))",
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"rev3-lambda-unmoved-still-opt",
			"(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("y"), alSym("i64")}},
					[]any{alSym("list"), []any{alSym("lambda"), []any{alSym("x")}, alSym("x")}, alSym("y")},
				},
			},
			1,
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev4-dotted-macro-arg",
			"(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev4-dotted-toplevel-macro-arg",
			"(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"rev4-dotted-case-key-and-pattern",
			"(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))",
			tmpDir,
			laws,
		),
		xaoStReport(
			"rev4-dotted-code-still-rejected",
			((alHead(xaoParseProgram("(def f (x) `(1 . #(2 ,(a . b))))")) == nil) &&
				(alHead(xaoParseProgram("(def f () (case 1 (1 (a . b)) (else 0)))")) == nil) &&
				(alHead(xaoParseProgram("(def f (x) (match x (_ (a . b))))")) == nil) &&
				(alHead(xaoParseProgram("(def f () !actors (recv-match ((:after (a . b)) 0)))")) == nil) &&
				(alHead(xaoParseProgram("(def g (x) x) (def main () (g (1 . 2)))")) == nil) &&
				(alHead(xaoParseProgram("(defmacro m (x) x) (def main () (m . 1))")) == nil)),
			"dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected",
		),
		xaoStReport(
			"rev4-cli-imported-macro-dotted-arg",
			alHead(o11),
			"a resolved imported macro may take dotted data",
		),
		xaoStReport(
			"rev6-reverted-custom-law-stats",
			csOk,
			"reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0",
		),
	)
}

// Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
// macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
// !caps: (!io !fs !exec !try)
func xaoStTestR2Fixes(laws any, tmpDir any) any {
	_w1 := writeFile(
		xaoPathJoin(tmpDir, "o12vmm.aln"),
		"(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n",
	)
	secret := xaoPathJoin(tmpDir, "o12secret.aln")
	_w2 := writeFile(secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n")
	_c1 := sysExec([]any{"/bin/chmod", "000", secret}, "")
	rdOk := alEq(alAt(xaTry(
		func() any {
			return readFile(secret)
		},
	), 0), alSym("ok"))
	pf := xaoParseProgramFile(secret, nil)
	lf := xaoLoadLawsFile(secret)
	f7Ok := alOr(
		rdOk,
		func() any {
			return ((alHead(pf) == nil) &&
				alEqual(alTail(pf), alCat("cannot read file: ", secret)) &&
				(alHead(lf) == nil) &&
				alEqual(alTail(lf), alCat("cannot read file: ", secret)))
		},
	)
	_c2 := sysExec([]any{"/bin/chmod", "600", secret}, "")
	parSrc := alCat("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n", "(def a2 ((x i64)) -> i64 (fx* x 8))\n", "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n", "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n", "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n")
	parExp := []any{
		[]any{alSym("defmacro"), alSym("idm"), []any{alSym("x")}, alSym("x")},
		[]any{
			alSym("def"),
			alSym("a1"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("x"),
		},
		[]any{
			alSym("def"),
			alSym("p1"),
			[]any{alSym("x")},
			[]any{alSym("idm"), []any{alSym("fx+"), 1, 2}},
		},
		[]any{
			alSym("def"),
			alSym("a2"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fxshl"), alSym("x"), 3},
		},
		[]any{
			alSym("module"),
			alSym("m"),
			[]any{alSym("export"), alSym("p2"), alSym("a3")},
			[]any{alSym("def"), alSym("p2"), []any{alSym("x")}, []any{alSym("idm"), alSym("x")}},
			[]any{
				alSym("def"),
				alSym("a3"),
				[]any{[]any{alSym("y"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				0,
			},
		},
		[]any{
			alSym("def"),
			alSym("a4"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("x"),
		},
		[]any{alSym("def"), alSym("p3"), nil, []any{alSym("idm"), 7}},
		[]any{
			alSym("def"),
			alSym("a5"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fx+"), alSym("x"), 1},
		},
		[]any{
			alSym("def"),
			alSym("a6"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("x"),
		},
		[]any{
			alSym("def"),
			alSym("p4"),
			[]any{alSym("x")},
			[]any{alSym("idm"), []any{alSym("fx*"), alSym("x"), 4}},
		},
	}
	parP := xaoParseProgram(parSrc)
	parOk := alAnd(
		alHead(parP),
		func() any {
			return alAnd(
				(alLen(alTail(parP)) >= 8),
				func() any {
					return func() any {
						of, sv, _cr := xaoOptimizeProgramGuarded(alTail(parP), laws, 4, 250, nil, tmpDir)
						return (alEqual(of, parExp) && (alAt(sv, 1) == 6) && (alAt(sv, 2) == 6))
					}()
				},
			)
		},
	)
	mmForms := []any{
		[]any{alSym("defmacro"), alSym("m"), []any{alSym("x")}, alSym("x")},
		[]any{alSym("def"), alSym("f"), nil, []any{alSym("m"), 1}},
		[]any{
			alSym("module"),
			alSym("m"),
			[]any{alSym("def"), alSym("g"), nil, []any{alSym("m"), 2}},
			[]any{alSym("def"), alSym("h"), nil, 3},
		},
	}
	mmMacros := alPut(map[any]any{}, alSym("m"), true)
	mmOk := func() any {
		pforms, _n := xaoMgProtectLoop(mmForms, mmMacros, nil, 0)
		return alAnd(
			alHead(xaoMgRestoreLoop(mmForms, pforms, mmMacros, nil)),
			func() any {
				return alAnd(
					alEqual(alTail(xaoMgRestoreLoop(mmForms, pforms, mmMacros, nil)), mmForms),
					func() any {
						return alAnd(
							(alHead(xaoMgRestoreLoop(mmForms, alTail(pforms), mmMacros, nil)) == nil),
							func() any {
								return alAnd(
									(alHead(xaoMgRestoreLoop(
										mmForms,
										[]any{
											alHead(pforms),
											nth(1, pforms),
											[]any{alSym("module"), alSym("m"), []any{alSym("def"), alSym("g"), nil, 1}},
										},
										mmMacros,
										nil,
									)) == nil),
									func() any {
										return alAnd(
											(alHead(xaoMgRestoreLoop(
												mmForms,
												[]any{
													alHead(pforms),
													nth(1, pforms),
													[]any{
														alSym("module"),
														alSym("n"),
														[]any{alSym("def"), alSym("g"), nil, 1},
														[]any{alSym("def"), alSym("h"), nil, 3},
													},
												},
												mmMacros,
												nil,
											)) == nil),
											func() any {
												return alAnd(
													(alHead(xaoMgRestoreLoop(
														mmForms,
														xaoAppendFast(pforms, []any{[]any{alSym("def"), alSym("extra"), nil, 1}}),
														mmMacros,
														nil,
													)) == nil),
													func() any {
														return func() any {
															kf, ksv, kcr := xaoGuardKeepAll(mmForms)
															return (alEqual(kf, mmForms) && (alAt(ksv, 1) == 0) && (alAt(ksv, 2) == 0) && (kcr == nil))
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
	}()
	return xaoAllPass(
		xaoStKeptGuarded(
			"r2-f1-vec-pvec-tag",
			"(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r2-f1-vec-struct-tag",
			"(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r2-f1-vec-adt-tag-const-fold",
			"(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r2-f1-vec-tag-separate-args",
			"(def f () (vec (fx+ 4416359 1) (lambda (x) x)))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r2-f1-vec-tag-shadowed-vec",
			"(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r2-f1-raw-struct-tag",
			"(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))",
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"r2-f1-vec-other-slots-still-opt",
			"(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("y"), alSym("i64")}},
					[]any{
						alSym("list"),
						[]any{alSym("vec"), []any{alSym("quote"), alSym("__pvec")}, alSym("y"), 2, 3, 4},
						[]any{alSym("vec"), alSym("y"), []any{alSym("fxshl"), alSym("y"), 1}},
					},
				},
			},
			1,
			tmpDir,
			laws,
		),
		xaoStKept("r2-f2-and-true-kept", []any{alSym("and"), true, alSym("x")}, laws),
		xaoStKept("r2-f2-or-false-kept", []any{alSym("or"), nil, alSym("x")}, laws),
		xaoStKept("r2-f2-and-false-kept", []any{alSym("and"), nil, alSym("x")}, laws),
		xaoStKept("r2-f2-or-true-kept", []any{alSym("or"), true, alSym("x")}, laws),
		xaoStKept("r2-f2-car-cons-kept", []any{alSym("car"), []any{alSym("cons"), "bad", 0}}, laws),
		xaoStKept("r2-f2-cdr-cons-kept", []any{alSym("cdr"), []any{alSym("cons"), 0, "bad"}}, laws),
		xaoStKept("r2-f2-append-nil-kept", []any{alSym("append"), nil, []any{alSym("list"), 1}}, laws),
		xaoStKept(
			"r2-f2-generic-fold-kept",
			[]any{
				alSym("list"),
				[]any{alSym("+"), 1, 2},
				[]any{alSym("-"), 0, 5},
				[]any{alSym("*"), 62, 65536},
			},
			laws,
		),
		xaoStKept(
			"r2-f2-if-mixed-kept",
			[]any{
				alSym("list"),
				[]any{alSym("if"), true, "s", 0},
				[]any{alSym("if"), true, true, 0},
				[]any{alSym("if"), nil, 0, alSym("two")},
				[]any{alSym("if"), true, alBigInt("99999999999999999999"), 1},
			},
			laws,
		),
		xaoStCheckOpt("r2-f2-if-same-class-int", []any{alSym("if"), true, 1, 2}, 1, laws),
		xaoStCheckOpt("r2-f2-if-same-class-str", []any{alSym("if"), nil, "a", "b"}, "b", laws),
		xaoStCheckProg(
			"r2-f2-typed-arith-kept",
			"(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("c"), []any{alSym("y"), alSym("i64")}},
					[]any{
						alSym("if"),
						alSym("c"),
						[]any{
							alSym("list"),
							[]any{alSym("string-length"), []any{alSym("+"), alSym("y"), 0}},
							[]any{alSym("string-length"), []any{alSym("*"), alSym("y"), 1}},
							[]any{alSym("string-length"), []any{alSym("-"), alSym("y"), alSym("y")}},
							[]any{alSym("string-length"), []any{alSym("-"), []any{alSym("+"), alSym("y"), 1}, 1}},
						},
						7,
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"r2-f2-if-fix-vars",
			"(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("x"),
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("len"), "ab"},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}, alSym("z")},
					[]any{alSym("if"), true, alSym("x"), alSym("z")},
				},
			},
			laws,
		),
		xaoStReport(
			"r2-f2-verifier-rejects-narrowing",
			alAnd(
				(xaoVerifyRewrite(
					[]any{alSym("car"), []any{alSym("cons"), 1, 2}},
					1,
					[]any{[]any{[]any{alSym("car"), []any{alSym("cons"), 1, 2}}, 1, alSym("car-cons"), alSym("fwd")}},
					laws,
				) == nil),
				func() any {
					return alAnd(
						(xaoVerifyRewrite(
							[]any{alSym("+"), 1, 2},
							3,
							[]any{[]any{[]any{alSym("+"), 1, 2}, 3, alSym("const-fold"), alSym("fwd")}},
							laws,
						) == nil),
						func() any {
							return alAnd(
								(xaoVerifyRewrite(
									[]any{alSym("if"), true, "s", 0},
									"s",
									[]any{[]any{[]any{alSym("if"), true, "s", 0}, "s", alSym("if-true"), alSym("fwd")}},
									laws,
								) == nil),
								func() any {
									return alAnd(
										xaoVerifyRewrite(
											[]any{alSym("if"), true, 1, 2},
											1,
											[]any{[]any{[]any{alSym("if"), true, 1, 2}, 1, alSym("if-true"), alSym("fwd")}},
											laws,
										),
										func() any {
											return xaoVerifyRewrite(
												[]any{alSym("fx+"), 1, 2},
												3,
												[]any{[]any{[]any{alSym("fx+"), 1, 2}, 3, alSym("const-fold"), alSym("fwd")}},
												laws,
											)
										},
									)
								},
							)
						},
					)
				},
			),
			"narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify",
		),
		xaoStReport(
			"r2-f3-vector-macro-args",
			alAnd(
				alHead(xaoParseProgram("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))")),
				func() any {
					return alAnd(
						alHead(xaoParseProgram("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))")),
						func() any {
							return alAnd(
								alHead(xaoParseProgram("(import vm) (def f () `#(,(mym (->>))))")),
								func() any {
									return (alHead(xaoParseProgram("(def f () `#(,(foo (->>))))")) == nil)
								},
							)
						},
					)
				},
			),
			"a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards",
		),
		xaoStReport(
			"r2-f4-dotted-float-tails",
			alAnd(
				(alHead(xaoParseProgram("(def f () (quote a . 1.5))")) == nil),
				func() any {
					return alAnd(
						(alHead(xaoParseProgram("(def f () `(a (unquote b . 1.5)))")) == nil),
						func() any {
							return alAnd(
								(alHead(xaoParseProgram("(def f () `(a (unquote-splicing b . 1.5)))")) == nil),
								func() any {
									return alAnd(
										(alHead(xaoParseProgram("(def f () (quasiquote a . 1.5))")) == nil),
										func() any {
											return alAnd(
												(alHead(xaoParseProgram("(defmacro m (a . 1.5) a) (def main () 1)")) == nil),
												func() any {
													return alAnd(
														(alHead(xaoParseProgram("(defmacro m (a) a . 1.5) (def main () 1)")) == nil),
														func() any {
															return alAnd(
																alHead(xaoParseProgram("(def f () (quote (a . 1.5)))")),
																func() any {
																	return alHead(xaoParseProgram("(defmacro m (a . rest) a) (def main () 1)"))
																},
															)
														},
													)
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
			"dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse",
		),
		xaoStKeptGuarded(
			"r2-f5-ext-vector-macro-generator",
			"(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r2-f5-local-vector-macro-generator",
			"(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))",
			tmpDir,
			laws,
		),
		xaoStReport(
			"r2-f6-single-cap-slot",
			alAnd(
				(alHead(xaoParseProgram("(def !foo (x) x) (def f () !io (!foo (->>)) 42)")) == nil),
				func() any {
					return alAnd(
						(alHead(xaoParseProgram("(def f () -> i64 !io (->>) 42)")) == nil),
						func() any {
							return alAnd(
								alHead(xaoParseProgram("(def !foo (x) x) (def f () !io (!foo 1) 42)")),
								func() any {
									return alAnd(
										alHead(xaoParseProgram("(def f () (!io) (->> 1 (+ 2)))")),
										func() any {
											return alHead(xaoParseProgram("(def f () -> (i64 (->> result (+ 1))) 1)"))
										},
									)
								},
							)
						},
					)
				},
			),
			"->> checks skip at most one -> ret and one capability slot, like the compiler's def header split",
		),
		xaoStReport(
			"r2-f7-unreadable-inputs",
			f7Ok,
			func() any { if alTruthy(rdOk) { return "running as a user who can read mode-000 files; clean-error path not exercised" }; return "unreadable --file and --laws inputs give a clean cannot-read error" }(),
		),
		xaoStReport(
			"r2-f8-parallel-lockstep-restore",
			parOk,
			"10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6",
		),
		xaoStReport(
			"r2-f8-restore-mismatch-fails-closed",
			mmOk,
			"lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms",
		),
	)
}

// Self-test review round 3: the declared-return root exception (cancel-demo in plain and Lean-cert mode, no exception
// without a plain matching return type or below the root), trivial dropped if branches, and the run_verify live module.
// !caps: (!io !fs !exec !try)
func xaoStTestR3Root(laws any, tmpDir any, certs any) any {
	cdSrc := "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))"
	cdExp := []any{
		[]any{
			alSym("def"),
			alSym("cancel-demo"),
			[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("x"),
		},
	}
	cdP := xaoParseProgram(cdSrc)
	cdLeanOk := alAnd(
		alHead(cdP),
		func() any {
			return func() any {
				of, sv, cr := xaoOptimizeProgramGuarded(alTail(cdP), laws, 4, 250, true, tmpDir)
				return alAnd(
					alEqual(of, cdExp),
					func() any {
						return alAnd(
							(alAt(sv, 1) == 1),
							func() any {
								return alAnd(
									(alAt(sv, 2) == 1),
									func() any {
										return xaoStrContainsP(xaoEmitLeanProofText(cr, laws), "theorem opt_cancel_demo_sound")
									},
								)
							},
						)
					},
				)
			}()
		},
	)
	ocLean := xaoStR3LiveCert(laws, tmpDir)
	ocThmOk := alAnd(
		xaoStrContainsP(ocLean, "theorem opt_cert_laws_certified"),
		func() any {
			return alAnd(
				xaoStrContainsP(ocLean, "theorem opt_cert_steps_certified"),
				func() any {
					return alAnd(
						xaoStrContainsP(ocLean, "theorem opt_factor_demo_sound"),
						func() any {
							return alAnd(
								xaoStrContainsP(ocLean, "theorem opt_cancel_demo_sound"),
								func() any {
									return alAnd(
										xaoStrContainsP(ocLean, "theorem opt_strength_demo_sound"),
										func() any {
											return alAnd(
												xaoStrContainsP(ocLean, "theorem opt_dead_branch_demo_sound"),
												func() any {
													return alAnd(
														xaoStrContainsP(ocLean, "theorem opt_let_demo_sound"),
														func() any {
															return alAnd(
																xaoStrContainsP(ocLean, "theorem opt_strict_let_demo_sound"),
																func() any {
																	return xaoStrContainsP(ocLean, "(by exact isFixRes_evalFxShl _ _)")
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	iv := alPut(alPut(map[any]any{}, alSym("x"), alSym("fix")), alSym("y"), alSym("fix"))
	lm := xaoBuildLawMap(laws)
	st1 := []any{
		[]any{
			[]any{alSym("-"), []any{alSym("+"), alSym("x"), alSym("y")}, alSym("y")},
			alSym("x"),
			alSym("sub-add-cancel"),
			alSym("fwd"),
		},
	}
	st2 := []any{
		[]any{
			[]any{alSym("list"), []any{alSym("+"), alSym("x"), 0}},
			[]any{alSym("list"), alSym("x")},
			alSym("add-zero-r"),
			alSym("fwd"),
		},
	}
	vkOk := alAnd(
		xaoVerifyChainLoopK(
			[]any{alSym("-"), []any{alSym("+"), alSym("x"), alSym("y")}, alSym("y")},
			alSym("x"),
			st1,
			lm,
			nil,
			map[any]any{},
			iv,
			alSym("i64"),
		),
		func() any {
			return alAnd(
				(xaoVerifyChainLoopK(
					[]any{alSym("-"), []any{alSym("+"), alSym("x"), alSym("y")}, alSym("y")},
					alSym("x"),
					st1,
					lm,
					nil,
					map[any]any{},
					iv,
					nil,
				) == nil),
				func() any {
					return alAnd(
						(xaoVerifyChainLoopK(
							[]any{alSym("-"), []any{alSym("+"), alSym("x"), alSym("y")}, alSym("y")},
							alSym("x"),
							st1,
							lm,
							nil,
							map[any]any{},
							iv,
							alSym("str"),
						) == nil),
						func() any {
							return alAnd(
								(xaoVerifyChainLoopK(
									[]any{alSym("list"), []any{alSym("+"), alSym("x"), 0}},
									[]any{alSym("list"), alSym("x")},
									st2,
									lm,
									nil,
									map[any]any{},
									iv,
									alSym("i64"),
								) == nil),
								func() any {
									return alAnd(
										xaoVerifyChainLoopK(
											[]any{alSym("+"), 1, 2},
											3,
											[]any{[]any{[]any{alSym("+"), 1, 2}, 3, alSym("const-fold"), alSym("fwd")}},
											lm,
											nil,
											map[any]any{},
											iv,
											alSym("i64"),
										),
										func() any {
											return (xaoVerifyChainLoopK(
												[]any{alSym("+"), 1, 2},
												3,
												[]any{[]any{[]any{alSym("+"), 1, 2}, 3, alSym("const-fold"), alSym("fwd")}},
												lm,
												nil,
												map[any]any{},
												iv,
												alSym("str"),
											) == nil)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return xaoAllPass(
		xaoStCheckGuarded("r3-root-cancel-demo", cdSrc, cdExp, 1, tmpDir, laws),
		xaoStReport(
			"r3-root-cancel-demo-lean",
			cdLeanOk,
			"cancel-demo rewritten and certified (opt_cancel_demo_sound) in Lean-cert mode",
		),
		xaoStKeptGuarded(
			"r3-root-no-return-type",
			"(def cancel-demo ((x i64) (y i64)) (- (+ x y) y))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r3-root-mismatched-type",
			"(def cancel-demo ((x i64) (y i64)) -> str (- (+ x y) y))",
			tmpDir,
			laws,
		),
		xaoStKeptGuarded(
			"r3-root-excluded-defs",
			alCat("(def f1 ((x i64) (y i64)) -> i64 1 (- (+ x y) y)) (def (f2 a) ((x i64) (y i64) (z a)) -> i64 (- (+ x y) y))", " (def f3 ((x i64) (y i64)) -> i64 (ensures (> result 0)) (- (+ x y) y))", " (def f4 ((x i64) (y i64)) -> (i64 (> result 0)) (- (+ x y) y)) (def f5 ((x i64) (y i64)) -> bool (- (+ x y) y))"),
			tmpDir,
			laws,
		),
		xaoStCheckGuarded(
			"r3-root-forms",
			alCat("(def a () -> i64 (+ 1 2)) (def b ((x i64)) -> int (car (cons x 0))) (def c () -> string (and t \"s\"))", " (def e () -> symbol (car (cons (quote q) 0))) (def g ((x i64)) -> fixnum (* x 1))"),
			[]any{
				[]any{alSym("def"), alSym("a"), nil, alSym("->"), alSym("i64"), 3},
				[]any{
					alSym("def"),
					alSym("b"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("int"),
					alSym("x"),
				},
				[]any{alSym("def"), alSym("c"), nil, alSym("->"), alSym("string"), "s"},
				[]any{
					alSym("def"),
					alSym("e"),
					nil,
					alSym("->"),
					alSym("symbol"),
					[]any{alSym("quote"), alSym("q")},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("fixnum"),
					alSym("x"),
				},
			},
			5,
			tmpDir,
			laws,
		),
		xaoStCheckText(
			"r3-root-float",
			"(def d () -> float (or nil 1.5)) (def k () -> f64 (+ 1.5 0))",
			"(def d nil -> float 1.5)\n\n(def k nil -> f64 (+ 1.5 0))\n",
			laws,
		),
		xaoStKeptGuarded(
			"r3-root-kept-cases",
			alCat("(def a () (+ 1 2)) (def b () -> str (+ 1 2)) (def c ((x i64) (y i64)) -> i64 (car (cons x (fx+ y 1))))", " (def d ((x i64)) -> i64 (if t x \"s\")) (def e ((x i64) (c bool)) -> i64 (if c (+ x 0) x))", " (def f ((x i64)) -> i64 (list (+ x 0))) (def g () -> i64 (car (cons 1 undefined-var)))"),
			tmpDir,
			laws,
		),
		xaoStReport(
			"r3-root-verifier",
			vkOk,
			"root narrowing and generic folds verify only on the whole expression with the declared class; nested narrowing never",
		),
		xaoStKeptGuarded(
			"r3-if-drop-trivial",
			"(def f () (if t 1 (fx+ undefined 1))) (def g ((x i64)) (if nil (fx+ x 1) 5))",
			tmpDir,
			laws,
		),
		xaoStReport(
			"r3-live-module-8-theorems",
			ocThmOk,
			"run_verify live module: rewritten=6 verified=6 with all 8 required theorems and a direct fx closure guard",
		),
		func() any { if (alLen(ocLean) == 0) { return xaoStReport("r3-live-module-lean-kernel", nil, "no certificate emitted") }; return xaoStDeferKernelCheck("r3-live-module-lean-kernel", ocLean, certs) }(),
	)
}

// Locate a trusted Lean 4 executable like alien-verify does (PATH hit, else an owner-verified ~/.local or ~/.elan
// install); nil when absent.
// !caps: (!fs-ro !exec)
func xaoStProbeLean() any {
	shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd}, "")
	out := nth(1, ex)
	if ((alLen(out) > 0) && (alAt(out, 0) == 47) && alTruthy(xaoExecutableP(out))) {
		return out
	} else {
		return nil
	}
}

// bench/verify/alien_opt_rules.lean of the checkout this binary was built in, or nil.
// !caps: (!fs-ro !exec)
func xaoStRulesFile() any {
	ex := sysExec([]any{"/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""}, "")
	path := nth(1, ex)
	cand := func() any { if ((alHead(ex) == 0) && (alLen(path) > 0) && (alAt(path, 0) == 47)) { return xaoPathJoin(xaoDirname(xaoDirname(path)), "bench/verify/alien_opt_rules.lean") }; return nil }()
	if ((!(cand == nil)) && alTruthy(xaoRegularFileP(cand))) {
		return cand
	} else {
		return nil
	}
}

// Compile the trusted rule module once in private self-test scratch; never reuse a persistent .olean. The module is
// the critical path of the self-test, so Lean elaborates its independent declarations on 4 threads.
// local
// !caps: (!fs !exec)
func xaoStPrepareLean(tmpDir string) []any {
	lean := xaoStProbeLean()
	rules := xaoStRulesFile()
	if (lean == nil) {
		return []any{alSym("skip"), "lean not found"}
	} else if (rules == nil) {
		return []any{alSym("skip"), "bench/verify/alien_opt_rules.lean not found"}
	} else {
		rl := xaoPathJoin(tmpDir, "alien_opt_rules.lean")
		_w := writeFile(rl, readFile(rules))
		r := sysExec(
			[]any{lean, "-j", "4", "-R", tmpDir, "-o", xaoPathJoin(tmpDir, "alien_opt_rules.olean"), rl},
			"",
		)
		diag := alCat(nth(1, r), nth(2, r))
		if ((alHead(r) == 0) && (!(alTruthy(xaoStrContainsP(diag, "sorry"))))) {
			return []any{alSym("ok"), lean}
		} else {
			return []any{alSym("fail"), alCat("Lean rule module: ", alStr(alHead(r)), " ", diag)}
		}
	}
}

// Lean certificate of the run_verify live module (xao-st-test-r3-root) in Lean-certificate mode, or "" unless all six
// defs were rewritten and verified.
// local
// !caps: (!fs-ro !try)
func xaoStR3LiveCert(laws any, tmpDir string) string {
	ocP := xaoParseProgram(alCat("(def factor-demo ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n", "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def strength-demo ((x i64)) -> i64 (fx* x 8))\n", "(def dead-branch-demo ((c bool) (x i64) (y i64)) -> i64 (+ (if t x y) (if c y y)))\n", "(def let-demo ((x i64) (y i64)) -> i64 (let* ((a (+ x 0)) (b (fx* a 4))) (- (+ b y) y)))\n", "(def strict-let-demo (x) (let ((a (car x))) (if a 1 1)))\n"))
	if alTruthy(alHead(ocP)) {
		_of, sv, cr := xaoOptimizeProgramGuarded(alTail(ocP), laws, 4, 250, true, tmpDir)
		if ((alAt(sv, 1) == 6) && (alAt(sv, 2) == 6)) {
			return xaoEmitLeanProofText(cr, laws)
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Lean certificate of the T9B F2 router-let program (xao-st-test-t9b), or "" unless it rewrote exactly as expected.
// local
func xaoStT9bF2Cert(laws any) string {
	f2P := xaoParseProgram(alCat("(struct (Router !e) (h (fn (i64) i64 !e)))\n", "(def (f !e) ((r (Router !e)) (n i64)) -> i64 !e (fx* (let (((w (Router !e)) r)) n) 8))\n"))
	if alTruthy(alHead(f2P)) {
		of, sv, cr := xaoOptimizeProgramCertEx(alTail(f2P), laws, 4, 250, true)
		if (alEqual(of, []any{
				[]any{
					alSym("struct"),
					[]any{alSym("router"), alSym("!e")},
					[]any{alSym("h"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
				},
				[]any{
					alSym("def"),
					[]any{alSym("f"), alSym("!e")},
					[]any{[]any{alSym("r"), []any{alSym("router"), alSym("!e")}}, []any{alSym("n"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("!e"),
					[]any{
						alSym("fxshl"),
						[]any{
							alSym("let"),
							[]any{[]any{[]any{alSym("w"), []any{alSym("router"), alSym("!e")}}, alSym("r")}},
							alSym("n"),
						},
						3,
					},
				},
			}) &&
			(alAt(sv, 1) == 1) &&
			(alAt(sv, 2) == 1)) {
			return xaoEmitLeanProofText(cr, laws)
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// The (name . certificate) list the background Lean chain kernel-checks, in reporting order.
// local
// !caps: (!fs-ro !try)
func xaoStKernelCerts(laws any, tmpDir string) []any {
	return []any{
		alCons("r3-live-module-lean-kernel", xaoStR3LiveCert(laws, tmpDir)),
		alCons("opt-e2e-lean-kernel", xaoStOptE2eLeanCert(laws, tmpDir)),
		alCons("t9b-f2-lean-kernel-router-let", xaoStT9bF2Cert(laws)),
	}
}

// Certificate queued under name, or nil.
// local
func xaoStCertText(name string, certs []any) any {
	if (certs == nil) {
		return nil
	} else if alEqual(alHead(alHead(certs)), name) {
		return alTail(alHead(certs))
	} else {
		return xaoStCertText(name, alTail(certs))
	}
}

// A kernel check runs in the background Lean chain and is reported after the last test; at the test's own position
// only confirm that the certificate it built is exactly the one queued for checking.
// local
// !caps: !io
func xaoStDeferKernelCheck(name string, leanTxt string, certs []any) bool {
	if alEqual(xaoStCertText(name, certs), leanTxt) {
		return true
	} else {
		return xaoStReport(name, nil, "certificate differs from the one queued for the kernel check")
	}
}

// Kernel-check worker actor: write one certificate and check it against the compiled rules (LEAN_PATH = scratch),
// replying (cert name (rc out err)) to parent; a raised error replies rc -1.
// !caps: (!actors !fs !exec !try)
func xaoStCertWorker(parent any, name string, lean string, tmpDir string, txt string) any {
	cp := xaoPathJoin(tmpDir, alCat(name, ".lean"))
	r := xaTry(
		func() any {
			writeFile(cp, txt)
			return sysExec(
				[]any{"/bin/sh", "-c", "LEAN_PATH=\"$1\" exec \"$2\" \"$3\"", "sh", tmpDir, lean, cp},
				"",
			)
		},
	)
	return send(
		parent,
		[]any{
			alSym("cert"),
			name,
			func() any { if alEq(alAt(r, 0), alSym("ok")) { return alAt(r, 1) }; return []any{-1, "", alCat("kernel check raised: ", alStr(alAt(r, 1)))} }(),
		},
	)
}

// Spawn and monitor one kernel-check worker per nonempty certificate; returns the pid -> name map.
// local
// !caps: (!actors !fs !exec !try)
func xaoStSpawnCertWorkers(lean string, tmpDir string, certs []any, pids any) any {
	if (certs == nil) {
		return pids
	} else {
		c := alHead(certs)
		if (alLen(alTail(c)) == 0) {
			return xaoStSpawnCertWorkers(lean, tmpDir, alTail(certs), pids)
		} else {
			pid := spawn(xaoStCertWorker, []any{self(), alHead(c), lean, tmpDir, alTail(c)})
			monitor(pid)
			return xaoStSpawnCertWorkers(lean, tmpDir, alTail(certs), alPut(pids, pid, alHead(c)))
		}
	}
}

// Collect n worker replies into a name -> (rc out err) map; a worker that dies first counts as a failed check, and
// the normal-exit notices are ignored.
// local
// !caps: (!actors)
func xaoStCollectCerts(pids any, results any, n int64) any {
	if (n <= 0) {
		return results
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("cert"))) {
			return xaoStCollectCerts(pids, alPut(results, nth(1, msg), nth(2, msg)), alWrap((n - 1)))
		} else if (pairp(msg) &&
			alEq(alHead(msg), alSym("down")) &&
			alHas(pids, nth(1, msg)) &&
			(!(alEq(nth(2, msg), alSym("normal")))) &&
			(!(alHas(results, alGet(pids, nth(1, msg)))))) {
			return xaoStCollectCerts(
				pids,
				alPut(results, alGet(pids, nth(1, msg)), []any{-1, "", "kernel check worker crashed"}),
				alWrap((n - 1)),
			)
		} else {
			return xaoStCollectCerts(pids, results, n)
		}
	}
}

// Background half of the self-test, started before the first test: compile the trusted rule module once, then
// kernel-check every queued certificate concurrently against it. Replies (lean-chain rules-result results) to parent.
// !caps: (!actors !fs !exec !try)
func xaoStLeanChain(parent any, tmpDir string, certs []any) any {
	rr := xaoStPrepareLean(tmpDir)
	res := func() any {
		if alEq(alAt(rr, 0), alSym("ok")) {
			pids := xaoStSpawnCertWorkers(alAt(rr, 1), tmpDir, certs, map[any]any{})
			return xaoStCollectCerts(pids, map[any]any{}, alLen(pids))
		} else {
			return map[any]any{}
		}
	}()
	return send(parent, []any{alSym("lean-chain"), rr, res})
}

// Start the background Lean chain under a monitor; returns its pid.
// local
// !caps: (!actors !fs !exec !try)
func xaoStStartLeanChain(tmpDir string, certs []any) any {
	pid := spawn(xaoStLeanChain, []any{self(), tmpDir, certs})
	monitor(pid)
	return pid
}

// Wait for the background Lean chain; a chain that dies first is reported as a failed rule-module build.
// local
// !caps: !actors
func xaoStAwaitLeanChain(pid any) []any {
	msg := recv()
	if (pairp(msg) && alEq(alHead(msg), alSym("lean-chain"))) {
		return []any{nth(1, msg), nth(2, msg)}
	} else if (pairp(msg) && alEq(alHead(msg), alSym("down")) && alEqual(nth(1, msg), pid)) {
		return []any{[]any{alSym("fail"), alCat("Lean chain died: ", alStr(nth(2, msg)))}, map[any]any{}}
	} else {
		return xaoStAwaitLeanChain(pid)
	}
}

// Report the kernel checks in queue order like the inline checks did: SKIP without lean or rules, the build failure
// for every check when the rule module failed, else exit 0 with no sorry for each nonempty certificate.
// local
// !caps: !io
func xaoStReportKernelCerts(certs []any, rr []any, results any, acc bool) bool {
	if (certs == nil) {
		return acc
	} else {
		name := alHead(alHead(certs))
		txt := alTail(alHead(certs))
		status := alAt(rr, 0)
		detail := alAt(rr, 1)
		ok := func() any {
			if alEq(status, alSym("skip")) {
				print(alCat("[SKIP] ", name, ": ", detail))
				return true
			} else if (!(alEq(status, alSym("ok")))) {
				return xaoStReport(name, nil, detail)
			} else if (alLen(txt) == 0) {
				return xaoStReport(name, nil, "no certificate emitted")
			} else {
				r := alMapGetOr(results, name, []any{-1, "", "missing kernel check result"})
				diag := alCat(nth(1, r), nth(2, r))
				pass := ((alHead(r) == 0) && (!(alTruthy(xaoStrContainsP(diag, "sorry")))))
				return xaoStReport(
					name,
					pass,
					func() any { if alTruthy(pass) { return "Lean-mode certificate kernel-checked (exit 0, no sorry)" }; return alCat("lean exit ", alStr(alHead(r)), " ", func() any { if (alLen(diag) < 300) { return diag }; return alSub(diag, 0, 300) }()) }(),
				)
			}
		}()
		return xaoStReportKernelCerts(alTail(certs), rr, results, alAnd(acc, func() any { return ok }))
	}
}

// Join the background Lean chain after the last test and report its kernel checks.
// local
// !caps: (!io !actors)
func xaoStFinishLeanChain(pid any, certs []any) bool {
	r := xaoStAwaitLeanChain(pid)
	return xaoStReportKernelCerts(certs, alAt(r, 0), alAt(r, 1), true)
}

// Source of the Lean-certificate-mode e2e parity program (xao-st-test-opt-e2e-lean): four certified rewrites and
// three type-narrowing cases that must get no theorem.
// local
func xaoStOptE2eLeanSrc() string {
	return alCat("(def fold ((x i64)) -> i64 (fx+ (fx* x 8) (fx+ 2 3)))\n", "(def dead ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n", "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def fold3 () -> i64 (+ 1 2))\n", "(def n1 ((c bool)) (if c (+ (if t t 0) 1) 7))\n", "(def n2 (c) (if c (string-length (car (cons 5 0))) 7))\n", "(def n3 (c (y i64)) (if c (string-length (+ y 0)) 7))\n", "(def main () (list (fold 5) (dead 1 2) (cancel-demo 3 4) (fold3) (n1 nil) (n2 nil) (n3 nil 2)))\n")
}

// Lean certificate of the e2e parity program in Lean-certificate mode ("" when it does not parse).
// local
// !caps: (!fs-ro !try)
func xaoStOptE2eLeanCert(laws any, tmpDir string) string {
	pres := xaoParseProgram(xaoStOptE2eLeanSrc())
	if (alHead(pres) == nil) {
		return ""
	} else {
		_of, _sv, cr := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, true, tmpDir)
		return xaoEmitLeanProofText(cr, laws)
	}
}

// E2E parity in Lean-certificate mode: the cert-mode output compiles and runs like the original, the type-narrowing
// cases get no theorem, and the certificate kernel-checks with lean when it is installed (in the background chain).
// !caps: (!io !fs !exec !try)
func xaoStTestOptE2eLean(laws any, tmpDir any, certs any) any {
	comp := xaoResolveCompiler()
	if (comp == nil) {
		return xaoStReport("opt-e2e-lean-parity", nil, "alien-compiler binary not found")
	} else {
		src := xaoStOptE2eLeanSrc()
		pres := xaoParseProgram(src)
		if (alHead(pres) == nil) {
			return xaoStReport("opt-e2e-lean-parity", nil, alTail(pres))
		} else {
			oforms, sv, cr := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, true, tmpDir)
			leanTxt := xaoEmitLeanProofText(cr, laws)
			sp := xaoPathJoin(tmpDir, "lean-e2e-orig.aln")
			op := xaoPathJoin(tmpDir, "lean-e2e-opt.aln")
			sb := xaoPathJoin(tmpDir, "lean-e2e-orig.elf")
			ob := xaoPathJoin(tmpDir, "lean-e2e-opt.elf")
			_w1 := writeFile(sp, src)
			_w2 := writeFile(op, xaoFormatOut(oforms))
			c1 := sysExec(
				[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", sp, "--out-elf", sb},
				"",
			)
			c2 := sysExec(
				[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob},
				"",
			)
			r1 := func() any { if (alHead(c1) == 0) { return sysExec([]any{sb, "--call", "main"}, "") }; return []any{1, ""} }()
			r2 := func() any { if (alHead(c2) == 0) { return sysExec([]any{ob, "--call", "main"}, "") }; return []any{1, ""} }()
			par := ((alHead(c1) == 0) &&
				(alHead(c2) == 0) &&
				(alHead(r1) == 0) &&
				(alHead(r2) == 0) &&
				alEqual(nth(1, r1), nth(1, r2)))
			thm := alAnd(
				xaoStrContainsP(leanTxt, "theorem opt_fold_sound"),
				func() any {
					return alAnd(
						xaoStrContainsP(leanTxt, "theorem opt_dead_sound"),
						func() any {
							return alAnd(
								xaoStrContainsP(leanTxt, "theorem opt_cancel_demo_sound"),
								func() any {
									return alAnd(
										xaoStrContainsP(leanTxt, "theorem opt_fold3_sound"),
										func() any {
											return ((!(alTruthy(xaoStrContainsP(leanTxt, "theorem opt_n1_sound")))) &&
												(!(alTruthy(xaoStrContainsP(leanTxt, "theorem opt_n2_sound")))) &&
												(!(alTruthy(xaoStrContainsP(leanTxt, "theorem opt_n3_sound")))))
										},
									)
								},
							)
						},
					)
				},
			)
			ok := alAnd(
				par,
				func() any {
					return alAnd(thm, func() any { return ((alAt(sv, 1) == 4) && (alAt(sv, 2) == 4)) })
				},
			)
			return alAnd(
				xaoStReport(
					"opt-e2e-lean-parity",
					ok,
					alCat("cert-mode rewritten=", alStr(alAt(sv, 1)), " verified=", alStr(alAt(sv, 2)), func() any { if alTruthy(par) { return " parity=EXACT" }; return " parity=MISMATCH" }(), func() any { if alTruthy(thm) { return "" }; return " theorems=WRONG" }()),
				),
				func() any {
					return xaoStDeferKernelCheck("opt-e2e-lean-kernel", leanTxt, certs)
				},
			)
		}
	}
}

// Compile both sides independently and wait for both exit codes before running either binary.
// local
// !caps: !exec
func xaoStCompileParity(comp string, sp string, op string, sb string, ob string) int64 {
	return alHead(sysExec(
		[]any{
			"/bin/sh",
			"-c",
			alCat("\"$1\" --call xa-compile-air-m4b-elf-packed --aln-file-arg \"$2\" --out-elf \"$4\" & orig=$!; ", "\"$1\" --call xa-compile-air-m4b-elf-packed --aln-file-arg \"$3\" --out-elf \"$5\"; opt_rc=$?; ", "wait \"$orig\" || exit 101; [ \"$opt_rc\" = 0 ] || exit 102"),
			"sh",
			comp,
			sp,
			op,
			sb,
			ob,
		},
		"",
	))
}

// E2E parity for one program: compile both versions, then require identical run exit codes and output.
// !caps: (!io !fs !exec !try)
func xaoStE2ePair(comp any, tmpDir any, tag any, src any, laws any) any {
	pres := xaoParseProgram(src)
	if (alHead(pres) == nil) {
		return alCons(nil, alCat(tag, ": ", alTail(pres)))
	} else {
		oforms, sv, _cr := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, nil, tmpDir)
		sp := xaoPathJoin(tmpDir, alCat(tag, "-orig.aln"))
		op := xaoPathJoin(tmpDir, alCat(tag, "-opt.aln"))
		sb := xaoPathJoin(tmpDir, alCat(tag, "-orig.elf"))
		ob := xaoPathJoin(tmpDir, alCat(tag, "-opt.elf"))
		_w1 := writeFile(sp, src)
		_w2 := writeFile(op, xaoFormatOut(oforms))
		rc := xaoStCompileParity(comp, sp, op, sb, ob)
		if (rc == 101) {
			return alCons(nil, alCat(tag, ": original failed to compile"))
		} else if (!(rc == 0)) {
			return alCons(nil, alCat(tag, ": optimized output or compile driver failed (exit ", alStr(rc), ")"))
		} else {
			r1 := sysExec([]any{sb, "--call", "main"}, "")
			r2 := sysExec([]any{ob, "--call", "main"}, "")
			if ((alHead(r1) == alHead(r2)) && alEqual(nth(1, r1), nth(1, r2))) {
				return alCons(true, alCat(tag, " rewritten=", alStr(alAt(sv, 1))))
			} else {
				return alCons(nil, alCat(tag, ": run mismatch ", alStr(alHead(r1)), "/", alStr(alHead(r2)), " ", formatSexp(nth(1, r1)), " vs ", formatSexp(nth(1, r2))))
			}
		}
	}
}

// Run every e2e parity program, stopping at the first mismatch; returns (ok . detail).
// !caps: (!io !fs !exec !try)
func xaoStE2ePairs(comp any, tmpDir any, items any, laws any) any {
	if (items == nil) {
		return alCons(true, "")
	} else {
		r := xaoStE2ePair(comp, tmpDir, alHead(alHead(items)), alTail(alHead(items)), laws)
		if alTruthy(alHead(r)) {
			return xaoStE2ePairs(comp, tmpDir, alTail(items), laws)
		} else {
			return r
		}
	}
}

// E2E parity for the OPT-1..9 and review-round reproducers: original and optimized programs behave identically when
// compiled.
// !caps: (!io !fs !exec !try)
func xaoStTestOptE2e(laws any, tmpDir any) any {
	comp := xaoResolveCompiler()
	if (comp == nil) {
		return xaoStReport("opt-e2e-parity", nil, "alien-compiler binary not found")
	} else {
		mainSrc := alCat("(defmacro mym (x) (list (quote quote) x))\n", "(defmacro idm (x) x)\n", "(defmacro mylist (a . rest) `(list ,a ,@rest))\n", "(defmacro quote-it (x) (list (quote quote) x))\n", "(def requires (s) !io (print s) nil)\n", "(def o1a (and) ((if t and and) 10 20))\n", "(def o1b (if) ((if t if if) 10 20))\n", "(def o1c (progn) ((if t progn progn) 10 20))\n", "(def o1d (or) ((if t or or) 10 20))\n", "(def o1e (values) ((if t values values) 10 20))\n", "(def o1f (let) ((if t let let) 10 20))\n", "(def o1g (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))\n", "(def o1i (if) ((car (cons if 0)) 10 20))\n", "(def o1h (c g h) ((if c (car (cons g 0)) h) 10 20))\n", "(def o2a () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)\n", "(def o2b (->) (if t -> ->))\n", "(def o3a (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))\n", "(def o3b (:when) !actors (progn (send (self) 1) (recv-match (_ (if t :when :when) nil 42) (_ 99))))\n", "(def o6a (k) (case k (quote (mym (fx+ 1 2))) (else 0)))\n", "(module A (export f) (def f (x) (idm (+ x 1))))\n", "(def __xao-kept (n) (+ n 100))\n", "(module B (export f) (def f (x) (__xao-kept 0)))\n", "(import B :as b)\n", "(def o8a (x) `(,x . 1))\n", "(def main () (!io !actors)\n", "  (list (o1a (lambda (a b) (+ a b))) (o1b (lambda (a b) (+ a b 30))) (o1c (lambda (a b) (+ a b)))\n", "        (o1d (lambda (a b) (+ a b))) (o1e (lambda (a b) (+ a b))) (o1f (lambda (a b) (+ a b)))\n", "        (o1g nil) (o1h t (lambda (a b) (- a b)) nil) (o1i (lambda (a b) (+ a b 30)))\n", "        (o2a) (o2b 5) (o3a 0) (o3b 0)\n", "        (o6a (quote quote)) (b/f 5) (o8a 42) (mylist 1 2 3) (quote-it (->>))))\n")
		items := []any{
			alCons("o-main", mainSrc),
			alCons("o-cap", "(def !io () (/ 1 0))\n(def f () (if t (!io) (!io)) 42)\n(def main () (f))\n"),
			alCons("o-arrow", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)\n(def main () (f (lambda (x) x) 5))\n"),
			alCons("o-arrow2", "(def f (-> i64 x) (if t -> ->) i64 x)\n(def main () (f 1 2 \"s\"))\n"),
			alCons("o-strict", "(defmacro gen-fx () (quote (def fx* (a b) 999)))\n(gen-fx)\n(def f ((x i64)) -> i64 (fx* x 8))\n(def main () (f 42))\n"),
			alCons("o-type", "(def type ((x i64)) -> i64 (fx* x 8))\n(def main () (type 42))\n"),
			alCons("o-modens", alCat("(def ensures (x) (+ x 1000))\n(module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x))))\n", "(import M :as m)\n(def main () (m/f 5))\n")),
			alCons("o-lambda", alCat("(def apply2 ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n", "(def k (c) (let ((g (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n", "(def m (c) (let ((g (car (cons (lambda (x y) x) 0)))) (g 1 2)))\n", "(def h (c) (apply2 (if c (lambda (x y) x) (lambda (x y) x))))\n", "(def e (c) (let (((g (fn (i64 i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n", "(def q (c) (funcall (car (cons (lambda (x y) x) 0)) 1 2))\n", "(def p (c) !try (xa-try (if c (lambda () 1) (lambda () 1))))\n", "(def main () !try (list (k nil) (m nil) (h nil) (e nil) (q nil) (p nil)))\n")),
			alCons("o-dotted", alCat("(defmacro car-of-pair (p) (list (quote quote) (car p)))\n", "(def f (t) (->> 1 t))\n", "(def g (x) (match x ((quote (1 . 2)) 42) (_ 0)))\n", "(def main () (list (car-of-pair (1 . 2)) (case (quote (1 . 2)) (((1 . 2)) 42) (else 0)) (f (lambda (x) (+ x 10))) (g (cons 1 2))))\n")),
			alCons("r2-vec", alCat("(data myadt (mk (x i64)))\n(struct box (x str))\n(def take-vec ((v (vec any))) -> i64 (len v))\n", "(def f1 () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))\n", "(def f2 () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))\n", "(def f3 () (take-vec (vec (fx+ 4416359 1) 1)))\n", "(def main () (list (f1) (f2) (f3)))\n")),
			alCons("r2-narrow-a", "(def f ((c bool)) (if c (+ (if t t 0) 1) 7))\n(def main () (f nil))\n"),
			alCons("r2-narrow-b", "(def f ((c bool)) (if c (let ((tmp (if t t 0))) (let (((x i64) tmp)) (+ x 1))) 7))\n(def main () (f nil))\n"),
			alCons("r2-narrow-c", alCat("(def two ((x i64) (y i64)) -> i64 x)\n(def apply1 ((g (fn (i64) i64))) -> i64 (g 1))\n", "(def f (c) (if c (apply1 (if t two nil)) 7))\n(def main () (f nil))\n")),
			alCons("r2-narrow-d", "(def apply1 ((x i64)) -> i64 (+ x 1))\n(def f (c) (if c (apply1 (car (cons \"bad\" 0))) 7))\n(def main () (f nil))\n"),
			alCons("r2-narrow-e", "(def g ((x i64)) -> i64 x)\n(def f (c (x i64)) (if c ((if t (+ x 1) g) 1) 7))\n(def main () (f nil 5))\n"),
			alCons("r2-narrow-arith", "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (- 0 5))) 7))\n(def main () (f nil 2))\n"),
			alCons("r3-root", alCat("(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def fold3 () -> i64 (+ 1 2))\n(def cc ((x i64)) -> int (car (cons x 0)))\n", "(def ss () -> string (or nil \"s\"))\n(def apply-o ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n", "(def no-ret ((y i64)) (+ y 0))\n", "(def main () (list (cancel-demo 5 7) (fold3) (cc 9) (ss) (apply-o cancel-demo) (no-ret 4)))\n")),
			alCons("r3-root-untyped", alCat("(def h ((x i64) (y i64)) -> i64 (- (+ x y) y))\n", "(def mism ((x i64) (y i64)) -> str (- (+ x y) y))\n", "(def f (c) (if c (string-length (no-ret 1)) (h 2 3)))\n(def no-ret ((y i64)) (+ y 0))\n", "(def main () (list (f nil) (h 4 5)))\n")),
			alCons("r2-vecscan", alCat("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x))))\n", "(gen-mac)\n(def f () `#(,(mym (->>))))\n(def main () (f))\n")),
		}
		r := xaoStE2ePairs(comp, tmpDir, items, laws)
		return xaoStReport(
			"opt-e2e-parity",
			alHead(r),
			func() any { if alTruthy(alHead(r)) { return "OPT-1..9 and review-round reproducers: identical exit codes and output after optimization" }; return alTail(r) }(),
		)
	}
}

// Self-test W8 optimizer regressions: lambda arrow hijack guard, Lean unusedVariables option, unbound if-same
// condition, and struct/ADT type names that shadow a builtin without naming any runtime value.
// !caps: (!io !fs !try)
func xaoStTestW8Fixes(laws any, tmpDir any) any {
	lamSrc1 := "(def f ((-> i64) (str i64)) (funcall (lambda () (if t -> ->) str 42)))"
	lamSrc2 := "(def f ((-> i64) (i64 i64)) (!io !dyn) (let ((list (lambda (v) (print v) (cons v nil)))) (funcall (lambda () (if t -> ->) (list i64) (list 1)))))"
	lamSrc3 := "(def f ((-> i64) (str i64) (n i64)) (funcall (lambda () (if t -> ->) str (fx+ n 0))))"
	lamExp3 := []any{
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{
				[]any{alSym("->"), alSym("i64")},
				[]any{alSym("str"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			[]any{
				alSym("funcall"),
				[]any{
					alSym("lambda"),
					nil,
					[]any{alSym("if"), true, alSym("->"), alSym("->")},
					alSym("str"),
					alSym("n"),
				},
			},
		},
	}
	r1 := alAnd(
		xaoStKeptGuarded("w8-opt1-lambda-arrow-hijack", lamSrc1, tmpDir, laws),
		func() any {
			return alAnd(
				xaoStKeptGuarded("w8-opt1-lambda-arrow-drop-call", lamSrc2, tmpDir, laws),
				func() any {
					return xaoStCheckProg("w8-opt1-lambda-arrow-tail-opt", lamSrc3, lamExp3, laws)
				},
			)
		},
	)
	unusedSrc := "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))\n(def f ((x (? i64)) (n i64)) -> i64 (fx+ n 0))\n"
	unusedP := xaoParseProgram(unusedSrc)
	unusedLean := func() any {
		if alTruthy(alHead(unusedP)) {
			_of, sv, cr := xaoOptimizeProgramGuarded(alTail(unusedP), laws, 4, 250, true, tmpDir)
			if ((alAt(sv, 1) == 2) && (alAt(sv, 2) == 2)) {
				return xaoEmitLeanProofText(cr, laws)
			} else {
				return ""
			}
		} else {
			return ""
		}
	}()
	r2 := xaoStReport(
		"w8-opt2-lean-unused-vars-option",
		alAnd(
			xaoStrContainsP(unusedLean, "set_option linter.unusedVariables false"),
			func() any {
				return alAnd(
					xaoStrContainsP(unusedLean, "theorem opt_eff_f_sound"),
					func() any {
						return xaoStrContainsP(unusedLean, "theorem opt_f_sound")
					},
				)
			},
		),
		"Lean cert emits set_option linter.unusedVariables false for unused params",
	)
	undefSrc1 := "(def f () -> i64 (if undefined-var 42 42))"
	undefSrc2 := "(def f () -> i64 (if (numberp undefined-var) 42 42))"
	boundSrc := "(def f ((c bool)) -> i64 (if c 42 42))"
	boundExp := []any{
		[]any{
			alSym("def"),
			alSym("f"),
			[]any{[]any{alSym("c"), alSym("bool")}},
			alSym("->"),
			alSym("i64"),
			42,
		},
	}
	r3 := alAnd(
		xaoStKeptGuarded("w8-opt3-if-same-undef-var", undefSrc1, tmpDir, laws),
		func() any {
			return alAnd(
				xaoStKeptGuarded("w8-opt3-if-same-undef-in-pred", undefSrc2, tmpDir, laws),
				func() any {
					return xaoStCheckProg("w8-opt3-if-same-bound-var", boundSrc, boundExp, laws)
				},
			)
		},
	)
	tySrc1 := "(struct Pt (x i64))\n(def f () -> i64 (if Pt 1 1))"
	tySrc2 := "(data Opt (None) (Some (v i64)))\n(def f () -> i64 (if (numberp Opt) 1 1))"
	tySrc3 := "(module Q (struct Pt (x i64)))\n(def f () -> i64 (if q/Pt 1 1))"
	tySrc4 := "(module M (export Pt) (struct Pt (x i64)) (def h (x) x))\n(import M)\n(def f () -> i64 (if Pt 1 1))"
	tySrc5 := "(module M (struct Pt (x i64)) (def h (x) x))\n(import M :only (Pt))\n(def f () -> i64 (if Pt 1 1))"
	bndSrc1 := "(struct Pt (x i64))\n(def f (Pt) -> i64 (if Pt 1 1))"
	bndExp1 := []any{
		[]any{alSym("struct"), alSym("pt"), []any{alSym("x"), alSym("i64")}},
		[]any{alSym("def"), alSym("f"), []any{alSym("pt")}, alSym("->"), alSym("i64"), 1},
	}
	bndSrc2 := "(data Opt (None) (Some (v i64)))\n(def f () -> i64 (if None 1 1))"
	bndExp2 := []any{
		[]any{
			alSym("data"),
			alSym("opt"),
			[]any{alSym("none")},
			[]any{alSym("some"), []any{alSym("v"), alSym("i64")}},
		},
		[]any{alSym("def"), alSym("f"), nil, alSym("->"), alSym("i64"), 1},
	}
	bndSrc3 := "(module M (export h) (def h () 1))\n(import M)\n(def f () -> i64 (if h 1 1))"
	bndExp3 := []any{
		[]any{
			alSym("module"),
			alSym("m"),
			[]any{alSym("export"), alSym("h")},
			[]any{alSym("def"), alSym("h"), nil, 1},
		},
		[]any{alSym("import"), alSym("m")},
		[]any{alSym("def"), alSym("f"), nil, alSym("->"), alSym("i64"), 1},
	}
	r4 := alAnd(
		xaoStKeptGuarded("w8-opt4-if-same-struct-type-name", tySrc1, tmpDir, laws),
		func() any {
			return alAnd(
				xaoStKeptGuarded("w8-opt4-if-same-data-type-name-in-pred", tySrc2, tmpDir, laws),
				func() any {
					return alAnd(
						xaoStKeptGuarded("w8-opt4-mod-qualified-type-name", tySrc3, tmpDir, laws),
						func() any {
							return alAnd(
								xaoStKeptGuarded("w8-opt4-exported-type-name", tySrc4, tmpDir, laws),
								func() any {
									return alAnd(
										xaoStKeptGuarded("w8-opt4-only-imported-type-name", tySrc5, tmpDir, laws),
										func() any {
											return alAnd(
												xaoStCheckProg("w8-opt4-struct-param-bound", bndSrc1, bndExp1, laws),
												func() any {
													return alAnd(
														xaoStCheckProg("w8-opt4-data-variant-bound", bndSrc2, bndExp2, laws),
														func() any {
															return xaoStCheckGuarded("w8-opt4-exported-defun-bound", bndSrc3, bndExp3, 1, tmpDir, laws)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return alAnd(
		r1,
		func() any {
			return alAnd(r2, func() any { return alAnd(r3, func() any { return r4 }) })
		},
	)
}

// Self-test Wave-T9A support: (pid M), (or T1 T2 ...) unions, &rest (xs (list T)), return-type vs refinement split, purity, i64 law guards, and round-trip preservation.
// !caps: (!io !fs !try)
func xaoStTestT9a(laws any, tmpDir any) any {
	tpA := alPut(map[any]any{}, "a", true)
	epE := alPut(map[any]any{}, "!e", true)
	tTypesOk := alAnd(
		xaoBuiltinTypeCtorP("pid"),
		func() any {
			return alAnd(
				xaoBuiltinTypeCtorP("or"),
				func() any {
					return alAnd(
						xaoTypeExprPWith(alSym("pid"), nil, nil),
						func() any {
							return alAnd(
								xaoTypeExprPWith([]any{alSym("pid"), alSym("i64")}, nil, nil),
								func() any {
									return alAnd(
										xaoTypeExprPWith([]any{alSym("pid"), []any{alSym("or"), alSym("i64"), alSym("str")}}, nil, nil),
										func() any {
											return alAnd(
												xaoTypeExprPWith([]any{alSym("pid"), alSym("a")}, tpA, nil),
												func() any {
													return alAnd(
														xaoTypeExprPWith([]any{alSym("or"), alSym("i64"), alSym("str")}, nil, nil),
														func() any {
															return alAnd(
																xaoTypeExprPWith([]any{alSym("or"), alSym("i64"), alSym("str"), alSym("bool")}, nil, nil),
																func() any {
																	return alAnd(
																		xaoTypeExprPWith(
																			[]any{alSym("or"), []any{alSym("or"), alSym("i64"), alSym("str")}, alSym("bool")},
																			nil,
																			nil,
																		),
																		func() any {
																			return alAnd(
																				xaoTypeExprPWith([]any{alSym("or"), alSym("i64"), nil}, nil, nil),
																				func() any {
																					return alAnd(
																						xaoTypeExprPWith([]any{alSym("or"), nil, alSym("i64")}, nil, nil),
																						func() any {
																							return alAnd(
																								xaoTypeExprPWith(
																									[]any{alSym("or"), []any{alSym("or"), alSym("i64"), nil}, alSym("str")},
																									nil,
																									nil,
																								),
																								func() any {
																									return alAnd(
																										xaoTypeExprPWith([]any{alSym("or"), []any{alSym("pid"), alSym("i64")}, alSym("str")}, nil, nil),
																										func() any {
																											return alAnd(
																												xaoTypeExprPWithEff(
																													[]any{
																														alSym("or"),
																														[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
																														alSym("str"),
																													},
																													nil,
																													epE,
																													nil,
																												),
																												func() any {
																													return alAnd(
																														xaoTypeExprPWithEff(
																															[]any{alSym("pid"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
																															nil,
																															epE,
																															nil,
																														),
																														func() any {
																															return ((xaoTypeExprPWith(alSym("or"), nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("or")}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("or"), alSym("i64")}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("or"), nil, nil}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("or"), nil, []any{alSym("or"), nil, nil}}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("or"), alSym("!vec"), alSym("i64")}, nil, true) == nil) &&
																																(xaoTypeExprPWith(
																																	[]any{alSym("or"), alSym("i64"), []any{alSym("!vec"), alSym("i64")}},
																																	nil,
																																	true,
																																) == nil) &&
																																(xaoTypeExprPWith(
																																	[]any{alSym("or"), alSym("i64"), []any{alSym("or"), alSym("str"), alSym("!map")}},
																																	nil,
																																	true,
																																) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("or"), []any{alSym("list"), nil}, alSym("i64")}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("pid")}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("pid"), alSym("i64"), alSym("str")}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("pid"), nil}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("pid"), alSym("!vec")}, nil, true) == nil) &&
																																(xaoTypeExprPWith([]any{alSym("pid"), []any{alSym("!vec"), alSym("i64")}}, nil, true) == nil) &&
																																(xaoTypeExprPWith(
																																	[]any{alSym("pid"), []any{alSym("or"), alSym("!vec"), alSym("i64")}},
																																	nil,
																																	true,
																																) == nil) &&
																																(xaoTypeExprPWithEff(
																																	[]any{
																																		alSym("or"),
																																		[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
																																		alSym("str"),
																																	},
																																	nil,
																																	nil,
																																	true,
																																) == nil) &&
																																(xaoTypeExprPWithEff(
																																	[]any{alSym("pid"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
																																	nil,
																																	nil,
																																	true,
																																) == nil))
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r1 := xaoStReport(
		"t9a-type-validation",
		tTypesOk,
		"(pid M) and (or T1 T2 ...) validation, nested or, (or T nil), and !unique/arity rejections",
	)
	retOk := (alEqual(xaoSplitRetRefinementWith([]any{alSym("or"), alSym("i64"), alSym("str")}, nil), alCons([]any{alSym("or"), alSym("i64"), alSym("str")}, nil)) &&
		alEqual(xaoSplitRetRefinementWith([]any{alSym("or"), alSym("i64"), alSym("str"), alSym("bool")}, nil), alCons([]any{alSym("or"), alSym("i64"), alSym("str"), alSym("bool")}, nil)) &&
		alEqual(xaoSplitRetRefinementWith([]any{alSym("or"), alSym("i64"), nil}, nil), alCons([]any{alSym("or"), alSym("i64"), nil}, nil)) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{
				[]any{alSym("or"), alSym("i64"), alSym("str")},
				[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
			},
			nil,
		), alCons([]any{alSym("or"), alSym("i64"), alSym("str")}, []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
		alEqual(xaoSplitRetRefinementWith([]any{alSym("pid"), alSym("i64")}, nil), alCons([]any{alSym("pid"), alSym("i64")}, nil)) &&
		alEqual(xaoSplitRetRefinementWith([]any{alSym("pid"), []any{alSym("list"), alSym("i64")}}, nil), alCons([]any{alSym("pid"), []any{alSym("list"), alSym("i64")}}, nil)) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{alSym("pid"), []any{alSym("or"), alSym("i64"), alSym("str")}},
			nil,
		), alCons([]any{alSym("pid"), []any{alSym("or"), alSym("i64"), alSym("str")}}, nil)) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{alSym("list"), []any{alSym("or"), alSym("i64"), alSym("str")}},
			nil,
		), alCons([]any{alSym("list"), []any{alSym("or"), alSym("i64"), alSym("str")}}, nil)) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{alSym("option"), []any{alSym("or"), alSym("i64"), alSym("str")}},
			nil,
		), alCons([]any{alSym("option"), []any{alSym("or"), alSym("i64"), alSym("str")}}, nil)) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{
				[]any{alSym("pid"), alSym("i64")},
				[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
			},
			nil,
		), alCons([]any{alSym("pid"), alSym("i64")}, []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{alSym("pid"), []any{alSym("not"), []any{alSym("null"), alSym("result")}}},
			nil,
		), alCons(alSym("pid"), []any{alSym("not"), []any{alSym("null"), alSym("result")}})) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{
				alSym("pid"),
				[]any{
					alSym("or"),
					[]any{alSym("eq"), alSym("result"), alSym("p")},
					[]any{alSym("null"), alSym("result")},
				},
			},
			nil,
		), alCons(alSym("pid"), []any{
			alSym("or"),
			[]any{alSym("eq"), alSym("result"), alSym("p")},
			[]any{alSym("null"), alSym("result")},
		})) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{
				alSym("list"),
				[]any{alSym("or"), []any{alSym(">"), alSym("x"), 0}, []any{alSym("<"), alSym("x"), 10}},
			},
			nil,
		), alCons(alSym("list"), []any{alSym("or"), []any{alSym(">"), alSym("x"), 0}, []any{alSym("<"), alSym("x"), 10}})) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{
				alSym("i64"),
				[]any{
					alSym("or"),
					[]any{alSym(">"), alSym("result"), 0},
					[]any{alSym("="), alSym("result"), -1},
				},
			},
			nil,
		), alCons(alSym("i64"), []any{
			alSym("or"),
			[]any{alSym(">"), alSym("result"), 0},
			[]any{alSym("="), alSym("result"), -1},
		})) &&
		(xaoUserStructRetP([]any{alSym("or"), alSym("i64"), alSym("str")}) == nil) &&
		(xaoUserStructRetP([]any{alSym("pid"), alSym("i64")}) == nil) &&
		(xaoUserStructRetP(
			[]any{
				[]any{alSym("or"), alSym("i64"), alSym("str")},
				[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
			},
		) == nil) &&
		(!(alHead(xaoParseProgram("(def f ((x i64)) -> (or i64 str) (->> x (+ 1)))")) == nil)) &&
		(alHead(xaoParseProgram("(def f ((x i64)) -> ((or i64 str) (->>)) x)")) == nil))
	r2 := xaoStReport(
		"t9a-ret-union-vs-refinement",
		retOk,
		"-> (or i64 str) and -> (pid M) parsed as types, not refinements; true refinements preserved",
	)
	paramsOk := alAnd(
		func() any {
			ok, fp, rp := xaoParseParams(
			[]any{
				[]any{alSym("a"), alSym("i64")},
				alSym("&rest"),
				[]any{alSym("xs"), []any{alSym("list"), alSym("str")}},
			},
		)
			return alAnd(
				ok,
				func() any {
					return (alEqual(fp, []any{[]any{alSym("a"), alSym("i64")}}) &&
						alEqual(rp, []any{alSym("xs"), []any{alSym("list"), alSym("str")}}))
				},
			)
		}(),
		func() any {
			return alAnd(
				func() any {
					ok, fp, rp := xaoParseParams(
					[]any{
						alSym("&rest"),
						[]any{alSym("xs"), []any{alSym("list"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
					},
				)
					return alAnd(
						ok,
						func() any {
							return ((fp == nil) &&
								alEqual(rp, []any{alSym("xs"), []any{alSym("list"), []any{alSym("or"), alSym("i64"), alSym("str")}}}))
						},
					)
				}(),
				func() any {
					return alAnd(
						func() any {
							ok, fp, rp := xaoParseParams([]any{alSym("a"), alSym("&rest"), alSym("xs")})
							return alAnd(ok, func() any { return (alEqual(fp, []any{alSym("a")}) && alEqual(rp, alSym("xs"))) })
						}(),
						func() any {
							return alAnd(
								func() any {
									ok, fp, rp := xaoParseParams(
									[]any{
										[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
										alSym("&rest"),
										[]any{alSym("xs"), alSym("list")},
									},
								)
									return alAnd(
										ok,
										func() any {
											return (alEqual(fp, []any{[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}}}) &&
												alEqual(rp, []any{alSym("xs"), alSym("list")}))
										},
									)
								}(),
								func() any {
									return alAnd(
										func() any {
											ok, _fp, _rp := xaoParseParams([]any{alSym("a"), alSym("&rest")})
											return (ok == nil)
										}(),
										func() any {
											return alAnd(
												func() any {
													ok, _fp, _rp := xaoParseParams([]any{alSym("&rest"), alSym("a"), alSym("b")})
													return (ok == nil)
												}(),
												func() any {
													return alAnd(
														func() any {
															ok, _fp, _rp := xaoParseParams([]any{alSym("&rest"), alSym("&rest")})
															return (ok == nil)
														}(),
														func() any {
															return alAnd(
																func() any {
																	ok, _fp, _rp := xaoParseParams([]any{alSym("a"), alSym("&rest"), []any{alSym("xs"), alSym("i64")}})
																	return (ok == nil)
																}(),
																func() any {
																	return alAnd(
																		func() any {
																			ok, _fp, _rp := xaoParseParams([]any{alSym("a"), alSym("&rest"), []any{alSym("xs"), []any{alSym("list"), alSym("!vec")}}})
																			return (ok == nil)
																		}(),
																		func() any {
																			return alAnd(
																				func() any {
																					ok, _fp, _rp := xaoParseParams(
																					[]any{
																						alSym("a"),
																						alSym("&rest"),
																						[]any{alSym("xs"), []any{alSym("list"), alSym("i64"), alSym("str")}},
																					},
																				)
																					return (ok == nil)
																				}(),
																				func() any {
																					return alAnd(
																						xaoValidLambdaFormP(
																							[]any{
																								alSym("lambda"),
																								[]any{
																									[]any{alSym("x"), alSym("i64")},
																									alSym("&rest"),
																									[]any{alSym("xs"), []any{alSym("list"), alSym("str")}},
																								},
																								alSym("->"),
																								[]any{alSym("or"), alSym("i64"), alSym("str")},
																								alSym("x"),
																							},
																						),
																						func() any {
																							return alAnd(
																								xaoValidLambdaFormP(
																									[]any{
																										alSym("lambda"),
																										[]any{
																											[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
																											alSym("&rest"),
																											[]any{alSym("xs"), []any{alSym("list"), []any{alSym("pid"), alSym("i64")}}},
																										},
																										alSym("->"),
																										[]any{alSym("pid"), alSym("i64")},
																										alSym("p"),
																									},
																								),
																								func() any {
																									return alAnd(
																										xaoValidLambdaFormP([]any{alSym("lambda"), []any{alSym("x"), alSym("&rest"), alSym("xs")}, alSym("xs")}),
																										func() any {
																											return alAnd(
																												(xaoValidLambdaFormP([]any{alSym("lambda"), []any{alSym("x"), alSym("&rest")}, alSym("x")}) == nil),
																												func() any {
																													return alAnd(
																														(xaoValidLambdaFormP([]any{alSym("lambda"), []any{alSym("&rest"), []any{alSym("xs"), alSym("i64")}}, alSym("xs")}) == nil),
																														func() any {
																															return alAnd(
																																(xaoValidLambdaFormP(
																																	[]any{
																																		alSym("lambda"),
																																		[]any{alSym("&rest"), []any{alSym("xs"), []any{alSym("list"), alSym("!vec")}}},
																																		alSym("xs"),
																																	},
																																) == nil),
																																func() any {
																																	return alAnd(
																																		(xaoValidLambdaFormP(
																																			[]any{
																																				alSym("lambda"),
																																				[]any{[]any{alSym("x"), []any{alSym("or"), alSym("!vec"), alSym("i64")}}},
																																				alSym("x"),
																																			},
																																		) == nil),
																																		func() any {
																																			return alAnd(
																																				(xaoValidLambdaFormP([]any{alSym("lambda"), []any{[]any{alSym("p"), []any{alSym("pid"), alSym("!vec")}}}, alSym("p")}) == nil),
																																				func() any {
																																					return alAnd(
																																						(xaoValidLambdaFormP(
																																							[]any{
																																								alSym("lambda"),
																																								[]any{[]any{alSym("x"), alSym("i64")}},
																																								alSym("->"),
																																								[]any{alSym("or"), alSym("!vec"), alSym("i64")},
																																								alSym("x"),
																																							},
																																						) == nil),
																																						func() any {
																																							return alAnd(
																																								(xaoValidLambdaFormP(
																																									[]any{
																																										alSym("lambda"),
																																										[]any{[]any{alSym("x"), alSym("i64")}},
																																										alSym("->"),
																																										[]any{alSym("pid"), alSym("!vec")},
																																										alSym("x"),
																																									},
																																								) == nil),
																																								func() any {
																																									return alAnd(
																																										xaoValidLambdaFormWithP(
																																											[]any{
																																												alSym("lambda"),
																																												[]any{
																																													[]any{
																																														alSym("f"),
																																														[]any{
																																															alSym("or"),
																																															[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
																																															alSym("str"),
																																														},
																																													},
																																													alSym("&rest"),
																																													[]any{alSym("xs"), []any{alSym("list"), alSym("i64")}},
																																												},
																																												alSym("->"),
																																												alSym("i64"),
																																												1,
																																											},
																																											epE,
																																										),
																																										func() any {
																																											return (xaoValidLambdaFormP(
																																												[]any{
																																													alSym("lambda"),
																																													[]any{
																																														[]any{
																																															alSym("f"),
																																															[]any{
																																																alSym("or"),
																																																[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
																																																alSym("str"),
																																															},
																																														},
																																													},
																																													alSym("->"),
																																													alSym("i64"),
																																													1,
																																												},
																																											) == nil)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	impForms := alTail(xaoParseProgram(alCat("(def pid-pass ((p (pid i64))) -> (pid i64) p)\n", "(def rest-pure ((n i64) &rest (xs (list (or i64 str)))) -> i64 n)\n", "(def actor-send ((p (pid i64)) (m i64)) !actors (send p m))\n", "(def bad-rest ((n i64) &rest (xs i64)) n)\n")))
	impMap := xaoFindImpureDefuns(impForms)
	pureOk := alAnd(
		xaoPureExprP([]any{alSym("pidp"), alSym("p")}),
		func() any {
			return alAnd(
				xaoPureExprP([]any{alSym("list"), alSym("p"), alSym("q")}),
				func() any {
					return alAnd(
						xaoPureExprP(
							[]any{
								alSym("lambda"),
								[]any{[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}}},
								alSym("->"),
								[]any{alSym("pid"), alSym("i64")},
								alSym("p"),
							},
						),
						func() any {
							return alAnd(
								xaoPureExprP(
									[]any{
										alSym("lambda"),
										[]any{[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
										alSym("->"),
										[]any{alSym("or"), alSym("i64"), alSym("str")},
										alSym("x"),
									},
								),
								func() any {
									return alAnd(
										xaoPureExprP(
											[]any{
												alSym("lambda"),
												[]any{
													[]any{alSym("n"), alSym("i64")},
													alSym("&rest"),
													[]any{alSym("xs"), []any{alSym("list"), alSym("i64")}},
												},
												alSym("->"),
												[]any{alSym("list"), alSym("i64")},
												alSym("xs"),
											},
										),
										func() any {
											return alAnd(
												xaoPureExprP(
													[]any{
														alSym("let"),
														[]any{
															[]any{[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}}, 1},
															[]any{[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}}, alSym("q")},
														},
														[]any{alSym("list"), alSym("x"), alSym("p")},
													},
												),
												func() any {
													return alAnd(
														xaoPureExprP(
															[]any{
																alSym("bind"),
																[]any{
																	[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}},
																	[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
																},
																alSym("q"),
																[]any{alSym("list"), alSym("x"), alSym("p")},
															},
														),
														func() any {
															return ((xaoPureExprP(
																	[]any{
																		alSym("bind"),
																		[]any{[]any{alSym("x"), []any{alSym("or"), alSym("!vec"), alSym("i64")}}},
																		alSym("q"),
																		alSym("x"),
																	},
																) == nil) &&
																(xaoPureExprP(
																	[]any{
																		alSym("bind"),
																		[]any{[]any{alSym("p"), []any{alSym("pid"), alSym("!vec")}}},
																		alSym("q"),
																		alSym("p"),
																	},
																) == nil) &&
																(xaoPureExprP([]any{alSym("send"), alSym("p"), 1}) == nil) &&
																(xaoPureExprP([]any{alSym("recv")}) == nil) &&
																(xaoPureExprP([]any{alSym("recv-match"), []any{alSym("m"), alSym("m")}}) == nil) &&
																(xaoPureExprP([]any{alSym("spawn"), alSym("worker"), 0}) == nil) &&
																(xaoPureExprP([]any{alSym("self")}) == nil) &&
																(xaoPureExprP([]any{alSym("lambda"), []any{[]any{alSym("p"), []any{alSym("pid"), alSym("!vec")}}}, alSym("p")}) == nil) &&
																(xaoPureExprP([]any{alSym("lambda"), []any{alSym("x"), alSym("&rest")}, alSym("x")}) == nil) &&
																(!(alHas(impMap, alSym("pid-pass")))) &&
																(!(alHas(impMap, alSym("rest-pure")))) &&
																alHas(impMap, alSym("actor-send")) &&
																alHas(impMap, alSym("bad-rest")))
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r3 := xaoStReport(
		"t9a-params-lambda-purity",
		alAnd(paramsOk, func() any { return pureOk }),
		func() any { if (alTruthy(paramsOk) && alTruthy(pureOk)) { return "&rest params, lambda forms, pure (pid M)/union/rest values, and impure actor ops classified" }; return alCat("params=", alStr(paramsOk), " pure=", alStr(pureOk)) }(),
	)
	lawSrc := alCat("(def u-union ((x (or i64 str))) (list (fx+ x 0) (fx* x 1) (fx* x 0) (fx* x 8) (fx- x x) (+ x 0)))\n", "(def u-opt ((x (or i64 nil))) (list (fx+ x 0) (fx* x 8)))\n", "(def u-pid ((p (pid i64))) (list (fx+ p 0) (fx* p 8) (fx* p 0)))\n", "(def u-pid-bare ((p pid)) (list (fx+ p 0) (fx* p 8)))\n", "(def u-let () (let (((x (or i64 str)) 5)) (list (fx+ x 0) (fx* x 8))))\n", "(def u-lam () (lambda ((x (or i64 str)) (p (pid i64))) -> (or i64 str) (list (fx+ x 0) (fx* x 8) (fx* p 8))))\n", "(def u-bind ((q (pid i64))) (bind ((x (or i64 str)) (p (pid i64))) (values 5 q) (list (fx+ x 0) (fx* x 8) (fx* p 8))))\n", "(def u-setq ((x (or i64 str))) (progn (setq x 5) (fx* x 8)))\n", "(def ok-i64 ((x i64) (u (or i64 str)) (p (pid i64))) -> (or i64 str) (if (null u) (fx+ x 0) (fx* x 8)))\n", "(def ok-rest ((n i64) &rest (xs (list i64))) -> i64 (if (null xs) (fx+ n 0) (fx* n 8)))\n", "(def keep-rest-var ((n i64) &rest (xs (list i64))) (fx* xs 8))\n", "(def bad-def-union ((x (or !vec i64)) (n i64)) -> i64 (fx+ n 0))\n", "(def bad-def-pid ((p (pid !vec)) (n i64)) -> i64 (fx+ n 0))\n", "(def bad-def-rest ((n i64) &rest (xs i64)) -> i64 (fx+ n 0))\n")
	lawExp := []any{
		[]any{
			alSym("def"),
			alSym("u-union"),
			[]any{[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
			[]any{
				alSym("list"),
				[]any{alSym("fx+"), alSym("x"), 0},
				[]any{alSym("fx*"), alSym("x"), 1},
				[]any{alSym("fx*"), alSym("x"), 0},
				[]any{alSym("fx*"), alSym("x"), 8},
				[]any{alSym("fx-"), alSym("x"), alSym("x")},
				[]any{alSym("+"), alSym("x"), 0},
			},
		},
		[]any{
			alSym("def"),
			alSym("u-opt"),
			[]any{[]any{alSym("x"), []any{alSym("or"), alSym("i64"), nil}}},
			[]any{alSym("list"), []any{alSym("fx+"), alSym("x"), 0}, []any{alSym("fx*"), alSym("x"), 8}},
		},
		[]any{
			alSym("def"),
			alSym("u-pid"),
			[]any{[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}}},
			[]any{
				alSym("list"),
				[]any{alSym("fx+"), alSym("p"), 0},
				[]any{alSym("fx*"), alSym("p"), 8},
				[]any{alSym("fx*"), alSym("p"), 0},
			},
		},
		[]any{
			alSym("def"),
			alSym("u-pid-bare"),
			[]any{[]any{alSym("p"), alSym("pid")}},
			[]any{alSym("list"), []any{alSym("fx+"), alSym("p"), 0}, []any{alSym("fx*"), alSym("p"), 8}},
		},
		[]any{
			alSym("def"),
			alSym("u-let"),
			nil,
			[]any{
				alSym("let"),
				[]any{[]any{[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}}, 5}},
				[]any{alSym("list"), []any{alSym("fx+"), alSym("x"), 0}, []any{alSym("fx*"), alSym("x"), 8}},
			},
		},
		[]any{
			alSym("def"),
			alSym("u-lam"),
			nil,
			[]any{
				alSym("lambda"),
				[]any{
					[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}},
					[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
				},
				alSym("->"),
				[]any{alSym("or"), alSym("i64"), alSym("str")},
				[]any{
					alSym("list"),
					[]any{alSym("fx+"), alSym("x"), 0},
					[]any{alSym("fx*"), alSym("x"), 8},
					[]any{alSym("fx*"), alSym("p"), 8},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("u-bind"),
			[]any{[]any{alSym("q"), []any{alSym("pid"), alSym("i64")}}},
			[]any{
				alSym("bind"),
				[]any{
					[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}},
					[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
				},
				[]any{alSym("values"), 5, alSym("q")},
				[]any{
					alSym("list"),
					[]any{alSym("fx+"), alSym("x"), 0},
					[]any{alSym("fx*"), alSym("x"), 8},
					[]any{alSym("fx*"), alSym("p"), 8},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("u-setq"),
			[]any{[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
			[]any{alSym("progn"), []any{alSym("setq"), alSym("x"), 5}, []any{alSym("fx*"), alSym("x"), 8}},
		},
		[]any{
			alSym("def"),
			alSym("ok-i64"),
			[]any{
				[]any{alSym("x"), alSym("i64")},
				[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}},
				[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
			},
			alSym("->"),
			[]any{alSym("or"), alSym("i64"), alSym("str")},
			[]any{
				alSym("if"),
				[]any{alSym("null"), alSym("u")},
				alSym("x"),
				[]any{alSym("fxshl"), alSym("x"), 3},
			},
		},
		[]any{
			alSym("def"),
			alSym("ok-rest"),
			[]any{
				[]any{alSym("n"), alSym("i64")},
				alSym("&rest"),
				[]any{alSym("xs"), []any{alSym("list"), alSym("i64")}},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("if"),
				[]any{alSym("null"), alSym("xs")},
				alSym("n"),
				[]any{alSym("fxshl"), alSym("n"), 3},
			},
		},
		[]any{
			alSym("def"),
			alSym("keep-rest-var"),
			[]any{
				[]any{alSym("n"), alSym("i64")},
				alSym("&rest"),
				[]any{alSym("xs"), []any{alSym("list"), alSym("i64")}},
			},
			[]any{alSym("fx*"), alSym("xs"), 8},
		},
		[]any{
			alSym("def"),
			alSym("bad-def-union"),
			[]any{
				[]any{alSym("x"), []any{alSym("or"), alSym("!vec"), alSym("i64")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("bad-def-pid"),
			[]any{[]any{alSym("p"), []any{alSym("pid"), alSym("!vec")}}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("bad-def-rest"),
			[]any{[]any{alSym("n"), alSym("i64")}, alSym("&rest"), []any{alSym("xs"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("fx+"), alSym("n"), 0},
		},
	}
	lawProgOk := xaoStCheckProg("t9a-law-guards-prog", lawSrc, lawExp, laws)
	lmap := xaoBuildLawMap(laws)
	ivNonint := alPut(alPut(map[any]any{}, alSym("u"), alSym("non-int")), alSym("n"), alSym("fix"))
	verOk := alAnd(
		(xaoVerifyOneStepCtx(
			[]any{alSym("fx*"), alSym("u"), 8},
			[]any{alSym("fxshl"), alSym("u"), 3},
			alSym("fxmul-8-r"),
			alSym("fwd"),
			lmap,
			nil,
			map[any]any{},
			ivNonint,
		) == nil),
		func() any {
			return alAnd(
				(xaoVerifyOneStepCtx(
					[]any{alSym("fx+"), alSym("u"), 0},
					alSym("u"),
					alSym("fxadd-zero-r"),
					alSym("fwd"),
					lmap,
					nil,
					map[any]any{},
					ivNonint,
				) == nil),
				func() any {
					return alAnd(
						xaoVerifyOneStepCtx(
							[]any{alSym("fx*"), alSym("n"), 8},
							[]any{alSym("fxshl"), alSym("n"), 3},
							alSym("fxmul-8-r"),
							alSym("fwd"),
							lmap,
							nil,
							map[any]any{},
							ivNonint,
						),
						func() any {
							return xaoVerifyOneStepCtx(
								[]any{
									alSym("lambda"),
									[]any{
										[]any{alSym("x"), alSym("i64")},
										alSym("&rest"),
										[]any{alSym("xs"), []any{alSym("list"), alSym("str")}},
									},
									alSym("->"),
									[]any{alSym("or"), alSym("i64"), alSym("str")},
									[]any{alSym("fx+"), alSym("n"), 0},
								},
								[]any{
									alSym("lambda"),
									[]any{
										[]any{alSym("x"), alSym("i64")},
										alSym("&rest"),
										[]any{alSym("xs"), []any{alSym("list"), alSym("str")}},
									},
									alSym("->"),
									[]any{alSym("or"), alSym("i64"), alSym("str")},
									alSym("n"),
								},
								alSym("fxadd-zero-r"),
								alSym("fwd"),
								lmap,
								nil,
								map[any]any{},
								ivNonint,
							)
						},
					)
				},
			)
		},
	)
	r4 := xaoStReport(
		"t9a-law-guards-and-verifier",
		alAnd(lawProgOk, func() any { return verOk }),
		"i64 laws blocked on union/pid/rest vars, active on plain i64, verifier consistent",
	)
	rtSrc := alCat("(type msg-t (or i64 str))\n", "(struct box-t (val (or i64 str)) (dst (pid msg-t)))\n", "(data ev-t (ping (p (pid i64))) (val-ev (v (or i64 str nil))))\n", "(def rt-fn ((n i64) (p (pid msg-t)) &rest (xs (list (or i64 str)))) -> (or i64 str) (let (((u (or i64 str)) \"ok\")) (bind ((v (or i64 str)) (q (pid msg-t))) (values u p) (funcall (lambda ((k i64) &rest (ys (list i64))) -> (or i64 str) (if (null ys) v (fx+ n 0))) (fx+ n 0)))))\n")
	rtExp := alCat("(type msg-t (or i64 str))\n\n", "(struct box-t (val (or i64 str)) (dst (pid msg-t)))\n\n", "(data ev-t (ping (p (pid i64))) (val-ev (v (or i64 str nil))))\n\n", "(def rt-fn ((n i64) (p (pid msg-t)) &rest (xs (list (or i64 str)))) -> (or i64 str) (let (((u (or i64 str)) \"ok\")) (bind ((v (or i64 str)) (q (pid msg-t))) (values u p) (funcall (lambda ((k i64) &rest (ys (list i64))) -> (or i64 str) (if (null ys) v n)) n))))\n")
	rtOk := xaoStCheckText("t9a-round-trip-text", rtSrc, rtExp, laws)
	certP := xaoParseProgram(alCat("(def cert-t9a ((n i64) (u (or i64 str)) (p (pid i64)) &rest (xs (list str))) -> i64 (fx+ n 0))\n", "(def cert-t9a-let ((n i64)) -> i64 (let (((u (or i64 str)) 5)) (fx+ n 0)))\n"))
	certOk := alAnd(
		alHead(certP),
		func() any {
			return func() any {
				of, _sv, cr := xaoOptimizeProgramCertEx(alTail(certP), laws, 4, 250, true)
				leanTxt := xaoEmitLeanProofText(cr, laws)
				return alAnd(
					alEqual(of, []any{
						[]any{
							alSym("def"),
							alSym("cert-t9a"),
							[]any{
								[]any{alSym("n"), alSym("i64")},
								[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}},
								[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
								alSym("&rest"),
								[]any{alSym("xs"), []any{alSym("list"), alSym("str")}},
							},
							alSym("->"),
							alSym("i64"),
							alSym("n"),
						},
						[]any{
							alSym("def"),
							alSym("cert-t9a-let"),
							[]any{[]any{alSym("n"), alSym("i64")}},
							alSym("->"),
							alSym("i64"),
							[]any{
								alSym("let"),
								[]any{[]any{[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}}, 5}},
								alSym("n"),
							},
						},
					}),
					func() any {
						return alAnd(
							xaoStrContainsP(leanTxt, "theorem opt_cert_t9a_sound"),
							func() any {
								return alAnd(
									xaoStrContainsP(leanTxt, "theorem opt_cert_t9a_let_sound"),
									func() any {
										return alAnd(
											xaoStrContainsP(leanTxt, "(p_n : BitVec 61)"),
											func() any {
												return alAnd(
													xaoStrContainsP(leanTxt, "(p_u : OptVal)"),
													func() any {
														return alAnd(
															xaoStrContainsP(leanTxt, "(p_p : OptVal)"),
															func() any {
																return alAnd(
																	xaoStrContainsP(leanTxt, "(p_xs : OptVal)"),
																	func() any {
																		return (!(alTruthy(xaoStrContainsP(leanTxt, "p___rest"))))
																	},
																)
															},
														)
													},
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
	r5 := xaoStReport(
		"t9a-round-trip-and-lean-cert",
		alAnd(rtOk, func() any { return certOk }),
		"byte-identical annotation round-trip across def/lambda/let/bind/struct/data/type and Lean cert ok",
	)
	advUnitOk := alAnd(
		xaoTypeExprPWith([]any{alSym("result"), alSym("i64"), alSym("str")}, nil, true),
		func() any {
			return alAnd(
				xaoTypeExprPWith(
					[]any{alSym("pid"), []any{alSym("result"), alSym("i64"), alSym("str")}},
					nil,
					true,
				),
				func() any {
					return alAnd(
						xaoTypeExprPWith(
							[]any{alSym("or"), []any{alSym("result"), alSym("i64"), alSym("str")}, nil},
							nil,
							true,
						),
						func() any {
							return alAnd(
								alEqual(xaoSplitRetRefinementWith(
									[]any{alSym("pid"), []any{alSym("result"), alSym("i64"), alSym("str")}},
									nil,
								), alCons([]any{alSym("pid"), []any{alSym("result"), alSym("i64"), alSym("str")}}, nil)),
								func() any {
									return alAnd(
										alEqual(xaoSplitRetRefinementWith(
											[]any{alSym("list"), []any{alSym("result"), alSym("i64"), alSym("str")}},
											nil,
										), alCons([]any{alSym("list"), []any{alSym("result"), alSym("i64"), alSym("str")}}, nil)),
										func() any {
											return alAnd(
												alEqual(xaoSplitRetRefinementWith(
													[]any{alSym("option"), []any{alSym("result"), alSym("i64"), alSym("str")}},
													nil,
												), alCons([]any{alSym("option"), []any{alSym("result"), alSym("i64"), alSym("str")}}, nil)),
												func() any {
													return alAnd(
														alEqual(xaoSplitRetRefinementWith(
															[]any{alSym("pid"), []any{alSym("or"), alSym("!vec"), alSym("i64")}},
															nil,
														), alCons([]any{alSym("pid"), []any{alSym("or"), alSym("!vec"), alSym("i64")}}, nil)),
														func() any {
															return alAnd(
																alEqual(xaoSplitRetRefinementWith(
																	[]any{alSym("option"), []any{alSym("or"), alSym("!vec"), alSym("i64")}},
																	nil,
																), alCons([]any{alSym("option"), []any{alSym("or"), alSym("!vec"), alSym("i64")}}, nil)),
																func() any {
																	return alAnd(
																		func() any {
																			ok, _fp, _rp := xaoParseParams([]any{alSym("a"), alSym("&rest"), true})
																			return (ok == nil)
																		}(),
																		func() any {
																			return alAnd(
																				(xaoValidLambdaFormP(
																					[]any{
																						alSym("lambda"),
																						[]any{alSym("a"), alSym("&rest"), []any{true, []any{alSym("list"), alSym("i64")}}},
																						alSym("a"),
																					},
																				) == nil),
																				func() any {
																					return alAnd(
																						func() any {
																							ok, _fp, _rp := xaoParseParams([]any{alSym("xs"), alSym("&rest"), []any{alSym("xs"), []any{alSym("list"), alSym("i64")}}})
																							return (ok == nil)
																						}(),
																						func() any {
																							return alAnd(
																								(xaoValidLambdaFormP([]any{alSym("lambda"), []any{alSym("xs"), alSym("&rest"), alSym("xs")}, alSym("xs")}) == nil),
																								func() any {
																									return alAnd(
																										func() any {
																											ok, _fp, _rp := xaoParseParams(
																											[]any{
																												alSym("_"),
																												alSym("_"),
																												alSym("&rest"),
																												[]any{alSym("xs"), []any{alSym("list"), alSym("i64")}},
																											},
																										)
																											return ok
																										}(),
																										func() any {
																											return ((xaoPureExprP(
																													[]any{
																														alSym("let"),
																														[]any{[]any{[]any{alSym("x"), []any{alSym("or"), alSym("!vec"), alSym("i64")}}, 1}},
																														alSym("x"),
																													},
																												) == nil) &&
																												(xaoPureExprP(
																													[]any{
																														alSym("let"),
																														[]any{[]any{[]any{alSym("p"), []any{alSym("pid"), alSym("!vec")}}, alSym("q")}},
																														alSym("p"),
																													},
																												) == nil) &&
																												(xaoPureExprP(
																													[]any{
																														alSym("let*"),
																														[]any{[]any{[]any{alSym("x"), []any{alSym("or"), nil, nil}}, 1}},
																														alSym("x"),
																													},
																												) == nil) &&
																												(xaoPureExprP([]any{alSym("let"), []any{[]any{[]any{alSym("&rest"), alSym("i64")}, 1}}, 1}) == nil) &&
																												(xaoPureExprP(
																													[]any{
																														alSym("let"),
																														[]any{[]any{[]any{alSym("x"), alSym("i64"), alSym("extra")}}, 1},
																														alSym("x"),
																													},
																												) == nil))
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	advSrc := alCat("(type msg-t (or i64 str))\n", "(def c1-compound ((u (or i64 str)) (p (pid i64)) &rest (xs (list (or i64 str)))) (list (fx* (let ((y u)) y) 8) (fx* (cond (t u)) 8) (fx* (match u (v v)) 8) (fx* (car xs) 8) (fx* (or u \"hi\") 8) (fx* (and t u) 8) (fx* (case 1 (1 p)) 8) (fx* (bind (a) u a) 8) (fx* (with-arena u) 8) (fx* (pidp p) 8) (fx* (list p) 8) (fx* 'foo 8)))\n", "(def c2-alias ((c bool) (u (or i64 str)) (p (pid i64)) &rest xs) (list (let ((y u)) (fx* y 8)) (let* ((y p)) (fx* y 8)) (let ((y xs)) (fx* y 8)) (let ((y (if c u 5))) (fx* y 8)) (fx* xs 8) (lambda ((n i64) &rest ys) (fx* ys 8))))\n", "(def c2-type-alias ((m msg-t)) (list (fx* m 8) (let (((k msg-t) 5)) (fx+ k 0))))\n", "(def c2-match-setq ((u (or i64 str))) !actors (list (match u (v (fx* v 8))) (match u (u (fx* u 8))) (recv-match (m (fx* m 8))) (let ((y 5)) (setq y u) (fx* y 8))))\n", "(def h1-result-param ((r (Result i64 str)) (n i64)) -> i64 (fx+ n 0))\n", "(def h1-result-ret ((r (Result i64 str)) (n i64)) -> (Result i64 str) (Ok (fx+ 2 3)))\n", "(def h2-bad1 ((n i64)) -> (pid (or !vec i64)) (fx+ n 0))\n", "(def h2-bad2 ((n i64)) -> (list (or !vec i64)) (fx+ n 0))\n", "(def h2-bad3 ((n i64)) -> (pid (or nil nil)) (fx+ n 0))\n", "(def h2-bad4 ((n i64)) -> (pid (or i64)) (fx+ n 0))\n", "(def h2-bad5 ((n i64)) -> (pid (or (fn (i64) i64 !e) str)) (fx+ n 0))\n", "(def h2-bad6 ((n i64)) -> (Option (or !vec i64)) (fx+ n 0))\n", "(def h3-bad-let ((n i64)) -> i64 (let (((x (or !vec i64)) 1)) (fx+ n 0)))\n")
	advExp := []any{
		[]any{alSym("type"), alSym("msg-t"), []any{alSym("or"), alSym("i64"), alSym("str")}},
		[]any{
			alSym("def"),
			alSym("c1-compound"),
			[]any{
				[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}},
				[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
				alSym("&rest"),
				[]any{alSym("xs"), []any{alSym("list"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
			},
			[]any{
				alSym("list"),
				[]any{alSym("fx*"), []any{alSym("let"), []any{[]any{alSym("y"), alSym("u")}}, alSym("y")}, 8},
				[]any{alSym("fx*"), []any{alSym("cond"), []any{true, alSym("u")}}, 8},
				[]any{alSym("fx*"), []any{alSym("match"), alSym("u"), []any{alSym("v"), alSym("v")}}, 8},
				[]any{alSym("fx*"), []any{alSym("car"), alSym("xs")}, 8},
				[]any{alSym("fx*"), []any{alSym("or"), alSym("u"), "hi"}, 8},
				[]any{alSym("fx*"), []any{alSym("and"), true, alSym("u")}, 8},
				[]any{alSym("fx*"), []any{alSym("case"), 1, []any{1, alSym("p")}}, 8},
				[]any{alSym("fx*"), []any{alSym("bind"), []any{alSym("a")}, alSym("u"), alSym("a")}, 8},
				[]any{alSym("fx*"), []any{alSym("with-arena"), alSym("u")}, 8},
				[]any{alSym("fx*"), []any{alSym("pidp"), alSym("p")}, 8},
				[]any{alSym("fx*"), []any{alSym("list"), alSym("p")}, 8},
				[]any{alSym("fx*"), []any{alSym("quote"), alSym("foo")}, 8},
			},
		},
		[]any{
			alSym("def"),
			alSym("c2-alias"),
			[]any{
				[]any{alSym("c"), alSym("bool")},
				[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}},
				[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}},
				alSym("&rest"),
				alSym("xs"),
			},
			[]any{
				alSym("list"),
				[]any{alSym("let"), []any{[]any{alSym("y"), alSym("u")}}, []any{alSym("fx*"), alSym("y"), 8}},
				[]any{alSym("let*"), []any{[]any{alSym("y"), alSym("p")}}, []any{alSym("fx*"), alSym("y"), 8}},
				[]any{alSym("let"), []any{[]any{alSym("y"), alSym("xs")}}, []any{alSym("fx*"), alSym("y"), 8}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("y"), []any{alSym("if"), alSym("c"), alSym("u"), 5}}},
					[]any{alSym("fx*"), alSym("y"), 8},
				},
				[]any{alSym("fx*"), alSym("xs"), 8},
				[]any{
					alSym("lambda"),
					[]any{[]any{alSym("n"), alSym("i64")}, alSym("&rest"), alSym("ys")},
					[]any{alSym("fx*"), alSym("ys"), 8},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("c2-type-alias"),
			[]any{[]any{alSym("m"), alSym("msg-t")}},
			[]any{
				alSym("list"),
				[]any{alSym("fx*"), alSym("m"), 8},
				[]any{
					alSym("let"),
					[]any{[]any{[]any{alSym("k"), alSym("msg-t")}, 5}},
					[]any{alSym("fx+"), alSym("k"), 0},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("c2-match-setq"),
			[]any{[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
			alSym("!actors"),
			[]any{
				alSym("list"),
				[]any{alSym("match"), alSym("u"), []any{alSym("v"), []any{alSym("fx*"), alSym("v"), 8}}},
				[]any{alSym("match"), alSym("u"), []any{alSym("u"), []any{alSym("fx*"), alSym("u"), 8}}},
				[]any{alSym("recv-match"), []any{alSym("m"), []any{alSym("fx*"), alSym("m"), 8}}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("y"), 5}},
					[]any{alSym("setq"), alSym("y"), alSym("u")},
					[]any{alSym("fx*"), alSym("y"), 8},
				},
			},
		},
		[]any{
			alSym("def"),
			alSym("h1-result-param"),
			[]any{
				[]any{alSym("r"), []any{alSym("result"), alSym("i64"), alSym("str")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			alSym("n"),
		},
		[]any{
			alSym("def"),
			alSym("h1-result-ret"),
			[]any{
				[]any{alSym("r"), []any{alSym("result"), alSym("i64"), alSym("str")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("result"), alSym("i64"), alSym("str")},
			[]any{alSym("ok"), 5},
		},
		[]any{
			alSym("def"),
			alSym("h2-bad1"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("pid"), []any{alSym("or"), alSym("!vec"), alSym("i64")}},
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("h2-bad2"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("list"), []any{alSym("or"), alSym("!vec"), alSym("i64")}},
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("h2-bad3"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("pid"), []any{alSym("or"), nil, nil}},
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("h2-bad4"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("pid"), []any{alSym("or"), alSym("i64")}},
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("h2-bad5"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				alSym("pid"),
				[]any{
					alSym("or"),
					[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")},
					alSym("str"),
				},
			},
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("h2-bad6"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("option"), []any{alSym("or"), alSym("!vec"), alSym("i64")}},
			[]any{alSym("fx+"), alSym("n"), 0},
		},
		[]any{
			alSym("def"),
			alSym("h3-bad-let"),
			[]any{[]any{alSym("n"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{[]any{[]any{alSym("x"), []any{alSym("or"), alSym("!vec"), alSym("i64")}}, 1}},
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
	}
	advProgOk := xaoStCheckProg("t9a-adv-regressions-prog", advSrc, advExp, laws)
	resImpMap := xaoFindImpureDefuns(alTail(xaoParseProgram("(def h1-pure ((r (Result i64 str))) -> (Result i64 str) r)")))
	advImpOk := (!(alHas(resImpMap, alSym("h1-pure"))))
	r6 := xaoStReport(
		"t9a-adversarial-regressions",
		alAnd(advUnitOk, func() any { return alAnd(advProgOk, func() any { return advImpOk }) }),
		func() any { if (alTruthy(advUnitOk) && alTruthy(advProgOk) && alTruthy(advImpOk)) { return "CRITICAL-1/2, HIGH-1/2/3, MEDIUM-1/2 regressions all verified" }; return alCat("unit=", alStr(advUnitOk), " prog=", alStr(advProgOk), " imp=", alStr(advImpOk)) }(),
	)
	h2Src := alCat("(def (f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 (let (((h (fn (i64) i64 !e)) g)) (fx+ n 0)))\n", "(def (f2 !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 (fx* (let (((h (fn (i64) i64 !e)) g)) n) 8))\n", "(def (f3 !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 (let* (((h (fn (i64) i64 !e)) g)) (fx+ n 0)))\n")
	h2Exp := []any{
		[]any{
			alSym("def"),
			[]any{alSym("f"), alSym("!e")},
			[]any{
				[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{
						[]any{alSym("h"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
						alSym("g"),
					},
				},
				alSym("n"),
			},
		},
		[]any{
			alSym("def"),
			[]any{alSym("f2"), alSym("!e")},
			[]any{
				[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("fxshl"),
				[]any{
					alSym("let"),
					[]any{
						[]any{
							[]any{alSym("h"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
							alSym("g"),
						},
					},
					alSym("n"),
				},
				3,
			},
		},
		[]any{
			alSym("def"),
			[]any{alSym("f3"), alSym("!e")},
			[]any{
				[]any{alSym("g"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						[]any{alSym("h"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
						alSym("g"),
					},
				},
				alSym("n"),
			},
		},
	}
	h2P := xaoParseProgram(h2Src)
	h2Ok := alAnd(
		alHead(h2P),
		func() any {
			return func() any {
				of1, sv1, _cr1 := xaoOptimizeProgramCertEx(alTail(h2P), laws, 4, 250, nil)
				of2, sv2, cr2 := xaoOptimizeProgramCertEx(alTail(h2P), laws, 4, 250, true)
				lt := xaoEmitLeanProofText(cr2, laws)
				return alAnd(
					alEqual(of1, h2Exp),
					func() any {
						return alAnd(
							alEqual(of2, h2Exp),
							func() any {
								return alAnd(
									(alAt(sv1, 1) == 3),
									func() any {
										return alAnd(
											(alAt(sv2, 1) == 3),
											func() any {
												return alAnd(
													(alAt(sv2, 2) == 3),
													func() any {
														return alAnd(
															xaoStrContainsP(lt, "theorem opt_f_sound"),
															func() any {
																return alAnd(
																	xaoStrContainsP(lt, "theorem opt_f2_sound"),
																	func() any {
																		return xaoStrContainsP(lt, "theorem opt_f3_sound")
																	},
																)
															},
														)
													},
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
	h1Src := alCat("(def h1-a ((u (or i64 str))) (bind (x) (values u) (fx* x 8)))\n", "(def h1-b ((p (pid i64))) (bind (x) (values p) (fx* x 8)))\n", "(def h1-c ((u (or i64 str))) (mv-let (x) (values u) (fx* x 8)))\n", "(def h1-d ((u (or i64 str)) (n i64)) (bind (x y) (values u n) (list (fx* x 8) (fx* y 8))))\n")
	h1Exp := []any{
		[]any{
			alSym("def"),
			alSym("h1-a"),
			[]any{[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
			[]any{
				alSym("bind"),
				[]any{alSym("x")},
				[]any{alSym("values"), alSym("u")},
				[]any{alSym("fx*"), alSym("x"), 8},
			},
		},
		[]any{
			alSym("def"),
			alSym("h1-b"),
			[]any{[]any{alSym("p"), []any{alSym("pid"), alSym("i64")}}},
			[]any{
				alSym("bind"),
				[]any{alSym("x")},
				[]any{alSym("values"), alSym("p")},
				[]any{alSym("fx*"), alSym("x"), 8},
			},
		},
		[]any{
			alSym("def"),
			alSym("h1-c"),
			[]any{[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}}},
			[]any{
				alSym("mv-let"),
				[]any{alSym("x")},
				[]any{alSym("values"), alSym("u")},
				[]any{alSym("fx*"), alSym("x"), 8},
			},
		},
		[]any{
			alSym("def"),
			alSym("h1-d"),
			[]any{
				[]any{alSym("u"), []any{alSym("or"), alSym("i64"), alSym("str")}},
				[]any{alSym("n"), alSym("i64")},
			},
			[]any{
				alSym("bind"),
				[]any{alSym("x"), alSym("y")},
				[]any{alSym("values"), alSym("u"), alSym("n")},
				[]any{alSym("list"), []any{alSym("fx*"), alSym("x"), 8}, []any{alSym("fxshl"), alSym("y"), 3}},
			},
		},
	}
	h1Ok := xaoStCheckProg("t9a-r2-h1-bind-mv-prog", h1Src, h1Exp, laws)
	m1Src := alCat("(def ok-p ((x i64)) -> bool t)\n", "(def m1-f ((p pid) (n i64)) -> (pid (or (ok-p n) (= n 0))) (progn (fx+ n 0) p))\n", "(def m1-g ((p pid) (n i64)) -> (pid (or (ok-p n) (ok-p 1))) (progn (fx+ n 0) p))\n", "(def m1-g2 ((p pid) (n i64)) -> (pid (or (ok-p n) (ok-p n))) (progn (fx+ n 0) p))\n", "(def m1-h ((p pid)) -> (pid (or t)) p)\n")
	m1Exp := []any{
		[]any{
			alSym("def"),
			alSym("ok-p"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("bool"),
			true,
		},
		[]any{
			alSym("def"),
			alSym("m1-f"),
			[]any{[]any{alSym("p"), alSym("pid")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				alSym("pid"),
				[]any{alSym("or"), []any{alSym("ok-p"), alSym("n")}, []any{alSym("="), alSym("n"), 0}},
			},
			[]any{alSym("progn"), alSym("n"), alSym("p")},
		},
		[]any{
			alSym("def"),
			alSym("m1-g"),
			[]any{[]any{alSym("p"), alSym("pid")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				alSym("pid"),
				[]any{alSym("or"), []any{alSym("ok-p"), alSym("n")}, []any{alSym("ok-p"), 1}},
			},
			[]any{alSym("progn"), alSym("n"), alSym("p")},
		},
		[]any{
			alSym("def"),
			alSym("m1-g2"),
			[]any{[]any{alSym("p"), alSym("pid")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{
				alSym("pid"),
				[]any{alSym("or"), []any{alSym("ok-p"), alSym("n")}, []any{alSym("ok-p"), alSym("n")}},
			},
			[]any{alSym("progn"), alSym("n"), alSym("p")},
		},
		[]any{
			alSym("def"),
			alSym("m1-h"),
			[]any{[]any{alSym("p"), alSym("pid")}},
			alSym("->"),
			[]any{alSym("pid"), []any{alSym("or"), true}},
			alSym("p"),
		},
	}
	m1Ok := xaoStCheckProg("t9a-r2-m1-or-pred-prog", m1Src, m1Exp, laws)
	m3Ok := alAnd(
		xaoStCheckProg(
			"t9a-r2-m3a-alias-uniq-reject",
			"(type UV (!vec i64))\n(def f ((n i64) (x (or i64 UV)) (p (pid UV))) -> i64 (fx+ n 0))\n",
			[]any{
				[]any{alSym("type"), alSym("uv"), []any{alSym("!vec"), alSym("i64")}},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{
						[]any{alSym("n"), alSym("i64")},
						[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("uv")}},
						[]any{alSym("p"), []any{alSym("pid"), alSym("uv")}},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), alSym("n"), 0},
				},
			},
			laws,
		),
		func() any {
			return alAnd(
				xaoStCheckProg(
					"t9a-r2-m3b-alias-rest-list",
					"(type StrList (list str))\n(def f ((n i64) &rest (xs StrList)) -> i64 !io (fx+ n 0))\n",
					[]any{
						[]any{alSym("type"), alSym("strlist"), []any{alSym("list"), alSym("str")}},
						[]any{
							alSym("def"),
							alSym("f"),
							[]any{[]any{alSym("n"), alSym("i64")}, alSym("&rest"), []any{alSym("xs"), alSym("strlist")}},
							alSym("->"),
							alSym("i64"),
							alSym("!io"),
							alSym("n"),
						},
					},
					laws,
				),
				func() any {
					return alAnd(
						xaoStCheckProg(
							"t9a-r2-m3c-reserved-pid-alias",
							"(type (pid a) (list a))\n(def f ((n i64) (p (pid i64))) -> i64 (fx+ n 0))\n",
							[]any{
								[]any{alSym("type"), []any{alSym("pid"), alSym("a")}, []any{alSym("list"), alSym("a")}},
								[]any{
									alSym("def"),
									alSym("f"),
									[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("p"), []any{alSym("pid"), alSym("i64")}}},
									alSym("->"),
									alSym("i64"),
									[]any{alSym("fx+"), alSym("n"), 0},
								},
							},
							laws,
						),
						func() any {
							return alAnd(
								xaoStCheckProg(
									"t9a-r2-m3d-bad-alias-nil-nil",
									"(type U (or nil nil))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
									[]any{
										[]any{alSym("type"), alSym("u"), []any{alSym("or"), nil, nil}},
										[]any{
											alSym("def"),
											alSym("f"),
											[]any{[]any{alSym("n"), alSym("i64")}},
											alSym("->"),
											alSym("i64"),
											[]any{alSym("fx+"), alSym("n"), 0},
										},
									},
									laws,
								),
								func() any {
									return alAnd(
										xaoStCheckProg(
											"t9a-r2-m3e-bad-alias-arity",
											"(type U (or i64))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
											[]any{
												[]any{alSym("type"), alSym("u"), []any{alSym("or"), alSym("i64")}},
												[]any{
													alSym("def"),
													alSym("f"),
													[]any{[]any{alSym("n"), alSym("i64")}},
													alSym("->"),
													alSym("i64"),
													[]any{alSym("fx+"), alSym("n"), 0},
												},
											},
											laws,
										),
										func() any {
											return xaoStCheckProg(
												"t9a-r2-m3f-cyclic-alias",
												"(type A B)\n(type B A)\n(def f ((n i64) (x A)) -> i64 (fx+ n 0))\n",
												[]any{
													[]any{alSym("type"), alSym("a"), alSym("b")},
													[]any{alSym("type"), alSym("b"), alSym("a")},
													[]any{
														alSym("def"),
														alSym("f"),
														[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("x"), alSym("a")}},
														alSym("->"),
														alSym("i64"),
														[]any{alSym("fx+"), alSym("n"), 0},
													},
												},
												laws,
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	m4L1Ok := alAnd(
		(xaoTypeExprPWith(
			[]any{alSym("or"), alSym("i64"), []any{alSym("values"), alSym("i64"), alSym("str")}},
			nil,
			true,
		) == nil),
		func() any {
			return alAnd(
				(xaoTypeExprPWith(
					[]any{alSym("pid"), []any{alSym("values"), alSym("i64"), alSym("str")}},
					nil,
					true,
				) == nil),
				func() any {
					return alAnd(
						(xaoTypeExprPWith([]any{alSym("or"), alSym("i64"), alSym("nil")}, nil, true) == nil),
						func() any {
							return alAnd(
								xaoStCheckProg(
									"t9a-r2-m4-nested-values-reject",
									"(def f ((n i64) (x (or i64 (values i64 str))) (p (pid (values i64 str)))) -> i64 (fx+ n 0))\n",
									[]any{
										[]any{
											alSym("def"),
											alSym("f"),
											[]any{
												[]any{alSym("n"), alSym("i64")},
												[]any{
													alSym("x"),
													[]any{alSym("or"), alSym("i64"), []any{alSym("values"), alSym("i64"), alSym("str")}},
												},
												[]any{alSym("p"), []any{alSym("pid"), []any{alSym("values"), alSym("i64"), alSym("str")}}},
											},
											alSym("->"),
											alSym("i64"),
											[]any{alSym("fx+"), alSym("n"), 0},
										},
									},
									laws,
								),
								func() any {
									return xaoStCheckProg(
										"t9a-r2-l1-escaped-nil-reject",
										"(def f ((n i64) (x (or i64 |nil|))) -> i64 (fx+ n 0))\n",
										[]any{
											[]any{
												alSym("def"),
												alSym("f"),
												[]any{
													[]any{alSym("n"), alSym("i64")},
													[]any{alSym("x"), []any{alSym("or"), alSym("i64"), alSym("nil")}},
												},
												alSym("->"),
												alSym("i64"),
												[]any{alSym("fx+"), alSym("n"), 0},
											},
										},
										laws,
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r7 := xaoStReport(
		"t9a-round2-cross-tool-regressions",
		alAnd(
			h2Ok,
			func() any {
				return alAnd(
					h1Ok,
					func() any {
						return alAnd(m1Ok, func() any { return alAnd(m3Ok, func() any { return m4L1Ok }) })
					},
				)
			},
		),
		func() any { if (alTruthy(h2Ok) && alTruthy(h1Ok) && alTruthy(m1Ok) && alTruthy(m3Ok) && alTruthy(m4L1Ok)) { return "HIGH-2, HIGH-1, MEDIUM-1, MEDIUM-3, MEDIUM-4, LOW-1 all verified" }; return alCat("h2=", alStr(h2Ok), " h1=", alStr(h1Ok), " m1=", alStr(m1Ok), " m3=", alStr(m3Ok), " m4l1=", alStr(m4L1Ok)) }(),
	)
	return alAnd(
		r1,
		func() any {
			return alAnd(
				r2,
				func() any {
					return alAnd(
						r3,
						func() any {
							return alAnd(
								r4,
								func() any {
									return alAnd(r5, func() any { return alAnd(r6, func() any { return r7 }) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Self-test Wave-T9B support: !e effect parameters in struct/data/type headers, length-indexed vectors, return-refinement preservation, end-to-end round-trips, and adversarial review regressions (F1..F8).
// !caps: (!io !fs !exec !try)
func xaoStTestT9b(laws any, tmpDir any, certs any) any {
	tpA := alPut(map[any]any{}, "a", true)
	epE := alPut(map[any]any{}, "!e", true)
	emptySym := alSym("")
	hdrOk := alAnd(
		xaoTypeHdrValidP([]any{alSym("router"), alSym("!e")}),
		func() any {
			return alAnd(
				alEqual(xaoTypeHdrName([]any{alSym("router"), alSym("!e")}), alSym("router")),
				func() any {
					return alAnd(
						alEqual(xaoTypeHdrParams([]any{alSym("router"), alSym("!e")}), []any{alSym("!e")}),
						func() any {
							return alAnd(
								(xaoTypeHdrTparams([]any{alSym("router"), alSym("!e")}) == nil),
								func() any {
									return alAnd(
										alEqual(xaoTypeHdrEparams([]any{alSym("router"), alSym("!e")}), []any{alSym("!e")}),
										func() any {
											return alAnd(
												xaoTypeHdrValidP([]any{alSym("pipe"), alSym("a"), alSym("!e")}),
												func() any {
													return alAnd(
														alEqual(xaoTypeHdrParams([]any{alSym("pipe"), alSym("a"), alSym("!e")}), []any{alSym("a"), alSym("!e")}),
														func() any {
															return alAnd(
																alEqual(xaoTypeHdrTparams([]any{alSym("pipe"), alSym("a"), alSym("!e")}), []any{alSym("a")}),
																func() any {
																	return alAnd(
																		alEqual(xaoTypeHdrEparams([]any{alSym("pipe"), alSym("a"), alSym("!e")}), []any{alSym("!e")}),
																		func() any {
																			return alAnd(
																				xaoTypeHdrValidP([]any{alSym("handler"), alSym("!e1"), alSym("!e2")}),
																				func() any {
																					return (alEqual(xaoTypeHdrEparams([]any{alSym("handler"), alSym("!e1"), alSym("!e2")}), []any{alSym("!e1"), alSym("!e2")}) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!io")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!dyn")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!fs")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!fs-ro")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!fs-rw")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!net")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!exec")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!actors")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!jit")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!try")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!pure")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!vec")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!map")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!i64-vec")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!f64-vec")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!f32-vec")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!i32-vec")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!u8-vec")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("pipe"), true, alSym("!e")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("pipe"), alSym("i64"), alSym("!e")}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), true}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), alSym("i64")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!e"), alSym("!e")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!e"), alSym("!e")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("pipe"), alSym("a"), alSym("a")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("pipe"), alSym("a"), alSym("a")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!e/x")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!mod/e")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), alSym("!/")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("pipe"), alSym("a/b"), alSym("!e")}) == nil) &&
																						(xaoEparamSymP(alSym("!e/x")) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), alSym("!e/x")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router")}) == nil) &&
																						(xaoTypeHdrValidP([]any{alSym("router"), emptySym}) == nil))
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r1 := xaoStReport(
		"t9b-eparam-type-headers",
		hdrOk,
		"struct/data/type !e header binders accepted; caps, unique sigils, reserved binders, duplicates, and '/' rejected",
	)
	declP := xaoParseProgram(alCat("(struct (Router !e) (handler (fn (i64) i64 !e)))\n", "(defstruct (Router2 !e) (handler (fn (i64) i64 !e)))\n", "(data (Pipe a !e) (PNone) (PStep (f (fn (a) a !e))))\n", "(type (Handler !e) (fn (i64) i64 !e))\n", "(type (PipeAlias a !e) (Pipe a !e))\n"))
	declAr := func() any { if alTruthy(alHead(declP)) { return xaoCollectAndValidateAliases(alTail(declP), map[any]any{}) }; return alCons(nil, nil) }()
	declAl := alTail(declAr)
	tctxE := xaoMakeTctx(epE, declAl)
	tctx0 := xaoMakeTctx(nil, declAl)
	declsOk := alAnd(
		alHead(declP),
		func() any {
			return alAnd(
				alHead(declAr),
				func() any {
					return alAnd(
						xaoTypeExprPWithEff([]any{alSym("router"), alSym("!e")}, nil, tctxE, true),
						func() any {
							return alAnd(
								xaoTypeExprPWithEff([]any{alSym("router"), alSym("!io")}, nil, tctx0, true),
								func() any {
									return alAnd(
										xaoTypeExprPWithEff([]any{alSym("router"), alSym("!pure")}, nil, tctx0, true),
										func() any {
											return alAnd(
												xaoTypeExprPWithEff([]any{alSym("router"), nil}, nil, tctx0, true),
												func() any {
													return alAnd(
														xaoTypeExprPWithEff(
															[]any{alSym("router"), []any{alSym("!io"), alSym("!fs-ro")}},
															nil,
															tctx0,
															true,
														),
														func() any {
															return alAnd(
																xaoTypeExprPWithEff([]any{alSym("router"), []any{alSym("!io"), alSym("!e")}}, nil, tctxE, true),
																func() any {
																	return alAnd(
																		xaoTypeExprPWithEff([]any{alSym("router2"), alSym("!io")}, nil, tctx0, true),
																		func() any {
																			return alAnd(
																				xaoTypeExprPWithEff([]any{alSym("pipe"), alSym("i64"), alSym("!e")}, nil, tctxE, true),
																				func() any {
																					return alAnd(
																						xaoTypeExprPWithEff([]any{alSym("pipe"), alSym("a"), alSym("!e")}, tpA, tctxE, true),
																						func() any {
																							return alAnd(
																								xaoTypeExprPWithEff(
																									[]any{alSym("pipe"), []any{alSym("i64-vec"), 4}, alSym("!io")},
																									nil,
																									tctx0,
																									true,
																								),
																								func() any {
																									return alAnd(
																										xaoTypeExprPWithEff([]any{alSym("handler"), alSym("!e")}, nil, tctxE, true),
																										func() any {
																											return alAnd(
																												xaoTypeExprPWithEff([]any{alSym("handler"), alSym("!io")}, nil, tctx0, true),
																												func() any {
																													return alAnd(
																														xaoTypeExprPWithEff([]any{alSym("handler"), []any{alSym("!io"), alSym("!e")}}, nil, tctxE, true),
																														func() any {
																															return alAnd(
																																xaoTypeExprPWithEff([]any{alSym("pipealias"), alSym("i64"), alSym("!e")}, nil, tctxE, true),
																																func() any {
																																	return alAnd(
																																		xaoTypeExprPWithEff([]any{alSym("extrouter"), alSym("!e")}, nil, epE, true),
																																		func() any {
																																			return alAnd(
																																				xaoTypeExprPWithEff([]any{alSym("extrouter"), alSym("!io")}, nil, nil, true),
																																				func() any {
																																					return alAnd(
																																						xaoTypeExprPWithEff([]any{alSym("extpipe"), alSym("i64"), alSym("!e")}, nil, epE, true),
																																						func() any {
																																							return alAnd(
																																								xaoTypeExprPWithEff([]any{alSym("extrouter"), []any{alSym("!io"), alSym("!e")}}, nil, epE, true),
																																								func() any {
																																									return ((xaoTypeExprPWithEff([]any{alSym("extrouter"), alSym("!e")}, nil, nil, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("extrouter"), alSym("!vec")}, nil, epE, true) == nil) &&
																																										(xaoTypeExprPWithEff(
																																											[]any{alSym("extrouter"), []any{alSym("!vec"), alSym("i64")}},
																																											nil,
																																											epE,
																																											true,
																																										) == nil) &&
																																										(xaoTypeExprPWithEff(alSym("router"), nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("router")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("router"), alSym("!io"), alSym("!fs")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("router"), alSym("i64")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("router"), alSym("!vec")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("router"), alSym("!e")}, nil, tctx0, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("pipe"), alSym("i64")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("pipe"), alSym("!io"), alSym("i64")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff(
																																											[]any{alSym("pipe"), []any{alSym("!vec"), alSym("i64")}, alSym("!io")},
																																											nil,
																																											tctx0,
																																											true,
																																										) == nil) &&
																																										(xaoTypeExprPWithEff(alSym("handler"), nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("handler")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("handler"), alSym("i64")}, nil, tctxE, true) == nil) &&
																																										(xaoTypeExprPWithEff([]any{alSym("handler"), alSym("!e")}, nil, tctx0, true) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(
																																											alTail(xaoParseProgram("(struct (Router !e) (handler (fn (i64) i64 !other)))")),
																																											map[any]any{},
																																										)) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(
																																											alTail(xaoParseProgram("(struct Router (handler (fn (i64) i64 !e)))")),
																																											map[any]any{},
																																										)) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(
																																											alTail(xaoParseProgram("(defstruct (Router !e) (handler (fn (i64) i64 !bad)))")),
																																											map[any]any{},
																																										)) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(
																																											alTail(xaoParseProgram("(data (Pipe a !e) (PNone) (PStep (f (fn (a) a !other))))")),
																																											map[any]any{},
																																										)) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(
																																											alTail(xaoParseProgram("(data (Pipe a) (PNone) (PStep (f (fn (a) a !e))))")),
																																											map[any]any{},
																																										)) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(
																																											alTail(xaoParseProgram("(type (Handler !e) (fn (i64) i64 !other))")),
																																											map[any]any{},
																																										)) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(
																																											alTail(xaoParseProgram("(type Handler (fn (i64) i64 !e))")),
																																											map[any]any{},
																																										)) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(alTail(xaoParseProgram("(struct (Bad !e) (x !e))")), map[any]any{})) == nil) &&
																																										(alHead(xaoCollectAndValidateAliases(alTail(xaoParseProgram("(type (Bad !e) !e)")), map[any]any{})) == nil))
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r2 := xaoStReport(
		"t9b-eparam-decls-and-uses",
		declsOk,
		"struct/defstruct/data/type !e bodies, arity, and use-site validation verified",
	)
	vlenOk := alAnd(
		xaoBuiltinTypeCtorP("i64-vec"),
		func() any {
			return alAnd(
				xaoBuiltinTypeCtorP("!i64-vec"),
				func() any {
					return alAnd(
						xaoBuiltinTypeCtorP("f64-vec"),
						func() any {
							return alAnd(
								xaoBuiltinTypeCtorP("!f64-vec"),
								func() any {
									return alAnd(
										xaoBuiltinTypeCtorP("f32-vec"),
										func() any {
											return alAnd(
												xaoBuiltinTypeCtorP("!f32-vec"),
												func() any {
													return alAnd(
														xaoBuiltinTypeCtorP("i32-vec"),
														func() any {
															return alAnd(
																xaoBuiltinTypeCtorP("!i32-vec"),
																func() any {
																	return alAnd(
																		xaoBuiltinTypeCtorP("u8-vec"),
																		func() any {
																			return alAnd(
																				xaoBuiltinTypeCtorP("!u8-vec"),
																				func() any {
																					return alAnd(
																						xaoTypeExprPWith([]any{alSym("vec"), alSym("i64"), 0}, nil, nil),
																						func() any {
																							return alAnd(
																								xaoTypeExprPWith([]any{alSym("vec"), alSym("i64"), 4}, nil, nil),
																								func() any {
																									return alAnd(
																										xaoTypeExprPWith([]any{alSym("vec"), alSym("i64"), 1048576}, nil, nil),
																										func() any {
																											return alAnd(
																												xaoTypeExprPWith([]any{alSym("vec"), alSym("a"), 4}, tpA, nil),
																												func() any {
																													return alAnd(
																														xaoTypeExprPWith([]any{alSym("vec"), []any{alSym("i64-vec"), 4}, 8}, nil, nil),
																														func() any {
																															return alAnd(
																																xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64"), 0}, nil, nil),
																																func() any {
																																	return alAnd(
																																		xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64"), 4}, nil, nil),
																																		func() any {
																																			return alAnd(
																																				xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64"), 1048576}, nil, nil),
																																				func() any {
																																					return alAnd(
																																						xaoTypeExprPWith([]any{alSym("i64-vec"), 0}, nil, nil),
																																						func() any {
																																							return alAnd(
																																								xaoTypeExprPWith([]any{alSym("i64-vec"), 4}, nil, nil),
																																								func() any {
																																									return alAnd(
																																										xaoTypeExprPWith([]any{alSym("i64-vec"), 1048576}, nil, nil),
																																										func() any {
																																											return alAnd(
																																												xaoTypeExprPWith([]any{alSym("!i64-vec"), 4}, nil, nil),
																																												func() any {
																																													return alAnd(
																																														xaoTypeExprPWith([]any{alSym("f64-vec"), 8}, nil, nil),
																																														func() any {
																																															return alAnd(
																																																xaoTypeExprPWith([]any{alSym("!f64-vec"), 8}, nil, nil),
																																																func() any {
																																																	return alAnd(
																																																		xaoTypeExprPWith([]any{alSym("f32-vec"), 3}, nil, nil),
																																																		func() any {
																																																			return alAnd(
																																																				xaoTypeExprPWith([]any{alSym("!f32-vec"), 3}, nil, nil),
																																																				func() any {
																																																					return alAnd(
																																																						xaoTypeExprPWith([]any{alSym("i32-vec"), 2}, nil, nil),
																																																						func() any {
																																																							return alAnd(
																																																								xaoTypeExprPWith([]any{alSym("!i32-vec"), 2}, nil, nil),
																																																								func() any {
																																																									return alAnd(
																																																										xaoTypeExprPWith([]any{alSym("u8-vec"), 16}, nil, nil),
																																																										func() any {
																																																											return alAnd(
																																																												xaoTypeExprPWith([]any{alSym("!u8-vec"), 16}, nil, nil),
																																																												func() any {
																																																													return alAnd(
																																																														xaoTypeExprPWith([]any{alSym("list"), []any{alSym("i64-vec"), 4}}, nil, nil),
																																																														func() any {
																																																															return alAnd(
																																																																xaoTypeExprPWith([]any{alSym("or"), []any{alSym("i64-vec"), 4}, alSym("str")}, nil, nil),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaoTypeExprPWith([]any{alSym("pid"), []any{alSym("u8-vec"), 16}}, nil, nil),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaoTypeExprPWithEff(
																																																																					[]any{alSym("fn"), []any{[]any{alSym("f32-vec"), 4}}, []any{alSym("f64-vec"), 4}, alSym("!e")},
																																																																					nil,
																																																																					epE,
																																																																					nil,
																																																																				),
																																																																				func() any {
																																																																					return alAnd(
																																																																						(xaoTypeExprPWith([]any{alSym("i64-vec"), -1}, nil, true) == nil),
																																																																						func() any {
																																																																							return alAnd(
																																																																								(xaoTypeExprPWith([]any{alSym("!i64-vec"), -1}, nil, true) == nil),
																																																																								func() any {
																																																																									return alAnd(
																																																																										(xaoTypeExprPWith([]any{alSym("vec"), alSym("i64"), -1}, nil, true) == nil),
																																																																										func() any {
																																																																											return alAnd(
																																																																												(xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64"), -1}, nil, true) == nil),
																																																																												func() any {
																																																																													return alAnd(
																																																																														(xaoTypeExprPWith([]any{alSym("f64-vec"), -5}, nil, true) == nil),
																																																																														func() any {
																																																																															return alAnd(
																																																																																(xaoTypeExprPWith([]any{alSym("i64-vec"), 1048577}, nil, true) == nil),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		(xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64"), 1048577}, nil, true) == nil),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				(xaoTypeExprPWith([]any{alSym("u8-vec"), 1048577}, nil, true) == nil),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						(xaoTypeExprPWith([]any{alSym("i64-vec"), alBigInt("999999999999999999999999999")}, nil, true) == nil),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								(xaoTypeExprPWith([]any{alSym("i64-vec"), f64("4.0")}, nil, true) == nil),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										(xaoTypeExprPWith([]any{alSym("i64-vec"), []any{alSym("%f64"), "4.0"}}, nil, true) == nil),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												(xaoTypeExprPWith([]any{alSym("i64-vec"), "4"}, nil, true) == nil),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														(xaoTypeExprPWith([]any{alSym("i64-vec"), alSym("n")}, nil, true) == nil),
																																																																																														func() any {
																																																																																															return alAnd(
																																																																																																(xaoTypeExprPWith([]any{alSym("vec"), alSym("i64"), alSym("str")}, nil, true) == nil),
																																																																																																func() any {
																																																																																																	return alAnd(
																																																																																																		(xaoTypeExprPWith([]any{alSym("i64-vec")}, nil, true) == nil),
																																																																																																		func() any {
																																																																																																			return alAnd(
																																																																																																				(xaoTypeExprPWith([]any{alSym("!i64-vec")}, nil, true) == nil),
																																																																																																				func() any {
																																																																																																					return alAnd(
																																																																																																						(xaoTypeExprPWith([]any{alSym("i64-vec"), 4, 5}, nil, true) == nil),
																																																																																																						func() any {
																																																																																																							return alAnd(
																																																																																																								(xaoTypeExprPWith([]any{alSym("vec"), alSym("i64"), 4, 5}, nil, true) == nil),
																																																																																																								func() any {
																																																																																																									return alAnd(
																																																																																																										(xaoTypeExprPWith([]any{alSym("!vec"), alSym("i64"), 4, 5}, nil, true) == nil),
																																																																																																										func() any {
																																																																																																											return alAnd(
																																																																																																												(xaoTypeExprPWith([]any{alSym("list"), []any{alSym("!i64-vec"), 4}}, nil, true) == nil),
																																																																																																												func() any {
																																																																																																													return alAnd(
																																																																																																														(xaoTypeExprPWith([]any{alSym("vec"), []any{alSym("!i64-vec"), 4}, 2}, nil, true) == nil),
																																																																																																														func() any {
																																																																																																															return alAnd(
																																																																																																																(xaoTypeExprPWith([]any{alSym("vec"), []any{alSym("!vec"), alSym("i64"), 4}, 2}, nil, true) == nil),
																																																																																																																func() any {
																																																																																																																	return alAnd(
																																																																																																																		(xaoTypeExprPWith([]any{alSym("or"), []any{alSym("!i64-vec"), 4}, alSym("str")}, nil, true) == nil),
																																																																																																																		func() any {
																																																																																																																			return alAnd(
																																																																																																																				(xaoTypeExprPWith([]any{alSym("pid"), []any{alSym("!u8-vec"), 16}}, nil, true) == nil),
																																																																																																																				func() any {
																																																																																																																					return alAnd(
																																																																																																																						(xaoValidLambdaFormP([]any{alSym("lambda"), []any{[]any{alSym("v"), []any{alSym("!i64-vec"), 4}}}, alSym("v")}) == nil),
																																																																																																																						func() any {
																																																																																																																							return alAnd(
																																																																																																																								(xaoValidLambdaFormP([]any{alSym("lambda"), []any{alSym("v")}, alSym("->"), []any{alSym("!i64-vec"), 4}, alSym("v")}) == nil),
																																																																																																																								func() any {
																																																																																																																									return alAnd(
																																																																																																																										xaoValidLambdaFormP(
																																																																																																																											[]any{
																																																																																																																												alSym("lambda"),
																																																																																																																												[]any{[]any{alSym("v"), []any{alSym("i64-vec"), 4}}},
																																																																																																																												alSym("->"),
																																																																																																																												[]any{alSym("i64-vec"), 4},
																																																																																																																												alSym("v"),
																																																																																																																											},
																																																																																																																										),
																																																																																																																										func() any {
																																																																																																																											return alAnd(
																																																																																																																												(xaoPureExprP(
																																																																																																																													[]any{
																																																																																																																														alSym("bind"),
																																																																																																																														[]any{[]any{alSym("v"), []any{alSym("!vec"), alSym("i64"), 4}}},
																																																																																																																														alSym("q"),
																																																																																																																														alSym("v"),
																																																																																																																													},
																																																																																																																												) == nil),
																																																																																																																												func() any {
																																																																																																																													return xaoPureExprP(
																																																																																																																														[]any{
																																																																																																																															alSym("bind"),
																																																																																																																															[]any{[]any{alSym("v"), []any{alSym("i64-vec"), 4}}},
																																																																																																																															alSym("q"),
																																																																																																																															alSym("v"),
																																																																																																																														},
																																																																																																																													)
																																																																																																																												},
																																																																																																																											)
																																																																																																																										},
																																																																																																																									)
																																																																																																																								},
																																																																																																																							)
																																																																																																																						},
																																																																																																																					)
																																																																																																																				},
																																																																																																																			)
																																																																																																																		},
																																																																																																																	)
																																																																																																																},
																																																																																																															)
																																																																																																														},
																																																																																																													)
																																																																																																												},
																																																																																																											)
																																																																																																										},
																																																																																																									)
																																																																																																								},
																																																																																																							)
																																																																																																						},
																																																																																																					)
																																																																																																				},
																																																																																																			)
																																																																																																		},
																																																																																																	)
																																																																																																},
																																																																																															)
																																																																																														},
																																																																																													)
																																																																																												},
																																																																																											)
																																																																																										},
																																																																																									)
																																																																																								},
																																																																																							)
																																																																																						},
																																																																																					)
																																																																																				},
																																																																																			)
																																																																																		},
																																																																																	)
																																																																																},
																																																																															)
																																																																														},
																																																																													)
																																																																												},
																																																																											)
																																																																										},
																																																																									)
																																																																								},
																																																																							)
																																																																						},
																																																																					)
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r3 := xaoStReport(
		"t9b-length-indexed-vecs",
		vlenOk,
		"length-indexed vec/!vec/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec validation and bounds enforced",
	)
	splitOk := alAnd(
		alEqual(xaoSplitRetRefinementWith([]any{alSym("i64-vec"), 4}, nil), alCons([]any{alSym("i64-vec"), 4}, nil)),
		func() any {
			return alAnd(
				alEqual(xaoSplitRetRefinementWith([]any{alSym("i64-vec"), []any{alSym("%f64"), "4.0"}}, nil), alCons([]any{alSym("i64-vec"), []any{alSym("%f64"), "4.0"}}, nil)),
				func() any {
					return alAnd(
						alEqual(xaoSplitRetRefinementWith([]any{alSym("!i64-vec"), 4}, nil), alCons([]any{alSym("!i64-vec"), 4}, nil)),
						func() any {
							return alAnd(
								alEqual(xaoSplitRetRefinementWith([]any{alSym("f64-vec"), 8}, nil), alCons([]any{alSym("f64-vec"), 8}, nil)),
								func() any {
									return alAnd(
										alEqual(xaoSplitRetRefinementWith([]any{alSym("!f64-vec"), 8}, nil), alCons([]any{alSym("!f64-vec"), 8}, nil)),
										func() any {
											return alAnd(
												alEqual(xaoSplitRetRefinementWith([]any{alSym("f32-vec"), 3}, nil), alCons([]any{alSym("f32-vec"), 3}, nil)),
												func() any {
													return alAnd(
														alEqual(xaoSplitRetRefinementWith([]any{alSym("i32-vec"), 2}, nil), alCons([]any{alSym("i32-vec"), 2}, nil)),
														func() any {
															return alAnd(
																alEqual(xaoSplitRetRefinementWith([]any{alSym("u8-vec"), 16}, nil), alCons([]any{alSym("u8-vec"), 16}, nil)),
																func() any {
																	return alAnd(
																		alEqual(xaoSplitRetRefinementWith([]any{alSym("!u8-vec"), 16}, nil), alCons([]any{alSym("!u8-vec"), 16}, nil)),
																		func() any {
																			return alAnd(
																				alEqual(xaoSplitRetRefinementWith([]any{alSym("vec"), alSym("i64"), 4}, nil), alCons([]any{alSym("vec"), alSym("i64"), 4}, nil)),
																				func() any {
																					return alAnd(
																						alEqual(xaoSplitRetRefinementWith([]any{alSym("!vec"), alSym("i64"), 4}, nil), alCons([]any{alSym("!vec"), alSym("i64"), 4}, nil)),
																						func() any {
																							return alAnd(
																								alEqual(xaoSplitRetRefinementWith(
																									[]any{
																										[]any{alSym("i64-vec"), 4},
																										[]any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0},
																									},
																									nil,
																								), alCons([]any{alSym("i64-vec"), 4}, []any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0})),
																								func() any {
																									return alAnd(
																										alEqual(xaoSplitRetRefinementWith(
																											[]any{
																												[]any{alSym("!i64-vec"), 4},
																												[]any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0},
																											},
																											nil,
																										), alCons([]any{alSym("!i64-vec"), 4}, []any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0})),
																										func() any {
																											return alAnd(
																												alEqual(xaoSplitRetRefinementWith(
																													[]any{
																														[]any{alSym("vec"), alSym("i64"), 4},
																														[]any{alSym(">"), []any{alSym("vec-len"), alSym("result")}, 0},
																													},
																													nil,
																												), alCons([]any{alSym("vec"), alSym("i64"), 4}, []any{alSym(">"), []any{alSym("vec-len"), alSym("result")}, 0})),
																												func() any {
																													return alAnd(
																														alEqual(xaoSplitRetRefinementWith(
																															[]any{alSym("i64-vec"), []any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0}},
																															nil,
																														), alCons(alSym("i64-vec"), []any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0})),
																														func() any {
																															return alAnd(
																																alEqual(xaoSplitRetRefinementWithEff([]any{alSym("router"), alSym("!e")}, nil, epE), alCons([]any{alSym("router"), alSym("!e")}, nil)),
																																func() any {
																																	return alAnd(
																																		alEqual(xaoSplitRetRefinementWithEff([]any{alSym("router"), alSym("!io")}, nil, nil), alCons([]any{alSym("router"), alSym("!io")}, nil)),
																																		func() any {
																																			return alAnd(
																																				alEqual(xaoSplitRetRefinementWithEff([]any{alSym("router"), []any{alSym("!io"), alSym("!e")}}, nil, epE), alCons([]any{alSym("router"), []any{alSym("!io"), alSym("!e")}}, nil)),
																																				func() any {
																																					return alAnd(
																																						alEqual(xaoSplitRetRefinementWithEff(
																																							[]any{
																																								[]any{alSym("router"), alSym("!e")},
																																								[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
																																							},
																																							nil,
																																							epE,
																																						), alCons([]any{alSym("router"), alSym("!e")}, []any{alSym("not"), []any{alSym("null"), alSym("result")}})),
																																						func() any {
																																							return alAnd(
																																								alEqual(xaoSplitRetRefinementWithEff([]any{alSym("pipe"), alSym("i64"), alSym("!e")}, nil, epE), alCons([]any{alSym("pipe"), alSym("i64"), alSym("!e")}, nil)),
																																								func() any {
																																									return alAnd(
																																										alEqual(xaoSplitRetRefinementWith([]any{alSym("option"), []any{alSym("i64-vec"), 4}}, nil), alCons([]any{alSym("option"), []any{alSym("i64-vec"), 4}}, nil)),
																																										func() any {
																																											return alAnd(
																																												alEqual(xaoSplitRetRefinementWithEff(
																																													[]any{alSym("option"), []any{alSym("router"), alSym("!e")}},
																																													nil,
																																													epE,
																																												), alCons([]any{alSym("option"), []any{alSym("router"), alSym("!e")}}, nil)),
																																												func() any {
																																													return alAnd(
																																														alEqual(xaoSplitRetRefinementWith(
																																															[]any{alSym("pid"), []any{alSym("or"), []any{alSym("i64-vec"), 4}, alSym("str")}},
																																															nil,
																																														), alCons([]any{alSym("pid"), []any{alSym("or"), []any{alSym("i64-vec"), 4}, alSym("str")}}, nil)),
																																														func() any {
																																															return alAnd(
																																																alEqual(xaoSplitRetRefinementWith(
																																																	[]any{alSym("list"), []any{alSym("or"), []any{alSym("vec"), alSym("i64"), 4}, alSym("str")}},
																																																	nil,
																																																), alCons([]any{alSym("list"), []any{alSym("or"), []any{alSym("vec"), alSym("i64"), 4}, alSym("str")}}, nil)),
																																																func() any {
																																																	return alAnd(
																																																		(xaoUserStructRetP([]any{alSym("i64-vec"), 4}) == nil),
																																																		func() any {
																																																			return alAnd(
																																																				(xaoUserStructRetP([]any{alSym("!i64-vec"), 4}) == nil),
																																																				func() any {
																																																					return alAnd(
																																																						(xaoUserStructRetP([]any{alSym("f64-vec"), 8}) == nil),
																																																						func() any {
																																																							return alAnd(
																																																								(xaoUserStructRetP([]any{alSym("!u8-vec"), 16}) == nil),
																																																								func() any {
																																																									return alAnd(
																																																										(xaoUserStructRetP([]any{alSym("vec"), alSym("i64"), 4}) == nil),
																																																										func() any {
																																																											return alAnd(
																																																												(xaoUserStructRetP([]any{alSym("!vec"), alSym("i64"), 4}) == nil),
																																																												func() any {
																																																													return alAnd(
																																																														(xaoUserStructRetP(
																																																															[]any{
																																																																[]any{alSym("i64-vec"), 4},
																																																																[]any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0},
																																																															},
																																																														) == nil),
																																																														func() any {
																																																															return alAnd(
																																																																xaoUserStructRetPWithEff([]any{alSym("router"), alSym("!e")}, nil, epE),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaoUserStructRetPWithEff([]any{alSym("pipe"), alSym("i64"), alSym("!e")}, nil, epE),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaoUserStructRetPWithEff(
																																																																					[]any{
																																																																						[]any{alSym("router"), alSym("!e")},
																																																																						[]any{alSym("not"), []any{alSym("null"), alSym("result")}},
																																																																					},
																																																																					nil,
																																																																					epE,
																																																																				),
																																																																				func() any {
																																																																					return ((!(alHead(xaoParseProgram("(def f ((v (i64-vec 4))) -> (i64-vec 4) (->> v))")) == nil)) &&
																																																																						(!(alHead(xaoParseProgram("(def f ((v (i64-vec 4))) -> ((i64-vec 4) (> (i64-vec-len result) 0)) (->> v))")) == nil)) &&
																																																																						(alHead(xaoParseProgram("(def f ((v (i64-vec 4))) -> ((i64-vec 4) (->>)) v)")) == nil) &&
																																																																						(alHead(xaoParseProgram("(def (f !e) ((r (Router !e))) -> ((Router !e) (->>)) !e r)")) == nil))
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r4 := xaoStReport(
		"t9b-ret-split-no-strip",
		splitOk,
		"-> (i64-vec 4) and -> (Router !e) preserved unsplit; true refinements and xao-user-struct-ret-p exact",
	)
	rtSrc := alCat("(struct (Router !e) (handler (fn (i64) i64 !e)))\n", "(defstruct (FixedBuf !e) (buf (i64-vec 4)) (cb (fn ((i64-vec 4)) (i64-vec 4) !e)))\n", "(data (Pipe a !e) (PNone) (PStep (f (fn (a) a !e))))\n", "(type (Handler !e) (fn (i64) i64 !e))\n", "(type Vec4 (i64-vec 4))\n", "(def (use-router !e) ((r (Router !e)) (h (Handler !e)) (n i64)) -> (Router !e) !e (progn (funcall h (fx+ 1 2)) r))\n", "(def use-router-io ((r (Router !io)) (p (Pipe i64 !io)) (n i64)) -> i64 !io (fx+ n 0))\n", "(def (use-pipe a !e) ((p (Pipe a !e)) (n i64)) -> (Pipe a !e) !e (let (((q (Pipe a !e)) p)) (progn (fx+ 2 3) q)))\n", "(def use-v4-ret ((v (i64-vec 4)) (n i64)) -> (i64-vec 4) (progn (fx+ n 0) v))\n", "(def use-v4 ((v (i64-vec 4)) (u (!vec i64 4)) (n i64) &rest (xs (list (u8-vec 16)))) -> ((i64-vec 4) (> (i64-vec-len result) 0)) (let (((tmp (!i64-vec 4)) (i64-vec-make 4 (fx+ n 0)))) (bind ((f (f64-vec 8))) (values (f64-vec-make 8 0.0)) (progn (funcall (lambda ((w (f32-vec 3))) -> (f32-vec 3) w) (f32-vec-make 3 0.0)) (fx* v 8) v))))\n")
	rtExp := alCat("(struct (router !e) (handler (fn (i64) i64 !e)))\n\n", "(defstruct (fixedbuf !e) (buf (i64-vec 4)) (cb (fn ((i64-vec 4)) (i64-vec 4) !e)))\n\n", "(data (pipe a !e) (pnone) (pstep (f (fn (a) a !e))))\n\n", "(type (handler !e) (fn (i64) i64 !e))\n\n", "(type vec4 (i64-vec 4))\n\n", "(def (use-router !e) ((r (router !e)) (h (handler !e)) (n i64)) -> (router !e) !e (progn (funcall h 3) r))\n\n", "(def use-router-io ((r (router !io)) (p (pipe i64 !io)) (n i64)) -> i64 !io n)\n\n", "(def (use-pipe a !e) ((p (pipe a !e)) (n i64)) -> (pipe a !e) !e (let (((q (pipe a !e)) p)) (progn 5 q)))\n\n", "(def use-v4-ret ((v (i64-vec 4)) (n i64)) -> (i64-vec 4) (progn n v))\n\n", "(def use-v4 ((v (i64-vec 4)) (u (!vec i64 4)) (n i64) &rest (xs (list (u8-vec 16)))) -> ((i64-vec 4) (> (i64-vec-len result) 0)) (let (((tmp (!i64-vec 4)) (i64-vec-make 4 n))) (bind ((f (f64-vec 8))) (values (f64-vec-make 8 0.0)) (progn (funcall (lambda ((w (f32-vec 3))) -> (f32-vec 3) w) (f32-vec-make 3 0.0)) (fx* v 8) v))))\n")
	rtP1 := xaoParseProgram(rtSrc)
	rtE2eOk := alAnd(
		alHead(rtP1),
		func() any {
			return func() any {
				of, _dc, rcnt, vcnt, _on, _nn := xaoOptimizeProgram(alTail(rtP1), laws, 4, 250)
				txt := xaoFormatOut(of)
				rtP2 := xaoParseProgram(txt)
				return alAnd(
					(rcnt == vcnt),
					func() any {
						return alAnd(
							(rcnt == 5),
							func() any {
								return alAnd(
									alEqual(txt, rtExp),
									func() any {
										return alAnd(alHead(rtP2), func() any { return alEqual(alTail(rtP2), of) })
									},
								)
							},
						)
					},
				)
			}()
		},
	)
	negOk := alAnd(
		xaoStCheckProg(
			"t9b-neg-bad-struct-hdr-cap",
			"(struct (Router !io) (h (fn (i64) i64 !io)))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
			[]any{
				[]any{
					alSym("struct"),
					[]any{alSym("router"), alSym("!io")},
					[]any{alSym("h"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!io")}},
				},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("n"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), alSym("n"), 0},
				},
			},
			laws,
		),
		func() any {
			return alAnd(
				xaoStCheckProg(
					"t9b-neg-bad-struct-undeclared-eff",
					"(struct (Router !e) (h (fn (i64) i64 !other)))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
					[]any{
						[]any{
							alSym("struct"),
							[]any{alSym("router"), alSym("!e")},
							[]any{alSym("h"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!other")}},
						},
						[]any{
							alSym("def"),
							alSym("f"),
							[]any{[]any{alSym("n"), alSym("i64")}},
							alSym("->"),
							alSym("i64"),
							[]any{alSym("fx+"), alSym("n"), 0},
						},
					},
					laws,
				),
				func() any {
					return alAnd(
						xaoStCheckProg(
							"t9b-neg-bad-data-undeclared-eff",
							"(data (Pipe a !e) (PNone) (PStep (f (fn (a) a !bad))))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
							[]any{
								[]any{
									alSym("data"),
									[]any{alSym("pipe"), alSym("a"), alSym("!e")},
									[]any{alSym("pnone")},
									[]any{
										alSym("pstep"),
										[]any{alSym("f"), []any{alSym("fn"), []any{alSym("a")}, alSym("a"), alSym("!bad")}},
									},
								},
								[]any{
									alSym("def"),
									alSym("f"),
									[]any{[]any{alSym("n"), alSym("i64")}},
									alSym("->"),
									alSym("i64"),
									[]any{alSym("fx+"), alSym("n"), 0},
								},
							},
							laws,
						),
						func() any {
							return alAnd(
								xaoStCheckProg(
									"t9b-neg-bad-type-undeclared-eff",
									"(type (Handler !e) (fn (i64) i64 !bad))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
									[]any{
										[]any{
											alSym("type"),
											[]any{alSym("handler"), alSym("!e")},
											[]any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!bad")},
										},
										[]any{
											alSym("def"),
											alSym("f"),
											[]any{[]any{alSym("n"), alSym("i64")}},
											alSym("->"),
											alSym("i64"),
											[]any{alSym("fx+"), alSym("n"), 0},
										},
									},
									laws,
								),
								func() any {
									return alAnd(
										xaoStCheckProg(
											"t9b-neg-use-arity-mismatch",
											"(struct (Router !e) (h (fn (i64) i64 !e)))\n(def f ((r (Router !io !fs)) (n i64)) -> i64 (fx+ n 0))\n",
											[]any{
												[]any{
													alSym("struct"),
													[]any{alSym("router"), alSym("!e")},
													[]any{alSym("h"), []any{alSym("fn"), []any{alSym("i64")}, alSym("i64"), alSym("!e")}},
												},
												[]any{
													alSym("def"),
													alSym("f"),
													[]any{
														[]any{alSym("r"), []any{alSym("router"), alSym("!io"), alSym("!fs")}},
														[]any{alSym("n"), alSym("i64")},
													},
													alSym("->"),
													alSym("i64"),
													[]any{alSym("fx+"), alSym("n"), 0},
												},
											},
											laws,
										),
										func() any {
											return alAnd(
												xaoStCheckProg(
													"t9b-neg-bad-vec-len-neg",
													"(def f ((v (i64-vec -1)) (n i64)) -> i64 (fx+ n 0))\n",
													[]any{
														[]any{
															alSym("def"),
															alSym("f"),
															[]any{[]any{alSym("v"), []any{alSym("i64-vec"), -1}}, []any{alSym("n"), alSym("i64")}},
															alSym("->"),
															alSym("i64"),
															[]any{alSym("fx+"), alSym("n"), 0},
														},
													},
													laws,
												),
												func() any {
													return alAnd(
														xaoStCheckProg(
															"t9b-neg-bad-vec-len-over",
															"(def f ((n i64)) -> (u8-vec 1048577) (fx+ n 0))\n",
															[]any{
																[]any{
																	alSym("def"),
																	alSym("f"),
																	[]any{[]any{alSym("n"), alSym("i64")}},
																	alSym("->"),
																	[]any{alSym("u8-vec"), 1048577},
																	[]any{alSym("fx+"), alSym("n"), 0},
																},
															},
															laws,
														),
														func() any {
															return alAnd(
																xaoStCheckProg(
																	"t9b-neg-nested-uniq-vec-len",
																	"(def f ((xs (list (!i64-vec 4))) (n i64)) -> i64 (fx+ n 0))\n",
																	[]any{
																		[]any{
																			alSym("def"),
																			alSym("f"),
																			[]any{
																				[]any{alSym("xs"), []any{alSym("list"), []any{alSym("!i64-vec"), 4}}},
																				[]any{alSym("n"), alSym("i64")},
																			},
																			alSym("->"),
																			alSym("i64"),
																			[]any{alSym("fx+"), alSym("n"), 0},
																		},
																	},
																	laws,
																),
																func() any {
																	return alAnd(
																		xaoStCheckProg(
																			"t9b-neg-ret-union-bad-vec-len",
																			"(def f ((n i64)) -> (pid (or (i64-vec -1) str)) (fx+ n 0))\n",
																			[]any{
																				[]any{
																					alSym("def"),
																					alSym("f"),
																					[]any{[]any{alSym("n"), alSym("i64")}},
																					alSym("->"),
																					[]any{alSym("pid"), []any{alSym("or"), []any{alSym("i64-vec"), -1}, alSym("str")}},
																					[]any{alSym("fx+"), alSym("n"), 0},
																				},
																			},
																			laws,
																		),
																		func() any {
																			return xaoStCheckProg(
																				"t9b-neg-ret-refined-bad-vec-len",
																				"(def f ((n i64)) -> ((i64-vec -1) (> (i64-vec-len result) 0)) (fx+ n 0))\n",
																				[]any{
																					[]any{
																						alSym("def"),
																						alSym("f"),
																						[]any{[]any{alSym("n"), alSym("i64")}},
																						alSym("->"),
																						[]any{
																							[]any{alSym("i64-vec"), -1},
																							[]any{alSym(">"), []any{alSym("i64-vec-len"), alSym("result")}, 0},
																						},
																						[]any{alSym("fx+"), alSym("n"), 0},
																					},
																				},
																				laws,
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r5 := xaoStReport(
		"t9b-e2e-roundtrip-and-negatives",
		alAnd(rtE2eOk, func() any { return negOk }),
		func() any { if (alTruthy(rtE2eOk) && alTruthy(negOk)) { return "end-to-end xao-parse-program round-trip preserved all T9B types and fail-closed negatives held" }; return alCat("e2e=", alStr(rtE2eOk), " neg=", alStr(negOk)) }(),
	)
	f1Ok := alAnd(
		xaoStCheckProg(
			"t9b-f1-reserved-def-t",
			"(def (f T) ((x T) (n i64)) -> i64 (fx+ n 0))\n",
			[]any{
				[]any{
					alSym("def"),
					[]any{alSym("f"), true},
					[]any{[]any{alSym("x"), true}, []any{alSym("n"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), alSym("n"), 0},
				},
			},
			laws,
		),
		func() any {
			return xaoStCheckProg(
				"t9b-f1-reserved-data-t",
				"(data (Pipe T !e) (PNone) (PStep (f (fn (T) T !e))))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
				[]any{
					[]any{
						alSym("data"),
						[]any{alSym("pipe"), true, alSym("!e")},
						[]any{alSym("pnone")},
						[]any{alSym("pstep"), []any{alSym("f"), []any{alSym("fn"), []any{true}, true, alSym("!e")}}},
					},
					[]any{
						alSym("def"),
						alSym("f"),
						[]any{[]any{alSym("n"), alSym("i64")}},
						alSym("->"),
						alSym("i64"),
						[]any{alSym("fx+"), alSym("n"), 0},
					},
				},
				laws,
			)
		},
	)
	f2Lean := xaoStT9bF2Cert(laws)
	f2Ok := alAnd(
		(alLen(f2Lean) > 0),
		func() any {
			return alAnd(
				xaoStrContainsP(f2Lean, "theorem opt_f_sound"),
				func() any {
					return alAnd(
						xaoStrContainsP(f2Lean, "law_fxmul_8_r_sound"),
						func() any {
							return alAnd(
								(!(alTruthy(xaoStrContainsP(f2Lean, "congrArg")))),
								func() any {
									return xaoStDeferKernelCheck("t9b-f2-lean-kernel-router-let", f2Lean, certs)
								},
							)
						},
					)
				},
			)
		},
	)
	f3Ok := alAnd(
		xaoStCheckProg(
			"t9b-f3-alias-val-slot-eff-reject",
			"(type (Wrap a) (ExtBox a))\n(def f ((x (Wrap !io)) (n i64)) -> i64 (fx+ n 0))\n",
			[]any{
				[]any{alSym("type"), []any{alSym("wrap"), alSym("a")}, []any{alSym("extbox"), alSym("a")}},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), []any{alSym("wrap"), alSym("!io")}}, []any{alSym("n"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), alSym("n"), 0},
				},
			},
			laws,
		),
		func() any {
			return alAnd(
				xaoStCheckProg(
					"t9b-f3-alias-unused-arg-reject",
					"(type (Phantom a) i64)\n(def f ((x (Phantom !io)) (n i64)) -> i64 (fx+ n 0))\n",
					[]any{
						[]any{alSym("type"), []any{alSym("phantom"), alSym("a")}, alSym("i64")},
						[]any{
							alSym("def"),
							alSym("f"),
							[]any{[]any{alSym("x"), []any{alSym("phantom"), alSym("!io")}}, []any{alSym("n"), alSym("i64")}},
							alSym("->"),
							alSym("i64"),
							[]any{alSym("fx+"), alSym("n"), 0},
						},
					},
					laws,
				),
				func() any {
					return alAnd(
						xaoStCheckProg(
							"t9b-f3-alias-unused-bad-vec-reject",
							"(type (Phantom a) i64)\n(def f ((x (Phantom (i64-vec -1))) (n i64)) -> i64 (fx+ n 0))\n",
							[]any{
								[]any{alSym("type"), []any{alSym("phantom"), alSym("a")}, alSym("i64")},
								[]any{
									alSym("def"),
									alSym("f"),
									[]any{
										[]any{alSym("x"), []any{alSym("phantom"), []any{alSym("i64-vec"), -1}}},
										[]any{alSym("n"), alSym("i64")},
									},
									alSym("->"),
									alSym("i64"),
									[]any{alSym("fx+"), alSym("n"), 0},
								},
							},
							laws,
						),
						func() any {
							return alAnd(
								xaoStCheckProg(
									"t9b-f3-alias-union-subst-reject",
									"(type (Opt a) (or a nil))\n(def f ((x (Opt nil)) (n i64)) -> i64 (fx+ n 0))\n",
									[]any{
										[]any{alSym("type"), []any{alSym("opt"), alSym("a")}, []any{alSym("or"), alSym("a"), nil}},
										[]any{
											alSym("def"),
											alSym("f"),
											[]any{[]any{alSym("x"), []any{alSym("opt"), nil}}, []any{alSym("n"), alSym("i64")}},
											alSym("->"),
											alSym("i64"),
											[]any{alSym("fx+"), alSym("n"), 0},
										},
									},
									laws,
								),
								func() any {
									return xaoStCheckProg(
										"t9b-f3-alias-union-uniq-reject",
										"(type (U a) (or a str))\n(def f ((x (U (!vec i64))) (n i64)) -> i64 (fx+ n 0))\n",
										[]any{
											[]any{
												alSym("type"),
												[]any{alSym("u"), alSym("a")},
												[]any{alSym("or"), alSym("a"), alSym("str")},
											},
											[]any{
												alSym("def"),
												alSym("f"),
												[]any{
													[]any{alSym("x"), []any{alSym("u"), []any{alSym("!vec"), alSym("i64")}}},
													[]any{alSym("n"), alSym("i64")},
												},
												alSym("->"),
												alSym("i64"),
												[]any{alSym("fx+"), alSym("n"), 0},
											},
										},
										laws,
									)
								},
							)
						},
					)
				},
			)
		},
	)
	f4ModPath := xaoPathJoin(tmpDir, "t9b_extmod.aln")
	_wF4 := writeFile(
		f4ModPath,
		alCat("(export Box Router)\n", "(struct (Box a) (v a))\n", "(struct (Router !e) (h (fn (i64) i64 !e)))\n", "(struct (Priv a) (p a))\n"),
	)
	f4ExtBadP := xaoParseProgram(alCat("(import t9b_extmod)\n", "(def bad-arity ((x (t9b_extmod/Box i64 str)) (n i64)) -> i64 (fx+ n 0))\n", "(def bad-eff ((r (t9b_extmod/Router i64)) (n i64)) -> i64 (fx+ n 0))\n", "(def bad-priv ((p (t9b_extmod/Priv i64)) (n i64)) -> i64 (fx+ n 0))\n", "(def good-use ((x (t9b_extmod/Box i64)) (r (Router !io)) (n i64)) -> i64 !io (fx+ n 0))\n"))
	f4ExtOk := alAnd(
		alHead(f4ExtBadP),
		func() any {
			return func() any {
				of, sv, _cr := xaoOptimizeProgramGuarded(alTail(f4ExtBadP), laws, 4, 250, nil, tmpDir)
				return ((alAt(sv, 1) == 1) &&
					alEqual(of, []any{
						[]any{alSym("import"), alSym("t9b_extmod")},
						[]any{
							alSym("def"),
							alSym("bad-arity"),
							[]any{
								[]any{alSym("x"), []any{alSym("t9b_extmod/box"), alSym("i64"), alSym("str")}},
								[]any{alSym("n"), alSym("i64")},
							},
							alSym("->"),
							alSym("i64"),
							[]any{alSym("fx+"), alSym("n"), 0},
						},
						[]any{
							alSym("def"),
							alSym("bad-eff"),
							[]any{
								[]any{alSym("r"), []any{alSym("t9b_extmod/router"), alSym("i64")}},
								[]any{alSym("n"), alSym("i64")},
							},
							alSym("->"),
							alSym("i64"),
							[]any{alSym("fx+"), alSym("n"), 0},
						},
						[]any{
							alSym("def"),
							alSym("bad-priv"),
							[]any{
								[]any{alSym("p"), []any{alSym("t9b_extmod/priv"), alSym("i64")}},
								[]any{alSym("n"), alSym("i64")},
							},
							alSym("->"),
							alSym("i64"),
							[]any{alSym("fx+"), alSym("n"), 0},
						},
						[]any{
							alSym("def"),
							alSym("good-use"),
							[]any{
								[]any{alSym("x"), []any{alSym("t9b_extmod/box"), alSym("i64")}},
								[]any{alSym("r"), []any{alSym("router"), alSym("!io")}},
								[]any{alSym("n"), alSym("i64")},
							},
							alSym("->"),
							alSym("i64"),
							alSym("!io"),
							alSym("n"),
						},
					}))
			}()
		},
	)
	f4WrapPath := xaoPathJoin(tmpDir, "t9b_wrapmod.aln")
	_wF4w := writeFile(
		f4WrapPath,
		alCat("(module t9b_wrapmod\n", "  (export SupNotice SupCtl WrapBox)\n", "  (type PrivId sym)\n", "  (type SupNotice (list (or sym PrivId)))\n", "  (type SupCtl (or sym (pid SupNotice)))\n", "  (struct (WrapBox a) (v a)))\n"),
	)
	f4WrapP := xaoParseProgram(alCat("(module client_mod\n", "  (import t9b_wrapmod :as sup)\n", "  (type WsSupCmd sup/SupCtl)\n", "  (type WsSupNotice sup/SupNotice)\n", "  (struct WsServer (sup (pid WsSupCmd)))\n", "  (def- step ((t-idx i64) (w !i64-vec)) -> i64-vec (progn (fx* t-idx 4) w))\n", "  (def bad-arity ((x (sup/WrapBox i64 str)) (n i64)) -> i64 (fx+ n 0))\n", "  (def bad-priv ((x sup/PrivId) (n i64)) -> i64 (fx+ n 0)))\n"))
	f4WrapOk := alAnd(
		alHead(f4WrapP),
		func() any {
			return func() any {
				of, sv, _cr := xaoOptimizeProgramGuarded(alTail(f4WrapP), laws, 4, 250, nil, tmpDir)
				return ((alAt(sv, 1) == 1) &&
					alEqual(of, []any{
						[]any{
							alSym("module"),
							alSym("client_mod"),
							[]any{alSym("import"), alSym("t9b_wrapmod"), alSym(":as"), alSym("sup")},
							[]any{alSym("type"), alSym("wssupcmd"), alSym("sup/supctl")},
							[]any{alSym("type"), alSym("wssupnotice"), alSym("sup/supnotice")},
							[]any{
								alSym("struct"),
								alSym("wsserver"),
								[]any{alSym("sup"), []any{alSym("pid"), alSym("wssupcmd")}},
							},
							[]any{
								alSym("def-"),
								alSym("step"),
								[]any{[]any{alSym("t-idx"), alSym("i64")}, []any{alSym("w"), alSym("!i64-vec")}},
								alSym("->"),
								alSym("i64-vec"),
								[]any{alSym("progn"), []any{alSym("fxshl"), alSym("t-idx"), 2}, alSym("w")},
							},
							[]any{
								alSym("def"),
								alSym("bad-arity"),
								[]any{
									[]any{alSym("x"), []any{alSym("sup/wrapbox"), alSym("i64"), alSym("str")}},
									[]any{alSym("n"), alSym("i64")},
								},
								alSym("->"),
								alSym("i64"),
								[]any{alSym("fx+"), alSym("n"), 0},
							},
							[]any{
								alSym("def"),
								alSym("bad-priv"),
								[]any{[]any{alSym("x"), alSym("sup/privid")}, []any{alSym("n"), alSym("i64")}},
								alSym("->"),
								alSym("i64"),
								[]any{alSym("fx+"), alSym("n"), 0},
							},
						},
					}))
			}()
		},
	)
	f4Ok := alAnd(
		f4ExtOk,
		func() any {
			return alAnd(
				f4WrapOk,
				func() any {
					return alAnd(
						xaoStCheckProg(
							"t9b-f4-infile-mod-arity-reject",
							"(module M (export Box) (struct (Box a) (v a)))\n(import M)\n(def bad ((x (M/Box i64 str)) (n i64)) -> i64 (fx+ n 0))\n(def ok ((x (M/Box i64)) (n i64)) -> i64 (fx+ n 0))\n",
							[]any{
								[]any{
									alSym("module"),
									alSym("m"),
									[]any{alSym("export"), alSym("box")},
									[]any{alSym("struct"), []any{alSym("box"), alSym("a")}, []any{alSym("v"), alSym("a")}},
								},
								[]any{alSym("import"), alSym("m")},
								[]any{
									alSym("def"),
									alSym("bad"),
									[]any{
										[]any{alSym("x"), []any{alSym("m/box"), alSym("i64"), alSym("str")}},
										[]any{alSym("n"), alSym("i64")},
									},
									alSym("->"),
									alSym("i64"),
									[]any{alSym("fx+"), alSym("n"), 0},
								},
								[]any{
									alSym("def"),
									alSym("ok"),
									[]any{[]any{alSym("x"), []any{alSym("m/box"), alSym("i64")}}, []any{alSym("n"), alSym("i64")}},
									alSym("->"),
									alSym("i64"),
									alSym("n"),
								},
							},
							laws,
						),
						func() any {
							return xaoStCheckProg(
								"t9b-f4-unknown-qual-reject",
								"(def bad ((x (Unknown/Box i64)) (n i64)) -> i64 (fx+ n 0))\n",
								[]any{
									[]any{
										alSym("def"),
										alSym("bad"),
										[]any{
											[]any{alSym("x"), []any{alSym("unknown/box"), alSym("i64")}},
											[]any{alSym("n"), alSym("i64")},
										},
										alSym("->"),
										alSym("i64"),
										[]any{alSym("fx+"), alSym("n"), 0},
									},
								},
								laws,
							)
						},
					)
				},
			)
		},
	)
	f5Ok := alAnd(
		xaoStCheckProg(
			"t9b-f5-float-len-no-split",
			"(def f ((x i64)) -> (i64-vec 4.0) (fx+ x 0))\n",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					[]any{alSym("i64-vec"), []any{alSym("%f64"), "4.0"}},
					[]any{alSym("fx+"), alSym("x"), 0},
				},
			},
			laws,
		),
		func() any {
			return xaoStCheckProg(
				"t9b-f5-float-ref-no-split",
				"(def f ((x i64)) -> (i64 4.0) (fx+ x 0))\n",
				[]any{
					[]any{
						alSym("def"),
						alSym("f"),
						[]any{[]any{alSym("x"), alSym("i64")}},
						alSym("->"),
						[]any{alSym("i64"), []any{alSym("%f64"), "4.0"}},
						[]any{alSym("fx+"), alSym("x"), 0},
					},
				},
				laws,
			)
		},
	)
	f6Ok := xaoStCheckProg(
		"t9b-f6-nested-alias-cycle-restore",
		"(type (Box a) (list a))\n(struct Grid (rows (Box (Box i64))))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
		[]any{
			[]any{alSym("type"), []any{alSym("box"), alSym("a")}, []any{alSym("list"), alSym("a")}},
			[]any{
				alSym("struct"),
				alSym("grid"),
				[]any{alSym("rows"), []any{alSym("box"), []any{alSym("box"), alSym("i64")}}},
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				alSym("n"),
			},
		},
		laws,
	)
	f7Ok := alAnd(
		xaoStCheckProg(
			"t9b-f7-legacy-nil-field-ok",
			"(data Choice (One (x nil)) (Two))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
			[]any{
				[]any{
					alSym("data"),
					alSym("choice"),
					[]any{alSym("one"), []any{alSym("x"), nil}},
					[]any{alSym("two")},
				},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("n"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("n"),
				},
			},
			laws,
		),
		func() any {
			return alAnd(
				xaoStCheckProg(
					"t9b-f7-unique-struct-field-reject",
					"(struct S (v (!vec i64)))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
					[]any{
						[]any{alSym("struct"), alSym("s"), []any{alSym("v"), []any{alSym("!vec"), alSym("i64")}}},
						[]any{
							alSym("def"),
							alSym("f"),
							[]any{[]any{alSym("n"), alSym("i64")}},
							alSym("->"),
							alSym("i64"),
							[]any{alSym("fx+"), alSym("n"), 0},
						},
					},
					laws,
				),
				func() any {
					return alAnd(
						xaoStCheckProg(
							"t9b-f7-dup-decl-reject",
							"(struct S (x i64))\n(struct S (y str))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
							[]any{
								[]any{alSym("struct"), alSym("s"), []any{alSym("x"), alSym("i64")}},
								[]any{alSym("struct"), alSym("s"), []any{alSym("y"), alSym("str")}},
								[]any{
									alSym("def"),
									alSym("f"),
									[]any{[]any{alSym("n"), alSym("i64")}},
									alSym("->"),
									alSym("i64"),
									[]any{alSym("fx+"), alSym("n"), 0},
								},
							},
							laws,
						),
						func() any {
							return alAnd(
								xaoStCheckProg(
									"t9b-f7-dup-field-reject",
									"(struct S (x i64) (x str))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
									[]any{
										[]any{
											alSym("struct"),
											alSym("s"),
											[]any{alSym("x"), alSym("i64")},
											[]any{alSym("x"), alSym("str")},
										},
										[]any{
											alSym("def"),
											alSym("f"),
											[]any{[]any{alSym("n"), alSym("i64")}},
											alSym("->"),
											alSym("i64"),
											[]any{alSym("fx+"), alSym("n"), 0},
										},
									},
									laws,
								),
								func() any {
									return xaoStCheckProg(
										"t9b-f7-dup-variant-reject",
										"(data D (A) (A))\n(def f ((n i64)) -> i64 (fx+ n 0))\n",
										[]any{
											[]any{alSym("data"), alSym("d"), []any{alSym("a")}, []any{alSym("a")}},
											[]any{
												alSym("def"),
												alSym("f"),
												[]any{[]any{alSym("n"), alSym("i64")}},
												alSym("->"),
												alSym("i64"),
												[]any{alSym("fx+"), alSym("n"), 0},
											},
										},
										laws,
									)
								},
							)
						},
					)
				},
			)
		},
	)
	f8Ok := xaoStCheckProg(
		"t9b-f8-user-fn-i64-vec-ret-split",
		"(def i64-vec ((k i64)) -> bool nil)\n(def f ((x any) (n i64)) -> (list (or (i64-vec 4) (futurep x))) (list (fx+ n 0)))\n",
		[]any{
			[]any{
				alSym("def"),
				alSym("i64-vec"),
				[]any{[]any{alSym("k"), alSym("i64")}},
				alSym("->"),
				alSym("bool"),
				nil,
			},
			[]any{
				alSym("def"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("any")}, []any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{
					alSym("list"),
					[]any{alSym("or"), []any{alSym("i64-vec"), 4}, []any{alSym("futurep"), alSym("x")}},
				},
				[]any{alSym("list"), alSym("n")},
			},
		},
		laws,
	)
	r6 := xaoStReport(
		"t9b-adversarial-regressions-f1-f8",
		alAnd(
			f1Ok,
			func() any {
				return alAnd(
					f2Ok,
					func() any {
						return alAnd(
							f3Ok,
							func() any {
								return alAnd(
									f4Ok,
									func() any {
										return alAnd(
											f5Ok,
											func() any {
												return alAnd(f6Ok, func() any { return alAnd(f7Ok, func() any { return f8Ok }) })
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
			if (alTruthy(f1Ok) &&
				alTruthy(f2Ok) &&
				alTruthy(f3Ok) &&
				alTruthy(f4Ok) &&
				alTruthy(f5Ok) &&
				alTruthy(f6Ok) &&
				alTruthy(f7Ok) &&
				alTruthy(f8Ok)) {
				return "all 8 adversarial review findings (F1..F8) verified including live Lean 4 kernel check"
			} else {
				return alCat("f1=", alStr(f1Ok), " f2=", alStr(f2Ok), " f3=", alStr(f3Ok), " f4=", alStr(f4Ok), " f5=", alStr(f5Ok), " f6=", alStr(f6Ok), " f7=", alStr(f7Ok), " f8=", alStr(f8Ok))
			}
		}(),
	)
	return alAnd(
		r1,
		func() any {
			return alAnd(
				r2,
				func() any {
					return alAnd(
						r3,
						func() any {
							return alAnd(r4, func() any { return alAnd(r5, func() any { return r6 }) })
						},
					)
				},
			)
		},
	)
}

// Self-test Wave-T9C trait support: constrained generic `(tyvar TraitName)` headers, verbatim `(trait ...)` and impl
// wrapper preservation, impl member optimization, fail-closed malformed constraints, and sequential/parallel parity.
// !caps: (!io !fs-ro !try)
func xaoStTestT9c(laws any, tmpDir any) any {
	emptySym := alSym("")
	hdrOk := alAnd(
		xaoFnHdrValidP([]any{alSym("max-of"), []any{alSym("a"), alSym("ord")}}),
		func() any {
			return alAnd(
				alEqual(xaoFnHdrName(
					[]any{
						alSym("max-of"),
						[]any{alSym("a"), alSym("ord")},
						[]any{alSym("b"), alSym("show")},
						alSym("!e"),
					},
				), alSym("max-of")),
				func() any {
					return alAnd(
						alEqual(xaoFnHdrTparams(
							[]any{
								alSym("max-of"),
								[]any{alSym("a"), alSym("ord")},
								[]any{alSym("b"), alSym("show")},
								alSym("!e"),
							},
						), []any{alSym("a"), alSym("b")}),
						func() any {
							return alAnd(
								alEqual(xaoFnHdrEparams(
									[]any{
										alSym("max-of"),
										[]any{alSym("a"), alSym("ord")},
										[]any{alSym("b"), alSym("show")},
										alSym("!e"),
									},
								), []any{alSym("!e")}),
								func() any {
									return alAnd(
										alHas(xaoTparamsSet(
											xaoFnHdrTparams(
												[]any{
													alSym("max-of"),
													[]any{alSym("a"), alSym("ord")},
													[]any{alSym("b"), alSym("show")},
													alSym("!e"),
												},
											),
											map[any]any{},
										), "a"),
										func() any {
											return alAnd(
												alHas(xaoTparamsSet(
													xaoFnHdrTparams(
														[]any{
															alSym("max-of"),
															[]any{alSym("a"), alSym("ord")},
															[]any{alSym("b"), alSym("show")},
															alSym("!e"),
														},
													),
													map[any]any{},
												), "b"),
												func() any {
													return alAnd(
														xaoFnHdrValidP([]any{alSym("mix"), alSym("a"), []any{alSym("b"), alSym("ord")}, alSym("!e")}),
														func() any {
															return alAnd(
																alEqual(xaoFnHdrTparams([]any{alSym("mix"), alSym("a"), []any{alSym("b"), alSym("ord")}, alSym("!e")}), []any{alSym("a"), alSym("b")}),
																func() any {
																	return alAnd(
																		alEqual(xaoFnHdrEparams([]any{alSym("mix"), alSym("a"), []any{alSym("b"), alSym("ord")}, alSym("!e")}), []any{alSym("!e")}),
																		func() any {
																			return alAnd(
																				xaoFnHdrValidP([]any{alSym("rel"), []any{alSym("a"), alSym("eq"), alSym("ord")}}),
																				func() any {
																					return (alEqual(xaoFnHdrName([]any{alSym("rel"), []any{alSym("a"), alSym("eq"), alSym("ord")}, alSym("!e")}), alSym("rel")) &&
																						alEqual(xaoFnHdrTparams([]any{alSym("rel"), []any{alSym("a"), alSym("eq"), alSym("ord")}, alSym("!e")}), []any{alSym("a")}) &&
																						alEqual(xaoFnHdrEparams([]any{alSym("rel"), []any{alSym("a"), alSym("eq"), alSym("ord")}, alSym("!e")}), []any{alSym("!e")}) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("ord"), alSym("ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("ord"), alSym("i64")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("ord"), 7}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("i64")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("str")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("bool")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("vec")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("map")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("fn")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("type")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), nil}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), "Ord"}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), 7}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{[]any{alSym("a")}, alSym("ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("!e"), alSym("ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("!e")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{true, alSym("ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("i64"), alSym("ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a/b"), alSym("ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("m/Ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{emptySym, alSym("ord")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), emptySym}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("ord")}, []any{alSym("a"), alSym("show")}}) == nil) &&
																						(xaoFnHdrValidP([]any{alSym("f"), []any{alSym("a"), alSym("ord")}, alSym("a")}) == nil))
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	r1 := xaoStReport(
		"t9c-constrained-generic-headers",
		hdrOk,
		"(tyvar TraitName) binders accepted and typed as value type params; builtin trait names, wrong arity, non-symbols, ! binders, '/' names and duplicates rejected",
	)
	r2 := xaoStCheckProg(
		"t9c-trait-roundtrip",
		alCat("(trait (Ord a) (cmp ((x a) (y a)) -> i64 (ensures (fx>= 1 0))) (eqv ((x a) (y a)) -> bool))\n", "(def plain ((n i64)) -> i64 (fx+ n 0))\n"),
		[]any{
			[]any{
				alSym("trait"),
				[]any{alSym("ord"), alSym("a")},
				[]any{
					alSym("cmp"),
					[]any{[]any{alSym("x"), alSym("a")}, []any{alSym("y"), alSym("a")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("ensures"), []any{alSym("fx>="), 1, 0}},
				},
				[]any{
					alSym("eqv"),
					[]any{[]any{alSym("x"), alSym("a")}, []any{alSym("y"), alSym("a")}},
					alSym("->"),
					alSym("bool"),
				},
			},
			[]any{
				alSym("def"),
				alSym("plain"),
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				alSym("n"),
			},
		},
		laws,
	)
	r3 := xaoStCheckProg(
		"t9c-impl-members-optimized",
		alCat("(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x 0))", " (def eqv ((x i64) (y i64)) -> bool (fx= (fx+ x 0) y)))\n"),
		[]any{
			[]any{
				alSym("impl"),
				[]any{alSym("ord"), alSym("i64")},
				[]any{
					alSym("def"),
					alSym("cmp"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("x"),
				},
				[]any{
					alSym("def"),
					alSym("eqv"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("bool"),
					[]any{alSym("fx="), alSym("x"), alSym("y")},
				},
			},
		},
		laws,
	)
	r4 := xaoStCheckProg(
		"t9c-impl-malformed-passthrough",
		alCat("(impl (Ord) (def c1 ((x i64)) -> i64 (fx+ x 0)))\n", "(impl (i64 i64) (def c2 ((x i64)) -> i64 (fx+ x 0)))\n", "(impl (Ord i64 Extra) (def c3 ((x i64)) -> i64 (fx+ x 0)))\n", "(impl (Ord i64) \"doc\" (def c4 ((x i64)) -> i64 (fx+ x 0)))\n"),
		[]any{
			[]any{
				alSym("impl"),
				[]any{alSym("ord")},
				[]any{
					alSym("def"),
					alSym("c1"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), alSym("x"), 0},
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("i64"), alSym("i64")},
				[]any{
					alSym("def"),
					alSym("c2"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), alSym("x"), 0},
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("ord"), alSym("i64"), alSym("extra")},
				[]any{
					alSym("def"),
					alSym("c3"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), alSym("x"), 0},
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("ord"), alSym("i64")},
				"doc",
				[]any{
					alSym("def"),
					alSym("c4"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("x"),
				},
			},
		},
		laws,
	)
	r5 := xaoStCheckProg(
		"t9c-constrained-generic-body-optimized",
		"(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (n i64)) -> a (progn (fx* n 8) x))\n",
		[]any{
			[]any{
				alSym("def"),
				[]any{
					alSym("max-of"),
					[]any{alSym("a"), alSym("ord")},
					[]any{alSym("b"), alSym("show")},
					alSym("!e"),
				},
				[]any{
					[]any{alSym("x"), alSym("a")},
					[]any{alSym("y"), alSym("a")},
					[]any{alSym("n"), alSym("i64")},
				},
				alSym("->"),
				alSym("a"),
				[]any{alSym("progn"), []any{alSym("fxshl"), alSym("n"), 3}, alSym("x")},
			},
		},
		laws,
	)
	r6 := xaoStCheckProg(
		"t9c-malformed-constraint-kept",
		alCat("(def (bad-ty (a i64)) ((n i64)) -> i64 (fx+ n 0))\n", "(def (bad-dup-tr (a Ord Ord)) ((n i64)) -> i64 (fx+ n 0))\n", "(def (bad-dup (a Ord) (a Show)) ((n i64)) -> i64 (fx+ n 0))\n"),
		[]any{
			[]any{
				alSym("def"),
				[]any{alSym("bad-ty"), []any{alSym("a"), alSym("i64")}},
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("n"), 0},
			},
			[]any{
				alSym("def"),
				[]any{alSym("bad-dup-tr"), []any{alSym("a"), alSym("ord"), alSym("ord")}},
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("n"), 0},
			},
			[]any{
				alSym("def"),
				[]any{alSym("bad-dup"), []any{alSym("a"), alSym("ord")}, []any{alSym("a"), alSym("show")}},
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("n"), 0},
			},
		},
		laws,
	)
	r6b := xaoStCheckProg(
		"w10-t9c-multi-constraint-shadow-and-opt",
		alCat("(trait (Eq a) (same ((x a) (y a)) -> bool))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Eq i64) (def same ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "(def (fx+ (a Eq Ord)) ((x a) (y a)) -> i64 (if (same x y) (fx* 50 2) (cmp x y)))\n", "(def caller ((x i64)) -> i64 (fx+ x 0))\n"),
		[]any{
			[]any{
				alSym("trait"),
				[]any{alSym("eq"), alSym("a")},
				[]any{
					alSym("same"),
					[]any{[]any{alSym("x"), alSym("a")}, []any{alSym("y"), alSym("a")}},
					alSym("->"),
					alSym("bool"),
				},
			},
			[]any{
				alSym("trait"),
				[]any{alSym("ord"), alSym("a")},
				[]any{
					alSym("cmp"),
					[]any{[]any{alSym("x"), alSym("a")}, []any{alSym("y"), alSym("a")}},
					alSym("->"),
					alSym("i64"),
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("eq"), alSym("i64")},
				[]any{
					alSym("def"),
					alSym("same"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("bool"),
					[]any{alSym("="), alSym("x"), alSym("y")},
				},
			},
			[]any{
				alSym("impl"),
				[]any{alSym("ord"), alSym("i64")},
				[]any{
					alSym("def"),
					alSym("cmp"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("-"), alSym("x"), alSym("y")},
				},
			},
			[]any{
				alSym("def"),
				[]any{alSym("fx+"), []any{alSym("a"), alSym("eq"), alSym("ord")}},
				[]any{[]any{alSym("x"), alSym("a")}, []any{alSym("y"), alSym("a")}},
				alSym("->"),
				alSym("i64"),
				[]any{
					alSym("if"),
					[]any{alSym("same"), alSym("x"), alSym("y")},
					100,
					[]any{alSym("cmp"), alSym("x"), alSym("y")},
				},
			},
			[]any{
				alSym("def"),
				alSym("caller"),
				[]any{[]any{alSym("x"), alSym("i64")}},
				alSym("->"),
				alSym("i64"),
				[]any{alSym("fx+"), alSym("x"), 0},
			},
		},
		laws,
	)
	mgSrc := alCat("(defmacro twice (e) (list 'fx+ e e))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (twice (fx+ x 0)))", " (def eqv ((x i64) (y i64)) -> bool (fx= (fx+ x 0) y)))\n", "(def plain ((n i64)) -> i64 (fx+ n 0))\n")
	mgP := xaoParseProgram(mgSrc)
	mgOk := alAnd(
		alHead(mgP),
		func() any {
			return func() any {
				mgOf, mgSv, _mgCr := xaoOptimizeProgramGuarded(alTail(mgP), laws, 4, 250, nil, tmpDir)
				return (alEqual(mgOf, []any{
						[]any{
							alSym("defmacro"),
							alSym("twice"),
							[]any{alSym("e")},
							[]any{alSym("list"), []any{alSym("quote"), alSym("fx+")}, alSym("e"), alSym("e")},
						},
						[]any{
							alSym("trait"),
							[]any{alSym("ord"), alSym("a")},
							[]any{
								alSym("cmp"),
								[]any{[]any{alSym("x"), alSym("a")}, []any{alSym("y"), alSym("a")}},
								alSym("->"),
								alSym("i64"),
							},
						},
						[]any{
							alSym("impl"),
							[]any{alSym("ord"), alSym("i64")},
							[]any{
								alSym("def"),
								alSym("cmp"),
								[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
								alSym("->"),
								alSym("i64"),
								[]any{alSym("twice"), []any{alSym("fx+"), alSym("x"), 0}},
							},
							[]any{
								alSym("def"),
								alSym("eqv"),
								[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
								alSym("->"),
								alSym("bool"),
								[]any{alSym("fx="), alSym("x"), alSym("y")},
							},
						},
						[]any{
							alSym("def"),
							alSym("plain"),
							[]any{[]any{alSym("n"), alSym("i64")}},
							alSym("->"),
							alSym("i64"),
							alSym("n"),
						},
					}) &&
					(alAt(mgSv, 0) == 3) &&
					(alAt(mgSv, 1) == 2))
			}()
		},
	)
	r7 := xaoStReport(
		"t9c-macro-guard-impl-member",
		mgOk,
		"trait/impl keep the file out of strict mode; the macro-calling impl member is restored verbatim, defuns=3 rewritten=2",
	)
	parSrc := alCat("(trait (Ord a) (cmp ((x a) (y a)) -> i64) (eqv ((x a) (y a)) -> bool))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- (fx+ x y) y))", " (def eqv ((x i64) (y i64)) -> bool (fx= (fx+ x 0) y)))\n", "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (fx+ 1 2)))\n", "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (n i64)) -> a (progn (fx* n 8) x))\n", "(def q0 ((x i64)) -> i64 (fx+ x 0))\n", "(def q1 ((x i64)) -> i64 (fx* x 8))\n", "(def q2 ((x i64)) -> i64 (fx- x x))\n", "(def q3 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n", "(def q4 ((x i64)) -> i64 (fx+ (fx* 3 4) (fx- 10 5)))\n", "(def q5 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n")
	parP := xaoParseLisp(parSrc)
	parOk := alAnd(
		alHead(parP),
		func() any {
			return func() any {
				pf := alTail(parP)
				imp := xaoFindImpureDefuns(pf)
				sh := xaoCollectTopShadow(pf, map[any]any{})
				bmap := xaoBuiltinLawNamesMap()
				parOf, parSv, parCr := xaoOptimizeProgramCert(pf, laws, 4, 250)
				seqOf, seqCnt, seqCr := xaoOptProgramSeqLoop(pf, laws, 4, 250, imp, sh, true, bmap, nil, nil, nil, 0, 0, 0)
				ncOf, _ncD, ncRc, ncVc, ncOn, ncNn := xaoOptimizeProgram(pf, laws, 4, 250)
				leanPar := xaoEmitLeanProofText(parCr, laws)
				leanSeq := xaoEmitLeanProofText(seqCr, laws)
				return alAnd(
					alEqual(parOf, seqOf),
					func() any {
						return alAnd(
							(alAt(parSv, 0) == alAt(seqCnt, 0)),
							func() any {
								return alAnd(
									(alAt(parSv, 1) == alAt(seqCnt, 1)),
									func() any {
										return alAnd(
											(alAt(parSv, 2) == alAt(seqCnt, 2)),
											func() any {
												return alAnd(
													alEqual(leanPar, leanSeq),
													func() any {
														return alAnd(
															(alAt(parSv, 0) == 10),
															func() any {
																return alAnd(
																	(alAt(parSv, 1) == 9),
																	func() any {
																		return alAnd(
																			(alAt(parSv, 2) == 9),
																			func() any {
																				return alAnd(
																					xaoStrContainsP(leanPar, "theorem opt_cmp_sound "),
																					func() any {
																						return alAnd(
																							xaoStrContainsP(leanPar, "theorem opt_cmp_sound_1 "),
																							func() any {
																								return alAnd(
																									xaoStrContainsP(leanPar, "theorem opt_eqv_sound "),
																									func() any {
																										return (alEqual(nth(0, parOf), nth(0, pf)) &&
																											(ncRc == 10) &&
																											(ncVc == 10) &&
																											(ncNn < ncOn) &&
																											alEqual(nth(3, ncOf), []any{
																												alSym("def"),
																												[]any{
																													alSym("max-of"),
																													[]any{alSym("a"), alSym("ord")},
																													[]any{alSym("b"), alSym("show")},
																													alSym("!e"),
																												},
																												[]any{
																													[]any{alSym("x"), alSym("a")},
																													[]any{alSym("y"), alSym("a")},
																													[]any{alSym("n"), alSym("i64")},
																												},
																												alSym("->"),
																												alSym("a"),
																												[]any{alSym("progn"), []any{alSym("fxshl"), alSym("n"), 3}, alSym("x")},
																											}))
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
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
	r8 := xaoStReport(
		"t9c-trait-impl-parallel-parity",
		parOk,
		"10 top-forms (trait + 2 impls + constrained generic) pmap-vec AST, count & Lean4 cert exact parity, defuns=10 certified=9 uncertified-rewritten=10",
	)
	return alAnd(
		r1,
		func() any {
			return alAnd(
				r2,
				func() any {
					return alAnd(
						r3,
						func() any {
							return alAnd(
								r4,
								func() any {
									return alAnd(
										r5,
										func() any {
											return alAnd(
												r6,
												func() any {
													return alAnd(r6b, func() any { return alAnd(r7, func() any { return r8 }) })
												},
											)
										},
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

// R29 adversarial soundness regressions: quote arity, lambda totality, module/import visibility, case catch-all, and cert float arith.
// !caps: (!io !fs !try)
func xaoStTestR29Soundness(laws any, tmpDir any) any {
	_wext := writeFile(
		xaoPathJoin(tmpDir, "r29ext.aln"),
		"(module r29ext (export pub) (def pub () 1) (def priv () 2))\n",
	)
	okQ2 := xaoStKeptGuarded("r29-quote-2arg-kept", "(def f () (if (quote 1 2) 1 1))", tmpDir, laws)
	okQ0 := xaoStKeptGuarded("r29-quote-0arg-kept", "(def f () (if (quote) 1 1))", tmpDir, laws)
	okLamTot := (xaoTotalExprP(
		[]any{alSym("lambda"), []any{alSym("x")}, alSym("unbound-r29")},
		map[any]any{},
		map[any]any{},
	) == nil)
	okLamVer := (xaoVerifyRewrite(
		[]any{alSym("if"), []any{alSym("lambda"), []any{alSym("x")}, alSym("unbound-r29")}, 1, 1},
		1,
		[]any{
			[]any{
				[]any{alSym("if"), []any{alSym("lambda"), []any{alSym("x")}, alSym("unbound-r29")}, 1, 1},
				1,
				alSym("if-same"),
				alSym("fwd"),
			},
		},
		laws,
	) == nil)
	okModPriv := xaoStKeptGuarded(
		"r29-mod-private-kept",
		"(module m (export a) (def a () 1) (def secret () 2)) (def f () (if m/secret 1 1))",
		tmpDir,
		laws,
	)
	okExtAs := xaoStKeptGuarded(
		"r29-ext-alias-kept",
		"(import r29ext :as em) (def f () (if r29ext/priv 1 1)) (def g () (if r29ext/pub 1 1))",
		tmpDir,
		laws,
	)
	okImpOrd := xaoStKeptGuarded(
		"r29-forward-import-kept",
		"(module m (export a) (def a () 1)) (def f () (if a 1 1)) (import m)",
		tmpDir,
		laws,
	)
	okNoExp := xaoStKeptGuarded(
		"r29-no-export-mod-kept",
		"(module m (def secret () 2)) (import m) (def f () (if secret 1 1))",
		tmpDir,
		laws,
	)
	okCaseNi := alAnd(
		xaoExprMayBeNonIntP(
			[]any{alSym("case"), alSym("x"), []any{1, 5}, []any{alSym("otherwise"), 6}},
			map[any]any{},
			alPut(map[any]any{}, alSym("x"), alSym("fix")),
		),
		func() any {
			return (!(alTruthy(xaoExprMayBeNonIntP(
				[]any{alSym("case"), alSym("x"), []any{1, 5}, []any{true, 6}},
				map[any]any{},
				alPut(map[any]any{}, alSym("x"), alSym("fix")),
			))))
		},
	)
	okCertFl := ((xaoCertInferPred(
			[]any{alSym("+"), alSym("a"), alSym("b")},
			alPut(alPut(map[any]any{}, alSym("a"), alSym("total")), alSym("b"), alSym("total")),
			map[any]any{},
		) == nil) &&
		alEq(xaoCertInferPred(
			[]any{alSym("+"), alSym("a"), alSym("b")},
			alPut(alPut(map[any]any{}, alSym("a"), alSym("int")), alSym("b"), alSym("int")),
			map[any]any{},
		), alSym("int")) &&
		alEq(xaoCertInferPred(
			[]any{alSym("+"), alSym("a"), alSym("b")},
			alPut(alPut(map[any]any{}, alSym("a"), alSym("tint")), alSym("b"), alSym("tint")),
			map[any]any{},
		), alSym("tint")))
	okExtra := xaoStReport(
		"r29-totality-case-cert-guards",
		alAnd(
			okLamTot,
			func() any {
				return alAnd(okLamVer, func() any { return alAnd(okCaseNi, func() any { return okCertFl }) })
			},
		),
		"lambda totality/verifier, case otherwise vs t non-int, and cert float + guard verified",
	)
	return alAnd(
		okQ2,
		func() any {
			return alAnd(
				okQ0,
				func() any {
					return alAnd(
						okModPriv,
						func() any {
							return alAnd(
								okExtAs,
								func() any {
									return alAnd(okImpOrd, func() any { return alAnd(okNoExp, func() any { return okExtra }) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Execute the full internal optimizer self-test suite inside a pre-validated private scratch directory. The Lean chain
// (rule module build plus the kernel checks of three precomputed certificates) runs in the background while the
// in-process tests run, and its checks are reported after them.
// !caps: (!io !fs !exec !actors !try)
func xaoRunSelfTestIn(tmpDir any) any {
	t0 := sysTimeNs()
	laws := xaoBuiltinLaws()
	certs := xaoStKernelCerts(laws, tmpDir)
	chain := xaoStStartLeanChain(tmpDir, certs)
	allOk := xaoAllPass(
		xaoStCheckProg(
			"greedy-trap-factor",
			"(def f ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{
						[]any{alSym("a"), alSym("i64")},
						[]any{alSym("b"), alSym("i64")},
						[]any{alSym("c"), alSym("i64")},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("*"), alSym("a"), []any{alSym("+"), alSym("b"), alSym("c")}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"greedy-trap-cancel-r",
			"(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) y))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("x"),
				},
			},
			laws,
		),
		xaoStCheckProg(
			"greedy-trap-cancel-comm",
			"(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) x))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("y"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					alSym("y"),
				},
			},
			laws,
		),
		xaoStCheckOpt(
			"strength-reduce-8",
			[]any{alSym("fx*"), alSym("x"), 8},
			[]any{alSym("fxshl"), alSym("x"), 3},
			laws,
		),
		xaoStCheckOpt(
			"strength-reduce-4-l",
			[]any{alSym("fx*"), 4, alSym("x")},
			[]any{alSym("fxshl"), alSym("x"), 2},
			laws,
		),
		xaoStCheckOpt(
			"dead-branch-same",
			[]any{
				alSym("let"),
				[]any{[]any{alSym("c"), 1}},
				[]any{
					alSym("if"),
					alSym("c"),
					[]any{alSym("+"), alSym("a"), alSym("b")},
					[]any{alSym("+"), alSym("a"), alSym("b")},
				},
			},
			[]any{alSym("let"), []any{[]any{alSym("c"), 1}}, []any{alSym("+"), alSym("a"), alSym("b")}},
			laws,
		),
		xaoStCheckOpt(
			"dead-branch-const",
			[]any{alSym("if"), true, 1, []any{alSym("if"), nil, 2, 3}},
			1,
			laws,
		),
		xaoStCheckProg(
			"keep-reverse-copies",
			"(def f (a b) (reverse (reverse (list a b))))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{alSym("a"), alSym("b")},
					[]any{alSym("reverse"), []any{alSym("reverse"), []any{alSym("list"), alSym("a"), alSym("b")}}},
				},
			},
			laws,
		),
		xaoStKept(
			"stream-fusion-car-cons-typed-any-kept",
			[]any{alSym("car"), []any{alSym("cons"), []any{alSym("append"), nil, alSym("xs")}, alSym("ys")}},
			laws,
		),
		xaoStCheckOpt(
			"const-fold-fx",
			[]any{alSym("fx+"), []any{alSym("fx*"), 3, 4}, []any{alSym("fx-"), 10, 5}},
			17,
			laws,
		),
		xaoStKept("side-effect-mul-zero", []any{alSym("*"), []any{alSym("print"), 1}, 0}, laws),
		xaoStKept(
			"side-effect-if-same",
			[]any{alSym("if"), []any{alSym("print"), 1}, alSym("a"), alSym("a")},
			laws,
		),
		xaoStKept(
			"side-effect-distrib",
			[]any{
				alSym("+"),
				[]any{alSym("*"), []any{alSym("print"), 1}, alSym("b")},
				[]any{alSym("*"), []any{alSym("print"), 1}, alSym("c")},
			},
			laws,
		),
		xaoStTestCustomLaws(laws, tmpDir),
		xaoStTestTampered(laws),
		xaoStE2eParity(laws, tmpDir),
		xaoStTestSoundness(laws),
		xaoStTestEmitLeanProof(laws),
		xaoStTestSprint234(laws),
		xaoStTestParallelParity(laws),
		xaoStCheckProg(
			"par-let-no-ast-corrupt",
			"(def f () (par-let ((car (cons 1 2))) (let ((y 1)) y)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					nil,
					[]any{
						alSym("par-let"),
						[]any{[]any{alSym("car"), []any{alSym("cons"), 1, 2}}},
						[]any{alSym("let"), []any{[]any{alSym("y"), 1}}, alSym("y")},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"par-let-shadow-intvar",
			"(def f ((x i64)) -> i64 (par-let ((x \"str\")) (+ x 0)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("par-let"), []any{[]any{alSym("x"), "str"}}, []any{alSym("+"), alSym("x"), 0}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"par-let-shadow-plus",
			"(def f () (par-let ((+ (lambda (a b) 99))) (+ 1 2)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					nil,
					[]any{
						alSym("par-let"),
						[]any{[]any{alSym("+"), []any{alSym("lambda"), []any{alSym("a"), alSym("b")}, 99}}},
						[]any{alSym("+"), 1, 2},
					},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"future-opt-preserve",
			"(def f ((x i64)) -> i64 (let ((a (future (/ 1 0))) (b (future (fx+ x 0)))) (force b)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("a"), []any{alSym("future"), []any{alSym("/"), 1, 0}}},
							[]any{alSym("b"), []any{alSym("future"), alSym("x")}},
						},
						[]any{alSym("force"), alSym("b")},
					},
				},
			},
			laws,
		),
		xaoStTestFloatLiterals(laws),
		xaoStTestReaderParity(laws),
		xaoStTestEncoding(laws),
		xaoStCheckProg(
			"thread-last-opt-preserve",
			"(def f ((x i64)) -> i64 (->> x (+ 1) (* 2)))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("->>"), alSym("x"), []any{alSym("+"), 1}, []any{alSym("*"), 2}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"thread-last-nested-opaque",
			"(def f ((x int)) (+ 1 (->> x (+ 2 0)))) (def g ((x int)) (+ 1 (->> 5 (- x 0))))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), alSym("int")}},
					[]any{alSym("+"), 1, []any{alSym("->>"), alSym("x"), []any{alSym("+"), 2, 0}}},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("int")}},
					[]any{alSym("+"), 1, []any{alSym("->>"), 5, []any{alSym("-"), alSym("x"), 0}}},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"setq-in-quote-clause-kept",
			"(def s1 ((x i64) (k symbol)) (case k (quote (setq x \"boom\") (+ x 0)) (else 0))) (def s2 ((x i64)) (let ((quote (setq x \"boom\"))) (+ x 0))) (def s3 ((x i64)) (cond (quote (setq x \"boom\") (+ x 0)) (t 0))) (def s4 ((x i64) (k symbol)) (match k (quote (setq x \"boom\") (+ x 0))))",
			[]any{
				[]any{
					alSym("def"),
					alSym("s1"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("k"), alSym("symbol")}},
					[]any{
						alSym("case"),
						alSym("k"),
						[]any{
							alSym("quote"),
							[]any{alSym("setq"), alSym("x"), "boom"},
							[]any{alSym("+"), alSym("x"), 0},
						},
						[]any{alSym("else"), 0},
					},
				},
				[]any{
					alSym("def"),
					alSym("s2"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("quote"), []any{alSym("setq"), alSym("x"), "boom"}}},
						[]any{alSym("+"), alSym("x"), 0},
					},
				},
				[]any{
					alSym("def"),
					alSym("s3"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					[]any{
						alSym("cond"),
						[]any{
							alSym("quote"),
							[]any{alSym("setq"), alSym("x"), "boom"},
							[]any{alSym("+"), alSym("x"), 0},
						},
						[]any{true, 0},
					},
				},
				[]any{
					alSym("def"),
					alSym("s4"),
					[]any{[]any{alSym("x"), alSym("i64")}, []any{alSym("k"), alSym("symbol")}},
					[]any{
						alSym("match"),
						alSym("k"),
						[]any{
							alSym("quote"),
							[]any{alSym("setq"), alSym("x"), "boom"},
							[]any{alSym("+"), alSym("x"), 0},
						},
					},
				},
			},
			laws,
		),
		xaoStTestMacroGuardAndLaws(laws),
		xaoStTestR5R4Soundness(laws, tmpDir),
		xaoStTestW2c(laws, tmpDir),
		xaoStTestN07ImportSoundness(laws, tmpDir),
		xaoStTestR16ImportCache(tmpDir),
		xaoStTestT7(laws, tmpDir),
		xaoStTestSyntaxSlots(laws, tmpDir),
		xaoStTestMacroGuard2(laws, tmpDir),
		xaoStTestRedteamFixes(laws, tmpDir),
		xaoStTestR2Fixes(laws, tmpDir),
		xaoStTestR3Root(laws, tmpDir, certs),
		xaoStTestOptE2e(laws, tmpDir),
		xaoStTestOptE2eLean(laws, tmpDir, certs),
		xaoStTestW8Fixes(laws, tmpDir),
		xaoStTestT9a(laws, tmpDir),
		xaoStTestT9b(laws, tmpDir, certs),
		xaoStTestT9c(laws, tmpDir),
		xaoStTestR29Soundness(laws, tmpDir),
		func() any {
			badVer := xaoVerifyOneStepCtx(
				[]any{alSym("->>"), 5, []any{alSym("-"), alSym("x"), 0}},
				[]any{alSym("->>"), 5, alSym("x")},
				"sub_zero_r",
				0,
				xaoBuildLawMap(laws),
				map[any]any{},
				map[any]any{},
				alPut(map[any]any{}, alSym("x"), true),
			)
			print(alCat("  [", func() any { if (badVer == nil) { return "PASS" }; return "FAIL" }(), "] thread-last-verify-reject"))
			return (badVer == nil)
		}(),
		xaoStFinishLeanChain(chain, certs),
	)
	ms := xaoFormatMs((sysTimeNs() - t0))
	print(alCat("SELF-TEST ", func() any { if alTruthy(allOk) { return "ALL PASSED" }; return "FAILED" }(), " in ", ms, " ms"))
	if alTruthy(allOk) {
		return 0
	} else {
		return 1
	}
}

// --self-test-in is a hidden entry for the --self-test parent but is reachable by users, and the suite writes fixed file
// names into <dir>. Refuse unless <dir> is a real directory (not a symlink, no trailing-slash trick), owned by the
// invoking user, mode 0700 and empty; fail closed if the checking tools are unavailable. Contents are removed afterwards.
// !caps: !exec
func xaoSelfTestDirOkP(dir string) bool {
	return (stringp(dir) &&
		(alLen(dir) > 0) &&
		(alHead(sysExec(
			[]any{
				"/bin/sh",
				"-c",
				"d=$1; case $d in */) exit 1;; esac; [ ! -L \"$d\" ] && [ -d \"$d\" ] && [ \"$(/usr/bin/stat -c '%u %a' -- \"$d\")\" = \"$(/usr/bin/id -u) 700\" ] && [ -z \"$(/bin/ls -A -- \"$d\")\" ]",
				"_",
				dir,
			},
			"",
		)) == 0))
}

// Validate the scratch directory passed to --self-test-in, run the suite, and delete all scratch contents.
// !caps: (!io !fs !exec !actors !try)
func xaoRunSelfTestInGuarded(dir string) int64 {
	if alTruthy(xaoSelfTestDirOkP(dir)) {
		rc := xaoRunSelfTestIn(dir)
		cl := sysExec([]any{"/usr/bin/find", dir, "-mindepth", "1", "-delete"}, "")
		return rc
	} else {
		return xaoErr("--self-test-in requires a fresh empty directory owned by you with mode 0700 (and not a symlink); use --self-test")
	}
}

// Spawn an isolated child --self-test-in process with a private mktemp -d directory and always clean up.
// !caps: (!io !fs !exec)
func xaoRunSelfTest() int64 {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"umask 077 && exec /usr/bin/mktemp -d \"$1\"",
			"_",
			"/tmp/alien-opt-test.XXXXXXXX",
		},
		"",
	)
	out := nth(1, ex)
	if ((!(alHead(ex) == 0)) || (alLen(out) == 0)) {
		return xaoErr("could not create private optimizer self-test directory")
	} else {
		tmpDir := func() any { if (alAt(out, -1) == 10) { return alSub(out, 0, alWrap((alLen(out) - 1))) }; return out }()
		child := sysExec([]any{"/proc/self/exe", "--self-test-in", tmpDir}, "")
		cleanup := sysExec([]any{"/usr/bin/rm", "-rf", "--", tmpDir}, "")
		if stringp(nth(1, child)) {
			xaoWriteStdout(nth(1, child))
		}
		if (stringp(nth(2, child)) && (alLen(nth(2, child)) > 0)) {
			xaoWriteStderr(nth(2, child))
		}
		if (!(alHead(cleanup) == 0)) {
			return xaoErr("could not remove private optimizer self-test directory")
		} else if (alHead(child) == 0) {
			return 0
		} else {
			return xaoErr(alCat("optimizer self-test failed (child exit ", alStr(alHead(child)), ")"))
		}
	}
}

// Print CLI usage and option descriptions for alien-opt.
// !caps: !io
func xaoPrintHelp() any {
	print("Alien Proof-Carrying E-Graph AST Optimizer")
	print("")
	print("Usage: alien-opt [options]")
	print("  --file <in.aln>                 Input Alien source file to optimize")
	print("  --out <out.aln>                 Output optimized Alien path (default: stdout)")
	print("  --lib-dir <dir>                 Module search root for (import ...) (repeatable)")
	print("  --emit-lean-proof <out.lean>    Emit kernel-checkable Lean 4 optimization certificate")
	print("  --laws <laws.aln>              Optional custom (law ...) / (bidi-law ...) file")
	print("  --iters <N>                     Max e-graph saturation iterations (default: 4)")
	print("  --node-cap <N>                  Max e-nodes per expression (default: 250)")
	print("  --stats                         Print OPT stats line")
	print("  --list-builtin-laws             List built-in rewrite law names (one per line)")
	print("  --list-builtin-law-definitions  List exact built-in law definitions")
	print("  --self-test                     Run built-in verification & parity test suite")
	print("  --help, -h                      Show this help message")
	return 0
}

// Serialize a compiled built-in law's patterns and guards for --list-builtin-law-definitions.
func xaoLawDefinition(law any) any {
	return []any{
		xaoLawName(law),
		xaoLawBidi(law),
		xaoLawVars(law),
		xaoLawLhs(law),
		xaoLawRhs(law),
		xaoLawFwdPure(law),
		xaoLawBwdPure(law),
		xaoLawFwdReqs(law),
		xaoLawBwdReqs(law),
	}
}

// Print each built-in rewrite law's name or full compiled definition.
// !caps: !io
func xaoPrintBuiltinLawsLoop(laws any, definitions any) any {
	if (laws == nil) {
		return 0
	} else {
		law := alHead(laws)
		print(func() any { if alTruthy(definitions) { return formatSexp(xaoLawDefinition(law)) }; return alStr(xaoLawName(law)) }())
		return xaoPrintBuiltinLawsLoop(alTail(laws), definitions)
	}
}

// Entrypoint for --list-builtin-laws and --list-builtin-law-definitions.
// !caps: !io
func xaoListBuiltinLaws(definitions any) any {
	return xaoPrintBuiltinLawsLoop(xaoBuiltinLaws(), definitions)
}

// Construct the default CLI options map (iters=4, node-cap=250, lib-dirs=nil).
func xaoDefaultOpts() XaoOptsMap {
	return alPut(alPut(alPut(map[any]any{}, "iters", 4), "node-cap", 250), "lib-dirs", nil)
}

// Consume a required string option value during CLI argument parsing.
func xaoTakeStr(flag string, rest XaoStrList, opts XaoOptsMap, key string) struct{ Head bool; Tail any } {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		return xaoParseArgsLoop(alTail(rest), alPut(opts, key, alHead(rest)))
	}
}

// Consume a repeatable --lib-dir option value, preserving CLI order after reversing on use.
func xaoTakeLibDir(flag string, rest XaoStrList, opts XaoOptsMap) struct{ Head bool; Tail any } {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		prev := alGet(opts, "lib-dirs")
		return xaoParseArgsLoop(alTail(rest), alPut(opts, "lib-dirs", alCons(alHead(rest), prev)))
	}
}

// Consume, parse, and range-check a required non-negative integer option value (0..1000000) during CLI argument parsing.
func xaoTakeUint(flag string, rest XaoStrList, opts XaoOptsMap, key string) struct{ Head bool; Tail any } {
	if (rest == nil) {
		return alCons(nil, alCat("missing integer value for ", flag))
	} else {
		val := xaoParseUint(alHead(rest))
		if ((val == nil) || (val > 1000000)) {
			return alCons(nil, alCat("invalid non-negative integer for ", flag, " (expected 0..1000000): ", alHead(rest)))
		} else {
			return xaoParseArgsLoop(alTail(rest), alPut(opts, key, val))
		}
	}
}

// Parse alien-opt CLI flags and option arguments into an options map.
func xaoParseArgsLoop(args XaoStrList, opts XaoOptsMap) struct{ Head bool; Tail any } {
	if (args == nil) {
		return alCons(true, opts)
	} else {
		a := alHead(args)
		rest := alTail(args)
		if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xaoParseArgsLoop(rest, alPut(opts, "help", true))
		} else if alEqual(a, "--file") {
			return xaoTakeStr(a, rest, opts, "file")
		} else if alEqual(a, "--out") {
			return xaoTakeStr(a, rest, opts, "out")
		} else if alEqual(a, "--lib-dir") {
			return xaoTakeLibDir(a, rest, opts)
		} else if alEqual(a, "--emit-lean-proof") {
			return xaoTakeStr(a, rest, opts, "emit-lean-proof")
		} else if alEqual(a, "--laws") {
			return xaoTakeStr(a, rest, opts, "laws")
		} else if alEqual(a, "--iters") {
			return xaoTakeUint(a, rest, opts, "iters")
		} else if alEqual(a, "--node-cap") {
			return xaoTakeUint(a, rest, opts, "node-cap")
		} else if alEqual(a, "--stats") {
			return xaoParseArgsLoop(rest, alPut(opts, "stats", true))
		} else if alEqual(a, "--list-builtin-laws") {
			return xaoParseArgsLoop(rest, alPut(opts, "list-builtin-laws", true))
		} else if alEqual(a, "--list-builtin-law-definitions") {
			return xaoParseArgsLoop(rest, alPut(opts, "list-builtin-law-definitions", true))
		} else if alEqual(a, "--self-test-in") {
			return xaoTakeStr(a, rest, opts, "self-test-in")
		} else if alEqual(a, "--self-test") {
			return xaoParseArgsLoop(rest, alPut(opts, "self-test", true))
		} else if alEqual(a, "--") {
			return alCons(true, opts)
		} else {
			return alCons(nil, alCat("unknown argument: ", a))
		}
	}
}

// Record a macro name in unqualified, module-qualified, and alias-qualified forms for the macro-call guard.
func xaoMgAddMacro(name AlSym, mname any, alias any, m XaoSymSet) XaoSymSet {
	m1 := alPut(m, name, true)
	m2 := func() any { if (mname == nil) { return m1 }; return alPut(m1, alSym(alCat(mname, "/", alStr(name))), true) }()
	if (alias == nil) {
		return m2
	} else {
		return alPut(m2, alSym(alCat(alias, "/", alStr(name))), true)
	}
}

// Collect all defmacro names defined directly or inside nested (module ...) forms.
func xaoMgCollect(forms []any, mname any, alias any, m XaoSymSet) XaoSymSet {
	if (forms == nil) {
		return m
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("defmacro")) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f)))) {
			return xaoMgCollect(alTail(forms), mname, alias, xaoMgAddMacro(alHead(alTail(f)), mname, alias, m))
		} else if (pairp(f) && alEq(alHead(f), alSym("module")) && alTruthy(xaoProperListP(f))) {
			subm := func() any { if (pairp(alTail(f)) && symbolp(alHead(alTail(f)))) { return stringDowncase(alStr(alHead(alTail(f)))) }; return mname }()
			subAl := func() any { if ((!(mname == nil)) && alEqual(subm, mname)) { return alias }; return nil }()
			return xaoMgCollect(alTail(forms), mname, alias, xaoMgCollect(alTail(alTail(f)), subm, subAl, m))
		} else {
			return xaoMgCollect(alTail(forms), mname, alias, m)
		}
	}
}

// Collect defmacro names from an in-file `(module <target-mname> ...)` definition under both module and `:as` alias prefixes.
func xaoMgCollectInFileMod(forms []any, targetMname string, alias any, m XaoSymSet) XaoSymSet {
	if (forms == nil) {
		return m
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			alTruthy(xaoProperListP(f)) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f)))) {
			subm := stringDowncase(alStr(alHead(alTail(f))))
			m1 := func() any { if alEqual(subm, targetMname) { return xaoMgCollect(alTail(alTail(f)), targetMname, alias, m) }; return xaoMgCollectInFileMod(alTail(alTail(f)), targetMname, alias, m) }()
			return xaoMgCollectInFileMod(alTail(forms), targetMname, alias, m1)
		} else {
			return xaoMgCollectInFileMod(alTail(forms), targetMname, alias, m)
		}
	}
}

// all (import ...) forms, recursing into (module ...) bodies
func xaoMgImports(forms []any, acc []any) []any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xaoMgImports(alTail(forms), alCons(f, acc))
		} else if (pairp(f) && alEq(alHead(f), alSym("module")) && alTruthy(xaoProperListP(f))) {
			return xaoMgImports(alTail(forms), xaoMgImports(alTail(alTail(f)), acc))
		} else {
			return xaoMgImports(alTail(forms), acc)
		}
	}
}

// Check whether an imported module name is already defined inside the current source file.
func xaoMgInFileModuleP(forms []any, mname string) bool {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			alTruthy(xaoProperListP(f)) &&
			symbolp(alHead(alTail(f)))) {
			return alOr(
				alEqual(stringDowncase(alStr(alHead(alTail(f)))), mname),
				func() any {
					return alOr(
						xaoMgInFileModuleP(alTail(alTail(f)), mname),
						func() any {
							return xaoMgInFileModuleP(alTail(forms), mname)
						},
					)
				},
			)
		} else {
			return xaoMgInFileModuleP(alTail(forms), mname)
		}
	}
}

// Return true if a string contains a '/' separator byte.
func xaoStrHasSlash(s string) bool {
	return xaoStrHasSlashLoop(s, 0)
}

// Byte-scan loop testing whether a string contains '/'.
func xaoStrHasSlashLoop(s string, i int64) bool {
	if (i >= alLen(s)) {
		return nil
	} else if (alAt(s, i) == 47) {
		return true
	} else {
		return xaoStrHasSlashLoop(s, alWrap((i + 1)))
	}
}

// Probe candidate search roots in order for a validated module relative path, failing closed on stat I/O errors.
// !caps: (!fs-ro !try)
func xaoMgFindModInRoots(roots XaoStrList, rel1 string, rel2 any) any {
	if (roots == nil) {
		return nil
	} else {
		root := alHead(roots)
		p1 := xaoPathJoin(root, rel1)
		r1 := xaoModFileProbe(p1)
		if alEq(r1, alSym("err")) {
			return alSym("err")
		} else if alEq(r1, true) {
			return p1
		} else if (!(rel2 == nil)) {
			p2 := xaoPathJoin(root, rel2)
			r2 := xaoModFileProbe(p2)
			if alEq(r2, alSym("err")) {
				return alSym("err")
			} else if alEq(r2, true) {
				return p2
			} else {
				return xaoMgFindModInRoots(alTail(roots), rel1, rel2)
			}
		} else {
			return xaoMgFindModInRoots(alTail(roots), rel1, rel2)
		}
	}
}

// Locate an external module file across entry-dir and --lib-dir roots using dotted-to-path mapping.
// !caps: (!fs-ro !try)
func xaoMgFindModFile(roots XaoStrList, rawName string, mname string) any {
	rel1 := xaoModNameToRelpath(rawName)
	rel2 := func() any { if alEqual(rawName, mname) { return nil }; return xaoModNameToRelpath(mname) }()
	return xaoMgFindModInRoots(roots, rel1, rel2)
}

// Collect exported type declarations from an external imported module file (wrapped or bare) into `mod-tdecls`, returning `(ok-p . updated-mod-tdecls)`.
// local
func xaoCollectExtModTdecls(extForms []any, mname string, modTdecls any) any {
	ar := xaoCollectAndValidateAliasesWith(extForms, map[any]any{}, modTdecls)
	if (alAt(ar, 0) == nil) {
		return alCons(nil, modTdecls)
	} else {
		al := alAt(ar, 1)
		mt1 := alAt(ar, 2)
		seen := alAt(ar, 3)
		if alTruthy(xaoHasTopModuleP(extForms, mname)) {
			return alCons(true, mt1)
		} else {
			er := xaoCollectModBodyExps(extForms, map[any]any{}, nil)
			exptm := xaoProjectExportedTdeclsLoop(mapKeys(seen), al, alHead(er), alTail(er), map[any]any{})
			return alCons(true, alPut(mt1, mname, exptm))
		}
	}
}

// Read and parse one imported module file, reusing a parse already made in this resolution (the same path is
// imported by many modules and the result depends only on the file): returns (vec ok-p forms pcache).
// local
// !caps: (!fs-ro !try)
func xaoMgReadModule(path string, pcache any) []any {
	hit := alMapGetOr(pcache, path, nil)
	if (!(hit == nil)) {
		return []any{true, hit, pcache}
	} else {
		rd := xaTry(
			func() any {
				return readFile(path)
			},
		)
		if (!(alEq(alAt(rd, 0), alSym("ok")))) {
			return []any{nil, nil, pcache}
		} else {
			pr := xaoParseProgramRaw(alAt(rd, 1))
			if (alHead(pr) == nil) {
				return []any{nil, nil, pcache}
			} else {
				return []any{true, alTail(pr), alPut(pcache, path, alTail(pr))}
			}
		}
	}
}

// Resolve (import ...) declarations recursively across entry-dir and --lib-dir roots, returning macros, unresolved flag, exports, leaked top shadows, external strict flag, visited paths, exported module type declarations, and the module parse cache.
// local
// !caps: (!fs-ro !try)
func xaoMgImportLoopT(imps []any, forms []any, searchRoots XaoStrList, m XaoSymSet, unres bool, modExps XaoModExports, extTop XaoShadowSet, extStrict bool, visited XaoStrSet, modTdecls any, pc any) (XaoSymSet, bool, XaoModExports, XaoShadowSet, bool, XaoStrSet, any, any) {
	if (imps == nil) {
		return m, unres, modExps, extTop, extStrict, visited, modTdecls, pc
	} else {
		imp := alHead(imps)
		rawName := func() any { if (pairp(alTail(imp)) && symbolp(alHead(alTail(imp)))) { return alStr(alHead(alTail(imp))) }; return nil }()
		mname := func() any { if (rawName == nil) { return nil }; return stringDowncase(rawName) }()
		opts := func() any { if ((!(rawName == nil)) && alTruthy(xaoProperListP(imp))) { return xaoParseImportOptsStrict(alTail(alTail(imp)), nil, nil, nil) }; return []any{nil, nil, nil, nil} }()
		optsOk := alAt(opts, 0)
		alias := alAt(opts, 1)
		if ((rawName == nil) || (optsOk == nil) || (!alTruthy(xaoValidModNameP(rawName)))) {
			return xaoMgImportLoopT(
				alTail(imps),
				forms,
				searchRoots,
				m,
				true,
				modExps,
				extTop,
				extStrict,
				visited,
				modTdecls,
				pc,
			)
		} else if alTruthy(xaoMgInFileModuleP(forms, mname)) {
			m1 := xaoMgCollectInFileMod(forms, mname, alias, m)
			return xaoMgImportLoopT(
				alTail(imps),
				forms,
				searchRoots,
				m1,
				unres,
				modExps,
				extTop,
				extStrict,
				visited,
				modTdecls,
				pc,
			)
		} else {
			path := xaoMgFindModFile(searchRoots, rawName, mname)
			if ((path == nil) || alEq(path, alSym("err"))) {
				return xaoMgImportLoopT(
					alTail(imps),
					forms,
					searchRoots,
					m,
					true,
					modExps,
					extTop,
					extStrict,
					visited,
					modTdecls,
					pc,
				)
			} else {
				rm := xaoMgReadModule(path, pc)
				pc1 := alAt(rm, 2)
				if (alAt(rm, 0) == nil) {
					return xaoMgImportLoopT(
						alTail(imps),
						forms,
						searchRoots,
						m,
						true,
						modExps,
						extTop,
						extStrict,
						visited,
						modTdecls,
						pc1,
					)
				} else {
					extForms := alAt(rm, 1)
					m1 := xaoMgCollect(extForms, mname, alias, m)
					if alHas(visited, path) {
						return xaoMgImportLoopT(
							alTail(imps),
							forms,
							searchRoots,
							m1,
							unres,
							modExps,
							extTop,
							extStrict,
							visited,
							modTdecls,
							pc1,
						)
					} else if (alLen(visited) >= 256) {
						return xaoMgImportLoopT(
							alTail(imps),
							forms,
							searchRoots,
							m1,
							true,
							modExps,
							extTop,
							extStrict,
							visited,
							modTdecls,
							pc1,
						)
					} else {
						vis1 := alPut(visited, path, true)
						subImps := xaoMgImports(extForms, nil)
						m2, unres2, me2, et2, es2, vis2, mt2, pc2 := xaoMgImportLoopT(
	subImps,
	extForms,
	searchRoots,
	m1,
	unres,
	modExps,
	extTop,
	extStrict,
	vis1,
	modTdecls,
	pc1,
)
						me3 := xaoCollectExtModExports(extForms, mname, me2)
						scExt := xaoMgScanToplevel(extForms, es2, m2)
						mtr := xaoCollectExtModTdecls(extForms, mname, mt2)
						es3 := alOr(alHead(scExt), func() any { return (alHead(mtr) == nil) })
						m3 := alTail(scExt)
						etLocal := xaoApplyImportsInBody(extForms, me3, xaoCollectTopShadow(extForms, map[any]any{}))
						et3 := xaoShadowMergeOpOnly(et2, etLocal)
						return xaoMgImportLoopT(
							alTail(imps),
							forms,
							searchRoots,
							m3,
							unres2,
							me3,
							et3,
							es3,
							vis2,
							alTail(mtr),
							pc2,
						)
					}
				}
			}
		}
	}
}

// Resolve (import ...) declarations recursively across entry-dir and --lib-dir roots, returning macros, unresolved flag, exports, leaked top shadows, external strict flag, and visited paths.
// !caps: (!fs-ro !try)
func xaoMgImportLoop(imps []any, forms []any, searchRoots XaoStrList, m XaoSymSet, unres bool, modExps XaoModExports, extTop XaoShadowSet, extStrict bool, visited XaoStrSet) (XaoSymSet, bool, XaoModExports, XaoShadowSet, bool, XaoStrSet) {
	m1, u1, me1, et1, es1, vis1, _mt1, _pc1 := xaoMgImportLoopT(
	imps,
	forms,
	searchRoots,
	m,
	unres,
	modExps,
	extTop,
	extStrict,
	visited,
	map[any]any{},
	map[any]any{},
)
	return m1, u1, me1, et1, es1, vis1
}

// Stack-walk an expression to detect any list headed by a known macro name. Quoted data is walked too: `(quote ...)`
// is also a case/cond/match clause or a binding named quote, and over-approximating only keeps more defs verbatim.
func xaoMgWalk(stk []any, macros any) bool {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		if (!pairp(e)) {
			return xaoMgWalk(alTail(stk), macros)
		} else if (symbolp(alHead(e)) && alHas(macros, alHead(e))) {
			return true
		} else {
			return xaoMgWalk(xaoMgPushElems(e, alTail(stk)), macros)
		}
	}
}

// Push proper list elements onto the macro-guard traversal stack.
func xaoMgPushElems(l any, stk []any) []any {
	if pairp(l) {
		return xaoMgPushElems(alTail(l), alCons(alHead(l), stk))
	} else {
		return stk
	}
}

// Module form shape the optimizer recurses into (shared by the optimizer, the protect pass and the restore pass).
func xaoOptModuleFormP(f any) bool {
	return (pairp(f) &&
		alEq(alHead(f), alSym("module")) &&
		(xaoProperListLen(f) >= 2) &&
		symbolp(alHead(alTail(f))))
}

// Wave-T9C trait declaration shape `(trait (TraitName tyvar) member-spec ...)`: recognized only so the form is kept
// verbatim and its method names shadow same-named builtins; anything else is an ordinary opaque top-level form.
func xaoOptTraitFormP(f any) bool {
	return alAnd(
		pairp(f),
		func() any {
			return alAnd(
				alEq(alHead(f), alSym("trait")),
				func() any {
					return alAnd(
						(xaoProperListLen(f) >= 2),
						func() any {
							return alAnd(
								xaoListLenEq(alHead(alTail(f)), 2),
								func() any {
									return alAnd(
										xaoTraitNameP(alHead(alHead(alTail(f)))),
										func() any {
											return xaoTraitNameP(alHead(alTail(alHead(alTail(f)))))
										},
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

// Wave-T9C impl shape `(impl (TraitName ConcreteType) def ...)` the optimizer recurses into (shared by the optimizer,
// defun counting, the protect pass and the restore pass); the concrete type may be any type name, builtins included.
func xaoOptImplFormP(f any) bool {
	return alAnd(
		pairp(f),
		func() any {
			return alAnd(
				alEq(alHead(f), alSym("impl")),
				func() any {
					return alAnd(
						(xaoProperListLen(f) >= 2),
						func() any {
							return alAnd(
								xaoListLenEq(alHead(alTail(f)), 2),
								func() any {
									return alAnd(
										xaoTraitNameP(alHead(alHead(alTail(f)))),
										func() any {
											return xaoNonNilSymP(alHead(alTail(alHead(alTail(f)))))
										},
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

// Defun form shape the per-defun optimizer accepts, shared by the top-level branch, impl members and defun counting.
func xaoOptDefunFormP(f any) bool {
	return alAnd(
		pairp(f),
		func() any {
			return alAnd(
				xaoDefunHeadP(alHead(f)),
				func() any {
					return alAnd(
						(xaoProperListLen(f) >= 4),
						func() any {
							return alAnd(xaoFnHdrValidP(alHead(alTail(f))), func() any { return xaoProperListP(nth(2, f)) })
						},
					)
				},
			)
		},
	)
}

// Def form the optimizer would rewrite whose tail mentions a known macro call, so it must be kept verbatim.
func xaoMgGuardedDefP(f any, macros any) bool {
	return alAnd(
		pairp(f),
		func() any {
			return alAnd(
				xaoDefunHeadP(alHead(f)),
				func() any {
					return alAnd(
						(xaoProperListLen(f) >= 4),
						func() any {
							return alAnd(
								xaoFnHdrValidP(alHead(alTail(f))),
								func() any {
									return alAnd(
										xaoProperListP(nth(2, f)),
										func() any {
											return xaoMgWalk(alTail(alTail(alTail(f))), macros)
										},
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

// Swap each guarded def for a same-header placeholder with an atom body (never rewritten, still shadows its name);
// returns (values forms count). Nothing in-band marks it: the restore pass matches forms by position.
func xaoMgProtectLoop(forms []any, macros any, acc []any, n int64) ([]any, int64) {
	if (forms == nil) {
		return reverse(acc), n
	} else {
		f := alHead(forms)
		if alTruthy(xaoOptModuleFormP(f)) {
			sub, n2 := xaoMgProtectLoop(alTail(alTail(f)), macros, nil, n)
			return xaoMgProtectLoop(
				alTail(forms),
				macros,
				alCons(alCons(alSym("module"), alCons(alHead(alTail(f)), sub)), acc),
				n2,
			)
		} else if alTruthy(xaoOptImplFormP(f)) {
			sub, n2 := xaoMgProtectLoop(alTail(alTail(f)), macros, nil, n)
			return xaoMgProtectLoop(
				alTail(forms),
				macros,
				alCons(alCons(alSym("impl"), alCons(alHead(alTail(f)), sub)), acc),
				n2,
			)
		} else if alTruthy(xaoMgGuardedDefP(f, macros)) {
			return xaoMgProtectLoop(
				alTail(forms),
				macros,
				alCons([]any{alHead(f), alHead(alTail(f)), nth(2, f), nil}, acc),
				alWrap((n + 1)),
			)
		} else {
			return xaoMgProtectLoop(alTail(forms), macros, alCons(f, acc), n)
		}
	}
}

// Walk original and optimized forms in lockstep (the optimizer keeps form count and order), putting every guarded
// def back verbatim; returns (ok . forms), ok = nil on any shape mismatch so the caller can fail closed.
func xaoMgRestoreLoop(forms []any, oforms []any, macros any, acc []any) struct{ Head bool; Tail any } {
	if (forms == nil) {
		if (oforms == nil) {
			return alCons(true, reverse(acc))
		} else {
			return alCons(nil, nil)
		}
	} else if (!pairp(oforms)) {
		return alCons(nil, nil)
	} else {
		f := alHead(forms)
		of := alHead(oforms)
		if alTruthy(xaoOptModuleFormP(f)) {
			if (pairp(of) &&
				alEq(alHead(of), alSym("module")) &&
				pairp(alTail(of)) &&
				alEqual(alHead(alTail(of)), alHead(alTail(f)))) {
				sub := xaoMgRestoreLoop(alTail(alTail(f)), alTail(alTail(of)), macros, nil)
				if alTruthy(alHead(sub)) {
					return xaoMgRestoreLoop(
						alTail(forms),
						alTail(oforms),
						macros,
						alCons(alCons(alSym("module"), alCons(alHead(alTail(f)), alTail(sub))), acc),
					)
				} else {
					return sub
				}
			} else {
				return alCons(nil, nil)
			}
		} else if alTruthy(xaoOptImplFormP(f)) {
			if (pairp(of) &&
				alEq(alHead(of), alSym("impl")) &&
				pairp(alTail(of)) &&
				alEqual(alHead(alTail(of)), alHead(alTail(f)))) {
				sub := xaoMgRestoreLoop(alTail(alTail(f)), alTail(alTail(of)), macros, nil)
				if alTruthy(alHead(sub)) {
					return xaoMgRestoreLoop(
						alTail(forms),
						alTail(oforms),
						macros,
						alCons(alCons(alSym("impl"), alCons(alHead(alTail(f)), alTail(sub))), acc),
					)
				} else {
					return sub
				}
			} else {
				return alCons(nil, nil)
			}
		} else if alTruthy(xaoMgGuardedDefP(f, macros)) {
			return xaoMgRestoreLoop(alTail(forms), alTail(oforms), macros, alCons(f, acc))
		} else {
			return xaoMgRestoreLoop(alTail(forms), alTail(oforms), macros, alCons(of, acc))
		}
	}
}

// Top-level forms that can only define/declare something by themselves.  ANY other top-level form is a
// macro call (or unknown form) that may itself generate defmacro/def forms alien-opt cannot see, so the whole file
// then falls back to strict mode (every call head must be a core form/builtin or defined by a literal def here).
func xaoMgDeclHeadP(hd AlSym) bool {
	return alOr(
		xaoDefunHeadP(hd),
		func() any {
			return (alEq(hd, alSym("defmacro")) ||
				alEq(hd, alSym("defstruct")) ||
				alEq(hd, alSym("struct")) ||
				alEq(hd, alSym("data")) ||
				alEq(hd, alSym("type")) ||
				alEq(hd, alSym("module")) ||
				alEq(hd, alSym("import")) ||
				alEq(hd, alSym("export")) ||
				alEq(hd, alSym("trait")) ||
				alEq(hd, alSym("impl")))
		},
	)
}

// Test whether a form mentions a given symbol anywhere in its tree, vectors included (used to spot macro-generating
// macros).
func xaoMgMentionsP(stk []any, sym AlSym) bool {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		if pairp(e) {
			return xaoMgMentionsP(alCons(alHead(e), alCons(alTail(e), alTail(stk))), sym)
		} else if vecp(e) {
			return xaoMgMentionsP(xaoPushVecElems(e, alWrap((alLen(e) - 1)), alTail(stk)), sym)
		} else if alEq(e, sym) {
			return true
		} else {
			return xaoMgMentionsP(alTail(stk), sym)
		}
	}
}

// Every symbol atom under the forms, vectors included (an unquote inside a quasiquoted #(...) is code), is a possible
// generated macro name.
func xaoMgAddAtoms(stk []any, m XaoSymSet) XaoSymSet {
	if (stk == nil) {
		return m
	} else {
		e := alHead(stk)
		if pairp(e) {
			return xaoMgAddAtoms(alCons(alHead(e), alCons(alTail(e), alTail(stk))), m)
		} else if vecp(e) {
			return xaoMgAddAtoms(xaoPushVecElems(e, alWrap((alLen(e) - 1)), alTail(stk)), m)
		} else if (symbolp(e) && (!(e == nil))) {
			return xaoMgAddAtoms(alTail(stk), alPut(m, e, true))
		} else {
			return xaoMgAddAtoms(alTail(stk), m)
		}
	}
}

// Returns (cons strict-p macro-map). A form headed by a known macro is a macro call even when its name is a declaration
// keyword the compiler does not reserve for macros (`type`), so it makes the file strict.
func xaoMgScanToplevel(forms []any, strict bool, m XaoSymSet) struct{ Head bool; Tail XaoSymSet } {
	if (forms == nil) {
		return alCons(strict, m)
	} else {
		f := alHead(forms)
		if (!pairp(f)) {
			return xaoMgScanToplevel(alTail(forms), strict, m)
		} else if (symbolp(alHead(f)) && alEq(alHead(f), alSym("module")) && alTruthy(xaoProperListP(f))) {
			r := xaoMgScanToplevel(alTail(alTail(f)), strict, m)
			return xaoMgScanToplevel(alTail(forms), alHead(r), alTail(r))
		} else if (symbolp(alHead(f)) &&
			alEq(alHead(f), alSym("impl")) &&
			(!(alHas(m, alHead(f)))) &&
			alTruthy(xaoProperListP(f))) {
			r := xaoMgScanToplevel(alTail(alTail(f)), strict, m)
			return xaoMgScanToplevel(alTail(forms), alHead(r), alTail(r))
		} else if (symbolp(alHead(f)) && alTruthy(xaoMgDeclHeadP(alHead(f))) && (!(alHas(m, alHead(f))))) {
			return xaoMgScanToplevel(
				alTail(forms),
				alOr(
					strict,
					func() any {
						return alAnd(
							alEq(alHead(f), alSym("defmacro")),
							func() any {
								return xaoMgMentionsP([]any{alTail(f)}, alSym("defmacro"))
							},
						)
					},
				),
				m,
			)
		} else {
			return xaoMgScanToplevel(alTail(forms), true, xaoMgAddAtoms([]any{f}, m))
		}
	}
}

// Count valid defun forms at top level and inside modules and impls (for fail-closed stats when imports are unresolved).
func xaoCountDefuns(forms []any, acc int64) int64 {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			(xaoProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			return xaoCountDefuns(alTail(forms), xaoCountDefuns(alTail(alTail(f)), acc))
		} else if alTruthy(xaoOptImplFormP(f)) {
			return xaoCountDefuns(alTail(forms), xaoCountDefuns(alTail(alTail(f)), acc))
		} else if alTruthy(xaoOptDefunFormP(f)) {
			return xaoCountDefuns(alTail(forms), alWrap((acc + 1)))
		} else {
			return xaoCountDefuns(alTail(forms), acc)
		}
	}
}

// Resolve imports across dir and repeatable lib-dirs once for the guard and the ->> check:
// #(macros unresolved-p mod-exports ext-top-shadow ext-strict-p mod-tdecls).
// !caps: (!fs-ro !try)
func xaoMgResolve(forms []any, dir string, libDirs XaoStrList) []any {
	m0 := xaoMgCollect(forms, nil, nil, map[any]any{})
	me0 := xaoCollectModExportsWithImps(forms, xaoCollectModExports(forms, map[any]any{}))
	m1, unres, modExps, extTop, extStrict, _vis, modTdecls, _pc := xaoMgImportLoopT(
	xaoMgImports(forms, nil),
	forms,
	alCons(dir, libDirs),
	m0,
	nil,
	me0,
	map[any]any{},
	nil,
	map[any]any{},
	map[any]any{},
	map[any]any{},
)
	return []any{m1, unres, modExps, extTop, extStrict, modTdecls}
}

// Fail-closed result: every form kept verbatim, defuns counted, rewritten=0 verified=0, no Lean certificate records.
func xaoGuardKeepAll(forms []any) (any, any, any) {
	n := xaoProgAstSize(forms)
	return forms, []any{xaoCountDefuns(forms, 0), 0, 0, n, n, 0}, nil
}

// Guarded optimizer over a precomputed resolution. Fails closed (nothing rewritten) on an unresolved import or when a
// top-level macro call or macro-generating macro (here or in an imported file) may define, or shadow, any built-in;
// otherwise defs that call known macros are kept verbatim and restored by position.
func xaoOptimizeProgramGuardedRes(forms []any, laws any, maxIters int64, nodeCap int64, requireLeanCert bool, res []any) (any, any, any) {
	if (alTruthy(alAt(res, 1)) || alTruthy(alAt(res, 4))) {
		return xaoGuardKeepAll(forms)
	} else {
		sc := xaoMgScanToplevel(forms, nil, alAt(res, 0))
		macros := alTail(sc)
		if alTruthy(alHead(sc)) {
			return xaoGuardKeepAll(forms)
		} else {
			modExps1 := xaoCollectModExportsWithImps(forms, alAt(res, 2))
			modTdecls := func() any { if (alLen(res) > 5) { return alAt(res, 5) }; return map[any]any{} }()
			shadow := xaoShadowMerge(alAt(res, 3), xaoCollectTopShadow(forms, map[any]any{}))
			if (alLen(macros) == 0) {
				return xaoOptimizeProgramCertWithShadowExT(
					forms,
					laws,
					maxIters,
					nodeCap,
					requireLeanCert,
					shadow,
					modExps1,
					modTdecls,
				)
			} else {
				pforms, n := xaoMgProtectLoop(forms, macros, nil, 0)
				if (n == 0) {
					return xaoOptimizeProgramCertWithShadowExT(
						forms,
						laws,
						maxIters,
						nodeCap,
						requireLeanCert,
						shadow,
						modExps1,
						modTdecls,
					)
				} else {
					oforms, sv, crecs := xaoOptimizeProgramCertWithShadowExT(
	pforms,
	laws,
	maxIters,
	nodeCap,
	requireLeanCert,
	shadow,
	modExps1,
	modTdecls,
)
					rr := xaoMgRestoreLoop(forms, oforms, macros, nil)
					if (alHead(rr) == nil) {
						return xaoGuardKeepAll(forms)
					} else {
						rforms := alTail(rr)
						onodes := xaoProgAstSize(forms)
						nnodes := func() any { if (alAt(sv, 1) == 0) { return onodes }; return xaoProgAstSize(rforms) }()
						return rforms, []any{alAt(sv, 0), alAt(sv, 1), alAt(sv, 2), onodes, nnodes, alAt(sv, 5)}, crecs
					}
				}
			}
		}
	}
}

// Guarded optimizer resolving imports across dir and repeatable lib-dirs, failing closed on any unresolved or malformed import.
// !caps: (!fs-ro !try)
func xaoOptimizeProgramGuardedEx(forms []any, laws any, maxIters int64, nodeCap int64, requireLeanCert bool, dir string, libDirs XaoStrList) any {
	return xaoOptimizeProgramGuardedRes(
		forms,
		laws,
		maxIters,
		nodeCap,
		requireLeanCert,
		xaoMgResolve(forms, dir, libDirs),
	)
}

// Protect, optimize, and restore using entry directory dir with no additional --lib-dir search roots.
// !caps: (!fs-ro !try)
func xaoOptimizeProgramGuarded(forms []any, laws any, maxIters int64, nodeCap int64, requireLeanCert bool, dir string) any {
	return xaoOptimizeProgramGuardedEx(forms, laws, maxIters, nodeCap, requireLeanCert, dir, nil)
}

// one stderr note per custom law (not a built-in) that the differential check cannot evaluate
// !caps: (!io !fs)
func xaoLawNotesLoop(laws [][]any, bmap XaoSymSet) any {
	if (laws == nil) {
		return nil
	} else {
		if alHas(bmap, xaoLawName(alHead(laws))) {
			_ = nil
		} else {
			xaoLawUncheckedNote(alHead(laws))
		}
		return xaoLawNotesLoop(alTail(laws), bmap)
	}
}

// Format the single-line OPT summary showing defun, rewrite, verified, custom, AST-node, and timing stats.
func xaoFormatStats(dcnt int64, rcnt int64, vcnt int64, ucnt int64, custom bool, onodes int64, nnodes int64, ms int64) string {
	return alCat("OPT defuns=", alStr(dcnt), " rewritten=", alStr(rcnt), " verified=", alStr(vcnt), func() any { if alTruthy(custom) { return alCat(" unverified_custom=", alStr(ucnt)) }; return "" }(), " orig_nodes=", alStr(onodes), " opt_nodes=", alStr(nnodes), " ms=", alStr(ms))
}

// CLI reader: parse a file, resolve its imports once, then reject dotted code and malformed ->> outside known
// macro-call arguments (precise unless the guard keeps the program verbatim); returns (t . #(forms res)) or (nil . msg).
// !caps: (!fs-ro !try)
func xaoParseProgramFile(inPath string, libDirs XaoStrList) struct{ Head bool; Tail any } {
	rd := xaTry(
		func() any {
			return readFile(inPath)
		},
	)
	if (!(alEq(alAt(rd, 0), alSym("ok")))) {
		return alCons(nil, alCat("cannot read file: ", inPath))
	} else {
		src := alAt(rd, 1)
		r := xaoParseProgramRaw(src)
		if (alHead(r) == nil) {
			return alCons(nil, alCat("parse error in ", inPath, ": ", alTail(r)))
		} else {
			forms := alTail(r)
			res := xaoMgResolve(forms, xaoDirname(inPath), libDirs)
			err := xaoCheckRes(forms, src, res)
			if (err == nil) {
				return alCons(true, []any{forms, res})
			} else {
				return alCons(nil, alCat("parse error in ", inPath, ": ", err))
			}
		}
	}
}

// Driver for --file mode: load laws, parse program, run guarded optimization, emit Lean cert, write output and stats.
// !caps: (!io !fs !try)
func xaoRunOptimizeFile(opts XaoOptsMap) int64 {
	inPath := alGet(opts, "file")
	lawsPath := alGet(opts, "laws")
	leanProofPath := alGet(opts, "emit-lean-proof")
	libDirs := reverse(alGet(opts, "lib-dirs"))
	libErr := xaoValidateLibDirs(libDirs)
	if (inPath == nil) {
		return xaoErr("missing --file <in.aln> (or pass --self-test / --list-builtin-laws / --help)")
	} else if (!(libErr == nil)) {
		return xaoErr(libErr)
	} else if ((!(lawsPath == nil)) && (!(leanProofPath == nil))) {
		return xaoErr("--laws cannot be combined with --emit-lean-proof: custom uncertified laws cannot be emitted into a Lean 4 certificate")
	} else if (!alTruthy(xaoRegularFileP(inPath))) {
		return xaoErr(alCat("input file not found: ", inPath))
	} else {
		t0 := sysTimeNs()
		baseLaws := xaoBuiltinLaws()
		return xaoLetOkOr(
			xaoErr,
			(laws(func() any { if (lawsPath == nil) { return alCons(true, baseLaws) }; return xaoLetOk(claws(xaoLoadLawsFile(lawsPath))(), alCons(true, xaoAppendFast(baseLaws, claws))) }()))(pf(xaoParseProgramFile(inPath, libDirs))),
			func() any {
				iters := alGet(opts, "iters")
				ncap := alGet(opts, "node-cap")
				outPath := alGet(opts, "out")
				wantStats := alGet(opts, "stats")
				oforms, sv, crecs := xaoOptimizeProgramGuardedRes(
				alAt(pf, 0),
				laws,
				iters,
				ncap,
				(!(leanProofPath == nil)),
				alAt(pf, 1),
			)
				dcnt := alAt(sv, 0)
				rcnt := alAt(sv, 1)
				vcnt := alAt(sv, 2)
				onodes := alAt(sv, 3)
				nnodes := alAt(sv, 4)
				outTxt := xaoFormatOut(oforms)
				ms := xaoMsSince(t0)
				stLine := xaoFormatStats(dcnt, rcnt, vcnt, alAt(sv, 5), (!(lawsPath == nil)), onodes, nnodes, ms)
				if (!(lawsPath == nil)) {
					xaoLawNotesLoop(laws, xaoBuiltinLawNamesMap())
				}
				if (!(lawsPath == nil)) {
					xaoWriteStderr(alCat("alien-opt: warning: custom laws from ", lawsPath, " are TRUSTED, not proven (only a randomised integer sanity check ran); rewrites that use them are reported as unverified_custom=", alStr(alAt(sv, 5)), ", not verified\n"))
				}
				if (!(leanProofPath == nil)) {
					writeFile(leanProofPath, xaoEmitLeanProofText(crecs, laws))
				}
				if (!(outPath == nil)) {
					writeFile(outPath, outTxt)
					if alTruthy(wantStats) {
						print(stLine)
					}
				} else {
					xaoWriteStdout(outTxt)
					if alTruthy(wantStats) {
						xaoWriteStderr(alCat(stLine, "\n"))
					}
				}
				return 0
			}(),
		)
	}
}

// Exported CLI entrypoint dispatching help, built-in law listing, self-test, and file optimization modes.
// !caps: (!io !fs !exec !actors !try)
func xaCliMain() any {
	argv := sysArgv()
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	if (args == nil) {
		return xaoErr("no arguments given (use --help for usage)")
	} else {
		return xaoLetOkOr(
			xaoErr,
			(opts(xaoParseArgsLoop(args, xaoDefaultOpts())))(),
			func() any {
				if alTruthy(alGet(opts, "help")) {
					return xaoPrintHelp()
				} else if alTruthy(alGet(opts, "list-builtin-law-definitions")) {
					return xaoListBuiltinLaws(true)
				} else if alTruthy(alGet(opts, "list-builtin-laws")) {
					return xaoListBuiltinLaws(nil)
				} else if alTruthy(alGet(opts, "self-test-in")) {
					return xaoRunSelfTestInGuarded(alGet(opts, "self-test-in"))
				} else if alTruthy(alGet(opts, "self-test")) {
					return xaoRunSelfTest()
				} else {
					return xaoRunOptimizeFile(opts)
				}
			}(),
		)
	}
}

