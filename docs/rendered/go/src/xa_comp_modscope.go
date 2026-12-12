// [Alien pure view (go) | 95 fns, 0 structs | 16 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }

// Lowercase method names of the `(trait ...)` forms in a module body, as an AVL set.
func xaModOwnTraitMethods(body any, acc any) any {
	if (pairp(body) == nil) {
		return acc
	} else {
		return xaModOwnTraitMethods(
			alTail(body),
			func() any { if alEqual(xaMpmHead(alHead(body)), "trait") { return xaMpmPutSyms(xaModSpecHeads(xaListTailSafe(alHead(body), 2), nil, nil), acc) }; return acc }(),
		)
	}
}

// Method names a trait body declares: a signature names itself by its head, a default method by the name after
// `def`, while a `:super` keyword and the supertrait spec that follows it name no method at all.
func xaModSpecHeads(ms any, skip any, acc any) any {
	if (pairp(ms) == nil) {
		return acc
	} else {
		x := alHead(ms)
		kw := alAnd(
			symbolp(x),
			func() any {
				return alAnd((!(x == nil)), func() any { return xaModKwNameP(alStr(x)) })
			},
		)
		nm := func() any { if (alTruthy(skip) || alTruthy(kw)) { return nil }; return xaModTraitElemName(x) }()
		return xaModSpecHeads(
			alTail(ms),
			kw,
			func() any { if (nm == nil) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Method name of one trait body element, or nil when it declares none.
func xaModTraitElemName(x any) any {
	if (pairp(x) == nil) {
		return nil
	} else if (symbolp(alHead(x)) == nil) {
		return nil
	} else if alTruthy(xaStrIn(stringDowncase(alStr(alHead(x))), "def", "def-", "defun", "defun-local")) {
		return xaDefHdrName(xaListNthSafe(x, 1))
	} else if (stringFind(alStr(alHead(x)), "/", 0) >= 0) {
		return nil
	} else {
		return alHead(x)
	}
}

// Whether a symbol name is a keyword (`:super`).
func xaModKwNameP(s any) any {
	return ((alLen(s) > 1) && alEqual(alSub(s, 0, 1), ":"))
}

// Tail of `x` after `n` elements, or nil when the structure runs out (improper lists included).
func xaListTailSafe(x any, n any) any {
	if (pairp(x) == nil) {
		return nil
	} else if (n <= 0) {
		return x
	} else {
		return xaListTailSafe(alTail(x), (n - 1))
	}
}

// Element `n` of `x`, or nil when `x` is shorter or improper.
func xaListNthSafe(x any, n any) any {
	tl := xaListTailSafe(x, n)
	if pairp(tl) {
		return alHead(tl)
	} else {
		return nil
	}
}

// Adds the lowercase names a `let`-style binding list binds to `bnd`, typed binders `((name T) init)` included.
func xaModUsesBindNames(bs any, bnd any) any {
	if (pairp(bs) == nil) {
		return bnd
	} else {
		return xaModUsesBindNames(alTail(bs), xaModUsesBindOne(xaModUsesBindName(alHead(bs)), bnd))
	}
}

// The name one binding pair binds, plain `(name init)` or typed `((name T) init)`, or nil.
func xaModUsesBindName(b any) any {
	if (pairp(b) == nil) {
		return nil
	} else {
		h := alHead(b)
		if (symbolp(h) && (!(h == nil))) {
			return h
		} else if (pairp(h) && symbolp(alHead(h)) && (!(alHead(h) == nil))) {
			return alHead(h)
		} else {
			return nil
		}
	}
}

// Adds one binder name to `bnd`.
func xaModUsesBindOne(nm any, bnd any) any {
	if (nm == nil) {
		return bnd
	} else {
		return xaAvlPut(stringDowncase(alStr(nm)), true, bnd)
	}
}

// Adds every lowercase symbol of a parameter list or match pattern to `bnd`.
func xaModUsesPatNames(stk any, bnd any) any {
	if (stk == nil) {
		return bnd
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (symbolp(x) && (!(x == nil))) {
			return xaModUsesPatNames(rem, xaAvlPut(stringDowncase(alStr(x)), true, bnd))
		} else if pairp(x) {
			return xaModUsesPatNames(alCons(alHead(x), alCons(alTail(x), rem)), bnd)
		} else {
			return xaModUsesPatNames(rem, bnd)
		}
	}
}

// Pushes each element of `xs` onto the call-head work stack under binder set `bnd`.
func xaModUsesPush(xs any, bnd any, stk any) any {
	if (pairp(xs) == nil) {
		return stk
	} else {
		return xaModUsesPush(alTail(xs), bnd, alCons(alCons(alHead(xs), bnd), stk))
	}
}

// Pushes each clause body of a `match` (`patp`: under the pattern's variables, never its constructor head) or of a
// `case` (its keys are data, and bind nothing).
func xaModUsesClauses(cs any, bnd any, patp any, stk any) any {
	if (pairp(cs) == nil) {
		return stk
	} else {
		return xaModUsesClauses(
			alTail(cs),
			bnd,
			patp,
			func() any {
				c := alHead(cs)
				if (pairp(c) == nil) {
					return stk
				} else {
					return xaModUsesPush(
						xaListTailSafe(c, 1),
						func() any { if alTruthy(patp) { return xaModUsesPatNames(xaModPatVars(alHead(c)), bnd) }; return bnd }(),
						func() any { if alTruthy(patp) { return xaModUsesPush(xaMpatDfltExprs(alHead(c)), bnd, stk) }; return stk }(),
					)
				}
			}(),
		)
	}
}

// The variable positions of a match pattern: every element but a constructor head, which names a data variant.
func xaModPatVars(p any) any {
	if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
		return xaListTailSafe(p, 1)
	} else {
		return []any{p}
	}
}

// Lowercase names called in head position by the work stack's expressions, as an AVL set. Lexically bound names
// (parameters, `let` / `bind` / `lambda` / `match` binders) and quoted data never count: only a call of a free name
// can be captured by a module-scope binding of that name. Threading steps (`->>`, `->`) name functions in argument
// position, and `quasiquote` templates are code wherever they unquote, so both are scanned.
func xaModUsesLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		it := alHead(stk)
		x := alHead(it)
		bnd := alTail(it)
		rem := alTail(stk)
		hn := func() any { if pairp(x) { return xaMpmHead(x) }; return "" }()
		if (pairp(x) == nil) {
			return xaModUsesLoop(rem, acc)
		} else if alTruthy(xaStrIn(hn, "quote", "__xa_vec_lit")) {
			return xaModUsesLoop(rem, acc)
		} else if alEqual(hn, "quasiquote") {
			return xaModUsesLoop(
				xaModUsesPush(xaChkPushQqUnqRaw([]any{alCons(xaListNthSafe(x, 1), 0)}, nil), bnd, rem),
				acc,
			)
		} else if alTruthy(xaStrIn(hn, "let", "let*", "par-let")) {
			return xaModUsesLoop(xaModUsesLet(x, hn, bnd, rem), acc)
		} else if alTruthy(xaStrIn(hn, "lambda", "bind", "mv-let")) {
			return xaModUsesLoop(
				xaModUsesPush(
					xaListTailSafe(x, func() any { if alEqual(hn, "lambda") { return 2 }; return 3 }()),
					xaModUsesPatNames([]any{xaListNthSafe(x, 1)}, bnd),
					func() any { if alEqual(hn, "lambda") { return rem }; return xaModUsesPush([]any{xaListNthSafe(x, 2)}, bnd, rem) }(),
				),
				acc,
			)
		} else if alTruthy(xaStrIn(hn, "match", "recv-match")) {
			return xaModUsesLoop(
				xaModUsesClauses(
					xaListTailSafe(x, 2),
					bnd,
					true,
					xaModUsesPush([]any{xaListNthSafe(x, 1)}, bnd, rem),
				),
				acc,
			)
		} else if alEqual(hn, "case") {
			return xaModUsesLoop(
				xaModUsesClauses(
					xaListTailSafe(x, 2),
					bnd,
					nil,
					xaModUsesPush([]any{xaListNthSafe(x, 1)}, bnd, rem),
				),
				acc,
			)
		} else if alEqual(hn, "cond") {
			return xaModUsesLoop(xaModUsesCondClauses(xaListTailSafe(x, 1), bnd, rem), acc)
		} else if alTruthy(xaStrIn(hn, "->>", "->")) {
			return xaModUsesLoop(xaModUsesSteps(xaListTailSafe(x, 1), bnd, rem), acc)
		} else {
			h := alHead(x)
			nm := func() any { if (symbolp(h) && (!(h == nil))) { return stringDowncase(alStr(h)) }; return nil }()
			acc2 := func() any { if ((nm == nil) || (!(xaSbHasP(nm, bnd) == nil))) { return acc }; return xaAvlPut(nm, true, acc) }()
			return xaModUsesLoop(
				xaModUsesPush(func() any { if pairp(h) { return x }; return xaListTailSafe(x, 1) }(), bnd, rem),
				acc2,
			)
		}
	}
}

// Pushes a `let` family form: the body sees every binder, while a `let*` initializer sees only the binders before
// it and a `let` or `par-let` initializer only the outer ones.
func xaModUsesLet(x any, hn any, bnd any, rem any) any {
	bs := xaListNthSafe(x, 1)
	nb := xaModUsesBindNames(bs, bnd)
	return xaModUsesLetInits(bs, alEqual(hn, "let*"), bnd, xaModUsesPush(xaListTailSafe(x, 2), nb, rem))
}

// Pushes each initializer of a binding list under the binders in scope for it.
func xaModUsesLetInits(bs any, seq any, bnd any, stk any) any {
	if (pairp(bs) == nil) {
		return stk
	} else {
		return xaModUsesLetInits(
			alTail(bs),
			seq,
			func() any { if alTruthy(seq) { return xaModUsesBindOne(xaModUsesBindName(alHead(bs)), bnd) }; return bnd }(),
			xaModUsesPush(xaListTailSafe(alHead(bs), 1), bnd, stk),
		)
	}
}

// Pushes the steps of a `->>` / `->` chain: a bare symbol step names the function the chain calls.
func xaModUsesSteps(xs any, bnd any, stk any) any {
	if (pairp(xs) == nil) {
		return stk
	} else {
		return xaModUsesSteps(
			alTail(xs),
			bnd,
			func() any { if (symbolp(alHead(xs)) && (!(alHead(xs) == nil))) { return alCons(alCons([]any{alHead(xs)}, bnd), stk) }; return alCons(alCons(alHead(xs), bnd), stk) }(),
		)
	}
}

// Pushes every element of each `cond` clause: a clause is a test plus body forms, never a call.
func xaModUsesCondClauses(cs any, bnd any, stk any) any {
	if (pairp(cs) == nil) {
		return stk
	} else {
		return xaModUsesCondClauses(
			alTail(cs),
			bnd,
			func() any { if pairp(alHead(cs)) { return xaModUsesPush(alHead(cs), bnd, stk) }; return stk }(),
		)
	}
}

// Body forms of a definition: the `-> <type>` return annotation and the effect tags that follow it name types and
// effects, not calls, so the scanner starts after them.
func xaModDefBody(rest any) any {
	if (pairp(rest) == nil) {
		return nil
	} else if (symbolp(alHead(rest)) && alEqual(alStr(alHead(rest)), "->")) {
		return xaModDefBody(xaListTailSafe(rest, 2))
	} else if alTruthy(xaModEffFormP(alHead(rest))) {
		return xaModDefBody(alTail(rest))
	} else {
		return rest
	}
}

// Whether a form is an effect tag (`!io`) or a list of them.
func xaModEffFormP(x any) any {
	if (symbolp(x) && (!(x == nil))) {
		return xaModBangNameP(alStr(x))
	} else if (pairp(x) && symbolp(alHead(x)) && (!(alHead(x) == nil))) {
		return xaModBangNameP(alStr(alHead(x)))
	} else {
		return nil
	}
}

// Whether a symbol name starts with `!`.
func xaModBangNameP(s any) any {
	return ((alLen(s) > 1) && alEqual(alSub(s, 0, 1), "!"))
}

// Adds the lowercase parameter names of a definition header's parameter list to `bnd`.
func xaModUsesParamNames(ps any, bnd any) any {
	if (pairp(ps) == nil) {
		return bnd
	} else {
		return xaModUsesParamNames(
			alTail(ps),
			func() any {
				p := alHead(ps)
				if (symbolp(p) && (!(p == nil))) {
					return xaAvlPut(stringDowncase(alStr(p)), true, bnd)
				} else if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
					return xaAvlPut(stringDowncase(alStr(alHead(p))), true, bnd)
				} else {
					return bnd
				}
			}(),
		)
	}
}

