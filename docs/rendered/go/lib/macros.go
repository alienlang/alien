// [Alien pure view (go) | 28 fns, 0 structs | 0 effectful]
package macros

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
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

// module macros

// export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*, let-result, let-some, newtype, do-with

// Verifies a list is nil-terminated so macro validators reject dotted binding or clause lists.
// local
func properListP(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return properListP(alTail(xs))
	} else {
		return nil
	}
}

// Rejects non-symbols, booleans, keywords (:), effects (!), reader forms, and reserved
// compiler/stdlib prefixes (__xa_, __xam_, xa-std-) so macro expansions cannot forge internals.
// local
func validSymP(s any) any {
	if ((symbolp(s) == nil) || (s == nil) || alEq(s, true)) {
		return nil
	} else {
		low := stringDowncase(alStr(s))
		n := alLen(low)
		if (n == 0) {
			return nil
		} else if alEqual(low, "nil") {
			return nil
		} else if alEqual(low, "t") {
			return nil
		} else if (alAt(low, 0) == 58) {
			return nil
		} else if (alAt(low, 0) == 33) {
			return nil
		} else if alEqual(low, "&rest") {
			return nil
		} else if alEqual(low, "quote") {
			return nil
		} else if alEqual(low, "quasiquote") {
			return nil
		} else if alEqual(low, "unquote") {
			return nil
		} else if alEqual(low, "unquote-splicing") {
			return nil
		} else if alTruthy(stringEqAt(low, 0, "__xa_")) {
			return nil
		} else if alTruthy(stringEqAt(low, 0, "__xam_")) {
			return nil
		} else if alTruthy(stringEqAt(low, 0, "xa-std-")) {
			return nil
		} else {
			return true
		}
	}
}

// Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'.
// local
func validBinderP(s any) any {
	return alAnd(validSymP(s), func() any { return (stringFind(alStr(s), "/", 0) < 0) })
}

// Lowers a macro body list into nil, a bare single form, or (progn ...) to keep expansions minimal.
// local
func seqBody(body any) any {
	if (body == nil) {
		return nil
	} else if (alTail(body) == nil) {
		return alHead(body)
	} else {
		return alCons(alSym("progn"), body)
	}
}

// Validates a 2-element (var expr) binding pair with a legal local binder, erroring with the caller's name.
// local
func checkBindingPair(bnd any, who any) any {
	if (pairp(bnd) &&
		pairp(alTail(bnd)) &&
		(alTail(alTail(bnd)) == nil) &&
		alTruthy(validBinderP(alHead(bnd)))) {
		return true
	} else {
		panic(alCat(who, ": expected binding (var expr) with a valid variable symbol"))
	}
}

// Permits plain or module-qualified non-reserved symbols as callable heads in threading/doto steps.
// local
func validStepHeadSymP(s any) any {
	return validSymP(s)
}

// Inserts the threaded accumulator as the first argument of a bare symbol or call list step.
// local
func threadStep(acc any, step any, who any) any {
	if symbolp(step) {
		if alTruthy(validStepHeadSymP(step)) {
			return []any{step, acc}
		} else {
			panic(alCat(who, alCat(": invalid step ", formatSexp(step))))
		}
	} else if (pairp(step) && alTruthy(properListP(step))) {
		hd := alHead(step)
		if (pairp(hd) || alTruthy(validStepHeadSymP(hd))) {
			return alCons(hd, alCons(acc, alTail(step)))
		} else {
			panic(alCat(who, alCat(": invalid step head in ", formatSexp(step))))
		}
	} else {
		panic(alCat(who, alCat(": invalid step ", formatSexp(step))))
	}
}

// Left-folds threading steps via thread-step to build the nested expansion of ->.
// local
func threadFirstLoop(acc any, steps any) any {
	if (steps == nil) {
		return acc
	} else {
		return threadFirstLoop(threadStep(acc, alHead(steps), "->"), alTail(steps))
	}
}

