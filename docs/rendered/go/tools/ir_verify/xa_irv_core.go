// [Alien pure view (go) | 87 fns, 0 structs | 13 effectful]
// effects: sys-exec=4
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
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
func alApply(fn any, args any) any { _ = args; return fn }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }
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

type XaiJtblMap = map[string]XaiIntList

type XaiFpMap = map[int64]any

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
	return ((start >= 0) && alTruthy(stringEqAt(s, start, sfx)))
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
	} else if (alEq(va, alSym("fx")) && alEq(vb, alSym("fx"))) {
		return alSym("fx")
	} else {
		return nil
	}
}

// Update only left-hand slots whose taint changes in the join; a slot that becomes clean (nil) is removed, since every
// reader treats a present key with an unknown tag as raw.
func xavRslotsMergeLeft(ks XaiIntList, a XaiRslotsMap, b XaiRslotsMap) XaiRslotsMap {
	if (ks == nil) {
		return a
	} else {
		k := alHead(ks)
		old := alGet(a, k)
		v := xavRslotsMergeVal(old, alGet(b, k))
		return xavRslotsMergeLeft(
			alTail(ks),
			func() any {
				if alEq(v, old) {
					return a
				} else if (v == nil) {
					return alDel(a, k)
				} else {
					return alPut(a, k, v)
				}
			}(),
			b,
		)
	}
}

