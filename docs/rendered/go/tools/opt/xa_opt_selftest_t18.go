// [Alien pure view (go) | 7 fns, 0 structs | 7 effectful]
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Verifies `xao-collect-match-subpat-vars` on type patterns and record patterns (puns, subpats, defaults, keys).
// local
// !caps: !io
func xaoStT18Binders() bool {
	v1 := xaoCollectMatchSubpatVars([]any{alSym(":"), alSym("x"), alSym("i64")}, nil)
	v2 := xaoCollectMatchSubpatVars(
		[]any{alSym(":"), alSym("x"), []any{alSym("or"), alSym("i64"), alSym("str")}},
		nil,
	)
	v3 := xaoCollectMatchSubpatVars(
		[]any{
			alSym("record"),
			[]any{alSym(":host")},
			[]any{alSym(":port"), alSym("p")},
			[]any{alSym(":timeout"), alSym(":opt"), alSym("tmo"), []any{alSym("+"), alSym("a"), 1}},
			alSym("&open"),
		},
		nil,
	)
	v4 := xaoCollectMatchSubpatVars(
		[]any{
			alSym("record"),
			[]any{alSym(":_")},
			[]any{alSym(":t")},
			[]any{alSym(":nil")},
			[]any{alSym(":a"), alSym(":opt"), alSym("_"), []any{alSym("+"), alSym("b"), 1}},
		},
		nil,
	)
	v5 := xaoCollectMatchSubpatVars(
		[]any{
			alSym("record"),
			[]any{alSym(":a"), []any{alSym(":"), alSym("x"), alSym("i64")}},
			[]any{alSym(":b"), alSym(":opt"), []any{alSym("cons"), alSym("y"), alSym("z")}},
		},
		nil,
	)
	return xaoStReport(
		"t18-pattern-binder-collection",
		(alEqual(v1, []any{alSym("x")}) &&
			alEqual(v2, []any{alSym("x")}) &&
			(!(member(alSym("host"), v3) == nil)) &&
			(!(member(alSym("p"), v3) == nil)) &&
			(!(member(alSym("tmo"), v3) == nil)) &&
			(alLen(v3) == 3) &&
			(v4 == nil) &&
			(!(member(alSym("x"), v5) == nil)) &&
			(!(member(alSym("y"), v5) == nil)) &&
			(!(member(alSym("z"), v5) == nil)) &&
			(alLen(v5) == 3)),
		"(: p T) collects only p; record collects puns, subpats, and default binders only",
	)
}

