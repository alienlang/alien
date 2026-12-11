// [Alien pure view (go) | 26 fns, 0 structs | 20 effectful]
// effects: sys-exec=3
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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

// The `(name newtype-source twin-source)` pairs of the AIR identity gate.
func xatT21aAirPairs() [][]string {
	return []any{
		[]any{
			"i64",
			"(newtype UserId i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def main () (userid-val (next (make-userid 41))))\n",
			"(def- next ((u i64)) -> i64 (fx+ u 1))\n(def main () (next 41))\n",
		},
		[]any{
			"f64",
			"(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters (make-meters (f64+ (meters-val m) d)))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
			"(def- step ((m f64) (d f64)) -> f64 (f64+ m d))\n(def main () (step 1.5 2.0))\n",
		},
		[]any{
			"f64_let",
			"(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters\n  (let ((x (make-meters (f64+ (meters-val m) d))))\n    (make-meters (f64+ (meters-val x) 1.0))))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
			"(def- step ((m f64) (d f64)) -> f64\n  (let ((x (f64+ m d)))\n    (f64+ x 1.0)))\n(def main () (step 1.5 2.0))\n",
		},
		[]any{
			"str",
			"(newtype Name str)\n(def- greet ((n Name)) -> str (cat \"hi \" (name-val n)))\n(def main () (greet (make-name \"bo\")))\n",
			"(def- greet ((n str)) -> str (cat \"hi \" n))\n(def main () (greet \"bo\"))\n",
		},
		[]any{
			"vec",
			"(newtype Scores (vec i64))\n(def- second ((s Scores)) -> i64 (vec-ref (scores-val s) 1))\n(def main () (second (make-scores (vec 10 20))))\n",
			"(def- second ((s (vec i64))) -> i64 (vec-ref s 1))\n(def main () (second (vec 10 20)))\n",
		},
		[]any{
			"struct_raw",
			"(newtype Meters f64)\n(struct Pt (x Meters) (y Meters))\n(def- sum ((p Pt)) -> f64 (f64+ (meters-val (pt-x p)) (meters-val (pt-y p))))\n(def main () (sum (make-pt (make-meters 1.5) (make-meters 2.0))))\n",
			"(struct Pt (x f64) (y f64))\n(def- sum ((p Pt)) -> f64 (f64+ (pt-x p) (pt-y p)))\n(def main () (sum (make-pt 1.5 2.0)))\n",
		},
		[]any{
			"generic",
			"(newtype (Tagged a) a)\n(def- tg ((s str)) -> (Tagged str) (make-tagged s))\n(def main () (tagged-val (tg \"hi\")))\n",
			"(def- tg ((s str)) -> any s)\n(def main () (tg \"hi\"))\n",
		},
		[]any{
			"affine",
			"(newtype Buf (!vec i64))\n(def- fill ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def main () (peek (fill (make-buf (vec-make 3 0)) 5)))\n",
			"(def- fill ((b (!vec i64)) (x i64)) -> (!vec i64) (vec-set b 0 x))\n(def- peek ((b (&vec i64))) -> i64 (vec-ref b 0))\n(def main () (peek (fill (vec-make 3 0) 5)))\n",
		},
	}
}

// AIR-L text of one source file at the given optimization flags, or a `(err . msg)` pair when emission fails.
// local
// !caps: !exec
func xatT21aEmit(cli string, comp string, path string, o2 bool) any {
	argv := func() any { if alTruthy(o2) { return []any{cli, "--compiler", comp, "--file", path, "-O2", "--emit-air-l"} }; return []any{cli, "--compiler", comp, "--file", path, "--emit-air-l"} }()
	res := sysExec(argv, "")
	if (alHead(res) == 0) {
		return alHead(alTail(res))
	} else {
		return alCons(alSym("err"), alCat(alHead(alTail(res)), nth(2, res)))
	}
}

// Compares one pair at one optimization level; returns nil on byte-identical AIR-L, else a failure message.
// local
// !caps: (!fs !exec)
func xatT21aChkOne(cli string, comp string, td string, pr []string, o2 bool) any {
	nm := alHead(pr)
	pa := xatPutFile(td, alCat("t21a_air_", alCat(nm, ".aln")), nth(1, pr))
	pb := xatPutFile(td, alCat("t21a_air_", alCat(nm, "_twin.aln")), nth(2, pr))
	a := xatT21aEmit(cli, comp, pa, o2)
	b := xatT21aEmit(cli, comp, pb, o2)
	lbl := alCat("Phase21 t21a_air_identity_", alCat(nm, func() any { if alTruthy(o2) { return " -O2" }; return " -O1" }()))
	if pairp(a) {
		return alCat(lbl, alCat(": newtype program failed: ", alTail(a)))
	} else if pairp(b) {
		return alCat(lbl, alCat(": twin failed: ", alTail(b)))
	} else if (!(alEqual(a, b))) {
		return alCat(lbl, ": AIR-L differs from the base-type twin")
	} else if (alEqual(nm, "f64") && (!(alTruthy(xatContains(a, "(func step ((m f64) (d f64)) -> (f64)"))))) {
		return alCat(lbl, ": step lost the unboxed f64 calling convention")
	} else {
		return nil
	}
}

// Runs the AIR identity gate over every pair at -O1 and -O2; returns nil or the first failure message.
// local
// !caps: (!fs !exec)
func xatT21aAirLoop(cli string, comp string, td string, prs [][]string, acc []any) any {
	if (prs == nil) {
		return xatFirstErr(reverse(acc))
	} else {
		return xatT21aAirLoop(
			cli,
			comp,
			td,
			alTail(prs),
			alCons(xatT21aChkOne(cli, comp, td, alHead(prs), true), alCons(xatT21aChkOne(cli, comp, td, alHead(prs), nil), acc)),
		)
	}
}

