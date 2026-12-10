// [Alien pure view (go) | 10 fns, 0 structs | 2 effectful]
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

// Shared Store prelude: effect-parameterized trait with pure Mem and impure Disk (!fs) impls.
// local
func xalStT18bStore() string {
	return alCat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n", "(struct Mem (v i64))\n", "(struct Disk (v i64))\n", "(impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "(impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n")
}

// Shared Source prelude for dyn fail-closed tests.
// local
func xalStT18bSource() string {
	return alCat("(trait (Source s !e) (read-key ((x s) (k str)) -> i64 !e))\n", "(struct Mem (v i64))\n", "(struct Disk (v i64))\n", "(impl (Source Mem) (def read-key ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "(impl (Source Disk !fs) (def read-key ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n")
}

// Wave-T18B whole-file positive program: pure effect-trait instances, :where generic, parameterized impl,
// associated types, supertrait default method, and unreached effectful shell using Disk + dyn.
// local
func xalStT18bPosSrc() string {
	return alCat(xalStT18bStore(), "(struct (Cached s) (inner s))\n", "(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n", "  (def store-get ((x (Cached s)) (k str)) -> i64 !e (+ 1 (store-get (Cached-inner x) k))))\n", "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n", "(trait (Store2 s !e) :super (Store s !e)\n", "  (def store-twice ((x s) (k str)) -> i64 !e (+ (store-get x k) (store-get x k))))\n", "(impl (Store2 Mem))\n", "(trait (Seq s !e) (:type Elem) (seq-head ((xs s)) -> Elem !e))\n", "(struct MemSeq (xs (list i64)))\n", "(struct DiskSeq (v i64))\n", "(impl (Seq MemSeq) (:type Elem i64) (def seq-head ((xs MemSeq)) -> i64 (len (MemSeq-xs xs))))\n", "(impl (Seq DiskSeq !fs) (:type Elem i64) (def seq-head ((xs DiskSeq)) -> i64 !fs (progn (read-file \"x\") 0)))\n", "(def (first-i64 c !e :where (Seq c !e) (= (Elem c) i64)) ((xs c)) -> i64 !e (seq-head xs))\n", "(def demo1 ((m Mem)) -> i64 (ensures (>= result 0)) (store-get m \"k\"))\n", "(def demo2 ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n", "(def demo3 ((c (Cached Mem))) -> i64 (ensures (>= result 1)) (store-get c \"k\"))\n", "(def demo4 ((m Mem)) -> i64 (ensures (>= result 0)) (store-twice m \"k\"))\n", "(def demo5 ((m MemSeq)) -> i64 (ensures (>= result 0)) (first-i64 m))\n", "(def io-shell ((d Disk) (xs (list (dyn (Store !fs))))) -> i64 !fs (progn (store-get d \"k\") (pack-dyn (Store !fs) d) 0))\n")
}

// Module-scoped positive program with effect-parameterized trait, pure+impure impls, and :where generic.
// local
func xalStT18bModPosSrc() string {
	return alCat("(module st (export Store store-get Mem make-Mem Mem-v Disk make-Disk lookup)\n", "  (trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n", "  (struct Mem (v i64))\n", "  (struct Disk (v i64))\n", "  (impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "  (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n", "  (def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k)))\n", "(import st)\n", "(def demo ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n")
}

// Shared program for `--roots` positive (pure-ok) and negative (io-bad, dyn-bad) reachability tests.
// local
func xalStT18bRootsSrc() string {
	return alCat(xalStT18bStore(), "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n", "(def pure-ok ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n", "(def io-bad ((d Disk)) -> i64 !fs (lookup d \"k\"))\n", "(def dyn-bad ((d (dyn (Store !fs)))) -> i64 !fs 0)\n")
}

// Extraction-time negatives `(vec roots source expected-substr)`: every one must fail with the exact diagnostic.
// local
func xalStT18bExtractNegs() any {
	st := xalStT18bStore()
	src := xalStT18bSource()
	rsrc := xalStT18bRootsSrc()
	return []any{
		[]any{
			nil,
			alCat(st, "(def bad ((d Disk)) -> i64 (store-get d \"k\"))"),
			"Trait error: instance store for disk is effectful (!fs) and cannot be extracted",
		},
		[]any{
			nil,
			alCat(st, "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))", " (def bad ((d Disk)) -> i64 (lookup d \"k\"))"),
			"Trait error: instance store for disk is effectful (!fs) and cannot be extracted",
		},
		[]any{
			nil,
			alCat(st, "(struct (Cached s) (inner s))", " (impl (s !e :where (Store s !e)) (Store (Cached s) !e)", "   (def store-get ((x (Cached s)) (k str)) -> i64 !e (store-get (Cached-inner x) k)))", " (def bad ((c (Cached Disk))) -> i64 (store-get c \"k\"))"),
			"Trait error: instance store for (cached disk) is effectful (!fs) and cannot be extracted",
		},
		[]any{
			[]any{"io-bad"},
			rsrc,
			"Trait error: instance store for disk is effectful (!fs) and cannot be extracted",
		},
		[]any{
			nil,
			alCat("(trait (Log s !e) (emit ((x s)) -> i64 (!io !e)))", " (struct Mem (v i64))", " (impl (Log Mem) (def emit ((x Mem)) -> i64 !io (progn (print (Mem-v x)) 1)))", " (def bad ((m Mem)) -> i64 (emit m))"),
			"Trait error: instance log for mem is effectful (!io) and cannot be extracted",
		},
		[]any{
			nil,
			alCat(src, "(def bad ((d (dyn Source))) -> i64 0)"),
			"Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)",
		},
		[]any{
			nil,
			alCat(src, "(def bad ((xs (list (dyn (Source !fs))))) -> i64 0)"),
			"Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)",
		},
		[]any{
			nil,
			alCat(src, "(def bad ((d Disk)) -> any (pack-dyn (Source !fs) d))"),
			"Unmodelled dyn value: (dyn source) packs disk, whose method read-key is impure",
		},
		[]any{
			nil,
			alCat(src, "(def bad (m) (pack-dyn (Source !fs) m))"),
			"Unmodelled dyn pack site: cannot determine the concrete type packed at (pack-dyn (source !fs) ...) in defun bad",
		},
		[]any{
			nil,
			alCat(src, "(type DynSrc (dyn Source)) (def bad ((d DynSrc)) -> i64 0)"),
			"Unmodelled dyn value: (dyn source) has no pack site in the verified program",
		},
		[]any{
			nil,
			"(trait (Show s) (shw ((x s)) -> i64)) (struct Pt (x i64)) (impl (Show Pt) (def shw ((x Pt)) -> i64 (Pt-x x))) (def bad ((d (dyn Show))) -> i64 0)",
			"Unmodelled dyn value: (dyn show) has no pack site in the verified program (needed by defun bad)",
		},
		[]any{
			[]any{"dyn-bad"},
			rsrc,
			"Unmodelled dyn value: (dyn store) has no pack site in the verified program (needed by defun dyn-bad)",
		},
		[]any{
			nil,
			alCat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Bad (v i64))", " (def io-helper ((n i64)) -> i64 !io (print n) n)", " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (io-helper (Bad-v x))))", " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
			"io-helper",
		},
		[]any{
			nil,
			alCat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Bad (v i64))", " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (progn (print (Bad-v x)) 1)))", " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
			"purity violation",
		},
		[]any{
			nil,
			alCat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Disk (v i64))", " (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))", " (def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))"),
			"Verification target pure-only has zero checked instances",
		},
		[]any{
			nil,
			"(trait (Bad s !io) (m ((x s)) -> i64 !io))",
			"Trait error: invalid effect parameter !io in the header of trait bad",
		},
		[]any{
			nil,
			"(trait (Bad s (!e Show)) (m ((x s)) -> i64 !e))",
			"Trait error: effect parameter !e of trait bad cannot carry trait constraints",
		},
		[]any{
			nil,
			"(trait (Bad s !e) (m ((x s)) -> i64 !z))",
			"Trait error: undeclared effect variable !z in method m of trait bad",
		},
		[]any{
			nil,
			"(trait (Unused s !e) (m ((x s)) -> i64))",
			"Trait error: effect parameter !e of trait unused is not used by any method",
		},
		[]any{
			nil,
			"(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem !e) (def m ((x Mem)) -> i64 !e 1))",
			"Impl error: concrete impl of trait store for mem cannot use effect variable !e",
		},
		[]any{
			nil,
			"(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem) (def m ((x Mem)) -> i64 !io 1))",
			"Impl error: method m of trait store for mem declares effects that differ from the trait",
		},
		[]any{
			nil,
			"(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct (Wrap s) (x s)) (impl (s !e) (Store (Wrap s) !e) (def m ((x (Wrap s))) -> i64 !e 1))",
			"Impl error: effect parameter !e of impl of trait store is not determined by a :where constraint",
		},
		[]any{
			nil,
			alCat(st, "(def (bad (a Store)) ((s a)) -> i64 (store-get s \"k\"))"),
			"Type error: constraint (a store) in bad must give the effect arguments of trait store",
		},
		[]any{
			nil,
			alCat("(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64))", " (impl (Store Mem) (def m ((x Mem)) -> i64 1))", " (impl (Store Mem !io) (def m ((x Mem)) -> i64 !io 2))"),
			"Impl error: overlapping impls of trait store",
		},
		[]any{
			nil,
			alCat(st, "(def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))", " (def bad ((d Disk)) -> i64 (pure-only d \"k\"))"),
			"Type error: impl store for disk has effects !fs incompatible with !pure required by pure-only (covariant effect parameter !e)",
		},
	}
}