// Add right-only slots, demoting allocation pointers that lack left-hand proof (a right-only 'fx slot joins clean).
func xavRslotsMergeRight(ks XaiIntList, acc XaiRslotsMap, b XaiRslotsMap) XaiRslotsMap {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		v := func() any { if alHas(acc, k) { return nil }; return xavRslotsMergeVal(nil, alGet(b, k)) }()
		return xavRslotsMergeRight(
			alTail(ks),
			func() any { if (v == nil) { return acc }; return alPut(acc, k, v) }(),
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

// Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts [jtbls])`: every
// function label and every label defined in any function's instruction stream, with or without jump-table metadata.
func xavAmirCollectCodeLbls(fents any, m XaiStrSet) XaiStrSet {
	if (!pairp(fents)) {
		return m
	} else {
		fe := alHead(fents)
		m1 := func() any { if (pairp(fe) && (!(nth(0, fe) == nil))) { return alPut(m, xavLblKey(alStr(nth(0, fe))), true) }; return m }()
		m2 := func() any { if (pairp(fe) && ((xavListLen(fe) == 5) || (xavListLen(fe) == 6))) { return xavCollectCodeLblsInsts(nth(4, fe), m1) }; return m1 }()
		return xavAmirCollectCodeLbls(alTail(fents), m2)
	}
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
		return (alTruthy(xavStrStartsWithP(lbl, "rt_err_")) ||
			alTruthy(xavStrStartsWithP(lbl, "rt_sb_unwind")) ||
			alEqual(lbl, "rt_fatal") ||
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

// Identifies the runtime calls whose result stays raw in rax: the checked signed integer unboxers and the 0/1
// in-place probes the inline FBIP fast paths call (`rt_w1d_in_nursery`, `rt_w1d_strbuf_writable`,
// `rt_w1d_vec_writable`; x86-64 normally expands the first and last inline, but a real call stays raw).
func xavRtI64UnboxP(tgt any) any {
	return (alEqual(tgt, "rt_val_to_i64") ||
		alEqual(tgt, "rt_val_to_raw_i64") ||
		alEqual(tgt, "rt_w1d_in_nursery") ||
		alEqual(tgt, "rt_w1d_strbuf_writable") ||
		alEqual(tgt, "rt_w1d_vec_writable"))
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
			"rt_b_bytes_u16_at",
			"rt_b_bytes_u56_at",
			"rt_b_bytes_u16be_at",
			"rt_b_bytes_u32be_at",
			"rt_b_fxmulhi",
			"rt_b_bytes_byte",
			"rt_b_bytes_find_non_ascii",
			"rt_b_bytes_find_byte_in",
			"rt_b_bytes_find_json_special",
			"rt_b_bytes_skip_json_ws",
			"rt_w1d_strbuf_writable",
			"rt_w1d_in_nursery",
			"rt_w1d_vec_writable",
			"rt_b_i32_vec_ref",
			"rt_b_u8_vec_ref",
			"rt_b_u8_vec_find",
			"rt_b_u8_vec_sum",
			"rt_b_nth",
			"rt_b_assoc",
			"rt_b_member",
			"rt_b_map_get",
			"rt_b_map_has",
			"rt_b_map_get_raw",
			"rt_b_map_has_raw",
			"rt_b_map_get_sym_raw",
			"rt_b_map_has_sym_raw",
			"rt_map_get_str_range",
			"rt_b_string_eq_at",
			"rt_b_string_find",
			"rt_b_slice_ref",
			"rt_b_slice_eq",
			"rt_str_range_eq",
			"rt_b_f64_eq",
			"rt_b_f64_lt",
			"rt_b_f64_gt",
			"rt_f64_unbox",
			"rt_f64_both",
			"rt_big_cmp_abs",
			"rt_crc32c_hw",
			"rt_el_core",
			"rt_ryu_ent_mv",
			"rt_slice_chk",
			"rt_sha256_blocks_shani",
			"rt_ffi_find_json_special",
			"rt_ffi_skip_json_ws",
			"rt_ffi_span_eq",
			"rt_ffi_memeq",
			"rt_ffi_copy_at",
			"rt_ffi_memcpy",
			"rt_ffi_read_u8",
			"rt_ffi_write_u8",
			"rt_ffi_read_i64_fx",
			"rt_ffi_read_i32",
			"rt_ffi_read_u32",
			"rt_ffi_write_i32",
			"rt_ffi_write_i64",
			"rt_ffi_write_f64",
			"rt_ffi_scan_copy_json_str",
			"rt_ffi_parse_i64_to",
			"rt_ffi_parse_f64_to",
			"rt_ffi_read_leb128_to",
			"rt_ffi_read_zigzag_to",
			"rt_ffi_read_zigzag_array",
			"rt_ffi_write_leb128",
			"rt_ffi_write_zigzag",
			"rt_ffi_write_zigzag_from",
			"rt_ffi_write_zigzag_array",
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

// Decode an uncounted no-heap-regs `[rbp - 8]` tag `0x5A5A5A00 | (q12 << 4) | q13` into its 8-bit `(q12<<4)|q13`
// payload (with `q12`/`q13` in `{0, 2..6}`, at least one non-zero and distinct), or `0` for any other immediate.
func xavAmirNhrHdrMeta(imm int64) int64 {
	if (!(alShr(imm, 8) == 5921370)) {
		return 0
	} else {
		q12 := (alShr(imm, 4) & 15)
		q13 := (imm & 15)
		ok12 := ((q12 == 0) || ((q12 >= 2) && (q12 <= 6)))
		ok13 := ((q13 == 0) || ((q13 >= 2) && (q13 <= 6)))
		if (alTruthy(ok12) &&
			alTruthy(ok13) &&
			((q12 > 0) || (q13 > 0)) &&
			((q12 == 0) || (q13 == 0) || (!(q12 == q13)))) {
			return (imm & 255)
		} else {
			return 0
		}
	}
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
			"rt_b_bytes_u16_at",
			"rt_b_bytes_u56_at",
			"rt_b_bytes_u16be_at",
			"rt_b_bytes_u32be_at",
			"rt_b_fxmulhi",
			"rt_w1d_strbuf_writable",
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
	m3 := alPut(alPut(m2, "rt_b_f64_vec_sum", 31), "rt_b_f64_vec_sum_u", 31)
	m4 := alPut(alPut(m3, "rt_b_f64_vec_dot", 63), "rt_b_f64_vec_dot_u", 63)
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

// True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
// forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
func xavMvUserCallP(lbl any) bool {
	return ((lbl == nil) ||
		alEqual(lbl, "rt_call_clo") ||
		alEqual(lbl, "rt_b_apply") ||
		alEqual(lbl, "rt_b_funcall") ||
		(!(alTruthy(xavStrStartsWithP(lbl, "rt_")))))
}

// Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
func xavCallClobberMasks(lbl any, rtTbls []any, fnMvMin XaiStrIntMap) (int64, int64, int64, int64) {
	raxOnly := nth(1, rtTbls)
	ccaSet := nth(2, rtTbls)
	xmmPres := nth(3, rtTbls)
	xmmPart := nth(4, rtTbls)
	if alTruthy(xavMvUserCallP(lbl)) {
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
			default:
				return xavCheckInstOperands(ins, fnName, idx, op, alen)
			}
		}
	}
}

// Analysis 1 operand checks for immediate ALU, rip-relative, push/pop, shift/rotate and SIB opcodes.
// local
func xavCheckInstOperands(ins any, fnName string, idx int64, op any, alen int64) any {
	__xar_case_k := op
	switch __xar_case_k {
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
	default:
		return xavCheckInstOperandsB(ins, fnName, idx, op, alen)
	}
}

// Analysis 1 operand checks for mov-mi64, data pseudo-ops, gs:/cmov/imul-rri and VEX opcodes; others are unhandled.
// local
func xavCheckInstOperandsB(ins any, fnName string, idx int64, op any, alen int64) any {
	__xar_case_k := op
	switch __xar_case_k {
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

// Recognize param-type-guard sublabel "<fn>_tg<digits>"
func xavIsTgSublabelP(lbl string) bool {
	pos := stringFind(lbl, "_tg", 0)
	if (pos < 0) {
		return nil
	} else {
		after := alWrap((pos + 3))
		n := alLen(lbl)
		return ((after < n) && alTruthy(xavAllDigitsP(lbl, after, n)))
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

// Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
// Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
func xavIsTermInstP(ins []any) bool {
	op := alHead(ins)
	return ((op == 5) ||
		(op == 6) ||
		(op == 7) ||
		(op == 8) ||
		(op == 21) ||
		(op == 60) ||
		((op == 9) && alTruthy(xavTrapLabelP(nth(1, ins)))))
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

