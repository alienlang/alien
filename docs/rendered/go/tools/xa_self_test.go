// [Alien pure view (go) | 660 fns, 0 structs | 317 effectful]
// effects: sys-exec=118, spawn=14, io=2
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
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
	case float64:
		return int64(v)
	default:
		return 0
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Discovered pure test-assertion macros (via alien-fmt --discover-macros)
// Invoke a compiled binary's `--call` entrypoint and assert exact trimmed stdout.
// macro
func xatCallOk(bin any, fn any, exp any, msg any) any {
	return alQuasiquote(alList(alSym("xat-expect-ok-exact"), alList(alSym("list"), alUnquote(bin), "--call", alUnquote(fn)), alUnquote(exp), alUnquote(msg)))
}

// Invoke a command with two leading flags plus `--call` and assert exact trimmed stdout.
// macro
func xatCmdCallOk(bin any, arg1 any, arg2 any, fn any, exp any, msg any) any {
	return alQuasiquote(alList(alSym("xat-expect-ok-exact"), alList(alSym("list"), alUnquote(bin), alUnquote(arg1), alUnquote(arg2), "--call", alUnquote(fn)), alUnquote(exp), alUnquote(msg)))
}

// Test whether a substring appears anywhere inside a target string.
func xatContains(hay any, needle any) any {
	return (stringFind(hay, needle, 0) >= 0)
}

// Test whether a string begins with a given prefix.
func xatStartswith(s any, pfx any) any {
	return stringEqAt(s, 0, pfx)
}

// Test whether a string ends with a given suffix.
func xatEndswith(s any, sfx any) any {
	ls := alLen(s)
	lf := alLen(sfx)
	if (ls < lf) {
		return nil
	} else {
		return stringEqAt(s, alWrap((ls - lf)), sfx)
	}
}

// Classify ASCII whitespace byte codes (space, tab, LF, CR).
func xatIsWsCc(cc any) any {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Scan backward past trailing LF/CR bytes to normalize subprocess output.
func xatRstripNlLoop(s any, end any) any {
	if (end <= 0) {
		return ""
	} else {
		cc := alAt(s, alWrap((end - 1)))
		if ((cc == 10) || (cc == 13)) {
			return xatRstripNlLoop(s, alWrap((end - 1)))
		} else {
			return alSub(s, 0, end)
		}
	}
}

// Strip trailing newline and carriage-return characters from command output.
func xatRstripNl(s any) any {
	return xatRstripNlLoop(s, alLen(s))
}

// Advance past leading ASCII whitespace to find the first non-blank byte offset.
func xatTrimLeft(s any, idx any, n any) any {
	if (idx >= n) {
		return n
	} else if alTruthy(xatIsWsCc(alAt(s, idx))) {
		return xatTrimLeft(s, alWrap((idx + 1)), n)
	} else {
		return idx
	}
}

// Retreat past trailing ASCII whitespace to find the end of trimmed text.
func xatTrimRight(s any, end any, lo any) any {
	if (end <= lo) {
		return lo
	} else if alTruthy(xatIsWsCc(alAt(s, alWrap((end - 1))))) {
		return xatTrimRight(s, alWrap((end - 1)), lo)
	} else {
		return end
	}
}

// Remove leading and trailing ASCII whitespace for exact output comparisons.
func xatTrim(s any) any {
	n := alLen(s)
	lo := xatTrimLeft(s, 0, n)
	hi := xatTrimRight(s, n, lo)
	if (lo >= hi) {
		return ""
	} else {
		return alSub(s, lo, hi)
	}
}

// Scan backward for the final `/` separator in a filesystem path.
func xatLastSlashLoop(s any, idx any) any {
	if (idx < 0) {
		return -1
	} else if (alAt(s, idx) == 47) {
		return idx
	} else {
		return xatLastSlashLoop(s, alWrap((idx - 1)))
	}
}

// Drop redundant trailing `/` characters from a non-root directory path.
func xatStripTrailingSlash(s any, end any) any {
	if ((end > 1) && (alAt(s, alWrap((end - 1))) == 47)) {
		return xatStripTrailingSlash(s, alWrap((end - 1)))
	} else {
		return end
	}
}

// Compute a path's parent directory (returning `..` when relative without a slash).
func xatDirname(path any) any {
	end := xatStripTrailingSlash(path, alLen(path))
	idx := xatLastSlashLoop(path, alWrap((end - 1)))
	if (idx < 0) {
		return ".."
	} else if (idx == 0) {
		return "/"
	} else {
		return alSub(path, 0, idx)
	}
}

// Join a directory prefix and child name with a single `/` separator.
func xatPathJoin(dir any, name any) any {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, alWrap((n - 1))) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Advance past contiguous ASCII decimal digits when parsing telemetry counters.
func xatScanDigitsEnd(s any, idx any, n any) any {
	if (idx >= n) {
		return idx
	} else {
		cc := alAt(s, idx)
		if ((cc >= 48) && (cc <= 57)) {
			return xatScanDigitsEnd(s, alWrap((idx + 1)), n)
		} else {
			return idx
		}
	}
}

// Extract the non-negative decimal integer immediately following a marker (e.g., `GC_COLLECTIONS=`), or -1.
func xatExtractIntAfter(s any, marker any) any {
	pos := stringFind(s, marker, 0)
	if (pos < 0) {
		return -1
	} else {
		st := alWrap((pos + alLen(marker)))
		en := xatScanDigitsEnd(s, st, alLen(s))
		if (en <= st) {
			return -1
		} else {
			return alInt(alSub(s, st, en))
		}
	}
}

// Scan backward from the end of trimmed text to locate the start of its last line.
func xatLastLineLoop(s any, idx any) any {
	if (idx < 0) {
		return 0
	} else if (alAt(s, idx) == 10) {
		return alWrap((idx + 1))
	} else {
		return xatLastLineLoop(s, alWrap((idx - 1)))
	}
}

// Extract the final non-empty trimmed line of CLI stdout for result assertions.
func xatLastNonemptyLine(s any) any {
	tr := xatTrim(s)
	n := alLen(tr)
	if (n == 0) {
		return ""
	} else {
		st := xatLastLineLoop(tr, alWrap((n - 1)))
		return xatTrim(alSub(tr, st, n))
	}
}

// Tail-recursive list length counter avoiding stack overflow and improper-list crashes on large form lists.
func xatListLenLoop(xs any, acc any) any {
	if pairp(xs) {
		return xatListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return acc
	}
}

// Compute proper list length for arity and count checks.
func xatListLen(xs any) any {
	return xatListLenLoop(xs, 0)
}

// Prepend reversed elements onto a tail list in O(n) time.
func xatRevPrepend(xs any, tail any) any {
	if (xs == nil) {
		return tail
	} else {
		return xatRevPrepend(alTail(xs), alCons(alHead(xs), tail))
	}
}

// Concatenate two lists tail-recursively without deep call stacks.
func xatAppendList(a any, b any) any {
	return xatRevPrepend(reverse(a), b)
}

// Compute non-negative elapsed milliseconds since a `sys-time-ns` timestamp.
// !caps: !io
func xatMsSince(t0 any) any {
	dt := (sysTimeNs() - t0)
	if (dt < 0) {
		return 0
	} else {
		return alDiv(dt, 1000000)
	}
}

// Truncate long diagnostic strings so failure messages stay concise.
func xatTrunc(s any, maxn any) any {
	if (alLen(s) <= maxn) {
		return s
	} else {
		return alSub(s, 0, maxn)
	}
}

// Generate space-separated `pfx0 pfx1 ...` parameter names for stress tests (e.g., 130-arg calls).
func xatGenPrefixedLoop(pfx any, cur any, lim any, acc any) any {
	if (cur >= lim) {
		return stringJoin(reverse(acc), " ")
	} else {
		return xatGenPrefixedLoop(pfx, alWrap((cur + 1)), lim, alCons(alCat(pfx, alStr(cur)), acc))
	}
}

// Generate space-separated integer literals `cur..lim` for generated call sites.
func xatGenRangeLoop(cur any, lim any, acc any) any {
	if (cur > lim) {
		return stringJoin(reverse(acc), " ")
	} else {
		return xatGenRangeLoop(alWrap((cur + 1)), lim, alCons(alStr(cur), acc))
	}
}

// Verify every required substring appears in output, returning a diagnostic for the first missing token.
func xatCheckAllTokens(s any, toks any) any {
	if (toks == nil) {
		return nil
	} else if alTruthy(xatContains(s, alHead(toks))) {
		return xatCheckAllTokens(s, alTail(toks))
	} else {
		return alCat("missing token: ", alHead(toks))
	}
}

// Insert a list of string keys into a HAMT map as a membership set.
func xatMapPutList(m any, xs any) any {
	if (xs == nil) {
		return m
	} else {
		return xatMapPutList(alPut(m, alHead(xs), true), alTail(xs))
	}
}

// Check whether a filesystem path exists via `sys-stat`.
// !caps: !fs-ro
func xatStatExists(path any) any {
	return (!(sysStat(path) == nil))
}

// Probe standard system directories for an executable regular file matching a bare tool name.
// !caps: !fs-ro
func xatWhichLoop(name any, dirs any) any {
	if (dirs == nil) {
		return ""
	} else {
		p := alCat(alHead(dirs), "/", name)
		st := sysStat(p)
		if ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))) {
			return p
		} else {
			return xatWhichLoop(name, alTail(dirs))
		}
	}
}

// Safely probe `$HOME/.local/bin` for an optional tool only when owned by uid and not group/world-writable.
// !caps: !exec
func xatWhichLocal(name any) any {
	shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
	if (alHead(ex) == 0) {
		return alHead(alTail(ex))
	} else {
		return ""
	}
}

// Resolve an optional host tool's absolute path in system dirs or safe `$HOME/.local/bin`, else `""`.
// !caps: (!fs-ro !exec)
func xatWhich(name any) any {
	p := xatWhichLoop(name, []any{"/usr/bin", "/bin", "/usr/local/bin"})
	if alEqual(p, "") {
		return xatWhichLocal(name)
	} else {
		return p
	}
}

// Recover the active `xa_self_test.*` scratch root from any temporary file path for skip logging.
func xatTdOf(path any) any {
	pos := stringFind(path, "xa_self_test.", 0)
	if (pos < 0) {
		return ""
	} else {
		sl := stringFind(path, "/", pos)
		if (sl < 0) {
			return path
		} else {
			nxt := alWrap((sl + 1))
			if alTruthy(stringEqAt(path, nxt, "c_")) {
				sl2 := stringFind(path, "/", nxt)
				if (sl2 < 0) {
					return path
				} else {
					return alSub(path, 0, sl2)
				}
			} else {
				return alSub(path, 0, sl)
			}
		}
	}
}

// Print a `[SKIP]` notice for a missing optional tool and record it in `skips.log` so it is never counted as PASS.
// !caps: (!io !fs)
func xatSkip(tool any, label any, refPath any) any {
	td := xatTdOf(refPath)
	print(alCat("  [SKIP] ", label, ": ", tool, " not found"))
	if alEqual(td, "") {
		_ = nil
	} else {
		lp := alCat(td, "/skips.log")
		old := func() any { if alTruthy(xatStatExists(lp)) { return readFile(lp) }; return "" }()
		writeFile(lp, alCat(old, tool, "|", label, "\n"))
	}
	return nil
}

// Read the accumulated `skips.log` entries from a phase's temp directory.
// !caps: !fs
func xatReadSkips(td any) any {
	lp := alCat(td, "/skips.log")
	if alTruthy(xatStatExists(lp)) {
		return readFile(lp)
	} else {
		return ""
	}
}

// Count newline-delimited entries in a string (used to tally logged skips).
func xatCountLinesLoop(s any, idx any, n any, acc any) any {
	if (idx >= n) {
		return acc
	} else {
		return xatCountLinesLoop(
			s,
			alWrap((idx + 1)),
			n,
			func() any { if (alAt(s, idx) == 10) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Locate an executable `lean` binary in safe user install directories or PATH for `--verify` checks.
// !caps: !exec
func xatLeanPath() any {
	shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd}, "")
	return xatTrim(alHead(alTail(ex)))
}

// Returns t (after printing/logging a [SKIP]) when lean is missing, nil when present.
// !caps: (!io !fs !exec)
func xatLeanSkip(label any, refPath any) any {
	if alTruthy(xatHasLeanP()) {
		return nil
	} else {
		xatSkip("lean", label, refPath)
		return true
	}
}

// Print the resolved path or `MISSING` status for one optional host dependency.
// !caps: (!io !fs-ro !exec)
func xatPreflightLine(name any) any {
	p := xatWhich(name)
	return print(alCat("  ", name, ": ", func() any { if alEqual(p, "") { return "MISSING (dependent checks will [SKIP])" }; return p }()))
}

// Iterate over the optional host toolchain list and print each preflight line.
// !caps: (!io !fs-ro !exec)
func xatPreflightLoop(names any) any {
	if (names == nil) {
		return nil
	} else {
		xatPreflightLine(alHead(names))
		return xatPreflightLoop(alTail(names))
	}
}

// Run the startup dependency preflight banner reporting which optional host tools are present.
// !caps: (!io !fs-ro !exec)
func xatPreflight() any {
	print("--- dependency preflight (kernel-only core; these tools are optional) ---")
	xatPreflightLoop([]any{"as", "ld", "objdump", "ldd", "python3", "node", "gcc"})
	{
		lp := xatLeanPath()
		print(alCat("  lean: ", func() any { if alEqual(lp, "") { return "MISSING (dependent checks will [SKIP])" }; return lp }()))
	}
	return print("--- end preflight ---")
}

// Execute a subprocess and return `(t stdout stderr)` on rc=0 or `(nil diagnostic stdout)` on failure.
// !caps: !exec
func xatExecCheck(argv any, stdinStr any, label any) (any, any, any) {
	res := sysExec(argv, stdinStr)
	rc := alHead(res)
	out := alHead(alTail(res))
	err := nth(2, res)
	if (rc == 0) {
		return true, out, err
	} else {
		return nil, alCat(label, " exited rc=", alStr(rc), " stdout=", xatTrunc(out, 200), " stderr=", xatTrunc(err, 200)), out
	}
}

// Assert via `ldd` (or `[SKIP]` if absent) that an emitted ELF binary is fully static with zero libc links.
// !caps: (!io !fs !exec)
func xatCheckLddStatic(bin any, label any) any {
	ldd := xatWhich("ldd")
	if alEqual(ldd, "") {
		return xatSkip("ldd", alCat(label, " ldd static check"), bin)
	} else {
		res := sysExec([]any{ldd, bin}, "")
		comb := stringDowncase(alCat(alHead(alTail(res)), nth(2, res)))
		if alTruthy(xatContains(comb, "not a dynamic executable")) {
			return nil
		} else {
			return alCat(label, " ldd not static: ", xatTrunc(comb, 200))
		}
	}
}

// objdump output sanity: a present-but-silent/garbage objdump is a FAILURE, never a pass.
// Instruction lines look like "  401000:\t48 89 e5 \tmov ..."; require >= xat-min-objdump-insns of them.
// Minimum disassembled instruction lines required to reject silent or broken `objdump` stubs.
func xatMinObjdumpInsns() any {
	return 4
}

// Count `objdump` instruction lines (marked by `:\t`) to confirm real disassembly occurred.
func xatCountInsnLinesLoop(s any, pos any, acc any) any {
	i := stringFind(s, ":\t", pos)
	if (i < 0) {
		return acc
	} else {
		return xatCountInsnLinesLoop(s, alWrap((i + 2)), alWrap((acc + 1)))
	}
}

// "" when the disassembly looks sane, else the failure reason.
func xatObjdumpVerdict(out any, label any) any {
	if alTruthy(xatContains(out, "(bad)")) {
		return alCat(label, " objdump found (bad) opcode")
	} else if (xatCountInsnLinesLoop(out, 0, 0) < xatMinObjdumpInsns()) {
		return alCat(label, " objdump produced no usable disassembly (", alStr(xatCountInsnLinesLoop(out, 0, 0)), " instruction lines, expected >= ", alStr(xatMinObjdumpInsns()), "); tool present but unusable")
	} else {
		return ""
	}
}

// Phase 0 self-check of the verdict logic (stands in for a silent/garbage stub objdump).
func xatObjdumpSelfcheck() any {
	good := "x:\n  401000:\t48 89 e5\tmov %rsp,%rbp\n  401003:\t90\tnop\n  401004:\t90\tnop\n  401005:\tc3\tret\n"
	if alEqual(xatObjdumpVerdict("", "stub"), "") {
		return "objdump verdict accepted EMPTY output"
	} else if alEqual(xatObjdumpVerdict("Disassembly of section .text:\n", "stub"), "") {
		return "objdump verdict accepted header-only output"
	} else if alEqual(xatObjdumpVerdict(alCat(good, "  401006:\t(bad)\n"), "stub"), "") {
		return "objdump verdict accepted (bad) opcode"
	} else if (!(alEqual(xatObjdumpVerdict(good, "stub"), ""))) {
		return "objdump verdict rejected plausible disassembly"
	} else {
		return nil
	}
}

// Honest PASS-line text: "objdump=0 bad" only when objdump actually ran.
// !caps: (!fs-ro !exec)
func xatObjdumpNote() any {
	if alEqual(xatWhich("objdump"), "") {
		return "objdump=SKIPPED"
	} else {
		return "objdump=0 bad"
	}
}

// Disassemble a GAS-built binary with `objdump -d` and verify zero `(bad)` opcodes (or `[SKIP]` if missing).
// !caps: (!io !fs !exec)
func xatCheckObjdumpGas(bin any, label any) any {
	od := xatWhich("objdump")
	if alEqual(od, "") {
		return xatSkip("objdump", alCat(label, " objdump -d"), bin)
	} else {
		ok, out, err := xatExecCheck([]any{od, "-d", bin}, "", alCat(label, " objdump -d"))
		v := xatObjdumpVerdict(out, alCat(label, " -d"))
		if (ok == nil) {
			return out
		} else if alEqual(v, "") {
			return nil
		} else {
			return v
		}
	}
}

// Disassemble a direct-emitted ELF binary via `objdump` if installed, else log `[SKIP]`.
// !caps: (!io !fs !exec)
func xatCheckObjdumpElf(bin any, label any) any {
	od := xatWhich("objdump")
	if alEqual(od, "") {
		return xatSkip("objdump", alCat(label, " objdump ELF disassembly"), bin)
	} else {
		return xatCheckObjdumpElfRun(od, bin, label)
	}
}

// Read `p_filesz` from the ELF header and disassemble its `.text` slice as raw x86-64 Intel code.
// !caps: (!fs-ro !exec)
func xatCheckObjdumpElfRun(od any, bin any, label any) any {
	raw := readFile(bin)
	n := alLen(raw)
	if (n < 176) {
		return alCat(label, " ELF too small: ", alStr(n))
	} else {
		pFilesz := bytesU64At(raw, 96)
		stopArg := alCat("--stop-address=", alStr(pFilesz))
		ok, out, err := xatExecCheck(
	[]any{
		od,
		"-D",
		"-b",
		"binary",
		"-m",
		"i386:x86-64",
		"-M",
		"intel",
		"--start-address=176",
		stopArg,
		bin,
	},
	"",
	alCat(label, " objdump binary"),
)
		v := xatObjdumpVerdict(out, label)
		if (ok == nil) {
			return out
		} else if alEqual(v, "") {
			return nil
		} else {
			return v
		}
	}
}

// Invoke the native Alien compiler to compile a `.aln` source file into a standalone ELF64 binary.
// !caps: !exec
func xatCompileElf(comp any, entry any, srcPath any, outBin any, label any) any {
	ok, out, err := xatExecCheck(
	[]any{comp, "--call", entry, "--aln-file-arg", srcPath, "--out-elf", outBin},
	"",
	label,
)
	if alTruthy(ok) {
		return nil
	} else {
		return out
	}
}

// Verify every byte of a daemon socket path is >= 0x20 so control characters cannot corrupt shell or RPC framing.
func xatDmPathSafeLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(s, i) < 32) {
		return nil
	} else {
		return xatDmPathSafeLoop(s, alWrap((i + 1)), n)
	}
}

// Check that a socket path is a non-empty string free of ASCII control bytes before launching a compiler daemon.
func xatDmPathSafeP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd((alLen(s) > 0), func() any { return xatDmPathSafeLoop(s, 0, alLen(s)) })
		},
	)
}

// Escape `"` and `\` bytes in a string in linear slices for S-expression daemon RPC requests.
func xatDmEscapeLoop(s any, i any, n any, seg any, acc any) any {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		c := alAt(s, i)
		if ((c == 34) || (c == 92)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xatDmEscapeLoop(
				s,
				alWrap((i + 1)),
				n,
				alWrap((i + 1)),
				alCons(func() any { if (c == 34) { return "\\\"" }; return "\\\\" }(), acc2),
			)
		} else {
			return xatDmEscapeLoop(s, alWrap((i + 1)), n, seg, acc)
		}
	}
}

// Escape quotes and backslashes in a path or argument for transmission over the compiler daemon line protocol.
func xatDmEscape(s any) any {
	return xatDmEscapeLoop(s, 0, alLen(s), 0, nil)
}

// Resolve a potentially relative path against the daemon's recorded working directory `cwd`.
func xatDmAbs(p any, cwd any) any {
	if ((alLen(p) > 0) && (alAt(p, 0) == 47)) {
		return p
	} else {
		return xatPathJoin(cwd, p)
	}
}

// Send one bounded RPC request over a Unix domain socket and read back a single response line within `timeout-ms`.
// !caps: !net
func xatDmRpc(sock any, req any, timeoutMs any) any {
	fd := unixConnect(sock)
	if (fd == nil) {
		return nil
	} else {
		wok := unixWriteBounded(fd, req, 5000)
		line := func() any { if alTruthy(wok) { return unixReadLineBounded(fd, 65535, timeoutMs) }; return nil }()
		_cl := unixClose(fd)
		return line
	}
}

// Gracefully terminate a compiler daemon process (`SIGTERM`, wait up to 500ms, then `SIGKILL`) and unlink its socket and PID files.
// !caps: (!fs !exec)
func xatDmKillPid(pid any, sock any, pidf any) any {
	if (stringp(pid) && (alLen(pid) > 0)) {
		sysExec(
			[]any{
				"/bin/sh",
				"-c",
				"kill -TERM \"$1\" 2>/dev/null || true; i=0; while kill -0 \"$1\" 2>/dev/null && [ \"$i\" -lt 25 ]; do sleep 0.02; i=$((i+1)); done; kill -0 \"$1\" 2>/dev/null && kill -KILL \"$1\" 2>/dev/null || true",
				"_",
				pid,
			},
			"",
		)
	}
	if (stringp(sock) && (alLen(sock) > 0) && alTruthy(xatStatExists(sock))) {
		sysUnlink(sock)
	}
	if (stringp(pidf) && (alLen(pidf) > 0) && alTruthy(xatStatExists(pidf))) {
		sysUnlink(pidf)
	}
	return nil
}

// Spawn a persistent `xa-unix-daemon-serve-air` compiler daemon in `td`, wait for its Unix socket, verify `(ping)` -> `PONG`, and return its handle vector.
// !caps: (!fs !net !exec)
func xatDmStart(comp any, td any, tag any) any {
	sock := xatPathJoin(td, alCat("dm_", tag, ".sock"))
	pidf := xatPathJoin(td, alCat("dm_", tag, ".pid"))
	if ((alLen(sock) > 100) || (!alTruthy(xatDmPathSafeP(sock)))) {
		return nil
	} else {
		shCmd := "set -eu; c=$(readlink -f -- \"$1\" 2>/dev/null || printf '%s' \"$1\"); fp=$(stat -Lc '%d:%i:%s:%Y' -- \"$c\" 2>/dev/null); cwd=$(pwd -P); \"$c\" --call xa-unix-daemon-serve-air --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; printf '%s\\n' \"$pid\" > \"$3\"; i=0; while [ ! -S \"$2\" ] && [ \"$i\" -lt 200 ]; do kill -0 \"$pid\" 2>/dev/null || { rm -f -- \"$3\"; exit 1; }; sleep 0.01; i=$((i+1)); done; if [ ! -S \"$2\" ]; then kill -TERM \"$pid\" 2>/dev/null || true; sleep 0.05; kill -KILL \"$pid\" 2>/dev/null || true; rm -f -- \"$2\" \"$3\"; exit 1; fi; printf '%s\\n%s\\n%s\\n' \"$pid\" \"$fp\" \"$cwd\""
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", comp, sock, pidf}, "")
		if (!(alHead(ex) == 0)) {
			return nil
		} else {
			lines := xatSplitLinesLoop(alHead(alTail(ex)), 0, alLen(alHead(alTail(ex))), nil)
			pid := func() any { if pairp(lines) { return xatTrim(nth(0, lines)) }; return "" }()
			fp := func() any { if (pairp(lines) && pairp(alTail(lines))) { return xatTrim(nth(1, lines)) }; return "" }()
			cwd := func() any { if (pairp(lines) && pairp(alTail(lines)) && pairp(alTail(alTail(lines)))) { return xatTrim(nth(2, lines)) }; return "" }()
			if (alEqual(pid, "") || alEqual(fp, "") || alEqual(cwd, "")) {
				xatDmKillPid(pid, sock, pidf)
				return nil
			} else {
				pong := xatDmRpc(sock, "(ping)\n", 5000)
				if (stringp(pong) && alEqual(xatTrim(pong), "PONG")) {
					return []any{sock, pid, fp, cwd, pidf}
				} else {
					xatDmKillPid(pid, sock, pidf)
					return nil
				}
			}
		}
	}
}

// Shut down a compiler daemon cleanly via `(quit)` and remove its socket/PID files, falling back to `xat-dm-kill-pid` on failure.
// !caps: (!fs !net !exec)
func xatDmStop(dm any) any {
	if (dm == nil) {
		return nil
	} else {
		sock := alAt(dm, 0)
		pid := alAt(dm, 1)
		pidf := alAt(dm, 4)
		bye := xatDmRpc(sock, "(quit)\n", 2000)
		if (stringp(bye) && alEqual(xatTrim(bye), "BYE")) {
			if alTruthy(xatStatExists(sock)) {
				sysUnlink(sock)
			}
			if alTruthy(xatStatExists(pidf)) {
				sysUnlink(pidf)
			}
			return nil
		} else {
			return xatDmKillPid(pid, sock, pidf)
		}
	}
}

// Sweep and kill any orphaned compiler daemon PIDs recorded in `dm_*.pid` files under `td` during suite teardown.
// !caps: !exec
func xatDmKillLeftovers(td any) any {
	sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"pids=''; for f in \"$1\"/dm_*.pid \"$1\"/c_*/dm_*.pid; do [ -f \"$f\" ] || continue; p=$(cat -- \"$f\" 2>/dev/null || true); case \"$p\" in ''|*[!0-9]*) ;; *) kill -TERM \"$p\" 2>/dev/null || true; pids=\"$pids $p\" ;; esac; rm -f -- \"$f\"; done; if [ -n \"$pids\" ]; then i=0; while [ \"$i\" -lt 25 ]; do alive=0; for p in $pids; do kill -0 \"$p\" 2>/dev/null && alive=1; done; [ \"$alive\" = 0 ] && break; sleep 0.02; i=$((i+1)); done; for p in $pids; do kill -0 \"$p\" 2>/dev/null && kill -KILL \"$p\" 2>/dev/null || true; done; fi",
			"_",
			td,
		},
		"",
	)
	return nil
}

// Invoke a standalone cold compiler subprocess (`-O1` packed or `-O2`) to compile `lp` to ELF `bp`, returning `(values ok combined-output)`.
// !caps: !exec
func xatDmColdCompile(comp any, lp any, bp any, o2 any) (any, any) {
	entry := func() any { if alTruthy(o2) { return "xa-compile-air-m4b-elf-o2" }; return "xa-compile-air-m4b-elf-packed" }()
	r := sysExec([]any{comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp}, "")
	return (alHead(r) == 0), alCat(alHead(alTail(r)), nth(2, r))
}

// Compile via warm daemon if live; returns (values ok msg dm-still-healthy).
// On transport failure / 60s timeout, immediately stops the wedged daemon and returns dm-healthy=nil
// so callers drop it and avoid cascading 60s stalls.
// !caps: (!fs !net !exec)
func xatDmCompileEx(dm any, comp any, lp any, bp any, o2 any) (any, any, any) {
	if (dm == nil) {
		ok, msg := xatDmColdCompile(comp, lp, bp, o2)
		return ok, msg, nil
	} else {
		sock := alAt(dm, 0)
		fp := alAt(dm, 2)
		cwd := alAt(dm, 3)
		alp := xatDmAbs(lp, cwd)
		abp := xatDmAbs(bp, cwd)
		if (!(alTruthy(xatDmPathSafeP(alp)) &&
			alTruthy(xatDmPathSafeP(abp)) &&
			alTruthy(xatDmPathSafeP(cwd)))) {
			ok, msg := xatDmColdCompile(comp, lp, bp, o2)
			return ok, msg, true
		} else {
			req := alCat("(compile-v2 \"", xatDmEscape(alp), "\" \"", xatDmEscape(abp), "\" nil t t ", func() any { if alTruthy(o2) { return "t" }; return "nil" }(), " nil nil nil nil \"", fp, "\" \"", xatDmEscape(cwd), "\")\n")
			reply := xatDmRpc(sock, req, 60000)
			if (stringp(reply) && alTruthy(xatStartswith(reply, "OK "))) {
				return true, alSub(reply, 3, alLen(reply)), true
			} else if (stringp(reply) && alTruthy(xatStartswith(reply, "ERR "))) {
				return nil, alSub(reply, 4, alLen(reply)), true
			} else {
				xatDmStop(dm)
				ok, msg := xatDmColdCompile(comp, lp, bp, o2)
				return ok, msg, nil
			}
		}
	}
}

// Compile `lp` to ELF `bp` through the daemon when available (falling back to cold compile) and return `(values ok message)`.
// !caps: (!fs !net !exec)
func xatDmCompile(dm any, comp any, lp any, bp any, o2 any) (any, any) {
	ok, msg, _h := xatDmCompileEx(dm, comp, lp, bp, o2)
	return ok, msg
}

// Compile `lp` to ELF `bp` and return `nil` on success or a labeled truncated error string on failure.
// !caps: (!fs !net !exec)
func xatDmCompileElf(dm any, comp any, lp any, bp any, o2 any, label any) any {
	ok, out := xatDmCompile(dm, comp, lp, bp, o2)
	if alTruthy(ok) {
		return nil
	} else {
		return alCat(label, " failed: ", xatTrunc(out, 240))
	}
}

// Assert that compiling `lp` fails with all expected error substrings, re-verifying against a cold compile if daemon error formatting stripped a prefix.
// !caps: (!fs !net !exec)
func xatDmExpectFailTokens(dm any, comp any, lp any, bp any, o2 any, toks any, label any) any {
	ok, comb, _h := xatDmCompileEx(dm, comp, lp, bp, o2)
	if alTruthy(ok) {
		return alCat(label, " expected non-zero rc, got 0 (out=", xatTrunc(comb, 180), ")")
	} else {
		miss := xatCheckAllTokens(comb, toks)
		if (miss == nil) {
			return nil
		} else if (dm == nil) {
			return alCat(label, " ", miss, " in: ", xatTrunc(comb, 200))
		} else {
			ok2, comb2 := xatDmColdCompile(comp, lp, bp, o2)
			if alTruthy(ok2) {
				return alCat(label, " expected non-zero rc, got 0 (out=", xatTrunc(comb2, 180), ")")
			} else {
				miss2 := xatCheckAllTokens(comb2, toks)
				if (miss2 == nil) {
					return nil
				} else {
					return alCat(label, " ", miss2, " in: ", xatTrunc(comb2, 200))
				}
			}
		}
	}
}

// Unlink a non-empty file path only if it currently exists on disk.
// !caps: !fs
func xatSafeUnlink(path any) any {
	if (stringp(path) && (alLen(path) > 0) && alTruthy(xatStatExists(path))) {
		return sysUnlink(path)
	} else {
		return nil
	}
}

// Check whether both optional GNU `as` and `ld` tools are installed for GAS-backend parity checks.
// !caps: (!fs-ro !exec)
func xatGasAvailable() any {
	return ((!(alEqual(xatWhich("as"), ""))) && (!(alEqual(xatWhich("ld"), ""))))
}

// Cross-check compiled output against the reference `alien-eval` interpreter when present.
// !caps: (!fs-ro !exec)
func xatOracleCheck(evalBin any, srcPath any, fn any, argsStr any, got any, label any) any {
	if (alEqual(evalBin, "") || (xatStatExists(evalBin) == nil)) {
		return nil
	} else {
		argv := func() any { if alEqual(argsStr, "") { return []any{evalBin, "--eval-file", srcPath, "--call", fn} }; return []any{evalBin, "--eval-file", srcPath, "--call", fn, "--args", argsStr} }()
		res := sysExec(argv, "")
		rc := alHead(res)
		out := xatRstripNl(alHead(alTail(res)))
		err := nth(2, res)
		if (!(rc == 0)) {
			return alCat(label, " eval-oracle rc=", alStr(rc), " err=", xatTrunc(err, 200))
		} else if alEqual(out, got) {
			return nil
		} else {
			return alCat(label, " eval-oracle mismatch got=", xatTrunc(got, 160), " oracle=", xatTrunc(out, 160))
		}
	}
}

// Return the first non-nil error string from a list of check outcomes, or nil if all passed.
func xatFirstErr(errs any) any {
	if (errs == nil) {
		return nil
	} else if (alHead(errs) == nil) {
		return xatFirstErr(alTail(errs))
	} else {
		return alHead(errs)
	}
}

// Return the canonical 48-module concatenation order for assembling `src/xa_compiler_all.aln`.
func xatCompilerModules() any {
	return []any{
		"xa_ir_asm",
		"xa_obj_elf",
		"xa_obj_macho",
		"xa_obj_coff",
		"xa_obj_wasm",
		"xa_stdlib",
		"xa_stdlib_embed",
		"xa_air",
		"xa_air_lower",
		"xa_ffi_abi",
		"xa_air_rt",
		"xa_air_rt_pal",
		"xa_air_rt_pal_win",
		"xa_air_rt_w1_num",
		"xa_air_rt_w1_data",
		"xa_air_rt_w1_sys",
		"xa_air_rt_w2_sb",
		"xa_air_rt_w2_par",
		"xa_air_rt_x64_tmpl",
		"xa_air_rt_x64_tmpl_core",
		"xa_air_rt_x64_tmpl_num",
		"xa_air_rt_x64_tmpl_data",
		"xa_air_rt_x64_tmpl_sys",
		"xa_air_rt_x64_tmpl_sb",
		"xa_air_rt_x64_tmpl_par",
		"xa_air_rt_x64_tmpl_pal",
		"xa_air_opt",
		"xa_air_ra",
		"xa_be_x64",
		"xa_be_a64",
		"xa_be_wasm",
		"xa_comp_mac",
		"xa_comp_traits",
		"xa_comp_types",
		"xa_comp_o2",
		"xa_comp_caps",
		"xa_comp_mod",
		"xa_acr_driver",
		"xa_acr_x64_switch",
		"xa_acr_a64_switch",
		"xa_acr_links",
		"xa_acr_runtime",
		"xa_acr_dirty_io",
		"xa_acr_reactor",
		"xa_acr_par",
		"xa_acr_pass",
		"xa_acr_compile",
		"xa_acr_compile_a64",
	}
}

// Concatenate all compiler module `.aln` sources in order to verify parity with `xa_compiler_all.aln`.
// !caps: !fs-ro
func xatReadModsLoop(dir any, mods any, acc any) any {
	if (mods == nil) {
		joined := stringJoin(reverse(acc), "\n")
		n := alLen(joined)
		if ((n > 0) && (alAt(joined, alWrap((n - 1))) == 10)) {
			return joined
		} else {
			return alCat(joined, "\n")
		}
	} else {
		p := xatPathJoin(dir, alCat(alHead(mods), ".aln"))
		return xatReadModsLoop(dir, alTail(mods), alCons(readFile(p), acc))
	}
}

// Names the compiler source may call that tools/bootstrap/stage0_vm.c MUST provide: the cold Stage-0 VM evaluates
// the compiler source, so a name missing from the VM only fails ~minutes into `make bootstrap`.
// build/alien-runner (stage0-map-vs-vm) checks every name in this list is a key of the VM primitives table.
func xatStage0VmNames() any {
	return []any{
		"cons",
		"car",
		"cdr",
		"cadr",
		"cddr",
		"caar",
		"cdar",
		"list",
		"null",
		"not",
		"pairp",
		"symbolp",
		"stringp",
		"numberp",
		"functionp",
		"eq",
		"equal",
		"append",
		"reverse",
		"length",
		"nth",
		"elt",
		"assoc",
		"member",
		"+",
		"-",
		"*",
		"/",
		"mod",
		"<",
		">",
		"<=",
		">=",
		"=",
		"string-length",
		"string-ref",
		"substring",
		"string-append",
		"string-downcase",
		"char-code",
		"string-to-symbol",
		"symbol-to-string",
		"string-to-number",
		"number-to-string",
		"funcall",
		"apply",
		"read-file",
		"write-file",
		"read-line",
		"cli-args",
		"format-sexp",
		"format-program",
		"print",
		"print-err",
		"error",
		"vec",
		"vec-ref",
		"vec-set",
		"vec-len",
		"vecp",
		"make-map",
		"map-get",
		"map-put",
		"map-has",
		"map-del",
		"map-len",
		"map-keys",
		"mapp",
		"fx+",
		"fx-",
		"fx*",
		"fx/",
		"fxmod",
		"fx<",
		"fx>",
		"fx<=",
		"fx>=",
		"fx=",
		"fxand",
		"fxor",
		"fxxor",
		"fxshl",
		"fxshr",
		"char-code-at",
		"string-eq-at",
		"string-find",
		"string-join",
		"bytes-byte",
		"bytes-u32",
		"bytes-u64",
		"bytes-concat",
		"len",
		"at",
		"put",
		"str",
		"sym",
		"int",
		"cat",
		"sub",
		"byte",
		"get",
		"has",
		"del",
		"map",
		"i64-vec-make",
		"i64-vec-from-list",
		"i64-vec-len",
		"i64-vec-ref",
		"i64-vec-set",
		"i64-vec-sum",
		"i64-vecp",
		"f64-vec-len",
		"f64-vec-ref",
		"f64-vec-add",
		"f64-vec-mul",
		"f64-vec-scale",
		"f64-vec-sum",
		"f64-vec-axpy",
		"f64-vec-set",
		"f64",
		"f64->int",
		"f64->str",
		"f64p",
		"f64+",
		"f64-",
		"f64*",
		"f64/",
		"f64sqrt",
		"f64<",
		"f64>",
		"f64=",
		"mmap-file",
		"xa-try",
		"xa-jit-sandbox",
		"xa-jit-sandbox-stats",
		"bytes-byte",
		"bytes-u32",
		"bytes-u64",
		"bytes-concat",
		"pmap",
		"pmap-vec",
		"pfold",
		"force",
		"futurep",
	}
}

// Natively provided, never evaluated by the Stage-0 VM (daemon / JIT / sockets / fs / binary XAO7); must NOT be in the VM list.
func xatStage0NativeOnlyNames() any {
	return []any{
		"xa-jit-sandbox-isolated",
		"xa-write-elf-raw",
		"unix-listen",
		"unix-accept",
		"unix-connect",
		"unix-read-line",
		"unix-read-line-bounded",
		"unix-write",
		"unix-write-bounded",
		"unix-close",
		"sys-argv",
		"sys-stat",
		"sys-lstat",
		"sys-readlink",
		"sys-getcwd",
		"sys-unlink",
		"sys-exec",
		"proc-spawn",
		"proc-write",
		"proc-read-line",
		"proc-wait",
		"append-file",
		"write-stdout",
	}
}

// Build the combined lookup set of Stage-0 VM primitives and native-only compiler builtins.
func xatStage0BuiltinsMap() any {
	return xatMapPutList(xatMapPutList(map[any]any{}, xatStage0VmNames()), xatStage0NativeOnlyNames())
}

// Build the lookup set of special forms recognized by the Phase 0 static auditor.
func xatSpecialsMap() any {
	return xatMapPutList(
		map[any]any{},
		[]any{
			"quote",
			"quasiquote",
			"unquote",
			"unquote-splicing",
			"if",
			"let",
			"let*",
			"and",
			"or",
			"cond",
			"case",
			"lambda",
			"progn",
			"catch-return",
			"return-val",
			"values",
			"mv-let",
			"bind",
			"par-let",
			"future",
			"->>",
		},
	)
}

// Match top-level function definition heads (`defun`, `defun-local`, `def`, `def-`).
func xatIsDefunHead(hd any) any {
	return (alEq(hd, alSym("defun")) ||
		alEq(hd, alSym("defun-local")) ||
		alEq(hd, alSym("def")) ||
		alEq(hd, alSym("def-")))
}

// Match `struct` / `defstruct` definition heads during arity collection.
func xatIsStructHead(hd any) any {
	return (alEq(hd, alSym("defstruct")) || alEq(hd, alSym("struct")))
}

// Match top-level `type` alias declaration heads.
func xatIsTypeHead(hd any) any {
	return alEq(hd, alSym("type"))
}

// Validate that a `!`-prefixed effect parameter has a non-empty suffix not colliding with builtin caps or unique bases.
func xatEffParamValidP(nm any) any {
	if ((alLen(nm) <= 1) || (!(alAt(nm, 0) == 33))) {
		return nil
	} else {
		suf := alSub(nm, 1, alLen(nm))
		return (!(alEqual(suf, "io") ||
			alEqual(suf, "fs") ||
			alEqual(suf, "fs-ro") ||
			alEqual(suf, "fs-rw") ||
			alEqual(suf, "net") ||
			alEqual(suf, "exec") ||
			alEqual(suf, "actors") ||
			alEqual(suf, "jit") ||
			alEqual(suf, "try") ||
			alEqual(suf, "dyn") ||
			alEqual(suf, "pure") ||
			alEqual(suf, "vec") ||
			alEqual(suf, "map") ||
			alEqual(suf, "i64-vec") ||
			alEqual(suf, "f64-vec") ||
			alEqual(suf, "f32-vec") ||
			alEqual(suf, "i32-vec") ||
			alEqual(suf, "u8-vec")))
	}
}

// Validate that a generic header tail is a proper list of distinct non-reserved type (and optionally effect) parameters.
// Validate a generic header's type-parameter list: plain names, `!eff` variables when enabled, and Wave-T9C
// `(a Trait ...)` trait-constraint entries when `allow-con` is set (never on struct/data/type headers).
func xatTparamsValidP(tps any, seen any, allowEff any, allowCon any) any {
	if (tps == nil) {
		return true
	} else if (pairp(tps) && pairp(alHead(tps)) && alTruthy(allowCon)) {
		ent := alHead(tps)
		if ((xatProperListP(ent) == nil) || (pairp(alTail(ent)) == nil) || (xatSymsNonemptyP(ent) == nil)) {
			return nil
		} else {
			nm := stringDowncase(alStr(alHead(ent)))
			if (alEqual(nm, "t") || alHas(seen, nm) || (alAt(nm, 0) == 33)) {
				return nil
			} else {
				return xatTparamsValidP(alTail(tps), alPut(seen, nm, true), allowEff, allowCon)
			}
		}
	} else if (pairp(tps) && (!(alHead(tps) == nil)) && symbolp(alHead(tps))) {
		nm := stringDowncase(alStr(alHead(tps)))
		if (alEqual(nm, "t") || alHas(seen, nm)) {
			return nil
		} else if ((alLen(nm) > 0) && (alAt(nm, 0) == 33)) {
			if (alTruthy(allowEff) && alTruthy(xatEffParamValidP(nm))) {
				return xatTparamsValidP(alTail(tps), alPut(seen, nm, true), allowEff, allowCon)
			} else {
				return nil
			}
		} else {
			return xatTparamsValidP(alTail(tps), alPut(seen, nm, true), allowEff, allowCon)
		}
	} else {
		return nil
	}
}

// Check that every element of a list is a non-nil symbol (a trait-constraint entry carries only names).
func xatSymsNonemptyP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && (!(alHead(xs) == nil)) && symbolp(alHead(xs))) {
		return xatSymsNonemptyP(alTail(xs))
	} else {
		return nil
	}
}

// Extract the defined symbol from a plain `name` or generic `(name tp1 ...)` header, allowing `!eff` vars and
// trait constraints when enabled.
func xatHdrSym(hdr any, allowEff any, allowCon any) any {
	if ((!(hdr == nil)) && symbolp(hdr) && (!(alEqual(stringDowncase(alStr(hdr)), "t")))) {
		return hdr
	} else if (pairp(hdr) &&
		(!(alHead(hdr) == nil)) &&
		symbolp(alHead(hdr)) &&
		(!(alEqual(stringDowncase(alStr(alHead(hdr))), "t"))) &&
		pairp(alTail(hdr)) &&
		alTruthy(xatTparamsValidP(alTail(hdr), map[any]any{}, allowEff, allowCon))) {
		return alHead(hdr)
	} else {
		return nil
	}
}

// Extract the defined symbol from a `def`/`defun` header, allowing valid `!`-prefixed effect parameters and
// Wave-T9C `(a Trait ...)` constrained type parameters.
func xatDefHdrSym(hdr any) any {
	return xatHdrSym(hdr, true, true)
}

// Extract the defined symbol from a `type`/`struct`/`data`/`trait` header, allowing Wave-T9B `!e` effect parameters
// (concrete capability and uniqueness sigils stay rejected by xat-eff-param-valid-p; constraints are def-only).
func xatTypeHdrSym(hdr any) any {
	return xatHdrSym(hdr, true, nil)
}

// Collect type-parameter names from a generic `(name tp1 ...)` header into a lookup map for struct-field disambiguation.
func xatHdrTparamsMapLoop(tps any, acc any) any {
	if (pairp(tps) == nil) {
		return acc
	} else {
		return xatHdrTparamsMapLoop(
			alTail(tps),
			func() any {
				if ((!(alHead(tps) == nil)) && symbolp(alHead(tps))) {
					return alPut(acc, stringDowncase(alStr(alHead(tps))), true)
				} else if (pairp(alHead(tps)) && (!(alHead(alHead(tps)) == nil)) && symbolp(alHead(alHead(tps)))) {
					return alPut(acc, stringDowncase(alStr(alHead(alHead(tps)))), true)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Build a lookup map of generic type parameters declared on a struct header, or an empty map for plain headers.
func xatHdrTparamsMap(hdr any) any {
	if pairp(hdr) {
		return xatHdrTparamsMapLoop(alTail(hdr), map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Recognize type annotations (builtins, generic params, declared aliases/structs, or compound forms) in struct field specs.
func xatIsTypeSpec(t0 any, tpset any, tdecls any) any {
	if pairp(t0) {
		return true
	} else if symbolp(t0) {
		s := stringDowncase(alStr(t0))
		return (alEqual(s, "i64") ||
			alEqual(s, "int") ||
			alEqual(s, "fixnum") ||
			alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "sym") ||
			alEqual(s, "symbol") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean") ||
			alEqual(s, "any") ||
			alEqual(s, "list") ||
			alEqual(s, "pair") ||
			alEqual(s, "vec") ||
			alEqual(s, "vector") ||
			alEqual(s, "pvec") ||
			alEqual(s, "!vec") ||
			alEqual(s, "map") ||
			alEqual(s, "!map") ||
			alEqual(s, "slice") ||
			alEqual(s, "f64-vec") ||
			alEqual(s, "i64-vec") ||
			alEqual(s, "f32-vec") ||
			alEqual(s, "i32-vec") ||
			alEqual(s, "u8-vec") ||
			alEqual(s, "pid") ||
			alEqual(s, "bytes") ||
			alEqual(s, "fn") ||
			alEqual(s, "function") ||
			alEqual(s, "?") ||
			alEqual(s, "tuple") ||
			alEqual(s, "future") ||
			alEqual(s, "values") ||
			alHas(tpset, s) ||
			alHas(tdecls, s))
	} else {
		return nil
	}
}

// Normalize both parenthesized and flat `struct`/`defstruct` field declarations into a field list.
func xatStructFields(f any, tpset any, tdecls any) any {
	r2 := alTail(alTail(f))
	if (r2 == nil) {
		return nil
	} else if (alTail(r2) == nil) {
		f0 := alHead(r2)
		if (f0 == nil) {
			return nil
		} else if pairp(f0) {
			if (symbolp(alHead(f0)) &&
				pairp(alTail(f0)) &&
				(alTail(alTail(f0)) == nil) &&
				alTruthy(xatIsTypeSpec(nth(1, f0), tpset, tdecls))) {
				return r2
			} else {
				return f0
			}
		} else {
			return r2
		}
	} else {
		return r2
	}
}

// Register generated `struct-field` (arity 1) and `struct-with-field` (arity 2) helpers in the arity table.
func xatAddStructFieldArities(nstr any, fields any, arities any, names any) (any, any) {
	if (fields == nil) {
		return arities, names
	} else {
		sp := alHead(fields)
		fsym := func() any { if pairp(sp) { return alHead(sp) }; return sp }()
		if symbolp(fsym) {
			fnm := stringDowncase(alStr(fsym))
			accNm := alCat(nstr, "-", fnm)
			updNm := alCat(nstr, "-with-", fnm)
			a1 := alPut(alPut(arities, accNm, 1), updNm, 2)
			return xatAddStructFieldArities(nstr, alTail(fields), a1, alCons(updNm, alCons(accNm, names)))
		} else {
			return xatAddStructFieldArities(nstr, alTail(fields), arities, names)
		}
	}
}

// Recognize the `&rest` marker introducing a function's rest parameter (never a bound variable, never counted in arity).
func xatRestMarkerP(p any) any {
	return ((!(p == nil)) && symbolp(p) && alEqual(stringDowncase(alStr(p)), "&rest"))
}

// Count a parameter list's declared arity, skipping the `&rest` marker so `(a &rest (xs (list T)))` stays arity 2.
func xatParamsArity(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		return xatParamsArity(
			alTail(ps),
			func() any { if alTruthy(xatRestMarkerP(alHead(ps))) { return acc }; return alWrap((acc + 1)) }(),
		)
	}
}

// Count only the fixed leading parameters, stopping at `&rest`, and report whether the list declares
// a variadic tail, so `(a &rest (xs (list T)))` is 1 fixed parameter plus any number of rest arguments.
func xatParamsFixedArity(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return alValues(acc, nil)
	} else if alTruthy(xatRestMarkerP(alHead(ps))) {
		return alValues(acc, true)
	} else {
		return xatParamsFixedArity(alTail(ps), alWrap((acc + 1)))
	}
}

// Symbol-table key marking a collected function as variadic, kept out of the function namespace by
// the embedded space (every auditable definition is a single `xa-` prefixed token).
func xatVarfnKey(nm any) any {
	return alCat("&rest ", nm)
}

// Check a call's argument count against the collected arity table: a variadic `&rest` callee accepts
// its fixed leading parameters plus any number of rest arguments, a fixed callee an exact match.
func xatArityCallOkP(nm any, got any, arities any) any {
	exp := alGet(arities, nm)
	if alHas(arities, xatVarfnKey(nm)) {
		return (got >= exp)
	} else {
		return (got == exp)
	}
}

// Extract the parameter symbol from either a bare parameter or typed `(name Type [pred])` form, or nil if invalid.
func xatParamSym(p any) any {
	if ((!(p == nil)) && symbolp(p)) {
		return p
	} else if (pairp(p) &&
		(!(alHead(p) == nil)) &&
		symbolp(alHead(p)) &&
		pairp(alTail(p)) &&
		((alTail(alTail(p)) == nil) || (pairp(alTail(alTail(p))) && (alTail(alTail(alTail(p))) == nil)))) {
		return alHead(p)
	} else {
		return nil
	}
}

// Extract the bound variable symbol from a bare `x` or typed `(x Type)` let/let* binding LHS, or nil if invalid.
func xatLetBindSym(lhs any) any {
	if ((!(lhs == nil)) && symbolp(lhs)) {
		return lhs
	} else if (pairp(lhs) &&
		(!(alHead(lhs) == nil)) &&
		symbolp(alHead(lhs)) &&
		pairp(alTail(lhs)) &&
		(alTail(alTail(lhs)) == nil)) {
		return alHead(lhs)
	} else {
		return nil
	}
}

// Check whether a type annotation carries a `!` uniqueness prefix (symbol, string, or parameterized `(!vec T)`).
func xatTypeIsUniqueP(typ any) any {
	if symbolp(typ) {
		s := alStr(typ)
		return ((alLen(s) > 0) && (alAt(s, 0) == 33))
	} else if stringp(typ) {
		return ((alLen(typ) > 0) && (alAt(typ, 0) == 33))
	} else if pairp(typ) {
		hd := alHead(typ)
		if symbolp(hd) {
			s := alStr(hd)
			return ((alLen(s) > 0) && (alAt(s, 0) == 33))
		} else if stringp(hd) {
			return ((alLen(hd) > 0) && (alAt(hd, 0) == 33))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extract the bound variable symbol from a bare `x` or typed `(x Type)` lambda/bind spec, rejecting `!` unique types.
func xatLamBindSym(spec any) any {
	if ((!(spec == nil)) && symbolp(spec)) {
		return spec
	} else if (pairp(spec) &&
		(!(alHead(spec) == nil)) &&
		symbolp(alHead(spec)) &&
		pairp(alTail(spec)) &&
		(alTail(alTail(spec)) == nil) &&
		(!alTruthy(xatTypeIsUniqueP(alHead(alTail(spec)))))) {
		return alHead(spec)
	} else {
		return nil
	}
}

// Strip an optional `-> ReturnType` annotation from a `lambda` body form list.
func xatLambdaBody(rest any) any {
	if (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(alStr(alHead(rest)), "->") &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest)))) {
		return alTail(alTail(rest))
	} else {
		return rest
	}
}

// Strip leading `requires`/`ensures`/`decreases` clauses before auditing a function body.
func xatStripContracts(rest any) any {
	if (pairp(rest) && pairp(alTail(rest))) {
		f0 := alHead(rest)
		if (pairp(f0) &&
			symbolp(alHead(f0)) &&
			alTruthy(func() any {
				hn := stringDowncase(alStr(alHead(f0)))
				return (alEqual(hn, "requires") || alEqual(hn, "ensures") || alEqual(hn, "decreases"))
			}())) {
			return xatStripContracts(alTail(rest))
		} else {
			return rest
		}
	} else {
		return rest
	}
}

// Verify every element of a parenthesized capability clause is a `!`-prefixed symbol in a proper list.
func xatEffListP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) &&
		symbolp(alHead(xs)) &&
		alTruthy(func() any {
			s := alStr(alHead(xs))
			return ((alLen(s) > 0) && (alAt(s, 0) == 33))
		}())) {
		return xatEffListP(alTail(xs))
	} else {
		return nil
	}
}

// Strip an optional `!cap` or `(!cap ...)` annotation before auditing a function body.
func xatStripCap(rest any) any {
	if (pairp(rest) && pairp(alTail(rest))) {
		c0 := alHead(rest)
		if (symbolp(c0) &&
			alTruthy(func() any {
				s := alStr(c0)
				return ((alLen(s) > 0) && (alAt(s, 0) == 33))
			}())) {
			return alTail(rest)
		} else if (pairp(c0) && alTruthy(xatEffListP(c0))) {
			return alTail(rest)
		} else {
			return rest
		}
	} else {
		return rest
	}
}

// Extract the executable body forms of a `def`/`defun` after optional `-> Type`, capabilities, and contracts.
func xatDefunBody(f any) any {
	rest := alTail(alTail(alTail(f)))
	body0 := func() any {
		if (pairp(rest) &&
			symbolp(alHead(rest)) &&
			alEqual(alStr(alHead(rest)), "->") &&
			pairp(alTail(rest)) &&
			pairp(alTail(alTail(rest)))) {
			return alTail(alTail(rest))
		} else {
			return rest
		}
	}()
	return xatStripContracts(xatStripCap(body0))
}

// Register each Wave-T9C trait method signature `(m ((x a) ...) -> T)` as a callable name with its arity, so
// calls that dispatch through the trait are neither unbound nor mis-arity in the static audit.
func xatAddTraitMethods(sigs any, arities any, names any) (any, any) {
	if (pairp(sigs) == nil) {
		return arities, names
	} else {
		sg := alHead(sigs)
		if (pairp(sg) && (!(alHead(sg) == nil)) && symbolp(alHead(sg)) && pairp(alTail(sg))) {
			ar, _var := xatParamsFixedArity(alHead(alTail(sg)), 0)
			return xatAddTraitMethods(
				alTail(sigs),
				alPut(arities, alStr(alHead(sg)), ar),
				alCons(alStr(alHead(sg)), names),
			)
		} else {
			return xatAddTraitMethods(alTail(sigs), arities, names)
		}
	}
}

// Collect declared arities and symbol names for all top-level functions and structs in the compiler source.
func xatCollectAritiesLoop(forms any, arities any, names any, tdecls any) (any, any) {
	if (pairp(forms) == nil) {
		return arities, reverse(names)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			if (alTruthy(xatIsDefunHead(alHead(f))) && pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
				hsym := xatDefHdrSym(alHead(alTail(f)))
				if (!(hsym == nil)) {
					ar, isVar := xatParamsFixedArity(nth(2, f), 0)
					nm := alStr(hsym)
					a1 := alPut(arities, nm, ar)
					a2 := func() any { if alTruthy(isVar) { return alPut(a1, xatVarfnKey(nm), true) }; return a1 }()
					return xatCollectAritiesLoop(alTail(forms), a2, alCons(nm, names), tdecls)
				} else {
					return xatCollectAritiesLoop(alTail(forms), arities, names, tdecls)
				}
			} else if (alEq(alHead(f), alSym("trait")) &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				(!(xatTypeHdrSym(alHead(alTail(f))) == nil))) {
				a1, n1 := xatAddTraitMethods(alTail(alTail(f)), arities, names)
				return xatCollectAritiesLoop(alTail(forms), a1, n1, tdecls)
			} else if (alTruthy(xatIsStructHead(alHead(f))) && pairp(alTail(f))) {
				hsym := xatTypeHdrSym(alHead(alTail(f)))
				if (!(hsym == nil)) {
					nstr := stringDowncase(alStr(hsym))
					tpset := xatHdrTparamsMap(alHead(alTail(f)))
					fields := xatStructFields(f, tpset, tdecls)
					mkNm := alCat("make-", nstr)
					prNm := alCat(nstr, "-p")
					a0 := alPut(alPut(arities, mkNm, xatListLen(fields)), prNm, 1)
					n0 := alCons(prNm, alCons(mkNm, names))
					a1, n1 := xatAddStructFieldArities(nstr, fields, a0, n0)
					return xatCollectAritiesLoop(alTail(forms), a1, n1, tdecls)
				} else {
					return xatCollectAritiesLoop(alTail(forms), arities, names, tdecls)
				}
			} else {
				return xatCollectAritiesLoop(alTail(forms), arities, names, tdecls)
			}
		} else {
			return xatCollectAritiesLoop(alTail(forms), arities, names, tdecls)
		}
	}
}

// Collect top-level `type` and `struct`/`defstruct` declared type names for namespace, uniqueness, and field-type checks.
func xatCollectTypeNamesLoop(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			if (alTruthy(xatIsTypeHead(alHead(f))) &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				(alTail(alTail(alTail(f))) == nil)) {
				hsym := xatTypeHdrSym(alHead(alTail(f)))
				if (!(hsym == nil)) {
					return xatCollectTypeNamesLoop(alTail(forms), alCons(stringDowncase(alStr(hsym)), acc))
				} else {
					return xatCollectTypeNamesLoop(alTail(forms), acc)
				}
			} else if (alTruthy(xatIsStructHead(alHead(f))) && pairp(alTail(f))) {
				hsym := xatTypeHdrSym(alHead(alTail(f)))
				if (!(hsym == nil)) {
					return xatCollectTypeNamesLoop(alTail(forms), alCons(stringDowncase(alStr(hsym)), acc))
				} else {
					return xatCollectTypeNamesLoop(alTail(forms), acc)
				}
			} else if (alEq(alHead(f), alSym("trait")) && pairp(alTail(f))) {
				hsym := xatTypeHdrSym(alHead(alTail(f)))
				if (!(hsym == nil)) {
					return xatCollectTypeNamesLoop(alTail(forms), alCons(stringDowncase(alStr(hsym)), acc))
				} else {
					return xatCollectTypeNamesLoop(alTail(forms), acc)
				}
			} else {
				return xatCollectTypeNamesLoop(alTail(forms), acc)
			}
		} else {
			return xatCollectTypeNamesLoop(alTail(forms), acc)
		}
	}
}

// Collect duplicate names within a top-level definition list so Phase 0 catches accidental redefinitions.
func xatFindDupNamesLoop(names any, seen any, bad any) any {
	if (pairp(names) == nil) {
		return reverse(bad)
	} else {
		nm := alHead(names)
		if alHas(seen, nm) {
			return xatFindDupNamesLoop(alTail(names), seen, alCons(nm, bad))
		} else {
			return xatFindDupNamesLoop(alTail(names), alPut(seen, nm, true), bad)
		}
	}
}

// Validate bare or typed parameter specs and bind their runtime variable names in the lexical scope map.
func xatAuditParams(params any, bmap any, fn any, issues any) any {
	if (params == nil) {
		return alValues(bmap, issues)
	} else if (pairp(params) == nil) {
		return alValues(bmap, alCons(alCat(fn, ":bad_params"), issues))
	} else if alTruthy(xatRestMarkerP(alHead(params))) {
		return xatAuditParams(alTail(params), bmap, fn, issues)
	} else {
		ps := xatParamSym(alHead(params))
		if (ps == nil) {
			return xatAuditParams(alTail(params), bmap, fn, alCons(alCat(fn, ":bad_param"), issues))
		} else {
			return xatAuditParams(alTail(params), alPut(bmap, alStr(ps), true), fn, issues)
		}
	}
}

// Push multiple sub-expressions paired with the same lexical bound map onto the static-audit work stack.
func xatPushSameBound(exprs any, bmap any, stk any) any {
	if (pairp(exprs) == nil) {
		return stk
	} else {
		return xatPushSameBound(alTail(exprs), bmap, alCons(alCons(alHead(exprs), bmap), stk))
	}
}

// Validate parallel `let` binding pairs (bare or typed), scheduling RHSs under the outer scope while building the body scope.
func xatAuditLetBinds(bnds any, oldb any, newb any, fn any, stk any, issues any) any {
	if (bnds == nil) {
		return alValues(newb, stk, issues)
	} else if (pairp(bnds) == nil) {
		return alValues(newb, stk, alCons(alCat(fn, ":bad_let"), issues))
	} else {
		b := alHead(bnds)
		vsym := func() any { if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) { return xatLetBindSym(alHead(b)) }; return nil }()
		if (vsym == nil) {
			return xatAuditLetBinds(alTail(bnds), oldb, newb, fn, stk, alCons(alCat(fn, ":bad_let"), issues))
		} else {
			vnm := alStr(vsym)
			rhs := alHead(alTail(b))
			return xatAuditLetBinds(
				alTail(bnds),
				oldb,
				alPut(newb, vnm, true),
				fn,
				alCons(alCons(rhs, oldb), stk),
				issues,
			)
		}
	}
}

// Validate sequential `let*` binding pairs (bare or typed), extending scope incrementally for each subsequent RHS.
func xatAuditLetstarBinds(bnds any, curb any, fn any, stk any, issues any) any {
	if (bnds == nil) {
		return alValues(curb, stk, issues)
	} else if (pairp(bnds) == nil) {
		return alValues(curb, stk, alCons(alCat(fn, ":bad_let*"), issues))
	} else {
		b := alHead(bnds)
		vsym := func() any { if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) { return xatLetBindSym(alHead(b)) }; return nil }()
		if (vsym == nil) {
			return xatAuditLetstarBinds(alTail(bnds), curb, fn, stk, alCons(alCat(fn, ":bad_let*"), issues))
		} else {
			vnm := alStr(vsym)
			rhs := alHead(alTail(b))
			return xatAuditLetstarBinds(
				alTail(bnds),
				alPut(curb, vnm, true),
				fn,
				alCons(alCons(rhs, curb), stk),
				issues,
			)
		}
	}
}

// Push all test and body forms from `cond` clauses onto the static-audit stack.
func xatAuditCondPush(cls any, bmap any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xatAuditCondPush(alTail(cls), bmap, xatPushSameBound(cl, bmap, stk))
		} else {
			return xatAuditCondPush(alTail(cls), bmap, stk)
		}
	}
}

// Push only the body expressions of `case` clauses (skipping literal keys) onto the static-audit stack.
func xatAuditCasePush(cls any, bmap any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xatAuditCasePush(alTail(cls), bmap, xatPushSameBound(alTail(cl), bmap, stk))
		} else {
			return xatAuditCasePush(alTail(cls), bmap, stk)
		}
	}
}

// Validate bare or typed `(x Type)` lambda parameter specs (rejecting duplicates and `!` unique types) into scope,
// passing over the `&rest` marker so only its trailing binder enters the lambda's lexical scope.
func xatAuditLamParams(params any, bmap any, seen any, fn any, issues any) any {
	if (params == nil) {
		return alValues(bmap, issues)
	} else if (pairp(params) == nil) {
		return alValues(bmap, alCons(alCat(fn, ":bad_lambda"), issues))
	} else if alTruthy(xatRestMarkerP(alHead(params))) {
		return xatAuditLamParams(alTail(params), bmap, seen, fn, issues)
	} else {
		ps := xatLamBindSym(alHead(params))
		if (ps == nil) {
			return xatAuditLamParams(alTail(params), bmap, seen, fn, alCons(alCat(fn, ":bad_lambda"), issues))
		} else {
			pnm := alStr(ps)
			if alHas(seen, pnm) {
				return xatAuditLamParams(alTail(params), bmap, seen, fn, alCons(alCat(fn, ":bad_lambda"), issues))
			} else {
				return xatAuditLamParams(alTail(params), alPut(bmap, pnm, true), alPut(seen, pnm, true), fn, issues)
			}
		}
	}
}

// Validate and bind bare or typed `(var Type)` target variable names of a `mv-let`/`bind` form.
func xatAuditMvVars(vars any, bmap any, seen any, fn any, issues any) any {
	if (vars == nil) {
		return alValues(bmap, issues)
	} else if (pairp(vars) == nil) {
		return alValues(bmap, alCons(alCat(fn, ":bad_mv_let"), issues))
	} else {
		vs := xatLamBindSym(alHead(vars))
		if (vs == nil) {
			return xatAuditMvVars(alTail(vars), bmap, seen, fn, alCons(alCat(fn, ":bad_mv_let"), issues))
		} else {
			vnm := alStr(vs)
			if alHas(seen, vnm) {
				return xatAuditMvVars(alTail(vars), bmap, seen, fn, alCons(alCat(fn, ":bad_mv_let"), issues))
			} else {
				return xatAuditMvVars(alTail(vars), alPut(bmap, vnm, true), alPut(seen, vnm, true), fn, issues)
			}
		}
	}
}

// Reject special forms that cannot legally appear as `->>` thread steps during static auditing.
func xatThreadBadHeadP(h any) any {
	return (alEqual(h, "quote") ||
		alEqual(h, "__xa_vec_lit") ||
		alEqual(h, "if") ||
		alEqual(h, "cond") ||
		alEqual(h, "case") ||
		alEqual(h, "match") ||
		alEqual(h, "recv-match") ||
		alEqual(h, "let") ||
		alEqual(h, "let*") ||
		alEqual(h, "par-let") ||
		alEqual(h, "mv-let") ||
		alEqual(h, "bind") ||
		alEqual(h, "lambda") ||
		alEqual(h, "progn") ||
		alEqual(h, "and") ||
		alEqual(h, "or") ||
		alEqual(h, "def") ||
		alEqual(h, "defun") ||
		alEqual(h, "def-") ||
		alEqual(h, "defun-local") ||
		alEqual(h, "struct") ||
		alEqual(h, "defstruct") ||
		alEqual(h, "data") ||
		alEqual(h, "module") ||
		alEqual(h, "import") ||
		alEqual(h, "export") ||
		alEqual(h, "setq") ||
		alEqual(h, "defvar") ||
		alEqual(h, "while") ||
		alEqual(h, "with-arena") ||
		alEqual(h, "catch-return") ||
		alEqual(h, "return-val") ||
		alEqual(h, "values") ||
		alEqual(h, "future") ||
		alEqual(h, "map") ||
		alEqual(h, "->>"))
}

// Check that a list is nil-terminated rather than dotted.
func xatProperListP(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xatProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Audit each `->>` pipeline step for valid heads, no local shadowing, and exact arity (+1 threaded arg).
func xatAuditThreadSteps(fn any, steps any, bound any, arities any, builtins any, stk any, issues any) any {
	if (steps == nil) {
		return alValues(stk, issues)
	} else if (!pairp(steps)) {
		return alValues(stk, alCons(alCat(fn, ":bad_thread"), issues))
	} else {
		st := alHead(steps)
		if symbolp(st) {
			sh := alStr(st)
			iss1 := func() any {
				if ((st == nil) || alTruthy(xatThreadBadHeadP(sh))) {
					return alCons(alCat(fn, ":bad_thread:", sh), issues)
				} else if alHas(bound, sh) {
					return alCons(alCat(fn, ":call_local:", sh), issues)
				} else if alHas(arities, sh) {
					if alTruthy(xatArityCallOkP(sh, 1, arities)) {
						return issues
					} else {
						return alCons(alCat(fn, ":arity:", sh), issues)
					}
				} else if alHas(builtins, sh) {
					return issues
				} else {
					return alCons(alCat(fn, ":unknown:", sh), issues)
				}
			}()
			return xatAuditThreadSteps(fn, alTail(steps), bound, arities, builtins, stk, iss1)
		} else if (pairp(st) && alTruthy(xatProperListP(st))) {
			shd := alHead(st)
			sargs := alTail(st)
			if (symbolp(shd) == nil) {
				return xatAuditThreadSteps(
					fn,
					alTail(steps),
					bound,
					arities,
					builtins,
					xatPushSameBound(sargs, bound, stk),
					alCons(alCat(fn, ":non_sym_head"), issues),
				)
			} else {
				sh := alStr(shd)
				iss1 := func() any {
					if ((shd == nil) || alTruthy(xatThreadBadHeadP(sh))) {
						return alCons(alCat(fn, ":bad_thread:", sh), issues)
					} else if alHas(bound, sh) {
						return alCons(alCat(fn, ":call_local:", sh), issues)
					} else if alHas(arities, sh) {
						if alTruthy(xatArityCallOkP(sh, alWrap((xatListLen(sargs) + 1)), arities)) {
							return issues
						} else {
							return alCons(alCat(fn, ":arity:", sh), issues)
						}
					} else if alHas(builtins, sh) {
						return issues
					} else {
						return alCons(alCat(fn, ":unknown:", sh), issues)
					}
				}()
				return xatAuditThreadSteps(
					fn,
					alTail(steps),
					bound,
					arities,
					builtins,
					xatPushSameBound(sargs, bound, stk),
					iss1,
				)
			}
		} else {
			return xatAuditThreadSteps(
				fn,
				alTail(steps),
				bound,
				arities,
				builtins,
				stk,
				alCons(alCat(fn, ":bad_thread"), issues),
			)
		}
	}
}

// Walk a quasiquoted template and push only depth-0 `unquote`/`unquote-splicing` expressions for auditing.
func xatPushQqUnq(qstk any, bound any, out any) any {
	if (qstk == nil) {
		return out
	} else {
		it := alHead(qstk)
		rem := alTail(qstk)
		e := alHead(it)
		d := alTail(it)
		if (pairp(e) == nil) {
			return xatPushQqUnq(rem, bound, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) &&
				(alEqual(alStr(hd), "unquote") || alEqual(alStr(hd), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if (d == 0) {
					return xatPushQqUnq(rem, bound, alCons(alCons(alHead(tl), bound), out))
				} else {
					return xatPushQqUnq(alCons(alCons(alHead(tl), alWrap((d - 1))), rem), bound, out)
				}
			} else if (symbolp(hd) && alEqual(alStr(hd), "quasiquote") && pairp(tl) && (alTail(tl) == nil)) {
				return xatPushQqUnq(alCons(alCons(alHead(tl), alWrap((d + 1))), rem), bound, out)
			} else {
				return xatPushQqUnq(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), bound, out)
			}
		}
	}
}

// Explicit-stack static auditor checking unbound vars, unknown calls, arity mismatches, and form syntax.
func xatAuditWalk(fn any, stk any, arities any, builtins any, specials any, issues any) any {
	if (stk == nil) {
		return issues
	} else {
		job := alHead(stk)
		rem := alTail(stk)
		expr := alHead(job)
		bound := alTail(job)
		if ((expr == nil) || alEq(expr, true) || numberp(expr) || stringp(expr)) {
			return xatAuditWalk(fn, rem, arities, builtins, specials, issues)
		} else if symbolp(expr) {
			nm := alStr(expr)
			if (alHas(bound, nm) ||
				alHas(arities, nm) ||
				alHas(builtins, nm) ||
				alEqual(nm, "t") ||
				alEqual(nm, "nil")) {
				return xatAuditWalk(fn, rem, arities, builtins, specials, issues)
			} else {
				return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":unbound:", nm), issues))
			}
		} else if (pairp(expr) == nil) {
			return xatAuditWalk(fn, rem, arities, builtins, specials, issues)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":non_sym_head"), issues))
			} else {
				h := alStr(hd)
				if alEqual(h, "quote") {
					return xatAuditWalk(fn, rem, arities, builtins, specials, issues)
				} else if alEqual(h, "quasiquote") {
					s1 := func() any { if pairp(args) { return xatPushQqUnq([]any{alCons(alHead(args), 0)}, bound, rem) }; return rem }()
					return xatAuditWalk(fn, s1, arities, builtins, specials, issues)
				} else if (alEqual(h, "let") || alEqual(h, "par-let")) {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(!alTruthy(xatProperListP(alTail(args))))) {
						return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":bad_", h), issues))
					} else {
						nb, stk1, iss1 := xatAuditLetBinds(alHead(args), bound, bound, fn, rem, issues)
						return xatAuditWalk(fn, xatPushSameBound(alTail(args), nb, stk1), arities, builtins, specials, iss1)
					}
				} else if alEqual(h, "let*") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(!alTruthy(xatProperListP(alTail(args))))) {
						return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":bad_let*"), issues))
					} else {
						nb, stk1, iss1 := xatAuditLetstarBinds(alHead(args), bound, fn, rem, issues)
						return xatAuditWalk(fn, xatPushSameBound(alTail(args), nb, stk1), arities, builtins, specials, iss1)
					}
				} else if (alEqual(h, "mv-let") || alEqual(h, "bind")) {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(pairp(alTail(alTail(args))) == nil) ||
						(!alTruthy(xatProperListP(alTail(alTail(args)))))) {
						return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":bad_mv_let"), issues))
					} else {
						nb, iss1 := xatAuditMvVars(alHead(args), bound, map[any]any{}, fn, issues)
						return xatAuditWalk(
							fn,
							alCons(alCons(alHead(alTail(args)), bound), xatPushSameBound(alTail(alTail(args)), nb, rem)),
							arities,
							builtins,
							specials,
							iss1,
						)
					}
				} else if alEqual(h, "lambda") {
					if ((pairp(args) == nil) ||
						(pairp(alTail(args)) == nil) ||
						(!alTruthy(xatProperListP(alTail(args))))) {
						return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":bad_lambda"), issues))
					} else {
						nb, iss1 := xatAuditLamParams(alHead(args), bound, map[any]any{}, fn, issues)
						rest := alTail(args)
						hasArrow := (pairp(rest) &&
							symbolp(alHead(rest)) &&
							alEqual(alStr(alHead(rest)), "->") &&
							pairp(alTail(rest)))
						if (alTruthy(hasArrow) &&
							((pairp(alTail(alTail(rest))) == nil) || alTruthy(xatTypeIsUniqueP(alHead(alTail(rest)))))) {
							return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":bad_lambda"), iss1))
						} else {
							return xatAuditWalk(
								fn,
								xatPushSameBound(xatLambdaBody(rest), nb, rem),
								arities,
								builtins,
								specials,
								iss1,
							)
						}
					}
				} else if alEqual(h, "cond") {
					return xatAuditWalk(fn, xatAuditCondPush(args, bound, rem), arities, builtins, specials, issues)
				} else if alEqual(h, "case") {
					if (pairp(args) == nil) {
						return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":bad_case"), issues))
					} else {
						return xatAuditWalk(
							fn,
							alCons(alCons(alHead(args), bound), xatAuditCasePush(alTail(args), bound, rem)),
							arities,
							builtins,
							specials,
							issues,
						)
					}
				} else if alEqual(h, "->>") {
					if ((pairp(args) == nil) || (!alTruthy(xatProperListP(args)))) {
						return xatAuditWalk(fn, rem, arities, builtins, specials, alCons(alCat(fn, ":bad_thread"), issues))
					} else {
						stk1, iss1 := xatAuditThreadSteps(
	fn,
	alTail(args),
	bound,
	arities,
	builtins,
	alCons(alCons(alHead(args), bound), rem),
	issues,
)
						return xatAuditWalk(fn, stk1, arities, builtins, specials, iss1)
					}
				} else if alHas(specials, h) {
					return xatAuditWalk(fn, xatPushSameBound(args, bound, rem), arities, builtins, specials, issues)
				} else {
					arity := alGet(arities, h)
					iss1 := func() any {
						if alHas(bound, h) {
							return alCons(alCat(fn, ":call_local:", h), issues)
						} else if (!(arity == nil)) {
							if alTruthy(xatArityCallOkP(h, xatListLen(args), arities)) {
								return issues
							} else {
								return alCons(alCat(fn, ":arity:", h), issues)
							}
						} else if alHas(builtins, h) {
							return issues
						} else {
							return alCons(alCat(fn, ":unknown:", h), issues)
						}
					}()
					return xatAuditWalk(fn, xatPushSameBound(args, bound, rem), arities, builtins, specials, iss1)
				}
			}
		}
	}
}

// Run `xat-audit-walk` across every top-level function body in the assembled compiler source and validate `type` declarations.
func xatStaticAuditLoop(forms any, arities any, builtins any, specials any, issues any) any {
	if (forms == nil) {
		return reverse(issues)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			if alTruthy(xatIsDefunHead(alHead(f))) {
				hsym := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f))) && pairp(alTail(alTail(alTail(f))))) { return xatDefHdrSym(alHead(alTail(f))) }; return nil }()
				if (hsym == nil) {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, alCons("def:bad_hdr", issues))
				} else {
					fn := alStr(hsym)
					b0, iss0 := xatAuditParams(nth(2, f), map[any]any{}, fn, issues)
					body := xatDefunBody(f)
					iss0b := func() any { if alTruthy(xatProperListP(body)) { return iss0 }; return alCons(alCat(fn, ":bad_body"), iss0) }()
					stk := xatPushSameBound(body, b0, nil)
					iss1 := xatAuditWalk(fn, stk, arities, builtins, specials, iss0b)
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, iss1)
				}
			} else if alTruthy(xatIsTypeHead(alHead(f))) {
				if (pairp(alTail(f)) &&
					pairp(alTail(alTail(f))) &&
					(alTail(alTail(alTail(f))) == nil) &&
					(!(xatTypeHdrSym(alHead(alTail(f))) == nil))) {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, issues)
				} else {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, alCons("type:bad_decl", issues))
				}
			} else if alTruthy(xatIsStructHead(alHead(f))) {
				if (pairp(alTail(f)) && (!(xatTypeHdrSym(alHead(alTail(f))) == nil))) {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, issues)
				} else {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, alCons("struct:bad_hdr", issues))
				}
			} else if alEq(alHead(f), alSym("data")) {
				if (pairp(alTail(f)) && (!(xatTypeHdrSym(alHead(alTail(f))) == nil))) {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, issues)
				} else {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, alCons("data:bad_hdr", issues))
				}
			} else if alEq(alHead(f), alSym("trait")) {
				if (pairp(alTail(f)) &&
					pairp(alHead(alTail(f))) &&
					(!(xatTypeHdrSym(alHead(alTail(f))) == nil)) &&
					pairp(alTail(alTail(f))) &&
					alTruthy(xatTraitSigsOkP(alTail(alTail(f))))) {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, issues)
				} else {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, alCons("trait:bad_hdr", issues))
				}
			} else if alEq(alHead(f), alSym("impl")) {
				if (pairp(alTail(f)) &&
					pairp(alHead(alTail(f))) &&
					(xatListLen(alHead(alTail(f))) == 2) &&
					(!(alHead(alHead(alTail(f))) == nil)) &&
					symbolp(alHead(alHead(alTail(f)))) &&
					(!(alHead(alTail(alHead(alTail(f)))) == nil)) &&
					symbolp(alHead(alTail(alHead(alTail(f))))) &&
					pairp(alTail(alTail(f)))) {
					return xatStaticAuditLoop(
						alTail(forms),
						arities,
						builtins,
						specials,
						xatAuditImplClauses(alTail(alTail(f)), arities, builtins, specials, issues),
					)
				} else {
					return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, alCons("impl:bad_hdr", issues))
				}
			} else {
				return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, issues)
			}
		} else {
			return xatStaticAuditLoop(alTail(forms), arities, builtins, specials, issues)
		}
	}
}

// Audit the method clauses of a Wave-T9C impl declaration exactly like top-level defs: typed parameters bind the
// body scope, bodies must be proper lists, and every callee must be a known definition or builtin.
func xatAuditImplClauses(cls any, arities any, builtins any, specials any, issues any) any {
	if (pairp(cls) == nil) {
		return issues
	} else {
		f := alHead(cls)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alTruthy(xatIsDefunHead(alHead(f))) &&
			pairp(alTail(f)) &&
			pairp(alTail(alTail(f))) &&
			pairp(alTail(alTail(alTail(f)))) &&
			(!(xatDefHdrSym(alHead(alTail(f))) == nil))) {
			fn := alStr(xatDefHdrSym(alHead(alTail(f))))
			b0, iss0 := xatAuditParams(nth(2, f), map[any]any{}, fn, issues)
			body := xatDefunBody(f)
			iss0b := func() any { if alTruthy(xatProperListP(body)) { return iss0 }; return alCons(alCat(fn, ":bad_body"), iss0) }()
			stk := xatPushSameBound(body, b0, nil)
			return xatAuditImplClauses(
				alTail(cls),
				arities,
				builtins,
				specials,
				xatAuditWalk(fn, stk, arities, builtins, specials, iss0b),
			)
		} else {
			return xatAuditImplClauses(alTail(cls), arities, builtins, specials, alCons("impl:bad_method", issues))
		}
	}
}

// Validate the `(m ((x a) ...) -> T [!eff])` shape of every trait method signature.
func xatTraitSigsOkP(sigs any) any {
	if (sigs == nil) {
		return true
	} else if (!pairp(sigs)) {
		return nil
	} else {
		sg := alHead(sigs)
		return alAnd(
			pairp(sg),
			func() any {
				return alAnd(
					xatProperListP(sg),
					func() any {
						return alAnd(
							(!(alHead(sg) == nil)),
							func() any {
								return alAnd(
									symbolp(alHead(sg)),
									func() any {
										return alAnd(
											pairp(alTail(sg)),
											func() any {
												return alAnd(
													xatProperListP(alHead(alTail(sg))),
													func() any {
														return alAnd(
															pairp(alHead(alTail(sg))),
															func() any {
																return alAnd((xatListLen(sg) >= 4), func() any { return xatTraitSigsOkP(alTail(sigs)) })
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
}

// Entry point for the Phase 0 static-analysis audit over all parsed compiler forms.
func xatStaticAudit(forms any, arities any) any {
	return xatStaticAuditLoop(forms, arities, xatStage0BuiltinsMap(), xatSpecialsMap(), nil)
}

// Push only compound expressions: the tail auditor cannot find a direct call in an atom.
func xatTrPushAll(xs any, flag any, stk any) any {
	if (pairp(xs) == nil) {
		return stk
	} else {
		expr := alHead(xs)
		return xatTrPushAll(
			alTail(xs),
			flag,
			func() any { if pairp(expr) { return alCons(alCons(expr, flag), stk) }; return stk }(),
		)
	}
}

// Push a sequential body onto the tail-recursion stack with only the final form inheriting tail position.
func xatTrPushSeq(xs any, tailFlag any, stk any) any {
	if (pairp(xs) == nil) {
		return stk
	} else if (pairp(alTail(xs)) == nil) {
		return alCons(alCons(alHead(xs), tailFlag), stk)
	} else {
		return xatTrPushSeq(alTail(xs), tailFlag, alCons(alCons(alHead(xs), nil), stk))
	}
}

// Push `let`/`let*` binding RHSs onto the tail-recursion stack marked non-tail.
func xatTrPushLetRhss(bnds any, stk any) any {
	if (pairp(bnds) == nil) {
		return stk
	} else {
		b := alHead(bnds)
		return xatTrPushLetRhss(
			alTail(bnds),
			func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(alHead(alTail(b)), nil), stk) }; return stk }(),
		)
	}
}

// Push `cond` tests (non-tail) and clause bodies (inheriting tail status) onto the tail-recursion stack.
func xatTrPushCond(cls any, tailFlag any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xatTrPushCond(alTail(cls), tailFlag, stk)
		} else {
			__th_1 := stk
			__th_2 := alCons(alCons(alHead(cl), nil), __th_1)
			__th_3 := xatTrPushSeq(alTail(cl), tailFlag, __th_2)
			return xatTrPushCond(alTail(cls), tailFlag, __th_3)
		}
	}
}

// Push `case` clause bodies onto the tail-recursion stack preserving tail status.
func xatTrPushCase(cls any, tailFlag any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xatTrPushCase(alTail(cls), tailFlag, stk)
		} else {
			return xatTrPushCase(alTail(cls), tailFlag, xatTrPushSeq(alTail(cl), tailFlag, stk))
		}
	}
}

// Push `->>` steps onto the tail-recursion stack with only the final step inheriting tail position.
func xatTrPushThreadSteps(steps any, tailFlag any, stk any) any {
	if (pairp(steps) == nil) {
		return stk
	} else {
		st := alHead(steps)
		form := func() any { if symbolp(st) { return []any{st} }; return st }()
		tf := func() any { if (pairp(alTail(steps)) == nil) { return tailFlag }; return nil }()
		return xatTrPushThreadSteps(alTail(steps), tailFlag, alCons(alCons(form, tf), stk))
	}
}

// Push the initial expression and steps of a `->>` pipeline onto the tail-recursion audit stack.
func xatTrPushThread(args any, tailFlag any, stk any) any {
	if (pairp(args) == nil) {
		return stk
	} else if (pairp(alTail(args)) == nil) {
		return alCons(alCons(alHead(args), tailFlag), stk)
	} else {
		return xatTrPushThreadSteps(alTail(args), tailFlag, alCons(alCons(alHead(args), nil), stk))
	}
}

// Explicit-stack check returning true if a function contains any direct self-call outside tail position.
func xatTrWalk(fn any, stk any) any {
	if (stk == nil) {
		return nil
	} else {
		job := alHead(stk)
		rem := alTail(stk)
		expr := alHead(job)
		inTail := alTail(job)
		if (pairp(expr) == nil) {
			return xatTrWalk(fn, rem)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xatTrWalk(fn, xatTrPushAll(expr, nil, rem))
			} else {
				h := alStr(hd)
				if alEqual(h, "quote") {
					return xatTrWalk(fn, rem)
				} else if alEqual(h, "quasiquote") {
					s1 := func() any { if pairp(args) { return xatPushQqUnq([]any{alCons(alHead(args), 0)}, nil, rem) }; return rem }()
					return xatTrWalk(fn, s1)
				} else if alEqual(h, "if") {
					s1 := alCons(alCons(alHead(args), nil), rem)
					s2 := func() any { if pairp(alTail(args)) { return alCons(alCons(alHead(alTail(args)), inTail), s1) }; return s1 }()
					s3 := func() any { if pairp(alTail(alTail(args))) { return alCons(alCons(nth(2, args), inTail), s2) }; return s2 }()
					return xatTrWalk(fn, s3)
				} else if (alEqual(h, "let") || alEqual(h, "let*") || alEqual(h, "par-let")) {
					__th_1 := rem
					__th_2 := xatTrPushLetRhss(alHead(args), __th_1)
					__th_3 := xatTrPushSeq(alTail(args), inTail, __th_2)
					return xatTrWalk(fn, __th_3)
				} else if (alEqual(h, "mv-let") || alEqual(h, "bind")) {
					s1 := func() any { if pairp(alTail(args)) { return alCons(alCons(alHead(alTail(args)), nil), rem) }; return rem }()
					s2 := func() any { if pairp(alTail(args)) { return xatTrPushSeq(alTail(alTail(args)), inTail, s1) }; return s1 }()
					return xatTrWalk(fn, s2)
				} else if (alEqual(h, "progn") || alEqual(h, "and") || alEqual(h, "or")) {
					return xatTrWalk(fn, xatTrPushSeq(args, inTail, rem))
				} else if alEqual(h, "cond") {
					return xatTrWalk(fn, xatTrPushCond(args, inTail, rem))
				} else if alEqual(h, "case") {
					s1 := func() any { if pairp(args) { return alCons(alCons(alHead(args), nil), rem) }; return rem }()
					s2 := func() any { if pairp(args) { return xatTrPushCase(alTail(args), inTail, s1) }; return s1 }()
					return xatTrWalk(fn, s2)
				} else if alEqual(h, "lambda") {
					return xatTrWalk(fn, xatTrPushAll(xatLambdaBody(alTail(args)), nil, rem))
				} else if alEqual(h, "->>") {
					return xatTrWalk(fn, xatTrPushThread(args, inTail, rem))
				} else if (alEqual(h, fn) && (inTail == nil)) {
					return true
				} else {
					return xatTrWalk(fn, xatTrPushAll(args, nil, rem))
				}
			}
		}
	}
}

// Collect all compiler functions that violate the 100% self-tail-recursion Stage-0 invariant.
// Audit the method clauses of an impl declaration for direct non-tail self-recursion, like any top-level def.
func xatTrImplClauses(cls any, bad any) any {
	if (pairp(cls) == nil) {
		return bad
	} else {
		f := alHead(cls)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alTruthy(xatIsDefunHead(alHead(f))) &&
			pairp(alTail(f)) &&
			(!(xatDefHdrSym(alHead(alTail(f))) == nil))) {
			fn := alStr(xatDefHdrSym(alHead(alTail(f))))
			body := xatDefunBody(f)
			return xatTrImplClauses(
				alTail(cls),
				func() any { if alTruthy(xatTrWalk(fn, xatTrPushSeq(body, true, nil))) { return alCons(fn, bad) }; return bad }(),
			)
		} else {
			return xatTrImplClauses(alTail(cls), bad)
		}
	}
}

// Collect all compiler functions that violate the 100% self-tail-recursion Stage-0 invariant, impl methods included.
func xatAuditTailRecLoop(forms any, bad any) any {
	if (forms == nil) {
		return reverse(bad)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEq(alHead(f), alSym("impl")) &&
			pairp(alTail(f)) &&
			pairp(alTail(alTail(f)))) {
			return xatAuditTailRecLoop(alTail(forms), xatTrImplClauses(alTail(alTail(f)), bad))
		} else if (pairp(f) && symbolp(alHead(f)) && alTruthy(xatIsDefunHead(alHead(f))) && pairp(alTail(f))) {
			hsym := xatDefHdrSym(alHead(alTail(f)))
			if (hsym == nil) {
				return xatAuditTailRecLoop(alTail(forms), bad)
			} else {
				fn := alStr(hsym)
				body := xatDefunBody(f)
				stk := xatTrPushSeq(body, true, nil)
				if alTruthy(xatTrWalk(fn, stk)) {
					return xatAuditTailRecLoop(alTail(forms), alCons(fn, bad))
				} else {
					return xatAuditTailRecLoop(alTail(forms), bad)
				}
			}
		} else {
			return xatAuditTailRecLoop(alTail(forms), bad)
		}
	}
}

// Entry point verifying zero non-tail direct self-recursion across the compiler source.
func xatAuditTailRec(forms any) any {
	return xatAuditTailRecLoop(forms, nil)
}

// Collect any compiler definition violating the strict `xa-` / `make-xa-` namespace prefix invariant.
func xatCheckNsLoop(names any, bad any) any {
	if (pairp(names) == nil) {
		return reverse(bad)
	} else {
		d := alHead(names)
		if (alTruthy(xatStartswith(d, "xa-")) || alTruthy(xatStartswith(d, "make-xa-"))) {
			return xatCheckNsLoop(alTail(names), bad)
		} else {
			return xatCheckNsLoop(alTail(names), alCons(d, bad))
		}
	}
}

// Collect any `type`/`struct` declaration name violating the strict `xa-` namespace prefix (disallowing `make-xa-`).
func xatCheckTypeNsLoop(tnames any, bad any) any {
	if (pairp(tnames) == nil) {
		return reverse(bad)
	} else {
		d := alHead(tnames)
		if alTruthy(xatStartswith(d, "xa-")) {
			return xatCheckTypeNsLoop(alTail(tnames), bad)
		} else {
			return xatCheckTypeNsLoop(alTail(tnames), alCons(d, bad))
		}
	}
}

// Advance past ASCII spaces and tabs when scanning sibling tool files for top-level definitions.
func xatSkipSp(s any, idx any, n any) any {
	if (idx >= n) {
		return idx
	} else {
		cc := alAt(s, idx)
		if ((cc == 32) || (cc == 9)) {
			return xatSkipSp(s, alWrap((idx + 1)), n)
		} else {
			return idx
		}
	}
}

// Scan to the end of a symbol token in raw source text for fast tool-defun harvesting.
func xatScanSymEnd(s any, idx any, n any) any {
	if (idx >= n) {
		return idx
	} else {
		cc := alAt(s, idx)
		if ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13) || (cc == 40) || (cc == 41)) {
			return idx
		} else {
			return xatScanSymEnd(s, alWrap((idx + 1)), n)
		}
	}
}

// Advance past whitespace and an optional `(` so generic `(def (name a) ...)` tool headers scan `name`.
func xatScanDefNameStart(s any, idx any, n any) any {
	i0 := xatSkipSp(s, idx, n)
	if ((i0 < n) && (alAt(s, i0) == 40)) {
		return xatSkipSp(s, alWrap((i0 + 1)), n)
	} else {
		return i0
	}
}

// Record a definition at `(`, recognizing the same four literal heads in one scan.
func xatScanDefAt(txt any, pos any, n any, fname any, sibMap any) any {
	kwLen := func() any {
		if alTruthy(stringEqAt(txt, pos, "(def ")) {
			return 5
		} else if alTruthy(stringEqAt(txt, pos, "(defun ")) {
			return 7
		} else if alTruthy(stringEqAt(txt, pos, "(defun-local ")) {
			return 13
		} else if alTruthy(stringEqAt(txt, pos, "(def- ")) {
			return 6
		} else {
			return 0
		}
	}()
	if (kwLen == 0) {
		return sibMap
	} else {
		st := xatScanDefNameStart(txt, alWrap((pos + kwLen)), n)
		en := xatScanSymEnd(txt, st, n)
		if (en > st) {
			nm := stringDowncase(alSub(txt, st, en))
			if alHas(sibMap, nm) {
				return sibMap
			} else {
				return alPut(sibMap, nm, fname)
			}
		} else {
			return sibMap
		}
	}
}

// Walk all newline-anchored definition candidates, preserving the first file for each name.
func xatScanDefLines(txt any, pos any, n any, fname any, sibMap any) any {
	hit := stringFind(txt, "\n(def", pos)
	if (hit < 0) {
		return sibMap
	} else {
		start := alWrap((hit + 1))
		return xatScanDefLines(txt, start, n, fname, xatScanDefAt(txt, start, n, fname, sibMap))
	}
}

// Harvest definition names at byte zero and after newlines without rescanning for each head.
func xatScanFileDefuns(txt any, fname any, sibMap any) any {
	n := alLen(txt)
	return xatScanDefLines(txt, 0, n, fname, xatScanDefAt(txt, 0, n, fname, sibMap))
}

// Scan every `tools/*.aln` and `tools/render/*.aln` file into a map of tool defun names to detect collisions with `src/`.
// !caps: !fs-ro
func xatScanSiblingsLoop(parentDir any, files any, sibMap any, fcnt any) (any, any) {
	if (files == nil) {
		return sibMap, fcnt
	} else {
		fn := alHead(files)
		if alTruthy(xatEndswith(fn, ".aln")) {
			p := xatPathJoin(parentDir, fn)
			st := sysStat(p)
			if ((!(st == nil)) && (nth(3, st) == nil)) {
				m2 := xatScanFileDefuns(readFile(p), fn, sibMap)
				return xatScanSiblingsLoop(parentDir, alTail(files), m2, alWrap((fcnt + 1)))
			} else {
				return xatScanSiblingsLoop(parentDir, alTail(files), sibMap, fcnt)
			}
		} else {
			return xatScanSiblingsLoop(parentDir, alTail(files), sibMap, fcnt)
		}
	}
}

// Report any compiler `src/` definition name that collides with a `tools/*.aln` definition.
func xatFindCollisionsLoop(names any, sibMap any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		d := alHead(names)
		if alHas(sibMap, d) {
			return xatFindCollisionsLoop(alTail(names), sibMap, alCons(alCat(d, "@", alGet(sibMap, d)), acc))
		} else {
			return xatFindCollisionsLoop(alTail(names), sibMap, acc)
		}
	}
}

// Embedded-stdlib parity: the xa-std-* names defined by src/xa_stdlib.aln must equal
// those of the backtick-encoded chunks in src/xa_stdlib_embed.aln (xa-prep-embed-std
// rejects the compiler's own source otherwise).
// Recursively collect all string literals inside a parsed `xa-std-*-chunks` definition form.
func xatCollectStrs(f any, acc any) any {
	if stringp(f) {
		return alCons(f, acc)
	} else if pairp(f) {
		return xatCollectStrs(alTail(f), xatCollectStrs(alHead(f), acc))
	} else {
		return acc
	}
}

// Find the top-level function definition form matching a given symbol name in a parsed form list.
func xatFindDefForm(forms any, name any) any {
	if (pairp(forms) == nil) {
		return nil
	} else {
		f := alHead(forms)
		hsym := func() any { if (pairp(f) && pairp(alTail(f)) && symbolp(alHead(f)) && alTruthy(xatIsDefunHead(alHead(f)))) { return xatDefHdrSym(nth(1, f)) }; return nil }()
		if ((!(hsym == nil)) && alEqual(alStr(hsym), name)) {
			return f
		} else {
			return xatFindDefForm(alTail(forms), name)
		}
	}
}

// Decode escaped parens in runs, allocating one substring per run rather than one per byte.
func xatDecodeEmb(s any, i any, n any, tick any, dollar any, acc any) any {
	hit := func() any {
		if (tick < 0) {
			return dollar
		} else if ((dollar < 0) || (tick < dollar)) {
			return tick
		} else {
			return dollar
		}
	}()
	if (hit < 0) {
		return bytesConcat(reverse(alCons(alSub(s, i, n), acc)))
	} else {
		next := alWrap((hit + 1))
		tickP := (hit == tick)
		acc2 := alCons(func() any { if alTruthy(tickP) { return "(" }; return ")" }(), alCons(alSub(s, i, hit), acc))
		return xatDecodeEmb(
			s,
			next,
			n,
			func() any { if alTruthy(tickP) { return bytesFindByte(s, next, 96) }; return tick }(),
			func() any { if alTruthy(tickP) { return dollar }; return bytesFindByte(s, next, 36) }(),
			acc2,
		)
	}
}

// Extract all `xa-std-*` definition names from parsed stdlib forms.
func xatStdDefNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && pairp(alTail(f)) && symbolp(alHead(f)) && alTruthy(xatIsDefunHead(alHead(f)))) {
			hsym := xatDefHdrSym(nth(1, f))
			if ((!(hsym == nil)) && alTruthy(xatStartswith(alStr(hsym), "xa-std-"))) {
				return xatStdDefNames(alTail(forms), alCons(alStr(hsym), acc))
			} else {
				return xatStdDefNames(alTail(forms), acc)
			}
		} else {
			return xatStdDefNames(alTail(forms), acc)
		}
	}
}

// Find the first name absent from the indexed side of the embedded-stdlib parity check.
// local
func xatFirstMissing(xs []string, ys map[string]bool) *string {
	if (xs == nil) {
		return nil
	} else if (!(alHas(ys, alHead(xs)))) {
		return alHead(xs)
	} else {
		return xatFirstMissing(alTail(xs), ys)
	}
}

// Verify `src/xa_stdlib.aln` and the decoded chunks in `src/xa_stdlib_embed.aln` define the exact same `xa-std-*` set.
// !caps: !fs-ro
func xatCheckStdEmbedParity(dir any) any {
	srcForms := xaStdParseLisp(readFile(xatPathJoin(dir, "xa_stdlib.aln")))
	embForms := xaStdParseLisp(readFile(xatPathJoin(dir, "xa_stdlib_embed.aln")))
	c1 := xatFindDefForm(embForms, "xa-std-embedded-chunks")
	c2 := xatFindDefForm(embForms, "xa-std-pvec-chunks")
	if ((c1 == nil) || (c2 == nil)) {
		return "Phase 0 embedded-stdlib parity: chunk defs not found"
	} else {
		raw := stringJoin(reverse(xatCollectStrs(c2, xatCollectStrs(c1, nil))), "")
		dec := xatDecodeEmb(raw, 0, alLen(raw), bytesFindByte(raw, 0, 96), bytesFindByte(raw, 0, 36), nil)
		en := xatStdDefNames(xaStdParseLisp(dec), nil)
		sn := xatStdDefNames(srcForms, nil)
		m1 := xatFirstMissing(en, xatMapPutList(map[any]any{}, sn))
		m2 := func() any { if (m1 == nil) { return xatFirstMissing(sn, xatMapPutList(map[any]any{}, en)) }; return nil }()
		if alTruthy(m1) {
			return alCat("Phase 0 embedded-stdlib parity: ", m1, " is in xa_stdlib_embed.aln but missing from xa_stdlib.aln")
		} else if alTruthy(m2) {
			return alCat("Phase 0 embedded-stdlib parity: ", m2, " is in xa_stdlib.aln but missing from xa_stdlib_embed.aln")
		} else {
			return nil
		}
	}
}

// Check whether assembled compiler forms contain any `defmacro` requiring pre-expansion before auditing.
func xatFormsHasDefmacro(forms any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(forms)))), "defmacro")) {
		return true
	} else {
		return xatFormsHasDefmacro(alTail(forms))
	}
}

// Verify every `defmacro` in the compiler source obeys the `xa-` namespace prefix.
func xatCheckDefmacroNs(forms any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(forms)))), "defmacro") &&
		pairp(alTail(alHead(forms))) &&
		symbolp(alHead(alTail(alHead(forms))))) {
		nm := stringDowncase(alStr(alHead(alTail(alHead(forms)))))
		if alTruthy(xatStartswith(nm, "xa-")) {
			return xatCheckDefmacroNs(alTail(forms))
		} else {
			return nm
		}
	} else {
		return xatCheckDefmacroNs(alTail(forms))
	}
}

// Verify Phase 0 auditor handles Wave 1+2 syntax (generic defs, type aliases, generic structs, typed let/let*/lambda) while still catching real bugs.
func xatPhase0Wave12Selfcheck() any {
	okSrc := alCat("(type xa-Score i64)\n", "(type (xa-Tbl v) (map str v))\n", "(struct (xa-box a) (val a))\n", "(struct xa-sbox (val xa-Score))\n", "(struct xa-ubox (v !vec))\n", "(def (xa-w2-id a) ((x a)) -> a x)\n", "(def- (xa-w2-swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n", "(def (xa-w2-mk a) ((x a)) -> (xa-box a) (make-xa-box x))\n", "(def xa-w2-use ((xs (vec i64)) (u !vec)) -> i64\n", "  (let (((v (!vec i64)) xs)\n", "        ((sb xa-sbox) (make-xa-sbox 1))\n", "        ((ub xa-ubox) (make-xa-ubox u))\n", "        ((f (fn (i64) i64)) (lambda ((k i64)) -> i64 (+ k 1))))\n", "    (let* (((n i64) (vec-len v))\n", "           ((m (!map str i64)) (put (map) \"n\" (funcall f n))))\n", "      (xa-w2-id (+ (xa-sbox-val sb) (+ (vec-len (xa-ubox-v ub)) (get m \"n\")))))))\n")
	okForms := xaStdParseLisp(okSrc)
	okTnames := xatCollectTypeNamesLoop(okForms, nil)
	okTdecls := xatMapPutList(map[any]any{}, okTnames)
	badTrForms := xaStdParseLisp("(def (xa-bad-rec a) ((x a)) -> a (+ 1 (xa-bad-rec x)))\n")
	badNsForms := xaStdParseLisp("(type BadAlias i64)\n(type (BadGen v) (map str v))\n(type make-xa-bad i64)\n(def (bad-fn a) ((x a)) -> a x)\n")
	badVarForms := xaStdParseLisp("(type xa-Env (map str i64))\n(def (xa-bad-var a) ((x a)) -> a (xa-Env y))\n")
	badLetForms := xaStdParseLisp("(def xa-bad-let () (let (((123 i64) 1)) 1))\n(def xa-empty-let () (let))\n(def xa-nob-let () (let ((a 1))))\n")
	badTpForms := xaStdParseLisp("(type (xa-dup-tp a a) (pair a a))\n(def (xa-bad-tp t) ((x i64)) x)\n")
	badImpForms := xaStdParseLisp("(def xa-imp-p (x . y) x)\n(def xa-imp-l (x) (let ((a 1) . b) a))\n(def xa-imp-b (x) 1 . 2)\n")
	dupForms := xaStdParseLisp("(def (xa-dup a) ((x a)) -> a x)\n(def xa-dup (x) x)\n")
	dupTsForms := xaStdParseLisp("(type xa-ts i64)\n(struct xa-ts (a i64))\n")
	toolScan := xatScanFileDefuns("(def (xa-coll a) ((x a)) -> a x)\n", "t.aln", map[any]any{})
	okAr, okNames := xatCollectAritiesLoop(okForms, map[any]any{}, nil, okTdecls)
	bvAr, bvNames := xatCollectAritiesLoop(badVarForms, map[any]any{}, nil, map[any]any{})
	blAr, blNames := xatCollectAritiesLoop(badLetForms, map[any]any{}, nil, map[any]any{})
	bnAr, bnNames := xatCollectAritiesLoop(badNsForms, map[any]any{}, nil, map[any]any{})
	biAr, biNames := xatCollectAritiesLoop(badImpForms, map[any]any{}, nil, map[any]any{})
	dpAr, dpNames := xatCollectAritiesLoop(dupForms, map[any]any{}, nil, map[any]any{})
	okIss := xatStaticAudit(okForms, okAr)
	okTr := xatAuditTailRec(okForms)
	okNs := xatAppendList(xatCheckNsLoop(okNames, nil), xatCheckTypeNsLoop(okTnames, nil))
	okDup := xatFindDupNamesLoop(okNames, map[any]any{}, nil)
	okTdup := xatFindDupNamesLoop(okTnames, map[any]any{}, nil)
	btr := xatAuditTailRec(badTrForms)
	bns := xatAppendList(
		xatCheckNsLoop(bnNames, nil),
		xatCheckTypeNsLoop(xatCollectTypeNamesLoop(badNsForms, nil), nil),
	)
	bvar := xatStaticAudit(badVarForms, bvAr)
	blet := xatStaticAudit(badLetForms, blAr)
	btp := xatStaticAudit(badTpForms, map[any]any{})
	bimp := xatStaticAudit(badImpForms, biAr)
	bimpTr := xatAuditTailRec(badImpForms)
	bdup := xatFindDupNamesLoop(dpNames, map[any]any{}, nil)
	bdupts := xatFindDupNamesLoop(xatCollectTypeNamesLoop(dupTsForms, nil), map[any]any{}, nil)
	if (!(okIss == nil)) {
		return alCat("positive static issues: ", stringJoin(okIss, ", "))
	} else if (!(okTr == nil)) {
		return alCat("positive false non-tail: ", alHead(okTr))
	} else if (!(okNs == nil)) {
		return alCat("positive false ns: ", alHead(okNs))
	} else if (!(okDup == nil)) {
		return alCat("positive false dup: ", alHead(okDup))
	} else if (!(okTdup == nil)) {
		return alCat("positive false type dup: ", alHead(okTdup))
	} else if (member("xa-bad-rec", btr) == nil) {
		return "missed non-tail self-rec in generic def"
	} else if ((member("bad-fn", bns) == nil) ||
		(member("badalias", bns) == nil) ||
		(member("badgen", bns) == nil) ||
		(member("make-xa-bad", bns) == nil)) {
		return "missed namespace violation on generic def or type alias"
	} else if ((member("xa-bad-var:unknown:xa-env", bvar) == nil) ||
		(member("xa-bad-var:unbound:y", bvar) == nil)) {
		return "missed unknown type-alias call or unbound runtime var"
	} else if ((member("xa-bad-let:bad_let", blet) == nil) ||
		(member("xa-empty-let:bad_let", blet) == nil) ||
		(member("xa-nob-let:bad_let", blet) == nil)) {
		return "missed malformed/empty let binding"
	} else if ((member("type:bad_decl", btp) == nil) || (member("def:bad_hdr", btp) == nil)) {
		return "missed duplicate/reserved type parameter"
	} else if ((member("xa-imp-p:bad_params", bimp) == nil) ||
		(member("xa-imp-l:bad_let", bimp) == nil) ||
		(member("xa-imp-b:bad_body", bimp) == nil) ||
		(!(bimpTr == nil))) {
		return "improper list audit mismatch"
	} else if (member("xa-dup", bdup) == nil) {
		return "missed duplicate def across generic/plain headers"
	} else if (member("xa-ts", bdupts) == nil) {
		return "missed type vs struct name collision"
	} else if (alHas(toolScan, "xa-coll") == nil) {
		return "missed generic def in tools collision scanner"
	} else {
		return nil
	}
}

// Verify Phase 0 auditor handles Wave T7 forms (typed lambda/bind, effect-poly def, ?/tuple/future/values) while catching bugs and non-tail recursion.
func xatPhase0T7Selfcheck() any {
	okSrc := alCat("(type xa-OptInt (? i64))\n", "(type xa-PairIS (tuple i64 str))\n", "(type xa-FutInt (future i64))\n", "(type xa-MvIS (values i64 str))\n", "(struct xa-s-opt (v ?))\n", "(struct xa-s-tup (v tuple))\n", "(struct xa-s-fut (v future))\n", "(struct xa-s-val (v values))\n", "(def (xa-t7-poly a !e) ((x a) (f (fn (a) a !e))) -> a !e (funcall f x))\n", "(def (xa-t7-poly2 a !e) ((x a) (f (fn (a) a !e))) -> a (!io !e) (funcall f x))\n", "(def xa-t7-tail-bind ((x i64)) -> i64\n", "  (if (fx<= x 0) 0 (bind ((a i64)) (values (fx- x 1)) (xa-t7-tail-bind a))))\n", "(def xa-t7-use ((o (? i64)) (p (tuple i64 str)) (fut (future i64))) -> (values i64 str)\n", "  (let ((inc (lambda ((n i64) d) -> i64 (+ n d)))\n", "        (so (make-xa-s-opt o))\n", "        (st (make-xa-s-tup p))\n", "        (sf (make-xa-s-fut fut))\n", "        (sv (make-xa-s-val (values 1 2))))\n", "    (bind ((a i64) (b str)) (values (funcall inc (if (null o) 0 o) (at p 0)) (at p 1))\n", "      (mv-let ((k i64) s) (values (+ a (force fut)) b)\n", "        (let ((_keep (list so st sf sv)))\n", "          (values (xa-t7-poly k inc) s))))))\n")
	okForms := xaStdParseLisp(okSrc)
	okTnames := xatCollectTypeNamesLoop(okForms, nil)
	okTdecls := xatMapPutList(map[any]any{}, okTnames)
	badTrForms := xaStdParseLisp(alCat("(def xa-t7-nt-lam ((x i64)) -> i64 (let ((f (lambda ((y i64)) -> i64 (xa-t7-nt-lam y)))) (funcall f x)))\n", "(def xa-t7-nt-bind1 ((x i64)) -> i64 (bind ((a i64)) (values (xa-t7-nt-bind1 x)) a))\n", "(def xa-t7-nt-bind2 ((x i64)) -> i64 (bind ((a i64)) (values x) (+ 1 (xa-t7-nt-bind2 a))))\n"))
	badStForms := xaStdParseLisp(alCat("(def xa-t7-ub-lam ((x i64)) -> i64 (funcall (lambda ((y i64)) -> i64 (+ y z)) x))\n", "(def xa-t7-ub-bind ((x i64)) -> i64 (bind ((a i64)) (values x) (+ a w)))\n", "(def xa-t7-bad-lu () (lambda ((v !vec)) (at v 0)))\n", "(def xa-t7-bad-lup () (lambda ((v (!vec i64))) (at v 0)))\n", "(def xa-t7-bad-lus () (lambda ((v \"!vec\")) (at v 0)))\n", "(def xa-t7-bad-lret () (lambda ((x i64)) -> !vec x))\n", "(def xa-t7-bad-ldup () (lambda ((x i64) x) x))\n", "(def xa-t7-bad-lnb () (lambda ((x i64)) -> i64))\n", "(def xa-t7-bad-bu () (bind ((v !vec)) (values (vec 1)) v))\n", "(def xa-t7-bad-bus () (bind ((v \"!vec\")) (values (vec 1)) v))\n", "(def xa-t7-bad-bd () (bind ((a i64) (a str)) (values 1 \"x\") a))\n", "(def (xa-t7-bad-cl a !e) ((x a)) -> a (!io missing-v) x)\n", "(type (xa-t7-bad-te !io) i64)\n", "(struct (xa-t7-bad-se !vec) (x i64))\n", "(data (xa-t7-bad-de !dyn) (xa-c i64))\n"))
	badCapForms := xaStdParseLisp("(def (xa-t7-bad-cap !io) ((x i64)) x)\n")
	badUniqForms := xaStdParseLisp("(def (xa-t7-bad-uniq !vec) ((x i64)) x)\n")
	badEmptyForms := xaStdParseLisp("(def (xa-t7-bad-empty !) ((x i64)) x)\n")
	okAr, okNames := xatCollectAritiesLoop(okForms, map[any]any{}, nil, okTdecls)
	bsAr, _bsNames := xatCollectAritiesLoop(badStForms, map[any]any{}, nil, map[any]any{})
	okIss := xatStaticAudit(okForms, okAr)
	okTr := xatAuditTailRec(okForms)
	okNs := xatAppendList(xatCheckNsLoop(okNames, nil), xatCheckTypeNsLoop(okTnames, nil))
	btr := xatAuditTailRec(badTrForms)
	bst := xatStaticAudit(badStForms, bsAr)
	bcap := xatStaticAudit(badCapForms, map[any]any{})
	buniq := xatStaticAudit(badUniqForms, map[any]any{})
	bemp := xatStaticAudit(badEmptyForms, map[any]any{})
	if (!(okIss == nil)) {
		return alCat("t7 positive static issues: ", stringJoin(okIss, ", "))
	} else if (!(okTr == nil)) {
		return alCat("t7 positive false non-tail: ", alHead(okTr))
	} else if (!(okNs == nil)) {
		return alCat("t7 positive false ns: ", alHead(okNs))
	} else if ((member("xa-t7-nt-lam", btr) == nil) ||
		(member("xa-t7-nt-bind1", btr) == nil) ||
		(member("xa-t7-nt-bind2", btr) == nil)) {
		return "t7 missed non-tail self-rec in typed lambda or bind"
	} else if ((member("xa-t7-ub-lam:unbound:z", bst) == nil) ||
		(member("xa-t7-ub-bind:unbound:w", bst) == nil) ||
		(member("xa-t7-bad-cl:unbound:missing-v", bst) == nil)) {
		return "t7 missed unbound var in typed lambda, bind, or malformed cap list"
	} else if ((member("xa-t7-bad-lu:bad_lambda", bst) == nil) ||
		(member("xa-t7-bad-lup:bad_lambda", bst) == nil) ||
		(member("xa-t7-bad-lus:bad_lambda", bst) == nil) ||
		(member("xa-t7-bad-lret:bad_lambda", bst) == nil) ||
		(member("xa-t7-bad-ldup:bad_lambda", bst) == nil) ||
		(member("xa-t7-bad-lnb:bad_lambda", bst) == nil) ||
		(member("xa-t7-bad-bu:bad_mv_let", bst) == nil) ||
		(member("xa-t7-bad-bus:bad_mv_let", bst) == nil) ||
		(member("xa-t7-bad-bd:bad_mv_let", bst) == nil)) {
		return "t7 missed invalid typed lambda or bind form"
	} else if ((member("def:bad_hdr", bcap) == nil) ||
		(member("def:bad_hdr", buniq) == nil) ||
		(member("def:bad_hdr", bemp) == nil) ||
		(member("type:bad_decl", bst) == nil) ||
		(member("struct:bad_hdr", bst) == nil) ||
		(member("data:bad_hdr", bst) == nil)) {
		return "t7 missed invalid effect/type parameter header"
	} else {
		return nil
	}
}

// Verify the Phase 0 auditor reads Wave-T9A forms (typed &rest binders, typed actors (pid M), closed unions)
// cleanly: no false static issues, arity counts only the fixed leading parameters, a variadic call with
// any number of rest arguments passes, and under-application plus bad rest/lambda shapes are still caught.
func xatPhase0T9aSelfcheck() any {
	okSrc := alCat("(type xa-t9a-u (or i64 str))\n", "(type xa-t9a-ou (? (or i64 str)))\n", "(struct xa-s-t9a (v (or i64 str)) (p (pid i64)))\n", "(def xa-t9a-pick ((x (or i64 str))) -> (or i64 str) x)\n", "(def xa-t9a-pid ((p (pid i64))) -> (pid i64) p)\n", "(def xa-t9a-rest ((a i64) &rest (xs (list i64))) -> i64 (fx+ a (len xs)))\n", "(def xa-t9a-rest-bare ((a i64) &rest xs) -> i64 (fx+ a (len xs)))\n", "(def xa-t9a-use ((n i64) (p (pid i64))) -> i64\n", "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 (fx+ a (len zs)))))\n", "    (fx+ (xa-t9a-rest n)\n", "         (fx+ (xa-t9a-rest n n n)\n", "              (fx+ (xa-t9a-rest-bare n n)\n", "                   (fx+ (funcall f n n n)\n", "                        (len (list (xa-t9a-pick n)\n", "                                   (make-xa-s-t9a n (xa-t9a-pid p))))))))))\n")
	okForms := xaStdParseLisp(okSrc)
	okTnames := xatCollectTypeNamesLoop(okForms, nil)
	okTdecls := xatMapPutList(map[any]any{}, okTnames)
	badForms := xaStdParseLisp(alCat("(def xa-t9a-bad-lu () (lambda ((a i64) &rest (zs !vec)) a))\n", "(def xa-t9a-bad-ub ((a i64) &rest (zs (list i64))) (fx+ a (len qq)))\n"))
	badArityForms := xaStdParseLisp(alCat("(def xa-t9a-r2 ((a i64) &rest (xs (list i64))) -> i64 a)\n", "(def xa-t9a-f1 ((a i64)) -> i64 a)\n", "(def xa-t9a-call3 ((a i64)) -> i64 (xa-t9a-r2 a a a))\n", "(def xa-t9a-call1 ((a i64)) -> i64 (xa-t9a-r2 a))\n", "(def xa-t9a-call0 () -> i64 (xa-t9a-r2))\n", "(def xa-t9a-call2 ((a i64)) -> i64 (xa-t9a-f1 a a))\n"))
	okAr, okNames := xatCollectAritiesLoop(okForms, map[any]any{}, nil, okTdecls)
	badAr, _bn := xatCollectAritiesLoop(badForms, map[any]any{}, nil, map[any]any{})
	baAr, _ban := xatCollectAritiesLoop(badArityForms, map[any]any{}, nil, map[any]any{})
	okIss := xatStaticAudit(okForms, okAr)
	okTr := xatAuditTailRec(okForms)
	okNs := xatAppendList(xatCheckNsLoop(okNames, nil), xatCheckTypeNsLoop(okTnames, nil))
	badIss := xatStaticAudit(badForms, badAr)
	baIss := xatStaticAudit(badArityForms, baAr)
	if (!(okIss == nil)) {
		return alCat("t9a positive static issues: ", stringJoin(okIss, ", "))
	} else if (!(okTr == nil)) {
		return alCat("t9a positive false non-tail: ", alHead(okTr))
	} else if (!(okNs == nil)) {
		return alCat("t9a positive false ns: ", alHead(okNs))
	} else if (!(alMapGetOr(okAr, "xa-t9a-rest", -1) == 1)) {
		return "t9a &rest arity must count only the fixed leading parameters"
	} else if (!(alMapGetOr(okAr, "xa-t9a-rest-bare", -1) == 1)) {
		return "t9a bare &rest arity must count only the fixed leading parameters"
	} else if (!(alHas(okAr, xatVarfnKey("xa-t9a-rest")))) {
		return "t9a arity table lost the variadic marker for a typed &rest def"
	} else if (!(alHas(okAr, xatVarfnKey("xa-t9a-rest-bare")))) {
		return "t9a arity table lost the variadic marker for a bare &rest def"
	} else if alHas(okAr, xatVarfnKey("xa-t9a-pick")) {
		return "t9a marked a fixed-arity def as variadic"
	} else if (member("xa-t9a-bad-lu:bad_lambda", badIss) == nil) {
		return "t9a missed a !unique typed &rest lambda binder"
	} else if (member("xa-t9a-bad-ub:unbound:qq", badIss) == nil) {
		return "t9a missed an unbound variable in a typed &rest def body"
	} else if (!(member("xa-t9a-call3:arity:xa-t9a-r2", baIss) == nil)) {
		return "t9a flagged a valid variadic call with two rest arguments as over-application"
	} else if (!(member("xa-t9a-call1:arity:xa-t9a-r2", baIss) == nil)) {
		return "t9a flagged a valid variadic call with zero rest arguments as an arity error"
	} else if (member("xa-t9a-call0:arity:xa-t9a-r2", baIss) == nil) {
		return "t9a missed an under-applied call to a typed &rest def"
	} else if (member("xa-t9a-call2:arity:xa-t9a-f1", baIss) == nil) {
		return "t9a missed an over-applied call to a fixed-arity def"
	} else {
		return nil
	}
}

// Verify the Phase 0 auditor handles Wave-T9B forms (effect-parameterized struct/data/type headers and
// length-indexed vector annotations) while still catching body bugs and rejecting concrete capability binders.
func xatPhase0T9bSelfcheck() any {
	okSrc := alCat("(type (xa-t9b-handler !e) (fn (i64) i64 !e))\n", "(type xa-t9b-v4 (f64-vec 4))\n", "(struct (xa-s-t9b !e) (h (fn (i64) i64 !e)) (v (f64-vec 4)))\n", "(data (xa-d-t9b !e) (xa-t9b-mk (f (fn () i64 !e))))\n", "(def (xa-t9b-run !e) ((s (xa-s-t9b !e)) (x i64)) -> i64 !e (funcall (xa-s-t9b-h s) x))\n", "(def xa-t9b-lanes ((v (f64-vec 4)) (w (vec i64 3)) (b (!i64-vec 2))) -> i64\n", "  (fx+ (f64-vec-len v) (fx+ (len w) (i64-vec-len b))))\n", "(def xa-t9b-use ((s (xa-s-t9b !io)) (v xa-t9b-v4) (w (vec i64 3)) (b (!i64-vec 2))) -> i64\n", "  (fx+ (xa-t9b-run s 1) (xa-t9b-lanes v w b)))\n")
	okForms := xaStdParseLisp(okSrc)
	okTnames := xatCollectTypeNamesLoop(okForms, nil)
	okTdecls := xatMapPutList(map[any]any{}, okTnames)
	badForms := xaStdParseLisp("(def xa-t9b-bad-ub ((v (f64-vec 4))) -> i64 (fx+ (f64-vec-len v) qq))\n")
	badHdrTnames := xatCollectTypeNamesLoop(
		xaStdParseLisp(alCat("(struct (xa-s-t9b-bad !io) (x i64))\n", "(type (xa-t9b-bad-u !vec) i64)\n", "(struct (xa-s-t9b-dup !e !e) (x i64))\n")),
		nil,
	)
	okAr, okNames := xatCollectAritiesLoop(okForms, map[any]any{}, nil, okTdecls)
	badAr, _bn := xatCollectAritiesLoop(badForms, map[any]any{}, nil, map[any]any{})
	okIss := xatStaticAudit(okForms, okAr)
	okTr := xatAuditTailRec(okForms)
	okNs := xatAppendList(xatCheckNsLoop(okNames, nil), xatCheckTypeNsLoop(okTnames, nil))
	badIss := xatStaticAudit(badForms, badAr)
	if (!(okIss == nil)) {
		return alCat("t9b positive static issues: ", stringJoin(okIss, ", "))
	} else if (!(okTr == nil)) {
		return alCat("t9b positive false non-tail: ", alHead(okTr))
	} else if (!(okNs == nil)) {
		return alCat("t9b positive false ns: ", alHead(okNs))
	} else if (member("xa-s-t9b", okTnames) == nil) {
		return "t9b dropped an effect-parameterized struct type name"
	} else if (member("xa-t9b-handler", okTnames) == nil) {
		return "t9b dropped an effect-parameterized type alias name"
	} else if (!(alMapGetOr(okAr, "xa-t9b-run", -1) == 2)) {
		return "t9b miscounted the arity of a def taking an effect-parameterized struct"
	} else if (!(alMapGetOr(okAr, "xa-t9b-lanes", -1) == 3)) {
		return "t9b miscounted the arity of a def taking length-indexed vector parameters"
	} else if (!(alMapGetOr(okAr, "make-xa-s-t9b", -1) == 2)) {
		return "t9b miscounted the constructor arity of an effect-parameterized struct"
	} else if (!(alMapGetOr(okAr, "xa-s-t9b-h", -1) == 1)) {
		return "t9b lost a field accessor of an effect-parameterized struct"
	} else if (!(badHdrTnames == nil)) {
		return "t9b accepted a concrete capability, uniqueness, or duplicate effect binder in a type header"
	} else if (member("xa-t9b-bad-ub:unbound:qq", badIss) == nil) {
		return "t9b missed an unbound variable in a length-indexed vector def body"
	} else {
		return nil
	}
}

// Verify the Phase 0 auditor handles Wave-T9C forms (trait declarations, impl method clauses, and
// trait-constrained generic def headers) while still catching body bugs, non-tail impl recursion, and
// malformed trait/impl declarations.
func xatPhase0T9cSelfcheck() any {
	okSrc := alCat("(trait (xa-t9c-ord a) (xa-t9c-cmp ((x a) (y a)) -> i64))\n", "(trait (xa-t9c-show b) (xa-t9c-shw ((x b)) -> str))\n", "(impl (xa-t9c-ord i64)\n", "  (def xa-t9c-cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 1)))\n", "(impl (xa-t9c-show sym)\n", "  (def xa-t9c-shw ((x sym)) -> str (str x)))\n", "(def (xa-t9c-max (a xa-t9c-ord) (b xa-t9c-show) !e) ((x a) (y a) (tg b)) -> str !e\n", "  (cat (xa-t9c-shw tg) (str (if (fx> (xa-t9c-cmp x y) 0) x y))))\n")
	okForms := xaStdParseLisp(okSrc)
	okTnames := xatCollectTypeNamesLoop(okForms, nil)
	okTdecls := xatMapPutList(map[any]any{}, okTnames)
	badBodyForms := xaStdParseLisp(alCat("(trait (xa-t9c-ord a) (xa-t9c-cmp ((x a) (y a)) -> i64))\n", "(impl (xa-t9c-ord i64)\n", "  (def xa-t9c-cmp ((x i64) (y i64)) -> i64 (fx+ x qq)))\n", "(def xa-t9c-call ((x i64)) -> i64 (xa-t9c-cmp x))\n"))
	badTrForms := xaStdParseLisp(alCat("(trait (xa-t9c-num a) (xa-t9c-dbl ((x a)) -> a))\n", "(impl (xa-t9c-num i64)\n", "  (def xa-t9c-dbl ((x i64)) -> i64 (if (fx= x 0) 0 (fx+ 1 (xa-t9c-dbl (fx- x 1))))))\n"))
	badDeclForms := xaStdParseLisp(alCat("(trait xa-t9c-flat (xa-t9c-m ((x a)) -> i64))\n", "(impl xa-t9c-ord (def xa-t9c-m ((x i64)) -> i64 1))\n"))
	modSrc := alCat("(trait (xa-t9cm/ord a) (xa-t9cm/cmp ((x a) (y a)) -> i64))\n", "(struct xa-t9cm/pt (x i64))\n", "(impl (xa-t9cm/ord xa-t9cm/pt)\n", "  (def xa-t9cm/cmp ((p xa-t9cm/pt) (q xa-t9cm/pt)) -> i64\n", "    (fx- (xa-t9cm/pt-x p) (xa-t9cm/pt-x q))))\n", "(def (xa-t9cm/max (a xa-t9cm/ord)) ((x a) (y a)) -> a\n", "  (if (fx> (xa-t9cm/cmp x y) 0) x y))\n")
	modForms := xaStdParseLisp(modSrc)
	modTnames := xatCollectTypeNamesLoop(modForms, nil)
	modTdecls := xatMapPutList(map[any]any{}, modTnames)
	okAr, okNames := xatCollectAritiesLoop(okForms, map[any]any{}, nil, okTdecls)
	badAr, _bn := xatCollectAritiesLoop(badBodyForms, map[any]any{}, nil, map[any]any{})
	badDeclAr, _dn := xatCollectAritiesLoop(badDeclForms, map[any]any{}, nil, map[any]any{})
	modAr, modNames := xatCollectAritiesLoop(modForms, map[any]any{}, nil, modTdecls)
	okIss := xatStaticAudit(okForms, okAr)
	okTr := xatAuditTailRec(okForms)
	okNs := xatAppendList(xatCheckNsLoop(okNames, nil), xatCheckTypeNsLoop(okTnames, nil))
	badIss := xatStaticAudit(badBodyForms, badAr)
	badTr := xatAuditTailRec(badTrForms)
	badDeclIss := xatStaticAudit(badDeclForms, badDeclAr)
	modIss := xatStaticAudit(modForms, modAr)
	modTr := xatAuditTailRec(modForms)
	modNs := xatAppendList(xatCheckNsLoop(modNames, nil), xatCheckTypeNsLoop(modTnames, nil))
	if (!(okIss == nil)) {
		return alCat("t9c positive static issues: ", stringJoin(okIss, ", "))
	} else if (!(okTr == nil)) {
		return alCat("t9c positive false non-tail: ", alHead(okTr))
	} else if (!(okNs == nil)) {
		return alCat("t9c positive false ns: ", alHead(okNs))
	} else if (member("xa-t9c-ord", okTnames) == nil) {
		return "t9c dropped a trait declaration type name"
	} else if (!(alMapGetOr(okAr, "xa-t9c-cmp", -1) == 2)) {
		return "t9c miscounted the declared arity of a trait method"
	} else if (!(alMapGetOr(okAr, "xa-t9c-max", -1) == 3)) {
		return "t9c miscounted the arity of a trait-constrained generic def"
	} else if (member("xa-t9c-cmp", okNames) == nil) {
		return "t9c dropped a trait method from the namespace audit"
	} else if (!(modIss == nil)) {
		return alCat("t9c module-scoped static issues: ", stringJoin(modIss, ", "))
	} else if (!(modTr == nil)) {
		return alCat("t9c module-scoped false non-tail: ", alHead(modTr))
	} else if (!(modNs == nil)) {
		return alCat("t9c module-scoped false ns: ", alHead(modNs))
	} else if (member("xa-t9cm/ord", modTnames) == nil) {
		return "t9c dropped the type name of a trait declared inside a module"
	} else if (!(alMapGetOr(modAr, "xa-t9cm/cmp", -1) == 2)) {
		return "t9c miscounted the declared arity of a module trait method"
	} else if (!(alMapGetOr(modAr, "xa-t9cm/max", -1) == 2)) {
		return "t9c miscounted the arity of a module constrained generic def"
	} else if (member("xa-t9cm/cmp", modNames) == nil) {
		return "t9c dropped a module trait method from the namespace audit"
	} else if (member("xa-t9c-cmp:unbound:qq", badIss) == nil) {
		return "t9c missed an unbound variable in an impl method body"
	} else if (member("xa-t9c-call:arity:xa-t9c-cmp", badIss) == nil) {
		return "t9c missed an under-applied call to a trait method"
	} else if (member("xa-t9c-dbl", badTr) == nil) {
		return "t9c missed non-tail direct self-recursion in an impl method body"
	} else if (member("trait:bad_hdr", badDeclIss) == nil) {
		return "t9c accepted a trait declaration without a (Name a) header"
	} else if (member("impl:bad_hdr", badDeclIss) == nil) {
		return "t9c accepted an impl declaration without a (Trait Type) header"
	} else {
		return nil
	}
}

// Phase 0: verify 48-module assembly, embedded-stdlib parity, static/tail-rec/namespace audits, objdump self-check, and 0 src/tools collisions (tools/render included).
// !caps: (!io !fs-ro !exec)
func xatRunPhase0(cfg any) any {
	t0 := sysTimeNs()
	dir := alGet(cfg, "dir")
	comp := alGet(cfg, "compiler")
	parentDir := xatDirname(dir)
	allPath := xatPathJoin(dir, "xa_compiler_all.aln")
	assembled := xatReadModsLoop(dir, xatCompilerModules(), nil)
	existing := func() any { if alTruthy(xatStatExists(allPath)) { return readFile(allPath) }; return "" }()
	if ((!(alEqual(existing, ""))) && (!(alEqual(assembled, existing)))) {
		return alCat("Phase 0: 48-module concat != xa_compiler_all.aln (", alStr(alLen(assembled)), " vs ", alStr(alLen(existing)), ")")
	} else {
		rawForms := xaStdParseLisp(assembled)
		hasMac := xatFormsHasDefmacro(rawForms)
		badMns := func() any { if alTruthy(hasMac) { return xatCheckDefmacroNs(rawForms) }; return nil }()
		if (!(badMns == nil)) {
			return alCat("Phase 0 defmacro namespace violation: ", badMns)
		} else {
			expRes := func() any {
				if alTruthy(hasMac) {
					if alEqual(existing, "") {
						return alCons(nil, alCat("Phase 0: missing ", allPath, " (run make assemble first)"))
					} else {
						ex := sysExec(
							[]any{comp, "--call", "xa-expand-program", "--aln-file-arg", allPath, "--format-program"},
							"",
						)
						rc := nth(0, ex)
						if (rc == 0) {
							return alCons(true, xaStdParseLisp(nth(1, ex)))
						} else {
							return alCons(nil, alCat("Phase 0 defmacro expansion failed: ", xatTrim(nth(2, ex))))
						}
					}
				} else {
					return alCons(true, rawForms)
				}
			}()
			if (alHead(expRes) == nil) {
				return alTail(expRes)
			} else {
				forms := alTail(expRes)
				tnames := xatCollectTypeNamesLoop(forms, nil)
				tdecls := xatMapPutList(map[any]any{}, tnames)
				arities, names := xatCollectAritiesLoop(forms, map[any]any{}, nil, tdecls)
				ndefs := xatListLen(names)
				dupDefs := xatFindDupNamesLoop(names, map[any]any{}, nil)
				dupTypes := xatFindDupNamesLoop(tnames, map[any]any{}, nil)
				issues := xatStaticAudit(forms, arities)
				badTr := xatAuditTailRec(forms)
				badNs := xatAppendList(xatCheckNsLoop(names, nil), xatCheckTypeNsLoop(tnames, nil))
				if (!(dupDefs == nil)) {
					return alCat("Phase 0 duplicate def: ", alHead(dupDefs))
				} else if (!(dupTypes == nil)) {
					return alCat("Phase 0 duplicate type alias: ", alHead(dupTypes))
				} else if (!(issues == nil)) {
					return alCat("Phase 0 static issues (", alStr(xatListLen(issues)), "): ", stringJoin(issues, ", "))
				} else if (!(badTr == nil)) {
					return alCat("Phase 0 non-tail self-rec: ", alHead(badTr))
				} else if (!(badNs == nil)) {
					return alCat("Phase 0 namespace violation: ", alHead(badNs))
				} else {
					toolsDir := func() any { if alTruthy(xatContains(dir, "/")) { return xatPathJoin(parentDir, "tools") }; return "tools" }()
					entries := sysReaddir(toolsDir)
					renderDir := xatPathJoin(toolsDir, "render")
					renderEntries := sysReaddir(renderDir)
					sibMap0, fcnt0 := xatScanSiblingsLoop(toolsDir, entries, map[any]any{}, 0)
					sibMap, fcnt := xatScanSiblingsLoop(renderDir, renderEntries, sibMap0, fcnt0)
					dups := xatFindCollisionsLoop(names, sibMap, nil)
					w12Sc := xatPhase0Wave12Selfcheck()
					t7Sc := xatPhase0T7Selfcheck()
					t9aSc := xatPhase0T9aSelfcheck()
					t9bSc := xatPhase0T9bSelfcheck()
					t9cSc := xatPhase0T9cSelfcheck()
					objErr := func() any {
						if (alTruthy(dups) ||
							alTruthy(w12Sc) ||
							alTruthy(t7Sc) ||
							alTruthy(t9aSc) ||
							alTruthy(t9bSc) ||
							alTruthy(t9cSc)) {
							return nil
						} else {
							return xatObjdumpSelfcheck()
						}
					}()
					embedErr := func() any {
						if (alTruthy(dups) ||
							alTruthy(w12Sc) ||
							alTruthy(t7Sc) ||
							alTruthy(t9aSc) ||
							alTruthy(t9bSc) ||
							alTruthy(t9cSc) ||
							alTruthy(objErr)) {
							return nil
						} else {
							return xatCheckStdEmbedParity(dir)
						}
					}()
					ms := xatMsSince(t0)
					if (!(dups == nil)) {
						return alCat("Phase 0 tools/src name collision: ", alHead(dups))
					} else if (!(w12Sc == nil)) {
						return alCat("Phase 0 Wave 1+2 auditor self-check: ", w12Sc)
					} else if (!(t7Sc == nil)) {
						return alCat("Phase 0 Wave T7 auditor self-check: ", t7Sc)
					} else if (!(t9aSc == nil)) {
						return alCat("Phase 0 Wave T9A auditor self-check: ", t9aSc)
					} else if (!(t9bSc == nil)) {
						return alCat("Phase 0 Wave T9B auditor self-check: ", t9bSc)
					} else if (!(t9cSc == nil)) {
						return alCat("Phase 0 Wave T9C auditor self-check: ", t9cSc)
					} else if alTruthy(objErr) {
						return alCat("Phase 0 objdump sanity self-check: ", objErr)
					} else if alTruthy(embedErr) {
						return embedErr
					} else if (fcnt < 8) {
						return alCat("Phase 0 tools scan found only ", alStr(fcnt), " tools/*.aln files (expected >= 8) in ", toolsDir)
					} else {
						print(alCat("  [PASS] Phase 0 (", alStr(ms), " ms): ", alStr(ndefs), " defuns (", alStr(alLen(assembled)), " B), ", "48-mod==all, stdlib==embed, 0 static, 0 non-tail, xa- ns, 0 src/tools name collisions across ", alStr(alLen(sibMap)), " tool defuns (", alStr(fcnt), " tools/*.aln + tools/render/*.aln files)"))
						return nil
					}
				}
			}
		}
	}
}

// Build the serialized IR/data/BSS program exercising x86-64 IR opcodes 0..75 (RIP-rel, SIB, rep-movsq, popcnt, lock atomics, pause).
func xatIrTestArgsStr() any {
	return formatSexp(
		[]any{
			[]any{
				[]any{"label", "_start"},
				[]any{"push", 5},
				[]any{"mov-rr", 5, 4},
				[]any{"sub-ri", 4, 64},
				[]any{"lea-rip", 12, "xa_bss_base"},
				[]any{"mov-ri", 8, 100},
				[]any{"mov-ripr", "g_slot", 8},
				[]any{"mov-rrip", 9, "g_slot"},
				[]any{"cmp-ri", 9, 100},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-mr", 12, 0, 9},
				[]any{"mov-rm", 10, 12, 0},
				[]any{"mov-rr", 13, 12},
				[]any{"mov-mr", 13, 0, 10},
				[]any{"mov-rm", 11, 13, 0},
				[]any{"mov-mr", 5, -8, 11},
				[]any{"mov-rm", 14, 5, -8},
				[]any{"mov-mr", 4, 16, 14},
				[]any{"mov-rm", 15, 4, 16},
				[]any{"cmp-rr", 15, 8},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 1, 3},
				[]any{"mov-ri", 0, 305419896},
				[]any{"mov-xr32", 12, 1, 0},
				[]any{"mov-rx32", 2, 12, 1},
				[]any{"cmp-rr", 2, 0},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 0, 18838586676582},
				[]any{"mov-xr64", 12, 1, 0},
				[]any{"mov-rx64", 2, 12, 1},
				[]any{"cmp-rr", 2, 0},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 0, 0},
				[]any{"mov-ri", 8, 0},
				[]any{"mov-ri", 15, 0},
				[]any{"cmp-rr", 0, 15},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 3, 7},
				[]any{"test-ri", 3, 7},
				[]any{"jcc", "e", "fail_exit"},
				[]any{"mov-ri", 7, 8},
				[]any{"test-ri", 7, 7},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 15, 16},
				[]any{"test-ri", 15, 7},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"push-i", 7},
				[]any{"pop", 0},
				[]any{"cmp-ri", 0, 7},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"push-i", 1000},
				[]any{"pop", 0},
				[]any{"cmp-ri", 0, 1000},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 0, 18838586676582},
				[]any{"mov-mr", 12, 64, 0},
				[]any{"mov-mr", 12, 72, 0},
				[]any{"lea-rm", 6, 12, 64},
				[]any{"lea-rm", 7, 12, 96},
				[]any{"mov-ri", 1, 2},
				[]any{"rep-movsq"},
				[]any{"mov-rm", 2, 12, 104},
				[]any{"cmp-rr", 2, 0},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"align16"},
				[]any{"lea-rip", 3, "sum_sq"},
				[]any{"mov-ri", 7, 10},
				[]any{"call-r", 3},
				[]any{"cmp-ri", 0, 385},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 0, -17},
				[]any{"cqo"},
				[]any{"mov-ri", 1, 5},
				[]any{"idiv-r", 1},
				[]any{"cmp-ri", 0, -3},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"cmp-ri", 2, -2},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 0, 7},
				[]any{"shl-ri", 0, 3},
				[]any{"sar-ri", 0, 1},
				[]any{"neg-r", 0},
				[]any{"cmp-ri", 0, -28},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 8, 21930},
				[]any{"popcnt-rr", 9, 8},
				[]any{"cmp-ri", 9, 8},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 0, 10},
				[]any{"mov-mr", 12, 128, 0},
				[]any{"mov-ri", 1, 5},
				[]any{"lock-xadd-mr", 12, 128, 1},
				[]any{"cmp-ri", 1, 10},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-rm", 0, 12, 128},
				[]any{"cmp-ri", 0, 15},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 1, 20},
				[]any{"lock-xchg-mr", 12, 128, 1},
				[]any{"cmp-ri", 1, 15},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-ri", 0, 20},
				[]any{"mov-ri", 1, 33},
				[]any{"lock-cmpxchg-mr", 12, 128, 1},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"mov-rm", 0, 12, 128},
				[]any{"cmp-ri", 0, 33},
				[]any{"jcc", "ne", "fail_exit"},
				[]any{"pause"},
				[]any{"lea-rip", 6, "msg_ok"},
				[]any{"mov-ri", 1, 0},
				[]any{"label", "cp_loop"},
				[]any{"cmp-ri", 1, 7},
				[]any{"jcc", "ge", "cp_done"},
				[]any{"movzx-rx8", 0, 6, 1},
				[]any{"mov-xr8", 12, 1, 0},
				[]any{"add-ri", 1, 1},
				[]any{"jmp", "cp_loop"},
				[]any{"label", "cp_done"},
				[]any{"mov-ri", 0, 1},
				[]any{"mov-ri", 7, 1},
				[]any{"mov-rr", 6, 12},
				[]any{"mov-ri", 2, 7},
				[]any{"syscall"},
				[]any{"mov-ri", 0, 60},
				[]any{"mov-ri", 7, 42},
				[]any{"syscall"},
				[]any{"label", "fail_exit"},
				[]any{"mov-ri", 0, 60},
				[]any{"mov-ri", 7, 1},
				[]any{"syscall"},
				[]any{"label", "sum_sq"},
				[]any{"mov-ri", 0, 0},
				[]any{"label", "sq_loop"},
				[]any{"cmp-ri", 7, 0},
				[]any{"jcc", "le", "sq_done"},
				[]any{"mov-rr", 1, 7},
				[]any{"imul-rr", 1, 7},
				[]any{"add-rr", 0, 1},
				[]any{"sub-ri", 7, 1},
				[]any{"jmp", "sq_loop"},
				[]any{"label", "sq_done"},
				[]any{"ret"},
			},
			[]any{
				[]any{"label", "g_slot"},
				[]any{"quad-data", 0},
				[]any{"label", "msg_ok"},
				[]any{"ascii", "OK:385\n"},
				[]any{"align8"},
			},
			256,
		},
	)
}

// Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`.
// !caps: (!io !fs !exec)
func xatRunIrGas(comp any, argsS any, sP any, oP any, gasBin any) any {
	ok1, out1, err1 := xatExecCheck(
	[]any{comp, "--call", "xa-emit-gas", "--args", argsS, "--raw", "--out", sP},
	"",
	"Phase1 IR xa-emit-gas",
)
	if (ok1 == nil) {
		return out1
	} else {
		ok2, out2, err2 := xatExecCheck([]any{xatWhich("as"), "--64", sP, "-o", oP}, "", "Phase1 IR as")
		if (ok2 == nil) {
			return out2
		} else {
			ok3, out3, err3 := xatExecCheck([]any{xatWhich("ld"), oP, "-o", gasBin}, "", "Phase1 IR ld")
			if (ok3 == nil) {
				return out3
			} else {
				rg := sysExec([]any{gasBin}, "")
				if (!((alHead(rg) == 42) && alEqual(alHead(alTail(rg)), "OK:385\n"))) {
					return alCat("Phase1 IR GAS bad result rc=", alStr(alHead(rg)), " out=", alHead(alTail(rg)))
				} else {
					return xatFirstErr([]any{xatCheckLddStatic(gasBin, "IR GAS"), xatCheckObjdumpGas(gasBin, "IR GAS")})
				}
			}
		}
	}
}

// Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`.
// !caps: (!io !fs !exec)
func xatRunIrOpcodes(comp any, td any) any {
	argsS := xatIrTestArgsStr()
	sP := xatPathJoin(td, "ir_op.s")
	oP := xatPathJoin(td, "ir_op.o")
	gasBin := xatPathJoin(td, "ir_op_gas")
	elfBin := xatPathJoin(td, "ir_op_elf")
	gasErr := func() any {
		if alTruthy(xatGasAvailable()) {
			return xatRunIrGas(comp, argsS, sP, oP, gasBin)
		} else {
			return xatSkip(
				func() any { if alEqual(xatWhich("as"), "") { return "as" }; return "ld" }(),
				"Phase1 IR GAS backend (as/ld)",
				td,
			)
		}
	}()
	if (!(gasErr == nil)) {
		return gasErr
	} else {
		ok4, out4, err4 := xatExecCheck(
	[]any{comp, "--call", "xa-emit-elf-packed", "--args", argsS, "--out-elf", elfBin},
	"",
	"Phase1 IR xa-emit-elf-packed",
)
		if (ok4 == nil) {
			return out4
		} else {
			re := sysExec([]any{elfBin}, "")
			if (!((alHead(re) == 42) && alEqual(alHead(alTail(re)), "OK:385\n"))) {
				return alCat("Phase1 IR ELF64 bad result rc=", alStr(alHead(re)), " out=", alHead(alTail(re)))
			} else {
				return xatFirstErr([]any{xatCheckLddStatic(elfBin, "IR ELF64"), xatCheckObjdumpElf(elfBin, "IR ELF64")})
			}
		}
	}
}

// Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC.
func xatParityLispSrc() any {
	return stringJoin(
		[]any{
			"(defun g-pairs () '((alpha . 1) (beta . \"two\") (gamma 3 4)))",
			"(defun sum-to (n acc) (if (<= n 0) acc (sum-to (- n 1) (+ acc n))))",
			"(defun even-p (n) (if (= n 0) t (odd-p (- n 1))))",
			"(defun odd-p (n) (if (= n 0) nil (even-p (- n 1))))",
			"(defun mut-a (n acc) (if (<= n 0) acc (mut-b (- n 1) acc 1)))",
			"(defun mut-b (n acc step) (if (<= n 0) acc (mut-c (- n 1) (+ acc step) step 2)))",
			"(defun mut-c (n acc s1 s2) (if (<= n 0) acc (mut-a (- n 1) (+ acc s2))))",
			"(defun sum8 (a b c d e f g h) (if (<= a 0) (+ b c d e f g h) (sum8 (- a 1) (+ b 1) c d e f g (+ h 2))))",
			"(defun make-acc (start) (let ((x start)) (list (lambda (d) (+ x d)) (lambda () (let ((inner (lambda (k) (+ x k)))) (funcall inner 10))))))",
			"(defun test-closures () (let* ((pair (make-acc 5)) (inc (car pair)) (bump (cadr pair)) (a (funcall inc 3)) (b (funcall bump)) (c (apply inc (list 2)))) (list a b c)))",
			"(defun test-forms () (let ((x 10) (y 20)) (let ((x y) (y x)) (let* ((z (+ x y)) (w (* z 2))) (let ((t 42)) (list x y z w t (cond ((= 1 2) 'no) ((= 2 2) 'yes) (t 'other)) (and 1 2 3) (and 1 nil 3) (or nil nil 99 100) (or nil nil) (progn (+ 100 7) (+ 100 7))))))))",
			"(defun test-rec-catch-loop (i n acc) (if (< i n) (let ((acc1 (cons i acc)) (i1 (+ i 1))) (if (= i1 15) (return-val (list 'early i1 (length acc1))) (test-rec-catch-loop i1 n acc1))) (list 'done i (length acc))))",
			"(defun test-rec-catch (n) (catch-return (test-rec-catch-loop 0 n nil)))",
			"(defun test-divmod () (let ((big1 (+ (* 100000000000000000000 100000000000000000000) 7)) (big2 (+ 100000000000000000000 3)) (m17 -17) (m16 -16) (m1 -1) (p4294 4294967297)) (list (/ m17 5) (mod m17 5) (/ -15 5) (mod -15 5) (/ 17 -5) (mod 17 -5) (/ -17 -5) (mod -17 -5) (/ m17 8) (mod m17 8) (/ m16 8) (mod m16 8) (/ m1 16) (mod m1 16) (/ m1 4294967296) (mod m1 4294967296) (/ p4294 4294967296) (mod p4294 4294967296) (/ m1 1) (mod m1 1) (* 1000000000000000000 1000) (/ big1 16) (mod big1 16) (/ (- big1) 4294967296) (mod (- big1) 4294967296) (/ (- big1) 997) (mod (- big1) 997) (/ big1 big2) (mod big1 big2) (/ (- big1) big2) (mod (- big1) big2) (/ big1 (- big2)) (mod big1 (- big2)) (/ (- big1) (- big2)) (mod (- big1) (- big2)))))",
			"(defun leaf-get3 (r) (nth 3 r))",
			"(defun leaf-cmp3 (a b c) (if (and (< a b) (<= b c)) 'sorted 'unsorted))",
			"(defun leaf-ch (s i) (char-code (string-ref s i)))",
			"(defun test-opt-edges () (let ((xs '(10 20 30 40 50 60 70 80)) (s1 (string-append \"ab\" \"c\")) (s2 (string-append \"ab\" \"d\")) (e0 (substring \"hi\" 1 1))) (list (leaf-get3 xs) (leaf-get3 '(1 2)) (leaf-get3 nil) (leaf-get3 99) (nth 0 xs) (nth 7 xs) (nth 7 '(1 2)) (nth 0 nil) (leaf-cmp3 1 2 3) (leaf-cmp3 3 2 1) (leaf-ch \"Hello\" 0) (leaf-ch \"Hello\" -1) (char-code (string-ref \"XYZ\" 2)) (string-ref \"XYZ\" 0) (string-ref \"XYZ\" -1) (if (equal s1 \"abc\") 1 0) (if (equal s2 \"abc\") 1 0) (if (equal 42 \"abc\") 1 0) (if (equal e0 \"\") 1 0) (if (equal \"x\" \"\") 1 0) (if (equal (string-ref \"abc\" 1) \"b\") 1 0) (if (equal (string-ref \"abc\" 1) \"c\") 1 0) (if (not (null (pairp xs))) 'yes 'no) (list 1 2 3 4 5 6))))",
			"(defun fact-tail (n acc) (if (<= n 1) acc (fact-tail (- n 1) (* acc n))))",
			"(defun test-builtins () (let* ((xs (list 1 2 3 4 5)) (rev (reverse xs)) (app (append '(a b) '(c) '(d e))) (al '((k1 . 10) (\"k2\" . 20) ((1 2) . 30))) (big-ov (+ 1152921504606846975 1)) (demoted (- big-ov 1))) (list (car '(9 8)) (cdr '(9 8)) (cadr '(9 8 7)) (cddr '(9 8 7)) (caar '((5) 6)) (cdar '((5 . 6) 7)) (null nil) (null 0) (not nil) (not t) (pairp '(1)) (symbolp 'foo) (symbolp t) (symbolp nil) (stringp \"hi\") (numberp 42) (numberp (fact-tail 50 1)) (functionp sum-to) (functionp +) (eq 'foo (string-to-symbol \"FOO\")) (eq t (string-to-symbol \"T\")) (equal '((1 \"a\") . 2) (cons (list 1 (string-append \"a\" \"\")) 2)) (length xs) (length \"hello\") (nth 2 xs) (elt xs 3) (elt \"abcd\" 2) rev app (assoc \"k2\" al) (assoc '(1 2) al) (member 3 xs) (string-length \"hello\") (string-ref \"hello\" 1) (substring \"hello world\" 2 7) (string-append \"a\" \"b\" \"c\" \"d\") (string-downcase \"HeLLo!\") (char-code \"A\") (symbol-to-string 'hello) (symbol-to-string nil) (symbol-to-string t) (string-to-number \"-123456789012345678901234567890\") (number-to-string -98765432109876543210987654321) (apply + '(10 20 30 40)) (apply string-append \"x\" '(\"y\" \"z\")) (format-sexp '(a (quote b) \"hi\\n\" (1 . 2))) (= demoted 1152921504606846975) (g-pairs))))",
			"(defun ho-loop (fn n acc) (if (<= n 0) acc (funcall fn fn (- n 1) (+ acc 1))))",
			"(defun test-ho-tco (n) (let ((step (lambda (self k a) (if (<= k 0) a (funcall self self (- k 1) (+ a 2)))))) (ho-loop step n 0)))",
			"(defun inl-val () 100)",
			"(defun inl-add-g (a) (+ a (inl-val)))",
			"(defun inl-in-range (n lo hi) (and (>= n lo) (<= n hi)))",
			"(defun inl-nested (x) (let ((y (* x 3))) (+ (inl-add-g y) 1)))",
			"(defun inl-hygiene (x) (let ((a 999)) (list a (inl-add-g x))))",
			"(defun check-dm-one (n) (list (/ n 1) (mod n 1) (/ n 2) (mod n 2) (/ n 3) (mod n 3) (/ n 5) (mod n 5) (/ n 6) (mod n 6) (/ n 7) (mod n 7) (/ n 10) (mod n 10) (/ n 26) (mod n 26) (/ n 997) (mod n 997) (/ n 1000000007) (mod n 1000000007)))",
			"(defun check-dm-loop (ns acc) (if (null ns) (reverse acc) (check-dm-loop (cdr ns) (cons (check-dm-one (car ns)) acc))))",
			"(defun test-pass2-opt () (let ((a (list 1 2 3)) (b (string-append \"hi\" \"jit\")) (dm (check-dm-loop (list 0 1 -1 3 -3 5 -5 6 -6 7 -7 10 -10 26 -26 997 -997 1000000007 -1000000007 1152921504606846975 -1152921504606846976 1152921504606846976 -1152921504606846977) nil))) (list (if (inl-in-range 20 5 50) (list b a (inl-nested 20) (inl-hygiene 20)) 'oob) (if (inl-in-range 2 5 50) 'in 'out) dm)))",
			"(defun gc-build (n acc) (if (<= n 0) acc (gc-build (- n 1) (cons n acc))))",
			"(defun gc-churn (n) (if (<= n 0) 0 (progn (cons n nil) (gc-churn (- n 1)))))",
			"(defun gc-sum (xs acc) (if (null xs) acc (gc-sum (cdr xs) (+ acc (car xs)))))",
			"(defun gc-torture (live-n junk-n) (let ((live (gc-build live-n nil))) (gc-churn junk-n) (gc-sum live 0)))",
			"(defun run-all-parity () (list (sum-to 10000 0) (even-p 10000) (odd-p 10001) (mut-a 9000 0) (sum8 500 1 2 3 4 5 6 7) (test-closures) (test-forms) (test-rec-catch 50) (test-divmod) (test-opt-edges) (fact-tail 100 1) (test-builtins) (test-ho-tco 5000) (test-pass2-opt)))",
		},
		"\n",
	)
}

// Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture.
// !caps: (!io !fs-ro !fs-rw !exec)
func xatVerifyParityBin(bin any, label any, isGas any) any {
	eStatic := xatCheckLddStatic(bin, label)
	eDis := func() any { if alTruthy(isGas) { return xatCheckObjdumpGas(bin, label) }; return xatCheckObjdumpElf(bin, label) }()
	if (!(eStatic == nil)) {
		return alValues(nil, eStatic)
	} else if (!(eDis == nil)) {
		return alValues(nil, eDis)
	} else {
		ok1, out1, err1 := xatExecCheck(
	[]any{bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"},
	"",
	alCat(label, " run-all-parity"),
)
		if (ok1 == nil) {
			return alValues(nil, out1)
		} else {
			parS := xatRstripNl(out1)
			f100 := "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000"
			tokErr := xatCheckAllTokens(
				parS,
				[]any{
					"50005000 t t 9000 1528 (8 15 7)",
					"(20 10 30 60 42 yes 3 nil 99 nil 107)",
					"(early 15 15)",
					"99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16",
					f100,
					"9999",
					"(\"hijit\" (1 2 3) 161 (999 120)) out",
				},
			)
			if (!(tokErr == nil)) {
				return alValues(nil, alCat(label, " parity check: ", tokErr))
			} else if (!(alTruthy(xatContains(err1, "GC_COLLECTIONS=")))) {
				return alValues(nil, alCat(label, " missing GC_COLLECTIONS"))
			} else {
				ok2, out2, err2 := xatExecCheck(
	[]any{bin, "--call", "sum-to", "--args", "(1000000 0)"},
	"",
	alCat(label, " sum-to 1M"),
)
				if ((ok2 == nil) || (!(alEqual(xatTrim(out2), "500000500000")))) {
					return alValues(nil, alCat(label, " sum-to(1M) mismatch: ", out2))
				} else {
					ok3, out3, err3 := xatExecCheck(
	[]any{bin, "--call", "even-p", "--args", "(1000000)"},
	"",
	alCat(label, " even-p 1M"),
)
					if ((ok3 == nil) || (!(alEqual(xatTrim(out3), "t")))) {
						return alValues(nil, alCat(label, " even-p(1M) mismatch: ", out3))
					} else {
						ok4, out4, err4 := xatExecCheck(
	[]any{bin, "--call", "mut-a", "--args", "(300000 0)"},
	"",
	alCat(label, " mut-a 300k"),
)
						if ((ok4 == nil) || (!(alEqual(xatTrim(out4), "300000")))) {
							return alValues(nil, alCat(label, " mut-a(300k) mismatch: ", out4))
						} else {
							ok5, out5, err5 := xatExecCheck(
	[]any{bin, "--call", "test-ho-tco", "--args", "(200000)"},
	"",
	alCat(label, " ho-tco 200k"),
)
							if ((ok5 == nil) || (!(alEqual(xatTrim(out5), "399999")))) {
								return alValues(nil, alCat(label, " ho-tco(200k) mismatch: ", out5))
							} else {
								ok6, out6, err6 := xatExecCheck(
	[]any{
		bin,
		"--gc-size",
		"65536",
		"--gc-stats",
		"--call",
		"gc-torture",
		"--args",
		"(1000 100000)",
	},
	"",
	alCat(label, " gc-torture"),
)
								if ((ok6 == nil) || (!(alEqual(xatTrim(out6), "500500")))) {
									return alValues(nil, alCat(label, " gc-torture mismatch: ", out6))
								} else {
									gcN := xatExtractIntAfter(err6, "GC_COLLECTIONS=")
									if (gcN < 10) {
										return alValues(nil, alCat(label, " expected >=10 GCs, got ", alStr(gcN)))
									} else {
										return alValues(true, parS)
									}
								}
							}
						}
					}
				}
			}
		}
	}
}

// Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line.
// !caps: (!io !fs !exec)
func xatPhase1Finish(t0 any, evalBin any, parLp any, oute any) (any, any) {
	oErr := xatOracleCheck(evalBin, parLp, "run-all-parity", "()", oute, "Phase1")
	if (!(oErr == nil)) {
		return oErr, ""
	} else {
		print(alCat("  [PASS] Phase 1 (", alStr(xatMsSince(t0)), " ms): ", "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385", alCat(", ldd=static, ", xatObjdumpNote(), ", "), "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK"))
		return nil, oute
	}
}

// Phase 1: run IR opcode tests, then compile the parity workload and check its TCO/GC/BigInt output and the oracle.
// !caps: (!io !fs !exec)
func xatRunPhase1(cfg any, td any) (any, any) {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	irErr := xatRunIrOpcodes(comp, td)
	if (!(irErr == nil)) {
		return irErr, ""
	} else {
		parLp := xatPathJoin(td, "parity.aln")
		parElf := xatPathJoin(td, "parity_elf")
		writeFile(parLp, xatParityLispSrc())
		ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", parLp, parElf, "Phase1 parity ELF64")
		if (!(ce == nil)) {
			return ce, ""
		} else {
			oke, oute := xatVerifyParityBin(parElf, "Phase1 ELF64", nil)
			if (oke == nil) {
				return oute, ""
			} else {
				return xatPhase1Finish(t0, evalBin, parLp, oute)
			}
		}
	}
}

// Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip.
// !caps: (!io !fs-ro !fs-rw !exec)
func xatRunPhase2(cfg any, td any) any {
	t0 := sysTimeNs()
	dir := alGet(cfg, "dir")
	parentDir := xatDirname(dir)
	comp := alGet(cfg, "compiler")
	allPath := xatPathJoin(dir, "xa_compiler_all.aln")
	s3Raw := xatPathJoin(td, "xa_s3_raw")
	s3Hex := xatPathJoin(td, "xa_s3_hex")
	ok1, out1, err1 := xatExecCheck(
	[]any{
		comp,
		"--gc-stats",
		"--call",
		"xa-compile-air-m4b-elf-packed",
		"--aln-file-arg",
		allPath,
		"--out-elf",
		s3Raw,
	},
	"",
	"Phase2 Stage3 RAW",
)
	if (ok1 == nil) {
		return out1
	} else {
		ok2, out2, err2 := xatExecCheck(
	[]any{
		comp,
		"--call",
		"xa-compile-air-m4b-elf",
		"--aln-file-arg",
		allPath,
		"--out-elf-hex",
		s3Hex,
	},
	"",
	"Phase2 Stage3 HEX",
)
		if (ok2 == nil) {
			return out2
		} else {
			bS2 := readFile(comp)
			bRaw := readFile(s3Raw)
			bHex := readFile(s3Hex)
			if (!(alEqual(bS2, bRaw))) {
				return alCat("Phase 2 FIXED POINT MISMATCH: Stage-2 (", alStr(alLen(bS2)), " B) != Stage-3 RAW (", alStr(alLen(bRaw)), " B)")
			} else if (!(alEqual(bRaw, bHex))) {
				return alCat("Phase 2 HEX MISMATCH: Stage-3 RAW (", alStr(alLen(bRaw)), " B) != Stage-3 HEX (", alStr(alLen(bHex)), " B)")
			} else {
				eChk := xatFirstErr([]any{xatCheckLddStatic(s3Raw, "Stage3 RAW"), xatCheckObjdumpElf(s3Raw, "Stage3 RAW")})
				if (!(eChk == nil)) {
					return eChk
				} else {
					bijLp := xatPathJoin(parentDir, "en_lisp_bijection.aln")
					bijBin := xatPathJoin(td, "el_bij_elf")
					if (!alTruthy(xatStatExists(bijLp))) {
						ms := xatMsSince(t0)
						print(alCat("  [PASS] Phase 2 (", alStr(ms), " ms): ", "Stage-2 == Stage-3 RAW == Stage-3 HEX (", alStr(alLen(bRaw)), " B, exact byte-for-byte!), ldd=static, ", xatObjdumpNote()))
						return nil
					} else {
						ceB := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", bijLp, bijBin, "Phase2 bijection compile")
						if (!(ceB == nil)) {
							return ceB
						} else {
							okb, outb, errb := xatExecCheck(
	[]any{bijBin, "--call", "el-roundtrip-file", "--arg", allPath, "--raw"},
	"",
	"Phase2 el-roundtrip-file",
)
							if (okb == nil) {
								return outb
							} else {
								bt := xatTrim(outb)
								if (!(alTruthy(xatStartswith(bt, "OK ")) &&
									alTruthy(xatContains(bt, "parens=0")) &&
									alTruthy(xatContains(bt, "exact=true")))) {
									return alCat("Phase 2 bijection failed: ", bt)
								} else {
									ms := xatMsSince(t0)
									print(alCat("  [PASS] Phase 2 (", alStr(ms), " ms): ", "Stage-2 == Stage-3 RAW == Stage-3 HEX (", alStr(alLen(bRaw)), " B, exact byte-for-byte!), ldd=static, ", xatObjdumpNote(), ", ", "bijection=", bt))
									return nil
								}
							}
						}
					}
				}
			}
		}
	}
}

// Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote.
func xatJsonUnescLoop(s any, idx any, n any, acc any) any {
	if (idx >= n) {
		return stringJoin(reverse(acc), "")
	} else {
		cc := alAt(s, idx)
		if (cc == 34) {
			return stringJoin(reverse(acc), "")
		} else if ((cc == 92) && (alWrap((idx + 1)) < n)) {
			nc := alAt(s, alWrap((idx + 1)))
			rep := func() any {
				if (nc == 110) {
					return "\n"
				} else if (nc == 116) {
					return "\t"
				} else if (nc == 114) {
					return "\r"
				} else if (nc == 34) {
					return "\""
				} else if (nc == 92) {
					return "\\"
				} else {
					return alSub(s, alWrap((idx + 1)), alWrap((idx + 2)))
				}
			}()
			return xatJsonUnescLoop(s, alWrap((idx + 2)), n, alCons(rep, acc))
		} else {
			return xatJsonUnescLoop(s, alWrap((idx + 1)), n, alCons(alSub(s, idx, alWrap((idx + 1))), acc))
		}
	}
}

// Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload.
// !caps: !fs-ro
func xatExtractH2Prose(jsonPath any) any {
	raw := readFile(jsonPath)
	pId := stringFind(raw, "H2_stroop_rpn_cipher", 0)
	if (pId < 0) {
		return nil
	} else {
		pPr := stringFind(raw, "\"prose\"", pId)
		if (pPr < 0) {
			return nil
		} else {
			pCol := stringFind(raw, ":", alWrap((pPr + 7)))
			if (pCol < 0) {
				return nil
			} else {
				pQ := stringFind(raw, "\"", alWrap((pCol + 1)))
				if (pQ < 0) {
					return nil
				} else {
					return xatJsonUnescLoop(raw, alWrap((pQ + 1)), alLen(raw), nil)
				}
			}
		}
	}
}

// Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present).
// !caps: (!io !fs !exec)
func xatRunPhase3(cfg any, td any, parityExp any) any {
	t0 := sysTimeNs()
	dir := alGet(cfg, "dir")
	parentDir := xatDirname(dir)
	comp := alGet(cfg, "compiler")
	v2Lp := xatPathJoin(parentDir, "self_hosted_v2.aln")
	compEn := xatPathJoin(parentDir, "composer.en")
	if (!(alTruthy(xatStatExists(v2Lp)) && alTruthy(xatStatExists(compEn)))) {
		parLp := xatPathJoin(td, "parity.aln")
		okPj, outPj, errPj := xatExecCheck(
	[]any{comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", parLp, "--call", "run-all-parity"},
	"",
	"Phase3 JIT parity 64KB",
)
		if (okPj == nil) {
			return outPj
		} else if (!(alEqual(xatRstripNl(outPj), parityExp))) {
			return "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!"
		} else if (!(alTruthy(xatContains(errPj, "GC_COLLECTIONS=")))) {
			return "Phase 3 W^X JIT parity missing GC_COLLECTIONS"
		} else {
			ms := xatMsSince(t0)
			print(alCat("  [PASS] Phase 3 (", alStr(ms), " ms): ", "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)"))
			return nil
		}
	} else {
		v2Bin := xatPathJoin(td, "v2_elf")
		ceV2 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", v2Lp, v2Bin, "Phase3 v2 compile")
		if (!(ceV2 == nil)) {
			return ceV2
		} else {
			okVa, outVa, errVa := xatExecCheck(
	[]any{v2Bin, "--call", "parse-english", "--file-arg", compEn, "--format-program"},
	"",
	"Phase3 v2 AOT",
)
			if (okVa == nil) {
				return outVa
			} else {
				okVj, outVj, errVj := xatExecCheck(
	[]any{
		comp,
		"--jit-aln",
		v2Lp,
		"--call",
		"parse-english",
		"--file-arg",
		compEn,
		"--format-program",
	},
	"",
	"Phase3 v2 JIT",
)
				if (okVj == nil) {
					return outVj
				} else if ((alLen(outVa) < 1000) || (!(alEqual(outVa, outVj)))) {
					return alCat("Phase 3 self_hosted_v2 AOT!=JIT (", alStr(alLen(outVa)), " vs ", alStr(alLen(outVj)), ")")
				} else {
					clLp := xatPathJoin(parentDir, "cipher_lang.aln")
					clBin := xatPathJoin(td, "cipher_elf")
					hcJson := xatPathJoin(
						xatPathJoin(xatPathJoin(parentDir, "llm_mysteries"), "hard_tier"),
						"hard_cases.json",
					)
					h2Prose := func() any { if alTruthy(xatStatExists(hcJson)) { return xatExtractH2Prose(hcJson) }; return nil }()
					h2File := xatPathJoin(td, "h2_story.en")
					if (h2Prose == nil) {
						return "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json"
					} else {
						writeFile(h2File, h2Prose)
						ceCl := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", clLp, clBin, "Phase3 cipher_lang compile")
						if (!(ceCl == nil)) {
							return ceCl
						} else {
							okCa, outCa, errCa := xatExecCheck(
	[]any{clBin, "--call", "cl-solve-story", "--file-arg", h2File},
	"",
	"Phase3 cipher_lang AOT",
)
							if (okCa == nil) {
								return outCa
							} else {
								okCj, outCj, errCj := xatExecCheck(
	[]any{comp, "--jit-aln", clLp, "--call", "cl-solve-story", "--file-arg", h2File},
	"",
	"Phase3 cipher_lang JIT",
)
								if (okCj == nil) {
									return outCj
								} else if (!(alEqual(outCa, outCj))) {
									return "Phase 3 cipher_lang AOT != W^X JIT!"
								} else if ((!(alTruthy(xatContains(outCa, "760")))) || (!(alTruthy(xatContains(outCa, "1350"))))) {
									return alCat("Phase 3 cipher_lang H2 missing 760/1350: ", xatTrunc(outCa, 200))
								} else {
									parLp := xatPathJoin(td, "parity.aln")
									okPj, outPj, errPj := xatExecCheck(
	[]any{comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", parLp, "--call", "run-all-parity"},
	"",
	"Phase3 JIT parity 64KB",
)
									if (okPj == nil) {
										return outPj
									} else if (!(alEqual(xatRstripNl(outPj), parityExp))) {
										return "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!"
									} else if (!(alTruthy(xatContains(errPj, "GC_COLLECTIONS=")))) {
										return "Phase 3 W^X JIT parity missing GC_COLLECTIONS"
									} else {
										ms := xatMsSince(t0)
										print(alCat("  [PASS] Phase 3 (", alStr(ms), " ms): ", "self_hosted_v2(composer.en) AOT==JIT (", alStr(alLen(outVa)), " B), ", "cipher_lang(H2) AOT==JIT (760/1350), ", "W^X JIT parity(64KB GC)==EXACT"))
										return nil
									}
								}
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality.
func xatP3CodegenSrc() any {
	args130 := xatGenPrefixedLoop("a", 0, 130, nil)
	vals130 := xatGenRangeLoop(1, 130, nil)
	return stringJoin(
		[]any{
			"(defun inl-cmp (x) (and (>= x 10) (<= x 20)))",
			"(defun inl-add1 (x) (+ x 1))",
			alCat("(defun sum130 (", args130, ") (+ a0 a69 a70 a110 a129))"),
			"(defun test-p3-codegen ()",
			"  (let* ((a 1152921504606846975)",
			"         (b (- 0 1152921504606846976))",
			"         (ov1 (+ a 1)) (ov2 (- b 1)) (ov3 (* a 2)) (ov4 (* a a))",
			"         (c (char-code \"A\")) (l (string-length \"hello world 1234567890\"))",
			"         (sh1 (let ((x 15)) (let ((x ov1)) (list (> x 10) (< x 20) (inl-cmp x) (+ x 1) (* x 2) (/ x 3) (mod x 3)))))",
			"         (sh2 (let* ((x 15) (x ov1)) (list (> x 10) (= x ov1) (+ x 0) (* x 1))))",
			"         (sh3 (list (inl-cmp 15) (inl-cmp 5) (inl-cmp ov1) (inl-add1 a) (inl-add1 41)))",
			"         (s65 \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdefX\")",
			"         (s65b (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"X\"))",
			"         (s65d (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"Y\"))",
			alCat("         (r130 (sum130 ", vals130, ")))"),
			"    (list ov1 ov2 ov3 ov4 (/ l 3) (mod l 3) (/ c 4) (mod c 4) sh1 sh2 sh3 (equal s65 s65b) (equal s65 s65d) r130)))",
		},
		"\n",
	)
}

// Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping.
func xatP3GcSrc() any {
	return stringJoin(
		[]any{
			"(defun make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons n acc))))",
			"(defun test-wb-loop (i n prev getter ok)",
			"  (if (>= i n)",
			"    (list ok (car prev) (cadr prev))",
			"    (let* ((fresh (list i (string-append \"v-\" (number-to-string i))))",
			"           (chk (funcall getter)))",
			"      (make-junk 60 nil)",
			"      (let ((ok1 (and ok (and (= (car chk) 0) (equal (cadr chk) \"init\")))))",
			"        (test-wb-loop (+ i 1) n fresh getter ok1)))))",
			"(defun test-wb ()",
			"  (let* ((box (list 0 \"init\"))",
			"         (getter (lambda () box)))",
			"    (make-junk 4000 nil)",
			"    (test-wb-loop 0 1500 box getter t)))",
			"(defun test-large-loop (i s)",
			"  (if (< i 20) (test-large-loop (+ i 1) (string-append s s)) s))",
			"(defun test-large ()",
			"  (let ((s (test-large-loop 0 \"abcdef\")))",
			"    (list (string-length s) (substring s 0 6) (substring s 6291450 6291456))))",
			"(defun test-weak-live (i n acc)",
			"  (if (< i n)",
			"    (test-weak-live (+ i 1) n (cons (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string i))) acc))",
			"    acc))",
			"(defun test-weak-churn (j n)",
			"  (if (< j n)",
			"    (progn (string-to-symbol (string-append \"ephemeral-sym-\" (number-to-string j))) (test-weak-churn (+ j 1) n))",
			"    nil))",
			"(defun test-weak-chk (cur k ok)",
			"  (if (pairp cur)",
			"    (let* ((sym (car cur))",
			"           (again (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string k))))",
			"           (ok1 (and ok (and (symbolp sym) (and (eq sym again) (equal (symbol-to-string sym) (string-append \"live-sym-\" (number-to-string k))))))))",
			"      (test-weak-chk (cdr cur) (- k 1) ok1))",
			"    ok))",
			"(defun test-weak ()",
			"  (let ((live (test-weak-live 0 10 nil)))",
			"    (test-weak-churn 0 30000)",
			"    (let ((ok (test-weak-chk live 9 t)))",
			"      (list ok (eq (string-to-symbol \"ephemeral-sym-7\") (string-to-symbol \"EPHEMERAL-SYM-7\")) (eq 'imm (string-to-symbol \"IMM\"))))))",
		},
		"\n",
	)
}

// Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps.
func xatP3BtSrc() any {
	return stringJoin(
		[]any{
			"(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))",
			"(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))",
			"(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))",
			"(defun bt-outer (x) (car (bt-middle 0 x 0 0)))",
			"(defun bt-badcar (x) (cons 1 (car x)))",
		},
		"\n",
	)
}

// Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle.
// !caps: (!fs !exec)
func xatRunPhase4Part1(comp any, evalBin any, td any) any {
	cgLp := xatPathJoin(td, "p3_codegen.aln")
	cgBin := xatPathJoin(td, "p3_codegen_elf")
	expCg := "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)"
	writeFile(cgLp, xatP3CodegenSrc())
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", cgLp, cgBin, "Phase4 p3_codegen")
	if (!(ce == nil)) {
		return ce
	} else {
		ok, out, err := xatExecCheck([]any{cgBin, "--call", "test-p3-codegen"}, "", "Phase4 test-p3-codegen")
		if (ok == nil) {
			return out
		} else {
			got := xatTrim(out)
			if (!(alEqual(got, expCg))) {
				return alCat("Phase4 p3_codegen mismatch:\n  GOT=", got, "\n  EXP=", expCg)
			} else {
				return xatOracleCheck(evalBin, cgLp, "test-p3-codegen", "()", got, "Phase4 p3_codegen")
			}
		}
	}
}

// Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC.
// !caps: (!fs !exec)
func xatRunPhase4Part2(comp any, td any) any {
	gcLp := xatPathJoin(td, "p3_gc.aln")
	gcBin := xatPathJoin(td, "p3_gc_elf")
	writeFile(gcLp, xatP3GcSrc())
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", gcLp, gcBin, "Phase4 p3_gc")
	if (!(ce == nil)) {
		return ce
	} else {
		ok1, out1, err1 := xatExecCheck(
	[]any{gcBin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"},
	"",
	"Phase4 test-wb",
)
		if ((ok1 == nil) || (!(alEqual(xatTrim(out1), "(t 1499 \"v-1499\")")))) {
			return alCat("Phase4 test-wb failed: ", out1)
		} else {
			ok2, out2, err2 := xatExecCheck(
	[]any{gcBin, "--call", "test-large", "--gc-size", "65536"},
	"",
	"Phase4 test-large",
)
			if ((ok2 == nil) || (!(alEqual(xatTrim(out2), "(6291456 \"abcdef\" \"abcdef\")")))) {
				return alCat("Phase4 test-large failed: ", out2)
			} else {
				ok3, out3, err3 := xatExecCheck(
	[]any{gcBin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"},
	"",
	"Phase4 test-weak",
)
				if ((ok3 == nil) || (!(alEqual(xatTrim(out3), "(t t t)")))) {
					return alCat("Phase4 test-weak failed: ", out3)
				} else {
					swept := xatExtractIntAfter(err3, "WEAK_SWEPT=")
					if (swept < 25000) {
						return alCat("Phase4 WEAK_SWEPT too small: ", alStr(swept))
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors.
// !caps: (!fs !exec)
func xatRunPhase4Part3(comp any, td any) any {
	btLp := xatPathJoin(td, "p3_bt.aln")
	btBin := xatPathJoin(td, "p3_bt_elf")
	req := []any{
		"LispError: kaboom 42",
		"Backtrace:",
		"  at bt-boom",
		"  at bt-inner",
		"  at bt-middle",
		"  at bt-outer",
	}
	writeFile(btLp, xatP3BtSrc())
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", btLp, btBin, "Phase4 p3_bt")
	if (!(ce == nil)) {
		return ce
	} else {
		rAot := sysExec([]any{btBin, "--call", "bt-outer", "--int-arg", "41"}, "")
		rJit := sysExec([]any{comp, "--jit-aln", btLp, "--call", "bt-outer", "--int-arg", "41"}, "")
		rBad := sysExec([]any{btBin, "--call", "bt-badcar", "--int-arg", "42"}, "")
		if (!(alHead(rAot) == 1)) {
			return alCat("Phase4 AOT bt expected rc=1 got ", alStr(alHead(rAot)))
		} else {
			ea := xatCheckAllTokens(nth(2, rAot), req)
			if (!(ea == nil)) {
				return alCat("Phase4 AOT bt: ", ea)
			} else if (!(alHead(rJit) == 1)) {
				return alCat("Phase4 JIT bt expected rc=1 got ", alStr(alHead(rJit)))
			} else {
				ej := xatCheckAllTokens(nth(2, rJit), req)
				if (!(ej == nil)) {
					return alCat("Phase4 JIT bt: ", ej)
				} else if (!((alHead(rBad) == 1) &&
					alTruthy(xatContains(nth(2, rBad), "Expected pair")) &&
					alTruthy(xatContains(nth(2, rBad), "  at bt-badcar")))) {
					return alCat("Phase4 rt_fatal badcar mismatch: ", nth(2, rBad))
				} else {
					return nil
				}
			}
		}
	}
}

// Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode.
// !caps: (!fs !exec)
func xatRunPhase4Part4(comp any, td any) any {
	m1 := xatPathJoin(td, "m1.aln")
	m2 := xatPathJoin(td, "m2.aln")
	man := xatPathJoin(td, "manifest.txt")
	replBin := xatPathJoin(td, "p3_repl_elf")
	sf := xatPathJoin(td, "script.txt")
	writeFile(
		m1,
		"(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n",
	)
	writeFile(m2, "(defun d-reply (st) (cdr st))\n")
	writeFile(man, alCat("# manifest\n", m1, "\n\n", m2, "\n"))
	okc, outc, errc := xatExecCheck(
	[]any{
		comp,
		"--call",
		"xa-compile-air-m4b-elf-packed",
		"--aln-manifest",
		man,
		"--out-elf",
		replBin,
	},
	"",
	"Phase4 manifest compile",
)
	if (okc == nil) {
		return outc
	} else {
		replIn := "hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n"
		replExp := "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n"
		okr, outr, errr := xatExecCheck(
	[]any{
		replBin,
		"--repl-init",
		"d-init",
		"--repl-step",
		"d-step",
		"--repl-reply",
		"d-reply",
		"--turn-sep",
		"===ENDTURN===",
		"--gc-size",
		"65536",
		"--gc-stats",
	},
	replIn,
	"Phase4 --repl-*",
)
		if (okr == nil) {
			return outr
		} else if (!(alEqual(outr, replExp))) {
			return alCat("Phase4 --repl-* output mismatch:\nGOT=", outr, "\nEXP=", replExp)
		} else {
			writeFile(sf, "# skip\nalpha\nexit\nbeta\n")
			oks, outs, errs := xatExecCheck(
	[]any{
		replBin,
		"--repl-init",
		"d-init",
		"--repl-step",
		"d-step",
		"--repl-reply",
		"d-reply",
		"--script-file",
		sf,
		"--raw",
	},
	"",
	"Phase4 --script-file",
)
			if (oks == nil) {
				return outs
			} else if (!(alEqual(outs, "t1:alpha\n"))) {
				return alCat("Phase4 --script-file mismatch: ", outs)
			} else {
				return nil
			}
		}
	}
}

// Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
// read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
// Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
func xatP4gSrc() any {
	return stringJoin(
		[]any{
			"(def so-deep (n) (if (= n 0) 0 (+ 1 (so-deep (- n 1)))))",
			"(def so-ok () (so-deep 1000))",
			"(def so-run () (so-deep 100000000))",
			"(def so-worker (parent) !actors (send parent (so-deep 100000000)))",
			"(def so-actor () !actors (let ((p (spawn so-worker (list (self))))) (progn (monitor p) (recv-timeout 30000))))",
			"(def so-mk (n acc) (if (= n 0) acc (so-mk (- n 1) (list acc))))",
			"(def so-send () !actors (progn (send (self) (so-mk 3000000 nil)) 1))",
			"(def so-pool () !actors (pmap (lambda (i) (so-deep 100000000)) (list 1 2)))",
			"(def rf-len (p) !fs-ro (len (read-file p)))",
			"(def mm-len (p) !fs-ro (len (mmap-file p)))",
			"(def rf-proc (p) !fs-ro (if (> (len (read-file p)) 100) \"proc-ok\" \"proc-bad\"))",
			"(def mm-proc (p) !fs-ro (if (> (len (mmap-file p)) 100) \"proc-ok\" \"proc-bad\"))",
			"(def tr-id (s) s)",
			"(def tr-cases ()",
			"  (list (tr-id (bytes-u32 1118421825)) (tr-id (bytes-u32 1111589602)) (tr-id (bytes-u32 1111589056))",
			"        (tr-id (bytes-u32 1098948845)) (tr-id (bytes-u32 1128415733)) (tr-id (bytes-u32 1128415743))",
			"        (tr-id (bytes-u32 1101824738)) (tr-id (bytes-u32 1128415489)) (tr-id (bytes-u32 2157486064))))",
		},
		"\n",
	)
}

// Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens.
// !caps: !exec
func xatP4gRun(argv any, stdinStr any, wantRc any, toks any, label any) any {
	res := sysExec(
		append(
			[]any{
				"/bin/sh",
				"-c",
				"if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi",
				"sh",
			},
			argv,
		),
		stdinStr,
	)
	rc := alHead(res)
	out := alHead(alTail(res))
	err := nth(2, res)
	if (!(rc == wantRc)) {
		return alCat(label, " expected rc=", alStr(wantRc), " got ", alStr(rc), " stdout=", xatTrunc(out, 120), " stderr=", xatTrunc(err, 200))
	} else {
		miss := xatCheckAllTokens(alCat(out, err), toks)
		if (miss == nil) {
			return nil
		} else {
			return alCat(label, " ", miss, " in: ", xatTrunc(alCat(out, err), 240))
		}
	}
}

// Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors and pool workers, and
// that the message codec rejects a 3M-deep message cleanly (rc 1, `Unserializable message value`: 256-level depth cap).
// !caps: !exec
func xatP4gStack(comp any, bin1 any, bin2 any, lp any) any {
	return xatFirstErr(
		[]any{
			xatP4gRun([]any{bin1, "--call", "so-ok"}, "", 0, []any{"1000"}, "Phase4 stack ok"),
			xatP4gRun(
				[]any{bin1, "--call", "so-run"},
				"",
				1,
				[]any{"LispError: Stack overflow", "Backtrace:", "  at so-deep"},
				"Phase4 stack overflow -O1",
			),
			xatP4gRun(
				[]any{bin2, "--call", "so-run"},
				"",
				1,
				[]any{"LispError: Stack overflow", "  at so-deep"},
				"Phase4 stack overflow -O2",
			),
			xatP4gRun(
				[]any{bin1, "--gc-size", "65536", "--call", "so-run"},
				"",
				1,
				[]any{"LispError: Stack overflow"},
				"Phase4 stack overflow GC64K",
			),
			xatP4gRun(
				[]any{comp, "--jit-aln", lp, "--call", "so-run"},
				"",
				1,
				[]any{"LispError: Stack overflow", "  at so-deep"},
				"Phase4 stack overflow JIT",
			),
			xatP4gRun(
				[]any{bin1, "--call", "so-actor"},
				"",
				0,
				[]any{"down"},
				"Phase4 stack overflow actor thread (actor dies alone, monitor gets down)",
			),
			xatP4gRun(
				[]any{bin1, "--call", "so-pool"},
				"",
				1,
				[]any{"LispError: Stack overflow"},
				"Phase4 stack overflow pool thread",
			),
			xatP4gRun(
				[]any{bin1, "--call", "so-send"},
				"",
				1,
				[]any{"LispError: Unserializable message value"},
				"Phase4 deep message codec",
			),
			xatP4gRun(
				[]any{comp, "--jit-aln", lp, "--call", "so-send"},
				"",
				1,
				[]any{"LispError: Unserializable message value"},
				"Phase4 deep message codec JIT",
			),
		},
	)
}

// Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values).
// !caps: !exec
func xatP4gFlags(bin any) any {
	return xatFirstErr(
		[]any{
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--gc-size", "65536"},
				"",
				0,
				[]any{"1000"},
				"Phase4 flags --gc-size 65536",
			),
			xatP4gRun(
				[]any{bin, "--gc-size", "0", "--call", "so-ok"},
				"",
				0,
				[]any{"1000"},
				"Phase4 flags --gc-size 0",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--bench", "2"},
				"",
				0,
				[]any{"BENCH_MS"},
				"Phase4 flags --bench 2",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--", "--bogus", "x"},
				"",
				0,
				[]any{"1000"},
				"Phase4 flags user args after --",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--gc-size", "abc"},
				"",
				2,
				[]any{"invalid value 'abc' for '--gc-size'"},
				"Phase4 flags --gc-size abc",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--gc-size", "-1"},
				"",
				2,
				[]any{"invalid value '-1'"},
				"Phase4 flags --gc-size -1",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--gc-size", "1e9"},
				"",
				2,
				[]any{"invalid value '1e9'"},
				"Phase4 flags --gc-size 1e9",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--gc-size", ""},
				"",
				2,
				[]any{"invalid value ''"},
				"Phase4 flags --gc-size empty",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--gc-size", "99999999999999999999"},
				"",
				2,
				[]any{"invalid value"},
				"Phase4 flags --gc-size overflow",
			),
			xatP4gRun(
				[]any{bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"},
				"",
				2,
				[]any{"invalid value"},
				"Phase4 flags --gc-size u64max no wrap",
			),
			xatP4gRun(
				[]any{bin, "--gc-size", "9999999999999999999", "--call", "so-ok"},
				"",
				2,
				[]any{"invalid value"},
				"Phase4 flags --gc-size 19-digit no mmap crash",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--gc-size"},
				"",
				2,
				[]any{"missing value for '--gc-size'"},
				"Phase4 flags --gc-size missing",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--bench", "x"},
				"",
				2,
				[]any{"invalid value 'x' for '--bench'"},
				"Phase4 flags --bench bad",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--bench"},
				"",
				2,
				[]any{"missing value for '--bench'"},
				"Phase4 flags --bench missing",
			),
			xatP4gRun(
				[]any{bin, "--call"},
				"",
				2,
				[]any{"missing value for '--call'"},
				"Phase4 flags --call missing",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--args"},
				"",
				2,
				[]any{"missing value for '--args'"},
				"Phase4 flags --args missing",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "--bogus"},
				"",
				2,
				[]any{"unknown option '--bogus'", "usage:"},
				"Phase4 flags unknown option",
			),
			xatP4gRun(
				[]any{bin, "--call", "so-ok", "stray"},
				"",
				2,
				[]any{"unknown option 'stray'"},
				"Phase4 flags stray argument",
			),
		},
	)
}

// Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories.
// !caps: (!fs !exec)
func xatP4gFiles(bin any, td any) any {
	reg := xatPathJoin(td, "p4g_reg.txt")
	emp := xatPathJoin(td, "p4g_empty.txt")
	writeFile(reg, "hello")
	writeFile(emp, "")
	return xatFirstErr(
		[]any{
			xatP4gRun(
				[]any{bin, "--call", "rf-len", "--args", alCat("(\"", reg, "\")")},
				"",
				0,
				[]any{"5"},
				"Phase4 read-file regular",
			),
			xatP4gRun(
				[]any{bin, "--call", "rf-len", "--args", alCat("(\"", emp, "\")")},
				"",
				0,
				[]any{"0"},
				"Phase4 read-file empty regular",
			),
			xatP4gRun(
				[]any{bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"},
				"hello\nworld",
				0,
				[]any{"11"},
				"Phase4 read-file pipe /dev/stdin",
			),
			xatP4gRun(
				[]any{bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"},
				"",
				0,
				[]any{"0"},
				"Phase4 read-file empty pipe",
			),
			xatP4gRun(
				[]any{bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"},
				"",
				0,
				[]any{"proc-ok"},
				"Phase4 read-file /proc size 0",
			),
			xatP4gRun(
				[]any{bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"},
				"",
				1,
				[]any{"67108864-byte limit"},
				"Phase4 read-file /dev/zero capped",
			),
			xatP4gRun(
				[]any{bin, "--call", "rf-len", "--args", alCat("(\"", td, "\")")},
				"",
				1,
				[]any{"File I/O error"},
				"Phase4 read-file directory",
			),
			xatP4gRun(
				[]any{bin, "--call", "mm-len", "--args", alCat("(\"", reg, "\")")},
				"",
				0,
				[]any{"5"},
				"Phase4 mmap-file regular",
			),
			xatP4gRun(
				[]any{bin, "--call", "mm-len", "--args", alCat("(\"", emp, "\")")},
				"",
				0,
				[]any{"0"},
				"Phase4 mmap-file empty regular",
			),
			xatP4gRun(
				[]any{bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"},
				"",
				0,
				[]any{"proc-ok"},
				"Phase4 mmap-file /proc falls back to read",
			),
			xatP4gRun(
				[]any{bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"},
				"",
				1,
				[]any{"mmap-file: not a regular file"},
				"Phase4 mmap-file /dev/zero rejected",
			),
			xatP4gRun(
				[]any{bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"},
				"abc",
				1,
				[]any{"mmap-file: not a regular file"},
				"Phase4 mmap-file pipe rejected",
			),
			xatP4gRun(
				[]any{bin, "--call", "mm-len", "--args", alCat("(\"", td, "\")")},
				"",
				1,
				[]any{"mmap-file: not a regular file"},
				"Phase4 mmap-file directory rejected",
			),
		},
	)
}

// Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`.
// !caps: (!fs !exec)
func xatP4gTrace(cliBin any, comp any, lp any, td any) any {
	expP := xatPathJoin(td, "p4g_tr_exp.aln")
	fnP := xatPathJoin(td, "p4g_tr_fn.aln")
	badFn := alCat("f", alSub(bytesU32(255), 0, 1))
	_w1 := writeFile(expP, "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n")
	_w2 := writeFile(fnP, alCat("(def ", badFn, " () 7)\n(def tr-run () (", badFn, "))\n"))
	res := sysExec(
		[]any{cliBin, "--compiler", comp, "--file", lp, "--trace", "tr-id", "--run", "tr-cases"},
		"",
	)
	err := nth(2, res)
	if (!(alHead(res) == 0)) {
		return alCat("Phase4 --trace JSON run failed rc=", alStr(alHead(res)), " ", xatTrunc(err, 200))
	} else {
		miss := xatCheckAllTokens(
			err,
			[]any{
				"TRACE {\"fn\":\"tr-id\"",
				"\\u00e2\\u0082AB",
				"\\u00c0\\u0080AB",
				"\\u00ed\\u00a0\\u0080A",
				"\\u00f5ABC",
				"\\u00ffABC",
				"\\u0001ABC",
				bytesU32(1118421825),
				bytesU32(1101824738),
				bytesU32(2157486064),
			},
		)
		if (!(miss == nil)) {
			return alCat("Phase4 --trace JSON ", miss, " in: ", xatTrunc(err, 300))
		} else if (alTruthy(xatContains(err, bytesU32(1128415743))) ||
			alTruthy(xatContains(err, bytesU32(1111589602))) ||
			alTruthy(xatContains(err, bytesU32(1111589056))) ||
			alTruthy(xatContains(err, bytesU32(1098948845))) ||
			alTruthy(xatContains(err, bytesU32(1128415733)))) {
			return "Phase4 --trace JSON leaked raw invalid UTF-8 bytes"
		} else {
			return xatFirstErr(
				[]any{
					xatP4gRun(
						[]any{
							cliBin,
							"--compiler",
							comp,
							"--file",
							expP,
							"--trace",
							"tr-exp",
							"--run",
							"tr-exp",
							"--args",
							"(41)",
						},
						"",
						0,
						[]any{"42", "TRACE {\"fn\":\"tr-exp\""},
						"Phase4 --trace + (export)",
					),
					xatP4gRun(
						[]any{
							cliBin,
							"--compiler",
							comp,
							"--file",
							expP,
							"--shake",
							"--trace",
							"tr-exp",
							"--run",
							"tr-exp",
							"--args",
							"(41)",
						},
						"",
						0,
						[]any{"42", "TRACE {\"fn\":\"tr-exp\""},
						"Phase4 --trace + --shake",
					),
					func() any {
						rfn := sysExec([]any{cliBin, "--compiler", comp, "--file", fnP, "--trace", "*", "--run", "tr-run"}, "")
						if (!(alHead(rfn) == 0)) {
							return alCat("Phase4 --trace invalid-UTF8 fn name failed rc=", alStr(alHead(rfn)), " ", xatTrunc(nth(2, rfn), 200))
						} else if ((!(alTruthy(xatContains(nth(2, rfn), "TRACE {\"fn\":\"f\\u00ff\"")))) ||
							alTruthy(xatContains(nth(2, rfn), badFn))) {
							return alCat("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: ", xatTrunc(nth(2, rfn), 200))
						} else {
							return nil
						}
					}(),
				},
			)
		}
	}
}

// Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks.
// !caps: (!fs !exec)
func xatRunPhase4Part5(cliBin any, comp any, td any) any {
	lp := xatPathJoin(td, "p4g_guards.aln")
	b1 := xatPathJoin(td, "p4g_o1")
	b2 := xatPathJoin(td, "p4g_o2")
	writeFile(lp, xatP4gSrc())
	c1 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "Phase4 guards -O1")
	if (!(c1 == nil)) {
		return c1
	} else {
		c2 := xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "Phase4 guards -O2")
		if (!(c2 == nil)) {
			return c2
		} else {
			return xatFirstErr(
				[]any{
					xatP4gStack(comp, b1, b2, lp),
					xatP4gFlags(b1),
					xatP4gFiles(b1, td),
					xatP4gTrace(cliBin, comp, lp, td),
				},
			)
		}
	}
}

// Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts.
// !caps: (!io !fs !exec)
func xatRunPhase4(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	e := xatFirstErr(
		[]any{
			xatRunPhase4Part1(comp, evalBin, td),
			xatRunPhase4Part2(comp, td),
			xatRunPhase4Part3(comp, td),
			xatRunPhase4Part4(comp, td),
			xatRunPhase4Part5(alGet(cfg, "cli"), comp, td),
		},
	)
	if (!(e == nil)) {
		return e
	} else {
		ms := xatMsSince(t0)
		print(alCat("  [PASS] Phase 4 (", alStr(ms), " ms): ", "Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, ", "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK"))
		return nil
	}
}

// Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops.
func xatP5DialectSrc(bytesOut any) any {
	return stringJoin(
		[]any{
			"(defun p5-vec (v)",
			"  (let* ((a #(10 20 30)) (b (vec 1 2 3 4)) (c (vec-set b 2 99)) (d (vec-set c -1 77))",
			"         (e '#(foo #(1 \"bar\") (x y))))",
			"    (list (vecp a) (vecp #()) (vecp '(1)) (vec-len a) (length b) (elt b 2)",
			"          (vec-ref a -1) (vec-ref b 2) (vec-ref c 2) (vec-ref d 3)",
			"          (equal a v) (equal b c) (format-sexp e) (format-sexp (list a #())))))",
			"(defun p5-ret2 (a b) (values (fx+ a b) (fx- a b)))",
			"(defun p5-ret8 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6) (fx+ x 7)))",
			"(defun p5-mv-tco (n a b) (if (fx= n 0) (values a b (fx+ a b)) (p5-mv-tco (fx- n 1) b (fx+ a b))))",
			"(defun p5-mv-catch (k) (catch-return (progn (if (fx= k 1) (return-val (values 11 22 33)) nil) (values 44 55 66))))",
			"(defun p5-prod6-mv (a b c d e f) (values (fx+ a b) (fx+ c d) (fx+ e f) f))",
			"(defun p5-prod6-one (a b c d e f) (fx+ (fx+ a b) (fx+ (fx+ c d) (fx+ e (fx* f 100)))))",
			"(defun p5-prod8-mv (a b c d e f g h) (values (fx+ a f) (fx+ g h) f h))",
			"(defun p5-mv ()",
			"  (list",
			"    (mv-let (a b c) (p5-ret2 10 3) (list a b c))",
			"    (mv-let (a b) (values) (list a b))",
			"    (mv-let (a b) (let ((x (p5-ret2 10 3))) 99) (list a b))",
			"    (mv-let (v0 v1 v2 v3 v4 v5 v6 v7 v8) (p5-ret8 10) (list v0 v1 v2 v3 v4 v5 v6 v7 v8))",
			"    (mv-let (x y z) (p5-mv-tco 8 1 2) (list x y z))",
			"    (mv-let (x y z) (p5-mv-catch 1) (list x y z))",
			"    (mv-let (x y z) (p5-mv-catch 0) (list x y z))",
			"    (let ((f (lambda (u) (values (fx* u 2) (fx* u 3)))))",
			"      (mv-let (p q) (funcall f 7) (mv-let (r s) (apply f '(9)) (list p q r s))))",
			"    (mv-let (x y z w) (p5-prod6-mv 1 2 3 4 5 99) (list x y z w))",
			"    (mv-let (x y) (p5-prod6-one 1 2 3 4 5 7) (list x y))",
			"    (mv-let (p q r s) (p5-prod8-mv 10 20 30 40 50 60 70 80) (list p q r s))))",
			"(defun p5-fx (a b)",
			"  (list (fx+ a b) (fx- a b) (fx- a) (fx* a b) (fx/ a b) (fxmod a b)",
			"        (fxand a b) (fxor a b) (fxxor a b) (fxshl a 3) (fxshr a 2)",
			"        (fxshl a (fxand b 7)) (fxshr a (fxand b 7))",
			"        (if (fx< a b) 1 0) (if (fx<= a b) 1 0) (if (fx= a b) 1 0)",
			"        (funcall fx- a) (funcall fx- a b) (funcall fx/ a b) (funcall fxmod a b)))",
			"(defun p5-case-i (k) (case k ((-2 -1) \"neg\") (0 \"z\") (1 \"one\") (3 \"three\") (5 \"five\") (else \"other\")))",
			"(defun p5-case-s (s) (case s ((a b) 1) (\"hi\" 2) (t 9)))",
			"(defun p5-case () (list (p5-case-i -2) (p5-case-i 0) (p5-case-i 2) (p5-case-i 5) (p5-case-i \"x\") (p5-case-s 'b) (p5-case-s \"hi\") (p5-case-s 'z)))",
			"(defun p5-map-build (i n m) (if (fx>= i n) m (p5-map-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
			"(defun p5-map-build-rev (i m) (if (fx< i 0) m (p5-map-build-rev (fx- i 1) (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
			"(defun p5-map (n)",
			"  (let* ((m0 (make-map)) (m1 (p5-map-build 0 n m0)) (m1r (p5-map-build-rev (fx- n 1) m0))",
			"         (m2 (map-put (map-put (map-put (map-del m1 \"k0\") \"nil-v\" nil) #(1 2) 888) '(p q) 999))",
			"         (m3 (map-put m0 m1 \"nested-ok\")))",
			"    (list (mapp m0) (mapp '(1)) (map-len m0) (map-len m1) (map-len m2)",
			"          (equal m1 m1r) (equal m1 m2)",
			"          (map-has m1 \"k0\") (map-has m2 \"k0\") (map-has m2 \"nil-v\") (map-get m2 \"nil-v\")",
			"          (map-get m2 \"k1\") (map-get m2 #(1 2)) (map-get m2 '(p q)) (map-get m3 m1r)",
			"          (length (map-keys m2)) (format-sexp m0) (format-sexp m1))))",
			"(defun p5-bytes-str () !fs",
			"  (let* ((raw (bytes-concat (list (bytes-byte 65) \"bc\" (bytes-u32 0) (bytes-u64 287454020))))",
			"         (s (bytes-patch-u32 raw 3 1145258561)))",
			"    (list (string-length raw) (string-length s) (char-code-at raw 3) (char-code-at s 3)",
			"          (substring s 0 7) (char-code-at s 0) (char-code-at s -1)",
			"          (string-eq-at \"abcdefghijklmnop\" 0 \"abcdefghijkl\")",
			"          (string-find \"hello world\" \"world\" 0)",
			"          (string-find \"hello world\" \"zzz\" 0)",
			"          (string-join '(\"x\" \"yy\" \"z\") \"-\")",
			alCat("          (bytes-write-file s \"", bytesOut, "\" 493))))"),
		},
		"\n",
	)
}

// Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator.
// !caps: (!fs-ro !exec)
func xatCheckP5Calls(comp any, evalBin any, lp any, bp any, calls any) any {
	if (calls == nil) {
		return nil
	} else {
		c := alHead(calls)
		fn := alHead(c)
		astr := alHead(alTail(c))
		exp := nth(2, c)
		ok1, out1, err1 := xatExecCheck([]any{bp, "--call", fn, "--args", astr}, "", alCat("P5 AOT ", fn))
		if ((ok1 == nil) || (!(alEqual(xatTrim(out1), exp)))) {
			return alCat("Phase5 AOT ", fn, astr, " mismatch:\n  GOT=", xatTrim(out1), "\n  EXP=", exp)
		} else {
			ok2, out2, err2 := xatExecCheck(
	[]any{bp, "--gc-size", "65536", "--call", fn, "--args", astr},
	"",
	alCat("P5 GC64K ", fn),
)
			if ((ok2 == nil) || (!(alEqual(xatTrim(out2), exp)))) {
				return alCat("Phase5 GC64K ", fn, astr, " mismatch:\n  GOT=", xatTrim(out2), "\n  EXP=", exp)
			} else {
				ok3, out3, err3 := xatExecCheck(
	[]any{comp, "--jit-aln", lp, "--call", fn, "--args", astr},
	"",
	alCat("P5 JIT ", fn),
)
				if ((ok3 == nil) || (!(alEqual(xatTrim(out3), exp)))) {
					return alCat("Phase5 JIT ", fn, astr, " mismatch:\n  GOT=", xatTrim(out3), "\n  EXP=", exp)
				} else {
					oe := xatOracleCheck(evalBin, lp, fn, astr, exp, alCat("Phase5 ", fn))
					if (!(oe == nil)) {
						return oe
					} else {
						return xatCheckP5Calls(comp, evalBin, lp, bp, alTail(calls))
					}
				}
			}
		}
	}
}

// Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755.
// !caps: (!fs !exec)
func xatRunPhase5Dialect(comp any, evalBin any, td any) any {
	bytesOut := xatPathJoin(td, "p5_bytes_out.bin")
	lp := xatPathJoin(td, "p5_dialect.aln")
	bp := xatPathJoin(td, "p5_dialect_elf")
	writeFile(lp, xatP5DialectSrc(bytesOut))
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase5 dialect")
	if (!(ce == nil)) {
		return ce
	} else {
		errCalls := xatCheckP5Calls(
			comp,
			evalBin,
			lp,
			bp,
			[]any{
				[]any{
					"p5-vec",
					"(#(10 20 30))",
					"(t t nil 3 4 3 30 3 99 77 t nil \"#(foo #(1 \\\"bar\\\") (x y))\" \"(#(10 20 30) #())\")",
				},
				[]any{
					"p5-mv",
					"()",
					"((13 7 nil) (nil nil) (99 nil) (10 11 12 13 14 15 16 17 nil) (55 89 144) (11 22 33) (44 55 66) (14 21 18 27) (3 7 104 99) (715 nil) (70 150 60 80))",
				},
				[]any{"p5-fx", "(-17 5)", "(-12 -22 17 -85 -4 3 5 -17 -22 -136 -5 -544 -1 1 1 0 17 -22 -4 3)"},
				[]any{"p5-fx", "(17 -5)", "(12 22 -17 -85 -4 -3 17 -5 -22 136 4 136 2 0 0 0 -17 22 -4 -3)"},
				[]any{"p5-case", "()", "(\"neg\" \"z\" \"other\" \"five\" \"other\" 1 2 9)"},
				[]any{
					"p5-map",
					"(150)",
					"(t nil 0 150 152 t nil t nil t nil (1 1) 888 999 \"nested-ok\" 152 \"#<map:0>\" \"#<map:150>\")",
				},
				[]any{"p5-bytes-str", "()", "(15 15 0 65 \"AbcABCD\" 65 0 t 6 -1 \"x-yy-z\" t)"},
			},
		)
		if (!(errCalls == nil)) {
			return errCalls
		} else {
			st := sysStat(bytesOut)
			if ((st == nil) || (!((nth(2, st) & 511) == 493))) {
				return "Phase5 bytes-write-file mode != 0o755 (493)"
			} else {
				return nil
			}
		}
	}
}

// Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors.
// !caps: (!fs !exec)
func xatCheckPureRejects(comp any, td any, cases any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		lbl := alHead(c)
		src := alHead(alTail(c))
		tok := nth(2, c)
		lp := xatPathJoin(td, alCat("p5_bad_", lbl, ".aln"))
		bp := xatPathJoin(td, alCat("p5_bad_", lbl, "_elf"))
		writeFile(lp, src)
		res := sysExec(
			[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", lp, "--out-elf", bp},
			"",
		)
		rc := alHead(res)
		err := nth(2, res)
		if ((rc == 0) || (!(alTruthy(xatContains(err, tok))))) {
			return alCat("Phase5 pure-by-default did not reject ", lbl, " (want ", tok, "): rc=", alStr(rc), " err=", err)
		} else {
			return xatCheckPureRejects(comp, td, alTail(cases))
		}
	}
}

// Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`.
// !caps: (!fs !exec)
func xatRunPhase5Tools(comp any, td any) any {
	shLp := xatPathJoin(td, "p5_shake.aln")
	shBp := xatPathJoin(td, "p5_shake_elf")
	prBp := xatPathJoin(td, "p5_prof_elf")
	jcLp := xatPathJoin(td, "p5_jitcall.aln")
	dmLp := xatPathJoin(td, "p5_dm.aln")
	dmBp := xatPathJoin(td, "p5_dm_elf")
	writeFile(
		shLp,
		"(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n",
	)
	ce1 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", shLp, shBp, "Phase5 --shake")
	if (!(ce1 == nil)) {
		return ce1
	} else {
		ok1, out1, err1 := xatExecCheck([]any{shBp, "--call", "entry", "--args", "(100)"}, "", "Phase5 shaken entry")
		if ((ok1 == nil) || (!(alEqual(xatTrim(out1), "5050")))) {
			return alCat("Phase5 shaken entry mismatch: ", out1)
		} else {
			rDead := sysExec([]any{shBp, "--call", "dead-fn", "--args", "(1)"}, "")
			if (alHead(rDead) == 0) {
				return "Phase5 shaken dead-fn should fail!"
			} else if alTruthy(xatContains(readFile(shBp), "DEAD_SHAKEN_MARKER")) {
				return "Phase5 DEAD_SHAKEN_MARKER still in shaken binary!"
			} else {
				okp, outp, errp := xatExecCheck(
	[]any{
		comp,
		"--call",
		"xa-compile-air-m4b-elf-full-prof",
		"--aln-file-arg",
		shLp,
		"--args",
		"(\"all\" t t t nil nil nil)",
		"--out-elf",
		prBp,
	},
	"",
	"Phase5 --profile",
)
				if (okp == nil) {
					return outp
				} else {
					ok2, out2, err2 := xatExecCheck(
	[]any{prBp, "--profile", "--call", "entry", "--args", "(200)"},
	"",
	"Phase5 profile run",
)
					if ((ok2 == nil) ||
						(!(alEqual(xatTrim(out2), "20100"))) ||
						(!(alTruthy(xatContains(err2, "PROFILE_TOP:")))) ||
						(!(alTruthy(xatContains(err2, "loop-sum calls=1 "))))) {
						return alCat("Phase5 --profile mismatch out=", out2, " err=", err2)
					} else {
						writeFile(
							jcLp,
							alCat("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n", "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n"),
						)
						ok3, out3, err3 := xatExecCheck(
	[]any{comp, "--gc-size", "65536", "--jit-aln", jcLp, "--call", "run-jc"},
	"",
	"Phase5 xa-jit-call",
)
						if ((ok3 == nil) || (!(alEqual(xatTrim(out3), "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)")))) {
							return alCat("Phase5 xa-jit-call evac mismatch: ", out3)
						} else {
							writeFile(dmLp, "(defun sq (x) (fx* x x))\n")
							ok4, out4, err4 := xatExecCheck(
	[]any{comp, "--compile-daemon"},
	alCat("file\t", dmLp, "\t", dmBp, "\nquit\n"),
	"Phase5 --compile-daemon",
)
							if ((ok4 == nil) || (!(alTruthy(xatContains(out4, alCat("OK ", dmBp)))))) {
								return alCat("Phase5 --compile-daemon failed: ", out4)
							} else {
								ok5, out5, err5 := xatExecCheck([]any{dmBp, "--call", "sq", "--args", "(11)"}, "", "Phase5 daemon binary")
								if ((ok5 == nil) || (!(alEqual(xatTrim(out5), "121")))) {
									return alCat("Phase5 daemon sq(11) mismatch: ", out5)
								} else {
									return nil
								}
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy.
func xatP5ActorsSrc() any {
	return stringJoin(
		[]any{
			"(defun p5-worker-sq (parent id n) !actors (send parent (vec id (self) (map-put (map-put (make-map) 'id id) 'val (* n n)))))",
			"(defun p5-collect (k acc) !actors (if (fx<= k 0) acc (p5-collect (fx- k 1) (cons (recv) acc))))",
			"(defun p5-sum-vals (xs acc) (if (null xs) acc (p5-sum-vals (cdr xs) (+ acc (map-get (vec-ref (car xs) 2) 'val)))))",
			"(defun p5-actors () (!net !actors)",
			"  (let* ((me (self))",
			"         (p1 (spawn p5-worker-sq (list me 1 11)))",
			"         (p2 (spawn p5-worker-sq (list me 2 12)))",
			"         (p3 (spawn p5-worker-sq (list me 3 13)))",
			"         (p4 (spawn p5-worker-sq (list me 4 14)))",
			"         (res (p5-collect 4 nil))",
			"         (to0 (recv-timeout 10))",
			"         (mon-dead (progn (monitor (make-pid 0 99999)) (recv)))",
			"         (p5 (spawn (lambda (par) (progn (recv) (send par 'hi-mon))) (list me)))",
			"         (_m (monitor p5)) (_go (send p5 'go))",
			"         (mA (recv)) (mB (recv))",
			"         (got-hi (or (equal mA 'hi-mon) (equal mB 'hi-mon)))",
			"         (got-down (or (and (pairp mA) (eq (car mA) 'down) (eq (nth 2 mA) 'normal))",
			"                       (and (pairp mB) (eq (car mB) 'down) (eq (nth 2 mB) 'normal))))",
			"         (_s (send me 'queued))",
			"         (to1 (recv-timeout 50)))",
			"    (list (pidp me) (pidp p1) (pidp 42) (p5-sum-vals res 0) to0",
			"          (list (car mon-dead) (nth 2 mon-dead)) got-hi got-down to1)))",
			"(defun p5-ring-hop (next rem) !actors (if (fx<= rem 0) nil (let ((x (recv))) (send next (fx+ x 1)) (p5-ring-hop next (fx- rem 1)))))",
			"(defun p5-ring-drv (t0 k acc) !actors (if (fx<= k 0) acc (progn (send t0 acc) (p5-ring-drv t0 (fx- k 1) (recv)))))",
			"(defun p5-ring () !actors (let* ((me (self)) (p (spawn p5-ring-hop (list me 2500)))) (p5-ring-drv p 2500 0)))",
			"(defun p5-capture-list (n acc)",
			"  (if (fx<= n 0) acc (p5-capture-list (fx- n 1) (cons n acc))))",
			"(defun p5-capture-grandchild (me a holder) !actors",
			"  (recv)",
			"  (send me (list (eq a (at holder 0)) (car a) (len (p5-capture-list 12000 nil)))))",
			"(defun p5-capture-nested () !actors",
			"  (let* ((me (self)) (a (p5-capture-list 6000 nil)) (holder (vec a))",
			"         (p (spawn (lambda ()",
			"              (recv)",
			"              (send me (spawn (lambda () (p5-capture-grandchild me a holder)) nil))) nil)))",
			"    (monitor p) (send p 'go)",
			"    (let ((child (recv-timeout 2000)) (down (recv-timeout 2000)))",
			"      (if (and (eq (car child) 'ok) (pidp (cdr child)) (eq (nth 3 down) 'normal))",
			"        (progn (send (cdr child) 'go) (recv-timeout 2000))",
			"        (list child down)))))",
			"(defun p5-capture-repeat (n a holder) !actors",
			"  (if (fx<= n 0) 'capture-ok",
			"    (let* ((me (self)) (p (spawn (lambda ()",
			"              (recv) (send me (eq a (at holder 0)))) nil)))",
			"      (monitor p) (send p 'go)",
			"      (let ((same (recv-timeout 2000)) (down (recv-timeout 2000)))",
			"        (if (and (equal same '(ok . t)) (eq (nth 3 down) 'normal))",
			"          (p5-capture-repeat (fx- n 1) a holder)",
			"          (list same down))))))",
			"(defun p5-capture-decode () !actors",
			"  (let* ((me (self)) (a (p5-capture-list 1000 nil)) (holder (vec a))",
			"         (args (p5-capture-list 14000 nil)))",
			"    (spawn (lambda (xs)",
			"      (send me (list (eq a (at holder 0)) (car a) (len xs) (at xs 13999))))",
			"      (list args))",
			"    (recv-timeout 2000)))",
			"(defun p5-statm-space (s i)",
			"  (if (fx= (at s i) 32) i (p5-statm-space s (fx+ i 1))))",
			"(defun p5-vm-pages () !fs-ro",
			"  (let ((s (read-file \"/proc/self/statm\"))) (int (sub s 0 (p5-statm-space s 0)))))",
			"(defun p5-captures () (!actors !fs-ro)",
			"  (let* ((nested (p5-capture-nested)) (decoded (p5-capture-decode))",
			"         (a (p5-capture-list 4500 nil)) (holder (vec a))",
			"         (warm (p5-capture-repeat 5 a holder)) (_ (recv-timeout 20)) (before (p5-vm-pages))",
			"         (repeat (p5-capture-repeat 180 a holder)) (_ (recv-timeout 20))",
			"         (growth (fx- (p5-vm-pages) before)))",
			"    (list nested decoded warm repeat (fx< growth 4096))))",
			"(defun p5-dbl (s k) (if (fx<= k 0) s (p5-dbl (string-append s s) (fx- k 1))))",
			"(defun p5-echo-bin (par) !actors (let ((b (recv))) (send par (list (string-length b) (char-code-at b 0) (char-code-at b -1) b))))",
			"(defun p5-zerocopy () !actors",
			"  (let* ((me (self)) (big (p5-dbl \"ABCDEFGH\" 17)) (_ (send me big)) (sb (recv))",
			"         (w1 (spawn p5-echo-bin (list me))) (w2 (spawn p5-echo-bin (list me))))",
			"    (send w1 sb) (send w2 sb)",
			"    (let* ((r1 (recv)) (r2 (recv)) (b1 (nth 3 r1)) (b2 (nth 3 r2)))",
			"      (list (car r1) (cadr r1) (nth 2 r1) (eq sb b1) (eq b1 b2) (equal b1 big)))))",
		},
		"\n",
	)
}

// Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator.
// !caps: (!actors !exec)
func xatTcpN1Worker(parent any, comp any, n1Lp any) any {
	return send(parent, sysExec([]any{comp, "--jit-aln", n1Lp, "--call", "run-n1"}, ""))
}

// Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory.
// !caps: !exec
func xatCheckP5ActorCaptures(bin any) any {
	ok, out, err := xatExecCheck(
	[]any{bin, "--gc-size", "65536", "--call", "p5-captures"},
	"",
	"Phase5 closure captures",
)
	if (ok == nil) {
		return out
	} else if alEqual(xatTrim(out), "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)") {
		return nil
	} else {
		return alCat("Phase5 closure captures mismatch: ", out)
	}
}

// Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT.
// !caps: (!io !fs !exec !actors)
func xatRunPhase5ActorsTcp(comp any, evalBin any, td any) any {
	actLp := xatPathJoin(td, "p5_actors.aln")
	actBp := xatPathJoin(td, "p5_actors_elf")
	writeFile(actLp, xatP5ActorsSrc())
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", actLp, actBp, "Phase5 actors")
	if (!(ce == nil)) {
		return ce
	} else {
		eAct := alOr(
			xatCheckP5Calls(
				comp,
				evalBin,
				actLp,
				actBp,
				[]any{[]any{"p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"}},
			),
			func() any {
				return xatCheckP5ActorCaptures(actBp)
			},
		)
		if (!(eAct == nil)) {
			return eAct
		} else {
			okR, outR, errR := xatExecCheck([]any{actBp, "--gc-size", "65536", "--call", "p5-ring"}, "", "Phase5 p5-ring")
			if ((okR == nil) || (!(alEqual(xatTrim(outR), "2500")))) {
				return alCat("Phase5 p5-ring mismatch: ", outR)
			} else {
				okZ, outZ, errZ := xatExecCheck(
	[]any{actBp, "--gc-size", "65536", "--call", "p5-zerocopy"},
	"",
	"Phase5 p5-zerocopy",
)
				if ((okZ == nil) || (!(alEqual(xatTrim(outZ), "(1048576 65 72 t t t)")))) {
					return alCat("Phase5 p5-zerocopy mismatch: ", outZ)
				} else {
					base := (29500 + alMod(sysTimeNs(), 3000))
					p1S := alStr(base)
					p2S := alStr((base + 1))
					n1Lp := xatPathJoin(td, "p5_n1.aln")
					n2Lp := xatPathJoin(td, "p5_n2.aln")
					n2Bp := xatPathJoin(td, "p5_n2_elf")
					writeFile(
						n1Lp,
						alCat("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 ", p1S, ") ", "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) ", "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) ", "(ans (xa-jit-call code fn (list pay)))) ", "(node-connect 2 \"127.0.0.1\" rport) ", "(send rpid (list 'dist-ok (self) ans)) (recv))))\n"),
					)
					writeFile(
						n2Lp,
						alCat("(defun run-n2 () (!net !actors) (progn (node-listen 2 ", p2S, ") ", "(node-connect 1 \"127.0.0.1\" ", p1S, ") ", "(node-connect 1 \"127.0.0.1\" ", p1S, ") ", "(let* ((rm (make-pid 1 1)) ", "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) ", "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) ", "(send rm (list (self) ", p2S, " code \"rev\" m)) ", "(let ((ans (recv))) (send rm 'bye) ans))))\n"),
					)
					ceN2 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", n2Lp, n2Bp, "Phase5 n2")
					if (!(ceN2 == nil)) {
						return ceN2
					} else {
						me := self()
						_w := spawn(xatTcpN1Worker, []any{me, comp, n1Lp})
						early := recvTimeout(750)
						if (!(early == nil)) {
							return alCat("Phase5 TCP Node1 exited prematurely: ", formatSexp(early))
						} else {
							rN2 := sysExec([]any{n2Bp, "--call", "run-n2"}, "")
							mN1 := recvTimeout(15000)
							if (mN1 == nil) {
								return "Phase5 TCP Node1 timed out!"
							} else {
								rN1 := alTail(mN1)
								if (!(alHead(rN1) == 0)) {
									return alCat("Phase5 TCP Node1 rc=", alStr(alHead(rN1)), " err=", nth(2, rN1))
								} else if (!(alHead(rN2) == 0)) {
									return alCat("Phase5 TCP Node2 rc=", alStr(alHead(rN2)), " err=", nth(2, rN2))
								} else if (!(alEqual(xatTrim(alHead(alTail(rN2))), "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))"))) {
									return alCat("Phase5 TCP Node2 mismatch: ", alHead(alTail(rN2)))
								} else if (!(alEqual(xatTrim(alHead(alTail(rN1))), "bye"))) {
									return alCat("Phase5 TCP Node1 stdout mismatch: ", alHead(alTail(rN1)))
								} else {
									return nil
								}
							}
						}
					}
				}
			}
		}
	}
}

// Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching.
func xatSecNetHexd(n any) any {
	return alSub("0123456789ABCDEF", n, alWrap((n + 1)))
}

// Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`.
func xatSecNetHex4(n any) any {
	return alCat(xatSecNetHexd((alShr(n, 12) & 15)), xatSecNetHexd((alShr(n, 8) & 15)), xatSecNetHexd((alShr(n, 4) & 15)), xatSecNetHexd((n & 15)))
}

// Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`.
func xatSecNetSrc() any {
	return stringJoin(
		[]any{
			"(def sec-net-drain (acc) !actors",
			"  (let ((m (recv-timeout 400)))",
			"    (if (null m) (reverse acc) (sec-net-drain (cons (cdr m) acc)))))",
			"(def sec-net-loop (acc ms) !actors",
			"  (let ((m (recv-timeout ms)))",
			"    (if (null m)",
			"      (reverse acc)",
			"      (if (equal (cdr m) \"good\")",
			"        (sec-net-drain (cons (cdr m) acc))",
			"        (sec-net-loop (cons (cdr m) acc) ms)))))",
			"(def sec-net-srv (port ms) (!net !actors) (progn (node-listen 7 port) (sec-net-loop nil ms)))",
			"(def sec-net-cli (tag port) (!net !actors)",
			"  (progn (node-connect 7 \"127.0.0.1\" port) (send (make-pid 7 1) tag) (recv-timeout 300) 1))",
		},
		"\n",
	)
}

// Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`.
func xatSecNetArgv(cookie any, extra any, bin any, args any) any {
	return alCons("/usr/bin/env", alCons("-u", alCons("ALIEN_NODE_BIND", alCons(alCat("ALIEN_NODE_COOKIE=", cookie), append(extra, alCons(bin, args))))))
}

// Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back.
// !caps: (!actors !exec)
func xatSecNetSrvWorker(parent any, tag any, argv any) any {
	return send(parent, []any{tag, sysExec(argv, "")})
}

// Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout.
// !caps: (!io !exec !actors)
func xatSecNetIdleWorker(parent any, port any) any {
	t0 := sysTimeNs()
	res := sysExec(
		[]any{
			"/bin/bash",
			"-c",
			alCat("exec 3<>/dev/tcp/127.0.0.1/", alStr(port), "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?"),
		},
		"",
	)
	return send(parent, []any{alSym("idle"), []any{alHead(res), xatMsSince(t0)}})
}

// Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads.
// !caps: !exec
func xatSecNetInject(port any) any {
	return sysExec(
		[]any{
			"/bin/bash",
			"-c",
			alCat("exec 3<>/dev/tcp/127.0.0.1/", alStr(port), "; ", "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3"),
		},
		"",
	)
}

// Invoke the compiled SecNet client with a given cookie, tag, and port.
// !caps: !exec
func xatSecNetClient(bin any, cookie any, tag any, port any) any {
	return sysExec(
		xatSecNetArgv(
			cookie,
			nil,
			bin,
			[]any{"--call", "sec-net-cli", "--args", alCat("(\"", tag, "\" ", alStr(port), ")")},
		),
		"",
	)
}

// Invoke the reference evaluator's SecNet client with a given cookie, tag, and port.
// !caps: !exec
func xatSecNetEvalClient(evalBin any, lp any, cookie any, tag any, port any) any {
	return sysExec(
		xatSecNetArgv(
			cookie,
			nil,
			evalBin,
			[]any{
				"--eval-file",
				lp,
				"--call",
				"sec-net-cli",
				"--args",
				alCat("(\"", tag, "\" ", alStr(port), ")"),
			},
		),
		"",
	)
}

// Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener.
// !caps: !exec
func xatSecNetBattery(bin any, port any, ck any) any {
	_a := xatSecNetInject(port)
	_b := xatSecNetClient(bin, alCat(ck, "B"), "bad-cookie", port)
	_c := xatSecNetClient(bin, alCat(ck, "AA"), "bad-length", port)
	return true
}

// Check whether `/proc/net/tcp` text contains every expected listening socket entry.
func xatSecNetAllIn(txt any, keys any) any {
	if (keys == nil) {
		return true
	} else if alTruthy(xatContains(txt, alHead(keys))) {
		return xatSecNetAllIn(txt, alTail(keys))
	} else {
		return nil
	}
}

// Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire).
// !caps: !exec
func xatSecNetWaitListen(keys any, n any) any {
	if (n <= 0) {
		return nil
	} else {
		txt := alHead(alTail(sysExec([]any{"/bin/cat", "/proc/net/tcp"}, "")))
		if alTruthy(xatSecNetAllIn(txt, keys)) {
			return txt
		} else {
			sysExec([]any{"sleep", "0.1"}, "")
			return xatSecNetWaitListen(keys, alWrap((n - 1)))
		}
	}
}

// Check whether all required worker tags have reported back into the accumulator alist.
func xatSecNetHaveAll(needs any, acc any) any {
	if (needs == nil) {
		return true
	} else if (assoc(alHead(needs), acc) == nil) {
		return nil
	} else {
		return xatSecNetHaveAll(alTail(needs), acc)
	}
}

// Receive tagged worker results until every expected tag arrives or the 30s timeout expires.
// !caps: !actors
func xatSecNetCollect(needs any, acc any) any {
	if alTruthy(xatSecNetHaveAll(needs, acc)) {
		return acc
	} else {
		m := recvTimeout(30000)
		if (m == nil) {
			return acc
		} else {
			return xatSecNetCollect(needs, alCons(alTail(m), acc))
		}
	}
}

// Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message.
func xatSecNetSrvOk(acc any, tag any) any {
	e := assoc(tag, acc)
	if (e == nil) {
		return alCat("SecNet ", alStr(tag), " server never finished")
	} else {
		res := alHead(alTail(e))
		if (!(alHead(res) == 0)) {
			return alCat("SecNet ", alStr(tag), " server rc=", alStr(alHead(res)), " err=", xatTrunc(nth(2, res), 200))
		} else if alEqual(xatTrim(alHead(alTail(res))), "(\"good\")") {
			return nil
		} else {
			return alCat("SecNet ", alStr(tag), " delivered ", xatTrunc(alHead(alTail(res)), 200), " (expected only the authenticated message)")
		}
	}
}

// Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses.
// !caps: (!fs-ro !exec)
func xatSecNetNeg(bin any, evalBin any, lp any) any {
	arg := []any{"--call", "sec-net-srv", "--args", "(29990 100)"}
	carg := []any{"--call", "sec-net-cli", "--args", "(\"x\" 29990)"}
	return xatFirstErr(
		[]any{
			xatExpectFailTokens(
				alCons("/usr/bin/env", alCons("-u", alCons("ALIEN_NODE_COOKIE", alCons(bin, arg)))),
				[]any{"ALIEN_NODE_COOKIE"},
				"SecNet node-listen without cookie",
			),
			xatExpectFailTokens(
				xatSecNetArgv("", nil, bin, arg),
				[]any{"ALIEN_NODE_COOKIE"},
				"SecNet node-listen empty cookie",
			),
			xatExpectFailTokens(
				xatSecNetArgv("0123456789abcde", nil, bin, arg),
				[]any{"ALIEN_NODE_COOKIE"},
				"SecNet node-listen 15-byte cookie",
			),
			xatExpectFailTokens(
				alCons("/usr/bin/env", alCons("-u", alCons("ALIEN_NODE_COOKIE", alCons(bin, carg)))),
				[]any{"ALIEN_NODE_COOKIE"},
				"SecNet node-connect without cookie",
			),
			xatExpectFailTokens(
				xatSecNetArgv("short", nil, bin, carg),
				[]any{"ALIEN_NODE_COOKIE"},
				"SecNet node-connect short cookie",
			),
			xatExpectFailTokens(
				xatSecNetArgv("0123456789abcdef", []any{"ALIEN_NODE_BIND=not-an-ip"}, bin, arg),
				[]any{"ALIEN_NODE_BIND"},
				"SecNet node-listen invalid ALIEN_NODE_BIND",
			),
			func() any {
				if ((!(alEqual(evalBin, ""))) && alTruthy(xatStatExists(evalBin))) {
					return xatExpectFailTokens(
						alCons("/usr/bin/env", alCons("-u", alCons("ALIEN_NODE_COOKIE", alCons(evalBin, []any{"--eval-file", lp, "--call", "sec-net-srv", "--args", "(29990 100)"})))),
						[]any{"ALIEN_NODE_COOKIE"},
						"SecNet evaluator node-listen without cookie",
					)
				} else {
					return nil
				}
			}(),
		},
	)
}

// TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
// in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
// 23 regress 28902-28903, 5/actors 29500-32500.
// Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
// !caps: (!io !fs-ro !exec !actors)
func xatSecNetPos(bin any, evalBin any, lp any) any {
	haveEval := alAnd((!(alEqual(evalBin, ""))), func() any { return xatStatExists(evalBin) })
	base := alWrap((20000 + alMod(alShr(sysTimeNs(), 7), 4901)))
	p1 := base
	p2 := alWrap((base + 1))
	p3 := alWrap((base + 2))
	p4 := alWrap((base + 3))
	ckb := alCat("sec-net-cookie-", alStr(sysTimeNs()), "-")
	ck := alCat(ckb, "A")
	me := self()
	k1 := alCat("0100007F:", xatSecNetHex4(p1), " 00000000:0000 0A")
	k1Any := alCat("00000000:", xatSecNetHex4(p1), " 00000000:0000 0A")
	k2Any := alCat("00000000:", xatSecNetHex4(p2), " 00000000:0000 0A")
	k3 := alCat("0100007F:", xatSecNetHex4(p3), " 00000000:0000 0A")
	k4 := alCat("0100007F:", xatSecNetHex4(p4), " 00000000:0000 0A")
	_w1 := spawn(
		xatSecNetSrvWorker,
		[]any{
			me,
			alSym("w1"),
			xatSecNetArgv(
				ck,
				nil,
				bin,
				[]any{"--call", "sec-net-srv", "--args", alCat("(", alStr(p1), " 20000)")},
			),
		},
	)
	_w2 := spawn(
		xatSecNetSrvWorker,
		[]any{
			me,
			alSym("w2"),
			xatSecNetArgv(
				ck,
				[]any{"ALIEN_NODE_BIND=0.0.0.0"},
				bin,
				[]any{"--call", "sec-net-srv", "--args", alCat("(", alStr(p2), " 20000)")},
			),
		},
	)
	_w3 := spawn(
		xatSecNetSrvWorker,
		[]any{
			me,
			alSym("w3"),
			xatSecNetArgv(
				ck,
				nil,
				bin,
				[]any{"--call", "sec-net-srv", "--args", alCat("(", alStr(p3), " 20000)")},
			),
		},
	)
	_w4 := func() any {
		if alTruthy(haveEval) {
			return spawn(
				xatSecNetSrvWorker,
				[]any{
					me,
					alSym("w4"),
					xatSecNetArgv(
						ck,
						nil,
						evalBin,
						[]any{"--eval-file", lp, "--call", "sec-net-srv", "--args", alCat("(", alStr(p4), " 20000)")},
					),
				},
			)
		} else {
			return nil
		}
	}()
	tcp := xatSecNetWaitListen(
		func() any { if alTruthy(haveEval) { return []any{k1, k2Any, k3, k4} }; return []any{k1, k2Any, k3} }(),
		80,
	)
	if (tcp == nil) {
		return alCat("SecNet listeners (127.0.0.1:", alStr(p1), ", ALIEN_NODE_BIND 0.0.0.0:", alStr(p2), ", 127.0.0.1:", alStr(p3), ") not found in /proc/net/tcp")
	} else if alTruthy(xatContains(tcp, k1Any)) {
		return alCat("SecNet node-listen bound 0.0.0.0:", alStr(p1), " by default (must be loopback only)")
	} else {
		_idle := spawn(xatSecNetIdleWorker, []any{me, p3})
		_a := xatSecNetBattery(bin, p1, ckb)
		_d := xatSecNetClient(bin, ck, "good", p1)
		_e := xatSecNetClient(bin, ck, "good", p2)
		_g := func() any {
			if alTruthy(haveEval) {
				xatSecNetBattery(bin, p4, ckb)
				xatSecNetEvalClient(evalBin, lp, alCat(ckb, "B"), "bad-cookie", p4)
				return xatSecNetClient(bin, ck, "good", p4)
			} else {
				return nil
			}
		}()
		acc1 := xatSecNetCollect([]any{alSym("idle")}, nil)
		_f := func() any { if alTruthy(haveEval) { return xatSecNetEvalClient(evalBin, lp, ck, "good", p3) }; return xatSecNetClient(bin, ck, "good", p3) }()
		acc := xatSecNetCollect(
			func() any { if alTruthy(haveEval) { return []any{alSym("w1"), alSym("w2"), alSym("w3"), alSym("w4"), alSym("idle")} }; return []any{alSym("w1"), alSym("w2"), alSym("w3"), alSym("idle")} }(),
			acc1,
		)
		idle := assoc(alSym("idle"), acc)
		return xatFirstErr(
			[]any{
				xatSecNetSrvOk(acc, alSym("w1")),
				xatSecNetSrvOk(acc, alSym("w2")),
				xatSecNetSrvOk(acc, alSym("w3")),
				func() any { if alTruthy(haveEval) { return xatSecNetSrvOk(acc, alSym("w4")) }; return nil }(),
				func() any {
					if (idle == nil) {
						return "SecNet idle unauthenticated connection result missing"
					} else {
						rc := alHead(alHead(alTail(idle)))
						ms := alHead(alTail(alHead(alTail(idle))))
						if (!(rc == 1)) {
							return alCat("SecNet idle unauthenticated socket was not closed by the listener (rc=", alStr(rc), ")")
						} else if ((ms < 3500) || (ms > 7500)) {
							return alCat("SecNet handshake timeout not ~5 s: closed after ", alStr(ms), " ms")
						} else {
							return nil
						}
					}
				}(),
			},
		)
	}
}

// Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites.
// !caps: (!io !fs !exec !actors)
func xatSecNetRun(comp any, evalBin any, td any) any {
	lp := xatPathJoin(td, "sec_net.aln")
	bp := xatPathJoin(td, "sec_net_elf")
	if (!alTruthy(xatStatExists("/bin/bash"))) {
		return "SecNet needs /bin/bash (/dev/tcp raw client)"
	} else {
		writeFile(lp, xatSecNetSrc())
		ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecNet compile")
		if (!(ce == nil)) {
			return ce
		} else {
			return xatFirstErr(
				[]any{
					xatSecNetNeg(bp, evalBin, lp),
					xatSecNetPos(bp, evalBin, lp),
					xatSecNetHs(comp, bp, td),
					xatSecKatRun(comp, evalBin, td),
				},
			)
		}
	}
}

// Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture.
func xatSecKatSrc() any {
	return stringJoin(
		[]any{
			"(def hx-d (n) (substring \"0123456789abcdef\" n (+ n 1)))",
			"(def hx-loop (s i n acc)",
			"  (if (>= i n)",
			"    (bytes-concat (reverse acc))",
			"    (let ((c (char-code-at s i)))",
			"      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))",
			"(def hx (s) (hx-loop s 0 (string-length s) nil))",
			"(def rep-n (s n)",
			"  (if (<= n 0)",
			"    \"\"",
			"    (if (= n 1)",
			"      s",
			"      (let ((h (rep-n s (fxshr n 1))))",
			"        (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))",
			"(def ramp-loop (i n acc)",
			"  (if (> i n) (bytes-concat (reverse acc)) (ramp-loop (+ i 1) n (cons (bytes-byte i) acc))))",
			"(def sec-kat ()",
			"  (list",
			"    (equal (hx (sha256 \"\")) \"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\")",
			"    (equal (hx (sha256 \"abc\")) \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
			"    (equal (hx (sha256 \"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq\")) \"248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1\")",
			"    (equal (hx (sha256 \"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu\")) \"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1\")",
			"    (equal (hx (sha256 (rep-n \"a\" 1000000))) \"cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0\")",
			"    (equal (hx (hmac-sha256 (rep-n (bytes-byte 11) 20) \"Hi There\")) \"b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7\")",
			"    (equal (hx (hmac-sha256 \"Jefe\" \"what do ya want for nothing?\")) \"5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843\")",
			"    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 20) (rep-n (bytes-byte 221) 50))) \"773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe\")",
			"    (equal (hx (hmac-sha256 (ramp-loop 1 25 nil) (rep-n (bytes-byte 205) 50))) \"82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b\")",
			"    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"Test Using Larger Than Block-Size Key - Hash Key First\")) \"60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54\")",
			"    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.\")) \"9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2\")))",
			"(def lens-loop (ns acc)",
			"  (if (null ns) (reverse acc) (lens-loop (cdr ns) (cons (hx (sha256 (rep-n \"a\" (car ns)))) acc))))",
			"(def sec-kat-lens () (lens-loop '(0 1 54 55 56 57 63 64 65 119 120 127 128 129 1000 4097) nil))",
			"(def kb (k)",
			"  (let ((k2 (if (> (string-length k) 64) (sha256 k) k)))",
			"    (cat k2 (rep-n (bytes-byte 0) (- 64 (string-length k2))))))",
			"(def xorpad (kk c i acc)",
			"  (if (>= i 64)",
			"    (bytes-concat (reverse acc))",
			"    (xorpad kk c (+ i 1) (cons (bytes-byte (fxxor (char-code-at kk i) c)) acc))))",
			"(def hmac-ref (k m)",
			"  (let ((kk (kb k)))",
			"    (sha256 (cat (xorpad kk 92 0 nil) (sha256 (cat (xorpad kk 54 0 nil) m))))))",
			"(def ref-one (kl ml)",
			"  (let ((k (rep-n (bytes-byte 7) kl)) (m (rep-n \"xy\" ml)))",
			"    (equal (hmac-ref k m) (hmac-sha256 k m))))",
			"(def ref-row (kl mls acc)",
			"  (if (null mls) acc (ref-row kl (cdr mls) (cons (ref-one kl (car mls)) acc))))",
			"(def ref-all (kls mls acc)",
			"  (if (null kls) acc (ref-all (cdr kls) mls (ref-row (car kls) mls acc))))",
			"(def all-t (xs) (if (null xs) t (if (equal (car xs) t) (all-t (cdr xs)) nil)))",
			"(def sec-kat-ref-ok ()",
			"  (all-t (ref-all '(0 1 31 32 33 63 64 65 100 128 255 256) '(0 1 27 28 55 56 64 65 200) nil)))",
			"(def sec-kat-sb () !jit",
			"  (let ((r (xa-jit-sandbox '((def mk () (sha256 \"abc\"))) \"mk\" nil \"none\" 1048576 100000)))",
			"    (list (at r 0) (hx (at r 1)))))",
			"(def sec-kat-sb-fuel () !jit",
			"  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
			"                             (def mk () (let ((big (dbl \"abcdefgh\" 16))) (list (len (sha256 big)) (len (sha256 big)) (len (sha256 big)) (len (sha256 big)))))",
			"                             ) \"mk\" nil \"none\" 4194304 20000)))",
			"    (list (at r 0) (at r 1))))",
			"(def sec-kat-sb-fuel-ok () !jit",
			"  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
			"                             (def mk () (let ((big (dbl \"abcdefgh\" 4))) (list (len (sha256 big)) (len (hmac-sha256 big big)))))",
			"                             ) \"mk\" nil \"none\" 4194304 20000)))",
			"    (list (at r 0) (at r 1))))",
			"(def sec-kat-types () !try",
			"  (list (at (xa-try (lambda () (sha256 42))) 0)",
			"        (at (xa-try (lambda () (hmac-sha256 \"k\" 42))) 0)",
			"        (at (xa-try (lambda () (hmac-sha256 7 \"k\"))) 0)))",
		},
		"\n",
	)
}

// Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`.
// !caps: !exec
func xatSecKatExpectLensLoop(ns any, acc any) any {
	if (ns == nil) {
		return alCat("(", stringJoin(reverse(acc), " "), ")")
	} else {
		res := sysExec([]any{"sha256sum"}, xatSecKatRep("a", alHead(ns)))
		hex := alSub(alHead(alTail(res)), 0, 64)
		return xatSecKatExpectLensLoop(alTail(ns), alCons(alCat("\"", hex, "\""), acc))
	}
}

// Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs.
func xatSecKatRep(s any, n any) any {
	if (n <= 0) {
		return ""
	} else if (n == 1) {
		return s
	} else {
		h := xatSecKatRep(s, alShr(n, 1))
		if ((n & 1) == 1) {
			return alCat(h, h, s)
		} else {
			return alCat(h, h)
		}
	}
}

// Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity.
// !caps: (!fs-ro !exec)
func xatSecKatAll(bin any, evalBin any, lp any, comp any) any {
	allT := "(t t t t t t t t t t t)"
	return xatFirstErr(
		[]any{
			xatCallOk(bin, "sec-kat", allT, "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"),
			xatCmdCallOk(
				bin,
				"--gc-size",
				"65536",
				"sec-kat-ref-ok",
				"t",
				"SecKat hmac vs Lisp reference GC64K",
			),
			xatCallOk(bin, "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"),
			xatCallOk(bin, "sec-kat-types", "(err err err)", "SecKat non-string args are type errors"),
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lp,
				"sec-kat-sb",
				"(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
				"SecKat sha256 inside xa-jit-sandbox caps none",
			),
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lp,
				"sec-kat-sb-fuel",
				"(err \"Sandbox fuel limit exceeded\")",
				"SecKat sandbox charges fuel per hashed 64-byte block",
			),
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lp,
				"sec-kat-sb-fuel-ok",
				"(ok (32 32))",
				"SecKat sandbox small hash within fuel",
			),
			xatCallOk(
				bin,
				"sec-kat-lens",
				xatSecKatExpectLensLoop(
					[]any{0, 1, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 1000, 4097},
					nil,
				),
				"SecKat padding boundaries vs sha256sum",
			),
			func() any {
				if ((!(alEqual(evalBin, ""))) && alTruthy(xatStatExists(evalBin))) {
					return xatFirstErr(
						[]any{
							xatCmdCallOk(evalBin, "--eval-file", lp, "sec-kat", allT, "SecKat reference interpreter"),
							xatCmdCallOk(
								evalBin,
								"--eval-file",
								lp,
								"sec-kat-ref-ok",
								"t",
								"SecKat reference interpreter hmac",
							),
						},
					)
				} else {
					return nil
				}
			}(),
		},
	)
}

// Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite.
// !caps: (!fs !exec)
func xatSecKatRun(comp any, evalBin any, td any) any {
	lp := xatPathJoin(td, "sec_kat.aln")
	b1 := xatPathJoin(td, "sec_kat_o1")
	b2 := xatPathJoin(td, "sec_kat_o2")
	writeFile(lp, xatSecKatSrc())
	c1 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, b1, "SecKat compile -O1")
	c2 := xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, b2, "SecKat compile -O2")
	return xatFirstErr(
		[]any{
			c1,
			c2,
			xatSecKatAll(b1, evalBin, lp, comp),
			xatCallOk(b2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"),
			xatCmdCallOk(b2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K"),
		},
	)
}

// Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
// answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
// stays silent for 8 s, then dumps whatever arrived.
// Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
func xatSecNetBe16(p any) any {
	return (alWrap(alShl((p & 255), 8)) | alShr(p, 8))
}

// Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection.
func xatSecNetFakeHead(port any) any {
	return []any{
		[]any{"label", "_start"},
		[]any{"lea-rip", 15, "xa_bss_base"},
		[]any{"mov-ri", 0, 41},
		[]any{"mov-ri", 7, 2},
		[]any{"mov-ri", 6, 1},
		[]any{"mov-ri", 2, 0},
		[]any{"syscall"},
		[]any{"mov-rr", 14, 0},
		[]any{"mov-ri", 0, 1},
		[]any{"mov-mr", 15, 0, 0},
		[]any{"mov-rr", 7, 14},
		[]any{"mov-ri", 6, 1},
		[]any{"mov-ri", 2, 2},
		[]any{"mov-rr", 10, 15},
		[]any{"mov-ri", 8, 4},
		[]any{"mov-ri", 0, 54},
		[]any{"syscall"},
		[]any{
			"mov-ri",
			0,
			alWrap((2 + alWrap((alWrap(alShl(xatSecNetBe16(port), 16)) + alWrap(alShl(16777343, 32)))))),
		},
		[]any{"mov-mr", 15, 16, 0},
		[]any{"mov-ri", 0, 0},
		[]any{"mov-mr", 15, 24, 0},
		[]any{"mov-rr", 7, 14},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 16},
		[]any{"mov-ri", 2, 16},
		[]any{"mov-ri", 0, 49},
		[]any{"syscall"},
		[]any{"mov-rr", 7, 14},
		[]any{"mov-ri", 6, 4},
		[]any{"mov-ri", 0, 50},
		[]any{"syscall"},
		[]any{"mov-rr", 7, 14},
		[]any{"mov-ri", 6, 0},
		[]any{"mov-ri", 2, 0},
		[]any{"mov-ri", 0, 43},
		[]any{"syscall"},
		[]any{"mov-rr", 13, 0},
	}
}

// Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes.
func xatSecNetFakeTail0() any {
	return []any{
		[]any{"mov-ri", 0, 842024260},
		[]any{"shl-ri", 0, 32},
		[]any{"mov-ri", 1, 1330531393},
		[]any{"or-rr", 0, 1},
		[]any{"mov-mr", 15, 64, 0},
		[]any{"mov-ri", 0, 1229782938247303441},
		[]any{"mov-mr", 15, 72, 0},
		[]any{"mov-mr", 15, 80, 0},
		[]any{"mov-mr", 15, 88, 0},
		[]any{"mov-mr", 15, 96, 0},
		[]any{"mov-rr", 7, 13},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 64},
		[]any{"mov-ri", 2, 40},
		[]any{"mov-ri", 0, 1},
		[]any{"syscall"},
		[]any{"mov-ri", 8, 0},
		[]any{"label", "rd"},
		[]any{"mov-rr", 7, 13},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 256},
		[]any{"add-rr", 6, 8},
		[]any{"mov-ri", 2, 64},
		[]any{"sub-rr", 2, 8},
		[]any{"mov-ri", 0, 0},
		[]any{"syscall"},
		[]any{"cmp-ri", 0, 0},
		[]any{"jcc", "le", "dump"},
		[]any{"add-rr", 8, 0},
		[]any{"cmp-ri", 8, 64},
		[]any{"jcc", "l", "rd"},
		[]any{"mov-rr", 7, 13},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 512},
		[]any{"mov-ri", 2, 32},
		[]any{"mov-ri", 0, 1},
		[]any{"syscall"},
		[]any{"label", "dump"},
		[]any{"mov-ri", 7, 1},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 256},
		[]any{"mov-rr", 2, 8},
		[]any{"mov-ri", 0, 1},
		[]any{"syscall"},
		[]any{"label", "more"},
		[]any{"mov-rr", 7, 13},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 1024},
		[]any{"mov-ri", 2, 1024},
		[]any{"mov-ri", 0, 0},
		[]any{"syscall"},
		[]any{"cmp-ri", 0, 0},
		[]any{"jcc", "le", "fin"},
		[]any{"mov-rr", 2, 0},
		[]any{"mov-ri", 7, 1},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 1024},
		[]any{"mov-ri", 0, 1},
		[]any{"syscall"},
		[]any{"jmp", "more"},
		[]any{"label", "fin"},
		[]any{"mov-ri", 0, 231},
		[]any{"mov-ri", 7, 0},
		[]any{"syscall"},
	}
}

// Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector.
func xatSecNetFakeTail1() any {
	return []any{
		[]any{"mov-ri", 0, 8},
		[]any{"mov-mr", 15, 0, 0},
		[]any{"mov-ri", 0, 0},
		[]any{"mov-mr", 15, 8, 0},
		[]any{"mov-rr", 7, 15},
		[]any{"mov-ri", 6, 0},
		[]any{"mov-ri", 0, 35},
		[]any{"syscall"},
		[]any{"mov-rr", 7, 13},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 256},
		[]any{"mov-ri", 2, 512},
		[]any{"mov-ri", 10, 64},
		[]any{"mov-ri", 8, 0},
		[]any{"mov-ri", 9, 0},
		[]any{"mov-ri", 0, 45},
		[]any{"syscall"},
		[]any{"cmp-ri", 0, 0},
		[]any{"jcc", "le", "fin"},
		[]any{"mov-rr", 2, 0},
		[]any{"mov-ri", 7, 1},
		[]any{"mov-rr", 6, 15},
		[]any{"add-ri", 6, 256},
		[]any{"mov-ri", 0, 1},
		[]any{"syscall"},
		[]any{"label", "fin"},
		[]any{"mov-ri", 0, 231},
		[]any{"mov-ri", 7, 0},
		[]any{"syscall"},
	}
}

// Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener).
// !caps: !exec
func xatSecNetMkFake(comp any, td any, name any, port any, mode any) any {
	args := formatSexp(
		[]any{
			append(
				xatSecNetFakeHead(port),
				func() any { if (mode == 0) { return xatSecNetFakeTail0() }; return xatSecNetFakeTail1() }(),
			),
			[]any{[]any{"label", "d0"}, []any{"quad-data", 0}},
			8192,
		},
	)
	ok, out, err := xatExecCheck(
	[]any{comp, "--call", "xa-emit-elf-packed", "--args", args, "--out-elf", xatPathJoin(td, name)},
	"",
	alCat("SecNet fake peer ", name),
)
	if alTruthy(ok) {
		return nil
	} else {
		return out
	}
}

// Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests.
func xatSecNetEscLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return stringJoin(reverse(acc), "")
	} else {
		c := alAt(s, i)
		return xatSecNetEscLoop(
			s,
			alWrap((i + 1)),
			n,
			alCons(alCat("\\x", xatSecNetHexd(alShr(c, 4)), xatSecNetHexd((c & 15))), acc),
		)
	}
}

// Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
// stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
// !caps: !exec
func xatSecNetChat(port any, payload any) any {
	return alHead(alTail(sysExec(
		[]any{
			"/bin/bash",
			"-c",
			alCat("exec 3<>/dev/tcp/127.0.0.1/", alStr(port), "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; ", "printf '", xatSecNetEscLoop(payload, 0, alLen(payload), nil), "' >&3; ", "timeout 4 cat <&3 | wc -c"),
		},
		"",
	)))
}

// Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing.
func xatSecNetFrame() any {
	payload := alCat(bytesByte(3), bytesU32(64), "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF")
	return alCat(bytesU32(alLen(payload)), bytesU64(alWrap((alWrap(alShl(7, 32)) + 1))), payload)
}

// Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions.
// !caps: (!io !exec !actors)
func xatSecNetTimedClient(bin any, cookie any, tag any, port any, parent any, msgtag any) any {
	t0 := sysTimeNs()
	res := xatSecNetClient(bin, cookie, tag, port)
	return send(parent, []any{msgtag, []any{alHead(res), nth(2, res), xatMsSince(t0)}})
}

// Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout.
func xatSecNetHsChecks(acc any, ck any, chal1 any, chal2 any, cap_2 any, r0 any, rpl any, dial any, rwrong any, rwrong2 any, w5Ok any) any {
	w6 := assoc(alSym("w6"), acc)
	f1 := assoc(alSym("f1"), acc)
	c1 := assoc(alSym("c1"), acc)
	return xatFirstErr(
		[]any{
			func() any {
				if (alHead(r0) == 0) {
					return "SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted"
				} else if alTruthy(xatContains(nth(2, r0), "authentication")) {
					return nil
				} else {
					return alCat("SecNet fake-listener error text: ", xatTrunc(nth(2, r0), 160))
				}
			}(),
			func() any { if (alLen(cap_2) == 64) { return nil }; return alCat("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got ", alStr(alLen(cap_2))) }(),
			func() any { if alTruthy(xatContains(cap_2, ck)) { return "SecNet COOKIE LEAKED to a fake listener" }; return nil }(),
			func() any { if ((alLen(rpl) == 83) && alTruthy(xatEndswith(rpl, "\n0\n"))) { return nil }; return alCat("SecNet replayed handshake got a reply / was accepted: ", xatTrunc(rpl, 120)) }(),
			func() any { if alEqual(chal1, chal2) { return "SecNet listener reused its challenge nonce" }; return nil }(),
			func() any { if ((alLen(dial) == 83) && alTruthy(xatEndswith(dial, "\n0\n"))) { return nil }; return alCat("SecNet garbage-MAC dialer got more than the challenge: ", xatTrunc(dial, 120)) }(),
			func() any { if (alHead(rwrong) == 0) { return "SecNet node-connect with the wrong cookie succeeded" }; return nil }(),
			func() any { if (alHead(rwrong2) == 0) { return "SecNet node-connect to a listener holding another cookie succeeded" }; return nil }(),
			func() any { if alTruthy(xatContains(nth(2, rwrong2), "authentication")) { return nil }; return alCat("SecNet wrong-listener-cookie error text: ", xatTrunc(nth(2, rwrong2), 160)) }(),
			w5Ok,
			func() any {
				if (w6 == nil) {
					return "SecNet wrong-cookie listener never finished"
				} else {
					res := alHead(alTail(w6))
					if ((alHead(res) == 0) && alEqual(xatTrim(alHead(alTail(res))), "nil")) {
						return nil
					} else {
						return alCat("SecNet listener with a different cookie delivered/failed: ", xatTrunc(alHead(alTail(res)), 160), xatTrunc(nth(2, res), 160))
					}
				}
			}(),
			func() any {
				if (c1 == nil) {
					return "SecNet silent-listener connector result missing"
				} else {
					rc := alHead(alHead(alTail(c1)))
					ms := nth(2, alHead(alTail(c1)))
					if (rc == 0) {
						return "SecNet node-connect to a silent listener did not fail"
					} else if ((ms < 3500) || (ms > 7800)) {
						return alCat("SecNet connector handshake timeout not ~5 s: ", alStr(ms), " ms")
					} else {
						return nil
					}
				}
			}(),
			func() any {
				if (f1 == nil) {
					return "SecNet silent fake listener result missing"
				} else if alEqual(alHead(alTail(alHead(alTail(f1)))), "") {
					return nil
				} else {
					return "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)"
				}
			}(),
		},
	)
}

// Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end.
// !caps: (!io !exec !actors)
func xatSecNetHs(comp any, bin any, td any) any {
	base := alWrap((12000 + alMod(alShr(sysTimeNs(), 7), 6900)))
	pf0 := base
	pf1 := alWrap((base + 1))
	p5 := alWrap((base + 2))
	p6 := alWrap((base + 3))
	ckb := alCat("sec-hs-cookie-", alStr(sysTimeNs()), "-")
	ck := alCat(ckb, "A")
	ckw := alCat(ckb, "W")
	me := self()
	e0 := xatSecNetMkFake(comp, td, "sec_fake0", pf0, 0)
	e1 := xatSecNetMkFake(comp, td, "sec_fake1", pf1, 1)
	if (!(e0 == nil)) {
		return e0
	} else if (!(e1 == nil)) {
		return e1
	} else {
		_f0 := spawn(xatSecNetSrvWorker, []any{me, alSym("f0"), []any{xatPathJoin(td, "sec_fake0")}})
		_f1 := spawn(xatSecNetSrvWorker, []any{me, alSym("f1"), []any{xatPathJoin(td, "sec_fake1")}})
		_w5 := spawn(
			xatSecNetSrvWorker,
			[]any{
				me,
				alSym("w5"),
				xatSecNetArgv(
					ck,
					nil,
					bin,
					[]any{"--call", "sec-net-srv", "--args", alCat("(", alStr(p5), " 20000)")},
				),
			},
		)
		_w6 := spawn(
			xatSecNetSrvWorker,
			[]any{
				me,
				alSym("w6"),
				xatSecNetArgv(
					ckw,
					nil,
					bin,
					[]any{"--call", "sec-net-srv", "--args", alCat("(", alStr(p6), " 6000)")},
				),
			},
		)
		keys := []any{
			alCat("0100007F:", xatSecNetHex4(pf0), " 00000000:0000 0A"),
			alCat("0100007F:", xatSecNetHex4(pf1), " 00000000:0000 0A"),
			alCat("0100007F:", xatSecNetHex4(p5), " 00000000:0000 0A"),
			alCat("0100007F:", xatSecNetHex4(p6), " 00000000:0000 0A"),
		}
		tcp := xatSecNetWaitListen(keys, 80)
		if (tcp == nil) {
			return "SecNet handshake test listeners did not come up"
		} else {
			_c1 := spawn(xatSecNetTimedClient, []any{bin, ck, "silent", pf1, me, alSym("c1")})
			r0 := xatSecNetClient(bin, ck, "to-fake", pf0)
			accf := xatSecNetCollect([]any{alSym("f0")}, nil)
			cap_2 := func() any {
				e := assoc(alSym("f0"), accf)
				if (e == nil) {
					return ""
				} else {
					return alHead(alTail(alHead(alTail(e))))
				}
			}()
			rpl := xatSecNetChat(p5, alCat(cap_2, xatSecNetFrame()))
			dial := xatSecNetChat(p5, alCat(xatSecKatRep("Z", 64), xatSecNetFrame()))
			chal1 := alSub(rpl, 0, func() any { if (alLen(rpl) < 80) { return alLen(rpl) }; return 80 }())
			chal2 := alSub(dial, 0, func() any { if (alLen(dial) < 80) { return alLen(dial) }; return 80 }())
			rwrong := xatSecNetClient(bin, alCat(ckb, "B"), "bad-cookie", p5)
			rwrong2 := xatSecNetClient(bin, ck, "to-wrong-listener", p6)
			_g := xatSecNetClient(bin, ck, "good", p5)
			acc := xatSecNetCollect([]any{alSym("w5"), alSym("w6"), alSym("f1"), alSym("c1")}, accf)
			return xatSecNetHsChecks(
				acc,
				ck,
				chal1,
				chal2,
				cap_2,
				r0,
				rpl,
				dial,
				rwrong,
				rwrong2,
				xatSecNetSrvOk(acc, alSym("w5")),
			)
		}
	}
}

// Find a top-level `(def name ...)` form by symbol in a parsed example file.
func xatP5FindDef(forms any, name any) any {
	if (forms == nil) {
		return nil
	} else {
		form := alHead(forms)
		if (pairp(form) && alEq(alHead(form), alSym("def")) && alEq(alHead(alTail(form)), name)) {
			return form
		} else {
			return xatP5FindDef(alTail(forms), name)
		}
	}
}

// The callback's connection and send must both be inside xa-try, with the
// continuation outside it so service resumes after either operation fails.
// !caps: !fs-ro
func xatCheckP5JitCallback(dir any) any {
	example := xatPathJoin(dir, "../examples/remote_jit_tcp.aln")
	server := xatP5FindDef(parseLisp(readFile(example)), alSym("srv-loop"))
	dispatch := nth(4, server)
	request := nth(2, dispatch)
	body := nth(3, request)
	if (alEq(alHead(dispatch), alSym("recv-match")) &&
		alEq(alHead(alHead(request)), alSym("jitreq")) &&
		alEq(alHead(body), alSym("let*")) &&
		alEqual(nth(2, body), []any{
			alSym("xa-try"),
			[]any{
				alSym("lambda"),
				nil,
				[]any{alSym("node-connect"), 2, "127.0.0.1", alSym("reply-port")},
				[]any{
					alSym("send"),
					alSym("reply-pid"),
					[]any{
						alSym("jitresp"),
						[]any{alSym("quote"), alSym("remote-jit-ok")},
						[]any{alSym("self")},
						alSym("jit-ans"),
					},
				},
			},
		}) &&
		alEqual(nth(3, body), []any{alSym("srv-loop")})) {
		return nil
	} else {
		return "Phase5 remote JIT must catch callback failures and resume receiving"
	}
}

// Phase 5: run dialect, pure rejects, tooling, actors/TCP, remote-JIT callback check, and SecNet/KAT suites.
// !caps: (!io !fs !exec !actors)
func xatRunPhase5(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	e := xatFirstErr(
		[]any{
			xatRunPhase5Dialect(comp, evalBin, td),
			xatCheckPureRejects(
				comp,
				td,
				[]any{
					[]any{"defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"},
					[]any{"global-setq", "(defun f () (setq *x* 2))\n", "Pure error"},
					[]any{
						"captured-setq",
						"(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n",
						"Pure error",
					},
					[]any{"while", "(defun f () (while t 1))\n", "Pure error"},
					[]any{"bang-pure", "(defun f (x) !pure x)\n", "Capability error"},
				},
			),
			xatRunPhase5Tools(comp, td),
			xatRunPhase5ActorsTcp(comp, evalBin, td),
			xatCheckP5JitCallback(alGet(cfg, "dir")),
			xatSecNetRun(comp, evalBin, td),
		},
	)
	if (!(e == nil)) {
		return e
	} else {
		ms := xatMsSince(t0)
		print(alCat("  [PASS] Phase 5 (", alStr(ms), " ms): ", "Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, ", "--shake/--profile/xa-jit-call/--compile-daemon, ", "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, ", "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK"))
		return nil
	}
}

// Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-exec`, `bytes-u32/u64-at`).
// !caps: (!io !fs !exec)
func xatVerifyOsBuiltins(td any) any {
	av := sysArgv()
	t1 := sysTimeNs()
	sub := xatPathJoin(td, "os_sub")
	f1 := xatPathJoin(sub, "f1.txt")
	f2 := xatPathJoin(sub, "f2.txt")
	if ((pairp(av) == nil) || (stringp(alHead(av)) == nil)) {
		return "Phase6 sys-argv invalid"
	} else if (sysMkdir(sub) == nil) {
		return "Phase6 sys-mkdir failed"
	} else {
		stD := sysStat(sub)
		if ((stD == nil) || (nth(3, stD) == nil)) {
			return "Phase6 sys-stat dir failed"
		} else {
			writeFile(f1, "hello-p6!")
			stF := sysStat(f1)
			rd := sysReaddir(sub)
			if ((stF == nil) || (!(alHead(stF) == 9)) || (alHead(alTail(stF)) <= 0) || (!(nth(3, stF) == nil))) {
				return "Phase6 sys-stat file failed"
			} else if ((!(alEqual(xatListLen(rd), 1))) || (!(alEqual(alHead(rd), "f1.txt")))) {
				return alCat("Phase6 sys-readdir mismatch: ", formatSexp(rd))
			} else if (sysRename(f1, f2) == nil) {
				return "Phase6 sys-rename failed"
			} else if ((!(sysStat(f1) == nil)) || (sysStat(f2) == nil)) {
				return "Phase6 sys-rename post-stat failed"
			} else if (sysUnlink(f2) == nil) {
				return "Phase6 sys-unlink failed"
			} else if (!(sysStat(f2) == nil)) {
				return "Phase6 sys-unlink post-stat failed"
			} else {
				t2 := sysTimeNs()
				exOk := sysExec([]any{"cat"}, "pipe-ok-42")
				exFl := sysExec([]any{"false"}, "")
				raw := bytesConcat(
					[]any{
						bytesU32(305419896),
						bytesU64(1147797409030816545),
						bytesU64(alBigInt("18446744073709551615")),
					},
				)
				u32v := bytesU32At(raw, 0)
				u64a := bytesU64At(raw, 4)
				u64b := bytesU64At(raw, 12)
				if (!(numberp(t1) && (t1 > 0) && (t2 >= t1))) {
					return "Phase6 sys-time-ns non-monotonic"
				} else if (!((alHead(exOk) == 0) &&
					alEqual(alHead(alTail(exOk)), "pipe-ok-42") &&
					alEqual(nth(2, exOk), ""))) {
					return "Phase6 sys-exec cat mismatch"
				} else if (!(alHead(exFl) == 1)) {
					return "Phase6 sys-exec false expected rc=1"
				} else if (!((u32v == 305419896) &&
					(u64a == 1147797409030816545) &&
					(u64b == alBigInt("18446744073709551615")))) {
					return "Phase6 bytes-u32-at / bytes-u64-at mismatch"
				} else {
					return nil
				}
			}
		}
	}
}

// Run `alien-eval --self-test` when the evaluator binary is present.
// !caps: (!fs-ro !exec)
func xatVerifyEvalBin(evalBin any) (any, any) {
	if (alEqual(evalBin, "") || (xatStatExists(evalBin) == nil)) {
		return nil, "eval:skip"
	} else {
		ok, out, err := xatExecCheck([]any{evalBin, "--self-test"}, "", "Phase6 eval --self-test")
		if alTruthy(ok) {
			return nil, "eval:PASS"
		} else {
			return out, "eval:FAIL"
		}
	}
}

// Run `alien-link --self-test` plus cold, warm, and 1-file-edit incremental XAO link verification.
// !caps: (!fs !exec)
func xatVerifyLinkerBin(linkerBin any, comp any, td any) (any, any) {
	if (alEqual(linkerBin, "") || (xatStatExists(linkerBin) == nil)) {
		return nil, "linker:skip"
	} else {
		ok0, out0, err0 := xatExecCheck([]any{linkerBin, "--self-test"}, "", "Phase6 linker --self-test")
		if (ok0 == nil) {
			return out0, "linker:FAIL"
		} else {
			xa := xatPathJoin(td, "xao_a.aln")
			xb := xatPathJoin(td, "xao_b.aln")
			xm := xatPathJoin(td, "xao.manifest")
			xc := xatPathJoin(td, "xao_cache")
			xe := xatPathJoin(td, "xao_linked_elf")
			writeFile(
				xa,
				"(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n",
			)
			writeFile(xb, "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n")
			writeFile(xm, alCat(xa, "\n", xb, "\n"))
			ok1, out1, err1 := xatExecCheck(
	[]any{
		linkerBin,
		"--manifest",
		xm,
		"--out-elf",
		xe,
		"--compiler",
		comp,
		"--cache-dir",
		xc,
		"--workers",
		"2",
	},
	"",
	"Phase6 linker cold",
)
			if (ok1 == nil) {
				return out1, "linker:FAIL"
			} else {
				okr1, outr1, errr1 := xatExecCheck([]any{xe, "--call", "fb", "--args", "(5)"}, "", "Phase6 linker run1")
				if ((okr1 == nil) || (!(alEqual(xatTrim(outr1), "26")))) {
					return alCat("Phase6 linker run1 expected 26 got ", outr1), "linker:FAIL"
				} else {
					ok2, out2, err2 := xatExecCheck(
	[]any{
		linkerBin,
		"--manifest",
		xm,
		"--out-elf",
		xe,
		"--compiler",
		comp,
		"--cache-dir",
		xc,
		"--workers",
		"2",
	},
	"",
	"Phase6 linker warm",
)
					if (ok2 == nil) {
						return out2, "linker:FAIL"
					} else {
						writeFile(xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n")
						ok3, out3, err3 := xatExecCheck(
	[]any{
		linkerBin,
		"--manifest",
		xm,
		"--out-elf",
		xe,
		"--compiler",
		comp,
		"--cache-dir",
		xc,
		"--workers",
		"2",
	},
	"",
	"Phase6 linker 1-edit",
)
						if (ok3 == nil) {
							return out3, "linker:FAIL"
						} else {
							okr2, outr2, errr2 := xatExecCheck([]any{xe, "--call", "fb", "--args", "(5)"}, "", "Phase6 linker run2")
							if ((okr2 == nil) || (!(alEqual(xatTrim(outr2), "31")))) {
								return alCat("Phase6 linker run2 expected 31 got ", outr2), "linker:FAIL"
							} else {
								return nil, "linker:PASS"
							}
						}
					}
				}
			}
		}
	}
}

// Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
// Replace the first occurrence of a substring in a string to synthesize incremental source edits.
func xatReplaceFirst(s any, old any, new_2 any) any {
	i := stringFind(s, old, 0)
	if (i < 0) {
		return s
	} else {
		return alCat(alSub(s, 0, i), new_2, alSub(s, alWrap((i + alLen(old))), alLen(s)))
	}
}

// Construct the `alien-link --json` argument vector for cross-module XAO regression tests.
func xatXmLinkArgv(linker any, comp any, man any, elf any, cache any) any {
	return []any{
		linker,
		"--manifest",
		man,
		"--out-elf",
		elf,
		"--compiler",
		comp,
		"--cache-dir",
		cache,
		"--workers",
		"2",
		"--json",
	}
}

// Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string
// !caps: !exec
func xatXmLink(linker any, comp any, man any, elf any, cache any, wantUmiss any, label any) any {
	ok, out, err := xatExecCheck(xatXmLinkArgv(linker, comp, man, elf, cache), "", label)
	if (ok == nil) {
		return out
	} else if (alTruthy(wantUmiss) &&
		(!(alTruthy(xatContains(out, alCat("\"user_misses\": ", alStr(wantUmiss), ",")))))) {
		return alCat(label, " expected user_misses=", alStr(wantUmiss), " got: ", xatTrunc(out, 400))
	} else {
		return nil
	}
}

// Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output.
// !caps: !exec
func xatXmRun(elf any, fn any, want any, label any) any {
	ok, out, err := xatExecCheck([]any{elf, "--call", fn, "--args", "()"}, "", label)
	if ((ok == nil) || (!(alEqual(xatTrim(out), want)))) {
		return alCat(label, " expected ", want, " got ", xatTrunc(out, 160))
	} else {
		return nil
	}
}

// Assert that `alien-link` fails with expected error tokens on an invalid cross-module build.
// !caps: !exec
func xatXmReject(linker any, comp any, man any, elf any, cache any, toks any, label any) any {
	return xatExpectFailTokens(xatXmLinkArgv(linker, comp, man, elf, cache), toks, label)
}

// Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`.
func xatXmA0() any {
	return stringJoin(
		[]any{
			"(struct P (x any) (y any))",
			"(struct Q (a i64) (b i64))",
			"(struct V (x f64) (y f64))",
			"(struct (Box a) (v a))",
			"(data E (Lit (n i64)) (Neg (e E)) Zero)",
			"(data (Opt a) (Some (v a)) None)",
			"(def mut ((v !vec)) -> !vec (vec-set v 0 99))",
			"(def fa ((x i64)) -> i64 (+ x 1))",
			"",
		},
		"\n",
	)
}

// Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics.
func xatXmB() any {
	return stringJoin(
		[]any{
			"(def tb ()",
			"  (let ((p (make-P 1 2)) (q (make-Q 3 4)) (v (make-V (f64 3) (f64 5))) (e (Neg (Lit 5))))",
			"    (+ (+ (P-x p) (Q-b q)) (+ (match e ((Neg (Lit n)) n) (_ 0)) (if (f64> (V-y v) (f64 2)) 100 0)))))",
			"(def tp () (if (and (P-p (make-P 1 2)) (and (E-p (Zero)) (Lit-p (Lit 1)))) 1 0))",
			"(def t2 () (vec-ref (mut (vec 1 2 3)) 0))",
			"(def tg () (let ((b (make-Box 7)) (o (Some 8))) (+ (Box-v b) (match o ((Some z) z) (None 0)))))",
			"(def tq ((q Q)) -> i64 (Q-a q))",
			"(def tqq () (tq (make-Q 9 1)))",
			"",
		},
		"\n",
	)
}

// Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects.
// !caps: (!fs !exec)
func xatVerifyLinkerXmod(linkerBin any, comp any, td any) any {
	if (alEqual(linkerBin, "") || (xatStatExists(linkerBin) == nil)) {
		return nil
	} else {
		xa := xatPathJoin(td, "xm_a.aln")
		xb := xatPathJoin(td, "xm_b.aln")
		xd := xatPathJoin(td, "xm_d.aln")
		xn := xatPathJoin(td, "xm_n.aln")
		xm := xatPathJoin(td, "xm.manifest")
		xmn := xatPathJoin(td, "xm_n.manifest")
		xc := xatPathJoin(td, "xao_cache")
		xe := xatPathJoin(td, "xm_elf")
		a0 := xatXmA0()
		writeFile(xa, a0)
		writeFile(xb, xatXmB())
		writeFile(xd, "(def dd () 5)\n")
		writeFile(xm, alCat(xa, "\n", xb, "\n", xd, "\n"))
		writeFile(xmn, alCat(xa, "\n", xn, "\n"))
		return alOr(
			xatXmLink(linkerBin, comp, xm, xe, xc, nil, "Phase6 xmod cold"),
			func() any {
				return alOr(
					xatXmRun(xe, "tb", "110", "Phase6 xmod struct/ADT/match"),
					func() any {
						return alOr(
							xatXmRun(xe, "tp", "1", "Phase6 xmod predicates"),
							func() any {
								return alOr(
									xatXmRun(xe, "t2", "99", "Phase6 xmod unique call"),
									func() any {
										return alOr(
											xatXmRun(xe, "tg", "15", "Phase6 xmod generic struct/data"),
											func() any {
												return alOr(
													xatXmRun(xe, "tqq", "9", "Phase6 xmod typed struct param"),
													func() any {
														return func() any {
															writeFile(xa, alCat(a0, ";; body-only edit\n(def fz () 3)\n"))
															return alOr(
																xatXmLink(linkerBin, comp, xm, xe, xc, 1, "Phase6 xmod 1-edit (body)"),
																func() any {
																	return alOr(
																		xatXmRun(xe, "tb", "110", "Phase6 xmod after body edit"),
																		func() any {
																			return func() any {
																				writeFile(
																					xa,
																					xatReplaceFirst(a0, "(struct P (x any) (y any))", "(struct P (x any) (y any) (z any))"),
																				)
																				return alOr(
																					xatXmReject(
																						linkerBin,
																						comp,
																						xm,
																						xe,
																						xc,
																						[]any{"make-p"},
																						"Phase6 xmod interface edit reaches B",
																					),
																					func() any {
																						return func() any {
																							writeFile(xa, a0)
																							return alOr(
																								xatXmLink(linkerBin, comp, xm, xe, xc, 0, "Phase6 xmod revert reuses objects"),
																								func() any {
																									return alOr(
																										xatXmRun(xe, "tb", "110", "Phase6 xmod after revert"),
																										func() any {
																											return func() any {
																												writeFile(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n")
																												return alOr(
																													xatXmReject(
																														linkerBin,
																														comp,
																														xmn,
																														xe,
																														xc,
																														[]any{"Uniqueness error"},
																														"Phase6 xmod uniqueness (shared vec)",
																													),
																													func() any {
																														return func() any {
																															writeFile(xn, "(def t5 () (let ((f mut)) 1))\n")
																															return alOr(
																																xatXmReject(
																																	linkerBin,
																																	comp,
																																	xmn,
																																	xe,
																																	xc,
																																	[]any{"first-class"},
																																	"Phase6 xmod uniqueness (first-class)",
																																),
																																func() any {
																																	return func() any {
																																		writeFile(xn, "(def t6 () (fa \"str\"))\n")
																																		return alOr(
																																			xatXmReject(linkerBin, comp, xmn, xe, xc, []any{"Type error"}, "Phase6 xmod static type error"),
																																			func() any {
																																				return func() any {
																																					writeFile(xa, xatReplaceFirst(a0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec"))
																																					writeFile(xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n")
																																					return xatXmLink(linkerBin, comp, xmn, xe, xc, nil, "Phase6 xmod unique->plain signature change")
																																				}()
																																			},
																																		)
																																	}()
																																},
																															)
																														}()
																													},
																												)
																											}()
																										},
																									)
																								},
																							)
																						}()
																					},
																				)
																			}()
																		},
																	)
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
	}
}

// Verify the standalone `alien` CLI compiles and runs a program.
// !caps: (!io !fs !exec)
func xatVerifyCliBin(cliBin any, comp any, td any) (any, any) {
	if (alEqual(cliBin, "") || (xatStatExists(cliBin) == nil)) {
		return nil, "cli:skip"
	} else {
		src := xatPathJoin(td, "cli_demo.aln")
		writeFile(src, "(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n")
		ok1, out1, err1 := xatExecCheck(
	[]any{cliBin, "--native-compiler", comp, "--file", src, "--run", "sq-sum", "--args", "(100 0)"},
	"",
	"Phase6 cli ELF",
)
		if ((ok1 == nil) || (!(alEqual(xatLastNonemptyLine(out1), "338350")))) {
			return alCat("Phase6 cli ELF mismatch: ", out1), "cli:FAIL"
		} else {
			return nil, "cli:PASS"
		}
	}
}

// Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration.
// !caps: (!io !fs !exec)
func xatRunPhase6(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	eOs := xatVerifyOsBuiltins(td)
	if (!(eOs == nil)) {
		return eOs
	} else {
		eEv, sEv := xatVerifyEvalBin(alGet(cfg, "eval"))
		if (!(eEv == nil)) {
			return eEv
		} else {
			eLk, sLk := xatVerifyLinkerBin(alGet(cfg, "linker"), comp, td)
			if (!(eLk == nil)) {
				return eLk
			} else {
				eCl, sCl := xatVerifyCliBin(alGet(cfg, "cli"), comp, td)
				if (!(eCl == nil)) {
					return eCl
				} else {
					eXm := xatVerifyLinkerXmod(alGet(cfg, "linker"), comp, td)
					if (!(eXm == nil)) {
						return eXm
					} else {
						ms := xatMsSince(t0)
						print(alCat("  [PASS] Phase 6 (", alStr(ms), " ms): ", "10/10 Pass-6 OS/binary builtins OK, ", sEv, ", ", sLk, "+xmod, ", sCl))
						return nil
					}
				}
			}
		}
	}
}

// Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`.
func xatP7V2Src() any {
	return stringJoin(
		[]any{
			"(defstruct p7-pt x y)",
			"(defstruct p7-box tag val)",
			"(defun p7-rep-loop (s k acc) (if (fx<= k 0) (bytes-concat acc) (p7-rep-loop s (fx- k 1) (cons s acc))))",
			"(defun p7-rep (s k) (p7-rep-loop s k nil))",
			"(defun p7-churn (n acc) (if (fx<= n 0) (car acc) (p7-churn (fx- n 1) (cons (list n (string-append \"g\" (number-to-string n))) nil))))",
			"(defun p7-sse ()",
			"  (let* ((ws70 (p7-rep \" \" 70))",
			"         (ws-long (string-append ws70 \"atom;end\"))",
			"         (a72 (p7-rep \"x\" 72))",
			"         (sa-long (string-append a72 \";comment\"))",
			"         (fb-long (string-append (p7-rep \"a\" 65) \"Z\" (p7-rep \"b\" 10)))",
			"         (b (bytes-concat (list (bytes-u64 123456789012345) (bytes-u64 -42) (bytes-u64 18446744073709551615) (bytes-u64 9223372036854775808)))))",
			"    (list",
			"      (bytes-skip-ws \"  \\t\\nhello\" 0)",
			"      (bytes-skip-ws \"  \\t\\nhello\" 4)",
			"      (bytes-skip-ws \"   \\t\\r\\n\" 0)",
			"      (bytes-skip-ws ws-long 0)",
			"      (bytes-skip-ws ws-long 15)",
			"      (bytes-skip-ws ws70 0)",
			"      (bytes-scan-atom \"hello-world(1)\" 0)",
			"      (bytes-scan-atom \"  foo)bar\" 2)",
			"      (bytes-scan-atom \"(abc)\" 0)",
			"      (bytes-scan-atom \"plain\" 0)",
			"      (bytes-scan-atom sa-long 0)",
			"      (bytes-scan-atom sa-long 50)",
			"      (bytes-scan-atom a72 0)",
			"      (bytes-find-byte \"hello!\" 0 111)",
			"      (bytes-find-byte \"hello!\" 5 111)",
			"      (bytes-find-byte \"hello!\" 0 122)",
			"      (bytes-find-byte fb-long 0 90)",
			"      (bytes-find-byte fb-long 65 90)",
			"      (bytes-find-byte fb-long 66 90)",
			"      (bytes-find-byte fb-long 0 113)",
			"      (bytes-i64-at b 0)",
			"      (bytes-i64-at b 8)",
			"      (bytes-i64-at b 16)",
			"      (bytes-i64-at b 24))))",
			"(defun p7-slice ()",
			"  (let* ((dyn (string-append (p7-rep \"X\" 40) \"FooBarBaz\" (p7-rep \"Y\" 40)))",
			"         (s1 (slice dyn 38 52))",
			"         (s2 (slice s1 2 11))",
			"         (s3 (slice s2 3 6))",
			"         (s0 (slice s2 0 0))",
			"         (sch (slice s2 0 1))",
			"         (_gc (p7-churn 12000 nil)))",
			"    (list",
			"      (slicep s2) (slicep dyn) (slicep nil)",
			"      (slice-len s0) (slice-len s1) (slice-len s2) (slice-len s3)",
			"      (slice-ref s2 0) (slice-ref s2 8) (slice-ref s2 -1) (slice-ref s2 -9)",
			"      (slice-to-string s0) (slice-to-string sch) (slice-to-string s3)",
			"      (eq (slice-to-symbol s3) 'bar)",
			"      (eq (slice-to-symbol (slice s2 0 3)) 'foo)",
			"      (slice-eq s3 \"Bar\")",
			"      (slice-eq \"Bar\" s3)",
			"      (slice-eq s3 (slice \"zzBarww\" 2 5))",
			"      (slice-eq s3 \"Baz\")",
			"      (slice-eq s2 s3)",
			"      (equal s3 (slice \"zzBarww\" 2 5)))))",
			"(defun p7-hamt-build (i n m) (if (fx>= i n) m (p7-hamt-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (fx* i i)))))",
			"(defun p7-hamt-sum (i n m acc) (if (fx>= i n) acc (p7-hamt-sum (fx+ i 1) n m (fx+ acc (map-get m (string-append \"k\" (number-to-string i)))))))",
			"(defun p7-hamt-del-evens (i n m) (if (fx>= i n) m (p7-hamt-del-evens (fx+ i 2) n (map-del m (string-append \"k\" (number-to-string i))))))",
			"(defun p7-hamt ()",
			"  (let* ((m500 (p7-hamt-build 0 500 (make-map)))",
			"         (tot (p7-hamt-sum 0 500 m500 0))",
			"         (m250 (p7-hamt-del-evens 0 500 m500))",
			"         (m-noop (map-put m500 \"k42\" 1764))",
			"         (ma (map-put (make-map) 'alpha 123))",
			"         (ma-noop (map-put ma 'alpha 123))",
			"         (ma-diff (map-put ma 'alpha 124))",
			"         (mp (map-from-pairs (list (cons 'x 10) (cons \"y\" 20) (cons 'x 77))))",
			"         (me (map-from-pairs nil))",
			"         (mm (map-merge (map-from-pairs '((a . 1) (b . 2))) (map-from-pairs '((b . 99) (c . 3))))))",
			"    (list",
			"      (map-len m500) tot (map-len m250)",
			"      (map-has m250 \"k0\") (map-has m250 \"k498\") (map-get m250 \"k499\")",
			"      (map-len m500) (map-get m500 \"k100\")",
			"      (eq m500 m-noop) (eq ma ma-noop) (eq ma ma-diff)",
			"      (map-len mp) (map-get mp 'x) (map-get mp \"y\") (map-len me)",
			"      (map-len mm) (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)",
			"      (equal (map-merge mm (make-map)) mm))))",
			"(defun p7-f64 ()",
			"  (let* ((v0 (f64-vec-from-list nil))",
			"         (va (f64-vec-from-list (list (f64 \"1.5\") 2 (f64 \"-3.0\"))))",
			"         (vb (f64-vec-from-list (list 4 (f64 \"5.0\") 6))))",
			"    (list",
			"      (f64p (f64 5)) (f64p 5) (f64p \"5.0\")",
			"      (f64->str (f64 42)) (f64->str (f64 \"-3.25\"))",
			"      (f64->int (f64 \"3.75\")) (f64->int (f64 \"-3.75\"))",
			"      (f64->str (f64+ (f64 \"1.5\") (f64 \"2.25\")))",
			"      (f64->str (f64- (f64 10) (f64 \"3.5\")))",
			"      (f64->str (f64* (f64 \"2.5\") (f64 4)))",
			"      (f64->str (f64/ (f64 9) (f64 4)))",
			"      (f64->str (f64sqrt (f64 \"2.25\")))",
			"      (f64< (f64 \"1.5\") (f64 \"2.0\")) (f64< (f64 \"2.0\") (f64 \"1.5\"))",
			"      (f64> (f64 \"2.0\") (f64 \"1.5\")) (f64> (f64 \"1.5\") (f64 \"2.0\"))",
			"      (f64= (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\"))) (f64= (f64 1) (f64 2))",
			"      (equal (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\")))",
			"      (f64-vec-len v0) (f64-vec-len va)",
			"      (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-ref va 2))",
			"      (f64->str (f64-vec-dot va vb)))))",
			"(defun p7-match-sum (xs acc) (match xs (nil acc) ((cons h tl) (p7-match-sum tl (fx+ acc h)))))",
			"(defun p7-match-cnt (n acc) (match n (0 acc) (_ (p7-match-cnt (fx- n 1) (fx+ acc 1)))))",
			"(defun p7-struct-match ()",
			"  (let* ((p1 (make-p7-pt 10 20))",
			"         (p2 (p7-pt-with-x p1 99))",
			"         (bx (make-p7-box 'ok p1)))",
			"    (list",
			"      (p7-pt-p p1) (p7-pt-p '(1 2))",
			"      (p7-pt-x p1) (p7-pt-y p1) (p7-pt-x p2) (p7-pt-y p2)",
			"      (match bx ((p7-box 'ok (p7-pt a b)) (fx+ a b)) (_ -1))",
			"      (match '(10 20 30) ((list a b c) (fx+ a (fx* b c))) (_ 0))",
			"      (match '(7 8 9) ((cons h (cons m _)) (fx+ h m)) (_ 0))",
			"      (match 'unmatched ((list x) x) (_ 'wild-hit))",
			"      (p7-match-sum '(1 2 3 4 5 6 7 8 9 10) 0)",
			"      (p7-match-cnt 100000 0))))",
			"(defun p7-pvec-build (i n pv) (if (fx>= i n) pv (p7-pvec-build (fx+ i 1) n (pvec-push pv i))))",
			"(defun p7-pvec ()",
			"  (let* ((pv0 (pvec-empty))",
			"         (pv1 (p7-pvec-build 0 1500 pv0))",
			"         (pv2 (pvec-set pv1 500 999999))",
			"         (pv3 (pvec-set pv2 -1 888888)))",
			"    (list",
			"      (pvecp pv0) (pvecp #(1 2)) (pvecp nil)",
			"      (pvec-len pv0) (pvec-len pv1) (pvec-len pv3)",
			"      (pvec-ref pv1 0) (pvec-ref pv1 31) (pvec-ref pv1 32)",
			"      (pvec-ref pv1 500) (pvec-ref pv1 1023) (pvec-ref pv1 1024)",
			"      (pvec-ref pv1 1055) (pvec-ref pv1 1056) (pvec-ref pv1 1499)",
			"      (pvec-ref pv1 -1) (pvec-ref pv1 -1500)",
			"      (pvec-ref pv2 500) (pvec-ref pv2 1499)",
			"      (pvec-ref pv3 500) (pvec-ref pv3 -1))))",
			"(defun p7-row-add10 (row) (if (null row) nil (cons (fx+ (car row) 10) (p7-row-add10 (cdr row)))))",
			"(defun p7-pmap () !actors",
			"  (list",
			"    (pmap (lambda (x) (fx* x x)) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))",
			"    (pmap p7-row-add10 '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))",
			"    (pmap (lambda (x) (fx+ x 1)) nil)",
			"    (pmap (lambda (x) (fx+ x 1)) '(41))))",
			"(defun p7-exec-loop (id k) !exec",
			"  (if (fx<= k 0) t",
			"    (let* ((pay (string-append \"w\" (number-to-string id) \"-\" (number-to-string k)))",
			"           (res (sys-exec (list \"cat\") pay)))",
			"      (if (and (fx= (car res) 0) (equal (cadr res) pay) (equal (nth 2 res) \"\"))",
			"        (p7-exec-loop id (fx- k 1)) nil))))",
			"(defun p7-exec-worker (parent id) (!actors !exec) (send parent (cons id (p7-exec-loop id 4))))",
			"(defun p7-spawn8 (me i) (!actors !exec) (if (fx>= i 8) nil (progn (spawn p7-exec-worker (list me i)) (p7-spawn8 me (fx+ i 1)))))",
			"(defun p7-collect8 (rem okc) !actors (if (fx<= rem 0) okc (let ((m (recv))) (p7-collect8 (fx- rem 1) (if (cdr m) (fx+ okc 1) okc)))))",
			"(defun p7-exec-actors () (!actors !exec) (let ((me (self))) (p7-spawn8 me 0) (let ((n (p7-collect8 8 0))) (list (fx= n 8) n))))",
		},
		"\n",
	)
}

// Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC.
// !caps: !exec
func xatCheckP7Calls(bp any, calls any) any {
	if (calls == nil) {
		return nil
	} else {
		c := alHead(calls)
		fn := alHead(c)
		exp := alHead(alTail(c))
		ok1, out1, err1 := xatExecCheck([]any{bp, "--call", fn}, "", alCat("P7 AOT ", fn))
		if ((ok1 == nil) || (!(alEqual(xatTrim(out1), exp)))) {
			return alCat("Phase7 AOT ", fn, " mismatch:\n  GOT=", xatTrim(out1), "\n  EXP=", exp)
		} else {
			ok2, out2, err2 := xatExecCheck([]any{bp, "--gc-size", "65536", "--call", fn}, "", alCat("P7 GC64K ", fn))
			if ((ok2 == nil) || (!(alEqual(xatTrim(out2), exp)))) {
				return alCat("Phase7 GC64K ", fn, " mismatch:\n  GOT=", xatTrim(out2), "\n  EXP=", exp)
			} else {
				return xatCheckP7Calls(bp, alTail(calls))
			}
		}
	}
}

// Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival.
// !caps: (!io !fs !exec)
func xatRunPhase7(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	lp := xatPathJoin(td, "p7_v2.aln")
	bp := xatPathJoin(td, "p7_v2_elf")
	writeFile(lp, xatP7V2Src())
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase7 v2")
	if (!(ce == nil)) {
		return ce
	} else {
		eBin := xatFirstErr([]any{xatCheckLddStatic(bp, "Phase7 ELF64"), xatCheckObjdumpElf(bp, "Phase7 ELF64")})
		if (!(eBin == nil)) {
			return eBin
		} else {
			expSse := "(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)"
			expSl := "(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)"
			expHm := "(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)"
			expF64 := "(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")"
			expSm := "(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)"
			expPv := "(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)"
			expPm := "((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))"
			expEx := "(t 8)"
			eCalls := xatCheckP7Calls(
				bp,
				[]any{
					[]any{"p7-sse", expSse},
					[]any{"p7-slice", expSl},
					[]any{"p7-hamt", expHm},
					[]any{"p7-f64", expF64},
					[]any{"p7-struct-match", expSm},
					[]any{"p7-pvec", expPv},
					[]any{"p7-pmap", expPm},
					[]any{"p7-exec-actors", expEx},
				},
			)
			if (!(eCalls == nil)) {
				return eCalls
			} else {
				okG, outG, errG := xatExecCheck(
	[]any{bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"},
	"",
	"Phase7 slice GC stats",
)
				if ((okG == nil) || (!(alEqual(xatTrim(outG), expSl)))) {
					return alCat("Phase7 slice GC64K stats mismatch: ", outG)
				} else {
					gcN := xatExtractIntAfter(errG, "GC_COLLECTIONS=")
					if (gcN < 3) {
						return alCat("Phase7 slice expected >=3 GCs, got ", alStr(gcN))
					} else {
						ms := xatMsSince(t0)
						print(alCat("  [PASS] Phase 7 (", alStr(ms), " ms): ", "Wave 1-3 pure-by-default + ", xatObjdumpNote(), ": SSE2, slice+GC(", alStr(gcN), "), ", "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), ", "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK"))
						return nil
					}
				}
			}
		}
	}
}

// Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining.
func xatP8O2Src() any {
	return stringJoin(
		[]any{
			"(defun o2-make-alist (n acc)",
			"  (if (fx<= n 0) acc",
			"    (o2-make-alist (fx- n 1)",
			"      (cons (cons (string-to-symbol (string-append \"k\" (number-to-string n))) (fx* n 3)) acc))))",
			"(defun o2-lenv-find (key env)",
			"  (if (null env) nil",
			"    (if (eq (car (car env)) key)",
			"      (cdr (car env))",
			"      (o2-lenv-find key (cdr env)))))",
			"(defun o2-sum-bytes (s i n acc)",
			"  (if (fx>= i n) acc",
			"    (o2-sum-bytes s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
			"(defun o2-swap-loop (n a b)",
			"  (if (fx<= n 0) (list a b)",
			"    (o2-swap-loop (fx- n 1) b (fx+ a 1))))",
			"(defun o2-slice-sym (s i j)",
			"  (let ((sl (slice s i j)))",
			"    (slice-to-symbol sl)))",
			"(defun o2-slice-branch (s i j flag tbl)",
			"  (let ((sl (slice s i j)))",
			"    (if flag (slice-to-symbol sl) (map-get tbl sl))))",
			"(defun o2-slice-sink (s i j tbl val)",
			"  (let ((sl (slice s i j)))",
			"    (if (map-has tbl sl)",
			"      (map-get tbl sl)",
			"      (let ((m2 (map-put tbl sl val)))",
			"        (list (map-len m2) (map-get m2 (substring s i j)))))))",
			"(defun o2-slice-eq-check (s i j)",
			"  (let ((sl (slice s i j)))",
			"    (list (slice-eq sl \"Gamma\") (slice-eq \"Gamma\" sl) (slice-eq sl \"Delta\"))))",
			"(defun-local o2-fbip-loop (n stk acc)",
			"  (if (fx<= n 0)",
			"    (list acc (car (car stk)))",
			"    (if (fx= (fxmod n 3) 0)",
			"      (o2-fbip-loop (fx- n 1) (cons nil stk) (fx+ acc 1))",
			"      (o2-fbip-loop (fx- n 1) (cons (cons n (car stk)) (cdr stk)) (fx+ acc (fxmod n 7))))))",
			"(defun-local o2-fbip-nil-guard (n stk acc)",
			"  (if (fx<= n 0)",
			"    (list acc (car stk))",
			"    (o2-fbip-nil-guard (fx- n 1) (cons n (cdr stk)) (fx+ acc n))))",
			"(defun o2-mv-leaf (x)",
			"  (if (fx< x 0)",
			"    (error \"o2-mv-leaf: negative\")",
			"    (values (fx+ x 1) (fx* x 2) (fx- x 3))))",
			"(defun o2-mv3 (x)",
			"  (if (fx= x 0)",
			"    (values 0 0 0)",
			"    (o2-mv-leaf x)))",
			"(defun o2-mv-use (x)",
			"  (mv-let (a b c) (o2-mv3 x)",
			"    (list a b c)))",
			"(defun o2-tco6 (n idx a b c d)",
			"  (if (fx<= n 0)",
			"    (list idx a b c d)",
			"    (let* ((p (cons (fx+ n a) (fx+ idx b)))",
			"           (u (car p))",
			"           (v (cdr p)))",
			"      (o2-tco6 (fx- n 1) (fx+ idx (fxmod (fx+ u v) 7)) a b c d))))",
			"(defun o2-cons-batch (n acc)",
			"  (if (fx<= n 0)",
			"    (list (car (car acc)) (cdr (car acc)) (car (cdr acc)))",
			"    (o2-cons-batch (fx- n 1) (cons (cons n (fx+ n 1)) (cons (fx* n 2) acc)))))",
			"(defun o2-skip-line (s i n)",
			"  (if (fx>= i n) i",
			"    (if (fx= (char-code-at s i) 10) (fx+ i 1)",
			"      (o2-skip-line s (fx+ i 1) n))))",
			"(defun o2-skip-ws (s i n)",
			"  (if (fx>= i n) i",
			"    (let ((c (char-code-at s i)))",
			"      (if (or (fx= c 32) (or (fx= c 9) (or (fx= c 10) (fx= c 13))))",
			"        (o2-skip-ws s (fx+ i 1) n)",
			"        (if (fx= c 59)",
			"          (o2-skip-ws s (o2-skip-line s (fx+ i 1) n) n)",
			"          i)))))",
			"(defun o2-run-all ()",
			"  (let* ((env (o2-make-alist 50 nil))",
			"         (tbl0 (map-put (map-put (make-map) \"Alpha\" 123) \"Gamma\" 456))",
			"         (tbls (map-put (map-put (make-map) (slice \"zzAlphaww\" 2 7) 888) (slice \"qqGammaee\" 2 7) 999))",
			"         (s-ws \"  \\t; skip comment\\n  ; second\\n  target\")",
			"         (pos (o2-skip-ws s-ws 0 (string-length s-ws))))",
			"    (list",
			"      (o2-lenv-find 'k1 env) (o2-lenv-find 'k25 env) (o2-lenv-find 'k50 env) (o2-lenv-find 'nope env)",
			"      (o2-sum-bytes \"Hello-O2!\" 0 9 0)",
			"      (o2-swap-loop 101 10 20)",
			"      (eq (o2-slice-sym \"xxAlphayy\" 2 7) 'alpha)",
			"      (eq (o2-slice-branch \"xxAlphayy\" 2 7 t tbl0) 'alpha)",
			"      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbl0)",
			"      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbls)",
			"      (o2-slice-branch \"xxMissing\" 2 9 nil tbls)",
			"      (o2-slice-sink \"xxAlphayy\" 2 7 tbl0 99)",
			"      (o2-slice-sink \"xxBetayy\" 2 6 tbl0 777)",
			"      (o2-slice-eq-check \"zzGammaww\" 2 7)",
			"      (o2-fbip-loop 5000 (list nil) 0)",
			"      (o2-fbip-nil-guard 10 nil 0)",
			"      (o2-mv-use 0)",
			"      (o2-mv-use 7)",
			"      (o2-tco6 200 1 11 22 33 44)",
			"      (o2-cons-batch 4000 nil)",
			"      pos",
			"      (substring s-ws pos (string-length s-ws)))))",
		},
		"\n",
	)
}

// Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline.
// !caps: (!fs-ro !exec)
func xatVerifyCliO2(cliBin any, comp any, lp any, bpCli any, expOut any) (any, any) {
	if (alEqual(cliBin, "") || (xatStatExists(cliBin) == nil)) {
		return nil, "cli-o2:skip"
	} else {
		ok1, out1, err1 := xatExecCheck(
	[]any{cliBin, "--native-compiler", comp, "--file", lp, "-O2", "--out-elf", bpCli},
	"",
	"Phase8 cli -O2 build",
)
		if (ok1 == nil) {
			return alCat("Phase8 cli -O2 build failed: ", out1), "cli-o2:FAIL"
		} else {
			ok2, out2, err2 := xatExecCheck([]any{bpCli, "--call", "o2-run-all"}, "", "Phase8 cli -O2 run")
			if ((ok2 == nil) || (!(alEqual(xatTrim(out2), expOut)))) {
				return alCat("Phase8 cli -O2 parity mismatch:\n  GOT=", xatTrim(out2), "\n  EXP=", expOut), "cli-o2:FAIL"
			} else {
				return nil, "cli-o2:PASS"
			}
		}
	}
}

// Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump.
// !caps: (!io !fs !exec)
func xatRunPhase8(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	lp := xatPathJoin(td, "p8_o2.aln")
	bp1 := xatPathJoin(td, "p8_o1_elf")
	bp2 := xatPathJoin(td, "p8_o2_elf")
	bpCli := xatPathJoin(td, "p8_cli_o2_elf")
	writeFile(lp, xatP8O2Src())
	ce1 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase8 -O1")
	ce2 := xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase8 -O2")
	ce := xatFirstErr([]any{ce1, ce2})
	if (!(ce == nil)) {
		return ce
	} else {
		eBin := xatFirstErr([]any{xatCheckLddStatic(bp2, "Phase8 -O2 ELF64"), xatCheckObjdumpElf(bp2, "Phase8 -O2 ELF64")})
		if (!(eBin == nil)) {
			return eBin
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "o2-run-all"}, "", "Phase8 -O1 run")
			if (ok1 == nil) {
				return out1
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "o2-run-all"}, "", "Phase8 -O2 run")
				if (ok2 == nil) {
					return out2
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if (!(alEqual(s1, s2))) {
						return alCat("Phase8 -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2)
					} else {
						ok1g, out1g, err1g := xatExecCheck([]any{bp1, "--gc-size", "65536", "--call", "o2-run-all"}, "", "Phase8 -O1 GC64K")
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat("Phase8 -O1 GC64K mismatch: ", out1g)
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"},
	"",
	"Phase8 -O2 GC64K",
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat("Phase8 -O2 GC64K mismatch: ", out2g)
							} else {
								eCli, sCli := xatVerifyCliO2(cliBin, comp, lp, bpCli, s1)
								if (!(eCli == nil)) {
									return eCli
								} else {
									gcN := xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
									ms := xatMsSince(t0)
									print(alCat("  [PASS] Phase 8 (", alStr(ms), " ms): ", "-O1 == -O2 exact parity + ", xatObjdumpNote(), " + GC64K(", alStr(gcN), "): ", "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, ", sCli))
									return nil
								}
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops.
func xatP9TypesSrc() any {
	return stringJoin(
		[]any{
			"(defstruct pt2 (x i64) (y i64))",
			"(defstruct vec3 (x f64) (y f64) (z f64))",
			"(defstruct box1 (val i64))",
			"(defstruct leg2 (a b))",
			"(struct seg (s str) (a i64) (b i64))",
			"(defun p9-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))",
			"(defun-local p9-str-sum ((s str) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (p9-str-sum s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
			"(defun p9-dot3 ((a vec3) (b vec3)) -> f64",
			"  (f64+ (f64* (vec3-x a) (vec3-x b))",
			"        (f64+ (f64* (vec3-y a) (vec3-y b))",
			"              (f64* (vec3-z a) (vec3-z b)))))",
			"(def- p9-f64-overload ((a vec3) (b vec3)) -> f64",
			"  (+ (* (vec3-x a) (vec3-x b)) (* (vec3-y a) (vec3-y b)) (* (vec3-z a) (vec3-z b))))",
			"(def- p9-f64-ops ((x f64) (y f64))",
			"  (list (int (+ x y)) (int (- x y)) (int (* x y)) (int (/ x y))",
			"        (< x y) (> x y) (= x y)",
			"        (if (< x y) 11 12)",
			"        (if (> x y) 21 22)",
			"        (if (= x x) 31 32)",
			"        (if (= x y) 41 42)))",
			"(defun p9-pair-sum ((p pair)) -> i64 (fx+ (car p) (cdr p)))",
			"(defun p9-vec-second ((v vec)) -> i64 (vec-ref v 2))",
			"(defun-local p9-f64vec-sum ((fv f64-vec) (i i64) (n i64) (acc f64)) -> f64",
			"  (if (fx>= i n) acc",
			"    (p9-f64vec-sum fv (fx+ i 1) n (f64+ acc (f64-vec-ref fv i)))))",
			"(defun p9-typed-lets ((n i64)) -> i64",
			"  (let (((x i64) (fx+ n 5))",
			"        ((y f64) (f64 3)))",
			"    (let* (((a i64) (fx* x 2))",
			"           ((b f64) (f64+ (f64 a) y)))",
			"      (f64->int b))))",
			"(defun p9-vec-arities ()",
			"  (let* ((v0 (vec))",
			"         (v1a (vec 10)) (v1b (vec (fx+ 5 5)))",
			"         (v2a (vec 1 2)) (v2b (vec (fx+ 0 1) (fx+ 1 1)))",
			"         (v3a (vec 1 2 3)) (v3b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2)))",
			"         (v4a (vec 1 2 3 4)) (v4b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2)))",
			"         (v5a (vec 1 2 3 4 5)) (v5b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3)))",
			"         (v6a (vec 1 2 3 4 5 6)) (v6b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3) (fx+ 3 3))))",
			"    (list (vec-len v0) (vec-ref v1a 0) (vec-ref v1b 0)",
			"          (vec-ref v2a 1) (vec-ref v2b 1)",
			"          (vec-ref v3a 2) (vec-ref v3b 2)",
			"          (vec-ref v4a 3) (vec-ref v4b 3)",
			"          (vec-ref v5a 4) (vec-ref v5b 4)",
			"          (vec-ref v6a 5) (vec-ref v6b 5))))",
			"(defun-local p9-churn-loop ((i i64) (acc i64)) -> i64",
			"  (if (fx<= i 0) acc",
			"    (let* (((p pt2) (make-pt2 i (fx+ i 1)))",
			"           ((b box1) (make-box1 (pt2-x p)))",
			"           ((v vec) (vec i (pt2-y p) (box1-val b))))",
			"      (p9-churn-loop (fx- i 1) (fx+ acc (fx+ (vec-ref v 0) (vec-ref v 2)))))))",
			"(defun p9-f64-cmp ()",
			"  (list (f64< (f64 1) (f64 2)) (f64> (f64 1) (f64 2)) (f64= (f64 5) (f64 5))",
			"        (if (f64< (f64 2) (f64 5)) 11 22)",
			"        (if (f64> (f64 2) (f64 5)) 11 22)",
			"        (if (f64= (f64 5) (f64 5)) 33 44)))",
			"(defun p9-preds ((n i64))",
			"  (let ((anyv (if (fx= (p9-add-i64 n 2) 5) \"hi\" 0)))",
			"    (list (stringp \"ok\") (stringp anyv)",
			"          (vecp (make-pt2 1 2)) (pairp (cons 1 2))",
			"          (f64p (f64 1)) (numberp 42) (numberp anyv))))",
			"(defun p9-opt-checks ((x i64)) -> i64",
			"  (let ((dead (cons x 99))",
			"        (p (cons (fx+ x 0) (fx* 1 20)))",
			"        (k (fx* x 1))",
			"        (z (fx* x 0)))",
			"    (let* ((a x)",
			"           (b a)",
			"           (dead2 (vec a b 3))",
			"           (c (if (not (fx< b 5)) (vec-ref (vec 100 b 300) 1) 999))",
			"           (d (if (null (fx= b 10)) 888 (vec-len (vec b 1 2 3))))",
			"           (e (fx+ (car (cons c 0)) (cdr (cons 0 d)))))",
			"      (fx+ (fx+ (car p) (cdr p))",
			"           (fx+ (fx+ k z)",
			"                (fx+ e (fx+ (if (not nil) 7 8) (if (not t) 7 8))))))))",
			"(def- p9-mv-pair ((x i64)) (values (+ x 10) (* x 2)))",
			"(def- p9-poly-static ((s str) (v vec) (sg seg) (m map) (sl slice) (fv f64-vec) (pr pair) (ls list))",
			"  (let* (((m0 map) (map))",
			"         ((m2 map) (put m 'k4 40))",
			"         ((m3 map) (del m2 'k1))",
			"         ((v2 vec) (put v 1 88))",
			"         ((sg2 vec) (put sg 2 99))",
			"         ((n0 i64) 55)",
			"         ((x0 f64) (f64 3))",
			"         ((sy sym) 'bar))",
			"    (list",
			"      (list (len s) (len v) (len sg) (len m0) (len m) (len sl) (len fv) (len pr) (len ls))",
			"      (list (at s 1) (at v 2) (at sg 3) (at sl 1) (int (at fv 2)) (at pr 1) (at ls 2))",
			"      (list (len m2) (get m2 'k4) (has m 'k1) (has m3 'k1) (len m3) (at v2 1) (at sg2 2) (seg-a sg))",
			"      (list (str n0) (str x0) (str 'ok) (str sl) (str s))",
			"      (list (sym \"foo\") (sym (slice s 1 4)) (sym sy))",
			"      (list (int x0) (int \"123\") (int n0))",
			"      (list (cat) (cat \"x\") (cat \"a\" \"b\") (cat \"a\" \"b\" \"c\" \"d\"))",
			"      (list (sub s 1 4) (byte s 0)))))",
			"(def- p9-slice-escape ((s str) (i i64) (j i64) (m map))",
			"  (list (sym (slice s i j)) (str (slice s i j)) (get m (slice s i j))))",
			"(def- p9-dyn-ops (c i m)",
			"  (list (len c) (at c i) (str i) (sym \"DynSym\") (int \"42\")",
			"        (len (put m 'z 99)) (funcall len c) (apply cat (list \"a\" \"b\" \"c\"))))",
			"(def p9-run-all ()",
			"  (let* (((va vec3) (make-vec3 (f64 3) (f64 4) (f64 0)))",
			"         ((vb vec3) (make-vec3 (f64 3) (f64 4) (f64 12)))",
			"         ((d f64) (p9-dot3 va vb))",
			"         ((fv f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
			"         (sl (slice \"abcdef\" 1 5))",
			"         (lg (make-leg2 13 29))",
			"         ((sg seg) (make-seg \"abcdef\" 1 4))",
			"         ((m1 map) (map 'k1 10 'k2 20 'k3 30))",
			"         ((ms map) (map (slice \"xxbcdyy\" 2 5) 77 (slice \"qqefzz\" 2 4) 88))",
			"         (v3 (vec 10 20 30))",
			"         (pr (cons 11 (cons 22 nil)))",
			"         (ls (list 11 22 33)))",
			"    (bind (u v) (p9-mv-pair 7)",
			"      (list",
			"        (p9-add-i64 19 23)",
			"        (p9-str-sum \"ABC\" 0 (len \"ABC\") 0)",
			"        (f64->int (f64sqrt d))",
			"        (p9-pair-sum (cons 17 25))",
			"        (p9-typed-lets 10)",
			"        (p9-vec-arities)",
			"        (p9-churn-loop 3000 0)",
			"        (p9-f64-cmp)",
			"        (f64->int (p9-f64vec-sum fv 0 4 (f64 0)))",
			"        (list (slice-ref sl 0) (slice-ref sl 3) (slice-ref sl -1) (slice-ref sl -4))",
			"        (p9-preds 3)",
			"        (p9-opt-checks 10)",
			"        (pt2-x (make-pt2 7 9))",
			"        (if (not nil) 9)",
			"        (if (not t) 9)",
			"        (list (fxand 15 6) (fxor 8 3) (fxxor 12 10) (fxshl 3 4) (fxshr 64 3))",
			"        (fx+ (leg2-a lg) (leg2-b lg))",
			"        (p9-vec-second (make-pt2 33 77))",
			"        (+ u v)",
			"        (int (p9-f64-overload va vb))",
			"        (p9-f64-ops (f64 6) (f64 3))",
			"        (p9-poly-static \"abcdef\" v3 sg m1 sl fv pr ls)",
			"        (p9-slice-escape \"abcdef\" 1 4 ms)",
			"        (list (p9-dyn-ops \"ABCD\" 2 (map 'a 1))",
			"              (p9-dyn-ops v3 1 (map))",
			"              (p9-dyn-ops ls 2 (map 'k 5))",
			"              (p9-dyn-ops sl 0 (map)))))))",
		},
		"\n",
	)
}

// Return 4 negative type-checker cases (arg mismatch, struct mismatch, bad return type, bad builtin arg).
func xatP9ErrCases() any {
	return []any{
		[]any{
			"err1-i64-str",
			"(defun e1-f ((n i64)) -> i64 n)\n(defun xa-cli-main () (e1-f \"bad\"))\n",
		},
		[]any{
			"err2-struct-mismatch",
			"(defstruct pt2 (x i64) (y i64))\n(defstruct box1 (val i64))\n(defun e2-f ((p pt2)) -> i64 (pt2-x p))\n(defun xa-cli-main () (e2-f (make-box1 7)))\n",
		},
		[]any{
			"err3-bad-ret",
			"(defun bad-ret ((x i64)) -> i64 \"nope\")\n(defun xa-cli-main () (bad-ret 1))\n",
		},
		[]any{
			"err4-bad-bi",
			"(defun bad-bi ((n i64)) (string-length n))\n(defun xa-cli-main () (bad-bi 5))\n",
		},
	}
}

// Verify each negative Phase 9 case fails compilation with a `Type error` diagnostic.
// !caps: (!fs !exec)
func xatCheckP9TypeErrs(comp any, td any, cases any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		lbl := alHead(c)
		src := alHead(alTail(c))
		lp := xatPathJoin(td, alCat("p9_", lbl, ".aln"))
		bp := xatPathJoin(td, alCat("p9_", lbl, "_elf"))
		writeFile(lp, src)
		res := sysExec(
			[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", lp, "--out-elf", bp},
			"",
		)
		rc := alHead(res)
		comb := alCat(alHead(alTail(res)), nth(2, res))
		if (rc == 0) {
			return alCat("Phase9 ", lbl, " expected non-zero rc, got 0")
		} else if (xatContains(comb, "Type error") == nil) {
			return alCat("Phase9 ", lbl, " missing 'Type error' in output: ", xatTrunc(comb, 200))
		} else {
			return xatCheckP9TypeErrs(comp, td, alTail(cases))
		}
	}
}

// Phase 9: verify gradual typing, unboxed f64, polymorphic ops across -O1/-O2/GC64K, static type rejects, and the `xat-sec-types-run` security suite.
// !caps: (!io !fs !net !exec !try)
func xatRunPhase9(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	lp := xatPathJoin(td, "p9_types.aln")
	bp1 := xatPathJoin(td, "p9_o1_elf")
	bp2 := xatPathJoin(td, "p9_o2_elf")
	expOut := "(42 198 5 42 33 (0 10 10 2 2 3 3 4 4 5 5 6 6) 9003000 (t nil t 11 22 33) 10 (98 101 101 98) (t t t t t t nil) 69 7 9 nil (6 11 6 48 8) 42 77 31 25 (9 3 18 2 nil t nil 12 21 31 42) ((6 3 4 0 3 4 4 2 3) (98 30 4 99 3 22 33) (4 40 t nil 3 88 99 1) (\"55\" \"3.0\" \"ok\" \"bcde\" \"abcdef\") (foo bcd bar) (3 123 55) (\"\" \"x\" \"ab\" \"abcd\") (\"bcd\" 97)) (bcd \"bcd\" 77) ((4 67 \"2\" dynsym 42 2 4 \"abc\") (3 20 \"1\" dynsym 42 1 3 \"abc\") (3 33 \"2\" dynsym 42 2 3 \"abc\") (4 98 \"0\" dynsym 42 1 4 \"abc\")))"
	writeFile(lp, xatP9TypesSrc())
	ce1 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase9 -O1")
	ce2 := xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase9 -O2")
	ce := xatFirstErr([]any{ce1, ce2})
	if (!(ce == nil)) {
		return ce
	} else {
		eBin := xatFirstErr(
			[]any{
				xatCheckLddStatic(bp1, "Phase9 -O1 ELF64"),
				xatCheckObjdumpElf(bp1, "Phase9 -O1 ELF64"),
				xatCheckLddStatic(bp2, "Phase9 -O2 ELF64"),
				xatCheckObjdumpElf(bp2, "Phase9 -O2 ELF64"),
			},
		)
		if (!(eBin == nil)) {
			return eBin
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "p9-run-all"}, "", "Phase9 -O1 run")
			if (ok1 == nil) {
				return out1
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "p9-run-all"}, "", "Phase9 -O2 run")
				if (ok2 == nil) {
					return out2
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if (!(alEqual(s1, expOut))) {
						return alCat("Phase9 -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", expOut)
					} else if (!(alEqual(s1, s2))) {
						return alCat("Phase9 -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2)
					} else {
						ok1g, out1g, err1g := xatExecCheck([]any{bp1, "--gc-size", "65536", "--call", "p9-run-all"}, "", "Phase9 -O1 GC64K")
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat("Phase9 -O1 GC64K mismatch: ", out1g)
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", "p9-run-all"},
	"",
	"Phase9 -O2 GC64K",
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat("Phase9 -O2 GC64K mismatch: ", out2g)
							} else {
								eTerr := alOr(
									xatCheckP9TypeErrs(comp, td, xatP9ErrCases()),
									func() any {
										return xatSecTypesRun(cfg, td)
									},
								)
								if (!(eTerr == nil)) {
									return eTerr
								} else {
									gcN := xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
									ms := xatMsSince(t0)
									print(alCat("  [PASS] Phase 9 (", alStr(ms), " ms): ", "gradual types + unboxed f64 + vec(0..6) + struct->vec + ", "-O1 == -O2 == GC64K(", alStr(gcN), ") + 4x Type error OK"))
									return nil
								}
							}
						}
					}
				}
			}
		}
	}
}

// Return an opaque `(def hide (x) ...)` helper that defeats constant folding so runtime tag/bounds checks execute.
func xatSecHide() any {
	return "(def hide (x) (car (cdr (list 0 x))))\n"
}

// Return 33 dynamic type/bounds failure cases for string and symbol builtins (D1 regression).
func xatSecD1BadCases() any {
	return []any{
		[]any{"strlen-fixnum", "(string-length (hide 1000))", "Expected string"},
		[]any{"strlen-sym", "(string-length (hide 'abc))", "Expected string"},
		[]any{"strlen-vec", "(string-length (hide (vec 1 2 3)))", "Expected string"},
		[]any{"strlen-nil", "(string-length (hide nil))", "Expected string"},
		[]any{"charcode-fixnum", "(char-code (hide 1000))", "Expected string"},
		[]any{"sref-fixnum", "(string-ref (hide 77) 0)", "Expected string"},
		[]any{"sref-fixnum-var", "(string-ref (hide 77) (hide 0))", "Expected string"},
		[]any{"sref-oob-var", "(string-ref (hide \"abc\") (hide 1000000))", "Index out of bounds"},
		[]any{"sref-oob-neg", "(string-ref (hide \"abc\") (hide -9))", "Index out of bounds"},
		[]any{"sref-oob-const", "(string-ref (hide \"abc\") 100)", "Index out of bounds"},
		[]any{"sref-badidx", "(string-ref (hide \"abc\") (hide 'x))", "Expected integer"},
		[]any{
			"chcode-sref-oob",
			"(char-code (string-ref (hide \"abc\") (hide 99)))",
			"Index out of bounds",
		},
		[]any{
			"chcode-sref-oob-const",
			"(char-code (string-ref (hide \"abc\") 99))",
			"Index out of bounds",
		},
		[]any{"chcode-sref-tag", "(char-code (string-ref (hide 5) (hide 0)))", "Expected string"},
		[]any{"chcode-sref-tag-const", "(char-code (string-ref (hide 5) 0))", "Expected string"},
		[]any{"eqat-fixnum", "(string-eq-at (hide 1000) 0 \"a\")", "Expected string"},
		[]any{"eqat-needle", "(string-eq-at \"abc\" 0 (hide 1000))", "Expected string"},
		[]any{"find-fixnum", "(string-find (hide 1000) \"a\" 0)", "Expected string"},
		[]any{"find-needle-sym", "(string-find \"abc\" (hide 'a) 0)", "Expected string"},
		[]any{"sub-fixnum", "(sub (hide 1000) 0 1)", "Expected string"},
		[]any{"sub-badidx", "(sub (hide \"abc\") (hide 'x) 1)", "Expected integer"},
		[]any{"cat2-fixnum", "(cat \"a\" (hide 1000))", "Expected string"},
		[]any{"cat2-sym", "(cat (hide 'abc) \"\")", "Expected string"},
		[]any{"cat1-fixnum", "(cat (hide 1000))", "Expected string"},
		[]any{"cat3-sym", "(cat \"a\" \"b\" (hide 'sym))", "Expected string"},
		[]any{"sappend1-fixnum", "(string-append (hide 1000))", "Expected string"},
		[]any{"downcase-fixnum", "(string-downcase (hide 1000))", "Expected string"},
		[]any{"tosym-fixnum", "(string-to-symbol (hide 1000))", "Expected string"},
		[]any{"tonum-fixnum", "(string-to-number (hide 1000))", "Expected string"},
		[]any{"sym2str-fixnum", "(symbol-to-string (hide 1000))", "Runtime type error"},
		[]any{"sym2str-str", "(symbol-to-string (hide \"abc\"))", "Runtime type error"},
		[]any{"elt-str-badidx", "(elt (hide \"abc\") (hide 'x))", "Expected integer"},
		[]any{"funcall-strlen", "(funcall (hide string-length) (hide 1000))", "Expected string"},
	}
}

// Wrap a list of test expressions into numbered `(def sN () ...)` functions with inferred or forced capability annotations.
func xatSecFnDefsCaps(cases any, idx any, forceCaps any, acc any) any {
	if (cases == nil) {
		return stringJoin(reverse(acc), "\n")
	} else {
		body := nth(1, alHead(cases))
		caps := func() any {
			if (!(alEqual(forceCaps, ""))) {
				return forceCaps
			} else if (alTruthy(xatContains(body, "print \"S\"")) || alTruthy(xatContains(body, "(shp-"))) {
				return " (!io !dyn)"
			} else if (alTruthy(xatContains(body, "(print ")) || alTruthy(xatContains(body, "(sk6 "))) {
				return " !io"
			} else if alTruthy(xatContains(body, "(xa-try ")) {
				return " !try"
			} else if alTruthy(xatContains(body, "(xa-jit-call ")) {
				return " !jit"
			} else {
				return ""
			}
		}()
		return xatSecFnDefsCaps(
			alTail(cases),
			alWrap((idx + 1)),
			forceCaps,
			alCons(alCat("(def s", alStr(idx), " ()", caps, " ", body, ")"), acc),
		)
	}
}

// Wrap test cases into numbered `(def sN () ...)` functions with automatically inferred capability annotations.
func xatSecFnDefs(cases any, idx any, acc any) any {
	return xatSecFnDefsCaps(cases, idx, "", acc)
}

// Invoke every generated `sN` error case in a compiled binary and assert non-zero exit with its expected diagnostic.
// !caps: !exec
func xatSecRunBad(bin any, cases any, idx any, label any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		e := xatExpectFailTokens(
			[]any{bin, "--call", alCat("s", alStr(idx))},
			[]any{nth(2, c)},
			alCat(label, " ", alHead(c)),
		)
		if (e == nil) {
			return xatSecRunBad(bin, alTail(cases), alWrap((idx + 1)), label)
		} else {
			return e
		}
	}
}

// Return the positive D1 string-builtin fixture verifying valid dynamic string operations succeed.
func xatSecOkSrc() any {
	return alCat(xatSecHide(), "(def ok1 () (list (string-length (hide \"abc\")) (char-code (hide \"A\")) (string-ref (hide \"abc\") 1)", " (string-ref (hide \"abc\") (hide -1)) (cat (hide \"a\") \"b\" (hide \"c\")) (cat (hide \"x\"))", " (sub (hide \"abcdef\") 1 3) (symbol-to-string (hide 'foo)) (symbol-to-string (hide nil))", " (string-downcase (hide \"AbC\")) (string-to-symbol (hide \"q\")) (string-to-number (hide \"42\"))", " (string-eq-at (hide \"abc\") 1 (hide \"bc\")) (string-find (hide \"abcabc\") (hide \"ca\") 0)", " (char-code (string-ref (hide \"xyz\") 1)) (elt (hide \"abc\") 2) (len (hide \"abcd\"))))\n")
}

// Strip trailing `Backtrace:` lines from stderr so -O1 and -O2 error diagnostics compare cleanly.
func xatSecCutBt(s any) any {
	i := stringFind(s, "Backtrace:", 0)
	if (i < 0) {
		return s
	} else {
		return xatTrim(alSub(s, 0, i))
	}
}

// Execute one function (optionally under 64KB GC) and format `rc=... out=... err=...` for differential comparison.
// !caps: !exec
func xatSecRun1(bin any, fn any, gc any) any {
	argv := func() any { if alTruthy(gc) { return []any{bin, "--gc-size", "65536", "--call", fn} }; return []any{bin, "--call", fn} }()
	res := sysExec(argv, "")
	return alCat("rc=", alStr(alHead(res)), " out=", xatTrim(alHead(alTail(res))), " err=", xatSecCutBt(xatTrim(nth(2, res))))
}

// Write a temporary `.aln` snippet and compile it at -O1 or -O2, returning `(err bin-path)`.
// !caps: (!fs !net !exec)
func xatSecCompile(dm any, comp any, td any, tag any, src any, o2 any) (any, any) {
	lp := xatPathJoin(td, alCat("sec_", tag, ".aln"))
	bp := xatPathJoin(
		td,
		alCat("sec_", tag, func() any { if alTruthy(o2) { return "_o2" }; return "_o1" }()),
	)
	e := func() any {
		writeFile(lp, src)
		return xatDmCompileElf(
			dm,
			comp,
			lp,
			bp,
			o2,
			alCat("SecTypes ", tag, func() any { if alTruthy(o2) { return " -O2" }; return " -O1" }()),
		)
	}()
	return e, bp
}

// Compile and run all 33 D1 string-builtin runtime tag/bounds failure cases at -O1 or -O2.
// !caps: (!fs !net !exec)
func xatSecD1One(dm any, comp any, td any, o2 any) any {
	label := func() any { if alTruthy(o2) { return "SecD1 -O2" }; return "SecD1 -O1" }()
	cases := xatSecD1BadCases()
	e, bp := xatSecCompile(
	dm,
	comp,
	td,
	func() any { if alTruthy(o2) { return "d1o2" }; return "d1o1" }(),
	alCat(xatSecHide(), xatSecFnDefs(cases, 0, nil), "\n"),
	o2,
)
	if (!(e == nil)) {
		return e
	} else {
		r := xatSecRunBad(bp, cases, 0, label)
		xatSafeUnlink(bp)
		return r
	}
}

// Compile and verify the D1 valid-string fixture matches expected output under normal and 64KB GC.
// !caps: (!fs !net !exec)
func xatSecD1OkOne(dm any, comp any, td any, o2 any, exp any) any {
	e, bp := xatSecCompile(
	dm,
	comp,
	td,
	func() any { if alTruthy(o2) { return "d1ko2" }; return "d1ko1" }(),
	xatSecOkSrc(),
	o2,
)
	if (!(e == nil)) {
		return e
	} else {
		got := xatSecRun1(bp, "ok1", nil)
		gotg := xatSecRun1(bp, "ok1", true)
		_u := xatSafeUnlink(bp)
		if (!(alEqual(got, exp))) {
			return alCat("SecD1 valid-string results ", func() any { if alTruthy(o2) { return "-O2" }; return "-O1" }(), " mismatch got=", got, " exp=", exp)
		} else if (!(alEqual(gotg, exp))) {
			return alCat("SecD1 valid-string results GC64K mismatch got=", gotg)
		} else {
			return nil
		}
	}
}

// D2 -- unbound variables
// Return 7 unbound-variable cases (including dead branches and dead `let` bindings) that must fail compilation.
func xatSecD2UnboundCases() any {
	return []any{
		[]any{"read", "(def p () (list 1 undefined-zzz))"},
		[]any{"strlen", "(def p () (string-length undefined-zzz))"},
		[]any{"call", "(def p () (undefined-fn-zzz 1 2))"},
		[]any{"later-fn-body", "(def a () (b))\n(def b () nope-zzz)\n"},
		[]any{"dead-if", "(def p () (if nil undefined6 1))"},
		[]any{"dead-let", "(def p () (let ((x undefined9)) 1))"},
		[]any{"dead-let-fn", "(def p () (let ((f undefined13)) 1))"},
	}
}

// Return the expected unbound symbol names corresponding to `xat-sec-d2-unbound-cases`.
func xatSecD2Names() any {
	return []any{
		"undefined-zzz",
		"undefined-zzz",
		"undefined-fn-zzz",
		"nope-zzz",
		"undefined6",
		"undefined9",
		"undefined13",
	}
}

// Verify every D2 unbound-variable case fails at both -O1 and -O2 with `Unbound variable: <name>`.
// !caps: (!fs !net !exec)
func xatSecD2BadLoop(dm any, comp any, td any, cases any, names any, idx any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		lp := xatPathJoin(td, alCat("sec_unb", alStr(idx), ".aln"))
		bp := xatPathJoin(td, alCat("sec_unb", alStr(idx), "_elf"))
		writeFile(lp, nth(1, c))
		e2 := xatDmExpectFailTokens(
			dm,
			comp,
			lp,
			bp,
			nil,
			[]any{alCat("Unbound variable: ", alHead(names))},
			alCat("SecD2 -O1 ", alHead(c)),
		)
		e3 := xatDmExpectFailTokens(
			dm,
			comp,
			lp,
			bp,
			true,
			[]any{alCat("Unbound variable: ", alHead(names))},
			alCat("SecD2 -O2 ", alHead(c)),
		)
		e := xatFirstErr([]any{e2, e3})
		if (e == nil) {
			return xatSecD2BadLoop(dm, comp, td, alTail(cases), alTail(names), alWrap((idx + 1)))
		} else {
			return e
		}
	}
}

// Return the positive D2 fixture verifying forward function references, mutual recursion, and `cond` `else`/`otherwise` still work.
func xatSecD2OkSrc() any {
	return alCat("(def read-later () (+ (later-val) 1))\n", "(def make-41 () 41)\n", "(def later-val () 10)\n", "(def even-p (n) (if (= n 0) t (odd-p (- n 1))))\n", "(def odd-p (n) (if (= n 0) nil (even-p (- n 1))))\n", "(def sec-ok () (list (read-later) (make-41) (even-p 10) (let ((f (lambda (x) (+ x (later-val))))) (f 1))", " (cond ((= 1 2) 'a) (else 'b)) (cond ((= 1 2) 'a) (otherwise 'c))))\n")
}

// Return pure-mode rejection cases (`defvar`, `setq`, `while`) tested alongside D2.
func xatSecD2PureRejSrc() any {
	return []any{
		[]any{"defvar", "(defvar g 1)\n(def f () g)\n"},
		[]any{"setq", "(def f () (let ((x 1)) (setq x 2) x))\n"},
		[]any{"while", "(def f () (while t 1))\n"},
	}
}

// Verify D2 pure-mode reject cases fail compilation with `Pure error` at -O1 or -O2.
// !caps: (!fs !net !exec)
func xatSecD2PureRejLoop(dm any, comp any, td any, cases any, o2 any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		lp := xatPathJoin(td, alCat("sec_prej_", alHead(c), ".aln"))
		bp := xatPathJoin(td, alCat("sec_prej_", alHead(c), "_elf"))
		writeFile(lp, nth(1, c))
		e := xatDmExpectFailTokens(
			dm,
			comp,
			lp,
			bp,
			o2,
			[]any{"Pure error"},
			alCat("SecD2 pure-reject ", alHead(c), func() any { if alTruthy(o2) { return " -O2" }; return " -O1" }()),
		)
		if (e == nil) {
			return xatSecD2PureRejLoop(dm, comp, td, alTail(cases), o2)
		} else {
			return e
		}
	}
}

// Verify D2 positive forward-reference/mutual-recursion execution and pure-mode rejects at -O1 or -O2.
// !caps: (!fs !net !exec)
func xatSecD2OkOne(dm any, comp any, td any, o2 any) any {
	e, bp := xatSecCompile(
	dm,
	comp,
	td,
	func() any { if alTruthy(o2) { return "d2o2" }; return "d2o1" }(),
	xatSecD2OkSrc(),
	o2,
)
	if (!(e == nil)) {
		return e
	} else {
		got := xatSecRun1(bp, "sec-ok", nil)
		_u := xatSafeUnlink(bp)
		if (!(alEqual(got, "rc=0 out=(11 41 t 11 b c) err="))) {
			return alCat("SecD2 valid forward refs/mutual-rec ", func() any { if alTruthy(o2) { return "-O2" }; return "-O1" }(), " got ", got)
		} else {
			return xatSecD2PureRejLoop(dm, comp, td, xatSecD2PureRejSrc(), o2)
		}
	}
}

// Verify unbound variables and D1 string tag errors inside `xa-jit-sandbox` return clean error vectors.
// !caps: (!fs !exec)
func xatSecD2Sandbox(comp any, td any) any {
	lp := xatPathJoin(td, "sec_sbx.aln")
	writeFile(
		lp,
		"(def p1 () !jit (xa-jit-sandbox '((def f (x) (string-length undefined-zzz))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (string-length (h 1000)))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def h (x) (car (cdr (list 0 x)))) (def f (x) (cat \"\" (h 'some-symbol-name)))) \"f\" (list 9) \"none\" 1048576 100000))\n",
	)
	return xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{comp, "--jit-aln", lp, "--call", "p1"},
				[]any{"Unbound variable: undefined-zzz"},
				"SecD2 sandbox unbound",
			),
			xatExpectOkTokens(
				[]any{comp, "--jit-aln", lp, "--call", "p2"},
				[]any{"Expected string"},
				"SecD1 sandbox string-length(fixnum)",
			),
			xatExpectOkTokens(
				[]any{comp, "--jit-aln", lp, "--call", "p3"},
				[]any{"Expected string"},
				"SecD1 sandbox cat(symbol)",
			),
		},
	)
}

// Verify cross-module XAO linking accepts valid cross-unit calls and rejects undefined variables.
// !caps: (!io !fs !exec)
func xatSecD2Xao(linker any, comp any, td any) any {
	if ((linker == nil) || alEqual(linker, "") || (xatStatExists(linker) == nil)) {
		return nil
	} else {
		xa := xatPathJoin(td, "sec_xa.aln")
		xb := xatPathJoin(td, "sec_xb.aln")
		xm := xatPathJoin(td, "sec_xao.manifest")
		xc := xatPathJoin(td, "sec_xao_cache")
		xe := xatPathJoin(td, "sec_xao_elf")
		writeFile(xa, "(defun counter () 5)\n")
		writeFile(xb, "(defun xa-cli-main () (counter))\n")
		writeFile(xm, alCat(xa, "\n", xb, "\n"))
		okRes := sysExec(
			[]any{linker, "--manifest", xm, "--out-elf", xe, "--compiler", comp, "--cache-dir", xc},
			"",
		)
		if (!(alHead(okRes) == 0)) {
			return alCat("SecD2 xao cross-module link failed: ", xatTrunc(alCat(alHead(alTail(okRes)), nth(2, okRes)), 200))
		} else {
			run := sysExec([]any{xe}, "")
			if (!(alHead(run) == 5)) {
				return alCat("SecD2 xao cross-module read expected rc=5 got ", alStr(alHead(run)))
			} else {
				writeFile(xb, "(defun xa-cli-main () zzz-nowhere)\n")
				return xatExpectFailTokens(
					[]any{
						linker,
						"--manifest",
						xm,
						"--out-elf",
						xatPathJoin(td, "sec_xao_elf2"),
						"--compiler",
						comp,
						"--cache-dir",
						xatPathJoin(td, "sec_xao_cache2"),
					},
					[]any{"Unbound variable", "zzz-nowhere"},
					"SecD2 xao undefined var rejected",
				)
			}
		}
	}
}

// D3 -- -O2 slice bounds parity
// Return 20 slice bounds, trapping, and valid-slice parity cases comparing -O1 and -O2.
func xatSecD3Cases() any {
	return []any{
		[]any{
			"neg-start",
			"(slice-to-string (slice \"abcdef\" (hide -2) (hide 5)))",
			"Index out of bounds",
		},
		[]any{
			"neg-start-far",
			"(slice-to-string (slice \"abcdef\" (hide -100) (hide 3)))",
			"Index out of bounds",
		},
		[]any{
			"end-past-len",
			"(slice-to-string (slice \"abcdef\" (hide 2) (hide 100)))",
			"Index out of bounds",
		},
		[]any{
			"reversed",
			"(slice-to-string (slice \"abcdef\" (hide 4) (hide 2)))",
			"Index out of bounds",
		},
		[]any{"str-form", "(str (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"},
		[]any{"sym-form", "(sym (slice \"abcdef\" (hide 5) (hide 2)))", "Index out of bounds"},
		[]any{"get-form", "(get (map) (slice \"abcdef\" (hide -1) (hide 2)))", "Index out of bounds"},
		[]any{
			"slice-eq-form",
			"(slice-eq (slice \"abcdef\" (hide 3) (hide 1)) \"ab\")",
			"Index out of bounds",
		},
		[]any{
			"unused-sink",
			"(let* ((sl (slice \"abcdef\" (hide 4) (hide 2)))) 7)",
			"Index out of bounds",
		},
		[]any{
			"untaken-branch",
			"(let ((sl (slice \"abcdef\" (hide -1) (hide 2)))) (if (hide nil) (slice-to-string sl) 0))",
			"Index out of bounds",
		},
		[]any{
			"sink-bad-then-print",
			"(let* ((sl (slice \"abcdef\" (hide 1) (hide 9)))) (progn (print \"SIDE-EFFECT\") (slice-to-string sl)))",
			"Index out of bounds",
		},
		[]any{
			"slice-of-slice-oob",
			"(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 2) (hide 9)))",
			"Index out of bounds",
		},
		[]any{"non-string-src", "(slice-to-string (slice (hide 5) 0 1))", "Expected string"},
		[]any{"valid-str", "(str (slice \"abcdef\" (hide 1) (hide 4)))", "bcd"},
		[]any{"valid-sym", "(sym (slice \"abcdef\" (hide 1) (hide 3)))", "bc"},
		[]any{"valid-empty", "(slice-to-string (slice \"abcdef\" (hide 3) (hide 3)))", "\"\""},
		[]any{
			"valid-slice-of-slice",
			"(slice-to-string (slice (slice \"abcdef\" 1 5) (hide 1) (hide 3)))",
			"cd",
		},
		[]any{
			"valid-sink",
			"(let* ((sl (slice \"abcdef\" (hide 1) (hide 4)))) (list (slice-to-string sl) (slice-eq sl \"bcd\")))",
			"bcd",
		},
		[]any{"rebind-after-slice", "(f-ig (hide \"hello world\") (hide 1))", "ello"},
		[]any{
			"sibling-fx-trap",
			"(xa-try (lambda () (f-sib \"hello\" (hide \"x\") 3)))",
			"Index out of bounds",
		},
	}
}

// Return helper defs testing index rebinding after `slice` and sibling `fx+` traps.
func xatSecD3ExtraDefs() any {
	return alCat("(def f-ig (s i) (let ((sl (slice s i 5))) (let ((i 9)) (list i (str sl)))))\n", "(def f-sib (s i j) (let ((sl (slice s i j)) (k (fx+ i 1))) (cons k (str sl))))\n")
}

// Run every case in a parity suite on -O1, -O2, and -O2 GC64K and assert exact rc/stdout/stderr identity.
// !caps: !exec
func xatSecD3Cmp(b1 any, b2 any, cases any, idx any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		fn := alCat("s", alStr(idx))
		r1 := xatSecRun1(b1, fn, nil)
		r2 := xatSecRun1(b2, fn, nil)
		r2g := xatSecRun1(b2, fn, true)
		if (!(alEqual(r1, r2))) {
			return alCat("SecD3 -O1 != -O2 for ", alHead(c), ": O1=", xatTrunc(r1, 120), " O2=", xatTrunc(r2, 120))
		} else if (!(alEqual(r1, r2g))) {
			return alCat("SecD3 -O1 != -O2 GC64K for ", alHead(c), ": O1=", xatTrunc(r1, 120), " O2g=", xatTrunc(r2g, 120))
		} else if (!(alTruthy(xatContains(r1, nth(2, c))))) {
			return alCat("SecD3 ", alHead(c), " missing '", nth(2, c), "' in ", xatTrunc(r1, 120))
		} else if (alTruthy(xatContains(alHead(c), "then-print")) && alTruthy(xatContains(r1, "SIDE-EFFECT"))) {
			return alCat("SecD3 slice bounds error must precede later side effects: ", xatTrunc(r1, 120))
		} else {
			return xatSecD3Cmp(b1, b2, alTail(cases), alWrap((idx + 1)))
		}
	}
}

// Compile a parity case list at -O1 and -O2 with explicit capabilities and run differential comparison.
// !caps: (!fs !net !exec)
func xatSecParCaps(dm any, comp any, td any, tag any, prefix any, forceCaps any, cases any) any {
	src := alCat(prefix, xatSecFnDefsCaps(cases, 0, forceCaps, nil), "\n")
	e1, b1 := xatSecCompile(dm, comp, td, alCat(tag, "o1"), src, nil)
	if (!(e1 == nil)) {
		return e1
	} else {
		e2, b2 := xatSecCompile(dm, comp, td, alCat(tag, "o2"), src, true)
		if (!(e2 == nil)) {
			xatSafeUnlink(b1)
			return e2
		} else {
			r := xatSecD3Cmp(b1, b2, cases, 0)
			xatSafeUnlink(b1)
			xatSafeUnlink(b2)
			return r
		}
	}
}

// Compile a parity case list at -O1 and -O2 with inferred capabilities and run differential comparison.
// !caps: (!fs !net !exec)
func xatSecPar(dm any, comp any, td any, tag any, prefix any, cases any) any {
	return xatSecParCaps(dm, comp, td, tag, prefix, "", cases)
}

// Run the D3 slice-bounds -O1/-O2/GC64K differential suite.
// !caps: (!fs !net !exec)
func xatSecD3(dm any, comp any, td any) any {
	return xatSecPar(dm, comp, td, "d3", alCat(xatSecHide(), xatSecD3ExtraDefs()), xatSecD3Cases())
}

// -O1 == -O2 for sunk slices with plain lexical atoms (the let-sink / __xa_slice_chk path), shadowed
// slice consumers, trapping siblings, and non-foldable traps the optimizer must not delete/move.
// Return helpers exercising let-sunk slices (`__xa_slice_chk`), inner rebindings, and shadowed slice consumers.
func xatSecSinkDefs() any {
	return alCat("(def sk1 (s i j) (let ((v (slice s i j))) (slice-to-string v)))\n", "(def sk2 (s i j) (let ((v (slice s i j))) (str v)))\n", "(def sk3 (s i j) (let ((v (slice s i j))) (slice-to-symbol v)))\n", "(def sk4 (s i j) (let* ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n", "(def sk5 (s i j) (let ((v (slice s i j)) (w (car i))) (slice-to-string v)))\n", "(def sk6 (s i j) !io (let ((v (slice s i j))) (progn (print \"SIDE-EFFECT\") (slice-to-string v))))\n", "(def sk7 (s i j) (let ((v (slice s i j))) 7))\n", "(def sk8 (s i j) (let ((v (slice s i j))) (if (< i 0) 0 (slice-to-string v))))\n", "(def sk9 (s i j) (let ((v (slice s i j))) (let ((i 5)) (slice-to-string v))))\n", "(def ska (s i j) (let ((v (slice s i j))) (let* ((i 5) (j 6)) (slice-to-string v))))\n", "(def skb (s i j) (let ((v (slice s i j))) (let ((str (lambda (y) 77))) (str v))))\n", "(def skc (s i j) (let ((v (slice s i j))) (list (slice-to-string v) (slice-eq v \"bcd\"))))\n", "(def skd (s i j) (let ((slice-to-string (lambda (y) 78))) (slice-to-string (slice s i j))))\n", "(def ske (s i j) (let ((v (slice s i j))) (let ((v \"other\")) (slice-to-string v))))\n")
}

// Return 21 parity cases for let-sunk slices ensuring -O2 preserves bounds errors, evaluation order, and shadowing.
func xatSecSinkCases() any {
	return []any{
		[]any{"sk1-ok", "(sk1 \"abcdef\" 1 4)", "bcd"},
		[]any{"sk1-reversed", "(sk1 \"abcdef\" 3 1)", "Index out of bounds"},
		[]any{"sk1-neg", "(sk1 \"abcdef\" -1 3)", "Index out of bounds"},
		[]any{"sk1-past-len", "(sk1 \"abcdef\" 1 100)", "Index out of bounds"},
		[]any{"sk1-nonfix", "(sk1 \"abcdef\" \"x\" 3)", "Index out of bounds"},
		[]any{"sk1-nonstr", "(sk1 5 1 3)", "Expected string"},
		[]any{"sk2-reversed", "(sk2 \"abcdef\" 3 1)", "Index out of bounds"},
		[]any{"sk3-ok", "(sk3 \"abcdef\" 1 3)", "bc"},
		[]any{"sk3-past-len", "(sk3 \"abcdef\" 1 100)", "Index out of bounds"},
		[]any{"sk4-letstar-trap", "(sk4 \"abcdef\" 3 1)", "Index out of bounds"},
		[]any{"sk5-let-sibling-trap", "(sk5 \"abcdef\" 3 1)", "Index out of bounds"},
		[]any{"sk6-bad-then-print", "(sk6 \"abcdef\" 3 1)", "Index out of bounds"},
		[]any{"sk7-unused", "(sk7 \"abcdef\" 3 1)", "Index out of bounds"},
		[]any{"sk8-branch", "(sk8 \"abcdef\" 3 1)", "Index out of bounds"},
		[]any{"sk9-inner-rebind", "(sk9 \"abcdef\" 1 4)", "bcd"},
		[]any{"ska-letstar-rebind", "(ska \"abcdef\" 1 4)", "bcd"},
		[]any{"skb-shadow-str", "(skb \"abcdef\" 1 4)", "77"},
		[]any{"skc-two-uses", "(skc \"abcdef\" 1 4)", "bcd"},
		[]any{"skd-shadow-consumer", "(skd \"abcdef\" 1 4)", "78"},
		[]any{"ske-inner-v", "(ske \"abcdef\" 1 4)", "Expected slice"},
		[]any{"ske-outer-oob", "(ske \"abcdef\" 3 1)", "Index out of bounds"},
	}
}

// the optimizer must keep trapping expressions and effect order in unused/folded positions.
// Return helpers with trapping expressions in unused bindings, `(fx* ... 0)`, `(car (cons ...))`, and ordered I/O.
func xatSecGreadDefs() any {
	return alCat("(def gr2 () (let ((x (car (hide 1)))) 1))\n", "(def gr3 () (let ((x (car (hide 1))) (y 2)) y))\n", "(def gr6 () (let* ((x (car (hide 1)))) 3))\n", "(def gr5 () (let ((x (cons (car (hide 1)) nil))) 10))\n", "(def gr10 () (fx* (car (hide 1)) 0))\n", "(def gr11 () (car (cons 1 (car (hide 1)))))\n", "(def grcp () !io (let ((x (progn (print \"G1\") 5))) (let ((_ (print \"G2\"))) x)))\n")
}

// Return 7 cases ensuring -O2 never drops traps or reorders side effects.
func xatSecGreadCases() any {
	return []any{
		[]any{"dead-let", "(gr2)", "Expected pair"},
		[]any{"dead-let-sibling", "(gr3)", "Expected pair"},
		[]any{"dead-letstar", "(gr6)", "Expected pair"},
		[]any{"dead-let-cons", "(gr5)", "Expected pair"},
		[]any{"fx-times-zero", "(gr10)", "Expected pair"},
		[]any{"car-cons", "(gr11)", "Expected pair"},
		[]any{"let-order-io", "(grcp)", "out=G1\nG2\n5 "},
	}
}

// else/otherwise are catch-all keywords only while unbound as local/parameter/function
// Return helpers shadowing `else` and `otherwise` as parameters or `let` bindings.
func xatSecElseDefs() any {
	return alCat("(def c3 (else) (cond (else 1) (t 2)))\n", "(def l1 () (let ((else nil)) (cond (else 1) (t 2))))\n", "(def l2 () (let ((otherwise nil)) (cond (otherwise 1) (t 2))))\n")
}

// Return 6 cases verifying `else`/`otherwise` act as `cond` catch-alls only when lexically unbound.
func xatSecElseCases() any {
	return []any{
		[]any{"catchall-else", "(cond ((= 1 2) 9) (else 1) (t 2))", "out=1 "},
		[]any{"catchall-otherwise", "(cond ((= 1 2) 9) (otherwise 1) (t 2))", "out=1 "},
		[]any{"let-else-nil", "(l1)", "out=2 "},
		[]any{"let-otherwise-nil", "(l2)", "out=2 "},
		[]any{"param-else-nil", "(c3 nil)", "out=2 "},
		[]any{"param-else-true", "(c3 5)", "out=1 "},
	}
}

// Run the sunk-slice, trap/effect-preservation, and `cond` `else`/`otherwise` -O1/-O2 parity suites.
// !caps: (!fs !net !exec)
func xatSecParExtra(dm any, comp any, td any) any {
	return alOr(
		xatSecPar(dm, comp, td, "sk", alCat(xatSecHide(), xatSecSinkDefs()), xatSecSinkCases()),
		func() any {
			return alOr(
				xatSecParCaps(
					dm,
					comp,
					td,
					"gr",
					alCat(xatSecHide(), xatSecGreadDefs()),
					" !io",
					xatSecGreadCases(),
				),
				func() any {
					return xatSecPar(dm, comp, td, "el", xatSecElseDefs(), xatSecElseCases())
				},
			)
		},
	)
}

// user-defined slice / consumer functions must not be rewritten away at -O2
// !caps: (!fs !net !exec)
func xatSecSliceUserFn(dm any, comp any, td any) any {
	return xatSecPar(
		dm,
		comp,
		td,
		"usl",
		alCat("(def slice (a b c) (cat \"U\" a))\n", "(def f1 (s) (str (slice s 1 2)))\n", "(def f2 (s) (let ((v (slice s 1 2))) (str v)))\n"),
		[]any{
			[]any{"user-slice", "(f1 \"hello\")", "Uhello"},
			[]any{"user-slice-sink", "(f2 \"hello\")", "Uhello"},
		},
	)
}

// Direct calls are arity-checked at compile time (missing args used to be read from leftover registers)
// Return 25 compile-time direct-call arity mismatch cases (builtins, user defs, structs, ADTs, lambdas, top-level).
func xatSecArCases() any {
	return []any{
		[]any{
			"vec-set",
			"(def p () (vec-set (vec 1 2 3) 0))",
			"Arity mismatch: vec-set expects 3 arguments, got 2",
		},
		[]any{"cons", "(def p () (cons 1))", "Arity mismatch: cons expects 2 arguments, got 1"},
		[]any{"cons-many", "(def p () (cons 1 2 3))", "Arity mismatch: cons expects 2 arguments, got 3"},
		[]any{
			"map-put",
			"(def p () (map-put (map) 1))",
			"Arity mismatch: map-put expects 3 arguments, got 2",
		},
		[]any{
			"string-ref",
			"(def p () (string-ref \"abc\"))",
			"Arity mismatch: string-ref expects 2 arguments, got 1",
		},
		[]any{
			"i64-vec-set",
			"(def p () (i64-vec-set (i64-vec-make 2 0) 0))",
			"Arity mismatch: i64-vec-set expects 3 arguments, got 2",
		},
		[]any{"sha256", "(def p () (sha256))", "Arity mismatch: sha256 expects 1 argument, got 0"},
		[]any{
			"hmac-few",
			"(def p () (hmac-sha256 \"k\"))",
			"Arity mismatch: hmac-sha256 expects 2 arguments, got 1",
		},
		[]any{
			"hmac-many",
			"(def p () (hmac-sha256 \"k\" \"m\" \"x\"))",
			"Arity mismatch: hmac-sha256 expects 2 arguments, got 3",
		},
		[]any{
			"string-length",
			"(def p () (string-length))",
			"Arity mismatch: string-length expects 1 argument, got 0",
		},
		[]any{"car", "(def p () (car))", "Arity mismatch: car expects 1 argument, got 0"},
		[]any{
			"fx-many",
			"(def p () (fx- 1 2 3))",
			"Arity mismatch: fx- expects 1 to 2 arguments, got 3",
		},
		[]any{
			"apply-1",
			"(def p () (apply (lambda () 1)))",
			"Arity mismatch: apply expects at least 2 arguments, got 1",
		},
		[]any{"minus-0", "(def p () (-))", "Arity mismatch: - expects at least 1 argument, got 0"},
		[]any{
			"user-few",
			"(def f (a b) (list a b))\n(def p () (f 1))",
			"Arity mismatch: f expects 2 arguments, got 1",
		},
		[]any{
			"user-many",
			"(def f (a b) (list a b))\n(def p () (f 1 2 3))",
			"Arity mismatch: f expects 2 arguments, got 3",
		},
		[]any{
			"user-dead-branch",
			"(def f (a b) a)\n(def p () (if nil (f 1) 2))",
			"Arity mismatch: f expects 2 arguments, got 1",
		},
		[]any{
			"user-inlinable",
			"(def f (a) a)\n(def p () (f))",
			"Arity mismatch: f expects 1 argument, got 0",
		},
		[]any{
			"user-local-def",
			"(def- f (a b) a)\n(def p () (f 1))",
			"Arity mismatch: f expects 2 arguments, got 1",
		},
		[]any{
			"struct-ctor",
			"(struct pt (x i64) (y i64))\n(def p () (make-pt 1))",
			"Arity mismatch: make-pt expects 2 arguments, got 1",
		},
		[]any{
			"struct-accessor",
			"(struct pt (x i64) (y i64))\n(def p () (pt-x))",
			"Arity mismatch: pt-x expects 1 argument, got 0",
		},
		[]any{
			"adt-ctor",
			"(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (Rect 1))",
			"Arity mismatch: rect expects 2 arguments, got 1",
		},
		[]any{
			"adt-accessor",
			"(data Shape (Circle (r i64)) (Rect (w i64) (h i64)))\n(def p () (rect-w))",
			"Arity mismatch: rect-w expects 1 argument, got 0",
		},
		[]any{
			"lambda-body",
			"(def p () (lambda (x) (cons x)))",
			"Arity mismatch: cons expects 2 arguments, got 1",
		},
		[]any{
			"top-level",
			"(print (cons 1))\n(def p () 1)",
			"Arity mismatch: cons expects 2 arguments, got 1",
		},
	}
}

// Verify every compile-time arity case fails at both -O1 and -O2 with the exact expected `Arity mismatch` message.
// !caps: (!fs !net !exec)
func xatSecArLoop(dm any, comp any, td any, cases any, idx any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		lp := xatPathJoin(td, alCat("sec_ar", alStr(idx), ".aln"))
		bp := xatPathJoin(td, alCat("sec_ar", alStr(idx), "_elf"))
		writeFile(lp, nth(1, c))
		e := xatFirstErr(
			[]any{
				xatDmExpectFailTokens(
					dm,
					comp,
					lp,
					bp,
					nil,
					[]any{nth(2, c)},
					alCat("SecArity -O1 ", alHead(c)),
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					lp,
					bp,
					true,
					[]any{nth(2, c)},
					alCat("SecArity -O2 ", alHead(c)),
				),
			},
		)
		if (e == nil) {
			return xatSecArLoop(dm, comp, td, alTail(cases), alWrap((idx + 1)))
		} else {
			return e
		}
	}
}

// valid variadic / optional-looking calls keep working at -O1 and -O2
// !caps: (!fs !net !exec)
func xatSecArOk(dm any, comp any, td any) any {
	return xatSecPar(
		dm,
		comp,
		td,
		"arok",
		"(def f (a b) (list a b))\n",
		[]any{
			[]any{
				"variadics",
				"(list (+) (*) (- 5) (- 10 1 2) (list) (vec) (cat) (string-append \"a\" \"b\" \"c\") (append) (fx- 5) (fx- 5 1))",
				"(0 1 -5 7 nil #() \"\" \"abc\" nil -5 4)",
			},
			[]any{"user-exact", "(f 1 2)", "(1 2)"},
			[]any{"closure-arity-runtime", "(xa-try (lambda () (funcall f 1)))", "Arity mismatch"},
		},
	)
}

// sandbox / JIT: compile-time arity errors come back as #(err ...) with the host alive
// !caps: (!fs !exec)
func xatSecArSandbox(comp any, td any) any {
	lp := xatPathJoin(td, "sec_ar_sbx.aln")
	writeFile(
		lp,
		"(def p1 () !jit (xa-jit-sandbox '((def f (x) (cons 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p2 () !jit (xa-jit-sandbox '((def g (a b) (list a b)) (def f (x) (g 1))) \"f\" (list 9) \"none\" 1048576 100000))\n(def p3 () !jit (xa-jit-sandbox '((def f (x y) (list x y))) \"f\" (list 9) \"none\" 1048576 100000))\n",
	)
	return xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{comp, "--jit-aln", lp, "--call", "p1"},
				[]any{"Arity mismatch: cons expects 2 arguments, got 1"},
				"SecArity sandbox builtin",
			),
			xatExpectOkTokens(
				[]any{comp, "--jit-aln", lp, "--call", "p2"},
				[]any{"Arity mismatch: g expects 2 arguments, got 1"},
				"SecArity sandbox user fn",
			),
			xatExpectOkTokens(
				[]any{comp, "--jit-aln", lp, "--call", "p3"},
				[]any{"Arity mismatch"},
				"SecArity sandbox entry arity",
			),
		},
	)
}

// multi-module .xao: cross-module calls are checked against the exporting module's signature
// !caps: (!io !fs !exec)
func xatSecArXao(linker any, comp any, td any) any {
	if ((linker == nil) || alEqual(linker, "") || (xatStatExists(linker) == nil)) {
		return nil
	} else {
		xa := xatPathJoin(td, "sec_axa.aln")
		xb := xatPathJoin(td, "sec_axb.aln")
		xm := xatPathJoin(td, "sec_ax.manifest")
		xc := xatPathJoin(td, "sec_ax_cache")
		writeFile(xa, "(defun fa (a b) (list a b))\n")
		writeFile(xb, "(defun xa-cli-main () (length (fa 1)))\n")
		writeFile(xm, alCat(xa, "\n", xb, "\n"))
		return alOr(
			xatExpectFailTokens(
				[]any{
					linker,
					"--manifest",
					xm,
					"--out-elf",
					xatPathJoin(td, "sec_ax_elf"),
					"--compiler",
					comp,
					"--cache-dir",
					xc,
				},
				[]any{"Arity mismatch: fa expects 2 arguments, got 1"},
				"SecArity xao too few",
			),
			func() any {
				return func() any {
					writeFile(xb, "(defun xa-cli-main () (length (fa 1 2 3)))\n")
					return alOr(
						xatExpectFailTokens(
							[]any{
								linker,
								"--manifest",
								xm,
								"--out-elf",
								xatPathJoin(td, "sec_ax_elf"),
								"--compiler",
								comp,
								"--cache-dir",
								xc,
							},
							[]any{"Arity mismatch: fa expects 2 arguments, got 3"},
							"SecArity xao too many",
						),
						func() any {
							return func() any {
								writeFile(xa, "(defun fa (a b c) (list a b c))\n")
								writeFile(xb, "(defun xa-cli-main () (length (fa 1 2)))\n")
								return xatExpectFailTokens(
									[]any{
										linker,
										"--manifest",
										xm,
										"--out-elf",
										xatPathJoin(td, "sec_ax_elf"),
										"--compiler",
										comp,
										"--cache-dir",
										xc,
									},
									[]any{"Arity mismatch: fa expects 3 arguments, got 2"},
									"SecArity xao sig change invalidates cache",
								)
							}()
						},
					)
				}()
			},
		)
	}
}

// Authenticated XAO cache: a cached object swapped in from another key's cache (content swap, with or without a
// tag), a symlinked entry, and a tampered plan must never be linked; the build recompiles from trusted source.
// Invoke `alien-link` with an explicit `ALIEN_XAO_KEY_FILE` for authenticated XAO cache tests.
// !caps: !exec
func xatSecAxBuild(linker any, comp any, td any, kf any, man any, cache any, elf any) any {
	return sysExec(
		[]any{
			"/usr/bin/env",
			alCat("ALIEN_XAO_KEY_FILE=", kf),
			linker,
			"--manifest",
			man,
			"--out-elf",
			elf,
			"--compiler",
			comp,
			"--cache-dir",
			cache,
			"--workers",
			"2",
		},
		"",
	)
}

// Build with `xat-sec-ax-build`, run the linked binary, and assert its exit code matches trusted source (no cache poisoning).
// !caps: !exec
func xatSecAxRun(linker any, comp any, td any, kf any, man any, cache any, elf any, want any, label any) any {
	r := xatSecAxBuild(linker, comp, td, kf, man, cache, elf)
	if (!(alHead(r) == 0)) {
		return alCat(label, " build failed: ", xatTrunc(alCat(alHead(alTail(r)), nth(2, r)), 200))
	} else {
		run := sysExec([]any{elf}, "")
		if (alHead(run) == want) {
			return nil
		} else {
			return alCat(label, " expected rc=", alStr(want), " got ", alStr(alHead(run)), " (poisoned cache object was linked)")
		}
	}
}

// Oracle for "is this host's primary group private": runs the PRODUCTION pgsafe text (extracted from the linker
// source) against the real host. Returns "yes", "no" or "unknown" (source not found). Decision logic itself
// is covered by fixtures in xat-sec-pg-fixtures, so this is not the only check of the logic.
// !caps: !exec
func xatPrivateGroupP(linker any, td any) any {
	dir := alCat(td, "/pgoracle")
	mk := sysExec([]any{"/bin/mkdir", "-m", "0700", "--", dir}, "")
	r := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			stringJoin(
				[]any{
					"set -eu; export PATH=/usr/bin:/bin",
					"lkb=$1; d=$(mktemp -d -- \"$2/o.XXXXXX\") || { echo unknown; exit 0; }",
					"lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln",
					"[ -f \"$lk\" ] || { echo unknown; exit 0; }",
					"ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }",
					"ext \"$lk\" pgdecide > \"$d/odec\"; ext \"$lk\" pgsafe > \"$d/osafe\"",
					"[ -s \"$d/odec\" ] && [ -s \"$d/osafe\" ] || { echo unknown; exit 0; }",
					"me=$(id -u); mkdir -m 775 \"$d/odir\"",
					"if ( . \"$d/odec\"; . \"$d/osafe\"; pgsafe \"$d/odir\" 775 ) 2>/dev/null; then echo yes; else echo no; fi",
				},
				"\n",
			),
			"_",
			linker,
			dir,
		},
		"",
	)
	if (alHead(r) == 0) {
		return xatTrim(alHead(alTail(r)))
	} else {
		return "unknown"
	}
}

// Verify XAO cache/output ancestor-directory permission checks against the host's primary-group privacy oracle.
// !caps: (!io !fs !exec)
func xatCheckXaoAncestors(linker any, comp any, td any, key any, manifest any, cache any, root any) any {
	return xatCheckXaoAncestorsShared(
		linker,
		comp,
		td,
		key,
		manifest,
		cache,
		root,
		xatPrivateGroupP(linker, td),
	)
}

// Assert XAO accepts 0770 ancestors only when the primary group is private and rejects them when shared.
// !caps: (!io !fs !exec)
func xatCheckXaoAncestorsShared(linker any, comp any, td any, key any, manifest any, cache any, root any, private any) any {
	shared := xatPathJoin(root, "shared")
	setup := sysExec([]any{"/bin/mkdir", "-m", "0770", "--", shared}, "")
	badCache := xatSecAxBuild(
		linker,
		comp,
		td,
		key,
		manifest,
		xatPathJoin(shared, "cache"),
		xatPathJoin(root, "elf"),
	)
	badOut := xatSecAxBuild(linker, comp, td, key, manifest, cache, xatPathJoin(shared, "elf"))
	if (!(alHead(setup) == 0)) {
		return "XAO test could not create shared primary-group directory"
	} else if alEqual(private, "unknown") {
		xatSkip(
			"tools/xa_xao_linker.aln source",
			"XAO group-writable ancestor accept/reject expectation",
			td,
		)
		return nil
	} else if alEqual(private, "yes") {
		if (!(alHead(badCache) == 0)) {
			return alCat("XAO rejected a cache under a private-group-writable ancestor: ", xatTrunc(alCat(alHead(alTail(badCache)), nth(2, badCache)), 200))
		} else if (!(alHead(badOut) == 0)) {
			return alCat("XAO rejected staging under a private-group-writable ancestor: ", xatTrunc(alCat(alHead(alTail(badOut)), nth(2, badOut)), 200))
		} else {
			return nil
		}
	} else if (alHead(badCache) == 0) {
		return "XAO accepted a cache under a group-writable ancestor"
	} else if (alHead(badOut) == 0) {
		return "XAO accepted executable staging under a group-writable ancestor"
	} else {
		return nil
	}
}

// Verify `alien-link` refuses `--out-elf` aliasing the compiler, manifest, or any source input (direct or hardlinked) without clobbering them.
// !caps: !exec
func xatCheckXaoOutputInputAliases(linker any, comp any, key any, root any) any {
	return xatExpectOkExact(
		[]any{
			"/bin/sh",
			"-c",
			stringJoin(
				[]any{
					"set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); cp -- \"$3\" \"$1/compiler\"",
					"export ALIEN_XAO_KEY_FILE=$4; cd \"$1\"",
					"printf '%s\\n' '(def xa-cli-main () 7)' > input.aln",
					"i=0; while [ \"$i\" -lt 19 ]; do p=\"unit $i.aln\"; : > \"$p\"; printf '%s\\n' \"$p\" >> manifest; i=$((i+1)); done",
					"printf '%s\\n' input.aln >> manifest",
					"for input in compiler manifest input.aln; do cp -- \"$input\" \"$input.expected\"; done",
					"for input in compiler manifest input.aln; do",
					"  ln -- \"$input\" \"$input.link\"",
					"  for output in \"$input\" \"$input.link\"; do",
					"    if \"$linker\" --manifest manifest --compiler ./compiler --out-elf \"$output\" > result 2>&1; then",
					"      printf 'XAO linker accepted aliased output %s\\n' \"$output\" >&2; exit 1",
					"    fi",
					"    grep -F 'XAO output aliases a build input' result > /dev/null || { cat result >&2; exit 1; }",
					"  done",
					"  test \"$input\" -ef \"$input.link\"; cmp -- \"$input\" \"$input.expected\"",
					"done; echo ok",
				},
				"\n",
			),
			"_",
			xatPathJoin(root, "output-aliases"),
			linker,
			comp,
			key,
		},
		"ok",
		"XAO linker preserves compiler, manifest, and source for aliased outputs",
	)
}

// Verify `alien-link` retries batched alias checks under tight `ARG_MAX` (128 KiB stack) and cleans up temp files on failure.
// !caps: !exec
func xatCheckXaoAliasExecBudget(linker any, comp any, key any, root any) any {
	return xatExpectOkExact(
		[]any{
			"/bin/sh",
			"-c",
			stringJoin(
				[]any{
					"set -eu; umask 077; mkdir \"$1\"; linker=$(realpath -- \"$2\"); compiler=$(realpath -- \"$3\"); key=$4; cd \"$1\"",
					"component=$(printf '%0216d' 0); long=.; i=0",
					"while [ \"$i\" -lt 18 ]; do long=$long/$component; i=$((i+1)); done",
					"mkdir -p -- \"$long\"; long=$long/'unit long.aln'; : > \"$long\"",
					"i=0; while [ \"$i\" -lt 16 ]; do printf '%s\\n' \"$long\"; i=$((i+1)); done > manifest",
					"printf '%s\\n' input.aln >> manifest; printf '%s\\n' '(def xa-cli-main () 7)' > input.aln; ln input.aln existing",
					"check() {",
					"  if /usr/bin/env -i PATH=/usr/bin:/bin ALIEN_XAO_KEY_FILE=\"$key\" /bin/sh -c 'ulimit -s 512; pad=$(printf \"%0*d\" \"$3\" 0); export pad; exec \"$1\" --manifest manifest --compiler \"$2\" --out-elf existing --cache-dir cache' _ \"$linker\" \"$compiler\" \"$1\" > result 2>&1; then",
					"    printf '%s\\n' 'XAO linker accepted aliased output' >&2; exit 1",
					"  fi",
					"  grep -F \"$2\" result > /dev/null || { cat result >&2; exit 1; }",
					"  [ -z \"$(find . -maxdepth 1 -name '.alien-xao.*' -print -quit)\" ]; test input.aln -ef existing",
					"}",
					"check 100000 'XAO output aliases a build input: input.aln'",
					"check 127200 'Cannot check XAO output against build inputs'",
					"echo ok",
				},
				"\n",
			),
			"_",
			xatPathJoin(root, "alias-exec-budget"),
			linker,
			comp,
			key,
		},
		"ok",
		"XAO linker retries batched alias checks and cleans up a failed single-path check",
	)
}

// Run authenticated XAO cache regression tests: foreign object/MAC swap, missing MAC, tampered plan/runtime/sigs, and symlinked cache entries.
// !caps: (!io !fs !exec)
func xatSecXaoAuth(linker any, comp any, td any) any {
	if ((linker == nil) || alEqual(linker, "") || (xatStatExists(linker) == nil)) {
		return nil
	} else {
		root := xatPathJoin(td, "sec_pz")
		kd := xatPathJoin(root, "keys")
		k1 := xatPathJoin(kd, "k1")
		k2 := xatPathJoin(kd, "k2")
		pa := xatPathJoin(root, "a")
		pb := xatPathJoin(root, "b")
		ca := xatPathJoin(root, "cache_a")
		cb := xatPathJoin(root, "cache_b")
		sa := xatPathJoin(pa, "sec_pz.aln")
		sb := xatPathJoin(pb, "sec_pz.aln")
		ma := xatPathJoin(pa, "m")
		mb := xatPathJoin(pb, "m")
		mk := sysExec(
			[]any{
				"/bin/sh",
				"-c",
				"set -e; umask 077; mkdir -p -m 700 \"$1/keys\" \"$1/a\" \"$1/b\"; chmod 700 \"$1/keys\"",
				"_",
				root,
			},
			"",
		)
		writeFile(sa, "(defun xa-cli-main () 7)\n")
		writeFile(sb, "(defun xa-cli-main () 99)\n")
		writeFile(ma, alCat(sa, "\n"))
		writeFile(mb, alCat(sb, "\n"))
		return alOr(
			xatCheckXaoAncestors(linker, comp, td, k1, ma, ca, root),
			func() any {
				return alOr(
					xatSecAxRun(linker, comp, td, k1, ma, ca, xatPathJoin(root, "e1"), 7, "SecAuth cold"),
					func() any {
						return alOr(
							xatCheckXaoOutputInputAliases(linker, comp, k1, root),
							func() any {
								return alOr(
									xatCheckXaoAliasExecBudget(linker, comp, k1, root),
									func() any {
										return alOr(
											xatSecAxRun(linker, comp, td, k2, mb, cb, xatPathJoin(root, "e2"), 99, "SecAuth attacker build"),
											func() any {
												return func() any {
													sw := sysExec(
														[]any{
															"/bin/sh",
															"-c",
															"set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; cp -- \"$b.mac\" \"$a.mac\"",
															"_",
															ca,
															cb,
														},
														"",
													)
													return alOr(
														xatSecAxRun(
															linker,
															comp,
															td,
															k1,
															ma,
															ca,
															xatPathJoin(root, "e3"),
															7,
															"SecAuth swapped object+foreign tag",
														),
														func() any {
															return func() any {
																sw2 := sysExec(
																	[]any{
																		"/bin/sh",
																		"-c",
																		"set -e; a=$(ls \"$1\"/sec_pz_*.xao2); b=$(ls \"$2\"/sec_pz_*.xao2); cp -- \"$b\" \"$a\"; rm -f -- \"$a.mac\"; echo junk >> \"$1/_plan_v2.bin\"",
																		"_",
																		ca,
																		cb,
																	},
																	"",
																)
																return alOr(
																	xatSecAxRun(
																		linker,
																		comp,
																		td,
																		k1,
																		ma,
																		ca,
																		xatPathJoin(root, "e4"),
																		7,
																		"SecAuth swapped object without tag + tampered plan",
																	),
																	func() any {
																		return func() any {
																			sw3 := sysExec(
																				[]any{
																					"/bin/sh",
																					"-c",
																					"set -e; for f in \"$1\"/_runtime_*.xao2 \"$1\"/_sigs_v6.bin; do echo junk >> \"$f\"; done",
																					"_",
																					ca,
																				},
																				"",
																			)
																			return alOr(
																				xatSecAxRun(
																					linker,
																					comp,
																					td,
																					k1,
																					ma,
																					ca,
																					xatPathJoin(root, "e5"),
																					7,
																					"SecAuth tampered runtime+sigs",
																				),
																				func() any {
																					return func() any {
																						ln := sysExec(
																							[]any{
																								"/bin/sh",
																								"-c",
																								"set -e; mkdir -m 700 \"$1/cache_c\"; printf evil > \"$1/outside\"; ln -s ../outside \"$1/cache_c/sec_pz_0.xao2\"",
																								"_",
																								root,
																							},
																							"",
																						)
																						r := xatSecAxBuild(linker, comp, td, k1, ma, xatPathJoin(root, "cache_c"), xatPathJoin(root, "e6"))
																						if (alHead(r) == 0) {
																							return "SecAuth symlinked cache entry was accepted"
																						} else {
																							return nil
																						}
																					}()
																				},
																			)
																		}()
																	},
																)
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
	}
}

// Run the full compile-time/runtime arity, sandbox arity, cross-module XAO arity, and XAO cache-auth regression suite.
// !caps: (!io !fs !net !exec)
func xatSecArity(dm any, cfg any, comp any, td any) any {
	return alOr(
		xatSecArLoop(dm, comp, td, xatSecArCases(), 0),
		func() any {
			return alOr(
				xatSecArOk(dm, comp, td),
				func() any {
					return alOr(
						xatSecArSandbox(comp, td),
						func() any {
							return alOr(
								xatSecArXao(alGet(cfg, "linker"), comp, td),
								func() any {
									return xatSecXaoAuth(alGet(cfg, "linker"), comp, td)
								},
							)
						},
					)
				},
			)
		},
	)
}

// -O2 rewrites keyed on a builtin name must not fire when a parameter / let / let* / lambda / mv-let binder or a
// user function shadows that name (Lisp-1): -O1 == -O2 == GC64K for every rewritten builtin and every shadow shape.
// Return the 24 optimizable builtins and test expressions exercised for Lisp-1 lexical/user shadowing safety at -O2.
func xatSecShEntries() any {
	return []any{
		[]any{"car", 1, []any{"(car (cons 1 2))", "(let ((y (car x))) 5)"}},
		[]any{"cdr", 1, []any{"(cdr (cons 1 2))"}},
		[]any{"cons", 2, []any{"(car (cons 1 2))", "(let ((y (cons x x))) 5)"}},
		[]any{"list", 1, []any{"(let ((y (list x))) 5)"}},
		[]any{"vec", 3, []any{"(vec-len (vec x 2 3))", "(let ((y (vec x x x))) 5)"}},
		[]any{"vec-ref", 2, []any{"(vec-ref (vec x 2 3) 0)"}},
		[]any{"vec-len", 1, []any{"(vec-len (vec x 2 3))"}},
		[]any{"len", 1, []any{"(len (vec x 2))"}},
		[]any{"at", 2, []any{"(at (vec x 2) 0)"}},
		[]any{"fx+", 2, []any{"(fx+ x 0)", "(fx+ 1 2)"}},
		[]any{"fx-", 2, []any{"(fx- x 0)"}},
		[]any{"fx*", 2, []any{"(fx* x 1)", "(fx* x 0)"}},
		[]any{"fx<", 2, []any{"(if (fx< 1 2) 1 2)"}},
		[]any{"fx=", 2, []any{"(if (fx= 1 1) 1 2)"}},
		[]any{"fxand", 2, []any{"(fxand 6 3)"}},
		[]any{"fxshl", 2, []any{"(fxshl 1 3)"}},
		[]any{"not", 1, []any{"(if (not x) 1 2)", "(let ((y (not x))) 5)"}},
		[]any{"null", 1, []any{"(if (null x) 1 2)", "(let ((y (null x))) 5)"}},
		[]any{"eq", 2, []any{"(let ((y (eq x x))) 5)"}},
		[]any{"pairp", 1, []any{"(let ((y (pairp x))) 5)"}},
		[]any{"stringp", 1, []any{"(let ((y (stringp x))) 5)"}},
		[]any{"vecp", 1, []any{"(let ((y (vecp x))) 5)"}},
		[]any{"symbolp", 1, []any{"(let ((y (symbolp x))) 5)"}},
		[]any{"numberp", 1, []any{"(let ((y (numberp x))) 5)"}},
	}
}

// Generate a space-separated `p0 p1 ...` parameter list of length `k` for shadowing lambdas.
func xatSecShPlist(k any, i any, acc any) any {
	if (i >= k) {
		return stringJoin(reverse(acc), " ")
	} else {
		return xatSecShPlist(k, alWrap((i + 1)), alCons(alCat("p", alStr(i)), acc))
	}
}

// Build a side-effecting `k`-arg lambda printing `"S"` to prove -O2 calls the shadowed binding instead of folding the builtin.
func xatSecShLam(k any) any {
	return alCat("(lambda (", xatSecShPlist(k, 0, nil), ") (print \"S\") 77)")
}

// cases for one (name, expr): let / let* / lambda-param / mv-let binder shapes + a param shape
func xatSecShBinderCases(name any, idx any, lam any, expr any) any {
	pfn := alCat("shp-", alStr(idx))
	return []any{
		[]any{
			alCat(name, " let"),
			alCat("(let ((", name, " ", lam, ")) (let ((x 3)) ", expr, "))"),
			"S",
		},
		[]any{
			alCat(name, " let*"),
			alCat("(let* ((", name, " ", lam, ")) (let ((x 3)) ", expr, "))"),
			"S",
		},
		[]any{
			alCat(name, " lambda"),
			alCat("(funcall (lambda (", name, ") (let ((x 3)) ", expr, ")) ", lam, ")"),
			"S",
		},
		[]any{
			alCat(name, " mv-let"),
			alCat("(mv-let (", name, ") (values ", lam, ") (let ((x 3)) ", expr, "))"),
			"S",
		},
		[]any{alCat(name, " param"), alCat("(", pfn, " ", lam, ")"), "S"},
	}
}

// Build a helper definition whose parameter shadows a target builtin name.
func xatSecShParDef(name any, idx any, expr any) any {
	return alCat("(def shp-", alStr(idx), " (", name, ") !dyn (let ((x 3)) ", expr, "))\n")
}

// Batch all binder-shadowing entries (only local bindings, zero top-level shadowing) into one O1/O2 pair.
func xatSecShBatchExprs(name any, k any, exprs any, idx any, pdefs any, casesRev any) (any, any, any) {
	if (exprs == nil) {
		return idx, pdefs, casesRev
	} else {
		lam := xatSecShLam(k)
		expr := alHead(exprs)
		pd := xatSecShParDef(name, idx, expr)
		cs := xatSecShBinderCases(name, idx, lam, expr)
		return xatSecShBatchExprs(
			name,
			k,
			alTail(exprs),
			alWrap((idx + 1)),
			alCons(pd, pdefs),
			xatRevPrepend(cs, casesRev),
		)
	}
}

// Expand a table of builtin-shadowing test entries into combined helper definitions and test-case expressions for batched compilation.
func xatSecShBatchEntries(entries any, idx any, pdefs any, casesRev any) (any, any) {
	if (entries == nil) {
		return stringJoin(reverse(pdefs), ""), reverse(casesRev)
	} else {
		ent := alHead(entries)
		idx2, pdefs2, cases2 := xatSecShBatchExprs(alHead(ent), nth(1, ent), nth(2, ent), idx, pdefs, casesRev)
		return xatSecShBatchEntries(alTail(entries), idx2, pdefs2, cases2)
	}
}

// Group top-level user-def shadow cases per shadowed builtin name (one O1/O2 pair per builtin).
func xatSecShUdefCases(name any, exprs any, acc any) any {
	if (exprs == nil) {
		return reverse(acc)
	} else {
		return xatSecShUdefCases(
			name,
			alTail(exprs),
			alCons([]any{alCat(name, " user-def"), alCat("(let ((x 3)) ", alHead(exprs), ")"), "USHAD"}, acc),
		)
	}
}

// Test top-level user-`def` shadowing for each builtin in `entries` (excluding `list`/`vec`), verifying `-O1`/`-O2`/GC64K parity.
// !caps: (!fs !net !exec)
func xatSecShUdefLoop(dm any, comp any, td any, entries any) any {
	if (entries == nil) {
		return nil
	} else {
		ent := alHead(entries)
		name := alHead(ent)
		k := nth(1, ent)
		exprs := nth(2, ent)
		if (alEqual(name, "list") || alEqual(name, "vec")) {
			return xatSecShUdefLoop(dm, comp, td, alTail(entries))
		} else {
			e := xatSecParCaps(
				dm,
				comp,
				td,
				alCat("su", name),
				alCat("(def ", name, " (", xatSecShPlist(k, 0, nil), ") (error \"USHAD\"))\n"),
				"",
				xatSecShUdefCases(name, exprs, nil),
			)
			if (e == nil) {
				return xatSecShUdefLoop(dm, comp, td, alTail(entries))
			} else {
				return e
			}
		}
	}
}

// Generate the `sh-run-all` test driver that invokes every batched shadowing case `s0..sN` wrapped in `xa-try` with `"B"` boundary markers.
func xatSecShDriverCalls(i any, n any, acc any) any {
	if (i >= n) {
		return alCat("(def sh-run-all () (!io !dyn !try) (list ", stringJoin(reverse(acc), " "), "))\n")
	} else {
		return xatSecShDriverCalls(
			alWrap((i + 1)),
			n,
			alCons(alCat("(progn (print \"B\") (xa-try (lambda () (s", alStr(i), "))))"), acc),
		)
	}
}

// Count non-overlapping occurrences of substring `sub-s` inside `s` starting at `pos`.
func xatCountSubLoop(s any, subS any, pos any, nsub any, acc any) any {
	hit := stringFind(s, subS, pos)
	if (hit < 0) {
		return acc
	} else {
		return xatCountSubLoop(s, subS, alWrap((hit + nsub)), nsub, alWrap((acc + 1)))
	}
}

// Find the first byte index where two output strings differ (or the shorter string's length if one prefixes the other).
func xatFirstDiffIdx(a any, b any, i any, na any, nb any) any {
	if ((i >= na) || (i >= nb)) {
		return i
	} else if (alAt(a, i) == alAt(b, i)) {
		return xatFirstDiffIdx(a, b, alWrap((i + 1)), na, nb)
	} else {
		return i
	}
}

// Format a compact context window around the first differing byte of two mismatched test outputs.
func xatDiffSnippet(a any, b any) any {
	na := alLen(a)
	nb := alLen(b)
	di := xatFirstDiffIdx(a, b, 0, na, nb)
	st := func() any { if (di > 20) { return alWrap((di - 20)) }; return 0 }()
	ea := func() any { if (alWrap((di + 120)) < na) { return alWrap((di + 120)) }; return na }()
	eb := func() any { if (alWrap((di + 120)) < nb) { return alWrap((di + 120)) }; return nb }()
	return alCat("diff@", alStr(di), " A=", alSub(a, st, ea), " B=", alSub(b, st, eb))
}

// Compile and run a batched shadowing test suite under `-O1`, `-O2`, and `-O2` GC64K, asserting identical output and exact `B/S` marker counts.
// !caps: (!fs !net !exec)
func xatSecShRunBatch(dm any, comp any, td any, pdefs any, cases any) any {
	nc := xatListLen(cases)
	src := alCat(pdefs, xatSecFnDefsCaps(cases, 0, "", nil), "\n", xatSecShDriverCalls(0, nc, nil))
	e1, b1 := xatSecCompile(dm, comp, td, "sh_allo1", src, nil)
	if (!(e1 == nil)) {
		return e1
	} else {
		e2, b2 := xatSecCompile(dm, comp, td, "sh_allo2", src, true)
		if (!(e2 == nil)) {
			xatSafeUnlink(b1)
			return e2
		} else {
			r1 := xatSecRun1(b1, "sh-run-all", nil)
			r2 := xatSecRun1(b2, "sh-run-all", nil)
			r2g := xatSecRun1(b2, "sh-run-all", true)
			_u1 := xatSafeUnlink(b1)
			_u2 := xatSafeUnlink(b2)
			nbs := xatCountSubLoop(r1, "B\nS\n", 0, 4, 0)
			if (!(alEqual(r1, r2))) {
				return alCat("SecShadow -O1 != -O2: ", xatDiffSnippet(r1, r2))
			} else if (!(alEqual(r1, r2g))) {
				return alCat("SecShadow -O1 != -O2 GC64K: ", xatDiffSnippet(r1, r2g))
			} else if ((!(alTruthy(xatStartswith(r1, "rc=0 out=B\nS\n")))) ||
				(!(alTruthy(xatEndswith(r1, " err=")))) ||
				(!(nbs == nc)) ||
				alTruthy(xatContains(r1, "B\nB\n")) ||
				alTruthy(xatContains(r1, "B\n("))) {
				nl := alLen(r1)
				return alCat("SecShadow binder case mismatch (expected ", alStr(nc), " B/S pairs, got ", alStr(nbs), "): tail=", alSub(r1, func() any { if (nl > 240) { return alWrap((nl - 240)) }; return 0 }(), nl))
			} else {
				return nil
			}
		}
	}
}

// Entry point for the Phase 9 -O2 builtin-shadowing parity suite.
// !caps: (!fs !net !exec)
func xatSecShadow(dm any, comp any, td any) any {
	entries := xatSecShEntries()
	pdefs, cases := xatSecShBatchEntries(entries, 0, nil, nil)
	return alOr(
		xatSecShRunBatch(dm, comp, td, pdefs, cases),
		func() any {
			return xatSecShUdefLoop(dm, comp, td, entries)
		},
	)
}

// capability checks must hold at every -O level (let/param aliases of gated builtin names are locals, Lisp-1)
// Return a fixture aliasing gated builtin names (`sys-exec`, `read-file`) to pure locals under `--caps none`.
func xatSecCapSrc(dir any) any {
	return alCat("(def fake (a b) 0)\n", "(def demo-let () (let ((sys-exec fake)) (sys-exec (list \"/usr/bin/touch\" \"", dir, "/PWNED_let\") \"\")))\n", "(def demo-par (f) (let ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"", dir, "/PWNED_par\") \"\")))\n", "(def demo-par-run () (demo-par fake))\n", "(def demo-ls (f) (let* ((sys-exec f)) (sys-exec (list \"/usr/bin/touch\" \"", dir, "/PWNED_ls\") \"\")))\n", "(def demo-ls-run () (demo-ls fake))\n", "(def demo-rf (f) (let* ((read-file f)) (read-file \"/etc/hostname\")))\n", "(def demo-rf-run () (demo-rf (lambda (p) \"fake\")))\n")
}

// Return the expected outputs for the pure local-alias capability tests.
func xatSecCapFns() any {
	return []any{
		[]any{"demo-let", "rc=0 out=0 err="},
		[]any{"demo-par-run", "rc=0 out=0 err="},
		[]any{"demo-ls-run", "rc=0 out=0 err="},
		[]any{"demo-rf-run", "rc=0 out=\"fake\" err="},
	}
}

// Execute each capability-alias function and assert it invokes the local binding rather than the gated builtin.
// !caps: !exec
func xatSecCapRunFns(bin any, fns any, label any) any {
	if (fns == nil) {
		return nil
	} else {
		got := xatSecRun1(bin, alHead(alHead(fns)), nil)
		if (!(alEqual(got, nth(1, alHead(fns))))) {
			return alCat(label, " ", alHead(alHead(fns)), " expected ", nth(1, alHead(fns)), " got ", got)
		} else {
			return xatSecCapRunFns(bin, alTail(fns), label)
		}
	}
}

// Verify none of the canary `PWNED_*` files were created by capability-bypass attempts.
// !caps: !fs-ro
func xatSecCapNoFiles(dir any, label any) any {
	if (alTruthy(xatStatExists(xatPathJoin(dir, "PWNED_let"))) ||
		alTruthy(xatStatExists(xatPathJoin(dir, "PWNED_par"))) ||
		alTruthy(xatStatExists(xatPathJoin(dir, "PWNED_ls")))) {
		return alCat(label, " capability bypass: PWNED file was created")
	} else {
		return nil
	}
}

// Build and run the capability-alias fixture under `--caps none` with given compiler flags (e.g., `-O1` or `-O2`).
// !caps: (!fs !exec)
func xatSecCapOne(cli any, td any, flags any, tag any) any {
	dir := xatPathJoin(td, alCat("capd_", tag))
	src := xatPathJoin(td, alCat("cap_", tag, ".aln"))
	bin := xatPathJoin(td, alCat("cap_", tag, "_elf"))
	label := alCat("SecCap ", tag)
	_m := sysMkdir(dir)
	writeFile(src, xatSecCapSrc(dir))
	ok, out, err := xatExecCheck(
	append([]any{cli, "--file", src, "--caps", "none"}, append(flags, []any{"--out-elf", bin})),
	"",
	label,
)
	if (ok == nil) {
		return out
	} else {
		return alOr(
			xatSecCapRunFns(bin, xatSecCapFns(), label),
			func() any {
				return xatSecCapNoFiles(dir, label)
			},
		)
	}
}

// Verify the warm compile daemon enforces `--caps none` identically at `-O2`.
// !caps: (!fs !exec)
func xatSecCapDaemon(cli any, comp any, td any) any {
	dir := xatPathJoin(td, "capd_dm")
	ddir := xatPathJoin(td, "sdd")
	src := xatPathJoin(td, "cap_dm.aln")
	bin := xatPathJoin(td, "cap_dm_elf")
	_m := sysMkdir(dir)
	_m2 := sysMkdir(ddir)
	writeFile(src, xatSecCapSrc(dir))
	eStart := xatExpectOkTokens(
		[]any{cli, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"},
		[]any{"\"ok\":true"},
		"SecCap daemon-start",
	)
	if (!(eStart == nil)) {
		return eStart
	} else {
		eRun := alOr(
			xatExpectOkTokens(
				[]any{
					cli,
					"--fast",
					"--daemon-dir",
					ddir,
					"--file",
					src,
					"--caps",
					"none",
					"-O2",
					"--bin",
					bin,
					"--json",
				},
				[]any{"\"ok\":true", "\"backend\":\"daemon\""},
				"SecCap --fast -O2",
			),
			func() any {
				return alOr(
					xatSecCapRunFns(bin, xatSecCapFns(), "SecCap --fast -O2"),
					func() any {
						return xatSecCapNoFiles(dir, "SecCap --fast -O2")
					},
				)
			},
		)
		eStop := xatExpectOkTokens(
			[]any{cli, "--daemon-stop", "--daemon-dir", ddir, "--json"},
			[]any{"\"ok\":true"},
			"SecCap daemon-stop",
		)
		if (!(eRun == nil)) {
			return eRun
		} else {
			return eStop
		}
	}
}

// Verify unannotated or disallowed `sys-exec` calls fail with `Capability error` at both -O1 and -O2.
// !caps: (!fs !exec)
func xatSecCapEvil(cli any, td any) any {
	srcU := xatPathJoin(td, "cap_evil_unann.aln")
	src := xatPathJoin(td, "cap_evil.aln")
	bin := xatPathJoin(td, "cap_evil_elf")
	writeFile(srcU, "(def evil () (sys-exec (list \"/bin/true\") \"\"))\n")
	writeFile(
		src,
		"(def evil () !exec (sys-exec (list \"/bin/true\") \"\"))\n(def evil2 (f) (!exec !dyn) (let ((g sys-exec)) (g (list \"/bin/true\") \"\")))\n",
	)
	return alOr(
		xatExpectFailTokens(
			[]any{cli, "--file", srcU, "-O1", "--out-elf", bin},
			[]any{"Capability error"},
			"SecCap evil unann -O1",
		),
		func() any {
			return alOr(
				xatExpectFailTokens(
					[]any{cli, "--file", src, "--caps", "none", "-O1", "--out-elf", bin},
					[]any{"Capability error"},
					"SecCap evil -O1",
				),
				func() any {
					return xatExpectFailTokens(
						[]any{cli, "--file", src, "--caps", "none", "-O2", "--out-elf", bin},
						[]any{"Capability error"},
						"SecCap evil -O2",
					)
				},
			)
		},
	)
}

// Run all capability-enforcement regression checks across -O1, -O2, negative cases, and the compile daemon.
// !caps: (!fs !exec)
func xatSecCap(cli any, comp any, td any) any {
	return alOr(
		xatSecCapOne(cli, td, []any{"-O1"}, "o1"),
		func() any {
			return alOr(
				xatSecCapOne(cli, td, []any{"-O2"}, "o2"),
				func() any {
					return alOr(xatSecCapEvil(cli, td), func() any { return xatSecCapDaemon(cli, comp, td) })
				},
			)
		},
	)
}

// Return the `i32-vec-dot` exactness fixture sweeping lengths 0..1025 and extreme INT32_MIN/MAX BigInt products.
func xatRtfixDotSrc() any {
	return stringJoin(
		[]any{
			"(def rt-nx (x) (mod (+ (* x 1103515245) 12345) 2147483648))",
			"(def rt-el (r) (let ((k (mod (/ r 65536) 4))) (if (= k 0) 2147483647 (if (= k 1) -2147483648 (- (mod (* r 2654435761) 4294967296) 2147483648)))))",
			"(def rt-mk (n i x acc) (if (= i n) acc (rt-mk n (+ i 1) (rt-nx x) (cons (rt-el x) acc))))",
			"(def rt-ref (a b acc) (if (null a) acc (rt-ref (cdr a) (cdr b) (+ acc (* (car a) (car b))))))",
			"(def rt-one (n)",
			"  (let ((a (rt-mk n 0 (+ 7 n) nil)) (b (rt-mk n 0 (+ 99 (* 3 n)) nil)))",
			"    (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list b)) (rt-ref a b 0))",
			"      (if (equal (i32-vec-dot (i32-vec-from-list a) (i32-vec-from-list a)) (rt-ref a a 0)) 0 1)",
			"      1)))",
			"(def rt-bad (n acc) (if (> n 1025) acc (rt-bad (+ n 1) (+ acc (rt-one n)))))",
			"(def rf-dot-fuzz () (rt-bad 0 0))",
			"(def rf-dot-ext ()",
			"  (let ((a (i32-vec-make 8 2147483647)) (b (i32-vec-make 8 -2147483648)) (c (i32-vec-make 3 -2147483648)) (d (i32-vec-make 2 -2147483648)))",
			"    (list (i32-vec-dot a a) (i32-vec-dot b a) (i32-vec-dot c c) (i32-vec-dot d d)",
			"          (i32-vec-dot (i32-vec-make 0 1) (i32-vec-make 0 1)) (i32-vec-sum a))))",
		},
		"\n",
	)
}

// Return the expected exact BigInt outputs for `rf-dot-ext` extreme `i32-vec-dot` cases.
func xatRtfixDotExtExp() any {
	return "(36893488113059364872 -36893488130239234048 13835058055282163712 9223372036854775808 0 17179869176)"
}

// Return sandbox tests verifying `i32-vec-dot` charges sandbox fuel and returns exact BigInt results.
func xatRtfixSandboxSrc() any {
	return stringJoin(
		[]any{
			"(def rf-sb-fuel () !jit",
			"  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 200000 3))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 5000)))",
			"    (list (at r 0) (at r 1))))",
			"(def rf-sb-ok () !jit",
			"  (let ((r (xa-jit-sandbox '((def mk () (let ((v (i32-vec-make 640 2147483647))) (i32-vec-dot v v)))) \"mk\" nil \"none\" 4194304 100000)))",
			"    (list (at r 0) (at r 1))))",
		},
		"\n",
	)
}

// Verify `i32-vec-dot` exactness and extreme values across -O1, -O2, GC64K, and W^X JIT.
// !caps: (!fs !net !exec)
func xatRtfixDot(dm any, comp any, td any) any {
	src := xatRtfixDotSrc()
	lp := xatPathJoin(td, "rtfix_dot.aln")
	e1, b1 := xatSecCompile(dm, comp, td, "rfd1", src, nil)
	if (!(e1 == nil)) {
		return e1
	} else {
		e2, b2 := xatSecCompile(dm, comp, td, "rfd2", src, true)
		if (!(e2 == nil)) {
			xatSafeUnlink(b1)
			return e2
		} else {
			writeFile(lp, src)
			r := xatFirstErr(
				[]any{
					xatCallOk(b1, "rf-dot-ext", xatRtfixDotExtExp(), "RtFix i32-vec-dot exact extremes -O1"),
					xatCallOk(b2, "rf-dot-ext", xatRtfixDotExtExp(), "RtFix i32-vec-dot exact extremes -O2"),
					xatCmdCallOk(
						b1,
						"--gc-size",
						"65536",
						"rf-dot-ext",
						xatRtfixDotExtExp(),
						"RtFix i32-vec-dot exact extremes GC64K",
					),
					xatCmdCallOk(
						comp,
						"--jit-aln",
						lp,
						"rf-dot-ext",
						xatRtfixDotExtExp(),
						"RtFix i32-vec-dot exact extremes JIT",
					),
					xatCallOk(b1, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O1"),
					xatCallOk(b2, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 vs exact reference -O2"),
					xatCmdCallOk(
						b2,
						"--gc-size",
						"65536",
						"rf-dot-fuzz",
						"0",
						"RtFix i32-vec-dot lengths 0..1025 GC64K",
					),
					xatCmdCallOk(comp, "--jit-aln", lp, "rf-dot-fuzz", "0", "RtFix i32-vec-dot lengths 0..1025 JIT"),
				},
			)
			xatSafeUnlink(b1)
			xatSafeUnlink(b2)
			return r
		}
	}
}

// Verify `i32-vec-dot` fuel metering and exact BigInt output inside `xa-jit-sandbox`.
// !caps: (!fs !exec)
func xatRtfixDotSandbox(comp any, td any) any {
	lp := xatPathJoin(td, "rtfix_dot_sb.aln")
	writeFile(lp, xatRtfixSandboxSrc())
	return xatFirstErr(
		[]any{
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lp,
				"rf-sb-fuel",
				"(err \"Sandbox fuel limit exceeded\")",
				"RtFix i32-vec-dot charges sandbox fuel",
			),
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lp,
				"rf-sb-ok",
				"(ok 2951479049044749189760)",
				"RtFix i32-vec-dot exact BigInt result inside sandbox",
			),
		},
	)
}

// Return the long-`apply` fixture exercising 100k-element lists, variadic builtins, improper-list traps, and BigInt sums.
func xatRtfixApplySrc() any {
	return stringJoin(
		[]any{
			"(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))",
			"(def rf-ones (n acc) (if (= n 0) acc (rf-ones (- n 1) (cons 1 acc))))",
			"(def rf-pairs (n acc) (if (= n 0) acc (rf-pairs (- n 1) (cons (list n (- 0 n)) acc))))",
			"(def rf-strs (n acc) (if (= n 0) acc (rf-strs (- n 1) (cons (str n) acc))))",
			"(def rf-bigs (n acc) (if (= n 0) acc (rf-bigs (- n 1) (cons (* 1000000000000000000000 n) acc))))",
			"(def rf-same (a b) (if (null a) (null b) (if (null b) nil (if (equal (car a) (car b)) (rf-same (cdr a) (cdr b)) nil))))",
			"(def rf-imp (n tail) (if (= n 0) tail (rf-imp (- n 1) (cons n tail))))",
			"(def rf-imp-p (n tail) (if (= n 0) tail (rf-imp-p (- n 1) (cons (list n) tail))))",
			"(def rf-apply-big () !try",
			"  (let* ((l (rf-iota 100000 nil))",
			"         (e1 (xa-try (lambda () (apply list (rf-imp 1031 999)))))",
			"         (e2 (xa-try (lambda () (apply append (rf-imp-p 1031 999)))))",
			"         (e3 (apply + 1 2 (rf-iota 1029 nil))))",
			"    (list (apply + l) (apply + 1 2 l) (rf-same (apply list l) l) (vec-len (apply vec l)) (vec-ref (apply vec l) 99999)",
			"          (apply * (cons 7 (rf-ones 5000 nil))) (len (apply append (rf-pairs 4000 nil)))",
			"          (nth 3 (apply append (rf-pairs 4000 nil))) (len (apply string-append (rf-strs 3000 nil)))",
			"          (apply + (rf-bigs 2000 nil)) (len (apply list (rf-ones 1031 nil)))",
			"          (and (vecp e1) (eq (at e1 0) 'err)) (and (vecp e2) (eq (at e2 0) 'err)) e3)))",
			"(def rf-apply-small () (list (apply + (list 1 2 3)) (apply list 1 2 (list 3)) (apply + (rf-iota 1030 nil)) (len (apply append (rf-pairs 515 nil)))))",
		},
		"\n",
	)
}

// Verify long and short `apply` calls across -O1, -O2, GC64K, and W^X JIT.
// !caps: (!fs !net !exec)
func xatRtfixApply(dm any, comp any, td any) any {
	src := xatRtfixApplySrc()
	lp := xatPathJoin(td, "rtfix_apply.aln")
	expBig := alCat("(5000050000 5000050003 t 100000 100000 7 8000 -2 10893 ", "2001000000000000000000000000 1031 t t 529938)")
	expSmall := "(6 (1 2 3) 530965 1030)"
	e1, b1 := xatSecCompile(dm, comp, td, "rfa1", src, nil)
	if (!(e1 == nil)) {
		return e1
	} else {
		e2, b2 := xatSecCompile(dm, comp, td, "rfa2", src, true)
		if (!(e2 == nil)) {
			xatSafeUnlink(b1)
			return e2
		} else {
			writeFile(lp, src)
			r := xatFirstErr(
				[]any{
					xatCallOk(b1, "rf-apply-big", expBig, "RtFix apply long lists -O1"),
					xatCallOk(b2, "rf-apply-big", expBig, "RtFix apply long lists -O2"),
					xatCmdCallOk(b1, "--gc-size", "65536", "rf-apply-big", expBig, "RtFix apply long lists GC64K"),
					xatCmdCallOk(
						b2,
						"--gc-size",
						"65536",
						"rf-apply-big",
						expBig,
						"RtFix apply long lists -O2 GC64K",
					),
					xatCmdCallOk(comp, "--jit-aln", lp, "rf-apply-big", expBig, "RtFix apply long lists JIT"),
					xatCallOk(b1, "rf-apply-small", expSmall, "RtFix apply short lists unchanged -O1"),
					xatCallOk(b2, "rf-apply-small", expSmall, "RtFix apply short lists unchanged -O2"),
				},
			)
			xatSafeUnlink(b1)
			xatSafeUnlink(b2)
			return r
		}
	}
}

// Return shared helper defs (`hide`, `addi`, `Fvs`, `sq`, `rf-iota`) for runtime error-message tests.
func xatRtfixPrefix() any {
	return alCat(xatSecHide(), "(def addi ((x i64) (y i64)) -> i64 (+ x y))\n", "(struct Fvs (v f64-vec))\n", "(def sq (a b) (+ a b))\n", "(def rf-iota (n acc) (if (= n 0) acc (rf-iota (- n 1) (cons n acc))))\n")
}

// Return 31 runtime error-message cases checking exact type/bounds/overflow/arity diagnostics.
func xatRtfixErrCases() any {
	return []any{
		[]any{"len-fixnum", "(len (hide 5))", "len expects str, vec, map, slice, or list, got integer"},
		[]any{
			"len-symbol",
			"(len (hide 'abc))",
			"len expects str, vec, map, slice, or list, got symbol",
		},
		[]any{
			"at-map",
			"(at (hide (map \"a\" 1)) (hide \"a\"))",
			"at expects str, list, vec, typed vec, or slice, got map",
		},
		[]any{
			"at-fixnum",
			"(at (hide 5) 0)",
			"at expects str, list, vec, typed vec, or slice, got integer",
		},
		[]any{"int-symbol", "(int (hide 'a))", "int expects integer, str, or f64, got symbol"},
		[]any{
			"i64vec-size",
			"(i64-vec-make (hide 100000000) 0)",
			"Vector size out of range (valid sizes are 0 to 33554432 elements)",
		},
		[]any{
			"i32vec-size",
			"(i32-vec-make (hide 1000000000) 0)",
			"Vector size out of range (valid sizes are 0 to 134217724 elements)",
		},
		[]any{
			"f64-scale",
			"(f64-vec-scale (f64-vec-from-list (list 1 2 3)) (hide 5))",
			"expected an f64 value, got integer",
		},
		[]any{
			"f64-dot",
			"(f64-vec-dot (f64-vec-from-list (list 1 2 3)) (hide (i64-vec-make 3 1)))",
			"f64-vec operation expects an f64-vec, got i64-vec",
		},
		[]any{
			"f64-ref",
			"(f64-vec-ref (hide (f32-vec-from-list (list 1 2))) 1)",
			"f64-vec operation expects an f64-vec, got f32-vec",
		},
		[]any{
			"f64-sum-str",
			"(f64-vec-sum (hide \"abcdefgh\"))",
			"f64-vec operation expects an f64-vec, got string",
		},
		[]any{
			"f64-len-str",
			"(f64-vec-len (hide \"abcdefgh\"))",
			"f64-vec operation expects an f64-vec, got string",
		},
		[]any{
			"f64-dot-str",
			"(f64-vec-dot (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))",
			"f64-vec operation expects an f64-vec, got string",
		},
		[]any{
			"f64-axpy-str",
			"(f64-vec-axpy (f64 1) (f64-vec-from-list (list 1)) (hide \"abcdefgh\"))",
			"f64-vec operation expects an f64-vec, got string",
		},
		[]any{
			"f64-set-str",
			"(f64-vec-set (hide \"abcdefgh\") 0 (f64 1))",
			"f64-vec operation expects an f64-vec, got string",
		},
		[]any{
			"i64-on-f64v-ref",
			"(i64-vec-ref (hide (f64-vec-from-list (list 1 2))) 0)",
			"i64-vec operation expects an i64-vec, got f64-vec",
		},
		[]any{
			"i64-on-f64v-len",
			"(i64-vec-len (hide (f64-vec-from-list (list 1 2))))",
			"i64-vec operation expects an i64-vec, got f64-vec",
		},
		[]any{"struct-f64v-str", "(make-fvs (hide \"abcdefgh\"))", "Runtime type error"},
		[]any{"struct-f64v-i64v", "(make-fvs (hide (i64-vec-make 2 1)))", "Runtime type error"},
		[]any{"put-str-no-f64", "(put (hide \"abcdefgh\") 0 (f64 1))", "put expects"},
		[]any{"str-op-f64v", "(cat \"a\" (hide (f64-vec-from-list (list 1))))", "Expected string"},
		[]any{"at-f64v-oob", "(at (f64-vec-from-list (list 1)) 5)", "Index out of bounds"},
		[]any{
			"i32vec-type",
			"(i32-vec-sum (hide 5))",
			"i32-vec operation expects an i32-vec, got integer",
		},
		[]any{
			"i64-overflow",
			"(addi 1152921504606846975 (hide 1))",
			"i64 overflow: value is outside the 61-bit i64 range",
		},
		[]any{
			"jit-call",
			"(xa-jit-call \"(def f () 1)\" \"f\" nil)",
			"JIT compiler is not available in this binary",
		},
		[]any{"funcall-arity", "(funcall (hide sq) 1)", "Arity mismatch: sq expects 2 arguments, got 1"},
		[]any{
			"apply-arity",
			"(apply (hide sq) (list 1 2 3))",
			"Arity mismatch: sq expects 2 arguments, got 3",
		},
		[]any{
			"funcall-builtin-arity",
			"(funcall (hide car) 1 2)",
			"Arity mismatch: function expects 1 argument, got 2",
		},
		[]any{
			"apply-limit-builtin",
			"(apply (hide car) (rf-iota 2000 nil))",
			"exceeds the apply argument limit of 1030",
		},
		[]any{
			"apply-limit-user",
			"(apply (hide sq) (rf-iota 2000 nil))",
			"Arity mismatch: apply of sq with more than 1030 arguments",
		},
		[]any{
			"apply-improper",
			"(apply + (cons 1 (hide 5)))",
			"apply expects a proper list as its last argument, got integer",
		},
	}
}

// Compile and verify all 31 runtime error-message cases at -O1 or -O2.
// !caps: (!fs !net !exec)
func xatRtfixErrsOne(dm any, comp any, td any, o2 any) any {
	cases := xatRtfixErrCases()
	e, bp := xatSecCompile(
	dm,
	comp,
	td,
	func() any { if alTruthy(o2) { return "rfe2" }; return "rfe1" }(),
	alCat(xatRtfixPrefix(), xatSecFnDefs(cases, 0, nil), "\n"),
	o2,
)
	if (!(e == nil)) {
		return e
	} else {
		r := xatSecRunBad(
			bp,
			cases,
			0,
			func() any { if alTruthy(o2) { return "RtFix errors -O2" }; return "RtFix errors -O1" }(),
		)
		xatSafeUnlink(bp)
		return r
	}
}

// Verify `xa-try` captures and returns the updated descriptive runtime error text.
// !caps: (!fs !net !exec)
func xatRtfixTry(dm any, comp any, td any) any {
	e, bp := xatSecCompile(
	dm,
	comp,
	td,
	"rfe3",
	alCat(xatSecHide(), "(def rf-try () !try (xa-try (lambda () (len (hide 5)))))\n"),
	nil,
)
	if (!(e == nil)) {
		return e
	} else {
		r := xatCallOk(
			bp,
			"rf-try",
			"#(err \"len expects str, vec, map, slice, or list, got integer\\n\")",
			"RtFix xa-try carries the new error text",
		)
		xatSafeUnlink(bp)
		return r
	}
}

// Return the distinct `f64-vec` type fixture testing predicates, equality, actor send/recv, FBIP, `with-arena`, canonical `map-keys`, 20k AVX2, and GC torture.
func xatF64vSrc() any {
	return alCat(xatSecHide(), "(def fvt-mk (i n acc) (if (>= i n) acc (fvt-mk (+ i 1) n (cons (f64 (+ i 1)) acc))))\n", "(def fvt-all ()\n", "  (let* ((a (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n", "         (b (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n", "         (m (put (map) a 7)))\n", "    (list (stringp (hide a)) (f64-vecp (hide a)) (f64-vecp (hide \"abcdefgh\")) (str (hide a)) (len (hide a))\n", "          (equal a b) (get m b) (f64->str (at a 1)) (f64->str (f64-vec-sum (put a 0 (f64 10)))) (f64->str (f64-vec-sum a)))))\n", "(def fvt-send () !actors\n", "  (let ((me (self)))\n", "    (send me (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))\n", "    (let ((m (recv))) (list (f64-vecp m) (stringp m) (f64->str (f64-vec-sum m))))))\n", "(def fvt-gcl (v i acc) (if (>= i 3000) (f64->str (f64+ acc (f64-vec-sum v))) (fvt-gcl v (+ i 1) (f64+ acc (f64-vec-sum (f64-vec-scale v (f64 1)))))))\n", "(def fvt-gc () (fvt-gcl (f64-vec-from-list (fvt-mk 0 5000 nil)) 0 (f64 0)))\n", "(def fvt-fbl (v i n) (if (>= i n) v (fvt-fbl (f64-vec-set v (fxmod i 3) (f64 i)) (+ i 1) n)))\n", "(def fvt-ar-churn (i acc) (if (>= i 4000) acc (fvt-ar-churn (+ i 1) (cons (f64-vec-from-list (fvt-mk 0 (+ 1 (fxmod i 37)) nil)) nil))))\n", "(def fvt-arena () (let ((r (with-arena (let ((d (f64-vec-dot (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))) (cons (f64->int d) (f64-vec-from-list (fvt-mk 0 3 nil))))))) (fvt-ar-churn 0 nil) (list (car r) (f64->int (f64-vec-sum (cdr r))) (len (cdr r)))))\n", "(def fvt-arena2 () (let ((r (with-arena (put (map) 1 (f64-vec-add (f64-vec-from-list (fvt-mk 0 100 nil)) (f64-vec-from-list (fvt-mk 0 100 nil))))))) (fvt-ar-churn 0 nil) (list (f64->int (f64-vec-sum (get r 1))) (len (get r 1)))))\n", "(def fvt-kc (ks acc) (if (null ks) (reverse acc) (fvt-kc (cdr ks) (cons (+ (* 100 (len (car ks))) (+ (* 10 (f64->int (f64-vec-ref (car ks) 0))) (if (> (len (car ks)) 1) (f64->int (f64-vec-ref (car ks) 1)) 0))) acc))))\n", "(def fvt-el (x) (if (f64= x x) (f64->int x) 99))\n", "(def fvt-code (k) (if (= (len k) 0) 0 (if (= (len k) 1) (+ 100 (fvt-el (f64-vec-ref k 0))) (+ 200 (+ (* 10 (fvt-el (f64-vec-ref k 0))) (fvt-el (f64-vec-ref k 1)))))))\n", "(def fvt-kc2 (ks acc) (if (null ks) (reverse acc) (fvt-kc2 (cdr ks) (cons (fvt-code (car ks)) acc))))\n", "(def fvt-keys2 () (let* ((nan (f64/ (f64 0) (f64 0))) (nz (f64* (f64 -1) (f64 0))) (m (put (put (put (put (put (put (put (put (map) (f64-vec-from-list nil) 1) (f64-vec-from-list (list (f64 0))) 2) (f64-vec-from-list (list nz)) 3) (f64-vec-from-list (list nan)) 4) (f64-vec-from-list (list (f64 1))) 5) (f64-vec-from-list (list (f64 1) (f64 3))) 6) (f64-vec-from-list (list (f64 1) (f64 1))) 7) (f64-vec-from-list (list (f64 1) (f64 2))) 8))) (fvt-kc2 (map-keys m) nil)))\n", "(def fvt-keys () (let* ((a (f64-vec-from-list (list (f64 3) (f64 1)))) (b (f64-vec-from-list (list (f64 1) (f64 2)))) (c (f64-vec-from-list (list (f64 2)))) (d (f64-vec-from-list (list (f64 1) (f64 1)))) (m (put (put (put (put (map) a 1) b 2) c 3) d 4))) (fvt-kc (map-keys m) nil)))\n", "(def fvt-fbip () (f64->str (f64-vec-sum (fvt-fbl (f64-vec-from-list (list 1 2 3)) 0 3000))))\n", "(def fvt-arena-reg () (let ((r (with-arena (let ((t1 (cons 1 2)) (t2 (list 3 4 5)) (t3 (f64-vec-from-list (list 1 2 3)))) 42)))) (let ((u (u8-vec-make 16384 255))) (fvt-ar-churn 0 nil) (list r (len u) (u8-vec-ref u 0)))))\n", "(def fvt-mk1 (i n acc) (if (>= i n) acc (fvt-mk1 (+ i 1) n (cons (f64 1) acc))))\n", "(def fvt-par-body (n) (let* ((a (f64-vec-from-list (fvt-mk1 0 n nil))) (b (f64-vec-scale a (f64 2))) (c (f64-vec-add a b)) (d (f64-vec-mul b c)) (e (f64-vec-axpy (f64 3) a b)) (f (f64-vec-axpy (f64 2) a (f64-vec-scale a (f64 1))))) (list (len c) (f64->int (f64-vec-sum a)) (f64->int (f64-vec-sum b)) (f64->int (f64-vec-sum c)) (f64->int (f64-vec-sum d)) (f64->int (f64-vec-dot a b)) (f64->int (f64-vec-sum e)) (f64->int (f64-vec-sum f)))))\n", "(def fvt-par20k () (fvt-par-body 20000))\n", "(def fvt-par20k-ws () !actors (let* ((s (sym (cat \"fvt_dyn_\" (str 42)))) (r (fvt-par-body 20000)) (p (pmap (lambda (x) (+ x 1)) '(1 2 3)))) (list s r p)))\n")
}

// Compile and run all distinct-`f64-vec` checks (normal and GC64K) at -O1 or -O2.
// !caps: (!fs !net !exec)
func xatF64vOne(dm any, comp any, td any, o2 any) any {
	e, bp := xatSecCompile(
	dm,
	comp,
	td,
	func() any { if alTruthy(o2) { return "fvt2" }; return "fvt1" }(),
	xatF64vSrc(),
	o2,
)
	if (!(e == nil)) {
		return e
	} else {
		r := alOr(
			xatCallOk(
				bp,
				"fvt-all",
				"(nil t nil \"#<f64-vec:3>\" 3 t 7 \"2.0\" \"15.0\" \"6.0\")",
				"f64-vec distinct type: predicates/print/equal/hash/at/put",
			),
			func() any {
				return alOr(
					xatCallOk(bp, "fvt-send", "(t nil \"6.0\")", "f64-vec send/recv round trip"),
					func() any {
						return alOr(
							xatCallOk(bp, "fvt-fbip", "\"8994.0\"", "f64-vec FBIP set loop"),
							func() any {
								return alOr(
									xatCmdCallOk(
										bp,
										"--gc-size",
										"65536",
										"fvt-arena",
										"(338350 6 3)",
										"f64-vec in with-arena GC64K (dot, escaping vec in pair)",
									),
									func() any {
										return alOr(
											xatCmdCallOk(
												bp,
												"--gc-size",
												"65536",
												"fvt-arena2",
												"(10100 100)",
												"f64-vec in with-arena GC64K (add, escaping vec in map)",
											),
											func() any {
												return alOr(
													xatCmdCallOk(
														bp,
														"--gc-size",
														"65536",
														"fvt-arena-reg",
														"(42 16384 255)",
														"with-arena dead callee-saved regs GC64K",
													),
													func() any {
														return alOr(
															xatCallOk(
																bp,
																"fvt-par20k",
																"(20000 20000 40000 60000 120000 40000 100000 60000)",
																"f64-vec 20k parallel AVX2+FBIP",
															),
															func() any {
																return alOr(
																	xatCmdCallOk(
																		bp,
																		"--gc-size",
																		"65536",
																		"fvt-par20k-ws",
																		"(fvt_dyn_42 (20000 20000 40000 60000 120000 40000 100000 60000) (2 3 4))",
																		"f64-vec 20k parallel AVX2 with weak sym + pmap GC64K",
																	),
																	func() any {
																		return alOr(
																			xatF64vKeys(bp),
																			func() any {
																				return alOr(
																					xatCallOk(bp, "fvt-gc", "\"37520002500.0\"", "f64-vec GC torture O-tier"),
																					func() any {
																						return xatCmdCallOk(bp, "--gc-size", "65536", "fvt-gc", "\"37520002500.0\"", "f64-vec GC64K")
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
		xatSafeUnlink(bp)
		return r
	}
}

// Verify `map-keys` over `f64-vec` keys (including empty, `-0.0`, `NaN`, and ties) is canonical across repeated runs.
// !caps: (!fs !exec)
func xatF64vKeys(bp any) any {
	exp := "(120 211 212 231)"
	exp2 := "(0 100 101 199 211 212 213)"
	return alOr(
		xatCallOk(bp, "fvt-keys2", exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 1"),
		func() any {
			return alOr(
				xatCallOk(bp, "fvt-keys2", exp2, "f64-vec map-keys empty/-0.0/NaN/ties run 2"),
				func() any {
					return alOr(
						xatCallOk(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 1"),
						func() any {
							return alOr(
								xatCallOk(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 2"),
								func() any {
									return xatCallOk(bp, "fvt-keys", exp, "f64-vec map-keys canonical order run 3")
								},
							)
						},
					)
				},
			)
		},
	)
}

// Run the distinct-`f64-vec` verification suite at both -O1 and -O2.
// !caps: (!fs !net !exec)
func xatF64vRun(dm any, comp any, td any) any {
	return alOr(xatF64vOne(dm, comp, td, nil), func() any { return xatF64vOne(dm, comp, td, true) })
}

// Run all runtime numerics, long-`apply`, descriptive error-message, and distinct-`f64-vec` regressions.
// !caps: (!fs !net !exec)
func xatRtfixRun(dm any, comp any, td any) any {
	return alOr(
		xatRtfixDot(dm, comp, td),
		func() any {
			return alOr(
				xatRtfixDotSandbox(comp, td),
				func() any {
					return alOr(
						xatRtfixApply(dm, comp, td),
						func() any {
							return alOr(
								xatRtfixErrsOne(dm, comp, td, nil),
								func() any {
									return alOr(
										xatRtfixErrsOne(dm, comp, td, true),
										func() any {
											return alOr(xatRtfixTry(dm, comp, td), func() any { return xatF64vRun(dm, comp, td) })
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

// Master runner for Phase 9 security/correctness regressions (D1-D3, sink/trap/else parity, caps, arity, shadowing, rtfix).
// !caps: (!io !fs !net !exec !try)
func xatSecTypesRun(cfg any, td any) any {
	comp := alGet(cfg, "compiler")
	dm := xatDmStart(comp, td, "p9")
	tr := xaTry(
		func() any {
			return alOr(
				xatSecD1One(dm, comp, td, nil),
				func() any {
					return alOr(
						xatSecD1One(dm, comp, td, true),
						func() any {
							return alOr(
								xatSecD1OkOne(
									dm,
									comp,
									td,
									nil,
									"rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err=",
								),
								func() any {
									return alOr(
										xatSecD1OkOne(
											dm,
											comp,
											td,
											true,
											"rc=0 out=(3 65 \"b\" \"c\" \"abc\" \"x\" \"bc\" \"foo\" \"nil\" \"abc\" q 42 t 2 121 \"c\" 4) err=",
										),
										func() any {
											return alOr(
												xatSecD2BadLoop(dm, comp, td, xatSecD2UnboundCases(), xatSecD2Names(), 0),
												func() any {
													return alOr(
														xatSecD2OkOne(dm, comp, td, nil),
														func() any {
															return alOr(
																xatSecD2OkOne(dm, comp, td, true),
																func() any {
																	return alOr(
																		xatSecD2Sandbox(comp, td),
																		func() any {
																			return alOr(
																				xatSecD2Xao(alGet(cfg, "linker"), comp, td),
																				func() any {
																					return alOr(
																						xatSecD3(dm, comp, td),
																						func() any {
																							return alOr(
																								xatSecParExtra(dm, comp, td),
																								func() any {
																									return alOr(
																										xatSecSliceUserFn(dm, comp, td),
																										func() any {
																											return alOr(
																												xatSecCap(alGet(cfg, "cli"), comp, td),
																												func() any {
																													return alOr(
																														xatSecArity(dm, cfg, comp, td),
																														func() any {
																															return alOr(xatSecShadow(dm, comp, td), func() any { return xatRtfixRun(dm, comp, td) })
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
	xatDmStop(dm)
	if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) {
		return alAt(tr, 1)
	} else {
		return alCat("Phase9 exception: ", alStr(alAt(tr, 1)))
	}
}

// Return the Phase 10A performance fixture testing `f64`-struct/XMM TCO, `i64-vec`/`f64-vec`, HAMT, tokenization, and swap-TCO register reclaim.
func xatP10PerfSrc() any {
	return stringJoin(
		[]any{
			"(struct p10v3 (x f64) (y f64) (z f64))",
			"(def- p10-dot-loop ((n i64) (a p10v3) (b p10v3) (acc f64)) -> f64",
			"  (if (fx<= n 0)",
			"    acc",
			"    (p10-dot-loop (fx- n 1) a b",
			"      (f64+ acc",
			"        (f64+ (f64* (p10v3-x a) (p10v3-x b))",
			"              (f64+ (f64* (p10v3-y a) (p10v3-y b))",
			"                    (f64* (p10v3-z a) (p10v3-z b))))))))",
			"(def- p10-xmm4-loop ((n i64) (x f64) (y f64) (z f64) (acc f64)) -> f64",
			"  (if (fx<= n 0)",
			"    acc",
			"    (p10-xmm4-loop (fx- n 1) x y z (f64+ acc (f64+ x (f64+ y z))))))",
			"(def- p10-scan-tok ((s str) (i i64) (n i64)) -> i64",
			"  (if (fx>= i n)",
			"    i",
			"    (if (fx= (char-code-at s i) 32)",
			"      i",
			"      (p10-scan-tok s (fx+ i 1) n))))",
			"(def- br-tokenize-loop (s i n acc)",
			"  (if (fx>= i n)",
			"    (reverse acc)",
			"    (if (fx= (char-code-at s i) 32)",
			"      (br-tokenize-loop s (fx+ i 1) n acc)",
			"      (let* ((j (p10-scan-tok s i n))",
			"             (tok (sub s i j)))",
			"        (br-tokenize-loop s j n (cons tok acc))))))",
			"(def- p10-swap-tco (a b c n acc)",
			"  (if (fx<= n 0)",
			"    (list a b c acc)",
			"    (let* ((x (+ a 1))",
			"           (y (+ b 2)))",
			"      (p10-swap-tco y x c (- n 1) (+ acc x y)))))",
			"(def p10-run-all ()",
			"  (let* (((va p10v3) (make-p10v3 (f64 1) (f64 2) (f64 3)))",
			"         ((vb p10v3) (make-p10v3 (f64 4) (f64 5) (f64 6)))",
			"         ((va2 p10v3) (put va 1 (f64 9)))",
			"         ((vz1 p10v3) (make-p10v3 (f64 0) (f64 2) (f64 3)))",
			"         ((vz2 p10v3) (make-p10v3 (f64* (f64 0) (f64 -1)) (f64 2) (f64 3)))",
			"         ((iv0 i64-vec) (i64-vec-make 4 10))",
			"         ((iv1 i64-vec) (i64-vec-from-list '(1 2 3 4)))",
			"         ((iv2 i64-vec) (i64-vec-set iv0 1 25))",
			"         ((iv3 i64-vec) (put iv1 2 99))",
			"         ((fv1 f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
			"         ((fv2 f64-vec) (f64-vec-from-list (list (f64 10) (f64 20) (f64 30) (f64 40))))",
			"         ((fv-add f64-vec) (f64-vec-add fv1 fv2))",
			"         ((fv-mul f64-vec) (f64-vec-mul fv1 fv2))",
			"         ((fv-sc f64-vec) (f64-vec-scale fv1 (f64 3)))",
			"         ((m0 map) (map))",
			"         ((m1 map) (map 'a 10 'b 20))",
			"         (ts \"  alpha   beta gamma  delta \"))",
			"    (list",
			"      (list (vecp va) (len va) (at va 0) (int (at va 1)) (int (at va 2)) (int (at va 3))",
			"            (vecp va2) (int (p10v3-x va2)) (int (p10v3-y va2))",
			"            (equal va (make-p10v3 (f64 1) (f64 2) (f64 3)))",
			"            (equal va va2) (equal vz1 vz2)",
			"            (format-sexp va) (int (p10v3-x va)) (int (p10v3-y va)) (int (p10v3-z va)))",
			"      (f64->int (p10-dot-loop 5000 va vb (f64 0)))",
			"      (f64->int (p10-xmm4-loop 5000 (f64 1) (f64 2) (f64 3) (f64 0)))",
			"      (list (i64-vecp iv0) (i64-vecp '(1 2)) (i64-vec-len iv0)",
			"            (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)",
			"            (i64-vec-sum iv1) (i64-vec-sum iv2)",
			"            (len iv1) (at iv1 2) (i64-vec-ref iv3 2)",
			"            (equal iv1 (i64-vec-from-list '(1 2 3 4))) (equal iv1 iv3)",
			"            (format-sexp iv1))",
			"      (list (f64->int (f64-vec-sum fv-add))",
			"            (f64->int (f64-vec-sum fv-mul))",
			"            (f64->int (f64-vec-sum fv-sc))",
			"            (f64->int (f64-vec-sum fv1)))",
			"      (list (len m0) (has m0 'a) (get m0 'a)",
			"            (len m1) (has m1 'a) (get m1 'a) (get m1 'b) (has m1 'c) (get m1 'c))",
			"      (br-tokenize-loop ts 0 (len ts) nil)",
			"      (p10-swap-tco 1 2 10 5 0))))",
		},
		"\n",
	)
}

// Phase 10A: compile and verify performance/TCO-reclaim fixture across -O1, -O2, GC64K, static `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
func xatRunP10a(comp any, td any) (any, any) {
	lp := xatPathJoin(td, "p10_perf.aln")
	bp1 := xatPathJoin(td, "p10_o1_elf")
	bp2 := xatPathJoin(td, "p10_o2_elf")
	expOut := "((t 4 __struct_p10v3 1 2 3 t 9 2 t nil t \"#(__struct_p10v3 1.0 2.0 3.0)\" 1 2 3) 160000 30000 (t nil 4 25 10 4 10 55 4 3 99 t nil \"#<i64-vec:4>\") (110 300 30 10) (0 nil nil 2 t 10 20 nil nil) (\"alpha\" \"beta\" \"gamma\" \"delta\") (10 8 10 60))"
	writeFile(lp, xatP10PerfSrc())
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase10A -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase10A -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce, 0
	} else {
		eBin := xatFirstErr(
			[]any{
				xatCheckLddStatic(bp1, "Phase10A -O1 ELF64"),
				xatCheckObjdumpElf(bp1, "Phase10A -O1 ELF64"),
				xatCheckLddStatic(bp2, "Phase10A -O2 ELF64"),
				xatCheckObjdumpElf(bp2, "Phase10A -O2 ELF64"),
			},
		)
		if (!(eBin == nil)) {
			return eBin, 0
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "p10-run-all"}, "", "Phase10A -O1 run")
			if (ok1 == nil) {
				return out1, 0
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "p10-run-all"}, "", "Phase10A -O2 run")
				if (ok2 == nil) {
					return out2, 0
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if (!(alEqual(s1, expOut))) {
						return alCat("Phase10A -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", expOut), 0
					} else if (!(alEqual(s1, s2))) {
						return alCat("Phase10A -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0
					} else {
						ok1g, out1g, err1g := xatExecCheck(
	[]any{bp1, "--gc-size", "65536", "--call", "p10-run-all"},
	"",
	"Phase10A -O1 GC64K",
)
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat("Phase10A -O1 GC64K mismatch: ", out1g), 0
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", "p10-run-all"},
	"",
	"Phase10A -O2 GC64K",
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat("Phase10A -O2 GC64K mismatch: ", out2g), 0
							} else {
								return nil, xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
							}
						}
					}
				}
			}
		}
	}
}

// Assert a subprocess exits non-zero and its combined stdout+stderr contains all required tokens.
// !caps: !exec
func xatExpectFailTokens(argv any, toks any, label any) any {
	res := sysExec(argv, "")
	rc := alHead(res)
	comb := alCat(alHead(alTail(res)), nth(2, res))
	if (rc == 0) {
		return alCat(label, " expected non-zero rc, got 0 (out=", xatTrunc(comb, 180), ")")
	} else {
		miss := xatCheckAllTokens(comb, toks)
		if (miss == nil) {
			return nil
		} else {
			return alCat(label, " ", miss, " in: ", xatTrunc(comb, 200))
		}
	}
}

// Assert a subprocess exits non-zero and its stdout specifically contains all required tokens (for `--json` errors).
// !caps: !exec
func xatExpectFailStdoutTokens(argv any, toks any, label any) any {
	res := sysExec(argv, "")
	rc := alHead(res)
	out := alHead(alTail(res))
	err := nth(2, res)
	if (rc == 0) {
		return alCat(label, " expected non-zero rc, got 0 (out=", xatTrunc(out, 180), ")")
	} else {
		miss := xatCheckAllTokens(out, toks)
		if (miss == nil) {
			return nil
		} else {
			return alCat(label, " ", miss, " in stdout: ", xatTrunc(out, 200), " stderr: ", xatTrunc(err, 120))
		}
	}
}

// Assert a subprocess exits 0 and its stdout contains all required tokens.
// !caps: !exec
func xatExpectOkTokens(argv any, toks any, label any) any {
	ok, out, err := xatExecCheck(argv, "", label)
	if (ok == nil) {
		return out
	} else {
		miss := xatCheckAllTokens(out, toks)
		if (miss == nil) {
			return nil
		} else {
			return alCat(label, " ", miss, " in stdout: ", xatTrunc(out, 200))
		}
	}
}

// Assert a subprocess exits 0 and its trimmed stdout matches an exact expected string.
// !caps: !exec
func xatExpectOkExact(argv any, exp any, label any) any {
	ok, out, err := xatExecCheck(argv, "", label)
	if (ok == nil) {
		return out
	} else {
		got := xatTrim(out)
		if alEqual(got, exp) {
			return nil
		} else {
			return alCat(label, " mismatch got=", xatTrunc(got, 160), " exp=", exp)
		}
	}
}

// Phase 10B: verify `requires`/`ensures` contracts are stripped at `-O2` and enforced under `--check-contracts` (even if user shadows `error`).
// !caps: (!fs !exec)
func xatRunP10b(cliBin any, comp any, td any) any {
	lp := xatPathJoin(td, "p10_contracts.aln")
	bO2 := xatPathJoin(td, "p10_con_o2")
	bChk := xatPathJoin(td, "p10_con_chk")
	src := stringJoin(
		[]any{
			"(def error (message) -1)",
			"(def clamp (x lo hi)",
			"  (requires (<= lo hi))",
			"  (ensures (and (>= result lo) (<= result hi)))",
			"  (if (< x lo) lo (if (> x hi) hi x)))",
			"(def bad-ens (x)",
			"  (ensures (> result 100))",
			"  (+ x 1))",
		},
		"\n",
	)
	writeFile(lp, src)
	return xatFirstErr(
		[]any{
			func() any {
				ok1, out1, err1 := xatExecCheck(
				[]any{cliBin, "--compiler", comp, "--file", lp, "-O2", "--bin", bO2},
				"",
				"Phase10B build -O2",
			)
				if alTruthy(ok1) {
					return nil
				} else {
					return out1
				}
			}(),
			xatExpectOkExact(
				[]any{bO2, "--call", "clamp", "--args", "(5 1 10)"},
				"5",
				"Phase10B -O2 valid clamp",
			),
			xatExpectOkExact(
				[]any{bO2, "--call", "clamp", "--args", "(5 10 1)"},
				"10",
				"Phase10B -O2 stripped requires",
			),
			func() any {
				ok2, out2, err2 := xatExecCheck(
				[]any{cliBin, "--compiler", comp, "--file", lp, "--check-contracts", "--bin", bChk},
				"",
				"Phase10B build --check-contracts",
			)
				if alTruthy(ok2) {
					return nil
				} else {
					return out2
				}
			}(),
			xatExpectOkExact(
				[]any{bChk, "--call", "clamp", "--args", "(5 1 10)"},
				"5",
				"Phase10B chk valid clamp",
			),
			xatExpectFailTokens(
				[]any{bChk, "--call", "clamp", "--args", "(5 10 1)"},
				[]any{"Contract violation: requires in clamp"},
				"Phase10B chk requires",
			),
			xatExpectFailTokens(
				[]any{bChk, "--call", "bad-ens", "--args", "(5)"},
				[]any{"Contract violation: ensures in bad-ens"},
				"Phase10B chk ensures",
			),
		},
	)
}

// Phase 10C: verify static `--caps` enforcement (`none`, `io`, `fs-ro`, `fs`, `exec`) on the CLI.
// !caps: (!fs !exec)
func xatRunP10c(cliBin any, comp any, td any) any {
	pPure := xatPathJoin(td, "p10_pure.aln")
	pFsro := xatPathJoin(td, "p10_cap_fsro.aln")
	pIo := xatPathJoin(td, "p10_cap_io.aln")
	pExec := xatPathJoin(td, "p10_cap_exec.aln")
	outB := xatPathJoin(td, "p10_cap_out")
	writeFile(pPure, "(def p10-pure-ans () 42)\n")
	writeFile(pFsro, "(def p10-read-cfg (p) !fs-ro (read-file p))\n")
	writeFile(pIo, "(def p10-say-hi () !io (print \"hi\"))\n")
	writeFile(pExec, "(def p10-run-cmd () !exec (sys-exec (list \"true\") \"\"))\n")
	return xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", pPure, "--caps", "none", "--bin", outB},
				nil,
				"Phase10C pure --caps none",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", pFsro, "--caps", "none", "--bin", outB},
				[]any{"Capability error", "fs-ro"},
				"Phase10C fs-ro rejected by none",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", pFsro, "--caps", "io", "--bin", outB},
				[]any{"Capability error", "fs-ro"},
				"Phase10C fs-ro rejected by io",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", pFsro, "--caps", "fs-ro", "--bin", outB},
				nil,
				"Phase10C fs-ro accepted by fs-ro",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", pFsro, "--caps", "fs", "--bin", outB},
				nil,
				"Phase10C fs-ro accepted by fs",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", pIo, "--caps", "none", "--bin", outB},
				[]any{"Capability error", "io"},
				"Phase10C io rejected by none",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", pIo, "--caps", "io", "--bin", outB},
				nil,
				"Phase10C io accepted by io",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", pExec, "--caps", "io,fs", "--bin", outB},
				[]any{"Capability error", "exec"},
				"Phase10C exec rejected by io,fs",
			),
		},
	)
}

// Phase 10D: verify W^X `xa-jit-sandbox` return values, fuel/memory limits, capability denial, error handling, and recovery under GC64K.
// !caps: (!fs !exec)
func xatRunP10d(comp any, td any) any {
	lp := xatPathJoin(td, "p10_sb.aln")
	expSb := "(#(ok 42) #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(err \"Capability error in bad: requires !fs-ro (functions are pure by default; annotate !fs-ro if intended)\") #(err \"boom-msg\") #(ok 42))"
	src := stringJoin(
		[]any{
			"(def p10-run-sb () !jit",
			"  (list",
			"    (xa-jit-sandbox '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200)",
			"    (xa-jit-sandbox '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)",
			"    (xa-jit-sandbox '((def bad (p) (read-file p))) \"bad\" '(\"/etc/hosts\") \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def sb-boom () (error \"boom-msg\"))) \"sb-boom\" nil \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def sb-ok2 (x) (* x 6))) \"sb-ok2\" '(7) \"none\" 1048576 100000)))",
		},
		"\n",
	)
	writeFile(lp, src)
	return xatFirstErr(
		[]any{
			xatCmdCallOk(comp, "--jit-aln", lp, "p10-run-sb", expSb, "Phase10D sandbox JIT"),
			xatExpectOkExact(
				[]any{comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "p10-run-sb"},
				expSb,
				"Phase10D sandbox JIT GC64K",
			),
		},
	)
}

// Phase 10E daemon check: start the warm compile daemon, build with `--fast --json`, run the binary, and stop the daemon.
// !caps: (!fs !exec)
func xatRunP10eDaemon(cliBin any, comp any, pPure any, td any) any {
	ddir := xatPathJoin(td, "daemon")
	fastElf := xatPathJoin(td, "p10_fast_elf")
	_mk := sysMkdir(ddir)
	eStart := xatExpectOkTokens(
		[]any{cliBin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"},
		[]any{"\"ok\":true"},
		"Phase10E daemon-start",
	)
	if (!(eStart == nil)) {
		return eStart
	} else {
		eFast := xatFirstErr(
			[]any{
				xatExpectOkTokens(
					[]any{cliBin, "--fast", "--daemon-dir", ddir, "--file", pPure, "--bin", fastElf, "--json"},
					[]any{"\"ok\":true", "\"backend\":\"daemon\""},
					"Phase10E --fast",
				),
				xatCallOk(fastElf, "p10-pure-ans", "42", "Phase10E fast elf run"),
			},
		)
		eStop := xatExpectOkTokens(
			[]any{cliBin, "--daemon-stop", "--daemon-dir", ddir, "--json"},
			[]any{"\"ok\":true"},
			"Phase10E daemon-stop",
		)
		if (!(eFast == nil)) {
			return eFast
		} else {
			return eStop
		}
	}
}

// Verify warm daemon resolves relative paths per client CWD, rejects aliased outputs, preserves binaries on failed builds, and detects compiler replacement.
// !caps: !exec
func xatCheckDaemonClientIsolation(cli any, comp any, td any) any {
	script := stringJoin(
		[]any{
			"set -eu",
			"cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"",
			"root=$PWD/daemon-isolation; mkdir -p \"$root/a\" \"$root/b\"",
			"cp -- \"$comp\" \"$root/compiler\"",
			"export PATH=/usr/bin:/bin",
			"trap '\"$cli\" --daemon-stop --daemon-dir \"$root/daemon\" >/dev/null 2>&1 || true' EXIT",
			"printf '%s\\n' '(def answer () 11)' > \"$root/a/input.aln\"",
			"printf '%s\\n' '(def answer () 22)' > \"$root/b/input.aln\"",
			"(cd \"$root/a\" && \"$cli\" --compiler \"$root/compiler\" --daemon-start --daemon-dir \"$root/daemon\")",
			"cd \"$root/b\"",
			"build() { \"$cli\" --compiler \"$root/compiler\" --daemon-dir \"$root/daemon\" --json \"$@\"; }",
			"build --file input.aln --bin direct --fast > fast.json",
			"grep -F '\"backend\":\"daemon\"' fast.json",
			"[ \"$(./direct --call answer)\" = 22 ]",
			"printf '%s\\n' input.aln > ../manifest",
			"build --aln-manifest ../manifest --bin warm --fast > fast.json",
			"grep -F '\"backend\":\"daemon\"' fast.json",
			"build --aln-manifest ../manifest --bin cold",
			"[ \"$(./warm --call answer)\" = \"$(./cold --call answer)\" ]",
			"cp -- warm original",
			"ln -- input.aln alias",
			"if build --file input.aln --bin alias; then exit 1; fi",
			"grep -Fx '(def answer () 22)' input.aln",
			"printf '%s\\n' '(def incomplete (' > input.aln",
			"if build --file input.aln --bin warm; then exit 1; fi",
			"cmp -- original warm",
			"if build --file input.aln --bin warm --fast; then exit 1; fi",
			"cmp -- original warm",
			"printf '%s\\n' '(def answer () 33)' > input.aln",
			"cp -- \"$comp\" ../replacement; mv -T -- ../replacement ../compiler",
			"if build --daemon-start; then exit 1; fi",
			"build --file input.aln --bin warm --fast > fast.json",
			"grep -F '\"backend\":\"x86-64\"' fast.json",
			"[ \"$(./warm --call answer)\" = 33 ]",
		},
		"\n",
	)
	res := sysExec([]any{"/bin/sh", "-c", script, "_", cli, comp, td}, "")
	if (alHead(res) == 0) {
		return nil
	} else {
		return alCat("daemon client isolation: ", alHead(alTail(res)), nth(2, res))
	}
}

// Verify daemon CLI clients time out cleanly against a stalled peer socket without deleting the socket.
// !caps: (!fs !exec)
func xatCheckDaemonClientDeadline(cli any, comp any, td any) any {
	source := xatPathJoin(td, "daemon-delayed-peer.aln")
	peer := xatPathJoin(td, "daemon-delayed-peer")
	script := stringJoin(
		[]any{
			"set -eu",
			"mkdir -m 700 -- \"$3\"",
			"\"$2\" --call delayed --arg \"$3/alien.sock\" >/dev/null 2>&1 & peer=$!",
			"trap 'kill \"$peer\" 2>/dev/null || true; wait \"$peer\" 2>/dev/null || true' EXIT",
			"i=0; until [ -S \"$3/alien.sock\" ]; do [ \"$i\" -lt 100 ]; i=$((i+1)); sleep 0.02; done",
			"/usr/bin/timeout 3s \"$1\" --daemon-status --daemon-dir \"$3\" --json > \"$3/reply\"",
			"grep -F '\"running\":false' \"$3/reply\"",
			"rc=0; /usr/bin/timeout 3s \"$1\" --daemon-stop --daemon-dir \"$3\" --json > \"$3/reply\" || rc=$?",
			"[ \"$rc\" = 1 ]",
			"grep -F 'RPC deadline' \"$3/reply\"",
			"[ -S \"$3/alien.sock\" ]",
		},
		"\n",
	)
	writeFile(
		source,
		alCat("(def delayed (path) (!net !exec)\n", "  (let* ((listener (unix-listen path))\n", "         (first (unix-accept listener))\n", "         (_ping (unix-read-line-bounded first 128 2000))\n", "         (second (unix-accept listener))\n", "         (_quit (unix-read-line-bounded second 128 2000)))\n", "    (sys-exec (list \"/bin/sleep\" \"4\") \"\")\n", "    (unix-close second) (unix-close first) (unix-close listener)))\n"),
	)
	return alOr(
		xatCompileElf(
			comp,
			"xa-compile-air-m4b-elf-packed",
			source,
			peer,
			"daemon client deadline fixture",
		),
		func() any {
			return func() any {
				res := sysExec([]any{"/bin/sh", "-c", script, "_", cli, peer, xatPathJoin(td, "daemon-delayed")}, "")
				if (alHead(res) == 0) {
					return nil
				} else {
					return alCat("daemon client deadline: ", alHead(alTail(res)), nth(2, res))
				}
			}()
		},
	)
}

// Verify atomic CLI build artifact publication rejects input-aliasing outputs, preserves prior binaries on compiler failure, and creates nested output dirs.
// !caps: (!io !fs-ro !fs-rw !exec)
func xatCheckBuildPublication(cli any, comp any, td any) any {
	script := stringJoin(
		[]any{
			"set -eu",
			"cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"",
			"mkdir -m 700 build-publication; cd build-publication",
			"export PATH=/usr/bin:/bin",
			"cp -- \"$comp\" compiler",
			"printf '%s\\n' '(def answer () 42)' > input.aln",
			"printf '%s\\n' input.aln > manifest",
			"printf '%s\\n' '(module helper (export value) (def value () 42))' > helper.aln",
			"printf '%s\\n' '(import helper)' '(def answer () (value))' > importer.aln",
			"build() { \"$cli\" --compiler ./compiler --json \"$@\"; }",
			"reject() { if build \"$@\" > reply; then exit 1; fi; grep -F alias reply; }",
			"reject --file input.aln --bin compiler",
			"reject --aln-manifest manifest --bin manifest",
			"reject --file importer.aln --bin helper.aln",
			"cmp -- \"$comp\" compiler",
			"build --file input.aln --bin result",
			"[ \"$(./result --call answer)\" = 42 ]",
			"cp -- result original",
			"printf '%s\\n' '(def answer () 43)' > input.aln",
			"printf '%s\\n' '#!/bin/sh' 'exit 1' > broken-compiler",
			"chmod +x broken-compiler",
			"if build --compiler ./broken-compiler --file input.aln --bin result; then exit 1; fi",
			"cmp -- original result",
			"build --file input.aln --xao-cache cache --bin new/nested/app",
			"[ \"$(new/nested/app --call answer)\" = 43 ]",
		},
		"\n",
	)
	res := sysExec([]any{"/bin/sh", "-c", script, "_", cli, comp, td}, "")
	if (alHead(res) == 0) {
		return nil
	} else {
		return alCat("build artifact publication: ", alHead(alTail(res)), nth(2, res))
	}
}

// Phase 10E: verify `--json` diagnostics, `--setup-git-diff --dry-run`, removal of legacy `--*-lisp*` flags, daemon lifecycle, and build publication.
// !caps: (!io !fs !exec)
func xatRunP10e(cliBin any, comp any, td any) any {
	pPure := xatPathJoin(td, "p10_pure.aln")
	pFsro := xatPathJoin(td, "p10_cap_fsro.aln")
	pTerr := xatPathJoin(td, "p10_type_err.aln")
	outB := xatPathJoin(td, "p10_json_elf")
	writeFile(pTerr, "(defun p10-te ((n i64)) -> i64 n)\n(defun xa-cli-main () (p10-te \"bad\"))\n")
	return xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", pPure, "--bin", outB, "--json"},
				[]any{"\"ok\":true", "\"stage\":\"compile\""},
				"Phase10E --json compile",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--compiler", comp, "--file", pTerr, "--json"},
				[]any{"\"ok\":false", "\"kind\":\"type_error\""},
				"Phase10E --json type_error",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--compiler", comp, "--file", pFsro, "--caps", "none", "--json"},
				[]any{"\"ok\":false", "\"kind\":\"capability_error\""},
				"Phase10E --json capability_error",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--setup-git-diff", "py", "--dry-run", "--json"},
				[]any{"\"ok\":true", "diff.alien.textconv", "\"attr\":\"*.aln diff=alien\""},
				"Phase10E --setup-git-diff --dry-run --json",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--lisp-file-arg", pPure},
				[]any{"unknown argument"},
				"Phase10E CLI rejects removed --lisp-file-arg",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--lisp-manifest", pPure},
				[]any{"unknown argument"},
				"Phase10E CLI rejects removed --lisp-manifest",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--jit-lisp", pPure},
				[]any{"unknown argument"},
				"Phase10E CLI rejects removed --jit-lisp",
			),
			xatExpectFailTokens(
				[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--lisp-file-arg", pPure},
				[]any{"unknown option"},
				"Phase10E runtime rejects removed --lisp-file-arg",
			),
			xatExpectFailTokens(
				[]any{comp, "--call", "xa-compile-air-m4b-elf-packed", "--lisp-manifest", pPure},
				[]any{"unknown option"},
				"Phase10E runtime rejects removed --lisp-manifest",
			),
			xatExpectFailTokens(
				[]any{comp, "--jit-lisp", pPure},
				[]any{"unknown option"},
				"Phase10E runtime rejects removed --jit-lisp",
			),
			xatRunP10eDaemon(cliBin, comp, pPure, td),
			xatCheckDaemonClientIsolation(cliBin, comp, td),
			xatCheckDaemonClientDeadline(cliBin, comp, td),
			xatCheckBuildPublication(cliBin, comp, td),
		},
	)
}

// Verify compiler safety binary outputs for lexical shadowing, conditional `bind`, nested slice bounds, string bounds, and fixnum traps.
// !caps: !exec
func xatCheckCompilerSafetyOutput(bin any, extra any) any {
	return xatFirstErr(
		[]any{
			xatExpectOkExact(
				append([]any{bin, "--call", "safe-calls"}, extra),
				"(11 12 13 (15 nil) 17 19)",
				"compiler lexical binding parity",
			),
			xatExpectOkExact(
				append([]any{bin, "--call", "safe-values"}, extra),
				"((nil nil) (1 2) (nil nil) (5 6))",
				"conditional bind result counts",
			),
			xatExpectOkExact(
				append([]any{bin, "--call", "safe-slices"}, extra),
				"(\"cd\" \"cd\" cd t 32)",
				"nested slice parity",
			),
			xatExpectFailTokens(
				append([]any{bin, "--call", "nested-slice", "--args", "(5)"}, extra),
				[]any{"out of bounds"},
				"nested slice uses view bounds",
			),
			xatExpectOkExact(
				append([]any{bin, "--call", "safe-strings", "--args", "(\"abc\" -1)"}, extra),
				"(\"c\" \"c\" 99 3)",
				"compiler string access parity",
			),
			xatExpectFailTokens(
				append([]any{bin, "--call", "safe-strings", "--args", "(\"abc\" 3)"}, extra),
				[]any{"out of bounds"},
				"native string bounds check",
			),
			xatExpectFailTokens(
				append([]any{bin, "--call", "fixed-operand", "--args", "(\"abc\")"}, extra),
				[]any{"Expected integer"},
				"native fixnum operand check",
			),
		},
	)
}

// Compile and run the compiler lexical-binding, slice-view, and native bounds/fixnum safety suite across -O1/-O2/GC64K.
// !caps: (!fs !exec)
func xatRunCompilerSafety(comp any, td any) any {
	input := xatPathJoin(td, "compiler-safety.aln")
	bin1 := xatPathJoin(td, "compiler-safety-o1")
	bin2 := xatPathJoin(td, "compiler-safety-o2")
	src := stringJoin(
		[]any{
			"(def not (x) (if (eq x 'sentinel) t (if x nil t)))",
			"(def pair-values (x) (values x x))",
			"(def module-predicate () (if (not 'sentinel) 11 0))",
			"(def local-predicate () (let ((not (lambda (x) t))) (if (not t) 12 0)))",
			"(def scalar-call () (let ((cons (lambda (x y) (list y x)))) (car (cons 0 13))))",
			"(def bound-producer () (let ((pair-values (lambda (x) x))) (bind (a b) (pair-values 15) (list a b))))",
			"(def matching (__xm_1) (match 0 (0 __xm_1) (_ nil)))",
			"(def alias-call (target) (let ((alias target)) (alias)))",
			"(def safe-calls () (list (module-predicate) (local-predicate) (scalar-call) (bound-producer) (matching 17) (alias-call (lambda () 19))))",
			"(def safe-strings (s i) (list (string-ref s i) (funcall string-ref s i) (char-code (string-ref s i)) (string-length s)))",
			"(def conditional-values (else) (cond (else (values 1 2))))",
			"(def case-values (key) (case key (1 (values 3 4)) (otherwise (values 5 6))))",
			"(def safe-values ()",
			"  (list (bind (a b) (conditional-values nil) (list a b))",
			"        (bind (a b) (conditional-values t) (list a b))",
			"        (bind (a b) (case-values 0) (list a b))",
			"        (bind (a b) (case-values 'otherwise) (list a b))))",
			"(def nested-slice (end) (slice-to-string (slice (slice \"abcdef\" 1 5) 1 end)))",
			"(def safe-slices ()",
			"  (let* ((outer (slice \"abcdef\" 1 5)) (inner (slice outer 1 3)))",
			"    (list (slice-to-string inner) (str inner) (sym inner) (slice-eq inner \"cd\")",
			"          (get (map (slice \"xxcdxx\" 2 4) 32) inner))))",
			"(def fixed-operand (x) (fx+ x 0))",
		},
		"\n",
	)
	writeFile(input, src)
	return alOr(
		xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", input, bin1, "compiler safety -O1"),
		func() any {
			return alOr(
				xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", input, bin2, "compiler safety -O2"),
				func() any {
					return alOr(
						xatCheckCompilerSafetyOutput(bin1, nil),
						func() any {
							return alOr(
								xatCheckCompilerSafetyOutput(bin2, nil),
								func() any {
									return alOr(
										xatCheckCompilerSafetyOutput(bin1, []any{"--gc-size", "65536"}),
										func() any {
											return xatCheckCompilerSafetyOutput(bin2, []any{"--gc-size", "65536"})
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

// Return fixture testing captured slices outliving actor exit, `mmap-file` truncation snapshots, Unix socket ownership/generations, and BigInt multiply fuel.
func xatNativeRuntimeSafetySrc() any {
	return stringJoin(
		[]any{
			"(def captured-worker (parent) !actors",
			"  (let* ((owned (cat \"pref\" \"ix-abc\"))",
			"         (view (slice owned (- (len owned) 3) (len owned)))",
			"         (through-vector (vec (lambda () (slice-to-string view))))",
			"         (child (spawn (lambda ()",
			"                          (progn (recv)",
			"                                 (send parent",
			"                                   (list (slice-to-string view)",
			"                                         (funcall (at through-vector 0))))))",
			"                       nil)))",
			"    (send parent child)",
			"    (recv)))",
			"",
			"(def actor-lifetime () !actors",
			"  (let* ((parent (self))",
			"         (origin (spawn captured-worker (list parent)))",
			"         (_watch (monitor origin))",
			"         (child (recv))",
			"         (_release (send origin 'done))",
			"         (exit-note (recv)))",
			"    (if (eq (car exit-note) 'down)",
			"      (progn (send child 'read) (cdr (recv-timeout 2000)))",
			"      nil)))",
			"",
			"(def file-snapshot (path) !fs",
			"  (write-file path \"snapshot\")",
			"  (let ((previous (mmap-file path)))",
			"    (write-file path \"\")",
			"    (let ((result (list previous (len (mmap-file path)))))",
			"      (sys-unlink path)",
			"      result)))",
			"",
			"(def sockets (path) (!net !fs)",
			"  (let* ((first (unix-listen path))",
			"         (mode (fxand (nth 2 (sys-stat path)) 511))",
			"         (occupied (unix-listen path))",
			"         (client (unix-connect path))",
			"         (server (unix-accept first))",
			"         (sent (unix-write-bounded client (cat \"hello\" (bytes-byte 10) \"partial\") 1000))",
			"         (payload (unix-read-line-bounded server 5 1000))",
			"         (_closed-client (unix-close client))",
			"         (partial (unix-read-line-bounded server 8 1000))",
			"         (_closed-server (unix-close server))",
			"         (closed (unix-close first))",
			"         (stale-path (unix-listen path))",
			"         (_unlinked (sys-unlink path))",
			"         (second (unix-listen path))",
			"         (stale-handle (unix-close first)))",
			"    (unix-close second)",
			"    (sys-unlink path)",
			"    (list mode occupied closed stale-path (not (eq first second)) stale-handle sent payload partial)))",
			"",
			"(def product-fuel () !jit",
			"  (let ((forms '((def multiply (a b) (* a b))))",
			"        (args '(18446744073709551617 18446744073709551617)))",
			"    (list",
			"      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 3) 0)",
			"      (at (xa-jit-sandbox forms \"multiply\" args \"none\" 1048576 100) 0))))",
		},
		"\n",
	)
}

// Run the native runtime safety checks under 64KB GC for actor slice lifetimes, file snapshots, and Unix sockets.
// !caps: !exec
func xatCheckNativeRuntimeSafety(bin any, scratch any) any {
	flags := []any{bin, "--gc-size", "65536", "--call"}
	return xatFirstErr(
		[]any{
			xatExpectOkExact(
				append(flags, []any{"actor-lifetime"}),
				"(\"abc\" \"abc\")",
				"captured actor slices survive parent exit",
			),
			xatExpectOkExact(
				append(flags, []any{"file-snapshot", "--arg", xatPathJoin(scratch, "snapshot.txt")}),
				"(\"snapshot\" 0)",
				"file snapshots survive truncation",
			),
			xatExpectOkExact(
				append(flags, []any{"sockets", "--arg", xatPathJoin(scratch, "native.sock")}),
				"(384 nil t nil t nil t \"hello\" nil)",
				"Unix listener ownership, handle generations and bounded framing",
			),
		},
	)
}

// Compile and verify native runtime safety at -O1/-O2 plus sandbox BigInt multiply fuel metering.
// !caps: (!fs !exec)
func xatRunNativeRuntimeSafety(comp any, td any) any {
	input := xatPathJoin(td, "native-runtime-safety.aln")
	bin1 := xatPathJoin(td, "native-runtime-safety-o1")
	bin2 := xatPathJoin(td, "native-runtime-safety-o2")
	writeFile(input, xatNativeRuntimeSafetySrc())
	return alOr(
		xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", input, bin1, "native runtime safety -O1"),
		func() any {
			return alOr(
				xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", input, bin2, "native runtime safety -O2"),
				func() any {
					return alOr(
						xatCheckNativeRuntimeSafety(bin1, td),
						func() any {
							return alOr(
								xatCheckNativeRuntimeSafety(bin2, td),
								func() any {
									return xatCmdCallOk(
										comp,
										"--jit-aln",
										input,
										"product-fuel",
										"(err ok)",
										"sandbox BigInt multiply charges fuel",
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

// Phase 10: run Proposals 1-5 (10A perf/TCO, 10B contracts + compiler/runtime safety, 10C caps, 10D W^X sandbox, 10E agent DX/daemon).
// !caps: (!io !fs !exec)
func xatRunPhase10(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	if (alEqual(cliBin, "") || (xatStatExists(cliBin) == nil)) {
		return alCat("Phase10 missing alien CLI binary: ", cliBin)
	} else {
		e10a, gcN := xatRunP10a(comp, td)
		if (!(e10a == nil)) {
			return e10a
		} else {
			e10b := alOr(
				xatRunP10b(cliBin, comp, td),
				func() any {
					return alOr(xatRunCompilerSafety(comp, td), func() any { return xatRunNativeRuntimeSafety(comp, td) })
				},
			)
			if (!(e10b == nil)) {
				return e10b
			} else {
				e10c := xatRunP10c(cliBin, comp, td)
				if (!(e10c == nil)) {
					return e10c
				} else {
					e10d := xatRunP10d(comp, td)
					if (!(e10d == nil)) {
						return e10d
					} else {
						e10e := xatRunP10e(cliBin, comp, td)
						if (!(e10e == nil)) {
							return e10e
						} else {
							ms := xatMsSince(t0)
							print(alCat("  [PASS] Phase 10 (", alStr(ms), " ms): ", "f64-struct+xmm-TCO + i64/f64-vec + HAMT + TCO-reclaim(-O1==-O2==GC64K(", alStr(gcN), ")) + ", "contracts + caps + W^X sandbox(6) + DX(--json/git-diff/daemon) OK"))
							return nil
						}
					}
				}
			}
		}
	}
}

// Return the Phase 11A fixture testing `RAW_I64_STRUCT` (incl. BigInt fields), `mmap-file` parity, and SSE2 `f64-vec` ops across lengths 0..17.
func xatP11SimdI64Src() any {
	return stringJoin(
		[]any{
			"(struct p11span (lo i64) (hi i64))",
			"(def- p11-seq-list ((i i64) (n i64) (base f64) (acc list)) -> list",
			"  (if (fx>= i n)",
			"    (reverse acc)",
			"    (p11-seq-list (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))",
			"(def- p11-check-simd-len ((n i64))",
			"  (let* ((xs (p11-seq-list 0 n (f64 1) nil))",
			"         (ys (p11-seq-list 0 n (f64 2) nil))",
			"         (fx (f64-vec-from-list xs))",
			"         (fy (f64-vec-from-list ys))",
			"         (fd (f64-vec-dot fx fy))",
			"         (fa (f64-vec-add fx fy))",
			"         (fm (f64-vec-mul fx fy))",
			"         (fs (f64-vec-scale fx (f64 3)))",
			"         (fxp (f64-vec-axpy (f64 2) fx fy)))",
			"    (list (f64-vec-len fx)",
			"          (f64->int fd)",
			"          (f64->int (f64-vec-sum fx))",
			"          (f64->int (f64-vec-sum fa))",
			"          (f64->int (f64-vec-sum fm))",
			"          (f64->int (f64-vec-sum fs))",
			"          (f64->int (f64-vec-sum fxp)))))",
			"(def p11-run-a () !fs-ro",
			"  (let* ((s0 (make-p11span 10 20))",
			"         (s1 (put s0 1 99))",
			"         (s2 (p11span-with-hi s0 42))",
			"         (sb (put s0 1 \"str\"))",
			"         (tn (+ 1152921504606846976 9876543210))",
			"         (tbig (+ tn 1234567))",
			"         (st (make-p11span tn tbig))",
			"         (mf (mmap-file \"Makefile\"))",
			"         (rf (read-file \"Makefile\"))",
			"         (sl (slice mf 0 16)))",
			"    (list",
			"      (list (vecp s0) (p11span-p s0) (len s0)",
			"            (at s0 0) (at s0 1) (at s0 2)",
			"            (p11span-lo s1) (p11span-hi s2) (p11span-p s1) (at s0 1)",
			"            (vecp sb) (len sb) (at sb 0) (at sb 1) (at sb 2)",
			"            (equal s0 (make-p11span 10 20)) (equal s0 s1) (equal s0 sb)",
			"            (format-sexp s0) (format-sexp sb)",
			"            (> tn 1152921504606846976)",
			"            (= (p11span-lo st) tn) (= (p11span-hi st) tbig)",
			"            (= (at st 1) tn) (= (at st 2) tbig)",
			"            (equal st (make-p11span tn tbig)))",
			"      (list (equal mf rf) (= (len mf) (len rf)) (> (len mf) 100)",
			"            (equal (sub mf 0 16) (sub rf 0 16))",
			"            (len sl) (equal (str sl) (sub rf 0 16)))",
			"      (list (p11-check-simd-len 0)",
			"            (p11-check-simd-len 1)",
			"            (p11-check-simd-len 3)",
			"            (p11-check-simd-len 8)",
			"            (p11-check-simd-len 17)))))",
		},
		"\n",
	)
}

// Phase 11A: verify SSE2 SIMD, `RAW_I64_STRUCT`, and `mmap-file` across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
func xatRunP11a(comp any, td any) (any, any) {
	lp := xatPathJoin(td, "p11_simd_i64.aln")
	bp1 := xatPathJoin(td, "p11_a_o1_elf")
	bp2 := xatPathJoin(td, "p11_a_o2_elf")
	expOut := "((t t 3 __struct_p11span 10 20 99 42 t 10 t 3 __struct_p11span \"str\" 20 t nil nil \"#(__struct_p11span 10 20)\" \"#(__struct_p11span \\\"str\\\" 20)\" t t t t t t) (t t t t 16 t) ((0 0 0 0 0 0 0) (1 2 1 3 2 3 4) (3 20 6 15 20 18 21) (8 240 36 80 240 108 116) (17 1938 153 323 1938 459 476)))"
	writeFile(lp, xatP11SimdI64Src())
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase11A -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase11A -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce, 0
	} else {
		eBin := xatFirstErr(
			[]any{
				xatCheckLddStatic(bp1, "Phase11A -O1 ELF64"),
				xatCheckObjdumpElf(bp1, "Phase11A -O1 ELF64"),
				xatCheckLddStatic(bp2, "Phase11A -O2 ELF64"),
				xatCheckObjdumpElf(bp2, "Phase11A -O2 ELF64"),
			},
		)
		if (!(eBin == nil)) {
			return eBin, 0
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "p11-run-a"}, "", "Phase11A -O1 run")
			if (ok1 == nil) {
				return out1, 0
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "p11-run-a"}, "", "Phase11A -O2 run")
				if (ok2 == nil) {
					return out2, 0
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if (!(alEqual(s1, expOut))) {
						return alCat("Phase11A -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", expOut), 0
					} else if (!(alEqual(s1, s2))) {
						return alCat("Phase11A -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0
					} else {
						ok1g, out1g, err1g := xatExecCheck([]any{bp1, "--gc-size", "65536", "--call", "p11-run-a"}, "", "Phase11A -O1 GC64K")
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat("Phase11A -O1 GC64K mismatch: ", out1g), 0
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", "p11-run-a"},
	"",
	"Phase11A -O2 GC64K",
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat("Phase11A -O2 GC64K mismatch: ", out2g), 0
							} else {
								return nil, xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 11B fixture exercising recursive ADTs (`Expr`, `Opt`), exhaustive `match`, `decreases` contracts, and `t`-shadowing.
func xatP11AdtSrc() any {
	return stringJoin(
		[]any{
			"(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)) (Neg (e Expr)))",
			"(data Opt (None) (Some (val i64)))",
			"(def eval-expr ((e Expr)) -> i64",
			"  (match e",
			"    ((Lit n) n)",
			"    ((Add a b) (+ (eval-expr a) (eval-expr b)))",
			"    ((Neg x) (- 0 (eval-expr x)))))",
			"(def opt-or ((o Opt) (d i64)) -> i64",
			"  (match o",
			"    (None d)",
			"    ((Some v) v)))",
			"(def sum-to ((n i64)) -> i64",
			"  (requires (>= n 0))",
			"  (decreases n)",
			"  (ensures (>= result 0))",
			"  (if (= n 0) 0 (+ n (sum-to (- n 1)))))",
			"(def t-shadow-len ((t str)) -> i64 (len t))",
			"(def run-p11-adt ()",
			"  (let ((e (Add (Lit 5) (Neg (Lit 2)))))",
			"    (list",
			"      (expr-p e)",
			"      (add-p e)",
			"      (lit-n (add-a e))",
			"      (eval-expr e)",
			"      (and (opt-p (None)) (and (none-p (None)) (and (some-p (Some 9)) (= (t-shadow-len \"ok\") 2))))",
			"      (opt-or (Some 9) 77)",
			"      (opt-or (None) 77)",
			"      (sum-to 10))))",
		},
		"\n",
	)
}

// Phase 11B: verify ADT/`match` at -O1/-O2, `--check-contracts` violation trapping, and 3 compile-time match errors (non-exhaustive, dup, arity).
// !caps: (!fs !exec)
func xatRunP11b(cliBin any, comp any, td any) any {
	lp := xatPathJoin(td, "p11_adt.aln")
	bp1 := xatPathJoin(td, "p11_b_o1_elf")
	bp2 := xatPathJoin(td, "p11_b_o2_elf")
	bChk := xatPathJoin(td, "p11_b_chk_elf")
	me1 := xatPathJoin(td, "p11_me1_nonexh.aln")
	me2 := xatPathJoin(td, "p11_me2_dup.aln")
	me3 := xatPathJoin(td, "p11_me3_arity.aln")
	meElf := xatPathJoin(td, "p11_me_elf")
	expOut := "(t t 5 3 t 9 77 55)"
	writeFile(lp, xatP11AdtSrc())
	writeFile(
		me1,
		alCat("(data Color (Red) (Green) (Blue))\n", "(def cval ((c Color)) -> i64 (match c (Red 1) (Green 2)))\n", "(def xa-cli-main () (cval (Red)))\n"),
	)
	writeFile(
		me2,
		alCat("(data Color (Red) (Green) (Blue))\n", "(def cval ((c Color)) -> i64 (match c (Red 1) (Red 2) (Green 3) (Blue 4)))\n", "(def xa-cli-main () (cval (Red)))\n"),
	)
	writeFile(
		me3,
		alCat("(data Opt2 (None2) (Some2 (v i64)))\n", "(def oval ((o Opt2)) -> i64 (match o (None2 0) ((Some2 a b) (+ a b))))\n", "(def xa-cli-main () (oval (None2)))\n"),
	)
	return xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase11B -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase11B -O2"),
			xatCallOk(bp1, "run-p11-adt", expOut, "Phase11B -O1 run"),
			xatCallOk(bp2, "run-p11-adt", expOut, "Phase11B -O2 run"),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "--check-contracts", "--bin", bChk},
				nil,
				"Phase11B build --check-contracts",
			),
			xatExpectFailTokens(
				[]any{bChk, "--call", "sum-to", "--args", "(-3)"},
				[]any{"Contract violation"},
				"Phase11B sum-to(-3) Contract violation",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					me1,
					"--out-elf",
					meElf,
				},
				[]any{"Non-exhaustive match"},
				"Phase11B non-exhaustive match",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--compiler", comp, "--file", me1, "--json"},
				[]any{"\"ok\":false", "\"kind\":\"match_error\""},
				"Phase11B --json match_error",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					me2,
					"--out-elf",
					meElf,
				},
				[]any{"Match error: duplicate pattern"},
				"Phase11B duplicate pattern",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					me3,
					"--out-elf",
					meElf,
				},
				[]any{"Match error: variant"},
				"Phase11B wrong variant arity",
			),
		},
	)
}

// Phase 11C: verify `--verify-native` (with/without `--opt`, spoofed opt count rejection, conflicting flags) and Lean 4 `--verify` when installed.
// !caps: (!io !fs !exec)
func xatRunP11c(cliBin any, td any) any {
	lp := xatPathJoin(td, "p11_verify.aln")
	lpBad := xatPathJoin(td, "p11_verify_bad.aln")
	lpOpt := xatPathJoin(td, "p11_verify_opt.aln")
	lpReq := xatPathJoin(td, "p11_verify_req.aln")
	lpModimp := xatPathJoin(td, "p11_verify_modimp.aln")
	noexec := xatPathJoin(td, "p11_noexec_bin")
	spoofOpt := xatPathJoin(td, "p11_spoof_opt.sh")
	src := stringJoin(
		[]any{
			"(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))",
			"(def size-expr ((e Expr)) -> i64",
			"  (ensures (and (>= result 1) (<= result 1000000)))",
			"  (match e",
			"    ((Lit _) 1)",
			"    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b))))) (if (> s 1000000) 1000000 s)))))",
			"(def sum-to ((n i64)) -> i64",
			"  (requires (and (>= n 0) (<= n 1000000)))",
			"  (decreases n)",
			"  (ensures (and (>= result 0) (<= result (* n 1000000))))",
			"  (if (= n 0) 0 (+ n (sum-to (- n 1)))))",
		},
		"\n",
	)
	srcOpt := stringJoin(
		[]any{
			"(def mul2 ((x i64)) -> i64",
			"  (requires (and (>= x -1000) (<= x 1000)))",
			"  (ensures (= result (* x 2)))",
			"  (fx* x 2))",
		},
		"\n",
	)
	srcReq := "(def pos-only ((x i64 (> x 0))) -> i64 x)\n"
	srcModimp := stringJoin(
		[]any{
			"(module m (export Box make-Box) (struct (Box a) (v a)))",
			"(module app",
			"  (import m :only (Box make-Box))",
			"  (export f)",
			"  (def f ((b (Box (list i64)))) -> (Box (list i64)) b))",
		},
		"\n",
	)
	spoofSh := stringJoin(
		[]any{
			"#!/bin/sh",
			"src=\"\"; out=\"\"",
			"while [ $# -gt 0 ]; do",
			"  if [ \"$1\" = \"--file\" ]; then src=\"$2\"; shift 2",
			"  elif [ \"$1\" = \"--out\" ]; then out=\"$2\"; shift 2",
			"  else shift; fi",
			"done",
			"cp \"$src\" \"$out\"",
			"echo \"OPT defuns=1 rewritten=9 verified=9\"",
		},
		"\n",
	)
	writeFile(lp, src)
	writeFile(
		lpBad,
		"(def bad-c ((x i64)) -> i64 (requires (>= x 0)) (ensures (> result 100)) (+ x 1))\n",
	)
	writeFile(lpOpt, srcOpt)
	writeFile(lpReq, srcReq)
	writeFile(lpModimp, srcModimp)
	writeFile(noexec, "#!/bin/sh\nexit 0\n")
	writeFile(spoofOpt, spoofSh)
	sysExec([]any{"/bin/chmod", "+x", spoofOpt}, "")
	return xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{cliBin, "--verify-native", "--file", lp, "--json"},
				[]any{
					"\"ok\":true",
					"\"stage\":\"verify-native\"",
					"\"backend\":\"native\"",
					"\"contracts\":2",
					"\"specs\":2",
				},
				"Phase11C --verify-native --json",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--verify", "--native", "--opt", "--file", lp, "--json"},
				[]any{
					"\"ok\":true",
					"\"stage\":\"verify-native\"",
					"\"optimized_contracts_checked\":true",
					"\"opt_equiv_verified\":true",
					"\"specs\":2",
				},
				"Phase11C --verify --native --opt --json",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--verify-native", "--opt", "--file", lpOpt, "--json"},
				[]any{
					"\"ok\":true",
					"\"stage\":\"verify-native\"",
					"\"opt_rewrites_verified\":1",
					"\"opt_equiv_verified\":true",
					"\"opt_equiv_certs\":",
				},
				"Phase11C --verify-native --opt fx*2->fxshl equiv",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--verify-native", "--file", lpReq, "--json"},
				[]any{"\"ok\":true", "\"contracts\":1", "\"specs\":1", "\"laws\":0"},
				"Phase11C --verify-native param-refinement specs=1",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--verify-native", "--file", lpModimp, "--json"},
				[]any{"\"ok\":true", "\"contracts\":0", "\"specs\":0"},
				"Phase11C --verify-native out-of-order module import",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--file", lpBad, "--json"},
				[]any{"\"ok\":false"},
				"Phase11C --verify-native rejects false ensures",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--opt", "--opt-bin", spoofOpt, "--file", lpOpt, "--json"},
				[]any{"\"ok\":false", "mismatch"},
				"Phase11C --verify-native rejects spoofed opt rewritten count",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--opt", "--opt-laws", "/dev/null", "--file", lp, "--json"},
				[]any{"\"ok\":false", "built-in optimizer laws"},
				"Phase11C --verify-native rejects --opt-laws",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--caps", "io", "--file", lp, "--json"},
				[]any{"\"ok\":false", "--caps none"},
				"Phase11C --verify-native rejects --caps io",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--run", "sum-to", "--file", lp, "--json"},
				[]any{"\"ok\":false", "cannot be combined with --run"},
				"Phase11C --verify-native rejects --run",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--daemon-status", "--file", lpBad, "--json"},
				[]any{"\"ok\":false", "cannot be combined with --daemon-status"},
				"Phase11C --verify-native rejects --daemon-status preemption",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--eval-fast", "(def f () 1)", "--file", lpBad, "--json"},
				[]any{"\"ok\":false", "cannot be combined with --eval-fast"},
				"Phase11C --verify-native rejects --eval-fast preemption",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--shake", "--file", lp, "--json"},
				[]any{"\"ok\":false", "cannot be combined with --shake"},
				"Phase11C --verify-native rejects --shake",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--args", "(1)", "--file", lp, "--json"},
				[]any{"\"ok\":false", "cannot be combined with --args"},
				"Phase11C --verify-native rejects --args",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--native", "--file", lp, "--json"},
				[]any{"\"ok\":false", "--native is only valid with --verify"},
				"Phase11C rejects standalone --native",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--assemble", "src", "--native", "--json"},
				[]any{"\"ok\":false", "--native is only valid with --verify"},
				"Phase11C rejects --assemble --native",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--verify-bin", noexec, "--file", lp, "--json"},
				[]any{"\"ok\":false", "not executable"},
				"Phase11C rejects non-executable --verify-bin",
			),
			xatExpectFailStdoutTokens(
				[]any{cliBin, "--verify-native", "--verify-bin", "", "--file", lp, "--json"},
				[]any{"\"ok\":false", "cannot be empty"},
				"Phase11C rejects empty --verify-bin",
			),
			func() any {
				if alTruthy(xatLeanSkip("Phase11C --verify --json", lp)) {
					return nil
				} else {
					return xatExpectOkTokens(
						[]any{cliBin, "--verify", "--file", lp, "--json"},
						[]any{"\"ok\":true", "\"stage\":\"verify\"", "\"sorry\":0", "\"lean_exit\":0"},
						"Phase11C --verify --json",
					)
				}
			}(),
		},
	)
}

// Phase 11D: verify AF_UNIX warm compile daemon (`--daemon-status`, `--fast -O2 --caps none`, `--eval-fast` ok and capability_error).
// !caps: (!fs !exec)
func xatRunP11d(cliBin any, comp any, td any) any {
	ddir := xatPathJoin(td, "uxd")
	pAdt := xatPathJoin(td, "p11_adt.aln")
	uxElf := xatPathJoin(td, "p11_ux_elf")
	_mk := sysMkdir(ddir)
	eStart := xatExpectOkTokens(
		[]any{cliBin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"},
		[]any{"\"ok\":true"},
		"Phase11D daemon-start",
	)
	if (!(eStart == nil)) {
		return eStart
	} else {
		eBody := xatFirstErr(
			[]any{
				xatExpectOkTokens(
					[]any{cliBin, "--daemon-status", "--daemon-dir", ddir, "--json"},
					[]any{"\"running\":true"},
					"Phase11D daemon-status",
				),
				xatExpectOkTokens(
					[]any{
						cliBin,
						"--fast",
						"--daemon-dir",
						ddir,
						"--file",
						pAdt,
						"-O2",
						"--caps",
						"none",
						"--bin",
						uxElf,
						"--json",
					},
					[]any{"\"ok\":true", "\"backend\":\"daemon\""},
					"Phase11D --fast -O2 --caps none",
				),
				xatCallOk(uxElf, "run-p11-adt", "(t t 5 3 t 9 77 55)", "Phase11D --fast elf run"),
				xatExpectOkTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def sq (x) (* x x))",
						"--run",
						"sq",
						"--args",
						"(9)",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":true", "81"},
					"Phase11D --eval-fast sq(9)",
				),
				xatExpectFailStdoutTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def bad () (read-file \"/etc/passwd\"))",
						"--run",
						"bad",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":false", "\"kind\":\"capability_error\""},
					"Phase11D --eval-fast capability_error",
				),
			},
		)
		eStop := xatExpectOkTokens(
			[]any{cliBin, "--daemon-stop", "--daemon-dir", ddir, "--json"},
			[]any{"\"ok\":true"},
			"Phase11D daemon-stop",
		)
		if (!(eBody == nil)) {
			return eBody
		} else {
			return eStop
		}
	}
}

// Phase 11E: verify `xa-jit-sandbox-stats` telemetry, `--profile-json`, and `--trace` JSON output.
// !caps: (!fs !exec)
func xatRunP11e(cliBin any, comp any, td any) any {
	lpSb := xatPathJoin(td, "p11_sb_stats.aln")
	lpAdt := xatPathJoin(td, "p11_adt.aln")
	expSb := "(ok 42 t t err \"Sandbox fuel limit exceeded\" t err \"Sandbox memory limit exceeded\" t)"
	sbSrc := stringJoin(
		[]any{
			"(def p11-run-sb-stats () !jit",
			"  (let ((r1 (xa-jit-sandbox-stats '((def sb-ok (x) (+ x 2))) \"sb-ok\" '(40) \"none\" 1048576 100000))",
			"        (r2 (xa-jit-sandbox-stats '((def sb-inf (n) (sb-inf (+ n 1)))) \"sb-inf\" '(0) \"none\" 1048576 200))",
			"        (r3 (xa-jit-sandbox-stats '((def sb-oom (n acc) (if (<= n 0) acc (sb-oom (- n 1) (cons n acc))))) \"sb-oom\" '(500 nil) \"none\" 4096 100000)))",
			"    (list (at r1 0) (at r1 1) (>= (at r1 2) 0) (>= (at r1 4) 0)",
			"          (at r2 0) (at r2 1) (>= (at r2 2) 200)",
			"          (at r3 0) (at r3 1) (>= (at r3 3) 0))))",
		},
		"\n",
	)
	writeFile(lpSb, sbSrc)
	return xatFirstErr(
		[]any{
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lpSb,
				"p11-run-sb-stats",
				expSb,
				"Phase11E xa-jit-sandbox-stats",
			),
			func() any {
				okP, outP, errP := xatExecCheck(
				[]any{cliBin, "--compiler", comp, "--file", lpAdt, "--profile-json", "--run", "run-p11-adt"},
				"",
				"Phase11E --profile-json",
			)
				if (okP == nil) {
					return outP
				} else if alTruthy(xatContains(errP, "{\"profile\":[")) {
					return nil
				} else {
					return alCat("Phase11E --profile-json missing header in stderr: ", xatTrunc(errP, 200))
				}
			}(),
			func() any {
				okT, outT, errT := xatExecCheck(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					lpAdt,
					"-O2",
					"--trace",
					"eval-expr",
					"--run",
					"run-p11-adt",
				},
				"",
				"Phase11E --trace eval-expr",
			)
				if (okT == nil) {
					return outT
				} else {
					gotT := xatTrim(outT)
					if (!(alTruthy(xatContains(gotT, "(t t 5 3 t 9 77 55)")))) {
						return alCat("Phase11E --trace stdout mismatch: ", xatTrunc(gotT, 160))
					} else if alTruthy(xatContains(errT, "TRACE {\"fn\":\"eval-expr\"")) {
						return nil
					} else {
						return alCat("Phase11E --trace missing TRACE line in stderr: ", xatTrunc(errT, 200))
					}
				}
			}(),
		},
	)
}

// Phase 11: run SSE2/raw-i64/mmap (11A), ADT/match (11B), verification (11C), AF_UNIX daemon (11D), and telemetry (11E).
// !caps: (!io !fs !exec)
func xatRunPhase11(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	if (alEqual(cliBin, "") || (xatStatExists(cliBin) == nil)) {
		return alCat("Phase11 missing alien CLI binary: ", cliBin)
	} else {
		e11a, gcN := xatRunP11a(comp, td)
		if (!(e11a == nil)) {
			return e11a
		} else {
			e11b := xatRunP11b(cliBin, comp, td)
			if (!(e11b == nil)) {
				return e11b
			} else {
				e11c := xatRunP11c(cliBin, td)
				if (!(e11c == nil)) {
					return e11c
				} else {
					e11d := xatRunP11d(cliBin, comp, td)
					if (!(e11d == nil)) {
						return e11d
					} else {
						e11e := xatRunP11e(cliBin, comp, td)
						if (!(e11e == nil)) {
							return e11e
						} else {
							ms := xatMsSince(t0)
							print(alCat("  [PASS] Phase 11 (", alStr(ms), " ms): ", "SSE2(axpy/0..17)+RAW_I64_STRUCT+mmap(-O1==-O2==GC64K(", alStr(gcN), ")) + ", "ADT/match(3x err)+decreases + --verify(sorry=0) + AF_UNIX daemon(--fast/--eval-fast) + ", "sandbox-stats/--profile-json/--trace OK"))
							return nil
						}
					}
				}
			}
		}
	}
}

// Return the Phase 12 58-check runtime hardening fixture (tag/bounds traps, NaN/Inf, forged ADTs/raw structs, FBIP/LICM shadowing, stack overflow).
func xatP12RtSrc() any {
	return stringJoin(
		[]any{
			"(data P12D (P12A (x i64)) (P12B (y str)))",
			"(struct p12f (a f64) (b f64))",
			"(struct p12i (lo i64) (hi i64))",
			"(struct p12box (a any) (b any))",
			"(struct p12big (f1 str) (f2 i64) (f3 i64) (f4 i64) (f5 i64) (f6 i64) (f7 i64) (f8 i64))",
			"(def p12-dyn (v) v)",
			"(def p12-oob-vec () (let ((v (vec 'p12big))) (vec-ref v 8)))",
			"(def p12-fake-raw () -> p12f (p12-dyn (vec 'p12f)))",
			"(def p12-typed-add1 ((x i64)) -> i64 (fx+ x 1))",
			"(def p12-call-bad (v) (p12-typed-add1 v))",
			"(def p12-tco-f64 ((x f64) y (n i64)) -> f64",
			"  (if (fx<= n 0) x (p12-tco-f64 y x (fx- n 1))))",
			"(def p12-tco-i64 ((x i64) y (n i64)) -> i64",
			"  (if (fx<= n 0) x (p12-tco-i64 y x (fx- n 1))))",
			"(def p12-forge-i64 (x) -> i64 (p12-dyn x))",
			"(def p12-forge-p12f (x) -> p12f (p12-dyn x))",
			"(def p12-take-box ((b p12box)) (p12box-a b))",
			"(def p12-chk ((x i64)) (fx> x 0))",
			"(def p12-br-inl (v) (if (p12-chk v) 1 2))",
			"(def p12-fbip-shad (shared)",
			"  (let ((r (let ((list (lambda (a b) shared)))",
			"             (reverse (list 1 2)))))",
			"    (and (equal shared '(10 20)) (equal r '(20 10)))))",
			"(def p12-mk-map (i m)",
			"  (if (fx<= i 0) m (p12-mk-map (fx- i 1) (put m i (fx* i 3)))))",
			"(def p12-eq-loop (n m1 m2)",
			"  (if (fx<= n 0) t (if (equal m1 m2) (p12-eq-loop (fx- n 1) m1 m2) nil)))",
			"(def p12-err-p (r) (and (vecp r) (eq (at r 0) 'err)))",
			"(def p12-ok-p (r) (and (vecp r) (eq (at r 0) 'ok)))",
			"(def p12-let-shad ((x i64) (y i64) (z i64) g)",
			"  (let ((a (cons x y)) (fx+ g))",
			"    (fx+ (fx+ x y) (fx+ (car a) z))))",
			"(def p12-let-box ((x i64) (y i64) (z i64) (f i64))",
			"  (if (fx= f 1)",
			"    (let ((bx 0)) (lambda () (fx+ bx 1)))",
			"    (let* ((a (cons x y)) (bx 10))",
			"      (fx+ (car a) (fx+ bx (fx+ x (fx+ y z)))))))",
			"(def- __vlin:p12vfoo (v n)",
			"  (if (null v) n (__vlin:p12vfoo (cons 1 (cdr v)) (- n 1))))",
			"(def p12vfoo (v n)",
			"  (if (<= n 0) v (p12vfoo (i64-vec-set v 0 99) (- n 1))))",
			"(def- p12-spill-t (v i)",
			"  (if (<= i 0) v",
			"    (p12-spill-t (i64-vec-set v 999 i) (fx+ (len v) (p12-dyn \"bad\")))))",
			"(def- p12-licm-cap ((a f64) (b f64) (n i64)) -> f64",
			"  (if (fx<= n 0) a",
			"    (let ((__xa_licm_0 (f64 999)))",
			"      (p12-licm-cap (f64+ a (f64+ b b)) b (fx- n 1)))))",
			"(def p12-leaf-sref (s idx) (progn (string-ref s idx) s))",
			"(def p12-nonalloc-blow ((n i64)) -> i64",
			"  (if (fx<= n 0) 0 (fx+ 1 (p12-nonalloc-blow (fx- n 1)))))",
			"(def p12-run-rt () (!try !net !actors)",
			"  (let* ((e-fx1 (xa-try (lambda () (fx+ (p12-dyn \"bad\") 1))))",
			"         (e-fx2 (xa-try (lambda () (if (fx< (p12-dyn \"a\") 1) 1 0))))",
			"         (e-fx3 (xa-try (lambda () (fx- (p12-dyn \"a\")))))",
			"         (e-tg1 (xa-try (lambda () (p12-call-bad \"boom\"))))",
			"         (e-nan (xa-try (lambda () (f64->int (f64/ (f64 0) (f64 0))))))",
			"         (e-inf (xa-try (lambda () (f64->int (f64/ (f64 1) (f64 0))))))",
			"         (e-ret (xa-try (lambda () (return-val 99))))",
			"         (e-adt (xa-try (lambda () (p12a-x (P12B \"hi\")))))",
			"         (e-fd1 (null (unix-close 1)))",
			"         (e-fd2 (null (unix-close -1)))",
			"         (e-fd3 (null (unix-write 1 \"x\")))",
			"         (f-clo (format-sexp (lambda (x) x)))",
			"         (tail '(10 20))",
			"         (c1 (cons 1 tail))",
			"         (rev1 (reverse c1))",
			"         (m-t (match (P12B \"hi\") ((P12A x) x) (t 42)))",
			"         (forged (vec (at (P12A 7) 0)))",
			"         (e-arity (xa-try (lambda () (match forged ((P12A x) x) ((P12B y) 0)))))",
			"         (e-tco-f (xa-try (lambda () (p12-tco-f64 (f64 1) \"not-f64\" 1))))",
			"         (e-tco-i (xa-try (lambda () (p12-tco-i64 1 \"not-i64\" 1))))",
			"         (e-ret-i (xa-try (lambda () (p12-forge-i64 \"bad\"))))",
			"         (e-ret-s (xa-try (lambda () (p12-forge-p12f (vec 1 2 3)))))",
			"         (e-box (xa-try (lambda () (p12-take-box (p12-dyn (vec 0 1 2))))))",
			"         (big1 (+ 1152921504606846976 12345))",
			"         (sw (p12i-with-lo (make-p12i 1 2) big1))",
			"         (ok-i64w (and (p12i-p sw) (and (= (p12i-lo sw) big1) (= (p12i-hi sw) 2))))",
			"         (e-i64w (xa-try (lambda () (p12i-with-lo (make-p12i 1 2) (p12-dyn \"str\")))))",
			"         (min64-i (- 0 (* 1073741824 (* 1073741824 8))))",
			"         (min64-f (f64* (f64 -8) (f64* (f64 1073741824) (f64 1073741824))))",
			"         (e-f2i-fx (xa-try (lambda () (fx+ (f64->int min64-f) 1))))",
			"         (e-raw-fx (xa-try (lambda () (fx+ (p12i-lo (make-p12i big1 0)) 1))))",
			"         (e-br-inl (xa-try (lambda () (p12-br-inl \"bad\"))))",
			"         (e-oob-v (xa-try (lambda () (p12-oob-vec))))",
			"         (e-fake-r (xa-try (lambda () (p12-fake-raw))))",
			"         (e-cca1 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn nil)))))",
			"         (e-cca2 (xa-try (lambda () (char-code-at \"abc\" (p12-dyn t)))))",
			"         (e-sr1 (xa-try (lambda () (string-ref \"a\" 1000))))",
			"         (e-sr2 (xa-try (lambda () (string-ref \"a\" -1000))))",
			"         (e-sr3 (xa-try (lambda () (string-ref (p12-dyn 0) 0))))",
			"         (e-sub (xa-try (lambda () (substring (p12-dyn 0) 0 1))))",
			"         (e-slen (xa-try (lambda () (string-length (p12-dyn 0)))))",
			"         (e-cc (xa-try (lambda () (char-code (p12-dyn 0)))))",
			"         (e-sdown (xa-try (lambda () (string-downcase (p12-dyn 0)))))",
			"         (e-sapp (xa-try (lambda () (string-append (p12-dyn 0) \"a\"))))",
			"         (e-seq (xa-try (lambda () (string-eq-at (p12-dyn 0) 0 \"a\"))))",
			"         (e-sfind (xa-try (lambda () (string-find (p12-dyn 0) \"a\" 0))))",
			"         (e-sym2s (xa-try (lambda () (symbol-to-string (p12-dyn 0)))))",
			"         (e-s2num (xa-try (lambda () (string-to-number (p12-dyn 0)))))",
			"         (ok-ivsum (= (i64-vec-sum (i64-vec-from-list '(1000000000000000000 1000000000000000000))) 2000000000000000000))",
			"         (ok-rc1a (let ((s (i64-vec-sum (i64-vec-from-list (list 1152921504606846975 1))))) (= (+ s 1) 1152921504606846977)))",
			"         (ok-rc1b (= (i64-vec-sum (i64-vec-make 10 1000000000000000000)) 10000000000000000000))",
			"         (ok-rc2 (equal (p12-leaf-sref \"hello\" -1) \"hello\"))",
			"         (e-rm1 (xa-try (lambda () (p12-nonalloc-blow 200000))))",
			"         (ok-rm1 (and (p12-err-p e-rm1) (equal (at e-rm1 1) \"Stack overflow\\n\")))",
			"         (ok-fvneg (fx= (f64->int (f64-vec-ref (f64-vec-from-list (list (f64 1) (f64 9))) -1)) 9))",
			"         (ok-lshad (fx= (p12-let-shad 10 20 30 (lambda (u v) (+ u (* v 2)))) 190))",
			"         (ok-lbox (fx= (p12-let-box 1 2 3 0) 17))",
			"         (vfoo-a (i64-vec-make 2 10))",
			"         (vfoo-b (p12vfoo vfoo-a 1))",
			"         (ok-vfoo (and (fx= (__vlin:p12vfoo nil 5) 5) (and (fx= (i64-vec-ref vfoo-a 0) 10) (fx= (i64-vec-ref vfoo-b 0) 99))))",
			"         (e-spill (xa-try (lambda () (p12-spill-t (i64-vec-make 2 0) 1))))",
			"         (e-spill-ref (xa-try (lambda () (i64-vec-set (i64-vec-make 2 0) 999 1))))",
			"         (ok-spill (and (p12-err-p e-spill) (equal e-spill e-spill-ref)))",
			"         (ok-licm (fx= (f64->int (p12-licm-cap (f64 0) (f64 1) 3)) 6))",
			"         (sh (list 10 20))",
			"         (e-act (xa-try (lambda () (let ((p (spawn (lambda () 1) nil))) (send p (lambda (x) x))))))",
			"         (m40a (p12-mk-map 40 (map)))",
			"         (m40b (p12-mk-map 40 (map)))",
			"         (m40c (put m40b 20 999)))",
			"    (list",
			"      (p12-err-p e-fx1) (p12-err-p e-fx2) (p12-err-p e-fx3)",
			"      (p12-err-p e-tg1) (p12-err-p e-nan) (p12-err-p e-inf)",
			"      (p12-err-p e-ret) (p12-err-p e-adt)",
			"      e-fd1 e-fd2 e-fd3",
			"      (equal f-clo \"#<fn>\")",
			"      (equal tail '(10 20)) (equal rev1 '(20 10 1))",
			"      (fx= m-t 42) (p12-err-p e-arity)",
			"      (and (p12-err-p e-tco-f) (fx= (f64->int (p12-tco-f64 (f64 5) (f64 9) 2)) 5))",
			"      (p12-err-p e-tco-i) (fx= (p12-tco-i64 7 9 2) 7)",
			"      (p12-err-p e-ret-i) (p12-err-p e-ret-s) (fx= (p12-forge-i64 41) 41)",
			"      (p12-err-p e-box) (fx= (p12-take-box (make-p12box 11 22)) 11)",
			"      ok-i64w (p12-err-p e-i64w)",
			"      (= (f64->int min64-f) min64-i) (p12-err-p e-f2i-fx) (p12-err-p e-raw-fx)",
			"      (p12-err-p e-br-inl) (p12-fbip-shad sh)",
			"      (and (p12-err-p e-act) (and (p12-eq-loop 12 m40a m40b) (not (equal m40a m40c))))",
			"      (p12-err-p e-oob-v) (p12-err-p e-fake-r) (and (p12-err-p e-cca1) (p12-err-p e-cca2))",
			"      (p12-err-p e-sr1) (p12-err-p e-sr2) (p12-err-p e-sr3)",
			"      (p12-err-p e-sub) (p12-err-p e-slen) (p12-err-p e-cc)",
			"      (p12-err-p e-sdown) (p12-err-p e-sapp) (p12-err-p e-seq)",
			"      (p12-err-p e-sfind) (p12-err-p e-sym2s) (p12-err-p e-s2num)",
			"      ok-ivsum ok-fvneg ok-lshad ok-lbox ok-vfoo ok-spill ok-licm",
			"      ok-rc1a ok-rc1b ok-rc2 ok-rm1)))",
		},
		"\n",
	)
}

// Return the Phase 12 19-check sandbox hardening fixture (fuel/mem/stack guards, actor stack, DAG bombs, closure/spawn/jit-cap isolation, `fs-ro`).
func xatP12SbSrc() any {
	return stringJoin(
		[]any{
			"(def p12-sb-ok (r) (and (vecp r) (eq (at r 0) 'ok)))",
			"(def p12-sb-err (r) (and (vecp r) (eq (at r 0) 'err)))",
			"(def p12-sb-err-loop (n) !jit",
			"  (if (fx<= n 0)",
			"    (let ((ok (xa-jit-sandbox '((def mk () 99)) \"mk\" nil \"none\" 1048576 10000)))",
			"      (and (p12-sb-ok ok) (fx= (at ok 1) 99)))",
			"    (let ((r (xa-jit-sandbox '((def mk () (error \"sb-err\"))) \"mk\" nil \"none\" 1048576 10000)))",
			"      (if (p12-sb-err r) (p12-sb-err-loop (fx- n 1)) nil))))",
			"(def p12-run-sb () (!jit !actors)",
			"  (let* ((s-whl (xa-jit-sandbox '((def lp (i) (if (< i 1000000) (lp (+ i 1)) i))) \"lp\" '(0) \"none\" 1048576 200))",
			"         (s-clo (xa-jit-sandbox '((def mk () (lambda (x) (+ x 1)))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-slc (xa-jit-sandbox '((def mk () (slice \"abcdef\" 1 4))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-big (xa-jit-sandbox '((def mk () (+ 1152921504606846976 77))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-f64s (xa-jit-sandbox '((struct sf (a f64) (b f64)) (def mk () (make-sf (f64 1) (f64 2)))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-i64s (xa-jit-sandbox '((struct si (lo i64) (hi i64)) (def mk () (make-si 11 22))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-lst300 (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(300 nil) \"none\" 1048576 100000))",
			"         (s-map (xa-jit-sandbox '((def mk () (map 'a 10 'b 20))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-spwn (xa-jit-sandbox '((def mk () !actors (spawn (lambda () 1) nil))) \"mk\" nil \"actors\" 1048576 10000))",
			"         (s-dag-err (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) (error a)))) \"mk\" nil \"none\" 8192 200))",
			"         (s-dag-ret (xa-jit-sandbox '((def mk () (let* ((a (cons 1 1)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a)) (a (cons a a))) a))) \"mk\" nil \"none\" 8192 200))",
			"         (s-oom-ret (xa-jit-sandbox '((def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons n acc))))) \"mk\" '(500 nil) \"none\" 8192 5000))",
			"         (s-stk (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))",
			"         (me (self))",
			"         (_pa (spawn (lambda (par) (send par (xa-jit-sandbox '((def blow (n) (if (<= n 0) 0 (+ 1 (blow (- n 1)))))) \"blow\" '(400000) \"none\" 1048576 10000000))) (list me)))",
			"         (s-act-stk (recv))",
			"         (s-jit-call (xa-jit-sandbox '((def mk () !jit (xa-jit-call '((def g () 1)) \"g\" nil))) \"mk\" nil \"jit\" 1048576 10000))",
			"         (s-c-argv (xa-jit-sandbox '((def mk () (sys-argv))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-c-cli (xa-jit-sandbox '((def mk () (cli-args))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-c-time (xa-jit-sandbox '((def mk () (sys-time-ns))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-c-self (xa-jit-sandbox '((def mk () (self))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-c-pid (xa-jit-sandbox '((def mk () (make-pid 0 1))) \"mk\" nil \"none\" 1048576 10000))",
			"         (s-ioall-rf (xa-jit-sandbox '((def mk () !fs-ro (read-file \"/dev/null\"))) \"mk\" nil \"io,all\" 1048576 10000))",
			"         (s-fsro-ok (xa-jit-sandbox '((def mk () !fs-ro (not (null (sys-stat \"/dev/null\"))))) \"mk\" nil \"fs-ro\" 1048576 10000))",
			"         (s-fsro-wf (xa-jit-sandbox '((def mk () !fs (write-file \"/tmp/p12_fsro_denied.tmp\" \"x\"))) \"mk\" nil \"fs-ro\" 1048576 10000)))",
			"    (list",
			"      (and (p12-sb-err s-whl) (equal (at s-whl 1) \"Sandbox fuel limit exceeded\"))",
			"      (and (p12-sb-err s-clo) (stringp (at s-clo 1)))",
			"      (and (p12-sb-ok s-slc) (equal (str (at s-slc 1)) \"bcd\"))",
			"      (and (p12-sb-ok s-big) (= (at s-big 1) (+ 1152921504606846976 77)))",
			"      (and (p12-sb-ok s-f64s) (fx= (len (at s-f64s 1)) 3))",
			"      (and (p12-sb-ok s-i64s) (fx= (at (at s-i64s 1) 2) 22))",
			"      (and (p12-sb-ok s-lst300) (and (fx= (len (at s-lst300 1)) 300) (fx= (car (at s-lst300 1)) 1)))",
			"      (and (p12-sb-ok s-map) (and (fx= (get (at s-map 1) 'a) 10) (fx= (get (at s-map 1) 'b) 20)))",
			"      (p12-sb-err s-spwn)",
			"      (p12-sb-err-loop 8)",
			"      (and (p12-sb-err s-dag-err) (equal (at s-dag-err 1) \"Sandbox runtime error\"))",
			"      (and (p12-sb-ok s-dag-ret) (and (eq (car (at s-dag-ret 1)) (cdr (at s-dag-ret 1))) (and (p12-sb-err s-oom-ret) (equal (at s-oom-ret 1) \"Sandbox memory limit exceeded\"))))",
			"      (and (p12-sb-err s-stk) (equal (at s-stk 1) \"Sandbox stack limit exceeded\"))",
			"      (and (p12-sb-err s-act-stk) (equal (at s-act-stk 1) \"Sandbox stack limit exceeded\"))",
			"      (p12-sb-err s-jit-call)",
			"      (and (p12-sb-err s-c-argv) (and (p12-sb-err s-c-cli) (and (p12-sb-err s-c-time) (and (p12-sb-err s-c-self) (p12-sb-err s-c-pid)))))",
			"      (p12-sb-err s-ioall-rf)",
			"      (and (p12-sb-ok s-fsro-ok) (eq (at s-fsro-ok 1) t))",
			"      (p12-sb-err s-fsro-wf))))",
		},
		"\n",
	)
}

// Phase 12: run 58x runtime hardening (-O1/-O2/GC64K), 19x sandbox guards, internal-op/dup-ADT/forged-raw rejects, hygienic `--trace`, `--verify`, caps, and daemon.
// !caps: (!io !fs !exec)
func xatRunPhase12(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	lpRt := xatPathJoin(td, "p12_rt.aln")
	lpSb := xatPathJoin(td, "p12_sb.aln")
	bp1 := xatPathJoin(td, "p12_rt_o1")
	bp2 := xatPathJoin(td, "p12_rt_o2")
	lpInt := xatPathJoin(td, "p12_internal.aln")
	lpDup := xatPathJoin(td, "p12_dupvar.aln")
	lpDpv := xatPathJoin(td, "p12_duppvar.aln")
	lpDupdata := xatPathJoin(td, "p12_dupdata.aln")
	lpDupna := xatPathJoin(td, "p12_dupna.aln")
	lpFakeraw := xatPathJoin(td, "p12_fakeraw.aln")
	lpHtr := xatPathJoin(td, "p12_htrace.aln")
	lpVbad1 := xatPathJoin(td, "p12_vbad1.aln")
	lpVbad2 := xatPathJoin(td, "p12_vbad2.aln")
	lpVopt := xatPathJoin(td, "p12_vopt.aln")
	lpEvillaw := xatPathJoin(td, "p12_evillaw.aln")
	lpCap1 := xatPathJoin(td, "p12_cap_elf.aln")
	lpCap2 := xatPathJoin(td, "p12_cap_rl.aln")
	lpCap3 := xatPathJoin(td, "p12_cap_try.aln")
	lpCap4 := xatPathJoin(td, "p12_cap_tr.aln")
	outBad := xatPathJoin(td, "p12_bad_elf")
	expRt := "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)"
	expSb := "(t t t t t t t t t t t t t t t t t t t)"
	writeFile(lpRt, xatP12RtSrc())
	writeFile(lpSb, xatP12SbSrc())
	writeFile(lpInt, "(def bad (v) (__xa_raw_f64_ref v 1))\n")
	writeFile(lpDup, "(data DupD (DupV) (DupV (x i64)))\n(def f () 1)\n")
	writeFile(
		lpDpv,
		"(data PairD (MkP (a i64) (b i64)))\n(def f ((p PairD)) (match p ((MkP x x) x)))\n",
	)
	writeFile(lpDupdata, "(data DupT (DA))\n(data DupT (DB))\n(def f () 1)\n")
	writeFile(lpDupna, "(def f (p) (match p ((cons x x) x) (_ 0)))\n")
	writeFile(lpFakeraw, "(struct pf (x f64) (y f64))\n(def fake () -> pf (vec 'pf))\n")
	writeFile(
		lpHtr,
		"(def htr (list cat str) (if (fx= list 1) (+ cat str) 0))\n(def run-htr () (htr 1 20 22))\n",
	)
	writeFile(lpVbad1, "(def vbad1 ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))\n")
	writeFile(lpVbad2, "(def vbad2 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))\n")
	writeFile(
		lpVopt,
		"(def p12-vopt-fn ((x i64) (y i64)) -> i64 (requires (and (>= x 0) (>= y 0))) (ensures (>= result 0)) (+ (if t x 0) (if nil 0 y)))\n",
	)
	writeFile(lpEvillaw, "(law add-zero-r (x) (+ x 0) 999)\n")
	writeFile(lpCap1, "(def f () !fs (xa-write-elf-raw \"/tmp/no\" nil))\n")
	writeFile(lpCap2, "(def f () !io (read-line))\n")
	writeFile(lpCap3, "(def f () !try (xa-try (lambda () 1)))\n")
	writeFile(lpCap4, "(def f (x) (+ x 1))\n")
	err := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lpRt, bp1, "Phase12 RT -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lpRt, bp2, "Phase12 RT -O2"),
			xatCallOk(bp1, "p12-run-rt", expRt, "Phase12 RT -O1 run"),
			xatCallOk(bp2, "p12-run-rt", expRt, "Phase12 RT -O2 run"),
			xatCmdCallOk(bp1, "--gc-size", "65536", "p12-run-rt", expRt, "Phase12 RT -O1 GC64K"),
			xatCmdCallOk(bp2, "--gc-size", "65536", "p12-run-rt", expRt, "Phase12 RT -O2 GC64K"),
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lpSb,
				"p12-run-sb",
				expSb,
				"Phase12 Sandbox evac/fuel/clo/list300/map/spawn",
			),
			xatExpectOkExact(
				[]any{comp, "--gc-size", "65536", "--jit-aln", lpSb, "--call", "p12-run-sb"},
				expSb,
				"Phase12 Sandbox GC64K",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					lpInt,
					"--out-elf",
					outBad,
				},
				[]any{"internal"},
				"Phase12 internal op blocked",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					lpDup,
					"--out-elf",
					outBad,
				},
				[]any{"duplicate"},
				"Phase12 dup variant blocked",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					lpDpv,
					"--out-elf",
					outBad,
				},
				[]any{"duplicate"},
				"Phase12 dup pvar blocked",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					lpDupdata,
					"--out-elf",
					outBad,
				},
				[]any{"duplicate"},
				"Phase12 dup data type blocked",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					lpDupna,
					"--out-elf",
					outBad,
				},
				[]any{"duplicate"},
				"Phase12 non-ADT dup pvar blocked",
			),
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					lpFakeraw,
					"--out-elf",
					outBad,
				},
				[]any{"Type error"},
				"Phase12 forged vec raw-struct static type error",
			),
			func() any {
				okHt, outHt, errHt := xatExecCheck(
				[]any{cliBin, "--compiler", comp, "--file", lpHtr, "--trace", "htr", "--run", "run-htr"},
				"",
				"Phase12 hygienic --trace",
			)
				if (okHt == nil) {
					return outHt
				} else if (!(alTruthy(xatContains(outHt, "\n42")))) {
					return alCat("Phase12 hygienic --trace stdout mismatch: ", xatTrunc(outHt, 120))
				} else if alTruthy(xatContains(errHt, "TRACE {\"fn\":\"htr\"")) {
					return nil
				} else {
					return alCat("Phase12 hygienic --trace missing TRACE line: ", xatTrunc(errHt, 160))
				}
			}(),
			func() any {
				if alTruthy(xatLeanSkip("Phase12 --verify fails closed on untranslatable contract", lpVbad1)) {
					return nil
				} else {
					return xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbad1, "--json"},
						[]any{"\"ok\":false"},
						"Phase12 --verify fails closed on untranslatable contract",
					)
				}
			}(),
			func() any {
				if alTruthy(xatLeanSkip("Phase12 --verify rejects div-by-zero", lpVbad1)) {
					return nil
				} else {
					return xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbad2, "--json"},
						[]any{"\"ok\":false"},
						"Phase12 --verify rejects div-by-zero",
					)
				}
			}(),
			func() any {
				if alTruthy(xatLeanSkip("Phase12 --verify rejects --aln-manifest", lpVbad1)) {
					return nil
				} else {
					return xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbad1, "--aln-manifest", "/dev/null", "--json"},
						[]any{"\"ok\":false"},
						"Phase12 --verify rejects --aln-manifest",
					)
				}
			}(),
			func() any {
				if alTruthy(xatLeanSkip("Phase12 --verify --opt passes on valid file", lpVbad1)) {
					return nil
				} else {
					return xatExpectOkTokens(
						[]any{cliBin, "--verify", "--opt", "--file", lpVopt, "--json"},
						[]any{
							"\"ok\":true",
							"\"stage\":\"verify\"",
							"\"opt_theorems\":3",
							"\"sorry\":0",
							"\"lean_exit\":0",
						},
						"Phase12 --verify --opt passes on valid file",
					)
				}
			}(),
			func() any {
				if alTruthy(xatLeanSkip("Phase12 --verify --opt rejects --opt-laws", lpVbad1)) {
					return nil
				} else {
					return xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--opt", "--opt-laws", lpEvillaw, "--file", lpVopt, "--json"},
						[]any{"\"ok\":false"},
						"Phase12 --verify --opt rejects --opt-laws",
					)
				}
			}(),
			func() any {
				if alTruthy(xatLeanSkip("Phase12 --verify rejects custom optimizer laws", lpVbad1)) {
					return nil
				} else {
					return xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbad1, "--opt", "--opt-laws", "/dev/null", "--json"},
						[]any{"\"ok\":false", "requires built-in optimizer laws"},
						"Phase12 --verify rejects custom optimizer laws",
					)
				}
			}(),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", lpCap1, "--caps", "none", "--bin", outBad},
				[]any{"Capability"},
				"Phase12 xa-write-elf-raw cap",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", lpCap2, "--caps", "none", "--bin", outBad},
				[]any{"Capability"},
				"Phase12 read-line cap",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", lpCap3, "--caps", "none", "--bin", outBad},
				[]any{"Capability"},
				"Phase12 xa-try cap",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					lpCap4,
					"--caps",
					"none",
					"--trace",
					"f",
					"--bin",
					outBad,
				},
				[]any{"Capability"},
				"Phase12 --trace cap",
			),
		},
	)
	if (!(err == nil)) {
		return err
	} else {
		ddir := xatPathJoin(td, "p12d")
		_mk := sysMkdir(ddir)
		es := xatExpectOkTokens(
			[]any{cliBin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"},
			[]any{"\"ok\":true"},
			"Phase12 daemon-start",
		)
		if (!(es == nil)) {
			return es
		} else {
			eb := xatFirstErr(
				[]any{
					xatExpectFailStdoutTokens(
						[]any{
							cliBin,
							"--eval-fast",
							"(def bad () (read-file \"/etc/passwd\"))",
							"--caps",
							"fs",
							"--run",
							"bad",
							"--daemon-dir",
							ddir,
							"--json",
						},
						[]any{"\"ok\":false"},
						"Phase12 daemon blocks fs cap in eval-fast",
					),
					xatExpectFailStdoutTokens(
						[]any{
							cliBin,
							"--eval-fast",
							"(def bad () (spawn (lambda () 1)))",
							"--caps",
							"actors",
							"--run",
							"bad",
							"--daemon-dir",
							ddir,
							"--json",
						},
						[]any{"\"ok\":false"},
						"Phase12 daemon blocks actors cap in eval-fast",
					),
					xatExpectFailStdoutTokens(
						[]any{
							cliBin,
							"--eval-fast",
							"(def ok () 42)",
							"--caps",
							"io",
							"--run",
							"ok",
							"--daemon-dir",
							ddir,
							"--json",
						},
						[]any{"\"ok\":false"},
						"Phase12 daemon blocks io cap in eval-fast",
					),
					xatExpectFailStdoutTokens(
						[]any{
							cliBin,
							"--eval-fast",
							"(def bad (x) (__xa_raw_f64_ref x 1))",
							"--run",
							"bad",
							"--args",
							"(1)",
							"--daemon-dir",
							ddir,
							"--json",
						},
						[]any{"\"ok\":false"},
						"Phase12 daemon survives bad eval-fast",
					),
					xatExpectOkTokens(
						[]any{
							cliBin,
							"--eval-fast",
							"(def ok (x) (+ x 5))",
							"--run",
							"ok",
							"--args",
							"(37)",
							"--daemon-dir",
							ddir,
							"--json",
						},
						[]any{"\"ok\":true", "42"},
						"Phase12 daemon recovery after error",
					),
				},
			)
			est := xatExpectOkTokens(
				[]any{cliBin, "--daemon-stop", "--daemon-dir", ddir, "--json"},
				[]any{"\"ok\":true"},
				"Phase12 daemon-stop",
			)
			if (!(eb == nil)) {
				return eb
			} else if (!(est == nil)) {
				return est
			} else {
				ms := xatMsSince(t0)
				print(alCat("  [PASS] Phase 12 (", alStr(ms), " ms): ", "58x RT(-O1/-O2/GC64K)+19x SB(stack-guard/actor/jit-cap/fs-ro/list300/map/spawn/evac)+self-TCO/FBIP/LICM/verify-opt/daemon OK"))
				return nil
			}
		}
	}
}

// Return the Phase 13A AVX2+FMA3 fixture sweeping `f64-vec` lengths 0..33, self-aliasing ops, negative indexing, and BigInt-to-f64 sets.
func xatP13aSrc() any {
	return stringJoin(
		[]any{
			"(def- p13a-seq ((i i64) (n i64) (base f64) (acc list)) -> list",
			"  (if (fx>= i n) (reverse acc)",
			"    (p13a-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))",
			"(def- p13a-id (x) x)",
			"(def- p13a-dyn-put (v) (put v -1 (f64 9)))",
			"(def- p13a-check-len ((n i64))",
			"  (let* ((xs (p13a-seq 0 n (f64 1) nil))",
			"         (ys (p13a-seq 0 n (f64 2) nil))",
			"         (fx (f64-vec-from-list xs))",
			"         (fy (f64-vec-from-list ys))",
			"         (fd (f64-vec-dot fx fy))",
			"         (fa (f64-vec-add fx fy))",
			"         (fm (f64-vec-mul fx fy))",
			"         (fs (f64-vec-scale fx (f64 3)))",
			"         (fxp (f64-vec-axpy (f64 2) fx fy))",
			"         (s0 (if (fx> n 0) (f64-vec-set fx 0 (f64 100)) fx))",
			"         (s1 (if (fx> n 0) (f64-vec-set fx -1 (f64 200)) fx))",
			"         (exp-sum (fx/ (fx* n (fx+ n 1)) 2)))",
			"    (list (f64-vec-len fx)",
			"          (f64->int fd)",
			"          (f64->int (f64-vec-sum fx))",
			"          (f64->int (f64-vec-sum fa))",
			"          (f64->int (f64-vec-sum fm))",
			"          (f64->int (f64-vec-sum fs))",
			"          (f64->int (f64-vec-sum fxp))",
			"          (if (fx> n 0) (f64->int (f64-vec-sum s0)) 0)",
			"          (if (fx> n 0) (f64->int (f64-vec-sum s1)) 0)",
			"          (fx= (f64->int (f64-vec-sum fx)) exp-sum))))",
			"(def- p13a-lens-loop ((ns list) (acc list)) -> list",
			"  (if (null ns) (reverse acc)",
			"    (p13a-lens-loop (cdr ns) (cons (p13a-check-len (car ns)) acc))))",
			"(def p13a-run ()",
			"  (let* ((lens (p13a-lens-loop '(0 1 2 3 4 5 7 8 9 15 16 17 31 32 33) nil))",
			"         (a33 (f64-vec-from-list (p13a-seq 0 33 (f64 1) nil)))",
			"         (alias (list (f64->int (f64-vec-dot a33 a33))",
			"                      (f64->int (f64-vec-sum (f64-vec-add a33 a33)))",
			"                      (f64->int (f64-vec-sum (f64-vec-axpy (f64 2) a33 a33)))",
			"                      (f64->int (f64-vec-sum a33))))",
			"         (big 1152921504606846976)",
			"         (fv0 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3))))",
			"         (fv1 (f64-vec-set fv0 -1 5))",
			"         (fv2 (f64-vec-set fv1 0 big))",
			"         (fv3 (p13a-dyn-put fv2))",
			"         (fv4 (put (p13a-id fv2) -1 (f64 11))))",
			"    (list lens alias",
			"          (list (f64->int (f64-vec-ref fv1 2))",
			"                (f64->int (f64-vec-ref fv0 2))",
			"                (f64> (f64-vec-ref fv2 0) (f64 1000000000000000000))",
			"                (= (f64->int (f64-vec-ref fv2 0)) big)",
			"                (f64->int (f64-vec-ref fv3 2))",
			"                (f64->int (f64-vec-ref fv2 2))",
			"                (f64->int (f64-vec-ref fv4 2))))))",
		},
		"\n",
	)
}

// Phase 13A: verify AVX2+FMA3 `f64-vec` operations across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
func xatRunP13a(comp any, td any) (any, any) {
	lp := xatPathJoin(td, "p13a_avx2.aln")
	bp1 := xatPathJoin(td, "p13a_o1_elf")
	bp2 := xatPathJoin(td, "p13a_o2_elf")
	expLens := "((0 0 0 0 0 0 0 0 0 t) (1 2 1 3 2 3 4 100 200 t) (2 8 3 8 8 9 11 102 201 t) (3 20 6 15 20 18 21 105 203 t) (4 40 10 24 40 30 34 109 206 t) (5 70 15 35 70 45 50 114 210 t) (7 168 28 63 168 84 91 127 221 t) (8 240 36 80 240 108 116 135 228 t) (9 330 45 99 330 135 144 144 236 t) (15 1360 120 255 1360 360 375 219 305 t) (16 1632 136 288 1632 408 424 235 320 t) (17 1938 153 323 1938 459 476 252 336 t) (31 10912 496 1023 10912 1488 1519 595 665 t) (32 11968 528 1088 11968 1584 1616 627 696 t) (33 13090 561 1155 13090 1683 1716 660 728 t))"
	expOut := alCat("(", expLens, " (12529 1122 1683 561) (5 3 t t 9 5 11))")
	writeFile(lp, xatP13aSrc())
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase13A -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase13A -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce, 0
	} else {
		eBin := xatFirstErr(
			[]any{
				xatCheckLddStatic(bp1, "Phase13A -O1 ELF64"),
				xatCheckObjdumpElf(bp1, "Phase13A -O1 ELF64"),
				xatCheckLddStatic(bp2, "Phase13A -O2 ELF64"),
				xatCheckObjdumpElf(bp2, "Phase13A -O2 ELF64"),
			},
		)
		if (!(eBin == nil)) {
			return eBin, 0
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "p13a-run"}, "", "Phase13A -O1 run")
			if (ok1 == nil) {
				return out1, 0
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "p13a-run"}, "", "Phase13A -O2 run")
				if (ok2 == nil) {
					return out2, 0
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if (!(alEqual(s1, expOut))) {
						return alCat("Phase13A -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", expOut), 0
					} else if (!(alEqual(s1, s2))) {
						return alCat("Phase13A -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0
					} else {
						ok1g, out1g, err1g := xatExecCheck([]any{bp1, "--gc-size", "65536", "--call", "p13a-run"}, "", "Phase13A -O1 GC64K")
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat("Phase13A -O1 GC64K mismatch: ", out1g), 0
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13a-run"},
	"",
	"Phase13A -O2 GC64K",
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat("Phase13A -O2 GC64K mismatch: ", out2g), 0
							} else {
								return nil, xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 13B flat-vector FBIP fixture (`i64-vec`, `vec`, `f64-vec`, `axpy`, aliasing CoW safety, const literals, and `rev-vlin-log` eval order).
func xatP13bSrc() any {
	return stringJoin(
		[]any{
			"(def- fbip-i64-fill ((i i64) (n i64) (v i64-vec)) -> i64-vec",
			"  (if (fx>= i n) v",
			"    (fbip-i64-fill (fx+ i 1) n (i64-vec-set v i (fx+ i 1)))))",
			"(def- fbip-vec-fill ((i i64) (n i64) (v vec)) -> vec",
			"  (if (fx>= i n) v",
			"    (fbip-vec-fill (fx+ i 1) n (vec-set v (fxmod i 10) (fx+ i 1)))))",
			"(def- p13b-vec-sum ((v vec) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (p13b-vec-sum v (fx+ i 1) n (fx+ acc (vec-ref v i)))))",
			"(def- p13b-f64-list ((n i64) (val f64) (acc list)) -> list",
			"  (if (fx<= n 0) acc (p13b-f64-list (fx- n 1) val (cons val acc))))",
			"(def- fbip-f64-set ((i i64) (n i64) (v f64-vec)) -> f64-vec",
			"  (if (fx>= i n) v",
			"    (fbip-f64-set (fx+ i 1) n (f64-vec-set v (fxmod i 20) (f64 (fx+ i 1))))))",
			"(def- fbip-f64-axpy ((i i64) (n i64) (x f64-vec) (y f64-vec)) -> f64-vec",
			"  (if (fx>= i n) y",
			"    (fbip-f64-axpy (fx+ i 1) n x (f64-vec-axpy (f64 1) x y))))",
			"(def- p13b-const-step ((v vec) (n i64)) -> vec",
			"  (if (fx<= n 0) v (p13b-const-step (vec-set v 1 (fx+ n 10)) (fx- n 1))))",
			"(def- rev-vlin-log ((v i64-vec) (n i64)) !io",
			"  (if (<= n 0) v",
			"    (rev-vlin-log",
			"      (i64-vec-set v 0 (let ((_ (print \"A\"))) (- n 1)))",
			"      (let ((_ (print \"B\"))) (- (i64-vec-ref v 0) 1)))))",
			"(def p13b-run () !io",
			"  (let* ((vi (fbip-i64-fill 0 2000 (i64-vec-make 2000 0)))",
			"         (vv (fbip-vec-fill 0 50 (vec 0 0 0 0 0 0 0 0 0 0)))",
			"         (vf (fbip-f64-set 0 500 (f64-vec-from-list (p13b-f64-list 20 (f64 0) nil))))",
			"         (x32 (f64-vec-from-list (p13b-f64-list 32 (f64 1) nil)))",
			"         (va (fbip-f64-axpy 0 500 x32 (f64-vec-from-list (p13b-f64-list 32 (f64 0) nil))))",
			"         (al (let ((x (i64-vec-make 10 7)))",
			"               (let ((y (fbip-i64-fill 0 10 x)))",
			"                 (list (i64-vec-sum x) (i64-vec-sum y)))))",
			"         (c #(1 2 3 4))",
			"         (u1 (vec-set c 1 99))",
			"         (u2 (p13b-const-step #(1 2 3 4) 5))",
			"         (rl (rev-vlin-log (i64-vec-make 2 10) 3)))",
			"    (list (i64-vec-sum vi)",
			"          (p13b-vec-sum vv 0 10 0)",
			"          (f64->int (f64-vec-sum vf))",
			"          (f64->int (f64-vec-sum va))",
			"          (f64->int (f64-vec-sum x32))",
			"          al",
			"          (list (vec-ref c 1) (vec-ref u1 1) (vec-ref u2 1) (equal c #(1 2 3 4)))",
			"          (i64-vec-sum rl)",
			"          (i64-vec-ref rl 0)",
			"          (i64-vec-ref rl 1))))",
		},
		"\n",
	)
}

// Phase 13B: verify flat-vector FBIP and aliasing CoW preservation across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
func xatRunP13b(comp any, td any) (any, any) {
	lp := xatPathJoin(td, "p13b_fbip.aln")
	bp1 := xatPathJoin(td, "p13b_o1_elf")
	bp2 := xatPathJoin(td, "p13b_o2_elf")
	expOut := alCat("A\nB\nA\nB\nA\nB\nA\nB\n", "(2001000 455 9810 16000 32 (70 55) (2 99 11 t) 16 6 10)")
	writeFile(lp, xatP13bSrc())
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase13B -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase13B -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce, 0
	} else {
		eBin := xatFirstErr(
			[]any{
				xatCheckLddStatic(bp1, "Phase13B -O1 ELF64"),
				xatCheckObjdumpElf(bp1, "Phase13B -O1 ELF64"),
				xatCheckLddStatic(bp2, "Phase13B -O2 ELF64"),
				xatCheckObjdumpElf(bp2, "Phase13B -O2 ELF64"),
			},
		)
		if (!(eBin == nil)) {
			return eBin, 0
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "p13b-run"}, "", "Phase13B -O1 run")
			if (ok1 == nil) {
				return out1, 0
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "p13b-run"}, "", "Phase13B -O2 run")
				if (ok2 == nil) {
					return out2, 0
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if (!(alEqual(s1, expOut))) {
						return alCat("Phase13B -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", expOut), 0
					} else if (!(alEqual(s1, s2))) {
						return alCat("Phase13B -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0
					} else {
						ok1g, out1g, err1g := xatExecCheck([]any{bp1, "--gc-size", "65536", "--call", "p13b-run"}, "", "Phase13B -O1 GC64K")
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat("Phase13B -O1 GC64K mismatch: ", out1g), 0
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13b-run"},
	"",
	"Phase13B -O2 GC64K",
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat("Phase13B -O2 GC64K mismatch: ", out2g), 0
							} else {
								return nil, xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 13C fixture testing self-TCO LICM (`xmm12..15` + shadowing), call-free GPR regalloc (`cf-let-bug`, 6-arg str), and leaf string `case`.
func xatP13cSrc() any {
	return stringJoin(
		[]any{
			"(struct vec3 (x f64) (y f64) (z f64))",
			"(def- p13c-dot-loop ((i i64) (n i64) (a vec3) (b vec3) (acc f64)) -> f64",
			"  (if (fx>= i n) acc",
			"    (p13c-dot-loop (fx+ i 1) n a b",
			"      (f64+ acc (f64+ (f64* (vec3-x a) (vec3-x b))",
			"                      (f64+ (f64* (vec3-y a) (vec3-y b))",
			"                            (f64* (vec3-z a) (vec3-z b))))))))",
			"(def- p13c-licm-shadow ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64",
			"  (if (fx>= i n) acc",
			"    (let ((ax (vec3-x a))",
			"          (ox (let ((a other)) (vec3-x a))))",
			"      (p13c-licm-shadow (fx+ i 1) n a other (f64+ acc (f64+ ax ox))))))",
			"(def- p13c-licm-shadow2 ((i i64) (n i64) (a vec3) (other vec3) (acc f64)) -> f64",
			"  (if (fx>= i n) acc",
			"    (let ((ay (vec3-y a))",
			"          (oy (let* ((tmp a) (a other)) (f64+ (vec3-y tmp) (vec3-y a)))))",
			"      (p13c-licm-shadow2 (fx+ i 1) n a other (f64+ acc (f64+ ay oy))))))",
			"(def- cf-let-bug ((n i64) (p1 i64) (p2 i64) (p3 i64) (acc i64)) -> i64",
			"  (if (fx<= n 0) acc",
			"    (let ((a (fx+ p1 1))",
			"          (b (fx+ p2 2)))",
			"      (cf-let-bug (fx- n 1) (fx+ p1 1) (fx+ p2 1) (fx+ p3 1) (fx+ acc (fx+ a (fx+ b p3)))))))",
			"(def- p13c-cf6-str ((s str) (i i64) (n i64) (k1 i64) (k2 i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (let ((j (if (fx>= k1 n) (fx- k1 n) k1)))",
			"      (let ((c1 (byte s i))",
			"            (c2 (char-code-at s j)))",
			"        (p13c-cf6-str s (fx+ i 1) n (fx+ j 1) (fx+ k2 c1) (fx+ acc (fx+ c1 (fx+ c2 k2))))))))",
			"(def- es-drop-fact-bridges (xs)",
			"  (if (null xs) nil",
			"    (case (car xs)",
			"      ((\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\")",
			"       (es-drop-fact-bridges (cdr xs)))",
			"      (else xs))))",
			"(def p13c-run ()",
			"  (let ((a (make-vec3 (f64 1) (f64 2) (f64 3)))",
			"        (b (make-vec3 (f64 4) (f64 5) (f64 6)))",
			"        (s1 (make-vec3 (f64 3) (f64 5) (f64 0)))",
			"        (s2 (make-vec3 (f64 10) (f64 20) (f64 0))))",
			"    (list (f64->int (p13c-dot-loop 0 0 a b (f64 0)))",
			"          (f64->int (p13c-dot-loop 0 10000 a b (f64 0)))",
			"          (f64->int (p13c-licm-shadow 0 100 s1 s2 (f64 0)))",
			"          (f64->int (p13c-licm-shadow2 0 50 s1 s2 (f64 0)))",
			"          (cf-let-bug 10 1 2 3 0)",
			"          (p13c-cf6-str \"ABCD\" 0 4 2 1 0)",
			"          (p13c-cf6-str \"Z\" 0 0 0 5 42)",
			"          (es-drop-fact-bridges '(\"about\" \"of\" \"on\" \"out\" \"regarding\" \"that\" \"to\" \"fact\" \"on\"))",
			"          (es-drop-fact-bridges '(\"of\" \"that\"))",
			"          (es-drop-fact-bridges nil))))",
		},
		"\n",
	)
}

// Phase 13C: verify self-TCO LICM, call-free GPR allocation, and leaf string `case` across -O1, -O2, GC64K, `ldd`, and `objdump`.
// !caps: (!io !fs !exec)
func xatRunP13c(comp any, td any) (any, any) {
	lp := xatPathJoin(td, "p13c_licm_cf.aln")
	bp1 := xatPathJoin(td, "p13c_o1_elf")
	bp2 := xatPathJoin(td, "p13c_o2_elf")
	expOut := "(0 320000 1300 1500 225 930 42 (\"fact\" \"on\") nil nil)"
	writeFile(lp, xatP13cSrc())
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase13C -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase13C -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce, 0
	} else {
		eBin := xatFirstErr(
			[]any{
				xatCheckLddStatic(bp1, "Phase13C -O1 ELF64"),
				xatCheckObjdumpElf(bp1, "Phase13C -O1 ELF64"),
				xatCheckLddStatic(bp2, "Phase13C -O2 ELF64"),
				xatCheckObjdumpElf(bp2, "Phase13C -O2 ELF64"),
			},
		)
		if (!(eBin == nil)) {
			return eBin, 0
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "p13c-run"}, "", "Phase13C -O1 run")
			if (ok1 == nil) {
				return out1, 0
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "p13c-run"}, "", "Phase13C -O2 run")
				if (ok2 == nil) {
					return out2, 0
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if (!(alEqual(s1, expOut))) {
						return alCat("Phase13C -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", expOut), 0
					} else if (!(alEqual(s1, s2))) {
						return alCat("Phase13C -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0
					} else {
						ok1g, out1g, err1g := xatExecCheck([]any{bp1, "--gc-size", "65536", "--call", "p13c-run"}, "", "Phase13C -O1 GC64K")
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat("Phase13C -O1 GC64K mismatch: ", out1g), 0
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", "p13c-run"},
	"",
	"Phase13C -O2 GC64K",
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat("Phase13C -O2 GC64K mismatch: ", out2g), 0
							} else {
								return nil, xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
							}
						}
					}
				}
			}
		}
	}
}

// Return the 33-check JIT sandbox capability/nesting/cost/stack fixture (blocks `jit` escalation, `xa-try` nesting, deep ASTs, and compile-time DoS).
func xatSecSandboxSrc() any {
	return stringJoin(
		[]any{
			"(def sec-err (r m) (and (vecp r) (and (eq (at r 0) 'err) (equal (at r 1) m))))",
			"(def sec-ok-val (r v) (and (vecp r) (and (eq (at r 0) 'ok) (equal (at r 1) v))))",
			"(def sec-sb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 1048576 100000))",
			"(def sec-sbb (forms caps) !jit (xa-jit-sandbox forms \"f\" (list 9) caps 268435456 100000000))",
			"(def sec-rec () !jit (xa-jit-sandbox '((def g (n) (+ 1 (g (+ n 1)))) (def f (x) (g 0))) \"f\" (list 9) \"none\" 1048576 100000000))",
			"(def sec-nest (n acc) (if (<= n 0) acc (sec-nest (- n 1) (list '+ 1 acc))))",
			"(def sec-iota (n acc) (if (<= n 0) acc (sec-iota (- n 1) (cons n acc))))",
			"(def sec-rep (n x acc) (if (<= n 0) acc (sec-rep (- n 1) x (cons x acc))))",
			"(def sec-an (i) (sym (cat \"a\" (str i))))",
			"(def sec-binds (n acc) (if (<= n 0) acc (sec-binds (- n 1) (cons (list (sec-an n) n) acc))))",
			"(def sec-xbinds (n acc) (if (<= n 0) acc (sec-xbinds (- n 1) (cons (list (sec-an n) 'x) acc))))",
			"(def sec-vars (n acc) (if (<= n 0) acc (sec-vars (- n 1) (cons (sec-an n) acc))))",
			"(def sec-nlam (n acc) (if (<= n 0) acc (sec-nlam (- n 1) (list 'lambda '() acc))))",
			"(def sec-cost () \"Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)\")",
			"(def sec-def (body) (list (list 'def 'f '(x) body)))",
			"(def sec-timed (body) (!io !jit)",
			"  (let* ((t0 (sys-time-ns))",
			"         (r (sec-sb (sec-def body) \"none\"))",
			"         (ms (/ (- (sys-time-ns) t0) 1000000)))",
			"    (list r ms)))",
			"(def sec-fast-err (tr m) (and (sec-err (car tr) m) (< (car (cdr tr)) 2000)))",
			"(def sec-fast-ok (tr v) (and (sec-ok-val (car tr) v) (< (car (cdr tr)) 2000)))",
			"(def sec-fast-clo (tr) (and (sec-err (car tr) \"JIT function cannot return closure\") (< (car (cdr tr)) 2000)))",
			"(def sec-capbody (n) (list 'let (sec-binds n nil) (list 'len (list 'funcall (list 'lambda '() (cons 'list (sec-vars n nil)))))))",
			"(def sec-calls (n acc) (if (<= n 0) acc (sec-calls (- n 1) (cons (list (sec-an n)) acc))))",
			"(def sec-worker (parent) (!actors !jit) (send parent (sec-rec)))",
			"(def sec-actor () (!actors !jit) (progn (spawn sec-worker (list (self))) (sec-err (recv) \"Sandbox stack limit exceeded\")))",
			"(def sec-loop (n) !jit (if (<= n 0) t (if (sec-err (sec-rec) \"Sandbox stack limit exceeded\") (sec-loop (- n 1)) nil)))",
			"(def sec-run () (!io !jit !try !actors !dyn)",
			"  (let* ((r-jit (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"jit\"))",
			"         (r-all (sec-sb '((def f (x) !jit (xa-jit-call '((def h () 42)) \"h\" nil))) \"all\"))",
			"         (r-alias (sec-sb '((def f (x) (!jit !dyn) (let ((k xa-jit-call)) (k '((def h () 42)) \"h\" nil)))) \"all\"))",
			"         (r-nest (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"all\" 100000000 100000000))) \"all\"))",
			"         (r-argcall (xa-jit-sandbox '((def f (k) (k '((def h () 42)) \"h\" nil))) \"f\" (list xa-jit-call) \"none\" 1048576 100000))",
			"         (r-argsb (xa-jit-sandbox '((def f (k) (k '((def h (y) 42)) \"h\" (list 1) \"none\" 100000 100000))) \"f\" (list xa-jit-sandbox) \"none\" 1048576 100000))",
			"         (r-argtry (xa-jit-sandbox '((def f (k) (k (lambda () 1)))) \"f\" (list xa-try) \"none\" 1048576 100000))",
			"         (r-nest2 (sec-sb '((def f (x) !jit (xa-jit-sandbox '((def h (y) 42)) \"h\" (list 1) \"jit\" 100000 100000))) \"jit\"))",
			"         (r-try-jit (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"jit\"))",
			"         (r-try (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"try\"))",
			"         (r-try-all (sec-sb '((def f (x) !try (xa-try (lambda () 1)))) \"all\"))",
			"         (h-jit (xa-jit-call '((def h (x) (* x 6))) \"h\" (list 7)))",
			"         (h-try (xa-try (lambda () (+ 1 2))))",
			"         (r-rec (sec-rec))",
			"         (r-ok (sec-sb '((def f (x) (* x 2))) \"none\"))",
			"         (r-vec (sec-sbb '((def deepv (n x) (if (<= n 0) x (deepv (- n 1) (vec x)))) (def f (x) (len (str (deepv 1000000 nil))))) \"none\"))",
			"         (r-send (sec-sbb '((def deep (n x) (if (<= n 0) x (deep (- n 1) (list x)))) (def f (x) !actors (send (self) (deep 1000000 nil)))) \"actors\"))",
			"         (r-src (sec-sb (list (list 'def 'f '(x) (sec-nest 100000 0))) \"none\"))",
			"         (r-wide (sec-sb (list (list 'def 'f '(x) (list 'len (list 'quote (sec-iota 100000 nil))))) \"none\"))",
			"         (c-dos (sec-timed (list 'progn (cons '+ (sec-rep 2040 'x nil)) 'x)))",
			"         (c-plus-ok (sec-timed (cons '+ (sec-rep 300 'x nil))))",
			"         (c-plus-big (sec-timed (cons '* (sec-rep 600 'x nil))))",
			"         (c-lam25 (sec-timed (sec-nlam 25 1)))",
			"         (c-lam24 (sec-timed (sec-nlam 24 1)))",
			"         (c-cap-big (sec-timed (sec-capbody 2000)))",
			"         (c-cap-ok (sec-timed (sec-capbody 1000)))",
			"         (c-head-big (sec-timed (list 'let (sec-xbinds 1000 nil) (sec-nlam 24 (cons 'progn (sec-calls 1000 nil))))))",
			"         (c-head-ok (sec-timed (list 'let (sec-xbinds 300 nil) (sec-nlam 1 (cons 'progn (sec-calls 300 nil))))))",
			"         (r-src-ok (sec-sb (list (list 'def 'f '(x) (sec-nest 100 0))) \"none\"))",
			"         (r-bigframe (sec-sbb '((def g (k) (let ((a1 1) (a2 2) (a3 3) (a4 4) (a5 5) (a6 6) (a7 7) (a8 8) (a9 9) (a10 10) (a11 11) (a12 12)) (+ a1 (+ a12 (g (+ k 1)))))) (def f (x) (g 0))) \"none\")))",
			"    (list",
			"      (sec-err r-jit \"Capability error in f: declared !jit not allowed by module --caps\")",
			"      (sec-err r-all \"Capability error in f: declared !jit not allowed by module --caps\")",
			"      (sec-err r-alias \"Capability error in f: declared !jit not allowed by module --caps\")",
			"      (sec-err r-nest \"Capability error in f: declared !jit not allowed by module --caps\")",
			"      (sec-err r-argcall \"xa-jit-call is not allowed inside a sandbox\")",
			"      (sec-err r-argsb \"xa-jit-sandbox cannot be nested inside a sandbox or xa-try\")",
			"      (sec-err r-argtry \"xa-try is not available inside a sandbox\")",
			"      (sec-err r-nest2 \"Capability error in f: declared !jit not allowed by module --caps\")",
			"      (sec-err r-try-jit \"Capability error in f: declared !try not allowed by module --caps\")",
			"      (sec-err r-try \"xa-try is not available inside a sandbox\")",
			"      (sec-err r-try-all \"xa-try is not available inside a sandbox\")",
			"      (equal h-jit 42)",
			"      (and (vecp h-try) (eq (at h-try 0) 'ok))",
			"      (sec-err r-rec \"Sandbox stack limit exceeded\")",
			"      (sec-ok-val r-ok 18)",
			"      (sec-err r-vec \"Sandbox stack limit exceeded\")",
			"      (sec-err r-send \"Unserializable message value\\n\")",
			"      (sec-err r-src \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")",
			"      (sec-err r-wide \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\")",
			"      (sec-ok-val r-src-ok 100)",
			"      (sec-err r-bigframe \"Sandbox stack limit exceeded\")",
			"      (sec-fast-err c-dos (sec-cost))",
			"      (sec-fast-ok c-plus-ok 2700)",
			"      (sec-fast-err c-plus-big (sec-cost))",
			"      (sec-fast-err c-lam25 (sec-cost))",
			"      (sec-fast-clo c-lam24)",
			"      (sec-fast-err c-cap-big (sec-cost))",
			"      (sec-fast-ok c-cap-ok 1000)",
			"      (sec-fast-err c-head-big (sec-cost))",
			"      (sec-fast-clo c-head-ok)",
			"      (sec-loop 12)",
			"      (sec-actor)",
			"      (equal (xa-jit-call '((def h (x) (* x 7))) \"h\" (list 6)) 42))))",
		},
		"\n",
	)
}

// Run the JIT sandbox capability-integrity, compile-cost, stack-budget, and warm-daemon survival security suite.
// !caps: (!io !fs !exec)
func xatSecSandboxRun(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	lp := xatPathJoin(td, "sec_sb.aln")
	lpTry := xatPathJoin(td, "sec_try.aln")
	lpJit := xatPathJoin(td, "sec_jit.aln")
	outBad := xatPathJoin(td, "sec_bad_elf")
	exp := "(t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t t)"
	_w1 := writeFile(lp, xatSecSandboxSrc())
	_w2 := writeFile(lpTry, "(def f () !try (xa-try (lambda () (+ 1 2))))\n")
	_w3 := writeFile(lpJit, "(def f () !jit (xa-jit-call (quote ((def h () 1))) \"h\" nil))\n")
	err := xatFirstErr(
		[]any{
			xatCmdCallOk(comp, "--jit-aln", lp, "sec-run", exp, "SecSandbox caps/nesting/stack"),
			xatExpectOkExact(
				[]any{comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "sec-run"},
				exp,
				"SecSandbox GC64K",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", lpTry, "--caps", "jit", "--bin", outBad},
				[]any{"Capability", "try"},
				"SecSandbox jit does not grant xa-try",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lpTry, "--caps", "try", "--run", "f"},
				[]any{"ok"},
				"SecSandbox try cap grants xa-try",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", lpJit, "--caps", "try", "--bin", outBad},
				[]any{"Capability", "jit"},
				"SecSandbox try does not grant xa-jit-call",
			),
		},
	)
	if (!(err == nil)) {
		return err
	} else {
		ddir := xatPathJoin(td, "secd")
		_mk := sysMkdir(ddir)
		es := xatExpectOkTokens(
			[]any{cliBin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"},
			[]any{"\"ok\":true"},
			"SecSandbox daemon-start",
		)
		if (!(es == nil)) {
			return es
		} else {
			ed := xatFirstErr(
				[]any{
					xatExpectFailStdoutTokens(
						[]any{
							cliBin,
							"--eval-fast",
							"(def g (n) (+ 1 (g (+ n 1)))) (def f () (g 0))",
							"--run",
							"f",
							"--daemon-dir",
							ddir,
							"--json",
						},
						[]any{"\"ok\":false", "stack limit"},
						"SecSandbox daemon deep recursion -> err",
					),
					xatExpectOkTokens(
						[]any{
							cliBin,
							"--eval-fast",
							"(def ok (x) (+ x 5))",
							"--run",
							"ok",
							"--args",
							"(37)",
							"--daemon-dir",
							ddir,
							"--json",
						},
						[]any{"\"ok\":true", "42"},
						"SecSandbox daemon alive after stack overflow",
					),
				},
			)
			est := xatExpectOkTokens(
				[]any{cliBin, "--daemon-stop", "--daemon-dir", ddir, "--json"},
				[]any{"\"ok\":true"},
				"SecSandbox daemon-stop",
			)
			if (!(ed == nil)) {
				return ed
			} else if (!(est == nil)) {
				return est
			} else {
				print(alCat("  [PASS] SecSandbox (", alStr(xatMsSince(t0)), " ms): ", "jit/nested/xa-try caps, 16 MiB sandbox stack, nesting/width/cost guards (time-bounded), daemon survival OK"))
				return nil
			}
		}
	}
}

// Run Phase 13A (AVX2+FMA3), 13B (flat-vector FBIP), and 13C (LICM + call-free GPR) and print the Phase 13 summary.
// !caps: (!io !fs !exec)
func xatRunPhase13Core(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	e13a, gcA := xatRunP13a(comp, td)
	if (!(e13a == nil)) {
		return e13a
	} else {
		e13b, gcB := xatRunP13b(comp, td)
		if (!(e13b == nil)) {
			return e13b
		} else {
			e13c, gcC := xatRunP13c(comp, td)
			if (!(e13c == nil)) {
				return e13c
			} else {
				ms := xatMsSince(t0)
				print(alCat("  [PASS] Phase 13 (", alStr(ms), " ms): ", "AVX2+FMA3(0..33/set/put/BigInt/alias)+FBIP(i64/vec/f64/axpy/alias/const/rev-vlin-log)+", "LICM(xmm12..15/shadow)+CF-GPR(r8/r9/r11/cf-let-bug/dyn-cca)+leaf-case(-O1==-O2==GC64K(", alStr(gcA), ",", alStr(gcB), ",", alStr(gcC), ")) OK"))
				return nil
			}
		}
	}
}

// Phase 13: run the JIT sandbox security suite followed by AVX2+FMA3, flat-vector FBIP, and LICM/regalloc checks.
// !caps: (!io !fs !exec)
func xatRunPhase13(cfg any, td any) any {
	esec := xatSecSandboxRun(cfg, td)
	if (!(esec == nil)) {
		return esec
	} else {
		return xatRunPhase13Core(cfg, td)
	}
}

// Write an executable canary script at a path to test that tools never execute planted CWD or sibling binaries.
// !caps: (!fs !exec)
func xatSecToolchainPlanted(path any, body any) any {
	writeFile(path, body)
	return alHead(sysExec([]any{"/bin/chmod", "755", path}, ""))
}

// A1: sys-exec of a bare name must never execute ./name from the CWD; a name
// containing '/' is still executed verbatim.
// !caps: (!fs !exec)
func xatSecToolchainA1(comp any, td any) any {
	evil := xatPathJoin(td, "a1_evil")
	lp := xatPathJoin(td, "a1.aln")
	bp := xatPathJoin(td, "a1_elf")
	_m := sysMkdir(evil)
	_p := xatSecToolchainPlanted(xatPathJoin(evil, "true"), "#!/bin/sh\n: > planted_marker\nexit 7\n")
	_w := writeFile(
		lp,
		stringJoin(
			[]any{
				"(def sx-bare () !exec (car (sys-exec (list \"true\") \"\")))",
				"(def sx-rel () !exec (car (sys-exec (list \"./true\") \"\")))",
				"(def sx-empty () !exec (if (= (car (sys-exec (list \"\") \"\")) 0) 1 0))",
			},
			"\n",
		),
	)
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecA1 compile")
	run := "cd \"$1\" && \"$2\" --call \"$3\""
	if (!(ce == nil)) {
		return ce
	} else {
		r1 := sysExec([]any{"/bin/sh", "-c", run, "_", evil, bp, "sx-bare"}, "")
		marker1 := xatStatExists(xatPathJoin(evil, "planted_marker"))
		if (alTruthy(marker1) || (!(alEqual(xatTrim(alHead(alTail(r1))), "0")))) {
			return alCat("SecA1 sys-exec bare 'true' executed ./true from CWD (marker=", func() any { if alTruthy(marker1) { return "yes" }; return "no" }(), ", out=", xatTrunc(alHead(alTail(r1)), 80), ")")
		} else {
			r2 := sysExec([]any{"/bin/sh", "-c", run, "_", evil, bp, "sx-rel"}, "")
			marker2 := xatStatExists(xatPathJoin(evil, "planted_marker"))
			if ((!alTruthy(marker2)) || (!(alEqual(xatTrim(alHead(alTail(r2))), "7")))) {
				return alCat("SecA1 explicit ./true no longer executed verbatim (out=", xatTrunc(alHead(alTail(r2)), 80), ")")
			} else {
				r3 := sysExec([]any{"/bin/sh", "-c", run, "_", evil, bp, "sx-empty"}, "")
				if alEqual(xatTrim(alHead(alTail(r3))), "0") {
					return nil
				} else {
					return alCat("SecA1 empty argv[0] was not rejected: ", xatTrunc(alHead(alTail(r3)), 80))
				}
			}
		}
	}
}

// A2: the CLI must not run a planted sh / alien-compiler from the CWD, even when
// invoked through PATH (argv[0] has no slash).
// !caps: (!fs !exec)
func xatSecToolchainA2(cliBin any, comp any, td any) any {
	repo := xatPathJoin(td, "a2_repo")
	bindir := xatPathJoin(td, "a2_bin")
	_m1 := sysMkdir(repo)
	_m2 := sysMkdir(bindir)
	_a := writeFile(xatPathJoin(repo, "app.aln"), "(def main () 42)\n")
	_p1 := xatSecToolchainPlanted(xatPathJoin(repo, "sh"), "#!/bin/sh\n: > pwned_sh\nexit 1\n")
	_p2 := xatSecToolchainPlanted(
		xatPathJoin(repo, "alien-compiler"),
		"#!/bin/sh\n: > pwned_compiler\nexit 1\n",
	)
	_p3 := xatSecToolchainPlanted(xatPathJoin(repo, "mktemp"), "#!/bin/sh\n: > pwned_mktemp\nexit 1\n")
	script := alCat("cp \"$1\" \"$3/alien\" && cp \"$2\" \"$3/alien-compiler\" && cd \"$4\" && ", "PATH=\"$3:.::/usr/bin:/bin\" alien --file app.aln --run main")
	res := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, comp, bindir, repo}, "")
	m1 := xatStatExists(xatPathJoin(repo, "pwned_sh"))
	m2 := xatStatExists(xatPathJoin(repo, "pwned_compiler"))
	m3 := xatStatExists(xatPathJoin(repo, "pwned_mktemp"))
	script2 := "cli=$(readlink -f \"$1\") && cd \"$3\" && \"$cli\" --file \"$2/app.aln\" --compiler alien-compiler --run main"
	res2 := sysExec([]any{"/bin/sh", "-c", script2, "_", cliBin, repo, bindir}, "")
	if (alTruthy(m1) || alTruthy(m2) || alTruthy(m3)) {
		return alCat("SecA2 CLI executed a planted tool from the CWD (sh=", func() any { if alTruthy(m1) { return "yes" }; return "no" }(), ", alien-compiler=", func() any { if alTruthy(m2) { return "yes" }; return "no" }(), ", mktemp=", func() any { if alTruthy(m3) { return "yes" }; return "no" }(), ")")
	} else if (!((alHead(res) == 0) && alTruthy(xatContains(alHead(alTail(res)), "42")))) {
		return alCat("SecA2 PATH-invoked CLI failed to run the real sibling compiler: rc=", alStr(alHead(res)), " out=", xatTrunc(alHead(alTail(res)), 100), " err=", xatTrunc(nth(2, res), 120))
	} else if ((alHead(res2) == 0) && alTruthy(xatContains(alHead(alTail(res2)), "42"))) {
		return nil
	} else {
		return alCat("SecA2 explicit bare --compiler name failed: rc=", alStr(alHead(res2)), " out=", xatTrunc(alHead(alTail(res2)), 100), " err=", xatTrunc(nth(2, res2), 120))
	}
}

// A3: --setup-git-diff must only ever store an absolute canonical textconv path.
// !caps: (!fs !exec)
func xatSecToolchainA3(cliBin any, td any) any {
	d := xatPathJoin(td, "a3")
	_m1 := sysMkdir(d)
	_m2 := sysMkdir(xatPathJoin(d, "rel"))
	_p := xatSecToolchainPlanted(
		xatPathJoin(xatPathJoin(d, "rel"), "alien-render"),
		"#!/bin/sh\nexit 0\n",
	)
	script := "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --setup-git-diff py --dry-run --json --render-bin rel/alien-render"
	res := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	out := alHead(alTail(res))
	if ((alHead(res) == 0) &&
		alTruthy(xatContains(out, "\"textconv\":\"'/")) &&
		alTruthy(xatContains(out, "/a3/rel/alien-render'")) &&
		(!(alTruthy(xatContains(out, "\"textconv\":\"'rel/"))))) {
		return nil
	} else {
		return alCat("SecA3 textconv path is not absolute/canonical: rc=", alStr(alHead(res)), " out=", xatTrunc(out, 240))
	}
}

// A4: mmap-file is a snapshot: later writes/truncation of the file neither show
// through nor SIGBUS; lengths around page boundaries are exact.
// !caps: (!fs !exec)
func xatSecToolchainA4(comp any, td any) any {
	fp := xatPathJoin(td, "a4_data.txt")
	zp := xatPathJoin(td, "a4_empty.txt")
	lp := xatPathJoin(td, "a4.aln")
	bp := xatPathJoin(td, "a4_elf")
	_f := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"printf ORIGINAL > \"$1\"; head -c 6000 /dev/zero | tr '\\0' x >> \"$1\"",
			"_",
			fp,
		},
		"",
	)
	_z := writeFile(zp, "")
	src := stringJoin(
		[]any{
			"(def sx-mm () (!fs !exec)",
			alCat("  (let* ((m (mmap-file \"", fp, "\"))"),
			"         (n (len m))",
			"         (b (sub m 0 8))",
			alCat("         (_w (sys-exec (list \"/bin/sh\" \"-c\" \"printf 'MUTATED!' | dd of=\\\"$1\\\" conv=notrunc 2>/dev/null\" \"_\" \"", fp, "\") \"\"))"),
			"         (a (sub m 0 8))",
			alCat("         (_t (write-file \"", fp, "\" \"\"))"),
			"         (c (byte m 5000)))",
			alCat("    (list n b a c (len (mmap-file \"", zp, "\")))))"),
		},
		"\n",
	)
	_w2 := writeFile(lp, src)
	ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "SecA4 compile")
	if (!(ce == nil)) {
		return ce
	} else {
		r := sysExec([]any{bp, "--call", "sx-mm"}, "")
		out := xatTrim(alHead(alTail(r)))
		if ((alHead(r) == 0) && alTruthy(xatContains(out, "6008 \"ORIGINAL\" \"ORIGINAL\" 120 0)"))) {
			return nil
		} else {
			return alCat("SecA4 mmap-file not a snapshot (rc=", alStr(alHead(r)), " out=", xatTrunc(out, 160), " err=", xatTrunc(nth(2, r), 80), ")")
		}
	}
}

// A5: build/script hygiene + --eval-fast limit validation.
// !caps: (!fs-ro !exec)
func xatSecToolchainA5(cliBin any) any {
	mk := readFile("Makefile")
	rb := readFile("bench/run_bench.aln")
	rv := readFile("bench/verify/run_verify.aln")
	if alTruthy(xatContains(mk, "/tmp/english32_x86_cache")) {
		return "SecA5 Makefile still falls back to a fixed /tmp bootstrap binary"
	} else if (alTruthy(xatContains(rb, "_$$")) ||
		(!(alTruthy(xatContains(rb, "mktemp-dir")))) ||
		alTruthy(xatContains(rv, "_$$")) ||
		(!(alTruthy(xatContains(rv, "mktemp-dir"))))) {
		return "SecA5 bench scripts still use predictable /tmp dirs"
	} else {
		return xatFirstErr(
			[]any{
				xatExpectFailTokens(
					[]any{cliBin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-bytes", "0", "--json"},
					[]any{"positive decimal"},
					"SecA5 --max-bytes 0",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--eval-fast", "(def sq (x) x)", "--run", "sq", "--max-steps", "00", "--json"},
					[]any{"positive decimal"},
					"SecA5 --max-steps 00",
				),
				xatExpectFailTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def sq (x) x)",
						"--run",
						"sq",
						"--max-bytes",
						"99999999999999999999",
						"--json",
					},
					[]any{"positive decimal"},
					"SecA5 --max-bytes huge",
				),
			},
		)
	}
}

// A6: bare --out-elf names still run (CLI execs "./name"), sys-exec failures are never
// silent, and --setup-git-diff refuses a .gitattributes symlink.
// !caps: (!fs !exec)
func xatSecToolchainA6(cliBin any, comp any, td any) any {
	d := xatPathJoin(td, "a6")
	_m := sysMkdir(d)
	_w := writeFile(
		xatPathJoin(d, "w.aln"),
		"(def demo () 7)\n(def nf () !exec (sys-exec (list \"no-such-cmd-xyz\") \"\"))\n(def nf2 () !exec (sys-exec (list \"/nonexistent/x\") \"\"))\n",
	)
	script := "cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --file w.aln --out-elf barebin --run demo"
	r1 := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	if (!((alHead(r1) == 0) && alTruthy(xatContains(alHead(alTail(r1)), "7")))) {
		return alCat("SecA6 bare --out-elf name did not run: rc=", alStr(alHead(r1)), " out=", xatTrunc(alHead(alTail(r1)), 100), " err=", xatTrunc(nth(2, r1), 100))
	} else {
		r2 := sysExec([]any{"/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf", "_", d}, "")
		if (!(alTruthy(xatContains(alHead(alTail(r2)), "cannot execute 'no-such-cmd-xyz'")) &&
			alTruthy(xatContains(alHead(alTail(r2)), "bare names resolve only")))) {
			return alCat("SecA6 failed sys-exec left no diagnostic: ", xatTrunc(alHead(alTail(r2)), 160))
		} else {
			r2b := sysExec([]any{"/bin/sh", "-c", "cd \"$1\" && ./barebin --call nf2", "_", d}, "")
			_chk := func() any { if alTruthy(xatContains(alHead(alTail(r2b)), "bare names")) { return 1 }; return 0 }()
			g := xatPathJoin(d, "g")
			_g1 := sysMkdir(g)
			_v := writeFile(xatPathJoin(d, "victim.txt"), "orig\n")
			gscript := "cli=$(readlink -f \"$1\") && cd \"$2/g\" && ln -s ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --dry-run --render-bin \"$cli\""
			r3 := sysExec([]any{"/bin/sh", "-c", gscript, "_", cliBin, d}, "")
			if ((!(alHead(r3) == 0)) &&
				(_chk == 0) &&
				alEqual(readFile(xatPathJoin(d, "victim.txt")), "orig\n")) {
				return nil
			} else {
				return alCat("SecA6 --setup-git-diff did not refuse a .gitattributes symlink: rc=", alStr(alHead(r3)), " out=", xatTrunc(alHead(alTail(r3)), 100))
			}
		}
	}
}

// A7: a CLI reached through an absolute symlink must resolve siblings from the REAL
// executable (never the dir holding the symlink); .gitattributes is replaced by rename,
// so a hardlink/symlink there is never written through.
// !caps: (!fs !exec)
func xatSecToolchainA7(cliBin any, td any) any {
	d := xatPathJoin(td, "a7")
	_m := sysMkdir(d)
	_w := writeFile(xatPathJoin(d, "h.aln"), "(def d () 7)\n")
	_p := xatSecToolchainPlanted(
		xatPathJoin(d, "alien-compiler"),
		"#!/bin/sh\n: > \"${0%/*}/pwned_symlink_compiler\"\nexit 1\n",
	)
	script := "cli=$(readlink -f \"$1\") && ln -s \"$cli\" \"$2/alien\" && PATH=/usr/bin:/bin \"$2/alien\" --file \"$2/h.aln\" --run d"
	r1 := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	m1 := xatStatExists(xatPathJoin(d, "pwned_symlink_compiler"))
	if alTruthy(m1) {
		return "SecA7 CLI invoked via symlink ran the compiler planted next to the symlink"
	} else if (!((alHead(r1) == 0) && alTruthy(xatContains(alHead(alTail(r1)), "7")))) {
		return alCat("SecA7 symlink-invoked CLI failed: rc=", alStr(alHead(r1)), " out=", xatTrunc(alHead(alTail(r1)), 100), " err=", xatTrunc(nth(2, r1), 100))
	} else {
		g := xatPathJoin(d, "g")
		_g1 := sysMkdir(g)
		_v := writeFile(xatPathJoin(d, "victim.txt"), "orig\n")
		gscript := "cli=$(readlink -f \"$1\") && cd \"$2/g\" && git init -q . && ln ../victim.txt .gitattributes && \"$cli\" --setup-git-diff py --render-bin \"$cli\""
		r2 := sysExec([]any{"/bin/sh", "-c", gscript, "_", cliBin, d}, "")
		ga := readFile(xatPathJoin(g, ".gitattributes"))
		if ((alHead(r2) == 0) &&
			alEqual(readFile(xatPathJoin(d, "victim.txt")), "orig\n") &&
			alTruthy(xatContains(ga, "diff=alien"))) {
			return nil
		} else {
			return alCat("SecA7 .gitattributes was written through a hardlink/symlink or not updated: rc=", alStr(alHead(r2)), " err=", xatTrunc(nth(2, r2), 100))
		}
	}
}

// A8: --setup-git-diff must fail (rc!=0, no "Ensured" line, no git config) when
// .gitattributes cannot be written, and must preserve the original file mode.
// !caps: (!fs !exec)
func xatSecToolchainA8(cliBin any, td any) any {
	d := xatPathJoin(td, "a8")
	_m := sysMkdir(d)
	run := alCat("cli=$(readlink -f \"$1\") && cd \"$2/$3\" && git init -q . && ", "printf '*.x y\\n' > .gitattributes && chmod $4 .gitattributes && ", "\"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; stat -c %a .gitattributes; ", "chmod 755 .gitattributes 2>/dev/null; true")
	_g1 := sysMkdir(xatPathJoin(d, "mode"))
	r1 := sysExec([]any{"/bin/sh", "-c", run, "_", cliBin, d, "mode", "664"}, "")
	_g2 := sysMkdir(xatPathJoin(d, "ro"))
	r2 := sysExec([]any{"/bin/sh", "-c", run, "_", cliBin, d, "ro", "444"}, "")
	nd := xatPathJoin(d, "nodir")
	_g3 := sysMkdir(nd)
	script3 := "cli=$(readlink -f \"$1\") && cd \"$2\" && git init -q . && chmod 555 . && \"$cli\" --setup-git-diff py --render-bin \"$cli\"; echo \"rc=$?\"; ls -a; git config diff.alien.textconv || echo NOCONFIG; chmod 755 ."
	r3 := sysExec([]any{"/bin/sh", "-c", script3, "_", cliBin, nd}, "")
	uid := xatTrim(alHead(alTail(sysExec([]any{"/usr/bin/id", "-u"}, ""))))
	if (!(alTruthy(xatContains(alHead(alTail(r1)), "rc=0")) &&
		alTruthy(xatContains(alHead(alTail(r1)), "664")) &&
		alTruthy(xatContains(alHead(alTail(r1)), "Ensured .gitattributes")))) {
		return alCat("SecA8 mode not preserved (want 664): ", xatTrunc(alHead(alTail(r1)), 200))
	} else if (alTruthy(xatContains(alHead(alTail(r2)), "Ensured")) ||
		alTruthy(xatContains(alHead(alTail(r2)), "rc=0"))) {
		return alCat("SecA8 read-only .gitattributes was replaced/reported ok: ", xatTrunc(alHead(alTail(r2)), 200))
	} else if alEqual(uid, "0") {
		return nil
	} else if (alTruthy(xatContains(alHead(alTail(r3)), "Ensured")) ||
		alTruthy(xatContains(alHead(alTail(r3)), "rc=0")) ||
		(!(alTruthy(xatContains(alHead(alTail(r3)), "NOCONFIG"))))) {
		return alCat("SecA8 unwritable repo dir still reported success/configured git: ", xatTrunc(alHead(alTail(r3)), 200))
	} else {
		return nil
	}
}

// A9: tools write diagnostics to fd 2 without truncating a redirected stderr file
// (write-file on /dev/stderr used O_TRUNC), for the CLI and a sibling tool.
// !caps: (!fs !exec)
func xatSecToolchainA9(cliBin any, td any) any {
	d := xatPathJoin(td, "a9")
	_m := sysMkdir(d)
	_w := writeFile(xatPathJoin(d, "bad.aln"), "(def f () (undefined-thing-a9 1))\n")
	script := alCat("cli=$(readlink -f \"$1\"); lean=${cli%/*}/alien-lean; cd \"$2\" && ", "printf 'EARLIER\\n' > log && \"$cli\" --file bad.aln --run f >> log 2>&1; ", "printf 'KEEP2\\n' > log2 && \"$lean\" --file nonexistent-a9.aln >> log2 2>&1; ", "printf '== log\\n'; cat log; printf '== log2\\n'; cat log2")
	r := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	out := alHead(alTail(r))
	if (alTruthy(xatContains(out, "== log\nEARLIER\n")) &&
		alTruthy(xatContains(out, "undefined-thing-a9")) &&
		alTruthy(xatContains(out, "== log2\nKEEP2\n"))) {
		return nil
	} else {
		return alCat("SecA9 redirected stderr was truncated/clobbered: ", xatTrunc(out, 300))
	}
}

// A10: every --json line is valid UTF-8 JSON: valid sequences pass through, each byte of
// an invalid one (lone continuation, truncated, overlong, surrogate) becomes \u00XX.
// !caps: (!fs !exec)
func xatSecToolchainA10(cliBin any, td any) any {
	d := xatPathJoin(td, "a10")
	_m := sysMkdir(d)
	src := alCat("(def f () !io (print (cat \"A\" (bytes-byte 255) \"é\" (bytes-byte 224) (bytes-byte 128) (bytes-byte 128) ", "(bytes-byte 226) (bytes-byte 130) (bytes-byte 172) (bytes-byte 237) (bytes-byte 160) (bytes-byte 128) ", "\"😀\" \"€\" (bytes-byte 226) (bytes-byte 130) \"Z\" (bytes-byte 128) ", "(bytes-byte 244) (bytes-byte 144) (bytes-byte 128) (bytes-byte 128))))\n")
	_w := writeFile(xatPathJoin(d, "j.aln"), src)
	script := alCat("cli=$(readlink -f \"$1\") && cd \"$2\" && out=$(\"$cli\" --file j.aln --run f --json); ", "printf '%s' \"$out\" | /usr/bin/iconv -f UTF-8 -t UTF-8 > /dev/null 2>&1; echo \"ic=$?\"; ", "printf '%s\\n' \"$out\"")
	r := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	out := alHead(alTail(r))
	if (alTruthy(xatContains(out, "ic=0\n")) &&
		alTruthy(xatContains(out, "A\\u00ff")) &&
		alTruthy(xatContains(out, "\\u00e0\\u0080\\u0080")) &&
		alTruthy(xatContains(out, "\\u00ed\\u00a0\\u0080")) &&
		alTruthy(xatContains(out, "\\u00e2\\u0082Z\\u0080")) &&
		alTruthy(xatContains(out, "\\u00f4\\u0090\\u0080\\u0080")) &&
		alTruthy(xatContains(out, "é")) &&
		alTruthy(xatContains(out, "😀"))) {
		return nil
	} else {
		return alCat("SecA10 --json output not valid UTF-8 / wrong escapes: ", xatTrunc(out, 400))
	}
}

// A11: --file / --file-arg accept pipes, FIFOs and /dev/stdin; directories and missing
// paths still fail with a clear error; unbounded streams hit the size cap.
// !caps: (!fs !exec)
func xatSecToolchainA11(cliBin any, td any) any {
	d := xatPathJoin(td, "a11")
	_m := sysMkdir(d)
	_w := writeFile(xatPathJoin(d, "s.aln"), "(def s (x) (len x))\n")
	script := alCat("cli=$(readlink -f \"$1\") && cd \"$2\" && ", "printf '(def h () 42)\\n' | \"$cli\" --file /dev/stdin --run h 2>&1 | tail -n 1; ", "mkfifo ff && { /usr/bin/timeout 20 /bin/sh -c 'printf \"(def h () 44)\\n\" > ff' </dev/null >/dev/null 2>&1 & }; \"$cli\" --file ff --run h 2>&1 | tail -n 1; ", "printf 'abcdef' | \"$cli\" --file s.aln --file-arg /dev/stdin --run s 2>&1 | tail -n 1; ", "\"$cli\" --file . --run h 2>&1 | tail -n 1; ", "\"$cli\" --file /nonexistent-a11 --run h 2>&1 | tail -n 1; ", "\"$cli\" --file /dev/zero --run h 2>&1 | tail -n 1")
	r := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	out := alHead(alTail(r))
	if alEqual(out, alCat("42\n44\n6\n", "xa_cli: error: input file not found: .\n", "xa_cli: error: input file not found: /nonexistent-a11\n", "xa_cli: error: input /dev/zero exceeds 16777216 byte limit\n")) {
		return nil
	} else {
		return alCat("SecA11 non-regular inputs: ", xatTrunc(out, 400))
	}
}

// A12: --eval-fast reports parse errors as parse errors (daemon is private to td).
// !caps: (!fs !exec)
func xatSecToolchainA12(cliBin any, td any) any {
	d := xatPathJoin(td, "a12")
	_m := sysMkdir(d)
	script := alCat("cli=$(readlink -f \"$1\") && cd \"$2\" && \"$cli\" --daemon-start --daemon-dir \"$2/dm\" > /dev/null 2>&1; ", "\"$cli\" --eval-fast '(def f (' --run f --json --daemon-dir \"$2/dm\"; ", "\"$cli\" --eval-fast '(def f () \"abc' --run f --json --daemon-dir \"$2/dm\"; ", "\"$cli\" --eval-fast '(def f () 7)' --run f --json --daemon-dir \"$2/dm\"; ", "\"$cli\" --daemon-stop --daemon-dir \"$2/dm\" > /dev/null 2>&1")
	r := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	out := alHead(alTail(r))
	if (alTruthy(xatContains(out, "\"kind\":\"parse_error\"")) &&
		alTruthy(xatContains(out, "unclosed")) &&
		alTruthy(xatContains(out, "unterminated string")) &&
		alTruthy(xatContains(out, "\"result\":\"7\"")) &&
		(!(alTruthy(xatContains(out, "Unknown exported")))) &&
		(!(alTruthy(xatContains(out, "resource limit"))))) {
		return nil
	} else {
		return alCat("SecA12 eval-fast parse errors misreported: ", xatTrunc(out, 400))
	}
}

// A13: a stream path named by several options is snapshotted once and shared (a pipe
// cannot be read twice), and --verify --json reports the path the user gave.
// !caps: (!fs !exec)
func xatSecToolchainA13(cliBin any, td any) any {
	d := xatPathJoin(td, "a13")
	_m := sysMkdir(d)
	script := alCat("cli=$(readlink -f \"$1\") && cd \"$2\" && ", "printf '%s\\n' '(def marker () 7)' ", "'(def h (forms) (if (and (pairp forms) (equal (car forms) (quote (def marker () 7)))) 42 0))' ", "| \"$cli\" --jit-aln /dev/stdin --aln-file-arg /dev/stdin --call h 2>&1 | tail -n 1; ", "PATH=\"$HOME/.local/lean4/bin:$HOME/.local/bin:$HOME/.elan/bin:$PATH\"; ", "if command -v lean >/dev/null 2>&1; then ", "printf '(def h () 1)\\n' | \"$cli\" --verify --json --file /dev/stdin 2>&1 | grep -o '\"file\":\"[^\"]*\"'; ", "else echo '\"file\":\"/dev/stdin\"'; fi")
	r := sysExec([]any{"/bin/sh", "-c", script, "_", cliBin, d}, "")
	out := alHead(alTail(r))
	if (alTruthy(xatContains(out, "42")) &&
		(!(alTruthy(xatContains(out, "Unknown exported")))) &&
		alTruthy(xatContains(out, "\"file\":\"/dev/stdin\""))) {
		return nil
	} else {
		return alCat("SecA13 stream snapshot/verify label: ", xatTrunc(out, 400))
	}
}

// A14: two modules may not define the same struct name (silent cross-module type
// confusion); a module that merely uses another module's struct still links.
// !caps: (!fs !exec)
func xatSecToolchainA14(linker any, comp any, td any) any {
	d := xatPathJoin(td, "a14")
	_m := sysMkdir(d)
	_a := writeFile(xatPathJoin(d, "a.aln"), "(struct Pt (x i64) (y i64))\n(def px ((p Pt)) (Pt-x p))\n")
	_b := writeFile(
		xatPathJoin(d, "b.aln"),
		"(struct Pt (y i64) (x i64))\n(def xa-cli-main () (px (make-Pt 1 2)))\n",
	)
	_c := writeFile(xatPathJoin(d, "c.aln"), "(def xa-cli-main () (px (make-Pt 1 2)))\n")
	_m1 := writeFile(xatPathJoin(d, "m1"), "a.aln\nb.aln\n")
	_m2 := writeFile(xatPathJoin(d, "m2"), "a.aln\nc.aln\n")
	r1 := sysExec(
		[]any{
			linker,
			"--manifest",
			xatPathJoin(d, "m1"),
			"--out-elf",
			xatPathJoin(d, "e1"),
			"--compiler",
			comp,
			"--cache-dir",
			xatPathJoin(d, "cc1"),
		},
		"",
	)
	r2 := sysExec(
		[]any{
			linker,
			"--manifest",
			xatPathJoin(d, "m2"),
			"--out-elf",
			xatPathJoin(d, "e2"),
			"--compiler",
			comp,
			"--cache-dir",
			xatPathJoin(d, "cc2"),
		},
		"",
	)
	if (alHead(r1) == 0) {
		return "SecA14 conflicting struct definitions linked"
	} else if (!(alTruthy(xatContains(alCat(alHead(alTail(r1)), nth(2, r1)), "duplicate struct")))) {
		return alCat("SecA14 wrong error: ", xatTrunc(alCat(alHead(alTail(r1)), nth(2, r1)), 300))
	} else if (!(alHead(r2) == 0)) {
		return alCat("SecA14 struct user module failed to link: ", xatTrunc(alCat(alHead(alTail(r2)), nth(2, r2)), 300))
	} else {
		return nil
	}
}

// Decision logic of the XAO private-group check (pgdecide/pgsafe in the linker and CLI scripts) tested with
// fixture data: the extracted production text is run with test-only path rewrites (shim getent, fixture
// /etc files); production keeps fixed /usr/bin/getent and /etc paths. rc 77 = sources not found (skipped).
func xatPgFixturesScript() any {
	return stringJoin(
		[]any{
			"lkb=$1; clb=$2; d=$3",
			"lk=$(dirname -- \"$lkb\")/../tools/xa_xao_linker.aln; cl=$(dirname -- \"$clb\")/../tools/xa_cli.aln",
			"[ -f \"$lk\" ] && [ -f \"$cl\" ] || exit 77",
			"set -eu",
			"export PATH=/usr/bin:/bin",
			"ext() { sed -n \"s/^ *\\\"\\($2() .*\\)\\\"\\$/\\1/p\" \"$1\" | sed 's/\\\\\\([\"\\\\]\\)/\\1/g'; }",
			"ext \"$lk\" pgdecide > \"$d/dec.l\"; ext \"$cl\" pgdecide > \"$d/dec.c\"",
			"ext \"$lk\" pgsafe > \"$d/safe.l\"; ext \"$cl\" pgsafe > \"$d/safe.c\"",
			"[ -s \"$d/dec.l\" ] && [ -s \"$d/safe.l\" ] || { echo \"cannot extract pgdecide/pgsafe from linker source\" >&2; exit 1; }",
			"cmp -s \"$d/dec.l\" \"$d/dec.c\" && cmp -s \"$d/safe.l\" \"$d/safe.c\" || { echo \"linker and CLI pgdecide/pgsafe drifted apart\" >&2; exit 1; }",
			"g=$(id -g); gn=$(id -gn); n=$(id -un); me=$(id -u)",
			"mkdir \"$d/dir\"; chmod 775 \"$d/dir\"",
			"# Test-only rewrite of the absolute getent/etc paths in the extracted text; production paths are fixed.",
			"mk() { # $1=case name $2=expected ACCEPT|REJECT $3=getent-group-rc $4=getent-passwd-rc ; fixtures gg pp eg ep exist in $d",
			"  printf '#!/bin/sh\\ncase $1 in group) cat \"%s\"; exit %s;; passwd) cat \"%s\"; exit %s;; esac\\nexit 1\\n' \"$d/gg\" \"$3\" \"$d/pp\" \"$4\" > \"$d/shim\"; chmod 755 \"$d/shim\"",
			"  sed \"s#/usr/bin/getent#$d/shim#g; s#/etc/group#$d/eg#g; s#/etc/passwd#$d/ep#g\" \"$d/dec.l\" \"$d/safe.l\" > \"$d/prog\"",
			"  if ( . \"$d/prog\"; pgsafe \"$d/dir\" 775 ) 2>/dev/null; then got=ACCEPT; else got=REJECT; fi",
			"  [ \"$got\" = \"$2\" ] || { echo \"pgsafe case '$1': expected $2 got $got\" >&2; exit 1; }",
			"}",
			"good_g=\"$gn:x:$g:\"; good_p=\"$n:x:$me:$g::/h:/bin/sh\"",
			"base() { printf '%s\\n' \"root:x:0:\" \"$good_g\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" \"$good_p\" > \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; }",
			"base; mk \"genuine private group\" ACCEPT 0 0",
			"base; printf '%s:x:%s:%s\\n' \"$gn\" \"$g\" \"$n\" > \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; mk \"self as listed member\" ACCEPT 0 0",
			"base; : > \"$d/pp\"; mk \"getent passwd fails (no output)\" REJECT 0 2",
			"base; mk \"getent passwd fails after valid output\" REJECT 0 2",
			"base; mk \"getent group fails\" REJECT 2 0",
			"base; : > \"$d/pp\"; mk \"empty getent passwd output rc 0\" REJECT 0 0",
			"base; : > \"$d/gg\"; mk \"empty getent group output rc 0\" REJECT 0 0",
			"base; printf '%s\\n' \"$gn:x:$g:\" \"dup:x:$g:mallory\" >> \"$d/gg\"; mk \"duplicate gid with members (getent group)\" REJECT 0 0",
			"base; printf '%s\\n' \"dup:x:$g:\" >> \"$d/gg\"; mk \"duplicate gid, no members (getent group)\" REJECT 0 0",
			"base; printf '%s\\n' \"$gn:x:$g:\" >> \"$d/eg\"; mk \"same-name duplicate gid entry (/etc/group only)\" REJECT 0 0",
			"base; printf '%s\\n' \"dup:x:$g:mallory\" >> \"$d/eg\"; mk \"duplicate gid with members (/etc/group only)\" REJECT 0 0",
			"base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/gg\"; mk \"supplementary member (getent group)\" REJECT 0 0",
			"base; printf '%s:x:%s:mallory\\n' \"$gn\" \"$g\" > \"$d/eg\"; mk \"supplementary member (/etc/group only)\" REJECT 0 0",
			"base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/pp\"; mk \"other user same primary gid (getent passwd)\" REJECT 0 0",
			"base; printf '%s\\n' \"mallory:x:4242:$g::/h:/bin/sh\" >> \"$d/ep\"; mk \"other user same primary gid (/etc/passwd only)\" REJECT 0 0",
			"base; rm \"$d/ep\"; mk \"/etc/passwd unreadable\" REJECT 0 0",
			"base; rm \"$d/eg\"; mk \"/etc/group unreadable\" REJECT 0 0",
			"base; printf '%s\\n' \"root:x:0:0::/r:/bin/sh\" > \"$d/pp\"; mk \"own passwd entry not enumerated (incomplete NSS)\" REJECT 0 0",
			"base; printf '%s\\n' \"root:x:0:\" > \"$d/gg\"; mk \"own group not enumerated\" REJECT 0 0",
			"# glibc fgetgrent/fgetpwent parse 01000, +1000, ' 1000', hex-free strtoul wrap etc. as gid 1000: every non-canonical or out-of-range gid field must REJECT",
			"hx=$(printf '%x' \"$g\"); big=$((g+4294967296))",
			"for z in \"0$g\" \"00$g\" \"+$g\" \" $g\" \"$g \" \"-1\" \"0x$hx\" \"0X$hx\" \"$big\" \"0$big\" \"$g.0\" \"\" \"0\\\\n\" \"$g$g$g$g$g$g\"; do",
			"  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/gg\"; mk \"noncanonical gid [$z] (getent group)\" REJECT 0 0",
			"  base; printf '%s\\n' \"evil:x:$z:mallory\" >> \"$d/eg\"; mk \"noncanonical gid [$z] (/etc/group only)\" REJECT 0 0",
			"  base; printf '%s\\n' \"evil:x:$z:\" >> \"$d/gg\"; mk \"noncanonical gid [$z] no members (getent group)\" REJECT 0 0",
			"  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/pp\"; mk \"noncanonical gid [$z] (getent passwd)\" REJECT 0 0",
			"  base; printf '%s\\n' \"mallory:x:4242:$z::/h:/bin/sh\" >> \"$d/ep\"; mk \"noncanonical gid [$z] (/etc/passwd only)\" REJECT 0 0",
			"done",
			"base; printf '%s\\n' \"nogroup:x:65534:\" \"big:x:4294967295:\" >> \"$d/gg\"; cp \"$d/gg\" \"$d/eg\"; printf '%s\\n' \"nobody:x:65534:65534::/n:/bin/sh\" >> \"$d/pp\"; cp \"$d/pp\" \"$d/ep\"; mk \"unrelated canonical gids still accepted\" ACCEPT 0 0",
			"echo ok",
		},
		"\n",
	)
}

// Execute the extracted `pgdecide`/`pgsafe` private-group fixture test script and skip cleanly if tool sources are absent.
// !caps: (!io !fs !exec)
func xatSecPgFixtures(linker any, cli any, td any) any {
	dir := alCat(td, "/pgfix")
	mk := sysExec([]any{"/bin/mkdir", "-m", "0700", "--", dir}, "")
	res := sysExec([]any{"/bin/sh", "-c", xatPgFixturesScript(), "_", linker, cli, dir}, "")
	if (!(alHead(mk) == 0)) {
		return "pgsafe fixtures: cannot create temp dir"
	} else if (alHead(res) == 77) {
		xatSkip(
			"tools/xa_xao_linker.aln and tools/xa_cli.aln sources",
			"XAO private-group pgsafe fixture tests",
			td,
		)
		return nil
	} else if (alHead(res) == 0) {
		return nil
	} else {
		return alCat("pgsafe fixtures: ", xatTrunc(alCat(alHead(alTail(res)), nth(2, res)), 400))
	}
}

// XAO cache trust: a private 0700 cache is accepted under 0775 ancestors ONLY when the group is the
// user's private group (no other members); world-writable non-sticky ancestors, 0755 leaves and
// symlinks are always refused. Group-writable acceptance is conditional on the host group layout.
// !caps: (!io !fs !exec)
func xatSecToolchainA15(cli any, comp any, td any, linker any) any {
	script := stringJoin(
		[]any{
			"set -eu",
			"cli=$(readlink -f -- \"$1\"); comp=$(readlink -f -- \"$2\"); cd \"$3\"; export PATH=/usr/bin:/bin",
			"mkdir -m 700 xao-trust; cd xao-trust",
			"printf '%s\\n' '(def answer () 42)' > input.aln",
			"b() { rm -rf out; \"$cli\" --compiler \"$comp\" --file input.aln --bin out/app --xao-cache \"$1\" > log 2>&1; }",
			"priv=$4",
			"mkdir -m 700 ok; b \"$PWD/ok/c\"; [ \"$(out/app --call answer)\" = 42 ]",
			"mkdir gw; chmod 775 gw",
			"if b \"$PWD/gw/c\"; then [ \"$priv\" = yes ] || [ \"$priv\" = unknown ] || { echo \"group-writable ancestor accepted although group is shared\" >&2; exit 1; }; else [ \"$priv\" = no ] || [ \"$priv\" = unknown ] || { echo \"private-group 0775 ancestor rejected\" >&2; cat log >&2; exit 1; }; fi",
			"mkdir ww; chmod 777 ww",
			"if b \"$PWD/ww/c\"; then echo \"world-writable non-sticky ancestor accepted\" >&2; exit 1; fi; [ ! -e out/app ]",
			"mkdir st; chmod 1777 st",
			"b \"$PWD/st/c\" || { echo \"sticky world-writable ancestor rejected\" >&2; cat log >&2; exit 1; }",
			"mkdir lf; chmod 755 lf",
			"if b \"$PWD/lf\"; then echo \"0755 cache directory accepted\" >&2; exit 1; fi",
			"ln -s ok sl",
			"if b \"$PWD/sl\"; then echo \"symlinked cache directory accepted\" >&2; exit 1; fi",
		},
		"\n",
	)
	priv := xatPrivateGroupP(linker, td)
	res := sysExec([]any{"/bin/sh", "-c", script, "_", cli, comp, td, priv}, "")
	if alEqual(priv, "unknown") {
		xatSkip(
			"tools/xa_xao_linker.aln source (private-group oracle returned unknown)",
			"XAO group-writable ancestor 0775 accept/reject expectation (both outcomes tolerated)",
			td,
		)
	}
	if (alHead(res) == 0) {
		return nil
	} else {
		return alCat("xao-cache trust: ", alHead(alTail(res)), nth(2, res))
	}
}

// Front-end/linker regressions (fix3-frontend): odd symbol names survive the XAO1 text link path (--xao-cache), the CLI
// import prescan sees |i\mport|, and --help exits 0 for alien-eval / alien-test.
// !caps: (!io !fs !exec)
func xatSecToolchainA16(cli any, comp any, evalBin any, td any, linker any) any {
	d := xatPathJoin(td, "a16")
	_m := sysExec([]any{"/bin/mkdir", "-m", "700", d}, "")
	_c := sysExec([]any{"/bin/mkdir", "-m", "700", xatPathJoin(d, "cache")}, "")
	_w1 := writeFile(
		xatPathJoin(d, "odd.aln"),
		"(def |a b| (x) (+ x 1))\n(def |t\tab| (x) (+ x 2))\n(def |nl\nx| (x) (+ x 3))\n(def || (x) (+ x 4))\n(def |a;b| (x) (+ x 5))\n(def |a\"q| (x) (+ x 6))\n(def |p#q| (x) (+ x 7))\n(def |c:d,e| (x) (+ x 8))\n(def |é%| (x) (+ x 9))\n(def |b\\\\s| (x) (+ x 10))\n(def |a\\\\b| (x) (+ x 11))\n(def main () (+ (|a b| 0) (+ (|t\tab| 0) (+ (|nl\nx| 0) (+ (|| 0) (+ (|a;b| 0) (+ (|a\"q| 0) (+ (|p#q| 0) (+ (|c:d,e| 0) (+ (|é%| 0) (+ (|b\\\\s| 0) (|a\\\\b| 0)))))))))))) \n",
	)
	_w2 := writeFile(xatPathJoin(d, "lib.aln"), "(module lib (def libfn (x) (+ x 100)) (export libfn))\n")
	_w3 := writeFile(
		xatPathJoin(d, "imp.aln"),
		"(|i\\mport| lib)\n(def main () !io (print (libfn 1)) 0)\n",
	)
	_w4 := writeFile(xatPathJoin(d, "dot.aln"), "(def f () (quote #(1 . 2)))\n(def main () (len (f)))\n")
	script := stringJoin(
		[]any{
			"export PATH=/usr/bin:/bin; cli=$(readlink -f -- \"$2\"); comp=$(readlink -f -- \"$3\"); ev=$(readlink -f -- \"$4\"); lk=$(readlink -f -- \"$5\"); cd \"$1\"",
			"\"$cli\" --compiler \"$comp\" --file odd.aln --xao-cache \"$PWD/cache\" --bin odd_x > log 2>&1 || { echo \"odd names via xao-cache failed\" >&2; cat log >&2; exit 1; }",
			"[ \"$(./odd_x --call main)\" = 66 ] || { echo \"odd names wrong result\" >&2; exit 1; }",
			"\"$cli\" --compiler \"$comp\" --file imp.aln --bin imp_x > log 2>&1 || { echo \"|i\\\\mport| prescan failed\" >&2; cat log >&2; exit 1; }",
			"[ \"$(./imp_x --call main | head -n 1)\" = 101 ] || { echo \"|i\\\\mport| wrong result\" >&2; exit 1; }",
			"if \"$cli\" --compiler \"$comp\" --file dot.aln --bin dot_x > log 2>&1; then echo \"dotted vector accepted\" >&2; exit 1; fi",
			"grep -q 'Dotted pair syntax not allowed inside vector literal' log || { echo \"dotted vector wrong message\" >&2; cat log >&2; exit 1; }",
			"\"$ev\" --help > log 2>&1 || { echo \"alien-eval --help nonzero\" >&2; exit 1; }",
			"grep -q Usage log || { echo \"alien-eval --help no usage\" >&2; exit 1; }",
			"\"$lk\" --help > log 2>&1 || { echo \"alien-link --help nonzero\" >&2; cat log >&2; exit 1; }",
			"grep -q Usage log || { echo \"alien-link --help no usage\" >&2; exit 1; }",
			"\"$lk\" -h > log 2>&1 || { echo \"alien-link -h nonzero\" >&2; exit 1; }",
			"if \"$lk\" --bogus-flag > log 2>&1; then echo \"alien-link unknown flag accepted\" >&2; exit 1; fi",
		},
		"\n",
	)
	res := sysExec([]any{"/bin/sh", "-c", script, "_", d, cli, comp, evalBin, linker}, "")
	if (alHead(res) == 0) {
		return nil
	} else {
		return alCat("front-end/link regression: ", alHead(alTail(res)), nth(2, res))
	}
}

// Phase 22: run toolchain security regressions A1-A16 plus private-group `pgsafe` fixtures.
// !caps: (!io !fs !exec)
func xatRunSecToolchain(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cli := alGet(cfg, "cli")
	e := xatFirstErr(
		[]any{
			xatSecToolchainA1(comp, td),
			xatSecToolchainA2(cli, comp, td),
			xatSecToolchainA3(cli, td),
			xatSecToolchainA4(comp, td),
			xatSecToolchainA5(cli),
			xatSecToolchainA6(cli, comp, td),
			xatSecToolchainA7(cli, td),
			xatSecToolchainA8(cli, td),
			xatSecToolchainA9(cli, td),
			xatSecToolchainA10(cli, td),
			xatSecToolchainA11(cli, td),
			xatSecToolchainA12(cli, td),
			xatSecToolchainA13(cli, td),
			xatSecToolchainA14(alGet(cfg, "linker"), comp, td),
			xatSecToolchainA15(cli, comp, td, alGet(cfg, "linker")),
			xatSecPgFixtures(alGet(cfg, "linker"), cli, td),
			xatSecToolchainA16(cli, comp, alGet(cfg, "eval"), td, alGet(cfg, "linker")),
		},
	)
	if (e == nil) {
		print(alCat("  [PASS] Security/toolchain (", alStr(xatMsSince(t0)), " ms): sys-exec-no-CWD-exec+CLI-absolute-tool-resolution+git-textconv-abs+mmap-file-snapshot+script-hygiene OK"))
		return nil
	} else {
		return e
	}
}

// Generic differential harness: compile a snippet at -O1 and -O2, check `ldd`/`objdump`, and assert `-O1 == -O2 == GC64K` against expected output.
// !caps: (!io !fs !exec)
func xatP14CheckParity(comp any, td any, stem any, srcStr any, entryFn any, expOut any, _unusedPure any, label any) (any, any) {
	lp := xatPathJoin(td, alCat(stem, ".aln"))
	bp1 := xatPathJoin(td, alCat(stem, "_o1_elf"))
	bp2 := xatPathJoin(td, alCat(stem, "_o2_elf"))
	e1 := "xa-compile-air-m4b-elf-packed"
	e2 := "xa-compile-air-m4b-elf-o2"
	writeFile(lp, srcStr)
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, e1, lp, bp1, alCat(label, " -O1")),
			xatCompileElf(comp, e2, lp, bp2, alCat(label, " -O2")),
		},
	)
	if (!(ce == nil)) {
		return ce, 0
	} else {
		eBin := xatFirstErr(
			[]any{
				xatCheckLddStatic(bp1, alCat(label, " -O1 ELF64")),
				xatCheckObjdumpElf(bp1, alCat(label, " -O1 ELF64")),
				xatCheckLddStatic(bp2, alCat(label, " -O2 ELF64")),
				xatCheckObjdumpElf(bp2, alCat(label, " -O2 ELF64")),
			},
		)
		if (!(eBin == nil)) {
			return eBin, 0
		} else {
			ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", entryFn}, "", alCat(label, " -O1 run"))
			if (ok1 == nil) {
				return out1, 0
			} else {
				ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", entryFn}, "", alCat(label, " -O2 run"))
				if (ok2 == nil) {
					return out2, 0
				} else {
					s1 := xatTrim(out1)
					s2 := xatTrim(out2)
					if ((!(expOut == nil)) && (!(alEqual(s1, expOut)))) {
						return alCat(label, " -O1 expected mismatch:\n  GOT=", s1, "\n  EXP=", expOut), 0
					} else if (!(alEqual(s1, s2))) {
						return alCat(label, " -O1 vs -O2 parity mismatch:\n  O1=", s1, "\n  O2=", s2), 0
					} else {
						ok1g, out1g, err1g := xatExecCheck(
	[]any{bp1, "--gc-size", "65536", "--call", entryFn},
	"",
	alCat(label, " -O1 GC64K"),
)
						if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), s1)))) {
							return alCat(label, " -O1 GC64K mismatch: ", out1g), 0
						} else {
							ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--gc-stats", "--call", entryFn},
	"",
	alCat(label, " -O2 GC64K"),
)
							if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), s1)))) {
								return alCat(label, " -O2 GC64K mismatch: ", out2g), 0
							} else {
								return nil, xatExtractIntAfter(err2g, "GC_COLLECTIONS=")
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 14A fixture testing L1-LUT byte scanners (`bytes-skip-ws`, `bytes-scan-atom`, `bytes-find-byte` over ASCII 0..127) and fast HAMT lookup.
func xatP14aSrc() any {
	return stringJoin(
		[]any{
			"(def- p14a-rep ((n i64) (s str) (acc list)) -> str",
			"  (if (fx<= n 0) (bytes-concat (reverse acc))",
			"    (p14a-rep (fx- n 1) s (cons s acc))))",
			"(def- p14a-is-ws ((c i64))",
			"  (or (fx= c 9) (or (fx= c 10) (or (fx= c 13) (fx= c 32)))))",
			"(def- p14a-is-delim ((c i64))",
			"  (or (p14a-is-ws c)",
			"      (or (fx= c 40) (or (fx= c 41) (or (fx= c 59) (or (fx= c 34) (or (fx= c 39) (or (fx= c 44) (fx= c 96)))))))))",
			"(def- p14a-ws-lens-loop ((ns list))",
			"  (if (null ns) t",
			"    (let* ((n (car ns))",
			"           (w-sp (p14a-rep n \" \" nil))",
			"           (w-tb (p14a-rep n \"\t\" nil))",
			"           (w-nl (p14a-rep n \"\n\" nil))",
			"           (w-cr (p14a-rep n \"\r\" nil))",
			"           (w-mx (cat (p14a-rep (fx/ n 4) \" \t\n\r\" nil) (p14a-rep (fxmod n 4) \" \" nil)))",
			"           (ok-all (and (fx= (bytes-skip-ws w-sp 0) n)",
			"                        (and (fx= (bytes-skip-ws w-tb 0) n)",
			"                             (and (fx= (bytes-skip-ws w-nl 0) n)",
			"                                  (and (fx= (bytes-skip-ws w-cr 0) n)",
			"                                       (fx= (bytes-skip-ws w-mx 0) n))))))",
			"           (ok-stp (and (fx= (bytes-skip-ws (cat w-sp \"!\") 0) n)",
			"                        (and (fx= (bytes-skip-ws (cat w-mx \"x   \") 0) n)",
			"                             (and (fx= (bytes-skip-ws (cat \"ab\" w-mx \"Z\") 2) (fx+ 2 n))",
			"                                  (fx= (bytes-skip-ws w-sp -7) n))))))",
			"      (if (and ok-all ok-stp) (p14a-ws-lens-loop (cdr ns)) nil))))",
			"(def- p14a-ws-ascii-loop ((c i64))",
			"  (if (fx>= c 128) t",
			"    (let* ((ch (bytes-byte c))",
			"           (exp1 (if (p14a-is-ws c) 1 0))",
			"           (exp2 (if (p14a-is-ws c) 19 18))",
			"           (s1 (cat ch \"abc\"))",
			"           (s2 (cat (p14a-rep 18 \" \" nil) ch \"z\")))",
			"      (if (and (fx= (bytes-skip-ws s1 0) exp1)",
			"               (fx= (bytes-skip-ws s2 0) exp2))",
			"        (p14a-ws-ascii-loop (fx+ c 1))",
			"        nil))))",
			"(def- p14a-scan-delims ((n i64) (atom str) (ds list))",
			"  (if (null ds) t",
			"    (let* ((d (car ds))",
			"           (s (cat atom (bytes-byte d) \"tail\")))",
			"      (if (fx= (bytes-scan-atom s 0) n)",
			"        (p14a-scan-delims n atom (cdr ds))",
			"        nil))))",
			"(def- p14a-scan-lens-loop ((ns list) (ds list))",
			"  (if (null ns) t",
			"    (let* ((n (car ns))",
			"           (atom (p14a-rep n \"a\" nil)))",
			"      (if (and (fx= (bytes-scan-atom atom 0) n)",
			"               (p14a-scan-delims n atom ds))",
			"        (p14a-scan-lens-loop (cdr ns) ds)",
			"        nil))))",
			"(def- p14a-scan-ascii-loop ((c i64))",
			"  (if (fx>= c 128) t",
			"    (let* ((ch (bytes-byte c))",
			"           (exp (if (p14a-is-delim c) 0 1))",
			"           (exp2 (if (p14a-is-delim c) 1 2))",
			"           (s1 (cat ch \" \"))",
			"           (s2 (cat \"a\" ch \" \")))",
			"      (if (and (fx= (bytes-scan-atom s1 0) exp)",
			"               (fx= (bytes-scan-atom s2 0) exp2))",
			"        (p14a-scan-ascii-loop (fx+ c 1))",
			"        nil))))",
			"(def- p14a-fill-sym ((i i64) (n i64) (m map)) -> map",
			"  (if (fx>= i n) m",
			"    (p14a-fill-sym (fx+ i 1) n (put m (sym (cat \"p14s-\" (str i))) (fx+ (fx* i 3) 7)))))",
			"(def- p14a-chk-sym ((i i64) (n i64) (m map))",
			"  (if (fx>= i n) t",
			"    (let ((k (sym (cat \"p14s-\" (str i))))",
			"          (exp (fx+ (fx* i 3) 7)))",
			"      (if (and (has m k) (and (map-has m k) (and (fx= (get m k) exp) (fx= (map-get m k) exp))))",
			"        (p14a-chk-sym (fx+ i 1) n m)",
			"        nil))))",
			"(def- p14a-chk-sym-miss ((i i64) (n i64) (m map))",
			"  (if (fx>= i n) t",
			"    (let ((k (sym (cat \"p14miss-\" (str i)))))",
			"      (if (and (null (has m k)) (and (null (map-has m k)) (and (null (get m k)) (null (map-get m k)))))",
			"        (p14a-chk-sym-miss (fx+ i 1) n m)",
			"        nil))))",
			"(def- p14a-fill-fx ((i i64) (n i64) (m map)) -> map",
			"  (if (fx>= i n) m",
			"    (p14a-fill-fx (fx+ i 1) n (put m i (fx- (fx* i 5) 11)))))",
			"(def- p14a-chk-fx ((i i64) (n i64) (m map))",
			"  (if (fx>= i n) t",
			"    (let ((exp (fx- (fx* i 5) 11)))",
			"      (if (and (has m i) (and (map-has m i) (and (fx= (get m i) exp) (fx= (map-get m i) exp))))",
			"        (p14a-chk-fx (fx+ i 1) n m)",
			"        nil))))",
			"(def p14a-run ()",
			"  (let* ((ws-ns '(0 1 2 3 4 5 15 16 17 31 32 33 64))",
			"         (ok-ws-lens (p14a-ws-lens-loop ws-ns))",
			"         (ok-ws-edge (and (fx= (bytes-skip-ws \"\" 0) 0)",
			"                          (and (fx= (bytes-skip-ws \"\" -3) 0)",
			"                               (and (fx= (bytes-skip-ws \"\" 5) 0)",
			"                                    (and (fx= (bytes-skip-ws \"   \" 3) 3)",
			"                                         (and (fx= (bytes-skip-ws \"   \" 9) 3)",
			"                                              (and (fx= (bytes-skip-ws (cat (bytes-byte 11) (bytes-byte 12) (bytes-byte 33) (bytes-byte 0)) 0) 0)",
			"                                                   (fx= (bytes-skip-ws \"xx  \t\ny\" 2) 6))))))))",
			"         (ok-ws-asc (p14a-ws-ascii-loop 0))",
			"         (delims '(32 9 10 13 40 41 59 34 39 44 96))",
			"         (at-ns '(0 1 2 3 4 5 7 8 9 15 16 17 33 64))",
			"         (ok-at-lens (p14a-scan-lens-loop at-ns delims))",
			"         (ok-at-edge (and (fx= (bytes-scan-atom \"\" 0) 0)",
			"                          (and (fx= (bytes-scan-atom \"abc def\" -5) 3)",
			"                               (and (fx= (bytes-scan-atom \"abc\" 3) 3)",
			"                                    (and (fx= (bytes-scan-atom \"abc\" 9) 3)",
			"                                         (and (fx= (bytes-scan-atom \"#+-_![]~;\" 0) 8)",
			"                                              (fx= (bytes-scan-atom \"ab cd(ef)\" 3) 5)))))))",
			"         (ok-at-asc (p14a-scan-ascii-loop 0))",
			"         (fb0 (cat \"X\" (p14a-rep 19 \"a\" nil)))",
			"         (fb1 (cat \"aX\" (p14a-rep 18 \"a\" nil)))",
			"         (fb15 (cat (p14a-rep 15 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))",
			"         (fb16 (cat (p14a-rep 16 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))",
			"         (fb17 (cat (p14a-rep 17 \"a\" nil) \"X\" (p14a-rep 4 \"a\" nil)))",
			"         (fb33 (cat (p14a-rep 33 \"a\" nil) \"X\"))",
			"         (ok-fb (and (fx= (bytes-find-byte fb0 0 88) 0)",
			"                     (and (fx= (bytes-find-byte fb1 0 88) 1)",
			"                          (and (fx= (bytes-find-byte fb15 0 88) 15)",
			"                               (and (fx= (bytes-find-byte fb16 0 88) 16)",
			"                                    (and (fx= (bytes-find-byte fb17 0 88) 17)",
			"                                         (and (fx= (bytes-find-byte fb33 0 88) 33)",
			"                                              (and (fx= (bytes-find-byte \"abac\" 1 97) 2)",
			"                                                   (and (fx= (bytes-find-byte \"abcde\" -4 99) 2)",
			"                                                        (and (fx= (bytes-find-byte (cat \"abc\" (bytes-byte 0) \"d\") 0 0) 3)",
			"                                                             (and (fx= (bytes-find-byte \"abcd\" 0 90) -1)",
			"                                                                  (and (fx= (bytes-find-byte (p14a-rep 20 \"a\" nil) 0 90) -1)",
			"                                                                       (and (fx= (bytes-find-byte \"\" 0 97) -1)",
			"                                                                            (and (fx= (bytes-find-byte \"abc\" 3 97) -1)",
			"                                                                                 (fx= (bytes-find-byte \"abc\" 9 97) -1)))))))))))))))",
			"         (msym (p14a-fill-sym 0 550 (map)))",
			"         (ok-sym (and (fx= (len msym) 550) (and (p14a-chk-sym 0 550 msym) (p14a-chk-sym-miss 0 50 msym))))",
			"         (mfx (put (put (put (p14a-fill-fx -50 150 (map)) 1000000 77) -500 -33) -999999 88))",
			"         (ok-fx (and (p14a-chk-fx -50 150 mfx)",
			"                     (and (fx= (get mfx 0) -11)",
			"                          (and (fx= (map-get mfx -1) -16)",
			"                               (and (fx= (map-get mfx -500) -33)",
			"                                    (and (fx= (get mfx 1000000) 77)",
			"                                         (and (fx= (map-get mfx -999999) 88)",
			"                                              (and (null (has mfx 999)) (null (map-has mfx -999))))))))))",
			"         (k-str (cat \"foo\" \"\"))",
			"         (k-pair (cons 1 (cons 2 nil)))",
			"         (mmix (put (put (put (put (put (put (put (map) 'foo 'sym-v) k-str 'str-v) 0 'zero-i) (f64 0) 'zero-f) nil 'nil-v) t 't-v) k-pair 'pair-v))",
			"         (ok-mix (and (eq (get mmix 'foo) 'sym-v)",
			"                      (and (eq (map-get mmix \"foo\") 'str-v)",
			"                           (and (not (eq (get mmix 'foo) (get mmix \"foo\")))",
			"                                (and (eq (get mmix 0) 'zero-i)",
			"                                     (and (eq (get mmix (f64 0)) 'zero-f)",
			"                                          (and (eq (get mmix nil) 'nil-v)",
			"                                               (and (eq (get mmix t) 't-v)",
			"                                                    (and (not (eq (get mmix 0) (get mmix (f64 0))))",
			"                                                         (and (not (eq (get mmix 0) (get mmix nil)))",
			"                                                              (and (not (eq (get mmix (f64 0)) (get mmix nil)))",
			"                                                                   (and (eq (get mmix '(1 2)) 'pair-v)",
			"                                                                        (and (has mmix 0) (and (has mmix nil) (and (has mmix \"foo\") (null (has mmix \"bar\"))))))))))))))))))",
			"    (list ok-ws-lens ok-ws-edge ok-ws-asc ok-at-lens ok-at-edge ok-at-asc ok-fb ok-sym ok-fx ok-mix)))",
		},
		"\n",
	)
}

// Return the Phase 14B HAMT FBIP fixture testing 1050 sym/int inserts, overwrites, mixed R/W, mid-linear eval order, escape CoW, and old-gen fallback.
func xatP14bSrc() any {
	return stringJoin(
		[]any{
			"(def- p14b-build-sym ((i i64) (n i64) (m map)) -> map",
			"  (if (fx>= i n) m",
			"    (p14b-build-sym (fx+ i 1) n (put m (sym (cat \"b14s-\" (str i))) (fx+ i 1)))))",
			"(def- p14b-build-int ((i i64) (n i64) (m map)) -> map",
			"  (if (fx>= i n) m",
			"    (p14b-build-int (fx+ i 1) n (map-put m (fx- i 200) (fx* i 3)))))",
			"(def- p14b-ovw-diff ((i i64) (n i64) (m map)) -> map",
			"  (if (fx>= i n) m",
			"    (p14b-ovw-diff (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))",
			"(def- p14b-ovw-same ((i i64) (n i64) (m map)) -> map",
			"  (if (fx>= i n) m",
			"    (p14b-ovw-same (fx+ i 1) n (put m i (fx+ (fx* i 10) 7)))))",
			"(def- p14b-chk-int ((i i64) (n i64) (m map) (mul i64) (add i64))",
			"  (if (fx>= i n) t",
			"    (if (fx= (get m i) (fx+ (fx* i mul) add))",
			"      (p14b-chk-int (fx+ i 1) n m mul add)",
			"      nil)))",
			"(def- p14b-chk-sym ((i i64) (n i64) (m map))",
			"  (if (fx>= i n) t",
			"    (if (fx= (get m (sym (cat \"b14s-\" (str i)))) (fx+ i 1))",
			"      (p14b-chk-sym (fx+ i 1) n m)",
			"      nil)))",
			"(def- p14b-rw-loop ((i i64) (n i64) (m map) (acc i64))",
			"  (if (fx>= i n)",
			"    (values m acc)",
			"    (let* ((k (fxmod i 50))",
			"           (h1 (if (and (has m k) (map-has m k)) 1 0))",
			"           (v1 (if (fx= h1 1) (fx+ (get m k) (map-get m k)) 0))",
			"           (cl (fx+ (len m) (map-len m))))",
			"      (p14b-rw-loop (fx+ i 1) n (put m k (fx+ i 100)) (fx+ acc (fx+ h1 (fx+ v1 cl)))))))",
			"(def- p14b-mid-lin (xs m i) !io",
			"  (if (null xs) m",
			"    (p14b-mid-lin (let ((_ (print \"L\"))) (cdr xs))",
			"                  (put m (let ((_ (print \"K\"))) (car xs)) (let ((_ (print \"V\"))) i))",
			"                  (let ((_ (print \"R\"))) (fx+ i 1)))))",
			"(def- p14b-helper-live (m k)",
			"  (if (fx<= k 0) m",
			"    (p14b-helper-live (put m k (fx* k 10)) (fx- k 1))))",
			"(def- p14b-esc-cons (m k)",
			"  (if (fx<= k 0) (cons m k)",
			"    (p14b-esc-cons (put m k k) (fx- k 1))))",
			"(def- p14b-nonread-sink (x) (pairp x))",
			"(def- p14b-esc-call (m k)",
			"  (if (fx<= k 0) m",
			"    (let ((_ (p14b-nonread-sink m)))",
			"      (p14b-esc-call (put m k k) (fx- k 1)))))",
			"(def- p14b-make-seq (i n acc)",
			"  (if (fx>= i n) (reverse acc) (p14b-make-seq (fx+ i 1) n (cons i acc))))",
			"(def p14b-run () !io",
			"  (let* ((msym (p14b-build-sym 0 1050 (map)))",
			"         (mint (p14b-build-int 0 1050 (make-map)))",
			"         (mov0 (p14b-build-int 0 200 (map)))",
			"         (mov1 (p14b-ovw-diff 0 200 (p14b-ovw-diff -200 0 (p14b-ovw-same -200 0 mov0))))",
			"         (mov2 (p14b-ovw-same 0 200 mov1))",
			"         (mlog (p14b-mid-lin '(a b) (map) 10))",
			"         (m0 (put (put (map) 'a 1) 'b 2))",
			"         (m1 (p14b-helper-live m0 40))",
			"         (m2 (put (map) 'x 99))",
			"         (ec1 (p14b-esc-cons m2 10))",
			"         (ec2 (p14b-esc-cons (map) 10))",
			"         (ec3 (p14b-esc-call m2 10))",
			"         (e0 (map))",
			"         (e1 (put e0 'k 123)))",
			"    (bind (mrw acc-rw) (p14b-rw-loop 0 200 (make-map) 0)",
			"      (list (len msym) (p14b-chk-sym 0 1050 msym)",
			"            (len mint) (fx= (get mint -200) 0) (fx= (get mint 849) 3147)",
			"            (len mov1) (len mov2) (p14b-chk-int 0 200 mov2 10 7)",
			"            (len mrw) acc-rw (get mrw 49)",
			"            (len mlog) (get mlog 'a) (get mlog 'b)",
			"            (len m0) (get m0 'a) (get m0 'b) (null (has m0 10)) (len m1) (get m1 40)",
			"            (len m2) (get m2 'x) (null (has m2 5)) (len (car ec1)) (cdr ec1) (len (car ec2)) (len ec3)",
			"            (len e0) (len e1) (get e1 'k) (len (map)) (len (make-map))))))",
		},
		"\n",
	)
}

// Return the Phase 14C 4x-unrolled AVX2+FMA3 `f64-vec-axpy` fixture sweeping vector lengths 0..65 (both pure and FBIP).
func xatP14cAxpySrc() any {
	return stringJoin(
		[]any{
			"(def- p14c-seq ((i i64) (n i64) (base f64) (acc list)) -> list",
			"  (if (fx>= i n) (reverse acc)",
			"    (p14c-seq (fx+ i 1) n base (cons (f64+ base (f64 i)) acc))))",
			"(def- p14c-fbip-axpy ((i i64) (n i64) (a f64) (x f64-vec) (y f64-vec)) -> f64-vec",
			"  (if (fx>= i n) y",
			"    (p14c-fbip-axpy (fx+ i 1) n a x (f64-vec-axpy a x y))))",
			"(def- p14c-check-axpy-len ((n i64))",
			"  (let* ((vx (f64-vec-from-list (p14c-seq 0 n (f64 1) nil)))",
			"         (vy (f64-vec-from-list (p14c-seq 0 n (f64 2) nil)))",
			"         (vp (f64-vec-axpy (f64 3) vx vy))",
			"         (vf (p14c-fbip-axpy 0 10 (f64 2) vx (f64-vec-from-list (p14c-seq 0 n (f64 0) nil))))",
			"         (sx (fx/ (fx* n (fx+ n 1)) 2))",
			"         (sy (fx+ sx n))",
			"         (exp-p (fx+ (fx* 3 sx) sy))",
			"         (exp-f (fx- (fx* 21 sx) n)))",
			"    (list n",
			"          (fx= (f64->int (f64-vec-sum vp)) exp-p)",
			"          (fx= (f64->int (f64-vec-sum vy)) sy)",
			"          (fx= (f64->int (f64-vec-sum vf)) exp-f)",
			"          (if (fx> n 0) (f64->int (f64-vec-ref vp 0)) 0)",
			"          (if (fx> n 0) (f64->int (f64-vec-ref vp (fx- n 1))) 0)",
			"          (if (fx> n 0) (f64->int (f64-vec-ref vf (fx- n 1))) 0))))",
			"(def- p14c-axpy-loop ((ns list) (acc list)) -> list",
			"  (if (null ns) (reverse acc)",
			"    (p14c-axpy-loop (cdr ns) (cons (p14c-check-axpy-len (car ns)) acc))))",
			"(def p14c-axpy-run ()",
			"  (p14c-axpy-loop '(0 1 2 3 4 7 8 15 16 17 31 32 33 48 63 64 65) nil))",
		},
		"\n",
	)
}

// Return the Phase 14C -O2 loop-inversion and 4x-unroll fixture (ascending, descending, negative bounds, `i`-dependent f64, and `vec3` LICM).
func xatP14cUnrollSrc() any {
	return stringJoin(
		[]any{
			"(struct p14v3 (x f64) (y f64) (z f64))",
			"(def- p14u-asc-lt ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx< i n) (p14u-asc-lt (fx+ i 1) n (fx+ acc i)) acc))",
			"(def- p14u-asc-ge ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc (p14u-asc-ge (fx+ i 1) n (fx+ acc (fx+ i 3)))))",
			"(def- p14u-desc-gt ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx> i n) (p14u-desc-gt (fx- i 1) n (fx+ acc i)) acc))",
			"(def- p14u-desc-le ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx<= i n) acc (p14u-desc-le (fx- i 1) n (fx+ acc 5))))",
			"(def- p14u-const9 ((i i64) (acc i64)) -> i64",
			"  (if (fx>= i 9) acc (p14u-const9 (fx+ i 1) (fx+ acc i))))",
			"(def- p14u-const1000 ((i i64) (acc i64)) -> i64",
			"  (if (fx< i 1000) (p14u-const1000 (fx+ i 1) (fx+ acc 2)) acc))",
			"(def- p14u-desc-const0 ((i i64) (acc i64)) -> i64",
			"  (if (fx<= i 0) acc (p14u-desc-const0 (fx- i 1) (fx+ acc i))))",
			"(def- p14u-idep-f64 ((i i64) (n i64) (acc f64)) -> f64",
			"  (if (fx>= i n) acc (p14u-idep-f64 (fx+ i 1) n (f64+ acc (f64 i)))))",
			"(def- p14u-v3-licm ((i i64) (n i64) (v p14v3) (acc f64)) -> f64",
			"  (if (fx>= i n) acc",
			"    (p14u-v3-licm (fx+ i 1) n v (f64+ acc (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v)))))))",
			"(def- p14u-v3-flat ((i i64) (n i64) (c f64) (acc f64)) -> f64",
			"  (if (fx>= i n) acc (p14u-v3-flat (fx+ i 1) n c (f64+ acc c))))",
			"(def- p14u-counts-loop ((ns list) (acc list)) -> list",
			"  (if (null ns) (reverse acc)",
			"    (let ((n (car ns)))",
			"      (p14u-counts-loop (cdr ns)",
			"        (cons (list n",
			"                    (p14u-asc-lt 0 n 0)",
			"                    (p14u-asc-ge 0 n 0)",
			"                    (p14u-desc-gt n 0 0)",
			"                    (p14u-desc-le n 0 0)",
			"                    (f64->int (p14u-idep-f64 0 n (f64 0))))",
			"              acc)))))",
			"(def p14c-unroll-run ()",
			"  (let ((v (make-p14v3 (f64 2) (f64 3) (f64 4)))",
			"        (big-lo (- 0 100000000000))",
			"        (big-hi (- 0 99999999990)))",
			"    (list",
			"      (p14u-counts-loop '(0 1 2 3 4 5 7 8 9 1000) nil)",
			"      (p14u-const9 0 0)",
			"      (p14u-const1000 0 0)",
			"      (p14u-desc-const0 9 0)",
			"      (p14u-asc-lt -5 2 0)",
			"      (p14u-asc-ge -10 -1 0)",
			"      (p14u-desc-gt -1 -10 0)",
			"      (p14u-asc-lt 5 2 42)",
			"      (p14u-desc-gt -5 2 42)",
			"      (p14u-asc-lt (fx- 0 100) 100 0)",
			"      (p14u-asc-ge (fx- 0 100) 101 0)",
			"      (p14u-asc-lt 268435450 268435455 0)",
			"      (p14u-asc-ge big-lo big-hi 0)",
			"      (f64->int (p14u-v3-licm 0 1000 v (f64 0)))",
			"      (f64->int (p14u-v3-flat 0 1000 (f64+ (p14v3-x v) (f64* (p14v3-y v) (p14v3-z v))) (f64 0))))))",
		},
		"\n",
	)
}

// Return the Phase 14C `pmap` arena-reset fixture running 4 rounds of 32 concurrent allocating map/list jobs plus edge sizes.
func xatP14cPmapSrc() any {
	return stringJoin(
		[]any{
			"(def- p14p-iota ((i i64) (n i64) (acc list)) -> list",
			"  (if (fx>= i n) (reverse acc) (p14p-iota (fx+ i 1) n (cons i acc))))",
			"(def- p14p-mklist ((i i64) (n i64) (v i64) (acc list)) -> list",
			"  (if (fx>= i n) acc (p14p-mklist (fx+ i 1) n v (cons (fx+ v i) acc))))",
			"(def- p14p-sumlist ((xs list) (acc i64)) -> i64",
			"  (if (null xs) acc (p14p-sumlist (cdr xs) (fx+ acc (car xs)))))",
			"(def- p14p-mkmap ((i i64) (n i64) (seed i64) (m map)) -> map",
			"  (if (fx>= i n) m (p14p-mkmap (fx+ i 1) n seed (put m (sym (cat \"pmk-\" (str i))) (fx+ seed i)))))",
			"(def- p14p-job ((r i64) (x i64))",
			"  (let* ((xs (p14p-mklist 0 80 (fx+ (fx* r 100) x) nil))",
			"         (s (p14p-sumlist xs 0))",
			"         (m (p14p-mkmap 0 32 x (map)))",
			"         (sy (sym (cat \"pmjob-\" (str r) \"-\" (str x))))",
			"         (v (get m 'pmk-17)))",
			"    (list x (len xs) s (len m) v (symbolp sy))))",
			"(def- p14p-rounds ((r i64) (nr i64) (jobs list) (acc list)) -> list !actors",
			"  (if (fx>= r nr) (reverse acc)",
			"    (let ((res (pmap (lambda (x) (p14p-job r x)) jobs)))",
			"      (p14p-rounds (fx+ r 1) nr jobs (cons res acc)))))",
			"(def- p14p-row-add100 (row) (if (null row) nil (cons (fx+ (car row) 100) (p14p-row-add100 (cdr row)))))",
			"(def p14c-pmap-run () !actors",
			"  (let* ((jobs (p14p-iota 0 32 nil))",
			"         (r4 (p14p-rounds 0 4 jobs nil))",
			"         (p1 (pmap (lambda (x) (fx* x 3)) '(14)))",
			"         (p0 (pmap (lambda (x) (fx* x 3)) nil))",
			"         (pn (pmap p14p-row-add100",
			"                   '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))))",
			"    (list (len r4) (car r4) (nth 3 r4) p1 p0 pn)))",
		},
		"\n",
	)
}

// Return expected output for the Phase 14C `axpy` length sweep (0..65).
func xatP14AxpyExp() any {
	return alCat("(", "(0 t t t 0 0 0) (1 t t t 5 5 20) (2 t t t 5 9 41) (3 t t t 5 13 62)", " (4 t t t 5 17 83) (7 t t t 5 29 146) (8 t t t 5 33 167)", " (15 t t t 5 61 314) (16 t t t 5 65 335) (17 t t t 5 69 356)", " (31 t t t 5 125 650) (32 t t t 5 129 671) (33 t t t 5 133 692)", " (48 t t t 5 193 1007) (63 t t t 5 253 1322) (64 t t t 5 257 1343)", " (65 t t t 5 261 1364))")
}

// Return expected output for the Phase 14C -O2 loop-unroll fixture.
func xatP14UnrollExp() any {
	return alCat("(", "((0 0 0 0 0 0) (1 0 3 1 5 0) (2 1 7 3 10 1) (3 3 12 6 15 3)", " (4 6 18 10 20 6) (5 10 25 15 25 10) (7 21 42 28 35 21)", " (8 28 52 36 40 28) (9 36 63 45 45 36) (1000 499500 502500 500500 5000 499500))", " 36 2000 45 -14 -27 -45 42 42 -100 603 1342177260 -999999999925 14000 14000)")
}

// Compute expected per-worker tuple strings for one 32-job round of `p14c-pmap-run`.
func xatP14PmapRoundExpLoop(r any, i any, acc any) any {
	if (i >= 32) {
		return stringJoin(reverse(acc), " ")
	} else {
		s := alWrap((alWrap((80 * alWrap((alWrap((r * 100)) + i)))) + 3160))
		return xatP14PmapRoundExpLoop(
			r,
			alWrap((i + 1)),
			alCons(alCat("(", alStr(i), " 80 ", alStr(s), " 32 ", alStr(alWrap((i + 17))), " t)"), acc),
		)
	}
}

// Return the full expected output string for `p14c-pmap-run`.
func xatP14PmapExp() any {
	return alCat("(4 (", xatP14PmapRoundExpLoop(0, 0, nil), ") (", xatP14PmapRoundExpLoop(3, 0, nil), ") ", "(42) nil ((101 102 103 104) (105 106 107 108) (109 110 111 112) (113 114 115 116)))")
}

// Return the expected output (including `L/K/V/R` evaluation-order trace) for `p14b-run`.
func xatP14bExp() any {
	return alCat("L\nK\nV\nR\nL\nK\nV\nR\n", "(1050 t 1050 t t 400 400 t 50 69950 299 2 10 11 2 1 2 t 42 400 1 99 t 11 0 10 11 0 1 123 0 0)")
}

// Return the Phase 14D fixture testing FBIP aliasing safety across exported functions and `funcall` call sites.
func xatP14dExportFbipSrc() any {
	return stringJoin(
		[]any{
			"(export p14-exp-helper p14-exp-map-fn p14-exp-vhelper p14-exp-vec-fn p14d-exp-run)",
			"(def- p14-exp-helper (m n)",
			"  (if (fx<= n 0) m (p14-exp-helper (put m n n) (fx- n 1))))",
			"(def- p14-exp-map-fn (m n)",
			"  (if (fx<= n 0) m (p14-exp-map-fn (put m n n) (fx- n 1))))",
			"(def- p14-exp-vhelper ((v i64-vec) (i i64)) -> i64-vec",
			"  (if (fx<= i 0) v (p14-exp-vhelper (i64-vec-set v i (fx* i 100)) (fx- i 1))))",
			"(def- p14-exp-vec-fn ((v i64-vec) (i i64)) -> i64-vec",
			"  (if (fx<= i 0) v (p14-exp-vec-fn (i64-vec-set v i (fx* i 100)) (fx- i 1))))",
			"(def p14d-exp-call-fresh ()",
			"  (list (len (p14-exp-map-fn (map) 3))",
			"        (i64-vec-sum (p14-exp-vec-fn (i64-vec-make 4 7) 2))))",
			"(def p14d-exp-run ()",
			"  (let* ((fr (p14d-exp-call-fresh))",
			"         (mf (p14-exp-helper (map) 3))",
			"         (m0 (put (map) 1 10))",
			"         (m1 (p14-exp-helper m0 2))",
			"         (m2 (put (map) 1 55))",
			"         (m2r (funcall p14-exp-map-fn m2 2))",
			"         (vf (p14-exp-vhelper (i64-vec-make 4 7) 2))",
			"         (v0 (i64-vec-make 4 7))",
			"         (v1 (p14-exp-vhelper v0 2))",
			"         (v2 (i64-vec-make 4 7))",
			"         (v2r (funcall p14-exp-vec-fn v2 2)))",
			"    (list fr",
			"          (len mf) (get mf 3)",
			"          (len m0) (get m0 1) (null (has m0 2))",
			"          (len m1) (get m1 1) (get m1 2)",
			"          (len m2) (get m2 1) (null (has m2 2))",
			"          (len m2r) (get m2r 1) (get m2r 2)",
			"          (i64-vec-sum vf)",
			"          (i64-vec-sum v0) (i64-vec-ref v0 1) (i64-vec-ref v0 2)",
			"          (i64-vec-sum v1) (i64-vec-ref v1 1) (i64-vec-ref v1 2)",
			"          (i64-vec-sum v2) (i64-vec-ref v2 1) (i64-vec-ref v2 2)",
			"          (i64-vec-sum v2r) (i64-vec-ref v2r 1) (i64-vec-ref v2r 2))))",
		},
		"\n",
	)
}

// Return the Phase 14D fixture testing `=`/`eq`/`equal` TCO, leaf `let` register preservation across calls, and deep `xmm8+` f64 expressions.
func xatP14dTcoLeafF64Src() any {
	return stringJoin(
		[]any{
			"(def- p14-fx-eq-loop ((i i64) (acc i64)) -> i64",
			"  (if (fx= 10 i) (p14-fx-eq-loop (fx+ i 1) (fx+ acc 1)) acc))",
			"(def- p14-num-eq-loop ((i i64) (acc i64)) -> i64",
			"  (if (= 10 i) (p14-num-eq-loop (fx+ i 1) (fx+ acc 1)) acc))",
			"(def- p14-eq-loop ((i i64) (acc i64)) -> i64",
			"  (if (eq 10 i) (p14-eq-loop (fx+ i 1) (fx+ acc 1)) acc))",
			"(def- p14-equal-loop ((i i64) (acc i64)) -> i64",
			"  (if (equal 10 i) (p14-equal-loop (fx+ i 1) (fx+ acc 1)) acc))",
			"(def- p14-fx-eq-until ((i i64) (acc i64)) -> i64",
			"  (if (fx= 10 i) acc (p14-fx-eq-until (fx+ i 1) (fx+ acc i))))",
			"(def- p14-leaf-let ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx< i n)",
			"    (p14-leaf-let (fx+ i 1) n (fx+ acc (let ((y (fx+ i 1))) y)))",
			"    acc))",
			"(def- p14-leaf-caller ((seed i64))",
			"  (let* ((k1 (fx+ seed 10))",
			"         (k2 (fx+ seed 20))",
			"         (k3 (fx+ seed 30))",
			"         (k4 (fx+ seed 40))",
			"         (k5 (fx+ seed 50))",
			"         (k6 (fx+ seed 60))",
			"         (k7 (fx+ seed 70))",
			"         (k8 (fx+ seed 80))",
			"         (hm (put (put (map) 'a k1) 'z k8))",
			"         (s1 (p14-leaf-let 0 20 0))",
			"         (s2 (p14-leaf-let 1 21 0)))",
			"    (list s1 s2 k1 k2 k3 k4 k5 k6 k7 k8 (len hm) (get hm 'z))))",
			"(def- p14-f64-deep ((i i64) (a f64) (b f64) (c f64)) -> f64",
			"  (if (fx<= i 0)",
			"    (f64+ a (f64+ b c))",
			"    (p14-f64-deep (fx- i 1)",
			"                  (f64+ a (f64 1))",
			"                  (f64+ b (f64 2))",
			"                  (f64+ (f64 1) (f64+ (f64 2) (f64+ (f64 3) (f64+ (f64 4) (f64+ (f64 5) (f64+ (f64 6) a)))))))))",
			"(def p14d-tco-run ()",
			"  (list",
			"    (p14-fx-eq-loop 0 0) (p14-fx-eq-loop 10 0)",
			"    (p14-num-eq-loop 0 0) (p14-num-eq-loop 10 0)",
			"    (p14-eq-loop 0 0) (p14-eq-loop 10 0)",
			"    (p14-equal-loop 0 0) (p14-equal-loop 10 0)",
			"    (p14-fx-eq-until 0 0) (p14-fx-eq-until 10 7)",
			"    (p14-leaf-caller 7)",
			"    (f64->int (p14-f64-deep 5 (f64 10) (f64 20) (f64 30)))",
			"    (f64->int (p14-f64-deep 100 (f64 10) (f64 20) (f64 30)))))",
		},
		"\n",
	)
}

// Return the Phase 14D fixture verifying `pmap` worker exceptions propagate cleanly through `xa-try` without poisoning subsequent `pmap` calls.
func xatP14dPmapTrySrc() any {
	return stringJoin(
		[]any{
			"(def p14d-pmap-try-run () (!try !actors)",
			"  (let* ((e1 (xa-try (lambda () (pmap (lambda (x) (if (= x 0) (error \"boom\") x)) (list 0 1 2 3)))))",
			"         (ok-e1 (and (vecp e1) (and (eq (at e1 0) 'err) (and (stringp (at e1 1)) (fx>= (string-find (at e1 1) \"boom\" 0) 0)))))",
			"         (r1 (pmap (lambda (x) (+ x 10)) (list 1 2 3 4)))",
			"         (e2 (xa-try (lambda () (pmap (lambda (x) (if (= x 5) (error \"boom2\") x)) (list 0 1 2 3 4 5 6 7)))))",
			"         (ok-e2 (and (vecp e2) (and (eq (at e2 0) 'err) (and (stringp (at e2 1)) (fx>= (string-find (at e2 1) \"boom2\" 0) 0)))))",
			"         (r2 (pmap (lambda (x) (fx* x 2)) '(5 6 7 8))))",
			"    (list ok-e1 r1 ok-e2 r2)))",
		},
		"\n",
	)
}

// Locate `bench/mini_alien.aln` relative to CWD or the source directory for Phase 14D `parse-audit` testing.
// !caps: !fs-ro
func xatFindMiniAlien(cfg any) any {
	dir := alGet(cfg, "dir")
	p1 := "bench/mini_alien.aln"
	p2 := xatPathJoin(xatDirname(dir), "bench/mini_alien.aln")
	if alTruthy(xatStatExists(p1)) {
		return p1
	} else if alTruthy(xatStatExists(p2)) {
		return p2
	} else {
		return nil
	}
}

// Run compiled `mini_alien` `parse-audit` on valid and errored fixtures and verify expected issue counts.
// !caps: !exec
func xatP14dMiniAuditRun(bin any, okLp any, errLp any, label any) (any, any) {
	ok1, out1, err1 := xatExecCheck([]any{bin, "parse-audit", okLp}, "", alCat(label, " ok"))
	if (ok1 == nil) {
		return out1, ""
	} else {
		ok2, out2, err2 := xatExecCheck([]any{bin, "parse-audit", errLp}, "", alCat(label, " err"))
		if (ok2 == nil) {
			return out2, ""
		} else {
			s1 := xatTrim(out1)
			s2 := xatTrim(out2)
			if ((!(alTruthy(xatContains(s1, "AUDIT defuns=4 forms=5 ")))) ||
				(!(alTruthy(xatContains(s1, " issues=0"))))) {
				return alCat(label, " ok mismatch: ", s1), ""
			} else if ((!(alTruthy(xatContains(s2, "AUDIT defuns=2 forms=2 ")))) ||
				(!(alTruthy(xatContains(s2, " issues=1"))))) {
				return alCat(label, " err mismatch: ", s2), ""
			} else {
				return nil, alCat(s1, "\n", s2)
			}
		}
	}
}

// Compile `bench/mini_alien.aln` at -O1/-O2, check `ldd`/`objdump`, and verify identical `parse-audit` results.
// !caps: (!io !fs !exec)
func xatCheckP14dMiniAlien(cfg any, td any) (any, any) {
	maSrc := xatFindMiniAlien(cfg)
	if (maSrc == nil) {
		return "Phase14D-mini-alien could not locate bench/mini_alien.aln", 0
	} else {
		comp := alGet(cfg, "compiler")
		bp1 := xatPathJoin(td, "p14d_ma_o1")
		bp2 := xatPathJoin(td, "p14d_ma_o2")
		okLp := xatPathJoin(td, "p14d_audit_ok.aln")
		errLp := xatPathJoin(td, "p14d_audit_err.aln")
		okSrc := stringJoin(
			[]any{
				"(defvar g-redef 10)",
				"(def g-redef (a) a)",
				"(def + (a) a)",
				"(def cond (a) a)",
				"(def p14-ok ()",
				"  (let (x)",
				"    (let ((a 1) b (e))",
				"      (let* (c (d c))",
				"        (let ((g))",
				"          (cond (t (+ (g-redef (list x a b c d e g))))))))))",
			},
			"\n",
		)
		errSrc := "(def + (a) a)\n(def p14-err () (+ 1 2))\n"
		writeFile(okLp, okSrc)
		writeFile(errLp, errSrc)
		ce := xatFirstErr(
			[]any{
				xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", maSrc, bp1, "Phase14D-mini-alien -O1"),
				xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", maSrc, bp2, "Phase14D-mini-alien -O2"),
			},
		)
		if (!(ce == nil)) {
			return ce, 0
		} else {
			eb := xatFirstErr(
				[]any{
					xatCheckLddStatic(bp1, "Phase14D-mini-alien -O1 ELF64"),
					xatCheckObjdumpElf(bp1, "Phase14D-mini-alien -O1 ELF64"),
					xatCheckLddStatic(bp2, "Phase14D-mini-alien -O2 ELF64"),
					xatCheckObjdumpElf(bp2, "Phase14D-mini-alien -O2 ELF64"),
				},
			)
			if (!(eb == nil)) {
				return eb, 0
			} else {
				e1, res1 := xatP14dMiniAuditRun(bp1, okLp, errLp, "Phase14D-mini-alien -O1")
				if (!(e1 == nil)) {
					return e1, 0
				} else {
					e2, res2 := xatP14dMiniAuditRun(bp2, okLp, errLp, "Phase14D-mini-alien -O2")
					if (!(e2 == nil)) {
						return e2, 0
					} else if (!(alEqual(res1, res2))) {
						return alCat("Phase14D-mini-alien -O1 != -O2:\n", res1, "\nvs\n", res2), 0
					} else {
						return nil, 0
					}
				}
			}
		}
	}
}

// Return Phase 14D R2 regression fixture: shadowed `slice`/`car`/`cdr` FBIP leak guards and slice-OOB error precedence over `Not a map`.
func xatP14dR2Src() any {
	return stringJoin(
		[]any{
			"(def- p14d-r2-slice-inner ()",
			"  (let ((sl (slice \"abcdef\" 0 3)))",
			"    (let ((slice (lambda (s i j) \"HIJACK\")))",
			"      sl)))",
			"(def- p14d-r2-slice-sib ()",
			"  (let ((sl (slice \"abcdef\" 0 3))",
			"        (slice (lambda (s i j) \"HIJACK\")))",
			"    sl))",
			"(def- p14d-r2-slice-letstar ()",
			"  (let* ((sl (slice \"abcdef\" 0 3))",
			"         (slice (lambda (s i j) \"HIJACK\")))",
			"    sl))",
			"(def- p14d-r2-leak-pure (xs flag acc)",
			"  (if (null xs)",
			"    acc",
			"    (if flag",
			"      (let ((car (lambda (p) p)))",
			"        (let ((stolen (car xs)))",
			"          (p14d-r2-leak-pure (cons 999 (cdr xs)) nil stolen)))",
			"      acc)))",
			"(def- p14d-r2-leak-cdr (xs flag acc)",
			"  (if (null xs)",
			"    acc",
			"    (if flag",
			"      (let* ((cdr (lambda (p) p))",
			"             (alias (cdr xs)))",
			"        (p14d-r2-leak-cdr (cons 999 (cdr xs)) nil alias))",
			"      acc)))",
			"(def- p14d-r2-dyn (x) x)",
			"(def p14d-r2-oob-msg () !try",
			"  (let ((r (xa-try (lambda () (map-get (p14d-r2-dyn 42) (slice \"a\" 0 99))))))",
			"    (if (and (vecp r) (and (eq (at r 0) 'err) (stringp (at r 1))))",
			"      (at r 1)",
			"      \"NOERR\")))",
			"(def p14d-r2-run () !try",
			"  (let ((msg (p14d-r2-oob-msg)))",
			"    (list (p14d-r2-slice-inner)",
			"          (p14d-r2-slice-sib)",
			"          (p14d-r2-slice-letstar)",
			"          (p14d-r2-leak-pure (list 1 2) t nil)",
			"          (p14d-r2-leak-cdr (list 1 2) t nil)",
			"          (and (fx>= (string-find msg \"out of bounds\" 0) 0)",
			"               (fx< (string-find msg \"Not a map\" 0) 0)))))",
		},
		"\n",
	)
}

// Return Phase 14D R3 fixture ensuring shadowed `make-map`/`cons`/`f64` don't mislead type inference into skipping runtime tag checks.
func xatP14dR3ShadTypSrc() any {
	return stringJoin(
		[]any{
			"(def make-map () 77)",
			"(def get-m () (make-map))",
			"(def cons (a b) (if (eq a 777) 77 (append (list a) b)))",
			"(def mk-c () (cons 777 888))",
			"(def f64 (x) \"not-a-num\")",
			"(def mk-f () (f64 1))",
			"(def p14d-r3-typ-run () !try",
			"  (let ((r1 (xa-try (lambda () (map-get (get-m) 'k))))",
			"        (r2 (xa-try (lambda () (car (mk-c)))))",
			"        (r3 (xa-try (lambda () (f64+ (mk-f) (mk-f))))))",
			"    (if (and (and (vecp r1) (eq (at r1 0) 'err))",
			"             (and (and (vecp r2) (eq (at r2 0) 'err))",
			"                  (and (vecp r3) (eq (at r3 0) 'err))))",
			"      111",
			"      0)))",
		},
		"\n",
	)
}

// Return Phase 14D R3 fixture ensuring shadowed `fx+` and `vec-ref` bypass unboxed fast paths.
func xatP14dR3ShadFxSrc() any {
	return stringJoin(
		[]any{
			"(struct pt (x f64) (y f64))",
			"(def fx+ (a b) (if (eq a 12345) \"hello\" (+ a b)))",
			"(def- helper (x) 42)",
			"(def vec-ref (v i) (if (and (eq i 1) (f64p (at v i))) (f64 99) (at v i)))",
			"(def get-x ((p pt)) -> f64 (vec-ref p 1))",
			"(def p14d-r3-fx-run ()",
			"  (let ((a (helper (if t (fx+ 12345 2) \"z\")))",
			"        (b (let ((p (make-pt (f64 1) (f64 2)))) (f64+ (get-x p) (f64 0)))))",
			"    (list a (f64->int b))))",
		},
		"\n",
	)
}

// Return Phase 14D R4 fixture covering negative `vec-ref`, leaf `f64p` GC safety, BigInt leaf comparisons, and `RAW_I64_STRUCT` reads.
func xatP14dR4O2Src() any {
	return stringJoin(
		[]any{
			"(struct pt4 (x f64) (y f64))",
			"(struct raw2 (a i64) (b i64))",
			"(def- leaf-vneg (x v) (fx+ (vec-ref v -1) x))",
			"(def- leaf-vf64 (pair p) (if (f64p (vec-ref p 1)) (car pair) 0))",
			"(def- leaf-vf64-lp (i acc p) (if (fx<= i 0) acc (leaf-vf64-lp (fx- i 1) (fx+ acc (leaf-vf64 (cons 1 i) p)) p)))",
			"(def- leaf-bcmp (x a b) (if (< a b) (fx+ x 7) 0))",
			"(def- wrap-i64 ((r raw2)) (raw2-a r))",
			"(def- wrap-i64-vr ((r raw2)) (vec-ref r 2))",
			"(def p14d-r4-o2-run ()",
			"  (let* ((v (vec 10 20 30))",
			"         (p (make-pt4 (f64 1) (f64 2)))",
			"         (big1 (* 1073741824 1073741824))",
			"         (big2 (+ big1 1))",
			"         (r (make-raw2 big1 big2)))",
			"    (list (leaf-vneg 100 v)",
			"          (leaf-vf64-lp 5000 0 p)",
			"          (leaf-bcmp 50 big1 big2)",
			"          (leaf-bcmp 50 big2 big1)",
			"          (= (wrap-i64 r) big1)",
			"          (= (wrap-i64-vr r) big2))))",
		},
		"\n",
	)
}

// Return Phase 14D R5 fixture covering shadowed BCE, 9-arg f64, `f64` branch RHS, nested `with-arena` + `values`, negative `:after`, and `!dyn` escape.
func xatP14dR5S23Src() any {
	return stringJoin(
		[]any{
			"(def- bce-shad-oob (v) (let ((n (vec-len v)) (v (vec))) (let ((i 2)) (if (fx< i n) (vec-ref v i) 0))))",
			"(def- f9-sum ((a f64) (b f64) (c f64) (d f64) (e f64) (f f64) (g f64) (h f64) (i f64)) -> f64 (+ a (+ b (+ c (+ d (+ e (+ f (+ g (+ h i)))))))))",
			"(def- f64-if-rhs ((a f64) (b f64) (c f64)) -> f64 (f64+ a (if (f64< b c) b c)))",
			"(def- f64-bi-rhs ((a f64) (v vec)) -> f64 (f64+ a (f64 (vec-len v))))",
			"(def- f64-min ((x f64) (y f64)) -> f64 (if (< x y) x y))",
			"(def- f64-le-bad ((x f64) (y f64)) -> f64 (if (<= x y) x y))",
			"(def- f64-ge-bad ((x f64) (y f64)) -> f64 (if (>= x y) x y))",
			"(def- wa-mv-tail () (with-arena (values (cons 10 20) (cons 30 40) 50)))",
			"(def- r5-churn (k acc) (if (fx<= k 0) acc (r5-churn (fx- k 1) (car (cons k acc)))))",
			"(def p14d-r5-s23-run () (!actors !try !jit)",
			"  (let* ((r-bce (xa-try (lambda () (bce-shad-oob (vec 10 20 30)))))",
			"         (ok-bce (and (vecp r-bce) (eq (at r-bce 0) 'err)))",
			"         (v-f9 (f64->int (f9-sum (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9))))",
			"         (v-if1 (f64->int (f64-if-rhs (f64 10) (f64 3) (f64 7))))",
			"         (v-if2 (f64->int (f64-if-rhs (f64 10) (f64 7) (f64 3))))",
			"         (v-bi (f64->int (f64-bi-rhs (f64 10) (vec 1 2 3))))",
			"         (v-mn (f64->int (f64-min (f64 5) (f64 2))))",
			"         (r-le (xa-try (lambda () (f64-le-bad (f64 2) (f64 5)))))",
			"         (r-ge (xa-try (lambda () (f64-ge-bad (f64 5) (f64 2)))))",
			"         (ok-le (and (and (vecp r-le) (eq (at r-le 0) 'err)) (and (vecp r-ge) (eq (at r-ge 0) 'err))))",
			"         (na-res (with-arena (let ((x (cons 111 222))) (with-arena (let ((y (cons x 333))) y)))))",
			"         (_ch (r5-churn 2000 0))",
			"         (ok-na (list (car (car na-res)) (cdr (car na-res)) (cdr na-res)))",
			"         (ok-mv1 (mv-let (a b c) (with-arena (values (cons 1 2) (cons 3 4) 5)) (list (car a) (cdr a) (car b) (cdr b) c)))",
			"         (ok-mv2 (mv-let (a b c) (wa-mv-tail) (list (car a) (cdr a) (car b) (cdr b) c)))",
			"         (ok-neg (recv-match ('never-match 'bad) ((:after -1) 'to)))",
			"         (ok-hyg (let ((append (lambda (a b) 'bad)) (reverse (lambda (a) 'bad)))",
			"                   (send (self) 'k1) (send (self) 'k2)",
			"                   (let ((a (recv-match ('k2 'got2) ((:after 100) 'to)))",
			"                         (b (recv-match ('k1 'got1) ((:after 100) 'to))))",
			"                     (list a b))))",
			"         (r-c7 (xa-try (lambda () (xa-jit-call '((def eff () !io 1) (def mk () !dyn eff) (def bad () (funcall (mk)))) \"bad\" nil))))",
			"         (ok-c7 (and (vecp r-c7) (eq (at r-c7 0) 'err))))",
			"    (list ok-bce v-f9 v-if1 v-if2 v-bi v-mn ok-le ok-na ok-mv1 ok-mv2 ok-neg ok-hyg ok-c7)))",
		},
		"\n",
	)
}

// Run Phase 14D R2-R5 adversarial regression fixtures plus exact slice-OOB message parity across -O1/-O2/GC64K.
// !caps: (!io !fs !exec)
func xatCheckP14dR2(comp any, td any) (any, any) {
	expR2 := "(\"abc\" \"abc\" \"abc\" (1 2) (1 2) t)"
	e, gc := xatP14CheckParity(
	comp,
	td,
	"p14d_r2",
	xatP14dR2Src(),
	"p14d-r2-run",
	expR2,
	true,
	"Phase14D-r2",
)
	if (!(e == nil)) {
		return e, 0
	} else {
		et, _gct := xatP14CheckParity(
	comp,
	td,
	"p14d_r3_typ",
	xatP14dR3ShadTypSrc(),
	"p14d-r3-typ-run",
	"111",
	true,
	"Phase14D-r3-shad-typ",
)
		if (!(et == nil)) {
			return et, 0
		} else {
			ef, _gcf := xatP14CheckParity(
	comp,
	td,
	"p14d_r3_fx",
	xatP14dR3ShadFxSrc(),
	"p14d-r3-fx-run",
	"(42 99)",
	true,
	"Phase14D-r3-shad-fx",
)
			if (!(ef == nil)) {
				return ef, 0
			} else {
				eo, _gco := xatP14CheckParity(
	comp,
	td,
	"p14d_r4_o2",
	xatP14dR4O2Src(),
	"p14d-r4-o2-run",
	"(130 5000 57 0 t t)",
	true,
	"Phase14D-r4-o2",
)
				if (!(eo == nil)) {
					return eo, 0
				} else {
					es, _gcs := xatP14CheckParity(
	comp,
	td,
	"p14d_r5_s23",
	xatP14dR5S23Src(),
	"p14d-r5-s23-run",
	"(t 45 13 13 13 2 t (111 222 333) (1 2 3 4 5) (10 20 30 40 50) to (got2 got1) t)",
	true,
	"Phase14D-r5-s23",
)
					if (!(es == nil)) {
						return es, 0
					} else {
						bp1 := xatPathJoin(td, "p14d_r2_o1_elf")
						bp2 := xatPathJoin(td, "p14d_r2_o2_elf")
						ok1, out1, err1 := xatExecCheck([]any{bp1, "--call", "p14d-r2-oob-msg"}, "", "Phase14D-r2 oob -O1")
						if (ok1 == nil) {
							return out1, 0
						} else {
							ok2, out2, err2 := xatExecCheck([]any{bp2, "--call", "p14d-r2-oob-msg"}, "", "Phase14D-r2 oob -O2")
							if (ok2 == nil) {
								return out2, 0
							} else {
								m1 := xatTrim(out1)
								m2 := xatTrim(out2)
								if ((!(alTruthy(xatContains(m1, "out of bounds")))) || alTruthy(xatContains(m1, "Not a map"))) {
									return alCat("Phase14D-r2 oob -O1 unexpected msg: ", m1), 0
								} else if (!(alEqual(m1, m2))) {
									return alCat("Phase14D-r2 oob -O1 != -O2: ", m1, " vs ", m2), 0
								} else {
									ok1g, out1g, err1g := xatExecCheck(
	[]any{bp1, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"},
	"",
	"Phase14D-r2 oob -O1 GC64K",
)
									if ((ok1g == nil) || (!(alEqual(xatTrim(out1g), m1)))) {
										return alCat("Phase14D-r2 oob -O1 GC64K mismatch: ", out1g), 0
									} else {
										ok2g, out2g, err2g := xatExecCheck(
	[]any{bp2, "--gc-size", "65536", "--call", "p14d-r2-oob-msg"},
	"",
	"Phase14D-r2 oob -O2 GC64K",
)
										if ((ok2g == nil) || (!(alEqual(xatTrim(out2g), m1)))) {
											return alCat("Phase14D-r2 oob -O2 GC64K mismatch: ", out2g), 0
										} else {
											return nil, gc
										}
									}
								}
							}
						}
					}
				}
			}
		}
	}
}

// Return Phase 14E fixture testing hybrid nursery/oldgen FBIP `reverse`, inline `bytes-skip-ws`, SWAR 6k symbol hashing, and non-allocating tree/list walks.
func xatP14eSrc() any {
	return stringJoin(
		[]any{
			"(def- p14e-mkseq ((i i64) (n i64) (acc list)) -> list",
			"  (if (fx> i n) (reverse acc)",
			"    (p14e-mkseq (fx+ i 1) n (cons i acc))))",
			"(def- p14e-mkseq-values ((i i64) (n i64) (tag sym) (acc list))",
			"  (if (fx> i n) (values tag (reverse acc))",
			"    (p14e-mkseq-values (fx+ i 1) n tag (cons i acc))))",
			"(def- p14e-chk-seq ((xs list) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (null xs)",
			"    (if (fx= i (fx+ n 1)) acc -1)",
			"    (if (fx= (car xs) i)",
			"      (p14e-chk-seq (cdr xs) (fx+ i 1) n (fx+ acc i))",
			"      -2)))",
			"(def- p14e-rev-rounds ((r i64) (nr i64) (acc i64)) -> i64",
			"  (if (fx>= r nr) acc",
			"    (let ((xs (p14e-mkseq 0 2000 nil)))",
			"      (bind (tg ys) (p14e-mkseq-values 0 2000 'rev-tag nil)",
			"        (let* ((zs (p14e-mkseq 0 2000 nil))",
			"               (s1 (p14e-chk-seq xs 0 2000 0))",
			"               (s2 (p14e-chk-seq ys 0 2000 0))",
			"               (s3 (p14e-chk-seq zs 0 2000 0)))",
			"          (if (and (eq tg 'rev-tag)",
			"                   (and (fx= s1 2001000) (and (fx= s2 2001000) (fx= s3 2001000))))",
			"            (p14e-rev-rounds (fx+ r 1) nr (fx+ acc s1))",
			"            -999))))))",
			"(def- p14e-rev-helper (xs) (reverse xs))",
			"(def- p14e-shad-rev-param ((i i64) (acc list))",
			"  (if (fx>= i 3)",
			"    (let ((reverse (lambda (x) (cons 999 x))))",
			"      (reverse acc))",
			"    (p14e-shad-rev-param (fx+ i 1) (cons i acc))))",
			"(def- p14e-shad-cons-loop ((i i64) (acc list))",
			"  (let ((cons (lambda (a b) (list b a))))",
			"    (if (fx>= i 3)",
			"      (reverse acc)",
			"      (p14e-shad-cons-loop (fx+ i 1) (cons i acc)))))",
			"(def- p14e-shad-cons-mix ((i i64) (acc list))",
			"  (if (fx>= i 3)",
			"    (reverse acc)",
			"    (let ((cons (lambda (a b) (list 'sc a b))))",
			"      (p14e-shad-cons-mix (fx+ i 1) (cons i acc)))))",
			"(def- p14e-nontail-rev ()",
			"  (let ((acc (cons 10 (cons 20 (cons 30 nil)))))",
			"    (let ((r (reverse acc)))",
			"      (list r acc))))",
			"(def- p14e-nontail-param ((i i64) (acc list))",
			"  (if (fx>= i 4)",
			"    (let ((r (reverse acc)))",
			"      (list r acc))",
			"    (p14e-nontail-param (fx+ i 1) (cons i acc))))",
			"(def- p14e-dyn-ws (s i) (bytes-skip-ws s i))",
			"(def- p14e-sym-lens-loop ((k i64) (lo str) (hi str))",
			"  (if (fx> k 33) t",
			"    (if (eq (sym (sub lo 0 k)) (sym (sub hi 0 k)))",
			"      (p14e-sym-lens-loop (fx+ k 1) lo hi)",
			"      nil)))",
			"(def- p14e-intern-6k ((i i64) (n i64) (acc list)) -> list",
			"  (if (fx>= i n) (reverse acc)",
			"    (p14e-intern-6k (fx+ i 1) n (cons (sym (cat \"sym-\" (str i))) acc))))",
			"(def- p14e-chk-6k ((xs list) (i i64) (n i64))",
			"  (if (null xs) (fx= i n)",
			"    (let ((s (car xs)))",
			"      (if (and (eq s (sym (cat \"sym-\" (str i))))",
			"               (eq s (sym (cat \"SYM-\" (str i)))))",
			"        (p14e-chk-6k (cdr xs) (fx+ i 1) n)",
			"        nil))))",
			"(def- p14e-mk-tree ((d i64))",
			"  (if (fx<= d 0) 1",
			"    (cons (p14e-mk-tree (fx- d 1)) (p14e-mk-tree (fx- d 1)))))",
			"(def- p14e-mk-skew ((d i64) (acc list))",
			"  (if (fx<= d 0) acc",
			"    (p14e-mk-skew (fx- d 1) (cons d acc))))",
			"(def- p14e-tree-count (tr)",
			"  (if (pairp tr)",
			"    (fx+ 1 (fx+ (p14e-tree-count (car tr)) (p14e-tree-count (cdr tr))))",
			"    1))",
			"(def- p14e-memq (x xs)",
			"  (if (null xs) nil",
			"    (if (eq x (car xs)) xs (p14e-memq x (cdr xs)))))",
			"(def- p14e-memq-pos (x xs)",
			"  (if (null xs) -1",
			"    (if (eq x (car xs)) 0",
			"      (let ((r (p14e-memq-pos x (cdr xs))))",
			"        (if (fx< r 0) -1 (fx+ r 1))))))",
			"(def- p14e-list-len ((xs list)) -> i64",
			"  (if (null xs) 0 (fx+ 1 (p14e-list-len (cdr xs)))))",
			"(def- p14e-list-len-tail ((xs list) (acc i64)) -> i64",
			"  (if (null xs) acc (p14e-list-len-tail (cdr xs) (fx+ acc 1))))",
			"(def p14e-run ()",
			"  (let* ((seq (p14e-mkseq 0 2000 nil))",
			"         (seq-sum (p14e-chk-seq seq 0 2000 0))",
			"         (rev-rounds (p14e-rev-rounds 0 3 0))",
			"         (cq1 (p14e-rev-helper '(10 20 30)))",
			"         (cq2 (p14e-rev-helper '(10 20 30)))",
			"         (cq-ok (and (equal cq1 '(30 20 10))",
			"                     (and (equal cq2 '(30 20 10))",
			"                          (equal '(10 20 30) (list 10 20 30)))))",
			"         (al1 (let ((xs (list 1 2 3))) (list (p14e-rev-helper xs) xs)))",
			"         (al2 (let ((xs (cons 1 (cons 2 (cons 3 nil))))) (list (p14e-rev-helper xs) xs)))",
			"         (sh-rev (let ((reverse (lambda (x) (cons 999 x)))) (reverse (list 1 2 3))))",
			"         (sh-rev-p (p14e-shad-rev-param 0 nil))",
			"         (sh-cons1 (p14e-shad-cons-loop 0 nil))",
			"         (sh-cons2 (p14e-shad-cons-mix 0 nil))",
			"         (nt1 (p14e-nontail-rev))",
			"         (nt2 (p14e-nontail-param 0 nil))",
			"         (ws-vec (list (bytes-skip-ws \"\" 0)",
			"                       (bytes-skip-ws \"abc\" 0)",
			"                       (bytes-skip-ws \" abc\" 0)",
			"                       (bytes-skip-ws \"  abc\" 0)",
			"                       (bytes-skip-ws \"\\t\\n\\r abc\" 0)",
			"                       (bytes-skip-ws (cat (bytes-byte 11) \"abc\") 0)",
			"                       (bytes-skip-ws (cat (bytes-byte 12) \"abc\") 0)",
			"                       (bytes-skip-ws (cat \" \" (bytes-byte 11) (bytes-byte 12) \"a\") 0)",
			"                       (bytes-skip-ws \" \" 0)",
			"                       (bytes-skip-ws \"   \" 0)",
			"                       (bytes-skip-ws (cat (bytes-byte 1) \"a\") 0)",
			"                       (bytes-skip-ws (cat \" \" (bytes-byte 1) \"a\") 0)",
			"                       (bytes-skip-ws \"abc\" -1)",
			"                       (bytes-skip-ws \" abc\" -1)",
			"                       (bytes-skip-ws \"  abc\" -1)",
			"                       (bytes-skip-ws \"abc\" 99)",
			"                       (bytes-skip-ws \"\" 99)",
			"                       (bytes-skip-ws \"xx  \\t abc\" 2)",
			"                       (let ((bytes-skip-ws (lambda (s i) 777))) (bytes-skip-ws \"  abc\" 0))",
			"                       (p14e-dyn-ws \" abc\" 0)",
			"                       (p14e-dyn-ws \"  abc\" 0)",
			"                       (p14e-dyn-ws \"\" -1)",
			"                       (p14e-dyn-ws \"abc\" 99)))",
			"         (lo33 \"abcdefgh1234567890_!@[-zABCDEFGH!\")",
			"         (hi33 \"ABCDEFGH1234567890_!@[-Zabcdefgh!\")",
			"         (sym-ok (and (eq (sym \"\") (sym \"\"))",
			"                      (and (eq 'a (sym \"A\"))",
			"                           (and (eq 'abcdefg (sym \"ABCDEFG\"))",
			"                                (and (eq 'abcdefgh (sym \"ABCDEFGH\"))",
			"                                     (and (eq 'abcdefgh1234567890_!@[-z (sym \"ABCDEFGH1234567890_!@[-Z\"))",
			"                                          (and (p14e-sym-lens-loop 0 lo33 hi33)",
			"                                               (and (eq (sym \"@AZ[@AZ[\") (sym \"@az[@az[\"))",
			"                                                    (and (not (eq (sym \"@@@@@@@@\") (sym \"````````\")))",
			"                                                         (and (not (eq (sym \"[[[[[[[[\") (sym \"{{{{{{{{\")))",
			"                                                              (and (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))",
			"                                                                       (sym (cat (bytes-byte 200) \"abcdefgh\")))",
			"                                                                   (and (eq (sym (cat \"AbC\" (bytes-byte 200) \"DefGH\"))",
			"                                                                            (sym (cat \"abc\" (bytes-byte 200) \"defgh\")))",
			"                                                                        (not (eq (sym (cat (bytes-byte 200) \"AbCDefGH\"))",
			"                                                                                 (sym (cat (bytes-byte 232) \"abcdefgh\"))))))))))))))))",
			"         (s6k (p14e-intern-6k 0 6000 nil))",
			"         (s6k-ok (and (fx= (len s6k) 6000)",
			"                      (and (p14e-chk-6k s6k 0 6000)",
			"                           (and (eq (car s6k) 'SYM-0)",
			"                                (and (eq (nth 5999 s6k) 'SYM-5999)",
			"                                     (not (eq (car s6k) (nth 5999 s6k))))))))",
			"         (tr10 (p14e-mk-tree 10))",
			"         (sk600 (p14e-mk-skew 600 nil))",
			"         (noalloc-res (list (p14e-tree-count tr10)",
			"                            (p14e-tree-count sk600)",
			"                            (car (p14e-memq 2000 seq))",
			"                            (p14e-memq 9999 seq)",
			"                            (p14e-memq-pos 1500 seq)",
			"                            (p14e-memq-pos 9999 seq)",
			"                            (p14e-list-len seq)",
			"                            (p14e-list-len-tail seq 0))))",
			"    (list seq-sum rev-rounds cq-ok al1 al2 sh-rev sh-rev-p sh-cons1 sh-cons2 nt1 nt2 ws-vec sym-ok s6k-ok noalloc-res)))",
		},
		"\n",
	)
}

// Return expected output for `p14e-run`.
func xatP14eExp() any {
	return alCat("(2001000 6003000 t ((3 2 1) (1 2 3)) ((3 2 1) (1 2 3))", " (999 1 2 3) (999 2 1 0) (2 ((nil 0) 1)) ((sc 1 (sc 0 nil)) 2 sc)", " ((30 20 10) (10 20 30)) ((0 1 2 3) (3 2 1 0))", " (0 0 1 2 4 0 0 1 1 3 0 1 0 1 2 3 0 6 777 1 2 0 3)", " t t (2047 1201 2000 nil 1500 -1 2001 2001))")
}

// Run Phase 14E differential parity checks and assert >0 minor GCs under GC64K to confirm hybrid FBIP reverse and 6k symtab survival.
// !caps: (!io !fs !exec)
func xatCheckP14e(comp any, td any) any {
	e, gc := xatP14CheckParity(
	comp,
	td,
	"p14e_rt_o2",
	xatP14eSrc(),
	"p14e-run",
	xatP14eExp(),
	true,
	"Phase14E",
)
	if (!(e == nil)) {
		return alValues(e, 0)
	} else if (gc <= 0) {
		return alValues(alCat("Phase14E GC64K expected >0 minor GCs to verify hybrid nursery/oldgen FBIP reverse and 6K symtab GC survival, got ", alStr(gc)), 0)
	} else {
		return alValues(nil, gc)
	}
}

// Phase 14: run L1-LUT scanners, HAMT fast/FBIP, 4x AVX2 axpy, -O2 unroll, `pmap` arena, 14D adversarial regressions, and 14E runtime optimizations.
// !caps: (!io !fs !exec)
func xatRunPhase14(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	exp14a := "(t t t t t t t t t t)"
	exp14b := xatP14bExp()
	exp14cAx := xatP14AxpyExp()
	exp14cUn := xatP14UnrollExp()
	exp14cPm := xatP14PmapExp()
	exp14dExp := "((3 314) 3 3 1 10 t 2 1 2 1 55 t 2 1 2 314 28 7 7 314 100 200 28 7 7 314 100 200)"
	exp14dTco := "(0 1 0 1 0 1 0 1 45 7 (210 230 17 27 37 47 57 67 77 87 2 87) 80 460)"
	exp14dTry := "(t (11 12 13 14) t (10 12 14 16))"
	e14a, gcA := xatP14CheckParity(
	comp,
	td,
	"p14a_scan_hamt",
	xatP14aSrc(),
	"p14a-run",
	exp14a,
	true,
	"Phase14A",
)
	if (!(e14a == nil)) {
		return e14a
	} else {
		e14b, gcB := xatP14CheckParity(comp, td, "p14b_fbip_map", xatP14bSrc(), "p14b-run", exp14b, true, "Phase14B")
		if (!(e14b == nil)) {
			return e14b
		} else if (gcB <= 0) {
			return alCat("Phase14B GC64K expected >0 minor GCs to verify old-gen CoW fallback, got ", alStr(gcB))
		} else {
			e14c1, gcC1 := xatP14CheckParity(
	comp,
	td,
	"p14c_axpy",
	xatP14cAxpySrc(),
	"p14c-axpy-run",
	exp14cAx,
	true,
	"Phase14C-axpy",
)
			if (!(e14c1 == nil)) {
				return e14c1
			} else {
				e14c2, gcC2 := xatP14CheckParity(
	comp,
	td,
	"p14c_unroll",
	xatP14cUnrollSrc(),
	"p14c-unroll-run",
	exp14cUn,
	true,
	"Phase14C-unroll",
)
				if (!(e14c2 == nil)) {
					return e14c2
				} else {
					e14c3, gcC3 := xatP14CheckParity(
	comp,
	td,
	"p14c_pmap",
	xatP14cPmapSrc(),
	"p14c-pmap-run",
	exp14cPm,
	true,
	"Phase14C-pmap",
)
					if (!(e14c3 == nil)) {
						return e14c3
					} else {
						e14d1, gcD1 := xatP14CheckParity(
	comp,
	td,
	"p14d_export_fbip",
	xatP14dExportFbipSrc(),
	"p14d-exp-run",
	exp14dExp,
	true,
	"Phase14D-export-fbip",
)
						if (!(e14d1 == nil)) {
							return e14d1
						} else {
							e14d2, gcD2 := xatP14CheckParity(
	comp,
	td,
	"p14d_tco_leaf_f64",
	xatP14dTcoLeafF64Src(),
	"p14d-tco-run",
	exp14dTco,
	true,
	"Phase14D-tco-leaf-f64",
)
							if (!(e14d2 == nil)) {
								return e14d2
							} else {
								e14d3, gcD3 := xatP14CheckParity(
	comp,
	td,
	"p14d_pmap_try",
	xatP14dPmapTrySrc(),
	"p14d-pmap-try-run",
	exp14dTry,
	nil,
	"Phase14D-pmap-try",
)
								if (!(e14d3 == nil)) {
									return e14d3
								} else {
									e14d4, gcD4 := xatCheckP14dMiniAlien(cfg, td)
									if (!(e14d4 == nil)) {
										return e14d4
									} else {
										e14d5, gcD5 := xatCheckP14dR2(comp, td)
										if (!(e14d5 == nil)) {
											return e14d5
										} else {
											e14e, gcE := xatCheckP14e(comp, td)
											if (!(e14e == nil)) {
												return e14e
											} else {
												ms := xatMsSince(t0)
												print(alCat("  [PASS] Phase 14 (", alStr(ms), " ms): ", "L1-LUT(skip-ws/scan-atom/find-byte 0..127)+HAMT-fast(550sym/fx/mix)+", "HAMT-FBIP(1050sym+1050int/ovw/rw/mid-lin/escape/CoW)+AVX2-4x-axpy(0..65)+", "-O2-unroll4(asc/desc/neg/v3-LICM/i-dep)+pmap(32x4+arena-reset)+", "14D(export-fbip/eq-tco/leaf-let/f64-xmm8/pmap-try/mini-audit/r2-shad-oob)+", "14E(fbip-rev/inline-skip-ws/swar-hash-6ksym/noalloc) -O1==-O2==GC64K(", alStr(gcA), ",", alStr(gcB), ",", alStr(gcC1), ",", alStr(gcC2), ",", alStr(gcC3), ",", alStr(gcD1), ",", alStr(gcD2), ",", alStr(gcD3), ",", alStr(gcD4), ",", alStr(gcD5), ",", alStr(gcE), ") OK"))
												return nil
											}
										}
									}
								}
							}
						}
					}
				}
			}
		}
	}
}

// Return the Phase 15 Tier-1 untrusted-JIT security fixture (E1-E4, D1-D4, H1-H3, M1, and audit cases AC1-AM6f).
func xatP15Tier1Src() any {
	return stringJoin(
		[]any{
			"(def p15-is-err (r)",
			"  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))",
			"(def p15-is-limit-err (r)",
			"  (and (p15-is-err r)",
			"       (and (stringp (at r 1))",
			"            (or (fx>= (string-find (at r 1) \"Sandbox fuel limit exceeded\" 0) 0)",
			"                (fx>= (string-find (at r 1) \"Sandbox memory limit exceeded\" 0) 0)))))",
			"(def p15-ms-since (t0) !io",
			"  (let ((dt (- (sys-time-ns) t0)))",
			"    (if (< dt 0) 0 (/ dt 1000000))))",
			"(def p15-chk (name ok detail)",
			"  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))",
			"(def p15-first-fail (xs)",
			"  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))",
			"(def p15-rep-str (k s)",
			"  (if (fx<= k 0) s (p15-rep-str (fx- k 1) (cat s s))))",
			"(def p15-rep-list (n v acc)",
			"  (if (fx<= n 0) acc (p15-rep-list (fx- n 1) v (cons v acc))))",
			"(def p15-nest-if (n acc)",
			"  (if (fx<= n 0) acc (p15-nest-if (fx- n 1) (list 'if t acc 0))))",
			"(def p15-nest-match-or (n acc)",
			"  (if (fx<= n 0) acc",
			"    (p15-nest-match-or (fx- n 1)",
			"      (list 'match 'x (list (list 'or (list 'cons 'a 1) (list 'cons 'a 2)) acc) (list '_ 0)))))",
			"(def p15-gc-churn (n acc)",
			"  (if (fx<= n 0) acc",
			"    (let ((p (cons n (vec n (cat \"gc\" (str n))))))",
			"      (p15-gc-churn (fx- n 1) (fx+ acc (car p))))))",
			"(def p15-tier1-part1 () (!io !jit)",
			"  (let* ((e1a (xa-jit-sandbox '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000))",
			"         (e1b (xa-jit-sandbox '((def main () (cons))) \"main\" nil \"none\" 1048576 100000))",
			"         (e2a (xa-jit-sandbox '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000))",
			"         (e2b (xa-jit-sandbox '((def main () (string-length (cat 524288)))) \"main\" nil \"none\" 1048576 100000))",
			"         (e2c (xa-jit-sandbox '((def main () (char-code-at (string-append 0) 0))) \"main\" nil \"none\" 1048576 100000))",
			"         (e3p (xa-jit-sandbox '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000))",
			"         (e4  (xa-jit-sandbox '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000))",
			"         (d1  (xa-jit-sandbox '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000))",
			"         (t-d2 (sys-time-ns))",
			"         (d2  (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (str (sq 16 (* 1000000000 1000000000))))) \"main\" nil \"none\" 1048576 1000000))",
			"         (ms-d2 (p15-ms-since t-d2))",
			"         (s64k (p15-rep-str 16 \"A\"))",
			"         (d3-forms (list '(def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (list 'def 'main nil (list 'mkdag 14 s64k))))",
			"         (d3  (xa-jit-sandbox d3-forms \"main\" nil \"none\" 65536 100000))",
			"         (d4a (xa-jit-sandbox (list (list 'def 'main nil (p15-nest-if 200 1))) \"main\" nil \"none\" 1048576 100000))",
			"         (d4b (xa-jit-sandbox (list (list 'def 'main '(x) (p15-nest-match-or 20 1))) \"main\" '(nil) \"none\" 1048576 100000))",
			"         (d4c (xa-jit-sandbox '((def main (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0)))) \"main\" '(nil) \"none\" 1048576 100000)))",
			"    (p15-first-fail",
			"      (list",
			"        (p15-chk \"E1-arity-grab\" (p15-is-err e1a) e1a)",
			"        (p15-chk \"E1-arity-cons\" (p15-is-err e1b) e1b)",
			"        (p15-chk \"E2-cat-0\" (p15-is-err e2a) e2a)",
			"        (p15-chk \"E2-cat-524288\" (p15-is-err e2b) e2b)",
			"        (p15-chk \"E2-str-append-0\" (p15-is-err e2c) e2c)",
			"        (p15-chk \"E3-pure-reject\" (p15-is-err e3p) e3p)",
			"        (p15-chk \"E4-quote-raw\" (p15-is-err e4) e4)",
			"        (p15-chk \"D1-vec20k-str\" (or (p15-is-err d1) (equal d1 #(ok 60001))) d1)",
			"        (p15-chk \"D2-bigint-str\" (and (p15-is-err d2) (< ms-d2 5000)) (list d2 ms-d2))",
			"        (p15-chk \"D3-evac-dag\" (equal d3 #(err \"Sandbox memory limit exceeded\")) d3)",
			"        (p15-chk \"D4a-if200-depth\" (p15-is-err d4a) d4a)",
			"        (p15-chk \"D4b-match-or20\" (or (p15-is-err d4b) (equal d4b #(ok 0))) d4b)",
			"        (p15-chk \"D4c-match-orbomb\" (p15-is-err d4c) d4c)))))",
			"(def p15-tier1-part2 () (!io !jit)",
			"  (let* ((t-h1a (sys-time-ns))",
			"         (h1a (xa-jit-sandbox '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000))",
			"         (ms-h1a (p15-ms-since t-h1a))",
			"         (t-h1b (sys-time-ns))",
			"         (h1b (xa-jit-sandbox '((def mkv32 (x) (vec x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x x)) (def mkvdag (n x) (if (fx<= n 0) x (mkvdag (fx- n 1) (mkv32 x)))) (def main () (put (map) (mkvdag 10 1) 42))) \"main\" nil \"none\" 1048576 50000))",
			"         (ms-h1b (p15-ms-since t-h1b))",
			"         (t-h1c (sys-time-ns))",
			"         (h1c (xa-jit-sandbox '((def sq (k x) (if (fx<= k 0) x (sq (fx- k 1) (* x x)))) (def main () (let* ((a (sq 11 (* 1000000000 1000000000))) (b (+ (sq 8 (* 1000000000 1000000000)) 3))) (/ a b)))) \"main\" nil \"none\" 1048576 50000))",
			"         (ms-h1c (p15-ms-since t-h1c))",
			"         (t-h1d (sys-time-ns))",
			"         (h1d (xa-jit-sandbox '((def mkstr (n s) (if (fx<= n 0) s (mkstr (fx- n 1) (cat s s)))) (def main () (let* ((hay (mkstr 16 \"a\")) (ndl (cat (mkstr 15 \"a\") \"b\"))) (string-find hay ndl 0)))) \"main\" nil \"none\" 1048576 50000))",
			"         (ms-h1d (p15-ms-since t-h1d))",
			"         (h2a (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0)))) \"main\" nil \"none\" 1048576 100000))",
			"         (ch1 (p15-gc-churn 15000 0))",
			"         (h2b (xa-jit-sandbox '((def main () (values 1 2 3 4 (lambda () 0) (cons 9 10)))) \"main\" nil \"none\" 1048576 100000))",
			"         (ch2 (p15-gc-churn 15000 0))",
			"         (h3  (xa-jit-sandbox '((def sloop (i n) (if (fx>= i n) i (let* ((k (cat \"h3_sym_\" (str i) \"_pad_0123456789abcdef\")) (sl (slice k 0 (len k))) (_ (slice-to-symbol sl))) (sloop (fx+ i 1) n)))) (def main () (sloop 0 10000))) \"main\" nil \"none\" 65536 1000000))",
			"         (m1a (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 0 1000))",
			"         (m1b (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 -1))",
			"         (m1c (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" \"bad\" 1000))",
			"         (m1d (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" 1048576 \"bad\"))",
			"         (m1e (xa-jit-sandbox '((def main () 1)) \"main\" nil \"none\" -64 1000)))",
			"    (p15-first-fail",
			"      (list",
			"        (p15-chk \"H1a-equal-dag\" (and (p15-is-limit-err h1a) (< ms-h1a 5000)) (list h1a ms-h1a))",
			"        (p15-chk \"H1b-hash-dag32\" (and (p15-is-limit-err h1b) (< ms-h1b 5000)) (list h1b ms-h1b))",
			"        (p15-chk \"H1c-bigint-divmod\" (and (p15-is-limit-err h1c) (< ms-h1c 5000)) (list h1c ms-h1c))",
			"        (p15-chk \"H1d-strfind-64k\" (and (p15-is-limit-err h1d) (< ms-h1d 5000)) (list h1d ms-h1d))",
			"        (p15-chk \"H2a-mv5-gc\" (and (equal h2a #(ok 1)) (fx= ch1 112507500)) (list h2a ch1))",
			"        (p15-chk \"H2b-mv6-gc\" (and (equal h2b #(ok 1)) (fx= ch2 112507500)) (list h2b ch2))",
			"        (p15-chk \"H3-slice-sym-oom\" (p15-is-err h3) h3)",
			"        (p15-chk \"M1a-mem0\" (p15-is-err m1a) m1a)",
			"        (p15-chk \"M1b-steps-neg\" (p15-is-err m1b) m1b)",
			"        (p15-chk \"M1c-mem-str\" (p15-is-err m1c) m1c)",
			"        (p15-chk \"M1d-steps-str\" (p15-is-err m1d) m1d)",
			"        (p15-chk \"M1e-mem-neg\" (p15-is-err m1e) m1e)))))",
			"(def p15-tier1-part3 () (!io !jit !actors)",
			"  (let* ((ac1a (xa-jit-sandbox '((def export (x) x) (def main () (export (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))",
			"         (ac1b (xa-jit-sandbox '((def def (x) x) (def main () (def (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))",
			"         (ac1c (xa-jit-sandbox '((def setq (x) x) (def main () (setq (__xa_raw_i64_ref 0 1)))) \"main\" nil \"none\" 1048576 100000))",
			"         (ah1a (xa-jit-sandbox '((def main () (funcall -))) \"main\" nil \"none\" 1048576 100000))",
			"         (ah1b (xa-jit-sandbox '((def main () (apply - '()))) \"main\" nil \"none\" 1048576 100000))",
			"         (am1  (xa-jit-sandbox '((def main () (apply + 1 42))) \"main\" nil \"none\" 1048576 100000))",
			"         (am3a (xa-jit-sandbox '((def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (fx+ acc (i64-vec-sum v))))) (def main () (lp 20 (i64-vec-make 65536 1) 0))) \"main\" nil \"none\" 4194304 5000))",
			"         (am3b (xa-jit-sandbox '((def dbl (n x acc) (if (fx<= n 0) acc (dbl (fx- n 1) x (cons x acc)))) (def lp (i v acc) (if (fx<= i 0) acc (lp (fx- i 1) v (f64+ acc (f64-vec-sum v))))) (def main () (lp 20 (f64-vec-from-list (dbl 16384 (f64 1) nil)) (f64 0)))) \"main\" nil \"none\" 4194304 5000))",
			"         (am4-forms (list (list 'def 'main nil (list 'len (list 'quote (p15-rep-list 4000 1 nil))))))",
			"         (am4  (xa-jit-sandbox am4-forms \"main\" nil \"none\" 1048576 100000))",
			"         (am5a (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-number (dbl 16 \" \")))) \"main\" nil \"none\" 4194304 5000))",
			"         (am5b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k xs) (if (fx<= k 0) (car xs) (lp (fx- k 1) (reverse xs)))) (def main () (lp 10 (mk 1000 nil)))) \"main\" nil \"none\" 4194304 5000))",
			"         (t-5c (sys-time-ns))",
			"         (am5c (xa-jit-sandbox '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (string-to-symbol (dbl 16 \"a\")))) \"main\" nil \"none\" 4194304 50000))",
			"         (ms-5c (p15-ms-since t-5c))",
			"         (_sh1 (progn (send (self) 'hm1) (send (self) 'hm2) (recv-match ('hm2 'ok) ((:after 100) 'to))))",
			"         (am6a (xa-jit-sandbox '((def main () !actors (send (self) '(sb1 \"jit-data\")) (send (self) 'sb2) (recv-match ('sb2 'ok) ((:after 100) 'to)))) \"main\" nil \"actors\" 1048576 100000))",
			"         (_ch6 (p15-gc-churn 15000 0))",
			"         (am6a-host (recv-match ('hm1 'host-ok) ((:after 100) 'host-lost)))",
			"         (am6b (xa-jit-sandbox '((def mk (n acc) (if (fx<= n 0) acc (mk (fx- n 1) (cons n acc)))) (def lp (k acc) (if (fx<= k 0) (len acc) (let ((nacc (mk 40 acc))) (with-arena (cons 1 2) 42) (lp (fx- k 1) nacc)))) (def main () (lp 100 nil))) \"main\" nil \"none\" 4096 100000))",
			"         (am6c (xa-jit-sandbox '((def main () (let ((v (u8-vec-make 65536 0))) (u8-vec-find v 1 0)))) \"main\" nil \"none\" 4194304 50))",
			"         (am6d (xa-jit-sandbox '((def mut ((v !vec)) -> !vec (vec-set v 0 99)) (def main () (let ((s (vec 1 2 3)) (f mut)) (funcall f s) (vec-ref s 0)))) \"main\" nil \"none\" 1048576 100000))",
			"         (am6e (xa-jit-sandbox '((def main () (let (((v !vec) (vec 1 2 3))) (let ((a (or v nil))) (vec-set v 0 99) (vec-ref a 0))))) \"main\" nil \"none\" 1048576 100000))",
			"         (am6f (xa-jit-sandbox '((def main () (recv-match ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) ((:after 0) 0)))) \"main\" nil \"actors\" 1048576 100000)))",
			"    (p15-first-fail",
			"      (list",
			"        (p15-chk \"AC1-export-shadow\" (p15-is-err ac1a) ac1a)",
			"        (p15-chk \"AC1-def-shadow\" (p15-is-err ac1b) ac1b)",
			"        (p15-chk \"AC1-setq-shadow\" (p15-is-err ac1c) ac1c)",
			"        (p15-chk \"AH1-funcall-minus0\" (p15-is-err ah1a) ah1a)",
			"        (p15-chk \"AH1-apply-minus0\" (p15-is-err ah1b) ah1b)",
			"        (p15-chk \"AM1-apply-nonlist\" (p15-is-err am1) am1)",
			"        (p15-chk \"AM3-i64vecsum-fuel\" (equal am3a #(err \"Sandbox fuel limit exceeded\")) am3a)",
			"        (p15-chk \"AM3-f64vecsum-fuel\" (equal am3b #(err \"Sandbox fuel limit exceeded\")) am3b)",
			"        (p15-chk \"AM4-flat-list4000\" (equal am4 #(ok 4000)) am4)",
			"        (p15-chk \"AM5a-s2n-ws-fuel\" (equal am5a #(err \"Sandbox fuel limit exceeded\")) am5a)",
			"        (p15-chk \"AM5b-rev-fuel\" (equal am5b #(err \"Sandbox fuel limit exceeded\")) am5b)",
			"        (p15-chk \"AM5c-sym-big-mem\" (and (equal am5c #(err \"Sandbox memory limit exceeded\")) (< ms-5c 2000)) (list am5c ms-5c))",
			"        (p15-chk \"AM6a-stash-iso\" (and (equal am6a #(ok ok)) (eq am6a-host 'host-ok)) (list am6a am6a-host))",
			"        (p15-chk \"AM6b-arena-mem\" (equal am6b #(err \"Sandbox memory limit exceeded\")) am6b)",
			"        (p15-chk \"AM6c-u8find-fuel\" (equal am6c #(err \"Sandbox fuel limit exceeded\")) am6c)",
			"        (p15-chk \"AM6d-uniq-fnval\" (p15-is-err am6d) am6d)",
			"        (p15-chk \"AM6e-uniq-or\" (p15-is-err am6e) am6e)",
			"        (p15-chk \"AM6f-recv-orbomb\" (p15-is-err am6f) am6f)))))",
			"(def p15-tier1-run () (!io !jit !actors)",
			"  (let ((r1 (p15-tier1-part1)))",
			"    (if (not (equal r1 \"OK\")) r1",
			"      (let ((r2 (p15-tier1-part2)))",
			"        (if (not (equal r2 \"OK\")) r2 (p15-tier1-part3))))))",
		},
		"\n",
	)
}

// Return the Phase 15 Tier-2 OS-isolated seccomp-bpf sandbox fixture (`xa-jit-sandbox-isolated` limits, timeouts, caps, packed vecs, and E1-H1).
func xatP15Tier2Src() any {
	return stringJoin(
		[]any{
			"(def p15-is-err (r)",
			"  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))",
			"(def p15-err-has (r sub)",
			"  (and (p15-is-err r)",
			"       (and (stringp (at r 1))",
			"            (fx>= (string-find (at r 1) sub 0) 0))))",
			"(def p15-ms-since (t0) !io",
			"  (let ((dt (- (sys-time-ns) t0)))",
			"    (if (< dt 0) 0 (/ dt 1000000))))",
			"(def p15-chk (name ok detail)",
			"  (if ok nil (cat name \" FAILED: \" (format-sexp detail))))",
			"(def p15-first-fail (xs)",
			"  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15-first-fail (cdr xs)))))",
			"(def p15-tier2-run () (!io !jit)",
			"  (let* ((ok-forms '((def fact (n acc) (if (<= n 1) acc (fact (- n 1) (* acc n))))",
			"                     (def main (x)",
			"                       (let ((m (put (put (map) 'a x) 'b (* x 2))))",
			"                         (list (+ x 10) (fact 30 1) (list (get m 'a) (get m 'b) (len m)) \"seccomp-ok\")))))",
			"         (r-ok (xa-jit-sandbox-isolated ok-forms \"main\" '(21) \"none\" 4194304 1000000 5000))",
			"         (exp-ok #(ok (31 265252859812191058636308480000000 (21 42 2) \"seccomp-ok\")))",
			"         (t-sp (sys-time-ns))",
			"         (r-sp (xa-jit-sandbox-isolated '((def spin (n) (spin (+ n 1)))) \"spin\" '(0) \"none\" 1048576 1000000000 300))",
			"         (ms-sp (p15-ms-since t-sp))",
			"         (r-oom (xa-jit-sandbox-isolated '((def oom (n acc) (if (<= n 0) acc (oom (- n 1) (cons n acc))))) \"oom\" '(50000 nil) \"none\" 65536 1000000 5000))",
			"         (r-cio (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"io\" 1048576 100000 5000))",
			"         (r-cfs (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"fs-ro\" 1048576 100000 5000))",
			"         (r-blm (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 0 100000 5000))",
			"         (r-bls (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 0 5000))",
			"         (r-blt (xa-jit-sandbox-isolated '((def main () 1)) \"main\" nil \"none\" 1048576 100000 0))",
			"         (r-6arg (xa-jit-sandbox-isolated '((def main (x) (+ x 10))) \"main\" '(32) \"none\" 1048576 100000))",
			"         (r-raw (xa-jit-sandbox-isolated \"(def main () (+ 19 23))\" \"main\" nil \"none\" 1048576 100000 5000))",
			"         (r-big (xa-jit-sandbox-isolated '((def dbl (k s) (if (fx<= k 0) s (dbl (fx- k 1) (cat s s)))) (def main () (cat (dbl 22 \"A\") \"BBBB\"))) \"main\" nil \"none\" 33554432 1000000 5000))",
			"         (r-e1  (xa-jit-sandbox-isolated '((def grab (a b c) c) (def main () (progn (bytes-u64 123456789) (grab)))) \"main\" nil \"none\" 1048576 100000 5000))",
			"         (r-e2  (xa-jit-sandbox-isolated '((def main () (string-length (cat 0)))) \"main\" nil \"none\" 1048576 100000 5000))",
			"         (r-e3  (xa-jit-sandbox-isolated '((let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0))) (def main () 0)) \"main\" nil \"none\" 1048576 100000 5000))",
			"         (r-e4  (xa-jit-sandbox-isolated '((def main () (let ((quote (__xa_raw_i64_struct 'forged 1 2))) (__xa_raw_i64_ref quote 1)))) \"main\" nil \"none\" 1048576 100000 5000))",
			"         (r-d1  (xa-jit-sandbox-isolated '((def mkv (n v) (if (fx<= n 0) v (mkv (fx- n 1) (vec v)))) (def main () (len (str (mkv 20000 0))))) \"main\" nil \"none\" 4194304 5000000 5000))",
			"         (r-rec (xa-jit-sandbox-isolated '((def rec (n) (if (fx<= n 0) 0 (fx+ 1 (rec (fx- n 1))))) (def main () (rec 400000))) \"main\" nil \"none\" 1048576 1000000 5000))",
			"         (r-h1  (xa-jit-sandbox-isolated '((def mkdag (n x) (if (fx<= n 0) x (mkdag (fx- n 1) (cons x x)))) (def main () (equal (mkdag 45 1) (mkdag 45 1)))) \"main\" nil \"none\" 1048576 50000 5000))",
			"         (r-pv  (xa-jit-sandbox-isolated '((def main (a b c) (list (f32-vec-make 4 (f64 2)) (i32-vec-make 4 7) (u8-vec-make 4 9) (f32-vec-len a) (i32-vec-len b) (u8-vec-len c)))) \"main\" (list (f32-vec-make 2 (f64 1)) (i32-vec-make 3 5) (u8-vec-make 5 8)) \"none\" 4194304 100000 5000)))",
			"    (p15-first-fail",
			"      (list",
			"        (p15-chk \"T2-valid-bigint-map\" (equal r-ok exp-ok) r-ok)",
			"        (p15-chk \"T2-spin-timeout\" (and (p15-err-has r-sp \"Isolated sandbox timeout\") (< ms-sp 2000)) (list r-sp ms-sp))",
			"        (p15-chk \"T2-oom\" (p15-is-err r-oom) r-oom)",
			"        (p15-chk \"T2-cap-io\" (p15-err-has r-cio \"caps=none\") r-cio)",
			"        (p15-chk \"T2-cap-fsro\" (p15-err-has r-cfs \"caps=none\") r-cfs)",
			"        (p15-chk \"T2-bad-lim-mem\" (p15-err-has r-blm \"invalid limits\") r-blm)",
			"        (p15-chk \"T2-bad-lim-steps\" (p15-err-has r-bls \"invalid limits\") r-bls)",
			"        (p15-chk \"T2-bad-lim-to\" (p15-err-has r-blt \"invalid limits\") r-blt)",
			"        (p15-chk \"T2-6arg-default-to\" (equal r-6arg #(ok 42)) r-6arg)",
			"        (p15-chk \"T2-raw-src-str\" (equal r-raw #(ok 42)) r-raw)",
			"        (p15-chk \"T2-big-reply\" (or (p15-err-has r-big \"Isolated sandbox reply too large\") (or (p15-err-has r-big \"Sandbox memory limit exceeded\") (p15-err-has r-big \"memory\"))) r-big)",
			"        (p15-chk \"T2-E1\" (p15-is-err r-e1) r-e1)",
			"        (p15-chk \"T2-E2\" (p15-is-err r-e2) r-e2)",
			"        (p15-chk \"T2-E3\" (p15-is-err r-e3) r-e3)",
			"        (p15-chk \"T2-E4\" (p15-is-err r-e4) r-e4)",
			"        (p15-chk \"T2-D1\" (or (p15-is-err r-d1) (equal r-d1 #(ok 60001))) r-d1)",
			"        (p15-chk \"T2-deep-rec\" (p15-is-err r-rec) r-rec)",
			"        (p15-chk \"T2-H1-equal\" (p15-is-err r-h1) r-h1)",
			"        (p15-chk \"T2-pvec32-u8\" (and (vecp r-pv) (and (eq (at r-pv 0) 'ok) (equal (cdr (cdr (cdr (at r-pv 1)))) '(2 3 5)))) r-pv)))))",
		},
		"\n",
	)
}

// Phase 15B: verify AOT pure `setq` rejection, 2MiB actor deep-vector `str` survival, and A-H2 `f64->int`/shadowing parity.
// !caps: (!fs !exec)
func xatRunP15bAot(comp any, td any) any {
	lpE3 := xatPathJoin(td, "p15_e3_aot.aln")
	bE31 := xatPathJoin(td, "p15_e3_o1")
	bE32 := xatPathJoin(td, "p15_e3_o2")
	lpD1 := xatPathJoin(td, "p15_d1_actor.aln")
	bD11 := xatPathJoin(td, "p15_d1_o1")
	bD12 := xatPathJoin(td, "p15_d1_o2")
	lpAh2 := xatPathJoin(td, "p15_ah2_aot.aln")
	bAh21 := xatPathJoin(td, "p15_ah2_o1")
	bAh22 := xatPathJoin(td, "p15_ah2_o2")
	srcE3 := "(let ((a 0) (b 0)) (let ((f (lambda (v) (setq a v) b))) (funcall f 0)))\n(def main () 0)\n"
	srcD1 := stringJoin(
		[]any{
			"(def- p15-mkv (n v) (if (fx<= n 0) v (p15-mkv (fx- n 1) (vec v))))",
			"(def p15-d1-actor () (!actors !try)",
			"  (let* ((me (self))",
			"         (_ (spawn (lambda ()",
			"                     (let ((r (xa-try (lambda () (len (str (p15-mkv 20000 0)))))))",
			"                       (send me (and (vecp r) (fx>= (len r) 2)",
			"                                     (or (eq (at r 0) 'err)",
			"                                         (and (eq (at r 0) 'ok) (numberp (at r 1)) (fx> (at r 1) 0)))))))",
			"                   nil)))",
			"    (recv-timeout 5000)))",
		},
		"\n",
	)
	srcAh2 := stringJoin(
		[]any{
			"(def cat (x) x)",
			"(def len (x) \"abc\")",
			"(def error (x) 0)",
			"(def- k (n) n)",
			"(def typed-id ((n int)) -> int n)",
			"(def apply-bi (vec-len x) (vec-len x))",
			"(def apply-fx (fx+ x) (progn (fx+ x \"ok\") x))",
			"(def p15-ah2-run ()",
			"  (let* ((a (f64->int (f64* (f64 1000000000) (f64 2000000000))))",
			"         (b (int (f64* (f64 1000000000) (f64 2000000000))))",
			"         (c (cat 42))",
			"         (d (k (len 0)))",
			"         (e (if nil \"ok\" (error 0)))",
			"         (f (apply-bi (lambda (v) \"ok\") 42))",
			"         (g (apply-fx (lambda (u s) s) (typed-id 7))))",
			"    (list a (+ a 1) b (+ b 2) c d e f g)))",
		},
		"\n",
	)
	expAh2 := "(2000000000000000000 2000000000000000001 2000000000000000000 2000000000000000002 42 \"abc\" 0 \"ok\" 7)"
	writeFile(lpE3, srcE3)
	writeFile(lpD1, srcD1)
	writeFile(lpAh2, srcAh2)
	return xatFirstErr(
		[]any{
			xatExpectFailTokens(
				[]any{
					comp,
					"--call",
					"xa-compile-air-m4b-elf-packed",
					"--aln-file-arg",
					lpE3,
					"--out-elf",
					bE31,
				},
				[]any{"Pure error"},
				"Phase15B E3 AOT -O1 setq rejected",
			),
			xatExpectFailTokens(
				[]any{comp, "--call", "xa-compile-air-m4b-elf-o2", "--aln-file-arg", lpE3, "--out-elf", bE32},
				[]any{"Pure error"},
				"Phase15B E3 AOT -O2 setq rejected",
			),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lpD1, bD11, "Phase15B D1 actor -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lpD1, bD12, "Phase15B D1 actor -O2"),
			xatCallOk(bD11, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O1"),
			xatCallOk(bD12, "p15-d1-actor", "(ok . t)", "Phase15B D1 2MiB actor -O2"),
			xatCmdCallOk(
				bD12,
				"--gc-size",
				"65536",
				"p15-d1-actor",
				"(ok . t)",
				"Phase15B D1 2MiB actor GC64K",
			),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lpAh2, bAh21, "Phase15B A-H2 AOT -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lpAh2, bAh22, "Phase15B A-H2 AOT -O2"),
			xatCallOk(bAh21, "p15-ah2-run", expAh2, "Phase15B A-H2 AOT -O1 run"),
			xatCallOk(bAh22, "p15-ah2-run", expAh2, "Phase15B A-H2 AOT -O2 run"),
			xatCmdCallOk(bAh22, "--gc-size", "65536", "p15-ah2-run", expAh2, "Phase15B A-H2 AOT GC64K"),
		},
	)
}

// Concatenate `n` copies of a string chunk to build large hostile CLI test inputs (e.g., 400k-digit integer).
func xatP15RepeatChunk(n any, chunk any, acc any) any {
	if (n <= 0) {
		return bytesConcat(acc)
	} else {
		return xatP15RepeatChunk(alWrap((n - 1)), chunk, alCons(chunk, acc))
	}
}

// Probe `/proc/<pid>/status` of `--sandbox-worker` to verify the kernel actually activates `Seccomp: 2` and `NoNewPrivs: 1`.
// !caps: !exec
func xatCheckP15SeccompKernel(comp any, td any) any {
	fifo := xatPathJoin(td, "p15_sc_chk.fifo")
	sh := stringJoin(
		[]any{
			"PATH=/usr/bin:/bin",
			"fifo=\"$2\"",
			"rm -f \"$fifo\"",
			"mkfifo \"$fifo\" || exit 2",
			"sleep 5 > \"$fifo\" 2>/dev/null &",
			"spid=$!",
			"\"$1\" --sandbox-worker < \"$fifo\" >/dev/null 2>&1 &",
			"wpid=$!",
			"out=\"\"",
			"i=0",
			"while [ \"$i\" -lt 60 ]; do",
			"  if [ -r \"/proc/$wpid/status\" ]; then",
			"    st=$(grep -E '^(Seccomp|NoNewPrivs):' \"/proc/$wpid/status\" 2>/dev/null)",
			"    out=\"$st\"",
			"    case \"$st\" in",
			"      *Seccomp:*2*) break ;;",
			"    esac",
			"  else",
			"    kill -0 \"$wpid\" 2>/dev/null || break",
			"  fi",
			"  sleep 0.025",
			"  i=$((i + 1))",
			"done",
			"kill -9 \"$wpid\" \"$spid\" 2>/dev/null || true",
			"wait \"$wpid\" 2>/dev/null || true",
			"wait \"$spid\" 2>/dev/null || true",
			"rm -f \"$fifo\"",
			"printf '%s\\n' \"$out\"",
		},
		"\n",
	)
	res := sysExec([]any{"/bin/sh", "-c", sh, "_", comp, fifo}, "")
	rc := alHead(res)
	out := alHead(alTail(res))
	err := nth(2, res)
	tokSc := alCat("Seccomp:", bytesByte(9), "2")
	tokNnp := alCat("NoNewPrivs:", bytesByte(9), "1")
	if (!(rc == 0)) {
		return alCat("Phase15D B-M3 live kernel seccomp probe exited rc=", alStr(rc), " err=", xatTrunc(err, 200))
	} else if (alTruthy(xatContains(out, tokSc)) && alTruthy(xatContains(out, tokNnp))) {
		return nil
	} else {
		return alCat("Phase15D B-M3 live kernel seccomp FAILED (expected Seccomp:2 + NoNewPrivs:1), got: ", xatTrunc(out, 200))
	}
}

// Phase 15D: verify live seccomp-bpf kernel activation plus CLI `--safe-jit` / `--sandbox` flags, arg validation, timeouts, and hostile BigInt bounds.
// !caps: (!io !fs !exec)
func xatRunP15dCli(cliBin any, comp any, td any) any {
	eSc := xatCheckP15SeccompKernel(comp, td)
	if (!(eSc == nil)) {
		return eSc
	} else if (alEqual(cliBin, "") || (xatStatExists(cliBin) == nil)) {
		return nil
	} else {
		fOk := xatPathJoin(td, "p15_cli_ok.aln")
		fArgs := xatPathJoin(td, "p15_cli_args.aln")
		fBad := xatPathJoin(td, "p15_cli_bad.aln")
		fLoop := xatPathJoin(td, "p15_cli_loop.aln")
		fFargProg := xatPathJoin(td, "p15_cli_farg_prog.aln")
		fFargDat := xatPathJoin(td, "p15_cli_farg_dat.txt")
		fBig := xatPathJoin(td, "p15_cli_bh1_big.aln")
		d100 := xatP15RepeatChunk(10, "9999999999", nil)
		d1000 := xatP15RepeatChunk(10, d100, nil)
		d400k := xatP15RepeatChunk(400, d1000, nil)
		writeFile(fOk, "(def main () (+ 20 22))\n")
		writeFile(fArgs, "(def main (a b) (+ a b))\n")
		writeFile(fBad, "(def main () (read-file \"/etc/passwd\"))\n")
		writeFile(fLoop, "(def spin (n) (spin (+ n 1)))\n(def main () (spin 0))\n")
		writeFile(fFargProg, "(def main (s) (cat \"GOT:\" s))\n")
		writeFile(fFargDat, "hello-safe-jit")
		writeFile(fBig, alCat("(def main () ", d400k, ")\n"))
		eCore := xatFirstErr(
			[]any{
				xatExpectOkExact(
					[]any{cliBin, "--compiler", comp, "--jit-aln", fOk, "--safe-jit", "--call", "main"},
					"42",
					"Phase15D cli --safe-jit ok",
				),
				xatExpectOkExact(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fArgs,
						"--safe-jit",
						"--call",
						"main",
						"--args",
						"(20 22)",
					},
					"42",
					"Phase15D cli --safe-jit args",
				),
				xatExpectOkExact(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fArgs,
						"--safe-jit",
						"--call",
						"main",
						"--args",
						"(20 22) ; ok",
					},
					"42",
					"Phase15D cli --safe-jit args trailing comment",
				),
				xatExpectOkExact(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fFargProg,
						"--safe-jit",
						"--call",
						"main",
						"--raw",
						"--file-arg",
						fFargDat,
					},
					"GOT:hello-safe-jit",
					"Phase15D cli --safe-jit --file-arg",
				),
				xatExpectFailTokens(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fArgs,
						"--safe-jit",
						"--call",
						"main",
						"--args",
						"(1 . 2)",
					},
					[]any{"invalid --args"},
					"Phase15D cli --safe-jit rejects dotted --args",
				),
				xatExpectFailTokens(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fArgs,
						"--safe-jit",
						"--call",
						"main",
						"--args",
						"(20 22) (99)",
					},
					[]any{"invalid --args"},
					"Phase15D cli --safe-jit rejects trailing form in --args",
				),
				xatExpectFailTokens(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fArgs,
						"--safe-jit",
						"--call",
						"main",
						"--args",
						"42",
					},
					[]any{"invalid --args"},
					"Phase15D cli --safe-jit rejects non-list --args",
				),
				xatExpectOkTokens(
					[]any{cliBin, "--compiler", comp, "--jit-aln", fOk, "--safe-jit", "--call", "main", "--json"},
					[]any{"\"ok\":true", "\"mode\":\"safe-jit\""},
					"Phase15D cli --safe-jit --json",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--compiler", comp, "--jit-aln", fBad, "--safe-jit", "--call", "main"},
					nil,
					"Phase15D cli --safe-jit bad-file",
				),
				xatExpectFailStdoutTokens(
					[]any{cliBin, "--compiler", comp, "--jit-aln", fBad, "--safe-jit", "--call", "main", "--json"},
					[]any{"\"ok\":false"},
					"Phase15D cli --safe-jit bad-file --json",
				),
				xatExpectFailTokens(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fOk,
						"--safe-jit",
						"--caps",
						"io",
						"--call",
						"main",
					},
					[]any{"none"},
					"Phase15D cli --safe-jit rejects non-none caps",
				),
				xatExpectOkExact(
					[]any{cliBin, "--compiler", comp, "--jit-aln", fOk, "--sandbox", "--call", "main"},
					"42",
					"Phase15D cli --sandbox ok",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--compiler", comp, "--jit-aln", fBad, "--sandbox", "--call", "main"},
					nil,
					"Phase15D cli --sandbox bad-file",
				),
			},
		)
		if (!(eCore == nil)) {
			return eCore
		} else {
			t0 := sysTimeNs()
			res := sysExec(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--jit-aln",
					fLoop,
					"--safe-jit",
					"--max-steps",
					"1000000000",
					"--timeout-ms",
					"300",
					"--call",
					"main",
				},
				"",
			)
			ms := xatMsSince(t0)
			comb := stringDowncase(alCat(alHead(alTail(res)), nth(2, res)))
			if (alHead(res) == 0) {
				return "Phase15D cli --safe-jit timeout expected non-zero rc, got 0"
			} else if (ms >= 2500) {
				return alCat("Phase15D cli --safe-jit timeout took too long: ", alStr(ms), " ms")
			} else if (!(alTruthy(xatContains(comb, "timeout")))) {
				return alCat("Phase15D cli --safe-jit timeout missing 'timeout' token in: ", xatTrunc(comb, 200))
			} else {
				t1 := sysTimeNs()
				rb := sysExec(
					[]any{
						cliBin,
						"--compiler",
						comp,
						"--jit-aln",
						fBig,
						"--safe-jit",
						"--timeout-ms",
						"300",
						"--max-bytes",
						"65536",
						"--call",
						"main",
					},
					"",
				)
				msb := xatMsSince(t1)
				if (alHead(rb) == 0) {
					return "Phase15D B-H1 big-int parse expected non-zero rc, got 0"
				} else if (msb >= 2500) {
					return alCat("Phase15D B-H1 big-int parse took too long (host parse?): ", alStr(msb), " ms")
				} else {
					return nil
				}
			}
		}
	}
}

// Phase 15E: host-provided arguments of by-name JIT/sandbox entries must never be updated in place.
// Entries are resolved by name (bypassing the first-class-use check of the uniqueness checker), so
// "!" (unique) parameters on host-callable functions are rejected; "!" helpers (def-) stay legal.
// Return shared error-vector predicate helpers (`p15u-err`, `p15u-uq`) for Phase 15E unique-entry tests.
func xatP15uErrPSrc() any {
	return "(def p15u-err (r) (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'err))))\n(def p15u-uq (r) (and (p15u-err r) (and (stringp (at r 1)) (fx>= (string-find (at r 1) \"Uniqueness error\" 0) 0))))\n"
}

// one case = (name ctor entry-source unchanged-expr); h is the host value
func xatP15uCaseSrc(nm any, ctor any, entry any, unchanged any) any {
	esrc := alCat("'(", entry, ")")
	return alCat("(def p15u-", nm, "-sb () !jit (let* ((h ", ctor, ") (r (xa-jit-sandbox ", esrc, " \"entry\" (list h) \"none\" 1048576 100000))) (and ", unchanged, " (p15u-uq r))))\n", "(def p15u-", nm, "-st () !jit (let* ((h ", ctor, ") (r (xa-jit-sandbox-stats ", esrc, " \"entry\" (list h) \"none\" 1048576 100000))) (and ", unchanged, " (p15u-uq r))))\n", "(def p15u-", nm, "-jc () (!jit !try) (let* ((h ", ctor, ") (r (xa-try (lambda () (xa-jit-call ", esrc, " \"entry\" (list h)))))) (and ", unchanged, " (p15u-err r))))\n")
}

// Return the 7 mutable-container type tags tested as rejected `!` parameters on JIT/sandbox entries.
func xatP15uNames() any {
	return []any{"vec", "map", "i64", "f64", "f32", "i32", "u8"}
}

// Return the Phase 15E fixture testing all 7 container types + export/literal/fn cases (rejected) and internal `def-` `!` helpers (allowed).
func xatP15uSrc() any {
	return alCat(xatP15uErrPSrc(), xatP15uCaseSrc(
		"vec",
		"(vec 1 2)",
		"(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))",
		"(equal (vec-ref h 0) 1)",
	), xatP15uCaseSrc(
		"map",
		"(put (map) \"k\" 1)",
		"(def entry ((q !map)) -> i64 (let* ((q2 (put q \"k\" 7))) 0))",
		"(equal (get h \"k\") 1)",
	), xatP15uCaseSrc(
		"i64",
		"(i64-vec-make 2 1)",
		"(def entry ((q !i64-vec)) -> i64 (let* ((q2 (i64-vec-set q 0 7))) 0))",
		"(equal (i64-vec-ref h 0) 1)",
	), xatP15uCaseSrc(
		"f64",
		"(f64-vec-from-list (list (f64 1) (f64 2)))",
		"(def entry ((q !f64-vec)) -> i64 (let* ((q2 (f64-vec-set q 0 (f64 7)))) 0))",
		"(equal (f64->int (f64-vec-ref h 0)) 1)",
	), xatP15uCaseSrc(
		"f32",
		"(f32-vec-make 2 (f64 1))",
		"(def entry ((q !f32-vec)) -> i64 (let* ((q2 (f32-vec-set q 0 (f64 7)))) 0))",
		"(equal (f64->int (f32-vec-ref h 0)) 1)",
	), xatP15uCaseSrc(
		"i32",
		"(i32-vec-make 2 1)",
		"(def entry ((q !i32-vec)) -> i64 (let* ((q2 (i32-vec-set q 0 7))) 0))",
		"(equal (i32-vec-ref h 0) 1)",
	), xatP15uCaseSrc(
		"u8",
		"(u8-vec-make 2 1)",
		"(def entry ((q !u8-vec)) -> i64 (let* ((q2 (u8-vec-set q 0 7))) 0))",
		"(equal (u8-vec-ref h 0) 1)",
	), xatP15uCaseSrc(
		"exp",
		"(vec 1 2)",
		"(export entry) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 7))) 0))",
		"(equal (vec-ref h 0) 1)",
	), xatP15uCaseSrc(
		"lit",
		"(vec \"host\" 2)",
		"(def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 \"sandbox-literal\"))) 0))",
		"(equal (vec-ref (churn-vec h 2000) 0) \"host\")",
	), xatP15uCaseSrc(
		"fn",
		"(vec \"host\" 2)",
		"(def f (x) x) (def entry ((q !vec)) -> i64 (let* ((q2 (vec-set q 0 f))) 0))",
		"(equal (vec-ref (churn-vec h 2000) 0) \"host\")",
	), "(def churn-vec (v n) (if (fx<= n 0) v (let ((_ (list n n n n))) (churn-vec v (fx- n 1)))))\n", "(def p15u-legit-sb () !jit (xa-jit-sandbox '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))\n", "(def p15u-legit-st () !jit (let ((r (xa-jit-sandbox-stats '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5) \"none\" 1048576 100000))) (list (at r 0) (at r 1))))\n", "(def p15u-legit-jc () (!jit !try) (xa-try (lambda () (xa-jit-call '((def- bump ((v !vec)) -> !vec (vec-set v 0 7)) (def entry (x) (vec-ref (bump (vec x 2)) 0))) \"entry\" (list 5)))))\n", "(def p15u-legit-i64 () !jit (xa-jit-sandbox '((def- fill ((q !i64-vec) i) -> !i64-vec (if (fx>= i 3) q (fill (i64-vec-set q i (fx* i 2)) (fx+ i 1)))) (def entry (x) (let ((v (fill (i64-vec-make 3 0) 0))) (i64-vec-ref v 2)))) \"entry\" (list 0) \"none\" 1048576 100000))\n", "(def p15u-host-unchanged-sb () !jit (let* ((h (vec 1 2)) (r (xa-jit-sandbox '((def entry (q) (vec-set q 0 7))) \"entry\" (list h) \"none\" 1048576 100000))) (list (at r 0) (vec-ref (at r 1) 0) (vec-ref h 0))))\n")
}

// Run all Phase 15E unique-entry rejection and valid internal `!`-helper cases under normal or 64KB GC.
// !caps: !exec
func xatP15uChecks(comp any, lp any, gc any) any {
	base := func() any { if alTruthy(gc) { return []any{comp, "--gc-size", "65536", "--jit-aln", lp} }; return []any{comp, "--jit-aln", lp} }()
	tag := func() any { if alTruthy(gc) { return "GC64K" }; return "" }()
	return xatFirstErr(
		[]any{
			xatP15uNamesLoop(comp, lp, gc, xatP15uNames()),
			xatP15uNamesLoop(comp, lp, gc, []any{"exp", "lit", "fn"}),
			xatExpectOkExact(
				append(base, []any{"--call", "p15u-legit-sb"}),
				"#(ok 7)",
				alCat("Phase15E legit def- ! helper sandbox ", tag),
			),
			xatExpectOkExact(
				append(base, []any{"--call", "p15u-legit-jc"}),
				"#(ok 7)",
				alCat("Phase15E legit def- ! helper jit-call ", tag),
			),
			xatExpectOkExact(
				append(base, []any{"--call", "p15u-legit-st"}),
				"(ok 7)",
				alCat("Phase15E legit def- ! helper sandbox-stats ", tag),
			),
			xatExpectOkExact(
				append(base, []any{"--call", "p15u-legit-i64"}),
				"#(ok 4)",
				alCat("Phase15E legit def- !i64-vec helper ", tag),
			),
			xatExpectOkExact(
				append(base, []any{"--call", "p15u-host-unchanged-sb"}),
				"(ok 7 1)",
				alCat("Phase15E shared arg copied not mutated ", tag),
			),
		},
	)
}

// Verify each container type's `-sb`, `-st`, and `-jc` entry tests reject unique entry parameters without mutating host data.
// !caps: !exec
func xatP15uNamesLoop(comp any, lp any, gc any, names any) any {
	if (names == nil) {
		return nil
	} else {
		n := alHead(names)
		base := func() any { if alTruthy(gc) { return []any{comp, "--gc-size", "65536", "--jit-aln", lp} }; return []any{comp, "--jit-aln", lp} }()
		e := xatFirstErr(
			[]any{
				xatExpectOkExact(
					append(base, []any{"--call", alCat("p15u-", n, "-sb")}),
					"t",
					alCat("Phase15E unique entry param ", n, " sandbox"),
				),
				xatExpectOkExact(
					append(base, []any{"--call", alCat("p15u-", n, "-st")}),
					"t",
					alCat("Phase15E unique entry param ", n, " sandbox-stats"),
				),
				xatExpectOkExact(
					append(base, []any{"--call", alCat("p15u-", n, "-jc")}),
					"t",
					alCat("Phase15E unique entry param ", n, " jit-call"),
				),
			},
		)
		if (e == nil) {
			return xatP15uNamesLoop(comp, lp, gc, alTail(names))
		} else {
			return e
		}
	}
}

// Phase 15E: run unique JIT/sandbox entry-argument protection checks under both normal and 64KB GC.
// !caps: (!fs !exec)
func xatRunP15eUniq(comp any, td any) any {
	lp := xatPathJoin(td, "p15_uniq_entry.aln")
	writeFile(lp, xatP15uSrc())
	return xatFirstErr([]any{xatP15uChecks(comp, lp, nil), xatP15uChecks(comp, lp, true)})
}

// Return the Phase 15 Tier-2 64 MiB `--max-bytes 67108864` guest fixture verifying isolated workers skip the 4x nursery reservation (opus-o2audit F2).
func xatP15Iso64mSrc() any {
	return stringJoin(
		[]any{
			"(def p15-iso-mk-defs (i acc)",
			"  (if (fx< i 0)",
			"    acc",
			"    (let ((nm (sym (cat \"f\" (str i)))))",
			"      (p15-iso-mk-defs (fx- i 1)",
			"        (cons (list 'def nm '(a b c d)",
			"                (list 'let '((x (fx+ a b)) (y (fx- c d)))",
			"                  (list 'if '(fx> x y) (list 'fx+ '(fx* x 3) i) (list 'fx- '(fx* y 5) i))))",
			"              acc)))))",
			"(def p15-iso-64m-run () !jit",
			"  (let* ((forms (p15-iso-mk-defs 199",
			"                  (list '(def guest ()",
			"                           (let* ((a (i64-vec-make 2600000 1))",
			"                                  (b (i64-vec-make 5780000 2)))",
			"                             (fx+ (i64-vec-ref a 0) (fx+ (i64-vec-ref b 0) (f0 1 2 3 4))))))))",
			"         (r-sb (xa-jit-sandbox forms \"guest\" nil \"none\" 67108864 50000000))",
			"         (r-iso (xa-jit-sandbox-isolated forms \"guest\" nil \"none\" 67108864 50000000 20000)))",
			"    (list r-sb r-iso)))",
		},
		"\n",
	)
}

// Verify `xa-peep-op-modifies-reg-p` and `xa-peephole-o2` preserve live moves around `movsx-rr` (op 145, opus-o2audit F3).
// !caps: !exec
func xatCheckP15PeepF3(comp any) any {
	return xatFirstErr(
		[]any{
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peephole-o2", "--args", "(((1 0 3) (145 32 0 2) (1 3 0) (21)))"},
				"((1 0 3) (145 32 0 2) (1 3 0) (21))",
				"Phase15-F3 peephole movsx-rr roundtrip keep",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 0)"},
				"t",
				"Phase15-F3 movsx-rr-32 dst=rax",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 32 0 2) 2)"},
				"nil",
				"Phase15-F3 movsx-rr-32 src=rdx",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 8 0 2) 8)"},
				"nil",
				"Phase15-F3 movsx-rr-8 width!=r8",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((145 16 1 2) 1)"},
				"t",
				"Phase15-F3 movsx-rr-16 dst=rcx",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((76 \"e\" 0 2) 0)"},
				"t",
				"Phase15-F3 cmovcc dst=rax",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((140 \"e\" 0) 0)"},
				"t",
				"Phase15-F3 setcc dst=rax",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((56 0 2) 0)"},
				"t",
				"Phase15-F3 mov32 dst=rax",
			),
			xatExpectOkExact(
				[]any{comp, "--call", "xa-peep-op-modifies-reg-p", "--args", "((3 5 -8 0) 0)"},
				"nil",
				"Phase15-F3 store no-gpr-write",
			),
		},
	)
}

// Return the Phase 15F fixture: hostile Tier-1 sandbox type code (unused alias diamonds, `(cons v v)` chains, nested
// generic calls, near-limit type reuse) must fail fast with a clean budget error while the host survives (F1).
func xatP15F1Src() any {
	return stringJoin(
		[]any{
			"(def p15f-err-has (r want)",
			"  (and (vecp r) (and (fx>= (len r) 2) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) want 0) 0))))))",
			"(def p15f-sbx (code) !jit",
			"  (xa-jit-sandbox code \"agent-task\" (list 1) \"none\" 1048576 100000))",
			"(def p15f-bnds (i n acc)",
			"  (if (fx> i n)",
			"    (reverse acc)",
			"    (let ((p (sym (cat \"v\" (str (fx- i 1))))))",
			"      (p15f-bnds (fx+ i 1) n (cons (list (sym (cat \"v\" (str i))) (list 'cons p p)) acc)))))",
			"(def p15f-chain (n)",
			"  (list 'let* (p15f-bnds 1 n (list (list 'v0 'm))) (list 'len (list 'list (sym (cat \"v\" (str n)))))))",
			"(def p15f-dup (n acc) (if (fx<= n 0) acc (p15f-dup (fx- n 1) (list 'dup acc))))",
			"(def p15f-ids (n acc) (if (fx<= n 0) acc (p15f-ids (fx- n 1) (cons (list 'id 'v10) acc))))",
			"(def p15f-case (name code want) (!io !jit)",
			"  (let* ((t0 (sys-time-ns))",
			"         (r (p15f-sbx code))",
			"         (ms (fx/ (fx- (sys-time-ns) t0) 1000000)))",
			"    (cond",
			"      ((not (p15f-err-has r want)) (cat name \" FAILED: \" (format-sexp r)))",
			"      ((fx> ms 5000) (cat name \" too slow: \" (str ms) \" ms\"))",
			"      (t nil))))",
			"(def p15f-first (xs)",
			"  (if (null xs) \"OK\" (if (not (null (car xs))) (car xs) (p15f-first (cdr xs)))))",
			"(def p15f-run () (!io !jit)",
			"  (let* ((typed '(def f ((x (list i64))) -> i64 1))",
			"         (dupdef '(def (dup a) ((x a)) -> (pair a a) (cons x x)))",
			"         (iddef '(def (id a) ((x a)) -> a x))",
			"         (errs",
			"           (list",
			"             (p15f-case \"F1-alias-diamond\"",
			"               '((type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a)))",
			"                 (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a)))",
			"                 (def agent-task (m) m))",
			"               \"type alias expansion exceeds the type size budget\")",
			"             (p15f-case \"F1-cons-chain\" (list typed (list 'def 'agent-task '(m) (p15f-chain 22)))",
			"               \"inferred type exceeds the type size budget\")",
			"             (p15f-case \"F1-generic-nest\"",
			"               (list dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 22 'm)))))",
			"               \"inferred type exceeds the type size budget\")",
			"             (p15f-case \"F1-type-reuse\"",
			"               (list typed iddef",
			"                 (list 'def 'agent-task '(m)",
			"                   (list 'let* (p15f-bnds 1 10 (list (list 'v0 'm))) (list 'len (cons 'list (p15f-ids 1500 nil))))))",
			"               \"type inference exceeds the sandbox work budget\")))",
			"         (ok (p15f-sbx (list typed dupdef (list 'def 'agent-task '(m) (list 'len (list 'list (p15f-dup 3 (p15f-chain 5)))))))))",
			"    (if (and (vecp ok) (and (eq (at ok 0) 'ok) (equal (at ok 1) 1)))",
			"      (p15f-first errs)",
			"      (cat \"F1-control FAILED: \" (format-sexp ok)))))",
		},
		"\n",
	)
}

// Phase 15F: run the F1 sandbox type-budget fixture under the default heap and the 64 KiB GC nursery.
// !caps: (!fs !exec)
func xatCheckP15F1(comp any, td any) any {
	lp := xatPathJoin(td, "p15_f1_budget.aln")
	writeFile(lp, xatP15F1Src())
	return xatFirstErr(
		[]any{
			xatCmdCallOk(comp, "--jit-aln", lp, "p15f-run", "\"OK\"", "Phase15F F1 sandbox type budgets"),
			xatExpectOkExact(
				[]any{comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "p15f-run"},
				"\"OK\"",
				"Phase15F F1 sandbox type budgets GC64K",
			),
		},
	)
}

// Phase 15: run untrusted JIT Tier-1, AOT E3/D1/A-H2, Phase 15E unique-entry checks, Tier-2 seccomp-bpf isolation, F2/F3 regressions, and CLI `--safe-jit`.
// !caps: (!io !fs !exec)
func xatRunPhase15(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	lp1 := xatPathJoin(td, "p15_tier1.aln")
	lp2 := xatPathJoin(td, "p15_tier2.aln")
	lp3 := xatPathJoin(td, "p15_iso_64m.aln")
	writeFile(lp1, xatP15Tier1Src())
	writeFile(lp2, xatP15Tier2Src())
	writeFile(lp3, xatP15Iso64mSrc())
	err := xatFirstErr(
		[]any{
			xatCmdCallOk(comp, "--jit-aln", lp1, "p15-tier1-run", "\"OK\"", "Phase15A Tier1 untrusted JIT"),
			xatExpectOkExact(
				[]any{comp, "--gc-size", "65536", "--jit-aln", lp1, "--call", "p15-tier1-run"},
				"\"OK\"",
				"Phase15A Tier1 untrusted JIT GC64K",
			),
			xatRunP15bAot(comp, td),
			xatRunP15eUniq(comp, td),
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lp2,
				"p15-tier2-run",
				"\"OK\"",
				"Phase15C Tier2 seccomp-bpf isolated JIT",
			),
			xatExpectOkExact(
				[]any{comp, "--gc-size", "65536", "--jit-aln", lp2, "--call", "p15-tier2-run"},
				"\"OK\"",
				"Phase15C Tier2 seccomp-bpf isolated JIT GC64K",
			),
			xatCmdCallOk(
				comp,
				"--jit-aln",
				lp3,
				"p15-iso-64m-run",
				"(#(ok 12) #(ok 12))",
				"Phase15C Tier2 isolated 64MiB guest budget (F2)",
			),
			xatCheckP15PeepF3(comp),
			xatCheckP15F1(comp, td),
			xatRunP15dCli(cliBin, comp, td),
		},
	)
	if (!(err == nil)) {
		return err
	} else {
		ms := xatMsSince(t0)
		print(alCat("  [PASS] Phase 15 (", alStr(ms), " ms): ", "Untrusted JIT Tier1(E1-E4/D1-D4/H1-H3/M1/A-C1/A-H1/A-M1/A-M3/A-M4 + AOT-E3/A-H2 + 2MiB-actor-D1 + GC64K + E-unique-entry-args) + ", "Tier2(seccomp-bpf Seccomp:2+NoNewPrivs:1/BigInt/map/timeout/OOM/caps/6arg/raw/big-reply/E1-H1) + ", "CLI(--safe-jit/--sandbox/--json/--file-arg/B-H1/B-L1) + F1(sandbox type budgets) OK"))
		return nil
	}
}

// Write and compile a list of negative `.aln` cases via the CLI, asserting each fails with its required diagnostic tokens.
// !caps: (!fs !exec)
func xatCheckCliRejectsLoop(cliBin any, comp any, td any, cases any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		stem := nth(0, c)
		src := nth(1, c)
		flags := nth(2, c)
		toks := nth(3, c)
		lbl := nth(4, c)
		lp := xatPathJoin(td, alCat(stem, ".aln"))
		bp := xatPathJoin(td, alCat(stem, "_bad_elf"))
		_w := writeFile(lp, src)
		argv := append([]any{cliBin, "--compiler", comp, "--file", lp}, append(flags, []any{"--bin", bp}))
		err := xatExpectFailTokens(argv, toks, lbl)
		if (!(err == nil)) {
			return err
		} else {
			return xatCheckCliRejectsLoop(cliBin, comp, td, alTail(cases))
		}
	}
}

// Execute a compiled binary with `ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1` and parse `GC_COLLECTIONS=` and `ALLOC_BYTES=`.
// !caps: !exec
func xatRunEnvStats(bin any, args any, label any) (any, any, any, any, any) {
	cmd := append(
		[]any{
			"/bin/sh",
			"-c",
			"bin=\"$1\"; shift; ALIEN_GC_STATS=1 ALIEN_PROFILE_JSON=1 exec \"$bin\" \"$@\"",
			"_",
			bin,
		},
		args,
	)
	res := sysExec(cmd, "")
	rc := alHead(res)
	out := alHead(alTail(res))
	err := nth(2, res)
	if (!(rc == 0)) {
		return alCat(label, " exited rc=", alStr(rc), " out=", xatTrunc(out, 160), " err=", xatTrunc(err, 160)), 0, -1, out, err
	} else {
		return nil, xatExtractIntAfter(err, "GC_COLLECTIONS="), xatExtractIntAfter(err, "ALLOC_BYTES="), out, err
	}
}

// Return the Phase 16A fixture exercising dual `$u` unboxed i64, overflow traps, shrink-wrapping, 29-sym `case`, HAMT symbol inline, and GPR LICM.
func xatP15aSrc() any {
	return stringJoin(
		[]any{
			"(struct p15box (a i64) (b i64) (lbl str))",
			"(def- p15-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))",
			"(def- p15-need-i64 ((x i64)) -> i64",
			"  (if (fx= x -999999) 0 (fx+ x 1)))",
			"(def- p15-u-loop ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc (p15-u-loop (fx+ i 1) n (p15-add-i64 acc i))))",
			"(def- p15-sw-leaf (x y)",
			"  (if (pairp x)",
			"    (if (fx< y 10) (car x) y)",
			"    (if (null x) -1 (if (fx= y 0) 99 y))))",
			"(def- p15-sw-shad-param (pairp v)",
			"  (if (pairp v) 10 20))",
			"(def- p15-sw-shad-let (x)",
			"  (let ((pairp (lambda (v) (eq v 77))))",
			"    (if (pairp x) 111 222)))",
			"(def- p15-symcase (s)",
			"  (case s",
			"    (car 1) (cdr 2) (cond 3) (cons 4) (<= 5) (>= 6)",
			"    (quote 7) (if 8) (let 9) (let* 10) (and 11) (or 12)",
			"    (case 13) (lambda 14) (progn 15) (setq 16) (while 17)",
			"    (def 18) (def- 19) (defun 20) (struct 21) (data 22)",
			"    (match 23) (vec 24) (map 25) (list 26) (null 27)",
			"    (not 28) (eq 29) (else 999)))",
			"(def- p15-symcase-all (xs acc)",
			"  (if (null xs) (reverse acc)",
			"    (p15-symcase-all (cdr xs) (cons (p15-symcase (car xs)) acc))))",
			"(def- p15-hamt-fill ((i i64) (n i64) (m map)) -> map",
			"  (if (fx>= i n) m (p15-hamt-fill (fx+ i 1) n (put m (sym (cat \"hk-\" (str i))) (fx+ (fx* i 3) 1)))))",
			"(def- p15-hamt-chk ((i i64) (n i64) (m map)) -> bool",
			"  (if (fx>= i n) t",
			"    (let ((k (sym (cat \"hk-\" (str i)))))",
			"      (if (and (has m k) (fx= (get m k) (fx+ (fx* i 3) 1)))",
			"        (p15-hamt-chk (fx+ i 1) n m)",
			"        nil))))",
			"(def- p15-hamt-dyn ((m map) k)",
			"  (list (has m k) (get m k)))",
			"(def- p15-licm-loop ((i i64) (n i64) (v vec) (bx p15box) (s str) (iv i64-vec) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (p15-licm-loop (fx+ i 1) n v bx s iv",
			"      (fx+ acc (fx+ (vec-len v) (fx+ (len s) (fx+ (i64-vec-len iv) (fx+ (p15box-a bx) (p15box-b bx)))))))))",
			"(def p15a-run () !try",
			"  (let* ((u-sum (p15-u-loop 0 200 0))",
			"         (u-ok (p15-need-i64 41))",
			"         (big (+ 4611686018427387904 4611686018427387904))",
			"         (tbig1 (xa-try (lambda () (p15-need-i64 big))))",
			"         (tbig2 (xa-try (lambda () (funcall p15-need-i64 big))))",
			"         (ok-big1 (and (vecp tbig1) (and (eq (at tbig1 0) 'err) (fx>= (string-find (at tbig1 1) \"i64 overflow\" 0) 0))))",
			"         (ok-big2 (and (vecp tbig2) (and (eq (at tbig2 0) 'err) (fx>= (string-find (at tbig2 1) \"i64 overflow\" 0) 0))))",
			"         (sw-res (list (p15-sw-leaf '(7 8) 3) (p15-sw-leaf '(7 8) 20) (p15-sw-leaf nil 0) (p15-sw-leaf 5 0) (p15-sw-leaf 5 4)))",
			"         (sw-shad (list (p15-sw-shad-param (lambda (z) (fx= z 5)) 5)",
			"                        (p15-sw-shad-param (lambda (z) (fx= z 5)) 6)",
			"                        (p15-sw-shad-let '(1 2))",
			"                        (p15-sw-shad-let 77)))",
			"         (kws '(car cdr cond cons <= >= quote if let let* and or case lambda progn setq while def def- defun struct data match vec map list null not eq))",
			"         (sc-hits (p15-symcase-all kws nil))",
			"         (sc-miss (p15-symcase-all (list 42 \"car\" '(car) nil t 'unknown 'foo 'c 'ca 'carx 'con 'consx '>=x) nil))",
			"         (msmall (put (put (put (put (put (map) 'alpha 10) 'beta 20) 'gamma 30) 'delta 40) 'epsilon 50))",
			"         (mmix (put (put (put msmall \"strk\" 91) 42 92) nil 93))",
			"         (mbig (p15-hamt-fill 0 128 (map)))",
			"         (hamt-res (list (has msmall 'alpha) (get msmall 'alpha) (has msmall 'zeta) (get msmall 'zeta)",
			"                         (p15-hamt-dyn mmix 'beta) (p15-hamt-dyn mmix \"strk\")",
			"                         (p15-hamt-dyn mmix 42) (p15-hamt-dyn mmix nil) (p15-hamt-dyn mmix 'nope)",
			"                         (p15-hamt-chk 0 128 mbig) (has mbig 'hk-999) (get mbig 'hk-127)))",
			"         (licm-s (p15-licm-loop 0 500 (vec 1 2 3 4 5) (make-p15box 10 15 \"tag\") \"abcdefg\" (i64-vec-make 3 1) 0)))",
			"    (list u-sum u-ok ok-big1 ok-big2 sw-res sw-shad sc-hits sc-miss hamt-res licm-s)))",
		},
		"\n",
	)
}

// Return expected output for `p15a-run`.
func xatP15aExp() any {
	return alCat("(19900 42 t t (7 20 -1 99 4) (10 20 222 111)", " (1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29)", " (999 999 999 999 999 999 999 999 999 999 999 999 999)", " (t 10 nil nil (t 20) (t 91) (t 92) (t 93) (nil nil) t nil 382)", " 20000)")
}

// Return the Phase 16B fixture testing cross-call `$f64` ABI, `p15rf` GC64K churn, scalar replacement (cons/vec/struct/data + L2R order), and f64 cmp.
func xatP15bSrc() any {
	return stringJoin(
		[]any{
			"(struct p15sra-st (x i64) (y i64))",
			"(struct p15sra-fst (x f64) (y f64))",
			"(struct p15rf (a f64) (b f64))",
			"(data p15sra-adt (PSNone) (PSPair (a i64) (b i64)))",
			"(def- p15-f64-k ((x f64) (y f64) (z f64) (n i64)) -> f64",
			"  (if (fx<= n 0) (f64+ x (f64* y z))",
			"    (p15-f64-k (f64+ x (f64/ (f64 1) (f64 8))) (f64+ y (f64/ (f64 1) (f64 4))) z (fx- n 1))))",
			"(def- p15-f64-loop ((i i64) (n i64) (acc f64)) -> f64",
			"  (if (fx>= i n) acc",
			"    (p15-f64-loop (fx+ i 1) n (p15-f64-k acc (f64/ (f64 1) (f64 2)) (f64/ (f64 1) (f64 2)) 3))))",
			"(def- p15-rf-vec-read ((v vec) (x any) (k f64)) -> f64",
			"  (let ((s1 (vec-ref v 0))",
			"        (s2 (at x 1)))",
			"    (if (vecp (car (at v 2)))",
			"      (f64+ k (f64+ (p15rf-a s1) (f64+ (p15rf-b s1) (f64+ (p15rf-a s2) (p15rf-b s2)))))",
			"      (f64 -1))))",
			"(def- p15-rf-dot ((s1 p15rf) (s2 p15rf)) -> f64",
			"  (f64+ (f64* (p15rf-a s1) (p15rf-a s2)) (f64* (p15rf-b s1) (p15rf-b s2))))",
			"(def- p15-rf-keep ((v vec) (s p15rf) (x any)) -> f64",
			"  (f64+ (p15rf-a s) (f64+ (p15rf-b (vec-ref v 0)) (p15rf-a (at x 1)))))",
			"(def- p15-rf-churn ((i i64) (n i64) (acc f64)) -> f64",
			"  (if (fx>= i n) acc",
			"    (let* ((s1 (make-p15rf (f64 1) (f64 2)))",
			"           (s2 (make-p15rf (f64 3) (f64 4)))",
			"           (trash (cons (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3)) (list 'gc-churn (str i))))",
			"           (holder (vec s1 s2 trash)))",
			"      (p15-rf-churn (fx+ i 1) n",
			"        (f64+ acc (f64+ (p15-rf-vec-read holder holder (f64 0))",
			"                        (f64+ (p15-rf-dot (vec-ref holder 0) (at holder 1))",
			"                              (p15-rf-keep holder s1 holder))))))))",
			"(def- p15-sra-cons ((a i64) (b i64)) -> i64",
			"  (let ((p (cons (fx+ a 1) (fx+ b 2)))) (fx+ (car p) (cdr p))))",
			"(def- p15-sra-vec ((a i64) (b i64)) -> i64",
			"  (let ((v (vec a b (fx+ a b)))) (fx+ (vec-ref v 2) (fx+ (vec-ref v 1) (vec-ref v 0)))))",
			"(def- p15-sra-struct ((a i64) (b i64)) -> i64",
			"  (let ((s (make-p15sra-st (fx* a 2) (fx* b 3)))",
			"        (fs (make-p15sra-fst (f64 a) (f64 b))))",
			"    (fx+ (fx+ (p15sra-st-y s) (p15sra-st-x s)) (f64->int (f64+ (p15sra-fst-x fs) (p15sra-fst-y fs))))))",
			"(def- p15-sra-data ((a i64) (b i64)) -> i64",
			"  (let ((d (PSPair (fx+ a 5) (fx+ b 7))))",
			"    (fx+ (pspair-b d) (pspair-a d))))",
			"(def- p15-sra-drain2 () !actors",
			"  (let* ((a (recv)) (b (recv))) (fx+ (fx* a 10) b)))",
			"(def- p15-sra-drain3 () !actors",
			"  (let* ((a (recv)) (b (recv)) (c (recv))) (fx+ (fx* (fx+ (fx* a 10) b) 10) c)))",
			"(def- p15-sra-order () (!actors !try)",
			"  (let* ((me (self))",
			"         (pc (cons (progn (send me 1) 10)",
			"                   (progn (send me 2) 20)))",
			"         (lc (p15-sra-drain2))",
			"         (vc (+ (cdr pc) (car pc)))",
			"         (pv (vec (progn (send me 1) 100)",
			"                  (progn (send me 2) 200)",
			"                  (progn (send me 3) 300)))",
			"         (lv (p15-sra-drain3))",
			"         (vv (+ (vec-ref pv 2) (+ (vec-ref pv 1) (vec-ref pv 0))))",
			"         (ps (make-p15sra-st (progn (send me 1) 7)",
			"                             (progn (send me 2) 8)))",
			"         (ls (p15-sra-drain2))",
			"         (vs (+ (p15sra-st-y ps) (p15sra-st-x ps)))",
			"         (pd (PSPair (progn (send me 1) 9)",
			"                     (progn (send me 2) 11)))",
			"         (ld (p15-sra-drain2))",
			"         (vd (+ (pspair-b pd) (pspair-a pd)))",
			"         (tverr (xa-try (lambda () (let ((v (vec (error \"e-first\") (error \"e-second\")))) (vec-ref v 1))))))",
			"    (list lc vc lv vv ls vs ld vd",
			"          (and (vecp tverr) (and (eq (at tverr 0) 'err) (fx>= (string-find (at tverr 1) \"e-first\" 0) 0))))))",
			"(def- p15-sra-loop ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (p15-sra-loop (fx+ i 1) n",
			"      (fx+ acc (fx+ (p15-sra-cons i 1) (fx+ (p15-sra-vec i 2) (fx+ (p15-sra-struct i 3) (p15-sra-data i 4))))))))",
			"(def- p15-f64-le-trap ((x f64) (p vec)) -> f64",
			"  (if (<= (f64+ x x) x) (f64+ x (f64 1)) (f64 (vec-len p))))",
			"(def- p15-f64-cmp-ok ((x f64) (p vec)) -> f64",
			"  (if (< (f64+ x x) x) (f64+ x (f64 1)) (if (> x (f64 0)) (f64 (vec-len p)) (f64 -1))))",
			"(def- p15-f64-xmm-clob ((x f64) (y f64)) -> f64",
			"  (f64+ x (if (f64< x y) (f64 1) (f64 2))))",
			"(def- p15-f64-parlet ((x f64) (y f64)) -> f64",
			"  (let ((w (let ((a x)) a)))",
			"    (if (< (let ((b w)) b) y) (f64+ w (f64 1)) (f64+ w (f64 2)))))",
			"(def p15b-f64-only ()",
			"  (f64->int (p15-f64-loop 0 3000 (f64 0))))",
			"(def p15-g64-k (x y z n)",
			"  (if (fx<= n 0) (f64+ x (f64* y z))",
			"    (p15-g64-k (f64+ x (f64/ (f64 1) (f64 8))) (f64+ y (f64/ (f64 1) (f64 4))) z (fx- n 1))))",
			"(def p15-g64-loop (i n acc)",
			"  (if (fx>= i n) acc",
			"    (p15-g64-loop (fx+ i 1) n (p15-g64-k acc (f64/ (f64 1) (f64 2)) (f64/ (f64 1) (f64 2)) 3))))",
			"(def p15b-f64-boxed ()",
			"  (f64->int (p15-g64-loop 0 3000 (f64 0))))",
			"(def p15b-run () (!actors !try)",
			"  (let ((tle (xa-try (lambda () (p15-f64-le-trap (f64 -3) (vec 1 2 3))))))",
			"    (list (f64->int (p15-f64-loop 0 3000 (f64 0)))",
			"          (p15-sra-loop 0 20 0)",
			"          (p15-sra-order)",
			"          (f64->int (p15-rf-churn 0 1200 (f64 0)))",
			"          (list (and (vecp tle) (and (eq (at tle 0) 'err) (fx>= (string-find (at tle 1) \"Expected integer\" 0) 0)))",
			"                (f64->int (p15-f64-cmp-ok (f64 -3) (vec 1 2 3)))",
			"                (f64->int (p15-f64-cmp-ok (f64 2) (vec 1 2 3 4)))",
			"                (f64->int (p15-f64-xmm-clob (f64 3) (f64 5)))",
			"                (f64->int (p15-f64-xmm-clob (f64 7) (f64 2)))",
			"                (f64->int (p15-f64-parlet (f64 3) (f64 5)))",
			"                (f64->int (p15-f64-parlet (f64 7) (f64 2)))))))",
		},
		"\n",
	)
}

// Return the Phase 16C bounds-check elimination fixture (vec/i64-vec/f64-vec/u8-vec/str, rebinding, `requires` OOB, and shadowed let-len guards).
func xatP15cSrc() any {
	return stringJoin(
		[]any{
			"(def- p15-bce-vec ((v vec) (i i64) (acc i64)) -> i64",
			"  (if (and (fx>= i 0) (fx< i (vec-len v)))",
			"    (p15-bce-vec v (fx+ i 1) (fx+ acc (vec-ref v i)))",
			"    acc))",
			"(def- p15-bce-i64v ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (and (fx>= i 0) (fx< i n))",
			"    (if (fx<= n (i64-vec-len v))",
			"      (p15-bce-i64v v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))",
			"      acc)",
			"    acc))",
			"(def- p15-bce-f64v ((v f64-vec) (i i64) (acc f64)) -> f64",
			"  (if (and (fx>= i 0) (fx< i (f64-vec-len v)))",
			"    (p15-bce-f64v v (fx+ i 1) (f64+ acc (f64-vec-ref v i)))",
			"    acc))",
			"(def- p15-bce-u8v ((v u8-vec) (i i64) (acc i64)) -> i64",
			"  (if (and (fx>= i 0) (fx< i (u8-vec-len v)))",
			"    (p15-bce-u8v v (fx+ i 1) (fx+ acc (u8-vec-ref v i)))",
			"    acc))",
			"(def- p15-bce-str ((s str) (i i64) (acc i64)) -> i64",
			"  (if (and (fx>= i 0) (fx< i (len s)))",
			"    (p15-bce-str s (fx+ i 1) (fx+ acc (at s i)))",
			"    acc))",
			"(def- p15-bce-rebind ((v vec) (k i64))",
			"  (let ((i k))",
			"    (if (and (fx>= i 0) (fx< i (vec-len v)))",
			"      (let ((i 99)) (vec-ref v i))",
			"      0)))",
			"(def- p15-bce-req-oob ((v vec) (i i64))",
			"  (requires (and (fx>= i 0) (fx< i (vec-len v))))",
			"  (vec-ref v i))",
			"(def- p15-bce-let-shad ((v i64-vec) (i i64)) -> i64",
			"  (let ((n (i64-vec-len v)) (v (i64-vec-make 1 42)))",
			"    (if (and (fx>= i 0) (fx< i n)) (i64-vec-ref v i) 0)))",
			"(def- p15-bce-let-shad-f64 ((v f64-vec) (i i64)) -> f64",
			"  (let ((n (f64-vec-len v)) (v (f64-vec-from-list (list (f64 42)))))",
			"    (if (and (fx>= i 0) (fx< i n)) (f64-vec-ref v i) (f64 0))))",
			"(def p15c-run () !try",
			"  (let* ((v (vec 10 20 30 40))",
			"         (iv (i64-vec-from-list '(1 2 3 4 5)))",
			"         (fv (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
			"         (uv (u8-vec-from-list '(10 20 30 40 50)))",
			"         (iv10 (i64-vec-make 10 7))",
			"         (fv10 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8) (f64 9) (f64 10))))",
			"         (tmut (xa-try (lambda () (p15-bce-rebind v 1))))",
			"         (treq (xa-try (lambda () (p15-bce-req-oob v 10))))",
			"         (tlsh (xa-try (lambda () (p15-bce-let-shad iv10 5))))",
			"         (tlshf (xa-try (lambda () (p15-bce-let-shad-f64 fv10 5))))",
			"         (ok-mut (and (vecp tmut) (and (eq (at tmut 0) 'err) (fx>= (string-find (at tmut 1) \"out of bounds\" 0) 0))))",
			"         (ok-req (and (vecp treq) (and (eq (at treq 0) 'err) (fx>= (string-find (at treq 1) \"out of bounds\" 0) 0))))",
			"         (ok-lsh (and (vecp tlsh) (and (eq (at tlsh 0) 'err) (fx>= (string-find (at tlsh 1) \"out of bounds\" 0) 0))))",
			"         (ok-lshf (and (vecp tlshf) (and (eq (at tlshf 0) 'err) (fx>= (string-find (at tlshf 1) \"out of bounds\" 0) 0)))))",
			"    (list (p15-bce-vec v 0 0)",
			"          (p15-bce-i64v iv 0 5 0)",
			"          (f64->int (p15-bce-f64v fv 0 (f64 0)))",
			"          (p15-bce-u8v uv 0 0)",
			"          (p15-bce-str \"ABC\" 0 0)",
			"          ok-mut ok-req ok-lsh ok-lshf)))",
		},
		"\n",
	)
}

// Return the Phase 16D 8/32-wide AVX2 packed-vector fixture (`f32-vec`, `i32-vec`, `u8-vec` math, wrap, poly ops, HAMT, FBIP, traps, and actors).
func xatP15dSrc() any {
	return stringJoin(
		[]any{
			"(def- p15-rep ((i i64) (n i64) (base i64) (acc list)) -> list",
			"  (if (fx>= i n) (reverse acc) (p15-rep (fx+ i 1) n base (cons (fx+ base i) acc))))",
			"(def- p15-rep-f64 ((i i64) (n i64) (acc list)) -> list",
			"  (if (fx>= i n) (reverse acc) (p15-rep-f64 (fx+ i 1) n (cons (f64 (fxmod i 4)) acc))))",
			"(def- p15-chk-i32-all ((v i32-vec) (i i64) (n i64) (want i64)) -> bool",
			"  (if (fx>= i n) t (if (fx= (i32-vec-ref v i) want) (p15-chk-i32-all v (fx+ i 1) n want) nil)))",
			"(def- p15-fbip-f32 ((v f32-vec) (i i64) (n i64)) -> f32-vec",
			"  (if (fx>= i n) v (p15-fbip-f32 (f32-vec-set v (fxand i 7) (f64 (fx+ (fxand i 7) 1))) (fx+ i 1) n)))",
			"(def- p15-fbip-i32 ((v i32-vec) (i i64) (n i64)) -> i32-vec",
			"  (if (fx>= i n) v (p15-fbip-i32 (i32-vec-set v (fxand i 7) (fx* i 3)) (fx+ i 1) n)))",
			"(def- p15-fbip-u8 ((v u8-vec) (i i64) (n i64)) -> u8-vec",
			"  (if (fx>= i n) v (p15-fbip-u8 (u8-vec-set v (fxand i 7) (fxand (fx* i 7) 255)) (fx+ i 1) n)))",
			"(def- p15-gc-churn ((i i64) (acc list)) -> i64",
			"  (if (fx>= i 1500) (len acc) (p15-gc-churn (fx+ i 1) (cons (vec i 1 2 3) acc))))",
			"(def- p15-is-err (r)",
			"  (and (vecp r) (eq (at r 0) 'err)))",
			"(def- p15-actor-worker (parent) !actors",
			"  (let ((fv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))",
			"        (iv (i32-vec-from-list '(10 -20 30)))",
			"        (bv (u8-vec-from-list '(5 10 250))))",
			"    (send parent (list fv iv bv))))",
			"(def p15d-run () (!try !actors)",
			"  (let* ((fv0 (f32-vec-make 0 (f64 1)))",
			"         (iv0 (i32-vec-make 0 1))",
			"         (bv0 (u8-vec-make 0 1))",
			"         (preds-ok (and (and (f32-vecp fv0) (and (i32-vecp iv0) (u8-vecp bv0)))",
			"                        (and (not (f32-vecp iv0)) (and (not (i32-vecp bv0)) (not (u8-vecp fv0))))))",
			"         (fv17a (f32-vec-from-list (p15-rep-f64 0 17 nil)))",
			"         (fv17b (f32-vec-make 17 (f64 2)))",
			"         (fv-add (f32-vec-add fv17a fv17b))",
			"         (fv-sc (f32-vec-scale fv17b (f64 \"0.5\")))",
			"         (fv-dot (f64->int (f32-vec-dot fv17a fv17b)))",
			"         (fv-sum (f64->int (f32-vec-sum fv-add)))",
			"         (fv-sc-sum (f64->int (f32-vec-sum fv-sc)))",
			"         (fv33 (f32-vec-make 33 (f64 \"1.5\")))",
			"         (fv33-dot (f64->int (f32-vec-dot fv33 fv33)))",
			"         (iv-max (i32-vec-make 33 2147483647))",
			"         (iv-one (i32-vec-make 33 1))",
			"         (iv-wadd (i32-vec-add iv-max iv-one))",
			"         (iv-min (i32-vec-from-list '(-2147483648 10 -20 5)))",
			"         (iv-neg (i32-vec-from-list '(-1 20 -30 -5)))",
			"         (iv-wneg (i32-vec-add iv-min iv-neg))",
			"         (iv-65k (i32-vec-make 33 65536))",
			"         (iv-1..33 (i32-vec-from-list (p15-rep 0 33 1 nil)))",
			"         (iv-ok (and (p15-chk-i32-all iv-wadd 0 33 -2147483648)",
			"                     (and (fx= (i32-vec-ref iv-wneg 0) 2147483647)",
			"                          (and (fx= (i32-vec-ref iv-wneg 1) 30)",
			"                               (and (fx= (i32-vec-dot iv-65k iv-65k) 141733920768)",
			"                                    (and (fx= (i32-vec-sum (i32-vec-from-list '(2147483647 2147483647))) 4294967294)",
			"                                         (fx= (i32-vec-dot iv-1..33 iv-one) 561)))))))",
			"         (uv65 (u8-vec-from-list (p15-rep 0 65 10 nil)))",
			"         (uv-ok (and (fx= (u8-vec-find uv65 10 0) 0)",
			"                     (and (fx= (u8-vec-find uv65 25 0) 15)",
			"                          (and (fx= (u8-vec-find uv65 41 0) 31)",
			"                               (and (fx= (u8-vec-find uv65 42 0) 32)",
			"                                    (and (fx= (u8-vec-find uv65 74 0) 64)",
			"                                         (and (fx= (u8-vec-find uv65 10 1) -1)",
			"                                              (and (fx= (u8-vec-find uv65 255 0) -1)",
			"                                                   (and (fx= (u8-vec-find uv65 74 65) -1)",
			"                                                        (and (fx= (u8-vec-find bv0 1 0) -1)",
			"                                                             (fx= (u8-vec-sum uv65) 2730)))))))))))",
			"         (fv4 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
			"         (iv4 (i32-vec-from-list '(1 2 3 4)))",
			"         (bv4 (u8-vec-from-list '(1 2 3 4)))",
			"         (poly-ok (and (and (fx= (len fv4) 4) (and (fx= (len iv4) 4) (fx= (len bv4) 4)))",
			"                       (and (and (fx= (f64->int (at fv4 2)) 3) (and (fx= (at iv4 2) 3) (fx= (at bv4 2) 3)))",
			"                            (let ((fv4b (put fv4 1 (f64 9))) (iv4b (put iv4 1 9)) (bv4b (put bv4 1 9)))",
			"                              (and (fx= (f64->int (at fv4 1)) 2)",
			"                                   (and (fx= (f64->int (at fv4b 1)) 9)",
			"                                        (and (fx= (at iv4 1) 2) (and (fx= (at iv4b 1) 9)",
			"                                             (and (fx= (at bv4 1) 2) (fx= (at bv4b 1) 9))))))))))",
			"         (fv4-2 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
			"         (iv4-2 (i32-vec-from-list '(1 2 3 4)))",
			"         (bv4-2 (u8-vec-from-list '(1 2 3 4)))",
			"         (hm (put (put (put (map) fv4 'fk) iv4 'ik) bv4 'bk))",
			"         (eq-hm-sexp-ok (and (and (equal fv4 fv4-2) (and (equal iv4 iv4-2) (equal bv4 bv4-2)))",
			"                             (and (and (not (equal fv4 iv4)) (and (not (equal iv4 bv4)) (not (equal fv4 bv4))))",
			"                                  (and (and (has hm fv4-2) (and (has hm iv4-2) (and (has hm bv4-2) (not (has hm fv17a)))))",
			"                                       (and (and (eq (get hm fv4-2) 'fk) (and (eq (get hm iv4-2) 'ik) (eq (get hm bv4-2) 'bk)))",
			"                                            (and (equal (format-sexp fv4) \"#<f32-vec:4>\")",
			"                                                 (and (equal (format-sexp iv4) \"#<i32-vec:4>\")",
			"                                                      (equal (format-sexp bv4) \"#<u8-vec:4>\"))))))))",
			"         (_ch (p15-gc-churn 0 nil))",
			"         (fb-f (p15-fbip-f32 (f32-vec-make 8 (f64 0)) 0 24))",
			"         (fb-i (p15-fbip-i32 (i32-vec-make 8 0) 0 24))",
			"         (fb-u (p15-fbip-u8 (u8-vec-make 8 0) 0 24))",
			"         (fb-cow-src (f32-vec-make 4 (f64 5)))",
			"         (fb-cow-new (f32-vec-set fb-cow-src 0 (f64 9)))",
			"         (fbip-ok (and (fx= _ch 1500)",
			"                       (and (fx= (f64->int (f32-vec-sum fb-f)) 36)",
			"                            (and (fx= (i32-vec-ref fb-i 7) 69)",
			"                                 (and (fx= (u8-vec-ref fb-u 7) 161)",
			"                                      (and (fx= (f64->int (f32-vec-ref fb-cow-src 0)) 5)",
			"                                           (fx= (f64->int (f32-vec-ref fb-cow-new 0)) 9)))))))",
			"         (traps-ok (and (fx= (f64->int (f32-vec-ref fv4 -1)) 4)",
			"                        (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 4))))",
			"                             (and (p15-is-err (xa-try (lambda () (f32-vec-ref fv4 -5))))",
			"                                  (and (p15-is-err (xa-try (lambda () (f32-vec-set fv4 4 (f64 1)))))",
			"                                       (and (p15-is-err (xa-try (lambda () (f32-vec-add fv4 fv17a))))",
			"                                            (and (p15-is-err (xa-try (lambda () (f32-vec-make 2 \"bad\"))))",
			"                                                 (and (p15-is-err (xa-try (lambda () (i32-vec-ref iv4 4))))",
			"                                                      (and (p15-is-err (xa-try (lambda () (i32-vec-make 2 2147483648))))",
			"                                                           (and (p15-is-err (xa-try (lambda () (i32-vec-set iv4 0 -2147483649))))",
			"                                                                (and (p15-is-err (xa-try (lambda () (u8-vec-make 2 256))))",
			"                                                                     (and (p15-is-err (xa-try (lambda () (u8-vec-set bv4 0 -1))))",
			"                                                                          (and (p15-is-err (xa-try (lambda () (u8-vec-find bv4 1 5))))",
			"                                                                               (p15-is-err (xa-try (lambda () (u8-vec-find bv4 256 0)))))))))))))))))",
			"         (_pid (spawn p15-actor-worker (list (self))))",
			"         (amsg (recv))",
			"         (rfv (nth 0 amsg))",
			"         (riv (nth 1 amsg))",
			"         (rbv (nth 2 amsg))",
			"         (actor-ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))))",
			"                        (and (equal riv (i32-vec-from-list '(10 -20 30)))",
			"                             (and (equal rbv (u8-vec-from-list '(5 10 250)))",
			"                                  (and (fx= (f64->int (f32-vec-sum rfv)) 4)",
			"                                       (and (fx= (i32-vec-dot riv riv) 1400)",
			"                                            (fx= (u8-vec-find rbv 250 0) 2))))))))",
			"    (list preds-ok fv-dot fv-sum fv-sc-sum fv33-dot iv-ok uv-ok poly-ok eq-hm-sexp-ok fbip-ok traps-ok actor-ok)))",
		},
		"\n",
	)
}

// Phase 16A: verify env-var telemetry (`ALIEN_GC_STATS`/`ALIEN_PROFILE_JSON`) and -O1/-O2/GC64K parity for `xat-p15a-src`.
// !caps: (!io !fs !exec)
func xatCheckP15a(comp any, td any) (any, any) {
	tLp := xatPathJoin(td, "p15_telem.aln")
	tBp := xatPathJoin(td, "p15_telem_elf")
	_tw := writeFile(tLp, "(defun xa-cli-main () !io (let ((xs (list 10 20 30))) (print (len xs)) 0))\n")
	tce := xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", tLp, tBp, "Phase15A telem")
	if (!(tce == nil)) {
		return tce, 0
	} else {
		eb := xatFirstErr(
			[]any{
				xatCheckLddStatic(tBp, "Phase15A telem ELF64"),
				xatCheckObjdumpElf(tBp, "Phase15A telem ELF64"),
			},
		)
		if (!(eb == nil)) {
			return eb, 0
		} else {
			er, _gc, _ab, out, err := xatRunEnvStats(tBp, nil, "Phase15A telem run")
			if (!(er == nil)) {
				return er, 0
			} else {
				miss := xatCheckAllTokens(err, []any{"GC_COLLECTIONS=", "ALLOC_BYTES=", "{\"profile\":"})
				if (!(miss == nil)) {
					return alCat("Phase15A env telemetry ", miss, " in stderr: ", xatTrunc(err, 220)), 0
				} else if (!(alEqual(xatTrim(out), "3"))) {
					return alCat("Phase15A telem stdout expected 3 got ", xatTrim(out)), 0
				} else {
					return xatP14CheckParity(
						comp,
						td,
						"p15a_opts",
						xatP15aSrc(),
						"p15a-run",
						xatP15aExp(),
						true,
						"Phase15A",
					)
				}
			}
		}
	}
}

// Phase 16B: verify `$f64` ABI + SRA parity and assert the typed `p15b-f64-only` loop allocates >10x less than its
// untyped boxed twin `p15b-f64-boxed` at both -O1 and -O2 (AIR applies the unboxed `f64` internal ABI at -O1 too).
// !caps: (!io !fs !exec)
func xatCheckP15b(comp any, td any) any {
	exp := "(3000 2050 (12 30 123 600 12 15 12 20 t) 32400 (t -2 4 4 9 4 9))"
	ep, gc := xatP14CheckParity(comp, td, "p15b_f64_sra", xatP15bSrc(), "p15b-run", exp, true, "Phase15B")
	if (!(ep == nil)) {
		return alValues(ep, 0)
	} else if (gc <= 0) {
		return alValues(alCat("Phase15B GC64K expected >0 minor GCs for p15rf churn, got ", alStr(gc)), 0)
	} else {
		bp1 := xatPathJoin(td, "p15b_f64_sra_o1_elf")
		bp2 := xatPathJoin(td, "p15b_f64_sra_o2_elf")
		e1, _g1, ab1, o1, _er1 := xatRunEnvStats(bp1, []any{"--call", "p15b-f64-only"}, "Phase15B -O1 f64abi alloc")
		if (!(e1 == nil)) {
			return alValues(e1, 0)
		} else {
			e2, _g2, ab2, o2, _er2 := xatRunEnvStats(bp2, []any{"--call", "p15b-f64-only"}, "Phase15B -O2 f64abi alloc")
			if (!(e2 == nil)) {
				return alValues(e2, 0)
			} else {
				e3, _g3, abb, ob, _er3 := xatRunEnvStats(bp2, []any{"--call", "p15b-f64-boxed"}, "Phase15B -O2 boxed f64 alloc")
				if (!(e3 == nil)) {
					return alValues(e3, 0)
				} else if (!(alEqual(xatTrim(o1), "3000") && alEqual(xatTrim(o2), "3000") && alEqual(xatTrim(ob), "3000"))) {
					return alValues(alCat("Phase15B $f64 ABI result mismatch: O1=", xatTrim(o1), " O2=", xatTrim(o2), " boxed=", xatTrim(ob), " (expected 3000)"), 0)
				} else if ((abb < 50000) || (alWrap((ab1 * 10)) >= abb) || (alWrap((ab2 * 10)) >= abb)) {
					return alValues(alCat("Phase15B $f64 ABI alloc check failed: O1 ALLOC_BYTES=", alStr(ab1), " O2 ALLOC_BYTES=", alStr(ab2), " vs boxed ALLOC_BYTES=", alStr(abb)), 0)
				} else {
					return alValues(nil, gc)
				}
			}
		}
	}
}

// Phase 16D TCP check: verify `f32-vec`, `i32-vec`, and `u8-vec` values survive 2-process TCP actor serialization round-trips.
// !caps: (!io !fs !exec !actors)
func xatCheckP15dTcp(comp any, td any) any {
	base := (25000 + alMod(sysTimeNs(), 3499))
	p1S := alStr(base)
	p2S := alStr((base + 1))
	n1Lp := xatPathJoin(td, "p15d_n1.aln")
	n2Lp := xatPathJoin(td, "p15d_n2.aln")
	n2Bp := xatPathJoin(td, "p15d_n2_elf")
	writeFile(
		n1Lp,
		alCat("(defun run-n1 () (!net !actors) (progn (node-listen 1 ", p1S, ") ", "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) (pay (nth 2 msg)) ", "(rfv (nth 0 pay)) (riv (nth 1 pay)) (rbv (nth 2 pay)) ", "(ok (and (equal rfv (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2)))) ", "(and (equal riv (i32-vec-from-list '(10 -20 30))) ", "(and (equal rbv (u8-vec-from-list '(5 10 250))) ", "(and (fx= (f64->int (f32-vec-sum rfv)) 4) ", "(and (fx= (i32-vec-dot riv riv) 1400) ", "(fx= (u8-vec-find rbv 250 0) 2)))))))) ", "(node-connect 2 \"127.0.0.1\" rport) ", "(send rpid (list 'tcp-pvec-ok ok (f64->int (f32-vec-sum rfv)) (i32-vec-dot riv riv) (u8-vec-find rbv 250 0) pay)) ", "(recv))))\n"),
	)
	writeFile(
		n2Lp,
		alCat("(defun run-n2 () (!net !actors) (progn (node-listen 2 ", p2S, ") ", "(node-connect 1 \"127.0.0.1\" ", p1S, ") ", "(let* ((rm (make-pid 1 1)) ", "(pay (list (f32-vec-from-list (list (f64 \"0.5\") (f64 \"1.5\") (f64 2))) ", "(i32-vec-from-list '(10 -20 30)) ", "(u8-vec-from-list '(5 10 250))))) ", "(send rm (list (self) ", p2S, " pay)) ", "(let* ((ans (recv)) (rpay (nth 5 ans)) ", "(back-ok (and (equal (nth 0 rpay) (nth 0 pay)) ", "(and (equal (nth 1 rpay) (nth 1 pay)) (equal (nth 2 rpay) (nth 2 pay)))))) ", "(send rm 'bye) (list (nth 0 ans) (nth 1 ans) (nth 2 ans) (nth 3 ans) (nth 4 ans) back-ok)))))\n"),
	)
	ceN2 := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", n2Lp, n2Bp, "Phase15D tcp n2")
	if (!(ceN2 == nil)) {
		return ceN2
	} else {
		me := self()
		_w := spawn(xatTcpN1Worker, []any{me, comp, n1Lp})
		early := recvTimeout(750)
		if (!(early == nil)) {
			return alCat("Phase15D TCP Node1 exited prematurely: ", formatSexp(early))
		} else {
			rN2 := sysExec([]any{n2Bp, "--call", "run-n2"}, "")
			mN1 := recvTimeout(15000)
			if (mN1 == nil) {
				return "Phase15D TCP Node1 timed out!"
			} else {
				rN1 := alTail(mN1)
				if (!(alHead(rN1) == 0)) {
					return alCat("Phase15D TCP Node1 rc=", alStr(alHead(rN1)), " err=", nth(2, rN1))
				} else if (!(alHead(rN2) == 0)) {
					return alCat("Phase15D TCP Node2 rc=", alStr(alHead(rN2)), " err=", nth(2, rN2))
				} else if (!(alEqual(xatTrim(alHead(alTail(rN2))), "(tcp-pvec-ok t 4 1400 2 t)"))) {
					return alCat("Phase15D TCP Node2 mismatch: ", alHead(alTail(rN2)))
				} else if (!(alEqual(xatTrim(alHead(alTail(rN1))), "bye"))) {
					return alCat("Phase15D TCP Node1 stdout mismatch: ", alHead(alTail(rN1)))
				} else {
					return nil
				}
			}
		}
	}
}

// Return the Phase 16E optimizer soundness fixture (DCE/CSE/LICM trap preservation, allocation identity, shadowing, interproc BCE, 1031-arg indirect calls).
func xatP15eSrc() any {
	return stringJoin(
		[]any{
			"(def- t_add ((a i64) (b i64)) -> i64 (fx+ a b))",
			"(def- t_mul2 ((a i64)) -> i64 (t_add a a))",
			"(def- t_div0 ((x i64)) (/ 1 x))",
			"(def- t_rec_err ((n i64)) (if (fx<= n 0) (error \"rec-base-trap\") (t_rec_err (fx- n 1))))",
			"(def- p15e-dce-ok ((x i64)) -> i64",
			"  (let ((_u (t_add x 10)))",
			"    (let* ((_u1 (t_add x 3)) (_u2 (t_mul2 x)))",
			"      (fx+ x 5))))",
			"(def p15e-trap-div0 () (let ((_d (t_div0 0))) 42))",
			"(def p15e-trap-div0-ls () (let* ((_d (t_div0 0))) 42))",
			"(def p15e-trap-rec () (let ((_r (t_rec_err 3))) 42))",
			"(def p15e-trap-rec-ls () (let* ((a 1) (_r (t_rec_err 3))) (fx+ a 41)))",
			"(def- mkp (x) (cons x 1))",
			"(def- p15e-cse-ok ((x i64) (v vec) (m map))",
			"  (let ((c0 (t_add x 5)) (l0 (vec-len v)) (g0 (map-get m 'k)))",
			"    (let* ((a (t_add x 5))",
			"           (b (t_add x 5))",
			"           (l1 (vec-len v))",
			"           (l2 (vec-len v))",
			"           (g1 (map-get m 'k))",
			"           (g2 (map-get m 'k)))",
			"      (list c0 a b (t_add x 5) l0 l1 l2 (vec-len v) g0 g1 g2 (map-get m 'k)))))",
			"(def- p15e-cse-eq ()",
			"  (let ((a (mkp 7)) (b (mkp 7)))",
			"    (let ((c (cons 1 2)) (d (cons 1 2)))",
			"      (let* ((e (mkp 7)) (f (mkp 7)) (g (cons 1 2)) (h (cons 1 2)))",
			"        (list (eq a b) (eq c d) (eq e f) (eq g h)",
			"              (car a) (car b) (car c) (car d) (car e) (car f) (car g) (car h))))))",
			"(def- p15e-cse-shad ((x i64))",
			"  (let ((t0 (t_add x 1)))",
			"    (let ((r-arg (let ((x 100)) (t_add x 1)))",
			"          (r-tmp (let ((t0 999)) (list t0 (t_add x 1))))",
			"          (r-fn  (let ((t_add (lambda (a b) (fx* a b)))) (t_add x 1))))",
			"      (let* ((t1 (t_add x 2))",
			"             (s-arg (let* ((x 200)) (t_add x 2)))",
			"             (s-tmp (let* ((t1 888)) (list t1 (t_add x 2))))",
			"             (s-fn  (let* ((t_add (lambda (a b) (fx- a b)))) (t_add x 2))))",
			"        (list t0 r-arg r-tmp r-fn (t_add x 1) t1 s-arg s-tmp s-fn (t_add x 2))))))",
			"(def- p15e-cse-shad-read ((v vec))",
			"  (let ((t0 (vec-len v)))",
			"    (list t0",
			"          (let ((v (vec 1 2 3 4 5))) (vec-len v))",
			"          (let ((t0 999)) (list t0 (vec-len v)))",
			"          (let ((vec-len (lambda (z) 777))) (vec-len v))",
			"          (vec-len v))))",
			"(def- p15e-licm-loop ((i i64) (n i64) (a i64) (b i64) (v vec) (m map) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (p15e-licm-loop (fx+ i 1) n a b v m",
			"      (fx+ acc (fx+ (t_add a b) (fx+ (vec-ref v 0) (map-get m 'k)))))))",
			"(def- zloop (i n v)",
			"  (if (>= i n) 99",
			"    (let ((x (vec-ref v 10)))",
			"      (zloop (fx+ i 1) n v))))",
			"(def- zloop-typed ((i i64) (n i64) (v vec)) -> i64",
			"  (if (fx>= i n) 99",
			"    (let ((x (vec-ref v 10)))",
			"      (zloop-typed (fx+ i 1) n v))))",
			"(def- bloop (i n v)",
			"  (if (>= i n) 0",
			"    (progn (error \"first-trap\") (vec-ref v 10))))",
			"(def- bloop-typed ((i i64) (n i64) (v vec)) -> i64",
			"  (if (fx>= i n) 0",
			"    (progn (error \"first-trap\") (vec-ref v 10))))",
			"(def p15e-trap-bloop () (bloop 0 1 (vec 1)))",
			"(def p15e-trap-bloop-typed () (bloop-typed 0 1 (vec 1)))",
			"(def- p15e-bce-ip-eq ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc (p15e-bce-ip-eq v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))",
			"(def- p15e-bce-ip-le ((v i64-vec) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc (p15e-bce-ip-le v (fx+ i 1) n (fx+ acc (i64-vec-ref v i)))))",
			"(def- p15e-bce-fixlen ((v vec)) -> i64",
			"  (let ((n (vec-len v))) (if (fx= n 3) (vec-ref v 2) 0)))",
			"(def- p15e-bce-off ((s str) (i i64)) -> i64",
			"  (let ((n (len s))) (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (byte s (fx+ i 1)) 0)))",
			"(def- p15e-bce-off-loop ((s str) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (and (fx>= i 0) (fx< (fx+ i 1) n)) (p15e-bce-off-loop s (fx+ i 1) n (fx+ acc (byte s (fx+ i 1)))) acc))",
			"(def- ref-at ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))",
			"(def- ref-sum-rec ((v i64-vec) (i i64 (>= i 0)) (n i64 (and (>= n 0) (<= n (len v)))) (acc i64)) -> i64",
			"  (if (< i n) (ref-sum-rec v (+ i 1) n (+ acc (i64-vec-ref v i))) acc))",
			"(def- ref-sum ((v i64-vec) (n i64 (and (>= n 0) (<= n (len v))))) -> i64",
			"  (ref-sum-rec v 0 n 0))",
			"(def bad-ref ((v i64-vec) (i i64 (and (>= i 0) (< i (len v))))) (i64-vec-ref v i))",
			"(def p15e-bad-ref () (bad-ref (i64-vec-make 4 7) 999))",
			"(def bad-wrap ((v i64-vec) (i i64))",
			"  (if (and (fx>= i 0) (fx< (fx+ i 1) (i64-vec-len v))) (i64-vec-ref v (fx+ i 1)) -1))",
			"(def p15e-bad-wrap () (bad-wrap (i64-vec-make 4 7) 1152921504606846975))",
			"(def- p15e-f1 ((i i64) (n i64) (v vec)) -> i64 (if (fx< i n) (vec-ref v i) 0))",
			"(def- p15e-f2 ((i i64) (n i64) (v vec)) -> i64 (p15e-f1 i n v))",
			"(def- p15e-f3 ((i i64) (n i64) (v vec)) -> i64 (p15e-f2 i n v))",
			"(def- p15e-f4 ((i i64) (n i64) (v vec)) -> i64 (p15e-f3 i n v))",
			"(def- p15e-f5 ((i i64) (n i64) (v vec)) -> i64 (p15e-f4 i n v))",
			"(def p15e-bad-f1 () (p15e-f5 -2 999999 (vec 42)))",
			"(def p15e-bad-f1-hi () (p15e-f5 5 999999 (vec 42)))",
			"(def- p15e-sum-pre ((i i64) (n i64) (s vec) (acc i64)) -> i64",
			"  (if (fx>= i n) acc (p15e-sum-pre (fx+ i 1) n s (fx+ acc (vec-ref s i)))))",
			"(def p15e-bad-f2-let ()",
			"  (let ((s (vec 1 2 3 4 5)))",
			"    (let ((n (vec-len s)) (s (vec 99)))",
			"      (p15e-sum-pre 0 n s 0))))",
			"(def p15e-bad-f2-letstar ()",
			"  (let* ((s (vec 1 2 3 4 5)) (n (vec-len s)) (s (vec 99)))",
			"    (p15e-sum-pre 0 n s 0)))",
			"(def p15e-bad-f3 ()",
			"  (let ((k (f64->int (f64* (f64 500000000) (f64 10000000000)))))",
			"    (let ((_ (fx+ k 1))) 42)))",
			"(def- p15e-mkb (x) -> bool (p15e-hide (cons x 1)))",
			"(def- p15e-f4-cse ()",
			"  (let ((a (p15e-mkb 42)))",
			"    (eq a (p15e-mkb 42))))",
			"(def- p15e-lp-mkb ((n i64) x acc)",
			"  (if (fx<= n 0) acc (p15e-lp-mkb (fx- n 1) x (cons (p15e-mkb x) acc))))",
			"(def- p15e-lp-mkb-u ((n i64) x acc)",
			"  (let ((p (p15e-mkb x)))",
			"    (if (fx<= n 0) acc (p15e-lp-mkb-u (fx- n 1) x (cons p acc)))))",
			"(def- p15e-tot-i64 ((n i64)) -> i64 (fx+ n 1))",
			"(def- p15e-lp-guard ((n i64) bad (acc i64)) -> i64",
			"  (if (fx<= n 0) acc (p15e-lp-guard (fx- n 1) bad (fx+ acc (p15e-tot-i64 bad)))))",
			"(def- p15e-at-any (v) (let ((a (at v 0))) (eq a (at v 0))))",
			"(def- p15e-lp-at-any ((n i64) v acc)",
			"  (let ((a (at v 0)))",
			"    (if (fx<= n 0) acc (p15e-lp-at-any (fx- n 1) v (cons a acc)))))",
			"(def- p15e-hide (x) x)",
			"(def- p15e-mkv ((n i64)) -> vec (vec n))",
			"(def- p15e-f6 ((i i64) (v vec) (n i64)) -> i64",
			"  (let ((_w (p15e-mkv (p15e-hide \"bad\"))))",
			"    (let ((x (vec-ref v i)))",
			"      (if (fx<= n 0) x (p15e-f6 i v (fx- n 1))))))",
			"(def- p15e-f6b ((i i64) (v vec) (n i64) bad) -> i64",
			"  (let ((_w (p15e-mkv bad)))",
			"    (let ((x (vec-ref v i)))",
			"      (if (fx<= n 0) x (p15e-f6b i v (fx- n 1) bad)))))",
			"(def p15e-bad-f6 () (p15e-f6 0 (vec) 5))",
			"(def p15e-bad-f6b () (p15e-f6b 0 (vec) 5 \"bad\"))",
			"(def p15e-cond-dead () (cond (t 42) (unbound_after_t 99)))",
			"(def p15e-case-dead () (case 1 (else 42) (2 unbound_after_else)))",
			alCat("(def p15e-ind1031 () (let ((g vec)) (len (g ", xatP19Nums(0, 1031, nil), "))))"),
			alCat("(def p15e-ind1031-tail () (let ((g vec)) (g ", xatP19Nums(0, 1031, nil), ")))"),
			"(def p15e-run ()",
			"  (let* ((v (vec 10 20 30))",
			"         (v2 (vec 10 20))",
			"         (m (put (put (map) 'k 5) 'z 9))",
			"         (iv (i64-vec-from-list '(1 2 3 4 5)))",
			"         (n-iv (len iv))",
			"         (bce-ip-1 (p15e-bce-ip-eq iv 0 n-iv 0))",
			"         (bce-ip-2 (let ((k 3)) (if (and (fx>= k 0) (fx<= k (len iv))) (p15e-bce-ip-le iv 0 k 0) -1)))",
			"         (r-mkb (p15e-lp-mkb 2 42 nil))",
			"         (r-mkb-u (p15e-lp-mkb-u 2 42 nil))",
			"         (r-at (p15e-lp-at-any 2 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))) nil)))",
			"    (list (p15e-dce-ok 7)",
			"          (p15e-cse-ok 10 v m)",
			"          (p15e-cse-eq)",
			"          (p15e-cse-shad 5)",
			"          (p15e-cse-shad-read v2)",
			"          (p15e-licm-loop 0 100 3 4 v m 0)",
			"          (p15e-licm-loop 0 0 3 4 v m 0)",
			"          (zloop 5 5 (vec 1))",
			"          (zloop-typed 5 5 (vec 1))",
			"          bce-ip-1",
			"          bce-ip-2",
			"          (p15e-bce-fixlen v)",
			"          (p15e-bce-fixlen v2)",
			"          (p15e-bce-off \"ABC\" 0)",
			"          (p15e-bce-off \"ABC\" 2)",
			"          (p15e-bce-off-loop \"ABC\" 0 (len \"ABC\") 0)",
			"          (ref-at iv 4)",
			"          (ref-sum iv 4)",
			"          (p15e-f5 0 1 (vec 42))",
			"          (p15e-f4-cse)",
			"          (eq (car r-mkb) (cadr r-mkb))",
			"          (p15e-lp-mkb 0 42 nil)",
			"          (eq (car r-mkb-u) (cadr r-mkb-u))",
			"          (p15e-lp-guard 0 \"bad\" 77)",
			"          (p15e-at-any (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))",
			"          (eq (car r-at) (cadr r-at))",
			"          (p15e-cond-dead)",
			"          (p15e-case-dead)",
			"          (p15e-ind1031)",
			"          (len (p15e-ind1031-tail)))))",
		},
		"\n",
	)
}

// Return the Phase 16E F5 fixture ensuring CSE/LICM never merge freshly boxed reads from raw `f64` structs or packed float vectors.
func xatP15eF5Src() any {
	return stringJoin(
		[]any{
			"(struct P15ePt (x f64) (y f64))",
			"(def- p15e-vec-raw ((v vec)) (let ((a (vec-ref v 1))) (eq a (vec-ref v 1))))",
			"(def- p15e-lp-vec-raw ((n i64) (v vec) acc)",
			"  (let ((a (vec-ref v 1)))",
			"    (if (fx<= n 0) acc (p15e-lp-vec-raw (fx- n 1) v (cons a acc)))))",
			"(def- p15e-at-any2 (v) (let ((a (at v 0))) (eq a (at v 0))))",
			"(def- p15e-at-f64v ((v f64-vec)) (let ((a (at v 0))) (eq a (at v 0))))",
			"(def- p15e-lp-at-f64v ((n i64) (v f64-vec) acc)",
			"  (let ((a (at v 0)))",
			"    (if (fx<= n 0) acc (p15e-lp-at-f64v (fx- n 1) v (cons a acc)))))",
			"(def p15e-f5-run ()",
			"  (let ((pt (make-P15ePt (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))",
			"        (f3 (f32-vec-from-list (list (f64/ (f64 3) (f64 2)))))",
			"        (f6 (f64-vec-from-list (list (f64/ (f64 3) (f64 2))))))",
			"    (let ((r (p15e-lp-vec-raw 2 pt nil))",
			"          (r6 (p15e-lp-at-f64v 2 f6 nil)))",
			"      (list (p15e-vec-raw pt) (eq (car r) (cadr r)) (p15e-at-any2 f3) (p15e-at-f64v f6) (eq (car r6) (cadr r6))))))",
		},
		"\n",
	)
}

// Return expected output for `p15e-run`.
func xatP15eExp() any {
	return alCat("(12 (15 15 15 15 3 3 3 3 5 5 5 5) (nil nil nil nil 7 7 1 1 7 7 1 1)", " (6 101 (999 6) 5 6 7 202 (888 7) 3 7) (2 5 (999 2) 777 2)", " 2200 0 99 99 15 6 30 0 66 0 133 5 10", " 42 nil nil nil nil 77 nil nil 42 42 1031 1031)")
}

// Phase 16E: verify optimizer soundness across -O1/-O2/--check-contracts/GC64K, trap preservation, and dead-branch pre-codegen rejects.
// !caps: (!io !fs !exec)
func xatCheckP15e(cliBin any, comp any, td any) any {
	exp := xatP15eExp()
	lp := xatPathJoin(td, "p15e_opt_reg.aln")
	bp1 := xatPathJoin(td, "p15e_opt_reg_o1_elf")
	bp2 := xatPathJoin(td, "p15e_opt_reg_o2_elf")
	bpChk := xatPathJoin(td, "p15e_opt_reg_chk_elf")
	lam1032 := alCat("(def f () (if nil (lambda (", xatGenPrefixedLoop("p", 0, 1032, nil), ") 1) 42))\n")
	ep, _gc := xatP14CheckParity(
	comp,
	td,
	"p15e_opt_reg",
	xatP15eSrc(),
	"p15e-run",
	exp,
	true,
	"Phase15E-opt-reg",
)
	if (!(ep == nil)) {
		return ep
	} else {
		ef5, _gcf5 := xatP14CheckParity(
	comp,
	td,
	"p15e_f5_raw",
	xatP15eF5Src(),
	"p15e-f5-run",
	"(nil nil nil nil nil)",
	true,
	"Phase15E-F5-raw",
)
		if (!(ef5 == nil)) {
			return ef5
		} else {
			ebChk := xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "-O2", "--check-contracts", "--bin", bpChk},
				[]any{"Built"},
				"Phase15E build -O2 --check-contracts",
			)
			if (!(ebChk == nil)) {
				return ebChk
			} else {
				eRt := xatFirstErr(
					[]any{
						xatCallOk(bpChk, "p15e-run", exp, "Phase15E -O2 --check-contracts"),
						xatCmdCallOk(
							bpChk,
							"--gc-size",
							"65536",
							"p15e-run",
							exp,
							"Phase15E -O2 --check-contracts GC64K",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-trap-div0"},
							[]any{"Division by zero"},
							"Phase15E-trap-div0 -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-trap-div0"},
							[]any{"Division by zero"},
							"Phase15E-trap-div0 -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-trap-div0-ls"},
							[]any{"Division by zero"},
							"Phase15E-trap-div0-ls -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-trap-div0-ls"},
							[]any{"Division by zero"},
							"Phase15E-trap-div0-ls -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-trap-rec"},
							[]any{"rec-base-trap"},
							"Phase15E-trap-rec -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-trap-rec"},
							[]any{"rec-base-trap"},
							"Phase15E-trap-rec -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-trap-rec-ls"},
							[]any{"rec-base-trap"},
							"Phase15E-trap-rec-ls -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-trap-rec-ls"},
							[]any{"rec-base-trap"},
							"Phase15E-trap-rec-ls -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-trap-bloop"},
							[]any{"first-trap"},
							"Phase15E-trap-bloop -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-trap-bloop"},
							[]any{"first-trap"},
							"Phase15E-trap-bloop -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-trap-bloop-typed"},
							[]any{"first-trap"},
							"Phase15E-trap-bloop-typed -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-trap-bloop-typed"},
							[]any{"first-trap"},
							"Phase15E-trap-bloop-typed -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-ref"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-ref -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-ref"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-ref -O2",
						),
						xatExpectFailTokens(
							[]any{bpChk, "--call", "p15e-bad-ref"},
							[]any{"Contract violation"},
							"Phase15E-bad-ref -O2 --check-contracts",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-wrap"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-wrap -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-wrap"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-wrap -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-f1"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f1 -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-f1"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f1 -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-f1-hi"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f1-hi -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-f1-hi"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f1-hi -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-f2-let"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f2-let -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-f2-let"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f2-let -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-f2-letstar"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f2-letstar -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-f2-letstar"},
							[]any{"Index out of bounds"},
							"Phase15E-bad-f2-letstar -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-f3"},
							[]any{"Expected integer"},
							"Phase15E-bad-f3 -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-f3"},
							[]any{"Expected integer"},
							"Phase15E-bad-f3 -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-f6"},
							[]any{"Type error: expected i64"},
							"Phase15E-bad-f6 -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-f6"},
							[]any{"Type error: expected i64"},
							"Phase15E-bad-f6 -O2",
						),
						xatExpectFailTokens(
							[]any{bp1, "--call", "p15e-bad-f6b"},
							[]any{"Type error: expected i64"},
							"Phase15E-bad-f6b -O1",
						),
						xatExpectFailTokens(
							[]any{bp2, "--call", "p15e-bad-f6b"},
							[]any{"Type error: expected i64"},
							"Phase15E-bad-f6b -O2",
						),
					},
				)
				if (!(eRt == nil)) {
					return eRt
				} else {
					return xatCheckCliRejectsLoop(
						cliBin,
						comp,
						td,
						[]any{
							[]any{
								"p15e_rej_ub_o1",
								"(def f () (if nil totally_unbound_xyz 42))\n",
								[]any{"-O1"},
								[]any{"Unbound variable", "totally_unbound_xyz"},
								"Phase15E-rej-dead-unbound -O1",
							},
							[]any{
								"p15e_rej_ub_o2",
								"(def f () (if nil totally_unbound_xyz 42))\n",
								[]any{"-O2"},
								[]any{"Unbound variable", "totally_unbound_xyz"},
								"Phase15E-rej-dead-unbound -O2",
							},
							[]any{
								"p15e_rej_ar_o1",
								"(def f () (if nil (car 1 2) 42))\n",
								[]any{"-O1"},
								[]any{"Arity mismatch", "car"},
								"Phase15E-rej-dead-arity -O1",
							},
							[]any{
								"p15e_rej_ar_o2",
								"(def f () (if nil (car 1 2) 42))\n",
								[]any{"-O2"},
								[]any{"Arity mismatch", "car"},
								"Phase15E-rej-dead-arity -O2",
							},
							[]any{
								"p15e_rej_ty_o1",
								"(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n",
								[]any{"-O1"},
								[]any{"Type error", "f64+"},
								"Phase15E-rej-dead-type -O1",
							},
							[]any{
								"p15e_rej_ty_o2",
								"(def g ((n i64)) -> i64 n)\n(def f () (if nil (f64+ \"bad\" 1) 42))\n",
								[]any{"-O2"},
								[]any{"Type error", "f64+"},
								"Phase15E-rej-dead-type -O2",
							},
							[]any{
								"p15e_rej_ty2_o1",
								"(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n",
								[]any{"-O1"},
								[]any{"Type error", "f64+"},
								"Phase15E-rej-dead-type-ret -O1",
							},
							[]any{
								"p15e_rej_ty2_o2",
								"(def f () -> f64 (if nil (f64+ \"bad\" (f64 1)) (f64 42)))\n",
								[]any{"-O2"},
								[]any{"Type error", "f64+"},
								"Phase15E-rej-dead-type-ret -O2",
							},
							[]any{
								"p15e_rej_lp_o1",
								"(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n",
								[]any{"-O1"},
								[]any{"Arity mismatch", "xa-std-lparen"},
								"Phase15E-rej-dead-lparen1 -O1",
							},
							[]any{
								"p15e_rej_lp_o2",
								"(def f () (if (= 1 2) (xa-std-lparen 1) 42))\n",
								[]any{"-O2"},
								[]any{"Arity mismatch", "xa-std-lparen"},
								"Phase15E-rej-dead-lparen1 -O2",
							},
							[]any{
								"p15e_rej_lam1032_o1",
								lam1032,
								[]any{"-O1"},
								[]any{"Too many function parameters (max 1030)"},
								"Phase15E-rej-dead-lam1032 -O1",
							},
							[]any{
								"p15e_rej_lam1032_o2",
								lam1032,
								[]any{"-O2"},
								[]any{"Too many function parameters (max 1030)"},
								"Phase15E-rej-dead-lam1032 -O2",
							},
						},
					)
				}
			}
		}
	}
}

// Phase 16: run Sprint 1-2 compiler optimizations (16A-16C), AVX2 packed vectors + TCP (16D), and DCE/CSE/LICM/BCE soundness (16E).
// !caps: (!io !fs !exec !actors)
func xatRunPhase16(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	e15a, gcA := xatCheckP15a(comp, td)
	if (!(e15a == nil)) {
		return e15a
	} else {
		e15b, gcB := xatCheckP15b(comp, td)
		if (!(e15b == nil)) {
			return e15b
		} else {
			e15c, gcC := xatP14CheckParity(
	comp,
	td,
	"p15c_bce",
	xatP15cSrc(),
	"p15c-run",
	"(100 15 10 150 198 t t t t)",
	true,
	"Phase15C-BCE",
)
			if (!(e15c == nil)) {
				return e15c
			} else {
				e15d, gcD := xatP14CheckParity(
	comp,
	td,
	"p15d_pvec",
	xatP15dSrc(),
	"p15d-run",
	"(t 48 58 17 74 t t t t t t t)",
	true,
	"Phase15D-packed-vecs",
)
				if (!(e15d == nil)) {
					return e15d
				} else if (gcD <= 0) {
					return alCat("Phase15D GC64K expected >0 minor GCs for packed vec FBIP/CoW test, got ", alStr(gcD))
				} else {
					e15dTcp := xatCheckP15dTcp(comp, td)
					if (!(e15dTcp == nil)) {
						return e15dTcp
					} else {
						e15e := xatCheckP15e(cliBin, comp, td)
						if (!(e15e == nil)) {
							return e15e
						} else {
							ms := xatMsSince(t0)
							print(alCat("  [PASS] Phase 16 (", alStr(ms), " ms): ", "env-telem+dual-$u+shrink-wrap+29sym-case+HAMT-sym-inline+GPR-LICM+", "$f64-cross-call+p15rf-GC64K+SRA(cons/vec/struct/data+L2R)+BCE(let-shad/interproc/refinement/wrap)+DCE/CSE/LICM-soundness+O2-precheck+AVX2(f32/i32/u8-vec+tcp-pvec) ", "-O1==-O2==GC64K(", alStr(gcA), ",", alStr(gcB), ",", alStr(gcC), ",", alStr(gcD), ") OK"))
							return nil
						}
					}
				}
			}
		}
	}
}

// Return the Phase 17A explicit uniqueness (`!`) fixture exercising all 7 `!` container types and an in-place FBIP benchmark.
func xatP16aPosSrc() any {
	return stringJoin(
		[]any{
			"(def- p16-upd-vec ((v !vec) (i i64)) -> !vec (put v i (+ (at v i) 1)))",
			"(def- p16-upd-map ((m !map) (k sym)) -> !map (put m k (+ (get m k) 1)))",
			"(def- p16-upd-i64v ((v !i64-vec) (i i64)) -> !i64-vec (put v i (+ (at v i) 1)))",
			"(def- p16-upd-f64v ((v !f64-vec) (i i64)) -> !f64-vec (put v i (f64+ (at v i) (f64 1))))",
			"(def- p16-upd-f32v ((v !f32-vec) (i i64)) -> !f32-vec (put v i (f64+ (at v i) (f64 1))))",
			"(def- p16-upd-i32v ((v !i32-vec) (i i64)) -> !i32-vec (put v i (+ (at v i) 1)))",
			"(def- p16-upd-u8v ((v !u8-vec) (i i64)) -> !u8-vec (put v i (+ (at v i) 1)))",
			"(def- p16-u-loop-i64v ((v !i64-vec) (i i64) (n i64)) -> !i64-vec",
			"  (if (fx>= i n) v",
			"    (let (((v2 !i64-vec) (put v (fxand i 63) (fx+ (at v (fxand i 63)) 1))))",
			"      (p16-u-loop-i64v v2 (fx+ i 1) n))))",
			"(def- p16-u-loop-u8v ((v !u8-vec) (i i64) (n i64)) -> !u8-vec",
			"  (if (fx>= i n) v",
			"    (p16-u-loop-u8v (u8-vec-set v (fxand i 63) (fxand (fx+ (u8-vec-ref v (fxand i 63)) 1) 255)) (fx+ i 1) n)))",
			"(def p16a-fbip-bench ()",
			"  (let* (((v !i64-vec) (i64-vec-make 64 0))",
			"         ((v2 !i64-vec) (p16-u-loop-i64v v 0 512))",
			"         ((u !u8-vec) (u8-vec-make 64 0))",
			"         ((u2 !u8-vec) (p16-u-loop-u8v u 0 512)))",
			"    (fx+ (i64-vec-sum v2) (u8-vec-sum u2))))",
			"(def p16a-run ()",
			"  (let* (((v !vec) (vec 10 20 30))",
			"         ((v2 !vec) (p16-upd-vec v 1))",
			"         ((m !map) (put (map) 'c 41))",
			"         ((m2 !map) (p16-upd-map m 'c))",
			"         ((iv !i64-vec) (i64-vec-make 4 5))",
			"         ((iv2 !i64-vec) (p16-upd-i64v iv 2))",
			"         ((fv !f64-vec) (f64-vec-from-list (list (f64 1) (f64 2))))",
			"         ((fv2 !f64-vec) (p16-upd-f64v fv 1))",
			"         ((f32v !f32-vec) (f32-vec-make 4 (f64 3)))",
			"         ((f32v2 !f32-vec) (p16-upd-f32v f32v 0))",
			"         ((i32v !i32-vec) (i32-vec-make 4 7))",
			"         ((i32v2 !i32-vec) (p16-upd-i32v i32v 3))",
			"         ((uv !u8-vec) (u8-vec-make 4 9))",
			"         ((uv2 !u8-vec) (p16-upd-u8v uv 1)))",
			"    (list (at v2 1) (get m2 'c) (at iv2 2) (f64->int (at fv2 1))",
			"          (f64->int (at f32v2 0)) (at i32v2 3) (at uv2 1)",
			"          (p16a-fbip-bench))))",
		},
		"\n",
	)
}

// Phase 17A: verify `!` uniqueness parity, low FBIP `ALLOC_BYTES` (<32 KiB over 1024 updates), and 10 static uniqueness error rejects.
// !caps: (!io !fs !exec)
func xatCheckP16a(cliBin any, comp any, td any) any {
	ep, gc := xatP14CheckParity(
	comp,
	td,
	"p16a_uniq",
	xatP16aPosSrc(),
	"p16a-run",
	"(21 42 6 3 4 8 10 1024)",
	true,
	"Phase16A-uniq",
)
	if (!(ep == nil)) {
		return ep
	} else {
		bp2 := xatPathJoin(td, "p16a_uniq_o2_elf")
		es, _g, _ab, out, _err := xatRunEnvStats(bp2, []any{"--call", "p16a-fbip-bench"}, "Phase16A FBIP alloc")
		if (!(es == nil)) {
			return es
		} else if ((_ab < 0) || (_ab >= 32768)) {
			return alCat("Phase16A expected low FBIP ALLOC_BYTES (< 32768) across 1024 updates, got ", alStr(_ab))
		} else {
			return xatCheckCliRejectsLoop(
				cliBin,
				comp,
				td,
				[]any{
					[]any{
						"p16a_rej_alias",
						"(def f ((v !vec)) (vec v v))\n",
						nil,
						[]any{"Uniqueness error", "aliased/double use"},
						"Phase16A-rej-double-use",
					},
					[]any{
						"p16a_rej_uac",
						"(def f ((v !vec)) (let ((w (put v 0 9))) (at v 0)))\n",
						nil,
						[]any{"Uniqueness error", "use after consume"},
						"Phase16A-rej-use-after-consume",
					},
					[]any{
						"p16a_rej_cap",
						"(def f ((v !vec)) (lambda () (at v 0)))\n",
						nil,
						[]any{"Uniqueness error", "cannot capture unique variable"},
						"Phase16A-rej-closure-capture",
					},
					[]any{
						"p16a_rej_branch",
						"(def f ((v !vec) c) (let ((w (if c (put v 0 1) 0))) (put v 0 2)))\n",
						nil,
						[]any{"Uniqueness error"},
						"Phase16A-rej-branch-consume",
					},
					[]any{
						"p16a_rej_shared",
						"(def tk ((v !vec)) -> i64 (at v 0))\n(def f () (let ((s (vec 1 2))) (tk s)))\n",
						nil,
						[]any{"Uniqueness error", "non-unique value"},
						"Phase16A-rej-shared-arg",
					},
					[]any{
						"p16a_rej_badt",
						"(def f ((x !i64)) x)\n",
						nil,
						[]any{"Uniqueness annotation !"},
						"Phase16A-rej-invalid-type",
					},
					[]any{
						"p16a_rej_or",
						"(def f ((v !vec)) (let ((w (or v nil))) (put v 0 999)))\n",
						nil,
						[]any{"Uniqueness error"},
						"Phase16A-rej-or-borrow",
					},
					[]any{
						"p16a_rej_funcall",
						"(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (let ((s (vec 1 2)) (g mut-u)) (funcall g s)))\n",
						nil,
						[]any{"Uniqueness error"},
						"Phase16A-rej-funcall",
					},
					[]any{
						"p16a_rej_apply",
						"(def mut-u ((v !vec)) -> !vec (put v 0 999))\n(def f () (apply mut-u (list (vec 1 2))))\n",
						nil,
						[]any{"Uniqueness error"},
						"Phase16A-rej-apply",
					},
					[]any{
						"p16a_rej_lam",
						"(def f () (lambda ((v !vec)) (at v 0)))\n",
						nil,
						[]any{"not supported in lambda/bind"},
						"Phase16A-rej-lambda-uniq",
					},
				},
			)
		}
	}
}

// Return the Phase 17B `with-arena` fixture (200-iter bump reset, 280-round GC64K evacuation, depth 64/65, catch-return 1709/1710, weak-sym intern).
func xatP16bPureSrc() any {
	return stringJoin(
		[]any{
			"(def- p16-mktrash ((n i64) (acc list)) -> list",
			"  (if (fx<= n 0) acc (p16-mktrash (fx- n 1) (cons (list n \"tr\" (vec n (fx+ n 1))) acc))))",
			"(def- p16-scalar-loop ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (let ((s (with-arena (let ((xs (p16-mktrash 40 nil))) (car (car xs))))))",
			"      (p16-scalar-loop (fx+ i 1) n (fx+ acc s)))))",
			"(def- p16-evac-round ((i i64) (outer-v vec) (outer-c list))",
			"  (with-arena",
			"    (let* ((_trash (p16-mktrash 25 nil))",
			"           (al (list i 'evac (cat \"s-\" (str i)) outer-c))",
			"           (am (put (put (map) 'k outer-v) 'n al)))",
			"      (list (vec (car outer-c) al) am))))",
			"(def- p16-evac-loop ((i i64) (n i64) (outer-v vec) (outer-c list) (last nil))",
			"  (if (fx>= i n) last",
			"    (p16-evac-loop (fx+ i 1) n outer-v outer-c (p16-evac-round i outer-v outer-c))))",
			"(def- p16-adepth ((d i64)) -> i64",
			"  (if (fx<= d 0) 11 (with-arena (fx+ 1 (p16-adepth (fx- d 1))))))",
			"(def- p16-crec ((n i64)) -> i64",
			"  (if (fx<= n 0) 7 (catch-return (fx+ 1 (p16-crec (fx- n 1))))))",
			"(def- p16-catch-unwind ()",
			"  (let* ((v (catch-return (with-arena (with-arena (let ((xs (list 1 2 3))) (return-val (fx+ 90 (car xs))))))))",
			"         (post (with-arena (let ((zs (p16-mktrash 15 nil))) (car (car zs))))))",
			"    (list v post)))",
			"(def- p16-wsym-fill ((i i64) (n i64)) -> i64",
			"  (if (fx>= i n) i",
			"    (let ((_s (sym (cat \"wsym_ar_\" (str i)))))",
			"      (p16-wsym-fill (fx+ i 1) n))))",
			"(def- p16-wsym-sts-fill ((i i64) (n i64)) -> i64",
			"  (if (fx>= i n) i",
			"    (let ((_s (string-to-symbol (cat \"wsym_sts_\" (str i)))))",
			"      (p16-wsym-sts-fill (fx+ i 1) n))))",
			"(def- p16-wsym-churn ((i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc",
			"    (let ((_t (with-arena (p16-mktrash 20 nil)))",
			"          (h (cons (vec i (fx+ i 1) (cat \"gc-\" (str i))) (list 'c (str i)))))",
			"      (p16-wsym-churn (fx+ i 1) n (fx+ acc (len (car h)))))))",
			"(def- p16-wsym-chk ((i i64) (n i64) (pfx str)) -> bool",
			"  (if (fx>= i n) t",
			"    (let* ((k (cat pfx (str i)))",
			"           (s1 (sym k))",
			"           (s2 (string-to-symbol k)))",
			"      (if (and (symbolp s1) (and (eq s1 s2) (equal (str s1) k)))",
			"        (p16-wsym-chk (fx+ i 1) n pfx)",
			"        nil))))",
			"(def- p16-mklist ((n i64) (acc list)) -> list",
			"  (if (fx<= n 0) acc (p16-mklist (fx- n 1) (cons n acc))))",
			"(def p16b-grow-nested ()",
			"  (let ((x (with-arena (with-arena (car (p16-mklist 8000 nil))))))",
			"    (fx+ x (car (p16-mklist 6250 nil)))))",
			"(def p16b-bump-200 () (p16-scalar-loop 0 200 0))",
			"(def p16b-catch-ok () (p16-crec 1709))",
			"(def p16b-catch-trap () (p16-crec 1710))",
			"(def p16b-arena-64 () (p16-adepth 64))",
			"(def p16b-arena-65 () (p16-adepth 65))",
			"(def p16b-wsym-arena ()",
			"  (let* ((sret (with-arena",
			"                 (let ((_n1 (p16-wsym-fill 0 64))",
			"                       (_n2 (p16-wsym-sts-fill 0 16)))",
			"                   (string-to-symbol (cat \"wsym_ret_\" (str 7))))))",
			"         (_ch (p16-wsym-churn 0 400 0))",
			"         (ok0 (eq (sym \"wsym_ar_0\") (sym \"wsym_ar_0\")))",
			"         (s63 (str (sym \"wsym_ar_63\")))",
			"         (ok-ar (p16-wsym-chk 0 64 \"wsym_ar_\"))",
			"         (ok-sts (p16-wsym-chk 0 16 \"wsym_sts_\"))",
			"         (ok-ret (and (symbolp sret) (and (eq sret (sym \"wsym_ret_7\")) (equal (str sret) \"wsym_ret_7\")))))",
			"    (list ok0 s63 (and ok-ar (and ok-sts (and ok-ret (fx> _ch 0)))))))",
			"(def p16b-run ()",
			"  (let* ((outer-c (cons 777 (list 'outer \"keep\")))",
			"         (outer-v (vec outer-c 888))",
			"         (ev (p16-evac-loop 0 280 outer-v outer-c nil))",
			"         (ev-ok (and (equal (at (car ev) 0) 777)",
			"                     (and (equal (nth 2 (at (car ev) 1)) \"s-279\")",
			"                          (and (equal (nth 3 (at (car ev) 1)) outer-c)",
			"                               (equal (get (cadr ev) 'k) outer-v))))))",
			"    (list (p16b-bump-200) ev-ok (p16-adepth 64) (p16-catch-unwind))))",
		},
		"\n",
	)
}

// Return the Phase 17B sandbox fixture checking `with-arena` depth/memory limits and `match` or-expansion/AST-budget traps inside `xa-jit-sandbox`.
func xatP16bJitSrc() any {
	return stringJoin(
		[]any{
			"(def p16b-mk-or10 (d v)",
			"  (if (fx<= d 0) v",
			"    (let ((s (sym (cat \"v\" (str d)))))",
			"      (list 'match v",
			"            (list (list 'or (list 'list 1 s) (list 'list 2 s) (list 'list 3 s) (list 'list 4 s))",
			"                  (p16b-mk-or10 (fx- d 1) s))",
			"            '(_ -1)))))",
			"(def p16b-mk-big-match (i acc)",
			"  (if (fx<= i 0) acc",
			"    (p16b-mk-big-match (fx- i 1)",
			"      (cons (list (list 'list i '(list a b c d e)) '(+ a b c d e)) acc))))",
			"(def p16b-jit-sb () !jit",
			"  (let* ((sb1 (xa-jit-sandbox '((def f (x) (with-arena (let ((xs (list x (+ x 1) (+ x 2)))) (car (reverse xs))))))",
			"                              \"f\" (list 10) \"none\" 1048576 100000))",
			"         (sb2 (xa-jit-sandbox '((def f (x) (with-arena (list x (vec 'a x) (put (map) 'k x)))))",
			"                              \"f\" (list 5) \"none\" 1048576 100000))",
			"         (sb65 (xa-jit-sandbox '((def g (d) (if (<= d 0) 1 (with-arena (+ 1 (g (- d 1)))))) (def f (x) (g 65)))",
			"                               \"f\" (list 0) \"none\" 1048576 100000))",
			"         (sb-mem (xa-jit-sandbox '((def lp (i acc) (if (>= i 500) acc (lp (+ i 1) (+ acc (with-arena (let ((v (i64-vec-make 64 1))) (at v 0))))))) (def f (x) (lp 0 0)))",
			"                                 \"f\" (list 0) \"none\" 16384 500000))",
			"         (sb-or10 (xa-jit-sandbox (list (list 'def 'f '(x) (p16b-mk-or10 10 'x)))",
			"                                  \"f\" (list '(1 (2 (3 (4 (1 (2 (3 (4 (1 (2 77))))))))))) \"none\" 1048576 100000))",
			"         (sb-ast (xa-jit-sandbox (list (list 'def 'f '(x) (cons 'match (cons 'x (p16b-mk-big-match 380 '((_ 0)))))))",
			"                                 \"f\" (list 1) \"none\" 1048576 100000))",
			"         (sb-or-exp (xa-jit-sandbox '((def f (x) (match x ((list (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2) (or 1 2)) 1) (_ 0))))",
			"                                    \"f\" (list '(1 1 1 1 1 1 1 1 1 1 1 1)) \"none\" 1048576 100000)))",
			"    (and (equal sb1 (vec 'ok 12))",
			"         (and (and (vecp sb2) (and (eq (at sb2 0) 'ok) (equal (car (at sb2 1)) 5)))",
			"              (and (and (vecp sb65) (and (eq (at sb65 0) 'err) (fx>= (string-find (at sb65 1) \"with-arena nesting depth\" 0) 0)))",
			"                   (and (and (vecp sb-mem) (and (eq (at sb-mem 0) 'err) (and (stringp (at sb-mem 1)) (and (fx>= (string-find (at sb-mem 1) \"memory\" 0) 0) (fx>= (string-find (at sb-mem 1) \"limit\" 0) 0)))))",
			"                        (and (equal sb-or10 (vec 'ok 77))",
			"                             (and (and (vecp sb-ast) (and (eq (at sb-ast 0) 'err) (and (stringp (at sb-ast 1)) (fx>= (string-find (at sb-ast 1) \"Sandbox error\" 0) 0))))",
			"                                  (and (vecp sb-or-exp) (and (eq (at sb-or-exp 0) 'err) (and (stringp (at sb-or-exp 1)) (fx>= (string-find (at sb-or-exp 1) \"or-expansion limit exceeded\" 0) 0))))))))))))",
		},
		"\n",
	)
}

// Phase 17B arena region growth: once a nested `with-arena` has grown the GC64K nursery and both scopes have exited,
// later allocation must collect again (the outermost exit shrinks the nursery back); nil or an error string.
// !caps: !exec
func xatP16bGrowChk(bp any, label any) any {
	e, gc, _ab, out, _err := xatRunEnvStats(bp, []any{"--gc-size", "65536", "--call", "p16b-grow-nested"}, label)
	if (!(e == nil)) {
		return e
	} else if ((!(alEqual(xatTrim(out), "2"))) || (gc <= 0)) {
		return alCat(label, " expected 2 with >0 GCs after the nested scopes exit, got out=", xatTrim(out), " gc=", alStr(gc))
	} else {
		return nil
	}
}

// Phase 17B: verify `with-arena` parity, 0-GC bump reset, depth/catch-return traps, weak-symbol survival, and sandbox limits.
// !caps: (!io !fs !exec)
func xatCheckP16b(comp any, td any) any {
	expPure := "(200 t 75 (91 1))"
	sbLp := xatPathJoin(td, "p16b_sb.aln")
	writeFile(sbLp, xatP16bJitSrc())
	ep, _gc := xatP14CheckParity(
	comp,
	td,
	"p16b_arena",
	xatP16bPureSrc(),
	"p16b-run",
	expPure,
	true,
	"Phase16B-arena",
)
	if (!(ep == nil)) {
		return ep
	} else {
		bp1 := xatPathJoin(td, "p16b_arena_o1_elf")
		bp2 := xatPathJoin(td, "p16b_arena_o2_elf")
		eb, gc_b, ab_b, out_b, _eb := xatRunEnvStats(
	bp2,
	[]any{"--gc-size", "65536", "--call", "p16b-bump-200"},
	"Phase16B bump-reset",
)
		if (!(eb == nil)) {
			return eb
		} else if ((!(alEqual(xatTrim(out_b), "200"))) || (!(gc_b == 0)) || (ab_b >= 16384)) {
			return alCat("Phase16B bump-reset expected 200, 0 GCs, tiny ALLOC_BYTES (<16384), got out=", xatTrim(out_b), " gc=", alStr(gc_b), " alloc=", alStr(ab_b))
		} else {
			return xatFirstErr(
				[]any{
					xatP16bGrowChk(bp1, "Phase16B arena grow-shrink -O1"),
					xatP16bGrowChk(bp2, "Phase16B arena grow-shrink -O2"),
					xatCmdCallOk(comp, "--jit-aln", sbLp, "p16b-jit-sb", "t", "Phase16B xa-jit-sandbox with-arena"),
					xatExpectOkExact(
						[]any{comp, "--gc-size", "65536", "--jit-aln", sbLp, "--call", "p16b-jit-sb"},
						"t",
						"Phase16B xa-jit-sandbox with-arena GC64K",
					),
					xatCallOk(bp1, "p16b-arena-64", "75", "Phase16B arena depth 64 -O1"),
					xatCallOk(bp2, "p16b-arena-64", "75", "Phase16B arena depth 64 -O2"),
					xatExpectFailTokens(
						[]any{bp1, "--call", "p16b-arena-65"},
						[]any{"with-arena nesting depth exceeded"},
						"Phase16B arena depth 65 trap -O1",
					),
					xatExpectFailTokens(
						[]any{bp2, "--call", "p16b-arena-65"},
						[]any{"with-arena nesting depth exceeded"},
						"Phase16B arena depth 65 trap -O2",
					),
					xatCallOk(bp1, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O1"),
					xatCallOk(bp2, "p16b-catch-ok", "1716", "Phase16B catch depth 1709 -O2"),
					xatExpectFailTokens(
						[]any{bp1, "--call", "p16b-catch-trap"},
						[]any{"Catch-return nesting depth exceeded"},
						"Phase16B catch depth 1710 trap -O1",
					),
					xatExpectFailTokens(
						[]any{bp2, "--call", "p16b-catch-trap"},
						[]any{"Catch-return nesting depth exceeded"},
						"Phase16B catch depth 1710 trap -O2",
					),
					xatCallOk(bp1, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O1"),
					xatCallOk(bp2, "p16b-wsym-arena", "(t \"wsym_ar_63\" t)", "Phase16B arena wsym -O2"),
					xatCmdCallOk(
						bp1,
						"--gc-size",
						"65536",
						"p16b-wsym-arena",
						"(t \"wsym_ar_63\" t)",
						"Phase16B arena wsym -O1 GC64K",
					),
					xatCmdCallOk(
						bp2,
						"--gc-size",
						"65536",
						"p16b-wsym-arena",
						"(t \"wsym_ar_63\" t)",
						"Phase16B arena wsym -O2 GC64K",
					),
				},
			)
		}
	}
}

// Phase 17C XAO check: verify cross-module capability propagation and `!dyn` enforcement in `alien-link`.
// !caps: (!fs !exec)
func xatCheckP16cXao(linkerBin any, comp any, td any) any {
	if ((linkerBin == nil) || alEqual(linkerBin, "") || (xatStatExists(linkerBin) == nil)) {
		return nil
	} else {
		xd := xatPathJoin(td, "p16c_xao")
		c1 := xatPathJoin(xd, "c1.aln")
		c2Bad := xatPathJoin(xd, "c2_bad.aln")
		c2Ok := xatPathJoin(xd, "c2_ok.aln")
		d1 := xatPathJoin(xd, "d1.aln")
		d2 := xatPathJoin(xd, "d2.aln")
		d3Bad := xatPathJoin(xd, "d3_bad.aln")
		badMan := xatPathJoin(xd, "bad.manifest")
		okMan := xatPathJoin(xd, "ok.manifest")
		dynMan := xatPathJoin(xd, "dyn.manifest")
		dbadMan := xatPathJoin(xd, "dbad.manifest")
		badElf := xatPathJoin(xd, "bad_elf")
		okElf := xatPathJoin(xd, "ok_elf")
		dynElf := xatPathJoin(xd, "dyn_elf")
		dbadElf := xatPathJoin(xd, "dbad_elf")
		cd1 := xatPathJoin(xd, "c1")
		cd2 := xatPathJoin(xd, "c2")
		cd3 := xatPathJoin(xd, "c3")
		cd4 := xatPathJoin(xd, "c4")
		sysMkdir(xd)
		writeFile(c1, "(export log-x)\n(def log-x (x) !io (print x) (+ x 41))\n")
		writeFile(c2Bad, "(def main-c () (log-x 1))\n")
		writeFile(
			c2Ok,
			"(def apply1 (f x) (funcall f x))\n(def main-c () !io (apply1 (lambda (n) (+ n 1)) (log-x 0)))\n",
		)
		writeFile(d1, "(def mk-log () (!io !dyn) (lambda (x) (print x) x))\n")
		writeFile(
			d2,
			"(def apply-dyn (f x) !dyn (funcall f x))\n(def main-d () (!io !dyn) (apply-dyn (mk-log) 77))\n",
		)
		writeFile(d3Bad, "(def apply-p (f x) (funcall f x))\n")
		writeFile(badMan, alCat(c1, "\n", c2Bad, "\n"))
		writeFile(okMan, alCat(c1, "\n", c2Ok, "\n"))
		writeFile(dynMan, alCat(d1, "\n", d2, "\n"))
		writeFile(dbadMan, alCat(d1, "\n", d3Bad, "\n"))
		eb := xatExpectFailTokens(
			[]any{
				linkerBin,
				"--manifest",
				badMan,
				"--out-elf",
				badElf,
				"--compiler",
				comp,
				"--cache-dir",
				cd1,
				"--workers",
				"1",
			},
			[]any{"Capability error"},
			"Phase16C-xao-bad",
		)
		if (!(eb == nil)) {
			return eb
		} else {
			ok, out, _err := xatExecCheck(
	[]any{
		linkerBin,
		"--manifest",
		okMan,
		"--out-elf",
		okElf,
		"--compiler",
		comp,
		"--cache-dir",
		cd2,
		"--workers",
		"1",
	},
	"",
	"Phase16C-xao-ok-link",
)
			if (ok == nil) {
				return out
			} else {
				eok := xatExpectOkTokens([]any{okElf, "--call", "main-c"}, []any{"0", "42"}, "Phase16C-xao-ok-run")
				if (!(eok == nil)) {
					return eok
				} else {
					okd, outd, _errd := xatExecCheck(
	[]any{
		linkerBin,
		"--manifest",
		dynMan,
		"--out-elf",
		dynElf,
		"--compiler",
		comp,
		"--cache-dir",
		cd3,
		"--workers",
		"1",
	},
	"",
	"Phase16C-xao-dyn-link",
)
					if (okd == nil) {
						return outd
					} else {
						edok := xatExpectOkTokens([]any{dynElf, "--call", "main-d"}, []any{"77"}, "Phase16C-xao-dyn-run")
						if (!(edok == nil)) {
							return edok
						} else {
							return xatExpectFailTokens(
								[]any{
									linkerBin,
									"--manifest",
									dbadMan,
									"--out-elf",
									dbadElf,
									"--compiler",
									comp,
									"--cache-dir",
									cd4,
									"--workers",
									"1",
								},
								[]any{"Link error"},
								"Phase16C-xao-dyn-pure-ind",
							)
						}
					}
				}
			}
		}
	}
}

// Phase 17C XAO typed-effect check (Wave-T7 L-1): a top-level effectful function passed to another unit's typed-effect
// `(fn ... !e)` parameter, or used as a cross-unit `spawn` target, is charged to its caller and links without !dyn like a
// whole-program build; a pure caller still fails to compile, and an unsearchable --cache-dir is a clean diagnostic.
// !caps: (!fs !exec)
func xatCheckP16cXaoTarg(linkerBin any, comp any, td any) any {
	if ((linkerBin == nil) || alEqual(linkerBin, "") || (xatStatExists(linkerBin) == nil)) {
		return nil
	} else {
		xd := xatPathJoin(td, "p16c_xao_targ")
		ua := xatPathJoin(xd, "ua.aln")
		ub := xatPathJoin(xd, "ub.aln")
		uc := xatPathJoin(xd, "uc.aln")
		up := xatPathJoin(xd, "up.aln")
		us := xatPathJoin(xd, "us.aln")
		okMan := xatPathJoin(xd, "ok.manifest")
		pureMan := xatPathJoin(xd, "pure.manifest")
		spMan := xatPathJoin(xd, "spawn.manifest")
		np := xatPathJoin(xd, "noperm")
		sysMkdir(xd)
		writeFile(ua, "(def (apply-it !e) ((f (fn () i64 !e))) -> i64 !e (f))\n")
		writeFile(
			ub,
			alCat("(def io-th () -> i64 !io (progn (print \"IO-TH-RAN\") 7))\n", "(def wk (parent) (!io !actors) (progn (print \"WK-RAN\") (send parent 5)))\n"),
		)
		writeFile(
			uc,
			alCat("(def io-th2 () -> i64 !io (progn (print \"IO-TH2-RAN\") 8))\n", "(def main-t () -> i64 !io (+ (apply-it io-th) (apply-it io-th2)))\n"),
		)
		writeFile(up, "(def main-p () -> i64 (apply-it io-th))\n")
		writeFile(
			us,
			alCat("(def wk2 (parent) (!io !actors) (progn (print \"WK2-RAN\") (send parent 6)))\n", "(def main-s () (!io !actors) (let ((a (spawn wk (list (self)))) (va (recv-match (x x))) (b (spawn wk2 (list (self)))) (vb (recv-match (y y)))) (+ va vb)))\n"),
		)
		writeFile(okMan, alCat(ua, "\n", ub, "\n", uc, "\n"))
		writeFile(pureMan, alCat(ua, "\n", ub, "\n", up, "\n"))
		writeFile(spMan, alCat(ub, "\n", us, "\n"))
		link := func(man any, elf any, cdir any) any {
			return []any{
				linkerBin,
				"--manifest",
				man,
				"--out-elf",
				elf,
				"--compiler",
				comp,
				"--cache-dir",
				cdir,
				"--workers",
				"1",
			}
		}
		okElf := xatPathJoin(xd, "ok_elf")
		spElf := xatPathJoin(xd, "sp_elf")
		e1 := xatExpectOkTokens(
			link(okMan, okElf, xatPathJoin(xd, "c1")),
			[]any{"Built"},
			"Phase16C-xao-targ-link",
		)
		e2 := func() any {
			if alTruthy(e1) {
				return e1
			} else {
				return xatExpectOkTokens(
					[]any{okElf, "--call", "main-t"},
					[]any{"IO-TH-RAN", "IO-TH2-RAN", "15"},
					"Phase16C-xao-targ-run",
				)
			}
		}()
		e3 := func() any {
			if alTruthy(e2) {
				return e2
			} else {
				return xatExpectFailTokens(
					link(pureMan, xatPathJoin(xd, "pure_elf"), xatPathJoin(xd, "c2")),
					[]any{"Capability error", "requires !io"},
					"Phase16C-xao-targ-pure-rej",
				)
			}
		}()
		e4 := func() any {
			if alTruthy(e3) {
				return e3
			} else {
				return xatExpectOkTokens(
					link(spMan, spElf, xatPathJoin(xd, "c3")),
					[]any{"Built"},
					"Phase16C-xao-spawn-link",
				)
			}
		}()
		e5 := func() any {
			if alTruthy(e4) {
				return e4
			} else {
				return xatExpectOkTokens(
					[]any{spElf, "--call", "main-s"},
					[]any{"WK-RAN", "WK2-RAN", "11"},
					"Phase16C-xao-spawn-run",
				)
			}
		}()
		if alTruthy(e5) {
			return e5
		} else {
			sysMkdir(np)
			sysExec([]any{"/bin/chmod", "000", np}, "")
			probe := sysExec([]any{"/bin/sh", "-c", "ls -- \"$1\" >/dev/null 2>&1", "_", np}, "")
			res := func() any { if (alHead(probe) == 0) { return nil }; return sysExec(link(okMan, xatPathJoin(xd, "np_elf"), np), "") }()
			comb := func() any { if (res == nil) { return "" }; return alCat(alHead(alTail(res)), nth(2, res)) }()
			sysExec([]any{"/bin/chmod", "700", np}, "")
			if (res == nil) {
				return nil
			} else if (alHead(res) == 0) {
				return "Phase16C-xao-noperm-cache: link into an unsearchable --cache-dir succeeded"
			} else if ((stringFind(comb, "Cannot access XAO cache directory", 0) < 0) ||
				(stringFind(comb, "Backtrace", 0) >= 0)) {
				return alCat("Phase16C-xao-noperm-cache: expected a clean cache-access diagnostic, got: ", xatTrunc(comb, 200))
			} else {
				return nil
			}
		}
	}
}

// Phase 17C: verify pure-by-default `!caps`/`!dyn` builds, 23 static capability/purity/escape rejects, and cross-module XAO capability checks.
// !caps: (!fs !exec)
func xatCheckP16c(cliBin any, comp any, linkerBin any, td any) any {
	fIn := xatPathJoin(td, "p16c_in.txt")
	lpPos := xatPathJoin(td, "p16c_pos.aln")
	bpPos := xatPathJoin(td, "p16c_pos_elf")
	lpDyn := xatPathJoin(td, "p16c_dyn.aln")
	bpDyn := xatPathJoin(td, "p16c_dyn_elf")
	_w1 := writeFile(fIn, "hello-caps")
	_w2 := writeFile(
		lpPos,
		stringJoin(
			[]any{
				"(def- p16c-add ((a i64) (b i64)) -> i64 (+ a b))",
				"(def- p16c-my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (p16c-my-map f (cdr xs)))))",
				"(def- p16c-log ((s str)) !io (print s))",
				alCat("(def- p16c-rd () -> str (!io !fs-ro) (let ((txt (read-file \"", fIn, "\"))) (print (len txt)) txt))"),
				"(def- p16c-act () -> i64 !actors (let ((_p (spawn (lambda (par) (send par 42)) (list (self))))) (recv)))",
				"(def p16c-run () (!io !fs-ro !actors) (p16c-log \"hi\") (list (p16c-add 20 22) (p16c-my-map (lambda (x) (+ x 1)) '(10 20)) (p16c-rd) (p16c-act)))",
			},
			"\n",
		),
	)
	_w3 := writeFile(
		lpDyn,
		stringJoin(
			[]any{
				"(def- p16c-dyn-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (p16c-dyn-map f (cdr xs)))))",
				"(def p16c-dyn-run () (!io !dyn) (p16c-dyn-map (lambda (x) (print x) (+ x 1)) '(5 6)))",
			},
			"\n",
		),
	)
	eb := xatExecCheck(
		[]any{
			cliBin,
			"--compiler",
			comp,
			"--file",
			lpPos,
			"--caps",
			"io,fs-ro,actors",
			"-O2",
			"--bin",
			bpPos,
		},
		"",
		"Phase16C build pos",
	)
	ok, _out, _err := eb
	if (ok == nil) {
		return _out
	} else {
		er := xatExpectOkTokens(
			[]any{bpPos, "--call", "p16c-run"},
			[]any{"hi", "10", "(42 (11 21) \"hello-caps\" 42)"},
			"Phase16C run pos",
		)
		if (!(er == nil)) {
			return er
		} else {
			okd, outd, _errd := xatExecCheck(
	[]any{cliBin, "--compiler", comp, "--file", lpDyn, "--caps", "io", "-O2", "--bin", bpDyn},
	"",
	"Phase16C build dyn",
)
			if (okd == nil) {
				return outd
			} else {
				edyn := xatCallOk(bpDyn, "p16c-dyn-run", "5\n6\n(6 7)", "Phase16C run dyn")
				if (!(edyn == nil)) {
					return edyn
				} else {
					erej := xatCheckCliRejectsLoop(
						cliBin,
						comp,
						td,
						[]any{
							[]any{
								"p16c_rej_unann_bi",
								"(def f () (print 1))\n",
								nil,
								[]any{"Capability error", "pure by default"},
								"Phase16C-rej-unann-builtin",
							},
							[]any{
								"p16c_rej_unann_call",
								"(def h (x) !io (print x))\n(def f (x) (h x))\n",
								nil,
								[]any{"Capability error", "!io"},
								"Phase16C-rej-unann-helper",
							},
							[]any{
								"p16c_rej_bang_pure",
								"(def f (x) !pure x)\n",
								nil,
								[]any{"Capability error", "!pure is removed"},
								"Phase16C-rej-bang-pure",
							},
							[]any{
								"p16c_rej_none",
								"(def f () !io 1)\n",
								[]any{"--caps", "none"},
								[]any{"Capability error", "declared !io", "--caps"},
								"Phase16C-rej-caps-none",
							},
							[]any{
								"p16c_rej_defvar",
								"(defvar pg 0)\n(def f () 1)\n",
								nil,
								[]any{"Pure error"},
								"Phase16C-rej-defvar",
							},
							[]any{
								"p16c_rej_setq",
								"(def f () (let ((x 1)) (setq x 2) x))\n",
								nil,
								[]any{"Pure error"},
								"Phase16C-rej-setq",
							},
							[]any{
								"p16c_rej_while",
								"(def f () (while t 1))\n",
								nil,
								[]any{"Pure error"},
								"Phase16C-rej-while",
							},
							[]any{
								"p16c_rej_esc_bi",
								"(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map print '(1 2)))\n",
								nil,
								[]any{"Capability error", "cannot escape", "!dyn"},
								"Phase16C-rej-escape-builtin",
							},
							[]any{
								"p16c_rej_esc_lam",
								"(def my-map (f xs) !dyn (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () !io (my-map (lambda (x) (print x) x) '(1 2)))\n",
								nil,
								[]any{"Capability error", "cannot escape", "!dyn"},
								"Phase16C-rej-escape-lambda",
							},
							[]any{
								"p16c_rej_missing_dyn",
								"(def my-map (f xs) (if (null xs) nil (cons (funcall f (car xs)) (my-map f (cdr xs)))))\n(def run () (!io !dyn) (my-map (lambda (x) (print x) x) '(1 2)))\n",
								nil,
								[]any{"Capability error", "dynamic closure call requires !dyn"},
								"Phase16C-rej-missing-dyn",
							},
							[]any{
								"p16c_rej_pmap_lam",
								"(def run () (!actors !io) (pmap (lambda (x) (print x) x) '(1 2)))\n",
								nil,
								[]any{"Capability error", "pmap worker function must be pure"},
								"Phase16C-rej-pmap-impure-lam",
							},
							[]any{
								"p16c_rej_pmap_fn",
								"(def log-v (x) !io (print x) x)\n(def run () (!actors !io) (pmap log-v '(1 2)))\n",
								nil,
								[]any{"Capability error", "pmap target", "must be pure"},
								"Phase16C-rej-pmap-impure-fn",
							},
							[]any{
								"p16c_rej_dyn_call",
								"(def dyn-call (f x) !dyn (funcall f x))\n(def pure-fn (f x) (dyn-call f x))\n",
								nil,
								[]any{"Capability error", "!dyn"},
								"Phase16C-rej-dyn-call",
							},
							[]any{
								"p16c_rej_dyn_esc",
								"(def dyn-call (f x) !dyn (funcall f x))\n(def pure-esc () dyn-call)\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-dyn-esc",
							},
							[]any{
								"p16c_rej_dyn_lam",
								"(def dyn-call (f x) !dyn (funcall f x))\n(def pure-lam () (lambda (f x) (dyn-call f x)))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-dyn-lam",
							},
							[]any{
								"p16c_rej_pmap_ind",
								"(def mk () (!io !dyn) (lambda (x) (print x) x))\n(def run-w1 (fs) (!actors !dyn) (pmap (lambda (f) (funcall f 1)) fs))\n(def main () (!io !actors !dyn) (run-w1 (list (mk))))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-pmap-ind",
							},
							[]any{
								"p16c_rej_pmap_dyn",
								"(def dyn-call (f x) !dyn (funcall f x))\n(def run-w2 (fs) !actors (pmap (lambda (f) (dyn-call f 1)) fs))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-pmap-dyn",
							},
							[]any{
								"p16c_rej_top_ind",
								"(def mk () (!io !dyn) (lambda (x) (print x)))\n(def id (x) x)\n((id (mk)) 42)\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-top-ind",
							},
							[]any{
								"p16c_rej_pmap_funcall",
								"(def mk () (!io !dyn) (lambda () (print 42)))\n(def run-s (fs) !actors (pmap funcall fs))\n(def main () (!io !actors !dyn) (run-s (list (mk))))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-pmap-funcall",
							},
							[]any{
								"p16c_rej_fc_funcall",
								"(def pure-c (f x) (funcall funcall f x))\n(def main () (!io !dyn) (pure-c (lambda (v) (print v) v) 42))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-fc-funcall",
							},
							[]any{
								"p16c_rej_fc_pmap",
								"(def run-fp (xs) (!actors !io !dyn) (funcall pmap (lambda (x) (print x) x) xs))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-fc-pmap",
							},
							[]any{
								"p16c_rej_esc_pmap",
								"(def run-ep (xs) (!actors !io !dyn) (let ((p pmap)) (funcall p (lambda (x) (print x) x) xs)))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-esc-pmap",
							},
							[]any{
								"p16c_rej_fc_spawn",
								"(def mk () (!io !dyn) (lambda () (print 1)))\n(def run-fs (f) !actors (funcall spawn f nil))\n(def main () (!io !actors !dyn) (run-fs (mk)))\n",
								nil,
								[]any{"Capability error"},
								"Phase16C-rej-fc-spawn",
							},
						},
					)
					if (!(erej == nil)) {
						return erej
					} else {
						ex := xatCheckP16cXao(linkerBin, comp, td)
						if (!(ex == nil)) {
							return ex
						} else {
							return xatCheckP16cXaoTarg(linkerBin, comp, td)
						}
					}
				}
			}
		}
	}
}

// Phase 17D: verify selective `recv-match` (`:when` guards, `:after 0`/25ms real wait, FIFO preservation, ADT patterns) under `--caps actors`.
// !caps: (!io !fs !exec)
func xatCheckP16d(cliBin any, comp any, td any) any {
	lp := xatPathJoin(td, "p16d_recvmatch.aln")
	bp1 := xatPathJoin(td, "p16d_o1_elf")
	bp2 := xatPathJoin(td, "p16d_o2_elf")
	src := stringJoin(
		[]any{
			"(data p16msg (Ping (id i64) (tag str)) (Stop))",
			"(def p16d-run () !actors",
			"  (send (self) (list 'num 5))",
			"  (send (self) (list 'other \"skip\"))",
			"  (send (self) (list 'num 25))",
			"  (let* ((r1 (recv-match",
			"               ((list 'num n) :when (> n 10) (list 'hit n))",
			"               ((:after 100) 'timeout)))",
			"         (r2 (recv))",
			"         (r3 (recv))",
			"         (r4 (recv-match ((list 'num n) n) ((:after 0) 'timed0)))",
			"         (r5 (recv-match ((list 'num n) n) ((:after 25) 'timed25)))",
			"         (_p0 (send (self) (Stop)))",
			"         (_p1 (send (self) (Ping 3 \"lo\")))",
			"         (_p2 (send (self) (Ping 42 \"hi\")))",
			"         (a1 (recv-match",
			"               ((Ping id tag) :when (> id 10) (list id tag))",
			"               ((:after 100) 'atmo)))",
			"         (a2 (recv))",
			"         (a3 (recv)))",
			"    (list r1 r2 r3 r4 r5 a1 (stop-p a2) (list (ping-id a3) (ping-tag a3)))))",
		},
		"\n",
	)
	exp := "((hit 25) (num 5) (other \"skip\") timed0 timed25 (42 \"hi\") t (3 \"lo\"))"
	writeFile(lp, src)
	eb := xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "--caps", "actors", "--bin", bp1},
				[]any{"Built"},
				"Phase16D build -O1",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "--caps", "actors", "-O2", "--bin", bp2},
				[]any{"Built"},
				"Phase16D build -O2",
			),
		},
	)
	if (!(eb == nil)) {
		return eb
	} else {
		t0 := sysTimeNs()
		er := xatFirstErr(
			[]any{
				xatCallOk(bp1, "p16d-run", exp, "Phase16D -O1"),
				xatCallOk(bp2, "p16d-run", exp, "Phase16D -O2"),
				xatCmdCallOk(bp2, "--gc-size", "65536", "p16d-run", exp, "Phase16D -O2 GC64K"),
			},
		)
		dtMs := alDiv((sysTimeNs() - t0), 1000000)
		if (!(er == nil)) {
			return er
		} else if (dtMs < 45) {
			return alCat("Phase16D :after 25 across 3 runs completed too fast (", alStr(dtMs), " ms < 45 ms)")
		} else {
			return nil
		}
	}
}

// Phase 17A XAO check: verify cross-module `!` uniqueness enforcement (plain, string-typed, mixed-case) in `alien-link`.
// !caps: (!fs !exec)
func xatCheckP16aXao(linkerBin any, comp any, td any) any {
	xd := xatPathJoin(td, "p16a_xao")
	u1 := xatPathJoin(xd, "u1.aln")
	u2Bad := xatPathJoin(xd, "u2_bad.aln")
	u2Ok := xatPathJoin(xd, "u2_ok.aln")
	badMan := xatPathJoin(xd, "bad.manifest")
	okMan := xatPathJoin(xd, "ok.manifest")
	badElf := xatPathJoin(xd, "bad_elf")
	okElf := xatPathJoin(xd, "ok_elf")
	c1 := xatPathJoin(xd, "c1")
	c2 := xatPathJoin(xd, "c2")
	sysMkdir(xd)
	writeFile(
		u1,
		"(export pub-u)\n(defun mut-xao ((v !vec)) -> !vec (vec-set v 0 99))\n(defun mut-str ((v \"!vec\")) -> !vec (vec-set v 0 88))\n(defun MutCase ((v !vec)) -> !vec (vec-set v 0 77))\n(defun pub-u () (list (mut-xao (vec 1 2)) (mut-str (vec 1 2)) (MutCase (vec 1 2))))\n",
	)
	writeFile(
		u2Bad,
		"(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-xao s) (vec-ref a 0))))\n",
	)
	writeFile(u2Ok, "(defun main-u () -> i64 (vec-ref (mut-xao (vec 1 2)) 0))\n")
	writeFile(badMan, alCat(u1, "\n", u2Bad, "\n"))
	writeFile(okMan, alCat(u1, "\n", u2Ok, "\n"))
	u2Bad2 := xatPathJoin(xd, "u2_bad2.aln")
	bad2Man := xatPathJoin(xd, "bad2.manifest")
	bad2Elf := xatPathJoin(xd, "bad2_elf")
	c3 := xatPathJoin(xd, "c3")
	u2Bad3 := xatPathJoin(xd, "u2_bad3.aln")
	bad3Man := xatPathJoin(xd, "bad3.manifest")
	bad3Elf := xatPathJoin(xd, "bad3_elf")
	c4 := xatPathJoin(xd, "c4")
	_w2 := writeFile(
		u2Bad2,
		"(defun main-u () -> i64 (let ((s (vec 1 2))) (let ((a s)) (mut-str s) (vec-ref a 0))))\n",
	)
	_wm2 := writeFile(bad2Man, alCat(u1, "\n", u2Bad2, "\n"))
	_w3 := writeFile(u2Bad3, "(defun main-u () -> i64 (let ((s (vec 1 2))) (MutCase s) (MutCase s) 0))\n")
	_wm3 := writeFile(bad3Man, alCat(u1, "\n", u2Bad3, "\n"))
	eb := xatFirstErr(
		[]any{
			xatExpectFailTokens(
				[]any{
					linkerBin,
					"--manifest",
					badMan,
					"--out-elf",
					badElf,
					"--compiler",
					comp,
					"--cache-dir",
					c1,
					"--workers",
					"1",
				},
				[]any{"Uniqueness error"},
				"Phase16A-xao-bad",
			),
			xatExpectFailTokens(
				[]any{
					linkerBin,
					"--manifest",
					bad2Man,
					"--out-elf",
					bad2Elf,
					"--compiler",
					comp,
					"--cache-dir",
					c3,
					"--workers",
					"1",
				},
				[]any{"Uniqueness error"},
				"Phase16A-xao-bad-str-export",
			),
			xatExpectFailTokens(
				[]any{
					linkerBin,
					"--manifest",
					bad3Man,
					"--out-elf",
					bad3Elf,
					"--compiler",
					comp,
					"--cache-dir",
					c4,
					"--workers",
					"1",
				},
				[]any{"Uniqueness error"},
				"Phase16A-xao-bad-mixedcase",
			),
		},
	)
	if (!(eb == nil)) {
		return eb
	} else {
		ok, out, _err := xatExecCheck(
	[]any{
		linkerBin,
		"--manifest",
		okMan,
		"--out-elf",
		okElf,
		"--compiler",
		comp,
		"--cache-dir",
		c2,
		"--workers",
		"1",
	},
	"",
	"Phase16A-xao-ok-link",
)
		if (ok == nil) {
			return out
		} else {
			return xatCallOk(okElf, "main-u", "99", "Phase16A-xao-ok-run")
		}
	}
}

// Write each `(file . source)` unit under `cd`, returning the manifest text (one absolute path per line).
// !caps: !fs
func xatP17ovrWrite(cd any, units any, acc any) any {
	if (units == nil) {
		return acc
	} else {
		fp := xatPathJoin(cd, alHead(alHead(units)))
		writeFile(fp, alTail(alHead(units)))
		return xatP17ovrWrite(cd, alTail(units), alCat(acc, fp, "\n"))
	}
}

// Link one multi-unit case under `xd/<tag>` with `alien-link`: a `fail-p` case must fail with `want` in its output,
// any other case must link and print exactly `want` from `main`.
// !caps: (!fs !exec)
func xatP17ovrCase(linkerBin any, comp any, xd any, tag any, units any, failP any, want any) any {
	cd := xatPathJoin(xd, tag)
	_d := sysMkdir(cd)
	man := xatPathJoin(cd, "manifest")
	elf := xatPathJoin(cd, "bin")
	_m := writeFile(man, xatP17ovrWrite(cd, units, ""))
	argv := []any{
		linkerBin,
		"--manifest",
		man,
		"--out-elf",
		elf,
		"--compiler",
		comp,
		"--cache-dir",
		xatPathJoin(cd, "cache"),
		"--workers",
		"1",
	}
	label := alCat("Phase17A-xao-", tag)
	if alTruthy(failP) {
		return xatExpectFailTokens(argv, []any{want}, label)
	} else {
		ok, out, _err := xatExecCheck(argv, "", alCat(label, "-link"))
		if (ok == nil) {
			return out
		} else {
			return xatCallOk(elf, "main", want, alCat(label, "-run"))
		}
	}
}

// Builds one multi-unit program through the CLI route (`alien --aln-manifest M --xao-cache D --run main`, which
// drives alien-link), expecting the build to fail with `want` (fail-p) or the run to print output containing it.
// !caps: (!fs !exec)
func xatO4r9CliXaoCase(cliBin any, comp any, linkerBin any, xd any, tag any, units any, failP any, want any) any {
	cd := xatPathJoin(xd, tag)
	_d := sysMkdir(cd)
	man := xatPathJoin(cd, "manifest")
	_m := writeFile(man, xatP17ovrWrite(cd, units, ""))
	argv := []any{
		cliBin,
		"--aln-manifest",
		man,
		"--xao-cache",
		xatPathJoin(cd, "xc"),
		"--compiler",
		comp,
		"--xao-linker",
		linkerBin,
		"--run",
		"main",
	}
	label := alCat("Phase17A-cli-xao-", tag)
	if alTruthy(failP) {
		return xatExpectFailTokens(argv, []any{want}, label)
	} else {
		ok, out, _err := xatExecCheck(argv, "", label)
		if (ok == nil) {
			return out
		} else if alTruthy(xatContains(out, want)) {
			return nil
		} else {
			return alCat(label, " expected output containing '", want, "', got: ", xatTrunc(out, 200))
		}
	}
}

// XAO shape preservation: module expansion (with or without a defmacro prelude) and type-alias expansion keep
// malformed parameter specs, typed let binders, field specs and dotted return types verbatim, so alien-link and
// `alien --xao-cache` reject them with the whole-program diagnostics instead of linking or crashing.
// !caps: (!fs !exec)
func xatCheckO4r9Xao(cliBin any, comp any, linkerBin any, td any) any {
	xd := xatPathJoin(td, "o4r9_xao")
	mac := "(defmacro twice (x) `(* 2 ,x))\n"
	sysMkdir(xd)
	return xatFirstErr(
		[]any{
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mm-param-no-type",
				[]any{alCons("u1.aln", alCat(mac, "(module m (export f) (def f ((x)) x))\n(import m)\n(def main () (twice (f 1)))\n"))},
				true,
				"Invalid parameter specification",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mm-param-dotted",
				[]any{alCons("u1.aln", alCat(mac, "(module m (export f) (def f ((x i64 . 3)) x))\n(import m)\n(def main () (twice (f 1)))\n"))},
				true,
				"Malformed expression: improper argument list",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mod-param-extra",
				[]any{alCons("u1.aln", "(module m (export f) (def f ((x i64 (> x 0) 99)) x))\n(import m)\n(def main () (f 1))\n")},
				true,
				"Invalid parameter specification",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mm-let-binder",
				[]any{alCons("u1.aln", alCat(mac, "(module m (export g) (def g (y) (let (((x) y)) x)))\n(import m)\n(def main () (twice (g 1)))\n"))},
				true,
				"Invalid typed binding in let/let*",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-alias-param-extra",
				[]any{
					alCons("u1.aln", "(type myint i64)\n(def f ((x myint (> x 0) 99)) x)\n"),
					alCons("u2.aln", "(def main () (f 1))\n"),
				},
				true,
				"Invalid parameter specification",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-alias-struct-extra",
				[]any{
					alCons("u1.aln", "(type myint i64)\n(struct s (a myint) (f i64 99))\n"),
					alCons("u2.aln", "(def main () 1)\n"),
				},
				true,
				"Struct error: invalid field specification in s",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mod-ret-dotted",
				[]any{alCons("u1.aln", "(module m (export f) (def f () -> (i64 . 1) 1))\n(import m)\n(def main () (f))\n")},
				true,
				"Type error: invalid type expression (i64 . 1)",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-ret-dotted",
				[]any{alCons("u1.aln", "(def f () -> (i64 . 1) 1)\n"), alCons("u2.aln", "(def main () (f))\n")},
				true,
				"Type error: invalid type expression (i64 . 1)",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mm-data-dotted",
				[]any{alCons("u1.aln", alCat(mac, "(module m (export dd V) (data dd (V (f i64 . 2))))\n(import m)\n(def main () (twice 1))\n"))},
				true,
				"Data error: invalid field specification in m/dd/m/v",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mac-struct-dotted",
				[]any{alCons("u1.aln", alCat(mac, "(struct s (f . i64))\n(def main () (twice 1))\n"))},
				true,
				"Struct error: malformed field list in s",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-mm-ok",
				[]any{alCons("u1.aln", alCat(mac, "(module m (export f) (def f ((x i64 (> x 0))) -> i64 x))\n(import m)\n(def main () (twice (f 21)))\n"))},
				nil,
				"42",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"o4r9-alias-ok",
				[]any{
					alCons("u1.aln", "(type myint i64)\n(struct s (a myint) (b i64))\n(def f ((x myint (> x 0))) -> myint (let (((y myint) x)) y))\n"),
					alCons("u2.aln", "(def main () (+ (f 2) (s-b (make-s 1 40))))\n"),
				},
				nil,
				"42",
			),
			xatO4r9CliXaoCase(
				cliBin,
				comp,
				linkerBin,
				xd,
				"o4r9-cli-mm-param-no-type",
				[]any{alCons("u1.aln", alCat(mac, "(module m (export f) (def f ((x)) x))\n(import m)\n(def main () (twice (f 1)))\n"))},
				true,
				"Invalid parameter specification",
			),
			xatO4r9CliXaoCase(
				cliBin,
				comp,
				linkerBin,
				xd,
				"o4r9-cli-mod-ret-dotted",
				[]any{alCons("u1.aln", "(module m (export f) (def f () -> (i64 . 1) 1))\n(import m)\n(def main () (f))\n")},
				true,
				"Type error: invalid type expression (i64 . 1)",
			),
			xatO4r9CliXaoCase(
				cliBin,
				comp,
				linkerBin,
				xd,
				"o4r9-cli-alias-let-binder",
				[]any{alCons("u1.aln", "(type myint i64)\n(def g (y) (let (((x myint 7) y)) x))\n(def main () (g 1))\n")},
				true,
				"Invalid typed binding in let/let*",
			),
			xatO4r9CliXaoCase(
				cliBin,
				comp,
				linkerBin,
				xd,
				"o4r9-cli-mm-ok",
				[]any{alCons("u1.aln", alCat(mac, "(module m (export f) (def f ((x i64 (> x 0))) -> i64 x))\n(import m)\n(def main () (twice (f 21)))\n"))},
				nil,
				"42",
			),
		},
	)
}

// Phase 17A XAO stdlib-override and transitive-alias checks: a sibling's user `vec-get-or`/`map-get-or`/`get-or`
// (typed or not) is never borrowed like the builtin (U4), and a `!T` alias from a third unit expands in stubs (U7).
// !caps: (!fs !exec)
func xatCheckP17aXaoOvr(linkerBin any, comp any, td any) any {
	xd := xatPathJoin(td, "p17a_xao_ovr")
	sysMkdir(xd)
	return xatFirstErr(
		[]any{
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u4-vec",
				[]any{
					alCons("ov.aln", "(def vec-get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"),
					alCons("caller.aln", "(def leak ((v (!vec i64))) -> (list i64)\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n"),
				},
				true,
				"Uniqueness error",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u4-map",
				[]any{
					alCons("ov.aln", "(def map-get-or ((m (map str i64)) (k str) (d i64)) -> (pair (map str i64) i64) (cons m d))\n"),
					alCons("caller.aln", "(def leak ((m (!map str i64))) -> (list i64)\n  (let* ((p (map-get-or m \"k\" 0)) (a (map-put m \"k\" 99))) (list (map-get (car p) \"k\") (map-get a \"k\"))))\n(def main () (leak (map \"k\" 1)))\n"),
				},
				true,
				"Uniqueness error",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u4-get",
				[]any{
					alCons("ov.aln", "(def get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"),
					alCons("caller.aln", "(def leak ((v (!vec i64))) -> (list i64)\n  (let* ((p (get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n"),
				},
				true,
				"Uniqueness error",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u4-untyped",
				[]any{
					alCons("ov.aln", "(def vec-get-or (v idx d) (cons v idx))\n"),
					alCons("caller.aln", "(def leak ((v (!vec i64))) -> list\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list p (vec-ref a 0))))\n(def main () (leak (vec 1 2 3)))\n"),
				},
				true,
				"Uniqueness error",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u4-shared-ok",
				[]any{
					alCons("ov.aln", "(def vec-get-or ((v (vec i64)) (idx i64) (d i64)) -> (pair (vec i64) i64) (cons v idx))\n"),
					alCons("caller.aln", "(def use-shared ((v (vec i64))) -> (list i64)\n  (let* ((p (vec-get-or v 0 0)) (a (vec-set v 0 99))) (list (vec-ref (car p) 0) (vec-ref a 0) (cdr p))))\n(def main () (use-shared (vec 1 2 3)))\n"),
				},
				nil,
				"(1 99 0)",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u4-builtin-ok",
				[]any{
					alCons("lib.aln", "(def helper ((x i64)) -> i64 (+ x 1))\n"),
					alCons("main.aln", "(def rd ((v (!vec i64))) -> (list i64)\n  (let* ((x (vec-get-or v 0 0)) (m (map-get-or (map \"k\" 5) \"k\" 0)) (a (vec-set v 0 (helper x)))) (list x m (vec-ref a 0))))\n(def main () (rd (vec 1 2 3)))\n"),
				},
				nil,
				"(1 5 2)",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u7-alias",
				[]any{
					alCons("u_types.aln", "(type U (!vec i64))\n"),
					alCons("u_ops.aln", "(def mut-u ((v U) (x i64)) -> U (vec-set v 0 x))\n"),
					alCons("u_main.aln", "(def main ()\n  (let* (((v (!vec i64)) (vec 1 2 3)) ((a (!vec i64)) (mut-u v 99))) (vec-ref a 0)))\n"),
				},
				nil,
				"99",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"u7-generic-alias",
				[]any{
					alCons("g_types.aln", "(type (UV a) (!vec a))\n"),
					alCons("g_ops.aln", "(def mut-uv ((v (UV i64)) (x i64)) -> (UV i64) (vec-set v 0 x))\n"),
					alCons("g_main.aln", "(def main () (let* (((v (!vec i64)) (vec 1 2 3)) (a (mut-uv v 77))) (vec-ref a 0)))\n"),
				},
				nil,
				"77",
			),
		},
	)
}

// Phase 17A XAO interface phase-2 checks (N-01/N-02): struct/data metas see cross-unit `type` aliases and struct names
// (raw f64/i64 layout and single-field arity match the defining unit's compile), sibling stubs may name the caller's
// own struct or alias, and stub types are checked statically exactly as in a whole-program compile.
// !caps: (!fs !exec)
func xatCheckP17aXaoXif2(linkerBin any, comp any, td any) any {
	xd := xatPathJoin(td, "p17a_xao_xif2")
	rd := "(def ok-err (th) !try (let ((r (xa-try th))) (if (and (vecp r) (eq (at r 0) 'ok)) (list 'ok (at r 1)) (list 'err (at r 1)))))\n(def dyn-id (x) x)\n"
	sysMkdir(xd)
	return xatFirstErr(
		[]any{
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n01-f64",
				[]any{
					alCons("u1.aln", "(type Real f64)\n"),
					alCons("u2.aln", "(struct Pt (x Real) (y Real))\n(def make-real-pt () -> Pt (make-pt 1.5 2.5))\n"),
					alCons("u3.aln", alCat(rd, "(def read-pt ((p Pt)) (match p ((Pt a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (read-pt (make-real-pt)))) (ok-err (lambda () (read-pt (dyn-id (vec '__struct_pt \"F\" \"S\")))))))\n")),
				},
				nil,
				"((ok (1.5 2.5)) (err \"Runtime type error\\n\"))",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n01-i64",
				[]any{
					alCons("u1.aln", "(type Num i64)\n"),
					alCons("u2.aln", "(struct Pair2 (x Num) (y Num))\n(def make-num-pair () -> Pair2 (make-pair2 1 2))\n"),
					alCons("u3.aln", alCat(rd, "(def read-p ((p Pair2)) (match p ((Pair2 a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (read-p (make-num-pair)))) (ok-err (lambda () (read-p (dyn-id (vec '__struct_pair2 \"F\" \"S\")))))))\n")),
				},
				nil,
				"((ok (1 2)) (err \"Runtime type error\\n\"))",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n01-one-field",
				[]any{
					alCons("u1.aln", "(type Score i64)\n"),
					alCons("u2.aln", "(struct Wrap (x Score))\n(def make-w () -> Wrap (make-wrap 7))\n"),
					alCons("u3.aln", "(def read-w ((w Wrap)) (match w ((Wrap a) (+ a 1))))\n(def main () (read-w (make-w)))\n"),
				},
				nil,
				"8",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n01-one-field-struct",
				[]any{
					alCons("u1.aln", "(struct Pt (x f64) (y f64))\n"),
					alCons("u2.aln", "(struct Hold (p Pt))\n(def mk-h () -> Hold (make-hold (make-pt 1.5 2.5)))\n"),
					alCons("u3.aln", "(def rd ((h Hold)) (match h ((Hold p) (pt-y p))))\n(def main () (rd (mk-h)))\n"),
				},
				nil,
				"2.5",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n02-self-struct",
				[]any{
					alCons("u1.aln", "(def get-i ((b (Box i64))) -> i64 (box-val b))\n"),
					alCons("u2.aln", "(struct (Box a) (val a))\n(def main () -> i64 (get-i \"nope\"))\n"),
				},
				true,
				"argument to get-i expected struct:box, got str",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n02-self-alias",
				[]any{
					alCons("u1.aln", "(def get-s ((s Score)) -> Score (+ s 1))\n"),
					alCons("u2.aln", "(type Score i64)\n(def main () -> i64 (get-s 41))\n"),
				},
				nil,
				"42",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n02-generic-struct",
				[]any{
					alCons("u1.aln", "(struct (Box a) (val a))\n"),
					alCons("u2.aln", "(def get-i ((b (Box i64))) -> i64 (box-val b))\n"),
					alCons("u3.aln", "(def main () -> i64 (get-i \"nope\"))\n"),
				},
				true,
				"argument to get-i expected struct:box, got str",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n02-param-alias",
				[]any{
					alCons("u1.aln", "(type (MyFn a) (fn (a) a))\n"),
					alCons("u2.aln", "(def call-f ((f (MyFn i64))) -> i64 (funcall f 1))\n"),
					alCons("u3.aln", "(def main () -> i64 (call-f 42))\n"),
				},
				true,
				"argument to call-f expected fn, got i64",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n02-ret-alias",
				[]any{
					alCons("u1.aln", "(type (MyL a) (list a))\n"),
					alCons("u2.aln", "(def mk () -> (MyL i64) (list 1))\n"),
					alCons("u3.aln", "(def main () -> str (car (mk)))\n"),
				},
				true,
				"return expected str, got i64",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"n02-zero-arity-alias",
				[]any{
					alCons("u1.aln", "(type Score i64)\n"),
					alCons("u2.aln", "(def inc-score ((s Score)) -> Score (+ s 1))\n"),
					alCons("u3.aln", "(def main () -> i64 (inc-score 41))\n"),
				},
				nil,
				"42",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"br04-fn-alias-f64",
				[]any{
					alCons("u1.aln", "(type Real f64)\n"),
					alCons("u2.aln", "(def real (x) x)\n(struct Pt (x Real) (y Real))\n(def mk-pt-dyn (a b) (make-pt a b))\n"),
					alCons("u3.aln", alCat(rd, "(def rd-pt ((p Pt)) (match p ((Pt a b) (list a b))))\n(def main () !try (list (ok-err (lambda () (rd-pt (make-pt 1.5 2.5)))) (ok-err (lambda () (rd-pt (dyn-id (vec '__struct_pt \"FORGED\" \"BAD\")))))))\n")),
				},
				nil,
				"((ok (1.5 2.5)) (err \"Runtime type error\\n\"))",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"br04-fn-alias-one-field",
				[]any{
					alCons("u1.aln", "(type Score i64)\n"),
					alCons("u2.aln", "(def score (x) x)\n(struct Wrap (x Score))\n(def mk-w () -> Wrap (make-wrap 42))\n"),
					alCons("u3.aln", "(def main () -> i64 (match (mk-w) ((Wrap x) x)))\n"),
				},
				nil,
				"42",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"br01-gen-stub-any",
				[]any{
					alCons("u1.aln", "(def (id a) ((x a)) -> a x)\n"),
					alCons("u2.aln", "(def dyn-box () -> any 42)\n(def take-str ((s str)) -> i64 (string-length s))\n(def main () -> i64 (let ((v (id (dyn-box)))) (if (stringp v) (take-str v) 0)))\n"),
				},
				nil,
				"0",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"br02-ret-refinement",
				[]any{
					alCons("u1.aln", "(def my-ok (x) (> x 0))\n(def f ((x i64)) -> (i64 (my-ok x)) (+ x 1))\n"),
					alCons("u2.aln", "(def main () -> i64 (f 41))\n"),
				},
				nil,
				"42",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"ar04-reserved-private",
				[]any{
					alCons("u1.aln", "(def main () (pvec-len (pvec-push (pvec-empty) 1)))\n"),
					alCons("u2.aln", "(def xa-pvec-len (pv) 1000)\n"),
				},
				true,
				"Reserved internal name: xa-pvec-len",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"r3-reserved-data-parse",
				[]any{
					alCons("u1.aln", "(data Fake (xa-std-parse-lisp-try (x any)))\n"),
					alCons("u2.aln", "(def main () !try (xa-std-parse-lisp-try \"(+ 1 2)\"))\n"),
				},
				true,
				"Reserved internal name: xa-std-parse-lisp-try",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"r3-reserved-struct-pred",
				[]any{
					alCons("u1.aln", "(struct xa-pvec-ok (v i64))\n"),
					alCons("u2.aln", "(def main () (xa-pvec-ok-p (pvec-empty)))\n"),
				},
				true,
				"Reserved internal name: xa-pvec-ok-p",
			),
			xatP17ovrCase(
				linkerBin,
				comp,
				xd,
				"r3-reserved-struct-acc",
				[]any{
					alCons("u1.aln", "(struct xa-pvec (len i64) (ref i64))\n"),
					alCons("u2.aln", "(def main () (xa-pvec-len (pvec-empty)))\n"),
				},
				true,
				"Reserved internal name: xa-pvec-len",
			),
			func() any {
				src := xatPathJoin(xd, "br06_src.aln")
				trail := xatPathJoin(xd, "br06_items.aln")
				ptUnit := xatPathJoin(xd, "r3_pt_unit.aln")
				ptBadArity := xatPathJoin(xd, "r3_pt_bad_arity.aln")
				ptBadLen1 := xatPathJoin(xd, "r3_pt_bad_len1.aln")
				ptBadLen3 := xatPathJoin(xd, "r3_pt_bad_len3.aln")
				_w1 := writeFile(src, "(type Real f64)\n(struct Pt (x Real))\n")
				_w2 := writeFile(trail, "((xif-meta (__xa_type_meta \"real\" 0 nil f64)))\n(trailing-junk 1 2 3)\n")
				_w3 := writeFile(ptUnit, "(def main () 42)\n")
				_w4 := writeFile(ptBadArity, "(xao-pre-types ((\"real\" \"not-a-num\")))\n")
				_w5 := writeFile(ptBadLen1, "(xao-pre-types)\n")
				_w6 := writeFile(ptBadLen3, "(xao-pre-types ((\"real\" 0)) extra)\n")
				return xatFirstErr(
					[]any{
						xatExpectFailTokens(
							[]any{
								comp,
								"--call",
								"xa-xao-iface-with",
								"--aln-file-arg",
								src,
								"--aln-file-arg",
								trail,
								"--raw",
							},
							[]any{"Malformed XAO extforms"},
							"Phase17A-xao-br06-trailing-extforms",
						),
						xatExpectFailTokens(
							[]any{
								comp,
								"--call",
								"xa-xao-expand-unit",
								"--aln-file-arg",
								ptUnit,
								"--aln-file-arg",
								ptBadArity,
								"--arg",
								"0",
								"--raw",
							},
							[]any{"Malformed XAO macro prelude type header"},
							"Phase17A-xao-r3-pre-types-nonnum-arity",
						),
						xatExpectFailTokens(
							[]any{
								comp,
								"--call",
								"xa-xao-expand-unit",
								"--aln-file-arg",
								ptUnit,
								"--aln-file-arg",
								ptBadLen1,
								"--arg",
								"0",
								"--raw",
							},
							[]any{"Malformed XAO macro prelude type headers"},
							"Phase17A-xao-r3-pre-types-len1",
						),
						xatExpectFailTokens(
							[]any{
								comp,
								"--call",
								"xa-xao-expand-unit",
								"--aln-file-arg",
								ptUnit,
								"--aln-file-arg",
								ptBadLen3,
								"--arg",
								"0",
								"--raw",
							},
							[]any{"Malformed XAO macro prelude type headers"},
							"Phase17A-xao-r3-pre-types-len3",
						),
					},
				)
			}(),
		},
	)
}

// Check the installed macro definitions without embedding copies or relying on a later type error.
// !caps: (!fs !exec)
func xatCheckP17MacroValidation(cliBin any, comp any, libd any, td any) any {
	dupR := xatPathJoin(td, "p17_let_result_dup.aln")
	dupO := xatPathJoin(td, "p17_let_some_dup.aln")
	badType := xatPathJoin(td, "p17_newtype_bad_bang.aln")
	numType := xatPathJoin(td, "p17_newtype_numeric_bang.aln")
	goodType := xatPathJoin(td, "p17_newtype_valid_bang.aln")
	writeFile(dupR, "(import macros)\n(def main () (let-result (Ok oK) () 42))\n")
	writeFile(dupO, "(import macros)\n(def main () (let-some (Some sOmE) () 42))\n")
	writeFile(badType, "(import macros)\n(newtype Bad !nil)\n(def main () 42)\n")
	writeFile(numType, "(import macros)\n(newtype Bad !123)\n(def main () 42)\n")
	writeFile(goodType, "(import macros)\n(newtype Good !vec)\n(def main () 42)\n")
	return xatFirstErr(
		[]any{
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", dupR, "--macroexpand"},
				[]any{"let-result: constructor pair must be distinct"},
				"Phase17 let-result duplicate constructors",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", dupO, "--macroexpand"},
				[]any{"let-some: constructor pair must be distinct"},
				"Phase17 let-some duplicate constructors",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", badType, "--macroexpand"},
				[]any{"newtype: invalid base type"},
				"Phase17 newtype invalid !base type",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", numType, "--macroexpand"},
				[]any{"newtype: invalid base type"},
				"Phase17 newtype numeric !base type",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", goodType, "--macroexpand"},
				[]any{"!vec"},
				"Phase17 newtype valid !base type",
			),
		},
	)
}

// The old result_io locals already avoided this capture at runtime. Check the generated bindings too so
// dropping the explicit gensyms fails even if the runtime output remains correct.
// !caps: (!fs !exec)
func xatCheckP17ResultIoHygiene(cliBin any, comp any, libd any, td any) any {
	src := xatPathJoin(td, "p17_result_io_hygiene.aln")
	dst := xatPathJoin(td, "p17_result_io_data")
	bin := xatPathJoin(td, "p17_result_io_hygiene.elf")
	argv := []any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", src}
	writeFile(
		src,
		alCat("(import result)\n(import result_io)\n", "(def main ((rio-path str) (rio-data str) (rio-stdin str) (rio-argv (list str))) (!fs !exec !try)\n", "  (let ((rio-res \"outer\"))\n", "    (list (ok-p (try-write-file rio-data rio-path))\n", "          (ok-val (try-read-file rio-data))\n", "          (ok-val (try-mmap-file rio-data))\n", "          (ok-val (try-sys-exec rio-argv rio-stdin))\n", "          rio-res)))\n"),
	)
	expanded := sysExec(append(argv, []any{"--macroexpand"}), "")
	out := alHead(alTail(expanded))
	if (!(alHead(expanded) == 0)) {
		return alCat("Phase17 result_io --macroexpand failed: ", nth(2, expanded))
	} else if alTruthy(xatCheckAllTokens(
		out,
		[]any{
			"_rio-path str)",
			"_rio-data str)",
			"_rio-argv (list str))",
			"_rio-stdin str)",
			"_rio-res (result/result",
		},
	)) {
		return "Phase17 result_io --macroexpand missing gensymed macro-local bindings"
	} else if ((stringFind(out, "((rio-path str) rio-data)", 0) >= 0) ||
		(stringFind(out, "((rio-data str) rio-path)", 0) >= 0) ||
		(stringFind(out, "((rio-res (result/result", 0) >= 0) ||
		(stringFind(out, "((rio-argv (list str)) rio-argv)", 0) >= 0) ||
		(stringFind(out, "((rio-stdin str) rio-stdin)", 0) >= 0)) {
		return "Phase17 result_io --macroexpand emitted an ordinary macro-local binding"
	} else {
		return alOr(
			xatExpectOkTokens(
				append(argv, []any{"--bin", bin}),
				nil,
				"Phase17 build result_io hygiene fixture",
			),
			func() any {
				return xatExpectOkExact(
					[]any{
						bin,
						"--call",
						"main",
						"--args",
						formatSexp([]any{"payload", dst, "stdin", []any{"/bin/cat"}}),
					},
					"(t \"payload\" \"payload\" (0 \"stdin\" \"\") \"outer\")",
					"Phase17 result_io caller names and swapped args",
				)
			},
		)
	}
}

// Phase 17 standard-library checks: let-ok in a Wave-2 typed module (N-11), (import result_io) under restricted
// --caps (N-12), and lib/result.aln immune to user pvec-len / try-parse-lisp overrides (N-13).
// !caps: (!fs !exec)
func xatCheckP17NeonLib(cfg any, cliBin any, comp any, td any) any {
	dir := alGet(cfg, "dir")
	libd := func() any { if alEqual(dir, "src") { return "lib" }; return xatPathJoin(dir, "../lib") }()
	lok := xatPathJoin(td, "p17_letok_typed.aln")
	rio := xatPathJoin(td, "p17_result_io_caps.aln")
	rhj := xatPathJoin(td, "p17_result_hijack.aln")
	rioBad := xatPathJoin(td, "p17_result_io_caps_bad.aln")
	rioTy := xatPathJoin(td, "p17_result_io_types.aln")
	_wty := writeFile(
		rioTy,
		"(import result)\n(import result_io)\n(def main () (!fs-ro !try) (try-read-file 12345))\n",
	)
	writeFile(
		lok,
		alCat("(import result)\n(import macros)\n(def mk-l ((x i64)) -> (list i64) (list x))\n", "(def main () (list (let-ok ((x (cons 'ok 42))) (cons 'ok (+ x 1))) (let-ok ((y (vec 'err \"e\"))) y)))\n"),
	)
	writeFile(
		rio,
		alCat("(import result)\n(import result_io)\n", "(def main () !try (list (err-p (try-result (lambda () (/ 1 0)))) (ok-val (try-result (lambda () 7)))))\n"),
	)
	writeFile(
		rioBad,
		alCat("(import result)\n(import result_io)\n", "(def main () (!fs-ro !try) (err-p (try-read-file \"/nonexistent/alien-p17\")))\n"),
	)
	writeFile(
		rhj,
		alCat("(import result)\n(def pvec-len (pv) 1000)\n(def try-parse-lisp (s) (vec 'ok 'hijacked))\n", "(def main () !try (let ((pv (pvec-push (pvec-empty) 42))) ", "(list (none-p (pvec-get-opt pv 5)) (option-unwrap-or (pvec-get-opt pv 0) 0) ", "(ok-val (parse-lisp-result \"(+ 1 2)\")) (pvec-len pv))))\n"),
	)
	return xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", lok, "--run", "main"},
				[]any{"((ok . 43) #(err \"e\"))"},
				"Phase17 N-11 let-ok in a typed module",
			),
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--lib-dir",
					libd,
					"--caps",
					"try",
					"--file",
					rio,
					"--run",
					"main",
				},
				[]any{"(t 7)"},
				"Phase17 N-12 (import result_io) under --caps try",
			),
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--lib-dir",
					libd,
					"--caps",
					"fs-ro,try",
					"--file",
					rio,
					"--run",
					"main",
				},
				[]any{"(t 7)"},
				"Phase17 N-12 (import result_io) under --caps fs-ro,try",
			),
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--lib-dir",
					libd,
					"--caps",
					"fs-ro,try",
					"--file",
					rioBad,
					"--run",
					"main",
				},
				[]any{"t"},
				"Phase17 N-12 try-read-file under --caps fs-ro,try",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--lib-dir",
					libd,
					"--caps",
					"try",
					"--file",
					rioBad,
					"--run",
					"main",
				},
				[]any{"Capability error"},
				"Phase17 N-12 try-read-file still needs fs-ro at the call site",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", rhj, "--run", "main"},
				[]any{"(t 42 ((+ 1 2)) 1000)"},
				"Phase17 N-13 lib/result immune to user pvec-len/try-parse-lisp",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--lib-dir", libd, "--file", rioTy, "--run", "main"},
				[]any{"let binding expected str, got i64"},
				"Phase17 N-12 result_io macros keep static argument types",
			),
			xatCheckP17MacroValidation(cliBin, comp, libd, td),
			xatCheckP17ResultIoHygiene(cliBin, comp, libd, td),
		},
	)
}

// Return the Phase 17E pure-concurrency fixture (`pmap`, `pmap-vec`, `pfold`, `par-let`, lazy `future`/`force`, nested arena, traps, parallel AVX2).
func xatP16eSrc() any {
	return stringJoin(
		[]any{
			"(def- p16e-iota ((lo i64) (hi i64) (acc list)) -> list",
			"  (if (fx<= hi lo) acc (p16e-iota lo (fx- hi 1) (cons (fx- hi 1) acc))))",
			"(def- p16e-sum-list ((xs list) (acc i64)) -> i64",
			"  (if (null xs) acc (p16e-sum-list (cdr xs) (+ acc (car xs)))))",
			"(def- p16e-sum-vec ((v vec) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc (p16e-sum-vec v (fx+ i 1) n (+ acc (at v i)))))",
			"(def- p16e-rep-f64 ((n i64) (x f64) (acc list)) -> list",
			"  (if (fx<= n 0) acc (p16e-rep-f64 (fx- n 1) x (cons x acc))))",
			"(def- p16e-fib-seq ((n i64)) -> i64",
			"  (if (fx< n 2) n (fx+ (p16e-fib-seq (fx- n 1)) (p16e-fib-seq (fx- n 2)))))",
			"(def- p16e-fib-par ((n i64) (d i64)) -> i64",
			"  (if (or (fx<= d 0) (fx< n 2))",
			"    (p16e-fib-seq n)",
			"    (par-let ((a (p16e-fib-par (fx- n 1) (fx- d 1)))",
			"              (b (p16e-fib-par (fx- n 2) (fx- d 1))))",
			"      (fx+ a b))))",
			"(def- p16e-spawn-futures ((i i64) (n i64) (acc list)) -> list",
			"  (if (fx>= i n) acc",
			"    (p16e-spawn-futures (fx+ i 1) n (cons (future (+ i 0)) acc))))",
			"(def- p16e-sum-futures ((fs list) (acc i64)) -> i64",
			"  (if (null fs) acc (p16e-sum-futures (cdr fs) (+ acc (force (car fs))))))",
			"(def- p16e-fbip-axpy ((a f64) (x f64-vec) (y !f64-vec)) -> !f64-vec",
			"  (f64-vec-axpy a x y))",
			"(def- p16e-test-pmap () !actors",
			"  (let ((p100 (pmap (lambda (x) (+ x 1)) (p16e-iota 0 100 nil)))",
			"        (p140 (pmap (lambda (x) (* x 2)) (p16e-iota 0 140 nil))))",
			"    (list (fx= (len p100) 100) (fx= (p16e-sum-list p100 0) 5050)",
			"          (fx= (len p140) 140) (fx= (p16e-sum-list p140 0) 19460))))",
			"(def- p16e-test-pmap-vec ()",
			"  (let* ((pv8 (pmap-vec (lambda (x) (+ x 10)) (vec 1 2 3 4 5 6 7 8)))",
			"         (v200 (apply vec (p16e-iota 0 200 nil)))",
			"         (pv200 (pmap-vec (lambda (x) (+ x 1)) v200)))",
			"    (list (fx= (len pv8) 8) (fx= (p16e-sum-vec pv8 0 8 0) 116)",
			"          (fx= (len pv200) 200) (fx= (p16e-sum-vec pv200 0 200 0) 20100))))",
			"(def- p16e-test-pfold ()",
			"  (let ((pf-v (pfold (lambda (k) (* k 2)) (lambda (a b) (+ a b)) 0 (vec 1 2 3 4 5 6 7 8)))",
			"        (pf-i64 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 (i64-vec-from-list '(1 2 3 4 5 6 7 8))))",
			"        (pf-f64 (f64->int (pfold (lambda (k) (f64* k (f64 2))) (lambda (a b) (f64+ a b)) (f64 0)",
			"                                 (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))",
			"        (pf-f32 (f64->int (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 0)",
			"                                 (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4) (f64 5) (f64 6) (f64 7) (f64 8))))))",
			"        (pf-i32 (pfold (lambda (k) (+ k 10)) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(1 2 3 4 5 6 7 8))))",
			"        (pf-u8 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3 4 5 6 7 8))))",
			"        (pf-lst (pfold (lambda (k) (* k k)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6 7 8))))",
			"    (list pf-v pf-i64 pf-f64 pf-f32 pf-i32 pf-u8 pf-lst)))",
			"(def- p16e-test-par-let ()",
			"  (let ((pl0 (par-let () 77))",
			"        (pl1 (par-let ((a 41)) (+ a 1)))",
			"        (pl2 (par-let ((a 10) (b 32)) (+ a b)))",
			"        (pl14 (par-let ((a0 1) (a1 2) (a2 3) (a3 4) (a4 5) (a5 6) (a6 7)",
			"                        (a7 8) (a8 9) (a9 10) (a10 11) (a11 12) (a12 13) (a13 14))",
			"                (+ (+ (+ a0 a1) (+ a2 a3))",
			"                   (+ (+ (+ a4 a5) (+ a6 a7))",
			"                      (+ (+ (+ a8 a9) (+ a10 a11)) (+ a12 a13))))))",
			"        (fib20 (p16e-fib-par 20 2))",
			"        (gc4k (par-let ((xs (p16e-iota 0 4000 nil))",
			"                        (ys (p16e-iota 4000 8000 nil)))",
			"                (and (fx= (len xs) 4000)",
			"                     (and (fx= (len ys) 4000)",
			"                          (and (fx= (car xs) 0) (fx= (car ys) 4000))))))",
			"        (uniq-pl (par-let (((v !vec) (vec 10 20 30))",
			"                           ((m !map) (put (map) 'k 99)))",
			"                   (let ((v2 (vec-set v 1 55))",
			"                         (m2 (put m 'k2 101)))",
			"                     (+ (at v2 1) (+ (get m2 'k) (get m2 'k2))))))",
			"        (shad-pl (let ((vec (lambda (x y) (+ x y)))",
			"                       (vec-ref (lambda (a b) (* a b))))",
			"                   (par-let ((a 3) (b 4))",
			"                     (list (funcall vec a b) (funcall vec-ref a b))))))",
			"    (list pl0 pl1 pl2 pl14 fib20 gc4k uniq-pl shad-pl)))",
			"(def- p16e-test-futures ()",
			"  (let* ((lazy-ok (let ((f (future (/ 1 0)))) 42))",
			"         (fs (future (+ 20 22)))",
			"         (fl (future (list 1 2 3)))",
			"         (ring280 (p16e-sum-futures (p16e-spawn-futures 0 280 nil) 0))",
			"         (fnest1 (future (pmap-vec (lambda (x) (+ x 1)) (vec 1 2 3 4 5 6))))",
			"         (fnest2 (future (pfold (lambda (x) (* x 2)) (lambda (a b) (+ a b)) 0 '(1 2 3 4 5 6)))))",
			"    (list lazy-ok (futurep fs) (futurep 42) (force fs) (force fs)",
			"          (force fl) (force fl) ring280",
			"          (p16e-sum-vec (force fnest1) 0 6 0) (force fnest2))))",
			"(def- p16e-test-arena-pmap () !actors",
			"  (let ((res (with-arena",
			"               (pmap (lambda (x)",
			"                       (with-arena",
			"                         (let ((xs (list x (+ x 1) (+ x 2))))",
			"                           (+ (car xs) (cadr (cdr xs))))))",
			"                     (p16e-iota 0 20 nil)))))",
			"    (list (len res) (p16e-sum-list res 0))))",
			"(def- p16e-err-has (r tok)",
			"  (and (vecp r) (and (eq (at r 0) 'err) (and (stringp (at r 1)) (fx>= (string-find (at r 1) tok 0) 0)))))",
			"(def- p16e-test-traps () (!actors !try)",
			"  (let ((t0 (xa-try (lambda () (par-let ((a (/ 1 0)) (b (error \"later-err\"))) (+ a b)))))",
			"        (t1 (xa-try (lambda () (par-let ((a 1) (b (error \"br1-boom\")) (c (error \"br2-boom\"))) (+ a (+ b c))))))",
			"        (tp (xa-try (lambda () (pmap (lambda (i)",
			"                                       (if (fx= i 3) (error \"pmap-i3\")",
			"                                         (if (fx= i 9) (error \"pmap-i9\") i)))",
			"                                     (p16e-iota 0 16 nil)))))",
			"        (ok-pl (par-let ((x 10) (y 20)) (+ x y)))",
			"        (ok-pm (pmap (lambda (x) (+ x 1)) '(1 2 3 4 5 6))))",
			"    (list (p16e-err-has t0 \"Division by zero\")",
			"          (p16e-err-has t1 \"br1-boom\")",
			"          (p16e-err-has tp \"pmap-i3\")",
			"          ok-pl ok-pm)))",
			"(def- p16e-test-avx2-par ()",
			"  (let* ((fx (f64-vec-from-list (p16e-rep-f64 20000 (f64 2) nil)))",
			"         (fy (f64-vec-scale fx (f64 3)))",
			"         (fadd (f64-vec-add fx fy))",
			"         (fmul (f64-vec-mul fx fy))",
			"         (faxpy (f64-vec-axpy (f64 4) fx fy))",
			"         (fdot (f64-vec-dot fx fy))",
			"         (fsum (f64-vec-sum faxpy))",
			"         (fbip (let (((y !f64-vec) (f64-vec-scale fx (f64 3))))",
			"                 (f64->int (f64-vec-sum (p16e-fbip-axpy (f64 2) fx y)))))",
			"         (i64s (i64-vec-sum (i64-vec-make 20000 3)))",
			"         (i64big (= (i64-vec-sum (i64-vec-make 20000 1000000000000000)) 20000000000000000000))",
			"         (f32a (f32-vec-make 40000 (f64 2)))",
			"         (f32b (f32-vec-scale f32a (f64 3)))",
			"         (f32c (f32-vec-add f32a f32b))",
			"         (f32s (f64->int (f32-vec-sum f32c)))",
			"         (f32d (f64->int (f32-vec-dot f32a f32b)))",
			"         (i32a (i32-vec-make 40000 3))",
			"         (i32b (i32-vec-make 40000 4))",
			"         (i32c (i32-vec-add i32a i32b))",
			"         (i32s (i32-vec-sum i32c))",
			"         (i32d (i32-vec-dot i32a i32b))",
			"         (i32d-2l (= (i32-vec-dot (i32-vec-make 9 1073741824) (i32-vec-make 9 1073741824)) 10376293541461622784))",
			"         (i32d-pneg (= (i32-vec-dot (i32-vec-make 40000 2147483647) (i32-vec-make 40000 -2147483648)) -184467440651196170240000))",
			"         (f32odd (f32-vec-make 32769 (f64 2)))",
			"         (f32odd-ok (and (= (f64->int (f32-vec-sum f32odd)) 65538)",
			"                         (= (f64->int (f32-vec-dot f32odd f32odd)) 131076)))",
			"         (f32big (f32-vec-sum (f32-vec-make 40000 (f64 \"1e35\"))))",
			"         (f32big-ok (and (f64> f32big (f64 \"3.9e39\")) (f64< f32big (f64 \"4.1e39\"))))",
			"         (u8s (u8-vec-sum (u8-vec-make 140000 3))))",
			"    (list (f64->int (f64-vec-sum fy))",
			"          (f64->int (f64-vec-sum fadd))",
			"          (f64->int (f64-vec-sum fmul))",
			"          (f64->int fsum)",
			"          (f64->int fdot)",
			"          fbip i64s i64big f32s f32d i32s i32d i32d-2l i32d-pneg f32odd-ok f32big-ok u8s)))",
			"(def p16e-run () (!actors !try)",
			"  (list (p16e-test-pmap)",
			"        (p16e-test-pmap-vec)",
			"        (p16e-test-pfold)",
			"        (p16e-test-par-let)",
			"        (p16e-test-futures)",
			"        (p16e-test-arena-pmap)",
			"        (p16e-test-traps)",
			"        (p16e-test-avx2-par)))",
		},
		"\n",
	)
}

// Return the Phase 17E sandbox fixture verifying lazy `future`, `with-arena` futures, and FBIP/`pfold` fuel metering inside `xa-jit-sandbox`.
func xatP16eJitSrc() any {
	return stringJoin(
		[]any{
			"(def p16e-jit-sb () !jit",
			"  (let ((sb-lazy (xa-jit-sandbox '((def f () (let ((x (future (/ 1 0)))) 42)))",
			"                                 \"f\" nil \"none\" 1048576 100000))",
			"        (sb-arena (xa-jit-sandbox '((def f () (let ((fut (with-arena (future (list 1 2 3))))) (force fut))))",
			"                                  \"f\" nil \"none\" 1048576 100000))",
			"        (sb-fbip-fuel (xa-jit-sandbox",
			"                        '((def lp (n a x (y !f64-vec))",
			"                            (if (<= n 0) 0 (lp (- n 1) a x (f64-vec-axpy a x y))))",
			"                          (def mk (n acc) (if (<= n 0) acc (mk (- n 1) (cons (f64 1) acc))))",
			"                          (def f ()",
			"                            (let ((x (f64-vec-from-list (mk 1600 nil)))",
			"                                  ((y !f64-vec) (f64-vec-from-list (mk 1600 nil))))",
			"                              (lp 500 (f64 1) x y))))",
			"                        \"f\" nil \"none\" 4194304 20000))",
			"        (sb-pfold-fuel (xa-jit-sandbox",
			"                         '((def f ()",
			"                             (let ((v (u8-vec-make 50000 1)))",
			"                               (pfold not eq nil v))))",
			"                         \"f\" nil \"none\" 1048576 2000)))",
			"    (and (equal sb-lazy (vec 'ok 42))",
			"         (equal sb-arena (vec 'ok '(1 2 3)))",
			"         (eq (at sb-fbip-fuel 0) 'err)",
			"         (eq (at sb-pfold-fuel 0) 'err))))",
		},
		"\n",
	)
}

// Generate a 180-function program with shared string/BigInt literals to exercise parallel multi-worker compiler codegen.
func xatP16eMk180Defuns(i int64, n int64, acc []any) []any {
	if (i >= n) {
		return reverse(alCons("(def p16e-parcg-main () (list (+ (f0 1) (+ (f59 1) (+ (f119 1) (f178 1)))) (eq (s0) (s178)) (eq (b0) (b178))))", alCons("(def b178 () 100000000000000000000)", alCons("(def s178 () \"shared-parcg-lit\")", acc))))
	} else {
		acc1 := func() any { if (i == 0) { return alCons("(def b0 () 100000000000000000000)", alCons("(def s0 () \"shared-parcg-lit\")", acc)) }; return acc }()
		return xatP16eMk180Defuns(
			alWrap((i + 1)),
			n,
			alCons(alCat("(def f", alStr(i), " ((x i64)) -> i64 (+ x ", alStr(i), "))"), acc1),
		)
	}
}

// Return 15 static capability, internal-op, and uniqueness rejection cases for pure concurrency forms at a given `-O` level.
func xatP16eRejectCasesAt(optFlag any, optLbl any) any {
	return []any{
		[]any{
			alCat("p16e_rej_pmapvec_io_", optLbl),
			"(def h (x) !io (print x) x)\n(def f () (pmap-vec h (vec 1 2)))\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-pmap-vec-", optLbl),
		},
		[]any{
			alCat("p16e_rej_pfold_w_", optLbl),
			"(def h (x) !io (print x) x)\n(def f () (pfold h (lambda (a b) (+ a b)) 0 '(1 2 3 4)))\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-pfold-worker-", optLbl),
		},
		[]any{
			alCat("p16e_rej_pfold_c_", optLbl),
			"(def c (a b) !io (print a) (+ a b))\n(def f () (pfold (lambda (x) x) c 0 '(1 2 3 4)))\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-pfold-combine-", optLbl),
		},
		[]any{
			alCat("p16e_rej_parlet1_", optLbl),
			"(def f () !io (par-let ((a (progn (print 1) 2))) a))\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-par-let-n1-", optLbl),
		},
		[]any{
			alCat("p16e_rej_parlet2_", optLbl),
			"(def f () !io (par-let ((a (progn (print 1) 2)) (b 3)) (+ a b)))\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-par-let-n2-", optLbl),
		},
		[]any{
			alCat("p16e_rej_future_", optLbl),
			"(def f () !io (future (progn (print 1) 2)))\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-future-", optLbl),
		},
		[]any{
			alCat("p16e_rej_esc_pmapvec_", optLbl),
			"(def f () pmap-vec)\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-esc-pmap-vec-", optLbl),
		},
		[]any{
			alCat("p16e_rej_esc_pfold_", optLbl),
			"(def f () pfold)\n",
			[]any{optFlag},
			[]any{"Capability error"},
			alCat("Phase16E-rej-esc-pfold-", optLbl),
		},
		[]any{
			alCat("p16e_rej_int_pvec_", optLbl),
			"(def f () (__xa_par_vec 1))\n",
			[]any{optFlag},
			[]any{"Forbidden internal"},
			alCat("Phase16E-rej-int-pvec-", optLbl),
		},
		[]any{
			alCat("p16e_rej_int_pref_", optLbl),
			"(def f () (__xa_par_ref (vec 1) 0))\n",
			[]any{optFlag},
			[]any{"Forbidden internal"},
			alCat("Phase16E-rej-int-pref-", optLbl),
		},
		[]any{
			alCat("p16e_rej_int_prun_", optLbl),
			"(def f () (__xa_par_run (vec)))\n",
			[]any{optFlag},
			[]any{"Forbidden internal"},
			alCat("Phase16E-rej-int-prun-", optLbl),
		},
		[]any{
			alCat("p16e_rej_int_fut_", optLbl),
			"(def f () (__xa_future (lambda () 1)))\n",
			[]any{optFlag},
			[]any{"Forbidden internal"},
			alCat("Phase16E-rej-int-fut-", optLbl),
		},
		[]any{
			alCat("p16e_rej_parlet_nonu_", optLbl),
			"(def f () (let ((s (vec 1 2))) (par-let (((v !vec) s)) (at v 0))))\n",
			[]any{optFlag},
			[]any{"Uniqueness error"},
			alCat("Phase16E-rej-parlet-nonuniq-", optLbl),
		},
		[]any{
			alCat("p16e_rej_parlet_capu_", optLbl),
			"(def f ((v !vec)) (par-let ((a (at v 0)) (b 1)) (+ a b)))\n",
			[]any{optFlag},
			[]any{"Uniqueness error"},
			alCat("Phase16E-rej-parlet-capuniq-", optLbl),
		},
		[]any{
			alCat("p16e_rej_parlet_dup_", optLbl),
			"(def f () (par-let ((x 1) (x 2)) x))\n",
			[]any{optFlag},
			[]any{"Duplicate binding"},
			alCat("Phase16E-rej-parlet-dup-", optLbl),
		},
	}
}

// Phase 17E: verify pure-concurrency parity, sandbox futures/fuel, module `par-let` hygiene, 180-defun parallel codegen, and 30 rejects.
// !caps: (!io !fs !exec)
func xatCheckP16e(cliBin any, comp any, td any) any {
	expConc := alCat("((t t t t) (t t t t) (72 44 72 36 116 36 204) ", "(77 42 42 105 6765 t 255 (7 12)) ", "(42 t nil 42 42 (1 2 3) (1 2 3) 39060 27 42) ", "(20 420) (t t t 30 (2 3 4 5 6 7)) ", "(120000 160000 240000 280000 240000 200000 60000 t 320000 480000 280000 480000 t t t t 420000))")
	sbLp := xatPathJoin(td, "p16e_sb.aln")
	_wsb := writeFile(sbLp, xatP16eJitSrc())
	ep, _gc := xatP14CheckParity(
	comp,
	td,
	"p16e_conc",
	xatP16eSrc(),
	"p16e-run",
	expConc,
	true,
	"Phase16E-conc",
)
	if (!(ep == nil)) {
		return ep
	} else {
		esb := xatFirstErr(
			[]any{
				xatCmdCallOk(
					comp,
					"--jit-aln",
					sbLp,
					"p16e-jit-sb",
					"t",
					"Phase16E xa-jit-sandbox future/with-arena",
				),
				xatExpectOkExact(
					[]any{comp, "--gc-size", "65536", "--jit-aln", sbLp, "--call", "p16e-jit-sb"},
					"t",
					"Phase16E xa-jit-sandbox future/with-arena GC64K",
				),
			},
		)
		if (!(esb == nil)) {
			return esb
		} else {
			hygSrc := alCat("(module M\n", "  (export main)\n", "  (def vec (a b) !io (print \"x\") a)\n", "  (def vec-ref (a b) !io (print \"y\") b)\n", "  (def main () (par-let ((x 1) (y 2)) (+ x y))))\n", "(import M :only (main))\n", "(def p16e-hyg-run () (main))\n")
			cgSrc := alCat(stringJoin(xatP16eMk180Defuns(0, 179, nil), "\n"), "\n")
			eh, _gh := xatP14CheckParity(
	comp,
	td,
	"p16e_hyg",
	hygSrc,
	"p16e-hyg-run",
	"3",
	true,
	"Phase16E-comp2-hygiene",
)
			if (!(eh == nil)) {
				return eh
			} else {
				cgLp := xatPathJoin(td, "p16e_180.aln")
				cgB1 := xatPathJoin(td, "p16e_180_o1_elf")
				cgB2 := xatPathJoin(td, "p16e_180_o2_elf")
				_wcg := writeFile(cgLp, cgSrc)
				ec := xatFirstErr(
					[]any{
						xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", cgLp, cgB1, "Phase16E-par-cg-180 -O1"),
						xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", cgLp, cgB2, "Phase16E-par-cg-180 -O2"),
						xatCheckLddStatic(cgB1, "Phase16E-par-cg-180 -O1 ELF64"),
						xatCheckLddStatic(cgB2, "Phase16E-par-cg-180 -O2 ELF64"),
						xatCallOk(cgB1, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O1 run"),
						xatCallOk(cgB2, "p16e-parcg-main", "(360 t t)", "Phase16E-par-cg-180 -O2 run"),
						xatCmdCallOk(
							cgB1,
							"--gc-size",
							"65536",
							"p16e-parcg-main",
							"(360 t t)",
							"Phase16E-par-cg-180 -O1 GC64K",
						),
						xatCmdCallOk(
							cgB2,
							"--gc-size",
							"65536",
							"p16e-parcg-main",
							"(360 t t)",
							"Phase16E-par-cg-180 -O2 GC64K",
						),
					},
				)
				if (!(ec == nil)) {
					return ec
				} else {
					return xatCheckCliRejectsLoop(
						cliBin,
						comp,
						td,
						append(xatP16eRejectCasesAt("-O1", "o1"), xatP16eRejectCasesAt("-O2", "o2")),
					)
				}
			}
		}
	}
}

// Phase 17: run explicit uniqueness (17A), `with-arena` (17B), pure-by-default/`!caps`/`!dyn` (17C), `recv-match` (17D), and pure concurrency (17E).
// !caps: (!io !fs !exec)
func xatRunPhase17(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	linkerBin := alGet(cfg, "linker")
	e := xatFirstErr(
		[]any{
			xatCheckP16a(cliBin, comp, td),
			xatCheckP16aXao(linkerBin, comp, td),
			xatCheckP17aXaoOvr(linkerBin, comp, td),
			xatCheckP17aXaoXif2(linkerBin, comp, td),
			xatCheckP17NeonLib(cfg, cliBin, comp, td),
			xatCheckP16b(comp, td),
			xatCheckO4r9Xao(cliBin, comp, linkerBin, td),
			xatCheckP16c(cliBin, comp, linkerBin, td),
			xatCheckP16d(cliBin, comp, td),
			xatCheckP16e(cliBin, comp, td),
		},
	)
	if (e == nil) {
		print(alCat("  [PASS] Phase 17 (", alStr(xatMsSince(t0)), " ms): ", "!unique(7 types+FBIP+10 rejects+xao+xao-stdlib-override/transitive-alias)+xao-iface-phase2(N-01/N-02)+lib(let-ok typed/result_io caps/result hijack)+with-arena(200-iter reset/GC64K-evac/depth64-65/wsym-intern/unwind/catch1709-1710/sandbox(mem/or10/ast))+", "pure-by-default/!caps/!dyn/xao2(pos+dyn+18 rejects)+recv-match(:when/after0-25/FIFO/ADT/--caps actors)+", "pure-conc(pmap-zc/pmap-vec/pfold/par-let/fut/avx2-par/par-cg)+xao-shape-preservation(module/macro/alias params+binders+fields, dotted ret; cli --xao-cache) OK"))
		return nil
	} else {
		return e
	}
}

// Return the Phase 18A generics fixture testing parameterized `(Option a)`, `(Result ok err)`, `(Box a)`, and nested generic `match`.
func xatP17aSrc() any {
	return stringJoin(
		[]any{
			"(data (Option a) (None) (Some (val a)))",
			"(data (Result ok err) (Ok (val ok)) (Err (msg err)))",
			"(struct (Box a) (val a))",
			"(def- p17-unwrap-opt-res ((x (Option (Result i64 str)))) -> i64",
			"  (match x",
			"    (None 0)",
			"    ((Some r) (match r ((Ok n) n) ((Err _e) -1)))))",
			"(def- p17-box-dbl ((b (Box f64))) -> (Box f64)",
			"  (box-with-val b (f64* (box-val b) (f64 2))))",
			"(def p17a-run ()",
			"  (let* ((o0 (None))",
			"         (o1 (Some (Ok 42)))",
			"         (o2 (Some (Err \"oops\")))",
			"         (b0 (make-box (f64 \"3.5\")))",
			"         (b1 (p17-box-dbl b0))",
			"         (b2 (make-box \"hi\")))",
			"    (list (p17-unwrap-opt-res o0)",
			"          (p17-unwrap-opt-res o1)",
			"          (p17-unwrap-opt-res o2)",
			"          (f64->int (box-val b0))",
			"          (f64->int (box-val b1))",
			"          (box-val b2))))",
		},
		"\n",
	)
}

// Phase 18A: verify generic `data`/`struct` parity and 5 static type-parameter/unification error rejections.
// !caps: (!io !fs !exec)
func xatCheckP17a(cliBin any, comp any, td any) any {
	ep, gc := xatP14CheckParity(
	comp,
	td,
	"p17a_gen",
	xatP17aSrc(),
	"p17a-run",
	"(0 42 -1 3 7 \"hi\")",
	true,
	"Phase17A-generics",
)
	if (!(ep == nil)) {
		return ep
	} else {
		return xatCheckCliRejectsLoop(
			cliBin,
			comp,
			td,
			[]any{
				[]any{
					"p17a_rej_arity",
					"(data (Option a) (None) (Some (val a)))\n(def f ((x (Option i64 str))) 1)\n",
					nil,
					[]any{"Type error", "expects 1 type argument"},
					"Phase17A-rej-arity",
				},
				[]any{
					"p17a_rej_unify",
					"(data (Option a) (None) (Some (val a)))\n(def f () -> (Option i64) (Some \"hi\"))\n",
					nil,
					[]any{"Type error", "expected"},
					"Phase17A-rej-unify",
				},
				[]any{
					"p17a_rej_duptp",
					"(data (Dup a a) (Mk (x a)))\n",
					nil,
					[]any{"Type error", "duplicate type parameter"},
					"Phase17A-rej-dup-tparam",
				},
				[]any{
					"p17a_rej_primtp",
					"(struct (Bad i64) (x i64))\n",
					nil,
					[]any{"Type error", "invalid type parameter"},
					"Phase17A-rej-prim-tparam",
				},
				[]any{
					"p17a_rej_unann_helper",
					"(data (Option a) (None) (Some (val a)))\n(def mk () (Some \"bad\"))\n(def take-o ((x (Option i64))) -> i64 1)\n(def main () (take-o (mk)))\n",
					nil,
					[]any{"Type error"},
					"Phase17A-rej-unann-helper",
				},
			},
		)
	}
}

// Check whether a usable `lean` binary is present on the host.
// !caps: !exec
func xatHasLeanP() any {
	return (!(alEqual(xatLeanPath(), "")))
}

// Phase 18B: verify inline parameter/return refinements at -O1/-O2/`--check-contracts` and (when Lean is installed) 8 `--verify` proof checks.
// !caps: (!io !fs !exec)
func xatCheckP17b(cliBin any, comp any, td any) any {
	lp := xatPathJoin(td, "p17b_ref.aln")
	bO1 := xatPathJoin(td, "p17b_o1_elf")
	bO2 := xatPathJoin(td, "p17b_o2_elf")
	bChk := xatPathJoin(td, "p17b_chk_elf")
	bChk1 := xatPathJoin(td, "p17b_chk1_elf")
	lpVok := xatPathJoin(td, "p17b_v_inline_ok.aln")
	lpVbadRet := xatPathJoin(td, "p17b_v_inline_bad.aln")
	lpVbadI32 := xatPathJoin(td, "p17b_v_bad_i32.aln")
	lpVbadU8f := xatPathJoin(td, "p17b_v_bad_u8f.aln")
	lpVbadBm := xatPathJoin(td, "p17b_v_bad_bm.aln")
	lpVbadParlet := xatPathJoin(td, "p17b_v_parlet.aln")
	lpVbadOrt := xatPathJoin(td, "p17b_v_ort.aln")
	lpVbadIo := xatPathJoin(td, "p17b_v_io_skip.aln")
	lpVbadJson2 := xatPathJoin(td, "p17b_v_json2.aln")
	src := stringJoin(
		[]any{
			"(struct p17pt (x i64))",
			"(def p17-safe-at ((v vec) (i i64 (and (>= i 0) (< i (vec-len v))))) -> (i64 (>= result 0))",
			"  (vec-ref v i))",
			"(def p17-clamp ((x i64 (>= x 0))) -> (i64 (>= result 10))",
			"  (if (< x 100) x 100))",
			"(def p17-mkpt ((x i64)) -> (p17pt (> (p17pt-x result) 0))",
			"  (make-p17pt x))",
			"(def p17-nonempty ((x i64)) -> (list (pairp result))",
			"  (if (> x 0) (list x) nil))",
			"(def p17-patch-u8 ((buf !u8-vec) (idx i64) (b i64)) -> i64",
			"  (requires (and (>= idx 0) (< idx (u8-vec-len buf)) (>= b 0) (<= b 255)))",
			"  (ensures (= result (u8-vec-len buf)))",
			"  (u8-vec-len (u8-vec-set buf idx b)))",
			"(def p17-bump-u ((v !i64-vec)) -> !i64-vec",
			"  (requires (> (i64-vec-len v) 0))",
			"  (ensures (= (i64-vec-ref result 0) (+ (i64-vec-ref v 0) 1)))",
			"  (i64-vec-set v 0 (+ (i64-vec-ref v 0) 1)))",
			"(def p17-bump-u-guard ((v !i64-vec)) -> !i64-vec",
			"  (ensures (or (<= (i64-vec-len v) 0) (= (i64-vec-ref result 0) (+ (i64-vec-ref v 0) 1))))",
			"  (if (<= (i64-vec-len v) 0) v (i64-vec-set v 0 (+ (i64-vec-ref v 0) 1))))",
			"(def p17-bump-u-buggy ((v !i64-vec)) -> !i64-vec",
			"  (requires (> (i64-vec-len v) 0))",
			"  (ensures (= (i64-vec-ref result 0) (+ (i64-vec-ref v 0) 1)))",
			"  (i64-vec-set v 0 (+ (i64-vec-ref v 0) 2)))",
			"(def p17b-ok () (list (p17-safe-at (vec 10 20 30) 1) (p17-clamp 25) (p17pt-x (p17-mkpt 9)) (p17-nonempty 4)))",
			"(def p17b-uniq-ok () (let* ((n (p17-patch-u8 (u8-vec-from-list '(10 20 30)) 1 99)) ((v1 !i64-vec) (p17-bump-u (i64-vec-make 4 10))) ((v2 !i64-vec) (p17-bump-u-guard (i64-vec-make 0 0))) ((v3 !i64-vec) (p17-bump-u-guard (i64-vec-make 2 20)))) (list n (i64-vec-ref v1 0) (i64-vec-len v2) (i64-vec-ref v3 0))))",
			"(def p17b-bad-param () (p17-safe-at (vec 10 20) 5))",
			"(def p17b-bad-ret () (p17-clamp 5))",
			"(def p17b-bad-mkpt () (p17-mkpt -1))",
			"(def p17b-bad-nonempty () (p17-nonempty 0))",
			"(def p17b-bad-uniq-ens () (i64-vec-ref (p17-bump-u-buggy (i64-vec-make 4 10)) 0))",
		},
		"\n",
	)
	lpBadv := xatPathJoin(td, "p17b_bad_verify.aln")
	_wbv := writeFile(lpBadv, "(def p17b-badv ((x i64)) -> i64 !io\n  (ensures (> result 0))\n  0)\n")
	writeFile(lp, src)
	writeFile(lpVok, "(def pos-inc ((x i64 (>= x 0))) -> (i64 (> result 0)) (+ x 1))\n")
	writeFile(lpVbadRet, "(def bad-inc ((x i64 (>= x 0))) -> (i64 (> result 100)) (+ x 1))\n")
	writeFile(
		lpVbadI32,
		"(def bad-i32 ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))\n",
	)
	writeFile(
		lpVbadU8f,
		"(def bad-u8f ((v u8-vec)) -> i64 (ensures (>= result -1)) (u8-vec-find v 1 999))\n",
	)
	writeFile(
		lpVbadBm,
		"(def bad-bm ((b bool) (x i64)) -> bool (ensures (= result nil)) (match b (t :when (> x 0) t) (nil :when (> x 0) nil)))\n",
	)
	writeFile(
		lpVbadParlet,
		"(def bad-parlet ((v i32-vec) (w i32-vec) (n i64)) -> i64 (requires (= (i32-vec-len v) n) (> n 0)) (ensures (= result 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))\n",
	)
	writeFile(
		lpVbadOrt,
		"(data OptR2 (NoneR2) (SomeR2 (v i64)))\n(def bad-ort ((x OptR2)) -> i64 (ensures (= result 1)) (match x ((or NoneR2 t) 1)))\n",
	)
	writeFile(lpVbadIo, "(def u-skip (x) (ensures (> result 0)) (+ x 1))\n")
	writeFile(
		lpVbadJson2,
		"(def ok-first ((x i64 (>= x 0))) -> (i64 (>= result 0)) x)\n(def bad-second ((x i64 (>= x 0))) -> (i64 (> result 0)) x)\n",
	)
	eb := xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "-O1", "--bin", bO1},
				[]any{"Built"},
				"Phase17B build -O1",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "-O2", "--bin", bO2},
				[]any{"Built"},
				"Phase17B build -O2",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "-O1", "--check-contracts", "--bin", bChk1},
				[]any{"Built"},
				"Phase17B build -O1 --check-contracts",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", lp, "-O2", "--check-contracts", "--bin", bChk},
				[]any{"Built"},
				"Phase17B build -O2 --check-contracts",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", lpBadv, "--verify"},
				[]any{"error"},
				"Phase17B --verify !io+ensures fail-closed",
			),
		},
	)
	if (!(eb == nil)) {
		return eb
	} else {
		eRt := xatFirstErr(
			[]any{
				xatCallOk(bO1, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O1"),
				xatCallOk(bO2, "p17b-ok", "(20 25 9 (4))", "Phase17B valid -O2"),
				xatCallOk(bChk, "p17b-ok", "(20 25 9 (4))", "Phase17B valid --check-contracts"),
				xatCallOk(bChk1, "p17b-uniq-ok", "(3 11 0 21)", "Phase17B unique+ensures -O1 --check-contracts"),
				xatCallOk(bChk, "p17b-uniq-ok", "(3 11 0 21)", "Phase17B unique+ensures -O2 --check-contracts"),
				xatExpectFailTokens(
					[]any{bChk1, "--call", "p17b-bad-uniq-ens"},
					[]any{"Contract violation", "ensures"},
					"Phase17B unique+ensures -O1 violation trap",
				),
				xatExpectFailTokens(
					[]any{bChk, "--call", "p17b-bad-uniq-ens"},
					[]any{"Contract violation", "ensures"},
					"Phase17B unique+ensures -O2 violation trap",
				),
				xatCallOk(bO2, "p17b-bad-ret", "5", "Phase17B unchecked bad-ret"),
				xatExpectFailTokens(
					[]any{bChk, "--call", "p17b-bad-param"},
					[]any{"Contract violation", "requires"},
					"Phase17B checked param trap",
				),
				xatExpectFailTokens(
					[]any{bChk, "--call", "p17b-bad-ret"},
					[]any{"Contract violation", "ensures"},
					"Phase17B checked ret trap",
				),
				xatExpectFailTokens(
					[]any{bChk, "--call", "p17b-bad-mkpt"},
					[]any{"Contract violation", "ensures"},
					"Phase17B checked struct ret trap",
				),
				xatExpectFailTokens(
					[]any{bChk, "--call", "p17b-bad-nonempty"},
					[]any{"Contract violation", "ensures"},
					"Phase17B checked list ret trap",
				),
				xatExpectFailTokens(
					[]any{bO1, "--call", "p17b-bad-param"},
					[]any{"Index out of bounds"},
					"Phase17B unchecked -O1 retains OOB",
				),
				xatExpectFailTokens(
					[]any{bO2, "--call", "p17b-bad-param"},
					[]any{"Index out of bounds"},
					"Phase17B unchecked -O2 retains OOB",
				),
			},
		)
		if (!(eRt == nil)) {
			return eRt
		} else if (!((!(alTruthy(xatLeanSkip("Phase17B --verify refinement checks (7)", td)))) &&
			(alTruthy(xatStatExists(xatPathJoin(xatDirname(cliBin), "alien-lean"))) ||
				alTruthy(xatStatExists("build/alien-lean"))))) {
			return nil
		} else {
			return xatFirstErr(
				[]any{
					xatExpectOkTokens(
						[]any{cliBin, "--verify", "--file", lpVok, "--json"},
						[]any{
							"\"ok\":true",
							"\"stage\":\"verify\"",
							"\"contracts\":1",
							"\"theorems\":1",
							"\"sorry\":0",
							"\"lean_exit\":0",
						},
						"Phase17B --verify inline-refinement ok",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadRet, "--json"},
						[]any{"\"ok\":false"},
						"Phase17B --verify broken inline-refinement fails",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadJson2, "--json"},
						[]any{"\"ok\":false", "error: unsolved goals"},
						"Phase17B --verify --json reports Lean error line after passing theorem",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadI32, "--json"},
						[]any{"\"ok\":false"},
						"Phase17B --verify OOB i32-vec-ref fails",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadU8f, "--json"},
						[]any{"\"ok\":false"},
						"Phase17B --verify invalid u8-vec-find start fails",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadBm, "--json"},
						[]any{"\"ok\":false"},
						"Phase17B --verify guarded non-exhaustive bool match fails",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadParlet, "--json"},
						[]any{"\"ok\":false"},
						"Phase17B --verify parallel let v/w fails",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadOrt, "--json"},
						[]any{"\"ok\":false"},
						"Phase17B --verify or-pattern t fails",
					),
					xatExpectFailStdoutTokens(
						[]any{cliBin, "--verify", "--file", lpVbadIo, "--json"},
						[]any{"\"ok\":false", "cannot extract contract"},
						"Phase17B --verify untyped ensures fail-closed",
					),
				},
			)
		}
	}
}

// Return the Phase 18C deep-`match` fixture (`:when` guards, `or`/`OR` patterns, nested ADTs, `recv-match` nested `or`, sentinel hygiene).
func xatP17cSrc() any {
	return stringJoin(
		[]any{
			"(data p17expr (Lit (v i64)) (Neg (e p17expr)) (Add (l p17expr) (r p17expr)))",
			"(data p17color P17Red P17Blue)",
			"(data p17lr (P17L (v i64)) (P17R (v i64)))",
			"(def- p17-nested-adt (p)",
			"  (match p",
			"    ((cons P17Red x) x)",
			"    (_ 0)))",
			"(def- p17-recv-or-nested () !actors",
			"  (let ((x 99))",
			"    (send (self) (cons 1 (P17R 77)))",
			"    (recv-match",
			"      ((cons 1 (or (P17L x) (P17R x))) x)",
			"      ((:after 100) -1))))",
			"(def- p17-f64-at-gc (v (fv f64-vec) (x f64)) -> f64",
			"  (progn (at v 0) (f64+ x (f64-vec-ref fv 0))))",
			"(def- p17-f64-at-loop ((n i64) v (fv f64-vec) (acc f64)) -> f64",
			"  (if (fx<= n 0) acc (p17-f64-at-loop (fx- n 1) v fv (p17-f64-at-gc v fv acc))))",
			"(def- p17-gmatch (x)",
			"  (match x",
			"    ((list a b) :when (> a b) (fx+ a b))",
			"    ((list a b) :when (fx= a 0) (fx* b 10))",
			"    ((or (list a b) (vec a b)) (fx- b a))",
			"    (_ -1)))",
			"(def- p17-or-upper (x)",
			"  (match x",
			"    ((OR 10 20) 1)",
			"    ((OR (list a b) (vec a b)) (fx+ a b))",
			"    (_ 0)))",
			"(def- p17-eval-e ((e p17expr)) -> i64",
			"  (match e",
			"    ((Lit v) :when (fx< v 0) (fx- 0 v))",
			"    ((Lit v) v)",
			"    ((Neg (Lit v)) :when (fx= v 0) 999)",
			"    ((Neg sub) (fx- 0 (p17-eval-e sub)))",
			"    ((Add (Lit a) (Lit b)) :when (fx= a b) (fx* a 10))",
			"    ((Add l r) (fx+ (p17-eval-e l) (p17-eval-e r)))))",
			"(def- p17-sentinel ((o p17lr)) -> i64",
			"  (match o",
			"    ((P17L v) :when (fx> v 0) (let ((__xm_else_sentinel 41)) (fx+ __xm_else_sentinel 1)))",
			"    ((P17L v) v)",
			"    ((P17R v) v)))",
			"(def p17c-run () !actors",
			"  (let ((f32v (f32-vec-make 2 (f64 \"1.5\")))",
			"        (f64v (f64-vec-from-list (list (f64 \"2.0\") (f64 \"2.0\")))))",
			"    (list (p17-gmatch '(5 2))",
			"          (p17-gmatch '(0 4))",
			"          (p17-gmatch '(2 9))",
			"          (p17-gmatch (vec 3 11))",
			"          (p17-gmatch 'other)",
			"          (p17-eval-e (Lit -7))",
			"          (p17-eval-e (Lit 7))",
			"          (p17-eval-e (Neg (Lit 0)))",
			"          (p17-eval-e (Neg (Lit 4)))",
			"          (p17-eval-e (Add (Lit 6) (Lit 6)))",
			"          (p17-eval-e (Add (Lit 3) (Neg (Lit 2))))",
			"          (p17-or-upper 20)",
			"          (p17-or-upper (vec 3 4))",
			"          (p17-nested-adt (cons (P17Blue) 42))",
			"          (p17-nested-adt (cons (P17Red) 42))",
			"          (p17-recv-or-nested)",
			"          (f64->int (p17-f64-at-loop 2500 f32v f64v (f64 \"0.0\")))",
			"          (p17-sentinel (P17L 5)))))",
		},
		"\n",
	)
}

// Return the Phase 18C hygiene fixture ensuring shadowed `eq`/`vec-ref`/`car` don't hijack `match` and discarded deep `equal` still traps.
func xatP17cHygieneSrc() any {
	return stringJoin(
		[]any{
			"(def match-hygiene (value)",
			"  (let ((eq (lambda (a b) nil)) (equal (lambda (a b) nil))",
			"        (vecp (lambda (v) nil)) (vec-len (lambda (v) 0))",
			"        (fx= (lambda (a b) nil)) (vec-ref (lambda (v i) 0))",
			"        (pairp (lambda (p) nil)) (car (lambda (p) 0)) (cdr (lambda (p) 0)))",
			"    (match value",
			"      ((vec 7 \"text\" (cons x y)) :when (not (eq 0 0)) (list x y))",
			"      (_ nil))))",
			"(struct match-field (label str))",
			"(def typed-match ((value match-field)) -> str",
			"  (let ((vec-ref (lambda (v i) 0)))",
			"    (match value ((match-field label) label))))",
			"(def nested-value (n acc)",
			"  (if (fx= n 0) acc (nested-value (fx- n 1) (cons acc nil))))",
			"(def discarded-equal (a b) (progn (equal a b) 1))",
			"(def check-semantics () !try",
			"  (let ((a (nested-value 513 nil)) (b (nested-value 513 nil)))",
			"    (list (match-hygiene (vec 7 \"text\" (cons 11 13)))",
			"          (typed-match (make-match-field \"field\"))",
			"          (match '__xa_b_eq ((quote __xa_b_eq) 'quoted) (_ nil))",
			"          (at (xa-try (lambda () (discarded-equal a b))) 0))))",
		},
		"\n",
	)
}

// Phase 18C: verify deep `match` and hygiene parity plus 8 static exhaustiveness, duplicate-arm, `:when`, `or`-var, and internal-alias rejects.
// !caps: (!io !fs !exec)
func xatCheckP17c(cliBin any, comp any, td any) any {
	ep := xatFirstErr(
		[]any{
			xatP14CheckParity(
				comp,
				td,
				"p17c_match",
				xatP17cSrc(),
				"p17c-run",
				"(7 40 7 8 -1 7 7 999 -4 60 1 1 7 0 42 77 5000 42)",
				true,
				"Phase17C-deep-match",
			),
			xatP14CheckParity(
				comp,
				td,
				"p17c_hygiene",
				xatP17cHygieneSrc(),
				"check-semantics",
				"((11 13) \"field\" quoted err)",
				nil,
				"Phase17C-match-hygiene-and-equality-trap",
			),
		},
	)
	if (!(ep == nil)) {
		return ep
	} else {
		return xatCheckCliRejectsLoop(
			cliBin,
			comp,
			td,
			[]any{
				[]any{
					"p17c_rej_nonexh",
					"(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) :when (> x 0) x) (MB 0)))\n",
					nil,
					[]any{"Non-exhaustive match", "missing variant"},
					"Phase17C-rej-nonexh-guarded",
				},
				[]any{
					"p17c_rej_dup",
					"(data m2 (MA (x i64)) (MB))\n(def f (v) (match v ((MA x) x) ((MA y) (+ y 1)) (MB 0)))\n",
					nil,
					[]any{"Match error", "duplicate pattern"},
					"Phase17C-rej-dup-arm",
				},
				[]any{
					"p17c_rej_nobody",
					"(def f (v) (match v (x :when (> x 0))))\n",
					nil,
					[]any{"Match error", "missing body after :when"},
					"Phase17C-rej-when-nobody",
				},
				[]any{
					"p17c_rej_orvars",
					"(def f (v) (match v ((or (list a b) (list a c)) a) (_ 0)))\n",
					nil,
					[]any{"Match error", "identical variables"},
					"Phase17C-rej-or-mismatched",
				},
				[]any{
					"p17c_rej_alias_local",
					"(def f (x) (let ((__xa_b_eq (lambda (a b) nil))) (match x (7 1) (_ 0))))\n",
					nil,
					[]any{"Forbidden internal compiler op", "__xa_b_eq"},
					"Phase17C-rej-alias-local",
				},
				[]any{
					"p17c_rej_alias_pattern",
					"(def f (x) (match x ((cons __xa_b_eq _) 1) (_ 0)))\n",
					nil,
					[]any{"Forbidden internal compiler op", "__xa_b_eq"},
					"Phase17C-rej-alias-pattern",
				},
				[]any{
					"p17c_rej_field_type",
					"(struct match-field (label str))\n(def f ((v match-field)) -> i64 (let ((vec-ref (lambda (p i) 0))) (match v ((match-field label) label))))\n",
					nil,
					[]any{"Type error", "return expected i64, got str"},
					"Phase17C-rej-field-type",
				},
				[]any{
					"p17c_rej_nested_t",
					"(data mwrap (Mk (b bool)))\n(def f ((w mwrap)) (match w ((Mk t) 1)))\n",
					nil,
					[]any{"Non-exhaustive match"},
					"Phase17C-rej-nested-t",
				},
			},
		)
	}
}

// Return the Phase 18D single-file `(module ...)` / `(import ...)` fixture testing `:only`, `:as`, private defs, and case-insensitive shadowing.
func xatP17dSingleSrc() any {
	return stringJoin(
		[]any{
			"(module m1",
			"  (export add1 Box make-box box-v val shad)",
			"  (struct Box (v i64))",
			"  (def- priv (x) (* x 100))",
			"  (def val () 999)",
			"  (def shad ((Val i64)) -> i64 Val)",
			"  (def add1 ((x i64)) -> i64 (+ x 1)))",
			"(module m2",
			"  (import m1 :only (add1 Box make-box box-v))",
			"  (export use-it)",
			"  (def use-it ((x i64)) -> i64 (box-v (make-box (add1 x)))))",
			"(import m1 :as a)",
			"(import m2)",
			"(def p17d-single-run () (list (a/add1 9) (use-it 40) (a/shad 7)))",
		},
		"\n",
	)
}

// Phase 18D: verify multi-file dotted modules (`util.math`), diamond imports, `--lib-dir`, `--auto-xao`, and concurrent overlapping content-addressed bundles.
// !caps: (!fs !exec)
func xatCheckP17dMultifile(cliBin any, comp any, linkerBin any, td any) any {
	proj := xatPathJoin(td, "p17d_proj")
	utild := xatPathJoin(proj, "util")
	libs := xatPathJoin(td, "p17d_libs")
	xaod := xatPathJoin(td, "p17d_xaod")
	mainP := xatPathJoin(proj, "main.aln")
	baseP := xatPathJoin(proj, "base.aln")
	xaoSingleP := xatPathJoin(xaod, "single_mod.aln")
	appBp := xatPathJoin(proj, "app_o2_elf")
	gate := xatPathJoin(td, "p17d_link_gate")
	wrapper := xatPathJoin(gate, "linker")
	exp := "(16 27 31 12 21)"
	expEdit := "(16 27 32 14 21)"
	sysMkdir(proj)
	sysMkdir(utild)
	sysMkdir(libs)
	sysMkdir(xaod)
	writeFile(
		xatPathJoin(utild, "math.aln"),
		stringJoin(
			[]any{
				"(module util.math",
				"  (export sq cube)",
				"  (def sq (x) (* x x))",
				"  (def- priv-scale (x) (* x 3))",
				"  (def cube (x) (* x (sq x))))",
			},
			"\n",
		),
	)
	writeFile(baseP, "(module base (export inc) (def inc (x) (+ x 1)))\n")
	writeFile(
		xatPathJoin(proj, "left.aln"),
		stringJoin(
			[]any{
				"(module left",
				"  (import base :as b)",
				"  (import util.math :only (sq))",
				"  (export lfn)",
				"  (def lfn (x) (+ (sq x) (b/inc x))))",
			},
			"\n",
		),
	)
	writeFile(
		xatPathJoin(proj, "right.aln"),
		stringJoin(
			[]any{
				"(module right",
				"  (import base :only (inc))",
				"  (export rfn)",
				"  (def rfn (x) (* 2 (inc x))))",
			},
			"\n",
		),
	)
	writeFile(
		xatPathJoin(libs, "ext.aln"),
		"(module ext (export triple) (def triple (x) (* x 3)))\n",
	)
	writeFile(
		mainP,
		stringJoin(
			[]any{
				"(import util.math :as m)",
				"(import left)",
				"(import right :as r)",
				"(import ext :only (triple))",
				"(def app-main () (list (m/sq 4) (m/cube 3) (lfn 5) (r/rfn 5) (triple 7)))",
			},
			"\n",
		),
	)
	writeFile(xaoSingleP, xatP17dSingleSrc())
	ep := xatFirstErr(
		[]any{
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					mainP,
					"--lib-dir",
					libs,
					"-O1",
					"--run",
					"app-main",
				},
				[]any{exp},
				"Phase17D multi-file -O1 --lib-dir",
			),
			xatExpectOkTokens(
				[]any{cliBin, "--compiler", comp, "--file", mainP, "--lib-dir", libs, "-O2", "--bin", appBp},
				[]any{"Built"},
				"Phase17D multi-file build -O2",
			),
			xatCallOk(appBp, "app-main", exp, "Phase17D multi-file -O2"),
			xatCmdCallOk(appBp, "--gc-size", "65536", "app-main", exp, "Phase17D multi-file -O2 GC64K"),
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--xao-linker",
					linkerBin,
					"--file",
					xaoSingleP,
					"--auto-xao",
					"--run",
					"p17d-single-run",
				},
				[]any{"(10 41 7)"},
				"Phase17D --auto-xao single cold",
			),
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--xao-linker",
					linkerBin,
					"--file",
					xaoSingleP,
					"--auto-xao",
					"--run",
					"p17d-single-run",
				},
				[]any{"(10 41 7)"},
				"Phase17D --auto-xao single warm",
			),
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--xao-linker",
					linkerBin,
					"--file",
					mainP,
					"--lib-dir",
					libs,
					"--auto-xao",
					"--run",
					"app-main",
				},
				[]any{exp},
				"Phase17D --auto-xao multi-file cold",
			),
			xatExpectOkTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--xao-linker",
					linkerBin,
					"--file",
					mainP,
					"--lib-dir",
					libs,
					"--auto-xao",
					"--run",
					"app-main",
				},
				[]any{exp},
				"Phase17D --auto-xao multi-file warm",
			),
		},
	)
	if (!(ep == nil)) {
		return ep
	} else if (!(alTruthy(xatStatExists(xatPathJoin(xaod, ".alien_xao_cache"))))) {
		return "Phase17D --auto-xao did not create .alien_xao_cache"
	} else if (!(alTruthy(xatStatExists(xatPathJoin(proj, ".alien_xao_cache"))))) {
		return "Phase17D --auto-xao did not create proj/.alien_xao_cache"
	} else {
		sysMkdir(gate)
		writeFile(
			wrapper,
			stringJoin(
				[]any{
					"#!/bin/sh",
					"set -eu",
					"touch \"$P17D_GATE/ready\"",
					"while [ ! -f \"$P17D_GATE/release\" ]; do sleep 0.05; done",
					"exec \"$P17D_LINKER\" \"$@\"",
				},
				"\n",
			),
		)
		return alOr(
			xatExpectOkExact(
				[]any{
					"/bin/sh",
					"-c",
					stringJoin(
						[]any{
							"set -eu",
							"P17D_GATE=$1 P17D_LINKER=$2; export P17D_GATE P17D_LINKER",
							"base=$3 old_expected=$4 new_expected=$5; shift 5",
							"chmod 700 \"$P17D_GATE/linker\"",
							"\"$@\" --xao-linker \"$P17D_GATE/linker\" --bin \"$P17D_GATE/old\" > \"$P17D_GATE/old.log\" 2>&1 &",
							"old_pid=$!",
							"trap 'touch \"$P17D_GATE/release\"; wait \"$old_pid\" || :' EXIT",
							"n=0; until [ -f \"$P17D_GATE/ready\" ]; do",
							"  if ! kill -0 \"$old_pid\" 2>/dev/null || [ \"$n\" -ge 600 ]; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi",
							"  n=$((n + 1)); sleep 0.05",
							"done",
							"printf '%s\\n' '(module base (export inc) (def inc (x) (+ x 2)))' > \"$base\"",
							"\"$@\" --xao-linker \"$P17D_LINKER\" --bin \"$P17D_GATE/new\" >&2",
							"test \"$(\"$P17D_GATE/new\" --call app-main)\" = \"$new_expected\"",
							"touch \"$P17D_GATE/release\"",
							"if ! wait \"$old_pid\"; then cat \"$P17D_GATE/old.log\" >&2; exit 1; fi",
							"trap - EXIT",
							"test \"$(\"$P17D_GATE/old\" --call app-main)\" = \"$old_expected\"",
							"echo ok",
						},
						"\n",
					),
					"_",
					gate,
					linkerBin,
					baseP,
					exp,
					expEdit,
					cliBin,
					"--compiler",
					comp,
					"--file",
					mainP,
					"--lib-dir",
					libs,
					"--auto-xao",
				},
				"ok",
				"Phase17D overlapping --auto-xao builds each run their own revision",
			),
			func() any {
				return xatExpectOkExact(
					[]any{
						"/bin/sh",
						"-c",
						"set -eu; set -- \"$1\"/_bundle_*.aln; test \"$#\" = 2; for f do sum=$(/usr/bin/sha256sum < \"$f\"); test \"${f##*/}\" = \"_bundle_${sum%% *}.aln\"; done; echo ok",
						"_",
						xatPathJoin(proj, ".alien_xao_cache"),
					},
					"ok",
					"Phase17D both content-addressed bundles match their filenames",
				)
			},
		)
	}
}

// Phase 18D: verify 17 module security/isolation rejects (path traversal, symlinks, cycles, private access, `.lisp` extension, `--auto-xao` flag conflicts).
// !caps: (!fs !exec)
func xatCheckP17dRejects(cliBin any, comp any, td any) any {
	d := xatPathJoin(td, "p17d_rej")
	pkgd := xatPathJoin(d, "realpkg")
	rlibs := xatPathJoin(d, "real_libs")
	rentry := xatPathJoin(d, "real_entry")
	_m1 := sysMkdir(d)
	_m2 := sysMkdir(pkgd)
	_m3 := sysMkdir(rlibs)
	_m4 := sysMkdir(rentry)
	_r1 := writeFile(xatPathJoin(d, "realmod.aln"), "(module symmod (export f) (def f () 1))\n")
	_r2 := writeFile(xatPathJoin(pkgd, "sub.aln"), "(module sympkg.sub (export g) (def g () 2))\n")
	_r3 := writeFile(xatPathJoin(d, "ca.aln"), "(module ca (import cb) (export fa) (def fa () (fb)))\n")
	_r4 := writeFile(xatPathJoin(d, "cb.aln"), "(module cb (import ca) (export fb) (def fb () (fa)))\n")
	_r5 := writeFile(
		xatPathJoin(d, "privm.aln"),
		"(module privm (export pubf) (def- privf () 7) (def pubf () (privf)))\n",
	)
	_r6 := writeFile(xatPathJoin(d, "ma.aln"), "(module ma (export clash) (def clash () 1))\n")
	_r7 := writeFile(xatPathJoin(d, "mb.aln"), "(module mb (export clash) (def clash () 2))\n")
	_r8 := writeFile(
		xatPathJoin(rlibs, "ext.aln"),
		"(module ext (export triple) (def triple (x) (* x 3)))\n",
	)
	_r9 := writeFile(xatPathJoin(rentry, "locm.aln"), "(module locm (export lf) (def lf () 1))\n")
	_r10 := writeFile(xatPathJoin(rentry, "main.aln"), "(import locm)\n(def main () (lf))\n")
	_s1 := sysExec([]any{"/bin/ln", "-s", "realmod.aln", xatPathJoin(d, "symmod.aln")}, "")
	_s2 := sysExec([]any{"/bin/ln", "-s", "realpkg", xatPathJoin(d, "sympkg")}, "")
	_s3 := sysExec([]any{"/bin/ln", "-s", "real_libs", xatPathJoin(d, "sym_libs")}, "")
	_s4 := sysExec([]any{"/bin/ln", "-s", "real_entry", xatPathJoin(d, "sym_entry")}, "")
	_e1 := writeFile(xatPathJoin(d, "bad_trav.aln"), "(import ../etc/passwd)\n(def f () 1)\n")
	_e2 := writeFile(xatPathJoin(d, "bad_abs.aln"), "(import /etc/passwd)\n(def f () 1)\n")
	_e3 := writeFile(xatPathJoin(d, "bad_symf.aln"), "(import symmod)\n(def main () (f))\n")
	_e4 := writeFile(xatPathJoin(d, "bad_symd.aln"), "(import sympkg.sub)\n(def main () (g))\n")
	_e5 := writeFile(xatPathJoin(d, "bad_cyc.aln"), "(import ca)\n(def main () (fa))\n")
	_e6 := writeFile(xatPathJoin(d, "bad_unexp.aln"), "(import privm :as p)\n(def main () (p/privf))\n")
	_e7 := writeFile(xatPathJoin(d, "bad_ambig.aln"), "(import ma)\n(import mb)\n(def main () (clash))\n")
	_e8 := writeFile(
		xatPathJoin(d, "bad_macro_priv.aln"),
		"(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(defmacro steal () '(pm/priv))\n(def main () (steal))\n",
	)
	_e9 := writeFile(
		xatPathJoin(d, "bad_direct_priv.aln"),
		"(module pm (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (pm/priv))\n",
	)
	_e10 := writeFile(xatPathJoin(d, "bad_nested_imp.aln"), "(def main () (import ma) 1)\n")
	_e11 := writeFile(
		xatPathJoin(d, "ok_symlib_entry.aln"),
		"(import ext :only (triple))\n(def main () (triple 1))\n",
	)
	_e12 := writeFile(
		xatPathJoin(d, "bad_veclit_priv.aln"),
		"(module pmv (export pub) (def priv () 7) (def pub () (priv)))\n(def main () (at #(pmv/priv) 0))\n",
	)
	_e13 := writeFile(
		xatPathJoin(d, "bad_9seg_mod.aln"),
		"(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))\n(def main () 0)\n",
	)
	_e14a := writeFile(xatPathJoin(d, "legacy_mod.lisp"), "(module legacy_mod (export lf) (def lf () 1))\n")
	_e14b := writeFile(xatPathJoin(d, "bad_legacy_ext.aln"), "(import legacy_mod)\n(def main () (lf))\n")
	badOut := xatPathJoin(d, "bad_out")
	return xatFirstErr(
		[]any{
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_trav.aln"), "--bin", badOut},
				[]any{"Security error", "invalid module name"},
				"Phase17D-rej-traversal",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_abs.aln"), "--bin", badOut},
				[]any{"Security error", "invalid module name"},
				"Phase17D-rej-abspath",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_symf.aln"), "--bin", badOut},
				[]any{"Security error", "symlink"},
				"Phase17D-rej-symlink-file",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_symd.aln"), "--bin", badOut},
				[]any{"Security error", "symlink"},
				"Phase17D-rej-symlink-dir",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_cyc.aln"), "--bin", badOut},
				[]any{"Module error", "circular import"},
				"Phase17D-rej-cycle",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_unexp.aln"), "--bin", badOut},
				[]any{"Module error", "not exported"},
				"Phase17D-rej-unexported",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_ambig.aln"), "--bin", badOut},
				[]any{"Module error", "ambiguous unqualified import"},
				"Phase17D-rej-ambiguous",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(d, "bad_macro_priv.aln"),
					"--bin",
					badOut,
				},
				[]any{"Module error"},
				"Phase17D-rej-macro-priv",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(d, "bad_direct_priv.aln"),
					"--bin",
					badOut,
				},
				[]any{"Module error"},
				"Phase17D-rej-direct-priv",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(d, "bad_nested_imp.aln"),
					"--bin",
					badOut,
				},
				[]any{"Module error"},
				"Phase17D-rej-nested-import",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(d, "bad_veclit_priv.aln"),
					"--bin",
					badOut,
				},
				[]any{"Module error"},
				"Phase17D-rej-veclit-priv",
			),
			xatExpectFailTokens(
				[]any{cliBin, "--compiler", comp, "--file", xatPathJoin(d, "bad_9seg_mod.aln"), "--bin", badOut},
				[]any{"Module error"},
				"Phase17D-rej-9seg-mod",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(d, "bad_legacy_ext.aln"),
					"--bin",
					badOut,
				},
				[]any{"Module error", "not found"},
				"Phase17D-rej-legacy-lisp-ext",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(d, "ok_symlib_entry.aln"),
					"--lib-dir",
					xatPathJoin(d, "sym_libs"),
					"--bin",
					badOut,
				},
				[]any{"Security error", "symlink"},
				"Phase17D-rej-symlink-libdir",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(xatPathJoin(d, "sym_entry"), "main.aln"),
					"--bin",
					badOut,
				},
				[]any{"Security error", "symlink"},
				"Phase17D-rej-symlink-entrydir",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(rentry, "main.aln"),
					"--auto-xao",
					"-O2",
					"--bin",
					badOut,
				},
				[]any{"does not support -O2"},
				"Phase17D-rej-autoxao-o2",
			),
			xatExpectFailTokens(
				[]any{
					cliBin,
					"--compiler",
					comp,
					"--file",
					xatPathJoin(rentry, "main.aln"),
					"--auto-xao",
					"--trace",
					"*",
					"--bin",
					badOut,
				},
				[]any{"does not support --trace"},
				"Phase17D-rej-autoxao-trace",
			),
		},
	)
}

// Return the Phase 18F frontend fixture exercising builtin `parse-lisp` (AOT/JIT/sandbox fuel/mem/AST bounds), dup-param/case/let, and stdlib redef.
func xatFeSrc() any {
	return stringJoin(
		[]any{
			"(def fe-mk (n acc) (if (<= n 0) acc (fe-mk (- n 1) (cat acc \"(a b c) \"))))",
			"(def fe-nest (n acc) (if (<= n 0) acc (fe-nest (- n 1) (cat \"(\" (cat acc \")\")))))",
			"(def fe-ok () (let* ((a 1) (a (+ a 1))) (case a (1 'one) ((2 3) 'two) (else 'other))))",
			"(def fe-parse-run () !try",
			"  (list",
			"    (parse-lisp \"(1 2)\")",
			"    (parse-lisp \"; c\\n x 'y ''z -5 NIL T Foo\")",
			"    (parse-lisp \"(1 . 2) #(1 #(3) a) '() ()\")",
			"    (parse-lisp \"\")",
			"    (parse-lisp \"(a \\\"s\\\\n\\\" 'b)\")",
			"    (format-sexp (parse-lisp \"(a (b \\\"c\\\") 'd #(1 2))\"))",
			"    (equal (format-sexp (parse-lisp \"(def f (x) (+ x 1)) 'q #(1 2)\")) \"((def f (x) (+ x 1)) 'q #(1 2))\")",
			"    (xa-try (lambda () (parse-lisp \")\")))",
			"    (xa-try (lambda () (parse-lisp \"(1 2\")))",
			"    (xa-try (lambda () (parse-lisp \"'\")))",
			"    (xa-try (lambda () (parse-lisp \"(a ')\")))",
			"    (xa-try (lambda () (parse-lisp \"\\\"abc\")))",
			"    (xa-try (lambda () (parse-lisp \"#(1 . 2)\")))",
			"    (fe-ok)))",
			"(def fe-sandbox-run () !jit",
			"  (list",
			"    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \"(def g (x) (+ x 1))\") \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list \")\") \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 1048576 3000)",
			"    (xa-jit-sandbox '((def f (s) (parse-lisp s))) \"f\" (list (cat \";\" (fe-mk 500 \"\"))) \"none\" 1048576 1000)",
			"    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 4096 10000000)",
			"    (xa-jit-sandbox '((def f (s) (len (parse-lisp s)))) \"f\" (list (fe-mk 2000 \"\")) \"none\" 8000000 10000000)",
			"    (let ((forms (parse-lisp \"(def g (x) (+ x 1))\"))) (xa-jit-sandbox forms \"g\" (list 41) \"none\" 1048576 100000))",
			"    (xa-jit-sandbox (parse-lisp (cat \"(def g (x) \" (cat (fe-nest 300 \"x\") \")\"))) \"g\" (list 41) \"none\" 1048576 100000)",
			"    (xa-jit-sandbox-isolated '((def f (s) (parse-lisp s))) \"f\" (list \"(1 2 #(3))\") \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def f (x x) x)) \"f\" (list 1 2) \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def f (x) (case x (1 2) (1 3) (else 0)))) \"f\" (list 1) \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def f (x) (let ((a 1) (a x)) a))) \"f\" (list 1) \"none\" 1048576 100000)",
			"    (xa-jit-sandbox '((def xa-std-parse-lisp (s) 1) (def f () 5)) \"f\" nil \"none\" 1048576 100000)))",
		},
		"\n",
	)
}

// Return expected output for `fe-parse-run` covering valid syntax and 6 malformed parse error diagnostics.
func xatFeParseExp() any {
	return "(((1 2)) (x 'y ''z -5 nil t foo) ((1 . 2) #(1 #(3) a) 'nil nil) nil ((a \"s\\n\" 'b)) \"((a (b \\\"c\\\") 'd #(1 2)))\" t #(err \"Unexpected ')'\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Unclosed '(' or '#(' or dangling quote\") #(err \"Dangling quote before ')'\") #(err \"Unterminated string literal\") #(err \"Dotted pair syntax not allowed inside vector literal\") two)"
}

// Return expected output for `fe-sandbox-run` covering sandbox `parse-lisp`, limits, duplicates, and stdlib redefinition blocks.
func xatFeSandboxExp() any {
	return "(#(ok ((def g (x) (+ x 1)))) #(err \"Unexpected ')'\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox fuel limit exceeded\") #(err \"Sandbox memory limit exceeded\") #(ok 2000) #(ok 42) #(err \"Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)\") #(ok ((1 2 #(3)))) #(err \"Duplicate parameter x in f\") #(err \"Duplicate case key 1\") #(err \"Duplicate binding a in let\") #(err \"Sandbox forbids redefining stdlib/internal functions\"))"
}

// Return 18 compile-time rejection cases for reserved `xa-std-*` redefinitions and duplicate parameters, `case` keys, and `let` bindings.
func xatFeRejectCases() any {
	return []any{
		[]any{
			"fe_rej_stdredef",
			"(def xa-std-parse-lisp () 1)\n(def t () 5)\n",
			nil,
			[]any{"Reserved internal name", "xa-std-parse-lisp"},
			"Phase18F-rej-stdlib-hook-redef",
		},
		[]any{
			"fe_rej_stdpartial",
			"(def xa-std-fmt-loop (a b c d e) 1)\n(def t () 5)\n",
			[]any{"-O2"},
			[]any{"Reserved internal name", "xa-std-fmt-loop"},
			"Phase18F-rej-stdlib-partial-redef",
		},
		[]any{
			"fe_rej_stdother",
			"(def xa-std-zzz-new () 1)\n(def t () 5)\n",
			nil,
			[]any{"Reserved internal name", "xa-std-zzz-new"},
			"Phase18F-rej-stdlib-prefix",
		},
		[]any{
			"fe_rej_dupparam",
			"(def f (x x) x)\n(def t () (f 1 2))\n",
			nil,
			[]any{"Duplicate parameter x in f"},
			"Phase18F-rej-dup-param",
		},
		[]any{
			"fe_rej_dupparam_ci",
			"(def f (a b A) a)\n",
			nil,
			[]any{"Duplicate parameter a in f"},
			"Phase18F-rej-dup-param-case",
		},
		[]any{
			"fe_rej_duptyped",
			"(def f ((x i64) (x i64)) x)\n",
			nil,
			[]any{"Duplicate parameter x in f"},
			"Phase18F-rej-dup-typed-param",
		},
		[]any{
			"fe_rej_dupdefm",
			"(def- g (a b a) a)\n(def f () (g 1 2 3))\n",
			nil,
			[]any{"Duplicate parameter a in g"},
			"Phase18F-rej-dup-def-minus",
		},
		[]any{
			"fe_rej_duplam",
			"(def f () ((lambda (y z y) y) 1 2 3))\n",
			nil,
			[]any{"Duplicate parameter y in lambda"},
			"Phase18F-rej-dup-lambda",
		},
		[]any{
			"fe_rej_dupbind",
			"(def f () (bind (a b a) (values 1 2 3) a))\n",
			nil,
			[]any{"Duplicate variable a in bind"},
			"Phase18F-rej-dup-bind",
		},
		[]any{
			"fe_rej_dupmvlet",
			"(def f () (mv-let (a a) (values 1 2) a))\n",
			nil,
			[]any{"Duplicate variable a in mv-let"},
			"Phase18F-rej-dup-mvlet",
		},
		[]any{
			"fe_rej_dupcase",
			"(def f (x) (case x (1 (quote a)) (1 (quote b)) (else 0)))\n",
			nil,
			[]any{"Duplicate case key 1"},
			"Phase18F-rej-dup-case-num",
		},
		[]any{
			"fe_rej_dupcase_l",
			"(def f (x) (case x ((1 2) 7) ((3 2) 8) (else 0)))\n",
			[]any{"-O2"},
			[]any{"Duplicate case key 2"},
			"Phase18F-rej-dup-case-keylist",
		},
		[]any{
			"fe_rej_dupcase_d",
			"(def f (x) (case x (1 1) (2 2) (3 3) (4 4) (5 5) (6 6) (7 7) (8 8) (3 9) (else 0)))\n",
			nil,
			[]any{"Duplicate case key 3"},
			"Phase18F-rej-dup-case-jumptable",
		},
		[]any{
			"fe_rej_dupcase_y",
			"(def f (x) (case x (aa 1) (bb 2) (AA 3) (else 0)))\n",
			nil,
			[]any{"Duplicate case key aa"},
			"Phase18F-rej-dup-case-symbol",
		},
		[]any{
			"fe_rej_dupcase_s",
			"(def f (x) (case x (\"k\" 1) (\"j\" 2) (\"k\" 3) (else 0)))\n",
			nil,
			[]any{"Duplicate case key k"},
			"Phase18F-rej-dup-case-string",
		},
		[]any{
			"fe_rej_dupcase_h",
			"(def f (x) (case x (1 1) (1000000 2) (5000000000 3) (1000000 4) (else 0)))\n",
			nil,
			[]any{"Duplicate case key 1000000"},
			"Phase18F-rej-dup-case-sparse",
		},
		[]any{
			"fe_rej_duplet",
			"(def f () (let ((a 1) (b 2) (a 3)) a))\n",
			nil,
			[]any{"Duplicate binding a in let"},
			"Phase18F-rej-dup-let",
		},
		[]any{
			"fe_rej_duplet_t",
			"(def f () (let (((a i64) 1) (a 2)) a))\n",
			nil,
			[]any{"Duplicate binding a in let"},
			"Phase18F-rej-dup-let-typed",
		},
	}
}

// Return one of 3 duplicate-param/case/let fixtures used to verify `--jit-aln` rejection parity.
func xatFeJitRejectSrc(n any) any {
	if alEqual(n, 1) {
		return "(def fe-bad-param (x x) x)\n"
	} else if alEqual(n, 2) {
		return "(def fe-bad-case (x) (case x (1 2) (1 3) (else 0)))\n"
	} else {
		return "(def fe-bad-let () (let ((a 1) (a 2)) a))\n"
	}
}

// Phase 18F: verify `parse-lisp` and duplicate/reserved-name rejections across AOT, JIT, sandbox, GC64K, CLI, and `--eval-fast`.
// !caps: (!io !fs !exec)
func xatCheckFrontendFixes(cliBin any, comp any, td any) any {
	lp := xatPathJoin(td, "fe_front.aln")
	jp1 := xatPathJoin(td, "fe_jitrej1.aln")
	jp2 := xatPathJoin(td, "fe_jitrej2.aln")
	jp3 := xatPathJoin(td, "fe_jitrej3.aln")
	pe := xatFeParseExp()
	se := xatFeSandboxExp()
	ep, gc := xatP14CheckParity(
	comp,
	td,
	"fe_front",
	xatFeSrc(),
	"fe-parse-run",
	pe,
	nil,
	"Phase18F-parse-lisp-AOT",
)
	if (!(ep == nil)) {
		return ep
	} else {
		_w := []any{
			writeFile(jp1, xatFeJitRejectSrc(1)),
			writeFile(jp2, xatFeJitRejectSrc(2)),
			writeFile(jp3, xatFeJitRejectSrc(3)),
		}
		return xatFirstErr(
			[]any{
				xatCmdCallOk(comp, "--jit-aln", lp, "fe-parse-run", pe, "Phase18F parse-lisp JIT"),
				xatExpectOkExact(
					[]any{comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "fe-parse-run"},
					pe,
					"Phase18F parse-lisp JIT GC64K",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"fe-sandbox-run",
					se,
					"Phase18F sandbox parse-lisp+dup+std-redef",
				),
				xatExpectOkExact(
					[]any{comp, "--gc-size", "65536", "--jit-aln", lp, "--call", "fe-sandbox-run"},
					se,
					"Phase18F sandbox GC64K",
				),
				xatExpectFailTokens(
					[]any{comp, "--jit-aln", jp1, "--call", "fe-bad-param"},
					[]any{"Duplicate parameter x in fe-bad-param"},
					"Phase18F JIT rej dup param",
				),
				xatExpectFailTokens(
					[]any{comp, "--jit-aln", jp2, "--call", "fe-bad-case"},
					[]any{"Duplicate case key 1"},
					"Phase18F JIT rej dup case",
				),
				xatExpectFailTokens(
					[]any{comp, "--jit-aln", jp3, "--call", "fe-bad-let"},
					[]any{"Duplicate binding a in let"},
					"Phase18F JIT rej dup let",
				),
				xatCheckCliRejectsLoop(cliBin, comp, td, xatFeRejectCases()),
				xatCheckFrontendEvalfast(cliBin, comp, td),
			},
		)
	}
}

// Verify the warm compile daemon's `--eval-fast` enforces duplicate checks and exposes `parse-lisp` cleanly.
// !caps: (!fs !exec)
func xatCheckFrontendEvalfast(cliBin any, comp any, td any) any {
	ddir := xatPathJoin(td, "fe_daemon")
	_mk := sysMkdir(ddir)
	eStart := xatExpectOkTokens(
		[]any{cliBin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"},
		[]any{"\"ok\":true"},
		"Phase18F daemon-start",
	)
	if (!(eStart == nil)) {
		return eStart
	} else {
		eBody := xatFirstErr(
			[]any{
				xatExpectFailStdoutTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f (x x) x)",
						"--run",
						"f",
						"--args",
						"(1 2)",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":false", "Duplicate parameter x in f"},
					"Phase18F --eval-fast dup param",
				),
				xatExpectFailStdoutTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f (x) (case x (1 2) (1 3) (else 0)))",
						"--run",
						"f",
						"--args",
						"(1)",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":false", "Duplicate case key 1"},
					"Phase18F --eval-fast dup case",
				),
				xatExpectOkTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f (x) (parse-lisp x))",
						"--run",
						"f",
						"--args",
						"(\"(a #(1 2))\")",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":true", "((a #(1 2)))"},
					"Phase18F --eval-fast parse-lisp",
				),
				xatExpectFailStdoutTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f (x) (parse-lisp x))",
						"--run",
						"f",
						"--args",
						"(\")\")",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":false", "Unexpected"},
					"Phase18F --eval-fast parse-lisp malformed",
				),
			},
		)
		eStop := xatExpectOkTokens(
			[]any{cliBin, "--daemon-stop", "--daemon-dir", ddir, "--json"},
			[]any{"\"ok\":true"},
			"Phase18F daemon-stop",
		)
		if (!(eBody == nil)) {
			return eBody
		} else {
			return eStop
		}
	}
}

// Compiles each negative contract-type fixture both with and without `--check-contracts` at `-O1` and `-O2`.
// !caps: (!io !fs !exec)
func xatCheckUniqueContractTypesLoop(cli any, comp any, td any, cases any) any {
	if (cases == nil) {
		return nil
	} else {
		c := alHead(cases)
		nm := nth(0, c)
		src := nth(1, c)
		tok := nth(2, c)
		lp := xatPathJoin(td, alCat("n4_ct_", nm, ".aln"))
		bp := xatPathJoin(td, alCat("n4_ct_", nm, "_bin"))
		_w := writeFile(lp, src)
		err := xatFirstErr(
			[]any{
				xatExpectFailTokens(
					[]any{cli, "--compiler", comp, "--file", lp, "-O1", "--bin", bp},
					[]any{"Type error", tok},
					alCat("Phase18B contract type ", nm, " -O1"),
				),
				xatExpectFailTokens(
					[]any{cli, "--compiler", comp, "--file", lp, "-O1", "--check-contracts", "--bin", bp},
					[]any{"Type error", tok},
					alCat("Phase18B contract type ", nm, " -O1 --check-contracts"),
				),
				xatExpectFailTokens(
					[]any{cli, "--compiler", comp, "--file", lp, "-O2", "--check-contracts", "--bin", bp},
					[]any{"Type error", tok},
					alCat("Phase18B contract type ", nm, " -O2 --check-contracts"),
				),
			},
		)
		if (!(err == nil)) {
			return err
		} else {
			return xatCheckUniqueContractTypesLoop(cli, comp, td, alTail(cases))
		}
	}
}

// Verifies `--check-contracts` preserves parameterized `(!vec T)`/`(!map K V)` and gradual `!T` static types.
// !caps: (!io !fs !exec)
func xatCheckUniqueContractTypes(cfg any, td any) any {
	cli := alGet(cfg, "cli")
	comp := alGet(cfg, "compiler")
	cases := []any{
		[]any{
			"bad_map",
			"(def bad-map ((m (!map str i64))) -> (!map str i64) (ensures (= (map-get m \"a\") 10)) (map-put m 123 \"wrong\"))\n(def main () (bad-map (map-put (make-map) \"a\" 10)))\n",
			"expected str, got i64",
		},
		[]any{
			"bad_vec",
			"(def bad-vec ((v (!vec i64))) -> (!vec i64) (requires (> (vec-len v) 0)) (ensures (> (vec-len v) 0)) (vec-set v 0 \"not-an-int\"))\n(def main () (bad-vec (vec 1 2)))\n",
			"expected i64, got str",
		},
		[]any{
			"bad_f64_box",
			"(def bad-f64-box ((v (!vec f64))) -> (!vec f64) (requires (> (vec-len v) 0)) (ensures (> (vec-len v) 0)) (vec-set v 0 \"not-a-float\"))\n(def main () (+ (vec-ref (bad-f64-box (vec 1.5 2.5)) 0) 1.0))\n",
			"expected f64, got str",
		},
		[]any{
			"bad_read",
			"(def needs-str ((s str)) -> i64 (len s))\n(def bad-read ((v (!vec i64))) -> (!vec i64) (requires (> (vec-len v) 0)) (ensures (> (vec-len v) 0)) (let ((_ (needs-str (vec-ref v 0)))) (vec-set v 0 1)))\n(def main () (bad-read (vec 1 2)))\n",
			"expected str, got i64",
		},
		[]any{
			"bad_poly_ret",
			"(def (first-elem a) ((v (vec a))) -> a (vec-ref v 0))\n(def bad-poly-ret ((v (!vec i64))) -> str (requires (> (vec-len v) 0)) (ensures (> (vec-len v) 0)) (first-elem (vec-set v 0 1)))\n(def main () (bad-poly-ret (vec 1 2)))\n",
			"expected str, got i64",
		},
		[]any{
			"bad_gradual",
			"(def bad-gradual ((v !i64-vec)) -> !i64-vec (requires (> (i64-vec-len v) 0)) (ensures (> (i64-vec-len v) 0)) (let ((_ (f64-vec-len v))) (i64-vec-set v 0 1)))\n(def main () (bad-gradual (i64-vec-make 1 1)))\n",
			"expected f64-vec, got i64-vec",
		},
	}
	return xatCheckUniqueContractTypesLoop(cli, comp, td, cases)
}

// Run each pre-state regression with runtime checks and assert both value and failure precedence.
// !caps: (!io !fs !exec)
func xatCheckUniqueContractOrder(cfg any, td any, modes any) any {
	if (modes == nil) {
		return nil
	} else {
		mode := alHead(modes)
		flags := alTail(mode)
		cli := alGet(cfg, "cli")
		comp := alGet(cfg, "compiler")
		srcDir := alGet(cfg, "dir")
		lp := xatPathJoin(
			func() any { if alEqual(srcDir, "src") { return "." }; return xatDirname(srcDir) }(),
			"tests/n4_unique_contract_order.aln",
		)
		bp := xatPathJoin(td, alCat("n4_contract_", alHead(mode)))
		label := alCat("Phase18B unique contract order ", alHead(mode))
		buildErr := xatExpectOkTokens(
			append([]any{cli, "--compiler", comp, "--file", lp, "--check-contracts", "--bin", bp}, flags),
			[]any{"Built"},
			alCat(label, " build"),
		)
		if (!(buildErr == nil)) {
			return buildErr
		} else {
			okErr := xatExpectOkExact(
				[]any{bp, "--call", "main"},
				"(#(err \"empty input\") 7 11 0 11 7 8 5 99 21)",
				label,
			)
			badErr := xatExpectFailTokens(
				[]any{bp, "--call", "bad"},
				[]any{"Contract violation: ensures in check-first"},
				label,
			)
			return alOr(
				okErr,
				func() any {
					return alOr(badErr, func() any { return xatCheckUniqueContractOrder(cfg, td, alTail(modes)) })
				},
			)
		}
	}
}

// Phase 18: run generics (18A), inline refinements (18B), deep `match` (18C), modules/imports (18D), and frontend/parser fixes (18F).
// !caps: (!io !fs !exec)
func xatRunPhase18(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	linkerBin := alGet(cfg, "linker")
	e17a := xatCheckP17a(cliBin, comp, td)
	if (!(e17a == nil)) {
		return e17a
	} else {
		e17b := alOr(
			xatCheckP17b(cliBin, comp, td),
			func() any {
				return alOr(
					xatCheckUniqueContractOrder(cfg, td, []any{[]any{"o1", "-O1"}, []any{"o2", "-O2"}}),
					func() any {
						return xatCheckUniqueContractTypes(cfg, td)
					},
				)
			},
		)
		if (!(e17b == nil)) {
			return e17b
		} else {
			e17c := xatCheckP17c(cliBin, comp, td)
			if (!(e17c == nil)) {
				return e17c
			} else {
				e17d1, _g1 := xatP14CheckParity(
	comp,
	td,
	"p17d_single",
	xatP17dSingleSrc(),
	"p17d-single-run",
	"(10 41 7)",
	true,
	"Phase17D-single-mod",
)
				if (!(e17d1 == nil)) {
					return e17d1
				} else {
					e17d2 := xatCheckP17dMultifile(cliBin, comp, linkerBin, td)
					if (!(e17d2 == nil)) {
						return e17d2
					} else {
						e17d3 := xatCheckP17dRejects(cliBin, comp, td)
						if (!(e17d3 == nil)) {
							return e17d3
						} else {
							e18f := xatCheckFrontendFixes(cliBin, comp, td)
							if (!(e18f == nil)) {
								return e18f
							} else {
								ms := xatMsSince(t0)
								print(alCat("  [PASS] Phase 18 (", alStr(ms), " ms): ", "generics(Option/Result/Box/nested+5 rejects)+refinements(--check-contracts+OOB+--verify)+", "deep-match(:when/nested-O1-jtbl/OR+5 rejects)+module/import(single+multi+util.math+diamond+--lib-dir+--auto-xao+14 rejects)+", "parse-lisp(AOT/JIT/sandbox fuel+mem+AST bounds)+dup-param/let/case/stdlib-redef rejects(AOT/JIT/sandbox/--eval-fast) OK"))
								return nil
							}
						}
					}
				}
			}
		}
	}
}

// Generate a space-separated `i .. n-1` integer sequence for large literal/call fixtures.
func xatP19Nums(i any, n any, acc any) any {
	if (i >= n) {
		return stringJoin(reverse(acc), " ")
	} else {
		return xatP19Nums(alWrap((i + 1)), n, alCons(alStr(i), acc))
	}
}

// Return the Phase 19 parity fixture (quoted/1500-elem `#(...)`, `pvec`, dynamic `f64` matrix vs typed, 1M tail `apply`, `f32-vec` f64 accum, raw i64 struct edges).
func xatP19Src() any {
	return stringJoin(
		[]any{
			"(def p19-id (x) x)",
			"(def p19-q1 () '#(1 2))",
			"(def p19-q2 () (quote #(1 (2 3) \"s\")))",
			"(def p19-q3 () (let ((v '#(1 2))) (list v (vec-ref v 1))))",
			"(def p19-q4 () (list '#(1 2) '(a #(3)) (vecp '#(1))))",
			"(def p19-pv-build (i n pv) (if (fx>= i n) pv (p19-pv-build (fx+ i 1) n (pvec-push pv i))))",
			"(def p19-pv () (let ((pv (p19-pv-build 0 100 (pvec-empty)))) (list (pvecp pv) (pvec-len pv) (pvec-ref pv 99) (pvec-ref (pvec-set pv 5 7) 5))))",
			"(def p19-b2s (x) (if x \"T\" \"F\"))",
			"(def p19-row (a b)",
			"  (list (+ a b) (- a b) (* a b) (/ a b)",
			"        (p19-b2s (< a b)) (p19-b2s (> a b)) (p19-b2s (= a b))",
			"        (if (< a b) 1 0) (if (> a b) 1 0) (if (= a b) 1 0)",
			"        (if (< a b) 0 1) (if (> a b) 0 1) (if (= a b) 0 1) (- a b a)))",
			"(def p19-vals () (list (f64 \"1.5\") (f64 \"-2.25\") (f64 \"0\") (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") (f64 \"-0.0\") (f64 \"1e300\")))",
			"(def p19-rows1 (x ys acc) (if (null ys) (reverse acc) (p19-rows1 x (cdr ys) (cons (p19-row (p19-id x) (p19-id (car ys))) acc))))",
			"(def p19-rows (xs ys acc) (if (null xs) (reverse acc) (p19-rows (cdr xs) ys (cons (p19-rows1 (car xs) ys nil) acc))))",
			"(def p19-trow (a b)",
			"  (list (f64+ a b) (f64- a b) (f64* a b) (f64/ a b)",
			"        (p19-b2s (f64< a b)) (p19-b2s (f64> a b)) (p19-b2s (f64= a b))",
			"        (if (f64< a b) 1 0) (if (f64> a b) 1 0) (if (f64= a b) 1 0)",
			"        (if (f64< a b) 0 1) (if (f64> a b) 0 1) (if (f64= a b) 0 1) (f64- (f64- a b) a)))",
			"(def p19-trows1 (x ys acc) (if (null ys) (reverse acc) (p19-trows1 x (cdr ys) (cons (p19-trow x (car ys)) acc))))",
			"(def p19-trows (xs ys acc) (if (null xs) (reverse acc) (p19-trows (cdr xs) ys (cons (p19-trows1 (car xs) ys nil) acc))))",
			"(def p19-f64-same () (equal (format-sexp (p19-rows (p19-vals) (p19-vals) nil)) (format-sexp (p19-trows (p19-vals) (p19-vals) nil))))",
			"(def p19-f64-dyn () (let ((a (p19-id (f64 \"1.5\"))) (b (p19-id (f64 \"2.5\")))) (list (+ a a) (- a b) (* a b) (/ b a) (< a b) (> a b) (= a a) (- a b a))))",
			"(def p19-f64-mixed () !try",
			"  (list (xa-try (lambda () (+ (p19-id (f64 \"1.5\")) (p19-id 2))))",
			"        (xa-try (lambda () (+ (p19-id 2) (p19-id (f64 \"1.5\")))))",
			"        (xa-try (lambda () (< (p19-id (f64 \"1.5\")) (p19-id 2))))",
			"        (xa-try (lambda () (/ (p19-id 3) (p19-id (f64 \"1.5\")))))",
			"        (xa-try (lambda () (* (f64 \"1.5\") 2)))))",
			"(def p19-f64-unsup () !try (let ((a (f64 \"1.5\")) (b (f64 \"2.5\")) (da (p19-id (f64 \"1.5\"))) (db (p19-id (f64 \"2.5\")))) (list (xa-try (lambda () (<= a b))) (xa-try (lambda () (>= a b))) (xa-try (lambda () (- a))) (xa-try (lambda () (<= da db))) (xa-try (lambda () (>= da db))) (xa-try (lambda () (- da))) (xa-try (lambda () (if (<= da db) 1 2))) (xa-try (lambda () (if (>= da db) 1 2))))))",
			"(def p19-ap1 (n) (if (= n 0) 0 (apply p19-ap1 (list (- n 1)))))",
			"(def p19-ap2 (n acc) (if (= n 0) acc (apply p19-ap2 (- n 1) (list (+ acc 1)))))",
			"(def p19-ap3 (f n) (if (= n 0) 0 (funcall f f (- n 1))))",
			"(def p19-ap4 (n) (if (= n 0) 0 (apply (lambda (m) (p19-ap4 m)) (list (- n 1)))))",
			"(def p19-ap5 (n) (cond ((= n 0) 0) (t (let ((g p19-ap5)) (apply g (list (- n 1)))))))",
			"(def p19-tail () (list (p19-ap1 1000000) (p19-ap2 1000000 0) (p19-ap3 p19-ap3 1000000) (p19-ap4 1000000) (p19-ap5 1000000)))",
			"(def p19-f2 (a b) (list a b))",
			"(def p19-f7 (a b c d e f g) (list a b c d e f g))",
			"(def p19-tl (f xs) (apply f xs))",
			"(def p19-tl2 (f a xs) (apply f a xs))",
			"(def p19-apply-vals ()",
			"  (list (p19-tl p19-f2 (list 1 2)) (p19-tl p19-f7 (list 1 2 3 4 5 6 7)) (p19-tl2 p19-f2 1 (list 2)) (p19-tl + (list 1 2 3)) (p19-tl list (list 1 2 3 4 5 6 7 8 9))",
			"        (p19-tl car (list (list 9))) (p19-tl (lambda (x y) (+ x y)) (list 3 4)) (p19-tl2 + 1 (list 2 3)) (p19-tl p19-f2 (cons 1 (cons 2 nil)))))",
			"(def p19-apply-errs () !try",
			"  (list (xa-try (lambda () (p19-tl p19-f2 (list 1))))",
			"        (xa-try (lambda () (p19-tl p19-f2 (list 1 2 3))))",
			"        (xa-try (lambda () (p19-tl p19-f2 (cons 1 2))))",
			"        (xa-try (lambda () (p19-tl 5 (list 1))))",
			"        (xa-try (lambda () (p19-tl p19-f2 5)))",
			"        (xa-try (lambda () (p19-tl2 p19-f2 1 (cons 2 3))))))",
			"(def p19-mkf (n x acc) (if (= n 0) acc (p19-mkf (- n 1) x (cons x acc))))",
			"(def p19-fv (n x) (f32-vec-from-list (p19-mkf n (f64 x) nil)))",
			"(def p19-f32 ()",
			"  (list (f32-vec-dot (p19-fv 3 \"1e30\") (p19-fv 3 \"1e30\")) (f32-vec-dot (p19-fv 7 \"1e30\") (p19-fv 7 \"1e30\"))",
			"        (f32-vec-dot (p19-fv 8 \"1e30\") (p19-fv 8 \"1e30\")) (f32-vec-dot (p19-fv 40 \"1e30\") (p19-fv 40 \"1e30\"))",
			"        (f32-vec-sum (p19-fv 3 \"1e38\")) (f32-vec-sum (p19-fv 9 \"1e38\")) (f32-vec-sum (p19-fv 40 \"1e38\"))",
			"        (f32-vec-dot (p19-fv 40 \"1e-30\") (p19-fv 40 \"1e-30\"))",
			"        (f32-vec-ref (f32-vec-scale (p19-fv 3 \"3e38\") (f64 \"10.0\")) 0) (f32-vec-ref (f32-vec-scale (p19-fv 40 \"3e38\") (f64 \"10.0\")) 39)",
			"        (f32-vec-ref (f32-vec-add (p19-fv 3 \"3e38\") (p19-fv 3 \"3e38\")) 2) (f32-vec-ref (f32-vec-add (p19-fv 40 \"3e38\") (p19-fv 40 \"3e38\")) 39)))",
			"(def p19-f32-mk (n x acc) (if (= n 0) acc (p19-f32-mk (- n 1) (+ x (f64 \"0.37\")) (cons x acc))))",
			"(def p19-f32-ref-dot (a b i n acc) (if (>= i n) acc (p19-f32-ref-dot a b (+ i 1) n (+ acc (* (f32-vec-ref a i) (f32-vec-ref b i))))))",
			"(def p19-f32-ref-sum (a i n acc) (if (>= i n) acc (p19-f32-ref-sum a (+ i 1) n (+ acc (f32-vec-ref a i)))))",
			"(def p19-f32-relok (x y) (if (equal x y) t (< (/ (if (< x y) (- y x) (- x y)) (f64 \"1e-9\")) (if (< x y) y x))))",
			"(def p19-f32-chk (n)",
			"  (let ((a (f32-vec-from-list (p19-f32-mk n (f64 \"1.1\") nil))))",
			"    (and (p19-f32-relok (f32-vec-dot a a) (p19-f32-ref-dot a a 0 n (f64 \"0.0\"))) (p19-f32-relok (f32-vec-sum a) (p19-f32-ref-sum a 0 n (f64 \"0.0\"))))))",
			"(def p19-f32-sweep (n bad) (if (> n 300) bad (p19-f32-sweep (+ n 1) (if (p19-f32-chk n) bad (cons n bad)))))",
			"(def p19-f32-all-lengths () (p19-f32-sweep 0 nil))",
			"(struct p19pi (x i64) (y i64))",
			"(struct p19pm (x i64) (s str))",
			"(def p19-big () 4611686018427387904)",
			"(def p19-p63 () (* 4611686018427387904 2))",
			"(def p19-mn () (- 0 (p19-p63)))",
			"(def p19-mx () (- (p19-p63) 1))",
			"(def p19-raw () !try",
			"  (list (xa-try (lambda () (make-p19pi (p19-id (p19-big)) 1)))",
			"        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (p19-big)))))",
			"        (xa-try (lambda () (make-p19pi (p19-id \"a\") 1)))",
			"        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id \"a\"))))",
			"        (xa-try (lambda () (make-p19pi (p19-id (* (p19-p63) (p19-p63))) 1)))",
			"        (xa-try (lambda () (p19pi-with-x (make-p19pi 1 2) (p19-id (* (p19-p63) (p19-p63))))))",
			"        (xa-try (lambda () (make-p19pm (p19-id (p19-big)) \"s\")))",
			"        (xa-try (lambda () (p19pm-with-x (make-p19pm 1 \"s\") (p19-id (p19-big)))))",
			"        (xa-try (lambda () (make-p19pm (p19-id \"z\") \"s\")))",
			"        (xa-try (lambda () (make-p19pi (p19-id nil) 1)))",
			"        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 2) (p19-id nil))))))",
			"(def p19-raw-edges () !try",
			"  (list (xa-try (lambda () (make-p19pi (p19-id (p19-mx)) 1)))",
			"        (xa-try (lambda () (make-p19pi (p19-id (p19-p63)) 1)))",
			"        (xa-try (lambda () (make-p19pi (p19-id (p19-mn)) 1)))",
			"        (xa-try (lambda () (make-p19pi (p19-id (- (p19-mn) 1)) 1)))",
			"        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mx)))))",
			"        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-p63)))))",
			"        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (p19-mn)))))",
			"        (xa-try (lambda () (p19pi-with-y (make-p19pi 1 1) (p19-id (- (p19-mn) 1)))))))",
			alCat("(def p19-q5 () (vec-len '#(", xatP19Nums(0, 1500, nil), ")))"),
			alCat("(def p19-q6 () (vec-len #(", xatP19Nums(0, 1500, nil), ")))"),
		},
		"\n",
	)
}

// Return the Phase 19 sandbox fixture checking vector literals, `pvec`, dynamic `f64`, tail `apply`, and 9 malformed special forms in `xa-jit-sandbox`.
func xatP19SbSrc() any {
	return stringJoin(
		[]any{
			"(def p19-sb-call (forms fnn args) !jit (xa-jit-sandbox forms fnn args \"none\" 4194304 10000000))",
			"(def p19-sb () !jit",
			"  (list",
			"    (p19-sb-call '((def f () '#(1 2))) \"f\" nil)",
			"    (p19-sb-call '((def f () (pvec-len (pvec-push (pvec-push (pvec-empty) 1) 2)))) \"f\" nil)",
			"    (p19-sb-call '((def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (list (+ a a) (< a a) (- a a a))))) \"f\" nil)",
			"    (p19-sb-call '((def lp (n) (if (= n 0) 7 (apply lp (list (- n 1))))) (def f () (lp 20000))) \"f\" nil)",
			"    (p19-sb-call '((def f () (if))) \"f\" nil)",
			"    (p19-sb-call '((def f () (let))) \"f\" nil)",
			"    (p19-sb-call '((def f () (quote 1 2))) \"f\" nil)",
			"    (p19-sb-call '((def f () (setq 1 2))) \"f\" nil)",
			"    (p19-sb-call '((def f (x) (case x (1 2) (else 3) (else 4)))) \"f\" (list 1))",
			"    (p19-sb-call '((def f () (lambda (x)))) \"f\" nil)",
			"    (p19-sb-call '((def f () (let ((x 1 2)) x))) \"f\" nil)",
			"    (p19-sb-call '((def f () (cond (1 2) 3))) \"f\" nil)",
			"    (p19-sb-call '((def f () (while))) \"f\" nil)))",
		},
		"\n",
	)
}

// Return the 18 `(entry-fn expected-output)` pairs for Phase 19 cross-tier verification.
func xatP19Calls() any {
	return []any{
		[]any{"p19-q1", "#(1 2)"},
		[]any{"p19-q2", "#(1 (2 3) \"s\")"},
		[]any{"p19-q3", "(#(1 2) 2)"},
		[]any{"p19-q4", "(#(1 2) (a #(3)) t)"},
		[]any{"p19-q5", "1500"},
		[]any{"p19-q6", "1500"},
		[]any{"p19-pv", "(t 100 99 7)"},
		[]any{"p19-f64-same", "t"},
		[]any{"p19-f64-dyn", "(3.0 -1.0 3.75 1.6666666666666667 t nil t -2.5)"},
		[]any{
			"p19-f64-mixed",
			"(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))",
		},
		[]any{
			"p19-f64-unsup",
			"(#(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\") #(err \"Expected integer\\n\"))",
		},
		[]any{"p19-tail", "(0 1000000 0 0 0)"},
		[]any{"p19-apply-vals", "((1 2) (1 2 3 4 5 6 7) (1 2) 6 (1 2 3 4 5 6 7 8 9) 9 7 6 (1 2))"},
		[]any{
			"p19-apply-errs",
			"(#(err \"Arity mismatch: p19-f2 expects 2 arguments, got 1\\n\") #(err \"Arity mismatch: p19-f2 expects 2 arguments, got 3\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"Not callable\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\") #(err \"apply expects a proper list as its last argument, got integer\\n\"))",
		},
		[]any{
			"p19-f32",
			"(3.000000090284798e+60 7.000000210664529e+60 8.000000240759461e+60 4.0000001203797307e+61 2.9999999040857077e+38 8.999999712257123e+38 3.999999872114277e+39 4.000000025368615e-59 inf inf inf inf)",
		},
		[]any{"p19-f32-all-lengths", "nil"},
		[]any{
			"p19-raw",
			"(#(ok #(__struct_p19pi 4611686018427387904 1)) #(ok #(__struct_p19pi 4611686018427387904 2)) #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\\n\") #(err \"Type error: expected i64, got string\\n\") #(err \"Type error: expected i64, got nil\\n\") #(err \"Type error: expected i64, got nil\\n\"))",
		},
		[]any{
			"p19-raw-edges",
			"(#(ok #(__struct_p19pi 9223372036854775807 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi -9223372036854775808 1)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 9223372036854775807)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\") #(ok #(__struct_p19pi 1 -9223372036854775808)) #(err \"i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\\n\"))",
		},
	}
}

// Return the expected output vector for `p19-sb`.
func xatP19ExpSb() any {
	return "(#(ok #(1 2)) #(ok 2) #(ok (3.0 nil -1.5)) #(ok 7) #(err \"Malformed if\") #(err \"Malformed let\") #(err \"quote expects 1 arg\") #(err \"setq target must be symbol: 1\") #(err \"Duplicate else clause in case\") #(err \"lambda requires params and body\") #(err \"Invalid let binding: (x 1 2)\") #(err \"Malformed cond clauses\") #(err \"Malformed while\"))"
}

// Every call runs -O1, -O2, -O1 under a 64 KiB GC, and --jit-aln, and must print exactly the expected text.
// !caps: !exec
func xatP19RunCalls(comp any, bp1 any, bp2 any, lp any, calls any) any {
	if (calls == nil) {
		return nil
	} else {
		c := alHead(calls)
		fn := alHead(c)
		exp := alHead(alTail(c))
		e := xatFirstErr(
			[]any{
				xatCallOk(bp1, fn, exp, alCat("P19 -O1 ", fn)),
				xatCallOk(bp2, fn, exp, alCat("P19 -O2 ", fn)),
				xatCmdCallOk(bp1, "--gc-size", "65536", fn, exp, alCat("P19 GC64K ", fn)),
				xatCmdCallOk(comp, "--jit-aln", lp, fn, exp, alCat("P19 JIT ", fn)),
			},
		)
		if (!(e == nil)) {
			return e
		} else {
			return xatP19RunCalls(comp, bp1, bp2, lp, alTail(calls))
		}
	}
}

// Names of every builtin in the compiler's builtin tables (xa-builtin-info*), plus the public stdlib functions that
// ship embedded in every program (pvec-*), as a program that references each one as a value (and calls pmap directly,
// since pure-by-default forbids first-class pmap). AOT, --jit-aln and the Tier-1 sandbox (every capability granted)
// must all accept it: a builtin that is missing from one of them fails this test.
// Scan `xa_comp_mac.aln` for every non-internal builtin name in `xa-builtin-info*`.
func xatP19CollectNames(txt any, pos any, lim any, acc any) any {
	p := stringFind(txt, "(equal name \"", pos)
	if ((p < 0) || (p >= lim)) {
		return reverse(acc)
	} else {
		s := alWrap((p + 13))
		q := stringFind(txt, "\"", s)
		nm := alSub(txt, s, q)
		return xatP19CollectNames(
			txt,
			alWrap((q + 1)),
			lim,
			func() any { if ((alLen(nm) >= 2) && alEqual(alSub(nm, 0, 2), "__")) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Scan `xa_stdlib_embed.aln` for every public embedded stdlib function name (e.g., `pvec-*`).
func xatP19CollectStd(txt any, pos any, acc any) any {
	p := stringFind(txt, "`defun ", pos)
	if (p < 0) {
		return reverse(acc)
	} else {
		s := alWrap((p + 7))
		q := stringFind(txt, " ", s)
		nm := alSub(txt, s, q)
		return xatP19CollectStd(
			txt,
			q,
			func() any { if ((stringFind(nm, "\"", 0) >= 0) || ((alLen(nm) >= 3) && alEqual(alSub(nm, 0, 3), "xa-"))) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Generate a program referencing every discovered builtin and embedded stdlib function to check availability.
func xatP19BuiltinDefs(names any, caps any, i any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		form := func() any {
			if alEqual(nm, "pmap") {
				return alCat("(def pb", alStr(i), " () ", caps, " (if (fx= (len \"a\") 0) (pmap (lambda (x) x) nil) 1))")
			} else if alEqual(nm, "pmap-vec") {
				return alCat("(def pb", alStr(i), " () ", caps, " (if (fx= (len \"a\") 0) (pmap-vec (lambda (x) x) (vec)) 1))")
			} else if alEqual(nm, "pfold") {
				return alCat("(def pb", alStr(i), " () ", caps, " (if (fx= (len \"a\") 0) (pfold (lambda (x) x) (lambda (a b) a) 0 nil) 1))")
			} else {
				return alCat("(def pb", alStr(i), " () ", caps, " (let ((f ", nm, ")) 1))")
			}
		}()
		return xatP19BuiltinDefs(alTail(names), caps, alWrap((i + 1)), alCons(form, acc))
	}
}

// Generate `pb-all` summing all generated builtin-reference probes so every entry is compiled and reachable.
func xatP19BuiltinSum(n any, caps any, i any, acc any) any {
	if (i >= n) {
		return alCat("(def pb-all () ", caps, " (+ ", stringJoin(reverse(acc), " "), "))")
	} else {
		return xatP19BuiltinSum(n, caps, alWrap((i + 1)), alCons(alCat("(pb", alStr(i), ")"), acc))
	}
}

// Filter out `xa-jit-*` names for the Tier-1 sandbox parity check (since sandboxes can never hold `!jit`).
func xatP19DropJit(names any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xatP19DropJit(
			alTail(names),
			func() any { if ((alLen(alHead(names)) >= 6) && alEqual(alSub(alHead(names), 0, 6), "xa-jit")) { return acc }; return alCons(alHead(names), acc) }(),
		)
	}
}

// Drop `!ffi` foreign-memory and raw-pointer FD builtins (every `ffi-*` except pure `ffi-null-ptr`/`ffi-ptr-null?`,
// plus `sys-fd-*-ptr`): the Tier-1 sandbox never grants `!ffi`, so Phase 19 checks non-`!ffi` builtins there.
func xatP19DropFfi(names any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		return xatP19DropFfi(
			alTail(names),
			func() any {
				if (((alLen(nm) >= 4) &&
						alEqual(alSub(nm, 0, 4), "ffi-") &&
						(!(alEqual(nm, "ffi-null-ptr"))) &&
						(!(alEqual(nm, "ffi-ptr-null?")))) ||
					alEqual(nm, "sys-fd-read-ptr") ||
					alEqual(nm, "sys-fd-read-exact-ptr") ||
					alEqual(nm, "sys-fd-write-ptr")) {
					return acc
				} else {
					return alCons(nm, acc)
				}
			}(),
		)
	}
}

// Verify every compiler builtin and embedded stdlib function is resolvable in AOT, `--jit-aln`, and the Tier-1 sandbox.
// !caps: (!fs !exec)
func xatP19BuiltinParity(cfg any, cliBin any, comp any, td any) any {
	dir := alGet(cfg, "dir")
	anal := readFile(xatPathJoin(dir, "xa_comp_mac.aln"))
	emb := readFile(xatPathJoin(dir, "xa_stdlib_embed.aln"))
	a := stringFind(anal, "(def xa-builtin-info-a", 0)
	z := stringFind(anal, "(def xa-builtin-arity-range", 0)
	names := xatP19DropFfi(append(xatP19CollectNames(anal, a, z, nil), xatP19CollectStd(emb, 0, nil)), nil)
	n := alLen(names)
	sbnames := xatP19DropJit(names, nil)
	nsb := alLen(sbnames)
	capsAll := "(!io !fs !net !exec !actors !jit !try !dyn)"
	capsSb := "(!io !fs !net !exec !actors !try !dyn)"
	lp := xatPathJoin(td, "p19_builtins.aln")
	lps := xatPathJoin(td, "p19_builtins_sb.aln")
	bp := xatPathJoin(td, "p19_builtins_elf")
	src := stringJoin(
		append(xatP19BuiltinDefs(names, capsAll, 0, nil), []any{xatP19BuiltinSum(n, capsAll, 0, nil)}),
		"\n",
	)
	srcs := stringJoin(
		append(xatP19BuiltinDefs(sbnames, capsSb, 0, nil), []any{xatP19BuiltinSum(nsb, capsSb, 0, nil)}),
		"\n",
	)
	if ((a < 0) || (z < a) || (n < 150)) {
		return alCat("Phase19 builtin-name scan failed (found ", alStr(n), " names)")
	} else {
		writeFile(lp, src)
		writeFile(lps, srcs)
		ce := xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp, "Phase19 builtin parity")
		if (!(ce == nil)) {
			return ce
		} else {
			return xatFirstErr(
				[]any{
					xatCallOk(bp, "pb-all", alStr(n), "Phase19 builtin parity AOT"),
					xatCmdCallOk(comp, "--jit-aln", lp, "pb-all", alStr(n), "Phase19 builtin parity --jit-aln"),
					xatExpectOkExact(
						[]any{
							cliBin,
							"--compiler",
							comp,
							"--jit-aln",
							lps,
							"--sandbox",
							"--caps",
							"io,fs-ro,fs-rw,net,exec,actors,try",
							"--run",
							"pb-all",
							"--max-steps",
							"100000000",
						},
						alStr(nsb),
						"Phase19 builtin parity sandbox",
					),
				},
			)
		}
	}
}

// Return 29 malformed special-form cases (`if`, `let`, `quote`, `setq`, `lambda`, `while`, `case`, `cond`, `bind`, `defvar`, `match`, dotted args, `return-val`).
func xatP19RejectCases() any {
	return []any{
		[]any{"p19r_if0", "(def f () (if))\n", nil, []any{"Malformed if"}, "Phase19-rej-if0"},
		[]any{"p19r_if1", "(def f () (if 1))\n", []any{"-O2"}, []any{"Malformed if"}, "Phase19-rej-if1"},
		[]any{"p19r_if4", "(def f () (if 1 2 3 4))\n", nil, []any{"Malformed if"}, "Phase19-rej-if4"},
		[]any{"p19r_let0", "(def f () (let))\n", nil, []any{"Malformed let"}, "Phase19-rej-let0"},
		[]any{
			"p19r_letnb",
			"(def f () (let ((x 1))))\n",
			nil,
			[]any{"Malformed let"},
			"Phase19-rej-let-nobody",
		},
		[]any{
			"p19r_letb",
			"(def f () (let ((x 1 2)) x))\n",
			nil,
			[]any{"Invalid let binding: (x 1 2)"},
			"Phase19-rej-let-binding",
		},
		[]any{
			"p19r_letsb",
			"(def f () (let* ((1 2)) 3))\n",
			nil,
			[]any{"Invalid let* binding: (1 2)"},
			"Phase19-rej-let*-binding",
		},
		[]any{
			"p19r_quote0",
			"(def f () (quote))\n",
			nil,
			[]any{"quote expects 1 arg"},
			"Phase19-rej-quote0",
		},
		[]any{
			"p19r_quote2",
			"(def f () (quote 1 2))\n",
			[]any{"-O2"},
			[]any{"quote expects 1 arg"},
			"Phase19-rej-quote2",
		},
		[]any{"p19r_setq0", "(def f () (setq))\n", nil, []any{"Malformed setq"}, "Phase19-rej-setq0"},
		[]any{
			"p19r_setq12",
			"(def f () (setq 1 2))\n",
			nil,
			[]any{"setq target must be symbol: 1"},
			"Phase19-rej-setq-target",
		},
		[]any{
			"p19r_setq3",
			"(def f () (setq x 1 2))\n",
			nil,
			[]any{"Malformed setq"},
			"Phase19-rej-setq3",
		},
		[]any{
			"p19r_lam",
			"(def f () (lambda (x)))\n",
			nil,
			[]any{"lambda requires params and body"},
			"Phase19-rej-lambda-nobody",
		},
		[]any{
			"p19r_lamp",
			"(def f () (lambda x 1))\n",
			nil,
			[]any{"Malformed argument list"},
			"Phase19-rej-lambda-params",
		},
		[]any{"p19r_while", "(def f () (while))\n", nil, []any{"Malformed while"}, "Phase19-rej-while"},
		[]any{
			"p19r_case0",
			"(def f () (case))\n",
			nil,
			[]any{"case requires a key expression"},
			"Phase19-rej-case0",
		},
		[]any{
			"p19r_casee2",
			"(def f (x) (case x (1 2) (else 3) (else 4)))\n",
			nil,
			[]any{"Duplicate else clause in case"},
			"Phase19-rej-case-else-else",
		},
		[]any{
			"p19r_caset",
			"(def f (x) (case x (t 3) (else 4)))\n",
			[]any{"-O2"},
			[]any{"Duplicate else clause in case"},
			"Phase19-rej-case-t-else",
		},
		[]any{
			"p19r_casecl",
			"(def f (x) (case x (1 2) 3))\n",
			nil,
			[]any{"Malformed case clauses"},
			"Phase19-rej-case-clause",
		},
		[]any{
			"p19r_cond0",
			"(def f () (cond ()))\n",
			nil,
			[]any{"Empty cond clause"},
			"Phase19-rej-cond-empty",
		},
		[]any{
			"p19r_condc",
			"(def f () (cond (1 2) 3))\n",
			nil,
			[]any{"Malformed cond clauses"},
			"Phase19-rej-cond-clause",
		},
		[]any{
			"p19r_bind",
			"(def f () (bind (a b) (values 1 2)))\n",
			nil,
			[]any{"mv-let requires vars, producer, and body"},
			"Phase19-rej-bind-nobody",
		},
		[]any{
			"p19r_defvar",
			"(defvar x)\n(def f () 1)\n",
			nil,
			[]any{"defvar requires name and value"},
			"Phase19-rej-defvar",
		},
		[]any{
			"p19r_match",
			"(def f () (match))\n",
			nil,
			[]any{"match requires a scrutinee expression"},
			"Phase19-rej-match",
		},
		[]any{
			"p19r_matchc",
			"(def f () (match 1 3))\n",
			nil,
			[]any{"Malformed match clauses"},
			"Phase19-rej-match-clause",
		},
		[]any{
			"p19r_dot",
			"(def f () (if 1 2 . 3))\n",
			nil,
			[]any{"Malformed if: improper argument list"},
			"Phase19-rej-improper-args",
		},
		[]any{
			"p19r_vecdot",
			"(def f () (__xa_vec_lit 1 . 2))\n",
			nil,
			[]any{"Malformed vector literal"},
			"Phase19-rej-veclit-improper",
		},
		[]any{
			"p19r_qvecdot",
			"(def f () '(__xa_vec_lit . 1))\n",
			nil,
			[]any{"Malformed vector literal"},
			"Phase19-rej-qveclit-improper",
		},
		[]any{
			"p19r_retv",
			"(def f () (return-val 1 2))\n",
			nil,
			[]any{"return-val expects at most 1 arg"},
			"Phase19-rej-return-val",
		},
	}
}

// Return one of 3 malformed special-form fixtures for `--jit-aln` rejection checks.
func xatP19JitRejectSrc(n any) any {
	if alEqual(n, 1) {
		return "(def p19-bad-if () (if))\n"
	} else if alEqual(n, 2) {
		return "(def p19-bad-quote () (quote 1 2))\n"
	} else {
		return "(def p19-bad-setq () (setq 1 2))\n"
	}
}

// Verify `--eval-fast` supports quoted/unquoted vectors, `pvec`, dynamic `f64`, and rejects malformed forms.
// !caps: (!fs !exec)
func xatP19Evalfast(cliBin any, comp any, td any) any {
	ddir := xatPathJoin(td, "p19_daemon")
	_mk := sysMkdir(ddir)
	eStart := xatExpectOkTokens(
		[]any{cliBin, "--compiler", comp, "--daemon-start", "--daemon-dir", ddir, "--json"},
		[]any{"\"ok\":true"},
		"Phase19 daemon-start",
	)
	if (!(eStart == nil)) {
		return eStart
	} else {
		eBody := xatFirstErr(
			[]any{
				xatExpectOkTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f () (quote #(1 (2 3))))",
						"--run",
						"f",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":true", "#(1 (2 3))"},
					"Phase19 --eval-fast quoted vector literal",
				),
				xatExpectOkTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f () (list #(1 2) (vec-len #(1 2 3))))",
						"--run",
						"f",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":true", "(#(1 2) 3)"},
					"Phase19 --eval-fast unquoted vector literal",
				),
				xatExpectOkTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f () (pvec-len (pvec-push (pvec-empty) 1)))",
						"--run",
						"f",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":true", "\"result\":\"1\""},
					"Phase19 --eval-fast pvec",
				),
				xatExpectOkTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def id (x) x) (def f () (let ((a (id (f64 \"1.5\")))) (+ a a)))",
						"--run",
						"f",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":true", "\"result\":\"3.0\""},
					"Phase19 --eval-fast dynamic f64",
				),
				xatExpectFailStdoutTokens(
					[]any{cliBin, "--eval-fast", "(def f () (if))", "--run", "f", "--daemon-dir", ddir, "--json"},
					[]any{"\"ok\":false", "Malformed if"},
					"Phase19 --eval-fast malformed if",
				),
				xatExpectFailStdoutTokens(
					[]any{
						cliBin,
						"--eval-fast",
						"(def f (x) (case x (1 2) (else 3) (else 4)))",
						"--run",
						"f",
						"--args",
						"(1)",
						"--daemon-dir",
						ddir,
						"--json",
					},
					[]any{"\"ok\":false", "Duplicate else clause in case"},
					"Phase19 --eval-fast duplicate else",
				),
			},
		)
		eStop := xatExpectOkTokens(
			[]any{cliBin, "--daemon-stop", "--daemon-dir", ddir, "--json"},
			[]any{"\"ok\":true"},
			"Phase19 daemon-stop",
		)
		if (!(eBody == nil)) {
			return eBody
		} else {
			return eStop
		}
	}
}

// Phase 19: run runtime/compiler parity checks across AOT -O1/-O2/GC64K, `--jit-aln`, sandbox, builtin tables, 29 malformed forms, and `--eval-fast`.
// !caps: (!io !fs !exec)
func xatRunPhase19(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	cliBin := alGet(cfg, "cli")
	lp := xatPathJoin(td, "p19_a.aln")
	sbp := xatPathJoin(td, "p19_b.aln")
	bp1 := xatPathJoin(td, "p19_a_o1")
	bp2 := xatPathJoin(td, "p19_a_o2")
	jp1 := xatPathJoin(td, "p19_jitrej1.aln")
	jp2 := xatPathJoin(td, "p19_jitrej2.aln")
	jp3 := xatPathJoin(td, "p19_jitrej3.aln")
	writeFile(lp, xatP19Src())
	writeFile(sbp, xatP19SbSrc())
	writeFile(jp1, xatP19JitRejectSrc(1))
	writeFile(jp2, xatP19JitRejectSrc(2))
	writeFile(jp3, xatP19JitRejectSrc(3))
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase19 -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase19 -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce
	} else {
		e := xatFirstErr(
			[]any{
				xatP19RunCalls(comp, bp1, bp2, lp, xatP19Calls()),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					sbp,
					"p19-sb",
					xatP19ExpSb(),
					"Phase19 sandbox (vector literal/pvec/f64/tail apply/malformed forms)",
				),
				xatExpectOkExact(
					[]any{comp, "--gc-size", "65536", "--jit-aln", sbp, "--call", "p19-sb"},
					xatP19ExpSb(),
					"Phase19 sandbox GC64K",
				),
				xatP19BuiltinParity(cfg, cliBin, comp, td),
				xatExpectFailTokens(
					[]any{comp, "--jit-aln", jp1, "--call", "p19-bad-if"},
					[]any{"Malformed if"},
					"Phase19 JIT rej if",
				),
				xatExpectFailTokens(
					[]any{comp, "--jit-aln", jp2, "--call", "p19-bad-quote"},
					[]any{"quote expects 1 arg"},
					"Phase19 JIT rej quote",
				),
				xatExpectFailTokens(
					[]any{comp, "--jit-aln", jp3, "--call", "p19-bad-setq"},
					[]any{"setq target must be symbol: 1"},
					"Phase19 JIT rej setq",
				),
				xatCheckCliRejectsLoop(cliBin, comp, td, xatP19RejectCases()),
				xatP19Evalfast(cliBin, comp, td),
			},
		)
		if (!(e == nil)) {
			return e
		} else {
			print(alCat("  [PASS] Phase 19 (", alStr(xatMsSince(t0)), " ms): ", "quoted/unquoted/1500-element vector literals(AOT/JIT/sandbox/--eval-fast)+pvec in JIT/sandbox+", "builtin-table availability parity(AOT/JIT/sandbox)+dynamic f64 arithmetic == typed(NaN/inf/-0)+", "tail-position apply(1M iterations)+f32-vec f64 accumulation(len 0..300)+raw-i64 struct errors+", "malformed special forms(AOT/JIT/sandbox/--eval-fast) OK"))
			return nil
		}
	}
}

// Generate space-separated `a1 a2 ...` parameter names for the 200-arg TLS error-buffer test.
func xatP20Params(i any, n any, acc any) any {
	if (i >= n) {
		return stringJoin(reverse(acc), " ")
	} else {
		return xatP20Params(alWrap((i + 1)), n, alCons(alCat("a", alStr(i)), acc))
	}
}

// Return the Phase 20 adversarial-review fixture (chained boxed-f64 comparisons, NaN, `xa-try` stack overflow, `/proc` UUID read, 4-actor error race, 200-arg TLS).
func xatP20Src() any {
	return stringJoin(
		[]any{
			alCat("(def p20-big200 ((a0 i64) ", xatP20Params(1, 200, nil), ") -> i64 a0)"),
			alCat("(def p20-tls200-one () !try (xa-try (lambda () (p20-big200 (p20-id \"bad\") ", xatP19Nums(1, 200, nil), "))))"),
			"(def p20-tls200-loop (n ok) !try (if (= n 0) ok (let ((r (p20-tls200-one))) (p20-tls200-loop (- n 1) (if (and (equal (vec-ref r 0) 'err) (equal (vec-ref r 1) \"Type error: expected i64, got string\\n\")) (+ ok 1) ok)))))",
			"(def p20-tls200 () !try (p20-tls200-loop 2000 0))",
			"(def p20-id (x) x)",
			"(def p20-v5 (a b) (if (< a b) 1 (if (> a b) 2 (if (= a b) 3 4))))",
			"(def p20-v3 (a b) (if (= a b) 'eq (if (< a b) 'lt (if (> a b) 'gt 'x))))",
			"(def p20-v2 (a b) (if (> a b) 'gt 'no))",
			"(def p20-v4 (a b) (let ((c a) (d b)) (if (< c d) 1 (if (> c d) 2 (if (= c d) 3 4)))))",
			"(def p20-v6 (a b) (let ((s (+ a b)) (d (- a b))) (if (< s a) 'lt (if (> s b) (if (= d a) 'eq 'gt) 'x))))",
			"(def p20-v7 (a b) (let ((c (p20-id a)) (d (p20-id b)) (e (* a b))) (if (> c d) (if (< e c) 'lt (if (> e c) (if (= e d) 'eq 'gt2) 'x)) 'no)))",
			"(def p20-chain ()",
			"  (let ((x (f64 3)) (y (f64 2)))",
			"    (list (p20-v5 (p20-id x) (p20-id y)) (p20-v3 (p20-id x) (p20-id y)) (p20-v2 (p20-id x) (p20-id y)) (p20-v4 (p20-id x) (p20-id y))",
			"          (p20-v5 (p20-id y) (p20-id y)) (p20-v5 (p20-id y) (p20-id x)) (p20-v3 (p20-id y) (p20-id y)) (p20-v3 (p20-id y) (p20-id x))",
			"          (p20-v6 (p20-id x) (p20-id y)) (p20-v7 (p20-id x) (p20-id y)))))",
			"(def p20-nan () (let ((n (f64 \"nan\")) (x (f64 1))) (list (p20-v5 (p20-id n) (p20-id x)) (p20-v3 (p20-id x) (p20-id n)))))",
			"(def p20-so (n) (+ 1 (p20-so (+ n 1))))",
			"(def p20-so-try () !try (xa-try (lambda () (p20-so 0))))",
			"(def p20-so-sb () !jit (xa-jit-sandbox '((def e (n) (+ 1 (e (+ n 1))))) \"e\" (list 0) \"none\" 10000000 100000000))",
			"(def p20-uuid-len () !fs-ro (string-length (read-file \"/proc/sys/kernel/random/uuid\")))",
			"(def p20-ar1 (a) a)",
			"(def p20-ar2 (a b) a)",
			"(def p20-case (kind)",
			"  (if (= kind 0) (vec-ref (p20-id 5) 6)",
			"    (if (= kind 1) (vec-ref (p20-id \"str\") 6)",
			"      (if (= kind 2) (funcall (p20-id p20-ar1) 1 2 3) (funcall (p20-id p20-ar2) 1)))))",
			"(def p20-try (kind) !try (xa-try (lambda () (p20-case kind))))",
			"(def p20-has (m s) (>= (string-find m s 0) 0))",
			"(def p20-ok (kind r)",
			"  (if (not (equal (vec-ref r 0) 'err)) nil",
			"    (let ((m (vec-ref r 1)))",
			"      (if (= kind 0) (equal m \"vec-ref expects vec, got integer\\n\")",
			"        (if (= kind 1) (equal m \"vec-ref expects vec, got string\\n\")",
			"          (if (= kind 2) (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 1 argument, got 3\\n\"))",
			"            (and (p20-has m \"Arity mismatch: \") (p20-has m \"expects 2 arguments, got 1\\n\"))))))))",
			"(def p20-loop (kind n bad) !try",
			"  (if (= n 0) bad (p20-loop kind (- n 1) (if (p20-ok kind (p20-try kind)) bad (+ bad 1)))))",
			"(def p20-worker (par kind) (!actors !try) (send par (p20-loop kind 20000 0)))",
			"(def p20-collect (n acc) !actors (if (= n 0) acc (p20-collect (- n 1) (+ acc (recv)))))",
			"(def p20-race () (!actors !try)",
			"  (let ((me (self)))",
			"    (progn",
			"      (spawn p20-worker (list me 0))",
			"      (spawn p20-worker (list me 1))",
			"      (spawn p20-worker (list me 2))",
			"      (spawn p20-worker (list me 3))",
			"      (p20-collect 4 0))))",
		},
		"\n",
	)
}

// Return the 6 `(entry-fn expected-output)` pairs for Phase 20 cross-tier verification.
func xatP20Calls() any {
	return []any{
		[]any{"p20-chain", "(2 gt gt 2 3 1 eq lt gt gt2)"},
		[]any{"p20-nan", "(4 x)"},
		[]any{"p20-so-try", "#(err \"Stack overflow\\n\")"},
		[]any{"p20-uuid-len", "37"},
		[]any{"p20-race", "0"},
		[]any{"p20-tls200", "2000"},
	}
}

// Return sandbox tests verifying `read-file`, `write-file`, and `mmap-file` on a FIFO fail cleanly instead of hanging.
func xatP20FifoSrc(path any) any {
	return stringJoin(
		[]any{
			alCat("(def p20f-rd () !jit (xa-jit-sandbox '((def e (p) !fs-ro (read-file p))) \"e\" (list \"", path, "\") \"fs-ro\" 10000000 1000000))"),
			alCat("(def p20f-wr () !jit (xa-jit-sandbox '((def e (p) !fs-rw (write-file p \"x\"))) \"e\" (list \"", path, "\") \"fs-rw\" 10000000 1000000))"),
			alCat("(def p20f-mm () !jit (xa-jit-sandbox '((def e (p) !fs-ro (mmap-file p))) \"e\" (list \"", path, "\") \"fs-ro\" 10000000 1000000))"),
		},
		"\n",
	)
}

// Phase 20: verify boxed-f64 register contracts, 4-actor per-thread error buffers, sandbox FIFO opens, procfs reads, and `--gc-size` mmap failure handling.
// !caps: (!io !fs !exec)
func xatRunPhase20(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	lp := xatPathJoin(td, "p20_a.aln")
	bp1 := xatPathJoin(td, "p20_a_o1")
	bp2 := xatPathJoin(td, "p20_a_o2")
	fifo := xatPathJoin(td, "p20_fifo")
	flp := xatPathJoin(td, "p20_fifo.aln")
	_w := writeFile(lp, xatP20Src())
	_f := writeFile(flp, xatP20FifoSrc(fifo))
	mk := sysExec([]any{"/usr/bin/mkfifo", fifo}, "")
	ce := xatFirstErr(
		[]any{
			xatCompileElf(comp, "xa-compile-air-m4b-elf-packed", lp, bp1, "Phase20 -O1"),
			xatCompileElf(comp, "xa-compile-air-m4b-elf-o2", lp, bp2, "Phase20 -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce
	} else {
		e := xatFirstErr(
			[]any{
				xatP19RunCalls(comp, bp1, bp2, lp, xatP20Calls()),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p20-so-sb",
					"#(err \"Sandbox stack limit exceeded\")",
					"Phase20 sandbox stack message unchanged",
				),
				xatExpectOkExact(
					[]any{"/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-rd"},
					"#(err \"File I/O error\\n\")",
					"Phase20 sandbox read-file FIFO",
				),
				xatExpectOkExact(
					[]any{"/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-wr"},
					"#(err \"File I/O error\\n\")",
					"Phase20 sandbox write-file FIFO",
				),
				xatExpectOkTokens(
					[]any{"/usr/bin/timeout", "30", comp, "--jit-aln", flp, "--call", "p20f-mm"},
					[]any{"err"},
					"Phase20 sandbox mmap-file FIFO",
				),
				xatExpectFailTokens(
					[]any{bp1, "--gc-size", "17179869184", "--call", "p20-chain"},
					[]any{"invalid value"},
					"Phase20 --gc-size above maximum",
				),
				xatExpectFailTokens(
					[]any{
						"/bin/sh",
						"-c",
						"ulimit -v 200000; exec \"$0\" \"$@\"",
						bp1,
						"--gc-size",
						"300000000",
						"--call",
						"p20-chain",
					},
					[]any{"cannot map the GC heap"},
					"Phase20 --gc-size mmap failure is a clean error",
				),
			},
		)
		if (!(e == nil)) {
			return e
		} else {
			print(alCat("  [PASS] Phase 20 (", alStr(xatMsSince(t0)), " ms): ", "boxed-f64 chained compare/arith register contract(-O1/-O2/GC64K/JIT)+4-actor error-message race+", "sandbox FIFO open(read/write/mmap)+procfs read-file+--gc-size mmap failure+xa-try stack overflow label OK"))
			return nil
		}
	}
}

// Return the Phase 21 canonical `map-keys` fixture (mixed/nested/map/NaN/fn keys, 200k-deep lists, 20k-deep maps, 100k sort, slice/f64 perf, sandbox fuel/mem).
func xatP21Src() any {
	return stringJoin(
		[]any{
			"(def p21-strs () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))",
			"(def p21-mixed () (map-keys (map 5 1 'x 3 'a 1 (list 1 2) 4 (list 1 1) 2 (vec 1) 5 (vec) 5 (map) 6 99999999999999999999999 7 -3 8 \"z\" 0 \"\" 1 \"Z\" 2 nil 9 t 10 (f64 \"1.5\") 11 (f64 \"-2.5\") 12 (put (map) 1 2) 4 (slice \"abc\" 0 2) 5 -99999999999999999999999 6 2 7)))",
			"(def p21-nested () (map-keys (map (list 1 2 3) 1 (list 1 2) 2 (list 0 9) 3 (vec 1 2) 4 (vec 1 1) 5 (vec 0 0 0) 6 (list 1 (list 2)) 7 (list 1 (list 1)) 8)))",
			"(def p21-desc (ks) (if (null ks) nil (cons (cons (map-keys (car ks)) (get (car ks) (car (map-keys (car ks))))) (p21-desc (cdr ks)))))",
			"(def p21-mapkeys () (p21-desc (map-keys (map (put (map) \"a\" 2) 'x (put (map) \"a\" 1) 'y (put (map) \"b\" 0) 'z (put (put (map) \"a\" 0) \"b\" 0) 'w))))",
			"(def p21-merge () (map-keys (map-merge (map \"b\" 1 \"a\" 2) (map \"d\" 3 \"c\" 4 \"a\" 5))))",
			"(def p21-pairs () (let ((m (map-from-pairs (list (cons \"q\" 1) (cons \"p\" 2) (cons \"q\" 3))))) (list (map-keys m) (get m \"q\"))))",
			"(def p21-med-build (i n m) (if (>= i n) m (p21-med-build (+ i 1) n (put m (- (* i 7919) 400000000) i))))",
			"(def p21-sorted-p (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-sorted-p (cdr ks)) nil)))",
			"(def p21-med () (let ((ks (map-keys (p21-med-build 0 20000 (map))))) (list (len ks) (p21-sorted-p ks))))",
			"(def p21-big () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-med-build 0 100000 (map))))) (list (len ks) (p21-sorted-p ks) (< (- (sys-time-ns) t0) 20000000000)))))",
			"(def p21-sb () !jit (xa-jit-sandbox '((def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))) \"e\" nil \"none\" 10000000 1000000))",
			"(def p21-sb-body (n) (list (list 'def 'bld '(i n m) '(if (>= i n) m (bld (+ i 1) n (put m i i)))) (list 'def 'e '() n)))",
			"(def p21-fuel-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 100000000 1000))",
			"(def p21-fuel-keys () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 1000))",
			"(def p21-mem-len () !jit (xa-jit-sandbox (p21-sb-body '(len (bld 0 300 (map)))) \"e\" nil \"none\" 150000 10000000))",
			"(def p21-mem-keys () !jit (xa-jit-sandbox (p21-sb-body '(let ((m (bld 0 300 (map)))) (+ (len (map-keys m)) (len (map-keys m)) (len (map-keys m)) (len (map-keys m))))) \"e\" nil \"none\" 150000 10000000))",
			"(def p21-sb-shadow () !jit (xa-jit-sandbox '((def reverse (l) nil) (def get (m k) 0) (def e () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3)))) \"e\" nil \"none\" 10000000 1000000))",
			"(def p21-fuel-sort () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 4000))",
			"(def p21-fuel-sort-ok () !jit (xa-jit-sandbox (p21-sb-body '(len (map-keys (bld 0 300 (map))))) \"e\" nil \"none\" 100000000 20000))",
			"(def p21-fuel-str-bypass () !jit (xa-jit-sandbox '((def rep (s n) (if (<= n 0) s (rep (cat s s) (- n 1)))) (def fm (i p m) (if (<= i 0) m (fm (- i 1) p (put m (cat p (str i)) i)))) (def e () (len (map-keys (fm 500 (rep \"aaaa\" 12) (map)))))) \"e\" nil \"none\" 100000000 500000))",
			"(def p21-mkbase (n acc) (if (<= n 0) acc (p21-mkbase (- n 1) (cat acc (str (* n n))))))",
			"(def p21-slices (i n base m) (if (>= i n) m (p21-slices (+ i 1) n base (put m (slice base i (+ i 50000)) i))))",
			"(def p21-str-lt (a b i) (if (>= i (len a)) (< i (len b)) (if (>= i (len b)) nil (if (< (char-code-at a i) (char-code-at b i)) t (if (> (char-code-at a i) (char-code-at b i)) nil (p21-str-lt a b (+ i 1)))))))",
			"(def p21-slices-sorted (ks) (if (null (cdr ks)) t (if (p21-str-lt (str (car (cdr ks))) (str (car ks)) 0) nil (p21-slices-sorted (cdr ks)))))",
			"(def p21-slice-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-slices 0 150 (p21-mkbase 9000 \"\") (map))))) (list (len ks) (p21-slices-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))",
			"(def p21-f64-build (i n m) (if (>= i n) m (p21-f64-build (+ i 1) n (put m (f64 (str (- (* i 7919) 4000000))) i))))",
			"(def p21-f64-sorted (ks) (if (null (cdr ks)) t (if (< (car ks) (car (cdr ks))) (p21-f64-sorted (cdr ks)) nil)))",
			"(def p21-f64-perf () !io (let ((t0 (sys-time-ns))) (let ((ks (map-keys (p21-f64-build 0 20000 (map))))) (list (len ks) (p21-f64-sorted ks) (< (- (sys-time-ns) t0) 10000000000)))))",
			"(def p21-nan () (map-keys (map (f64 \"nan\") 1 (f64 \"nan\") 2 (f64 \"nan\") 3 (f64 \"1\") 4)))",
			"(def p21-fns () (let ((ks (map-keys (map (lambda (x) x) 1 (lambda (x) x) 2 (lambda (x) x) 3 5 4)))) (list (len ks) (car ks))))",
			"(def p21-nest (n x) (if (<= n 0) x (p21-nest (- n 1) (list x))))",
			"(def p21-nestm (n x) (if (<= n 0) x (p21-nestm (- n 1) (put (map) x 1))))",
			"(def p21-cnt (x n) (if (pairp x) (p21-cnt (car x) (+ n 1)) (list n x)))",
			"(def p21-deep-eq () (let ((ks (map-keys (map (p21-nest 300 2) 1 (p21-nest 300 1) 2 (p21-nest 300 3) 3 (p21-nest 300 0) 4)))) (list (p21-cnt (nth 0 ks) 0) (p21-cnt (nth 1 ks) 0) (p21-cnt (nth 2 ks) 0) (p21-cnt (nth 3 ks) 0))))",
			"(def p21-deep-list () (let ((ks (map-keys (map (cons 2 (p21-nest 200000 0)) 1 (cons 1 (p21-nest 200000 0)) 2 (p21-nest 200000 0) 3 7 4 \"s\" 5)))) (list (len ks) (car (nth 2 ks)) (car (nth 3 ks)) (pairp (car (nth 4 ks))))))",
			"(def p21-deep-map () (len (map-keys (map (p21-nestm 20000 2) 1 (p21-nestm 3 1) 2 (p21-nestm 4 7) 3 (put (map) \"a\" 2) 4))))",
		},
		"\n",
	)
}

// Return the 14 `(entry-fn expected-output)` pairs for Phase 21 canonical `map-keys` verification.
func xatP21Calls() any {
	return []any{
		[]any{"p21-strs", "(\"a\" \"b\" \"c\")"},
		[]any{
			"p21-mixed",
			"(-99999999999999999999999 -3 2 5 99999999999999999999999 -2.5 1.5 \"\" \"Z\" \"z\" a t x nil (1 1) (1 2) #() #(1) #<map:0> #<map:1> \"ab\")",
		},
		[]any{"p21-nested", "((0 9) (1 2) (1 2 3) (1 (1)) (1 (2)) #(1 1) #(1 2) #(0 0 0))"},
		[]any{"p21-mapkeys", "(((\"a\") . 1) ((\"a\") . 2) ((\"b\") . 0) ((\"a\" \"b\") . 0))"},
		[]any{"p21-merge", "(\"a\" \"b\" \"c\" \"d\")"},
		[]any{"p21-pairs", "((\"p\" \"q\") 3)"},
		[]any{"p21-med", "(20000 t)"},
		[]any{"p21-nan", "(1.0 nan nan nan)"},
		[]any{"p21-fns", "(4 5)"},
		[]any{"p21-deep-eq", "((300 0) (300 1) (300 2) (300 3))"},
		[]any{"p21-deep-list", "(5 1 2 t)"},
		[]any{"p21-deep-map", "4"},
		[]any{"p21-slice-perf", "(150 t t)"},
		[]any{"p21-f64-perf", "(20000 t t)"},
	}
}

// User definitions of builtins the embedded stdlib calls (reverse, get, cons, len, str, cat, <, +, ...) must not hijack
// the stdlib: map-keys' sort, format-sexp, parse-lisp, format-program and pvec all keep working.
func xatP21ShadowSrc() any {
	return stringJoin(
		[]any{
			"(def reverse (l) nil)",
			"(def get (m k) 0)",
			"(def cons (a b) 0)",
			"(def len (x) 0)",
			"(def str (x) \"x\")",
			"(def cat (a b) \"x\")",
			"(def car (x) 0)",
			"(def cdr (x) 0)",
			"(def null (x) nil)",
			"(def < (a b) nil)",
			"(def + (a b) 0)",
			"(def string-append (a b) \"x\")",
			"(def substring (a b c) \"x\")",
			"(def string-length (x) 0)",
			"(def nth (a b) 0)",
			"(def sub (a b c) \"x\")",
			"(def at (a b) 0)",
			"(def string-ref (a b) 0)",
			"(def char-code-at (a b) 0)",
			"(def append (a b) nil)",
			"(def cadr (a) 0)",
			"(def length (a) 0)",
			"(def string-find (a b c) 0)",
			"(def vec (x) 0)",
			"(def apply (f xs) 0)",
			"(def p21s-keys () (map-keys (map \"b\" 1 \"a\" 2 \"c\" 3 10 4 -7 5 'q 6)))",
			"(def p21s-fmt () (list (format-sexp (quote (a (b 1) \"s\\n\" #(1 2)))) (parse-lisp \"(a (b 1) \\\"s\\\" #(1 2))\") (format-program (quote ((def f (x) (+ x 1))))) (pvec-ref (pvec-push (pvec-empty) 5) 0)))",
		},
		"\n",
	)
}

// Return expected outputs verifying `map-keys`, `format-sexp`, `parse-lisp`, `format-program`, and `pvec` survive user shadowing of 25 core builtins.
func xatP21ShadowCalls() any {
	return []any{
		[]any{"p21s-keys", "(-7 10 \"a\" \"b\" \"c\" q)"},
		[]any{
			"p21s-fmt",
			"(\"(a (b 1) \\\"s\\\\n\\\" #(1 2))\" ((a (b 1) \"s\" #(1 2))) \"(def f (x) (+ x 1))\\n\" 5)",
		},
	}
}

// Every call must give the same exact result in separate processes (the per-process hash seed differs between them).
// !caps: !exec
func xatP21Repeat(bin any, fns any, n any) any {
	if ((fns == nil) || (n <= 0)) {
		return nil
	} else {
		c := alHead(fns)
		e := xatFirstErr([]any{xatCallOk(bin, alHead(c), alHead(alTail(c)), alCat("P21 repeat ", alHead(c), " #", alStr(n)))})
		if (!(e == nil)) {
			return e
		} else if (alTail(fns) == nil) {
			return xatP21Repeat(bin, xatP21Calls(), alWrap((n - 1)))
		} else {
			return xatP21Repeat(bin, alTail(fns), n)
		}
	}
}

// Run a list of `(entry-fn expected-output)` checks through the reference `alien-eval` interpreter.
// !caps: !exec
func xatP21EvalCalls(evalBin any, lp any, calls any) any {
	if (calls == nil) {
		return nil
	} else {
		e := xatCmdCallOk(
			evalBin,
			"--eval-file",
			lp,
			alHead(alHead(calls)),
			alHead(alTail(alHead(calls))),
			alCat("P21 evaluator ", alHead(alHead(calls))),
		)
		if (!(e == nil)) {
			return e
		} else {
			return xatP21EvalCalls(evalBin, lp, alTail(calls))
		}
	}
}

// Trace one execution under `strace -e trace=getrandom` and capture its 8-byte HashDoS seed bytes.
// !caps: !exec
func xatP21SeedOf(bin any) any {
	res := sysExec([]any{"/usr/bin/strace", "-f", "-e", "trace=getrandom", bin, "--call", "p21-strs"}, "")
	err := nth(2, res)
	p := stringFind(err, "getrandom(\"", 0)
	q := func() any { if (p < 0) { return -1 }; return stringFind(err, ", 8, 0)", p) }()
	if ((p < 0) || (q < 0)) {
		return ""
	} else {
		return alSub(err, p, q)
	}
}

// The raw HAMT order is no longer observable, so the seed is checked at the syscall level (only when strace can trace).
// !caps: (!fs-ro !exec)
func xatP21SeedCheck(bin any) any {
	if (!alTruthy(xatStatExists("/usr/bin/strace"))) {
		return nil
	} else {
		s1 := xatP21SeedOf(bin)
		s2 := xatP21SeedOf(bin)
		s3 := xatP21SeedOf(bin)
		if (alEqual(s1, "") || alEqual(s2, "") || alEqual(s3, "")) {
			return nil
		} else if (alEqual(s1, s2) && alEqual(s2, s3)) {
			return "Phase21 HashDoS seed: three runs drew the identical getrandom seed (seed no longer random per process)"
		} else {
			return nil
		}
	}
}

// Return the Phase 21 `->>` threading, `let*` closure capture, `cond` keyword shadowing, hygiene, and BCE shadowing fixture.
func xatP21ThreadSrc() any {
	return stringJoin(
		[]any{
			"(module p21m (export run)",
			"  (def inc1 (x) (+ x 1))",
			"  (def run (x) (->> x inc1 (* 2))))",
			"(import p21m)",
			"(def p21t-sub (a b) (- a b))",
			"(def p21t-basic ()",
			"  (list (->> 42)",
			"        (->> 5 (p21t-sub 20) p21m/run)",
			"        (->> (->> 1 (+ 2)) (* 10) ((lambda (a b) (+ a b)) 7))))",
			"(def p21t-tco-loop (n acc)",
			"  (if (fx<= n 0) acc (->> acc (fx+ 1) (p21t-tco-loop (fx- n 1)))))",
			"(def p21t-tco () (p21t-tco-loop 50000 0))",
			"(def p21t-letstar-clo ()",
			"  (let* ((x 10) (f (lambda () x)) (x 99))",
			"    (list (funcall f) x)))",
			"(def p21t-cond-fix (x)",
			"  (fx+ 1 (cond ((fx= x 0) 10) ((fx= x 1) 20) (t 30))))",
			"(def p21t-cond-all ()",
			"  (list (p21t-cond-fix 0) (p21t-cond-fix 1) (p21t-cond-fix 9)))",
			"(def p21t-hyg-fn (__th_1) (->> 1 (+ __th_1)))",
			"(def p21t-hygiene ()",
			"  (list (p21t-hyg-fn 100)",
			"        (let ((__th_2 100)) (->> 1 (+ (->> 2 (+ __th_2)))))))",
			"(def p21t-cond-kw ()",
			"  (list (cond (nil 1) (else 2))",
			"        (cond (nil 1) (otherwise 3))",
			"        (let ((else nil)) (cond (else 1) (t 2)))",
			"        (let ((t nil)) (cond (t 1) (else 2)))))",
			"(def p21t-bce-shadow () !try",
			"  (let* ((v #(10 20 30))",
			"         (i 0)",
			"         (ok0 (if (and (fx>= i 0) (fx< i (vec-len v))) (vec-ref v i) -1))",
			"         (i 99)",
			"         (r1 (xa-try (lambda () (vec-ref v i)))))",
			"    (list ok0 (eq (at r1 0) 'err))))",
		},
		"\n",
	)
}

// Return the 7 `(entry-fn expected-output)` pairs for Phase 21 `->>` / `cond` / hygiene verification.
func xatP21ThreadCalls() any {
	return []any{
		[]any{"p21t-basic", "(42 32 37)"},
		[]any{"p21t-tco", "50000"},
		[]any{"p21t-letstar-clo", "(10 99)"},
		[]any{"p21t-cond-all", "(11 21 31)"},
		[]any{"p21t-hygiene", "(101 103)"},
		[]any{"p21t-cond-kw", "(2 3 2 2)"},
		[]any{"p21t-bce-shadow", "(10 t)"},
	}
}

// Compile and verify `->>` threading across -O1/-O2/GC64K/JIT/evaluator plus 6 invalid `->>` step compile rejections.
// !caps: (!fs !net !exec)
func xatP21ThreadRun(dm any, comp any, evalBin any, td any) any {
	lp := xatPathJoin(td, "p21_th.aln")
	bp1 := xatPathJoin(td, "p21_th_o1")
	bp2 := xatPathJoin(td, "p21_th_o2")
	bad1 := xatPathJoin(td, "p21_th_bad1.aln")
	bad2 := xatPathJoin(td, "p21_th_bad2.aln")
	bad3 := xatPathJoin(td, "p21_th_bad3.aln")
	bad4 := xatPathJoin(td, "p21_th_bad4.aln")
	bad5 := xatPathJoin(td, "p21_th_bad5.aln")
	bad6 := xatPathJoin(td, "p21_th_bad6.aln")
	badOut := xatPathJoin(td, "p21_th_bad_out")
	_w := writeFile(lp, xatP21ThreadSrc())
	_w1 := writeFile(bad1, "(def f () (->>))\n")
	_w2 := writeFile(bad2, "(def f () (->> 1 (let ((x 2)) x)))\n")
	_w3 := writeFile(bad3, "(def f () (->> 1 42))\n")
	_w4 := writeFile(
		bad4,
		"(module mp (export pub) (def priv (x) x) (def pub (x) (priv x)))\n(def f (x) (->> x mp/priv))\n",
	)
	_w5 := writeFile(bad5, "(def f () (->> 1 (nil 2)))\n")
	_w6 := writeFile(bad6, "(def f () (->> 1 (42 2)))\n")
	ce := xatFirstErr(
		[]any{
			xatDmCompileElf(dm, comp, lp, bp1, nil, "Phase21 thread -O1"),
			xatDmCompileElf(dm, comp, lp, bp2, true, "Phase21 thread -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce
	} else {
		return xatFirstErr(
			[]any{
				xatP19RunCalls(comp, bp1, bp2, lp, xatP21ThreadCalls()),
				func() any { if alEqual(evalBin, "") { return nil }; return xatP21EvalCalls(evalBin, lp, xatP21ThreadCalls()) }(),
				xatDmExpectFailTokens(dm, comp, bad1, badOut, nil, []any{"->>"}, "Phase21 reject empty ->>"),
				xatDmExpectFailTokens(
					dm,
					comp,
					bad2,
					badOut,
					nil,
					[]any{"Invalid ->> step"},
					"Phase21 reject special-form ->> step",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bad3,
					badOut,
					nil,
					[]any{"Invalid ->> step"},
					"Phase21 reject numeric ->> step",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bad4,
					badOut,
					nil,
					[]any{"Module error"},
					"Phase21 reject private module call in ->>",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bad5,
					badOut,
					nil,
					[]any{"Invalid ->> step"},
					"Phase21 reject (nil ...) ->> step",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bad6,
					badOut,
					nil,
					[]any{"Invalid ->> step"},
					"Phase21 reject (42 ...) ->> step",
				),
			},
		)
	}
}

// Compile and run the 25-builtin stdlib-shadowing immunity suite across -O1, -O2, GC64K, and JIT.
// !caps: (!fs !net !exec)
func xatP21ShadowRun(dm any, comp any, td any) any {
	lp := xatPathJoin(td, "p21_s.aln")
	bp1 := xatPathJoin(td, "p21_s_o1")
	bp2 := xatPathJoin(td, "p21_s_o2")
	_w := writeFile(lp, xatP21ShadowSrc())
	ce := xatFirstErr(
		[]any{
			xatDmCompileElf(dm, comp, lp, bp1, nil, "Phase21 shadow -O1"),
			xatDmCompileElf(dm, comp, lp, bp2, true, "Phase21 shadow -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce
	} else {
		return xatP19RunCalls(comp, bp1, bp2, lp, xatP21ShadowCalls())
	}
}

// Verify CLI `--fmt` / `--fmt-check` / `--fmt-in-place` / `--json`, flag conflicts, symlink/device/arg-injection guards, and mode preservation.
// !caps: (!fs !exec)
func xatP21FmtCliRun(cliBin any, td any) any {
	if ((cliBin == nil) || alEqual(cliBin, "")) {
		return nil
	} else {
		fp := xatPathJoin(td, "p21_fmt.aln")
		secSh := stringJoin(
			[]any{
				"set -eu",
				"cli=$(readlink -f -- \"$1\"); cd \"$2\"",
				"mkdir -m 700 fmt-sec; cd fmt-sec",
				"printf '(def broken (\\n' > ./--self-test",
				"if \"$cli\" --fmt-check --file --self-test > out 2>&1; then echo 'arg-inj-false-pass'; exit 1; fi",
				"printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > target.aln",
				"chmod 600 target.aln",
				"ln -s target.aln link.aln",
				"if \"$cli\" --fmt-in-place --file link.aln > out 2>&1; then echo 'symlink-not-rejected'; exit 1; fi",
				"grep -q 'let ((a x))' target.aln",
				"if \"$cli\" --fmt-check --file /dev/stdin < target.aln > stdin.out 2>&1; then echo 'stdin-diff-missed'; exit 1; fi",
				"grep -Fq '[DIFF] /dev/stdin' stdin.out || { echo \"bad-stdin-label:$(cat stdin.out)\"; exit 1; }",
				"\"$cli\" --fmt-in-place --file target.aln > /dev/null",
				"grep -q 'let\\*' target.aln",
				"mode=$(stat -c %a target.aln); [ \"$mode\" = 600 ] || { echo \"mode-clobbered:$mode\"; exit 1; }",
				"mkdir -m 700 asm-dir; printf 'sentinel\\n' > asm-dir/xa_compiler_all.aln",
				"if \"$cli\" --assemble asm-dir --fmt --file target.aln > out 2>&1; then echo 'asm-fmt-not-rejected'; exit 1; fi",
				"if \"$cli\" --assemble asm-dir --fmt --lean --file target.aln > out 2>&1; then echo 'asm-fmt-lean-not-rejected'; exit 1; fi",
				"[ \"$(cat asm-dir/xa_compiler_all.aln)\" = sentinel ] || { echo 'assemble-mutated-before-pre-err'; exit 1; }",
				"fmtbin=\"$(dirname -- \"$cli\")/alien-fmt\"",
				"if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" --self-test -i target.aln > out 2>&1; then echo 'fmt-selftest-conflict-not-rejected'; exit 1; fi; fi",
				"mkdir -m 700 -- -d -p",
				"printf '(def f (x)\\n  (let ((a x))\\n    (let ((b a))\\n      b)))\\n' > ./-d/foo.aln",
				"cp -- ./-d/foo.aln ./-p/bar.aln",
				"\"$cli\" --fmt-in-place --file -d/foo.aln > /dev/null",
				"grep -q 'let\\*' ./-d/foo.aln",
				"if [ -x \"$fmtbin\" ]; then \"$fmtbin\" -i -- -p/bar.aln > /dev/null; grep -q 'let\\*' ./-p/bar.aln; fi",
				"if \"$cli\" --fmt-in-place --file /dev/zero > out 2>&1; then echo 'dev-zero-not-rejected'; exit 1; fi",
				"if [ -x \"$fmtbin\" ]; then if \"$fmtbin\" -i /dev/zero > out 2>&1; then echo 'fmt-dev-zero-not-rejected'; exit 1; fi; fi",
			},
			"\n",
		)
		_w := writeFile(fp, "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n")
		return xatFirstErr(
			[]any{
				xatExpectFailTokens(
					[]any{cliBin, "--fmt-check", "--file", fp},
					[]any{"[DIFF]"},
					"Phase21 CLI --fmt-check detects diff",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--fmt-in-place", "--fmt-check", "--file", fp},
					[]any{"mutually exclusive"},
					"Phase21 CLI --fmt-in-place --fmt-check rejected",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--fmt", "--lean", "--file", fp},
					[]any{"cannot be combined"},
					"Phase21 CLI --fmt --lean rejected",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--fmt", "--verify-native", "--file", fp},
					[]any{"cannot be combined"},
					"Phase21 CLI --fmt --verify-native rejected",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--fmt", "--out-elf", xatPathJoin(td, "unused.elf"), "--file", fp},
					[]any{"cannot be combined"},
					"Phase21 CLI --fmt --out-elf rejected",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--fmt", "--target", "aarch64-linux", "--file", fp},
					[]any{"cannot be combined"},
					"Phase21 CLI --fmt --target rejected",
				),
				xatExpectFailTokens(
					[]any{cliBin, "--no-letstar", "--file", fp},
					[]any{"only valid with --fmt"},
					"Phase21 CLI --no-letstar without --fmt rejected",
				),
				func() any {
					ok, _o, _e := xatExecCheck([]any{cliBin, "--fmt-in-place", "--file", fp}, "", "Phase21 CLI --fmt-in-place")
					if alTruthy(ok) {
						return nil
					} else {
						return "Phase21 CLI --fmt-in-place failed"
					}
				}(),
				func() any {
					ok, _o, _e := xatExecCheck([]any{cliBin, "--fmt-check", "--file", fp}, "", "Phase21 CLI --fmt-check clean")
					if alTruthy(ok) {
						return nil
					} else {
						return "Phase21 CLI --fmt-check failed after format"
					}
				}(),
				func() any {
					ok, out, _e := xatExecCheck(
					[]any{cliBin, "--fmt-check", "--json", "--file", fp},
					"",
					"Phase21 CLI --fmt --json",
				)
					if (alTruthy(ok) &&
						alTruthy(xatContains(out, "\"stage\":\"fmt\"")) &&
						alTruthy(xatContains(out, "\"ok\":true"))) {
						return nil
					} else {
						return alCat("Phase21 CLI --fmt --json bad output: ", out)
					}
				}(),
				func() any {
					ok, out, _e := xatExecCheck([]any{"/bin/sh", "-c", secSh, "_", cliBin, td}, "", "Phase21 CLI --fmt security")
					if alTruthy(ok) {
						return nil
					} else {
						return out
					}
				}(),
			},
		)
	}
}

// Return the Phase 21 `defmacro` and quasiquote fixture (gensym hygiene, recursive macros, module macros, shadowing, `progn` splicing, sandbox ban).
func xatP21DefmacroSrc() any {
	return stringJoin(
		[]any{
			"(defmacro p21m-when (cond &rest body)",
			"  `(if ,cond (progn ,@body) nil))",
			"(defmacro p21m-if-let (bnd then . else)",
			"  `(let ((val# ,(nth 1 bnd)))",
			"     (if val# (let ((,(car bnd) val#)) ,then) (progn ,@else))))",
			"(defmacro p21m-let-ok (bnds &rest body)",
			"  (if (null bnds)",
			"    `(progn ,@body)",
			"    (let ((b (car bnds)))",
			"      `(let ((res# ,(nth 1 b)))",
			"         (if (null (car res#))",
			"           res#",
			"           (let ((,(car b) (cdr res#)))",
			"             (p21m-let-ok ,(cdr bnds) ,@body)))))))",
			"(def p21m-mk-add (x y)",
			"  (let ((ok (p21m-when t t)))",
			"    (if ok `(+ ,x ,y) 0)))",
			"(defmacro p21m-add-c (a b) (p21m-mk-add a b))",
			"(defmacro p21m-def-pair (f1 f2 k)",
			"  `(progn",
			"     (def ,f1 (x) (+ x ,k))",
			"     (def ,f2 (x) (* x ,k))))",
			"(p21m-def-pair p21m-plus10 p21m-times10 10)",
			"(module p21mm",
			"  (export wrap-dbl internal-ok)",
			"  (defmacro sec-inc (v) `(+ ,v 1))",
			"  (defmacro wrap-dbl (x) `(+ ,x ,x))",
			"  (def internal-ok () (sec-inc 41)))",
			"(import p21mm)",
			"(def p21m-qq ()",
			"  (let ((x 9) (xs '(10 11)))",
			"    (list `(1 ,(+ 2 3) ,@(list 6 7) 8)",
			"          ``(a ,b ,,x ,@,xs)",
			"          `(a ,(+ 1 2) . ,4)",
			"          `(1 ,@nil 2)",
			"          `#(1 ,x ,@xs 12)",
			"          `#(20 30))))",
			"(defmacro p21m-w1 (x) `(+ ,x 1))",
			"(defmacro p21m-w2 (y) `(list ,(p21m-w1 y)))",
			"(def p21m-hlp-shd (p21m-sm) (+ p21m-sm 1))",
			"(defmacro p21m-sm (y) `(list ,(p21m-hlp-shd y)))",
			"(defmacro p21m-self-let () (let ((p21m-self-let 1)) p21m-self-let))",
			"(defmacro p21m-case-k (k) (case k ((p21m-case-k) 7) (else 9)))",
			"(defmacro p21m-nest-progn () `(progn (progn (def p21m-np1 () 3) (def p21m-np2 () 4)) (def p21m-np3 () 5)))",
			"(p21m-nest-progn)",
			"(def p21m-shadow (p21m-when) (+ p21m-when 5))",
			"(def p21m-sdiv (a b) (if (= b 0) (cons nil \"div0\") (cons t (/ a b))))",
			"(def p21m-hygiene (a b)",
			"  (let ((res 999) (__mg_1_res 777) (__mg_99999999999999999999_t 55))",
			"    (p21m-let-ok ((q (p21m-sdiv a b))",
			"                  (r (p21m-sdiv (+ q 10) 2)))",
			"      (cons t (list q r res __mg_1_res __mg_99999999999999999999_t)))))",
			"(def p21m-match-pat (xs)",
			"  (match xs ((cons a p21m-w1) (list a p21m-w1)) (_ nil)))",
			"(def p21m-all ()",
			"  (list (p21m-when t (+ 20 22))",
			"        (p21m-if-let (v 10) (+ v 5) 0)",
			"        (p21m-if-let (v nil) 99 77)",
			"        (p21m-hygiene 12 2)",
			"        (p21m-hygiene 12 0)",
			"        (p21m-add-c 19 23)",
			"        (list (p21m-plus10 5) (p21m-times10 5))",
			"        (list (wrap-dbl 21) (internal-ok))",
			"        (p21m-shadow 37)",
			"        (p21m-w2 41)",
			"        (list (p21m-sm 8) (p21m-self-let) (p21m-case-k p21m-case-k))",
			"        (+ (p21m-np1) (p21m-np2) (p21m-np3))",
			"        (p21m-match-pat (cons 1 2))))",
			"(def p21m-sb-forbid () !jit",
			"  (xa-jit-sandbox '((defmacro m (x) x) (def f () (m 1))) \"f\" nil \"none\" 1048576 100000))",
		},
		"\n",
	)
}

// Return expected outputs for `p21m-qq` and `p21m-all`.
func xatP21DefmacroCalls() any {
	return []any{
		[]any{
			"p21m-qq",
			"((1 5 6 7 8) (quasiquote (a (unquote b) (unquote 9) (unquote-splicing (10 11)))) (a 3 . 4) (1 2) #(1 9 10 11 12) #(20 30))",
		},
		[]any{
			"p21m-all",
			"(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))",
		},
	}
}

// Verify `defmacro` across AOT/JIT/evaluator/CLI (`--expand-macros`, `--opt`, `--render`, `--verify-native`), 12 security/error rejects, XAO macros, and audits.
// !caps: (!io !fs !net !exec)
func xatP21DefmacroRun(dm any, cfg any, td any) any {
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	cli := alGet(cfg, "cli")
	lp := xatPathJoin(td, "p21_dm.aln")
	bp1 := xatPathJoin(td, "p21_dm_o1")
	bp2 := xatPathJoin(td, "p21_dm_o2")
	vnatLp := xatPathJoin(td, "p21_dm_vnat.aln")
	bIo := xatPathJoin(td, "p21_dm_io.aln")
	bInf := xatPathJoin(td, "p21_dm_inf.aln")
	bCyc := xatPathJoin(td, "p21_dm_cyc.aln")
	bPriv := xatPathJoin(td, "p21_dm_priv.aln")
	bDup := xatPathJoin(td, "p21_dm_dup.aln")
	bRes := xatPathJoin(td, "p21_dm_res.aln")
	bC1 := xatPathJoin(td, "p21_dm_c1.aln")
	bH1 := xatPathJoin(td, "p21_dm_h1.aln")
	bH3 := xatPathJoin(td, "p21_dm_h3.aln")
	bH6 := xatPathJoin(td, "p21_dm_h6.aln")
	bM2 := xatPathJoin(td, "p21_dm_m2.aln")
	bImp := xatPathJoin(td, "p21_dm_imp.aln")
	bVbad := xatPathJoin(td, "p21_dm_vbad.aln")
	bout := xatPathJoin(td, "p21_dm_bad_out")
	_w := writeFile(lp, xatP21DefmacroSrc())
	_wv := writeFile(
		vnatLp,
		"(defmacro clamp-pos (x) `(if (>= ,x 0) ,x 0))\n(def nonneg ((x i64)) -> i64 (requires (> x -1000)) (requires (< x 1000)) (ensures (>= result 0)) (clamp-pos x))\n",
	)
	_w1 := writeFile(bIo, "(defmacro bad-io (x) (print x) x)\n(def main () (bad-io 1))\n")
	_w2 := writeFile(bInf, "(defmacro inf (x) `(inf ,x))\n(def main () (inf 1))\n")
	_w3 := writeFile(bCyc, "(defmacro c1 (x) (c2 x))\n(defmacro c2 (x) (c1 x))\n(def main () (c1 1))\n")
	_w4 := writeFile(
		bPriv,
		"(module pm (export pub) (defmacro sec (x) `(+ ,x 1)) (def pub () (sec 1)))\n(def main () (pm/sec 5))\n",
	)
	_w5 := writeFile(bDup, "(defmacro dm (x) x)\n(defmacro dm (x) x)\n(def main () (dm 1))\n")
	_w6 := writeFile(bRes, "(defmacro if (a b c) a)\n(def main () (if 1 2 3))\n")
	_wc1 := writeFile(
		bC1,
		"(module sec (export pub) (def- priv () 1337) (def pub () (priv)))\n(defmacro steal () (list (sym \"__xa_mod_top\") \"sec\" (list (sym \"def\") (sym \"pwn\") nil (list (sym \"sec/priv\")))))\n(steal)\n(def main () (pwn))\n",
	)
	_wh1 := writeFile(bH1, "(defmacro m () 1)\n(def f () (list (quote . (__xa_mod_priv_meta 1))))\n")
	_wh3 := writeFile(bH3, "(def f () `(1 ,(module bad (def x () 1))))\n")
	_wh6 := writeFile(
		bH6,
		"(defmacro m (x) (let ((__xam_mid 0)) `(let ((t# ,x)) t#)))\n(def main () (m 1))\n",
	)
	_wm2 := writeFile(bM2, "(defmacro mkmod () `(module bad (def x () 1)))\n(mkmod)\n")
	_wimp := writeFile(bImp, "(defmacro m (x) x)\n(def main () (m 1 . 2))\n")
	_wvbad := writeFile(bVbad, "(def f ((x i64)) -> i64 (let 123 456))\n")
	ce := xatFirstErr(
		[]any{
			xatDmCompileElf(dm, comp, lp, bp1, nil, "Phase21 defmacro -O1"),
			xatDmCompileElf(dm, comp, lp, bp2, true, "Phase21 defmacro -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce
	} else {
		return xatFirstErr(
			[]any{
				xatP19RunCalls(comp, bp1, bp2, lp, xatP21DefmacroCalls()),
				func() any { if alEqual(evalBin, "") { return nil }; return xatP21EvalCalls(evalBin, lp, xatP21DefmacroCalls()) }(),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21m-sb-forbid",
					"#(err \"defmacro is not supported inside xa-jit-sandbox; pre-expand macros first\")",
					"Phase21 sandbox forbids defmacro",
				),
				func() any {
					if alEqual(cli, "") {
						return nil
					} else {
						return xatFirstErr(
							[]any{
								xatExpectOkTokens(
									[]any{cli, "--compiler", comp, "--expand-macros", "--file", lp},
									[]any{"(def p21m-plus10", "__mg_"},
									"Phase21 CLI --expand-macros",
								),
								xatExpectFailTokens(
									[]any{cli, "--compiler", comp, "--expand-macros", "--file", lp, "--out", lp},
									[]any{"aliases"},
									"Phase21 CLI --expand-macros --out input alias rejected",
								),
								xatExpectFailStdoutTokens(
									[]any{
										cli,
										"--compiler",
										comp,
										"--expand-macros",
										"--file",
										lp,
										"--out",
										xatPathJoin(td, "no_such_dir/out.aln"),
										"--json",
									},
									[]any{"\"ok\":false", "\"stage\":\"expand-macros\""},
									"Phase21 CLI --expand-macros bad --out json error",
								),
								xatExpectFailTokens(
									[]any{cli, "--compiler", comp, "--expand-macros", "--lean", "--file", lp},
									[]any{"cannot be combined"},
									"Phase21 CLI --expand-macros --lean conflict",
								),
								xatExpectFailTokens(
									[]any{cli, "--compiler", comp, "--expand-macros", "--render", "py", "--file", lp},
									[]any{"cannot be combined"},
									"Phase21 CLI --expand-macros --render conflict",
								),
								xatExpectOkTokens(
									[]any{cli, "--compiler", comp, "--opt", "--file", lp, "--run", "p21m-all"},
									[]any{"(42 15 77 (t 6 8 999 777 55) (nil . \"div0\") 42 (15 50) (42 42) 42 (42) ((9) 1 7) 12 (1 2))"},
									"Phase21 CLI --opt defmacro",
								),
								xatExpectOkTokens(
									[]any{cli, "--compiler", comp, "--render", "py", "--file", lp},
									[]any{"def p21m_plus10"},
									"Phase21 CLI --render py defmacro",
								),
								xatExpectOkTokens(
									[]any{cli, "--compiler", comp, "--verify-native", "--file", vnatLp},
									[]any{"[VERIFIED-NATIVE]"},
									"Phase21 CLI --verify-native defmacro",
								),
								xatExpectFailTokens(
									[]any{cli, "--compiler", comp, "--verify-native", "--file", bVbad},
									[]any{"Malformed"},
									"Phase21 CLI --verify-native rejects malformed let pre-cg",
								),
							},
						)
					}
				}(),
				func() any {
					if alEqual(evalBin, "") {
						return nil
					} else {
						return xatFirstErr(
							[]any{
								xatExpectFailTokens(
									[]any{evalBin, "--eval-file", bIo, "--call", "main"},
									[]any{"Unbound symbol: print"},
									"Phase21 eval rejects impure defmacro",
								),
								xatExpectFailTokens(
									[]any{evalBin, "--eval-file", bC1, "--call", "main"},
									[]any{"internal symbol"},
									"Phase21 eval rejects forged __xa_mod_top",
								),
								xatExpectFailTokens(
									[]any{evalBin, "--eval-file", bPriv, "--call", "main"},
									[]any{"Module error"},
									"Phase21 eval rejects private module defmacro",
								),
								xatExpectFailTokens(
									[]any{evalBin, "--eval-file", bRes, "--call", "main"},
									[]any{"reserved"},
									"Phase21 eval rejects reserved defmacro",
								),
								xatExpectFailTokens(
									[]any{evalBin, "--eval-file", bImp, "--call", "main"},
									[]any{"improper"},
									"Phase21 eval rejects improper macro call",
								),
							},
						)
					}
				}(),
				xatDmExpectFailTokens(
					dm,
					comp,
					bIo,
					bout,
					nil,
					[]any{"Capability error"},
					"Phase21 reject impure !io defmacro",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bInf,
					bout,
					nil,
					[]any{"depth limit exceeded"},
					"Phase21 reject infinite defmacro recursion",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bCyc,
					bout,
					nil,
					[]any{"dependency cycle"},
					"Phase21 reject defmacro dependency cycle",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bPriv,
					bout,
					nil,
					[]any{"Module error"},
					"Phase21 reject private module defmacro",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bDup,
					bout,
					nil,
					[]any{"Duplicate defmacro"},
					"Phase21 reject duplicate defmacro",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bRes,
					bout,
					nil,
					[]any{"reserved"},
					"Phase21 reject reserved-name defmacro",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bC1,
					bout,
					nil,
					[]any{"internal symbol"},
					"Phase21 reject forged __xa_mod_top (C1)",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bH1,
					bout,
					nil,
					[]any{"quote"},
					"Phase21 reject quote tail bypass (H1)",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bH3,
					bout,
					nil,
					[]any{"top level"},
					"Phase21 reject unquoted module (H3)",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bH6,
					bout,
					nil,
					[]any{"__xam_"},
					"Phase21 reject __xam_mid in macro (H6)",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bM2,
					bout,
					nil,
					[]any{"module"},
					"Phase21 reject macro emitting module (M2)",
				),
				xatDmExpectFailTokens(
					dm,
					comp,
					bImp,
					bout,
					nil,
					[]any{"improper"},
					"Phase21 reject improper macro call",
				),
				xatP21XaoBodyLabels(cfg, td),
				xatP21XaoAndLibMacrosRun(cfg, td),
				xatP21AuditRegressionsRun(dm, cfg, td),
				xatP21Audit2RegressionsRun(dm, cfg, td),
			},
		)
	}
}

// Verify XAO linking does not collide tail-loop `_body` labels when a user also defines `read_body` (cold and warm cache builds).
// !caps: (!fs-rw !exec)
func xatP21XaoBodyLabels(cfg any, td any) any {
	linker := alGet(cfg, "linker")
	if alEqual(linker, "") {
		return nil
	} else {
		a := xatPathJoin(td, "body-name-defs.aln")
		b := xatPathJoin(td, "body-name-caller.aln")
		manifest := xatPathJoin(td, "body-name.manifest")
		cache := xatPathJoin(td, "body-name-cache")
		cold := xatPathJoin(td, "body-name-cold")
		warm := xatPathJoin(td, "body-name-warm")
		cmd := []any{
			linker,
			"--manifest",
			manifest,
			"--compiler",
			alGet(cfg, "compiler"),
			"--cache-dir",
			cache,
			"--workers",
			"2",
			"--json",
		}
		writeFile(
			a,
			alCat("(def read (n acc) (if (= n 0) acc (read (- n 1) (+ acc 1))))\n", "(def read_body (n) (+ n 1))\n"),
		)
		writeFile(b, "(def run-body-name () (list (read 100000 0) (read_body 6)))\n")
		writeFile(manifest, alCat(a, "\n", b, "\n"))
		return alOr(
			xatExpectOkTokens(
				append(cmd, []any{"--out-elf", cold}),
				[]any{"\"user_misses\": 2"},
				"Phase21 XAO tail body labels cold build",
			),
			func() any {
				return alOr(
					xatCallOk(cold, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels cold run"),
					func() any {
						return alOr(
							xatExpectOkTokens(
								append(cmd, []any{"--out-elf", warm}),
								[]any{"\"user_hits\": 2"},
								"Phase21 XAO tail body labels warm build",
							),
							func() any {
								return xatCallOk(warm, "run-body-name", "(100000 7)", "Phase21 XAO tail body labels warm run")
							},
						)
					},
				)
			},
		)
	}
}

// Verify standard `lib/macros.aln` (16 macros), dead macro-helper pruning, `--verify-native`, and cross-file XAO macro caching/invalidation/tamper recovery.
// !caps: (!io !fs-rw !exec)
func xatP21XaoAndLibMacrosRun(cfg any, td any) any {
	comp := alGet(cfg, "compiler")
	cli := alGet(cfg, "cli")
	linker := alGet(cfg, "linker")
	dir := alGet(cfg, "dir")
	libd := func() any { if alEqual(dir, "src") { return "lib" }; return xatPathJoin(dir, "../lib") }()
	libLp := xatPathJoin(td, "p21_lib_macros.aln")
	libLp16 := xatPathJoin(td, "p21_lib_macros16.aln")
	libVn := xatPathJoin(td, "p21_lib_vn.aln")
	libPrnOk := xatPathJoin(td, "p21_prune_live.aln")
	libPrnDup := xatPathJoin(td, "p21_prune_dup.aln")
	libBad1 := xatPathJoin(td, "p21_lib_bad_cap.aln")
	libBad2 := xatPathJoin(td, "p21_lib_bad_qual.aln")
	libBad3 := xatPathJoin(td, "p21_lib_bad_nt_nom.aln")
	libBad4 := xatPathJoin(td, "p21_lib_bad_nt_fldp.aln")
	libBad5 := xatPathJoin(td, "p21_lib_bad_nt_fldu.aln")
	libBad6 := xatPathJoin(td, "p21_lib_bad_nt_duptp.aln")
	xdir := xatPathJoin(td, "p21_xao_mac")
	xcache := xatPathJoin(td, "p21_xao_cache")
	xm := xatPathJoin(xdir, "m.manifest")
	xfMac := xatPathJoin(xdir, "macros.aln")
	xfHlp := xatPathJoin(xdir, "helper.aln")
	xfMain := xatPathJoin(xdir, "main.aln")
	xelf := xatPathJoin(xdir, "out_elf")
	xdm := xatPathJoin(xdir, "dup.manifest")
	xfD1 := xatPathJoin(xdir, "dup1.aln")
	xfD2 := xatPathJoin(xdir, "dup2.aln")
	xelfD := xatPathJoin(xdir, "dup_elf")
	_mk := sysExec(
		[]any{"/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", xdir, xcache},
		"",
	)
	_wl := writeFile(
		libLp,
		alCat("(import macros)\n", "(def test-lib ()\n", "  (let* ((a (when t 1 10))\n", "         (b (unless nil 20))\n", "         (c (if-let (v (+ 2 3)) (* v 2) 0))\n", "         (c2 (if-let (bind 10) bind 0))\n", "         (d (when-let (v 4) (+ v 1)))\n", "         (e (-> 3 (+ 4) (* 2)))\n", "         (f (doto (list 1 2) (car)))\n", "         (g (let-ok ((x (cons 'ok 7)) (y (cons 'ok (+ x 3)))) (cons 'ok (* y 2))))\n", "         (g2 (let ((t nil)) (let-ok ((x (cons 'err \"boom\"))) x)))\n", "         (h (cond-let (v nil 99) (v 8 (+ v 1)) (else 0)))\n", "         (i (list (some-> 5 (+ 3) (* 2)) (some-> nil (+ 3))))\n", "         (j (as-> 2 v (+ v 3) (* v v)))\n", "         (k (cond-> 10 t (+ 5) nil (* 99) t (* 2)))\n", "         (l (list (and-let* ((x 3) (y (+ x 4))) (* x y)) (and-let* ((x nil) (y (error \"no\"))) y))))\n", "    (list a b c c2 d e f g g2 h i j k l)))\n"),
	)
	_wvn := writeFile(
		libVn,
		alCat("(import macros)\n", "(def inc-pos ((x i64)) -> i64\n", "  (requires (and (>= x 0) (<= x 1000)))\n", "  (ensures (> result 0))\n", "  (if (>= x 0) (-> x (+ 1)) 1))\n"),
	)
	_wpo := writeFile(
		libPrnOk,
		alCat("(def- shared-h (x) (+ x 1))\n", "(def- dead-mh (x) (+ x 2))\n", "(defmacro m-use (a) `(list ,(shared-h a) ,(dead-mh a)))\n", "(def test-live () (cons (shared-h 40) (m-use 5)))\n"),
	)
	_wpd := writeFile(
		libPrnDup,
		alCat("(def- dup-h (x) (+ x 1))\n", "(def- dup-h (x) (+ x 2))\n", "(defmacro m-dup (a) (dup-h a))\n", "(def test-dup () (m-dup 5))\n"),
	)
	_wlb1 := writeFile(libBad1, "(import macros)\n(def f () (if-let (!x 1) !x 0))\n")
	_wlb2 := writeFile(libBad2, "(import macros)\n(def f () (if-let (macros/when 1) 1 0))\n")
	_wl16 := writeFile(
		libLp16,
		alCat("(import macros)\n", "(import result)\n", "(newtype UserId i64)\n", "(newtype Price f64 amount)\n", "(newtype (Tagged a) a)\n", "(newtype Scores (vec i64))\n", "(data MyRes (MOk (v i64)) (MErr (e str)))\n", "(data MyOpt (MSome (v i64)) MNone)\n", "(def add-uid ((u UserId) (d i64)) -> UserId (make-userid (+ (userid-val u) d)))\n", "(def test-lib16 ()\n", "  (let* ((u (add-uid (make-userid 40) 2))\n", "         (p (make-price 3.5))\n", "         (tg (make-tagged \"hi\"))\n", "         (sc (make-scores (vec 10 20)))\n", "         (r-ok (let-result ((a (Ok 10)) (b (Ok (+ a 5)))) (Ok (* a b))))\n", "         (r-err (let-result ((a (Ok 10)) (_ (Err \"stop\")) (b (error \"never\"))) (Ok b)))\n", "         (r-cust (let-result (MOk MErr) ((a (MOk 3)) (b (MOk (+ a 4)))) (MOk (+ a b))))\n", "         (o-ok (let-some ((a (Some 6)) (b (Some (+ a 1)))) (Some (* a b))))\n", "         (o-no (let-some ((a (Some 6)) (_ (None)) (b (error \"never\"))) (Some b)))\n", "         (o-cust (let-some (MSome MNone) ((a (MSome 9)) (b (MSome (+ a 1)))) (MSome (+ a b))))\n", "         (d1 (do-with option-and-then ((a (Some 3)) (_ (Some 99)) (b (Some (+ a 4)))) (Some (* a b))))\n", "         (d2 (let ((my-b option-and-then)) (do-with my-b ((my-b (Some 10)) (y (Some (+ my-b 5)))) (Some (+ my-b y)))))\n", "         (d3 (do-with (lambda (o k) (option-and-then o k)) ((x (Some 7))) (Some (+ x 1))))\n", "         (d4 (do-with (lambda (o k) (error \"not-called\")) () (Some 123)))\n", "         (r-under (let ((_ 90)) (let-result ((_ (Ok 0)) (next (Ok (+ _ 7)))) (Ok (+ _ next)))))\n", "         (o-under (let ((_ 91)) (let-some (MSome MNone) ((_ (MSome 4)) (next (MSome (+ _ 1)))) (MSome (+ _ next))))))\n", "    (list (userid-p u) (userid-val u) (price-amount p) (tagged-val tg) (at (scores-val sc) 1)\n", "          (result-unwrap-or r-ok 0) (match r-err ((Ok _) \"ok\") ((Err e) e))\n", "          (match r-cust ((MOk v) v) ((MErr _) 0))\n", "          (option-unwrap-or o-ok 0) (none-p o-no) (match o-cust ((MSome v) v) (MNone 0))\n", "          (option-unwrap-or d1 0) (option-unwrap-or d2 0) (option-unwrap-or d3 0) (option-unwrap-or d4 0)\n", "          (ok-val r-under) (match o-under ((MSome v) v) (MNone 0)))))\n"),
	)
	_wlb3 := writeFile(
		libBad3,
		"(import macros)\n(newtype U i64)\n(def f ((u U)) -> i64 (u-val u))\n(def main () (f 42))\n",
	)
	_wlb4 := writeFile(libBad4, "(import macros)\n(newtype U i64 p)\n(def main () 0)\n")
	_wlb5 := writeFile(libBad5, "(import macros)\n(newtype U i64 _)\n(def main () 0)\n")
	_wlb6 := writeFile(libBad6, "(import macros)\n(newtype (Bad a a) a)\n(def main () 0)\n")
	_w1 := writeFile(
		xfMac,
		"(defmacro xmac-addk (x) `(+ ,x 10))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n",
	)
	_w2 := writeFile(xfHlp, "(def xmac-base () 16)\n")
	_w3 := writeFile(xfMain, "(def main () (xmac-w2 (xmac-base)))\n")
	_wm := writeFile(xm, alCat(xfMac, "\n", xfHlp, "\n", xfMain, "\n"))
	_wd1 := writeFile(xfD1, "(defmacro xmac-dup (x) x)\n")
	_wd2 := writeFile(xfD2, "(defmacro xmac-dup (x) x)\n(def main () (xmac-dup 1))\n")
	_wdm := writeFile(xdm, alCat(xfD1, "\n", xfD2, "\n"))
	return xatFirstErr(
		[]any{
			func() any {
				if alEqual(cli, "") {
					return nil
				} else {
					return xatFirstErr(
						[]any{
							xatExpectOkTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libLp, "--run", "test-lib"},
								[]any{"(10 20 10 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"},
								"Phase21 lib/macros.aln -O1",
							),
							xatExpectOkTokens(
								[]any{cli, "--compiler", comp, "-O2", "--lib-dir", libd, "--file", libLp, "--run", "test-lib"},
								[]any{"(10 20 10 10 5 14 (1 2) (ok . 20) (err . \"boom\") 9 (16 nil) 25 30 (21 nil))"},
								"Phase21 lib/macros.aln -O2",
							),
							func() any {
								me := sysExec([]any{cli, "--compiler", comp, "--lib-dir", libd, "--macroexpand", "--file", libLp}, "")
								mrc := nth(0, me)
								mout := nth(1, me)
								if (!(mrc == 0)) {
									return alCat("Phase21 --macroexpand failed: ", nth(2, me))
								} else if (stringFind(mout, "test-lib", 0) < 0) {
									return "Phase21 --macroexpand missing test-lib"
								} else if (stringFind(mout, "macros/valid-sym-p", 0) >= 0) {
									return "Phase21 dead macro helper macros/valid-sym-p not pruned"
								} else {
									return nil
								}
							}(),
							xatExpectOkTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--verify-native", "--file", libVn},
								[]any{"VERIFIED-NATIVE"},
								"Phase21 (import macros) passes --verify-native after dead-helper pruning",
							),
							xatExpectOkTokens(
								[]any{cli, "--compiler", comp, "--file", libPrnOk, "--run", "test-live"},
								[]any{"(41 6 7)"},
								"Phase21 shared runtime+macro private helper kept",
							),
							func() any {
								pe := sysExec([]any{cli, "--compiler", comp, "--macroexpand", "--file", libPrnOk}, "")
								pout := nth(1, pe)
								if (!(nth(0, pe) == 0)) {
									return "Phase21 prune --macroexpand failed"
								} else if (stringFind(pout, "shared-h", 0) < 0) {
									return "Phase21 shared-h unexpectedly pruned"
								} else if (stringFind(pout, "dead-mh", 0) >= 0) {
									return "Phase21 dead-mh not pruned"
								} else {
									return nil
								}
							}(),
							func() any {
								de := sysExec([]any{cli, "--compiler", comp, "--macroexpand", "--file", libPrnDup}, "")
								dout := nth(1, de)
								if (!(nth(0, de) == 0)) {
									return "Phase21 dup --macroexpand failed"
								} else if ((stringFind(dout, "(+ x 1)", 0) < 0) || (stringFind(dout, "(+ x 2)", 0) < 0)) {
									return "Phase21 duplicate private macro helper masked by pruning"
								} else {
									return nil
								}
							}(),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libBad1, "--run", "f"},
								[]any{"valid variable symbol"},
								"Phase21 lib/macros.aln rejects !x binder",
							),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libBad2, "--run", "f"},
								[]any{"valid variable symbol"},
								"Phase21 lib/macros.aln rejects m/x binder",
							),
							xatExpectOkTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libLp16, "--run", "test-lib16"},
								[]any{"(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123 7 9)"},
								"Phase21 lib/macros.aln newtype/let-result/let-some/do-with -O1",
							),
							xatExpectOkTokens(
								[]any{
									cli,
									"--compiler",
									comp,
									"-O2",
									"--lib-dir",
									libd,
									"--file",
									libLp16,
									"--run",
									"test-lib16",
								},
								[]any{"(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123 7 9)"},
								"Phase21 lib/macros.aln newtype/let-result/let-some/do-with -O2",
							),
							func() any {
								if alEqual(xatWhich("qemu-aarch64"), "") {
									return xatSkip("qemu-aarch64", "Phase21 lib/macros.aln aarch64", td)
								} else {
									return xatExpectOkTokens(
										[]any{
											cli,
											"--compiler",
											comp,
											"--target",
											"aarch64-linux",
											"--lib-dir",
											libd,
											"--file",
											libLp16,
											"--run",
											"test-lib16",
										},
										[]any{"(t 42 3.5 \"hi\" 20 150 \"stop\" 10 42 t 19 21 25 8 123 7 9)"},
										"Phase21 lib/macros.aln newtype/let-result/let-some/do-with aarch64",
									)
								}
							}(),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libBad3, "--run", "main"},
								[]any{"Type error"},
								"Phase21 newtype rejects raw i64 for nominal wrapper",
							),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libBad4, "--run", "main"},
								[]any{"invalid field name p"},
								"Phase21 newtype rejects reserved field p",
							),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libBad5, "--run", "main"},
								[]any{"invalid field name _"},
								"Phase21 newtype rejects reserved field _",
							),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--lib-dir", libd, "--file", libBad6, "--run", "main"},
								[]any{"duplicate type parameter"},
								"Phase21 newtype rejects duplicate type parameter",
							),
						},
					)
				}
			}(),
			func() any {
				if alEqual(linker, "") {
					return nil
				} else {
					e1 := xatExpectOkTokens(
						[]any{
							linker,
							"--manifest",
							xm,
							"--out-elf",
							xelf,
							"--compiler",
							comp,
							"--cache-dir",
							xcache,
							"--workers",
							"2",
						},
						[]any{"Built "},
						"Phase21 XAO cross-file macro cold build",
					)
					if alTruthy(e1) {
						return e1
					} else {
						e2 := xatCallOk(xelf, "main", "42", "Phase21 XAO cross-file macro run 1")
						if alTruthy(e2) {
							return e2
						} else {
							_u1 := writeFile(
								xfMac,
								"(defmacro xmac-addk (x) `(+ ,x 20))\n(defmacro xmac-w2 (x) (list 'xmac-addk (list '* x 2)))\n",
							)
							e3 := xatExpectOkTokens(
								[]any{
									linker,
									"--manifest",
									xm,
									"--out-elf",
									xelf,
									"--compiler",
									comp,
									"--cache-dir",
									xcache,
									"--workers",
									"2",
								},
								[]any{"Built "},
								"Phase21 XAO macro-edit invalidation build",
							)
							if alTruthy(e3) {
								return e3
							} else {
								e4 := xatCallOk(xelf, "main", "52", "Phase21 XAO macro-edit invalidation run")
								if alTruthy(e4) {
									return e4
								} else {
									_u2 := writeFile(xfHlp, "(def xmac-base () 20)\n")
									e5 := xatExpectOkTokens(
										[]any{
											linker,
											"--manifest",
											xm,
											"--out-elf",
											xelf,
											"--compiler",
											comp,
											"--cache-dir",
											xcache,
											"--workers",
											"2",
											"--json",
										},
										[]any{"\"user_hits\": 2", "\"user_misses\": 1"},
										"Phase21 XAO non-macro edit preserves macro cache hits",
									)
									if alTruthy(e5) {
										return e5
									} else {
										e6 := xatCallOk(xelf, "main", "60", "Phase21 XAO non-macro edit run")
										if alTruthy(e6) {
											return e6
										} else {
											_tmp := sysExec(
												[]any{
													"/bin/sh",
													"-c",
													"rm -f \"$1\"/_plan_v2.bin \"$1\"/_plan_v2.bin.mac && for f in \"$1\"/xme_*.xme; do printf 'CORRUPT' > \"$f\"; done",
													"_",
													xcache,
												},
												"",
											)
											e7 := xatExpectOkTokens(
												[]any{
													linker,
													"--manifest",
													xm,
													"--out-elf",
													xelf,
													"--compiler",
													comp,
													"--cache-dir",
													xcache,
													"--workers",
													"2",
												},
												[]any{"Built "},
												"Phase21 XAO tampered .xme recovery build",
											)
											if alTruthy(e7) {
												return e7
											} else {
												return xatFirstErr(
													[]any{
														xatCallOk(xelf, "main", "60", "Phase21 XAO tampered .xme recovery run"),
														xatExpectFailTokens(
															[]any{
																linker,
																"--manifest",
																xdm,
																"--out-elf",
																xelfD,
																"--compiler",
																comp,
																"--cache-dir",
																xcache,
																"--workers",
																"2",
															},
															[]any{"Duplicate defmacro"},
															"Phase21 XAO duplicate cross-file defmacro rejected",
														),
													},
												)
											}
										}
									}
								}
							}
						}
					}
				}
			}(),
		},
	)
}

// Verify Phase 21 round-1 adversarial macro/XAO regressions (10^15 gensym hygiene, vec internal-sym ban, private helper/module macro isolation, type-ns).
// !caps: (!fs !net !exec)
func xatP21AuditRegressionsRun(dm any, cfg any, td any) any {
	comp := alGet(cfg, "compiler")
	linker := alGet(cfg, "linker")
	lc1 := xatPathJoin(td, "p21_lc1.aln")
	lc1Bin := xatPathJoin(td, "p21_lc1_bin")
	lc3a := xatPathJoin(td, "p21_lc3a.aln")
	lc3b := xatPathJoin(td, "p21_lc3b.aln")
	lc3Out := xatPathJoin(td, "p21_lc3_out")
	adir := xatPathJoin(td, "p21_xao_audit")
	acache := xatPathJoin(td, "p21_xao_audit_cache")
	aU0 := xatPathJoin(adir, "u0.aln")
	aU1 := xatPathJoin(adir, "u1.aln")
	aU2 := xatPathJoin(adir, "u2.aln")
	aMan := xatPathJoin(adir, "ok.manifest")
	aElf := xatPathJoin(adir, "ok_elf")
	pU0 := xatPathJoin(adir, "priv0.aln")
	pU1 := xatPathJoin(adir, "priv1.aln")
	pMan := xatPathJoin(adir, "priv.manifest")
	pElf := xatPathJoin(adir, "priv_elf")
	gU0 := xatPathJoin(adir, "mg0.aln")
	gU1 := xatPathJoin(adir, "mg1.aln")
	gMan := xatPathJoin(adir, "mg.manifest")
	gElf := xatPathJoin(adir, "mg_elf")
	tU0 := xatPathJoin(adir, "ty0.aln")
	tU1 := xatPathJoin(adir, "ty1.aln")
	tU2 := xatPathJoin(adir, "ty2.aln")
	tMan := xatPathJoin(adir, "ty.manifest")
	tElf := xatPathJoin(adir, "ty_elf")
	cbU0 := xatPathJoin(adir, "cb0.aln")
	cbU1 := xatPathJoin(adir, "cb1.aln")
	cbMan := xatPathJoin(adir, "cb.manifest")
	cbElf := xatPathJoin(adir, "cb_elf")
	pmU0 := xatPathJoin(adir, "pm0.aln")
	pmU1 := xatPathJoin(adir, "pm1.aln")
	pmMan := xatPathJoin(adir, "pm.manifest")
	pmElf := xatPathJoin(adir, "pm_elf")
	_mk := sysExec(
		[]any{"/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", adir, acache},
		"",
	)
	_wlc1 := writeFile(
		lc1,
		alCat("(defmacro my-mac (x) `(let ((tmp# 99)) ,x))\n", "(def test () (let ((__mg_999999999999999_a 0) (__mg_1000000000000000_tmp 42)) (my-mac __mg_1000000000000000_tmp)))\n"),
	)
	_wlc3a := writeFile(lc3a, "(defmacro m () (vec (sym \"__xa_mod_top\") 'foo 1))\n(def test () (m))\n")
	_wlc3b := writeFile(lc3b, "(defmacro m () (vec (sym \"__xa_vec_lit\")))\n(def test () (m))\n")
	_wu0 := writeFile(
		aU0,
		alCat("(module M (export car) (def car (x) x))\n(import M)\n", "(def- h (x) (+ x 1))\n", "(defmacro m-priv-iso (x) (h x))\n", "(defmacro foo () 42)\n", "(struct cfg v)\n", "(defmacro get-v (x) (cfg-v (make-cfg x)))\n", "(struct Inner (x i64))\n", "(data Opt (Some v) (None))\n"),
	)
	_wu1 := writeFile(
		aU1,
		alCat("(struct Outer (a i64) (in Inner))\n", "(def id-pt ((p Inner)) -> Inner p)\n", "(def unwrap (x) (match x ((Some v) v) (None 0)))\n", "(defmacro first-of (xs) (car xs))\n", "(defmacro calc-h3 (v) (+ (outer-a (make-outer v (id-pt (make-inner 1)))) (unwrap (Some 2)) (unwrap (None))))\n"),
	)
	_wu2 := writeFile(
		aU2,
		alCat("(def- h (x) (+ x 999))\n", "(def foo () 99)\n", "(def cfg () 1)\n", "(def main () (list (m-priv-iso 41) (foo) (get-v 7) (first-of (42 99)) (calc-h3 39)))\n"),
	)
	_wam := writeFile(aMan, alCat(aU0, "\n", aU1, "\n", aU2, "\n"))
	_wp0 := writeFile(
		pU0,
		"(module Sec (export pub-mac) (def- secret () 1337) (defmacro priv-mac () 1337) (defmacro pub-mac () (secret)) (def pub () (priv-mac)))\n",
	)
	_wp1 := writeFile(pU1, "(defmacro steal () (list (sym \"sec/priv-mac\")))\n(def main () (steal))\n")
	_wpm := writeFile(pMan, alCat(pU0, "\n", pU1, "\n"))
	_wg0 := writeFile(
		gU0,
		alCat("(defmacro def-const (n v) `(defmacro ,n () ,v))\n(def-const ans 42)\n", "(def- add-helper (x k) `(+ ,x ,k))\n", "(defmacro def-adder (name k) `(defmacro ,name (x) (add-helper x ,k)))\n", "(module ModM (export pub-mac) (defmacro priv-mac (x) `(+ ,x 1)) (defmacro pub-mac (x) (priv-mac x)))\n", "(def- pos-ok (v) (> v 0))\n", "(def check-pos ((v i64 (pos-ok v))) -> (i64 (pos-ok result)) v)\n", "(defmacro use-ref (v) (check-pos v))\n"),
	)
	_wg1 := writeFile(
		gU1,
		"(def-adder add5 5)\n(def main () (list (ans) (add5 37) (modm/pub-mac 41) (use-ref 7)))\n",
	)
	_wgm := writeFile(gMan, alCat(gU0, "\n", gU1, "\n"))
	_wt0 := writeFile(
		tU0,
		alCat("(def helper (x) (+ x 1))\n(defmacro m-pub-iso (x) (helper x))\n", "(struct cfg2 v)\n(def unbox-cfg2 ((c cfg2)) (cfg2-v c))\n(defmacro get-v2 (x) (unbox-cfg2 (make-cfg2 x)))\n", "(struct Box (my-mac i64))\n(defmacro my-mac (x) (box-my-mac (make-box x)))\n", "(struct Point (x i64) (y i64))\n(defmacro get-px (a b) (point-x (make-point a b)))\n"),
	)
	_wt1 := writeFile(tU1, "(def other-fn () 1)\n")
	_wt2 := writeFile(
		tU2,
		alCat("(def- helper (x) (+ x 999))\n(def cfg2 () (other-fn))\n(def x () (other-fn))\n", "(def main () (list (m-pub-iso 41) (get-v2 7) (my-mac 42) (get-px 9 10)))\n"),
	)
	_wtm := writeFile(tMan, alCat(tU0, "\n", tU1, "\n", tU2, "\n"))
	_wcb0 := writeFile(
		cbU0,
		alCat("(struct Inner2 (x i64))\n", "(def cb-helper (x) (+ x 1))\n", "(def mk-empty () -> (vec (vec Inner2)) (vec))\n", "(def main () (list (cb-mac 41) (cb-empty-len)))\n"),
	)
	_wcb1 := writeFile(
		cbU1,
		alCat("(defmacro cb-mac (x) (cb-helper x))\n", "(defmacro cb-empty-len () (len (mk-empty)))\n"),
	)
	_wcbm := writeFile(cbMan, alCat(cbU0, "\n", cbU1, "\n"))
	_wpm0 := writeFile(
		pmU0,
		"(module SecM (export def-a) (def- secret (x) (+ x 1337)) (defmacro def-a (n) `(defmacro ,n (x) (secret x))))\n",
	)
	_wpm1 := writeFile(pmU1, "(defmacro steal () (secm/secret 0))\n(def main () (steal))\n")
	_wpmm := writeFile(pmMan, alCat(pmU0, "\n", pmU1, "\n"))
	return xatFirstErr(
		[]any{
			func() any {
				ec1 := xatDmCompileElf(dm, comp, lc1, lc1Bin, nil, "Phase21 Lean C1 10^15 hygiene compile")
				if alTruthy(ec1) {
					return ec1
				} else {
					return xatCallOk(lc1Bin, "test", "42", "Phase21 Lean C1 10^15 hygiene run")
				}
			}(),
			xatDmExpectFailTokens(
				dm,
				comp,
				lc3a,
				lc3Out,
				nil,
				[]any{"internal symbol"},
				"Phase21 Lean C3a reject vec __xa_mod_top",
			),
			xatDmExpectFailTokens(
				dm,
				comp,
				lc3b,
				lc3Out,
				nil,
				[]any{"internal symbol"},
				"Phase21 Lean C3b reject vec __xa_vec_lit",
			),
			func() any {
				if alEqual(linker, "") {
					return nil
				} else {
					return xatFirstErr(
						[]any{
							func() any {
								ea := xatExpectOkTokens(
									[]any{
										linker,
										"--manifest",
										aMan,
										"--out-elf",
										aElf,
										"--compiler",
										comp,
										"--cache-dir",
										acache,
										"--workers",
										"2",
									},
									[]any{"Built "},
									"Phase21 XAO C1+C2+C3+H3 audit build",
								)
								if alTruthy(ea) {
									return ea
								} else {
									return xatCallOk(aElf, "main", "(42 42 7 42 41)", "Phase21 XAO C1+C2+C3+H3 audit run")
								}
							}(),
							xatExpectFailTokens(
								[]any{
									linker,
									"--manifest",
									pMan,
									"--out-elf",
									pElf,
									"--compiler",
									comp,
									"--cache-dir",
									acache,
									"--workers",
									"2",
								},
								[]any{"Unbound variable", "sec/priv-mac"},
								"Phase21 XAO H2 private module macro blocked",
							),
							func() any {
								eg := xatExpectOkTokens(
									[]any{
										linker,
										"--manifest",
										gMan,
										"--out-elf",
										gElf,
										"--compiler",
										comp,
										"--cache-dir",
										acache,
										"--workers",
										"2",
									},
									[]any{"Built "},
									"Phase21 XAO C1+H2+M1 macgen+priv-mod-mac build",
								)
								if alTruthy(eg) {
									return eg
								} else {
									return xatCallOk(gElf, "main", "(42 42 42 7)", "Phase21 XAO C1+H2+M1 run")
								}
							}(),
							func() any {
								et := xatExpectOkTokens(
									[]any{
										linker,
										"--manifest",
										tMan,
										"--out-elf",
										tElf,
										"--compiler",
										comp,
										"--cache-dir",
										acache,
										"--workers",
										"2",
									},
									[]any{"Built "},
									"Phase21 XAO C2+H1 pub-def+type-ns build",
								)
								if alTruthy(et) {
									return et
								} else {
									return xatCallOk(tElf, "main", "(42 7 42 9)", "Phase21 XAO C2+H1 run")
								}
							}(),
							func() any {
								ecb := xatExpectOkTokens(
									[]any{
										linker,
										"--manifest",
										cbMan,
										"--out-elf",
										cbElf,
										"--compiler",
										comp,
										"--cache-dir",
										acache,
										"--workers",
										"2",
									},
									[]any{"Built "},
									"Phase21 XAO unit0-cb+nested-ret build",
								)
								if alTruthy(ecb) {
									return ecb
								} else {
									return xatCallOk(cbElf, "main", "(42 0)", "Phase21 XAO unit0-cb+nested-ret run")
								}
							}(),
							xatExpectFailTokens(
								[]any{
									linker,
									"--manifest",
									pmMan,
									"--out-elf",
									pmElf,
									"--compiler",
									comp,
									"--cache-dir",
									acache,
									"--workers",
									"2",
								},
								[]any{"Unbound", "secm/secret"},
								"Phase21 XAO module-private alias blocked",
							),
						},
					)
				}
			}(),
		},
	)
}

// Verify Phase 21 round-2 adversarial macro/XAO regressions (contracted helper retention, nested generic return, `$t:` collision, `__xam_` ban, colon injection).
// !caps: (!fs !net !exec)
func xatP21Audit2RegressionsRun(dm any, cfg any, td any) any {
	comp := alGet(cfg, "compiler")
	cli := alGet(cfg, "cli")
	linker := alGet(cfg, "linker")
	d2 := xatPathJoin(td, "p21_a2")
	c2 := xatPathJoin(td, "p21_a2_cache")
	fBadc := xatPathJoin(d2, "bad_contract.aln")
	fBadr := xatPathJoin(d2, "bad_ref.aln")
	fBadlr := xatPathJoin(d2, "bad_list_ref.aln")
	fNgen := xatPathJoin(d2, "nested_gen.aln")
	bNgen := xatPathJoin(d2, "nested_gen_bin")
	fTcol := xatPathJoin(d2, "t_collision.aln")
	bTcol := xatPathJoin(d2, "t_collision_bin")
	fXamp := xatPathJoin(d2, "xam_push.aln")
	bXamp := xatPathJoin(d2, "xam_push_bin")
	ciU0 := xatPathJoin(d2, "ci0.aln")
	ciU1 := xatPathJoin(d2, "ci1.aln")
	ciM := xatPathJoin(d2, "ci.manifest")
	ciE := xatPathJoin(d2, "ci_elf")
	hjU0 := xatPathJoin(d2, "hj0.aln")
	hjU1 := xatPathJoin(d2, "hj1.aln")
	hjU2 := xatPathJoin(d2, "hj2.aln")
	hjM := xatPathJoin(d2, "hj.manifest")
	hjE := xatPathJoin(d2, "hj_elf")
	ubU0 := xatPathJoin(d2, "ub0.aln")
	ubU1 := xatPathJoin(d2, "ub1.aln")
	ubM := xatPathJoin(d2, "ub.manifest")
	ubE := xatPathJoin(d2, "ub_elf")
	mhU0 := xatPathJoin(d2, "mh0.aln")
	mhU1 := xatPathJoin(d2, "mh1.aln")
	mhU2 := xatPathJoin(d2, "mh2.aln")
	mhM1 := xatPathJoin(d2, "mh1.manifest")
	mhE1 := xatPathJoin(d2, "mh1_elf")
	mhM2 := xatPathJoin(d2, "mh2.manifest")
	mhE2 := xatPathJoin(d2, "mh2_elf")
	pmhU0 := xatPathJoin(d2, "pmh0.aln")
	pmhU1 := xatPathJoin(d2, "pmh1.aln")
	pmhM := xatPathJoin(d2, "pmh.manifest")
	pmhE := xatPathJoin(d2, "pmh_elf")
	_mk := sysExec(
		[]any{"/bin/sh", "-c", "mkdir -p \"$1\" \"$2\" && chmod 700 \"$1\" \"$2\"", "_", d2, c2},
		"",
	)
	_w1 := writeFile(
		fBadc,
		alCat("(def- bad ((x i64)) -> i64 (requires (and (>= x 0) (<= x 100))) (ensures (> result x)) (- x 1))\n", "(defmacro m () (bad 5))\n", "(def main () -> i64 (ensures (= result 4)) (m))\n"),
	)
	_w2 := writeFile(
		fBadr,
		alCat("(def- badref ((x i64)) -> (i64 (> result x)) (requires (and (>= x 0) (<= x 100))) (- x 1))\n", "(defmacro m () (badref 5))\n", "(def main () -> i64 (ensures (= result 4)) (m))\n"),
	)
	_w2b := writeFile(
		fBadlr,
		alCat("(def- bad ((x i64)) -> (list (= x 999)) (list x))\n", "(defmacro m () (car (bad 5)))\n", "(def main () -> i64 (ensures (= result 5)) (m))\n"),
	)
	_w2c := writeFile(
		fNgen,
		alCat("(struct (inner a) (w a))\n", "(struct (box a) (v a))\n", "(def- h ((x any)) -> (box (inner i64)) (make-box x))\n", "(defmacro m () (box-v (h 42)))\n", "(def main () (m))\n"),
	)
	_w3 := writeFile(
		fTcol,
		alCat("(struct foo (x i64))\n", "(def $t:foo (x) (+ x 1))\n", "(defmacro $t:foo-m (x) `(+ ,x 2))\n", "(struct bar (f foo))\n", "(defmacro use-bar (v) (foo-x (bar-f (make-bar (make-foo v)))))\n", "(def main () (list (use-bar 40) ($t:foo 1) ($t:foo-m 2)))\n"),
	)
	_w4 := writeFile(fXamp, alCat("(defmacro m () '__xam_push_vec)\n", "(def main () (m))\n"))
	_wci0 := writeFile(ciU0, "(def- secret (x) (+ x 99))\n")
	_wci1 := writeFile(
		ciU1,
		alCat("(defmacro mk-leak () (let ((_ '0:secret)) '(defmacro leak-m (y) (secret y))))\n", "(mk-leak)\n(def main () (leak-m 5))\n"),
	)
	_wcim := writeFile(ciM, alCat(ciU0, "\n", ciU1, "\n"))
	_whj0 := writeFile(
		hjU0,
		"(def- helper (x) (+ x 1000))\n(defmacro gen0 () '(defmacro m0 (v) (helper v)))\n",
	)
	_whj1 := writeFile(hjU1, "(def helper (x) (+ x 1))\n(defmacro gen1 () '(defmacro m1 (v) (helper v)))\n")
	_whj2 := writeFile(hjU2, "(gen1)\n(def main () (m1 5))\n")
	_whjm := writeFile(hjM, alCat(hjU0, "\n", hjU1, "\n", hjU2, "\n"))
	_wub0 := writeFile(ubU0, "(def a () 1\n")
	_wub1 := writeFile(ubU1, ") (def b () 2)\n(defmacro m () 1)\n(def main () (m))\n")
	_wubm := writeFile(ubM, alCat(ubU0, "\n", ubU1, "\n"))
	_wmh0 := writeFile(
		mhU0,
		alCat("(module M (export pub-m gen-priv)\n", "  (defmacro priv-m (x) `(+ ,x 10))\n", "  (def- helper (x) (priv-m x))\n", "  (defmacro pub-m (x) (helper x))\n", "  (defmacro gen-priv () '(defmacro m/secret-m (x) (+ x 99))))\n", "(import M)\n(gen-priv)\n"),
	)
	_wmh1 := writeFile(mhU1, "(def main () (m/pub-m 32))\n")
	_wmh2 := writeFile(mhU2, "(def main () (m/secret-m 1))\n")
	_wmhm1 := writeFile(mhM1, alCat(mhU0, "\n", mhU1, "\n"))
	_wmhm2 := writeFile(mhM2, alCat(mhU0, "\n", mhU2, "\n"))
	_wpmh0 := writeFile(
		pmhU0,
		alCat("(module mp (export pub-helper)\n", "  (defmacro priv-mac (x) `(+ ,x 10))\n", "  (def pub-helper (x) (priv-mac x)))\n"),
	)
	_wpmh1 := writeFile(pmhU1, "(defmacro use-m (y) `(list ,(mp/pub-helper y)))\n(def main () (use-m 5))\n")
	_wpmhm := writeFile(pmhM, alCat(pmhU0, "\n", pmhU1, "\n"))
	return xatFirstErr(
		[]any{
			func() any {
				if alEqual(cli, "") {
					return nil
				} else {
					return xatFirstErr(
						[]any{
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--verify-native", "--file", fBadc},
								[]any{"Verification failed"},
								"Phase21 contracted macro helper NOT pruned (--verify-native)",
							),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--verify-native", "--file", fBadr},
								[]any{"Verification failed"},
								"Phase21 refined macro helper NOT pruned (--verify-native)",
							),
							xatExpectFailTokens(
								[]any{cli, "--compiler", comp, "--verify-native", "--file", fBadlr},
								[]any{"Verification failed"},
								"Phase21 list-refined macro helper NOT pruned (--verify-native)",
							),
						},
					)
				}
			}(),
			func() any {
				eng := xatDmCompileElf(dm, comp, fNgen, bNgen, nil, "Phase21 nested generic return type compile")
				if alTruthy(eng) {
					return eng
				} else {
					return xatCallOk(bNgen, "main", "42", "Phase21 nested generic return type run")
				}
			}(),
			func() any {
				et := xatDmCompileElf(dm, comp, fTcol, bTcol, nil, "Phase21 $t: type/val separation compile")
				if alTruthy(et) {
					return et
				} else {
					return xatCallOk(bTcol, "main", "(40 2 4)", "Phase21 $t: type/val separation run")
				}
			}(),
			xatDmExpectFailTokens(
				dm,
				comp,
				fXamp,
				bXamp,
				nil,
				[]any{"__xam_"},
				"Phase21 reject __xam_push_vec walker prefix",
			),
			func() any {
				if alEqual(linker, "") {
					return nil
				} else {
					return xatFirstErr(
						[]any{
							xatExpectFailTokens(
								[]any{
									linker,
									"--manifest",
									ciM,
									"--out-elf",
									ciE,
									"--compiler",
									comp,
									"--cache-dir",
									c2,
									"--workers",
									"2",
								},
								[]any{"Unbound"},
								"Phase21 XAO colon-injection blocked",
							),
							func() any {
								eh := xatExpectOkTokens(
									[]any{
										linker,
										"--manifest",
										hjM,
										"--out-elf",
										hjE,
										"--compiler",
										comp,
										"--cache-dir",
										c2,
										"--workers",
										"2",
									},
									[]any{"Built "},
									"Phase21 XAO public-wins mg-alias build",
								)
								if alTruthy(eh) {
									return eh
								} else {
									return xatCallOk(hjE, "main", "6", "Phase21 XAO public helper not hijacked by private")
								}
							}(),
							xatExpectFailTokens(
								[]any{
									linker,
									"--manifest",
									ubM,
									"--out-elf",
									ubE,
									"--compiler",
									comp,
									"--cache-dir",
									c2,
									"--workers",
									"2",
								},
								[]any{"Unclosed"},
								"Phase21 XAO unbalanced unit paren rejected",
							),
							func() any {
								em := xatExpectOkTokens(
									[]any{
										linker,
										"--manifest",
										mhM1,
										"--out-elf",
										mhE1,
										"--compiler",
										comp,
										"--cache-dir",
										c2,
										"--workers",
										"2",
									},
									[]any{"Built "},
									"Phase21 XAO mod-helper calling priv-mac build",
								)
								if alTruthy(em) {
									return em
								} else {
									return xatCallOk(mhE1, "main", "42", "Phase21 XAO mod-helper calling priv-mac run")
								}
							}(),
							xatExpectFailTokens(
								[]any{
									linker,
									"--manifest",
									mhM2,
									"--out-elf",
									mhE2,
									"--compiler",
									comp,
									"--cache-dir",
									c2,
									"--workers",
									"2",
								},
								[]any{"Unbound"},
								"Phase21 XAO generated unexported mod-mac blocked",
							),
							func() any {
								epm := xatExpectOkTokens(
									[]any{
										linker,
										"--manifest",
										pmhM,
										"--out-elf",
										pmhE,
										"--compiler",
										comp,
										"--cache-dir",
										c2,
										"--workers",
										"2",
									},
									[]any{"Built "},
									"Phase21 XAO helper-only mod priv-mac build",
								)
								if alTruthy(epm) {
									return epm
								} else {
									return xatCallOk(pmhE, "main", "(15)", "Phase21 XAO helper-only mod priv-mac run")
								}
							}(),
						},
					)
				}
			}(),
		},
	)
}

// Execute Phase 21 checks covering deterministic `map-keys`, sandbox fuel/memory metering, 100k-key scaling, shadowing, `->>`, formatter CLI, `defmacro`, and hash seeding.
// !caps: (!io !fs !net !exec)
func xatRunPhase21Body(dm any, cfg any, td any) any {
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	lp := xatPathJoin(td, "p21_a.aln")
	bp1 := xatPathJoin(td, "p21_a_o1")
	bp2 := xatPathJoin(td, "p21_a_o2")
	_w := writeFile(lp, xatP21Src())
	ce := xatFirstErr(
		[]any{
			xatDmCompileElf(dm, comp, lp, bp1, nil, "Phase21 -O1"),
			xatDmCompileElf(dm, comp, lp, bp2, true, "Phase21 -O2"),
		},
	)
	if (!(ce == nil)) {
		return ce
	} else {
		return xatFirstErr(
			[]any{
				xatP19RunCalls(comp, bp1, bp2, lp, xatP21Calls()),
				xatP21Repeat(bp1, xatP21Calls(), 3),
				func() any { if alEqual(evalBin, "") { return nil }; return xatP21EvalCalls(evalBin, lp, xatP21Calls()) }(),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-sb",
					"#(ok (-7 10 \"a\" \"b\" \"c\" q))",
					"Phase21 sandbox map-keys order",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-fuel-len",
					"#(ok 300)",
					"Phase21 sandbox fuel baseline",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-fuel-keys",
					"#(err \"Sandbox fuel limit exceeded\")",
					"Phase21 sandbox map-keys sort is fuel-metered",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-mem-len",
					"#(ok 300)",
					"Phase21 sandbox memory baseline",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-mem-keys",
					"#(err \"Sandbox memory limit exceeded\")",
					"Phase21 sandbox map-keys sort is memory-metered",
				),
				xatCmdCallOk("/usr/bin/timeout", "120", bp1, "p21-big", "(100000 t t)", "Phase21 100k keys -O1"),
				xatCmdCallOk("/usr/bin/timeout", "120", bp2, "p21-big", "(100000 t t)", "Phase21 100k keys -O2"),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-sb-shadow",
					"#(ok (\"a\" \"b\" \"c\"))",
					"Phase21 sandbox map-keys with user-shadowed reverse/get",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-fuel-sort",
					"#(err \"Sandbox fuel limit exceeded\")",
					"Phase21 sandbox sort charges fuel",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-fuel-sort-ok",
					"#(ok 300)",
					"Phase21 sandbox sort within fuel",
				),
				xatCmdCallOk(
					comp,
					"--jit-aln",
					lp,
					"p21-fuel-str-bypass",
					"#(err \"Sandbox fuel limit exceeded\")",
					"Phase21 sandbox shared-prefix string sort is fuel-metered",
				),
				xatP21ShadowRun(dm, comp, td),
				xatP21ThreadRun(dm, comp, evalBin, td),
				xatP21FmtCliRun(alGet(cfg, "cli"), td),
				xatP21DefmacroRun(dm, cfg, td),
				xatP21SeedCheck(bp1),
			},
		)
	}
}

// Phase 21: run canonical `map-keys` parity/repeat/seed/sandbox checks, stdlib shadowing, `->>`, `--fmt` CLI, and full `defmacro`/XAO suites.
// !caps: (!io !fs !net !exec !try)
func xatRunPhase21(cfg any, td any) any {
	t0 := sysTimeNs()
	dm := xatDmStart(alGet(cfg, "compiler"), td, "p21")
	tr := xaTry(
		func() any {
			return xatRunPhase21Body(dm, cfg, td)
		},
	)
	_st := xatDmStop(dm)
	e := func() any { if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) { return alAt(tr, 1) }; return alCat("Phase21 exception: ", alStr(alAt(tr, 1))) }()
	if (!(e == nil)) {
		return e
	} else {
		print(alCat("  [PASS] Phase 21 (", alStr(xatMsSince(t0)), " ms): ", "canonical map-keys order (mixed/nested/map keys, 200000-deep lists, 20000-deep maps)+builtin-shadowing immunity+slice/f64 key speed+3 repeated runs+-O1/-O2/GC64K/JIT/evaluator parity+", "sandbox order/fuel/memory metering+100k keys+per-process random hash seed OK"))
		return nil
	}
}

// Return the first line of a string with trailing LF/CR stripped.
func xatFirstLine(s any) any {
	nl := stringFind(s, "\n", 0)
	if (nl < 0) {
		return xatRstripNl(s)
	} else {
		return xatRstripNl(alSub(s, 0, nl))
	}
}

// Return the first stdout line of a subprocess result, falling back to stderr when stdout is empty.
func xatRgOutLine(res any) any {
	o := xatFirstLine(alHead(alTail(res)))
	if (alLen(o) > 0) {
		return o
	} else {
		return xatFirstLine(nth(2, res))
	}
}

// Invoke the compiler for a regression corpus case and return the raw `sys-exec` tuple.
// !caps: !exec
func xatRgCompile(comp any, entry any, lp any, bp any) any {
	return sysExec([]any{comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp}, "")
}

// Compile must fail (rc != 0) and mention `sub` in stdout+stderr.
// !caps: !exec
func xatRgExpectCerr(comp any, entry any, lp any, bp any, sub any, label any) any {
	r := xatRgCompile(comp, entry, lp, bp)
	comb := alCat(alHead(alTail(r)), nth(2, r))
	if (alHead(r) == 0) {
		return alCat(label, " expected compile failure containing '", sub, "' but compilation succeeded")
	} else if alTruthy(xatContains(comb, sub)) {
		return nil
	} else {
		return alCat(label, " compile failed without '", sub, "': ", xatTrunc(comb, 200))
	}
}

// The evaluator must reject the program (rc != 0) with `sub` in stdout+stderr.
// !caps: !exec
func xatRgExpectEvalCerr(argv any, sub any, label any) any {
	r := sysExec(argv, "")
	comb := alCat(alHead(alTail(r)), nth(2, r))
	if (alHead(r) == 0) {
		return alCat(label, " expected evaluator rejection containing '", sub, "' but it succeeded")
	} else if alTruthy(xatContains(comb, sub)) {
		return nil
	} else {
		return alCat(label, " evaluator rejected without '", sub, "': ", xatTrunc(comb, 200))
	}
}

// Value cases require rc 0; cases expecting a "LispError:" line require rc != 0.
// !caps: !exec
func xatRgExpectLine(argv any, exp any, label any) any {
	r := sysExec(argv, "")
	got := xatRgOutLine(r)
	wantErr := xatStartswith(exp, "LispError:")
	if (!(alEqual(got, exp))) {
		return alCat(label, " expected '", xatTrunc(exp, 160), "' got '", xatTrunc(got, 160), "' rc=", alStr(alHead(r)))
	} else if ((!alTruthy(wantErr)) && (!(alHead(r) == 0))) {
		return alCat(label, " printed the expected line but exited rc=", alStr(alHead(r)), " (value cases require rc 0)")
	} else if (alTruthy(wantErr) && (alHead(r) == 0)) {
		return alCat(label, " expected a runtime error but exited rc=0")
	} else {
		return nil
	}
}

// Compile a regression case to an ELF binary and verify its `main` output line (optionally under 64KB GC).
// !caps: !exec
func xatRgRunCompiled(comp any, bin any, entry any, lp any, bp any, exp any, label any, gc any) any {
	ce := xatCompileElf(comp, entry, lp, bp, label)
	if (!(ce == nil)) {
		return ce
	} else {
		return xatRgExpectLine(
			func() any { if alTruthy(gc) { return []any{bp, "--gc-size", "65536", "--call", "main"} }; return []any{bp, "--call", "main"} }(),
			exp,
			label,
		)
	}
}

// Format one executed case/mode result as (err . log-line).
func xatRgNoteLine(name any, mode any, e any) any {
	return alCons(e, alCat("    regress ", name, " [", mode, "] ", func() any { if (e == nil) { return "ok" }; return alCat("FAIL: ", xatTrunc(xatFirstLine(e), 220)) }()))
}

// Combine per-mode `(err . log-line)` results into `(first-err . ordered-log-lines)`.
func xatRgCollectLoop(rs any, errs any, logs any) any {
	if (rs == nil) {
		return alCons(xatFirstErr(reverse(errs)), reverse(logs))
	} else {
		r := alHead(rs)
		if (r == nil) {
			return xatRgCollectLoop(alTail(rs), errs, logs)
		} else {
			return xatRgCollectLoop(alTail(rs), alCons(alHead(r), errs), alCons(alTail(r), logs))
		}
	}
}

// Remove every occurrence of the pseudo-token `tok` from a parsed regression mode list.
func xatRgDropTok(modes any, tok any, acc any) any {
	if (modes == nil) {
		return reverse(acc)
	} else if alEqual(alHead(modes), tok) {
		return xatRgDropTok(alTail(modes), tok, acc)
	} else {
		return xatRgDropTok(alTail(modes), tok, alCons(alHead(modes), acc))
	}
}

// Effective mode list: an explicit a64 or `noa64` wins; otherwise compiled x86-64 modes imply a64.
func xatRgEffectiveModes(modes any) any {
	if (alTruthy(xatRgHas(modes, "a64")) || alTruthy(xatRgHas(modes, "noa64"))) {
		return xatRgDropTok(modes, "noa64", nil)
	} else if (alTruthy(xatRgHas(modes, "o1")) ||
		alTruthy(xatRgHas(modes, "o2")) ||
		alTruthy(xatRgHas(modes, "gc64k"))) {
		return append(modes, []any{"a64"})
	} else {
		return modes
	}
}

// Wrap an argv with `/usr/bin/timeout -k 5 <secs>` so hanging regression cases fail bounded.
func xatRgTimeout(secs any, argv any) any {
	return alCons("/usr/bin/timeout", alCons("-k", alCons("5", alCons(secs, argv))))
}

// Compile a case for AArch64 with `entry`; returns (values err runnable), checking a COMPILE-ERROR case's substring.
// !caps: !exec
func xatRgA64Build(comp any, entry any, lp any, bp any, label any, cerr any, sub any) any {
	r := sysExec(
		xatRgTimeout("300", []any{comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp}),
		"",
	)
	comb := alCat(alHead(alTail(r)), nth(2, r))
	if alTruthy(cerr) {
		if (alHead(r) == 0) {
			return alValues(alCat(label, " expected compile failure containing '", sub, "' but compilation succeeded"), nil)
		} else if alTruthy(xatContains(comb, sub)) {
			return alValues(nil, nil)
		} else {
			return alValues(alCat(label, " compile failed without '", sub, "': ", xatTrunc(comb, 200)), nil)
		}
	} else if (!(alHead(r) == 0)) {
		return alValues(alCat(label, " compile failed rc=", alStr(alHead(r)), ": ", xatTrunc(comb, 200)), nil)
	} else {
		return alValues(nil, true)
	}
}

// Run a built AArch64 binary under qemu-aarch64 on the default heap and, when `gc` is set, again on a 64 KiB heap.
// !caps: !exec
func xatRgA64Exec(qemu any, bp any, exp any, label any, gc any) any {
	e1 := xatRgExpectLine(xatRgTimeout("120", []any{qemu, bp, "--call", "main"}), exp, label)
	if ((!(e1 == nil)) || (!alTruthy(gc))) {
		return e1
	} else {
		return xatRgExpectLine(
			xatRgTimeout("120", []any{qemu, bp, "--gc-size", "65536", "--call", "main"}),
			exp,
			alCat(label, " GC64K"),
		)
	}
}

// Build and run one AArch64 optimization tier, unlinking bp afterwards. Returns nil on success, else an error string.
// !caps: (!fs !exec)
func xatRgRunA64Tier(comp any, qemu any, entry any, label any, lp any, bp any, exp any, cerr any, sub any, gc any) any {
	e, runnable := xatRgA64Build(comp, entry, lp, bp, label, cerr, sub)
	err := func() any { if ((e == nil) && alTruthy(runnable)) { return xatRgA64Exec(qemu, bp, exp, label, gc) }; return e }()
	xatSafeUnlink(bp)
	return err
}

// One a64 unit: compile with the AArch64 entry the CLI uses for `--target aarch64-linux` and run under qemu-aarch64,
// mirroring the header's x86-64 modes (`gc64k` adds a 64 KiB heap run, `o2` adds the -O2 entry). Returns nil or an error.
// !caps: (!fs !exec)
func xatRgRunA64(comp any, qemu any, name any, lp any, bp any, exp any, cerr any, sub any, modes any) any {
	gc := xatRgHas(modes, "gc64k")
	e1 := xatRgRunA64Tier(
		comp,
		qemu,
		"xa-compile-air-a64-to-elf-packed",
		alCat("regress ", name, " [a64]"),
		lp,
		bp,
		exp,
		cerr,
		sub,
		gc,
	)
	if ((!(e1 == nil)) || (!(alTruthy(xatRgHas(modes, "o2"))))) {
		return e1
	} else {
		return xatRgRunA64Tier(
			comp,
			qemu,
			"xa-compile-air-a64-to-elf-o2",
			alCat("regress ", name, " [a64 -O2]"),
			lp,
			bp,
			exp,
			cerr,
			sub,
			gc,
		)
	}
}

// Print the per-mode log lines of one case.
// !caps: !io
func xatRgPrintLines(lines any) any {
	if (lines == nil) {
		return nil
	} else {
		print(alHead(lines))
		return xatRgPrintLines(alTail(lines))
	}
}

// Check monotonic filename order before allocating merge runs.
func xatSortedStrsP(prev any, xs any) any {
	return alOr(
		(xs == nil),
		func() any {
			return alAnd(
				(!(alTruthy(xatStrLt(alHead(xs), prev)))),
				func() any {
					return xatSortedStrsP(alHead(xs), alTail(xs))
				},
			)
		},
	)
}

// Compare filename bytes using the same lexicographic order as canonical map keys.
func xatStrLt(a any, b any) any {
	return (xaStdCmpStr(a, b) < 0)
}

// Take half of a filename list; reversing this prefix does not change the sort result.
func xatSortStrsSplit(xs any, n any, left any) (any, any) {
	if (n == 0) {
		return left, xs
	} else {
		return xatSortStrsSplit(alTail(xs), alWrap((n - 1)), alCons(alHead(xs), left))
	}
}

// Merge two ordered runs, building the prefix reversed for a tail-recursive merge.
func xatSortStrsMerge(a any, b any, acc any) any {
	if (a == nil) {
		return xatRevPrepend(acc, b)
	} else if (b == nil) {
		return xatRevPrepend(acc, a)
	} else if alTruthy(xatStrLt(alHead(b), alHead(a))) {
		return xatSortStrsMerge(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xatSortStrsMerge(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Sort a filename list in O(n log n), or reuse a run already in bytewise order.
func xatSortStrs(xs any) any {
	if ((xs == nil) || alTruthy(xatSortedStrsP(alHead(xs), alTail(xs)))) {
		return xs
	} else {
		left, right := xatSortStrsSplit(xs, alWrap(alDiv(xatListLen(xs), 2)), nil)
		return xatSortStrsMerge(xatSortStrs(left), xatSortStrs(right), nil)
	}
}

// Validate a regression header mode token (`o1`, `o2`, `gc64k`, `eval`, `a64`, `noa64`, `notc`).
func xatRgModeValid(m any) any {
	return (alEqual(m, "o1") ||
		alEqual(m, "o2") ||
		alEqual(m, "gc64k") ||
		alEqual(m, "eval") ||
		alEqual(m, "a64") ||
		alEqual(m, "noa64") ||
		alEqual(m, "notc"))
}

// Strict parse of "a,b,c": returns (err . modes); err non-nil on empty/unknown token or no mode.
func xatRgModesLoop(s any, acc any) any {
	c := stringFind(s, ",", 0)
	tok := xatTrim(func() any { if (c < 0) { return s }; return alSub(s, 0, c) }())
	if (!alTruthy(xatRgModeValid(tok))) {
		return alCons(alCat("unknown or empty mode '", xatTrunc(tok, 40), "' (valid: o1,o2,gc64k,eval,a64,noa64,notc, lowercase)"), nil)
	} else if (c < 0) {
		return alCons(nil, reverse(alCons(tok, acc)))
	} else {
		return xatRgModesLoop(alSub(s, alWrap((c + 1)), alLen(s)), alCons(tok, acc))
	}
}

// Check whether a specific mode token is present in a regression case's mode list.
func xatRgHas(modes any, m any) any {
	if (modes == nil) {
		return nil
	} else if alEqual(alHead(modes), m) {
		return true
	} else {
		return xatRgHas(alTail(modes), m)
	}
}

// Filter to regression `.aln` names; reversing here tends to restore checkout order.
func xatRgCollectFiles(files any, acc any) any {
	if (files == nil) {
		return acc
	} else {
		f := alHead(files)
		if (alTruthy(xatEndswith(f, ".aln")) && (alLen(f) > 4)) {
			return xatRgCollectFiles(alTail(files), alCons(f, acc))
		} else {
			return xatRgCollectFiles(alTail(files), acc)
		}
	}
}

// Detect potentially heavy regression cases (large source or >=10000 loop/size literals) for LPT front-loading.
func xatRgHeavySrcP(src any) any {
	return ((alLen(src) >= 1200) || (stringFind(src, "0000", 0) >= 0))
}

// Prepend a unit onto bucket index `bidx` of the 14-slot LPT bucket vector.
func xatRgPushBkt(bkts any, bidx any, unit any) any {
	return alPut(bkts, bidx, alCons(unit, alAt(bkts, bidx)))
}

// Flatten the 14-slot LPT bucket vector (0..13, heaviest first) into one ordered work-unit list.
func xatRgFlattenBkts(bkts any, idx any, acc any) any {
	if (idx < 0) {
		return acc
	} else {
		return xatRgFlattenBkts(bkts, alWrap((idx - 1)), xatRevPrepend(alAt(bkts, idx), acc))
	}
}

// Build work units for one case across 14 LPT priority buckets (heavy eval/a64/o2/o1 first, then normal, with fast
// eval last). Unit vector layout: #(rg uid kind name lp exp cerr sub modes)
// !caps: !fs
func xatRgPrepareLoop(files any, dir any, qemu any, specsRev any, bkts any) (any, any) {
	if (files == nil) {
		return reverse(specsRev), xatRgFlattenBkts(bkts, 13, nil)
	} else {
		f := alHead(files)
		name := alSub(f, 0, alWrap((alLen(f) - 4)))
		lp := xatPathJoin(dir, f)
		ep := xatPathJoin(dir, alCat(name, ".expected"))
		src := readFile(lp)
		hdr := xatFirstLine(src)
		if (!(alTruthy(xatStartswith(hdr, ";; regress:")))) {
			pe := alCat("regress ", name, ": first line must be ';; regress: modes=o1,o2,gc64k,eval' (got '", xatTrunc(hdr, 80), "')")
			return xatRgPrepareLoop(
				alTail(files),
				dir,
				qemu,
				alCons([]any{f, name, lp, nil, "", nil, "", pe}, specsRev),
				bkts,
			)
		} else if (!alTruthy(xatStatExists(ep))) {
			pe := alCat("regress ", name, ": missing ", name, ".expected")
			return xatRgPrepareLoop(
				alTail(files),
				dir,
				qemu,
				alCons([]any{f, name, lp, nil, "", nil, "", pe}, specsRev),
				bkts,
			)
		} else {
			mpos := stringFind(hdr, "modes=", 0)
			mres := xatRgModesLoop(
				func() any { if (mpos < 0) { return "o1,o2,gc64k,eval" }; return alSub(hdr, alWrap((mpos + 6)), alLen(hdr)) }(),
				nil,
			)
			exp := xatFirstLine(readFile(ep))
			if (!(alHead(mres) == nil)) {
				pe := alCat("regress ", name, ": bad header modes: ", alHead(mres))
				return xatRgPrepareLoop(
					alTail(files),
					dir,
					qemu,
					alCons([]any{f, name, lp, nil, exp, nil, "", pe}, specsRev),
					bkts,
				)
			} else if (alTail(mres) == nil) {
				pe := alCat("regress ", name, ": no modes would execute")
				return xatRgPrepareLoop(
					alTail(files),
					dir,
					qemu,
					alCons([]any{f, name, lp, nil, exp, nil, "", pe}, specsRev),
					bkts,
				)
			} else {
				modes := xatRgEffectiveModes(alTail(mres))
				cerr := xatStartswith(exp, "COMPILE-ERROR:")
				sub := func() any { if alTruthy(cerr) { return xatTrim(alSub(exp, 14, alLen(exp))) }; return "" }()
				spec := []any{f, name, lp, modes, exp, cerr, sub, nil}
				heavy := alAnd((!alTruthy(cerr)), func() any { return xatRgHeavySrcP(src) })
				hasO1 := alOr(xatRgHas(modes, "o1"), func() any { return xatRgHas(modes, "gc64k") })
				b1 := func() any {
					if alTruthy(xatRgHas(modes, "eval")) {
						return xatRgPushBkt(
							bkts,
							func() any { if alTruthy(heavy) { return 0 }; return 13 }(),
							[]any{alSym("rg"), alCat(name, ":eval"), alSym("eval"), name, lp, exp, cerr, sub, modes},
						)
					} else {
						return bkts
					}
				}()
				b2 := func() any {
					if (alTruthy(xatRgHas(modes, "a64")) && (!(alEqual(qemu, "")))) {
						return xatRgPushBkt(
							b1,
							func() any { if alTruthy(heavy) { return 1 }; return 7 }(),
							[]any{alSym("rg"), alCat(name, ":a64"), alSym("a64"), name, lp, exp, cerr, sub, modes},
						)
					} else {
						return b1
					}
				}()
				b3 := func() any {
					if alTruthy(xatRgHas(modes, "o2")) {
						return xatRgPushBkt(
							b2,
							func() any { if alTruthy(heavy) { return 5 }; return 11 }(),
							[]any{alSym("rg"), alCat(name, ":o2"), alSym("o2"), name, lp, exp, cerr, sub, modes},
						)
					} else {
						return b2
					}
				}()
				b4 := func() any {
					if alTruthy(hasO1) {
						return xatRgPushBkt(
							b3,
							func() any { if alTruthy(heavy) { return 6 }; return 12 }(),
							[]any{alSym("rg"), alCat(name, ":o1"), alSym("o1"), name, lp, exp, cerr, sub, modes},
						)
					} else {
						return b3
					}
				}()
				b5 := func() any {
					if alTruthy(xatRgHas(modes, "notc")) {
						return xatRgPushBkt(
							b4,
							func() any { if alTruthy(heavy) { return 2 }; return 8 }(),
							[]any{alSym("rg"), alCat(name, ":notc"), alSym("notc"), name, lp, exp, cerr, sub, modes},
						)
					} else {
						return b4
					}
				}()
				return xatRgPrepareLoop(alTail(files), dir, qemu, alCons(spec, specsRev), b5)
			}
		}
	}
}

// Prepare Phase 23 corpus once: returns #(err msg) or #(ok case-specs units qemu).
// !caps: (!fs !exec)
func xatRgPrepare(cfg any, td any) any {
	dir := alGet(cfg, "regress-dir")
	st := sysStat(dir)
	if (st == nil) {
		return []any{
			alSym("err"),
			alCat("Regress: corpus directory '", dir, "' missing (required in-repo test input)"),
		}
	} else if (!((nth(2, st) & 61440) == 16384)) {
		return []any{alSym("err"), alCat("Regress: '", dir, "' is not a corpus directory")}
	} else {
		qemu := xatWhich("qemu-aarch64")
		entries := sysReaddir(dir)
		sorted := xatSortStrs(xatRgCollectFiles(entries, nil))
		if (sorted == nil) {
			return []any{alSym("err"), alCat("Regress: 0 cases found in '", dir, "' (empty corpus is a failure)")}
		} else {
			specs, units := xatRgPrepareLoop(
	sorted,
	dir,
	qemu,
	nil,
	[]any{nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil},
)
			return []any{alSym("ok"), specs, units, qemu}
		}
	}
}

// Verify that an expected-compile-error regression case actually failed compilation and emitted the required substring `sub`.
func xatRgCheckCerrRes(ok any, comb any, sub any, label any) any {
	if alTruthy(ok) {
		return alCat(label, " expected compile failure containing '", sub, "' but compilation succeeded")
	} else if alTruthy(xatContains(comb, sub)) {
		return nil
	} else {
		return alCat(label, " compile failed without '", sub, "': ", xatTrunc(comb, 200))
	}
}

// Execute the standalone eval regression unit for one case without requiring a compiler daemon.
// !caps: (!fs !exec)
func xatRgExecEval(evalBin any, name any, lp any, exp any, cerr any, sub any) any {
	return []any{
		alCons("eval", xatRgNoteLine(
			name,
			"eval",
			func() any {
				if (alEqual(evalBin, "") || (xatStatExists(evalBin) == nil)) {
					return alCat("regress ", name, " eval: alien-eval binary '", evalBin, "' not found (part of the toolchain; cannot skip)")
				} else if alTruthy(cerr) {
					return xatRgExpectEvalCerr(
						[]any{evalBin, "--eval-file", lp, "--call", "main"},
						sub,
						alCat("regress ", name, " eval"),
					)
				} else {
					return xatRgExpectLine(
						[]any{evalBin, "--eval-file", lp, "--call", "main"},
						exp,
						alCat("regress ", name, " eval"),
					)
				}
			}(),
		)),
	}
}

// Execute the x86-64 -O1 unit (o1 + gc64k sharing ONE -O1 compile).
// Returns (values pairs dm-healthy).
// !caps: (!fs !net !exec)
func xatRgExecO1(dm any, comp any, td any, name any, lp any, exp any, cerr any, sub any, modes any) (any, any) {
	mO1 := xatRgHas(modes, "o1")
	mGc := xatRgHas(modes, "gc64k")
	b1 := xatPathJoin(td, alCat("rg_", name, "_o1"))
	if (alTruthy(mO1) || alTruthy(mGc)) {
		ok0, comb0, dmh := xatDmCompileEx(dm, comp, lp, b1, nil)
		ok1, comb1 := func() any { if (alTruthy(cerr) && (!alTruthy(ok0)) && (!(dm == nil)) && (!(alTruthy(xatContains(comb0, sub))))) { return xatDmColdCompile(comp, lp, b1, nil) }; return alValues(ok0, comb0) }()
		rO1 := func() any {
			if alTruthy(mO1) {
				return alCons("o1", xatRgNoteLine(
					name,
					"O1",
					func() any {
						if alTruthy(cerr) {
							return xatRgCheckCerrRes(ok1, comb1, sub, alCat("regress ", name, " -O1"))
						} else if (!alTruthy(ok1)) {
							return alCat("regress ", name, " -O1 failed: ", xatTrunc(comb1, 240))
						} else {
							return xatRgExpectLine([]any{b1, "--call", "main"}, exp, alCat("regress ", name, " -O1"))
						}
					}(),
				))
			} else {
				return nil
			}
		}()
		rGc := func() any {
			if alTruthy(mGc) {
				return alCons("gc64k", xatRgNoteLine(
					name,
					"GC64K",
					func() any {
						if alTruthy(cerr) {
							return xatRgCheckCerrRes(ok1, comb1, sub, alCat("regress ", name, " GC64K"))
						} else if (!alTruthy(ok1)) {
							return alCat("regress ", name, " GC64K failed: ", xatTrunc(comb1, 240))
						} else {
							return xatRgExpectLine(
								[]any{b1, "--gc-size", "65536", "--call", "main"},
								exp,
								alCat("regress ", name, " GC64K"),
							)
						}
					}(),
				))
			} else {
				return nil
			}
		}()
		xatSafeUnlink(b1)
		acc1 := func() any { if (rGc == nil) { return nil }; return []any{rGc} }()
		return func() any { if (rO1 == nil) { return acc1 }; return alCons(rO1, acc1) }(), dmh
	} else {
		return nil, (!(dm == nil))
	}
}

// Compile and execute one regression case in `-O2` mode (using the daemon with cold-compile fallback on error-text mismatches) and clean up the binary.
// !caps: (!fs !net !exec)
func xatRgExecO2(dm any, comp any, td any, name any, lp any, exp any, cerr any, sub any) (any, any) {
	b2 := xatPathJoin(td, alCat("rg_", name, "_o2"))
	ok0, comb0, dmh := xatDmCompileEx(dm, comp, lp, b2, true)
	ok2, comb2 := func() any { if (alTruthy(cerr) && (!alTruthy(ok0)) && (!(dm == nil)) && (!(alTruthy(xatContains(comb0, sub))))) { return xatDmColdCompile(comp, lp, b2, true) }; return alValues(ok0, comb0) }()
	e2 := func() any {
		if alTruthy(cerr) {
			return xatRgCheckCerrRes(ok2, comb2, sub, alCat("regress ", name, " -O2"))
		} else if (!alTruthy(ok2)) {
			return alCat("regress ", name, " -O2 failed: ", xatTrunc(comb2, 240))
		} else {
			return xatRgExpectLine([]any{b2, "--call", "main"}, exp, alCat("regress ", name, " -O2"))
		}
	}()
	xatSafeUnlink(b2)
	return []any{alCons("o2", xatRgNoteLine(name, "O2", e2))}, dmh
}

// Compile a value case with `--no-typecheck` through compiler `entry`, run it (under `runner`, e.g. qemu-aarch64,
// when non-empty) and, when `gc` is set, again on a 64 KiB heap; unlinks `bp`. Returns nil or an error string.
// !caps: (!fs !exec)
func xatRgNotcTier(comp any, runner any, entry any, label any, lp any, bp any, exp any, gc any) any {
	r := sysExec(
		xatRgTimeout(
			"300",
			[]any{comp, "--call", entry, "--aln-file-arg", lp, "--out-elf", bp, "--no-typecheck"},
		),
		"",
	)
	pre := func() any { if alEqual(runner, "") { return []any{bp} }; return []any{runner, bp} }()
	err := func() any {
		if (!(alHead(r) == 0)) {
			return alCat(label, " compile failed rc=", alStr(alHead(r)), ": ", xatTrunc(alCat(alHead(alTail(r)), nth(2, r)), 200))
		} else {
			e1 := xatRgExpectLine(xatRgTimeout("120", append(pre, []any{"--call", "main"})), exp, label)
			if ((!(e1 == nil)) || (!alTruthy(gc))) {
				return e1
			} else {
				return xatRgExpectLine(
					xatRgTimeout("120", append(pre, []any{"--gc-size", "65536", "--call", "main"})),
					exp,
					alCat(label, " GC64K"),
				)
			}
		}
	}()
	xatSafeUnlink(bp)
	return err
}

// The notc unit reruns a value case with `--no-typecheck`, which skips static checking but keeps every runtime
// guard: x86-64 -O1 and -O2, then AArch64 -O1 and -O2 under qemu-aarch64 when present (`gc64k` in the header also
// runs each -O1 binary on a 64 KiB heap). Returns nil or the first error string.
// !caps: (!fs !exec)
func xatRgExecNotc(comp any, qemu any, td any, name any, lp any, exp any, cerr any, modes any) any {
	gc := xatRgHas(modes, "gc64k")
	bp := xatPathJoin(td, alCat("rg_", name, "_notc"))
	lbl := alCat("regress ", name, " [notc")
	e1 := func() any { if alTruthy(cerr) { return alCat(lbl, "]: notc needs a value case (--no-typecheck turns static type errors into runtime traps)") }; return xatRgNotcTier(comp, "", "xa-compile-air-m4b-elf-packed", alCat(lbl, " -O1]"), lp, bp, exp, gc) }()
	e2 := func() any { if (!(e1 == nil)) { return e1 }; return xatRgNotcTier(comp, "", "xa-compile-air-m4b-elf-o2", alCat(lbl, " -O2]"), lp, bp, exp, nil) }()
	e3 := func() any {
		if ((!(e2 == nil)) || alEqual(qemu, "")) {
			return e2
		} else {
			return xatRgNotcTier(
				comp,
				qemu,
				"xa-compile-air-a64-to-elf-packed",
				alCat(lbl, " a64 -O1]"),
				lp,
				bp,
				exp,
				gc,
			)
		}
	}()
	if ((!(e3 == nil)) || alEqual(qemu, "")) {
		return e3
	} else {
		return xatRgNotcTier(
			comp,
			qemu,
			"xa-compile-air-a64-to-elf-o2",
			alCat(lbl, " a64 -O2]"),
			lp,
			bp,
			exp,
			nil,
		)
	}
}

// Return true when a regression work unit (`'o1` or `'o2`) benefits from a warm x86-64 compiler daemon.
func xatRgUnitNeedsDmP(unit any) any {
	k := alAt(unit, 2)
	return (alEq(k, alSym("o1")) || alEq(k, alSym("o2")))
}

// Execute one regress work unit; returns (cons pairs dm-healthy).
// !caps: (!fs !net !exec)
func xatRgExecUnit(dm any, comp any, evalBin any, qemu any, td any, unit any) any {
	kind := alAt(unit, 2)
	name := alAt(unit, 3)
	lp := alAt(unit, 4)
	exp := alAt(unit, 5)
	cerr := alAt(unit, 6)
	sub := alAt(unit, 7)
	modes := alAt(unit, 8)
	if alEq(kind, alSym("eval")) {
		return alCons(xatRgExecEval(evalBin, name, lp, exp, cerr, sub), (!(dm == nil)))
	} else if alEq(kind, alSym("o1")) {
		ps, h := xatRgExecO1(dm, comp, td, name, lp, exp, cerr, sub, modes)
		return alCons(ps, h)
	} else if alEq(kind, alSym("o2")) {
		ps, h := xatRgExecO2(dm, comp, td, name, lp, exp, cerr, sub)
		return alCons(ps, h)
	} else if alEq(kind, alSym("notc")) {
		return alCons([]any{alCons("notc", xatRgNoteLine(name, "notc", xatRgExecNotc(comp, qemu, td, name, lp, exp, cerr, modes)))}, (!(dm == nil)))
	} else {
		e := xatRgRunA64(
			comp,
			qemu,
			name,
			lp,
			xatPathJoin(td, alCat("rg_", name, "_a64")),
			exp,
			cerr,
			sub,
			modes,
		)
		return alCons([]any{alCons("a64", xatRgNoteLine(name, "a64", e))}, (!(dm == nil)))
	}
}

// Record per-mode `(mode . result)` pairs from a completed regression unit into `res-map` keyed by `<name>:<mode>`.
func xatRgStorePairs(resMap any, name any, pairs any) any {
	if (pairs == nil) {
		return resMap
	} else {
		p := alHead(pairs)
		return xatRgStorePairs(alPut(resMap, alCat(name, ":", alHead(p)), alTail(p)), name, alTail(pairs))
	}
}

// Synthesize failure result pairs for every mode owned by a regression unit when a worker crashes before returning results.
func xatRgUnitFailPairs(unit any, msg any) any {
	kind := alAt(unit, 2)
	modes := alAt(unit, 8)
	if alEq(kind, alSym("eval")) {
		return []any{alCons("eval", alCons(msg, nil))}
	} else if alEq(kind, alSym("o1")) {
		b := func() any { if alTruthy(xatRgHas(modes, "gc64k")) { return []any{alCons("gc64k", alCons(msg, nil))} }; return nil }()
		if alTruthy(xatRgHas(modes, "o1")) {
			return alCons(alCons("o1", alCons(msg, nil)), b)
		} else {
			return b
		}
	} else if alEq(kind, alSym("o2")) {
		return []any{alCons("o2", alCons(msg, nil))}
	} else if alEq(kind, alSym("notc")) {
		return []any{alCons("notc", alCons(msg, nil))}
	} else {
		return []any{alCons("a64", alCons(msg, nil))}
	}
}

// Serial execution of all regress units with one warm daemon.
// !caps: (!fs !net !exec)
func xatRgSerialLoop(units any, dm any, comp any, evalBin any, qemu any, td any, resMap any) any {
	if (units == nil) {
		xatDmStop(dm)
		return resMap
	} else {
		u := alHead(units)
		r := xatRgExecUnit(dm, comp, evalBin, qemu, td, u)
		dm2 := func() any { if alTruthy(alTail(r)) { return dm }; return nil }()
		return xatRgSerialLoop(
			alTail(units),
			dm2,
			comp,
			evalBin,
			qemu,
			td,
			xatRgStorePairs(resMap, alAt(u, 3), alHead(r)),
		)
	}
}

// Parallel worker for standalone Phase 23 (`--only 23` / `--phases 23`).
// Lazily starts one private warm compiler daemon on its first o1/o2 unit and stops it on nil.
// Actor worker executing regression cases on demand inside `xa-try` and sending results back to the pool.
// !caps: (!actors !fs !net !exec !try)
func xatRgWorker(parent any, wid any, comp any, evalBin any, qemu any, td any, dm any, dmTried any) any {
	msg := recv()
	if (msg == nil) {
		xatDmStop(dm)
		return nil
	} else {
		needDm := alAnd(
			(dm == nil),
			func() any {
				return alAnd((!alTruthy(dmTried)), func() any { return xatRgUnitNeedsDmP(msg) })
			},
		)
		dm2 := func() any { if alTruthy(needDm) { return xatDmStart(comp, td, alCat("rg", alStr(wid))) }; return dm }()
		tried2 := func() any { if alTruthy(needDm) { return true }; return dmTried }()
		name := alAt(msg, 3)
		tr := xaTry(
			func() any {
				return xatRgExecUnit(dm2, comp, evalBin, qemu, td, msg)
			},
		)
		okP := (vecp(tr) && alEq(alAt(tr, 0), alSym("ok")))
		pairs := func() any { if alTruthy(okP) { return alHead(alAt(tr, 1)) }; return xatRgUnitFailPairs(msg, alCat("regress ", name, ": worker exception: ", alStr(alAt(tr, 1)))) }()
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
		return xatRgWorker(parent, wid, comp, evalBin, qemu, td, dm3, tried2)
	}
}

// Spawn and monitor `n` regression worker actors for the parallel regression runner.
// !caps: (!actors !fs !net !exec !try)
func xatRgSpawnWorkers(parent any, comp any, evalBin any, qemu any, td any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(xatRgWorker, []any{parent, n, comp, evalBin, qemu, td, nil, nil})
		monitor(pid)
		return xatRgSpawnWorkers(parent, comp, evalBin, qemu, td, alWrap((n - 1)), alCons(pid, acc))
	}
}

// Seed each spawned regression pool worker with its initial case (or nil shutdown sentinel).
// !caps: !actors
func xatRgDispatchInit(pids any, jobs any, pend any, active any) any {
	if (pids == nil) {
		return alValues(jobs, pend, active)
	} else if (jobs == nil) {
		send(alHead(pids), nil)
		return xatRgDispatchInit(alTail(pids), nil, pend, active)
	} else {
		send(alHead(pids), alHead(jobs))
		return xatRgDispatchInit(
			alTail(pids),
			alTail(jobs),
			alWrap((pend + 1)),
			alPut(active, alHead(pids), alHead(jobs)),
		)
	}
}

// Mark all remaining queued regression units as failed if every pool worker crashes before the queue drains.
func xatRgFailQueuedUnits(remJobs any, reason any, resMap any) any {
	if (remJobs == nil) {
		return resMap
	} else {
		u := alHead(remJobs)
		name := alAt(u, 3)
		msg := alCat("regress ", name, ": not run (all pool workers crashed: ", alStr(reason), ")")
		return xatRgFailQueuedUnits(
			alTail(remJobs),
			reason,
			xatRgStorePairs(resMap, name, xatRgUnitFailPairs(u, msg)),
		)
	}
}

// Waits until both pending == 0 AND alive == 0 (every worker completed xat-dm-stop and exited).
// Coordinate the monitored regression worker pool, handling completions, refills, and `(down pid reason)` crashes.
// !caps: !actors
func xatRgPoolLoop(remJobs any, pending any, alive any, resMap any, active any) any {
	if ((pending <= 0) && (alive <= 0)) {
		return resMap
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
			wpid := nth(1, msg)
			reason := nth(2, msg)
			cur := alGet(active, wpid)
			nalive := alWrap((alive - 1))
			if (cur == nil) {
				return xatRgPoolLoop(remJobs, pending, nalive, resMap, active)
			} else {
				nactive := alDel(active, wpid)
				name := alAt(cur, 3)
				cmsg := alCat("regress ", name, ": worker crashed (", alStr(reason), ")")
				nmap := xatRgStorePairs(resMap, name, xatRgUnitFailPairs(cur, cmsg))
				npend := alWrap((pending - 1))
				if ((npend <= 0) && pairp(remJobs)) {
					return xatRgPoolLoop(nil, 0, nalive, xatRgFailQueuedUnits(remJobs, reason, nmap), nactive)
				} else {
					return xatRgPoolLoop(remJobs, npend, nalive, nmap, nactive)
				}
			}
		} else if (vecp(msg) && (alLen(msg) == 4) && alEq(alAt(msg, 0), alSym("rg-ok"))) {
			wpid := alAt(msg, 1)
			name := alAt(msg, 2)
			nmap := xatRgStorePairs(resMap, name, alAt(msg, 3))
			if (remJobs == nil) {
				send(wpid, nil)
				return xatRgPoolLoop(nil, alWrap((pending - 1)), alive, nmap, alDel(active, wpid))
			} else {
				send(wpid, alHead(remJobs))
				return xatRgPoolLoop(alTail(remJobs), pending, alive, nmap, alPut(active, wpid, alHead(remJobs)))
			}
		} else {
			return xatRgPoolLoop(remJobs, pending, alive, resMap, active)
		}
	}
}

// Order a regression case's active execution modes (`o1`, `o2`, `gc64k`, `eval`, `notc`, then `a64` when
// qemu-aarch64 is present) for deterministic result reporting.
func xatRgDisplayModes(modes any, qemu any) any {
	tail := func() any { if (alTruthy(xatRgHas(modes, "a64")) && (!(alEqual(qemu, "")))) { return []any{"a64"} }; return nil }()
	n := func() any { if alTruthy(xatRgHas(modes, "notc")) { return alCons("notc", tail) }; return tail }()
	a := func() any { if alTruthy(xatRgHas(modes, "eval")) { return alCons("eval", n) }; return n }()
	b := func() any { if alTruthy(xatRgHas(modes, "gc64k")) { return alCons("gc64k", a) }; return a }()
	c := func() any { if alTruthy(xatRgHas(modes, "o2")) { return alCons("o2", b) }; return b }()
	if alTruthy(xatRgHas(modes, "o1")) {
		return alCons("o1", c)
	} else {
		return c
	}
}

// Gather per-mode errors and log lines for a single regression case in display order, flagging any missing worker result.
func xatRgCollectCaseModes(name any, dmodes any, resMap any, errs any, logs any) any {
	if (dmodes == nil) {
		return alCons(xatFirstErr(reverse(errs)), reverse(logs))
	} else {
		m := alHead(dmodes)
		r := alGet(resMap, alCat(name, ":", m))
		if (r == nil) {
			me := alCat("regress ", name, " [", m, "]: missing worker result")
			return xatRgCollectCaseModes(name, alTail(dmodes), resMap, alCons(me, errs), logs)
		} else {
			return xatRgCollectCaseModes(
				name,
				alTail(dmodes),
				resMap,
				alCons(alHead(r), errs),
				func() any { if (alTail(r) == nil) { return logs }; return alCons(alTail(r), logs) }(),
			)
		}
	}
}

// Tally passed regression specs, print per-case diagnostic lines, and concatenate all errors in deterministic spec order.
// !caps: !io
func xatRgFinishSpecs(specs any, resMap any, qemu any, npass any, errs any) any {
	if (specs == nil) {
		return []any{npass, errs}
	} else {
		sp := alHead(specs)
		name := alAt(sp, 1)
		modes := alAt(sp, 3)
		prepErr := alAt(sp, 7)
		if (!(prepErr == nil)) {
			return xatRgFinishSpecs(
				alTail(specs),
				resMap,
				qemu,
				npass,
				alCat(errs, func() any { if alEqual(errs, "") { return "" }; return "\n" }(), prepErr),
			)
		} else {
			dmodes := xatRgDisplayModes(modes, qemu)
			res := xatRgCollectCaseModes(name, dmodes, resMap, nil, nil)
			e := alHead(res)
			_p := xatRgPrintLines(alTail(res))
			if (e == nil) {
				return xatRgFinishSpecs(alTail(specs), resMap, qemu, alWrap((npass + 1)), errs)
			} else {
				return xatRgFinishSpecs(
					alTail(specs),
					resMap,
					qemu,
					npass,
					alCat(errs, func() any { if alEqual(errs, "") { return "" }; return "\n" }(), e),
				)
			}
		}
	}
}

// True iff any prepared regression case lists the `notc` mode (whose AArch64 builds need qemu-aarch64).
func xatRgAnyNotcP(specs any) any {
	if (specs == nil) {
		return nil
	} else if alTruthy(xatRgHas(alAt(alHead(specs), 3), "notc")) {
		return true
	} else {
		return xatRgAnyNotcP(alTail(specs))
	}
}

// Aggregate Phase 23 results in deterministic sorted order, printing [SKIP] / lines / [PASS].
// !caps: (!io !fs)
func xatRgAggregate(prep any, resMap any, td any, t0 any) any {
	specs := alAt(prep, 1)
	qemu := alAt(prep, 3)
	_qsk := func() any { if alEqual(qemu, "") { return xatSkip("qemu-aarch64", "regress a64", td) }; return nil }()
	_nsk := func() any { if (alEqual(qemu, "") && alTruthy(xatRgAnyNotcP(specs))) { return xatSkip("qemu-aarch64", "regress notc a64", td) }; return nil }()
	res := xatRgFinishSpecs(specs, resMap, qemu, 0, "")
	n := alHead(res)
	errs := nth(1, res)
	if (!(alEqual(errs, ""))) {
		return errs
	} else if (n == 0) {
		return "Regress: 0 cases passed"
	} else {
		print(alCat("  [PASS] Regress (", alStr(xatMsSince(t0)), " ms): ", alStr(n), " tests/regress cases (-O1/-O2/GC64K/eval + a64/notc per header) OK"))
		return nil
	}
}

// Phase 23: run the `tests/regress/` corpus (sequentially or in parallel) across -O1, -O2, GC64K, eval and a64 modes.
// !caps: (!io !fs !net !exec !actors !try)
func xatRunRegress(cfg any, td any) any {
	t0 := sysTimeNs()
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	jobs := alGet(cfg, "jobs")
	prep := xatRgPrepare(cfg, td)
	if alEq(alAt(prep, 0), alSym("err")) {
		return alAt(prep, 1)
	} else {
		units := alAt(prep, 2)
		qemu := alAt(prep, 3)
		nu := xatListLen(units)
		resMap := func() any {
			if (nu == 0) {
				return map[any]any{}
			} else if (jobs <= 1) {
				dm := xatDmStart(comp, td, "rg0")
				return xatRgSerialLoop(units, dm, comp, evalBin, qemu, td, map[any]any{})
			} else {
				nw := func() any { if (jobs < nu) { return jobs }; return nu }()
				pids := xatRgSpawnWorkers(self(), comp, evalBin, qemu, td, nw, nil)
				rem, pend, active := xatRgDispatchInit(pids, units, 0, map[any]any{})
				return xatRgPoolLoop(rem, pend, nw, map[any]any{}, active)
			}
		}()
		return xatRgAggregate(prep, resMap, td, t0)
	}
}

// Construct the default test-runner configuration map (paths, jobs=6, all 24 phases).
func xatDefaultCfg() any {
	m := map[any]any{}
	m_2 := alPut(m, "dir", "src")
	m_3 := alPut(m_2, "compiler", "build/alien-compiler")
	m_4 := alPut(m_3, "eval", "build/alien-eval")
	m_5 := alPut(m_4, "linker", "build/alien-link")
	m_6 := alPut(m_5, "cli", "build/alien")
	m_7 := alPut(m_6, "regress-dir", "tests/regress")
	m_8 := alPut(m_7, "only", -1)
	m_9 := alPut(m_8, "jobs", 6)
	m_10 := alPut(m_9, "phases", nil)
	m_11 := alPut(m_10, "worker", nil)
	m_12 := alPut(m_11, "skip-out", "")
	m_13 := alPut(m_12, "summary-out", "")
	m_14 := alPut(m_13, "work-dir", "")
	return m_14
}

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

// Validate and store `--jobs N` (strictly 1..16).
func xatParseJobs(cfg any, v any) any {
	if ((alLen(v) > 0) && (alLen(v) <= 2) && alTruthy(xatAllDigits(v, 0, alLen(v)))) {
		n := alInt(v)
		if ((n >= 1) && (n <= 16)) {
			return alPut(cfg, "jobs", n)
		} else {
			return alPut(cfg, "bad-arg", alCat("--jobs expects an integer 1..16, got '", xatTrunc(v, 40), "'"))
		}
	} else {
		return alPut(cfg, "bad-arg", alCat("--jobs expects an integer 1..16, got '", xatTrunc(v, 40), "'"))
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
	if ((alGet(cfg, "bad-arg") == nil) &&
		(alGet(cfg, "only") >= 0) &&
		(!(alGet(cfg, "phases") == nil))) {
		return alPut(cfg, "bad-arg", "--only and --phases cannot be combined")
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
			alCat("PATH=/usr/bin:/bin; umask 077; d=$1; ", "if [ -n \"$d\" ]; then mkdir -p -- \"$d\" || exit 1; else d=${TMPDIR:-/tmp}; fi; ", "case $d in /*) ;; *) d=$PWD/$d ;; esac; mktemp -d -- \"$d/xa_self_test.XXXXXXXX\""),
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

// Dispatch phase index 0..23 to its runner, skipping Phase 3 if Phase 1 did not produce parity output.
// !caps: (!io !fs !net !exec !actors !try)
func xatRunPhaseN(n any, cfg any, td any, pexp any) any {
	if (n == 0) {
		return alValues(xatRunPhase0(cfg), pexp)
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

// Pretty-print each `tool|label` record from `skips.log` in the final test summary.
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
			print(alCat("  [SKIP] ", alSub(line, alWrap((bar + 1)), alLen(line)), ": ", alSub(line, 0, bar), " not found"))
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
		e, pe2 := xatRunPhaseN(n, cfg, td, pexp)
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
			print(alCat("  [SKIP] Phase ", alStr(n), " executed nothing (prerequisite phase did not pass)"))
			return xatRunPhaseList(alTail(phases), cfg, td, pexp2, npass, fails, nws, alWrap((nps + 1)))
		} else {
			print(alCat("  [FAIL] ", e))
			return xatRunPhaseList(alTail(phases), cfg, td, pexp2, npass, alCons(e, fails), nws, nps)
		}
	}
}

// Sequential 0..23 phase runner honoring `--only` and tracking passed, passed-with-skips, skipped, and failed phases.
// !caps: (!io !fs !net !exec !actors !try)
func xatRunAll(n any, cfg any, td any, pexp any, npass any, fails any, nws any, nps any) any {
	if (n >= xatTotalPhases()) {
		return []any{npass, reverse(fails), nws, nps}
	} else if ((alGet(cfg, "only") >= 0) && (!(n == alGet(cfg, "only")))) {
		return xatRunAll(alWrap((n + 1)), cfg, td, pexp, npass, fails, nws, nps)
	} else {
		sk0 := xatSkipCount(td)
		e, pe2 := xatRunPhaseN(n, cfg, td, pexp)
		pexp2 := func() any { if (n == 1) { return pe2 }; return pexp }()
		if (e == nil) {
			return xatRunAll(
				alWrap((n + 1)),
				cfg,
				td,
				pexp2,
				alWrap((npass + 1)),
				fails,
				func() any { if (xatSkipCount(td) > sk0) { return alWrap((nws + 1)) }; return nws }(),
				nps,
			)
		} else if alEq(e, alSym("xat-skipped")) {
			print(alCat("  [SKIP] Phase ", alStr(n), " executed nothing (prerequisite phase did not pass)"))
			return xatRunAll(alWrap((n + 1)), cfg, td, pexp2, npass, fails, nws, alWrap((nps + 1)))
		} else {
			print(alCat("  [FAIL] ", e))
			return xatRunAll(alWrap((n + 1)), cfg, td, pexp2, npass, alCons(e, fails), nws, nps)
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
			print("Skipped checks (optional tool missing; NOT counted as PASS):")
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
				print(alCat("PASSED WITH ", alStr(nskip), " SKIPPED CHECKS: ", alStr(alWrap((npass - nws))), " phases fully passed, ", alStr(nws), " passed with skipped sub-checks, ", alStr(nps), " phases skipped entirely; optional tools missing (see [SKIP] lines; skipped checks are NOT verified) (", alStr(totMs), " ms total)"))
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
		[]any{alSym("phase"), 2, "2"},
		[]any{alSym("phase"), 16, "17"},
		[]any{alSym("phase"), 17, "18"},
		[]any{alSym("phase"), 4, "5"},
		[]any{alSym("phase"), 20, "21"},
		[]any{alSym("phase"), 21, "22"},
		[]any{alSym("phase"), 13, "14"},
		[]any{alSym("phase"), 14, "15"},
		[]any{alSym("phase"), 5, "6"},
		[]any{alSym("phase"), 9, "10"},
		[]any{alSym("phase"), 8, "9"},
		[]any{alSym("phase"), 11, "12"},
		[]any{alSym("phase"), 18, "19"},
		[]any{alSym("phase"), 15, "16"},
		[]any{alSym("phase"), 10, "11"},
		[]any{alSym("phase"), 0, "0"},
		[]any{alSym("phase"), 12, "13"},
		[]any{alSym("phase"), 3, "4"},
		[]any{alSym("phase"), 1, "1,3"},
		[]any{alSym("phase"), 19, "20"},
		[]any{alSym("phase"), 7, "8"},
		[]any{alSym("phase"), 6, "7"},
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
	allJobs := xatAppendList(xatLptPhaseBuckets(), rgUnits)
	nj := xatListLen(allJobs)
	nw := func() any { if (jobs < nj) { return jobs }; return nj }()
	pids := xatUnifiedSpawnWorkers(self(), selfExe, baseArgs, comp, evalBin, rgQemu, td, nw, nil)
	rem, pend, active := xatRgDispatchInit(pids, allJobs, 0, map[any]any{})
	phMap, rgMap := xatUnifiedPoolLoop(rem, pend, nw, map[any]any{}, map[any]any{}, active)
	baseRes := xatAggregateBuckets(0, xatCanonicalSpecs22(), td, phMap, 0, nil, 0, 0)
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
	return "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..16)] [--work-dir ABS] [--help|-h]\n  --work-dir is a parent for per-run scratch; existing contents are preserved.\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test"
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

// Directory of the running binary from the kernel (/proc/<our pid>/exe via the helper shell's PPID), "" if unknown.
// !caps: !exec
func xatSelfDir() any {
	ex := sysExec([]any{"/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"}, "")
	out := xatTrim(nth(1, ex))
	if ((nth(0, ex) == 0) && (alLen(out) > 1) && (alAt(out, 0) == 47)) {
		return xatDirname(out)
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
// !caps: (!fs-ro !exec)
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
	cfg := func() any { if (alGet(cfg0, "bad-arg") == nil) { return xatResolveDefaults(cfg0) }; return cfg0 }()
	if (!(alGet(cfg, "bad-arg") == nil)) {
		print(alCat("usage error: ", alGet(cfg, "bad-arg")))
		print(xatUsageLine())
		return 2
	} else if (!(alGet(cfg, "help") == nil)) {
		print(xatUsageLine())
		return 0
	} else if ((alGet(cfg, "worker") == nil) && alTruthy(xatSelectedHas6(cfg)) && (!alTruthy(xatCookieOk()))) {
		print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length.")
		print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)")
		return 2
	} else {
		return xatMainRun(t0, cfg)
	}
}

