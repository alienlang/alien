// [Alien pure view (go) | 400 fns, 0 structs | 60 effectful]
// effects: sys-exec=5, spawn=1
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid any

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
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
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
func alApply(fn any, args any) any { _ = args; return fn }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification.
type XaiStrList = []string

type XaiIntList = []int64

type XaiStrSet = map[string]bool

type XaiIntSet = map[int64]bool

type XaiStrIntMap = map[string]int64

type XaiBlkMetaMap = map[string]struct{ Head bool; Tail bool }

type XaiIntIntMap = map[int64]int64

type XaiIntListMap = map[int64]XaiIntList

type XaiDomMap = map[int64]XaiIntSet

type XaiStrStrMap = map[string]string

type XaiStrPair = struct{ Head string; Tail string }

type XaiStrPairList = []XaiStrPair

type XaiIntPair = struct{ Head int64; Tail int64 }

type XaiIntPairList = []XaiIntPair

type XaiRslotsMap = map[int64]any

type XaiInstMap = map[int64][]any

type XaiInstVec = []any

type XaiStateMap = map[int64][]any

type XaiCfgMap = map[string]any

type XaiSymCache = map[string]AlSym

type XaiP1State = []XaiStrSet

type XaiP1StateMap = map[int64]XaiP1State

type XaiRpoFrame = struct{ Head int64; Tail XaiIntList }

type XaiEdge = struct{ Head int64; Tail []any }

type XaiEdgeList = []XaiEdge

type XaiPred[A any] = func(A) bool

type XaiNegChecker = func(any) struct{ Head bool; Tail string }

type XaiNegCaseList = []struct{ Head string; Tail any }

// Hygienic multi-value error-chain binder.
// Each step is:
//   ((ok-var ... err-var) expr [custom-err-expr])
//   (let ((var expr) ...))
//   (guard pred-expr err-expr)
// macro
func xavBindOk(failFn any, steps any, body ...any) any {
	if (steps == nil) {
		if (body == nil) {
			return nil
		} else if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		st := alHead(steps)
		if alEq(alHead(st), alSym("let")) {
			return alQuasiquote(alList(alSym("let*"), alUnquote(alHead(alTail(st))), alList(alSym("xav-bind-ok"), alUnquote(failFn), alUnquote(alTail(steps)), alUnquoteSplice(body))))
		} else if alEq(alHead(st), alSym("guard")) {
			return alQuasiquote(alList(alSym("if"), alList(alSym("not"), alUnquote(alHead(alTail(st)))), alList(alUnquote(failFn), alUnquote(nth(2, st))), alList(alSym("xav-bind-ok"), alUnquote(failFn), alUnquote(alTail(steps)), alUnquoteSplice(body))))
		} else {
			vars := alHead(st)
			expr := alHead(alTail(st))
			okv := alHead(vars)
			errExpr := func() any { if pairp(alTail(alTail(st))) { return nth(2, st) }; return alHead(reverse(vars)) }()
			return alQuasiquote(alList(alSym("bind"), alUnquote(vars), alUnquote(expr), alList(alSym("if"), alList(alSym("null"), alUnquote(okv)), alList(alUnquote(failFn), alUnquote(errExpr)), alList(alSym("xav-bind-ok"), alUnquote(failFn), alUnquote(alTail(steps)), alUnquoteSplice(body)))))
		}
	}
}

// Prepend multiple (list ...) instruction specs onto acc in order.
// macro
func xavPushInsts(acc any, specs ...any) any {
	if (specs == nil) {
		return acc
	} else {
		return alQuasiquote(alList(alSym("cons"), alList(alSym("list"), alUnquoteSplice(alHead(specs))), alList(alSym("xav-push-insts"), alUnquote(acc), alUnquoteSplice(alTail(specs)))))
	}
}

// Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
// macro
func xavNegCase(name any, noalloc any, insts ...any) any {
	return alQuasiquote(alList(alSym("cons"), alUnquote(name), alList(alSym("list"), alList(alSym("list"), alList(alSym("quote"), alSym("xa-ir-dump")), alUnquote(noalloc), nil, alList(alSym("list"), alUnquoteSplice(insts))))))
}

// Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
// macro
func xavNegFramed(name any, noalloc any, fnName any, nslots any, body ...any) any {
	return alQuasiquote(alList(alSym("xav-neg-case"), alUnquote(name), alUnquote(noalloc), alList(alSym("list"), 0, alUnquote(fnName)), alList(alSym("list"), 18, 5), alList(alSym("list"), 1, 5, 4), alList(alSym("list"), 20, alUnquote(nslots)), alList(alSym("list"), 18, 3), alList(alSym("list"), 18, 14), alList(alSym("list"), 18, 15), alUnquoteSplice(body), alList(alSym("list"), 2, 15, 5, -32), alList(alSym("list"), 2, 14, 5, -24), alList(alSym("list"), 2, 3, 5, -16), alList(alSym("list"), 1, 4, 5), alList(alSym("list"), 19, 5), alList(alSym("list"), 21)))
}

// Return a 2-value failure tuple for xav-bind-ok error-chaining.
func xavFail2(msg string) (bool, string) {
	return nil, msg
}

// Return a 3-value failure tuple for xav-bind-ok error-chaining.
func xavFail3(msg string) (bool, any, string) {
	return nil, nil, msg
}

// Write text to stdout without duplicating a trailing newline.
// !caps: !io
func xavWriteStdout(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, alWrap((n - 1))) == 10) {
		return print(alSub(s, 0, alWrap((n - 1))))
	} else {
		return print(s)
	}
}

// Write text to stderr (falling back to stdout when /dev/stderr is absent).
// !caps: (!io !fs-ro)
func xavWriteStderr(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (!(sysStat("/dev/stderr") == nil)) {
		if (alAt(s, -1) == 10) {
			return printErr(alSub(s, 0, alWrap((n - 1))))
		} else {
			return printErr(s)
		}
	} else {
		return xavWriteStdout(s)
	}
}

// Print a formatted CLI error to stderr and return failure exit code 1.
// !caps: (!io !fs-ro)
func xavErr(msg string) int64 {
	xavWriteStderr(alCat("alien-ir-verify: error: ", msg, "\n"))
	return 1
}

// Tail-recursively prepend reversed list elements onto a tail without stack growth.
func xavRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xavRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
func xavAppendFast[A any](xs []A, ys []A) []A {
	return xavRevAppend(reverse(xs), ys)
}

// Return true if every element of a list satisfies an effect-polymorphic predicate.
// !caps: !e
func xavListAllP[A any](pred func(A) bool, xs []A) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xavListAllP(pred, alTail(xs))
	} else {
		return nil
	}
}

// Return true if any element of a list satisfies an effect-polymorphic predicate.
// !caps: !e
func xavListAnyP[A any](pred func(A) bool, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alTruthy(pred(alHead(xs))) {
		return true
	} else {
		return xavListAnyP(pred, alTail(xs))
	}
}

// Left-fold a list using an effect-polymorphic accumulator step function.
// !caps: !e
func xavListFold[A any, B any](f func(B, A) B, acc B, xs []A) B {
	if (xs == nil) {
		return acc
	} else {
		return xavListFold(f, f(acc, alHead(xs)), alTail(xs))
	}
}

// Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
func xavListLenLoop(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xavListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Return proper list length or -1 for dotted lists during strict instruction arity checks.
func xavListLen(xs any) int64 {
	return xavListLenLoop(xs, 0)
}

// Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
// !caps: !io
func xavMsSince(t0 any) int64 {
	dt := (sysTimeNs() - t0)
	if (dt < 0) {
		return 0
	} else {
		return alDiv(dt, 1000000)
	}
}

// Return true if a byte is ASCII space, tab, LF, or CR.
func xavIsWs(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Scan forward past leading ASCII whitespace and return the first non-whitespace index.
func xavTrimLeft(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else if alTruthy(xavIsWs(alAt(s, i))) {
		return xavTrimLeft(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Scan backward past trailing ASCII whitespace and return the trimmed end index.
func xavTrimRight(s string, end int64, lo int64) int64 {
	if (end <= lo) {
		return lo
	} else if alTruthy(xavIsWs(alAt(s, alWrap((end - 1))))) {
		return xavTrimRight(s, alWrap((end - 1)), lo)
	} else {
		return end
	}
}

// Strip leading and trailing ASCII whitespace from a string.
func xavTrim(s string) string {
	n := alLen(s)
	lo := xavTrimLeft(s, 0, n)
	hi := xavTrimRight(s, n, lo)
	if (lo >= hi) {
		return ""
	} else {
		return alSub(s, lo, hi)
	}
}

// Tail-recursively trim trailing CR/LF bytes from command output.
func xavRstripNlLoop(s string, end int64) string {
	if (end <= 0) {
		return ""
	} else {
		cc := alAt(s, alWrap((end - 1)))
		if ((cc == 10) || (cc == 13)) {
			return xavRstripNlLoop(s, alWrap((end - 1)))
		} else {
			return alSub(s, 0, end)
		}
	}
}

// Strip trailing CR/LF characters from a string.
func xavRstripNl(s string) string {
	return xavRstripNlLoop(s, alLen(s))
}

// Cap diagnostic stdout/stderr snippets to a maximum byte length.
func xavTrunc(s string, maxn int64) string {
	if (alLen(s) <= maxn) {
		return s
	} else {
		return alSub(s, 0, maxn)
	}
}

// Match a literal prefix without an interpreted per-byte loop.
func xavStrStartsWithP(s string, pfx string) bool {
	return stringEqAt(s, 0, pfx)
}

// Match a literal suffix, rejecting shorter strings before computing the offset.
func xavStrEndsWithP(s string, sfx string) bool {
	start := alWrap((alLen(s) - alLen(sfx)))
	return alAnd((start >= 0), func() any { return stringEqAt(s, start, sfx) })
}

// Return true if haystack contains the literal substring.
func xavStrContainsP(hay string, needle string) bool {
	return (stringFind(hay, needle, 0) >= 0)
}

// Verify that every byte in a string slice is an ASCII decimal digit (0-9).
func xavAllDigitsP(s string, i int64, end int64) bool {
	if (i >= end) {
		return true
	} else {
		cc := alAt(s, i)
		if ((cc >= 48) && (cc <= 57)) {
			return xavAllDigitsP(s, alWrap((i + 1)), end)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Return true if a byte is an ASCII hexadecimal digit.
func xavIsHexCharP(cc int64) bool {
	return (((cc >= 48) && (cc <= 57)) || ((cc >= 97) && (cc <= 102)) || ((cc >= 65) && (cc <= 70)))
}

// Tail-recursive hex-character check over a string range.
func xavAllHexLoop(s string, i int64, end int64) bool {
	if (i >= end) {
		return true
	} else if alTruthy(xavIsHexCharP(alAt(s, i))) {
		return xavAllHexLoop(s, alWrap((i + 1)), end)
	} else {
		return nil
	}
}

// Return true if a non-empty string consists solely of hexadecimal digits.
func xavAllHexP(s string) bool {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		return xavAllHexLoop(s, 0, n)
	}
}

// Accumulate an unsigned decimal integer from ASCII digits, returning nil on invalid bytes.
func xavParseUintLoop(s string, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xavParseUintLoop(s, alWrap((i + 1)), n, ((acc * 10) + alWrap((c - 48))))
		} else {
			return nil
		}
	}
}

// Parse a non-empty unsigned decimal digit string, or return nil if malformed.
func xavParseUint(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		return xavParseUintLoop(s, 0, n, 0)
	}
}

// Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
func xavHexVal(cc int64) int64 {
	if ((cc >= 48) && (cc <= 57)) {
		return alWrap((cc - 48))
	} else if ((cc >= 97) && (cc <= 102)) {
		return alWrap((cc - 87))
	} else if ((cc >= 65) && (cc <= 70)) {
		return alWrap((cc - 55))
	} else {
		return -1
	}
}

// Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
func xavParseHexLoop(s string, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		d := xavHexVal(alAt(s, i))
		if (d < 0) {
			return nil
		} else {
			return xavParseHexLoop(s, alWrap((i + 1)), n, ((acc * 16) + d))
		}
	}
}

// Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
func xavParseHex(s string) any {
	s1 := func() any { if alTruthy(xavStrStartsWithP(s, "0x")) { return alSub(s, 2, alLen(s)) }; return s }()
	n := alLen(s1)
	if (n == 0) {
		return nil
	} else {
		return xavParseHexLoop(s1, 0, n, 0)
	}
}

// Join a directory path and filename with a single slash separator.
func xavPathJoin(dir string, name string) string {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, alWrap((n - 1))) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Return true if a filesystem path exists according to sys-stat.
// !caps: !fs-ro
func xavFileExistsP(path string) bool {
	return (!(sysStat(path) == nil))
}

// Return true if path is an existing non-directory file with any execute bit set.
// !caps: !fs-ro
func xavExecutableP(path string) bool {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
// !caps: (!fs-ro !exec)
func xavResolveTool(name string) *string {
	if alTruthy(xavExecutableP(alCat("/usr/bin/", name))) {
		return alCat("/usr/bin/", name)
	} else if alTruthy(xavExecutableP(alCat("/bin/", name))) {
		return alCat("/bin/", name)
	} else if alTruthy(xavExecutableP(alCat("/usr/local/bin/", name))) {
		return alCat("/usr/local/bin/", name)
	} else {
		shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac"
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
		found := func() any { if (nth(0, ex) == 0) { return xavTrim(nth(1, ex)) }; return "" }()
		if ((alLen(found) > 0) && alTruthy(xavExecutableP(found))) {
			return found
		} else {
			panic("non-exhaustive")
		}
	}
}

// Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
// !caps: !exec
func xavMktempDir() struct{ Head bool; Tail string } {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_irv.XXXXXXXX\"",
		},
		"",
	)
	rc := nth(0, ex)
	td := xavRstripNl(nth(1, ex))
	if ((rc == 0) && (alLen(td) > 0) && (alAt(td, 0) == 47)) {
		return alCons(true, td)
	} else {
		return alCons(nil, "failed to create private temporary directory")
	}
}

// Recursively delete an absolute scratch directory after verification completes.
// !caps: !exec
func xavRmRf(td *string) any {
	if ((!(td == nil)) && (alLen(td) > 0) && (alAt(td, 0) == 47)) {
		return sysExec([]any{"/bin/rm", "-rf", "--", td}, "")
	} else {
		return nil
	}
}

// Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
// !caps: !exec
func xavRunCmd(argv XaiStrList, label string) (bool, string) {
	res := sysExec(argv, "")
	rc := nth(0, res)
	out := nth(1, res)
	err := nth(2, res)
	if ((rc < 0) || (rc >= 128)) {
		return nil, alCat(label, " SIGNAL CRASH rc=", alStr(rc), " out=", xavTrunc(out, 180), " err=", xavTrunc(err, 180))
	} else if (!(rc == 0)) {
		return nil, alCat(label, " failed rc=", alStr(rc), " out=", xavTrunc(out, 180), " err=", xavTrunc(err, 180))
	} else {
		return true, out
	}
}

// Tail-recursively split a buffer on LF bytes using bytes-find-byte.
func xavSplitLinesLoop(s string, i int64, n int64, acc XaiStrList) XaiStrList {
	if (i >= n) {
		return reverse(acc)
	} else {
		nl := bytesFindByte(s, i, 10)
		if (nl < 0) {
			return reverse(alCons(alSub(s, i, n), acc))
		} else {
			return xavSplitLinesLoop(s, alWrap((nl + 1)), n, alCons(alSub(s, i, nl), acc))
		}
	}
}

// Split subprocess output into a list of newline-delimited lines.
func xavSplitLines(s string) XaiStrList {
	return xavSplitLinesLoop(s, 0, alLen(s), nil)
}

// Insert keys from a source map into a destination map when not already present.
func xavMapUnionKeys[K any, V any](ks []K, src map[K]V, dst map[K]V) map[K]V {
	if (ks == nil) {
		return dst
	} else {
		key := alHead(ks)
		return xavMapUnionKeys(
			alTail(ks),
			src,
			func() any { if alHas(dst, key) { return dst }; return alPut(dst, key, alGet(src, key)) }(),
		)
	}
}

// Union the P1 sets, retaining either input unchanged when they already agree.
func xavMapUnion(a XaiStrSet, b XaiStrSet) XaiStrSet {
	if alEq(a, b) {
		return a
	} else if (alLen(a) == 0) {
		return b
	} else if (alLen(b) == 0) {
		return a
	} else if (alLen(a) < alLen(b)) {
		return xavMapUnionKeys(mapKeys(a), a, b)
	} else {
		return xavMapUnionKeys(mapKeys(b), b, a)
	}
}

// Compare boolean sets without materializing and sorting their keys.
func xavSetEqP[K any](a map[K]bool, b map[K]bool) bool {
	return alEqual(a, b)
}

// Join stack-slot taints. An allocation pointer survives only when both paths agree.
func xavRslotsMergeVal(va any, vb any) any {
	if (alEq(va, true) || alEq(vb, true)) {
		return true
	} else if (alEq(va, alSym("alloc")) && alEq(vb, alSym("alloc"))) {
		return alSym("alloc")
	} else if (alEq(va, alSym("alloc")) || alEq(vb, alSym("alloc"))) {
		return true
	} else if (alEq(va, alSym("uninit")) || alEq(vb, alSym("uninit"))) {
		return alSym("uninit")
	} else if (alEq(va, alSym("nfx")) || alEq(vb, alSym("nfx"))) {
		return alSym("nfx")
	} else {
		return nil
	}
}

// Update only left-hand slots whose taint changes in the join.
func xavRslotsMergeLeft(ks XaiIntList, a XaiRslotsMap, b XaiRslotsMap) XaiRslotsMap {
	if (ks == nil) {
		return a
	} else {
		k := alHead(ks)
		old := alGet(a, k)
		v := xavRslotsMergeVal(old, alGet(b, k))
		return xavRslotsMergeLeft(
			alTail(ks),
			func() any { if alEq(v, old) { return a }; return alPut(a, k, v) }(),
			b,
		)
	}
}

// Add right-only slots, demoting allocation pointers that lack left-hand proof.
func xavRslotsMergeRight(ks XaiIntList, acc XaiRslotsMap, b XaiRslotsMap) XaiRslotsMap {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xavRslotsMergeRight(
			alTail(ks),
			func() any { if alHas(acc, k) { return acc }; return alPut(acc, k, xavRslotsMergeVal(nil, alGet(b, k))) }(),
			b,
		)
	}
}

// Reuse an equal slot map, or update a persistent input only at changed slots.
func xavRslotsMerge(a XaiRslotsMap, b XaiRslotsMap) XaiRslotsMap {
	if alEqual(a, b) {
		return a
	} else if (alLen(a) < alLen(b)) {
		return xavRslotsMerge(b, a)
	} else {
		return xavRslotsMergeRight(mapKeys(b), xavRslotsMergeLeft(mapKeys(a), a, b), b)
	}
}

// Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask.
func xavNfxP(nfx int64, r int64) bool {
	return (!((nfx & xavBit(r)) == 0))
}

// Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
func xavNfxSet(nfx int64, r int64) int64 {
	return (nfx | xavBit(r))
}

// Clear GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
func xavNfxClr(nfx int64, r int64) int64 {
	return (nfx & ((xavBit(r) ^ 65535) & 65535))
}

// Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
func xavNfxPut(nfx int64, r int64, flag any) int64 {
	if alTruthy(flag) {
		return xavNfxSet(nfx, r)
	} else {
		return xavNfxClr(nfx, r)
	}
}

// Collect all .text code labels (0 lbl) across a list of instructions / functions (M2).
func xavCollectCodeLblsInsts(insts any, m XaiStrSet) XaiStrSet {
	if (!pairp(insts)) {
		return m
	} else {
		ins := alHead(insts)
		return xavCollectCodeLblsInsts(
			alTail(insts),
			func() any { if (pairp(ins) && alEqual(alHead(ins), 0) && pairp(alTail(ins))) { return alPut(m, xavLblKey(nth(1, ins)), true) }; return m }(),
		)
	}
}

// Collect all .text code labels defined across a list of `(fn-name . insts)` entries.
func xavCollectCodeLblsFns(fns any, m XaiStrSet) XaiStrSet {
	if (!pairp(fns)) {
		return m
	} else {
		f := alHead(fns)
		return xavCollectCodeLblsFns(
			alTail(fns),
			func() any { if pairp(f) { return xavCollectCodeLblsInsts(alTail(f), m) }; return m }(),
		)
	}
}

// Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts)`.
func xavAmirCollectCodeLbls(fents any, m XaiStrSet) XaiStrSet {
	if (!pairp(fents)) {
		return m
	} else {
		fe := alHead(fents)
		m1 := func() any { if (pairp(fe) && (!(nth(0, fe) == nil))) { return alPut(m, xavLblKey(alStr(nth(0, fe))), true) }; return m }()
		m2 := func() any { if (pairp(fe) && (xavListLen(fe) == 5)) { return xavCollectCodeLblsInsts(nth(4, fe), m1) }; return m1 }()
		return xavAmirCollectCodeLbls(alTail(fents), m2)
	}
}

// Advance past SSE2-scanned whitespace and semicolon line comments in S-expression input.
func xavSkipWs(s string, idx int64, n int64) int64 {
	p := bytesSkipWs(s, idx)
	if (p >= n) {
		return n
	} else if (alAt(s, p) == 59) {
		nl := bytesFindByte(s, alWrap((p + 1)), 10)
		if (nl < 0) {
			return n
		} else {
			return xavSkipWs(s, alWrap((nl + 1)), n)
		}
	} else {
		return p
	}
}

// Translate a backslash-escaped character inside an S-expression string literal.
func xavUnescChar(ncc int64, s string, idx1 int64) string {
	__xar_case_k := ncc
	switch __xar_case_k {
	case 110:
		return "\n"
	case 116:
		return "\t"
	case 114:
		return "\r"
	case 34:
		return "\""
	case 92:
		return "\\"
	default:
		return stringRef(s, idx1)
	}
}

// Slow-path string literal scanner handling backslash escapes via chunked byte slices.
func xavScanStrEsc(s string, idx int64, n int64, segStart int64, acc XaiStrList) any {
	if (idx >= n) {
		return alCons(nil, "unterminated string literal")
	} else {
		cc := alAt(s, idx)
		if (cc == 34) {
			acc2 := func() any { if (idx > segStart) { return alCons(alSub(s, segStart, idx), acc) }; return acc }()
			return alCons(true, alCons(alWrap((idx + 1)), bytesConcat(reverse(acc2))))
		} else if ((cc == 92) && (alWrap((idx + 1)) < n)) {
			acc2 := func() any { if (idx > segStart) { return alCons(alSub(s, segStart, idx), acc) }; return acc }()
			idx1 := alWrap((idx + 1))
			rep := xavUnescChar(alAt(s, idx1), s, idx1)
			nxt := alWrap((idx + 2))
			return xavScanStrEsc(s, nxt, n, nxt, alCons(rep, acc2))
		} else {
			return xavScanStrEsc(s, alWrap((idx + 1)), n, segStart, acc)
		}
	}
}

// Find the first backslash before a closing quote to choose fast-slice vs escape scanning.
func xavFindBsBefore(s string, idx int64, end int64) int64 {
	if (idx >= end) {
		return -1
	} else if (alAt(s, idx) == 92) {
		return idx
	} else {
		return xavFindBsBefore(s, alWrap((idx + 1)), end)
	}
}

// Scan a double-quoted string literal, slicing directly when no escapes are present.
func xavScanStrFast(s string, start int64, n int64) any {
	q := bytesFindByte(s, start, 34)
	if (q < 0) {
		return alCons(nil, "unterminated string literal")
	} else {
		bs := xavFindBsBefore(s, start, q)
		if (bs < 0) {
			return alCons(true, alCons(alWrap((q + 1)), alSub(s, start, q)))
		} else {
			return xavScanStrEsc(s, bs, n, start, nil)
		}
	}
}

// Parse a short decimal integer slice directly into a fixnum without intermediate substrings.
func xavScanFixnum(s string, idx int64, end int64, acc int64) *int64 {
	if (idx >= end) {
		return acc
	} else {
		cc := alAt(s, idx)
		if ((cc >= 48) && (cc <= 57)) {
			return xavScanFixnum(s, alWrap((idx + 1)), end, alWrap((alWrap((acc * 10)) + alWrap((cc - 48)))))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Intern a symbol slice case-insensitively using a slice-keyed cache to avoid duplicate allocations.
func xavInternSym(s string, idx int64, end int64, symtab XaiSymCache) (AlSym, XaiSymCache) {
	sl := alSub(s, idx, end)
	hit := alGet(symtab, sl)
	if alTruthy(hit) {
		return hit, symtab
	} else {
		low := stringDowncase(alStr(sl))
		sy := alSym(low)
		return sy, alPut(symtab, sl, sy)
	}
}

// Decode an unquoted S-expression atom slice into a fixnum, bigint, nil, t, or interned symbol.
func xavParseAtomSlice(s string, idx int64, end int64, symtab XaiSymCache) (any, XaiSymCache) {
	nlen := alWrap((end - idx))
	c0 := alAt(s, idx)
	if ((c0 >= 48) && (c0 <= 57)) {
		if (nlen <= 17) {
			v := xavScanFixnum(s, alWrap((idx + 1)), end, alWrap((c0 - 48)))
			if (v == nil) {
				return xavInternSym(s, idx, end, symtab)
			} else {
				return v, symtab
			}
		} else if alTruthy(xavAllDigitsP(s, alWrap((idx + 1)), end)) {
			return alInt(alSub(s, idx, end)), symtab
		} else {
			return xavInternSym(s, idx, end, symtab)
		}
	} else if ((nlen == 3) &&
		((c0 == 110) || (c0 == 78)) &&
		alTruthy(func() any {
			c1 := alAt(s, alWrap((idx + 1)))
			return ((c1 == 105) || (c1 == 73))
		}()) &&
		alTruthy(func() any {
			c2 := alAt(s, alWrap((idx + 2)))
			return ((c2 == 108) || (c2 == 76))
		}())) {
		return nil, symtab
	} else if ((nlen == 1) && ((c0 == 116) || (c0 == 84))) {
		return true, symtab
	} else if ((c0 == 45) &&
		(nlen > 1) &&
		alTruthy(func() any {
			c1 := alAt(s, alWrap((idx + 1)))
			return ((c1 >= 48) && (c1 <= 57))
		}())) {
		if (nlen <= 18) {
			v := xavScanFixnum(s, alWrap((idx + 1)), end, 0)
			if (v == nil) {
				return xavInternSym(s, idx, end, symtab)
			} else {
				return alWrap((0 - v)), symtab
			}
		} else if alTruthy(xavAllDigitsP(s, alWrap((idx + 1)), end)) {
			return alInt(alSub(s, idx, end)), symtab
		} else {
			return xavInternSym(s, idx, end, symtab)
		}
	} else {
		return xavInternSym(s, idx, end, symtab)
	}
}

// Wrap a parsed S-expression in the pending count of (quote ...) forms.
func xavWrapQuotes(val any, cnt int64) any {
	if (cnt <= 0) {
		return val
	} else {
		return xavWrapQuotes([]any{alSym("quote"), val}, alWrap((cnt - 1)))
	}
}

// Iterative explicit-stack S-expression parser for dumped IR files without recursion-depth limits.
func xavParseLoop(s string, idx int64, n int64, stk [][]any, qstk XaiIntList, symtab XaiSymCache) any {
	i := xavSkipWs(s, idx, n)
	if (i >= n) {
		if (pairp(alTail(stk)) || (alHead(qstk) > 0)) {
			return alCons(nil, "unclosed '(' or dangling quote")
		} else {
			return alCons(true, reverse(alHead(stk)))
		}
	} else {
		cc := alAt(s, i)
		if (cc > 41) {
			end := bytesScanAtom(s, alWrap((i + 1)))
			val, symtab2 := xavParseAtomSlice(s, i, end, symtab)
			q := alHead(qstk)
			if (q == 0) {
				return xavParseLoop(s, end, n, alCons(alCons(val, alHead(stk)), alTail(stk)), qstk, symtab2)
			} else {
				return xavParseLoop(
					s,
					end,
					n,
					alCons(alCons(xavWrapQuotes(val, q), alHead(stk)), alTail(stk)),
					alCons(0, alTail(qstk)),
					symtab2,
				)
			}
		} else if (cc == 40) {
			return xavParseLoop(s, alWrap((i + 1)), n, alCons(nil, stk), alCons(0, qstk), symtab)
		} else if (cc == 41) {
			if (alTail(stk) == nil) {
				return alCons(nil, "unexpected ')'")
			} else if (alHead(qstk) > 0) {
				return alCons(nil, "dangling quote before ')'")
			} else {
				closed := reverse(alHead(stk))
				pstk := alTail(stk)
				pqstk := alTail(qstk)
				pq := alHead(pqstk)
				if (pq == 0) {
					return xavParseLoop(
						s,
						alWrap((i + 1)),
						n,
						alCons(alCons(closed, alHead(pstk)), alTail(pstk)),
						pqstk,
						symtab,
					)
				} else {
					return xavParseLoop(
						s,
						alWrap((i + 1)),
						n,
						alCons(alCons(xavWrapQuotes(closed, pq), alHead(pstk)), alTail(pstk)),
						alCons(0, alTail(pqstk)),
						symtab,
					)
				}
			}
		} else if (cc == 34) {
			sres := xavScanStrFast(s, alWrap((i + 1)), n)
			if (alHead(sres) == nil) {
				return sres
			} else {
				pair := alTail(sres)
				nidx := alHead(pair)
				sv := alTail(pair)
				q := alHead(qstk)
				if (q == 0) {
					return xavParseLoop(s, nidx, n, alCons(alCons(sv, alHead(stk)), alTail(stk)), qstk, symtab)
				} else {
					return xavParseLoop(
						s,
						nidx,
						n,
						alCons(alCons(xavWrapQuotes(sv, q), alHead(stk)), alTail(stk)),
						alCons(0, alTail(qstk)),
						symtab,
					)
				}
			}
		} else if (cc == 39) {
			return xavParseLoop(
				s,
				alWrap((i + 1)),
				n,
				stk,
				alCons(alWrap((alHead(qstk) + 1)), alTail(qstk)),
				symtab,
			)
		} else {
			end := bytesScanAtom(s, alWrap((i + 1)))
			val, symtab2 := xavParseAtomSlice(s, i, end, symtab)
			q := alHead(qstk)
			if (q == 0) {
				return xavParseLoop(s, end, n, alCons(alCons(val, alHead(stk)), alTail(stk)), qstk, symtab2)
			} else {
				return xavParseLoop(
					s,
					end,
					n,
					alCons(alCons(xavWrapQuotes(val, q), alHead(stk)), alTail(stk)),
					alCons(0, alTail(qstk)),
					symtab2,
				)
			}
		}
	}
}

// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
func xavSkipShebang(s string, n int64) int64 {
	if ((n >= 2) && (alAt(s, 0) == 35) && (alAt(s, 1) == 33)) {
		nl := bytesFindByte(s, 2, 10)
		if (nl < 0) {
			return n
		} else {
			return alWrap((nl + 1))
		}
	} else {
		return 0
	}
}

// Parse an IR dump source string into a list of S-expression forms or an error pair.
func xavParseSexps(src string) struct{ Head bool; Tail any } {
	n := alLen(src)
	return xavParseLoop(src, xavSkipShebang(src, n), n, []any{nil}, []any{0}, map[any]any{})
}

// Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
func xavRegName(r int64) string {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "rax"
	case 1:
		return "rcx"
	case 2:
		return "rdx"
	case 3:
		return "rbx"
	case 4:
		return "rsp"
	case 5:
		return "rbp"
	case 6:
		return "rsi"
	case 7:
		return "rdi"
	case 8:
		return "r8"
	case 9:
		return "r9"
	case 10:
		return "r10"
	case 11:
		return "r11"
	case 12:
		return "r12"
	case 13:
		return "r13"
	case 14:
		return "r14"
	case 15:
		return "r15"
	default:
		return alCat("r?", alStr(r))
	}
}

// Normalize numeric or string IR labels into a unified map key.
func xavLblKey(lbl any) any {
	if numberp(lbl) {
		return alCat(".L#", alStr(lbl))
	} else {
		return lbl
	}
}

// Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
func xavValidCcP(cc any) bool {
	if (!stringp(cc)) {
		return nil
	} else {
		return (alEqual(cc, "e") ||
			alEqual(cc, "ne") ||
			alEqual(cc, "l") ||
			alEqual(cc, "le") ||
			alEqual(cc, "g") ||
			alEqual(cc, "ge") ||
			alEqual(cc, "b") ||
			alEqual(cc, "be") ||
			alEqual(cc, "a") ||
			alEqual(cc, "ae") ||
			alEqual(cc, "o") ||
			alEqual(cc, "no") ||
			alEqual(cc, "s") ||
			alEqual(cc, "ns"))
	}
}

// Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
// NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!)
func xavTrapLabelP(lbl any) bool {
	if (!stringp(lbl)) {
		return nil
	} else {
		return alOr(
			xavStrStartsWithP(lbl, "rt_err_"),
			func() any {
				return alOr(
					xavStrStartsWithP(lbl, "rt_sb_unwind"),
					func() any {
						return (alEqual(lbl, "rt_fatal") ||
							alEqual(lbl, "rt_b_error") ||
							alEqual(lbl, "rt_b_error_sb") ||
							alEqual(lbl, "rt_prim_oob") ||
							alEqual(lbl, "rt_bytes_notstr") ||
							alEqual(lbl, "rt_io_err") ||
							alEqual(lbl, "rt_bad_ret") ||
							alEqual(lbl, "rt_unwind_return") ||
							alEqual(lbl, "rt_cap_err") ||
							alEqual(lbl, "rt_contract_err") ||
							alEqual(lbl, "rt_fx_ovf") ||
							alEqual(lbl, "rt_div_zero") ||
							alEqual(lbl, "rt_oom") ||
							alEqual(lbl, "rt_gc_oom") ||
							alEqual(lbl, "rt_oob_err") ||
							alEqual(lbl, "rt_type_err") ||
							alEqual(lbl, "rt_sandbox_fuel_err") ||
							alEqual(lbl, "rt_sandbox_mem_err") ||
							alEqual(lbl, "rt_sandbox_stack_err") ||
							alEqual(lbl, "rt_sb_stack_err") ||
							alEqual(lbl, "rt_sb_cap_err") ||
							alEqual(lbl, "rt_sb_bad_lim") ||
							alEqual(lbl, "rt_sb_bad_arity") ||
							alEqual(lbl, "rt_sb_fn_notstr") ||
							alEqual(lbl, "rt_sb_nested_err") ||
							alEqual(lbl, "rt_sb_nested_sb_err") ||
							alEqual(lbl, "rt_sb_nested_try_err") ||
							alEqual(lbl, "rt_sb_do_longjmp"))
					},
				)
			},
		)
	}
}

// Populate a HAMT membership set from a list of keys via checked higher-order fold.
func xavBuildSetLoop[K any](xs []K, m map[K]bool) map[K]bool {
	return xavListFold(
		func(acc map[K]bool, x K) map[K]bool {
			return alPut(acc, x, true)
		},
		m,
		xs,
	)
}

// Map a list of keys to a shared value via checked higher-order fold.
func xavBuildMaskMapLoop[K any, V any](xs []K, mask V, m map[K]V) map[K]V {
	return xavListFold(
		func(acc map[K]V, x K) map[K]V {
			return alPut(acc, x, mask)
		},
		m,
		xs,
	)
}

// Identifies the checked signed integer unboxers whose result stays raw in rax.
func xavRtI64UnboxP(tgt any) any {
	return (alEqual(tgt, "rt_val_to_i64") || alEqual(tgt, "rt_val_to_raw_i64"))
}

// Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
func xavRtStrictNoallocSet() XaiStrSet {
	return xavBuildSetLoop(
		[]any{
			"rt_b_car",
			"rt_b_cdr",
			"rt_b_cadr",
			"rt_b_cddr",
			"rt_b_caar",
			"rt_b_cdar",
			"rt_b_null",
			"rt_b_not",
			"rt_b_pairp",
			"rt_b_symbolp",
			"rt_b_stringp",
			"rt_b_numberp",
			"rt_b_vecp",
			"rt_b_mapp",
			"rt_b_slicep",
			"rt_b_pidp",
			"rt_b_f64p",
			"rt_b_i64_vecp",
			"rt_b_f64_vecp",
			"rt_b_f32_vecp",
			"rt_b_i32_vecp",
			"rt_b_u8_vecp",
			"rt_b_functionp",
			"rt_b_futurep",
			"rt_b_string_length",
			"rt_b_vec_len",
			"rt_b_map_len",
			"rt_b_slice_len",
			"rt_b_i64_vec_len",
			"rt_b_f64_vec_len",
			"rt_b_f32_vec_len",
			"rt_b_i32_vec_len",
			"rt_b_u8_vec_len",
			"rt_b_len",
			"rt_b_length",
			"rt_b_char_code",
			"rt_b_char_code_at",
			"rt_b_string_ref",
			"rt_b_eq",
			"rt_b_equal",
			"rt_equal_bool",
			"rt_cmp",
			"rt_cmp_i",
			"rt_b_fx_add",
			"rt_b_fx_sub",
			"rt_b_fx_sub_v",
			"rt_b_fx_mul",
			"rt_b_fx_div",
			"rt_b_fx_mod",
			"rt_b_fx_lt",
			"rt_b_fx_gt",
			"rt_b_fx_le",
			"rt_b_fx_ge",
			"rt_b_fx_eq",
			"rt_b_fxand",
			"rt_b_fxor",
			"rt_b_fxxor",
			"rt_b_fxshl",
			"rt_b_fxshr",
			"rt_b_bytes_skip_ws",
			"rt_b_bytes_scan_atom",
			"rt_b_bytes_find_byte",
			"rt_b_bytes_u32_at",
			"rt_b_i32_vec_ref",
			"rt_b_u8_vec_ref",
			"rt_b_u8_vec_find",
			"rt_b_u8_vec_sum",
			"rt_b_nth",
			"rt_b_assoc",
			"rt_b_member",
			"rt_b_map_get_raw",
			"rt_b_map_has_raw",
			"rt_b_map_has_sym_raw",
			"rt_map_get_str_range",
			"rt_b_string_eq_at",
			"rt_b_string_find",
			"rt_b_slice_eq",
			"rt_str_range_eq",
			"rt_b_f64_eq",
			"rt_b_f64_lt",
			"rt_b_f64_gt",
			"rt_val_to_i64",
			"rt_val_to_raw_i64",
			"rt_rem_slot",
			"rt_cell_set",
			"rt_sandbox_tick",
			"rt_sb_chk_cap",
			"rt_tail_guard_chk",
			"rt_arena_unwind_to",
			"rt_arena_unwind_to_depth",
		},
		map[any]any{},
	)
}

// Leaf rt_* helpers proven to ONLY write rax(0) (preserve all other GPRs and all XMM0..15)
func xavRtRaxOnlySet() XaiStrSet {
	return xavBuildSetLoop(
		[]any{
			"rt_b_car",
			"rt_b_cdr",
			"rt_b_vec_len",
			"rt_b_map_len",
			"rt_b_slice_len",
			"rt_b_string_length",
			"rt_b_i64_vec_len",
			"rt_b_f64_vec_len",
			"rt_b_char_code",
			"rt_sandbox_tick",
			"rt_sb_chk_cap",
		},
		map[any]any{},
	)
}

// rt_* helpers proven to clobber only (rax, rcx, rdx, rsi) and preserve r8..r11 + XMM0..15
// (rt_cmp / rt_cmp_i: the O1 branch codegen keeps chained-compare operands in r8..r11 across the call; the integer,
// BigInt and dynamic boxed-f64 slow paths touch only rax/rcx/rdx and the f64 wrappers save and restore the rest.)
func xavRtCcaPreserveSet() XaiStrSet {
	return xavBuildSetLoop(
		[]any{"rt_b_char_code_at", "rt_b_string_ref", "rt_cmp", "rt_cmp_i"},
		map[any]any{},
	)
}

// Audited allowlist of rt_* helpers proven XMM-preserving (xmm_clob == 0 across all returning
// paths in src/xa_rt_*.aln). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map
// fails closed and clobbers ALL xmm0..15 (65535)!
func xavRtXmmPreserveSet() XaiStrSet {
	return xavBuildSetLoop(
		[]any{
			"rt_alloc",
			"rt_gc",
			"rt_alloc_cell",
			"rt_alloc_clo",
			"rt_cons_slow",
			"rt_f64_box_slow",
			"rt_f64_xmm0_to_int",
			"rt_rem_slot",
			"rt_cell_set",
			"rt_val_to_i64",
			"rt_val_to_raw_i64",
			"rt_i64_to_val",
			"rt_intern_buf",
			"rt_cstr_to_num",
			"rt_slice_chk",
			"rt_sandbox_tick",
			"rt_sb_chk_cap",
			"rt_add2",
			"rt_sub2",
			"rt_mul2",
			"rt_div2",
			"rt_mod2",
			"rt_neg",
			"rt_cmp",
			"rt_cmp_i",
			"rt_b_add",
			"rt_b_sub",
			"rt_b_mul",
			"rt_b_fx_add",
			"rt_b_fx_sub",
			"rt_b_fx_sub_v",
			"rt_b_fx_mul",
			"rt_b_fx_div",
			"rt_b_fx_mod",
			"rt_b_fx_lt",
			"rt_b_fx_gt",
			"rt_b_fx_le",
			"rt_b_fx_ge",
			"rt_b_fx_eq",
			"rt_b_fxand",
			"rt_b_fxor",
			"rt_b_fxxor",
			"rt_b_fxshl",
			"rt_b_fxshr",
			"rt_b_eq",
			"rt_b_lt",
			"rt_b_gt",
			"rt_b_le",
			"rt_b_ge",
			"rt_b_num_eq",
			"rt_b_cons",
			"rt_b_car",
			"rt_b_cdr",
			"rt_b_cadr",
			"rt_b_cddr",
			"rt_b_caar",
			"rt_b_cdar",
			"rt_b_list",
			"rt_b_append",
			"rt_b_reverse",
			"rt_fbip_reverse",
			"rt_b_nth",
			"rt_b_null",
			"rt_b_not",
			"rt_b_pairp",
			"rt_b_symbolp",
			"rt_b_stringp",
			"rt_b_numberp",
			"rt_b_vecp",
			"rt_b_mapp",
			"rt_b_slicep",
			"rt_b_pidp",
			"rt_b_f64p",
			"rt_b_i64_vecp",
			"rt_b_f64_vecp",
			"rt_b_f32_vecp",
			"rt_b_i32_vecp",
			"rt_b_u8_vecp",
			"rt_b_functionp",
			"rt_b_futurep",
			"rt_b_len",
			"rt_b_length",
			"rt_b_elt",
			"rt_b_string_length",
			"rt_b_vec_len",
			"rt_b_map_len",
			"rt_b_slice_len",
			"rt_b_i64_vec_len",
			"rt_b_f64_vec_len",
			"rt_b_f32_vec_len",
			"rt_b_i32_vec_len",
			"rt_b_u8_vec_len",
			"rt_b_vec",
			"rt_b_vec_ref",
			"rt_b_vec_set",
			"rt_fbip_vec_set",
			"rt_b_i64_vec_make",
			"rt_b_i64_vec_from_list",
			"rt_b_i64_vec_ref",
			"rt_b_i64_vec_set",
			"rt_fbip_i64_vec_set",
			"rt_b_i64_vec_sum",
			"rt_b_i32_vec_make",
			"rt_b_i32_vec_from_list",
			"rt_b_i32_vec_ref",
			"rt_b_i32_vec_set",
			"rt_fbip_i32_vec_set",
			"rt_b_i32_vec_sum",
			"rt_b_u8_vec_make",
			"rt_b_u8_vec_from_list",
			"rt_b_u8_vec_ref",
			"rt_b_u8_vec_set",
			"rt_fbip_u8_vec_set",
			"rt_b_u8_vec_sum",
			"rt_b_f64_vec_ref",
			"rt_b_char_code",
			"rt_b_char_code_at",
			"rt_b_string_ref",
			"rt_b_string_append",
			"rt_str_append2",
			"rt_b_string_downcase",
			"rt_b_string_join",
			"rt_b_string_eq_at",
			"rt_b_string_find",
			"rt_str_range_eq",
			"rt_b_substring",
			"rt_b_sub",
			"rt_b_slice",
			"rt_b_slice_eq",
			"rt_b_slice_ref",
			"rt_b_slice_to_string",
			"rt_b_slice_to_symbol",
			"rt_str_range_to_str",
			"rt_str_range_to_sym",
			"rt_b_string_to_number",
			"rt_b_number_to_string",
			"rt_b_string_to_symbol",
			"rt_b_symbol_to_string",
			"rt_b_sym",
			"rt_b_bytes_byte",
			"rt_b_bytes_concat",
			"rt_b_bytes_scan_atom",
			"rt_b_bytes_u32",
			"rt_b_bytes_u32_at",
			"rt_b_bytes_u64",
			"rt_b_bytes_u64_at",
			"rt_b_bytes_i64_at",
			"rt_b_bytes_patch_u32",
			"rt_b_bytes_write_file",
			"rt_b_make_map",
			"rt_b_map_get_sym_raw",
			"rt_b_map_has_sym_raw",
			"rt_map_get_str_range",
			"rt_b_read_file",
			"rt_b_read_line",
			"rt_b_write_file",
			"rt_b_write_stdout",
			"rt_b_append_file",
			"rt_b_write_elf_raw",
			"rt_b_mmap_file",
			"rt_b_sys_argv",
			"rt_b_cli_args",
			"rt_b_sys_mkdir",
			"rt_b_sys_readdir",
			"rt_b_sys_rename",
			"rt_b_sys_stat",
			"rt_b_sys_lstat",
			"rt_b_sys_readlink",
			"rt_b_sys_getcwd",
			"rt_b_sys_time_ns",
			"rt_b_sys_unlink",
			"rt_b_self",
			"rt_b_send",
			"rt_b_make_pid",
			"rt_b_monitor",
			"rt_b_node_listen",
			"rt_b_unix_accept",
			"rt_b_unix_close",
			"rt_b_unix_connect",
			"rt_b_unix_listen",
			"rt_b_unix_read_line",
			"rt_b_unix_read_line_bounded",
			"rt_b_unix_write",
			"rt_b_unix_write_bounded",
			"rt_b_proc_spawn",
			"rt_b_proc_write",
			"rt_b_proc_read_line",
			"rt_b_proc_wait",
		},
		map[any]any{},
	)
}

// Audited partial XMM clobber masks for rt_* helpers that touch a bounded subset of XMM/YMMs
// (verified via fixed-point CFG audit of src/xa_rt_*.aln; axpy clobbers xmm0..8 = 511!)
func xavRtXmmPartialMap() XaiStrIntMap {
	m0 := map[any]any{}
	m1 := xavBuildMaskMapLoop(
		[]any{
			"rt_equal_bool",
			"rt_b_equal",
			"rt_b_assoc",
			"rt_b_member",
			"rt_b_bytes_find_byte",
			"rt_b_u8_vec_find",
			"rt_b_map_get",
			"rt_b_map_get_raw",
			"rt_b_map_has",
			"rt_b_map_has_raw",
			"rt_b_map_put",
			"rt_b_map_del",
			"rt_b_map_merge",
			"rt_b_map_from_pairs",
			"rt_fbip_map_put",
			"rt_b_recv",
			"rt_b_recv_timeout",
		},
		3,
		m0,
	)
	m2 := xavBuildMaskMapLoop(
		[]any{
			"rt_b_f64",
			"rt_b_f64_add",
			"rt_b_f64_sub",
			"rt_b_f64_mul",
			"rt_b_f64_div",
			"rt_b_f64_sqrt",
			"rt_b_f64_eq",
			"rt_b_f64_lt",
			"rt_b_f64_gt",
			"rt_b_f64_to_int",
			"rt_b_f64_to_str",
			"rt_b_int",
			"rt_b_f64_vec_add",
			"rt_b_f64_vec_mul",
			"rt_b_f64_vec_set",
			"rt_fbip_f64_vec_set",
			"rt_b_f64_vec_scale",
			"rt_b_f64_vec_from_list",
			"rt_b_print",
			"rt_b_print_err",
			"rt_b_at",
			"rt_b_put",
			"rt_b_str",
			"rt_b_format_sexp",
		},
		15,
		m1,
	)
	m3 := alPut(m2, "rt_b_f64_vec_sum", 31)
	m4 := alPut(m3, "rt_b_f64_vec_dot", 63)
	m5 := alPut(m4, "rt_b_bytes_skip_ws", 255)
	m6 := alPut(m5, "rt_b_f64_vec_axpy", 511)
	m7 := alPut(m6, "rt_fbip_f64_vec_axpy", 511)
	return xavBuildMaskMapLoop([]any{"rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"}, 2047, m7)
}

// Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
func xavMakeRtTables() []any {
	return []any{
		xavRtStrictNoallocSet(),
		xavRtRaxOnlySet(),
		xavRtCcaPreserveSet(),
		xavRtXmmPreserveSet(),
		xavRtXmmPartialMap(),
	}
}

// Convert a register index 0..15 into its single-bit 16-bit mask.
func xavBit(r int64) int64 {
	return alWrap(alShl(1, r))
}

// Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
func xavNormCalleeFn(lbl any) any {
	if (stringp(lbl) && alTruthy(xavStrEndsWithP(lbl, "$u"))) {
		return alSub(lbl, 0, alWrap((alLen(lbl) - 2)))
	} else {
		return lbl
	}
}

// Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
func xavCallClobberMasks(lbl any, rtTbls []any, fnMvMin XaiStrIntMap) (int64, int64, int64, int64) {
	raxOnly := nth(1, rtTbls)
	ccaSet := nth(2, rtTbls)
	xmmPres := nth(3, rtTbls)
	xmmPart := nth(4, rtTbls)
	if ((lbl == nil) ||
		alEqual(lbl, "rt_call_clo") ||
		alEqual(lbl, "rt_b_apply") ||
		(!(alTruthy(xavStrStartsWithP(lbl, "rt_"))))) {
		isF64abi := alAnd(stringp(lbl), func() any { return xavStrEndsWithP(lbl, "$f64") })
		mvn := func() any { if ((!(lbl == nil)) && (!(alTruthy(xavStrStartsWithP(lbl, "rt_"))))) { return alMapGetOr(fnMvMin, xavNormCalleeFn(lbl), 1) }; return 1 }()
		gclr := func() any {
			if (mvn >= 4) {
				return 263
			} else if (mvn == 3) {
				return 7
			} else if (mvn == 2) {
				return 5
			} else {
				return 1
			}
		}()
		gset := (4038 & (gclr ^ 65535))
		if alTruthy(isF64abi) {
			return 4039, 0, 65534, 1
		} else {
			return gset, gclr, 65535, 0
		}
	} else if alEqual(lbl, "rt_apply_tp") {
		return 3014, 1025, 65535, 0
	} else if alHas(raxOnly, lbl) {
		return 0, 1, 0, 0
	} else if alHas(ccaSet, lbl) {
		return 70, 1, 0, 0
	} else if alHas(xmmPres, lbl) {
		return 4038, 1, 0, 0
	} else if alHas(xmmPart, lbl) {
		return 4038, 1, alGet(xmmPart, lbl), 0
	} else {
		return 4038, 1, 65535, 0
	}
}

// Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15.
func xavRegOkP(x any) bool {
	return (numberp(x) && (x >= 0) && (x <= 15))
}

// Check that a displacement or immediate fits in a signed 32-bit integer.
func xavI32OkP(x any) bool {
	return (numberp(x) && (x >= -2147483648) && (x <= 2147483647))
}

// Check that a 64-bit immediate fits within signed/unsigned 64-bit bounds.
func xavI64OkP(x any) bool {
	return (numberp(x) && (x >= -9223372036854775808) && (x <= alBigInt("18446744073709551615")))
}

// Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
func xavLblOperandOkP(x any) bool {
	return ((stringp(x) && (alLen(x) > 0)) || numberp(x))
}

// Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
func xavCheckInstBounds[V any](ins any, fnName string, idx int64, localLbls map[string]V, fnEntries XaiStrSet) any {
	if (!pairp(ins)) {
		return alCat(fnName, "@", alStr(idx), ": instruction is not a list")
	} else {
		op := alHead(ins)
		alen := xavListLen(ins)
		if ((!numberp(op)) || (op < 0) || ((op > 139) && (!(op == 142)))) {
			return alCat(fnName, "@", alStr(idx), ": opcode out of range 0..139 (or 142): ", alStr(op))
		} else {
			__xar_case_k := op
			switch __xar_case_k {
			case 0:
				if (!((alen == 2) && alTruthy(xavLblOperandOkP(nth(1, ins))))) {
					return alCat(fnName, "@", alStr(idx), ": malformed label inst")
				} else {
					lbl := nth(1, ins)
					if (stringp(lbl) && alTruthy(xavStrStartsWithP(lbl, "rt_"))) {
						return alCat(fnName, "@", alStr(idx), ": forbidden rt_* label definition in user/std IR: ", lbl)
					} else if (stringp(lbl) &&
						(alTruthy(xavStrEndsWithP(lbl, "$u")) ||
							alTruthy(xavStrEndsWithP(lbl, "_body")) ||
							alTruthy(xavStrEndsWithP(lbl, "_ret")) ||
							alTruthy(xavIsTgSublabelP(lbl))) &&
						(!(alEqual(lbl, alCat(fnName, "$u")) ||
							alEqual(lbl, alCat(fnName, "_body")) ||
							alEqual(lbl, alCat(fnName, "_ret")) ||
							alTruthy(xavStrStartsWithP(lbl, alCat(fnName, "_tg")))))) {
						return alCat(fnName, "@", alStr(idx), ": foreign sublabel inside ", fnName, ": ", lbl)
					} else {
						return nil
					}
				}
			case 1, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 78, 79, 80, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 99, 100, 101, 102, 116, 117, 118, 119, 132, 133, 139:
				if ((alen == 3) && alTruthy(xavRegOkP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid reg-reg operand in op ", alStr(op))
				}
			case 2, 14, 38, 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 135:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavRegOkP(nth(2, ins))) &&
					alTruthy(xavI32OkP(nth(3, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid reg-mem operand/disp in op ", alStr(op))
				}
			case 3, 39, 72, 73, 74, 96, 98, 107, 115, 122, 128, 136:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavI32OkP(nth(2, ins))) &&
					alTruthy(xavRegOkP(nth(3, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid mem-reg operand/disp in op ", alStr(op))
				}
			case 4:
				if ((alen == 3) && alTruthy(xavRegOkP(nth(1, ins))) && alTruthy(xavI64OkP(nth(2, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid mov-ri operand/imm64")
				}
			case 5, 6:
				if (!((alen == 3) && alTruthy(xavValidCcP(nth(1, ins))) && alTruthy(xavLblOperandOkP(nth(2, ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid jcc condition/label in op ", alStr(op))
				} else {
					tgt := nth(2, ins)
					k := xavLblKey(tgt)
					if (alHas(localLbls, k) || alTruthy(xavTrapLabelP(tgt))) {
						return nil
					} else {
						return alCat(fnName, "@", alStr(idx), ": jcc target neither local nor known trap: ", alStr(tgt))
					}
				}
			case 7, 8:
				if (!((alen == 2) && alTruthy(xavLblOperandOkP(nth(1, ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid jmp label in op ", alStr(op))
				} else {
					tgt := nth(1, ins)
					k := xavLblKey(tgt)
					if (alHas(localLbls, k) ||
						alHas(fnEntries, k) ||
						(stringp(tgt) && alTruthy(xavStrStartsWithP(tgt, "rt_")))) {
						return nil
					} else {
						return alCat(fnName, "@", alStr(idx), ": jmp target neither local nor valid fn entry/rt_*: ", alStr(tgt))
					}
				}
			case 9:
				if (!((alen == 2) && alTruthy(xavLblOperandOkP(nth(1, ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid call label")
				} else {
					tgt := nth(1, ins)
					k := xavLblKey(tgt)
					if (alHas(fnEntries, k) || (stringp(tgt) && alTruthy(xavStrStartsWithP(tgt, "rt_")))) {
						return nil
					} else {
						return alCat(fnName, "@", alStr(idx), ": call target not a valid fn entry or rt_* helper: ", alStr(tgt))
					}
				}
			case 10, 11, 12, 13, 31, 32, 33, 70:
				if ((alen == 3) && alTruthy(xavRegOkP(nth(1, ins))) && alTruthy(xavI32OkP(nth(2, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid alu/gs imm32 operand in op ", alStr(op))
				}
			case 15, 16:
				if ((alen == 3) && alTruthy(xavRegOkP(nth(1, ins))) && alTruthy(xavLblOperandOkP(nth(2, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid rip-load operand in op ", alStr(op))
				}
			case 17:
				if ((alen == 3) && alTruthy(xavLblOperandOkP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid mov-ripr operand")
				}
			case 18, 19, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 138:
				if ((alen == 2) && alTruthy(xavRegOkP(nth(1, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid unary reg operand in op ", alStr(op))
				}
			case 20:
				if ((alen == 2) && alTruthy(xavI32OkP(nth(1, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid push-i imm32")
				}
			case 21, 50, 51, 52, 53, 54, 55, 68, 75, 103, 104, 105:
				if (alen == 1) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": unexpected operands on 0-arg op ", alStr(op))
				}
			case 34, 35, 36:
				if ((alen == 3) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					numberp(nth(2, ins)) &&
					(nth(2, ins) >= 0) &&
					(nth(2, ins) <= 63)) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": shift immediate out of 0..63 in op ", alStr(op))
				}
			case 137:
				if ((alen == 3) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					numberp(nth(2, ins)) &&
					(nth(2, ins) >= 0) &&
					(nth(2, ins) <= 31)) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": rotate immediate out of 0..31 in op 137")
				}
			case 40, 42, 44, 120:
				if (!((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavRegOkP(nth(2, ins))) &&
					alTruthy(xavRegOkP(nth(3, ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid SIB load regs in op ", alStr(op))
				} else if (nth(3, ins) == 4) {
					return alCat(fnName, "@", alStr(idx), ": forbidden rsp (reg 4) as SIB index in op ", alStr(op))
				} else {
					return nil
				}
			case 41, 43, 45:
				if (!((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavRegOkP(nth(2, ins))) &&
					alTruthy(xavRegOkP(nth(3, ins))))) {
					return alCat(fnName, "@", alStr(idx), ": invalid SIB store regs in op ", alStr(op))
				} else if (nth(2, ins) == 4) {
					return alCat(fnName, "@", alStr(idx), ": forbidden rsp (reg 4) as SIB index in op ", alStr(op))
				} else {
					return nil
				}
			case 142:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavI32OkP(nth(2, ins))) &&
					alTruthy(xavI32OkP(nth(3, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid mov-mi64 operand")
				}
			case 46:
				if ((alen == 2) && numberp(nth(1, ins))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid quad-data")
				}
			case 47:
				if ((alen == 2) && alTruthy(xavLblOperandOkP(nth(1, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid quad-label")
				}
			case 48:
				if ((alen == 2) && (stringp(nth(1, ins)) || (numberp(nth(1, ins)) && (nth(1, ins) >= 0)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid ascii pseudo")
				}
			case 49:
				if ((alen == 2) && numberp(nth(1, ins)) && (nth(1, ins) >= 0)) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid zero-bytes pseudo")
				}
			case 71:
				if ((alen == 3) && alTruthy(xavI32OkP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid mov-gsr operand")
				}
			case 76:
				if ((alen == 4) &&
					alTruthy(xavValidCcP(nth(1, ins))) &&
					alTruthy(xavRegOkP(nth(2, ins))) &&
					alTruthy(xavRegOkP(nth(3, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid cmovcc operand")
				}
			case 77:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavRegOkP(nth(2, ins))) &&
					alTruthy(xavI32OkP(nth(3, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid imul-rri operand")
				}
			case 108, 109, 110, 113, 123, 124, 125, 129, 130, 131:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavRegOkP(nth(2, ins))) &&
					alTruthy(xavRegOkP(nth(3, ins)))) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid VEX yyy operand in op ", alStr(op))
				}
			case 112:
				if ((alen == 4) &&
					alTruthy(xavRegOkP(nth(1, ins))) &&
					alTruthy(xavRegOkP(nth(2, ins))) &&
					numberp(nth(3, ins)) &&
					(nth(3, ins) >= 0) &&
					(nth(3, ins) <= 255)) {
					return nil
				} else {
					return alCat(fnName, "@", alStr(idx), ": invalid vextractf128 operand/imm8")
				}
			default:
				return alCat(fnName, "@", alStr(idx), ": unhandled opcode ", alStr(op))
			}
		}
	}
}

// Recognize param-type-guard sublabel "<fn>_tg<digits>"
func xavIsTgSublabelP(lbl string) bool {
	pos := stringFind(lbl, "_tg", 0)
	if (pos < 0) {
		return nil
	} else {
		after := alWrap((pos + 3))
		n := alLen(lbl)
		return alAnd((after < n), func() any { return xavAllDigitsP(lbl, after, n) })
	}
}

// Top-level function boundary label (keeps ONLY cur-fn's own $u, _body, _ret, and _tgN inside owning fn!)
func xavFnStartLabelP(lbl any, curFn any) bool {
	if (!stringp(lbl)) {
		return nil
	} else if ((!(curFn == nil)) &&
		(alEqual(lbl, alCat(curFn, "$u")) ||
			alEqual(lbl, alCat(curFn, "_body")) ||
			alEqual(lbl, alCat(curFn, "_ret")) ||
			alTruthy(xavStrStartsWithP(lbl, alCat(curFn, "_tg"))))) {
		return nil
	} else {
		return alOr(
			alEqual(lbl, "xa_init_program"),
			func() any {
				return alOr(
					xavStrStartsWithP(lbl, "xa_init_"),
					func() any {
						return alOr(
							xavStrStartsWithP(lbl, "xfn_"),
							func() any {
								return alOr(
									xavStrStartsWithP(lbl, "xfn:"),
									func() any {
										return alOr(xavStrStartsWithP(lbl, "xlam_"), func() any { return alEqual(lbl, "_start") })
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

// Collect local label definitions in an instruction stream into a map
func xavCollectLabelsLoop(insts []any, m XaiStrSet) XaiStrSet {
	if (insts == nil) {
		return m
	} else {
		ins := alHead(insts)
		if (pairp(ins) && numberp(alHead(ins)) && (alHead(ins) == 0) && pairp(alTail(ins))) {
			return xavCollectLabelsLoop(alTail(insts), alPut(m, xavLblKey(nth(1, ins)), true))
		} else {
			return xavCollectLabelsLoop(alTail(insts), m)
		}
	}
}

// Collect ONLY valid callable function entry labels (top-level fn name + optional "$u" entry)
// Check whether a function's instruction list defines a specific label key (e.g. its $u entry).
func xavFnHasLblLoop(insts []any, key string) bool {
	if (insts == nil) {
		return nil
	} else {
		ins := alHead(insts)
		if (pairp(ins) &&
			numberp(alHead(ins)) &&
			(alHead(ins) == 0) &&
			pairp(alTail(ins)) &&
			alEqual(xavLblKey(nth(1, ins)), key)) {
			return true
		} else {
			return xavFnHasLblLoop(alTail(insts), key)
		}
	}
}

// Record every callable function entry label and its optional $u unchecked entry in a lookup map.
func xavCollectFnEntriesLoop(fns []any, m XaiStrSet) XaiStrSet {
	if (fns == nil) {
		return m
	} else {
		ent := alHead(fns)
		fname := alHead(ent)
		finsts := alTail(ent)
		m1 := alPut(m, xavLblKey(fname), true)
		ukey := xavLblKey(alCat(fname, "$u"))
		m2 := func() any { if alTruthy(xavFnHasLblLoop(finsts, ukey)) { return alPut(m1, ukey, true) }; return m1 }()
		return xavCollectFnEntriesLoop(alTail(fns), m2)
	}
}

// Split instruction stream into list of (cons fn-name fn-insts)
func xavSplitFnsLoop(insts []any, curFn any, curAcc []any, out []any) []any {
	if (insts == nil) {
		out2 := func() any { if (curFn == nil) { return out }; return alCons(alCons(curFn, reverse(curAcc)), out) }()
		return reverse(out2)
	} else {
		ins := alHead(insts)
		if (pairp(ins) &&
			numberp(alHead(ins)) &&
			(alHead(ins) == 0) &&
			pairp(alTail(ins)) &&
			alTruthy(xavFnStartLabelP(nth(1, ins), curFn))) {
			lbl := nth(1, ins)
			out2 := func() any { if (curFn == nil) { return out }; return alCons(alCons(curFn, reverse(curAcc)), out) }()
			return xavSplitFnsLoop(alTail(insts), lbl, []any{ins}, out2)
		} else if (curFn == nil) {
			if (pairp(ins) && numberp(alHead(ins)) && ((alHead(ins) == 50) || (alHead(ins) == 51))) {
				return xavSplitFnsLoop(alTail(insts), curFn, curAcc, out)
			} else {
				return xavSplitFnsLoop(alTail(insts), "_anon", []any{ins}, out)
			}
		} else {
			return xavSplitFnsLoop(alTail(insts), curFn, alCons(ins, curAcc), out)
		}
	}
}

// Partition a flat IR instruction stream into per-function (name . insts) entries.
func xavSplitFns(insts []any) []any {
	return xavSplitFnsLoop(insts, nil, nil, nil)
}

// Pure alias trampoline: only labels / align + single unconditional jmp to an EXTERNAL fn entry or rt_*
func xavAliasTargetLoop(insts []any, localLbls XaiStrIntMap, fnEntries XaiStrSet, seenJmp any) any {
	if (insts == nil) {
		if (seenJmp == nil) {
			return nil
		} else {
			k := xavLblKey(seenJmp)
			if ((!(alHas(localLbls, k))) &&
				(alHas(fnEntries, k) || (stringp(seenJmp) && alTruthy(xavStrStartsWithP(seenJmp, "rt_"))))) {
				return seenJmp
			} else {
				return nil
			}
		}
	} else {
		ins := alHead(insts)
		op := alHead(ins)
		if ((op == 0) || (op == 50) || (op == 51)) {
			return xavAliasTargetLoop(alTail(insts), localLbls, fnEntries, seenJmp)
		} else if ((seenJmp == nil) && ((op == 7) || (op == 8))) {
			return xavAliasTargetLoop(alTail(insts), localLbls, fnEntries, nth(1, ins))
		} else {
			return nil
		}
	}
}

// Pre-pass for H2: compute guaranteed minimum MV return count (1..4) per function
func xavScanFnMvLoop(insts []any, localLbls XaiStrSet, prev2 any, prev1 any, minRet int64, tailCals XaiStrList, dead bool) struct{ Head int64; Tail XaiStrList } {
	if (insts == nil) {
		return alCons(minRet, tailCals)
	} else {
		ins := alHead(insts)
		op := func() any { if (pairp(ins) && numberp(alHead(ins))) { return alHead(ins) }; return -1 }()
		if (op == 0) {
			return xavScanFnMvLoop(alTail(insts), localLbls, nil, nil, minRet, tailCals, nil)
		} else if alTruthy(dead) {
			return xavScanFnMvLoop(alTail(insts), localLbls, nil, nil, minRet, tailCals, true)
		} else if ((op == 9) && pairp(alTail(ins)) && alTruthy(xavTrapLabelP(nth(1, ins)))) {
			return xavScanFnMvLoop(alTail(insts), localLbls, nil, nil, minRet, tailCals, true)
		} else if (op == 21) {
			isMv := ((!(prev1 == nil)) &&
				pairp(prev1) &&
				(alHead(prev1) == 71) &&
				(xavListLen(prev1) == 3) &&
				alEqual(nth(1, prev1), 216) &&
				alEqual(nth(2, prev1), 9) &&
				(!(prev2 == nil)) &&
				pairp(prev2) &&
				(alHead(prev2) == 4) &&
				(xavListLen(prev2) == 3) &&
				alEqual(nth(1, prev2), 9) &&
				numberp(nth(2, prev2)) &&
				(nth(2, prev2) >= 2))
			rv := func() any {
				if alTruthy(isMv) {
					nv := nth(2, prev2)
					if (nv > 4) {
						return 4
					} else {
						return nv
					}
				} else {
					return 1
				}
			}()
			mr2 := func() any { if (rv < minRet) { return rv }; return minRet }()
			return xavScanFnMvLoop(alTail(insts), localLbls, nil, nil, mr2, tailCals, true)
		} else if ((op == 7) || (op == 8)) {
			tgt := func() any { if pairp(alTail(ins)) { return nth(1, ins) }; return nil }()
			k := func() any { if (tgt == nil) { return "" }; return xavLblKey(tgt) }()
			if ((tgt == nil) || alHas(localLbls, k) || alTruthy(xavTrapLabelP(tgt))) {
				return xavScanFnMvLoop(alTail(insts), localLbls, nil, nil, minRet, tailCals, true)
			} else if (stringp(tgt) && alTruthy(xavStrStartsWithP(tgt, "rt_"))) {
				return xavScanFnMvLoop(alTail(insts), localLbls, nil, nil, 1, tailCals, true)
			} else {
				return xavScanFnMvLoop(
					alTail(insts),
					localLbls,
					nil,
					nil,
					minRet,
					alCons(xavNormCalleeFn(tgt), tailCals),
					true,
				)
			}
		} else if (op == 60) {
			isJtbl := alAnd(
				(!(prev1 == nil)),
				func() any {
					return alAnd(
						pairp(prev1),
						func() any {
							return alAnd(
								(alHead(prev1) == 44),
								func() any {
									return alAnd(
										(xavListLen(prev1) == 4),
										func() any {
											return alAnd(
												alEqual(nth(1, prev1), nth(1, ins)),
												func() any {
													return alAnd(
														(!(prev2 == nil)),
														func() any {
															return alAnd(
																pairp(prev2),
																func() any {
																	return alAnd(
																		(alHead(prev2) == 15),
																		func() any {
																			return alAnd(
																				(xavListLen(prev2) == 3),
																				func() any {
																					return alAnd(
																						alEqual(nth(1, prev2), nth(2, prev1)),
																						func() any {
																							return alAnd(stringp(nth(2, prev2)), func() any { return xavStrContainsP(nth(2, prev2), ".Lctbl_") })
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
			return xavScanFnMvLoop(
				alTail(insts),
				localLbls,
				nil,
				nil,
				func() any { if alTruthy(isJtbl) { return minRet }; return 1 }(),
				tailCals,
				true,
			)
		} else {
			return xavScanFnMvLoop(alTail(insts), localLbls, prev1, ins, minRet, tailCals, nil)
		}
	}
}

// Seed per-function minimum MV return counts and tail-call edges for the H2 MV fixed-point pass.
func xavSeedMvInfoLoop(fns []any, info map[string]struct{ Head int64; Tail XaiStrList }, cur XaiStrIntMap, names XaiStrList) []any {
	if (fns == nil) {
		return []any{info, cur, reverse(names)}
	} else {
		ent := alHead(fns)
		fname := alHead(ent)
		finsts := alTail(ent)
		loc := xavCollectLabelsLoop(finsts, map[any]any{})
		res := xavScanFnMvLoop(finsts, loc, nil, nil, 5, nil, nil)
		mr := alHead(res)
		tcs := alTail(res)
		initV := func() any { if (mr == 5) { return func() any { if (tcs == nil) { return 1 }; return 4 }() }; return mr }()
		return xavSeedMvInfoLoop(
			alTail(fns),
			alPut(info, fname, res),
			alPut(cur, fname, initV),
			alCons(fname, names),
		)
	}
}

// Lower a function's guaranteed MV return count by the minimum across all of its tail callees.
func xavMinTailMvLoop(tcs XaiStrList, cur XaiStrIntMap, acc int64) int64 {
	if (tcs == nil) {
		return acc
	} else {
		tv := alMapGetOr(cur, alHead(tcs), 1)
		acc2 := func() any { if (tv < acc) { return tv }; return acc }()
		return xavMinTailMvLoop(alTail(tcs), cur, acc2)
	}
}

// Run one relaxation pass propagating minimum MV return counts across interprocedural tail calls.
func xavMvFixptPass(names XaiStrList, info map[string]struct{ Head int64; Tail XaiStrList }, cur XaiStrIntMap, changed bool) (XaiStrIntMap, bool) {
	if (names == nil) {
		return cur, changed
	} else {
		fn := alHead(names)
		v0 := alGet(cur, fn)
		tcs := alTail(alGet(info, fn))
		v1 := xavMinTailMvLoop(tcs, cur, v0)
		if (v1 < v0) {
			return xavMvFixptPass(alTail(names), info, alPut(cur, fn, v1), true)
		} else {
			return xavMvFixptPass(alTail(names), info, cur, changed)
		}
	}
}

// Iterate MV return-count relaxation until fixed point or iteration cap.
func xavMvFixptLoop(names XaiStrList, info map[string]struct{ Head int64; Tail XaiStrList }, cur XaiStrIntMap, iters int64) XaiStrIntMap {
	if (iters <= 0) {
		return cur
	} else {
		cur2, ch := xavMvFixptPass(names, info, cur, nil)
		if (ch == nil) {
			return cur2
		} else {
			return xavMvFixptLoop(names, info, cur2, alWrap((iters - 1)))
		}
	}
}

// Compute each function's statically guaranteed minimum MV return count (1..4) for Analysis 5.
func xavComputeFnMvMin(allFns []any) XaiStrIntMap {
	seeded := xavSeedMvInfoLoop(allFns, map[any]any{}, map[any]any{}, nil)
	info := nth(0, seeded)
	cur0 := nth(1, seeded)
	names := nth(2, seeded)
	return xavMvFixptLoop(names, info, cur0, 12)
}

// Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
// Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
func xavIsTermInstP(ins []any) bool {
	op := alHead(ins)
	return alOr(
		(op == 5),
		func() any {
			return alOr(
				(op == 6),
				func() any {
					return alOr(
						(op == 7),
						func() any {
							return alOr(
								(op == 8),
								func() any {
									return alOr(
										(op == 21),
										func() any {
											return alOr(
												(op == 60),
												func() any {
													return alAnd((op == 9), func() any { return xavTrapLabelP(nth(1, ins)) })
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

// Index a function's label offsets and basic-block leaders in one pass (instruction map is built as an O(1) flat vector).
func xavIndexFnLoop(insts []any, idx int64, l2i XaiStrIntMap, llist []any, bstarts XaiIntSet) []any {
	if (insts == nil) {
		return []any{idx, l2i, reverse(llist), bstarts}
	} else {
		ins := alHead(insts)
		op := alHead(ins)
		bs1 := func() any { if (idx == 0) { return alPut(bstarts, 0, true) }; return bstarts }()
		isLbl := (op == 0)
		l2i2 := func() any { if alTruthy(isLbl) { return alPut(l2i, xavLblKey(nth(1, ins)), idx) }; return l2i }()
		llist2 := func() any { if alTruthy(isLbl) { return alCons(nth(1, ins), llist) }; return llist }()
		bs2 := func() any { if alTruthy(isLbl) { return alPut(bs1, idx, true) }; return bs1 }()
		bs3 := func() any { if (alTruthy(xavIsTermInstP(ins)) && (!(alTail(insts) == nil))) { return alPut(bs2, alWrap((idx + 1)), true) }; return bs2 }()
		return xavIndexFnLoop(alTail(insts), alWrap((idx + 1)), l2i2, llist2, bs3)
	}
}

// Build O(1) instruction vector, label map, label list, and block-start set for one function.
func xavIndexFn(insts []any) []any {
	res := xavIndexFnLoop(insts, 0, map[any]any{}, nil, map[any]any{})
	return []any{nth(0, res), alApply(vec, insts), nth(1, res), nth(2, res), nth(3, res)}
}

// Build basic blocks from bstarts over 0..n-1
// Returns (list nb bmap idx-to-blk) where bmap[b] = (list start end)
func xavBuildBlocksLoop(idx int64, n int64, bstarts XaiIntSet, curStart int64, nb int64, bmap XaiIntListMap, i2b XaiIntIntMap) []any {
	if (idx >= n) {
		if (curStart < n) {
			return []any{alWrap((nb + 1)), alPut(bmap, nb, []any{curStart, n}), alPut(i2b, curStart, nb)}
		} else {
			return []any{nb, bmap, i2b}
		}
	} else if ((idx > curStart) && alHas(bstarts, idx)) {
		return xavBuildBlocksLoop(
			alWrap((idx + 1)),
			n,
			bstarts,
			idx,
			alWrap((nb + 1)),
			alPut(bmap, nb, []any{curStart, idx}),
			alPut(i2b, curStart, nb),
		)
	} else {
		return xavBuildBlocksLoop(alWrap((idx + 1)), n, bstarts, curStart, nb, bmap, i2b)
	}
}

// Map every label key in l2i to its block id
func xavMapLblsToBlks(ks XaiStrList, l2i XaiStrIntMap, i2b XaiIntIntMap, out XaiStrIntMap) XaiStrIntMap {
	if (ks == nil) {
		return out
	} else {
		k := alHead(ks)
		idx := alGet(l2i, k)
		blk := alGet(i2b, idx)
		return xavMapLblsToBlks(alTail(ks), l2i, i2b, alPut(out, k, blk))
	}
}

// Check if jmp-r at last-idx is a case jump-table dispatch:
// Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
// Returns jump-table label string or nil
func xavJtblLabelAt(imap XaiInstVec, startIdx int64, lastIdx int64, dstReg int64) any {
	if (alWrap((lastIdx - startIdx)) < 2) {
		return nil
	} else {
		i1 := alAt(imap, alWrap((lastIdx - 1)))
		i2 := alAt(imap, alWrap((lastIdx - 2)))
		if ((alHead(i1) == 44) &&
			(nth(1, i1) == dstReg) &&
			(alHead(i2) == 15) &&
			(nth(1, i2) == nth(2, i1)) &&
			stringp(nth(2, i2)) &&
			alTruthy(xavStrContainsP(nth(2, i2), ".Lctbl_"))) {
			return nth(2, i2)
		} else {
			return nil
		}
	}
}

// Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
func xavCollectJtblSuccsLoop(llist []any, armPfx string, defLbl string, l2b XaiStrIntMap, acc XaiIntList) XaiIntList {
	if (llist == nil) {
		return acc
	} else {
		lbl := alHead(llist)
		if (stringp(lbl) && (alTruthy(xavStrStartsWithP(lbl, armPfx)) || alEqual(lbl, defLbl))) {
			b := alGet(l2b, xavLblKey(lbl))
			return xavCollectJtblSuccsLoop(alTail(llist), armPfx, defLbl, l2b, alCons(b, acc))
		} else {
			return xavCollectJtblSuccsLoop(alTail(llist), armPfx, defLbl, l2b, acc)
		}
	}
}

// Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
func xavJtblSuccs(tlbl string, llist []any, l2b XaiStrIntMap) XaiIntList {
	pos := stringFind(tlbl, ".Lctbl_", 0)
	pfx := alSub(tlbl, 0, pos)
	tid := alSub(tlbl, alWrap((pos + 7)), alLen(tlbl))
	armPfx := alCat(pfx, ".Lcta_", tid, "_")
	defLbl := alCat(pfx, ".Lctd_", tid)
	return xavCollectJtblSuccsLoop(llist, armPfx, defLbl, l2b, nil)
}

// Compute successors of block b: (values succs is-jtbl-p fall-err)
// Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
func xavBlockSuccs(b int64, nb int64, bmap XaiIntListMap, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string) any {
	br := alGet(bmap, b)
	s := nth(0, br)
	e := nth(1, br)
	lastIdx := alWrap((e - 1))
	ins := alAt(imap, lastIdx)
	op := alHead(ins)
	hasFall := (alWrap((b + 1)) < nb)
	fall := func() any { if alTruthy(hasFall) { return []any{alWrap((b + 1))} }; return nil }()
	if ((op == 7) || (op == 8)) {
		k := xavLblKey(nth(1, ins))
		if alHas(l2b, k) {
			return alValues([]any{alGet(l2b, k)}, nil, nil)
		} else {
			return alValues(nil, nil, nil)
		}
	} else if ((op == 5) || (op == 6)) {
		if (!alTruthy(hasFall)) {
			return alValues(nil, nil, alCat(fnName, "@", alStr(lastIdx), ": conditional branch falls off end of function without ret/jmp/trap"))
		} else {
			k := xavLblKey(nth(2, ins))
			if alHas(l2b, k) {
				return alValues(alCons(alGet(l2b, k), fall), nil, nil)
			} else {
				return alValues(fall, nil, nil)
			}
		}
	} else if (op == 21) {
		return alValues(nil, nil, nil)
	} else if (op == 60) {
		tlbl := xavJtblLabelAt(imap, s, lastIdx, nth(1, ins))
		if (tlbl == nil) {
			return alValues(nil, nil, nil)
		} else {
			js := xavJtblSuccs(tlbl, llist, l2b)
			if (js == nil) {
				return alValues(nil, nil, nil)
			} else {
				return alValues(js, true, nil)
			}
		}
	} else if ((op == 9) && alTruthy(xavTrapLabelP(nth(1, ins)))) {
		return alValues(nil, nil, nil)
	} else {
		if (!alTruthy(hasFall)) {
			return alValues(nil, nil, alCat(fnName, "@", alStr(lastIdx), ": control falls off end of function without ret/jmp/trap"))
		} else {
			return alValues(fall, nil, nil)
		}
	}
}

// Pack the 9 components of the unified CFG abstract state into a fixed-layout list.
func xavMkSt(rsp int64, nslots int64, flags int64, r12c int64, r12b int64, vk int64, rslots XaiRslotsMap, gcl int64, xcl int64, nfx int64) []any {
	return []any{rsp, nslots, flags, r12c, r12b, vk, rslots, gcl, xcl, nfx}
}

// Initial reg-vkind: all 16 GPRs start tagged (1 = 0b01 -> 0x55555555 = 1431655765)
func xavEntryState() []any {
	return xavMkSt(0, 0, 0, 4096, 0, 1431655765, map[any]any{}, 0, 0, 0)
}

// Test whether a bit is set in the abstract state's frame/provenance flags word.
func xavFlagP(flags int64, bit int64) bool {
	return (!((flags & bit) == 0))
}

// Set a bit in the abstract state's frame/provenance flags word.
func xavFlagSet(flags int64, bit int64) int64 {
	return (flags | bit)
}

// Clear bit(s) in the frame/provenance flags word (bits 0..12; bits 16.. carry the running-count HI, kept).
func xavFlagClr(flags int64, bit int64) int64 {
	return (flags & (bit ^ -1))
}

// Extract the 2-bit value-kind tag (uninit/tagged/raw/any) for a GPR from the packed 32-bit word.
func xavVkGet(vk int64, r int64) int64 {
	return (alShr(vk, alWrap(alShl(r, 1))) & 3)
}

// Update a single GPR's 2-bit value-kind tag inside the packed 32-bit value-kind word.
func xavVkSet(vk int64, r int64, v int64) int64 {
	sh := alWrap(alShl(r, 1))
	clr := ((alWrap(alShl(3, sh)) ^ 4294967295) & 4294967295)
	return ((vk & clr) | alWrap(alShl((v & 3), sh)))
}

// Lattice total order: tagged(1) < any(3) < uninit(0) < raw(2)
func xavVkRank(v int64) int64 {
	__xar_case_k := v
	switch __xar_case_k {
	case 1:
		return 0
	case 3:
		return 1
	case 0:
		return 2
	default:
		return 3
	}
}

// Join two single-register value kinds using the conservative safety lattice (tagged < any < uninit < raw).
func xavVkJoin1(a int64, b int64) int64 {
	if (a == b) {
		return a
	} else if (xavVkRank(a) >= xavVkRank(b)) {
		return a
	} else {
		return b
	}
}

// Pointwise join of 16 two-bit value kinds. The inverted low bit is the high rank bit;
// the original high bit is the low rank bit. Select the right lane only when its rank is larger.
func xavVkJoin(v1 int64, v2 int64) int64 {
	diff := (v1 ^ v2)
	hiDiff := (diff & 1431655765)
	rightHiWins := (v1 & hiDiff)
	rightLoWins := (alShr(v2, 1) & alShr(diff, 1))
	right := (rightHiWins | (rightLoWins & (1431655765 ^ hiDiff)))
	lanes := (right | alWrap(alShl(right, 1)))
	return (v1 ^ (lanes & diff))
}

// Test exact equality of two CFG abstract states to detect worklist fixed-point convergence.
func xavStateEqP(s1 []any, s2 []any) bool {
	return ((nth(0, s1) == nth(0, s2)) &&
		(nth(1, s1) == nth(1, s2)) &&
		(nth(2, s1) == nth(2, s2)) &&
		(nth(3, s1) == nth(3, s2)) &&
		(nth(4, s1) == nth(4, s2)) &&
		(nth(5, s1) == nth(5, s2)) &&
		(nth(7, s1) == nth(7, s2)) &&
		(nth(8, s1) == nth(8, s2)) &&
		(nth(9, s1) == nth(9, s2)) &&
		alEqual(nth(6, s1), nth(6, s2)))
}

// Merge two abstract states at a CFG join point.
// Structural frame bits (0..5, 9 = 575) MUST match EXACTLY across incoming edges; counted frames merge to the smaller
// running GC slot count (xa-gcd-run stores counts per path), while a noalloc (0) count must match exactly.
// Returns (values ok-p merged-or-err)
func xavStateMerge(old []any, new_2 []any, fnName string, blk int64) any {
	rsp1 := nth(0, old)
	rsp2 := nth(0, new_2)
	ns1 := nth(1, old)
	ns2 := nth(1, new_2)
	fl1 := nth(2, old)
	fl2 := nth(2, new_2)
	if (!(rsp1 == rsp2)) {
		return alValues(nil, alCat(fnName, " blk#", alStr(blk), ": stack depth mismatch at merge (", alStr(rsp1), " vs ", alStr(rsp2), ")"))
	} else if (!((fl1 & 575) == (fl2 & 575))) {
		return alValues(nil, alCat(fnName, " blk#", alStr(blk), ": frame structural state mismatch at merge (", alStr((fl1 & 575)), " vs ", alStr((fl2 & 575)), ")"))
	} else if (alTruthy(xavFlagP(fl1, 1)) && (!(ns1 == ns2)) && ((ns1 < 3) || (ns2 < 3))) {
		return alValues(nil, alCat(fnName, " blk#", alStr(blk), ": frame nslots mismatch at merge (", alStr(ns1), " vs ", alStr(ns2), ")"))
	} else {
		structFl := (fl1 & 575)
		dirtyFl := ((fl1 | fl2) & 448)
		andFl := ((fl1 & fl2) & 7168)
		mfl := ((structFl | (dirtyFl | andFl)) | alWrap(alShl(func() any { if (xavHi(fl1) > xavHi(fl2)) { return xavHi(fl1) }; return xavHi(fl2) }(), 16)))
		mr12c := (nth(3, old) & nth(3, new_2))
		mr12b := (nth(4, old) & nth(4, new_2))
		mvk := xavVkJoin(nth(5, old), nth(5, new_2))
		mrslots := xavRslotsMerge(nth(6, old), nth(6, new_2))
		mgcl := (nth(7, old) | nth(7, new_2))
		mxcl := (nth(8, old) | nth(8, new_2))
		mnfx := (nth(9, old) | nth(9, new_2))
		return alValues(true, xavMkSt(
			rsp1,
			func() any { if (ns2 < ns1) { return ns2 }; return ns1 }(),
			mfl,
			mr12c,
			mr12b,
			mvk,
			mrslots,
			mgcl,
			mxcl,
			mnfx,
		))
	}
}

// Return (values gpr-reads gpr-writes xmm-reads xmm-writes) bitmasks for instruction
func xavInstRwMasks(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 5, 6, 7, 8, 20, 21, 46, 47, 48, 49, 50, 51, 75, 105:
		return alValues(0, 0, 0, 0)
	case 1:
		return alValues(xavBit(nth(2, ins)), xavBit(nth(1, ins)), 0, 0)
	case 2, 14, 38, 135:
		return alValues(xavBit(nth(2, ins)), xavBit(nth(1, ins)), 0, 0)
	case 3, 39, 136:
		return alValues((xavBit(nth(1, ins)) | xavBit(nth(3, ins))), 0, 0, 0)
	case 142:
		return alValues(xavBit(nth(1, ins)), 0, 0, 0)
	case 4, 15, 16, 70:
		return alValues(0, xavBit(nth(1, ins)), 0, 0)
	case 9:
		return alValues(0, 0, 0, 0)
	case 10, 13:
		return alValues(xavBit(nth(1, ins)), 0, 0, 0)
	case 11, 12, 31, 32, 33, 34, 35, 36, 61, 62, 137, 138:
		b := xavBit(nth(1, ins))
		return alValues(b, b, 0, 0)
	case 17, 71:
		return alValues(xavBit(nth(2, ins)), 0, 0, 0)
	case 18:
		return alValues(xavBit(nth(1, ins)), 0, 0, 0)
	case 19:
		return alValues(0, xavBit(nth(1, ins)), 0, 0)
	case 22, 28:
		return alValues((xavBit(nth(1, ins)) | xavBit(nth(2, ins))), 0, 0, 0)
	case 24, 27, 163:
		d := nth(1, ins)
		s := nth(2, ins)
		if (d == s) {
			return alValues(0, xavBit(d), 0, 0)
		} else {
			return alValues((xavBit(d) | xavBit(s)), xavBit(d), 0, 0)
		}
	case 23, 25, 26, 29, 30, 37:
		d := nth(1, ins)
		s := nth(2, ins)
		return alValues((xavBit(d) | xavBit(s)), xavBit(d), 0, 0)
	case 40, 42, 44, 120:
		return alValues((xavBit(nth(2, ins)) | xavBit(nth(3, ins))), xavBit(nth(1, ins)), 0, 0)
	case 41, 43, 45:
		return alValues((xavBit(nth(1, ins)) | (xavBit(nth(2, ins)) | xavBit(nth(3, ins)))), 0, 0, 0)
	case 52:
		return alValues(1, 4, 0, 0)
	case 53:
		return alValues(1, 2051, 0, 0)
	case 54, 55:
		return alValues(194, 194, 0, 0)
	case 56, 69, 78, 139:
		return alValues(xavBit(nth(2, ins)), xavBit(nth(1, ins)), 0, 0)
	case 57, 58, 67:
		return alValues((xavBit(nth(1, ins)) | 2), xavBit(nth(1, ins)), 0, 0)
	case 59, 60:
		return alValues(xavBit(nth(1, ins)), 0, 0, 0)
	case 63, 64:
		return alValues((1 | xavBit(nth(1, ins))), 5, 0, 0)
	case 65, 66:
		return alValues((5 | xavBit(nth(1, ins))), 5, 0, 0)
	case 68:
		return alValues(0, 5, 0, 0)
	case 72, 73:
		return alValues((xavBit(nth(1, ins)) | xavBit(nth(3, ins))), xavBit(nth(3, ins)), 0, 0)
	case 74:
		return alValues((1 | (xavBit(nth(1, ins)) | xavBit(nth(3, ins)))), 1, 0, 0)
	case 76:
		d := nth(2, ins)
		s := nth(3, ins)
		return alValues((xavBit(d) | xavBit(s)), xavBit(d), 0, 0)
	case 77:
		return alValues(xavBit(nth(2, ins)), xavBit(nth(1, ins)), 0, 0)
	case 79, 92:
		return alValues(xavBit(nth(2, ins)), 0, 0, xavBit(nth(1, ins)))
	case 80, 84, 93, 132:
		return alValues(0, xavBit(nth(1, ins)), xavBit(nth(2, ins)), 0)
	case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134:
		return alValues(xavBit(nth(2, ins)), 0, 0, xavBit(nth(1, ins)))
	case 82, 83, 85, 86, 87, 88, 89, 99, 100, 101, 102, 118, 119, 153, 154, 156, 157, 159, 160:
		d := nth(1, ins)
		s := nth(2, ins)
		return alValues(0, 0, (xavBit(d) | xavBit(s)), xavBit(d))
	case 90, 94, 116, 117, 133, 152, 155:
		return alValues(0, 0, xavBit(nth(2, ins)), xavBit(nth(1, ins)))
	case 158:
		d := nth(1, ins)
		s := nth(2, ins)
		return alValues(0, 0, (1 | (xavBit(d) | xavBit(s))), xavBit(d))
	case 91:
		return alValues(0, 0, (xavBit(nth(1, ins)) | xavBit(nth(2, ins))), 0)
	case 96, 98, 107, 115, 122, 128, 151:
		return alValues(xavBit(nth(1, ins)), 0, xavBit(nth(3, ins)), 0)
	case 103:
		return alValues(3, 15, 0, 0)
	case 104:
		return alValues(2, 5, 0, 0)
	case 108, 109, 123, 124, 129, 130, 131:
		return alValues(0, 0, (xavBit(nth(2, ins)) | xavBit(nth(3, ins))), xavBit(nth(1, ins)))
	case 110, 125, 161, 162:
		return alValues(0, 0, (xavBit(nth(1, ins)) | (xavBit(nth(2, ins)) | xavBit(nth(3, ins)))), xavBit(nth(1, ins)))
	case 112:
		return alValues(0, 0, xavBit(nth(2, ins)), xavBit(nth(1, ins)))
	case 113:
		d := nth(1, ins)
		s1 := nth(2, ins)
		s2 := nth(3, ins)
		if (s1 == s2) {
			return alValues(0, 0, 0, xavBit(d))
		} else {
			return alValues(0, 0, (xavBit(s1) | xavBit(s2)), xavBit(d))
		}
	case 164, 165, 166, 167, 173:
		return alValues(0, 0, xavBit(nth(2, ins)), xavBit(nth(1, ins)))
	case 168:
		d := nth(1, ins)
		s := nth(2, ins)
		if (d == s) {
			return alValues(0, 0, 0, xavBit(d))
		} else {
			return alValues(0, 0, (xavBit(d) | xavBit(s)), xavBit(d))
		}
	case 169, 170:
		d := nth(1, ins)
		s := nth(2, ins)
		return alValues(0, 0, (xavBit(d) | xavBit(s)), xavBit(d))
	case 171:
		return alValues(xavBit(nth(2, ins)), 0, 0, xavBit(nth(1, ins)))
	case 172, 174:
		return alValues(0, 0, (xavBit(nth(2, ins)) | xavBit(nth(3, ins))), xavBit(nth(1, ins)))
	case 175, 176:
		return alValues(0, 0, (xavBit(nth(1, ins)) | (xavBit(nth(2, ins)) | xavBit(nth(3, ins)))), xavBit(nth(1, ins)))
	default:
		return alValues(0, 0, 0, 0)
	}
}

// Find first set bit index in 16-bit mask (for diagnostic reporting)
func xavFirstBitLoop(mask int64, i int64) int64 {
	if (i >= 16) {
		return -1
	} else if (!((mask & alWrap(alShl(1, i))) == 0)) {
		return i
	} else {
		return xavFirstBitLoop(mask, alWrap((i + 1)))
	}
}

// Check whether [rbp + off] is inside the GC-scanned local slot window [-8*(nslots+1), -40]
func xavIsGcSlotP(framed bool, nslots int64, off int64) bool {
	return alAnd(
		framed,
		func() any {
			return ((nslots > 3) && (off <= -40) && (off >= alWrap((-8 * alWrap((nslots + 1))))))
		},
	)
}

// Floor-align signed byte offset to 8-byte slot boundary via two's-complement bitmask
func xavAlignDown8(x int64) int64 {
	return (x & -8)
}

// Taint every 8-byte GC slot in [gc-lo, -40] overlapping half-open byte range [lo, hi)
func xavTaintGcLoop(slot int64, endSlot int64, rslots XaiRslotsMap) XaiRslotsMap {
	if (slot > endSlot) {
		return rslots
	} else {
		return xavTaintGcLoop(alWrap((slot + 8)), endSlot, alPut(rslots, slot, true))
	}
}

// Clamp a stack write byte span to the GC-root window and taint every overlapped 8-byte GC slot.
func xavTaintGcRange(lo int64, hi int64, gcLo int64, rslots XaiRslotsMap) XaiRslotsMap {
	alo := func() any { if (lo > gcLo) { return lo }; return gcLo }()
	ahi := func() any { if (hi < -32) { return hi }; return -32 }()
	if (alo >= ahi) {
		return rslots
	} else {
		s0 := xavAlignDown8(alo)
		s1 := xavAlignDown8(alWrap((ahi - 1)))
		return xavTaintGcLoop(s0, s1, rslots)
	}
}

// Taint 8-byte stack slots overlapped by a raw/partial/unaligned store over [lo, hi): fully covered slots become raw (t),
// while a partially covered 'uninit slot stays 'uninit so its unwritten or stale bytes remain unreadable.
func xavTaintStoreLoop(slot int64, endSlot int64, lo int64, hi int64, rslots XaiRslotsMap) XaiRslotsMap {
	if (slot > endSlot) {
		return rslots
	} else {
		return xavTaintStoreLoop(
			alWrap((slot + 8)),
			endSlot,
			lo,
			hi,
			func() any { if (((slot < lo) || (alWrap((slot + 8)) > hi)) && alEq(alGet(rslots, slot), alSym("uninit"))) { return rslots }; return alPut(rslots, slot, true) }(),
		)
	}
}

// Clamp a legacy stack store span [lo, hi) to [min(gc-lo, -408), -32) and apply coverage-aware raw tainting.
func xavTaintStoreRange(lo int64, hi int64, gcLo int64, rslots XaiRslotsMap) XaiRslotsMap {
	minlo := func() any { if (gcLo < -408) { return gcLo }; return -408 }()
	alo := func() any { if (lo > minlo) { return lo }; return minlo }()
	ahi := func() any { if (hi < -32) { return hi }; return -32 }()
	if (alo >= ahi) {
		return rslots
	} else {
		return xavTaintStoreLoop(xavAlignDown8(alo), xavAlignDown8(alWrap((ahi - 1))), lo, hi, rslots)
	}
}

// Mark the 8-byte stack slots at rbp offsets from OFF down to END (step 8) 'uninit (unknown contents); with KEEP-RAW,
// slots already known to hold raw values stay raw.
func xavUninitRangeLoop(off any, end any, rslots any, keepRaw any) any {
	if (off < end) {
		return rslots
	} else {
		return xavUninitRangeLoop(
			alWrap((off - 8)),
			end,
			func() any { if (alTruthy(keepRaw) && alEq(alGet(rslots, off), true)) { return rslots }; return alPut(rslots, off, alSym("uninit")) }(),
			keepRaw,
		)
	}
}

// Running GC slot counts (xa-gcd-run in the compiler): the slots of rbp-offset range [lo, hi) that lie below the
// active GC window and no deeper than -408 (slot 49, the deepest running-count slot) become 'uninit: freshly reserved
// by sub rsp, or left unscanned (possibly stale) across a GC-capable call. A later count store that brings such a
// slot into the window before it is rewritten is rejected (see xav-count-store).
func xavUninitBelowWindow(lo any, hi any, nslots any, rslots any, keepRaw any) any {
	top := func() any { if (nslots > 3) { return alWrap((-8 * alWrap((nslots + 1)))) }; return -32 }()
	h := func() any { if (hi < top) { return hi }; return top }()
	l := func() any { if (lo > -408) { return lo }; return -408 }()
	if (l >= h) {
		return rslots
	} else {
		return xavUninitRangeLoop(xavAlignDown8(alWrap((h - 1))), (alWrap((l + 7)) & -8), rslots, keepRaw)
	}
}

// True when the rbp-offset byte range [lo, lo+w) overlaps a frame slot (at or below -40) marked 'uninit: never
// written since reserved, or left unscanned across a GC-capable call (see xav-uninit-below-window).
func xavUninitReadP(rslots any, lo any, w any) any {
	s := xavAlignDown8(lo)
	if (s >= alWrap((lo + w))) {
		return nil
	} else if ((s <= -40) && alEq(alGet(rslots, s), alSym("uninit"))) {
		return true
	} else {
		return xavUninitReadP(rslots, alWrap((s + 8)), alWrap((w - alWrap((alWrap((s + 8)) - lo)))))
	}
}

// Running GC slot counts: bits 16.. of the frame flags word hold HI, the largest count any path into this point may
// have in [rbp-8], while nslots holds the smallest (xav-state-merge keeps both).
func xavHi(flags any) any {
	return alShr(flags, 16)
}

// Replace HI in a frame flags word.
func xavHiSet(flags any, h any) any {
	return ((flags & 65535) | alWrap(alShl(h, 16)))
}

// GC-root window check at a GC call: a raw or nursery-pointer tagged slot below HI (scanned on some path), or an
// 'uninit slot below LO (scanned on every path), holds a value the GC must not see.
func xavRslotsBadLoop(ks any, rslots any, framed any, lo any, hi any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(func() any {
		v := alGet(rslots, alHead(ks))
		if alEq(v, alSym("nfx")) {
			return nil
		} else if alEq(v, alSym("uninit")) {
			return xavIsGcSlotP(framed, lo, alHead(ks))
		} else {
			return xavIsGcSlotP(framed, hi, alHead(ks))
		}
	}()) {
		return true
	} else {
		return xavRslotsBadLoop(alTail(ks), rslots, framed, lo, hi)
	}
}

// True when a GC call would scan a bad slot (see xav-rslots-bad-loop); HI below LO counts as LO.
func xavRslotsBadP(rslots any, framed any, lo any, hi any) any {
	h := func() any { if (hi > lo) { return hi }; return lo }()
	if ((!alTruthy(framed)) || (h <= 3) || (alLen(rslots) == 0)) {
		return nil
	} else {
		return xavRslotsBadLoop(mapKeys(rslots), rslots, framed, lo, h)
	}
}

// Running GC slot count store (142 rbp -8 c) emitted by xa-gcd-run: only inside a counted frame after its prologue,
// never below the saved callee roots, within the reserved frame, and every slot it brings into the GC window must
// already hold a GC-safe value (written or nil-filled since it was last left unscanned).
func xavCountStore(ins any, st any, fnName any, idx any) any {
	c := nth(3, ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	framed := xavFlagP(flags, 1)
	if (!(alTruthy(framed) && alTruthy(xavFlagP(flags, 2)) && (nslots >= 3))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count store outside a counted frame body"))
	} else if (c < 3) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " below the saved callee roots"))
	} else if (c > 50) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " above the running-count limit 50"))
	} else if (rsp > alWrap((-8 * alWrap((c + 2))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " exceeds allocated stack rsp_delta=", alStr(rsp)))
	} else if alTruthy(xavRslotsHasGcP(nth(6, st), framed, c)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " covers a raw/uninit slot"))
	} else {
		return alValues(true, xavMkSt(
			rsp,
			c,
			xavHiSet(flags, c),
			nth(3, st),
			nth(4, st),
			nth(5, st),
			nth(6, st),
			nth(7, st),
			nth(8, st),
			nth(9, st),
		), nil)
	}
}

// Classify memory access via [base+disp] or SIB, returning (values mkind base disp width):
//   mkind: 0=none, 1=int-load, 2=flt-load, 3=int-store8 (mov-mr), 4=partial/atomic-store,
//          5=flt/simd-store, 6=sib-load, 7=sib-store
func xavMemAccessInfo(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 2:
		return alValues(1, nth(2, ins), nth(3, ins), 8)
	case 135:
		return alValues(1, nth(2, ins), nth(3, ins), 4)
	case 136:
		return alValues(4, nth(1, ins), nth(2, ins), 4)
	case 38:
		return alValues(1, nth(2, ins), nth(3, ins), 1)
	case 81:
		return alValues(2, nth(2, ins), nth(3, ins), 16)
	case 95:
		return alValues(2, nth(2, ins), nth(3, ins), 8)
	case 97:
		return alValues(2, nth(2, ins), nth(3, ins), 16)
	case 106:
		return alValues(2, nth(2, ins), nth(3, ins), 32)
	case 111:
		return alValues(2, nth(2, ins), nth(3, ins), 8)
	case 114:
		return alValues(2, nth(2, ins), nth(3, ins), 4)
	case 121:
		return alValues(2, nth(2, ins), nth(3, ins), 32)
	case 134:
		return alValues(2, nth(2, ins), nth(3, ins), 16)
	case 171:
		return alValues(2, nth(2, ins), nth(3, ins), 16)
	case 126:
		return alValues(2, nth(2, ins), nth(3, ins), 4)
	case 127:
		return alValues(2, nth(2, ins), nth(3, ins), 32)
	case 3:
		return alValues(3, nth(1, ins), nth(2, ins), 8)
	case 142:
		return alValues(3, nth(1, ins), nth(2, ins), 8)
	case 39:
		return alValues(4, nth(1, ins), nth(2, ins), 1)
	case 72, 73, 74:
		return alValues(4, nth(1, ins), nth(2, ins), 8)
	case 96:
		return alValues(5, nth(1, ins), nth(2, ins), 8)
	case 98:
		return alValues(5, nth(1, ins), nth(2, ins), 16)
	case 151:
		return alValues(5, nth(1, ins), nth(2, ins), 16)
	case 107:
		return alValues(5, nth(1, ins), nth(2, ins), 32)
	case 115:
		return alValues(5, nth(1, ins), nth(2, ins), 4)
	case 122:
		return alValues(5, nth(1, ins), nth(2, ins), 32)
	case 128:
		return alValues(5, nth(1, ins), nth(2, ins), 32)
	case 40:
		return alValues(6, nth(2, ins), 0, 1)
	case 42:
		return alValues(6, nth(2, ins), 0, 4)
	case 44:
		return alValues(6, nth(2, ins), 0, 8)
	case 120:
		return alValues(6, nth(2, ins), 0, 4)
	case 41:
		return alValues(7, nth(1, ins), 0, 1)
	case 43:
		return alValues(7, nth(1, ins), 0, 4)
	case 45:
		return alValues(7, nth(1, ins), 0, 8)
	default:
		return alValues(0, 0, 0, 0)
	}
}

// Check callee-saved (rbp/rbx/r14/r15) / r12 / r13 write rules and update dirty flags + r12 tracking
// Returns (values ok-p new-flags new-r12c new-r12b err-msg)
func xavCheckRegWrites(ins any, wmask any, rsp any, framed any, rbpSaved any, flags any, r12c any, r12b any, fnName any, idx any) (any, any, any, any, any) {
	op := alHead(ins)
	if (!((wmask & 8192) == 0)) {
		return nil, flags, r12c, r12b, alCat(fnName, "@", alStr(idx), ": forbidden write to nursery limit reg r13")
	} else {
		w12 := (!((wmask & 4096) == 0))
		r12Ok := func() any {
			if (!alTruthy(w12)) {
				return true
			} else {
				return (((op == 11) && (nth(1, ins) == 12) && (nth(2, ins) > 0) && ((nth(2, ins) & 7) == 0)) ||
					((op == 14) &&
						(nth(1, ins) == 12) &&
						(nth(2, ins) == 12) &&
						(nth(3, ins) > 0) &&
						((nth(3, ins) & 7) == 0)) ||
					((op == 1) && (nth(1, ins) == 12) && (!((r12b & xavBit(nth(2, ins))) == 0))))
			}
		}()
		if (!alTruthy(r12Ok)) {
			return nil, flags, r12c, r12b, alCat(fnName, "@", alStr(idx), ": unauthorized write to nursery pointer r12")
		} else {
			wRbp := (!((wmask & 32) == 0))
			rbpOk := func() any {
				if (!alTruthy(wRbp)) {
					return true
				} else {
					return alOr(
						alAnd(
							(op == 1),
							func() any {
								return alAnd(
									(nth(1, ins) == 5),
									func() any {
										return alAnd(
											(nth(2, ins) == 4),
											func() any {
												return alAnd(
													(!alTruthy(framed)),
													func() any {
														return alAnd((rsp == -8), func() any { return rbpSaved })
													},
												)
											},
										)
									},
								)
							},
						),
						func() any {
							return alAnd(
								(op == 19),
								func() any {
									return alAnd(
										(nth(1, ins) == 5),
										func() any {
											return alAnd(rbpSaved, func() any { return (rsp == -8) })
										},
									)
								},
							)
						},
					)
				}
			}()
			if (!alTruthy(rbpOk)) {
				return nil, flags, r12c, r12b, alCat(fnName, "@", alStr(idx), ": unauthorized write to callee-saved frame pointer rbp")
			} else {
				wCs := (wmask & 49160)
				if ((!alTruthy(framed)) && (!(wCs == 0))) {
					return nil, flags, r12c, r12b, alCat(fnName, "@", alStr(idx), ": unframed path clobbers callee-saved reg ", xavRegName(xavFirstBitLoop(wCs, 0)))
				} else {
					isRestRbx := alAnd(
						(op == 2),
						func() any {
							return alAnd(
								(nth(1, ins) == 3),
								func() any {
									return alAnd(
										(nth(2, ins) == 5),
										func() any {
											return alAnd((nth(3, ins) == -16), func() any { return xavFlagP(flags, 8) })
										},
									)
								},
							)
						},
					)
					isRestR14 := alAnd(
						(op == 2),
						func() any {
							return alAnd(
								(nth(1, ins) == 14),
								func() any {
									return alAnd(
										(nth(2, ins) == 5),
										func() any {
											return alAnd((nth(3, ins) == -24), func() any { return xavFlagP(flags, 16) })
										},
									)
								},
							)
						},
					)
					isRestR15 := alAnd(
						(op == 2),
						func() any {
							return alAnd(
								(nth(1, ins) == 15),
								func() any {
									return alAnd(
										(nth(2, ins) == 5),
										func() any {
											return alAnd((nth(3, ins) == -32), func() any { return xavFlagP(flags, 32) })
										},
									)
								},
							)
						},
					)
					f1 := func() any {
						if alTruthy(isRestRbx) {
							return xavFlagClr(flags, 64)
						} else if (!((wmask & 8) == 0)) {
							return xavFlagSet(flags, 64)
						} else {
							return flags
						}
					}()
					f2 := func() any {
						if alTruthy(isRestR14) {
							return xavFlagClr(f1, 128)
						} else if (!((wmask & 16384) == 0)) {
							return xavFlagSet(f1, 128)
						} else {
							return f1
						}
					}()
					f3 := func() any {
						if alTruthy(isRestR15) {
							return xavFlagClr(f2, 256)
						} else if (!((wmask & 32768) == 0)) {
							return xavFlagSet(f2, 256)
						} else {
							return f2
						}
					}()
					f4a := func() any {
						if (((op == 4) && (nth(1, ins) == 10) && alEqual(nth(2, ins), 1)) ||
							((op == 70) && (nth(1, ins) == 10) && (nth(2, ins) == 216))) {
							return xavFlagSet(f3, 1024)
						} else if (!((wmask & 1024) == 0)) {
							return xavFlagClr(f3, 1024)
						} else {
							return f3
						}
					}()
					f4b := func() any {
						if ((op == 1) &&
							(nth(1, ins) == 10) &&
							((nth(2, ins) == 12) || ((nth(2, ins) == 0) && alTruthy(xavFlagP(f4a, 4096))))) {
							return xavFlagSet(f4a, 2048)
						} else if (!((wmask & 1024) == 0)) {
							return xavFlagClr(f4a, 2048)
						} else {
							return f4a
						}
					}()
					f4 := func() any { if (!((wmask & 1) == 0)) { return xavFlagClr(f4b, 4096) }; return f4b }()
					notw := ((wmask ^ 65535) & 65535)
					c1 := func() any {
						if alTruthy(w12) {
							return 4096
						} else {
							c0 := ((r12c & notw) | 4096)
							if ((op == 1) && (nth(2, ins) == 12)) {
								return (c0 | xavBit(nth(1, ins)))
							} else {
								return c0
							}
						}
					}()
					b1 := func() any {
						if alTruthy(w12) {
							return 0
						} else {
							b0 := (r12b & notw)
							if ((op == 14) && (nth(2, ins) == 12) && (nth(3, ins) > 0) && ((nth(3, ins) & 7) == 0)) {
								return (b0 | xavBit(nth(1, ins)))
							} else if ((op == 11) &&
								(nth(2, ins) > 0) &&
								((nth(2, ins) & 7) == 0) &&
								((!((r12c & xavBit(nth(1, ins))) == 0)) || (!((r12b & xavBit(nth(1, ins))) == 0)))) {
								return (b0 | xavBit(nth(1, ins)))
							} else {
								return b0
							}
						}
					}()
					return true, f4, c1, b1, nil
				}
			}
		}
	}
}

// Downgrade any 'alloc stack markers to plain raw (t) across GC-capable calls (GC may move nursery!)
func xavRslotsClearAllocLoop(ks XaiIntList, src XaiRslotsMap, dst XaiRslotsMap) XaiRslotsMap {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		return xavRslotsClearAllocLoop(
			alTail(ks),
			src,
			func() any { if alEq(alGet(src, k), alSym("alloc")) { return alPut(dst, k, true) }; return dst }(),
		)
	}
}

// Invalidate nursery-pointer 'alloc stack slot markers across GC-capable calls.
func xavRslotsClearAlloc(rslots XaiRslotsMap) XaiRslotsMap {
	if (alLen(rslots) == 0) {
		return rslots
	} else {
		return xavRslotsClearAllocLoop(mapKeys(rslots), rslots, rslots)
	}
}

// Check whether rslots contains any raw/uninit tainted offset inside GC-root window [-8*(nslots+1), -40]
// ('nfx marks known non-fixnum tagged values like nil/ptrs, which are valid GC roots!)
func xavRslotsHasGcLoop(ks XaiIntList, rslots XaiRslotsMap, framed bool, nslots int64) bool {
	if (ks == nil) {
		return nil
	} else if ((!(alEq(alGet(rslots, alHead(ks)), alSym("nfx")))) &&
		alTruthy(xavIsGcSlotP(framed, nslots, alHead(ks)))) {
		return true
	} else {
		return xavRslotsHasGcLoop(alTail(ks), rslots, framed, nslots)
	}
}

// Return true if any tainted raw/uninit slot currently lies within the active GC-root window.
func xavRslotsHasGcP(rslots XaiRslotsMap, framed bool, nslots int64) bool {
	if ((!alTruthy(framed)) || (nslots <= 3) || (alLen(rslots) == 0)) {
		return nil
	} else {
		return xavRslotsHasGcLoop(mapKeys(rslots), rslots, framed, nslots)
	}
}

// Static .rodata object labels that may be tagged immediately after (15 dst lbl) via (11 dst tag).
// Excludes all defined .text code labels (code-lbls) and xfn_* / xfn:* prefixes so raw code pointers cannot be laundered!
func xavStaticDataTagP(lbl any, tag int64, codeLbls XaiStrSet) bool {
	if ((!stringp(lbl)) ||
		((!(codeLbls == nil)) && alHas(codeLbls, xavLblKey(lbl))) ||
		alTruthy(xavStrStartsWithP(lbl, "xfn_")) ||
		alTruthy(xavStrStartsWithP(lbl, "xfn:")) ||
		alTruthy(xavStrContainsP(lbl, "_xfn_")) ||
		alTruthy(xavStrContainsP(lbl, "_xfn:"))) {
		return nil
	} else {
		__xar_case_k := tag
		switch __xar_case_k {
		case 2:
			return alOr(
				xavStrStartsWithP(lbl, "xstr_"),
				func() any {
					return alOr(
						xavStrStartsWithP(lbl, "xbx_db_"),
						func() any {
							return alOr(xavStrContainsP(lbl, "_xstr_"), func() any { return xavStrContainsP(lbl, "_xbx_db_") })
						},
					)
				},
			)
		case 4:
			return alOr(
				xavStrStartsWithP(lbl, "xclo_"),
				func() any {
					return alOr(
						xavStrStartsWithP(lbl, "xclo:"),
						func() any {
							return alOr(
								xavStrStartsWithP(lbl, "rt_clo_"),
								func() any {
									return alOr(xavStrContainsP(lbl, "_xclo_"), func() any { return xavStrContainsP(lbl, "_xclo:") })
								},
							)
						},
					)
				},
			)
		case 5:
			return alOr(
				xavStrStartsWithP(lbl, "xbx_df64_"),
				func() any {
					return alOr(
						xavStrStartsWithP(lbl, "xbx_dtv_"),
						func() any {
							return alOr(
								xavStrContainsP(lbl, "_xbx_df64_"),
								func() any {
									return xavStrContainsP(lbl, "_xbx_dtv_")
								},
							)
						},
					)
				},
			)
		default:
			return nil
		}
	}
}

// Known non-fixnum mov-rrip data labels (symbols, empty string, bigints, quoted constants; not xg_* globals)
func xavRripNonfxLblP(lbl any) any {
	return alAnd(
		stringp(lbl),
		func() any {
			return alOr(
				alEqual(lbl, "rt_val_t"),
				func() any {
					return alOr(
						alEqual(lbl, "rt_val_empty_str"),
						func() any {
							return alOr(
								xavStrStartsWithP(lbl, "xsym_"),
								func() any {
									return alOr(
										xavStrStartsWithP(lbl, "xbig_"),
										func() any {
											return alOr(
												xavStrStartsWithP(lbl, "xq_"),
												func() any {
													return alOr(
														xavStrContainsP(lbl, "_xsym_"),
														func() any {
															return alOr(xavStrContainsP(lbl, "_xbig_"), func() any { return xavStrContainsP(lbl, "_xq_") })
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

// Runtime helpers known to return non-fixnum tagged pointers (never fixnums)
func xavRtNonfxRetP(tgt any) any {
	return (stringp(tgt) &&
		(alEqual(tgt, "rt_b_cons") ||
			alEqual(tgt, "rt_alloc_clo") ||
			alEqual(tgt, "rt_make_clo") ||
			alEqual(tgt, "rt_b_vec") ||
			alEqual(tgt, "rt_b_cat") ||
			alEqual(tgt, "rt_b_str") ||
			alEqual(tgt, "rt_b_list") ||
			alEqual(tgt, "rt_b_map") ||
			alEqual(tgt, "rt_b_f64_box")))
}

// Update reg-vkind, raw-slots, and non-fixnum mask (nfx) for a non-call instruction.
// raw (2) is STICKY through arithmetic/bitwise/shift/lea/mul ops so raw cannot be laundered to any (3)!
// Non-fixnum tagged values (nil=7, heap/static pointers) are tracked in nfx so tag-forging ALU ops yield raw (2)!
func xavUpdateVkind(ins []any, prevIns any, prevVk int64, prevNfx int64, rsp int64, framed bool, nslots int64, vk int64, rslots XaiRslotsMap, r10Alloc bool, nfx int64, codeLbls XaiStrSet) any {
	op := alHead(ins)
	gcLo := alWrap((-8 * alWrap((nslots + 1))))
	__xar_case_k := op
	switch __xar_case_k {
	case 38, 40, 42, 56, 69, 78, 80, 84, 93, 120, 132, 135, 137, 138, 139:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 53:
		return alValues(xavVkSet(vk, 0, 2), rslots, xavNfxClr(nfx, 0))
	case 35, 36:
		dst := nth(1, ins)
		cnt := nth(2, ins)
		isPow2Mod := ((op == 35) &&
			(!(prevIns == nil)) &&
			(alHead(prevIns) == 34) &&
			(nth(1, prevIns) == dst) &&
			(nth(2, prevIns) == cnt) &&
			(xavVkGet(prevVk, dst) == 1) &&
			(!(alTruthy(xavNfxP(prevNfx, dst)))))
		if (cnt == 0) {
			return alValues(vk, rslots, nfx)
		} else if alTruthy(isPow2Mod) {
			return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxClr(nfx, dst))
		} else {
			return alValues(xavVkSet(vk, dst, 2), rslots, xavNfxClr(nfx, dst))
		}
	case 58, 67:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 34:
		dst := nth(1, ins)
		cnt := (nth(2, ins) & 63)
		cur := xavVkGet(vk, dst)
		k := func() any {
			if (cnt == 0) {
				return cur
			} else if (cnt >= 3) {
				return 1
			} else if ((cur == 2) || alTruthy(xavNfxP(nfx, dst))) {
				return 2
			} else if (cur == 1) {
				return 1
			} else {
				return 3
			}
		}()
		nnfx := func() any { if (cnt == 0) { return nfx }; return xavNfxClr(nfx, dst) }()
		return alValues(xavVkSet(vk, dst, k), rslots, nnfx)
	case 52:
		return alValues(xavVkSet(vk, 2, 2), rslots, xavNfxClr(nfx, 2))
	case 65, 66, 68:
		return alValues(xavVkSet(xavVkSet(vk, 0, 2), 2, 2), rslots, xavNfxClr(xavNfxClr(nfx, 0), 2))
	case 77:
		dst := nth(1, ins)
		src := nth(2, ins)
		imm := nth(3, ins)
		sk := xavVkGet(vk, src)
		k := func() any {
			if ((imm & 7) == 0) {
				return 1
			} else if ((sk == 2) || alTruthy(xavNfxP(nfx, src))) {
				return 2
			} else if (sk == 1) {
				return 1
			} else {
				return 3
			}
		}()
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst))
	case 4:
		dst := nth(1, ins)
		imm := nth(2, ins)
		isNil := alEqual(imm, 7)
		k := func() any { if (alTruthy(isNil) || alEqual(alMod(imm, 8), 0)) { return 1 }; return 2 }()
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxPut(nfx, dst, isNil))
	case 16:
		dst := nth(1, ins)
		lbl := nth(2, ins)
		return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxPut(nfx, dst, xavRripNonfxLblP(lbl)))
	case 15:
		dst := nth(1, ins)
		return alValues(xavVkSet(vk, dst, 2), rslots, xavNfxClr(nfx, dst))
	case 14:
		dst := nth(1, ins)
		base := nth(2, ins)
		disp := nth(3, ins)
		lo := (disp & 7)
		bk := xavVkGet(vk, base)
		bnfx := xavNfxP(nfx, base)
		isStaticTag := alAnd(
			(!(prevIns == nil)),
			func() any {
				return alAnd(
					(alHead(prevIns) == 15),
					func() any {
						return alAnd(
							(nth(1, prevIns) == base),
							func() any {
								return xavStaticDataTagP(nth(2, prevIns), disp, codeLbls)
							},
						)
					},
				)
			},
		)
		isPtrTag := alOr(
			isStaticTag,
			func() any {
				return alOr(
					((base == 12) && (!(lo == 0))),
					func() any {
						return alAnd((base == 10), func() any { return alAnd((!(lo == 0)), func() any { return r10Alloc }) })
					},
				)
			},
		)
		k := func() any {
			if alTruthy(isPtrTag) {
				return 1
			} else if ((base == 12) && (lo == 0)) {
				return 2
			} else if (bk == 2) {
				return 2
			} else if (!(lo == 0)) {
				return 2
			} else if (alTruthy(bnfx) && (!(disp == 0))) {
				return 2
			} else if (bk == 1) {
				return 1
			} else {
				return 3
			}
		}()
		dnfx := alOr(
			isPtrTag,
			func() any {
				return alAnd(bnfx, func() any { return ((disp == 0) && (!(k == 2))) })
			},
		)
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxPut(nfx, dst, dnfx))
	case 1:
		d := nth(1, ins)
		s := nth(2, ins)
		return alValues(xavVkSet(vk, d, xavVkGet(vk, s)), rslots, xavNfxPut(nfx, d, xavNfxP(nfx, s)))
	case 2:
		dst := nth(1, ins)
		base := nth(2, ins)
		off := nth(3, ins)
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			if (((roff & 7) == 0) && (roff <= -40)) {
				rtag := alGet(rslots, roff)
				return alValues(xavVkSet(
					vk,
					dst,
					func() any {
						if alEq(rtag, alSym("nfx")) {
							return 1
						} else if alEq(rtag, alSym("uninit")) {
							return 3
						} else if (!(rtag == nil)) {
							return 2
						} else if alTruthy(xavIsGcSlotP(framed, nslots, roff)) {
							return 1
						} else {
							return 3
						}
					}(),
				), rslots, xavNfxPut(nfx, dst, alEq(rtag, alSym("nfx"))))
			} else {
				return alValues(xavVkSet(vk, dst, 3), rslots, xavNfxClr(nfx, dst))
			}
		} else {
			return alValues(xavVkSet(vk, dst, 3), rslots, xavNfxClr(nfx, dst))
		}
	case 3:
		base := nth(1, ins)
		off := nth(2, ins)
		src := nth(3, ins)
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			if (((roff & 7) == 0) && (roff <= -40)) {
				sk := xavVkGet(vk, src)
				if ((sk == 2) || (sk == 0)) {
					return alValues(vk, alPut(rslots, roff, true), nfx)
				} else if alTruthy(xavNfxP(nfx, src)) {
					return alValues(vk, alPut(rslots, roff, alSym("nfx")), nfx)
				} else {
					return alValues(vk, func() any { if alHas(rslots, roff) { return alDel(rslots, roff) }; return rslots }(), nfx)
				}
			} else {
				return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + 8)), gcLo, rslots), nfx)
			}
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 142:
		base := nth(1, ins)
		off := nth(2, ins)
		imm := nth(3, ins)
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			if (((roff & 7) == 0) && (roff <= -40)) {
				return alValues(vk, func() any {
					if alEqual(imm, 7) {
						return alPut(rslots, roff, alSym("nfx"))
					} else if ((imm & 7) == 0) {
						if alHas(rslots, roff) {
							return alDel(rslots, roff)
						} else {
							return rslots
						}
					} else {
						return alPut(rslots, roff, true)
					}
				}(), nfx)
			} else {
				return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + 8)), gcLo, rslots), nfx)
			}
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 39, 136:
		base := nth(1, ins)
		off := nth(2, ins)
		width := func() any { if (op == 136) { return 4 }; return 1 }()
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + width)), gcLo, rslots), nfx)
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 72, 73, 74:
		base := nth(1, ins)
		off := nth(2, ins)
		d := func() any { if (op == 74) { return 0 }; return nth(3, ins) }()
		nrslots := func() any {
			if (alTruthy(framed) && ((base == 5) || (base == 4))) {
				roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
				return xavTaintStoreRange(roff, alWrap((roff + 8)), gcLo, rslots)
			} else {
				return rslots
			}
		}()
		return alValues(xavVkSet(vk, d, 3), nrslots, xavNfxClr(nfx, d))
	case 96, 98, 107, 115, 122, 128, 151:
		base := nth(1, ins)
		off := nth(2, ins)
		width := func() any {
			__xar_case_k_2 := op
			switch __xar_case_k_2 {
			case 115:
				return 4
			case 96:
				return 8
			case 98, 151:
				return 16
			default:
				return 32
			}
		}()
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			return alValues(vk, xavTaintStoreRange(roff, alWrap((roff + width)), gcLo, rslots), nfx)
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 11, 12, 32, 33:
		dst := nth(1, ins)
		imm := nth(2, ins)
		cur := xavVkGet(vk, dst)
		dnfx := xavNfxP(nfx, dst)
		isStaticTag := alAnd(
			(op == 11),
			func() any {
				return alAnd(
					(!(prevIns == nil)),
					func() any {
						return alAnd(
							(alHead(prevIns) == 15),
							func() any {
								return alAnd(
									(nth(1, prevIns) == dst),
									func() any {
										return xavStaticDataTagP(nth(2, prevIns), imm, codeLbls)
									},
								)
							},
						)
					},
				)
			},
		)
		isAllocTag := alAnd(
			(op == 11),
			func() any {
				return alAnd(
					(dst == 10),
					func() any {
						return alAnd(r10Alloc, func() any { return ((imm >= 1) && (imm <= 6)) })
					},
				)
			},
		)
		k := func() any {
			if (alTruthy(isStaticTag) || alTruthy(isAllocTag)) {
				return 1
			} else if (cur == 2) {
				return 2
			} else if (!((imm & 7) == 0)) {
				return 2
			} else if (alTruthy(dnfx) && (!(alEqual(imm, 0)))) {
				return 2
			} else {
				return cur
			}
		}()
		nnfx := func() any {
			if (alTruthy(isStaticTag) || alTruthy(isAllocTag)) {
				return xavNfxSet(nfx, dst)
			} else if (alTruthy(dnfx) && alEqual(imm, 0) && (!(k == 2))) {
				return nfx
			} else {
				return xavNfxClr(nfx, dst)
			}
		}()
		return alValues(xavVkSet(vk, dst, k), rslots, nnfx)
	case 31:
		dst := nth(1, ins)
		imm := nth(2, ins)
		k := func() any { if ((imm & 7) == 0) { return 1 }; return 2 }()
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst))
	case 24, 27:
		d := nth(1, ins)
		s := nth(2, ins)
		if (d == s) {
			return alValues(xavVkSet(vk, d, 1), rslots, xavNfxClr(nfx, d))
		} else {
			dk := xavVkGet(vk, d)
			sk := xavVkGet(vk, s)
			return alValues(xavVkSet(
				vk,
				d,
				func() any {
					if ((dk == 2) || (sk == 2) || alTruthy(xavNfxP(nfx, d)) || alTruthy(xavNfxP(nfx, s))) {
						return 2
					} else if ((dk == 1) && (sk == 1)) {
						return 1
					} else {
						return 3
					}
				}(),
			), rslots, xavNfxClr(nfx, d))
		}
	case 163:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, func() any { if (d == nth(2, ins)) { return 1 }; return 2 }()), rslots, xavNfxClr(nfx, d))
	case 23, 25, 26:
		d := nth(1, ins)
		s := nth(2, ins)
		dk := xavVkGet(vk, d)
		sk := xavVkGet(vk, s)
		return alValues(xavVkSet(
			vk,
			d,
			func() any {
				if ((dk == 2) || (sk == 2) || alTruthy(xavNfxP(nfx, d)) || alTruthy(xavNfxP(nfx, s))) {
					return 2
				} else if ((dk == 1) && (sk == 1)) {
					return 1
				} else {
					return 3
				}
			}(),
		), rslots, xavNfxClr(nfx, d))
	case 29, 30:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 37:
		d := nth(1, ins)
		s := nth(2, ins)
		dk := xavVkGet(vk, d)
		sk := xavVkGet(vk, s)
		isFxMul := alAnd(
			(!(prevIns == nil)),
			func() any {
				return alAnd(
					(alHead(prevIns) == 36),
					func() any {
						return alAnd(
							(nth(2, prevIns) == 3),
							func() any {
								return alOr(
									alAnd(
										(nth(1, prevIns) == d),
										func() any {
											return func() any {
												pk := xavVkGet(prevVk, d)
												return (((pk == 1) || (pk == 3)) &&
													(!(alTruthy(xavNfxP(prevNfx, d)))) &&
													((sk == 1) || (sk == 3)) &&
													(!(alTruthy(xavNfxP(nfx, s)))))
											}()
										},
									),
									func() any {
										return alAnd(
											(nth(1, prevIns) == s),
											func() any {
												return func() any {
													pk := xavVkGet(prevVk, s)
													return (((pk == 1) || (pk == 3)) &&
														(!(alTruthy(xavNfxP(prevNfx, s)))) &&
														((dk == 1) || (dk == 3)) &&
														(!(alTruthy(xavNfxP(nfx, d)))))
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
		return alValues(xavVkSet(
			vk,
			d,
			func() any {
				if alTruthy(isFxMul) {
					return 1
				} else if ((dk == 2) || (sk == 2) || alTruthy(xavNfxP(nfx, d)) || alTruthy(xavNfxP(nfx, s))) {
					return 2
				} else if ((dk == 1) && (sk == 1)) {
					return 1
				} else {
					return 3
				}
			}(),
		), rslots, xavNfxClr(nfx, d))
	case 57, 61:
		d := nth(1, ins)
		dk := xavVkGet(vk, d)
		k := func() any {
			if ((dk == 2) || alTruthy(xavNfxP(nfx, d))) {
				return 2
			} else if (dk == 1) {
				return 1
			} else {
				return 3
			}
		}()
		return alValues(xavVkSet(vk, d, k), rslots, xavNfxClr(nfx, d))
	case 62:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 44:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 3), rslots, xavNfxClr(nfx, d))
	case 19:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 3), rslots, xavNfxClr(nfx, d))
	case 70:
		dst := nth(1, ins)
		off := nth(2, ins)
		return alValues(xavVkSet(vk, dst, func() any { if ((off >= 232) && (off <= 256)) { return 1 }; return 3 }()), rslots, xavNfxClr(nfx, dst))
	case 76:
		d := nth(2, ins)
		s := nth(3, ins)
		return alValues(xavVkSet(vk, d, xavVkJoin1(xavVkGet(vk, d), xavVkGet(vk, s))), rslots, xavNfxPut(nfx, d, alOr(xavNfxP(nfx, d), func() any { return xavNfxP(nfx, s) })))
	case 63, 64:
		r := nth(1, ins)
		k := func() any {
			if ((xavVkGet(vk, 0) == 2) ||
				(xavVkGet(vk, r) == 2) ||
				alTruthy(xavNfxP(nfx, 0)) ||
				alTruthy(xavNfxP(nfx, r))) {
				return 2
			} else {
				return 3
			}
		}()
		return alValues(xavVkSet(xavVkSet(vk, 0, k), 2, k), rslots, xavNfxClr(xavNfxClr(nfx, 0), 2))
	case 104:
		return alValues(xavVkSet(xavVkSet(vk, 0, 3), 2, 3), rslots, xavNfxClr(xavNfxClr(nfx, 0), 2))
	case 103:
		return alValues(xavVkSet(xavVkSet(xavVkSet(xavVkSet(vk, 0, 3), 1, 3), 2, 3), 3, 3), rslots, (nfx & 65520))
	default:
		return alValues(vk, rslots, nfx)
	}
}

// Detect mv-let guarded cmovge: r10-mv-cnt set AND exact (10 10 K) immediately before (76 "ge" dst src)
func xavIsMvGuardedCmovP(prevIns any, ins []any, flags int64) bool {
	return alAnd(
		xavFlagP(flags, 1024),
		func() any {
			return alAnd(
				(!(prevIns == nil)),
				func() any {
					return alAnd(
						(alHead(prevIns) == 10),
						func() any {
							return alAnd(
								(nth(1, prevIns) == 10),
								func() any {
									return alAnd(
										(alHead(ins) == 76),
										func() any {
											return alAnd(
												alEqual(nth(1, ins), "ge"),
												func() any {
													return func() any {
														k := nth(2, prevIns)
														src := nth(3, ins)
														return (((k == 2) && (src == 2)) || ((k == 3) && (src == 1)) || ((k == 4) && (src == 8)))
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

// Step a single instruction on abstract state st.
// Returns (values ok-p next-st err-msg)
func xavStepInst(ins []any, prevIns any, prevVk int64, prevNfx int64, st []any, fnName string, idx int64, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, fnMvMin XaiStrIntMap, codeLbls XaiStrSet) any {
	op := alHead(ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	r12c := nth(3, st)
	r12b := nth(4, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	gcl := nth(7, st)
	xcl := nth(8, st)
	nfx := nth(9, st)
	framed := xavFlagP(flags, 1)
	proDone := xavFlagP(flags, 2)
	rbpSaved := xavFlagP(flags, 4)
	strictNoalloc := nth(0, rtTbls)
	rmask, wmask, xrmask, xwmask := xavInstRwMasks(ins)
	effRmask := func() any { if alTruthy(xavIsMvGuardedCmovP(prevIns, ins, flags)) { return xavBit(nth(2, ins)) }; return rmask }()
	badGpr := (gcl & effRmask)
	badXmm := (xcl & xrmask)
	if (!(badGpr == 0)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": read of caller-saved GPR ", xavRegName(xavFirstBitLoop(badGpr, 0)), " clobbered by prior call"))
	} else if (!(badXmm == 0)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": read of caller-saved xmm", alStr(xavFirstBitLoop(badXmm, 0)), " clobbered by prior call"))
	} else if ((op == 142) && alEq(nth(1, ins), 5) && alEq(nth(2, ins), -8)) {
		return xavCountStore(ins, st, fnName, idx)
	} else {
		mkind, base, disp, width := xavMemAccessInfo(ins)
		isWr := ((mkind == 3) || (mkind == 4) || (mkind == 5))
		isFlt := (mkind == 5)
		isSibWr := (mkind == 7)
		isBd := ((mkind >= 1) && (mkind <= 5))
		rbpOff := func() any { if (base == 5) { return disp }; return alWrap((alWrap((rsp + 8)) + disp)) }()
		rbpEnd := alWrap((rbpOff + width))
		gcLo := alWrap((-8 * alWrap((nslots + 1))))
		nhi := func() any { if (xavHi(flags) > nslots) { return xavHi(flags) }; return nslots }()
		gcHi := alWrap((-8 * alWrap((nhi + 1))))
		if (alTruthy(isSibWr) && ((base == 5) || (base == 4))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden SIB store with stack/frame pointer base ", xavRegName(base)))
		} else if (alTruthy(isBd) && (!alTruthy(framed)) && (base == 4) && (disp < 0)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed stack access [rsp+", alStr(disp), "] below rsp"))
		} else if (alTruthy(isBd) &&
			(!alTruthy(framed)) &&
			alTruthy(isWr) &&
			(base == 4) &&
			alTruthy(func() any { if alTruthy(rbpSaved) { return (alWrap((alWrap((rsp + disp)) + width)) > -8) }; return (alWrap((alWrap((rsp + disp)) + width)) > 0) }())) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed write [rsp+", alStr(disp), "] overlaps saved rbp or caller return address/frame"))
		} else if (alTruthy(isBd) && (!alTruthy(framed)) && alTruthy(isWr) && (base == 5)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed write through caller frame pointer [rbp+", alStr(disp), "]"))
		} else if (alTruthy(isBd) &&
			alTruthy(framed) &&
			((base == 5) || (base == 4)) &&
			(rbpOff < alWrap((rsp + 8)))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": frame/stack access [", xavRegName(base), "+", alStr(disp), "] (rbp", alStr(rbpOff), ") below current rsp (min ", alStr(alWrap((rsp + 8))), ")"))
		} else if (alTruthy(isBd) &&
			alTruthy(framed) &&
			alTruthy(isWr) &&
			((base == 5) || (base == 4)) &&
			(rbpEnd > -32)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": write [", xavRegName(base), "+", alStr(disp), "] (width=", alStr(width), ", rbp", alStr(rbpOff), "..", alStr(rbpEnd), ") overlaps protected frame slot [rbp-32..+inf)"))
		} else if (alTruthy(isBd) &&
			alTruthy(framed) &&
			alTruthy(isFlt) &&
			((base == 5) || (base == 4)) &&
			(nhi > 3) &&
			(rbpOff < -32) &&
			(rbpEnd > gcHi)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unboxed float/SIMD write [", xavRegName(base), "+", alStr(disp), "] (width=", alStr(width), ") overlaps GC-root slots"))
		} else if (alTruthy(framed) &&
			(op == 14) &&
			(nth(2, ins) == 5) &&
			(nth(3, ins) <= -40) &&
			(nth(3, ins) < gcLo)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": address of frame slot [rbp", alStr(nth(3, ins)), "] escapes outside the counted GC window (nslots=", alStr(nslots), ")"))
		} else if (alTruthy(framed) &&
			((mkind == 1) || (mkind == 2)) &&
			((base == 5) || (base == 4)) &&
			alTruthy(xavUninitReadP(rslots, rbpOff, width))) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": read [", xavRegName(base), "+", alStr(disp), "] of a frame slot never written or left unscanned across a GC call"))
		} else {
			wOk, flW, r12cW, r12bW, wErr := xavCheckRegWrites(ins, wmask, rsp, framed, rbpSaved, flags, r12c, r12b, fnName, idx)
			if (wOk == nil) {
				return alValues(nil, st, wErr)
			} else {
				gcl1 := (gcl & ((wmask ^ 65535) & 65535))
				xcl1 := (xcl & ((xwmask ^ 65535) & 65535))
				if (op == 18) {
					r := nth(1, ins)
					nrsp := alWrap((rsp - 8))
					poff := alWrap((nrsp + 8))
					if ((r == 5) && (alTruthy(framed) || (!(rsp == 0)) || alTruthy(rbpSaved))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical push rbp (must occur unframed at rsp_delta=0)"))
					} else if (alTruthy(framed) && (!alTruthy(proDone)) && (rsp == -8)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": framed prologue must initialize [rbp-8] nslots via push-i"))
					} else if (alTruthy(framed) &&
						(!alTruthy(proDone)) &&
						(!(((r == 3) && (rsp == -16)) ||
							((r == 14) && (rsp == -24) && alTruthy(xavFlagP(flW, 8))) ||
							((r == 15) && (rsp == -32) && alTruthy(xavFlagP(flW, 8)) && alTruthy(xavFlagP(flW, 16)))))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical push inside incomplete framed prologue (rsp_delta=", alStr(rsp), ")"))
					} else if (alTruthy(framed) && alTruthy(proDone) && (poff > -40)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": push overwrites protected frame slot [rbp-32..+inf) (poff=", alStr(poff), ")"))
					} else {
						nfl := func() any {
							if ((r == 5) && (!alTruthy(framed)) && (rsp == 0) && (!alTruthy(rbpSaved))) {
								return xavFlagSet(flW, 4)
							} else if (alTruthy(framed) && (!alTruthy(proDone)) && (r == 3) && (rsp == -16)) {
								return xavFlagSet(flW, 8)
							} else if (alTruthy(framed) &&
								(!alTruthy(proDone)) &&
								(r == 14) &&
								(rsp == -24) &&
								alTruthy(xavFlagP(flW, 8))) {
								return xavFlagSet(flW, 16)
							} else if (alTruthy(framed) &&
								(!alTruthy(proDone)) &&
								(r == 15) &&
								(rsp == -32) &&
								alTruthy(xavFlagP(flW, 8)) &&
								alTruthy(xavFlagP(flW, 16))) {
								return xavFlagSet(xavFlagSet(flW, 32), 2)
							} else {
								return flW
							}
						}()
						nrslots := func() any {
							if (alTruthy(framed) && (poff <= -40)) {
								rk := xavVkGet(vk, r)
								if ((r == 10) && alTruthy(xavFlagP(flW, 2048))) {
									return alPut(rslots, poff, alSym("alloc"))
								} else if ((rk == 2) || (rk == 0)) {
									return alPut(rslots, poff, true)
								} else if alTruthy(xavNfxP(nfx, r)) {
									return alPut(rslots, poff, alSym("nfx"))
								} else {
									if alHas(rslots, poff) {
										return alDel(rslots, poff)
									} else {
										return rslots
									}
								}
							} else {
								return rslots
							}
						}()
						return alValues(true, xavMkSt(nrsp, nslots, nfl, r12cW, r12bW, vk, nrslots, gcl1, xcl1, nfx), nil)
					}
				} else if (op == 20) {
					imm := nth(1, ins)
					nrsp := alWrap((rsp - 8))
					poff := alWrap((nrsp + 8))
					if (alTruthy(framed) && (!alTruthy(proDone)) && (rsp == -8)) {
						if (imm < 0) {
							return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": negative prologue nslots ", alStr(imm)))
						} else {
							nfl := func() any { if (imm == 0) { return xavFlagSet(flW, 512) }; return flW }()
							return alValues(true, xavMkSt(nrsp, imm, xavHiSet(nfl, imm), r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
						}
					} else if (alTruthy(framed) && (!alTruthy(proDone))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical push-i inside incomplete framed prologue (rsp_delta=", alStr(rsp), ")"))
					} else if (alTruthy(framed) && alTruthy(proDone) && (poff > -40)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": push-i overwrites protected frame slot [rbp-32..+inf) (poff=", alStr(poff), ")"))
					} else {
						nrslots := func() any {
							if (alTruthy(framed) && (poff <= -40)) {
								if alEqual(imm, 7) {
									return alPut(rslots, poff, alSym("nfx"))
								} else if alEqual(alMod(imm, 8), 0) {
									if alHas(rslots, poff) {
										return alDel(rslots, poff)
									} else {
										return rslots
									}
								} else {
									return alPut(rslots, poff, true)
								}
							} else {
								return rslots
							}
						}()
						return alValues(true, xavMkSt(nrsp, nslots, flW, r12cW, r12bW, vk, nrslots, gcl1, xcl1, nfx), nil)
					}
				} else if (op == 19) {
					r := nth(1, ins)
					nrsp := alWrap((rsp + 8))
					if (r == 4) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden pop into rsp"))
					} else if (nrsp > 0) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": pop underflow (rsp_delta > 0)"))
					} else if ((r == 5) && ((!alTruthy(rbpSaved)) || (!(rsp == -8)))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical pop rbp"))
					} else if (alTruthy(framed) && (nrsp > -40)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": pop rises into protected frame [rbp-32..+inf)"))
					} else if (alTruthy(rbpSaved) && (!(r == 5)) && (nrsp > -8)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": pop rises above saved rbp slot"))
					} else {
						poff := alWrap((rsp + 8))
						rtag := func() any { if (alTruthy(framed) && (poff <= -40)) { return alGet(rslots, poff) }; return nil }()
						nfl0 := func() any { if (r == 5) { return xavFlagClr(flW, 63) }; return flW }()
						nfl := func() any { if ((r == 10) && alEq(rtag, alSym("alloc"))) { return xavFlagSet(nfl0, 2048) }; return nfl0 }()
						popVk := func() any {
							if alEq(rtag, alSym("nfx")) {
								return 1
							} else if alEq(rtag, alSym("uninit")) {
								return 3
							} else if (!(rtag == nil)) {
								return 2
							} else {
								return 3
							}
						}()
						nnfx := xavNfxPut(nfx, r, alEq(rtag, alSym("nfx")))
						nrslots := func() any { if (alTruthy(framed) && alHas(rslots, poff)) { return alDel(rslots, poff) }; return rslots }()
						nvk := xavVkSet(vk, r, popVk)
						return alValues(true, xavMkSt(nrsp, nslots, nfl, r12cW, r12bW, nvk, nrslots, gcl1, xcl1, nnfx), nil)
					}
				} else if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) {
					return alValues(true, xavMkSt(rsp, nslots, xavFlagSet(flW, 1), r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
				} else if ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) {
					if (!(alTruthy(framed) && alTruthy(rbpSaved))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": illegal mov rsp, rbp (requires framed & rbp-saved)"))
					} else {
						nfl := xavFlagClr(flW, 59)
						return alValues(true, xavMkSt(-8, nslots, nfl, r12cW, r12bW, vk, map[any]any{}, gcl1, xcl1, nfx), nil)
					}
				} else if ((op == 12) && (nth(1, ins) == 4)) {
					k := nth(2, ins)
					if (alTruthy(framed) && (!alTruthy(proDone))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": sub rsp inside incomplete framed prologue (rsp_delta=", alStr(rsp), ")"))
					} else if ((k < 0) || (!((k & 7) == 0))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": invalid sub rsp, ", alStr(k)))
					} else {
						nrsp := alWrap((rsp - k))
						nrslots0 := func() any { if (alTruthy(framed) && (nslots > 3)) { return xavTaintGcRange(alWrap((nrsp + 8)), alWrap((rsp + 8)), gcLo, rslots) }; return rslots }()
						nrslots := func() any { if alTruthy(framed) { return xavUninitBelowWindow(alWrap((nrsp + 8)), alWrap((rsp + 8)), nslots, nrslots0, nil) }; return nrslots0 }()
						return alValues(true, xavMkSt(nrsp, nslots, flW, r12cW, r12bW, vk, nrslots, gcl1, xcl1, nfx), nil)
					}
				} else if ((op == 11) && (nth(1, ins) == 4)) {
					k := nth(2, ins)
					nrsp := alWrap((rsp + k))
					if ((k < 0) ||
						(!((k & 7) == 0)) ||
						(nrsp > 0) ||
						(alTruthy(framed) && (nrsp > -40)) ||
						(alTruthy(rbpSaved) && (nrsp > -8))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": invalid add rsp, ", alStr(k)))
					} else {
						return alValues(true, xavMkSt(nrsp, nslots, flW, r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
					}
				} else if ((op == 9) || (op == 59)) {
					tgt := func() any { if (op == 9) { return nth(1, ins) }; return nil }()
					if ((rsp > 0) || (!((rsp & 7) == 0))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unaligned/positive rsp_delta=", alStr(rsp), " at call"))
					} else if ((!(tgt == nil)) && alTruthy(xavTrapLabelP(tgt))) {
						return alValues(true, st, nil)
					} else if ((alTruthy(framed) || alTruthy(rbpSaved)) && (!alTruthy(proDone))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": call inside incomplete/torn-down frame prologue"))
					} else {
						isF64abiTgt := alAnd((!(tgt == nil)), func() any { return xavStrEndsWithP(tgt, "$f64") })
						isGcCall := ((!alTruthy(isF64abiTgt)) && ((tgt == nil) || (!(alHas(strictNoalloc, tgt)))))
						if (alTruthy(isGcCall) && (!alTruthy(framed))) {
							return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC-capable call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }(), " inside unframed function"))
						} else if (alTruthy(isGcCall) &&
							alTruthy(framed) &&
							(nslots > 0) &&
							((nslots < 3) || (rsp > alWrap((-8 * alWrap((nslots + 2))))))) {
							return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": frame nslots=", alStr(nslots), " exceeds allocated stack rsp_delta=", alStr(rsp), " at GC call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }()))
						} else if (alTruthy(isGcCall) &&
							alTruthy(framed) &&
							(nslots > 0) &&
							alTruthy(xavRslotsBadP(rslots, framed, nslots, nhi))) {
							return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": raw/uninit value live in GC-root slot at GC call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }()))
						} else if (alTruthy(isGcCall) &&
							alTruthy(framed) &&
							(nslots > 0) &&
							((xavVkGet(vk, 3) == 2) || (xavVkGet(vk, 14) == 2) || (xavVkGet(vk, 15) == 2))) {
							return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": raw unboxed value live in callee-saved GC root at GC call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }()))
						} else {
							gset, gclr, xset, xclr := xavCallClobberMasks(tgt, rtTbls, fnMvMin)
							ngcl := ((gcl1 | gset) & ((gclr ^ 65535) & 65535))
							nxcl := ((xcl1 | xset) & ((xclr ^ 65535) & 65535))
							nfl0 := xavFlagClr(flW, 7168)
							nfl := func() any { if alEqual(tgt, "rt_alloc") { return xavFlagSet(nfl0, 4096) }; return nfl0 }()
							retVk := func() any { if (alTruthy(isF64abiTgt) || alTruthy(xavRtI64UnboxP(tgt)) || alEqual(tgt, "rt_alloc")) { return 2 }; return 1 }()
							vk1 := xavVkSet(vk, 0, retVk)
							isUserCall := ((!alTruthy(isF64abiTgt)) &&
								((tgt == nil) ||
									alEqual(tgt, "rt_call_clo") ||
									alEqual(tgt, "rt_b_apply") ||
									(!(alTruthy(xavStrStartsWithP(tgt, "rt_"))))))
							vk2 := func() any { if alTruthy(isUserCall) { return xavVkSet(xavVkSet(xavVkSet(vk1, 2, 1), 1, 1), 8, 1) }; return vk1 }()
							nr12c := func() any { if alTruthy(isGcCall) { return 4096 }; return ((r12cW & 53256) | 4096) }()
							nr12b := func() any { if alTruthy(isGcCall) { return 0 }; return (r12bW & 53256) }()
							nrslots0 := func() any { if alTruthy(isGcCall) { return xavRslotsClearAlloc(rslots) }; return rslots }()
							nrslots := func() any { if (alTruthy(isGcCall) && alTruthy(framed) && (nslots >= 3)) { return xavUninitBelowWindow(alWrap((rsp + 8)), -32, nslots, nrslots0, true) }; return nrslots0 }()
							nnfx0 := (nfx & ((gset ^ 65535) & 65535))
							nnfx := xavNfxPut(nnfx0, 0, xavRtNonfxRetP(tgt))
							return alValues(true, xavMkSt(rsp, nslots, nfl, nr12c, nr12b, vk2, nrslots, ngcl, nxcl, nnfx), nil)
						}
					}
				} else if (op == 21) {
					if (!(rsp == 0)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ret with non-zero rsp_delta=", alStr(rsp)))
					} else if alTruthy(xavFlagP(flW, 4)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ret with saved rbp not popped"))
					} else if (!((flW & 448) == 0)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ret with dirty callee-saved reg not restored"))
					} else if (alTruthy(xavStrEndsWithP(fnName, "$f64")) && (!((xcl1 & 1) == 0))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ret from $f64 with clobbered xmm0"))
					} else if ((!(alTruthy(xavStrEndsWithP(fnName, "$f64")))) && (!((gcl1 & 1) == 0))) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": ret with clobbered rax"))
					} else {
						return alValues(true, xavMkSt(rsp, nslots, flW, r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
					}
				} else if ((op == 7) || (op == 8)) {
					tgt := nth(1, ins)
					if (alHas(l2b, xavLblKey(tgt)) || alTruthy(xavTrapLabelP(tgt))) {
						return alValues(true, xavMkSt(rsp, nslots, flW, r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
					} else if (!(rsp == 0)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": tail jmp to ", alStr(tgt), " with non-zero rsp_delta=", alStr(rsp)))
					} else if alTruthy(xavFlagP(flW, 4)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": tail jmp to ", alStr(tgt), " with saved rbp not popped"))
					} else if (!((flW & 448) == 0)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": tail jmp to ", alStr(tgt), " with dirty callee-saved reg not restored"))
					} else {
						return alValues(true, xavMkSt(rsp, nslots, flW, r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
					}
				} else if (op == 60) {
					if alTruthy(isJtblLast) {
						return alValues(true, xavMkSt(rsp, nslots, flW, r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
					} else if (!(rsp == 0)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": indirect tail jmp-r with non-zero rsp_delta=", alStr(rsp)))
					} else if alTruthy(xavFlagP(flW, 4)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": indirect tail jmp-r with saved rbp not popped"))
					} else if (!((flW & 448) == 0)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": indirect tail jmp-r with dirty callee-saved reg not restored"))
					} else {
						return alValues(true, xavMkSt(rsp, nslots, flW, r12cW, r12bW, vk, rslots, gcl1, xcl1, nfx), nil)
					}
				} else {
					if (!((wmask & 16) == 0)) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unauthorized write to stack pointer rsp"))
					} else {
						nvk, nrslots, nnfx := xavUpdateVkind(
	ins,
	prevIns,
	prevVk,
	prevNfx,
	rsp,
	framed,
	nhi,
	vk,
	rslots,
	xavFlagP(flW, 2048),
	nfx,
	codeLbls,
)
						return alValues(true, xavMkSt(rsp, nslots, flW, r12cW, r12bW, nvk, nrslots, gcl1, xcl1, nnfx), nil)
					}
				}
			}
		}
	}
}

// Execute all instructions in block b from start..end-1, collecting any catch-handler edges from lea-rip (15)
// Returns (values ok-p out-st catch-edges err-msg)
func xavExecBlockLoop(idx int64, end int64, imap XaiInstVec, st []any, fnName string, isJtbl bool, l2b XaiStrIntMap, rtTbls []any, fnMvMin XaiStrIntMap, codeLbls XaiStrSet, catchEdges XaiEdgeList, prevIns any, prevVk int64, prevNfx int64) (any, any, any, any) {
	if (idx >= end) {
		return true, st, catchEdges, nil
	} else {
		ins := alAt(imap, idx)
		isLast := (idx == alWrap((end - 1)))
		curVk := nth(5, st)
		curNfx := nth(9, st)
		ok, nst, err := xavStepInst(
	ins,
	prevIns,
	prevVk,
	prevNfx,
	st,
	fnName,
	idx,
	alAnd(isLast, func() any { return isJtbl }),
	l2b,
	rtTbls,
	fnMvMin,
	codeLbls,
)
		if (ok == nil) {
			return nil, st, catchEdges, err
		} else {
			ce2 := func() any {
				if ((alHead(ins) == 15) && alHas(l2b, xavLblKey(nth(2, ins)))) {
					hblk := alGet(l2b, xavLblKey(nth(2, ins)))
					hst := xavMkSt(
						nth(0, nst),
						nth(1, nst),
						xavFlagClr(nth(2, nst), 1024),
						4096,
						0,
						xavVkSet(nth(5, nst), 0, 1),
						nth(6, nst),
						4038,
						65535,
						(nth(9, nst) & 53256),
					)
					return alCons(alCons(hblk, hst), catchEdges)
				} else {
					return catchEdges
				}
			}()
			return xavExecBlockLoop(
				alWrap((idx + 1)),
				end,
				imap,
				nst,
				fnName,
				isJtbl,
				l2b,
				rtTbls,
				fnMvMin,
				codeLbls,
				ce2,
				ins,
				curVk,
				curNfx,
			)
		}
	}
}

// Propagate state into a list of (blk . st) targets
// Returns (values ok-p new-in-states new-wl err-msg)
func xavPropagateEdges(edges XaiEdgeList, inStates XaiStateMap, wl XaiIntList, fnName string) (any, any, any, any) {
	if (edges == nil) {
		return true, inStates, wl, nil
	} else {
		e := alHead(edges)
		tgt := alHead(e)
		st := alTail(e)
		if (!(alHas(inStates, tgt))) {
			return xavPropagateEdges(alTail(edges), alPut(inStates, tgt, st), alCons(tgt, wl), fnName)
		} else {
			prev := alGet(inStates, tgt)
			ok, merged := xavStateMerge(prev, st, fnName, tgt)
			if (ok == nil) {
				return nil, inStates, wl, merged
			} else if alTruthy(xavStateEqP(prev, merged)) {
				return xavPropagateEdges(alTail(edges), inStates, wl, fnName)
			} else {
				return xavPropagateEdges(alTail(edges), alPut(inStates, tgt, merged), alCons(tgt, wl), fnName)
			}
		}
	}
}

// Return a conservative 16-bit superset of all GPRs written by `ins`, failing closed (65535) on calls or unknown ops.
func xavGprWriteSuperset(ins []any) int64 {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 9, 59:
		return 65535
	case 18, 20:
		return 16
	case 19:
		return (xavBit(nth(1, ins)) | 16)
	case 0, 3, 5, 6, 7, 8, 10, 13, 17, 21, 22, 28, 39, 41, 43, 45, 46, 47, 48, 49, 50, 51, 60, 71, 75, 79, 81, 82, 83, 85, 86, 87, 88, 89, 90, 91, 92, 94, 95, 96, 97, 98, 99, 100, 101, 102, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 133, 134, 136, 142, 144, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162:
		return 0
	default:
		_r, wm, _xr, _xw := xavAmirRwMasks(ins)
		if (wm == 0) {
			return 65535
		} else {
			return wm
		}
	}
}

// Assign fresh distinct value IDs to every GPR bit set in `wmask`, returning `(values new-vids new-nid)`.
func xavVidKillMask(vids XaiIntIntMap, wmask int64, r int64, nid int64) any {
	if (r >= 16) {
		return alValues(vids, nid)
	} else if (!((wmask & xavBit(r)) == 0)) {
		return xavVidKillMask(alPut(vids, r, nid), wmask, alWrap((r + 1)), alWrap((nid + 1)))
	} else {
		return xavVidKillMask(vids, wmask, alWrap((r + 1)), nid)
	}
}

// Forward-simulate intra-block register copy equivalence over `[idx, limit)` where equal IDs guarantee bit-identical 64-bit GPR contents.
func xavVidSimLoop(imap XaiInstVec, idx int64, limit int64, vids XaiIntIntMap, nid int64) XaiIntIntMap {
	if (idx >= limit) {
		return vids
	} else {
		ins := alAt(imap, idx)
		op := alHead(ins)
		if (op == 1) {
			d := nth(1, ins)
			s := nth(2, ins)
			return xavVidSimLoop(imap, alWrap((idx + 1)), limit, alPut(vids, d, alMapGetOr(vids, s, s)), nid)
		} else {
			wm := xavGprWriteSuperset(ins)
			if (wm == 0) {
				return xavVidSimLoop(imap, alWrap((idx + 1)), limit, vids, nid)
			} else if (wm == 65535) {
				return xavVidSimLoop(imap, alWrap((idx + 1)), limit, map[any]any{}, 16)
			} else {
				v2, nid2 := xavVidKillMask(vids, wm, 0, nid)
				return xavVidSimLoop(imap, alWrap((idx + 1)), limit, v2, nid2)
			}
		}
	}
}

// Collect the 16-bit mask of all GPRs whose simulated value ID equals `v1` or `v2`.
func xavVidMatchMaskLoop(vids XaiIntIntMap, v1 int64, v2 int64, r int64, acc int64) int64 {
	if (r >= 16) {
		return acc
	} else {
		vr := alMapGetOr(vids, r, r)
		return xavVidMatchMaskLoop(
			vids,
			v1,
			v2,
			alWrap((r + 1)),
			func() any { if ((vr == v1) || (vr == v2)) { return (acc | xavBit(r)) }; return acc }(),
		)
	}
}

// Identify a fixnum tag-guard exit on basic block `[s, e)` proving `(reg & 7) == 0` along a single outgoing edge.
// Handles `(5|6 "ne"|"e" tgt)` preceded by `[or tr r2] (13 tr 7)` or `[or tmp r2] (31 tmp 7) (28 tmp tmp | 10 tmp 0)`.
// Returns `(values fx-blk fx-mask)` where `fx-blk` is the ZF=1 successor block ID (`-1` if none).
func xavFxGuardEdge(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64) (any, any) {
	i0 := alWrap((e - 1))
	if (i0 < alWrap((s + 1))) {
		return -1, 0
	} else {
		ins0 := alAt(imap, i0)
		op0 := alHead(ins0)
		fxBlk := func() any {
			if (!((op0 == 5) || (op0 == 6))) {
				return -1
			} else {
				cc := nth(1, ins0)
				tgt := nth(2, ins0)
				if alEqual(cc, "ne") {
					if (alTruthy(xavTrapLabelP(tgt)) ||
						alTruthy(func() any {
							tk := xavLblKey(tgt)
							return (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk)))
						}())) {
						return fallBlk
					} else {
						return -1
					}
				} else if alEqual(cc, "e") {
					tk := xavLblKey(tgt)
					if (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk))) {
						return alGet(l2b, tk)
					} else {
						return -1
					}
				} else {
					return -1
				}
			}
		}()
		if (fxBlk < 0) {
			return -1, 0
		} else {
			ins1 := alAt(imap, alWrap((i0 - 1)))
			if ((alHead(ins1) == 13) && (nth(2, ins1) == 7)) {
				tr := nth(1, ins1)
				if ((alWrap((i0 - 2)) >= s) &&
					alTruthy(func() any {
						ins2 := alAt(imap, alWrap((i0 - 2)))
						return ((alHead(ins2) == 25) && (nth(1, ins2) == tr))
					}())) {
					ins2 := alAt(imap, alWrap((i0 - 2)))
					r2 := nth(2, ins2)
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 2)), map[any]any{}, 16)
					v1 := alMapGetOr(vids, tr, tr)
					v2 := alMapGetOr(vids, r2, r2)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v2, 0, 0)
				} else {
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 1)), map[any]any{}, 16)
					v1 := alMapGetOr(vids, tr, tr)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v1, 0, 0)
				}
			} else if ((i0 >= alWrap((s + 2))) &&
				(((alHead(ins1) == 28) && (nth(1, ins1) == nth(2, ins1))) ||
					((alHead(ins1) == 10) && (nth(2, ins1) == 0))) &&
				alTruthy(func() any {
					ins2 := alAt(imap, alWrap((i0 - 2)))
					return ((alHead(ins2) == 31) && (nth(1, ins2) == nth(1, ins1)) && (nth(2, ins2) == 7))
				}())) {
				tmp := nth(1, alAt(imap, alWrap((i0 - 2))))
				if ((alWrap((i0 - 3)) >= s) &&
					alTruthy(func() any {
						ins3 := alAt(imap, alWrap((i0 - 3)))
						return ((alHead(ins3) == 25) && (nth(1, ins3) == tmp))
					}())) {
					ins3 := alAt(imap, alWrap((i0 - 3)))
					r2 := nth(2, ins3)
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 3)), map[any]any{}, 16)
					v1 := alMapGetOr(vids, tmp, tmp)
					v2 := alMapGetOr(vids, r2, r2)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v2, 0, 0)
				} else {
					vids := xavVidSimLoop(imap, s, alWrap((i0 - 2)), map[any]any{}, 16)
					v1 := alMapGetOr(vids, tmp, tmp)
					return fxBlk, xavVidMatchMaskLoop(vids, v1, v1, 0, 0)
				}
			} else {
				return -1, 0
			}
		}
	}
}

// Pair CFG successors with the outgoing state, clearing proven-fixnum `nfx` bits along the ZF=1 edge (`fx-blk`).
func xavPairSuccsFx(succs XaiIntList, st []any, fxBlk int64, fxClr int64, acc XaiEdgeList) XaiEdgeList {
	if (succs == nil) {
		return acc
	} else {
		sb := alHead(succs)
		est := func() any {
			if ((!(fxClr == 0)) && (sb == fxBlk)) {
				return xavMkSt(
					nth(0, st),
					nth(1, st),
					nth(2, st),
					nth(3, st),
					nth(4, st),
					nth(5, st),
					nth(6, st),
					nth(7, st),
					nth(8, st),
					(nth(9, st) & ((fxClr ^ 65535) & 65535)),
				)
			} else {
				return st
			}
		}()
		return xavPairSuccsFx(alTail(succs), st, fxBlk, fxClr, alCons(alCons(sb, est), acc))
	}
}

// Worklist fixed-point loop over CFG blocks
// Returns (values ok-p in-states fn-is-noalloc err-msg)
func xavCfgWorklist(wl XaiIntList, inStates XaiStateMap, nb int64, bmap XaiIntListMap, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string, rtTbls []any, fnMvMin XaiStrIntMap, codeLbls XaiStrSet, fnNoalloc bool) (any, any, any, any) {
	if (wl == nil) {
		return true, inStates, fnNoalloc, nil
	} else {
		b := alHead(wl)
		rem := alTail(wl)
		st0 := alGet(inStates, b)
		br := alGet(bmap, b)
		s := nth(0, br)
		e := nth(1, br)
		succs, isJtbl, fallErr := xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName)
		if (!(fallErr == nil)) {
			return nil, inStates, fnNoalloc, fallErr
		} else {
			ok, outSt, catchEdges, err := xavExecBlockLoop(
	s,
	e,
	imap,
	st0,
	fnName,
	isJtbl,
	l2b,
	rtTbls,
	fnMvMin,
	codeLbls,
	nil,
	nil,
	nth(5, st0),
	nth(9, st0),
)
			if (ok == nil) {
				return nil, inStates, fnNoalloc, err
			} else {
				na2 := alOr(fnNoalloc, func() any { return xavFlagP(nth(2, outSt), 512) })
				fxBlk, fxClr := xavFxGuardEdge(imap, s, e, l2b, alWrap((b + 1)))
				allEdges := xavPairSuccsFx(succs, outSt, fxBlk, fxClr, catchEdges)
				pok, in2, wl2, perr := xavPropagateEdges(allEdges, inStates, rem, fnName)
				if (pok == nil) {
					return nil, in2, na2, perr
				} else {
					return xavCfgWorklist(wl2, in2, nb, bmap, imap, llist, l2b, fnName, rtTbls, fnMvMin, codeLbls, na2)
				}
			}
		}
	}
}

// Extract function metadata for Analysis 4c (noalloc call-graph soundness):
// is-noalloc is derived DIRECTLY from CFG state (fn-noalloc), never pattern-matched!
// Returns (list is-noalloc is-framed has-inline-alloc has-indirect callees)
func xavScanFnSummaryLoop(idx int64, n int64, imap XaiInstVec, l2b XaiStrIntMap, bstarts XaiIntSet, isNoalloc bool, isFramed bool, hasAlloc bool, hasInd bool, callees XaiStrList) []any {
	if (idx >= n) {
		return []any{isNoalloc, isFramed, hasAlloc, hasInd, callees}
	} else {
		ins := alAt(imap, idx)
		op := alHead(ins)
		prev := func() any { if ((idx > 0) && (!(alHas(bstarts, idx)))) { return alAt(imap, alWrap((idx - 1))) }; return nil }()
		prev2 := func() any { if ((idx >= 2) && (!(alHas(bstarts, idx))) && (!(alHas(bstarts, alWrap((idx - 1)))))) { return alAt(imap, alWrap((idx - 2))) }; return nil }()
		tgDirectTgt := func() any {
			if ((op == 7) &&
				alEqual(nth(1, ins), "rt_tail_guard") &&
				(!(prev == nil)) &&
				(alHead(prev) == 4) &&
				(nth(1, prev) == 0) &&
				(!(prev2 == nil)) &&
				(alHead(prev2) == 15) &&
				(nth(1, prev2) == 11) &&
				stringp(nth(2, prev2))) {
				return nth(2, prev2)
			} else {
				return nil
			}
		}()
		tgIndirectP := ((op == 7) && alEqual(nth(1, ins), "rt_tail_guard") && (tgDirectTgt == nil))
		fr2 := func() any { if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) { return true }; return isFramed }()
		alloc2 := func() any {
			if ((((op == 11) || (op == 12) || (op == 1) || (op == 14)) && (nth(1, ins) == 12)) ||
				((op == 9) && alEqual(nth(1, ins), "rt_alloc"))) {
				return true
			} else {
				return hasAlloc
			}
		}()
		ind2 := func() any {
			if (op == 59) {
				return true
			} else if alTruthy(tgIndirectP) {
				return true
			} else if (op == 60) {
				if (xavJtblLabelAt(imap, 0, idx, nth(1, ins)) == nil) {
					return true
				} else {
					return hasInd
				}
			} else {
				return hasInd
			}
		}()
		isVref0 := ((!(prev == nil)) && (alHead(prev) == 4) && (nth(1, prev) == 6) && alEqual(nth(2, prev), 0))
		cal2 := func() any {
			if (op == 9) {
				tgt0 := nth(1, ins)
				tgt := func() any { if (alEqual(tgt0, "rt_b_vec_ref") && alTruthy(isVref0)) { return "rt_b_vec_ref_idx0" }; return tgt0 }()
				if alTruthy(xavTrapLabelP(tgt)) {
					return callees
				} else {
					return alCons(tgt, callees)
				}
			} else if alTruthy(tgIndirectP) {
				return callees
			} else if (!(tgDirectTgt == nil)) {
				if (alHas(l2b, xavLblKey(tgDirectTgt)) || alTruthy(xavTrapLabelP(tgDirectTgt))) {
					return callees
				} else {
					return alCons(tgDirectTgt, callees)
				}
			} else if ((op == 7) || (op == 8)) {
				tgt0 := nth(1, ins)
				tgt := func() any { if (alEqual(tgt0, "rt_b_vec_ref") && alTruthy(isVref0)) { return "rt_b_vec_ref_idx0" }; return tgt0 }()
				if (alHas(l2b, xavLblKey(tgt)) || alTruthy(xavTrapLabelP(tgt))) {
					return callees
				} else {
					return alCons(tgt, callees)
				}
			} else {
				return callees
			}
		}()
		return xavScanFnSummaryLoop(
			alWrap((idx + 1)),
			n,
			imap,
			l2b,
			bstarts,
			isNoalloc,
			fr2,
			alloc2,
			ind2,
			cal2,
		)
	}
}

// Run Analysis 1 on every instruction of a function
func xavCheckFnBoundsLoop(idx int64, n int64, imap XaiInstVec, fnName string, l2i XaiStrIntMap, fnEntries XaiStrSet) any {
	if (idx >= n) {
		return nil
	} else {
		err := xavCheckInstBounds(alAt(imap, idx), fnName, idx, l2i, fnEntries)
		if (!(err == nil)) {
			return err
		} else {
			return xavCheckFnBoundsLoop(alWrap((idx + 1)), n, imap, fnName, l2i, fnEntries)
		}
	}
}

// Verify a single function (Analyses 1, 2, 3, 4a/4b, 5) and return summary for 4c
// Returns (values ok-p summary-or-err inst-count)
func xavVerifyFn(fnName string, insts []any, fnEntries XaiStrSet, rtTbls []any, fnMvMin XaiStrIntMap, codeLbls XaiStrSet) (any, any, any) {
	idxed := xavIndexFn(insts)
	n := nth(0, idxed)
	imap := nth(1, idxed)
	l2i := nth(2, idxed)
	llist := nth(3, idxed)
	bstarts := nth(4, idxed)
	bErr := xavCheckFnBoundsLoop(0, n, imap, fnName, l2i, fnEntries)
	if (!(bErr == nil)) {
		return nil, bErr, n
	} else {
		aliasTgt := xavAliasTargetLoop(insts, l2i, fnEntries, nil)
		if (!(aliasTgt == nil)) {
			return true, []any{nil, nil, nil, nil, []any{aliasTgt}}, n
		} else {
			bres := xavBuildBlocksLoop(0, n, bstarts, 0, 0, map[any]any{}, map[any]any{})
			nb := nth(0, bres)
			bmap := nth(1, bres)
			i2b := nth(2, bres)
			l2b := xavMapLblsToBlks(mapKeys(l2i), l2i, i2b, map[any]any{})
			est := xavEntryState()
			uKey := xavLblKey(alCat(fnName, "$u"))
			uBlk := alMapGetOr(l2b, uKey, -1)
			in0 := alPut(map[any]any{}, 0, est)
			in1 := func() any { if (uBlk > 0) { return alPut(in0, uBlk, est) }; return in0 }()
			wl0 := func() any { if (uBlk > 0) { return []any{0, uBlk} }; return []any{0} }()
			ok, _inFinal, fnNoalloc, err := xavCfgWorklist(wl0, in1, nb, bmap, imap, llist, l2b, fnName, rtTbls, fnMvMin, codeLbls, nil)
			if (ok == nil) {
				return nil, err, n
			} else {
				summ := xavScanFnSummaryLoop(0, n, imap, l2b, bstarts, fnNoalloc, nil, nil, nil, nil)
				return true, summ, n
			}
		}
	}
}

// BFS from a noalloc root function checking that no reachable callee allocates
// (sound rule: ONLY allow strictly non-allocating rt_* or provably idx==0 rt_b_vec_ref_idx0!)
func xavNoallocBfs(root string, wl XaiStrList, vis XaiStrSet, summaries map[string][]any, strictNoalloc XaiStrSet) any {
	if (wl == nil) {
		return nil
	} else {
		cur := alHead(wl)
		rem := alTail(wl)
		if alHas(vis, cur) {
			return xavNoallocBfs(root, rem, vis, summaries, strictNoalloc)
		} else {
			vis2 := alPut(vis, cur, true)
			if alTruthy(xavTrapLabelP(cur)) {
				return xavNoallocBfs(root, rem, vis2, summaries, strictNoalloc)
			} else if (stringp(cur) && alTruthy(xavStrStartsWithP(cur, "rt_"))) {
				if (alHas(strictNoalloc, cur) || alEqual(cur, "rt_b_vec_ref_idx0")) {
					return xavNoallocBfs(root, rem, vis2, summaries, strictNoalloc)
				} else {
					return alCat(root, ": noalloc function transitively calls allocating runtime helper ", cur)
				}
			} else {
				fnk := xavNormCalleeFn(cur)
				summ := alGet(summaries, fnk)
				if (summ == nil) {
					return alCat(root, ": noalloc function calls unknown/external symbol ", cur)
				} else {
					hasAlloc := nth(2, summ)
					hasInd := nth(3, summ)
					callees := nth(4, summ)
					if alTruthy(hasAlloc) {
						return alCat(root, ": noalloc function transitively performs inline allocation in ", fnk)
					} else if alTruthy(hasInd) {
						return alCat(root, ": noalloc function transitively makes indirect call in ", fnk)
					} else {
						return xavNoallocBfs(root, xavRevAppend(callees, rem), vis2, summaries, strictNoalloc)
					}
				}
			}
		}
	}
}

// Analysis 4c driver: verify every noalloc and $f64-ABI function never transitively allocates.
func xavCheckAllNoallocLoop(fnNames XaiStrList, summaries map[string][]any, strictNoalloc XaiStrSet) any {
	if (fnNames == nil) {
		return nil
	} else {
		fn := alHead(fnNames)
		summ := alGet(summaries, fn)
		if ((!(summ == nil)) && (alTruthy(nth(0, summ)) || alTruthy(xavStrEndsWithP(fn, "$f64")))) {
			err := xavNoallocBfs(fn, []any{fn}, map[any]any{}, summaries, strictNoalloc)
			if (!(err == nil)) {
				return err
			} else {
				return xavCheckAllNoallocLoop(alTail(fnNames), summaries, strictNoalloc)
			}
		} else {
			return xavCheckAllNoallocLoop(alTail(fnNames), summaries, strictNoalloc)
		}
	}
}

// Run intraprocedural Analyses 1..5 over every function in a module and accumulate call-graph summaries.
func xavVerifyFnListLoop(fns []any, fnEntries XaiStrSet, rtTbls []any, fnMvMin XaiStrIntMap, codeLbls XaiStrSet, summaries map[string][]any, fnNames XaiStrList, totInsts int64) (any, any, any, any, any) {
	if (fns == nil) {
		return true, summaries, reverse(fnNames), totInsts, nil
	} else {
		ent := alHead(fns)
		fname := alHead(ent)
		finsts := alTail(ent)
		ok, res, cnt := xavVerifyFn(fname, finsts, fnEntries, rtTbls, fnMvMin, codeLbls)
		if (ok == nil) {
			return nil, summaries, fnNames, totInsts, res
		} else {
			return xavVerifyFnListLoop(
				alTail(fns),
				fnEntries,
				rtTbls,
				fnMvMin,
				codeLbls,
				alPut(summaries, fname, res),
				alCons(fname, fnNames),
				alWrap((totInsts + cnt)),
			)
		}
	}
}

// Verify an already-parsed IR dump: (xa-ir-dump o2 std-insts user-insts)
// OR a raw list of instructions ((0 "xfn_...") ...)
// Returns (values ok-p msg fn-count inst-count)
// Verify parsed IR forms using pre-built runtime tables to avoid rebuilding HAMT tables on every file or negative test.
func xavVerifyIrFormsRt(forms any, rtTbls []any) (any, any, any, any) {
	if (forms == nil) {
		return nil, "empty IR input", 0, 0
	} else {
		f0 := alHead(forms)
		isDump := (pairp(f0) && symbolp(alHead(f0)) && alEqual(alStr(alHead(f0)), "xa-ir-dump"))
		stdInsts := func() any { if alTruthy(isDump) { return nth(2, f0) }; return nil }()
		usrInsts := func() any { if alTruthy(isDump) { return nth(3, f0) }; return forms }()
		stdFns := xavSplitFns(stdInsts)
		usrFns := xavSplitFns(usrInsts)
		allFns := xavAppendFast(stdFns, usrFns)
		fnEntries := xavCollectFnEntriesLoop(allFns, map[any]any{})
		codeLbls := xavCollectCodeLblsFns(allFns, map[any]any{})
		fnMvMin := xavComputeFnMvMin(allFns)
		if (allFns == nil) {
			return nil, "no functions found in IR", 0, 0
		} else {
			ok, summaries, fnNames, totInsts, err := xavVerifyFnListLoop(allFns, fnEntries, rtTbls, fnMvMin, codeLbls, map[any]any{}, nil, 0)
			if (ok == nil) {
				return nil, err, xavListLen(allFns), totInsts
			} else {
				naErr := xavCheckAllNoallocLoop(fnNames, summaries, nth(0, rtTbls))
				if (!(naErr == nil)) {
					return nil, naErr, xavListLen(allFns), totInsts
				} else {
					return true, "OK", xavListLen(allFns), totInsts
				}
			}
		}
	}
}

// Verify parsed IR forms (either (xa-ir-dump ...) or raw instruction list) with freshly built runtime tables.
func xavVerifyIrForms(forms any) any {
	return xavVerifyIrFormsRt(forms, xavMakeRtTables())
}

// Read, parse, and verify a dumped IR S-expression file using pre-built runtime tables.
// !caps: !fs-ro
func xavVerifyIrFileRt(irPath string, rtTbls []any) (any, any, any, any) {
	if (!alTruthy(xavFileExistsP(irPath))) {
		return nil, alCat("IR file not found: ", irPath), 0, 0
	} else {
		pres := xavParseSexps(readFile(irPath))
		if (alHead(pres) == nil) {
			return nil, alCat("IR parse error in ", irPath, ": ", alTail(pres)), 0, 0
		} else {
			return xavVerifyIrFormsRt(alTail(pres), rtTbls)
		}
	}
}

// Read, parse, and verify a dumped IR S-expression file.
// !caps: !fs-ro
func xavVerifyIrFile(irPath string) any {
	return xavVerifyIrFileRt(irPath, xavMakeRtTables())
}

// Dump and verify -O1 or -O2 live IR for a .aln source file using pre-built runtime tables.
// !caps: (!fs-ro !exec)
func xavVerifyLispOptRt(comp string, lispPath string, td string, tag string, o2P bool, rtTbls []any) (any, any, any, any) {
	irPath := xavPathJoin(td, alCat(tag, ".ir"))
	fnName := func() any { if alTruthy(o2P) { return "xa-dump-ir-sexp-o2-to" }; return "xa-dump-ir-sexp-to" }()
	okD, msgD := xavRunCmd(
	[]any{comp, "--call", fnName, "--aln-file-arg", lispPath, "--arg", irPath},
	alCat("dump-ir ", tag),
)
	if (okD == nil) {
		return nil, msgD, 0, 0
	} else {
		return xavVerifyIrFileRt(irPath, rtTbls)
	}
}

// Invoke the compiler to dump -O1 or -O2 IR for a .aln source file and verify the resulting dump.
// !caps: (!fs-ro !exec)
func xavVerifyLispOpt(comp string, lispPath string, td string, tag string, o2P bool) any {
	return xavVerifyLispOptRt(comp, lispPath, td, tag, o2P, xavMakeRtTables())
}

// Format a single raw IR instruction as S-expression text (tail-recursive, zero-overhead)
// Escape quotes, backslashes, and newlines when serializing IR string operands.
func xavEscStrLoop(s string, i int64, n int64, acc XaiStrList) string {
	if (i >= n) {
		return bytesConcat(alCons("\"", reverse(alCons("\"", acc))))
	} else {
		cc := alAt(s, i)
		if (cc == 34) {
			return xavEscStrLoop(s, alWrap((i + 1)), n, alCons("\\\"", acc))
		} else if (cc == 92) {
			return xavEscStrLoop(s, alWrap((i + 1)), n, alCons("\\\\", acc))
		} else if (cc == 10) {
			return xavEscStrLoop(s, alWrap((i + 1)), n, alCons("\\n", acc))
		} else {
			return xavEscStrLoop(s, alWrap((i + 1)), n, alCons(bytesByte(cc), acc))
		}
	}
}

// Format a single IR operand atom as S-expression text.
func xavFmtAtom(x any) string {
	if stringp(x) {
		return xavEscStrLoop(x, 0, alLen(x), nil)
	} else if numberp(x) {
		return alStr(x)
	} else if (x == nil) {
		return "nil"
	} else if alEq(x, true) {
		return "t"
	} else {
		return alStr(x)
	}
}

// Format one raw IR instruction list as a parenthesized S-expression line.
func xavFmtInstArgs(xs []any, acc XaiStrList) string {
	if (xs == nil) {
		return bytesConcat(alCons("(", reverse(alCons(")\n", acc))))
	} else {
		acc1 := func() any { if (acc == nil) { return acc }; return alCons(" ", acc) }()
		return xavFmtInstArgs(alTail(xs), alCons(xavFmtAtom(alHead(xs)), acc1))
	}
}

// Serialize a list of raw IR instructions into S-expression text for encoder testing.
func xavFmtIrLoop(insts []any, acc XaiStrList) string {
	if (insts == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xavFmtIrLoop(alTail(insts), alCons(xavFmtInstArgs(alHead(insts), nil), acc))
	}
}

// Exhaustive generator helpers (all 174 active opcodes in 0..176, tricky REX/ModRM/SIB/VEX edge cases!)
// Emit mov-rm, mov-mr, and lea-rm test cases across displacements for one base register.
func xavGenMovRmMrDisps(base int64, disps XaiIntList, acc []any) []any {
	if (disps == nil) {
		return acc
	} else {
		d := alHead(disps)
		__th_1 := acc
		__th_2 := alCons([]any{2, 0, base, d}, __th_1)
		__th_3 := alCons([]any{2, 15, base, d}, __th_2)
		__th_4 := alCons([]any{3, base, d, 0}, __th_3)
		__th_5 := alCons([]any{3, base, d, 15}, __th_4)
		__th_6 := alCons([]any{14, 8, base, d}, __th_5)
		return xavGenMovRmMrDisps(base, alTail(disps), __th_6)
	}
}

// Sweep mov/lea memory encodings across all tricky base registers (rsp/rbp/r12/r13) and displacements.
func xavGenMovMemBases(bases XaiIntList, disps XaiIntList, acc []any) []any {
	if (bases == nil) {
		return acc
	} else {
		return xavGenMovMemBases(alTail(bases), disps, xavGenMovRmMrDisps(alHead(bases), disps, acc))
	}
}

// Generate mov-ri encoding tests across registers and 8/32/64-bit signed/unsigned immediate classes.
func xavGenMovRiImms(regs XaiIntList, imms []any, acc []any) []any {
	if (regs == nil) {
		return acc
	} else {
		return xavGenMovRiImms(alTail(regs), imms, xavGenMovRiForReg(alHead(regs), imms, acc))
	}
}

// Emit mov-ri test instructions for one destination register over all immediate values.
func xavGenMovRiForReg(r int64, imms []any, acc []any) []any {
	if (imms == nil) {
		return acc
	} else {
		return xavGenMovRiForReg(r, alTail(imms), alCons([]any{4, r, alHead(imms)}, acc))
	}
}

// Emit conditional jump instructions (short or near) across all 14 x86-64 condition codes.
func xavGenJccAll(op int64, ccs XaiStrList, lbl string, acc []any) []any {
	if (ccs == nil) {
		return acc
	} else {
		return xavGenJccAll(op, alTail(ccs), lbl, alCons([]any{op, alHead(ccs), lbl}, acc))
	}
}

// Emit low- and high-register cmovcc instructions across all 14 condition codes.
func xavGenCmovAll(ccs XaiStrList, acc []any) []any {
	if (ccs == nil) {
		return acc
	} else {
		cc := alHead(ccs)
		__th_1 := acc
		__th_2 := alCons([]any{76, cc, 0, 3}, __th_1)
		__th_3 := alCons([]any{76, cc, 15, 8}, __th_2)
		return xavGenCmovAll(alTail(ccs), __th_3)
	}
}

// Emit 1/4/8-byte SIB indexed load and store tests for one base register across valid index registers.
func xavGenSibForBase(base int64, idxs XaiIntList, acc []any) []any {
	if (idxs == nil) {
		return acc
	} else {
		idx := alHead(idxs)
		__th_1 := acc
		__th_2 := alCons([]any{40, 0, base, idx}, __th_1)
		__th_3 := alCons([]any{40, 15, base, idx}, __th_2)
		__th_4 := alCons([]any{41, base, idx, 7}, __th_3)
		__th_5 := alCons([]any{41, base, idx, 15}, __th_4)
		__th_6 := alCons([]any{42, 0, base, idx}, __th_5)
		__th_7 := alCons([]any{42, 12, base, idx}, __th_6)
		__th_8 := alCons([]any{43, base, idx, 1}, __th_7)
		__th_9 := alCons([]any{43, base, idx, 14}, __th_8)
		__th_10 := alCons([]any{44, 0, base, idx}, __th_9)
		__th_11 := alCons([]any{44, 13, base, idx}, __th_10)
		__th_12 := alCons([]any{45, base, idx, 2}, __th_11)
		__th_13 := alCons([]any{45, base, idx, 15}, __th_12)
		return xavGenSibForBase(base, alTail(idxs), __th_13)
	}
}

// Sweep all SIB indexed load/store opcodes (40..45) across tricky bases and non-rsp indices.
func xavGenSibAll(bases XaiIntList, idxs XaiIntList, acc []any) []any {
	if (bases == nil) {
		return acc
	} else {
		return xavGenSibAll(alTail(bases), idxs, xavGenSibForBase(alHead(bases), idxs, acc))
	}
}

// Generate register-immediate ALU/shift encoder tests across opcodes, registers, and immediates.
func xavGenAluriOps(ops XaiIntList, regs XaiIntList, imms XaiIntList, acc []any) []any {
	if (ops == nil) {
		return acc
	} else {
		return xavGenAluriOps(alTail(ops), regs, imms, xavGenAluriRegs(alHead(ops), regs, imms, acc))
	}
}

// Emit register-immediate tests for one ALU opcode across a list of target registers.
func xavGenAluriRegs(op int64, regs XaiIntList, imms XaiIntList, acc []any) []any {
	if (regs == nil) {
		return acc
	} else {
		return xavGenAluriRegs(op, alTail(regs), imms, xavGenAluriImms(op, alHead(regs), imms, acc))
	}
}

// Emit register-immediate tests for one opcode/register pair over all immediate classes.
func xavGenAluriImms(op int64, r int64, imms XaiIntList, acc []any) []any {
	if (imms == nil) {
		return acc
	} else {
		return xavGenAluriImms(op, r, alTail(imms), alCons([]any{op, r, alHead(imms)}, acc))
	}
}

// Generate register-register encoder tests across a list of opcodes and register pairs.
func xavGenRrOps(ops XaiIntList, pairs XaiIntPairList, acc []any) []any {
	if (ops == nil) {
		return acc
	} else {
		return xavGenRrOps(alTail(ops), pairs, xavGenRrPairs(alHead(ops), pairs, acc))
	}
}

// Emit one register-register opcode across low/high REX-boundary register pairs.
func xavGenRrPairs(op int64, pairs XaiIntPairList, acc []any) []any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		return xavGenRrPairs(op, alTail(pairs), alCons([]any{op, alHead(p), alTail(p)}, acc))
	}
}

// Generate SSE2/AVX2/32-bit memory-operand encoder tests across registers, bases, and displacements.
func xavGenSseMem(op int64, xregs XaiIntList, bases XaiIntList, disps XaiIntList, acc []any) []any {
	if (xregs == nil) {
		return acc
	} else {
		return xavGenSseMem(
			op,
			alTail(xregs),
			bases,
			disps,
			xavGenSseMemBases(op, alHead(xregs), bases, disps, acc),
		)
	}
}

// Sweep one SSE/AVX memory opcode for a fixed vector/GPR register across tricky base registers.
func xavGenSseMemBases(op int64, xr int64, bases XaiIntList, disps XaiIntList, acc []any) []any {
	if (bases == nil) {
		return acc
	} else {
		return xavGenSseMemBases(
			op,
			xr,
			alTail(bases),
			disps,
			xavGenSseMemDisps(op, xr, alHead(bases), disps, acc),
		)
	}
}

// Emit load or store memory-operand test instructions across displacements for one reg/base pair.
func xavGenSseMemDisps(op int64, xr int64, base int64, disps XaiIntList, acc []any) []any {
	if (disps == nil) {
		return acc
	} else {
		d := alHead(disps)
		ins := func() any {
			if ((op == 96) ||
				(op == 98) ||
				(op == 107) ||
				(op == 136) ||
				(op == 115) ||
				(op == 122) ||
				(op == 128) ||
				(op == 151)) {
				return []any{op, base, d, xr}
			} else {
				return []any{op, xr, base, d}
			}
		}()
		return xavGenSseMemDisps(op, xr, base, alTail(disps), alCons(ins, acc))
	}
}

// Emit k 1-byte push-rax instructions to step alignment offset before testing align16 padding.
func xavPushRaxN(k int64, acc []any) []any {
	if (k <= 0) {
		return acc
	} else {
		return xavPushRaxN(alWrap((k - 1)), alCons([]any{18, 0}, acc))
	}
}

// Loop over alignment shifts 1..15 to cover every multi-byte NOP length emitted by align16.
func xavGenAlign16ShiftsLoop(k int64, acc []any) []any {
	if (k > 15) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xavPushRaxN(k, __th_1)
		__th_3 := alCons([]any{51}, __th_2)
		return xavGenAlign16ShiftsLoop(alWrap((k + 1)), __th_3)
	}
}

// Exercise all 15 16-byte alignment residues (testing all 7 NOP lengths 1..7 in xa-push-nops-raw!)
func xavGenAlign16Shifts(acc []any) []any {
	return xavGenAlign16ShiftsLoop(1, alCons([]any{51}, acc))
}

// Cross product helpers for the R5 opcodes 140..150 and indexed-with-displacement forms:
// (xav-gen-cross op (list vals1 vals2 ...) acc) conses (op v1 v2 ...) for every combination.
// Extend every accumulated operand prefix tuple with each candidate value for Cartesian test generation.
func xavCrossExt(prefixes [][]any, vals []any, acc [][]any) [][]any {
	if (prefixes == nil) {
		return acc
	} else {
		return xavCrossExt(alTail(prefixes), vals, xavCrossExtVals(alHead(prefixes), vals, acc))
	}
}

// Append each value in a domain list onto a single operand prefix tuple.
func xavCrossExtVals(p []any, vals []any, acc [][]any) [][]any {
	if (vals == nil) {
		return acc
	} else {
		return xavCrossExtVals(p, alTail(vals), alCons(alCons(alHead(vals), p), acc))
	}
}

// Build the full Cartesian product of operand value lists for exhaustive encoder matrix tests.
func xavCrossLoop(prefixes [][]any, lists []any) [][]any {
	if (lists == nil) {
		return prefixes
	} else {
		return xavCrossLoop(xavCrossExt(prefixes, alHead(lists), nil), alTail(lists))
	}
}

// Prepend an opcode onto each generated operand tuple and push onto the IR accumulator.
func xavCrossEmit(op int64, tuples [][]any, acc []any) []any {
	if (tuples == nil) {
		return acc
	} else {
		return xavCrossEmit(op, alTail(tuples), alCons(alCons(op, reverse(alHead(tuples))), acc))
	}
}

// Emit instructions for the Cartesian product of operand lists under one opcode.
func xavGenCross(op int64, lists []any, acc []any) []any {
	return xavCrossEmit(op, xavCrossLoop([]any{nil}, lists), acc)
}

// Sweep extended encodings over their register, displacement, and immediate boundaries.
func xavGenR5Ops(ccs XaiStrList, a0 []any) []any {
	regs16 := []any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}
	dst := []any{0, 15}
	tb := []any{0, 3, 4, 5, 8, 12, 13, 15}
	ti := []any{0, 1, 5, 12, 13, 15}
	ds := []any{0, 1, -1, 127, -128, 128, -129, 65536, -65536}
	ids := []any{0, -128, 127, 128, -129, 70000}
	__th_1 := a0
	__th_2 := xavGenCross(140, []any{ccs, regs16}, __th_1)
	__th_3 := xavGenCross(141, []any{regs16}, __th_2)
	__th_4 := xavGenCross(142, []any{tb, ds, []any{-1, -2147483648, 0, 127, 2147483647}}, __th_3)
	__th_5 := xavGenCross(143, []any{[]any{0, 8, 15}, tb, ds}, __th_4)
	__th_6 := xavGenCross(144, []any{tb, ds, []any{0, 3, 4, 5, 8, 12, 15}}, __th_5)
	__th_7 := xavGenCross(145, []any{[]any{8, 16, 32}, []any{0, 5, 8, 15}, regs16}, __th_6)
	__th_8 := xavGenCross(148, []any{dst, []any{0, 3, 4, 5, 12, 13}, ti, []any{0, 1, 2, 3}, ids}, __th_7)
	__th_9 := xavGenCross(
		150,
		[]any{[]any{0, 8, 4096, 65496, 63424, 2147483647}, []any{-1, -2147483648, 0, 2147483647, 7}},
		__th_8,
	)
	__th_10 := xavGenCross(40, []any{dst, []any{0, 4, 5, 12, 13}, []any{1, 5, 12, 15}, ids}, __th_9)
	__th_11 := xavGenCross(41, []any{[]any{0, 4, 5, 12, 13}, []any{1, 5, 12, 15}, dst, ids}, __th_10)
	__th_12 := xavGenCross(42, []any{dst, []any{0, 4, 5, 12, 13}, []any{1, 5, 12, 15}, ids}, __th_11)
	__th_13 := xavGenCross(43, []any{[]any{0, 4, 5, 12, 13}, []any{1, 5, 12, 15}, dst, ids}, __th_12)
	__th_14 := xavGenCross(44, []any{dst, []any{0, 4, 5, 12, 13}, []any{1, 5, 12, 15}, ids}, __th_13)
	__th_15 := xavGenCross(45, []any{[]any{0, 4, 5, 12, 13}, []any{1, 5, 12, 15}, dst, ids}, __th_14)
	__th_16 := xavGenCross(120, []any{dst, []any{0, 4, 5, 12, 13}, []any{1, 5, 12, 15}, ids}, __th_15)
	__th_17 := xavGenSseMem(
		151,
		[]any{0, 7, 8, 12, 15},
		[]any{0, 4, 5, 12, 13},
		[]any{0, 16, -16, 256},
		__th_16,
	)
	__th_18 := xavGenRrOps(
		[]any{152, 153, 154, 156, 158, 159, 160},
		[]any{alCons(0, 1), alCons(0, 7), alCons(7, 8), alCons(8, 12), alCons(12, 15), alCons(15, 0)},
		__th_17,
	)
	__th_19 := xavGenCross(
		155,
		[]any{[]any{0, 7, 8, 15}, []any{0, 7, 8, 15}, []any{0, 14, 27, 177, 255}},
		__th_18,
	)
	__th_20 := xavGenCross(
		157,
		[]any{[]any{0, 7, 8, 15}, []any{0, 7, 8, 15}, []any{0, 4, 8, 12, 16, 255}},
		__th_19,
	)
	__th_21 := xavGenCross(161, []any{[]any{0, 7, 8, 15}, []any{0, 7, 8, 15}, []any{0, 7, 8, 15}}, __th_20)
	__th_22 := xavGenCross(162, []any{[]any{0, 7, 8, 15}, []any{0, 7, 8, 15}, []any{0, 7, 8, 15}}, __th_21)
	__th_23 := xavGenCross(163, []any{regs16, regs16}, __th_22)
	__th_24 := xavGenRrOps(
		[]any{164, 165, 166, 167, 168, 169, 170, 173},
		[]any{alCons(0, 1), alCons(0, 7), alCons(7, 8), alCons(8, 12), alCons(12, 15), alCons(15, 0)},
		__th_23,
	)
	__th_25 := xavGenSseMem(
		171,
		[]any{0, 7, 8, 12, 15},
		[]any{0, 4, 5, 12, 13},
		[]any{0, 16, -16, 256},
		__th_24,
	)
	__th_26 := xavGenCross(172, []any{[]any{0, 8, 15}, []any{0, 7, 12}, []any{0, 8, 15}}, __th_25)
	__th_27 := xavGenCross(174, []any{[]any{0, 8, 15}, []any{0, 7, 12}, []any{0, 8, 15}}, __th_26)
	__th_28 := xavGenCross(175, []any{[]any{0, 8, 15}, []any{0, 7, 12}, []any{0, 8, 15}}, __th_27)
	return xavGenCross(176, []any{[]any{0, 8, 15}, []any{0, 7, 12}, []any{0, 8, 15}}, __th_28)
}

// Build exhaustive executable IR covering all 169 executable opcodes in 0..176 (excluding data pseudos 46..50 and
// reserved 146, 147, 149) plus indexed-with-displacement forms (40..45, 120, 148).
func xavBuildEncCodeIr() []any {
	ccs := []any{"e", "ne", "l", "le", "g", "ge", "b", "be", "a", "ae", "o", "no", "s", "ns"}
	trickyBases := []any{0, 3, 4, 5, 8, 12, 13, 15}
	trickyIdxs := []any{0, 1, 5, 12, 13, 15}
	disps := []any{0, 1, -1, 127, -128, 128, -129, 65536, -65536}
	movriImms := []any{
		0,
		1,
		-1,
		127,
		-128,
		128,
		2147483647,
		-2147483648,
		4294967295,
		-4294967296,
		1152921504606846975,
		-1152921504606846976,
		-9223372036854775808,
	}
	rrPairs := []any{alCons(0, 1), alCons(3, 4), alCons(5, 12), alCons(8, 13), alCons(14, 15), alCons(15, 0)}
	xPairs := []any{alCons(0, 1), alCons(0, 7), alCons(7, 8), alCons(8, 12), alCons(12, 15), alCons(15, 0)}
	xregs := []any{0, 7, 8, 12, 15}
	mBases := []any{0, 4, 5, 12, 13}
	mDisps := []any{0, 16, -16, 256}
	a := xavPushInsts(nil, 0(".Lstart"), 0("_start"))
	a_2 := xavGenRrPairs(1, rrPairs, a)
	a_3 := xavGenMovMemBases(trickyBases, disps, a_2)
	a_4 := xavGenMovRiImms([]any{0, 3, 4, 5, 8, 12, 13, 15}, movriImms, a_3)
	a_5 := xavGenJccAll(5, ccs, ".Lfar", a_4)
	a_6 := xavPushInsts(a_5, 7(".Lfar"))
	a_7 := xavPushInsts(a_6, 9(".Lfar"))
	a_8 := xavPushInsts(a_7, 0(".Lsh_bwd"))
	a_9 := xavGenJccAll(6, ccs, ".Lsh_fwd", a_8)
	a_10 := xavPushInsts(a_9, 8(".Lsh_fwd"))
	a_11 := xavPushInsts(a_10, 6("e", ".Lsh_bwd"))
	a_12 := xavPushInsts(a_11, 8(".Lsh_bwd"))
	a_13 := xavPushInsts(a_12, 0(".Lsh_fwd"))
	a_14 := xavGenAluriOps(
		[]any{10, 11, 12, 31, 32, 33},
		[]any{0, 4, 5, 8, 12, 15},
		[]any{0, 1, -1, 127, -128, 128, -1000, 100000},
		a_13,
	)
	a_15 := xavGenAluriRegs(13, []any{0, 1, 3, 4, 5, 7, 8, 12, 15}, []any{0, 7, 127, 128, 65535, -1}, a_14)
	a_16 := xavPushInsts(a_15, 15(0, ".Lfar"), 15(12, ".Lfar"), 15(15, ".Lstart"))
	a_17 := xavPushInsts(a_16, 16(0, ".Lfar"), 16(13, ".Lfar"), 16(15, ".Lstart"))
	a_18 := xavPushInsts(a_17, 17(".Lfar", 0), 17(".Lfar", 12), 17(".Lstart", 15))
	a_19 := xavPushInsts(a_18, 18(0), 18(5), 18(8), 18(15))
	a_20 := xavPushInsts(a_19, 19(15), 19(8), 19(5), 19(0))
	a_21 := xavPushInsts(a_20, 20(0), 20(7), 20(-128), 20(127), 20(128), 20(100000), 20(-100000))
	a_22 := xavGenRrOps([]any{22, 23, 24, 25, 26, 27, 28, 29, 30, 37}, rrPairs, a_21)
	a_23 := xavGenAluriOps([]any{34, 35, 36}, []any{0, 1, 8, 12, 15}, []any{1, 3, 7, 31, 63}, a_22)
	a_24 := xavPushInsts(a_23, 57(0), 57(12), 58(1), 58(15), 67(8), 67(13))
	a_25 := xavPushInsts(a_24, 38(0, 0, 0), 38(15, 4, 0), 38(8, 5, 0), 38(12, 12, 16), 38(13, 13, 128))
	a_26 := xavPushInsts(a_25, 39(0, 0, 0), 39(4, 0, 4), 39(5, 0, 7), 39(12, 16, 12), 39(13, 128, 15))
	a_27 := xavGenSibAll([]any{0, 4, 5, 12, 13}, trickyIdxs, a_26)
	a_28 := xavGenAlign16Shifts(a_27)
	a_29 := xavPushInsts(a_28, 52(), 53(), 54(), 55())
	a_30 := xavGenRrPairs(56, rrPairs, a_29)
	a_31 := xavPushInsts(a_30, 59(0), 59(11), 59(15), 60(2), 60(11), 60(12))
	a_32 := xavPushInsts(
		a_31,
		61(0),
		61(12),
		62(3),
		62(15),
		63(1),
		63(13),
		64(2),
		64(14),
		65(6),
		65(11),
		66(7),
		66(15),
	)
	a_33 := xavPushInsts(a_32, 68(), 75())
	a_34 := xavGenRrOps([]any{69, 78, 139}, rrPairs, a_33)
	a_35 := xavPushInsts(a_34, 70(0, 0), 70(9, 224), 70(15, 65496), 71(0, 0), 71(216, 9), 71(65496, 15))
	a_36 := xavPushInsts(
		a_35,
		72(3, 0, 0),
		72(4, 8, 12),
		72(13, 0, 15),
		73(0, 0, 1),
		73(12, 16, 14),
		73(5, 0, 9),
		74(3, 0, 2),
		74(12, 128, 15),
		74(13, 0, 8),
	)
	a_37 := xavGenCmovAll(ccs, a_36)
	a_38 := xavPushInsts(a_37, 77(0, 3, 8), 77(8, 15, -128), 77(12, 13, 100000))
	a_39 := xavGenRrOps([]any{79, 80, 84, 92, 93}, xPairs, a_38)
	a_40 := xavGenSseMem(81, xregs, mBases, mDisps, a_39)
	a_41 := xavGenRrOps([]any{82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 99, 100, 101, 102}, xPairs, a_40)
	a_42 := xavGenSseMem(95, xregs, mBases, mDisps, a_41)
	a_43 := xavGenSseMem(96, xregs, mBases, mDisps, a_42)
	a_44 := xavGenSseMem(97, xregs, mBases, mDisps, a_43)
	a_45 := xavGenSseMem(98, xregs, mBases, mDisps, a_44)
	a_46 := xavPushInsts(a_45, 103(), 104(), 105())
	a_47 := xavGenSseMem(106, xregs, mBases, mDisps, a_46)
	a_48 := xavGenSseMem(107, xregs, mBases, mDisps, a_47)
	a_49 := xavPushInsts(a_48, 108(0, 7, 8), 108(8, 12, 15), 108(15, 0, 12))
	a_50 := xavPushInsts(a_49, 109(0, 7, 8), 109(12, 15, 0), 109(8, 8, 15))
	a_51 := xavPushInsts(a_50, 110(0, 7, 8), 110(8, 12, 15), 110(15, 8, 0))
	a_52 := xavGenSseMem(111, xregs, mBases, mDisps, a_51)
	a_53 := xavPushInsts(a_52, 112(0, 7, 0), 112(0, 7, 1), 112(8, 15, 0), 112(15, 12, 1))
	a_54 := xavPushInsts(a_53, 113(0, 0, 0), 113(8, 12, 15), 113(15, 15, 15))
	a_55 := xavGenSseMem(114, xregs, mBases, mDisps, a_54)
	a_56 := xavGenSseMem(115, xregs, mBases, mDisps, a_55)
	a_57 := xavGenRrOps([]any{116, 117, 118, 119, 132, 133}, xPairs, a_56)
	a_58 := xavPushInsts(a_57, 132(4, 0), 132(5, 8), 132(13, 15))
	a_59 := xavPushInsts(a_58, 120(0, 0, 1), 120(15, 4, 5), 120(8, 5, 12), 120(12, 12, 13), 120(14, 13, 15))
	a_60 := xavGenSseMem(121, xregs, mBases, mDisps, a_59)
	a_61 := xavGenSseMem(134, xregs, mBases, mDisps, a_60)
	a_62 := xavGenSseMem(135, xregs, mBases, mDisps, a_61)
	a_63 := xavGenSseMem(136, xregs, mBases, mDisps, a_62)
	a_64 := xavGenAluriOps([]any{137}, []any{0, 1, 3, 8, 12, 15}, []any{0, 1, 7, 13, 16, 31}, a_63)
	a_65 := xavPushInsts(a_64, 138(0), 138(1), 138(3), 138(7), 138(8), 138(12), 138(15))
	a_66 := xavGenSseMem(122, xregs, mBases, mDisps, a_65)
	a_67 := xavPushInsts(a_66, 123(0, 7, 8), 123(8, 12, 15), 123(15, 0, 12))
	a_68 := xavPushInsts(a_67, 124(0, 7, 8), 124(12, 15, 0), 124(8, 8, 15))
	a_69 := xavPushInsts(a_68, 125(0, 7, 8), 125(8, 12, 15), 125(15, 8, 0))
	a_70 := xavGenSseMem(126, xregs, mBases, mDisps, a_69)
	a_71 := xavGenSseMem(127, xregs, mBases, mDisps, a_70)
	a_72 := xavGenSseMem(128, xregs, mBases, mDisps, a_71)
	a_73 := xavPushInsts(a_72, 129(0, 7, 8), 129(8, 12, 15), 129(15, 0, 12))
	a_74 := xavPushInsts(a_73, 130(0, 7, 8), 130(12, 15, 0), 130(8, 8, 15))
	a_75 := xavPushInsts(a_74, 131(0, 7, 8), 131(8, 12, 15), 131(15, 8, 0))
	a_76 := xavGenR5Ops(ccs, a_75)
	a_77 := xavPushInsts(a_76, 21(), 0(".Lfar"))
	return reverse(a_77)
}

// Build IR for xa-check-enc-sizes covering all 174 active opcodes in 0..176 (adds data pseudos 46..50).
func xavBuildEncAll114Ir() []any {
	var tail []any = []any{
		[]any{50},
		[]any{46, 123456789},
		[]any{47, "_start"},
		[]any{48, "hello_alien"},
		[]any{49, 13},
		[]any{50},
		[]any{51},
	}
	return xavAppendFast(xavBuildEncCodeIr(), tail)
}

// Collapse runs of spaces and tabs into single spaces for deterministic objdump comparison.
func xavCollapseWsLoop(s string, i int64, n int64, prevSp bool, acc XaiStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc == 32) || (cc == 9)) {
			if alTruthy(prevSp) {
				return xavCollapseWsLoop(s, alWrap((i + 1)), n, true, acc)
			} else {
				return xavCollapseWsLoop(s, alWrap((i + 1)), n, true, alCons(" ", acc))
			}
		} else {
			return xavCollapseWsLoop(s, alWrap((i + 1)), n, nil, alCons(bytesByte(cc), acc))
		}
	}
}

// Trim and normalize internal horizontal whitespace in a disassembled instruction line.
func xavCollapseWs(s string) string {
	t1 := xavTrim(s)
	return xavCollapseWsLoop(t1, 0, alLen(t1), nil, nil)
}

// Truncate a disassembly line at the first occurrence of a delimiter byte (e.g. '#' or '<').
func xavStripFromChar(s string, chByte int64) string {
	p := bytesFindByte(s, 0, chByte)
	if (p < 0) {
		return s
	} else {
		return alSub(s, 0, p)
	}
}

// Extract the resolved hex target address from an objdump '# <hex>' RIP-relative comment.
func xavExtractCommentAddr(raw string) any {
	h := bytesFindByte(raw, 0, 35)
	if (h < 0) {
		return nil
	} else {
		after := xavTrim(alSub(raw, alWrap((h + 1)), alLen(raw)))
		sp := bytesFindByte(after, 0, 32)
		tok := func() any { if (sp < 0) { return after }; return alSub(after, 0, sp) }()
		return xavParseHex(tok)
	}
}

// Strip objdump comments, symbol tags, extra whitespace, and redundant bare 'rex ' prefixes.
func xavPreCleanDisasm(raw string) string {
	s0 := xavStripFromChar(raw, 35)
	s1 := xavStripFromChar(s0, 60)
	s2 := xavCollapseWs(s1)
	if alTruthy(xavStrStartsWithP(s2, "rex ")) {
		return alSub(s2, 4, alLen(s2))
	} else {
		return s2
	}
}

// Replace [rip+...] / [rip-...] with exact resolved target index TGT#<idx> or offset OFF#<off>!
func xavNormRipExpr(s string, ripTgt any, a2i XaiIntIntMap, baseAddr any) (any, any, any) {
	p0 := stringFind(s, "[rip+", 0)
	p := func() any { if (p0 >= 0) { return p0 }; return stringFind(s, "[rip-", 0) }()
	if (p < 0) {
		return true, s, nil
	} else {
		rb := bytesFindByte(s, p, 93)
		if (rb < 0) {
			return nil, s, "malformed [rip...] operand"
		} else if (ripTgt == nil) {
			return nil, s, alCat("missing resolved target address for RIP-relative insn: ", s)
		} else {
			rep := func() any { if alHas(a2i, ripTgt) { return alCat("[rip->TGT#", alStr(alGet(a2i, ripTgt)), "]") }; return alCat("[rip->OFF#", alStr((ripTgt - baseAddr)), "]") }()
			return true, alCat(alSub(s, 0, p), rep, alSub(s, alWrap((rb + 1)), alLen(s))), nil
		}
	}
}

// Canonicalize 32-bit GPR names to 64-bit names when comparing zero-extending mov-u32 encodings.
func xavReg32To64(r string) string {
	if alEqual(r, "eax") {
		return "rax"
	} else if alEqual(r, "ecx") {
		return "rcx"
	} else if alEqual(r, "edx") {
		return "rdx"
	} else if alEqual(r, "ebx") {
		return "rbx"
	} else if alEqual(r, "esp") {
		return "rsp"
	} else if alEqual(r, "ebp") {
		return "rbp"
	} else if alEqual(r, "esi") {
		return "rsi"
	} else if alEqual(r, "edi") {
		return "rdi"
	} else if alEqual(r, "r8d") {
		return "r8"
	} else if alEqual(r, "r9d") {
		return "r9"
	} else if alEqual(r, "r10d") {
		return "r10"
	} else if alEqual(r, "r11d") {
		return "r11"
	} else if alEqual(r, "r12d") {
		return "r12"
	} else if alEqual(r, "r13d") {
		return "r13"
	} else if alEqual(r, "r14d") {
		return "r14"
	} else if alEqual(r, "r15d") {
		return "r15"
	} else {
		return r
	}
}

// Canonicalize 8-bit GPR names to 64-bit names when comparing short test-imm7 encodings.
func xavReg8To64(r string) string {
	if alEqual(r, "al") {
		return "rax"
	} else if alEqual(r, "cl") {
		return "rcx"
	} else if alEqual(r, "dl") {
		return "rdx"
	} else if alEqual(r, "bl") {
		return "rbx"
	} else if alEqual(r, "spl") {
		return "rsp"
	} else if alEqual(r, "bpl") {
		return "rbp"
	} else if alEqual(r, "sil") {
		return "rsi"
	} else if alEqual(r, "dil") {
		return "rdi"
	} else if alEqual(r, "r8b") {
		return "r8"
	} else if alEqual(r, "r9b") {
		return "r9"
	} else if alEqual(r, "r10b") {
		return "r10"
	} else if alEqual(r, "r11b") {
		return "r11"
	} else if alEqual(r, "r12b") {
		return "r12"
	} else if alEqual(r, "r13b") {
		return "r13"
	} else if alEqual(r, "r14b") {
		return "r14"
	} else if alEqual(r, "r15b") {
		return "r15"
	} else {
		return r
	}
}

// Return true if a disassembled mnemonic is an x86-64 direct jump, call, or conditional branch.
func xavIsBranchMnemP(m string) bool {
	return (alEqual(m, "jmp") ||
		alEqual(m, "call") ||
		alEqual(m, "je") ||
		alEqual(m, "jne") ||
		alEqual(m, "jl") ||
		alEqual(m, "jle") ||
		alEqual(m, "jg") ||
		alEqual(m, "jge") ||
		alEqual(m, "jb") ||
		alEqual(m, "jbe") ||
		alEqual(m, "ja") ||
		alEqual(m, "jae") ||
		alEqual(m, "jo") ||
		alEqual(m, "jno") ||
		alEqual(m, "js") ||
		alEqual(m, "jns"))
}

// Tight NOP filter: match ONLY genuine NOP encodings (never arbitrary "data16 ..." instructions!)
func xavIsNopLineP(s string) bool {
	return alOr(
		alEqual(s, "nop"),
		func() any {
			return alOr(
				xavStrStartsWithP(s, "nop "),
				func() any {
					return alOr(
						xavStrStartsWithP(s, "cs nop"),
						func() any {
							return alOr(
								xavStrStartsWithP(s, "data16 cs nop"),
								func() any {
									return alOr(
										xavStrStartsWithP(s, "data16 nop"),
										func() any {
											return (alEqual(s, "data16 xchg ax,ax") || alEqual(s, "xchg ax,ax"))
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

// Canonicalize one objdump Intel-syntax instruction, resolving exact branch and RIP targets to indices.
func xavNormDisasmInsn(raw string, a2i XaiIntIntMap, baseAddr any) (any, any, any) {
	ripTgt := xavExtractCommentAddr(raw)
	s3 := xavPreCleanDisasm(raw)
	s4 := func() any { if alTruthy(xavStrStartsWithP(s3, "movabs ")) { return alCat("mov ", alSub(s3, 7, alLen(s3))) }; return s3 }()
	okR, s5, errR := xavNormRipExpr(s4, ripTgt, a2i, baseAddr)
	if (okR == nil) {
		return nil, s5, errR
	} else {
		sp := bytesFindByte(s5, 0, 32)
		if (sp < 0) {
			return true, s5, nil
		} else {
			mnem := alSub(s5, 0, sp)
			ops := alSub(s5, alWrap((sp + 1)), alLen(s5))
			cm := bytesFindByte(ops, 0, 44)
			if (alTruthy(xavIsBranchMnemP(mnem)) &&
				alTruthy(xavAllHexP(func() any { if alTruthy(xavStrStartsWithP(ops, "0x")) { return alSub(ops, 2, alLen(ops)) }; return ops }()))) {
				btgt := xavParseHex(ops)
				if ((!(btgt == nil)) && alHas(a2i, btgt)) {
					return true, alCat(mnem, " TGT#", alStr(alGet(a2i, btgt))), nil
				} else {
					return nil, s5, alCat("branch/call target address ", ops, " does not land on an instruction boundary")
				}
			} else if ((alEqual(mnem, "shl") || alEqual(mnem, "shr") || alEqual(mnem, "sar") || alEqual(mnem, "ror")) &&
				alTruthy(xavStrEndsWithP(ops, ",1"))) {
				return true, alCat(mnem, " ", alSub(ops, 0, alWrap((alLen(ops) - 2))), ",0x1"), nil
			} else if (alEqual(mnem, "mov") && (cm > 0)) {
				lhs := alSub(ops, 0, cm)
				rhs := alSub(ops, alWrap((cm + 1)), alLen(ops))
				if (alTruthy(xavStrStartsWithP(rhs, "0x")) && (alLen(rhs) <= 10)) {
					return true, alCat("mov ", xavReg32To64(lhs), ",", rhs), nil
				} else {
					return true, s5, nil
				}
			} else if (alEqual(mnem, "test") && (cm > 0)) {
				lhs := alSub(ops, 0, cm)
				rhs := alSub(ops, alWrap((cm + 1)), alLen(ops))
				if alTruthy(xavStrStartsWithP(rhs, "0x")) {
					v := xavParseHex(rhs)
					if ((!(v == nil)) && (v >= 0) && (v <= 127)) {
						return true, alCat("test ", xavReg8To64(lhs), ",", rhs), nil
					} else {
						return true, s5, nil
					}
				} else {
					return true, s5, nil
				}
			} else {
				return true, s5, nil
			}
		}
	}
}

// Pass 1: collect (addr . body) for non-NOP insns, build addr->next-real-idx map, reject "(bad)"!
func xavParseObjdumpP1(lines XaiStrList, curIdx int64, baseAddr any, a2i XaiIntIntMap, acc []struct{ Head int64; Tail string }) (any, any, any, any, any) {
	if (lines == nil) {
		return true, reverse(acc), a2i, baseAddr, nil
	} else {
		ln := alHead(lines)
		tab := bytesFindByte(ln, 0, 9)
		if (tab < 0) {
			return xavParseObjdumpP1(alTail(lines), curIdx, baseAddr, a2i, acc)
		} else {
			pfx := xavTrim(alSub(ln, 0, tab))
			plen := alLen(pfx)
			if ((plen == 0) || (!(alAt(pfx, alWrap((plen - 1))) == 58))) {
				return xavParseObjdumpP1(alTail(lines), curIdx, baseAddr, a2i, acc)
			} else {
				addr := xavParseHex(alSub(pfx, 0, alWrap((plen - 1))))
				body := xavTrim(alSub(ln, alWrap((tab + 1)), alLen(ln)))
				if ((addr == nil) || (alLen(body) == 0)) {
					return xavParseObjdumpP1(alTail(lines), curIdx, baseAddr, a2i, acc)
				} else if alTruthy(xavStrContainsP(body, "(bad)")) {
					return nil, nil, a2i, baseAddr, alCat("illegal/bad x86-64 encoding at ", pfx, " ", body)
				} else {
					base2 := func() any { if (baseAddr == nil) { return addr }; return baseAddr }()
					a2i2 := alPut(a2i, addr, curIdx)
					clean := xavPreCleanDisasm(body)
					if alTruthy(xavIsNopLineP(clean)) {
						return xavParseObjdumpP1(alTail(lines), curIdx, base2, a2i2, acc)
					} else {
						return xavParseObjdumpP1(
							alTail(lines),
							alWrap((curIdx + 1)),
							base2,
							a2i2,
							alCons(alCons(addr, body), acc),
						)
					}
				}
			}
		}
	}
}

// Pass 2: normalize every instruction resolving exact branch & RIP target indices!
func xavParseObjdumpP2(rawList []struct{ Head int64; Tail string }, a2i XaiIntIntMap, baseAddr any, acc XaiStrList) (any, any, any) {
	if (rawList == nil) {
		return true, reverse(acc), nil
	} else {
		body := alTail(alHead(rawList))
		ok, norm, err := xavNormDisasmInsn(body, a2i, baseAddr)
		if (ok == nil) {
			return nil, nil, err
		} else {
			return xavParseObjdumpP2(alTail(rawList), a2i, baseAddr, alCons(norm, acc))
		}
	}
}

// Parse objdump output into normalized instruction list with exact branch/RIP target verification!
// Returns (values ok-p norm-insts err-msg)
func xavParseObjdump(lines XaiStrList) (any, any, any) {
	ok1, rawList, a2i, baseAddr, err1 := xavParseObjdumpP1(lines, 0, nil, map[any]any{}, nil)
	if (ok1 == nil) {
		return nil, nil, err1
	} else {
		return xavParseObjdumpP2(rawList, a2i, baseAddr, nil)
	}
}

// Compare normalized direct-ELF64 and GNU-as disassembly streams 1-to-1 and report the first divergence.
func xavCmpDisasmLoop(xs XaiStrList, ys XaiStrList, idx int64) any {
	if ((xs == nil) && (ys == nil)) {
		return alValues(true, idx, nil)
	} else if ((xs == nil) || (ys == nil)) {
		return alValues(nil, idx, alCat("instruction count mismatch at #", alStr(idx), " (ELF=", func() any { if (xs == nil) { return "<EOF>" }; return alHead(xs) }(), ", GAS=", func() any { if (ys == nil) { return "<EOF>" }; return alHead(ys) }(), ")"))
	} else if (!(alEqual(alHead(xs), alHead(ys)))) {
		return alValues(nil, idx, alCat("disassembly mismatch at #", alStr(idx), ": ELF='", alHead(xs), "' vs GAS='", alHead(ys), "'"))
	} else {
		return xavCmpDisasmLoop(alTail(xs), alTail(ys), alWrap((idx + 1)))
	}
}

// Disassemble an ELF64 binary (handles sectionless Alien ELF64 via PT_LOAD[0] p_filesz!)
// !caps: (!fs-ro !exec)
func xavDisasmElf(objdump string, elfPath string) any {
	return xavBindOk(
		xavFail3,
		(ok1(out1)(
			xavRunCmd([]any{objdump, "-d", "-M", "intel", "--no-show-raw-insn", elfPath}, "objdump ELF"),
			out1,
		))((pok1(ins1, err1))(xavParseObjdump(xavSplitLines(out1)))),
		func() any {
			if (!(ins1 == nil)) {
				return alValues(true, ins1, nil)
			} else {
				raw := readFile(elfPath)
				rlen := alLen(raw)
				if (rlen < 176) {
					return alValues(nil, nil, "ELF binary smaller than 176 bytes")
				} else {
					codeEnd := bytesU64At(raw, 96)
					if ((codeEnd < 176) || (codeEnd > rlen)) {
						return alValues(nil, nil, alCat("invalid ELF PT_LOAD[0] filesz=", alStr(codeEnd)))
					} else {
						return xavBindOk(
							xavFail3,
							(ok2(out2)(
								xavRunCmd(
									[]any{
										objdump,
										"-D",
										"-b",
										"binary",
										"-m",
										"i386:x86-64",
										"-M",
										"intel",
										"--no-show-raw-insn",
										"--start-address=176",
										alCat("--stop-address=", alStr(codeEnd)),
										elfPath,
									},
									"objdump binary ELF",
								),
								out2,
							))(),
							xavParseObjdump(xavSplitLines(out2)),
						)
					}
				}
			}
		}(),
	)
}

// Full Part B encoder cross-checker
// Returns (values ok-p summary-msg)
// Fallback encoder gate returning (values ok msg skip-line) without stdout I/O so workers never interleave output.
// !caps: (!fs !exec)
func xavRunCheckSizesOnlyQuiet(comp string, td string) (any, any, any) {
	pAll := xavPathJoin(td, "enc_all114.ir")
	skipMsg := "[SKIP] encoder ELF64-vs-objdump (and GAS) cross-check: objdump not found"
	writeFile(pAll, xavFmtIrLoop(xavBuildEncAll114Ir(), nil))
	okSz, outSz := xavRunCmd(
	[]any{comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", pAll},
	"xa-check-enc-sizes",
)
	if (okSz == nil) {
		return nil, outSz, skipMsg
	} else {
		sSz := xavTrim(outSz)
		if (!(alTruthy(xavStrContainsP(sSz, "OK:")))) {
			return nil, alCat("xa-check-enc-sizes did not report OK:<N>: ", sSz), skipMsg
		} else {
			return true, alCat("sizes=", sSz, " elf_vs_gas=SKIPPED(objdump not found)"), skipMsg
		}
	}
}

// Fallback encoder gate when objdump is unavailable: verify exact instruction size predictions via xa-check-enc-sizes.
// !caps: (!io !fs !exec)
func xavRunCheckSizesOnly(comp string, td string) (any, any) {
	ok, msg, skipMsg := xavRunCheckSizesOnlyQuiet(comp, td)
	if (!(skipMsg == nil)) {
		print(skipMsg)
	}
	return ok, msg
}

// Part B encoder cross-checker returning (values ok msg skip-line) for race-free worker execution.
// !caps: (!fs !exec)
func xavRunCheckEncoderQuiet(comp string, td string) (any, any, any) {
	objdump := xavResolveTool("objdump")
	gas := xavResolveTool("as")
	if (objdump == nil) {
		return xavRunCheckSizesOnlyQuiet(comp, td)
	} else {
		ir114 := xavBuildEncAll114Ir()
		ircode := xavBuildEncCodeIr()
		pAll := xavPathJoin(td, "enc_all114.ir")
		pCode := xavPathJoin(td, "enc_code.ir")
		pElf := xavPathJoin(td, "enc_direct.elf")
		pGas := xavPathJoin(td, "enc_gas.s")
		pObj := xavPathJoin(td, "enc_gas.o")
		writeFile(pAll, xavFmtIrLoop(ir114, nil))
		writeFile(pCode, xavFmtIrLoop(ircode, nil))
		okSz, outSz := xavRunCmd(
	[]any{comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", pAll},
	"xa-check-enc-sizes",
)
		if (okSz == nil) {
			return nil, outSz, nil
		} else {
			sSz := xavTrim(outSz)
			if (!(alTruthy(xavStrContainsP(sSz, "OK:")))) {
				return nil, alCat("xa-check-enc-sizes did not report OK:<N>: ", sSz), nil
			} else {
				okElf, outElf := xavRunCmd(
	[]any{comp, "--call", "xa-assemble-raw-ir-elf", "--aln-file-arg", pCode, "--out-elf", pElf},
	"xa-assemble-raw-ir-elf",
)
				if (okElf == nil) {
					return nil, outElf, nil
				} else {
					okDe, elfIns, errDe := xavDisasmElf(objdump, pElf)
					if (okDe == nil) {
						return nil, errDe, nil
					} else {
						nElf := xavListLen(elfIns)
						if (nElf == 0) {
							return nil, "ELF disassembly produced 0 instructions", nil
						} else if (gas == nil) {
							return true, alCat("sizes=", sSz, " elf_insns=", alStr(nElf), " elf_vs_gas=SKIPPED(as not found)"), "[SKIP] encoder ELF64-vs-GAS cross-check: as not found"
						} else {
							okG, outG := xavRunCmd(
	[]any{comp, "--call", "xa-emit-raw-ir-gas-to", "--aln-file-arg", pCode, "--arg", pGas},
	"xa-emit-raw-ir-gas-to",
)
							if (okG == nil) {
								return nil, outG, nil
							} else {
								okAs, outAs := xavRunCmd([]any{gas, "--64", pGas, "-o", pObj}, "gnu-as")
								if (okAs == nil) {
									return nil, outAs, nil
								} else {
									okDg, outDg := xavRunCmd([]any{objdump, "-d", "-M", "intel", "--no-show-raw-insn", pObj}, "objdump GAS .o")
									if (okDg == nil) {
										return nil, outDg, nil
									} else {
										pokG, gasIns, errG := xavParseObjdump(xavSplitLines(outDg))
										if (pokG == nil) {
											return nil, errG, nil
										} else {
											okCmp, cnt, cerr := xavCmpDisasmLoop(elfIns, gasIns, 0)
											if (okCmp == nil) {
												return nil, cerr, nil
											} else {
												return true, alCat("sizes=", sSz, " elf_vs_gas=", alStr(cnt), "/", alStr(cnt), " exact_match=100%"), nil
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

// Part B driver: verify opcode size predictions, direct ELF64 disassembly, and 1-to-1 ELF64 vs GNU-as parity.
// !caps: (!io !fs !exec)
func xavRunCheckEncoder(comp string, td string) (any, any) {
	ok, msg, skipMsg := xavRunCheckEncoderQuiet(comp, td)
	if (!(skipMsg == nil)) {
		print(skipMsg)
	}
	return ok, msg
}

// Return the built-in suite of fault-injection IR cases that the CFG/GC/clobber verifier must reject.
func xavNegativeTests() any {
	return []any{
		xavNegCase(
			"neg-stack-unbalanced",
			nil,
			[]any{0, "xfn_neg1"},
			[]any{10, 7, 0},
			[]any{5, "e", ".L1"},
			[]any{18, 0},
			[]any{0, ".L1"},
			[]any{21},
		),
		xavNegCase("neg-stack-ret-non0", nil, []any{0, "xfn_neg2"}, []any{18, 0}, []any{21}),
		xavNegCase("neg-leaf-clobber-rbx", nil, []any{0, "xfn_neg3"}, []any{4, 3, 8}, []any{21}),
		xavNegCase(
			"neg-framed-missing-r14-restore",
			nil,
			[]any{0, "xfn_neg4"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 14, 16},
			[]any{2, 15, 5, -32},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegFramed(
			"neg-float-in-gc-slot",
			nil,
			"xfn_neg5",
			4,
			[]any{20, 7},
			[]any{92, 0, 7},
			[]any{96, 5, -40, 0},
		),
		xavNegFramed(
			"neg-raw-gpr-in-gc-slot-at-call",
			nil,
			"xfn_neg6",
			4,
			[]any{20, 7},
			[]any{92, 0, 7},
			[]any{93, 0, 0},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-load32-raw-in-gc-slot-at-call",
			nil,
			"xfn_neg6b",
			4,
			[]any{20, 7},
			[]any{135, 0, 7, 0},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-ror32-raw-in-gc-slot-at-call",
			nil,
			"xfn_neg6c",
			4,
			[]any{20, 7},
			[]any{4, 0, 8},
			[]any{137, 0, 3},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-bswap32-raw-in-gc-slot-at-call",
			nil,
			"xfn_neg6d",
			4,
			[]any{20, 7},
			[]any{4, 0, 8},
			[]any{138, 0},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-store32-taints-gc-slot-at-call",
			nil,
			"xfn_neg6e",
			4,
			[]any{20, 7},
			[]any{4, 0, 8},
			[]any{3, 5, -40, 0},
			[]any{136, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-noalloc-calls-alloc",
			true,
			"xfn_neg7",
			0,
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegCase(
			"neg-caller-saved-r9-clobber",
			nil,
			[]any{0, "xfn_foo"},
			[]any{4, 0, 8},
			[]any{21},
			[]any{0, "xfn_neg8"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 9, 8},
			[]any{9, "xfn_foo"},
			[]any{23, 0, 9},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-caller-saved-xmm12-clobber",
			nil,
			[]any{0, "xfn_foo"},
			[]any{4, 0, 8},
			[]any{21},
			[]any{0, "xfn_neg9"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{92, 12, 7},
			[]any{9, "xfn_foo"},
			[]any{92, 0, 0},
			[]any{86, 0, 12},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase("neg-sib-idx-rsp", nil, []any{0, "xfn_neg10"}, []any{44, 0, 3, 4}, []any{21}),
		xavNegFramed("neg-write-retaddr", nil, "xfn_neg11", 3, []any{4, 0, 0}, []any{3, 5, 8, 0}),
		xavNegFramed(
			"neg-c1-sandbox-tick-dead",
			nil,
			"xfn_neg12",
			3,
			[]any{9, "rt_sandbox_tick"},
			[]any{4, 13, 0},
		),
		xavNegCase("neg-c2-leaf-rbp-clobber", nil, []any{0, "xfn_neg13"}, []any{4, 5, 8}, []any{21}),
		xavNegCase(
			"neg-c2-unsaved-rbx-restore",
			nil,
			[]any{0, "xfn_neg14"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 0},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 3, 16},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-c2-push-before-rbp",
			nil,
			[]any{0, "xfn_neg15"},
			[]any{18, 0},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-c3-pre-prodone-retaddr",
			nil,
			[]any{0, "xfn_neg16"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{4, 0, 0},
			[]any{3, 5, 8, 0},
			[]any{18, 15},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegFramed(
			"neg-c3-sib-retaddr",
			nil,
			"xfn_neg17",
			3,
			[]any{4, 1, 1},
			[]any{4, 0, 0},
			[]any{45, 5, 1, 0},
		),
		xavNegFramed("neg-c3-rsp-retaddr", nil, "xfn_neg18", 3, []any{4, 0, 0}, []any{3, 4, 40, 0}),
		xavNegFramed(
			"neg-c3-32b-overflow",
			nil,
			"xfn_neg19",
			3,
			[]any{12, 4, 8},
			[]any{113, 0, 0, 0},
			[]any{107, 5, -40, 0},
		),
		xavNegFramed(
			"neg-c4-nslots-too-big",
			nil,
			"xfn_neg20",
			100,
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-c4-push-raw-gc",
			nil,
			"xfn_neg21",
			4,
			[]any{92, 0, 7},
			[]any{93, 0, 0},
			[]any{18, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-c4-launder-raw-add",
			nil,
			"xfn_neg22",
			4,
			[]any{20, 7},
			[]any{92, 0, 7},
			[]any{93, 0, 0},
			[]any{11, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegCase(
			"neg-c5-noalloc-gap",
			true,
			[]any{0, "xfn_neg23"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{4, 0, 0},
			[]any{20, 0},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-c6-fallthrough-eof",
			nil,
			[]any{0, "xfn_neg24"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 0, 8},
		),
		xavNegCase(
			"neg-c6-call-dead-label",
			nil,
			[]any{0, "xfn_victim"},
			[]any{4, 0, 8},
			[]any{21},
			[]any{0, ".Lsecret"},
			[]any{4, 13, 0},
			[]any{21},
			[]any{0, "xfn_neg25"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{9, ".Lsecret"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegFramed(
			"neg-h1-axpy-xmm8",
			nil,
			"xfn_neg26",
			3,
			[]any{92, 8, 7},
			[]any{9, "rt_b_f64_vec_axpy"},
			[]any{92, 0, 0},
			[]any{86, 0, 8},
		),
		xavNegCase(
			"neg-h2-user-call-rdx",
			nil,
			[]any{0, "xfn_foo"},
			[]any{4, 0, 8},
			[]any{21},
			[]any{0, "xfn_neg27"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 2, 16},
			[]any{9, "xfn_foo"},
			[]any{23, 0, 2},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase("neg-h3-r12-rewind", nil, []any{0, "xfn_neg28"}, []any{12, 12, 65536}, []any{21}),
		xavNegFramed(
			"neg-h3-r12-stale-gc",
			nil,
			"xfn_neg29",
			3,
			[]any{1, 3, 12},
			[]any{11, 3, 16},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{1, 12, 3},
		),
		xavNegCase(
			"neg-f1-unframed-gc-call",
			nil,
			[]any{0, "xfn_neg30"},
			[]any{12, 4, 8},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{11, 4, 8},
			[]any{21},
		),
		xavNegCase(
			"neg-f1-f64-at-call",
			true,
			[]any{0, "xfn_neg31$f64"},
			[]any{12, 4, 8},
			[]any{9, "rt_b_at"},
			[]any{11, 4, 8},
			[]any{21},
		),
		xavNegFramed(
			"neg-f2-rt-at-xmm0",
			nil,
			"xfn_neg32",
			3,
			[]any{92, 0, 7},
			[]any{9, "rt_b_at"},
			[]any{86, 0, 0},
		),
		xavNegFramed(
			"neg-f3-raw-imm-gc-slot",
			nil,
			"xfn_neg33",
			4,
			[]any{20, 7},
			[]any{4, 0, 5},
			[]any{3, 5, -40, 0},
			[]any{9, "rt_gc"},
		),
		xavNegFramed(
			"neg-f3-push-pop-raw-rbx",
			nil,
			"xfn_neg34",
			4,
			[]any{20, 7},
			[]any{36, 3, 1},
			[]any{18, 3},
			[]any{19, 3},
			[]any{9, "rt_gc"},
		),
		xavNegFramed(
			"neg-f3-syscall-raw-gc",
			nil,
			"xfn_neg35",
			4,
			[]any{20, 7},
			[]any{4, 0, 24},
			[]any{53},
			[]any{3, 5, -40, 0},
			[]any{9, "rt_gc"},
		),
		xavNegCase(
			"neg-f4-rt-gadget-lbl",
			nil,
			[]any{0, "xfn_neg36"},
			[]any{4, 0, 8},
			[]any{21},
			[]any{0, "rt_evil"},
			[]any{4, 13, 0},
			[]any{21},
		),
		xavNegCase(
			"neg-f4-empty-jtbl-spoof",
			nil,
			[]any{0, "xfn_neg37"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{15, 10, "xfn_other.Lctbl_0"},
			[]any{44, 0, 10, 1},
			[]any{60, 0},
		),
		xavNegFramed(
			"neg-f3-lea-r10-raw",
			nil,
			"xfn_neg38",
			4,
			[]any{20, 7},
			[]any{36, 10, 3},
			[]any{14, 3, 10, 1},
			[]any{9, "rt_gc"},
		),
		xavNegFramed(
			"neg-f3-imul-raw-imm",
			nil,
			"xfn_neg39",
			4,
			[]any{20, 7},
			[]any{4, 0, 13},
			[]any{4, 1, 5},
			[]any{36, 0, 3},
			[]any{37, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{9, "rt_gc"},
		),
		xavNegFramed(
			"neg-map-keys-xmm-clobber",
			nil,
			"xfn_neg40",
			3,
			[]any{92, 0, 7},
			[]any{9, "rt_b_map_keys"},
			[]any{86, 0, 0},
		),
		xavNegCase(
			"neg-r5-8-push-r15",
			nil,
			[]any{0, "xfn_clobber_r15_via_push"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{11, 4, 8},
			[]any{4, 0, 7992},
			[]any{18, 0},
			[]any{4, 15, 0},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-r5-8-nslots-smash",
			nil,
			[]any{0, "xfn_smash_nslots"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 4},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{20, 7},
			[]any{11, 4, 40},
			[]any{20, 999999},
			[]any{12, 4, 24},
			[]any{20, 7},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegFramed("neg-r5-8-pop-protected", nil, "xfn_pop_prot", 3, []any{19, 0}, []any{18, 0}),
		xavNegFramed(
			"neg-r5-9-corrupt-gc-ptr",
			nil,
			"xfn_corrupt_gc_ptr",
			4,
			[]any{20, 7},
			[]any{4, 0, 0},
			[]any{11, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegCase(
			"neg-r5-9-codeptr-gc",
			nil,
			[]any{0, "xfn_other"},
			[]any{4, 0, 0},
			[]any{21},
			[]any{0, "xfn_codeptr_gc"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 4},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{20, 7},
			[]any{15, 0, "xfn_other"},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-r5-9-codeptr-add4-gc",
			nil,
			[]any{0, "xfn_other2"},
			[]any{4, 0, 0},
			[]any{21},
			[]any{0, "xfn_codeptr_add4_gc"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 4},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{20, 7},
			[]any{15, 0, "xfn_other2"},
			[]any{11, 0, 4},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegFramed(
			"neg-r5-9-lea-rm-forge-gc",
			nil,
			"xfn_lea_rm_forge",
			4,
			[]any{20, 7},
			[]any{4, 0, 0},
			[]any{14, 0, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegCase(
			"neg-rev-h1-epilogue-add-rsp-rbp",
			nil,
			[]any{0, "xfn_rev_h1a"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{11, 4, 8},
			[]any{4, 0, 0},
			[]any{18, 0},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-rev-h1-preframe-pop-rbp",
			nil,
			[]any{0, "xfn_rev_h1b"},
			[]any{18, 5},
			[]any{19, 0},
			[]any{18, 0},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-rev-h2-incomplete-pro-pushi",
			nil,
			[]any{0, "xfn_rev_h2a"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{20, 1},
			[]any{18, 14},
			[]any{18, 15},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegCase(
			"neg-rev-h2-incomplete-pro-raw-push",
			nil,
			[]any{0, "xfn_rev_h2b"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 0},
			[]any{18, 15},
			[]any{2, 15, 5, -32},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegFramed(
			"neg-rev-h3-and-ri-tag-forge",
			nil,
			"xfn_rev_h3a",
			4,
			[]any{20, 7},
			[]any{4, 0, 7},
			[]any{31, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-rev-h3-not-r-tag-forge",
			nil,
			"xfn_rev_h3b",
			4,
			[]any{20, 7},
			[]any{4, 0, 8},
			[]any{62, 0},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-rev-h3-neg-nil-tag-forge",
			nil,
			"xfn_rev_h3c",
			4,
			[]any{20, 7},
			[]any{4, 0, 7},
			[]any{61, 0},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-rev-h3-sub-rr-nil-tag-forge",
			nil,
			"xfn_rev_h3d",
			4,
			[]any{20, 7},
			[]any{4, 0, 8},
			[]any{4, 1, 7},
			[]any{24, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegCase(
			"neg-rev-m2-xstr-code-fn",
			nil,
			[]any{0, "xstr_fake_code"},
			[]any{4, 0, 0},
			[]any{21},
			[]any{0, "xfn_rev_m2a"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 4},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{20, 7},
			[]any{15, 0, "xstr_fake_code"},
			[]any{11, 0, 2},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavNegFramed(
			"neg-rev-m2-xstr-local-lbl",
			nil,
			"xfn_rev_m2b",
			4,
			[]any{20, 7},
			[]any{0, "xstr_local_code"},
			[]any{15, 0, "xstr_local_code"},
			[]any{11, 0, 2},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-gcd-count-covers-uninit",
			nil,
			"xfn_neggcd1",
			3,
			[]any{12, 4, 16},
			[]any{142, 5, -8, 4},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-gcd-count-covers-stale",
			nil,
			"xfn_neggcd2",
			3,
			[]any{12, 4, 16},
			[]any{4, 0, 8},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{142, 5, -8, 4},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-gcd-count-below-roots",
			nil,
			"xfn_neggcd3",
			3,
			[]any{12, 4, 16},
			[]any{142, 5, -8, 2},
		),
		xavNegFramed("neg-gcd-count-exceeds-frame", nil, "xfn_neggcd4", 3, []any{142, 5, -8, 4}),
		xavNegFramed(
			"neg-gcd-live-slot-uncounted",
			nil,
			"xfn_neggcd5",
			3,
			[]any{12, 4, 16},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 0, 5, -40},
		),
		xavNegFramed(
			"neg-gcd-read-never-written",
			nil,
			"xfn_neggcd6",
			3,
			[]any{12, 4, 16},
			[]any{2, 0, 5, -40},
		),
		xavNegFramed(
			"neg-gcd-merge-raw-in-scanned-slot",
			nil,
			"xfn_neggcd7",
			3,
			[]any{12, 4, 16},
			[]any{142, 5, -40, 7},
			[]any{10, 7, 0},
			[]any{5, "e", ".Lgcd7"},
			[]any{142, 5, -8, 4},
			[]any{0, ".Lgcd7"},
			[]any{4, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-gcd-staged-outside-window",
			nil,
			"xfn_neggcd8",
			3,
			[]any{12, 4, 16},
			[]any{142, 5, -40, 7},
			[]any{142, 5, -48, 7},
			[]any{14, 6, 5, -48},
			[]any{4, 7, 2},
			[]any{9, "rt_b_list"},
		),
		xavNegFramed(
			"neg-gcd-count-above-limit",
			nil,
			"xfn_neggcd9",
			3,
			[]any{12, 4, 512},
			[]any{142, 5, -8, 55},
		),
		xavNegFramed(
			"neg-gcd-count-covers-raw-float",
			nil,
			"xfn_neggcd10",
			3,
			[]any{12, 4, 16},
			[]any{92, 0, 7},
			[]any{96, 4, 8, 0},
			[]any{142, 5, -8, 4},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-gcd-movss-uninit-read",
			nil,
			"xfn_neggcd11",
			3,
			[]any{12, 4, 16},
			[]any{92, 0, 7},
			[]any{115, 4, 8, 0},
			[]any{2, 0, 5, -40},
		),
		xavNegFramed(
			"neg-gcd-unaligned-movsd-uninit-read",
			nil,
			"xfn_neggcd12",
			3,
			[]any{12, 4, 16},
			[]any{92, 0, 7},
			[]any{96, 5, -44, 0},
			[]any{2, 0, 5, -48},
		),
		xavNegFramed(
			"neg-gcd-stale-movss-launder",
			nil,
			"xfn_neggcd13",
			3,
			[]any{12, 4, 16},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{3, 5, -48, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{92, 0, 0},
			[]any{115, 5, -48, 0},
			[]any{2, 1, 5, -48},
		),
		xavNegFramed(
			"neg-gcd-partial-gpr-below-window",
			nil,
			"xfn_neggcd14",
			3,
			[]any{12, 4, 16},
			[]any{4, 0, 8},
			[]any{3, 5, -40, 0},
			[]any{4, 1, 12345},
			[]any{136, 5, -40, 1},
			[]any{142, 5, -8, 4},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-gcd-unaligned-gpr-below-window",
			nil,
			"xfn_neggcd15",
			3,
			[]any{12, 4, 16},
			[]any{4, 0, 8},
			[]any{3, 5, -40, 0},
			[]any{3, 5, -48, 0},
			[]any{4, 1, 12345},
			[]any{3, 5, -44, 1},
			[]any{142, 5, -8, 5},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-n20-or-clobbered-alias",
			nil,
			"xfn_negn20a",
			4,
			[]any{20, 7},
			[]any{4, 0, 8},
			[]any{4, 6, 8},
			[]any{1, 7, 0},
			[]any{4, 7, 7},
			[]any{25, 0, 6},
			[]any{13, 0, 7},
			[]any{5, "ne", "rt_err_not_num"},
			[]any{1, 0, 7},
			[]any{23, 0, 6},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-n20-add-not-or-guard",
			nil,
			"xfn_negn20b",
			4,
			[]any{20, 7},
			[]any{4, 0, 7},
			[]any{4, 6, 8},
			[]any{1, 7, 0},
			[]any{23, 0, 6},
			[]any{13, 0, 7},
			[]any{5, "ne", "rt_err_not_num"},
			[]any{1, 0, 7},
			[]any{23, 0, 6},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-n20-wrong-edge-je",
			nil,
			"xfn_negn20c",
			4,
			[]any{20, 7},
			[]any{4, 0, 7},
			[]any{4, 6, 8},
			[]any{1, 7, 0},
			[]any{25, 0, 6},
			[]any{13, 0, 7},
			[]any{5, "e", ".Ln20c_ok"},
			[]any{1, 0, 7},
			[]any{23, 0, 6},
			[]any{3, 5, -40, 0},
			[]any{0, ".Ln20c_ok"},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
		xavNegFramed(
			"neg-n20-test-mask6-incomplete",
			nil,
			"xfn_negn20d",
			4,
			[]any{20, 7},
			[]any{4, 0, 7},
			[]any{4, 6, 8},
			[]any{1, 7, 0},
			[]any{25, 0, 6},
			[]any{13, 0, 6},
			[]any{5, "ne", "rt_err_not_num"},
			[]any{1, 0, 7},
			[]any{23, 0, 6},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
		),
	}
}

// Run a suite of negative fault-injection cases through a checked verifier callback, failing if any is accepted.
// !caps: !io
func xavRunNegCases(tests XaiNegCaseList, cnt int64, verbose any, failPfx string, checkFn XaiNegChecker) (any, any, any) {
	if (tests == nil) {
		return true, cnt, nil
	} else {
		tc := alHead(tests)
		tname := alHead(tc)
		res := checkFn(alTail(tc))
		if alTruthy(alHead(res)) {
			return nil, cnt, alCat(failPfx, tname)
		} else {
			if alTruthy(verbose) {
				print(alCat("  [OK-REJECT] ", tname, " -> ", alTail(res)))
			}
			return xavRunNegCases(alTail(tests), alWrap((cnt + 1)), verbose, failPfx, checkFn)
		}
	}
}

// Run legacy IR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
func xavRunNegTestsRtLoop(tests XaiNegCaseList, rtTbls []any, cnt int64, verbose any, logsRev XaiStrList) (any, any, any, any) {
	if (tests == nil) {
		return true, cnt, reverse(logsRev), nil
	} else {
		tc := alHead(tests)
		name := alHead(tc)
		forms := alTail(tc)
		ok, msg, _nf, _ni := xavVerifyIrFormsRt(forms, rtTbls)
		if alTruthy(ok) {
			return nil, cnt, reverse(logsRev), alCat("negative test FAILED to reject: ", name)
		} else {
			nlogs := func() any { if alTruthy(verbose) { return alCons(alCat("  [REJECT OK] ", name, ": ", msg), logsRev) }; return logsRev }()
			return xavRunNegTestsRtLoop(alTail(tests), rtTbls, alWrap((cnt + 1)), verbose, nlogs)
		}
	}
}

// Print a list of buffered diagnostic lines in canonical order.
// !caps: !io
func xavPrintLines(lines XaiStrList) any {
	if (lines == nil) {
		return nil
	} else {
		print(alHead(lines))
		return xavPrintLines(alTail(lines))
	}
}

// Run all legacy IR negative fault-injection tests via the shared checked negative-case runner.
// !caps: !io
func xavRunNegTestsLoop(tests XaiNegCaseList, cnt int64, verbose any) (any, any, any) {
	ok, ncnt, logs, err := xavRunNegTestsRtLoop(tests, xavMakeRtTables(), cnt, verbose, nil)
	xavPrintLines(logs)
	return ok, ncnt, err
}

// Return the 4 real Alien programs verified at both -O1 and -O2 during --self-test.
func xavSelfTestTargets() XaiStrPairList {
	return []any{
		alCons("verif_targets", "bench/verify/verif_targets.aln"),
		alCons("mini_alien", "bench/mini_alien.aln"),
		alCons("xa_fuzz", "tools/xa_fuzz.aln"),
		alCons("xa_stdlib", "src/xa_stdlib.aln"),
	}
}

// Dump and verify -O1 and -O2 live IR for each positive self-test target program.
// !caps: (!io !fs-ro !exec)
func xavRunPosTargetsLoop(targets XaiStrPairList, comp string, td string, totFns int64, totInsts int64, verbose any) (any, any, any, any) {
	if (targets == nil) {
		return true, totFns, totInsts, nil
	} else {
		ent := alHead(targets)
		tag := alHead(ent)
		path := alTail(ent)
		if (!alTruthy(xavFileExistsP(path))) {
			return nil, totFns, totInsts, alCat("self-test target missing: ", path)
		} else {
			ok1, msg1, nf1, ni1 := xavVerifyLispOpt(comp, path, td, alCat(tag, "_o1"), nil)
			if (ok1 == nil) {
				return nil, totFns, totInsts, alCat(path, " (-O1): ", msg1)
			} else {
				if alTruthy(verbose) {
					print(alCat("  [OK] ", path, " -O1: fns=", alStr(nf1), " insts=", alStr(ni1)))
				}
				ok2, msg2, nf2, ni2 := xavVerifyLispOpt(comp, path, td, alCat(tag, "_o2"), true)
				if (ok2 == nil) {
					return nil, totFns, totInsts, alCat(path, " (-O2): ", msg2)
				} else {
					if alTruthy(verbose) {
						print(alCat("  [OK] ", path, " -O2: fns=", alStr(nf2), " insts=", alStr(ni2)))
					}
					return xavRunPosTargetsLoop(
						alTail(targets),
						comp,
						td,
						alWrap((totFns + alWrap((nf1 + nf2)))),
						alWrap((totInsts + alWrap((ni1 + ni2)))),
						verbose,
					)
				}
			}
		}
	}
}

// Write the rt_cmp_i regression source file into `td` and return its path.
// !caps: !fs
func xavWriteCmpIReg(td string) string {
	lp := alCat(td, "/reg_cmp_i.aln")
	_w := writeFile(
		lp,
		alCat("(def leaf-le (a b) (<= a b))\n", "(def leaf-ge (a b) (>= a b))\n", "(def- f64-branch-priv ((x f64) a b) -> f64 (if (<= a b) x (f64+ x (f64 1))))\n", "(def f64-branch ((x f64) a b) -> f64 (f64-branch-priv x a b))\n"),
	)
	return lp
}

// Write the N-20 `-O2` inlined `(nth K xs)` + fixnum-guard regression source file into `td` and return its path.
// !caps: !fs
func xavWriteN20Reg(td string) string {
	lp := alCat(td, "/reg_n20.aln")
	_w := writeFile(
		lp,
		alCat("(def comb ((i i64) (n i64) (acc i64)) -> i64\n", "  (if (>= i n)\n", "    acc\n", "    (let ((xs (list 0 i)))\n", "      (comb (+ i 1) n (+ acc (+ (+ (+ i i) (+ (nth 1 xs) i)) (+ (+ i i) (+ i i))))))))\n", "(def add-nth ((xs (list i64)) (x i64)) -> i64\n", "  (let ((s (+ (nth 1 xs) x))) (+ s (length xs))))\n", "(def main () (list (comb 0 5 0) (add-nth (list 10 20) 5)))\n"),
	)
	return lp
}

// Write the N-22 AIR multi-value `(return-val (values ...))` regression source file into `td` and return its path.
// !caps: !fs
func xavWriteN22Reg(td string) string {
	lp := alCat(td, "/reg_n22.aln")
	_w := writeFile(
		lp,
		alCat("(def throw2 () (return-val (values 10 20)))\n", "(def throw3 () (return-val (values 10 20 30)))\n", "(def throw8 () (return-val (values 1 2 3 4 5 6 7 8)))\n", "(def throw-loop ((i i64) (n i64))\n", "  (if (>= i n)\n", "    (return-val (values i (+ i 1) (+ i 2)))\n", "    (if (= i 3)\n", "      (return-val (values 100 200))\n", "      (throw-loop (+ i 1) n))))\n", "(def throw-arena ((x i64))\n", "  (with-arena\n", "    (let ((xs (list x (+ x 1))))\n", "      (return-val (values (car xs) (car (cdr xs)))))))\n", "(def main ()\n", "  (list\n", "    (mv-let (a b) (catch-return (throw2)) (list a b))\n", "    (mv-let (a b c) (catch-return (throw3)) (list a b c))\n", "    (mv-let (a b c d e f g h) (catch-return (throw8)) (list a b c d e f g h))\n", "    (mv-let (a b) (catch-return (throw-loop 0 5)) (list a b))\n", "    (mv-let (a b c) (catch-return (throw-loop 4 6)) (list a b c))\n", "    (mv-let (a b) (catch-return (throw-arena 41)) (list a b))))\n"),
	)
	return lp
}

// Regression check ensuring rt_cmp_i register-preservation paths verify cleanly at -O1 and -O2.
// !caps: (!io !fs !exec)
func xavRunCmpIReg(comp string, td string) (any, any, any, any) {
	lp := xavWriteCmpIReg(td)
	ok1, m1, nf1, ni1 := xavVerifyLispOpt(comp, lp, td, "reg_cmp_i_o1", nil)
	if (ok1 == nil) {
		return nil, alCat("reg_cmp_i -O1: ", m1), 0, 0
	} else {
		ok2, m2, nf2, ni2 := xavVerifyLispOpt(comp, lp, td, "reg_cmp_i_o2", true)
		if (ok2 == nil) {
			return nil, alCat("reg_cmp_i -O2: ", m2), 0, 0
		} else {
			return true, "OK", alWrap((nf1 + nf2)), alWrap((ni1 + ni2))
		}
	}
}

// Normalize symbol/string identifier to lowercase string (nil for non-ident)
func xavAirId(x any) any {
	if symbolp(x) {
		return alStr(x)
	} else if stringp(x) {
		return stringDowncase(x)
	} else {
		return nil
	}
}

// Recognized AIR block terminators
func xavAirTermOpP(op any) bool {
	return (stringp(op) &&
		(alEqual(op, "jump") ||
			alEqual(op, "br") ||
			alEqual(op, "switch") ||
			alEqual(op, "ret") ||
			alEqual(op, "tailcall") ||
			alEqual(op, "tailcall.u") ||
			alEqual(op, "tailcall.clo") ||
			alEqual(op, "tailcall.rt") ||
			alEqual(op, "h.catch-ret") ||
			alEqual(op, "trap") ||
			alEqual(op, "unreachable")))
}

// Tail clauses emitted at end of instructions / terminators by xa-air-print-mod
func xavAirTailClauseP(x any) bool {
	return alAnd(
		pairp(x),
		func() any {
			return func() any {
				h := xavAirId(alHead(x))
				return ((!(h == nil)) &&
					(alEqual(h, "facts") ||
						alEqual(h, "src") ||
						alEqual(h, "ord") ||
						alEqual(h, "reuse") ||
						alEqual(h, "cap") ||
						alEqual(h, "eff") ||
						alEqual(h, "attr") ||
						alEqual(h, "attrs")))
			}()
		},
	)
}

// Verify every element of a list of AIR clauses or subforms is either atomic or a proper list.
func xavAirClausesProperP(cls any) bool {
	if (cls == nil) {
		return true
	} else if (!pairp(cls)) {
		return nil
	} else if (pairp(alHead(cls)) && (xavListLen(alHead(cls)) < 0)) {
		return nil
	} else {
		return xavAirClausesProperP(alTail(cls))
	}
}

// Strip trailing (facts ...) / (src ...) / (attr ...) clauses, returning (values ok-p core-args clauses err).
func xavAirSplitClausesLoop(xs any, args []any, cls []any) any {
	if (xs == nil) {
		return alValues(true, reverse(args), reverse(cls), nil)
	} else if (!pairp(xs)) {
		return alValues(nil, nil, nil, "malformed AIR instruction (dotted tail)")
	} else {
		x := alHead(xs)
		if alTruthy(xavAirTailClauseP(x)) {
			if ((xavListLen(x) < 1) || (!alTruthy(xavAirClausesProperP(alTail(x))))) {
				return alValues(nil, nil, nil, "malformed AIR tail clause (dotted tail)")
			} else {
				return xavAirSplitClausesLoop(alTail(xs), args, alCons(x, cls))
			}
		} else if (pairp(x) &&
			(alEqual(xavAirId(alHead(x)), "blk") || alEqual(xavAirId(alHead(x)), "default")) &&
			(xavListLen(x) < 2)) {
			return alValues(nil, nil, nil, "malformed AIR block/default operand (dotted tail)")
		} else {
			return xavAirSplitClausesLoop(alTail(xs), alCons(x, args), cls)
		}
	}
}

// Check whether clause list contains (attr key val) or bare key inside (attrs ...).
func xavAirClausesHasAttrP(cls any, key string) bool {
	if (!pairp(cls)) {
		return nil
	} else {
		c := alHead(cls)
		h := func() any { if pairp(c) { return xavAirId(alHead(c)) }; return nil }()
		if (alEqual(h, "attr") && pairp(alTail(c)) && alEqual(xavAirId(nth(1, c)), key)) {
			if pairp(alTail(alTail(c))) {
				return (!(nth(2, c) == nil))
			} else {
				return true
			}
		} else if (alEqual(h, "attrs") && pairp(alTail(c))) {
			if alTruthy(xavAirListHasIdP(alTail(c), key)) {
				return true
			} else {
				return xavAirClausesHasAttrP(alTail(cls), key)
			}
		} else {
			return xavAirClausesHasAttrP(alTail(cls), key)
		}
	}
}

// Check whether an AIR attribute list contains `key` as a bare flag or as a truthy `(key val)` pair.
func xavAirListHasIdP(xs any, key string) bool {
	if (!pairp(xs)) {
		return nil
	} else if alEqual(xavAirId(alHead(xs)), key) {
		return true
	} else if (pairp(alHead(xs)) && alEqual(xavAirId(alHead(alHead(xs))), key)) {
		if pairp(alTail(alHead(xs))) {
			return (!(nth(1, alHead(xs)) == nil))
		} else {
			return true
		}
	} else {
		return xavAirListHasIdP(alTail(xs), key)
	}
}

// Extract effect names from function attrs list ((effects ...) ...).
func xavAirFnHasAllocEffP(attrs any) bool {
	if (!pairp(attrs)) {
		return nil
	} else {
		a := alHead(attrs)
		h := func() any { if pairp(a) { return xavAirId(alHead(a)) }; return nil }()
		if alEqual(h, "effects") {
			return alOr(
				xavAirListHasIdP(alTail(a), "alloc"),
				func() any {
					return alOr(
						xavAirListHasIdP(alTail(a), "move"),
						func() any {
							return xavAirListHasIdP(alTail(a), "hp")
						},
					)
				},
			)
		} else {
			return xavAirFnHasAllocEffP(alTail(attrs))
		}
	}
}

// Parse type form -> canonical string ("ptr", "val", "i64", ..., or "vec")
func xavAirTypeStr(ty any) string {
	if symbolp(ty) {
		return alStr(ty)
	} else if stringp(ty) {
		return stringDowncase(ty)
	} else if (pairp(ty) && (alEqual(xavAirId(alHead(ty)), "v") || alEqual(xavAirId(alHead(ty)), "vec"))) {
		return "vec"
	} else {
		return "unknown"
	}
}

// Parse parameter list ((name ty ...) ...) -> (values ok-p ((name . ty-str) ...) err)
func xavAirParseParamsLoop(ps any, acc XaiStrPairList) any {
	if (ps == nil) {
		return alValues(true, reverse(acc), nil)
	} else if (!pairp(ps)) {
		return alValues(nil, nil, "malformed AIR parameter list (dotted tail)")
	} else {
		p := alHead(ps)
		if (symbolp(p) && (!(p == nil)) && (!(alEq(p, true)))) {
			return xavAirParseParamsLoop(alTail(ps), alCons(alCons(alStr(p), "val"), acc))
		} else if (pairp(p) && (xavListLen(p) >= 2)) {
			nm := xavAirId(nth(0, p))
			if ((nm == nil) || alEqual(nm, "t")) {
				return alValues(nil, nil, "invalid AIR parameter name")
			} else {
				return xavAirParseParamsLoop(alTail(ps), alCons(alCons(nm, xavAirTypeStr(nth(1, p))), acc))
			}
		} else {
			return alValues(nil, nil, "malformed AIR parameter")
		}
	}
}

// Parse instruction destination spec: either (v ty ...) or ((v1 t1 ...) (v2 t2 ...) ...)
func xavAirParseDsts(dspec any) any {
	if (!pairp(dspec)) {
		return alValues(nil, nil, "malformed '=' destination")
	} else if pairp(alHead(dspec)) {
		return xavAirParseParamsLoop(dspec, nil)
	} else {
		if (xavListLen(dspec) < 2) {
			return alValues(nil, nil, "malformed single '=' destination")
		} else {
			nm := xavAirId(nth(0, dspec))
			if ((nm == nil) || alEqual(nm, "t")) {
				return alValues(nil, nil, "invalid '=' destination name")
			} else {
				return alValues(true, []any{alCons(nm, xavAirTypeStr(nth(1, dspec)))}, nil)
			}
		}
	}
}

// Parse a single AIR instruction form -> (values ok-p (list dsts op args clauses) err)
func xavAirParseInst(form any) (any, any, any) {
	if ((!pairp(form)) || (xavListLen(form) < 1)) {
		return nil, nil, "AIR instruction is not a proper list"
	} else {
		hd := xavAirId(alHead(form))
		if alEqual(hd, "=") {
			if (xavListLen(form) < 3) {
				return nil, nil, "malformed '=' instruction"
			} else {
				okD, dsts, errD := xavAirParseDsts(nth(1, form))
				if (okD == nil) {
					return nil, nil, errD
				} else {
					rhs := nth(2, form)
					tcls := alTail(alTail(alTail(form)))
					if ((!pairp(rhs)) || (xavListLen(rhs) < 1)) {
						return nil, nil, "malformed '=' RHS"
					} else if (!alTruthy(xavAirClausesProperP(tcls))) {
						return nil, nil, "malformed '=' trailing clause (dotted tail)"
					} else {
						op := xavAirId(alHead(rhs))
						if (op == nil) {
							return nil, nil, "missing op in '=' RHS"
						} else {
							okS, args, cls0, errS := xavAirSplitClausesLoop(alTail(rhs), nil, nil)
							if (okS == nil) {
								return nil, nil, errS
							} else {
								return true, []any{dsts, op, args, xavAppendFast(cls0, tcls)}, nil
							}
						}
					}
				}
			}
		} else if (hd == nil) {
			return nil, nil, "missing op in AIR instruction"
		} else {
			okS, args, cls, errS := xavAirSplitClausesLoop(alTail(form), nil, nil)
			if (okS == nil) {
				return nil, nil, errS
			} else {
				return true, []any{nil, hd, args, cls}, nil
			}
		}
	}
}

// Parse block-ref in br/switch: bare sym or (bname arg...) -> (values ok-p (cons bname args) err)
func xavAirParseBlkRef(x any) any {
	if (symbolp(x) && (!(x == nil)) && (!(alEq(x, true)))) {
		return alValues(true, alCons(alStr(x), nil), nil)
	} else if (pairp(x) && (xavListLen(x) >= 1) && (!(xavAirId(alHead(x)) == nil))) {
		return alValues(true, alCons(xavAirId(alHead(x)), alTail(x)), nil)
	} else {
		return alValues(nil, nil, "malformed block reference")
	}
}

// Extract all SSA variable names (strings) referenced by a single AIR operand
func xavAirOpndVars(x any, acc XaiStrList) XaiStrList {
	if ((x == nil) || alEq(x, true) || numberp(x) || stringp(x)) {
		return acc
	} else if symbolp(x) {
		return alCons(alStr(x), acc)
	} else if pairp(x) {
		h := xavAirId(alHead(x))
		if (alEqual(h, "i") ||
			alEqual(h, "f") ||
			alEqual(h, "sym") ||
			alEqual(h, "str") ||
			alEqual(h, "data") ||
			alEqual(h, "type") ||
			alEqual(h, "kind") ||
			alEqual(h, "fact") ||
			alEqual(h, "facts") ||
			alEqual(h, "src") ||
			alEqual(h, "ord") ||
			alEqual(h, "reuse") ||
			alEqual(h, "cap") ||
			alEqual(h, "eff") ||
			alEqual(h, "attr") ||
			alEqual(h, "attrs")) {
			return acc
		} else if alEqual(h, "blk") {
			if (pairp(alTail(x)) && pairp(alTail(alTail(x)))) {
				return xavAirOpndsVarsLoop(alTail(alTail(x)), acc)
			} else {
				return acc
			}
		} else if alEqual(h, "default") {
			if (pairp(alTail(x)) && pairp(nth(1, x))) {
				return xavAirOpndsVarsLoop(alTail(nth(1, x)), acc)
			} else {
				return acc
			}
		} else {
			return acc
		}
	} else {
		return acc
	}
}

// Collect all SSA value-variable names referenced across a list of AIR instruction operands into `acc`.
func xavAirOpndsVarsLoop(xs any, acc XaiStrList) XaiStrList {
	if (!pairp(xs)) {
		return acc
	} else {
		return xavAirOpndsVarsLoop(alTail(xs), xavAirOpndVars(alHead(xs), acc))
	}
}

// Extract all (blk bname arg...) handler/branch block refs embedded in instruction args
func xavAirCollectBlkOpndsLoop(args any, acc []struct{ Head string; Tail []any }) []struct{ Head string; Tail []any } {
	if (!pairp(args)) {
		return reverse(acc)
	} else {
		x := alHead(args)
		if (pairp(x) && alEqual(xavAirId(alHead(x)), "blk") && (xavListLen(x) >= 2)) {
			bn := xavAirId(nth(1, x))
			return xavAirCollectBlkOpndsLoop(
				alTail(args),
				func() any { if (bn == nil) { return acc }; return alCons(alCons(bn, alTail(alTail(x))), acc) }(),
			)
		} else {
			return xavAirCollectBlkOpndsLoop(alTail(args), acc)
		}
	}
}

// Extract switch arm targets: ((k1 tgt1) ...) -> (values ok-p ((bname . args) ...) err)
func xavAirParseSwArms(arms any, acc any) any {
	if (arms == nil) {
		return alValues(true, reverse(acc), nil)
	} else if (!pairp(arms)) {
		return alValues(nil, nil, "malformed switch arms list (dotted tail)")
	} else {
		a := alHead(arms)
		if (!(pairp(a) && (xavListLen(a) == 2))) {
			return alValues(nil, nil, "malformed switch arm")
		} else {
			okR, bref, errR := xavAirParseBlkRef(nth(1, a))
			if (okR == nil) {
				return alValues(nil, nil, errR)
			} else {
				return xavAirParseSwArms(alTail(arms), alCons(bref, acc))
			}
		}
	}
}

// Extract terminator CFG targets and value operands:
// Returns (values ok-p targets-list val-vars err)
// where targets-list is list of (cons bname arg-list)
func xavAirTermInfo(term any) any {
	op := nth(1, term)
	args := nth(2, term)
	if alEqual(op, "jump") {
		if (args == nil) {
			return alValues(nil, nil, nil, "jump missing target block")
		} else {
			bn := xavAirId(alHead(args))
			bargs := alTail(args)
			if (bn == nil) {
				return alValues(nil, nil, nil, "jump target must be block name")
			} else {
				return alValues(true, []any{alCons(bn, bargs)}, xavAirOpndsVarsLoop(bargs, nil), nil)
			}
		}
	} else if alEqual(op, "br") {
		if (!(xavListLen(args) == 3)) {
			return alValues(nil, nil, nil, "br requires (br cond then-tgt else-tgt)")
		} else {
			ok1, r1, e1 := xavAirParseBlkRef(nth(1, args))
			if (ok1 == nil) {
				return alValues(nil, nil, nil, alCat("br then target: ", e1))
			} else {
				ok2, r2, e2 := xavAirParseBlkRef(nth(2, args))
				if (ok2 == nil) {
					return alValues(nil, nil, nil, alCat("br else target: ", e2))
				} else {
					v0 := xavAirOpndVars(nth(0, args), nil)
					v1 := xavAirOpndsVarsLoop(alTail(r1), v0)
					v2 := xavAirOpndsVarsLoop(alTail(r2), v1)
					return alValues(true, []any{r1, r2}, v2, nil)
				}
			}
		}
	} else if alEqual(op, "switch") {
		if (xavListLen(args) < 3) {
			return alValues(nil, nil, nil, "switch requires val, arms, and default")
		} else {
			valOp := nth(0, args)
			armsForm := nth(1, args)
			defForm := nth(2, args)
			if (!(pairp(defForm) && alEqual(xavAirId(alHead(defForm)), "default") && pairp(alTail(defForm)))) {
				return alValues(nil, nil, nil, "switch missing (default <blk>)")
			} else {
				okA, arefs, errA := func() any { if (armsForm == nil) { return alValues(true, nil, nil) }; return xavAirParseSwArms(armsForm, nil) }()
				if (okA == nil) {
					return alValues(nil, nil, nil, errA)
				} else {
					okD, dref, errD := xavAirParseBlkRef(nth(1, defForm))
					if (okD == nil) {
						return alValues(nil, nil, nil, alCat("switch default target: ", errD))
					} else {
						tgts := alCons(dref, arefs)
						v0 := xavAirOpndVars(valOp, nil)
						vs := xavAirCollectTgtsVars(tgts, v0)
						return alValues(true, tgts, vs, nil)
					}
				}
			}
		}
	} else if (alEqual(op, "ret") ||
		alEqual(op, "tailcall") ||
		alEqual(op, "tailcall.u") ||
		alEqual(op, "tailcall.clo") ||
		alEqual(op, "tailcall.rt") ||
		alEqual(op, "h.catch-ret") ||
		alEqual(op, "trap") ||
		alEqual(op, "unreachable")) {
		return alValues(true, nil, xavAirOpndsVarsLoop(args, nil), nil)
	} else {
		return alValues(nil, nil, nil, alCat("invalid terminator op: ", op))
	}
}

// Collect all SSA argument variables passed along a terminator's list of `(target-block . args)` jump edges.
func xavAirCollectTgtsVars(tgts []struct{ Head string; Tail []any }, acc XaiStrList) XaiStrList {
	if (tgts == nil) {
		return acc
	} else {
		return xavAirCollectTgtsVars(alTail(tgts), xavAirOpndsVarsLoop(alTail(alHead(tgts)), acc))
	}
}

// Parse all blocks of a function:
// Returns (values ok-p blks-list bname->id bname->arity err)
// Each parsed block is: (list bid bname bparams insts-list term)
func xavAirParseBlkBody(forms any, instsAcc []any, fnName string, bname string) any {
	if (forms == nil) {
		return alValues(nil, nil, nil, alCat(fnName, "/", bname, ": empty block missing terminator"))
	} else if (!pairp(forms)) {
		return alValues(nil, nil, nil, alCat(fnName, "/", bname, ": malformed block body (dotted tail)"))
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		okI, pi, errI := xavAirParseInst(f)
		if (okI == nil) {
			return alValues(nil, nil, nil, alCat(fnName, "/", bname, ": ", errI))
		} else {
			op := nth(1, pi)
			hasDsts := (!(nth(0, pi) == nil))
			if (rem == nil) {
				if (alTruthy(hasDsts) || (!alTruthy(xavAirTermOpP(op)))) {
					return alValues(nil, nil, nil, alCat(fnName, "/", bname, ": block does not end in a valid terminator (got ", op, ")"))
				} else {
					return alValues(true, reverse(instsAcc), pi, nil)
				}
			} else if (!pairp(rem)) {
				return alValues(nil, nil, nil, alCat(fnName, "/", bname, ": malformed block body (dotted tail)"))
			} else if ((!alTruthy(hasDsts)) && alTruthy(xavAirTermOpP(op))) {
				return alValues(nil, nil, nil, alCat(fnName, "/", bname, ": terminator '", op, "' in middle of block"))
			} else {
				return xavAirParseBlkBody(rem, alCons(pi, instsAcc), fnName, bname)
			}
		}
	}
}

// Return true when a block's `(attrs ...)` clause list contains the `handler` attribute.
func xavAirBattrsHasHandlerP(xs []any) bool {
	if (xs == nil) {
		return nil
	} else if alTruthy(func() any {
		a := alHead(xs)
		return (alEqual(xavAirId(a), "handler") || (pairp(a) && alEqual(xavAirId(alHead(a)), "handler")))
	}()) {
		return true
	} else {
		return xavAirBattrsHasHandlerP(alTail(xs))
	}
}

// Return true when every parsed block parameter `(name . ty-str)` has type `"val"`.
func xavAirAllValParamsP(ps XaiStrPairList) bool {
	if (ps == nil) {
		return true
	} else if alEqual(alTail(alHead(ps)), "val") {
		return xavAirAllValParamsP(alTail(ps))
	} else {
		return nil
	}
}

// Parse an AIR function's `(block <name> (<params>...) ...)` list, rejecting duplicate names or empty functions
// while populating block ID, arity, and `(is-handler . all-val-p)` metadata maps.
func xavAirParseBlocksLoop(forms any, bid int64, blks []any, b2i XaiStrIntMap, b2a XaiStrIntMap, b2h XaiBlkMetaMap, fnName string) any {
	if (forms == nil) {
		if (bid == 0) {
			return alValues(nil, nil, nil, nil, nil, alCat(fnName, ": function has zero blocks"))
		} else {
			return alValues(true, reverse(blks), b2i, b2a, b2h, nil)
		}
	} else if (!pairp(forms)) {
		return alValues(nil, nil, nil, nil, nil, alCat(fnName, ": malformed block list (dotted tail)"))
	} else {
		f := alHead(forms)
		if (!(pairp(f) && alEqual(xavAirId(alHead(f)), "block") && (xavListLen(f) >= 3))) {
			return alValues(nil, nil, nil, nil, nil, alCat(fnName, ": expected (block <name> (<params>...) ...)"))
		} else {
			bname := xavAirId(nth(1, f))
			pform := nth(2, f)
			body0 := alTail(alTail(alTail(f)))
			if (bname == nil) {
				return alValues(nil, nil, nil, nil, nil, alCat(fnName, ": invalid block name"))
			} else if alHas(b2i, bname) {
				return alValues(nil, nil, nil, nil, nil, alCat(fnName, ": duplicate block name ", bname))
			} else {
				okP, bparams, errP := func() any { if (pform == nil) { return alValues(true, nil, nil) }; return xavAirParseParamsLoop(pform, nil) }()
				if (okP == nil) {
					return alValues(nil, nil, nil, nil, nil, alCat(fnName, "/", bname, ": ", errP))
				} else {
					hasBattrs := (pairp(body0) && pairp(alHead(body0)) && alEqual(xavAirId(alHead(alHead(body0))), "attrs"))
					if (alTruthy(hasBattrs) &&
						((xavListLen(alHead(body0)) < 1) || (!alTruthy(xavAirClausesProperP(alTail(alHead(body0))))))) {
						return alValues(nil, nil, nil, nil, nil, alCat(fnName, "/", bname, ": malformed block (attrs ...)"))
					} else {
						isHnd := func() any { if alTruthy(hasBattrs) { return xavAirBattrsHasHandlerP(alTail(alHead(body0))) }; return nil }()
						allVal := xavAirAllValParamsP(bparams)
						body := func() any { if alTruthy(hasBattrs) { return alTail(body0) }; return body0 }()
						okB, insts, term, errB := xavAirParseBlkBody(body, nil, fnName, bname)
						if (okB == nil) {
							return alValues(nil, nil, nil, nil, nil, errB)
						} else {
							return xavAirParseBlocksLoop(
								alTail(forms),
								alWrap((bid + 1)),
								alCons([]any{bid, bname, bparams, insts, term}, blks),
								alPut(b2i, bname, bid),
								alPut(b2a, bname, xavListLen(bparams)),
								alPut(b2h, bname, alCons(isHnd, allVal)),
								fnName,
							)
						}
					}
				}
			}
		}
	}
}

// Check all block targets in a block (terminator or embedded `(blk ...)` ops) & build succs/preds.
// When `allow-omit-p` is true (`h.catch.enter` handler targets), the target must carry `(attrs handler)`
// and an empty argument list is accepted only when every target block parameter has type `val`.
func xavAirCheckTgtList(tgts []struct{ Head string; Tail []any }, b2i XaiStrIntMap, b2a XaiStrIntMap, b2h XaiBlkMetaMap, fnName string, bname string, allowOmitP bool, succsAcc XaiIntList) (any, any, any) {
	if (tgts == nil) {
		return true, reverse(succsAcc), nil
	} else {
		t1 := alHead(tgts)
		tn := alHead(t1)
		targs := alTail(t1)
		if (!(alHas(b2i, tn))) {
			return nil, nil, alCat(fnName, "/", bname, ": branch/jump to non-existent block '", tn, "'")
		} else {
			hm := alMapGetOr(b2h, tn, alCons(nil, nil))
			if (alTruthy(allowOmitP) && (!alTruthy(alHead(hm)))) {
				return nil, nil, alCat(fnName, "/", bname, ": h.catch.enter target '", tn, "' must carry (attrs handler)")
			} else if ((!(alTruthy(allowOmitP) && (targs == nil) && alTruthy(alTail(hm)))) &&
				(!(xavListLen(targs) == alGet(b2a, tn)))) {
				return nil, nil, alCat(fnName, "/", bname, ": block arg arity mismatch to '", tn, "' (got ", alStr(xavListLen(targs)), ", want ", alStr(alGet(b2a, tn)), ")")
			} else {
				return xavAirCheckTgtList(
					alTail(tgts),
					b2i,
					b2a,
					b2h,
					fnName,
					bname,
					allowOmitP,
					alCons(alGet(b2i, tn), succsAcc),
				)
			}
		}
	}
}

// Extract all block-reference operands (e.g. exception/catch handler targets) embedded inside a block's non-terminator instructions.
func xavAirCollectInstBlkRefs(insts []any, acc []struct{ Head string; Tail []any }) []struct{ Head string; Tail []any } {
	if (insts == nil) {
		return acc
	} else {
		return xavAirCollectInstBlkRefs(
			alTail(insts),
			xavAppendFast(xavAirCollectBlkOpndsLoop(nth(2, alHead(insts)), nil), acc),
		)
	}
}

// Partition embedded `(blk ...)` operands in non-terminator instructions into `(catch-targets . other-targets)`.
func xavAirPartitionInstBlkRefs(insts []any, hacc []struct{ Head string; Tail []any }, oacc []struct{ Head string; Tail []any }) struct{ Head []struct{ Head string; Tail []any }; Tail []struct{ Head string; Tail []any } } {
	if (insts == nil) {
		return alCons(hacc, oacc)
	} else {
		ins := alHead(insts)
		op := nth(1, ins)
		refs := xavAirCollectBlkOpndsLoop(nth(2, ins), nil)
		if alEqual(op, "h.catch.enter") {
			return xavAirPartitionInstBlkRefs(alTail(insts), xavAppendFast(refs, hacc), oacc)
		} else {
			return xavAirPartitionInstBlkRefs(alTail(insts), hacc, xavAppendFast(refs, oacc))
		}
	}
}

// Validate every block's terminator and instruction block-references against `b2i`/`b2a`/`b2h` and build the CFG successor and predecessor maps.
func xavAirBuildCfgLoop(blks []any, b2i XaiStrIntMap, b2a XaiStrIntMap, b2h XaiBlkMetaMap, fnName string, succsM XaiIntListMap, predsM XaiIntListMap) (any, any, any, any) {
	if (blks == nil) {
		return true, succsM, predsM, nil
	} else {
		blk := alHead(blks)
		bid := nth(0, blk)
		bname := nth(1, blk)
		insts := nth(3, blk)
		term := nth(4, blk)
		okT, ttgts, _tv, errT := xavAirTermInfo(term)
		if (okT == nil) {
			return nil, succsM, predsM, alCat(fnName, "/", bname, ": ", errT)
		} else {
			irefs := xavAirPartitionInstBlkRefs(insts, nil, nil)
			htgts := alHead(irefs)
			otgts := alTail(irefs)
			okS, sids1, errS := xavAirCheckTgtList(xavAppendFast(ttgts, otgts), b2i, b2a, b2h, fnName, bname, nil, nil)
			if (okS == nil) {
				return nil, succsM, predsM, errS
			} else {
				okH, sids2, errH := xavAirCheckTgtList(htgts, b2i, b2a, b2h, fnName, bname, true, nil)
				if (okH == nil) {
					return nil, succsM, predsM, errH
				} else {
					sids := xavAppendFast(sids1, sids2)
					pm2 := xavAirAddPreds(sids, bid, predsM)
					return xavAirBuildCfgLoop(alTail(blks), b2i, b2a, b2h, fnName, alPut(succsM, bid, sids), pm2)
				}
			}
		}
	}
}

// Record `from-b` as a CFG predecessor for each successor block ID in `sids`.
func xavAirAddPreds(sids XaiIntList, fromB int64, predsM XaiIntListMap) XaiIntListMap {
	if (sids == nil) {
		return predsM
	} else {
		sb := alHead(sids)
		cur := alMapGetOr(predsM, sb, nil)
		return xavAirAddPreds(alTail(sids), fromB, alPut(predsM, sb, alCons(fromB, cur)))
	}
}

// Reachability BFS/DFS from entry block 0
func xavAirReachLoop(wl XaiIntList, succsM XaiIntListMap, seen XaiIntSet) XaiIntSet {
	if (wl == nil) {
		return seen
	} else {
		b := alHead(wl)
		rem := alTail(wl)
		if alHas(seen, b) {
			return xavAirReachLoop(rem, succsM, seen)
		} else {
			return xavAirReachLoop(xavAppendFast(alMapGetOr(succsM, b, nil), rem), succsM, alPut(seen, b, true))
		}
	}
}

// Remove keys absent from the other dominator set, reusing unchanged trie nodes.
func xavAirInterKeys(ks XaiIntList, b XaiIntSet, acc XaiIntSet) XaiIntSet {
	if (ks == nil) {
		return acc
	} else {
		key := alHead(ks)
		return xavAirInterKeys(
			alTail(ks),
			b,
			func() any { if alHas(b, key) { return acc }; return alDel(acc, key) }(),
		)
	}
}

// Intersect the smaller dominator set with the larger one without rebuilding it.
func xavAirMapInter(a XaiIntSet, b XaiIntSet) XaiIntSet {
	if alEq(a, b) {
		return a
	} else if (alLen(a) <= alLen(b)) {
		return xavAirInterKeys(mapKeys(a), b, a)
	} else {
		return xavAirInterKeys(mapKeys(b), a, b)
	}
}

// Initialize dominator sets for iterative dataflow: `{0}` for the entry block and the full reachable block set for all other blocks.
func xavAirInitDomLoop(rblks XaiIntList, allReach XaiIntSet, domM XaiDomMap) XaiDomMap {
	if (rblks == nil) {
		return domM
	} else {
		b := alHead(rblks)
		return xavAirInitDomLoop(
			alTail(rblks),
			allReach,
			alPut(domM, b, func() any { if (b == 0) { return alPut(map[any]any{}, 0, true) }; return allReach }()),
		)
	}
}

// Intersect the current dominator sets of all reachable predecessors of a block during dominator analysis.
func xavAirInterPreds(preds XaiIntList, reach XaiIntSet, domM XaiDomMap, acc any) any {
	if (preds == nil) {
		return acc
	} else {
		p := alHead(preds)
		if (!(alHas(reach, p))) {
			return xavAirInterPreds(alTail(preds), reach, domM, acc)
		} else {
			dp := alGet(domM, p)
			return xavAirInterPreds(
				alTail(preds),
				reach,
				domM,
				func() any { if (acc == nil) { return dp }; return xavAirMapInter(acc, dp) }(),
			)
		}
	}
}

// Run one iterative dominator update pass over reachable blocks in RPO order and report whether any block's dominator set shrank.
func xavAirDomPass(rblks XaiIntList, reach XaiIntSet, predsM XaiIntListMap, domM XaiDomMap, changed bool) (any, any) {
	if (rblks == nil) {
		return domM, changed
	} else {
		b := alHead(rblks)
		if (b == 0) {
			return xavAirDomPass(alTail(rblks), reach, predsM, domM, changed)
		} else {
			inter := xavAirInterPreds(alMapGetOr(predsM, b, nil), reach, domM, nil)
			nd := alPut(func() any { if (inter == nil) { return map[any]any{} }; return inter }(), b, true)
			od := alGet(domM, b)
			if alTruthy(xavSetEqP(od, nd)) {
				return xavAirDomPass(alTail(rblks), reach, predsM, domM, changed)
			} else {
				return xavAirDomPass(alTail(rblks), reach, predsM, alPut(domM, b, nd), true)
			}
		}
	}
}

// Iterative DFS to compute Reverse Postorder (RPO) over reachable blocks from entry 0.
// Stack frame: (cons bid succs-rem). Returns (values rpo-list reach-map).
func xavAirRpoLoop(stk []XaiRpoFrame, succsM XaiIntListMap, vis XaiIntSet, po XaiIntList) (any, any) {
	if (stk == nil) {
		return po, vis
	} else {
		top := alHead(stk)
		b := alHead(top)
		srem := alTail(top)
		if (srem == nil) {
			return xavAirRpoLoop(alTail(stk), succsM, vis, alCons(b, po))
		} else {
			s := alHead(srem)
			stk1 := alCons(alCons(b, alTail(srem)), alTail(stk))
			if alHas(vis, s) {
				return xavAirRpoLoop(stk1, succsM, vis, po)
			} else {
				return xavAirRpoLoop(
					alCons(alCons(s, alMapGetOr(succsM, s, nil)), stk1),
					succsM,
					alPut(vis, s, true),
					po,
				)
			}
		}
	}
}

// Iterate `xav-air-dom-pass` until the AIR CFG dominator sets converge or fail closed if the iteration bound is exhausted.
func xavAirDomFixpt(rpo XaiIntList, reach XaiIntSet, predsM XaiIntListMap, domM XaiDomMap, iters int64, fnName string) (any, any, any) {
	if (iters <= 0) {
		return nil, domM, alCat(fnName, ": AIR dominator fixed-point did not converge")
	} else {
		dm2, ch := xavAirDomPass(rpo, reach, predsM, domM, nil)
		if (ch == nil) {
			return true, dm2, nil
		} else {
			return xavAirDomFixpt(rpo, reach, predsM, dm2, alWrap((iters - 1)), fnName)
		}
	}
}

// Collect SSA defs across the function & reject duplicate defs.
// Entry block params may mirror function params (exact same names).
// Returns (values ok-p def-blk def-pos val-ty err)
func xavAirRegDefsLoop(defs XaiStrPairList, bid int64, pos int64, defBlk XaiStrIntMap, defPos XaiStrIntMap, valTy XaiStrStrMap, fnName string, allowDupM XaiStrSet) (any, any, any, any, any) {
	if (defs == nil) {
		return true, defBlk, defPos, valTy, nil
	} else {
		d := alHead(defs)
		nm := alHead(d)
		ty := alTail(d)
		if (alHas(defBlk, nm) && (!(alHas(allowDupM, nm)))) {
			return nil, defBlk, defPos, valTy, alCat(fnName, ": duplicate SSA definition of '", nm, "'")
		} else {
			return xavAirRegDefsLoop(
				alTail(defs),
				bid,
				pos,
				alPut(defBlk, nm, bid),
				alPut(defPos, nm, pos),
				alPut(valTy, nm, ty),
				fnName,
				allowDupM,
			)
		}
	}
}

// Register every instruction destination in a block into the SSA definition block/position/type maps, rejecting duplicate SSA definitions.
func xavAirRegInstsDefs(insts []any, bid int64, idx int64, defBlk XaiStrIntMap, defPos XaiStrIntMap, valTy XaiStrStrMap, fnName string) (any, any, any, any, any) {
	if (insts == nil) {
		return true, defBlk, defPos, valTy, nil
	} else {
		dsts := nth(0, alHead(insts))
		ok, db, dp, vt, err := xavAirRegDefsLoop(dsts, bid, idx, defBlk, defPos, valTy, fnName, map[any]any{})
		if (ok == nil) {
			return nil, db, dp, vt, err
		} else {
			return xavAirRegInstsDefs(alTail(insts), bid, alWrap((idx + 1)), db, dp, vt, fnName)
		}
	}
}

// Register all block-parameter and instruction SSA definitions across a function (allowing entry block params to match function params).
func xavAirCollectAllDefs(blks []any, fnParamsM XaiStrSet, defBlk XaiStrIntMap, defPos XaiStrIntMap, valTy XaiStrStrMap, fnName string) (any, any, any, any, any) {
	if (blks == nil) {
		return true, defBlk, defPos, valTy, nil
	} else {
		blk := alHead(blks)
		bid := nth(0, blk)
		bparams := nth(2, blk)
		insts := nth(3, blk)
		allowM := func() any { if (bid == 0) { return fnParamsM }; return map[any]any{} }()
		ok1, db1, dp1, vt1, e1 := xavAirRegDefsLoop(bparams, bid, -1, defBlk, defPos, valTy, fnName, allowM)
		if (ok1 == nil) {
			return nil, db1, dp1, vt1, e1
		} else {
			ok2, db2, dp2, vt2, e2 := xavAirRegInstsDefs(insts, bid, 0, db1, dp1, vt1, fnName)
			if (ok2 == nil) {
				return nil, db2, dp2, vt2, e2
			} else {
				return xavAirCollectAllDefs(alTail(blks), fnParamsM, db2, dp2, vt2, fnName)
			}
		}
	}
}

// Check strict dominance of every SSA variable use in reachable blocks
func xavAirCheckUsesList(vars XaiStrList, bid int64, pos int64, domB XaiIntSet, defBlk XaiStrIntMap, defPos XaiStrIntMap, fnName string, bname string) any {
	if (vars == nil) {
		return nil
	} else {
		v := alHead(vars)
		if (!(alHas(defBlk, v))) {
			return alCat(fnName, "/", bname, ": use of undefined SSA value '", v, "'")
		} else {
			db := alGet(defBlk, v)
			dp := alGet(defPos, v)
			if ((db == bid) && (dp < pos)) {
				return xavAirCheckUsesList(alTail(vars), bid, pos, domB, defBlk, defPos, fnName, bname)
			} else if ((!(db == bid)) && alHas(domB, db)) {
				return xavAirCheckUsesList(alTail(vars), bid, pos, domB, defBlk, defPos, fnName, bname)
			} else {
				return alCat(fnName, "/", bname, ": non-dominating SSA use of '", v, "' (defined in blk#", alStr(db), ")")
			}
		}
	}
}

// Verify that every SSA variable used by each instruction in a block is strictly dominated by its definition.
func xavAirCheckBlkDomInsts(insts []any, bid int64, idx int64, domB XaiIntSet, defBlk XaiStrIntMap, defPos XaiStrIntMap, fnName string, bname string) any {
	if (insts == nil) {
		return nil
	} else {
		ins := alHead(insts)
		uvs := xavAirOpndsVarsLoop(nth(2, ins), nil)
		e1 := xavAirCheckUsesList(uvs, bid, idx, domB, defBlk, defPos, fnName, bname)
		if (!(e1 == nil)) {
			return e1
		} else {
			return xavAirCheckBlkDomInsts(
				alTail(insts),
				bid,
				alWrap((idx + 1)),
				domB,
				defBlk,
				defPos,
				fnName,
				bname,
			)
		}
	}
}

// Verify strict SSA dominance for all instruction and terminator uses across every reachable block in an AIR function.
func xavAirCheckAllDom(blks []any, reach XaiIntSet, domM XaiDomMap, defBlk XaiStrIntMap, defPos XaiStrIntMap, fnName string) any {
	if (blks == nil) {
		return nil
	} else {
		blk := alHead(blks)
		bid := nth(0, blk)
		bname := nth(1, blk)
		insts := nth(3, blk)
		term := nth(4, blk)
		if (!(alHas(reach, bid))) {
			return xavAirCheckAllDom(alTail(blks), reach, domM, defBlk, defPos, fnName)
		} else {
			domB := alGet(domM, bid)
			e1 := xavAirCheckBlkDomInsts(insts, bid, 0, domB, defBlk, defPos, fnName, bname)
			if (!(e1 == nil)) {
				return e1
			} else {
				_ok, _tgts, tvs, _et := xavAirTermInfo(term)
				e2 := xavAirCheckUsesList(tvs, bid, 1000000, domB, defBlk, defPos, fnName, bname)
				if (!(e2 == nil)) {
					return e2
				} else {
					return xavAirCheckAllDom(alTail(blks), reach, domM, defBlk, defPos, fnName)
				}
			}
		}
	}
}

// Classify safepointing AIR instructions (matches src/xa_air.aln xa-air-v-is-safepoint-p)
func xavAirInstIsSafepointP(ins []any, fnEffMap XaiStrSet) bool {
	op := nth(1, ins)
	args := nth(2, ins)
	cls := nth(3, ins)
	if (alEqual(op, "call") || alEqual(op, "call.u")) {
		c0 := alListHeadOr(args, nil)
		if (pairp(c0) && alEqual(xavAirId(alHead(c0)), "sym") && pairp(alTail(c0))) {
			cn := xavAirId(nth(1, c0))
			if ((!(cn == nil)) && alHas(fnEffMap, cn)) {
				return alOr(alGet(fnEffMap, cn), func() any { return xavAirClausesHasAttrP(cls, "safepoint") })
			} else {
				return true
			}
		} else {
			return true
		}
	} else if (alEqual(op, "call.clo") || alEqual(op, "h.mv.call")) {
		return true
	} else if alEqual(op, "call.rt") {
		return (!(alTruthy(xavAirClausesHasAttrP(cls, "nogc")) &&
			(!(alTruthy(xavAirClausesHasAttrP(cls, "safepoint"))))))
	} else if (alEqual(op, "l.alloc") ||
		alEqual(op, "l.alloc.fill") ||
		alEqual(op, "h.cons") ||
		alEqual(op, "h.clo.new") ||
		alEqual(op, "h.add") ||
		alEqual(op, "h.sub") ||
		alEqual(op, "h.mul") ||
		alEqual(op, "h.div") ||
		alEqual(op, "h.mod") ||
		alEqual(op, "h.f64.box") ||
		alEqual(op, "h.map.put") ||
		alEqual(op, "h.map.put.reuse") ||
		alEqual(op, "h.rev.reuse") ||
		alEqual(op, "h.str.cat") ||
		alEqual(op, "h.struct.new") ||
		alEqual(op, "h.vec.new") ||
		alEqual(op, "h.vec.set") ||
		alEqual(op, "h.vec.set.reuse") ||
		alEqual(op, "h.arena.exit") ||
		alEqual(op, "h.catch.exit")) {
		return true
	} else {
		return nil
	}
}

// Return true when an AIR opcode is any call instruction (`call`, `call.u`, `call.clo`, `call.rt`, `h.mv.call`) subject to Rule P1 call-argument checks.
func xavAirIsAnyCallP(op string) bool {
	return (alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.clo") ||
		alEqual(op, "call.rt") ||
		alEqual(op, "h.mv.call"))
}

// Rule P1 + Alloc->Init->Tag Forward CFG Dataflow
// State at each block: (list defd-ptrs poisoned-ptrs untagged-allocs)
func xavAirP1CheckPoisoned(vars XaiStrList, pois XaiStrSet, fnName string, bname string) any {
	if (vars == nil) {
		return nil
	} else if alHas(pois, alHead(vars)) {
		return alCat(fnName, "/", bname, ": Rule P1 violation: derived ptr '", alHead(vars), "' used after safepoint")
	} else {
		return xavAirP1CheckPoisoned(alTail(vars), pois, fnName, bname)
	}
}

// Enforce Rule P1 by rejecting any live raw heap `ptr` passed directly as an argument to a safepointing call or tailcall.
func xavAirP1CheckCallArgs(vars XaiStrList, defd XaiStrSet, op string, fnName string, bname string) any {
	if (vars == nil) {
		return nil
	} else if alHas(defd, alHead(vars)) {
		return alCat(fnName, "/", bname, ": Rule P1 violation: live heap ptr '", alHead(vars), "' passed to safepointing ", op)
	} else {
		return xavAirP1CheckCallArgs(alTail(vars), defd, op, fnName, bname)
	}
}

// Record newly defined heap `ptr` results (excluding stack `l.alloca`) in `defd` and mark `l.alloc`/`l.alloc.fill` pointers as untagged until `l.tag`.
func xavAirP1AddDsts(dsts XaiStrPairList, op string, defd XaiStrSet, untag XaiStrSet) struct{ Head XaiStrSet; Tail XaiStrSet } {
	if (dsts == nil) {
		return alCons(defd, untag)
	} else {
		d := alHead(dsts)
		nm := alHead(d)
		ty := alTail(d)
		isPtr := (alEqual(ty, "ptr") && (!(alEqual(op, "l.alloca"))))
		isAlloc := (alEqual(op, "l.alloc") || alEqual(op, "l.alloc.fill"))
		return xavAirP1AddDsts(
			alTail(dsts),
			op,
			func() any { if alTruthy(isPtr) { return alPut(defd, nm, true) }; return defd }(),
			func() any { if (alTruthy(isPtr) && alTruthy(isAlloc)) { return alPut(untag, nm, true) }; return untag }(),
		)
	}
}

// Abstractly step a block's instructions for Rule P1 and Alloc-Init-Tag: reject poisoned ptr uses, ptr call args, and untagged allocs at safepoints, poisoning live ptrs on GC.
func xavAirP1StepInsts(insts []any, defd XaiStrSet, pois XaiStrSet, untag XaiStrSet, fnEffMap XaiStrSet, fnName string, bname string) (any, any, any) {
	if (insts == nil) {
		return true, []any{defd, pois, untag}, nil
	} else {
		ins := alHead(insts)
		dsts := nth(0, ins)
		op := nth(1, ins)
		args := nth(2, ins)
		uvs := xavAirOpndsVarsLoop(args, nil)
		e1 := xavAirP1CheckPoisoned(uvs, pois, fnName, bname)
		if (!(e1 == nil)) {
			return nil, nil, e1
		} else {
			spP := xavAirInstIsSafepointP(ins, fnEffMap)
			e2 := func() any { if (alTruthy(spP) && alTruthy(xavAirIsAnyCallP(op))) { return xavAirP1CheckCallArgs(uvs, defd, op, fnName, bname) }; return nil }()
			if (!(e2 == nil)) {
				return nil, nil, e2
			} else if (alTruthy(spP) && (alLen(untag) > 0)) {
				return nil, nil, alCat(fnName, "/", bname, ": Alloc-Init-Tag violation: untagged l.alloc ptr '", alHead(mapKeys(untag)), "' live at safepoint ", op)
			} else {
				untag1 := func() any {
					if (alEqual(op, "l.tag") && pairp(args) && symbolp(alHead(args))) {
						vn := alStr(alHead(args))
						if alHas(untag, vn) {
							return alDel(untag, vn)
						} else {
							return untag
						}
					} else {
						return untag
					}
				}()
				pois1 := func() any { if alTruthy(spP) { return xavMapUnion(pois, defd) }; return pois }()
				pois2 := xavAirP1DelDsts(dsts, pois1)
				defd1 := func() any { if alTruthy(spP) { return map[any]any{} }; return defd }()
				du2 := xavAirP1AddDsts(dsts, op, defd1, untag1)
				return xavAirP1StepInsts(alTail(insts), alHead(du2), pois2, alTail(du2), fnEffMap, fnName, bname)
			}
		}
	}
}

// Clear poison bits for SSA names being freshly (re)defined by an instruction or block parameter list.
func xavAirP1DelDsts(dsts XaiStrPairList, pois XaiStrSet) XaiStrSet {
	if (dsts == nil) {
		return pois
	} else {
		nm := alHead(alHead(dsts))
		return xavAirP1DelDsts(
			alTail(dsts),
			func() any { if alHas(pois, nm) { return alDel(pois, nm) }; return pois }(),
		)
	}
}

// Join two Rule P1 abstract states at a CFG merge by unioning their live-ptr, poisoned-ptr, and untagged-alloc sets.
func xavAirP1StMerge(s1 XaiP1State, s2 XaiP1State) XaiP1State {
	return []any{
		xavMapUnion(nth(0, s1), nth(0, s2)),
		xavMapUnion(nth(1, s1), nth(1, s2)),
		xavMapUnion(nth(2, s1), nth(2, s2)),
	}
}

// Check exact equality of two Rule P1 3-set abstract states to detect fixed-point convergence.
func xavAirP1StEqP(s1 XaiP1State, s2 XaiP1State) bool {
	return alAnd(
		xavSetEqP(nth(0, s1), nth(0, s2)),
		func() any {
			return alAnd(
				xavSetEqP(nth(1, s1), nth(1, s2)),
				func() any {
					return xavSetEqP(nth(2, s1), nth(2, s2))
				},
			)
		},
	)
}

// Insert any `ptr`-typed block parameters into the active live-heap-pointer set at block entry.
func xavAirP1AddParamPtrs(bparams XaiStrPairList, defd XaiStrSet) XaiStrSet {
	if (bparams == nil) {
		return defd
	} else {
		p := alHead(bparams)
		return xavAirP1AddParamPtrs(
			alTail(bparams),
			func() any { if alEqual(alTail(p), "ptr") { return alPut(defd, alHead(p), true) }; return defd }(),
		)
	}
}

// Propagate a block's Rule P1 exit state into successor blocks (poisoning live ptrs along exception-handler edges) and enqueue changed successors.
func xavAirP1PropSuccs(sids XaiIntList, outSt XaiP1State, isHandlerP bool, inM XaiP1StateMap, wl XaiIntList) (any, any) {
	if (sids == nil) {
		return inM, wl
	} else {
		sb := alHead(sids)
		est := func() any { if alTruthy(isHandlerP) { return []any{map[any]any{}, xavMapUnion(nth(1, outSt), nth(0, outSt)), nth(2, outSt)} }; return outSt }()
		if (!(alHas(inM, sb))) {
			return xavAirP1PropSuccs(alTail(sids), outSt, isHandlerP, alPut(inM, sb, est), alCons(sb, wl))
		} else {
			old := alGet(inM, sb)
			mrg := xavAirP1StMerge(old, est)
			if alTruthy(xavAirP1StEqP(old, mrg)) {
				return xavAirP1PropSuccs(alTail(sids), outSt, isHandlerP, inM, wl)
			} else {
				return xavAirP1PropSuccs(alTail(sids), outSt, isHandlerP, alPut(inM, sb, mrg), alCons(sb, wl))
			}
		}
	}
}

// Determine whether an AIR terminator (`tailcall*`) can trigger GC using transitive callee effects and explicit `nogc`/`safepoint` attributes.
func xavAirTermIsSafepointP(term []any, fnEffMap XaiStrSet) bool {
	op := nth(1, term)
	args := nth(2, term)
	cls := nth(3, term)
	if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) {
		c0 := alListHeadOr(args, nil)
		if (pairp(c0) && alEqual(xavAirId(alHead(c0)), "sym") && pairp(alTail(c0))) {
			cn := xavAirId(nth(1, c0))
			if ((!(cn == nil)) && alHas(fnEffMap, cn)) {
				return alOr(alGet(fnEffMap, cn), func() any { return xavAirClausesHasAttrP(cls, "safepoint") })
			} else {
				return true
			}
		} else {
			return true
		}
	} else if alEqual(op, "tailcall.clo") {
		return true
	} else if alEqual(op, "tailcall.rt") {
		return (!(alTruthy(xavAirClausesHasAttrP(cls, "nogc")) &&
			(!(alTruthy(xavAirClausesHasAttrP(cls, "safepoint"))))))
	} else {
		return nil
	}
}

// Worklist dataflow driver verifying Rule P1 and Alloc-Init-Tag across all reachable blocks, terminators, and handler edges of an AIR function.
func xavAirP1WlLoop(wl XaiIntList, blkM XaiInstMap, b2i XaiStrIntMap, fnEffMap XaiStrSet, inM XaiP1StateMap, fnName string, steps int64) any {
	if (wl == nil) {
		return nil
	} else if (steps <= 0) {
		return alCat(fnName, ": AIR P1 fixed-point exceeded iteration bound")
	} else {
		bid := alHead(wl)
		rem := alTail(wl)
		blk := alGet(blkM, bid)
		bname := nth(1, blk)
		bparams := nth(2, blk)
		insts := nth(3, blk)
		term := nth(4, blk)
		ist := alGet(inM, bid)
		defd0 := xavAirP1AddParamPtrs(bparams, nth(0, ist))
		pois0 := xavAirP1DelDsts(bparams, nth(1, ist))
		okS, outSt, errS := xavAirP1StepInsts(insts, defd0, pois0, nth(2, ist), fnEffMap, fnName, bname)
		if (okS == nil) {
			return errS
		} else {
			_ok, ttgts, tvs, _et := xavAirTermInfo(term)
			eTv := xavAirP1CheckPoisoned(tvs, nth(1, outSt), fnName, bname)
			tSp := xavAirTermIsSafepointP(term, fnEffMap)
			eTc := func() any {
				if (!(eTv == nil)) {
					return eTv
				} else if (!alTruthy(tSp)) {
					return nil
				} else if (!(xavAirP1CheckCallArgs(tvs, nth(0, outSt), nth(1, term), fnName, bname) == nil)) {
					return xavAirP1CheckCallArgs(tvs, nth(0, outSt), nth(1, term), fnName, bname)
				} else if (alLen(nth(2, outSt)) > 0) {
					return alCat(fnName, "/", bname, ": Alloc-Init-Tag violation: untagged l.alloc ptr '", alHead(mapKeys(nth(2, outSt))), "' live at safepointing ", nth(1, term))
				} else {
					return nil
				}
			}()
			if (!(eTc == nil)) {
				return eTc
			} else {
				tsids := xavAirTgtsToIds(ttgts, b2i, nil)
				hsids := xavAirTgtsToIds(xavAirCollectInstBlkRefs(insts, nil), b2i, nil)
				im1, wl1 := xavAirP1PropSuccs(tsids, outSt, nil, inM, rem)
				im2, wl2 := xavAirP1PropSuccs(hsids, outSt, true, im1, wl1)
				return xavAirP1WlLoop(wl2, blkM, b2i, fnEffMap, im2, fnName, alWrap((steps - 1)))
			}
		}
	}
}

// Map a list of `(block-name . args)` edge targets to their numeric block IDs via `b2i`.
func xavAirTgtsToIds(tgts []struct{ Head string; Tail []any }, b2i XaiStrIntMap, acc XaiIntList) XaiIntList {
	if (tgts == nil) {
		return reverse(acc)
	} else {
		return xavAirTgtsToIds(alTail(tgts), b2i, alCons(alGet(b2i, alHead(alHead(tgts))), acc))
	}
}

// Build a block-ID-to-block-record lookup map for O(1) block access during worklist verification.
func xavAirIndexBlksM(blks []any, m XaiInstMap) XaiInstMap {
	if (blks == nil) {
		return m
	} else {
		return xavAirIndexBlksM(alTail(blks), alPut(m, nth(0, alHead(blks)), alHead(blks)))
	}
}

// Verify a single parsed AIR (func ...) form
func xavAirVerifyFnForm(fform any, fnEffMap XaiStrSet) (any, any) {
	if (!(pairp(fform) && alEqual(xavAirId(alHead(fform)), "func") && (xavListLen(fform) >= 6))) {
		return nil, "malformed (func ...) form"
	} else {
		fnName := xavAirId(nth(1, fform))
		pform := nth(2, fform)
		arr := xavAirId(nth(3, fform))
		body0 := alTail(alTail(alTail(alTail(alTail(fform)))))
		if (fnName == nil) {
			return nil, "invalid AIR function name"
		} else if (!(alEqual(arr, "->"))) {
			return nil, alCat(fnName, ": expected '->' in func signature")
		} else {
			okFp, fparams, errFp := func() any { if (pform == nil) { return alValues(true, nil, nil) }; return xavAirParseParamsLoop(pform, nil) }()
			if (okFp == nil) {
				return nil, alCat(fnName, ": ", errFp)
			} else {
				bforms := func() any { if (pairp(body0) && pairp(alHead(body0)) && alEqual(xavAirId(alHead(alHead(body0))), "attrs")) { return alTail(body0) }; return body0 }()
				okBs, blks, b2i, b2a, b2h, errBs := xavAirParseBlocksLoop(bforms, 0, nil, map[any]any{}, map[any]any{}, map[any]any{}, fnName)
				if (okBs == nil) {
					return nil, errBs
				} else {
					okCfg, succsM, predsM, errCfg := xavAirBuildCfgLoop(blks, b2i, b2a, b2h, fnName, map[any]any{}, map[any]any{})
					if (okCfg == nil) {
						return nil, errCfg
					} else {
						fpM := xavAirP1AddParamPtrsAll(fparams, map[any]any{})
						initDb := xavAirInitFpMap(fparams, 0, map[any]any{})
						initDp := xavAirInitFpMap(fparams, -1, map[any]any{})
						initVt := xavAirInitFpTy(fparams, map[any]any{})
						okD, defBlk, defPos, valTy, errD := xavAirCollectAllDefs(blks, fpM, initDb, initDp, initVt, fnName)
						if (okD == nil) {
							return nil, errD
						} else {
							rpo, reach := xavAirRpoLoop(
	[]any{alCons(0, alMapGetOr(succsM, 0, nil))},
	succsM,
	alPut(map[any]any{}, 0, true),
	nil,
)
							dom0 := xavAirInitDomLoop(rpo, reach, map[any]any{})
							maxIt := alWrap((alWrap((4 * xavListLen(rpo))) + 64))
							okDom, domM, domConvErr := xavAirDomFixpt(rpo, reach, predsM, dom0, maxIt, fnName)
							if (okDom == nil) {
								return nil, domConvErr
							} else {
								domErr := xavAirCheckAllDom(blks, reach, domM, defBlk, defPos, fnName)
								if (!(domErr == nil)) {
									return nil, domErr
								} else {
									blkM := xavAirIndexBlksM(blks, map[any]any{})
									eDefd := xavAirP1AddParamPtrs(fparams, map[any]any{})
									in0 := alPut(map[any]any{}, 0, []any{eDefd, map[any]any{}, map[any]any{}})
									p1Err := xavAirP1WlLoop([]any{0}, blkM, b2i, fnEffMap, in0, fnName, 20000)
									if (!(p1Err == nil)) {
										return nil, p1Err
									} else {
										return true, "OK"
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

// Mark every parameter name in `ps` in a lookup set (used to identify entry function parameters).
func xavAirP1AddParamPtrsAll(ps XaiStrPairList, m XaiStrSet) XaiStrSet {
	return xavListFold(
		func(acc XaiStrSet, p XaiStrPair) XaiStrSet {
			return alPut(acc, alHead(p), true)
		},
		m,
		ps,
	)
}

// Initialize an SSA metadata map (`def-blk` or `def-pos`) with a uniform value `val` for all function parameters.
func xavAirInitFpMap[K any, A any, V any](ps []struct{ Head K; Tail A }, val V, m map[K]V) map[K]V {
	return xavListFold(
		func(acc map[K]V, p struct{ Head K; Tail A }) map[K]V {
			return alPut(acc, alHead(p), val)
		},
		m,
		ps,
	)
}

// Seed the SSA value-type map with the declared types of all function parameters.
func xavAirInitFpTy(ps XaiStrPairList, m XaiStrStrMap) XaiStrStrMap {
	return xavListFold(
		func(acc XaiStrStrMap, p XaiStrPair) XaiStrStrMap {
			return alPut(acc, alHead(p), alTail(p))
		},
		m,
		ps,
	)
}

// Collect function effect summary map (fname -> alloc/move/hp-p) and list of func forms, rejecting dotted tails.
func xavAirScanModItems(items any, fns []any, fnEffMap XaiStrSet) (bool, []any, XaiStrSet, *string) {
	if (items == nil) {
		return true, reverse(fns), fnEffMap, nil
	} else if (!pairp(items)) {
		return nil, nil, fnEffMap, "malformed air-module item list (dotted tail)"
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(xavAirId(alHead(it)), "func")) {
			if (xavListLen(it) < 6) {
				return nil, nil, fnEffMap, "malformed (func ...) form"
			} else {
				fnName := xavAirId(nth(1, it))
				body0 := alTail(alTail(alTail(alTail(alTail(it)))))
				hasAttrs := (pairp(body0) && pairp(alHead(body0)) && alEqual(xavAirId(alHead(alHead(body0))), "attrs"))
				if (alTruthy(hasAttrs) &&
					((xavListLen(alHead(body0)) < 1) || (!alTruthy(xavAirClausesProperP(alTail(alHead(body0))))))) {
					return nil, nil, fnEffMap, "malformed function (attrs ...) form"
				} else {
					allocP := func() any { if alTruthy(hasAttrs) { return xavAirFnHasAllocEffP(alTail(alHead(body0))) }; return nil }()
					return xavAirScanModItems(
						alTail(items),
						alCons(it, fns),
						func() any { if (fnName == nil) { return fnEffMap }; return alPut(fnEffMap, fnName, allocP) }(),
					)
				}
			}
		} else {
			return xavAirScanModItems(alTail(items), fns, fnEffMap)
		}
	}
}

// Verify every AIR `(func ...)` form in a module against `fn-eff-map`, stopping on the first failure and counting verified functions.
func xavAirVerifyFnsLoop(fns []any, fnEffMap XaiStrSet, cnt int64) (bool, string, int64) {
	if (fns == nil) {
		return true, "OK", cnt
	} else {
		ok, err := xavAirVerifyFnForm(alHead(fns), fnEffMap)
		if (ok == nil) {
			return nil, err, cnt
		} else {
			return xavAirVerifyFnsLoop(alTail(fns), fnEffMap, alWrap((cnt + 1)))
		}
	}
}

// Compute actual transitive safepointing effects from function bodies (never blindly trust attrs!)
func xavAirEffRawInstSpP(form any, fnEffMap XaiStrSet) bool {
	if (!pairp(form)) {
		return nil
	} else {
		ok, ins, _e := xavAirParseInst(form)
		if (ok == nil) {
			return nil
		} else {
			return alOr(
				xavAirInstIsSafepointP(ins, fnEffMap),
				func() any {
					return xavAirTermIsSafepointP(ins, fnEffMap)
				},
			)
		}
	}
}

// Scan a block's raw statements to detect whether any instruction or terminator may reach a GC safepoint under `fn-eff-map`.
func xavAirEffScanStmts(stmts any, fnEffMap XaiStrSet) bool {
	if (!pairp(stmts)) {
		return nil
	} else if alTruthy(xavAirEffRawInstSpP(alHead(stmts), fnEffMap)) {
		return true
	} else {
		return xavAirEffScanStmts(alTail(stmts), fnEffMap)
	}
}

// Scan all `(block ...)` forms of a function to test whether its body contains any direct or transitive safepoint.
func xavAirEffScanBlks(blks any, fnEffMap XaiStrSet) bool {
	if (!pairp(blks)) {
		return nil
	} else if (pairp(alHead(blks)) &&
		alEqual(xavAirId(alHead(alHead(blks))), "block") &&
		(xavListLen(alHead(blks)) >= 4) &&
		alTruthy(xavAirEffScanStmts(alTail(alTail(alTail(alHead(blks)))), fnEffMap))) {
		return true
	} else {
		return xavAirEffScanBlks(alTail(blks), fnEffMap)
	}
}

// Skip optional function `(attrs ...)` and check whether an AIR function's body can trigger a safepoint under the current effect map.
func xavAirEffFnBodySpP(fnForm any, fnEffMap XaiStrSet) bool {
	if (!(pairp(fnForm) && (xavListLen(fnForm) >= 6))) {
		return nil
	} else {
		body0 := alTail(alTail(alTail(alTail(alTail(fnForm)))))
		blks := func() any { if (pairp(body0) && pairp(alHead(body0)) && alEqual(xavAirId(alHead(alHead(body0))), "attrs")) { return alTail(body0) }; return body0 }()
		return xavAirEffScanBlks(blks, fnEffMap)
	}
}

// Run one monotone pass marking AIR functions as safepointing whenever their bodies call an already-marked callee or allocating op.
func xavAirEffPass(fns []any, fnEffMap XaiStrSet, changed bool) (any, any) {
	if (fns == nil) {
		return fnEffMap, changed
	} else {
		fnForm := alHead(fns)
		fname := xavAirId(nth(1, fnForm))
		if ((fname == nil) || alTruthy(alMapGetOr(fnEffMap, fname, nil))) {
			return xavAirEffPass(alTail(fns), fnEffMap, changed)
		} else if alTruthy(xavAirEffFnBodySpP(fnForm, fnEffMap)) {
			return xavAirEffPass(alTail(fns), alPut(fnEffMap, fname, true), true)
		} else {
			return xavAirEffPass(alTail(fns), fnEffMap, changed)
		}
	}
}

// Compute the transitive safepoint effect closure across all functions in an AIR module so callees cannot lie about `nogc`/purity.
func xavAirEffFixpt(fns []any, fnEffMap XaiStrSet, iters int64) (any, any, any) {
	if (iters <= 0) {
		return nil, fnEffMap, "AIR transitive safepoint effect closure did not converge"
	} else {
		m2, ch := xavAirEffPass(fns, fnEffMap, nil)
		if (ch == nil) {
			return true, m2, nil
		} else {
			return xavAirEffFixpt(fns, m2, alWrap((iters - 1)))
		}
	}
}

// Verify a parsed (air-module ...) S-expression
func xavAirVerifyMod(modForm any) (any, any, any) {
	if ((!pairp(modForm)) ||
		(!(alEqual(xavAirId(alHead(modForm)), "air-module"))) ||
		(xavListLen(modForm) < 2)) {
		return nil, "expected (air-module <name> ...)", 0
	} else {
		okS, fns, fnEff0, errS := xavAirScanModItems(alTail(alTail(modForm)), nil, map[any]any{})
		if (okS == nil) {
			return nil, errS, 0
		} else if (fns == nil) {
			return nil, "air-module contains zero functions", 0
		} else {
			okE, fnEffMap, errE := xavAirEffFixpt(fns, fnEff0, alWrap((xavListLen(fns) + 4)))
			if (okE == nil) {
				return nil, errE, 0
			} else {
				return xavAirVerifyFnsLoop(fns, fnEffMap, 0)
			}
		}
	}
}

// Check structure and operand bounds for AIR-emitted x86-64 MIR, including extended opcodes (AIR SIMD 164..176).
func xavAmirCheckInstBounds(ins any, fnName string, idx int64, localLbls XaiStrSet, fnEntries XaiStrSet) any {
	if (!pairp(ins)) {
		return alCat(fnName, "@", alStr(idx), ": MIR instruction is not a list")
	} else {
		op := alHead(ins)
		alen := xavListLen(ins)
		if ((!numberp(op)) || (op < 0) || (op > 176) || (op == 146) || (op == 147) || (op == 149)) {
			return alCat(fnName, "@", alStr(idx), ": MIR opcode out of range 0..176: ", alStr(op))
		} else if (((op >= 164) && (op <= 170)) || (op == 173)) {
			if ((alen == 3) && alTruthy(xavRegOkP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid SIMD reg-reg operand in op ", alStr(op))
			}
		} else if (op == 171) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavI32OkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid vpmovsxdq-ym operand in op 171")
			}
		} else if ((op == 172) || (op == 174) || (op == 175) || (op == 176)) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid VEX yyy operand in op ", alStr(op))
			}
		} else if ((op == 40) || (op == 42) || (op == 44) || (op == 120)) {
			if (!(((alen == 4) || (alen == 5)) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins))) &&
				((alen == 4) || alTruthy(xavI32OkP(nth(4, ins)))))) {
				return alCat(fnName, "@", alStr(idx), ": invalid SIB load operand in op ", alStr(op))
			} else if (nth(3, ins) == 4) {
				return alCat(fnName, "@", alStr(idx), ": forbidden rsp (reg 4) as SIB index in op ", alStr(op))
			} else {
				return nil
			}
		} else if ((op == 41) || (op == 43) || (op == 45)) {
			if (!(((alen == 4) || (alen == 5)) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins))) &&
				((alen == 4) || alTruthy(xavI32OkP(nth(4, ins)))))) {
				return alCat(fnName, "@", alStr(idx), ": invalid SIB store operand in op ", alStr(op))
			} else if (nth(2, ins) == 4) {
				return alCat(fnName, "@", alStr(idx), ": forbidden rsp (reg 4) as SIB index in op ", alStr(op))
			} else {
				return nil
			}
		} else if (op == 140) {
			if ((alen == 3) && alTruthy(xavValidCcP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid setcc operand in op 140")
			}
		} else if (op == 141) {
			if ((alen == 2) && alTruthy(xavRegOkP(nth(1, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid movzx-rb operand in op 141")
			}
		} else if (op == 142) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavI32OkP(nth(2, ins))) &&
				alTruthy(xavI32OkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid mov-mi64 operand in op 142")
			}
		} else if (op == 143) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavI32OkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid movzx-rm16 operand in op 143")
			}
		} else if (op == 144) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavI32OkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid mov-mr16 operand in op 144")
			}
		} else if (op == 145) {
			if ((alen == 4) &&
				numberp(nth(1, ins)) &&
				((nth(1, ins) == 8) || (nth(1, ins) == 16) || (nth(1, ins) == 32)) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid movsx-rr operand in op 145")
			}
		} else if (op == 148) {
			if (!((alen == 6) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins))) &&
				numberp(nth(4, ins)) &&
				(nth(4, ins) >= 0) &&
				(nth(4, ins) <= 3) &&
				alTruthy(xavI32OkP(nth(5, ins))))) {
				return alCat(fnName, "@", alStr(idx), ": invalid lea-sib operand in op 148")
			} else if (nth(3, ins) == 4) {
				return alCat(fnName, "@", alStr(idx), ": forbidden rsp (reg 4) as lea-sib index in op 148")
			} else {
				return nil
			}
		} else if (op == 150) {
			if ((alen == 3) && alTruthy(xavI32OkP(nth(1, ins))) && alTruthy(xavI32OkP(nth(2, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid mov-gsi64 operand in op 150")
			}
		} else if (op == 151) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavI32OkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid movdqu-mx operand in op 151")
			}
		} else if ((op == 152) ||
			(op == 153) ||
			(op == 154) ||
			(op == 156) ||
			(op == 158) ||
			(op == 159) ||
			(op == 160)) {
			if ((alen == 3) && alTruthy(xavRegOkP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid SSE/SHA-NI reg-reg operand in op ", alStr(op))
			}
		} else if ((op == 155) || (op == 157)) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				numberp(nth(3, ins)) &&
				(nth(3, ins) >= 0) &&
				(nth(3, ins) <= 255)) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid SSE/SSSE3 xxi imm8 operand in op ", alStr(op))
			}
		} else if ((op == 161) || (op == 162)) {
			if ((alen == 4) &&
				alTruthy(xavRegOkP(nth(1, ins))) &&
				alTruthy(xavRegOkP(nth(2, ins))) &&
				alTruthy(xavRegOkP(nth(3, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid scalar FMA operands")
			}
		} else if (op == 163) {
			if ((alen == 3) && alTruthy(xavRegOkP(nth(1, ins))) && alTruthy(xavRegOkP(nth(2, ins)))) {
				return nil
			} else {
				return alCat(fnName, "@", alStr(idx), ": invalid xor-rr32 operands")
			}
		} else {
			return xavCheckInstBounds(ins, fnName, idx, localLbls, fnEntries)
		}
	}
}

// Validate register indices, immediates, and jump/call targets for every lowered x86-64 MIR instruction in a function.
func xavAmirCheckBoundsLoop(insts []any, idx int64, fnName string, localLbls XaiStrSet, fnEntries XaiStrSet) any {
	if (insts == nil) {
		return nil
	} else {
		e := xavAmirCheckInstBounds(alHead(insts), fnName, idx, localLbls, fnEntries)
		if (!(e == nil)) {
			return e
		} else {
			return xavAmirCheckBoundsLoop(alTail(insts), alWrap((idx + 1)), fnName, localLbls, fnEntries)
		}
	}
}

// RW masks extending xav-inst-rw-masks for R5 opcodes 140..150
func xavAmirRwMasks(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 140:
		return alValues(0, xavBit(nth(2, ins)), 0, 0)
	case 141:
		b := xavBit(nth(1, ins))
		return alValues(b, b, 0, 0)
	case 142:
		return alValues(xavBit(nth(1, ins)), 0, 0, 0)
	case 143:
		return alValues(xavBit(nth(2, ins)), xavBit(nth(1, ins)), 0, 0)
	case 144:
		return alValues((xavBit(nth(1, ins)) | xavBit(nth(3, ins))), 0, 0, 0)
	case 145:
		return alValues(xavBit(nth(3, ins)), xavBit(nth(2, ins)), 0, 0)
	case 148:
		return alValues((xavBit(nth(2, ins)) | xavBit(nth(3, ins))), xavBit(nth(1, ins)), 0, 0)
	case 150:
		return alValues(0, 0, 0, 0)
	default:
		return xavInstRwMasks(ins)
	}
}

// Memory access classification extending xav-mem-access-info for R5 opcodes 142..144
func xavAmirMemInfo(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 142:
		return alValues(3, nth(1, ins), nth(2, ins), 8)
	case 143:
		return alValues(1, nth(2, ins), nth(3, ins), 2)
	case 144:
		return alValues(4, nth(1, ins), nth(2, ins), 2)
	default:
		return xavMemAccessInfo(ins)
	}
}

// AIR MIR abstract state (10-element list):
//   0: rsp           (int <= 0, multiple of 8)
//   1: nslots        (int >= 0 from prologue push-i)
//   2: flags         (bit 0=framed, 1=has-pushi, 2=rbp-saved, 3=rbx-saved, 4=r14-saved, 5=r15-saved,
//                     6=rbx-dirty, 7=r14-dirty, 8=r15-dirty, 9=in-gc-pro, 10=running-count frame: prologue
//                     header below meta-ngc, count stores (142 rbp -8 c) before safepoints, see xa-be-x64-gcd;
//                     11=r9-catch-ptr: r9 holds a checked non-null catch-frame pointer from gs:[208];
//                     12=mv-marker-ok: gs:[224]==rsp proven; 13=r11-mv-cnt: r11==gs:[216] while bit 12 set;
//                     14=mv-regs-clean: rdx/rcx/r8 untouched since user call or catch-handler entry)
//   3: alloc-mask    (16-bit mask of GPRs holding fresh heap ptrs from r12/rt_alloc or r12+8k)
//   4: r12-bump      (16-bit mask of GPRs holding r12+8k / alloc+8k)
//   5: vk            (32-bit packed value-kind: 0=uninit, 1=tagged, 2=raw, 3=any)
//   6: raw-slots     (HAMT map of rbp-off -> t|'nfx for raw/uninit or non-fixnum stack slots)
//   7: saved-offs    (HAMT map of reg-id -> rbp-off where callee-saved reg was saved)
//   8: aux           (48-bit packed provenance masks: bits 0..15 = hdr-mask, bits 16..31 = fx-mask, bits 32..47 = untag-mask)
//   9: nfx           (16-bit mask of GPRs holding known non-fixnum tagged values: nil=7, pointers, symbols)
func xavAmirMkSt(rsp int64, nslots int64, flags int64, amask int64, r12b int64, vk int64, rslots XaiRslotsMap, soffs XaiIntIntMap, aux int64, nfx int64) []any {
	return []any{rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux, nfx}
}

// Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, `rsp`/`rbp`/`r12`/`r13` raw (`2`) and all other GPRs tagged (`1`), and empty raw/saved slot maps.
func xavAmirEntrySt() []any {
	return xavAmirMkSt(0, 0, 0, 4096, 0, 1515543125, map[any]any{}, map[any]any{}, 0, 0)
}

// Test whether register `r` is marked as holding a loaded heap-object header word in packed provenance mask `aux`.
func xavAmirHdrHasP(aux int64, r int64) bool {
	return (!((aux & xavBit(r)) == 0))
}

// Test whether register `r` is proven to hold a fixnum (low 3 bits zero) in packed provenance mask `aux`.
func xavAmirFxHasP(aux int64, r int64) bool {
	return (!((alShr(aux, 16) & xavBit(r)) == 0))
}

// Test whether register `r` holds a proven untagged heap-object header pointer (`obj - 5|-2|-1`) in packed provenance mask `aux`.
func xavAmirUntagHasP(aux int64, r int64) bool {
	return (!((alShr(aux, 32) & xavBit(r)) == 0))
}

// Pack 16-bit header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) masks into one 48-bit `aux` word.
func xavAmirPackAux(hdr int64, fx_2 int64, untag int64) int64 {
	return ((hdr & 65535) | (alWrap(alShl((fx_2 & 65535), 16)) | alWrap(alShl((untag & 65535), 32))))
}

// Check whether register `r` is a valid tagged heap-object pointer base for header untagging (excluding stack, nursery, raw, uninit, and proven-fixnum regs).
func xavAmirTagPtrBaseP(r int64, vk int64, amask int64, aux int64) bool {
	k := xavVkGet(vk, r)
	return ((!(r == 4)) &&
		(!(r == 5)) &&
		(!(r == 12)) &&
		(!(r == 13)) &&
		((amask & xavBit(r)) == 0) &&
		((k == 1) || (k == 3)) &&
		(!(alTruthy(xavAmirFxHasP(aux, r)))))
}

// Update packed header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) register provenance masks across one MIR instruction to soundly allow fixnum math while blocking tag laundering.
func xavAmirStepAux(ins []any, prevIns any, prevAux int64, aux int64, vk int64, amask int64, wmask int64) int64 {
	op := alHead(ins)
	notw := ((wmask ^ 65535) & 65535)
	h0 := (aux & notw)
	fx0 := (alShr(aux, 16) & notw)
	u0 := (alShr(aux, 32) & notw)
	h1 := func() any {
		if ((op == 2) &&
			((nth(3, ins) == -5) || (nth(3, ins) == -2) || (nth(3, ins) == -1)) &&
			alTruthy(xavAmirTagPtrBaseP(nth(2, ins), vk, amask, aux))) {
			return (h0 | xavBit(nth(1, ins)))
		} else if ((op == 2) && (nth(3, ins) == 0) && alTruthy(xavAmirUntagHasP(aux, nth(2, ins)))) {
			return (h0 | xavBit(nth(1, ins)))
		} else if ((op == 1) && alTruthy(xavAmirHdrHasP(aux, nth(2, ins)))) {
			return (h0 | xavBit(nth(1, ins)))
		} else {
			return h0
		}
	}()
	u1 := func() any {
		if ((op == 11) &&
			((nth(2, ins) == -5) || (nth(2, ins) == -2) || (nth(2, ins) == -1)) &&
			alTruthy(xavAmirTagPtrBaseP(nth(1, ins), vk, amask, aux))) {
			return (u0 | xavBit(nth(1, ins)))
		} else if ((op == 12) &&
			((nth(2, ins) == 5) || (nth(2, ins) == 2) || (nth(2, ins) == 1)) &&
			alTruthy(xavAmirTagPtrBaseP(nth(1, ins), vk, amask, aux))) {
			return (u0 | xavBit(nth(1, ins)))
		} else if ((op == 14) &&
			((nth(3, ins) == -5) || (nth(3, ins) == -2) || (nth(3, ins) == -1)) &&
			alTruthy(xavAmirTagPtrBaseP(nth(2, ins), vk, amask, aux))) {
			return (u0 | xavBit(nth(1, ins)))
		} else if ((op == 1) && alTruthy(xavAmirUntagHasP(aux, nth(2, ins)))) {
			return (u0 | xavBit(nth(1, ins)))
		} else {
			return u0
		}
	}()
	fx1 := func() any {
		if ((op == 34) && (nth(2, ins) == 3)) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if ((op == 4) && alEqual(alMod(nth(2, ins), 8), 0)) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if ((op == 31) && ((nth(2, ins) & 7) == 0)) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if (((op == 24) || (op == 27) || (op == 163)) && (nth(1, ins) == nth(2, ins))) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if ((op == 77) && alEqual(nth(3, ins), 8)) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if ((op == 1) && alTruthy(xavAmirFxHasP(aux, nth(2, ins)))) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if ((op == 37) &&
			(alTruthy(xavAmirFxHasP(aux, nth(1, ins))) || alTruthy(xavAmirFxHasP(aux, nth(2, ins))))) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if ((op == 12) &&
			(nth(2, ins) == 8) &&
			(!(prevIns == nil)) &&
			(alHead(prevIns) == 35) &&
			(nth(1, prevIns) == nth(1, ins)) &&
			(nth(2, prevIns) == 8) &&
			alTruthy(xavAmirHdrHasP(prevAux, nth(1, ins)))) {
			return (fx0 | xavBit(nth(1, ins)))
		} else if ((op == 14) &&
			(nth(3, ins) == -8) &&
			(!(prevIns == nil)) &&
			(alHead(prevIns) == 35) &&
			(nth(1, prevIns) == nth(2, ins)) &&
			(nth(2, prevIns) == 8) &&
			alTruthy(xavAmirHdrHasP(prevAux, nth(2, ins)))) {
			return (fx0 | xavBit(nth(1, ins)))
		} else {
			return fx0
		}
	}()
	return xavAmirPackAux(h1, fx1, u1)
}

// Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its saved-status bit in the MIR abstract state flags.
func xavAmirCsSavedBit(r int64) int64 {
	__xar_case_k := r
	switch __xar_case_k {
	case 3:
		return 8
	case 14:
		return 16
	case 15:
		return 32
	default:
		return 0
	}
}

// Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its dirty-status bit in the MIR abstract state flags.
func xavAmirCsDirtyBit(r int64) int64 {
	__xar_case_k := r
	switch __xar_case_k {
	case 3:
		return 64
	case 14:
		return 128
	case 15:
		return 256
	default:
		return 0
	}
}

// AIR GC-slot range: [-8*(nslots+1) .. -16] (slots 0..nslots-1; saved roots occupy first k slots!)
func xavAmirIsGcSlotP(framed bool, hasPushi bool, nslots int64, off int64) bool {
	return alAnd(
		framed,
		func() any {
			return alAnd(
				hasPushi,
				func() any {
					return ((nslots > 0) && (off <= -16) && (off >= alWrap((-8 * alWrap((nslots + 1))))))
				},
			)
		},
	)
}

// Taint every 8-byte aligned GC root slot overlapping `[lo, hi)` within `[gc-lo, -8)` as holding raw/unrooted data.
func xavAmirTaintGcRange(lo int64, hi int64, gcLo int64, rslots XaiRslotsMap) XaiRslotsMap {
	alo := func() any { if (lo > gcLo) { return lo }; return gcLo }()
	ahi := func() any { if (hi < -8) { return hi }; return -8 }()
	if (alo >= ahi) {
		return rslots
	} else {
		return xavTaintGcLoop(xavAlignDown8(alo), xavAlignDown8(alWrap((ahi - 1))), rslots)
	}
}

// Clamp an AIR stack store span [lo, hi) to [min(gc-lo, -408), -8) and apply coverage-aware raw tainting.
func xavAmirTaintStoreRange(lo int64, hi int64, gcLo int64, rslots XaiRslotsMap) XaiRslotsMap {
	minlo := func() any { if (gcLo < -408) { return gcLo }; return -408 }()
	alo := func() any { if (lo > minlo) { return lo }; return minlo }()
	ahi := func() any { if (hi < -8) { return hi }; return -8 }()
	if (alo >= ahi) {
		return rslots
	} else {
		return xavTaintStoreLoop(xavAlignDown8(alo), xavAlignDown8(alWrap((ahi - 1))), lo, hi, rslots)
	}
}

// Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range.
func xavAmirRslotsHasGcLoop(ks XaiIntList, rslots XaiRslotsMap, framed bool, hasPushi bool, nslots int64) bool {
	if (ks == nil) {
		return nil
	} else if ((!(alEq(alGet(rslots, alHead(ks)), alSym("nfx")))) &&
		alTruthy(xavAmirIsGcSlotP(framed, hasPushi, nslots, alHead(ks)))) {
		return true
	} else {
		return xavAmirRslotsHasGcLoop(alTail(ks), rslots, framed, hasPushi, nslots)
	}
}

// Fast-path check for whether any active GC root slot is currently tainted with raw/uninitialized data at a safepoint.
func xavAmirRslotsHasGcP(rslots XaiRslotsMap, framed bool, hasPushi bool, nslots int64) bool {
	if ((!alTruthy(framed)) || (!alTruthy(hasPushi)) || (nslots <= 0) || (alLen(rslots) == 0)) {
		return nil
	} else {
		return xavAmirRslotsHasGcLoop(mapKeys(rslots), rslots, framed, hasPushi, nslots)
	}
}

// Check whether a stack write spanning `[lo, hi)` overlaps any 8-byte slot holding a saved callee-saved register.
func xavAmirSoffsOverlapP(ks XaiIntList, soffs XaiIntIntMap, lo int64, hi int64) bool {
	return xavListAnyP(
		func(k int64) bool {
			off := alGet(soffs, k)
			return ((lo < alWrap((off + 8))) && (hi > off))
		},
		ks,
	)
}

// True if any saved callee-saved slot [rbp+off..off+8) lies below nrsp (i.e. off < nrsp + 8).
func xavAmirSoffsPoppedP(ks XaiIntList, soffs XaiIntIntMap, nrspRbp int64) bool {
	return xavListAnyP(
		func(k int64) bool {
			return (alGet(soffs, k) < nrspRbp)
		},
		ks,
	)
}

// Compare every key in `ks` for identical saved-register stack offsets across two `soffs` maps.
func xavAmirSoffsEqLoop(ks XaiIntList, a XaiIntIntMap, b XaiIntIntMap) bool {
	return xavListAllP(
		func(k int64) bool {
			return (alHas(b, k) && (alGet(a, k) == alGet(b, k)))
		},
		ks,
	)
}

// Return true when two callee-saved register offset maps have identical entries.
func xavAmirSoffsEqP(a XaiIntIntMap, b XaiIntIntMap) bool {
	return alAnd((alLen(a) == alLen(b)), func() any { return xavAmirSoffsEqLoop(mapKeys(a), a, b) })
}

// Check structural equality of two 9-field AIR MIR abstract states to detect worklist fixed-point convergence.
func xavAmirStEqP(s1 []any, s2 []any) bool {
	return alAnd(
		(nth(0, s1) == nth(0, s2)),
		func() any {
			return alAnd(
				(nth(1, s1) == nth(1, s2)),
				func() any {
					return alAnd(
						(nth(2, s1) == nth(2, s2)),
						func() any {
							return alAnd(
								(nth(3, s1) == nth(3, s2)),
								func() any {
									return alAnd(
										(nth(4, s1) == nth(4, s2)),
										func() any {
											return alAnd(
												(nth(5, s1) == nth(5, s2)),
												func() any {
													return alAnd(
														(nth(8, s1) == nth(8, s2)),
														func() any {
															return alAnd(
																(nth(9, s1) == nth(9, s2)),
																func() any {
																	return alAnd(
																		alEqual(nth(6, s1), nth(6, s2)),
																		func() any {
																			return xavAmirSoffsEqP(nth(7, s1), nth(7, s2))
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

// Merge AIR MIR states at CFG join: rsp, framed(1), has-pushi(2), rbp-saved(4), saved-cs(56), nslots MUST match!
func xavAmirStMerge(old []any, new_2 []any, fnName string, blk int64) (bool, any) {
	rsp1 := nth(0, old)
	rsp2 := nth(0, new_2)
	ns1 := nth(1, old)
	ns2 := nth(1, new_2)
	fl1 := nth(2, old)
	fl2 := nth(2, new_2)
	if (!(rsp1 == rsp2)) {
		return nil, alCat(fnName, " blk#", alStr(blk), ": MIR stack depth mismatch at merge (", alStr(rsp1), " vs ", alStr(rsp2), ")")
	} else if (!((fl1 & 1087) == (fl2 & 1087))) {
		return nil, alCat(fnName, " blk#", alStr(blk), ": MIR frame state mismatch at merge (", alStr((fl1 & 1087)), " vs ", alStr((fl2 & 1087)), ")")
	} else if (alTruthy(xavFlagP(fl1, 2)) && (!(ns1 == ns2)) && (!(alTruthy(xavFlagP(fl1, 1024))))) {
		return nil, alCat(fnName, " blk#", alStr(blk), ": MIR nslots mismatch at merge (", alStr(ns1), " vs ", alStr(ns2), ")")
	} else if (!(alTruthy(xavAmirSoffsEqP(nth(7, old), nth(7, new_2))))) {
		return nil, alCat(fnName, " blk#", alStr(blk), ": MIR saved-root slot offsets mismatch at merge")
	} else {
		structFl := (fl1 & 1087)
		dirtyFl := ((fl1 | fl2) & 448)
		proFl := ((fl1 & fl2) & 31232)
		mfl := ((structFl | (dirtyFl | proFl)) | alWrap(alShl(func() any { if (xavHi(fl1) > xavHi(fl2)) { return xavHi(fl1) }; return xavHi(fl2) }(), 16)))
		return true, xavAmirMkSt(
			rsp1,
			func() any { if (ns2 < ns1) { return ns2 }; return ns1 }(),
			mfl,
			(nth(3, old) & nth(3, new_2)),
			(nth(4, old) & nth(4, new_2)),
			xavVkJoin(nth(5, old), nth(5, new_2)),
			xavRslotsMerge(nth(6, old), nth(6, new_2)),
			nth(7, old),
			(nth(8, old) & nth(8, new_2)),
			(nth(9, old) | nth(9, new_2)),
		)
	}
}

// Running-count AIR frames (xa-be-x64-gcd, flag bit 1024): mark the slots of rbp-offset range [lo, hi) below the
// active GC window (slots start at -16) and no deeper than -408 as 'uninit, freshly reserved or left unscanned across
// a GC-capable call; with KEEP-RAW, slots known raw stay raw.
func xavAmirUninitBelowWindow(lo any, hi any, nslots any, rslots any, keepRaw any) any {
	top := func() any { if (nslots > 0) { return alWrap((-8 * alWrap((nslots + 1)))) }; return -8 }()
	h := func() any { if (hi < top) { return hi }; return top }()
	l := func() any { if (lo > -408) { return lo }; return -408 }()
	if (l >= h) {
		return rslots
	} else {
		return xavUninitRangeLoop(xavAlignDown8(alWrap((h - 1))), (alWrap((l + 7)) & -8), rslots, keepRaw)
	}
}

// True when the rbp-offset byte range [lo, lo+w) overlaps a GC slot of an n-slot AIR frame (slot i at -16-8i)
// marked 'uninit: never written since reserved, or left unscanned across a GC-capable call.
func xavAmirUninitGcReadP(rslots any, lo any, w any, n any) any {
	s := xavAlignDown8(lo)
	if (s >= alWrap((lo + w))) {
		return nil
	} else if ((s <= -16) && (s >= alWrap((-8 * alWrap((n + 1))))) && alEq(alGet(rslots, s), alSym("uninit"))) {
		return true
	} else {
		return xavAmirUninitGcReadP(rslots, alWrap((s + 8)), alWrap((w - alWrap((alWrap((s + 8)) - lo)))), n)
	}
}

// AIR GC-root window check at a GC call: a raw-tagged slot below HI (scanned on some path) or an 'uninit slot below
// LO (scanned on every path) holds a value the GC must not see.
func xavAmirRslotsBadLoop(ks any, rslots any, framed any, hasPushi any, lo any, hi any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(func() any {
		v := alGet(rslots, alHead(ks))
		if alEq(v, alSym("nfx")) {
			return nil
		} else if alEq(v, alSym("uninit")) {
			return xavAmirIsGcSlotP(framed, hasPushi, lo, alHead(ks))
		} else {
			return xavAmirIsGcSlotP(framed, hasPushi, hi, alHead(ks))
		}
	}()) {
		return true
	} else {
		return xavAmirRslotsBadLoop(alTail(ks), rslots, framed, hasPushi, lo, hi)
	}
}

// True when an AIR GC call would scan a bad slot (see xav-amir-rslots-bad-loop); HI below LO counts as LO.
func xavAmirRslotsBadP(rslots any, framed any, hasPushi any, lo any, hi any) any {
	h := func() any { if (hi > lo) { return hi }; return lo }()
	if ((!alTruthy(framed)) || (!alTruthy(hasPushi)) || (h <= 0) || (alLen(rslots) == 0)) {
		return nil
	} else {
		return xavAmirRslotsBadLoop(mapKeys(rslots), rslots, framed, hasPushi, lo, h)
	}
}

// AIR running GC slot count store (142 rbp -8 c): only in a running-count frame body (bit 1024, prologue done), never
// below its saved callee roots, within the allocated stack, and never covering a raw/uninit slot (all slots below the
// new count must hold GC-safe values).
func xavAmirCountStore(ins any, st any, fnName any, idx any) any {
	c := nth(3, ins)
	rsp := nth(0, st)
	flags := nth(2, st)
	soffs := nth(7, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	if (!(alTruthy(framed) &&
		alTruthy(hasPushi) &&
		alTruthy(xavFlagP(flags, 1024)) &&
		(!(alTruthy(xavFlagP(flags, 512)))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count store outside a running-count frame body"))
	} else if (c < alLen(soffs)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " below the saved callee roots"))
	} else if (c > 50) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " above the running-count limit 50"))
	} else if (rsp > alWrap((-8 * alWrap((c + 2))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " exceeds allocated stack rsp=", alStr(rsp)))
	} else if alTruthy(xavAmirRslotsHasGcP(nth(6, st), framed, hasPushi, c)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": GC slot count ", alStr(c), " covers a raw/uninit slot"))
	} else {
		return alValues(true, xavAmirMkSt(
			rsp,
			c,
			xavHiSet(flags, c),
			nth(3, st),
			nth(4, st),
			nth(5, st),
			nth(6, st),
			soffs,
			nth(8, st),
			nth(9, st),
		), nil)
	}
}

// Update value-kind, raw-slots & nfx for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!)
func xavAmirUpdateVkind(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, rsp int64, framed bool, hasPushi bool, nslots int64, amask int64, aux int64, vk int64, rslots XaiRslotsMap, nfx int64, codeLbls XaiStrSet) any {
	op := alHead(ins)
	gcLo := alWrap((-8 * alWrap((nslots + 1))))
	__xar_case_k := op
	switch __xar_case_k {
	case 140:
		d := nth(2, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 141, 143:
		d := nth(1, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 145:
		d := nth(2, ins)
		return alValues(xavVkSet(vk, d, 2), rslots, xavNfxClr(nfx, d))
	case 142:
		base := nth(1, ins)
		off := nth(2, ins)
		imm := nth(3, ins)
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			if (((roff & 7) == 0) && (roff <= -16)) {
				if alEqual(imm, 7) {
					return alValues(vk, alPut(rslots, roff, alSym("nfx")), nfx)
				} else if alEqual(alMod(imm, 8), 0) {
					return alValues(vk, func() any { if alHas(rslots, roff) { return alDel(rslots, roff) }; return rslots }(), nfx)
				} else {
					return alValues(vk, alPut(rslots, roff, true), nfx)
				}
			} else {
				return alValues(vk, xavAmirTaintStoreRange(roff, alWrap((roff + 8)), gcLo, rslots), nfx)
			}
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 144:
		base := nth(1, ins)
		off := nth(2, ins)
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			return alValues(vk, xavAmirTaintStoreRange(roff, alWrap((roff + 2)), gcLo, rslots), nfx)
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 148:
		dst := nth(1, ins)
		base := nth(2, ins)
		idx := nth(3, ins)
		disp := nth(5, ins)
		bk := xavVkGet(vk, base)
		ik := xavVkGet(vk, idx)
		k := func() any {
			if ((bk == 2) ||
				(ik == 2) ||
				alTruthy(xavNfxP(nfx, base)) ||
				alTruthy(xavNfxP(nfx, idx)) ||
				(!((disp & 7) == 0))) {
				return 2
			} else if ((bk == 1) && (ik == 1)) {
				return 1
			} else {
				return 3
			}
		}()
		return alValues(xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst))
	case 150:
		return alValues(vk, rslots, nfx)
	case 12:
		dst := nth(1, ins)
		imm := nth(2, ins)
		if ((imm == 8) &&
			(!(prevIns == nil)) &&
			(alHead(prevIns) == 35) &&
			(nth(1, prevIns) == dst) &&
			(nth(2, prevIns) == 8) &&
			alTruthy(xavAmirHdrHasP(prevAux, dst))) {
			return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxClr(nfx, dst))
		} else {
			return xavUpdateVkind(
				ins,
				prevIns,
				prevVk,
				prevNfx,
				rsp,
				framed,
				nslots,
				vk,
				rslots,
				nil,
				nfx,
				codeLbls,
			)
		}
	case 37:
		d := nth(1, ins)
		s := nth(2, ins)
		isFxProd := alOr(xavAmirFxHasP(aux, d), func() any { return xavAmirFxHasP(aux, s) })
		if alTruthy(isFxProd) {
			return alValues(xavVkSet(vk, d, 1), rslots, xavNfxClr(nfx, d))
		} else {
			return xavUpdateVkind(
				ins,
				prevIns,
				prevVk,
				prevNfx,
				rsp,
				framed,
				nslots,
				vk,
				rslots,
				nil,
				nfx,
				codeLbls,
			)
		}
	case 11:
		dst := nth(1, ins)
		imm := nth(2, ins)
		if ((!((amask & xavBit(dst)) == 0)) && (imm >= 1) && (imm <= 6)) {
			return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxSet(nfx, dst))
		} else {
			return xavUpdateVkind(
				ins,
				prevIns,
				prevVk,
				prevNfx,
				rsp,
				framed,
				nslots,
				vk,
				rslots,
				nil,
				nfx,
				codeLbls,
			)
		}
	case 14:
		dst := nth(1, ins)
		base := nth(2, ins)
		disp := nth(3, ins)
		if ((!((amask & xavBit(base)) == 0)) && (!((disp & 7) == 0))) {
			return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxSet(nfx, dst))
		} else if ((disp == -8) &&
			(!(prevIns == nil)) &&
			(alHead(prevIns) == 35) &&
			(nth(1, prevIns) == base) &&
			(nth(2, prevIns) == 8) &&
			alTruthy(xavAmirHdrHasP(prevAux, base))) {
			return alValues(xavVkSet(vk, dst, 1), rslots, xavNfxClr(nfx, dst))
		} else {
			return xavUpdateVkind(
				ins,
				prevIns,
				prevVk,
				prevNfx,
				rsp,
				framed,
				nslots,
				vk,
				rslots,
				nil,
				nfx,
				codeLbls,
			)
		}
	case 2:
		dst := nth(1, ins)
		base := nth(2, ins)
		off := nth(3, ins)
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			if (((roff & 7) == 0) && (roff <= -16)) {
				rtag := alGet(rslots, roff)
				return alValues(xavVkSet(
					vk,
					dst,
					func() any {
						if alEq(rtag, alSym("nfx")) {
							return 1
						} else if alEq(rtag, alSym("uninit")) {
							return 3
						} else if (!(rtag == nil)) {
							return 2
						} else if alTruthy(xavAmirIsGcSlotP(framed, hasPushi, nslots, roff)) {
							return 1
						} else {
							return 3
						}
					}(),
				), rslots, xavNfxPut(nfx, dst, alEq(rtag, alSym("nfx"))))
			} else {
				return alValues(xavVkSet(vk, dst, 3), rslots, xavNfxClr(nfx, dst))
			}
		} else {
			return alValues(xavVkSet(vk, dst, 3), rslots, xavNfxClr(nfx, dst))
		}
	case 3:
		base := nth(1, ins)
		off := nth(2, ins)
		src := nth(3, ins)
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			if (((roff & 7) == 0) && (roff <= -16)) {
				sk := xavVkGet(vk, src)
				if ((sk == 2) || (sk == 0)) {
					return alValues(vk, alPut(rslots, roff, true), nfx)
				} else if alTruthy(xavNfxP(nfx, src)) {
					return alValues(vk, alPut(rslots, roff, alSym("nfx")), nfx)
				} else {
					return alValues(vk, func() any { if alHas(rslots, roff) { return alDel(rslots, roff) }; return rslots }(), nfx)
				}
			} else {
				return alValues(vk, xavAmirTaintStoreRange(roff, alWrap((roff + 8)), gcLo, rslots), nfx)
			}
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 39, 136:
		base := nth(1, ins)
		off := nth(2, ins)
		width := func() any { if (op == 136) { return 4 }; return 1 }()
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			return alValues(vk, xavAmirTaintStoreRange(roff, alWrap((roff + width)), gcLo, rslots), nfx)
		} else {
			return alValues(vk, rslots, nfx)
		}
	case 72, 73, 74:
		base := nth(1, ins)
		off := nth(2, ins)
		d := func() any { if (op == 74) { return 0 }; return nth(3, ins) }()
		nrslots := func() any {
			if (alTruthy(framed) && ((base == 5) || (base == 4))) {
				roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
				return xavAmirTaintStoreRange(roff, alWrap((roff + 8)), gcLo, rslots)
			} else {
				return rslots
			}
		}()
		return alValues(xavVkSet(vk, d, 3), nrslots, xavNfxClr(nfx, d))
	case 96, 98, 107, 115, 122, 128, 151:
		base := nth(1, ins)
		off := nth(2, ins)
		width := func() any {
			__xar_case_k_2 := op
			switch __xar_case_k_2 {
			case 115:
				return 4
			case 96:
				return 8
			case 98, 151:
				return 16
			default:
				return 32
			}
		}()
		if (alTruthy(framed) && ((base == 5) || (base == 4))) {
			roff := func() any { if (base == 5) { return off }; return alWrap((alWrap((rsp + 8)) + off)) }()
			return alValues(vk, xavAmirTaintStoreRange(roff, alWrap((roff + width)), gcLo, rslots), nfx)
		} else {
			return alValues(vk, rslots, nfx)
		}
	default:
		return xavUpdateVkind(
			ins,
			prevIns,
			prevVk,
			prevNfx,
			rsp,
			framed,
			nslots,
			vk,
			rslots,
			nil,
			nfx,
			codeLbls,
		)
	}
}

// Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
func xavAmirStepInst(ins []any, prevIns any, prevVk int64, prevAux int64, prevNfx int64, st []any, fnName string, idx int64, metaNgc any, isJtblLast bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet) any {
	op := alHead(ins)
	rsp := nth(0, st)
	nslots := nth(1, st)
	flags := nth(2, st)
	amask := nth(3, st)
	r12b := nth(4, st)
	vk := nth(5, st)
	rslots := nth(6, st)
	soffs := nth(7, st)
	aux := nth(8, st)
	nfx := nth(9, st)
	framed := xavFlagP(flags, 1)
	hasPushi := xavFlagP(flags, 2)
	rbpSaved := xavFlagP(flags, 4)
	inGcPro := xavFlagP(flags, 512)
	strictNoalloc := nth(0, rtTbls)
	_rmask, wmask, _xrm, _xwm := xavAmirRwMasks(ins)
	mkind, base, disp, width := xavAmirMemInfo(ins)
	isWr := ((mkind == 3) || (mkind == 4) || (mkind == 5))
	isFlt := (mkind == 5)
	isSibWr := (mkind == 7)
	isBd := ((mkind >= 1) && (mkind <= 5))
	rbpOff := func() any { if (base == 5) { return disp }; return alWrap((alWrap((rsp + 8)) + disp)) }()
	rbpEnd := alWrap((rbpOff + width))
	gcLo := alWrap((-8 * alWrap((nslots + 1))))
	nhi := func() any { if (xavHi(flags) > nslots) { return xavHi(flags) }; return nslots }()
	gcHi := alWrap((-8 * alWrap((nhi + 1))))
	isUncountedCsSave := alAnd(
		framed,
		func() any {
			return alAnd(
				hasPushi,
				func() any {
					return ((nslots == 0) &&
						(op == 3) &&
						(base == 5) &&
						(!(xavAmirCsSavedBit(nth(3, ins)) == 0)) &&
						(!(alTruthy(xavFlagP(flags, xavAmirCsSavedBit(nth(3, ins)))))) &&
						(!(alTruthy(xavFlagP(flags, xavAmirCsDirtyBit(nth(3, ins)))))))
				},
			)
		},
	)
	if ((op == 142) && alEq(nth(1, ins), 5) && alEq(nth(2, ins), -8)) {
		return xavAmirCountStore(ins, st, fnName, idx)
	} else if (alTruthy(xavFlagP(flags, 1024)) &&
		alTruthy(framed) &&
		((mkind == 1) || (mkind == 2)) &&
		((base == 5) || (base == 4)) &&
		(metaNgc > 0) &&
		alTruthy(xavAmirUninitGcReadP(rslots, rbpOff, width, metaNgc))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": read of a GC slot never written or left unscanned across a GC call"))
	} else if (alTruthy(xavFlagP(flags, 1024)) &&
		alTruthy(framed) &&
		(op == 14) &&
		(nth(2, ins) == 5) &&
		(metaNgc > 0) &&
		(nth(3, ins) <= -16) &&
		(nth(3, ins) >= alWrap((-8 * alWrap((metaNgc + 1))))) &&
		(nth(3, ins) < gcLo)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": address of GC slot [rbp", alStr(nth(3, ins)), "] escapes outside the counted window (nslots=", alStr(nslots), ")"))
	} else if (alTruthy(isSibWr) && ((base == 5) || (base == 4))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden SIB store via ", xavRegName(base)))
	} else if (alTruthy(isBd) && (!alTruthy(framed)) && (base == 4) && (disp < 0)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed access [rsp+", alStr(disp), "] below rsp"))
	} else if (alTruthy(isBd) &&
		(!alTruthy(framed)) &&
		alTruthy(isWr) &&
		(base == 4) &&
		alTruthy(func() any { if alTruthy(rbpSaved) { return (alWrap((alWrap((rsp + disp)) + width)) > -8) }; return (alWrap((alWrap((rsp + disp)) + width)) > 0) }())) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed write overlaps saved rbp/caller frame"))
	} else if (alTruthy(isBd) && (!alTruthy(framed)) && alTruthy(isWr) && (base == 5)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unframed write through caller [rbp+", alStr(disp), "]"))
	} else if (alTruthy(isBd) &&
		alTruthy(framed) &&
		((base == 5) || (base == 4)) &&
		(rbpOff < alWrap((rsp + 8)))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": frame access below current rsp"))
	} else if (alTruthy(isBd) &&
		alTruthy(framed) &&
		alTruthy(isWr) &&
		((base == 5) || (base == 4)) &&
		(rbpEnd > -8)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)"))
	} else if (alTruthy(isBd) &&
		alTruthy(framed) &&
		alTruthy(isWr) &&
		((base == 5) || (base == 4)) &&
		(!alTruthy(isUncountedCsSave)) &&
		alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, rbpOff, rbpEnd))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 write overwrites saved callee-saved register slot"))
	} else if (alTruthy(isBd) &&
		alTruthy(framed) &&
		alTruthy(hasPushi) &&
		alTruthy(isFlt) &&
		((base == 5) || (base == 4)) &&
		(nhi > 0) &&
		(rbpOff < -8) &&
		(rbpEnd > gcHi)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R2 violation: unboxed float/SIMD write overlaps GC-root slots"))
	} else if (!((wmask & 8192) == 0)) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden write to nursery limit reg r13"))
	} else if ((!((wmask & 4096) == 0)) &&
		(!(((op == 11) && (nth(1, ins) == 12) && (nth(2, ins) > 0) && ((nth(2, ins) & 7) == 0)) ||
			((op == 14) &&
				(nth(1, ins) == 12) &&
				(!((amask & xavBit(nth(2, ins))) == 0)) &&
				(nth(3, ins) > 0) &&
				((nth(3, ins) & 7) == 0)) ||
			((op == 1) && (nth(1, ins) == 12) && (!((r12b & xavBit(nth(2, ins))) == 0)))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unauthorized write to nursery pointer r12"))
	} else if ((!((wmask & 32) == 0)) &&
		(!(((op == 1) &&
				(nth(1, ins) == 5) &&
				(nth(2, ins) == 4) &&
				(!alTruthy(framed)) &&
				(rsp == -8) &&
				alTruthy(rbpSaved)) ||
			((op == 19) && (nth(1, ins) == 5) && alTruthy(rbpSaved) && (rsp == -8))))) {
		return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unauthorized write to frame pointer rbp"))
	} else {
		wCs := (wmask & 49160)
		savedCsRegs := (func() any { if alTruthy(xavFlagP(flags, 8)) { return 8 }; return 0 }() | (func() any { if alTruthy(xavFlagP(flags, 16)) { return 16384 }; return 0 }() | func() any { if alTruthy(xavFlagP(flags, 32)) { return 32768 }; return 0 }()))
		unsavedW := (wCs & (savedCsRegs ^ 65535))
		if (!(unsavedW == 0)) {
			return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: write to unsaved callee-saved reg ", xavRegName(xavFirstBitLoop(unsavedW, 0))))
		} else {
			isRest3 := ((op == 2) &&
				(nth(1, ins) == 3) &&
				(nth(2, ins) == 5) &&
				alHas(soffs, 3) &&
				(nth(3, ins) == alGet(soffs, 3)))
			isRest14 := ((op == 2) &&
				(nth(1, ins) == 14) &&
				(nth(2, ins) == 5) &&
				alHas(soffs, 14) &&
				(nth(3, ins) == alGet(soffs, 14)))
			isRest15 := ((op == 2) &&
				(nth(1, ins) == 15) &&
				(nth(2, ins) == 5) &&
				alHas(soffs, 15) &&
				(nth(3, ins) == alGet(soffs, 15)))
			f1 := func() any {
				if alTruthy(isRest3) {
					return xavFlagClr(flags, 64)
				} else if (!((wmask & 8) == 0)) {
					return xavFlagSet(flags, 64)
				} else {
					return flags
				}
			}()
			f2 := func() any {
				if alTruthy(isRest14) {
					return xavFlagClr(f1, 128)
				} else if (!((wmask & 16384) == 0)) {
					return xavFlagSet(f1, 128)
				} else {
					return f1
				}
			}()
			f3 := func() any {
				if alTruthy(isRest15) {
					return xavFlagClr(f2, 256)
				} else if (!((wmask & 32768) == 0)) {
					return xavFlagSet(f2, 256)
				} else {
					return f2
				}
			}()
			f3b := func() any { if (!((wmask & 512) == 0)) { return xavFlagClr(f3, 2048) }; return f3 }()
			mvCmovP := xavAmirMvCmovOkP(
				prevIns,
				ins,
				alAnd(
					xavFlagP(f3b, 4096),
					func() any {
						return alAnd(xavFlagP(f3b, 8192), func() any { return xavFlagP(f3b, 16384) })
					},
				),
				vk,
			)
			f3c := func() any {
				if ((op == 18) ||
					(op == 19) ||
					(op == 20) ||
					(!((wmask & 16) == 0)) ||
					(((op == 71) || (op == 150)) && ((nth(1, ins) == 224) || (nth(1, ins) == 216)))) {
					return xavFlagClr(f3b, 28672)
				} else if ((op == 70) && (nth(1, ins) == 11) && (nth(2, ins) == 216) && alTruthy(xavFlagP(f3b, 4096))) {
					return xavFlagSet(f3b, 8192)
				} else {
					fc0 := func() any { if (!((wmask & 2048) == 0)) { return xavFlagClr(f3b, 8192) }; return f3b }()
					if ((!alTruthy(mvCmovP)) && (!((wmask & 262) == 0))) {
						return xavFlagClr(fc0, 16384)
					} else {
						return fc0
					}
				}
			}()
			f4 := func() any { if alTruthy(isUncountedCsSave) { return xavFlagSet(f3c, xavAmirCsSavedBit(nth(3, ins))) }; return f3c }()
			soffs1 := func() any { if alTruthy(isUncountedCsSave) { return alPut(soffs, nth(3, ins), disp) }; return soffs }()
			w12 := (!((wmask & 4096) == 0))
			notw := ((wmask ^ 65535) & 65535)
			am1 := func() any {
				a0 := ((amask & notw) | 4096)
				if ((op == 1) && (!((amask & xavBit(nth(2, ins))) == 0))) {
					return (a0 | xavBit(nth(1, ins)))
				} else if ((op == 14) &&
					(!((amask & xavBit(nth(2, ins))) == 0)) &&
					(nth(3, ins) >= 0) &&
					((nth(3, ins) & 7) == 0)) {
					return (a0 | xavBit(nth(1, ins)))
				} else {
					return a0
				}
			}()
			b1 := func() any {
				if alTruthy(w12) {
					return 0
				} else {
					b0 := (r12b & notw)
					if ((op == 14) &&
						(!((amask & xavBit(nth(2, ins))) == 0)) &&
						(nth(3, ins) > 0) &&
						((nth(3, ins) & 7) == 0)) {
						return (b0 | xavBit(nth(1, ins)))
					} else if ((op == 11) &&
						(nth(2, ins) > 0) &&
						((nth(2, ins) & 7) == 0) &&
						((!((amask & xavBit(nth(1, ins))) == 0)) || (!((r12b & xavBit(nth(1, ins))) == 0)))) {
						return (b0 | xavBit(nth(1, ins)))
					} else {
						return b0
					}
				}
			}()
			aux1 := xavAmirStepAux(ins, prevIns, prevAux, aux, vk, amask, wmask)
			if (op == 18) {
				r := nth(1, ins)
				nrsp := alWrap((rsp - 8))
				poff := alWrap((nrsp + 8))
				if ((r == 5) && (alTruthy(framed) || (!(rsp == 0)) || alTruthy(rbpSaved))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical push rbp"))
				} else if (alTruthy(framed) && (!alTruthy(hasPushi)) && (rsp == -8)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: framed prologue must start with push-i nslots"))
				} else if (alTruthy(framed) &&
					alTruthy(hasPushi) &&
					((poff > -16) ||
						alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, alWrap((poff + 8)))))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: push overwrites protected frame slot"))
				} else {
					csb := xavAmirCsSavedBit(r)
					isProSave := alAnd(
						framed,
						func() any {
							return alAnd(
								hasPushi,
								func() any {
									return alAnd(
										inGcPro,
										func() any {
											return alAnd(
												(nslots > 0),
												func() any {
													return alAnd(
														(!(csb == 0)),
														func() any {
															return alAnd(
																(!(alTruthy(xavFlagP(f4, csb)))),
																func() any {
																	return xavAmirIsGcSlotP(framed, hasPushi, nslots, poff)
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
					nfl := func() any {
						if ((r == 5) && (!alTruthy(framed)) && (rsp == 0) && (!alTruthy(rbpSaved))) {
							return xavFlagSet(f4, 4)
						} else if alTruthy(isProSave) {
							return xavFlagSet(f4, csb)
						} else {
							return xavFlagClr(f4, 512)
						}
					}()
					soffs2 := func() any { if alTruthy(isProSave) { return alPut(soffs1, r, poff) }; return soffs1 }()
					nrslots := func() any {
						if (alTruthy(framed) && (!alTruthy(isProSave)) && (poff <= -16)) {
							rk := xavVkGet(vk, r)
							if ((rk == 2) || (rk == 0)) {
								return alPut(rslots, poff, true)
							} else if alTruthy(xavNfxP(nfx, r)) {
								return alPut(rslots, poff, alSym("nfx"))
							} else if alHas(rslots, poff) {
								return alDel(rslots, poff)
							} else {
								return rslots
							}
						} else {
							return rslots
						}
					}()
					return alValues(true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx), nil)
				}
			} else if (op == 20) {
				imm := nth(1, ins)
				nrsp := alWrap((rsp - 8))
				poff := alWrap((nrsp + 8))
				if (alTruthy(framed) && (!alTruthy(hasPushi)) && (rsp == -8)) {
					if (imm < 0) {
						return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": negative prologue nslots ", alStr(imm)))
					} else {
						pfl := xavHiSet(xavFlagSet(xavFlagSet(f4, 2), 512), imm)
						return alValues(true, xavAmirMkSt(
							nrsp,
							imm,
							func() any { if ((metaNgc > 0) && (imm < metaNgc)) { return xavFlagSet(pfl, 1024) }; return pfl }(),
							am1,
							b1,
							vk,
							rslots,
							soffs1,
							aux1,
							nfx,
						), nil)
					}
				} else if (alTruthy(framed) &&
					alTruthy(hasPushi) &&
					((poff > -16) ||
						alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, alWrap((poff + 8)))))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: push-i overwrites protected frame slot"))
				} else {
					nfl := xavFlagClr(f4, 512)
					nrslots := func() any {
						if (alTruthy(framed) && (poff <= -16)) {
							if alEqual(imm, 7) {
								return alPut(rslots, poff, alSym("nfx"))
							} else if alEqual(alMod(imm, 8), 0) {
								if alHas(rslots, poff) {
									return alDel(rslots, poff)
								} else {
									return rslots
								}
							} else {
								return alPut(rslots, poff, true)
							}
						} else {
							return rslots
						}
					}()
					return alValues(true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx), nil)
				}
			} else if (op == 19) {
				r := nth(1, ins)
				nrsp := alWrap((rsp + 8))
				if (r == 4) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": forbidden pop rsp"))
				} else if (nrsp > 0) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": pop underflow (rsp > 0)"))
				} else if ((r == 5) && ((!alTruthy(rbpSaved)) || (!(rsp == -8)))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": non-canonical pop rbp"))
				} else if (alTruthy(framed) &&
					alTruthy(func() any {
						if alTruthy(hasPushi) {
							return alOr(
								(nrsp > -16),
								func() any {
									return xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, alWrap((nrsp + 8)))
								},
							)
						} else {
							return (nrsp > -8)
						}
					}())) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: pop rises into protected frame slot"))
				} else if (alTruthy(rbpSaved) && (!(r == 5)) && (nrsp > -8)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3/R4 violation: pop rises above saved rbp slot"))
				} else {
					poff := alWrap((rsp + 8))
					rtag := func() any { if (alTruthy(framed) && (poff <= -16)) { return alGet(rslots, poff) }; return nil }()
					nfl := func() any { if (r == 5) { return xavFlagClr(f4, 2623) }; return xavFlagClr(f4, 512) }()
					nsoffs := func() any { if (r == 5) { return map[any]any{} }; return soffs1 }()
					nrslots := func() any { if (alTruthy(framed) && alHas(rslots, poff)) { return alDel(rslots, poff) }; return rslots }()
					popVk := func() any {
						if alEq(rtag, alSym("nfx")) {
							return 1
						} else if alEq(rtag, alSym("uninit")) {
							return 3
						} else if (!(rtag == nil)) {
							return 2
						} else {
							return 3
						}
					}()
					nnfx := xavNfxPut(nfx, r, alEq(rtag, alSym("nfx")))
					return alValues(true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, xavVkSet(vk, r, popVk), nrslots, nsoffs, aux1, nnfx), nil)
				}
			} else if ((op == 1) && (nth(1, ins) == 5) && (nth(2, ins) == 4)) {
				return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagSet(f4, 1), am1, b1, vk, rslots, soffs1, aux1, nfx), nil)
			} else if ((op == 1) && (nth(1, ins) == 4) && (nth(2, ins) == 5)) {
				if (!(alTruthy(framed) && alTruthy(rbpSaved))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": illegal mov rsp, rbp"))
				} else {
					return alValues(true, xavAmirMkSt(
						-8,
						nslots,
						xavFlagClr(f4, 2619),
						am1,
						b1,
						vk,
						map[any]any{},
						map[any]any{},
						aux1,
						nfx,
					), nil)
				}
			} else if ((op == 12) && (nth(1, ins) == 4)) {
				k := nth(2, ins)
				if (alTruthy(framed) && (!alTruthy(hasPushi)) && (rsp == -8)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: framed prologue missing push-i nslots"))
				} else if ((k < 0) || (!((k & 7) == 0))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": invalid sub rsp, ", alStr(k)))
				} else {
					nrsp := alWrap((rsp - k))
					nrslots0 := func() any { if (alTruthy(framed) && alTruthy(hasPushi) && (nslots > 0)) { return xavAmirTaintGcRange(alWrap((nrsp + 8)), alWrap((rsp + 8)), gcLo, rslots) }; return rslots }()
					nrslots := func() any { if (alTruthy(framed) && alTruthy(xavFlagP(f4, 1024))) { return xavAmirUninitBelowWindow(alWrap((nrsp + 8)), alWrap((rsp + 8)), nslots, nrslots0, nil) }; return nrslots0 }()
					return alValues(true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, nrslots, soffs1, aux1, nfx), nil)
				}
			} else if ((op == 11) && (nth(1, ins) == 4)) {
				k := nth(2, ins)
				nrsp := alWrap((rsp + k))
				if ((k < 0) ||
					(!((k & 7) == 0)) ||
					(nrsp > 0) ||
					(alTruthy(rbpSaved) && (nrsp > -8)) ||
					(alTruthy(framed) &&
						alTruthy(func() any {
							if alTruthy(hasPushi) {
								return alOr(
									(nrsp > -16),
									func() any {
										return xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, alWrap((nrsp + 8)))
									},
								)
							} else {
								return (nrsp > -8)
							}
						}()))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": invalid add rsp, ", alStr(k)))
				} else {
					return alValues(true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx), nil)
				}
			} else if ((op == 9) || (op == 59)) {
				tgt := func() any { if (op == 9) { return nth(1, ins) }; return nil }()
				isTrap := alAnd((!(tgt == nil)), func() any { return xavTrapLabelP(tgt) })
				isGcCall := ((!alTruthy(isTrap)) && ((tgt == nil) || (!(alHas(strictNoalloc, tgt)))))
				if ((rsp > 0) || (!((rsp & 7) == 0))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unaligned/positive rsp=", alStr(rsp), " at call"))
				} else if alTruthy(isTrap) {
					return alValues(true, st, nil)
				} else if (alTruthy(isGcCall) && (!(alTruthy(framed) && alTruthy(hasPushi)))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: GC-capable call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }(), " without counted frame header"))
				} else if (alTruthy(isGcCall) && (metaNgc > 0) && (nslots < metaNgc) && (!(alTruthy(xavFlagP(f4, 1024))))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: push-i nslots=", alStr(nslots), " smaller than required GC slots ", alStr(metaNgc)))
				} else if (alTruthy(isGcCall) && (nslots > 0) && (rsp > alWrap((-8 * alWrap((nslots + 2)))))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R4 violation: nslots=", alStr(nslots), " exceeds allocated stack rsp=", alStr(rsp)))
				} else if (alTruthy(isGcCall) &&
					(nhi > 0) &&
					alTruthy(xavAmirRslotsBadP(rslots, framed, hasPushi, nslots, nhi))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R1 violation: raw/uninit value live in GC-root slot at call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }()))
				} else if (alTruthy(isGcCall) &&
					(nslots > 0) &&
					((alTruthy(xavFlagP(f4, 8)) && (xavVkGet(vk, 3) == 2)) ||
						(alTruthy(xavFlagP(f4, 16)) && (xavVkGet(vk, 14) == 2)) ||
						(alTruthy(xavFlagP(f4, 32)) && (xavVkGet(vk, 15) == 2)))) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R1 violation: raw unboxed value in callee-saved GC root reg at call ", func() any { if (tgt == nil) { return "<indirect>" }; return tgt }()))
				} else {
					gset, _gclr, _xset, _xclr := xavCallClobberMasks(tgt, rtTbls, map[any]any{})
					isAllocCall := (alEqual(tgt, "rt_alloc") || alEqual(tgt, "rt_alloc_slow"))
					isF64abiTgt := alAnd(stringp(tgt), func() any { return xavStrEndsWithP(tgt, "$f64") })
					isUserCall := ((!alTruthy(isF64abiTgt)) &&
						((tgt == nil) ||
							alEqual(tgt, "rt_call_clo") ||
							alEqual(tgt, "rt_b_apply") ||
							(!(alTruthy(xavStrStartsWithP(tgt, "rt_"))))))
					mvCall := alOr(isUserCall, func() any { return alEqual(tgt, "rt_b_funcall") })
					retVk := func() any { if (alTruthy(isF64abiTgt) || alTruthy(isAllocCall) || alTruthy(xavRtI64UnboxP(tgt))) { return 2 }; return 1 }()
					vk0 := xavVkClobberMaskLoop(vk, gset, 0)
					vk1a := xavVkSet(vk0, 0, retVk)
					vk1 := func() any { if alTruthy(isUserCall) { return xavVkSet(xavVkSet(xavVkSet(vk1a, 2, 1), 1, 1), 8, 1) }; return vk1a }()
					nam := func() any { if alTruthy(isGcCall) { return func() any { if alTruthy(isAllocCall) { return 4097 }; return 4096 }() }; return ((am1 & 53256) | 4096) }()
					nb1 := func() any { if alTruthy(isGcCall) { return 0 }; return (b1 & 53256) }()
					naux := xavAmirPackAux(0, (alShr(aux1, 16) & 49160), 0)
					nnfx0 := (nfx & ((gset ^ 65535) & 65535))
					nnfx := xavNfxPut(nnfx0, 0, xavRtNonfxRetP(tgt))
					nflCall := func() any {
						fc := xavFlagClr(f4, 31232)
						if alTruthy(mvCall) {
							return xavFlagSet(fc, 16384)
						} else {
							return fc
						}
					}()
					return alValues(true, xavAmirMkSt(
						rsp,
						nslots,
						nflCall,
						nam,
						nb1,
						vk1,
						func() any { if (alTruthy(isGcCall) && alTruthy(framed) && alTruthy(xavFlagP(f4, 1024))) { return xavAmirUninitBelowWindow(alWrap((rsp + 8)), -8, nslots, rslots, true) }; return rslots }(),
						soffs1,
						naux,
						nnfx,
					), nil)
				}
			} else if (op == 21) {
				if (!(rsp == 0)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: ret with non-zero rsp=", alStr(rsp)))
				} else if (alTruthy(framed) || alTruthy(rbpSaved)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: ret with unpopped frame"))
				} else if (!((f4 & 448) == 0)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: ret with unrestored callee-saved reg"))
				} else {
					return alValues(true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx), nil)
				}
			} else if ((op == 7) || (op == 8)) {
				tgt := nth(1, ins)
				if (alHas(l2b, xavLblKey(tgt)) || alTruthy(xavTrapLabelP(tgt))) {
					return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx), nil)
				} else if (!(rsp == 0)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: tail jmp to ", alStr(tgt), " with rsp=", alStr(rsp)))
				} else if (alTruthy(framed) || alTruthy(rbpSaved)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: tail jmp to ", alStr(tgt), " with unpopped frame"))
				} else if (!((f4 & 448) == 0)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: tail jmp to ", alStr(tgt), " with dirty callee-saved reg"))
				} else {
					return alValues(true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx), nil)
				}
			} else if (op == 60) {
				if alTruthy(isJtblLast) {
					return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx), nil)
				} else if (!(rsp == 0)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: indirect tail jmp-r with rsp=", alStr(rsp)))
				} else if (alTruthy(framed) || alTruthy(rbpSaved)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: indirect tail jmp-r with unpopped frame"))
				} else if (!((f4 & 448) == 0)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": R3 violation: indirect tail jmp-r with dirty callee-saved reg"))
				} else {
					return alValues(true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx), nil)
				}
			} else {
				if (!((wmask & 16) == 0)) {
					return alValues(nil, st, alCat(fnName, "@", alStr(idx), ": unauthorized write to rsp"))
				} else if alTruthy(mvCmovP) {
					d := nth(2, ins)
					s := nth(3, ins)
					nvk := xavVkSet(vk, d, 1)
					nnfx := xavNfxPut(nfx, d, alOr(xavNfxP(nfx, d), func() any { return xavNfxP(nfx, s) }))
					return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, nvk, rslots, soffs1, aux1, nnfx), nil)
				} else {
					nvk, nrslots, nnfx := xavAmirUpdateVkind(
	ins,
	prevIns,
	prevVk,
	prevAux,
	prevNfx,
	rsp,
	framed,
	hasPushi,
	nhi,
	amask,
	aux,
	vk,
	rslots,
	nfx,
	codeLbls,
)
					return alValues(true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512), am1, b1, nvk, nrslots, soffs1, aux1, nnfx), nil)
				}
			}
		}
	}
}

// Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
func xavVkClobberMaskLoop(vk int64, mask int64, r int64) int64 {
	if (r >= 16) {
		return vk
	} else {
		vk1 := func() any { if (!((mask & xavBit(r)) == 0)) { return xavVkSet(vk, r, 2) }; return vk }()
		return xavVkClobberMaskLoop(vk1, mask, alWrap((r + 1)))
	}
}

// Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
// with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
func xavAmirMvCmovOkP(prevIns any, ins []any, mvCntOk bool, vk int64) bool {
	return alAnd(
		mvCntOk,
		func() any {
			return alAnd(
				(!(prevIns == nil)),
				func() any {
					return alAnd(
						(alHead(prevIns) == 10),
						func() any {
							return alAnd(
								(nth(1, prevIns) == 11),
								func() any {
									return alAnd(
										(alHead(ins) == 76),
										func() any {
											return alAnd(
												alEqual(nth(1, ins), "le"),
												func() any {
													return alAnd(
														(xavVkGet(vk, nth(3, ins)) == 1),
														func() any {
															return func() any {
																k := nth(2, prevIns)
																d := nth(2, ins)
																return (((k == 1) && (d == 2)) || ((k == 2) && (d == 1)) || ((k == 3) && (d == 8)))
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
}

// Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
// proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
func xavAmirFallthroughMvMarkerP(imap XaiInstVec, s int64, e int64, l2b XaiStrIntMap, fallBlk int64) bool {
	return alAnd(
		(alWrap((e - s)) >= 3),
		func() any {
			return func() any {
				i2 := alAt(imap, alWrap((e - 3)))
				i1 := alAt(imap, alWrap((e - 2)))
				i0 := alAt(imap, alWrap((e - 1)))
				return alAnd(
					(alHead(i2) == 70),
					func() any {
						return alAnd(
							(nth(2, i2) == 224),
							func() any {
								return alAnd(
									(alHead(i1) == 22),
									func() any {
										return alAnd(
											(nth(1, i1) == nth(1, i2)),
											func() any {
												return alAnd(
													(nth(2, i1) == 4),
													func() any {
														return alAnd(
															((alHead(i0) == 5) || (alHead(i0) == 6)),
															func() any {
																return alAnd(
																	alEqual(nth(1, i0), "ne"),
																	func() any {
																		return func() any {
																			tgt := nth(2, i0)
																			return alOr(
																				xavTrapLabelP(tgt),
																				func() any {
																					return func() any {
																						tk := xavLblKey(tgt)
																						return (alHas(l2b, tk) && (!(alGet(l2b, tk) == fallBlk)))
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
					},
				)
			}()
		},
	)
}

// Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
// proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
func xavAmirFallthroughCatchPtrP(imap XaiInstVec, s int64, e int64) bool {
	return ((alWrap((e - s)) >= 3) &&
		alEqual(alAt(imap, alWrap((e - 3))), []any{70, 9, 208}) &&
		alEqual(alAt(imap, alWrap((e - 2))), []any{10, 9, 0}) &&
		alEqual(alAt(imap, alWrap((e - 1))), []any{5, "e", "rt_unwind_return"}))
}

// Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
// that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
func xavAmirCatchArenaUnwindP(imap XaiInstVec, idx int64, end int64) bool {
	return ((alWrap((idx + 20)) == end) &&
		alEqual(alAt(imap, idx), []any{18, 7}) &&
		alEqual(alAt(imap, alWrap((idx + 1))), []any{18, 2}) &&
		alEqual(alAt(imap, alWrap((idx + 2))), []any{18, 1}) &&
		alEqual(alAt(imap, alWrap((idx + 3))), []any{18, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 4))), []any{18, 9}) &&
		alEqual(alAt(imap, alWrap((idx + 5))), []any{1, 10, 4}) &&
		alEqual(alAt(imap, alWrap((idx + 6))), []any{31, 4, -16}) &&
		alEqual(alAt(imap, alWrap((idx + 7))), []any{18, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 8))), []any{12, 4, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 9))), []any{2, 7, 9, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 10))), []any{1, 6, 9}) &&
		alEqual(alAt(imap, alWrap((idx + 11))), []any{9, "rt_arena_unwind_to"}) &&
		alEqual(alAt(imap, alWrap((idx + 12))), []any{11, 4, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 13))), []any{19, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 14))), []any{1, 4, 10}) &&
		alEqual(alAt(imap, alWrap((idx + 15))), []any{19, 9}) &&
		alEqual(alAt(imap, alWrap((idx + 16))), []any{19, 8}) &&
		alEqual(alAt(imap, alWrap((idx + 17))), []any{19, 1}) &&
		alEqual(alAt(imap, alWrap((idx + 18))), []any{19, 2}) &&
		alEqual(alAt(imap, alWrap((idx + 19))), []any{19, 7}))
}

// Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
// publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
func xavAmirCatchRetTailP(imap XaiInstVec, idx int64, end int64) bool {
	return alAnd(
		(alWrap((idx + 11)) == end),
		func() any {
			return alAnd(
				func() any {
					i0 := alAt(imap, idx)
					return (pairp(i0) &&
						(xavListLen(i0) == 3) &&
						(alHead(i0) == 4) &&
						(nth(1, i0) == 11) &&
						numberp(nth(2, i0)) &&
						(nth(2, i0) >= 2) &&
						(nth(2, i0) <= 8))
				}(),
				func() any {
					return (alEqual(alAt(imap, alWrap((idx + 1))), []any{71, 216, 11}) &&
						alEqual(alAt(imap, alWrap((idx + 2))), []any{2, 10, 9, 16}) &&
						alEqual(alAt(imap, alWrap((idx + 3))), []any{71, 224, 10}) &&
						alEqual(alAt(imap, alWrap((idx + 4))), []any{2, 10, 9, 0}) &&
						alEqual(alAt(imap, alWrap((idx + 5))), []any{71, 208, 10}) &&
						alEqual(alAt(imap, alWrap((idx + 6))), []any{2, 5, 9, 8}) &&
						alEqual(alAt(imap, alWrap((idx + 7))), []any{2, 4, 9, 16}) &&
						alEqual(alAt(imap, alWrap((idx + 8))), []any{2, 11, 9, 24}) &&
						alEqual(alAt(imap, alWrap((idx + 9))), []any{1, 0, 7}) &&
						alEqual(alAt(imap, alWrap((idx + 10))), []any{60, 11}))
				},
			)
		},
	)
}

// Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting conservative exception-catch edges whenever a local handler address is loaded via `lea`.
func xavAmirExecBlk(idx int64, end int64, imap XaiInstVec, st []any, fnName string, metaNgc any, isJtbl bool, l2b XaiStrIntMap, rtTbls []any, codeLbls XaiStrSet, catchEdges XaiEdgeList, prevIns any, prevVk int64, prevAux int64, prevNfx int64) any {
	if (idx >= end) {
		return alValues(true, st, catchEdges, nil)
	} else if (alTruthy(xavAmirCatchArenaUnwindP(imap, idx, end)) &&
		alTruthy(func() any {
			rsp := nth(0, st)
			fl := nth(2, st)
			soffs := nth(7, st)
			return alAnd(
				xavFlagP(fl, 2048),
				func() any {
					return alAnd(
						xavFlagP(fl, 1),
						func() any {
							return alAnd(
								xavFlagP(fl, 2),
								func() any {
									return ((!(alTruthy(xavFlagP(fl, 512)))) &&
										(rsp <= -16) &&
										((rsp & 7) == 0) &&
										(!(alTruthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, alWrap((rsp - 32)), alWrap((rsp + 8)))))))
								},
							)
						},
					)
				},
			)
		}())) {
		nst := xavAmirMkSt(
			nth(0, st),
			nth(1, st),
			xavFlagClr(nth(2, st), 29184),
			((nth(3, st) & 53256) | 4096),
			(nth(4, st) & 53256),
			xavVkClobberMaskLoop(nth(5, st), 3137, 0),
			nth(6, st),
			nth(7, st),
			xavAmirPackAux(0, (alShr(nth(8, st), 16) & 49160), 0),
			(nth(9, st) & 62398),
		)
		return alValues(true, nst, catchEdges, nil)
	} else if (alTruthy(xavAmirCatchRetTailP(imap, idx, end)) &&
		alTruthy(func() any {
			rsp := nth(0, st)
			fl := nth(2, st)
			return alAnd(
				xavFlagP(fl, 2048),
				func() any {
					return alAnd(
						xavFlagP(fl, 1),
						func() any {
							return alAnd(
								xavFlagP(fl, 2),
								func() any {
									return ((!(alTruthy(xavFlagP(fl, 512)))) && (rsp <= 0) && ((rsp & 7) == 0))
								},
							)
						},
					)
				},
			)
		}())) {
		return alValues(true, st, catchEdges, nil)
	} else {
		ins := alAt(imap, idx)
		isLast := (idx == alWrap((end - 1)))
		curVk := nth(5, st)
		curAux := nth(8, st)
		curNfx := nth(9, st)
		ok, nst, err := xavAmirStepInst(
	ins,
	prevIns,
	prevVk,
	prevAux,
	prevNfx,
	st,
	fnName,
	idx,
	metaNgc,
	alAnd(isLast, func() any { return isJtbl }),
	l2b,
	rtTbls,
	codeLbls,
)
		if (ok == nil) {
			return alValues(nil, st, catchEdges, err)
		} else {
			ce2 := func() any {
				if ((alHead(ins) == 15) && alHas(l2b, xavLblKey(nth(2, ins)))) {
					hblk := alGet(l2b, xavLblKey(nth(2, ins)))
					hvk := xavVkSet(xavVkClobberMaskLoop(nth(5, nst), 4038, 0), 0, 1)
					hst := xavAmirMkSt(
						nth(0, nst),
						nth(1, nst),
						xavFlagSet(xavFlagClr(nth(2, nst), 14848), 16384),
						4096,
						0,
						hvk,
						nth(6, nst),
						nth(7, nst),
						xavAmirPackAux(0, (alShr(nth(8, nst), 16) & 49160), 0),
						(nth(9, nst) & 53256),
					)
					return alCons(alCons(hblk, hst), catchEdges)
				} else {
					return catchEdges
				}
			}()
			return xavAmirExecBlk(
				alWrap((idx + 1)),
				end,
				imap,
				nst,
				fnName,
				metaNgc,
				isJtbl,
				l2b,
				rtTbls,
				codeLbls,
				ce2,
				ins,
				curVk,
				curAux,
				curNfx,
			)
		}
	}
}

// Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
func xavAmirPropEdges(edges XaiEdgeList, inStates XaiStateMap, wl XaiIntList, fnName string) (any, any, any, any) {
	if (edges == nil) {
		return true, inStates, wl, nil
	} else {
		e := alHead(edges)
		tgt := alHead(e)
		st := alTail(e)
		if (!(alHas(inStates, tgt))) {
			return xavAmirPropEdges(alTail(edges), alPut(inStates, tgt, st), alCons(tgt, wl), fnName)
		} else {
			ok, mrg := xavAmirStMerge(alGet(inStates, tgt), st, fnName, tgt)
			if (ok == nil) {
				return nil, inStates, wl, mrg
			} else if alTruthy(xavAmirStEqP(alGet(inStates, tgt), mrg)) {
				return xavAmirPropEdges(alTail(edges), inStates, wl, fnName)
			} else {
				return xavAmirPropEdges(alTail(edges), alPut(inStates, tgt, mrg), alCons(tgt, wl), fnName)
			}
		}
	}
}

// Pair each successor key in `succs` with the same outgoing state `st`.
func xavAmirMakeEdges[A any, B any](succs []A, st B, acc []struct{ Head A; Tail B }) []struct{ Head A; Tail B } {
	if (succs == nil) {
		return acc
	} else {
		return xavAmirMakeEdges(alTail(succs), st, alCons(alCons(alHead(succs), st), acc))
	}
}

// Recognize AIR switch jump-table dispatch:
//   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
// Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!).
func xavAmirJtblFindMov(imap XaiInstVec, startIdx int64, curIdx int64, dstReg int64, rem int64) any {
	if ((curIdx < startIdx) || (rem < 0)) {
		return nil
	} else {
		ins := alAt(imap, curIdx)
		if ((alHead(ins) == 44) && (nth(1, ins) == dstReg)) {
			if (curIdx > startIdx) {
				i2 := alAt(imap, alWrap((curIdx - 1)))
				if ((alHead(i2) == 15) &&
					(nth(1, i2) == nth(2, ins)) &&
					stringp(nth(2, i2)) &&
					alTruthy(xavStrStartsWithP(nth(2, i2), "xjtbl_"))) {
					return nth(2, i2)
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			_r, wm, _xr, _xw := xavAmirRwMasks(ins)
			if (!((wm & xavBit(dstReg)) == 0)) {
				return nil
			} else {
				return xavAmirJtblFindMov(imap, startIdx, alWrap((curIdx - 1)), dstReg, alWrap((rem - 1)))
			}
		}
	}
}

// Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
func xavAmirCollectXjtaLoop(llist []any, l2b XaiStrIntMap, acc XaiIntList) XaiIntList {
	if (llist == nil) {
		return acc
	} else {
		lbl := alHead(llist)
		if (stringp(lbl) &&
			(alTruthy(xavStrStartsWithP(lbl, "xjta_")) || alTruthy(xavStrStartsWithP(lbl, "xjtd_")))) {
			return xavAmirCollectXjtaLoop(alTail(llist), l2b, alCons(alGet(l2b, xavLblKey(lbl)), acc))
		} else {
			return xavAmirCollectXjtaLoop(alTail(llist), l2b, acc)
		}
	}
}

// Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) to all `xjta_*`/`xjtd_*` arms.
func xavAmirBlockSuccs(b int64, nb int64, bmap XaiIntListMap, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string) (any, any, any) {
	br := alGet(bmap, b)
	s := nth(0, br)
	e := nth(1, br)
	lastIdx := alWrap((e - 1))
	ins := alAt(imap, lastIdx)
	op := alHead(ins)
	if (op == 60) {
		tlbl := xavAmirJtblFindMov(imap, s, alWrap((lastIdx - 1)), nth(1, ins), 3)
		if (!(tlbl == nil)) {
			js := xavAmirCollectXjtaLoop(llist, l2b, nil)
			if (js == nil) {
				return nil, nil, nil
			} else {
				return js, true, nil
			}
		} else {
			return xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName)
		}
	} else {
		return xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName)
	}
}

// Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance and `nfx` along the ZF=1 edge (`fx-blk`)
// and setting `r9-catch-ptr` (2048) / `mv-marker-ok` (4096) along `fall-blk` when proven on the block exit.
func xavAmirMakeEdgesFx(succs XaiIntList, st []any, fallBlk int64, fxBlk int64, fxMask int64, catchFallP bool, mvFallP bool, acc XaiEdgeList) XaiEdgeList {
	if (succs == nil) {
		return acc
	} else {
		sb := alHead(succs)
		doFx := ((!(fxMask == 0)) && (sb == fxBlk))
		doCp := alAnd(catchFallP, func() any { return (sb == fallBlk) })
		doMv := alAnd(mvFallP, func() any { return (sb == fallBlk) })
		est := func() any {
			if (alTruthy(doFx) || alTruthy(doCp) || alTruthy(doMv)) {
				fl0 := nth(2, st)
				fl1 := func() any { if alTruthy(doCp) { return xavFlagSet(fl0, 2048) }; return fl0 }()
				nfl := func() any { if alTruthy(doMv) { return xavFlagSet(fl1, 4096) }; return fl1 }()
				aux := nth(8, st)
				nfxm := ((fxMask ^ 65535) & 65535)
				naux := func() any {
					if alTruthy(doFx) {
						return xavAmirPackAux(
							(aux & 65535),
							((alShr(aux, 16) & 65535) | fxMask),
							((alShr(aux, 32) & 65535) & nfxm),
						)
					} else {
						return aux
					}
				}()
				nnfx := func() any { if alTruthy(doFx) { return (nth(9, st) & nfxm) }; return nth(9, st) }()
				return xavAmirMkSt(
					nth(0, st),
					nth(1, st),
					nfl,
					nth(3, st),
					nth(4, st),
					nth(5, st),
					nth(6, st),
					nth(7, st),
					naux,
					nnfx,
				)
			} else {
				return st
			}
		}()
		return xavAmirMakeEdgesFx(
			alTail(succs),
			st,
			fallBlk,
			fxBlk,
			fxMask,
			catchFallP,
			mvFallP,
			alCons(alCons(sb, est), acc),
		)
	}
}

// Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, catch-ret unwinds, and catch edges.
func xavAmirWlLoop(wl XaiIntList, nb int64, bmap XaiIntListMap, imap XaiInstVec, llist []any, l2b XaiStrIntMap, inStates XaiStateMap, fnName string, metaNgc any, rtTbls []any, codeLbls XaiStrSet, steps int64) any {
	if (wl == nil) {
		return alValues(true, "OK")
	} else if (steps <= 0) {
		return alValues(nil, alCat(fnName, ": AIR MIR CFG verifier exceeded iteration bound"))
	} else {
		b := alHead(wl)
		rem := alTail(wl)
		br := alGet(bmap, b)
		s := nth(0, br)
		e := nth(1, br)
		succs, isJtbl, fallErr := xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName)
		if (!(fallErr == nil)) {
			return alValues(nil, fallErr)
		} else {
			okB, outSt, cedges, errB := xavAmirExecBlk(
	s,
	e,
	imap,
	alGet(inStates, b),
	fnName,
	metaNgc,
	isJtbl,
	l2b,
	rtTbls,
	codeLbls,
	nil,
	nil,
	0,
	0,
	0,
)
			if (okB == nil) {
				return alValues(nil, errB)
			} else {
				fxBlk, fxMask := xavFxGuardEdge(imap, s, e, l2b, alWrap((b + 1)))
				catchFallP := xavAmirFallthroughCatchPtrP(imap, s, e)
				mvFallP := xavAmirFallthroughMvMarkerP(imap, s, e, l2b, alWrap((b + 1)))
				allEdges := xavAppendFast(
					xavAmirMakeEdgesFx(succs, outSt, alWrap((b + 1)), fxBlk, fxMask, catchFallP, mvFallP, nil),
					cedges,
				)
				okP, is2, wl2, errP := xavAmirPropEdges(allEdges, inStates, rem, fnName)
				if (okP == nil) {
					return alValues(nil, errP)
				} else {
					return xavAmirWlLoop(
						wl2,
						nb,
						bmap,
						imap,
						llist,
						l2b,
						is2,
						fnName,
						metaNgc,
						rtTbls,
						codeLbls,
						alWrap((steps - 1)),
					)
				}
			}
		}
	}
}

// Check entry stack guard (70 11 504) (22 4 11) (5 "be" "rt_sb_stack_err")
func xavAmirHasGuardP(insts []any) bool {
	if (insts == nil) {
		return nil
	} else if (pairp(alTail(insts)) &&
		pairp(alTail(alTail(insts))) &&
		alEqual(alHead(insts), []any{70, 11, 504}) &&
		alEqual(nth(1, insts), []any{22, 4, 11}) &&
		alEqual(nth(2, insts), []any{5, "be", "rt_sb_stack_err"})) {
		return true
	} else {
		return xavAmirHasGuardP(alTail(insts))
	}
}

// Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts)
func xavAmirVerifyFn(fent any, fnEntries XaiStrSet, rtTbls []any, codeLbls XaiStrSet) (any, any, any) {
	if (!(pairp(fent) && (xavListLen(fent) == 5))) {
		return nil, "malformed AIR MIR function entry", 0
	} else {
		fnName := alStr(nth(0, fent))
		metaNgc := nth(1, fent)
		noguardP := nth(3, fent)
		insts := nth(4, fent)
		if ((insts == nil) ||
			(xavListLen(insts) < 1) ||
			(!pairp(alHead(insts))) ||
			(!(alEqual(alHead(alHead(insts)), 0)))) {
			return nil, alCat(fnName, ": AIR MIR function must start with (0 fn-lbl)"), 0
		} else if ((noguardP == nil) && (!alTruthy(xavAmirHasGuardP(insts)))) {
			return nil, alCat(fnName, ": missing entry stack guard (gs:[504])"), 0
		} else {
			localLbls := xavCollectLabelsLoop(insts, map[any]any{})
			berr := xavAmirCheckBoundsLoop(insts, 0, fnName, localLbls, fnEntries)
			if (!(berr == nil)) {
				return nil, berr, 0
			} else {
				idxRes := xavIndexFn(insts)
				n := nth(0, idxRes)
				imap := nth(1, idxRes)
				l2i := nth(2, idxRes)
				llist := nth(3, idxRes)
				bstarts := nth(4, idxRes)
				blkRes := xavBuildBlocksLoop(0, n, bstarts, 0, 0, map[any]any{}, map[any]any{})
				nb := nth(0, blkRes)
				bmap := nth(1, blkRes)
				i2b := nth(2, blkRes)
				l2b := xavMapLblsToBlks(mapKeys(l2i), l2i, i2b, map[any]any{})
				in0 := alPut(map[any]any{}, 0, xavAmirEntrySt())
				ok, msg := xavAmirWlLoop(
	[]any{0},
	nb,
	bmap,
	imap,
	llist,
	l2b,
	in0,
	fnName,
	metaNgc,
	rtTbls,
	codeLbls,
	40000,
)
				if alTruthy(ok) {
					return true, "OK", n
				} else {
					return nil, msg, n
				}
			}
		}
	}
}

// Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
func xavAmirCollectEntries(fents []any, m XaiStrSet) XaiStrSet {
	if (fents == nil) {
		return m
	} else {
		fe := alHead(fents)
		nm := func() any { if pairp(fe) { return alStr(nth(0, fe)) }; return nil }()
		return xavAmirCollectEntries(
			alTail(fents),
			func() any { if (nm == nil) { return m }; return alPut(m, xavLblKey(nm), true) }(),
		)
	}
}

// Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
func xavAmirVerifyFnsLoop(fents []any, fnEntries XaiStrSet, rtTbls []any, codeLbls XaiStrSet, nf int64, ni int64) (any, any, any, any) {
	if (fents == nil) {
		return true, "OK", nf, ni
	} else {
		ok, msg, cnt := xavAmirVerifyFn(alHead(fents), fnEntries, rtTbls, codeLbls)
		if (ok == nil) {
			return nil, msg, nf, ni
		} else {
			return xavAmirVerifyFnsLoop(
				alTail(fents),
				fnEntries,
				rtTbls,
				codeLbls,
				alWrap((nf + 1)),
				alWrap((ni + cnt)),
			)
		}
	}
}

// Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables.
func xavVerifyAirFormRt(form any, rtTbls []any) any {
	if (!pairp(form)) {
		return alValues(nil, "AIR dump root must be a list", 0, 0, 0)
	} else if alEqual(xavAirId(alHead(form)), "air-module") {
		ok, msg, nf := xavAirVerifyMod(form)
		return alValues(ok, msg, nf, 0, 0)
	} else if alEqual(xavAirId(alHead(form)), "xa-air-mir-dump") {
		if (!(xavListLen(form) == 5)) {
			return alValues(nil, "malformed xa-air-mir-dump (expected 5 elements)", 0, 0, 0)
		} else {
			mode := nth(1, form)
			hmod := nth(2, form)
			lmod := nth(3, form)
			mirFns := nth(4, form)
			okH, msgH, nfH := func() any { if (hmod == nil) { return alValues(true, "OK", 0) }; return xavAirVerifyMod(hmod) }()
			if (okH == nil) {
				return alValues(nil, alCat("[", alStr(mode), " AIR-H] ", msgH), 0, 0, 0)
			} else {
				okL, msgL, nfL := func() any { if (lmod == nil) { return alValues(true, "OK", 0) }; return xavAirVerifyMod(lmod) }()
				if (okL == nil) {
					return alValues(nil, alCat("[", alStr(mode), " AIR-L] ", msgL), nfH, 0, 0)
				} else if ((!(mirFns == nil)) && (xavListLen(mirFns) < 0)) {
					return alValues(nil, alCat("[", alStr(mode), " MIR] malformed mir-fns list (dotted tail)"), alWrap((nfH + nfL)), 0, 0)
				} else {
					fnEntries := xavAmirCollectEntries(mirFns, map[any]any{})
					codeLbls := xavAmirCollectCodeLbls(mirFns, map[any]any{})
					okM, msgM, mFns, mInsts := func() any { if (mirFns == nil) { return alValues(true, "OK", 0, 0) }; return xavAmirVerifyFnsLoop(mirFns, fnEntries, rtTbls, codeLbls, 0, 0) }()
					if (okM == nil) {
						return alValues(nil, alCat("[", alStr(mode), " MIR] ", msgM), alWrap((nfH + nfL)), mFns, mInsts)
					} else {
						return alValues(true, "OK", alWrap((nfH + nfL)), mFns, mInsts)
					}
				}
			}
		}
	} else {
		return alValues(nil, alCat("unknown AIR dump head: ", alStr(alHead(form))), 0, 0, 0)
	}
}

// Verify either an (air-module ...) OR a full (xa-air-mir-dump mode air-h air-l mir-fns)
// Returns (values ok-p msg air-fns mir-fns mir-insts)
func xavVerifyAirForm(form any) any {
	return xavVerifyAirFormRt(form, xavMakeRtTables())
}

// Read, parse via try-parse-lisp, and verify an `.airdump` S-expression file using pre-built runtime tables.
// !caps: (!fs-ro !try)
func xavVerifyAirFileRt(airPath string, rtTbls []any) (bool, string, int64, int64, int64) {
	if (!alTruthy(xavFileExistsP(airPath))) {
		return nil, alCat("AIR file not found: ", airPath), 0, 0, 0
	} else {
		rf := xaTry(
			func() string {
				return readFile(airPath)
			},
		)
		if (!(vecp(rf) && alEq(alAt(rf, 0), alSym("ok")))) {
			return nil, alCat("AIR parse error in ", airPath, ": ", alStr(alAt(rf, 1))), 0, 0, 0
		} else {
			pr := tryParseLisp(alAt(rf, 1))
			if (!(vecp(pr) && alEq(alAt(pr, 0), alSym("ok")))) {
				return nil, alCat("AIR parse error in ", airPath, ": ", alStr(alAt(pr, 1))), 0, 0, 0
			} else {
				forms := alAt(pr, 1)
				if (forms == nil) {
					return nil, alCat("empty AIR file: ", airPath), 0, 0, 0
				} else {
					return xavVerifyAirFormRt(alHead(forms), rtTbls)
				}
			}
		}
	}
}

// Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
// !caps: (!fs-ro !try)
func xavVerifyAirFile(airPath string) (bool, string, int64, int64, int64) {
	return xavVerifyAirFileRt(airPath, xavMakeRtTables())
}

// Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
// runtime tables, like xav-verify-lisp-air-rt.
// !caps: (!fs-ro !exec !try)
func xavVerifyLispAirO2Rt(comp string, lispPath string, td string, tag string, rtTbls []any) (any, any, any, any, any) {
	ap := xavPathJoin(td, alCat(tag, ".airdump"))
	okD, msgD := xavRunCmd(
	[]any{comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", lispPath, "--arg", ap},
	alCat("dump-air-o2 ", tag),
)
	if (okD == nil) {
		return nil, msgD, 0, 0, 0
	} else {
		return xavVerifyAirFileRt(ap, rtTbls)
	}
}

// Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables.
// !caps: (!fs-ro !exec !try)
func xavVerifyLispAirRt(comp string, lispPath string, td string, tag string, m4bP bool, rtTbls []any) (any, any, any, any, any) {
	ap := xavPathJoin(td, alCat(tag, ".airdump"))
	fnName := func() any { if alTruthy(m4bP) { return "xa-dump-air-m4b-mir-to" }; return "xa-dump-air-mir-to" }()
	okD, msgD := xavRunCmd(
	[]any{comp, "--call", fnName, "--aln-file-arg", lispPath, "--arg", ap},
	alCat("dump-air ", tag),
)
	if (okD == nil) {
		return nil, msgD, 0, 0, 0
	} else {
		return xavVerifyAirFileRt(ap, rtTbls)
	}
}

// Compile a `.aln` source file through the compiler's AIR or M4b dump entrypoint into a temporary `.airdump` and run the full AIR+MIR verifier on it.
// !caps: (!fs-ro !exec !try)
func xavVerifyLispAir(comp string, lispPath string, td string, tag string, m4bP bool) any {
	return xavVerifyLispAirRt(comp, lispPath, td, tag, m4bP, xavMakeRtTables())
}

// Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts)))
// macro
func xavAmirNeg(name any, fnLbl any, metaNgc any, noguard any, insts ...any) any {
	return alQuasiquote(alList(alSym("cons"), alUnquote(name), alList(alSym("list"), alList(alSym("quote"), alSym("xa-air-mir-dump")), "neg", nil, nil, alList(alSym("list"), alList(alSym("list"), alUnquote(fnLbl), alUnquote(metaNgc), 80, alUnquote(noguard), alList(alSym("list"), alUnquoteSplice(insts)))))))
}

// Return the built-in suite of fault-injected AIR-H/AIR-L (CFG, dominance, Rule P1) and lowered x86-64 MIR (R1-R4, laundering, jump-table) negative test cases.
func xavAirNegativeTests() any {
	return []any{
		alCons("air-neg-missing-term", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("="), []any{alSym("v0"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("x")}},
				},
			},
		}),
		alCons("air-neg-mid-block-term", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("ret"), alSym("x")},
					[]any{alSym("="), []any{alSym("v0"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("x")}},
					[]any{alSym("ret"), alSym("x")},
				},
			},
		}),
		alCons("air-neg-bad-jump-target", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("jump"), alSym("nonexistent_blk")},
				},
			},
		}),
		alCons("air-neg-bad-br-target", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{
						alSym("="),
						[]any{alSym("c"), alSym("b1")},
						[]any{alSym("l.eq"), []any{alSym("i"), 1}, []any{alSym("i"), 1}},
					},
					[]any{alSym("br"), alSym("c"), alSym("ok_blk"), alSym("missing_else")},
				},
				[]any{alSym("block"), alSym("ok_blk"), nil, []any{alSym("ret"), alSym("x")}},
			},
		}),
		alCons("air-neg-bad-block-arity", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("jump"), alSym("join"), alSym("x"), alSym("x")},
				},
				[]any{
					alSym("block"),
					alSym("join"),
					[]any{[]any{alSym("y"), alSym("val")}},
					[]any{alSym("ret"), alSym("y")},
				},
			},
		}),
		alCons("air-neg-dup-ssa-def", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("="), []any{alSym("v0"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("x")}},
					[]any{
						alSym("="),
						[]any{alSym("v0"), alSym("i64")},
						[]any{alSym("l.add"), alSym("v0"), []any{alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("x")},
				},
			},
		}),
		alCons("air-neg-undef-ssa-use", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{
						alSym("="),
						[]any{alSym("v0"), alSym("i64")},
						[]any{alSym("l.add"), alSym("ghost_var"), []any{alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("x")},
				},
			},
		}),
		alCons("air-neg-non-dom-use", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{
						alSym("="),
						[]any{alSym("c"), alSym("b1")},
						[]any{alSym("l.eq"), []any{alSym("i"), 1}, []any{alSym("i"), 1}},
					},
					[]any{alSym("br"), alSym("c"), alSym("left"), alSym("right")},
				},
				[]any{
					alSym("block"),
					alSym("left"),
					nil,
					[]any{alSym("="), []any{alSym("lv"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("x")}},
					[]any{alSym("jump"), alSym("merge")},
				},
				[]any{alSym("block"), alSym("right"), nil, []any{alSym("jump"), alSym("merge")}},
				[]any{
					alSym("block"),
					alSym("merge"),
					nil,
					[]any{
						alSym("="),
						[]any{alSym("bad"), alSym("i64")},
						[]any{alSym("l.add"), alSym("lv"), []any{alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("x")},
				},
			},
		}),
		alCons("air-neg-p1-ptr-across-safepoint", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("="), []any{alSym("p"), alSym("ptr")}, []any{alSym("l.addr"), alSym("x")}},
					[]any{
						alSym("="),
						[]any{alSym("r"), alSym("val")},
						[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_cons")}, alSym("x"), alSym("x")},
					},
					[]any{
						alSym("="),
						[]any{alSym("w"), alSym("i64")},
						[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("p"), []any{alSym("i"), 0}},
					},
					[]any{alSym("ret"), alSym("r")},
				},
			},
		}),
		alCons("air-neg-p1-untagged-alloc", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{
						alSym("="),
						[]any{alSym("p"), alSym("ptr")},
						[]any{alSym("l.alloc"), []any{alSym("i"), 24}, []any{alSym("i"), 0}},
					},
					[]any{
						alSym("="),
						[]any{alSym("r"), alSym("val")},
						[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_cons")}, alSym("x"), alSym("x")},
					},
					[]any{alSym("ret"), alSym("r")},
				},
			},
		}),
		alCons("air-neg-p1-ptr-passed-to-call", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("="), []any{alSym("p"), alSym("ptr")}, []any{alSym("l.addr"), alSym("x")}},
					[]any{
						alSym("="),
						[]any{alSym("r"), alSym("val")},
						[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_print")}, alSym("p")},
					},
					[]any{alSym("ret"), alSym("r")},
				},
			},
		}),
		alCons("air-neg-p1-ptr-tailcall", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("="), []any{alSym("p"), alSym("ptr")}, []any{alSym("l.addr"), alSym("x")}},
					[]any{alSym("tailcall.rt"), []any{alSym("sym"), alSym("rt_b_print")}, alSym("p")},
				},
			},
		}),
		alCons("air-neg-p1-lying-callee-attrs", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("g"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{
						alSym("="),
						[]any{alSym("c"), alSym("val")},
						[]any{alSym("h.cons"), alSym("x"), alSym("x")},
					},
					[]any{alSym("ret"), alSym("c")},
				},
			},
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("="), []any{alSym("p"), alSym("ptr")}, []any{alSym("l.addr"), alSym("x")}},
					[]any{
						alSym("="),
						[]any{alSym("r"), alSym("val")},
						[]any{alSym("call"), []any{alSym("sym"), alSym("g")}, alSym("x")},
					},
					[]any{
						alSym("="),
						[]any{alSym("w"), alSym("i64")},
						[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("p"), []any{alSym("i"), 0}},
					},
					[]any{alSym("ret"), alSym("r")},
				},
			},
		}),
		xavAmirNeg(
			"air-mir-neg-fallthrough-eof",
			"xfn_aneg12",
			0,
			true,
			[]any{0, "xfn_aneg12"},
			[]any{4, 0, 8},
		),
		xavAmirNeg(
			"air-mir-neg-bad-jmp-target",
			"xfn_aneg13",
			0,
			true,
			[]any{0, "xfn_aneg13"},
			[]any{7, 9999},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-missing-guard",
			"xfn_aneg14",
			0,
			nil,
			[]any{0, "xfn_aneg14"},
			[]any{4, 0, 8},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-stack-merge",
			"xfn_aneg15",
			0,
			true,
			[]any{0, "xfn_aneg15"},
			[]any{10, 7, 0},
			[]any{5, "e", 1},
			[]any{18, 0},
			[]any{0, 1},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r1-raw-gc-slot",
			"xfn_aneg16",
			2,
			true,
			[]any{0, "xfn_aneg16"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{92, 0, 7},
			[]any{93, 0, 0},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r1-raw-root-reg",
			"xfn_aneg17",
			1,
			true,
			[]any{0, "xfn_aneg17"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 1},
			[]any{18, 3},
			[]any{12, 4, 64},
			[]any{140, "e", 3},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r2-float-in-gc",
			"xfn_aneg18",
			2,
			true,
			[]any{0, "xfn_aneg18"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{92, 0, 7},
			[]any{96, 5, -24, 0},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r3-dirty-rbx",
			"xfn_aneg19",
			1,
			true,
			[]any{0, "xfn_aneg19"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 1},
			[]any{18, 3},
			[]any{12, 4, 64},
			[]any{4, 3, 16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r3-write-retaddr",
			"xfn_aneg20",
			1,
			true,
			[]any{0, "xfn_aneg20"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 1},
			[]any{18, 3},
			[]any{12, 4, 64},
			[]any{4, 0, 0},
			[]any{3, 5, 8, 0},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r4-unframed-gc",
			"xfn_aneg21",
			0,
			true,
			[]any{0, "xfn_aneg21"},
			[]any{12, 4, 8},
			[]any{9, "rt_b_cons"},
			[]any{11, 4, 8},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r4-nslots-oob",
			"xfn_aneg22",
			40,
			true,
			[]any{0, "xfn_aneg22"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 40},
			[]any{18, 3},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-launder-shr8-sub8",
			"xfn_aneg23",
			2,
			true,
			[]any{0, "xfn_aneg23"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{2, 0, 7, 0},
			[]any{35, 0, 8},
			[]any{12, 0, 8},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-launder-nil-imul",
			"xfn_aneg24",
			2,
			true,
			[]any{0, "xfn_aneg24"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 7},
			[]any{4, 11, 2},
			[]any{37, 0, 11},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-jtbl-clobber-spoof",
			"xfn_aneg25",
			1,
			true,
			[]any{0, "xfn_aneg25"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 1},
			[]any{18, 3},
			[]any{12, 4, 64},
			[]any{15, 11, "xjtbl_0"},
			[]any{44, 11, 11, 0},
			[]any{4, 11, 12345},
			[]any{60, 11},
			[]any{0, "xjta_0"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-fx-guard-self-fallthrough",
			"xfn_aneg26",
			2,
			true,
			[]any{0, "xfn_aneg26"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 7},
			[]any{1, 11, 0},
			[]any{31, 11, 7},
			[]any{28, 11, 11},
			[]any{5, "ne", 1},
			[]any{0, 1},
			[]any{4, 11, 2},
			[]any{37, 0, 11},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r1-atomic-gc-slot",
			"xfn_aneg27",
			2,
			true,
			[]any{0, "xfn_aneg27"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 1},
			[]any{72, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-hdr-mask-rbp-launder",
			"xfn_aneg28",
			2,
			true,
			[]any{0, "xfn_aneg28"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{2, 0, 5, -1},
			[]any{35, 0, 8},
			[]any{12, 0, 8},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-nongc-call-clobbers-r12b",
			"xfn_aneg29",
			2,
			true,
			[]any{0, "xfn_aneg29"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{14, 10, 12, 16},
			[]any{9, "rt_b_equal"},
			[]any{1, 12, 10},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-nongc-call-clobbers-amask",
			"xfn_aneg30",
			2,
			true,
			[]any{0, "xfn_aneg30"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{1, 10, 12},
			[]any{9, "rt_b_equal"},
			[]any{11, 10, 1},
			[]any{3, 5, -24, 10},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-call-clobbered-rcx-gc-slot",
			"xfn_aneg31",
			2,
			true,
			[]any{0, "xfn_aneg31"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{9, "rt_b_cons"},
			[]any{3, 5, -24, 1},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-lea-neg-r12-rewind",
			"xfn_aneg32",
			2,
			true,
			[]any{0, "xfn_aneg32"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{14, 10, 12, -4096},
			[]any{14, 12, 10, 8},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r5-8-add-rsp-smash",
			"xfn_aneg33",
			2,
			true,
			[]any{0, "xfn_aneg33"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{11, 4, 88},
			[]any{20, 999999},
			[]any{12, 4, 80},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r5-9-corrupt-gc-ptr",
			"xfn_aneg34",
			2,
			true,
			[]any{0, "xfn_aneg34"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 0},
			[]any{11, 0, 1},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-r5-9-codeptr-gc",
			"xfn_aneg35",
			2,
			true,
			[]any{0, "xfn_aneg35"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{15, 0, "xfn_aneg35"},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-rev-h1-epilogue-add-rsp-rbp",
			"xfn_aneg36",
			1,
			true,
			[]any{0, "xfn_aneg36"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 1},
			[]any{18, 3},
			[]any{12, 4, 64},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{11, 4, 8},
			[]any{18, 0},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-rev-h1-preframe-pop-rbp",
			"xfn_aneg37",
			0,
			true,
			[]any{0, "xfn_aneg37"},
			[]any{18, 5},
			[]any{19, 0},
			[]any{18, 0},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-rev-h3-and-ri-tag-forge",
			"xfn_aneg38",
			2,
			true,
			[]any{0, "xfn_aneg38"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 7},
			[]any{31, 0, 1},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-rev-h3-not-r-tag-forge",
			"xfn_aneg39",
			2,
			true,
			[]any{0, "xfn_aneg39"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 8},
			[]any{62, 0},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-rev-h3-neg-nil-tag-forge",
			"xfn_aneg40",
			2,
			true,
			[]any{0, "xfn_aneg40"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 7},
			[]any{61, 0},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-rev-h3-lea-sib-nil-forge",
			"xfn_aneg41",
			2,
			true,
			[]any{0, "xfn_aneg41"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 0, 7},
			[]any{148, 0, 0, 0, 0, 0},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-rev-m2-xstr-code-lbl",
			"xfn_aneg42",
			2,
			true,
			[]any{0, "xfn_aneg42"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{0, "xstr_mir_code"},
			[]any{15, 0, "xstr_mir_code"},
			[]any{11, 0, 2},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-count-covers-uninit",
			"xfn_aneg43",
			4,
			true,
			[]any{0, "xfn_aneg43"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{142, 5, -8, 4},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-count-covers-stale",
			"xfn_aneg44",
			4,
			true,
			[]any{0, "xfn_aneg44"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{4, 0, 8},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{142, 5, -8, 4},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-count-below-roots",
			"xfn_aneg45",
			4,
			true,
			[]any{0, "xfn_aneg45"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{142, 5, -8, 2},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-live-slot-uncounted",
			"xfn_aneg46",
			4,
			true,
			[]any{0, "xfn_aneg46"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 0, 5, -40},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-read-never-written",
			"xfn_aneg47",
			4,
			true,
			[]any{0, "xfn_aneg47"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{2, 0, 5, -40},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-merge-raw-in-scanned-slot",
			"xfn_aneg48",
			4,
			true,
			[]any{0, "xfn_aneg48"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{142, 5, -40, 7},
			[]any{10, 7, 0},
			[]any{5, "e", 1},
			[]any{142, 5, -8, 4},
			[]any{0, 1},
			[]any{4, 0, 1},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-staged-outside-window",
			"xfn_aneg49",
			4,
			true,
			[]any{0, "xfn_aneg49"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{142, 5, -40, 7},
			[]any{14, 6, 5, -40},
			[]any{4, 7, 1},
			[]any{9, "rt_b_list"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-count-above-limit",
			"xfn_aneg50",
			60,
			true,
			[]any{0, "xfn_aneg50"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 512},
			[]any{142, 5, -8, 55},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-stale-movss-launder",
			"xfn_aneg51",
			4,
			true,
			[]any{0, "xfn_aneg51"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{3, 5, -40, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{92, 0, 0},
			[]any{115, 5, -40, 0},
			[]any{2, 0, 5, -40},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-unaligned-movsd-stale",
			"xfn_aneg52",
			5,
			true,
			[]any{0, "xfn_aneg52"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{3, 5, -48, 0},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{92, 0, 0},
			[]any{96, 5, -44, 0},
			[]any{2, 0, 5, -48},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-gcd-partial-gpr-below-window",
			"xfn_aneg53",
			5,
			true,
			[]any{0, "xfn_aneg53"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{12, 4, 16},
			[]any{4, 0, 8},
			[]any{3, 5, -40, 0},
			[]any{3, 5, -48, 0},
			[]any{142, 5, -8, 4},
			[]any{4, 1, 12345},
			[]any{136, 5, -48, 1},
			[]any{142, 5, -8, 5},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{4, 0, 7},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		alCons("air-neg-catch-nonhandler", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("h.catch.enter"), []any{alSym("blk"), alSym("hnd")}},
					[]any{alSym("h.catch.exit")},
					[]any{alSym("ret"), alSym("x")},
				},
				[]any{
					alSym("block"),
					alSym("hnd"),
					[]any{[]any{alSym("y"), alSym("val")}},
					[]any{alSym("ret"), alSym("y")},
				},
			},
		}),
		alCons("air-neg-catch-ptr-param", []any{
			alSym("air-module"),
			alSym("m"),
			[]any{
				alSym("func"),
				alSym("f"),
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("block"),
					alSym("entry"),
					[]any{[]any{alSym("x"), alSym("val")}},
					[]any{alSym("h.catch.enter"), []any{alSym("blk"), alSym("hnd")}},
					[]any{alSym("h.catch.exit")},
					[]any{alSym("ret"), alSym("x")},
				},
				[]any{
					alSym("block"),
					alSym("hnd"),
					[]any{[]any{alSym("p"), alSym("ptr")}},
					[]any{alSym("attrs"), alSym("handler")},
					[]any{alSym("ret"), alSym("x")},
				},
			},
		}),
		xavAmirNeg(
			"air-mir-neg-untag-rbp-launder",
			"xfn_aneg55",
			2,
			true,
			[]any{0, "xfn_aneg55"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{14, 11, 5, -1},
			[]any{2, 0, 11, 0},
			[]any{35, 0, 8},
			[]any{12, 0, 8},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-untag-raw-launder",
			"xfn_aneg56",
			2,
			true,
			[]any{0, "xfn_aneg56"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 11, 12345},
			[]any{11, 11, -5},
			[]any{2, 0, 11, 0},
			[]any{35, 0, 8},
			[]any{12, 0, 8},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-untag-fx-launder",
			"xfn_aneg57",
			2,
			true,
			[]any{0, "xfn_aneg57"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{4, 11, 16},
			[]any{11, 11, -5},
			[]any{2, 0, 11, 0},
			[]any{35, 0, 8},
			[]any{12, 0, 8},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-untag-rbp-copy",
			"xfn_aneg58",
			2,
			true,
			[]any{0, "xfn_aneg58"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{1, 11, 5},
			[]any{14, 11, 11, -1},
			[]any{2, 0, 11, 0},
			[]any{35, 0, 8},
			[]any{12, 0, 8},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-untag-r13-copy",
			"xfn_aneg59",
			2,
			true,
			[]any{0, "xfn_aneg59"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 2},
			[]any{18, 3},
			[]any{20, 7},
			[]any{12, 4, 64},
			[]any{1, 11, 13},
			[]any{11, 11, -5},
			[]any{2, 0, 11, 0},
			[]any{35, 0, 8},
			[]any{12, 0, 8},
			[]any{3, 5, -24, 0},
			[]any{9, "rt_b_cons"},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-n22-rbp-write-fallthrough",
			"xfn_aneg60",
			3,
			true,
			[]any{0, "xfn_aneg60"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{70, 9, 208},
			[]any{10, 9, 0},
			[]any{5, "e", "rt_unwind_return"},
			[]any{2, 5, 9, 8},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-n22-rbp-write-no-catch-prov",
			"xfn_aneg61",
			3,
			true,
			[]any{0, "xfn_aneg61"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 9, 0},
			[]any{4, 11, 2},
			[]any{71, 216, 11},
			[]any{2, 10, 9, 16},
			[]any{71, 224, 10},
			[]any{2, 10, 9, 0},
			[]any{71, 208, 10},
			[]any{2, 5, 9, 8},
			[]any{2, 4, 9, 16},
			[]any{2, 11, 9, 24},
			[]any{1, 0, 7},
			[]any{60, 11},
		),
		xavAmirNeg(
			"air-mir-neg-n22-rbp-write-r9-clobbered",
			"xfn_aneg62",
			3,
			true,
			[]any{0, "xfn_aneg62"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{70, 9, 208},
			[]any{10, 9, 0},
			[]any{5, "e", "rt_unwind_return"},
			[]any{4, 9, 123},
			[]any{4, 11, 2},
			[]any{71, 216, 11},
			[]any{2, 10, 9, 16},
			[]any{71, 224, 10},
			[]any{2, 10, 9, 0},
			[]any{71, 208, 10},
			[]any{2, 5, 9, 8},
			[]any{2, 4, 9, 16},
			[]any{2, 11, 9, 24},
			[]any{1, 0, 7},
			[]any{60, 11},
		),
		xavAmirNeg(
			"air-mir-neg-n22-rbp-write-bad-merge",
			"xfn_aneg63",
			3,
			true,
			[]any{0, "xfn_aneg63"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{10, 7, 0},
			[]any{5, "e", ".Ln22_bad"},
			[]any{70, 9, 208},
			[]any{10, 9, 0},
			[]any{5, "e", "rt_unwind_return"},
			[]any{7, ".Ln22_join"},
			[]any{0, ".Ln22_bad"},
			[]any{4, 9, 0},
			[]any{0, ".Ln22_join"},
			[]any{4, 11, 2},
			[]any{71, 216, 11},
			[]any{2, 10, 9, 16},
			[]any{71, 224, 10},
			[]any{2, 10, 9, 0},
			[]any{71, 208, 10},
			[]any{2, 5, 9, 8},
			[]any{2, 4, 9, 16},
			[]any{2, 11, 9, 24},
			[]any{1, 0, 7},
			[]any{60, 11},
		),
		xavAmirNeg(
			"air-mir-neg-n22-tail-missing-jmp",
			"xfn_aneg64",
			3,
			true,
			[]any{0, "xfn_aneg64"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{70, 9, 208},
			[]any{10, 9, 0},
			[]any{5, "e", "rt_unwind_return"},
			[]any{4, 11, 2},
			[]any{71, 216, 11},
			[]any{2, 10, 9, 16},
			[]any{71, 224, 10},
			[]any{2, 10, 9, 0},
			[]any{71, 208, 10},
			[]any{2, 5, 9, 8},
			[]any{2, 4, 9, 16},
			[]any{2, 11, 9, 24},
			[]any{1, 0, 7},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-n22-arena-and-rsp-no-prov",
			"xfn_aneg65",
			3,
			true,
			[]any{0, "xfn_aneg65"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{4, 9, 0},
			[]any{18, 7},
			[]any{18, 2},
			[]any{18, 1},
			[]any{18, 8},
			[]any{18, 9},
			[]any{1, 10, 4},
			[]any{31, 4, -16},
			[]any{18, 10},
			[]any{12, 4, 8},
			[]any{2, 7, 9, 8},
			[]any{1, 6, 9},
			[]any{9, "rt_arena_unwind_to"},
			[]any{11, 4, 8},
			[]any{19, 10},
			[]any{1, 4, 10},
			[]any{19, 9},
			[]any{19, 8},
			[]any{19, 1},
			[]any{19, 2},
			[]any{19, 7},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-n22-arena-wrong-callee",
			"xfn_aneg66",
			3,
			true,
			[]any{0, "xfn_aneg66"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{70, 9, 208},
			[]any{10, 9, 0},
			[]any{5, "e", "rt_unwind_return"},
			[]any{18, 7},
			[]any{18, 2},
			[]any{18, 1},
			[]any{18, 8},
			[]any{18, 9},
			[]any{1, 10, 4},
			[]any{31, 4, -16},
			[]any{18, 10},
			[]any{12, 4, 8},
			[]any{2, 7, 9, 8},
			[]any{1, 6, 9},
			[]any{9, "rt_b_cons"},
			[]any{11, 4, 8},
			[]any{19, 10},
			[]any{1, 4, 10},
			[]any{19, 9},
			[]any{19, 8},
			[]any{19, 1},
			[]any{19, 2},
			[]any{19, 7},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-n22-mv-recv-unguarded-rdx",
			"xfn_aneg67",
			3,
			true,
			[]any{0, "xfn_aneg67"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{15, 0, ".Lh58"},
			[]any{7, ".Lend58"},
			[]any{0, ".Lh58"},
			[]any{1, 3, 2},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{0, ".Lend58"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
		xavAmirNeg(
			"air-mir-neg-n22-mv-cmov-raw-launder",
			"xfn_aneg68",
			3,
			true,
			[]any{0, "xfn_aneg68"},
			[]any{18, 5},
			[]any{1, 5, 4},
			[]any{20, 3},
			[]any{18, 3},
			[]any{18, 14},
			[]any{18, 15},
			[]any{15, 0, ".Lh59"},
			[]any{7, ".Lend59"},
			[]any{0, ".Lh59"},
			[]any{70, 11, 224},
			[]any{22, 11, 4},
			[]any{5, "ne", ".Lend59"},
			[]any{70, 11, 216},
			[]any{4, 2, 1},
			[]any{4, 0, 7},
			[]any{10, 11, 1},
			[]any{76, "le", 2, 0},
			[]any{1, 3, 2},
			[]any{4, 7, 8},
			[]any{4, 6, 7},
			[]any{9, "rt_b_cons"},
			[]any{0, ".Lend59"},
			[]any{2, 15, 5, -32},
			[]any{2, 14, 5, -24},
			[]any{2, 3, 5, -16},
			[]any{1, 4, 5},
			[]any{19, 5},
			[]any{21},
		),
	}
}

// Run every AIR/MIR negative fault-injection test via the shared checked negative-case runner.
// Run AIR-H/AIR-L/MIR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
func xavRunAirNegRtLoop(tests XaiNegCaseList, rtTbls []any, cnt int64, verbose any, logsRev XaiStrList) (any, any, any, any) {
	if (tests == nil) {
		return true, cnt, reverse(logsRev), nil
	} else {
		tc := alHead(tests)
		name := alHead(tc)
		form := alTail(tc)
		ok, msg, _af, _mf, _mi := xavVerifyAirFormRt(form, rtTbls)
		if alTruthy(ok) {
			return nil, cnt, reverse(logsRev), alCat("AIR negative test FAILED to reject: ", name)
		} else {
			nlogs := func() any { if alTruthy(verbose) { return alCons(alCat("  [REJECT OK] ", name, ": ", msg), logsRev) }; return logsRev }()
			return xavRunAirNegRtLoop(alTail(tests), rtTbls, alWrap((cnt + 1)), verbose, nlogs)
		}
	}
}

// Run all AIR-H/AIR-L and lowered x86-64 MIR negative fault-injection tests, failing if any faulty case passes.
// !caps: !io
func xavRunAirNegLoop(tests XaiNegCaseList, cnt int64, verbose any) (any, any, any) {
	ok, ncnt, logs, err := xavRunAirNegRtLoop(tests, xavMakeRtTables(), cnt, verbose, nil)
	xavPrintLines(logs)
	return ok, ncnt, err
}

// Source fixture shared by the runtime regression corpus and the AIR verifier suites.
func xavAirFuncallMvPath() string {
	return "tests/regress/sol1_r5_funcall_mv.aln"
}

// Run AIR and AIR-M4b verification on representative programs, including the funcall MV regression.
func xavAirSelfTestTargets() XaiStrPairList {
	return []any{
		alCons("hello_pure", "examples/hello_pure.aln"),
		alCons("multicore_actors", "examples/multicore_actors.aln"),
		alCons("verif_targets", "bench/verify/verif_targets.aln"),
		alCons("mini_alien", "bench/mini_alien.aln"),
		alCons("funcall_mv", xavAirFuncallMvPath()),
	}
}

// Construct a kind-matched failure result vector when a self-test worker throws or crashes on a job.
func xavStCrashRes(kind any, msg string) any {
	if (alEq(kind, alSym("neg-leg")) || alEq(kind, alSym("neg-air")) || alEq(kind, alSym("gcd"))) {
		return []any{nil, 0, 0, nil, msg}
	} else if alEq(kind, alSym("enc")) {
		return []any{nil, msg, nil}
	} else {
		return []any{nil, msg, 0, 0, 0}
	}
}

// Execute one parallel self-test work unit (`'leg`, `'air`, `'air-o2`, `'gcd`, `'enc`, `'neg-leg`, or `'neg-air`) using
// shared runtime tables.
// !caps: (!fs !exec !try)
func xavStRunOneRaw(job any, comp string, td string, rtTbls []any, verbose any) any {
	kind := alAt(job, 0)
	if alEq(kind, alSym("leg")) {
		path := alAt(job, 2)
		tag := alAt(job, 3)
		o2P := alAt(job, 4)
		if (!alTruthy(xavFileExistsP(path))) {
			return []any{nil, alCat("self-test target missing: ", path), 0, 0}
		} else {
			ok, msg, nf, ni := xavVerifyLispOptRt(comp, path, td, tag, o2P, rtTbls)
			return []any{ok, msg, nf, ni}
		}
	} else if alEq(kind, alSym("air")) {
		path := alAt(job, 2)
		tag := alAt(job, 3)
		m4bP := alAt(job, 4)
		if (!alTruthy(xavFileExistsP(path))) {
			return []any{nil, alCat("AIR self-test target missing: ", path), 0, 0, 0}
		} else {
			ok, msg, af, mf, mi := xavVerifyLispAirRt(comp, path, td, tag, m4bP, rtTbls)
			return []any{ok, msg, af, mf, mi}
		}
	} else if alEq(kind, alSym("air-o2")) {
		path := alAt(job, 2)
		tag := alAt(job, 3)
		if (!alTruthy(xavFileExistsP(path))) {
			return []any{nil, alCat("AIR -O2 self-test target missing: ", path), 0, 0, 0}
		} else {
			ok, msg, af, mf, mi := xavVerifyLispAirO2Rt(comp, path, td, tag, rtTbls)
			return []any{ok, msg, af, mf, mi}
		}
	} else if alEq(kind, alSym("gcd")) {
		cases := xavGcdUnitCases()
		ok, ncnt, logs, err := xavRunGcdUnitsRtLoop(cases, comp, 0, verbose, nil)
		return []any{ok, ncnt, xavListLen(cases), logs, err}
	} else if alEq(kind, alSym("enc")) {
		ok, msg, skipMsg := xavRunCheckEncoderQuiet(comp, td)
		return []any{ok, msg, skipMsg}
	} else if alEq(kind, alSym("neg-leg")) {
		negs := xavNegativeTests()
		ok, ncnt, logs, err := xavRunNegTestsRtLoop(negs, rtTbls, 0, verbose, nil)
		return []any{ok, ncnt, xavListLen(negs), logs, err}
	} else if alEq(kind, alSym("neg-air")) {
		negs := xavAirNegativeTests()
		ok, ncnt, logs, err := xavRunAirNegRtLoop(negs, rtTbls, 0, verbose, nil)
		return []any{ok, ncnt, xavListLen(negs), logs, err}
	} else {
		return []any{nil, alCat("unknown self-test job kind: ", alStr(kind))}
	}
}

// Execute one parallel self-test work unit under `xa-try`, converting exceptions into kind-matched failure vectors.
// !caps: (!fs !exec !try)
func xavStRunOne(job any, comp string, td string, rtTbls []any, verbose any) []any {
	kind := alAt(job, 0)
	tr := xaTry(
		func() []any {
			return xavStRunOneRaw(job, comp, td, rtTbls, verbose)
		},
	)
	if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) {
		return alAt(tr, 1)
	} else {
		return xavStCrashRes(kind, alCat("verifier exception: ", alStr(alAt(tr, 1))))
	}
}

// OS-thread worker actor executing self-test verification jobs until receiving nil, isolating job exceptions via `xa-try`.
// !caps: (!actors !fs !exec !try)
func xavStWorker(parent any, comp string, td string, rtTbls []any, verbose any) any {
	job := recv()
	if (job == nil) {
		return nil
	} else {
		jkey := alAt(job, 1)
		res := xavStRunOne(job, comp, td, rtTbls, verbose)
		send(parent, []any{alSym("xav-ok"), self(), jkey, res})
		return xavStWorker(parent, comp, td, rtTbls, verbose)
	}
}

// Spawn and monitor `n` OS-thread worker actors for parallel verifier self-test execution.
// !caps: (!actors !fs !exec !try)
func xavStSpawnWorkers(parent any, comp string, td string, rtTbls []any, verbose any, n int64, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(xavStWorker, []any{parent, comp, td, rtTbls, verbose})
		monitor(pid)
		return xavStSpawnWorkers(parent, comp, td, rtTbls, verbose, alWrap((n - 1)), alCons(pid, acc))
	}
}

// Build initial live-worker PID membership set for filtering monitor `down` notices.
func xavStInitLive(pids any, m any) any {
	if (pids == nil) {
		return m
	} else {
		return xavStInitLive(alTail(pids), alPut(m, alHead(pids), true))
	}
}

// Deal the initial wave of self-test jobs to spawned worker actors, recording active job vectors and shutting down excess workers.
// !caps: !actors
func xavStDispatchInit(pids []AlPid, jobs []any, pend int64, active map[AlPid][]any) ([]any, int64, map[AlPid][]any) {
	if (pids == nil) {
		return jobs, pend, active
	} else if (jobs == nil) {
		send(alHead(pids), nil)
		return xavStDispatchInit(alTail(pids), nil, pend, active)
	} else {
		wpid := alHead(pids)
		job := alHead(jobs)
		send(wpid, job)
		return xavStDispatchInit(alTail(pids), alTail(jobs), alWrap((pend + 1)), alPut(active, wpid, job))
	}
}

// Mark remaining queued jobs with kind-matched crash failure vectors if all monitored workers die before draining the queue.
func xavStFailQueued(remJobs any, reason any, resMap any) any {
	if (remJobs == nil) {
		return resMap
	} else {
		job := alHead(remJobs)
		kind := alAt(job, 0)
		jkey := alAt(job, 1)
		return xavStFailQueued(
			alTail(remJobs),
			reason,
			alPut(resMap, jkey, xavStCrashRes(kind, alCat("verifier worker crashed: ", alStr(reason)))),
		)
	}
}

// Coordinator loop collecting worker completions and draining monitored `down` notices until all live workers exit.
// !caps: !actors
func xavStPoolLoop(remJobs any, pending int64, alive int64, resMap any, active any, live any) any {
	if ((pending <= 0) && (alive <= 0)) {
		return resMap
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("down")) && alHas(live, nth(1, msg))) {
			wpid := nth(1, msg)
			reason := nth(2, msg)
			job := alGet(active, wpid)
			nlive := alDel(live, wpid)
			nalive := alWrap((alive - 1))
			if (job == nil) {
				return xavStPoolLoop(remJobs, pending, nalive, resMap, active, nlive)
			} else {
				nactive := alDel(active, wpid)
				kind := alAt(job, 0)
				jkey := alAt(job, 1)
				nrmap := alPut(resMap, jkey, xavStCrashRes(kind, alCat("verifier worker crashed: ", alStr(reason))))
				npend := alWrap((pending - 1))
				if ((npend <= 0) && pairp(remJobs)) {
					return xavStPoolLoop(nil, 0, nalive, xavStFailQueued(remJobs, reason, nrmap), nactive, nlive)
				} else {
					return xavStPoolLoop(remJobs, npend, nalive, nrmap, nactive, nlive)
				}
			}
		} else if (vecp(msg) &&
			(alLen(msg) == 4) &&
			alEq(alAt(msg, 0), alSym("xav-ok")) &&
			alHas(live, alAt(msg, 1))) {
			wpid := alAt(msg, 1)
			jkey := alAt(msg, 2)
			nrmap := alPut(resMap, jkey, alAt(msg, 3))
			nactive := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
			if (remJobs == nil) {
				send(wpid, nil)
				return xavStPoolLoop(nil, alWrap((pending - 1)), alive, nrmap, nactive, live)
			} else {
				njob := alHead(remJobs)
				send(wpid, njob)
				return xavStPoolLoop(alTail(remJobs), pending, alive, nrmap, alPut(nactive, wpid, njob), live)
			}
		} else {
			return xavStPoolLoop(remJobs, pending, alive, resMap, active, live)
		}
	}
}

// Execute a list of self-test jobs sequentially into a key-indexed result map (used when `--jobs 1`).
// !caps: (!fs !exec !try)
func xavStRunSerial(jobList any, comp string, td string, rtTbls []any, verbose any, resMap any) any {
	if (jobList == nil) {
		return resMap
	} else {
		job := alHead(jobList)
		res := xavStRunOne(job, comp, td, rtTbls, verbose)
		return xavStRunSerial(alTail(jobList), comp, td, rtTbls, verbose, alPut(resMap, alAt(job, 1), res))
	}
}

// Run a list of self-test jobs serially (when `jobs <= 1`) or across up to `jobs` monitored worker actors.
// !caps: (!fs !exec !actors !try)
func xavStRunPool(jobList any, comp string, td string, rtTbls []any, verbose any, jobs int64) any {
	nj := xavListLen(jobList)
	if (nj == 0) {
		return map[any]any{}
	} else if (jobs <= 1) {
		return xavStRunSerial(jobList, comp, td, rtTbls, verbose, map[any]any{})
	} else {
		nw := func() any { if (jobs < nj) { return jobs }; return nj }()
		pids := xavStSpawnWorkers(self(), comp, td, rtTbls, verbose, nw, nil)
		live0 := xavStInitLive(pids, map[any]any{})
		rem, pend, active := xavStDispatchInit(pids, jobList, 0, map[any]any{})
		return xavStPoolLoop(rem, pend, nw, map[any]any{}, active, live0)
	}
}

// Aggregate legacy positive target results (-O1 and -O2) from the parallel result map in canonical target order.
// !caps: !io
func xavCollectLegPos(targets XaiStrPairList, rmap any, totFns int64, totInsts int64, verbose any) (any, any, any, any) {
	if (targets == nil) {
		return true, totFns, totInsts, nil
	} else {
		ent := alHead(targets)
		tag := alHead(ent)
		path := alTail(ent)
		r1 := alGet(rmap, alCat("leg:", tag, ":o1"))
		r2 := alGet(rmap, alCat("leg:", tag, ":o2"))
		if ((r1 == nil) || (alAt(r1, 0) == nil)) {
			return nil, totFns, totInsts, alCat(path, " (-O1): ", func() any { if (r1 == nil) { return "missing worker result" }; return alAt(r1, 1) }())
		} else {
			if alTruthy(verbose) {
				print(alCat("  [OK] ", path, " -O1: fns=", alStr(alAt(r1, 2)), " insts=", alStr(alAt(r1, 3))))
			}
			if ((r2 == nil) || (alAt(r2, 0) == nil)) {
				return nil, totFns, totInsts, alCat(path, " (-O2): ", func() any { if (r2 == nil) { return "missing worker result" }; return alAt(r2, 1) }())
			} else {
				if alTruthy(verbose) {
					print(alCat("  [OK] ", path, " -O2: fns=", alStr(alAt(r2, 2)), " insts=", alStr(alAt(r2, 3))))
				}
				return xavCollectLegPos(
					alTail(targets),
					rmap,
					alWrap((totFns + alWrap((alAt(r1, 2) + alAt(r2, 2))))),
					alWrap((totInsts + alWrap((alAt(r1, 3) + alAt(r2, 3))))),
					verbose,
				)
			}
		}
	}
}

// Aggregate AIR positive target results (--backend air and air-m4b) from the parallel result map in canonical order.
// !caps: !io
func xavCollectAirPos(targets XaiStrPairList, rmap any, totAf int64, totMf int64, totMi int64, verbose any) (any, any, any, any, any) {
	if (targets == nil) {
		return true, totAf, totMf, totMi, nil
	} else {
		ent := alHead(targets)
		tag := alHead(ent)
		path := alTail(ent)
		r1 := alGet(rmap, alCat("air:", tag, ":air"))
		r2 := alGet(rmap, alCat("air:", tag, ":m4b"))
		if ((r1 == nil) || (alAt(r1, 0) == nil)) {
			return nil, totAf, totMf, totMi, alCat(path, " (--backend air): ", func() any { if (r1 == nil) { return "missing worker result" }; return alAt(r1, 1) }())
		} else {
			if alTruthy(verbose) {
				print(alCat("  [OK] ", path, " --backend air: air_fns=", alStr(alAt(r1, 2)), " mir_fns=", alStr(alAt(r1, 3)), " mir_insts=", alStr(alAt(r1, 4))))
			}
			if ((r2 == nil) || (alAt(r2, 0) == nil)) {
				return nil, totAf, totMf, totMi, alCat(path, " (--backend air-m4b): ", func() any { if (r2 == nil) { return "missing worker result" }; return alAt(r2, 1) }())
			} else {
				if alTruthy(verbose) {
					print(alCat("  [OK] ", path, " --backend air-m4b: air_fns=", alStr(alAt(r2, 2)), " mir_fns=", alStr(alAt(r2, 3)), " mir_insts=", alStr(alAt(r2, 4))))
				}
				return xavCollectAirPos(
					alTail(targets),
					rmap,
					alWrap((totAf + alWrap((alAt(r1, 2) + alAt(r2, 2))))),
					alWrap((totMf + alWrap((alAt(r1, 3) + alAt(r2, 3))))),
					alWrap((totMi + alWrap((alAt(r1, 4) + alAt(r2, 4))))),
					verbose,
				)
			}
		}
	}
}

// The positive AIR targets whose `-O2` MIR (running GC slot counts) is within the verifier's model
// (bench/mini_alien.aln's `-O2` MIR has cross-function conditional tail jumps the MIR verifier does not model).
func xavAirO2SelfTestTargets() XaiStrPairList {
	return []any{
		alCons("hello_pure", "examples/hello_pure.aln"),
		alCons("multicore_actors", "examples/multicore_actors.aln"),
		alCons("verif_targets", "bench/verify/verif_targets.aln"),
		alCons("funcall_mv", xavAirFuncallMvPath()),
	}
}

// Collect the positive AIR, M4b and -O2 target results, totaling the verified AIR and MIR counts.
// !caps: !io
func xavCollectAirO2(targets XaiStrPairList, rmap any, totAf int64, totMf int64, totMi int64, verbose any) (any, any, any, any, any) {
	okP, af, mf, mi, errP := xavCollectAirPos(xavAirSelfTestTargets(), rmap, totAf, totMf, totMi, verbose)
	if (okP == nil) {
		return nil, af, mf, mi, errP
	} else {
		return xavCollectAirO2Loop(targets, rmap, af, mf, mi, verbose)
	}
}

// Fold the `-O2` AIR target results into the running totals, failing on the first missing or failed result.
// !caps: !io
func xavCollectAirO2Loop(targets XaiStrPairList, rmap any, totAf int64, totMf int64, totMi int64, verbose any) (any, any, any, any, any) {
	if (targets == nil) {
		return true, totAf, totMf, totMi, nil
	} else {
		ent := alHead(targets)
		r := alGet(rmap, alCat("air:", alHead(ent), ":o2"))
		if ((r == nil) || (alAt(r, 0) == nil)) {
			return nil, totAf, totMf, totMi, alCat(alTail(ent), " (--backend air -O2): ", func() any { if (r == nil) { return "missing worker result" }; return alAt(r, 1) }())
		} else {
			if alTruthy(verbose) {
				print(alCat("  [OK] ", alTail(ent), " --backend air -O2: air_fns=", alStr(alAt(r, 2)), " mir_fns=", alStr(alAt(r, 3)), " mir_insts=", alStr(alAt(r, 4))))
			}
			return xavCollectAirO2Loop(
				alTail(targets),
				rmap,
				alWrap((totAf + alAt(r, 2))),
				alWrap((totMf + alAt(r, 3))),
				alWrap((totMi + alAt(r, 4))),
				verbose,
			)
		}
	}
}

// Final self-test summary: fail when the xa-gcd-run unit check job failed (printing its logs), else join the
// legacy part LEG, the gcd unit count and the AIR/encoder part REST.
// !caps: !io
func xavStGcdSummary(rg any, leg string, rest string) any {
	if (rg == nil) {
		return alValues(nil, "xa-gcd-run unit checks: missing worker result")
	} else {
		if pairp(alAt(rg, 3)) {
			xavPrintLines(alAt(rg, 3))
		}
		if (alAt(rg, 0) == nil) {
			return alValues(nil, alStr(alAt(rg, 4)))
		} else {
			return alValues(true, alCat(leg, " gcd_units=", alStr(alAt(rg, 1)), "/", alStr(alAt(rg, 2)), " ", rest))
		}
	}
}

// Collect the positive N-22 multi-value `return-val` AIR/M4b/AIR-O2 results from `rmap` and add to running totals.
// !caps: !io
func xavCollectAirRegN22(rmap any, af int64, mf int64, mi int64, verbose any) any {
	r1 := alGet(rmap, "air:reg_n22:air")
	r2 := alGet(rmap, "air:reg_n22:m4b")
	r3 := alGet(rmap, "air:reg_n22:o2")
	if ((r1 == nil) || (alAt(r1, 0) == nil)) {
		return alValues(nil, af, mf, mi, alCat("reg_n22 (--backend air): ", func() any { if (r1 == nil) { return "missing worker result" }; return alAt(r1, 1) }()))
	} else if ((r2 == nil) || (alAt(r2, 0) == nil)) {
		return alValues(nil, af, mf, mi, alCat("reg_n22 (--backend air-m4b): ", func() any { if (r2 == nil) { return "missing worker result" }; return alAt(r2, 1) }()))
	} else if ((r3 == nil) || (alAt(r3, 0) == nil)) {
		return alValues(nil, af, mf, mi, alCat("reg_n22 (--backend air -O2): ", func() any { if (r3 == nil) { return "missing worker result" }; return alAt(r3, 1) }()))
	} else {
		if alTruthy(verbose) {
			print(alCat("  [OK] reg_n22 --backend air: air_fns=", alStr(alAt(r1, 2)), " mir_fns=", alStr(alAt(r1, 3)), " mir_insts=", alStr(alAt(r1, 4))))
			print(alCat("  [OK] reg_n22 --backend air-m4b: air_fns=", alStr(alAt(r2, 2)), " mir_fns=", alStr(alAt(r2, 3)), " mir_insts=", alStr(alAt(r2, 4))))
			print(alCat("  [OK] reg_n22 --backend air -O2: air_fns=", alStr(alAt(r3, 2)), " mir_fns=", alStr(alAt(r3, 3)), " mir_insts=", alStr(alAt(r3, 4))))
		}
		return alValues(true, alWrap((af + alWrap((alAt(r1, 2) + alWrap((alAt(r2, 2) + alAt(r3, 2))))))), alWrap((mf + alWrap((alAt(r1, 3) + alWrap((alAt(r2, 3) + alAt(r3, 3))))))), alWrap((mi + alWrap((alAt(r1, 4) + alWrap((alAt(r2, 4) + alAt(r3, 4))))))), nil)
	}
}

// Run the complete AIR+MIR verifier self-test suite in parallel across `jobs` workers and return a summary string.
// !caps: (!io !fs !exec !actors !try)
func xavRunAirSuiteJobs(comp string, td string, verbose any, jobs int64) (any, any) {
	rtTbls := xavMakeRtTables()
	n22Lp := xavWriteN22Reg(td)
	airJobs := []any{
		[]any{alSym("air"), "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", nil},
		[]any{alSym("air"), "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true},
		[]any{alSym("air"), "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", nil},
		[]any{
			alSym("air"),
			"air:multicore_actors:air",
			"examples/multicore_actors.aln",
			"multicore_actors_air",
			nil,
		},
		[]any{
			alSym("air"),
			"air:verif_targets:air",
			"bench/verify/verif_targets.aln",
			"verif_targets_air",
			nil,
		},
		[]any{alSym("air"), "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", true},
		[]any{
			alSym("air"),
			"air:multicore_actors:m4b",
			"examples/multicore_actors.aln",
			"multicore_actors_m4b",
			true,
		},
		[]any{
			alSym("air"),
			"air:verif_targets:m4b",
			"bench/verify/verif_targets.aln",
			"verif_targets_m4b",
			true,
		},
		[]any{alSym("air-o2"), "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"},
		[]any{
			alSym("air-o2"),
			"air:multicore_actors:o2",
			"examples/multicore_actors.aln",
			"multicore_actors_air_o2",
		},
		[]any{
			alSym("air-o2"),
			"air:verif_targets:o2",
			"bench/verify/verif_targets.aln",
			"verif_targets_air_o2",
		},
		[]any{alSym("air"), "air:reg_n22:air", n22Lp, "reg_n22_air", nil},
		[]any{alSym("air"), "air:reg_n22:m4b", n22Lp, "reg_n22_m4b", true},
		[]any{alSym("air-o2"), "air:reg_n22:o2", n22Lp, "reg_n22_air_o2"},
		[]any{alSym("air"), "air:funcall_mv:air", xavAirFuncallMvPath(), "funcall_mv_air", nil},
		[]any{alSym("air"), "air:funcall_mv:m4b", xavAirFuncallMvPath(), "funcall_mv_m4b", true},
		[]any{alSym("air-o2"), "air:funcall_mv:o2", xavAirFuncallMvPath(), "funcall_mv_air_o2"},
		[]any{alSym("neg-air"), "neg:air"},
	}
	rmap := xavStRunPool(airJobs, comp, td, rtTbls, verbose, jobs)
	okP0, af0, mf0, mi0, errP0 := xavCollectAirO2(xavAirO2SelfTestTargets(), rmap, 0, 0, 0, verbose)
	if (okP0 == nil) {
		return nil, errP0
	} else {
		okP, af, mf, mi, errP := xavCollectAirRegN22(rmap, af0, mf0, mi0, verbose)
		if (okP == nil) {
			return nil, errP
		} else {
			rn := alGet(rmap, "neg:air")
			if (rn == nil) {
				return nil, "AIR negative test suite missing worker result"
			} else {
				if pairp(alAt(rn, 3)) {
					xavPrintLines(alAt(rn, 3))
				}
				if (alAt(rn, 0) == nil) {
					return nil, alStr(alAt(rn, 4))
				} else {
					return true, alCat("air_targets=5x2+4xO2 air_fns=", alStr(af), " air_mir_fns=", alStr(mf), " air_mir_insts=", alStr(mi), " air_faults=", alStr(alAt(rn, 1)), "/", alStr(alAt(rn, 2)))
				}
			}
		}
	}
}

// Direct unit checks of the compiler's running GC slot count pass (xa-gcd-run): (name args expected), ARGS the
// --args list (chunks ns base dnew dold nogc cold) and EXPECTED its printed (initmask plan count) result.
func xavGcdUnitCases() any {
	return []any{
		[]any{
			"gcd-jt-unrelated-jmpr",
			"((((3 5 -40 0) (9 \"rt_b_cons\") (15 10 \"jtbl\") (0 \"L_ind\") (60 11) (0 \"L_a\") (4 0 8) (7 \"L_end\") (0 \"L_b\") (2 0 5 -40) (0 \"L_end\") (2 15 5 -32) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\")) nil nil 1000)",
			"(0 ((1 0 4)) 3)",
		},
		[]any{
			"gcd-jt-exact",
			"((((4 0 8) (9 \"rt_b_cons\") (15 1 \"jtbl\") (44 2 1 0) (60 2) (0 \"L_a\") (2 0 5 -40) (1 4 5) (19 5) (21) (0 \"L_b\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\") (47 \"L_b\")) nil nil 1000)",
			"(8 ((1 0 4) (12 0 4)) 3)",
		},
		[]any{
			"gcd-simd-store-width",
			"((((98 5 -48 0) (9 \"rt_b_cons\") (1 4 5) (19 5) (21))) 4 3 nil nil nil 1000)",
			"nil",
		},
		[]any{
			"gcd-raw-immediate-store",
			"((((142 5 -40 1) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
			"nil",
		},
		[]any{
			"gcd-staged-window",
			"((((3 5 -48 0) (3 5 -40 0) (4 7 2) (14 6 5 -48) (9 \"rt_b_list\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
			"(0 ((3 0 5)) 3)",
		},
		[]any{
			"gcd-loop-floor",
			"((((0 \"L\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
			"(8 nil 4)",
		},
		[]any{
			"gcd-cold-path-store",
			"((((0 \"L\") (3 5 -40 0) (5 \"ne\" \"C\") (0 \"K\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21) (0 \"C\") (9 \"rt_b_cons\") (7 \"K\"))) 5 3 nil nil nil 9)",
			"(0 ((10 0 4)) 3)",
		},
		[]any{
			"gcd-staged-window-gc-rw",
			"((((3 5 -56 10) (14 7 5 -40) (2 9 5 -56) (3 5 -64 9) (9 \"rt_b_list\") (2 0 5 -64) (1 4 5) (19 5) (21))) 7 3 nil nil nil 1000)",
			"nil",
		},
		[]any{
			"gcd-active-lea-rsp",
			"((((3 5 -40 0) (14 6 4 8) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
			"nil",
		},
	}
}

// Run every xa-gcd-run unit check against the compiler, collecting log lines instead of printing (worker-safe):
// (values ok-p passed logs err), failing on the first mismatch.
// !caps: !exec
func xavRunGcdUnitsRtLoop(cases any, comp string, cnt int64, verbose any, logsRev any) (any, any, any, any) {
	if (cases == nil) {
		return true, cnt, reverse(logsRev), nil
	} else {
		c := alHead(cases)
		name := nth(0, c)
		ok, out := xavRunCmd([]any{comp, "--call", "xa-gcd-run", "--args", nth(1, c)}, name)
		if (ok == nil) {
			return nil, cnt, reverse(logsRev), alCat("gcd unit check ", name, ": ", out)
		} else if (!(alEqual(xavTrim(out), nth(2, c)))) {
			return nil, cnt, reverse(logsRev), alCat("gcd unit check ", name, ": expected ", nth(2, c), " got ", xavTrim(out))
		} else {
			return xavRunGcdUnitsRtLoop(
				alTail(cases),
				comp,
				alWrap((cnt + 1)),
				verbose,
				func() any { if alTruthy(verbose) { return alCons(alCat("  [OK] ", name, " -> ", xavTrim(out)), logsRev) }; return logsRev }(),
			)
		}
	}
}

// Run the complete AIR+MIR verifier self-test suite, including optimized and fault-injection cases.
// !caps: (!io !fs !exec !actors !try)
func xavRunAirSuite(comp string, td string, verbose any) any {
	return xavRunAirSuiteJobs(comp, td, verbose, 8)
}

// Run the legacy, AIR/MIR, GC slot count, and encoder suites plus their regressions in parallel LPT order.
// !caps: (!io !fs !exec !actors !try)
func xavRunSelfTest(comp string, td string, verbose any, jobs int64) (any, any) {
	rtTbls := xavMakeRtTables()
	ciLp := xavWriteCmpIReg(td)
	n20Lp := xavWriteN20Reg(td)
	n22Lp := xavWriteN22Reg(td)
	allJobs := []any{
		[]any{alSym("air"), "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", nil},
		[]any{alSym("air"), "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true},
		[]any{alSym("enc"), "enc"},
		[]any{alSym("leg"), "leg:xa_fuzz:o2", "tools/xa_fuzz.aln", "xa_fuzz_o2", true},
		[]any{alSym("leg"), "leg:mini_alien:o2", "bench/mini_alien.aln", "mini_alien_o2", true},
		[]any{alSym("air"), "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", nil},
		[]any{
			alSym("air"),
			"air:multicore_actors:air",
			"examples/multicore_actors.aln",
			"multicore_actors_air",
			nil,
		},
		[]any{
			alSym("air"),
			"air:verif_targets:air",
			"bench/verify/verif_targets.aln",
			"verif_targets_air",
			nil,
		},
		[]any{alSym("leg"), "leg:xa_fuzz:o1", "tools/xa_fuzz.aln", "xa_fuzz_o1", nil},
		[]any{alSym("leg"), "leg:mini_alien:o1", "bench/mini_alien.aln", "mini_alien_o1", nil},
		[]any{
			alSym("leg"),
			"leg:verif_targets:o2",
			"bench/verify/verif_targets.aln",
			"verif_targets_o2",
			true,
		},
		[]any{alSym("leg"), "leg:xa_stdlib:o2", "src/xa_stdlib.aln", "xa_stdlib_o2", true},
		[]any{
			alSym("leg"),
			"leg:verif_targets:o1",
			"bench/verify/verif_targets.aln",
			"verif_targets_o1",
			nil,
		},
		[]any{alSym("leg"), "leg:xa_stdlib:o1", "src/xa_stdlib.aln", "xa_stdlib_o1", nil},
		[]any{alSym("air"), "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", true},
		[]any{
			alSym("air"),
			"air:multicore_actors:m4b",
			"examples/multicore_actors.aln",
			"multicore_actors_m4b",
			true,
		},
		[]any{
			alSym("air"),
			"air:verif_targets:m4b",
			"bench/verify/verif_targets.aln",
			"verif_targets_m4b",
			true,
		},
		[]any{alSym("leg"), "leg:reg_cmp_i:o2", ciLp, "reg_cmp_i_o2", true},
		[]any{alSym("leg"), "leg:reg_cmp_i:o1", ciLp, "reg_cmp_i_o1", nil},
		[]any{alSym("leg"), "leg:reg_n20:o2", n20Lp, "reg_n20_o2", true},
		[]any{alSym("leg"), "leg:reg_n20:o1", n20Lp, "reg_n20_o1", nil},
		[]any{alSym("air-o2"), "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"},
		[]any{
			alSym("air-o2"),
			"air:multicore_actors:o2",
			"examples/multicore_actors.aln",
			"multicore_actors_air_o2",
		},
		[]any{
			alSym("air-o2"),
			"air:verif_targets:o2",
			"bench/verify/verif_targets.aln",
			"verif_targets_air_o2",
		},
		[]any{alSym("air"), "air:reg_n22:air", n22Lp, "reg_n22_air", nil},
		[]any{alSym("air"), "air:reg_n22:m4b", n22Lp, "reg_n22_m4b", true},
		[]any{alSym("air-o2"), "air:reg_n22:o2", n22Lp, "reg_n22_air_o2"},
		[]any{alSym("air"), "air:funcall_mv:air", xavAirFuncallMvPath(), "funcall_mv_air", nil},
		[]any{alSym("air"), "air:funcall_mv:m4b", xavAirFuncallMvPath(), "funcall_mv_m4b", true},
		[]any{alSym("air-o2"), "air:funcall_mv:o2", xavAirFuncallMvPath(), "funcall_mv_air_o2"},
		[]any{alSym("gcd"), "gcd"},
		[]any{alSym("neg-leg"), "neg:leg"},
		[]any{alSym("neg-air"), "neg:air"},
	}
	rmap := xavStRunPool(allJobs, comp, td, rtTbls, verbose, jobs)
	okPos, totFns0, totInsts0, errPos := xavCollectLegPos(xavSelfTestTargets(), rmap, 0, 0, verbose)
	if (okPos == nil) {
		return nil, errPos
	} else {
		rci1 := alGet(rmap, "leg:reg_cmp_i:o1")
		rci2 := alGet(rmap, "leg:reg_cmp_i:o2")
		rn20a := alGet(rmap, "leg:reg_n20:o1")
		rn20b := alGet(rmap, "leg:reg_n20:o2")
		if ((rci1 == nil) || (alAt(rci1, 0) == nil)) {
			return nil, alCat("reg_cmp_i -O1: ", func() any { if (rci1 == nil) { return "missing worker result" }; return alAt(rci1, 1) }())
		} else if ((rci2 == nil) || (alAt(rci2, 0) == nil)) {
			return nil, alCat("reg_cmp_i -O2: ", func() any { if (rci2 == nil) { return "missing worker result" }; return alAt(rci2, 1) }())
		} else if ((rn20a == nil) || (alAt(rn20a, 0) == nil)) {
			return nil, alCat("reg_n20 -O1: ", func() any { if (rn20a == nil) { return "missing worker result" }; return alAt(rn20a, 1) }())
		} else if ((rn20b == nil) || (alAt(rn20b, 0) == nil)) {
			return nil, alCat("reg_n20 -O2: ", func() any { if (rn20b == nil) { return "missing worker result" }; return alAt(rn20b, 1) }())
		} else {
			totFns := alWrap((totFns0 + alWrap((alWrap((alAt(rci1, 2) + alAt(rci2, 2))) + alWrap((alAt(rn20a, 2) + alAt(rn20b, 2)))))))
			totInsts := alWrap((totInsts0 + alWrap((alWrap((alAt(rci1, 3) + alAt(rci2, 3))) + alWrap((alAt(rn20a, 3) + alAt(rn20b, 3)))))))
			rnLeg := alGet(rmap, "neg:leg")
			if (rnLeg == nil) {
				return nil, "legacy negative test suite missing worker result"
			} else {
				if pairp(alAt(rnLeg, 3)) {
					xavPrintLines(alAt(rnLeg, 3))
				}
				if (alAt(rnLeg, 0) == nil) {
					return nil, alStr(alAt(rnLeg, 4))
				} else {
					okAp0, af0, mf0, mi0, errAp0 := xavCollectAirO2(xavAirO2SelfTestTargets(), rmap, 0, 0, 0, verbose)
					if (okAp0 == nil) {
						return nil, alCat("AIR verification failed: ", errAp0)
					} else {
						okAp, af, mf, mi, errAp := xavCollectAirRegN22(rmap, af0, mf0, mi0, verbose)
						if (okAp == nil) {
							return nil, alCat("AIR verification failed: ", errAp)
						} else {
							rnAir := alGet(rmap, "neg:air")
							if (rnAir == nil) {
								return nil, "AIR verification failed: missing negative test worker result"
							} else {
								if pairp(alAt(rnAir, 3)) {
									xavPrintLines(alAt(rnAir, 3))
								}
								if (alAt(rnAir, 0) == nil) {
									return nil, alCat("AIR verification failed: ", alStr(alAt(rnAir, 4)))
								} else {
									renc := alGet(rmap, "enc")
									if (renc == nil) {
										return nil, "encoder cross-check failed: missing worker result"
									} else {
										if stringp(alAt(renc, 2)) {
											print(alAt(renc, 2))
										}
										if (alAt(renc, 0) == nil) {
											return nil, alCat("encoder cross-check failed: ", alAt(renc, 1))
										} else {
											return xavStGcdSummary(
												alGet(rmap, "gcd"),
												alCat("targets=4x2 fns=", alStr(totFns), " insts=", alStr(totInsts), " neg_rejected=", alStr(alAt(rnLeg, 1)), "/", alStr(alAt(rnLeg, 2))),
												alCat("air_targets=5x2+4xO2 air_fns=", alStr(af), " air_mir_fns=", alStr(mf), " air_mir_insts=", alStr(mi), " air_faults=", alStr(alAt(rnAir, 1)), "/", alStr(alAt(rnAir, 2)), " ", alAt(renc, 1)),
											)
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

// Print CLI usage and option descriptions for alien-ir-verify.
// !caps: !io
func xavPrintHelp() any {
	print("Alien Pure Native Live IR + AIR/MIR CFG Verifier & 0..176 (174-Opcode) Encoder Cross-Checker")
	print("")
	print("Usage: alien-ir-verify [options]")
	print("  --file <aln>        Dump & verify live IR (-O1 & -O2; or AIR/MIR with --air) of a .aln file")
	print("  --o1                With --file, verify -O1 only")
	print("  --o2                With --file, verify -O2 only")
	print("  --air               Verify AIR-H/AIR-L CFG/SSA/P1 + AIR x86-64 MIR CFG/R1-R4 (with --file or full AIR suite)")
	print("  --air-file <dump>   Directly verify a dumped AIR module or xa-air-mir-dump S-expression file")
	print("  --ir-file <ir>      Directly verify a dumped legacy IR S-expression file")
	print("  --check-encoder     Run exhaustive opcode size + ELF64 vs GAS cross-check")
	print("  --self-test         Run legacy (4x2 + 80 neg + 9 gcd), AIR/MIR (5x2+4xO2 + 71 neg) & encoder cross-check")
	print("  --jobs <N>          Parallel worker threads for --self-test / --air (1..16, default: 8)")
	print("  --compiler <path>   Compiler binary (default: next to this executable)")
	print("  --verbose, -v       Print per-target verification details")
	print("  --help, -h          Show this help message")
	return 0
}

// Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
// resolved), never CWD-relative: running a tool inside an untrusted checkout must not
// execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
// Find the index of the final '/' separator in a path string, or -1 if none.
func xavLastSlash(s string, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 47) {
		return i
	} else {
		return xavLastSlash(s, alWrap((i - 1)))
	}
}

// Resolve the directory containing the running verifier binary via /proc/$PPID/exe.
// !caps: !exec
func xavSelfDir() any {
	ex := sysExec([]any{"/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"}, "")
	raw := nth(1, ex)
	n0 := alLen(raw)
	out := func() any { if ((n0 > 0) && (alAt(raw, alWrap((n0 - 1))) == 10)) { return alSub(raw, 0, alWrap((n0 - 1))) }; return raw }()
	n := alLen(out)
	if ((nth(0, ex) == 0) && (n > 1) && (alAt(out, 0) == 47)) {
		i := xavLastSlash(out, alWrap((n - 1)))
		if (i > 0) {
			return alSub(out, 0, i)
		} else {
			return "/"
		}
	} else {
		return nil
	}
}

// Build a sibling binary path under the verifier's own install directory.
func xavDefaultPath(dir any, name string) string {
	if (dir == nil) {
		return ""
	} else if alEqual(dir, "/") {
		return alCat("/", name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Populate the default sibling alien-compiler path when --compiler was not supplied.
// !caps: !exec
func xavFillDefaults(cfg XaiCfgMap) XaiCfgMap {
	if (alGet(cfg, "compiler") == nil) {
		return alPut(cfg, "compiler", xavDefaultPath(xavSelfDir(), "alien-compiler"))
	} else {
		return cfg
	}
}

// Construct the default CLI configuration map before argument parsing.
func xavDefaultCfg() XaiCfgMap {
	m := map[any]any{}
	m_2 := alPut(m, "file", nil)
	m_3 := alPut(m_2, "ir-file", nil)
	m_4 := alPut(m_3, "air-file", nil)
	m_5 := alPut(m_4, "air", nil)
	m_6 := alPut(m_5, "o1-only", nil)
	m_7 := alPut(m_6, "o2-only", nil)
	m_8 := alPut(m_7, "check-encoder", nil)
	m_9 := alPut(m_8, "self-test", nil)
	m_10 := alPut(m_9, "compiler", nil)
	m_11 := alPut(m_10, "jobs", 8)
	m_12 := alPut(m_11, "verbose", nil)
	m_13 := alPut(m_12, "help", nil)
	return m_13
}

// Parse a strictly positive decimal integer string for --jobs, returning nil on non-digits.
func xavParsePosIntLoop(s string, i int64, n int64, acc int64) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xavParsePosIntLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + alWrap((c - 48)))))
		} else {
			return nil
		}
	}
}

// Parse CLI flags and option values into the configuration map, rejecting unknown or incomplete flags.
func xavParseArgsLoop(args XaiStrList, cfg XaiCfgMap) struct{ Head bool; Tail any } {
	if (args == nil) {
		return alCons(true, cfg)
	} else {
		a := alHead(args)
		rem := alTail(args)
		if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xavParseArgsLoop(rem, alPut(cfg, "help", true))
		} else if (alEqual(a, "--verbose") || alEqual(a, "-v")) {
			return xavParseArgsLoop(rem, alPut(cfg, "verbose", true))
		} else if alEqual(a, "--o1") {
			return xavParseArgsLoop(rem, alPut(cfg, "o1-only", true))
		} else if alEqual(a, "--o2") {
			return xavParseArgsLoop(rem, alPut(cfg, "o2-only", true))
		} else if alEqual(a, "--air") {
			return xavParseArgsLoop(rem, alPut(cfg, "air", true))
		} else if alEqual(a, "--check-encoder") {
			return xavParseArgsLoop(rem, alPut(cfg, "check-encoder", true))
		} else if alEqual(a, "--self-test") {
			return xavParseArgsLoop(rem, alPut(cfg, "self-test", true))
		} else if alEqual(a, "--jobs") {
			if (rem == nil) {
				return alCons(nil, "missing value for --jobs")
			} else {
				sv := alHead(rem)
				jv := func() any { if (alLen(sv) == 0) { return nil }; return xavParsePosIntLoop(sv, 0, alLen(sv), 0) }()
				if ((jv == nil) || (jv < 1) || (jv > 16)) {
					return alCons(nil, alCat("invalid --jobs value (expected 1..16): ", sv))
				} else {
					return xavParseArgsLoop(alTail(rem), alPut(cfg, "jobs", jv))
				}
			}
		} else if alEqual(a, "--file") {
			if (rem == nil) {
				return alCons(nil, "missing value for --file")
			} else {
				return xavParseArgsLoop(alTail(rem), alPut(cfg, "file", alHead(rem)))
			}
		} else if alEqual(a, "--ir-file") {
			if (rem == nil) {
				return alCons(nil, "missing value for --ir-file")
			} else {
				return xavParseArgsLoop(alTail(rem), alPut(cfg, "ir-file", alHead(rem)))
			}
		} else if alEqual(a, "--air-file") {
			if (rem == nil) {
				return alCons(nil, "missing value for --air-file")
			} else {
				return xavParseArgsLoop(alTail(rem), alPut(cfg, "air-file", alHead(rem)))
			}
		} else if alEqual(a, "--compiler") {
			if (rem == nil) {
				return alCons(nil, "missing value for --compiler")
			} else {
				return xavParseArgsLoop(alTail(rem), alPut(cfg, "compiler", alHead(rem)))
			}
		} else {
			return alCons(nil, alCat("unknown argument: ", a))
		}
	}
}

// Clean up the scratch directory, print timed PASS/FAIL summary, and return exit code 0 or 1.
// !caps: (!io !fs-ro !exec)
func xavFinish(td any, t0 any, okP bool, msg string) int64 {
	_rm := xavRmRf(td)
	ms := xavMsSince(t0)
	if alTruthy(okP) {
		print(alCat("IR-VERIFY PASS (", alStr(ms), " ms): ", msg))
		return 0
	} else {
		xavWriteStderr(alCat("IR-VERIFY FAIL (", alStr(ms), " ms): ", msg, "\n"))
		return 1
	}
}

// Verify a single .aln source file under -O1, -O2, or both according to CLI flags.
// !caps: (!io !fs-ro !exec !try)
func xavRunFileMode(cfg XaiCfgMap, td string, t0 any) int64 {
	comp := alGet(cfg, "compiler")
	lp := alGet(cfg, "file")
	airP := alGet(cfg, "air")
	o1Only := alGet(cfg, "o1-only")
	o2Only := alGet(cfg, "o2-only")
	doO1 := alOr((!alTruthy(o2Only)), func() any { return o1Only })
	doO2 := alOr((!alTruthy(o1Only)), func() any { return o2Only })
	if (!alTruthy(xavFileExistsP(lp))) {
		return xavFinish(td, t0, nil, alCat("source file not found: ", lp))
	} else if alTruthy(airP) {
		rtTbls := xavMakeRtTables()
		ok1, m1, af1, mf1, mi1 := xavVerifyLispAirRt(comp, lp, td, "file_air", nil, rtTbls)
		if (ok1 == nil) {
			return xavFinish(td, t0, nil, alCat(lp, " (--backend air): ", m1))
		} else {
			ok2, m2, af2, mf2, mi2 := xavVerifyLispAirRt(comp, lp, td, "file_m4b", true, rtTbls)
			if (ok2 == nil) {
				return xavFinish(td, t0, nil, alCat(lp, " (--backend air-m4b): ", m2))
			} else if alTruthy(o2Only) {
				ok3, m3, af3, mf3, mi3 := xavVerifyLispAirO2Rt(comp, lp, td, "file_air_o2", rtTbls)
				if (ok3 == nil) {
					return xavFinish(td, t0, nil, alCat(lp, " (--backend air -O2): ", m3))
				} else {
					return xavFinish(
						td,
						t0,
						true,
						alCat("air-file=", lp, " air(air_fns=", alStr(af1), ",mir_fns=", alStr(mf1), ",mir_insts=", alStr(mi1), ")", " air-m4b(air_fns=", alStr(af2), ",mir_fns=", alStr(mf2), ",mir_insts=", alStr(mi2), ")", " air-o2(air_fns=", alStr(af3), ",mir_fns=", alStr(mf3), ",mir_insts=", alStr(mi3), ")"),
					)
				}
			} else {
				return xavFinish(
					td,
					t0,
					true,
					alCat("air-file=", lp, " air(air_fns=", alStr(af1), ",mir_fns=", alStr(mf1), ",mir_insts=", alStr(mi1), ")", " air-m4b(air_fns=", alStr(af2), ",mir_fns=", alStr(mf2), ",mir_insts=", alStr(mi2), ")"),
				)
			}
		}
	} else {
		ok1, msg1, nf1, ni1 := func() any { if alTruthy(doO1) { return xavVerifyLispOpt(comp, lp, td, "file_o1", nil) }; return alValues(true, "OK", 0, 0) }()
		if (ok1 == nil) {
			return xavFinish(td, t0, nil, alCat(lp, " (-O1): ", msg1))
		} else {
			ok2, msg2, nf2, ni2 := func() any { if alTruthy(doO2) { return xavVerifyLispOpt(comp, lp, td, "file_o2", true) }; return alValues(true, "OK", 0, 0) }()
			if (ok2 == nil) {
				return xavFinish(td, t0, nil, alCat(lp, " (-O2): ", msg2))
			} else {
				return xavFinish(
					td,
					t0,
					true,
					alCat("file=", lp, func() any { if alTruthy(doO1) { return alCat(" -O1(fns=", alStr(nf1), ",insts=", alStr(ni1), ")") }; return "" }(), func() any { if alTruthy(doO2) { return alCat(" -O2(fns=", alStr(nf2), ",insts=", alStr(ni2), ")") }; return "" }()),
				)
			}
		}
	}
}

// Exported CLI entrypoint dispatching --ir-file, --file, --check-encoder, and --self-test modes.
// !caps: (!io !fs !exec !actors !try)
func xaCliMain() any {
	t0 := sysTimeNs()
	pres := xavParseArgsLoop(alTail(sysArgv()), xavDefaultCfg())
	if (alHead(pres) == nil) {
		return xavErr(alTail(pres))
	} else {
		cfg := xavFillDefaults(alTail(pres))
		if alTruthy(alGet(cfg, "help")) {
			return xavPrintHelp()
		} else if (!(alGet(cfg, "ir-file") == nil)) {
			irp := alGet(cfg, "ir-file")
			ok, msg, nf, ni := xavVerifyIrFile(irp)
			if alTruthy(ok) {
				return xavFinish(nil, t0, true, alCat("ir-file=", irp, " fns=", alStr(nf), " insts=", alStr(ni)))
			} else {
				return xavFinish(nil, t0, nil, alCat(irp, ": ", msg))
			}
		} else if (!(alGet(cfg, "air-file") == nil)) {
			ap := alGet(cfg, "air-file")
			ok, msg, af, mf, mi := xavVerifyAirFile(ap)
			if alTruthy(ok) {
				return xavFinish(
					nil,
					t0,
					true,
					alCat("air-file=", ap, " air_fns=", alStr(af), " mir_fns=", alStr(mf), " mir_insts=", alStr(mi)),
				)
			} else {
				return xavFinish(nil, t0, nil, alCat(ap, ": ", msg))
			}
		} else if (alTruthy(alGet(cfg, "self-test")) ||
			alTruthy(alGet(cfg, "check-encoder")) ||
			alTruthy(alGet(cfg, "air")) ||
			(!(alGet(cfg, "file") == nil))) {
			comp := alGet(cfg, "compiler")
			if (!alTruthy(xavFileExistsP(comp))) {
				return xavErr(alCat("compiler not found: ", comp))
			} else {
				tdRes := xavMktempDir()
				if (alHead(tdRes) == nil) {
					return xavErr(alTail(tdRes))
				} else {
					td := alTail(tdRes)
					if alTruthy(alGet(cfg, "self-test")) {
						ok, msg := xavRunSelfTest(comp, td, alGet(cfg, "verbose"), alGet(cfg, "jobs"))
						return xavFinish(td, t0, ok, msg)
					} else if alTruthy(alGet(cfg, "check-encoder")) {
						ok, msg := xavRunCheckEncoder(comp, td)
						return xavFinish(td, t0, ok, msg)
					} else if (alTruthy(alGet(cfg, "air")) && (alGet(cfg, "file") == nil)) {
						ok, msg := xavRunAirSuiteJobs(comp, td, alGet(cfg, "verbose"), alGet(cfg, "jobs"))
						return xavFinish(td, t0, ok, msg)
					} else {
						return xavRunFileMode(cfg, td, t0)
					}
				}
			}
		} else {
			xavPrintHelp()
			return 1
		}
	}
}