// Call heads of one module-body form: a definition's body under its parameter names, an impl block's methods, or a
// top-level expression. A `defmacro` body is walked raw (every symbol of a template can become a call head), and
// declarations and `import` / `export` clauses name nothing the body calls.
func xaModFormUses(f any, acc any) any {
	hn := xaMpmHead(f)
	if alTruthy(xaStrIn(hn, "import", "export", "type")) {
		return acc
	} else if alTruthy(xaStrIn(hn, "struct", "defstruct")) {
		return xaModUsesLoop(xaModUsesSpecs(xaListTailSafe(f, 2), nil, nil), acc)
	} else if alEqual(hn, "data") {
		return xaModUsesLoop(xaModUsesVariantSpecs(xaListTailSafe(f, 2), nil), acc)
	} else if alEqual(hn, "trait") {
		return xaModTraitUses(xaListTailSafe(f, 2), acc)
	} else if (alEqual(hn, "defmacro") && pairp(alTail(f))) {
		return xaMpmSymSetLoop([]any{xaListTailSafe(f, 2)}, acc)
	} else if (alTruthy(xaStrIn(hn, "def", "def-", "defun", "defun-local")) && pairp(alTail(f))) {
		bnd := xaModUsesParamNames(xaListNthSafe(f, 2), nil)
		return xaModUsesLoop(
			xaModUsesPush(
				xaModDefBody(xaListTailSafe(f, 3)),
				bnd,
				xaModUsesSpecs(xaListNthSafe(f, 2), bnd, nil),
			),
			acc,
		)
	} else if (alEqual(hn, "impl") && pairp(alTail(f))) {
		return xaModImplUses(xaListTailSafe(f, 2), acc)
	} else {
		return xaModUsesLoop([]any{alCons(f, nil)}, acc)
	}
}

