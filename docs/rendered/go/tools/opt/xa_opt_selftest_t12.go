// [Alien pure view (go) | 29 fns, 0 structs | 18 effectful]
// effects: sys-exec=4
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
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Byte-exact round-trip assertion: optimize `src` and require both the emitted program text to equal
// `expected-text` exactly and exactly `rc` verified def rewrites, so preservation and a fired optimization
// are proven in one check rather than separately.
// local
// !caps: !io
func xaoStT12Roundtrip(name string, src string, expectedText string, rc int64, laws any) bool {
	pres := xaoParseLisp(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		oforms, _, rcnt, vcnt, _, _ := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
		out := xaoFormatOut(oforms)
		pass := (alEqual(out, expectedText) && (rcnt == rc) && (vcnt == rc))
		return xaoStReport(
			name,
			pass,
			alCat(out, " (rewritten=", alStr(rcnt), " verified=", alStr(vcnt), " expected-rewrites=", alStr(rc), ")"),
		)
	}
}

// Every needle must appear verbatim in the emitted text; used to pin exact annotation spellings without
// restating a whole program.
// local
func xaoStT12AllInP(txt string, needles []string) bool {
	if (needles == nil) {
		return true
	} else if alTruthy(xaoStrContainsP(txt, alHead(needles))) {
		return xaoStT12AllInP(txt, alTail(needles))
	} else {
		return nil
	}
}

// No needle may appear in the emitted text; used to pin spellings the optimizer must never introduce, such as a
// bare case key silently turned into a quoted one.
// local
func xaoStT12NoneInP(txt string, needles []string) bool {
	if (needles == nil) {
		return true
	} else if alTruthy(xaoStrContainsP(txt, alHead(needles))) {
		return nil
	} else {
		return xaoStT12NoneInP(txt, alTail(needles))
	}
}

// Spelling assertion over an optimized program: every `present` string must survive verbatim, no `absent`
// string may appear, and exactly `rc` defs must have been rewritten and verified.
// local
// !caps: !io
func xaoStT12TextCheck(name string, src string, present []string, absent []string, rc int64, laws any) bool {
	pres := xaoParseLisp(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		oforms, _, rcnt, vcnt, _, _ := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
		out := xaoFormatOut(oforms)
		pass := alAnd(
			xaoStT12AllInP(out, present),
			func() any {
				return alAnd(xaoStT12NoneInP(out, absent), func() any { return ((rcnt == rc) && (vcnt == rc)) })
			},
		)
		return xaoStReport(name, pass, alCat(out, " (rewritten=", alStr(rcnt), ")"))
	}
}

// Source of the feature #4 round-trip program: singleton and union aliases, a mixed union, singleton struct and
// ADT fields, an exhaustive bare-key case, a singleton return type, and one foldable body elsewhere.
// local
func xaoStT12SymSrc() string {
	return alCat("(type method (or 'get 'post 'put 'delete))\n", "(type ok 'ok)\n", "(type mixed (or 'ok str))\n", "(struct resp (status 'ok) (code i64))\n", "(data verb (getv (m 'get)) (postv (m 'post)))\n", "(def code ((m method)) -> i64 (case m ((get) 200) ((post) (fx+ 200 1)) ((put) 200) ((delete) 204)))\n", "(def ok1 ((x ok)) -> 'ok x)\n", "(def mixed-id ((x mixed)) -> i64 (fx* (fx+ 1 2) 1))\n")
}

// Expected emission of the feature #4 program: every singleton type, union and case arm identical, with only the
// two foldable bodies rewritten.
// local
func xaoStT12SymExpected() string {
	return alCat("(type method (or 'get 'post 'put 'delete))\n\n", "(type ok 'ok)\n\n", "(type mixed (or 'ok str))\n\n", "(struct resp (status 'ok) (code i64))\n\n", "(data verb (getv (m 'get)) (postv (m 'post)))\n\n", "(def code ((m method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n\n", "(def ok1 ((x ok)) -> 'ok x)\n\n", "(def mixed-id ((x mixed)) -> i64 3)\n")
}

