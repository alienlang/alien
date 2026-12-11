// [Alien pure view (go) | 53 fns, 0 structs | 24 effectful]
// effects: sys-exec=7, spawn=1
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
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
func alList(xs ...any) []any { return xs }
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Strict --only parsing: decimal digits only, 1-2 chars, and < total phases (24).
// Check that a CLI argument string consists solely of ASCII decimal digits.
func xatAllDigits(s any, idx any, n any) any {
	if (idx >= n) {
		return true
	} else if ((alAt(s, idx) >= 48) && (alAt(s, idx) <= 57)) {
		return xatAllDigits(s, alWrap((idx + 1)), n)
	} else {
		return nil
	}
}

// Validate and store `--only N` (strictly 0..23).
func xatParseOnly(cfg any, v any) any {
	if ((alLen(v) > 0) && (alLen(v) <= 2) && alTruthy(xatAllDigits(v, 0, alLen(v))) && (alInt(v) < 24)) {
		return alPut(cfg, "only", alInt(v))
	} else {
		return alPut(cfg, "bad-arg", alCat("--only expects a phase number 0..23, got '", xatTrunc(v, 40), "'"))
	}
}

// Validate and store `--jobs N` (strictly 1..64).
func xatParseJobs(cfg any, v any) any {
	if ((alLen(v) > 0) && (alLen(v) <= 2) && alTruthy(xatAllDigits(v, 0, alLen(v)))) {
		n := alInt(v)
		if ((n >= 1) && (n <= 64)) {
			return alPut(cfg, "jobs", n)
		} else {
			return alPut(cfg, "bad-arg", alCat("--jobs expects an integer 1..64, got '", xatTrunc(v, 40), "'"))
		}
	} else {
		return alPut(cfg, "bad-arg", alCat("--jobs expects an integer 1..64, got '", xatTrunc(v, 40), "'"))
	}
}

// Check integer membership in a phase-number list (for duplicate detection and Phase 6 cookie checks).
func xatIntInList(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if (x == alHead(xs)) {
		return true
	} else {
		return xatIntInList(x, alTail(xs))
	}
}

// Parse a comma-separated `--phases` list, rejecting out-of-range or duplicate phase numbers.
func xatParsePhasesLoop(s any, acc any) any {
	c := stringFind(s, ",", 0)
	tok := func() any { if (c < 0) { return s }; return alSub(s, 0, c) }()
	if (!((alLen(tok) > 0) &&
		(alLen(tok) <= 2) &&
		alTruthy(xatAllDigits(tok, 0, alLen(tok))) &&
		(alInt(tok) < 24))) {
		return alCons(alCat("--phases expects comma-separated numbers 0..23, got '", xatTrunc(s, 40), "'"), nil)
	} else {
		p := alInt(tok)
		if alTruthy(xatIntInList(p, acc)) {
			return alCons(alCat("--phases contains duplicate phase ", alStr(p)), nil)
		} else if (c < 0) {
			return alCons(nil, reverse(alCons(p, acc)))
		} else {
			return xatParsePhasesLoop(alSub(s, alWrap((c + 1)), alLen(s)), alCons(p, acc))
		}
	}
}

// Parse `--phases LIST` into the config map or record a `bad-arg` usage error.
func xatParsePhases(cfg any, v any) any {
	res := xatParsePhasesLoop(v, nil)
	if (!(alHead(res) == nil)) {
		return alPut(cfg, "bad-arg", alHead(res))
	} else {
		return alPut(cfg, "phases", alTail(res))
	}
}

// Parse all CLI flags (`--dir`, `--compiler`, `--eval`, `--linker`, `--cli`, `--only`, `--phases`, `--jobs`, `--worker`, etc.).
func xatParseArgsLoop(args any, cfg any) any {
	if ((args == nil) || alTruthy(alGet(cfg, "bad-arg"))) {
		return cfg
	} else {
		a := alHead(args)
		rem := alTail(args)
		if (alTruthy(member(
				a,
				[]any{
					"--dir",
					"--compiler",
					"--eval",
					"--linker",
					"--cli",
					"--only",
					"--phases",
					"--jobs",
					"--skip-out",
					"--summary-out",
					"--work-dir",
					"--regress-dir",
				},
			)) &&
			((rem == nil) ||
				alEqual(alHead(rem), "") ||
				alTruthy(xatStartswith(alHead(rem), "--")) ||
				alEqual(alHead(rem), "-h"))) {
			return alPut(cfg, "bad-arg", alCat("missing value for ", a))
		} else if (alEqual(a, "--dir") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "dir", alHead(rem)))
		} else if (alEqual(a, "--compiler") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "compiler", alHead(rem)))
		} else if (alEqual(a, "--eval") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "eval", alHead(rem)))
		} else if (alEqual(a, "--linker") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "linker", alHead(rem)))
		} else if (alEqual(a, "--cli") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "cli", alHead(rem)))
		} else if (alEqual(a, "--only") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), xatParseOnly(cfg, alHead(rem)))
		} else if (alEqual(a, "--jobs") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), xatParseJobs(cfg, alHead(rem)))
		} else if (alEqual(a, "--phases") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), xatParsePhases(cfg, alHead(rem)))
		} else if alEqual(a, "--worker") {
			return xatParseArgsLoop(rem, alPut(cfg, "worker", true))
		} else if alEqual(a, "--skip-bootstrap") {
			return xatParseArgsLoop(rem, alPut(cfg, "skip-bootstrap", true))
		} else if (alEqual(a, "--skip-out") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "skip-out", alHead(rem)))
		} else if (alEqual(a, "--summary-out") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "summary-out", alHead(rem)))
		} else if (alEqual(a, "--work-dir") && pairp(rem)) {
			return xatParseArgsLoop(
				alTail(rem),
				func() any { if ((alLen(alHead(rem)) > 1) && (alAt(alHead(rem), 0) == 47)) { return alPut(cfg, "work-dir", alHead(rem)) }; return alPut(cfg, "bad-arg", alCat("--work-dir expects an absolute path, got '", xatTrunc(alHead(rem), 60), "'")) }(),
			)
		} else if (alEqual(a, "--regress-dir") && pairp(rem)) {
			return xatParseArgsLoop(alTail(rem), alPut(cfg, "regress-dir", alHead(rem)))
		} else if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xatParseArgsLoop(rem, alPut(cfg, "help", true))
		} else {
			return xatParseArgsLoop(
				rem,
				alPut(cfg, "bad-arg", alCat("unknown or incomplete argument '", xatTrunc(a, 60), "'")),
			)
		}
	}
}

// Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`.
func xatParseArgs(args any) any {
	cfg := xatParseArgsLoop(args, xatDefaultCfg())
	if (!(alGet(cfg, "bad-arg") == nil)) {
		return cfg
	} else if ((alGet(cfg, "only") >= 0) && (!(alGet(cfg, "phases") == nil))) {
		return alPut(cfg, "bad-arg", "--only and --phases cannot be combined")
	} else if ((!(alGet(cfg, "skip-bootstrap") == nil)) && (alGet(cfg, "only") == 2)) {
		return alPut(cfg, "bad-arg", "--skip-bootstrap cannot be combined with --only 2")
	} else {
		return cfg
	}
}

// Create a private 0700 run directory under the requested parent or the system temp root.
// !caps: !exec
func xatMktempDir(parent any) any {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			alCat("PATH=/usr/bin:/bin; umask 077; d=$1; ", "if [ -n \"$d\" ]; then mkdir -p \"$d\" || exit 1; else d=${TMPDIR:-/tmp}; fi; ", "case $d in /*) ;; *) d=$PWD/$d ;; esac; mktemp -d \"$d/xa_self_test.XXXXXXXX\""),
			"sh",
			parent,
		},
		"",
	)
	rc := nth(0, ex)
	td := xatRstripNl(nth(1, ex))
	if ((rc == 0) && (alLen(td) > 0) && (alAt(td, 0) == 47)) {
		return alCons(true, td)
	} else {
		return alCons(nil, alCat("Could not create private temp dir: ", xatTrim(nth(2, ex))))
	}
}

// Run the native phase subset and mark Linux-only or otherwise unported coverage separately.
// !caps: (!io !fs !exec)
func xatDarwinPhase(n any, cfg any, td any) any {
	phase := alStr(n)
	label := alCat("Phase ", phase, ": Linux ELF/kernel or unported fixtures")
	appendFile(xatPathJoin(td, "skips.log"), alCat("Darwin|", label, "\n"))
	if (!(alTruthy(xatIntInList(n, []any{1, 6, 7, 8, 9, 17, 18, 19, 21})))) {
		return alSym("xat-skipped")
	} else {
		root := xatSlRoot(alGet(cfg, "dir"))
		cwd := sysGetcwd()
		r := sysExec(
			[]any{
				"/bin/sh",
				"-c",
				"cd \"$1\" || exit; shift; exec \"$@\"",
				"sh",
				root,
				"build/alien-run",
				"--lib-dir",
				"lib",
				"tests/multi_target/darwin_portable_test.aln",
				"--",
				phase,
				td,
				xatDmAbs(alGet(cfg, "compiler"), cwd),
				xatDmAbs(alGet(cfg, "eval"), cwd),
				xatDmAbs(alGet(cfg, "cli"), cwd),
			},
			"",
		)
		if alEqual(alHead(alTail(r)), "") {
			_ = nil
		} else {
			print(xatRstripNl(alHead(alTail(r))))
		}
		if (alHead(r) == 0) {
			return nil
		} else {
			return alCat("Darwin Phase ", phase, " failed (rc=", alStr(alHead(r)), "): ", nth(2, r))
		}
	}
}

// Dispatch phase index 0..23, using the native Mach-O subset instead of executing Linux ELF fixtures on Darwin.
// !caps: (!io !fs !net !exec !actors !try)
func xatRunPhaseN(n any, cfg any, td any, pexp any) any {
	if (n == 0) {
		return alValues(xatRunPhase0(cfg), pexp)
	} else if alTruthy(alGet(cfg, "darwin")) {
		return alValues(xatDarwinPhase(n, cfg, td), pexp)
	} else if (n == 1) {
		return xatRunPhase1(cfg, td)
	} else if (n == 2) {
		return alValues(xatRunPhase2(cfg, td), pexp)
	} else if (n == 3) {
		if alEqual(pexp, "") {
			return alValues(func() any {
				xatSkip("Phase 1 parity result", "Phase 3 (depends on a passing Phase 1)", td)
				return alSym("xat-skipped")
			}(), pexp)
		} else {
			return alValues(xatRunPhase3(cfg, td, pexp), pexp)
		}
	} else if (n == 4) {
		return alValues(xatRunPhase4(cfg, td), pexp)
	} else if (n == 5) {
		return alValues(xatRunPhase5(cfg, td), pexp)
	} else if (n == 6) {
		return alValues(xatRunPhase6(cfg, td), pexp)
	} else if (n == 7) {
		return alValues(xatRunPhase7(cfg, td), pexp)
	} else if (n == 8) {
		return alValues(xatRunPhase8(cfg, td), pexp)
	} else if (n == 9) {
		return alValues(xatRunPhase9(cfg, td), pexp)
	} else if (n == 10) {
		return alValues(xatRunPhase10(cfg, td), pexp)
	} else if (n == 11) {
		return alValues(xatRunPhase11(cfg, td), pexp)
	} else if (n == 12) {
		return alValues(xatRunPhase12(cfg, td), pexp)
	} else if (n == 13) {
		return alValues(xatRunPhase13(cfg, td), pexp)
	} else if (n == 14) {
		return alValues(xatRunPhase14(cfg, td), pexp)
	} else if (n == 15) {
		return alValues(xatRunPhase15(cfg, td), pexp)
	} else if (n == 16) {
		return alValues(xatRunPhase16(cfg, td), pexp)
	} else if (n == 17) {
		return alValues(xatRunPhase17(cfg, td), pexp)
	} else if (n == 18) {
		return alValues(xatRunPhase18(cfg, td), pexp)
	} else if (n == 19) {
		return alValues(xatRunPhase19(cfg, td), pexp)
	} else if (n == 20) {
		return alValues(xatRunPhase20(cfg, td), pexp)
	} else if (n == 21) {
		return alValues(xatRunPhase21(cfg, td), pexp)
	} else if (n == 22) {
		return alValues(xatRunSecToolchain(cfg, td), pexp)
	} else {
		return alValues(xatRunRegress(cfg, td), pexp)
	}
}

// Return the total number of self-test phases (24: Phases 0..23).
func xatTotalPhases() any {
	return 24
}

// Return the ordered list of all phase numbers `0..23`.
func xatAllPhaseNums() any {
	return []any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23}
}

// Ensure phase 1 produces its parity data before phase 3 when both are requested.
func xatOrderPhaseDeps(phases any, defer3 any) any {
	if (phases == nil) {
		return nil
	} else if (alHead(phases) == 1) {
		if alTruthy(defer3) {
			return alCons(1, alCons(3, alTail(phases)))
		} else {
			return phases
		}
	} else if ((alHead(phases) == 3) && alTruthy(xatIntInList(1, alTail(phases)))) {
		return xatOrderPhaseDeps(alTail(phases), true)
	} else {
		return alCons(alHead(phases), xatOrderPhaseDeps(alTail(phases), defer3))
	}
}

// Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
func xatSelectedPhases(cfg any) any {
	if (alGet(cfg, "only") >= 0) {
		return []any{alGet(cfg, "only")}
	} else if (!(alGet(cfg, "phases") == nil)) {
		return xatOrderPhaseDeps(alGet(cfg, "phases"), nil)
	} else {
		return xatAllPhaseNums()
	}
}

// Pretty-print each `tool|label` record from `skips.log` in the final test summary (tool "=": a forwarded child skip,
// printed verbatim).
// !caps: (!io)
func xatPrintSkipsLoop(s any, idx any, n any) any {
	if (idx >= n) {
		return nil
	} else {
		nl := stringFind(s, "\n", idx)
		end := func() any { if (nl < 0) { return n }; return nl }()
		line := alSub(s, idx, end)
		bar := stringFind(line, "|", 0)
		if (bar < 0) {
			_ = nil
		} else {
			tool := alSub(line, 0, bar)
			label := alSub(line, alWrap((bar + 1)), alLen(line))
			print(
				alCat("  [SKIP] ", label, func() any {
					if alEqual(tool, "Darwin") {
						return " on Darwin"
					} else if alEqual(tool, "=") {
						return ""
					} else {
						return alCat(": ", tool, " not found")
					}
				}()),
			)
		}
		return xatPrintSkipsLoop(s, alWrap((end + 1)), n)
	}
}

// Runs selected phases sequentially, threading Phase 1 parity output into Phase 3.
// A phase that returns the symbol xat-skipped (never a list/string, which are failure values) executed nothing: it counts as SKIPPED, never as passed.
// A passing phase during which skips.log grew counts as passed-with-skips.
// Returns (list npass fail-list nphase-with-skips nphase-skipped).
// Count the total number of `[SKIP]` entries logged so far in a temp directory.
// !caps: !fs
func xatSkipCount(td any) any {
	sk := xatReadSkips(td)
	return xatCountLinesLoop(sk, 0, alLen(sk), 0)
}

// Execute a selected list of phases sequentially, threading Phase 1 parity output into Phase 3 and tracking skips/failures.
// !caps: (!io !fs !net !exec !actors !try)
func xatRunPhaseList(phases any, cfg any, td any, pexp any, npass any, fails any, nws any, nps any) any {
	if (phases == nil) {
		return []any{npass, reverse(fails), nws, nps}
	} else {
		n := alHead(phases)
		sk0 := xatSkipCount(td)
		e, pe2 := func() any {
	if ((n == 2) && (!(alGet(cfg, "skip-bootstrap") == nil))) {
		xatSkip("=", "Phase 2: omitted via --skip-bootstrap", td)
		return alValues(alSym("xat-skipped"), pexp)
	} else {
		return xatRunPhaseN(n, cfg, td, pexp)
	}
}()
		pexp2 := func() any { if (n == 1) { return pe2 }; return pexp }()
		if (e == nil) {
			return xatRunPhaseList(
				alTail(phases),
				cfg,
				td,
				pexp2,
				alWrap((npass + 1)),
				fails,
				func() any { if (xatSkipCount(td) > sk0) { return alWrap((nws + 1)) }; return nws }(),
				nps,
			)
		} else if alEq(e, alSym("xat-skipped")) {
			print(alCat("  [SKIP] Phase ", alStr(n), " executed nothing"))
			return xatRunPhaseList(alTail(phases), cfg, td, pexp2, npass, fails, nws, alWrap((nps + 1)))
		} else {
			print(alCat("  [FAIL] ", e))
			return xatRunPhaseList(alTail(phases), cfg, td, pexp2, npass, alCons(e, fails), nws, nps)
		}
	}
}

// Print each accumulated failure message under the final `Failed phases:` summary.
// !caps: !io
func xatPrintFails(fails any) any {
	if (fails == nil) {
		return nil
	} else {
		print(alCat("  [FAIL] ", alHead(fails)))
		return xatPrintFails(alTail(fails))
	}
}

// Replace newlines with spaces so multi-line failure diagnostics fit one line per entry in worker summary files.
func xatFlattenStrLoop(s any, idx any, n any, acc any) any {
	if (idx >= n) {
		return stringJoin(reverse(acc), " ")
	} else {
		nl := stringFind(s, "\n", idx)
		if (nl < 0) {
			return stringJoin(reverse(alCons(alSub(s, idx, n), acc)), " ")
		} else {
			return xatFlattenStrLoop(s, alWrap((nl + 1)), n, alCons(alSub(s, idx, nl), acc))
		}
	}
}

// Remove CR bytes before flattening a failure string for single-line summary serialization.
func xatStripCrLoop(s any, idx any, n any, acc any) any {
	if (idx >= n) {
		return stringJoin(reverse(acc), "")
	} else {
		cr := stringFind(s, "\r", idx)
		if (cr < 0) {
			return stringJoin(reverse(alCons(alSub(s, idx, n), acc)), "")
		} else {
			return xatStripCrLoop(s, alWrap((cr + 1)), n, alCons(alSub(s, idx, cr), acc))
		}
	}
}

// Normalize a failure message to a single non-empty trimmed line for worker summary handoff.
func xatFlattenFail(s any) any {
	s2 := xatStripCrLoop(s, 0, alLen(s), nil)
	flat := xatTrim(xatFlattenStrLoop(s2, 0, alLen(s2), nil))
	if alEqual(flat, "") {
		return "(empty failure)"
	} else {
		return flat
	}
}

// Flatten every failure string in a list for writing to `--summary-out`.
func xatMapFlattenFails(fails any, acc any) any {
	if (fails == nil) {
		return reverse(acc)
	} else {
		return xatMapFlattenFails(alTail(fails), alCons(xatFlattenFail(alHead(fails)), acc))
	}
}

// Persist a parallel phase worker's skips and pass/skip/fail summary to `--skip-out` and `--summary-out`.
// !caps: !fs
func xatWriteWorkerOuts(cfg any, skips any, npass any, nws any, nps any, fails any) any {
	skipOut := alGet(cfg, "skip-out")
	sumOut := alGet(cfg, "summary-out")
	if ((!(skipOut == nil)) && (!(alEqual(skipOut, "")))) {
		writeFile(skipOut, skips)
	}
	if ((!(sumOut == nil)) && (!(alEqual(sumOut, "")))) {
		hdr := []any{alStr(npass), alStr(nws), alStr(nps)}
		lines := xatAppendList(hdr, xatMapFlattenFails(fails, nil))
		return writeFile(sumOut, alCat(stringJoin(lines, "\n"), "\n"))
	} else {
		return nil
	}
}

