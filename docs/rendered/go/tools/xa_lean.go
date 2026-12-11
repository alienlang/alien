// [Alien pure view (go) | 15 fns, 0 structs | 7 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// Count CPUs visible to this process, not the caller's OpenMP thread request. Fall back to serial if unknown.
// local
// !caps: (!fs-ro !exec)
func xalStCpus() int64 {
	if (!alTruthy(xalExecutableP("/usr/bin/nproc"))) {
		return 1
	} else {
		ex := sysExec(
			[]any{"/bin/sh", "-c", "unset OMP_NUM_THREADS OMP_THREAD_LIMIT; exec /usr/bin/nproc"},
			"",
		)
		raw := xalTrimRight(nth(1, ex))
		nbytes := alLen(raw)
		if ((alHead(ex) == 0) && (nbytes > 0) && (nbytes <= 9) && alTruthy(xalAllDigits(raw, 0, nbytes))) {
			n := alInt(raw)
			if (n > 0) {
				return n
			} else {
				return 1
			}
		} else {
			return 1
		}
	}
}

// Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time.
// !caps: (!io !fs !exec !actors !try)
func xalRunSelfTestIn(opts map[string]any, tmpDir string) int64 {
	t0 := sysTimeNs()
	leanBin := xalResolveLean(alMapGetOr(opts, "lean", nil))
	cpus := func() any { if (leanBin == nil) { return 1 }; return xalStCpus() }()
	cap_2 := func() any { if (cpus >= 48) { return 16 }; return 8 }()
	njobs := xalMin2(cpus, xalMin2(cap_2, alMapGetOr(opts, "jobs", 12)))
	threads := xalMin2(3, alWrap(alDiv(xalMin2(24, cpus), njobs)))
	preOk := alAnd(
		xalStPreludeOpaque(),
		func() any {
			return alAnd(xalStT18cLeanErasure(), func() any { return xalStMvBoxing() })
		},
	)
	res := func() any { if alTruthy(preOk) { return xalRunSelfTestSuites(leanBin, tmpDir, njobs, threads) }; return alCons(nil, 0) }()
	allOk := alHead(res)
	skips := alTail(res)
	ms := xalFormatMs((sysTimeNs() - t0))
	print(
		alCat("SELF-TEST ", func() any {
			if (!alTruthy(allOk)) {
				return "FAILED"
			} else if (skips > 0) {
				return alCat("PASSED WITH ", alStr(skips), " SKIPPED CHECKS (suite-level; lean not found; not counted as PASS)")
			} else {
				return "ALL PASSED"
			}
		}(), " in ", ms, " ms"),
	)
	if alTruthy(allOk) {
		return 0
	} else {
		return 1
	}
}

// Creates a private `0700` temp directory via `mktemp -d`, runs the self-test under `xa-try`, and cleans up unconditionally.
// !caps: (!io !fs !exec !actors !try)
func xalRunSelfTest(opts any) any {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"umask 077 && exec /usr/bin/mktemp -d \"$1\"",
			"_",
			"/tmp/alien-lean-test.XXXXXXXX",
		},
		"",
	)
	tmpDir := xalTrimRight(nth(1, ex))
	if ((!(alHead(ex) == 0)) || (alLen(tmpDir) == 0)) {
		return xalErr("could not create private Lean self-test directory")
	} else {
		result := xaTry(
			func() any {
				return xalRunSelfTestIn(opts, tmpDir)
			},
		)
		cleanup := sysExec([]any{"/usr/bin/rm", "-rf", "--", tmpDir}, "")
		if (!(alHead(cleanup) == 0)) {
			return xalErr("could not remove private Lean self-test directory")
		} else if alEq(alAt(result, 0), alSym("ok")) {
			return alAt(result, 1)
		} else {
			return xalErr(alCat("Lean self-test failed: ", formatSexp(alAt(result, 1))))
		}
	}
}

