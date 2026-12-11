// [Alien pure view (go) | 6 fns, 0 structs | 4 effectful]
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Build a depth-9 nested linear length expression `(+ 1 (+ 1 ...))` to verify the depth-8 parse budget.
// local
func xaoStT21DeepLen(d int64) any {
	if (d <= 0) {
		return alSym("n")
	} else {
		return []any{alSym("+"), 1, xaoStT21DeepLen(alWrap((d - 1)))}
	}
}

// Build a 9-variable map `v1..v9` to verify the 8-distinct-variable length budget.
// local
func xaoStT21NineTpset() any {
	return alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, "v1", true), "v2", true), "v3", true), "v4", true), "v5", true), "v6", true), "v7", true), "v8", true), "v9", true)
}

// Verify linear length grammar acceptance across all six families, `!`/`&`, `(? ...)`, `fn`, and return splitting.
// local
// !caps: !io
func xaoStT21LenGrammarOk() bool {
	tp := alPut(alPut(map[any]any{}, "m", true), "n", true)
	tp9 := xaoStT21NineTpset()
	okPos := xaoProperListAllP(
		[]any{
			[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}},
			[]any{alSym("!vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}},
			[]any{alSym("&vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}},
			[]any{alSym("i64-vec"), []any{alSym("+"), alSym("m"), 1}},
			[]any{alSym("!i64-vec"), []any{alSym("-"), alSym("m"), 1}},
			[]any{alSym("&i64-vec"), []any{alSym("*"), 2, alSym("n")}},
			[]any{alSym("f64-vec"), []any{alSym("*"), alSym("n"), 3}},
			[]any{alSym("!f64-vec"), []any{alSym("+"), 1, []any{alSym("*"), 2, alSym("n")}}},
			[]any{alSym("&f64-vec"), []any{alSym("-"), []any{alSym("+"), alSym("m"), alSym("n")}, 1}},
			[]any{alSym("f32-vec"), []any{alSym("+"), alSym("m"), alSym("n"), 1, 2, 3, 4, 5, 6}},
			[]any{alSym("!f32-vec"), []any{alSym("*"), 0, alSym("n")}},
			[]any{alSym("&f32-vec"), []any{alSym("*"), 1048576, alSym("n")}},
			[]any{alSym("i32-vec"), []any{alSym("-"), []any{alSym("+"), 1048576, alSym("n")}, 1048576}},
			[]any{alSym("!i32-vec"), []any{alSym("+"), alSym("m"), alSym("n")}},
			[]any{alSym("&i32-vec"), []any{alSym("-"), alSym("m"), alSym("n")}},
			[]any{
				alSym("u8-vec"),
				[]any{alSym("+"), []any{alSym("*"), 2, alSym("m")}, []any{alSym("*"), 3, alSym("n")}},
			},
			[]any{alSym("!u8-vec"), []any{alSym("+"), 1, alSym("n")}},
			[]any{alSym("&u8-vec"), []any{alSym("+"), alSym("m"), 0}},
			[]any{alSym("?"), []any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}}},
			[]any{alSym("?"), []any{alSym("f64-vec"), []any{alSym("-"), alSym("n"), 1}}},
			[]any{
				alSym("fn"),
				[]any{
					[]any{alSym("vec"), alSym("i64"), alSym("m")},
					[]any{alSym("vec"), alSym("i64"), alSym("n")},
				},
				[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}},
			},
			[]any{
				alSym("record"),
				[]any{alSym(":v"), []any{alSym("vec"), alSym("i64"), alSym("n")}},
				[]any{alSym(":w"), []any{alSym("f64-vec"), 4}},
			},
		},
		func(ty any) any {
			return xaoTypeExprPWith(ty, tp, nil)
		},
	)
	ok8v := xaoTypeExprPWith(
		[]any{
			alSym("vec"),
			alSym("i64"),
			[]any{
				alSym("+"),
				alSym("v1"),
				alSym("v2"),
				alSym("v3"),
				alSym("v4"),
				alSym("v5"),
				alSym("v6"),
				alSym("v7"),
				alSym("v8"),
			},
		},
		tp9,
		nil,
	)
	ok9term := xaoTypeExprPWith(
		[]any{
			alSym("vec"),
			alSym("i64"),
			[]any{
				alSym("+"),
				1,
				[]any{
					alSym("+"),
					alSym("v1"),
					alSym("v2"),
					alSym("v3"),
					alSym("v4"),
					alSym("v5"),
					alSym("v6"),
					alSym("v7"),
					alSym("v8"),
				},
			},
		},
		tp9,
		nil,
	)
	okRetNosplit := (alEqual(xaoSplitRetRefinementWith(
			[]any{alSym("f64-vec"), []any{alSym("+"), alSym("m"), alSym("n")}},
			tp,
		), alCons([]any{alSym("f64-vec"), []any{alSym("+"), alSym("m"), alSym("n")}}, nil)) &&
		alEqual(xaoSplitRetRefinementWith([]any{alSym("!i64-vec"), []any{alSym("-"), alSym("n"), 1}}, tp), alCons([]any{alSym("!i64-vec"), []any{alSym("-"), alSym("n"), 1}}, nil)) &&
		alEqual(xaoSplitRetRefinementWith(
			[]any{
				[]any{alSym("f64-vec"), []any{alSym("+"), alSym("m"), alSym("n")}},
				[]any{alSym(">"), []any{alSym("f64-vec-len"), alSym("result")}, 0},
			},
			tp,
		), alCons([]any{alSym("f64-vec"), []any{alSym("+"), alSym("m"), alSym("n")}}, []any{alSym(">"), []any{alSym("f64-vec-len"), alSym("result")}, 0})))
	return xaoStReport(
		"t21c-len-grammar-accept",
		alAnd(
			okPos,
			func() any {
				return alAnd(ok8v, func() any { return alAnd(ok9term, func() any { return okRetNosplit }) })
			},
		),
		"compound linear lengths across six families, !/&, (? ...), fn, 8 vars, 9-term sum, and return split",
	)
}