// Write worker outputs or print the top-level summary banner, clean up the temp dir, and return exit code 0 or 1.
// !caps: (!io !fs !exec)
func xatCleanupAndFinishCfg(cfg any, td any, t0 any, res any) any {
	skips := xatReadSkips(td)
	nskip := xatCountLinesLoop(skips, 0, alLen(skips), 0)
	npass := alHead(res)
	fails := alHead(alTail(res))
	nws := nth(2, res)
	nps := nth(3, res)
	nfail := xatListLen(fails)
	totMs := xatMsSince(t0)
	workerP := (!(alGet(cfg, "worker") == nil))
	xatWriteWorkerOuts(cfg, skips, npass, nws, nps, fails)
	if (!alTruthy(workerP)) {
		print(alCat("=== SUMMARY: PASS=", alStr(alWrap((npass - nws))), " PASS-WITH-SKIPS=", alStr(nws), " SKIPPED-PHASES=", alStr(nps), " FAIL=", alStr(nfail), " SKIP=", alStr(nskip), " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ==="))
		if (nskip > 0) {
			print("Skipped checks (NOT counted as PASS):")
			xatPrintSkipsLoop(skips, 0, alLen(skips))
		}
		if (nfail > 0) {
			print("Failed phases:")
			xatPrintFails(fails)
		}
	}
	xatDmKillLeftovers(td)
	sysExec([]any{"/bin/rm", "-rf", "--", td}, "")
	if (alWrap((npass + nfail)) == 0) {
		if (!alTruthy(workerP)) {
			print(func() any { if (nps > 0) { return "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)" }; return "FAILED: zero phases executed (nothing was verified)" }())
		}
		return 1
	} else if (nfail == 0) {
		if (!alTruthy(workerP)) {
			if ((nskip > 0) || (nps > 0)) {
				print(alCat("PASSED WITH ", alStr(nskip), " SKIPPED CHECKS: ", alStr(alWrap((npass - nws))), " phases fully passed, ", alStr(nws), " passed with skipped sub-checks, ", alStr(nps), " phases skipped entirely (see [SKIP] lines; skipped checks are NOT verified) (", alStr(totMs), " ms total)"))
			} else {
				print(alCat("ALL ", alStr(npass), " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (", alStr(totMs), " ms total, 0 optional-tool checks SKIPPED)!"))
			}
		}
		return 0
	} else {
		if (!alTruthy(workerP)) {
			print(alCat("FAILED: ", alStr(nfail), " phase(s) after ", alStr(totMs), " ms"))
		}
		return 1
	}
}

// Convenience wrapper around `xat-cleanup-and-finish-cfg` using default configuration.
// !caps: (!io !fs !exec)
func xatCleanupAndFinish(td any, t0 any, res any) any {
	return xatCleanupAndFinishCfg(xatDefaultCfg(), td, t0, res)
}

// Assemble the shared path flags forwarded to every parallel `--worker` child process.
func xatBuildWorkerBaseArgs(cfg any) any {
	base := []any{
		"--dir",
		alGet(cfg, "dir"),
		"--compiler",
		alGet(cfg, "compiler"),
		"--eval",
		alGet(cfg, "eval"),
		"--linker",
		alGet(cfg, "linker"),
		"--cli",
		alGet(cfg, "cli"),
		"--regress-dir",
		alGet(cfg, "regress-dir"),
	}
	return base
}

// Canonical indices 0..21 correspond to Phases 0..22 display order:
// 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
// Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
// Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
func xatLptPhaseBuckets() any {
	return []any{
		[]any{alSym("phase"), 5, "6"},
		[]any{alSym("phase"), 16, "17"},
		[]any{alSym("phase"), 17, "18"},
		[]any{alSym("phase"), 20, "21"},
		[]any{alSym("phase"), 2, "2"},
		[]any{alSym("phase"), 21, "22"},
		[]any{alSym("phase"), 14, "15"},
		[]any{alSym("phase"), 12, "13"},
		[]any{alSym("phase"), 4, "5"},
		[]any{alSym("phase"), 10, "11"},
		[]any{alSym("phase"), 11, "12"},
		[]any{alSym("phase"), 8, "9"},
		[]any{alSym("phase"), 18, "19"},
		[]any{alSym("phase"), 9, "10"},
		[]any{alSym("phase"), 13, "14"},
		[]any{alSym("phase"), 0, "0"},
		[]any{alSym("phase"), 15, "16"},
		[]any{alSym("phase"), 19, "20"},
		[]any{alSym("phase"), 3, "4"},
		[]any{alSym("phase"), 1, "1,3"},
		[]any{alSym("phase"), 6, "7"},
		[]any{alSym("phase"), 7, "8"},
	}
}

// Filter Phase 2 bucket out of LPT list when --skip-bootstrap is set.
func xatFilterLptBuckets(buckets any, skipBoot any) any {
	if (buckets == nil) {
		return nil
	} else if (alTruthy(skipBoot) && alEqual(alAt(alHead(buckets), 2), "2")) {
		return xatFilterLptBuckets(alTail(buckets), skipBoot)
	} else {
		return alCons(alHead(buckets), xatFilterLptBuckets(alTail(buckets), skipBoot))
	}
}

// Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
func xatCanonicalSpecs22() any {
	return []any{
		"0",
		"1,3",
		"2",
		"4",
		"5",
		"6",
		"7",
		"8",
		"9",
		"10",
		"11",
		"12",
		"13",
		"14",
		"15",
		"16",
		"17",
		"18",
		"19",
		"20",
		"21",
		"22",
	}
}