// Prepends the reversed steps to the final target form in a single pass.
// local
func dotoBody(rev any, tail any) any {
	if (rev == nil) {
		return tail
	} else {
		return dotoBody(alTail(rev), alCons(alHead(rev), tail))
	}
}

// Rewrites each doto step in source order, then builds the body ending in the shared target.
// local
func dotoSteps(vsym any, steps any, acc any) any {
	if (steps == nil) {
		return dotoBody(acc, []any{vsym})
	} else {
		return dotoSteps(vsym, alTail(steps), alCons(threadStep(vsym, alHead(steps), "doto"), acc))
	}
}

// Classifies each legacy result once, preserving the original error and evaluating each initializer once.
// local
func expandLetOk(bnds any, body any, rgs any, vgs any, idx any) any {
	if (bnds == nil) {
		return seqBody(body)
	} else {
		b := alHead(bnds)
		rsym := alSym(alCat(alStr(rgs), "_", alStr(idx)))
		rest := expandLetOk(alTail(bnds), body, rgs, vgs, (idx + 1))
		return []any{
			alSym("let"),
			[]any{[]any{rsym, alHead(alTail(b))}},
			[]any{
				alSym("match"),
				rsym,
				[]any{
					[]any{
						alSym("or"),
						[]any{alSym("cons"), []any{alSym("quote"), alSym("ok")}, vgs},
						[]any{alSym("cons"), true, vgs},
						[]any{alSym("vec"), []any{alSym("quote"), alSym("ok")}, vgs},
					},
					[]any{alSym("let"), []any{[]any{alHead(b), vgs}}, rest},
				},
				[]any{
					[]any{
						alSym("or"),
						[]any{alSym("cons"), []any{alSym("quote"), alSym("err")}, alSym("_")},
						[]any{alSym("cons"), nil, alSym("_")},
						[]any{alSym("vec"), []any{alSym("quote"), alSym("err")}, alSym("_")},
					},
					rsym,
				},
				[]any{alSym("_"), alQuasiquote(alList(alSym("error"), "let-ok: expected ok/err result"))},
			},
		}
	}
}

// Expands cond-let into nested hygienic let/if checks, requiring (else ...) to be last
// and returning the tested value directly when a clause has no body forms.
// local
func expandCondLet(clauses any, tgs any, idx any) any {
	if (clauses == nil) {
		return nil
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if ((pairp(cl) == nil) || (properListP(cl) == nil)) {
			panic(alCat("cond-let: invalid clause ", formatSexp(cl)))
		} else if (symbolp(alHead(cl)) && alEqual(stringDowncase(alStr(alHead(cl))), "else")) {
			if (!(rem == nil)) {
				panic("cond-let: else clause must be last")
			} else {
				return seqBody(alTail(cl))
			}
		} else if (pairp(alTail(cl)) == nil) {
			panic(alCat("cond-let: clause must be (var expr body...) or (else ...): ", formatSexp(cl)))
		} else {
			var_ := alHead(cl)
			expr := nth(1, cl)
			body := alTail(alTail(cl))
			if (validBinderP(var_) == nil) {
				panic(alCat("cond-let: invalid binding variable ", formatSexp(var_)))
			} else {
				tsym := alSym(alCat(alStr(tgs), alCat("_", alStr(idx))))
				thenExpr := func() any { if (body == nil) { return tsym }; return []any{alSym("let"), []any{[]any{var_, tsym}}, seqBody(body)} }()
				elseExpr := expandCondLet(rem, tgs, (idx + 1))
				return []any{alSym("let"), []any{[]any{tsym, expr}}, []any{alSym("if"), tsym, thenExpr, elseExpr}}
			}
		}
	}
}