// Verify linear length grammar rejections: C1 negative const, C2 nonlinear, C7 budgets/overflow, C8 ops, C9 record field.
// local
// !caps: !io
func xaoStT21LenGrammarRej() bool {
	tp := alPut(alPut(map[any]any{}, "m", true), "n", true)
	tp9 := xaoStT21NineTpset()
	okNeg := xaoProperListAllP(
		[]any{
			[]any{alSym("vec"), alSym("i64"), []any{alSym("-"), 2, 5}},
			[]any{alSym("f64-vec"), []any{alSym("-"), 0, 1}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("*"), alSym("m"), alSym("n")}},
			[]any{
				alSym("f64-vec"),
				[]any{alSym("*"), []any{alSym("+"), alSym("m"), 1}, []any{alSym("+"), alSym("n"), 1}},
			},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("/"), alSym("n"), 2}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("mod"), alSym("n"), 2}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("n")}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), 1, 2, 3, 4, 5, 6, 7, 8, 9}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("-"), alSym("n")}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("-"), alSym("m"), alSym("n"), 1}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("*"), -1, alSym("n")}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("*"), 1048577, alSym("n")}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("*"), 1048576, []any{alSym("*"), 2, alSym("n")}}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), 1048576, 1}},
			[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("k")}},
			[]any{alSym("vec"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
			[]any{alSym("list"), []any{alSym("i64-vec"), []any{alSym("+"), alSym("m"), alSym("n")}}},
			[]any{
				alSym("record"),
				[]any{alSym(":v"), []any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}}},
			},
			[]any{alSym("vec"), alSym("i64"), xaoStT21DeepLen(9)},
		},
		func(ty any) any {
			return (xaoTypeExprPWith(ty, tp, true) == nil)
		},
	)
	ok9v := (xaoTypeExprPWith(
		[]any{
			alSym("vec"),
			alSym("i64"),
			[]any{
				alSym("+"),
				alSym("v1"),
				[]any{
					alSym("+"),
					alSym("v2"),
					alSym("v3"),
					alSym("v4"),
					alSym("v5"),
					alSym("v6"),
					alSym("v7"),
					alSym("v8"),
					alSym("v9"),
				},
			},
		},
		tp9,
		true,
	) == nil)
	return xaoStReport(
		"t21c-len-grammar-reject",
		alAnd(okNeg, func() any { return ok9v }),
		"C1 negative const, C2 nonlinear, C7 budgets/canon overflow, C8 ops, C9 record field, role clash rejected",
	)
}