// Unified worker actor: handles both Phase 0..22 subprocess buckets and Phase 23 regress units
// in the same pool of `jobs` workers so zero cores sit idle on the tail!
// !caps: (!actors !fs !net !exec !try)
func xatUnifiedWorker(parent any, wid any, selfExe any, baseArgs any, comp any, evalBin any, qemu any, td any, dm any, dmTried any) any {
	job := recv()
	if (job == nil) {
		xatDmStop(dm)
		return nil
	} else if alEq(alAt(job, 0), alSym("phase")) {
		idx := alAt(job, 1)
		spec := alAt(job, 2)
		skipP := alCat(td, "/w_", alStr(idx), ".skips")
		sumP := alCat(td, "/w_", alStr(idx), ".sum")
		wArgs := []any{
			"--phases",
			spec,
			"--jobs",
			"1",
			"--worker",
			"--work-dir",
			alCat(td, "/c_", alStr(idx)),
			"--skip-out",
			skipP,
			"--summary-out",
			sumP,
		}
		argv := alCons(selfExe, xatAppendList(baseArgs, wArgs))
		tr := xaTry(
			func() any {
				return sysExec(argv, "")
			},
		)
		res := func() any { if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) { return alAt(tr, 1) }; return []any{-1, "", alCat("phase worker exception: ", alStr(alAt(tr, 1)))} }()
		send(
			parent,
			[]any{alSym("ph-ok"), self(), idx, spec, alHead(res), alHead(alTail(res)), nth(2, res)},
		)
		return xatUnifiedWorker(parent, wid, selfExe, baseArgs, comp, evalBin, qemu, td, dm, dmTried)
	} else {
		needDm := alAnd(
			(dm == nil),
			func() any {
				return alAnd((!alTruthy(dmTried)), func() any { return xatRgUnitNeedsDmP(job) })
			},
		)
		dm2 := func() any { if alTruthy(needDm) { return xatDmStart(comp, td, alCat("u", alStr(wid))) }; return dm }()
		tried2 := func() any { if alTruthy(needDm) { return true }; return dmTried }()
		name := alAt(job, 3)
		tr := xaTry(
			func() any {
				return xatRgExecUnit(dm2, comp, evalBin, qemu, td, job)
			},
		)
		okP := (vecp(tr) && alEq(alAt(tr, 0), alSym("ok")))
		pairs := func() any { if alTruthy(okP) { return alHead(alAt(tr, 1)) }; return xatRgUnitFailPairs(job, alCat("regress ", name, ": worker exception: ", alStr(alAt(tr, 1)))) }()
		dm3 := func() any {
			if (alTruthy(okP) && alTruthy(alTail(alAt(tr, 1)))) {
				return dm2
			} else {
				if (!alTruthy(okP)) {
					xatDmStop(dm2)
				}
				return nil
			}
		}()
		send(parent, []any{alSym("rg-ok"), self(), name, pairs})
		return xatUnifiedWorker(parent, wid, selfExe, baseArgs, comp, evalBin, qemu, td, dm3, tried2)
	}
}

// Spawn and monitor `n` unified pool workers that run both self-test phase buckets and regression units.
// !caps: (!actors !fs !net !exec !try)
func xatUnifiedSpawnWorkers(parent any, selfExe any, baseArgs any, comp any, evalBin any, qemu any, td any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(xatUnifiedWorker, []any{parent, n, selfExe, baseArgs, comp, evalBin, qemu, td, nil, nil})
		monitor(pid)
		return xatUnifiedSpawnWorkers(
			parent,
			selfExe,
			baseArgs,
			comp,
			evalBin,
			qemu,
			td,
			alWrap((n - 1)),
			alCons(pid, acc),
		)
	}
}

// Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died.
func xatPhaseCrashMsg(job any, reason any) any {
	return []any{
		alSym("ph-ok"),
		nil,
		alAt(job, 1),
		alAt(job, 2),
		-1,
		"",
		alCat("phase worker crashed (", alStr(reason), ")"),
	}
}

// Synthesize crash failures for all remaining queued phase and regression jobs when every unified-pool worker dies.
func xatUnifiedFailQueued(remJobs any, reason any, phMap any, rgMap any) (any, any) {
	if (remJobs == nil) {
		return phMap, rgMap
	} else {
		job := alHead(remJobs)
		if alEq(alAt(job, 0), alSym("phase")) {
			return xatUnifiedFailQueued(
				alTail(remJobs),
				reason,
				alPut(phMap, alAt(job, 1), xatPhaseCrashMsg(job, reason)),
				rgMap,
			)
		} else {
			name := alAt(job, 3)
			msg := alCat("regress ", name, ": not run (all pool workers crashed: ", alStr(reason), ")")
			return xatUnifiedFailQueued(
				alTail(remJobs),
				reason,
				phMap,
				xatRgStorePairs(rgMap, name, xatRgUnitFailPairs(job, msg)),
			)
		}
	}
}

// Workers are monitored: a worker that dies without replying yields a (down pid reason)
// message, its active job is recorded as failed, and the loop waits until both pending == 0
// and alive == 0 so every worker finishes xat-dm-stop before parent cleans up td.
// !caps: !actors
func xatUnifiedPoolLoop(remJobs any, pending any, alive any, phMap any, rgMap any, active any) (any, any) {
	if ((pending <= 0) && (alive <= 0)) {
		return phMap, rgMap
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
			wpid := nth(1, msg)
			reason := nth(2, msg)
			cur := alGet(active, wpid)
			nalive := alWrap((alive - 1))
			if (cur == nil) {
				return xatUnifiedPoolLoop(remJobs, pending, nalive, phMap, rgMap, active)
			} else {
				nactive := alDel(active, wpid)
				npend := alWrap((pending - 1))
				if alEq(alAt(cur, 0), alSym("phase")) {
					nph := alPut(phMap, alAt(cur, 1), xatPhaseCrashMsg(cur, reason))
					if ((npend <= 0) && pairp(remJobs)) {
						fph, frg := xatUnifiedFailQueued(remJobs, reason, nph, rgMap)
						return xatUnifiedPoolLoop(nil, 0, nalive, fph, frg, nactive)
					} else {
						return xatUnifiedPoolLoop(remJobs, npend, nalive, nph, rgMap, nactive)
					}
				} else {
					name := alAt(cur, 3)
					cmsg := alCat("regress ", name, ": worker crashed (", alStr(reason), ")")
					nrg := xatRgStorePairs(rgMap, name, xatRgUnitFailPairs(cur, cmsg))
					if ((npend <= 0) && pairp(remJobs)) {
						fph, frg := xatUnifiedFailQueued(remJobs, reason, phMap, nrg)
						return xatUnifiedPoolLoop(nil, 0, nalive, fph, frg, nactive)
					} else {
						return xatUnifiedPoolLoop(remJobs, npend, nalive, phMap, nrg, nactive)
					}
				}
			}
		} else if (vecp(msg) && (alLen(msg) == 7) && alEq(alAt(msg, 0), alSym("ph-ok"))) {
			wpid := alAt(msg, 1)
			nph := alPut(phMap, alAt(msg, 2), msg)
			nactive := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
			if (remJobs == nil) {
				send(wpid, nil)
				return xatUnifiedPoolLoop(nil, alWrap((pending - 1)), alive, nph, rgMap, nactive)
			} else {
				send(wpid, alHead(remJobs))
				return xatUnifiedPoolLoop(
					alTail(remJobs),
					pending,
					alive,
					nph,
					rgMap,
					alPut(nactive, wpid, alHead(remJobs)),
				)
			}
		} else if (vecp(msg) && (alLen(msg) == 4) && alEq(alAt(msg, 0), alSym("rg-ok"))) {
			wpid := alAt(msg, 1)
			name := alAt(msg, 2)
			nrg := xatRgStorePairs(rgMap, name, alAt(msg, 3))
			if (remJobs == nil) {
				send(wpid, nil)
				return xatUnifiedPoolLoop(nil, alWrap((pending - 1)), alive, phMap, nrg, alDel(active, wpid))
			} else {
				send(wpid, alHead(remJobs))
				return xatUnifiedPoolLoop(
					alTail(remJobs),
					pending,
					alive,
					phMap,
					nrg,
					alPut(active, wpid, alHead(remJobs)),
				)
			}
		} else {
			return xatUnifiedPoolLoop(remJobs, pending, alive, phMap, rgMap, active)
		}
	}
}