// Verify every extraction negative fails with its expected substring; returns `(cons ok detail-or-count)`.
// local
func xalStT18bChkNegs(cases any, n int64) any {
	if (cases == nil) {
		return alCons(true, n)
	} else {
		c := alHead(cases)
		roots := alAt(c, 0)
		src := alAt(c, 1)
		want := alAt(c, 2)
		pr := xalParseLisp(src)
		if (alHead(pr) == nil) {
			return alCons(nil, alCat("parse failed on negative: ", alTail(pr)))
		} else {
			ok, msg, _, _ := xalTranslateProgramRoots(alTail(pr), "T18bNeg", nil, roots)
			if alTruthy(ok) {
				return alCons(nil, alCat("accepted negative case: ", src))
			} else if (!(alTruthy(xalStrContainsP(msg, want)))) {
				return alCons(nil, alCat("wrong diagnostic (", msg, ") expected (", want, ")"))
			} else {
				return xalStT18bChkNegs(alTail(cases), alWrap((n + 1)))
			}
		}
	}
}

// Kernel-refuted negative source: false ensures contract over a pure effect-trait call must be refuted by Lean 4.
// local
func xalStT18bKnegSrc() string {
	return alCat(xalStT18bStore(), "(def bad ((m Mem)) -> i64 (ensures (>= result 5)) (store-get m \"k\"))\n")
}