// Pushes the refinement predicate of each `(name type pred ...)` spec: a predicate is code, a type is not.
func xaModUsesSpecs(ps any, bnd any, stk any) any {
	if (pairp(ps) == nil) {
		return stk
	} else {
		return xaModUsesSpecs(
			alTail(ps),
			bnd,
			func() any { if pairp(alHead(ps)) { return xaModUsesPush(xaListTailSafe(alHead(ps), 2), bnd, stk) }; return stk }(),
		)
	}
}

// Pushes the refinement predicates of every variant's fields in a `data` declaration.
func xaModUsesVariantSpecs(vs any, stk any) any {
	if (pairp(vs) == nil) {
		return stk
	} else {
		return xaModUsesVariantSpecs(
			alTail(vs),
			func() any { if pairp(alHead(vs)) { return xaModUsesSpecs(xaListTailSafe(alHead(vs), 1), nil, stk) }; return stk }(),
		)
	}
}

// Call heads of the default method bodies a trait declaration carries; its signatures declare no calls.
func xaModTraitUses(ms any, acc any) any {
	if (pairp(ms) == nil) {
		return acc
	} else {
		return xaModTraitUses(
			alTail(ms),
			func() any {
				if (pairp(alHead(ms)) &&
					symbolp(alHead(alHead(ms))) &&
					alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(ms)))), "def", "def-", "defun", "defun-local"))) {
					return xaModFormUses(alHead(ms), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Call heads of an impl block's method definitions.
func xaModImplUses(ms any, acc any) any {
	if (pairp(ms) == nil) {
		return acc
	} else {
		return xaModImplUses(
			alTail(ms),
			func() any { if pairp(alHead(ms)) { return xaModFormUses(alHead(ms), acc) }; return acc }(),
		)
	}
}

// Call heads of a whole module body.
func xaModBodyUses(body any, acc any) any {
	if (pairp(body) == nil) {
		return acc
	} else {
		return xaModBodyUses(alTail(body), xaModFormUses(alHead(body), acc))
	}
}

// Adds each name of `ks` the module body calls to `acc` as `name -> "<what> in module <mname>"`, skipping the
// methods of its own traits (`own`), which shadow a top-level trait's method of the same name by design; `pfx` is
// nil for the body's own definitions and macros or the module an unqualified import binds `ks` from.
func xaModScopeBinds(ks any, own any, uses any, pfx any, mname any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaModScopeBinds(
			alTail(ks),
			own,
			uses,
			pfx,
			mname,
			func() any {
				if (alTruthy(xaSbHasP(alHead(ks), own)) || (xaSbHasP(alHead(ks), uses) == nil)) {
					return acc
				} else {
					return xaAvlPut(
						alHead(ks),
						alCat(func() any { if (pfx == nil) { return alCat("the definition of ", alHead(ks)) }; return alCat("imported ", alCat(pfx, alCat("/", alHead(ks)))) }(), alCat(" in module ", mname)),
						acc,
					)
				}
			}(),
		)
	}
}

// Adds the names each unqualified `(import ...)` clause of a module body binds and calls (`:only` names, or every
// export when there is neither `:as` nor `:only`) to `acc` through `xa-mod-scope-binds`.
func xaModImportBinds(body any, modmap any, uses any, mname any, acc any) any {
	if (pairp(body) == nil) {
		return acc
	} else {
		f := alHead(body)
		tname := func() any { if (alEqual(xaMpmHead(f), "import") && pairp(alTail(f)) && symbolp(nth(1, f))) { return stringDowncase(alStr(nth(1, f))) }; return nil }()
		mhit := func() any { if (tname == nil) { return nil }; return xaAvlGet(tname, modmap) }()
		expmap := func() any { if (mhit == nil) { return nil }; return nth(0, alTail(mhit)) }()
		opts := func() any { if (mhit == nil) { return nil }; return xaModParseImpOpts(alTail(alTail(f)), tname, expmap, nil, nil, nil) }()
		ks := func() any {
			if ((opts == nil) || (!(nth(0, opts) == nil))) {
				return nil
			} else {
				return xaAvlKeysStk(
					[]any{func() any { if alTruthy(nth(2, opts)) { return nth(1, opts) }; return expmap }()},
					nil,
				)
			}
		}()
		return xaModImportBinds(
			alTail(body),
			modmap,
			uses,
			mname,
			xaModScopeBinds(ks, nil, uses, tname, mname, acc),
		)
	}
}

// Every unqualified name the `(module ...)` bodies of `forms` bind and call, merged into one map
// `name -> "<what> in module <m>"` for the trait-method capture checks.
func xaModScopeBindsAll(forms any, modmap any, acc any) any {
	if (pairp(forms) == nil) {
		return acc
	} else {
		f := alHead(forms)
		mname := func() any { if (alEqual(xaMpmHead(f), "module") && pairp(alTail(f)) && symbolp(nth(1, f))) { return stringDowncase(alStr(nth(1, f))) }; return nil }()
		mhit := func() any { if (mname == nil) { return nil }; return xaAvlGet(mname, modmap) }()
		body := func() any { if (mhit == nil) { return nil }; return alTail(alTail(f)) }()
		uses := func() any { if (mhit == nil) { return nil }; return xaModBodyUses(body, nil) }()
		return xaModScopeBindsAll(
			alTail(forms),
			modmap,
			func() any {
				if (uses == nil) {
					return acc
				} else {
					return xaModImportBinds(
						body,
						modmap,
						uses,
						mname,
						xaModScopeBinds(
							xaAvlKeysStk([]any{nth(1, alTail(mhit))}, nil),
							xaModOwnTraitMethods(body, nil),
							uses,
							nil,
							mname,
							acc,
						),
					)
				}
			}(),
		)
	}
}

// Module-scope bindings of a unit's own modules, collected before macro expansion flattens them so every wave's
// macro-generated top-level `(trait ...)` is checked against them too (`xa-umac-chk-scope-traits`).
func xaModScopeBindMap(forms any, ifm any) any {
	outerTypes := xaModIfmTypes(ifm, nil)
	seedMods := xaModIfmMods(ifm, nil)
	globalTypes := xaModPrescanTypes(forms, outerTypes)
	globalDecls := xaModPutTdecls(xaAvlKeysStk([]any{globalTypes}, nil), globalTypes, nil)
	modExptyps := xaModPrescanModExptyps(
		forms,
		xaModSeedExptyps(xaAvlKeysStk([]any{seedMods}, nil), seedMods, nil),
	)
	col := xaModCollectLoop(forms, seedMods, nil, nil, nil, globalDecls, modExptyps)
	return xaModScopeBindsAll(forms, nth(0, col), nil)
}

// A trait method visible in a module body (a top-level trait's, or one a sibling interface seeds) may not be called
// there under a name an unqualified binding of that body takes (a definition, a macro or an unqualified import),
// exactly as at the top level: the binding would silently capture the call.
func xaModChkScopeTraits(forms any, ifm any, modmap any) any {
	binds := func() any { if (modmap == nil) { return nil }; return xaModScopeBindsAll(forms, modmap, nil) }()
	if (binds == nil) {
		return true
	} else {
		return xaUmacChkScopeTraits(
			func() any { if (ifm == nil) { return forms }; return xaAppendFast(forms, ifm) }(),
			binds,
		)
	}
}

// Rejects any top-level trait of `forms`, written or emitted by a macro wave, whose method name a module-scope
// binding of `binds` takes and calls.
func xaUmacChkScopeTraits(forms any, binds any) any {
	if (binds == nil) {
		return true
	} else {
		hit := xaTrMacroHit(xaModTraitForms(forms, nil), binds)
		if (hit == nil) {
			return true
		} else {
			panic(alCat("Trait error: method ", alCat(alHead(hit), alCat(" of trait ", alCat(alTail(hit), alCat(" collides with ", alTail(xaAvlGet(alHead(hit), binds))))))))
		}
	}
}

// The top-level `(trait ...)` forms and seeded `__xa_trait_meta` records of `forms`, in order.
func xaModTraitForms(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return reverse(acc)
	} else {
		hn := xaMpmHead(alHead(forms))
		return xaModTraitForms(
			alTail(forms),
			func() any { if alTruthy(xaStrIn(hn, "trait", "__xa_trait_meta", "__xa_trait_meta2")) { return alCons(alHead(forms), acc) }; return acc }(),
		)
	}
}