// Strip a single trailing newline before re-printing captured worker stdout/stderr.
func xatStripOneNl(s any) any {
	n := alLen(s)
	if ((n > 0) && (alAt(s, alWrap((n - 1))) == 10)) {
		return alSub(s, 0, alWrap((n - 1)))
	} else {
		return s
	}
}

// Merge a child worker's `.skips` file into the parent coordinator's `skips.log`.
// !caps: !fs
func xatAppendSkipFile(parentTd any, skipP any) any {
	if alTruthy(xatStatExists(skipP)) {
		s := readFile(skipP)
		if alEqual(s, "") {
			return nil
		} else {
			lp := alCat(parentTd, "/skips.log")
			old := func() any { if alTruthy(xatStatExists(lp)) { return readFile(lp) }; return "" }()
			return writeFile(lp, alCat(old, s))
		}
	} else {
		return nil
	}
}

// Split text on LF bytes into a list of line strings.
func xatSplitLinesLoop(s any, idx any, n any, acc any) any {
	if (idx >= n) {
		return reverse(acc)
	} else {
		nl := stringFind(s, "\n", idx)
		if (nl < 0) {
			return reverse(alCons(alSub(s, idx, n), acc))
		} else {
			return xatSplitLinesLoop(s, alWrap((nl + 1)), n, alCons(alSub(s, idx, nl), acc))
		}
	}
}

// Validate a 1..9 digit unsigned decimal counter parsed from a worker summary file.
func xatValidUintP(s any) any {
	return alAnd(
		(alLen(s) > 0),
		func() any {
			return alAnd((alLen(s) <= 9), func() any { return xatAllDigits(s, 0, alLen(s)) })
		},
	)
}

// Drop empty lines from parsed worker summary failure lists.
func xatFilterNonempty(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if alEqual(x, "") {
			return xatFilterNonempty(alTail(xs), acc)
		} else {
			return xatFilterNonempty(alTail(xs), alCons(x, acc))
		}
	}
}

// Parse a worker's `.sum` file into `(npass nws nps fail-lines)`, or nil if missing/corrupt.
// !caps: !fs
func xatParseSummaryFile(sumP any) any {
	if (!alTruthy(xatStatExists(sumP))) {
		return nil
	} else {
		raw := readFile(sumP)
		lines := xatSplitLinesLoop(raw, 0, alLen(raw), nil)
		if (xatListLen(lines) < 3) {
			return nil
		} else {
			l0 := nth(0, lines)
			l1 := nth(1, lines)
			l2 := nth(2, lines)
			rest := alTail(alTail(alTail(lines)))
			if (alTruthy(xatValidUintP(l0)) && alTruthy(xatValidUintP(l1)) && alTruthy(xatValidUintP(l2))) {
				return []any{alInt(l0), alInt(l1), alInt(l2), xatFilterNonempty(rest, nil)}
			} else {
				return nil
			}
		}
	}
}

// Replay worker logs in canonical 0..23 order (honoring skip-boot for bucket 2), merge skip logs, and sum pass/skip/fail counts.
// !caps: (!io !fs)
func xatAggregateBucketsSb(idx any, specs any, td any, resMap any, skipBoot any, npass any, failsRev any, nws any, nps any) any {
	if (pairp(specs) && alTruthy(skipBoot) && alEqual(alHead(specs), "2")) {
		print("  [SKIP] Phase 2 omitted via --skip-bootstrap")
		xatSkip("=", "Phase 2: omitted via --skip-bootstrap", td)
		return xatAggregateBucketsSb(
			alWrap((idx + 1)),
			alTail(specs),
			td,
			resMap,
			skipBoot,
			npass,
			failsRev,
			nws,
			alWrap((nps + 1)),
		)
	} else if (specs == nil) {
		return []any{npass, reverse(failsRev), nws, nps}
	} else {
		one := xatAggregateBuckets(idx, []any{alHead(specs)}, td, resMap, npass, failsRev, nws, nps)
		return xatAggregateBucketsSb(
			alWrap((idx + 1)),
			alTail(specs),
			td,
			resMap,
			skipBoot,
			alHead(one),
			reverse(alHead(alTail(one))),
			nth(2, one),
			nth(3, one),
		)
	}
}