// Prepare Wave-T18B live Lean 4 jobs: whole-file positive, --roots positive, module positive, and kernel negative.
// !caps: !fs
func xalStPrepT18b(leanBin any, tmpDir any, usePre any) any {
	nr := xalStT18bChkNegs(xalStT18bExtractNegs(), 0)
	if (alHead(nr) == nil) {
		return []any{alSym("done"), nil, alCat("T18B negative extraction failed: ", alTail(nr))}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		p1 := xalParseLisp(xalStT18bPosSrc())
		p2 := xalParseLisp(xalStT18bRootsSrc())
		p3 := xalParseLisp(xalStT18bModPosSrc())
		p4 := xalParseLisp(xalStT18bKnegSrc())
		if ((alHead(p1) == nil) || (alHead(p2) == nil) || (alHead(p3) == nil) || (alHead(p4) == nil)) {
			return []any{alSym("done"), nil, "T18B positive/kneg source failed to parse"}
		} else {
			ok1, c1, dc1, _ := xalTranslateProgramOpts(alTail(p1), "T18bTest", usePre)
			ok2, c2, _, _ := xalTranslateProgramRoots(alTail(p2), "T18bRootsTest", usePre, []any{"pure-ok"})
			ok3, c3, _, _ := xalTranslateProgramOpts(alTail(p3), "T18bModTest", usePre)
			ok4, c4, _, _ := xalTranslateProgramOpts(alTail(p4), "T18bKNeg", usePre)
			if (ok1 == nil) {
				return []any{alSym("done"), nil, alCat("T18B whole-file positive failed to extract: ", c1)}
			} else if (ok2 == nil) {
				return []any{alSym("done"), nil, alCat("T18B --roots positive failed to extract: ", c2)}
			} else if (ok3 == nil) {
				return []any{alSym("done"), nil, alCat("T18B module positive failed to extract: ", c3)}
			} else if (ok4 == nil) {
				return []any{alSym("done"), nil, alCat("T18B kernel negative failed to extract: ", c4)}
			} else {
				f1 := alCat(tmpDir, "/t18b_pos.lean")
				f2 := alCat(tmpDir, "/t18b_roots.lean")
				f3 := alCat(tmpDir, "/t18b_mod.lean")
				f4 := alCat(tmpDir, "/t18b_kneg.lean")
				hasModel := alAnd(
					(!(alTruthy(xalStrContainsP(c1, "sorry")))),
					func() any {
						return alAnd(
							(!(alTruthy(xalStrContainsP(c2, "sorry")))),
							func() any {
								return alAnd(
									(!(alTruthy(xalStrContainsP(c3, "sorry")))),
									func() any {
										return alAnd(
											xalStrContainsP(c1, "theorem demo1_spec"),
											func() any {
												return alAnd(
													xalStrContainsP(c1, "theorem demo2_spec"),
													func() any {
														return alAnd(
															xalStrContainsP(c1, "theorem demo3_spec"),
															func() any {
																return alAnd(
																	xalStrContainsP(c1, "theorem demo4_spec"),
																	func() any {
																		return alAnd(
																			xalStrContainsP(c1, "theorem demo5_spec"),
																			func() any {
																				return alAnd(
																					xalStrContainsP(c2, "theorem pure_ok_spec"),
																					func() any {
																						return xalStrContainsP(c3, "theorem demo_spec")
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
				writeFile(f1, c1)
				writeFile(f2, c2)
				writeFile(f3, c3)
				writeFile(f4, c4)
				return []any{
					alSym("run"),
					[]any{
						[]any{"t18b_pos", f1},
						[]any{"t18b_roots", f2},
						[]any{"t18b_mod", f3},
						[]any{"t18b_kneg", f4},
					},
					[]any{f1, f2, f3, f4, dc1, alTail(nr), hasModel},
				}
			}
		}
	}
}

// Check live Lean 4.36.0 results for the Wave-T18B suite (0 sorry, 0 sorryAx, 0 warnings, kernel negative refuted).
// !caps: (!io !exec)
func xalStFinishT18b(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("t18b-eff-traits-dyn-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("t18b-eff-traits-dyn-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		e1 := xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_pos", alAt(st, 0), usePre)
		e2 := xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_roots", alAt(st, 1), usePre)
		e3 := xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_mod", alAt(st, 2), usePre)
		e4 := xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_kneg", alAt(st, 3), usePre)
		ok1 := alAnd(
			(nth(0, e1) == 0),
			func() any {
				return alAnd(
					xalStNoSorryAxP(nth(1, e1), nth(2, e1)),
					func() any {
						return xalStNoWarnP(nth(1, e1), nth(2, e1))
					},
				)
			},
		)
		ok2 := alAnd(
			(nth(0, e2) == 0),
			func() any {
				return alAnd(
					xalStNoSorryAxP(nth(1, e2), nth(2, e2)),
					func() any {
						return xalStNoWarnP(nth(1, e2), nth(2, e2))
					},
				)
			},
		)
		ok3 := alAnd(
			(nth(0, e3) == 0),
			func() any {
				return alAnd(
					xalStNoSorryAxP(nth(1, e3), nth(2, e3)),
					func() any {
						return xalStNoWarnP(nth(1, e3), nth(2, e3))
					},
				)
			},
		)
		k4Out := alCat(nth(1, e4), "\n", nth(2, e4))
		ok4 := alAnd((!(nth(0, e4) == 0)), func() any { return xalStrContainsP(k4Out, "unsolved goals") })
		pass := alAnd(
			alAt(st, 6),
			func() any {
				return alAnd(
					ok1,
					func() any {
						return alAnd(ok2, func() any { return alAnd(ok3, func() any { return ok4 }) })
					},
				)
			},
		)
		return xalStReport(
			"t18b-eff-traits-dyn-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 defuns=", alStr(alAt(st, 4)), " rejected=", alStr(alAt(st, 5)), " roots_ok=t mod_ok=t kernel_refuted=1/1") }; return alCat("has_model=", func() any { if alTruthy(alAt(st, 6)) { return "t" }; return "nil" }(), " ok1=", func() any { if alTruthy(ok1) { return "t" }; return "nil" }(), " rc1=", alStr(nth(0, e1)), " err1=", nth(2, e1), " ok2=", func() any { if alTruthy(ok2) { return "t" }; return "nil" }(), " rc2=", alStr(nth(0, e2)), " err2=", nth(2, e2), " ok3=", func() any { if alTruthy(ok3) { return "t" }; return "nil" }(), " rc3=", alStr(nth(0, e3)), " err3=", nth(2, e3), " ok4=", func() any { if alTruthy(ok4) { return "t" }; return "nil" }(), " rc4=", alStr(nth(0, e4))) }(),
		)
	}
}