// Union the unit's written module privacy with its authenticated expansion metadata; written ownership wins.
func xaModUnitPrivmap(forms any, ifm any, xme any) any {
	own := func() any { if alTruthy(xaModHasFormsP(forms)) { return alTail(xaModUnitIface(forms, ifm)) }; return nil }()
	if (xme == nil) {
		return own
	} else {
		return xaModPrivUnion(xaAvlKeysStk([]any{xme}, nil), xme, own)
	}
}

// Adds the entries of `src` that `dst` does not already own.
func xaModPrivUnion(ks any, src any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		return xaModPrivUnion(
			alTail(ks),
			src,
			func() any { if (xaAvlGet(alHead(ks), dst) == nil) { return xaAvlPut(alHead(ks), alTail(xaAvlGet(alHead(ks), src)), dst) }; return dst }(),
		)
	}
}

// Write privacy, optional vector aliases, and optional module interface metas in the authenticated XME payload.
func xaModPrivmetaSrcEx(privmap any, aliases any, modMetas any) any {
	if ((privmap == nil) && (aliases == nil) && (modMetas == nil)) {
		return nil
	} else {
		pm := []any{alSym("quote"), xaModPrivAlist(xaAvlKeysStk([]any{privmap}, nil), privmap, nil)}
		if (!(modMetas == nil)) {
			return []any{
				alSym("__xa_mod_priv_meta"),
				pm,
				[]any{alSym("quote"), aliases},
				[]any{alSym("quote"), xaXaoModMetasToEntries(modMetas, nil)},
			}
		} else if (aliases == nil) {
			return []any{alSym("__xa_mod_priv_meta"), pm}
		} else {
			return []any{alSym("__xa_mod_priv_meta"), pm, []any{alSym("quote"), aliases}}
		}
	}
}

// Write privacy and optional vector aliases only in the authenticated XME payload, never ordinary source text.
func xaModPrivmetaSrc(privmap any, aliases any) any {
	return xaModPrivmetaSrcEx(privmap, aliases, nil)
}

// `((name . owner) ...)` of a privacy map, in canonical key order.
func xaModPrivAlist(ks any, privmap any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		return xaModPrivAlist(
			alTail(ks),
			privmap,
			alCons(alCons(alHead(ks), alTail(xaAvlGet(alHead(ks), privmap))), acc),
		)
	}
}

// Whether `forms` carry a top-level privacy record.
func xaModHasPrivmetaP(forms any) any {
	if (pairp(forms) == nil) {
		return nil
	} else if alEqual(xaMpmHead(alHead(forms)), "__xa_mod_priv_meta") {
		return true
	} else {
		return xaModHasPrivmetaP(alTail(forms))
	}
}

// Decode authenticated XME records into `(list forms privmap mod-metas)` with shared vector identity restored.
func xaModXaoXmeMeta(forms any) any {
	if (xaModHasPrivmetaP(forms) == nil) {
		return []any{forms, nil, nil}
	} else {
		return xaModXaoPrivmetaLoop(forms, nil, nil, nil, nil)
	}
}

// Decode the authenticated XME records, returning `(forms . privmap)` with shared vector identity restored.
func xaModXaoPrivmeta(forms any) any {
	r := xaModXaoXmeMeta(forms)
	return alCons(nth(0, r), nth(1, r))
}

// Separate metadata from code before restoring aliases; ordinary compiler entry points reject the record.
func xaModXaoPrivmetaLoop(forms any, pm any, aliases any, mods any, acc any) any {
	if (pairp(forms) == nil) {
		return []any{xaXmeRestoreAliases(reverse(acc), aliases), pm, mods}
	} else {
		f := alHead(forms)
		if alEqual(xaMpmHead(f), "__xa_mod_priv_meta") {
			a := xaListNthSafe(f, 2)
			m := xaListNthSafe(f, 3)
			nmods := func() any { if (pairp(m) && alEq(alHead(m), alSym("quote"))) { return xaAppendFast(mods, xaXaoReadPreMods(xaListNthSafe(m, 1), nil)) }; return mods }()
			return xaModXaoPrivmetaLoop(
				alTail(forms),
				xaModPrivFromSrc(xaListNthSafe(f, 1), pm),
				func() any { if (pairp(a) && alEq(alHead(a), alSym("quote"))) { return xaListNthSafe(a, 1) }; return aliases }(),
				nmods,
				acc,
			)
		} else {
			return xaModXaoPrivmetaLoop(alTail(forms), pm, aliases, mods, alCons(f, acc))
		}
	}
}

// Rebuilds a privacy map from the `((name . owner) ...)` alist a printed record carries; entries of any other shape
// are ignored, and a hand-written record can only make more names private, never fewer.
func xaModPrivFromSrc(x any, pm any) any {
	return xaModPrivPutAlist(
		func() any { if (alEqual(xaMpmHead(x), "quote") && pairp(alTail(x))) { return xaListNthSafe(x, 1) }; return x }(),
		pm,
	)
}

// Accumulating half of `xa-mod-priv-from-src`.
func xaModPrivPutAlist(al any, pm any) any {
	if (pairp(al) == nil) {
		return pm
	} else {
		return xaModPrivPutAlist(
			alTail(al),
			func() any {
				e := alHead(al)
				if (pairp(e) && stringp(alHead(e)) && stringp(alTail(e))) {
					return xaAvlPut(alHead(e), alTail(e), pm)
				} else {
					panic("Module error: malformed module privacy record")
				}
			}(),
		)
	}
}

// Leading `(module ...)` forms of `forms` and the forms after them: `(mods . rest)`.
func xaMppSplit(forms any, acc any) any {
	if (pairp(forms) && alEqual(xaMpmHead(alHead(forms)), "module")) {
		return xaMppSplit(alTail(forms), alCons(alHead(forms), acc))
	} else {
		return alCons(reverse(acc), forms)
	}
}

// True when no form of `forms` is a `(module ...)` declaration.
func xaMppNoModsP(forms any) any {
	if (pairp(forms) == nil) {
		return true
	} else if alEqual(xaMpmHead(alHead(forms)), "module") {
		return nil
	} else {
		return xaMppNoModsP(alTail(forms))
	}
}

// Body forms of module `mname` without the definitions the reference expansion pruned (`mname/name` absent from
// `rdefs`, e.g. helpers only its macros called).
func xaMppKeepDefs(body any, mname any, rdefs any, acc any) any {
	if (pairp(body) == nil) {
		return reverse(acc)
	} else {
		nm := xaUmacAnyDefName(alHead(body))
		return xaMppKeepDefs(
			alTail(body),
			mname,
			rdefs,
			func() any { if ((!(nm == nil)) && (xaAvlGet(alCat(mname, alCat("/", nm)), rdefs) == nil)) { return acc }; return alCons(alHead(body), acc) }(),
		)
	}
}

