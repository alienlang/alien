// [Alien pure view (go) | 3 fns, 0 structs | 3 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }

// Check that the optimizer separates type positions, effect arguments and expression positions.
// local
// !caps: !io
func xaoStT18bShapes() bool {
	return xaoStReport(
		"t18b-effect-arguments-and-reservations",
		alAnd(
			xaoFnHdrValidP(
				[]any{
					alSym("lookup"),
					alSym("a"),
					alSym("!e"),
					alSym(":where"),
					[]any{alSym("store"), alSym("a"), alSym("!e")},
				},
			),
			func() any {
				return alAnd(
					xaoFnHdrValidP(
						[]any{
							alSym("lookup"),
							alSym("a"),
							alSym(":where"),
							[]any{alSym("store"), alSym("a"), []any{alSym("!io"), alSym("!fs")}},
						},
					),
					func() any {
						return alAnd(
							(!(alTruthy(xaoFnHdrValidP([]any{alSym("lookup"), alSym("a"), alSym(":where"), []any{alSym("store"), alSym("!io")}})))),
							func() any {
								return alAnd(
									(!(alTruthy(xaoFnHdrValidP(
										[]any{
											alSym("lookup"),
											alSym("a"),
											alSym(":where"),
											[]any{alSym("store"), alSym("a"), alSym("!io"), alSym("b")},
										},
									)))),
									func() any {
										return alAnd(
											xaoOptTraitFormP(
												[]any{
													alSym("trait"),
													[]any{alSym("store"), alSym("s"), alSym("!e")},
													[]any{
														alSym("fetch"),
														[]any{[]any{alSym("x"), alSym("s")}},
														alSym("->"),
														alSym("str"),
														alSym("!e"),
													},
												},
											),
											func() any {
												return alAnd(
													xaoOptParamImplFormP(
														[]any{
															alSym("impl"),
															[]any{alSym("s"), alSym("!e"), alSym(":where"), []any{alSym("store"), alSym("s"), alSym("!e")}},
															[]any{alSym("store"), []any{alSym("cached"), alSym("s")}, alSym("!e")},
														},
													),
													func() any {
														return alAnd(
															xaoOptImplFormP([]any{alSym("impl"), []any{alSym("store"), alSym("db"), []any{alSym("!io"), alSym("!fs")}}}),
															func() any {
																return alAnd(
																	xaoTypeExprPWith(
																		[]any{
																			alSym("dyn"),
																			[]any{alSym("store"), alSym("!io"), []any{alSym("="), []any{alSym("item")}, alSym("i64")}},
																		},
																		nil,
																		true,
																	),
																	func() any {
																		return alAnd(xaoMacroReservedP(alSym("pack-dyn")), func() any { return xaoThreadBadHeadP("pack-dyn") })
																	},
																)
															},
														)
													},
												)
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
		"effectful trait headers, dyn associated bindings, and reserved pack-dyn",
	)
}

// Exercise the ordinary program path: a pack's receiver optimizes, but its spec and impl bodies do not.
// local
// !caps: (!io !fs-ro !try)
func xaoStT18bOpaque(laws any) bool {
	return xaoStT15Chk(
		"t18b-pack-rewrites-only-operand",
		alCat("(trait (store s !e) (fetch ((x s)) -> i64 !e))\n", "(impl (store i64) (def fetch ((x i64)) -> i64 (fx+ 5 6)))\n", "(impl (store str (!io !fs)) (def fetch ((x str)) -> i64 (!io !fs) (fx+ 7 8)))\n", "(impl (a !e :where (store a !e)) (store (list a) !e) (def fetch ((x (list a))) -> i64 !e (fx+ 9 10)))\n", "(def wrapped () -> (dyn store) (pack-dyn (store !pure) (fx+ 1 2)))\n"),
		[]any{
			"(trait (store s !e)",
			"(fx+ 5 6)",
			"(fx+ 7 8)",
			"(fx+ 9 10)",
			"(pack-dyn (store !pure) 3)",
		},
		[]any{"(fx+ 1 2)"},
		1,
		laws,
	)
}

// Run both syntax and non-vacuous rewrite regressions for the T18B optimizer path.
// !caps: (!io !fs-ro !try)
func xaoStTestT18b(laws any) bool {
	return xaoAllPass(xaoStT18bShapes(), xaoStT18bOpaque(laws))
}

