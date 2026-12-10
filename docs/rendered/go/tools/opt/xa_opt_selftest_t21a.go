// [Alien pure view (go) | 4 fns, 0 structs | 4 effectful]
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }

// Check that `newtype` is reserved for macros and rejected as a `->>` step head.
// local
// !caps: !io
func xaoStT21aReserved() bool {
	badTh := xaoParseProgram("(def f ((x i64)) -> i64 (->> x (newtype UserId)))")
	ok := alAnd(
		xaoMacroReservedP(alSym("newtype")),
		func() any {
			return alAnd(xaoThreadBadHeadP("newtype"), func() any { return (alHead(badTh) == nil) })
		},
	)
	return xaoStReport(
		"t21a-newtype-reserved-and-thread-bad-head",
		ok,
		"newtype reserved in xao-macro-reserved-p, xao-thread-bad-head-p, and rejected in ->>",
	)
}

// Check that top-level and module newtypes pass through untouched and helper calls stay opaque while pure args optimize.
// local
// !caps: (!io !fs-ro !try)
func xaoStT21aPassthrough(laws any) bool {
	return xaoStT15Chk(
		"t21a-newtype-passthrough-and-opaque-helpers",
		alCat("(newtype UserId i64)\n", "(newtype Price f64 amount)\n", "(newtype (Id a) i64)\n", "(newtype (Cb !e) (fn (i64) i64 !e))\n", "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(newtype Buf (!vec i64))\n", "(module acct (export UserId make-userid userid-val) (newtype UserId i64))\n", "(def use-nt ((u UserId) (p Price)) -> i64 (fx+ (userid-val (make-userid (fx+ 1 2))) (fx+ (userid-val u) 0)))\n", "(def use-buf ((b !Buf)) -> Buf (buf-with-val b (buf-val b)))\n"),
		[]any{
			"(newtype userid i64)",
			"(newtype price f64 amount)",
			"(newtype (id a) i64)",
			"(newtype (cb !e) (fn (i64) i64 !e))",
			"(newtype port (i64 p (and (>= p 1) (<= p 65535))))",
			"(newtype buf (!vec i64))",
			"(make-userid 3)",
			"(userid-val u)",
			"(buf-with-val b (buf-val b))",
		},
		[]any{"(fx+ 1 2)"},
		1,
		laws,
	)
}

// Check that a newtype over exact `int` taints its accessor so fixnum-only laws do not rewrite across it.
// local
// !caps: (!io !fs-ro !try)
func xaoStT21aTaint(laws any) bool {
	return xaoStT15Chk(
		"t21a-newtype-int-accessor-tainted",
		alCat("(newtype BigId int)\n", "(def bad ((x BigId)) -> i64 (fx* (bigid-val x) 8))\n", "(def ok ((n i64)) -> i64 (fx+ n 0))\n"),
		[]any{"(newtype bigid int)", "(fx* (bigid-val x) 8)", "(def ok ((n i64)) -> i64 n)"},
		[]any{"(fx+ n 0)"},
		1,
		laws,
	)
}

// Run all Wave-T21 Pillar A optimizer self-tests.
// !caps: (!io !fs-ro !try)
func xaoStTestT21a(laws any) bool {
	return xaoAllPass(xaoStT21aReserved(), xaoStT21aPassthrough(laws), xaoStT21aTaint(laws))
}