// Header clauses with the macro names of `mset` dropped from every `(export ...)`: the expansion consumed the macros.
func xaMppHdrs(hdrs any, mset any, acc any) any {
	if (hdrs == nil) {
		return reverse(acc)
	} else {
		f := alHead(hdrs)
		return xaMppHdrs(
			alTail(hdrs),
			mset,
			alCons(func() any { if alEqual(xaMpmHead(f), "export") { return alCons(alHead(f), xaMppDropSyms(alTail(f), mset, nil)) }; return f }(), acc),
		)
	}
}

// Elements of `syms` other than symbols naming a key of `mset`.
func xaMppDropSyms(syms any, mset any, acc any) any {
	if (pairp(syms) == nil) {
		return reverse(acc)
	} else {
		return xaMppDropSyms(
			alTail(syms),
			mset,
			func() any {
				if (symbolp(alHead(syms)) &&
					(!(alHead(syms) == nil)) &&
					(!(xaAvlGet(stringDowncase(alStr(alHead(syms))), mset) == nil))) {
					return acc
				} else {
					return alCons(alHead(syms), acc)
				}
			}(),
		)
	}
}

// Expands a module body's own macros in isolation, as Tier 1 does (`xa-mpm-body-prep`, the waves, `xa-mpm-body-post`),
// returning `(t . expanded-body)`, or nil when any step rejects the body.
// !caps: (!try !jit)
func xaMppExpandBody(body any) any {
	pr := xaTry(
		func() any {
			return xaMpmBodyPrep(body)
		},
	)
	if (!(alEqual(alAt(pr, 0), alSym("ok")))) {
		return nil
	} else {
		res := xaUmacRunPassTryMpm(
			body,
			alAt(pr, 1),
			0,
			nil,
			xaUmacTotalFuel(),
			nil,
			nil,
			xaMpmSymSetLoop([]any{body}, nil),
		)
		if (alHead(res) == nil) {
			return nil
		} else {
			po := xaTry(
				func() any {
					return xaMpmBodyPost(alHead(alTail(res)), alTail(alTail(res)))
				},
			)
			if alEqual(alAt(po, 0), alSym("ok")) {
				return alCons(true, alAt(po, 1))
			} else {
				return nil
			}
		}
	}
}

// Module form `mf` with its own macros expanded inside its body and the definitions the reference expansion pruned
// dropped (`xa-mpp-keep-defs`), or nil when its body cannot be expanded on its own.
// !caps: (!try !jit)
func xaMppModule(mf any, rdefs any) any {
	sp := xaTry(
		func() any {
			return xaMpmSplitBody(alTail(alTail(mf)), nil, nil)
		},
	)
	if (!(alEqual(alAt(sp, 0), alSym("ok")))) {
		return nil
	} else {
		hdrs := alHead(alAt(sp, 1))
		body := alTail(alAt(sp, 1))
		mset := xaMpmMacroNames(body, nil)
		eb := func() any { if (mset == nil) { return alCons(true, body) }; return xaMppExpandBody(body) }()
		if (eb == nil) {
			return nil
		} else {
			return alCons(alSym("module"), alCons(nth(1, mf), xaAppendFast(
				xaMppHdrs(hdrs, mset, nil),
				xaMppKeepDefs(alTail(eb), stringDowncase(alStr(nth(1, mf))), rdefs, nil),
			)))
		}
	}
}

// `xa-mpp-module` of every leading module form, `(t . modules)`, or nil if any of them fails.
// !caps: (!try !jit)
func xaMppModules(mods any, rdefs any, acc any) any {
	if (mods == nil) {
		return alCons(true, reverse(acc))
	} else {
		m2 := xaMppModule(alHead(mods), rdefs)
		if (m2 == nil) {
			return nil
		} else {
			return xaMppModules(alTail(mods), rdefs, alCons(m2, acc))
		}
	}
}

// `(import <mod> :only ())` for each module of `mods`: canonical qualified access with no unqualified binding.
func xaMppImports(mods any, acc any) any {
	if (mods == nil) {
		return reverse(acc)
	} else {
		return xaMppImports(
			alTail(mods),
			alCons([]any{alSym("import"), nth(1, alHead(mods)), alSym(":only"), nil}, acc),
		)
	}
}

// `xs` without its first `n` elements.
func xaMppDrop(xs any, n any) any {
	if ((n <= 0) || (pairp(xs) == nil)) {
		return xs
	} else {
		return xaMppDrop(alTail(xs), (n - 1))
	}
}

// Module-preserving source of `forms0` equal (up to gensym numbering) to its flattened reference expansion `ref`, or
// nil: the leading modules stay `(module ...)` forms (own macros expanded inside, as in Tier 1), the rest comes from
// `ref`. Flattened text loses the privacy only `__xa_mod_priv_meta` gives struct/data/trait helpers, so a Tier-2
// cached build of it would export what the direct build keeps private; macro-free programs print the same way, so a
// Tier-1 pre-expanded bundle and its uncached original give identical `--expand-macros` text.
// !caps: (!try !jit)
func xaMppSource(forms0 any, ref any) any {
	forms := xaNormVecLits(forms0)
	sp := xaMppSplit(forms, nil)
	mods := alHead(sp)
	mr := func() any { if ((mods == nil) || (xaMppNoModsP(alTail(sp)) == nil)) { return nil }; return xaMppModules(mods, xaMpmDefNames(ref, nil), nil) }()
	fr := func() any {
		if (mr == nil) {
			return nil
		} else {
			return xaTry(
				func() any {
					return xaMpmFlatten(alTail(mr))
				},
			)
		}
	}()
	if ((fr == nil) || (!(alEqual(alAt(fr, 0), alSym("ok"))))) {
		return nil
	} else {
		cand := xaAppendFast(
			alTail(mr),
			xaAppendFast(xaMppImports(mods, nil), xaMppDrop(ref, xaListLen(alAt(fr, 1)))),
		)
		txt := xaFmtSrcProgLoop(cand, nil, xaStdLparen(), xaStdRparen())
		chk := xaTry(
			func() any {
				back := xaNormVecLits(xaStdParseLisp(txt))
				if alTruthy(xaUmacHasDefmacroP(back)) {
					return nil
				} else {
					return xaExpandProgram(back)
				}
			},
		)
		if (alEqual(alAt(chk, 0), alSym("ok")) &&
			(!(alAt(chk, 1) == nil)) &&
			alTruthy(xaMpmAlphaEq(xaNormVecLits(ref), xaNormVecLits(alAt(chk, 1))))) {
			return txt
		} else {
			return nil
		}
	}
}