// Feature #4 negatives: a singleton nested in a container, `'nil`, `'t`, a one-arm union and a duplicated union
// member are all malformed, so the def carrying one is kept verbatim while a sibling def still optimizes.
// local
// !caps: !io
func xaoStT12SymNegatives(laws any) bool {
	return xaoAllPass(
		xaoStCheckProg(
			"t12-sym-nested-vec-kept",
			"(def f ((a (vec 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("a"), []any{alSym("vec"), []any{alSym("quote"), alSym("ok")}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-sym-nested-opt-kept",
			"(def f ((a (? 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("a"), []any{alSym("?"), []any{alSym("quote"), alSym("ok")}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-sym-nested-union-kept",
			"(def f ((a (vec (or 'get 'post)))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{
						[]any{
							alSym("a"),
							[]any{
								alSym("vec"),
								[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
							},
						},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-sym-quoted-nil-t-kept",
			"(def f ((a 'nil)) -> i64 (fx+ 1 2)) (def h ((a 't)) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("a"), []any{alSym("quote"), nil}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("a"), []any{alSym("quote"), true}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-sym-union-arity-dup-kept",
			"(def f ((a (or 'get))) -> i64 (fx+ 1 2)) (def h ((a (or 'get 'get))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("a"), []any{alSym("or"), []any{alSym("quote"), alSym("get")}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{
						[]any{
							alSym("a"),
							[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("get")}},
						},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
	)
}

// Feature #4 grammar acceptance at the type-expression level: singleton literals and closed or mixed unions are
// types in parameter, return and union positions only, and only a real non-`nil`, non-`t` symbol qualifies.
// local
// !caps: !io
func xaoStT12SymGrammar() bool {
	return xaoStReport(
		"t12-sym-type-grammar",
		alAnd(
			xaoTypeExprPWith([]any{alSym("quote"), alSym("ok")}, nil, nil),
			func() any {
				return alAnd(
					xaoTypeExprPWith(
						[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
						nil,
						nil,
					),
					func() any {
						return alAnd(
							xaoTypeExprPWith(
								[]any{
									alSym("or"),
									[]any{alSym("quote"), alSym("get")},
									[]any{alSym("quote"), alSym("post")},
									[]any{alSym("quote"), alSym("put")},
									[]any{alSym("quote"), alSym("delete")},
								},
								nil,
								nil,
							),
							func() any {
								return alAnd(
									xaoTypeExprPWith([]any{alSym("or"), []any{alSym("quote"), alSym("ok")}, alSym("str")}, nil, nil),
									func() any {
										return alAnd(
											xaoTypeExprPWith(
												[]any{alSym("or"), []any{alSym("or"), alSym("i64"), alSym("str")}, alSym("bool")},
												nil,
												nil,
											),
											func() any {
												return ((xaoTypeExprPWith([]any{alSym("quote"), nil}, nil, true) == nil) &&
													(xaoTypeExprPWith([]any{alSym("quote"), true}, nil, true) == nil) &&
													(xaoTypeExprPWith([]any{alSym("quote"), 3}, nil, true) == nil) &&
													(xaoTypeExprPWith([]any{alSym("quote"), "s"}, nil, true) == nil) &&
													(xaoTypeExprPWith([]any{alSym("quote"), []any{alSym("a"), alSym("b")}}, nil, true) == nil) &&
													(xaoTypeExprPWith([]any{alSym("quote"), alSym("")}, nil, true) == nil) &&
													(xaoTypeExprPWith([]any{alSym("or"), []any{alSym("quote"), alSym("get")}}, nil, true) == nil) &&
													(xaoTypeExprPWith(
														[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("get")}},
														nil,
														true,
													) == nil) &&
													(xaoTypeExprPWith([]any{alSym("vec"), []any{alSym("quote"), alSym("ok")}}, nil, true) == nil) &&
													(xaoTypeExprPWith(
														[]any{alSym("map"), alSym("str"), []any{alSym("quote"), alSym("ok")}},
														nil,
														true,
													) == nil) &&
													(xaoTypeExprPWith([]any{alSym("?"), []any{alSym("quote"), alSym("ok")}}, nil, true) == nil) &&
													(xaoTypeExprPWith([]any{alSym("list"), []any{alSym("quote"), alSym("ok")}}, nil, true) == nil) &&
													(xaoTypeExprPWith(
														[]any{
															alSym("vec"),
															[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
														},
														nil,
														true,
													) == nil) &&
													(xaoTypeExprPWith(
														[]any{
															alSym("or"),
															[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
															alSym("str"),
														},
														nil,
														true,
													) == nil) &&
													(xaoTypeExprPWith(
														[]any{
															alSym("or"),
															[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
															[]any{alSym("quote"), alSym("put")},
														},
														nil,
														true,
													) == nil) &&
													(xaoTypeExprPWith(
														[]any{
															alSym("or"),
															[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
															[]any{alSym("quote"), alSym("get")},
														},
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
		),
		"singleton symbol types accepted in type positions, rejected nested and for non-symbol quotes",
	)
}

// Wave-T12 #4: singleton symbol literal types, closed and mixed unions, and `case` arms over them survive
// optimization untouched while unrelated bodies in the same source are still folded.
// !caps: !io
func xaoStTestT12SymbolTypes(laws any) bool {
	return xaoAllPass(
		xaoStT12Roundtrip("t12-sym-type-roundtrip", xaoStT12SymSrc(), xaoStT12SymExpected(), 2, laws),
		xaoStT12TextCheck(
			"t12-case-keys-bare-vs-quoted",
			"(def pick ((m sym)) -> i64 (case m ((get) (fx+ 100 1)) (('get) (fx+ 200 2)) ((post put) 3) (t (fx+ 0 0))))",
			[]any{"(case m ((get) 101) (('get) 202) ((post put) 3) (t 0))"},
			[]any{"(('get) 101)", "((get) 202)", "((quote get) 101)"},
			1,
			laws,
		),
		xaoStT12TextCheck(
			"t12-case-arms-order-kept",
			"(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) (fx* 100 2)) ((post) 201) ((put) 200) ((delete) (fx+ 200 4))))",
			[]any{
				"((m (or 'get 'post 'put 'delete)))",
				"(case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204))",
			},
			[]any{"((get post)", "((post) 200)"},
			1,
			laws,
		),
		xaoStT12SymNegatives(laws),
		xaoStT12SymGrammar(),
	)
}

// Source of the feature #5 round-trip program: all six length-indexed families and their `!`-unique spellings
// carrying a symbolic length, a length-preserving return type, and two foldable bodies.
// local
func xaoStT12VlenSrc() string {
	return alCat("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n", "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n", "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n", "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n", "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 (fx* (fx+ 1 2) 7))\n", "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 (fx+ 10 0))\n")
}

// Expected emission of the feature #5 program: every symbolic length parameter still in its slot, never dropped
// and never erased to the unindexed form, with only the two foldable bodies rewritten.
// local
func xaoStT12VlenExpected() string {
	return alCat("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n\n", "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n\n", "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n\n", "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n\n", "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 21)\n\n", "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 10)\n")
}

// Feature #5 negatives: a free length symbol and a binder used as both element type and length are malformed, so
// the def is kept verbatim; literal lengths and their existing bounds keep today's behaviour.
// local
// !caps: !io
func xaoStT12VlenNegatives(laws any) bool {
	return xaoAllPass(
		xaoStCheckProg(
			"t12-vlen-free-symbol-kept",
			"(def f ((a (i64-vec m))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("a"), []any{alSym("i64-vec"), alSym("m")}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-vlen-elem-len-clash-kept",
			"(def (f n) ((a (vec n n))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					[]any{alSym("f"), alSym("n")},
					[]any{[]any{alSym("a"), []any{alSym("vec"), alSym("n"), alSym("n")}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
		xaoStReport(
			"t12-vlen-literal-unchanged",
			alAnd(
				xaoTypeExprPWith([]any{alSym("i64-vec"), 0}, nil, nil),
				func() any {
					return alAnd(
						xaoTypeExprPWith([]any{alSym("i64-vec"), 1048576}, nil, nil),
						func() any {
							return alAnd(
								xaoTypeExprPWith([]any{alSym("vec"), alSym("i64"), 4}, nil, nil),
								func() any {
									return ((xaoTypeExprPWith([]any{alSym("i64-vec"), 1048577}, nil, true) == nil) &&
										(xaoTypeExprPWith([]any{alSym("i64-vec"), -1}, nil, true) == nil) &&
										(xaoTypeExprPWith([]any{alSym("i64-vec"), f64("4.0")}, nil, true) == nil))
								},
							)
						},
					)
				},
			),
			"literal length indexes and their 0..1048576 bound unchanged",
		),
	)
}

// Wave-T12 #5: a symbolic length parameter bound by a generic header is accepted in every length-indexed family
// and preserved exactly, while a free or doubly-bound symbol still fails closed.
// !caps: !io
func xaoStTestT12LengthVars(laws any) bool {
	tpN := alPut(alPut(map[any]any{}, "n", true), "e", true)
	return xaoAllPass(
		xaoStT12Roundtrip("t12-vlen-roundtrip", xaoStT12VlenSrc(), xaoStT12VlenExpected(), 2, laws),
		xaoStReport(
			"t12-vlen-grammar",
			alAnd(
				xaoProperListAllP(
					[]any{
						[]any{alSym("i64-vec"), alSym("n")},
						[]any{alSym("!i64-vec"), alSym("n")},
						[]any{alSym("f64-vec"), alSym("n")},
						[]any{alSym("!f64-vec"), alSym("n")},
						[]any{alSym("f32-vec"), alSym("n")},
						[]any{alSym("!f32-vec"), alSym("n")},
						[]any{alSym("i32-vec"), alSym("n")},
						[]any{alSym("!i32-vec"), alSym("n")},
						[]any{alSym("u8-vec"), alSym("n")},
						[]any{alSym("!u8-vec"), alSym("n")},
						[]any{alSym("vec"), alSym("i64"), alSym("n")},
						[]any{alSym("vec"), alSym("e"), alSym("n")},
						[]any{alSym("!vec"), alSym("i64"), alSym("n")},
					},
					func(ty any) any {
						return xaoTypeExprPWith(ty, tpN, nil)
					},
				),
				func() any {
					return xaoProperListAllP(
						[]any{
							[]any{alSym("i64-vec"), alSym("m")},
							[]any{alSym("f64-vec"), alSym("m")},
							[]any{alSym("vec"), alSym("i64"), alSym("m")},
							[]any{alSym("!vec"), alSym("i64"), alSym("m")},
							[]any{alSym("vec"), alSym("n"), alSym("n")},
							[]any{alSym("vec"), alSym("e"), alSym("e")},
						},
						func(ty any) any {
							return (xaoTypeExprPWith(ty, tpN, true) == nil)
						},
					)
				},
			),
			"symbolic lengths accepted only for header-bound binders, never free, never dual-purpose",
		),
		xaoStT12VlenNegatives(laws),
	)
}

// Source of the feature #6 round-trip program: single and multi-predicate refined aliases, a chained alias, a
// refined string alias, refined struct and ADT fields, an inline refined field, and one foldable body.
// local
func xaoStT12RefineSrc() string {
	return alCat("(type port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type port2 (i64 p (>= p 1) (<= p 65535)))\n", "(type privport (port p (<= p 1023)))\n", "(type nonemptystr (str s (> (string-length s) 0)))\n", "(struct endpoint (host nonemptystr) (port port))\n", "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data bounds (range (lo port) (hi port)))\n", "(def usei ((x i64) (y i64)) -> i64 (fx* (fx+ 1 2) x))\n")
}

// Expected emission of the feature #6 program: every predicate kept in its original order and shape, the
// multi-predicate list never folded into a different form, with only the foldable body rewritten.
// local
func xaoStT12RefineExpected() string {
	return alCat("(type port (i64 p (and (>= p 1) (<= p 65535))))\n\n", "(type port2 (i64 p (>= p 1) (<= p 65535)))\n\n", "(type privport (port p (<= p 1023)))\n\n", "(type nonemptystr (str s (> (string-length s) 0)))\n\n", "(struct endpoint (host nonemptystr) (port port))\n\n", "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n\n", "(data bounds (range (lo port) (hi port)))\n\n", "(def usei ((x i64) (y i64)) -> i64 (fx* 3 x))\n")
}

// Feature #6 negatives: a predicate-less alias and an alias cycle are malformed declarations, so the whole
// program is kept verbatim, and a refined alias nested in a container still fails closed per def.
// local
// !caps: !io
func xaoStT12RefineNegatives(laws any) bool {
	return xaoAllPass(
		xaoStCheckProg(
			"t12-refine-zero-pred-kept",
			"(type bad (i64 p)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{alSym("type"), alSym("bad"), []any{alSym("i64"), alSym("p")}},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 3, 4},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-alias-cycle-kept",
			"(type a (b p (>= p 1))) (type b (a p (>= p 2))) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("type"),
					alSym("a"),
					[]any{alSym("b"), alSym("p"), []any{alSym(">="), alSym("p"), 1}},
				},
				[]any{
					alSym("type"),
					alSym("b"),
					[]any{alSym("a"), alSym("p"), []any{alSym(">="), alSym("p"), 2}},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 3, 4},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-nested-kept",
			"(type port (i64 p (>= p 1))) (def f ((a (? port))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("type"),
					alSym("port"),
					[]any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 1}},
				},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("a"), []any{alSym("?"), alSym("port")}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
	)
}

// Wave-T12 #6: refinement type aliases and inline refined struct or ADT fields are accepted and emitted back with
// every predicate intact, while the existing inline parameter and return refinements keep working as before.
// !caps: !io
func xaoStTestT12Refinements(laws any) bool {
	return xaoAllPass(
		xaoStT12Roundtrip(
			"t12-refine-roundtrip",
			xaoStT12RefineSrc(),
			xaoStT12RefineExpected(),
			1,
			laws,
		),
		xaoStT12TextCheck(
			"t12-refine-inline-param-unchanged",
			"(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ (fx* 2 3) x))",
			[]any{"(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ 6 x))"},
			nil,
			1,
			laws,
		),
		xaoStReport(
			"t12-refine-grammar",
			alAnd(
				xaoTypeExprPWith([]any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 1}}, nil, nil),
				func() any {
					return alAnd(
						xaoTypeExprPWith(
							[]any{
								alSym("i64"),
								alSym("p"),
								[]any{alSym("and"), []any{alSym(">="), alSym("p"), 1}, []any{alSym("<="), alSym("p"), 65535}},
							},
							nil,
							nil,
						),
						func() any {
							return alAnd(
								xaoTypeExprPWith(
									[]any{
										alSym("i64"),
										alSym("p"),
										[]any{alSym(">="), alSym("p"), 1},
										[]any{alSym("<="), alSym("p"), 65535},
									},
									nil,
									nil,
								),
								func() any {
									return alAnd(
										xaoTypeExprPWith(
											[]any{alSym("str"), alSym("s"), []any{alSym(">"), []any{alSym("string-length"), alSym("s")}, 0}},
											nil,
											nil,
										),
										func() any {
											return ((xaoTypeExprPWith([]any{alSym("i64"), alSym("p")}, nil, true) == nil) &&
												(xaoTypeExprPWith(
													[]any{alSym("i64"), alSym("i64"), []any{alSym(">="), alSym("i64"), 1}},
													nil,
													true,
												) == nil) &&
												(xaoTypeExprPWith([]any{alSym("i64"), true, []any{alSym(">="), true, 1}}, nil, true) == nil) &&
												(xaoTypeExprPWith([]any{alSym("i64"), alSym("p"), 7}, nil, true) == nil) &&
												(xaoTypeExprPWith(
													[]any{alSym("?"), []any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 1}}},
													nil,
													true,
												) == nil) &&
												(xaoTypeExprPWith(
													[]any{alSym("vec"), []any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 1}}},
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
			),
			"refinement shapes accepted in declaration positions, rejected nested and without a predicate",
		),
		xaoStT12RefineNegatives(laws),
	)
}

// Wave-T12 adversarial review regressions: every finding of the independent audit of the first T12 commit is
// pinned here, so an accepted new form can never reopen an `int`/`num` fail-closed guard, fabricate a struct
// accessor name, widen the refinement reading, or bypass the nested-singleton rejection in return position.
// !caps: !io
func xaoStTestT12Review(laws any) bool {
	return xaoAllPass(
		xaoStCheckProg(
			"t12-refine-int-num-fail-closed",
			"(type PosInt (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def g ((x PosInt)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
			[]any{
				[]any{
					alSym("type"),
					alSym("posint"),
					[]any{alSym("int"), alSym("p"), []any{alSym(">="), alSym("p"), 0}},
				},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), []any{alSym("int"), alSym("p"), []any{alSym(">="), alSym("p"), 0}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), []any{alSym("fx+"), alSym("x"), 1}, 8},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("posint")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), []any{alSym("fx+"), alSym("x"), 1}, 8},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fxshl"), []any{alSym("fx+"), alSym("x"), 1}, 3},
				},
			},
			laws,
		),
		xaoStReport(
			"t12-declared-kind-through-refinement",
			(alEq(xaoDeclaredTypeKind([]any{alSym("int"), alSym("p"), []any{alSym(">="), alSym("p"), 0}}), alSym("exact-int")) &&
				alEq(xaoDeclaredTypeKind([]any{alSym("integer"), alSym("p"), []any{alSym(">="), alSym("p"), 0}}), alSym("exact-int")) &&
				alEq(xaoDeclaredTypeKind([]any{alSym("num"), alSym("p"), []any{alSym(">="), alSym("p"), 0}}), alSym("num")) &&
				alEq(xaoDeclaredTypeKind([]any{alSym("number"), alSym("p"), []any{alSym(">="), alSym("p"), 0}}), alSym("num")) &&
				(xaoDeclaredTypeKind([]any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 0}}) == nil) &&
				alEq(xaoDeclaredTypeKindAl(
					alSym("myint"),
					alPut(map[any]any{}, "myint", []any{alSym("alias"), nil, alSym("int")}),
				), alSym("exact-int")) &&
				(xaoDeclaredTypeKindAl(
					alSym("myi64"),
					alPut(map[any]any{}, "myi64", []any{alSym("alias"), nil, alSym("i64")}),
				) == nil)),
			"int and num keep their fail-closed kind through a refinement base and through a declared alias",
		),
		xaoStCheckProg(
			"t12-struct-alias-accessor-not-total",
			"(type Port (i64 p (>= p 1))) (struct S (p Port)) (def bad () (if s-port 1 1)) (def real () (if s-p 1 1))",
			[]any{
				[]any{
					alSym("type"),
					alSym("port"),
					[]any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 1}},
				},
				[]any{alSym("struct"), alSym("s"), []any{alSym("p"), alSym("port")}},
				[]any{alSym("def"), alSym("bad"), nil, []any{alSym("if"), alSym("s-port"), 1, 1}},
				[]any{alSym("def"), alSym("real"), nil, 1},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-head-not-an-expression",
			"(def g1 ((x (MyType a (!vec i64)))) -> i64 (fx+ 1 2)) (def g2 ((x (if p (> p 0)))) -> i64 (fx+ 1 2)) (def g3 ((x (fx+ p (> p 0)))) -> i64 (fx+ 1 2)) (def g4 ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("def"),
					alSym("g1"),
					[]any{[]any{alSym("x"), []any{alSym("mytype"), alSym("a"), []any{alSym("!vec"), alSym("i64")}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g2"),
					[]any{[]any{alSym("x"), []any{alSym("if"), alSym("p"), []any{alSym(">"), alSym("p"), 0}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g3"),
					[]any{[]any{alSym("x"), []any{alSym("fx+"), alSym("p"), []any{alSym(">"), alSym("p"), 0}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("g4"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					7,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-sym-nested-in-return-kept",
			"(def r1 ((x i64)) -> (vec (or 'get 'post)) (fx+ 1 2)) (def r2 ((x i64)) -> (i64-vec 'ok) (fx+ 1 2)) (def ok1 ((x i64)) -> (or 'get 'post) (fx+ 1 2)) (def ok2 ((x i64)) -> (i64 (> result 0)) (fx+ 1 2))",
			[]any{
				[]any{
					alSym("def"),
					alSym("r1"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					[]any{
						alSym("vec"),
						[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
					},
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("r2"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					[]any{alSym("i64-vec"), []any{alSym("quote"), alSym("ok")}},
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					alSym("ok1"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					[]any{alSym("or"), []any{alSym("quote"), alSym("get")}, []any{alSym("quote"), alSym("post")}},
					3,
				},
				[]any{
					alSym("def"),
					alSym("ok2"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					[]any{alSym("i64"), []any{alSym(">"), alSym("result"), 0}},
					3,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-container-base-accepted",
			"(type NonEmptyList (list xs (> (len xs) 0))) (type NonEmptyIVec (i64-vec v (> (i64-vec-len v) 0))) (def use ((x i64)) -> i64 (fx* (fx+ 1 2) x))",
			[]any{
				[]any{
					alSym("type"),
					alSym("nonemptylist"),
					[]any{alSym("list"), alSym("xs"), []any{alSym(">"), []any{alSym("len"), alSym("xs")}, 0}},
				},
				[]any{
					alSym("type"),
					alSym("nonemptyivec"),
					[]any{
						alSym("i64-vec"),
						alSym("v"),
						[]any{alSym(">"), []any{alSym("i64-vec-len"), alSym("v")}, 0},
					},
				},
				[]any{
					alSym("def"),
					alSym("use"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), 3, alSym("x")},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-vlen-elem-clash-kept",
			"(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2)) (def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2)) (def (h N) ((a (i64-vec N)) (b (map str N))) -> i64 (fx+ 1 2)) (def (i N) ((a (i64-vec N)) (b (fn (N) i64))) -> i64 (fx+ 1 2)) (def (j N) ((a (i64-vec N))) -> N (fx+ 1 2)) (def (k N) ((a (i64-vec N))) -> i64 (fx+ 1 2))",
			[]any{
				[]any{
					alSym("def"),
					[]any{alSym("f"), alSym("n")},
					[]any{[]any{alSym("a"), []any{alSym("i64-vec"), alSym("n")}}, []any{alSym("b"), alSym("n")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					[]any{alSym("g"), alSym("n")},
					[]any{[]any{alSym("a"), []any{alSym("vec"), []any{alSym("list"), alSym("n")}, alSym("n")}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					[]any{alSym("h"), alSym("n")},
					[]any{
						[]any{alSym("a"), []any{alSym("i64-vec"), alSym("n")}},
						[]any{alSym("b"), []any{alSym("map"), alSym("str"), alSym("n")}},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					[]any{alSym("i"), alSym("n")},
					[]any{
						[]any{alSym("a"), []any{alSym("i64-vec"), alSym("n")}},
						[]any{alSym("b"), []any{alSym("fn"), []any{alSym("n")}, alSym("i64")}},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					[]any{alSym("j"), alSym("n")},
					[]any{[]any{alSym("a"), []any{alSym("i64-vec"), alSym("n")}}},
					alSym("->"),
					alSym("n"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					[]any{alSym("k"), alSym("n")},
					[]any{[]any{alSym("a"), []any{alSym("i64-vec"), alSym("n")}}},
					alSym("->"),
					alSym("i64"),
					3,
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-vlen-clash-through-alias-kept",
			"(type (VN k) (i64-vec k)) (def (o N) ((a (VN N)) (b N)) -> i64 (fx+ 1 2)) (def (p N) ((a (VN N)) (b (VN N))) -> i64 (fx+ 1 2))",
			[]any{
				[]any{alSym("type"), []any{alSym("vn"), alSym("k")}, []any{alSym("i64-vec"), alSym("k")}},
				[]any{
					alSym("def"),
					[]any{alSym("o"), alSym("n")},
					[]any{[]any{alSym("a"), []any{alSym("vn"), alSym("n")}}, []any{alSym("b"), alSym("n")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					[]any{alSym("p"), alSym("n")},
					[]any{
						[]any{alSym("a"), []any{alSym("vn"), alSym("n")}},
						[]any{alSym("b"), []any{alSym("vn"), alSym("n")}},
					},
					alSym("->"),
					alSym("i64"),
					3,
				},
			},
			laws,
		),
		xaoStTestT12BinderShadow(laws),
	)
}

// Merge-review Tools-MEDIUM-2: the reader folds symbol case, so `(type P (int p (>= p 0)))` writes a refinement
// whose binder IS the alias being declared. That spelling is legal (the binder shadows the alias inside the
// predicate), and misreading it as a malformed applied type used to make alien-opt a whole-program no-op. Pinned
// here with the shadowing rules it must NOT relax and with the per-def `int` protection it must NOT lose.
// local
// !caps: !io
func xaoStTestT12BinderShadow(laws any) bool {
	return xaoAllPass(
		xaoStCheckProg(
			"t12-refine-binder-shadows-own-alias",
			"(type P (int p (>= p 0))) (def g ((x P)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
			[]any{
				[]any{
					alSym("type"),
					alSym("p"),
					[]any{alSym("int"), alSym("p"), []any{alSym(">="), alSym("p"), 0}},
				},
				[]any{
					alSym("def"),
					alSym("g"),
					[]any{[]any{alSym("x"), alSym("p")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), []any{alSym("fx+"), alSym("x"), 1}, 8},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fxshl"), []any{alSym("fx+"), alSym("x"), 1}, 3},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-binder-shadows-own-alias-in-module",
			"(module m (export P) (type P (i64 p (>= p 1))) (def pid ((x P)) -> i64 (fx* (fx+ x 1) 8))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
			[]any{
				[]any{
					alSym("module"),
					alSym("m"),
					[]any{alSym("export"), alSym("p")},
					[]any{
						alSym("type"),
						alSym("p"),
						[]any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 1}},
					},
					[]any{
						alSym("def"),
						alSym("pid"),
						[]any{[]any{alSym("x"), alSym("p")}},
						alSym("->"),
						alSym("i64"),
						[]any{alSym("fxshl"), []any{alSym("fx+"), alSym("x"), 1}, 3},
					},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fxshl"), []any{alSym("fx+"), alSym("x"), 1}, 3},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-inline-binder-shadow-kept",
			"(type P (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
			[]any{
				[]any{
					alSym("type"),
					alSym("p"),
					[]any{alSym("int"), alSym("p"), []any{alSym(">="), alSym("p"), 0}},
				},
				[]any{
					alSym("def"),
					alSym("f"),
					[]any{[]any{alSym("x"), []any{alSym("int"), alSym("p"), []any{alSym(">="), alSym("p"), 0}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), []any{alSym("fx+"), alSym("x"), 1}, 8},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fxshl"), []any{alSym("fx+"), alSym("x"), 1}, 3},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-binder-shadows-other-decl-kept",
			"(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
			[]any{
				[]any{alSym("struct"), alSym("foo"), []any{alSym("a"), alSym("i64")}},
				[]any{
					alSym("type"),
					alSym("bad"),
					[]any{alSym("i64"), alSym("foo"), []any{alSym(">"), alSym("foo"), 0}},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), []any{alSym("fx+"), alSym("x"), 1}, 8},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-self-base-kept",
			"(type P (P p (> p 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
			[]any{
				[]any{
					alSym("type"),
					alSym("p"),
					[]any{alSym("p"), alSym("p"), []any{alSym(">"), alSym("p"), 0}},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx*"), []any{alSym("fx+"), alSym("x"), 1}, 8},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t14-refine-per-decl-binder-scoping",
			"(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def h ((x P) (y Q)) -> i64 (fx* (fx+ x 1) 8))",
			[]any{
				[]any{
					alSym("type"),
					alSym("p"),
					[]any{alSym("i64"), alSym("p"), []any{alSym(">="), alSym("p"), 1}},
				},
				[]any{
					alSym("type"),
					alSym("q"),
					[]any{alSym("i64"), alSym("p"), []any{alSym("<="), alSym("p"), 10}},
				},
				[]any{
					alSym("def"),
					alSym("h"),
					[]any{[]any{alSym("x"), alSym("p")}, []any{alSym("y"), alSym("q")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fxshl"), []any{alSym("fx+"), alSym("x"), 1}, 3},
				},
			},
			laws,
		),
	)
}

// Compare optimized forms under a law set that includes TRUSTED custom laws, where the verified count is the
// custom marker rather than the rewrite count, so the plain program assertion cannot be used.
// local
// !caps: !io
func xaoStT12ProgLaws(name string, src string, expected string, laws any) bool {
	pres := xaoParseLisp(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		oforms, _, _, _, _, _ := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
		out := xaoFormatOut(oforms)
		return xaoStReport(name, alEqual(out, expected), alCat(out, " (expected ", expected, ")"))
	}
}

// The built-in law set plus one trusted custom strength-reduction law: a custom law is NOT blocked by a merely
// non-integer operand, so it is the sharpest probe that an `int`/`num` taint really reached the operand.
// local
func xaoStT12CustomLaws(laws any) any {
	r := xaoParseLawForms(
		[]any{
			[]any{
				alSym("law"),
				alSym("t12-shr"),
				[]any{alSym("x")},
				[]any{alSym("fx*"), alSym("x"), 8},
				[]any{alSym("fxshl"), alSym("x"), 3},
			},
		},
	)
	if (alHead(r) == nil) {
		return laws
	} else {
		return xaoAppendFast(laws, alTail(r))
	}
}

// Compile and run the original and the optimized program and require identical exit status and output. A rewrite
// that erased a runtime trap would show up here as a passing optimized binary against a trapping original.
// local
// !caps: (!io !fs !exec !try)
func xaoStT12LiveParity(name string, src string, laws any, tmpDir any) bool {
	comp := xaoResolveCompiler()
	if (comp == nil) {
		return xaoStReport(name, nil, "alien-compiler binary not found")
	} else {
		op := xaoPathJoin(tmpDir, alCat(name, "-o.aln"))
		np := xaoPathJoin(tmpDir, alCat(name, "-n.aln"))
		ob := xaoPathJoin(tmpDir, alCat(name, "-o.elf"))
		nb := xaoPathJoin(tmpDir, alCat(name, "-n.elf"))
		pres := xaoParseLisp(src)
		if (alHead(pres) == nil) {
			return xaoStReport(name, nil, alTail(pres))
		} else {
			oforms, _, _, _, _, _ := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
			writeFile(op, src)
			writeFile(np, xaoFormatOut(oforms))
			c1 := sysExec(
				[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob},
				"",
			)
			c2 := sysExec(
				[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", np, "--out-elf", nb},
				"",
			)
			if ((!(alHead(c1) == 0)) || (!(alHead(c2) == 0))) {
				return xaoStReport(
					name,
					nil,
					alCat("compile failed rc1=", alStr(alHead(c1)), " rc2=", alStr(alHead(c2))),
				)
			} else {
				r1 := sysExec([]any{ob}, "")
				r2 := sysExec([]any{nb}, "")
				return xaoStReport(
					name,
					((alHead(r1) == alHead(r2)) && alEqual(nth(1, r1), nth(1, r2))),
					alCat("orig rc=", alStr(alHead(r1)), " vs opt rc=", alStr(alHead(r2)), " stdout ", func() any { if alEqual(nth(1, r1), nth(1, r2)) { return "EXACT" }; return "MISMATCH" }()),
				)
			}
		}
	}
}

// Build a closed singleton symbol union of `n` distinct arms, for the Wave-T12 512-arm cap check.
// local
func xaoStT12SymUnion(n int64, acc any) any {
	if (n <= 0) {
		return alCons(alSym("or"), acc)
	} else {
		return xaoStT12SymUnion(
			alWrap((n - 1)),
			alCons([]any{alSym("quote"), alSym(alCat("s", alStr(n)))}, acc),
		)
	}
}

// Build a refinement over `i64` carrying `n` predicates, for the Wave-T12 64-predicate cap check.
// local
func xaoStT12RefineOf(n int64, acc any) any {
	if (n <= 0) {
		return alCons(alSym("i64"), alCons(alSym("p"), acc))
	} else {
		return xaoStT12RefineOf(alWrap((n - 1)), alCons([]any{alSym(">"), alSym("p"), n}, acc))
	}
}

// Second-review regressions: an `int`/`num` reached through a plain, refined or GENERIC alias in a return type,
// struct field, ADT field or parameter must keep its fail-closed taint even against a trusted custom law, and a
// type form alien-opt cannot fully classify must leave its def verbatim instead of exposing it to any law.
// !caps: (!io !fs !exec !try)
func xaoStTestT12ReviewB(laws any, tmpDir any) bool {
	claws := xaoStT12CustomLaws(laws)
	return xaoAllPass(
		xaoStT12ProgLaws(
			"t12-alias-num-return-taint",
			"(type MyNum num) (def gn () -> MyNum (f64/ 0.0 0.0)) (def f () (fx* (gn) 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
			alCat("(type mynum num)\n\n(def gn nil -> mynum (f64/ 0.0 0.0))\n\n", "(def f nil (fx* (gn) 8))\n\n(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t12-generic-alias-param-taint",
			"(type (Id a) a) (def f ((x (Id num))) (fx* x 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
			alCat("(type (id a) a)\n\n(def f ((x (id num))) (fx* x 8))\n\n", "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t12-refined-alias-field-taint",
			"(type PosInt (int p (>= p 0))) (type PosNum (num p (>= p 0))) (struct S (v PosInt)) (data D (A (n PosNum))) (def r1 () -> PosInt 5) (def u1 ((s S)) (fx* (s-v s) 8)) (def u2 ((d D)) (fx* (a-n d) 8)) (def u3 () (fx* (r1) 8))",
			alCat("(type posint (int p (>= p 0)))\n\n(type posnum (num p (>= p 0)))\n\n", "(struct s (v posint))\n\n(data d (a (n posnum)))\n\n(def r1 nil -> posint 5)\n\n", "(def u1 ((s s)) (fx* (s-v s) 8))\n\n(def u2 ((d d)) (fx* (a-n d) 8))\n\n", "(def u3 nil (fx* (r1) 8))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t12-unclassified-type-exempt-from-custom-laws",
			"(def u1 ((x (UndefBase p (>= p 0)))) -> i64 (fx* x 8)) (def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
			alCat("(def u1 ((x (undefbase p (>= p 0)))) -> i64 (fx* x 8))\n\n", "(def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8))\n\n", "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t12-nested-symbolic-length-kept",
			"(def (f N) ((a (list (i64-vec N))) (x i64)) -> i64 (fx* x 8)) (def (g N) ((a (i64-vec N)) (x i64)) -> i64 (fx* x 8)) (def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fx* x 8))",
			alCat("(def (f n) ((a (list (i64-vec n))) (x i64)) -> i64 (fx* x 8))\n\n", "(def (g n) ((a (i64-vec n)) (x i64)) -> i64 (fxshl x 3))\n\n", "(def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fxshl x 3))\n"),
			claws,
		),
		xaoStCheckProg(
			"t12-refine-binder-must-be-fresh",
			"(type Bad (i64 _ (> _ 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{
					alSym("type"),
					alSym("bad"),
					[]any{alSym("i64"), alSym("_"), []any{alSym(">"), alSym("_"), 0}},
				},
				[]any{
					alSym("def"),
					alSym("ok"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 3, 4},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t12-refine-binder-not-a-type-name",
			"(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
			[]any{
				[]any{alSym("struct"), alSym("foo"), []any{alSym("a"), alSym("i64")}},
				[]any{
					alSym("type"),
					alSym("bad"),
					[]any{alSym("i64"), alSym("foo"), []any{alSym(">"), alSym("foo"), 0}},
				},
				[]any{
					alSym("def"),
					alSym("ok"),
					[]any{[]any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 3, 4},
				},
			},
			laws,
		),
		xaoStT12ProgLaws(
			"t12-inline-refinement-type-kept",
			"(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8)) (def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8)) (def b1 ((x i64 (> x 0))) -> i64 (fx* x 8)) (def b2 ((x i64)) -> (i64 (> result 0)) (fx* x 8))",
			alCat("(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8))\n\n", "(def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8))\n\n", "(def b1 ((x i64 (> x 0))) -> i64 (fxshl x 3))\n\n", "(def b2 ((x i64)) -> (i64 (> result 0)) (fxshl x 3))\n"),
			claws,
		),
		xaoStReport(
			"t12-grammar-caps",
			alAnd(
				xaoTypeExprPWith(xaoStT12SymUnion(512, nil), nil, nil),
				func() any {
					return alAnd(
						(xaoTypeExprPWith(xaoStT12SymUnion(513, nil), nil, true) == nil),
						func() any {
							return alAnd(
								xaoTypeExprPWith(xaoStT12RefineOf(64, nil), nil, nil),
								func() any {
									return (xaoTypeExprPWith(xaoStT12RefineOf(65, nil), nil, true) == nil)
								},
							)
						},
					)
				},
			),
			"closed symbol union capped at 512 arms, refinement capped at 64 predicates",
		),
		xaoStT12LiveParity(
			"t12-live-alias-int-return",
			alCat("(type MyNum i64)\n", "(def gn () -> MyNum 7)\n", "(def f () (let ((y (gn))) (- (+ y 1) (+ y 1))))\n", "(def xa-cli-main () !io (print (f)) 0)\n"),
			func() any {
				r := xaoParseLawForms(
					[]any{
						[]any{
							alSym("law"),
							alSym("t12-sub-self"),
							[]any{alSym("x")},
							[]any{alSym("-"), []any{alSym("+"), alSym("x"), 1}, []any{alSym("+"), alSym("x"), 1}},
							0,
						},
					},
				)
				if (alHead(r) == nil) {
					return laws
				} else {
					return xaoAppendFast(laws, alTail(r))
				}
			}(),
			tmpDir,
		),
		xaoStT12LiveParity(
			"t12-live-generic-alias-param",
			alCat("(type (Id a) a)\n", "(def f ((x (Id i64))) (- (+ x 1) (+ x 1)))\n", "(def xa-cli-main () !io (print (f 7)) 0)\n"),
			func() any {
				r := xaoParseLawForms(
					[]any{
						[]any{
							alSym("law"),
							alSym("t12-sub-self"),
							[]any{alSym("x")},
							[]any{alSym("-"), []any{alSym("+"), alSym("x"), 1}, []any{alSym("+"), alSym("x"), 1}},
							0,
						},
					},
				)
				if (alHead(r) == nil) {
					return laws
				} else {
					return xaoAppendFast(laws, alTail(r))
				}
			}(),
			tmpDir,
		),
	)
}

// Wave-T14 match-binder taint part 1: direct int/num/i64 ADT & struct fields, aliases, refinements, and generic ADTs.
// local
// !caps: !io
func xaoStTestT14MatchBasic(claws any) bool {
	return xaoAllPass(
		xaoStT12ProgLaws(
			"t14-match-int-num-i64-fields",
			alCat("(data Box (Wrap (val int))) (data NBox (NWrap (val num))) (data IBox (IWrap (val i64)))\n", "(struct S (a int) (b i64) (c num))\n", "(def f1 ((b Box)) (match b ((Wrap v) (fx* v 8))))\n", "(def f2 ((b NBox)) (match b ((NWrap v) (fx* v 8))))\n", "(def f3 ((b IBox)) (match b ((IWrap v) (fx* v 8))))\n", "(def f4 ((s S)) (match s ((S x y z) (list (fx* x 8) (fx* y 8) (fx* z 8)))))\n"),
			alCat("(data box (wrap (val int)))\n\n(data nbox (nwrap (val num)))\n\n(data ibox (iwrap (val i64)))\n\n", "(struct s (a int) (b i64) (c num))\n\n", "(def f1 ((b box)) (match b ((wrap v) (fx* v 8))))\n\n", "(def f2 ((b nbox)) (match b ((nwrap v) (fx* v 8))))\n\n", "(def f3 ((b ibox)) (match b ((iwrap v) (fxshl v 3))))\n\n", "(def f4 ((s s)) (match s ((s x y z) (list (fx* x 8) (fxshl y 3) (fx* z 8)))))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t14-match-alias-refined-fields",
			alCat("(type MyInt int) (type PosInt (int p (>= p 0))) (type (Id a) a) (type PosI64 (i64 p (>= p 0)))\n", "(data ABox (A1 (v MyInt)) (A2 (v PosInt)) (A3 (v (Id num))) (A4 (v PosI64)))\n", "(def f ((b ABox)) (match b ((A1 v) (fx* v 8)) ((A2 v) (fx* v 8)) ((A3 v) (fx* v 8)) ((A4 v) (fx* v 8))))\n"),
			alCat("(type myint int)\n\n(type posint (int p (>= p 0)))\n\n(type (id a) a)\n\n(type posi64 (i64 p (>= p 0)))\n\n", "(data abox (a1 (v myint)) (a2 (v posint)) (a3 (v (id num))) (a4 (v posi64)))\n\n", "(def f ((b abox)) (match b ((a1 v) (fx* v 8)) ((a2 v) (fx* v 8)) ((a3 v) (fx* v 8)) ((a4 v) (fxshl v 3))))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t14-match-generic-adt-and-unknown",
			alCat("(data (GBox a) (GWrap (val a))) (data UBox (UWrap val))\n", "(data (Tagged a) (Tag (id i64) (val a)))\n", "(type GBoxInt (GBox int)) (type GBoxI64 (GBox i64))\n", "(def f1 ((b (GBox int))) (match b ((GWrap v) (fx* v 8))))\n", "(def f2 ((b (GBox num))) (match b ((GWrap v) (fx* v 8))))\n", "(def f3 ((b (GBox any))) (match b ((GWrap v) (fx* v 8))))\n", "(def (f4 a) ((b (GBox a))) (match b ((GWrap v) (fx* v 8))))\n", "(def f5 (b) (match b ((GWrap v) (fx* v 8))))\n", "(def f6 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n", "(def f7 ((b GBoxInt)) (match b ((GWrap v) (fx* v 8))))\n", "(def f8 ((b GBoxI64)) (match b ((GWrap v) (fx* v 8))))\n", "(def f9 ((b UBox)) (match b ((UWrap v) (fx* v 8))))\n", "(def f10 ((t (Tagged i64))) (match t ((Tag id v) (list (fx* id 8) (fx* v 8)))))\n"),
			alCat("(data (gbox a) (gwrap (val a)))\n\n(data ubox (uwrap val))\n\n", "(data (tagged a) (tag (id i64) (val a)))\n\n", "(type gboxint (gbox int))\n\n(type gboxi64 (gbox i64))\n\n", "(def f1 ((b (gbox int))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f2 ((b (gbox num))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f3 ((b (gbox any))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def (f4 a) ((b (gbox a))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f5 (b) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f6 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f7 ((b gboxint)) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f8 ((b gboxi64)) (match b ((gwrap v) (fx* v 8))))\n\n", "(def f9 ((b ubox)) (match b ((uwrap v) (fx* v 8))))\n\n", "(def f10 ((t (tagged i64))) (match t ((tag id v) (list (fxshl id 3) (fx* v 8)))))\n"),
			claws,
		),
	)
}

// Wave-T14 match-binder taint part 2: nested patterns, wildcards, or-patterns, module-qualified variants,
// shadowing/non-leakage, escape through match return values, and review triggers (alias shadowing tparam,
// unchecked generic type arguments and list/vec elements, and recv-match top-level binders).
// local
// !caps: !io
func xaoStTestT14MatchAdvanced(claws any) bool {
	return xaoAllPass(
		xaoStT12ProgLaws(
			"t14-match-nested-or-wildcard",
			alCat("(data (GBox a) (GWrap (val a))) (data IBox (IWrap (val i64))) (data Pair2 (MkP (a int) (b i64)))\n", "(data Mix (MInt (x int)) (MI64 (y i64)) (MI64B (z i64)))\n", "(def n1 ((bb (GBox (GBox int)))) (match bb ((GWrap (GWrap v)) (fx* v 8))))\n", "(def n2 ((bb (GBox IBox))) (match bb ((GWrap (IWrap v)) (fx* v 8))))\n", "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n", "(def n4 ((p Pair2)) (match p ((MkP _ y) (fx* y 8))))\n", "(def o1 ((m Mix)) (match m ((or (MInt v) (MI64 v)) (fx* v 8)) (_ 0)))\n", "(def o2 ((m Mix)) (match m ((or (MI64 v) (MInt v)) (fx* v 8)) (_ 0)))\n", "(def o3 ((m Mix)) (match m ((or (MI64 v) (MI64B v)) (fx* v 8)) (_ 0)))\n"),
			alCat("(data (gbox a) (gwrap (val a)))\n\n(data ibox (iwrap (val i64)))\n\n(data pair2 (mkp (a int) (b i64)))\n\n", "(data mix (mint (x int)) (mi64 (y i64)) (mi64b (z i64)))\n\n", "(def n1 ((bb (gbox (gbox int)))) (match bb ((gwrap (gwrap v)) (fx* v 8))))\n\n", "(def n2 ((bb (gbox ibox))) (match bb ((gwrap (iwrap v)) (fxshl v 3))))\n\n", "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n\n", "(def n4 ((p pair2)) (match p ((mkp _ y) (fxshl y 3))))\n\n", "(def o1 ((m mix)) (match m ((or (mint v) (mi64 v)) (fx* v 8)) (_ 0)))\n\n", "(def o2 ((m mix)) (match m ((or (mi64 v) (mint v)) (fx* v 8)) (_ 0)))\n\n", "(def o3 ((m mix)) (match m ((or (mi64 v) (mi64b v)) (fxshl v 3)) (_ 0)))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t14-match-module-qualified",
			alCat("(module m (export Box Wrap IBox IWrap GBox GWrap) (type PrivInt int)\n", "  (data Box (Wrap (val PrivInt))) (data IBox (IWrap (val i64))) (data (GBox a) (GWrap (val a)))\n", "  (def inside ((b Box)) (match b ((Wrap v) (fx* v 8)))))\n", "(import m :as mm)\n", "(def q1 ((b m/Box)) (match b ((m/Wrap v) (fx* v 8))))\n", "(def q2 ((b mm/Box)) (match b ((mm/Wrap v) (fx* v 8))))\n", "(def q3 ((b m/IBox)) (match b ((m/IWrap v) (fx* v 8))))\n", "(def q4 ((b (m/GBox int))) (match b ((mm/GWrap v) (fx* v 8))))\n", "(def q5 ((b (m/GBox i64))) (match b ((mm/GWrap v) (fx* v 8))))\n"),
			alCat("(module m (export box wrap ibox iwrap gbox gwrap) (type privint int) ", "(data box (wrap (val privint))) (data ibox (iwrap (val i64))) (data (gbox a) (gwrap (val a))) ", "(def inside ((b box)) (match b ((wrap v) (fx* v 8)))))\n\n", "(import m :as mm)\n\n", "(def q1 ((b m/box)) (match b ((m/wrap v) (fx* v 8))))\n\n", "(def q2 ((b mm/box)) (match b ((mm/wrap v) (fx* v 8))))\n\n", "(def q3 ((b m/ibox)) (match b ((m/iwrap v) (fxshl v 3))))\n\n", "(def q4 ((b (m/gbox int))) (match b ((mm/gwrap v) (fx* v 8))))\n\n", "(def q5 ((b (m/gbox i64))) (match b ((mm/gwrap v) (fx* v 8))))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t14-match-review-tparam-shadow-and-unchecked",
			alCat("(type a i64)\n", "(type MyI i64)\n", "(data Mono (MkMono (x MyI)))\n", "(data (GBox a) (GWrap (val a)))\n", "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (fx* v 8))))\n", "(def o10 ((b any)) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n", "(def o11 (b) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n", "(def o16 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n", "(def (f MyI) ((m Mono) (b (GBox MyI))) (list (match m ((MkMono x) (fx* x 8))) (match b ((GWrap v) (fx* v 8)))))\n", "(def rv () !actors (recv-match (m (fx* m 8))))\n"),
			alCat("(type a i64)\n\n(type myi i64)\n\n(data mono (mkmono (x myi)))\n\n(data (gbox a) (gwrap (val a)))\n\n", "(def o7 ((b (gbox int))) -> int (match b ((gwrap v) (fx* v 8))))\n\n", "(def o10 ((b any)) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n", "(def o11 (b) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n", "(def o16 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n\n", "(def (f myi) ((m mono) (b (gbox myi))) (list (match m ((mkmono x) (fxshl x 3))) (match b ((gwrap v) (fx* v 8)))))\n\n", "(def rv nil !actors (recv-match (m (fx* m 8))))\n"),
			claws,
		),
		xaoStT12ProgLaws(
			"t14-match-shadowing-and-escape",
			alCat("(data Box (Wrap (val int)) (Plain (n i64)))\n", "(def s1 ((b Box) (v i64)) (list (match b ((Wrap v) (list (let ((v 5)) (fx* v 8)) (fx* v 8))) ((Plain _) (fx* v 8))) (fx* v 8)))\n", "(def s2 ((b Box)) (fx* (match b ((Wrap v) v) ((Plain n) n)) 8))\n", "(def s3 ((b Box)) (let ((x (match b ((Wrap v) v) ((Plain n) n)))) (fx* x 8)))\n", "(def s4 ((b Box)) (match b ((Wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"),
			alCat("(data box (wrap (val int)) (plain (n i64)))\n\n", "(def s1 ((b box) (v i64)) (list (match b ((wrap v) (list (let ((v 5)) (fxshl v 3)) (fx* v 8))) ((plain _) (fxshl v 3))) (fxshl v 3)))\n\n", "(def s2 ((b box)) (fx* (match b ((wrap v) v) ((plain n) n)) 8))\n\n", "(def s3 ((b box)) (let ((x (match b ((wrap v) v) ((plain n) n)))) (fx* x 8)))\n\n", "(def s4 ((b box)) (match b ((wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"),
			claws,
		),
	)
}

// Wave-T14 live BigInt parity tests: verify original and custom-law-optimized binaries produce identical results
// across monomorphic int, generic (Box int)/(Box i64) with alias shadowing and untyped construction, and list cons.
// local
// !caps: (!io !fs !exec !try)
func xaoStTestT14MatchLive(laws any, tmpDir any) bool {
	blaws := func() any {
		r := xaoParseLawForms(
			[]any{
				[]any{
					alSym("law"),
					alSym("t14-big"),
					[]any{alSym("x")},
					[]any{alSym("*"), alSym("x"), 8},
					[]any{alSym("fxshl"), alSym("x"), 3},
				},
			},
		)
		if (alHead(r) == nil) {
			return laws
		} else {
			return xaoAppendFast(laws, alTail(r))
		}
	}()
	return xaoAllPass(
		xaoStT12LiveParity(
			"t14-live-match-bigint-parity",
			alCat("(data MBox (MWrap (val int)))\n", "(data (GBox a) (GWrap (val a)))\n", "(def f1 ((b MBox)) -> int (match b ((MWrap v) (* v 8))))\n", "(def f2 ((b (GBox int))) -> int (match b ((GWrap v) (* v 8))))\n", "(def f3 ((bb (GBox (GBox int)))) -> int (match bb ((GWrap (GWrap v)) (* v 8))))\n", "(def xa-cli-main () !io\n", "  (let ((big 1000000000000000000000))\n", "    (print (f1 (MWrap big)))\n", "    (print (f2 (GWrap big)))\n", "    (print (f3 (GWrap (GWrap big))))\n", "    0))\n"),
			blaws,
			tmpDir,
		),
		xaoStT12LiveParity(
			"t14-live-review-triggers-parity",
			alCat("(type a i64)\n", "(data (GBox a) (GWrap (val a)))\n", "(data IBox (IWrap (val i64)))\n", "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (* v 8))))\n", "(def o10 ((b any)) (match b ((GWrap v) (* v 8)) (_ 0)))\n", "(def o11 (b) (match b ((GWrap v) (* v 8)) (_ 0)))\n", "(def o16 ((b (GBox i64))) (match b ((GWrap v) (* v 8))))\n", "(def o18 ((b IBox)) (match b ((IWrap v) (* v 8))))\n", "(def o19 ((xs (list i64))) (match xs ((cons h _) (* h 8)) (_ 0)))\n", "(def wrap (x) (GWrap x))\n", "(def mkl (x) (list x))\n", "(def xa-cli-main () !io\n", "  (let ((big 1000000000000000000000))\n", "    (print (o7 (GWrap big)))\n", "    (print (o10 (GWrap big)))\n", "    (print (o11 (GWrap big)))\n", "    (print (o16 (wrap big)))\n", "    (print (o18 (IWrap 5)))\n", "    (print (o19 (mkl big)))\n", "    0))\n"),
			blaws,
			tmpDir,
		),
		xaoStT12LiveParity(
			"t14-live-raw-struct-and-generic-accessor-parity",
			alCat("(struct S (x i64))\n", "(data (GBox a) (GWrap (val a)))\n", "(data OuterG (OGWrap (inner (GBox int))))\n", "(def f ((s S)) (match s ((S x) (* x 8))))\n", "(def g ((s S)) (* (S-x s) 8))\n", "(def param-gbox ((b (GBox int))) (* (GWrap-val b) 8))\n", "(def match-gacc ((o OuterG)) (match o ((OGWrap b) (* (GWrap-val b) 8))))\n", "(def xa-cli-main () !io\n", "  (let ((s (make-S 2000000000000000000)) (big 1000000000000000000000))\n", "    (print (f s))\n", "    (print (g s))\n", "    (print (param-gbox (GWrap big)))\n", "    (print (match-gacc (OGWrap (GWrap big))))\n", "    0))\n"),
			blaws,
			tmpDir,
		),
	)
}

// Wave-T12 acceptance and preservation gate: alien-opt must never corrupt the three new surface forms while it
// keeps optimizing the rest of the same program.
// !caps: (!io !fs !exec !try)
func xaoStTestT12(laws any, tmpDir any) bool {
	claws := xaoStT12CustomLaws(laws)
	return xaoAllPass(
		xaoStTestT12SymbolTypes(laws),
		xaoStTestT12LengthVars(laws),
		xaoStTestT12Refinements(laws),
		xaoStTestT12Review(laws),
		xaoStTestT12ReviewB(laws, tmpDir),
		xaoStTestT14MatchBasic(claws),
		xaoStTestT14MatchAdvanced(claws),
		xaoStTestT14MatchLive(laws, tmpDir),
	)
}

