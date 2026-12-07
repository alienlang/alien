// [Alien pure view (go) | 13 fns, 0 structs | 8 effectful]
// effects: sys-exec=2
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
			return alOr(xatT21aXifRun(cfg, td), func() any { return xatT21aFlagsRun(cfg, td) })
		},
	)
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