// Expands some-> into short-circuiting let/if steps that return nil on the first nil intermediate.
// local
func expandSomeThread(x any, forms any, sgs any, idx any) any {
	if (forms == nil) {
		return x
	} else {
		ssym := alSym(alCat(alStr(sgs), alCat("_", alStr(idx))))
		stepExpr := threadStep(ssym, alHead(forms), "some->")
		rest := alTail(forms)
		nextExpr := func() any { if (rest == nil) { return stepExpr }; return expandSomeThread(stepExpr, rest, sgs, (idx + 1)) }()
		return []any{alSym("let"), []any{[]any{ssym, x}}, []any{alSym("if"), ssym, nextExpr, nil}}
	}
}

// Turns as-> step forms into sequential let* re-bindings of the user-chosen placeholder symbol.
// local
func asThreadBindings(name any, forms any) any {
	if (forms == nil) {
		return nil
	} else {
		return alCons([]any{name, alHead(forms)}, asThreadBindings(name, alTail(forms)))
	}
}

// Expands cond-> test/step pairs into sequential conditional updates, rejecting odd clause counts.
// local
func expandCondThread(acc any, clauses any, vgs any, idx any) any {
	if (clauses == nil) {
		return acc
	} else if (alTail(clauses) == nil) {
		panic("cond->: expected an even number of test/form clauses")
	} else {
		test := alHead(clauses)
		step := alHead(alTail(clauses))
		rest := alTail(alTail(clauses))
		stepExpr := threadStep(acc, step, "cond->")
		branch := []any{alSym("if"), test, stepExpr, acc}
		if (rest == nil) {
			return branch
		} else {
			vsym := alSym(alCat(alStr(vgs), alCat("_", alStr(idx))))
			return []any{alSym("let"), []any{[]any{vsym, branch}}, expandCondThread(vsym, rest, vgs, (idx + 1))}
		}
	}
}

// Pre-validates every (var expr) entry in a binding list for a named macro before expansion.
// local
func checkBndsFor(bnds any, who any) any {
	if (bnds == nil) {
		return true
	} else {
		_b := checkBindingPair(alHead(bnds), who)
		return checkBndsFor(alTail(bnds), who)
	}
}

// Permits callable non-special, non-macro symbols (excluding _) for bind-fn and ADT constructors.
// local
func validFnSymP(s any) any {
	if (validSymP(s) == nil) {
		return nil
	} else {
		low := stringDowncase(alStr(s))
		return ((!(alEqual(low, "_"))) &&
			((stringFind(low, "|", 0) >= 0) ||
				(stringFind(
					"|if|let|let*|cond|case|match|recv-match|and|or|lambda|progn|def|defun|def-|defun-local|defmacro|struct|defstruct|data|module|import|export|bind|mv-let|values|setq|defvar|while|with-arena|catch-return|return-val|par-let|future|->>|macros/when|macros/unless|macros/if-let|macros/when-let|macros/->|macros/doto|macros/let-ok|macros/cond-let|macros/some->|macros/as->|macros/cond->|macros/and-let*|macros/let-result|macros/let-some|macros/newtype|macros/do-with|",
					alCat("|", alCat(low, "|")),
					0,
				) < 0)))
	}
}

// Parses optional (C1 C2) constructor pair plus bindings/body for let-result and let-some,
// validating constructor symbols, proper-list bindings, and non-empty body.
// local
func parseAdtLet(arg1 any, rest any, defC1 any, defC2 any, who any) any {
	hc := (pairp(arg1) &&
		symbolp(alHead(arg1)) &&
		pairp(alTail(arg1)) &&
		symbolp(nth(1, arg1)) &&
		(alTail(alTail(arg1)) == nil))
	c1 := func() any { if alTruthy(hc) { return alHead(arg1) }; return alSym(defC1) }()
	c2 := func() any { if alTruthy(hc) { return nth(1, arg1) }; return alSym(defC2) }()
	bnds := func() any { if alTruthy(hc) { return func() any { if pairp(rest) { return alHead(rest) }; return func() any { panic(alCat(who, ": expected bindings and body")) }() }() }; return arg1 }()
	body := func() any { if alTruthy(hc) { return alTail(rest) }; return rest }()
	if (alTruthy(hc) && (!(alTruthy(validFnSymP(c1)) && alTruthy(validFnSymP(c2))))) {
		panic(alCat(who, ": invalid constructor pair ", formatSexp(arg1)))
	} else if (alTruthy(hc) && alEqual(stringDowncase(alStr(c1)), stringDowncase(alStr(c2)))) {
		panic(alCat(who, ": constructor pair must be distinct ", formatSexp(arg1)))
	} else if (properListP(bnds) == nil) {
		panic(alCat(who, ": bindings must be a proper list"))
	} else if (properListP(body) == nil) {
		panic(alCat(who, ": body must be a proper list"))
	} else if (body == nil) {
		panic(alCat(who, ": expected body"))
	} else {
		_ok := checkBndsFor(bnds, who)
		return []any{c1, c2, bnds, body}
	}
}

