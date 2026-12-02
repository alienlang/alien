// [Alien pure view (go) | 17 fns, 0 structs | 0 effectful]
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
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

// module macros

// export: when, unless, if-let, when-let, ->, doto, let-ok, cond-let, some->, as->, cond->, and-let*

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
		} else if ((n >= 5) && alEqual(alSub(low, 0, 5), "__xa_")) {
			return nil
		} else if ((n >= 6) && alEqual(alSub(low, 0, 6), "__xam_")) {
			return nil
		} else if ((n >= 7) && alEqual(alSub(low, 0, 7), "xa-std-")) {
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
	if (pairp(bnd) && pairp(alTail(bnd)) && (alTail(alTail(bnd)) == nil) && alTruthy(validBinderP(alHead(bnd)))) {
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

// Rewrites each doto step to take the shared target gensym as its first argument in original order.
// local
func dotoSteps(vsym any, steps any, acc any) any {
	if (steps == nil) {
		return reverse(acc)
	} else {
		return dotoSteps(vsym, alTail(steps), alCons(threadStep(vsym, alHead(steps), "doto"), acc))
	}
}

// Pre-validates every (var expr) entry in a let-ok binding list before expansion.
// local
func checkLetOkBnds(bnds any) any {
	if (bnds == nil) {
		return true
	} else {
		_b := checkBindingPair(alHead(bnds), "let-ok")
		return checkLetOkBnds(alTail(bnds))
	}
}

// Expands let-ok into nested hygienic match forms that short-circuit on err/nil pairs or #(err _)
// and unwrap ok/t payloads, raising a runtime error on any unrecognized result shape.
// local
func expandLetOk(bnds any, body any, rgs any, vgs any, idx any) any {
	if (bnds == nil) {
		return seqBody(body)
	} else {
		b := alHead(bnds)
		var_ := alHead(b)
		expr := nth(1, b)
		rsym := alSym(alCat(alStr(rgs), alCat("_", alStr(idx))))
		vsym := alSym(alCat(alStr(vgs), alCat("_", alStr(idx))))
		rest := expandLetOk(alTail(bnds), body, rgs, vgs, (idx + 1))
		return []any{alSym("let"), []any{[]any{rsym, expr}}, []any{alSym("if"), []any{alSym("match"), rsym, []any{[]any{alSym("or"), []any{alSym("cons"), []any{alSym("quote"), alSym("err")}, alSym("_")}, []any{alSym("cons"), nil, alSym("_")}, []any{alSym("vec"), []any{alSym("quote"), alSym("err")}, alSym("_")}}, []any{alSym("quote"), true}}, []any{alSym("_"), nil}}, rsym, []any{alSym("let"), []any{[]any{var_, []any{alSym("match"), rsym, []any{[]any{alSym("cons"), []any{alSym("quote"), alSym("ok")}, vsym}, vsym}, []any{[]any{alSym("cons"), true, vsym}, vsym}, []any{[]any{alSym("vec"), []any{alSym("quote"), alSym("ok")}, vsym}, vsym}, []any{alSym("_"), []any{alSym("error"), "let-ok: expected ok/err result"}}}}}, rest}}}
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

// Pre-validates every (var expr) entry in an and-let* binding list before expansion.
// local
func checkAndLetBnds(bnds any) any {
	if (bnds == nil) {
		return true
	} else {
		_b := checkBindingPair(alHead(bnds), "and-let*")
		return checkAndLetBnds(alTail(bnds))
	}
}

// Builds the short-circuiting let/if chain for and-let*, yielding the last bound value when
// body is empty or t when both bindings and body are empty.
// local
func expandAndLet(bnds any, body any, vgs any, idx any, lastVsym any) any {
	if (bnds == nil) {
		if (!(body == nil)) {
			return seqBody(body)
		} else if (lastVsym == nil) {
			return []any{alSym("quote"), true}
		} else {
			return lastVsym
		}
	} else {
		b := alHead(bnds)
		var_ := alHead(b)
		expr := nth(1, b)
		vsym := alSym(alCat(alStr(vgs), alCat("_", alStr(idx))))
		rem := alTail(bnds)
		rest := expandAndLet(rem, body, vgs, (idx + 1), vsym)
		thenExpr := func() any { if ((rem == nil) && (body == nil)) { return vsym }; return []any{alSym("let"), []any{[]any{var_, vsym}}, rest} }()
		return []any{alSym("let"), []any{[]any{vsym, expr}}, []any{alSym("if"), vsym, thenExpr, nil}}
	}
}

// Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
// macro
func when(cond any, body ...any) any {
	if (body == nil) {
		return alQuasiquote(alList(alSym("if"), alUnquote(cond), nil, nil))
	} else if (alTail(body) == nil) {
		return alQuasiquote(alList(alSym("if"), alUnquote(cond), alUnquote(alHead(body)), nil))
	} else {
		return alQuasiquote(alList(alSym("if"), alUnquote(cond), alList(alSym("progn"), alUnquoteSplice(body)), nil))
	}
}

// Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
// macro
func unless(cond any, body ...any) any {
	if (body == nil) {
		return alQuasiquote(alList(alSym("if"), alUnquote(cond), nil, nil))
	} else if (alTail(body) == nil) {
		return alQuasiquote(alList(alSym("if"), alUnquote(cond), nil, alUnquote(alHead(body))))
	} else {
		return alQuasiquote(alList(alSym("if"), alUnquote(cond), nil, alList(alSym("progn"), alUnquoteSplice(body))))
	}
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
	if (body == nil) {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("val#"), alUnquote(nth(1, bnd)))), alList(alSym("if"), alSym("val#"), nil, nil)))
	} else if (alTail(body) == nil) {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("val#"), alUnquote(nth(1, bnd)))), alList(alSym("if"), alSym("val#"), alList(alSym("let"), alList(alList(alUnquote(alHead(bnd)), alSym("val#"))), alUnquote(alHead(body))), nil)))
	} else {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("val#"), alUnquote(nth(1, bnd)))), alList(alSym("if"), alSym("val#"), alList(alSym("let"), alList(alList(alUnquote(alHead(bnd)), alSym("val#"))), alList(alSym("progn"), alUnquoteSplice(body))), nil)))
	}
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
		return alQuasiquote(alList(alSym("let"), alList(alList(alUnquote(vs), alUnquote(expr))), alUnquoteSplice(forms), alUnquote(vs)))
	}
}

// Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
// macro
func letOk(bnds any, body ...any) any {
	if (properListP(bnds) == nil) {
		panic("let-ok: bindings must be a proper list")
	} else {
		_ok := checkLetOkBnds(bnds)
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
		_ok := checkAndLetBnds(bindings)
		return expandAndLet(bindings, body, alQuasiquote(alSym("a#")), 0, nil)
	}
}