// Writes one multi-unit project (`(file . text)` pairs plus a manifest naming them in order) under `td/sub` with a
// fresh 0700 cache directory; returns `(manifest cache out)`.
// local
// !caps: (!fs !exec)
func xatT21aProject(td string, sub string, files []any) any {
	dir := xatPathJoin(td, sub)
	cache := xatPathJoin(dir, "cache")
	_mk := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"rm -rf \"$1\" && mkdir -p \"$2\" && chmod 700 \"$1\" \"$2\"",
			"_",
			dir,
			cache,
		},
		"",
	)
	_w := xatT21aWriteFiles(dir, files)
	man := xatPutFile(dir, "app.manifest", xatT21aManifestText(files, ""))
	return []any{man, cache, xatPathJoin(dir, "out_elf")}
}

// Writes each `(file . text)` pair under `dir`.
// local
// !caps: !fs
func xatT21aWriteFiles(dir string, files []any) any {
	if (files == nil) {
		return true
	} else {
		_p := xatPutFile(dir, alHead(alHead(files)), alTail(alHead(files)))
		return xatT21aWriteFiles(dir, alTail(files))
	}
}

// Manifest text naming every file of a project, one per line.
// local
func xatT21aManifestText(files []any, acc string) string {
	if (files == nil) {
		return acc
	} else {
		return xatT21aManifestText(alTail(files), alCat(acc, alCat(alHead(alHead(files)), "\n")))
	}
}

// Shared two-unit fixture: a module declaring and exporting a newtype plus a function over it.
// local
func xatT21aIdsUnit() string {
	return "(module ids (export UserId make-userid userid-val bump)\n  (newtype UserId i64)\n  (def bump ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1))))\n"
}

// Three-unit affine fixture: unit A declares `Buf`, unit B exports a `!Buf` updater, a bare-affine updater and a
// `&Buf` reader, unit C lends a `Buf` to the reader and then updates it in place.
// local
func xatT21aAffineUnits(main string) []any {
	return []any{
		alCons("bufs.aln", "(module bufs (export Buf make-buf buf-val)\n  (newtype Buf (!vec i64)))\n"),
		alCons("ops.aln", alCat("(module ops (export fill fill2 peek)\n  (import bufs)\n", alCat("  (def fill ((b !Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n", alCat("  (def fill2 ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 1 x)))\n", "  (def peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0)))\n")))),
		alCons("main.aln", main),
	}
}

// Cross-unit newtype builds (Section 7.1): two-unit ok and nominal rejection, a declaration-only unit, and the
// three-unit affine build with its double-use rejection.
// local
// !caps: (!fs !exec)
func xatT21aXifRun(cfg any, td any) any {
	linker := alGet(cfg, "linker")
	comp := alGet(cfg, "compiler")
	p1 := xatT21aProject(
		td,
		"t21a_xif_two_unit_ok",
		[]any{
			alCons("ids.aln", xatT21aIdsUnit()),
			alCons("main.aln", "(import ids)\n(def main () (userid-val (bump (make-userid 41))))\n"),
		},
	)
	p2 := xatT21aProject(
		td,
		"t21a_xif_two_unit_rej",
		[]any{
			alCons("ids.aln", xatT21aIdsUnit()),
			alCons("main.aln", "(import ids)\n(def main () (userid-val (bump 41)))\n"),
		},
	)
	p3 := xatT21aProject(
		td,
		"t21a_xif_decl_only_unit_ok",
		[]any{
			alCons("uid.aln", "(module uid (export UserId make-userid userid-val)\n  (newtype UserId i64))\n"),
			alCons("main.aln", "(import uid)\n(def- twice ((u UserId)) -> i64 (fx* 2 (userid-val u)))\n(def main () (twice (make-userid 21)))\n"),
		},
	)
	p4 := xatT21aProject(
		td,
		"t21a_xif_three_unit_affine_ok",
		xatT21aAffineUnits("(import bufs)\n(import ops)\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (peek (fill2 (fill b 9) 3)))))\n(def main () (run (make-buf (vec-make 3 5))))\n"),
	)
	p5 := xatT21aProject(
		td,
		"t21a_xif_three_unit_affine_rej",
		xatT21aAffineUnits("(import bufs)\n(import ops)\n(def- bad ((b Buf)) -> i64 (+ (peek (fill b 1)) (peek (fill b 2))))\n(def main () (bad (make-buf (vec-make 3 5))))\n"),
	)
	return xatChecks(
		_ok(
			linker(
				"--manifest",
				nth(0, p1),
				"--out-elf",
				nth(2, p1),
				"--compiler",
				comp,
				"--cache-dir",
				nth(1, p1),
				"--workers",
				"2",
			),
			("Built ")(),
			"Phase21 t21a_xif_two_unit_ok build",
		),
		xatCallOk(nth(2, p1), "main", "42", "Phase21 t21a_xif_two_unit_ok run"),
		_fail(
			linker(
				"--manifest",
				nth(0, p2),
				"--out-elf",
				nth(2, p2),
				"--compiler",
				comp,
				"--cache-dir",
				nth(1, p2),
				"--workers",
				"2",
			),
			("argument to ids/bump expected ids/userid, got i64")(),
			"Phase21 t21a_xif_two_unit nominal rejection",
		),
		_ok(
			linker(
				"--manifest",
				nth(0, p3),
				"--out-elf",
				nth(2, p3),
				"--compiler",
				comp,
				"--cache-dir",
				nth(1, p3),
				"--workers",
				"2",
			),
			("Built ")(),
			"Phase21 t21a_xif_decl_only_unit_ok build",
		),
		xatCallOk(nth(2, p3), "main", "42", "Phase21 t21a_xif_decl_only_unit_ok run"),
		_ok(
			linker(
				"--manifest",
				nth(0, p4),
				"--out-elf",
				nth(2, p4),
				"--compiler",
				comp,
				"--cache-dir",
				nth(1, p4),
				"--workers",
				"2",
			),
			("Built ")(),
			"Phase21 t21a_xif_three_unit_affine_ok build",
		),
		xatCallOk(nth(2, p4), "main", "14", "Phase21 t21a_xif_three_unit_affine_ok run"),
		_fail(
			linker(
				"--manifest",
				nth(0, p5),
				"--out-elf",
				nth(2, p5),
				"--compiler",
				comp,
				"--cache-dir",
				nth(1, p5),
				"--workers",
				"2",
			),
			("Uniqueness error")(),
			"Phase21 t21a_xif_three_unit affine double use",
		),
	)
}