// The private `(name . owning-module)` a lowercase name resolves to in `privmap`, or nil. An impl helper
// `__xat_impl_*` is as private as the trait it implements, and a specialization or check copy
// `<mod>/<fn>__xat_<suffix>` as its template `<mod>/<fn>`, so a macro synthesizing such a name reaches nothing
// the module keeps private.
func xaModPrivHit(low any, privmap any) any {
	hit := xaAvlGet(low, privmap)
	if (!(hit == nil)) {
		return alCons(low, alTail(hit))
	} else {
		tr := xaTrHelperTrait(low)
		cut := func() any { if (tr == nil) { return xaTrLastXat(low, 0, -1) }; return -1 }()
		if (!(tr == nil)) {
			if (stringFind(tr, "/", 0) < 0) {
				return nil
			} else {
				return xaModPrivHit(tr, privmap)
			}
		} else if ((cut > 0) && (stringFind(low, "/", 0) >= 0)) {
			return xaModPrivHit(alSub(low, 0, cut), privmap)
		} else {
			return nil
		}
	}
}

// Drops the `__xa_trait_meta` / impl records of traits a module keeps private, so a sibling unit never sees (or can
// name) a trait its owner does not export. A private trait named in a public signature stays visible so that
// signature keeps typechecking, matched by its full `<module>/<trait>` name: an unrelated public type of the same
// base name must not republish it.
func xaXifPubTraitMetas(metas any, privmap any, sigTypes any, acc any) any {
	if (privmap == nil) {
		return metas
	} else if (pairp(metas) == nil) {
		return reverse(acc)
	} else {
		m := alHead(metas)
		nm := func() any { if (pairp(m) && pairp(alTail(m)) && stringp(nth(1, m))) { return stringDowncase(nth(1, m)) }; return nil }()
		keep := ((nm == nil) || (xaModPrivHit(nm, privmap) == nil) || (!(xaSbHasP(nm, sigTypes) == nil)))
		return xaXifPubTraitMetas(
			alTail(metas),
			privmap,
			sigTypes,
			func() any { if alTruthy(keep) { return alCons(m, acc) }; return acc }(),
		)
	}
}

// Print the canonical macro expansion for tooling, preserving module structure when possible.
// !caps: (!try !jit)
func xaExpandProgramSource(forms0 any) any {
	return xaExpandProgramSourceMode(forms0, nil)
}

// Return only the nocache marker when the expansion cannot be safely read back for compilation.
// !caps: (!try !jit)
func xaExpandProgramSourceCacheable(forms0 any) any {
	return xaExpandProgramSourceMode(forms0, true)
}

// Share the source printer, but let tooling request text even when flattening loses privacy or vector identity.
// !caps: (!try !jit)
func xaExpandProgramSourceMode(forms0 any, cacheable any) any {
	fp := xaExpandProgramPm(forms0, nil)
	forms := alHead(fp)
	if (forms == nil) {
		return ""
	} else if (alTruthy(cacheable) && alTruthy(xaEsqLoop(forms, map[any]any{}))) {
		return ";; xa-nocache: shared vector literal\n"
	} else {
		mp := xaMppSource(forms0, forms)
		if stringp(mp) {
			return mp
		} else {
			losesP := xaModFlatDropsPrivacyP(forms, alTail(fp))
			if (alTruthy(cacheable) && alTruthy(losesP)) {
				return ";; xa-nocache: flattened module privacy\n"
			} else {
				return alCat(func() any { if alTruthy(losesP) { return xaModNocacheMarker() }; return "" }(), xaFmtSrcProgLoop(forms, nil, xaStdLparen(), xaStdRparen()))
			}
		}
	}
}

// Whether flattening `forms` loses privacy the expansion knew: a definition keeps it as `defun-local`, but a
// `struct`, `data`, `trait` or `impl` declaration of a module with private names expands into helpers only the
// privacy map can mark, so text carrying one is not reusable.
func xaModFlatDropsPrivacyP(forms any, privmap any) any {
	if (privmap == nil) {
		return nil
	} else {
		return xaModFlatDeclP(forms, xaModPrivOwners(xaAvlKeysStk([]any{privmap}, nil), privmap, nil))
	}
}

// The set of modules that own a private name.
func xaModPrivOwners(ks any, privmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaModPrivOwners(alTail(ks), privmap, xaAvlPut(alTail(xaAvlGet(alHead(ks), privmap)), true, acc))
	}
}

// Whether any flattened declaration belongs to a module of `owners`.
func xaModFlatDeclP(forms any, owners any) any {
	if (pairp(forms) == nil) {
		return nil
	} else if alTruthy(xaModDeclOwnerP(alHead(forms), owners)) {
		return true
	} else {
		return xaModFlatDeclP(alTail(forms), owners)
	}
}

// Whether one form declares a `struct`, `data`, `trait` or `impl` owned by a module of `owners`.
func xaModDeclOwnerP(f any, owners any) any {
	hn := xaMpmHead(f)
	hdr := func() any { if alTruthy(xaStrIn(hn, "struct", "defstruct", "data", "trait", "impl")) { return xaListNthSafe(f, 1) }; return nil }()
	nm0 := func() any { if pairp(hdr) { return alHead(hdr) }; return hdr }()
	nm := func() any { if (symbolp(nm0) && (!(nm0 == nil))) { return stringDowncase(alStr(nm0)) }; return nil }()
	sl := func() any { if (nm == nil) { return -1 }; return xaModLastSlash(nm, 0, -1) }()
	return ((sl > 0) && (!(xaSbHasP(alSub(nm, 0, sl), owners) == nil)))
}

// Leading comment line marking printed source whose module privacy the flattening dropped: the CLI never caches it.
func xaModNocacheMarker() any {
	return ";; xa-mod-flat: module privacy is not preserved in this flattened expansion; not cacheable\n"
}

// Checks a symbol against `privmap` (through `xa-mod-priv-hit`) and raises a privacy error if referenced from
// outside its owning module.
func xaModPrivFail(low any, privmap any, ownmod any) any {
	hit := xaModPrivHit(low, privmap)
	if ((hit == nil) || ((!(ownmod == nil)) && alEqual(alTail(hit), ownmod))) {
		return true
	} else {
		nm := alHead(hit)
		sl := xaModLastSlash(nm, 0, -1)
		mem := func() any { if (sl < 0) { return nm }; return alSub(nm, (sl + 1), alLen(nm)) }()
		panic(alCat("Module error: symbol ", alCat(mem, alCat(" is not exported by module ", alTail(hit)))))
	}
}

// Program frontend expansion returning `(forms . privmap)`: the privacy map of this unit's `(module ...)` forms, or
// the one a cached or cross-unit expansion carried in its `(__xa_mod_priv_meta ...)` record, so the caller can
// localize the struct, data and trait helpers that `xa-prep-forms-opts` generates after this point.
// !caps: !jit
func xaExpandProgramPm(forms0 any, ifm any) any {
	if alTruthy(xaUmacHasDefmacroP(forms0)) {
		return xaExpandUserMacrosPm(forms0, nil, ifm)
	} else {
		forms := xaNormVecLits(forms0)
		spm := nil
		_chk := xaCheckNoInternalOps(forms)
		_chkx := xaUmacChkNoXamDefs(forms)
		_nchk := xaModChkNestedModimp(forms)
		hasm := xaModHasFormsP(forms)
		if (hasm == nil) {
			return alCons(xaNtDesugarForms(forms), spm)
		} else {
			ex := xaExpandModulesIf(xaNtDesugarForms(forms), ifm)
			pm := nth(1, xaModFindPrivmeta(ex, nil, nil, nil, nil))
			return alCons(xaModEnforcePrivs(ex), func() any { if (pm == nil) { return spm }; return pm }())
		}
	}
}

// Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
// !caps: !jit
func xaExpandProgramIf(forms0 any, ifm any) any {
	return alHead(xaExpandProgramPm(forms0, ifm))
}