// Prints the `alien-lean` CLI usage summary and flags to stdout and returns exit code 0.
// !caps: !io
func xalPrintHelp() any {
	print("Alien -> Lean 4 Mechanized Pure AST Extractor")
	print("")
	print("Usage: alien-lean [options]")
	print("  --file <in.aln>      Input pure Alien source file to translate")
	print("  --out <out.lean>     Output Lean 4 file path (default: stdout)")
	print("  --module <Name>      Lean 4 namespace name (default: AlienExtracted)")
	print("  --roots <a,b,...>    Extract only these definitions and their callees (module-qualified names optional)")
	print("  --emit-prelude       Emit standalone shared AlienPrelude.lean module")
	print("  --import-prelude     Import shared AlienPrelude instead of inlining the prelude")
	print("  --lean <path>        Explicit lean4 binary path for --self-test")
	print("  --jobs <N>           Requested Lean workers for --self-test (1..16; capped at 8 on narrower hosts)")
	print("  --stats              Print LEAN stats line")
	print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)")
	print("  --help, -h           Show this help message")
	return 0
}

// Default to a wide-host worker request; execution applies the affinity and thread caps.
func xalDefaultOpts() map[string]any {
	return alNarrow[map[string]any](alPut(alPut(map[any]any{}, "module", "AlienExtracted"), "jobs", 12))
}

// Consumes a required string argument following a CLI flag and resumes argument parsing.
func xalTakeStr(flag string, rest XalStrlist, opts map[string]any, key string) XalRespair {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		return xalParseArgsLoop(alTail(rest), alPut(opts, key, alHead(rest)))
	}
}

// Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`.
func xalParseJobsStr(s string) any {
	n := alLen(s)
	if ((n == 0) || (!(alTruthy(xalAllDigits(s, 0, n))))) {
		return nil
	} else {
		v := alInt(s)
		if ((v >= 1) && (v <= 16)) {
			return alWrap((0 + v))
		} else {
			return nil
		}
	}
}

// Consumes and validates the `--jobs` flag value, returning exit code 2 on missing or out-of-range values.
func xalTakeJobs(rest XalStrlist, opts map[string]any) XalRespair {
	if (rest == nil) {
		return alCons(nil, alCons("missing value for --jobs", 2))
	} else {
		v := xalParseJobsStr(alHead(rest))
		if (v == nil) {
			return alCons(nil, alCons(alCat("invalid --jobs value (expected integer 1..16): ", alHead(rest)), 2))
		} else {
			return xalParseArgsLoop(alTail(rest), alPut(opts, "jobs", v))
		}
	}
}

// Tail-recursively parses `alien-lean` CLI flags into an options map or an error diagnostic.
func xalParseArgsLoop(args XalStrlist, opts map[string]any) XalRespair {
	if (args == nil) {
		return alCons(true, opts)
	} else {
		a := alHead(args)
		rest := alTail(args)
		if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xalParseArgsLoop(rest, alPut(opts, "help", true))
		} else if alEqual(a, "--file") {
			return xalTakeStr(a, rest, opts, "file")
		} else if alEqual(a, "--out") {
			return xalTakeStr(a, rest, opts, "out")
		} else if alEqual(a, "--module") {
			return xalTakeStr(a, rest, opts, "module")
		} else if alEqual(a, "--roots") {
			return xalTakeStr(a, rest, opts, "roots")
		} else if alEqual(a, "--emit-prelude") {
			return xalParseArgsLoop(rest, alPut(opts, "emit-prelude", true))
		} else if alEqual(a, "--import-prelude") {
			return xalParseArgsLoop(rest, alPut(opts, "import-prelude", true))
		} else if alEqual(a, "--lean") {
			return xalTakeStr(a, rest, opts, "lean")
		} else if alEqual(a, "--jobs") {
			return xalTakeJobs(rest, opts)
		} else if alEqual(a, "--stats") {
			return xalParseArgsLoop(rest, alPut(opts, "stats", true))
		} else if alEqual(a, "--self-test") {
			return xalParseArgsLoop(rest, alPut(opts, "self-test", true))
		} else if alEqual(a, "--") {
			return alCons(true, opts)
		} else {
			return alCons(nil, alCat("unknown argument: ", a))
		}
	}
}

// Formats the single-line `LEAN defuns=... pure_ok=... lean_lines=... ms=...` metrics output for `--stats`.
func xalFormatStats(dcnt any, pureOk any, lcnt any, ms any) any {
	return alCat("LEAN defuns=", alStr(dcnt), " pure_ok=", func() any { if alTruthy(pureOk) { return "t" }; return "nil" }(), " lean_lines=", alStr(lcnt), " ms=", alStr(ms))
}