// Flag-dependent newtype checks the regress corpus cannot express: refined constructors under `--check-contracts`,
// `--strict-types`, the carrier printed by `--macroexpand`, and first-class helpers of a declaration-only unit.
// local
// !caps: (!fs !exec)
func xatT21aFlagsRun(cfg any, td any) any {
	cli := alGet(cfg, "cli")
	comp := alGet(cfg, "compiler")
	linker := alGet(cfg, "linker")
	port := xatPutFile(
		td,
		"t21a_refined_contracts.aln",
		"(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n(def- mk ((n i64)) -> i64 (port-val (make-port n)))\n(def main () (list (mk 80) (mk 0)))\n",
	)
	strict := xatPutFile(
		td,
		"t21a_strict_types.aln",
		"(newtype UserId i64)\n(newtype (Id a) i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def- idv ((x (Id str))) -> i64 (id-val x))\n(def main () -> i64 (fx+ (userid-val (next (make-userid 41))) (idv (make-id 0))))\n",
	)
	mexp := xatPutFile(td, "t21a_macroexpand.aln", "(newtype Meters f64 len)\n(def main () 0)\n")
	big := xatPutFile(
		td,
		"t21a_bigint_guard.aln",
		"(newtype UserId i64)\n(def main () (make-userid 999999999999999999999999999999))\n",
	)
	dir := alGet(cfg, "dir")
	libd := func() any { if alEqual(dir, "src") { return "lib" }; return xatPathJoin(dir, "../lib") }()
	cimp := xatPutFile(
		td,
		"t21a_compat_import_ok.aln",
		"(import macros)\n(newtype Score i64)\n(def main () (score-val (make-score (when t 42))))\n",
	)
	cqual := xatPutFile(
		td,
		"t21a_compat_qualified_ok.aln",
		"(import macros :as m)\n(m/newtype Score i64)\n(macros/newtype Rank i64)\n(def main () (m/when t (+ (score-val (make-score 40)) (rank-val (make-rank 2)))))\n",
	)
	p2 := xatT21aProject(
		td,
		"t21a_xif_firstclass_module_helpers",
		[]any{
			alCons("a.aln", "(module ids (export UserId make-userid userid-val) (newtype UserId i64))\n"),
			alCons("b.aln", "(import ids)\n(def apply1 ((f (fn (i64) UserId)) (x i64)) -> UserId (funcall f x))\n(def main () (userid-val (apply1 make-userid 42)))\n"),
		},
	)
	p1 := xatT21aProject(
		td,
		"t21a_xif_firstclass_helpers",
		[]any{
			alCons("uid.aln", "(newtype UserId i64)\n"),
			alCons("main.aln", "(def main () (let ((f make-userid) (g userid-val)) (funcall g (funcall f 42))))\n"),
		},
	)
	return xatChecks(
		_fail(
			cli("--compiler", comp, "--check-contracts", "--file", port, "--run", "main"),
			("Contract violation")(),
			"Phase21 t21a_refined_contracts_trap (--check-contracts)",
		),
		_ok(
			cli("--compiler", comp, "--file", port, "--run", "main"),
			("(80 0)")(),
			"Phase21 t21a refined constructor without contracts",
		),
		_ok(
			cli("--compiler", comp, "--strict-types", "--file", strict, "--run", "main"),
			"42"(),
			"Phase21 t21a --strict-types",
		),
		_ok(
			cli("--compiler", comp, "--lib-dir", libd, "--file", cimp, "--run", "main"),
			"42"(),
			"Phase21 t21a_compat_import_ok",
		),
		_ok(
			cli("--compiler", comp, "--lib-dir", libd, "-O2", "--file", cqual, "--run", "main"),
			"42"(),
			"Phase21 t21a_compat_qualified_ok",
		),
		_ok(
			cli("--compiler", comp, "--file", mexp, "--macroexpand"),
			("(struct meters (len (__xa_ntbase f64)))")(),
			"Phase21 t21a --macroexpand prints the carrier",
		),
		_ok(
			linker(
				"--manifest",
				nth(0, p1),
				"--out-elf",
				nth(2, p1),
				"--compiler",
				comp,
				"--cache-dir",
				nth(1, p1),
				"--workers",
				"2",
			),
			("Built ")(),
			"Phase21 t21a first-class helpers of a declaration-only unit build",
		),
		xatCallOk(
			nth(2, p1),
			"main",
			"42",
			"Phase21 t21a first-class helpers of a declaration-only unit run",
		),
		_ok(
			linker(
				"--manifest",
				nth(0, p2),
				"--out-elf",
				nth(2, p2),
				"--compiler",
				comp,
				"--cache-dir",
				nth(1, p2),
				"--workers",
				"2",
			),
			("Built ")(),
			"Phase21 t21a first-class exported module helpers build",
		),
		xatCallOk(nth(2, p2), "main", "42", "Phase21 t21a first-class exported module helpers run"),
		_fail(
			cli("--compiler", comp, "--no-typecheck", "--file", big, "--run", "main"),
			("Runtime type error")(),
			"Phase21 t21a BigInt literal keeps the i64 guard (--no-typecheck)",
		),
		_exact(
			comp(
				"--call",
				"xa-nte-valid-meta-p",
				"--args",
				"((__xa_newtype_meta \"evil\" 0 () (__xa_ntwrap evil 1) \"val\" nil))",
			),
			"nil",
			"Phase21 t21a compiler rejects an XIF newtype record with an internal base",
		),
		_exact(
			comp(
				"--call",
				"xa-nte-valid-meta-p",
				"--args",
				"((__xa_newtype_meta \"Upper\" 0 () i64 \"val\" nil))",
			),
			"nil",
			"Phase21 t21a compiler rejects an XIF newtype record with an uppercase name",
		),
		_fail(
			comp(
				"--call",
				"xa-xao-unpack-extforms",
				"--args",
				"((nil ((xif-unit 0 t) (xif-meta (__xa_xif_feat \"t21\")) (xif-meta (__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)) (xif-unit 1 nil) (xif-meta (__xa_struct_meta \"holder\" 1 (1) 0 (userid) nil)))))",
			),
			("without the t21 marker")(),
			"Phase21 t21a unmarked struct record over a newtype",
		),
	)
}