// Expands let-result into nested hygienic match forms that short-circuit Err values without re-invoking err-ctor.
// local
func expandLetResult(bnds any, body any, rgs any, idx any, okCtor any, errCtor any) any {
	if (bnds == nil) {
		return seqBody(body)
	} else {
		b := alHead(bnds)
		var_ := alHead(b)
		expr := nth(1, b)
		rsym := alSym(alCat(alStr(rgs), alCat("_", alStr(idx))))
		rest := expandLetResult(alTail(bnds), body, rgs, (idx + 1), okCtor, errCtor)
		return []any{
			alSym("let"),
			[]any{[]any{rsym, expr}},
			[]any{
				alSym("match"),
				rsym,
				[]any{[]any{errCtor, alSym("_")}, rsym},
				adtLetSuccessArm(okCtor, var_, rsym, rest),
			},
		}
	}
}

// Expands let-some into nested hygienic match forms that short-circuit None values without re-invoking none-ctor.
// local
func expandLetSome(bnds any, body any, ogs any, idx any, someCtor any, noneCtor any) any {
	if (bnds == nil) {
		return seqBody(body)
	} else {
		b := alHead(bnds)
		var_ := alHead(b)
		expr := nth(1, b)
		osym := alSym(alCat(alStr(ogs), alCat("_", alStr(idx))))
		rest := expandLetSome(alTail(bnds), body, ogs, (idx + 1), someCtor, noneCtor)
		return []any{
			alSym("let"),
			[]any{[]any{osym, expr}},
			[]any{
				alSym("match"),
				osym,
				[]any{[]any{noneCtor}, osym},
				adtLetSuccessArm(someCtor, var_, osym, rest),
			},
		}
	}
}

// Expands only the required short-circuit checks. A user binding can be the test itself because nil is
// returned unconditionally on failure. A final body-less initializer is already the result.
// local
func expandAndLet(bnds any, body any) any {
	if (bnds == nil) {
		if (body == nil) {
			return []any{alSym("quote"), true}
		} else {
			return seqBody(body)
		}
	} else {
		b := alHead(bnds)
		rem := alTail(bnds)
		var_ := alHead(b)
		if ((rem == nil) && (body == nil)) {
			return alHead(alTail(b))
		} else {
			return []any{alSym("let"), []any{b}, []any{alSym("if"), var_, expandAndLet(rem, body), nil}}
		}
	}
}

// Checks that a symbol is a legal user type or type-parameter name, excluding builtins and '_'.
// local
func validTypeIdentP(s any) any {
	return alAnd(
		validBinderP(s),
		func() any {
			return func() any {
				low := stringDowncase(alStr(s))
				return ((stringFind(low, "|", 0) >= 0) ||
					(stringFind(
						"|any|t|nil|_|?|or|tuple|future|i64|int|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|data|type|module|import|",
						alCat("|", alCat(low, "|")),
						0,
					) < 0))
			}()
		},
	)
}