// Verifies reserved-name and ->> bad-head parity for if-some/when-some/if-match/when-match and default ->> checks.
// local
// !caps: !io
func xaoStT18ReservedAndThread() bool {
	return xaoStReport(
		"t18-reserved-and-thread-heads",
		alAnd(
			xaoMacroReservedP(alSym("if-some")),
			func() any {
				return alAnd(
					xaoMacroReservedP(alSym("when-some")),
					func() any {
						return alAnd(
							xaoMacroReservedP(alSym("if-match")),
							func() any {
								return alAnd(
									xaoMacroReservedP(alSym("when-match")),
									func() any {
										return alAnd(
											xaoThreadBadHeadP("if-some"),
											func() any {
												return alAnd(
													xaoThreadBadHeadP("when-some"),
													func() any {
														return alAnd(
															xaoThreadBadHeadP("if-match"),
															func() any {
																return alAnd(
																	xaoThreadBadHeadP("when-match"),
																	func() any {
																		return alAnd(
																			(alHead(xaoParseProgram("(def f () (->> 1 (if-some (x 2))))")) == nil),
																			func() any {
																				return alAnd(
																					(alHead(xaoParseProgram("(def f () (->> 1 (when-match _ 2)))")) == nil),
																					func() any {
																						return alAnd(
																							(alHead(xaoParseProgram("(def f (v) (match v ((record (:a :opt x (->>))) x)))")) == nil),
																							func() any {
																								return alHead(xaoParseProgram("(def f (v) (match v ((record (:a :opt x (->> 1 inc))) x)))"))
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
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
		"if-some/when-some/if-match/when-match reserved and bad ->> heads; defaults checked for ->>",
	)
}

// Verifies purity tracking of record defaults and the four binding forms (with exact binder scoping).
// local
// !caps: !io
func xaoStT18Purity() bool {
	return xaoStReport(
		"t18-purity-defaults-and-binding-forms",
		alAnd(
			xaoPureExprP(
				[]any{
					alSym("match"),
					alSym("v"),
					[]any{
						[]any{
							alSym("record"),
							[]any{alSym(":a"), alSym("x")},
							[]any{alSym(":b"), alSym(":opt"), alSym("y"), []any{alSym("+"), 1, 2}},
						},
						[]any{alSym("+"), alSym("x"), alSym("y")},
					},
				},
			),
			func() any {
				return alAnd(
					(xaoPureExprP(
						[]any{
							alSym("match"),
							alSym("v"),
							[]any{
								[]any{
									alSym("record"),
									[]any{alSym(":a"), alSym("x")},
									[]any{alSym(":b"), alSym(":opt"), alSym("y"), []any{alSym("print"), 1}},
								},
								[]any{alSym("+"), alSym("x"), alSym("y")},
							},
						},
					) == nil),
					func() any {
						return alAnd(
							xaoPureExprP(
								[]any{
									alSym("if-some"),
									[]any{[]any{alSym("x"), 1}, []any{alSym("y"), []any{alSym("+"), alSym("x"), 2}}},
									[]any{alSym("+"), alSym("x"), alSym("y")},
									0,
								},
							),
							func() any {
								return alAnd(
									(xaoPureExprP(
										[]any{
											alSym("if-some"),
											[]any{[]any{alSym("x"), 1}, []any{alSym("y"), []any{alSym("print"), alSym("x")}}},
											[]any{alSym("+"), alSym("x"), alSym("y")},
											0,
										},
									) == nil),
									func() any {
										return alAnd(
											(xaoPureExprP([]any{alSym("if-some"), []any{alSym("x"), 1}, alSym("x"), []any{alSym("print"), 0}}) == nil),
											func() any {
												return alAnd(
													xaoPureExprP([]any{alSym("when-some"), []any{alSym("x"), 1}, []any{alSym("+"), alSym("x"), 2}}),
													func() any {
														return alAnd(
															xaoPureExprP(
																[]any{
																	alSym("if-match"),
																	[]any{
																		alSym("record"),
																		[]any{alSym(":a"), alSym("x")},
																		[]any{alSym(":b"), alSym(":opt"), alSym("y"), []any{alSym("+"), 1, 2}},
																	},
																	alSym("v"),
																	[]any{alSym("+"), alSym("x"), alSym("y")},
																	0,
																},
															),
															func() any {
																return alAnd(
																	(xaoPureExprP(
																		[]any{
																			alSym("if-match"),
																			[]any{
																				alSym("record"),
																				[]any{alSym(":a"), alSym("x")},
																				[]any{alSym(":b"), alSym(":opt"), alSym("y"), []any{alSym("print"), 1}},
																			},
																			alSym("v"),
																			[]any{alSym("+"), alSym("x"), alSym("y")},
																			0,
																		},
																	) == nil),
																	func() any {
																		return xaoPureExprP(
																			[]any{
																				alSym("when-match"),
																				[]any{alSym(":"), alSym("x"), alSym("i64")},
																				alSym("v"),
																				[]any{alSym("+"), alSym("x"), 1},
																			},
																		)
																	},
																)
															},
														)
													},
												)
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
		"record defaults and if-some/when-some/if-match/when-match purity classification",
	)
}

// Verifies optimizations never rewrite inside a type of (: p T) or a record key, never rewrite a
// variable/builtin shadowed by a record pun or pattern binder, and DO rewrite defaults in enclosing scope.
// local
// !caps: (!io !fs-ro !try)
func xaoStT18PatternRewrites(laws any) bool {
	return xaoAllPass(
		xaoStT15Chk(
			"t18-no-rewrite-in-type-or-key",
			alCat("(type Pos (i64 it (> it (fx+ 0 0))))\n", "(def f ((v any) (n i64)) -> i64 (match v ((: x (i64 it (> it (fx+ 1 0)))) (fx+ n 0)) ((record (:a x)) (fx+ n 0)) (_ 0)))\n"),
			[]any{
				"(: x (i64 it (> it (fx+ 1 0))))",
				"(record (:a x))",
				"((: x (i64 it (> it (fx+ 1 0)))) n)",
				"((record (:a x)) n)",
			},
			[]any{"(fx+ n 0)"},
			1,
			laws,
		),
		xaoStT15Chk(
			"t18-type-name-does-not-shadow-body",
			"(def f ((i64 i64) v) -> i64 (match v ((: x i64) (fx+ i64 0)) (_ 0)))\n",
			[]any{"((: x i64) i64)"},
			[]any{"(fx+ i64 0)"},
			1,
			laws,
		),
		xaoStT15Chk(
			"t18-pun-shadows-builtin-and-litget",
			alCat("(def f ((x i64) v) (match v ((record (:fx+)) (fx+ x 0)) ((record (:get)) (get (map ':a 1) ':a)) (_ 0)))\n", xaoStT15Sib()),
			[]any{
				"((record (:fx+)) (fx+ x 0))",
				"((record (:get)) (get (map ':a 1) ':a))",
				"(def sib ((x i64)) -> i64 7)",
			},
			nil,
			1,
			laws,
		),
		xaoStT15Chk(
			"t18-default-rewritten-in-enclosing-scope-body-shadowed",
			"(def f ((x i64) v) (match v ((record (:a :opt x (fx+ x 0))) (fx* x 8)) ((record (:x)) (fx* x 8)) (_ 0)))\n",
			[]any{"((record (:a :opt x x)) (fx* x 8))", "((record (:x)) (fx* x 8))"},
			[]any{"(fx+ x 0)"},
			1,
			laws,
		),
		xaoStT15Chk(
			"t18-nested-default-rewritten-and-taint-safe",
			"(def g ((x i64) (bi int) v) (match v ((record (:k (record (:m :opt m (fx+ x 0)))) (:q :opt q (fx* bi 8))) (list m q)) (_ nil)))\n",
			[]any{"(:m :opt m x)", "(:q :opt q (fx* bi 8))"},
			[]any{"(fx+ x 0)"},
			1,
			laws,
		),
	)
}

// Verifies scoping, shadowing, taint, and optimization for if-some, when-some, if-match, and when-match.
// local
// !caps: (!io !fs-ro !try)
func xaoStT18BindingForms(laws any) bool {
	return xaoAllPass(
		xaoStT15Chk(
			"t18-if-some-sequential-shadow-and-else-scope",
			"(def f ((a i64) b) (if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) (fx+ a 0)))\n",
			[]any{"(if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) a)"},
			nil,
			1,
			laws,
		),
		xaoStT15Chk(
			"t18-if-some-and-when-some-rewrites",
			alCat("(def f1 ((a i64)) (if-some (x (fx+ a 0)) (fx+ a 0) (fx+ a 0)))\n", "(def f2 ((a i64)) (when-some ((x (fx+ a 0)) ((y i64) (fx+ a 0))) (fx+ y 0)))\n"),
			[]any{"(if-some (x a) a a)", "(when-some ((x a) ((y i64) a)) y)"},
			[]any{"(fx+ a 0)", "(fx+ y 0)"},
			2,
			laws,
		),
		xaoStT15Chk(
			"t18-if-match-scoping-and-default-rewrite",
			alCat("(def m1 ((x i64) v) (if-match (record (:a :opt x (fx+ x 0))) v (fx* x 8) (fx+ x 0)))\n", "(def m2 ((x i64) v) (if-match (record (:fx+)) v (fx+ x 0) (fx+ x 0)))\n", "(def m3 ((x i64) v) (when-match (: y i64) (fx+ x 0) (fx+ x 0)))\n"),
			[]any{
				"(if-match (record (:a :opt x x)) v (fx* x 8) x)",
				"(if-match (record (:fx+)) v (fx+ x 0) x)",
				"(when-match (: y i64) x x)",
			},
			nil,
			3,
			laws,
		),
	)
}

// Verifies that the independent congruence verifier accepts legal default rewrites and rejects forged type/key/binder rewrites.
// local
// !caps: !io
func xaoStT18Verifier(laws any) bool {
	lmap := xaoBuildLawMap(laws)
	iv := alPut(map[any]any{}, alSym("x"), alSym("fix"))
	return xaoStReport(
		"t18-pattern-congruence-verifier",
		alAnd(
			xaoT18VstepPat(
				[]any{
					alSym("record"),
					[]any{alSym(":a"), alSym(":opt"), alSym("y"), []any{alSym("fx+"), alSym("x"), 0}},
				},
				[]any{alSym("record"), []any{alSym(":a"), alSym(":opt"), alSym("y"), alSym("x")}},
				alSym("fxadd-zero-r"),
				alSym("fwd"),
				lmap,
				nil,
				map[any]any{},
				iv,
				nil,
			),
			func() any {
				return ((xaoT18VstepPat(
						[]any{alSym(":"), alSym("y"), []any{alSym("fx+"), alSym("x"), 0}},
						[]any{alSym(":"), alSym("y"), alSym("x")},
						alSym("fxadd-zero-r"),
						alSym("fwd"),
						lmap,
						nil,
						map[any]any{},
						iv,
						nil,
					) == nil) &&
					(xaoT18VstepPat(
						[]any{alSym("record"), []any{alSym(":a"), alSym("y")}},
						[]any{alSym("record"), []any{alSym(":b"), alSym("y")}},
						alSym("fxadd-zero-r"),
						alSym("fwd"),
						lmap,
						nil,
						map[any]any{},
						iv,
						nil,
					) == nil) &&
					(xaoT18VstepPat(
						[]any{alSym("record"), []any{alSym(":a"), alSym(":opt"), alSym("y"), alSym("x")}},
						[]any{alSym("record"), []any{alSym(":a"), alSym(":opt"), alSym("z"), alSym("x")}},
						alSym("fxadd-zero-r"),
						alSym("fwd"),
						lmap,
						nil,
						map[any]any{},
						iv,
						nil,
					) == nil))
			},
		),
		"verifier accepts default rewrites and rejects forged type, key, or binder changes",
	)
}

// Wave-T18 Pillar A gate for alien-opt.
// !caps: (!io !fs-ro !try)
func xaoStTestT18(laws any) bool {
	return xaoAllPass(
		xaoStT18Binders(),
		xaoStT18ReservedAndThread(),
		xaoStT18Purity(),
		xaoStT18PatternRewrites(laws),
		xaoStT18BindingForms(laws),
		xaoStT18Verifier(laws),
	)
}