// Phase 21 entry of Wave-T21 Pillar A: the zero-cost AIR identity gate, the cross-unit newtype builds and the
// flag-dependent checks.
// !caps: (!fs !exec)
func xatT21aRun(cfg any, td any) any {
	return alOr(
		xatT21aAirLoop(alGet(cfg, "cli"), alGet(cfg, "compiler"), td, xatT21aAirPairs(), nil),
		func() any {
			return alOr(
				xatT21aXifRun(cfg, td),
				func() any {
					return alOr(
						xatT21aFlagsRun(cfg, td),
						func() any {
							return alOr(
								xatT21aHelperRun(cfg, td),
								func() any {
									return alOr(
										xatT21aHelperXunitRun(cfg, td),
										func() any {
											return alOr(
												xatT21aStdXunitRun(cfg, td),
												func() any {
													return alOr(
														xatT21aHelperParityRun(cfg, td),
														func() any {
															return alOr(xatT21aAliasRun(cfg, td), func() any { return xatT21aExternRun(cfg, td) })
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

// Message of the generated-helper collision diagnostic for helper `h` of newtype `n`.
// local
func xatT21aClashMsg(h string, n string) string {
	return alCat("newtype: helper ", h, " of newtype ", n, " collides with another definition of ", h, " in this unit")
}

// Generated helper names are the newtype's own: the compiler and the evaluator both reject a unit that defines one
// again (a user `def` in either order, a struct accessor, an ADT constructor, another newtype's helper, a module
// `def`), since erasure rewrites every call of the name to the helper; an affine newtype generates no `<n>-p`.
// local
// !caps: (!fs !exec)
func xatT21aHelperRun(cfg any, td any) any {
	cli := alGet(cfg, "cli")
	comp := alGet(cfg, "compiler")
	ev := alGet(cfg, "eval")
	h1 := xatPutFile(
		td,
		"t21a_helper_redef_rej.aln",
		"(newtype UserId i64)\n(def userid-val ((x UserId)) -> str \"hello\")\n(def main () (len (userid-val (make-userid 5))))\n",
	)
	h2 := xatPutFile(
		td,
		"t21a_helper_redef_first_rej.aln",
		"(def make-userid ((x i64)) -> str \"hello\")\n(newtype UserId i64)\n(def main () (len (make-userid 5)))\n",
	)
	h3 := xatPutFile(
		td,
		"t21a_helper_struct_clash_rej.aln",
		"(newtype UserId i64)\n(struct Make (userid str))\n(def main () (make-userid (make-make \"s\")))\n",
	)
	h4 := xatPutFile(
		td,
		"t21a_helper_adt_clash_rej.aln",
		"(data Shape (Userid-with-val (r i64)))\n(newtype UserId i64)\n(def main () (userid-with-val 5))\n",
	)
	h5 := xatPutFile(
		td,
		"t21a_helper_nt_clash_rej.aln",
		"(newtype A-B str c)\n(newtype A i64 b-c)\n(def main () (a-b-c (make-a 5)))\n",
	)
	h6 := xatPutFile(
		td,
		"t21a_helper_module_redef_rej.aln",
		"(module acct (export UserId make-userid userid-p)\n  (newtype UserId i64)\n  (def userid-p ((u UserId)) -> str \"user\"))\n(import acct)\n(def main () (userid-p (make-userid 1)))\n",
	)
	h7 := xatPutFile(
		td,
		"t21a_helper_affine_pred_ok.aln",
		"(newtype Buf !i64-vec)\n(def buf-p ((x any)) -> str \"user\")\n(def main () (list (buf-p 1) (i64-vec-len (buf-val (make-buf (i64-vec-make 3 7))))))\n",
	)
	return xatChecks(
		_fail(
			cli("--compiler", comp, "--file", h1, "--run", "main"),
			(xatT21aClashMsg("userid-val", "userid"))(),
			"Phase21 t21a helper redefinition (compiler)",
		),
		_fail(
			cli("--compiler", comp, "--no-typecheck", "-O2", "--file", h1, "--run", "main"),
			(xatT21aClashMsg("userid-val", "userid"))(),
			"Phase21 t21a helper redefinition (compiler --no-typecheck -O2)",
		),
		_fail(
			ev("--eval-file", h1, "--call", "main"),
			(xatT21aClashMsg("userid-val", "userid"))(),
			"Phase21 t21a helper redefinition (evaluator)",
		),
		_fail(
			cli("--compiler", comp, "--file", h2, "--run", "main"),
			(xatT21aClashMsg("make-userid", "userid"))(),
			"Phase21 t21a helper defined before its newtype (compiler)",
		),
		_fail(
			ev("--eval-file", h2, "--call", "main"),
			(xatT21aClashMsg("make-userid", "userid"))(),
			"Phase21 t21a helper defined before its newtype (evaluator)",
		),
		_fail(
			cli("--compiler", comp, "--file", h3, "--run", "main"),
			(xatT21aClashMsg("make-userid", "userid"))(),
			"Phase21 t21a struct accessor named like a helper (compiler)",
		),
		_fail(
			ev("--eval-file", h3, "--call", "main"),
			(xatT21aClashMsg("make-userid", "userid"))(),
			"Phase21 t21a struct accessor named like a helper (evaluator)",
		),
		_fail(
			cli("--compiler", comp, "--file", h4, "--run", "main"),
			(xatT21aClashMsg("userid-with-val", "userid"))(),
			"Phase21 t21a ADT constructor named like a helper (compiler)",
		),
		_fail(
			ev("--eval-file", h4, "--call", "main"),
			(xatT21aClashMsg("userid-with-val", "userid"))(),
			"Phase21 t21a ADT constructor named like a helper (evaluator)",
		),
		_fail(
			cli("--compiler", comp, "--file", h5, "--run", "main"),
			(xatT21aClashMsg("a-b-c", "a"))(),
			"Phase21 t21a two newtypes generating one helper (compiler)",
		),
		_fail(
			ev("--eval-file", h5, "--call", "main"),
			(xatT21aClashMsg("a-b-c", "a"))(),
			"Phase21 t21a two newtypes generating one helper (evaluator)",
		),
		_fail(
			cli("--compiler", comp, "--file", h6, "--run", "main"),
			(xatT21aClashMsg("acct/userid-p", "acct/userid"))(),
			"Phase21 t21a module def named like a helper (compiler)",
		),
		_fail(
			ev("--eval-file", h6, "--call", "main"),
			(xatT21aClashMsg("acct/userid-p", "acct/userid"))(),
			"Phase21 t21a module def named like a helper (evaluator)",
		),
		_ok(
			cli("--compiler", comp, "-O2", "--file", h7, "--run", "main"),
			("(\"user\" 3)")(),
			"Phase21 t21a affine newtype leaves <n>-p free (compiler)",
		),
		_ok(
			ev("--eval-file", h7, "--call", "main"),
			("(\"user\" 3)")(),
			"Phase21 t21a affine newtype leaves <n>-p free (evaluator)",
		),
	)
}

// One two-unit project: unit `uid.aln` declares `UserId` (no module, so every unit sees its helpers) and `main.aln`
// is `main`; returns `(manifest cache out)`.
// local
// !caps: (!fs !exec)
func xatT21aUidProject(td string, sub string, main string) any {
	return xatT21aProject(
		td,
		sub,
		[]any{
			alCons("uid.aln", "(newtype UserId i64)\n(def mk ((n i64)) -> UserId (make-userid n))\n"),
			alCons("main.aln", main),
		},
	)
}

// Builds one project with `alien-link`.
// local
// !caps: !exec
func xatT21aLink(cfg any, p []any) any {
	return sysExec(
		[]any{
			alGet(cfg, "linker"),
			"--manifest",
			nth(0, p),
			"--out-elf",
			nth(2, p),
			"--compiler",
			alGet(cfg, "compiler"),
			"--cache-dir",
			nth(1, p),
			"--workers",
			"2",
		},
		"",
	)
}

// Nil when building project `p` fails with the helper collision diagnostic for helper `h` of `userid`, else a failure.
// local
// !caps: !exec
func xatT21aLinkClash(cfg any, p []any, h string, lbl string) any {
	res := xatT21aLink(cfg, p)
	out := alCat(alHead(alTail(res)), nth(2, res))
	if (alHead(res) == 0) {
		return alCat(lbl, ": expected a build failure, got rc 0")
	} else if (!(alTruthy(xatContains(out, xatT21aClashMsg(h, "userid"))))) {
		return alCat(lbl, ": missing the collision diagnostic in: ", xatTrunc(out, 200))
	} else {
		return nil
	}
}

// Nil when building project `p` fails with a diagnostic containing `msg`, else a failure message.
// local
// !caps: !exec
func xatT21aLinkMsg(cfg any, p []any, msg string, lbl string) any {
	res := xatT21aLink(cfg, p)
	out := alCat(alHead(alTail(res)), nth(2, res))
	if (alHead(res) == 0) {
		return alCat(lbl, ": expected a build failure, got rc 0")
	} else if (!(alTruthy(xatContains(out, msg)))) {
		return alCat(lbl, ": missing ", msg, " in: ", xatTrunc(out, 200))
	} else {
		return nil
	}
}

// Nil when project `p` builds and its `main` prints `want`, else a failure message.
// local
// !caps: !exec
func xatT21aLinkRun(cfg any, p []any, want string, lbl string) any {
	res := xatT21aLink(cfg, p)
	if (alHead(res) == 0) {
		return xatCallOk(nth(2, p), "main", want, alCat(lbl, " run"))
	} else {
		return alCat(lbl, " build: ", xatTrunc(alCat(alHead(alTail(res)), nth(2, res)), 200))
	}
}

// A generated struct, ADT or newtype helper that shadows a stdlib function overrides it in every unit linked with it,
// as a top-level `def` does: a sibling's call at the stdlib arity is the single-unit arity error instead of a runtime
// type error in the linked program, and the helper's own arity links (a struct accessor `get-or` was rejected).
// local
// !caps: (!fs !exec)
func xatT21aStdXunitRun(cfg any, td any) any {
	nt := "(newtype Get i64 or)\n(def mk ((n i64)) -> Get (make-get n))\n"
	st := "(struct Get (or i64))\n(def mk ((n i64)) -> Get (make-Get n))\n"
	am := "Arity mismatch: get-or expects 1 argument, got 3"
	p1 := xatT21aProject(
		td,
		"t21a_xunit_std_shadow_nt_rej",
		[]any{alCons("g.aln", nt), alCons("main.aln", "(def main () (get-or (put (map) 1 2) 1 9))\n")},
	)
	p2 := xatT21aProject(
		td,
		"t21a_xunit_std_shadow_third_rej",
		[]any{
			alCons("g.aln", nt),
			alCons("u.aln", "(def use-std () (get-or (map) 1 9))\n"),
			alCons("main.aln", "(def main () (use-std))\n"),
		},
	)
	p3 := xatT21aProject(
		td,
		"t21a_xunit_std_shadow_struct_rej",
		[]any{alCons("g.aln", st), alCons("main.aln", "(def main () (get-or (map) 1 9))\n")},
	)
	p4 := xatT21aProject(
		td,
		"t21a_xunit_std_shadow_adt_rej",
		[]any{
			alCons("g.aln", "(data Res (Get (or i64)) (Nope))\n"),
			alCons("main.aln", "(def main () (get-or (map) 1 9))\n"),
		},
	)
	p5 := xatT21aProject(
		td,
		"t21a_xunit_std_shadow_struct_ok",
		[]any{
			alCons("g.aln", st),
			alCons("main.aln", "(def main () (list (get-or (mk 5)) (get-or (make-Get 6))))\n"),
		},
	)
	p6 := xatT21aProject(
		td,
		"t21a_xunit_std_shadow_nt_ok",
		[]any{
			alCons("g.aln", nt),
			alCons("main.aln", "(def main () (list (get-or (mk 5)) (get-or (make-get 6))))\n"),
		},
	)
	p7 := xatT21aProject(
		td,
		"t21a_xunit_std_private_ok",
		[]any{
			alCons("g.aln", "(def- get-or ((x i64)) -> i64 x)\n(def mk () (get-or 1))\n"),
			alCons("main.aln", "(def main () (list (mk) (get-or (put (map) 1 2) 1 9)))\n"),
		},
	)
	return xatChecks(
		xatT21aLinkMsg(
			cfg,
			p1,
			am,
			"Phase21 t21a cross-unit newtype helper over a stdlib name, stdlib arity",
		),
		xatT21aLinkMsg(
			cfg,
			p2,
			am,
			"Phase21 t21a third-unit call at the stdlib arity of a shadowed name",
		),
		xatT21aLinkMsg(
			cfg,
			p3,
			am,
			"Phase21 t21a cross-unit struct accessor over a stdlib name, stdlib arity",
		),
		xatT21aLinkMsg(
			cfg,
			p4,
			am,
			"Phase21 t21a cross-unit ADT accessor over a stdlib name, stdlib arity",
		),
		xatT21aLinkRun(cfg, p5, "(5 6)", "Phase21 t21a cross-unit struct accessor over a stdlib name"),
		xatT21aLinkRun(cfg, p6, "(5 6)", "Phase21 t21a cross-unit newtype accessor over a stdlib name"),
		xatT21aLinkRun(cfg, p7, "(1 2)", "Phase21 t21a a def- over a stdlib name stays unit-private"),
	)
}

// Separately compiled units see every sibling newtype's helpers and erase their calls, so a `def-` (unit-private, no
// link-time duplicate) or `def` of an imported helper name is the same collision as in one unit, with or without a
// local newtype; a local newtype keeps the imported names, so an imported accessor still borrows.
// local
// !caps: (!fs !exec)
func xatT21aHelperXunitRun(cfg any, td any) any {
	p1 := xatT21aUidProject(
		td,
		"t21a_xunit_priv_acc_rej",
		"(def- userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n",
	)
	p2 := xatT21aUidProject(
		td,
		"t21a_xunit_priv_ctor_rej",
		"(def- make-userid ((x i64)) -> str \"hijack\")\n(def main () (len (make-userid 5)))\n",
	)
	p3 := xatT21aUidProject(
		td,
		"t21a_xunit_priv_pred_rej",
		"(def- userid-p ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-p (mk 5))))\n",
	)
	p4 := xatT21aUidProject(
		td,
		"t21a_xunit_pub_acc_rej",
		"(def userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n",
	)
	p5 := xatT21aUidProject(
		td,
		"t21a_xunit_local_nt_rej",
		"(newtype Other i64)\n(def- userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n",
	)
	p6 := xatT21aProject(
		td,
		"t21a_xunit_local_nt_borrow_ok",
		[]any{
			alCons("buf.aln", "(newtype Buf (!vec i64))\n"),
			alCons("main.aln", "(newtype Other i64)\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (vec-ref (buf-val b) 1))))\n(def main () (run (make-buf (vec-make 3 5))))\n"),
		},
	)
	r6 := xatT21aLink(cfg, p6)
	return xatChecks(
		xatT21aLinkClash(cfg, p1, "userid-val", "Phase21 t21a cross-unit def- of an imported accessor"),
		xatT21aLinkClash(
			cfg,
			p2,
			"make-userid",
			"Phase21 t21a cross-unit def- of an imported constructor",
		),
		xatT21aLinkClash(cfg, p3, "userid-p", "Phase21 t21a cross-unit def- of an imported predicate"),
		xatT21aLinkClash(cfg, p4, "userid-val", "Phase21 t21a cross-unit def of an imported accessor"),
		xatT21aLinkClash(
			cfg,
			p5,
			"userid-val",
			"Phase21 t21a cross-unit def- of an imported accessor next to a local newtype",
		),
		func() any { if (alHead(r6) == 0) { return nil }; return alCat("Phase21 t21a cross-unit borrow next to a local newtype build: ", xatTrunc(alCat(alHead(alTail(r6)), nth(2, r6)), 200)) }(),
		xatCallOk(
			nth(2, p6),
			"main",
			"10",
			"Phase21 t21a cross-unit borrow next to a local newtype run",
		),
	)
}

// Compiler and evaluator agree on the remaining helper cases: a newtype whose constructor and accessor share a name,
// helpers shadowing stdlib functions, an affine base reached through a type alias (an alias naming a newtype stands for
// that newtype, so `Buf` over it is affine and leaves `buf-p` free) and an extern-c binding named like a helper (the
// `--out-obj` error).
// local
// !caps: (!fs !exec)
func xatT21aHelperParityRun(cfg any, td any) any {
	cli := alGet(cfg, "cli")
	comp := alGet(cfg, "compiler")
	ev := alGet(cfg, "eval")
	s1 := xatPutFile(
		td,
		"t21a_helper_self_clash_rej.aln",
		"(newtype Make i64 make)\n(def main () (make-make (make-make 5)))\n",
	)
	s2 := xatPutFile(
		td,
		"t21a_helper_self_clash_refined_rej.aln",
		"(newtype Make (i64 p (> p 0)) make)\n(def main () (make-make 5))\n",
	)
	g1 := xatPutFile(
		td,
		"t21a_helper_std_shadow_ok.aln",
		"(newtype Get i64 or)\n(newtype Try i64 parse-lisp)\n(def main () (list (get-or (make-get 42)) (try-parse-lisp (make-try 7))))\n",
	)
	a1 := xatPutFile(
		td,
		"t21a_helper_alias_affine_ok.aln",
		"(type MyVec !i64-vec)\n(newtype Buf MyVec)\n(newtype Buf2 Buf)\n(def buf-p ((x any)) -> str \"ok\")\n(def buf2-p ((x any)) -> str \"ok2\")\n(def- fill ((b !Buf)) -> Buf (make-buf (i64-vec-set (buf-val b) 0 9)))\n(def main () (list (buf-p 1) (buf2-p 2) (i64-vec-ref (buf-val (fill (make-buf (i64-vec-make 3 7)))) 0)))\n",
	)
	a2 := xatPutFile(
		td,
		"t21a_helper_alias_newtype_ok.aln",
		"(newtype Inner !i64-vec)\n(type Al Inner)\n(newtype Buf Al)\n(def buf-p ((x any)) -> str \"ok\")\n(def main () (buf-p 1))\n",
	)
	x1 := xatPutFile(
		td,
		"t21a_helper_extern_c_rej.aln",
		"(newtype UserId i64)\n(extern-c userid-val \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n",
	)
	xm := "FFI error: extern-c binding userid-val collides with a defined function"
	return xatChecks(
		_fail(
			cli("--compiler", comp, "--file", s1, "--run", "main"),
			(xatT21aClashMsg("make-make", "make"))(),
			"Phase21 t21a helper self-collision (compiler)",
		),
		_fail(
			ev("--eval-file", s1, "--call", "main"),
			(xatT21aClashMsg("make-make", "make"))(),
			"Phase21 t21a helper self-collision (evaluator)",
		),
		_fail(
			cli("--compiler", comp, "--file", s2, "--run", "main"),
			(xatT21aClashMsg("make-make", "make"))(),
			"Phase21 t21a refined helper self-collision (compiler)",
		),
		_fail(
			ev("--eval-file", s2, "--call", "main"),
			(xatT21aClashMsg("make-make", "make"))(),
			"Phase21 t21a refined helper self-collision (evaluator)",
		),
		_ok(
			cli("--compiler", comp, "--file", g1, "--run", "main"),
			("(42 7)")(),
			"Phase21 t21a helpers shadowing stdlib names (compiler)",
		),
		_ok(
			cli("--compiler", comp, "-O2", "--file", g1, "--run", "main"),
			("(42 7)")(),
			"Phase21 t21a helpers shadowing stdlib names (compiler -O2)",
		),
		_ok(
			ev("--eval-file", g1, "--call", "main"),
			("(42 7)")(),
			"Phase21 t21a helpers shadowing stdlib names (evaluator)",
		),
		_ok(
			cli("--compiler", comp, "--file", a1, "--run", "main"),
			("(\"ok\" \"ok2\" 9)")(),
			"Phase21 t21a affine newtype through an alias (compiler)",
		),
		_ok(
			ev("--eval-file", a1, "--call", "main"),
			("(\"ok\" \"ok2\" 9)")(),
			"Phase21 t21a affine newtype through an alias (evaluator)",
		),
		_ok(
			cli("--compiler", comp, "--file", a2, "--run", "main"),
			"\"ok\""(),
			"Phase21 t21a alias naming an affine newtype (compiler)",
		),
		_ok(
			ev("--eval-file", a2, "--call", "main"),
			"\"ok\""(),
			"Phase21 t21a alias naming an affine newtype (evaluator)",
		),
		_fail(
			cli(
				"--compiler",
				comp,
				"--file",
				x1,
				"--out-obj",
				xatPathJoin(td, "t21a_helper_extern_c_rej.o"),
			),
			xm(),
			"Phase21 t21a extern-c named like a helper (compiler --out-obj)",
		),
		_fail(
			ev("--eval-file", x1, "--call", "main"),
			xm(),
			"Phase21 t21a extern-c named like a helper (evaluator)",
		),
	)
}

// A `(type U UserId)` alias stands for the newtype itself in every type position: parameters, returns, struct and
// ADT fields, nested aliases and module exports keep `U` nominal, and an alias of an affine newtype stays affine (a
// double use is the uniqueness error of the newtype, `!Buf` over it updates in place); the compiler used to read it
// as the newtype's carrier struct (`expected userid, got struct:userid`).
// local
// !caps: (!fs !exec)
func xatT21aAliasRun(cfg any, td any) any {
	cli := alGet(cfg, "cli")
	comp := alGet(cfg, "compiler")
	ev := alGet(cfg, "eval")
	n1 := xatPutFile(
		td,
		"t21a_alias_nominal_ok.aln",
		alCat("(newtype UserId i64)\n(type U UserId)\n(type (Pr a) (pair U a))\n(struct Box (u U))\n(data Sh (Ci (r U)) (No))\n", alCat("(module acct (export Id2 Id2b make-id2 id2-val) (newtype Id2 i64) (type Id2b Id2))\n(import acct)\n", alCat("(def f ((x U) (p (Pr str))) -> U (make-userid (+ (userid-val x) (userid-val (car p)))))\n(def g ((x Id2b)) -> i64 (id2-val x))\n", "(def main () (list (userid-val (f (make-userid 1) (cons (make-userid 2) \"s\"))) (userid-val (Box-u (make-Box (make-userid 4)))) (match (Ci (make-userid 5)) ((Ci r) (userid-val r)) ((No) 0)) (g (make-id2 6))))\n"))),
	)
	n2 := xatPutFile(
		td,
		"t21a_alias_nominal_rej.aln",
		"(newtype UserId i64)\n(type U UserId)\n(def f ((x U)) -> i64 (userid-val x))\n(def main () (f 5))\n",
	)
	n3 := xatPutFile(
		td,
		"t21a_alias_affine_reuse_rej.aln",
		"(newtype Inner !i64-vec)\n(type Al Inner)\n(def f ((x Al)) -> (list i64) (let ((y x)) (list (i64-vec-ref (inner-val x) 0) (i64-vec-ref (inner-val y) 0))))\n(def main () (f (make-inner (i64-vec-make 3 7))))\n",
	)
	n4 := xatPutFile(
		td,
		"t21a_alias_affine_chain_ok.aln",
		"(newtype Inner !i64-vec)\n(type Al Inner)\n(newtype Buf Al)\n(def- fill ((b !Buf)) -> Buf (make-buf (make-inner (i64-vec-set (inner-val (buf-val b)) 0 9))))\n(def main () (i64-vec-ref (inner-val (buf-val (fill (make-buf (make-inner (i64-vec-make 3 7)))))) 0))\n",
	)
	return xatChecks(
		_ok(
			cli("--compiler", comp, "--file", n1, "--run", "main"),
			("(3 4 5 6)")(),
			"Phase21 t21a alias of a newtype (compiler)",
		),
		_ok(
			cli("--compiler", comp, "-O2", "--file", n1, "--run", "main"),
			("(3 4 5 6)")(),
			"Phase21 t21a alias of a newtype (compiler -O2)",
		),
		_ok(
			ev("--eval-file", n1, "--call", "main"),
			("(3 4 5 6)")(),
			"Phase21 t21a alias of a newtype (evaluator)",
		),
		_fail(
			cli("--compiler", comp, "--file", n2, "--run", "main"),
			("argument to f expected userid, got i64")(),
			"Phase21 t21a alias of a newtype stays nominal",
		),
		_fail(
			cli("--compiler", comp, "--file", n3, "--run", "main"),
			("Uniqueness error: use after consume of x")(),
			"Phase21 t21a alias of an affine newtype keeps its uniqueness",
		),
		_ok(
			cli("--compiler", comp, "-O2", "--file", n4, "--run", "main"),
			"9"(),
			"Phase21 t21a affine newtype over an alias (compiler)",
		),
		_ok(
			ev("--eval-file", n4, "--call", "main"),
			"9"(),
			"Phase21 t21a affine newtype over an alias (evaluator)",
		),
	)
}

// FFI validation rejects an extern-c binding named like any function the unit defines, in either order: a `def`, a
// struct, ADT or newtype helper, or a public stdlib function; `alien-eval` raises the compiler's `--out-obj` error for
// each (it used to accept every case but the newtype helper).
// local
// !caps: (!fs !exec)
func xatT21aExternRun(cfg any, td any) any {
	cli := alGet(cfg, "cli")
	comp := alGet(cfg, "compiler")
	ev := alGet(cfg, "eval")
	cases := []any{
		[]any{
			"def",
			"foo",
			"(def foo ((x i64)) -> i64 x)\n(extern-c foo \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n",
		},
		[]any{
			"def_after",
			"foo",
			"(extern-c foo \"my_c_fn\" ((x i64)) -> i64)\n(def foo ((x i64)) -> i64 x)\n(def main () 42)\n",
		},
		[]any{
			"struct",
			"p-x",
			"(struct P (x i64))\n(extern-c p-x \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n",
		},
		[]any{
			"adt",
			"circle",
			"(data Sh (Circle (r i64)) (Sq (s i64)))\n(extern-c circle \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n",
		},
		[]any{
			"std",
			"vec-get-or",
			"(extern-c vec-get-or \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n",
		},
	}
	return xatT21aExternLoop(cli, comp, ev, td, cases, nil)
}

// One compiler `--out-obj` and one evaluator check per `(tag name source)` case of `xat-t21a-extern-run`.
// local
// !caps: (!fs !exec)
func xatT21aExternLoop(cli string, comp string, ev string, td string, cases any, acc []any) any {
	if (cases == nil) {
		return xatFirstErr(reverse(acc))
	} else {
		c := alHead(cases)
		f := xatPutFile(td, alCat("t21a_extern_c_", alCat(alHead(c), "_rej.aln")), nth(2, c))
		msg := alCat("FFI error: extern-c binding ", alCat(nth(1, c), " collides with a defined function"))
		lbl := alCat("Phase21 t21a extern-c named like a ", alHead(c))
		return xatT21aExternLoop(
			cli,
			comp,
			ev,
			td,
			alTail(cases),
			alCons(xatChecks(
				_fail(
					cli("--compiler", comp, "--file", f, "--out-obj", alCat(f, ".o")),
					msg(),
					alCat(lbl, " (compiler --out-obj)"),
				),
				_fail(ev("--eval-file", f, "--call", "main"), msg(), alCat(lbl, " (evaluator)")),
			), acc),
		)
	}
}

// Phase 0 Wave-T21 source guard: compiler modules stay Stage-0 compliant, so no top-level form of the assembled
// compiler may be a `newtype` declaration (Stage-0 rejects a reached one); returns nil or a diagnostic.
func xatPhase0T21aGuard(forms any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		(!(alHead(alHead(forms)) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(alHead(forms)))), "newtype")) {
		return "compiler modules may not use Wave-T21 forms: a (newtype ...) declaration was found"
	} else {
		return xatPhase0T21aGuard(alTail(forms))
	}
}

