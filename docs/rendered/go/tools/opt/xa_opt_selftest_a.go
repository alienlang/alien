// [Alien pure view (go) | 52 fns, 0 structs | 48 effectful]
// effects: sys-exec=9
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
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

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
		oforms, _, rcnt, vcnt, _, _ := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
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
		oforms, _, rcnt, vcnt, _, _ := xaoOptimizeProgram(alTail(pres), laws, 4, 250)
		out := xaoFormatOut(oforms)
		pass := (alEqual(out, expectedText) && (rcnt == vcnt))
		return xaoStReport(name, pass, alCat(out, " (expected ", expectedText, ")"))
	}
}

// Run a table of kept-expression checks in order, printing every result even after a failure.
// local
// !caps: !io
func xaoStKeptList(cases []struct{ Head string; Tail any }, laws [][]any) bool {
	if (cases == nil) {
		return true
	} else {
		ok := xaoStCheckOpt(alHead(alHead(cases)), alTail(alHead(cases)), alTail(alHead(cases)), laws)
		rest := xaoStKeptList(alTail(cases), laws)
		return (alTruthy(ok) && alTruthy(rest))
	}
}

// Run a table of (name expr expected) expression checks in order, printing every result even after a failure.
// local
// !caps: !io
func xaoStOptList(cases [][]any, laws [][]any) bool {
	if (cases == nil) {
		return true
	} else {
		ok := xaoStCheckOpt(nth(0, alHead(cases)), nth(1, alHead(cases)), nth(2, alHead(cases)), laws)
		rest := xaoStOptList(alTail(cases), laws)
		return (alTruthy(ok) && alTruthy(rest))
	}
}

// Run a table of (name src expected-text) whole-program text checks in order.
// local
// !caps: !io
func xaoStTextList(cases [][]string, laws [][]any) bool {
	if (cases == nil) {
		return true
	} else {
		ok := xaoStCheckText(nth(0, alHead(cases)), nth(1, alHead(cases)), nth(2, alHead(cases)), laws)
		rest := xaoStTextList(alTail(cases), laws)
		return (alTruthy(ok) && alTruthy(rest))
	}
}

// Run a table of (name . src) guarded kept-program checks in order.
// local
// !caps: (!io !fs-ro !try)
func xaoStKeptGuardedList(cases []struct{ Head string; Tail string }, dir string, laws [][]any) bool {
	if (cases == nil) {
		return true
	} else {
		ok := xaoStKeptGuarded(alHead(alHead(cases)), alTail(alHead(cases)), dir, laws)
		rest := xaoStKeptGuardedList(alTail(cases), dir, laws)
		return (alTruthy(ok) && alTruthy(rest))
	}
}

// Type expressions that are not refinements must come back intact, with an empty predicate slot.
// local
func xaoStUnsplitTypeP(ty any) bool {
	return alEqual(xaoSplitRetRefinementWith(ty, nil), alCons(ty, nil))
}

// f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
// 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
// !caps: !io
func xaoStTestFloatLiterals(laws any) any {
	return xaoStTextList(
		[]any{
			[]any{"float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n"},
			[]any{"float-add-zero-neg0-kept", "(def f (u) (+ -0.0 0))", "(def f (u) (+ -0.0 0))\n"},
			[]any{"float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n"},
			[]any{"float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n"},
			[]any{
				"float-var-laws-kept",
				"(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))",
				"(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n",
			},
			[]any{
				"float-signed-zero-distinct",
				"(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))",
				"(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n",
			},
			[]any{
				"float-quoted-signed-zero",
				"(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))",
				"(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n",
			},
			[]any{
				"float-if-same-and-int-fold",
				"(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))",
				"(def f (c) (list 1.5 5))\n",
			},
		},
		laws,
	)
}

// Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
// !caps: !io
func xaoStTestSoundness(laws any) any {
	return xaoAllPass(
		xaoStKeptList(
			[]any{
				alCons("unsound-not-not-kept", []any{alSym("not"), []any{alSym("not"), alSym("x")}}),
				alCons("unsound-and-x-t-kept", []any{alSym("and"), alSym("x"), true}),
				alCons("unsound-or-x-nil-kept", []any{alSym("or"), alSym("x"), nil}),
				alCons("untyped-mul-zero-kept", []any{alSym("*"), alSym("x"), 0}),
				alCons("untyped-sub-self-kept", []any{alSym("-"), alSym("x"), alSym("x")}),
				alCons("untyped-add-zero-kept", []any{alSym("+"), alSym("x"), 0}),
				alCons("untyped-mul-one-kept", []any{alSym("*"), alSym("x"), 1}),
				alCons("untyped-cancel-kept", []any{alSym("-"), []any{alSym("+"), alSym("x"), alSym("y")}, alSym("y")}),
				alCons("partial-vec-ref-if-same", []any{
					alSym("if"),
					alSym("c"),
					[]any{alSym("vec-ref"), alSym("v"), 0},
					[]any{alSym("vec-ref"), alSym("v"), 0},
				}),
				alCons("shadow-op-let", []any{
					alSym("let"),
					[]any{
						[]any{
							alSym("fx*"),
							[]any{alSym("lambda"), []any{alSym("a"), alSym("b")}, []any{alSym("+"), alSym("a"), alSym("b")}},
						},
					},
					[]any{alSym("fx*"), alSym("x"), 8},
				}),
				alCons("shadow-rhs-op-let", []any{
					alSym("let"),
					[]any{[]any{alSym("fxshl"), []any{alSym("lambda"), []any{alSym("a"), alSym("b")}, 0}}},
					[]any{alSym("fx*"), alSym("x"), 8},
				}),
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
			opt, _, ok := xaoOptimizeExpr([]any{alSym("fx*"), alSym("x"), 8}, laws, 0, 0)
			return xaoStReport(
				"zero-cap-cutoff-safe",
				alAnd(ok, func() any { return alEqual(opt, []any{alSym("fx*"), alSym("x"), 8}) }),
				"cutoff preserved expr",
			)
		}(),
		xaoStKeptList(
			[]any{
				alCons("untyped-rev-rev-kept", []any{alSym("reverse"), []any{alSym("reverse"), alSym("x")}}),
				alCons("untyped-append-nil-r-kept", []any{alSym("append"), alSym("x"), nil}),
			},
			laws,
		),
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
		xaoStKeptList(
			[]any{
				alCons("proper-list-rev-rev-keeps-copy", []any{alSym("reverse"), []any{alSym("reverse"), []any{alSym("list"), alSym("a"), alSym("b")}}}),
				alCons("proper-list-append-keeps-copy", []any{alSym("append"), []any{alSym("cons"), alSym("a"), nil}, nil}),
			},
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
		xaoStKeptList(
			[]any{
				alCons("trapping-cond-if-same-kept", []any{alSym("if"), []any{alSym("car"), 42}, 1, 1}),
				alCons("trapping-cdr-car-cons-kept", []any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("car"), 42}}}),
				alCons("trapping-car-cdr-cons-kept", []any{alSym("cdr"), []any{alSym("cons"), []any{alSym("car"), 42}, 1}}),
				alCons("impure-fxadd-assoc-kept", []any{alSym("fx+"), []any{alSym("fx+"), alSym("a"), alSym("b")}, []any{alSym("print"), 1}}),
			},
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
	src1 := alCat("(defmacro nm (x) (if (pairp x) (len x) -1))", "(defmacro qq (x) (quasiquote (quote (unquote x))))", "(def f ((x i64)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))", "(def g ((x i64)) (fx+ x 0))")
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
			[]any{[]any{alSym("x"), alSym("i64")}},
			[]any{
				alSym("list"),
				[]any{alSym("nm"), []any{alSym("fx+"), 1, 2}},
				[]any{alSym("qq"), []any{alSym("fx+"), alSym("x"), 0}},
				[]any{alSym("fx+"), alSym("x"), 0},
			},
		},
		[]any{alSym("def"), alSym("g"), []any{[]any{alSym("x"), alSym("i64")}}, alSym("x")},
	}
	p1 := xaoParseLisp(src1)
	r1 := func() any {
		if (alHead(p1) == nil) {
			return nil
		} else {
			of, _, _ := xaoOptimizeProgramGuarded(alTail(p1), laws, 4, 250, nil, ".")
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
			p4 := xaoParseLisp("(def f ((x i64)) -> i64 (+ (* x 2) (* x 2)))")
			_, sv, _ := xaoOptimizeProgramGuarded(alTail(p4), xaoAppendFast(laws, alTail(good)), 4, 250, nil, ".")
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
																				"(def f ((x i64)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))",
																				[]any{
																					[]any{
																						alSym("def"),
																						alSym("f"),
																						[]any{[]any{alSym("x"), alSym("i64")}},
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
		_, sv, crecs := xaoOptimizeProgramCert(alTail(pres), laws, 4, 250)
		oformsC, svC, _ := xaoOptimizeProgramCert(alTail(presCond), laws, 4, 250)
		_, _, rcntNc, _, _, _ := xaoOptimizeProgram(alTail(presCond), laws, 4, 250)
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
		xaoProperListAllP(
			[]any{
				alSym("f32-vec-make"),
				alSym("f32-vec-from-list"),
				alSym("f32-vecp"),
				alSym("f32-vec-len"),
				alSym("f32-vec-ref"),
				alSym("f32-vec-set"),
				alSym("f32-vec-dot"),
				alSym("f32-vec-add"),
				alSym("f32-vec-scale"),
				alSym("f32-vec-sum"),
				alSym("i32-vec-make"),
				alSym("i32-vec-from-list"),
				alSym("i32-vecp"),
				alSym("i32-vec-len"),
				alSym("i32-vec-ref"),
				alSym("i32-vec-set"),
				alSym("i32-vec-add"),
				alSym("i32-vec-dot"),
				alSym("i32-vec-sum"),
				alSym("u8-vec-make"),
				alSym("u8-vec-from-list"),
				alSym("u8-vecp"),
				alSym("u8-vec-len"),
				alSym("u8-vec-ref"),
				alSym("u8-vec-set"),
				alSym("u8-vec-find"),
				alSym("u8-vec-sum"),
			},
			func(op any) any {
				return xaoPureOpP(op)
			},
		),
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
		parOf3, _, rc3, vc3, on3, nn3 := xaoOptimizeProgram(f1, laws, 4, 250)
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
			of, _, _ := xaoOptimizeProgramGuarded(alTail(pmac), laws, 4, 250, nil, tmpDir)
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
								of1, _, _ := xaoOptimizeProgramGuarded(alTail(pext), laws, 4, 250, nil, tmpDir)
								of2, _, _ := xaoOptimizeProgramGuarded(alTail(pmid), laws, 4, 250, nil, tmpDir)
								of3, _, _ := xaoOptimizeProgramGuarded(alTail(pcyc), laws, 4, 250, nil, tmpDir)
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
			of, _, _ := xaoOptimizeProgramGuarded(alTail(pc1), laws, 4, 250, nil, tmpDir)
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
	r1 := xaoStW2cTypeDecls(laws, tmpDir)
	r2 := xaoStW2cGenHeaders(laws, tmpDir)
	r3 := xaoStW2cContainers(laws, tmpDir)
	r4 := xaoStW2cStdlibHelpers(laws, tmpDir)
	return alAnd(
		r1,
		func() any {
			return alAnd(r2, func() any { return alAnd(r3, func() any { return r4 }) })
		},
	)
}

// w2c part 1: top-level and module (type ...) declarations pass through without strict-mode fallback.
// !caps: (!io !fs !try)
func xaoStW2cTypeDecls(laws any, tmpDir any) any {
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
					of, _, _ := xaoOptimizeProgramGuarded(alTail(pt), laws, 4, 250, nil, tmpDir)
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
	return r1
}

// w2c part 2: generic fn headers are preserved, optimized, shadowed and impurity/macro/cert/refinement checked.
// !caps: (!io !fs !try)
func xaoStW2cGenHeaders(laws any, tmpDir any) any {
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
				of, _, _ := xaoOptimizeProgramGuarded(alTail(pg), laws, 4, 250, nil, tmpDir)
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
				of, _, _ := xaoOptimizeProgramGuarded(alTail(genMacP), laws, 4, 250, nil, tmpDir)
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
				of, _, cr := xaoOptimizeProgramCertEx(alTail(genCertP), laws, 4, 250, true)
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
				of, _, _ := xaoOptimizeProgramGuarded(alTail(genBadP), laws, 4, 250, nil, tmpDir)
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
	return r2
}

// w2c part 3: parameterized and unique containers, nested types and refined returns.
// !caps: (!io !fs !try)
func xaoStW2cContainers(laws any, tmpDir any) any {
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
	return r3
}

// w2c part 4: the six pure stdlib helpers are pure but not total, so trapping guards stay sound.
// !caps: (!io !fs !try)
func xaoStW2cStdlibHelpers(laws any, tmpDir any) any {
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
		xaoStKeptList(
			[]any{
				alCons("w2c-map-get-or-cond-kept", []any{alSym("if"), []any{alSym("map-get-or"), alSym("m"), alSym("k"), 0}, 1, 1}),
				alCons("w2c-get-or-carcons-kept", []any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("get-or"), alSym("m"), alSym("k"), 0}}}),
				alCons("w2c-vec-get-or-cdrcons-kept", []any{alSym("cdr"), []any{alSym("cons"), []any{alSym("vec-get-or"), alSym("v"), 0, 0}, 1}}),
				alCons("w2c-pvec-get-or-mul0-kept", []any{alSym("*"), []any{alSym("pvec-get-or"), alSym("pv"), 0, 0}, 0}),
				alCons("w2c-list-head-or-cond-kept", []any{alSym("if"), []any{alSym("list-head-or"), alSym("xs"), 0}, 1, 1}),
				alCons("w2c-try-parse-lisp-cond-kept", []any{alSym("if"), []any{alSym("try-parse-lisp"), alSym("s")}, 1, 1}),
				alCons("w2c-try-parse-lisp-carcons-kept", []any{alSym("car"), []any{alSym("cons"), 1, []any{alSym("try-parse-lisp"), alSym("s")}}}),
			},
			laws,
		),
		func() any {
			return alAnd(
				xaoStOptList(
					[]any{
						[]any{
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
						},
						[]any{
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
						},
						[]any{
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
						},
						[]any{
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
						},
						[]any{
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
						},
						[]any{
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
						},
					},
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
				of, sv, _ := xaoOptimizeProgramGuarded(alTail(m1AddP), dropLaws, 4, 250, nil, tmpDir)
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
	return r4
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
	m, unres, _, _, _, vis, _, pc := xaoMgImportLoopT(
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
	r1 := xaoStN07Unresolved(laws, tmpDir, relRoot, emptyDir, bodySrc)
	r2 := xaoStN07Dotted(laws, tmpDir, relRoot, lib1, lib2, emptyDir, bodySrc)
	r3 := xaoStN07AsOnly(laws, tmpDir, relRoot, emptyDir, bodySrc)
	r4 := xaoStN07CliLibDir(laws, tmpDir, lib1, lib2)
	return alAnd(
		r1,
		func() any {
			return alAnd(r2, func() any { return alAnd(r3, func() any { return r4 }) })
		},
	)
}

// n07 part 1: unresolved, malformed and traversal imports fail closed with rewritten=0.
// !caps: (!io !fs !try)
func xaoStN07Unresolved(laws any, tmpDir any, relRoot any, emptyDir any, bodySrc any) any {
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
	return r1
}

// n07 part 2: a dotted import resolves via the relative path and via repeatable --lib-dir.
// !caps: (!io !fs !try)
func xaoStN07Dotted(laws any, tmpDir any, relRoot any, lib1 any, lib2 any, emptyDir any, bodySrc any) any {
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
	return r2
}

// n07 part 3: qualified :as and selective :only import shadowing semantics.
// !caps: (!io !fs !try)
func xaoStN07AsOnly(laws any, tmpDir any, relRoot any, emptyDir any, bodySrc any) any {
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
															ofr, svr, _ := xaoOptimizeProgramGuardedEx(alTail(pAsRes), laws, 4, 250, nil, relRoot, nil)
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
																	ofs, svs, _ := xaoOptimizeProgramGuardedEx(alTail(pAsSneak), laws, 4, 250, nil, relRoot, nil)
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
																			ofo, svo, _ := xaoOptimizeProgramGuardedEx(alTail(pOnlyPlus), laws, 4, 250, nil, relRoot, nil)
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
																				ofe, sve, _ := xaoOptimizeProgramGuardedEx(alTail(pOnlyEmpty), laws, 4, 250, nil, relRoot, nil)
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
	return r3
}

// n07 part 4: CLI --lib-dir parsing keeps order and validates existing directories.
// !caps: (!io !fs !try)
func xaoStN07CliLibDir(laws any, tmpDir any, lib1 any, lib2 any) any {
	cliRes := xaoParseArgsLoop(
		[]any{"--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"},
		xaoDefaultOpts(),
	)
	cliMiss := xaoParseArgsLoop([]any{"--lib-dir"}, xaoDefaultOpts())
	cliOvf := xaoParseArgsLoop([]any{"--iters", "2305843009213693954"}, xaoDefaultOpts())
	cliOk := alAnd(
		alHead(cliRes),
		func() any {
			return (alEqual(reverse(alGet(alTail(cliRes), "lib-dirs")), []any{lib1, lib2}) &&
				(xaoValidateLibDirs([]any{lib1, lib2}) == nil) &&
				(!(xaoValidateLibDirs([]any{xaoPathJoin(tmpDir, "no-such-dir")}) == nil)) &&
				(alHead(cliMiss) == nil) &&
				(alHead(cliOvf) == nil) &&
				alEqual(xaoParseUint("000100"), 100) &&
				alEqual(xaoParseUint("1152921504606846975"), 1152921504606846975) &&
				(xaoParseUint("1152921504606846976") == nil))
		},
	)
	r4 := xaoStReport(
		"n07-cli-lib-dir-flag",
		cliOk,
		"repeatable --lib-dir preserves order and validates existing directories",
	)
	return r4
}

// Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
// !caps: (!io !fs !try)
func xaoStTestT7(laws any, tmpDir any) any {
	tpA := alPut(map[any]any{}, "a", true)
	epE := alPut(map[any]any{}, "!e", true)
	lmap := xaoBuildLawMap(laws)
	ivN := alPut(map[any]any{}, alSym("n"), alSym("fix"))
	r1 := xaoStT7ValuesBind(laws, tmpDir, lmap, ivN)
	r2 := xaoStT7Nullable(laws, tmpDir, tpA)
	r3 := xaoStT7TypedLambda(laws, tmpDir, epE, lmap, ivN)
	r4 := xaoStT7EffectHeaders(laws, tmpDir, tpA, epE)
	r5 := xaoStT7FutureTuple(laws, tmpDir)
	r6 := xaoStT7AuditRegressions(laws, tmpDir, epE)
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

// t7 part 1: (values T1 ...) types and typed bind/mv-let binders.
// !caps: (!io !fs !try)
func xaoStT7ValuesBind(laws any, tmpDir any, lmap any, ivN any) any {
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
	return r1
}

// t7 part 2: (? T) nullable types.
// !caps: (!io !fs !try)
func xaoStT7Nullable(laws any, tmpDir any, tpA any) any {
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
	return r2
}

// t7 part 3: optionally typed lambda params and return annotations.
// !caps: (!io !fs !try)
func xaoStT7TypedLambda(laws any, tmpDir any, epE any, lmap any, ivN any) any {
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
	return r3
}

// t7 part 4: 3-arg (fn (A ...) R eff) types and effect-polymorphic (def (name a !e) ...) headers.
// !caps: (!io !fs !try)
func xaoStT7EffectHeaders(laws any, tmpDir any, tpA any, epE any) any {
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
									of, _, cr := xaoOptimizeProgramCertEx(alTail(effCertP), laws, 4, 250, true)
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
	return r4
}

// t7 part 5: future / (future T) and (tuple T1 ...) types.
// !caps: (!io !fs !try)
func xaoStT7FutureTuple(laws any, tmpDir any) any {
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
	return r5
}

// t7 part 6: audit regressions H-1 (empty symbol headers), M-1 (undeclared !e fails closed) and L-1
// ((struct !vec/!e/||)).
// !caps: (!io !fs !try)
func xaoStT7AuditRegressions(laws any, tmpDir any, epE any) any {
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
																	of, _, _ := xaoOptimizeProgramGuarded(alTail(pEmp), laws, 4, 250, nil, tmpDir)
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
	return r6
}

// Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
// rewritten == verified == rcnt.
// !caps: (!io !fs-ro !try)
func xaoStCheckGuarded(name any, src any, expectedForms any, rcnt int64, dir any, laws any) any {
	pres := xaoParseProgram(src)
	if (alHead(pres) == nil) {
		return xaoStReport(name, nil, alTail(pres))
	} else {
		oforms, sv, _ := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, nil, dir)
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
		of1, sv1, _ := xaoOptimizeProgramGuarded(alTail(pres), laws, 4, 250, nil, dir)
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
		xaoStKeptGuardedList(
			[]any{
				alCons("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))"),
				alCons("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))"),
				alCons("opt1-dyn-head-if-carcons", "(def f (if) ((car (cons if 0)) 10 20))"),
				alCons("opt1-dyn-head-progn", "(def f (progn) ((if t progn progn) 10 20))"),
				alCons("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))"),
				alCons("opt1-dyn-head-values", "(def f (values) ((if t values values) 10 20))"),
				alCons("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))"),
				alCons("opt1-dyn-head-arrow-kw", "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))"),
				alCons("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))"),
				alCons("opt1-dyn-head-literals", "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))"),
				alCons("opt1-dyn-head-new-lambda", "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))"),
				alCons("opt1-dyn-head-carcons-lambda", "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))"),
				alCons("opt1-dyn-head-verbatim", "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))"),
				alCons("opt1-dyn-head-lambda-body-kept", "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))"),
			},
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
		xaoStKeptGuardedList(
			[]any{
				alCons("opt2-hdr-requires", "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)"),
				alCons("opt2-hdr-cap-call", "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)"),
				alCons("opt2-hdr-arrow-trap", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)"),
				alCons("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)"),
				alCons("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)"),
				alCons("opt2-hdr-unknown-cap-list", "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)"),
				alCons("opt2-hdr-after-ret-and-cap", "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)"),
				alCons("opt2-hdr-after-contract", "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)"),
			},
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
		xaoStKeptGuardedList(
			[]any{
				alCons("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))"),
				alCons("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))"),
				alCons("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))"),
				alCons("opt3-recv-match-when", "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))"),
			},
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
		xaoStKeptGuardedList(
			[]any{
				alCons("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))"),
				alCons("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))"),
			},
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
				_, sv, cr := xaoOptimizeProgramGuarded(alTail(o4P), laws, 4, 250, true, tmpDir)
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
				of, sv, _ := xaoOptimizeProgramGuardedEx(alTail(o4LibP), laws, 4, 250, nil, tmpDir, []any{libd})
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
		xaoStKeptGuardedList(
			[]any{
				alCons("opt4-strict-plus", "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))"),
				alCons("opt4-strict-fxmul", "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))"),
				alCons("opt4-strict-in-module", "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))"),
				alCons("opt4-strict-toplevel-expr", "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))"),
				alCons("opt4-unresolved-import", "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))"),
			},
			tmpDir,
			laws,
		),
		xaoStReport(
			"opt4-lib-dir-import-shadows",
			o4LibOk,
			"--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)",
		),
		xaoStKeptGuardedList(
			[]any{
				alCons("opt5-ext-module-macro-call", "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
				alCons("opt5-transitive-ext-macro-call", "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))"),
				alCons("opt5-ext-macro-generating-macro", "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))"),
				alCons("opt6-case-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))"),
				alCons("opt6-cond-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))"),
				alCons("opt6-let-quote-binding", "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))"),
			},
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
		xaoStKeptGuardedList(
			[]any{
				alCons("opt8-dotted-qq", "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))"),
				alCons("opt8-nested-dotted-qq", "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))"),
				alCons("opt8-defmacro-dotted-rest", "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))"),
			},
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
								of, _, _ := xaoOptimizeProgramGuardedRes(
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
						of, sv, _ := xaoOptimizeProgramGuarded(alTail(csP), claws, 4, 250, nil, tmpDir)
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
		xaoStKeptGuardedList(
			[]any{
				alCons("rev1-type-macro-local", "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
				alCons("rev1-type-macro-imported", "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
			},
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
		xaoStKeptGuardedList(
			[]any{
				alCons("rev3-lambda-typed-let", "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))"),
				alCons("rev3-lambda-ho-arg", "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))"),
			},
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
		xaoStKeptGuardedList(
			[]any{
				alCons("rev4-dotted-macro-arg", "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))"),
				alCons("rev4-dotted-toplevel-macro-arg", "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))"),
			},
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
						of, sv, _ := xaoOptimizeProgramGuarded(alTail(parP), laws, 4, 250, nil, tmpDir)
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
		pforms, _ := xaoMgProtectLoop(mmForms, mmMacros, nil, 0)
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
		xaoStKeptGuardedList(
			[]any{
				alCons("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))"),
				alCons("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))"),
				alCons("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))"),
			},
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
		xaoStKeptList(
			[]any{
				alCons("r2-f2-and-true-kept", []any{alSym("and"), true, alSym("x")}),
				alCons("r2-f2-or-false-kept", []any{alSym("or"), nil, alSym("x")}),
				alCons("r2-f2-and-false-kept", []any{alSym("and"), nil, alSym("x")}),
				alCons("r2-f2-or-true-kept", []any{alSym("or"), true, alSym("x")}),
				alCons("r2-f2-car-cons-kept", []any{alSym("car"), []any{alSym("cons"), "bad", 0}}),
				alCons("r2-f2-cdr-cons-kept", []any{alSym("cdr"), []any{alSym("cons"), 0, "bad"}}),
				alCons("r2-f2-append-nil-kept", []any{alSym("append"), nil, []any{alSym("list"), 1}}),
				alCons("r2-f2-generic-fold-kept", []any{
					alSym("list"),
					[]any{alSym("+"), 1, 2},
					[]any{alSym("-"), 0, 5},
					[]any{alSym("*"), 62, 65536},
				}),
				alCons("r2-f2-if-mixed-kept", []any{
					alSym("list"),
					[]any{alSym("if"), true, "s", 0},
					[]any{alSym("if"), true, true, 0},
					[]any{alSym("if"), nil, 0, alSym("two")},
					[]any{alSym("if"), true, alBigInt("99999999999999999999"), 1},
				}),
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