// Splits a `--roots` value at commas, dropping empty segments.
// local
func xalSplitCommas(s string, i int64, start int64, acc []string) []string {
	if (i == alLen(s)) {
		return reverse(func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }())
	} else if (alAt(s, i) == 44) {
		return xalSplitCommas(
			s,
			alWrap((i + 1)),
			alWrap((i + 1)),
			func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }(),
		)
	} else {
		return xalSplitCommas(s, alWrap((i + 1)), start, acc)
	}
}

// Parses for `--roots` slicing: the f64 check runs now, the non-UTF-8 check after pruning (xal-roots-prune).
// local
func xalParseLispForRoots(src string) XalRespair {
	r := tryParseLisp(src)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return alCons(nil, alCat("parse error: ", alStr(alAt(r, 1))))
	} else if alTruthy(xalHasF64P([]any{alAt(r, 1)})) {
		return alCons(nil, "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)")
	} else {
		return alCons(true, alAt(r, 1))
	}
}

// Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats.
// !caps: (!io !fs)
func xalRunExtractFile(opts map[string]any) int64 {
	inPath := alMapGetOr(opts, "file", nil)
	if (inPath == nil) {
		return xalErr("missing --file <in.aln> (or pass --self-test / --help)")
	} else if (!alTruthy(xalRegularFileP(inPath))) {
		return xalErr(alCat("input file not found: ", inPath))
	} else {
		t0 := sysTimeNs()
		rootsS := alMapGetOr(opts, "roots", nil)
		roots := func() any { if (rootsS == nil) { return nil }; return xalSplitCommas(rootsS, 0, 0, nil) }()
		src := readFile(inPath)
		pres := func() any {
			if ((!(rootsS == nil)) && (roots == nil)) {
				return alCons(nil, "--roots needs at least one name")
			} else if (roots == nil) {
				return xalParseLispGuarded(src)
			} else {
				return xalParseLispForRoots(src)
			}
		}()
		if (alHead(pres) == nil) {
			return xalErr(alCat("parse error in ", inPath, ": ", alTail(pres)))
		} else {
			modName := alMapGetOr(opts, "module", "AlienExtracted")
			outPath := alMapGetOr(opts, "out", nil)
			wantStats := alMapGetOr(opts, "stats", nil)
			ok, res, dcnt, lcnt := xalTranslateProgramRoots(
	xalT18cLeanEraseForms(alTail(pres), nil),
	modName,
	func() any { if alTruthy(opts["import-prelude"]) { return alSym("open") }; return nil }(),
	roots,
)
			if (ok == nil) {
				return xalErr(res)
			} else {
				ms := xalMsSince(t0)
				stLine := xalFormatStats(dcnt, true, lcnt, ms)
				if (!(outPath == nil)) {
					writeFile(outPath, res)
					if alTruthy(wantStats) {
						print(stLine)
					}
				} else {
					xalWriteStdout(res)
					if alTruthy(wantStats) {
						xalWriteStderr(alCat(stLine, "\n"))
					}
				}
				return 0
			}
		}
	}
}

// Emits the standalone shared AlienPrelude.lean module to `--out` or stdout.
// local
// !caps: (!io !fs)
func xalRunEmitPrelude(opts map[string]any) int64 {
	outPath := alMapGetOr(opts, "out", nil)
	res := xalEmitPreludeStandalone()
	if (!(outPath == nil)) {
		writeFile(outPath, res)
	} else {
		xalWriteStdout(res)
	}
	return 0
}

// Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, `--emit-prelude`, and single-file Lean 4 extraction.
// !caps: (!io !fs !exec !actors !try)
func xaCliMain() any {
	argv := sysArgv()
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	if (args == nil) {
		return xalErr("no arguments given (use --help for usage)")
	} else {
		pres := xalParseArgsLoop(args, xalDefaultOpts())
		if (alHead(pres) == nil) {
			if pairp(alTail(pres)) {
				return xalErrCode(alHead(alTail(pres)), alTail(alTail(pres)))
			} else {
				return xalErr(alTail(pres))
			}
		} else {
			opts := alTail(pres)
			if alTruthy(alGet(opts, "help")) {
				return xalPrintHelp()
			} else if alTruthy(alGet(opts, "self-test")) {
				return xalRunSelfTest(opts)
			} else if alTruthy(alGet(opts, "emit-prelude")) {
				return xalRunEmitPrelude(opts)
			} else {
				return xalRunExtractFile(opts)
			}
		}
	}
}

