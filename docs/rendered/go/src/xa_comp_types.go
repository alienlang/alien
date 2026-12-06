// [Alien pure view (go) | 684 fns, 0 structs | 0 effectful]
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
func alGet(m map[any]any, k any) any { return m[k] }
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

// Builds a list of `n` `0` (`any`) gradual-type tags.
func xaTypMkZeros(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaTypMkZeros((n - 1), alCons(0, acc))
	}
}

// Returns the tail (result-producing) expression of a `progn`/`let`/clause body list.
func xaTypLastExpr(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaTypLastExpr(alTail(xs))
	}
}

// Lattice join of two gradual types: ignores unreachable `"__err__"` branches and widens mismatches to `0` (`any`).
func xaTypJoin2(acc any, val any) any {
	if alEqual(val, "__err__") {
		return acc
	} else if alEqual(val, 0) {
		return 0
	} else if (acc == nil) {
		return val
	} else if alEqual(acc, val) {
		return acc
	} else {
		return 0
	}
}

// Tests whether a mono-pass descriptor is one of the four numeric scalars (`1` is `i64`).
func xaTypNumBaseMonoP(d any) any {
	return (alEqual(d, 1) || alEqual(d, "int") || alEqual(d, "num") || alEqual(d, "f64"))
}

// Mono-pass result type of a 2-argument `+`/`-`/`*`/`/`: keeps the legacy `f64 x f64 -> f64` and
// `otherwise gradual` rules untouched, and adds the exact lattice once an `int` or `num` operand appears
// (`i64 x int -> int`, `int x f64 -> num`, `num x anything-numeric -> num`), so an inexact result never
// reaches an `i64`, `int` or `f64` slot unchecked.
func xaTypNumResMono(a any, b any) any {
	if (alEqual(a, "f64") && alEqual(b, "f64")) {
		return "f64"
	} else if (alAnd(xaTypNumBaseMonoP(a), func() any { return xaTypNumBaseMonoP(b) }) == nil) {
		return 0
	} else if ((xaStrIn(a, "int", "num") == nil) && (xaStrIn(b, "int", "num") == nil)) {
		return 0
	} else if ((alEqual(a, 1) || alEqual(a, "int")) && (alEqual(b, 1) || alEqual(b, "int"))) {
		return "int"
	} else {
		return "num"
	}
}

// Mono descriptor of an integer literal in Pass A, matching the generic checker's `xa-gtyp-int-lit-type`: a
// 61-bit fixnum is `i64` (`1`); a BigInt still inside the signed 64-bit range stays gradual (`0`), because raw
// `i64` struct fields, `i64-vec` slots and the 64-bit builtins legitimately take one (the `allowbig` codegen
// path); anything wider is the exact `int`, whose `"int"` runtime guards AIR lowering now emits.
func xaTypIntLitType(x any) any {
	if alTruthy(xaFixnumFits(x)) {
		return 1
	} else if ((x >= -9223372036854775808) && (x <= 9223372036854775807)) {
		return 0
	} else {
		return "int"
	}
}

func xaTypQuoteType(qv any) any {
	if (qv == nil) {
		return 0
	} else if alEq(qv, true) {
		return "bool"
	} else if f64p(qv) {
		return "f64"
	} else if numberp(qv) {
		return xaTypIntLitType(qv)
	} else if stringp(qv) {
		return "str"
	} else if symbolp(qv) {
		return "sym"
	} else if pairp(qv) {
		if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
			return "vec"
		} else {
			return "pair"
		}
	} else if vecp(qv) {
		return "vec"
	} else {
		return 0
	}
}

// Queues short-circuit operands that must have the selected truth value.
func xaTypF64PushTests(tests any, truth any, stk any) any {
	if pairp(tests) {
		return xaTypF64PushTests(alTail(tests), truth, alCons(alCons(alHead(tests), truth), stk))
	} else {
		return stk
	}
}

// Names the scalar type a 1-argument numeric predicate proves about its argument, or `nil` for every other
// builtin: `f64p` proves `f64`, `integerp` proves the exact `int`, and `fixnump` proves the 61-bit `i64`.
func xaTypScalarPredTarget(name any) any {
	if alEqual(name, "f64p") {
		return "f64"
	} else if alEqual(name, "integerp") {
		return "int"
	} else if alEqual(name, "fixnump") {
		return "i64"
	} else {
		return nil
	}
}

// Collects `(local . proved-scalar-type)` facts from unshadowed `f64p` / `integerp` / `fixnump` calls along a test path.
func xaTypF64TestVars(stk any, env any, funs any, mset any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		test := alHead(alHead(stk))
		truth := alTail(alHead(stk))
		rem := alTail(stk)
		if (pairp(test) && symbolp(alHead(test))) {
			hn := alStr(alHead(test))
			args := alTail(test)
			if ((alTruthy(truth) && alEqual(hn, "and")) || ((truth == nil) && alEqual(hn, "or"))) {
				return xaTypF64TestVars(xaTypF64PushTests(args, truth, rem), env, funs, mset, acc)
			} else if (pairp(args) && (alTail(args) == nil)) {
				name := xaBiName(hn)
				isnot := alEqual(name, "not")
				tgt := func() any { if (alTruthy(truth) && symbolp(alHead(args))) { return xaTypScalarPredTarget(name) }; return nil }()
				if (!(alTruthy(isnot) || alTruthy(tgt))) {
					return xaTypF64TestVars(rem, env, funs, mset, acc)
				} else if ((!alTruthy(xaBiAliasP(hn))) && (alTruthy(xaSbHasP(hn, env)) || alTruthy(xaSbHasP(hn, funs)))) {
					return xaTypF64TestVars(rem, env, funs, mset, acc)
				} else if alTruthy(isnot) {
					return xaTypF64TestVars(alCons(alCons(alHead(args), (truth == nil)), rem), env, funs, mset, acc)
				} else {
					vn := alStr(alHead(args))
					return xaTypF64TestVars(
						rem,
						env,
						funs,
						mset,
						func() any { if (alTruthy(xaSbHasP(vn, env)) && (xaSbHasP(vn, mset) == nil)) { return alCons(alCons(vn, tgt), acc) }; return acc }(),
					)
				}
			} else {
				return xaTypF64TestVars(rem, env, funs, mset, acc)
			}
		} else {
			return xaTypF64TestVars(rem, env, funs, mset, acc)
		}
	}
}

// Refined mono descriptor a local of current type `tp` takes once a scalar predicate proving `tgt` holds,
// or `'dead` when no value of `tp` can satisfy the predicate (making the branch unreachable). `fixnump` and
// `integerp` accept any numeric or gradual current type, and both keep the narrower side of the lattice.
// A compound `(or ...)` / `(opt ...)` descriptor is refined, never killed: `(or int str)` under `integerp`
// narrows to its integer member exactly as `(or f64 str)` under `f64p` narrows to `f64`.
func xaTypPredRefineOne(tp any, tgt any) any {
	if alEqual(tgt, "f64") {
		if (alEqual(tp, 1) ||
			(stringp(tp) &&
				(!(alTruthy(xaStrIn(tp, "f64", "opt:f64", "float", "any", "__err__", "num", "opt:num")))))) {
			return alSym("dead")
		} else {
			return "f64"
		}
	} else if alEqual(tgt, "int") {
		if alEqual(tp, 1) {
			return 1
		} else if ((tp == nil) || alEqual(tp, 0)) {
			return "int"
		} else if (stringp(tp) == nil) {
			return "int"
		} else if alTruthy(xaStrIn(tp, "int", "num", "opt:int", "opt:num", "any", "__err__")) {
			return "int"
		} else {
			return alSym("dead")
		}
	} else {
		if alEqual(tp, 1) {
			return 1
		} else if ((tp == nil) || alEqual(tp, 0)) {
			return 1
		} else if (stringp(tp) == nil) {
			return 1
		} else if alTruthy(xaStrIn(tp, "int", "num", "opt:int", "opt:num", "any", "__err__")) {
			return 1
		} else {
			return alSym("dead")
		}
	}
}

// Refines immutable locals through `(local . proved-type)` facts and returns nil when one of them makes the
// path unreachable.
func xaTypF64Refine(vars any, env any) any {
	if (vars == nil) {
		return alCons(true, env)
	} else {
		vn := alHead(alHead(vars))
		tgt := alTail(alHead(vars))
		nt := xaTypPredRefineOne(xaSbGetVal(vn, env), tgt)
		if alEq(nt, alSym("dead")) {
			return nil
		} else {
			return xaTypF64Refine(alTail(vars), xaAvlPut(vn, nt, env))
		}
	}
}

// Extracts `(vnm . struct-name)` from a `match`-generated boxed or raw struct predicate expression, or `nil`.
func xaStructMatchTestPair(test any) any {
	if (pairp(test) &&
		symbolp(alHead(test)) &&
		(alEqual(alStr(alHead(test)), "__xa_raw_f64_struct_p") ||
			alEqual(alStr(alHead(test)), "__xa_raw_i64_struct_p")) &&
		alEqual(xaListLen(alTail(test)), 3) &&
		symbolp(nth(1, test))) {
		qtag := nth(3, test)
		if (pairp(qtag) &&
			alEqual(alHead(qtag), alSym("quote")) &&
			pairp(alTail(qtag)) &&
			symbolp(nth(1, qtag))) {
			qs := alStr(nth(1, qtag))
			if ((alLen(qs) >= 10) && alEqual(alSub(qs, 0, 9), "__struct_")) {
				return alCons(alStr(nth(1, test)), alSub(qs, 9, alLen(qs)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (pairp(test) &&
		symbolp(alHead(test)) &&
		alEqual(alStr(alHead(test)), "and") &&
		alEqual(xaListLen(alTail(test)), 2)) {
		p1 := nth(1, test)
		p2 := nth(2, test)
		if (pairp(p1) &&
			symbolp(alHead(p1)) &&
			(alEqual(alStr(alHead(p1)), "__xa_plain_vec_p") || alEqual(alStr(alHead(p1)), "__xa_b_vecp")) &&
			alEqual(xaListLen(alTail(p1)), 1) &&
			symbolp(nth(1, p1)) &&
			pairp(p2) &&
			symbolp(alHead(p2)) &&
			alEqual(alStr(alHead(p2)), "and") &&
			alEqual(xaListLen(alTail(p2)), 2)) {
			p2b := nth(2, p2)
			if (pairp(p2b) &&
				symbolp(alHead(p2b)) &&
				alEqual(alStr(alHead(p2b)), "__xa_b_eq") &&
				alEqual(xaListLen(alTail(p2b)), 2)) {
				qtag := nth(2, p2b)
				if (pairp(qtag) &&
					alEqual(alHead(qtag), alSym("quote")) &&
					pairp(alTail(qtag)) &&
					symbolp(nth(1, qtag))) {
					qs := alStr(nth(1, qtag))
					if ((alLen(qs) >= 10) && alEqual(alSub(qs, 0, 9), "__struct_")) {
						return alCons(alStr(nth(1, p1)), alSub(qs, 9, alLen(qs)))
					} else {
						return nil
					}
				} else {
					return nil
				}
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

// Tests whether a `match`-generated struct predicate is statically guaranteed true in mono env `env`.
func xaTypStructMatchAlwaysTrueP(test any, env any, state any) any {
	pr := xaStructMatchTestPair(test)
	if (pr == nil) {
		return nil
	} else {
		vnm := alHead(pr)
		sn := alTail(pr)
		hit := func() any { if alTruthy(xaSbHasP(vnm, nth(3, state))) { return nil }; return xaAvlGet(vnm, env) }()
		return ((!(hit == nil)) && alEqual(alTail(hit), alCat("struct:", sn)))
	}
}

// Applies float facts to the selected branch of a test, pruning unreachable `else` branches of `match` struct checks.
func xaTypF64TestEnv(test any, truth any, env any, state any) any {
	if ((truth == nil) && alTruthy(xaTypStructMatchAlwaysTrueP(test, env, state))) {
		return nil
	} else {
		return xaTypF64Refine(
			xaTypF64TestVars([]any{alCons(test, truth)}, env, nth(5, state), nth(3, state), nil),
			env,
		)
	}
}

// Looks up a variable's gradual type in the local type environment, defaulting to `0` (`any`).
func xaTypEnvGet(nm any, env any) any {
	hit := xaAvlGet(nm, env)
	if (hit == nil) {
		return 0
	} else {
		return alTail(hit)
	}
}

// Binds formal parameters to their declared gradual types in the local type environment (shadowing extras to `0`).
func xaTypEnvBindParams(params any, ptypes any, env any) any {
	if (params == nil) {
		return env
	} else if (ptypes == nil) {
		return xaTypEnvShadow(params, env)
	} else {
		return xaTypEnvBindParams(
			alTail(params),
			alTail(ptypes),
			xaAvlPut(alStr(alHead(params)), alHead(ptypes), env),
		)
	}
}

// Refines dynamic locals without replacing type parameters or unresolved unification variables.
func xaGtypF64Refine(vars any, env any, subst any) any {
	if (vars == nil) {
		return alCons(true, env)
	} else {
		vn := alHead(alHead(vars))
		tgt := alTail(alHead(vars))
		tp := xaGtypDeref(xaSbGetVal(vn, alHead(env)), subst)
		if (!(alEqual(tgt, "f64"))) {
			return xaGtypF64Refine(alTail(vars), env, subst)
		} else if (pairp(tp) && alEqual(alHead(tp), "?")) {
			in := xaGtypDeref(nth(1, tp), subst)
			if (pairp(in) && alEqual(alHead(in), "tp")) {
				return xaGtypF64Refine(alTail(vars), env, subst)
			} else if ((in == nil) ||
				alEqual(in, "f64") ||
				alEqual(in, "float") ||
				(pairp(in) && alEqual(alHead(in), "uv"))) {
				return xaGtypF64Refine(alTail(vars), xaGtypEnvPut(vn, "f64", env), subst)
			} else {
				return nil
			}
		} else if pairp(tp) {
			if (alEqual(alHead(tp), "g") ||
				alEqual(alHead(tp), "fn") ||
				alEqual(alHead(tp), "h") ||
				alEqual(alHead(tp), "values")) {
				return nil
			} else {
				return xaGtypF64Refine(alTail(vars), env, subst)
			}
		} else if ((tp == nil) ||
			alEqual(tp, 0) ||
			alTruthy(xaStrIn(tp, "f64", "float", "any", "__err__", "num"))) {
			return xaGtypF64Refine(alTail(vars), xaGtypEnvPut(vn, "f64", env), subst)
		} else {
			return nil
		}
	}
}

// Tests whether a `match`-generated boxed or raw struct predicate is statically guaranteed true because `v` already holds non-nullable `struct:<name>`.
func xaGtypStructMatchAlwaysTrueP(test any, env any, state any, subst any) any {
	pr := xaStructMatchTestPair(test)
	if (pr == nil) {
		return nil
	} else {
		vnm := alHead(pr)
		sn := alTail(pr)
		hit := func() any { if alTruthy(xaSbHasP(vnm, alVecRef(state, 4))) { return nil }; return xaAvlGet(vnm, alHead(env)) }()
		cur := func() any { if (hit == nil) { return nil }; return xaGtypDeref(alTail(hit), subst) }()
		return (alEqual(cur, alCat("struct:", sn)) ||
			(pairp(cur) && alEqual(alHead(cur), "g") && alEqual(nth(1, cur), sn)))
	}
}

// Applies float facts after resolving any substitutions already established by the test, and prunes
// unreachable `else` branches of `match`-generated struct checks when the scrutinee already has that struct type.
func xaGtypF64TestEnv(test any, truth any, env any, state any, subst any) any {
	if ((truth == nil) && alTruthy(xaGtypStructMatchAlwaysTrueP(test, env, state, subst))) {
		return nil
	} else {
		return xaGtypF64Refine(
			xaTypF64TestVars(
				[]any{alCons(test, truth)},
				alHead(env),
				alVecRef(state, 1),
				alVecRef(state, 4),
				nil,
			),
			env,
			subst,
		)
	}
}

// Shadows a list of newly bound variable names (bare or typed pairs) to `0` (`any`) in the gradual type environment.
func xaTypEnvShadow(syms any, env any) any {
	if (syms == nil) {
		return env
	} else {
		nm := xaChkBinderName(alHead(syms))
		return xaTypEnvShadow(
			alTail(syms),
			func() any { if (nm == nil) { return env }; return xaAvlPut(alStr(nm), 0, env) }(),
		)
	}
}

// Explicit-stack scan collecting `__xa_setq`-mutated variable names so the type inferencer widens them to `0` (`any`).
func xaTypScanMsetLoop(stk any, mset any) any {
	if (stk == nil) {
		return mset
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (pairp(expr) == nil) {
			return xaTypScanMsetLoop(rem, mset)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaTypScanMsetLoop(xaRevPrepend(expr, rem), mset)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaTypScanMsetLoop(rem, mset)
				} else if alEqual(hn, "__xa_setq") {
					nmset := func() any { if (pairp(args) && symbolp(alHead(args))) { return xaAvlPut(alStr(alHead(args)), true, mset) }; return mset }()
					return xaTypScanMsetLoop(
						func() any { if pairp(alTail(args)) { return alCons(nth(1, args), rem) }; return rem }(),
						nmset,
					)
				} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
					return xaTypScanMsetLoop(xaRevPrepend(alTail(args), xaPushMcRhss(alHead(args), rem)), mset)
				} else if alEqual(hn, "mv-let") {
					return xaTypScanMsetLoop(xaRevPrepend(alTail(args), rem), mset)
				} else if alEqual(hn, "lambda") {
					return xaTypScanMsetLoop(xaRevPrepend(nth(4, xaParseLambdaHdr(args)), rem), mset)
				} else if alEqual(hn, "case") {
					return xaTypScanMsetLoop(alCons(alHead(args), xaRefScanPushCase(alTail(args), rem)), mset)
				} else if alEqual(hn, "cond") {
					return xaTypScanMsetLoop(xaLeafCondPush(args, rem), mset)
				} else {
					return xaTypScanMsetLoop(xaRevPrepend(args, rem), mset)
				}
			}
		}
	}
}

// Recognizes a `cond` catch-all that codegen also treats as unconditional: `t` unless a local `t` is in scope, or
// `else`/`otherwise` unless bound as a local or a module function (the `xa-air-l-kw-free-p` rule).
func xaTypCondCatchAllP(test any, lex any, funs any) any {
	if ((test == nil) || (symbolp(test) == nil)) {
		return nil
	} else if alEqual(test, true) {
		return (xaAvlGet("t", lex) == nil)
	} else {
		nm := alStr(test)
		return ((alEqual(nm, "else") || alEqual(nm, "otherwise")) &&
			(xaAvlGet(nm, lex) == nil) &&
			(xaSbHasP(nm, funs) == nil))
	}
}

// Tests whether a mono gradual type never holds `nil` at runtime (fixnum, `f64`, string, symbol, slice, pid, packed
// vector, `vec`, `pvec`, `map`, `pair`, function, future, tuple or struct/ADT); `any`, `bool`, `list` and `opt:*` may.
func xaTypNeverNilP(tp any) any {
	if alEqual(tp, 1) {
		return true
	} else if alTruthy(xaNormOrDescP(tp)) {
		return xaTypNeverNilAllP(alTail(tp))
	} else if (stringp(tp) == nil) {
		return nil
	} else if (alTruthy(xaTypIsStructP(tp)) || alTruthy(xaTypIsTupP(tp)) || alTruthy(xaTypIsVecnP(tp))) {
		return true
	} else {
		return xaStrIn(
			tp,
			"f64",
			"str",
			"sym",
			"slice",
			"strbuf",
			"pid",
			"vec",
			"pvec",
			"map",
			"pair",
			"fn",
			"future",
			"i64-vec",
			"f64-vec",
			"f32-vec",
			"i32-vec",
			"u8-vec",
		)
	}
}

// Tests whether every member of a closed-union descriptor never holds `nil` at runtime.
func xaTypNeverNilAllP(ms any) any {
	if (ms == nil) {
		return true
	} else if alTruthy(xaTypNeverNilP(alHead(ms))) {
		return xaTypNeverNilAllP(alTail(ms))
	} else {
		return nil
	}
}

// Recognizes a `cond` test naming an unmutated local whose mono type never holds `nil`, so the clause always runs;
// with `defer` (checking only) an `opt:*` local also qualifies under `?has_gen`, as `xa-gtyp-check-mod` then checks
// its flow-narrowed fallthrough precisely.
func xaTypCondLocalNeverNilP(test any, env any, state any, defer_ any) any {
	if ((test == nil) || (symbolp(test) == nil)) {
		return nil
	} else {
		nm := alStr(test)
		hit := xaAvlGet(nm, env)
		stypes := nth(2, state)
		return alAnd(
			(!(hit == nil)),
			func() any {
				return alAnd(
					(xaSbHasP(nm, nth(3, state)) == nil),
					func() any {
						return alOr(
							xaTypNeverNilP(alTail(hit)),
							func() any {
								return alAnd(
									defer_,
									func() any {
										return alAnd(
											xaTypIsOptP(alTail(hit)),
											func() any {
												return alAnd((!(stypes == nil)), func() any { return xaSbHasP(" ?has_gen", stypes) })
											},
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
}

// Collects reachable `cond` arm tails when no path can fall through the last clause: a catch-all ends the scan, while
// a never-`nil` local test (`exh`) closes the fallthrough and later arms still join.
func xaTypCondExprs(cls any, env any, state any, acc any, exh any) any {
	if (cls == nil) {
		if alTruthy(exh) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			test := alHead(cl)
			branch := xaTypF64TestEnv(test, true, env, state)
			next := xaTypF64TestEnv(test, nil, env, state)
			nacc := func() any { if alTruthy(branch) { return alCons(alCons(xaTypLastExpr(alTail(cl)), alTail(branch)), acc) }; return acc }()
			if ((next == nil) || alTruthy(xaTypCondCatchAllP(test, env, nth(5, state)))) {
				return reverse(nacc)
			} else {
				return xaTypCondExprs(
					alTail(cls),
					alTail(next),
					state,
					nacc,
					alOr(exh, func() any { return xaTypCondLocalNeverNilP(test, env, state, nil) }),
				)
			}
		}
	}
}

// Extracts tail expressions of all `case` branches when an `else`/`t` default arm is present.
func xaTypCaseExprs(cls any, hasdef any, acc any) any {
	if (cls == nil) {
		if alTruthy(hasdef) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			isdef := alOr(hasdef, func() any { return xaCaseIsDefHeadP(alHead(cl)) })
			return xaTypCaseExprs(alTail(cls), isdef, alCons(xaTypLastExpr(alTail(cl)), acc))
		}
	}
}

// Looks up a struct's 1-based field type directly in the `stypes` table, defaulting to `0`.
func xaTypStField(sname any, idx any, stypes any) any {
	if (stypes == nil) {
		return 0
	} else {
		rec := xaSbGetVal(sname, stypes)
		if (rec == nil) {
			return 0
		} else if ((idx < 1) || (idx > alHead(rec))) {
			return 0
		} else {
			return nth((idx - 1), alTail(rec))
		}
	}
}

// Checks whether `(quote __struct_<name>)` names a declared struct matching `hn`'s layout (`vec` vs raw f64/i64),
// returning `(list st ftypes)` or `nil`.
func xaTypVecStructSpec(hn any, args any, stypes any) any {
	if (pairp(args) &&
		pairp(alHead(args)) &&
		symbolp(alHead(alHead(args))) &&
		alEqual(alStr(alHead(alHead(args))), "quote") &&
		pairp(alTail(alHead(args))) &&
		(alTail(alTail(alHead(args))) == nil) &&
		symbolp(nth(1, alHead(args)))) {
		qs := stringDowncase(alStr(nth(1, alHead(args))))
		if alEqual(qs, "__pvec") {
			if (alEqual(hn, "vec") && alEqual(xaListLen(args), 5)) {
				return []any{"pvec", []any{0, 0, 0, 0}}
			} else {
				return nil
			}
		} else if ((alLen(qs) >= 10) && alEqual(alSub(qs, 0, 9), "__struct_")) {
			st := alCat("struct:", alSub(qs, 9, alLen(qs)))
			rec := xaSbGetVal(st, stypes)
			if ((!(rec == nil)) && (alHead(rec) >= 0) && alEqual(xaListLen(alTail(args)), alHead(rec))) {
				ftypes := alTail(rec)
				isgen := xaTypStypesGenericP(st, stypes)
				israwf64 := alAnd((isgen == nil), func() any { return xaTypAllF64FieldsP(ftypes) })
				israwi64 := alAnd(
					(israwf64 == nil),
					func() any {
						return alAnd((isgen == nil), func() any { return xaTypAllI64FieldsP(ftypes) })
					},
				)
				repok := func() any {
					if alEqual(hn, "vec") {
						return ((israwf64 == nil) && (israwi64 == nil))
					} else if alEqual(hn, "__xa_raw_f64_struct") {
						return israwf64
					} else {
						return israwi64
					}
				}()
				if alTruthy(repok) {
					return []any{st, ftypes}
				} else {
					return nil
				}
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

// Checks whether `(vec <tagk> ...)` names a declared ADT variant with matching arity, returning `(list dstr ftypes)` or `nil`.
func xaTypVecAdtSpec(hn any, args any, stypes any) any {
	if (alEqual(hn, "vec") && pairp(args) && numberp(alHead(args))) {
		tagk := alHead(args)
		dstr := xaSbGetVal(alCat("datatag:", alStr(tagk)), stypes)
		if (dstr == nil) {
			return nil
		} else {
			tname := alSub(dstr, 7, alLen(dstr))
			dhit := xaSbGetVal(alCat("data:", tname), stypes)
			if (dhit == nil) {
				return nil
			} else {
				base := alHead(dhit)
				vmeta := nth(1, dhit)
				idx := (tagk - base)
				if ((idx >= 0) && (idx < xaListLen(vmeta))) {
					ftypes := nth(3, nth(idx, vmeta))
					if alEqual(xaListLen(alTail(args)), xaListLen(ftypes)) {
						return []any{dstr, ftypes}
					} else {
						return nil
					}
				} else {
					return nil
				}
			}
		}
	} else {
		return nil
	}
}

// Gives the generated nullary constructor's singleton literal its declared ADT type without retyping user literals.
func xaTypNullaryAdtLiteral(args any, fn any, stypes any) any {
	if (pairp(args) && (alTail(args) == nil) && numberp(alHead(args)) && (!f64p(alHead(args)))) {
		tag := alHead(args)
		spec := xaTypVecAdtSpec("vec", args, stypes)
		if (spec == nil) {
			return nil
		} else {
			ty := alHead(spec)
			rec := xaSbGetVal(alCat("data:", alSub(ty, 7, alLen(ty))), stypes)
			variant := nth((tag - alHead(rec)), nth(1, rec))
			if alEqual(fn, alStr(alHead(variant))) {
				return ty
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Advances explicit-stack field-type validation for a candidate struct/ADT `(vec tag ...)` constructor call.
func xaTypVecChkStep(st any, fb any, es any, fts any, env any, kstk any, state any) any {
	if (es == nil) {
		return xaTypCont(st, kstk, state)
	} else {
		ft := alHead(fts)
		if ((ft == nil) || alEqual(ft, 0) || alEqual(ft, "bool")) {
			return xaTypVecChkStep(st, fb, alTail(es), alTail(fts), env, kstk, state)
		} else {
			return xaTypEval(
				alHead(es),
				env,
				alCons([]any{12, st, fb, alTail(es), alTail(fts), env, ft}, kstk),
				state,
			)
		}
	}
}

// Types `(vec tag ...)` and raw struct constructors as `"struct:<name>"` or `"pvec"` only when arity, layout,
// and every element statically fit the declared fields; otherwise falls back to `"vec"` (or `0` for raw ops).
func xaTypEvalVec(hn any, args any, env any, kstk any, state any) any {
	stypes := nth(2, state)
	fb := func() any { if alEqual(hn, "vec") { return "vec" }; return 0 }()
	sp0 := xaTypVecStructSpec(hn, args, stypes)
	sp := func() any { if (!(sp0 == nil)) { return sp0 }; return xaTypVecAdtSpec(hn, args, stypes) }()
	if (sp == nil) {
		return xaTypCont(fb, kstk, state)
	} else {
		return xaTypVecChkStep(nth(0, sp), fb, alTail(args), nth(1, sp), env, kstk, state)
	}
}

// Looks up a struct or ADT record in `stypes`, normalizing bare names with the `"struct:"` prefix.
func xaTypStypesRec(sname any, stypes any) any {
	if (stypes == nil) {
		return nil
	} else {
		hit := xaSbGetVal(sname, stypes)
		if (!(hit == nil)) {
			return hit
		} else if ((alLen(sname) >= 7) && alEqual(alSub(sname, 0, 7), "struct:")) {
			return nil
		} else {
			return xaSbGetVal(alCat("struct:", stringDowncase(sname)), stypes)
		}
	}
}

// Infers the result type of `vec-set`/`put` on a struct: preserves `"struct:<name>"` only if the updated
// slot's value matches; an ADT target always widens to `"vec"` (its variant, hence field types, is unknown).
func xaTypVecsetStruct(val any, args any, env any, rem any, state any) any {
	rec := xaTypStypesRec(val, nth(2, state))
	if (rec == nil) {
		return xaTypCont(val, rem, state)
	} else if (alHead(rec) < 0) {
		return xaTypCont("vec", rem, state)
	} else {
		nf := alHead(rec)
		ftypes := alTail(rec)
		isgen := xaTypStypesGenericP(val, nth(2, state))
		israwf64 := alAnd(
			(isgen == nil),
			func() any {
				return alAnd(
					(nf >= 1),
					func() any {
						return alAnd((nf <= 6), func() any { return xaTypAllF64FieldsP(ftypes) })
					},
				)
			},
		)
		israwi64 := func() any {
			if alTruthy(israwf64) {
				return nil
			} else {
				return alAnd(
					(isgen == nil),
					func() any {
						return alAnd(
							(nf >= 1),
							func() any {
								return alAnd((nf <= 6), func() any { return xaTypAllI64FieldsP(ftypes) })
							},
						)
					},
				)
			}
		}()
		if (alEqual(xaListLen(args), 3) &&
			numberp(nth(1, args)) &&
			(nth(1, args) >= 1) &&
			(nth(1, args) <= nf)) {
			exp := func() any {
				if alTruthy(israwf64) {
					return "f64"
				} else if alTruthy(israwi64) {
					return 1
				} else {
					return nth((nth(1, args) - 1), ftypes)
				}
			}()
			if ((exp == nil) || alEqual(exp, 0)) {
				return xaTypCont(val, rem, state)
			} else {
				return xaTypEval(nth(2, args), env, alCons([]any{13, val, exp}, rem), state)
			}
		} else {
			return xaTypCont("vec", rem, state)
		}
	}
}

// Detects whether a function body is a single `__xa_raw_i64_ref` accessor (which may return arbitrary i64,
// not guaranteed 61-bit fixnum).
func xaTypBodyIsRawI64RefP(body any) any {
	if (pairp(body) && (alTail(body) == nil)) {
		e := alHead(body)
		return (pairp(e) && symbolp(alHead(e)) && alEqual(alStr(alHead(e)), "__xa_raw_i64_ref"))
	} else {
		return nil
	}
}

// Detects whether a function body is a raw-i64 struct constructor or single-field `vec-set` updater.
func xaTypBodyIsRawI64CtorP(body any) any {
	if (pairp(body) && (alTail(body) == nil)) {
		e := alHead(body)
		if (pairp(e) && symbolp(alHead(e))) {
			hn := alStr(alHead(e))
			if alEqual(hn, "__xa_raw_i64_struct") {
				return true
			} else if alEqual(hn, "vec-set") {
				return (alEqual(xaListLen(alTail(e)), 3) &&
					symbolp(nth(1, e)) &&
					numberp(nth(2, e)) &&
					symbolp(nth(3, e)))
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

// Verifies that `fname` was originally a pre-`-O2` generated raw-i64 field accessor (not a user wrapper expanded by `-O2`).
func xaTypStypesHasRi64RefP(fname any, body any, stypes any) any {
	if (xaTypBodyIsRawI64RefP(body) == nil) {
		return nil
	} else if ((!(stypes == nil)) && alTruthy(xaSbHasP(" ?ri64_tracked", stypes))) {
		return (!(xaSbGetVal(alCat(" ?ri64ref:", fname), stypes) == nil))
	} else {
		return true
	}
}

// Verifies that `fname` was originally a pre-`-O2` generated raw-i64 constructor/updater (not a user wrapper expanded by `-O2`).
func xaTypStypesHasRi64CtorP(fname any, body any, stypes any) any {
	if (xaTypBodyIsRawI64CtorP(body) == nil) {
		return nil
	} else if ((!(stypes == nil)) && alTruthy(xaSbHasP(" ?ri64_tracked", stypes))) {
		return (!(xaSbGetVal(alCat(" ?ri64ctor:", fname), stypes) == nil))
	} else {
		return true
	}
}

// Checks whether a function name is a genuine raw-i64 struct field accessor via `xa-typ-stypes-has-ri64-ref-p`.
func xaTypFnIsRawI64P(hn any, funs any, stypes any) any {
	frec := xaSbGetVal(hn, funs)
	if (frec == nil) {
		return nil
	} else {
		return xaTypStypesHasRi64RefP(hn, nth(3, frec), stypes)
	}
}

// Returns a struct field's gradual type. Under sound/inference modes (`(nth 4 state)` non-nil), only
// unforgeable raw-f64 structs guarantee their field type (`"f64"`); boxed and raw-i64 structs widen to `0`.
func xaTypStFieldFor(sname any, idx any, state any) any {
	ft := xaTypStField(sname, idx, nth(2, state))
	if (nth(4, state) == nil) {
		return ft
	} else {
		rec := xaTypStypesRec(sname, nth(2, state))
		if ((!(rec == nil)) &&
			(xaTypStypesGenericP(sname, nth(2, state)) == nil) &&
			(alHead(rec) >= 1) &&
			(alHead(rec) <= 6) &&
			alTruthy(xaTypAllF64FieldsP(alTail(rec))) &&
			alEqual(ft, "f64")) {
			return "f64"
		} else {
			return 0
		}
	}
}

// Looks up a callee's gradual return type (widening raw-i64 accessors in infer/sound mode and treating
// direct self-calls as `"__err__"` bottom in return-inference mode).
func xaTypEvalFnRet(hn any, kstk any, state any) any {
	fhit := xaSbGetVal(hn, nth(1, state))
	rt := func() any { if (fhit == nil) { return 0 }; return alTail(fhit) }()
	if (!(alEqual(rt, 0))) {
		if ((!(nth(4, state) == nil)) &&
			alEqual(rt, 1) &&
			alTruthy(xaTypFnIsRawI64P(hn, nth(5, state), nth(2, state)))) {
			return xaTypCont(0, kstk, state)
		} else {
			return xaTypCont(rt, kstk, state)
		}
	} else if (alEq(nth(4, state), true) && alEqual(hn, alHead(state))) {
		return xaTypCont("__err__", kstk, state)
	} else {
		return xaTypCont(0, kstk, state)
	}
}

// Type-inference call dispatcher handling internal parallel ops, shadowing locals, struct/ADT constructors,
// `vec-ref`/`at`/`put`, and builtins.
func xaTypEvalCall(hn0 any, args any, env any, kstk any, state any) any {
	if (alEqual(hn0, "__xa_par_vec") || alEqual(hn0, "__xa_par_run")) {
		return xaTypCont("vec", kstk, state)
	} else if alEqual(hn0, "__xa_par_ref") {
		return xaTypCont(0, kstk, state)
	} else if alEqual(hn0, "__xa_future") {
		return xaTypCont("future", kstk, state)
	} else if (!(xaSbHasP(hn0, env) == nil)) {
		return xaTypCont(0, kstk, state)
	} else if alTruthy(xaSbHasP(hn0, nth(5, state))) {
		fhit := xaSbGetVal(hn0, nth(1, state))
		rt := func() any { if (fhit == nil) { return 0 }; return alTail(fhit) }()
		if (alEqual(rt, 0) &&
			(nth(4, state) == nil) &&
			alTruthy(xaPubStdNameP(hn0)) &&
			(xaSbGetVal(alCat(" ?user_std:", hn0), nth(2, state)) == nil)) {
			bt := xaTypBuiltinRet(hn0, xaListLen(args))
			if (!(alEqual(bt, 0))) {
				return xaTypCont(bt, kstk, state)
			} else {
				return xaTypEvalFnRet(hn0, kstk, state)
			}
		} else {
			return xaTypEvalFnRet(hn0, kstk, state)
		}
	} else {
		hn := xaBiName(hn0)
		argc := xaListLen(args)
		if (alEqual(hn, "error") || alEqual(hn, "__xa_contract_fail")) {
			return xaTypCont("__err__", kstk, state)
		} else if alEqual(hn, "not") {
			return xaTypCont("bool", kstk, state)
		} else if alEqual(hn, "cons") {
			return xaTypCont(func() any { if alEqual(argc, 2) { return "pair" }; return 0 }(), kstk, state)
		} else if alEqual(hn, "list") {
			return xaTypCont(func() any { if (argc > 0) { return "list" }; return 0 }(), kstk, state)
		} else if (alEqual(hn, "vec") || alEqual(hn, "__xa_raw_f64_struct") || alEqual(hn, "__xa_raw_i64_struct")) {
			return xaTypEvalVec(hn, args, env, kstk, state)
		} else if alEqual(hn, "__xa_raw_f64_ref") {
			return xaTypCont("f64", kstk, state)
		} else if alEqual(hn, "__xa_raw_i64_ref") {
			return xaTypCont(0, kstk, state)
		} else if (alEqual(hn, "__xa_plain_vec_p") ||
			alEqual(hn, "__xa_raw_f64_struct_p") ||
			alEqual(hn, "__xa_raw_i64_struct_p")) {
			return xaTypCont("bool", kstk, state)
		} else if alEqual(hn, "vec-set") {
			if (argc >= 1) {
				return xaTypEval(alHead(args), env, alCons([]any{5, args, env}, kstk), state)
			} else {
				return xaTypCont("vec", kstk, state)
			}
		} else if alEqual(hn, "vec-ref") {
			if (alEqual(argc, 2) && numberp(nth(1, args)) && (nth(1, args) >= 1)) {
				return xaTypEval(alHead(args), env, alCons([]any{4, nth(1, args)}, kstk), state)
			} else {
				return xaTypCont(0, kstk, state)
			}
		} else if (alEqual(hn, "at") && alEqual(argc, 2)) {
			return xaTypEval(alHead(args), env, alCons([]any{6, nth(1, args)}, kstk), state)
		} else if (alEqual(hn, "put") && alEqual(argc, 3)) {
			return xaTypEval(alHead(args), env, alCons([]any{7, args, env}, kstk), state)
		} else if (alEqual(hn, "int") && alEqual(argc, 1)) {
			return xaTypEval(alHead(args), env, alCons([]any{8}, kstk), state)
		} else if (alEqual(argc, 2) &&
			(alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*") || alEqual(hn, "/"))) {
			return xaTypEval(alHead(args), env, alCons([]any{9, nth(1, args), env}, kstk), state)
		} else {
			bt := xaTypBuiltinRet(hn, argc)
			if (!(alEqual(bt, 0))) {
				return xaTypCont(bt, kstk, state)
			} else {
				return xaTypEvalFnRet(hn0, kstk, state)
			}
		}
	}
}

// Lowercase numeric-tower name the `(quote <T>)` tag of a typed `let`/`let*` binder declares, or nil for every
// other tag. Only `int` and `num` are read here, and only when the module declares no struct or ADT shadowing
// that name: they are the two annotations the generic pass reads back wider than a literal initializer's own
// `i64` or `f64`, so Pass A must honour them or the two passes disagree about the binding's type.
func xaTypAnnNumName(tag any, state any) any {
	if (pairp(tag) &&
		symbolp(alHead(tag)) &&
		alEqual(alStr(alHead(tag)), "quote") &&
		pairp(alTail(tag)) &&
		(alTail(alTail(tag)) == nil) &&
		symbolp(nth(1, tag)) &&
		(!(nth(1, tag) == nil))) {
		s := stringDowncase(alStr(nth(1, tag)))
		if (!(xaTypStypesRec(s, nth(2, state)) == nil)) {
			return nil
		} else if alEqual(s, "int") {
			return "int"
		} else if (alEqual(s, "num") || alEqual(s, "number")) {
			return "num"
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Widens a typed binder's initializer type to the `int` or `num` the binder declares, leaving every other
// inferred type exactly as it was: `(let (((x int) 5)) x)` infers `int`, not the literal's `i64`.
func xaTypAnnWiden(d any, val any) any {
	if alEqual(d, "int") {
		if (alEqual(val, 1) || alEqual(val, "int")) {
			return "int"
		} else {
			return val
		}
	} else if alEqual(d, "num") {
		if (alEqual(val, 1) || (stringp(val) && alTruthy(xaStrIn(val, "int", "num", "f64", "float")))) {
			return "num"
		} else {
			return val
		}
	} else {
		return val
	}
}

// Type-inference step for `let`/`let*`, threading inferred initializer types into the body environment.
func xaTypEvalLet(isstar any, args any, env any, kstk any, state any) any {
	bnds := alHead(args)
	body := alTail(args)
	if (body == nil) {
		return xaTypCont(0, kstk, state)
	} else {
		lastb := xaTypLastExpr(body)
		if (bnds == nil) {
			return xaTypEval(lastb, env, kstk, state)
		} else {
			b0 := alHead(bnds)
			v0 := alStr(xaMacBndVar(b0))
			fr := func() any { if alTruthy(isstar) { return []any{2, v0, alTail(bnds), lastb, env} }; return []any{1, v0, alTail(bnds), lastb, env, env} }()
			return xaTypEval(nth(1, b0), env, alCons(fr, kstk), state)
		}
	}
}

// Core explicit-stack gradual type inferencer computing the static type of an expression under `env` and `state`.
func xaTypEval(expr any, env any, kstk any, state any) any {
	if (expr == nil) {
		return xaTypCont("nil", kstk, state)
	} else if f64p(expr) {
		return xaTypCont("f64", kstk, state)
	} else if numberp(expr) {
		return xaTypCont(xaTypIntLitType(expr), kstk, state)
	} else if stringp(expr) {
		return xaTypCont("str", kstk, state)
	} else if symbolp(expr) {
		nm := alStr(expr)
		hit := xaAvlGet(nm, env)
		if ((hit == nil) == nil) {
			return xaTypCont(alTail(hit), kstk, state)
		} else if alEqual(nm, "t") {
			return xaTypCont("bool", kstk, state)
		} else {
			return xaTypCont(0, kstk, state)
		}
	} else if (pairp(expr) == nil) {
		return xaTypCont(0, kstk, state)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaTypCont(0, kstk, state)
		} else {
			hn := alStr(hd)
			if alEqual(hn, "quote") {
				return xaTypCont(xaTypQuoteType(alHead(args)), kstk, state)
			} else if alEqual(hn, "__xa_vec_lit") {
				return xaTypCont(
					alOr(xaTypNullaryAdtLiteral(args, nth(0, state), nth(2, state)), func() any { return "vec" }),
					kstk,
					state,
				)
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
				if (args == nil) {
					return xaTypCont(0, kstk, state)
				} else {
					return xaTypEval(xaTypLastExpr(args), env, kstk, state)
				}
			} else if alEqual(hn, "__xa_uniq") {
				if (pairp(alTail(args)) && pairp(alTail(alTail(args))) && alTruthy(xaCcCopyTagP(nth(2, args)))) {
					return xaTypEval(nth(1, nth(2, args)), env, kstk, state)
				} else if pairp(alTail(args)) {
					d := func() any { if pairp(alTail(alTail(args))) { return xaTypAnnNumName(nth(2, args), state) }; return nil }()
					return xaTypEval(
						nth(1, args),
						env,
						func() any { if (d == nil) { return kstk }; return alCons([]any{14, d}, kstk) }(),
						state,
					)
				} else {
					return xaTypCont(0, kstk, state)
				}
			} else if alEqual(hn, "let") {
				return xaTypEvalLet(nil, args, env, kstk, state)
			} else if alEqual(hn, "let*") {
				return xaTypEvalLet(true, args, env, kstk, state)
			} else if alEqual(hn, "mv-let") {
				body := alTail(alTail(args))
				if (body == nil) {
					return xaTypCont(0, kstk, state)
				} else {
					return xaTypEval(xaTypLastExpr(body), xaTypEnvShadow(alHead(args), env), kstk, state)
				}
			} else if alEqual(hn, "lambda") {
				return xaTypCont("fn", kstk, state)
			} else if alEqual(hn, "__xa_setq") {
				if pairp(alTail(args)) {
					return xaTypEval(nth(1, args), env, kstk, state)
				} else {
					return xaTypCont(0, kstk, state)
				}
			} else if alEqual(hn, "if") {
				if alEqual(xaListLen(args), 3) {
					yes := xaTypF64TestEnv(alHead(args), true, env, state)
					no := xaTypF64TestEnv(alHead(args), nil, env, state)
					if (yes == nil) {
						if alTruthy(no) {
							return xaTypEval(nth(2, args), alTail(no), kstk, state)
						} else {
							return xaTypCont("__err__", kstk, state)
						}
					} else if (no == nil) {
						return xaTypEval(nth(1, args), alTail(yes), kstk, state)
					} else {
						return xaTypEval(
							nth(1, args),
							alTail(yes),
							alCons([]any{0, nil, []any{nth(2, args)}, alTail(no)}, kstk),
							state,
						)
					}
				} else {
					return xaTypCont(0, kstk, state)
				}
			} else if alEqual(hn, "cond") {
				es := xaTypCondExprs(args, env, state, nil, nil)
				if (es == nil) {
					return xaTypCont(0, kstk, state)
				} else {
					return xaTypEval(
						alHead(alHead(es)),
						alTail(alHead(es)),
						alCons([]any{11, nil, alTail(es)}, kstk),
						state,
					)
				}
			} else if alEqual(hn, "case") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaTypCont(0, kstk, state)
				} else {
					es := xaTypCaseExprs(alTail(args), nil, nil)
					if (es == nil) {
						return xaTypCont(0, kstk, state)
					} else {
						return xaTypEval(alHead(es), env, alCons([]any{0, nil, alTail(es), env}, kstk), state)
					}
				}
			} else if alEqual(hn, "and") {
				if (args == nil) {
					return xaTypCont("bool", kstk, state)
				} else {
					return xaTypEval(xaTypLastExpr(args), env, alCons([]any{3}, kstk), state)
				}
			} else if alEqual(hn, "or") {
				if (args == nil) {
					return xaTypCont(0, kstk, state)
				} else {
					return xaTypEval(alHead(args), env, alCons([]any{0, nil, alTail(args), env}, kstk), state)
				}
			} else if (alEqual(hn, "__xa_while") || alEqual(hn, "catch-return") || alEqual(hn, "return-val")) {
				return xaTypCont(0, kstk, state)
			} else if alEqual(hn, "values") {
				if (args == nil) {
					return xaTypCont("nil", kstk, state)
				} else {
					return xaTypCont(0, kstk, state)
				}
			} else {
				return xaTypEvalCall(hn, args, env, kstk, state)
			}
		}
	}
}

// Continuation machine for `xa-typ-eval` handling branch joins, `let`/`let*` bindings, struct
// indexing/updates, `int`, and `+`/`-`/`*`/`/` f64 propagation.
func xaTypCont(val any, kstk any, state any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			nacc := xaTypJoin2(nth(1, fr), val)
			todo := nth(2, fr)
			if alEqual(nacc, 0) {
				return xaTypCont(0, rem, state)
			} else if (todo == nil) {
				return xaTypCont(func() any { if (nacc == nil) { return 0 }; return nacc }(), rem, state)
			} else {
				return xaTypEval(
					alHead(todo),
					nth(3, fr),
					alCons([]any{0, nacc, alTail(todo), nth(3, fr)}, rem),
					state,
				)
			}
		} else if alEqual(kind, 11) {
			joined := xaTypJoin2(nth(1, fr), val)
			todo := nth(2, fr)
			if (alEqual(joined, 0) || (todo == nil)) {
				return xaTypCont(joined, rem, state)
			} else {
				return xaTypEval(
					alHead(alHead(todo)),
					alTail(alHead(todo)),
					alCons([]any{11, joined, alTail(todo)}, rem),
					state,
				)
			}
		} else if alEqual(kind, 1) {
			vn := nth(1, fr)
			btodo := nth(2, fr)
			lastb := nth(3, fr)
			oenv := nth(4, fr)
			cenv := nth(5, fr)
			btyp := func() any { if (alEqual(val, "__err__") || (!(xaSbHasP(vn, nth(3, state)) == nil))) { return 0 }; return val }()
			nenv := xaAvlPut(vn, btyp, cenv)
			if (btodo == nil) {
				return xaTypEval(lastb, nenv, rem, state)
			} else {
				bn := alHead(btodo)
				nvn := alStr(xaMacBndVar(bn))
				return xaTypEval(nth(1, bn), oenv, alCons([]any{1, nvn, alTail(btodo), lastb, oenv, nenv}, rem), state)
			}
		} else if alEqual(kind, 2) {
			vn := nth(1, fr)
			btodo := nth(2, fr)
			lastb := nth(3, fr)
			cenv := nth(4, fr)
			btyp := func() any { if (alEqual(val, "__err__") || (!(xaSbHasP(vn, nth(3, state)) == nil))) { return 0 }; return val }()
			nenv := xaAvlPut(vn, btyp, cenv)
			if (btodo == nil) {
				return xaTypEval(lastb, nenv, rem, state)
			} else {
				bn := alHead(btodo)
				nvn := alStr(xaMacBndVar(bn))
				return xaTypEval(nth(1, bn), nenv, alCons([]any{2, nvn, alTail(btodo), lastb, nenv}, rem), state)
			}
		} else if alEqual(kind, 3) {
			return xaTypCont(func() any { if alEqual(val, "bool") { return "bool" }; return 0 }(), rem, state)
		} else if alEqual(kind, 4) {
			if alTruthy(xaTypIsStructP(val)) {
				return xaTypCont(xaTypStFieldFor(val, nth(1, fr), state), rem, state)
			} else {
				return xaTypCont(0, rem, state)
			}
		} else if alEqual(kind, 5) {
			if alTruthy(xaTypIsStructP(val)) {
				return xaTypVecsetStruct(val, nth(1, fr), nth(2, fr), rem, state)
			} else {
				return xaTypCont("vec", rem, state)
			}
		} else if alEqual(kind, 6) {
			if (alEqual(val, "str") ||
				alEqual(val, "slice") ||
				alEqual(val, "i32-vec") ||
				alEqual(val, "u8-vec")) {
				return xaTypCont(1, rem, state)
			} else if (alEqual(val, "f64-vec") || alEqual(val, "f32-vec")) {
				return xaTypCont("f64", rem, state)
			} else {
				arg1 := nth(1, fr)
				if (alTruthy(xaTypIsStructP(val)) && numberp(arg1) && (arg1 >= 1)) {
					return xaTypCont(xaTypStFieldFor(val, arg1, state), rem, state)
				} else {
					return xaTypCont(0, rem, state)
				}
			}
		} else if alEqual(kind, 7) {
			if (alEqual(val, "map") ||
				alEqual(val, "vec") ||
				alEqual(val, "i64-vec") ||
				alEqual(val, "f64-vec") ||
				alEqual(val, "f32-vec") ||
				alEqual(val, "i32-vec") ||
				alEqual(val, "u8-vec")) {
				return xaTypCont(val, rem, state)
			} else if alTruthy(xaTypIsStructP(val)) {
				return xaTypVecsetStruct(val, nth(1, fr), nth(2, fr), rem, state)
			} else {
				return xaTypCont(0, rem, state)
			}
		} else if alEqual(kind, 8) {
			return xaTypCont(
				func() any {
					if alEqual(val, 1) {
						return 1
					} else if (alEqual(val, "int") || alEqual(val, "num")) {
						return "int"
					} else {
						return 0
					}
				}(),
				rem,
				state,
			)
		} else if alEqual(kind, 9) {
			if alTruthy(xaTypNumBaseMonoP(val)) {
				return xaTypEval(nth(1, fr), nth(2, fr), alCons([]any{10, val}, rem), state)
			} else {
				return xaTypCont(0, rem, state)
			}
		} else if alEqual(kind, 10) {
			return xaTypCont(xaTypNumResMono(nth(1, fr), val), rem, state)
		} else if alEqual(kind, 12) {
			if alEqual(val, nth(6, fr)) {
				return xaTypVecChkStep(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, state)
			} else {
				return xaTypCont(nth(2, fr), rem, state)
			}
		} else if alEqual(kind, 13) {
			if alEqual(val, "__err__") {
				return xaTypCont("__err__", rem, state)
			} else {
				return xaTypCont(
					func() any { if alEqual(val, nth(2, fr)) { return nth(1, fr) }; return "vec" }(),
					rem,
					state,
				)
			}
		} else if alEqual(kind, 14) {
			return xaTypCont(xaTypAnnWiden(nth(1, fr), val), rem, state)
		} else {
			return xaTypCont(0, rem, state)
		}
	}
}

// Evaluates `xa-typ-eval` and maps unreachable `"__err__"` bottom results back to `0` (`any`).
func xaTypInferVal(expr any, env any, state any) any {
	r := xaTypEval(expr, env, nil, state)
	if alEqual(r, "__err__") {
		return 0
	} else {
		return r
	}
}

// Merges declared `i64` parameter types with inferred fixparam flags so codegen treats either as proven fixnum.
func xaTypMergeFpFlags(ptypes any, pflags any, acc any) any {
	if (ptypes == nil) {
		return reverse(acc)
	} else {
		pt := alHead(ptypes)
		pf := func() any { if (pflags == nil) { return 0 }; return alHead(pflags) }()
		nf := func() any { if (alEqual(pt, 1) || alEqual(pf, 1)) { return 1 }; return 0 }()
		return xaTypMergeFpFlags(
			alTail(ptypes),
			func() any { if (pflags == nil) { return nil }; return alTail(pflags) }(),
			alCons(nf, acc),
		)
	}
}

// Checks whether a fixparam flag list contains at least one proven fixnum (`1`) parameter.
func xaTypHasOneP(xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), 1) {
		return true
	} else {
		return xaTypHasOneP(alTail(xs))
	}
}

// Refines untyped (`0`) parameter slots in `ftypes` to `1` (`i64`) whenever inter-procedural fixparam
// inference proved them fixnum.
func xaTypEnrichPtypes(ptypes any, pflags any, acc any) any {
	if (ptypes == nil) {
		return reverse(acc)
	} else {
		pt := alHead(ptypes)
		pf := func() any { if (pflags == nil) { return 0 }; return alHead(pflags) }()
		nt := func() any { if (alEqual(pt, 0) && alEqual(pf, 1)) { return 1 }; return pt }()
		return xaTypEnrichPtypes(
			alTail(ptypes),
			func() any { if (pflags == nil) { return nil }; return alTail(pflags) }(),
			alCons(nt, acc),
		)
	}
}

// Converts a fixparam flag list (`1`/`0`) into a gradual parameter-type list for functions lacking explicit
// annotations.
func xaTypFlagsToPtypes(pflags any, acc any) any {
	if (pflags == nil) {
		return reverse(acc)
	} else {
		return xaTypFlagsToPtypes(
			alTail(pflags),
			alCons(func() any { if alEqual(alHead(pflags), 1) { return 1 }; return 0 }(), acc),
		)
	}
}

// Synchronizes `ftypes` and `xcmfixparams` bidirectionally across all functions so declared `i64` params
// and inferred fixparams reinforce each other.
func xaTypSyncFixLoop(names any, funs any, ftypes any, fixp any) any {
	if (names == nil) {
		return alCons(ftypes, fixp)
	} else {
		fn := alHead(names)
		fhit := xaSbGetVal(fn, ftypes)
		pflags := xaSbGetVal(fn, fixp)
		if (!(fhit == nil)) {
			ptypes := alHead(fhit)
			ret := alTail(fhit)
			mflags := xaTypMergeFpFlags(ptypes, pflags, nil)
			nfixp := func() any { if alTruthy(xaTypHasOneP(mflags)) { return xaSbPut(fn, mflags, fixp) }; return fixp }()
			eptypes := func() any { if (pflags == nil) { return ptypes }; return xaTypEnrichPtypes(ptypes, pflags, nil) }()
			nftypes := func() any { if (pflags == nil) { return ftypes }; return xaSbPut(fn, alCons(eptypes, ret), ftypes) }()
			return xaTypSyncFixLoop(alTail(names), funs, nftypes, nfixp)
		} else if (!(pflags == nil)) {
			if alTruthy(xaTypHasOneP(pflags)) {
				nptypes := xaTypFlagsToPtypes(pflags, nil)
				return xaTypSyncFixLoop(alTail(names), funs, xaSbPut(fn, alCons(nptypes, 0), ftypes), fixp)
			} else {
				return xaTypSyncFixLoop(alTail(names), funs, ftypes, fixp)
			}
		} else {
			return xaTypSyncFixLoop(alTail(names), funs, ftypes, fixp)
		}
	}
}

// Reuse mutability facts across the gradual passes, generic inference, and bottom-flag probes.
func xaTypBuildMsets(names any, funs any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		body := nth(3, alGet(funs, fn))
		ms := func() any { if (body == nil) { return nil }; return xaTypScanMsetLoop(body, nil) }()
		return xaTypBuildMsets(
			alTail(names),
			funs,
			func() any { if (ms == nil) { return acc }; return alPut(acc, fn, ms) }(),
		)
	}
}

// Runs one inter-procedural gradual return-type inference pass over functions whose return type is still `0` (`any`).
func xaTypInferRound(names any, funs any, ftypes any, stypes any, msets any) any {
	if (names == nil) {
		return ftypes
	} else {
		fn := alHead(names)
		fhit := xaSbGetVal(fn, ftypes)
		ptypes := func() any { if (fhit == nil) { return nil }; return alHead(fhit) }()
		ret := func() any { if (fhit == nil) { return 0 }; return alTail(fhit) }()
		if (!(alEqual(ret, 0))) {
			return xaTypInferRound(alTail(names), funs, ftypes, stypes, msets)
		} else {
			frec := xaSbGetVal(fn, funs)
			params := nth(2, frec)
			body := nth(3, frec)
			if (body == nil) {
				return xaTypInferRound(alTail(names), funs, ftypes, stypes, msets)
			} else {
				mset := alGet(msets, fn)
				env0 := xaTypEnvBindParams(params, ptypes, nil)
				state := []any{fn, ftypes, stypes, mset, true, funs}
				inf := xaTypInferVal(xaTypLastExpr(body), env0, state)
				if (alEqual(inf, 0) || alEqual(inf, "nil")) {
					return xaTypInferRound(alTail(names), funs, ftypes, stypes, msets)
				} else {
					nptypes := func() any { if (ptypes == nil) { return xaTypMkZeros(xaListLen(params), nil) }; return ptypes }()
					return xaTypInferRound(alTail(names), funs, xaSbPut(fn, alCons(nptypes, inf), ftypes), stypes, msets)
				}
			}
		}
	}
}

// Expected argument-type table for `f32-vec`, `i32-vec`, and `u8-vec` builtins indexed by call arity and
// argument position.
func xaTypBuiltinVec3Arg(hn any, argc any, idx any) any {
	if ((alEqual(argc, 1) && alTruthy(xaStrIn(hn, "f32-vec-len", "f32-vec-sum"))) ||
		(alEqual(argc, 2) && alTruthy(xaStrIn(hn, "f32-vec-dot", "f32-vec-add")))) {
		return "f32-vec"
	} else if (alEqual(argc, 2) && alEqual(hn, "f32-vec-scale")) {
		if alEqual(idx, 0) {
			return "f32-vec"
		} else {
			return 0
		}
	} else if ((alEqual(argc, 2) && alEqual(hn, "f32-vec-ref")) ||
		(alEqual(argc, 3) && alEqual(hn, "f32-vec-set"))) {
		if alEqual(idx, 0) {
			return "f32-vec"
		} else if alEqual(idx, 1) {
			return 1
		} else {
			return 0
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "f32-vec-make")) {
		if alEqual(idx, 0) {
			return 1
		} else {
			return 0
		}
	} else if ((alEqual(argc, 1) && alTruthy(xaStrIn(hn, "i32-vec-len", "i32-vec-sum"))) ||
		(alEqual(argc, 2) && alTruthy(xaStrIn(hn, "i32-vec-add", "i32-vec-dot")))) {
		return "i32-vec"
	} else if ((alEqual(argc, 2) && alEqual(hn, "i32-vec-ref")) ||
		(alEqual(argc, 3) && alEqual(hn, "i32-vec-set"))) {
		if alEqual(idx, 0) {
			return "i32-vec"
		} else {
			return 1
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "i32-vec-make")) {
		return 1
	} else if (alEqual(argc, 1) && alTruthy(xaStrIn(hn, "u8-vec-len", "u8-vec-sum"))) {
		return "u8-vec"
	} else if ((alEqual(argc, 2) && alEqual(hn, "u8-vec-ref")) ||
		(alEqual(argc, 3) && alTruthy(xaStrIn(hn, "u8-vec-set", "u8-vec-find")))) {
		if alEqual(idx, 0) {
			return "u8-vec"
		} else {
			return 1
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "u8-vec-make")) {
		return 1
	} else if (alEqual(argc, 3) && alEqual(hn, "u8-vec-copy-str")) {
		if alEqual(idx, 0) {
			return "u8-vec"
		} else if alEqual(idx, 1) {
			return 1
		} else {
			return "str"
		}
	} else {
		return nil
	}
}

// Recognize the arity of each strbuf append for typing and ownership transfer.
func xaStrbufUpdateP(hn any, argc any) any {
	return alOr(
		alAnd(
			alEqual(argc, 2),
			func() any {
				return xaStrIn(hn, "strbuf-push-byte!", "strbuf-push-str!", "strbuf-push-i64!")
			},
		),
		func() any {
			return alAnd(
				alEqual(argc, func() any { if alEqual(hn, "strbuf-push-backref!") { return 3 }; return 4 }()),
				func() any {
					return xaStrIn(hn, "strbuf-push-slice!", "strbuf-push-backref!")
				},
			)
		},
	)
}

// Filters builtin signatures by initial byte before checking arity and argument position.
func xaTypBuiltinArgType(hn any, argc any, idx any) any {
	if (alLen(hn) == 0) {
		return 0
	} else {
		__xar_case_k := alAt(hn, 0)
		switch __xar_case_k {
		case 102:
			if ((alEqual(hn, "fx-") && (alEqual(argc, 1) || alEqual(argc, 2))) ||
				(alEqual(argc, 2) &&
					alTruthy(xaStrIn(
						hn,
						"fx+",
						"fx*",
						"fx/",
						"fxmod",
						"fx<",
						"fx>",
						"fx<=",
						"fx>=",
						"fx=",
						"fxand",
						"fxor",
						"fxxor",
						"fxshl",
						"fxshr",
					)))) {
				return 1
			} else if ((alEqual(argc, 1) && alTruthy(xaStrIn(hn, "f64sqrt", "f64->int", "f64->str"))) ||
				(alEqual(argc, 2) &&
					alTruthy(xaStrIn(hn, "f64+", "f64-", "f64*", "f64/", "f64<", "f64>", "f64=")))) {
				return "f64"
			} else if ((alEqual(argc, 1) && alTruthy(xaStrIn(hn, "f64-vec-len", "f64-vec-sum"))) ||
				(alEqual(argc, 2) && alTruthy(xaStrIn(hn, "f64-vec-dot", "f64-vec-add", "f64-vec-mul")))) {
				return "f64-vec"
			} else if (alEqual(argc, 2) && alEqual(hn, "f64-vec-scale")) {
				if alEqual(idx, 0) {
					return "f64-vec"
				} else {
					return "f64"
				}
			} else if (alEqual(argc, 3) && alEqual(hn, "f64-vec-set")) {
				if alEqual(idx, 0) {
					return "f64-vec"
				} else if alEqual(idx, 1) {
					return 1
				} else {
					return 0
				}
			} else if (alEqual(argc, 2) && alEqual(hn, "f64-vec-ref")) {
				if alEqual(idx, 0) {
					return "f64-vec"
				} else {
					return 1
				}
			} else if (alEqual(argc, 1) && alEqual(hn, "force")) {
				return "future"
			} else {
				ty := xaTypBuiltinVec3Arg(hn, argc, idx)
				if (ty == nil) {
					return 0
				} else {
					return ty
				}
			}
		case 105:
			if (alEqual(argc, 2) && alEqual(hn, "i64-vec-make")) {
				return 1
			} else if (alEqual(argc, 1) && alTruthy(xaStrIn(hn, "i64-vec-len", "i64-vec-sum"))) {
				return "i64-vec"
			} else if ((alEqual(argc, 2) && alEqual(hn, "i64-vec-ref")) ||
				(alEqual(argc, 3) && alEqual(hn, "i64-vec-set"))) {
				if alEqual(idx, 0) {
					return "i64-vec"
				} else {
					return 1
				}
			} else {
				ty := xaTypBuiltinVec3Arg(hn, argc, idx)
				if (ty == nil) {
					return 0
				} else {
					return ty
				}
			}
		case 117:
			ty := xaTypBuiltinVec3Arg(hn, argc, idx)
			if (ty == nil) {
				return 0
			} else {
				return ty
			}
		case 98, 99, 104, 110, 115, 116:
			if (alEqual(argc, 1) && alEqual(hn, "strbuf-new")) {
				return 1
			} else if (alEqual(argc, 1) && alTruthy(xaStrIn(hn, "strbuf-to-str", "strbuf-len", "strbuf-clear!"))) {
				return "strbuf"
			} else if alTruthy(xaStrbufUpdateP(hn, argc)) {
				if alEqual(idx, 0) {
					return "strbuf"
				} else if alEqual(hn, "strbuf-push-i64!") {
					return 0
				} else if (alEqual(idx, 1) && alTruthy(xaStrIn(hn, "strbuf-push-str!", "strbuf-push-slice!"))) {
					return "str"
				} else {
					return 1
				}
			} else if ((alEqual(argc, 4) && alEqual(hn, "bytes-find-byte-in")) ||
				(alEqual(argc, 3) && alTruthy(xaStrIn(hn, "bytes-find-json-special", "bytes-skip-json-ws")))) {
				if alEqual(idx, 0) {
					return "str"
				} else {
					return 1
				}
			} else if (alEqual(argc, 3) && alEqual(hn, "bytes-span-eq")) {
				if alEqual(idx, 1) {
					return 1
				} else {
					return "str"
				}
			} else if (alTruthy(xaStrIn(hn, "string-append", "cat")) ||
				(alEqual(argc, 2) && alEqual(hn, "hmac-sha256")) ||
				(alEqual(argc, 1) &&
					alTruthy(xaStrIn(hn, "string-length", "string-downcase", "string-to-symbol", "sha256", "try-parse-lisp")))) {
				return "str"
			} else if ((alEqual(argc, 2) && alTruthy(xaStrIn(hn, "string-ref", "char-code-at", "byte"))) ||
				(alEqual(argc, 3) && alTruthy(xaStrIn(hn, "substring", "sub")))) {
				if alEqual(idx, 0) {
					return "str"
				} else {
					return 1
				}
			} else if (alEqual(argc, 1) && alEqual(hn, "symbol-to-string")) {
				return "sym"
			} else if (alEqual(argc, 1) && alEqual(hn, "number-to-string")) {
				return "int"
			} else if (alEqual(argc, 2) && alEqual(idx, 0) && alEqual(hn, "send")) {
				return "pid"
			} else if (alEqual(argc, 2) && alEqual(idx, 0) && alEqual(hn, "has")) {
				return "map"
			} else {
				return 0
			}
		case 100, 103, 109:
			if (alEqual(argc, 1) && alEqual(hn, "monitor")) {
				return "pid"
			} else if (alEqual(argc, 2) && alEqual(hn, "mod")) {
				return "int"
			} else if ((alEqual(argc, 1) && alTruthy(xaStrIn(hn, "map-len", "map-keys"))) ||
				(alEqual(argc, 2) &&
					(alEqual(hn, "map-merge") ||
						(alEqual(idx, 0) && alTruthy(xaStrIn(hn, "map-get", "get", "map-has", "map-del", "del"))))) ||
				(alEqual(argc, 3) &&
					alEqual(idx, 0) &&
					alTruthy(xaStrIn(hn, "map-put", "map-get-or", "get-or")))) {
				return "map"
			} else {
				return 0
			}
		case 112:
			if ((alEqual(argc, 1) && alEqual(hn, "pvec-len")) ||
				(alEqual(argc, 2) && alEqual(idx, 0) && alTruthy(xaStrIn(hn, "pvec-ref", "pvec-push"))) ||
				(alEqual(argc, 3) && alEqual(idx, 0) && alTruthy(xaStrIn(hn, "pvec-set", "pvec-get-or")))) {
				return "pvec"
			} else if ((alEqual(argc, 2) && alEqual(idx, 1) && alEqual(hn, "pvec-ref")) ||
				(alEqual(argc, 3) && alEqual(idx, 1) && alTruthy(xaStrIn(hn, "pvec-set", "pvec-get-or")))) {
				return 1
			} else if (alEqual(argc, 2) && alEqual(idx, 1) && alEqual(hn, "pmap-vec")) {
				return "vec"
			} else {
				return 0
			}
		case 118:
			if (alEqual(argc, 3) && alEqual(hn, "vec-get-or")) {
				if alEqual(idx, 0) {
					return "vec"
				} else if alEqual(idx, 1) {
					return 1
				} else {
					return 0
				}
			} else {
				return 0
			}
		case 97:
			if (alEqual(argc, 2) && alEqual(idx, 1) && alEqual(hn, "at")) {
				return 1
			} else {
				return 0
			}
		default:
			return 0
		}
	}
}

// Pushes a sequence of body expressions onto the bidirectional typecheck stack, passing `exp` only to the
// final tail expression.
func xaTypChkPushSeq(exprs any, env any, exp any, stk any) any {
	if (exprs == nil) {
		return stk
	} else if (alTail(exprs) == nil) {
		return alCons([]any{alHead(exprs), env, exp}, stk)
	} else {
		return xaTypChkPushSeq(alTail(exprs), env, exp, alCons([]any{alHead(exprs), env, 0}, stk))
	}
}

// Checks `let` initializers in outer scope and extends the type environment with inferred types of unmutated bindings.
func xaTypChkLetBnds(bnds any, oenv any, cenv any, state any, stk any) any {
	if (bnds == nil) {
		return alCons(cenv, stk)
	} else {
		b := alHead(bnds)
		vn := alStr(xaMacBndVar(b))
		rhs := nth(1, b)
		tb := xaTypInferVal(rhs, oenv, state)
		tbind := func() any { if (xaSbHasP(vn, nth(3, state)) == nil) { return tb }; return 0 }()
		return xaTypChkLetBnds(
			alTail(bnds),
			oenv,
			xaAvlPut(vn, tbind, cenv),
			state,
			alCons([]any{rhs, oenv, 0}, stk),
		)
	}
}

// Checks `let*` initializers sequentially while threading each unmutated binding's inferred type into
// subsequent bindings.
func xaTypChkLetstarBnds(bnds any, cenv any, state any, stk any) any {
	if (bnds == nil) {
		return alCons(cenv, stk)
	} else {
		b := alHead(bnds)
		vn := alStr(xaMacBndVar(b))
		rhs := nth(1, b)
		tb := xaTypInferVal(rhs, cenv, state)
		tbind := func() any { if (xaSbHasP(vn, nth(3, state)) == nil) { return tb }; return 0 }()
		return xaTypChkLetstarBnds(
			alTail(bnds),
			xaAvlPut(vn, tbind, cenv),
			state,
			alCons([]any{rhs, cenv, 0}, stk),
		)
	}
}

// Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
// test's mono type minus `opt:` must be compatible with `exp`; a `nil`-typed test never takes the clause.
func xaTypChkTestOnly(test any, env any, exp any, state any) any {
	if alEqual(exp, 0) {
		return true
	} else {
		tr := func() any { if alTruthy(xaTypCondCatchAllP(test, env, nth(5, state))) { return "bool" }; return xaTypEval(test, env, nil, state) }()
		vt := func() any { if alTruthy(xaTypIsOptP(tr)) { return xaTypOptInner(tr) }; return tr }()
		if (alEqual(tr, "nil") || alEqual(tr, "__err__")) {
			return true
		} else if alTruthy(xaTypCompatP(vt, exp)) {
			return true
		} else {
			panic(alCat("Type error in ", alCat(alHead(state), alCat(": return expected ", alCat(xaTypName(exp), alCat(", got ", xaTypName(vt)))))))
		}
	}
}

// Checks each reachable `cond` test and body with facts from preceding tests and its own guard, stopping after a
// catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
func xaTypChkCondCls(cls any, env any, exp any, stk any, state any, exh any) any {
	if (cls == nil) {
		if (alTruthy(exh) || alEqual(exp, 0)) {
			return stk
		} else {
			return alCons([]any{nil, env, exp}, stk)
		}
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaTypChkCondCls(alTail(cls), env, exp, stk, state, exh)
		} else {
			test := alHead(cl)
			testStk := alCons([]any{test, env, 0}, stk)
			branch := xaTypF64TestEnv(test, true, env, state)
			next := xaTypF64TestEnv(test, nil, env, state)
			bodyStk := func() any {
				if alTruthy(branch) {
					if (alTail(cl) == nil) {
						_ok := xaTypChkTestOnly(test, env, exp, state)
						return testStk
					} else {
						return xaTypChkPushSeq(alTail(cl), alTail(branch), exp, testStk)
					}
				} else {
					return testStk
				}
			}()
			if ((next == nil) || alTruthy(xaTypCondCatchAllP(test, env, nth(5, state)))) {
				return bodyStk
			} else {
				return xaTypChkCondCls(
					alTail(cls),
					alTail(next),
					exp,
					bodyStk,
					state,
					alOr(exh, func() any { return xaTypCondLocalNeverNilP(test, env, state, true) }),
				)
			}
		}
	}
}

// Pushes all `case` clause body sequences checked against `exp` onto the typecheck stack,
// checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
func xaTypChkCaseCls(cls any, hasdef any, env any, exp any, stk any) any {
	if (cls == nil) {
		if (alTruthy(hasdef) || alEqual(exp, 0)) {
			return stk
		} else {
			return alCons([]any{nil, env, exp}, stk)
		}
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaTypChkCaseCls(alTail(cls), hasdef, env, exp, stk)
		} else {
			nd := alOr(
				hasdef,
				func() any {
					return alAnd(pairp(alTail(cl)), func() any { return xaCaseIsDefHeadP(alHead(cl)) })
				},
			)
			s1 := func() any { if (alTail(cl) == nil) { return func() any { if alEqual(exp, 0) { return stk }; return alCons([]any{nil, env, exp}, stk) }() }; return xaTypChkPushSeq(alTail(cl), env, exp, stk) }()
			return xaTypChkCaseCls(alTail(cls), nd, env, exp, s1)
		}
	}
}

// Pushes a list of expressions onto the typecheck stack with unconstrained (`0`) expected return type.
func xaTypChkPushAll0(exprs any, env any, stk any) any {
	if (exprs == nil) {
		return stk
	} else {
		return xaTypChkPushAll0(alTail(exprs), env, alCons([]any{alHead(exprs), env, 0}, stk))
	}
}

// Defers an `opt:*` mismatch against a nil-accepting target to `xa-gtyp-check-mod-lim` when `?has_gen` is set,
// because flow-sensitive nullable narrowing runs in `xa-gtyp-check-mod-lim` rather than the legacy mono pass.
func xaTypOptDeferP(ta any, exp any, stypes any) any {
	return alAnd(
		xaTypOptLikeP(ta),
		func() any {
			return alAnd(
				alOr(
					xaTypOptLikeP(exp),
					func() any {
						return (alEqual(exp, "nil") || alEqual(exp, "bool") || alEqual(exp, "list"))
					},
				),
				func() any {
					return alAnd((!(stypes == nil)), func() any { return xaSbHasP(" ?has_gen", stypes) })
				},
			)
		},
	)
}

// Recognizes both nullable runtime descriptor forms: the `"opt:<inner>"` string and the `(opt . inner)` pair.
func xaTypOptLikeP(tp any) any {
	return alOr(xaTypIsOptP(tp), func() any { return (pairp(tp) && alEq(alHead(tp), alSym("opt"))) })
}

// Verifies every call argument's inferred gradual type is compatible with the callee's declared parameter type.
func xaTypChkFnArgs(hn any, args any, ptypes any, env any, state any) any {
	if ((args == nil) || (ptypes == nil)) {
		return true
	} else {
		tk := alHead(ptypes)
		if alEqual(tk, 0) {
			return xaTypChkFnArgs(hn, alTail(args), alTail(ptypes), env, state)
		} else {
			ta := xaTypInferVal(alHead(args), env, state)
			if (alTruthy(xaTypCompatP(ta, tk)) || alTruthy(xaTypOptDeferP(ta, tk, nth(2, state)))) {
				return xaTypChkFnArgs(hn, alTail(args), alTail(ptypes), env, state)
			} else {
				panic(alCat("Type error in ", alCat(alHead(state), alCat(": argument to ", alCat(hn, alCat(" expected ", alCat(xaTypName(tk), alCat(", got ", xaTypName(ta)))))))))
			}
		}
	}
}

// Tests whether a non-generic gradual type is statically known to be non-numeric (unwrapping `opt:` for coarse legacy checking).
func xaTypNonNumP(ta0 any) any {
	ta := func() any { if alTruthy(xaTypIsOptP(ta0)) { return xaTypOptInner(ta0) }; return ta0 }()
	if alTruthy(xaNormOrDescP(ta)) {
		return xaTypNonNumAllP(alTail(ta))
	} else if (pairp(ta) && alEq(alHead(ta), alSym("opt"))) {
		return xaTypNonNumP(alTail(ta))
	} else {
		return ((!(alEqual(ta, 0))) &&
			(!(alEqual(ta, 1))) &&
			(!(alEqual(ta, "int"))) &&
			(!(alEqual(ta, "num"))) &&
			(!(alEqual(ta, "f64"))) &&
			(!(alEqual(ta, "__err__"))))
	}
}

// Tests whether EVERY member of a closed-union descriptor is non-numeric. The legacy mono pass stays
// permissive on a union that still has a numeric member, because flow-sensitive narrowing
// (`(if (numberp x) (+ x 1) 0)`) is proved by `xa-gtyp-check-mod-lim`, which rejects the un-narrowed call.
func xaTypNonNumAllP(ms any) any {
	if (ms == nil) {
		return nil
	} else if (xaTypNonNumP(alHead(ms)) == nil) {
		return nil
	} else if (alTail(ms) == nil) {
		return true
	} else {
		return xaTypNonNumAllP(alTail(ms))
	}
}

func xaTypNonPairP(ta0 any) any {
	ta := func() any { if alTruthy(xaTypIsOptP(ta0)) { return xaTypOptInner(ta0) }; return ta0 }()
	if alTruthy(xaNormOrDescP(ta)) {
		return xaTypNonPairAllP(alTail(ta))
	} else if (pairp(ta) && alEq(alHead(ta), alSym("opt"))) {
		return xaTypNonPairP(alTail(ta))
	} else {
		return ((!(alEqual(ta, 0))) &&
			(!(alEqual(ta, "__err__"))) &&
			(!(alEqual(ta, "nil"))) &&
			(!(alEqual(ta, "pair"))) &&
			(!(alEqual(ta, "list"))))
	}
}

// Tests whether EVERY member of a closed-union descriptor is a non-pair type. The legacy mono pass stays
// permissive on a union that still has a pair/list member; `xa-gtyp-check-mod-lim` rejects the
// un-narrowed `car` / `cdr` call and accepts the `pairp`-narrowed one.
func xaTypNonPairAllP(ms any) any {
	if (ms == nil) {
		return nil
	} else if (xaTypNonPairP(alHead(ms)) == nil) {
		return nil
	} else if (alTail(ms) == nil) {
		return true
	} else {
		return xaTypNonPairAllP(alTail(ms))
	}
}

// Strips one or more leading `"opt:"` prefixes from a mono-pass type string, mapping `"i64"` back to `1`.
func xaTypUnwrapOptStr(t0 any) any {
	if (stringp(t0) && (alLen(t0) >= 5) && alEqual(alSub(t0, 0, 4), "opt:")) {
		inner := alSub(t0, 4, alLen(t0))
		if alEqual(inner, "i64") {
			return 1
		} else {
			return xaTypUnwrapOptStr(inner)
		}
	} else {
		return t0
	}
}

// Unwraps `"opt:..."` on a non-mutated local variable in the else branch of an unshadowed `(null v)` / `(__xa_b_null v)` test.
func xaTypNullElseEnv(test any, env any, state any) any {
	if (pairp(test) &&
		symbolp(alHead(test)) &&
		pairp(alTail(test)) &&
		(alTail(alTail(test)) == nil) &&
		symbolp(nth(1, test))) {
		rhn := alStr(alHead(test))
		bn := xaBiName(rhn)
		unshad := alOr(
			xaBiAliasP(rhn),
			func() any {
				return ((xaSbHasP(rhn, env) == nil) && (xaSbHasP(rhn, nth(5, state)) == nil))
			},
		)
		if (alEqual(bn, "null") && alTruthy(unshad)) {
			vn := alStr(nth(1, test))
			mset := nth(4, state)
			cur := func() any { if alTruthy(xaSbHasP(vn, mset)) { return 0 }; return xaTypEnvGet(vn, env) }()
			if (stringp(cur) && (alLen(cur) >= 5) && alEqual(alSub(cur, 0, 4), "opt:")) {
				return xaAvlPut(vn, xaTypUnwrapOptStr(cur), env)
			} else {
				return env
			}
		} else {
			return env
		}
	} else {
		return env
	}
}

// Refines local variable types to `"pair"` inside truthy branches guarded by unshadowed `(pairp v)` (including `and` conjunctions).
func xaTypPairpEnvLoop(stk any, env any, state any) any {
	if (stk == nil) {
		return env
	} else {
		c := alHead(stk)
		rem := alTail(stk)
		if (pairp(c) && symbolp(alHead(c)) && alEqual(alStr(alHead(c)), "and")) {
			return xaTypPairpEnvLoop(xaRevPrepend(alTail(c), rem), env, state)
		} else if (pairp(c) &&
			symbolp(alHead(c)) &&
			alEqual(xaBiName(alStr(alHead(c))), "pairp") &&
			pairp(alTail(c)) &&
			(alTail(alTail(c)) == nil) &&
			symbolp(nth(1, c))) {
			rhn := alStr(alHead(c))
			unshad := alOr(
				xaBiAliasP(rhn),
				func() any {
					return ((xaSbHasP(rhn, env) == nil) && (xaSbHasP(rhn, nth(5, state)) == nil))
				},
			)
			vn := alStr(nth(1, c))
			mset := nth(4, state)
			cur := xaTypEnvGet(vn, env)
			return xaTypPairpEnvLoop(
				rem,
				func() any {
					if ((unshad == nil) ||
						alTruthy(xaSbHasP(vn, mset)) ||
						alEqual(cur, "pair") ||
						alEqual(cur, "list")) {
						return env
					} else {
						return xaAvlPut(vn, "pair", env)
					}
				}(),
				state,
			)
		} else {
			return xaTypPairpEnvLoop(rem, env, state)
		}
	}
}

// Verifies every builtin call argument's inferred gradual type matches `xa-typ-bi-argk` (allowing
// `"bool"` for `symbol-to-string` and rejecting known non-numeric / non-pair arguments).
func xaTypChkBiArgs(hn any, argc any, args any, idx any, env any, state any) any {
	if (args == nil) {
		return true
	} else {
		tk := xaTypBiArgk(hn, argc, args, idx, env, state)
		if (!(alEqual(tk, 0))) {
			ta := xaTypInferVal(alHead(args), env, state)
			ok := func() any { if (alEqual(hn, "symbol-to-string") && alEqual(argc, 1)) { return alOr(xaTypCompatP(ta, "sym"), func() any { return xaTypCompatP(ta, "bool") }) }; return xaTypCompatP(ta, tk) }()
			if alTruthy(ok) {
				return xaTypChkBiArgs(hn, argc, alTail(args), (idx + 1), env, state)
			} else {
				panic(alCat("Type error in ", alCat(alHead(state), alCat(": argument to ", alCat(hn, alCat(" expected ", alCat(xaTypName(tk), alCat(", got ", xaTypName(ta)))))))))
			}
		} else if alTruthy(xaStrIn(hn, "+", "-", "*", "/", "<", "<=", ">", ">=")) {
			ta := xaTypInferVal(alHead(args), env, state)
			if alTruthy(xaTypNonNumP(ta)) {
				panic(alCat("Type error in ", alCat(alHead(state), alCat(": argument to ", alCat(hn, alCat(" expected numeric, got ", xaTypName(ta)))))))
			} else {
				return xaTypChkBiArgs(hn, argc, alTail(args), (idx + 1), env, state)
			}
		} else if ((alEqual(hn, "car") || alEqual(hn, "cdr")) && alEqual(argc, 1) && (!numberp(alHead(args)))) {
			ta := xaTypInferVal(alHead(args), env, state)
			if alTruthy(xaTypNonPairP(ta)) {
				panic(alCat("Type error in ", alCat(alHead(state), alCat(": argument to ", alCat(hn, alCat(" expected pair/list, got ", xaTypName(ta)))))))
			} else {
				return xaTypChkBiArgs(hn, argc, alTail(args), (idx + 1), env, state)
			}
		} else {
			return xaTypChkBiArgs(hn, argc, alTail(args), (idx + 1), env, state)
		}
	}
}

// Verifies an expression's inferred gradual type is compatible with its expected return type `exp`
// (skipping `"__err__"` and deferring `opt:*` narrowing mismatches to `xa-gtyp-check-mod-lim`).
func xaTypChkRet(expr any, env any, exp any, state any) any {
	if alEqual(exp, 0) {
		return true
	} else {
		tr := xaTypEval(expr, env, nil, state)
		if alEqual(tr, "__err__") {
			return true
		} else if alTruthy(xaTypCompatP(tr, exp)) {
			return true
		} else if alTruthy(xaTypOptDeferP(tr, exp, nth(2, state))) {
			return true
		} else {
			panic(alCat("Type error in ", alCat(alHead(state), alCat(": return expected ", alCat(xaTypName(exp), alCat(", got ", xaTypName(tr)))))))
		}
	}
}

// Bidirectional call-site checker validating return compatibility, callee/builtin argument types, and
// recursively checking arguments.
func xaTypChkCall(hn any, args any, expr any, env any, exp any, rem any, state any) any {
	ok1 := func() any { if alEqual(exp, 0) { return true }; return xaTypChkRet(expr, env, exp, state) }()
	ok2 := func() any {
		if (xaSbHasP(hn, env) == nil) {
			fhit := xaSbGetVal(hn, nth(1, state))
			if (!(fhit == nil)) {
				ptypes := alHead(fhit)
				if (alEqual(xaListLen(args), xaListLen(ptypes)) &&
					(alAnd(
						xaRestAnyP(nth(2, state)),
						func() any {
							return xaSbGet(alCat(" ?rest:", hn), nth(2, state))
						},
					) == nil)) {
					return xaTypChkFnArgs(hn, args, ptypes, env, state)
				} else {
					return true
				}
			} else if (xaSbHasP(hn, nth(5, state)) == nil) {
				return xaTypChkBiArgs(xaBiName(hn), xaListLen(args), args, 0, env, state)
			} else {
				return true
			}
		} else {
			return true
		}
	}()
	if (alTruthy(ok1) && alTruthy(ok2)) {
		return xaTypChkLoop(xaTypChkPushAll0(args, env, rem), state)
	} else {
		return nil
	}
}

// Type-checks `__xa_setq` RHS compatibility against both the target variable's declared type and the
// enclosing expected type.
func xaTypChkSetq(args any, env any, exp any, rem any, state any) any {
	rhs := func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }()
	trhs := xaTypInferVal(rhs, env, state)
	tv := func() any { if (pairp(args) && symbolp(alHead(args))) { return xaTypEnvGet(alStr(alHead(args)), env) }; return 0 }()
	if ((!(alEqual(tv, 0))) && (!(alTruthy(xaTypCompatP(trhs, tv))))) {
		panic(alCat("Type error in ", alCat(alHead(state), alCat(": setq expected ", alCat(xaTypName(tv), alCat(", got ", xaTypName(trhs)))))))
	} else if ((!(alEqual(exp, 0))) && (!(alTruthy(xaTypCompatP(trhs, exp))))) {
		panic(alCat("Type error in ", alCat(alHead(state), alCat(": return expected ", alCat(xaTypName(exp), alCat(", got ", xaTypName(trhs)))))))
	} else {
		return xaTypChkLoop(
			func() any { if pairp(alTail(args)) { return alCons([]any{rhs, env, 0}, rem) }; return rem }(),
			state,
		)
	}
}

// Checks short-circuit operands with `f64p` and `(pairp v)` refinements from preceding tests.
func xaTypChkShortCircuit(args any, truth any, env any, stk any, state any) any {
	if (args == nil) {
		return stk
	} else {
		test := alHead(args)
		next := xaTypF64TestEnv(test, truth, env, state)
		s1 := alCons([]any{test, env, 0}, stk)
		if alTruthy(next) {
			nenv := func() any { if alTruthy(truth) { return xaTypPairpEnvLoop([]any{test}, alTail(next), state) }; return alTail(next) }()
			return xaTypChkShortCircuit(alTail(args), truth, nenv, s1, state)
		} else {
			return s1
		}
	}
}

// Explicit-stack bidirectional gradual typechecker enforcing declared parameter, builtin, `setq`, and return types.
func xaTypChkLoop(stk any, state any) any {
	if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		expr := alHead(item)
		env := nth(1, item)
		exp := nth(2, item)
		if (pairp(expr) == nil) {
			if (alEqual(exp, 0) || alTruthy(xaTypChkRet(expr, env, exp, state))) {
				return xaTypChkLoop(rem, state)
			} else {
				return nil
			}
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaTypChkLoop(xaTypChkPushAll0(expr, env, rem), state)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					if (alEqual(exp, 0) || alTruthy(xaTypChkRet(expr, env, exp, state))) {
						return xaTypChkLoop(rem, state)
					} else {
						return nil
					}
				case alSym("progn"), alSym("with-arena"):
					return xaTypChkLoop(xaTypChkPushSeq(args, env, exp, rem), state)
				case alSym("let"):
					res := xaTypChkLetBnds(alHead(args), env, env, state, rem)
					return xaTypChkLoop(xaTypChkPushSeq(alTail(args), alHead(res), exp, alTail(res)), state)
				case alSym("let*"):
					res := xaTypChkLetstarBnds(alHead(args), env, state, rem)
					return xaTypChkLoop(xaTypChkPushSeq(alTail(args), alHead(res), exp, alTail(res)), state)
				case alSym("mv-let"):
					s1 := alCons([]any{nth(1, args), env, 0}, rem)
					nenv := xaTypEnvShadow(alHead(args), env)
					return xaTypChkLoop(xaTypChkPushSeq(alTail(alTail(args)), nenv, exp, s1), state)
				case alSym("lambda"):
					if alTruthy(xaTypChkRet(expr, env, exp, state)) {
						lh := xaParseLambdaHdr(args)
						nenv := xaTypEnvShadow(nth(1, lh), env)
						return xaTypChkLoop(xaTypChkPushAll0(nth(4, lh), nenv, rem), state)
					} else {
						return nil
					}
				case alSym("if"):
					yes := func() any { if pairp(args) { return xaTypF64TestEnv(alHead(args), true, env, state) }; return alCons(true, env) }()
					no := func() any { if pairp(args) { return xaTypF64TestEnv(alHead(args), nil, env, state) }; return alCons(true, env) }()
					tenv := func() any {
						if (alTruthy(yes) && pairp(args)) {
							return xaTypPairpEnvLoop([]any{alHead(args)}, alTail(yes), state)
						} else if alTruthy(yes) {
							return alTail(yes)
						} else {
							return env
						}
					}()
					eenv := func() any {
						if (alTruthy(no) && pairp(args)) {
							return xaTypNullElseEnv(alHead(args), alTail(no), state)
						} else if alTruthy(no) {
							return alTail(no)
						} else {
							return env
						}
					}()
					s1 := func() any {
						if alTruthy(no) {
							return alCons([]any{
								func() any { if pairp(alTail(alTail(args))) { return nth(2, args) }; return nil }(),
								eenv,
								exp,
							}, rem)
						} else {
							return rem
						}
					}()
					s2 := func() any { if (alTruthy(yes) && pairp(alTail(args))) { return alCons([]any{nth(1, args), tenv, exp}, s1) }; return s1 }()
					s3 := func() any { if pairp(args) { return alCons([]any{alHead(args), env, 0}, s2) }; return s2 }()
					return xaTypChkLoop(s3, state)
				case alSym("and"), alSym("or"):
					if alTruthy(xaTypChkRet(expr, env, exp, state)) {
						return xaTypChkLoop(xaTypChkShortCircuit(args, alEq(hd, alSym("and")), env, rem, state), state)
					} else {
						return nil
					}
				case alSym("cond"):
					return xaTypChkLoop(xaTypChkCondCls(args, env, exp, rem, state, nil), state)
				case alSym("case"):
					s1 := func() any { if pairp(args) { return alCons([]any{alHead(args), env, 0}, rem) }; return rem }()
					s2 := func() any {
						if pairp(alTail(args)) {
							return xaTypChkCaseCls(alTail(args), nil, env, exp, s1)
						} else if alEqual(exp, 0) {
							return s1
						} else {
							return alCons([]any{nil, env, exp}, s1)
						}
					}()
					return xaTypChkLoop(s2, state)
				case alSym("error"):
					if ((xaSbHasP("error", env) == nil) && (xaSbHasP("error", nth(5, state)) == nil)) {
						return xaTypChkLoop(xaTypChkPushAll0(args, env, rem), state)
					} else {
						return xaTypChkCall("error", args, expr, env, exp, rem, state)
					}
				default:
					hn := alStr(hd)
					if ((alLen(hn) > 0) && (alAt(hn, 0) == 95)) {
						if alEqual(hn, "__xa_vec_lit") {
							if alTruthy(xaTypChkRet(expr, env, exp, state)) {
								return xaTypChkLoop(rem, state)
							} else {
								return nil
							}
						} else if alEqual(hn, "__xa_contract_fail") {
							return xaTypChkLoop(xaTypChkPushAll0(args, env, rem), state)
						} else if alEqual(hn, "__xa_uniq") {
							if (pairp(alTail(args)) && pairp(alTail(alTail(args))) && alTruthy(xaCcCopyTagP(nth(2, args)))) {
								return xaTypChkLoop(alCons([]any{nth(1, nth(2, args)), env, exp}, rem), state)
							} else if pairp(alTail(args)) {
								return xaTypChkLoop(alCons([]any{nth(1, args), env, exp}, rem), state)
							} else {
								return xaTypChkLoop(rem, state)
							}
						} else if alEqual(hn, "__xa_setq") {
							return xaTypChkSetq(args, env, exp, rem, state)
						} else {
							return xaTypChkCall(hn, args, expr, env, exp, rem, state)
						}
					} else {
						return xaTypChkCall(hn, args, expr, env, exp, rem, state)
					}
				}
			}
		}
	}
}

// Normalizes a gradual base type to the generic unifier's representation (`nil` for any,
// `"i64"`/`"f64"`/canonical string, or `("?" inner)` for `"opt:..."`).
func xaGtypNormBase(t0 any) any {
	if ((t0 == nil) || alEqual(t0, 0)) {
		return nil
	} else if alEqual(t0, 1) {
		return "i64"
	} else if stringp(t0) {
		if alEqual(t0, "any") {
			return nil
		} else if (alEqual(t0, "i64") || alEqual(t0, "fixnum")) {
			return "i64"
		} else if alEqual(t0, "int") {
			return "int"
		} else if (alEqual(t0, "num") || alEqual(t0, "number")) {
			return "num"
		} else if alEqual(t0, "float") {
			return "f64"
		} else if alEqual(t0, "boolean") {
			return "bool"
		} else if alEqual(t0, "string") {
			return "str"
		} else if alEqual(t0, "symbol") {
			return "sym"
		} else if alEqual(t0, "vector") {
			return "vec"
		} else if alEqual(t0, "pvec") {
			return "pvec"
		} else if alEqual(t0, "function") {
			return "fn"
		} else if alTruthy(xaTypIsVecnP(t0)) {
			vk := xaTypVecnKind(t0)
			return xaGtypMkVn(
				vk,
				func() any { if alEqual(vk, "vec") { return nil }; return xaVecnPackedElem(vk) }(),
				xaTypVecnLen(t0),
			)
		} else if alTruthy(xaTypIsTupP(t0)) {
			return "vec"
		} else if alTruthy(xaTypIsOptP(t0)) {
			in := xaTypOptInner(t0)
			return xaGtypMkOpt(func() any { if alEqual(in, 1) { return "i64" }; return in }())
		} else {
			return t0
		}
	} else if alTruthy(xaNormOrDescP(t0)) {
		return xaGtypMkOr(xaGtypNormList(alTail(t0), nil))
	} else if (pairp(t0) && alEq(alHead(t0), alSym("opt")) && alTruthy(xaNormOrDescP(alTail(t0)))) {
		return xaGtypMkOpt(xaGtypMkOr(xaGtypNormList(alTail(alTail(t0)), nil)))
	} else {
		return nil
	}
}

// Static type of an integer literal in the generic checker: a 61-bit fixnum is `i64`; a BigInt still inside
// the signed 64-bit range stays gradual, because raw `i64` struct fields, `i64-vec` slots and the 64-bit
// builtins legitimately take one (the `allowbig` codegen path); anything wider is the exact `int`.
func xaGtypIntLitType(x any) any {
	if alTruthy(xaFixnumFits(x)) {
		return "i64"
	} else if ((x >= -9223372036854775808) && (x <= 9223372036854775807)) {
		return nil
	} else {
		return "int"
	}
}

// Exact-integer and numeric widening lattice shared by unification, container element positions and branch
// joins: `i64 <: int <: num` and `f64 <: num` hold one way only, so narrowing (`int -> i64`, `num -> int`,
// `num -> f64`) stays statically rejected and only a predicate refinement recovers the narrower type.
func xaGtypNumWidenOkP(t1 any, t2 any) any {
	if alEqual(t2, "num") {
		return xaStrIn(t1, "i64", "int", "f64", "num")
	} else if alEqual(t2, "int") {
		return xaStrIn(t1, "i64", "int")
	} else {
		return nil
	}
}

// Tests whether a normalized base name is one of the four numeric scalars.
func xaGtypNumBaseP(s any) any {
	return xaStrIn(s, "i64", "int", "f64", "num")
}

// Least upper bound of two numeric scalar bases, or `nil` when the pair has no `int`/`num` member (keeping the
// legacy `i64` vs `f64` join, which widens to gradual `any` rather than collapsing to `num`).
func xaGtypNumJoinBase(s1 any, s2 any) any {
	if (alAnd(xaGtypNumBaseP(s1), func() any { return xaGtypNumBaseP(s2) }) == nil) {
		return nil
	} else if ((xaStrIn(s1, "int", "num") == nil) && (xaStrIn(s2, "int", "num") == nil)) {
		return nil
	} else if (alTruthy(xaStrIn(s1, "i64", "int")) && alTruthy(xaStrIn(s2, "i64", "int"))) {
		return "int"
	} else {
		return "num"
	}
}

// Constructs a normalized nullable generic type `("?" t0)` (or `("?" t0 'inf)` when `inf` is non-nil for
// inferred branch-join nullability), collapsing `any`, `bool`, `list`, `(list T)`, heterogeneous lists, `nil`, and nested `(? ...)`.
func xaGtypMkOptK(t0 any, inf any) any {
	if (t0 == nil) {
		return nil
	} else if alEqual(t0, "__err__") {
		return "nil"
	} else if (alEqual(t0, "bool") || alEqual(t0, "list") || alEqual(t0, "nil")) {
		return t0
	} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
		if (alTruthy(inf) && (!(xaNthSafe(2, t0) == nil))) {
			return t0
		} else {
			return []any{"?", nth(1, t0)}
		}
	} else if (pairp(t0) &&
		(alEqual(alHead(t0), "g") || alEqual(alHead(t0), "h")) &&
		alEqual(nth(1, t0), "list")) {
		return t0
	} else {
		if alTruthy(inf) {
			return []any{"?", t0, alSym("inf")}
		} else {
			return []any{"?", t0}
		}
	}
}

// Constructs an explicit normalized nullable generic type `("?" t0)`.
func xaGtypMkOpt(t0 any) any {
	return xaGtypMkOptK(t0, nil)
}

// Tail-recursive structural membership test deduplicating closed-union members.
func xaGtypOrMemberP(m any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), m) {
		return true
	} else {
		return xaGtypOrMemberP(m, alTail(xs))
	}
}

// Adds one member to a closed-union accumulator `(reversed-members . nullable-flag)`, flattening nested
// `("or" ...)`, extracting `"nil"` / `("?" T)` nullability, dropping bottom and duplicates; a gradual `any`
// member poisons the whole union, recorded as the `'any` accumulator.
func xaGtypOrAdd(m any, acc any) any {
	if alEq(acc, alSym("any")) {
		return acc
	} else if (m == nil) {
		return alSym("any")
	} else if alEqual(m, "__err__") {
		return acc
	} else if alEqual(m, "nil") {
		return alCons(alHead(acc), true)
	} else if (pairp(m) && alEqual(alHead(m), "?")) {
		return xaGtypOrAdd(nth(1, m), alCons(alHead(acc), true))
	} else if (pairp(m) && alEqual(alHead(m), "or")) {
		return xaGtypOrAddList(nth(1, m), acc)
	} else if alTruthy(xaGtypOrMemberP(m, alHead(acc))) {
		return acc
	} else {
		return alCons(alCons(m, alHead(acc)), alTail(acc))
	}
}

// Folds a member list into a closed-union accumulator.
func xaGtypOrAddList(ms any, acc any) any {
	if (ms == nil) {
		return acc
	} else {
		return xaGtypOrAddList(alTail(ms), xaGtypOrAdd(alHead(ms), acc))
	}
}

// Finalizes canonicalized union members into `T`, `("or" ms)`, or their nullable `("?" ...)` wrapper.
func xaGtypMkOrFin(rs any, optp any) any {
	if (rs == nil) {
		if alTruthy(optp) {
			return "nil"
		} else {
			return nil
		}
	} else if (alTail(rs) == nil) {
		if alTruthy(optp) {
			return xaGtypMkOpt(alHead(rs))
		} else {
			return alHead(rs)
		}
	} else {
		u := []any{"or", rs}
		if alTruthy(optp) {
			return xaGtypMkOpt(u)
		} else {
			return u
		}
	}
}

// Maximum member count of one canonical closed union; it bounds the member-by-member search the unifier
// runs for union subtyping.
func xaGtypOrLim() any {
	return 32
}

// Constructs the canonical closed-union type of `ms`: flattened, deduplicated, `any`-absorbing, with
// `"nil"` members hoisted into a surrounding `("?" ...)`.
func xaGtypMkOr(ms any) any {
	acc := xaGtypOrAddList(ms, alCons(nil, nil))
	if alEq(acc, alSym("any")) {
		return nil
	} else {
		rs := reverse(alHead(acc))
		if (xaListLen(rs) > xaGtypOrLim()) {
			panic("Type error: closed union exceeds the member type budget")
		} else {
			return xaGtypMkOrFin(rs, alTail(acc))
		}
	}
}

// Tests whether `nil` is a value of some member of a closed union (`"nil"`, `"bool"`, a `list` of any
// shape, or a nullable `(? T)` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
func xaGtypOrNilOkP(ms any) any {
	if (ms == nil) {
		return nil
	} else if (alEqual(alHead(ms), "nil") ||
		alEqual(alHead(ms), "bool") ||
		alEqual(alHead(ms), "list") ||
		(pairp(alHead(ms)) && alEqual(alHead(alHead(ms)), "?")) ||
		(pairp(alHead(ms)) &&
			(alEqual(alHead(alHead(ms)), "g") || alEqual(alHead(alHead(ms)), "h")) &&
			alEqual(nth(1, alHead(ms)), "list"))) {
		return true
	} else {
		return xaGtypOrNilOkP(alTail(ms))
	}
}

// Tests whether any member of a closed union is statically known not to be a vector-like value, so an
// un-narrowed union never reaches `vec-ref` / `vec-set`.
func xaGtypOrNonVecP(ms any) any {
	if (ms == nil) {
		return nil
	} else if alTruthy(func() any {
		k := xaGtypMemberKind(alHead(ms))
		return ((!(k == nil)) && (xaStrIn(k, "vec", "tuple", "struct") == nil))
	}()) {
		return true
	} else {
		return xaGtypOrNonVecP(alTail(ms))
	}
}

// Tests whether a dereferenced type term carries no length or index at all (`pid`, `future`, `strbuf`, a function
// value), so `len` / `vec-len` / `at` never silently report `i64` for a value that traps at runtime.
func xaGtypNoLenP(t0 any) any {
	return alOr(
		alEqual(t0, "pid"),
		func() any {
			return alOr(
				alEqual(t0, "future"),
				func() any {
					return alOr(
						alEqual(t0, "strbuf"),
						func() any {
							return alOr(
								(pairp(t0) && alEqual(alHead(t0), "fn")),
								func() any {
									return alAnd(
										pairp(t0),
										func() any {
											return alAnd(
												(alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")),
												func() any {
													return xaStrIn(nth(1, t0), "pid", "future")
												},
											)
										},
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

// Tests whether any member of a closed union carries no length or index, so an un-narrowed union never
// reaches `len` / `at`.
func xaGtypOrNonLenP(ms any) any {
	if (ms == nil) {
		return nil
	} else if alTruthy(func() any {
		k := xaGtypMemberKind(alHead(ms))
		return ((!(k == nil)) &&
			(xaStrIn(
				k,
				"str",
				"vec",
				"tuple",
				"struct",
				"map",
				"pvec",
				"list",
				"pair",
				"slice",
				"i64-vec",
				"f64-vec",
				"f32-vec",
				"i32-vec",
				"u8-vec",
				"nil",
			) == nil))
	}()) {
		return true
	} else {
		return xaGtypOrNonLenP(alTail(ms))
	}
}

// Tests whether any member of a closed union is a value the runtime `at` never indexes: besides the members
// `xa-gtyp-or-non-len-p` rejects, a map (`at` traps; use `get`) or a persistent vector (use `pvec-ref`).
func xaGtypOrNonIdxP(ms any) any {
	if (ms == nil) {
		return nil
	} else if alTruthy(func() any {
		k := xaGtypMemberKind(alHead(ms))
		return ((!(k == nil)) &&
			(xaStrIn(
				k,
				"str",
				"vec",
				"tuple",
				"struct",
				"list",
				"pair",
				"slice",
				"i64-vec",
				"f64-vec",
				"f32-vec",
				"i32-vec",
				"u8-vec",
				"nil",
			) == nil))
	}()) {
		return true
	} else {
		return xaGtypOrNonIdxP(alTail(ms))
	}
}

// Recognizes the canonical closed-union generic type term `("or" (m1 m2 ...))`.
func xaGtypOrP(tp any) any {
	return (pairp(tp) && alEqual(alHead(tp), "or") && pairp(nth(1, tp)))
}

// Constructs a 3-elem `("fn" ps r)` when effect is unconstrained (`nil`) or a 4-elem `("fn" ps r eff)` otherwise.
func xaGtypMkFn(fps any, fret any, eff any) any {
	if (eff == nil) {
		return []any{"fn", fps, fret}
	} else {
		return []any{"fn", fps, fret, eff}
	}
}

// Returns the optional 4th effect slot `("eff" mask evars)` of a function type term, or `nil` if unconstrained.
func xaGtypFnEff(ft any) any {
	if (pairp(ft) && alEqual(alHead(ft), "fn")) {
		return xaNthSafe(3, ft)
	} else {
		return nil
	}
}

// Formats a parsed effect `("eff" mask evars)` into readable surface syntax (`()`, `!io`, `!e`, `(!io !e)`).
func xaGtypFmtEffItems(cs any, evs any, acc any) any {
	if (!(cs == nil)) {
		return xaGtypFmtEffItems(alTail(cs), evs, alCons(alCat("!", alHead(cs)), acc))
	} else if (!(evs == nil)) {
		ev := alHead(evs)
		return xaGtypFmtEffItems(
			nil,
			alTail(evs),
			alCons(func() any { if stringp(ev) { return alCat("!", ev) }; return "!e?" }(), acc),
		)
	} else {
		return reverse(acc)
	}
}

// Joins a non-empty list of formatted effect tokens with spaces inside parentheses.
func xaGtypFmtEffJoin(xs any, acc any) any {
	if (xs == nil) {
		return alCat(acc, ")")
	} else {
		sep := func() any { if alEqual(alLen(acc), 1) { return "" }; return " " }()
		return xaGtypFmtEffJoin(alTail(xs), alCat(acc, alCat(sep, alHead(xs))))
	}
}

// Pretty-prints an effect term `("eff" mask evars)` for type and capability diagnostics (formatting `nil` as `"dynamic"`).
func xaGtypFmtEff(eff any) any {
	if (eff == nil) {
		return "dynamic"
	} else {
		mask := nth(1, eff)
		evs := nth(2, eff)
		cs := func() any { if alEqual(mask, 0) { return nil }; return xaMaskToCaps(mask) }()
		items := xaGtypFmtEffItems(cs, evs, nil)
		if (items == nil) {
			return "()"
		} else if (alTail(items) == nil) {
			return alHead(items)
		} else {
			return xaGtypFmtEffJoin(items, "(")
		}
	}
}

// Generic-unifier term of an effect used as a type argument: a concrete capability (or `!pure`) becomes a
// closed `("eff" mask ())`, and an effect variable resolves through `tmap` so an instantiated
// effect-parameterized type substitutes the effect its use site supplied, else it stays rigid.
func xaGtypEffTerm(x any, tmap any) any {
	if alTruthy(xaEffListTargP(x)) {
		eff := xaParseFnTypeEff(x, nil, nil)
		_chk := xaGtypChkEffVarNames(nth(2, eff))
		return xaGtypSubstEff(eff, tmap)
	} else {
		nm := xaEffTokenName(x)
		if alEq(nm, alSym("cap")) {
			return xaParseFnTypeEff(x, nil, nil)
		} else {
			hit := xaAvlGet(alCat("!", nm), tmap)
			if ((!(hit == nil)) && pairp(alTail(hit)) && alEqual(alHead(alTail(hit)), "eff")) {
				return alTail(hit)
			} else {
				return []any{"eff", 0, []any{nm}}
			}
		}
	}
}

// Tests whether an effect variable token (string or `("euv" id)`) already appears in `xs`.
func xaGtypEffVarMemP(v any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(v, alHead(xs)) {
		return true
	} else {
		return xaGtypEffVarMemP(v, alTail(xs))
	}
}

// Prepends each effect variable of `xs` not already present in `acc`, keeping substituted effect sets duplicate-free.
func xaGtypEffAddUniq(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if alTruthy(xaGtypEffVarMemP(alHead(xs), acc)) {
		return xaGtypEffAddUniq(alTail(xs), acc)
	} else {
		return xaGtypEffAddUniq(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Substitutes effect parameters bound in `tmap` into a parsed `("eff" mask evars)` term, so a field such as
// `(fn (A) R !e)` of `(Router !io)` is read back with `!io` instead of the formal `!e`.
func xaGtypSubstEff(eff any, tmap any) any {
	if ((eff == nil) || (tmap == nil) || (nth(2, eff) == nil)) {
		return eff
	} else {
		return xaGtypSubstEffLoop(nth(2, eff), tmap, nth(1, eff), nil)
	}
}

// Tail-recursive worker of `xa-gtyp-subst-eff` folding each formal effect variable into the substituted
// capability mask and deduplicated residual effect-variable list.
func xaGtypSubstEffLoop(evs any, tmap any, mask any, acc any) any {
	if (evs == nil) {
		return []any{"eff", mask, reverse(acc)}
	} else {
		ev := alHead(evs)
		hit := func() any { if stringp(ev) { return xaAvlGet(alCat("!", ev), tmap) }; return nil }()
		if ((!(hit == nil)) && pairp(alTail(hit)) && alEqual(alHead(alTail(hit)), "eff")) {
			return xaGtypSubstEffLoop(
				alTail(evs),
				tmap,
				(mask | nth(1, alTail(hit))),
				xaGtypEffAddUniq(nth(2, alTail(hit)), acc),
			)
		} else {
			return xaGtypSubstEffLoop(
				alTail(evs),
				tmap,
				mask,
				func() any { if alTruthy(xaGtypEffVarMemP(ev, acc)) { return acc }; return alCons(ev, acc) }(),
			)
		}
	}
}

// Rejects `!unique` and any other reserved word used as an effect VARIABLE. `!unique` reads as a
// uniqueness annotation everywhere else in the surface syntax, so binding it as an effect parameter
// would make `(Bad !unique)` mean two different things in two different passes.
func xaGtypChkEffVarName(nm any) any {
	if alEqual(nm, "unique") {
		panic("Type error: !unique is not a valid effect variable")
	} else {
		return true
	}
}

// Validates every effect variable name in an effect-list type argument against `xa-gtyp-chk-eff-var-name`.
func xaGtypChkEffVarNames(evs any) any {
	if (evs == nil) {
		return true
	} else {
		_c := xaGtypChkEffVarName(alHead(evs))
		return xaGtypChkEffVarNames(alTail(evs))
	}
}

// Raises the kind mismatch between a declared type parameter and the argument written at a use site:
// an effect parameter (`!e`) demands an effect argument (`!io`, `!pure`, `!e2`) and a type parameter
// demands a type, because the two live in different kinds and are substituted by different machinery.
func xaGtypKindErr(hs any, param any, arg any, wantEff any) any {
	panic(alCat("Type error: Type ", alCat(hs, alCat(func() any { if alTruthy(wantEff) { return " expects an effect argument for " }; return " expects a type argument for " }(), alCat(param, alCat(", got ", alStr(arg)))))))
}

// Checks every written type argument of a parameterized nominal type against its declared parameter's
// kind. `params` keeps declaration order with effect parameters marked by their `!` prefix; a `nil`
// `params` (a builtin container, or a type whose header is not recorded) admits no effect argument at all.
func xaGtypChkTargKinds(hs any, params any, args any) any {
	if (args == nil) {
		return true
	} else {
		p := func() any { if pairp(params) { return alHead(params) }; return nil }()
		pstr := func() any { if stringp(p) { return p }; return "" }()
		wantEff := ((alLen(pstr) > 0) && alEqual(alAt(pstr, 0), 33))
		got := func() any { if alTruthy(xaEffListTargP(alHead(args))) { return alSym("cap") }; return xaEffTokenName(alHead(args)) }()
		if (alTruthy(wantEff) && (got == nil)) {
			return xaGtypKindErr(hs, pstr, alHead(args), true)
		} else if ((wantEff == nil) && (!(got == nil))) {
			return xaGtypKindErr(
				hs,
				func() any { if alEqual(pstr, "") { return "this position" }; return pstr }(),
				alHead(args),
				nil,
			)
		} else {
			return xaGtypChkTargKinds(
				hs,
				func() any { if pairp(params) { return alTail(params) }; return nil }(),
				alTail(args),
			)
		}
	}
}

// Primitive or declared type a bare type symbol names in the generic pass. A `num` or `number` the program
// declares a struct, ADT or alias for resolves to that declaration; every other name keeps `xa-norm-sym-type`.
func xaGtypSymType(low any, st0 any) any {
	if (alTruthy(xaNumPrimNameP(low)) && alTruthy(xaTdeclAnyP(low, st0))) {
		return alCat("struct:", low)
	} else {
		return xaNormSymType(low)
	}
}

// Explicit-stack evaluator instantiating a raw surface type expression into a generic-unifier term (`"tp"`,
// `"uv"`, `"g"`, `"?"`, `"values"`, `"fn"`, or base string).
func xaGtypRawEval(rawt any, tmap any, st0 any, kstk any) any {
	if ((rawt == nil) || alEqual(rawt, 0)) {
		return xaGtypRawCont(nil, tmap, st0, kstk)
	} else if alEqual(rawt, 1) {
		return xaGtypRawCont("i64", tmap, st0, kstk)
	} else if (!(xaEffTokenName(rawt) == nil)) {
		_evn := xaGtypChkEffVarName(xaEffTokenName(rawt))
		return xaGtypRawCont(xaGtypEffTerm(rawt, tmap), tmap, st0, kstk)
	} else if alTruthy(xaEffListTargP(rawt)) {
		return xaGtypRawCont(xaGtypEffTerm(rawt, tmap), tmap, st0, kstk)
	} else if (!(xaVecnParse(rawt) == nil)) {
		pr := xaVecnParse(rawt)
		vn := xaVecnCheckLen(pr, rawt)
		vk := nth(0, pr)
		if alEqual(vk, "vec") {
			return xaGtypRawEval(nth(1, pr), tmap, st0, alCons([]any{10, vk, vn}, kstk))
		} else {
			return xaGtypRawCont(xaGtypMkVn(vk, xaVecnPackedElem(vk), vn), tmap, st0, kstk)
		}
	} else if alTruthy(xaTypeIsUniqueP(rawt)) {
		ubase := xaTypeUniqueBase(rawt)
		if (pairp(rawt) && pairp(alTail(rawt))) {
			args := alTail(rawt)
			return xaGtypRawEval(alHead(args), tmap, st0, alCons([]any{0, ubase, nil, alTail(args)}, kstk))
		} else {
			return xaGtypRawCont(xaGtypNormBase(ubase), tmap, st0, kstk)
		}
	} else if stringp(rawt) {
		return xaGtypRawCont(xaGtypNormBase(rawt), tmap, st0, kstk)
	} else if symbolp(rawt) {
		low := stringDowncase(alStr(rawt))
		thit := xaAvlGet(low, tmap)
		if (!(thit == nil)) {
			return xaGtypRawCont(alTail(thit), tmap, st0, kstk)
		} else {
			alltp := xaSbGetVal(" ?all_tparams", st0)
			if alTruthy(xaSbHasP(low, alltp)) {
				return xaGtypRawCont([]any{"tp", low}, tmap, st0, kstk)
			} else {
				return xaGtypRawCont(xaGtypNormBase(xaGtypSymType(low, st0)), tmap, st0, kstk)
			}
		}
	} else if (pairp(rawt) && symbolp(alHead(rawt))) {
		hs := stringDowncase(alStr(alHead(rawt)))
		tm := xaSbGetVal(alCat(" ?typmeta:", hs), st0)
		if ((!(tm == nil)) && (nth(0, tm) > 0)) {
			args := alTail(rawt)
			if (args == nil) {
				return xaGtypRawCont(alCat("struct:", hs), tmap, st0, kstk)
			} else {
				_kc := xaGtypChkTargKinds(hs, nth(1, tm), args)
				return xaGtypRawEval(alHead(args), tmap, st0, alCons([]any{0, hs, nil, alTail(args)}, kstk))
			}
		} else if (alEqual(hs, "vec") ||
			alEqual(hs, "list") ||
			alEqual(hs, "pvec") ||
			alEqual(hs, "map") ||
			alEqual(hs, "pair") ||
			alEqual(hs, "tuple") ||
			alEqual(hs, "pid") ||
			alEqual(hs, "future")) {
			args := alTail(rawt)
			if (args == nil) {
				return xaGtypRawCont(hs, tmap, st0, kstk)
			} else {
				_kc := xaGtypChkTargKinds(hs, nil, args)
				return xaGtypRawEval(alHead(args), tmap, st0, alCons([]any{0, hs, nil, alTail(args)}, kstk))
			}
		} else if alEqual(hs, "or") {
			args := xaOrNilMembersAsType(alTail(rawt), nil)
			if (args == nil) {
				return xaGtypRawCont(nil, tmap, st0, kstk)
			} else if (alTail(args) == nil) {
				return xaGtypRawEval(alHead(args), tmap, st0, kstk)
			} else {
				return xaGtypRawEval(alHead(args), tmap, st0, alCons([]any{5, nil, alTail(args)}, kstk))
			}
		} else if alEqual(hs, "?") {
			if pairp(alTail(rawt)) {
				return xaGtypRawEval(nth(1, rawt), tmap, st0, alCons([]any{4}, kstk))
			} else {
				return xaGtypRawCont(nil, tmap, st0, kstk)
			}
		} else if alEqual(hs, "fn") {
			args := alTail(rawt)
			alen := xaListLen(args)
			if ((alEqual(alen, 2) || alEqual(alen, 3)) && alTruthy(xaProperListP(alHead(args)))) {
				fps := alHead(args)
				fret := nth(1, args)
				feff := func() any { if alEqual(alen, 3) { return xaGtypSubstEff(xaParseFnTypeEff(nth(2, args), nil, nil), tmap) }; return nil }()
				if (fps == nil) {
					return xaGtypRawEval(fret, tmap, st0, alCons([]any{2, nil, feff}, kstk))
				} else {
					return xaGtypRawEval(alHead(fps), tmap, st0, alCons([]any{1, nil, alTail(fps), fret, feff}, kstk))
				}
			} else {
				return xaGtypRawCont("fn", tmap, st0, kstk)
			}
		} else if alEqual(hs, "values") {
			args := alTail(rawt)
			if (args == nil) {
				return xaGtypRawCont(nil, tmap, st0, kstk)
			} else if (alTail(args) == nil) {
				return xaGtypRawEval(alHead(args), tmap, st0, kstk)
			} else {
				return xaGtypRawEval(alHead(args), tmap, st0, alCons([]any{3, nil, alTail(args)}, kstk))
			}
		} else if (alEqual(hs, "struct") && pairp(alTail(rawt)) && symbolp(nth(1, rawt))) {
			return xaGtypRawCont(alCat("struct:", stringDowncase(alStr(nth(1, rawt)))), tmap, st0, kstk)
		} else {
			args := alTail(rawt)
			if (args == nil) {
				return xaGtypRawCont(alCat("struct:", hs), tmap, st0, kstk)
			} else {
				return xaGtypRawEval(alHead(args), tmap, st0, alCons([]any{0, hs, nil, alTail(args)}, kstk))
			}
		}
	} else {
		return xaGtypRawCont(nil, tmap, st0, kstk)
	}
}

// Continuation step of `xa-gtyp-raw-eval` assembling `("g" ...)`, `("fn" ...)`, `("values" ...)`, and `("?" ...)` terms.
func xaGtypRawCont(val any, tmap any, st0 any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(2, fr))
			todo := nth(3, fr)
			if (todo == nil) {
				return xaGtypRawCont([]any{"g", nth(1, fr), reverse(ndone)}, tmap, st0, rem)
			} else {
				return xaGtypRawEval(alHead(todo), tmap, st0, alCons([]any{0, nth(1, fr), ndone, alTail(todo)}, rem))
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypRawEval(nth(3, fr), tmap, st0, alCons([]any{2, reverse(ndone), nth(4, fr)}, rem))
			} else {
				return xaGtypRawEval(
					alHead(todo),
					tmap,
					st0,
					alCons([]any{1, ndone, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
				)
			}
		} else if alEqual(kind, 2) {
			return xaGtypRawCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), tmap, st0, rem)
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypRawCont([]any{"values", reverse(ndone), true}, tmap, st0, rem)
			} else {
				return xaGtypRawEval(alHead(todo), tmap, st0, alCons([]any{3, ndone, alTail(todo)}, rem))
			}
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypRawCont(xaGtypMkOr(reverse(ndone)), tmap, st0, rem)
			} else {
				return xaGtypRawEval(alHead(todo), tmap, st0, alCons([]any{5, ndone, alTail(todo)}, rem))
			}
		} else if alEqual(kind, 10) {
			return xaGtypRawCont(xaGtypMkVn(nth(1, fr), val, nth(2, fr)), tmap, st0, rem)
		} else {
			return xaGtypRawCont(xaGtypMkOpt(val), tmap, st0, rem)
		}
	}
}

// Builds a rigid skolem substitution map (`tp -> ("tp" tp)`) for checking a generic function's own body.
func xaGtypSkolemTmap(tps any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		return xaGtypSkolemTmap(alTail(tps), xaAvlPut(alHead(tps), []any{"tp", alHead(tps)}, acc))
	}
}

// Instantiates a list of raw surface type expressions under a type-parameter substitution map `tmap`.
func xaGtypRawList(xs any, tmap any, st0 any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaGtypRawList(alTail(xs), tmap, st0, alCons(xaGtypRawEval(alHead(xs), tmap, st0, nil), acc))
	}
}

// Zips formal generic type-parameter names with concrete type arguments into an AVL substitution map.
func xaGtypBindTmap(tps any, targs any, tmap any) any {
	if ((tps == nil) || (targs == nil)) {
		return tmap
	} else {
		return xaGtypBindTmap(alTail(tps), alTail(targs), xaAvlPut(alHead(tps), alHead(targs), tmap))
	}
}

// Allocates fresh unification variables `("uv" id)` for every generic type parameter referenced in a signature.
func xaGtypFreshTmapLoop(stk any, alltp any, tmap any, gid any) any {
	if ((alltp == nil) || (stk == nil)) {
		return alCons(tmap, gid)
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			low := stringDowncase(alStr(x))
			if ((!(xaSbHasP(low, alltp) == nil)) && (xaSbHasP(low, tmap) == nil)) {
				return xaGtypFreshTmapLoop(rem, alltp, xaAvlPut(low, []any{"uv", gid}, tmap), (gid + 1))
			} else {
				return xaGtypFreshTmapLoop(rem, alltp, tmap, gid)
			}
		} else if pairp(x) {
			return xaGtypFreshTmapLoop(alCons(alHead(x), alCons(alTail(x), rem)), alltp, tmap, gid)
		} else {
			return xaGtypFreshTmapLoop(rem, alltp, tmap, gid)
		}
	}
}

// Marks type parameters absent from a variant's fields as bottom, so joins can use the other variant's payload type.
func xaGtypVariantBottom(params any, used any, tmap any) any {
	if (params == nil) {
		return tmap
	} else {
		return xaGtypVariantBottom(
			alTail(params),
			used,
			func() any { if alTruthy(xaSbHasP(alHead(params), used)) { return tmap }; return xaAvlPut(alHead(params), "__err__", tmap) }(),
		)
	}
}

// Refines a variant's return type without constraining any type parameter that its fields actually use.
func xaGtypVariantTmap(params any, fields any, tmap any) any {
	return xaGtypVariantBottom(
		params,
		alHead(xaGtypFreshTmapLoop([]any{fields}, xaStrListToAvl(params, nil), nil, 0)),
		tmap,
	)
}

// Allocates fresh unification variables for an explicit list of generic type-parameter names.
func xaGtypFreshFromList(tps any, tmap any, gid any) any {
	if (tps == nil) {
		return alCons(tmap, gid)
	} else {
		tp := alHead(tps)
		if (xaSbHasP(tp, tmap) == nil) {
			return xaGtypFreshFromList(alTail(tps), xaAvlPut(tp, []any{"uv", gid}, tmap), (gid + 1))
		} else {
			return xaGtypFreshFromList(alTail(tps), tmap, gid)
		}
	}
}

// Extracts the ordered list of allocated unification variables corresponding to a type's formal `tps`.
func xaGtypUvsFromTmap(tps any, tmap any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		hit := xaAvlGet(alHead(tps), tmap)
		return xaGtypUvsFromTmap(
			alTail(tps),
			tmap,
			alCons(func() any { if (hit == nil) { return nil }; return alTail(hit) }(), acc),
		)
	}
}

// Substitution key of unification variable id `id`: the fixnum itself (hashed and compared without building a
// string), else its printed form as before.
func xaGtypUvKey(id any) any {
	if (numberp(id) && (!f64p(id))) {
		return id
	} else {
		return alStr(id)
	}
}

// Follows unification-variable chains without a presence pair; a stored nil still means `any`.
func xaGtypDeref(tp any, subst any) any {
	if (alTruthy(subst) && pairp(tp) && alEqual(alHead(tp), "uv")) {
		key := xaGtypUvKey(nth(1, tp))
		val := alGet(subst, key)
		if alTruthy(val) {
			return xaGtypDeref(val, subst)
		} else if alHas(subst, key) {
			return nil
		} else {
			return tp
		}
	} else {
		return tp
	}
}

// Size budget (term nodes) for one resolved/unified generic type: resolution copies shared sub-terms per occurrence,
// so `(cons v v)` chains and nested generic calls (`(dup (dup ...))`) would otherwise grow exponentially.
func xaGtypSizeLim() any {
	return 4096
}

// Rejects a generic type operation whose node count `n` passed the budget with a clean compile-time error.
func xaGtypSizeChk(n any, lim any) any {
	if (n > lim) {
		panic("Type error: inferred type exceeds the type size budget")
	} else {
		return true
	}
}

// Module-wide generic inference work budget: 200000 charged type nodes in Tier-1 sandbox compiles (a typed program
// plus the stdlib uses about 20000-60000), else unbounded (nil).
func xaGtypWorkLim(mod any) any {
	if alTruthy(xaCmodSandboxP(mod)) {
		return 200000
	} else {
		return nil
	}
}

// Counts the nodes of generic type terms (dereferencing bound unification variables), stopping once past `lim`.
func xaGtypSizeN(stk any, subst any, n any, lim any) any {
	if ((stk == nil) || (n > lim)) {
		return n
	} else {
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m"))) {
			s1 := xaRevPrepend(nth(2, t0), rem)
			lits := xaNthSafe(3, t0)
			s2 := func() any { if pairp(lits) { return xaRevPrepend(lits, s1) }; return s1 }()
			return xaGtypSizeN(s2, subst, (n + 1), lim)
		} else if (pairp(t0) && alEqual(alHead(t0), "h")) {
			lits := xaNthSafe(2, t0)
			return xaGtypSizeN(
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				subst,
				(n + 1),
				lim,
			)
		} else if (pairp(t0) && alEqual(alHead(t0), "values")) {
			return xaGtypSizeN(xaRevPrepend(nth(1, t0), rem), subst, (n + 1), lim)
		} else if alTruthy(xaGtypOrP(t0)) {
			return xaGtypSizeN(xaRevPrepend(nth(1, t0), rem), subst, (n + 1), lim)
		} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
			return xaGtypSizeN(alCons(nth(1, t0), rem), subst, (n + 1), lim)
		} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
			return xaGtypSizeN(alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)), subst, (n + 1), lim)
		} else if (pairp(t0) && alEqual(alHead(t0), "u")) {
			return xaGtypSizeN(alCons(nth(1, t0), alCons(nth(2, t0), rem)), subst, (n + 1), lim)
		} else if alTruthy(xaGtypVnP(t0)) {
			return xaGtypSizeN(alCons(nth(2, t0), rem), subst, (n + 1), lim)
		} else if (pairp(t0) && alEqual(alHead(t0), "poly")) {
			return xaGtypSizeN(alCons(nth(2, t0), rem), subst, (n + 1), lim)
		} else {
			return xaGtypSizeN(rem, subst, (n + 1), lim)
		}
	}
}

// Checker state slots: fn, funs, ft2, st0, mset, grtbl, isinf, skolem map, wlim, raw-signature index,
// `" ?strict_tc"`, precomputed monomorphic signature index, pre-normalized `ft2` index, `" ?has-user-std"`, and `" ?has-struct-data"`.
func xaGtypMakeState(fn any, funs any, ft2 any, st0 any, mset any, grtbl any, isinf any, sktmap any, wlim any) any {
	return []any{
		fn,
		funs,
		ft2,
		st0,
		mset,
		grtbl,
		isinf,
		sktmap,
		wlim,
		xaSbGetVal(" ?gfn-index", st0),
		((!(st0 == nil)) && (!(xaSbGetVal(" ?strict_tc", st0) == nil))),
		xaSbGetVal(" ?gfn-mono", st0),
		xaSbGetVal(" ?ft2-norm", st0),
		((!(st0 == nil)) && (!(xaSbGetVal(" ?has-user-std", st0) == nil))),
		((!(st0 == nil)) && (!(xaSbGetVal(" ?has-struct-data", st0) == nil))),
	}
}

// Charges a sub-expression's type size (capped by `xa-gtyp-size-lim`) to the work clock kept in the fresh-id counter
// of `dyn` (ids only stay monotone) whenever `state` carries a budget, failing once the clock passes it.
func xaGtypCharge(val any, wlim any, dyn any) any {
	w := (alTail(dyn) + xaGtypSizeN([]any{val}, alHead(dyn), 0, xaGtypSizeLim()))
	if (w > wlim) {
		panic("Type error: type inference exceeds the sandbox work budget")
	} else {
		return alCons(alHead(dyn), w)
	}
}

// Explicit-stack deep substitution replacing all bound unification variables inside `"g"`, `"m"`, `"h"`,
// `"values"`, `"?"`, `"fn"`, and `"u"` types; every visited node counts toward `xa-gtyp-size-lim`.
func xaGtypResolveEval(tp any, subst any, kstk any) any {
	if ((kstk == nil) && (!pairp(tp))) {
		return tp
	} else {
		return xaGtypResolveEv(tp, subst, kstk, 0)
	}
}

// Worker of `xa-gtyp-resolve-eval` threading the visited-node count `n`.
func xaGtypResolveEv(tp any, subst any, kstk any, n any) any {
	d := xaGtypDeref(tp, subst)
	_c := xaGtypSizeChk(n, xaGtypSizeLim())
	if (pairp(d) && (alEqual(alHead(d), "g") || alEqual(alHead(d), "m")) && pairp(nth(2, d))) {
		args := nth(2, d)
		lits := xaNthSafe(3, d)
		return xaGtypResolveEv(
			alHead(args),
			subst,
			alCons([]any{0, alHead(d), nth(1, d), nil, alTail(args), lits}, kstk),
			(n + 1),
		)
	} else if (pairp(d) && alEqual(alHead(d), "h") && pairp(xaNthSafe(2, d))) {
		lits := nth(2, d)
		return xaGtypResolveEv(
			alHead(lits),
			subst,
			alCons([]any{8, nth(1, d), nil, alTail(lits)}, kstk),
			(n + 1),
		)
	} else if (pairp(d) && alEqual(alHead(d), "values") && pairp(nth(1, d))) {
		ts := nth(1, d)
		expl := xaNthSafe(2, d)
		return xaGtypResolveEv(alHead(ts), subst, alCons([]any{5, nil, alTail(ts), expl}, kstk), (n + 1))
	} else if alTruthy(xaGtypOrP(d)) {
		ms := nth(1, d)
		return xaGtypResolveEv(alHead(ms), subst, alCons([]any{9, nil, alTail(ms)}, kstk), (n + 1))
	} else if (pairp(d) && alEqual(alHead(d), "?")) {
		return xaGtypResolveEv(nth(1, d), subst, alCons([]any{6, xaNthSafe(2, d)}, kstk), (n + 1))
	} else if (pairp(d) && alEqual(alHead(d), "fn")) {
		fps := nth(1, d)
		fret := nth(2, d)
		feff := xaGtypFnEff(d)
		if (fps == nil) {
			return xaGtypResolveEv(fret, subst, alCons([]any{2, nil, feff}, kstk), (n + 1))
		} else {
			return xaGtypResolveEv(
				alHead(fps),
				subst,
				alCons([]any{1, nil, alTail(fps), fret, feff}, kstk),
				(n + 1),
			)
		}
	} else if (pairp(d) && alEqual(alHead(d), "u")) {
		return xaGtypResolveEv(nth(1, d), subst, alCons([]any{3, nth(2, d)}, kstk), (n + 1))
	} else if alTruthy(xaGtypVnP(d)) {
		return xaGtypResolveEv(
			nth(2, d),
			subst,
			alCons([]any{10, nth(1, d), nth(3, d), xaNthSafe(4, d)}, kstk),
			(n + 1),
		)
	} else {
		return xaGtypResolveCont(d, subst, kstk, (n + 1))
	}
}

// Continuation step of `xa-gtyp-resolve-eval` rebuilding resolved `"g"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms.
func xaGtypResolveCont(val any, subst any, kstk any, n any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(3, fr))
			todo := nth(4, fr)
			lits := nth(5, fr)
			if (todo == nil) {
				rargs := reverse(ndone)
				if pairp(lits) {
					return xaGtypResolveEv(
						alHead(lits),
						subst,
						alCons([]any{7, nth(1, fr), nth(2, fr), rargs, nil, alTail(lits)}, rem),
						n,
					)
				} else if (!(lits == nil)) {
					return xaGtypResolveCont([]any{nth(1, fr), nth(2, fr), rargs, lits}, subst, rem, n)
				} else {
					return xaGtypResolveCont([]any{nth(1, fr), nth(2, fr), rargs}, subst, rem, n)
				}
			} else {
				return xaGtypResolveEv(
					alHead(todo),
					subst,
					alCons([]any{0, nth(1, fr), nth(2, fr), ndone, alTail(todo), lits}, rem),
					n,
				)
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypResolveEv(nth(3, fr), subst, alCons([]any{2, reverse(ndone), nth(4, fr)}, rem), n)
			} else {
				return xaGtypResolveEv(
					alHead(todo),
					subst,
					alCons([]any{1, ndone, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
					n,
				)
			}
		} else if alEqual(kind, 2) {
			return xaGtypResolveCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), subst, rem, n)
		} else if alEqual(kind, 3) {
			return xaGtypResolveEv(nth(1, fr), subst, alCons([]any{4, val}, rem), n)
		} else if alEqual(kind, 4) {
			return xaGtypResolveCont([]any{"u", nth(1, fr), val}, subst, rem, n)
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			expl := nth(3, fr)
			if (todo == nil) {
				return xaGtypResolveCont(
					func() any { if alTruthy(expl) { return []any{"values", reverse(ndone), true} }; return []any{"values", reverse(ndone)} }(),
					subst,
					rem,
					n,
				)
			} else {
				return xaGtypResolveEv(alHead(todo), subst, alCons([]any{5, ndone, alTail(todo), expl}, rem), n)
			}
		} else if alEqual(kind, 6) {
			return xaGtypResolveCont(xaGtypMkOptK(val, nth(1, fr)), subst, rem, n)
		} else if alEqual(kind, 7) {
			ndone := alCons(val, nth(4, fr))
			todo := nth(5, fr)
			if (todo == nil) {
				return xaGtypResolveCont([]any{nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)}, subst, rem, n)
			} else {
				return xaGtypResolveEv(
					alHead(todo),
					subst,
					alCons([]any{7, nth(1, fr), nth(2, fr), nth(3, fr), ndone, alTail(todo)}, rem),
					n,
				)
			}
		} else if alEqual(kind, 9) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypResolveCont(xaGtypMkOr(reverse(ndone)), subst, rem, n)
			} else {
				return xaGtypResolveEv(alHead(todo), subst, alCons([]any{9, ndone, alTail(todo)}, rem), n)
			}
		} else if alEqual(kind, 10) {
			return xaGtypResolveCont(xaGtypMkVnK(nth(1, fr), val, nth(2, fr), nth(3, fr)), subst, rem, n)
		} else {
			ndone := alCons(val, nth(2, fr))
			todo := nth(3, fr)
			if (todo == nil) {
				return xaGtypResolveCont([]any{"h", nth(1, fr), reverse(ndone)}, subst, rem, n)
			} else {
				return xaGtypResolveEv(alHead(todo), subst, alCons([]any{8, nth(1, fr), ndone, alTail(todo)}, rem), n)
			}
		}
	}
}

// Deeply resolves every type term in a list under `subst`.
func xaGtypResolveList(xs any, subst any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaGtypResolveList(alTail(xs), subst, alCons(xaGtypResolveEval(alHead(xs), subst, nil), acc))
	}
}

// Explicit-stack pretty-printer formatting a generic/unifier/function/nullable/values/union type for diagnostics (bounded at 256 visited nodes).
func xaGtypFmtEval(tp any, subst any, kstk any) any {
	return xaGtypFmtEvalN(tp, subst, kstk, 0)
}

// Worker of `xa-gtyp-fmt-eval` threading visited-node budget `n`, truncating huge DAGs to `"..."` once `n > 256`.
func xaGtypFmtEvalN(tp any, subst any, kstk any, n any) any {
	if (n > 256) {
		return xaGtypFmtContN("...", subst, kstk, n)
	} else {
		d := xaGtypDeref(tp, subst)
		n1 := alWrap((n + 1))
		if (d == nil) {
			return xaGtypFmtContN("any", subst, kstk, n1)
		} else if alEqual(d, "__het__") {
			return xaGtypFmtContN("mixed", subst, kstk, n1)
		} else if alEqual(d, "__err__") {
			return xaGtypFmtContN("?", subst, kstk, n1)
		} else if stringp(d) {
			return xaGtypFmtContN(d, subst, kstk, n1)
		} else if (pairp(d) && alEqual(alHead(d), "uv")) {
			return xaGtypFmtContN("?", subst, kstk, n1)
		} else if (pairp(d) && alEqual(alHead(d), "tp")) {
			return xaGtypFmtContN(nth(1, d), subst, kstk, n1)
		} else if (pairp(d) && alEqual(alHead(d), "h")) {
			return xaGtypFmtContN(alCat(nth(1, d), " (heterogeneous)"), subst, kstk, n1)
		} else if (pairp(d) && alEqual(alHead(d), "values")) {
			ts := nth(1, d)
			if pairp(ts) {
				return xaGtypFmtEvalN(alHead(ts), subst, alCons([]any{0, "values", "", alTail(ts)}, kstk), n1)
			} else {
				return xaGtypFmtContN("(values)", subst, kstk, n1)
			}
		} else if alTruthy(xaGtypOrP(d)) {
			ms := nth(1, d)
			return xaGtypFmtEvalN(alHead(ms), subst, alCons([]any{0, "or", "", alTail(ms)}, kstk), n1)
		} else if (pairp(d) && alEqual(alHead(d), "?")) {
			return xaGtypFmtEvalN(nth(1, d), subst, alCons([]any{5}, kstk), n1)
		} else if (pairp(d) &&
			alEqual(alHead(d), "g") &&
			alEqual(nth(1, d), "vec") &&
			pairp(nth(2, d)) &&
			(xaGtypDeref(alHead(nth(2, d)), subst) == nil) &&
			(!(xaNthSafe(3, d) == nil))) {
			return xaGtypFmtContN("vec", subst, kstk, n1)
		} else if (pairp(d) && (alEqual(alHead(d), "g") || alEqual(alHead(d), "m")) && pairp(nth(2, d))) {
			args := nth(2, d)
			return xaGtypFmtEvalN(alHead(args), subst, alCons([]any{0, nth(1, d), "", alTail(args)}, kstk), n1)
		} else if (pairp(d) && alEqual(alHead(d), "fn")) {
			fps := nth(1, d)
			fret := nth(2, d)
			feff := xaGtypFnEff(d)
			if (fps == nil) {
				return xaGtypFmtEvalN(fret, subst, alCons([]any{2, "", feff}, kstk), n1)
			} else {
				return xaGtypFmtEvalN(alHead(fps), subst, alCons([]any{1, "", alTail(fps), fret, feff}, kstk), n1)
			}
		} else if (pairp(d) && alEqual(alHead(d), "u")) {
			return xaGtypFmtEvalN(nth(1, d), subst, alCons([]any{3, nth(2, d)}, kstk), n1)
		} else if (pairp(d) && alEqual(alHead(d), "eff")) {
			return xaGtypFmtContN(xaGtypFmtEff(d), subst, kstk, n1)
		} else if alTruthy(xaGtypVnP(d)) {
			if alEqual(nth(1, d), "vec") {
				return xaGtypFmtEvalN(nth(2, d), subst, alCons([]any{6, "vec", alStr(nth(3, d))}, kstk), n1)
			} else {
				return xaGtypFmtContN(
					alCat("(", alCat(nth(1, d), alCat(" ", alCat(alStr(nth(3, d)), ")")))),
					subst,
					kstk,
					n1,
				)
			}
		} else {
			return xaGtypFmtContN("any", subst, kstk, n1)
		}
	}
}

// Continuation step of `xa-gtyp-fmt-eval-n` formatting `(Name Arg1 Arg2)`, `(? T)`, `(fn (A B) R [eff])`, and `(union A B)`.
func xaGtypFmtContN(val any, subst any, kstk any, n any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if (n > 256) {
			return xaGtypFmtContN("...", subst, rem, n)
		} else if alEqual(kind, 0) {
			nacc := alCat(nth(2, fr), alCat(" ", val))
			todo := nth(3, fr)
			if (todo == nil) {
				return xaGtypFmtContN(alCat("(", alCat(nth(1, fr), alCat(nacc, ")"))), subst, rem, n)
			} else {
				return xaGtypFmtEvalN(alHead(todo), subst, alCons([]any{0, nth(1, fr), nacc, alTail(todo)}, rem), n)
			}
		} else if alEqual(kind, 1) {
			cur := nth(1, fr)
			nacc := func() any { if alEqual(alLen(cur), 0) { return val }; return alCat(cur, alCat(" ", val)) }()
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypFmtEvalN(nth(3, fr), subst, alCons([]any{2, nacc, nth(4, fr)}, rem), n)
			} else {
				return xaGtypFmtEvalN(
					alHead(todo),
					subst,
					alCons([]any{1, nacc, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
					n,
				)
			}
		} else if alEqual(kind, 2) {
			feff := nth(2, fr)
			if ((feff == nil) || (alEqual(nth(1, feff), 0) && (nth(2, feff) == nil))) {
				return xaGtypFmtContN(alCat("(fn (", alCat(nth(1, fr), alCat(") ", alCat(val, ")")))), subst, rem, n)
			} else {
				return xaGtypFmtContN(
					alCat("(fn (", alCat(nth(1, fr), alCat(") ", alCat(val, alCat(" ", alCat(xaGtypFmtEff(feff), ")")))))),
					subst,
					rem,
					n,
				)
			}
		} else if alEqual(kind, 3) {
			return xaGtypFmtEvalN(nth(1, fr), subst, alCons([]any{4, val}, rem), n)
		} else if alEqual(kind, 4) {
			return xaGtypFmtContN(alCat("(union ", alCat(nth(1, fr), alCat(" ", alCat(val, ")")))), subst, rem, n)
		} else if alEqual(kind, 6) {
			return xaGtypFmtContN(
				alCat("(", alCat(nth(1, fr), alCat(" ", alCat(val, alCat(" ", alCat(nth(2, fr), ")")))))),
				subst,
				rem,
				n,
			)
		} else {
			return xaGtypFmtContN(alCat("(? ", alCat(val, ")")), subst, rem, n)
		}
	}
}

// Explicit-stack occurs check preventing cyclic/infinite unification bindings (bounded by 4x `xa-gtyp-size-lim` nodes).
func xaGtypOccursP(uid any, stk any, subst any) any {
	return xaGtypOccursN(uid, stk, subst, 0)
}

// Worker of `xa-gtyp-occurs-p` threading the visited-node count `n`.
func xaGtypOccursN(uid any, stk any, subst any, n any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		n1 := (n + 1)
		_c := xaGtypSizeChk(n1, (4 * xaGtypSizeLim()))
		if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			if alEqual(nth(1, t0), uid) {
				return true
			} else {
				return xaGtypOccursN(uid, rem, subst, n1)
			}
		} else if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m"))) {
			s1 := xaRevPrepend(nth(2, t0), rem)
			lits := xaNthSafe(3, t0)
			s2 := func() any { if pairp(lits) { return xaRevPrepend(lits, s1) }; return s1 }()
			return xaGtypOccursN(uid, s2, subst, n1)
		} else if (pairp(t0) && alEqual(alHead(t0), "h")) {
			lits := xaNthSafe(2, t0)
			return xaGtypOccursN(
				uid,
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				subst,
				n1,
			)
		} else if (pairp(t0) && alEqual(alHead(t0), "values")) {
			return xaGtypOccursN(uid, xaRevPrepend(nth(1, t0), rem), subst, n1)
		} else if alTruthy(xaGtypOrP(t0)) {
			return xaGtypOccursN(uid, xaRevPrepend(nth(1, t0), rem), subst, n1)
		} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
			return xaGtypOccursN(uid, alCons(nth(1, t0), rem), subst, n1)
		} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
			return xaGtypOccursN(uid, alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)), subst, n1)
		} else if (pairp(t0) && alEqual(alHead(t0), "u")) {
			return xaGtypOccursN(uid, alCons(nth(1, t0), alCons(nth(2, t0), rem)), subst, n1)
		} else if alTruthy(xaGtypVnP(t0)) {
			return xaGtypOccursN(uid, alCons(nth(2, t0), rem), subst, n1)
		} else {
			return xaGtypOccursN(uid, rem, subst, n1)
		}
	}
}

// Zips two parallel type-argument lists onto the unification constraint stack.
func xaGtypPushPairs[A any, B any](xs []A, ys []B, stk XaCompAnaPairList[A, B]) XaCompAnaPairList[A, B] {
	if ((xs == nil) || (ys == nil)) {
		return stk
	} else {
		return xaGtypPushPairs(alTail(xs), alTail(ys), alCons(alCons(alHead(xs), alHead(ys)), stk))
	}
}

// Tests gradual compatibility between a parameterized container `("g"|"m" ctor args)` and a bare
// container base name (`vec`, `list`/`pair`, `map`, `pvec`, `future`, `tuple`).
func xaGtypGradualCompatP(g any, s string) bool {
	c := nth(1, g)
	if alEqual(c, "vec") {
		return alEqual(s, "vec")
	} else if alEqual(c, "tuple") {
		return alEqual(s, "vec")
	} else if alEqual(c, "list") {
		return (alEqual(s, "list") || alEqual(s, "pair"))
	} else if alEqual(c, "map") {
		return alEqual(s, "map")
	} else if alEqual(c, "pair") {
		return (alEqual(s, "pair") || alEqual(s, "list"))
	} else if alEqual(c, "pvec") {
		return alEqual(s, "pvec")
	} else if alEqual(c, "future") {
		return alEqual(s, "future")
	} else if alEqual(c, "pid") {
		return alEqual(s, "pid")
	} else {
		return nil
	}
}

// Tests gradual compatibility between a statically heterogeneous container `("h" ctor)` and a bare
// container base string (allowing `"pair"` for `"list"`).
func xaGtypHetCompatStrP(h any, s string) bool {
	c := nth(1, h)
	return (alEqual(c, s) || (alEqual(c, "list") && alEqual(s, "pair")))
}

// Tests whether a statically heterogeneous container `("h" ctor)` may unify with a parameterized type
// `("g" ctor args)`, permitting only unconstrained `any` (`nil`) element slots.
func xaGtypHetCompatGP(h any, g any, subst any) any {
	hc := nth(1, h)
	gc := nth(1, g)
	gargs := nth(2, g)
	if (alEqual(hc, gc) && alEqual(xaListLen(gargs), 1)) {
		return (xaGtypDeref(alHead(gargs), subst) == nil)
	} else if (alEqual(hc, "list") && alEqual(gc, "pair") && alEqual(xaListLen(gargs), 2)) {
		return ((xaGtypDeref(nth(0, gargs), subst) == nil) && (xaGtypDeref(nth(1, gargs), subst) == nil))
	} else {
		return nil
	}
}

// Type of a heterogeneous `(list ...)` literal: `("h" "list" ds)` records its distinct element types `ds` so
// the literal can still flow into a closed-union element type such as `(list (or i64 str))`. It stays the
// element-less `("h" "list")` past `xa-gtyp-or-lim` distinct types or when an element type is not closed
// (`xa-gtyp-het-closed-p`), so `ds` never holds a variable, skolem or function type that the instantiation,
// generalization, erasure and effect-binding walkers would have to rewrite.
func xaGtypMkHetList(ts any, subst any) any {
	ds := xaGtypHetDistinct(ts, subst, nil, 0)
	if (ds == nil) {
		return []any{"h", "list"}
	} else {
		return []any{"h", "list", ds}
	}
}

// Collects the distinct (`equal`) dereferenced element types of a heterogeneous list literal, or `nil` once
// more than `xa-gtyp-or-lim` of them turn up or one of them is not closed.
func xaGtypHetDistinct(ts any, subst any, acc any, n any) any {
	if (ts == nil) {
		return reverse(acc)
	} else {
		d := xaGtypDeref(alHead(ts), subst)
		if alTruthy(xaGtypOrMemberP(d, acc)) {
			return xaGtypHetDistinct(alTail(ts), subst, acc, n)
		} else if (n >= xaGtypOrLim()) {
			return nil
		} else if (xaGtypHetClosedP([]any{d}, subst, 0) == nil) {
			return nil
		} else {
			return xaGtypHetDistinct(alTail(ts), subst, alCons(d, acc), (n + 1))
		}
	}
}

// Explicit-stack test that a type term is closed and first-order within a 64-node budget: no gradual `any`,
// unbound unification variable, rigid skolem, generalized binding or function type (whose effects an
// effect-polymorphic callee would have to bind) at any depth. Bound variables are followed through `subst`.
func xaGtypHetClosedP(stk any, subst any, n any) any {
	if (stk == nil) {
		return true
	} else {
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (n > 64) {
			return nil
		} else if (t0 == nil) {
			return nil
		} else if stringp(t0) {
			if (alEqual(t0, "fn") || alEqual(t0, "__het__")) {
				return nil
			} else {
				return xaGtypHetClosedP(rem, subst, (n + 1))
			}
		} else if (pairp(t0) == nil) {
			return nil
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			s1 := xaRevPrepend(nth(2, t0), rem)
			lits := xaNthSafe(3, t0)
			return xaGtypHetClosedP(
				func() any { if pairp(lits) { return xaRevPrepend(lits, s1) }; return s1 }(),
				subst,
				(n + 1),
			)
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			return xaGtypHetClosedP(
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				subst,
				(n + 1),
			)
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypHetClosedP(xaRevPrepend(nth(1, t0), rem), subst, (n + 1))
		} else if alEqual(alHead(t0), "?") {
			return xaGtypHetClosedP(alCons(nth(1, t0), rem), subst, (n + 1))
		} else if alEqual(alHead(t0), "u") {
			return xaGtypHetClosedP(alCons(nth(1, t0), alCons(nth(2, t0), rem)), subst, (n + 1))
		} else {
			return nil
		}
	}
}

// True when a heterogeneous list type records its element types. Only a literal (`xa-gtyp-mk-het-list`) or a
// branch join of two literals records them; a type-variable binding or a container-literal element join
// strips them (`xa-gtyp-strip-vec-tp`), so a recorded list always covers every element the value can hold.
func xaGtypHetListElemsP(h any) any {
	return (alEqual(nth(1, h), "list") && pairp(xaNthSafe(2, h)))
}

// Tests whether a dereferenced element type is a closed union or a nullable closed union.
func xaGtypOrElemTypeP(d any, subst any) any {
	return alOr(
		xaGtypOrP(d),
		func() any {
			return alAnd(
				pairp(d),
				func() any {
					return alAnd(alEqual(alHead(d), "?"), func() any { return xaGtypOrP(xaGtypDeref(nth(1, d), subst)) })
				},
			)
		},
	)
}

// True when a heterogeneous list literal type meets `(list E)` with a closed-union element `E`: the unifier
// then checks every recorded element type against `E` on its own (`(list 1 "a")` into `(list (or i64 str))`).
func xaGtypHetOrElemP(h any, g any, subst any) any {
	return alAnd(
		xaGtypHetListElemsP(h),
		func() any {
			return alAnd(
				alEqual(nth(1, g), "list"),
				func() any {
					return alAnd(
						alEqual(xaListLen(nth(2, g)), 1),
						func() any {
							return xaGtypOrElemTypeP(xaGtypDeref(alHead(nth(2, g)), subst), subst)
						},
					)
				},
			)
		},
	)
}

// Branch join of two heterogeneous list types: the result records the element types of both sides, or none
// when either side records none.
func xaGtypHetListJoin(h1 any, h2 any, subst any) any {
	if (alTruthy(xaGtypHetListElemsP(h1)) && alTruthy(xaGtypHetListElemsP(h2))) {
		return xaGtypMkHetList(xaAppendFast(nth(2, h1), nth(2, h2)), subst)
	} else {
		return []any{"h", "list"}
	}
}

// Element types a heterogeneous literal type `("h" ctor elems)` carries (one per literal slot or distinct closed
// set from `xa-gtyp-mk-het-list`), or `nil` when it carries none (an `append` result or non-closed element).
func xaGtypHetElems(h any) any {
	es := xaNthSafe(2, h)
	if pairp(es) {
		return es
	} else {
		return nil
	}
}

// Tests whether every rigid effect variable string in `evs1` appears in `evs2`.
func xaGtypEvarsSubsetP(evs1 any, evs2 any) any {
	if (evs1 == nil) {
		return true
	} else if pairp(alHead(evs1)) {
		return xaGtypEvarsSubsetP(alTail(evs1), evs2)
	} else if alTruthy(xaStrInListP(alHead(evs1), evs2)) {
		return xaGtypEvarsSubsetP(alTail(evs1), evs2)
	} else {
		return nil
	}
}

// Tests whether an effect variable list contains an instantiated call-site effect unification variable `("euv" ...)`.
func xaGtypEvarsHasEuvP(evs any) any {
	if (evs == nil) {
		return nil
	} else if (pairp(alHead(evs)) && alEqual(alHead(alHead(evs)), "euv")) {
		return true
	} else {
		return xaGtypEvarsHasEuvP(alTail(evs))
	}
}

// Sub-effecting check: returns `t` when actual effect `eff1` is permitted by expected effect `eff2`
// (an unconstrained `nil` actual effect cannot satisfy an explicit monomorphic effect bound).
func xaGtypEffSubP(eff1 any, eff2 any) any {
	if (eff2 == nil) {
		return true
	} else if alTruthy(xaGtypEvarsHasEuvP(nth(2, eff2))) {
		return true
	} else if (eff1 == nil) {
		return nil
	} else {
		return alAnd(
			alEqual((nth(1, eff1) & nth(1, eff2)), nth(1, eff1)),
			func() any {
				return xaGtypEvarsSubsetP(nth(2, eff1), nth(2, eff2))
			},
		)
	}
}

// True when an effect record pins a DEFINITE effect (a capability set, `!pure` or a rigid effect variable) rather
// than `!dyn`, which already admits every effect, or an instantiated call-site placeholder still to be bound.
func xaGtypEffDefiniteP(ef any) any {
	return (pairp(ef) &&
		alEqual(alHead(ef), "eff") &&
		alEqual((nth(1, ef) & 256), 0) &&
		(xaGtypEvarsHasEuvP(nth(2, ef)) == nil))
}

// True when type `t0` (bound unification variables followed through `subst`) makes a definite effect claim in a
// POSITIVE position: a nominal effect argument (`(Router !pure)`) or a function type's effect (`(fn (i64) i64 !e)`)
// that is `xa-gtyp-eff-definite-p`, wherever the holder reads a value of the type (the type itself, a function's
// effect and result, a container's elements) or receives one back through a callback (a parameter of a parameter).
// A user nominal whose declared fields make such a claim (`xa-gtyp-nom-claim-p`) and a type parameter a generic
// re-check marks (`xa-gtyp-tp-marked-p`) claim too. A function's own parameters are negative: they only constrain
// what the holder passes in. Effects are erased at runtime, so no value of unknown type may be cast to such a type:
// a `(Router !pure)` forged from `any` would let an effect-tracked call through it run its real effect uncharged.
func xaGtypEffClaimP(stk any, subst any, n any) any {
	return xaGtypEffClaimPolP(xaGtypClaimPushPol(stk, true, nil), subst, n)
}

// Pushes each type of `xs` onto worklist `rem` as a `(type . positive-p)` item of polarity `pol`.
func xaGtypClaimPushPol(xs any, pol any, rem any) any {
	if (pairp(xs) == nil) {
		return rem
	} else {
		return xaGtypClaimPushPol(alTail(xs), pol, alCons(alCons(alHead(xs), pol), rem))
	}
}

// Pushes each type argument of a `("g"/"m" name args)` term onto `xa-gtyp-eff-claim-pol-p`'s worklist using
// that parameter's computed variance (`'strict` pushes both polarities, `'contra` flips `pos`).
func xaGtypClaimPushG(name any, args any, pos any, idx any, subst any, rem any) any {
	if (pairp(args) == nil) {
		return rem
	} else {
		m := xaGtypInvModeAt(name, xaGtypInvMode(name), idx, subst)
		a := alHead(args)
		rem1 := func() any {
			if alEq(m, alSym("strict")) {
				return alCons(alCons(a, true), alCons(alCons(a, nil), rem))
			} else if alEq(m, alSym("contra")) {
				return alCons(alCons(a, (!alTruthy(pos))), rem)
			} else {
				return alCons(alCons(a, pos), rem)
			}
		}()
		return xaGtypClaimPushG(name, alTail(args), pos, (idx + 1), subst, rem1)
	}
}

// Worker of `xa-gtyp-eff-claim-p` over `(type . positive-p)` items; a function type's parameters flip polarity,
// and parameterized containers/nominals apply each argument position's computed variance (`xa-gtyp-claim-push-g`).
func xaGtypEffClaimPolP(stk any, subst any, n any) any {
	if (stk == nil) {
		return nil
	} else {
		it := alHead(stk)
		t0 := xaGtypDeref(alHead(it), subst)
		pos := alTail(it)
		rem := alTail(stk)
		if (n > (4 * xaGtypSizeLim())) {
			return true
		} else if (pairp(t0) == nil) {
			if (alTruthy(pos) && stringp(t0) && alTruthy(xaGtypNomClaimP(t0, subst))) {
				return true
			} else {
				return xaGtypEffClaimPolP(rem, subst, (n + 1))
			}
		} else if alEqual(alHead(t0), "eff") {
			if (alTruthy(pos) && alTruthy(xaGtypEffDefiniteP(t0))) {
				return true
			} else {
				return xaGtypEffClaimPolP(rem, subst, (n + 1))
			}
		} else if alEqual(alHead(t0), "fn") {
			if (alTruthy(pos) && alTruthy(xaGtypEffDefiniteP(xaGtypFnEff(t0)))) {
				return true
			} else {
				return xaGtypEffClaimPolP(
					alCons(alCons(nth(2, t0), pos), xaGtypClaimPushPol(nth(1, t0), (!alTruthy(pos)), rem)),
					subst,
					(n + 1),
				)
			}
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			if (alTruthy(pos) && alTruthy(xaGtypNomClaimP(t0, subst))) {
				return true
			} else {
				lits := xaNthSafe(3, t0)
				return xaGtypEffClaimPolP(
					xaGtypClaimPushG(
						nth(1, t0),
						nth(2, t0),
						pos,
						0,
						subst,
						func() any { if pairp(lits) { return xaGtypClaimPushPol(lits, pos, rem) }; return rem }(),
					),
					subst,
					(n + 1),
				)
			}
		} else if alEqual(alHead(t0), "tp") {
			if (alTruthy(pos) && alTruthy(xaGtypTpMarkedP(nth(1, t0), subst))) {
				return true
			} else {
				return xaGtypEffClaimPolP(rem, subst, (n + 1))
			}
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			return xaGtypEffClaimPolP(
				func() any { if pairp(lits) { return xaGtypClaimPushPol(lits, pos, rem) }; return rem }(),
				subst,
				(n + 1),
			)
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypEffClaimPolP(xaGtypClaimPushPol(nth(1, t0), pos, rem), subst, (n + 1))
		} else if alEqual(alHead(t0), "?") {
			return xaGtypEffClaimPolP(alCons(alCons(nth(1, t0), pos), rem), subst, (n + 1))
		} else if alEqual(alHead(t0), "u") {
			return xaGtypEffClaimPolP(
				alCons(alCons(nth(1, t0), pos), alCons(alCons(nth(2, t0), pos), rem)),
				subst,
				(n + 1),
			)
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypEffClaimPolP(alCons(alCons(nth(2, t0), pos), rem), subst, (n + 1))
		} else {
			return xaGtypEffClaimPolP(rem, subst, (n + 1))
		}
	}
}

// True when an unknown actual (`any`, or the bare `fn` / container name standing for every instance) may NOT be
// cast to expected type `t2` because `t2` makes a definite effect claim (`xa-gtyp-eff-claim-p`).
func xaGtypEffCastBadP(t2 any, subst any) any {
	return alAnd(
		(!(t2 == nil)),
		func() any {
			return alAnd((!(alEqual(t2, "__err__"))), func() any { return xaGtypClaimBotP([]any{t2}, subst) })
		},
	)
}

// True when a type in `ts` makes a definite effect claim (`xa-gtyp-eff-claim-p`) or holds a bottom slot `"__err__"` in
// a POSITIVE position (bound unification variables followed): a bottom slot claims its values never exist, which no
// unknown or wider value satisfies, so every guard keeping a claiming type against `any` must keep bottom out too.
func xaGtypClaimBotP(ts any, subst any) any {
	return alOr(
		xaGtypEffClaimP(ts, subst, 0),
		func() any {
			return xaGtypBotPosLoop(xaGtypClaimPushPol(ts, true, nil), subst, 0, nil)
		},
	)
}

// Worker of `xa-gtyp-claim-bot-p` over `(type . positive-p)` items (a function type's parameters flip polarity, the
// top-level bottom of an item counts only below the root), true on a positive `"__err__"` below the root.
func xaGtypBotPosLoop(stk any, subst any, n any, seen any) any {
	if (stk == nil) {
		return nil
	} else {
		it := alHead(stk)
		raw := alHead(it)
		pos := alTail(it)
		mk := func() any { if (pairp(raw) && alEqual(alHead(raw), "uv") && pairp(alTail(raw))) { return alCat(alStr(xaGtypUvKey(nth(1, raw))), func() any { if alTruthy(pos) { return "+" }; return "-" }()) }; return nil }()
		t0 := func() any { if ((!(mk == nil)) && (!(xaSbHasP(mk, seen) == nil))) { return nil }; return xaGtypDeref(raw, subst) }()
		seen_2 := func() any { if (mk == nil) { return seen }; return xaAvlPut(mk, true, seen) }()
		rem := alTail(stk)
		if (n > (4 * xaGtypSizeLim())) {
			return true
		} else if (pairp(t0) == nil) {
			if (alTruthy(pos) && alEqual(t0, "__err__") && (n > 0)) {
				return true
			} else {
				return xaGtypBotPosLoop(rem, subst, (n + 1), seen_2)
			}
		} else if alEqual(alHead(t0), "fn") {
			return xaGtypBotPosLoop(
				alCons(alCons(nth(2, t0), pos), xaGtypClaimPushPol(nth(1, t0), (!alTruthy(pos)), rem)),
				subst,
				(n + 1),
				seen_2,
			)
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			lits := xaNthSafe(3, t0)
			return xaGtypBotPosLoop(
				xaGtypClaimPushG(
					nth(1, t0),
					nth(2, t0),
					pos,
					0,
					subst,
					func() any { if pairp(lits) { return xaGtypClaimPushPol(lits, pos, rem) }; return rem }(),
				),
				subst,
				(n + 1),
				seen_2,
			)
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			return xaGtypBotPosLoop(
				func() any { if pairp(lits) { return xaGtypClaimPushPol(lits, pos, rem) }; return rem }(),
				subst,
				(n + 1),
				seen_2,
			)
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypBotPosLoop(xaGtypClaimPushPol(nth(1, t0), pos, rem), subst, (n + 1), seen_2)
		} else if alEqual(alHead(t0), "?") {
			return xaGtypBotPosLoop(alCons(alCons(nth(1, t0), pos), rem), subst, (n + 1), seen_2)
		} else if alEqual(alHead(t0), "u") {
			return xaGtypBotPosLoop(
				alCons(alCons(nth(1, t0), pos), alCons(alCons(nth(2, t0), pos), rem)),
				subst,
				(n + 1),
				seen_2,
			)
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypBotPosLoop(alCons(alCons(nth(2, t0), pos), rem), subst, (n + 1), seen_2)
		} else {
			return xaGtypBotPosLoop(rem, subst, (n + 1), seen_2)
		}
	}
}

// True when unification variable key `key` is RIGID in `subst`: its binding was fixed by a receiver (it flowed into a
// type holding bottom), so its bottom slots must stay empty and are never refilled.
func xaGtypRigidKeyP(key any, subst any) any {
	rs := alGet(subst, " ?rigid")
	return ((!(rs == nil)) && (!(xaSbHasP(key, rs) == nil)))
}

// `subst` with unification variable key `key` marked rigid (`xa-gtyp-rigid-key-p`).
func xaGtypRigidMark(key any, subst any) any {
	return xaAvlPut(" ?rigid", xaAvlPut(key, true, alGet(subst, " ?rigid")), subst)
}

// The binding key of the chain end of the raw term `r` when `r` is a bound, non-rigid unification variable whose binding
// holds bottom (`xa-gtyp-has-bot-p`), else nil: such a FLEXIBLE binding only ever took values in, so a further value
// refills its bottom slots (`xa-gtyp-bot-fill`).
func xaGtypFlexBotKey(r any, subst any) any {
	if (pairp(r) &&
		alEqual(alHead(r), "uv") &&
		pairp(alTail(r)) &&
		(!(alGet(subst, xaGtypUvKey(nth(1, r))) == nil))) {
		key := xaGtypUvKey(nth(1, xaGtypUvChainEnd(r, subst)))
		if ((xaGtypRigidKeyP(key, subst) == nil) && alTruthy(xaGtypHasBotP(alGet(subst, key), subst))) {
			return key
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when an invariant or contravariant argument of `("g"/"m" name args)` claims in either polarity, so a branch join or bare `let` annotation must keep that contract.
func xaGtypEffEraseArgsBadP(name any, mode any, args any, idx any, subst any) any {
	if (pairp(args) == nil) {
		return nil
	} else {
		m := xaGtypInvModeAt(name, mode, idx, subst)
		if ((alEq(m, alSym("strict")) || alEq(m, alSym("contra"))) &&
			alTruthy(xaGtypEffClaimEitherP(alHead(args), subst))) {
			return true
		} else {
			return xaGtypEffEraseArgsBadP(name, mode, alTail(args), (idx + 1), subst)
		}
	}
}

// Wrapper testing whether collapsing `t1` (`("g"/"m" name args)`) to a bare type string discards an invariant or
// contravariant definite effect claim.
func xaGtypEffEraseBadP(t1 any, subst any) any {
	return alAnd(
		pairp(t1),
		func() any {
			return alAnd(
				(alEqual(alHead(t1), "g") || alEqual(alHead(t1), "m")),
				func() any {
					return xaGtypEffEraseArgsBadP(nth(1, t1), xaGtypInvMode(nth(1, t1)), nth(2, t1), 0, subst)
				},
			)
		},
	)
}

// Binds every unbound unification variable inside expected type `t2` to `any` when an unknown actual meets it,
// as when `(g x)` passes an `any` to the open parameter of `(lambda (y) y)`, or `(pick x r)` of
// `(def (pick A) ((xs (list A)) (d A)) -> A ...)` an `any` or bare-`list` `x`. A variable that absorbed an unknown
// value is `any` from then on, exactly as one meeting a heterogeneous slot is: binding it later to `(Router !pure)`
// (here through `d`) would let every value it types, the unknown one included, pass for a pure router. A variable
// already bound is left alone, except that a flexible binding holding bottom (`xa-gtyp-flex-bot-key`) has its bottom
// slots refilled with `any`: `(pick (None) x)` with an unknown `x` is an `(Opt any)`, never an `(Opt __err__)`.
func xaGtypAbsorbUnkDeep(t2 any, subst any) any {
	return xaGtypAbsorbDeepLoop([]any{t2}, subst, 0)
}

// Worker of `xa-gtyp-absorb-unk-deep` over a worklist of type terms (bounded by 4x `xa-gtyp-size-lim` nodes).
func xaGtypAbsorbDeepLoop(stk any, subst any, n any) any {
	if (stk == nil) {
		return subst
	} else {
		_c := xaGtypSizeChk(n, (4 * xaGtypSizeLim()))
		fk := xaGtypFlexBotKey(alHead(stk), subst)
		subst_2 := func() any { if (fk == nil) { return subst }; return xaAvlPut(fk, xaGtypResolveEval(xaGtypBotFill(nil, alGet(subst, fk), subst), subst, nil), subst) }()
		t0 := xaGtypDeref(alHead(stk), subst_2)
		rem := alTail(stk)
		if (pairp(t0) == nil) {
			return xaGtypAbsorbDeepLoop(rem, subst_2, (n + 1))
		} else if alEqual(alHead(t0), "uv") {
			return xaGtypAbsorbDeepLoop(rem, xaAvlPut(xaGtypUvKey(nth(1, t0)), nil, subst_2), (n + 1))
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			lits := xaNthSafe(3, t0)
			return xaGtypAbsorbDeepLoop(
				xaRevPrepend(
					nth(2, t0),
					func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				),
				subst_2,
				(n + 1),
			)
		} else if alEqual(alHead(t0), "fn") {
			return xaGtypAbsorbDeepLoop(alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)), subst_2, (n + 1))
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			return xaGtypAbsorbDeepLoop(
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				subst_2,
				(n + 1),
			)
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypAbsorbDeepLoop(xaRevPrepend(nth(1, t0), rem), subst_2, (n + 1))
		} else if alEqual(alHead(t0), "?") {
			return xaGtypAbsorbDeepLoop(alCons(nth(1, t0), rem), subst_2, (n + 1))
		} else if alEqual(alHead(t0), "u") {
			return xaGtypAbsorbDeepLoop(alCons(nth(1, t0), alCons(nth(2, t0), rem)), subst_2, (n + 1))
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypAbsorbDeepLoop(alCons(nth(2, t0), rem), subst_2, (n + 1))
		} else {
			return xaGtypAbsorbDeepLoop(rem, subst_2, (n + 1))
		}
	}
}

// Name of the user nominal a resolved term refers to: the `"struct:<name>"` string a struct or ADT evaluates to
// (`"data:"` / `"adt:"` too) or the head of a `("g" name args)` application; else nil.
func xaGtypClaimNomName(t0 any) any {
	if stringp(t0) {
		n := alLen(t0)
		if ((n > 7) && alTruthy(stringEqAt(t0, 0, "struct:"))) {
			return alSub(t0, 7, n)
		} else if ((n > 5) && alTruthy(stringEqAt(t0, 0, "data:"))) {
			return alSub(t0, 5, n)
		} else if ((n > 4) && alTruthy(stringEqAt(t0, 0, "adt:"))) {
			return alSub(t0, 4, n)
		} else {
			return nil
		}
	} else if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) && stringp(nth(1, t0))) {
		return nth(1, t0)
	} else {
		return nil
	}
}

// True when the user nominal `t0` names is in the effect-claim table `xa-gtyp-init-dyn` seeds into `subst` under
// `" ?eclaims"` (`xa-gtyp-claim-noms`): one of its declared fields, such as the `r` of
// `(struct Holder2 (r (Router !pure)))`, makes a definite effect claim no type argument of it covers.
func xaGtypNomClaimP(t0 any, subst any) any {
	tbl := func() any { if (subst == nil) { return nil }; return alGet(subst, " ?eclaims") }()
	return alAnd(
		(!(tbl == nil)),
		func() any {
			return func() any {
				nm := xaGtypClaimNomName(t0)
				return ((!(nm == nil)) && (!(alGet(tbl, nm) == nil)))
			}()
		},
	)
}

// True when rigid type parameter `nm` is marked effect-carrying in `subst` (`" ?efftp"`, seeded by `xa-gtyp-init-dyn`
// for the generic re-check `xa-gtyp-eff-tp-recheck` runs once a call instantiates it with a claiming type).
func xaGtypTpMarkedP(nm any, subst any) any {
	ms := func() any { if (subst == nil) { return nil }; return alGet(subst, " ?efftp") }()
	return alAnd((!(ms == nil)), func() any { return xaSbHasP(nm, ms) })
}

// Joins two field-use variances in the lattice `'none < ('cov, 'contra) < 'inv` (`'invt`, invariant for type parameters but effect-transparent, normalizes to `'inv` at the parameter).
func xaGtypVarJoin(v1 any, v2 any) any {
	if alEq(v1, alSym("none")) {
		return v2
	} else if alEq(v2, alSym("none")) {
		return v1
	} else if alEq(v1, v2) {
		return v1
	} else {
		return alSym("inv")
	}
}

// Composes an enclosing polarity `outer` with a nested parameter variance `inner` (`contra * contra = cov`).
func xaGtypVarCompose(outer any, inner any) any {
	if (alEq(outer, alSym("none")) || alEq(inner, alSym("none"))) {
		return alSym("none")
	} else if (alEq(outer, alSym("inv")) ||
		alEq(inner, alSym("inv")) ||
		alEq(outer, alSym("invt")) ||
		alEq(inner, alSym("invt"))) {
		return alSym("inv")
	} else if alEq(outer, alSym("cov")) {
		return inner
	} else if alEq(inner, alSym("cov")) {
		return outer
	} else {
		return alSym("cov")
	}
}

// Builds a list of `n` `'none` entries as the initial variance vector for a generic struct or ADT.
func xaGtypTvarInitList(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaGtypTvarInitList((n - 1), alCons(alSym("none"), acc))
	}
}

// Collects `(name tparams raw-fields)` records for every generic `" ?typmeta:<name>"` in `st0` and seeds
// `tbl` with all-`'none` variance lists, returning `(decls . tbl)`.
func xaGtypTvarDecls(keys any, st0 any, decls any, tbl any) any {
	if (keys == nil) {
		return alCons(decls, tbl)
	} else {
		k := alHead(keys)
		if (stringp(k) && (alLen(k) > 10) && alTruthy(stringEqAt(k, 0, " ?typmeta:"))) {
			tm := alGet(st0, k)
			ntp := nth(0, tm)
			if (numberp(ntp) && (ntp > 0)) {
				nm := alSub(k, 10, alLen(k))
				tps := nth(1, tm)
				raws := func() any { if alTruthy(xaNthSafe(3, tm)) { return xaDataVarsRawTypes(nth(2, tm), nil) }; return nth(2, tm) }()
				return xaGtypTvarDecls(
					alTail(keys),
					st0,
					alCons([]any{nm, tps, raws}, decls),
					xaAvlPut(nm, xaGtypTvarInitList(xaListLen(tps), nil), tbl),
				)
			} else {
				return xaGtypTvarDecls(alTail(keys), st0, decls, tbl)
			}
		} else {
			return xaGtypTvarDecls(alTail(keys), st0, decls, tbl)
		}
	}
}

// Seeds a per-declaration parameter->variance AVL map from formal names `tps` and their current variances `vs`.
func xaGtypTvarVmapSeed(tps any, vs any, acc any) any {
	if ((tps == nil) || (vs == nil)) {
		return acc
	} else {
		return xaGtypTvarVmapSeed(alTail(tps), alTail(vs), xaAvlPut(alHead(tps), alHead(vs), acc))
	}
}

// Reads back the ordered variance list for `tps` from `vmap`.
func xaGtypTvarVmapRead(tps any, vmap any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		hit := xaAvlGet(alHead(tps), vmap)
		return xaGtypTvarVmapRead(
			alTail(tps),
			vmap,
			alCons(func() any { if (hit == nil) { return alSym("inv") }; return alTail(hit) }(), acc),
		)
	}
}

// Pushes each raw type expression in `xs` onto worklist `rem` with polarity `pol` (skipping `'none`).
func xaGtypTvarPushPol(xs any, pol any, rem any) any {
	if ((pairp(xs) == nil) || alEq(pol, alSym("none"))) {
		return rem
	} else {
		return xaGtypTvarPushPol(alTail(xs), pol, alCons(alCons(alHead(xs), pol), rem))
	}
}

// Pushes arguments `args` of a user generic application using its current parameter variances `vs` composed
// with `pol`, skipping positions whose composed variance is `'none`.
func xaGtypTvarPushNom(args any, vs any, pol any, rem any) any {
	if ((pairp(args) == nil) || (pairp(vs) == nil)) {
		return rem
	} else {
		p1 := xaGtypVarCompose(pol, alHead(vs))
		return xaGtypTvarPushNom(
			alTail(args),
			alTail(vs),
			pol,
			func() any { if alEq(p1, alSym("none")) { return rem }; return alCons(alCons(alHead(args), p1), rem) }(),
		)
	}
}

// Marks every parameter in `tps` as `'inv` (fail-closed fallback on worklist budget exhaustion).
func xaGtypTvarAllInv(tps any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		return xaGtypTvarAllInv(alTail(tps), xaAvlPut(alHead(tps), alSym("inv"), acc))
	}
}

// Explicit-stack walk over `(raw-type . polarity)` items updating `vmap` for one generic struct or ADT under
// the current module variance table `tbl`. Builtin `pid` and mutable `!vec`/`!map` force `'inv`, `fn` params
// flip polarity, immutable containers preserve polarity, and unknown nominals or budget overflow fail closed.
func xaGtypTvarWalk(stk any, tps any, tbl any, vmap any, n any) any {
	if (stk == nil) {
		return vmap
	} else if (n > (4 * xaGtypSizeLim())) {
		return xaGtypTvarAllInv(tps, nil)
	} else {
		it := alHead(stk)
		x := alHead(it)
		pol := alTail(it)
		rem := alTail(stk)
		if ((x == nil) || alEq(pol, alSym("none"))) {
			return xaGtypTvarWalk(rem, tps, tbl, vmap, (n + 1))
		} else if symbolp(x) {
			low := stringDowncase(alStr(x))
			hit := xaAvlGet(low, vmap)
			return xaGtypTvarWalk(
				rem,
				tps,
				tbl,
				func() any {
					if (hit == nil) {
						return vmap
					} else {
						return xaAvlPut(
							low,
							xaGtypVarJoin(
								alTail(hit),
								func() any { if alEq(pol, alSym("invt")) { return alSym("inv") }; return pol }(),
							),
							vmap,
						)
					}
				}(),
				(n + 1),
			)
		} else if (pairp(x) == nil) {
			return xaGtypTvarWalk(rem, tps, tbl, vmap, (n + 1))
		} else if alTruthy(xaEffListTargP(x)) {
			return xaGtypTvarWalk(xaGtypTvarPushPol(x, pol, rem), tps, tbl, vmap, (n + 1))
		} else if (alTruthy(xaProperListP(x)) && symbolp(alHead(x))) {
			hs := stringDowncase(alStr(alHead(x)))
			args := alTail(x)
			if alEqual(hs, "fn") {
				fps := xaNthSafe(0, args)
				fret := xaNthSafe(1, args)
				feff := xaNthSafe(2, args)
				r1 := func() any { if (feff == nil) { return rem }; return alCons(alCons(feff, func() any { if alEq(pol, alSym("invt")) { return alSym("cov") }; return pol }()), rem) }()
				r2 := alCons(alCons(fret, pol), r1)
				r3 := func() any { if alTruthy(xaProperListP(fps)) { return xaGtypTvarPushPol(fps, xaGtypVarCompose(pol, alSym("contra")), r2) }; return r2 }()
				return xaGtypTvarWalk(r3, tps, tbl, vmap, (n + 1))
			} else if alTruthy(xaStrIn(hs, "pid", "!vec", "!map")) {
				return xaGtypTvarWalk(xaGtypTvarPushPol(args, alSym("inv"), rem), tps, tbl, vmap, (n + 1))
			} else if alTruthy(xaStrIn(hs, "pair", "tuple", "future")) {
				return xaGtypTvarWalk(xaGtypTvarPushPol(args, alSym("invt"), rem), tps, tbl, vmap, (n + 1))
			} else if alEqual(hs, "map") {
				return xaGtypTvarWalk(xaGtypTvarPushMap(args, pol, rem), tps, tbl, vmap, (n + 1))
			} else if alTruthy(xaStrIn(hs, "vec", "list", "pvec", "?", "or", "values")) {
				return xaGtypTvarWalk(xaGtypTvarPushPol(args, pol, rem), tps, tbl, vmap, (n + 1))
			} else if alEqual(hs, "struct") {
				return xaGtypTvarWalk(rem, tps, tbl, vmap, (n + 1))
			} else {
				hit := xaAvlGet(hs, tbl)
				if ((!(hit == nil)) && alEqual(xaListLen(alTail(hit)), xaListLen(args))) {
					return xaGtypTvarWalk(xaGtypTvarPushNom(args, alTail(hit), pol, rem), tps, tbl, vmap, (n + 1))
				} else {
					return xaGtypTvarWalk(xaGtypTvarPushPol(args, alSym("inv"), rem), tps, tbl, vmap, (n + 1))
				}
			}
		} else {
			return xaGtypTvarWalk(
				alCons(alCons(alHead(x), alSym("inv")), alCons(alCons(alTail(x), alSym("inv")), rem)),
				tps,
				tbl,
				vmap,
				(n + 1),
			)
		}
	}
}

// One fixpoint pass over all generic struct/ADT declarations `decls`, returning `(changed-p . updated-tbl)`.
func xaGtypTvarPass(decls any, tbl any, changed any) any {
	if (decls == nil) {
		return alCons(changed, tbl)
	} else {
		d := alHead(decls)
		nm := nth(0, d)
		tps := nth(1, d)
		raws := nth(2, d)
		old := alTail(xaAvlGet(nm, tbl))
		vmap0 := xaGtypTvarVmapSeed(tps, old, nil)
		vmap1 := xaGtypTvarWalk(xaGtypTvarPushPol(raws, alSym("cov"), nil), tps, tbl, vmap0, 0)
		cur := xaGtypTvarVmapRead(tps, vmap1, nil)
		if alEqual(cur, old) {
			return xaGtypTvarPass(alTail(decls), tbl, changed)
		} else {
			return xaGtypTvarPass(alTail(decls), xaAvlPut(nm, cur, tbl), true)
		}
	}
}

// Iterates `xa-gtyp-tvar-pass` to a least fixpoint over the height-2 variance lattice (cycle-safe on recursive
// and mutually recursive generic structs and ADTs).
func xaGtypTvarFix(decls any, tbl any) any {
	r := xaGtypTvarPass(decls, tbl, nil)
	if alTruthy(alHead(r)) {
		return xaGtypTvarFix(decls, alTail(r))
	} else {
		return alTail(r)
	}
}

// Computes the field-use variance table (`name -> (v0 v1 ...)`) for all generic structs and ADTs in `st0`,
// or `nil` when none exist.
func xaGtypTvarNoms(keys any, st0 any) any {
	dt := xaGtypTvarDecls(keys, st0, nil, nil)
	if (alHead(dt) == nil) {
		return nil
	} else {
		return xaGtypTvarFix(alHead(dt), alTail(dt))
	}
}

// Returns `st0` with its generic struct/ADT field-use variance table stored under `" ?tvar"` when non-empty.
func xaGtypWithTvarNoms(keys any, st0 any) any {
	tbl := xaGtypTvarNoms(keys, st0)
	if (tbl == nil) {
		return st0
	} else {
		return alPut(st0, " ?tvar", tbl)
	}
}

// `st0` with the effect-claim table of its user nominals (`xa-gtyp-claim-noms` over its `keys`) under
// `" ?eclaims"` when one qualifies.
func xaGtypWithClaimNoms(keys any, st0 any) any {
	tbl := xaGtypClaimNoms(keys, st0)
	if (tbl == nil) {
		return st0
	} else {
		return alPut(st0, " ?eclaims", tbl)
	}
}

// Effect-claim table (`name -> t`) of the user nominals recorded in `st0`, or nil when none qualifies: a struct or
// ADT whose declared field types make a definite effect claim by themselves (`xa-gtyp-eff-claim-p` with its own
// type parameters rigid and its effect parameters standing for `!dyn`, which its type arguments cover), directly
// or through a field of another qualifying nominal; iterated to a fixpoint over the finite set of declarations.
func xaGtypClaimNoms(keys any, st0 any) any {
	decls := xaGtypClaimDecls(keys, st0, nil)
	tvtbl := xaSbGetVal(" ?tvar", st0)
	if (decls == nil) {
		return nil
	} else {
		return xaGtypClaimFix(decls, nil, tvtbl)
	}
}

// `(name . field-types)` for every user nominal recorded under `" ?typmeta:<name>"` among `keys` of `st0` (an
// ADT's variants flattened), its field types evaluated with `xa-gtyp-claim-tmap`.
func xaGtypClaimDecls(keys any, st0 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		if (stringp(k) && (alLen(k) > 10) && alTruthy(stringEqAt(k, 0, " ?typmeta:"))) {
			tm := alGet(st0, k)
			raws := func() any { if alTruthy(xaNthSafe(3, tm)) { return xaDataVarsRawTypes(nth(2, tm), nil) }; return nth(2, tm) }()
			fts := xaGtypRawList(raws, xaGtypClaimTmap(nth(1, tm), nil), st0, nil)
			return xaGtypClaimDecls(
				alTail(keys),
				st0,
				func() any { if (fts == nil) { return acc }; return alCons(alCons(alSub(k, 10, alLen(k)), fts), acc) }(),
			)
		} else {
			return xaGtypClaimDecls(alTail(keys), st0, acc)
		}
	}
}

// Type-parameter map of `xa-gtyp-claim-decls`: a type parameter stays a rigid `("tp" name)` and an effect
// parameter `"!e"` reads as `!dyn`, so only the claims a declaration pins itself count.
func xaGtypClaimTmap(tps any, acc any) any {
	if (pairp(tps) == nil) {
		return acc
	} else if (stringp(alHead(tps)) && (alLen(alHead(tps)) > 1) && alEqual(alAt(alHead(tps), 0), 33)) {
		return xaGtypClaimTmap(alTail(tps), xaAvlPut(alHead(tps), []any{"eff", 256, nil}, acc))
	} else if stringp(alHead(tps)) {
		return xaGtypClaimTmap(alTail(tps), xaAvlPut(alHead(tps), []any{"tp", alHead(tps)}, acc))
	} else {
		return xaGtypClaimTmap(alTail(tps), acc)
	}
}

// Fixpoint of `xa-gtyp-claim-noms`: each pass moves every pending declaration whose fields claim under `tbl` into
// it, and a pass that moves none ends the iteration, so it runs at most one pass per declaration.
func xaGtypClaimFix(decls any, tbl any, tvtbl any) any {
	r := xaGtypClaimPass(decls, tbl, tvtbl, nil, nil)
	if alTruthy(nth(0, r)) {
		return xaGtypClaimFix(nth(2, r), nth(1, r), tvtbl)
	} else {
		return tbl
	}
}

// One pass of `xa-gtyp-claim-fix`, returning `(moved-p tbl pending)`.
func xaGtypClaimPass(decls any, tbl any, tvtbl any, moved any, pend any) any {
	if (decls == nil) {
		return []any{moved, tbl, pend}
	} else {
		d := alHead(decls)
		s0 := xaAvlPut(
			" ?eclaims",
			tbl,
			func() any { if (tvtbl == nil) { return nil }; return xaAvlPut(" ?tvar", tvtbl, nil) }(),
		)
		if alTruthy(xaGtypEffClaimP(alTail(d), s0, 0)) {
			return xaGtypClaimPass(alTail(decls), xaAvlPut(alHead(d), true, tbl), tvtbl, true, pend)
		} else {
			return xaGtypClaimPass(alTail(decls), tbl, tvtbl, moved, alCons(d, pend))
		}
	}
}

// Type parameters among `tps` that a generic instantiation `tmap` binds (under `subst`) to a type making a definite
// effect claim.
func xaGtypEffTpBound(tps any, tmap any, subst any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		hit := xaAvlGet(alHead(tps), tmap)
		hot := alAnd(
			(!(hit == nil)),
			func() any {
				return alAnd(
					(!(alTail(hit) == nil)),
					func() any {
						return xaGtypEffClaimP([]any{alTail(hit)}, subst, 0)
					},
				)
			},
		)
		return xaGtypEffTpBound(
			alTail(tps),
			tmap,
			subst,
			func() any { if alTruthy(hot) { return alCons(alHead(tps), acc) }; return acc }(),
		)
	}
}

// Type parameters among `tps` through which a value can flow from the generic back to its caller, judged on the
// generic's raw signature `ghit` (`(params . ret)`): those occurring in the result type, in a parameter of a
// function-typed parameter, or anywhere inside a user nominal or `pid` (whose variance is not tracked). A generic
// declaring no result type returns the type inferred for its body, `grhit` from `grtbl` (`xa-gtyp-inf-ret-tp-out-p`).
// A parameter met only in plain argument positions such as `(xs (list A))` only receives values, so the body, which
// sees it rigid, can never hand a forged one to code trusting its instantiation.
func xaGtypTpOutFilter(tps any, ghit any, grhit any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else if ((ghit == nil) ||
		alTruthy(xaGtypRawTpOutP(
			alHead(tps),
			alCons(alCons(alTail(ghit), alSym("pos")), xaGtypRawPolPush(alHead(ghit), alSym("neg"), nil)),
			0,
		)) ||
		((alTail(ghit) == nil) && alTruthy(xaGtypInfRetTpOutP(alHead(tps), grhit)))) {
		return xaGtypTpOutFilter(alTail(tps), ghit, grhit, alCons(alHead(tps), acc))
	} else {
		return xaGtypTpOutFilter(alTail(tps), ghit, grhit, acc)
	}
}

// True when type parameter `nm` of a generic declaring no result type can flow back through the result inferred for
// its body, `grhit` (rigid parameters read `("tp" nm)`): it occurs there at a positive or invariant position
// (`xa-gtyp-res-tp-out-p`), or the inferred result is missing (`any`) or widened (`xa-gtyp-widened-p`), which fails
// closed. `(def (sneak A) ((x A) (y any)) (mv-let ((r A)) y r))` returns its rigid `A` while declaring nothing.
func xaGtypInfRetTpOutP(nm any, grhit any) any {
	return alOr(
		(grhit == nil),
		func() any {
			return alOr(
				xaGtypWidenedP(grhit),
				func() any {
					return xaGtypResTpOutP(nm, []any{alCons(grhit, alSym("pos"))}, 0)
				},
			)
		},
	)
}

// `xa-gtyp-raw-tp-out-p` over resolved type terms: true when the rigid parameter `("tp" nm)` occurs at a positive or
// invariant position of the `(term . polarity)` worklist `stk`. A function type flips the polarity of its parameters,
// the builtin immutable containers keep it, any other application (a user nominal, `pid`) is invariant, and an
// unknown form or a budget past 4x `xa-gtyp-size-lim` answers true (fails closed). An unbound variable of an inferred
// result is generalized at every call (`xa-gtyp-fresh-uvs-eval`), so it never carries the parameter.
func xaGtypResTpOutP(nm any, stk any, n any) any {
	if (stk == nil) {
		return nil
	} else if (n > (4 * xaGtypSizeLim())) {
		return true
	} else {
		it := alHead(stk)
		x := alHead(it)
		pol := alTail(it)
		rem := alTail(stk)
		if (pairp(x) == nil) {
			return xaGtypResTpOutP(nm, rem, (n + 1))
		} else if alEqual(alHead(x), "tp") {
			if ((!(alEq(pol, alSym("neg")))) && alEqual(nth(1, x), nm)) {
				return true
			} else {
				return xaGtypResTpOutP(nm, rem, (n + 1))
			}
		} else if alTruthy(xaStrIn(alHead(x), "uv", "eff")) {
			return xaGtypResTpOutP(nm, rem, (n + 1))
		} else if alEqual(alHead(x), "fn") {
			return xaGtypResTpOutP(
				nm,
				alCons(alCons(nth(2, x), pol), xaGtypRawPolPush(nth(1, x), xaGtypRawPolFlip(pol), rem)),
				(n + 1),
			)
		} else if (alEqual(alHead(x), "g") || alEqual(alHead(x), "m")) {
			lits := xaNthSafe(3, x)
			p1 := func() any { if alTruthy(xaStrIn(nth(1, x), "list", "vec", "pvec", "pair", "tuple", "map", "future")) { return pol }; return alSym("both") }()
			return xaGtypResTpOutP(
				nm,
				xaGtypRawPolPush(
					nth(2, x),
					p1,
					func() any { if pairp(lits) { return xaGtypRawPolPush(lits, p1, rem) }; return rem }(),
				),
				(n + 1),
			)
		} else if alEqual(alHead(x), "h") {
			lits := xaNthSafe(2, x)
			return xaGtypResTpOutP(
				nm,
				func() any { if pairp(lits) { return xaGtypRawPolPush(lits, pol, rem) }; return rem }(),
				(n + 1),
			)
		} else if (alEqual(alHead(x), "or") || alEqual(alHead(x), "values")) {
			return xaGtypResTpOutP(nm, xaGtypRawPolPush(nth(1, x), pol, rem), (n + 1))
		} else if alEqual(alHead(x), "?") {
			return xaGtypResTpOutP(nm, alCons(alCons(nth(1, x), pol), rem), (n + 1))
		} else if alEqual(alHead(x), "u") {
			return xaGtypResTpOutP(
				nm,
				alCons(alCons(nth(1, x), pol), alCons(alCons(nth(2, x), pol), rem)),
				(n + 1),
			)
		} else if alEqual(alHead(x), "vn") {
			return xaGtypResTpOutP(nm, alCons(alCons(nth(2, x), pol), rem), (n + 1))
		} else {
			return true
		}
	}
}

// Pushes each raw type of `xs` with polarity `pol` (`'pos`, `'neg` or `'both`) onto `rem`.
func xaGtypRawPolPush(xs any, pol any, rem any) any {
	if (pairp(xs) == nil) {
		return rem
	} else {
		return xaGtypRawPolPush(alTail(xs), pol, alCons(alCons(alHead(xs), pol), rem))
	}
}

// Flips a raw-type polarity across a function parameter (`'both` stays).
func xaGtypRawPolFlip(pol any) any {
	if alEq(pol, alSym("pos")) {
		return alSym("neg")
	} else if alEq(pol, alSym("neg")) {
		return alSym("pos")
	} else {
		return alSym("both")
	}
}

// True when type parameter `nm` occurs at a positive or invariant position of the `(raw-type . polarity)`
// worklist `stk`; a budget past 4x `xa-gtyp-size-lim` answers true (fails closed).
func xaGtypRawTpOutP(nm any, stk any, n any) any {
	if (stk == nil) {
		return nil
	} else if (n > (4 * xaGtypSizeLim())) {
		return true
	} else {
		it := alHead(stk)
		x := alHead(it)
		pol := alTail(it)
		rem := alTail(stk)
		if symbolp(x) {
			if ((!(x == nil)) && (!(alEq(pol, alSym("neg")))) && alEqual(stringDowncase(alStr(x)), nm)) {
				return true
			} else {
				return xaGtypRawTpOutP(nm, rem, (n + 1))
			}
		} else if ((pairp(x) == nil) || (xaProperListP(x) == nil)) {
			return xaGtypRawTpOutP(nm, rem, (n + 1))
		} else if (symbolp(alHead(x)) && alEqual(stringDowncase(alStr(alHead(x))), "fn")) {
			ps := xaNthSafe(1, x)
			return xaGtypRawTpOutP(
				nm,
				alCons(alCons(xaNthSafe(2, x), pol), func() any { if alTruthy(xaProperListP(ps)) { return xaGtypRawPolPush(ps, xaGtypRawPolFlip(pol), rem) }; return rem }()),
				(n + 1),
			)
		} else if (symbolp(alHead(x)) &&
			alTruthy(xaStrIn(
				stringDowncase(alStr(alHead(x))),
				"list",
				"vec",
				"pvec",
				"pair",
				"tuple",
				"?",
				"or",
				"values",
				"map",
				"future",
			))) {
			return xaGtypRawTpOutP(nm, xaGtypRawPolPush(alTail(x), pol, rem), (n + 1))
		} else {
			return xaGtypRawTpOutP(nm, xaGtypRawPolPush(x, alSym("both"), rem), (n + 1))
		}
	}
}

// True when every type-parameter name in `tps` is in AVL set `done`.
func xaGtypStrListInAvlP(tps any, done any) any {
	if (tps == nil) {
		return true
	} else if ((done == nil) || (xaSbHasP(alHead(tps), done) == nil)) {
		return nil
	} else {
		return xaGtypStrListInAvlP(alTail(tps), done)
	}
}

// Re-runs the generic checker over the body `frec` of `fn` with the type parameters in AVL set `tpavl` marked as
// claiming (`" ?efftp"`, seeded into the substitution by `xa-gtyp-init-dyn`), so a body casting an unknown value into
// one of them is refused. A generic declaring no result type is checked against the result inferred for its body
// (`grtbl`, its variables renamed apart by `xa-gtyp-fresh-uvs-eval`) unless that result is missing or widened. The set
// is also kept as `" ?efftp-active:<fn>"`, so polymorphic recursion re-checks only when it marks a further parameter
// (at most `|tps|` nested re-checks per function). Returns the sandbox work clock `w`, advanced by the re-check when
// `state` has a budget.
func xaGtypEffTpRecheck(fn any, frec any, ghit any, tpavl any, state any, w any) any {
	st0a := alVecRef(state, 3)
	funs := alVecRef(state, 1)
	grtbl := alVecRef(state, 5)
	wlim := alVecRef(state, 8)
	st0 := xaSbPut(" ?efftp", tpavl, xaSbPut(alCat(" ?efftp-active:", fn), tpavl, st0a))
	rawps := alHead(ghit)
	fntps := xaSbGetVal(alCat(" ?gfntp:", fn), st0)
	sktmap := xaGtypRetOnlyTmap(
		fn,
		rawps,
		st0,
		func() any { if (fntps == nil) { return nil }; return xaGtypSkolemTmap(fntps, nil) }(),
	)
	ptypes := xaRestFixPtypes(fn, st0, xaGtypRawList(rawps, sktmap, st0, nil))
	dyni := xaGtypInitDyn(st0, wlim, w)
	gret := func() any { if (alTail(ghit) == nil) { return xaSbGetVal(fn, grtbl) }; return nil }()
	gfr := func() any { if ((gret == nil) || alTruthy(xaGtypWidenedP(gret))) { return nil }; return xaGtypFreshUvsEval(gret, nil, nil, nil, alTail(dyni)) }()
	ret := func() any {
		if (!(alTail(ghit) == nil)) {
			return xaGtypRawEval(alTail(ghit), sktmap, st0, nil)
		} else if (gfr == nil) {
			return nil
		} else {
			return nth(0, gfr)
		}
	}()
	env0 := xaGtypEnvBindParams(nth(2, frec), ptypes, alCons(nil, nil))
	msets := xaSbGetVal(" ?gtyp-msets", st0)
	st := xaGtypMakeState(
		fn,
		funs,
		alVecRef(state, 2),
		st0,
		func() any { if (msets == nil) { return nil }; return alGet(msets, fn) }(),
		grtbl,
		nil,
		sktmap,
		wlim,
	)
	dyn0 := xaGtypChkLoop(
		xaGtypChkPushSeq(nth(3, frec), env0, ret, nil),
		st,
		func() any { if (gfr == nil) { return dyni }; return alCons(alHead(dyni), nth(2, gfr)) }(),
	)
	dyn := xaGtypEffTpDrain(st, dyn0)
	if (wlim == nil) {
		return w
	} else {
		return alTail(dyn)
	}
}

// At an instantiation `tmap` of generic module function `hn` with type parameters `tps`, re-checks the body
// (`xa-gtyp-eff-tp-recheck`) for the parameters a value can flow back through (`xa-gtyp-tp-out-filter`) that the
// instantiation binds to a claiming type (`xa-gtyp-eff-tp-bound`), unless all of them are already active for `hn`. A
// body the module does not hold, as for a generic imported from a separately compiled unit, cannot be re-checked,
// so such an instantiation is refused (fail closed). Skipped while return types are inferred. Returns `dyn`, its
// work clock advanced in a sandbox.
func xaGtypEffTpChkCall(hn any, tps any, tmap any, state any, dyn any) any {
	if ((tps == nil) || (!(alVecRef(state, 6) == nil))) {
		return dyn
	} else {
		st0 := alVecRef(state, 3)
		ghit := xaSbGetVal(alCat(" ?gfn:", hn), st0)
		grhit := func() any { if ((ghit == nil) || (!(alTail(ghit) == nil))) { return nil }; return xaSbGetVal(hn, alVecRef(state, 5)) }()
		bound := func() any { if (ghit == nil) { return nil }; return xaGtypEffTpBound(xaGtypTpOutFilter(tps, ghit, grhit, nil), tmap, alHead(dyn), nil) }()
		funs := alVecRef(state, 1)
		frec := func() any { if (funs == nil) { return nil }; return alGet(funs, hn) }()
		if (bound == nil) {
			return dyn
		} else if ((frec == nil) || (nth(3, frec) == nil)) {
			panic(alCat("Capability error in ", alCat(alVecRef(state, 0), alCat(": generic ", alCat(hn, alCat(" is defined in a separately compiled unit, so its body cannot be re-checked for the ", "effect-carrying instantiation of its type parameters; compile the units together"))))))
		} else {
			prev := xaSbGetVal(alCat(" ?efftp-active:", hn), st0)
			if alTruthy(xaGtypStrListInAvlP(bound, prev)) {
				return dyn
			} else {
				w := xaGtypEffTpRecheck(hn, frec, ghit, xaStrListToAvl(bound, prev), state, alTail(dyn))
				if (alVecRef(state, 8) == nil) {
					return dyn
				} else {
					return alCons(alHead(dyn), w)
				}
			}
		}
	}
}

// `dyn` with an instantiation `tmap` of generic `nm` (type parameters `tps`), a direct call or a first-class
// reference, recorded under `" ?efftp-refs"` in its substitution, so `xa-gtyp-eff-tp-drain` re-checks the body
// against the bindings the instantiation has once the enclosing body is fully unified: `(funcall sneak r1 r2)`
// binds `A` only after the reference is typed, and an empty `(vec)` argument may be bound to `(vec (Router !pure))`
// by a later use.
func xaGtypEffTpNoteRef(nm any, tps any, tmap any, state any, dyn any) any {
	if ((tps == nil) || (!(alVecRef(state, 6) == nil))) {
		return dyn
	} else {
		s0 := alHead(dyn)
		old := func() any { if (s0 == nil) { return nil }; return alGet(s0, " ?efftp-refs") }()
		return alCons(xaAvlPut(" ?efftp-refs", alCons([]any{nm, tps, tmap}, old), s0), alTail(dyn))
	}
}

// Re-checks every generic instantiation recorded in `dyn` (`xa-gtyp-eff-tp-note-ref`: direct calls and first-class
// references) against the bindings it has at the end of the enclosing body.
func xaGtypEffTpDrain(state any, dyn any) any {
	refs := func() any { if (alHead(dyn) == nil) { return nil }; return alGet(alHead(dyn), " ?efftp-refs") }()
	if ((refs == nil) || (!(alVecRef(state, 6) == nil))) {
		return dyn
	} else {
		return xaGtypEffTpDrainLoop(refs, state, dyn)
	}
}

// Worker of `xa-gtyp-eff-tp-drain`.
func xaGtypEffTpDrainLoop(refs any, state any, dyn any) any {
	if (refs == nil) {
		return dyn
	} else {
		r := alHead(refs)
		return xaGtypEffTpDrainLoop(
			alTail(refs),
			state,
			xaGtypEffTpChkCall(nth(0, r), nth(1, r), nth(2, r), state, dyn),
		)
	}
}

// The recorded generic references among `refs` whose instantiation shares a variable of a `let`-polymorphic
// binding (an unbound variable with id >= `bgid`, at any depth: `xa-gtyp-has-uv-ge-deep-p`), which
// `xa-gtyp-bind-val-type` keeps with the binding.
func xaGtypEffRefsGe(refs any, bgid any, subst any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		r := alHead(refs)
		return xaGtypEffRefsGe(
			alTail(refs),
			bgid,
			subst,
			func() any { if alTruthy(xaGtypHasUvGeDeepP(xaGtypTmapVals(nth(1, r), nth(2, r), nil), bgid, subst, 0)) { return alCons(r, acc) }; return acc }(),
		)
	}
}

// `xa-gtyp-has-uv-ge-p` over every constructor that can hold a variable, the literal element types of `"g"` and
// `"h"` terms and the element of a length-indexed vector (`(sneak (vec x x) z)` binds `A` to `("vn" "vec" x 2)`)
// included: true when a term of `stk` holds an unbound variable with id >= `min_gid`. A budget past 4x
// `xa-gtyp-size-lim` nodes answers true (fails closed).
func xaGtypHasUvGeDeepP(stk any, min_gid any, subst any, n any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (n > (4 * xaGtypSizeLim())) {
			return true
		} else if (pairp(t0) == nil) {
			return xaGtypHasUvGeDeepP(rem, min_gid, subst, (n + 1))
		} else if alEqual(alHead(t0), "uv") {
			if (nth(1, t0) >= min_gid) {
				return true
			} else {
				return xaGtypHasUvGeDeepP(rem, min_gid, subst, (n + 1))
			}
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			lits := xaNthSafe(3, t0)
			return xaGtypHasUvGeDeepP(
				xaRevPrepend(
					nth(2, t0),
					func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				),
				min_gid,
				subst,
				(n + 1),
			)
		} else if alEqual(alHead(t0), "fn") {
			return xaGtypHasUvGeDeepP(alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)), min_gid, subst, (n + 1))
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			return xaGtypHasUvGeDeepP(
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				min_gid,
				subst,
				(n + 1),
			)
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypHasUvGeDeepP(xaRevPrepend(nth(1, t0), rem), min_gid, subst, (n + 1))
		} else if alEqual(alHead(t0), "?") {
			return xaGtypHasUvGeDeepP(alCons(nth(1, t0), rem), min_gid, subst, (n + 1))
		} else if alEqual(alHead(t0), "u") {
			return xaGtypHasUvGeDeepP(alCons(nth(1, t0), alCons(nth(2, t0), rem)), min_gid, subst, (n + 1))
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypHasUvGeDeepP(alCons(nth(2, t0), rem), min_gid, subst, (n + 1))
		} else {
			return xaGtypHasUvGeDeepP(rem, min_gid, subst, (n + 1))
		}
	}
}

// Values of `tmap` for the names `tps`.
func xaGtypTmapVals(tps any, tmap any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		h := xaAvlGet(alHead(tps), tmap)
		return xaGtypTmapVals(
			alTail(tps),
			tmap,
			func() any { if (h == nil) { return acc }; return alCons(alTail(h), acc) }(),
		)
	}
}

// Re-records the generic references `refs` a `let`-polymorphic binding kept for one use of it, renaming their
// instantiation variables through `uvmap` to the use's fresh copies.
func xaGtypEffRemapRefs(refs any, uvmap any, subst any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		r := alHead(refs)
		tps := nth(1, r)
		ntmap := xaGtypEffRemapTmap(tps, nth(2, r), uvmap, subst, nil)
		return xaGtypEffRemapRefs(alTail(refs), uvmap, subst, alCons([]any{nth(0, r), tps, ntmap}, acc))
	}
}

// Renames each type parameter's binding in `tmap` through `uvmap` (keys are printed variable ids) at any depth
// (`xa-gtyp-uv-rename`): `(sneak (list x) z)` in a `let`-polymorphic lambda binds `A` to `("g" "list" (x))`, whose
// `x` must become the use's fresh copy too, or the use's bindings never reach the re-check.
func xaGtypEffRemapTmap(tps any, tmap any, uvmap any, subst any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		k := alHead(tps)
		h := xaAvlGet(k, tmap)
		nv := func() any { if (h == nil) { return nil }; return xaGtypUvRename(alTail(h), uvmap, subst) }()
		return xaGtypEffRemapTmap(alTail(tps), tmap, uvmap, subst, xaAvlPut(k, nv, acc))
	}
}

// Type `t0`, resolved under `subst`, with every unbound unification variable that `uvmap` renames (keys are printed
// variable ids) replaced by its copy wherever it occurs: the renamings are added to `subst` as bindings of the old
// variables (`xa-gtyp-uv-ren-subst`), which `xa-gtyp-resolve-eval` then substitutes through every constructor.
func xaGtypUvRename(t0 any, uvmap any, subst any) any {
	if (t0 == nil) {
		return nil
	} else {
		return xaGtypResolveEval(t0, xaGtypUvRenSubst([]any{t0}, uvmap, subst, subst, 0), nil)
	}
}

// `ren` (initially `subst`) extended with a binding of each unbound variable reachable from the terms of `stk`
// under `subst` that `uvmap` renames, to its copy (bounded by 4x `xa-gtyp-size-lim` visited nodes).
func xaGtypUvRenSubst(stk any, uvmap any, subst any, ren any, n any) any {
	if (stk == nil) {
		return ren
	} else {
		_c := xaGtypSizeChk(n, (4 * xaGtypSizeLim()))
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (pairp(t0) == nil) {
			return xaGtypUvRenSubst(rem, uvmap, subst, ren, (n + 1))
		} else if alEqual(alHead(t0), "uv") {
			uh := xaAvlGet(alStr(nth(1, t0)), uvmap)
			return xaGtypUvRenSubst(
				rem,
				uvmap,
				subst,
				func() any { if (uh == nil) { return ren }; return xaAvlPut(xaGtypUvKey(nth(1, t0)), alTail(uh), ren) }(),
				(n + 1),
			)
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			lits := xaNthSafe(3, t0)
			return xaGtypUvRenSubst(
				xaRevPrepend(
					nth(2, t0),
					func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				),
				uvmap,
				subst,
				ren,
				(n + 1),
			)
		} else if alEqual(alHead(t0), "fn") {
			return xaGtypUvRenSubst(alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)), uvmap, subst, ren, (n + 1))
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			return xaGtypUvRenSubst(
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				uvmap,
				subst,
				ren,
				(n + 1),
			)
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypUvRenSubst(xaRevPrepend(nth(1, t0), rem), uvmap, subst, ren, (n + 1))
		} else if alEqual(alHead(t0), "?") {
			return xaGtypUvRenSubst(alCons(nth(1, t0), rem), uvmap, subst, ren, (n + 1))
		} else if alEqual(alHead(t0), "u") {
			return xaGtypUvRenSubst(alCons(nth(1, t0), alCons(nth(2, t0), rem)), uvmap, subst, ren, (n + 1))
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypUvRenSubst(alCons(nth(2, t0), rem), uvmap, subst, ren, (n + 1))
		} else {
			return xaGtypUvRenSubst(rem, uvmap, subst, ren, (n + 1))
		}
	}
}

// Pushes `(src . target_i)` pairs for every expected slot in `ys`, so one actual element type is checked
// against each slot of a wider expected tuple (`(vec T N)` widening to an N-slot tuple).
func xaGtypPushOneToAll(src any, ys any, stk any) any {
	if (ys == nil) {
		return stk
	} else {
		return xaGtypPushOneToAll(src, alTail(ys), alCons(alCons(src, alHead(ys)), stk))
	}
}

// Pushes `(elem_i . target)` pairs for every element of `xs` onto constraint stack `stk` (used for tuple-to-vec checks).
func xaGtypPushAllToOne(xs any, target any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaGtypPushAllToOne(alTail(xs), target, alCons(alCons(alHead(xs), target), stk))
	}
}

// Recognizes a rigid type parameter proven to be a vector in the current branch.
func xaGtypVecTpP(tp any) any {
	return (pairp(tp) && alEqual(alHead(tp), "tp") && alEqual(xaNthSafe(2, tp), "vec"))
}

// Tests if a type requires only the outer vector kind and makes no claim about its elements.
func xaGtypVecAnyP(tp any, subst any) any {
	return (alEqual(tp, "vec") ||
		(pairp(tp) &&
			alEqual(alHead(tp), "g") &&
			alEqual(nth(1, tp), "vec") &&
			(xaGtypDeref(alHead(nth(2, tp)), subst) == nil)))
}

// Reports whether a type term contains any flow-refined rigid parameter `("tp" name "vec")` or a
// heterogeneous list type that records its element types.
func xaGtypHasVecTpP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := alHead(stk)
		rem := alTail(stk)
		if (!pairp(t0)) {
			return xaGtypHasVecTpP(rem)
		} else if alTruthy(xaGtypVecTpP(t0)) {
			return true
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			s1 := xaRevPrepend(nth(2, t0), rem)
			lits := xaNthSafe(3, t0)
			s2 := func() any { if pairp(lits) { return xaRevPrepend(lits, s1) }; return s1 }()
			return xaGtypHasVecTpP(s2)
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			if (pairp(lits) == nil) {
				return xaGtypHasVecTpP(rem)
			} else if alEqual(nth(1, t0), "list") {
				return true
			} else {
				return xaGtypHasVecTpP(xaRevPrepend(lits, rem))
			}
		} else if alEqual(alHead(t0), "values") {
			return xaGtypHasVecTpP(xaRevPrepend(nth(1, t0), rem))
		} else if alEqual(alHead(t0), "or") {
			return xaGtypHasVecTpP(xaRevPrepend(nth(1, t0), rem))
		} else if alEqual(alHead(t0), "?") {
			return xaGtypHasVecTpP(alCons(nth(1, t0), rem))
		} else if alEqual(alHead(t0), "fn") {
			return xaGtypHasVecTpP(alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)))
		} else if alEqual(alHead(t0), "u") {
			return xaGtypHasVecTpP(alCons(nth(1, t0), alCons(nth(2, t0), rem)))
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypHasVecTpP(alCons(nth(2, t0), rem))
		} else {
			return xaGtypHasVecTpP(rem)
		}
	}
}

// Explicit-stack worker replacing every `("tp" name "vec")` with `("tp" name)` inside a compound type term and
// dropping the recorded element types of heterogeneous lists, preserving `"fn"` effect annotations, `"?"` /
// `"values"` flags, and `"g"` / `"h"` vector literal slot lists.
func xaGtypStripVecTpEv(t0 any, kstk any) any {
	if (!pairp(t0)) {
		return xaGtypStripVecTpCont(t0, kstk)
	} else if alTruthy(xaGtypVecTpP(t0)) {
		return xaGtypStripVecTpCont([]any{"tp", nth(1, t0)}, kstk)
	} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
		as := nth(2, t0)
		lits := xaNthSafe(3, t0)
		if (as == nil) {
			if pairp(lits) {
				return xaGtypStripVecTpEv(
					alHead(lits),
					alCons([]any{7, alHead(t0), nth(1, t0), nil, nil, alTail(lits)}, kstk),
				)
			} else {
				return xaGtypStripVecTpCont(t0, kstk)
			}
		} else {
			return xaGtypStripVecTpEv(
				alHead(as),
				alCons([]any{0, alHead(t0), nth(1, t0), nil, alTail(as), lits}, kstk),
			)
		}
	} else if (alEqual(alHead(t0), "h") && alEqual(nth(1, t0), "list")) {
		return xaGtypStripVecTpCont([]any{"h", "list"}, kstk)
	} else if (alEqual(alHead(t0), "h") && pairp(xaNthSafe(2, t0))) {
		lits := nth(2, t0)
		return xaGtypStripVecTpEv(alHead(lits), alCons([]any{8, nth(1, t0), nil, alTail(lits)}, kstk))
	} else if (alEqual(alHead(t0), "values") && pairp(nth(1, t0))) {
		ts := nth(1, t0)
		expl := xaNthSafe(2, t0)
		return xaGtypStripVecTpEv(alHead(ts), alCons([]any{5, nil, alTail(ts), expl}, kstk))
	} else if alTruthy(xaGtypOrP(t0)) {
		ms := nth(1, t0)
		return xaGtypStripVecTpEv(alHead(ms), alCons([]any{9, nil, alTail(ms)}, kstk))
	} else if alEqual(alHead(t0), "?") {
		return xaGtypStripVecTpEv(nth(1, t0), alCons([]any{6, xaNthSafe(2, t0)}, kstk))
	} else if alEqual(alHead(t0), "fn") {
		ps := nth(1, t0)
		rt := nth(2, t0)
		feff := xaGtypFnEff(t0)
		if (ps == nil) {
			return xaGtypStripVecTpEv(rt, alCons([]any{2, nil, feff}, kstk))
		} else {
			return xaGtypStripVecTpEv(alHead(ps), alCons([]any{1, nil, alTail(ps), rt, feff}, kstk))
		}
	} else if alEqual(alHead(t0), "u") {
		return xaGtypStripVecTpEv(nth(1, t0), alCons([]any{3, nth(2, t0)}, kstk))
	} else if alEqual(alHead(t0), "vn") {
		return xaGtypStripVecTpEv(
			nth(2, t0),
			alCons([]any{10, nth(1, t0), nth(3, t0), xaNthSafe(4, t0)}, kstk),
		)
	} else {
		return xaGtypStripVecTpCont(t0, kstk)
	}
}

// Continuation dispatcher for `xa-gtyp-strip-vec-tp-ev`.
func xaGtypStripVecTpCont(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(3, fr))
			rest := nth(4, fr)
			lits := nth(5, fr)
			if (rest == nil) {
				rargs := reverse(ndone)
				if pairp(lits) {
					return xaGtypStripVecTpEv(
						alHead(lits),
						alCons([]any{7, nth(1, fr), nth(2, fr), rargs, nil, alTail(lits)}, rem),
					)
				} else if (!(lits == nil)) {
					return xaGtypStripVecTpCont([]any{nth(1, fr), nth(2, fr), rargs, lits}, rem)
				} else {
					return xaGtypStripVecTpCont([]any{nth(1, fr), nth(2, fr), rargs}, rem)
				}
			} else {
				return xaGtypStripVecTpEv(
					alHead(rest),
					alCons([]any{0, nth(1, fr), nth(2, fr), ndone, alTail(rest), lits}, rem),
				)
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(1, fr))
			rest := nth(2, fr)
			if (rest == nil) {
				return xaGtypStripVecTpEv(nth(3, fr), alCons([]any{2, reverse(ndone), nth(4, fr)}, rem))
			} else {
				return xaGtypStripVecTpEv(
					alHead(rest),
					alCons([]any{1, ndone, alTail(rest), nth(3, fr), nth(4, fr)}, rem),
				)
			}
		} else if alEqual(kind, 2) {
			return xaGtypStripVecTpCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), rem)
		} else if alEqual(kind, 3) {
			return xaGtypStripVecTpEv(nth(1, fr), alCons([]any{4, val}, rem))
		} else if alEqual(kind, 4) {
			return xaGtypStripVecTpCont([]any{"u", nth(1, fr), val}, rem)
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			rest := nth(2, fr)
			expl := nth(3, fr)
			if (rest == nil) {
				return xaGtypStripVecTpCont(
					func() any { if alTruthy(expl) { return []any{"values", reverse(ndone), true} }; return []any{"values", reverse(ndone)} }(),
					rem,
				)
			} else {
				return xaGtypStripVecTpEv(alHead(rest), alCons([]any{5, ndone, alTail(rest), expl}, rem))
			}
		} else if alEqual(kind, 6) {
			return xaGtypStripVecTpCont(xaGtypMkOptK(val, nth(1, fr)), rem)
		} else if alEqual(kind, 7) {
			ndone := alCons(val, nth(4, fr))
			rest := nth(5, fr)
			if (rest == nil) {
				return xaGtypStripVecTpCont([]any{nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)}, rem)
			} else {
				return xaGtypStripVecTpEv(
					alHead(rest),
					alCons([]any{7, nth(1, fr), nth(2, fr), nth(3, fr), ndone, alTail(rest)}, rem),
				)
			}
		} else if alEqual(kind, 9) {
			ndone := alCons(val, nth(1, fr))
			rest := nth(2, fr)
			if (rest == nil) {
				return xaGtypStripVecTpCont(xaGtypMkOr(reverse(ndone)), rem)
			} else {
				return xaGtypStripVecTpEv(alHead(rest), alCons([]any{9, ndone, alTail(rest)}, rem))
			}
		} else if alEqual(kind, 10) {
			return xaGtypStripVecTpCont(xaGtypMkVnK(nth(1, fr), val, nth(2, fr), nth(3, fr)), rem)
		} else {
			ndone := alCons(val, nth(2, fr))
			rest := nth(3, fr)
			if (rest == nil) {
				return xaGtypStripVecTpCont([]any{"h", nth(1, fr), reverse(ndone)}, rem)
			} else {
				return xaGtypStripVecTpEv(alHead(rest), alCons([]any{8, nth(1, fr), ndone, alTail(rest)}, rem))
			}
		}
	}
}

// Strips flow-sensitive `"vec"` refinements from rigid `"tp"` parameters before storing into `subst` or containers,
// together with the element types a heterogeneous list literal records: a type variable or container slot
// may later hold other lists, which those element types would not cover.
func xaGtypStripVecTp(tp any) any {
	if (!pairp(tp)) {
		return tp
	} else if (alEqual(alHead(tp), "h") && alEqual(nth(1, tp), "list")) {
		if (alTail(alTail(tp)) == nil) {
			return tp
		} else {
			return []any{"h", "list"}
		}
	} else if alTruthy(xaGtypVecTpP(tp)) {
		return []any{"tp", nth(1, tp)}
	} else if alTruthy(xaGtypHasVecTpP([]any{tp})) {
		return xaGtypStripVecTpEv(tp, nil)
	} else {
		return tp
	}
}

// Unifies a length-indexed vector term against its partner, enforcing the one-way widening of the feature:
// `(vec T N)` flows into `(vec T)` / `vec` / an N-element tuple (and a packed `(f64-vec N)` into `f64-vec`),
// an exactly N-element vector literal flows into `(vec T N)`, and every other pairing (reverse widening or a
// mismatched length) is rejected so a length index is never invented or silently dropped.
func xaGtypUnifyVn(t1 any, t2 any, rem any, subst any, n any) any {
	if (alTruthy(xaGtypVnP(t1)) && alTruthy(xaGtypVnP(t2))) {
		if (alEqual(nth(1, t1), nth(1, t2)) && alEqual(nth(3, t1), nth(3, t2))) {
			if alTruthy(xaGtypCovArgOkP(nth(2, t1), nth(2, t2), subst)) {
				return xaGtypUnifyLoopN(alCons(alCons(nth(2, t1), nth(2, t2)), rem), subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else {
			return alCons(nil, subst)
		}
	} else if alTruthy(xaGtypVnP(t1)) {
		if alEqual(t2, nth(1, t1)) {
			return xaGtypUnifyLoopN(rem, subst, n)
		} else if (alEqual(nth(1, t1), "vec") &&
			pairp(t2) &&
			alEqual(alHead(t2), "g") &&
			alEqual(nth(1, t2), "vec") &&
			alEqual(xaListLen(nth(2, t2)), 1)) {
			if alTruthy(xaGtypCovArgOkP(nth(2, t1), alHead(nth(2, t2)), subst)) {
				return xaGtypUnifyLoopN(alCons(alCons(nth(2, t1), alHead(nth(2, t2))), rem), subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if (alEqual(nth(1, t1), "vec") &&
			pairp(t2) &&
			alEqual(alHead(t2), "g") &&
			alEqual(nth(1, t2), "tuple") &&
			alEqual(xaListLen(nth(2, t2)), nth(3, t1))) {
			return xaGtypUnifyLoopN(xaGtypPushOneToAll(nth(2, t1), nth(2, t2), rem), subst, n)
		} else {
			return alCons(nil, subst)
		}
	} else if (alEqual(nth(1, t2), "vec") == nil) {
		return alCons(nil, subst)
	} else if (pairp(t1) &&
		alEqual(alHead(t1), "h") &&
		alEqual(nth(1, t1), "vec") &&
		alEqual(xaListLen(xaNthSafe(2, t1)), nth(3, t2))) {
		return xaGtypUnifyLoopN(xaGtypPushAllToOne(xaNthSafe(2, t1), nth(2, t2), rem), subst, n)
	} else if (pairp(t1) &&
		alEqual(alHead(t1), "g") &&
		alEqual(nth(1, t1), "tuple") &&
		alEqual(xaListLen(nth(2, t1)), nth(3, t2))) {
		return xaGtypUnifyLoopN(xaGtypPushAllToOne(nth(2, t1), nth(2, t2), rem), subst, n)
	} else if (pairp(t1) &&
		alEqual(alHead(t1), "g") &&
		alEqual(nth(1, t1), "vec") &&
		alEqual(xaListLen(nth(2, t1)), 1) &&
		alEqual(xaGtypVecLitLen(t1), nth(3, t2))) {
		if alTruthy(xaGtypCovArgOkP(alHead(nth(2, t1)), nth(2, t2), subst)) {
			return xaGtypUnifyLoopN(alCons(alCons(alHead(nth(2, t1)), nth(2, t2)), rem), subst, n)
		} else {
			return alCons(nil, subst)
		}
	} else {
		return alCons(nil, subst)
	}
}

// Statically known element count of an inferred `(vec ...)` literal term (`'empty` marks the zero-element
// literal), or `nil` when the term carries no literal element list.
func xaGtypVecLitLen(t0 any) any {
	lits := xaNthSafe(3, t0)
	if pairp(lits) {
		return xaListLen(lits)
	} else if alEq(lits, alSym("empty")) {
		return 0
	} else {
		return nil
	}
}

// Explicit-stack HM + gradual + subtyping unifier (`car` = actual, `cdr` = expected) supporting `any`, `"nil"`,
// nullable `"?"`, `"values"`, `"tuple"`, `"future"`, `"fn"` sub-effecting, `"uv"`, `"tp"`, structs, and `"h"`.
func xaGtypUnifyLoop(stk any, subst any) any {
	return xaGtypUnifyLoopN(stk, subst, 0)
}

// Worker of `xa-gtyp-unify-loop` threading the processed-pair count `n` (bounded by 4x `xa-gtyp-size-lim`); a uv
// unified with a heterogeneous slot `"__het__"` binds to `any`, so the marker never escapes as a type. Gradual
// `any`, bare `fn` and bare container names stay compatible with everything except a definite effect claim. A bound
// uv whose binding has a bottom slot is rebound once a pair puts a type against that slot (`xa-gtyp-bot-rebind-p`), and
// a heterogeneous vector literal type's recorded slots take in only matching slots (`xa-gtyp-unify-het-slots`).
func xaGtypUnifyLoopN(stk any, subst any, n0 any) any {
	if (stk == nil) {
		return alCons(true, subst)
	} else {
		pr := alHead(stk)
		rem := alTail(stk)
		n := (n0 + 1)
		_c := xaGtypSizeChk(n, (4 * xaGtypSizeLim()))
		t1 := xaGtypDeref(alHead(pr), subst)
		t2 := xaGtypDeref(alTail(pr), subst)
		if alEq(t1, alSym("xa-gtyp-inv-recheck")) {
			if alTruthy(xaGtypInvArgsClaimOkP(nth(0, t2), nth(1, t2), nth(2, t2), nth(3, t2), subst)) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if alEq(t1, alSym("xa-gtyp-bot-rebind")) {
			key := xaGtypUvKey(nth(1, t2))
			nb := xaGtypResolveEval(xaGtypBotNarrow(nth(2, t2), nth(3, t2), subst), subst, nil)
			s1 := xaAvlPut(key, nb, subst)
			return xaGtypUnifyLoopN(
				rem,
				func() any { if alTruthy(xaGtypHasBotP(nb, s1)) { return xaGtypRigidMark(key, s1) }; return s1 }(),
				n,
			)
		} else if ((!(alEqual(t1, "__err__"))) &&
			(!(pairp(t1) && alEqual(alHead(t1), "uv"))) &&
			(!(xaGtypFlexBotKey(alTail(pr), subst) == nil)) &&
			(xaGtypOccursP(nth(1, xaGtypUvChainEnd(alTail(pr), subst)), []any{t1}, subst) == nil)) {
			key := xaGtypFlexBotKey(alTail(pr), subst)
			nb := xaGtypResolveEval(xaGtypBotFill(t1, t2, subst), subst, nil)
			return xaGtypUnifyLoopN(alCons(alCons(t1, nb), rem), xaAvlPut(key, nb, subst), n)
		} else if (pairp(alTail(pr)) &&
			alEqual(alHead(alTail(pr)), "uv") &&
			alTruthy(xaGtypRigidRawP(alTail(pr), subst)) &&
			alTruthy(xaGtypBotSinkBadP(t1, t2, subst))) {
			return alCons(nil, subst)
		} else if alTruthy(xaGtypBotRebindP(alHead(pr), t2, t1, subst)) {
			return xaGtypUnifyLoopN(alCons(alCons(t1, t2), xaGtypBotRebindPush(pr, t1, t2, subst, rem)), subst, n)
		} else if alEq(t1, alSym("xa-gtyp-eff-cov")) {
			return xaGtypUnifyEffCov(t2, rem, subst, n)
		} else if ((t1 == nil) &&
			(!(t2 == nil)) &&
			(!(pairp(t2) && alEqual(alHead(t2), "eff"))) &&
			alTruthy(xaGtypEffCastBadP(t2, xaGtypAbsorbUnkDeep(alTail(pr), subst)))) {
			return alCons(nil, subst)
		} else if ((t2 == nil) &&
			pairp(t1) &&
			alEqual(alHead(t1), "eff") &&
			(xaGtypEvarsHasEuvP(nth(2, t1)) == nil)) {
			return alCons(nil, subst)
		} else if ((t2 == nil) && alTruthy(xaGtypEffClaimNegP(t1, subst))) {
			return alCons(nil, subst)
		} else if ((t1 == nil) && pairp(t2) && (!(alEqual(alHead(t2), "eff")))) {
			return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(alTail(pr), subst), n)
		} else if (alEqual(t2, "__err__") && pairp(t1) && alEqual(alHead(t1), "uv")) {
			return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1, t1)), "__err__", subst), n)
		} else if ((t1 == nil) || (t2 == nil) || alEqual(t1, "__err__") || alEqual(t2, "__err__")) {
			return xaGtypUnifyLoopN(rem, subst, n)
		} else if (pairp(t1) && alEqual(alHead(t1), "uv")) {
			if (pairp(t2) && alEqual(alHead(t2), "uv") && alEqual(nth(1, t1), nth(1, t2))) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else if alEqual(t2, "__het__") {
				return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1, t1)), nil, subst), n)
			} else if alTruthy(xaGtypOccursP(nth(1, t1), []any{t2}, subst)) {
				return alCons(nil, subst)
			} else {
				s1 := xaAvlPut(xaGtypUvKey(nth(1, t1)), xaGtypStripVecTp(t2), subst)
				return xaGtypUnifyLoopN(
					rem,
					func() any { if alTruthy(xaGtypHasBotP(t2, subst)) { return xaGtypRigidMark(xaGtypUvKey(nth(1, t1)), s1) }; return s1 }(),
					n,
				)
			}
		} else if (pairp(t2) && alEqual(alHead(t2), "uv")) {
			if alEqual(t1, "__het__") {
				return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1, t2)), nil, subst), n)
			} else if alTruthy(xaGtypOccursP(nth(1, t2), []any{t1}, subst)) {
				return alCons(nil, subst)
			} else {
				return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1, t2)), xaGtypStripVecTp(t1), subst), n)
			}
		} else if alEqual(t1, "nil") {
			if (alEqual(t2, "nil") || alEqual(t2, "bool") || alEqual(t2, "list")) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else if (pairp(t2) && alEqual(alHead(t2), "?")) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else if (pairp(t2) &&
				(alEqual(alHead(t2), "g") || alEqual(alHead(t2), "h")) &&
				alEqual(nth(1, t2), "list")) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else if (pairp(t2) && alEqual(alHead(t2), "u")) {
				return xaGtypUnifyLoopN(alCons(alCons(t1, nth(1, t2)), alCons(alCons(t1, nth(2, t2)), rem)), subst, n)
			} else if alTruthy(xaGtypOrP(t2)) {
				if alTruthy(xaGtypOrNilOkP(nth(1, t2))) {
					return xaGtypUnifyLoopN(rem, subst, n)
				} else {
					return alCons(nil, subst)
				}
			} else {
				return alCons(nil, subst)
			}
		} else if alEqual(t2, "nil") {
			return alCons(nil, subst)
		} else if (pairp(t2) && alEqual(alHead(t2), "?")) {
			if (pairp(t1) && alEqual(alHead(t1), "?")) {
				return xaGtypUnifyLoopN(alCons(alCons(nth(1, t1), nth(1, t2)), rem), subst, n)
			} else {
				return xaGtypUnifyLoopN(alCons(alCons(t1, nth(1, t2)), rem), subst, n)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "?")) {
			return alCons(nil, subst)
		} else if alTruthy(xaGtypOrP(t1)) {
			if alTruthy(xaGtypOrP(t2)) {
				r := xaGtypUnifyOrAll(nth(1, t1), nth(1, t2), subst, n)
				if alTruthy(alHead(r)) {
					return xaGtypUnifyLoopN(rem, alTail(r), n)
				} else {
					return alCons(nil, subst)
				}
			} else {
				r := xaGtypUnifyOrEvery(nth(1, t1), t2, subst, n)
				if alTruthy(alHead(r)) {
					return xaGtypUnifyLoopN(rem, alTail(r), n)
				} else {
					return alCons(nil, subst)
				}
			}
		} else if alTruthy(xaGtypOrP(t2)) {
			r := xaGtypUnifyOrSome(t1, nth(1, t2), subst, n)
			if alTruthy(alHead(r)) {
				return xaGtypUnifyLoopN(rem, alTail(r), n)
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "eff") && pairp(t2) && alEqual(alHead(t2), "eff")) {
			if (alTruthy(xaGtypEffSubP(t1, t2)) && alTruthy(xaGtypEffSubP(t2, t1))) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if ((pairp(t1) && alEqual(alHead(t1), "eff")) || (pairp(t2) && alEqual(alHead(t2), "eff"))) {
			return alCons(nil, subst)
		} else if (alTruthy(xaGtypVnP(t1)) || alTruthy(xaGtypVnP(t2))) {
			r := xaGtypUnifyVn(t1, t2, rem, subst, n)
			if alTruthy(alHead(r)) {
				return r
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "values") && pairp(t2) && alEqual(alHead(t2), "values")) {
			if alEqual(xaListLen(nth(1, t1)), xaListLen(nth(1, t2))) {
				return xaGtypUnifyLoopN(xaGtypPushPairs(nth(1, t1), nth(1, t2), rem), subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if ((pairp(t1) && alEqual(alHead(t1), "values")) || (pairp(t2) && alEqual(alHead(t2), "values"))) {
			return alCons(nil, subst)
		} else if (stringp(t1) && stringp(t2)) {
			if alEqual(t1, t2) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else if alTruthy(xaGtypNumWidenOkP(t1, t2)) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else if (alEqual(t1, "vec") && alTruthy(xaTypIsStructP(t2)) && alTruthy(xaGtypNomClaimP(t2, subst))) {
				return alCons(nil, subst)
			} else if ((alTruthy(xaTypIsStructP(t1)) && alEqual(t2, "vec")) ||
				(alTruthy(xaTypIsStructP(t2)) && alEqual(t1, "vec")) ||
				(alEqual(t1, "list") && alEqual(t2, "pair")) ||
				(alEqual(t1, "pair") && alEqual(t2, "list"))) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "h") && pairp(t2) && alEqual(alHead(t2), "h")) {
			if (alEqual(nth(1, t1), nth(1, t2)) == nil) {
				return alCons(nil, subst)
			} else if alTruthy(xaGtypHetVecSlotsP(t2)) {
				return xaGtypUnifyHetSlots(xaNthSafe(2, t1), t2, rem, subst, n)
			} else if (xaGtypHetListElemsP(t2) == nil) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else if alTruthy(xaGtypHetListElemsP(t1)) {
				r := xaGtypUnifyOrAll(nth(2, t1), nth(2, t2), subst, n)
				if alTruthy(alHead(r)) {
					return xaGtypUnifyLoopN(rem, alTail(r), n)
				} else {
					return alCons(nil, subst)
				}
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "h") && stringp(t2)) {
			if alTruthy(xaGtypHetCompatStrP(t1, t2)) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if (stringp(t1) && pairp(t2) && alEqual(alHead(t2), "h")) {
			if (xaGtypHetCompatStrP(t2, t1) == nil) {
				return alCons(nil, subst)
			} else if alTruthy(xaGtypHetVecSlotsP(t2)) {
				return xaGtypUnifyHetSlots(nil, t2, rem, subst, n)
			} else {
				return xaGtypUnifyLoopN(rem, subst, n)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "h") && pairp(t2) && alEqual(alHead(t2), "g")) {
			if (alEqual(nth(1, t1), "vec") && alEqual(nth(1, t2), "tuple")) {
				lits := xaNthSafe(2, t1)
				es := nth(2, t2)
				if (pairp(lits) && alEqual(xaListLen(lits), xaListLen(es))) {
					return xaGtypUnifyLoopN(xaGtypPushPairs(lits, es, rem), subst, n)
				} else {
					return alCons(nil, subst)
				}
			} else if alTruthy(xaGtypHetOrElemP(t1, t2, subst)) {
				return xaGtypUnifyLoopN(xaGtypPushAllToOne(nth(2, t1), alHead(nth(2, t2)), rem), subst, n)
			} else if alTruthy(xaGtypHetCompatGP(t1, t2, subst)) {
				if pairp(xaNthSafe(3, t2)) {
					return xaGtypUnifyLitSlots(xaNthSafe(2, t1), nth(3, t2), t2, rem, subst, n)
				} else {
					return xaGtypUnifyLoopN(rem, subst, n)
				}
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "g") && pairp(t2) && alEqual(alHead(t2), "h")) {
			if (xaGtypHetCompatGP(t2, t1, subst) == nil) {
				return alCons(nil, subst)
			} else if alTruthy(xaGtypHetVecSlotsP(t2)) {
				return xaGtypUnifyHetSlots(xaNthSafe(3, t1), t2, rem, subst, n)
			} else {
				return xaGtypUnifyLoopN(rem, subst, n)
			}
		} else if (pairp(t1) && (alEqual(alHead(t1), "g") || alEqual(alHead(t1), "m")) && stringp(t2)) {
			if alTruthy(xaGtypGradualCompatP(t1, t2)) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if (stringp(t1) && pairp(t2) && (alEqual(alHead(t2), "g") || alEqual(alHead(t2), "m"))) {
			if (alTruthy(xaGtypGradualCompatP(t2, t1)) && (xaGtypEffCastBadP(t2, subst) == nil)) {
				return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n)
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "u")) {
			return xaGtypUnifyLoopN(alCons(alCons(nth(1, t1), t2), alCons(alCons(nth(2, t1), t2), rem)), subst, n)
		} else if (pairp(t2) && alEqual(alHead(t2), "u")) {
			return xaGtypUnifyLoopN(alCons(alCons(t1, nth(1, t2)), alCons(alCons(t1, nth(2, t2)), rem)), subst, n)
		} else if (pairp(t1) && alEqual(alHead(t1), "fn") && alEqual(t2, "fn")) {
			if alTruthy(xaGtypEffClaimNegP(t1, subst)) {
				return alCons(nil, subst)
			} else {
				return xaGtypUnifyLoopN(rem, subst, n)
			}
		} else if (alEqual(t1, "fn") && pairp(t2) && alEqual(alHead(t2), "fn")) {
			if alTruthy(xaGtypEffCastBadP(t2, subst)) {
				return alCons(nil, subst)
			} else {
				return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n)
			}
		} else if (pairp(t1) && alEqual(alHead(t1), "fn") && pairp(t2) && alEqual(alHead(t2), "fn")) {
			if (alEqual(xaListLen(nth(1, t1)), xaListLen(nth(1, t2))) &&
				alTruthy(xaGtypEffSubP(xaGtypFnEff(t1), xaGtypFnEff(t2))) &&
				(xaGtypBotSinksBadP(nth(1, t2), nth(1, t1), subst) == nil)) {
				return xaGtypUnifyLoopN(
					alCons(alCons(nth(2, t1), nth(2, t2)), xaGtypPushPairs(nth(1, t2), nth(1, t1), rem)),
					subst,
					n,
				)
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) && pairp(t2) && alEqual(alHead(t1), "tp") && alEqual(alHead(t2), "tp")) {
			if alEqual(nth(1, t1), nth(1, t2)) {
				return xaGtypUnifyLoopN(rem, subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(t1) &&
			pairp(t2) &&
			(alEqual(alHead(t1), "g") || alEqual(alHead(t1), "m")) &&
			(alEqual(alHead(t2), "g") || alEqual(alHead(t2), "m"))) {
			if (alEqual(nth(1, t1), nth(1, t2)) && alEqual(xaListLen(nth(2, t1)), xaListLen(nth(2, t2)))) {
				mode := xaGtypInvMode(nth(1, t1))
				if alTruthy(xaGtypInvArgsClaimOkP(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst)) {
					if pairp(xaNthSafe(3, t2)) {
						return xaGtypUnifyLitSlots(
							xaNthSafe(3, t1),
							nth(3, t2),
							t2,
							xaGtypPushGArgs(
								nth(1, t1),
								mode,
								nth(2, t1),
								nth(2, t2),
								subst,
								0,
								xaGtypInvRecheckPush(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, rem),
							),
							subst,
							n,
						)
					} else {
						return xaGtypUnifyLoopN(
							xaGtypPushGArgs(
								nth(1, t1),
								mode,
								nth(2, t1),
								nth(2, t2),
								subst,
								0,
								xaGtypInvRecheckPush(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, rem),
							),
							subst,
							n,
						)
					}
				} else {
					return alCons(nil, subst)
				}
			} else if (alEqual(nth(1, t1), "vec") && alEqual(nth(1, t2), "tuple")) {
				lits := xaNthSafe(3, t1)
				es := nth(2, t2)
				if (pairp(lits) && alEqual(xaListLen(lits), xaListLen(es))) {
					return xaGtypUnifyLoopN(xaGtypPushPairs(lits, es, rem), subst, n)
				} else {
					return alCons(nil, subst)
				}
			} else if (alEqual(nth(1, t1), "tuple") &&
				alEqual(nth(1, t2), "vec") &&
				alEqual(xaListLen(nth(2, t2)), 1)) {
				return xaGtypUnifyLoopN(xaGtypPushAllToOne(nth(2, t1), alHead(nth(2, t2)), rem), subst, n)
			} else if (alEqual(nth(1, t1), "list") &&
				alEqual(xaListLen(nth(2, t1)), 1) &&
				alEqual(nth(1, t2), "pair") &&
				alEqual(xaListLen(nth(2, t2)), 2)) {
				return xaGtypUnifyLoopN(
					alCons(alCons(nth(0, nth(2, t1)), nth(0, nth(2, t2))), alCons(alCons(t1, nth(1, nth(2, t2))), rem)),
					subst,
					n,
				)
			} else if (alEqual(nth(1, t2), "list") &&
				alEqual(xaListLen(nth(2, t2)), 1) &&
				alEqual(nth(1, t1), "pair") &&
				alEqual(xaListLen(nth(2, t1)), 2)) {
				return xaGtypUnifyLoopN(
					alCons(alCons(nth(0, nth(2, t1)), nth(0, nth(2, t2))), alCons(alCons(nth(1, nth(2, t1)), t2), rem)),
					subst,
					n,
				)
			} else {
				return alCons(nil, subst)
			}
		} else {
			return alCons(nil, subst)
		}
	}
}

// Wave-T11 covariant-effect arm of `xa-gtyp-unify-loop-n`: a definite effect pair passes when the actual set is a
// subset of the expected one, and anything else falls back to the invariant unify path.
func xaGtypUnifyEffCov(t2 any, rem any, subst any, n any) any {
	ea := xaGtypDeref(alHead(t2), subst)
	eb := xaGtypDeref(alTail(t2), subst)
	if (pairp(ea) && alEqual(alHead(ea), "eff") && pairp(eb) && alEqual(alHead(eb), "eff")) {
		if alTruthy(xaGtypEffSubP(ea, eb)) {
			return xaGtypUnifyLoopN(rem, subst, n)
		} else {
			return alCons(nil, subst)
		}
	} else {
		return xaGtypUnifyLoopN(alCons(alCons(ea, eb), rem), subst, n)
	}
}

// Unifies an actual vector whose literal slot types are `ls1` (nil when unknown) against the heterogeneous vector
// literal type `t2`, whose recorded slots a tuple check reads as exact claims: equal-length slots pair up, other
// recorded slots fail, and unknown slots pass only when no slot of `t2` makes a definite effect claim
// (`xa-gtyp-eff-cast-bad-p`), binding `t2`'s open variables to `any` like any other unknown actual.
func xaGtypUnifyHetSlots(ls1 any, t2 any, rem any, subst any, n any) any {
	if (pairp(ls1) && alEqual(xaListLen(ls1), xaListLen(nth(2, t2)))) {
		return xaGtypUnifyLoopN(xaGtypPushPairs(ls1, nth(2, t2), rem), subst, n)
	} else if pairp(ls1) {
		return alCons(nil, subst)
	} else if alTruthy(xaGtypEffCastBadP(t2, subst)) {
		return alCons(nil, subst)
	} else {
		return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n)
	}
}

// Unifies the recorded literal slot types `ls1` of an actual vector (nil when unknown) against the recorded slots `ls2`
// of an expected `("g" "vec" (E) ls2)` term `t2` (exact per-slot claims a tuple check reads): equal-length slots pair
// up, other recorded slots fail, and unknown slots pass only when no slot makes a claim (`xa-gtyp-claim-bot-p`).
func xaGtypUnifyLitSlots(ls1 any, ls2 any, t2 any, rem any, subst any, n any) any {
	if (pairp(ls1) && alEqual(xaListLen(ls1), xaListLen(ls2))) {
		return xaGtypUnifyLoopN(xaGtypPushPairs(ls1, ls2, rem), subst, n)
	} else if pairp(ls1) {
		return alCons(nil, subst)
	} else if alTruthy(xaGtypClaimBotP(ls2, subst)) {
		return alCons(nil, subst)
	} else {
		return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n)
	}
}

// True when the raw term `r` is a bound unification variable whose chain end is rigid (`xa-gtyp-rigid-key-p`).
func xaGtypRigidRawP(r any, subst any) any {
	return alAnd(
		(!(alGet(subst, xaGtypUvKey(nth(1, r))) == nil)),
		func() any {
			return xaGtypRigidKeyP(xaGtypUvKey(nth(1, xaGtypUvChainEnd(r, subst))), subst)
		},
	)
}

// True when a value of type `a` flowing into a receiver of type `e` would put a value into one of `e`'s bottom slots:
// a `"__err__"` receiver slot met by anything but bottom or an open variable (which binds to it), followed through
// matching constructors, with a function's parameters flowing back the other way. Such a receiver is RIGID (a
// function's parameter, a rigid binding): its body or users assumed the slot empty, so the value must be refused.
// Never inside a bottom-flag probe (`" ?probe"`, `xa-gtyp-probe-body`), whose parameters are bottom by construction.
func xaGtypBotSinkBadP(a any, e any, subst any) any {
	return alAnd(
		(alGet(subst, " ?probe") == nil),
		func() any {
			return xaGtypBotSinkLoop([]any{alCons(a, e)}, subst, 0, nil)
		},
	)
}

// True when some argument type of `as` would put a value into a bottom slot of the matching receiver type in `es`.
func xaGtypBotSinksBadP(as any, es any, subst any) any {
	if ((pairp(as) == nil) || (pairp(es) == nil)) {
		return nil
	} else if alTruthy(xaGtypBotSinkBadP(alHead(as), alHead(es), subst)) {
		return true
	} else {
		return xaGtypBotSinksBadP(alTail(as), alTail(es), subst)
	}
}

// Worker of `xa-gtyp-bot-sink-bad-p` over `(source . receiver)` pairs aligned structurally; mismatched shapes stop the
// walk there (the unifier itself decides whether they fit).
func xaGtypBotSinkLoop(stk any, subst any, n any, seen any) any {
	if (stk == nil) {
		return nil
	} else {
		ra := alHead(alHead(stk))
		re := alTail(alHead(stk))
		mk := func() any { if ((pairp(ra) && alEqual(alHead(ra), "uv")) || (pairp(re) && alEqual(alHead(re), "uv"))) { return alCat(alStr(func() any { if pairp(ra) { return nth(1, ra) }; return ra }()), alCat("|", alStr(func() any { if pairp(re) { return nth(1, re) }; return re }()))) }; return nil }()
		dup := ((!(mk == nil)) && (!(xaSbHasP(mk, seen) == nil)))
		seen_2 := func() any { if (mk == nil) { return seen }; return xaAvlPut(mk, true, seen) }()
		a := func() any { if alTruthy(dup) { return nil }; return xaGtypDeref(ra, subst) }()
		e := func() any { if alTruthy(dup) { return "__ok__" }; return xaGtypDeref(re, subst) }()
		rem := alTail(stk)
		if (n > (4 * xaGtypSizeLim())) {
			return true
		} else if alTruthy(dup) {
			return xaGtypBotSinkLoop(rem, subst, (n + 1), seen_2)
		} else if alEqual(e, "__err__") {
			if (alEqual(a, "__err__") || (pairp(a) && alEqual(alHead(a), "uv"))) {
				return xaGtypBotSinkLoop(rem, subst, (n + 1), seen_2)
			} else {
				return true
			}
		} else if (pairp(e) &&
			((a == nil) || (stringp(a) && (!(alEqual(a, "nil"))) && (!(alEqual(a, "__err__"))))) &&
			alTruthy(xaGtypBotPosLoop([]any{alCons(e, true)}, subst, 1, nil))) {
			return true
		} else if ((pairp(a) == nil) || (pairp(e) == nil)) {
			return xaGtypBotSinkLoop(rem, subst, (n + 1), seen_2)
		} else if alEqual(alHead(e), "?") {
			return xaGtypBotSinkLoop(
				alCons(alCons(func() any { if alEqual(alHead(a), "?") { return nth(1, a) }; return a }(), nth(1, e)), rem),
				subst,
				(n + 1),
				seen_2,
			)
		} else if ((alEqual(alHead(a), "g") || alEqual(alHead(a), "m")) &&
			(alEqual(alHead(e), "g") || alEqual(alHead(e), "m")) &&
			alEqual(nth(1, a), nth(1, e)) &&
			alEqual(xaListLen(nth(2, a)), xaListLen(nth(2, e)))) {
			la := xaNthSafe(3, a)
			le := xaNthSafe(3, e)
			r1 := func() any { if (pairp(la) && pairp(le) && alEqual(xaListLen(la), xaListLen(le))) { return xaGtypPushPairs(la, le, rem) }; return rem }()
			return xaGtypBotSinkLoop(
				xaGtypPushGArgs(nth(1, a), xaGtypInvMode(nth(1, a)), nth(2, a), nth(2, e), subst, 0, r1),
				subst,
				(n + 1),
				seen_2,
			)
		} else if (alEqual(alHead(a), "fn") &&
			alEqual(alHead(e), "fn") &&
			alEqual(xaListLen(nth(1, a)), xaListLen(nth(1, e)))) {
			return xaGtypBotSinkLoop(
				alCons(alCons(nth(2, a), nth(2, e)), xaGtypPushPairs(nth(1, e), nth(1, a), rem)),
				subst,
				(n + 1),
				seen_2,
			)
		} else if (alEqual(alHead(a), "values") &&
			alEqual(alHead(e), "values") &&
			alEqual(xaListLen(nth(1, a)), xaListLen(nth(1, e)))) {
			return xaGtypBotSinkLoop(xaGtypPushPairs(nth(1, a), nth(1, e), rem), subst, (n + 1), seen_2)
		} else if (alTruthy(xaGtypVnP(a)) && alTruthy(xaGtypVnP(e))) {
			return xaGtypBotSinkLoop(alCons(alCons(nth(2, a), nth(2, e)), rem), subst, (n + 1), seen_2)
		} else if (alEqual(alHead(a), "h") &&
			alEqual(alHead(e), "h") &&
			pairp(xaNthSafe(2, a)) &&
			pairp(xaNthSafe(2, e)) &&
			alEqual(xaListLen(nth(2, a)), xaListLen(nth(2, e)))) {
			return xaGtypBotSinkLoop(xaGtypPushPairs(nth(2, a), nth(2, e), rem), subst, (n + 1), seen_2)
		} else {
			return xaGtypBotSinkLoop(rem, subst, (n + 1), seen_2)
		}
	}
}

// Tries to unify actual type `t1` against each member of a closed union until one succeeds, returning
// `(ok . subst)`; failed attempts never leak their bindings because `subst` is persistent, and the shared
// step count `n` bounds the search.
func xaGtypUnifyOrSome(t1 any, ms any, subst any, n any) any {
	if (ms == nil) {
		return alCons(nil, subst)
	} else {
		_c := xaGtypSizeChk(n, (4 * xaGtypSizeLim()))
		r := xaGtypUnifyLoopN([]any{alCons(t1, alHead(ms))}, subst, n)
		if alTruthy(alHead(r)) {
			return r
		} else {
			return xaGtypUnifyOrSome(t1, alTail(ms), subst, (n + 1))
		}
	}
}

// Checks that every member of an actual closed union is accepted by some member of the expected union.
func xaGtypUnifyOrAll(ss any, ms any, subst any, n any) any {
	if (ss == nil) {
		return alCons(true, subst)
	} else {
		r := xaGtypUnifyOrSome(alHead(ss), ms, subst, n)
		if alTruthy(alHead(r)) {
			return xaGtypUnifyOrAll(alTail(ss), ms, alTail(r), (n + 1))
		} else {
			return alCons(nil, subst)
		}
	}
}

// Upcasts a closed union to one non-union expected type: sound only when every member satisfies it.
func xaGtypUnifyOrEvery(ss any, tk any, subst any, n any) any {
	if (ss == nil) {
		return alCons(true, subst)
	} else {
		_c := xaGtypSizeChk(n, (4 * xaGtypSizeLim()))
		r := xaGtypUnifyLoopN([]any{alCons(alHead(ss), tk)}, subst, n)
		if alTruthy(alHead(r)) {
			return xaGtypUnifyOrEvery(alTail(ss), tk, alTail(r), (n + 1))
		} else {
			return alCons(nil, subst)
		}
	}
}

// Tests whether every member of `as` also appears in `bs` (closed unions compare as member sets, so
// source order never matters).
func xaGtypOrSubsetP(as any, bs any) any {
	if (as == nil) {
		return true
	} else if alTruthy(xaGtypOrMemberP(alHead(as), bs)) {
		return xaGtypOrSubsetP(alTail(as), bs)
	} else {
		return nil
	}
}

// Set equality of two closed-union member lists.
func xaGtypOrSetEqP(as any, bs any) any {
	return alAnd(alEqual(xaListLen(as), xaListLen(bs)), func() any { return xaGtypOrSubsetP(as, bs) })
}

// Tests for an unbound unification variable left by `xa-gtyp-deref`: inference may still bind it to any
// type, a closed union included.
func xaGtypOpenUvP(d any) any {
	return (pairp(d) && alEqual(alHead(d), "uv"))
}

// Initial `(subst . next-uid)` state for one generic-checker run in module table `st0` (the uid starts at `w` under a
// sandbox work budget `wlim`, else at 1). `subst` starts out holding `st0` itself under `" ?st0"`, so unifier guards
// (`xa-gtyp-eff-opaque-p`) can resolve nominal struct/ADT field types without extra threading, plus the nominal
// effect-claim table (`" ?eclaims"`) and the type parameters a generic re-check marks (`" ?efftp"`), both read by
// `xa-gtyp-eff-claim-p`. Unification variable ids are fixnums, so the string keys never meet a binding.
func xaGtypInitDyn(st0 any, wlim any, w any) any {
	gid := func() any { if (wlim == nil) { return 1 }; return w }()
	if (st0 == nil) {
		return alCons(nil, gid)
	} else {
		cl := xaSbGetVal(" ?eclaims", st0)
		tv := xaSbGetVal(" ?tvar", st0)
		mk := xaSbGetVal(" ?efftp", st0)
		ec := xaSbGetVal(" ?effcov", st0)
		s1 := xaAvlPut(" ?st0", st0, nil)
		s2 := func() any { if (cl == nil) { return s1 }; return xaAvlPut(" ?eclaims", cl, s1) }()
		s3 := func() any { if (tv == nil) { return s2 }; return xaAvlPut(" ?tvar", tv, s2) }()
		s4 := func() any { if (ec == nil) { return s3 }; return xaAvlPut(" ?effcov", ec, s3) }()
		return alCons(func() any { if (mk == nil) { return s4 }; return xaAvlPut(" ?efftp", mk, s4) }(), gid)
	}
}

// True when the substitution `subst` of a generic-checker run (`xa-gtyp-init-dyn`) belongs to a `--strict-types`
// compile (`" ?strict_tc"` in the module table it holds under `" ?st0"`).
func xaGtypSubstStrictP(subst any) any {
	st0 := xaSbGetVal(" ?st0", subst)
	return ((!(st0 == nil)) && (!(xaSbGetVal(" ?strict_tc", st0) == nil)))
}

// True when string atom `s` is a known scalar or bare container name carrying no hidden effect parameter or
// function type (`"fn"` and `"__het__"` are excluded, and unknown atoms fail closed).
func xaGtypEffOpaqueAtomOkP(s any) any {
	return alOr(
		xaStrIn(s, "i64", "f64", "f32", "i32", "u8", "bool", "str", "sym", "nil", "slice", "pid"),
		func() any {
			return alOr(
				xaStrIn(s, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec"),
				func() any {
					return xaStrIn(s, "vec", "list", "pvec", "map", "pair", "tuple", "future", "__err__")
				},
			)
		},
	)
}

// Builtin generic container constructors whose type arguments alone determine effect opacity.
func xaGtypEffOpaqueBuiltinGP(nm any) any {
	return xaStrIn(nm, "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future")
}

// True when a nominal type's formal parameter list `tps` declares any effect parameter (leading `!`).
func xaGtypTparamsHasEffP(tps any) any {
	if (tps == nil) {
		return nil
	} else if (stringp(alHead(tps)) && (alLen(alHead(tps)) > 0) && alEqual(alAt(alHead(tps), 0), 33)) {
		return true
	} else {
		return xaGtypTparamsHasEffP(alTail(tps))
	}
}

// Maps every non-effect formal type parameter in `tps` to the effect-free scalar `"i64"` so expanding a generic
// nominal type's body checks only concrete types introduced by its declaration (its actual type arguments are
// checked directly on the worklist).
func xaGtypEffOpaqueTmap(tps any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		return xaGtypEffOpaqueTmap(alTail(tps), xaAvlPut(alHead(tps), "i64", acc))
	}
}

// Resolves nominal struct/ADT `nm` through `st0`'s `" ?typmeta:"` table for `xa-gtyp-eff-opaque-p`, skipping
// already-visited names (`seen`) to terminate on recursive declarations, failing closed on missing metadata,
// effect-parameterized headers, or unapplied generics, and returning `(opaque . (rem . seen))`.
func xaGtypEffOpaqueNomExpand(nm any, targs any, hasArgs any, rem any, st0 any, seen any) any {
	if alTruthy(xaSbHasP(nm, seen)) {
		return alCons(nil, alCons(rem, seen))
	} else {
		tm := func() any { if (st0 == nil) { return nil }; return xaSbGetVal(alCat(" ?typmeta:", nm), st0) }()
		if (tm == nil) {
			return alCons(true, nil)
		} else if ((hasArgs == nil) && (nth(0, tm) > 0)) {
			return alCons(true, nil)
		} else if alTruthy(xaGtypTparamsHasEffP(nth(1, tm))) {
			return alCons(true, nil)
		} else if (alTruthy(hasArgs) && (xaListLen(targs) < nth(0, tm))) {
			return alCons(true, nil)
		} else {
			tmap := func() any { if alTruthy(hasArgs) { return xaGtypEffOpaqueTmap(nth(1, tm), nil) }; return nil }()
			rawts := func() any { if alTruthy(nth(3, tm)) { return xaDataVarsRawTypes(nth(2, tm), nil) }; return nth(2, tm) }()
			ftys := xaGtypRawList(rawts, tmap, st0, nil)
			seen1 := xaSbPut(nm, true, seen)
			return alCons(nil, alCons(xaRevPrepend(ftys, rem), seen1))
		}
	}
}

// Explicit-stack structural test whether a type term may carry an effect that runtime guards cannot see: a
// function type (bare `"fn"` or `("fn" ...)`), an effect argument (`(Router !io)` and `(Router !pure)` share one
// runtime layout), a type/unification variable, or a nominal `struct`/`data` type whose declared fields/payloads
// transitively reach one (resolved via `st0` with cycle detection `seen`). Walks type-AST constructors explicitly
// (never raw cons tails) and fails closed on unknown forms or budget exhaustion, so closed-union checking stays
// member-order-independent and blocks monomorphic struct/ADT wrappers holding effect-parameterized values.
func xaGtypEffOpaqueP(stk any, subst any, st0 any, seen any, n any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (n > (4 * xaGtypSizeLim())) {
			return true
		} else if (t0 == nil) {
			return xaGtypEffOpaqueP(rem, subst, st0, seen, (n + 1))
		} else if stringp(t0) {
			if alTruthy(xaGtypEffOpaqueAtomOkP(t0)) {
				return xaGtypEffOpaqueP(rem, subst, st0, seen, (n + 1))
			} else if alTruthy(xaTypIsStructP(t0)) {
				er := xaGtypEffOpaqueNomExpand(alSub(t0, 7, alLen(t0)), nil, nil, rem, st0, seen)
				if alTruthy(alHead(er)) {
					return true
				} else {
					return xaGtypEffOpaqueP(alHead(alTail(er)), subst, st0, alTail(alTail(er)), (n + 1))
				}
			} else {
				return true
			}
		} else if (pairp(t0) == nil) {
			return true
		} else if alTruthy(xaStrIn(alHead(t0), "eff", "tp", "uv", "fn", "poly")) {
			return true
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			nm := nth(1, t0)
			targs := nth(2, t0)
			lits := xaNthSafe(3, t0)
			s1 := xaRevPrepend(
				targs,
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
			)
			if alTruthy(xaGtypEffOpaqueBuiltinGP(nm)) {
				return xaGtypEffOpaqueP(s1, subst, st0, seen, (n + 1))
			} else {
				er := xaGtypEffOpaqueNomExpand(nm, targs, true, s1, st0, seen)
				if alTruthy(alHead(er)) {
					return true
				} else {
					return xaGtypEffOpaqueP(alHead(alTail(er)), subst, st0, alTail(alTail(er)), (n + 1))
				}
			}
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			if pairp(lits) {
				return xaGtypEffOpaqueP(xaRevPrepend(lits, rem), subst, st0, seen, (n + 1))
			} else {
				return true
			}
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypEffOpaqueP(xaRevPrepend(nth(1, t0), rem), subst, st0, seen, (n + 1))
		} else if alEqual(alHead(t0), "?") {
			return xaGtypEffOpaqueP(alCons(nth(1, t0), rem), subst, st0, seen, (n + 1))
		} else if alEqual(alHead(t0), "u") {
			return xaGtypEffOpaqueP(alCons(nth(1, t0), alCons(nth(2, t0), rem)), subst, st0, seen, (n + 1))
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypEffOpaqueP(alCons(nth(2, t0), rem), subst, st0, seen, (n + 1))
		} else {
			return true
		}
	}
}

// Gradual `any` (the unifier's `nil`) or an earlier `__err__` against a closed union in a container argument: `any`
// is consistent with every type, a union included, exactly as `(pair sym i64)` meets `(pair sym any)`, unless the
// union holds an effect-opaque member (`xa-gtyp-eff-opaque-p`), which keeps the closed-union guard.
func xaGtypGradualUnionOkP(da any, db any, subst any) any {
	st0 := xaSbGetVal(" ?st0", subst)
	if (((da == nil) || alEqual(da, "__err__")) && alTruthy(xaGtypOrP(db))) {
		return (xaGtypEffOpaqueP([]any{db}, subst, st0, nil, 0) == nil)
	} else if (((db == nil) || alEqual(db, "__err__")) && alTruthy(xaGtypOrP(da))) {
		return (xaGtypEffOpaqueP([]any{da}, subst, st0, nil, 0) == nil)
	} else {
		return nil
	}
}

// Invariance guard for a container's type argument: a closed union may only meet an identical union
// there, because `(map (or i64 str) V)` and `(map i64 V)` must stay distinct types. An open type variable
// is the exception: `(get m 1)` instantiates `(map K V)`, and binding `K` to the union itself keeps both
// sides identical, so union-keyed containers reach every generic builtin and user generic. Gradual `any`
// meets an effect-free union in either direction (`xa-gtyp-gradual-union-ok-p`).
func xaGtypInvArgOkP(a any, b any, subst any) any {
	da := xaGtypDeref(a, subst)
	db := xaGtypDeref(b, subst)
	if (alTruthy(xaGtypOpenUvP(da)) || alTruthy(xaGtypOpenUvP(db))) {
		return true
	} else if alTruthy(xaGtypGradualUnionOkP(da, db, subst)) {
		return true
	} else if (alTruthy(xaGtypOrP(da)) && alTruthy(xaGtypOrP(db))) {
		return xaGtypOrSetEqP(nth(1, da), nth(1, db))
	} else if alTruthy(xaGtypOrP(da)) {
		return nil
	} else if alTruthy(xaGtypOrP(db)) {
		return nil
	} else {
		return true
	}
}

// Element-position guard for the covariant containers `(list T)`, `(vec T)`, `(pvec T)` and `(map K V)` values:
// a narrower actual element may flow into a wider closed union or a nullable `(? T)` whose inner type accepts it,
// an open type variable binds to an actual union element, and an effect-free union element also flows into gradual
// `any` (`xa-gtyp-gradual-union-ok-p`), while narrowing into a smaller union or concrete non-union element stays rejected.
func xaGtypCovArgOkP(a any, b any, subst any) any {
	da := xaGtypDeref(a, subst)
	db := xaGtypDeref(b, subst)
	if alTruthy(xaGtypGradualUnionOkP(da, db, subst)) {
		return true
	} else if (pairp(db) && alEqual(alHead(db), "?")) {
		return xaGtypCovArgOkP(da, nth(1, db), subst)
	} else if (alTruthy(xaGtypOrP(da)) && alTruthy(xaGtypOrP(db))) {
		return xaGtypOrSubsetP(nth(1, da), nth(1, db))
	} else if (alTruthy(xaGtypOrP(da)) && (xaGtypOpenUvP(db) == nil)) {
		return nil
	} else {
		return true
	}
}

// Order-insensitive equality of two optional effect terms (`nil` or `("eff" mask evars)`), used by invariant
// container comparison (`(pid ...)`) so `(!e1 !e2)` and `(!e2 !e1)` denote the same effect set.
func xaGtypEffEqP(e1 any, e2 any) any {
	if ((e1 == nil) && (e2 == nil)) {
		return true
	} else if ((e1 == nil) || (e2 == nil)) {
		return nil
	} else {
		return alAnd(xaGtypEffSubP(e1, e2), func() any { return xaGtypEffSubP(e2, e1) })
	}
}

// Explicit-stack structural equality for invariant container arguments: `(pid M)` admits exactly one `M`,
// so every compound (`(? T)`, `(fn ...)` with its effects, `(tuple ...)`, `(vec ...)`, `(pair ...)`,
// `(list ...)`, `(map ...)`, `(or ...)`, `(pid ...)`, `(future ...)`, structs and ADTs) is compared
// recursively instead of unifying with a wider or nullable partner. Gradual `any`, `__err__` and unbound
// `("uv" ...)` slots stay open so inference can still bind them.
func xaGtypInvEqLoop(stk any, subst any) any {
	if (stk == nil) {
		return true
	} else {
		pr := alHead(stk)
		rem := alTail(stk)
		a := xaGtypDeref(alHead(pr), subst)
		b := xaGtypDeref(alTail(pr), subst)
		if ((a == nil) || (b == nil)) {
			return xaGtypInvEqLoop(rem, subst)
		} else if (alEqual(a, "__err__") || alEqual(b, "__err__")) {
			return xaGtypInvEqLoop(rem, subst)
		} else if ((pairp(a) && alEqual(alHead(a), "uv")) || (pairp(b) && alEqual(alHead(b), "uv"))) {
			return xaGtypInvEqLoop(rem, subst)
		} else if (stringp(a) && stringp(b)) {
			if alEqual(a, b) {
				return xaGtypInvEqLoop(rem, subst)
			} else {
				return nil
			}
		} else if ((pairp(a) == nil) || (pairp(b) == nil)) {
			if alEqual(a, b) {
				return xaGtypInvEqLoop(rem, subst)
			} else {
				return nil
			}
		} else if (alEqual(alHead(a), alHead(b)) == nil) {
			return nil
		} else if alTruthy(xaGtypOrP(a)) {
			if (alTruthy(xaGtypOrP(b)) && alTruthy(xaGtypOrSetEqP(nth(1, a), nth(1, b)))) {
				return xaGtypInvEqLoop(rem, subst)
			} else {
				return nil
			}
		} else if alEqual(alHead(a), "?") {
			return xaGtypInvEqLoop(alCons(alCons(nth(1, a), nth(1, b)), rem), subst)
		} else if alEqual(alHead(a), "u") {
			return xaGtypInvEqLoop(
				alCons(alCons(nth(1, a), nth(1, b)), alCons(alCons(nth(2, a), nth(2, b)), rem)),
				subst,
			)
		} else if alEqual(alHead(a), "tp") {
			if alEqual(nth(1, a), nth(1, b)) {
				return xaGtypInvEqLoop(rem, subst)
			} else {
				return nil
			}
		} else if alEqual(alHead(a), "eff") {
			if alTruthy(xaGtypEffEqP(a, b)) {
				return xaGtypInvEqLoop(rem, subst)
			} else {
				return nil
			}
		} else if alEqual(alHead(a), "fn") {
			if (alEqual(xaListLen(nth(1, a)), xaListLen(nth(1, b))) &&
				alTruthy(xaGtypEffEqP(xaGtypFnEff(a), xaGtypFnEff(b)))) {
				return xaGtypInvEqLoop(
					xaGtypPushPairs(nth(1, a), nth(1, b), alCons(alCons(nth(2, a), nth(2, b)), rem)),
					subst,
				)
			} else {
				return nil
			}
		} else if alEqual(alHead(a), "values") {
			if alEqual(xaListLen(nth(1, a)), xaListLen(nth(1, b))) {
				return xaGtypInvEqLoop(xaGtypPushPairs(nth(1, a), nth(1, b), rem), subst)
			} else {
				return nil
			}
		} else if alEqual(alHead(a), "vn") {
			if (alEqual(nth(1, a), nth(1, b)) && alEqual(nth(3, a), nth(3, b))) {
				return xaGtypInvEqLoop(alCons(alCons(nth(2, a), nth(2, b)), rem), subst)
			} else {
				return nil
			}
		} else if (alEqual(alHead(a), "g") || alEqual(alHead(a), "m")) {
			if (alEqual(nth(1, a), nth(1, b)) && alEqual(xaListLen(nth(2, a)), xaListLen(nth(2, b)))) {
				return xaGtypInvEqLoop(xaGtypPushPairs(nth(2, a), nth(2, b), rem), subst)
			} else {
				return nil
			}
		} else if alEqual(a, b) {
			return xaGtypInvEqLoop(rem, subst)
		} else {
			return nil
		}
	}
}

// True when `tps` declares at least one effect parameter (a `"!e"` entry).
func xaGtypHasEffparamP(tps any) any {
	if (pairp(tps) == nil) {
		return nil
	} else if (stringp(alHead(tps)) && (alLen(alHead(tps)) > 1) && (alAt(alHead(tps), 0) == 33)) {
		return true
	} else {
		return xaGtypHasEffparamP(alTail(tps))
	}
}

// `(name tps raw-field-types)` for every user nominal in `st0` declaring an effect parameter, an ADT's
// variant field types flattened, forming the input of the variance fixpoint.
func xaGtypEffvarDecls(keys any, st0 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		if (stringp(k) && (alLen(k) > 10) && alTruthy(stringEqAt(k, 0, " ?typmeta:"))) {
			tm := alGet(st0, k)
			return xaGtypEffvarDecls(
				alTail(keys),
				st0,
				func() any {
					if alTruthy(xaGtypHasEffparamP(nth(1, tm))) {
						return alCons([]any{
							alSub(k, 10, alLen(k)),
							nth(1, tm),
							func() any { if alTruthy(xaNthSafe(3, tm)) { return xaDataVarsRawTypes(nth(2, tm), nil) }; return nth(2, tm) }(),
						}, acc)
					} else {
						return acc
					}
				}(),
			)
		} else {
			return xaGtypEffvarDecls(alTail(keys), st0, acc)
		}
	}
}

// Flips the polarity of a stored function's parameter position; an invariant position stays invariant.
func xaGtypEvFlip(pol any) any {
	if alEq(pol, alSym("pos")) {
		return alSym("neg")
	} else if alEq(pol, alSym("neg")) {
		return alSym("pos")
	} else {
		return alSym("inv")
	}
}

// Pushes every member of `xs` onto the variance walk stack at polarity `pol`.
func xaGtypEvPush(xs any, pol any, rem any) any {
	if (pairp(xs) == nil) {
		return rem
	} else {
		return xaGtypEvPush(alTail(xs), pol, alCons(alCons(alHead(xs), pol), rem))
	}
}

// Pushes a nominal application's type arguments at the polarity its own variance entry allows: a covariant
// effect slot keeps `pol`, every other slot is invariant.
func xaGtypEvPushNom(args any, flags any, pol any, rem any) any {
	if (pairp(args) == nil) {
		return rem
	} else {
		return xaGtypEvPushNom(
			alTail(args),
			func() any { if pairp(flags) { return alTail(flags) }; return nil }(),
			pol,
			alCons(alCons(alHead(args), func() any { if (pairp(flags) && alTruthy(alHead(flags))) { return pol }; return alSym("inv") }()), rem),
		)
	}
}

// Explicit-stack walk of one declaration's raw field types collecting, into AVL set `bad`, every effect
// parameter occurring at a non-covariant position.
func xaGtypEvScan(stk any, tbl any, bad any, n any) any {
	if (stk == nil) {
		return bad
	} else {
		_c := xaGtypSizeChk(n, (4 * xaGtypSizeLim()))
		it := alHead(stk)
		x := alHead(it)
		pol := alTail(it)
		rem := alTail(stk)
		n1 := (n + 1)
		if symbolp(x) {
			sy := func() any { if (x == nil) { return "" }; return stringDowncase(alStr(x)) }()
			return xaGtypEvScan(
				rem,
				tbl,
				func() any { if ((alLen(sy) > 1) && (alAt(sy, 0) == 33) && (alEq(pol, alSym("pos")) == nil)) { return xaSbPut(sy, true, bad) }; return bad }(),
				n1,
			)
		} else if ((pairp(x) == nil) || (xaProperListP(x) == nil)) {
			return xaGtypEvScan(rem, tbl, bad, n1)
		} else if alTruthy(xaEffListTargP(x)) {
			return xaGtypEvScan(xaGtypEvPush(x, pol, rem), tbl, bad, n1)
		} else if (symbolp(alHead(x)) == nil) {
			return xaGtypEvScan(xaGtypEvPush(x, alSym("inv"), rem), tbl, bad, n1)
		} else {
			hs := stringDowncase(alStr(alHead(x)))
			hit := xaAvlGet(stringDowncase(alStr(alHead(x))), tbl)
			if alEqual(hs, "fn") {
				ps := xaNthSafe(1, x)
				return xaGtypEvScan(
					xaGtypEvPush(
						alTail(alTail(x)),
						pol,
						func() any { if alTruthy(xaProperListP(ps)) { return xaGtypEvPush(ps, xaGtypEvFlip(pol), rem) }; return rem }(),
					),
					tbl,
					bad,
					n1,
				)
			} else if alTruthy(xaStrIn(hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "future")) {
				return xaGtypEvScan(xaGtypEvPush(alTail(x), pol, rem), tbl, bad, n1)
			} else if alEqual(hs, "map") {
				return xaGtypEvScan(
					xaGtypEvPush(alTail(alTail(x)), pol, xaGtypEvPush([]any{xaNthSafe(1, x)}, alSym("inv"), rem)),
					tbl,
					bad,
					n1,
				)
			} else if (!(hit == nil)) {
				return xaGtypEvScan(xaGtypEvPushNom(alTail(x), alTail(hit), pol, rem), tbl, bad, n1)
			} else {
				return xaGtypEvScan(xaGtypEvPush(alTail(x), alSym("inv"), rem), tbl, bad, n1)
			}
		}
	}
}

// Variance flags for one declaration: an effect parameter is covariant (`t`) unless `bad` holds its name,
// and every value type parameter stays invariant (`nil`).
func xaGtypEvFlags(tps any, bad any, acc any) any {
	if (pairp(tps) == nil) {
		return reverse(acc)
	} else {
		return xaGtypEvFlags(
			alTail(tps),
			bad,
			alCons((stringp(alHead(tps)) &&
				(alLen(alHead(tps)) > 1) &&
				(alAt(alHead(tps), 0) == 33) &&
				(xaSbHasP(stringDowncase(alHead(tps)), bad) == nil)), acc),
		)
	}
}

// One fixpoint pass rescanning every declaration under the current table; returns `(changed . tbl)`.
func xaGtypEvPass(decls any, tbl any, changed any) any {
	if (decls == nil) {
		return alCons(changed, tbl)
	} else {
		d := alHead(decls)
		nm := nth(0, d)
		nf := xaGtypEvFlags(
			nth(1, d),
			xaGtypEvScan(xaGtypEvPush(nth(2, d), alSym("pos"), nil), tbl, nil, 0),
			nil,
		)
		old := xaAvlGet(nm, tbl)
		if alEqual(alTail(old), nf) {
			return xaGtypEvPass(alTail(decls), tbl, changed)
		} else {
			return xaGtypEvPass(alTail(decls), xaAvlPut(nm, nf, tbl), true)
		}
	}
}

// Greatest fixpoint of the variance table: each changing pass demotes at least one covariant effect parameter, so `rounds`
// (one per declared effect parameter, plus the confirming pass) suffices; an exhausted budget fails closed with an empty, all-invariant table.
func xaGtypEvFix(decls any, tbl any, rounds any) any {
	if (rounds <= 0) {
		return nil
	} else {
		r := xaGtypEvPass(decls, tbl, nil)
		if alTruthy(alHead(r)) {
			return xaGtypEvFix(decls, alTail(r), alWrap((rounds - 1)))
		} else {
			return alTail(r)
		}
	}
}

// Seeds every declaration's effect parameters as covariant before the fixpoint demotes them.
func xaGtypEvSeed(decls any, tbl any) any {
	if (decls == nil) {
		return tbl
	} else {
		return xaGtypEvSeed(
			alTail(decls),
			xaAvlPut(nth(0, alHead(decls)), xaGtypEvFlags(nth(1, alHead(decls)), nil, nil), tbl),
		)
	}
}

// Effect-parameter variance table for every user nominal in `st0`, keyed by the lowercase declaration name
// and holding one flag per declared type parameter (`t` marks a covariant effect parameter).
func xaGtypEffvarTbl(keys any, st0 any) any {
	if (st0 == nil) {
		return nil
	} else {
		decls := xaGtypEffvarDecls(keys, st0, nil)
		if (decls == nil) {
			return nil
		} else {
			return xaGtypEvFix(decls, xaGtypEvSeed(decls, nil), (xaGtypEvNparams(decls, 0) + 1))
		}
	}
}

// True when type-argument position `idx` of user nominal `nm` is an effect parameter proven covariant, so a
// narrower effect set may flow into it and two branches may union there.
func xaGtypEffCovAtP(nm any, idx any, subst any) any {
	tbl := xaSbGetVal(" ?effcov", subst)
	if (tbl == nil) {
		return nil
	} else {
		hit := xaAvlGet(nm, tbl)
		return ((!(hit == nil)) && (!(xaNthSafe(idx, alTail(hit)) == nil)))
	}
}

// Replaces each covariant effect argument of nominal `name` with the union of both branches' effects, so the
// element-wise branch join widens `(Route !pure)` and `(Route !io)` to `(Route !io)`; every other position
// keeps the value from `xs`.
func xaGtypJoinEvArgs(name any, xs any, ys any, idx any, subst any, acc any) any {
	if ((xs == nil) || (ys == nil)) {
		return reverse(acc)
	} else {
		da := xaGtypDeref(alHead(xs), subst)
		db := xaGtypDeref(alHead(ys), subst)
		return xaGtypJoinEvArgs(
			name,
			alTail(xs),
			alTail(ys),
			(idx + 1),
			subst,
			alCons(func() any {
				if (alTruthy(xaGtypEffCovAtP(name, idx, subst)) &&
					pairp(da) &&
					alEqual(alHead(da), "eff") &&
					pairp(db) &&
					alEqual(alHead(db), "eff")) {
					return xaGtypJoinEff(da, db)
				} else {
					return alHead(xs)
				}
			}(), acc),
		)
	}
}

// Variance of a container's type arguments: `strict` structural equality for `(pid M)` message protocols,
// `cov` for immutable `list`/`vec`/`pvec` elements, and the closed-union guard for every other container.
func xaGtypInvMode(name any) any {
	if alEqual(name, "pid") {
		return alSym("strict")
	} else if (alEqual(name, "list") || alEqual(name, "vec") || alEqual(name, "pvec")) {
		return alSym("cov")
	} else {
		return alSym("inv")
	}
}

// Variance mode of one type-argument position: `pid` `'strict`, immutable `list`/`vec`/`pvec` and a `map` value
// `'cov`, every other builtin `'inv` (read like `'strict` by `xa-gtyp-claim-any-args-bad-p`), a user generic its
// `" ?tvar"` variance.
func xaGtypInvModeAt(name any, mode any, idx any, subst any) any {
	if alEqual(name, "pid") {
		return alSym("strict")
	} else if alTruthy(xaStrIn(name, "list", "vec", "pvec")) {
		return alSym("cov")
	} else if alEqual(name, "map") {
		if alEqual(idx, 1) {
			return alSym("cov")
		} else {
			return alSym("inv")
		}
	} else if alTruthy(xaStrIn(name, "pair", "tuple", "future")) {
		return alSym("inv")
	} else {
		tvtbl := func() any { if (subst == nil) { return nil }; return xaSbGetVal(" ?tvar", subst) }()
		if (tvtbl == nil) {
			return mode
		} else {
			vs := xaSbGetVal(name, tvtbl)
			if (vs == nil) {
				return mode
			} else {
				v := xaNthSafe(idx, vs)
				if alEq(v, alSym("inv")) {
					return alSym("strict")
				} else if alEq(v, alSym("contra")) {
					return alSym("contra")
				} else if alEq(v, alSym("cov")) {
					return alSym("cov")
				} else if alEq(v, alSym("none")) {
					return alSym("inv")
				} else {
					return alSym("strict")
				}
			}
		}
	}
}

// Applies the variance `mode` to one container or nominal type-argument position.
func xaGtypInvArgModeOkP(mode any, a any, b any, subst any) any {
	if alEq(mode, alSym("strict")) {
		return xaGtypInvEqLoop([]any{alCons(a, b)}, subst)
	} else if alEq(mode, alSym("contra")) {
		return xaGtypCovArgOkP(b, a, subst)
	} else if alEq(mode, alSym("cov")) {
		return xaGtypCovArgOkP(a, b, subst)
	} else {
		return xaGtypInvArgOkP(a, b, subst)
	}
}

// Applies the container or nominal's per-position variance across two parallel type-argument lists.
func xaGtypInvArgsOkP(name any, mode any, as any, bs any, subst any, idx any) any {
	if ((as == nil) || (bs == nil)) {
		return true
	} else if alTruthy(xaGtypInvArgModeOkP(xaGtypInvModeAt(name, mode, idx, subst), alHead(as), alHead(bs), subst)) {
		return xaGtypInvArgsOkP(name, mode, alTail(as), alTail(bs), subst, (idx + 1))
	} else {
		return nil
	}
}

// Tail-recursively pushes unification pairs for two matching `("g"/"m" name args)` applications honoring
// per-position variance: `'cov`/`'inv` push `(a . b)`, `'contra` pushes `(b . a)`, and `'strict` pushes
// both `(a . b)` and `(b . a)` so invariant positions also reject effect-claiming casts to `any`. Nominal
// `("eff" ...)` arguments keep `(a . b)` because `xa-gtyp-unify-loop-n` already enforces exact effect equality
// while allowing generated struct constructors (`(Sink any)` -> `(Sink !e)`) to typecheck.
func xaGtypPushGArgs(name any, mode any, as any, bs any, subst any, idx any, rem any) any {
	if ((as == nil) || (bs == nil)) {
		return rem
	} else {
		m := xaGtypInvModeAt(name, mode, idx, subst)
		a := alHead(as)
		b := alHead(bs)
		ad := xaGtypDeref(a, subst)
		bd := xaGtypDeref(b, subst)
		effp := ((pairp(ad) && alEqual(alHead(ad), "eff")) || (pairp(bd) && alEqual(alHead(bd), "eff")))
		rem1 := func() any {
			if alTruthy(effp) {
				if alTruthy(xaGtypEffCovAtP(name, idx, subst)) {
					return alCons(alCons(alSym("xa-gtyp-eff-cov"), alCons(a, b)), rem)
				} else {
					return alCons(alCons(a, b), rem)
				}
			} else if alEq(m, alSym("strict")) {
				return alCons(alCons(a, b), alCons(alCons(b, a), rem))
			} else if alEq(m, alSym("contra")) {
				return alCons(alCons(b, a), rem)
			} else {
				return alCons(alCons(a, b), rem)
			}
		}()
		return xaGtypPushGArgs(name, mode, alTail(as), alTail(bs), subst, (idx + 1), rem1)
	}
}

// True when any position of `name` requires a post-unification variance re-check (`'strict` always, because
// `xa-gtyp-inv-eq-loop` skips nested open variables; `'inv`/`'contra` when either top-level argument is open).
func xaGtypNeedsRecheckP(name any, mode any, as any, bs any, subst any, idx any) any {
	if ((as == nil) || (bs == nil)) {
		return nil
	} else {
		m := xaGtypInvModeAt(name, mode, idx, subst)
		if alEq(m, alSym("strict")) {
			return true
		} else if ((alEq(m, alSym("inv")) || alEq(m, alSym("contra"))) &&
			(alTruthy(xaGtypOpenUvP(xaGtypDeref(alHead(as), subst))) ||
				alTruthy(xaGtypOpenUvP(xaGtypDeref(alHead(bs), subst))))) {
			return true
		} else {
			return xaGtypNeedsRecheckP(name, mode, alTail(as), alTail(bs), subst, (idx + 1))
		}
	}
}

// Queues a re-check of an invariant or contravariant container/nominal's arguments under the live substitution,
// below the argument pairs so it runs after them.
func xaGtypInvRecheckPush(name any, mode any, as any, bs any, subst any, rem any) any {
	if alTruthy(xaGtypNeedsRecheckP(name, mode, as, bs, subst, 0)) {
		return alCons(alCons(alSym("xa-gtyp-inv-recheck"), []any{name, mode, as, bs}), rem)
	} else {
		return rem
	}
}

// Tests whether any type in `ts` dereferences to an unbound unification variable.
func xaGtypAnyOpenUvP(ts any, subst any) any {
	if (ts == nil) {
		return nil
	} else if alTruthy(xaGtypOpenUvP(xaGtypDeref(alHead(ts), subst))) {
		return true
	} else {
		return xaGtypAnyOpenUvP(alTail(ts), subst)
	}
}

// True when any invariant (`'strict`) or contravariant (`'contra`) argument position of two same-head generic
// applications disagrees structurally (or pairs gradual `any` with an effect-claiming type), excluding nominal
// `("eff" ...)` arguments so `xa-gtyp-join-eval` keeps raising the direct invariant-effect error on them.
func xaGtypArgsSplitP(name any, mode any, as any, bs any, subst any, idx any) any {
	if ((as == nil) || (bs == nil)) {
		return nil
	} else {
		m := xaGtypInvModeAt(name, mode, idx, subst)
		a := xaGtypDeref(alHead(as), subst)
		b := xaGtypDeref(alHead(bs), subst)
		effp := (pairp(a) && alEqual(alHead(a), "eff") && pairp(b) && alEqual(alHead(b), "eff"))
		if ((alEq(m, alSym("strict")) || alEq(m, alSym("contra"))) &&
			(effp == nil) &&
			((xaGtypInvEqLoop([]any{alCons(a, b)}, subst) == nil) ||
				alTruthy(xaGtypAnyClaimPairBadP([]any{alCons(a, b)}, subst, 0)))) {
			return true
		} else {
			return xaGtypArgsSplitP(name, mode, alTail(as), alTail(bs), subst, (idx + 1))
		}
	}
}

// True when a join meets two same-head `(pid M)` or invariant/contravariant user generic values whose
// invariant/contravariant arguments differ. An element-wise join would widen a protocol or sink input, so
// branch and container joins keep both as the closed union `(or d1 d2)` instead.
func xaGtypPidSplitP(d1 any, d2 any, subst any) any {
	return alAnd(
		pairp(d1),
		func() any {
			return alAnd(
				pairp(d2),
				func() any {
					return alAnd(
						alEqual(alHead(d1), "g"),
						func() any {
							return alAnd(
								alEqual(alHead(d2), "g"),
								func() any {
									return alAnd(
										alEqual(nth(1, d1), nth(1, d2)),
										func() any {
											return alAnd(
												alEqual(xaListLen(nth(2, d1)), xaListLen(nth(2, d2))),
												func() any {
													return xaGtypArgsSplitP(nth(1, d1), xaGtypInvMode(nth(1, d1)), nth(2, d1), nth(2, d2), subst, 0)
												},
											)
										},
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

// Unifies two generic type terms (`t1` actual against `t2` expected) against `(subst . next-uid)` and returns `(ok . updated-dyn)`;
// an unknown actual fails only against a positively claiming expected type, an unknown expected type only against a negatively claiming actual, and an unknown actual binds the open expected variables to `any`.
func xaGtypUnifyOne(t1 any, t2 any, dyn any) any {
	if ((t1 == nil) && alTruthy(xaGtypEffCastBadP(t2, xaGtypAbsorbUnkDeep(t2, alHead(dyn))))) {
		return alCons(nil, dyn)
	} else if (t1 == nil) {
		return alCons(true, alCons(xaGtypAbsorbUnkDeep(t2, alHead(dyn)), alTail(dyn)))
	} else if ((t2 == nil) && alTruthy(xaGtypEffClaimNegP(t1, alHead(dyn)))) {
		return alCons(nil, dyn)
	} else if ((t2 == nil) ||
		alEqual(t1, "__err__") ||
		alEqual(t2, "__err__") ||
		(stringp(t1) && alEqual(t1, t2))) {
		return alCons(true, dyn)
	} else {
		res := xaGtypUnifyLoop([]any{alCons(t1, t2)}, alHead(dyn))
		return alCons(alHead(res), alCons(alTail(res), alTail(dyn)))
	}
}

// Directionally checks that actual type `ta` satisfies expected type `tk`: allows a `vecp`-refined rigid
// parameter `("tp" a "vec")` to upcast to `"vec"`, `(vec any)`, or `(? vec)` without unifying in reverse.
func xaGtypCompatOne(ta any, tk any, dyn any) any {
	subst := alHead(dyn)
	da := xaGtypDeref(ta, subst)
	dk := xaGtypDeref(tk, subst)
	dk0 := func() any { if (pairp(dk) && alEqual(alHead(dk), "?")) { return xaGtypDeref(nth(1, dk), subst) }; return dk }()
	if (alTruthy(xaGtypVecTpP(da)) && alTruthy(xaGtypVecAnyP(dk0, subst))) {
		return alCons(true, dyn)
	} else {
		return xaGtypUnifyOne(ta, tk, dyn)
	}
}

// Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0` as written (bound
// unification variables are not followed), visiting at most 4x `xa-gtyp-size-lim` cons cells (past that, `t`).
func xaGtypLitBotP(t0 any) any {
	return xaGtypLitBotLoop([]any{t0}, 0)
}

// Worker of `xa-gtyp-lit-bot-p` walking every cons cell of the pending terms `stk`.
func xaGtypLitBotLoop(stk any, n any) any {
	if (stk == nil) {
		return nil
	} else if (n > (4 * xaGtypSizeLim())) {
		return true
	} else if pairp(alHead(stk)) {
		return xaGtypLitBotLoop(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), (n + 1))
	} else if alEqual(alHead(stk), "__err__") {
		return true
	} else {
		return xaGtypLitBotLoop(alTail(stk), (n + 1))
	}
}

// Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0`, also inside the
// bindings `subst` gives its unification variables (bounded like `xa-gtyp-lit-bot-p`).
func xaGtypHasBotP(t0 any, subst any) any {
	return xaGtypHasBotLoop([]any{t0}, subst, 0, nil)
}

// Worker of `xa-gtyp-has-bot-p`; a bound `("uv" id)` cell also queues the binding it dereferences to, once per variable
// (`seen`), so a binding shared through an exponential DAG of variables is walked a single time.
func xaGtypHasBotLoop(stk any, subst any, n any, seen any) any {
	if (stk == nil) {
		return nil
	} else if (n > (4 * xaGtypSizeLim())) {
		return true
	} else if pairp(alHead(stk)) {
		x := alHead(stk)
		s1 := alCons(alHead(x), alCons(alTail(x), alTail(stk)))
		uvp := (alEqual(alHead(x), "uv") && pairp(alTail(x)))
		key := func() any { if alTruthy(uvp) { return xaGtypUvKey(nth(1, x)) }; return nil }()
		if (alTruthy(uvp) && (!(xaSbHasP(key, seen) == nil))) {
			return xaGtypHasBotLoop(alTail(stk), subst, (n + 1), seen)
		} else if alTruthy(uvp) {
			d := xaGtypDeref(x, subst)
			return xaGtypHasBotLoop(
				func() any { if (pairp(d) && alEqual(alHead(d), "uv")) { return alTail(stk) }; return alCons(d, alTail(stk)) }(),
				subst,
				(n + 1),
				xaAvlPut(key, true, seen),
			)
		} else {
			return xaGtypHasBotLoop(s1, subst, (n + 1), seen)
		}
	} else if alEqual(alHead(stk), "__err__") {
		return true
	} else {
		return xaGtypHasBotLoop(alTail(stk), subst, (n + 1), seen)
	}
}

// Bottom-filling retention for a check that accepted actual `a` into the expected or accumulated type `e`. The unifier
// lets a bottom slot (`"__err__"`: a phantom `None` payload, a provably empty list) accept any value, so a check that
// keeps `e` keeps it with each bottom slot replaced by `a`'s matching slot; otherwise `car`, `Some-v` and friends
// would read a concrete (say `!io`-carrying) value back as bottom, which every type accepts. Slots `a` does not line
// up with become gradual `any`, and function parameters keep `e`'s (contravariant) types.
func xaGtypBotFill(a any, e any, subst any) any {
	return xaGtypBotFillEv(a, e, subst, nil, 0, nil)
}

// Constraint form of `xa-gtyp-bot-fill` for a value of type `e` (a bound variable's binding) that flowed into `a`: each
// bottom slot takes `a`'s matching slot, so later values for the variable must also fit it, while slots `a` leaves
// unknown or unaligned stay bottom, as `a` constrains nothing there.
func xaGtypBotNarrow(a any, e any, subst any) any {
	return xaGtypBotFillEv(a, e, subst, nil, 0, true)
}

// Worker of `xa-gtyp-bot-fill` / `xa-gtyp-bot-narrow` (`cm`) over the continuation stack `kstk`, counting visited nodes
// in `n`.
func xaGtypBotFillEv(a any, e any, subst any, kstk any, n any, cm any) any {
	n1 := (n + 1)
	_c := xaGtypSizeChk(n1, (4 * xaGtypSizeLim()))
	de := xaGtypDeref(e, subst)
	d0 := xaGtypDeref(a, subst)
	da := func() any { if alEqual(d0, "__het__") { return nil }; return d0 }()
	if alEqual(de, "__err__") {
		return xaGtypBotFillCont(
			func() any { if (alTruthy(cm) && (da == nil)) { return "__err__" }; return da }(),
			subst,
			kstk,
			n1,
			cm,
		)
	} else if ((!pairp(de)) || (xaGtypHasBotP(de, subst) == nil)) {
		return xaGtypBotFillCont(de, subst, kstk, n1, cm)
	} else if (alEqual(alHead(de), "g") || alEqual(alHead(de), "m")) {
		args := nth(2, de)
		dh := xaGtypBotFillSameHead(de, da, subst)
		as := xaGtypBotFillAlign(de, dh, subst)
		if (!pairp(args)) {
			return xaGtypBotFillCont([]any{alHead(de), nth(1, de), args}, subst, kstk, n1, cm)
		} else if (alTruthy(cm) && (as == nil) && (!(da == nil))) {
			return xaGtypBotFillCont(func() any { if pairp(dh) { return dh }; return da }(), subst, kstk, n1, cm)
		} else {
			return xaGtypBotFillEv(
				alHead(as),
				alHead(args),
				subst,
				alCons([]any{
					0,
					alHead(de),
					nth(1, de),
					nil,
					alTail(as),
					alTail(args),
					xaNthSafe(3, de),
					xaGtypBotFillAlits(de, dh),
				}, kstk),
				n1,
				cm,
			)
		}
	} else if alEqual(alHead(de), "?") {
		return xaGtypBotFillEv(
			func() any {
				if (pairp(da) && alEqual(alHead(da), "?")) {
					return nth(1, da)
				} else if alEqual(da, "nil") {
					return "__err__"
				} else {
					return da
				}
			}(),
			nth(1, de),
			subst,
			alCons([]any{1, xaNthSafe(2, de)}, kstk),
			n1,
			cm,
		)
	} else if alEqual(alHead(de), "fn") {
		return xaGtypBotFillEv(
			func() any {
				if (pairp(da) &&
					alEqual(alHead(da), "fn") &&
					alEqual(xaListLen(nth(1, da)), xaListLen(nth(1, de)))) {
					return nth(2, da)
				} else {
					return nil
				}
			}(),
			nth(2, de),
			subst,
			alCons([]any{2, nth(1, de), xaGtypFnEff(de)}, kstk),
			n1,
			cm,
		)
	} else if (alEqual(alHead(de), "values") && pairp(nth(1, de))) {
		ts := nth(1, de)
		as := func() any {
			if (pairp(da) &&
				alEqual(alHead(da), "values") &&
				alEqual(xaListLen(nth(1, da)), xaListLen(nth(1, de)))) {
				return nth(1, da)
			} else {
				return nil
			}
		}()
		return xaGtypBotFillEv(
			alHead(as),
			alHead(ts),
			subst,
			alCons([]any{3, nil, alTail(as), alTail(ts), xaNthSafe(2, de)}, kstk),
			n1,
			cm,
		)
	} else if alTruthy(xaGtypVnP(de)) {
		return xaGtypBotFillEv(
			func() any {
				if (alTruthy(xaGtypVnP(da)) && alEqual(nth(1, da), nth(1, de))) {
					return nth(2, da)
				} else if (pairp(da) &&
					alEqual(alHead(da), "g") &&
					alEqual(nth(1, da), "vec") &&
					alEqual(xaListLen(nth(2, da)), 1)) {
					return alHead(nth(2, da))
				} else {
					return nil
				}
			}(),
			nth(2, de),
			subst,
			alCons([]any{4, nth(1, de), nth(3, de), xaNthSafe(4, de)}, kstk),
			n1,
			cm,
		)
	} else if (alEqual(alHead(de), "h") && pairp(xaNthSafe(2, de))) {
		ls := nth(2, de)
		as := xaGtypBotFillHlits(de, da)
		if pairp(as) {
			return xaGtypBotFillEv(
				alHead(as),
				alHead(ls),
				subst,
				alCons([]any{5, nth(1, de), nil, alTail(as), alTail(ls)}, kstk),
				n1,
				cm,
			)
		} else if (alTruthy(cm) && (!(da == nil))) {
			return xaGtypBotFillCont(da, subst, kstk, n1, cm)
		} else {
			return xaGtypBotFillCont(
				func() any { if alTruthy(cm) { return de }; return []any{"h", nth(1, de)} }(),
				subst,
				kstk,
				n1,
				cm,
			)
		}
	} else if (alTruthy(cm) && (!(da == nil))) {
		return xaGtypBotFillCont(da, subst, kstk, n1, cm)
	} else {
		return xaGtypBotFillCont(
			func() any { if alTruthy(cm) { return de }; return nil }(),
			subst,
			kstk,
			n1,
			cm,
		)
	}
}

// Continuation step of `xa-gtyp-bot-fill-ev` rebuilding `"g"`/`"m"` (arguments, then vector literal slots, which are
// dropped when they hold bottom and `a` has no matching slots, unless `cm`), `"?"`, `"fn"`, `"values"`, `"vn"` and `"h"`
// terms.
func xaGtypBotFillCont(val any, subst any, kstk any, n any, cm any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(3, fr))
			as := nth(4, fr)
			es := nth(5, fr)
			lits := nth(6, fr)
			alits := nth(7, fr)
			if pairp(es) {
				return xaGtypBotFillEv(
					alHead(as),
					alHead(es),
					subst,
					alCons([]any{0, nth(1, fr), nth(2, fr), ndone, alTail(as), alTail(es), lits, alits}, rem),
					n,
					cm,
				)
			} else if (lits == nil) {
				return xaGtypBotFillCont([]any{nth(1, fr), nth(2, fr), reverse(ndone)}, subst, rem, n, cm)
			} else if ((!pairp(lits)) || (xaGtypHasBotP(lits, subst) == nil)) {
				return xaGtypBotFillCont([]any{nth(1, fr), nth(2, fr), reverse(ndone), lits}, subst, rem, n, cm)
			} else if pairp(alits) {
				return xaGtypBotFillEv(
					alHead(alits),
					alHead(lits),
					subst,
					alCons([]any{6, nth(1, fr), nth(2, fr), reverse(ndone), nil, alTail(alits), alTail(lits)}, rem),
					n,
					cm,
				)
			} else if alTruthy(cm) {
				return xaGtypBotFillCont([]any{nth(1, fr), nth(2, fr), reverse(ndone), lits}, subst, rem, n, cm)
			} else {
				return xaGtypBotFillCont([]any{nth(1, fr), nth(2, fr), reverse(ndone)}, subst, rem, n, cm)
			}
		} else if alEqual(kind, 1) {
			return xaGtypBotFillCont(xaGtypMkOptK(val, nth(1, fr)), subst, rem, n, cm)
		} else if alEqual(kind, 2) {
			return xaGtypBotFillCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), subst, rem, n, cm)
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			as := nth(2, fr)
			es := nth(3, fr)
			expl := nth(4, fr)
			if pairp(es) {
				return xaGtypBotFillEv(
					alHead(as),
					alHead(es),
					subst,
					alCons([]any{3, ndone, alTail(as), alTail(es), expl}, rem),
					n,
					cm,
				)
			} else {
				return xaGtypBotFillCont(
					func() any { if alTruthy(expl) { return []any{"values", reverse(ndone), true} }; return []any{"values", reverse(ndone)} }(),
					subst,
					rem,
					n,
					cm,
				)
			}
		} else if alEqual(kind, 4) {
			return xaGtypBotFillCont(xaGtypMkVnK(nth(1, fr), val, nth(2, fr), nth(3, fr)), subst, rem, n, cm)
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(2, fr))
			as := nth(3, fr)
			es := nth(4, fr)
			if pairp(es) {
				return xaGtypBotFillEv(
					alHead(as),
					alHead(es),
					subst,
					alCons([]any{5, nth(1, fr), ndone, alTail(as), alTail(es)}, rem),
					n,
					cm,
				)
			} else {
				return xaGtypBotFillCont([]any{"h", nth(1, fr), reverse(ndone)}, subst, rem, n, cm)
			}
		} else {
			ndone := alCons(val, nth(4, fr))
			as := nth(5, fr)
			es := nth(6, fr)
			if pairp(es) {
				return xaGtypBotFillEv(
					alHead(as),
					alHead(es),
					subst,
					alCons([]any{6, nth(1, fr), nth(2, fr), nth(3, fr), ndone, alTail(as), alTail(es)}, rem),
					n,
					cm,
				)
			} else {
				return xaGtypBotFillCont([]any{nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)}, subst, rem, n, cm)
			}
		}
	}
}

// Slot types of actual `da` lined up with the type arguments of the `"g"`/`"m"` term `de` for `xa-gtyp-bot-fill`: the
// same constructor's arguments, the head of a one-cell `(pair A nil)` for a list element, a list's element and the
// list itself for a pair, or a vector literal's slots for a tuple; nil (every slot unknown) otherwise.
func xaGtypBotFillAlign(de any, da any, subst any) any {
	args := nth(2, de)
	nm := nth(1, de)
	if (!pairp(da)) {
		return nil
	} else if ((alEqual(alHead(da), "g") || alEqual(alHead(da), "m")) &&
		alEqual(nth(1, da), nm) &&
		alEqual(xaListLen(nth(2, da)), xaListLen(args))) {
		return nth(2, da)
	} else if (alEqual(nm, "list") &&
		alEqual(xaListLen(args), 1) &&
		alEqual(alHead(da), "g") &&
		alEqual(nth(1, da), "pair") &&
		alEqual(xaListLen(nth(2, da)), 2) &&
		alEqual(xaGtypDeref(nth(1, nth(2, da)), subst), "nil")) {
		return []any{nth(0, nth(2, da))}
	} else if (alEqual(nm, "pair") &&
		alEqual(xaListLen(args), 2) &&
		alEqual(alHead(da), "g") &&
		alEqual(nth(1, da), "list") &&
		alEqual(xaListLen(nth(2, da)), 1)) {
		return []any{alHead(nth(2, da)), da}
	} else if (alEqual(nm, "tuple") &&
		alEqual(alHead(da), "g") &&
		alEqual(nth(1, da), "vec") &&
		pairp(xaNthSafe(3, da)) &&
		alEqual(xaListLen(nth(3, da)), xaListLen(args))) {
		return nth(3, da)
	} else if (alEqual(nm, "tuple") &&
		alEqual(alHead(da), "h") &&
		alEqual(nth(1, da), "vec") &&
		pairp(xaNthSafe(2, da)) &&
		alEqual(xaListLen(nth(2, da)), xaListLen(args))) {
		return nth(2, da)
	} else {
		return nil
	}
}

// The part of the other side `da` that lines up with the `"g"`/`"m"` term `de` in `xa-gtyp-bot-fill-ev`: the payload of a
// nullable `(? T)`, the only closed-union member with `de`'s constructor and name (nil when none or several), or `da`.
func xaGtypBotFillSameHead(de any, da any, subst any) any {
	if (pairp(da) && alEqual(alHead(da), "?")) {
		return xaGtypBotFillSameHead(de, xaGtypDeref(nth(1, da), subst), subst)
	} else if alTruthy(xaGtypOrP(da)) {
		return xaGtypBotFillOrMember(de, nth(1, da), subst, nil)
	} else {
		return da
	}
}

// The only member of the closed union `ms` sharing the constructor and name of the `"g"`/`"m"` term `de` (the one met so
// far is `found`), else nil.
func xaGtypBotFillOrMember(de any, ms any, subst any, found any) any {
	if (ms == nil) {
		return found
	} else {
		m := xaGtypDeref(alHead(ms), subst)
		if (!(pairp(m) &&
			(alEqual(alHead(m), "g") || alEqual(alHead(m), "m")) &&
			alEqual(nth(1, m), nth(1, de)))) {
			return xaGtypBotFillOrMember(de, alTail(ms), subst, found)
		} else if (found == nil) {
			return xaGtypBotFillOrMember(de, alTail(ms), subst, m)
		} else {
			return nil
		}
	}
}

// Literal slot types of actual `da` lined up with the literal slot list of the `"g"`/`"m"` vector term `de`, else nil.
func xaGtypBotFillAlits(de any, da any) any {
	ls := xaNthSafe(3, de)
	if ((!pairp(ls)) || (!pairp(da))) {
		return nil
	} else if ((alEqual(alHead(da), "g") || alEqual(alHead(da), "m")) &&
		pairp(xaNthSafe(3, da)) &&
		alEqual(xaListLen(nth(3, da)), xaListLen(ls))) {
		return nth(3, da)
	} else if (alEqual(alHead(da), "h") &&
		alEqual(nth(1, da), nth(1, de)) &&
		pairp(xaNthSafe(2, da)) &&
		alEqual(xaListLen(nth(2, da)), xaListLen(ls))) {
		return nth(2, da)
	} else {
		return nil
	}
}

// Slot types of actual `da` lined up with the recorded slots of the heterogeneous vector term `de`, else nil (a
// heterogeneous list records a set of distinct element types, which has no slots to line up).
func xaGtypBotFillHlits(de any, da any) any {
	ls := nth(2, de)
	if ((!(alEqual(nth(1, de), "vec"))) || (!pairp(da))) {
		return nil
	} else if (alEqual(alHead(da), "h") &&
		alEqual(nth(1, da), "vec") &&
		pairp(xaNthSafe(2, da)) &&
		alEqual(xaListLen(nth(2, da)), xaListLen(ls))) {
		return nth(2, da)
	} else if ((alEqual(alHead(da), "g") || alEqual(alHead(da), "m")) &&
		alEqual(nth(1, da), "vec") &&
		pairp(xaNthSafe(3, da)) &&
		alEqual(xaListLen(nth(3, da)), xaListLen(ls))) {
		return nth(3, da)
	} else if (alEqual(alHead(da), "g") &&
		alEqual(nth(1, da), "tuple") &&
		alEqual(xaListLen(nth(2, da)), xaListLen(ls))) {
		return nth(2, da)
	} else {
		return nil
	}
}

// The expected type a container update checks its value `ta` against: the element, slot, key or value type `tk` with
// its bottom slots filled from `ta` (`xa-gtyp-bot-keep`, `any` for an unknown value), since the update keeps that
// filled type; `tk` itself when it holds no bottom.
func xaGtypBotExp(ta any, tk any, subst any) any {
	if alTruthy(xaGtypHasBotP(tk, subst)) {
		return xaGtypBotKeep(ta, tk, subst)
	} else {
		return tk
	}
}

// The type a check keeps after accepting actual `ta` into the expected or accumulated type `tk`: `tk` resolved, with
// its bottom slots filled from `ta` (`xa-gtyp-bot-fill`) when it has any.
func xaGtypBotKeep(ta any, tk any, subst any) any {
	rk := xaGtypResolveEval(tk, subst, nil)
	if alTruthy(xaGtypLitBotP(rk)) {
		return xaGtypResolveEval(xaGtypBotFill(ta, rk, subst), subst, nil)
	} else {
		return rk
	}
}

// Tuple slot types after `vec-set`/`put` stores a value of type `tval` at slot `ridx` (at every slot when `ridx` is
// nil, a non-constant index): each such slot keeps its type with bottom slots filled from `tval` (`xa-gtyp-bot-keep`).
func xaGtypBotKeepSlots(ts any, tval any, ridx any, i any, subst any, acc any) any {
	if (ts == nil) {
		return reverse(acc)
	} else {
		return xaGtypBotKeepSlots(
			alTail(ts),
			tval,
			ridx,
			(i + 1),
			subst,
			alCons(func() any { if ((ridx == nil) || alEqual(i, ridx)) { return xaGtypBotKeep(tval, alHead(ts), subst) }; return alHead(ts) }(), acc),
		)
	}
}

// The last unification variable on the binding chain from the bound variable term `tp`: the one bound to a term that
// is not itself a bound variable, whose binding every alias on the chain shares.
func xaGtypUvChainEnd(tp any, subst any) any {
	v := alGet(subst, xaGtypUvKey(nth(1, tp)))
	if (pairp(v) &&
		alEqual(alHead(v), "uv") &&
		pairp(alTail(v)) &&
		(!(alGet(subst, xaGtypUvKey(nth(1, v))) == nil))) {
		return xaGtypUvChainEnd(v, subst)
	} else {
		return tp
	}
}

// True when the raw ACTUAL term `r` of a unifier pair is a bound, non-rigid unification variable whose binding `tb`
// holds bottom (`xa-gtyp-has-bot-p`) and its values flow into a known receiver `to` (neither `any`, bottom,
// `"__het__"` nor an open variable): the variable is then narrowed to the receiver's slot types once the pair unifies
// (`xa-gtyp-bot-rebind-push`), so a later value cannot refill a slot a receiver already constrained.
func xaGtypBotRebindP(r any, to_2 any, tb any, subst any) any {
	return alAnd(
		pairp(r),
		func() any {
			return alAnd(
				alEqual(alHead(r), "uv"),
				func() any {
					return alAnd(
						pairp(alTail(r)),
						func() any {
							return alAnd(
								(!(alGet(subst, xaGtypUvKey(nth(1, r))) == nil)),
								func() any {
									return alAnd(
										(xaGtypRigidRawP(r, subst) == nil),
										func() any {
											return alAnd(
												(!(to_2 == nil)),
												func() any {
													return alAnd(
														(!(alEqual(to_2, "__err__"))),
														func() any {
															return alAnd(
																(!(alEqual(to_2, "__het__"))),
																func() any {
																	return alAnd(
																		(!(pairp(to_2) && alEqual(alHead(to_2), "uv"))),
																		func() any {
																			return alAnd(
																				(!(pairp(tb) && alEqual(alHead(tb), "uv"))),
																				func() any {
																					return xaGtypHasBotP(tb, subst)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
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

// Queues the `'xa-gtyp-bot-rebind` marker below a pair (it runs once the pair unified) narrowing the actual-side
// variable of `(car pr)` to the receiver `t2` (`xa-gtyp-bot-narrow`), so `(app (None) pf (Some r))` of
// `(def (app A) ((x A) (f (fn (A) i64)) (y A)) ...)` cannot hand an `!io` router to a `pf` typed for `!pure` ones.
func xaGtypBotRebindPush(pr any, t1 any, t2 any, subst any, rem any) any {
	return alCons(alCons(alSym("xa-gtyp-bot-rebind"), []any{alSym("bot"), nth(1, xaGtypUvChainEnd(alHead(pr), subst)), t2, t1, true}), rem)
}

// True when `h` is a heterogeneous vector literal type recording its per-slot types, which a tuple check reads as
// exact slot claims (so an h-vec may only take in vectors whose slots satisfy them).
func xaGtypHetVecSlotsP(h any) any {
	return (pairp(h) && alEqual(alHead(h), "h") && alEqual(nth(1, h), "vec") && pairp(xaNthSafe(2, h)))
}

// Joins two optional function effect annotations (`nil` if either is unconstrained, else bitwise union of caps and union of evars).
func xaGtypJoinEff(e1 any, e2 any) any {
	if ((e1 == nil) || (e2 == nil)) {
		return nil
	} else {
		return []any{"eff", (nth(1, e1) | nth(1, e2)), xaFncapUnionCaps(nth(2, e1), nth(2, e2))}
	}
}

// Joins `"nil"` with a dereferenced type `t0`: preserves `nil`/`bool`/`list`/`(? T)`, widens 1-element
// `("g" "pair" (A "nil"))` to `(list A)`, and produces `(? T)` under `--strict-types` or gradual `any` otherwise.
func xaGtypJoinNilWith(t0 any, strictP any) any {
	if (alEqual(t0, "nil") || alEqual(t0, "bool") || alEqual(t0, "list")) {
		return t0
	} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
		return t0
	} else if (pairp(t0) &&
		(alEqual(alHead(t0), "g") || alEqual(alHead(t0), "h")) &&
		alEqual(nth(1, t0), "list")) {
		return t0
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		alEqual(nth(1, t0), "pair") &&
		alEqual(nth(1, nth(2, t0)), "nil")) {
		return []any{"g", "list", []any{nth(0, nth(2, t0))}}
	} else if alTruthy(strictP) {
		return xaGtypMkOpt(t0)
	} else {
		return nil
	}
}

// Reports whether parameter type `ta` is a definite subtype of `tb`, so a contravariant parameter meet can keep the
// stricter side: a non-empty `(pair A (list A))` under `(list A)`, bare `pair` under `list`, and `T` under `(? T)`.
func xaGtypParamSubP(ta any, tb any, subst any) any {
	da := xaGtypDeref(ta, subst)
	db := xaGtypDeref(tb, subst)
	if ((da == nil) || (db == nil)) {
		return nil
	} else if (pairp(db) && alEqual(alHead(db), "?")) {
		return alEqual(xaGtypResolveEval(da, subst, nil), xaGtypResolveEval(nth(1, db), subst, nil))
	} else if (pairp(da) &&
		alEqual(alHead(da), "g") &&
		alEqual(nth(1, da), "pair") &&
		alEqual(xaListLen(nth(2, da)), 2) &&
		pairp(db) &&
		alEqual(alHead(db), "g") &&
		alEqual(nth(1, db), "list") &&
		alEqual(xaListLen(nth(2, db)), 1)) {
		return (alEqual(xaGtypResolveEval(nth(0, nth(2, da)), subst, nil), xaGtypResolveEval(alHead(nth(2, db)), subst, nil)) &&
			alEqual(xaGtypResolveEval(nth(1, nth(2, da)), subst, nil), xaGtypResolveEval(db, subst, nil)))
	} else if (alEqual(da, "pair") && alEqual(db, "list")) {
		return true
	} else {
		return nil
	}
}

// Contravariant meet of a `(list E)` parameter with a non-empty `(pair A B)` one, in either order, as `(type . dyn)`:
// the pair side when it fits the list side (its head into `E` and its tail into `(list E)`, `xa-gtyp-unify-one`),
// so every argument it admits suits both functions; nil for other shapes or when it does not fit, leaving the
// general unification of `xa-gtyp-meet-param-list`. Keeping the pair side unchecked would let
// `(if c f1 f2)` of `f1 ((xs (list (Router !pure))))` and `f2 ((p (pair (Router !io) (list (Router !io)))))` take an
// `!io` router for `f1`, or a `(pair str (list str))` for a `(list i64)`.
func xaGtypMeetListPair(da any, db any, dyn any) any {
	if alTruthy(xaGtypListPairShapesP(da, db)) {
		return xaGtypMeetPairFit(db, da, dyn)
	} else if alTruthy(xaGtypListPairShapesP(db, da)) {
		return xaGtypMeetPairFit(da, db, dyn)
	} else {
		return nil
	}
}

// True when `dl` is a `("g" "list" (E))` term and `dp` a `("g" "pair" (A B))` term.
func xaGtypListPairShapesP(dl any, dp any) any {
	return (pairp(dl) &&
		alEqual(alHead(dl), "g") &&
		alEqual(nth(1, dl), "list") &&
		alEqual(xaListLen(nth(2, dl)), 1) &&
		pairp(dp) &&
		alEqual(alHead(dp), "g") &&
		alEqual(nth(1, dp), "pair") &&
		alEqual(xaListLen(nth(2, dp)), 2))
}

// `(dp . dyn)`, `dp` resolved, when the pair parameter type `dp` unifies into the list parameter type `dl`, else nil.
func xaGtypMeetPairFit(dp any, dl any, dyn any) any {
	ur := xaGtypUnifyOne(dp, dl, dyn)
	if alTruthy(alHead(ur)) {
		return alCons(xaGtypResolveEval(dp, alHead(alTail(ur)), nil), alTail(ur))
	} else {
		return nil
	}
}

// Computes the contravariant parameter meet of two function parameter lists for branch joins, returning `(params . dyn)` or `nil` when incompatible.
func xaGtypMeetParamList(p1 any, p2 any, dyn any, acc any) any {
	if (p1 == nil) {
		return alCons(reverse(acc), dyn)
	} else {
		subst := alHead(dyn)
		da := xaGtypDeref(alHead(p1), subst)
		db := xaGtypDeref(alHead(p2), subst)
		lp := xaGtypMeetListPair(da, db, dyn)
		if alEqual(da, db) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), dyn, alCons(da, acc))
		} else if (da == nil) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), dyn, alCons(db, acc))
		} else if (db == nil) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), dyn, alCons(da, acc))
		} else if alTruthy(xaGtypParamSubP(da, db, subst)) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), dyn, alCons(da, acc))
		} else if alTruthy(xaGtypParamSubP(db, da, subst)) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), dyn, alCons(db, acc))
		} else if (stringp(da) &&
			pairp(db) &&
			(alEqual(alHead(db), "g") || alEqual(alHead(db), "m")) &&
			alTruthy(xaGtypGradualCompatP(db, da))) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), dyn, alCons(db, acc))
		} else if (stringp(db) &&
			pairp(da) &&
			(alEqual(alHead(da), "g") || alEqual(alHead(da), "m")) &&
			alTruthy(xaGtypGradualCompatP(da, db))) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), dyn, alCons(da, acc))
		} else if (!(lp == nil)) {
			return xaGtypMeetParamList(alTail(p1), alTail(p2), alTail(lp), alCons(alHead(lp), acc))
		} else {
			u1 := xaGtypUnifyOne(da, db, dyn)
			if alTruthy(alHead(u1)) {
				dyn1 := alTail(u1)
				return xaGtypMeetParamList(
					alTail(p1),
					alTail(p2),
					dyn1,
					alCons(xaGtypResolveEval(da, alHead(dyn1), nil), acc),
				)
			} else {
				u2 := xaGtypUnifyOne(db, da, dyn)
				if alTruthy(alHead(u2)) {
					dyn1 := alTail(u2)
					return xaGtypMeetParamList(
						alTail(p1),
						alTail(p2),
						dyn1,
						alCons(xaGtypResolveEval(db, alHead(dyn1), nil), acc),
					)
				} else {
					return nil
				}
			}
		}
	}
}

// Unindexed widening of a length-indexed vector term, used when a branch join cannot keep the length.
func xaGtypVnWide(d any) any {
	if alEqual(nth(1, d), "vec") {
		return []any{"g", "vec", []any{nth(2, d)}}
	} else {
		return nth(1, d)
	}
}

// Joins a length-indexed vector with another type. The join never invents an element type: equal kind,
// element and length keep the index; a differing length keeps the element and drops the index; a differing
// element drops to the bare vector kind (which claims nothing about elements) or to gradual `any`.
func xaGtypJoinVn(d1 any, d2 any, subst any) any {
	if (alTruthy(xaGtypVnP(d1)) && alTruthy(xaGtypVnP(d2))) {
		if (alEqual(nth(1, d1), nth(1, d2)) == nil) {
			return nil
		} else if (alEqual(nth(2, d1), nth(2, d2)) == nil) {
			if alEqual(nth(1, d1), "vec") {
				return nil
			} else {
				return nth(1, d1)
			}
		} else if alEqual(nth(3, d1), nth(3, d2)) {
			return xaGtypMkVnK(
				nth(1, d1),
				nth(2, d1),
				nth(3, d1),
				alOr(xaNthSafe(4, d1), func() any { return xaNthSafe(4, d2) }),
			)
		} else {
			return xaGtypVnWide(d1)
		}
	} else if alTruthy(xaGtypVnP(d1)) {
		return xaGtypJoinVnOne(d1, d2, subst)
	} else {
		return xaGtypJoinVnOne(d2, d1, subst)
	}
}

// Element term of a non-indexed vector partner (`(vec T)`), or the marker `'none` when the partner claims
// nothing about its elements, so a join can tell "unknown element" from "different element".
func xaGtypJoinVnOtherElem(dother any) any {
	if (pairp(dother) &&
		alEqual(alHead(dother), "g") &&
		alEqual(nth(1, dother), "vec") &&
		alEqual(xaListLen(nth(2, dother)), 1)) {
		return alHead(nth(2, dother))
	} else {
		return alSym("none")
	}
}

// Joins a length-indexed vector `dv` with a non-indexed partner. A bare vector kind claims nothing at all,
// so the gradual join keeps `dv`'s element and length as an INFERRED index (static index rejection stays
// off, the runtime guard stays on), unless that element makes a definite effect claim (`xa-gtyp-eff-claim-p`
// under `subst`): the bare branch's unknown elements would then pass for `(Router !pure)`, so the join drops to
// the bare kind. A `(vec T)` partner with the same element keeps that element and drops only the length;
// anything else falls back to the common kind, which claims nothing about elements.
func xaGtypJoinVnOne(dv any, dother any, subst any) any {
	oe := xaGtypJoinVnOtherElem(dother)
	if (alEqual(dother, nth(1, dv)) &&
		alEqual(dother, "vec") &&
		alTruthy(xaGtypClaimBotP([]any{[]any{"?", nth(2, dv)}}, subst))) {
		return "vec"
	} else if alEqual(dother, nth(1, dv)) {
		return xaGtypMkVnK(nth(1, dv), nth(2, dv), nth(3, dv), alSym("inf"))
	} else if (alEqual(nth(1, dv), "vec") && (!(alEq(oe, alSym("none")))) && alEqual(oe, nth(2, dv))) {
		return dother
	} else if (alEqual(nth(1, dv), "vec") &&
		pairp(dother) &&
		alEqual(alHead(dother), "g") &&
		alEqual(nth(1, dother), "vec")) {
		return "vec"
	} else if (alEqual(nth(1, dv), "vec") &&
		pairp(dother) &&
		alEqual(alHead(dother), "h") &&
		alEqual(nth(1, dother), "vec")) {
		return "vec"
	} else {
		return nil
	}
}

// Drops the length index from a vector term, leaving the unindexed shape the sequence builtins match on,
// so a term whose length was merely INFERRED (`(i64-vec-from-list (list 1 2))`) is still accepted wherever
// its unindexed kind is; non-indexed terms pass through untouched.
func xaGtypVnUnindex(t0 any) any {
	if alTruthy(xaGtypVnP(t0)) {
		return xaGtypVnWide(t0)
	} else {
		return t0
	}
}

// Explicit-stack gradual join of two types (bounded by 4x `xa-gtyp-size-lim` visited nodes): widens `(any, T)` to `any`,
// preserves explicit `(? T)`, joins `"nil"` via `xa-gtyp-join-nil-with`, joins `"values"`, `"g"`, `"fn"` and same-length
// heterogeneous vector literal slots element-wise, unifies `"uv"`s, rejects two differing nominal effect arguments outright
// (invariant), splits differing `(pid M)` to a closed union (`xa-gtyp-pid-split-p`), merges heterogeneous list literal
// element types (`xa-gtyp-het-list-join`), and otherwise keeps the side the other unifies into, bottom-filled.
func xaGtypJoinEval(t1 any, t2 any, kstk any, dyn any, n any, strictP any) any {
	n1 := (n + 1)
	_c := xaGtypSizeChk(n1, (4 * xaGtypSizeLim()))
	subst := alHead(dyn)
	d1 := xaGtypDeref(t1, subst)
	d2 := xaGtypDeref(t2, subst)
	if alEqual(d1, "__err__") {
		return xaGtypJoinCont(d2, kstk, dyn, n1, strictP)
	} else if alEqual(d2, "__err__") {
		return xaGtypJoinCont(d1, kstk, dyn, n1, strictP)
	} else if ((d1 == nil) && pairp(d2) && alEqual(alHead(d2), "eff")) {
		return xaGtypJoinCont(d2, kstk, dyn, n1, strictP)
	} else if ((d2 == nil) && pairp(d1) && alEqual(alHead(d1), "eff")) {
		return xaGtypJoinCont(d1, kstk, dyn, n1, strictP)
	} else if ((d1 == nil) || (d2 == nil)) {
		return xaGtypJoinCont(xaGtypJoinAnyClaim(d1, d2, subst), kstk, dyn, n1, strictP)
	} else if alEqual(d1, "nil") {
		return xaGtypJoinCont(xaGtypJoinNilWith(d2, strictP), kstk, dyn, n1, strictP)
	} else if alEqual(d2, "nil") {
		return xaGtypJoinCont(xaGtypJoinNilWith(d1, strictP), kstk, dyn, n1, strictP)
	} else if (pairp(d1) && alEqual(alHead(d1), "?") && pairp(d2) && alEqual(alHead(d2), "?")) {
		return xaGtypJoinEval(
			nth(1, d1),
			nth(1, d2),
			alCons([]any{4, alAnd(xaNthSafe(2, d1), func() any { return xaNthSafe(2, d2) })}, kstk),
			dyn,
			n1,
			strictP,
		)
	} else if (pairp(d1) && alEqual(alHead(d1), "?")) {
		return xaGtypJoinEval(nth(1, d1), d2, alCons([]any{4, xaNthSafe(2, d1)}, kstk), dyn, n1, strictP)
	} else if (pairp(d2) && alEqual(alHead(d2), "?")) {
		return xaGtypJoinEval(d1, nth(1, d2), alCons([]any{4, xaNthSafe(2, d2)}, kstk), dyn, n1, strictP)
	} else if (pairp(d1) && alEqual(alHead(d1), "values") && pairp(d2) && alEqual(alHead(d2), "values")) {
		a1 := nth(1, d1)
		a2 := nth(1, d2)
		expl := ((!(xaNthSafe(2, d1) == nil)) || (!(xaNthSafe(2, d2) == nil)))
		if ((a1 == nil) && (a2 == nil)) {
			return xaGtypJoinCont(
				func() any { if alTruthy(expl) { return []any{"values", nil, true} }; return []any{"values", nil} }(),
				kstk,
				dyn,
				n1,
				strictP,
			)
		} else if (pairp(a1) && alEqual(xaListLen(a1), xaListLen(a2))) {
			return xaGtypJoinEval(
				alHead(a1),
				alHead(a2),
				alCons([]any{3, nil, alTail(a1), alTail(a2), expl}, kstk),
				dyn,
				n1,
				strictP,
			)
		} else {
			return xaGtypJoinCont(nil, kstk, dyn, n1, strictP)
		}
	} else if ((pairp(d1) && alEqual(alHead(d1), "values")) || (pairp(d2) && alEqual(alHead(d2), "values"))) {
		return xaGtypJoinCont(nil, kstk, dyn, n1, strictP)
	} else if ((pairp(d1) && alEqual(alHead(d1), "uv")) || (pairp(d2) && alEqual(alHead(d2), "uv"))) {
		ur := xaGtypUnifyOne(d1, d2, dyn)
		if alTruthy(alHead(ur)) {
			return xaGtypJoinCont(xaGtypResolveEval(d1, alHead(alTail(ur)), nil), kstk, alTail(ur), n1, strictP)
		} else {
			return xaGtypJoinCont(nil, kstk, dyn, n1, strictP)
		}
	} else if (pairp(d1) && alEqual(alHead(d1), "eff") && pairp(d2) && alEqual(alHead(d2), "eff")) {
		if alEqual(xaGtypFmtEff(d1), xaGtypFmtEff(d2)) {
			return xaGtypJoinCont(d1, kstk, dyn, n1, strictP)
		} else {
			panic(alCat("Type error: branches disagree on the invariant effect argument ", alCat(xaGtypFmtEff(d1), alCat(" vs ", xaGtypFmtEff(d2)))))
		}
	} else if (alTruthy(xaGtypOrP(d1)) || alTruthy(xaGtypOrP(d2))) {
		return xaGtypJoinCont(xaGtypMkOr([]any{d1, d2}), kstk, dyn, n1, strictP)
	} else if (alTruthy(xaGtypVnP(d1)) || alTruthy(xaGtypVnP(d2))) {
		return xaGtypJoinCont(xaGtypJoinVn(d1, d2, subst), kstk, dyn, n1, strictP)
	} else if (stringp(d1) && stringp(d2)) {
		s1 := xaGtypNormBase(d1)
		s2 := xaGtypNormBase(d2)
		return xaGtypJoinCont(
			func() any {
				if alEqual(s1, s2) {
					return s1
				} else if (!(xaGtypNumJoinBase(s1, s2) == nil)) {
					return xaGtypNumJoinBase(s1, s2)
				} else if ((alEqual(s1, "pair") && alEqual(s2, "list")) || (alEqual(s2, "pair") && alEqual(s1, "list"))) {
					return "list"
				} else if ((alEqual(s1, "vec") && alTruthy(xaTypIsStructP(s2))) ||
					(alEqual(s2, "vec") && alTruthy(xaTypIsStructP(s1)))) {
					return "vec"
				} else {
					return nil
				}
			}(),
			kstk,
			dyn,
			n1,
			strictP,
		)
	} else if (pairp(d1) && pairp(d2) && alEqual(alHead(d1), "tp") && alEqual(alHead(d2), "tp")) {
		return xaGtypJoinCont(
			func() any {
				if (!(alEqual(nth(1, d1), nth(1, d2)))) {
					return nil
				} else if (alTruthy(xaGtypVecTpP(d1)) && alTruthy(xaGtypVecTpP(d2))) {
					return d1
				} else {
					return []any{"tp", nth(1, d1)}
				}
			}(),
			kstk,
			dyn,
			n1,
			strictP,
		)
	} else if ((alTruthy(xaGtypVecTpP(d1)) && alTruthy(xaGtypVecAnyP(d2, subst))) ||
		(alTruthy(xaGtypVecTpP(d2)) && alTruthy(xaGtypVecAnyP(d1, subst)))) {
		return xaGtypJoinCont("vec", kstk, dyn, n1, strictP)
	} else if alTruthy(xaGtypPidSplitP(d1, d2, subst)) {
		return xaGtypJoinCont(xaGtypMkOr([]any{d1, d2}), kstk, dyn, n1, strictP)
	} else if (pairp(d1) &&
		pairp(d2) &&
		alEqual(alHead(d1), "g") &&
		alEqual(alHead(d2), "g") &&
		alEqual(nth(1, d1), nth(1, d2)) &&
		alEqual(xaListLen(nth(2, d1)), xaListLen(nth(2, d2))) &&
		pairp(nth(2, d1))) {
		a1 := xaGtypJoinEvArgs(nth(1, d1), nth(2, d1), nth(2, d2), 0, subst, nil)
		a2 := xaGtypJoinEvArgs(nth(1, d1), nth(2, d2), nth(2, d1), 0, subst, nil)
		return xaGtypJoinEval(
			alHead(a1),
			alHead(a2),
			alCons([]any{0, nth(1, d1), nil, alTail(a1), alTail(a2)}, kstk),
			dyn,
			n1,
			strictP,
		)
	} else if (pairp(d1) &&
		pairp(d2) &&
		alEqual(alHead(d1), "g") &&
		alEqual(alHead(d2), "g") &&
		alEqual(nth(1, d1), "list") &&
		alEqual(xaListLen(nth(2, d1)), 1) &&
		alEqual(nth(1, d2), "pair") &&
		alEqual(xaListLen(nth(2, d2)), 2)) {
		return xaGtypJoinEval([]any{"g", "pair", []any{alHead(nth(2, d1)), d1}}, d2, kstk, dyn, n1, strictP)
	} else if (pairp(d1) &&
		pairp(d2) &&
		alEqual(alHead(d1), "g") &&
		alEqual(alHead(d2), "g") &&
		alEqual(nth(1, d1), "pair") &&
		alEqual(xaListLen(nth(2, d1)), 2) &&
		alEqual(nth(1, d2), "list") &&
		alEqual(xaListLen(nth(2, d2)), 1)) {
		return xaGtypJoinEval(d1, []any{"g", "pair", []any{alHead(nth(2, d2)), d2}}, kstk, dyn, n1, strictP)
	} else if (pairp(d1) &&
		pairp(d2) &&
		alEqual(alHead(d1), "fn") &&
		alEqual(alHead(d2), "fn") &&
		alEqual(xaListLen(nth(1, d1)), xaListLen(nth(1, d2)))) {
		p1 := nth(1, d1)
		p2 := nth(1, d2)
		je := xaGtypJoinEff(xaGtypFnEff(d1), xaGtypFnEff(d2))
		mp := xaGtypMeetParamList(p1, p2, dyn, nil)
		if (!(mp == nil)) {
			return xaGtypJoinEval(
				nth(2, d1),
				nth(2, d2),
				alCons([]any{2, alHead(mp), je}, kstk),
				alTail(mp),
				n1,
				strictP,
			)
		} else if alTruthy(xaGtypSubstStrictP(subst)) {
			panic(alCat("Strict type error: branches join function types ", alCat(xaGtypFmtEval(d1, subst, nil), alCat(" and ", alCat(xaGtypFmtEval(d2, subst, nil), " whose parameter types admit no common argument")))))
		} else {
			return xaGtypJoinCont("fn", kstk, dyn, n1, strictP)
		}
	} else if (stringp(d2) &&
		pairp(d1) &&
		(alEqual(alHead(d1), "g") || alEqual(alHead(d1), "m")) &&
		alTruthy(xaGtypGradualCompatP(d1, d2))) {
		return xaGtypJoinCont(
			func() any {
				if alTruthy(xaGtypEffEraseBadP(d1, subst)) {
					return xaGtypMkOr([]any{d1, xaGtypNormBase(d2)})
				} else if ((!(strictP == nil)) &&
					alEq(xaGtypInvMode(nth(1, d1)), alSym("strict")) &&
					(xaGtypClaimBotP([]any{d1}, subst) == nil)) {
					return d1
				} else {
					return xaGtypNormBase(d2)
				}
			}(),
			kstk,
			dyn,
			n1,
			strictP,
		)
	} else if (stringp(d1) &&
		pairp(d2) &&
		(alEqual(alHead(d2), "g") || alEqual(alHead(d2), "m")) &&
		alTruthy(xaGtypGradualCompatP(d2, d1))) {
		return xaGtypJoinCont(
			func() any {
				if alTruthy(xaGtypEffEraseBadP(d2, subst)) {
					return xaGtypMkOr([]any{xaGtypNormBase(d1), d2})
				} else if ((!(strictP == nil)) &&
					alEq(xaGtypInvMode(nth(1, d2)), alSym("strict")) &&
					(xaGtypClaimBotP([]any{d2}, subst) == nil)) {
					return d2
				} else {
					return xaGtypNormBase(d1)
				}
			}(),
			kstk,
			dyn,
			n1,
			strictP,
		)
	} else if (stringp(d2) && pairp(d1) && alEqual(alHead(d1), "h") && alTruthy(xaGtypHetCompatStrP(d1, d2))) {
		return xaGtypJoinCont(xaGtypNormBase(d2), kstk, dyn, n1, strictP)
	} else if (stringp(d1) && pairp(d2) && alEqual(alHead(d2), "h") && alTruthy(xaGtypHetCompatStrP(d2, d1))) {
		return xaGtypJoinCont(xaGtypNormBase(d1), kstk, dyn, n1, strictP)
	} else if (pairp(d1) &&
		pairp(d2) &&
		alEqual(alHead(d1), "h") &&
		(alEqual(alHead(d2), "g") || alEqual(alHead(d2), "m")) &&
		alTruthy(xaGtypHetCompatGP(d1, d2, alHead(dyn)))) {
		return xaGtypJoinCont(d2, kstk, dyn, n1, strictP)
	} else if (pairp(d1) &&
		pairp(d2) &&
		alEqual(alHead(d2), "h") &&
		(alEqual(alHead(d1), "g") || alEqual(alHead(d1), "m")) &&
		alTruthy(xaGtypHetCompatGP(d2, d1, alHead(dyn)))) {
		return xaGtypJoinCont(d1, kstk, dyn, n1, strictP)
	} else if (pairp(d1) &&
		pairp(d2) &&
		alEqual(alHead(d1), "h") &&
		alEqual(alHead(d2), "h") &&
		alEqual(nth(1, d1), "list") &&
		alEqual(nth(1, d2), "list")) {
		return xaGtypJoinCont(xaGtypHetListJoin(d1, d2, subst), kstk, dyn, n1, strictP)
	} else if (alTruthy(xaGtypHetVecSlotsP(d1)) &&
		alTruthy(xaGtypHetVecSlotsP(d2)) &&
		alEqual(xaListLen(nth(2, d1)), xaListLen(nth(2, d2)))) {
		l1 := nth(2, d1)
		l2 := nth(2, d2)
		return xaGtypJoinEval(
			alHead(l1),
			alHead(l2),
			alCons([]any{5, nil, alTail(l1), alTail(l2)}, kstk),
			dyn,
			n1,
			strictP,
		)
	} else {
		ur := xaGtypUnifyOne(d1, d2, dyn)
		if alTruthy(alHead(ur)) {
			return xaGtypJoinCont(xaGtypBotKeep(d1, d2, alHead(alTail(ur))), kstk, alTail(ur), n1, strictP)
		} else {
			ur2 := xaGtypUnifyOne(d2, d1, dyn)
			if alTruthy(alHead(ur2)) {
				return xaGtypJoinCont(xaGtypBotKeep(d2, d1, alHead(alTail(ur2))), kstk, alTail(ur2), n1, strictP)
			} else {
				return xaGtypJoinCont(nil, kstk, dyn, n1, strictP)
			}
		}
	}
}

// Continuation step of `xa-gtyp-join-eval` rebuilding joined `"g"`, `"fn"`, `"values"`, heterogeneous vector and `"?"` type
// terms while threading node count `n`.
func xaGtypJoinCont(val any, kstk any, dyn any, n any, strictP any) any {
	if (kstk == nil) {
		return alCons(val, dyn)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(2, fr))
			r1 := nth(3, fr)
			r2 := nth(4, fr)
			if (r1 == nil) {
				return xaGtypJoinCont([]any{"g", nth(1, fr), reverse(ndone)}, rem, dyn, n, strictP)
			} else {
				return xaGtypJoinEval(
					alHead(r1),
					alHead(r2),
					alCons([]any{0, nth(1, fr), ndone, alTail(r1), alTail(r2)}, rem),
					dyn,
					n,
					strictP,
				)
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(1, fr))
			r1 := nth(2, fr)
			r2 := nth(3, fr)
			if (r1 == nil) {
				return xaGtypJoinEval(
					nth(4, fr),
					nth(5, fr),
					alCons([]any{2, reverse(ndone), nth(6, fr)}, rem),
					dyn,
					n,
					strictP,
				)
			} else {
				return xaGtypJoinEval(
					alHead(r1),
					alHead(r2),
					alCons([]any{1, ndone, alTail(r1), alTail(r2), nth(4, fr), nth(5, fr), nth(6, fr)}, rem),
					dyn,
					n,
					strictP,
				)
			}
		} else if alEqual(kind, 2) {
			return xaGtypJoinCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), rem, dyn, n, strictP)
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			r1 := nth(2, fr)
			r2 := nth(3, fr)
			expl := nth(4, fr)
			if (r1 == nil) {
				return xaGtypJoinCont(
					func() any { if alTruthy(expl) { return []any{"values", reverse(ndone), true} }; return []any{"values", reverse(ndone)} }(),
					rem,
					dyn,
					n,
					strictP,
				)
			} else {
				return xaGtypJoinEval(
					alHead(r1),
					alHead(r2),
					alCons([]any{3, ndone, alTail(r1), alTail(r2), expl}, rem),
					dyn,
					n,
					strictP,
				)
			}
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			r1 := nth(2, fr)
			r2 := nth(3, fr)
			if (r1 == nil) {
				return xaGtypJoinCont([]any{"h", "vec", reverse(ndone)}, rem, dyn, n, strictP)
			} else {
				return xaGtypJoinEval(
					alHead(r1),
					alHead(r2),
					alCons([]any{5, ndone, alTail(r1), alTail(r2)}, rem),
					dyn,
					n,
					strictP,
				)
			}
		} else {
			return xaGtypJoinCont(xaGtypMkOptK(val, nth(1, fr)), rem, dyn, n, strictP)
		}
	}
}

// Joins two branch types during generic inference: ignores `"__err__"`, unifies UVs, and widens gradual mismatches.
func xaGtypJoin2(t1 any, t2 any, dyn any) any {
	return xaGtypJoinEval(t1, t2, nil, dyn, 0, nil)
}

// Joins two branch types with explicit strictness flag `strict-p` (`t` promotes `"nil"` + `T` to `(? T)`).
func xaGtypJoin2Strict(t1 any, t2 any, dyn any, strictP any) any {
	return xaGtypJoinEval(t1, t2, nil, dyn, 0, strictP)
}

// Rebinds a local and replaces its variant/alias facts while advancing the binding version.
func xaGtypEnvRebind(vn any, tp any, alias any, env any) any {
	tm := xaAvlPut(vn, tp, alHead(env))
	vt0 := alTail(env)
	vkey := alCat(" ?ver:", vn)
	ver := xaSbGetVal(vkey, vt0)
	nver := func() any { if (alTruthy(ver) || alTruthy(xaSbHasP(vkey, vt0))) { return (ver + 1) }; return 1 }()
	vt1 := xaAvlPut(vn, nil, vt0)
	return alCons(tm, alPut(alPut(vt1, alCat(" ?al:", vn), alias), vkey, nver))
}

// Updates a variable's generic type and invalidates variant facts or aliases from its old binding.
func xaGtypEnvPut(vn any, tp any, env any) any {
	return xaGtypEnvRebind(vn, tp, nil, env)
}

// Binds `vn` to `tp` and records a version-checked immutable alias to `rhs` when `rhs` is an unmutated local symbol.
func xaGtypEnvPutAlias(vn any, tp any, rhs any, evalenv any, mset any, cenv any) any {
	alias := func() any {
		if (symbolp(rhs) && (!(rhs == nil)) && (xaSbHasP(vn, mset) == nil)) {
			rnm := alStr(rhs)
			if ((!(alEqual(rnm, vn))) &&
				(xaSbHasP(rnm, mset) == nil) &&
				alTruthy(xaSbHasP(rnm, alHead(evalenv)))) {
				evh := xaSbGet(alCat(" ?ver:", rnm), alTail(evalenv))
				return alCons(rnm, func() any { if (evh == nil) { return 0 }; return alTail(evh) }())
			} else {
				return nil
			}
		} else {
			return nil
		}
	}()
	return xaGtypEnvRebind(vn, tp, alias, cenv)
}

// Propagates an ADT variant refinement along version-checked immutable `let` aliases (e.g., `match` scrutinee temps).
func xaGtypRefineAliasChain(cur any, rt any, vfields any, env1 any, vt1 any, steps any) any {
	env2 := func() any { if (rt == nil) { return env1 }; return xaAvlPut(cur, rt, env1) }()
	vt2 := xaAvlPut(cur, vfields, vt1)
	ahit := func() any { if (steps <= 0) { return nil }; return xaAvlGet(alCat(" ?al:", cur), vt2) }()
	if ((ahit == nil) || (alTail(ahit) == nil)) {
		return alCons(env2, vt2)
	} else {
		tgt := alHead(alTail(ahit))
		ever := alTail(alTail(ahit))
		vh := xaAvlGet(alCat(" ?ver:", tgt), vt2)
		aver := func() any { if (vh == nil) { return 0 }; return alTail(vh) }()
		if alEqual(aver, ever) {
			return xaGtypRefineAliasChain(tgt, rt, vfields, env2, vt2, (steps - 1))
		} else {
			return alCons(env2, vt2)
		}
	}
}

// Binds formal parameters to their instantiated generic types in the local generic type environment.
func xaGtypEnvBindParams(params any, ptypes any, env any) any {
	if (params == nil) {
		return env
	} else {
		tp := func() any { if (ptypes == nil) { return nil }; return alHead(ptypes) }()
		rp := func() any { if (ptypes == nil) { return nil }; return alTail(ptypes) }()
		return xaGtypEnvBindParams(alTail(params), rp, xaGtypEnvPut(alStr(alHead(params)), tp, env))
	}
}

// Tests whether union member `m` is an instance of the ADT `dstr` (`"struct:<name>"`) a variant tag belongs to.
func xaGtypAdtOfTagP(m any, dstr any) any {
	return ((stringp(m) && alEqual(m, dstr)) ||
		(pairp(m) && alEqual(alHead(m), "g") && alEqual(alCat("struct:", nth(1, m)), dstr)))
}

// Tests whether a closed-union member other than the matched ADT can never pass that ADT's `match` discriminant
// test (a vector holding the variant's tag fixnum in slot 0): non-vectors fail `vecp`, a struct keeps a header symbol
// in slot 0, and another ADT's variants carry other tags. A plain vector or tuple may hold that fixnum and a `pvec` is
// opaque to the test's flat-vector reads (rejected on it), so they (or a member of unknown kind) block narrowing.
func xaGtypAdtTagOtherSafeP(m any) any {
	k := xaGtypMemberKind(m)
	return ((!(k == nil)) && (!(alTruthy(xaStrIn(k, "vec", "tuple", "pvec")))))
}

// Scans a closed union's members for the single instance of ADT `dstr`, returning it when every other member
// is safe per `xa-gtyp-adt-tag-other-safe-p`, else nil.
func xaGtypAdtTagMemberLoop(ms any, dstr any, subst any, hit any) any {
	if (ms == nil) {
		return hit
	} else {
		m := xaGtypDeref(alHead(ms), subst)
		if alTruthy(xaGtypAdtOfTagP(m, dstr)) {
			if (hit == nil) {
				return xaGtypAdtTagMemberLoop(alTail(ms), dstr, subst, m)
			} else {
				return nil
			}
		} else if alTruthy(xaGtypAdtTagOtherSafeP(m)) {
			return xaGtypAdtTagMemberLoop(alTail(ms), dstr, subst, hit)
		} else {
			return nil
		}
	}
}

// Member of a closed-union or nullable scrutinee type `vt` that a passed discriminant test for variant tag
// `tagk` proves the value has (`(? (Opt i64))` or `(or (Opt i64) str)` -> `(Opt i64)`), or nil when `vt`
// is neither or the tag cannot single one member out soundly.
func xaGtypAdtTagMember(vt any, tagk any, st0 any, subst any) any {
	dstr := xaSbGetVal(alCat("datatag:", alStr(tagk)), st0)
	isopt := (pairp(vt) && alEqual(alHead(vt), "?"))
	inner := func() any { if alTruthy(isopt) { return xaGtypDeref(nth(1, vt), subst) }; return vt }()
	if (!stringp(dstr)) {
		return nil
	} else if alTruthy(xaGtypOrP(inner)) {
		return xaGtypAdtTagMemberLoop(nth(1, inner), dstr, subst, nil)
	} else if (alTruthy(isopt) && alTruthy(xaGtypAdtOfTagP(inner, dstr))) {
		return inner
	} else {
		return nil
	}
}

// Refines a generic or concrete ADT variable's per-field types in `env` for discriminant `tagk` via `__xa_data_meta`.
// A nullable or closed-union variable is first narrowed to the ADT member the passed tag test proves.
func xaGtypRefineAdtVar(vnm any, tagk any, env0 any, state any, dyn any) any {
	vhit := xaAvlGet(vnm, alHead(env0))
	if (vhit == nil) {
		return env0
	} else {
		vt0 := xaGtypDeref(alTail(vhit), alHead(dyn))
		um := xaGtypAdtTagMember(vt0, tagk, alVecRef(state, 3), alHead(dyn))
		vt := func() any { if (um == nil) { return vt0 }; return um }()
		env := func() any { if (um == nil) { return env0 }; return xaGtypEnvPut(vnm, um, env0) }()
		if ((pairp(vt) && alEqual(alHead(vt), "g")) || (stringp(vt) && alTruthy(xaTypIsStructP(vt)))) {
			isgen := (pairp(vt) && alEqual(alHead(vt), "g"))
			tname := func() any { if alTruthy(isgen) { return nth(1, vt) }; return alSub(vt, 7, alLen(vt)) }()
			targs := func() any { if alTruthy(isgen) { return nth(2, vt) }; return nil }()
			st0 := alVecRef(state, 3)
			dthit := xaSbGetVal(alCat("datatag:", alStr(tagk)), st0)
			if ((!(dthit == nil)) && alEqual(dthit, alCat("struct:", tname))) {
				dhit := xaSbGetVal(alCat("data:", tname), st0)
				tm := xaSbGetVal(alCat(" ?typmeta:", tname), st0)
				if ((!(dhit == nil)) && (!(tm == nil))) {
					base := alHead(dhit)
					idx := (tagk - base)
					tparams := nth(1, tm)
					rawvars := nth(2, tm)
					if ((idx >= 0) && (idx < xaListLen(rawvars))) {
						rawfields := alTail(nth(idx, rawvars))
						tmap := func() any { if alTruthy(isgen) { return xaGtypBindTmap(tparams, targs, nil) }; return nil }()
						vfields := xaGtypRawList(rawfields, tmap, st0, nil)
						rt := func() any {
							if alTruthy(isgen) {
								vtmap := xaGtypVariantTmap(tparams, rawfields, tmap)
								ntargs := xaGtypUvsFromTmap(tparams, vtmap, nil)
								return []any{"g", tname, ntargs}
							} else {
								return nil
							}
						}()
						return xaGtypRefineAliasChain(vnm, rt, vfields, alHead(env), alTail(env), 16)
					} else {
						return env
					}
				} else {
					return env
				}
			} else {
				return env
			}
		} else {
			return env
		}
	}
}

// Verifies a builtin operator symbol in a refinement guard is unshadowed (either a `__xa_b_` alias or absent
// from lexical `env` and module `funs`).
func xaGtypUnshadowedBiP(rawHn any, env any, state any) any {
	return alOr(
		xaBiAliasP(rawHn),
		func() any {
			return ((xaAvlGet(rawHn, alHead(env)) == nil) && (xaSbGet(rawHn, alVecRef(state, 1)) == nil))
		},
	)
}

// Extracts `(var-name . tag-int)` from an unshadowed ADT discriminant equality test `(eq|fx=|= (vec-ref v 0) k)`.
func xaGtypTagEqPair(condexpr any, env any, state any) any {
	if (pairp(condexpr) && symbolp(alHead(condexpr)) && alEqual(xaListLen(alTail(condexpr)), 2)) {
		rhn := alStr(alHead(condexpr))
		hn := xaBiName(rhn)
		if ((alEqual(hn, "eq") || alEqual(hn, "fx=") || alEqual(hn, "=")) &&
			alTruthy(xaGtypUnshadowedBiP(rhn, env, state))) {
			a := nth(1, condexpr)
			b := nth(2, condexpr)
			if (pairp(a) &&
				symbolp(alHead(a)) &&
				alEqual(xaBiName(alStr(alHead(a))), "vec-ref") &&
				alTruthy(xaGtypUnshadowedBiP(alStr(alHead(a)), env, state)) &&
				alEqual(xaListLen(alTail(a)), 2) &&
				symbolp(nth(1, a)) &&
				alEqual(nth(2, a), 0) &&
				numberp(b)) {
				return alCons(alStr(nth(1, a)), b)
			} else if (pairp(b) &&
				symbolp(alHead(b)) &&
				alEqual(xaBiName(alStr(alHead(b))), "vec-ref") &&
				alTruthy(xaGtypUnshadowedBiP(alStr(alHead(b)), env, state)) &&
				alEqual(xaListLen(alTail(b)), 2) &&
				symbolp(nth(1, b)) &&
				alEqual(nth(2, b), 0) &&
				numberp(a)) {
				return alCons(alStr(nth(1, b)), a)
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

// Tests whether a type is a function type with at least one parameter (never a valid `xa-try` thunk).
func xaGtypFnArityPosP(tp any, dyn any) any {
	d := xaGtypDeref(tp, alHead(dyn))
	return (pairp(d) && alEqual(alHead(d), "fn") && pairp(alTail(d)) && pairp(nth(1, d)))
}

// A call head still names the builtin (no local binding or module function shadows it), so a type test through it
// may narrow its argument.
func xaGtypBuiltinHeadP(hs any, env any, state any) any {
	return ((xaSbHasP(hs, alHead(env)) == nil) && (xaSbHasP(hs, alVecRef(state, 1)) == nil))
}

// Maps a canonical union member type to the runtime kind name predicate narrowing reasons about, or `nil`
// when the member's runtime kind is not statically known (rigid type parameters, unification variables).
func xaGtypMemberKind(m any) any {
	if stringp(m) {
		if alTruthy(xaTypIsStructP(m)) {
			return "struct"
		} else {
			return m
		}
	} else if (pairp(m) == nil) {
		return nil
	} else if alEqual(alHead(m), "fn") {
		return "fn"
	} else if alEqual(alHead(m), "vn") {
		return nth(1, m)
	} else if (alEqual(alHead(m), "g") || alEqual(alHead(m), "m") || alEqual(alHead(m), "h")) {
		c := nth(1, m)
		if alTruthy(xaStrIn(c, "list", "vec", "pvec", "map", "pair", "future", "pid", "tuple")) {
			return c
		} else {
			return "struct"
		}
	} else {
		return nil
	}
}

// Tests whether 1-arg builtin predicate `bn` is GUARANTEED true for every value of runtime kind `k`; the
// conservative gaps (`numberp` vs `f64`, `fixnump` vs a 61..64-bit `allowbig` `i64`, `symbolp` vs `bool`, `pairp`
// vs a `list`/`pair` that may be the empty list, `vecp` vs `pvec`, `__xa_plain_vec_p` vs raw `f64`/`i64` structs)
// are what keeps false-branch union narrowing sound.
func xaGtypPredKindMustP(bn any, k any) any {
	if (k == nil) {
		return nil
	} else if alEqual(bn, "stringp") {
		return alEqual(k, "str")
	} else if alEqual(bn, "f64p") {
		return alEqual(k, "f64")
	} else if alEqual(bn, "numberp") {
		return (alEqual(k, "i64") || alEqual(k, "int"))
	} else if alEqual(bn, "integerp") {
		return (alEqual(k, "i64") || alEqual(k, "int"))
	} else if alEqual(bn, "symbolp") {
		return alEqual(k, "sym")
	} else if alEqual(bn, "slicep") {
		return alEqual(k, "slice")
	} else if alEqual(bn, "strbufp") {
		return alEqual(k, "strbuf")
	} else if alEqual(bn, "pidp") {
		return alEqual(k, "pid")
	} else if alEqual(bn, "pairp") {
		return nil
	} else if alEqual(bn, "mapp") {
		return alEqual(k, "map")
	} else if alEqual(bn, "pvecp") {
		return alEqual(k, "pvec")
	} else if alEqual(bn, "functionp") {
		return alEqual(k, "fn")
	} else if alEqual(bn, "futurep") {
		return alEqual(k, "future")
	} else if alEqual(bn, "vecp") {
		return xaStrIn(k, "vec", "tuple", "struct")
	} else if alEqual(bn, "__xa_plain_vec_p") {
		return xaStrIn(k, "vec", "tuple")
	} else if alTruthy(xaStrIn(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp")) {
		return alEqual(k, alSub(bn, 0, (alLen(bn) - 1)))
	} else {
		return nil
	}
}

// Tests whether 1-arg builtin predicate `bn` CAN hold for some value of runtime kind `k` (unknown kinds always can).
func xaGtypPredKindMayP(bn any, k any) any {
	if (k == nil) {
		return true
	} else if alEqual(bn, "numberp") {
		return xaStrIn(k, "i64", "int", "num", "f64")
	} else if alEqual(bn, "integerp") {
		return xaStrIn(k, "i64", "int", "num")
	} else if alEqual(bn, "fixnump") {
		return xaStrIn(k, "i64", "int", "num")
	} else if alEqual(bn, "f64p") {
		return (alEqual(k, "f64") || alEqual(k, "num"))
	} else if alEqual(bn, "symbolp") {
		return (alEqual(k, "sym") || alEqual(k, "bool"))
	} else if alEqual(bn, "pairp") {
		return (alEqual(k, "pair") || alEqual(k, "list"))
	} else if (alEqual(bn, "vecp") || alEqual(bn, "__xa_plain_vec_p")) {
		return xaStrIn(k, "vec", "tuple", "struct", "pvec")
	} else {
		return xaGtypPredKindMustP(bn, k)
	}
}

// Keeps every union member whose runtime kind can satisfy `bn` (the true-branch partition).
func xaGtypOrFilterMay(bn any, ms any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		return xaGtypOrFilterMay(
			bn,
			alTail(ms),
			func() any { if alTruthy(xaGtypPredKindMayP(bn, xaGtypMemberKind(alHead(ms)))) { return alCons(alHead(ms), acc) }; return acc }(),
		)
	}
}

// Keeps every union member for which `bn` is not guaranteed true (the sound false-branch partition).
func xaGtypOrFilterKeep(bn any, ms any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		return xaGtypOrFilterKeep(
			bn,
			alTail(ms),
			func() any { if alTruthy(xaGtypPredKindMustP(bn, xaGtypMemberKind(alHead(ms)))) { return acc }; return alCons(alHead(ms), acc) }(),
		)
	}
}

// Narrows a closed-union local through a 1-arg builtin predicate, returning `(t . narrowed)` or `nil` when
// the branch learns nothing; `isopt` re-adds `"nil"` on the false branch because no such predicate holds for `nil`.
func xaGtypNarrowOrPred(bn any, ms any, isopt any, truth any) any {
	if alTruthy(truth) {
		sel := xaGtypOrFilterMay(bn, ms, nil)
		if (sel == nil) {
			return nil
		} else {
			return alCons(true, xaGtypMkOr(sel))
		}
	} else {
		sel := xaGtypOrFilterKeep(bn, ms, nil)
		if alEqual(xaListLen(sel), xaListLen(ms)) {
			return nil
		} else if ((sel == nil) && (isopt == nil)) {
			return nil
		} else {
			return alCons(true, xaGtypMkOr(func() any { if alTruthy(isopt) { return alCons("nil", sel) }; return sel }()))
		}
	}
}

// Tests whether a union member is exactly the concrete or generic struct/ADT named `base`.
func xaGtypSpMemberMustP(base any, m any) any {
	return (alEqual(m, alCat("struct:", base)) ||
		(pairp(m) && alEqual(alHead(m), "g") && alEqual(nth(1, m), base)))
}

// Tests whether a union member could be the struct/ADT named `base`: an exact match, an unknown runtime
// kind, or (for a BOXED struct only) an anonymous vector-shaped member. A boxed struct is a tagged
// vector, so a `(vec ...)` / `(tuple ...)` member can carry the same length and tag slot and must survive
// the true-branch partition; an unboxed raw all-`i64` / all-`f64` struct is told apart precisely at
// runtime and keeps the sharper narrowing.
func xaGtypSpMemberMayP(base any, m any, boxed any) any {
	k := xaGtypMemberKind(m)
	return alOr(
		xaGtypSpMemberMustP(base, m),
		func() any {
			return ((k == nil) || ((!(boxed == nil)) && (alEqual(k, "vec") || alEqual(k, "tuple"))))
		},
	)
}

// Reports whether the struct/ADT named `base` is BOXED (a tagged vector) rather than an unboxed raw
// all-`i64` / all-`f64` struct; unknown names stay boxed, the conservative answer.
func xaGtypStructBoxedP(base any, st0 any) any {
	srec := xaSbGetVal(alCat("struct:", base), st0)
	if ((srec == nil) || (numberp(alHead(srec)) == nil)) {
		return true
	} else {
		isgen := (!(xaSbGetVal(alCat(" ?gstruct:", base), st0) == nil))
		isf64 := alAnd((isgen == nil), func() any { return xaTypAllF64FieldsP(alTail(srec)) })
		isi64 := alAnd(
			(isgen == nil),
			func() any {
				return alAnd((isf64 == nil), func() any { return xaTypAllI64FieldsP(alTail(srec)) })
			},
		)
		return ((isf64 == nil) && (isi64 == nil))
	}
}

// True-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate.
func xaGtypOrFilterSpMay(base any, ms any, boxed any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		return xaGtypOrFilterSpMay(
			base,
			alTail(ms),
			boxed,
			func() any { if alTruthy(xaGtypSpMemberMayP(base, alHead(ms), boxed)) { return alCons(alHead(ms), acc) }; return acc }(),
		)
	}
}

// False-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate.
func xaGtypOrFilterSpKeep(base any, ms any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		return xaGtypOrFilterSpKeep(
			base,
			alTail(ms),
			func() any { if alTruthy(xaGtypSpMemberMustP(base, alHead(ms))) { return acc }; return alCons(alHead(ms), acc) }(),
		)
	}
}

// Narrows a closed-union local through a compiler-generated struct/ADT predicate; `boxed` says whether
// the struct is a tagged vector, which decides if anonymous vector-shaped members survive the true branch.
func xaGtypNarrowOrSp(base any, ms any, isopt any, truth any, boxed any) any {
	if alTruthy(truth) {
		sel := xaGtypOrFilterSpMay(base, ms, boxed, nil)
		if (sel == nil) {
			return nil
		} else {
			return alCons(true, xaGtypMkOr(sel))
		}
	} else {
		sel := xaGtypOrFilterSpKeep(base, ms, nil)
		if alEqual(xaListLen(sel), xaListLen(ms)) {
			return nil
		} else if ((sel == nil) && (isopt == nil)) {
			return nil
		} else {
			return alCons(true, xaGtypMkOr(func() any { if alTruthy(isopt) { return alCons("nil", sel) }; return sel }()))
		}
	}
}

// Narrows a local's generic type under a genuine `<Struct>-p` / `<Data>-p` test, covering nullable and closed-union
// locals; `strict` additionally requires the positive narrowing to be admissible (unknown, `vec`, `__err__`, a
// unification variable, or already that struct/ADT), as source-level `<base>-p` tests demand, while the
// compiler-generated raw-struct tests narrow unconditionally. `boxed` marks a tagged-vector layout,
// which an anonymous `(vec ...)` / `(tuple ...)` union member can impersonate. A struct/ADT whose declared fields
// make a definite effect claim (`xa-gtyp-nom-claim-p` under `subst`) is never narrowed INTO: the predicate checks
// only the tag and length, so a forged `(vec '__struct_holder2 io-router)` would pass for a pure one.
func xaGtypNarrowStructType(base any, cur any, truth any, strict any, boxed any, subst any) any {
	isopt := (pairp(cur) && alEqual(alHead(cur), "?"))
	inner := func() any { if alTruthy(isopt) { return nth(1, cur) }; return cur }()
	if alTruthy(xaGtypOrP(inner)) {
		return xaGtypNarrowOrSp(base, nth(1, inner), isopt, truth, boxed)
	} else if alTruthy(truth) {
		if alTruthy(xaGtypSpMemberMustP(base, inner)) {
			return alCons(true, inner)
		} else if alTruthy(xaGtypNomClaimP(alCat("struct:", base), subst)) {
			return nil
		} else if ((strict == nil) ||
			(inner == nil) ||
			alEqual(inner, "vec") ||
			alEqual(inner, "__err__") ||
			(pairp(inner) && (alEqual(alHead(inner), "uv") || alEqual(alHead(inner), "u")))) {
			return alCons(true, alCat("struct:", base))
		} else {
			return nil
		}
	} else if (alTruthy(isopt) && alTruthy(xaGtypSpMemberMustP(base, inner))) {
		return alCons(true, "nil")
	} else {
		return nil
	}
}

// Reports whether `inner` is unknown (`any`/`uv`/`u`/`__err__`) or already equal to `target` for safe positive narrowing.
func xaGtypNarrowScalarOkP(inner any, target any) any {
	return ((inner == nil) ||
		alEqual(inner, target) ||
		alEqual(inner, "__err__") ||
		(pairp(inner) && (alEqual(alHead(inner), "uv") || alEqual(alHead(inner), "u"))))
}

// Tests whether 1-arg builtin predicate `bn` is exactly the kind test of a length-indexed vector term, so
// narrowing keeps the length index instead of collapsing to the unindexed kind.
func xaGtypVnPredMatchP(bn any, inner any) any {
	return alAnd(
		xaGtypVnP(inner),
		func() any {
			return (alEqual(bn, alCat(nth(1, inner), "p")) ||
				(alEqual(nth(1, inner), "vec") && alEqual(bn, "__xa_plain_vec_p")))
		},
	)
}

// Names the 1-argument builtins `xa-gtyp-narrow-pred-type` actually narrows on. Every other builtin
// (`len`, `f64-vec-len`, `vec-len`, ...) only reads its argument, so a truthy result says nothing about
// the argument's type and must never narrow it (least of all to the bottom type `"__err__"`).
func xaGtypNarrowPredBnP(bn any) any {
	return alOr(
		alEqual(bn, "strbufp"),
		func() any {
			return alOr(
				xaStrIn(bn, "stringp", "f64p", "numberp", "integerp", "fixnump", "symbolp", "slicep", "pidp"),
				func() any {
					return alOr(
						xaStrIn(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"),
						func() any {
							return alOr(
								xaStrIn(bn, "pvecp", "mapp", "pairp", "functionp", "futurep"),
								func() any {
									return xaStrIn(bn, "vecp", "__xa_plain_vec_p")
								},
							)
						},
					)
				},
			)
		},
	)
}

// Narrows a local variable's type `cur` when a 1-arg builtin predicate `bn` holds (`truth=t`) or fails (`truth=nil` on `(? T)`
// or a closed union), refining rigid `("tp" a)` to `("tp" a "vec")` under positive `vecp` (through a nullable `(? ("tp" a))`
// too) and leaving all other rigid type parameters unchanged. A builtin that is not a type predicate narrows nothing.
func xaGtypNarrowPredType(bn any, cur any, truth any) any {
	isopt := (pairp(cur) && alEqual(alHead(cur), "?"))
	inner := func() any { if alTruthy(isopt) { return nth(1, cur) }; return cur }()
	if (xaGtypNarrowPredBnP(bn) == nil) {
		return nil
	} else if alTruthy(xaGtypOrP(inner)) {
		return xaGtypNarrowOrPred(bn, nth(1, inner), isopt, truth)
	} else if (pairp(inner) && alEqual(alHead(inner), "tp")) {
		if (alTruthy(truth) && alEqual(bn, "vecp")) {
			return alCons(true, []any{"tp", nth(1, inner), "vec"})
		} else {
			return nil
		}
	} else if (truth == nil) {
		if (alTruthy(isopt) &&
			((alEqual(bn, "stringp") && alEqual(inner, "str")) ||
				(alEqual(bn, "f64p") && alEqual(inner, "f64")) ||
				(alEqual(bn, "numberp") && (alEqual(inner, "i64") || alEqual(inner, "int"))) ||
				(alEqual(bn, "integerp") && (alEqual(inner, "i64") || alEqual(inner, "int"))) ||
				(alEqual(bn, "fixnump") && alEqual(inner, "i64")) ||
				(alEqual(bn, "symbolp") && alEqual(inner, "sym")) ||
				(alEqual(bn, "slicep") && alEqual(inner, "slice")) ||
				(alEqual(bn, "strbufp") && alEqual(inner, "strbuf")) ||
				(alEqual(bn, "pidp") &&
					(alEqual(inner, "pid") ||
						(pairp(inner) && alEqual(alHead(inner), "g") && alEqual(nth(1, inner), "pid")))) ||
				alTruthy(xaGtypVnPredMatchP(bn, inner)) ||
				(alEqual(bn, "i64-vecp") && alEqual(inner, "i64-vec")) ||
				(alEqual(bn, "f64-vecp") && alEqual(inner, "f64-vec")) ||
				(alEqual(bn, "f32-vecp") && alEqual(inner, "f32-vec")) ||
				(alEqual(bn, "i32-vecp") && alEqual(inner, "i32-vec")) ||
				(alEqual(bn, "u8-vecp") && alEqual(inner, "u8-vec")) ||
				(alEqual(bn, "pvecp") &&
					(alEqual(inner, "pvec") ||
						(pairp(inner) && alEqual(alHead(inner), "g") && alEqual(nth(1, inner), "pvec")))) ||
				(alEqual(bn, "mapp") &&
					(alEqual(inner, "map") ||
						(pairp(inner) &&
							(alEqual(alHead(inner), "g") || alEqual(alHead(inner), "m")) &&
							alEqual(nth(1, inner), "map")))) ||
				(alEqual(bn, "pairp") &&
					(alEqual(inner, "pair") ||
						(pairp(inner) && alEqual(alHead(inner), "g") && alEqual(nth(1, inner), "pair")))) ||
				(alEqual(bn, "functionp") &&
					(alEqual(inner, "fn") || (pairp(inner) && alEqual(alHead(inner), "fn")))) ||
				(alEqual(bn, "futurep") &&
					(alEqual(inner, "future") ||
						(pairp(inner) && alEqual(alHead(inner), "g") && alEqual(nth(1, inner), "future")))) ||
				(alEqual(bn, "vecp") &&
					(alEqual(inner, "vec") ||
						(stringp(inner) && alTruthy(xaTypIsStructP(inner))) ||
						(pairp(inner) && alEqual(alHead(inner), "h") && alEqual(nth(1, inner), "vec")) ||
						(pairp(inner) &&
							alEqual(alHead(inner), "g") &&
							(!(alTruthy(xaStrIn(nth(1, inner), "list", "pair", "map", "pvec", "future", "pid"))))))))) {
			return alCons(true, "nil")
		} else {
			return nil
		}
	} else if alTruthy(xaGtypVnP(inner)) {
		if alTruthy(xaGtypVnPredMatchP(bn, inner)) {
			return alCons(true, inner)
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "stringp") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "str")) {
			return alCons(true, "str")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "f64p") {
		if (alEqual(inner, "num") || alTruthy(xaGtypNarrowScalarOkP(inner, "f64"))) {
			return alCons(true, "f64")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "numberp") {
		if alTruthy(xaStrIn(inner, "i64", "int", "num", "f64")) {
			return alCons(true, inner)
		} else {
			return nil
		}
	} else if alEqual(bn, "integerp") {
		if alEqual(inner, "i64") {
			return alCons(true, "i64")
		} else if (alEqual(inner, "int") || alEqual(inner, "num")) {
			return alCons(true, "int")
		} else if alTruthy(xaGtypNarrowScalarOkP(inner, "int")) {
			return alCons(true, "int")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "fixnump") {
		if (alTruthy(xaStrIn(inner, "i64", "int", "num")) || alTruthy(xaGtypNarrowScalarOkP(inner, "i64"))) {
			return alCons(true, "i64")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "symbolp") {
		if (alEqual(inner, "bool") || alEqual(inner, "nil")) {
			return nil
		} else if alTruthy(xaGtypNarrowScalarOkP(inner, "sym")) {
			return alCons(true, "sym")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "slicep") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "slice")) {
			return alCons(true, "slice")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "strbufp") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "strbuf")) {
			return alCons(true, "strbuf")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "pidp") {
		if (pairp(inner) && alEqual(alHead(inner), "g") && alEqual(nth(1, inner), "pid")) {
			return alCons(true, inner)
		} else if alTruthy(xaGtypNarrowScalarOkP(inner, "pid")) {
			return alCons(true, "pid")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "i64-vecp") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "i64-vec")) {
			return alCons(true, "i64-vec")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "f64-vecp") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "f64-vec")) {
			return alCons(true, "f64-vec")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "f32-vecp") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "f32-vec")) {
			return alCons(true, "f32-vec")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "i32-vecp") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "i32-vec")) {
			return alCons(true, "i32-vec")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "u8-vecp") {
		if alTruthy(xaGtypNarrowScalarOkP(inner, "u8-vec")) {
			return alCons(true, "u8-vec")
		} else {
			return alCons(true, "__err__")
		}
	} else if alEqual(bn, "pvecp") {
		if (alEqual(inner, "pvec") ||
			(pairp(inner) && alEqual(alHead(inner), "g") && alEqual(nth(1, inner), "pvec"))) {
			return alCons(true, inner)
		} else {
			return alCons(true, "pvec")
		}
	} else if alEqual(bn, "mapp") {
		if (alEqual(inner, "map") ||
			(pairp(inner) &&
				(alEqual(alHead(inner), "g") || alEqual(alHead(inner), "m")) &&
				alEqual(nth(1, inner), "map"))) {
			return alCons(true, inner)
		} else {
			return alCons(true, "map")
		}
	} else if alEqual(bn, "pairp") {
		if (alEqual(inner, "pair") ||
			alEqual(inner, "list") ||
			(pairp(inner) &&
				(alEqual(alHead(inner), "g") || alEqual(alHead(inner), "h")) &&
				(alEqual(nth(1, inner), "pair") || alEqual(nth(1, inner), "list")))) {
			return alCons(true, inner)
		} else {
			return alCons(true, "pair")
		}
	} else if alEqual(bn, "functionp") {
		if (alEqual(inner, "fn") || (pairp(inner) && alEqual(alHead(inner), "fn"))) {
			return alCons(true, inner)
		} else {
			return alCons(true, "fn")
		}
	} else if alEqual(bn, "futurep") {
		if (alEqual(inner, "future") ||
			(pairp(inner) && alEqual(alHead(inner), "g") && alEqual(nth(1, inner), "future"))) {
			return alCons(true, inner)
		} else {
			return alCons(true, "future")
		}
	} else if (alEqual(bn, "vecp") || alEqual(bn, "__xa_plain_vec_p")) {
		if (alEqual(inner, "vec") ||
			alEqual(inner, "pvec") ||
			(stringp(inner) && alTruthy(xaTypIsStructP(inner))) ||
			(pairp(inner) && alEqual(alHead(inner), "h") && alEqual(nth(1, inner), "vec")) ||
			(pairp(inner) &&
				alEqual(alHead(inner), "g") &&
				(!(alTruthy(xaStrIn(nth(1, inner), "list", "pair", "map", "future", "pid")))))) {
			return alCons(true, inner)
		} else {
			return alCons(true, "vec")
		}
	} else {
		return nil
	}
}

// Verifies that top-level `<base>-p` is the unmodified compiler-generated struct or ADT predicate (not a user redef).
func xaGtypGenPredP(rhn any, base any, funs any, st0 any) any {
	frec := xaSbGetVal(rhn, funs)
	if ((frec == nil) ||
		(!(alEqual(nth(1, frec), 1))) ||
		(pairp(nth(3, frec)) == nil) ||
		(!(alTail(nth(3, frec)) == nil))) {
		return nil
	} else {
		b0 := alHead(nth(3, frec))
		srec := xaSbGetVal(alCat("struct:", base), st0)
		if ((!(srec == nil)) && numberp(alHead(srec)) && (alHead(srec) >= 0)) {
			nf := alHead(srec)
			tag := alSym(alCat("__struct_", base))
			isgen := (!(xaSbGetVal(alCat(" ?gstruct:", base), st0) == nil))
			isf64 := alAnd((isgen == nil), func() any { return xaTypAllF64FieldsP(alTail(srec)) })
			isi64 := alAnd(
				(isgen == nil),
				func() any {
					return alAnd((isf64 == nil), func() any { return xaTypAllI64FieldsP(alTail(srec)) })
				},
			)
			if alTruthy(isf64) {
				return alEqual(b0, []any{alSym("__xa_raw_f64_struct_p"), alSym("v"), nf, []any{alSym("quote"), tag}})
			} else if alTruthy(isi64) {
				return alEqual(b0, []any{alSym("__xa_raw_i64_struct_p"), alSym("v"), nf, []any{alSym("quote"), tag}})
			} else {
				return alAnd(
					pairp(b0),
					func() any {
						return alAnd(
							alEqual(alHead(b0), alSym("and")),
							func() any {
								return alAnd(
									alEqual(xaListLen(alTail(b0)), 2),
									func() any {
										return func() any {
											p1 := nth(1, b0)
											p2 := nth(2, b0)
											return alAnd(
												pairp(p1),
												func() any {
													return alAnd(
														symbolp(alHead(p1)),
														func() any {
															return alAnd(
																alEqual(xaListLen(alTail(p1)), 1),
																func() any {
																	return alAnd(
																		alEqual(nth(1, p1), alSym("v")),
																		func() any {
																			return alAnd(
																				(alEqual(alStr(alHead(p1)), "__xa_plain_vec_p") || alEqual(xaBiName(alStr(alHead(p1))), "vecp")),
																				func() any {
																					return alAnd(
																						pairp(p2),
																						func() any {
																							return alAnd(
																								alEqual(alHead(p2), alSym("and")),
																								func() any {
																									return alAnd(
																										alEqual(xaListLen(alTail(p2)), 2),
																										func() any {
																											return func() any {
																												p2a := nth(1, p2)
																												p2b := nth(2, p2)
																												return (pairp(p2a) &&
																													symbolp(alHead(p2a)) &&
																													alEqual(xaBiName(alStr(alHead(p2a))), "fx=") &&
																													alEqual(xaListLen(alTail(p2a)), 2) &&
																													alEqual(nth(2, p2a), (nf + 1)) &&
																													pairp(nth(1, p2a)) &&
																													symbolp(alHead(nth(1, p2a))) &&
																													alEqual(xaBiName(alStr(alHead(nth(1, p2a)))), "vec-len") &&
																													alEqual(xaListLen(alTail(nth(1, p2a))), 1) &&
																													alEqual(nth(1, nth(1, p2a)), alSym("v")) &&
																													pairp(p2b) &&
																													symbolp(alHead(p2b)) &&
																													alEqual(xaBiName(alStr(alHead(p2b))), "eq") &&
																													alEqual(xaListLen(alTail(p2b)), 2) &&
																													alEqual(nth(2, p2b), []any{alSym("quote"), tag}) &&
																													pairp(nth(1, p2b)) &&
																													symbolp(alHead(nth(1, p2b))) &&
																													alEqual(xaBiName(alStr(alHead(nth(1, p2b)))), "vec-ref") &&
																													alEqual(xaListLen(alTail(nth(1, p2b))), 2) &&
																													alEqual(nth(1, nth(1, p2b)), alSym("v")) &&
																													alEqual(nth(2, nth(1, p2b)), 0))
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
										}()
									},
								)
							},
						)
					},
				)
			}
		} else if ((!(srec == nil)) && numberp(alHead(srec)) && alEqual(alHead(srec), -1) && pairp(alTail(srec))) {
			drec := alTail(srec)
			dbase := alHead(drec)
			dhi := (dbase + xaListLen(nth(1, drec)))
			return alEqual(b0, []any{
				alSym("if"),
				[]any{alSym("vecp"), alSym("x")},
				[]any{
					alSym("if"),
					[]any{alSym(">="), []any{alSym("vec-len"), alSym("x")}, 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("__dt"), []any{alSym("vec-ref"), alSym("x"), 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("numberp"), alSym("__dt")},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("__dt"), dbase},
								[]any{alSym("<"), alSym("__dt"), dhi},
								nil,
							},
							nil,
						},
					},
					nil,
				},
				nil,
			})
		} else {
			return nil
		}
	}
}

// Pushes every condition in `xs` paired with polarity `truth` onto narrowing worklist `stk`.
func xaGtypNarrowPush(xs any, truth any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaGtypNarrowPush(alTail(xs), truth, alCons(alCons(alHead(xs), truth), stk))
	}
}

// Polarity-aware flow-sensitive type narrowing for `if`, `cond`, `and`, `or` handling nullable vars,
// `(null x)`, `(not c)`, builtin type predicates, genuine `<struct>-p`/`<data>-p` predicates, and ADT tags.
func xaGtypNarrowEnvLoop(stk any, env any, state any, dyn any) any {
	if (stk == nil) {
		return env
	} else {
		it := alHead(stk)
		c := alHead(it)
		truth := alTail(it)
		rem := alTail(stk)
		mset := alVecRef(state, 4)
		if (symbolp(c) && (!(c == nil))) {
			vnm := alStr(c)
			hit := func() any { if alTruthy(xaSbHasP(vnm, mset)) { return nil }; return xaAvlGet(vnm, alHead(env)) }()
			if (hit == nil) {
				return xaGtypNarrowEnvLoop(rem, env, state, dyn)
			} else {
				cur := xaGtypDeref(alTail(hit), alHead(dyn))
				if (pairp(cur) && alEqual(alHead(cur), "?")) {
					return xaGtypNarrowEnvLoop(
						rem,
						xaGtypEnvPut(vnm, func() any { if alTruthy(truth) { return nth(1, cur) }; return "nil" }(), env),
						state,
						dyn,
					)
				} else {
					return xaGtypNarrowEnvLoop(rem, env, state, dyn)
				}
			}
		} else if (!(pairp(c) && symbolp(alHead(c)))) {
			return xaGtypNarrowEnvLoop(rem, env, state, dyn)
		} else {
			hd := alHead(c)
			args := alTail(c)
			__xar_case_k := hd
			switch __xar_case_k {
			case alSym("and"):
				if alTruthy(truth) {
					return xaGtypNarrowEnvLoop(xaGtypNarrowPush(reverse(args), true, rem), env, state, dyn)
				} else {
					return xaGtypNarrowEnvLoop(rem, env, state, dyn)
				}
			case alSym("or"):
				if (truth == nil) {
					return xaGtypNarrowEnvLoop(xaGtypNarrowPush(reverse(args), nil, rem), env, state, dyn)
				} else if (pairp(args) && (alTail(args) == nil)) {
					return xaGtypNarrowEnvLoop(alCons(alCons(alHead(args), true), rem), env, state, dyn)
				} else {
					return xaGtypNarrowEnvLoop(rem, env, state, dyn)
				}
			case alSym("not"):
				if (alTruthy(xaGtypUnshadowedBiP("not", env, state)) && pairp(args) && (alTail(args) == nil)) {
					return xaGtypNarrowEnvLoop(alCons(alCons(alHead(args), (!alTruthy(truth))), rem), env, state, dyn)
				} else {
					return xaGtypNarrowEnvLoop(rem, env, state, dyn)
				}
			case alSym("null"):
				if (alTruthy(xaGtypUnshadowedBiP("null", env, state)) &&
					pairp(args) &&
					(alTail(args) == nil) &&
					symbolp(alHead(args)) &&
					(!(alHead(args) == nil))) {
					vnm := alStr(alHead(args))
					hit := func() any { if alTruthy(xaSbHasP(vnm, mset)) { return nil }; return xaAvlGet(vnm, alHead(env)) }()
					if (hit == nil) {
						return xaGtypNarrowEnvLoop(rem, env, state, dyn)
					} else {
						cur := xaGtypDeref(alTail(hit), alHead(dyn))
						if (alTruthy(truth) &&
							((cur == nil) ||
								alEqual(cur, "nil") ||
								alEqual(cur, "bool") ||
								alEqual(cur, "__err__") ||
								(pairp(cur) &&
									(alEqual(alHead(cur), "?") || alEqual(alHead(cur), "uv") || alEqual(alHead(cur), "u"))))) {
							return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, "nil", env), state, dyn)
						} else if ((truth == nil) && pairp(cur) && alEqual(alHead(cur), "?")) {
							return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, nth(1, cur), env), state, dyn)
						} else {
							return xaGtypNarrowEnvLoop(rem, env, state, dyn)
						}
					}
				} else {
					return xaGtypNarrowEnvLoop(rem, env, state, dyn)
				}
			default:
				rhn := alStr(hd)
				bn := xaBiName(rhn)
				if (alEqual(bn, "not") &&
					alTruthy(xaGtypUnshadowedBiP(rhn, env, state)) &&
					pairp(args) &&
					(alTail(args) == nil)) {
					return xaGtypNarrowEnvLoop(alCons(alCons(alHead(args), (!alTruthy(truth))), rem), env, state, dyn)
				} else if (alEqual(bn, "null") &&
					alTruthy(xaGtypUnshadowedBiP(rhn, env, state)) &&
					pairp(args) &&
					(alTail(args) == nil) &&
					symbolp(alHead(args)) &&
					(!(alHead(args) == nil))) {
					vnm := alStr(alHead(args))
					hit := func() any { if alTruthy(xaSbHasP(vnm, mset)) { return nil }; return xaAvlGet(vnm, alHead(env)) }()
					if (hit == nil) {
						return xaGtypNarrowEnvLoop(rem, env, state, dyn)
					} else {
						cur := xaGtypDeref(alTail(hit), alHead(dyn))
						if (alTruthy(truth) &&
							((cur == nil) ||
								alEqual(cur, "nil") ||
								alEqual(cur, "bool") ||
								alEqual(cur, "__err__") ||
								(pairp(cur) &&
									(alEqual(alHead(cur), "?") || alEqual(alHead(cur), "uv") || alEqual(alHead(cur), "u"))))) {
							return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, "nil", env), state, dyn)
						} else if ((truth == nil) && pairp(cur) && alEqual(alHead(cur), "?")) {
							return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, nth(1, cur), env), state, dyn)
						} else {
							return xaGtypNarrowEnvLoop(rem, env, state, dyn)
						}
					}
				} else if (pairp(args) && (alTail(args) == nil) && symbolp(alHead(args)) && (!(alHead(args) == nil))) {
					vnm := alStr(alHead(args))
					hit := func() any { if alTruthy(xaSbHasP(vnm, mset)) { return nil }; return xaAvlGet(vnm, alHead(env)) }()
					if (hit == nil) {
						return xaGtypNarrowEnvLoop(rem, env, state, dyn)
					} else {
						cur := xaGtypDeref(alTail(hit), alHead(dyn))
						isStdPvecp := (alEqual(rhn, "pvecp") &&
							(xaAvlGet("pvecp", alHead(env)) == nil) &&
							((alVecRef(state, 13) == nil) || (xaSbGetVal(" ?user_std:pvecp", alVecRef(state, 3)) == nil)))
						biRes := func() any { if (alTruthy(xaGtypUnshadowedBiP(rhn, env, state)) || alTruthy(isStdPvecp)) { return xaGtypNarrowPredType(bn, cur, truth) }; return nil }()
						if (!(biRes == nil)) {
							return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, alTail(biRes), env), state, dyn)
						} else {
							rlen := alLen(rhn)
							if (alTruthy(alVecRef(state, 14)) &&
								(rlen > 2) &&
								(alAt(rhn, alWrap((rlen - 2))) == 45) &&
								((alAt(rhn, alWrap((rlen - 1))) == 112) || (alAt(rhn, alWrap((rlen - 1))) == 80)) &&
								(xaAvlGet(rhn, alHead(env)) == nil)) {
								low := stringDowncase(rhn)
								st0 := alVecRef(state, 3)
								base := alSub(low, 0, alWrap((rlen - 2)))
								if ((alTruthy(xaSbHasP(alCat("struct:", base), st0)) ||
										alTruthy(xaSbHasP(alCat("data:", base), st0))) &&
									alTruthy(xaGtypGenPredP(rhn, base, alVecRef(state, 1), st0))) {
									sres := xaGtypNarrowStructType(base, cur, truth, true, xaGtypStructBoxedP(base, st0), alHead(dyn))
									if (sres == nil) {
										return xaGtypNarrowEnvLoop(rem, env, state, dyn)
									} else {
										return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, alTail(sres), env), state, dyn)
									}
								} else {
									return xaGtypNarrowEnvLoop(rem, env, state, dyn)
								}
							} else {
								return xaGtypNarrowEnvLoop(rem, env, state, dyn)
							}
						}
					}
				} else if (alEqual(rhn, "__xa_raw_f64_struct_p") || alEqual(rhn, "__xa_raw_i64_struct_p")) {
					spr := xaStructMatchTestPair(c)
					if ((spr == nil) || alTruthy(xaSbHasP(alHead(spr), mset))) {
						return xaGtypNarrowEnvLoop(rem, env, state, dyn)
					} else {
						vnm := alHead(spr)
						base := alTail(spr)
						hit := xaAvlGet(vnm, alHead(env))
						if (hit == nil) {
							return xaGtypNarrowEnvLoop(rem, env, state, dyn)
						} else {
							cur := xaGtypDeref(alTail(hit), alHead(dyn))
							sres := xaGtypNarrowStructType(base, cur, truth, nil, nil, alHead(dyn))
							if (sres == nil) {
								return xaGtypNarrowEnvLoop(rem, env, state, dyn)
							} else {
								return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, alTail(sres), env), state, dyn)
							}
						}
					}
				} else if (alTruthy(truth) && alTruthy(alVecRef(state, 14))) {
					pr := xaGtypTagEqPair(c, env, state)
					if (pr == nil) {
						return xaGtypNarrowEnvLoop(rem, env, state, dyn)
					} else {
						return xaGtypNarrowEnvLoop(
							rem,
							xaGtypRefineAdtVar(alHead(pr), alTail(pr), env, state, dyn),
							state,
							dyn,
						)
					}
				} else {
					return xaGtypNarrowEnvLoop(rem, env, state, dyn)
				}
			}
		}
	}
}

// Entry point refining `env` along the truthy branch of `condexpr`.
func xaGtypIfThenEnv(condexpr any, env any, state any, dyn any) any {
	return xaGtypNarrowEnvLoop([]any{alCons(condexpr, true)}, env, state, dyn)
}

// Entry point refining `env` along the falsy branch of `condexpr` (else-branch of `if`, subsequent `cond` arms, later `or` operands).
func xaGtypIfElseEnv(condexpr any, env any, state any, dyn any) any {
	return xaGtypNarrowEnvLoop([]any{alCons(condexpr, nil)}, env, state, dyn)
}

// Refines a generic or concrete ADT scrutinee's per-field types inside a `case` arm (supporting unshadowed
// `(vec-ref v 0)` and `match`-generated `(if _ (__xa_b_vec-ref v 0) -1)` scrutinees with non-negative tag).
func xaGtypCaseArmEnv(scrut any, cl any, env any, state any, dyn any) any {
	if (pairp(alHead(cl)) && (alTail(alHead(cl)) == nil) && numberp(alHead(alHead(cl)))) {
		tagk := alHead(alHead(cl))
		isIf := (pairp(scrut) &&
			symbolp(alHead(scrut)) &&
			alEqual(alStr(alHead(scrut)), "if") &&
			alEqual(xaListLen(alTail(scrut)), 3))
		s0 := func() any { if alTruthy(isIf) { return func() any { if ((tagk >= 0) && alEqual(nth(3, scrut), -1)) { return nth(2, scrut) }; return nil }() }; return scrut }()
		rhn := func() any { if (pairp(s0) && symbolp(alHead(s0))) { return alStr(alHead(s0)) }; return "" }()
		shn := xaBiName(rhn)
		if (alEqual(shn, "vec-ref") &&
			alTruthy(xaGtypUnshadowedBiP(rhn, env, state)) &&
			alEqual(xaListLen(alTail(s0)), 2) &&
			symbolp(nth(1, s0)) &&
			alEqual(nth(2, s0), 0)) {
			return xaGtypRefineAdtVar(alStr(nth(1, s0)), tagk, env, state, dyn)
		} else {
			return env
		}
	} else {
		return env
	}
}

// True when any type-argument position `idx .. n-1` of `name` is non-covariant (`'strict`, `'inv`, or `'contra`).
func xaGtypHasNoncovPosP(name any, mode any, idx any, n any, subst any) any {
	if (idx >= n) {
		return nil
	} else if (!(alEq(xaGtypInvModeAt(name, mode, idx, subst), alSym("cov")))) {
		return true
	} else {
		return xaGtypHasNoncovPosP(name, mode, (idx + 1), n, subst)
	}
}

// True when expected type `tk` is an invariant/contravariant container/nominal or function type whose
// argument position may constrain a shared type variable more tightly than an earlier argument.
func xaGtypInvContainerP(tk any, subst any) any {
	d := xaGtypDeref(tk, subst)
	if (pairp(d) && (alEqual(alHead(d), "g") || alEqual(alHead(d), "m")) && stringp(nth(1, d))) {
		return xaGtypHasNoncovPosP(nth(1, d), xaGtypInvMode(nth(1, d)), 0, xaListLen(nth(2, d)), subst)
	} else if (pairp(d) && alEqual(alHead(d), "fn")) {
		return true
	} else {
		return nil
	}
}

// Non-raising pass of `xa-gtyp-chk-arg-pairs`: returns `(-1 . dyn)` when every argument fits its expected
// type (including effect-claim guards and unknown-value absorption), else `(i . dyn)` for the first failing index.
func xaGtypArgPairsFit(args any, exps any, dyn any, i any) any {
	if ((args == nil) || (exps == nil)) {
		return alCons(-1, dyn)
	} else {
		ta := alHead(args)
		tk := alHead(exps)
		if alTruthy(xaGtypArgSkipP(ta, tk, dyn)) {
			return xaGtypArgPairsFit(
				alTail(args),
				alTail(exps),
				func() any { if (ta == nil) { return alCons(xaGtypAbsorbUnkDeep(tk, alHead(dyn)), alTail(dyn)) }; return dyn }(),
				(i + 1),
			)
		} else {
			ur := xaGtypCompatOne(ta, tk, dyn)
			if alTruthy(alHead(ur)) {
				return xaGtypArgPairsFit(alTail(args), alTail(exps), alTail(ur), (i + 1))
			} else {
				return alCons(i, dyn)
			}
		}
	}
}

// Moves the 0-based element `i` of `xs` to the front while keeping all other elements in their original order.
func xaGtypNthFront(i any, xs any) any {
	return xaGtypNthFrontLoop(i, xs, nil)
}

// Tail-recursive worker of `xa-gtyp-nth-front`.
func xaGtypNthFrontLoop(i any, xs any, acc any) any {
	if (pairp(xs) == nil) {
		return xaRevPrepend(acc, xs)
	} else if (i <= 0) {
		return alCons(alHead(xs), xaRevPrepend(acc, alTail(xs)))
	} else {
		return xaGtypNthFrontLoop((i - 1), alTail(xs), alCons(alHead(xs), acc))
	}
}

// Unifies actual call argument types against expected parameter types during generic checking. Arguments unify
// left to right; if a later invariant, contravariant, or function parameter fails to fit a variable already pinned
// more loosely by an earlier argument (e.g. `(two-s (Sink (? i64)) (Sink i64))`), retries once from the original
// substitution with that argument unified first, falling back to the original left-to-right diagnostic on failure.
func xaGtypChkArgPairs(hn any, args any, exps any, state any, dyn any) any {
	r := xaGtypArgPairsFit(args, exps, dyn, 0)
	if (alHead(r) < 0) {
		return alTail(r)
	} else {
		r2 := func() any { if ((alHead(r) > 0) && alTruthy(xaGtypInvContainerP(nth(alHead(r), exps), alHead(alTail(r))))) { return xaGtypArgPairsFit(xaGtypNthFront(alHead(r), args), xaGtypNthFront(alHead(r), exps), dyn, 0) }; return r }()
		if (alHead(r2) < 0) {
			return alTail(r2)
		} else {
			return xaGtypChkArgPairsRaise(hn, args, exps, state, dyn)
		}
	}
}

// Raising left-to-right pass of `xa-gtyp-chk-arg-pairs`: raises capability errors on function sub-effect
// mismatches and type errors on all other mismatches.
func xaGtypChkArgPairsRaise(hn any, args any, exps any, state any, dyn any) any {
	if ((args == nil) || (exps == nil)) {
		return dyn
	} else {
		ta := alHead(args)
		tk := alHead(exps)
		if alTruthy(xaGtypArgSkipP(ta, tk, dyn)) {
			return xaGtypChkArgPairsRaise(
				hn,
				alTail(args),
				alTail(exps),
				state,
				func() any { if (ta == nil) { return alCons(xaGtypAbsorbUnkDeep(tk, alHead(dyn)), alTail(dyn)) }; return dyn }(),
			)
		} else {
			ur := xaGtypCompatOne(ta, tk, dyn)
			if alTruthy(alHead(ur)) {
				return xaGtypChkArgPairsRaise(hn, alTail(args), alTail(exps), state, alTail(ur))
			} else {
				da := xaGtypDeref(ta, alHead(dyn))
				dk := xaGtypDeref(tk, alHead(dyn))
				if (pairp(da) &&
					alEqual(alHead(da), "fn") &&
					pairp(dk) &&
					alEqual(alHead(dk), "fn") &&
					alEqual(xaListLen(nth(1, da)), xaListLen(nth(1, dk))) &&
					(!(alTruthy(xaGtypEffSubP(xaGtypFnEff(da), xaGtypFnEff(dk)))))) {
					panic(alCat("Capability error in ", alCat(alVecRef(state, 0), alCat(": function effect ", alCat(xaGtypFmtEff(xaGtypFnEff(da)), alCat(" exceeds expected ", xaGtypFmtEff(xaGtypFnEff(dk))))))))
				} else {
					panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected ", alCat(xaGtypFmtEval(tk, alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(ta, alHead(dyn), nil)))))))))
				}
			}
		}
	}
}

// Recognizes an unshadowed list/vector literal constructor (`(list ...)`, `(vec ...)`, a quoted proper list or
// vector, or a `#(...)` literal). The type the checker infers for such an expression lists exactly the element
// types it is built from, so a heterogeneous one may be checked element by element against its expected type.
func xaGtypLitCtorExprP(e any, env any, state any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				xaProperListP(e),
				func() any {
					return alAnd(
						symbolp(alHead(e)),
						func() any {
							return alAnd(
								(!(alHead(e) == nil)),
								func() any {
									return func() any {
										hs := stringDowncase(alStr(alHead(e)))
										if (alEqual(hs, "list") || alEqual(hs, "vec")) {
											return xaGtypBuiltinHeadP(hs, env, state)
										} else if alEqual(hs, "quote") {
											return alAnd(
												pairp(alTail(e)),
												func() any {
													return alAnd(pairp(nth(1, e)), func() any { return xaProperListP(nth(1, e)) })
												},
											)
										} else if alEqual(hs, "__xa_vec_lit") {
											return true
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

// Checks a heterogeneous literal's element types `es` one by one against the element type `u` of its expected
// immutable `(list u)` / `(vec u)` container, returning `(ok . dyn)`.
func xaGtypLitElemsFit(es any, u any, dyn any) any {
	if (es == nil) {
		return alCons(true, dyn)
	} else {
		ur := xaGtypCompatOne(alHead(es), u, dyn)
		if alTruthy(alHead(ur)) {
			return xaGtypLitElemsFit(alTail(es), u, alTail(ur))
		} else {
			return alCons(nil, dyn)
		}
	}
}

// Accepts the list/vector literal `e`, whose inferred heterogeneous type is `ta`, as the expected `(list U)` /
// `(vec U)` type `tk` of the same constructor when every element fits `U`, so `(list 1 "a")` is a
// `(list (or i64 str))`. Only a literal qualifies: a bound variable's heterogeneous type may come from a join
// that kept one branch's element types. Returns `(ok . dyn)`, `ok` nil when the rule does not apply.
func xaGtypLitFit(e any, ta any, tk any, env any, state any, dyn any) any {
	da := xaGtypDeref(ta, alHead(dyn))
	dk := xaGtypDeref(tk, alHead(dyn))
	if (pairp(da) &&
		alEqual(alHead(da), "h") &&
		(!(xaGtypHetElems(da) == nil)) &&
		pairp(dk) &&
		alEqual(alHead(dk), "g") &&
		alEqual(nth(1, da), nth(1, dk)) &&
		(alEqual(nth(1, da), "list") ||
			(alEqual(nth(1, da), "vec") &&
				(!(xaGtypHetDistinct(xaGtypHetElems(da), alHead(dyn), nil, 0) == nil)))) &&
		alEqual(xaListLen(nth(2, dk)), 1) &&
		alTruthy(xaGtypLitCtorExprP(e, env, state))) {
		return xaGtypLitElemsFit(xaGtypHetElems(da), alHead(nth(2, dk)), dyn)
	} else {
		return alCons(nil, dyn)
	}
}

// Replaces the type of every list/vector literal argument that `xa-gtyp-lit-fit` accepts with its expected type,
// so the ordinary argument check that follows sees a fitting container, and gives an inline `lambda` argument a
// provisional result variable (`xa-gtyp-lam-arg-provisional`); returns `(arg-types . dyn)`.
func xaGtypLitArgs(exprs any, tas any, tks any, env any, state any, dyn any, acc any) any {
	if ((pairp(exprs) == nil) || (tas == nil) || (tks == nil)) {
		return alCons(xaAppendFast(reverse(acc), tas), dyn)
	} else {
		fr := xaGtypLitFit(alHead(exprs), alHead(tas), alHead(tks), env, state, dyn)
		if alTruthy(alHead(fr)) {
			return xaGtypLitArgs(
				alTail(exprs),
				alTail(tas),
				alTail(tks),
				env,
				state,
				alTail(fr),
				alCons(alHead(tks), acc),
			)
		} else {
			pr := xaGtypLamArgProvisional(alHead(exprs), alHead(tas), alHead(tks), dyn)
			return xaGtypLitArgs(
				alTail(exprs),
				alTail(tas),
				alTail(tks),
				env,
				state,
				alTail(pr),
				alCons(alHead(pr), acc),
			)
		}
	}
}

// Gives an inline `lambda` argument `e` without a declared return type, whose body's type is still unknown (`nil`),
// a fresh result variable while it meets an expected function type `tk` of its arity: `xa-gtyp-refine-lambda-args`
// re-checks that body against the expected result right after the call's arguments unify, so the provisional `nil`
// must not absorb the expected result's variables into `any` (`xa-gtyp-absorb-unk-deep`) the way a function value
// of unknown result type does. Returns `(type . dyn)`.
func xaGtypLamArgProvisional(e any, ta any, tk any, dyn any) any {
	da := xaGtypDeref(ta, alHead(dyn))
	dk := xaGtypUnwrapOpt(tk, alHead(dyn))
	if (pairp(e) &&
		symbolp(alHead(e)) &&
		alEqual(alStr(alHead(e)), "lambda") &&
		pairp(alTail(e)) &&
		pairp(alTail(alTail(e))) &&
		pairp(da) &&
		alEqual(alHead(da), "fn") &&
		(nth(2, da) == nil) &&
		pairp(dk) &&
		alEqual(alHead(dk), "fn") &&
		alEqual(xaListLen(nth(1, e)), xaListLen(nth(1, dk))) &&
		(nth(2, xaParseLambdaHdr(alTail(e))) == nil)) {
		gid := alTail(dyn)
		return alCons(xaGtypMkFn(nth(1, da), []any{"uv", gid}, xaGtypFnEff(da)), alCons(alHead(dyn), (gid + 1)))
	} else {
		return alCons(ta, dyn)
	}
}

// Unifies builtin call arguments, skipping unconstrained actuals before consulting the signature table.
// `symbol-to-string` also accepts the bool and nil singletons alongside symbols.
func xaGtypChkBiArgs(hn any, argc any, args any, idx any, state any, dyn any) any {
	if (args == nil) {
		return dyn
	} else {
		ta := alHead(args)
		tk := func() any { if (ta == nil) { return nil }; return xaGtypNormBase(xaTypBuiltinArgType(hn, argc, idx)) }()
		if ((tk == nil) ||
			(alEqual(hn, "symbol-to-string") &&
				alEqual(argc, 1) &&
				alTruthy(func() any {
					da := xaGtypDeref(ta, alHead(dyn))
					return (alEqual(da, "bool") || alEqual(da, "nil"))
				}()))) {
			return xaGtypChkBiArgs(hn, argc, alTail(args), (idx + 1), state, dyn)
		} else {
			ur := xaGtypCompatOne(ta, tk, dyn)
			if alTruthy(alHead(ur)) {
				return xaGtypChkBiArgs(hn, argc, alTail(args), (idx + 1), state, alTail(ur))
			} else {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected ", alCat(xaGtypFmtEval(tk, alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(ta, alHead(dyn), nil)))))))))
			}
		}
	}
}

// Tests whether a dereferenced type term is any kind of list (`"list"`, `("g" "list" _)`, `("h" "list")`).
func xaGtypIsListLikeP(t0 any) any {
	return (alEqual(t0, "list") ||
		(pairp(t0) &&
			(alEqual(alHead(t0), "g") || alEqual(alHead(t0), "h")) &&
			alEqual(nth(1, t0), "list")))
}

// Tests whether a dereferenced type term is any kind of vector (`"vec"`, `("g" "vec"|"tuple" _)`, `("h" "vec" _)`).
func xaGtypIsVecLikeP(t0 any) any {
	return (alEqual(t0, "vec") ||
		(pairp(t0) && alEqual(alHead(t0), "h") && alEqual(nth(1, t0), "vec")) ||
		(pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			(alEqual(nth(1, t0), "vec") || alEqual(nth(1, t0), "tuple"))))
}

// Joins a non-empty list of element types under `dyn`, promoting `nil` + `T` to `(? T)`, widening mixed
// list-of-lists / vec-of-vecs to `"list"` / `"vec"`, keeping typed pids of differing protocols apart as their
// closed union, and returning `"__het__"` on unrelated concrete conflicts. A kept element type has its bottom slots
// filled from the other (`xa-gtyp-bot-keep`), so `(list (Some r) (None))` stays `(list (Opt R))`.
func xaGtypJoinListLoop(xs any, acc any, hasany any, dyn any) any {
	if (xs == nil) {
		return alCons(func() any { if alTruthy(hasany) { return nil }; return acc }(), dyn)
	} else {
		subst := alHead(dyn)
		d1 := xaGtypStripVecTp(xaGtypDeref(acc, subst))
		d2 := xaGtypStripVecTp(xaGtypDeref(alHead(xs), subst))
		if alEqual(d2, "__err__") {
			return xaGtypJoinListLoop(alTail(xs), d1, hasany, dyn)
		} else if alEqual(d1, "__err__") {
			return xaGtypJoinListLoop(alTail(xs), d2, hasany, dyn)
		} else if (d2 == nil) {
			return xaGtypJoinListLoop(alTail(xs), d1, true, dyn)
		} else if (d1 == nil) {
			return xaGtypJoinListLoop(alTail(xs), d2, true, dyn)
		} else if (alEqual(d1, "nil") && alEqual(d2, "nil")) {
			return xaGtypJoinListLoop(alTail(xs), "nil", hasany, dyn)
		} else if alEqual(d1, "nil") {
			return xaGtypJoinListLoop(alTail(xs), xaGtypMkOptK(d2, true), hasany, dyn)
		} else if alEqual(d2, "nil") {
			return xaGtypJoinListLoop(alTail(xs), xaGtypMkOptK(d1, true), hasany, dyn)
		} else if (((pairp(d1) && alEqual(alHead(d1), "uv")) || (pairp(d2) && alEqual(alHead(d2), "uv"))) &&
			(!(alEqual(d1, d2)))) {
			return xaGtypJoinListLoop(alTail(xs), d1, true, dyn)
		} else {
			ur := xaGtypUnifyOne(d1, d2, dyn)
			if alTruthy(alHead(ur)) {
				dyn1 := alTail(ur)
				return xaGtypJoinListLoop(alTail(xs), xaGtypBotKeep(d1, d2, alHead(dyn1)), hasany, dyn1)
			} else {
				ur2 := xaGtypUnifyOne(d2, d1, dyn)
				if alTruthy(alHead(ur2)) {
					dyn1 := alTail(ur2)
					return xaGtypJoinListLoop(alTail(xs), xaGtypBotKeep(d2, d1, alHead(dyn1)), hasany, dyn1)
				} else if (alTruthy(xaGtypIsListLikeP(d1)) && alTruthy(xaGtypIsListLikeP(d2))) {
					return xaGtypJoinListLoop(alTail(xs), "list", hasany, dyn)
				} else if (alTruthy(xaGtypIsVecLikeP(d1)) && alTruthy(xaGtypIsVecLikeP(d2))) {
					return xaGtypJoinListLoop(alTail(xs), "vec", hasany, dyn)
				} else if (alTruthy(xaGtypTypedPidsP(d1)) && alTruthy(xaGtypTypedPidsP(d2))) {
					return xaGtypJoinListLoop(alTail(xs), xaGtypMkOr([]any{d1, d2}), hasany, dyn)
				} else {
					return alCons("__het__", dyn)
				}
			}
		}
	}
}

// Tests whether a dereferenced type is a typed pid `(pid M)`, a closed union of typed pids, or a nullable one
// (a `nil` element joined first), so a container literal mixing protocols types its elements as their union
// instead of the gradual heterogeneous `any`.
func xaGtypTypedPidsP(d any) any {
	if alTruthy(xaGtypOrP(d)) {
		return xaGtypTypedPidAllP(nth(1, d))
	} else if (pairp(d) && alEqual(alHead(d), "?") && pairp(alTail(d))) {
		return xaGtypTypedPidsP(nth(1, d))
	} else {
		return (pairp(d) && alEqual(alHead(d), "g") && alEqual(nth(1, d), "pid"))
	}
}

// Tests whether every closed-union member is a typed pid `(pid M)`.
func xaGtypTypedPidAllP(ms any) any {
	if (ms == nil) {
		return true
	} else if (pairp(alHead(ms)) && alEqual(alHead(alHead(ms)), "g") && alEqual(nth(1, alHead(ms)), "pid")) {
		return xaGtypTypedPidAllP(alTail(ms))
	} else {
		return nil
	}
}

// Entry point joining element types of a container literal into a single element type, `nil`, or `"__het__"`.
func xaGtypJoinList(xs any, dyn any) any {
	if (xs == nil) {
		return alCons(nil, dyn)
	} else {
		d0 := xaGtypStripVecTp(xaGtypDeref(alHead(xs), alHead(dyn)))
		hasany := (d0 == nil)
		return xaGtypJoinListLoop(alTail(xs), d0, hasany, dyn)
	}
}

// Infers the container type of an untagged `(vec ...)` call from its element types (`("g" "vec" (T) arg_vals)`
// or `("h" "vec" arg_vals)`), preserving per-slot literal types for fixed-arity `(tuple ...)` checking.
func xaGtypEvalVecElems(arg_vals any, dyn any) any {
	if (arg_vals == nil) {
		gid := alTail(dyn)
		return alCons([]any{"g", "vec", []any{[]any{"uv", gid}}, alSym("empty")}, alCons(alHead(dyn), (gid + 1)))
	} else {
		jr := xaGtypJoinList(arg_vals, dyn)
		jt := alHead(jr)
		dyn1 := alTail(jr)
		if alEqual(jt, "__het__") {
			return alCons([]any{"h", "vec", arg_vals}, dyn1)
		} else if alEqual(jt, "__err__") {
			gid := alTail(dyn1)
			return alCons([]any{"g", "vec", []any{[]any{"uv", gid}}, arg_vals}, alCons(alHead(dyn1), (gid + 1)))
		} else if (jt == nil) {
			return alCons([]any{"g", "vec", []any{nil}, arg_vals}, dyn1)
		} else {
			return alCons([]any{"g", "vec", []any{jt}, arg_vals}, dyn1)
		}
	}
}

// Replaces any unbound unification variables `("uv" ...)` left after constructor argument unification with
// `nil` (`any`) while preserving phantom bottom `"__err__"` slots (e.g. `None`) and concrete types.
func xaGtypEraseUnboundUvs(uvs any, subst any, acc any) any {
	if (uvs == nil) {
		return reverse(acc)
	} else {
		d := xaGtypDeref(alHead(uvs), subst)
		return xaGtypEraseUnboundUvs(
			alTail(uvs),
			subst,
			alCons(func() any { if (pairp(d) && alEqual(alHead(d), "uv")) { return nil }; return d }(), acc),
		)
	}
}

// Checks element-wise whether a candidate `(vec tag ...)` argument type list statically satisfies expected
// field types without throwing on mismatch; returns `(ok . updated-dyn)`.
func xaGtypVecFieldsFitLoop(vals any, exps any, dyn any) any {
	if (vals == nil) {
		return alCons(true, dyn)
	} else {
		subst := alHead(dyn)
		da := xaGtypDeref(alHead(vals), subst)
		dk := xaGtypDeref(alHead(exps), subst)
		if ((dk == nil) || alEqual(dk, "bool")) {
			return xaGtypVecFieldsFitLoop(alTail(vals), alTail(exps), dyn)
		} else if (pairp(dk) && alEqual(alHead(dk), "uv")) {
			if (da == nil) {
				return xaGtypVecFieldsFitLoop(
					alTail(vals),
					alTail(exps),
					alCons(xaGtypAbsorbUnkDeep(dk, subst), alTail(dyn)),
				)
			} else {
				ur := xaGtypUnifyOne(da, dk, dyn)
				if alTruthy(alHead(ur)) {
					return xaGtypVecFieldsFitLoop(alTail(vals), alTail(exps), alTail(ur))
				} else {
					return alCons(nil, dyn)
				}
			}
		} else if ((da == nil) || alEqual(da, "__err__")) {
			return alCons(nil, dyn)
		} else if (stringp(dk) && stringp(da) && (!(alEqual(dk, da)))) {
			return alCons(nil, dyn)
		} else {
			ur := xaGtypCompatOne(da, dk, dyn)
			if alTruthy(alHead(ur)) {
				return xaGtypVecFieldsFitLoop(alTail(vals), alTail(exps), alTail(ur))
			} else {
				return alCons(nil, dyn)
			}
		}
	}
}

// Verifies length parity and element-wise static type fit for a candidate struct/ADT `(vec ...)` call.
func xaGtypVecFieldsFitP(vals any, exps any, dyn any) any {
	if (!(alEqual(xaListLen(vals), xaListLen(exps)))) {
		return alCons(nil, dyn)
	} else {
		return xaGtypVecFieldsFitLoop(vals, exps, dyn)
	}
}

// Infers struct/ADT/`pvec` types for `(vec tag ...)` and raw struct constructors only when arity, layout,
// and every element statically fit declared field types; otherwise infers untagged vector element types.
func xaGtypEvalVec(hn any, args_orig any, arg_vals any, state any, dyn any) any {
	st0 := alVecRef(state, 3)
	fb := func() any { if alEqual(hn, "vec") { return "vec" }; return nil }()
	if (pairp(args_orig) &&
		pairp(alHead(args_orig)) &&
		symbolp(alHead(alHead(args_orig))) &&
		alEqual(alStr(alHead(alHead(args_orig))), "quote") &&
		pairp(alTail(alHead(args_orig))) &&
		(alTail(alTail(alHead(args_orig))) == nil) &&
		symbolp(nth(1, alHead(args_orig)))) {
		qs := stringDowncase(alStr(nth(1, alHead(args_orig))))
		if (alEqual(qs, "__pvec") && alEqual(hn, "vec") && alEqual(xaListLen(args_orig), 5)) {
			return alCons("pvec", dyn)
		} else if ((alLen(qs) >= 10) && alEqual(alSub(qs, 0, 9), "__struct_")) {
			sname := alSub(qs, 9, alLen(qs))
			st := alCat("struct:", sname)
			rec := xaSbGetVal(st, st0)
			tm := xaSbGetVal(alCat(" ?typmeta:", sname), st0)
			if ((rec == nil) || (alHead(rec) < 0) || (tm == nil)) {
				if alEqual(hn, "vec") {
					return xaGtypEvalVecElems(arg_vals, dyn)
				} else {
					return alCons(nil, dyn)
				}
			} else {
				nt := nth(0, tm)
				isgen := (nt > 0)
				israwf64 := alAnd((isgen == nil), func() any { return xaTypAllF64FieldsP(alTail(rec)) })
				israwi64 := alAnd(
					(israwf64 == nil),
					func() any {
						return alAnd((isgen == nil), func() any { return xaTypAllI64FieldsP(alTail(rec)) })
					},
				)
				repok := func() any {
					if alEqual(hn, "vec") {
						return ((israwf64 == nil) && (israwi64 == nil))
					} else if alEqual(hn, "__xa_raw_f64_struct") {
						return israwf64
					} else {
						return israwi64
					}
				}()
				if (repok == nil) {
					if alEqual(hn, "vec") {
						return xaGtypEvalVecElems(arg_vals, dyn)
					} else {
						return alCons(nil, dyn)
					}
				} else if (isgen == nil) {
					exps := xaGtypRawList(nth(2, tm), nil, st0, nil)
					fit := xaGtypVecFieldsFitP(alTail(arg_vals), exps, dyn)
					if alTruthy(alHead(fit)) {
						return alCons(st, alTail(fit))
					} else if alEqual(hn, "vec") {
						return xaGtypEvalVecElems(arg_vals, dyn)
					} else {
						return alCons(nil, dyn)
					}
				} else {
					tps := nth(1, tm)
					fr := xaGtypFreshFromList(tps, nil, alTail(dyn))
					tmap1 := alHead(fr)
					dyn1 := alCons(alHead(dyn), alTail(fr))
					uvs := xaGtypUvsFromTmap(tps, xaGtypVariantTmap(tps, nth(2, tm), tmap1), nil)
					exps := xaGtypRawList(nth(2, tm), tmap1, st0, nil)
					fit := xaGtypVecFieldsFitP(alTail(arg_vals), exps, dyn1)
					if alTruthy(alHead(fit)) {
						dyn2 := alTail(fit)
						euvs := xaGtypEraseUnboundUvs(uvs, alHead(dyn2), nil)
						return alCons(xaGtypResolveEval([]any{"g", sname, euvs}, alHead(dyn2), nil), dyn2)
					} else if alEqual(hn, "vec") {
						return xaGtypEvalVecElems(arg_vals, dyn)
					} else {
						return alCons(nil, dyn)
					}
				}
			}
		} else {
			if alEqual(hn, "vec") {
				return xaGtypEvalVecElems(arg_vals, dyn)
			} else {
				return alCons(nil, dyn)
			}
		}
	} else if (alEqual(hn, "vec") && pairp(args_orig) && numberp(alHead(args_orig))) {
		tagk := alHead(args_orig)
		dstr := xaSbGetVal(alCat("datatag:", alStr(tagk)), st0)
		if (dstr == nil) {
			return xaGtypEvalVecElems(arg_vals, dyn)
		} else {
			tname := alSub(dstr, 7, alLen(dstr))
			dhit := xaSbGetVal(alCat("data:", tname), st0)
			tm := xaSbGetVal(alCat(" ?typmeta:", tname), st0)
			if ((dhit == nil) || (tm == nil)) {
				return xaGtypEvalVecElems(arg_vals, dyn)
			} else {
				base := alHead(dhit)
				vmeta := nth(1, dhit)
				idx := (tagk - base)
				rawvars := nth(2, tm)
				if ((idx < 0) || (idx >= xaListLen(vmeta)) || (idx >= xaListLen(rawvars))) {
					return xaGtypEvalVecElems(arg_vals, dyn)
				} else {
					nt := nth(0, tm)
					if (nt <= 0) {
						exps := xaGtypRawList(alTail(nth(idx, rawvars)), nil, st0, nil)
						fit := xaGtypVecFieldsFitP(alTail(arg_vals), exps, dyn)
						if alTruthy(alHead(fit)) {
							return alCons(dstr, alTail(fit))
						} else {
							return xaGtypEvalVecElems(arg_vals, dyn)
						}
					} else {
						tps := nth(1, tm)
						fr := xaGtypFreshFromList(tps, nil, alTail(dyn))
						tmap1 := alHead(fr)
						dyn1 := alCons(alHead(dyn), alTail(fr))
						fields := alTail(nth(idx, rawvars))
						uvs := xaGtypUvsFromTmap(tps, xaGtypVariantTmap(tps, fields, tmap1), nil)
						exps := xaGtypRawList(fields, tmap1, st0, nil)
						fit := xaGtypVecFieldsFitP(alTail(arg_vals), exps, dyn1)
						if alTruthy(alHead(fit)) {
							dyn2 := alTail(fit)
							euvs := xaGtypEraseUnboundUvs(uvs, alHead(dyn2), nil)
							return alCons(xaGtypResolveEval([]any{"g", tname, euvs}, alHead(dyn2), nil), dyn2)
						} else {
							return xaGtypEvalVecElems(arg_vals, dyn)
						}
					}
				}
			}
		}
	} else {
		if alEqual(hn, "vec") {
			return xaGtypEvalVecElems(arg_vals, dyn)
		} else {
			return alCons(fb, dyn)
		}
	}
}

// Returns the element type (`"i64"` or `"f64"`) for `at`/`vec-ref` on primitive indexable types
// (`str`, `slice`, and packed typed vectors), or `nil` otherwise.
func xaGtypEvalVecrefPrim(t0 any, dyn any) any {
	if (stringp(t0) &&
		(alEqual(t0, "str") ||
			alEqual(t0, "slice") ||
			alEqual(t0, "i64-vec") ||
			alEqual(t0, "i32-vec") ||
			alEqual(t0, "u8-vec"))) {
		return alCons("i64", dyn)
	} else if (alEqual(t0, "f64-vec") || alEqual(t0, "f32-vec")) {
		return alCons("f64", dyn)
	} else {
		return alCons(nil, dyn)
	}
}

// Widens an inferred map-literal builder `("m" "map" (K V))` on `put`/`map-put`, promoting `nil` + `T` to `(? T)`
// and marking concrete mismatches as `"__het__"` so heterogeneous option maps remain valid as `map` / `(map K any)`.
func xaGtypPutInferredMap(margs any, tk any, tv any, dyn any) any {
	mk := nth(0, margs)
	mv := nth(1, margs)
	rk := func() any {
		if alEqual(mk, "__het__") {
			return alCons("__het__", dyn)
		} else {
			ur := xaGtypUnifyOne(tk, mk, dyn)
			if alTruthy(alHead(ur)) {
				return alCons(xaGtypBotKeep(tk, mk, alHead(alTail(ur))), alTail(ur))
			} else {
				jr := xaGtypJoin2Strict(tk, mk, dyn, true)
				if (alHead(jr) == nil) {
					return alCons("__het__", dyn)
				} else {
					return jr
				}
			}
		}
	}()
	nk := alHead(rk)
	dyn1 := alTail(rk)
	rv := func() any {
		if alEqual(mv, "__het__") {
			return alCons("__het__", dyn1)
		} else {
			ur := xaGtypUnifyOne(tv, mv, dyn1)
			if alTruthy(alHead(ur)) {
				return alCons(xaGtypBotKeep(tv, mv, alHead(alTail(ur))), alTail(ur))
			} else {
				jr := xaGtypJoin2Strict(tv, mv, dyn1, true)
				if (alHead(jr) == nil) {
					return alCons("__het__", dyn1)
				} else {
					return jr
				}
			}
		}
	}()
	nv := alHead(rv)
	dyn2 := alTail(rv)
	return alCons(xaGtypResolveEval([]any{"m", "map", []any{nk, nv}}, alHead(dyn2), nil), dyn2)
}

// Tests whether a dereferenced type term is bare `"pvec"` or parameterized `("g" "pvec" ...)`.
func xaGtypIsPvecTypeP(t0 any) any {
	return (alEqual(t0, "pvec") || (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "pvec")))
}

// Tests whether a base type string names a packed flat vector (`i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`).
func xaGtypPackedVecStrP(t0 any) any {
	return alAnd(
		stringp(t0),
		func() any {
			return xaStrIn(t0, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec")
		},
	)
}

// Tests whether a base type string names a non-container scalar type rejected by `vec-set`/`put`.
func xaGtypScalarStrP(t0 any) any {
	return alAnd(
		stringp(t0),
		func() any {
			return xaStrIn(t0, "i64", "f64", "bool", "str", "sym", "slice", "strbuf", "pid", "fn", "future", "nil")
		},
	)
}

// Constant index of an indexing call on a DECLARED length-indexed vector; a length merely inferred from a
// `*-make` call yields `nil` so such a call keeps the runtime trap its `xa-try` callers expect.
func xaGtypVecnDeclIdx(t0 any, args_orig any) any {
	if alTruthy(xaGtypVnInferredP(t0)) {
		return nil
	} else {
		return nth(1, args_orig)
	}
}

// Rejects a compile-time constant index that provably traps on a length-indexed vector, accepting the
// negative-from-the-end form `-N .. -1` exactly as the runtime does.
func xaGtypChkVecnIdx(hn any, idx any, n any, state any) any {
	if (numberp(idx) && (f64p(idx) == nil) && ((idx < (0 - n)) || (idx >= n))) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": index ", alCat(alStr(idx), alCat(" out of bounds for ", alCat(hn, alCat(" on a length-", alStr(n), " vector"))))))))
	} else {
		return true
	}
}

// Names the length-indexed vector kind a packed builtin operates on (`"f64-vec-ref"` -> `"f64-vec"`), or
// `nil` when `hn` is not one of the packed `*-ref` / `*-set` / `*-make` operations at that arity.
func xaGtypPackedBiKind(hn any, argc any) any {
	n := alLen(hn)
	if (alEqual(argc, 2) && (n > 4) && alEqual(alSub(hn, (n - 4), n), "-ref")) {
		return xaGtypPackedKindOrNil(alSub(hn, 0, (n - 4)))
	} else if (alEqual(argc, 3) && (n > 4) && alEqual(alSub(hn, (n - 4), n), "-set")) {
		return xaGtypPackedKindOrNil(alSub(hn, 0, (n - 4)))
	} else if (alEqual(argc, 2) && (n > 5) && alEqual(alSub(hn, (n - 5), n), "-make")) {
		return xaGtypPackedKindOrNil(alSub(hn, 0, (n - 5)))
	} else {
		return nil
	}
}

// Returns `k` when it names a packed flat vector kind, else `nil`.
func xaGtypPackedKindOrNil(k any) any {
	if alTruthy(xaVecnPackedKindP(k)) {
		return k
	} else {
		return nil
	}
}

// Names the packed vector kind CONSTRUCTED by a 1-argument `*-from-list` builtin, which is the only way
// `f64-vec` values are built, so `(f64-vec N)` stays an inhabitable type rather than a dead annotation.
func xaGtypPackedFromlistKind(hn any, argc any) any {
	n := alLen(hn)
	if (alEqual(argc, 1) && (n > 10) && alEqual(alSub(hn, (n - 10), n), "-from-list")) {
		return xaGtypPackedKindOrNil(alSub(hn, 0, (n - 10)))
	} else {
		return nil
	}
}

// Names the packed vector kind of a LENGTH-PRESERVING elementwise builtin (`f64-vec-add`, `f64-vec-mul`,
// `f64-vec-scale`, `f32-vec-add`, `f32-vec-scale`, `i32-vec-add`), whose result has exactly the length of
// its first argument; `*-set` keeps its length through `xa-gtyp-eval-packed-vecn`'s 3-argument path.
func xaGtypPackedKeeplenKind(hn any, argc any) any {
	if (!(alEqual(argc, 2))) {
		return nil
	} else if alTruthy(xaStrIn(hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale")) {
		return "f64-vec"
	} else if alTruthy(xaStrIn(hn, "f32-vec-add", "f32-vec-scale")) {
		return "f32-vec"
	} else if alEqual(hn, "i32-vec-add") {
		return "i32-vec"
	} else {
		return nil
	}
}

// Reports whether `hn` at arity `argc` is a packed vector operation whose length-indexed behavior
// `xa-gtyp-eval-packed-vecn` refines (`*-ref` / `*-set` / `*-make`, `*-from-list`, length-preserving ops).
func xaGtypPackedBiP(hn any, argc any) any {
	return ((!(xaGtypPackedBiKind(hn, argc) == nil)) ||
		(!(xaGtypPackedFromlistKind(hn, argc) == nil)) ||
		(!(xaGtypPackedKeeplenKind(hn, argc) == nil)))
}

// Length of a literal list argument (`(list e ...)`, `'(e ...)`, `nil`) written at a call site, or `nil`
// when the argument is anything else or `list` is shadowed by a local or user definition.
func xaGtypLitListLen(x any, env any, state any) any {
	if (x == nil) {
		return 0
	} else if alEqual(x, []any{alSym("quote"), nil}) {
		return 0
	} else if (pairp(x) == nil) {
		return nil
	} else if (symbolp(alHead(x)) && alEqual(alStr(alHead(x)), "quote") && alEqual(xaListLen(alTail(x)), 1)) {
		q := nth(1, x)
		if (pairp(q) && alTruthy(xaProperListP(q))) {
			return xaListLen(q)
		} else {
			return nil
		}
	} else if (symbolp(alHead(x)) &&
		alTruthy(xaProperListP(x)) &&
		alEqual(xaBiName(alStr(alHead(x))), "list") &&
		alTruthy(xaGtypUnshadowedBiP(alStr(alHead(x)), env, state))) {
		return xaListLen(alTail(x))
	} else {
		return nil
	}
}

// Refines a packed vector builtin on a length-indexed receiver: `*-make` and `*-from-list` with a literal
// length infer `(f64-vec N)`, an elementwise op keeps its first argument's length, `*-ref` / `*-set` reject
// a provably out-of-range constant index, and `*-set` keeps the length in its result. Returns `nil` when no
// length index is involved so the generic path applies.
func xaGtypEvalPackedVecn(hn any, argc any, args_orig any, arg_vals any, env any, state any, dyn any) any {
	vk := xaGtypPackedBiKind(hn, argc)
	if (vk == nil) {
		return xaGtypEvalPackedVecnExt(hn, argc, args_orig, arg_vals, env, state, dyn)
	} else if alEqual(argc, 2) {
		if alEqual(alSub(hn, (alLen(hn) - 5), alLen(hn)), "-make") {
			nlit := alHead(args_orig)
			dyn1 := xaGtypChkBiArgs(hn, argc, arg_vals, 0, state, dyn)
			if alTruthy(xaVecnLenOkP(nlit)) {
				return alCons(xaGtypMkVnK(vk, xaVecnPackedElem(vk), nlit, alSym("inf")), dyn1)
			} else {
				return alCons(vk, dyn1)
			}
		} else {
			t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
			if (xaGtypVnP(t0) == nil) {
				return nil
			} else {
				dyn1 := xaGtypChkBiArgs(hn, argc, arg_vals, 0, state, dyn)
				_b := xaGtypChkVecnIdx(hn, xaGtypVecnDeclIdx(t0, args_orig), nth(3, t0), state)
				return alCons(xaVecnPackedElem(vk), dyn1)
			}
		}
	} else {
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if (xaGtypVnP(t0) == nil) {
			return nil
		} else {
			dyn1 := xaGtypChkBiArgs(hn, argc, arg_vals, 0, state, dyn)
			_b := xaGtypChkVecnIdx(hn, xaGtypVecnDeclIdx(t0, args_orig), nth(3, t0), state)
			return alCons(t0, dyn1)
		}
	}
}

// Length-index refinement of the packed builtins outside the `*-ref` / `*-set` / `*-make` trio: a
// `*-from-list` of a literal list of length `N` infers `(kind N)`, and an elementwise op inherits the
// length index of its first argument. Lengths inferred here stay marked `'inf`, so they type-check as
// `(f64-vec N)` without ever turning a runtime bounds trap into a compile-time rejection.
func xaGtypEvalPackedVecnExt(hn any, argc any, args_orig any, arg_vals any, env any, state any, dyn any) any {
	fk := xaGtypPackedFromlistKind(hn, argc)
	if (!(fk == nil)) {
		nlit := xaGtypLitListLen(alHead(args_orig), env, state)
		dyn1 := xaGtypChkBiArgs(hn, argc, arg_vals, 0, state, dyn)
		if ((!(nlit == nil)) && alTruthy(xaVecnLenOkP(nlit))) {
			return alCons(xaGtypMkVnK(fk, xaVecnPackedElem(fk), nlit, alSym("inf")), dyn1)
		} else {
			return alCons(fk, dyn1)
		}
	} else {
		kk := xaGtypPackedKeeplenKind(hn, argc)
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if ((kk == nil) || (xaGtypVnP(t0) == nil) || (alEqual(nth(1, t0), kk) == nil)) {
			return nil
		} else {
			dyn1 := xaGtypChkBiArgs(hn, argc, arg_vals, 0, state, dyn)
			return alCons(xaGtypMkVnK(kk, xaVecnPackedElem(kk), nth(3, t0), alSym("inf")), dyn1)
		}
	}
}

// Explicit-stack test for effect information anywhere inside an instantiated type term: a function type
// carrying a non-empty effect annotation, or a bare effect argument. Only such a slot needs the precise
// closed union below; every other slot keeps the gradual `any` the checker already produced, so inference
// elsewhere is untouched.
func xaGtypTypeHasEffP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := alHead(stk)
		rem := alTail(stk)
		if (pairp(t0) == nil) {
			return xaGtypTypeHasEffP(rem)
		} else if alEqual(alHead(t0), "eff") {
			return true
		} else if (alEqual(alHead(t0), "fn") && alTruthy(xaGtypEffNonemptyP(xaGtypFnEff(t0)))) {
			return true
		} else {
			return xaGtypTypeHasEffP(alCons(alHead(t0), alCons(alTail(t0), rem)))
		}
	}
}

// Reports whether a parsed `("eff" mask evars)` record constrains anything at all (a capability bit or an
// effect variable); `!pure` and a missing annotation both constrain nothing.
func xaGtypEffNonemptyP(ef any) any {
	return (pairp(ef) && ((!(alEqual(nth(1, ef), 0))) || pairp(nth(2, ef))))
}

// Slot-`idx` raw field type of every ADT variant, instantiated under `tmap`; `nil` when any variant lacks
// that slot, because then the read says nothing at all about the value.
func xaGtypAdtSlotTypes(vars any, idx any, tmap any, st0 any, acc any) any {
	if (vars == nil) {
		return reverse(acc)
	} else if (pairp(alHead(vars)) == nil) {
		return nil
	} else if (xaListLen(alTail(alHead(vars))) < idx) {
		return nil
	} else {
		return xaGtypAdtSlotTypes(
			alTail(vars),
			idx,
			tmap,
			st0,
			alCons(xaGtypRawEval(nth((idx - 1), alTail(alHead(vars))), tmap, st0, nil), acc),
		)
	}
}

// Type of `(at adt idx)` when the variant is not statically known: the closed union of that slot across
// every variant, so a callback read out of an effect-parameterized ADT keeps its effect instead of
// decaying to gradual `any` and smuggling the capability past the checker. Slots that carry no effect at
// all stay `any`, exactly as before, because `match` already refines them far more precisely.
func xaGtypAdtSlotType(vars any, idx any, tmap any, st0 any) any {
	ts := xaGtypAdtSlotTypes(vars, idx, tmap, st0, nil)
	if ((ts == nil) || (xaGtypTypeHasEffP(ts) == nil)) {
		return nil
	} else {
		return xaGtypMkOr(ts)
	}
}

// Tests whether a dereferenced type can never hold a flat vector, tuple, struct or ADT value (the only values the
// runtime `vec-len` accepts), so the call is rejected statically; unknown and rigid types stay gradual.
func xaGtypNonvecKnownP(t0 any) any {
	if stringp(t0) {
		return (!(alEqual(t0, "vec") ||
			alEqual(t0, "__err__") ||
			alEqual(t0, "__het__") ||
			alTruthy(xaTypIsStructP(t0))))
	} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
		return true
	} else if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m"))) {
		return xaStrIn(nth(1, t0), "list", "pair", "map", "pvec", "future", "pid")
	} else if (pairp(t0) && alEqual(alHead(t0), "h")) {
		return (!(alEqual(nth(1, t0), "vec")))
	} else if alTruthy(xaGtypVnP(t0)) {
		return (!(alEqual(nth(1, t0), "vec")))
	} else {
		return nil
	}
}

// Tests whether a dereferenced type (or a nullable type's payload) is a scalar, function, future or pid, or a closed
// union with such a member, which the runtime `len` may reject; strings, slices, lists, maps, vectors and packed
// vectors stay legal.
func xaGtypNolenKnownP(t0 any) any {
	if (pairp(t0) && alEqual(alHead(t0), "?")) {
		return xaGtypNolenKnownP(nth(1, t0))
	} else if stringp(t0) {
		return xaStrIn(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future")
	} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
		return true
	} else if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m"))) {
		return xaStrIn(nth(1, t0), "future", "pid")
	} else if alTruthy(xaGtypOrP(t0)) {
		return xaGtypOrNonLenP(nth(1, t0))
	} else {
		return nil
	}
}

// Tests whether a dereferenced type is a scalar, function, future, pid or map, or a closed union with a member the
// runtime `at` never indexes (see `xa-gtyp-or-non-idx-p`); strings, slices, lists, pairs, vectors and packed
// vectors stay legal.
func xaGtypNoidxKnownP(t0 any) any {
	if stringp(t0) {
		return xaStrIn(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future", "map")
	} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
		return true
	} else if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m"))) {
		return xaStrIn(nth(1, t0), "map", "future", "pid")
	} else if alTruthy(xaGtypOrP(t0)) {
		return xaGtypOrNonIdxP(nth(1, t0))
	} else {
		return nil
	}
}

// Tests whether the module runs full generic checking (`--strict-types` or any parameterized annotation), where a
// builtin argument of a statically known wrong kind is rejected instead of left to the runtime check; untyped
// modules stay gradual even when inference derives a precise type.
func xaGtypGenCtxP(state any) any {
	return (!(xaSbHasP(" ?has_gen", alVecRef(state, 3)) == nil))
}

// Infers element/field types of `vec-ref`/`at`, handling `(tuple T1 ... TN)` constant-index bounds and slot types,
// rejecting nullable `(? T)` and `pvec` (and non-vec targets on `vec-ref`), plus structs/ADTs/containers.
func xaGtypEvalVecref(hn any, args_orig any, arg_vals any, env any, state any, dyn any) any {
	st0 := alVecRef(state, 3)
	arg0 := alHead(args_orig)
	idx := nth(1, args_orig)
	t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
	if alEqual(t0, "__err__") {
		return alCons("__err__", dyn)
	} else if alTruthy(xaGtypIsPvecTypeP(t0)) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" does not support pvec (use pvec-ref), got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))))
	} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected non-nullable container, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))))
	} else if alTruthy(xaGtypVnP(t0)) {
		if (alEqual(hn, "vec-ref") && (alEqual(nth(1, t0), "vec") == nil)) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-ref expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			_b := xaGtypChkVecnIdx(
				hn,
				func() any { if alTruthy(xaGtypVnInferredP(t0)) { return nil }; return idx }(),
				nth(3, t0),
				state,
			)
			return alCons(xaGtypResolveEval(nth(2, t0), alHead(dyn1), nil), dyn1)
		}
	} else if (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "tuple")) {
		dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
		ts := nth(2, t0)
		n := xaListLen(ts)
		if (numberp(idx) && (!f64p(idx))) {
			ridx := func() any { if (idx < 0) { return (n + idx) }; return idx }()
			if ((ridx < 0) || (ridx >= n)) {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": tuple index ", alCat(alStr(idx), alCat(" out of bounds for ", alCat(alStr(n), "-tuple")))))))
			} else {
				return alCons(xaGtypResolveEval(nth(ridx, ts), alHead(dyn1), nil), dyn1)
			}
		} else {
			jr := xaGtypJoinList(ts, dyn1)
			if (alEqual(alHead(jr), "__het__") && alTruthy(xaGtypTypeHasEffP(ts))) {
				return alCons(xaGtypMkOr(xaGtypResolveList(ts, alHead(alTail(jr)), nil)), alTail(jr))
			} else {
				return alCons(func() any { if alEqual(alHead(jr), "__het__") { return nil }; return alHead(jr) }(), alTail(jr))
			}
		}
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		alEqual(xaListLen(nth(2, t0)), 1) &&
		alEqual(nth(1, t0), "vec")) {
		dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
		return alCons(xaGtypResolveEval(alHead(nth(2, t0)), alHead(dyn1), nil), dyn1)
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		alEqual(xaListLen(nth(2, t0)), 1) &&
		alEqual(nth(1, t0), "list")) {
		if alEqual(hn, "at") {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons(xaGtypResolveEval(alHead(nth(2, t0)), alHead(dyn1), nil), dyn1)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-ref expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		}
	} else if (pairp(t0) && alEqual(alHead(t0), "h")) {
		if (alEqual(nth(1, t0), "vec") || (alEqual(hn, "at") && alEqual(nth(1, t0), "list"))) {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons(nil, dyn1)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))))
		}
	} else if (alEqual(hn, "at") && alEqual(t0, "nil")) {
		dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
		return alCons("nil", dyn1)
	} else if (alEqual(t0, "vec") || alTruthy(xaGtypVecTpP(t0))) {
		dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
		return alCons(nil, dyn1)
	} else if (pairp(t0) && alEqual(alHead(t0), "tp")) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(func() any { if alEqual(hn, "at") { return " expected indexable, got " }; return " expected vec, got " }(), xaGtypFmtEval(t0, alHead(dyn), nil)))))))
	} else if (alEqual(hn, "at") &&
		((pairp(t0) && alEqual(alHead(t0), "fn")) ||
			alTruthy(xaGtypNoLenP(t0)) ||
			(alTruthy(xaGtypOrP(t0)) && alTruthy(xaGtypOrNonLenP(nth(1, t0)))) ||
			(alTruthy(xaGtypNoidxKnownP(t0)) && alTruthy(xaGtypGenCtxP(state))))) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to at expected str, list, vec, typed vec, or slice, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
	} else if (alEqual(hn, "vec-ref") &&
		((pairp(t0) && alEqual(alHead(t0), "fn")) ||
			(pairp(t0) &&
				(alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) &&
				alTruthy(xaStrIn(nth(1, t0), "map", "pair", "future", "pid"))) ||
			(alTruthy(xaGtypOrP(t0)) && alTruthy(xaGtypOrNonVecP(nth(1, t0)))) ||
			(stringp(t0) && (!alTruthy(xaTypIsStructP(t0)))))) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-ref expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
	} else if (numberp(idx) && (idx >= 1)) {
		dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
		vhit := func() any { if (symbolp(arg0) && (!(alTail(env) == nil))) { return xaAvlGet(alStr(arg0), alTail(env)) }; return nil }()
		if ((!(vhit == nil)) && (idx <= xaListLen(alTail(vhit)))) {
			return alCons(nth((idx - 1), alTail(vhit)), dyn1)
		} else if (pairp(t0) && alEqual(alHead(t0), "g")) {
			tm := xaSbGetVal(alCat(" ?typmeta:", nth(1, t0)), st0)
			if (tm == nil) {
				return alCons(nil, dyn1)
			} else if (nth(3, tm) == nil) {
				rawfields := nth(2, tm)
				if (idx <= xaListLen(rawfields)) {
					tmap := xaGtypBindTmap(nth(1, tm), nth(2, t0), nil)
					return alCons(xaGtypRawEval(nth((idx - 1), rawfields), tmap, st0, nil), dyn1)
				} else {
					return alCons(nil, dyn1)
				}
			} else {
				tmap := xaGtypBindTmap(nth(1, tm), nth(2, t0), nil)
				return alCons(xaGtypAdtSlotType(nth(2, tm), idx, tmap, st0), dyn1)
			}
		} else if (stringp(t0) && alTruthy(xaTypIsStructP(t0))) {
			tm := xaSbGetVal(alCat(" ?typmeta:", alSub(t0, 7, alLen(t0))), st0)
			if ((!(tm == nil)) && (nth(3, tm) == nil) && (idx <= xaListLen(nth(2, tm)))) {
				return alCons(xaGtypRawEval(nth((idx - 1), nth(2, tm)), nil, st0, nil), dyn1)
			} else {
				return alCons(xaGtypNormBase(xaTypStField(t0, idx, st0)), dyn1)
			}
		} else {
			return xaGtypEvalVecrefPrim(t0, dyn1)
		}
	} else {
		dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
		return xaGtypEvalVecrefPrim(t0, dyn1)
	}
}

// Preserves a nominal struct only for a literal, in-bounds data slot and a value compatible with its field.
// `vec any` carries no nominal type or field information, including for ADTs whose variant is unknown, and is also
// the result when the field's type has a bottom slot (a phantom type argument) the stored value may fill.
func xaGtypEvalVecsetStruct(hn any, tp any, name any, targs any, idx any, tidx any, tval any, state any, dyn any) any {
	st0 := alVecRef(state, 3)
	tm := xaSbGetVal(alCat(" ?typmeta:", name), st0)
	dyn1 := xaGtypChkArgPairs(hn, []any{tidx}, []any{"i64"}, state, dyn)
	wide := []any{"g", "vec", []any{nil}}
	if ((!(tm == nil)) &&
		(nth(3, tm) == nil) &&
		numberp(idx) &&
		alTruthy(xaFixnumFits(idx)) &&
		(idx >= 1) &&
		(idx <= xaListLen(nth(2, tm)))) {
		tmap := xaGtypBindTmap(nth(1, tm), targs, nil)
		expf := xaGtypRawEval(nth((idx - 1), nth(2, tm)), tmap, st0, nil)
		if ((!(xaGtypDeref(expf, alHead(dyn1)) == nil)) && (xaGtypDeref(tval, alHead(dyn1)) == nil)) {
			return alCons(wide, dyn1)
		} else {
			dyn2 := xaGtypChkArgPairs(hn, []any{tval}, []any{expf}, state, dyn1)
			return alCons(func() any { if alTruthy(xaGtypHasBotP(expf, alHead(dyn2))) { return wide }; return xaGtypResolveEval(tp, alHead(dyn2), nil) }(), dyn2)
		}
	} else {
		return alCons(wide, dyn1)
	}
}

// Explicit-stack strict-fit check for variable-index tuple updates: ensures `tval` does not rely on gradual `any` or
// unparameterized container wildcards (`vec`, `list`, `fn`, `(vec any)`, etc.) to satisfy a more specific slot type.
func xaGtypSlotStrictFitP(stk any, subst any) any {
	if (stk == nil) {
		return true
	} else {
		pr := alHead(stk)
		rem := alTail(stk)
		a := xaGtypDeref(alHead(pr), subst)
		b := xaGtypDeref(alTail(pr), subst)
		if ((b == nil) || alEqual(b, "__err__") || alEqual(a, "__err__")) {
			return xaGtypSlotStrictFitP(rem, subst)
		} else if (a == nil) {
			return nil
		} else if (pairp(a) && alEqual(alHead(a), "uv")) {
			return xaGtypSlotStrictFitP(rem, subst)
		} else if (pairp(b) && alEqual(alHead(b), "uv")) {
			return xaGtypSlotStrictFitP(rem, subst)
		} else if (pairp(a) && alEqual(alHead(a), "u")) {
			return xaGtypSlotStrictFitP(alCons(alCons(nth(1, a), b), alCons(alCons(nth(2, a), b), rem)), subst)
		} else if (pairp(b) && alEqual(alHead(b), "u")) {
			return xaGtypSlotStrictFitP(alCons(alCons(a, nth(1, b)), alCons(alCons(a, nth(2, b)), rem)), subst)
		} else if (pairp(b) && alEqual(alHead(b), "?")) {
			if alEqual(a, "nil") {
				return xaGtypSlotStrictFitP(rem, subst)
			} else if (pairp(a) && alEqual(alHead(a), "?")) {
				return xaGtypSlotStrictFitP(alCons(alCons(nth(1, a), nth(1, b)), rem), subst)
			} else {
				return xaGtypSlotStrictFitP(alCons(alCons(a, nth(1, b)), rem), subst)
			}
		} else if (pairp(a) && alEqual(alHead(a), "?")) {
			return nil
		} else if (stringp(a) &&
			pairp(b) &&
			(alEqual(alHead(b), "g") || alEqual(alHead(b), "m") || alEqual(alHead(b), "fn"))) {
			if (alEqual(a, "nil") && alEqual(alHead(b), "g") && alEqual(nth(1, b), "list")) {
				return xaGtypSlotStrictFitP(rem, subst)
			} else if (alTruthy(xaTypIsStructP(a)) &&
				alEqual(alHead(b), "g") &&
				alEqual(nth(1, b), "vec") &&
				alEqual(xaListLen(nth(2, b)), 1) &&
				(xaGtypDeref(alHead(nth(2, b)), subst) == nil)) {
				return xaGtypSlotStrictFitP(rem, subst)
			} else {
				return nil
			}
		} else if (pairp(a) && alEqual(alHead(a), "h") && pairp(b) && alEqual(alHead(b), "g")) {
			if (alEqual(nth(1, a), "vec") && alEqual(nth(1, b), "tuple")) {
				lits := xaNthSafe(2, a)
				es := nth(2, b)
				if (pairp(lits) && alEqual(xaListLen(lits), xaListLen(es))) {
					return xaGtypSlotStrictFitP(xaGtypPushPairs(lits, es, rem), subst)
				} else {
					return nil
				}
			} else if (alEqual(nth(1, a), nth(1, b)) &&
				alEqual(xaListLen(nth(2, b)), 1) &&
				(xaGtypDeref(alHead(nth(2, b)), subst) == nil)) {
				return xaGtypSlotStrictFitP(rem, subst)
			} else {
				return nil
			}
		} else if (pairp(a) && alEqual(alHead(a), "fn") && pairp(b) && alEqual(alHead(b), "fn")) {
			if alEqual(xaListLen(nth(1, a)), xaListLen(nth(1, b))) {
				return xaGtypSlotStrictFitP(
					alCons(alCons(nth(2, a), nth(2, b)), xaGtypPushPairs(nth(1, b), nth(1, a), rem)),
					subst,
				)
			} else {
				return nil
			}
		} else if (pairp(a) &&
			pairp(b) &&
			(alEqual(alHead(a), "g") || alEqual(alHead(a), "m")) &&
			(alEqual(alHead(b), "g") || alEqual(alHead(b), "m"))) {
			if (alEqual(nth(1, a), nth(1, b)) && alEqual(xaListLen(nth(2, a)), xaListLen(nth(2, b)))) {
				return xaGtypSlotStrictFitP(
					xaGtypPushGArgs(nth(1, a), xaGtypInvMode(nth(1, a)), nth(2, a), nth(2, b), subst, 0, rem),
					subst,
				)
			} else if (alEqual(nth(1, a), "vec") && alEqual(nth(1, b), "tuple")) {
				lits := xaNthSafe(3, a)
				es := nth(2, b)
				if (pairp(lits) && alEqual(xaListLen(lits), xaListLen(es))) {
					return xaGtypSlotStrictFitP(xaGtypPushPairs(lits, es, rem), subst)
				} else {
					return nil
				}
			} else if (alEqual(nth(1, a), "tuple") && alEqual(nth(1, b), "vec") && alEqual(xaListLen(nth(2, b)), 1)) {
				return xaGtypSlotStrictFitP(xaGtypPushAllToOne(nth(2, a), alHead(nth(2, b)), rem), subst)
			} else if (alEqual(nth(1, a), "pair") &&
				alEqual(xaListLen(nth(2, a)), 2) &&
				alEqual(nth(1, b), "list") &&
				alEqual(xaListLen(nth(2, b)), 1)) {
				return xaGtypSlotStrictFitP(
					alCons(alCons(nth(0, nth(2, a)), nth(0, nth(2, b))), alCons(alCons(nth(1, nth(2, a)), b), rem)),
					subst,
				)
			} else {
				return nil
			}
		} else {
			return xaGtypSlotStrictFitP(rem, subst)
		}
	}
}

// Non-constant-index `vec-set`/`put` on a tuple: `(t . dyn')` when the value strictly fits every slot type without
// gradual wildcard downcasting (so no slot can be silently retyped), else `(nil . dyn)` to widen to `(vec any)`.
func xaGtypFitsAllSlots(ts any, tval any, dyn any) any {
	if (ts == nil) {
		return alCons(true, dyn)
	} else if (xaGtypSlotStrictFitP([]any{alCons(tval, alHead(ts))}, alHead(dyn)) == nil) {
		return alCons(nil, dyn)
	} else {
		ur := xaGtypCompatOne(tval, xaGtypBotExp(tval, alHead(ts), alHead(dyn)), dyn)
		if alTruthy(alHead(ur)) {
			return xaGtypFitsAllSlots(alTail(ts), tval, alTail(ur))
		} else {
			return alCons(nil, dyn)
		}
	}
}

// Types `vec-set`/`put` updates by collection kind, checking parameterized element types and struct fields; an updated
// element, slot, key or value type keeps its bottom slots filled from the stored value (`xa-gtyp-bot-keep`).
func xaGtypEvalVecset(hn any, args_orig any, arg_vals any, state any, dyn any) any {
	t0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
	idx := nth(1, args_orig)
	t1 := nth(1, arg_vals)
	tval := nth(2, arg_vals)
	if alEqual(t0, "__err__") {
		return alCons("__err__", dyn)
	} else if alTruthy(xaGtypIsPvecTypeP(t0)) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" does not support pvec (use pvec-set), got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))))
	} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected non-nullable container, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))))
	} else if alTruthy(xaGtypVnP(t0)) {
		dyn1 := xaGtypChkArgPairs(hn, []any{t1}, []any{"i64"}, state, dyn)
		_b := xaGtypChkVecnIdx(
			hn,
			func() any { if alTruthy(xaGtypVnInferredP(t0)) { return nil }; return idx }(),
			nth(3, t0),
			state,
		)
		dyn2 := xaGtypChkArgPairs(
			hn,
			[]any{tval},
			[]any{xaGtypBotExp(tval, nth(2, t0), alHead(dyn1))},
			state,
			dyn1,
		)
		if (alEqual(hn, "vec-set") && (alEqual(nth(1, t0), "vec") == nil)) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-set expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else {
			return alCons(xaGtypResolveEval(
				xaGtypMkVnK(
					nth(1, t0),
					xaGtypBotKeep(tval, nth(2, t0), alHead(dyn2)),
					nth(3, t0),
					xaNthSafe(4, t0),
				),
				alHead(dyn2),
				nil,
			), dyn2)
		}
	} else if (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "tuple")) {
		dyn1 := xaGtypChkArgPairs(hn, []any{t1}, []any{"i64"}, state, dyn)
		ts := nth(2, t0)
		n := xaListLen(ts)
		if (numberp(idx) && (!f64p(idx))) {
			ridx := func() any { if (idx < 0) { return (n + idx) }; return idx }()
			if ((ridx < 0) || (ridx >= n)) {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": tuple index ", alCat(alStr(idx), alCat(" out of bounds for ", alCat(alStr(n), "-tuple")))))))
			} else {
				dyn2 := xaGtypChkArgPairs(
					hn,
					[]any{tval},
					[]any{xaGtypBotExp(tval, nth(ridx, ts), alHead(dyn1))},
					state,
					dyn1,
				)
				return alCons(xaGtypResolveEval(
					[]any{"g", "tuple", xaGtypBotKeepSlots(ts, tval, ridx, 0, alHead(dyn2), nil)},
					alHead(dyn2),
					nil,
				), dyn2)
			}
		} else {
			fr := xaGtypFitsAllSlots(ts, tval, dyn1)
			if alTruthy(alHead(fr)) {
				return alCons(xaGtypResolveEval(
					[]any{"g", "tuple", xaGtypBotKeepSlots(ts, tval, nil, 0, alHead(alTail(fr)), nil)},
					alHead(alTail(fr)),
					nil,
				), alTail(fr))
			} else {
				return alCons([]any{"g", "vec", []any{nil}}, dyn1)
			}
		}
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		alEqual(xaListLen(nth(2, t0)), 1) &&
		alEqual(nth(1, t0), "vec")) {
		dyn2 := xaGtypChkArgPairs(
			hn,
			[]any{t1, tval},
			[]any{"i64", xaGtypBotExp(tval, alHead(nth(2, t0)), alHead(dyn))},
			state,
			dyn,
		)
		return alCons([]any{"g", "vec", []any{xaGtypBotKeep(tval, alHead(nth(2, t0)), alHead(dyn2))}}, dyn2)
	} else if (alEqual(t0, "vec") ||
		alTruthy(xaGtypVecTpP(t0)) ||
		(pairp(t0) && alEqual(alHead(t0), "h") && alEqual(nth(1, t0), "vec"))) {
		dyn2 := xaGtypChkArgPairs(hn, []any{t1}, []any{"i64"}, state, dyn)
		return alCons(func() any { if alTruthy(xaGtypVecTpP(t0)) { return []any{"g", "vec", []any{nil}} }; return "vec" }(), dyn2)
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "m") &&
		alEqual(nth(1, t0), "map") &&
		alEqual(xaListLen(nth(2, t0)), 2)) {
		if alEqual(hn, "put") {
			return xaGtypPutInferredMap(nth(2, t0), t1, tval, dyn)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-set expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		}
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		alEqual(nth(1, t0), "map") &&
		alEqual(xaListLen(nth(2, t0)), 2)) {
		if alEqual(hn, "put") {
			dyn2 := xaGtypChkArgPairs(
				hn,
				[]any{t1, tval},
				[]any{
					xaGtypBotExp(t1, nth(0, nth(2, t0)), alHead(dyn)),
					xaGtypBotExp(tval, nth(1, nth(2, t0)), alHead(dyn)),
				},
				state,
				dyn,
			)
			return alCons([]any{
				"g",
				"map",
				[]any{
					xaGtypBotKeep(t1, nth(0, nth(2, t0)), alHead(dyn2)),
					xaGtypBotKeep(tval, nth(1, nth(2, t0)), alHead(dyn2)),
				},
			}, dyn2)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-set expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		}
	} else if alEqual(t0, "map") {
		if alEqual(hn, "put") {
			return alCons("map", dyn)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), ": argument to vec-set expected vec, got map")))
		}
	} else if (alEqual(t0, "list") ||
		alEqual(t0, "pair") ||
		(pairp(t0) && alEqual(alHead(t0), "tp")) ||
		(pairp(t0) && alEqual(alHead(t0), "fn")) ||
		(pairp(t0) && alEqual(alHead(t0), "h") && alEqual(nth(1, t0), "list")) ||
		(pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			alTruthy(xaStrIn(nth(1, t0), "list", "pair", "future", "pid"))) ||
		(alTruthy(xaGtypOrP(t0)) && alTruthy(xaGtypOrNonVecP(nth(1, t0)))) ||
		alTruthy(xaGtypScalarStrP(t0))) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(func() any { if alEqual(hn, "put") { return " expected vec/map/packed-vec, got " }; return " expected vec, got " }(), xaGtypFmtEval(t0, alHead(dyn), nil)))))))
	} else if alTruthy(xaGtypPackedVecStrP(t0)) {
		if alEqual(hn, "put") {
			el := func() any { if (alEqual(t0, "f64-vec") || alEqual(t0, "f32-vec")) { return "f64" }; return "i64" }()
			dyn2 := xaGtypChkArgPairs(hn, []any{t1, tval}, []any{"i64", el}, state, dyn)
			return alCons(t0, dyn2)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-set expected vec, got ", t0))))
		}
	} else if (pairp(t0) && alEqual(alHead(t0), "g")) {
		return xaGtypEvalVecsetStruct(hn, t0, nth(1, t0), nth(2, t0), idx, t1, tval, state, dyn)
	} else if alTruthy(xaTypIsStructP(t0)) {
		return xaGtypEvalVecsetStruct(hn, t0, alSub(t0, 7, alLen(t0)), nil, idx, t1, tval, state, dyn)
	} else {
		return alCons(func() any { if alEqual(hn, "vec-set") { return "vec" }; return t0 }(), dyn)
	}
}

// Maps a non-pair, non-vector quoted atom to its static type tag (`nil` for non-fixnum bignums or unknown atoms).
func xaGtypQuoteAtomType(x any) any {
	if (x == nil) {
		return "nil"
	} else if alEq(x, true) {
		return "bool"
	} else if f64p(x) {
		return "f64"
	} else if numberp(x) {
		return xaGtypIntLitType(x)
	} else if stringp(x) {
		return "str"
	} else if symbolp(x) {
		return "sym"
	} else {
		return nil
	}
}

// Single-pass zero-frame type inference for a quoted proper list of atoms; returns `'fallback` if any element is
// compound (`pairp`/`vecp`) or the list is improper.
func xaGtypQuoteFlatList(cur any, acc any, hasany any, hds any) any {
	if (cur == nil) {
		if alEqual(acc, "__het__") {
			if alEq(hds, alSym("bad")) {
				return []any{"h", "list"}
			} else {
				return []any{"h", "list", reverse(hds)}
			}
		} else if alTruthy(hasany) {
			return "list"
		} else {
			return []any{"g", "list", []any{acc}}
		}
	} else if (!pairp(cur)) {
		return alSym("fallback")
	} else {
		el := alHead(cur)
		if (pairp(el) || vecp(el)) {
			return alSym("fallback")
		} else {
			t1 := xaGtypQuoteAtomType(el)
			nhds := func() any {
				if alEq(hds, alSym("bad")) {
					return alSym("bad")
				} else if (t1 == nil) {
					return alSym("bad")
				} else if alTruthy(xaStrInListP(t1, hds)) {
					return hds
				} else {
					return alCons(t1, hds)
				}
			}()
			if alEq(acc, alSym("init")) {
				return xaGtypQuoteFlatList(alTail(cur), t1, (t1 == nil), nhds)
			} else if alEqual(acc, "__het__") {
				return xaGtypQuoteFlatList(alTail(cur), "__het__", hasany, nhds)
			} else if (t1 == nil) {
				return xaGtypQuoteFlatList(alTail(cur), acc, true, nhds)
			} else if (acc == nil) {
				return xaGtypQuoteFlatList(alTail(cur), t1, true, nhds)
			} else if alEqual(acc, t1) {
				return xaGtypQuoteFlatList(alTail(cur), acc, hasany, nhds)
			} else if alEqual(acc, "nil") {
				return xaGtypQuoteFlatList(alTail(cur), xaGtypMkOptK(t1, true), hasany, nhds)
			} else if alEqual(t1, "nil") {
				return xaGtypQuoteFlatList(alTail(cur), xaGtypMkOptK(acc, true), hasany, nhds)
			} else if (pairp(acc) && alEqual(alHead(acc), "?") && alEqual(nth(1, acc), t1)) {
				return xaGtypQuoteFlatList(alTail(cur), acc, hasany, nhds)
			} else {
				return xaGtypQuoteFlatList(alTail(cur), "__het__", hasany, nhds)
			}
		}
	}
}

// Incrementally tracks distinct closed element types for heterogeneous quoted lists up to `xa-gtyp-or-lim`.
func xaGtypQuoteAddHds(val any, subst any, hds any, hn any) any {
	if alEq(hds, alSym("bad")) {
		return alCons(alSym("bad"), hn)
	} else {
		d := func() any { if (subst == nil) { return val }; return xaGtypDeref(val, subst) }()
		if (d == nil) {
			return alCons(alSym("bad"), hn)
		} else if alTruthy(xaGtypOrMemberP(d, hds)) {
			return alCons(hds, hn)
		} else if (hn >= xaGtypOrLim()) {
			return alCons(alSym("bad"), hn)
		} else if ((!stringp(d)) && (xaGtypHetClosedP([]any{d}, subst, 0) == nil)) {
			return alCons(alSym("bad"), hn)
		} else {
			return alCons(alCons(d, hds), alWrap((hn + 1)))
		}
	}
}

// One incremental join step matching `xa-gtyp-join-list-loop` for a quoted proper list element; returns `(nacc nhasany ndyn)`.
func xaGtypQuoteJoin1(acc any, hasany any, val any, dyn any) any {
	subst := alHead(dyn)
	d2 := xaGtypStripVecTp(xaGtypDeref(val, subst))
	if alEq(acc, alSym("init")) {
		return []any{d2, (d2 == nil), dyn}
	} else if alEqual(acc, "__het__") {
		return []any{"__het__", hasany, dyn}
	} else if alEqual(d2, "__err__") {
		return []any{acc, hasany, dyn}
	} else if alEqual(acc, "__err__") {
		return []any{d2, hasany, dyn}
	} else if (d2 == nil) {
		return []any{acc, true, dyn}
	} else if (acc == nil) {
		return []any{d2, true, dyn}
	} else {
		d1 := xaGtypStripVecTp(xaGtypDeref(acc, subst))
		if (alEqual(d1, "nil") && alEqual(d2, "nil")) {
			return []any{"nil", hasany, dyn}
		} else if alEqual(d1, "nil") {
			return []any{xaGtypMkOptK(d2, true), hasany, dyn}
		} else if alEqual(d2, "nil") {
			return []any{xaGtypMkOptK(d1, true), hasany, dyn}
		} else if (((pairp(d1) && alEqual(alHead(d1), "uv")) || (pairp(d2) && alEqual(alHead(d2), "uv"))) &&
			(!(alEqual(d1, d2)))) {
			return []any{d1, true, dyn}
		} else if alEqual(d1, d2) {
			return []any{d1, hasany, dyn}
		} else {
			ur := xaGtypUnifyOne(d1, d2, dyn)
			if alTruthy(alHead(ur)) {
				dyn1 := alTail(ur)
				return []any{xaGtypResolveEval(d2, alHead(dyn1), nil), hasany, dyn1}
			} else {
				ur2 := xaGtypUnifyOne(d2, d1, dyn)
				if alTruthy(alHead(ur2)) {
					dyn1 := alTail(ur2)
					return []any{xaGtypResolveEval(d1, alHead(dyn1), nil), hasany, dyn1}
				} else if (alTruthy(xaGtypIsListLikeP(d1)) && alTruthy(xaGtypIsListLikeP(d2))) {
					return []any{"list", hasany, dyn}
				} else if (alTruthy(xaGtypIsVecLikeP(d1)) && alTruthy(xaGtypIsVecLikeP(d2))) {
					return []any{"vec", hasany, dyn}
				} else if (alTruthy(xaGtypTypedPidsP(d1)) && alTruthy(xaGtypTypedPidsP(d2))) {
					return []any{xaGtypMkOr([]any{d1, d2}), hasany, dyn}
				} else {
					return []any{"__het__", hasany, dyn}
				}
			}
		}
	}
}

// Explicit-stack type evaluator for quoted data literals (`'(...)`, `#(...)`, dotted pairs, atoms),
// inferring parameterized `(list T)`/`(vec T)`/`(pair A B)` or heterogeneous `("h" C)` types with exact vector slots.
func xaGtypQuoteEval(qv any, kstk any, dyn any) any {
	if (qv == nil) {
		return xaGtypQuoteCont("nil", kstk, dyn)
	} else if alEq(qv, true) {
		return xaGtypQuoteCont("bool", kstk, dyn)
	} else if f64p(qv) {
		return xaGtypQuoteCont("f64", kstk, dyn)
	} else if numberp(qv) {
		return xaGtypQuoteCont(xaGtypIntLitType(qv), kstk, dyn)
	} else if stringp(qv) {
		return xaGtypQuoteCont("str", kstk, dyn)
	} else if symbolp(qv) {
		return xaGtypQuoteCont("sym", kstk, dyn)
	} else if pairp(qv) {
		if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
			elems := alTail(qv)
			if (elems == nil) {
				gid := alTail(dyn)
				return xaGtypQuoteCont(
					[]any{"g", "vec", []any{[]any{"uv", gid}}, alSym("empty")},
					kstk,
					alCons(alHead(dyn), (gid + 1)),
				)
			} else {
				return xaGtypQuoteEval(alHead(elems), alCons([]any{0, "vec", nil, alTail(elems)}, kstk), dyn)
			}
		} else {
			flat := xaGtypQuoteFlatList(qv, alSym("init"), nil, nil)
			if (!(alEq(flat, alSym("fallback")))) {
				return xaGtypQuoteCont(flat, kstk, dyn)
			} else if alTruthy(xaProperListP(qv)) {
				return xaGtypQuoteEval(alHead(qv), alCons([]any{3, alSym("init"), nil, nil, 0, alTail(qv)}, kstk), dyn)
			} else {
				return xaGtypQuoteEval(alHead(qv), alCons([]any{1, alTail(qv)}, kstk), dyn)
			}
		}
	} else if vecp(qv) {
		return xaGtypQuoteCont("vec", kstk, dyn)
	} else {
		return xaGtypQuoteCont(nil, kstk, dyn)
	}
}

// Lazily tracks up to `xa-gtyp-or-lim` distinct element types of a quoted list without calling `xa-gtyp-het-closed-p`
// until a conflict actually produces `"__het__"`.
func xaGtypQuoteAddHdsRaw(val any, subst any, hds any, hn any) any {
	if alEq(hds, alSym("bad")) {
		return alCons(alSym("bad"), hn)
	} else {
		d := xaGtypDeref(val, subst)
		if (d == nil) {
			return alCons(alSym("bad"), hn)
		} else if alTruthy(xaGtypOrMemberP(d, hds)) {
			return alCons(hds, hn)
		} else if (hn >= xaGtypOrLim()) {
			return alCons(alSym("bad"), hn)
		} else {
			return alCons(alCons(d, hds), alWrap((hn + 1)))
		}
	}
}

// Validates every lazily collected distinct element type with `xa-gtyp-het-closed-p` once a quoted list turns `"__het__"`.
func xaGtypQuoteCloseHds(xs any, subst any) any {
	if (xs == nil) {
		return true
	} else if (xaGtypHetClosedP([]any{alHead(xs)}, subst, 0) == nil) {
		return nil
	} else {
		return xaGtypQuoteCloseHds(alTail(xs), subst)
	}
}

// Continuation step for `xa-gtyp-quote-eval` joining quoted list/vector elements and assembling pair types.
func xaGtypQuoteCont(val any, kstk any, dyn any) any {
	if (kstk == nil) {
		return alCons(val, dyn)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 3) {
			acc := nth(1, fr)
			hasany := nth(2, fr)
			hds := nth(3, fr)
			hn := nth(4, fr)
			todo := nth(5, fr)
			sval := func() any { if (alEq(acc, alSym("init")) || alEqual(acc, "__het__") || (val == nil)) { return nil }; return xaGtypStripVecTp(val) }()
			if ((!(sval == nil)) && alEqual(sval, acc)) {
				hr := func() any { if (alEq(hds, alSym("bad")) || alTruthy(xaGtypOrMemberP(val, hds))) { return alCons(hds, hn) }; return xaGtypQuoteAddHdsRaw(val, alHead(dyn), hds, hn) }()
				nhds := alHead(hr)
				nhn := alTail(hr)
				if (todo == nil) {
					return xaGtypQuoteCont(
						func() any {
							if alEqual(acc, "__err__") {
								return []any{"g", "list", []any{[]any{"uv", alTail(dyn)}}}
							} else if (alTruthy(hasany) || (acc == nil)) {
								return "list"
							} else {
								return []any{"g", "list", []any{acc}}
							}
						}(),
						rem,
						func() any { if alEqual(acc, "__err__") { return alCons(alHead(dyn), (alTail(dyn) + 1)) }; return dyn }(),
					)
				} else {
					return xaGtypQuoteEval(alHead(todo), alCons([]any{3, acc, hasany, nhds, nhn, alTail(todo)}, rem), dyn)
				}
			} else {
				wasHet := alEqual(acc, "__het__")
				jr := xaGtypQuoteJoin1(acc, hasany, val, dyn)
				nacc := nth(0, jr)
				nhasany := nth(1, jr)
				dyn1 := nth(2, jr)
				hr := func() any {
					if alEqual(nacc, "__het__") {
						h0 := func() any {
							if (alTruthy(wasHet) ||
								alEq(hds, alSym("bad")) ||
								alTruthy(xaGtypQuoteCloseHds(hds, alHead(dyn1)))) {
								return hds
							} else {
								return alSym("bad")
							}
						}()
						return xaGtypQuoteAddHds(val, alHead(dyn1), h0, hn)
					} else {
						return xaGtypQuoteAddHdsRaw(val, alHead(dyn1), hds, hn)
					}
				}()
				nhds := alHead(hr)
				nhn := alTail(hr)
				if (alEqual(nacc, "__het__") && alEq(nhds, alSym("bad"))) {
					return xaGtypQuoteCont([]any{"h", "list"}, rem, dyn1)
				} else if (todo == nil) {
					if alEqual(nacc, "__het__") {
						return xaGtypQuoteCont([]any{"h", "list", reverse(nhds)}, rem, dyn1)
					} else if alEqual(nacc, "__err__") {
						gid := alTail(dyn1)
						return xaGtypQuoteCont(
							[]any{"g", "list", []any{[]any{"uv", gid}}},
							rem,
							alCons(alHead(dyn1), (gid + 1)),
						)
					} else if (alTruthy(nhasany) || (nacc == nil)) {
						return xaGtypQuoteCont("list", rem, dyn1)
					} else {
						return xaGtypQuoteCont([]any{"g", "list", []any{nacc}}, rem, dyn1)
					}
				} else {
					return xaGtypQuoteEval(
						alHead(todo),
						alCons([]any{3, nacc, nhasany, nhds, nhn, alTail(todo)}, rem),
						dyn1,
					)
				}
			}
		} else if alEqual(kind, 0) {
			ctor := nth(1, fr)
			ndone := alCons(val, nth(2, fr))
			todo := nth(3, fr)
			if (todo == nil) {
				elems := reverse(ndone)
				jr := xaGtypJoinList(elems, dyn)
				jt := alHead(jr)
				dyn1 := alTail(jr)
				if alEqual(jt, "__het__") {
					return xaGtypQuoteCont(
						func() any { if alEqual(ctor, "vec") { return []any{"h", ctor, elems} }; return xaGtypMkHetList(elems, alHead(dyn1)) }(),
						rem,
						dyn1,
					)
				} else if alEqual(jt, "__err__") {
					gid := alTail(dyn1)
					return xaGtypQuoteCont(
						func() any { if alEqual(ctor, "vec") { return []any{"g", ctor, []any{[]any{"uv", gid}}, elems} }; return []any{"g", ctor, []any{[]any{"uv", gid}}} }(),
						rem,
						alCons(alHead(dyn1), (gid + 1)),
					)
				} else if (jt == nil) {
					return xaGtypQuoteCont(
						func() any { if alEqual(ctor, "vec") { return []any{"g", ctor, []any{nil}, elems} }; return ctor }(),
						rem,
						dyn1,
					)
				} else {
					return xaGtypQuoteCont(
						func() any { if alEqual(ctor, "vec") { return []any{"g", ctor, []any{jt}, elems} }; return []any{"g", ctor, []any{jt}} }(),
						rem,
						dyn1,
					)
				}
			} else {
				return xaGtypQuoteEval(alHead(todo), alCons([]any{0, ctor, ndone, alTail(todo)}, rem), dyn)
			}
		} else if alEqual(kind, 1) {
			return xaGtypQuoteEval(nth(1, fr), alCons([]any{2, val}, rem), dyn)
		} else {
			return xaGtypQuoteCont([]any{"g", "pair", []any{nth(1, fr), val}}, rem, dyn)
		}
	}
}

// Predicate returning `t` when every element in a raw parameter type list is `nil` (unannotated).
func xaGtypAllNilP(xs any) any {
	if (xs == nil) {
		return true
	} else if (!(alHead(xs) == nil)) {
		return nil
	} else {
		return xaGtypAllNilP(alTail(xs))
	}
}

// Tests whether a recorded `" ?gfn:"` raw signature has no declared parameter or return type annotations.
func xaGtypRawsigUntypedP(ghit any) any {
	return alOr(
		(ghit == nil),
		func() any {
			return alAnd((alTail(ghit) == nil), func() any { return xaGtypAllNilP(alHead(ghit)) })
		},
	)
}

// Erases a freshly allocated unification variable `("uv" gid)` to `nil` (`any`) when it remained unconstrained.
func xaGtypOwnUvOrNil(rt any, gid any) any {
	if (pairp(rt) && alEqual(alHead(rt), "uv") && alEqual(nth(1, rt), gid)) {
		return nil
	} else {
		return rt
	}
}

// Unifies each `append` argument against `("g" "list" (elem-uv))`, returning `(nil . dyn)` on element mismatch
// or heterogeneous list input.
func xaGtypEvalAppendLoop(xs any, elemUv any, dyn any) any {
	if (xs == nil) {
		return alCons(true, dyn)
	} else {
		a0 := alHead(xs)
		d0 := xaGtypDeref(a0, alHead(dyn))
		if (pairp(d0) && alEqual(alHead(d0), "h")) {
			return alCons(nil, dyn)
		} else {
			ur := xaGtypUnifyOne(a0, []any{"g", "list", []any{elemUv}}, dyn)
			if alTruthy(alHead(ur)) {
				return xaGtypEvalAppendLoop(alTail(xs), elemUv, alTail(ur))
			} else {
				return alCons(nil, dyn)
			}
		}
	}
}

// Infers the result type of `(append ...)`, returning `("g" "list" (T))` when homogeneous, `"list"` if
// unconstrained, or `("h" "list")` when operand element types conflict.
func xaGtypEvalAppend(arg_vals any, dyn any) any {
	if (arg_vals == nil) {
		return alCons(nil, dyn)
	} else {
		gid := alTail(dyn)
		uv := []any{"uv", gid}
		dyn1 := alCons(alHead(dyn), (gid + 1))
		res := xaGtypEvalAppendLoop(arg_vals, uv, dyn1)
		if (alHead(res) == nil) {
			return alCons([]any{"h", "list"}, dyn)
		} else {
			dyn2 := alTail(res)
			rt := xaGtypResolveEval(uv, alHead(dyn2), nil)
			if ((rt == nil) || (xaGtypOwnUvOrNil(rt, gid) == nil)) {
				return alCons("list", dyn2)
			} else {
				return alCons([]any{"g", "list", []any{rt}}, dyn2)
			}
		}
	}
}

func xaGtypNonPairLoop(stk any) any {
	if (stk == nil) {
		return true
	} else {
		t0 := alHead(stk)
		rem := alTail(stk)
		if ((t0 == nil) ||
			alEqual(t0, "__err__") ||
			alEqual(t0, "nil") ||
			alEqual(t0, "pair") ||
			alEqual(t0, "list")) {
			return nil
		} else if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			return nil
		} else if (pairp(t0) && alEqual(alHead(t0), "?") && pairp(alTail(t0))) {
			return xaGtypNonPairLoop(alCons(nth(1, t0), rem))
		} else if (pairp(t0) && alEqual(alHead(t0), "h")) {
			if (alEqual(nth(1, t0), "list") || alEqual(nth(1, t0), "pair")) {
				return nil
			} else {
				return xaGtypNonPairLoop(rem)
			}
		} else if (pairp(t0) && alEqual(alHead(t0), "g")) {
			if (alEqual(nth(1, t0), "list") || alEqual(nth(1, t0), "pair")) {
				return nil
			} else {
				return xaGtypNonPairLoop(rem)
			}
		} else if (pairp(t0) && alEqual(alHead(t0), "u")) {
			return xaGtypNonPairLoop(alCons(nth(1, t0), alCons(nth(2, t0), rem)))
		} else if alTruthy(xaGtypOrP(t0)) {
			if alTruthy(xaGtypNonPairAnyP(nth(1, t0))) {
				return true
			} else {
				return xaGtypNonPairLoop(rem)
			}
		} else {
			return xaGtypNonPairLoop(rem)
		}
	}
}

// Tests whether any member of a closed union is statically known not to be a pair or list, so an
// un-narrowed union never reaches `car` / `cdr`.
func xaGtypNonPairAnyP(ms any) any {
	if (ms == nil) {
		return nil
	} else if alTruthy(xaGtypNonPairP(alHead(ms))) {
		return true
	} else {
		return xaGtypNonPairAnyP(alTail(ms))
	}
}

// Tests whether a dereferenced generic type term is statically known not to be a pair or list.
func xaGtypNonPairP(t0 any) any {
	return xaGtypNonPairLoop([]any{t0})
}

// Unwraps outer `("?" ...)` nullable wrappers through `subst`, returning `(inner . was-opt-p)`.
func xaGtypUnwrapOptLoop(t0 any, subst any, optp any) any {
	d := xaGtypDeref(t0, subst)
	if (pairp(d) && alEqual(alHead(d), "?") && pairp(alTail(d))) {
		return xaGtypUnwrapOptLoop(nth(1, d), subst, true)
	} else {
		return alCons(d, optp)
	}
}

// Wraps a `car`/`cdr`/`cadr`/`cddr` element type with `nil` when its pair/list receiver was nullable (`optp`).
func xaGtypOptRes(res any, optp any, subst any) any {
	if alTruthy(optp) {
		return xaGtypJoinNilWith(xaGtypDeref(res, subst), true)
	} else {
		return res
	}
}

// Tail-recursive explicit-stack helper testing whether any branch of a union/type term is statically non-numeric.
func xaGtypNonNumLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := alHead(stk)
		rem := alTail(stk)
		if ((t0 == nil) ||
			alEqual(t0, "__err__") ||
			alEqual(t0, "i64") ||
			alEqual(t0, "f64") ||
			alEqual(t0, "int") ||
			alEqual(t0, "num")) {
			return xaGtypNonNumLoop(rem)
		} else if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			return xaGtypNonNumLoop(rem)
		} else if (pairp(t0) && alEqual(alHead(t0), "u")) {
			return xaGtypNonNumLoop(alCons(nth(1, t0), alCons(nth(2, t0), rem)))
		} else if alTruthy(xaGtypOrP(t0)) {
			if alTruthy(xaGtypNonNumAllP(nth(1, t0))) {
				return true
			} else {
				return xaGtypNonNumLoop(rem)
			}
		} else {
			return true
		}
	}
}

// Tests whether any member of a closed union is statically known to be non-numeric, so an un-narrowed
// union never reaches an arithmetic builtin.
func xaGtypNonNumAllP(ms any) any {
	if (ms == nil) {
		return nil
	} else if alTruthy(xaGtypNonNumP(alHead(ms))) {
		return true
	} else {
		return xaGtypNonNumAllP(alTail(ms))
	}
}

// Tests whether a dereferenced generic type term is statically known to be non-numeric.
func xaGtypNonNumP(t0 any) any {
	return xaGtypNonNumLoop([]any{t0})
}

// Rejects any known non-numeric argument (including rigid `"tp"` vars) to `+`/`-`/`*`/`/`/`<`/`<=`/`>`/`>=`.
func xaGtypChkNumArgs(hn any, args any, state any, dyn any) any {
	if (args == nil) {
		return dyn
	} else {
		t0 := xaGtypDeref(alHead(args), alHead(dyn))
		if alTruthy(xaGtypNonNumP(t0)) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected numeric, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))))
		} else {
			return xaGtypChkNumArgs(hn, alTail(args), state, dyn)
		}
	}
}

// Least upper bound of two numeric scalar result types; `i64` and `f64` keep their legacy `f64` join (f64
// wins on `+`/`-`/`*`/`/`), while any `int`/`num` operand mixed with `f64` widens to the exact-or-float `num`.
func xaGtypNumResJoin(a any, b any) any {
	if alEqual(a, b) {
		return a
	} else if alTruthy(xaGtypNumWidenOkP(a, b)) {
		return b
	} else if alTruthy(xaGtypNumWidenOkP(b, a)) {
		return a
	} else if ((alEqual(a, "i64") && alEqual(b, "f64")) || (alEqual(a, "f64") && alEqual(b, "i64"))) {
		return "f64"
	} else {
		return "num"
	}
}

// Infers the numeric result type by folding `xa-gtyp-num-res-join` over the argument types, starting from the
// carried accumulator (`"i64"` for an empty argument list); any non-numeric argument makes the result gradual.
func xaGtypNumResType(args any, subst any, acc any) any {
	if (args == nil) {
		return acc
	} else {
		t0 := xaGtypDeref(alHead(args), subst)
		if alTruthy(xaGtypNumBaseP(t0)) {
			return xaGtypNumResType(alTail(args), subst, xaGtypNumResJoin(acc, t0))
		} else {
			return nil
		}
	}
}

// Identifies stdlib helpers with built-in polymorphic signatures, avoiding unrelated name comparisons.
func xaGtypStdPolyP(hn any) any {
	if (alLen(hn) < 5) {
		return nil
	} else {
		__xar_case_k := alAt(hn, 0)
		switch __xar_case_k {
		case 112:
			return xaStrIn(
				hn,
				"pvec-empty",
				"pvecp",
				"pvec-len",
				"pvec-ref",
				"pvec-set",
				"pvec-push",
				"pvec-get-or",
			)
		case 109:
			return alEqual(hn, "map-get-or")
		case 103:
			return alEqual(hn, "get-or")
		case 118:
			return alEqual(hn, "vec-get-or")
		case 108:
			return alEqual(hn, "list-head-or")
		case 116:
			return alEqual(hn, "try-parse-lisp")
		default:
			return nil
		}
	}
}

// Helper for `*-get-or` / `list-head-or`: checks whether container `t0` had a concrete element type (or was an
// empty literal `nil` / fresh-uv container) vs a gradual `any`/bare/container-of-`any` whose return stays `any`.
func xaGtypGetorElemAnyP(t0 any, uv any, subst0 any, subst1 any) any {
	d1 := xaGtypDeref(uv, subst1)
	return (pairp(d1) &&
		alEqual(alHead(d1), "uv") &&
		alEqual(nth(1, d1), nth(1, uv)) &&
		(!(alEqual(t0, "nil"))) &&
		(!(pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			pairp(nth(2, t0)) &&
			alTruthy(func() any {
				e0 := xaGtypDeref(alHead(nth(2, t0)), subst0)
				return (pairp(e0) && alEqual(alHead(e0), "uv"))
			}()))))
}

// Checks the fallback argument of `*-get-or` / `list-head-or` against container element type `ev`:
// a `nil` fallback yields nullable `(? ev)` (via `xa-gtyp-join-nil-with`), while any other fallback
// must unify with `ev` (preserving type-mismatch diagnostics), and the result keeps `ev` with its bottom slots
// filled from the fallback (`xa-gtyp-bot-keep`), which the call returns when the element is missing.
func xaGtypChkGetorDef(hn any, tdef any, ev any, ownGid any, state any, dyn any) any {
	ddef := xaGtypDeref(tdef, alHead(dyn))
	dev := func() any { if (ev == nil) { return nil }; return xaGtypDeref(ev, alHead(dyn)) }()
	if (alEqual(ddef, "nil") && (!(dev == nil)) && (!(pairp(dev) && alEqual(alHead(dev), "uv")))) {
		return alCons(xaGtypJoinNilWith(xaGtypResolveEval(dev, alHead(dyn), nil), true), dyn)
	} else {
		dyn2 := xaGtypChkArgPairs(hn, []any{tdef}, []any{xaGtypBotExp(tdef, ev, alHead(dyn))}, state, dyn)
		rt := func() any { if (ev == nil) { return nil }; return xaGtypBotKeep(tdef, ev, alHead(dyn2)) }()
		return alCons(func() any { if (ownGid == nil) { return rt }; return xaGtypOwnUvOrNil(rt, ownGid) }(), dyn2)
	}
}

// Types an in-bounds constant-index tuple `vec-get-or` as the exact slot type `tk`: the exact-length tuple guard means
// the default is never returned, but a non-`nil` default must still be compatible with `tk` (else a type error).
func xaGtypTupleGetorSlot(hn any, tdef any, tk any, state any, dyn any) any {
	if alEqual(xaGtypDeref(tdef, alHead(dyn)), "nil") {
		return alCons(xaGtypResolveEval(tk, alHead(dyn), nil), dyn)
	} else {
		dyn2 := xaGtypChkArgPairs(hn, []any{tdef}, []any{tk}, state, dyn)
		return alCons(xaGtypResolveEval(tk, alHead(dyn2), nil), dyn2)
	}
}

// Polymorphic type inference and checking for embedded stdlib container helpers (`pvec-*`, `*-get-or`,
// `list-head-or`, `try-parse-lisp`) when not shadowed by user code.
func xaGtypEvalStdPoly(hn any, argc any, args_orig any, arg_vals any, state any, dyn any) any {
	if (alEqual(hn, "pvec-empty") && alEqual(argc, 0)) {
		gid := alTail(dyn)
		return alCons([]any{"g", "pvec", []any{[]any{"uv", gid}}}, alCons(alHead(dyn), (gid + 1)))
	} else if (alEqual(hn, "pvecp") && alEqual(argc, 1)) {
		return alCons("bool", dyn)
	} else if (alEqual(hn, "pvec-len") && alEqual(argc, 1)) {
		gid := alTail(dyn)
		uv := []any{"uv", gid}
		__th_1 := alCons(alHead(dyn), (gid + 1))
		__th_2 := xaGtypChkArgPairs(hn, arg_vals, []any{[]any{"g", "pvec", []any{uv}}}, state, __th_1)
		return alCons("i64", __th_2)
	} else if (alEqual(hn, "pvec-push") && alEqual(argc, 2)) {
		gid := alTail(dyn)
		uv := []any{"uv", gid}
		pexp := []any{"g", "pvec", []any{uv}}
		dyn1 := alCons(alHead(dyn), (gid + 1))
		dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{pexp, uv}, state, dyn1)
		return alCons(xaGtypResolveEval(pexp, alHead(dyn2), nil), dyn2)
	} else if (alEqual(hn, "pvec-ref") && alEqual(argc, 2)) {
		gid := alTail(dyn)
		uv := []any{"uv", gid}
		pexp := []any{"g", "pvec", []any{uv}}
		dyn1 := alCons(alHead(dyn), (gid + 1))
		dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{pexp, "i64"}, state, dyn1)
		rt := xaGtypResolveEval(uv, alHead(dyn2), nil)
		return alCons(xaGtypOwnUvOrNil(rt, gid), dyn2)
	} else if (alEqual(hn, "pvec-set") && alEqual(argc, 3)) {
		gid := alTail(dyn)
		uv := []any{"uv", gid}
		pexp := []any{"g", "pvec", []any{uv}}
		dyn1 := alCons(alHead(dyn), (gid + 1))
		dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{pexp, "i64", uv}, state, dyn1)
		return alCons(xaGtypResolveEval(pexp, alHead(dyn2), nil), dyn2)
	} else if ((alEqual(hn, "map-get-or") || alEqual(hn, "get-or")) && alEqual(argc, 3)) {
		tm := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if (pairp(tm) &&
			(alEqual(alHead(tm), "m") || alEqual(alHead(tm), "g")) &&
			alEqual(nth(1, tm), "map") &&
			alEqual(xaListLen(nth(2, tm)), 2)) {
			mk0 := xaGtypDeref(nth(0, nth(2, tm)), alHead(dyn))
			mv0 := xaGtypDeref(nth(1, nth(2, tm)), alHead(dyn))
			ek := func() any { if alEqual(mk0, "__het__") { return nil }; return mk0 }()
			ev := func() any { if alEqual(mv0, "__het__") { return nil }; return mv0 }()
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{ek}, state, dyn)
			return xaGtypChkGetorDef(hn, nth(2, arg_vals), ev, nil, state, dyn1)
		} else {
			gid := alTail(dyn)
			uk := []any{"uv", gid}
			uv := []any{"uv", (gid + 1)}
			mexp := []any{"g", "map", []any{uk, uv}}
			dyn1 := alCons(alHead(dyn), (gid + 2))
			dyn1a := xaGtypChkArgPairs(hn, []any{nth(0, arg_vals), nth(1, arg_vals)}, []any{mexp, uk}, state, dyn1)
			if alTruthy(xaGtypGetorElemAnyP(tm, uv, alHead(dyn), alHead(dyn1a))) {
				return alCons(nil, dyn1a)
			} else {
				return xaGtypChkGetorDef(hn, nth(2, arg_vals), uv, (gid + 1), state, dyn1a)
			}
		}
	} else if (alEqual(hn, "vec-get-or") && alEqual(argc, 3)) {
		t0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "tuple")) {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			ts := nth(2, t0)
			n := xaListLen(ts)
			idx := nth(1, args_orig)
			tdef := nth(2, arg_vals)
			if (numberp(idx) && (!f64p(idx))) {
				ridx := func() any { if (idx < 0) { return (n + idx) }; return idx }()
				if ((ridx < 0) || (ridx >= n)) {
					return alCons(xaGtypResolveEval(tdef, alHead(dyn1), nil), dyn1)
				} else {
					return xaGtypTupleGetorSlot(hn, tdef, nth(ridx, ts), state, dyn1)
				}
			} else {
				return alCons(nil, dyn1)
			}
		} else {
			gid := alTail(dyn)
			uv := []any{"uv", gid}
			vexp := []any{"g", "vec", []any{uv}}
			dyn1 := alCons(alHead(dyn), (gid + 1))
			dyn1a := xaGtypChkArgPairs(
				hn,
				[]any{nth(0, arg_vals), nth(1, arg_vals)},
				[]any{vexp, "i64"},
				state,
				dyn1,
			)
			if alTruthy(xaGtypGetorElemAnyP(t0, uv, alHead(dyn), alHead(dyn1a))) {
				return alCons(nil, dyn1a)
			} else {
				return xaGtypChkGetorDef(hn, nth(2, arg_vals), uv, gid, state, dyn1a)
			}
		}
	} else if (alEqual(hn, "pvec-get-or") && alEqual(argc, 3)) {
		t0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		gid := alTail(dyn)
		uv := []any{"uv", gid}
		pexp := []any{"g", "pvec", []any{uv}}
		dyn1 := alCons(alHead(dyn), (gid + 1))
		dyn1a := xaGtypChkArgPairs(
			hn,
			[]any{nth(0, arg_vals), nth(1, arg_vals)},
			[]any{pexp, "i64"},
			state,
			dyn1,
		)
		if alTruthy(xaGtypGetorElemAnyP(t0, uv, alHead(dyn), alHead(dyn1a))) {
			return alCons(nil, dyn1a)
		} else {
			return xaGtypChkGetorDef(hn, nth(2, arg_vals), uv, gid, state, dyn1a)
		}
	} else if (alEqual(hn, "list-head-or") && alEqual(argc, 2)) {
		t0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if (pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			alEqual(nth(1, t0), "pair") &&
			alEqual(xaListLen(nth(2, t0)), 2)) {
			return xaGtypChkGetorDef(hn, nth(1, arg_vals), nth(0, nth(2, t0)), nil, state, dyn)
		} else {
			gid := alTail(dyn)
			uv := []any{"uv", gid}
			lexp := []any{"g", "list", []any{uv}}
			dyn1 := alCons(alHead(dyn), (gid + 1))
			dyn1a := xaGtypChkArgPairs(hn, []any{nth(0, arg_vals)}, []any{lexp}, state, dyn1)
			if alTruthy(xaGtypGetorElemAnyP(t0, uv, alHead(dyn), alHead(dyn1a))) {
				return alCons(nil, dyn1a)
			} else {
				return xaGtypChkGetorDef(hn, nth(1, arg_vals), uv, gid, state, dyn1a)
			}
		}
	} else if (alEqual(hn, "try-parse-lisp") && alEqual(argc, 1)) {
		dyn1 := xaGtypChkArgPairs(hn, arg_vals, []any{"str"}, state, dyn)
		return alCons("vec", dyn1)
	} else {
		return alCons(nil, dyn)
	}
}

// Tests whether an AST expression is a literal empty list (`nil`, `'()`, or `(list)`).
func xaGtypLitNilP(e any) any {
	return ((e == nil) ||
		(pairp(e) && alEqual(alHead(e), alSym("quote")) && pairp(alTail(e)) && (nth(1, e) == nil)) ||
		(pairp(e) && alEqual(alHead(e), alSym("list")) && (alTail(e) == nil)))
}

// Tests whether every member of a closed union is a pid (bare or typed), so `send` / `monitor` accept it.
func xaGtypAllPidP(ms any) any {
	if (ms == nil) {
		return true
	} else if (alEqual(alHead(ms), "pid") ||
		(pairp(alHead(ms)) && alEqual(alHead(alHead(ms)), "g") && alEqual(nth(1, alHead(ms)), "pid"))) {
		return xaGtypAllPidP(alTail(ms))
	} else {
		return nil
	}
}

// Checks a sent message against the message type of every typed pid member of a union target.
func xaGtypSendOrMsg(ms any, msg any, state any, dyn any) any {
	if (ms == nil) {
		return dyn
	} else if (pairp(alHead(ms)) &&
		alEqual(alHead(alHead(ms)), "g") &&
		alEqual(nth(1, alHead(ms)), "pid") &&
		alEqual(xaListLen(nth(2, alHead(ms))), 1)) {
		return xaGtypSendOrMsg(
			alTail(ms),
			msg,
			state,
			xaGtypChkArgPairs("send", []any{msg}, []any{alHead(nth(2, alHead(ms)))}, state, dyn),
		)
	} else {
		return xaGtypSendOrMsg(alTail(ms), msg, state, dyn)
	}
}

// Polymorphic type inference and checking for built-in length, list, pair, and map primitives (`vec-len`, `len`,
// `list`, `cons`, `car`/`cdr`/`cadr`/`cddr`, `nth`/`elt`, `reverse`, `append`, `make-map`/`map-*`); returns `nil` if unhandled.
func xaGtypEvalBiPoly(hn any, argc any, args_orig any, arg_vals any, state any, dyn any) any {
	if (alEqual(hn, "vec-len") && alEqual(argc, 1)) {
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if (pairp(t0) && alEqual(alHead(t0), "?")) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-len expected non-nullable vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else if alTruthy(xaGtypIsPvecTypeP(t0)) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-len expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else if (alTruthy(xaGtypNoLenP(t0)) ||
			(alTruthy(xaGtypOrP(t0)) && alTruthy(xaGtypOrNonVecP(nth(1, t0))))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-len expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else if (alTruthy(xaGtypVecTpP(t0)) ||
			alEqual(t0, "__err__") ||
			(pairp(t0) &&
				alEqual(alHead(t0), "g") &&
				(!(alTruthy(xaStrIn(nth(1, t0), "list", "pair", "map", "pvec", "future", "pid")))))) {
			return alCons("i64", dyn)
		} else if (pairp(t0) && alEqual(alHead(t0), "tp")) {
			dyn1 := xaGtypChkArgPairs(hn, arg_vals, []any{"vec"}, state, dyn)
			return alCons("i64", dyn1)
		} else if (alTruthy(xaGtypNonvecKnownP(t0)) && alTruthy(xaGtypGenCtxP(state))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to vec-len expected vec, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else {
			return alCons("i64", dyn)
		}
	} else if (alEqual(hn, "len") && alEqual(argc, 1)) {
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if (alTruthy(xaGtypNoLenP(t0)) ||
			(alTruthy(xaGtypOrP(t0)) && alTruthy(xaGtypOrNonLenP(nth(1, t0)))) ||
			(alTruthy(xaGtypNolenKnownP(t0)) && alTruthy(xaGtypGenCtxP(state)))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to len expected str, vec, map, slice, or list, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else {
			return alCons("i64", dyn)
		}
	} else if (alEqual(hn, "force") && alEqual(argc, 1)) {
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if ((t0 == nil) || alEqual(t0, "__err__") || alEqual(t0, "future")) {
			return alCons(nil, dyn)
		} else if (pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			alEqual(nth(1, t0), "future") &&
			alEqual(xaListLen(nth(2, t0)), 1)) {
			return alCons(xaGtypResolveEval(alHead(nth(2, t0)), alHead(dyn), nil), dyn)
		} else if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			gid := alTail(dyn)
			uv := []any{"uv", gid}
			dyn1 := alCons(alHead(dyn), (gid + 1))
			dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{[]any{"g", "future", []any{uv}}}, state, dyn1)
			return alCons(xaGtypResolveEval(uv, alHead(dyn2), nil), dyn2)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to force expected future, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		}
	} else if (alEqual(hn, "send") && alEqual(argc, 2)) {
		t0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if ((t0 == nil) || alEqual(t0, "__err__") || alEqual(t0, "pid")) {
			return alCons(nil, dyn)
		} else if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			gid := alTail(dyn)
			uv := []any{"uv", gid}
			__th_1 := alCons(alHead(dyn), (gid + 1))
			__th_2 := xaGtypChkArgPairs(
				hn,
				[]any{nth(0, arg_vals)},
				[]any{[]any{"g", "pid", []any{uv}}},
				state,
				__th_1,
			)
			__th_3 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{uv}, state, __th_2)
			return alCons(nil, __th_3)
		} else if (pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			alEqual(nth(1, t0), "pid") &&
			alEqual(xaListLen(nth(2, t0)), 1)) {
			return alCons(nil, xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{alHead(nth(2, t0))}, state, dyn))
		} else if (alTruthy(xaGtypOrP(t0)) && alTruthy(xaGtypAllPidP(nth(1, t0)))) {
			return alCons(nil, xaGtypSendOrMsg(nth(1, t0), nth(1, arg_vals), state, dyn))
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to send expected pid, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		}
	} else if (alEqual(hn, "monitor") && alEqual(argc, 1)) {
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if ((t0 == nil) || alEqual(t0, "__err__") || alEqual(t0, "pid")) {
			return alCons(nil, dyn)
		} else if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			return alCons(nil, dyn)
		} else if (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "pid")) {
			return alCons(nil, dyn)
		} else if (alTruthy(xaGtypOrP(t0)) && alTruthy(xaGtypAllPidP(nth(1, t0)))) {
			return alCons(nil, dyn)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to monitor expected pid, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		}
	} else if alEqual(hn, "list") {
		if (arg_vals == nil) {
			return alCons("nil", dyn)
		} else {
			jr := xaGtypJoinList(arg_vals, dyn)
			jt := alHead(jr)
			dyn1 := alTail(jr)
			if alEqual(jt, "__het__") {
				return alCons(xaGtypMkHetList(arg_vals, alHead(dyn1)), dyn1)
			} else if alEqual(jt, "__err__") {
				gid := alTail(dyn1)
				return alCons([]any{"g", "list", []any{[]any{"uv", gid}}}, alCons(alHead(dyn1), (gid + 1)))
			} else if (jt == nil) {
				return alCons("list", dyn1)
			} else {
				return alCons([]any{"g", "list", []any{jt}}, dyn1)
			}
		}
	} else if (alEqual(hn, "cons") && alEqual(argc, 2)) {
		ta0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		ta := xaGtypStripVecTp(ta0)
		tb := xaGtypDeref(nth(1, arg_vals), alHead(dyn))
		if (alTruthy(xaGtypLitNilP(nth(1, args_orig))) || alEqual(tb, "nil")) {
			if ((ta == nil) || alEqual(ta, "__err__")) {
				return alCons("pair", dyn)
			} else {
				return alCons([]any{"g", "pair", []any{ta, "nil"}}, dyn)
			}
		} else if (pairp(tb) &&
			alEqual(alHead(tb), "g") &&
			alEqual(nth(1, tb), "list") &&
			alEqual(xaListLen(nth(2, tb)), 1)) {
			ur := xaGtypCompatOne(ta0, xaGtypBotExp(ta, alHead(nth(2, tb)), alHead(dyn)), dyn)
			if alTruthy(alHead(ur)) {
				dyn1 := alTail(ur)
				rt := xaGtypResolveEval(tb, alHead(dyn1), nil)
				return alCons(func() any { if alTruthy(xaGtypLitBotP(rt)) { return []any{"g", "list", []any{xaGtypBotKeep(ta, alHead(nth(2, rt)), alHead(dyn1))}} }; return rt }(), dyn1)
			} else {
				return alCons([]any{"g", "pair", []any{ta, tb}}, dyn)
			}
		} else {
			return alCons([]any{"g", "pair", []any{ta, tb}}, dyn)
		}
	} else if (alEqual(hn, "car") && alEqual(argc, 1)) {
		subst := alHead(dyn)
		t0 := xaGtypDeref(alHead(arg_vals), subst)
		uw := xaGtypUnwrapOptLoop(t0, subst, nil)
		base := alHead(uw)
		optp := alTail(uw)
		if alEqual(base, "nil") {
			return alCons("nil", dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "pair") &&
			alEqual(xaListLen(nth(2, base)), 2)) {
			return alCons(xaGtypOptRes(nth(0, nth(2, base)), optp, subst), dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "list") &&
			alEqual(xaListLen(nth(2, base)), 1)) {
			return alCons(xaGtypOptRes(nth(0, nth(2, base)), optp, subst), dyn)
		} else if (alTruthy(xaGtypNonPairP(base)) &&
			((!(xaSbHasP(" ?has_gen", alVecRef(state, 3)) == nil)) ||
				(!(xaSbGetVal(alVecRef(state, 0), alVecRef(state, 2)) == nil)) ||
				(!(xaSbGetVal(alCat(" ?gfn:", alVecRef(state, 0)), alVecRef(state, 3)) == nil)))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to car expected pair/list, got ", xaGtypFmtEval(t0, subst, nil)))))
		} else {
			return alCons(nil, dyn)
		}
	} else if (alEqual(hn, "cdr") && alEqual(argc, 1)) {
		subst := alHead(dyn)
		t0 := xaGtypDeref(alHead(arg_vals), subst)
		uw := xaGtypUnwrapOptLoop(t0, subst, nil)
		base := alHead(uw)
		optp := alTail(uw)
		if alEqual(base, "nil") {
			return alCons("nil", dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "pair") &&
			alEqual(xaListLen(nth(2, base)), 2)) {
			return alCons(xaGtypOptRes(nth(1, nth(2, base)), optp, subst), dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "list") &&
			alEqual(xaListLen(nth(2, base)), 1)) {
			return alCons(xaGtypOptRes(base, optp, subst), dyn)
		} else if (alTruthy(xaGtypNonPairP(base)) &&
			((!(xaSbHasP(" ?has_gen", alVecRef(state, 3)) == nil)) ||
				(!(xaSbGetVal(alVecRef(state, 0), alVecRef(state, 2)) == nil)) ||
				(!(xaSbGetVal(alCat(" ?gfn:", alVecRef(state, 0)), alVecRef(state, 3)) == nil)))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to cdr expected pair/list, got ", xaGtypFmtEval(t0, subst, nil)))))
		} else {
			return alCons(nil, dyn)
		}
	} else if (alEqual(hn, "cadr") && alEqual(argc, 1)) {
		subst := alHead(dyn)
		t0 := xaGtypDeref(alHead(arg_vals), subst)
		uw := xaGtypUnwrapOptLoop(t0, subst, nil)
		base := alHead(uw)
		optp := alTail(uw)
		if alEqual(base, "nil") {
			return alCons("nil", dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "list") &&
			alEqual(xaListLen(nth(2, base)), 1)) {
			return alCons(xaGtypOptRes(nth(0, nth(2, base)), optp, subst), dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "pair") &&
			alEqual(xaListLen(nth(2, base)), 2)) {
			bw := xaGtypUnwrapOptLoop(nth(1, nth(2, base)), subst, optp)
			tb := alHead(bw)
			opt2 := alTail(bw)
			if alEqual(tb, "nil") {
				return alCons("nil", dyn)
			} else if (pairp(tb) &&
				alEqual(alHead(tb), "g") &&
				alEqual(nth(1, tb), "pair") &&
				alEqual(xaListLen(nth(2, tb)), 2)) {
				return alCons(xaGtypOptRes(nth(0, nth(2, tb)), opt2, subst), dyn)
			} else if (pairp(tb) &&
				alEqual(alHead(tb), "g") &&
				alEqual(nth(1, tb), "list") &&
				alEqual(xaListLen(nth(2, tb)), 1)) {
				return alCons(xaGtypOptRes(nth(0, nth(2, tb)), opt2, subst), dyn)
			} else if (alTruthy(xaGtypNonPairP(tb)) &&
				((!(xaSbHasP(" ?has_gen", alVecRef(state, 3)) == nil)) ||
					(!(xaSbGetVal(alVecRef(state, 0), alVecRef(state, 2)) == nil)) ||
					(!(xaSbGetVal(alCat(" ?gfn:", alVecRef(state, 0)), alVecRef(state, 3)) == nil)))) {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to cadr expected pair/list, got ", xaGtypFmtEval(t0, subst, nil)))))
			} else {
				return alCons(nil, dyn)
			}
		} else if (alTruthy(xaGtypNonPairP(base)) &&
			((!(xaSbHasP(" ?has_gen", alVecRef(state, 3)) == nil)) ||
				(!(xaSbGetVal(alVecRef(state, 0), alVecRef(state, 2)) == nil)) ||
				(!(xaSbGetVal(alCat(" ?gfn:", alVecRef(state, 0)), alVecRef(state, 3)) == nil)))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to cadr expected pair/list, got ", xaGtypFmtEval(t0, subst, nil)))))
		} else {
			return alCons(nil, dyn)
		}
	} else if (alEqual(hn, "cddr") && alEqual(argc, 1)) {
		subst := alHead(dyn)
		t0 := xaGtypDeref(alHead(arg_vals), subst)
		uw := xaGtypUnwrapOptLoop(t0, subst, nil)
		base := alHead(uw)
		optp := alTail(uw)
		if alEqual(base, "nil") {
			return alCons("nil", dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "list") &&
			alEqual(xaListLen(nth(2, base)), 1)) {
			return alCons(xaGtypOptRes(base, optp, subst), dyn)
		} else if (pairp(base) &&
			alEqual(alHead(base), "g") &&
			alEqual(nth(1, base), "pair") &&
			alEqual(xaListLen(nth(2, base)), 2)) {
			bw := xaGtypUnwrapOptLoop(nth(1, nth(2, base)), subst, optp)
			tb := alHead(bw)
			opt2 := alTail(bw)
			if alEqual(tb, "nil") {
				return alCons("nil", dyn)
			} else if (pairp(tb) &&
				alEqual(alHead(tb), "g") &&
				alEqual(nth(1, tb), "pair") &&
				alEqual(xaListLen(nth(2, tb)), 2)) {
				return alCons(xaGtypOptRes(nth(1, nth(2, tb)), opt2, subst), dyn)
			} else if (pairp(tb) &&
				alEqual(alHead(tb), "g") &&
				alEqual(nth(1, tb), "list") &&
				alEqual(xaListLen(nth(2, tb)), 1)) {
				return alCons(xaGtypOptRes(tb, opt2, subst), dyn)
			} else if (alTruthy(xaGtypNonPairP(tb)) &&
				((!(xaSbHasP(" ?has_gen", alVecRef(state, 3)) == nil)) ||
					(!(xaSbGetVal(alVecRef(state, 0), alVecRef(state, 2)) == nil)) ||
					(!(xaSbGetVal(alCat(" ?gfn:", alVecRef(state, 0)), alVecRef(state, 3)) == nil)))) {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to cddr expected pair/list, got ", xaGtypFmtEval(t0, subst, nil)))))
			} else {
				return alCons(nil, dyn)
			}
		} else if (alTruthy(xaGtypNonPairP(base)) &&
			((!(xaSbHasP(" ?has_gen", alVecRef(state, 3)) == nil)) ||
				(!(xaSbGetVal(alVecRef(state, 0), alVecRef(state, 2)) == nil)) ||
				(!(xaSbGetVal(alCat(" ?gfn:", alVecRef(state, 0)), alVecRef(state, 3)) == nil)))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to cddr expected pair/list, got ", xaGtypFmtEval(t0, subst, nil)))))
		} else {
			return alCons(nil, dyn)
		}
	} else if (alEqual(hn, "nth") && alEqual(argc, 2)) {
		t1 := xaGtypDeref(nth(1, arg_vals), alHead(dyn))
		if (pairp(t1) &&
			alEqual(alHead(t1), "g") &&
			alEqual(nth(1, t1), "list") &&
			alEqual(xaListLen(nth(2, t1)), 1)) {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(0, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons(xaGtypResolveEval(alHead(nth(2, t1)), alHead(dyn1), nil), dyn1)
		} else if (pairp(t1) &&
			alEqual(alHead(t1), "g") &&
			alEqual(nth(1, t1), "pair") &&
			alEqual(xaListLen(nth(2, t1)), 2)) {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(0, arg_vals)}, []any{"i64"}, state, dyn)
			idx := alHead(args_orig)
			ta := nth(0, nth(2, t1))
			tb := xaGtypDeref(nth(1, nth(2, t1)), alHead(dyn1))
			if alEqual(idx, 0) {
				return alCons(xaGtypResolveEval(ta, alHead(dyn1), nil), dyn1)
			} else if (numberp(idx) && (!f64p(idx)) && (idx > 0)) {
				if (pairp(tb) &&
					alEqual(alHead(tb), "g") &&
					alEqual(nth(1, tb), "list") &&
					alEqual(xaListLen(nth(2, tb)), 1)) {
					return alCons(xaGtypResolveEval(alHead(nth(2, tb)), alHead(dyn1), nil), dyn1)
				} else if (alEqual(idx, 1) &&
					pairp(tb) &&
					alEqual(alHead(tb), "g") &&
					alEqual(nth(1, tb), "pair") &&
					alEqual(xaListLen(nth(2, tb)), 2)) {
					return alCons(xaGtypResolveEval(nth(0, nth(2, tb)), alHead(dyn1), nil), dyn1)
				} else {
					return alCons(nil, dyn1)
				}
			} else {
				return alCons(nil, dyn1)
			}
		} else if alEqual(t1, "nil") {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(0, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons("nil", dyn1)
		} else if (pairp(t1) && alEqual(alHead(t1), "h") && alEqual(nth(1, t1), "list")) {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(0, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons(nil, dyn1)
		} else {
			gid := alTail(dyn)
			uv := []any{"uv", gid}
			dyn1 := alCons(alHead(dyn), (gid + 1))
			dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{"i64", []any{"g", "list", []any{uv}}}, state, dyn1)
			rt := xaGtypResolveEval(uv, alHead(dyn2), nil)
			return alCons(xaGtypOwnUvOrNil(rt, gid), dyn2)
		}
	} else if (alEqual(hn, "elt") && alEqual(argc, 2)) {
		t0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if (pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			alEqual(xaListLen(nth(2, t0)), 1) &&
			(alEqual(nth(1, t0), "list") || alEqual(nth(1, t0), "vec"))) {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons(xaGtypResolveEval(alHead(nth(2, t0)), alHead(dyn1), nil), dyn1)
		} else if (pairp(t0) &&
			alEqual(alHead(t0), "h") &&
			(alEqual(nth(1, t0), "list") || alEqual(nth(1, t0), "vec"))) {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons(nil, dyn1)
		} else if alEqual(t0, "str") {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons("str", dyn1)
		} else if (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "tuple")) {
			return xaGtypEvalVecref("at", args_orig, arg_vals, alCons(nil, nil), state, dyn)
		} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to elt expected non-nullable sequence, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else if (alTruthy(xaGtypIsPvecTypeP(t0)) ||
			alEqual(t0, "map") ||
			(alTruthy(xaGtypScalarStrP(t0)) && (!(alEqual(t0, "str"))) && (!(alEqual(t0, "nil")))) ||
			(pairp(t0) && alEqual(alHead(t0), "fn")) ||
			(pairp(t0) && alEqual(alHead(t0), "tp") && (!alTruthy(xaGtypVecTpP(t0)))) ||
			(pairp(t0) &&
				(alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) &&
				(alEqual(nth(1, t0), "map") || alEqual(nth(1, t0), "future")))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to elt expected sequence, got ", xaGtypFmtEval(t0, alHead(dyn), nil)))))
		} else {
			dyn1 := xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{"i64"}, state, dyn)
			return alCons(nil, dyn1)
		}
	} else if (alEqual(hn, "reverse") && alEqual(argc, 1)) {
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if (pairp(t0) &&
			alEqual(alHead(t0), "g") &&
			alEqual(nth(1, t0), "list") &&
			alEqual(xaListLen(nth(2, t0)), 1)) {
			return alCons(t0, dyn)
		} else if (pairp(t0) && alEqual(alHead(t0), "h") && alEqual(nth(1, t0), "list")) {
			return alCons(t0, dyn)
		} else {
			return alCons(nil, dyn)
		}
	} else if alEqual(hn, "append") {
		return xaGtypEvalAppend(arg_vals, dyn)
	} else if ((alEqual(hn, "make-map") || alEqual(hn, "map")) && alEqual(argc, 0)) {
		gid := alTail(dyn)
		return alCons([]any{"m", "map", []any{[]any{"uv", gid}, []any{"uv", (gid + 1)}}}, alCons(alHead(dyn), (gid + 2)))
	} else if (alEqual(hn, "map-put") && alEqual(argc, 3)) {
		tm := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if ((tm == nil) || alEqual(tm, "map")) {
			return alCons("map", dyn)
		} else if (pairp(tm) &&
			alEqual(alHead(tm), "m") &&
			alEqual(nth(1, tm), "map") &&
			alEqual(xaListLen(nth(2, tm)), 2)) {
			return xaGtypPutInferredMap(nth(2, tm), nth(1, arg_vals), nth(2, arg_vals), dyn)
		} else {
			gid := alTail(dyn)
			uk := []any{"uv", gid}
			uv := []any{"uv", (gid + 1)}
			mexp := []any{"g", "map", []any{uk, uv}}
			dyn1 := alCons(alHead(dyn), (gid + 2))
			dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{mexp, uk, uv}, state, dyn1)
			return alCons(xaGtypResolveEval(mexp, alHead(dyn2), nil), dyn2)
		}
	} else if ((alEqual(hn, "map-get") || alEqual(hn, "get")) && alEqual(argc, 2)) {
		tm := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if (pairp(tm) &&
			alEqual(alHead(tm), "m") &&
			alEqual(nth(1, tm), "map") &&
			alEqual(xaListLen(nth(2, tm)), 2)) {
			mk0 := xaGtypDeref(nth(0, nth(2, tm)), alHead(dyn))
			ek := func() any { if alEqual(mk0, "__het__") { return nil }; return mk0 }()
			dyn1 := xaGtypChkArgPairs(hn, alTail(arg_vals), []any{ek}, state, dyn)
			return alCons(xaGtypGetClaimVal(nth(1, nth(2, tm)), alHead(dyn1)), dyn1)
		} else {
			gid := alTail(dyn)
			uk := []any{"uv", gid}
			uv := []any{"uv", (gid + 1)}
			mexp := []any{"g", "map", []any{uk, uv}}
			dyn1 := xaGtypChkArgPairs(hn, arg_vals, []any{mexp, uk}, state, alCons(alHead(dyn), (gid + 2)))
			return alCons(xaGtypGetClaimVal(uv, alHead(dyn1)), dyn1)
		}
	} else if ((alEqual(hn, "map-has") || alEqual(hn, "has")) && alEqual(argc, 2)) {
		tm := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if (pairp(tm) &&
			alEqual(alHead(tm), "m") &&
			alEqual(nth(1, tm), "map") &&
			alEqual(xaListLen(nth(2, tm)), 2)) {
			mk0 := xaGtypDeref(nth(0, nth(2, tm)), alHead(dyn))
			ek := func() any { if alEqual(mk0, "__het__") { return nil }; return mk0 }()
			return alCons("bool", xaGtypChkArgPairs(hn, alTail(arg_vals), []any{ek}, state, dyn))
		} else {
			gid := alTail(dyn)
			uk := []any{"uv", gid}
			uv := []any{"uv", (gid + 1)}
			mexp := []any{"g", "map", []any{uk, uv}}
			__th_1 := alCons(alHead(dyn), (gid + 2))
			__th_2 := xaGtypChkArgPairs(hn, arg_vals, []any{mexp, uk}, state, __th_1)
			return alCons("bool", __th_2)
		}
	} else if ((alEqual(hn, "map-del") || alEqual(hn, "del")) && alEqual(argc, 2)) {
		tm := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		if ((tm == nil) || alEqual(tm, "map")) {
			return alCons("map", dyn)
		} else if (pairp(tm) &&
			alEqual(alHead(tm), "m") &&
			alEqual(nth(1, tm), "map") &&
			alEqual(xaListLen(nth(2, tm)), 2)) {
			mk0 := xaGtypDeref(nth(0, nth(2, tm)), alHead(dyn))
			ek := func() any { if alEqual(mk0, "__het__") { return nil }; return mk0 }()
			dyn1 := xaGtypChkArgPairs(hn, alTail(arg_vals), []any{ek}, state, dyn)
			return alCons(xaGtypResolveEval(tm, alHead(dyn1), nil), dyn1)
		} else {
			gid := alTail(dyn)
			uk := []any{"uv", gid}
			uv := []any{"uv", (gid + 1)}
			mexp := []any{"g", "map", []any{uk, uv}}
			dyn1 := alCons(alHead(dyn), (gid + 2))
			dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{mexp, uk}, state, dyn1)
			return alCons(xaGtypResolveEval(mexp, alHead(dyn2), nil), dyn2)
		}
	} else if (alEqual(hn, "map-keys") && alEqual(argc, 1)) {
		gid := alTail(dyn)
		uk := []any{"uv", gid}
		uv := []any{"uv", (gid + 1)}
		mexp := []any{"g", "map", []any{uk, uv}}
		dyn1 := alCons(alHead(dyn), (gid + 2))
		dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{mexp}, state, dyn1)
		rk := xaGtypResolveEval(uk, alHead(dyn2), nil)
		if ((xaGtypOwnUvOrNil(rk, gid) == nil) || alEqual(rk, "__het__")) {
			return alCons("list", dyn2)
		} else {
			return alCons([]any{"g", "list", []any{rk}}, dyn2)
		}
	} else if (alEqual(hn, "map-merge") && alEqual(argc, 2)) {
		t0 := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
		t1 := xaGtypDeref(nth(1, arg_vals), alHead(dyn))
		if ((t0 == nil) ||
			alEqual(t0, "__err__") ||
			alEqual(t0, "map") ||
			(t1 == nil) ||
			alEqual(t1, "__err__") ||
			alEqual(t1, "map")) {
			gid := alTail(dyn)
			m0 := []any{"g", "map", []any{[]any{"uv", gid}, []any{"uv", (gid + 1)}}}
			m1 := []any{"g", "map", []any{[]any{"uv", (gid + 2)}, []any{"uv", (gid + 3)}}}
			__th_1 := alCons(alHead(dyn), (gid + 4))
			__th_2 := xaGtypChkArgPairs(hn, arg_vals, []any{m0, m1}, state, __th_1)
			return alCons("map", __th_2)
		} else if (pairp(t0) &&
			alEqual(alHead(t0), "m") &&
			alEqual(nth(1, t0), "map") &&
			pairp(t1) &&
			alEqual(alHead(t1), "m") &&
			alEqual(nth(1, t1), "map")) {
			a0 := nth(2, t0)
			a1 := nth(2, t1)
			jk := xaGtypJoin2Strict(nth(0, a0), nth(0, a1), dyn, true)
			nk := func() any { if (alHead(jk) == nil) { return "__het__" }; return alHead(jk) }()
			dyn1 := alTail(jk)
			jv := xaGtypJoin2Strict(nth(1, a0), nth(1, a1), dyn1, true)
			nv := func() any { if (alHead(jv) == nil) { return "__het__" }; return alHead(jv) }()
			dyn2 := alTail(jv)
			return alCons(xaGtypResolveEval([]any{"m", "map", []any{nk, nv}}, alHead(dyn2), nil), dyn2)
		} else {
			gid := alTail(dyn)
			uk := []any{"uv", gid}
			uv := []any{"uv", (gid + 1)}
			mexp := []any{"g", "map", []any{uk, uv}}
			dyn1 := alCons(alHead(dyn), (gid + 2))
			dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{mexp, mexp}, state, dyn1)
			return alCons(xaGtypResolveEval(mexp, alHead(dyn2), nil), dyn2)
		}
	} else if (alEqual(hn, "map-from-pairs") && alEqual(argc, 1)) {
		t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		if ((t0 == nil) ||
			alEqual(t0, "__err__") ||
			alEqual(t0, "list") ||
			(pairp(t0) && alEqual(alHead(t0), "h") && alEqual(nth(1, t0), "list"))) {
			return alCons("map", dyn)
		} else {
			gid := alTail(dyn)
			uk := []any{"uv", gid}
			uv := []any{"uv", (gid + 1)}
			pexp := []any{"g", "list", []any{[]any{"g", "pair", []any{uk, uv}}}}
			dyn1 := alCons(alHead(dyn), (gid + 2))
			dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{pexp}, state, dyn1)
			rk := xaGtypResolveEval(uk, alHead(dyn2), nil)
			rv := xaGtypResolveEval(uv, alHead(dyn2), nil)
			if ((xaGtypOwnUvOrNil(rk, gid) == nil) || (xaGtypOwnUvOrNil(rv, (gid + 1)) == nil)) {
				return alCons("map", dyn2)
			} else {
				return alCons([]any{"g", "map", []any{rk, rv}}, dyn2)
			}
		}
	} else {
		return nil
	}
}

// Normalizes a list of gradual base types into generic-unifier base terms.
func xaGtypNormList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaGtypNormList(alTail(xs), alCons(xaGtypNormBase(alHead(xs)), acc))
	}
}

// Replaces the slot at index `k` with gradual `(list any)` when the rest parameter carries no annotation.
func xaRestFixLoop(ts any, k any, i any, acc any) any {
	if (ts == nil) {
		return reverse(acc)
	} else if (alEqual(i, k) && (alHead(ts) == nil)) {
		return xaRestFixLoop(alTail(ts), k, (i + 1), alCons([]any{"g", "list", []any{nil}}, acc))
	} else {
		return xaRestFixLoop(alTail(ts), k, (i + 1), alCons(alHead(ts), acc))
	}
}

// Types an unannotated `&rest xs` binder as gradual `(list any)` inside the function body, using the
// rest index recorded at scan time (the compiled parameter list no longer carries the `&rest` marker).
func xaRestFixPtypes(fname any, st0 any, ptypes any) any {
	rhit := func() any { if alTruthy(xaRestAnyP(st0)) { return xaSbGet(alCat(" ?rest:", fname), st0) }; return nil }()
	if (rhit == nil) {
		return ptypes
	} else {
		return xaRestFixLoop(ptypes, alTail(rhit), 0, nil)
	}
}

// Continuation step of `xa-gtyp-fresh-uvs-eval` rebuilding instantiated `"g"`, `"m"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms.
func xaGtypFreshUvsCont(val any, tmap any, uvmap any, kstk any, gid any) any {
	if (kstk == nil) {
		return []any{val, uvmap, gid}
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(3, fr))
			todo := nth(4, fr)
			if (todo == nil) {
				return xaGtypFreshUvsCont([]any{nth(1, fr), nth(2, fr), reverse(ndone)}, tmap, uvmap, rem, gid)
			} else {
				return xaGtypFreshUvsEval(
					alHead(todo),
					tmap,
					uvmap,
					alCons([]any{0, nth(1, fr), nth(2, fr), ndone, alTail(todo)}, rem),
					gid,
				)
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypFreshUvsEval(
					nth(3, fr),
					tmap,
					uvmap,
					alCons([]any{2, reverse(ndone), nth(4, fr)}, rem),
					gid,
				)
			} else {
				return xaGtypFreshUvsEval(
					alHead(todo),
					tmap,
					uvmap,
					alCons([]any{1, ndone, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
					gid,
				)
			}
		} else if alEqual(kind, 2) {
			return xaGtypFreshUvsCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), tmap, uvmap, rem, gid)
		} else if alEqual(kind, 3) {
			return xaGtypFreshUvsEval(nth(1, fr), tmap, uvmap, alCons([]any{4, val}, rem), gid)
		} else if alEqual(kind, 4) {
			return xaGtypFreshUvsCont([]any{"u", nth(1, fr), val}, tmap, uvmap, rem, gid)
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			expl := nth(3, fr)
			if (todo == nil) {
				return xaGtypFreshUvsCont(
					func() any { if alTruthy(expl) { return []any{"values", reverse(ndone), true} }; return []any{"values", reverse(ndone)} }(),
					tmap,
					uvmap,
					rem,
					gid,
				)
			} else {
				return xaGtypFreshUvsEval(
					alHead(todo),
					tmap,
					uvmap,
					alCons([]any{5, ndone, alTail(todo), expl}, rem),
					gid,
				)
			}
		} else if alEqual(kind, 9) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypFreshUvsCont(xaGtypMkOr(reverse(ndone)), tmap, uvmap, rem, gid)
			} else {
				return xaGtypFreshUvsEval(alHead(todo), tmap, uvmap, alCons([]any{9, ndone, alTail(todo)}, rem), gid)
			}
		} else if alEqual(kind, 10) {
			return xaGtypFreshUvsCont(xaGtypMkVnK(nth(1, fr), val, nth(2, fr), nth(3, fr)), tmap, uvmap, rem, gid)
		} else {
			return xaGtypFreshUvsCont(xaGtypMkOpt(val), tmap, uvmap, rem, gid)
		}
	}
}

// Refreshes skolem `"tp"` parameters and `"uv"` variables in an inferred generic/function/nullable/values/union type at each call site.
func xaGtypFreshUvsEval(tp any, tmap any, uvmap any, kstk any, gid any) any {
	if (pairp(tp) && alEqual(alHead(tp), "tp") && (!(tmap == nil))) {
		th := xaAvlGet(nth(1, tp), tmap)
		return xaGtypFreshUvsCont(
			func() any { if (th == nil) { return tp }; return alTail(th) }(),
			tmap,
			uvmap,
			kstk,
			gid,
		)
	} else if (pairp(tp) && alEqual(alHead(tp), "uv")) {
		uk := alStr(nth(1, tp))
		uh := xaAvlGet(uk, uvmap)
		if (!(uh == nil)) {
			return xaGtypFreshUvsCont(alTail(uh), tmap, uvmap, kstk, gid)
		} else {
			nv := []any{"uv", gid}
			return xaGtypFreshUvsCont(nv, tmap, xaAvlPut(uk, nv, uvmap), kstk, (gid + 1))
		}
	} else if (pairp(tp) && (alEqual(alHead(tp), "g") || alEqual(alHead(tp), "m")) && pairp(nth(2, tp))) {
		args := nth(2, tp)
		return xaGtypFreshUvsEval(
			alHead(args),
			tmap,
			uvmap,
			alCons([]any{0, alHead(tp), nth(1, tp), nil, alTail(args)}, kstk),
			gid,
		)
	} else if (pairp(tp) && alEqual(alHead(tp), "values") && pairp(nth(1, tp))) {
		ts := nth(1, tp)
		return xaGtypFreshUvsEval(
			alHead(ts),
			tmap,
			uvmap,
			alCons([]any{5, nil, alTail(ts), xaNthSafe(2, tp)}, kstk),
			gid,
		)
	} else if alTruthy(xaGtypOrP(tp)) {
		ms := nth(1, tp)
		return xaGtypFreshUvsEval(alHead(ms), tmap, uvmap, alCons([]any{9, nil, alTail(ms)}, kstk), gid)
	} else if (pairp(tp) && alEqual(alHead(tp), "?")) {
		return xaGtypFreshUvsEval(nth(1, tp), tmap, uvmap, alCons([]any{6}, kstk), gid)
	} else if (pairp(tp) && alEqual(alHead(tp), "fn")) {
		fps := nth(1, tp)
		fret := nth(2, tp)
		feff := xaGtypFnEff(tp)
		if (fps == nil) {
			return xaGtypFreshUvsEval(fret, tmap, uvmap, alCons([]any{2, nil, feff}, kstk), gid)
		} else {
			return xaGtypFreshUvsEval(
				alHead(fps),
				tmap,
				uvmap,
				alCons([]any{1, nil, alTail(fps), fret, feff}, kstk),
				gid,
			)
		}
	} else if (pairp(tp) && alEqual(alHead(tp), "u")) {
		return xaGtypFreshUvsEval(nth(1, tp), tmap, uvmap, alCons([]any{3, nth(2, tp)}, kstk), gid)
	} else if alTruthy(xaGtypVnP(tp)) {
		return xaGtypFreshUvsEval(
			nth(2, tp),
			tmap,
			uvmap,
			alCons([]any{10, nth(1, tp), nth(3, tp), xaNthSafe(4, tp)}, kstk),
			gid,
		)
	} else {
		return xaGtypFreshUvsCont(tp, tmap, uvmap, kstk, gid)
	}
}

// Continuation step of `xa-gtyp-inst-poly-eval` rebuilding instantiated let-polymorphic terms.
func xaGtypInstPolyCont(val any, min_gid any, uvmap any, kstk any, gid any) any {
	if (kstk == nil) {
		return []any{val, uvmap, gid}
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(3, fr))
			todo := nth(4, fr)
			if (todo == nil) {
				return xaGtypInstPolyCont([]any{nth(1, fr), nth(2, fr), reverse(ndone)}, min_gid, uvmap, rem, gid)
			} else {
				return xaGtypInstPolyEval(
					alHead(todo),
					min_gid,
					uvmap,
					alCons([]any{0, nth(1, fr), nth(2, fr), ndone, alTail(todo)}, rem),
					gid,
				)
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypInstPolyEval(
					nth(3, fr),
					min_gid,
					uvmap,
					alCons([]any{2, reverse(ndone), nth(4, fr)}, rem),
					gid,
				)
			} else {
				return xaGtypInstPolyEval(
					alHead(todo),
					min_gid,
					uvmap,
					alCons([]any{1, ndone, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
					gid,
				)
			}
		} else if alEqual(kind, 2) {
			return xaGtypInstPolyCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), min_gid, uvmap, rem, gid)
		} else if alEqual(kind, 3) {
			return xaGtypInstPolyEval(nth(1, fr), min_gid, uvmap, alCons([]any{4, val}, rem), gid)
		} else if alEqual(kind, 4) {
			return xaGtypInstPolyCont([]any{"u", nth(1, fr), val}, min_gid, uvmap, rem, gid)
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			expl := nth(3, fr)
			if (todo == nil) {
				return xaGtypInstPolyCont(
					func() any { if alTruthy(expl) { return []any{"values", reverse(ndone), true} }; return []any{"values", reverse(ndone)} }(),
					min_gid,
					uvmap,
					rem,
					gid,
				)
			} else {
				return xaGtypInstPolyEval(
					alHead(todo),
					min_gid,
					uvmap,
					alCons([]any{5, ndone, alTail(todo), expl}, rem),
					gid,
				)
			}
		} else if alEqual(kind, 9) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypInstPolyCont(xaGtypMkOr(reverse(ndone)), min_gid, uvmap, rem, gid)
			} else {
				return xaGtypInstPolyEval(
					alHead(todo),
					min_gid,
					uvmap,
					alCons([]any{9, ndone, alTail(todo)}, rem),
					gid,
				)
			}
		} else if alEqual(kind, 10) {
			return xaGtypInstPolyCont(
				xaGtypMkVnK(nth(1, fr), val, nth(2, fr), nth(3, fr)),
				min_gid,
				uvmap,
				rem,
				gid,
			)
		} else {
			return xaGtypInstPolyCont(xaGtypMkOpt(val), min_gid, uvmap, rem, gid)
		}
	}
}

// Instantiates only lambda-local unification variables (`uid >= min_gid`) of a let-bound polymorphic function type.
func xaGtypInstPolyEval(tp any, min_gid any, uvmap any, kstk any, gid any) any {
	if (pairp(tp) && alEqual(alHead(tp), "uv") && (nth(1, tp) >= min_gid)) {
		uk := alStr(nth(1, tp))
		uh := xaAvlGet(uk, uvmap)
		if (!(uh == nil)) {
			return xaGtypInstPolyCont(alTail(uh), min_gid, uvmap, kstk, gid)
		} else {
			nv := []any{"uv", gid}
			return xaGtypInstPolyCont(nv, min_gid, xaAvlPut(uk, nv, uvmap), kstk, (gid + 1))
		}
	} else if (pairp(tp) && (alEqual(alHead(tp), "g") || alEqual(alHead(tp), "m")) && pairp(nth(2, tp))) {
		args := nth(2, tp)
		return xaGtypInstPolyEval(
			alHead(args),
			min_gid,
			uvmap,
			alCons([]any{0, alHead(tp), nth(1, tp), nil, alTail(args)}, kstk),
			gid,
		)
	} else if (pairp(tp) && alEqual(alHead(tp), "values") && pairp(nth(1, tp))) {
		ts := nth(1, tp)
		return xaGtypInstPolyEval(
			alHead(ts),
			min_gid,
			uvmap,
			alCons([]any{5, nil, alTail(ts), xaNthSafe(2, tp)}, kstk),
			gid,
		)
	} else if alTruthy(xaGtypOrP(tp)) {
		ms := nth(1, tp)
		return xaGtypInstPolyEval(alHead(ms), min_gid, uvmap, alCons([]any{9, nil, alTail(ms)}, kstk), gid)
	} else if (pairp(tp) && alEqual(alHead(tp), "?")) {
		return xaGtypInstPolyEval(nth(1, tp), min_gid, uvmap, alCons([]any{6}, kstk), gid)
	} else if (pairp(tp) && alEqual(alHead(tp), "fn")) {
		fps := nth(1, tp)
		fret := nth(2, tp)
		feff := xaGtypFnEff(tp)
		if (fps == nil) {
			return xaGtypInstPolyEval(fret, min_gid, uvmap, alCons([]any{2, nil, feff}, kstk), gid)
		} else {
			return xaGtypInstPolyEval(
				alHead(fps),
				min_gid,
				uvmap,
				alCons([]any{1, nil, alTail(fps), fret, feff}, kstk),
				gid,
			)
		}
	} else if (pairp(tp) && alEqual(alHead(tp), "u")) {
		return xaGtypInstPolyEval(nth(1, tp), min_gid, uvmap, alCons([]any{3, nth(2, tp)}, kstk), gid)
	} else if alTruthy(xaGtypVnP(tp)) {
		return xaGtypInstPolyEval(
			nth(2, tp),
			min_gid,
			uvmap,
			alCons([]any{10, nth(1, tp), nth(3, tp), xaNthSafe(4, tp)}, kstk),
			gid,
		)
	} else {
		return xaGtypInstPolyCont(tp, min_gid, uvmap, kstk, gid)
	}
}

// Checks whether any type term in `stk` contains an unbound unification variable with `uid >= min_gid`.
func xaGtypHasUvGeP(stk any, min_gid any, subst any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			if (nth(1, t0) >= min_gid) {
				return true
			} else {
				return xaGtypHasUvGeP(rem, min_gid, subst)
			}
		} else if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m"))) {
			return xaGtypHasUvGeP(xaRevPrepend(nth(2, t0), rem), min_gid, subst)
		} else if (pairp(t0) && alEqual(alHead(t0), "values")) {
			return xaGtypHasUvGeP(xaRevPrepend(nth(1, t0), rem), min_gid, subst)
		} else if alTruthy(xaGtypOrP(t0)) {
			return xaGtypHasUvGeP(xaRevPrepend(nth(1, t0), rem), min_gid, subst)
		} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
			return xaGtypHasUvGeP(alCons(nth(1, t0), rem), min_gid, subst)
		} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
			return xaGtypHasUvGeP(alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)), min_gid, subst)
		} else if (pairp(t0) && alEqual(alHead(t0), "u")) {
			return xaGtypHasUvGeP(alCons(nth(1, t0), alCons(nth(2, t0), rem)), min_gid, subst)
		} else {
			return xaGtypHasUvGeP(rem, min_gid, subst)
		}
	}
}

// Tests whether the current function being checked has no declared parameter or return type annotations
// and `--strict-types` is not active (gradual untyped legacy mode).
func xaGtypCurfnUntypedP(state any) any {
	fn := alVecRef(state, 0)
	return alAnd(
		(alVecRef(state, 10) == nil),
		func() any {
			return alAnd(
				(!(alEqual(fn, "<top>"))),
				func() any {
					return xaGtypRawsigUntypedP(xaGtypRawSignature(fn, state))
				},
			)
		},
	)
}

// Widens one inferred (non-explicit) `"nil"`, `("?" T 'inf)`, or single-arg container carrying it.
func xaGtypWidenInfOptOne(t0 any) any {
	if alEqual(t0, "nil") {
		return nil
	} else if (pairp(t0) && alEqual(alHead(t0), "?") && (!(xaNthSafe(2, t0) == nil))) {
		return nil
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		(alEqual(nth(1, t0), "list") || alEqual(nth(1, t0), "vec")) &&
		pairp(nth(2, t0)) &&
		alTruthy(func() any {
			e0 := alHead(nth(2, t0))
			return (pairp(e0) && alEqual(alHead(e0), "?") && (!(xaNthSafe(2, e0) == nil)))
		}())) {
		return nth(1, t0)
	} else {
		return t0
	}
}

// Maps `xa-gtyp-widen-inf-opt-one` across every slot of an inferred `("values" ts)` list.
func xaGtypWidenInfOptList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaGtypWidenInfOptList(alTail(xs), alCons(xaGtypWidenInfOptOne(alHead(xs)), acc))
	}
}

// Widens inferred (non-explicit) `"nil"`, `("?" T 'inf)`, single-arg containers carrying it, and
// unannotated `("values" ts)` slots for unannotated gradual defs.
func xaGtypWidenInfOpt(t0 any) any {
	if (pairp(t0) && alEqual(alHead(t0), "values") && (xaNthSafe(2, t0) == nil)) {
		return []any{"values", xaGtypWidenInfOptList(nth(1, t0), nil)}
	} else {
		return xaGtypWidenInfOptOne(t0)
	}
}

// Generalizes an unmutated `let`/`let*`-bound `("fn" ...)` carrying local UVs (`uid >= bgid`) into `("poly" bgid fn)`,
// widening inferred (not explicit) `("?" T 'inf)` bindings only in unannotated `let`s of completely untyped gradual defs.
func xaGtypBindValType(vn any, val any, bgid any, mset any, subst any, state any) any {
	if (alEqual(val, "__err__") || (!(xaSbHasP(vn, mset) == nil))) {
		return nil
	} else {
		rval := xaGtypResolveEval(val, subst, nil)
		if (pairp(rval) &&
			alEqual(alHead(rval), "fn") &&
			alTruthy(xaGtypHasUvGeP([]any{rval}, bgid, subst))) {
			refs := func() any { if (subst == nil) { return nil }; return alGet(subst, " ?efftp-refs") }()
			prefs := func() any { if (refs == nil) { return nil }; return xaGtypEffRefsGe(refs, bgid, subst, nil) }()
			if (prefs == nil) {
				return []any{"poly", bgid, rval}
			} else {
				return []any{"poly", bgid, rval, prefs}
			}
		} else if alTruthy(xaGtypCurfnUntypedP(state)) {
			return xaGtypWidenInfOpt(rval)
		} else {
			return rval
		}
	}
}

// Instantiates a `("poly" min_gid tp)` local binding on use, or returns a monomorphic binding unchanged.
func xaGtypEnvLookupInst(tp any, dyn any) any {
	if (pairp(tp) && alEqual(alHead(tp), "poly")) {
		ir := xaGtypInstPolyEval(nth(2, tp), nth(1, tp), nil, nil, alTail(dyn))
		prefs := xaNthSafe(3, tp)
		s0 := alHead(dyn)
		s1 := func() any {
			if (prefs == nil) {
				return s0
			} else {
				return xaAvlPut(
					" ?efftp-refs",
					xaGtypEffRemapRefs(
						prefs,
						nth(1, ir),
						s0,
						func() any { if (s0 == nil) { return nil }; return alGet(s0, " ?efftp-refs") }(),
					),
					s0,
				)
			}
		}()
		return alCons(nth(0, ir), alCons(s1, nth(2, ir)))
	} else {
		return alCons(tp, dyn)
	}
}

// Reports whether any type in `xs` derefs to a concrete/rigid type (neither `nil` nor an unbound `"uv"`).
func xaGtypAnyConcreteP(xs any, subst any) any {
	if (xs == nil) {
		return nil
	} else {
		d := xaGtypDeref(alHead(xs), subst)
		if ((!(d == nil)) && (!(pairp(d) && alEqual(alHead(d), "uv")))) {
			return true
		} else {
			return xaGtypAnyConcreteP(alTail(xs), subst)
		}
	}
}

// Reports whether a function type `("fn" fps fret)` carries at least one concrete/rigid parameter or return type.
func xaGtypFnHasConcreteP(ft any, subst any) any {
	return alAnd(
		pairp(ft),
		func() any {
			return alAnd(
				alEqual(alHead(ft), "fn"),
				func() any {
					return xaGtypAnyConcreteP(alCons(nth(2, ft), nth(1, ft)), subst)
				},
			)
		},
	)
}

// Checks whether an `ft2` gradual signature `(ptypes . rtype)` has all-0 (completely unannotated) types.
func xaGtypFhitUntypedP(fhit any) any {
	if (fhit == nil) {
		return true
	} else {
		return alAnd(alEqual(alTail(fhit), 0), func() any { return xaGtypAllZeroP(alHead(fhit)) })
	}
}

// Predicate returning `t` when every element in a normalized parameter type list is `0` (`any`).
func xaGtypAllZeroP(xs any) any {
	if (xs == nil) {
		return true
	} else if (!(alEqual(alHead(xs), 0))) {
		return nil
	} else {
		return xaGtypAllZeroP(alTail(xs))
	}
}

// Builds a list of `n` `nil` (`any`) parameter slots for unannotated fixed-arity user functions.
func xaGtypMkNils(n int64, acc []any) []any {
	if (n <= 0) {
		return acc
	} else {
		return xaGtypMkNils((n - 1), alCons(nil, acc))
	}
}

// Collects expected normalized parameter types for a fixed-arity builtin used as a first-class value.
func xaGtypBiArgTypes(bi any, arity any, idx any, acc any) any {
	if (idx >= arity) {
		return reverse(acc)
	} else {
		return xaGtypBiArgTypes(
			bi,
			arity,
			(idx + 1),
			alCons(xaGtypNormBase(xaTypBuiltinArgType(bi, arity, idx)), acc),
		)
	}
}

// Extracts the primary (first) value type when a multi-value `("values" ts ...)` appears in a single-value position.
func xaGtypPrimaryType(val any, subst any) any {
	d := xaGtypDeref(val, subst)
	if (pairp(d) && alEqual(alHead(d), "values")) {
		if pairp(nth(1, d)) {
			return alHead(nth(1, d))
		} else {
			return "nil"
		}
	} else {
		return val
	}
}

// Fast predicate testing whether any argument type in `xs` resolves to a multi-value `("values" ...)` tuple.
func xaGtypPrimaryListNeedP(xs any, subst any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		if (pairp(x) &&
			alTruthy(func() any {
				d := xaGtypDeref(x, subst)
				return (pairp(d) && alEqual(alHead(d), "values"))
			}())) {
			return true
		} else {
			return xaGtypPrimaryListNeedP(alTail(xs), subst)
		}
	}
}

// Applies `xa-gtyp-primary-type` to every element of a call-argument type list, reusing `xs` when none is `"values"`.
func xaGtypPrimaryList(xs any, subst any, acc any) any {
	if ((acc == nil) && (xaGtypPrimaryListNeedP(xs, subst) == nil)) {
		return xs
	} else {
		return xaGtypPrimaryListLoop(xs, subst, acc)
	}
}

// Rebuilding loop for `xa-gtyp-primary-list` when at least one element resolves to `"values"`.
func xaGtypPrimaryListLoop(xs any, subst any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaGtypPrimaryListLoop(alTail(xs), subst, alCons(xaGtypPrimaryType(alHead(xs), subst), acc))
	}
}

// Looks up a module or external `.xao2` function's computed capability effect `("eff" mask efdecl)` from ` ?xfglobs` (` ?xf`/` ?xc`) and ` ?fneffdecl:` in `st0`.
func xaGtypFnCapEff(nm any, st0 any) any {
	if (st0 == nil) {
		return nil
	} else {
		globs := xaSbGetVal(" ?xfglobs", st0)
		hit := func() any { if (globs == nil) { return nil }; return xaSbGet(alCat(" ?xf ", stringDowncase(nm)), globs) }()
		efdecl := func() any { if alTruthy(xaSbHasP(" ?has_fneffdecl", st0)) { return xaSbGetVal(alCat(" ?fneffdecl:", nm), st0) }; return nil }()
		if (!(hit == nil)) {
			return []any{"eff", alTail(hit), efdecl}
		} else {
			xhit := func() any { if (globs == nil) { return nil }; return xaFncapExtLookup(nm, globs) }()
			if (!(xhit == nil)) {
				return []any{"eff", alTail(xhit), efdecl}
			} else if (!(efdecl == nil)) {
				return []any{"eff", 0, efdecl}
			} else {
				return nil
			}
		}
	}
}

// Replaces rigid effect variable names belonging to `fneff` with named `("euv" ev)` placeholders at a polymorphic call site.
func xaGtypInstEffVars(evs any, fneff any, acc any) any {
	if (evs == nil) {
		return reverse(acc)
	} else {
		ev := alHead(evs)
		return xaGtypInstEffVars(
			alTail(evs),
			fneff,
			alCons(func() any { if (stringp(ev) && alTruthy(xaStrInListP(ev, fneff))) { return []any{"euv", ev} }; return ev }(), acc),
		)
	}
}

// Checks whether any rigid effect variable name in `evs` belongs to `fneff`.
func xaGtypEvarsAnyInP(evs any, fneff any) any {
	if (evs == nil) {
		return nil
	} else if (stringp(alHead(evs)) && alTruthy(xaStrInListP(alHead(evs), fneff))) {
		return true
	} else {
		return xaGtypEvarsAnyInP(alTail(evs), fneff)
	}
}

// Substitutes each rigid effect variable in `evs` using `emap`. A variable bound to an UNKNOWN effect stands for
// `!dyn` (bit 256): always for `'ndyn` (an argument of unknown type met it where nothing but this checker
// accounts for it, such as the nominal `!e` of `(Router !e)`) and, for a nominal effect argument of a TYPE
// (`nomty`), for `'dyn` too, so an unknown effect never reads back as a definite one a later `(Router !pure)`
// could claim. An unbound variable (no argument mentions it, or the argument was the `nil` literal) and any
// other `'dyn` binding (whose callable the capability pass's typed-effect argument checks account for)
// contribute nothing; when nothing else remains (`open`) the result is `nil`, the unconstrained effect.
func xaGtypSubstEffVarsLoop(evs any, fneff any, emap any, mask any, outevs any, nomty any, open any) any {
	if (evs == nil) {
		if (alTruthy(open) && alEqual(mask, 0) && (outevs == nil)) {
			return nil
		} else {
			return []any{"eff", mask, outevs}
		}
	} else {
		ev := alHead(evs)
		if (stringp(ev) && alTruthy(xaStrInListP(ev, fneff))) {
			hit := xaAvlGet(ev, emap)
			hv := func() any { if (hit == nil) { return nil }; return alTail(hit) }()
			if (alEq(hv, alSym("ndyn")) || (alTruthy(nomty) && alEq(hv, alSym("dyn")))) {
				return xaGtypSubstEffVarsLoop(alTail(evs), fneff, emap, (mask | 256), outevs, nomty, open)
			} else if ((hv == nil) || alEq(hv, alSym("dyn"))) {
				return xaGtypSubstEffVarsLoop(alTail(evs), fneff, emap, mask, outevs, nomty, true)
			} else {
				return xaGtypSubstEffVarsLoop(
					alTail(evs),
					fneff,
					emap,
					(mask | nth(1, hv)),
					xaFncapUnionCaps(nth(2, hv), outevs),
					nomty,
					open,
				)
			}
		} else {
			return xaGtypSubstEffVarsLoop(
				alTail(evs),
				fneff,
				emap,
				mask,
				func() any { if (stringp(ev) && alTruthy(xaStrInListP(ev, outevs))) { return outevs }; return alCons(ev, outevs) }(),
				nomty,
				open,
			)
		}
	}
}

// Drops the effect variables of `fneff` from `evs`, keeping every other entry in order.
func xaGtypEvarsMinus(evs any, fneff any, acc any) any {
	if (evs == nil) {
		return reverse(acc)
	} else if (stringp(alHead(evs)) && alTruthy(xaStrInListP(alHead(evs), fneff))) {
		return xaGtypEvarsMinus(alTail(evs), fneff, acc)
	} else {
		return xaGtypEvarsMinus(alTail(evs), fneff, alCons(alHead(evs), acc))
	}
}

// Rewrites one `("eff" mask evars)` record under `mode`: `'inst` (call-site placeholders), `'erase` (a
// first-class reference, which no call instantiates), `'subst` (a call's charge via `emap`) or `'substt` (an
// instantiated TYPE via `emap`). `nomp` marks a nominal effect argument (`!e` of `(Router !e)`) rather than a
// function type's effect slot: erasing one, or substituting a `'dyn` binding into one, yields `!dyn` instead of
// the unconstrained `nil`, which would let the value pass for `(Router !pure)` and charge nothing.
func xaGtypEffSubstOne(ef any, fneff any, emap any, mode any, nomp any) any {
	if ((ef == nil) || (fneff == nil)) {
		return ef
	} else if alEq(mode, alSym("inst")) {
		return []any{"eff", nth(1, ef), xaGtypInstEffVars(nth(2, ef), fneff, nil)}
	} else if alEq(mode, alSym("erase")) {
		if (xaGtypEvarsAnyInP(nth(2, ef), fneff) == nil) {
			return ef
		} else if alTruthy(nomp) {
			return []any{"eff", (nth(1, ef) | 256), xaGtypEvarsMinus(nth(2, ef), fneff, nil)}
		} else {
			return nil
		}
	} else {
		if alTruthy(xaGtypEvarsAnyInP(nth(2, ef), fneff)) {
			return xaGtypSubstEffVarsLoop(
				nth(2, ef),
				fneff,
				emap,
				nth(1, ef),
				nil,
				alAnd(nomp, func() any { return alEq(mode, alSym("substt")) }),
				nil,
			)
		} else {
			return ef
		}
	}
}

// Explicit-stack type rewriter instantiating, substituting, or erasing `fneff` effect vars anywhere in `ty`.
func xaGtypRwEffEval(ty any, fneff any, emap any, mode any, kstk any) any {
	if ((ty == nil) || (fneff == nil) || (pairp(ty) == nil)) {
		return xaGtypRwEffCont(ty, fneff, emap, mode, kstk)
	} else {
		tg := alHead(ty)
		if alEqual(tg, "fn") {
			ps := nth(1, ty)
			rt := nth(2, ty)
			ef := xaGtypEffSubstOne(xaGtypFnEff(ty), fneff, emap, mode, nil)
			if (ps == nil) {
				return xaGtypRwEffEval(rt, fneff, emap, mode, alCons([]any{1, nil, ef}, kstk))
			} else {
				return xaGtypRwEffEval(alHead(ps), fneff, emap, mode, alCons([]any{0, nil, alTail(ps), rt, ef}, kstk))
			}
		} else if alEqual(tg, "?") {
			return xaGtypRwEffEval(nth(1, ty), fneff, emap, mode, alCons([]any{2, xaNthSafe(2, ty)}, kstk))
		} else if alEqual(tg, "values") {
			ts := nth(1, ty)
			fl := xaNthSafe(2, ty)
			if (ts == nil) {
				return xaGtypRwEffCont(ty, fneff, emap, mode, kstk)
			} else {
				return xaGtypRwEffEval(alHead(ts), fneff, emap, mode, alCons([]any{3, nil, alTail(ts), fl}, kstk))
			}
		} else if (alEqual(tg, "g") || alEqual(tg, "m")) {
			args := nth(2, ty)
			lits := xaNthSafe(3, ty)
			if (args == nil) {
				return xaGtypRwEffCont(ty, fneff, emap, mode, kstk)
			} else {
				return xaGtypRwEffEval(
					alHead(args),
					fneff,
					emap,
					mode,
					alCons([]any{4, tg, nth(1, ty), nil, alTail(args), lits}, kstk),
				)
			}
		} else if alEqual(tg, "or") {
			ms := nth(1, ty)
			if (pairp(ms) == nil) {
				return xaGtypRwEffCont(ty, fneff, emap, mode, kstk)
			} else {
				return xaGtypRwEffEval(alHead(ms), fneff, emap, mode, alCons([]any{5, nil, alTail(ms)}, kstk))
			}
		} else if alEqual(tg, "u") {
			return xaGtypRwEffEval(nth(1, ty), fneff, emap, mode, alCons([]any{6, nth(2, ty)}, kstk))
		} else if alEqual(tg, "eff") {
			return xaGtypRwEffCont(xaGtypEffSubstOne(ty, fneff, emap, mode, true), fneff, emap, mode, kstk)
		} else if alEqual(tg, "vn") {
			return xaGtypRwEffEval(
				nth(2, ty),
				fneff,
				emap,
				mode,
				alCons([]any{8, nth(1, ty), nth(3, ty), xaNthSafe(4, ty)}, kstk),
			)
		} else {
			return xaGtypRwEffCont(ty, fneff, emap, mode, kstk)
		}
	}
}

// Continuation step for `xa-gtyp-rw-eff-eval` rebuilding rewritten function, optional, values, unique, union, and container types.
func xaGtypRwEffCont(val any, fneff any, emap any, mode any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		k := alHead(fr)
		if alEqual(k, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypRwEffEval(
					nth(3, fr),
					fneff,
					emap,
					mode,
					alCons([]any{1, reverse(ndone), nth(4, fr)}, rem),
				)
			} else {
				return xaGtypRwEffEval(
					alHead(todo),
					fneff,
					emap,
					mode,
					alCons([]any{0, ndone, alTail(todo), nth(3, fr), nth(4, fr)}, rem),
				)
			}
		} else if alEqual(k, 1) {
			return xaGtypRwEffCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), fneff, emap, mode, rem)
		} else if alEqual(k, 2) {
			inf := nth(1, fr)
			return xaGtypRwEffCont(
				func() any { if (inf == nil) { return []any{"?", val} }; return []any{"?", val, inf} }(),
				fneff,
				emap,
				mode,
				rem,
			)
		} else if alEqual(k, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				fl := nth(3, fr)
				return xaGtypRwEffCont(
					func() any { if (fl == nil) { return []any{"values", reverse(ndone)} }; return []any{"values", reverse(ndone), fl} }(),
					fneff,
					emap,
					mode,
					rem,
				)
			} else {
				return xaGtypRwEffEval(
					alHead(todo),
					fneff,
					emap,
					mode,
					alCons([]any{3, ndone, alTail(todo), nth(3, fr)}, rem),
				)
			}
		} else if alEqual(k, 5) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaGtypRwEffCont(xaGtypMkOr(reverse(ndone)), fneff, emap, mode, rem)
			} else {
				return xaGtypRwEffEval(alHead(todo), fneff, emap, mode, alCons([]any{5, ndone, alTail(todo)}, rem))
			}
		} else if alEqual(k, 6) {
			return xaGtypRwEffEval(nth(1, fr), fneff, emap, mode, alCons([]any{7, val}, rem))
		} else if alEqual(k, 7) {
			return xaGtypRwEffCont([]any{"u", nth(1, fr), val}, fneff, emap, mode, rem)
		} else if alEqual(k, 8) {
			return xaGtypRwEffCont(xaGtypMkVnK(nth(1, fr), val, nth(2, fr), nth(3, fr)), fneff, emap, mode, rem)
		} else {
			ndone := alCons(val, nth(3, fr))
			todo := nth(4, fr)
			if (todo == nil) {
				lits := nth(5, fr)
				return xaGtypRwEffCont(
					func() any { if (lits == nil) { return []any{nth(1, fr), nth(2, fr), reverse(ndone)} }; return []any{nth(1, fr), nth(2, fr), reverse(ndone), lits} }(),
					fneff,
					emap,
					mode,
					rem,
				)
			} else {
				return xaGtypRwEffEval(
					alHead(todo),
					fneff,
					emap,
					mode,
					alCons([]any{4, nth(1, fr), nth(2, fr), ndone, alTail(todo), nth(5, fr)}, rem),
				)
			}
		}
	}
}

// Applies `xa-gtyp-rw-eff-eval` to every type in `pts`.
func xaGtypRwEffList(pts any, fneff any, emap any, mode any, acc any) any {
	if (pts == nil) {
		return reverse(acc)
	} else {
		return xaGtypRwEffList(
			alTail(pts),
			fneff,
			emap,
			mode,
			alCons(xaGtypRwEffEval(alHead(pts), fneff, emap, mode, nil), acc),
		)
	}
}

// Merges an actual effect `aef` (or `'dyn` when `nil`) into `emap` for each effect variable in `pevs` belonging to
// `fneff`. A non-nil `invp` marks an INVARIANT occurrence (the effect argument of a nominal type such as `(Sink !e)`),
// where a second, different actual effect is a type error rather than a bitwise union: `(Sink !pure)` and `(Sink !io)`
// are unrelated types, so one `!e` can never stand for both.
func xaGtypBindEffEvarsK(pevs any, aef any, fneff any, emap any, invp any) any {
	if (pevs == nil) {
		return emap
	} else {
		ev := alHead(pevs)
		if (stringp(ev) && alTruthy(xaStrInListP(ev, fneff))) {
			hit := xaAvlGet(ev, emap)
			_ic := xaGtypChkEffInvariant(ev, hit, aef, invp)
			nval := func() any {
				if ((!(hit == nil)) && alEq(alTail(hit), alSym("ndyn"))) {
					return alSym("ndyn")
				} else if (aef == nil) {
					return alSym("dyn")
				} else if (hit == nil) {
					return aef
				} else if alEq(alTail(hit), alSym("dyn")) {
					return alSym("dyn")
				} else {
					return []any{
						"eff",
						(nth(1, alTail(hit)) | nth(1, aef)),
						xaFncapUnionCaps(nth(2, aef), nth(2, alTail(hit))),
					}
				}
			}()
			return xaGtypBindEffEvarsK(alTail(pevs), aef, fneff, xaAvlPut(ev, nval, emap), invp)
		} else {
			return xaGtypBindEffEvarsK(alTail(pevs), aef, fneff, emap, invp)
		}
	}
}

// Rejects a second, different effect bound to the same effect variable at an invariant occurrence, comparing
// effect sets order-insensitively and rejecting a definite non-!dyn effect paired with an unknown/dynamic one.
func xaGtypChkEffInvariant(ev any, hit any, aef any, invp any) any {
	if ((invp == nil) || (hit == nil) || (aef == nil)) {
		return true
	} else if (alEq(alTail(hit), alSym("dyn")) || alEq(alTail(hit), alSym("ndyn"))) {
		if alTruthy(xaGtypEffDefiniteP(aef)) {
			panic(alCat("Type error: effect argument !", alCat(ev, alCat(" of an invariant type is bound to both !dyn and ", xaGtypFmtEff(aef)))))
		} else {
			return true
		}
	} else if (xaGtypEffEqP(alTail(hit), aef) == nil) {
		panic(alCat("Type error: effect argument !", alCat(ev, alCat(" of an invariant type is bound to both ", alCat(xaGtypFmtEff(alTail(hit)), alCat(" and ", xaGtypFmtEff(aef)))))))
	} else {
		return true
	}
}

// Marks each effect variable of `fneff` in `evs` as `'ndyn` in invariant map `imap`, rejecting a conflict with an
// already-pinned definite non-!dyn invariant effect.
func xaGtypBindEffInvUnk(evs any, fneff any, imap any) any {
	if (evs == nil) {
		return imap
	} else {
		ev := alHead(evs)
		if (stringp(ev) && alTruthy(xaStrInListP(ev, fneff))) {
			hit := xaAvlGet(ev, imap)
			if ((!(hit == nil)) && pairp(alTail(hit)) && alTruthy(xaGtypEffDefiniteP(alTail(hit)))) {
				panic(alCat("Type error: effect argument !", alCat(ev, alCat(" of an invariant type is bound to both ", alCat(xaGtypFmtEff(alTail(hit)), " and !dyn")))))
			} else {
				return xaGtypBindEffInvUnk(alTail(evs), fneff, xaAvlPut(ev, alSym("ndyn"), imap))
			}
		} else {
			return xaGtypBindEffInvUnk(alTail(evs), fneff, imap)
		}
	}
}

// Covariant binding of effect variables, used where a wider effect still accepts a narrower actual one
// (a callback parameter's own `(fn ... !e)` annotation).
func xaGtypBindEffEvars(pevs any, aef any, fneff any, emap any) any {
	return xaGtypBindEffEvarsK(pevs, aef, fneff, emap, nil)
}

// Pushes parallel `(param-type . actual-type)` pairs onto a worklist `stk`.
func xaGtypPushTypePairs(ps any, as any, stk any) any {
	if ((ps == nil) || (as == nil)) {
		return stk
	} else {
		return xaGtypPushTypePairs(alTail(ps), alTail(as), alCons(alCons(alHead(ps), alHead(as)), stk))
	}
}

// Pushes parallel `(list param-type actual-type invp)` items onto the effect-binding worklist `stk`.
func xaGtypPushEffPairs(ps any, as any, invp any, stk any) any {
	if ((ps == nil) || (as == nil)) {
		return stk
	} else {
		return xaGtypPushEffPairs(
			alTail(ps),
			alTail(as),
			invp,
			alCons([]any{alHead(ps), alHead(as), invp}, stk),
		)
	}
}

// Pushes `(list pt at_i invp)` for every actual type in `ats` onto `stk`.
func xaGtypPushEffOneToAll(pt any, ats any, invp any, stk any) any {
	if (ats == nil) {
		return stk
	} else {
		return xaGtypPushEffOneToAll(pt, alTail(ats), invp, alCons([]any{pt, alHead(ats), invp}, stk))
	}
}

// Pushes `(list pt_i at invp)` for every parameter type in `pts` onto `stk`.
func xaGtypPushEffAllToOne(pts any, at any, invp any, stk any) any {
	if (pts == nil) {
		return stk
	} else {
		return xaGtypPushEffAllToOne(alTail(pts), at, invp, alCons([]any{alHead(pts), at, invp}, stk))
	}
}

// Tests whether a union member has the same head shape as the actual argument type, so only the member
// that can really be instantiated at this call site contributes effect bindings.
func xaGtypEffOrShapeP(m any, at any) any {
	return (pairp(m) && pairp(at) && alEqual(alHead(m), alHead(at)))
}

// Pushes the shape-matching members of a closed union onto the effect-binding worklist, carrying `invp`
// so a union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still binds `!e` from the actual argument.
func xaGtypPushEffOr(ms any, at any, invp any, stk any) any {
	if (ms == nil) {
		return stk
	} else if alTruthy(xaGtypEffOrShapeP(alHead(ms), at)) {
		return xaGtypPushEffOr(alTail(ms), at, invp, alCons([]any{alHead(ms), at, invp}, stk))
	} else {
		return xaGtypPushEffOr(alTail(ms), at, invp, stk)
	}
}

// Pushes the shape-matching cross product of a union parameter's members and a union ACTUAL's members, so
// `(or (Router !e) i64)` still binds `!e` when the argument is itself the union `(or (Router !io) i64)`.
func xaGtypPushEffOrOrs(ms any, ats any, invp any, stk any) any {
	if (ats == nil) {
		return stk
	} else {
		return xaGtypPushEffOrOrs(ms, alTail(ats), invp, xaGtypPushEffOr(ms, alHead(ats), invp, stk))
	}
}

// Element terms an actual vector-like type offers to one parameter element position: `(vec T)` and
// `(vec T N)` offer their element, a heterogeneous or tuple term offers each slot, so a cross-tag
// coercion (`(vec (fn ... !e))` from `(vec (fn ... !io) 2)`) never drops the effect binding.
func xaGtypEffVecElems(at any) any {
	if (pairp(at) == nil) {
		return nil
	} else if alEqual(alHead(at), "vn") {
		return []any{nth(2, at)}
	} else if (alEqual(alHead(at), "g") && alTruthy(xaStrIn(nth(1, at), "vec", "tuple", "list", "pvec"))) {
		return nth(2, at)
	} else if (alEqual(alHead(at), "h") && alTruthy(xaStrIn(nth(1, at), "vec", "list"))) {
		return nth(2, at)
	} else {
		return nil
	}
}

// Tests whether a parameter type tag names a sequence container whose single element position accepts
// every slot of a differently tagged actual sequence (`(list T)` from a `(pair A B)`, `(vec T)` from a tuple).
func xaGtypEffSeqTagP(nm any) any {
	return xaStrIn(nm, "vec", "list", "pvec", "tuple")
}

// Marks every effect variable of `fneff` in `evs` as bound to an UNKNOWN effect `val` (`'dyn` or `'ndyn`, see
// `xa-gtyp-subst-eff-vars-loop`); `'ndyn` absorbs every other binding and `'dyn` absorbs all but `'ndyn`.
func xaGtypBindEffMark(evs any, fneff any, emap any, val any) any {
	if (evs == nil) {
		return emap
	} else {
		ev := alHead(evs)
		if (stringp(ev) && alTruthy(xaStrInListP(ev, fneff))) {
			hit := xaAvlGet(ev, emap)
			return xaGtypBindEffMark(
				alTail(evs),
				fneff,
				func() any { if ((!(hit == nil)) && alEq(alTail(hit), alSym("ndyn"))) { return emap }; return xaAvlPut(ev, val, emap) }(),
				val,
			)
		} else {
			return xaGtypBindEffMark(alTail(evs), fneff, emap, val)
		}
	}
}

// Tags every type in `pts` with invariant flag `invp`, prepending `(cons ty invp)` items onto `acc`.
func xaGtypTagInvList(pts any, invp any, acc any) any {
	if (pairp(pts) == nil) {
		return acc
	} else {
		return xaGtypTagInvList(alTail(pts), invp, alCons(alCons(alHead(pts), invp), acc))
	}
}

// Tags each type argument of a `("g"/"m" name args)` term with per-position invariance (`'strict` and `'contra`
// force `t`), prepending `(cons arg ninv)` items onto `acc`.
func xaGtypTagInvG(name any, mode any, args any, invp any, idx any, subst any, acc any) any {
	if (pairp(args) == nil) {
		return acc
	} else {
		m := xaGtypInvModeAt(name, mode, idx, subst)
		ninv := alOr(invp, func() any { return (alEq(m, alSym("strict")) || alEq(m, alSym("contra"))) })
		return xaGtypTagInvG(
			name,
			mode,
			alTail(args),
			invp,
			(idx + 1),
			subst,
			alCons(alCons(alHead(args), ninv), acc),
		)
	}
}

// Pushes paired `("g"/"m" name args)` parameter and actual types onto `xa-gtyp-bind-eff-work`'s worklist using
// each argument position's computed variance (`'strict` and `'contra` force `ninv = t`).
func xaGtypPushEffGPairs(name any, mode any, pts any, ats any, invp any, idx any, subst any, acc any) any {
	if ((pairp(pts) == nil) || (pairp(ats) == nil)) {
		return acc
	} else {
		m := xaGtypInvModeAt(name, mode, idx, subst)
		ninv := func() any {
			if ((invp == nil) && alTruthy(xaGtypEffCovAtP(name, idx, subst))) {
				return alSym("cov")
			} else if (alTruthy(invp) || alEq(m, alSym("strict")) || alEq(m, alSym("contra"))) {
				return true
			} else {
				return nil
			}
		}()
		return xaGtypPushEffGPairs(
			name,
			mode,
			alTail(pts),
			alTail(ats),
			invp,
			(idx + 1),
			subst,
			alCons([]any{alHead(pts), alHead(ats), ninv}, acc),
		)
	}
}

// Splits the effect variables a worklist of `(type . invp)` items mentions into `(fnevs . nomevs)`:
// covariant callback effect slots go to `fnevs`, while nominal effect arguments (`!e` of `(Router !e)`),
// function parameter types, and anything nested inside an invariant (`'strict`) or contravariant (`'contra`)
// container/nominal position go to `nomevs`.
func xaGtypTypeEvarsSplit(stk any, fnevs any, nomevs any, subst any) any {
	if (stk == nil) {
		return alCons(fnevs, nomevs)
	} else {
		it := alHead(stk)
		t0 := alHead(it)
		invp := alTail(it)
		rem := alTail(stk)
		if (pairp(t0) == nil) {
			return xaGtypTypeEvarsSplit(rem, fnevs, nomevs, subst)
		} else if alEqual(alHead(t0), "eff") {
			return xaGtypTypeEvarsSplit(rem, fnevs, xaFncapUnionCaps(nth(2, t0), nomevs), subst)
		} else if alEqual(alHead(t0), "fn") {
			ef := xaGtypFnEff(t0)
			r1 := alCons(alCons(nth(2, t0), invp), xaGtypTagInvList(nth(1, t0), true, rem))
			if alTruthy(invp) {
				return xaGtypTypeEvarsSplit(
					r1,
					fnevs,
					func() any { if pairp(ef) { return xaFncapUnionCaps(nth(2, ef), nomevs) }; return nomevs }(),
					subst,
				)
			} else {
				return xaGtypTypeEvarsSplit(
					r1,
					func() any { if pairp(ef) { return xaFncapUnionCaps(nth(2, ef), fnevs) }; return fnevs }(),
					nomevs,
					subst,
				)
			}
		} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
			lits := xaNthSafe(3, t0)
			nm := nth(1, t0)
			return xaGtypTypeEvarsSplit(
				xaGtypTagInvG(
					nm,
					xaGtypInvMode(nm),
					nth(2, t0),
					invp,
					0,
					subst,
					func() any { if pairp(lits) { return xaGtypTagInvList(lits, invp, rem) }; return rem }(),
				),
				fnevs,
				nomevs,
				subst,
			)
		} else if alEqual(alHead(t0), "h") {
			lits := xaNthSafe(2, t0)
			return xaGtypTypeEvarsSplit(
				func() any { if pairp(lits) { return xaGtypTagInvList(lits, invp, rem) }; return rem }(),
				fnevs,
				nomevs,
				subst,
			)
		} else if (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values")) {
			return xaGtypTypeEvarsSplit(xaGtypTagInvList(nth(1, t0), invp, rem), fnevs, nomevs, subst)
		} else if alEqual(alHead(t0), "?") {
			return xaGtypTypeEvarsSplit(alCons(alCons(nth(1, t0), invp), rem), fnevs, nomevs, subst)
		} else if alEqual(alHead(t0), "u") {
			return xaGtypTypeEvarsSplit(
				alCons(alCons(nth(1, t0), invp), alCons(alCons(nth(2, t0), invp), rem)),
				fnevs,
				nomevs,
				subst,
			)
		} else if alEqual(alHead(t0), "vn") {
			return xaGtypTypeEvarsSplit(alCons(alCons(nth(2, t0), invp), rem), fnevs, nomevs, subst)
		} else {
			return xaGtypTypeEvarsSplit(rem, fnevs, nomevs, subst)
		}
	}
}

// Binds every effect variable of `fneff` mentioned in `pts` (under invariant flag `invp` and substitution `subst`)
// to an unknown effect, updating `(emap . imap)`: covariant slots mark `'dyn` in `emap`, nominal/invariant/
// contravariant slots mark `'ndyn` in `imap`.
func xaGtypBindEffUnknownPair(pts any, invp any, fneff any, subst any, emap any, imap any) any {
	sp := xaGtypTypeEvarsSplit(xaGtypTagInvList(pts, invp, nil), nil, nil, subst)
	return alCons(xaGtypBindEffMark(alHead(sp), fneff, emap, alSym("dyn")), xaGtypBindEffInvUnk(alTail(sp), fneff, imap))
}

// Reconciles invariant (`imap`) and covariant (`emap`) effect bindings for every callee effect parameter:
// each invariant binding pins the parameter's exact effect, and any covariant binding must be a sub-effect of it.
func xaGtypReconcileEffMaps(fneff any, emap any, imap any) any {
	if (fneff == nil) {
		return emap
	} else {
		ev := alHead(fneff)
		ihit := xaAvlGet(ev, imap)
		chit := xaAvlGet(ev, emap)
		if (ihit == nil) {
			return xaGtypReconcileEffMaps(alTail(fneff), emap, imap)
		} else if (alEq(alTail(ihit), alSym("ndyn")) || alEq(alTail(ihit), alSym("dyn"))) {
			nval := func() any { if (alEq(alTail(ihit), alSym("ndyn")) || ((!(chit == nil)) && alEq(alTail(chit), alSym("ndyn")))) { return alSym("ndyn") }; return alSym("dyn") }()
			return xaGtypReconcileEffMaps(alTail(fneff), xaAvlPut(ev, nval, emap), imap)
		} else if (chit == nil) {
			return xaGtypReconcileEffMaps(alTail(fneff), xaAvlPut(ev, alTail(ihit), emap), imap)
		} else if (alEq(alTail(chit), alSym("dyn")) || alEq(alTail(chit), alSym("ndyn"))) {
			if alTruthy(xaGtypEffDefiniteP(alTail(ihit))) {
				panic(alCat("Type error: effect argument !", alCat(ev, alCat(" of an invariant type is bound to both ", alCat(xaGtypFmtEff(alTail(ihit)), " and !dyn")))))
			} else {
				return xaGtypReconcileEffMaps(alTail(fneff), xaAvlPut(ev, alTail(ihit), emap), imap)
			}
		} else if alTruthy(xaGtypEffSubP(alTail(chit), alTail(ihit))) {
			return xaGtypReconcileEffMaps(alTail(fneff), xaAvlPut(ev, alTail(ihit), emap), imap)
		} else {
			panic(alCat("Type error: effect argument !", alCat(ev, alCat(" of an invariant type is bound to both ", alCat(xaGtypFmtEff(alTail(ihit)), alCat(" and ", xaGtypFmtEff(alTail(chit))))))))
		}
	}
}

// Effect variables of `fneff` that no raw parameter type in `rawps` mentions: only the return type publishes
// them, so no argument can bind them.
func xaGtypRetOnlyEvars(rawps any, fneff any) any {
	if (fneff == nil) {
		return nil
	} else {
		return xaGtypEvarsMinus(fneff, xaFncapRawtEvars(rawps, nil), nil)
	}
}

// The `("eff" mask nil)` record of `fn`'s own inferred capabilities when it has return-only effect variables
// and some capability, else nil. Every callable `fn`'s body builds into its result is charged to `fn`, so those
// capabilities bound what a callback typed with such a variable can do; a function with none keeps the variable
// polymorphic, as the phantom effect argument of a generated constructor (`make-Phantom`) needs.
func xaGtypRetOnlyEff(fn any, rawps any, fneff any, st0 any) any {
	if (xaGtypRetOnlyEvars(rawps, fneff) == nil) {
		return nil
	} else {
		ce := xaGtypFnCapEff(fn, st0)
		m := func() any { if pairp(ce) { return nth(1, ce) }; return 0 }()
		if (numberp(m) && (!(alEqual(m, 0)))) {
			return []any{"eff", m, nil}
		} else {
			return nil
		}
	}
}

// Binds each effect variable of `evs` the call left unbound in `emap` to `eff`.
func xaGtypBindRoLoop(evs any, eff any, emap any) any {
	if (evs == nil) {
		return emap
	} else if (!(xaAvlGet(alHead(evs), emap) == nil)) {
		return xaGtypBindRoLoop(alTail(evs), eff, emap)
	} else {
		return xaGtypBindRoLoop(alTail(evs), eff, xaAvlPut(alHead(evs), eff, emap))
	}
}

// Binds the return-only effect variables of a call to `hn` to `hn`'s own capabilities (`xa-gtyp-ret-only-eff`),
// so `(specs ls)` of `(def (specs !e) ((ls (list i64))) -> (list (ChildSpec sym sym !e)) (!io !actors !e) ...)`
// reads back as `(list (ChildSpec sym sym (!io !actors)))`, never as a polymorphic result passing for `!pure`.
func xaGtypBindRetOnly(hn any, rawps any, fneff any, st0 any, emap any) any {
	eff := xaGtypRetOnlyEff(hn, rawps, fneff, st0)
	if (eff == nil) {
		return emap
	} else {
		return xaGtypBindRoLoop(xaGtypRetOnlyEvars(rawps, fneff), eff, emap)
	}
}

// Extends the skolem type map of `fn`'s body check so each return-only effect variable reads as `fn`'s own
// capabilities (`xa-gtyp-ret-only-eff`), exactly what every call site binds it to.
func xaGtypRetOnlyTmap(fn any, rawps any, st0 any, tmap any) any {
	fneff := func() any { if (st0 == nil) { return nil }; return xaSbGetVal(alCat(" ?gfneff:", fn), st0) }()
	eff := xaGtypRetOnlyEff(fn, rawps, fneff, st0)
	if (eff == nil) {
		return tmap
	} else {
		return xaGtypRoTmapLoop(xaGtypRetOnlyEvars(rawps, fneff), eff, tmap)
	}
}

// Maps the effect token `!ev` of each `ev` in `evs` to `eff` in `tmap`.
func xaGtypRoTmapLoop(evs any, eff any, tmap any) any {
	if (evs == nil) {
		return tmap
	} else {
		return xaGtypRoTmapLoop(alTail(evs), eff, xaAvlPut(alCat("!", alHead(evs)), eff, tmap))
	}
}

// True when actual type `at` says nothing about the effects the structured parameter type `pt` carries: gradual
// `any`, an unbound unification variable, the heterogeneous-slot marker, a heterogeneous literal that records no
// element types, or a bare container name standing for any instance of `pt`. A `(Router !e)` parameter met by
// such an argument cannot bind `!e`; leaving it unbound would charge nothing for the callbacks inside.
func xaGtypEffAtUnknownP(pt any, at any) any {
	if (at == nil) {
		return true
	} else if alEqual(at, "__het__") {
		return true
	} else if stringp(at) {
		return alAnd(
			(alEqual(alHead(pt), "g") || alEqual(alHead(pt), "m")),
			func() any {
				return xaGtypGradualCompatP(pt, at)
			},
		)
	} else if alEqual(alHead(at), "uv") {
		return true
	} else if alEqual(alHead(at), "h") {
		return (xaGtypHetElems(at) == nil)
	} else {
		return nil
	}
}

// Explicit-worklist matcher binding callee effect parameters `fneff` from instantiated param types and actual arg
// types. Each worklist entry carries `(list pt at invp)` so nominal effect arguments and types nested inside a
// strict invariant container (`(pid M)`) pin exact bindings in `imap`, while covariant callback occurrences collect
// lower bounds in `emap` checked as sub-effects by `xa-gtyp-reconcile-eff-maps`.
func xaGtypBindEffWork(stk any, fneff any, subst any, emap any, imap any) any {
	if (stk == nil) {
		return xaGtypReconcileEffMaps(fneff, emap, imap)
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		pt := nth(0, it)
		at := xaGtypDeref(nth(1, it), subst)
		invp := nth(2, it)
		if ((pt == nil) || (pairp(pt) == nil) || alEqual(at, "nil") || alEqual(at, "__err__")) {
			return xaGtypBindEffWork(rem, fneff, subst, emap, imap)
		} else {
			tg := alHead(pt)
			if ((xaStrIn(tg, "eff", "fn", "?", "or") == nil) && alTruthy(xaGtypEffAtUnknownP(pt, at))) {
				res := xaGtypBindEffUnknownPair([]any{pt}, invp, fneff, subst, emap, imap)
				return xaGtypBindEffWork(rem, fneff, subst, alHead(res), alTail(res))
			} else if (pairp(at) && alEqual(alHead(at), "u")) {
				return xaGtypBindEffWork(
					alCons([]any{pt, nth(1, at), invp}, alCons([]any{pt, nth(2, at), invp}, rem)),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if ((!(alEqual(tg, "or"))) && alTruthy(xaGtypOrP(at))) {
				return xaGtypBindEffWork(xaGtypPushEffOneToAll(pt, nth(1, at), invp, rem), fneff, subst, emap, imap)
			} else if ((!(alEqual(tg, "?"))) && pairp(at) && alEqual(alHead(at), "?")) {
				return xaGtypBindEffWork(alCons([]any{pt, nth(1, at), invp}, rem), fneff, subst, emap, imap)
			} else if alEqual(tg, "fn") {
				pef := xaGtypFnEff(pt)
				atfn := (pairp(at) && alEqual(alHead(at), "fn"))
				aef0 := func() any { if alTruthy(atfn) { return xaGtypFnEff(at) }; return nil }()
				aef := func() any { if (pairp(aef0) && alTruthy(xaGtypEvarsHasEuvP(nth(2, aef0)))) { return nil }; return aef0 }()
				hasp := alAnd((!(pef == nil)), func() any { return xaGtypEvarsAnyInP(nth(2, pef), fneff) })
				emap1 := func() any { if ((invp == nil) && alTruthy(hasp)) { return xaGtypBindEffEvars(nth(2, pef), aef, fneff, emap) }; return emap }()
				imap1 := func() any { if ((!(invp == nil)) && alTruthy(hasp)) { return func() any { if (!(aef == nil)) { return xaGtypBindEffEvarsK(nth(2, pef), aef, fneff, imap, true) }; return xaGtypBindEffInvUnk(nth(2, pef), fneff, imap) }() }; return imap }()
				if alTruthy(atfn) {
					return xaGtypBindEffWork(
						xaGtypPushEffPairs(
							nth(1, pt),
							nth(1, at),
							true,
							alCons([]any{nth(2, pt), nth(2, at), invp}, rem),
						),
						fneff,
						subst,
						emap1,
						imap1,
					)
				} else {
					r1 := xaGtypBindEffUnknownPair([]any{nth(2, pt)}, invp, fneff, subst, emap1, imap1)
					r2 := xaGtypBindEffUnknownPair(nth(1, pt), true, fneff, subst, alHead(r1), alTail(r1))
					return xaGtypBindEffWork(rem, fneff, subst, alHead(r2), alTail(r2))
				}
			} else if alEqual(tg, "?") {
				if (pairp(at) && alEqual(alHead(at), "?")) {
					return xaGtypBindEffWork(alCons([]any{nth(1, pt), nth(1, at), invp}, rem), fneff, subst, emap, imap)
				} else if alEqual(at, "nil") {
					return xaGtypBindEffWork(rem, fneff, subst, emap, imap)
				} else {
					return xaGtypBindEffWork(alCons([]any{nth(1, pt), at, invp}, rem), fneff, subst, emap, imap)
				}
			} else if ((alEqual(tg, "g") || alEqual(tg, "m")) &&
				pairp(at) &&
				(alEqual(alHead(at), "g") || alEqual(alHead(at), "m")) &&
				alEqual(nth(1, pt), nth(1, at))) {
				return xaGtypBindEffWork(
					xaGtypPushEffGPairs(
						nth(1, pt),
						xaGtypInvMode(nth(1, pt)),
						nth(2, pt),
						nth(2, at),
						invp,
						0,
						subst,
						rem,
					),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if (alEqual(tg, "g") &&
				alEqual(nth(1, pt), "pair") &&
				alEqual(xaListLen(nth(2, pt)), 2) &&
				pairp(at) &&
				(alEqual(alHead(at), "g") || alEqual(alHead(at), "h")) &&
				alEqual(nth(1, at), "list") &&
				pairp(nth(2, at))) {
				return xaGtypBindEffWork(
					alCons([]any{nth(0, nth(2, pt)), alHead(nth(2, at)), invp}, alCons([]any{nth(1, nth(2, pt)), at, invp}, rem)),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if (alEqual(tg, "g") &&
				alEqual(nth(1, pt), "list") &&
				alEqual(xaListLen(nth(2, pt)), 1) &&
				pairp(at) &&
				alEqual(alHead(at), "g") &&
				alEqual(nth(1, at), "pair") &&
				alEqual(xaListLen(nth(2, at)), 2)) {
				return xaGtypBindEffWork(
					alCons([]any{alHead(nth(2, pt)), nth(0, nth(2, at)), invp}, alCons([]any{pt, nth(1, nth(2, at)), invp}, rem)),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if (alEqual(tg, "g") &&
				alEqual(nth(1, pt), "tuple") &&
				pairp(nth(2, pt)) &&
				pairp(xaGtypEffVecElems(at))) {
				es := xaGtypEffVecElems(at)
				return xaGtypBindEffWork(
					func() any { if alEqual(xaListLen(es), xaListLen(nth(2, pt))) { return xaGtypPushEffPairs(nth(2, pt), es, invp, rem) }; return xaGtypPushEffAllToOne(nth(2, pt), alHead(es), invp, rem) }(),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if (alEqual(tg, "g") &&
				alTruthy(xaGtypEffSeqTagP(nth(1, pt))) &&
				alEqual(xaListLen(nth(2, pt)), 1) &&
				pairp(xaGtypEffVecElems(at))) {
				return xaGtypBindEffWork(
					xaGtypPushEffOneToAll(alHead(nth(2, pt)), xaGtypEffVecElems(at), invp, rem),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if alEqual(tg, "or") {
				ats := func() any { if (pairp(at) && alEqual(alHead(at), "or")) { return nth(1, at) }; return []any{at} }()
				sel := xaGtypPushEffOrOrs(nth(1, pt), ats, invp, nil)
				return xaGtypBindEffWork(
					xaRevPrepend(
						func() any { if (sel == nil) { return xaGtypPushEffAllToOne(nth(1, pt), at, invp, nil) }; return sel }(),
						rem,
					),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if (alEqual(tg, "values") && pairp(at) && alEqual(alHead(at), "values")) {
				return xaGtypBindEffWork(
					xaGtypPushEffPairs(nth(1, pt), nth(1, at), invp, rem),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if alEqual(tg, "vn") {
				es := xaGtypEffVecElems(at)
				return xaGtypBindEffWork(
					func() any { if (es == nil) { return rem }; return xaGtypPushEffOneToAll(nth(2, pt), es, invp, rem) }(),
					fneff,
					subst,
					emap,
					imap,
				)
			} else if (alEqual(tg, "eff") && alEq(invp, alSym("cov"))) {
				defp := (pairp(at) && alEqual(alHead(at), "eff") && (xaGtypEvarsHasEuvP(nth(2, at)) == nil))
				inp := xaGtypEvarsAnyInP(nth(2, pt), fneff)
				return xaGtypBindEffWork(
					rem,
					fneff,
					subst,
					func() any { if (alTruthy(defp) && alTruthy(inp)) { return xaGtypBindEffEvars(nth(2, pt), at, fneff, emap) }; return emap }(),
					func() any {
						if ((at == nil) || (inp == nil)) {
							return imap
						} else if alTruthy(defp) {
							return imap
						} else {
							return xaGtypBindEffInvUnk(nth(2, pt), fneff, imap)
						}
					}(),
				)
			} else if alEqual(tg, "eff") {
				return xaGtypBindEffWork(
					rem,
					fneff,
					subst,
					emap,
					func() any {
						if ((at == nil) || (xaGtypEvarsAnyInP(nth(2, pt), fneff) == nil)) {
							return imap
						} else if (pairp(at) && alEqual(alHead(at), "eff") && (xaGtypEvarsHasEuvP(nth(2, at)) == nil)) {
							return xaGtypBindEffEvarsK(nth(2, pt), at, fneff, imap, true)
						} else {
							return xaGtypBindEffInvUnk(nth(2, pt), fneff, imap)
						}
					}(),
				)
			} else {
				res := xaGtypBindEffUnknownPair([]any{pt}, invp, fneff, subst, emap, imap)
				return xaGtypBindEffWork(rem, fneff, subst, alHead(res), alTail(res))
			}
		}
	}
}

// Instantiates rigid effect parameters `fneff` inside instantiated callee parameter types `iptypes` at a call site.
func xaGtypInstEffPtypes(pts any, fneff any, acc any) any {
	return xaGtypRwEffList(pts, fneff, nil, alSym("inst"), acc)
}

// Unwraps an optional `("p" min_gid inner)` poly-scheme wrapper when inspecting local function types.
func xaGtypUnwrapPoly(vt any) any {
	if (pairp(vt) && alEqual(alHead(vt), "p")) {
		return nth(2, vt)
	} else {
		return vt
	}
}

// Analyzes a callable argument executed by a higher-order form (`xa-try`, `spawn`, `pmap*`, `pfold`, `__xa_future`,
// `__xa_par_run`, `funcall`/`apply`, or an effect-polymorphic callee) inside a lambda body, returning
// `(list nstk nmask nevs)` or `nil` when the callee is dynamic/unknown (an `extern-c` name is never a builtin).
func xaGtypLamEffHoArg(targ any, shad any, env any, state any, subst any, rem any, mask any, evs any) any {
	if alTruthy(xaFncapIsInlineLamP(targ)) {
		lh := xaParseLambdaHdr(alTail(targ))
		nshad := xaSymSetAddList(nth(1, lh), shad)
		return []any{xaPushExprsWith(nshad, rem, nth(4, lh)), mask, evs}
	} else if symbolp(targ) {
		tn := alStr(targ)
		if alTruthy(xaSbHasP(tn, shad)) {
			return nil
		} else if (!(xaAvlGet(tn, alHead(env)) == nil)) {
			vt := xaGtypDeref(xaGtypUnwrapPoly(alTail(xaAvlGet(tn, alHead(env)))), subst)
			if (pairp(vt) && alEqual(alHead(vt), "fn") && (!(xaGtypFnEff(vt) == nil))) {
				ve := xaGtypFnEff(vt)
				if alTruthy(xaGtypEvarsHasEuvP(nth(2, ve))) {
					return nil
				} else {
					return []any{rem, (mask | nth(1, ve)), xaFncapUnionCaps(nth(2, ve), evs)}
				}
			} else {
				return nil
			}
		} else if alTruthy(xaSbHasP(tn, alVecRef(state, 1))) {
			if ((!(xaSbGetVal(alCat(" ?fneffdecl:", tn), alVecRef(state, 3)) == nil)) ||
				(!(xaFncapCalleeEffParams(tn, alVecRef(state, 3)) == nil))) {
				return nil
			} else {
				fe := xaGtypFnCapEff(tn, alVecRef(state, 3))
				if (fe == nil) {
					return nil
				} else {
					return []any{rem, (mask | nth(1, fe)), evs}
				}
			}
		} else if ((xaExternCP(tn, alVecRef(state, 3)) == nil) && (!(xaBuiltinInfo(xaBiName(tn)) == nil))) {
			bn := xaBiName(tn)
			thk := xaFncapHoKind(bn)
			if (!(thk == nil)) {
				return nil
			} else {
				rc := xaOpRequiredCap(bn)
				return []any{
					rem,
					func() any { if (rc == nil) { return mask }; return (mask | xaCapOneMask(rc)) }(),
					evs,
				}
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Explicit-stack predicate testing whether a raw type mentions an effect var in `efdecl`, either on a nested
// `(fn ... eff)` annotation or as the effect ARGUMENT of an effect-parameterized nominal type (`(Router !e)`);
// missing the second form made every lambda that captures such a value look dynamic-effect.
func xaGtypRawtHasEvarP(stk any, efdecl any) any {
	if (stk == nil) {
		return nil
	} else {
		t0 := alHead(stk)
		rem := alTail(stk)
		if (pairp(t0) && alTruthy(xaProperListP(t0)) && symbolp(alHead(t0))) {
			hs := stringDowncase(alStr(alHead(t0)))
			as := alTail(t0)
			if (alEqual(hs, "fn") && alEqual(xaListLen(as), 3) && alTruthy(xaProperListP(nth(0, as)))) {
				pe := xaParseFnTypeEff(nth(2, as), nil, nil)
				if ((!(pe == nil)) && alTruthy(xaFncapAnyInListP(nth(2, pe), efdecl))) {
					return true
				} else {
					return xaGtypRawtHasEvarP(alCons(nth(1, as), xaRevPrepend(nth(0, as), rem)), efdecl)
				}
			} else if (alEqual(hs, "fn") && alEqual(xaListLen(as), 2) && alTruthy(xaProperListP(nth(0, as)))) {
				return xaGtypRawtHasEvarP(alCons(nth(1, as), xaRevPrepend(nth(0, as), rem)), efdecl)
			} else if alTruthy(xaEffListTargP(t0)) {
				return xaGtypRawtHasEvarP(xaRevPrepend(t0, rem), efdecl)
			} else {
				return xaGtypRawtHasEvarP(xaRevPrepend(as, rem), efdecl)
			}
		} else {
			ev := xaEffTokenName(t0)
			if (stringp(ev) && alTruthy(xaStrInListP(ev, efdecl))) {
				return true
			} else {
				return xaGtypRawtHasEvarP(rem, efdecl)
			}
		}
	}
}

// Verifies that every declared effect variable in `efdecl` occurs somewhere inside callee raw parameter types `rawps`.
func xaGtypRawpsCoverEfdeclP(efdecl any, rawps any) any {
	if (efdecl == nil) {
		return true
	} else if alTruthy(xaGtypRawtHasEvarP(rawps, []any{alHead(efdecl)})) {
		return xaGtypRawpsCoverEfdeclP(alTail(efdecl), rawps)
	} else {
		return nil
	}
}

// Pushes `(rawp . elem)` pairs for every element of `xs` onto a poly-arg matching worklist `stk`.
func xaGtypLamEffPushOneToAll(rawp any, xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaGtypLamEffPushOneToAll(rawp, alTail(xs), alCons(alCons(rawp, alHead(xs)), stk))
	}
}

// Pushes all non-tail expressions of a non-empty `progn` onto `rem`, returning `(last-expr . new-rem)`.
func xaGtypLamEffPushProgn(xs any, shad any, rem any) any {
	if (alTail(xs) == nil) {
		return alCons(alHead(xs), rem)
	} else {
		return xaGtypLamEffPushProgn(alTail(xs), shad, alCons(alCons(alHead(xs), shad), rem))
	}
}

// Explicit-stack folder extracting `(mask . evs)` contributed to `efdecl` from `(raw-param-type . var-type)` pairs for
// local variables passed to top-level or nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-polymorphic params.
func xaGtypLamEffTyFold(stk any, efdecl any, subst any, mask any, evs any) any {
	if (stk == nil) {
		return alCons(mask, evs)
	} else {
		pr := alHead(stk)
		rem := alTail(stk)
		rawp := alHead(pr)
		vt := xaGtypDeref(xaGtypUnwrapPoly(alTail(pr)), subst)
		if (!(alTruthy(xaGtypRawtHasEvarP([]any{rawp}, efdecl)))) {
			return xaGtypLamEffTyFold(rem, efdecl, subst, mask, evs)
		} else if (pairp(vt) && alEqual(alHead(vt), "u")) {
			return xaGtypLamEffTyFold(
				alCons(alCons(rawp, nth(1, vt)), alCons(alCons(rawp, nth(2, vt)), rem)),
				efdecl,
				subst,
				mask,
				evs,
			)
		} else if ((!(xaEffTokenName(rawp) == nil)) || alTruthy(xaEffListTargP(rawp))) {
			if (pairp(vt) && alEqual(alHead(vt), "eff") && (xaGtypEvarsHasEuvP(nth(2, vt)) == nil)) {
				return xaGtypLamEffTyFold(rem, efdecl, subst, (mask | nth(1, vt)), xaFncapUnionCaps(nth(2, vt), evs))
			} else {
				return nil
			}
		} else if (!(pairp(rawp) && alTruthy(xaProperListP(rawp)) && symbolp(alHead(rawp)))) {
			return nil
		} else {
			hs0 := stringDowncase(alStr(alHead(rawp)))
			hs := func() any { if ((alLen(hs0) > 1) && alEqual(alAt(hs0, 0), 33)) { return alSub(hs0, 1, alLen(hs0)) }; return hs0 }()
			as := alTail(rawp)
			if (alEqual(hs, "fn") && alEqual(xaListLen(as), 3) && alTruthy(xaProperListP(nth(0, as)))) {
				if (!(pairp(vt) && alEqual(alHead(vt), "fn"))) {
					return nil
				} else {
					pe := xaParseFnTypeEff(nth(2, as), nil, nil)
					hasOut := alAnd((!(pe == nil)), func() any { return xaFncapAnyInListP(nth(2, pe), efdecl) })
					hasIn := xaGtypRawtHasEvarP(alCons(nth(1, as), nth(0, as)), efdecl)
					ve := xaGtypFnEff(vt)
					if (alTruthy(hasOut) && ((ve == nil) || alTruthy(xaGtypEvarsHasEuvP(nth(2, ve))))) {
						return nil
					} else {
						m1 := func() any { if alTruthy(hasOut) { return (mask | nth(1, ve)) }; return mask }()
						e1 := func() any { if alTruthy(hasOut) { return xaFncapUnionCaps(nth(2, ve), evs) }; return evs }()
						if alTruthy(hasIn) {
							if (!(alEqual(xaListLen(nth(0, as)), xaListLen(nth(1, vt))))) {
								return nil
							} else {
								return xaGtypLamEffTyFold(
									alCons(alCons(nth(1, as), nth(2, vt)), xaGtypPushTypePairs(nth(0, as), nth(1, vt), rem)),
									efdecl,
									subst,
									m1,
									e1,
								)
							}
						} else {
							return xaGtypLamEffTyFold(rem, efdecl, subst, m1, e1)
						}
					}
				}
			} else if (alEqual(hs, "fn") && alEqual(xaListLen(as), 2) && alTruthy(xaProperListP(nth(0, as)))) {
				if (pairp(vt) &&
					alEqual(alHead(vt), "fn") &&
					alEqual(xaListLen(nth(0, as)), xaListLen(nth(1, vt)))) {
					return xaGtypLamEffTyFold(
						alCons(alCons(nth(1, as), nth(2, vt)), xaGtypPushTypePairs(nth(0, as), nth(1, vt), rem)),
						efdecl,
						subst,
						mask,
						evs,
					)
				} else {
					return nil
				}
			} else if (alEqual(hs, "?") && alEqual(xaListLen(as), 1)) {
				if alEqual(vt, "nil") {
					return xaGtypLamEffTyFold(rem, efdecl, subst, mask, evs)
				} else if (pairp(vt) && alEqual(alHead(vt), "?")) {
					return xaGtypLamEffTyFold(alCons(alCons(alHead(as), nth(1, vt)), rem), efdecl, subst, mask, evs)
				} else {
					return xaGtypLamEffTyFold(alCons(alCons(alHead(as), vt), rem), efdecl, subst, mask, evs)
				}
			} else if (alEqual(hs, "list") && alEqual(xaListLen(as), 1) && alEqual(vt, "nil")) {
				return xaGtypLamEffTyFold(rem, efdecl, subst, mask, evs)
			} else if (alEqual(hs, "list") &&
				alEqual(xaListLen(as), 1) &&
				pairp(vt) &&
				alEqual(alHead(vt), "g") &&
				alEqual(nth(1, vt), "pair") &&
				alEqual(xaListLen(nth(2, vt)), 2)) {
				return xaGtypLamEffTyFold(
					alCons(alCons(alHead(as), nth(0, nth(2, vt))), alCons(alCons(rawp, nth(1, nth(2, vt))), rem)),
					efdecl,
					subst,
					mask,
					evs,
				)
			} else if (alEqual(hs, "vec") &&
				alEqual(xaListLen(as), 1) &&
				pairp(vt) &&
				alEqual(alHead(vt), "g") &&
				alEqual(nth(1, vt), "tuple")) {
				return xaGtypLamEffTyFold(
					xaGtypLamEffPushOneToAll(alHead(as), nth(2, vt), rem),
					efdecl,
					subst,
					mask,
					evs,
				)
			} else if (alEqual(hs, "tuple") &&
				pairp(vt) &&
				alEqual(alHead(vt), "g") &&
				alEqual(nth(1, vt), "vec") &&
				pairp(xaNthSafe(3, vt)) &&
				alEqual(xaListLen(nth(3, vt)), xaListLen(as))) {
				return xaGtypLamEffTyFold(xaGtypPushTypePairs(as, nth(3, vt), rem), efdecl, subst, mask, evs)
			} else if (pairp(vt) && alEqual(alHead(vt), "h") && pairp(xaNthSafe(2, vt))) {
				if (alEqual(hs, nth(1, vt)) && alEqual(xaListLen(as), 1)) {
					return xaGtypLamEffTyFold(
						xaGtypLamEffPushOneToAll(alHead(as), nth(2, vt), rem),
						efdecl,
						subst,
						mask,
						evs,
					)
				} else if (alEqual(hs, "tuple") &&
					alEqual(nth(1, vt), "vec") &&
					alEqual(xaListLen(as), xaListLen(nth(2, vt)))) {
					return xaGtypLamEffTyFold(xaGtypPushTypePairs(as, nth(2, vt), rem), efdecl, subst, mask, evs)
				} else {
					return nil
				}
			} else if (pairp(vt) &&
				(alEqual(alHead(vt), "g") || alEqual(alHead(vt), "m")) &&
				alEqual(nth(1, vt), hs) &&
				alEqual(xaListLen(nth(2, vt)), xaListLen(as))) {
				return xaGtypLamEffTyFold(xaGtypPushTypePairs(as, nth(2, vt), rem), efdecl, subst, mask, evs)
			} else {
				return nil
			}
		}
	}
}

// Explicit-stack worker matching call arguments against effect-polymorphic raw parameter types (including nested
// `(? (fn ... !e))`, `(list (fn ... !e))`, `(vec ...)`, `(pair ...)`, `(tuple ...)`, and typed local vars).
func xaGtypLamEffPolyWork(stk any, efdecl any, shad any, env any, state any, subst any, rem any, mask any, evs any) any {
	if (stk == nil) {
		return []any{rem, mask, evs}
	} else {
		pr := alHead(stk)
		srem := alTail(stk)
		rawp := alHead(pr)
		arg := alTail(pr)
		if (!(alTruthy(xaGtypRawtHasEvarP([]any{rawp}, efdecl)))) {
			return xaGtypLamEffPolyWork(
				srem,
				efdecl,
				shad,
				env,
				state,
				subst,
				alCons(alCons(arg, shad), rem),
				mask,
				evs,
			)
		} else if (pairp(arg) &&
			alTruthy(xaProperListP(arg)) &&
			symbolp(alHead(arg)) &&
			alEqual(alStr(alHead(arg)), "if") &&
			alEqual(xaListLen(alTail(arg)), 3)) {
			return xaGtypLamEffPolyWork(
				alCons(alCons(rawp, nth(2, arg)), alCons(alCons(rawp, nth(3, arg)), srem)),
				efdecl,
				shad,
				env,
				state,
				subst,
				alCons(alCons(nth(1, arg), shad), rem),
				mask,
				evs,
			)
		} else if (pairp(arg) &&
			alTruthy(xaProperListP(arg)) &&
			symbolp(alHead(arg)) &&
			alEqual(alStr(alHead(arg)), "progn") &&
			pairp(alTail(arg))) {
			pgr := xaGtypLamEffPushProgn(alTail(arg), shad, rem)
			return xaGtypLamEffPolyWork(
				alCons(alCons(rawp, alHead(pgr)), srem),
				efdecl,
				shad,
				env,
				state,
				subst,
				alTail(pgr),
				mask,
				evs,
			)
		} else if (!(pairp(rawp) && alTruthy(xaProperListP(rawp)) && symbolp(alHead(rawp)))) {
			return nil
		} else {
			hs0 := stringDowncase(alStr(alHead(rawp)))
			hs := func() any { if ((alLen(hs0) > 1) && alEqual(alAt(hs0, 0), 33)) { return alSub(hs0, 1, alLen(hs0)) }; return hs0 }()
			as := alTail(rawp)
			lhit := func() any { if (symbolp(arg) && (!(arg == nil)) && (xaSbHasP(alStr(arg), shad) == nil)) { return xaAvlGet(alStr(arg), alHead(env)) }; return nil }()
			if (alEqual(hs, "fn") && alEqual(xaListLen(as), 3) && alTruthy(xaProperListP(nth(0, as)))) {
				if alTruthy(xaGtypRawtHasEvarP(alCons(nth(1, as), nth(0, as)), efdecl)) {
					if (lhit == nil) {
						return nil
					} else {
						tr := xaGtypLamEffTyFold([]any{alCons(rawp, alTail(lhit))}, efdecl, subst, mask, evs)
						if (tr == nil) {
							return nil
						} else {
							return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, alHead(tr), alTail(tr))
						}
					}
				} else {
					r := xaGtypLamEffHoArg(arg, shad, env, state, subst, rem, mask, evs)
					if (r == nil) {
						return nil
					} else {
						return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, nth(0, r), nth(1, r), nth(2, r))
					}
				}
			} else if (alEqual(hs, "?") && alEqual(xaListLen(as), 1)) {
				if ((arg == nil) || alEqual(arg, []any{alSym("quote"), nil})) {
					return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, mask, evs)
				} else if (!(lhit == nil)) {
					tr := xaGtypLamEffTyFold([]any{alCons(rawp, alTail(lhit))}, efdecl, subst, mask, evs)
					if (tr == nil) {
						return nil
					} else {
						return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, alHead(tr), alTail(tr))
					}
				} else {
					return xaGtypLamEffPolyWork(
						alCons(alCons(alHead(as), arg), srem),
						efdecl,
						shad,
						env,
						state,
						subst,
						rem,
						mask,
						evs,
					)
				}
			} else if (alEqual(hs, "list") && alEqual(xaListLen(as), 1)) {
				if ((arg == nil) || alEqual(arg, []any{alSym("quote"), nil})) {
					return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, mask, evs)
				} else if (!(lhit == nil)) {
					tr := xaGtypLamEffTyFold([]any{alCons(rawp, alTail(lhit))}, efdecl, subst, mask, evs)
					if (tr == nil) {
						return nil
					} else {
						return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, alHead(tr), alTail(tr))
					}
				} else if (pairp(arg) && alTruthy(xaProperListP(arg)) && symbolp(alHead(arg))) {
					ahn := alStr(alHead(arg))
					abn := xaBiName(ahn)
					if (alTruthy(xaSbHasP(ahn, shad)) ||
						alTruthy(xaSbHasP(ahn, alVecRef(state, 1))) ||
						(!(xaAvlGet(ahn, alHead(env)) == nil)) ||
						alTruthy(xaExternCP(ahn, alVecRef(state, 3)))) {
						return nil
					} else if alEqual(abn, "list") {
						return xaGtypLamEffPolyWork(
							xaGtypLamEffPushOneToAll(alHead(as), alTail(arg), srem),
							efdecl,
							shad,
							env,
							state,
							subst,
							rem,
							mask,
							evs,
						)
					} else if (alEqual(abn, "cons") && alEqual(xaListLen(alTail(arg)), 2)) {
						return xaGtypLamEffPolyWork(
							alCons(alCons(alHead(as), nth(1, arg)), alCons(alCons(rawp, nth(2, arg)), srem)),
							efdecl,
							shad,
							env,
							state,
							subst,
							rem,
							mask,
							evs,
						)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else if (alEqual(hs, "vec") && alEqual(xaListLen(as), 1)) {
				if (!(lhit == nil)) {
					tr := xaGtypLamEffTyFold([]any{alCons(rawp, alTail(lhit))}, efdecl, subst, mask, evs)
					if (tr == nil) {
						return nil
					} else {
						return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, alHead(tr), alTail(tr))
					}
				} else if (pairp(arg) && alTruthy(xaProperListP(arg)) && symbolp(alHead(arg))) {
					ahn := alStr(alHead(arg))
					abn := xaBiName(ahn)
					if ((xaSbHasP(ahn, shad) == nil) &&
						(xaSbHasP(ahn, alVecRef(state, 1)) == nil) &&
						(xaAvlGet(ahn, alHead(env)) == nil) &&
						(xaExternCP(ahn, alVecRef(state, 3)) == nil) &&
						alEqual(abn, "vec")) {
						return xaGtypLamEffPolyWork(
							xaGtypLamEffPushOneToAll(alHead(as), alTail(arg), srem),
							efdecl,
							shad,
							env,
							state,
							subst,
							rem,
							mask,
							evs,
						)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else if (alEqual(hs, "pair") && alEqual(xaListLen(as), 2)) {
				if (!(lhit == nil)) {
					tr := xaGtypLamEffTyFold([]any{alCons(rawp, alTail(lhit))}, efdecl, subst, mask, evs)
					if (tr == nil) {
						return nil
					} else {
						return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, alHead(tr), alTail(tr))
					}
				} else if (pairp(arg) &&
					alTruthy(xaProperListP(arg)) &&
					symbolp(alHead(arg)) &&
					alEqual(xaListLen(alTail(arg)), 2)) {
					ahn := alStr(alHead(arg))
					abn := xaBiName(ahn)
					if ((xaSbHasP(ahn, shad) == nil) &&
						(xaSbHasP(ahn, alVecRef(state, 1)) == nil) &&
						(xaAvlGet(ahn, alHead(env)) == nil) &&
						(xaExternCP(ahn, alVecRef(state, 3)) == nil) &&
						alEqual(abn, "cons")) {
						return xaGtypLamEffPolyWork(
							alCons(alCons(nth(0, as), nth(1, arg)), alCons(alCons(nth(1, as), nth(2, arg)), srem)),
							efdecl,
							shad,
							env,
							state,
							subst,
							rem,
							mask,
							evs,
						)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else if alEqual(hs, "tuple") {
				if (!(lhit == nil)) {
					tr := xaGtypLamEffTyFold([]any{alCons(rawp, alTail(lhit))}, efdecl, subst, mask, evs)
					if (tr == nil) {
						return nil
					} else {
						return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, alHead(tr), alTail(tr))
					}
				} else if (pairp(arg) &&
					alTruthy(xaProperListP(arg)) &&
					symbolp(alHead(arg)) &&
					alEqual(xaListLen(alTail(arg)), xaListLen(as))) {
					ahn := alStr(alHead(arg))
					abn := xaBiName(ahn)
					if ((xaSbHasP(ahn, shad) == nil) &&
						(xaSbHasP(ahn, alVecRef(state, 1)) == nil) &&
						(xaAvlGet(ahn, alHead(env)) == nil) &&
						(xaExternCP(ahn, alVecRef(state, 3)) == nil) &&
						alEqual(abn, "vec")) {
						return xaGtypLamEffPolyWork(
							xaGtypPushTypePairs(as, alTail(arg), srem),
							efdecl,
							shad,
							env,
							state,
							subst,
							rem,
							mask,
							evs,
						)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else {
				if (lhit == nil) {
					return nil
				} else {
					tr := xaGtypLamEffTyFold([]any{alCons(rawp, alTail(lhit))}, efdecl, subst, mask, evs)
					if (tr == nil) {
						return nil
					} else {
						return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, alHead(tr), alTail(tr))
					}
				}
			}
		}
	}
}

// Analyzes positional call arguments to an effect-polymorphic callee inside `xa-gtyp-lam-eff-loop`, folding top-level
// and nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-variable args into `(mask, evs)` or returning `nil`.
func xaGtypLamEffPolyArgs(args any, rawps any, efdecl any, shad any, env any, state any, subst any, rem any, mask any, evs any) any {
	return xaGtypLamEffPolyWork(
		xaGtypPushTypePairs(rawps, args, nil),
		efdecl,
		shad,
		env,
		state,
		subst,
		rem,
		mask,
		evs,
	)
}

// Scans every thunk inside `(__xa_par_vec ...)` for `xa-gtyp-lam-eff-loop`, returning `nil` if any thunk is dynamic.
func xaGtypLamEffParVec(elems any, shad any, env any, state any, subst any, rem any, mask any, evs any) any {
	if (elems == nil) {
		return []any{rem, mask, evs}
	} else {
		r := xaGtypLamEffHoArg(alHead(elems), shad, env, state, subst, rem, mask, evs)
		if (r == nil) {
			return nil
		} else {
			return xaGtypLamEffParVec(alTail(elems), shad, env, state, subst, nth(0, r), nth(1, r), nth(2, r))
		}
	}
}

// Explicit-stack fast scanner computing `("eff" mask evars)` of a lambda body under `env` and `state` (`nil` if dynamic/unknown).
func xaGtypLamEffLoop(stk any, env any, state any, subst any, mask any, evs any) any {
	if (stk == nil) {
		return []any{"eff", mask, evs}
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := alHead(it)
		shad := alTail(it)
		if (pairp(expr) == nil) {
			return xaGtypLamEffLoop(rem, env, state, subst, mask, evs)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return nil
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaGtypLamEffLoop(rem, env, state, subst, mask, evs)
				} else if alEqual(hn, "let") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaGtypLamEffLoop(rem, env, state, subst, mask, evs)
					} else {
						bnds := alHead(args)
						s1 := xaFncapPushLetRhss(bnds, shad, rem)
						nshad := xaSymSetAddList(xaO2LetBndNames(bnds, nil), shad)
						return xaGtypLamEffLoop(xaPushExprsWith(nshad, s1, alTail(args)), env, state, subst, mask, evs)
					}
				} else if alEqual(hn, "let*") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaGtypLamEffLoop(rem, env, state, subst, mask, evs)
					} else {
						lr := xaFncapPushLetstar(alHead(args), shad, rem)
						return xaGtypLamEffLoop(
							xaPushExprsWith(alHead(lr), alTail(lr), alTail(args)),
							env,
							state,
							subst,
							mask,
							evs,
						)
					}
				} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaGtypLamEffLoop(rem, env, state, subst, mask, evs)
					} else {
						nshad := xaSymSetAddList(xaPureParamNames(alHead(args), nil), shad)
						s1 := alCons(alCons(nth(1, args), shad), xaPushExprsWith(nshad, rem, alTail(alTail(args))))
						return xaGtypLamEffLoop(s1, env, state, subst, mask, evs)
					}
				} else if alEqual(hn, "lambda") {
					return xaGtypLamEffLoop(rem, env, state, subst, mask, evs)
				} else if alEqual(hn, "cond") {
					return xaGtypLamEffLoop(xaFncapPushCond(args, shad, rem), env, state, subst, mask, evs)
				} else if alEqual(hn, "case") {
					if (pairp(args) == nil) {
						return xaGtypLamEffLoop(rem, env, state, subst, mask, evs)
					} else {
						return xaGtypLamEffLoop(
							alCons(alCons(alHead(args), shad), xaFncapPushCase(alTail(args), shad, rem)),
							env,
							state,
							subst,
							mask,
							evs,
						)
					}
				} else if (alEqual(hn, "if") ||
					alEqual(hn, "and") ||
					alEqual(hn, "or") ||
					alEqual(hn, "progn") ||
					alEqual(hn, "values") ||
					alEqual(hn, "with-arena") ||
					alEqual(hn, "catch-return") ||
					alEqual(hn, "return-val") ||
					alEqual(hn, "__xa_while")) {
					return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, mask, evs)
				} else if (alEqual(hn, "__xa_uniq") || alEqual(hn, "__xa_setq")) {
					return xaGtypLamEffLoop(
						func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), shad), rem) }; return rem }(),
						env,
						state,
						subst,
						mask,
						evs,
					)
				} else if alTruthy(xaSbHasP(hn, shad)) {
					return nil
				} else if (!(xaAvlGet(hn, alHead(env)) == nil)) {
					vt := xaGtypDeref(xaGtypUnwrapPoly(alTail(xaAvlGet(hn, alHead(env)))), subst)
					if (pairp(vt) && alEqual(alHead(vt), "fn") && (!(xaGtypFnEff(vt) == nil))) {
						ve := xaGtypFnEff(vt)
						if alTruthy(xaGtypEvarsHasEuvP(nth(2, ve))) {
							return nil
						} else {
							return xaGtypLamEffLoop(
								xaPushExprsWith(shad, rem, args),
								env,
								state,
								subst,
								(mask | nth(1, ve)),
								xaFncapUnionCaps(nth(2, ve), evs),
							)
						}
					} else {
						return nil
					}
				} else if alTruthy(xaSbHasP(hn, alVecRef(state, 1))) {
					st0 := alVecRef(state, 3)
					fe := xaGtypFnCapEff(hn, st0)
					efdecl := xaSbGetVal(alCat(" ?fneffdecl:", hn), st0)
					if (fe == nil) {
						return nil
					} else if (efdecl == nil) {
						return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, (mask | nth(1, fe)), evs)
					} else {
						ghit := xaGtypRawSignature(hn, state)
						rawps := func() any { if (ghit == nil) { return nil }; return alHead(ghit) }()
						if ((ghit == nil) ||
							(!(xaListLen(args) == xaListLen(rawps))) ||
							(!(alTruthy(xaGtypRawpsCoverEfdeclP(efdecl, rawps))))) {
							return nil
						} else {
							pr := xaGtypLamEffPolyArgs(
								args,
								rawps,
								efdecl,
								shad,
								env,
								state,
								subst,
								rem,
								(mask | nth(1, fe)),
								evs,
							)
							if (pr == nil) {
								return nil
							} else {
								return xaGtypLamEffLoop(nth(0, pr), env, state, subst, nth(1, pr), nth(2, pr))
							}
						}
					}
				} else if alTruthy(xaExternCP(hn, alVecRef(state, 3))) {
					return xaGtypLamEffLoop(
						xaPushExprsWith(shad, rem, args),
						env,
						state,
						subst,
						(mask | xaCapOneMask("ffi")),
						evs,
					)
				} else {
					bn := xaBiName(hn)
					rc := xaOpCallRequiredCap(bn, args)
					hk := xaFncapHoKind(bn)
					if alEqual(hk, 3) {
						if (pairp(args) == nil) {
							return nil
						} else {
							sr0 := xaPushExprsWith(shad, rem, alTail(args))
							r0 := xaGtypLamEffHoArg(alHead(args), shad, env, state, subst, sr0, mask, evs)
							if (r0 == nil) {
								return nil
							} else {
								return xaGtypLamEffLoop(nth(0, r0), env, state, subst, nth(1, r0), nth(2, r0))
							}
						}
					} else if (!(hk == nil)) {
						hrc := xaFncapHoReq(hk)
						m0 := func() any { if (hrc == nil) { return mask }; return (mask | xaCapOneMask(hrc)) }()
						if alEqual(hk, 7) {
							if (pairp(args) &&
								(alTail(args) == nil) &&
								pairp(alHead(args)) &&
								symbolp(alHead(alHead(args))) &&
								alEqual(alStr(alHead(alHead(args))), "__xa_par_vec")) {
								pr := xaGtypLamEffParVec(alTail(alHead(args)), shad, env, state, subst, rem, m0, evs)
								if (pr == nil) {
									return nil
								} else {
									return xaGtypLamEffLoop(nth(0, pr), env, state, subst, nth(1, pr), nth(2, pr))
								}
							} else {
								return nil
							}
						} else if alEqual(hk, 5) {
							if (pairp(args) && pairp(alTail(args))) {
								sr0 := xaPushExprsWith(shad, rem, alTail(alTail(args)))
								r0 := xaGtypLamEffHoArg(alHead(args), shad, env, state, subst, sr0, m0, evs)
								if (r0 == nil) {
									return nil
								} else {
									r1 := xaGtypLamEffHoArg(nth(1, args), shad, env, state, subst, nth(0, r0), nth(1, r0), nth(2, r0))
									if (r1 == nil) {
										return nil
									} else {
										return xaGtypLamEffLoop(nth(0, r1), env, state, subst, nth(1, r1), nth(2, r1))
									}
								}
							} else {
								return nil
							}
						} else {
							if (pairp(args) == nil) {
								return nil
							} else {
								sr0 := xaPushExprsWith(shad, rem, alTail(args))
								r0 := xaGtypLamEffHoArg(alHead(args), shad, env, state, subst, sr0, m0, evs)
								if (r0 == nil) {
									return nil
								} else {
									return xaGtypLamEffLoop(nth(0, r0), env, state, subst, nth(1, r0), nth(2, r0))
								}
							}
						}
					} else if (!(rc == nil)) {
						return xaGtypLamEffLoop(
							xaPushExprsWith(shad, rem, args),
							env,
							state,
							subst,
							(mask | xaCapOneMask(rc)),
							evs,
						)
					} else {
						return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, mask, evs)
					}
				}
			}
		}
	}
}

// Computes the static capability effect `("eff" mask evars)` of a lambda body (or `nil` if it performs dynamic calls).
func xaGtypLamEffBody(body any, env any, state any, subst any) any {
	return xaGtypLamEffLoop(xaPushExprsWith(nil, nil, body), env, state, subst, 0, nil)
}

// Validates an inline surface type annotation inside a `lambda`/`bind`/`mv-let` against `st0`, function type params, and effect vars.
func xaGtypValidateBodyType(rawt any, state any) any {
	curfn := alVecRef(state, 0)
	st0 := alVecRef(state, 3)
	fntps := xaSbGetVal(alCat(" ?gfntp:", curfn), st0)
	tpset := func() any { if (fntps == nil) { return nil }; return xaStrListToAvl(fntps, nil) }()
	fneff := xaSbGetVal(alCat(" ?gfneff:", curfn), st0)
	effset := func() any { if (fneff == nil) { return nil }; return xaStrListToAvl(fneff, nil) }()
	_v1 := xaNormTypeValidateLoop([]any{alCons(rawt, nil)}, st0, true, tpset, true)
	return xaValidateFnTypeEffs([]any{rawt}, effset)
}

// `xa-gtyp-validate-body-type` for a `lambda` parameter or `bind`/`mv-let` binder, where `(values ...)` is never valid.
func xaGtypValidateBinderType(rawt any, state any) any {
	_vchk := xaChkNotValuesType(rawt)
	return xaGtypValidateBodyType(rawt, state)
}

// Allocates parameter bindings for a `(lambda rawps ...)`: typed params use their declared types,
// while untyped params allocate fresh UVs (or raise under `--strict-types` when `check-strict` is set).
func xaGtypAllocLamParams(rawps any, env any, gid any, acc any, state any, checkStrict any) any {
	if (rawps == nil) {
		return []any{env, reverse(acc), gid}
	} else {
		p := alHead(rawps)
		st0 := alVecRef(state, 3)
		strictP := alAnd(
			checkStrict,
			func() any {
				return ((!(st0 == nil)) && (!(xaSbGetVal(" ?strict_tc", st0) == nil)))
			},
		)
		if alTruthy(xaRestMarkerP(p)) {
			_rok := xaChkRestTailType(alTail(rawps))
			rp := func() any { if pairp(alTail(rawps)) { return alHead(alTail(rawps)) }; return nil }()
			if (rp == nil) {
				return []any{env, reverse(acc), gid}
			} else if pairp(rp) {
				return xaGtypAllocLamParams(alTail(rawps), env, gid, acc, state, checkStrict)
			} else {
				lt := []any{"g", "list", []any{nil}}
				return xaGtypAllocLamParams(
					alTail(alTail(rawps)),
					xaGtypEnvPut(alStr(rp), lt, env),
					gid,
					alCons(lt, acc),
					state,
					checkStrict,
				)
			}
		} else if pairp(p) {
			nm := alStr(alHead(p))
			rawt := nth(1, p)
			_v := xaGtypValidateBinderType(rawt, state)
			pt := xaGtypRawEval(rawt, alVecRef(state, 7), st0, nil)
			return xaGtypAllocLamParams(
				alTail(rawps),
				xaGtypEnvPut(nm, pt, env),
				gid,
				alCons(pt, acc),
				state,
				checkStrict,
			)
		} else {
			nm := alStr(p)
			if alTruthy(strictP) {
				panic(alCat("Strict type error in ", alCat(alVecRef(state, 0), alCat(": untyped lambda parameter ", nm))))
			} else {
				uv := []any{"uv", gid}
				return xaGtypAllocLamParams(
					alTail(rawps),
					xaGtypEnvPut(nm, uv, env),
					(gid + 1),
					alCons(uv, acc),
					state,
					checkStrict,
				)
			}
		}
	}
}

// Binds `lambda` parameters against expected `(fn (fps...) ...)` parameter types, checking explicit annotations
// contravariantly (`expected <: declared`) and enforcing `--strict-types` when expected param is `any`.
func xaGtypBindLamExpected(rawps any, fps any, env any, state any, dyn any) any {
	if ((rawps == nil) || (fps == nil)) {
		return alCons(env, dyn)
	} else {
		p := alHead(rawps)
		fp := alHead(fps)
		st0 := alVecRef(state, 3)
		strictP := ((!(st0 == nil)) && (!(xaSbGetVal(" ?strict_tc", st0) == nil)))
		if alTruthy(xaRestMarkerP(p)) {
			return xaGtypBindLamExpected(alTail(rawps), fps, env, state, dyn)
		} else if pairp(p) {
			nm := alStr(alHead(p))
			rawt := nth(1, p)
			_v := xaGtypValidateBinderType(rawt, state)
			pt := xaGtypRawEval(rawt, alVecRef(state, 7), st0, nil)
			ur := xaGtypUnifyOne(fp, pt, dyn)
			if alTruthy(alHead(ur)) {
				return xaGtypBindLamExpected(alTail(rawps), alTail(fps), xaGtypEnvPut(nm, pt, env), state, alTail(ur))
			} else {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": lambda parameter ", alCat(nm, alCat(" declared ", alCat(xaGtypFmtEval(pt, alHead(dyn), nil), alCat(" incompatible with expected ", xaGtypFmtEval(fp, alHead(dyn), nil)))))))))
			}
		} else {
			nm := alStr(p)
			dfp := xaGtypDeref(fp, alHead(dyn))
			if (alTruthy(strictP) && (dfp == nil)) {
				panic(alCat("Strict type error in ", alCat(alVecRef(state, 0), alCat(": untyped lambda parameter ", nm))))
			} else {
				return xaGtypBindLamExpected(alTail(rawps), alTail(fps), xaGtypEnvPut(nm, fp, env), state, dyn)
			}
		}
	}
}

// Binds `mv-let`/`bind` variables slot-by-slot against `ts` (`nil` pads extra untyped slots), validating explicit
// annotations and unifying each annotated slot against its produced type.
func xaGtypBindMvletSlots(vars any, ts any, env any, state any, dyn any) any {
	if (vars == nil) {
		return alCons(env, dyn)
	} else {
		v := alHead(vars)
		nm := alStr(xaChkBinderName(v))
		st := func() any { if pairp(ts) { return alHead(ts) }; return "nil" }()
		rts := func() any { if pairp(ts) { return alTail(ts) }; return nil }()
		st0 := alVecRef(state, 3)
		if pairp(v) {
			rawt := nth(1, v)
			_v := xaGtypValidateBinderType(rawt, state)
			declt := xaGtypRawEval(rawt, alVecRef(state, 7), st0, nil)
			if ((declt == nil) || alEqual(st, "__err__")) {
				return xaGtypBindMvletSlots(alTail(vars), rts, xaGtypEnvPut(nm, declt, env), state, dyn)
			} else {
				ur := xaGtypUnifyOne(st, declt, dyn)
				if alTruthy(alHead(ur)) {
					dyn1 := alTail(ur)
					return xaGtypBindMvletSlots(
						alTail(vars),
						rts,
						xaGtypEnvPut(nm, xaGtypResolveEval(declt, alHead(dyn1), nil), env),
						state,
						dyn1,
					)
				} else {
					panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": bind variable ", alCat(nm, alCat(" expected ", alCat(xaGtypFmtEval(declt, alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(st, alHead(dyn), nil)))))))))
				}
			}
		} else {
			return xaGtypBindMvletSlots(
				alTail(vars),
				rts,
				xaGtypEnvPut(
					nm,
					func() any { if alEqual(st, "__err__") { return nil }; return xaGtypResolveEval(st, alHead(dyn), nil) }(),
					env,
				),
				state,
				dyn,
			)
		}
	}
}

// Binds `mv-let`/`bind` variables when the producer type `prod` is unknown (`any`/`"__err__"`/`"uv"`), validating
// any explicit annotations and binding unannotated variables to `nil`. Effects are erased at runtime, so a binder
// annotated with a definite effect claim (`(r (Router !pure))`) never accepts a producer of unknown type.
func xaGtypBindMvletAny(vars any, prod any, env any, state any, dyn any) any {
	if (vars == nil) {
		return alCons(env, dyn)
	} else {
		v := alHead(vars)
		nm := alStr(xaChkBinderName(v))
		st0 := alVecRef(state, 3)
		if pairp(v) {
			rawt := nth(1, v)
			_v := xaGtypValidateBinderType(rawt, state)
			declt := xaGtypRawEval(rawt, alVecRef(state, 7), st0, nil)
			_c := func() any { if ((!(alEqual(prod, "__err__"))) && alTruthy(xaGtypEffCastBadP(declt, alHead(dyn)))) { return func() any { panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": bind/mv-let binder ", alCat(nm, alCat(" expected ", alCat(xaGtypFmtEval(declt, alHead(dyn), nil), ", got any"))))))) }() }; return true }()
			return xaGtypBindMvletAny(alTail(vars), prod, xaGtypEnvPut(nm, declt, env), state, dyn)
		} else {
			return xaGtypBindMvletAny(alTail(vars), prod, xaGtypEnvPut(nm, nil, env), state, dyn)
		}
	}
}

// Type-checks `mv-let`/`bind` binders against producer type `pt`, enforcing slot arity on typed `bind`, declared
// `-> (values ...)`, and `--strict-types` while keeping legacy untyped nil-padding semantics intact.
func xaGtypBindMvlet(vars any, pt any, env any, state any, dyn any) any {
	dpt := xaGtypDeref(pt, alHead(dyn))
	nvars := xaListLen(vars)
	hasAnn := xaPureTypedBinderP(vars)
	st0 := alVecRef(state, 3)
	strictP := ((!(st0 == nil)) && (!(xaSbGetVal(" ?strict_tc", st0) == nil)))
	if (pairp(dpt) && alEqual(alHead(dpt), "values")) {
		ts := nth(1, dpt)
		nts := xaListLen(ts)
		expl := (!(xaNthSafe(2, dpt) == nil))
		if ((!(alEqual(nvars, nts))) && (alTruthy(hasAnn) || alTruthy(strictP) || alTruthy(expl))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": bind/mv-let expected ", alCat(alStr(nvars), alCat(" values, got ", alStr(nts)))))))
		} else {
			return xaGtypBindMvletSlots(vars, ts, env, state, dyn)
		}
	} else if ((dpt == nil) || alEqual(dpt, "__err__") || (pairp(dpt) && alEqual(alHead(dpt), "uv"))) {
		if (alEqual(nvars, 1) && pairp(dpt) && alEqual(alHead(dpt), "uv") && pairp(alHead(vars))) {
			return xaGtypBindMvletSlots(vars, []any{dpt}, env, state, dyn)
		} else {
			return xaGtypBindMvletAny(vars, dpt, env, state, dyn)
		}
	} else if alEqual(nvars, 1) {
		return xaGtypBindMvletSlots(vars, []any{dpt}, env, state, dyn)
	} else if (alTruthy(hasAnn) || alTruthy(strictP)) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": bind/mv-let expected ", alCat(alStr(nvars), alCat(" values, got single value ", xaGtypFmtEval(dpt, alHead(dyn), nil)))))))
	} else {
		return xaGtypBindMvletSlots(vars, []any{dpt}, env, state, dyn)
	}
}

// Looks up a raw signature without constructing a prefixed string at each call or function reference.
func xaGtypRawSignature(nm any, state any) any {
	return xaSbGetVal(nm, alVecRef(state, 9))
}

// Infers a first-class function type `("fn" params ret [eff])` for a top-level function or builtin reference.
func xaGtypFnRefType(nm any, state any, dyn any) any {
	funs := alVecRef(state, 1)
	ft2 := alVecRef(state, 2)
	st0 := alVecRef(state, 3)
	grtbl := alVecRef(state, 5)
	frec := xaSbGetVal(nm, funs)
	ghit := xaGtypRawSignature(nm, state)
	fhit := xaSbGetVal(nm, ft2)
	grhit0 := xaSbGetVal(nm, grtbl)
	grw := xaGtypWidenedP(grhit0)
	grhit := func() any { if alTruthy(grw) { return nil }; return grhit0 }()
	feff := xaGtypFnCapEff(nm, st0)
	if ((!(ghit == nil)) && (!alTruthy(xaGtypRawsigUntypedP(ghit)))) {
		rawps := alHead(ghit)
		rawret := alTail(ghit)
		fntps := xaSbGetVal(alCat(" ?gfntp:", nm), st0)
		fneff := xaSbGetVal(alCat(" ?gfneff:", nm), st0)
		fr0 := xaGtypFreshFromList(fntps, nil, alTail(dyn))
		alltp := xaSbGetVal(" ?all_tparams", st0)
		fr := xaGtypFreshTmapLoop([]any{rawps, rawret}, alltp, alHead(fr0), alTail(fr0))
		tmap1 := alHead(fr)
		gid1 := alTail(fr)
		subst1 := alHead(xaGtypEffTpNoteRef(nm, xaGtypTmapNames(tmap1), tmap1, state, dyn))
		iptypes0 := xaGtypRawList(rawps, tmap1, st0, nil)
		iptypes := func() any { if (fneff == nil) { return iptypes0 }; return xaGtypInstEffPtypes(iptypes0, fneff, nil) }()
		feff1 := func() any { if (fneff == nil) { return feff }; return xaGtypEffSubstOne(feff, fneff, nil, alSym("erase"), nil) }()
		if (!(rawret == nil)) {
			iret0 := xaGtypRawEval(rawret, tmap1, st0, nil)
			iret := func() any { if (fneff == nil) { return iret0 }; return xaGtypRwEffEval(iret0, fneff, nil, alSym("erase"), nil) }()
			return alCons(xaGtypMkFn(iptypes, iret, feff1), alCons(subst1, gid1))
		} else if (!(grhit == nil)) {
			ufr := xaGtypFreshUvsEval(grhit, tmap1, nil, nil, gid1)
			iret := func() any { if (fneff == nil) { return nth(0, ufr) }; return xaGtypRwEffEval(nth(0, ufr), fneff, nil, alSym("erase"), nil) }()
			return alCons(xaGtypMkFn(iptypes, iret, feff1), alCons(subst1, nth(2, ufr)))
		} else if alTruthy(grw) {
			return alCons(xaGtypMkFn(iptypes, nil, feff1), alCons(subst1, gid1))
		} else {
			rbase := func() any { if (fhit == nil) { return nil }; return xaGtypNormBase(alTail(fhit)) }()
			iret := func() any { if alTruthy(xaTypStypesGenericP(rbase, st0)) { return nil }; return rbase }()
			return alCons(xaGtypMkFn(iptypes, iret, feff1), alCons(subst1, gid1))
		}
	} else if ((!(fhit == nil)) && (!alTruthy(xaGtypFhitUntypedP(fhit)))) {
		ptypes := xaGtypNormList(alHead(fhit), nil)
		if (!(grhit == nil)) {
			ufr := xaGtypFreshUvsEval(grhit, nil, nil, nil, alTail(dyn))
			return alCons(xaGtypMkFn(ptypes, nth(0, ufr), feff), alCons(alHead(dyn), nth(2, ufr)))
		} else if alTruthy(grw) {
			return alCons(xaGtypMkFn(ptypes, nil, feff), dyn)
		} else {
			rbase := xaGtypNormBase(alTail(fhit))
			iret := func() any { if alTruthy(xaTypStypesGenericP(rbase, st0)) { return nil }; return rbase }()
			return alCons(xaGtypMkFn(ptypes, iret, feff), dyn)
		}
	} else if (!(frec == nil)) {
		if ((!(grhit == nil)) && (!(alEqual(grhit, "fn")))) {
			ptypes := xaGtypMkNils(nth(1, frec), nil)
			ufr := xaGtypFreshUvsEval(grhit, nil, nil, nil, alTail(dyn))
			return alCons(xaGtypMkFn(ptypes, nth(0, ufr), feff), alCons(alHead(dyn), nth(2, ufr)))
		} else {
			return alCons(xaGtypMkFn(xaGtypMkNils(nth(1, frec), nil), nil, feff), dyn)
		}
	} else {
		bi := xaBiName(nm)
		binfo := xaBuiltinInfo(bi)
		if (binfo == nil) {
			return alCons(nil, dyn)
		} else if (alHead(binfo) < 0) {
			return alCons("fn", dyn)
		} else {
			ar := alHead(binfo)
			ps := xaGtypBiArgTypes(bi, ar, 0, nil)
			rt := xaGtypNormBase(xaTypBuiltinRet(bi, ar))
			rc := xaOpRequiredCap(bi)
			beff := func() any { if (!(xaFncapHoKind(bi) == nil)) { return nil }; return []any{"eff", func() any { if (rc == nil) { return 0 }; return xaCapOneMask(rc) }(), nil} }()
			return alCons(xaGtypMkFn(ps, rt, beff), dyn)
		}
	}
}

// Verifies that calling a function value with declared effect `feff` is permitted by the enclosing function's declared caps and effect vars.
func xaGtypChkCallEffAllowed(callee any, feff any, state any) any {
	curfn := alVecRef(state, 0)
	st0 := alVecRef(state, 3)
	if ((feff == nil) || (st0 == nil) || alEqual(curfn, "<top>") || alTruthy(alVecRef(state, 6))) {
		return true
	} else {
		globs := xaSbGetVal(" ?xfglobs", st0)
		dhit := func() any { if (globs == nil) { return nil }; return xaSbGet(alCat(" ?xd ", stringDowncase(curfn)), globs) }()
		if (dhit == nil) {
			return true
		} else {
			dmask := alTail(dhit)
			if (!(alEqual((dmask & 256), 0))) {
				return true
			} else {
				efdecl := xaSbGetVal(alCat(" ?fneffdecl:", curfn), st0)
				allowed := []any{"eff", dmask, efdecl}
				if alTruthy(xaGtypEffSubP(feff, allowed)) {
					return true
				} else {
					panic(alCat("Capability error in ", alCat(curfn, alCat(": calling ", alCat(callee, alCat(" requires effect ", alCat(xaGtypFmtEff(feff), alCat(" not declared on ", curfn))))))))
				}
			}
		}
	}
}

// Effect parameters of the function being checked. They are rigid inside its body, so a call through a callback
// typed with one is charged that very variable instead of instantiating it from the call's own arguments (which
// would let `(funcall (R2-h x) pure-router)` read `x`'s `!e` as `!pure`).
func xaGtypScopeEvars(state any) any {
	st0 := alVecRef(state, 3)
	if (st0 == nil) {
		return nil
	} else {
		return xaSbGetVal(alCat(" ?gfneff:", alVecRef(state, 0)), st0)
	}
}

// Checks a higher-order call (`funcall`, local fn variable, or direct expression call) against a callee type: exact
// arity for every `("fn" ...)` term, argument types (fitting list/vector literals as direct calls do via
// `xa-gtyp-lit-args`), effect bounds, and bidirectional checking of literal lambda arguments.
func xaGtypCallFnType(callee any, ftype any, arg_vals any, args_orig any, env any, state any, dyn any) any {
	ft := xaGtypDeref(ftype, alHead(dyn))
	if ((ft == nil) || alEqual(ft, "fn") || alEqual(ft, "__err__")) {
		_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
		return alCons(nil, dyn)
	} else if (pairp(ft) && alEqual(alHead(ft), "fn")) {
		fps := nth(1, ft)
		fret := nth(2, ft)
		feff := xaGtypFnEff(ft)
		want := xaListLen(fps)
		got := xaListLen(arg_vals)
		if (!(alEqual(want, got))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": call to ", alCat(callee, alCat(" expects ", alCat(alStr(want), alCat(func() any { if alEqual(want, 1) { return " argument, got " }; return " arguments, got " }(), alStr(got)))))))))
		} else {
			evs := xaGtypEvarsMinus(
				func() any { if (feff == nil) { return nil }; return nth(2, feff) }(),
				xaGtypScopeEvars(state),
				nil,
			)
			hasEv := pairp(evs)
			fps1 := func() any { if alTruthy(hasEv) { return xaGtypInstEffPtypes(fps, evs, nil) }; return fps }()
			la := xaGtypLitArgs(args_orig, arg_vals, fps1, env, state, dyn, nil)
			dyn1 := xaGtypChkArgPairs(callee, alHead(la), fps1, state, alTail(la))
			_bs := xaGtypChkBotSinks(callee, alHead(la), fps1, state, dyn1)
			_sl := xaGtypChkStrictLamArgs(args_orig, fps1, state, dyn1)
			dyn2 := xaGtypRefineLambdaArgs(callee, args_orig, arg_vals, fps1, env, state, dyn1)
			emap := func() any { if alTruthy(hasEv) { return xaGtypBindEffWork(xaGtypPushEffPairs(fps, arg_vals, nil, nil), evs, alHead(dyn2), nil, nil) }; return nil }()
			feff2 := func() any { if (emap == nil) { return feff }; return xaGtypEffSubstOne(feff, evs, emap, alSym("subst"), nil) }()
			_efok := xaGtypChkCallEffAllowed(callee, feff2, state)
			fret2 := func() any { if (emap == nil) { return fret }; return xaGtypRwEffEval(fret, evs, emap, alSym("substt"), nil) }()
			return alCons(xaGtypResolveEval(fret2, alHead(dyn2), nil), dyn2)
		}
	} else if (pairp(ft) && alEqual(alHead(ft), "uv")) {
		_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
		gid := alTail(dyn)
		ruv := []any{"uv", gid}
		dyn1 := alCons(alHead(dyn), (gid + 1))
		ur := xaGtypUnifyOne(ft, []any{"fn", arg_vals, ruv}, dyn1)
		if alTruthy(alHead(ur)) {
			return alCons(xaGtypResolveEval(ruv, alHead(alTail(ur)), nil), alTail(ur))
		} else {
			return alCons(nil, dyn1)
		}
	} else {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": cannot call non-function ", alCat(callee, alCat(" of type ", xaGtypFmtEval(ft, alHead(dyn), nil)))))))
	}
}

// Counts occurrences of an unbound unification variable `uid` across a worklist of type terms.
func xaGtypCountUv(uid any, stk any, subst any, cnt any) any {
	if (stk == nil) {
		return cnt
	} else {
		t0 := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (pairp(t0) && alEqual(alHead(t0), "uv")) {
			return xaGtypCountUv(
				uid,
				rem,
				subst,
				func() any { if alEqual(nth(1, t0), uid) { return (cnt + 1) }; return cnt }(),
			)
		} else if (pairp(t0) && (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m"))) {
			s1 := xaRevPrepend(nth(2, t0), rem)
			lits := xaNthSafe(3, t0)
			s2 := func() any { if pairp(lits) { return xaRevPrepend(lits, s1) }; return s1 }()
			return xaGtypCountUv(uid, s2, subst, cnt)
		} else if (pairp(t0) && alEqual(alHead(t0), "h")) {
			lits := xaNthSafe(2, t0)
			return xaGtypCountUv(
				uid,
				func() any { if pairp(lits) { return xaRevPrepend(lits, rem) }; return rem }(),
				subst,
				cnt,
			)
		} else if (pairp(t0) && alEqual(alHead(t0), "values")) {
			return xaGtypCountUv(uid, xaRevPrepend(nth(1, t0), rem), subst, cnt)
		} else if alTruthy(xaGtypOrP(t0)) {
			return xaGtypCountUv(uid, xaRevPrepend(nth(1, t0), rem), subst, cnt)
		} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
			return xaGtypCountUv(uid, alCons(nth(1, t0), rem), subst, cnt)
		} else if (pairp(t0) && alEqual(alHead(t0), "u")) {
			return xaGtypCountUv(uid, alCons(nth(1, t0), alCons(nth(2, t0), rem)), subst, cnt)
		} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
			return xaGtypCountUv(uid, alCons(nth(2, t0), xaRevPrepend(nth(1, t0), rem)), subst, cnt)
		} else if alTruthy(xaGtypVnP(t0)) {
			return xaGtypCountUv(uid, alCons(nth(2, t0), rem), subst, cnt)
		} else {
			return xaGtypCountUv(uid, rem, subst, cnt)
		}
	}
}

// Widens unconstrained, disconnected lambda-parameter UVs (count == 1) to `nil` (`any`) for gradual interop.
func xaGtypCleanOrphanUvs(puvs any, rparams any, allterms any, subst any, acc any) any {
	if ((puvs == nil) || (rparams == nil)) {
		return reverse(acc)
	} else {
		ou := alHead(puvs)
		rp := alHead(rparams)
		if (pairp(ou) &&
			alEqual(alHead(ou), "uv") &&
			pairp(rp) &&
			alEqual(alHead(rp), "uv") &&
			alEqual(nth(1, ou), nth(1, rp)) &&
			alEqual(xaGtypCountUv(nth(1, ou), allterms, subst, 0), 1)) {
			return xaGtypCleanOrphanUvs(alTail(puvs), alTail(rparams), allterms, subst, alCons(nil, acc))
		} else {
			return xaGtypCleanOrphanUvs(alTail(puvs), alTail(rparams), allterms, subst, alCons(rp, acc))
		}
	}
}

// Checks whether a `(lambda ...)` expression has any unannotated parameter, returning the first such name or `nil`.
func xaGtypFirstUntypedParam(rawps any) any {
	if (rawps == nil) {
		return nil
	} else if alTruthy(xaRestMarkerP(alHead(rawps))) {
		return xaGtypFirstUntypedParam(alTail(rawps))
	} else if symbolp(alHead(rawps)) {
		return alStr(alHead(rawps))
	} else {
		return xaGtypFirstUntypedParam(alTail(rawps))
	}
}

// Finds the first unannotated parameter in `rawps` whose corresponding expected type in `fps` is `any` or an unbound UV.
func xaGtypFirstUnconcreteParam(rawps any, fps any, subst any) any {
	if (rawps == nil) {
		return nil
	} else if symbolp(alHead(rawps)) {
		ft := func() any { if pairp(fps) { return xaGtypDeref(alHead(fps), subst) }; return nil }()
		if ((ft == nil) || (pairp(ft) && alEqual(alHead(ft), "uv"))) {
			return alStr(alHead(rawps))
		} else {
			return xaGtypFirstUnconcreteParam(
				alTail(rawps),
				func() any { if pairp(fps) { return alTail(fps) }; return nil }(),
				subst,
			)
		}
	} else {
		return xaGtypFirstUnconcreteParam(
			alTail(rawps),
			func() any { if pairp(fps) { return alTail(fps) }; return nil }(),
			subst,
		)
	}
}

// Dereferences `t0` and strips one or more enclosing `("?" ...)` optional wrappers for bidirectional checking.
func xaGtypUnwrapOpt(t0 any, subst any) any {
	d := xaGtypDeref(t0, subst)
	if (pairp(d) && alEqual(alHead(d), "?")) {
		return xaGtypUnwrapOpt(nth(1, d), subst)
	} else {
		return d
	}
}

// Enforces under `--strict-types` that any inline `(lambda ...)` call argument without concrete `(fn (E ...) R)`
// expected parameter types cannot omit explicit parameter type annotations.
func xaGtypChkStrictLamArgs(args_orig any, exps any, state any, dyn any) any {
	if ((alVecRef(state, 10) == nil) || (args_orig == nil)) {
		return true
	} else {
		ao := alHead(args_orig)
		et := func() any { if pairp(exps) { return xaGtypUnwrapOpt(alHead(exps), alHead(dyn)) }; return nil }()
		rexp := func() any { if pairp(exps) { return alTail(exps) }; return nil }()
		if (pairp(ao) && symbolp(alHead(ao)) && alEqual(alStr(alHead(ao)), "lambda") && pairp(alTail(ao))) {
			rawps := nth(1, ao)
			bad := func() any { if (pairp(et) && alEqual(alHead(et), "fn") && alEqual(xaListLen(rawps), xaListLen(nth(1, et)))) { return xaGtypFirstUnconcreteParam(rawps, nth(1, et), alHead(dyn)) }; return xaGtypFirstUntypedParam(rawps) }()
			if (!(bad == nil)) {
				panic(alCat("Strict type error in ", alCat(alVecRef(state, 0), alCat(": untyped lambda parameter ", bad))))
			} else {
				return xaGtypChkStrictLamArgs(alTail(args_orig), rexp, state, dyn)
			}
		} else {
			return xaGtypChkStrictLamArgs(alTail(args_orig), rexp, state, dyn)
		}
	}
}

// Unconditionally re-checks literal `(lambda ...)` call arguments against resolved expected parameter and return types
// (supporting optional typed lambda params and `-> RetType`); also re-checks branch expressions with tail lambdas.
func xaGtypRefineLambdaArgs(hn any, args_orig any, arg_vals any, exps any, env any, state any, dyn any) any {
	if ((args_orig == nil) || (arg_vals == nil) || (exps == nil)) {
		return dyn
	} else {
		ao := alHead(args_orig)
		et := func() any { if pairp(ao) { return xaGtypUnwrapOpt(alHead(exps), alHead(dyn)) }; return nil }()
		if (pairp(et) &&
			alEqual(alHead(et), "fn") &&
			pairp(ao) &&
			symbolp(alHead(ao)) &&
			alEqual(alStr(alHead(ao)), "lambda") &&
			pairp(alTail(ao)) &&
			pairp(alTail(alTail(ao))) &&
			alEqual(xaListLen(nth(1, ao)), xaListLen(nth(1, et)))) {
			lh := xaParseLambdaHdr(alTail(ao))
			rawps := nth(0, lh)
			hasret := nth(2, lh)
			rawret := nth(3, lh)
			lbody := nth(4, lh)
			fps := xaGtypResolveList(nth(1, et), alHead(dyn), nil)
			fret := xaGtypDeref(nth(2, et), alHead(dyn))
			br := xaGtypBindLamExpected(rawps, fps, env, state, dyn)
			nenv := alHead(br)
			dyn0 := alTail(br)
			if alTruthy(hasret) {
				_rv := xaGtypValidateBodyType(rawret, state)
				declret := xaGtypRawEval(rawret, alVecRef(state, 7), alVecRef(state, 3), nil)
				dyn1 := xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, declret, nil), state, dyn0)
				if (fret == nil) {
					return xaGtypRefineLambdaArgs(hn, alTail(args_orig), alTail(arg_vals), alTail(exps), env, state, dyn1)
				} else {
					ur := xaGtypCompatOne(declret, fret, dyn1)
					if alTruthy(alHead(ur)) {
						return xaGtypRefineLambdaArgs(
							hn,
							alTail(args_orig),
							alTail(arg_vals),
							alTail(exps),
							env,
							state,
							alTail(ur),
						)
					} else {
						panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected return ", alCat(xaGtypFmtEval(fret, alHead(dyn1), nil), alCat(", got ", xaGtypFmtEval(declret, alHead(dyn1), nil)))))))))
					}
				}
			} else if ((!(fret == nil)) && (!(pairp(fret) && alEqual(alHead(fret), "uv")))) {
				dyn1 := xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, fret, nil), state, dyn0)
				return xaGtypRefineLambdaArgs(hn, alTail(args_orig), alTail(arg_vals), alTail(exps), env, state, dyn1)
			} else {
				er := xaGtypEval(xaMacMkProgn(lbody), nenv, nil, state, dyn0)
				tr := alHead(er)
				dyn1 := alTail(er)
				if ((tr == nil) || alEqual(tr, "__err__") || (fret == nil)) {
					return xaGtypRefineLambdaArgs(
						hn,
						alTail(args_orig),
						alTail(arg_vals),
						alTail(exps),
						env,
						state,
						func() any { if ((tr == nil) && (!(fret == nil))) { return alCons(xaGtypAbsorbUnkDeep(fret, alHead(dyn1)), alTail(dyn1)) }; return dyn1 }(),
					)
				} else {
					ur := xaGtypCompatOne(tr, fret, dyn1)
					if alTruthy(alHead(ur)) {
						return xaGtypRefineLambdaArgs(
							hn,
							alTail(args_orig),
							alTail(arg_vals),
							alTail(exps),
							env,
							state,
							alTail(ur),
						)
					} else {
						panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected return ", alCat(xaGtypFmtEval(fret, alHead(dyn1), nil), alCat(", got ", xaGtypFmtEval(tr, alHead(dyn1), nil)))))))))
					}
				}
			}
		} else if (pairp(et) &&
			alEqual(alHead(et), "fn") &&
			pairp(ao) &&
			alTruthy(xaGtypTailLambdaP([]any{ao})) &&
			alTruthy(xaGtypFnHasConcreteP(et, alHead(dyn)))) {
			dyn1 := xaGtypChkLoop([]any{[]any{ao, env, xaGtypResolveEval(et, alHead(dyn), nil)}}, state, dyn)
			return xaGtypRefineLambdaArgs(hn, alTail(args_orig), alTail(arg_vals), alTail(exps), env, state, dyn1)
		} else {
			return xaGtypRefineLambdaArgs(hn, alTail(args_orig), alTail(arg_vals), alTail(exps), env, state, dyn)
		}
	}
}

// Rejects a parallel worker (a `pmap`/`pmap-vec`/`pfold` callable, a `par-let` thunk or a `future` body) whose type
// `wt` carries a definite effect other than `!pure`. Workers run on other threads with no capability at all, so an
// effect a worker body performs, such as the instantiated `!io` of `(dispatch r x)` on an `(Router !io)`, is an
// error rather than a charge on the enclosing function. An unknown effect is left to the capability pass.
func xaGtypChkWorkerPure(hn any, wt any, state any, dyn any) any {
	ft := xaGtypDeref(wt, alHead(dyn))
	return xaGtypChkWorkerEff(
		hn,
		func() any { if (pairp(ft) && alEqual(alHead(ft), "fn")) { return xaGtypFnEff(ft) }; return nil }(),
		state,
	)
}

// `xa-gtyp-chk-worker-pure` for a worker whose static effect `ef` is already known (`nil` when unknown).
func xaGtypChkWorkerEff(hn any, ef any, state any) any {
	if (pairp(ef) &&
		alEqual(alHead(ef), "eff") &&
		((!(alEqual(nth(1, ef), 0))) || (!(nth(2, ef) == nil)))) {
		panic(alCat("Capability error in ", alCat(alVecRef(state, 0), alCat(": parallel worker of ", alCat(hn, alCat(" must be pure, got effect ", xaGtypFmtEff(ef)))))))
	} else {
		return true
	}
}

// Applies `xa-gtyp-chk-worker-pure` to every worker type in `wts`.
func xaGtypChkWorkersPure(hn any, wts any, state any, dyn any) any {
	if (wts == nil) {
		return true
	} else {
		_w := xaGtypChkWorkerPure(hn, alHead(wts), state, dyn)
		return xaGtypChkWorkersPure(hn, alTail(wts), state, dyn)
	}
}

// `(list T)` when `(apply vec lst)` spreads a list `lst` of element type `T` into the unshadowed `vec` builtin, else
// nil. The vector holds exactly the list's elements, so it is typed `(vec T)` rather than `any`, which a binding
// such as `((entries (vec (Route v w !e))) (apply vec routes))` could not accept for its definite effect claim.
func xaGtypApplyVecElem(args_orig any, arg_vals any, env any, state any, subst any) any {
	if (pairp(args_orig) &&
		symbolp(alHead(args_orig)) &&
		alEqual(xaBiName(alStr(alHead(args_orig))), "vec") &&
		alTruthy(xaGtypBuiltinHeadP(alStr(alHead(args_orig)), env, state))) {
		lt := xaGtypDeref(nth(1, arg_vals), subst)
		if (pairp(lt) &&
			alEqual(alHead(lt), "g") &&
			alEqual(nth(1, lt), "list") &&
			alEqual(xaListLen(nth(2, lt)), 1)) {
			return []any{xaGtypResolveEval(alHead(nth(2, lt)), subst, nil)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Result type of `(get m k)`: `any`, as for every map lookup, except that a value type `vt` making a definite effect
// claim (`xa-gtyp-eff-claim-p`) is kept. A missing key yields `nil`, through which no callback can run, so a lookup
// in a typed `(map str (Router !pure))` stays usable although no value of unknown type may pass for that type.
func xaGtypGetClaimVal(vt any, subst any) any {
	r := xaGtypResolveEval(vt, subst, nil)
	if ((!(r == nil)) && alTruthy(xaGtypEffClaimP([]any{r}, subst, 0))) {
		return r
	} else {
		return nil
	}
}

// At a direct call of `hn`, a verified pure higher-order function (`" ?xsafe <hn>"` from the capability pass: its
// dynamic calls of the parameters at those indices need no `!dyn`), refuses an argument there whose function type
// trusts a parameter making a definite effect claim (`xa-gtyp-eff-claim-p`), such as `(r (Router !pure))` or an
// unannotated lambda parameter inferred as one: `hn` calls it with values of unchecked type, so an `!io` router
// could run inside that "pure" function uncharged.
func xaGtypChkPureHoArgs(hn any, arg_vals any, state any, dyn any) any {
	st0 := alVecRef(state, 3)
	globs := func() any { if (st0 == nil) { return nil }; return xaSbGetVal(" ?xfglobs", st0) }()
	pidxs := func() any { if (globs == nil) { return nil }; return xaSbGetVal(alCat(" ?xsafe ", stringDowncase(hn)), globs) }()
	if (pidxs == nil) {
		return true
	} else {
		return xaGtypChkPureHoIdxs(hn, pidxs, arg_vals, state, dyn)
	}
}

// Worker of `xa-gtyp-chk-pure-ho-args` over the dynamically called parameter indices `pidxs`.
func xaGtypChkPureHoIdxs(hn any, pidxs any, arg_vals any, state any, dyn any) any {
	if (pidxs == nil) {
		return true
	} else {
		at := xaGtypDeref(xaNthSafe(alHead(pidxs), arg_vals), alHead(dyn))
		if (pairp(at) &&
			alEqual(alHead(at), "fn") &&
			alTruthy(xaGtypEffClaimP(nth(1, at), alHead(dyn), 0))) {
			panic(alCat("Capability error in ", alCat(hn, alCat(": dynamic closure call requires !dyn when module has escaping effectful closures (argument ", alCat(alStr((alHead(pidxs) + 1)), alCat(" passed in ", alCat(alVecRef(state, 0), alCat(" has type ", alCat(xaGtypFmtEval(at, alHead(dyn), nil), ", whose parameter types make effect claims the dynamic call cannot check)")))))))))
		} else {
			return xaGtypChkPureHoIdxs(hn, alTail(pidxs), arg_vals, state, dyn)
		}
	}
}

// Checks the arguments `avs` (source forms `aos`) of `(apply f a1 ... an xs)` against `f`'s parameter types `ps` as a
// direct call would (`xa-gtyp-chk-apply-each-claim`): `apply` hands them over unchecked and its result is typed from
// `ps` themselves, so a positional argument meets the parameter it fills, and every element the spread list `xs`
// may hold meets each parameter it may fill (`xa-gtyp-chk-apply-rest-claims`). Returns the updated `dyn`.
func xaGtypChkApplyClaims(avs any, aos any, ps any, env any, state any, dyn any) any {
	if ((avs == nil) || (ps == nil)) {
		return dyn
	} else if (alTail(avs) == nil) {
		return xaGtypChkApplyRestClaims(
			xaGtypDeref(alHead(avs), alHead(dyn)),
			func() any { if pairp(aos) { return alHead(aos) }; return nil }(),
			ps,
			env,
			state,
			dyn,
		)
	} else {
		return xaGtypChkApplyClaims(
			alTail(avs),
			func() any { if pairp(aos) { return alTail(aos) }; return nil }(),
			alTail(ps),
			env,
			state,
			xaGtypChkClaimArg(alHead(avs), alHead(ps), state, dyn),
		)
	}
}

// Checks one `apply` argument type `ta` (nil when unknown) against the parameter type `tk` it fills
// (`xa-gtyp-chk-apply-each-claim`).
func xaGtypChkClaimArg(ta any, tk any, state any, dyn any) any {
	return xaGtypChkApplyEachClaim([]any{ta}, tk, state, dyn)
}

// `xa-gtyp-chk-apply-claims` for the spread list of type `lt` and source form `lo` against the parameters `ps` it
// fills: `nil` fills nothing, a literal `(list e1 ... en)` fills them in order (each element typed on its own), a
// `(pair A B)` fills one with `A` and the rest from `B`, a `(list E)` fills each with `E`, a heterogeneous list of
// recorded element types may put any of them anywhere, and any other list holds elements of unknown type.
func xaGtypChkApplyRestClaims(lt any, lo any, ps any, env any, state any, dyn any) any {
	if ((ps == nil) || alEqual(lt, "nil")) {
		return dyn
	} else if (pairp(lo) &&
		symbolp(alHead(lo)) &&
		alEqual(xaBiName(alStr(alHead(lo))), "list") &&
		alTruthy(xaGtypBuiltinHeadP(alStr(alHead(lo)), env, state)) &&
		alTruthy(xaProperListP(lo))) {
		return xaGtypChkApplyLitClaims(alTail(lo), ps, env, state, dyn)
	} else if (pairp(lt) &&
		alEqual(alHead(lt), "g") &&
		alEqual(nth(1, lt), "pair") &&
		alEqual(xaListLen(nth(2, lt)), 2)) {
		dyn1 := xaGtypChkClaimArg(nth(0, nth(2, lt)), alHead(ps), state, dyn)
		return xaGtypChkApplyRestClaims(
			xaGtypDeref(nth(1, nth(2, lt)), alHead(dyn1)),
			nil,
			alTail(ps),
			env,
			state,
			dyn1,
		)
	} else if (pairp(lt) &&
		alEqual(alHead(lt), "g") &&
		alEqual(nth(1, lt), "list") &&
		alEqual(xaListLen(nth(2, lt)), 1)) {
		return xaGtypChkApplySameClaims([]any{alHead(nth(2, lt))}, ps, state, dyn)
	} else if (pairp(lt) &&
		alEqual(alHead(lt), "h") &&
		alEqual(nth(1, lt), "list") &&
		pairp(xaNthSafe(2, lt))) {
		return xaGtypChkApplySameClaims(nth(2, lt), ps, state, dyn)
	} else {
		return xaGtypChkApplySameClaims([]any{nil}, ps, state, dyn)
	}
}

// Types each element form of a literal spread list in `env` and checks it against the parameter it fills.
func xaGtypChkApplyLitClaims(es any, ps any, env any, state any, dyn any) any {
	if ((es == nil) || (ps == nil)) {
		return dyn
	} else {
		er := xaGtypEval(alHead(es), env, nil, state, dyn)
		return xaGtypChkApplyLitClaims(
			alTail(es),
			alTail(ps),
			env,
			state,
			xaGtypChkClaimArg(alHead(er), alHead(ps), state, alTail(er)),
		)
	}
}

// Checks every possible spread-list element type in `ets` (nil when unknown) against every parameter in `ps`.
func xaGtypChkApplySameClaims(ets any, ps any, state any, dyn any) any {
	if (ps == nil) {
		return dyn
	} else {
		return xaGtypChkApplySameClaims(
			ets,
			alTail(ps),
			state,
			xaGtypChkApplyEachClaim(ets, alHead(ps), state, dyn),
		)
	}
}

// Checks the possible types `ets` (nil when unknown) of the value `apply` passes to a parameter of type `tk`, as a
// direct call checks its argument. A parameter making a definite effect claim (`xa-gtyp-eff-claim-p`) is unified with
// each of them and raises the direct call's type error on a mismatch. Any other parameter is unified with all of them
// in turn (`xa-gtyp-apply-soft-loop`), so its open variables, such as the `A` of `(def (id A) ((x A)) -> A x)`, are
// bound to the types they receive: `(apply id (list r))` then types as `r` does, never as an open variable a later
// use could claim as `(Router !pure)` while `r` is an `(Router !io)` or unknown.
func xaGtypChkApplyEachClaim(ets any, tk any, state any, dyn any) any {
	if (alTruthy(xaGtypEffClaimP([]any{tk}, alHead(dyn), 0)) ||
		alTruthy(xaGtypChkApplySinks(ets, tk, state, dyn))) {
		return xaGtypChkApplyHardLoop(ets, tk, state, dyn)
	} else {
		return xaGtypApplySoftLoop(ets, tk, dyn, dyn)
	}
}

// Rejects an `apply` value of `ets` that would fill a bottom slot of the parameter type `tk`
// (`xa-gtyp-chk-bot-sinks`); returns nil when none does.
func xaGtypChkApplySinks(ets any, tk any, state any, dyn any) any {
	if (ets == nil) {
		return nil
	} else {
		_bs := xaGtypChkBotSinks("apply", []any{alHead(ets)}, []any{tk}, state, dyn)
		return xaGtypChkApplySinks(alTail(ets), tk, state, dyn)
	}
}

// Worker of `xa-gtyp-chk-apply-each-claim` for a claiming parameter type `tk`.
func xaGtypChkApplyHardLoop(ets any, tk any, state any, dyn any) any {
	if (ets == nil) {
		return dyn
	} else {
		return xaGtypChkApplyHardLoop(
			alTail(ets),
			tk,
			state,
			xaGtypChkArgPairs("apply", []any{alHead(ets)}, []any{tk}, state, dyn),
		)
	}
}

// Worker of `xa-gtyp-chk-apply-each-claim` for a non-claiming parameter type `tk`: unifies it with each of `ets` in
// turn (an unknown one binds its open variables to `any`, `xa-gtyp-absorb-unk-deep`). A type that does not fit, a
// mismatch `apply` leaves to the callee's runtime guards, drops the bindings made since `dyn0` and binds the open
// variables of `tk` to `any` instead, so no single element type stands for values of another type.
func xaGtypApplySoftLoop(ets any, tk any, dyn0 any, dyn any) any {
	if (ets == nil) {
		return dyn
	} else {
		ur := xaGtypCompatOne(alHead(ets), tk, dyn)
		if alTruthy(alHead(ur)) {
			return xaGtypApplySoftLoop(alTail(ets), tk, dyn0, alTail(ur))
		} else {
			return alCons(xaGtypAbsorbUnkDeep(tk, alHead(dyn0)), alTail(dyn))
		}
	}
}

// Type inference and checking for higher-order builtins (`funcall`, `apply`, `pmap-vec`,
// `pmap`, `pfold`); returns `nil` if unhandled. `apply` is routed through the same callee-type path as
// `funcall` (checked against the callee's own parameter list, since the spread list hides the arity), so an
// effectful callback extracted from a container still demands its capability instead of escaping unchecked;
// its arguments meet the parameters they fill first (`xa-gtyp-chk-apply-claims`).
func xaGtypEvalHoBi(hn any, argc any, args_orig any, arg_vals any, env any, state any, dyn any) any {
	if (alEqual(hn, "funcall") && pairp(arg_vals)) {
		_sl0 := func() any { if pairp(args_orig) { return xaGtypChkStrictLamArgs([]any{alHead(args_orig)}, nil, state, dyn) }; return true }()
		return xaGtypCallFnType(
			"funcall",
			alHead(arg_vals),
			alTail(arg_vals),
			func() any { if pairp(args_orig) { return alTail(args_orig) }; return nil }(),
			env,
			state,
			dyn,
		)
	} else if (alEqual(hn, "apply") &&
		alEqual(argc, 2) &&
		(!(xaGtypApplyVecElem(args_orig, arg_vals, env, state, alHead(dyn)) == nil))) {
		return alCons([]any{
			"g",
			"vec",
			[]any{alHead(xaGtypApplyVecElem(args_orig, arg_vals, env, state, alHead(dyn)))},
		}, dyn)
	} else if (alEqual(hn, "apply") &&
		pairp(arg_vals) &&
		alTruthy(func() any {
			ft0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
			return (pairp(ft0) && alEqual(alHead(ft0), "fn"))
		}())) {
		ft := xaGtypDeref(alHead(arg_vals), alHead(dyn))
		_sl0 := func() any { if pairp(args_orig) { return xaGtypChkStrictLamArgs([]any{alHead(args_orig)}, nil, state, dyn) }; return true }()
		dyn1 := xaGtypChkApplyClaims(
			alTail(arg_vals),
			func() any { if pairp(args_orig) { return alTail(args_orig) }; return nil }(),
			nth(1, ft),
			env,
			state,
			dyn,
		)
		return xaGtypCallFnType("apply", ft, nth(1, ft), nil, env, state, dyn1)
	} else if ((alEqual(hn, "pmap-vec") || alEqual(hn, "pmap")) && alEqual(argc, 2)) {
		ctor := func() any { if alEqual(hn, "pmap-vec") { return "vec" }; return "list" }()
		gid := alTail(dyn)
		ua := []any{"uv", gid}
		ub := []any{"uv", (gid + 1)}
		fexp := []any{"fn", []any{ua}, ub}
		cexp := []any{"g", ctor, []any{ua}}
		dyn1 := alCons(alHead(dyn), (gid + 2))
		dyn2 := xaGtypChkArgPairs(hn, arg_vals, []any{fexp, cexp}, state, dyn1)
		_sl := xaGtypChkStrictLamArgs(args_orig, []any{fexp, cexp}, state, dyn2)
		dyn3 := xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, []any{fexp, cexp}, env, state, dyn2)
		_wp := xaGtypChkWorkerPure(hn, alHead(arg_vals), state, dyn3)
		rb := xaGtypResolveEval(ub, alHead(dyn3), nil)
		if ((rb == nil) || (xaGtypOwnUvOrNil(rb, (gid + 1)) == nil)) {
			return alCons(ctor, dyn3)
		} else {
			return alCons([]any{"g", ctor, []any{rb}}, dyn3)
		}
	} else if (alEqual(hn, "pfold") && alEqual(argc, 4)) {
		gid := alTail(dyn)
		ua := []any{"uv", gid}
		ub := []any{"uv", (gid + 1)}
		uacc := []any{"uv", (gid + 2)}
		uret := []any{"uv", (gid + 3)}
		fexp := []any{"fn", []any{ua}, ub}
		cexp := []any{"fn", []any{uacc, ub}, uret}
		dyn0 := alCons(alHead(dyn), (gid + 4))
		txs := xaGtypVnUnindex(xaGtypDeref(nth(3, arg_vals), alHead(dyn0)))
		dyn1 := func() any {
			if (alEqual(txs, "i64-vec") || alEqual(txs, "i32-vec") || alEqual(txs, "u8-vec")) {
				return xaGtypChkArgPairs(hn, []any{"i64"}, []any{ua}, state, dyn0)
			} else if (alEqual(txs, "f64-vec") || alEqual(txs, "f32-vec")) {
				return xaGtypChkArgPairs(hn, []any{"f64"}, []any{ua}, state, dyn0)
			} else if ((txs == nil) || (pairp(txs) && alEqual(alHead(txs), "uv"))) {
				return alCons(xaGtypAbsorbUnkDeep(ua, alHead(dyn0)), alTail(dyn0))
			} else {
				return dyn0
			}
		}()
		xexp := func() any {
			if (alEqual(txs, "vec") ||
				(pairp(txs) && alEqual(alHead(txs), "h") && alEqual(nth(1, txs), "vec")) ||
				(pairp(txs) &&
					alEqual(alHead(txs), "g") &&
					(alEqual(nth(1, txs), "vec") || alEqual(nth(1, txs), "tuple")))) {
				return []any{"g", "vec", []any{ua}}
			} else if (alEqual(txs, "list") ||
				alEqual(txs, "pair") ||
				alEqual(txs, "nil") ||
				(pairp(txs) && alEqual(alHead(txs), "h") && alEqual(nth(1, txs), "list")) ||
				(pairp(txs) &&
					alEqual(alHead(txs), "g") &&
					(alEqual(nth(1, txs), "list") || alEqual(nth(1, txs), "pair")))) {
				return []any{"g", "list", []any{ua}}
			} else if (alTruthy(xaGtypPackedVecStrP(txs)) ||
				(txs == nil) ||
				alEqual(txs, "__err__") ||
				(pairp(txs) && alEqual(alHead(txs), "uv"))) {
				return nil
			} else {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to pfold expected vec/list/packed-vec, got ", xaGtypFmtEval(txs, alHead(dyn1), nil)))))
			}
		}()
		exps := []any{fexp, cexp, uacc, xexp}
		dyn2 := xaGtypChkArgPairs(hn, arg_vals, exps, state, dyn1)
		_sl := xaGtypChkStrictLamArgs(args_orig, exps, state, dyn2)
		dyn3 := xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, exps, env, state, dyn2)
		_wp := xaGtypChkWorkersPure(hn, []any{nth(0, arg_vals), nth(1, arg_vals)}, state, dyn3)
		tinit0 := xaGtypResolveEval(uacc, alHead(dyn3), nil)
		tinit := xaGtypOwnUvOrNil(tinit0, (gid + 2))
		tret0 := xaGtypResolveEval(uret, alHead(dyn3), nil)
		tret := xaGtypOwnUvOrNil(tret0, (gid + 3))
		dyn4 := func() any {
			if ((!(tret == nil)) && (!(alEqual(tret, "__err__")))) {
				gid4 := alTail(dyn3)
				uret2 := []any{"uv", gid4}
				cexp2 := []any{"fn", []any{tret, xaGtypResolveEval(ub, alHead(dyn3), nil)}, uret2}
				c0 := nth(1, args_orig)
				dyn4a := alCons(alHead(dyn3), (gid4 + 1))
				if (pairp(c0) && symbolp(alHead(c0)) && alEqual(alStr(alHead(c0)), "lambda")) {
					return xaGtypRefineLambdaArgs(hn, []any{c0}, []any{nth(1, arg_vals)}, []any{cexp2}, env, state, dyn4a)
				} else {
					return xaGtypChkArgPairs(hn, []any{nth(1, arg_vals)}, []any{cexp2}, state, dyn4a)
				}
			} else {
				return dyn3
			}
		}()
		if alEqual(tinit, "__err__") {
			return alCons(tret, dyn4)
		} else if alEqual(tret, "__err__") {
			return alCons(tinit, dyn4)
		} else if (tinit == nil) {
			return alCons(func() any { if alTruthy(xaGtypClaimBotP([]any{tret}, alHead(dyn4))) { return nil }; return tret }(), dyn4)
		} else if (tret == nil) {
			return alCons(func() any { if alTruthy(xaGtypClaimBotP([]any{tinit}, alHead(dyn4))) { return nil }; return tinit }(), dyn4)
		} else {
			ur := xaGtypUnifyOne(tinit, tret, dyn4)
			if alTruthy(alHead(ur)) {
				dyn5 := alTail(ur)
				return alCons(xaGtypBotKeep(tinit, tret, alHead(dyn5)), dyn5)
			} else {
				ur2 := xaGtypUnifyOne(tret, tinit, dyn4)
				if alTruthy(alHead(ur2)) {
					dyn5 := alTail(ur2)
					return alCons(xaGtypBotKeep(tret, tinit, alHead(dyn5)), dyn5)
				} else {
					return alCons([]any{"u", tinit, tret}, dyn4)
				}
			}
		}
	} else {
		return nil
	}
}

// Evaluates a call site in the generic typechecker and forwards its result to the same charged continuation.
func xaGtypApplyCall(hn any, args_orig any, arg_vals any, env any, kstk any, state any, dyn any) any {
	res := xaGtypApplyCallVal(hn, args_orig, arg_vals, env, state, dyn)
	if ((kstk == nil) && (alVecRef(state, 8) == nil)) {
		return res
	} else {
		return xaGtypCont(alHead(res), env, kstk, state, alTail(res))
	}
}

// Collects unification variable ids present in a call's instantiated parameter types `iptypes` into an AVL set.
func xaGtypCollectUvsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (!pairp(x)) {
			return xaGtypCollectUvsLoop(rem, acc)
		} else if alEqual(alHead(x), "uv") {
			return xaGtypCollectUvsLoop(rem, xaAvlPut(alStr(nth(1, x)), true, acc))
		} else {
			return xaGtypCollectUvsLoop(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		}
	}
}

// Replaces any unbound UV in `uvset` (introduced by an untyped `nil` call argument) with `nil` (`any`) in a resolved return type.
func xaGtypEraseUvsetEval(t0 any, uvset any, kstk any) any {
	if (!pairp(t0)) {
		return xaGtypEraseUvsetCont(t0, uvset, kstk)
	} else if alEqual(alHead(t0), "uv") {
		return xaGtypEraseUvsetCont(
			func() any { if alTruthy(xaSbHasP(alStr(nth(1, t0)), uvset)) { return nil }; return t0 }(),
			uvset,
			kstk,
		)
	} else if (alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m")) {
		as := nth(2, t0)
		if (as == nil) {
			return xaGtypEraseUvsetCont(t0, uvset, kstk)
		} else {
			return xaGtypEraseUvsetEval(
				alHead(as),
				uvset,
				alCons([]any{0, alHead(t0), nth(1, t0), nil, alTail(as)}, kstk),
			)
		}
	} else if alEqual(alHead(t0), "fn") {
		ps := nth(1, t0)
		rt := nth(2, t0)
		ef := xaGtypFnEff(t0)
		if (ps == nil) {
			return xaGtypEraseUvsetEval(rt, uvset, alCons([]any{2, nil, ef}, kstk))
		} else {
			return xaGtypEraseUvsetEval(alHead(ps), uvset, alCons([]any{1, nil, alTail(ps), rt, ef}, kstk))
		}
	} else if alEqual(alHead(t0), "values") {
		ts := nth(1, t0)
		if (ts == nil) {
			return xaGtypEraseUvsetCont(t0, uvset, kstk)
		} else {
			return xaGtypEraseUvsetEval(
				alHead(ts),
				uvset,
				alCons([]any{5, nil, alTail(ts), xaNthSafe(2, t0)}, kstk),
			)
		}
	} else if alEqual(alHead(t0), "?") {
		return xaGtypEraseUvsetEval(nth(1, t0), uvset, alCons([]any{6}, kstk))
	} else if alTruthy(xaGtypOrP(t0)) {
		ms := nth(1, t0)
		return xaGtypEraseUvsetEval(alHead(ms), uvset, alCons([]any{9, nil, alTail(ms)}, kstk))
	} else if alEqual(alHead(t0), "u") {
		return xaGtypEraseUvsetEval(nth(1, t0), uvset, alCons([]any{3, nth(2, t0)}, kstk))
	} else if alEqual(alHead(t0), "vn") {
		return xaGtypEraseUvsetEval(
			nth(2, t0),
			uvset,
			alCons([]any{10, nth(1, t0), nth(3, t0), xaNthSafe(4, t0)}, kstk),
		)
	} else {
		return xaGtypEraseUvsetCont(t0, uvset, kstk)
	}
}

// Continuation dispatcher for `xa-gtyp-erase-uvset-eval`.
func xaGtypEraseUvsetCont(val any, uvset any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(3, fr))
			rest := nth(4, fr)
			if (rest == nil) {
				return xaGtypEraseUvsetCont([]any{nth(1, fr), nth(2, fr), reverse(ndone)}, uvset, rem)
			} else {
				return xaGtypEraseUvsetEval(
					alHead(rest),
					uvset,
					alCons([]any{0, nth(1, fr), nth(2, fr), ndone, alTail(rest)}, rem),
				)
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(1, fr))
			rest := nth(2, fr)
			if (rest == nil) {
				return xaGtypEraseUvsetEval(nth(3, fr), uvset, alCons([]any{2, reverse(ndone), nth(4, fr)}, rem))
			} else {
				return xaGtypEraseUvsetEval(
					alHead(rest),
					uvset,
					alCons([]any{1, ndone, alTail(rest), nth(3, fr), nth(4, fr)}, rem),
				)
			}
		} else if alEqual(kind, 2) {
			return xaGtypEraseUvsetCont(xaGtypMkFn(nth(1, fr), val, nth(2, fr)), uvset, rem)
		} else if alEqual(kind, 3) {
			return xaGtypEraseUvsetEval(nth(1, fr), uvset, alCons([]any{4, val}, rem))
		} else if alEqual(kind, 4) {
			return xaGtypEraseUvsetCont([]any{"u", nth(1, fr), val}, uvset, rem)
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			rest := nth(2, fr)
			expl := nth(3, fr)
			if (rest == nil) {
				return xaGtypEraseUvsetCont(
					func() any { if alTruthy(expl) { return []any{"values", reverse(ndone), true} }; return []any{"values", reverse(ndone)} }(),
					uvset,
					rem,
				)
			} else {
				return xaGtypEraseUvsetEval(alHead(rest), uvset, alCons([]any{5, ndone, alTail(rest), expl}, rem))
			}
		} else if alEqual(kind, 9) {
			ndone := alCons(val, nth(1, fr))
			rest := nth(2, fr)
			if (rest == nil) {
				return xaGtypEraseUvsetCont(xaGtypMkOr(reverse(ndone)), uvset, rem)
			} else {
				return xaGtypEraseUvsetEval(alHead(rest), uvset, alCons([]any{9, ndone, alTail(rest)}, rem))
			}
		} else if alEqual(kind, 10) {
			return xaGtypEraseUvsetCont(xaGtypMkVnK(nth(1, fr), val, nth(2, fr), nth(3, fr)), uvset, rem)
		} else {
			return xaGtypEraseUvsetCont(xaGtypMkOpt(val), uvset, rem)
		}
	}
}

// Explicit-stack walk pairing an instantiated type `pt` with an actual type, classifying the occurrences of the
// unification variable `uid` in `pt`: 0 none, 1 every occurrence meets bottom ("__err__"), 2 some may hold a value.
// Occurrences under constructors other than `"g"` (functions, maps, unions, ...) conservatively count as values.
func xaGtypOccBotLoop(stk any, uid any, subst any, st any) any {
	if ((stk == nil) || alEqual(st, 2)) {
		return st
	} else {
		pt := alHead(alHead(stk))
		at := alTail(alHead(stk))
		rem := alTail(stk)
		if (pairp(pt) && alEqual(alHead(pt), "uv")) {
			if alEqual(nth(1, pt), uid) {
				return xaGtypOccBotLoop(
					rem,
					uid,
					subst,
					func() any { if alEqual(xaGtypDeref(at, subst), "__err__") { return func() any { if alEqual(st, 0) { return 1 }; return st }() }; return 2 }(),
				)
			} else {
				return xaGtypOccBotLoop(rem, uid, subst, st)
			}
		} else if (pairp(pt) && alEqual(alHead(pt), "?")) {
			d := xaGtypDeref(at, subst)
			if (alEqual(d, "__err__") || alEqual(d, "nil")) {
				return xaGtypOccBotLoop(alCons(alCons(nth(1, pt), "__err__"), rem), uid, subst, st)
			} else if (pairp(d) && alEqual(alHead(d), "?")) {
				return xaGtypOccBotLoop(alCons(alCons(nth(1, pt), nth(1, d)), rem), uid, subst, st)
			} else {
				return xaGtypOccBotLoop(alCons(alCons(nth(1, pt), d), rem), uid, subst, st)
			}
		} else if (pairp(pt) && alEqual(alHead(pt), "g")) {
			d := xaGtypDeref(at, subst)
			pargs := nth(2, pt)
			if alEqual(d, "__err__") {
				return xaGtypOccBotLoop(xaGtypPushPairs(pargs, pargs, rem), uid, subst, st)
			} else if (pairp(d) &&
				alEqual(alHead(d), "g") &&
				alEqual(nth(1, d), nth(1, pt)) &&
				alEqual(xaListLen(nth(2, d)), xaListLen(pargs))) {
				return xaGtypOccBotLoop(xaGtypPushPairs(pargs, nth(2, d), rem), uid, subst, st)
			} else {
				return xaGtypOccBotLoop(xaGtypOccUnknown(pargs, rem), uid, subst, st)
			}
		} else if (pairp(pt) && alTruthy(xaGtypOccursP(uid, []any{pt}, nil))) {
			return 2
		} else {
			return xaGtypOccBotLoop(rem, uid, subst, st)
		}
	}
}

// Pairs every sub-type with `nil` (an unknown actual) for `xa-gtyp-occ-bot-loop`.
func xaGtypOccUnknown(pts any, stk any) any {
	if (pts == nil) {
		return stk
	} else {
		return xaGtypOccUnknown(alTail(pts), alCons(alCons(alHead(pts), nil), stk))
	}
}

// Lists the names in `qs` whose marker variables ("p:<q>") in a return template meet bottom at every occurrence
// of an inferred body type.
func xaGtypBotQs(qs any, template any, inf any, acc any) any {
	if (qs == nil) {
		return reverse(acc)
	} else {
		return xaGtypBotQs(
			alTail(qs),
			template,
			inf,
			func() any { if alEqual(xaGtypOccBotLoop([]any{alCons(template, inf)}, alCat("p:", alHead(qs)), nil, 0), 1) { return alCons(alHead(qs), acc) }; return acc }(),
		)
	}
}

// Maps every type parameter name of a return type to its marker variable ("uv" "p:<q>") for return templates.
func xaGtypMarkerTmap(qs any, tmap any) any {
	if (qs == nil) {
		return tmap
	} else {
		return xaGtypMarkerTmap(alTail(qs), xaAvlPut(alHead(qs), []any{"uv", alCat("p:", alHead(qs))}, tmap))
	}
}

// Lists the type parameter names bound in a (possibly empty) type-parameter map.
func xaGtypTmapNames(tmap any) any {
	if (tmap == nil) {
		return nil
	} else {
		return mapKeys(tmap)
	}
}

// The type-parameter names a polymorphic function's signature may use: module-wide data/struct parameters plus its
// own explicit `(def (name tp ...) ...)` parameters.
func xaGtypFnTparamSet(fn any, st0 any) any {
	return xaStrListToAvl(xaSbGetVal(alCat(" ?gfntp:", fn), st0), xaSbGetVal(" ?all_tparams", st0))
}

// Probes a polymorphic body's result with selected parameters overridden to bottom, reusing its mutability facts. The
// probe's substitution carries `" ?probe"`: it only computes bottom flags, so bottom sink checks stay off there.
func xaGtypProbeBody(fn any, funs any, ft2 any, st0 any, msets any, grtbl any, tmap any, wlim any, w any) any {
	frec := xaSbGetVal(fn, funs)
	rawps := alHead(xaSbGetVal(alCat(" ?gfn:", fn), st0))
	body := nth(3, frec)
	sktmap := xaGtypSkolemTmap(xaSbGetVal(alCat(" ?gfntp:", fn), st0), nil)
	ptmap := xaGtypTmapMerge(xaGtypTmapNames(tmap), tmap, sktmap)
	ptypes := xaGtypRawList(rawps, ptmap, st0, nil)
	env0 := xaGtypEnvBindParams(nth(2, frec), ptypes, alCons(nil, nil))
	state := xaGtypMakeState(fn, funs, ft2, st0, alGet(msets, fn), grtbl, true, sktmap, wlim)
	d0 := xaGtypInitDyn(st0, wlim, w)
	er := xaGtypEval(
		xaTypLastExpr(body),
		env0,
		nil,
		state,
		alCons(xaAvlPut(" ?probe", true, alHead(d0)), alTail(d0)),
	)
	return alCons(xaGtypResolveEval(alHead(er), alHead(alTail(er)), nil), func() any { if (wlim == nil) { return w }; return alTail(alTail(er)) }())
}

// Copies the entries named in `ks` from `src` over `dst`.
func xaGtypTmapMerge(ks any, src any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		return xaGtypTmapMerge(alTail(ks), src, xaAvlPut(alHead(ks), alTail(xaAvlGet(alHead(ks), src)), dst))
	}
}

// Keeps parameters whose result slots stay bottom when every corresponding input slot is bottom.
func xaGtypPresQs(qs any, bot any, template any, fn any, funs any, ft2 any, st0 any, msets any, grtbl any, acc any, wlim any, w any) any {
	if (qs == nil) {
		return alCons(reverse(acc), w)
	} else if alTruthy(member(alHead(qs), bot)) {
		return xaGtypPresQs(
			alTail(qs),
			bot,
			template,
			fn,
			funs,
			ft2,
			st0,
			msets,
			grtbl,
			alCons(alHead(qs), acc),
			wlim,
			w,
		)
	} else {
		pr := xaGtypProbeBody(fn, funs, ft2, st0, msets, grtbl, xaAvlPut(alHead(qs), "__err__", nil), wlim, w)
		inf := alHead(pr)
		return xaGtypPresQs(
			alTail(qs),
			bot,
			template,
			fn,
			funs,
			ft2,
			st0,
			msets,
			grtbl,
			func() any { if alEqual(xaGtypOccBotLoop([]any{alCons(template, inf)}, alCat("p:", alHead(qs)), nil, 0), 1) { return alCons(alHead(qs), acc) }; return acc }(),
			wlim,
			alTail(pr),
		)
	}
}

// Re-probes each function with surviving bottom flags, in order, without rewriting unchanged entries.
func xaGtypFlagsRound(cands any, funs any, ft2 any, st0 any, msets any, grtbl any, changed any, wlim any, w any) any {
	if (cands == nil) {
		return []any{grtbl, changed, w}
	} else {
		c := alHead(cands)
		fn := nth(0, c)
		template := nth(1, c)
		bkey := nth(3, c)
		pkey := nth(4, c)
		bot0 := xaSbGetVal(bkey, grtbl)
		pres0 := xaSbGetVal(pkey, grtbl)
		if ((bot0 == nil) && (pres0 == nil)) {
			return xaGtypFlagsRound(alTail(cands), funs, ft2, st0, msets, grtbl, changed, wlim, w)
		} else {
			bp := func() any { if (bot0 == nil) { return alCons(nil, w) }; return xaGtypProbeBody(fn, funs, ft2, st0, msets, grtbl, nil, wlim, w) }()
			bot1 := func() any { if (bot0 == nil) { return nil }; return xaGtypBotQs(bot0, template, alHead(bp), nil) }()
			pr := xaGtypPresQs(pres0, bot1, template, fn, funs, ft2, st0, msets, grtbl, nil, wlim, alTail(bp))
			pres1 := alHead(pr)
			bchg := (!(alEqual(bot0, bot1)))
			pchg := (!(alEqual(pres0, pres1)))
			gr1 := func() any { if alTruthy(bchg) { return xaSbPut(bkey, bot1, grtbl) }; return grtbl }()
			gr2 := func() any { if alTruthy(pchg) { return xaSbPut(pkey, pres1, gr1) }; return gr1 }()
			return xaGtypFlagsRound(
				alTail(cands),
				funs,
				ft2,
				st0,
				msets,
				gr2,
				alOr(changed, func() any { return alOr(bchg, func() any { return pchg }) }),
				wlim,
				alTail(pr),
			)
		}
	}
}

// Iterates optimistic bottom flags to convergence, or drops all flags at the round cap.
func xaGtypFlagsFix(cands any, funs any, ft2 any, st0 any, msets any, grtbl any, rounds any, wlim any, w any) any {
	if (rounds > 64) {
		return alCons(xaGtypFlagsClear(cands, grtbl), w)
	} else {
		r := xaGtypFlagsRound(cands, funs, ft2, st0, msets, grtbl, nil, wlim, w)
		if alTruthy(nth(1, r)) {
			return xaGtypFlagsFix(cands, funs, ft2, st0, msets, nth(0, r), (rounds + 1), wlim, nth(2, r))
		} else {
			return alCons(nth(0, r), nth(2, r))
		}
	}
}

// Drops the bottom flags of every candidate when the fixpoint fails to converge.
func xaGtypFlagsClear(cands any, grtbl any) any {
	if (cands == nil) {
		return grtbl
	} else {
		c := alHead(cands)
		return xaGtypFlagsClear(alTail(cands), xaSbPut(nth(4, c), nil, xaSbPut(nth(3, c), nil, grtbl)))
	}
}

// Seeds the optimistic fixpoint: every return-template parameter starts flagged both bottom and bottom-preserving.
func xaGtypFlagsSeed(cands any, grtbl any) any {
	if (cands == nil) {
		return grtbl
	} else {
		c := alHead(cands)
		return xaGtypFlagsSeed(
			alTail(cands),
			xaSbPut(nth(4, c), nth(2, c), xaSbPut(nth(3, c), nth(2, c), grtbl)),
		)
	}
}

// Collects polymorphic return templates and their flag keys in declaration order.
func xaGtypFlagCands(names any, funs any, st0 any, grtbl any, decl any, acc any) any {
	return xaGtypFlagCandsIdx(names, funs, st0, xaSbGetVal(" ?gfn-index", st0), grtbl, decl, acc)
}

// Indexed inner loop for `xa-gtyp-flag-cands` reusing `" ?gfn-index"` to avoid per-function key concatenation.
func xaGtypFlagCandsIdx(names any, funs any, st0 any, gidx any, grtbl any, decl any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fn := alHead(names)
		ghit := func() any { if (gidx == nil) { return xaSbGetVal(alCat(" ?gfn:", fn), st0) }; return alGet(gidx, fn) }()
		rawret := func() any { if (ghit == nil) { return nil }; return alTail(ghit) }()
		inf := func() any { if (alTruthy(decl) || alTruthy(rawret)) { return nil }; return xaSbGetVal(fn, grtbl) }()
		raw := func() any {
			if alTruthy(decl) {
				return rawret
			} else if alTruthy(inf) {
				return alHead(ghit)
			} else {
				return nil
			}
		}()
		if ((ghit == nil) || (raw == nil) || (nth(3, alGet(funs, fn)) == nil)) {
			return xaGtypFlagCandsIdx(alTail(names), funs, st0, gidx, grtbl, decl, acc)
		} else {
			alltp := xaGtypFnTparamSet(fn, st0)
			qs := xaGtypTmapNames(alHead(xaGtypFreshTmapLoop([]any{raw}, alltp, nil, 0)))
			c := func() any {
				if (qs == nil) {
					return nil
				} else {
					tm := xaGtypMarkerTmap(qs, nil)
					tpl := func() any { if alTruthy(decl) { return xaGtypRawEval(raw, tm, st0, nil) }; return nth(0, xaGtypFreshUvsEval(inf, tm, nil, nil, 0)) }()
					return []any{fn, tpl, qs, alCat(" ?bot:", fn), alCat(" ?pres:", fn)}
				}
			}()
			return xaGtypFlagCandsIdx(
				alTail(names),
				funs,
				st0,
				gidx,
				grtbl,
				decl,
				func() any { if (c == nil) { return acc }; return alCons(c, acc) }(),
			)
		}
	}
}

// Instantiates a polymorphic callee's result: a parameter whose result slots its body proves empty becomes bottom,
// and so does a bottom-preserving parameter whose every argument slot is bottom; the rest keep their variables.
func xaGtypCallRetTmap(hn any, tmap any, iptypes any, arg_vals any, subst any, grtbl any) any {
	if (tmap == nil) {
		return nil
	} else {
		bot := xaSbGetVal(alCat(" ?bot:", hn), grtbl)
		pres := xaSbGetVal(alCat(" ?pres:", hn), grtbl)
		return xaGtypCallRetPres(pres, iptypes, arg_vals, subst, xaGtypCallRetBot(bot, tmap))
	}
}

// Binds every body-proven bottom parameter to "__err__".
func xaGtypCallRetBot(qs any, tmap any) any {
	if (qs == nil) {
		return tmap
	} else {
		return xaGtypCallRetBot(alTail(qs), xaAvlPut(alHead(qs), "__err__", tmap))
	}
}

// Binds a bottom-preserving parameter to "__err__" when its variable is still unbound and all of its argument slots
// are bottom.
func xaGtypCallRetPres(qs any, iptypes any, arg_vals any, subst any, tmap any) any {
	if (qs == nil) {
		return tmap
	} else {
		hit := xaAvlGet(alHead(qs), tmap)
		u := func() any { if (hit == nil) { return nil }; return alTail(hit) }()
		d := func() any { if (pairp(u) && alEqual(alHead(u), "uv")) { return xaGtypDeref(u, subst) }; return nil }()
		allbot := (pairp(d) &&
			alEqual(alHead(d), "uv") &&
			alEqual(xaGtypOccBotLoop(xaGtypPushPairs(iptypes, arg_vals, nil), nth(1, u), subst, 0), 1))
		return xaGtypCallRetPres(
			alTail(qs),
			iptypes,
			arg_vals,
			subst,
			func() any { if alTruthy(allbot) { return xaAvlPut(alHead(qs), "__err__", tmap) }; return tmap }(),
		)
	}
}

// Erases the call's own unbound type variables in its result (`uvset` built from `terms`) to `any`, so a parameter
// the arguments do not determine and the body does not prove empty never acts as bottom in a later join.
func xaGtypEraseCallUvs(r0 any, terms any) any {
	if (!pairp(r0)) {
		return r0
	} else {
		uvset := xaGtypCollectUvsLoop(terms, nil)
		if (uvset == nil) {
			return r0
		} else {
			return xaGtypEraseUvsetEval(r0, uvset, nil)
		}
	}
}

// Extracts each thunk's primary return type for `__xa_par_vec` so `par-let` bindings preserve static types as a tuple.
func xaGtypParVecSlots(arg_vals any, subst any, acc any) any {
	if (arg_vals == nil) {
		return []any{"g", "tuple", reverse(acc)}
	} else {
		da := xaGtypDeref(alHead(arg_vals), subst)
		return xaGtypParVecSlots(
			alTail(arg_vals),
			subst,
			alCons(func() any { if (pairp(da) && alEqual(alHead(da), "fn")) { return xaGtypPrimaryType(nth(2, da), subst) }; return nil }(), acc),
		)
	}
}

// Computes optional expected argument types for `vec-set`/`put` so `--strict-types` checks untyped lambda values against concrete container slots.
func xaGtypVecsetStrictExps(args_orig any, arg_vals any, subst any) any {
	t0 := xaGtypDeref(nth(0, arg_vals), subst)
	if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		alEqual(nth(1, t0), "vec") &&
		alEqual(xaListLen(nth(2, t0)), 1)) {
		return []any{nil, nil, alHead(nth(2, t0))}
	} else if (pairp(t0) &&
		alEqual(alHead(t0), "g") &&
		alEqual(nth(1, t0), "map") &&
		alEqual(xaListLen(nth(2, t0)), 2)) {
		return []any{nil, nth(0, nth(2, t0)), nth(1, nth(2, t0))}
	} else if (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "tuple")) {
		idx := nth(1, args_orig)
		ts := nth(2, t0)
		n := xaListLen(ts)
		if (numberp(idx) && (!f64p(idx))) {
			ridx := func() any { if (idx < 0) { return (n + idx) }; return idx }()
			if ((ridx >= 0) && (ridx < n)) {
				return []any{nil, nil, nth(ridx, ts)}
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

// True when every return type in `xs` is bottom (`"__err__"`).
func xaGtypGenUnionAllErrP(xs any) any {
	if (xs == nil) {
		return true
	} else if alEqual(alHead(xs), "__err__") {
		return xaGtypGenUnionAllErrP(alTail(xs))
	} else {
		return nil
	}
}

// True when any return type in `xs` is a multi-value `("values" ...)` term.
func xaGtypGenUnionHasValsP(xs any) any {
	if (xs == nil) {
		return nil
	} else if (pairp(alHead(xs)) && alEqual(alHead(alHead(xs)), "values")) {
		return true
	} else {
		return xaGtypGenUnionHasValsP(alTail(xs))
	}
}

// Joins a list of multi-value return types with `xa-gtyp-join2-strict`.
func xaGtypGenUnionJoinVals(xs any, acc any, dyn any) any {
	if (xs == nil) {
		return alCons(acc, dyn)
	} else {
		jr := xaGtypJoin2Strict(acc, alHead(xs), dyn, true)
		return xaGtypGenUnionJoinVals(alTail(xs), alHead(jr), alTail(jr))
	}
}

// Pre-checks that every closed-union member in `ms` is concrete (not `any` or an open `uv`) and fits a fresh
// instantiation of the 1-arg generic callee described by `spec`, without side effects on failure.
func xaGtypGenUnionFitsP(ms any, spec any, dyn any) any {
	if (ms == nil) {
		return true
	} else {
		dm := xaGtypDeref(alHead(ms), alHead(dyn))
		if ((dm == nil) || (pairp(dm) && alEqual(alHead(dm), "uv"))) {
			return nil
		} else {
			rawps := alVecRef(spec, 1)
			rawret := alVecRef(spec, 2)
			fntps := alVecRef(spec, 4)
			fneff := alVecRef(spec, 5)
			alltp := alVecRef(spec, 6)
			st0 := alVecRef(spec, 11)
			fr0 := xaGtypFreshFromList(fntps, nil, alTail(dyn))
			fr := xaGtypFreshTmapLoop([]any{rawps, rawret}, alltp, alHead(fr0), alTail(fr0))
			tmap1 := alHead(fr)
			dyn1 := alCons(alHead(dyn), alTail(fr))
			iptypes0 := xaGtypRawList(rawps, tmap1, st0, nil)
			iptypes := func() any { if (fneff == nil) { return iptypes0 }; return xaGtypInstEffPtypes(iptypes0, fneff, nil) }()
			fit := xaGtypArgPairsFit([]any{dm}, iptypes, dyn1, 0)
			if (alHead(fit) < 0) {
				return xaGtypGenUnionFitsP(alTail(ms), spec, alTail(fit))
			} else {
				return nil
			}
		}
	}
}

// Evaluates a 1-arg generic call over every member of a closed union `ms` (already proven by
// `xa-gtyp-gen-union-fits-p`), checking effects and generic recheck refs per member and combining all member
// return types into a canonical closed union (or strict join for multi-value returns).
func xaGtypGenUnionEval(ms any, spec any, state any, dyn any, acc any) any {
	if (ms == nil) {
		rets := reverse(acc)
		if (rets == nil) {
			return alCons(nil, dyn)
		} else if alTruthy(xaGtypGenUnionHasValsP(rets)) {
			return xaGtypGenUnionJoinVals(alTail(rets), alHead(rets), dyn)
		} else if alTruthy(xaGtypGenUnionAllErrP(rets)) {
			return alCons("__err__", dyn)
		} else {
			return alCons(xaGtypMkOr(rets), dyn)
		}
	} else {
		hn := alVecRef(spec, 0)
		rawps := alVecRef(spec, 1)
		rawret := alVecRef(spec, 2)
		fhit := alVecRef(spec, 3)
		fntps := alVecRef(spec, 4)
		fneff := alVecRef(spec, 5)
		alltp := alVecRef(spec, 6)
		grhit := alVecRef(spec, 7)
		isinf := alVecRef(spec, 8)
		curfn := alVecRef(spec, 9)
		ft2 := alVecRef(spec, 10)
		st0 := alVecRef(spec, 11)
		grtbl := alVecRef(spec, 12)
		dm := xaGtypDeref(alHead(ms), alHead(dyn))
		av := []any{dm}
		fr0 := xaGtypFreshFromList(fntps, nil, alTail(dyn))
		fr := xaGtypFreshTmapLoop([]any{rawps, rawret}, alltp, alHead(fr0), alTail(fr0))
		tmap1 := alHead(fr)
		dyn1 := alCons(alHead(dyn), alTail(fr))
		iptypes0 := xaGtypRawList(rawps, tmap1, st0, nil)
		iptypes := func() any { if (fneff == nil) { return iptypes0 }; return xaGtypInstEffPtypes(iptypes0, fneff, nil) }()
		dyn2a := alTail(xaGtypArgPairsFit(av, iptypes, dyn1, 0))
		dyn2 := xaGtypEffTpNoteRef(hn, xaGtypTmapNames(tmap1), tmap1, state, dyn2a)
		emap := func() any {
			if (fneff == nil) {
				return nil
			} else {
				return xaGtypBindRetOnly(
					hn,
					rawps,
					fneff,
					st0,
					xaGtypBindEffWork(xaGtypPushEffPairs(iptypes0, av, nil, nil), fneff, alHead(dyn2), nil, nil),
				)
			}
		}()
		_effok := func() any {
			if (fneff == nil) {
				return true
			} else {
				return xaGtypChkCallEffAllowed(
					hn,
					xaGtypEffSubstOne(xaGtypFnCapEff(hn, st0), fneff, emap, alSym("subst"), nil),
					state,
				)
			}
		}()
		rr := func() any {
			if (!(rawret == nil)) {
				rtmap := xaGtypCallRetTmap(hn, tmap1, iptypes, av, alHead(dyn2), grtbl)
				iret0 := xaGtypRawEval(rawret, rtmap, st0, nil)
				iret := func() any { if (fneff == nil) { return iret0 }; return xaGtypRwEffEval(iret0, fneff, emap, alSym("substt"), nil) }()
				r0 := xaGtypResolveEval(iret, alHead(dyn2), nil)
				return alCons(xaGtypEraseCallUvs(r0, alCons(iret, iptypes)), dyn2)
			} else if alTruthy(xaGtypWidenedP(grhit)) {
				return alCons(nil, dyn2)
			} else if (!(grhit == nil)) {
				rtmap := xaGtypCallRetTmap(hn, tmap1, iptypes, av, alHead(dyn2), grtbl)
				ufr := xaGtypFreshUvsEval(grhit, rtmap, nil, nil, alTail(dyn2))
				dyn3 := alCons(alHead(dyn2), nth(2, ufr))
				iret := func() any { if (fneff == nil) { return nth(0, ufr) }; return xaGtypRwEffEval(nth(0, ufr), fneff, emap, alSym("substt"), nil) }()
				r0 := xaGtypResolveEval(iret, alHead(dyn3), nil)
				return alCons(xaGtypEraseCallUvs(r0, []any{iret}), dyn3)
			} else if (alTruthy(isinf) && alEqual(hn, curfn)) {
				return alCons("__err__", dyn2)
			} else {
				rbase := func() any { if (fhit == nil) { return nil }; return xaGtypNormBase(alTail(fhit)) }()
				iret := func() any { if alTruthy(xaTypStypesGenericP(rbase, st0)) { return nil }; return rbase }()
				return alCons(xaGtypResolveEval(iret, alHead(dyn2), nil), dyn2)
			}
		}()
		return xaGtypGenUnionEval(alTail(ms), spec, state, alTail(rr), alCons(alHead(rr), acc))
	}
}

// Attempts per-member checking of a 1-arg generic call on closed-union members `ms`, returning `(ret . dyn)`
// when every member fits or `nil` to fall back to the normal raising path.
func xaGtypGenUnionTry(ms any, spec any, state any, dyn any) any {
	if alTruthy(xaGtypGenUnionFitsP(ms, spec, dyn)) {
		return xaGtypGenUnionEval(ms, spec, state, dyn, nil)
	} else {
		return nil
	}
}

// Rejects a call through a function VALUE that would put an argument value into a bottom slot of the function's
// parameter type (`xa-gtyp-bot-sink-bad-p`): the function was checked or joined assuming that slot empty, as for the
// `(fn ((Opt __err__)) i64)` join of `(mk (None))` and a `pf` trusting `(Opt (Router !pure))`.
func xaGtypChkBotSinks(callee any, args any, fps any, state any, dyn any) any {
	if ((pairp(args) == nil) || (pairp(fps) == nil)) {
		return true
	} else if alTruthy(xaGtypBotSinkBadP(alHead(args), alHead(fps), alHead(dyn))) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(callee, alCat(" expected ", alCat(xaGtypFmtEval(alHead(fps), alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(alHead(args), alHead(dyn), nil)))))))))
	} else {
		return xaGtypChkBotSinks(callee, alTail(args), alTail(fps), state, dyn)
	}
}

// Core generic call-site type inference/checking handling polymorphic user functions, higher-order calls,
// `(future T)` thunks, generic structs/ADTs, tuples, and builtins.
func xaGtypApplyCallVal(hn any, args_orig any, arg_vals0 any, env any, state any, dyn any) any {
	arg_vals := xaGtypPrimaryList(arg_vals0, alHead(dyn), nil)
	hlen := alLen(hn)
	hc0 := func() any { if (hlen > 0) { return alAt(hn, 0) }; return 0 }()
	if (hlen == 0) {
		if pairp(arg_vals) {
			return xaGtypCallFnType(
				"<expr>",
				alHead(arg_vals),
				alTail(arg_vals),
				func() any { if pairp(args_orig) { return alTail(args_orig) }; return nil }(),
				env,
				state,
				dyn,
			)
		} else {
			return alCons(nil, dyn)
		}
	} else if ((hc0 == 95) &&
		alTruthy(func() any {
			if alEqual(hn, "__xa_par_vec") {
				return true
			} else if alEqual(hn, "__xa_par_run") {
				return true
			} else if alEqual(hn, "__xa_par_ref") {
				return true
			} else if alEqual(hn, "__xa_future") {
				return true
			} else if (alEqual(hn, "__xa_b_xa-try") &&
				pairp(arg_vals) &&
				(alTail(arg_vals) == nil) &&
				alTruthy(xaGtypBuiltinHeadP(hn, env, state)) &&
				alTruthy(xaGtypFnArityPosP(alHead(arg_vals), dyn))) {
				return true
			} else {
				return nil
			}
		}())) {
		if alEqual(hn, "__xa_par_vec") {
			_wp := xaGtypChkWorkersPure("par-let", arg_vals, state, dyn)
			return alCons(xaGtypParVecSlots(arg_vals, alHead(dyn), nil), dyn)
		} else if alEqual(hn, "__xa_par_run") {
			return alCons(func() any { if pairp(arg_vals) { return xaGtypDeref(alHead(arg_vals), alHead(dyn)) }; return "vec" }(), dyn)
		} else if alEqual(hn, "__xa_par_ref") {
			if (alEqual(xaListLen(arg_vals), 2) && numberp(nth(1, args_orig)) && (!(f64p(nth(1, args_orig))))) {
				pv := xaGtypDeref(nth(0, arg_vals), alHead(dyn))
				idx := nth(1, args_orig)
				if (pairp(pv) &&
					alEqual(alHead(pv), "g") &&
					alEqual(nth(1, pv), "tuple") &&
					(idx >= 0) &&
					(idx < xaListLen(nth(2, pv)))) {
					return alCons(xaGtypResolveEval(nth(idx, nth(2, pv)), alHead(dyn), nil), dyn)
				} else {
					return alCons(nil, dyn)
				}
			} else {
				return alCons(nil, dyn)
			}
		} else if alEqual(hn, "__xa_future") {
			t0 := func() any { if pairp(arg_vals) { return xaGtypDeref(alHead(arg_vals), alHead(dyn)) }; return nil }()
			_wp := xaGtypChkWorkerPure("future", t0, state, dyn)
			if (pairp(t0) && alEqual(alHead(t0), "fn")) {
				return alCons([]any{"g", "future", []any{xaGtypPrimaryType(nth(2, t0), alHead(dyn))}}, dyn)
			} else {
				return alCons("future", dyn)
			}
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": xa-try expects a 0-argument thunk, got ", alCat(alStr(xaListLen(nth(1, xaGtypDeref(alHead(arg_vals), alHead(dyn))))), "-arg function")))))
		}
	} else if ((hc0 == 120) &&
		alEqual(hn, "xa-try") &&
		pairp(arg_vals) &&
		(alTail(arg_vals) == nil) &&
		alTruthy(xaGtypBuiltinHeadP(hn, env, state)) &&
		alTruthy(xaGtypFnArityPosP(alHead(arg_vals), dyn))) {
		panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": xa-try expects a 0-argument thunk, got ", alCat(alStr(xaListLen(nth(1, xaGtypDeref(alHead(arg_vals), alHead(dyn))))), "-arg function")))))
	} else {
		ebh := xaAvlGet(hn, alHead(env))
		if (!(ebh == nil)) {
			ir := xaGtypEnvLookupInst(alTail(ebh), dyn)
			return xaGtypCallFnType(hn, alHead(ir), arg_vals, args_orig, env, state, alTail(ir))
		} else {
			argc := alLen(arg_vals)
			curfn := alVecRef(state, 0)
			funs := alVecRef(state, 1)
			ft2 := alVecRef(state, 2)
			st0 := alVecRef(state, 3)
			grtbl := alVecRef(state, 5)
			isinf := alVecRef(state, 6)
			ghit := xaGtypRawSignature(hn, state)
			if (alTruthy(xaGtypStdPolyP(hn)) &&
				((alVecRef(state, 13) == nil) || (xaSbGetVal(alCat(" ?user_std:", hn), st0) == nil)) &&
				alTruthy(xaGtypRawsigUntypedP(ghit))) {
				_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
				return xaGtypEvalStdPoly(hn, argc, args_orig, arg_vals, state, dyn)
			} else if (alTruthy(ghit) || alTruthy(xaSbHasP(hn, funs))) {
				grhit := xaSbGetVal(hn, grtbl)
				_ph := xaGtypChkPureHoArgs(hn, arg_vals, state, dyn)
				midx := alVecRef(state, 11)
				mono := func() any { if (alTruthy(ghit) && alTruthy(midx)) { return alGet(midx, hn) }; return nil }()
				if (!(mono == nil)) {
					if (!(argc == alAt(mono, 0))) {
						return alCons(nil, dyn)
					} else {
						iptypes := alAt(mono, 1)
						dyn2 := func() any {
							if alTruthy(alAt(mono, 5)) {
								_sl := func() any { if alTruthy(alVecRef(state, 10)) { return xaGtypChkStrictLamArgs(args_orig, iptypes, state, dyn) }; return true }()
								return dyn
							} else {
								hasc := alAt(mono, 4)
								la := func() any { if alTruthy(hasc) { return xaGtypLitArgs(args_orig, arg_vals, iptypes, env, state, dyn, nil) }; return alCons(arg_vals, dyn) }()
								dyn2a := xaGtypChkArgPairs(hn, alHead(la), iptypes, state, alTail(la))
								_sl := func() any { if alTruthy(alVecRef(state, 10)) { return xaGtypChkStrictLamArgs(args_orig, iptypes, state, dyn2a) }; return true }()
								if alTruthy(hasc) {
									return xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, iptypes, env, state, dyn2a)
								} else {
									return dyn2a
								}
							}
						}()
						if alTruthy(alAt(mono, 2)) {
							return alCons(alAt(mono, 3), dyn2)
						} else if alTruthy(xaGtypWidenedP(grhit)) {
							return alCons(nil, dyn2)
						} else if (!(grhit == nil)) {
							ufr := xaGtypFreshUvsEval(grhit, nil, nil, nil, alTail(dyn2))
							dyn3 := alCons(alHead(dyn2), nth(2, ufr))
							r0 := xaGtypResolveEval(nth(0, ufr), alHead(dyn3), nil)
							return alCons(xaGtypEraseCallUvs(r0, []any{nth(0, ufr)}), dyn3)
						} else if (alTruthy(isinf) && alEqual(hn, curfn)) {
							return alCons("__err__", dyn2)
						} else {
							fhit := xaSbGetVal(hn, ft2)
							rbase := func() any { if (fhit == nil) { return nil }; return xaGtypNormBase(alTail(fhit)) }()
							iret := func() any { if alTruthy(xaTypStypesGenericP(rbase, st0)) { return nil }; return rbase }()
							return alCons(xaGtypResolveEval(iret, alHead(dyn2), nil), dyn2)
						}
					}
				} else if (ghit == nil) {
					fnidx := alVecRef(state, 12)
					fnent := func() any { if (fnidx == nil) { return nil }; return alGet(fnidx, hn) }()
					fhit := func() any { if (!(fnent == nil)) { return nil }; return xaSbGetVal(hn, ft2) }()
					ptypes := func() any {
						if (!(fnent == nil)) {
							return alAt(fnent, 1)
						} else if (fhit == nil) {
							return nil
						} else {
							return xaGtypNormList(alHead(fhit), nil)
						}
					}()
					hasf := ((!(fnent == nil)) || (!(fhit == nil)))
					par := func() any { if (!(fnent == nil)) { return alAt(fnent, 0) }; return xaListLen(ptypes) }()
					_sl := func() any { if alTruthy(alVecRef(state, 10)) { return xaGtypChkStrictLamArgs(args_orig, ptypes, state, dyn) }; return true }()
					dyn1 := func() any {
						if (alTruthy(hasf) && (argc == par) && ((fnent == nil) || (alAt(fnent, 4) == nil))) {
							la := func() any { if ((fnent == nil) || alTruthy(alAt(fnent, 3))) { return xaGtypLitArgs(args_orig, arg_vals, ptypes, env, state, dyn, nil) }; return alCons(arg_vals, dyn) }()
							return xaGtypChkArgPairs(hn, alHead(la), ptypes, state, alTail(la))
						} else {
							return dyn
						}
					}()
					if alTruthy(xaGtypWidenedP(grhit)) {
						return alCons(nil, dyn1)
					} else if (!(grhit == nil)) {
						fr := xaGtypFreshUvsEval(grhit, nil, nil, nil, alTail(dyn1))
						rt := xaGtypResolveEval(nth(0, fr), alHead(dyn1), nil)
						return alCons(rt, alCons(alHead(dyn1), nth(2, fr)))
					} else if (alTruthy(isinf) && alEqual(hn, curfn)) {
						return alCons("__err__", dyn1)
					} else if (!(fnent == nil)) {
						return alCons(alAt(fnent, 2), dyn1)
					} else {
						rbase := func() any { if (fhit == nil) { return nil }; return xaGtypNormBase(alTail(fhit)) }()
						rt := func() any { if alTruthy(xaTypStypesGenericP(rbase, st0)) { return nil }; return rbase }()
						return alCons(rt, dyn1)
					}
				} else {
					rawps := alHead(ghit)
					rawret := alTail(ghit)
					if (!(alEqual(argc, xaListLen(rawps)))) {
						return alCons(nil, dyn)
					} else {
						fhit := xaSbGetVal(hn, ft2)
						fntps := xaSbGetVal(alCat(" ?gfntp:", hn), st0)
						fneff := xaSbGetVal(alCat(" ?gfneff:", hn), st0)
						fr0 := xaGtypFreshFromList(fntps, nil, alTail(dyn))
						alltp := xaSbGetVal(" ?all_tparams", st0)
						fr := xaGtypFreshTmapLoop([]any{rawps, rawret}, alltp, alHead(fr0), alTail(fr0))
						tmap1 := alHead(fr)
						dyn1 := alCons(alHead(dyn), alTail(fr))
						iptypes0 := xaGtypRawList(rawps, tmap1, st0, nil)
						iptypes := func() any { if (fneff == nil) { return iptypes0 }; return xaGtypInstEffPtypes(iptypes0, fneff, nil) }()
						la := xaGtypLitArgs(args_orig, arg_vals, iptypes, env, state, dyn1, nil)
						d0 := func() any { if alEqual(argc, 1) { return xaGtypDeref(alHead(alHead(la)), alHead(alTail(la))) }; return nil }()
						ucheck := func() any {
							if (alEqual(argc, 1) &&
								alTruthy(xaGtypOrP(d0)) &&
								pairp(nth(1, d0)) &&
								pairp(alTail(nth(1, d0))) &&
								(xaListLen(nth(1, d0)) <= xaGtypOrLim()) &&
								(alHead(xaGtypArgPairsFit(alHead(la), iptypes, alTail(la), 0)) >= 0)) {
								return xaGtypGenUnionTry(
									nth(1, d0),
									[]any{hn, rawps, rawret, fhit, fntps, fneff, alltp, grhit, isinf, curfn, ft2, st0, grtbl},
									state,
									dyn,
								)
							} else {
								return nil
							}
						}()
						if (!(ucheck == nil)) {
							return ucheck
						} else {
							dyn2a := xaGtypChkArgPairs(hn, alHead(la), iptypes, state, alTail(la))
							_sl := xaGtypChkStrictLamArgs(args_orig, iptypes, state, dyn2a)
							dyn2b := xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, iptypes, env, state, dyn2a)
							dyn2 := xaGtypEffTpNoteRef(hn, xaGtypTmapNames(tmap1), tmap1, state, dyn2b)
							emap := func() any {
								if (fneff == nil) {
									return nil
								} else {
									return xaGtypBindRetOnly(
										hn,
										rawps,
										fneff,
										st0,
										xaGtypBindEffWork(
											xaGtypPushEffPairs(iptypes0, arg_vals, nil, nil),
											fneff,
											alHead(dyn2),
											nil,
											nil,
										),
									)
								}
							}()
							_effok := func() any {
								if (fneff == nil) {
									return true
								} else {
									return xaGtypChkCallEffAllowed(
										hn,
										xaGtypEffSubstOne(xaGtypFnCapEff(hn, st0), fneff, emap, alSym("subst"), nil),
										state,
									)
								}
							}()
							if (!(rawret == nil)) {
								rtmap := xaGtypCallRetTmap(hn, tmap1, iptypes, arg_vals, alHead(dyn2), grtbl)
								iret0 := xaGtypRawEval(rawret, rtmap, st0, nil)
								iret := func() any { if (fneff == nil) { return iret0 }; return xaGtypRwEffEval(iret0, fneff, emap, alSym("substt"), nil) }()
								r0 := xaGtypResolveEval(iret, alHead(dyn2), nil)
								return alCons(xaGtypEraseCallUvs(r0, alCons(iret, iptypes)), dyn2)
							} else if alTruthy(xaGtypWidenedP(grhit)) {
								return alCons(nil, dyn2)
							} else if (!(grhit == nil)) {
								rtmap := xaGtypCallRetTmap(hn, tmap1, iptypes, arg_vals, alHead(dyn2), grtbl)
								ufr := xaGtypFreshUvsEval(grhit, rtmap, nil, nil, alTail(dyn2))
								dyn3 := alCons(alHead(dyn2), nth(2, ufr))
								iret := func() any { if (fneff == nil) { return nth(0, ufr) }; return xaGtypRwEffEval(nth(0, ufr), fneff, emap, alSym("substt"), nil) }()
								r0 := xaGtypResolveEval(iret, alHead(dyn3), nil)
								return alCons(xaGtypEraseCallUvs(r0, []any{iret}), dyn3)
							} else if (alTruthy(isinf) && alEqual(hn, curfn)) {
								return alCons("__err__", dyn2)
							} else {
								rbase := func() any { if (fhit == nil) { return nil }; return xaGtypNormBase(alTail(fhit)) }()
								iret := func() any { if alTruthy(xaTypStypesGenericP(rbase, st0)) { return nil }; return rbase }()
								return alCons(xaGtypResolveEval(iret, alHead(dyn2), nil), dyn2)
							}
						}
					}
				}
			} else {
				hn_2 := xaBiName(hn)
				fastBi := func() any {
					if ((alVecRef(state, 10) == nil) && (alLen(hn_2) > 0)) {
						__xar_case_k := alAt(hn_2, 0)
						switch __xar_case_k {
						case 98:
							if (alEqual(argc, 2) && alEqual(hn_2, "byte")) {
								t0 := nth(0, arg_vals)
								t1 := nth(1, arg_vals)
								if (((t0 == nil) || alEqual(t0, "str")) && ((t1 == nil) || alEqual(t1, "i64"))) {
									return "i64"
								} else {
									return alSym("slow")
								}
							} else {
								return alSym("slow")
							}
						case 99:
							if (alEqual(argc, 2) && alEqual(hn_2, "cat")) {
								t0 := nth(0, arg_vals)
								t1 := nth(1, arg_vals)
								if (((t0 == nil) || alEqual(t0, "str")) && ((t1 == nil) || alEqual(t1, "str"))) {
									return "str"
								} else {
									return alSym("slow")
								}
							} else {
								return alSym("slow")
							}
						case 101:
							if (alEqual(argc, 2) && (alEqual(hn_2, "eq") || alEqual(hn_2, "equal"))) {
								return "bool"
							} else {
								return alSym("slow")
							}
						case 102:
							if (alEqual(argc, 1) && alEqual(hn_2, "f64p")) {
								return "bool"
							} else if (alEqual(argc, 2) && (alLen(hn_2) >= 3) && (alAt(hn_2, 1) == 120)) {
								t0 := nth(0, arg_vals)
								t1 := nth(1, arg_vals)
								if (((t0 == nil) || alEqual(t0, "i64")) && ((t1 == nil) || alEqual(t1, "i64"))) {
									if alTruthy(xaStrIn(hn_2, "fx+", "fx-", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr")) {
										return "i64"
									} else if alTruthy(xaStrIn(hn_2, "fx=", "fx<", "fx>", "fx<=", "fx>=")) {
										return "bool"
									} else {
										return alSym("slow")
									}
								} else {
									return alSym("slow")
								}
							} else {
								return alSym("slow")
							}
						case 109:
							if (alEqual(argc, 1) && alEqual(hn_2, "mapp")) {
								return "bool"
							} else {
								return alSym("slow")
							}
						case 110:
							if (alEqual(argc, 1) &&
								(alEqual(hn_2, "null") || alEqual(hn_2, "not") || alEqual(hn_2, "numberp"))) {
								return "bool"
							} else {
								return alSym("slow")
							}
						case 112:
							if (alEqual(argc, 1) && alEqual(hn_2, "pairp")) {
								return "bool"
							} else {
								return alSym("slow")
							}
						case 115:
							if (alEqual(argc, 1) && alEqual(hn_2, "str")) {
								return "str"
							} else if (alEqual(argc, 1) && (alEqual(hn_2, "symbolp") || alEqual(hn_2, "stringp"))) {
								return "bool"
							} else {
								return alSym("slow")
							}
						case 118:
							if (alEqual(argc, 1) && alEqual(hn_2, "vecp")) {
								return "bool"
							} else {
								return alSym("slow")
							}
						default:
							return alSym("slow")
						}
					} else {
						return alSym("slow")
					}
				}()
				if (!(alEq(fastBi, alSym("slow")))) {
					return alCons(fastBi, dyn)
				} else if (alEqual(hn_2, "error") || alEqual(hn_2, "__xa_contract_fail")) {
					_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
					return alCons("__err__", dyn)
				} else if alEqual(hn_2, "not") {
					_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
					return alCons("bool", dyn)
				} else if (alEqual(hn_2, "vec") ||
					alEqual(hn_2, "__xa_raw_f64_struct") ||
					alEqual(hn_2, "__xa_raw_i64_struct")) {
					_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
					return xaGtypEvalVec(hn_2, args_orig, arg_vals, state, dyn)
				} else if alEqual(hn_2, "__xa_raw_f64_ref") {
					return alCons("f64", dyn)
				} else if alEqual(hn_2, "__xa_raw_i64_ref") {
					return alCons("i64", dyn)
				} else if (alEqual(hn_2, "__xa_plain_vec_p") ||
					alEqual(hn_2, "__xa_raw_f64_struct_p") ||
					alEqual(hn_2, "__xa_raw_i64_struct_p")) {
					return alCons("bool", dyn)
				} else if ((alEqual(hn_2, "vec-ref") || alEqual(hn_2, "at")) && alEqual(argc, 2)) {
					_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
					dyn1 := func() any { if alEqual(hn_2, "at") { return xaGtypChkBiArgs(hn_2, argc, arg_vals, 0, state, dyn) }; return dyn }()
					return xaGtypEvalVecref(hn_2, args_orig, arg_vals, env, state, dyn1)
				} else if ((alEqual(hn_2, "vec-set") || alEqual(hn_2, "put")) && alEqual(argc, 3)) {
					_sl := xaGtypChkStrictLamArgs(
						args_orig,
						xaGtypVecsetStrictExps(args_orig, arg_vals, alHead(dyn)),
						state,
						dyn,
					)
					return xaGtypEvalVecset(hn_2, args_orig, arg_vals, state, dyn)
				} else if (alEqual(hn_2, "vec-make") && alEqual(argc, 2) && alTruthy(xaVecnLenOkP(alHead(args_orig)))) {
					_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
					dyn1 := xaGtypChkBiArgs(hn_2, argc, arg_vals, 0, state, dyn)
					return alCons(xaGtypMkVnK("vec", nil, alHead(args_orig), alSym("inf")), dyn1)
				} else if alTruthy(xaGtypPackedBiP(hn_2, argc)) {
					_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
					pres := xaGtypEvalPackedVecn(hn_2, argc, args_orig, arg_vals, env, state, dyn)
					if (!(pres == nil)) {
						return pres
					} else {
						dyn1 := xaGtypChkBiArgs(hn_2, argc, arg_vals, 0, state, dyn)
						return alCons(xaGtypNormBase(xaTypBuiltinRet(hn_2, argc)), dyn1)
					}
				} else {
					hores := xaGtypEvalHoBi(hn_2, argc, args_orig, arg_vals, env, state, dyn)
					if (!(hores == nil)) {
						return hores
					} else {
						_sl := xaGtypChkStrictLamArgs(args_orig, nil, state, dyn)
						pres := xaGtypEvalBiPoly(hn_2, argc, args_orig, arg_vals, state, dyn)
						if (!(pres == nil)) {
							return pres
						} else {
							dyn1 := xaGtypChkBiArgs(hn_2, argc, arg_vals, 0, state, dyn)
							if (alEqual(hn_2, "int") && alEqual(argc, 1)) {
								t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn1))
								return alCons(func() any {
									if (alEqual(t0, "f64") || alEqual(t0, "i64")) {
										return "i64"
									} else if (alEqual(t0, "int") || alEqual(t0, "num")) {
										return "int"
									} else {
										return nil
									}
								}(), dyn1)
							} else if alTruthy(xaStrIn(hn_2, "+", "-", "*", "/")) {
								dyn2 := xaGtypChkNumOps(hn_2, arg_vals, state, dyn1)
								return alCons(func() any { if (argc > 0) { return xaGtypNumResType(arg_vals, alHead(dyn2), "i64") }; return "i64" }(), dyn2)
							} else if alTruthy(xaStrIn(hn_2, "<", "<=", ">", ">=", "=")) {
								dyn2 := xaGtypChkNumOps(hn_2, arg_vals, state, dyn1)
								return alCons("bool", dyn2)
							} else {
								return alCons(xaGtypNormBase(xaTypBuiltinRet(hn_2, argc)), dyn1)
							}
						}
					}
				}
			}
		}
	}
}

// Builds `(arm-progn . refined-arm-env)` work items for every `case` clause using `xa-gtyp-case-arm-env`.
func xaGtypPushCaseItems(scrut any, cls any, env any, state any, dyn any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return xaGtypPushCaseItems(scrut, alTail(cls), env, state, dyn, acc)
		} else {
			aenv := xaGtypCaseArmEnv(scrut, cl, env, state, dyn)
			return xaGtypPushCaseItems(
				scrut,
				alTail(cls),
				env,
				state,
				dyn,
				alCons(alCons(xaMacMkProgn(alTail(cl)), aenv), acc),
			)
		}
	}
}

// Checks whether a `case` form has an `else`/`t` default arm (required to avoid widening its join type to `nil`).
func xaGtypCaseHasDefP(cls any, hasdef any) any {
	if (cls == nil) {
		return hasdef
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return nil
		} else {
			return xaGtypCaseHasDefP(alTail(cls), alOr(hasdef, func() any { return xaCaseIsDefHeadP(alHead(cl)) }))
		}
	}
}

// Tests whether a resolved generic type never holds `nil` at runtime: scalar, string, symbol, slice, pid, packed
// vector, struct/ADT, function and non-`list` container types; `any`, `bool`, `list`, `(? T)` and variables may.
func xaGtypNeverNilP(tp any) any {
	if stringp(tp) {
		return alOr(
			xaTypIsStructP(tp),
			func() any {
				return xaStrIn(
					tp,
					"i64",
					"f64",
					"str",
					"sym",
					"slice",
					"strbuf",
					"pid",
					"vec",
					"pvec",
					"map",
					"pair",
					"fn",
					"future",
					"i64-vec",
					"f64-vec",
					"f32-vec",
					"i32-vec",
					"u8-vec",
				)
			},
		)
	} else if (pairp(tp) == nil) {
		return nil
	} else if alEqual(alHead(tp), "fn") {
		return true
	} else if (alEqual(alHead(tp), "g") || alEqual(alHead(tp), "m")) {
		return (stringp(nth(1, tp)) && (!(alEqual(nth(1, tp), "list"))))
	} else if alEqual(alHead(tp), "h") {
		return alEqual(nth(1, tp), "vec")
	} else if alEqual(alHead(tp), "vn") {
		return true
	} else if alEqual(alHead(tp), "or") {
		return xaGtypNeverNilAllP(nth(1, tp))
	} else {
		return nil
	}
}

// Tests whether every member of a closed union never holds `nil` at runtime.
func xaGtypNeverNilAllP(ms any) any {
	if (ms == nil) {
		return true
	} else if alTruthy(xaGtypNeverNilP(alHead(ms))) {
		return xaGtypNeverNilAllP(alTail(ms))
	} else {
		return nil
	}
}

// Recognizes a `cond` test naming an unmutated local whose flow-refined generic type never holds `nil`, so the clause
// always runs (a nullable, `bool` or untyped local keeps the fallthrough).
func xaGtypCondLocalNeverNilP(test any, env any, state any, subst any) any {
	if ((test == nil) || (symbolp(test) == nil)) {
		return nil
	} else {
		nm := alStr(test)
		hit := xaAvlGet(nm, alHead(env))
		return alAnd(
			(!(hit == nil)),
			func() any {
				return alAnd(
					(xaSbHasP(nm, alVecRef(state, 4)) == nil),
					func() any {
						return xaGtypNeverNilP(xaGtypDeref(alTail(hit), subst))
					},
				)
			},
		)
	}
}

// Evaluates each reachable `cond` test before refining the environments for its body and fallthrough; `exh` records
// that a never-`nil` local test already closed the fallthrough, and `tacc` holds pre-joined test-only clause types.
func xaGtypEvalCond(cls any, env any, arms any, tacc any, kstk any, state any, dyn any, exh any) any {
	if (cls == nil) {
		return xaGtypJoinCondArms(arms, tacc, exh, env, kstk, state, dyn)
	} else if pairp(alHead(cls)) {
		return xaGtypEval(
			alHead(alHead(cls)),
			env,
			alCons([]any{7, cls, env, arms, exh, tacc}, kstk),
			state,
			dyn,
		)
	} else {
		return xaGtypEvalCond(alTail(cls), env, arms, tacc, kstk, state, dyn, exh)
	}
}

// Joins the reachable `cond` bodies after the last reachable test, seeding the accumulator with pre-joined
// test-only clause types `tacc`; a non-exhaustive `cond` falls through to `nil` (widened to `any`).
func xaGtypJoinCondArms(arms any, tacc any, exhaustive any, env any, kstk any, state any, dyn any) any {
	items := reverse(arms)
	if (items == nil) {
		return xaGtypCont(
			func() any { if (alTruthy(exhaustive) && (!(alEqual(tacc, "__err__")))) { return tacc }; return nil }(),
			env,
			kstk,
			state,
			dyn,
		)
	} else {
		return xaGtypEval(
			alHead(alHead(items)),
			alTail(alHead(items)),
			alCons([]any{1, tacc, alTail(items), exhaustive}, kstk),
			state,
			dyn,
		)
	}
}

// Tail-recursive helper pairing each expression in a list with its active generic type environment.
func xaGtypPushPairsEnvLoop[A any, B any](xs []A, env B, acc XaCompAnaPairList[A, B]) XaCompAnaPairList[A, B] {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaGtypPushPairsEnvLoop(alTail(xs), env, alCons(alCons(alHead(xs), env), acc))
	}
}

// Pairs a list of expressions with `env` for sequential generic type evaluation.
func xaGtypPushPairsEnv[A any, B any](xs []A, env B) XaCompAnaPairList[A, B] {
	return xaGtypPushPairsEnvLoop(xs, env, nil)
}

// Pairs reachable short-circuit operands with flow-sensitive `then` (for `and`) or `else` (for `or`) refinements.
func xaGtypShortCircuitItems(args any, truth any, env any, state any, dyn any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		val := alHead(args)
		done := alCons(alCons(val, env), acc)
		next := xaGtypF64TestEnv(val, truth, env, state, alHead(dyn))
		if alTruthy(next) {
			nenv := func() any { if alTruthy(truth) { return xaGtypIfThenEnv(val, alTail(next), state, dyn) }; return xaGtypIfElseEnv(val, alTail(next), state, dyn) }()
			return xaGtypShortCircuitItems(alTail(args), truth, nenv, state, dyn, done)
		} else {
			return reverse(done)
		}
	}
}

// Explicit-stack scan of tail positions (`if`/`cond`/`case` arms, `let`/`let*`/`progn` bodies) for a literal
// `lambda`, so a typed `fn` let binding checks such branch lambdas bidirectionally instead of only by unification.
func xaGtypTailLambdaP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) && symbolp(alHead(e)) && alTruthy(xaProperListP(e))) {
			hn := alStr(alHead(e))
			args := alTail(e)
			if alEqual(hn, "lambda") {
				return true
			} else if alEqual(hn, "if") {
				return xaGtypTailLambdaP(func() any { if pairp(args) { return xaRevPrepend(alTail(args), rem) }; return rem }())
			} else if (alEqual(hn, "progn") || alEqual(hn, "let") || alEqual(hn, "let*")) {
				body := func() any {
					if alEqual(hn, "progn") {
						return args
					} else if pairp(args) {
						return alTail(args)
					} else {
						return nil
					}
				}()
				return xaGtypTailLambdaP(func() any { if pairp(body) { return alCons(xaGtypLastElt(body), rem) }; return rem }())
			} else if (alEqual(hn, "cond") || alEqual(hn, "case")) {
				return xaGtypTailLambdaP(
					xaGtypPushClauseTails(
						func() any { if alEqual(hn, "case") { return func() any { if pairp(args) { return alTail(args) }; return nil }() }; return args }(),
						rem,
					),
				)
			} else if alEqual(hn, "or") {
				return xaGtypTailLambdaP(xaRevPrepend(args, rem))
			} else if alEqual(hn, "and") {
				return xaGtypTailLambdaP(func() any { if pairp(args) { return alCons(xaGtypLastElt(args), rem) }; return rem }())
			} else {
				return xaGtypTailLambdaP(rem)
			}
		} else {
			return xaGtypTailLambdaP(rem)
		}
	}
}

// Returns the last element of a non-empty proper list.
func xaGtypLastElt(xs any) any {
	if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaGtypLastElt(alTail(xs))
	}
}

// Pushes the final body expression of every well-formed `cond`/`case` clause onto worklist `rem`.
func xaGtypPushClauseTails(cls any, rem any) any {
	if (pairp(cls) == nil) {
		return rem
	} else if (pairp(alHead(cls)) && alTruthy(xaProperListP(alHead(cls))) && pairp(alTail(alHead(cls)))) {
		return xaGtypPushClauseTails(alTail(cls), alCons(xaGtypLastElt(alTail(alHead(cls))), rem))
	} else {
		return xaGtypPushClauseTails(alTail(cls), rem)
	}
}

// Evaluates sequence operands without propagating their final type, retaining each work charge.
func xaGtypEvalDiscardArgs(args any, env any, kstk any, state any, dyn any) any {
	if (args == nil) {
		return xaGtypCont(nil, env, kstk, state, dyn)
	} else {
		return xaGtypEval(
			alHead(args),
			env,
			alCons([]any{4, xaGtypPushPairsEnv(alTail(args), env), nil, nil}, kstk),
			state,
			dyn,
		)
	}
}

// Checks a typed uniqueness/let-annotation wrapper (including bidirectional typed-lambda, effect, and branch checks),
// preserving parameter static types across contract snapshot wrappers.
func xaGtypEvalUniq(args any, env any, kstk any, state any, dyn any) any {
	if (pairp(alTail(args)) && pairp(alTail(alTail(args))) && alTruthy(xaCcCopyTagP(nth(2, args)))) {
		return xaGtypEval(nth(1, nth(2, args)), env, kstk, state, dyn)
	} else if (pairp(alTail(args)) &&
		pairp(alTail(alTail(args))) &&
		pairp(nth(2, args)) &&
		alEqual(alHead(nth(2, args)), alSym("quote")) &&
		pairp(alTail(nth(2, args)))) {
		rawt := nth(1, nth(2, args))
		declt := xaGtypRawEval(rawt, alVecRef(state, 7), alVecRef(state, 3), nil)
		rhs := nth(1, args)
		if (pairp(declt) &&
			alEqual(alHead(declt), "fn") &&
			pairp(rhs) &&
			symbolp(alHead(rhs)) &&
			alEqual(alStr(alHead(rhs)), "lambda") &&
			pairp(alTail(rhs))) {
			lh := xaParseLambdaHdr(alTail(rhs))
			rawps := nth(0, lh)
			hasret := nth(2, lh)
			rawret := nth(3, lh)
			lbody := nth(4, lh)
			fps := nth(1, declt)
			fret := nth(2, declt)
			deff := xaGtypFnEff(declt)
			if (!(alEqual(xaListLen(rawps), xaListLen(fps)))) {
				panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": let binding expected ", alCat(xaGtypFmtEval(declt, alHead(dyn), nil), alCat(", got ", alCat(alStr(xaListLen(rawps)), "-arg lambda")))))))
			} else {
				br := xaGtypBindLamExpected(rawps, fps, env, state, dyn)
				nenv := alHead(br)
				dyn0 := alTail(br)
				leff := xaGtypLamEffBody(lbody, nenv, state, alHead(dyn0))
				_efchk := func() any { if ((!(deff == nil)) && (!(alTruthy(xaGtypEffSubP(leff, deff))))) { return func() any { panic(alCat("Capability error in ", alCat(alVecRef(state, 0), alCat(": function effect ", alCat(xaGtypFmtEff(leff), alCat(" exceeds expected ", xaGtypFmtEff(deff))))))) }() }; return true }()
				dyn1 := func() any {
					if alTruthy(hasret) {
						_rv := xaGtypValidateBodyType(rawret, state)
						dret := xaGtypRawEval(rawret, alVecRef(state, 7), alVecRef(state, 3), nil)
						d1 := xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, dret, nil), state, dyn0)
						ur := xaGtypUnifyOne(dret, fret, d1)
						if alTruthy(alHead(ur)) {
							return alTail(ur)
						} else {
							panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": let binding expected return ", alCat(xaGtypFmtEval(fret, alHead(d1), nil), alCat(", got ", xaGtypFmtEval(dret, alHead(d1), nil)))))))
						}
					} else {
						return xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, fret, nil), state, dyn0)
					}
				}()
				return xaGtypCont(xaGtypResolveEval(declt, alHead(dyn1), nil), env, kstk, state, dyn1)
			}
		} else if (pairp(declt) && alEqual(alHead(declt), "fn") && alTruthy(xaGtypTailLambdaP([]any{rhs}))) {
			dyn1 := xaGtypChkLoop([]any{[]any{rhs, env, declt}}, state, dyn)
			return xaGtypCont(xaGtypResolveEval(declt, alHead(dyn1), nil), env, kstk, state, dyn1)
		} else if ((!(declt == nil)) &&
			pairp(rhs) &&
			symbolp(alHead(rhs)) &&
			(alTruthy(xaStrIn(alStr(alHead(rhs)), "if", "cond", "case", "progn", "let", "let*", "mv-let")) ||
				(alEqual(alStr(alHead(rhs)), "lambda") &&
					alTruthy(func() any {
						u := xaGtypUnwrapOpt(declt, alHead(dyn))
						return (pairp(u) && alEqual(alHead(u), "fn"))
					}())) ||
				(alEqual(alStr(alHead(rhs)), "vec") &&
					alTruthy(func() any {
						u := xaGtypUnwrapOpt(declt, alHead(dyn))
						return (pairp(u) && alEqual(alHead(u), "g") && alEqual(nth(1, u), "tuple"))
					}())) ||
				(alEqual(alStr(alHead(rhs)), "values") && pairp(declt) && alEqual(alHead(declt), "values")))) {
			dyn1 := xaGtypChkLoop([]any{[]any{rhs, env, declt}}, state, dyn)
			return xaGtypCont(xaGtypResolveEval(declt, alHead(dyn1), nil), env, kstk, state, dyn1)
		} else {
			return xaGtypEval(rhs, env, alCons([]any{11, declt, env, rhs}, kstk), state, dyn)
		}
	} else if pairp(alTail(args)) {
		return xaGtypEval(nth(1, args), env, kstk, state, dyn)
	} else {
		return xaGtypCont(nil, env, kstk, state, dyn)
	}
}

// Fast zero-frame evaluator for atomic arguments (literals and non-scheme local variables); returns `('ok . typ)` or `nil`.
func xaGtypTryAtomVal(e any, lex any) any {
	if (e == nil) {
		return alCons(alSym("ok"), "nil")
	} else if f64p(e) {
		return alCons(alSym("ok"), "f64")
	} else if numberp(e) {
		return alCons(alSym("ok"), xaGtypIntLitType(e))
	} else if stringp(e) {
		return alCons(alSym("ok"), "str")
	} else if symbolp(e) {
		nm := alStr(e)
		bh := xaAvlGet(nm, lex)
		if (!(bh == nil)) {
			typ := alTail(bh)
			if (pairp(typ) && alEqual(alHead(typ), "poly")) {
				return nil
			} else {
				return alCons(alSym("ok"), typ)
			}
		} else if alEq(e, true) {
			return alCons(alSym("ok"), "bool")
		} else {
			return nil
		}
	} else if (pairp(e) == nil) {
		return alCons(alSym("ok"), nil)
	} else {
		return nil
	}
}

// Explicit-stack generic type evaluator implementing bidirectional HM inference, flow-sensitive narrowing,
// `let*` generalization, `mv-let`/`values` destructuring, `case`/`cond` joins, and lambda inference.
func xaGtypEval(expr any, env any, kstk any, state any, dyn any) any {
	if (expr == nil) {
		return xaGtypCont("nil", env, kstk, state, dyn)
	} else if f64p(expr) {
		return xaGtypCont("f64", env, kstk, state, dyn)
	} else if numberp(expr) {
		return xaGtypCont(xaGtypIntLitType(expr), env, kstk, state, dyn)
	} else if stringp(expr) {
		return xaGtypCont("str", env, kstk, state, dyn)
	} else if symbolp(expr) {
		nm := alStr(expr)
		bh := xaAvlGet(nm, alHead(env))
		if (!(bh == nil)) {
			typ := alTail(bh)
			if (typ == nil) {
				return xaGtypCont(nil, env, kstk, state, dyn)
			} else {
				ir := xaGtypEnvLookupInst(typ, dyn)
				return xaGtypCont(alHead(ir), env, kstk, state, alTail(ir))
			}
		} else if alEq(expr, true) {
			return xaGtypCont("bool", env, kstk, state, dyn)
		} else {
			fr := xaGtypFnRefType(nm, state, dyn)
			return xaGtypCont(alHead(fr), env, kstk, state, alTail(fr))
		}
	} else if (pairp(expr) == nil) {
		return xaGtypCont(nil, env, kstk, state, dyn)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaGtypEval(hd, env, alCons([]any{0, "", expr, nil, args, env}, kstk), state, dyn)
		} else {
			__xar_case_k := hd
			switch __xar_case_k {
			case alSym("quote"):
				qr := xaGtypQuoteEval(alHead(args), nil, dyn)
				return xaGtypCont(alHead(qr), env, kstk, state, alTail(qr))
			case alSym("progn"), alSym("with-arena"):
				if (args == nil) {
					return xaGtypCont(nil, env, kstk, state, dyn)
				} else if (alTail(args) == nil) {
					return xaGtypEval(alHead(args), env, kstk, state, dyn)
				} else {
					return xaGtypEval(
						alHead(args),
						env,
						alCons([]any{4, xaGtypPushPairsEnv(alTail(args), env), true, nil}, kstk),
						state,
						dyn,
					)
				}
			case alSym("let"), alSym("let*"):
				bnds := alHead(args)
				body := alTail(args)
				if (body == nil) {
					return xaGtypCont(nil, env, kstk, state, dyn)
				} else {
					bprog := xaMacMkProgn(body)
					if (bnds == nil) {
						return xaGtypEval(bprog, env, kstk, state, dyn)
					} else {
						b0 := alHead(bnds)
						v0 := alStr(xaMacBndVar(b0))
						r0 := nth(1, b0)
						bgid := alTail(dyn)
						fr := func() any { if alEq(hd, alSym("let*")) { return []any{3, v0, alTail(bnds), bprog, env, bgid, r0} }; return []any{2, v0, alTail(bnds), bprog, env, env, bgid, r0} }()
						return xaGtypEval(r0, env, alCons(fr, kstk), state, dyn)
					}
				}
			case alSym("mv-let"):
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaGtypCont(nil, env, kstk, state, dyn)
				} else {
					return xaGtypEval(
						nth(1, args),
						env,
						alCons([]any{14, alHead(args), alTail(alTail(args)), env}, kstk),
						state,
						dyn,
					)
				}
			case alSym("lambda"):
				lh := xaParseLambdaHdr(args)
				rawps := nth(0, lh)
				hasret := nth(2, lh)
				rawret := nth(3, lh)
				lbody := nth(4, lh)
				if (lbody == nil) {
					return xaGtypCont([]any{"fn", xaGtypMkNils(xaListLen(rawps), nil), nil}, env, kstk, state, dyn)
				} else {
					isCallArg := (pairp(kstk) &&
						alEqual(alVecRef(alHead(kstk), 0), 0) &&
						((!(alEqual(alVecRef(alHead(kstk), 1), ""))) || pairp(alVecRef(alHead(kstk), 3))))
					al := xaGtypAllocLamParams(rawps, env, alTail(dyn), nil, state, (!alTruthy(isCallArg)))
					nenv := nth(0, al)
					puvs := nth(1, al)
					dyn1 := alCons(alHead(dyn), nth(2, al))
					leff := xaGtypLamEffBody(lbody, nenv, state, alHead(dyn1))
					if alTruthy(hasret) {
						_rv := xaGtypValidateBodyType(rawret, state)
						declret := xaGtypRawEval(rawret, alVecRef(state, 7), alVecRef(state, 3), nil)
						dyn2 := xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, declret, nil), state, dyn1)
						subst2 := alHead(dyn2)
						rparams := xaGtypResolveList(puvs, subst2, nil)
						rret := xaGtypResolveEval(declret, subst2, nil)
						cparams := xaGtypCleanOrphanUvs(puvs, rparams, alCons(rret, rparams), subst2, nil)
						return xaGtypCont(xaGtypMkFn(cparams, rret, leff), env, kstk, state, dyn2)
					} else {
						return xaGtypEval(xaMacMkProgn(lbody), nenv, alCons([]any{6, env, puvs, leff}, kstk), state, dyn1)
					}
				}
			case alSym("values"):
				if (args == nil) {
					return xaGtypCont([]any{"values", nil}, env, kstk, state, dyn)
				} else if (alTail(args) == nil) {
					return xaGtypEval(alHead(args), env, kstk, state, dyn)
				} else {
					return xaGtypEval(alHead(args), env, alCons([]any{13, nil, alTail(args), env}, kstk), state, dyn)
				}
			case alSym("future"):
				if pairp(args) {
					_wp := xaGtypChkWorkerEff(
						"future",
						xaGtypLamEffBody([]any{alHead(args)}, env, state, alHead(dyn)),
						state,
					)
					return xaGtypEval(alHead(args), env, alCons([]any{15, env}, kstk), state, dyn)
				} else {
					return xaGtypCont("future", env, kstk, state, dyn)
				}
			case alSym("if"):
				if alEqual(xaListLen(args), 3) {
					return xaGtypEval(alHead(args), env, alCons([]any{5, args, env, nil}, kstk), state, dyn)
				} else if alEqual(xaListLen(args), 2) {
					return xaGtypEval(
						alHead(args),
						env,
						alCons([]any{5, []any{alHead(args), nth(1, args), nil}, env, true}, kstk),
						state,
						dyn,
					)
				} else if (args == nil) {
					return xaGtypCont(nil, env, kstk, state, dyn)
				} else {
					return xaGtypEval(
						alHead(args),
						env,
						alCons([]any{4, xaGtypPushPairsEnv(alTail(args), env), nil, nil}, kstk),
						state,
						dyn,
					)
				}
			case alSym("cond"):
				return xaGtypEvalCond(args, env, nil, "__err__", kstk, state, dyn, nil)
			case alSym("case"):
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaGtypCont(nil, env, kstk, state, dyn)
				} else {
					scrut := alHead(args)
					hasdef := xaGtypCaseHasDefP(alTail(args), nil)
					return xaGtypEval(scrut, env, alCons([]any{8, scrut, alTail(args), hasdef, env}, kstk), state, dyn)
				}
			case alSym("and"):
				if (args == nil) {
					return xaGtypCont("bool", env, kstk, state, dyn)
				} else if (alTail(args) == nil) {
					return xaGtypEval(alHead(args), env, alCons([]any{9, env, nil}, kstk), state, dyn)
				} else {
					items := xaGtypShortCircuitItems(args, true, env, state, dyn, nil)
					return xaGtypEval(
						alHead(args),
						env,
						alCons([]any{4, alTail(items), true, []any{9, env, true}}, kstk),
						state,
						dyn,
					)
				}
			case alSym("or"):
				if (args == nil) {
					return xaGtypCont("nil", env, kstk, state, dyn)
				} else {
					items := xaGtypShortCircuitItems(args, nil, env, state, dyn, nil)
					return xaGtypEval(
						alHead(args),
						env,
						alCons([]any{1, "__err__", alTail(items), alSym("or")}, kstk),
						state,
						dyn,
					)
				}
			case alSym("catch-return"), alSym("return-val"):
				return xaGtypEvalDiscardArgs(args, env, kstk, state, dyn)
			default:
				hn := alStr(hd)
				if alEqual(hn, "__xa_vec_lit") {
					qr := func() any { if alTruthy(xaTypNullaryAdtLiteral(args, alVecRef(state, 0), alVecRef(state, 3))) { return xaGtypEvalVec("vec", args, []any{"i64"}, state, dyn) }; return xaGtypQuoteEval(expr, nil, dyn) }()
					return xaGtypCont(alHead(qr), env, kstk, state, alTail(qr))
				} else if alEqual(hn, "__xa_uniq") {
					return xaGtypEvalUniq(args, env, kstk, state, dyn)
				} else if alEqual(hn, "__xa_while") {
					return xaGtypEvalDiscardArgs(args, env, kstk, state, dyn)
				} else if alEqual(hn, "__xa_setq") {
					if pairp(alTail(args)) {
						return xaGtypEval(nth(1, args), env, kstk, state, dyn)
					} else {
						return xaGtypCont(nil, env, kstk, state, dyn)
					}
				} else if ((alEqual(hn, "xa-try") || alEqual(hn, "__xa_b_xa-try")) &&
					(xaSbHasP(hn, alHead(env)) == nil) &&
					(xaSbHasP(hn, alVecRef(state, 1)) == nil) &&
					pairp(args) &&
					(alTail(args) == nil) &&
					pairp(alHead(args)) &&
					symbolp(alHead(alHead(args))) &&
					alEqual(alStr(alHead(alHead(args))), "lambda")) {
					lps := func() any { if pairp(alTail(alHead(args))) { return nth(1, alHead(args)) }; return nil }()
					if pairp(lps) {
						panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": xa-try expects a 0-argument thunk, got ", alCat(alStr(xaListLen(lps)), "-arg lambda")))))
					} else {
						return xaGtypEval(alHead(args), env, alCons([]any{12, "vec", env}, kstk), state, dyn)
					}
				} else if (args == nil) {
					return xaGtypApplyCall(hn, nil, nil, env, kstk, state, dyn)
				} else if (alVecRef(state, 8) == nil) {
					lex := alHead(env)
					a0 := alHead(args)
					r1 := alTail(args)
					v0 := xaGtypTryAtomVal(a0, lex)
					if (v0 == nil) {
						return xaGtypEval(a0, env, alCons([]any{0, hn, args, nil, r1, env}, kstk), state, dyn)
					} else if (r1 == nil) {
						return xaGtypApplyCall(hn, args, []any{alTail(v0)}, env, kstk, state, dyn)
					} else {
						a1 := alHead(r1)
						r2 := alTail(r1)
						v1 := xaGtypTryAtomVal(a1, lex)
						if (v1 == nil) {
							return xaGtypEval(a1, env, alCons([]any{0, hn, args, []any{alTail(v0)}, r2, env}, kstk), state, dyn)
						} else if (r2 == nil) {
							return xaGtypApplyCall(hn, args, []any{alTail(v0), alTail(v1)}, env, kstk, state, dyn)
						} else {
							a2 := alHead(r2)
							r3 := alTail(r2)
							v2 := xaGtypTryAtomVal(a2, lex)
							if (v2 == nil) {
								return xaGtypEval(
									a2,
									env,
									alCons([]any{0, hn, args, []any{alTail(v1), alTail(v0)}, r3, env}, kstk),
									state,
									dyn,
								)
							} else if (r3 == nil) {
								return xaGtypApplyCall(hn, args, []any{alTail(v0), alTail(v1), alTail(v2)}, env, kstk, state, dyn)
							} else {
								return xaGtypEval(
									alHead(r3),
									env,
									alCons([]any{0, hn, args, []any{alTail(v2), alTail(v1), alTail(v0)}, alTail(r3), env}, kstk),
									state,
									dyn,
								)
							}
						}
					}
				} else {
					return xaGtypEval(
						alHead(args),
						env,
						alCons([]any{0, hn, args, nil, alTail(args), env}, kstk),
						state,
						dyn,
					)
				}
			}
		}
	}
}

// Continuation machine for `xa-gtyp-eval` managing call args, branch joins, `let*` scoping, `case`/`cond`
// arms, and `setq` checks; each result type is first charged to the sandbox work clock (`xa-gtyp-charge`).
func xaGtypCont(val any, env any, kstk any, state any, dyn any) any {
	wlim := alVecRef(state, 8)
	return xaGtypContAt(
		val,
		env,
		kstk,
		state,
		func() any { if (wlim == nil) { return dyn }; return xaGtypCharge(val, wlim, dyn) }(),
	)
}

// Continuation dispatcher of `xa-gtyp-cont` once the sub-expression result has been charged to the work clock.
func xaGtypContAt(val any, env any, kstk any, state any, dyn any) any {
	if (kstk == nil) {
		return alCons(val, dyn)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alVecRef(fr, 0)
		__xar_case_k := kind
		switch __xar_case_k {
		case 0:
			done := alVecRef(fr, 3)
			todo := alVecRef(fr, 4)
			oenv := alVecRef(fr, 5)
			hn := alVecRef(fr, 1)
			args_orig := alVecRef(fr, 2)
			if (todo == nil) {
				vals := func() any {
					if (done == nil) {
						return []any{val}
					} else if (alTail(done) == nil) {
						return []any{alHead(done), val}
					} else {
						return xaRevPrepend(done, []any{val})
					}
				}()
				return xaGtypApplyCall(hn, args_orig, vals, oenv, rem, state, dyn)
			} else {
				return xaGtypEval(
					alHead(todo),
					oenv,
					alCons([]any{0, hn, args_orig, alCons(val, done), alTail(todo), oenv}, rem),
					state,
					dyn,
				)
			}
		case 1:
			todo := alVecRef(fr, 2)
			keep := alVecRef(fr, 3)
			jval := func() any {
				if (alEq(keep, alSym("or")) && (!(todo == nil))) {
					dv := xaGtypDeref(val, alHead(dyn))
					if alEqual(dv, "nil") {
						return "__err__"
					} else if (pairp(dv) && alEqual(alHead(dv), "?")) {
						return nth(1, dv)
					} else {
						return val
					}
				} else {
					return val
				}
			}()
			strictP := alOr(
				alVecRef(state, 10),
				func() any {
					return (alEq(keep, alSym("if2")) || (alEq(keep, alSym("or")) && (todo == nil)))
				},
			)
			jr := xaGtypJoin2Strict(alVecRef(fr, 1), jval, dyn, strictP)
			nacc := alHead(jr)
			dyn1 := alTail(jr)
			if (todo == nil) {
				return xaGtypCont(
					func() any { if alTruthy(keep) { return func() any { if (nacc == nil) { return nil }; return nacc }() }; return nil }(),
					env,
					rem,
					state,
					dyn1,
				)
			} else {
				nx := alHead(todo)
				return xaGtypEval(alHead(nx), alTail(nx), alCons([]any{1, nacc, alTail(todo), keep}, rem), state, dyn1)
			}
		case 2:
			vn := alVecRef(fr, 1)
			btodo := alVecRef(fr, 2)
			bprog := alVecRef(fr, 3)
			oenv := alVecRef(fr, 4)
			cenv := alVecRef(fr, 5)
			bgid := alVecRef(fr, 6)
			rhs0 := alVecRef(fr, 7)
			mset := alVecRef(state, 4)
			pval := xaGtypPrimaryType(val, alHead(dyn))
			btyp := xaGtypBindValType(vn, pval, bgid, mset, alHead(dyn), state)
			nenv := xaGtypEnvPutAlias(vn, btyp, rhs0, oenv, mset, cenv)
			if (btodo == nil) {
				return xaGtypEval(bprog, nenv, rem, state, dyn)
			} else {
				bn := alHead(btodo)
				nvn := alStr(xaMacBndVar(bn))
				nrhs := nth(1, bn)
				return xaGtypEval(
					nrhs,
					oenv,
					alCons([]any{2, nvn, alTail(btodo), bprog, oenv, nenv, alTail(dyn), nrhs}, rem),
					state,
					dyn,
				)
			}
		case 3:
			vn := alVecRef(fr, 1)
			btodo := alVecRef(fr, 2)
			bprog := alVecRef(fr, 3)
			cenv := alVecRef(fr, 4)
			bgid := alVecRef(fr, 5)
			rhs0 := alVecRef(fr, 6)
			mset := alVecRef(state, 4)
			pval := xaGtypPrimaryType(val, alHead(dyn))
			btyp := xaGtypBindValType(vn, pval, bgid, mset, alHead(dyn), state)
			nenv := xaGtypEnvPutAlias(vn, btyp, rhs0, cenv, mset, cenv)
			if (btodo == nil) {
				return xaGtypEval(bprog, nenv, rem, state, dyn)
			} else {
				bn := alHead(btodo)
				nvn := alStr(xaMacBndVar(bn))
				nrhs := nth(1, bn)
				return xaGtypEval(
					nrhs,
					nenv,
					alCons([]any{3, nvn, alTail(btodo), bprog, nenv, alTail(dyn), nrhs}, rem),
					state,
					dyn,
				)
			}
		case 4:
			todo := alVecRef(fr, 1)
			keep := alVecRef(fr, 2)
			after := alVecRef(fr, 3)
			if (todo == nil) {
				if (!(after == nil)) {
					return xaGtypCont(val, env, alCons(after, rem), state, dyn)
				} else {
					return xaGtypCont(func() any { if alTruthy(keep) { return val }; return nil }(), env, rem, state, dyn)
				}
			} else {
				nx := alHead(todo)
				if ((alTail(todo) == nil) && alTruthy(keep) && (after == nil)) {
					return xaGtypEval(alHead(nx), alTail(nx), rem, state, dyn)
				} else {
					return xaGtypEval(alHead(nx), alTail(nx), alCons([]any{4, alTail(todo), keep, after}, rem), state, dyn)
				}
			}
		case 5:
			args := alVecRef(fr, 1)
			oenv := alVecRef(fr, 2)
			snil := alVecRef(fr, 3)
			c0 := alHead(args)
			e1 := nth(1, args)
			e2 := nth(2, args)
			yes := xaGtypF64TestEnv(c0, true, oenv, state, alHead(dyn))
			no := xaGtypF64TestEnv(c0, nil, oenv, state, alHead(dyn))
			tenv := func() any { if alTruthy(yes) { return xaGtypIfThenEnv(c0, alTail(yes), state, dyn) }; return nil }()
			eenv := func() any { if alTruthy(no) { return xaGtypIfElseEnv(c0, alTail(no), state, dyn) }; return nil }()
			if (yes == nil) {
				if alTruthy(no) {
					return xaGtypEval(e2, eenv, rem, state, dyn)
				} else {
					return xaGtypCont("__err__", env, rem, state, dyn)
				}
			} else if (no == nil) {
				return xaGtypEval(e1, tenv, rem, state, dyn)
			} else {
				return xaGtypEval(
					e1,
					tenv,
					alCons([]any{
						1,
						"__err__",
						[]any{alCons(e2, eenv)},
						func() any { if alTruthy(snil) { return alSym("if2") }; return true }(),
					}, rem),
					state,
					dyn,
				)
			}
		case 6:
			oenv := alVecRef(fr, 1)
			puvs := alVecRef(fr, 2)
			leff := alVecRef(fr, 3)
			subst := alHead(dyn)
			rparams := xaGtypResolveList(puvs, subst, nil)
			rret := func() any { if alEqual(val, "__err__") { return nil }; return xaGtypResolveEval(val, subst, nil) }()
			cparams := xaGtypCleanOrphanUvs(puvs, rparams, alCons(rret, rparams), subst, nil)
			return xaGtypCont(xaGtypMkFn(cparams, rret, leff), oenv, rem, state, dyn)
		case 7:
			cls := alVecRef(fr, 1)
			oenv := alVecRef(fr, 2)
			arms := alVecRef(fr, 3)
			oexh := alVecRef(fr, 4)
			tacc := alVecRef(fr, 5)
			cl := alHead(cls)
			test := alHead(cl)
			isdef := xaTypCondCatchAllP(test, alHead(oenv), alVecRef(state, 1))
			branch := xaGtypF64TestEnv(test, true, oenv, state, alHead(dyn))
			next := xaGtypF64TestEnv(test, nil, oenv, state, alHead(dyn))
			tenv := func() any { if alTruthy(branch) { return xaGtypIfThenEnv(test, alTail(branch), state, dyn) }; return nil }()
			eenv := func() any { if alTruthy(next) { return xaGtypIfElseEnv(test, alTail(next), state, dyn) }; return nil }()
			tonly := alAnd(branch, func() any { return (alTail(cl) == nil) })
			narms := func() any { if (alTruthy(branch) && (!alTruthy(tonly))) { return alCons(alCons(xaMacMkProgn(alTail(cl)), tenv), arms) }; return arms }()
			strictP := alVecRef(state, 10)
			dt := xaGtypDeref(xaGtypPrimaryType(val, alHead(dyn)), alHead(dyn))
			vt0 := func() any {
				if alTruthy(isdef) {
					return "bool"
				} else if (pairp(dt) && alEqual(alHead(dt), "?") && pairp(alTail(dt))) {
					return xaGtypDeref(nth(1, dt), alHead(dyn))
				} else {
					return dt
				}
			}()
			jr := func() any { if ((tonly == nil) || ((!alTruthy(isdef)) && alEqual(vt0, "nil"))) { return alCons(tacc, dyn) }; return xaGtypJoin2Strict(tacc, vt0, dyn, strictP) }()
			ntacc := alHead(jr)
			dyn1 := alTail(jr)
			closed := alOr((next == nil), func() any { return isdef })
			exh := alOr(oexh, func() any { return xaGtypCondLocalNeverNilP(test, oenv, state, alHead(dyn1)) })
			if (alTruthy(closed) || (alTail(cls) == nil)) {
				return xaGtypJoinCondArms(
					narms,
					ntacc,
					alOr(closed, func() any { return exh }),
					oenv,
					rem,
					state,
					dyn1,
				)
			} else {
				return xaGtypEvalCond(alTail(cls), eenv, narms, ntacc, rem, state, dyn1, exh)
			}
		case 8:
			scrut := alVecRef(fr, 1)
			cls := alVecRef(fr, 2)
			hasdef := alVecRef(fr, 3)
			oenv := alVecRef(fr, 4)
			arms := xaGtypPushCaseItems(scrut, cls, oenv, state, dyn, nil)
			if (arms == nil) {
				return xaGtypCont(nil, oenv, rem, state, dyn)
			} else {
				a0 := alHead(arms)
				return xaGtypEval(
					alHead(a0),
					alTail(a0),
					alCons([]any{1, "__err__", alTail(arms), hasdef}, rem),
					state,
					dyn,
				)
			}
		case 10:
			vnm := alVecRef(fr, 1)
			vexp := alVecRef(fr, 2)
			oenv := alVecRef(fr, 3)
			if (alEqual(val, "__err__") || ((val == nil) && (xaGtypEffCastBadP(vexp, alHead(dyn)) == nil))) {
				return xaGtypCont(val, oenv, rem, state, dyn)
			} else {
				ur := xaGtypCompatOne(val, vexp, dyn)
				if alTruthy(alHead(ur)) {
					return xaGtypCont(val, oenv, rem, state, alTail(ur))
				} else {
					panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": setq ", alCat(vnm, alCat(" expected ", alCat(xaGtypFmtEval(vexp, alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(val, alHead(dyn), nil)))))))))
				}
			}
		case 11:
			declt := alVecRef(fr, 1)
			oenv := alVecRef(fr, 2)
			cval := xaGtypPrimaryType(val, alHead(dyn))
			if (declt == nil) {
				return xaGtypCont(cval, oenv, rem, state, dyn)
			} else if alEqual(cval, "__err__") {
				return xaGtypCont(declt, oenv, rem, state, dyn)
			} else {
				ur0 := xaGtypCompatOne(cval, declt, dyn)
				ur := func() any { if alTruthy(alHead(ur0)) { return ur0 }; return xaGtypLitFit(alVecRef(fr, 3), cval, declt, oenv, state, dyn) }()
				if alTruthy(alHead(ur)) {
					dyn1 := alTail(ur)
					return xaGtypCont(
						func() any { if (stringp(declt) && alTruthy(xaGtypEffEraseBadP(cval, alHead(dyn1)))) { return xaGtypResolveEval(cval, alHead(dyn1), nil) }; return xaGtypResolveEval(declt, alHead(dyn1), nil) }(),
						oenv,
						rem,
						state,
						dyn1,
					)
				} else {
					da := xaGtypDeref(cval, alHead(dyn))
					dk := xaGtypDeref(declt, alHead(dyn))
					if (pairp(da) &&
						alEqual(alHead(da), "fn") &&
						pairp(dk) &&
						alEqual(alHead(dk), "fn") &&
						alEqual(xaListLen(nth(1, da)), xaListLen(nth(1, dk))) &&
						(!(alTruthy(xaGtypEffSubP(xaGtypFnEff(da), xaGtypFnEff(dk)))))) {
						panic(alCat("Capability error in ", alCat(alVecRef(state, 0), alCat(": function effect ", alCat(xaGtypFmtEff(xaGtypFnEff(da)), alCat(" exceeds expected ", xaGtypFmtEff(xaGtypFnEff(dk))))))))
					} else {
						panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": let binding expected ", alCat(xaGtypFmtEval(declt, alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(cval, alHead(dyn), nil)))))))
					}
				}
			}
		case 12:
			return xaGtypCont(alVecRef(fr, 1), alVecRef(fr, 2), rem, state, dyn)
		case 13:
			ndone := alCons(xaGtypPrimaryType(val, alHead(dyn)), alVecRef(fr, 1))
			todo := alVecRef(fr, 2)
			oenv := alVecRef(fr, 3)
			if (todo == nil) {
				return xaGtypCont([]any{"values", reverse(ndone)}, oenv, rem, state, dyn)
			} else {
				return xaGtypEval(alHead(todo), oenv, alCons([]any{13, ndone, alTail(todo), oenv}, rem), state, dyn)
			}
		case 14:
			vars := alVecRef(fr, 1)
			body := alVecRef(fr, 2)
			oenv := alVecRef(fr, 3)
			br := xaGtypBindMvlet(vars, val, oenv, state, dyn)
			nenv := alHead(br)
			dyn1 := alTail(br)
			if (body == nil) {
				return xaGtypCont(nil, oenv, rem, state, dyn1)
			} else {
				return xaGtypEval(xaMacMkProgn(body), nenv, rem, state, dyn1)
			}
		case 15:
			return xaGtypCont(
				[]any{"g", "future", []any{xaGtypPrimaryType(val, alHead(dyn))}},
				alVecRef(fr, 1),
				rem,
				state,
				dyn,
			)
		default:
			dval := xaGtypDeref(val, alHead(dyn))
			multi := alVecRef(fr, 2)
			if (alEqual(dval, "bool") || alEqual(dval, "nil")) {
				return xaGtypCont("bool", alVecRef(fr, 1), rem, state, dyn)
			} else if (alTruthy(multi) && (!(dval == nil)) && (!(alEqual(dval, "__err__")))) {
				return xaGtypCont(xaGtypMkOptK(dval, true), alVecRef(fr, 1), rem, state, dyn)
			} else {
				return xaGtypCont(
					func() any { if alTruthy(multi) { return nil }; return val }(),
					alVecRef(fr, 1),
					rem,
					state,
					dyn,
				)
			}
		}
	}
}

// Evaluates a tail expression in the generic typechecker and checks its result against the declared return type `exp`,
// supporting `(values ...)`, `(? T)` subtyping, `(tuple ...)`, and `(fn ... eff)` sub-effecting.
func xaGtypChkRet(expr any, env any, exp any, state any, dyn any) any {
	er := xaGtypEval(expr, env, nil, state, dyn)
	tr := alHead(er)
	dyn1 := alTail(er)
	if ((exp == nil) && (xaGtypEffClaimNegP(tr, alHead(dyn1)) == nil)) {
		return dyn1
	} else {
		dtr := xaGtypDeref(tr, alHead(dyn1))
		dexp := xaGtypDeref(exp, alHead(dyn1))
		strictP := alVecRef(state, 10)
		chkTr := func() any {
			if ((strictP == nil) &&
				pairp(dtr) &&
				alEqual(alHead(dtr), "values") &&
				(xaNthSafe(2, dtr) == nil) &&
				(!(pairp(dexp) && alEqual(alHead(dexp), "values")))) {
				if pairp(nth(1, dtr)) {
					return alHead(nth(1, dtr))
				} else {
					return "nil"
				}
			} else {
				return tr
			}
		}()
		ur0 := xaGtypCompatOne(chkTr, exp, dyn1)
		ur := func() any { if alTruthy(alHead(ur0)) { return ur0 }; return xaGtypLitFit(expr, chkTr, exp, env, state, dyn1) }()
		if alTruthy(alHead(ur)) {
			return alTail(ur)
		} else if (pairp(dtr) &&
			alEqual(alHead(dtr), "fn") &&
			pairp(dexp) &&
			alEqual(alHead(dexp), "fn") &&
			alEqual(xaListLen(nth(1, dtr)), xaListLen(nth(1, dexp))) &&
			(!(alTruthy(xaGtypEffSubP(xaGtypFnEff(dtr), xaGtypFnEff(dexp)))))) {
			panic(alCat("Capability error in ", alCat(alVecRef(state, 0), alCat(": function effect ", alCat(xaGtypFmtEff(xaGtypFnEff(dtr)), alCat(" exceeds expected ", xaGtypFmtEff(xaGtypFnEff(dexp))))))))
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": return expected ", alCat(xaGtypFmtEval(exp, alHead(dyn1), nil), alCat(", got ", xaGtypFmtEval(tr, alHead(dyn1), nil)))))))
		}
	}
}

// Pushes body expressions onto the generic typecheck stack, forwarding `exp` only to the final tail expression.
func xaGtypChkPushSeq(exprs any, env any, exp any, stk any) any {
	if (exprs == nil) {
		return stk
	} else if (alTail(exprs) == nil) {
		return alCons([]any{alHead(exprs), env, exp}, stk)
	} else {
		return xaGtypChkPushSeq(alTail(exprs), env, exp, alCons([]any{alHead(exprs), env, nil}, stk))
	}
}

// Evaluates `let`/`let*` initializers in the generic typechecker and extends `cenv` with inferred/generalized types.
func xaGtypChkLetBnds(bnds any, isstar any, oenv any, cenv any, state any, dyn any) any {
	if (bnds == nil) {
		return alCons(cenv, dyn)
	} else {
		b := alHead(bnds)
		vn := alStr(xaMacBndVar(b))
		evalenv := func() any { if alTruthy(isstar) { return cenv }; return oenv }()
		bgid := alTail(dyn)
		er := xaGtypEval(nth(1, b), evalenv, nil, state, dyn)
		tb := xaGtypPrimaryType(alHead(er), alHead(alTail(er)))
		dyn1 := alTail(er)
		tbind := xaGtypBindValType(vn, tb, bgid, alVecRef(state, 4), alHead(dyn1), state)
		return xaGtypChkLetBnds(
			alTail(bnds),
			isstar,
			oenv,
			xaGtypEnvPutAlias(vn, tbind, nth(1, b), evalenv, alVecRef(state, 4), cenv),
			state,
			dyn1,
		)
	}
}

// Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
// test's generic type `tt` without a `(? T)` wrapper must fit `exp`; a `nil`-typed test never takes the clause.
func xaGtypChkTestOnly(tt any, exp any, state any, dyn any) any {
	dt := xaGtypDeref(xaGtypPrimaryType(tt, alHead(dyn)), alHead(dyn))
	if ((exp == nil) || alEqual(dt, "nil") || alEqual(dt, "__err__")) {
		return dyn
	} else {
		vt := func() any { if (pairp(dt) && alEqual(alHead(dt), "?") && pairp(alTail(dt))) { return xaGtypDeref(nth(1, dt), alHead(dyn)) }; return dt }()
		ur := func() any { if alEqual(vt, "nil") { return alCons(true, dyn) }; return xaGtypCompatOne(vt, exp, dyn) }()
		if alTruthy(alHead(ur)) {
			return alTail(ur)
		} else {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": return expected ", alCat(xaGtypFmtEval(exp, alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(vt, alHead(dyn), nil)))))))
		}
	}
}

// Checks reachable `cond` tests and queues bodies with flow-sensitive `then` and `else` refinements, stopping after a
// catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
func xaGtypChkCondCls(cls any, env any, exp any, state any, dyn any, stk any, exh any) any {
	if (cls == nil) {
		return alCons(dyn, func() any { if (alTruthy(exh) || (exp == nil)) { return stk }; return alCons([]any{nil, env, exp}, stk) }())
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaGtypChkCondCls(alTail(cls), env, exp, state, dyn, stk, exh)
		} else {
			test := alHead(cl)
			er := xaGtypEval(test, env, nil, state, dyn)
			dyn0 := alTail(er)
			isdef := xaTypCondCatchAllP(test, alHead(env), alVecRef(state, 1))
			branch := xaGtypF64TestEnv(test, true, env, state, alHead(dyn0))
			next := xaGtypF64TestEnv(test, nil, env, state, alHead(dyn0))
			tenv := func() any { if alTruthy(branch) { return xaGtypIfThenEnv(test, alTail(branch), state, dyn0) }; return nil }()
			eenv := func() any { if alTruthy(next) { return xaGtypIfElseEnv(test, alTail(next), state, dyn0) }; return nil }()
			tonly := alAnd(branch, func() any { return (alTail(cl) == nil) })
			dyn1 := func() any {
				if alTruthy(tonly) {
					return xaGtypChkTestOnly(
						func() any { if alTruthy(isdef) { return "bool" }; return alHead(er) }(),
						exp,
						state,
						dyn0,
					)
				} else {
					return dyn0
				}
			}()
			s1 := func() any { if (alTruthy(branch) && (!alTruthy(tonly))) { return xaGtypChkPushSeq(alTail(cl), tenv, exp, stk) }; return stk }()
			if ((next == nil) || alTruthy(isdef)) {
				return alCons(dyn1, s1)
			} else {
				return xaGtypChkCondCls(
					alTail(cls),
					eenv,
					exp,
					state,
					dyn1,
					s1,
					alOr(exh, func() any { return xaGtypCondLocalNeverNilP(test, env, state, alHead(dyn1)) }),
				)
			}
		}
	}
}

// Pushes element-wise `(expr env expected_slot)` items onto the check stack for bidirectional `(vec ...)` vs `(tuple ...)` checks.
func xaGtypChkPushTupleElems(args any, es any, env any, stk any) any {
	if ((args == nil) || (es == nil)) {
		return stk
	} else {
		return xaGtypChkPushTupleElems(
			alTail(args),
			alTail(es),
			env,
			alCons([]any{alHead(args), env, alHead(es)}, stk),
		)
	}
}

// Queues `case` clause bodies onto the generic typecheck stack under each arm's ADT-refined environment,
// checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
func xaGtypChkCaseCls(scrut any, cls any, hasdef any, env any, exp any, state any, dyn any, stk any) any {
	if (cls == nil) {
		if (alTruthy(hasdef) || (exp == nil)) {
			return stk
		} else {
			return alCons([]any{nil, env, exp}, stk)
		}
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaGtypChkCaseCls(scrut, alTail(cls), hasdef, env, exp, state, dyn, stk)
		} else {
			nd := alOr(
				hasdef,
				func() any {
					return alAnd(pairp(alTail(cl)), func() any { return xaCaseIsDefHeadP(alHead(cl)) })
				},
			)
			aenv := xaGtypCaseArmEnv(scrut, cl, env, state, dyn)
			s1 := func() any { if (alTail(cl) == nil) { return func() any { if (exp == nil) { return stk }; return alCons([]any{nil, aenv, exp}, stk) }() }; return xaGtypChkPushSeq(alTail(cl), aenv, exp, stk) }()
			return xaGtypChkCaseCls(scrut, alTail(cls), nd, env, exp, state, dyn, s1)
		}
	}
}

// Pushes every expression in `xs` onto the generic typecheck stack with expected type `nil` (`any`).
func xaGtypChkPushAnyList(xs any, env any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaGtypChkPushAnyList(alTail(xs), env, alCons([]any{alHead(xs), env, nil}, stk))
	}
}

// Explicit-stack bidirectional generic typechecker enforcing polymorphic argument, `let*`, `mv-let`, `lambda`,
// `(tuple ...)`, `case`, `cond`, `if`, and return constraints.
func xaGtypChkLoop(stk any, state any, dyn any) any {
	if (stk == nil) {
		return dyn
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		expr := alHead(item)
		env := nth(1, item)
		exp := nth(2, item)
		if (pairp(expr) == nil) {
			if ((exp == nil) && (alVecRef(state, 8) == nil)) {
				return xaGtypChkLoop(rem, state, dyn)
			} else {
				return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
			}
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					if ((exp == nil) && (alVecRef(state, 8) == nil)) {
						return xaGtypChkLoop(rem, state, dyn)
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				case alSym("lambda"):
					dexp := xaGtypUnwrapOpt(exp, alHead(dyn))
					if (pairp(dexp) && alEqual(alHead(dexp), "fn") && pairp(args)) {
						lh := xaParseLambdaHdr(args)
						rawps := nth(0, lh)
						hasret := nth(2, lh)
						rawret := nth(3, lh)
						lbody := nth(4, lh)
						fps := nth(1, dexp)
						fret := nth(2, dexp)
						deff := xaGtypFnEff(dexp)
						if (!(alEqual(xaListLen(rawps), xaListLen(fps)))) {
							panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": return expected ", alCat(xaGtypFmtEval(dexp, alHead(dyn), nil), alCat(", got ", alCat(alStr(xaListLen(rawps)), "-arg lambda")))))))
						} else {
							br := xaGtypBindLamExpected(rawps, fps, env, state, dyn)
							nenv := alHead(br)
							dyn0 := alTail(br)
							leff := xaGtypLamEffBody(lbody, nenv, state, alHead(dyn0))
							_efchk := func() any { if ((!(deff == nil)) && (!(alTruthy(xaGtypEffSubP(leff, deff))))) { return func() any { panic(alCat("Capability error in ", alCat(alVecRef(state, 0), alCat(": function effect ", alCat(xaGtypFmtEff(leff), alCat(" exceeds expected ", xaGtypFmtEff(deff))))))) }() }; return true }()
							if alTruthy(hasret) {
								_rv := xaGtypValidateBodyType(rawret, state)
								dret := xaGtypRawEval(rawret, alVecRef(state, 7), alVecRef(state, 3), nil)
								ur := func() any { if (fret == nil) { return alCons(true, dyn0) }; return xaGtypUnifyOne(dret, fret, dyn0) }()
								if alTruthy(alHead(ur)) {
									return xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, dret, rem), state, alTail(ur))
								} else {
									panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": return expected ", alCat(xaGtypFmtEval(fret, alHead(dyn0), nil), alCat(", got ", xaGtypFmtEval(dret, alHead(dyn0), nil)))))))
								}
							} else {
								return xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, fret, rem), state, dyn0)
							}
						}
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				case alSym("vec"):
					if ((exp == nil) &&
						(alVecRef(state, 8) == nil) &&
						(alVecRef(state, 10) == nil) &&
						(xaAvlGet("vec", alHead(env)) == nil) &&
						(xaSbGet("vec", alVecRef(state, 1)) == nil)) {
						return xaGtypChkLoop(xaGtypChkPushAnyList(args, env, rem), state, dyn)
					} else if ((!(exp == nil)) &&
						(xaAvlGet("vec", alHead(env)) == nil) &&
						(xaSbGet("vec", alVecRef(state, 1)) == nil) &&
						alTruthy(func() any {
							dexp := xaGtypUnwrapOpt(exp, alHead(dyn))
							return (pairp(dexp) && alEqual(alHead(dexp), "g") && alEqual(nth(1, dexp), "tuple"))
						}())) {
						dexp := xaGtypUnwrapOpt(exp, alHead(dyn))
						es := nth(2, dexp)
						if alEqual(xaListLen(args), xaListLen(es)) {
							return xaGtypChkLoop(xaGtypChkPushTupleElems(args, es, env, rem), state, dyn)
						} else {
							panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": return expected ", alCat(xaGtypFmtEval(dexp, alHead(dyn), nil), alCat(", got ", alCat(alStr(xaListLen(args)), "-element vec")))))))
						}
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				case alSym("list"):
					if ((exp == nil) &&
						(alVecRef(state, 8) == nil) &&
						(alVecRef(state, 10) == nil) &&
						(xaAvlGet("list", alHead(env)) == nil) &&
						(xaSbGet("list", alVecRef(state, 1)) == nil)) {
						return xaGtypChkLoop(xaGtypChkPushAnyList(args, env, rem), state, dyn)
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				case alSym("cons"):
					if ((exp == nil) &&
						(alVecRef(state, 8) == nil) &&
						(alVecRef(state, 10) == nil) &&
						pairp(args) &&
						pairp(alTail(args)) &&
						(alTail(alTail(args)) == nil) &&
						(xaAvlGet("cons", alHead(env)) == nil) &&
						(xaSbGet("cons", alVecRef(state, 1)) == nil)) {
						return xaGtypChkLoop(
							alCons([]any{alHead(args), env, nil}, alCons([]any{nth(1, args), env, nil}, rem)),
							state,
							dyn,
						)
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				case alSym("values"):
					if ((exp == nil) && (alVecRef(state, 8) == nil) && (alVecRef(state, 10) == nil)) {
						return xaGtypChkLoop(xaGtypChkPushAnyList(args, env, rem), state, dyn)
					} else {
						dexp := func() any { if (exp == nil) { return nil }; return xaGtypDeref(exp, alHead(dyn)) }()
						if (pairp(dexp) &&
							alEqual(alHead(dexp), "values") &&
							alEqual(xaListLen(args), xaListLen(nth(1, dexp)))) {
							return xaGtypChkLoop(xaGtypChkPushTupleElems(args, nth(1, dexp), env, rem), state, dyn)
						} else {
							return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
						}
					}
				case alSym("error"):
					if ((xaSbHasP("error", alHead(env)) == nil) && (xaSbGet("error", alVecRef(state, 1)) == nil)) {
						return xaGtypChkLoop(rem, state, alTail(xaGtypEval(expr, env, nil, state, dyn)))
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				case alSym("progn"), alSym("with-arena"):
					return xaGtypChkLoop(xaGtypChkPushSeq(args, env, exp, rem), state, dyn)
				case alSym("let"), alSym("let*"):
					lr := xaGtypChkLetBnds(alHead(args), alEq(hd, alSym("let*")), env, env, state, dyn)
					return xaGtypChkLoop(xaGtypChkPushSeq(alTail(args), alHead(lr), exp, rem), state, alTail(lr))
				case alSym("mv-let"):
					pr := xaGtypEval(nth(1, args), env, nil, state, dyn)
					br := xaGtypBindMvlet(alHead(args), alHead(pr), env, state, alTail(pr))
					return xaGtypChkLoop(xaGtypChkPushSeq(alTail(alTail(args)), alHead(br), exp, rem), state, alTail(br))
				case alSym("if"):
					dyn1 := func() any { if pairp(args) { return alTail(xaGtypEval(alHead(args), env, nil, state, dyn)) }; return dyn }()
					yes := func() any { if pairp(args) { return xaGtypF64TestEnv(alHead(args), true, env, state, alHead(dyn1)) }; return alCons(true, env) }()
					no := func() any { if pairp(args) { return xaGtypF64TestEnv(alHead(args), nil, env, state, alHead(dyn1)) }; return alCons(true, env) }()
					tenv := func() any {
						if (alTruthy(yes) && pairp(args)) {
							return xaGtypIfThenEnv(alHead(args), alTail(yes), state, dyn1)
						} else if alTruthy(yes) {
							return alTail(yes)
						} else {
							return env
						}
					}()
					eenv := func() any {
						if (alTruthy(no) && pairp(args)) {
							return xaGtypIfElseEnv(alHead(args), alTail(no), state, dyn1)
						} else if alTruthy(no) {
							return alTail(no)
						} else {
							return env
						}
					}()
					s1 := func() any {
						if alTruthy(no) {
							return alCons([]any{
								func() any { if pairp(alTail(alTail(args))) { return nth(2, args) }; return nil }(),
								eenv,
								exp,
							}, rem)
						} else {
							return rem
						}
					}()
					s2 := func() any { if (alTruthy(yes) && pairp(alTail(args))) { return alCons([]any{nth(1, args), tenv, exp}, s1) }; return s1 }()
					return xaGtypChkLoop(s2, state, dyn1)
				case alSym("cond"):
					cr := xaGtypChkCondCls(args, env, exp, state, dyn, rem, nil)
					return xaGtypChkLoop(alTail(cr), state, alHead(cr))
				case alSym("case"):
					dyn1 := func() any { if pairp(args) { return alTail(xaGtypEval(alHead(args), env, nil, state, dyn)) }; return dyn }()
					s1 := func() any {
						if pairp(alTail(args)) {
							return xaGtypChkCaseCls(alHead(args), alTail(args), nil, env, exp, state, dyn1, rem)
						} else if (exp == nil) {
							return rem
						} else {
							return alCons([]any{nil, env, exp}, rem)
						}
					}()
					return xaGtypChkLoop(s1, state, dyn1)
				case alSym("or"), alSym("and"):
					if (pairp(args) &&
						(alEq(hd, alSym("or")) || (alTail(args) == nil)) &&
						alTruthy(xaGtypFnExpP(exp, dyn))) {
						if alEq(hd, alSym("or")) {
							return xaGtypChkLoop(xaGtypChkPushAll(args, env, exp, rem), state, dyn)
						} else {
							return xaGtypChkLoop(xaGtypChkPushSeq(args, env, exp, rem), state, dyn)
						}
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				default:
					hn := alStr(hd)
					if ((alLen(hn) > 0) && (alAt(hn, 0) == 95)) {
						if alEqual(hn, "__xa_vec_lit") {
							if ((exp == nil) && (alVecRef(state, 8) == nil)) {
								return xaGtypChkLoop(rem, state, dyn)
							} else {
								return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
							}
						} else if (alEqual(hn, "__xa_contract_fail") || alEqual(hn, "__xa_b_error")) {
							return xaGtypChkLoop(rem, state, alTail(xaGtypEval(expr, env, nil, state, dyn)))
						} else if alEqual(hn, "__xa_uniq") {
							if (pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
								return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
							} else {
								return xaGtypChkLoop(
									func() any { if pairp(alTail(args)) { return alCons([]any{nth(1, args), env, exp}, rem) }; return rem }(),
									state,
									dyn,
								)
							}
						} else {
							return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
						}
					} else {
						return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn))
					}
				}
			}
		}
	}
}

// Tests whether the expectation is a function type for bidirectional checking of short-circuit operands.
func xaGtypFnExpP(exp any, dyn any) any {
	d := xaGtypDeref(exp, alHead(dyn))
	return (pairp(d) && alEqual(alHead(d), "fn"))
}

// Pushes `or` operands onto the check stack when expecting a function type `exp`: non-last operands may
// produce `nil` (checked against `(? exp)`), while the final operand must satisfy `exp` directly.
func xaGtypChkPushAll(xs any, env any, exp any, rem any) any {
	if (pairp(xs) == nil) {
		return rem
	} else if (alTail(xs) == nil) {
		return alCons([]any{alHead(xs), env, exp}, rem)
	} else if (alHead(xs) == nil) {
		return xaGtypChkPushAll(alTail(xs), env, exp, rem)
	} else {
		return xaGtypChkPushAll(alTail(xs), env, exp, alCons([]any{alHead(xs), env, xaGtypMkOpt(exp)}, rem))
	}
}

// Sentinel `grtbl` entry for a function whose inferred return type a later round contradicted: it reads as `any`
// everywhere and is sticky, so polymorphic recursion can neither keep the stale round-1 type nor oscillate back to it.
func xaGtypWidenedP(gr any) any {
	return alEqual(gr, "__any__")
}

// Explicit-stack structural equality of two inferred types up to a consistent bijective renaming of `"uv"` variables
// (fresh ids differ between inference rounds), used to detect the fixed point of `xa-gtyp-infer-fix`.
func xaGtypAlphaEqLoop(stk any, m1 any, m2 any) any {
	if (stk == nil) {
		return true
	} else {
		pr := alHead(stk)
		a := alHead(pr)
		b := alTail(pr)
		rem := alTail(stk)
		if (pairp(a) &&
			pairp(b) &&
			alEqual(alHead(a), "uv") &&
			alEqual(alHead(b), "uv") &&
			pairp(alTail(a)) &&
			pairp(alTail(b))) {
			ka := alStr(nth(1, a))
			kb := alStr(nth(1, b))
			ha := xaAvlGet(ka, m1)
			hb := xaAvlGet(kb, m2)
			if ((ha == nil) && (hb == nil)) {
				return xaGtypAlphaEqLoop(rem, xaAvlPut(ka, kb, m1), xaAvlPut(kb, ka, m2))
			} else if ((!(ha == nil)) && (!(hb == nil)) && alEqual(alTail(ha), kb) && alEqual(alTail(hb), ka)) {
				return xaGtypAlphaEqLoop(rem, m1, m2)
			} else {
				return nil
			}
		} else if (pairp(a) && pairp(b)) {
			return xaGtypAlphaEqLoop(
				alCons(alCons(alHead(a), alHead(b)), alCons(alCons(alTail(a), alTail(b)), rem)),
				m1,
				m2,
			)
		} else if (pairp(a) || pairp(b)) {
			return nil
		} else if alEqual(a, b) {
			return xaGtypAlphaEqLoop(rem, m1, m2)
		} else {
			return nil
		}
	}
}

// Tests whether a function last inferred at stamp `s` (`nil`: never) read a callee entry that changed after it: some
// callee in `cs` has a change stamp in `ctm` later than `s`.
func xaGtypStaleP(cs any, ctm any, s any) any {
	if (s == nil) {
		return true
	} else if (cs == nil) {
		return nil
	} else {
		c := alGet(ctm, alHead(cs))
		if ((!(c == nil)) && (c > s)) {
			return true
		} else {
			return xaGtypStaleP(alTail(cs), ctm, s)
		}
	}
}

// Runs one inter-procedural generic return-type inference pass over functions without explicit return annotations,
// returning `(grtbl w changed clk itm ctm)`: an entry contradicted by this round (now `any`/bottom), or a self-recursive
// function whose new type is not a fixed point of its own body (polymorphic recursion), is widened to the sticky
// `"__any__"` sentinel; `changed` lists the names whose entry was added, altered (modulo uv renaming), or widened.
// With a work budget `wlim` (Tier-1 sandbox) the work clock `w` carries over between functions. Each inference is
// stamped from clock `clk` in `itm` and each entry change in `ctm`; unless `full`, a function none of whose `deps`
// callees changed after its last stamp is skipped, since re-inferring it from identical inputs yields an alpha-equal
// type (its own entry is settled by the self-recursion re-check), so `grtbl` and `changed` match a full round.
func xaGtypInferRound(names any, funs any, ft2 any, st0 any, hasGen any, msets any, selfs any, grtbl any, wlim any, w any, chg any, full any, deps any, clk any, itm any, ctm any) any {
	if (names == nil) {
		return []any{grtbl, w, chg, clk, itm, ctm}
	} else {
		fn := alHead(names)
		old := xaSbGetVal(fn, grtbl)
		if (alTruthy(xaGtypWidenedP(old)) ||
			((full == nil) && (xaGtypStaleP(alGet(deps, fn), ctm, alGet(itm, fn)) == nil))) {
			return xaGtypInferRound(
				alTail(names),
				funs,
				ft2,
				st0,
				hasGen,
				msets,
				selfs,
				grtbl,
				wlim,
				w,
				chg,
				full,
				deps,
				clk,
				itm,
				ctm,
			)
		} else {
			frec := alGet(funs, fn)
			params := nth(2, frec)
			body := nth(3, frec)
			midx := func() any { if alTruthy(hasGen) { return xaSbGetVal(" ?gfn-mono", st0) }; return nil }()
			mono := func() any { if (midx == nil) { return nil }; return alGet(midx, fn) }()
			fnidx := func() any { if (mono == nil) { return xaSbGetVal(" ?ft2-norm", st0) }; return nil }()
			fnent := func() any { if (fnidx == nil) { return nil }; return alGet(fnidx, fn) }()
			sktmap := func() any {
				if (!(mono == nil)) {
					return nil
				} else if (hasGen == nil) {
					return nil
				} else {
					tpidx := xaSbGetVal(" ?gfntp-index", st0)
					fntps := func() any { if (tpidx == nil) { return nil }; return alGet(tpidx, fn) }()
					if (fntps == nil) {
						return nil
					} else {
						return xaGtypSkolemTmap(fntps, nil)
					}
				}
			}()
			ptypes0 := func() any {
				if (!(mono == nil)) {
					return alAt(mono, 1)
				} else if (!(fnent == nil)) {
					return alAt(fnent, 1)
				} else {
					gidx := func() any { if alTruthy(hasGen) { return xaSbGetVal(" ?gfn-index", st0) }; return nil }()
					ghit := func() any { if (gidx == nil) { return nil }; return alGet(gidx, fn) }()
					if (ghit == nil) {
						fhit := xaSbGetVal(fn, ft2)
						if (fhit == nil) {
							return nil
						} else {
							return xaGtypNormList(alHead(fhit), nil)
						}
					} else {
						return xaGtypRawList(alHead(ghit), sktmap, st0, nil)
					}
				}
			}()
			ptypes := xaRestFixPtypes(fn, st0, ptypes0)
			mset := alGet(msets, fn)
			r1 := xaGtypInferOne(fn, params, body, ptypes, sktmap, funs, ft2, st0, mset, grtbl, wlim, w)
			inf1 := alHead(r1)
			good := ((!(inf1 == nil)) && (!(alEqual(inf1, "__err__"))))
			fresh := alAnd(
				good,
				func() any {
					return ((old == nil) || (xaGtypAlphaEqLoop([]any{alCons(old, inf1)}, nil, nil) == nil))
				},
			)
			selfr := alAnd(fresh, func() any { return xaSbHasP(fn, selfs) })
			r2 := func() any {
				if alTruthy(selfr) {
					return xaGtypInferOne(
						fn,
						params,
						body,
						ptypes,
						sktmap,
						funs,
						ft2,
						st0,
						mset,
						xaSbPut(fn, inf1, grtbl),
						wlim,
						alTail(r1),
					)
				} else {
					return r1
				}
			}()
			w1 := alTail(r2)
			inf := func() any { if (alTruthy(selfr) && (xaGtypAlphaEqLoop([]any{alCons(inf1, alHead(r2))}, nil, nil) == nil)) { return "__any__" }; return inf1 }()
			itm1 := alPut(itm, fn, clk)
			clk1 := alWrap((clk + 1))
			if (good == nil) {
				if (old == nil) {
					return xaGtypInferRound(
						alTail(names),
						funs,
						ft2,
						st0,
						hasGen,
						msets,
						selfs,
						grtbl,
						wlim,
						w1,
						chg,
						full,
						deps,
						clk1,
						itm1,
						ctm,
					)
				} else {
					return xaGtypInferRound(
						alTail(names),
						funs,
						ft2,
						st0,
						hasGen,
						msets,
						selfs,
						xaSbPut(fn, "__any__", grtbl),
						wlim,
						w1,
						alCons(fn, chg),
						full,
						deps,
						clk1,
						itm1,
						alPut(ctm, fn, clk),
					)
				}
			} else if (fresh == nil) {
				return xaGtypInferRound(
					alTail(names),
					funs,
					ft2,
					st0,
					hasGen,
					msets,
					selfs,
					grtbl,
					wlim,
					w1,
					chg,
					full,
					deps,
					clk1,
					itm1,
					ctm,
				)
			} else {
				return xaGtypInferRound(
					alTail(names),
					funs,
					ft2,
					st0,
					hasGen,
					msets,
					selfs,
					xaSbPut(fn, inf, grtbl),
					wlim,
					w1,
					alCons(fn, chg),
					full,
					deps,
					clk1,
					itm1,
					alPut(ctm, fn, clk),
				)
			}
		}
	}
}

// Evaluates one function body for return-type inference against `grtbl`, returning `(inferred-type . w)`
// (an inferred `fn` type with no concrete part collapses to bare `"fn"`).
func xaGtypInferOne(fn any, params any, body any, ptypes any, sktmap any, funs any, ft2 any, st0 any, mset any, grtbl any, wlim any, w any) any {
	env0 := xaGtypEnvBindParams(params, ptypes, alCons(nil, nil))
	state := xaGtypMakeState(fn, funs, ft2, st0, mset, grtbl, true, sktmap, wlim)
	er := xaGtypEval(xaTypLastExpr(body), env0, nil, state, xaGtypInitDyn(st0, wlim, w))
	w1 := func() any { if (wlim == nil) { return w }; return alTail(alTail(er)) }()
	inf0 := xaGtypResolveEval(alHead(er), alHead(alTail(er)), nil)
	inf := func() any {
		if (pairp(inf0) &&
			alEqual(alHead(inf0), "fn") &&
			(xaGtypFnHasConcreteP(inf0, alHead(alTail(er))) == nil)) {
			return "fn"
		} else if (alEqual(inf0, "nil") || (pairp(inf0) && alEqual(alHead(inf0), "?"))) {
			return nil
		} else {
			return xaGtypWidenInfOpt(inf0)
		}
	}()
	return alCons(inf, w1)
}

// Builds a symbol-keyed copy of `nset` mapping exact and lowercased symbols to canonical function names for fast lookup.
func xaGtypNameSymSet(names any, nset any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fn := alHead(names)
		low := stringDowncase(alStr(fn))
		canon := alGet(nset, low)
		a1 := alPut(acc, alSym(fn), canon)
		a2 := func() any { if alEqual(low, fn) { return a1 }; return alPut(a1, alSym(low), canon) }()
		return xaGtypNameSymSet(alTail(names), nset, a2)
	}
}

// Caches non-self edges and case-insensitive self mentions in the original leaf order, using symbol-keyed O(1) lookup
// to skip `string-downcase` on lowercase symbols.
func xaGtypBodyCallees(x any, stk any, nset any, nsym any, self any, selfS any, selfLs any, seen any, acc any, selfr any) any {
	hasTail := pairp(x)
	hd := func() any { if alTruthy(hasTail) { return alHead(x) }; return x }()
	tl := func() any { if alTruthy(hasTail) { return alTail(x) }; return nil }()
	if (alTruthy(hasTail) && pairp(hd)) {
		return xaGtypBodyCallees(
			hd,
			func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
			nset,
			nsym,
			self,
			selfS,
			selfLs,
			seen,
			acc,
			selfr,
		)
	} else if (symbolp(hd) && (!(hd == nil))) {
		if (alEq(hd, selfS) || alEq(hd, selfLs)) {
			if alTruthy(tl) {
				return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, seen, acc, true)
			} else if (stk == nil) {
				return alCons(true, acc)
			} else {
				return xaGtypBodyCallees(alHead(stk), alTail(stk), nset, nsym, self, selfS, selfLs, seen, acc, true)
			}
		} else {
			r0 := alGet(nsym, hd)
			if (!(r0 == nil)) {
				add := (!(alTruthy(xaSbHasP(r0, seen))))
				a1 := func() any { if alTruthy(add) { return alCons(r0, acc) }; return acc }()
				sn1 := func() any { if alTruthy(add) { return xaSbPut(r0, true, seen) }; return seen }()
				if alTruthy(tl) {
					return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, sn1, a1, selfr)
				} else if (stk == nil) {
					return alCons(selfr, a1)
				} else {
					return xaGtypBodyCallees(alHead(stk), alTail(stk), nset, nsym, self, selfS, selfLs, sn1, a1, selfr)
				}
			} else {
				s := alStr(hd)
				slen := alLen(s)
				if alTruthy(xaStrHasUpperP(s, 0, slen)) {
					k := stringDowncase(s)
					isSelf := alEqual(k, self)
					r := alAnd((!alTruthy(isSelf)), func() any { return alGet(nset, k) })
					add := alAnd(r, func() any { return (!(alTruthy(xaSbHasP(r, seen)))) })
					a1 := func() any { if alTruthy(add) { return alCons(r, acc) }; return acc }()
					sn1 := func() any { if alTruthy(add) { return xaSbPut(r, true, seen) }; return seen }()
					s1 := alOr(selfr, func() any { return isSelf })
					if alTruthy(tl) {
						return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, sn1, a1, s1)
					} else if (stk == nil) {
						return alCons(s1, a1)
					} else {
						return xaGtypBodyCallees(alHead(stk), alTail(stk), nset, nsym, self, selfS, selfLs, sn1, a1, s1)
					}
				} else if alTruthy(tl) {
					return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, seen, acc, selfr)
				} else if (stk == nil) {
					return alCons(selfr, acc)
				} else {
					return xaGtypBodyCallees(alHead(stk), alTail(stk), nset, nsym, self, selfS, selfLs, seen, acc, selfr)
				}
			}
		}
	} else if alTruthy(tl) {
		return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, seen, acc, selfr)
	} else if (stk == nil) {
		return alCons(selfr, acc)
	} else {
		return xaGtypBodyCallees(alHead(stk), alTail(stk), nset, nsym, self, selfS, selfLs, seen, acc, selfr)
	}
}

// Keeps the original case-insensitive vertex mapping, including collisions with declared functions.
func xaGtypNameSet(names any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaGtypNameSet(alTail(names), alPut(acc, stringDowncase(alStr(alHead(names))), alHead(names)))
	}
}

// Indexes bodies that participate in inference; declared returns and empty bodies have no inference step.
func xaGtypInferNames(names any, funs any, st0 any, hasGen any, acc any) any {
	return xaGtypInferNamesIdx(
		names,
		funs,
		func() any { if alTruthy(hasGen) { return xaSbGetVal(" ?gfn-index", st0) }; return nil }(),
		acc,
	)
}

// Indexed worker for `xa-gtyp-infer-names` reading raw return annotations from `" ?gfn-index"`.
func xaGtypInferNamesIdx(names any, funs any, gidx any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fn := alHead(names)
		body := nth(3, alGet(funs, fn))
		rawret := func() any { if (gidx == nil) { return nil }; return alTail(alGet(gidx, fn)) }()
		return xaGtypInferNamesIdx(
			alTail(names),
			funs,
			gidx,
			func() any { if (alTruthy(body) && (rawret == nil)) { return alCons(fn, acc) }; return acc }(),
		)
	}
}

// Builds the forward dependency map and the self-mention set, retaining all vertices that can affect the old postorder.
// A dependency on a declared function can still order inferred functions through its body; the reverse map is
// rebuilt from `deps` by `xa-gtyp-rdeps-loop` only when a non-converged fixpoint needs it.
func xaGtypCallGraph(ns any, nset any, nsym any, funs any, deps any, selfs any) any {
	if (ns == nil) {
		return alCons(deps, selfs)
	} else {
		fn := alHead(ns)
		body := nth(3, alGet(funs, fn))
		low := stringDowncase(fn)
		rel := func() any { if alTruthy(body) { return xaGtypBodyCallees(body, nil, nset, nsym, low, alSym(fn), alSym(low), nil, nil, nil) }; return nil }()
		cs := func() any { if (rel == nil) { return nil }; return alTail(rel) }()
		return xaGtypCallGraph(
			alTail(ns),
			nset,
			nsym,
			funs,
			func() any { if alTruthy(cs) { return alPut(deps, fn, cs) }; return deps }(),
			func() any { if (alTruthy(rel) && alTruthy(alHead(rel))) { return xaSbPut(fn, true, selfs) }; return selfs }(),
		)
	}
}

// Records `fn` as a caller of every callee in `cs` in the reverse call map.
func xaGtypAddCallers(cs any, fn any, rdeps any) any {
	if (cs == nil) {
		return rdeps
	} else {
		return xaGtypAddCallers(
			alTail(cs),
			fn,
			xaSbPut(alHead(cs), alCons(fn, xaSbGetVal(alHead(cs), rdeps)), rdeps),
		)
	}
}

// Rebuilds the reverse call map from the forward `deps` of `xa-gtyp-call-graph`, visiting vertices `ns` in the same
// order so every callee's caller list matches an eager build.
func xaGtypRdepsLoop(ns any, deps any, rdeps any) any {
	if (ns == nil) {
		return rdeps
	} else {
		return xaGtypRdepsLoop(alTail(ns), deps, xaGtypAddCallers(alGet(deps, alHead(ns)), alHead(ns), rdeps))
	}
}

// Marks the exact names to retain after touring the full dependency graph.
func xaGtypNameSetExact(names any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaGtypNameSetExact(alTail(names), alPut(acc, alHead(names), true))
	}
}

// Explicit-stack DFS in the original edge order, yielding only vertices with an inference step.
func xaGtypTopoLoop(todo any, stk any, deps any, seen any, active any, acc any) any {
	if pairp(stk) {
		fr := alHead(stk)
		fn := alHead(fr)
		rem := alTail(fr)
		rest := alTail(stk)
		if (rem == nil) {
			return xaGtypTopoLoop(
				todo,
				rest,
				deps,
				seen,
				active,
				func() any { if ((active == nil) || alHas(active, fn)) { return alCons(fn, acc) }; return acc }(),
			)
		} else if alHas(seen, alHead(rem)) {
			return xaGtypTopoLoop(todo, alCons(alCons(fn, alTail(rem)), rest), deps, seen, active, acc)
		} else {
			c := alHead(rem)
			return xaGtypTopoLoop(
				todo,
				alCons(alCons(c, alGet(deps, c)), alCons(alCons(fn, alTail(rem)), rest)),
				deps,
				alPut(seen, c, true),
				active,
				acc,
			)
		}
	} else if (todo == nil) {
		return reverse(acc)
	} else if alHas(seen, alHead(todo)) {
		return xaGtypTopoLoop(alTail(todo), stk, deps, seen, active, acc)
	} else {
		return xaGtypTopoLoop(
			alTail(todo),
			[]any{alCons(alHead(todo), alGet(deps, alHead(todo)))},
			deps,
			alPut(seen, alHead(todo), true),
			active,
			acc,
		)
	}
}

// Widens the entries changed in a non-converged last round and every inferred entry that transitively depends on
// them (it may have been computed from their stale values) to `"__any__"`; unrelated entries keep their types.
func xaGtypWidenDeps(work any, rdeps any, grtbl any, seen any) any {
	if (work == nil) {
		return grtbl
	} else if alTruthy(xaSbHasP(alHead(work), seen)) {
		return xaGtypWidenDeps(alTail(work), rdeps, grtbl, seen)
	} else {
		fn := alHead(work)
		g2 := func() any { if (xaSbGetVal(fn, grtbl) == nil) { return grtbl }; return xaSbPut(fn, "__any__", grtbl) }()
		return xaGtypWidenDeps(
			xaRevPrepend(xaSbGetVal(fn, rdeps), alTail(work)),
			rdeps,
			g2,
			xaSbPut(fn, true, seen),
		)
	}
}

// Re-runs inference rounds (in call-graph postorder) from `grtbl` until a round changes nothing (a consistent fixed
// point, so no stale round-1 type survives a later widening); after `left` more rounds without convergence the last
// round's changes and their transitive dependents (through the reverse map of `deps` over `cgnames`) are widened.
// Rounds re-infer only stale functions unless `full`. Returns `(grtbl . w)`.
func xaGtypInferFix(names any, funs any, ft2 any, st0 any, hasGen any, msets any, selfs any, grtbl any, wlim any, w any, left any, cgnames any, deps any, chg any, full any, clk any, itm any, ctm any) any {
	if (left <= 0) {
		return alCons(xaGtypWidenDeps(chg, xaGtypRdepsLoop(cgnames, deps, nil), grtbl, nil), w)
	} else {
		r := xaGtypInferRound(
			names,
			funs,
			ft2,
			st0,
			hasGen,
			msets,
			selfs,
			grtbl,
			wlim,
			w,
			nil,
			full,
			deps,
			clk,
			itm,
			ctm,
		)
		if (nth(2, r) == nil) {
			return alCons(nth(0, r), nth(1, r))
		} else {
			return xaGtypInferFix(
				names,
				funs,
				ft2,
				st0,
				hasGen,
				msets,
				selfs,
				nth(0, r),
				wlim,
				nth(1, r),
				(left - 1),
				cgnames,
				deps,
				nth(2, r),
				full,
				nth(3, r),
				nth(4, r),
				nth(5, r),
			)
		}
	}
}

// True when any element in type list `ts` is a compound pair (`(g ...)`, `(fn ...)`, `(or ...)`, etc.).
func xaGtypListHasPairP(ts any) any {
	if (ts == nil) {
		return nil
	} else if pairp(alHead(ts)) {
		return true
	} else {
		return xaGtypListHasPairP(alTail(ts))
	}
}

// Runs generic bidirectional typechecking across every function in the module using inferred `grtbl` return types,
// carrying the sandbox work clock `w` across functions when `wlim` is set; returns the final clock.
func xaGtypChkDefuns(names any, funs any, ft2 any, st0 any, hasGen any, msets any, grtbl any, wlim any, w any) any {
	return xaGtypChkDefunsIdx(
		names,
		funs,
		ft2,
		st0,
		hasGen,
		func() any { if alTruthy(hasGen) { return xaSbGetVal(" ?gfn-index", st0) }; return nil }(),
		func() any { if alTruthy(hasGen) { return xaSbGetVal(" ?gfn-mono", st0) }; return nil }(),
		func() any { if alTruthy(hasGen) { return xaSbGetVal(" ?gfntp-index", st0) }; return nil }(),
		func() any { if alTruthy(hasGen) { return xaSbGetVal(" ?gfneff-index", st0) }; return nil }(),
		xaSbGetVal(" ?ft2-norm", st0),
		msets,
		grtbl,
		wlim,
		w,
	)
}

// Indexed worker for `xa-gtyp-chk-defuns` reusing precomputed monomorphic and normalized signature tables.
func xaGtypChkDefunsIdx(names any, funs any, ft2 any, st0 any, hasGen any, gidx any, midx any, tpidx any, efidx any, fnidx any, msets any, grtbl any, wlim any, w any) any {
	if (names == nil) {
		return w
	} else {
		fn := alHead(names)
		frec := alGet(funs, fn)
		params := nth(2, frec)
		body := nth(3, frec)
		if (body == nil) {
			return xaGtypChkDefunsIdx(
				alTail(names),
				funs,
				ft2,
				st0,
				hasGen,
				gidx,
				midx,
				tpidx,
				efidx,
				fnidx,
				msets,
				grtbl,
				wlim,
				w,
			)
		} else {
			mono := func() any { if (midx == nil) { return nil }; return alGet(midx, fn) }()
			fnent := func() any { if ((mono == nil) && (!(fnidx == nil))) { return alGet(fnidx, fn) }; return nil }()
			ghit := func() any { if ((!(mono == nil)) || (gidx == nil)) { return nil }; return alGet(gidx, fn) }()
			rawps := func() any { if (ghit == nil) { return nil }; return alHead(ghit) }()
			rawret := func() any { if (ghit == nil) { return nil }; return alTail(ghit) }()
			fntps := func() any { if ((!(mono == nil)) || (tpidx == nil)) { return nil }; return alGet(tpidx, fn) }()
			sktmap0 := func() any { if (fntps == nil) { return nil }; return xaGtypSkolemTmap(fntps, nil) }()
			sktmap := func() any { if ((mono == nil) && (!(efidx == nil)) && alHas(efidx, fn)) { return xaGtypRetOnlyTmap(fn, rawps, st0, sktmap0) }; return sktmap0 }()
			fhit := func() any { if ((!(mono == nil)) || (!(fnent == nil))) { return nil }; return xaSbGetVal(fn, ft2) }()
			ptypes0 := func() any {
				if (!(mono == nil)) {
					return alAt(mono, 1)
				} else if (!(fnent == nil)) {
					return alAt(fnent, 1)
				} else if (ghit == nil) {
					if (fhit == nil) {
						return nil
					} else {
						return xaGtypNormList(alHead(fhit), nil)
					}
				} else {
					return xaGtypRawList(rawps, sktmap, st0, nil)
				}
			}()
			ptypes := xaRestFixPtypes(fn, st0, ptypes0)
			ret := func() any {
				if (!(mono == nil)) {
					if alTruthy(alAt(mono, 2)) {
						return alAt(mono, 3)
					} else {
						fh := xaSbGetVal(fn, ft2)
						rb := func() any { if (fh == nil) { return nil }; return xaGtypNormBase(alTail(fh)) }()
						if (alTruthy(hasGen) && alTruthy(xaTypStypesGenericP(rb, st0))) {
							return nil
						} else {
							return rb
						}
					}
				} else if (!(fnent == nil)) {
					return alAt(fnent, 2)
				} else if (!(rawret == nil)) {
					return xaGtypRawEval(rawret, sktmap, st0, nil)
				} else {
					rbase := func() any { if (fhit == nil) { return nil }; return xaGtypNormBase(alTail(fhit)) }()
					if (alTruthy(hasGen) && alTruthy(xaTypStypesGenericP(rbase, st0))) {
						return nil
					} else {
						return rbase
					}
				}
			}()
			mset := alGet(msets, fn)
			env0 := xaGtypEnvBindParams(params, ptypes, alCons(nil, nil))
			state := xaGtypMakeState(fn, funs, ft2, st0, mset, grtbl, nil, sktmap, wlim)
			dyn0 := xaGtypChkLoop(xaGtypChkPushSeq(body, env0, ret, nil), state, xaGtypInitDyn(st0, wlim, w))
			dyn := xaGtypEffTpDrain(state, dyn0)
			return xaGtypChkDefunsIdx(
				alTail(names),
				funs,
				ft2,
				st0,
				hasGen,
				gidx,
				midx,
				tpidx,
				efidx,
				fnidx,
				msets,
				grtbl,
				wlim,
				func() any { if (wlim == nil) { return w }; return alTail(dyn) }(),
			)
		}
	}
}

// Single-pass index builder over `st0` keys collecting raw signatures, function type/effect params, `" ?user_std:"`,
// and whether any `struct:`/`data:` entries exist.
func xaGtypIndexAll(keys any, st0 any, gidx any, tpidx any, efidx any, hasUstd any, hasSd any) any {
	if (keys == nil) {
		return []any{gidx, tpidx, efidx, hasUstd, hasSd}
	} else {
		k := alHead(keys)
		n := alLen(k)
		if ((n >= 6) && alTruthy(stringEqAt(k, 0, " ?gfn:"))) {
			return xaGtypIndexAll(
				alTail(keys),
				st0,
				alPut(gidx, alSub(k, 6, n), alGet(st0, k)),
				tpidx,
				efidx,
				hasUstd,
				hasSd,
			)
		} else if ((n >= 8) && alTruthy(stringEqAt(k, 0, " ?gfntp:"))) {
			return xaGtypIndexAll(
				alTail(keys),
				st0,
				gidx,
				alPut(tpidx, alSub(k, 8, n), alGet(st0, k)),
				efidx,
				hasUstd,
				hasSd,
			)
		} else if ((n >= 9) && alTruthy(stringEqAt(k, 0, " ?gfneff:"))) {
			return xaGtypIndexAll(
				alTail(keys),
				st0,
				gidx,
				tpidx,
				alPut(efidx, alSub(k, 9, n), alGet(st0, k)),
				hasUstd,
				hasSd,
			)
		} else if ((hasUstd == nil) && (n >= 11) && alTruthy(stringEqAt(k, 0, " ?user_std:"))) {
			return xaGtypIndexAll(alTail(keys), st0, gidx, tpidx, efidx, true, hasSd)
		} else if ((hasSd == nil) &&
			(((n >= 7) && alTruthy(stringEqAt(k, 0, "struct:"))) ||
				((n >= 5) && alTruthy(stringEqAt(k, 0, "data:"))))) {
			return xaGtypIndexAll(alTail(keys), st0, gidx, tpidx, efidx, hasUstd, true)
		} else {
			return xaGtypIndexAll(alTail(keys), st0, gidx, tpidx, efidx, hasUstd, hasSd)
		}
	}
}

// Precomputes evaluated monomorphic signatures `#(argc iptypes has-rawret iret has-compound all-nil-p)` for every
// non-generic, non-effect-poly function in `gidx` so call sites and body checks skip raw-type re-evaluation.
func xaGtypBuildMono(ks any, gidx any, tpidx any, efidx any, alltp any, st0 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		fn := alHead(ks)
		ghit := alGet(gidx, fn)
		rawps := alHead(ghit)
		rawret := alTail(ghit)
		if ((alTruthy(tpidx) && alHas(tpidx, fn)) || (alTruthy(efidx) && alHas(efidx, fn))) {
			return xaGtypBuildMono(alTail(ks), gidx, tpidx, efidx, alltp, st0, acc)
		} else if ((rawret == nil) && alTruthy(xaGtypAllNilP(rawps))) {
			return xaGtypBuildMono(
				alTail(ks),
				gidx,
				tpidx,
				efidx,
				alltp,
				st0,
				alPut(acc, fn, []any{xaListLen(rawps), rawps, nil, nil, nil, true}),
			)
		} else if ((!(alltp == nil)) &&
			(!(alHead(xaGtypFreshTmapLoop([]any{rawps, rawret}, alltp, nil, 0)) == nil))) {
			return xaGtypBuildMono(alTail(ks), gidx, tpidx, efidx, alltp, st0, acc)
		} else {
			iptypes := xaGtypRawList(rawps, nil, st0, nil)
			hasret := (!(rawret == nil))
			iret := func() any { if alTruthy(hasret) { return xaGtypRawEval(rawret, nil, st0, nil) }; return nil }()
			bigret := alAnd(
				hasret,
				func() any {
					return (pairp(iret) && (xaGtypSizeN([]any{iret}, nil, 0, xaGtypSizeLim()) > xaGtypSizeLim()))
				},
			)
			if alTruthy(bigret) {
				return xaGtypBuildMono(alTail(ks), gidx, tpidx, efidx, alltp, st0, acc)
			} else {
				hasc := xaGtypListHasPairP(iptypes)
				allnil := xaGtypAllNilP(iptypes)
				return xaGtypBuildMono(
					alTail(ks),
					gidx,
					tpidx,
					efidx,
					alltp,
					st0,
					alPut(acc, fn, []any{xaListLen(rawps), iptypes, hasret, iret, hasc, allnil}),
				)
			}
		}
	}
}

// Pre-normalizes `ft2` signatures not covered by `gidx` into `#(argc ptypes ret has-compound all-nil-p)`.
func xaGtypBuildFt2Norm(ks any, ft2 any, gidx any, hasGen any, st0 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		fn := alHead(ks)
		if (alTruthy(gidx) && alHas(gidx, fn)) {
			return xaGtypBuildFt2Norm(alTail(ks), ft2, gidx, hasGen, st0, acc)
		} else {
			fhit := alGet(ft2, fn)
			ptypes := xaGtypNormList(alHead(fhit), nil)
			rbase := xaGtypNormBase(alTail(fhit))
			rt := func() any { if (alTruthy(hasGen) && alTruthy(xaTypStypesGenericP(rbase, st0))) { return nil }; return rbase }()
			hasc := xaGtypListHasPairP(ptypes)
			allnil := xaGtypAllNilP(ptypes)
			return xaGtypBuildFt2Norm(
				alTail(ks),
				ft2,
				gidx,
				hasGen,
				st0,
				alPut(acc, fn, []any{xaListLen(ptypes), ptypes, rt, hasc, allnil}),
			)
		}
	}
}

// Pre-indexes raw signatures once for this checker invocation, including cross-module signatures.
func xaGtypIndexRaws(keys any, st0 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		n := alLen(k)
		a1 := func() any { if ((n >= 6) && alTruthy(stringEqAt(k, 0, " ?gfn:"))) { return xaSbPut(alSub(k, 6, n), alGet(st0, k), acc) }; return acc }()
		return xaGtypIndexRaws(alTail(keys), st0, a1)
	}
}

// Runs postorder return inference and bottom-flag discovery before checking each definition.
// The sandbox keeps the original order of every charged inference, probe, and body check. A module with generics
// also records its mutation sets (for generic re-checks) and its nominal effect-claim table in `st0`.
func xaGtypCheckModLim(names any, funs any, tops any, ft2 any, st0 any, msets any, wlim any) any {
	hasGen := xaSbHasP(" ?has_gen", st0)
	st1 := func() any { if (st0 == nil) { return map[any]any{} }; return st0 }()
	keys := mapKeys(st1)
	ix := xaGtypIndexAll(keys, st1, map[any]any{}, map[any]any{}, map[any]any{}, nil, nil)
	gidx0 := nth(0, ix)
	tpidx0 := nth(1, ix)
	efidx0 := nth(2, ix)
	hasUstd := nth(3, ix)
	hasSd := nth(4, ix)
	gidx := func() any { if (alTruthy(hasGen) && (alLen(gidx0) > 0)) { return gidx0 }; return nil }()
	tpidx := func() any { if (alTruthy(hasGen) && (alLen(tpidx0) > 0)) { return tpidx0 }; return nil }()
	efidx := func() any { if (alTruthy(hasGen) && (alLen(efidx0) > 0)) { return efidx0 }; return nil }()
	alltp := func() any { if (gidx == nil) { return nil }; return xaSbGetVal(" ?all_tparams", st1) }()
	midx := func() any { if (gidx == nil) { return nil }; return xaGtypBuildMono(mapKeys(gidx), gidx, tpidx, efidx, alltp, st1, map[any]any{}) }()
	fnidx := func() any { if (ft2 == nil) { return nil }; return xaGtypBuildFt2Norm(mapKeys(ft2), ft2, gidx, hasGen, st1, map[any]any{}) }()
	st0a := alPut(alPut(alPut(alPut(alPut(alPut(alPut(st1, " ?gfn-index", gidx), " ?gfntp-index", tpidx), " ?gfneff-index", efidx), " ?gfn-mono", midx), " ?ft2-norm", fnidx), " ?has-user-std", hasUstd), " ?has-struct-data", hasSd)
	st0b := func() any { if alTruthy(hasGen) { return xaGtypWithClaimNoms(keys, xaGtypWithTvarNoms(keys, alPut(st0a, " ?gtyp-msets", msets))) }; return st0a }()
	evtbl := func() any { if alTruthy(hasGen) { return xaGtypEffvarTbl(keys, st0b) }; return nil }()
	st0_2 := func() any { if (evtbl == nil) { return st0b }; return alPut(st0b, " ?effcov", evtbl) }()
	eligible := xaGtypInferNames(names, funs, st0_2, hasGen, nil)
	c1 := func() any { if alTruthy(hasGen) { return xaGtypFlagCands(names, funs, st0_2, nil, true, nil) }; return nil }()
	f1 := func() any { if (c1 == nil) { return alCons(nil, 1) }; return xaGtypFlagsFix(c1, funs, ft2, st0_2, msets, xaGtypFlagsSeed(c1, nil), 0, wlim, 1) }()
	r3 := func() any { if (eligible == nil) { return f1 }; return xaGtypInferMod(names, eligible, funs, ft2, st0_2, hasGen, msets, wlim, f1) }()
	gr3 := alHead(r3)
	w3 := xaGtypChkDefuns(names, funs, ft2, st0_2, hasGen, msets, gr3, wlim, alTail(r3))
	if (tops == nil) {
		return true
	} else {
		tmset := xaTypScanMsetLoop(tops, nil)
		tstate := xaGtypMakeState("<top>", funs, ft2, st0_2, tmset, gr3, nil, nil, wlim)
		tdyn := xaGtypChkLoop(
			xaGtypChkPushSeq(tops, alCons(nil, nil), nil, nil),
			tstate,
			xaGtypInitDyn(st0_2, wlim, w3),
		)
		_dr := xaGtypEffTpDrain(tstate, tdyn)
		return true
	}
}

// Inference keeps the postorder of the full dependency graph, even through non-inferred definitions. Fixpoint rounds
// re-infer only stale functions (see `xa-gtyp-infer-round`) except under a sandbox work budget, whose clock must
// charge every body, or when two definitions share a case-folded name (the case-insensitive edges could then miss a
// read entry).
func xaGtypInferMod(names any, eligible any, funs any, ft2 any, st0 any, hasGen any, msets any, wlim any, f1 any) any {
	nset := xaGtypNameSet(names, map[any]any{})
	nsym := xaGtypNameSymSet(names, nset, map[any]any{})
	nn := alLen(names)
	cg := xaGtypCallGraph(names, nset, nsym, funs, map[any]any{}, nil)
	deps := alHead(cg)
	selfs := alTail(cg)
	full := ((!(wlim == nil)) || (!(alLen(nset) == nn)))
	active := func() any { if alEq(alLen(eligible), nn) { return nil }; return xaGtypNameSetExact(eligible, map[any]any{}) }()
	inames := xaGtypTopoLoop(names, nil, deps, map[any]any{}, active, nil)
	r1 := xaGtypInferRound(
		inames,
		funs,
		ft2,
		st0,
		hasGen,
		msets,
		selfs,
		alHead(f1),
		wlim,
		alTail(f1),
		nil,
		true,
		deps,
		0,
		map[any]any{},
		map[any]any{},
	)
	gr1 := nth(0, r1)
	ch1 := nth(2, r1)
	r2 := func() any {
		if ((gr1 == nil) || ((wlim == nil) && (ch1 == nil))) {
			return alCons(gr1, nth(1, r1))
		} else {
			return xaGtypInferFix(
				inames,
				funs,
				ft2,
				st0,
				hasGen,
				msets,
				selfs,
				gr1,
				wlim,
				nth(1, r1),
				4,
				names,
				deps,
				ch1,
				full,
				nth(3, r1),
				nth(4, r1),
				nth(5, r1),
			)
		}
	}()
	gr2 := alHead(r2)
	c2 := func() any { if (alTruthy(hasGen) && alTruthy(gr2)) { return xaGtypFlagCands(eligible, funs, st0, gr2, nil, nil) }; return nil }()
	if (c2 == nil) {
		return r2
	} else {
		f2 := xaGtypFlagsFix(c2, funs, ft2, st0, msets, xaGtypFlagsSeed(c2, gr2), 0, wlim, alTail(r2))
		r3a := xaGtypInferRound(
			inames,
			funs,
			ft2,
			st0,
			hasGen,
			msets,
			selfs,
			alHead(f2),
			wlim,
			alTail(f2),
			nil,
			true,
			deps,
			0,
			map[any]any{},
			map[any]any{},
		)
		if (nth(2, r3a) == nil) {
			return alCons(nth(0, r3a), nth(1, r3a))
		} else {
			return xaGtypInferFix(
				inames,
				funs,
				ft2,
				st0,
				hasGen,
				msets,
				selfs,
				nth(0, r3a),
				wlim,
				nth(1, r3a),
				4,
				names,
				deps,
				nth(2, r3a),
				full,
				nth(3, r3a),
				nth(4, r3a),
				nth(5, r3a),
			)
		}
	}
}

// `pmap-vec` worker entry checking gradual types on one slice of functions (`t` or `nil`, trapping on first error).
func xaTypChkChunkWorker(task any) any {
	return xaTypChkDefuns(alAt(task, 0), alAt(task, 1), alAt(task, 2), alAt(task, 3), alAt(task, 4))
}

// Builds chunk task vector for parallel `xa-typ-chk-defuns-par`.
func xaTypChkMkTasks(chunks any, funs any, ftypes any, stypes any, msets any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaTypChkMkTasks(
			alTail(chunks),
			funs,
			ftypes,
			stypes,
			msets,
			alCons([]any{alHead(chunks), funs, ftypes, stypes, msets}, acc),
		)
	}
}

// Verifies every worker chunk in `res-vec` returned non-nil.
func xaTypChkAllOkP(rv any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(rv, i) == nil) {
		return nil
	} else {
		return xaTypChkAllOkP(rv, alWrap((i + 1)), n)
	}
}

// Runs gradual typechecking over `names`, parallelizing via `pmap-vec` only for large non-sandbox modules (>=1024 defs).
func xaTypChkDefunsPar(names any, funs any, ftypes any, stypes any, msets any, sb any) any {
	n := xaListLen(names)
	if ((sb == nil) && (n >= 1024)) {
		nw := 8
		chunks := xaO2SplitNamesLoop(names, nw, alWrap(alDiv(n, nw)), alMod(n, nw), nil)
		tasks := xaTypChkMkTasks(chunks, funs, ftypes, stypes, msets, nil)
		rv := pmapVec(xaTypChkChunkWorker, tasks)
		return xaTypChkAllOkP(rv, 0, alLen(rv))
	} else {
		return xaTypChkDefuns(names, funs, ftypes, stypes, msets)
	}
}

// Runs non-generic gradual bidirectional typechecking over all module functions against their declared signatures.
func xaTypChkDefuns(names any, funs any, ftypes any, stypes any, msets any) any {
	if (names == nil) {
		return true
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		params := nth(2, frec)
		body := nth(3, frec)
		if (body == nil) {
			return xaTypChkDefuns(alTail(names), funs, ftypes, stypes, msets)
		} else {
			fhit := xaSbGetVal(fn, ftypes)
			ptypes := func() any { if (fhit == nil) { return nil }; return alHead(fhit) }()
			ret := func() any { if (fhit == nil) { return 0 }; return alTail(fhit) }()
			mset := alGet(msets, fn)
			env0 := xaTypEnvBindParams(params, ptypes, nil)
			state := []any{fn, ftypes, stypes, mset, nil, funs}
			if alTruthy(xaTypChkLoop(xaTypChkPushSeq(body, env0, ret, nil), state)) {
				return xaTypChkDefuns(alTail(names), funs, ftypes, stypes, msets)
			} else {
				return nil
			}
		}
	}
}

// Tests whether `stypes` holds no real type/generic/struct/data metadata, ignoring the soft `" ?has_ho"` /
// `" ?has_ho_strong"` pre-scan flags and the `" ?rest_none"` marker `xa-rstl-lower-cmod` leaves on a module
// without `&rest`.
func xaTypStHasOnlyHoP(st any) any {
	return ((st == nil) ||
		(mapp(st) &&
			alEqual(alLen(st), (func() any { if alHas(st, " ?has_ho") { return 1 }; return 0 }() + (func() any { if alHas(st, " ?has_ho_strong") { return 1 }; return 0 }() + func() any { if alHas(st, " ?rest_none") { return 1 }; return 0 }())))))
}

// Fast-path check testing whether both `ftypes` and `stypes` have no type/generic metadata (ignoring HO pre-scan flags).
func xaTypTableEmptyP(tt any) any {
	return alOr(
		(tt == nil),
		func() any {
			return alAnd((alHead(tt) == nil), func() any { return xaTypStHasOnlyHoP(alHead(alTail(tt))) })
		},
	)
}

// Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value.
func xaParseUintStr(s any, idx any, acc any) any {
	if (idx >= alLen(s)) {
		return acc
	} else {
		c := (charCode(alSub(s, idx, (idx + 1))) - 48)
		if ((c >= 0) && (c <= 9)) {
			return xaParseUintStr(s, (idx + 1), ((acc * 10) + c))
		} else {
			return acc
		}
	}
}

// Builds a shadow-proof `__xa_b_*` boolean predicate AST validating non-nullable runtime value `vsym` against `pt`
// (matching `defun` guards on 61-bit fixnum `i64`, `pvec` invariants, plain subtag-104 tuples/boxed structs/ADTs, and raw `f64`/`i64` structs).
func xaInlineTypeGuardBase(vsym any, pt any, st0 any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return nil
	} else if alTruthy(xaNormOrDescP(pt)) {
		return xaInlineOrGuard(alTail(pt), vsym, st0, nil)
	} else if alEqual(pt, 1) {
		return []any{
			alSym("and"),
			[]any{alSym("__xa_b_numberp"), vsym},
			[]any{alSym("__xa_b_not"), []any{alSym("__xa_b_f64p"), vsym}},
			[]any{alSym("__xa_b_>="), vsym, -1152921504606846976},
			[]any{alSym("__xa_b_<="), vsym, 1152921504606846975},
		}
	} else if alEqual(pt, "f64") {
		return []any{alSym("__xa_b_f64p"), vsym}
	} else if alEqual(pt, "int") {
		return []any{
			alSym("and"),
			[]any{alSym("__xa_b_numberp"), vsym},
			[]any{alSym("__xa_b_not"), []any{alSym("__xa_b_f64p"), vsym}},
		}
	} else if alEqual(pt, "num") {
		return []any{alSym("or"), []any{alSym("__xa_b_numberp"), vsym}, []any{alSym("__xa_b_f64p"), vsym}}
	} else if alEqual(pt, "str") {
		return []any{alSym("__xa_b_stringp"), vsym}
	} else if alEqual(pt, "sym") {
		return []any{alSym("__xa_b_symbolp"), vsym}
	} else if alEqual(pt, "pair") {
		return []any{alSym("__xa_b_pairp"), vsym}
	} else if alEqual(pt, "fn") {
		return []any{alSym("__xa_b_functionp"), vsym}
	} else if alEqual(pt, "list") {
		return []any{alSym("or"), []any{alSym("__xa_b_null"), vsym}, []any{alSym("__xa_b_pairp"), vsym}}
	} else if alEqual(pt, "vec") {
		return []any{alSym("__xa_b_vecp"), vsym}
	} else if alEqual(pt, "map") {
		return []any{alSym("__xa_b_mapp"), vsym}
	} else if alEqual(pt, "slice") {
		return []any{alSym("__xa_b_slicep"), vsym}
	} else if alEqual(pt, "strbuf") {
		return []any{alSym("__xa_b_strbufp"), vsym}
	} else if alEqual(pt, "pid") {
		return []any{alSym("__xa_b_pidp"), vsym}
	} else if alEqual(pt, "future") {
		return []any{alSym("__xa_b_futurep"), vsym}
	} else if alEqual(pt, "i64-vec") {
		return []any{alSym("__xa_b_i64-vecp"), vsym}
	} else if alEqual(pt, "f64-vec") {
		return []any{alSym("__xa_b_f64-vecp"), vsym}
	} else if alEqual(pt, "f32-vec") {
		return []any{alSym("__xa_b_f32-vecp"), vsym}
	} else if alEqual(pt, "i32-vec") {
		return []any{alSym("__xa_b_i32-vecp"), vsym}
	} else if alEqual(pt, "u8-vec") {
		return []any{alSym("__xa_b_u8-vecp"), vsym}
	} else if alEqual(pt, "pvec") {
		return []any{
			alSym("and"),
			[]any{alSym("__xa_plain_vec_p"), vsym},
			[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vsym}, 5},
			[]any{alSym("__xa_b_symbolp"), []any{alSym("__xa_b_vec-ref"), vsym, 0}},
			[]any{
				alSym("__xa_b_equal"),
				[]any{alSym("__xa_b_str"), []any{alSym("__xa_b_vec-ref"), vsym, 0}},
				"__pvec",
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("__xa_pv_c"), []any{alSym("__xa_b_vec-ref"), vsym, 1}},
					[]any{alSym("__xa_pv_s"), []any{alSym("__xa_b_vec-ref"), vsym, 2}},
					[]any{alSym("__xa_pv_r"), []any{alSym("__xa_b_vec-ref"), vsym, 3}},
					[]any{alSym("__xa_pv_t"), []any{alSym("__xa_b_vec-ref"), vsym, 4}},
				},
				[]any{
					alSym("and"),
					[]any{alSym("__xa_b_numberp"), alSym("__xa_pv_c")},
					[]any{alSym("__xa_b_not"), []any{alSym("__xa_b_f64p"), alSym("__xa_pv_c")}},
					[]any{alSym("__xa_b_>="), alSym("__xa_pv_c"), 0},
					[]any{alSym("__xa_b_<="), alSym("__xa_pv_c"), 1152921504606846975},
					[]any{alSym("__xa_b_numberp"), alSym("__xa_pv_s")},
					[]any{alSym("__xa_b_not"), []any{alSym("__xa_b_f64p"), alSym("__xa_pv_s")}},
					[]any{alSym("__xa_b_>="), alSym("__xa_pv_s"), 5},
					[]any{alSym("__xa_b_<="), alSym("__xa_pv_s"), 60},
					[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_fxmod"), alSym("__xa_pv_s"), 5}, 0},
					[]any{alSym("__xa_plain_vec_p"), alSym("__xa_pv_t")},
					[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), alSym("__xa_pv_t")}, 32},
					[]any{
						alSym("or"),
						[]any{alSym("__xa_b_null"), alSym("__xa_pv_r")},
						[]any{
							alSym("and"),
							[]any{alSym("__xa_plain_vec_p"), alSym("__xa_pv_r")},
							[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), alSym("__xa_pv_r")}, 32},
						},
					},
				},
			},
		}
	} else if alTruthy(xaTypIsVecnP(pt)) {
		k := xaTypVecnKind(pt)
		n := xaTypVecnLen(pt)
		if alEqual(k, "vec") {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_plain_vec_p"), vsym},
				[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vsym}, n},
			}
		} else if alEqual(k, "f64-vec") {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_b_f64-vecp"), vsym},
				[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_f64-vec-len"), vsym}, n},
			}
		} else if alEqual(k, "i64-vec") {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_b_i64-vecp"), vsym},
				[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_i64-vec-len"), vsym}, n},
			}
		} else if alEqual(k, "f32-vec") {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_b_f32-vecp"), vsym},
				[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_f32-vec-len"), vsym}, n},
			}
		} else if alEqual(k, "i32-vec") {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_b_i32-vecp"), vsym},
				[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_i32-vec-len"), vsym}, n},
			}
		} else {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_b_u8-vecp"), vsym},
				[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_u8-vec-len"), vsym}, n},
			}
		}
	} else if alTruthy(xaTypIsTupP(pt)) {
		n := xaParseUintStr(alSub(pt, 4, alLen(pt)), 0, 0)
		return []any{
			alSym("and"),
			[]any{alSym("__xa_plain_vec_p"), vsym},
			[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vsym}, n},
		}
	} else if (stringp(pt) && alTruthy(xaTypIsStructP(pt)) && (!(st0 == nil))) {
		srec := xaSbGetVal(pt, st0)
		if (srec == nil) {
			return nil
		} else if (numberp(alHead(srec)) && (alHead(srec) >= 0)) {
			sn := alSub(pt, 7, alLen(pt))
			tsym := alSym(alCat("__struct_", sn))
			tm := xaSbGetVal(alCat(" ?typmeta:", sn), st0)
			ntp := func() any { if (tm == nil) { return 0 }; return nth(0, tm) }()
			isf64 := alAnd(alEqual(ntp, 0), func() any { return xaTypAllF64FieldsP(alTail(srec)) })
			isi64 := func() any { if alTruthy(isf64) { return nil }; return alAnd(alEqual(ntp, 0), func() any { return xaTypAllI64FieldsP(alTail(srec)) }) }()
			if alTruthy(isf64) {
				return []any{alSym("__xa_raw_f64_struct_p"), vsym, alHead(srec), []any{alSym("quote"), tsym}}
			} else if alTruthy(isi64) {
				return []any{alSym("__xa_raw_i64_struct_p"), vsym, alHead(srec), []any{alSym("quote"), tsym}}
			} else {
				return []any{
					alSym("and"),
					[]any{alSym("__xa_plain_vec_p"), vsym},
					[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vsym}, (alHead(srec) + 1)},
					[]any{alSym("__xa_b_eq"), []any{alSym("__xa_b_vec-ref"), vsym, 0}, []any{alSym("quote"), tsym}},
				}
			}
		} else if (numberp(alHead(srec)) && alEqual(alHead(srec), -1) && pairp(alTail(srec))) {
			drec := alTail(srec)
			base := alHead(drec)
			nvars := xaListLen(nth(1, drec))
			return []any{
				alSym("and"),
				[]any{alSym("__xa_plain_vec_p"), vsym},
				[]any{alSym("__xa_b_>="), []any{alSym("__xa_b_vec-len"), vsym}, 1},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("__xa_adt_t"), []any{alSym("__xa_b_vec-ref"), vsym, 0}}},
					[]any{
						alSym("and"),
						[]any{alSym("__xa_b_numberp"), alSym("__xa_adt_t")},
						[]any{alSym("__xa_b_not"), []any{alSym("__xa_b_f64p"), alSym("__xa_adt_t")}},
						[]any{alSym("__xa_b_>="), alSym("__xa_adt_t"), base},
						[]any{alSym("__xa_b_<"), alSym("__xa_adt_t"), (base + nvars)},
					},
				},
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Builds a shadow-proof `__xa_b_*` boolean predicate AST validating runtime value `vsym` against normalized type `pt`
// (including nullable `"opt:..."` / `(opt . union)` wrappers and closed unions without direct self-recursion).
func xaInlineTypeGuardCore(vsym any, pt any, st0 any) any {
	if (stringp(pt) && alTruthy(xaTypIsOptP(pt))) {
		ig := xaInlineTypeGuardBase(vsym, xaTypOptInner(pt), st0)
		if (ig == nil) {
			return nil
		} else {
			return []any{alSym("or"), []any{alSym("__xa_b_null"), vsym}, ig}
		}
	} else if (pairp(pt) && alEq(alHead(pt), alSym("opt"))) {
		ig := xaInlineTypeGuardBase(vsym, alTail(pt), st0)
		if (ig == nil) {
			return nil
		} else {
			return []any{alSym("or"), []any{alSym("__xa_b_null"), vsym}, ig}
		}
	} else {
		return xaInlineTypeGuardBase(vsym, pt, st0)
	}
}

// Builds the `(or <m1-guard> <m2-guard> ...)` runtime check of a closed union, or `nil` when any member
// is unguardable (an unguardable member makes the whole union unconstrained).
func xaInlineOrGuard(ms any, vsym any, st0 any, acc any) any {
	if (ms == nil) {
		if (acc == nil) {
			return nil
		} else {
			return alCons(alSym("or"), reverse(acc))
		}
	} else {
		g := xaInlineTypeGuardCore(vsym, alHead(ms), st0)
		if (g == nil) {
			return nil
		} else {
			return xaInlineOrGuard(alTail(ms), vsym, st0, alCons(g, acc))
		}
	}
}

// Normalizes a raw surface type inside a `lambda` parameter or return annotation for runtime guard emission
// (passing `isstypes = t` for `st0` and treating function type parameters in `tpset` as erased `0`).
func xaInlineNormLamType(rawt any, st0 any, tpset any) any {
	return xaNormTypeIn(rawt, st0, true, tpset, true)
}

// Builds a guard statement `(if <pred> nil (__xa_b_error msg))` for `vsym` against `rawt`, or `nil` if unconstrained.
func xaInlineTypeGuardStmt(vsym any, rawt any, msg any, st0 any, tpset any) any {
	pt := xaInlineNormLamType(rawt, st0, tpset)
	pred := xaInlineTypeGuardCore(vsym, pt, st0)
	if (pred == nil) {
		return nil
	} else {
		return []any{alSym("if"), pred, nil, []any{alSym("__xa_b_error"), msg}}
	}
}

// Collects inline runtime parameter guard statements for all typed parameters `(x T)` of a `lambda`.
func xaWrapLamParamGuards(rawps any, st0 any, tpset any, acc any) any {
	if (rawps == nil) {
		return reverse(acc)
	} else {
		p := alHead(rawps)
		if (pairp(p) && pairp(alTail(p))) {
			psym := alHead(p)
			rawt := nth(1, p)
			g := xaInlineTypeGuardStmt(
				psym,
				rawt,
				alCat("Type error: lambda parameter ", alCat(alStr(psym), " failed runtime type check")),
				st0,
				tpset,
			)
			return xaWrapLamParamGuards(
				alTail(rawps),
				st0,
				tpset,
				func() any { if (g == nil) { return acc }; return alCons(g, acc) }(),
			)
		} else {
			return xaWrapLamParamGuards(alTail(rawps), st0, tpset, acc)
		}
	}
}

// Collects temporary symbols and inline runtime return guard statements for `(values T1 ... TN)` lambda return types.
func xaWrapLamMvRetLoop(ts any, idx any, st0 any, tpset any, syms any, guards any) any {
	if (ts == nil) {
		return alCons(reverse(syms), reverse(guards))
	} else {
		vs := alSym(alCat("__xa_lr", alStr(idx)))
		g := xaInlineTypeGuardStmt(
			vs,
			alHead(ts),
			alCat("Type error: lambda return slot ", alCat(alStr(idx), " failed runtime type check")),
			st0,
			tpset,
		)
		return xaWrapLamMvRetLoop(
			alTail(ts),
			(idx + 1),
			st0,
			tpset,
			alCons(vs, syms),
			func() any { if (g == nil) { return guards }; return alCons(g, guards) }(),
		)
	}
}

// Maps a normalized single-value lambda return type `pt` to its O(1)-stack `rt_tail_guard` AIR kind
// (`"any"` for unconstrained/bool/type-param, scalar/built-in kind string, or `nil` for composite guards).
func xaLamRtTailGuardKind(pt any) any {
	if ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool")) {
		return "any"
	} else if alEqual(pt, 1) {
		return "fix"
	} else if alEqual(pt, "str") {
		return "string"
	} else if alEqual(pt, "sym") {
		return "symbol"
	} else if alEqual(pt, "fn") {
		return "closure"
	} else if (stringp(pt) &&
		alTruthy(xaStrIn(
			pt,
			"f64",
			"pair",
			"list",
			"vec",
			"map",
			"slice",
			"pid",
			"future",
			"i64-vec",
			"f64-vec",
			"f32-vec",
			"i32-vec",
			"u8-vec",
		))) {
		return pt
	} else {
		return nil
	}
}

// Wraps a single-value (or 1-slot `(values T)`) lambda return, selecting O(1)-stack AIR `rt_tail_guard`
// via `(cons gk body)` for `any`/bool/type-param/scalar/built-in types and an inline guard for composite types.
func xaWrapLamSingleRetGuard(body any, rawt any, st0 any, tpset any) any {
	pt := xaInlineNormLamType(rawt, st0, tpset)
	tgk := xaLamRtTailGuardKind(pt)
	if (!(tgk == nil)) {
		return alCons(tgk, body)
	} else {
		pred := xaInlineTypeGuardCore(alSym("__xa_lr"), pt, st0)
		if (pred == nil) {
			return alCons("any", body)
		} else {
			return alCons(nil, []any{
				[]any{
					alSym("let"),
					[]any{[]any{alSym("__xa_lr"), xaMacMkProgn(body)}},
					[]any{alSym("if"), pred, alSym("__xa_lr"), []any{alSym("__xa_b_error"), "Runtime type error\n"}},
				},
			})
		}
	}
}

// Wraps a stripped `lambda` body with return-guard metadata (`(cons tail-gk body)`): single-value and
// 1-slot `(values T)` scalar/any/bool returns use O(1)-stack `rt_tail_guard`; composite single returns and
// guarded 2+-slot `(values ...)` use inline guards; unguarded 2+-slot `(values ...)` stays unwrapped for TCO.
func xaWrapLamRetGuard(body any, hasret any, rawret any, st0 any, tpset any) any {
	if ((hasret == nil) || (body == nil)) {
		return alCons(nil, body)
	} else if (pairp(rawret) &&
		symbolp(alHead(rawret)) &&
		alEqual(stringDowncase(alStr(alHead(rawret))), "values") &&
		pairp(alTail(rawret))) {
		slots := alTail(rawret)
		if (alTail(slots) == nil) {
			return xaWrapLamSingleRetGuard(body, alHead(slots), st0, tpset)
		} else {
			mvr := xaWrapLamMvRetLoop(slots, 0, st0, tpset, nil, nil)
			syms := alHead(mvr)
			guards := alTail(mvr)
			if (guards == nil) {
				return alCons(nil, body)
			} else {
				return alCons(nil, []any{alCons(alSym("mv-let"), alCons(syms, alCons(xaMacMkProgn(body), xaAppendFast(guards, []any{alCons(alSym("values"), syms)}))))})
			}
		}
	} else {
		return xaWrapLamSingleRetGuard(body, rawret, st0, tpset)
	}
}

// Explicit-stack list walker helper for `xa-strip-la-eval` removing post-typecheck let/bind/lambda annotations.
func xaStripLaList(xs any, kstk any, st0 any, tpset any) any {
	if (xs == nil) {
		return xaStripLaCont(nil, kstk, st0, tpset)
	} else {
		return xaStripLaEval(alHead(xs), alCons([]any{0, nil, alTail(xs)}, kstk), st0, tpset)
	}
}

// Explicit-stack `case` clause walker helper for `xa-strip-la-eval`.
func xaStripLaClauses(cls any, kstk any, st0 any, tpset any) any {
	if (cls == nil) {
		return xaStripLaCont(nil, kstk, st0, tpset)
	} else {
		cl0 := alHead(cls)
		return xaStripLaList(alTail(cl0), alCons([]any{4, nil, alTail(cls), alHead(cl0)}, kstk), st0, tpset)
	}
}

// Strips 3-arg `(__xa_uniq ...)` wrappers, typed `mv-let` binders, and typed `lambda` headers after type checking,
// injecting shadow-proof `__xa_b_*` runtime parameter/return guards on typed lambdas.
func xaStripLaEval(expr any, kstk any, st0 any, tpset any) any {
	if (pairp(expr) == nil) {
		return xaStripLaCont(expr, kstk, st0, tpset)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaStripLaList(expr, kstk, st0, tpset)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaStripLaCont(expr, kstk, st0, tpset)
			} else if alEqual(hn, "__xa_uniq") {
				if (pairp(alTail(args)) == nil) {
					return xaStripLaCont(expr, kstk, st0, tpset)
				} else if (alHead(args) == nil) {
					return xaStripLaEval(nth(1, args), kstk, st0, tpset)
				} else {
					return xaStripLaEval(nth(1, args), alCons([]any{5, hd, alHead(args)}, kstk), st0, tpset)
				}
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				bnds := alHead(args)
				body := alTail(args)
				if (bnds == nil) {
					return xaStripLaList(body, alCons([]any{1, []any{hd, nil}}, kstk), st0, tpset)
				} else {
					b0 := alHead(bnds)
					return xaStripLaEval(
						nth(1, b0),
						alCons([]any{2, hd, nil, alTail(bnds), body, alHead(b0)}, kstk),
						st0,
						tpset,
					)
				}
			} else if alEqual(hn, "cond") {
				if (args == nil) {
					return xaStripLaCont(expr, kstk, st0, tpset)
				} else {
					return xaStripLaList(
						alHead(args),
						alCons([]any{3, nil, alTail(args)}, alCons([]any{1, []any{hd}}, kstk)),
						st0,
						tpset,
					)
				}
			} else if alEqual(hn, "case") {
				if (pairp(args) == nil) {
					return xaStripLaCont(expr, kstk, st0, tpset)
				} else {
					return xaStripLaEval(alHead(args), alCons([]any{6, hd, alTail(args)}, kstk), st0, tpset)
				}
			} else if alEqual(hn, "mv-let") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaStripLaCont(expr, kstk, st0, tpset)
				} else {
					vnames := xaPureParamNames(alHead(args), nil)
					return xaStripLaEval(
						nth(1, args),
						alCons([]any{7, hd, vnames, alTail(alTail(args))}, kstk),
						st0,
						tpset,
					)
				}
			} else if alEqual(hn, "lambda") {
				if (pairp(args) == nil) {
					return xaStripLaCont(expr, kstk, st0, tpset)
				} else {
					lh := xaParseLambdaHdr(args)
					rawps := nth(0, lh)
					pnames := nth(1, lh)
					hasret := nth(2, lh)
					rawret := nth(3, lh)
					lbody := nth(4, lh)
					return xaStripLaList(lbody, alCons([]any{8, hd, rawps, pnames, hasret, rawret}, kstk), st0, tpset)
				}
			} else if alEqual(hn, "__xa_setq") {
				if (pairp(alTail(args)) == nil) {
					return xaStripLaCont(expr, kstk, st0, tpset)
				} else {
					return xaStripLaEval(nth(1, args), alCons([]any{5, hd, alHead(args)}, kstk), st0, tpset)
				}
			} else {
				return xaStripLaList(args, alCons([]any{1, []any{hd}}, kstk), st0, tpset)
			}
		}
	}
}

// Continuation step rebuilding rewritten AST forms (including guarded stripped lambdas) for `xa-strip-la-eval`.
func xaStripLaCont(val any, kstk any, st0 any, tpset any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaStripLaCont(reverse(ndone), rem, st0, tpset)
			} else {
				return xaStripLaEval(alHead(todo), alCons([]any{0, ndone, alTail(todo)}, rem), st0, tpset)
			}
		} else if alEqual(kind, 1) {
			return xaStripLaCont(xaAppendFast(nth(1, fr), val), rem, st0, tpset)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			ndone := alCons([]any{nth(5, fr), val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			if (btodo == nil) {
				return xaStripLaList(body, alCons([]any{1, []any{hd, reverse(ndone)}}, rem), st0, tpset)
			} else {
				bn := alHead(btodo)
				return xaStripLaEval(
					nth(1, bn),
					alCons([]any{2, hd, ndone, alTail(btodo), body, alHead(bn)}, rem),
					st0,
					tpset,
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaStripLaCont(reverse(ndone), rem, st0, tpset)
			} else {
				return xaStripLaList(alHead(todo), alCons([]any{3, ndone, alTail(todo)}, rem), st0, tpset)
			}
		} else if alEqual(kind, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaStripLaCont(reverse(ndone), rem, st0, tpset)
			} else {
				nxt := alHead(todo)
				return xaStripLaList(alTail(nxt), alCons([]any{4, ndone, alTail(todo), alHead(nxt)}, rem), st0, tpset)
			}
		} else if alEqual(kind, 5) {
			return xaStripLaCont([]any{nth(1, fr), nth(2, fr), val}, rem, st0, tpset)
		} else if alEqual(kind, 6) {
			return xaStripLaClauses(nth(2, fr), alCons([]any{1, []any{nth(1, fr), val}}, rem), st0, tpset)
		} else if alEqual(kind, 7) {
			return xaStripLaList(nth(3, fr), alCons([]any{1, []any{nth(1, fr), nth(2, fr), val}}, rem), st0, tpset)
		} else {
			hd := nth(1, fr)
			rawps := nth(2, fr)
			pnames := nth(3, fr)
			hasret := nth(4, fr)
			rawret := nth(5, fr)
			rg := xaWrapLamRetGuard(val, hasret, rawret, st0, tpset)
			retgk := alHead(rg)
			b1 := alTail(rg)
			pgs := xaWrapLamParamGuards(rawps, st0, tpset, nil)
			b2 := func() any { if (pgs == nil) { return b1 }; return xaAppendFast(pgs, b1) }()
			b3 := func() any { if (retgk == nil) { return b2 }; return alCons([]any{alSym("__xa_lam_ret"), retgk}, b2) }()
			return xaStripLaCont(alCons(hd, alCons(pnames, b3)), rem, st0, tpset)
		}
	}
}

// Read-only mirror of an AST rewriter's traversal: walks the current item list `xs` of `kind` (0: expressions,
// 1: checked `let` bindings, 2: `cond` clauses, 3: `case` clauses, 4: a `case` scrutinee then its clauses) and the
// suspended `(kind . items)` frames in `stk`, dispatching heads as `xa-strip-la-eval` (mode 0) or
// `xa-ta-rw-expr-eval` (mode 1) does: returns t when the rewrite could rebuild a node differently (a form it rewrites,
// a shape it normalizes, or a malformed list it rejects).
func xaRwNeedLoop(kind any, xs any, stk any, mode any) any {
	if (xs == nil) {
		if (stk == nil) {
			return nil
		} else {
			fr := alHead(stk)
			return xaRwNeedLoop(alHead(fr), alTail(fr), alTail(stk), mode)
		}
	} else if (pairp(xs) == nil) {
		return true
	} else {
		x := alHead(xs)
		rest := alTail(xs)
		if alEqual(kind, 1) {
			return xaRwNeedStep(alHead(alTail(x)), 1, rest, stk, mode)
		} else if alEqual(kind, 2) {
			if (x == nil) {
				return xaRwNeedLoop(2, rest, stk, mode)
			} else if pairp(x) {
				return xaRwNeedLoop(0, x, xaRwNeedPush(2, rest, stk), mode)
			} else {
				return true
			}
		} else if alEqual(kind, 3) {
			if pairp(x) {
				return xaRwNeedLoop(0, alTail(x), xaRwNeedPush(3, rest, stk), mode)
			} else {
				return true
			}
		} else if alEqual(kind, 4) {
			return xaRwNeedStep(x, 3, rest, stk, mode)
		} else {
			return xaRwNeedStep(x, 0, rest, stk, mode)
		}
	}
}

// Suspends the remaining items `rest` of `kind` on `stk` (an exhausted list needs no frame).
func xaRwNeedPush(kind any, rest any, stk any) any {
	if (rest == nil) {
		return stk
	} else {
		return alCons(alCons(kind, rest), stk)
	}
}

// Examines one expression `x` for `xa-rw-need-loop`, then resumes with the remaining items `rest` of `kind`.
func xaRwNeedStep(x any, kind any, rest any, stk any, mode any) any {
	if (pairp(x) == nil) {
		return xaRwNeedLoop(kind, rest, stk, mode)
	} else if alEqual(mode, 0) {
		return xaStripLaNeedExpr(x, kind, rest, stk)
	} else {
		return xaTaRwNeedExpr(x, kind, rest, stk)
	}
}

// Compound-expression step of `xa-rw-need-loop` mode 0, dispatching on the head exactly as `xa-strip-la-eval` does
// (symbols are interned case-folded, so `case` keys match its name comparisons).
func xaStripLaNeedExpr(x any, kind any, rest any, stk any) any {
	hd := alHead(x)
	args := alTail(x)
	if (symbolp(hd) == nil) {
		return xaRwNeedLoop(0, x, xaRwNeedPush(kind, rest, stk), 0)
	} else {
		__xar_case_k := hd
		switch __xar_case_k {
		case alSym("quote"):
			return xaRwNeedLoop(kind, rest, stk, 0)
		case alSym("let"), alSym("let*"):
			if (pairp(args) && alTruthy(xaModBndsPairListP(alHead(args)))) {
				return xaRwNeedLoop(1, alHead(args), xaRwNeedPush(0, alTail(args), xaRwNeedPush(kind, rest, stk)), 0)
			} else {
				return true
			}
		case alSym("cond"):
			if (args == nil) {
				return xaRwNeedLoop(kind, rest, stk, 0)
			} else {
				return xaRwNeedLoop(2, args, xaRwNeedPush(kind, rest, stk), 0)
			}
		case alSym("case"):
			if pairp(args) {
				return xaRwNeedLoop(4, args, xaRwNeedPush(kind, rest, stk), 0)
			} else {
				return xaRwNeedLoop(kind, rest, stk, 0)
			}
		case alSym("mv-let"):
			if (pairp(args) && pairp(alTail(args))) {
				return true
			} else {
				return xaRwNeedLoop(kind, rest, stk, 0)
			}
		case alSym("lambda"):
			if pairp(args) {
				return true
			} else {
				return xaRwNeedLoop(kind, rest, stk, 0)
			}
		default:
			hn := alStr(hd)
			if alEqual(hn, "__xa_vec_lit") {
				return xaRwNeedLoop(kind, rest, stk, 0)
			} else if (alEqual(hn, "__xa_uniq") || alEqual(hn, "__xa_setq")) {
				if pairp(alTail(args)) {
					return true
				} else {
					return xaRwNeedLoop(kind, rest, stk, 0)
				}
			} else {
				return xaRwNeedLoop(0, args, xaRwNeedPush(kind, rest, stk), 0)
			}
		}
	}
}

// Applies `xa-strip-la-list` across all module `defun` bodies so downstream `-O2` and codegen see clean guarded ASTs;
// a 4-slot record whose body stripping would rebuild unchanged (`xa-rw-need-loop` mode 0) is kept as is.
func xaStripLaDefuns(names any, funs any, st0 any) any {
	if (names == nil) {
		return funs
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if ((frec == nil) ||
			(nth(3, frec) == nil) ||
			((alTail(alTail(alTail(alTail(frec)))) == nil) &&
				(xaRwNeedLoop(0, nth(3, frec), nil, 0) == nil))) {
			return xaStripLaDefuns(alTail(names), funs, st0)
		} else {
			fntps := func() any { if (st0 == nil) { return nil }; return xaSbGetVal(alCat(" ?gfntp:", fn), st0) }()
			tpset := func() any { if (fntps == nil) { return nil }; return xaStrListToAvl(fntps, nil) }()
			nbody := xaStripLaList(nth(3, frec), nil, st0, tpset)
			nrec := []any{nth(0, frec), nth(1, frec), nth(2, frec), nbody}
			return xaStripLaDefuns(alTail(names), xaSbPut(fn, nrec, funs), st0)
		}
	}
}

// Strips typed-let/bind/lambda annotation wrappers from `mod` when `" ?has_let_ann"` is set, emitting lambda runtime guards.
func xaStripLetAnnMod(mod any) any {
	tt := xaCmodTyptbl(mod)
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if ((st == nil) || (xaSbGetVal(" ?has_let_ann", st) == nil)) {
		return mod
	} else {
		names := func() any { if alTruthy(xaSbHasP(" ?let_ann_fns", st)) { return xaSbGetVal(" ?let_ann_fns", st) }; return xaCmodXcmfunord(mod) }()
		nfuns := xaStripLaDefuns(names, xaCmodXcmfuns(mod), st)
		ntops := func() any {
			ts := xaCmodXcmtops(mod)
			if ((ts == nil) || (xaRwNeedLoop(0, ts, nil, 0) == nil)) {
				return ts
			} else {
				return xaStripLaList(ts, nil, st, nil)
			}
		}()
		v := alTail(alTail(alTail(mod)))
		mod1 := xaCmodWithV(mod, alPut(alPut(v, 0, nfuns), 4, ntops))
		nst := xaSbPut(
			" ?has_let_ann",
			nil,
			func() any { if alTruthy(xaSbHasP(" ?let_ann_fns", st)) { return alDel(st, " ?let_ann_fns") }; return st }(),
		)
		return xaCmodSetTyptbl(mod1, []any{alHead(tt), nst})
	}
}

// Explicit-stack validator enforcing `--strict-types` on one raw type expression: rejects explicit `any` and
// bare unparameterized containers (`vec`, `list`, `map`, `pair`, `pvec`, `fn`, `future`, `tuple`, generic user types).
func xaStrictCheckRawTypeLoop(stk any, st0 any, ctx any, what any) any {
	if (stk == nil) {
		return true
	} else {
		t0 := alHead(stk)
		rem := alTail(stk)
		if (t0 == nil) {
			return xaStrictCheckRawTypeLoop(rem, st0, ctx, what)
		} else if (!(xaEffTokenName(t0) == nil)) {
			return xaStrictCheckRawTypeLoop(rem, st0, ctx, what)
		} else if symbolp(t0) {
			raws := stringDowncase(alStr(t0))
			low := func() any { if alTruthy(xaTypeIsUniqueP(t0)) { return xaTypeUniqueBase(t0) }; return raws }()
			if (alEqual(low, "any") || alEqual(low, "t")) {
				panic(alCat("Strict type error in ", alCat(ctx, alCat(": explicit '", alCat(low, alCat("' is forbidden in ", what))))))
			} else if alEqual(low, "pid") {
				panic(alCat("Strict type error in ", alCat(ctx, alCat(": bare pid requires a message type argument (pid M) in ", what))))
			} else if alTruthy(xaStrIn(
				low,
				"vec",
				"vector",
				"list",
				"map",
				"pair",
				"pvec",
				"fn",
				"function",
				"future",
				"tuple",
			)) {
				panic(alCat("Strict type error in ", alCat(ctx, alCat(": unparameterized container '", alCat(low, alCat("' is forbidden in ", what))))))
			} else if alTruthy(func() any {
				tm := func() any { if (st0 == nil) { return nil }; return xaSbGetVal(alCat(" ?typmeta:", low), st0) }()
				return ((!(tm == nil)) && (nth(0, tm) > 0))
			}()) {
				panic(alCat("Strict type error in ", alCat(ctx, alCat(": unparameterized generic type '", alCat(low, alCat("' is forbidden in ", what))))))
			} else {
				return xaStrictCheckRawTypeLoop(rem, st0, ctx, what)
			}
		} else if (pairp(t0) && symbolp(alHead(t0))) {
			hs := stringDowncase(alStr(alHead(t0)))
			if alEqual(hs, "fn") {
				args := alTail(t0)
				fps := func() any { if pairp(args) { return alHead(args) }; return nil }()
				fret := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
				s1 := func() any { if alTruthy(xaProperListP(fps)) { return xaRevPrepend(fps, rem) }; return rem }()
				return xaStrictCheckRawTypeLoop(alCons(fret, s1), st0, ctx, what)
			} else {
				return xaStrictCheckRawTypeLoop(
					func() any { if alTruthy(xaProperListP(alTail(t0))) { return xaRevPrepend(alTail(t0), rem) }; return alCons(alTail(t0), rem) }(),
					st0,
					ctx,
					what,
				)
			}
		} else if pairp(t0) {
			return xaStrictCheckRawTypeLoop(alCons(alHead(t0), alCons(alTail(t0), rem)), st0, ctx, what)
		} else {
			return xaStrictCheckRawTypeLoop(rem, st0, ctx, what)
		}
	}
}

// Pushes post-expansion `let`/`let*` initializer expressions onto the `--strict-types` body walk stack without
// rejecting compiler-synthesized `__xa_*` bindings.
func xaStrictPushLetBnds(bnds any, rem any) any {
	if (pairp(bnds) == nil) {
		return rem
	} else {
		b := alHead(bnds)
		return xaStrictPushLetBnds(
			alTail(bnds),
			func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(nth(1, b), rem) }; return rem }(),
		)
	}
}

// Pushes `case` clause bodies (skipping key datums like `quote`) onto the `--strict-types` body walk stack.
func xaStrictPushCaseCls(cls any, rem any) any {
	if (pairp(cls) == nil) {
		return rem
	} else {
		cl := alHead(cls)
		return xaStrictPushCaseCls(
			alTail(cls),
			func() any { if pairp(cl) { return xaRevPrepend(alTail(cl), rem) }; return rem }(),
		)
	}
}

// Pushes all `cond` clause test and body expressions onto the `--strict-types` body walk stack.
func xaStrictPushCondCls(cls any, rem any) any {
	if (pairp(cls) == nil) {
		return rem
	} else {
		cl := alHead(cls)
		return xaStrictPushCondCls(
			alTail(cls),
			func() any { if pairp(cl) { return xaRevPrepend(cl, rem) }; return rem }(),
		)
	}
}

// Validates all inline surface type annotations inside `exprs` (`let`, `lambda`, `mv-let`/`bind`) under `--strict-types`.
func xaStrictCheckBodyLoop(stk any, st0 any, fn any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaStrictCheckBodyLoop(rem, st0, fn)
		} else {
			hd := alHead(e)
			args := alTail(e)
			if (symbolp(hd) == nil) {
				return xaStrictCheckBodyLoop(xaRevPrepend(e, rem), st0, fn)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaStrictCheckBodyLoop(rem, st0, fn)
				} else if (alEqual(hn, "__xa_uniq") &&
					pairp(alTail(args)) &&
					pairp(alTail(alTail(args))) &&
					pairp(nth(2, args)) &&
					alEqual(alHead(nth(2, args)), alSym("quote")) &&
					pairp(alTail(nth(2, args)))) {
					_ok := xaStrictCheckRawTypeLoop([]any{nth(1, nth(2, args))}, st0, fn, "let binding")
					return xaStrictCheckBodyLoop(alCons(nth(1, args), rem), st0, fn)
				} else if (alEqual(hn, "lambda") && pairp(args)) {
					lh := xaParseLambdaHdr(args)
					_pk := xaStrictCheckTypedBinders(nth(0, lh), st0, fn, "lambda parameter")
					_rk := func() any { if alTruthy(nth(2, lh)) { return xaStrictCheckRawTypeLoop([]any{nth(3, lh)}, st0, fn, "lambda return type") }; return true }()
					return xaStrictCheckBodyLoop(xaRevPrepend(nth(4, lh), rem), st0, fn)
				} else if (alEqual(hn, "mv-let") && pairp(args) && pairp(alTail(args))) {
					_bk := xaStrictCheckTypedBinders(alHead(args), st0, fn, "bind variable")
					return xaStrictCheckBodyLoop(alCons(nth(1, args), xaRevPrepend(alTail(alTail(args)), rem)), st0, fn)
				} else if ((alEqual(hn, "let") || alEqual(hn, "let*")) && pairp(args)) {
					return xaStrictCheckBodyLoop(
						xaRevPrepend(alTail(args), xaStrictPushLetBnds(alHead(args), rem)),
						st0,
						fn,
					)
				} else if (alEqual(hn, "case") && pairp(args)) {
					return xaStrictCheckBodyLoop(alCons(alHead(args), xaStrictPushCaseCls(alTail(args), rem)), st0, fn)
				} else if alEqual(hn, "cond") {
					return xaStrictCheckBodyLoop(xaStrictPushCondCls(args, rem), st0, fn)
				} else {
					return xaStrictCheckBodyLoop(xaRevPrepend(args, rem), st0, fn)
				}
			}
		}
	}
}

// Checks every explicitly typed binder `(x T)` in a `lambda` or `mv-let` binder list under `--strict-types`.
func xaStrictCheckTypedBinders(bs any, st0 any, fn any, what any) any {
	if (pairp(bs) == nil) {
		return true
	} else {
		b := alHead(bs)
		if (pairp(b) && pairp(alTail(b))) {
			_ok := xaStrictCheckRawTypeLoop([]any{nth(1, b)}, st0, fn, alCat(what, alCat(" ", alStr(alHead(b)))))
			return xaStrictCheckTypedBinders(alTail(bs), st0, fn, what)
		} else {
			return xaStrictCheckTypedBinders(alTail(bs), st0, fn, what)
		}
	}
}

// Checks all parameter annotations of user function `fn` under `--strict-types`.
func xaStrictCheckFnParams(fn any, params any, rawps any, st0 any) any {
	if (params == nil) {
		return true
	} else {
		p := alHead(params)
		rt := func() any { if pairp(rawps) { return alHead(rawps) }; return nil }()
		if alTruthy(xaRestMarkerP(p)) {
			return xaStrictCheckFnParams(
				fn,
				alTail(params),
				func() any { if pairp(rawps) { return alTail(rawps) }; return nil }(),
				st0,
			)
		} else if (rt == nil) {
			panic(alCat("Strict type error in ", alCat(fn, alCat(": missing type annotation for parameter ", alStr(p)))))
		} else {
			_ok := xaStrictCheckRawTypeLoop([]any{rt}, st0, fn, alCat("parameter ", alStr(p)))
			return xaStrictCheckFnParams(
				fn,
				alTail(params),
				func() any { if pairp(rawps) { return alTail(rawps) }; return nil }(),
				st0,
			)
		}
	}
}

// Checks all field type annotations of a user `struct` or `data` variant list under `--strict-types`.
func xaStrictCheckFields(fts any, st0 any, ctx any) any {
	if (fts == nil) {
		return true
	} else if ((alHead(fts) == nil) || alEqual(alHead(fts), 0)) {
		panic(alCat("Strict type error in ", alCat(ctx, ": missing field type annotation")))
	} else {
		_ok := xaStrictCheckRawTypeLoop([]any{alHead(fts)}, st0, ctx, "field")
		return xaStrictCheckFields(alTail(fts), st0, ctx)
	}
}

// Checks every variant of a user `data` declaration under `--strict-types`.
func xaStrictCheckDataVars(vars any, st0 any, ctx any) any {
	if (vars == nil) {
		return true
	} else {
		v := alHead(vars)
		_ok := func() any { if pairp(v) { return xaStrictCheckFields(alTail(v), st0, ctx) }; return true }()
		return xaStrictCheckDataVars(alTail(vars), st0, ctx)
	}
}

// Checks all user `struct` and `data` definitions recorded under `" ?user_types"` for `--strict-types`.
func xaStrictCheckUserTypes(names any, st0 any) any {
	if (names == nil) {
		return true
	} else {
		nm := alHead(names)
		tm := xaSbGetVal(alCat(" ?typmeta:", nm), st0)
		if (tm == nil) {
			return xaStrictCheckUserTypes(alTail(names), st0)
		} else {
			_ok := func() any { if alTruthy(nth(3, tm)) { return xaStrictCheckDataVars(nth(2, tm), st0, alCat("data ", nm)) }; return xaStrictCheckFields(nth(2, tm), st0, alCat("struct ", nm)) }()
			return xaStrictCheckUserTypes(alTail(names), st0)
		}
	}
}

// Checks all user `(type Name ...)` alias targets recorded under `" ?user_taliases"` for `--strict-types`.
func xaStrictCheckUserTaliases(aliases any, st0 any) any {
	if (aliases == nil) {
		return true
	} else {
		al := alHead(aliases)
		_ok := xaStrictCheckRawTypeLoop([]any{alTail(al)}, st0, alCat("type ", alHead(al)), "alias target")
		return xaStrictCheckUserTaliases(alTail(aliases), st0)
	}
}

// Checks all non-stdlib, non-generated user `def`/`def-` declarations in `mod` under `--strict-types`.
func xaStrictCheckDefuns(names any, funs any, st0 any) any {
	if (names == nil) {
		return true
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		skip := ((frec == nil) ||
			(nth(3, frec) == nil) ||
			((alLen(fn) >= 5) && alEqual(alSub(fn, 0, 5), "__xa_")) ||
			(!(xaSbGetVal(alCat(" ?std_fn:", fn), st0) == nil)) ||
			(!(xaSbGetVal(alCat(" ?genfn:", fn), st0) == nil)))
		if alTruthy(skip) {
			return xaStrictCheckDefuns(alTail(names), funs, st0)
		} else {
			params := nth(2, frec)
			body := nth(3, frec)
			ghit := xaSbGetVal(alCat(" ?gfn:", fn), st0)
			rawps := func() any { if (ghit == nil) { return nil }; return alHead(ghit) }()
			rawret := func() any { if (ghit == nil) { return nil }; return alTail(ghit) }()
			_pk := xaStrictCheckFnParams(fn, params, rawps, st0)
			_rk := func() any { if (rawret == nil) { return func() any { panic(alCat("Strict type error in ", alCat(fn, ": missing return type annotation"))) }() }; return xaStrictCheckRawTypeLoop([]any{rawret}, st0, fn, "return type") }()
			_bk := xaStrictCheckBodyLoop(body, st0, fn)
			return xaStrictCheckDefuns(alTail(names), funs, st0)
		}
	}
}

// Top-level `--strict-types` structural verifier enforcing explicit parameter/return/field types and forbidding
// `any` and bare unparameterized container types across user declarations and bodies.
func xaStrictCheckMod(mod any) any {
	tt := xaCmodTyptbl(mod)
	st0 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	_ut := xaStrictCheckUserTypes(
		func() any { if (st0 == nil) { return nil }; return xaSbGetVal(" ?user_types", st0) }(),
		st0,
	)
	_ua := xaStrictCheckUserTaliases(
		func() any { if (st0 == nil) { return nil }; return xaSbGetVal(" ?user_taliases", st0) }(),
		st0,
	)
	_ud := xaStrictCheckDefuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), st0)
	tops := xaCmodXcmtops(mod)
	if (tops == nil) {
		return true
	} else {
		return xaStrictCheckBodyLoop(tops, st0, "<top-level>")
	}
}

// Core gradual/generic type inference and checking pass with optional type-check and `$f64` ABI gates,
// enforcing `--strict-types`, syncing fixparams, stripping let/bind/lambda annotations, and honoring `--no-typecheck`.
func xaInferTypesModOpts(mod any, doChk any, doF64abi any) any {
	return alHead(xaInferTypesModCore(mod, doChk, doF64abi, nil))
}

// Runs the generic checker now, or with `defer` returns it as a deferred `(gtyp names funs tops ft2 st0 msets wlim)`
// check: the checker only validates (it returns `t` or raises), so its verdict never changes the typed module. The
// check keeps the pre-strip `funs`/`tops`, so `xa-strip-let-ann-mod` never changes what it sees. A sandbox work budget
// (`wlim`) always checks inline.
func xaTypGtypRunOrDefer(defer_ any, names any, funs any, tops any, ft2 any, st0 any, msets any, wlim any) any {
	if (alTruthy(defer_) && (wlim == nil)) {
		return alCons(true, []any{alSym("gtyp"), names, funs, tops, ft2, st0, msets, wlim})
	} else {
		return alCons(xaGtypCheckModLim(names, funs, tops, ft2, st0, msets, wlim), nil)
	}
}

// `xa-infer-types-mod-opts` returning `(module . deferred-check)`: with `defer`, the generic checker is handed back as
// a `(gtyp ...)` check (see `xa-typ-gtyp-run-or-defer`) for the caller to run, else the check slot is `nil`. A deferred
// check has not run when the annotation strip raises, so a deferring caller must fall back to the canonical order.
func xaInferTypesModCore(mod any, doChk any, doF64abi any, defer_ any) any {
	_cf := xaCheckStrictNotcConflict(mod)
	strictP := xaCmodStrictTypesP(mod)
	tt0 := xaCmodTyptbl(mod)
	hasexp := alOr(strictP, func() any { return (!alTruthy(xaTypTableEmptyP(tt0))) })
	st0pre := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
	untyped_ho := alAnd(
		(hasexp == nil),
		func() any {
			return alAnd(
				(!(st0pre == nil)),
				func() any {
					return alAnd(
						xaSbHasP(" ?has_ho_strong", st0pre),
						func() any {
							return ((xaCmodSandboxP(mod) == nil) && (xaSbHasP(" ?o2_transformed", st0pre) == nil))
						},
					)
				},
			)
		},
	)
	fixp0 := xaCmodXcmfixparams(mod)
	if ((hasexp == nil) && (untyped_ho == nil) && (xaCmodO2P(mod) == nil)) {
		if (fixp0 == nil) {
			return alCons(mod, nil)
		} else {
			names := xaCmodXcmfunord(mod)
			funs := xaCmodXcmfuns(mod)
			synced := xaTypSyncFixLoop(names, funs, nil, fixp0)
			v := alTail(alTail(alTail(mod)))
			mod1 := xaCmodWithV(mod, alPut(v, 17, alTail(synced)))
			return alCons(xaCmodSetTyptbl(mod1, []any{alHead(synced), nil}), nil)
		}
	} else {
		ft0 := func() any { if (tt0 == nil) { return nil }; return alHead(tt0) }()
		st0 := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
		names := xaCmodXcmfunord(mod)
		funs := xaCmodXcmfuns(mod)
		synced := xaTypSyncFixLoop(names, funs, ft0, fixp0)
		ft0s := alHead(synced)
		notc := (!(xaNthSafe(6, xaCmodCflags(mod)) == nil))
		_sck := func() any {
			if (alTruthy(doChk) &&
				alTruthy(strictP) &&
				(notc == nil) &&
				((st0 == nil) || (xaSbHasP(" ?o2_transformed", st0) == nil))) {
				return xaStrictCheckMod(mod)
			} else {
				return true
			}
		}()
		runGtyp := alAnd(
			doChk,
			func() any {
				return alAnd(
					(notc == nil),
					func() any {
						return alOr(
							untyped_ho,
							func() any {
								return alAnd(
									hasexp,
									func() any {
										return alAnd(
											alOr(
												strictP,
												func() any {
													return alOr(
														xaSbHasP(" ?has_gen", st0),
														func() any {
															return alOr(xaSbHasP(" ?has_ho", st0), func() any { return xaSbHasP(" ?has_ho_strong", st0) })
														},
													)
												},
											),
											func() any {
												return ((st0 == nil) || (xaSbHasP(" ?o2_transformed", st0) == nil))
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		ut0 := xaCmodUtbl(mod)
		msets := func() any {
			if alTruthy(notc) {
				return map[any]any{}
			} else if ((!(ut0 == nil)) && alTruthy(xaSbHasP(" ?saw_setq_scan", ut0))) {
				sfns := xaSbGetVal(" ?setq_fns", ut0)
				if (sfns == nil) {
					return map[any]any{}
				} else {
					return xaTypBuildMsets(sfns, funs, map[any]any{})
				}
			} else {
				return xaTypBuildMsets(names, funs, map[any]any{})
			}
		}()
		ft1 := func() any { if alTruthy(notc) { return ft0s }; return xaTypInferRound(names, funs, ft0s, st0, msets) }()
		ft2 := func() any { if (alTruthy(notc) || alEq(ft1, ft0s)) { return ft1 }; return xaTypInferRound(names, funs, ft1, st0, msets) }()
		ftc0 := func() any {
			if (alTruthy(notc) || (doChk == nil) || alEq(ft0s, ft0)) {
				return ft2
			} else {
				fc1 := xaTypInferRound(names, funs, ft0, st0, msets)
				if alEq(fc1, ft0) {
					return fc1
				} else {
					return xaTypInferRound(names, funs, fc1, st0, msets)
				}
			}
		}()
		ftc := func() any { if (alTruthy(notc) || (doChk == nil)) { return ft2 }; return xaXifMergeExtft(ftc0, st0) }()
		stg0 := func() any {
			if alTruthy(runGtyp) {
				s1 := xaSbPut(" ?xfglobs", xaCmodXcmglobs(mod), st0)
				if alTruthy(strictP) {
					return xaSbPut(" ?strict_tc", true, s1)
				} else {
					return s1
				}
			} else {
				return st0
			}
		}()
		okc := func() any {
			if (alTruthy(doChk) && alTruthy(hasexp) && (notc == nil)) {
				if alTruthy(xaTypChkDefunsPar(names, funs, ftc, st0, msets, xaCmodSandboxP(mod))) {
					tops := xaCmodXcmtops(mod)
					oktop := func() any {
						if (tops == nil) {
							return true
						} else {
							tmset := xaTypScanMsetLoop(tops, nil)
							return xaTypChkLoop(xaTypChkPushAll0(tops, nil, nil), []any{"<top>", ftc, st0, tmset, nil, funs})
						}
					}()
					if (alTruthy(oktop) && alTruthy(runGtyp)) {
						return xaTypGtypRunOrDefer(defer_, names, funs, tops, ftc, stg0, msets, xaGtypWorkLim(mod))
					} else {
						return alCons(oktop, nil)
					}
				} else {
					return alCons(nil, nil)
				}
			} else if alTruthy(runGtyp) {
				return xaTypGtypRunOrDefer(
					defer_,
					names,
					funs,
					xaCmodXcmtops(mod),
					ftc,
					stg0,
					msets,
					xaGtypWorkLim(mod),
				)
			} else {
				return alCons(true, nil)
			}
		}()
		if alTruthy(alHead(okc)) {
			v := alTail(alTail(alTail(mod)))
			mod1 := xaCmodWithV(mod, alPut(v, 17, alTail(synced)))
			mod2 := xaCmodSetTyptbl(mod1, []any{ft2, st0})
			mod3 := xaStripLetAnnMod(mod2)
			return alCons(func() any { if (alTruthy(doF64abi) && (notc == nil)) { return xaO2AttachF64abi(mod3) }; return mod3 }(), alTail(okc))
		} else {
			return alCons(mod, nil)
		}
	}
}

// Top-level gradual/generic type inference and checking pass syncing fixparams, running 2 infer rounds,
// checking, and attaching `$f64` ABI.
func xaInferTypesMod(mod any) any {
	return xaInferTypesModOpts(mod, true, true)
}

// Extern (sibling-module) function types recorded by the linker interface live
// under " ?extft" in the struct table. They only feed the static type check (so
// cross-module calls are checked like whole-program builds); they never enter
// the fn-type table that drives code generation / calling conventions.
// Merges sibling-module `" ?extft"` function signatures into a temporary checker `ft` map without
// overwriting local defs.
func xaXifMergeExtftLoop(es any, ft any) any {
	if (es == nil) {
		return ft
	} else {
		e := alHead(es)
		return xaXifMergeExtftLoop(
			alTail(es),
			func() any { if (xaSbGet(alHead(e), ft) == nil) { return xaSbPut(alHead(e), alTail(e), ft) }; return ft }(),
		)
	}
}

// Augments the static checker's `ft` map with cross-module extern signatures from `" ?extft"` while keeping
// codegen `ftypes` clean.
func xaXifMergeExtft(ft any, st any) any {
	h := xaSbGet(" ?extft", st)
	if (h == nil) {
		return ft
	} else {
		return xaXifMergeExtftLoop(alTail(h), ft)
	}
}