// Rejects a top-level `(trait (Name ...) ...)` that a macro wave produced (or a module macro left in a `__xa_mod_top`
// wrapper) whose name an unqualified top-level import binds, exactly as module flattening rejects a written one.
func xaUmacChkTraitNames(forms any, unqual any) any {
	if ((unqual == nil) || (pairp(forms) == nil)) {
		return true
	} else {
		f0 := alHead(forms)
		f := func() any { if (alEqual(xaMpmHead(f0), "__xa_mod_top") && pairp(alTail(f0)) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		hdr := func() any { if (alEqual(xaMpmHead(f), "trait") && pairp(alTail(f))) { return nth(1, f) }; return nil }()
		tn := func() any { if (pairp(hdr) && symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))) { return stringDowncase(alStr(alHead(hdr))) }; return nil }()
		hit := func() any { if (tn == nil) { return nil }; return xaAvlGet(tn, unqual) }()
		if (hit == nil) {
			return xaUmacChkTraitNames(alTail(forms), unqual)
		} else {
			panic(alCat("Module error: top-level definition of ", alCat(tn, alCat(" conflicts with imported ", alTail(alTail(hit))))))
		}
	}
}

// The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
// here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
// !caps: (!jit !io !try)
func xaCompileXaoA64Xme(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoA64CoreFmt(forms, objid, alHead(u), nil, alTail(u), nil, true)
}

// `XAO7` sibling of `xa-compile-xao-a64-xme`.
// !caps: (!jit !io !try)
func xaCompileXao7A64Xme(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoA64CoreFmt(forms, objid, alHead(u), nil, alTail(u), true, true)
}

// The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
// here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
// !caps: (!jit !io !try)
func xaCompileXaoAirX64Xme(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoAirX64CoreFmt(forms, objid, alHead(u), nil, alTail(u), nil, true)
}

// `XAO7` sibling of `xa-compile-xao-air-x64-xme`.
// !caps: (!jit !io !try)
func xaCompileXao7AirX64Xme(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoAirX64CoreFmt(forms, objid, alHead(u), nil, alTail(u), true, true)
}

// The `.xme` variant of `xa-xao-iface-with`: reads the privacy record of an authenticated macro expansion.
// !caps: (!jit !try)
func xaXaoIfaceWithXme(forms0 any, extforms any) any {
	_shape := func() any { if ((extforms == nil) || (pairp(extforms) && (alTail(extforms) == nil))) { return true }; return func() any { panic("Malformed XAO extforms") }() }()
	items0 := func() any { if pairp(extforms) { return alHead(extforms) }; return nil }()
	_ok := xaXaoChkIfitems(items0)
	items := xaNteItems(items0)
	_t18 := xaTrefChkItemsT18(items, nil, nil)
	ifm := xaXifPickItemMetas(items, nil)
	return xaXaoIfaceCore(forms0, ifm, xaXifPickDbasePins(items, nil), (ifm == nil), true)
}

// The `.xme` variant of `xa-xao-iface`: reads the privacy record of an authenticated macro expansion.
// !caps: (!jit !try)
func xaXaoIfaceXme(forms0 any) any {
	return xaXaoIfaceCore(forms0, nil, nil, true, true)
}

// Expanded source contains every vector in print order, plus a sparse list of `(use prior)` aliases for source
// objects seen twice. Do not intern equal contents: they only select a bounded identity-lookup bucket.
func xaXmeVecAliases(forms any) any {
	return xaXmeAliasScan([]any{forms}, map[any]any{}, 0, nil)
}

// Match the source printer's raw and normalized vector forms, including quoted and nested data.
func xaXmeVecP(x any) any {
	return alOr(vecp(x), func() any { return xaFmtSrcIsVeclitP(x) })
}

// Return the vector's elements in source order regardless of its representation.
func xaXmeVecElems(x any) any {
	if vecp(x) {
		return xaXmeRawElems(x, alWrap((alLen(x) - 1)), nil)
	} else {
		return alTail(x)
	}
}

// Build the sequence of children without recursion on vector depth.
func xaXmeRawElems(x any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaXmeRawElems(x, alWrap((i - 1)), alCons(alVecRef(x, i), acc))
	}
}

// Search only as far as AIR's identity bucket window, keeping the cost bounded even for identical contents.
func xaXmeAliasFind(entries any, x any, fuel any) any {
	if ((entries == nil) || (fuel == 0)) {
		return nil
	} else if alEq(alHead(alHead(entries)), x) {
		return alTail(alHead(entries))
	} else {
		return xaXmeAliasFind(alTail(entries), x, alWrap((fuel - 1)))
	}
}

// Walk the syntax in the same preorder as the source printer: vector before its children, then left to right.
func xaXmeAliasScan(stk any, seen any, i any, aliases any) any {
	if (stk == nil) {
		return reverse(aliases)
	} else {
		x := alHead(stk)
		rest := alTail(stk)
		if alTruthy(xaXmeVecP(x)) {
			key := xaEsqKey(x)
			ents := alGet(seen, key)
			hit := xaXmeAliasFind(ents, x, 256)
			kids := xaAppendFast(xaXmeVecElems(x), rest)
			if (hit == nil) {
				return xaXmeAliasScan(kids, alPut(seen, key, alCons(alCons(x, i), ents)), alWrap((i + 1)), aliases)
			} else {
				return xaXmeAliasScan(kids, seen, alWrap((i + 1)), alCons([]any{i, hit}, aliases))
			}
		} else if pairp(x) {
			return xaXmeAliasScan(alCons(alHead(x), alCons(alTail(x), rest)), seen, i, aliases)
		} else {
			return xaXmeAliasScan(rest, seen, i, aliases)
		}
	}
}

// Index the sparse alias records and mark their referenced ordinals as canonical values to retain during re-read.
func xaXmeAliasIndex(aliases any, idx any, prev any) any {
	if (aliases == nil) {
		return idx
	} else {
		a := func() any { if pairp(aliases) { return alHead(aliases) }; return nil }()
		if (pairp(a) &&
			pairp(alTail(a)) &&
			(alTail(alTail(a)) == nil) &&
			numberp(alHead(a)) &&
			(!f64p(alHead(a))) &&
			numberp(nth(1, a)) &&
			(!(f64p(nth(1, a)))) &&
			(alHead(a) > prev) &&
			(nth(1, a) >= 0) &&
			(nth(1, a) < alHead(a))) {
			prior := nth(1, a)
			return xaXmeAliasIndex(alTail(aliases), alPut(alPut(idx, prior, prior), alHead(a), prior), alHead(a))
		} else {
			panic("Malformed XME vector identity metadata")
		}
	}
}

// Normalize first: normalizing two shared raw vectors separately would rebuild two distinct literal forms again.
func xaXmeRestoreAliases(forms any, aliases any) any {
	if (aliases == nil) {
		return forms
	} else {
		return xaXmeRestoreLoop(
			[]any{alCons(0, xaNormVecLits(forms))},
			nil,
			0,
			xaXmeAliasIndex(aliases, map[any]any{}, -1),
			map[any]any{},
		)
	}
}

// Schedule vector children from right to left so the explicit worklist visits them in source order.
func xaXmeRestoreKids(rev any, stk any) any {
	if (rev == nil) {
		return stk
	} else {
		return xaXmeRestoreKids(alTail(rev), alCons(alCons(0, alHead(rev)), stk))
	}
}