// Replay worker logs in canonical 0..23 order, merge skip logs, and sum pass/skip/fail counts across all buckets.
// !caps: (!io !fs)
func xatAggregateBuckets(idx any, specs any, td any, resMap any, npass any, failsRev any, nws any, nps any) any {
	if (specs == nil) {
		return []any{npass, reverse(failsRev), nws, nps}
	} else {
		spec := alHead(specs)
		msg := alGet(resMap, idx)
		if (msg == nil) {
			syn := alCat("Phase bucket ", spec, " failed unexpectedly (rc=-1)")
			print(alCat("  [FAIL] ", syn))
			return xatAggregateBuckets(
				alWrap((idx + 1)),
				alTail(specs),
				td,
				resMap,
				npass,
				alCons(syn, failsRev),
				nws,
				nps,
			)
		} else {
			rc := alAt(msg, 4)
			out := alAt(msg, 5)
			err := alAt(msg, 6)
			skipP := alCat(td, "/w_", alStr(idx), ".skips")
			sumP := alCat(td, "/w_", alStr(idx), ".sum")
			_po := func() any { if alEqual(out, "") { return nil }; return print(xatStripOneNl(out)) }()
			_pe := func() any { if alEqual(err, "") { return nil }; return print(xatStripOneNl(err)) }()
			_as := xatAppendSkipFile(td, skipP)
			parsed := xatParseSummaryFile(sumP)
			if (parsed == nil) {
				syn := alCat("Phase bucket ", spec, " failed unexpectedly (rc=", alStr(rc), ")")
				print(alCat("  [FAIL] ", syn))
				return xatAggregateBuckets(
					alWrap((idx + 1)),
					alTail(specs),
					td,
					resMap,
					npass,
					alCons(syn, failsRev),
					nws,
					nps,
				)
			} else {
				cNpass := nth(0, parsed)
				cNws := nth(1, parsed)
				cNps := nth(2, parsed)
				cFails := nth(3, parsed)
				zeroRun := ((cNpass == 0) && (cNps == 0) && (cFails == nil))
				synNeeded := alOr(zeroRun, func() any { return ((!(rc == 0)) && (cFails == nil)) })
				syn := func() any { if alTruthy(synNeeded) { return func() any { if alTruthy(zeroRun) { return alCat("Phase bucket ", spec, " executed zero phases (rc=", alStr(rc), ")") }; return alCat("Phase bucket ", spec, " failed unexpectedly (rc=", alStr(rc), ")") }() }; return "" }()
				_psyn := func() any { if alTruthy(synNeeded) { return print(alCat("  [FAIL] ", syn)) }; return nil }()
				nfails := func() any { if alTruthy(synNeeded) { return alCons(syn, failsRev) }; return xatRevPrepend(cFails, failsRev) }()
				return xatAggregateBuckets(
					alWrap((idx + 1)),
					alTail(specs),
					td,
					resMap,
					alWrap((npass + cNpass)),
					nfails,
					alWrap((nws + cNws)),
					alWrap((nps + cNps)),
				)
			}
		}
	}
}

// Orchestrate parallel LPT-scheduled execution of all 23 phase buckets across child worker processes.
// !caps: (!io !fs !net !exec !actors !try)
func xatRunParallelPhases(cfg any, td any) any {
	t0Rg := sysTimeNs()
	argv0 := alHead(sysArgv())
	selfExe := func() any { if (stringp(argv0) && (stringFind(argv0, "/", 0) >= 0)) { return argv0 }; return "/proc/self/exe" }()
	baseArgs := xatBuildWorkerBaseArgs(cfg)
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	jobs := alGet(cfg, "jobs")
	prep := xatRgPrepare(cfg, td)
	rgOk := alEq(alAt(prep, 0), alSym("ok"))
	rgUnits := func() any { if alTruthy(rgOk) { return alAt(prep, 2) }; return nil }()
	rgQemu := func() any { if alTruthy(rgOk) { return alAt(prep, 3) }; return "" }()
	skipBoot := (!(alGet(cfg, "skip-bootstrap") == nil))
	allJobs := xatAppendList(xatFilterLptBuckets(xatLptPhaseBuckets(), skipBoot), rgUnits)
	nj := xatListLen(allJobs)
	nw := func() any { if (jobs < nj) { return jobs }; return nj }()
	pids := xatUnifiedSpawnWorkers(self(), selfExe, baseArgs, comp, evalBin, rgQemu, td, nw, nil)
	rem, pend, active := xatRgDispatchInit(pids, allJobs, 0, map[any]any{})
	phMap, rgMap := xatUnifiedPoolLoop(rem, pend, nw, map[any]any{}, map[any]any{}, active)
	baseRes := xatAggregateBucketsSb(0, xatCanonicalSpecs22(), td, phMap, skipBoot, 0, nil, 0, 0)
	npass0 := alHead(baseRes)
	fails0 := alHead(alTail(baseRes))
	nws0 := nth(2, baseRes)
	nps0 := nth(3, baseRes)
	sk0 := xatSkipCount(td)
	rgErr := func() any { if alTruthy(rgOk) { return xatRgAggregate(prep, rgMap, td, t0Rg) }; return alAt(prep, 1) }()
	if (rgErr == nil) {
		return []any{
			alWrap((npass0 + 1)),
			fails0,
			func() any { if (xatSkipCount(td) > sk0) { return alWrap((nws0 + 1)) }; return nws0 }(),
			nps0,
		}
	} else {
		print(alCat("  [FAIL] ", rgErr))
		return []any{npass0, xatAppendList(fails0, []any{rgErr}), nws0, nps0}
	}
}

// Return the CLI usage and environment help text for `alien-test`.
func xatUsageLine() any {
	return "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..64)] [--skip-bootstrap] [--work-dir ABS] [--help|-h]\n  --work-dir is a parent for per-run scratch; existing contents are preserved.\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test"
}

// Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish.
// !caps: (!io !fs !net !exec !actors !try)
func xatMainRun(t0 any, cfg any) any {
	workerP := (!(alGet(cfg, "worker") == nil))
	if (!alTruthy(workerP)) {
		print(alCat("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=", alGet(cfg, "compiler"), ") ==="))
		xatPreflight()
	}
	if (!(alGet(cfg, "bad-arg") == nil)) {
		print(alCat("usage error: ", alGet(cfg, "bad-arg")))
		print(xatUsageLine())
		return 2
	} else {
		tdRes := xatMktempDir(alGet(cfg, "work-dir"))
		if (alHead(tdRes) == nil) {
			print(alCat("[FAIL] ", alTail(tdRes)))
			return 1
		} else {
			td := alTail(tdRes)
			if ((alGet(cfg, "only") < 0) &&
				(alGet(cfg, "phases") == nil) &&
				(!alTruthy(workerP)) &&
				(!(alTruthy(alGet(cfg, "darwin")))) &&
				(alGet(cfg, "jobs") > 1)) {
				return xatCleanupAndFinishCfg(cfg, td, t0, xatRunParallelPhases(cfg, td))
			} else {
				return xatCleanupAndFinishCfg(
					cfg,
					td,
					t0,
					xatRunPhaseList(xatSelectedPhases(cfg), cfg, td, "", 0, nil, 0, 0),
				)
			}
		}
	}
}