// Verify the six Pillar C builtins are pure and allocating (never total, never int/fix, never dropped, shadowing respected).
// local
// !caps: !io
func xaoStT21BuiltinsAndGuards(laws any) bool {
	biOps := []any{
		alSym("vec-append"),
		alSym("vec-push"),
		alSym("vec-sub"),
		alSym("vec-take"),
		alSym("vec-drop"),
		alSym("vec-tail"),
	}
	okPure := xaoProperListAllP(
		biOps,
		func(op any) any {
			return xaoPureOpP(op)
		},
	)
	okNontotal := ((xaoTotalExprP(
			[]any{alSym("vec-append"), alSym("a"), alSym("b")},
			alPut(alPut(map[any]any{}, alSym("a"), true), alSym("b"), true),
			map[any]any{},
		) == nil) &&
		(xaoTotalExprP(
			[]any{alSym("vec-push"), alSym("v"), 1},
			alPut(map[any]any{}, alSym("v"), true),
			map[any]any{},
		) == nil) &&
		(xaoTotalExprP(
			[]any{alSym("vec-sub"), alSym("v"), 0, 1},
			alPut(map[any]any{}, alSym("v"), true),
			map[any]any{},
		) == nil) &&
		(xaoTotalExprP(
			[]any{alSym("vec-take"), alSym("v"), 1},
			alPut(map[any]any{}, alSym("v"), true),
			map[any]any{},
		) == nil) &&
		(xaoTotalExprP(
			[]any{alSym("vec-drop"), alSym("v"), 1},
			alPut(map[any]any{}, alSym("v"), true),
			map[any]any{},
		) == nil) &&
		(xaoTotalExprP(
			[]any{alSym("vec-tail"), alSym("v")},
			alPut(map[any]any{}, alSym("v"), true),
			map[any]any{},
		) == nil) &&
		(xaoIntResultP([]any{alSym("vec-push"), alSym("v"), 1}, map[any]any{}, map[any]any{}) == nil) &&
		(xaoFixResultP([]any{alSym("vec-tail"), alSym("v")}, map[any]any{}, map[any]any{}) == nil))
	okShadow := alAnd(
		xaoPureExprP([]any{alSym("vec-append"), alSym("a"), alSym("b")}),
		func() any {
			return ((xaoPureExprShP(
					[]any{alSym("vec-append"), alSym("a"), alSym("b")},
					alPut(map[any]any{}, alSym("vec-append"), true),
					nil,
				) == nil) &&
				(xaoPureExprShP(
					[]any{alSym("vec-push"), alSym("v"), alSym("x")},
					alPut(map[any]any{}, alSym("vec-push"), true),
					nil,
				) == nil) &&
				(xaoPureExprShP(
					[]any{alSym("vec-sub"), alSym("v"), 0, 1},
					alPut(map[any]any{}, alSym("vec-sub"), true),
					nil,
				) == nil) &&
				(xaoPureExprShP(
					[]any{alSym("vec-take"), alSym("v"), 1},
					alPut(map[any]any{}, alSym("vec-take"), true),
					nil,
				) == nil) &&
				(xaoPureExprShP(
					[]any{alSym("vec-drop"), alSym("v"), 1},
					alPut(map[any]any{}, alSym("vec-drop"), true),
					nil,
				) == nil) &&
				(xaoPureExprShP(
					[]any{alSym("vec-tail"), alSym("v")},
					alPut(map[any]any{}, alSym("vec-tail"), true),
					nil,
				) == nil))
		},
	)
	return xaoAllPass(
		xaoStReport(
			"t21c-builtins-pure-nontotal-shadow",
			alAnd(okPure, func() any { return alAnd(okNontotal, func() any { return okShadow }) }),
			"six builtins are pure, non-total, non-int, and respect lexical shadowing",
		),
		xaoStCheckProg(
			"t21c-no-drop-partial-and-guards-preserved",
			alCat("(def (f m n) ((a (vec i64 m)) (b (vec i64 n)) (k i64)) -> (vec i64 (+ m n))\n", "  (let ((_dead (car (cons 1 (vec-tail a)))))\n", "    (if (fx>= k 0) (vec-append a (vec-sub b (fx+ 0 0) (len b))) (vec-append a b))))\n", "(def (g n) ((v (f64-vec n)) (x i64)) -> (f64-vec (+ n 1))\n", "  (vec-push v (fx+ x 0)))\n", "(def keep-guard ((a (vec i64)) (b (vec i64))) -> (vec i64)\n", "  (if (fx= (len a) (len b)) (vec-append a b) (vec-append a b)))\n", "(def keep-nonint ((v (vec i64))) -> i64\n", "  (let ((x (vec-push v 1))) (fx+ x 0)))\n", "(def (clash n) ((a (vec n (+ n 1)))) -> i64 (fx+ 1 2))\n", "(def (bad-rec m n) ((r (record (:v (vec i64 (+ m n)))))) -> i64 (fx+ 1 2))\n"),
			[]any{
				[]any{
					alSym("def"),
					[]any{alSym("f"), alSym("m"), alSym("n")},
					[]any{
						[]any{alSym("a"), []any{alSym("vec"), alSym("i64"), alSym("m")}},
						[]any{alSym("b"), []any{alSym("vec"), alSym("i64"), alSym("n")}},
						[]any{alSym("k"), alSym("i64")},
					},
					alSym("->"),
					[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("_dead"),
								[]any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("vec-tail"), alSym("a")}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("fx>="), alSym("k"), 0},
							[]any{
								alSym("vec-append"),
								alSym("a"),
								[]any{alSym("vec-sub"), alSym("b"), 0, []any{alSym("len"), alSym("b")}},
							},
							[]any{alSym("vec-append"), alSym("a"), alSym("b")},
						},
					},
				},
				[]any{
					alSym("def"),
					[]any{alSym("g"), alSym("n")},
					[]any{[]any{alSym("v"), []any{alSym("f64-vec"), alSym("n")}}, []any{alSym("x"), alSym("i64")}},
					alSym("->"),
					[]any{alSym("f64-vec"), []any{alSym("+"), alSym("n"), 1}},
					[]any{alSym("vec-push"), alSym("v"), alSym("x")},
				},
				[]any{
					alSym("def"),
					alSym("keep-guard"),
					[]any{
						[]any{alSym("a"), []any{alSym("vec"), alSym("i64")}},
						[]any{alSym("b"), []any{alSym("vec"), alSym("i64")}},
					},
					alSym("->"),
					[]any{alSym("vec"), alSym("i64")},
					[]any{
						alSym("if"),
						[]any{alSym("fx="), []any{alSym("len"), alSym("a")}, []any{alSym("len"), alSym("b")}},
						[]any{alSym("vec-append"), alSym("a"), alSym("b")},
						[]any{alSym("vec-append"), alSym("a"), alSym("b")},
					},
				},
				[]any{
					alSym("def"),
					alSym("keep-nonint"),
					[]any{[]any{alSym("v"), []any{alSym("vec"), alSym("i64")}}},
					alSym("->"),
					alSym("i64"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("x"), []any{alSym("vec-push"), alSym("v"), 1}}},
						[]any{alSym("fx+"), alSym("x"), 0},
					},
				},
				[]any{
					alSym("def"),
					[]any{alSym("clash"), alSym("n")},
					[]any{[]any{alSym("a"), []any{alSym("vec"), alSym("n"), []any{alSym("+"), alSym("n"), 1}}}},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
				[]any{
					alSym("def"),
					[]any{alSym("bad-rec"), alSym("m"), alSym("n")},
					[]any{
						[]any{
							alSym("r"),
							[]any{
								alSym("record"),
								[]any{alSym(":v"), []any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("m"), alSym("n")}}},
							},
						},
					},
					alSym("->"),
					alSym("i64"),
					[]any{alSym("fx+"), 1, 2},
				},
			},
			laws,
		),
		xaoStCheckProg(
			"t21c-shadowed-builtin-opaque",
			alCat("(def vec-push (v x) !io (print x) v)\n", "(def caller ((v (vec i64)) (x i64)) -> (vec i64) !io\n", "  (if (fx= x 0) (vec-push v (fx+ x 0)) (vec-push v x)))\n", "(def local-shadow ((v (vec i64)) (x i64)) -> i64\n", "  (let ((vec-tail (lambda (u) (fx+ 1 2)))) (car (cons (fx+ x 0) (funcall vec-tail v)))))\n"),
			[]any{
				[]any{
					alSym("def"),
					alSym("vec-push"),
					[]any{alSym("v"), alSym("x")},
					alSym("!io"),
					[]any{alSym("print"), alSym("x")},
					alSym("v"),
				},
				[]any{
					alSym("def"),
					alSym("caller"),
					[]any{[]any{alSym("v"), []any{alSym("vec"), alSym("i64")}}, []any{alSym("x"), alSym("i64")}},
					alSym("->"),
					[]any{alSym("vec"), alSym("i64")},
					alSym("!io"),
					[]any{
						alSym("if"),
						[]any{alSym("fx="), alSym("x"), 0},
						[]any{alSym("vec-push"), alSym("v"), alSym("x")},
						[]any{alSym("vec-push"), alSym("v"), alSym("x")},
					},
				},
				[]any{
					alSym("def"),
					alSym("local-shadow"),
					[]any{[]any{alSym("v"), []any{alSym("vec"), alSym("i64")}}, []any{alSym("x"), alSym("i64")}},
					alSym("->"),
					alSym("i64"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("vec-tail"), []any{alSym("lambda"), []any{alSym("u")}, 3}}},
						[]any{
							alSym("car"),
							[]any{alSym("cons"), alSym("x"), []any{alSym("funcall"), alSym("vec-tail"), alSym("v")}},
						},
					},
				},
			},
			laws,
		),
	)
}

// Run all Wave-T21 Pillar C optimizer self-tests.
// !caps: !io
func xaoStTestT21(laws any) bool {
	return xaoAllPass(xaoStT21LenGrammarOk(), xaoStT21LenGrammarRej(), xaoStT21BuiltinsAndGuards(laws))
}