// Rebuild just the paths to aliases, retaining the first vector object for each referenced ordinal.
func xaXmeRestoreLoop(stk any, vals any, i any, pending any, saved any) any {
	if (stk == nil) {
		if (alLen(pending) == 0) {
			return alHead(vals)
		} else {
			panic("Unresolved XME vector identity metadata")
		}
	} else {
		fr := alHead(stk)
		kind := alHead(fr)
		x := alTail(fr)
		rest := alTail(stk)
		if alEq(kind, 1) {
			a := nth(1, vals)
			d := alHead(vals)
			return xaXmeRestoreLoop(
				rest,
				alCons(func() any { if (alEq(a, alHead(x)) && alEq(d, alTail(x))) { return x }; return alCons(a, d) }(), alTail(alTail(vals))),
				i,
				pending,
				saved,
			)
		} else if alEq(kind, 2) {
			ord := nth(0, x)
			orig := nth(1, x)
			kids := nth(2, x)
			p := xaNvlPopN(xaListLen(kids), vals, nil)
			elems := alHead(p)
			prior := alGet(pending, ord)
			if ((!(prior == nil)) && (!(alEq(ord, prior)))) {
				v := alGet(saved, prior)
				if (v == nil) {
					panic("Missing XME vector identity target")
				} else {
					return xaXmeRestoreLoop(rest, alCons(v, alTail(p)), i, alDel(pending, ord), saved)
				}
			} else {
				v := func() any {
					if alTruthy(xaNvlSameP(elems, kids)) {
						return orig
					} else if vecp(orig) {
						return alApply(vec, elems)
					} else {
						return alCons(alSym("__xa_vec_lit"), elems)
					}
				}()
				if (prior == nil) {
					return xaXmeRestoreLoop(rest, alCons(v, alTail(p)), i, pending, saved)
				} else {
					return xaXmeRestoreLoop(rest, alCons(v, alTail(p)), i, alDel(pending, ord), alPut(saved, ord, v))
				}
			}
		} else if alTruthy(xaXmeVecP(x)) {
			kids := xaXmeVecElems(x)
			resume := alCons(alCons(2, []any{i, x, kids}), rest)
			return xaXmeRestoreLoop(xaXmeRestoreKids(reverse(kids), resume), vals, alWrap((i + 1)), pending, saved)
		} else if pairp(x) {
			return xaXmeRestoreLoop(
				alCons(alCons(0, alHead(x)), alCons(alCons(0, alTail(x)), alCons(alCons(1, x), rest))),
				vals,
				i,
				pending,
				saved,
			)
		} else {
			return xaXmeRestoreLoop(rest, alCons(x, vals), i, pending, saved)
		}
	}
}

// Expand one XAO unit. Attach literal aliases alongside privacy metadata, leaving its source readable by the linker.
// !caps: !jit
func xaXaoExpandUnitXme(unitForms any, preludeItems any, unitIdxStr any) any {
	res := xaXaoExpandUnitCore(unitForms, preludeItems, unitIdxStr)
	forms := xaNormVecLits(nth(0, res))
	hdr := alCat(";; xao-xme-meta: ", alCat(xaStdFormatSexp([]any{nth(1, res), nth(2, res)}), "\n"))
	meta := xaModPrivmetaSrcEx(nth(3, res), xaXmeVecAliases(forms), nth(4, res))
	out := func() any { if (meta == nil) { return forms }; return xaAppendFast(forms, []any{meta}) }()
	body := func() any { if (out == nil) { return "" }; return xaFmtSrcProgLoop(out, nil, xaStdLparen(), xaStdRparen()) }()
	return alCat(hdr, body)
}

// Find identical vector datum `d` in bucket `ents`, returning `'hit`, `'miss`, or `'full` after `lim` entries.
func xaEsqFind(ents any, d any, lim any) any {
	if (ents == nil) {
		return alSym("miss")
	} else if (lim <= 0) {
		return alSym("full")
	} else if alEq(alHead(ents), d) {
		return alSym("hit")
	} else {
		return xaEsqFind(alTail(ents), d, alWrap((lim - 1)))
	}
}

// Count the pairs on `x`'s spine (improper tails allowed) for large-vector bucket keys.
func xaEsqPlen(x any, n any) any {
	if pairp(x) {
		return xaEsqPlen(alTail(x), alWrap((n + 1)))
	} else {
		return n
	}
}

// Bucket key for a vector datum: compact printed text when <=128 nodes, else element count or spine length.
func xaEsqKey(d any) any {
	if alTruthy(xaAirLSmallSexpP(d, nil, 128)) {
		return alCat("C:", xaStdFormatSexp(d))
	} else if vecp(d) {
		return alCat("V:", alStr(alLen(d)))
	} else {
		return alCat("L:", alStr(xaEsqPlen(d, 0)))
	}
}

// Check whether `d` is a vector datum (raw vector or `(__xa_vec_lit ...)` form).
func xaEsqVecP(d any) any {
	return (vecp(d) || (pairp(d) && symbolp(alHead(d)) && alEqual(alStr(alHead(d)), "__xa_vec_lit")))
}

// Record vector datum `d` in `seen`, failing closed (nil) on a duplicate object or a >256-entry equal-content bucket.
func xaEsqNote(d any, seen any) any {
	k := xaEsqKey(d)
	ents := alGet(seen, k)
	if alEq(xaEsqFind(ents, d, 256), alSym("miss")) {
		return alPut(seen, k, alCons(d, ents))
	} else {
		return nil
	}
}

// Walk worklist `stk`; t when one quoted or code-position vector datum object is reached from two sites (or hits cap).
func xaEsqLoop(stk any, seen any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rest := alTail(stk)
		if vecp(x) {
			s1 := xaEsqNote(x, seen)
			if (s1 == nil) {
				return true
			} else {
				return xaEsqLoop(rest, s1)
			}
		} else if (!pairp(x)) {
			return xaEsqLoop(rest, seen)
		} else if (symbolp(alHead(x)) && alEqual(alStr(alHead(x)), "quote") && pairp(alTail(x))) {
			d := alHead(alTail(x))
			if alTruthy(xaEsqVecP(d)) {
				s1 := xaEsqNote(d, seen)
				if (s1 == nil) {
					return true
				} else {
					return xaEsqLoop(rest, s1)
				}
			} else {
				return xaEsqLoop(rest, seen)
			}
		} else if alTruthy(xaEsqVecP(x)) {
			s1 := xaEsqNote(x, seen)
			if (s1 == nil) {
				return true
			} else {
				return xaEsqLoop(rest, s1)
			}
		} else {
			return xaEsqLoop(alCons(alHead(x), alCons(alTail(x), rest)), seen)
		}
	}
}

// Enforces module privacy on `(__xa_uniq kind expr (quote T))`, checking the type quote only when `chk-types-p` is set.
func xaModChkPrivUniq(args any, rem any, privmap any, ownmod any, chkTypesP any) any {
	_tok := func() any { if (alTruthy(chkTypesP) && pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) { return xaModChkPrivQuote([]any{nth(2, args)}, privmap, ownmod) }; return true }()
	next := func() any { if (pairp(args) && pairp(alTail(args))) { return alCons(nth(1, args), rem) }; return rem }()
	return xaModChkPrivLoopEx(next, privmap, ownmod, chkTypesP)
}