// Validates generic newtype type parameters and rejects duplicates (case-insensitively, including the type name).
// local
func checkNewtypeTparams(ps any, seen any) any {
	if (ps == nil) {
		return true
	} else {
		tp := alHead(ps)
		low := func() any { if alTruthy(validTypeIdentP(tp)) { return stringDowncase(alStr(tp)) }; return func() any { panic(alCat("newtype: invalid type parameter ", formatSexp(tp))) }() }()
		if alTruthy(member(low, seen)) {
			panic(alCat("newtype: duplicate type parameter ", formatSexp(tp)))
		} else {
			return checkNewtypeTparams(alTail(ps), alCons(low, seen))
		}
	}
}

// Validates a newtype header as either a plain type identifier or (Name tp1 ...) with >=1 unique type params.
// local
func checkNewtypeHdr(hdr any) any {
	if symbolp(hdr) {
		if alTruthy(validTypeIdentP(hdr)) {
			return true
		} else {
			panic(alCat("newtype: invalid type name ", formatSexp(hdr)))
		}
	} else if (pairp(hdr) && alTruthy(properListP(hdr)) && alTruthy(validTypeIdentP(alHead(hdr)))) {
		if pairp(alTail(hdr)) {
			return checkNewtypeTparams(alTail(hdr), []any{stringDowncase(alStr(alHead(hdr)))})
		} else {
			panic(alCat("newtype: generic type header expects at least 1 type parameter ", formatSexp(hdr)))
		}
	} else {
		panic(alCat("newtype: invalid type header ", formatSexp(hdr)))
	}
}

// Permits base type symbols including qualified module types and !-prefixed linear types while rejecting '_'.
// local
func validTypeSymP(s any) any {
	return alAnd(
		symbolp(s),
		func() any {
			return func() any {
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
											(!(alAt(low, (n - 1)) == 47)),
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
																							return alAnd(alEqual(alAt(p, 1), []any{alSym(base)}), func() any { return validSymP(alSym(base)) })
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
														return validSymP(s)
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
			}()
		},
	)
}

// Detects whether any non-final do-with binding shadows a symbol bind-fn so expansion can hoist it safely.
// local
func doWithShadowedP(bfLow any, bnds any) any {
	if ((bnds == nil) || (alTail(bnds) == nil)) {
		return nil
	} else {
		return alOr(
			alEqual(stringDowncase(alStr(alHead(alHead(bnds)))), bfLow),
			func() any {
				return doWithShadowedP(bfLow, alTail(bnds))
			},
		)
	}
}

// Right-folds do-with bindings into nested direct bind calls with fresh hygienic gensyms for '_' discards.
// local
func expandDoWith(bf any, bnds any, body any, dgs any, idx any) any {
	if (bnds == nil) {
		return seqBody(body)
	} else {
		b := alHead(bnds)
		var_ := alHead(b)
		p := func() any { if alEqual(alStr(var_), "_") { return alSym(alCat(alStr(dgs), alCat("_", alStr(idx)))) }; return var_ }()
		k := []any{alSym("lambda"), []any{p}, expandDoWith(bf, alTail(bnds), body, dgs, (idx + 1))}
		return []any{bf, nth(1, b), k}
	}
}

// Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
// macro
func when(cond any, body ...any) any {
	return []any{alSym("if"), cond, seqBody(body), nil}
}

// Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
// macro
func unless(cond any, body ...any) any {
	return []any{alSym("if"), cond, nil, seqBody(body)}
}

// Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
// or evaluates the optional single else expression (default nil) otherwise.
// macro
func ifLet(bnd any, then any, else_ ...any) any {
	_ok := checkBindingPair(bnd, "if-let")
	if (pairp(else_) && pairp(alTail(else_))) {
		panic("if-let: expected at most 1 else expression")
	} else {
		elseExpr := func() any { if (else_ == nil) { return nil }; return alHead(else_) }()
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("val#"), alUnquote(nth(1, bnd)))), alList(alSym("if"), alSym("val#"), alList(alSym("let"), alList(alList(alUnquote(alHead(bnd)), alSym("val#"))), alUnquote(then)), alUnquote(elseExpr))))
	}
}