// Recursive macro helper chaining sequential phase calls and short-circuiting to cleanup on first error.
// macro
func xatRunPhasesStep(td any, t0 any, steps ...any) any {
	if (steps == nil) {
		return alQuasiquote(alList(alSym("xat-cleanup-and-finish"), alUnquote(td), alUnquote(t0), nil))
	} else {
		st := alHead(steps)
		if (pairp(st) && alEq(alHead(st), alSym("bind"))) {
			return alQuasiquote(alList(alSym("bind"), alUnquote(nth(1, st)), alUnquote(nth(2, st)), alList(alSym("if"), alList(alSym("not"), alList(alSym("null"), alUnquote(alHead(nth(1, st))))), alList(alSym("xat-cleanup-and-finish"), alUnquote(td), alUnquote(t0), alUnquote(alHead(nth(1, st)))), alList(alSym("xat-run-phases-step"), alUnquote(td), alUnquote(t0), alUnquoteSplice(alTail(steps))))))
		} else {
			return alQuasiquote(alList(alSym("let"), alList(alList(alSym("err#"), alUnquote(st))), alList(alSym("if"), alList(alSym("not"), alList(alSym("null"), alSym("err#"))), alList(alSym("xat-cleanup-and-finish"), alUnquote(td), alUnquote(t0), alSym("err#")), alList(alSym("xat-run-phases-step"), alUnquote(td), alUnquote(t0), alUnquoteSplice(alTail(steps))))))
		}
	}
}

// Macro wrapper sequencing phase steps with shared `td`/`t0` and early exit on failure.
// macro
func xatRunPhases(td any, t0 any, steps ...any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("td#"), alUnquote(td)), alList(alSym("t0#"), alUnquote(t0))), alList(alSym("xat-run-phases-step"), alSym("td#"), alSym("t0#"), alUnquoteSplice(steps))))
}

// Find the executable directory via Linux procfs, else argv/PATH and bounded BSD readlink resolution.
// !caps: (!io !exec)
func xatSelfDir() any {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			alCat("xat_path=$PATH; PATH=/usr/bin:/bin; p=$(readlink \"/proc/$PPID/exe\" 2>/dev/null); xat_proc=$p; ", "if [ -z \"$p\" ]; then p=$1; case $p in */*) ;; *) p=$(PATH=$xat_path command -v \"$p\") || exit 1 ;; esac; fi; case $p in /*) ;; *) p=$PWD/$p ;; esac; ", "i=0; while [ -L \"$p\" ]; do [ \"$i\" -lt 40 ] || exit 1; q=$(readlink \"$p\") || exit 1; case $q in /*) p=$q ;; *) p=${p%/*}/$q ;; esac; i=$((i+1)); done; ", "[ -n \"$xat_proc\" ] || { [ -f \"$p\" ] && [ -x \"$p\" ] || exit 1; }; CDPATH= cd -P \"${p%/*}/.\" && pwd -P"),
			"_",
			alHead(sysArgv()),
		},
		"",
	)
	out := xatRstripNl(nth(1, ex))
	if ((nth(0, ex) == 0) && (alLen(out) > 0) && (alAt(out, 0) == 47)) {
		return out
	} else {
		return ""
	}
}

// <base>/<n>, or "" when base is unknown.
func xatJoinOrEmpty(base any, n any) any {
	if alEqual(base, "") {
		return ""
	} else {
		return xatPathJoin(base, n)
	}
}

// Replace a still-default relative path by its executable-relative twin when that exists.
// kind: "tool" => <selfdir>/<basename>, "root" => <dirname selfdir>/<default>.
// !caps: (!fs-ro)
func xatResolveDefault(cfg any, key any, dflt any, cand any) any {
	if (alEqual(alGet(cfg, key), dflt) && (!(alEqual(cand, ""))) && alTruthy(xatStatExists(cand))) {
		return alPut(cfg, key, cand)
	} else {
		return cfg
	}
}

// Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout.
// !caps: (!io !fs-ro !exec)
func xatResolveDefaults(cfg any) any {
	sd := xatSelfDir()
	root0 := func() any { if alEqual(sd, "") { return "" }; return xatDirname(sd) }()
	root := func() any {
		if ((!(alEqual(root0, ""))) &&
			alTruthy(xatStatExists(xatPathJoin(root0, "src/xa_ir_asm.aln"))) &&
			alTruthy(xatStatExists(xatPathJoin(root0, "tests/regress/README")))) {
			return root0
		} else {
			return ""
		}
	}()
	c := xatResolveDefault(cfg, "compiler", "build/alien-compiler", xatJoinOrEmpty(sd, "alien-compiler"))
	c_2 := xatResolveDefault(c, "eval", "build/alien-eval", xatJoinOrEmpty(sd, "alien-eval"))
	c_3 := xatResolveDefault(c_2, "linker", "build/alien-link", xatJoinOrEmpty(sd, "alien-link"))
	c_4 := xatResolveDefault(c_3, "cli", "build/alien", xatJoinOrEmpty(sd, "alien"))
	c_5 := xatResolveDefault(c_4, "dir", "src", xatJoinOrEmpty(root, "src"))
	c_6 := xatResolveDefault(c_5, "regress-dir", "tests/regress", xatJoinOrEmpty(root, "tests/regress"))
	return c_6
}

// Phase 6 needs a 16..256 byte ALIEN_NODE_COOKIE: fail with a clear hint instead of a LispError.
// !caps: !exec
func xatCookieOk() any {
	return (alHead(sysExec(
		[]any{"/bin/sh", "-c", "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"},
		"",
	)) == 0)
}

// Check whether Phase 6 (which requires `ALIEN_NODE_COOKIE`) is included in the selected phases.
func xatSelectedHas6(cfg any) any {
	return xatIntInList(6, xatSelectedPhases(cfg))
}

// Exported standalone `alien-test` CLI entrypoint parsing args, checking `ALIEN_NODE_COOKIE`, and launching the suite.
// !caps: (!io !fs !net !exec !actors !try)
func xaCliMain() any {
	t0 := sysTimeNs()
	cfg0 := xatParseArgs(alTail(sysArgv()))
	cfg := func() any { if (alGet(cfg0, "bad-arg") == nil) { return alPut(xatResolveDefaults(cfg0), "darwin", alEqual(alHead(alTail(sysExec([]any{"uname", "-sm"}, ""))), "Darwin arm64\n")) }; return cfg0 }()
	if (!(alGet(cfg, "bad-arg") == nil)) {
		print(alCat("usage error: ", alGet(cfg, "bad-arg")))
		print(xatUsageLine())
		return 2
	} else if (!(alGet(cfg, "help") == nil)) {
		print(xatUsageLine())
		return 0
	} else if ((!(alTruthy(alGet(cfg, "darwin")))) &&
		(alGet(cfg, "worker") == nil) &&
		alTruthy(xatSelectedHas6(cfg)) &&
		(!alTruthy(xatCookieOk()))) {
		print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length.")
		print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)")
		return 2
	} else {
		return xatMainRun(t0, cfg)
	}
}