// Evaluates the binding expression once and runs body with the var bound when truthy, else nil.
// macro
func whenLet(bnd any, body ...any) any {
	_ok := checkBindingPair(bnd, "when-let")
	val := alQuasiquote(alSym("val#"))
	then := func() any { if (body == nil) { return nil }; return []any{alSym("let"), []any{[]any{alHead(bnd), val}}, seqBody(body)} }()
	return []any{alSym("let"), []any{[]any{val, alHead(alTail(bnd))}}, []any{alSym("if"), val, then, nil}}
}

// Thread-first macro: pipes x as the first argument through each successive step form or symbol.
// macro
func to(x any, steps ...any) any {
	return threadFirstLoop(x, steps)
}

// Evaluates expr once, threads it as the first argument into each step, and returns that original value.
// macro
func doto(expr any, steps ...any) any {
	if (steps == nil) {
		return expr
	} else {
		vs := alQuasiquote(alSym("v#"))
		forms := dotoSteps(vs, steps, nil)
		return alCons(alSym("let"), alCons([]any{[]any{vs, expr}}, forms))
	}
}

// Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
// macro
func letOk(bnds any, body ...any) any {
	if (properListP(bnds) == nil) {
		panic("let-ok: bindings must be a proper list")
	} else {
		_ok := checkBndsFor(bnds, "let-ok")
		return expandLetOk(bnds, body, alQuasiquote(alSym("r#")), alQuasiquote(alSym("v#")), 0)
	}
}

// Sequential conditional binding form executing the first truthy clause, with optional final (else ...).
// macro
func condLet(clauses ...any) any {
	return expandCondLet(clauses, alQuasiquote(alSym("t#")), 0)
}

// Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil.
// macro
func someTo(x any, forms ...any) any {
	if (properListP(forms) == nil) {
		panic("some->: steps must be a proper list")
	} else {
		return expandSomeThread(x, forms, alQuasiquote(alSym("s#")), 0)
	}
}

// Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot.
// macro
func asTo(expr any, name any, forms ...any) any {
	if (validBinderP(name) == nil) {
		panic(alCat("as->: invalid binding variable ", formatSexp(name)))
	} else if (properListP(forms) == nil) {
		panic("as->: forms must be a proper list")
	} else if (forms == nil) {
		return expr
	} else {
		return alQuasiquote(alList(alSym("let*"), alList(alList(alUnquote(name), alUnquote(expr)), alUnquoteSplice(asThreadBindings(name, forms))), alUnquote(name)))
	}
}

// Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy.
// macro
func condTo(expr any, clauses ...any) any {
	if (properListP(clauses) == nil) {
		panic("cond->: clauses must be a proper list")
	} else if (clauses == nil) {
		return expr
	} else {
		vgs := alQuasiquote(alSym("v#"))
		v0 := alSym(alCat(alStr(vgs), "_0"))
		return []any{alSym("let"), []any{[]any{v0, expr}}, expandCondThread(v0, clauses, vgs, 1)}
	}
}

// SRFI-2 style short-circuiting sequential let*.
// Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
// immediately without evaluating remaining bindings or body.
// When all bindings are truthy:
//   - non-empty body -> evaluates (progn ,@body)
//   - empty body, non-empty bindings -> returns the last bound var's value
//   - empty bindings and empty body -> returns t
// macro
func andLetStar(bindings any, body ...any) any {
	if (properListP(bindings) == nil) {
		panic("and-let*: bindings must be a proper list")
	} else if (properListP(body) == nil) {
		panic("and-let*: body must be a proper list")
	} else {
		_ok := checkBndsFor(bindings, "and-let*")
		return expandAndLet(bindings, body)
	}
}

// Short-circuiting sequential binder over Result ADTs; defaults to result/Ok and result/Err,
// or accepts an explicit leading (OkCtor ErrCtor) pair for custom or module-local Result types.
// macro
func letResult(arg1 any, rest ...any) any {
	p := parseAdtLet(arg1, rest, "result/Ok", "result/Err", "let-result")
	return expandLetResult(nth(2, p), nth(3, p), alQuasiquote(alSym("r#")), 0, nth(0, p), nth(1, p))
}

// Short-circuiting sequential binder over Option ADTs; defaults to result/Some and result/None,
// or accepts an explicit leading (SomeCtor NoneCtor) pair for custom or module-local Option types.
// macro
func letSome(arg1 any, rest ...any) any {
	p := parseAdtLet(arg1, rest, "result/Some", "result/None", "let-some")
	return expandLetSome(nth(2, p), nth(3, p), alQuasiquote(alSym("o#")), 0, nth(0, p), nth(1, p))
}

// Defines a zero-overhead nominal single-field struct wrapper (top-level only; inside (module ...),
// write (struct Name ((field BaseType))) directly since modules expand before user macros).
// macro
func newtype(hdr any, baseType any, rest ...any) any {
	_h := checkNewtypeHdr(hdr)
	_t := func() any {
		if (alTruthy(validTypeSymP(baseType)) ||
			(pairp(baseType) &&
				alTruthy(properListP(baseType)) &&
				alTruthy(validTypeSymP(alHead(baseType))) &&
				pairp(alTail(baseType)))) {
			return true
		} else {
			panic(alCat("newtype: invalid base type ", formatSexp(baseType)))
		}
	}()
	field := func() any {
		if (rest == nil) {
			return alSym("val")
		} else if (pairp(rest) && (alTail(rest) == nil)) {
			f := alHead(rest)
			if (alTruthy(validBinderP(f)) &&
				(!(alEqual(alStr(f), "_"))) &&
				(!(alEqual(stringDowncase(alStr(f)), "p")))) {
				return f
			} else {
				panic(alCat("newtype: invalid field name ", formatSexp(f)))
			}
		} else {
			panic("newtype: expected (newtype Name BaseType [field-name])")
		}
	}()
	return alQuasiquote(alList(alSym("struct"), alUnquote(hdr), alList(alList(alUnquote(field), alUnquote(baseType)))))
}

// Generic monadic do-notation parameterized by a binary bind function; supports '_' discards,
// direct calls for unshadowed symbol bind-fns, and single-evaluation hoisting even on empty bindings.
// macro
func doWith(bindFn any, bindings any, body ...any) any {
	if (!(alTruthy(validFnSymP(bindFn)) || (pairp(bindFn) && alTruthy(properListP(bindFn))))) {
		panic(alCat("do-with: invalid bind function ", formatSexp(bindFn)))
	} else if (properListP(bindings) == nil) {
		panic("do-with: bindings must be a proper list")
	} else if (properListP(body) == nil) {
		panic("do-with: body must be a proper list")
	} else if (body == nil) {
		panic("do-with: expected body")
	} else {
		_bs := checkBndsFor(bindings, "do-with")
		if (bindings == nil) {
			return []any{alSym("let"), []any{[]any{alQuasiquote(alSym("bf#")), bindFn}}, seqBody(body)}
		} else if (symbolp(bindFn) && (doWithShadowedP(stringDowncase(alStr(bindFn)), bindings) == nil)) {
			return expandDoWith(bindFn, bindings, body, alQuasiquote(alSym("d#")), 0)
		} else {
			bfsym := alQuasiquote(alSym("bf#"))
			return []any{
				alSym("let"),
				[]any{[]any{bfsym, bindFn}},
				expandDoWith(bfsym, bindings, body, alQuasiquote(alSym("d#")), 0),
			}
		}
	}
}

// Emits the success arm, binding '_' lexically instead of treating it as a match wildcard.
// local
func adtLetSuccessArm(ctor any, var_ any, scrutinee any, rest any) any {
	if alEq(var_, alSym("_")) {
		payload := alSym(alCat(alStr(scrutinee), "_value"))
		return []any{[]any{ctor, payload}, []any{alSym("let"), []any{[]any{var_, payload}}, rest}}
	} else {
		return []any{[]any{ctor, var_}, rest}
	}
}

