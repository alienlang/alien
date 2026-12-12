// [Alien pure view (go) | 174 fns, 0 structs | 53 effectful]
// effects: sys-exec=7, io=6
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
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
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

// Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
// macro
func xarLetOk(bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alSym("res#"), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xar-let-ok"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Result binder invoking custom error handler (evar ebody) on (nil . err).
// macro
func xarLetOkWith(errSpec any, bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		evar := alHead(errSpec)
		ebody := alHead(alTail(errSpec))
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alList(alSym("let"), alList(alList(alUnquote(evar), alList(alSym("cdr"), alSym("res#")))), alUnquote(ebody)), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xar-let-ok-with"), alUnquote(errSpec), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
// macro
func xarLetErrWith(errSpec any, bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		evar := alHead(errSpec)
		ebody := alHead(alTail(errSpec))
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("eq"), alList(alSym("car"), alSym("res#")), alList(alSym("quote"), alSym("err"))), alList(alSym("let"), alList(alList(alUnquote(evar), alList(alSym("cdr"), alSym("res#")))), alUnquote(ebody)), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xar-let-err-with"), alUnquote(errSpec), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Run a child alien-run with the shared BASE command prefix followed by the given arguments.
// macro
func xarMStRun(base any, args ...any) any {
	return alQuasiquote(alList(alSym("xar-st-exec"), alList(alSym("append"), alUnquote(base), alList(alSym("list"), alUnquoteSplice(args)))))
}

// True when a child run exited 0.
// macro
func xarMRc0(r any) any {
	return alQuasiquote(alList(alSym("fx="), alList(alSym("vec-get-or"), alUnquote(r), 0, 1), 0))
}

// True when a child run exited 0 and printed exactly OUT on stdout.
// macro
func xarMOkOut(r any, out any) any {
	return alQuasiquote(alList(alSym("and"), alList(alSym("fx="), alList(alSym("vec-get-or"), alUnquote(r), 0, 1), 0), alList(alSym("equal"), alList(alSym("vec-get-or"), alUnquote(r), 1, ""), alUnquote(out))))
}

// True when a child run failed with a nonzero exit and its stderr mentions SUB.
// macro
func xarMFailHas(r any, sub any) any {
	return alQuasiquote(alList(alSym("and"), alList(alSym("not"), alList(alSym("fx="), alList(alSym("vec-get-or"), alUnquote(r), 0, 0), 0)), alList(alSym("xar-str-contains-p"), alList(alSym("vec-get-or"), alUnquote(r), 2, ""), alUnquote(sub))))
}

// Run a child alien-run like `xar-m-st-run`, but from working directory DIR (with CDPATH cleared).
// macro
func xarMStRunIn(dir any, base any, args ...any) any {
	return alQuasiquote(alList(alSym("xar-st-exec"), alList(alSym("append"), alList(alSym("list"), "/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", alUnquote(dir)), alUnquote(base), alList(alSym("list"), alUnquoteSplice(args)))))
}

// A child run's stdout with one trailing newline stripped (e.g. a `--build-only` binary path).
// macro
func xarMOut1(r any) any {
	return alQuasiquote(alList(alSym("xar-strip-one-nl"), alList(alSym("vec-get-or"), alUnquote(r), 1, "")))
}

// True when every listed child run failed with a nonzero exit and mentions SUB on stderr.
// macro
func xarMAllFailHas(sub any, rs ...any) any {
	if (alTail(rs) == nil) {
		return alQuasiquote(alList(alSym("xar-m-fail-has"), alUnquote(alHead(rs)), alUnquote(sub)))
	} else {
		return alQuasiquote(alList(alSym("and"), alList(alSym("xar-m-fail-has"), alUnquote(alHead(rs)), alUnquote(sub)), alList(alSym("xar-m-all-fail-has"), alUnquote(sub), alUnquoteSplice(alTail(rs)))))
	}
}

// Render a child run's exit code (-1 when absent) for failure diagnostics.
// macro
func xarMRcStr(r any) any {
	return alQuasiquote(alList(alSym("str"), alList(alSym("vec-get-or"), alUnquote(r), 0, -1)))
}

// List of strings (CLI arguments, path segments, module names).
type XarStrList = []string

// CLI option map storing boolean flags, optional string paths, and forwarded arg lists.
type XarOpts = map[string]any

// Set of string names backed by a bool-valued map.
type XarStrSet = map[string]bool

// Boolean-tagged result pair: (t . value) on success or (nil . error-message) on failure.
type XarResult = struct{ Head bool; Tail any }

// Symbol-tagged result pair: ('ok . value), ('err . msg), ('sec . msg), or ('missing . nil).
type XarTagResult = struct{ Head AlSym; Tail any }

// Tagged tuple vector returned by compilation or self-test helpers.
type XarVecRes = []any

// Build an internal shell command without inherited Bash options.
func xarShellArgv(args XarStrList) XarStrList {
	return append([]any{"env", "-u", "SHELLOPTS", "-u", "BASHOPTS", "/bin/sh", "-c"}, args)
}

// Write non-empty raw bytes to stdout verbatim via write-stdout without adding a trailing newline.
// !caps: (!io !try)
func xarWriteStdout(s string) any {
	if (alLen(s) == 0) {
		return nil
	} else {
		_r := xaTry(
			func() any {
				return writeStdout(s)
			},
		)
		return nil
	}
}

// Build an argv invoking /bin/sh -c with SHELLOPTS and BASHOPTS stripped so caller shell options cannot alter internal helpers.
func xarSafeShArgv(script string, args XarStrList) XarStrList {
	return alCons("/usr/bin/env", alCons("-u", alCons("SHELLOPTS", alCons("-u", alCons("BASHOPTS", alCons("/bin/sh", alCons("-c", alCons(script, args))))))))
}

// Write non-empty raw bytes to fd 2 without adding a trailing newline (zero-fork print-err when LF-terminated).
// !caps: (!io !fs-ro !exec !try)
func xarPrintErrRaw(s string, n int64) any {
	if (alAt(s, alWrap((n - 1))) == 10) {
		return printErr(alSub(s, 0, alWrap((n - 1))))
	} else {
		catBin := func() any { if alTruthy(xarExecutableP("/usr/bin/cat")) { return "/usr/bin/cat" }; return "/bin/cat" }()
		cmd := xarShellArgv([]any{alCat("exec ", catBin, " >&2")})
		sp := xaTry(
			func() any {
				return procSpawn(cmd)
			},
		)
		if (!(alEq(alAt(sp, 0), alSym("ok")))) {
			return printErr(s)
		} else {
			h := alAt(sp, 1)
			wr := xaTry(
				func() any {
					procWrite(h, s)
					procWrite(h, nil)
					return true
				},
			)
			_cl := func() any {
				if alEq(alAt(wr, 0), alSym("ok")) {
					return nil
				} else {
					return xaTry(
						func() any {
							return procWrite(h, nil)
						},
					)
				}
			}()
			wt := xaTry(
				func() any {
					return procWait(h)
				},
			)
			if (alEq(alAt(wr, 0), alSym("ok")) && alEq(alAt(wt, 0), alSym("ok")) && (alAt(wt, 1) == 0)) {
				return nil
			} else {
				return printErr(s)
			}
		}
	}
}

// Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
// !caps: (!io !fs-ro !exec !try)
func xarWriteStderr(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (!(xarTryStat("/dev/stderr") == nil)) {
		return xarPrintErrRaw(s, n)
	} else {
		return xarWriteStdout(s)
	}
}

// Relay captured child stdout and stderr faithfully without adding spurious blank lines or trailing newlines.
// !caps: (!io !fs-ro !exec !try)
func xarForwardIo(out string, err string) any {
	xarWriteStdout(out)
	xarWriteStderr(err)
	return nil
}

// Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
func xarNormRc(rc int64) int64 {
	if (rc < 0) {
		return alWrap((128 + alWrap((0 - rc))))
	} else {
		return rc
	}
}

// Print an alien-run error line to stderr and return the requested process exit code.
// !caps: (!io !fs-ro !exec !try)
func xarErr(msg string, code int64) int64 {
	xarWriteStderr(alCat("alien-run: error: ", msg, "\n"))
	return code
}

// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
func xarHexNibble(v int64) string {
	if (v < 10) {
		return bytesByte(alWrap((48 + v)))
	} else {
		return bytesByte(alWrap((87 + v)))
	}
}

// Decode a lowercase hexadecimal ASCII byte into 0..15, or -1 if invalid.
func xarHexVal(c any) any {
	if ((c >= 48) && (c <= 57)) {
		return alWrap((c - 48))
	} else if ((c >= 97) && (c <= 102)) {
		return alWrap((c - 87))
	} else {
		return -1
	}
}

// Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
func xarBytesToHexLoop(b string, i int64, n int64, acc XarStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(b, i)
		return xarBytesToHexLoop(
			b,
			alWrap((i + 1)),
			n,
			alCons(xarHexNibble((c & 15)), alCons(xarHexNibble((alShr(c, 4) & 15)), acc)),
		)
	}
}

// Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
func xarSha256Hex(s string) string {
	raw := sha256(s)
	return xarBytesToHexLoop(raw, 0, alLen(raw), nil)
}

// Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
func xarHexCharP(c int64) bool {
	return (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)))
}

// Test whether an ASCII byte code is a decimal digit ('0'-'9').
func xarDigitByteP(c int64) bool {
	return ((c >= 48) && (c <= 57))
}

// Tail-recursively verify that every byte of a string satisfies a checked byte predicate.
func xarStrAllBytesLoop(s string, i int64, n int64, pred func(int64) bool) bool {
	if (i >= n) {
		return true
	} else if alTruthy(pred(alAt(s, i))) {
		return xarStrAllBytesLoop(s, alWrap((i + 1)), n, pred)
	} else {
		return nil
	}
}

// Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
func xarHex64P(s any) bool {
	return (stringp(s) && (alLen(s) == 64) && alTruthy(xarStrAllBytesLoop(s, 0, 64, xarHexCharP)))
}

// Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
func xarBadCtrlByteP(cc int64) bool {
	return ((cc < 32) || (cc == 127))
}

// Reject ASCII control bytes without going through generic sequence indexing.
func xarHasBadCtrlLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if alTruthy(xarBadCtrlByteP(alAt(s, i))) {
		return true
	} else {
		return xarHasBadCtrlLoop(s, alWrap((i + 1)), n)
	}
}

// Return true if a string contains any unsafe control byte.
func xarHasBadCtrlP(s any) bool {
	if (s == nil) {
		return nil
	} else {
		return xarHasBadCtrlLoop(s, 0, alLen(s))
	}
}

// Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
func xarStripOneNl(s any) string {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		if ((n > 0) && (alAt(s, alWrap((n - 1))) == 10)) {
			return alSub(s, 0, alWrap((n - 1)))
		} else {
			return s
		}
	}
}

// Validate that a string is a non-empty unsigned ASCII decimal integer.
func xarUintStrP(s any) bool {
	return (stringp(s) && (alLen(s) > 0) && alTruthy(xarStrAllBytesLoop(s, 0, alLen(s), xarDigitByteP)))
}

// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
func xarWsByteP(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
func xarTrimRight(s string, lo int64, hi int64) int64 {
	if (hi <= lo) {
		return lo
	} else if alTruthy(xarWsByteP(alAt(s, alWrap((hi - 1))))) {
		return xarTrimRight(s, lo, alWrap((hi - 1)))
	} else {
		return hi
	}
}

// Strip leading and trailing ASCII whitespace, returning empty string for nil.
func xarTrim(s any) string {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		lo := bytesSkipWs(s, 0)
		hi := xarTrimRight(s, lo, n)
		return alSub(s, lo, hi)
	}
}

// Scan backward to find the last '/' separator in a path, or -1 if none.
func xarLastSlash(s string, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 47) {
		return i
	} else {
		return xarLastSlash(s, alWrap((i - 1)))
	}
}

// Strip trailing slashes from a POSIX path while preserving root "/".
func xarStripTrailingSlashes(path string, hi int64) string {
	if ((hi > 1) && (alAt(path, alWrap((hi - 1))) == 47)) {
		return xarStripTrailingSlashes(path, alWrap((hi - 1)))
	} else {
		return alSub(path, 0, hi)
	}
}

// Return the parent directory portion of a POSIX path.
func xarDirname(path any) string {
	if ((path == nil) || (alLen(path) == 0)) {
		return "."
	} else {
		clean := xarStripTrailingSlashes(path, alLen(path))
		n := alLen(clean)
		idx := xarLastSlash(clean, alWrap((n - 1)))
		if (idx < 0) {
			return "."
		} else if (idx == 0) {
			return "/"
		} else {
			return alSub(clean, 0, idx)
		}
	}
}

// Return the final path component of a POSIX path after stripping trailing slashes.
func xarBasename(path any) string {
	if ((path == nil) || (alLen(path) == 0)) {
		return ""
	} else {
		clean := xarStripTrailingSlashes(path, alLen(path))
		n := alLen(clean)
		idx := xarLastSlash(clean, alWrap((n - 1)))
		if (idx < 0) {
			return clean
		} else {
			return alSub(clean, alWrap((idx + 1)), n)
		}
	}
}

// Join a directory and child entry name with a single slash separator.
func xarPathJoin(dir string, name string) string {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, -1) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Check whether a path is non-empty and starts with '/'.
func xarAbsPathP(p any) bool {
	return ((!(p == nil)) && (alLen(p) > 0) && (alAt(p, 0) == 47))
}

// Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
func xarExplicitPath(p any) any {
	if ((p == nil) || (alLen(p) == 0) || (xarLastSlash(p, alWrap((alLen(p) - 1))) >= 0)) {
		return p
	} else {
		return alCat("./", p)
	}
}

// Test whether a CLI token begins with '-'.
func xarStartsWithDashP(s any) bool {
	return ((!(s == nil)) && (alLen(s) > 0) && (alAt(s, 0) == 45))
}

// Compare needle bytes against haystack starting at pos.
func xarMatchAtLoop(hay string, pos int64, needle string, j int64, nlen int64) bool {
	if (j >= nlen) {
		return true
	} else if (alAt(hay, alWrap((pos + j))) == alAt(needle, j)) {
		return xarMatchAtLoop(hay, pos, needle, alWrap((j + 1)), nlen)
	} else {
		return nil
	}
}

// Return true if needle occurs anywhere inside haystack.
func xarStrContainsP(hay any, needle any) bool {
	return ((!(hay == nil)) && (!(needle == nil)) && (stringFind(hay, needle, 0) >= 0))
}

// Test list membership by structural equality.
func xarStrListContainsP[A any](xs []A, target A) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), target) {
		return true
	} else {
		return xarStrListContainsP(alTail(xs), target)
	}
}

// Format a nanosecond duration as milliseconds rounded to one decimal place.
func xarFormatMs(dtNs int64) string {
	safeDt := func() any { if (dtNs < 0) { return 0 }; return dtNs }()
	tenths := alDiv((safeDt + 50000), 100000)
	whole := alDiv(tenths, 10)
	frac := alMod(tenths, 10)
	return alCat(alStr(whole), ".", alStr(frac))
}

// Lowercase the first character of a parse-lisp error message for consistent formatting.
func xarLcFirst(msg any) any {
	if (stringp(msg) && (alLen(msg) > 0)) {
		return alCat(stringDowncase(alSub(msg, 0, 1)), alSub(msg, 1, alLen(msg)))
	} else {
		return msg
	}
}

// Split a path into non-empty segments without allocating for repeated slashes.
func xarSplitSlashesLoop(s string, start int64, n int64, acc XarStrList) XarStrList {
	if (start >= n) {
		return reverse(acc)
	} else {
		hit := bytesFindByte(s, start, 47)
		if (hit < 0) {
			return reverse(alCons(alSub(s, start, n), acc))
		} else if (hit == start) {
			return xarSplitSlashesLoop(s, alWrap((start + 1)), n, acc)
		} else {
			return xarSplitSlashesLoop(s, alWrap((hit + 1)), n, alCons(alSub(s, start, hit), acc))
		}
	}
}

// Split a POSIX path on '/' while omitting empty segments and preserving spaces inside segments.
func xarSplitSlashes(s any) any {
	if (s == nil) {
		return nil
	} else {
		return xarSplitSlashesLoop(s, 0, alLen(s), nil)
	}
}

// Check whether a segment list contains "." or ".." dot-traversal segments.
func xarHasDotSegP(segs any) any {
	if (segs == nil) {
		return nil
	} else if (alEqual(alHead(segs), ".") || alEqual(alHead(segs), "..")) {
		return true
	} else {
		return xarHasDotSegP(alTail(segs))
	}
}

// Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
// !caps: (!fs-ro !try)
func xarTryReadFile(path string) XarResult {
	r := xaTry(
		func() any {
			return readFile(path)
		},
	)
	if alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")) {
		return alCons(true, alVecGetOr(r, 1, ""))
	} else {
		ev := alVecGetOr(r, 1, "read error")
		return alCons(nil, alCat("cannot read ", path, ": ", func() any { if stringp(ev) { return ev }; return formatSexp(ev) }()))
	}
}

// Safely read a regular file via non-blocking mmap-file under xa-try, returning (t . bytes) or (nil . msg).
// !caps: (!fs-ro !try)
func xarTryMmapFile(path string) XarResult {
	r := xaTry(
		func() any {
			return mmapFile(path)
		},
	)
	if alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")) {
		return alCons(true, alVecGetOr(r, 1, ""))
	} else {
		ev := alVecGetOr(r, 1, "read error")
		return alCons(nil, alCat("cannot read ", path, ": ", func() any { if stringp(ev) { return ev }; return formatSexp(ev) }()))
	}
}

// Read /proc/self/environ once for zero-fork environment lookups, returning (t . buf) or nil.
// !caps: (!fs-ro !try)
func xarLoadProcEnv() any {
	r := xarTryReadFile("/proc/self/environ")
	if alTruthy(alHead(r)) {
		return r
	} else {
		return nil
	}
}

// Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
func xarProcEnvFindLoop(buf any, pos any, n any, name any, nlen any) any {
	if (pos >= n) {
		return nil
	} else {
		nul := bytesFindByte(buf, pos, 0)
		end := func() any { if (nul < 0) { return n }; return nul }()
		elen := alWrap((end - pos))
		if ((elen > nlen) &&
			(alAt(buf, alWrap((pos + nlen))) == 61) &&
			alTruthy(stringEqAt(buf, pos, name))) {
			return alCons(true, alSub(buf, alWrap((pos + alWrap((nlen + 1)))), end))
		} else {
			return xarProcEnvFindLoop(buf, alWrap((end + 1)), n, name, nlen)
		}
	}
}

// Look up an environment variable from cached /proc/self/environ bytes, falling back to /bin/sh if procfs is absent.
// !caps: !exec
func xarGetenv(procEnv any, name any) any {
	if (!(procEnv == nil)) {
		buf := alTail(procEnv)
		hit := xarProcEnvFindLoop(buf, 0, alLen(buf), name, alLen(name))
		if (hit == nil) {
			return nil
		} else {
			return alTail(hit)
		}
	} else {
		shCmd := "IFS=' \t\n'; set -f; unset -f '[' test printf 2>/dev/null; case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
		ex := sysExec(xarSafeShArgv(shCmd, []any{"_", name}), "")
		if (nth(0, ex) == 0) {
			return nth(1, ex)
		} else {
			return nil
		}
	}
}

// Split a single line on ASCII space/tab into non-empty tokens for /proc/self/status parsing.
func xarSplitWsLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return reverse(func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }())
	} else if ((alAt(s, i) == 32) || (alAt(s, i) == 9)) {
		return xarSplitWsLoop(
			s,
			alWrap((i + 1)),
			n,
			alWrap((i + 1)),
			func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }(),
		)
	} else {
		return xarSplitWsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Parse Uid: and CapEff: lines from /proc/self/status to identify euid and DAC-bypass capabilities.
func xarParseProcStatusLoop(buf any, pos any, n any, uidLine any, capLine any) any {
	if ((pos >= n) || ((!(uidLine == nil)) && (!(capLine == nil)))) {
		return alCons(uidLine, capLine)
	} else {
		nl := bytesFindByte(buf, pos, 10)
		end := func() any { if (nl < 0) { return n }; return nl }()
		llen := alWrap((end - pos))
		nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
		if ((uidLine == nil) && (llen >= 4) && alTruthy(stringEqAt(buf, pos, "Uid:"))) {
			return xarParseProcStatusLoop(buf, nxt, n, alSub(buf, alWrap((pos + 4)), end), capLine)
		} else if ((capLine == nil) && (llen >= 7) && alTruthy(stringEqAt(buf, pos, "CapEff:"))) {
			return xarParseProcStatusLoop(buf, nxt, n, uidLine, alSub(buf, alWrap((pos + 7)), end))
		} else {
			return xarParseProcStatusLoop(buf, nxt, n, uidLine, capLine)
		}
	}
}

// Read /proc/self/status once and return #(ok uid-str unpriv-p), where unpriv-p guarantees kernel DAC enforces 0700/0600 ownership.
// !caps: (!fs-ro !try)
func xarLoadProcStatus() any {
	r := xarTryReadFile("/proc/self/status")
	if (alHead(r) == nil) {
		return []any{nil, nil, nil}
	} else {
		buf := alTail(r)
		parsed := xarParseProcStatusLoop(buf, 0, alLen(buf), nil, nil)
		uidRaw := alHead(parsed)
		capRaw := alTail(parsed)
		if ((uidRaw == nil) || (capRaw == nil)) {
			return []any{nil, nil, nil}
		} else {
			utoks := xarSplitWsLoop(uidRaw, 0, alLen(uidRaw), 0, nil)
			capS := xarTrim(capRaw)
			if ((alLen(utoks) < 4) ||
				(!(alTruthy(xarUintStrP(nth(0, utoks))))) ||
				(!(alTruthy(xarUintStrP(nth(1, utoks))))) ||
				(!(alTruthy(xarUintStrP(nth(3, utoks))))) ||
				(!(alLen(capS) == 16)) ||
				(!(alTruthy(xarStrAllBytesLoop(capS, 0, 16, xarHexCharP))))) {
				return []any{nil, nil, nil}
			} else {
				ruid := nth(0, utoks)
				euid := nth(1, utoks)
				fsuid := nth(3, utoks)
				lastNib := xarHexVal(alAt(capS, 15))
				unpriv := (alEqual(ruid, euid) &&
					alEqual(euid, fsuid) &&
					(!(alEqual(euid, "0"))) &&
					(lastNib >= 0) &&
					((lastNib & 6) == 0))
				return []any{true, euid, unpriv}
			}
		}
	}
}

// Skip k single-space-delimited fields starting at pos within [pos, end), returning the start index of the next field or -1.
func xarSkipSpacesLoop(buf any, pos any, end any, k any) any {
	if (k <= 0) {
		return pos
	} else if (pos >= end) {
		return -1
	} else {
		sp := bytesFindByte(buf, pos, 32)
		if ((sp < 0) || (sp >= end)) {
			return -1
		} else {
			return xarSkipSpacesLoop(buf, alWrap((sp + 1)), end, alWrap((k - 1)))
		}
	}
}

// Parse a non-empty unsigned decimal integer in buf[pos..end) (at most 15 digits), returning nil on invalid bytes.
func xarParseUintSliceLoop(buf any, i any, end any, acc any) any {
	if (i >= end) {
		return acc
	} else {
		c := alAt(buf, i)
		if ((c >= 48) && (c <= 57)) {
			return xarParseUintSliceLoop(
				buf,
				alWrap((i + 1)),
				end,
				alWrap((alWrap((acc * 10)) + alWrap((c - 48)))),
			)
		} else {
			return nil
		}
	}
}

// Parse an unsigned fixnum decimal integer from buf[pos..end), or return nil if empty, too long, or non-numeric.
func xarParseUintSlice(buf any, pos any, end any) any {
	n := alWrap((end - pos))
	if ((n <= 0) || (n > 15)) {
		return nil
	} else {
		return xarParseUintSliceLoop(buf, pos, end, 0)
	}
}

// Test in-place (zero allocations) whether buf[mp-s..mp-e) is a path-boundary prefix of canonical path p.
func xarMountPrefixAtP(buf any, mpS any, mpE any, p any, plen any) any {
	mlen := alWrap((mpE - mpS))
	if (mlen <= 0) {
		return nil
	} else if ((mlen == 1) && (alAt(buf, mpS) == 47)) {
		return xarAbsPathP(p)
	} else if (mlen > plen) {
		return nil
	} else if (mlen == plen) {
		return xarMatchAtLoop(buf, mpS, p, 0, mlen)
	} else {
		return alAnd((alAt(p, mlen) == 47), func() any { return xarMatchAtLoop(buf, mpS, p, 0, mlen) })
	}
}

// Locate the first matching mountinfo separator without accepting any hit past this line.
// Extract (fstype . super-options) from the same line, or return nil if malformed.
func xarMountinfoTailInLine(buf string, pos int64, end int64) any {
	dash := stringFind(buf, " - ", pos)
	if ((dash < 0) || (dash > alWrap((end - 3)))) {
		return nil
	} else {
		ftS := alWrap((dash + 3))
		sp1 := bytesFindByte(buf, ftS, 32)
		ftE := func() any { if ((sp1 < 0) || (sp1 > end)) { return end }; return sp1 }()
		if (ftE <= ftS) {
			return nil
		} else {
			ft := alSub(buf, ftS, ftE)
			srcS := func() any { if (ftE < end) { return alWrap((ftE + 1)) }; return end }()
			sp2 := func() any { if (srcS < end) { return bytesFindByte(buf, srcS, 32) }; return -1 }()
			sbS := func() any { if ((sp2 >= 0) && (sp2 < end)) { return alWrap((sp2 + 1)) }; return end }()
			sbOpts := func() any { if (sbS < end) { return alSub(buf, sbS, end) }; return "" }()
			return alCons(ft, sbOpts)
		}
	}
}

// Collect all /proc/self/mountinfo entries whose mount point is a path-boundary prefix of p, allocating only for matching lines.
// Returns (t . entries) where each entry is #(mid pid mlen opts fstype sb-opts), or (nil . nil) on malformed matching lines.
func xarMountCollectLoop(buf any, pos any, n any, p any, plen any, acc any) any {
	if (pos >= n) {
		return alCons(true, reverse(acc))
	} else {
		nl := bytesFindByte(buf, pos, 10)
		end := func() any { if (nl < 0) { return n }; return nl }()
		nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
		mpS := xarSkipSpacesLoop(buf, pos, end, 4)
		if (mpS < 0) {
			return xarMountCollectLoop(buf, nxt, n, p, plen, acc)
		} else {
			mpE := bytesFindByte(buf, mpS, 32)
			if ((mpE < 0) || (mpE >= end)) {
				return xarMountCollectLoop(buf, nxt, n, p, plen, acc)
			} else if (!(alTruthy(xarMountPrefixAtP(buf, mpS, mpE, p, plen)))) {
				return xarMountCollectLoop(buf, nxt, n, p, plen, acc)
			} else {
				sp0 := bytesFindByte(buf, pos, 32)
				sp1 := func() any { if ((sp0 >= 0) && (sp0 < end)) { return bytesFindByte(buf, alWrap((sp0 + 1)), 32) }; return -1 }()
				mid := func() any { if ((sp0 >= 0) && (sp0 < end)) { return xarParseUintSlice(buf, pos, sp0) }; return nil }()
				pid := func() any { if ((sp1 >= 0) && (sp1 < end)) { return xarParseUintSlice(buf, alWrap((sp0 + 1)), sp1) }; return nil }()
				bs := bytesFindByte(buf, mpS, 92)
				hasBs := ((bs >= 0) && (bs < mpE))
				optS := alWrap((mpE + 1))
				optE0 := bytesFindByte(buf, optS, 32)
				optE := func() any { if ((optE0 < 0) || (optE0 > end)) { return end }; return optE0 }()
				tail := xarMountinfoTailInLine(buf, optE, end)
				if ((mid == nil) || (pid == nil) || (tail == nil) || alTruthy(hasBs)) {
					return alCons(nil, nil)
				} else {
					return xarMountCollectLoop(
						buf,
						nxt,
						n,
						p,
						plen,
						alCons([]any{mid, pid, alWrap((mpE - mpS)), alSub(buf, optS, optE), alHead(tail), alTail(tail)}, acc),
					)
				}
			}
		}
	}
}

// Test whether any collected mount entry has mount ID equal to target-mid.
func xarMountHasMidP(cands any, targetMid any) any {
	if (cands == nil) {
		return nil
	} else if (alAt(alHead(cands), 0) == targetMid) {
		return true
	} else {
		return xarMountHasMidP(alTail(cands), targetMid)
	}
}

// Find the unique root mount entry (mount point "/" with self-parent or parent outside cands), returning nil if absent or ambiguous.
func xarMountFindRootLoop(xs any, cands any, root any) any {
	if (xs == nil) {
		return root
	} else {
		m := alHead(xs)
		mid := alAt(m, 0)
		pid := alAt(m, 1)
		mlen := alAt(m, 2)
		if ((mlen == 1) && ((pid == mid) || (!(alTruthy(xarMountHasMidP(cands, pid)))))) {
			if (!(root == nil)) {
				return nil
			} else {
				return xarMountFindRootLoop(alTail(xs), cands, m)
			}
		} else {
			return xarMountFindRootLoop(alTail(xs), cands, root)
		}
	}
}

// Find a unique stacked over-mount child mounted at the exact same mount point as cur (follow_mount step).
func xarMountFindSameChildLoop(xs any, curMid any, curMlen any, hit any) any {
	if (xs == nil) {
		if (hit == nil) {
			return alCons(alSym("none"), nil)
		} else {
			return alCons(alSym("ok"), hit)
		}
	} else {
		m := alHead(xs)
		if ((alAt(m, 1) == curMid) && (alAt(m, 2) == curMlen) && (!(alAt(m, 0) == curMid))) {
			if (!(hit == nil)) {
				return alCons(alSym("ambig"), nil)
			} else {
				return xarMountFindSameChildLoop(alTail(xs), curMid, curMlen, m)
			}
		} else {
			return xarMountFindSameChildLoop(alTail(xs), curMid, curMlen, hit)
		}
	}
}

// Find the unique direct child of cur at the shallowest strictly deeper prefix of p (matching Linux VFS left-to-right lookup).
func xarMountFindShallowChildLoop(xs any, curMid any, curMlen any, best any, bestMlen any, ambig any) any {
	if (xs == nil) {
		if alTruthy(ambig) {
			return alCons(alSym("ambig"), nil)
		} else if (best == nil) {
			return alCons(alSym("none"), nil)
		} else {
			return alCons(alSym("ok"), best)
		}
	} else {
		m := alHead(xs)
		mlen := alAt(m, 2)
		if ((alAt(m, 1) == curMid) && (mlen > curMlen)) {
			if (mlen < bestMlen) {
				return xarMountFindShallowChildLoop(alTail(xs), curMid, curMlen, m, mlen, nil)
			} else if (mlen == bestMlen) {
				return xarMountFindShallowChildLoop(alTail(xs), curMid, curMlen, best, bestMlen, true)
			} else {
				return xarMountFindShallowChildLoop(alTail(xs), curMid, curMlen, best, bestMlen, ambig)
			}
		} else {
			return xarMountFindShallowChildLoop(alTail(xs), curMid, curMlen, best, bestMlen, ambig)
		}
	}
}

// Walk the Linux VFS mount tree from root to the active mount covering p, failing closed on ambiguity or cycles.
func xarMountWalkLoop(cur any, cands any, steps any) any {
	if (steps > 256) {
		return nil
	} else {
		same := xarMountFindSameChildLoop(cands, alAt(cur, 0), alAt(cur, 2), nil)
		if alEq(alHead(same), alSym("ambig")) {
			return nil
		} else if alEq(alHead(same), alSym("ok")) {
			return xarMountWalkLoop(alTail(same), cands, alWrap((steps + 1)))
		} else {
			nxt := xarMountFindShallowChildLoop(cands, alAt(cur, 0), alAt(cur, 2), nil, 2147483647, nil)
			if alEq(alHead(nxt), alSym("ambig")) {
				return nil
			} else if alEq(alHead(nxt), alSym("none")) {
				return cur
			} else {
				return xarMountWalkLoop(alTail(nxt), cands, alWrap((steps + 1)))
			}
		}
	}
}

// Resolve the active mountinfo entry #(mid pid mlen opts fstype sb-opts) covering canon-path respecting over-mounts, or nil on error.
func xarMountResolve(mntBuf any, canonPath any) any {
	if ((mntBuf == nil) ||
		(!alTruthy(xarAbsPathP(canonPath))) ||
		alTruthy(xarHasBadCtrlP(canonPath)) ||
		alTruthy(xarStrContainsP(canonPath, " ")) ||
		alTruthy(xarStrContainsP(canonPath, "\\"))) {
		return nil
	} else {
		col := xarMountCollectLoop(mntBuf, 0, alLen(mntBuf), canonPath, alLen(canonPath), nil)
		if (alHead(col) == nil) {
			return nil
		} else {
			cands := alTail(col)
			root := xarMountFindRootLoop(cands, cands, nil)
			if (root == nil) {
				return nil
			} else {
				return xarMountWalkLoop(root, cands, 0)
			}
		}
	}
}

// Read /proc/self/mountinfo raw bytes once with zero forks for fast on-demand mount lookups.
// !caps: (!fs-ro !try)
func xarLoadMountinfo() any {
	r := xarTryReadFile("/proc/self/mountinfo")
	if alTruthy(alHead(r)) {
		return alTail(r)
	} else {
		return nil
	}
}

// Check whether a comma-separated mount option string contains an exact option token (e.g. "noexec").
func xarMountHasOptLoop(opts any, pos any, n any, target any, tlen any) any {
	if (pos >= n) {
		return nil
	} else {
		comma := bytesFindByte(opts, pos, 44)
		end := func() any { if (comma < 0) { return n }; return comma }()
		olen := alWrap((end - pos))
		nxt := func() any { if (comma < 0) { return n }; return alWrap((comma + 1)) }()
		if ((olen == tlen) && alTruthy(xarMatchAtLoop(opts, pos, target, 0, tlen))) {
			return true
		} else {
			return xarMountHasOptLoop(opts, nxt, n, target, tlen)
		}
	}
}

// Identify standard local Linux filesystems where kernel POSIX DAC strictly enforces mode 0700/0600 ownership.
func xarPosixDacFstypeP(ft any) any {
	return (alEqual(ft, "ext4") ||
		alEqual(ft, "btrfs") ||
		alEqual(ft, "xfs") ||
		alEqual(ft, "tmpfs") ||
		alEqual(ft, "ext3") ||
		alEqual(ft, "ext2") ||
		alEqual(ft, "ramfs") ||
		alEqual(ft, "zfs") ||
		alEqual(ft, "f2fs") ||
		alEqual(ft, "jfs") ||
		alEqual(ft, "bcachefs") ||
		alEqual(ft, "reiserfs") ||
		alEqual(ft, "overlay"))
}

// Return true only when mountinfo confirms path's active mount resides on a strict POSIX-DAC local filesystem.
func xarPosixDacMountP(mntBuf any, canonPath any) any {
	hit := xarMountResolve(mntBuf, canonPath)
	if (hit == nil) {
		return nil
	} else {
		return xarPosixDacFstypeP(alAt(hit, 4))
	}
}

// Return true only when mountinfo confirms path's active mount does not carry the noexec option.
func xarMountExecOkP(mntBuf any, canonPath any) any {
	hit := xarMountResolve(mntBuf, canonPath)
	if (hit == nil) {
		return nil
	} else {
		opts := alAt(hit, 3)
		sbOpts := alAt(hit, 5)
		return ((!(alTruthy(xarMountHasOptLoop(opts, 0, alLen(opts), "noexec", 6)))) &&
			(!(alTruthy(xarMountHasOptLoop(sbOpts, 0, alLen(sbOpts), "noexec", 6)))))
	}
}

// Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG).
func xarRegStatP(st any) any {
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && ((nth(2, st) & 61440) == 32768))
}

// Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR).
func xarDirStatP(st any) any {
	return ((!(st == nil)) && (!(nth(3, st) == nil)) && ((nth(2, st) & 61440) == 16384))
}

// Check whether a sys-lstat tuple represents a symbolic link (S_IFLNK).
func xarSymlinkStatP(st any) any {
	return ((!(st == nil)) && ((nth(2, st) & 61440) == 40960))
}

// Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so runner checks print clean diagnostics.
// !caps: (!fs-ro !try)
func xarTryStat(path string) any {
	r := xaTry(
		func() any {
			return sysStat(path)
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed.
// !caps: (!fs-ro !try)
func xarTryLstat(path string) any {
	r := xaTry(
		func() any {
			return sysLstat(path)
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Check via sys-stat that a path exists and is a regular file (S_IFREG).
// !caps: (!fs-ro !try)
func xarRegularFileP(path string) bool {
	return xarRegStatP(xarTryStat(path))
}

// Check via sys-stat that a path exists and is a directory.
// !caps: (!fs-ro !try)
func xarDirP(path string) bool {
	return xarDirStatP(xarTryStat(path))
}

// Check via sys-stat that a non-directory path has at least one execute permission bit.
// !caps: (!fs-ro !try)
func xarExecutableP(path string) bool {
	st := xarTryStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Verify via sanitized shell test -x that the current user actually has execute permission on path.
// !caps: !exec
func xarExecOkSlowP(path string) bool {
	return (nth(
		0,
		sysExec(
			xarSafeShArgv(
				"IFS=' \t\n'; set -f; unset -f '[' test 2>/dev/null; [ -x \"$1\" ]",
				[]any{"_", path},
			),
			"",
		),
	) == 0)
}

// Check that path is an executable regular file, avoiding a fork when all exec bits (0111) are set on an exec-capable mount.
// !caps: (!fs-ro !exec !try)
func xarExecOkP(path string, mnts any) bool {
	st := xarTryStat(path)
	if (!alTruthy(xarRegStatP(st))) {
		return nil
	} else if ((nth(2, st) & 73) == 0) {
		return nil
	} else if ((nth(2, st) & 73) == 73) {
		rp := xarRealpath(path)
		if ((!(rp == nil)) && alTruthy(xarMountExecOkP(mnts, rp))) {
			return true
		} else {
			return xarExecOkSlowP(path)
		}
	} else {
		return xarExecOkSlowP(path)
	}
}

// Read physical current working directory via sys-getcwd under xa-try, returning nil on error.
// !caps: (!fs-ro !try)
func xarTryGetcwd() any {
	r := xaTry(
		func() any {
			return sysGetcwd()
		},
	)
	if (alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")) &&
		alTruthy(xarAbsPathP(alVecGetOr(r, 1, nil)))) {
		return alVecGetOr(r, 1, nil)
	} else {
		return nil
	}
}

// Iteratively resolve path segments from root '/', enforcing intermediate directory existence, trailing-slash directory semantics, and following symlinks up to 40 hops.
// !caps: (!fs-ro !try)
func xarRealpathLoop(cur string, segs XarStrList, hops int64, wantDir bool) any {
	if (hops > 40) {
		return nil
	} else if (segs == nil) {
		if (alTruthy(wantDir) && (!alTruthy(xarDirStatP(xarTryLstat(cur))))) {
			return nil
		} else {
			return cur
		}
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xarRealpathLoop(cur, rem, hops, wantDir)
		} else if alEqual(seg, "..") {
			if (!alTruthy(xarDirStatP(xarTryLstat(cur)))) {
				return nil
			} else {
				return xarRealpathLoop(xarDirname(cur), rem, hops, wantDir)
			}
		} else {
			next := xarPathJoin(cur, seg)
			st := xarTryLstat(next)
			if alTruthy(xarSymlinkStatP(st)) {
				tgt := sysReadlink(next)
				if ((tgt == nil) || (alLen(tgt) == 0) || alTruthy(xarHasBadCtrlP(tgt))) {
					return nil
				} else {
					ttrail := ((alLen(tgt) > 1) && (alAt(tgt, alWrap((alLen(tgt) - 1))) == 47))
					nwant := func() any { if (rem == nil) { return alOr(wantDir, func() any { return ttrail }) }; return wantDir }()
					tsegs := xarSplitSlashes(tgt)
					if alTruthy(xarAbsPathP(tgt)) {
						return xarRealpathLoop("/", append(tsegs, rem), alWrap((hops + 1)), nwant)
					} else {
						return xarRealpathLoop(cur, append(tsegs, rem), alWrap((hops + 1)), nwant)
					}
				}
			} else if (rem == nil) {
				if (alTruthy(wantDir) && (!alTruthy(xarDirStatP(st)))) {
					return nil
				} else {
					return next
				}
			} else if alTruthy(xarDirStatP(st)) {
				return xarRealpathLoop(next, rem, hops, wantDir)
			} else {
				return nil
			}
		}
	}
}

// Resolve canonical absolute path with zero subprocess forks using sys-getcwd, sys-lstat, and sys-readlink.
// !caps: (!fs-ro !try)
func xarRealpath(path any) any {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xarHasBadCtrlP(path))) {
		return nil
	} else {
		wantDir := ((alLen(path) > 1) && (alAt(path, alWrap((alLen(path) - 1))) == 47))
		if alTruthy(xarAbsPathP(path)) {
			return xarRealpathLoop("/", xarSplitSlashes(path), 0, wantDir)
		} else {
			cwd := xarTryGetcwd()
			if (cwd == nil) {
				return nil
			} else {
				return xarRealpathLoop("/", xarSplitSlashes(xarPathJoin(cwd, path)), 0, wantDir)
			}
		}
	}
}

// Return POSIX logical CWD ($PWD when valid existing directory resolving to physical CWD, else sys-getcwd) with zero forks.
// !caps: (!fs-ro !exec !try)
func xarLogicalCwd(procEnv any) any {
	phys := xarTryGetcwd()
	if (phys == nil) {
		return nil
	} else {
		pwdRaw := xarGetenv(procEnv, "PWD")
		if ((!(pwdRaw == nil)) && alTruthy(xarAbsPathP(pwdRaw)) && (!alTruthy(xarHasBadCtrlP(pwdRaw)))) {
			pwdClean := xarStripTrailingSlashes(pwdRaw, alLen(pwdRaw))
			if ((!alTruthy(xarHasDotSegP(xarSplitSlashes(pwdClean)))) &&
				alTruthy(xarDirP(pwdClean)) &&
				alEqual(xarRealpath(pwdClean), phys)) {
				return pwdClean
			} else {
				return phys
			}
		} else {
			return phys
		}
	}
}

// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// !caps: (!fs-ro !try)
func xarWalkAbsSymlinkStack(segs XarStrList, stk XarStrList) any {
	if (segs == nil) {
		return nil
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xarWalkAbsSymlinkStack(rem, stk)
		} else if alEqual(seg, "..") {
			return xarWalkAbsSymlinkStack(rem, func() any { if (stk == nil) { return nil }; return alTail(stk) }())
		} else {
			next := func() any { if (stk == nil) { return alCat("/", seg) }; return alCat(alHead(stk), "/", seg) }()
			st := xarTryLstat(next)
			if alTruthy(xarSymlinkStatP(st)) {
				os := func() any { if (stk == nil) { return xarAppleOsSymlinkTarget(next) }; return nil }()
				if (os == nil) {
					return next
				} else {
					return xarWalkAbsSymlinkStack(rem, []any{os, "/private"})
				}
			} else {
				return xarWalkAbsSymlinkStack(rem, alCons(next, stk))
			}
		}
	}
}

// Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
// !caps: (!fs-ro !try)
func xarWalkRelSymlinkStack(segs XarStrList, stk any) any {
	if (segs == nil) {
		return nil
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xarWalkRelSymlinkStack(rem, stk)
		} else if alEqual(seg, "..") {
			if ((!(stk == nil)) && (!(alEqual(alHead(alHead(stk)), "..")))) {
				return xarWalkRelSymlinkStack(rem, alTail(stk))
			} else {
				next := func() any { if (stk == nil) { return ".." }; return alCat(alTail(alHead(stk)), "/..") }()
				return xarWalkRelSymlinkStack(rem, alCons(alCons("..", next), stk))
			}
		} else {
			next := func() any { if (stk == nil) { return seg }; return alCat(alTail(alHead(stk)), "/", seg) }()
			st := xarTryLstat(next)
			if alTruthy(xarSymlinkStatP(st)) {
				return next
			} else {
				return xarWalkRelSymlinkStack(rem, alCons(alCons(seg, next), stk))
			}
		}
	}
}

// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
// !caps: (!fs-ro !try)
func xarCheckAbsSymlinkHit(absPath string) any {
	return xarWalkAbsSymlinkStack(xarSplitSlashes(absPath), nil)
}

// Check every incrementally-pushed prefix of a relative path without prepending $PWD.
// !caps: (!fs-ro !try)
func xarCheckRelSymlinkHit(relPath string) any {
	return xarWalkRelSymlinkStack(xarSplitSlashes(relPath), nil)
}

// Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
// !caps: (!fs-ro !try)
func xarModPathSymlinkHit(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return nil
	} else if alTruthy(xarHasBadCtrlP(path)) {
		return path
	} else {
		clean := xarStripTrailingSlashes(path, alLen(path))
		if alTruthy(xarAbsPathP(clean)) {
			return xarCheckAbsSymlinkHit(clean)
		} else {
			return xarCheckRelSymlinkHit(clean)
		}
	}
}

// Walk every prefix component of a writable cache path (expanding logical $PWD for relative paths) via sys-lstat and return the first symlink found.
// !caps: (!fs-ro !exec !try)
func xarPathSymlinkHit(path any, procEnv any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return nil
	} else if alTruthy(xarHasBadCtrlP(path)) {
		return path
	} else {
		clean := xarStripTrailingSlashes(path, alLen(path))
		if alTruthy(xarAbsPathP(clean)) {
			return xarCheckAbsSymlinkHit(clean)
		} else {
			lcwd := xarLogicalCwd(procEnv)
			if (lcwd == nil) {
				return path
			} else {
				return xarCheckAbsSymlinkHit(xarPathJoin(lcwd, clean))
			}
		}
	}
}

// Return the canonical absolute path of the running executable via sys-readlink on /proc/self/exe; without /proc
// (macOS) fall back to argv0 when absolute or containing '/' (`build/alien-run`, canonicalized against the CWD).
// !caps: (!fs-ro !try)
func xarRealSelfExe(argv0 string) string {
	lnk := sysReadlink("/proc/self/exe")
	if ((!(lnk == nil)) && (alLen(lnk) > 1) && alTruthy(xarAbsPathP(lnk))) {
		return lnk
	} else if alTruthy(xarAbsPathP(argv0)) {
		rp := xarRealpath(argv0)
		if (!(rp == nil)) {
			return rp
		} else {
			return argv0
		}
	} else if ((alLen(argv0) > 0) && (stringFind(argv0, "/", 0) >= 0)) {
		rp := xarRealpath(argv0)
		if (stringp(rp) && alTruthy(xarAbsPathP(rp))) {
			return rp
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
// every macOS install ships is a regular file, so every Linux code path stays unchanged.
// !caps: (!fs-ro !try)
func xarHostIsMacosP() bool {
	return ((xarTryLstat("/proc/self") == nil) &&
		alTruthy(xarRegularFileP("/System/Library/CoreServices/SystemVersion.plist")))
}

// Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
// on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
// !caps: (!fs-ro !try)
func xarAppleOsSymlinkTarget(p string) any {
	if ((alEqual(p, "/tmp") || alEqual(p, "/var")) && alTruthy(xarHostIsMacosP())) {
		r := xaTry(
			func() any {
				return sysReadlink(p)
			},
		)
		tg := func() any { if alEq(alAt(r, 0), alSym("ok")) { return alAt(r, 1) }; return nil }()
		phys := alCat("/private", p)
		if (stringp(tg) &&
			(alEqual(tg, alCat("private", p)) || alEqual(tg, phys)) &&
			(!alTruthy(xarSymlinkStatP(xarTryLstat("/private")))) &&
			(!alTruthy(xarSymlinkStatP(xarTryLstat(phys)))) &&
			alTruthy(xarDirP(phys))) {
			return phys
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
// runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %i %Y %Z %s %f %A), `cm_d` applies a directory mode
// clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
// mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
func xarShPortableFns() string {
	return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %i*) _so=\"$_so%i\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
}

// Return the canonical directory containing the running executable, or "" when unknown.
// !caps: (!fs-ro !try)
func xarRealSelfDir(argv0 string) string {
	exe := xarRealSelfExe(argv0)
	if alTruthy(xarAbsPathP(exe)) {
		return xarDirname(exe)
	} else {
		return ""
	}
}

// POSIX shell trust predicates for PATH tool discovery (matching tools/xa_cli.aln plus non-UPG group-write and
// intermediate symlink-hop checks): unsets shadow functions incl. '['/true, skips empty/relative/dot PATH entries,
// verifies owner under $HOME, and rejects world/untrusted-group writable hits, intermediate symlink dirs, and ancestors.
func xarShTrustFns() string {
	return "IFS=' \t\n'; set -f; unset -f '[' test true ls id getent readlink printf 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_uw() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; under_home() { case \"${HOME-}\" in /*) ;; *) return 1;; esac; h=\"${HOME-}\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || :); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || :); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chain_ok() { _p=\"$1\"; _hops=0; while :; do case \"$_p\" in /*) ;; *) return 1;; esac; _cur=\"/\"; _rem=\"${_p#/}\"; while [ -n \"$_rem\" ]; do _seg=\"${_rem%%/*}\"; if [ \"$_seg\" = \"$_rem\" ]; then _rem=\"\"; else _rem=\"${_rem#*/}\"; fi; anc_ok \"$_cur\" || return 1; case \"$_seg\" in ''|.) continue;; ..) if [ \"$_cur\" != \"/\" ]; then _cur=\"${_cur%/*}\"; [ -n \"$_cur\" ] || _cur=\"/\"; fi; continue;; esac; if [ \"$_cur\" = \"/\" ]; then _nxt=\"/$_seg\"; else _nxt=\"$_cur/$_seg\"; fi; if [ -L \"$_nxt\" ]; then no_uw \"$_cur\" || return 1; if under_home \"$_cur\"; then chk \"$_cur\" || return 1; fi; _hops=$((_hops + 1)); [ \"$_hops\" -le 40 ] || return 1; _tgt=$(PATH=/usr/bin:/bin readlink -- \"$_nxt\" 2>/dev/null) || return 1; [ -n \"$_tgt\" ] || return 1; case \"$_tgt\" in /*) _p=\"$_tgt\";; *) if [ \"$_cur\" = \"/\" ]; then _p=\"/$_tgt\"; else _p=\"$_cur/$_tgt\"; fi;; esac; if [ -n \"$_rem\" ]; then _p=\"$_p/$_rem\"; fi; continue 2; fi; _cur=\"$_nxt\"; done; return 0; done; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; chain_ok \"$1\" || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_uw \"$hd\" && no_uw \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_uw \"$rhd\" && no_uw \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _nl='\n'; _ifs=\"$IFS\"; IFS=:; set -f; for _d in ${PATH-}; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d\" in *\"$_nl\"*) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; while [ \"${#_d}\" -gt 1 ]; do case \"$_d\" in */) _d=\"${_d%/}\";; *) break;; esac; done; if [ \"$_d\" = / ]; then _p=\"/$1\"; else _p=\"$_d/$1\"; fi; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )"
}

// Resolve a bare binary name on trusted absolute PATH entries, skipping empty/relative/dot entries and verifying owner/permissions.
// !caps: (!fs-ro !exec !try)
func xarWhich(name string) any {
	if ((alLen(name) == 0) ||
		alEqual(name, ".") ||
		alEqual(name, "..") ||
		(bytesFindByte(name, 0, 47) >= 0) ||
		alTruthy(xarHasBadCtrlP(name))) {
		return nil
	} else {
		ex := sysExec(
			[]any{
				"/usr/bin/env",
				"-u",
				"SHELLOPTS",
				"-u",
				"BASHOPTS",
				"/bin/sh",
				"-c",
				alCat(xarShTrustFns(), "; case \"$1\" in ''|.|..|*/*) exit 1;; esac; path_hit \"$1\""),
				"_",
				name,
			},
			"",
		)
		rc := nth(0, ex)
		out := xarStripOneNl(nth(1, ex))
		if ((rc == 0) &&
			alTruthy(xarAbsPathP(out)) &&
			(!alTruthy(xarHasBadCtrlP(out))) &&
			alTruthy(xarRegularFileP(out)) &&
			alTruthy(xarExecutableP(out))) {
			return out
		} else {
			return nil
		}
	}
}

// Join candidate binary names onto an absolute directory path for sibling probing.
func xarJoinAbsAll(dir string, names XarStrList, acc XarStrList) XarStrList {
	if (names == nil) {
		return reverse(acc)
	} else {
		p := func() any { if alTruthy(xarAbsPathP(dir)) { return xarPathJoin(dir, alHead(names)) }; return "" }()
		return xarJoinAbsAll(dir, alTail(names), alCons(p, acc))
	}
}

// Return true when `p` is an absolute path without `/.`, `/..`, or `//` components (already canonical if symlink-free).
// local
func xarAbsCleanP(p string) bool {
	return (alTruthy(xarAbsPathP(p)) &&
		(stringFind(p, "//", 0) < 0) &&
		(stringFind(p, "/./", 0) < 0) &&
		(stringFind(p, "/../", 0) < 0) &&
		(!((alLen(p) >= 2) && alEqual(alSub(p, alWrap((alLen(p) - 2)), alLen(p)), "/."))) &&
		(!((alLen(p) >= 3) && alEqual(alSub(p, alWrap((alLen(p) - 3)), alLen(p)), "/.."))))
}

// Return the first regular, executable path from a candidate list, skipping `xar-realpath` when already canonical under `self-dir`.
// !caps: (!fs-ro !exec !try)
func xarProbeExec(paths XarStrList, mnts any) any {
	if (paths == nil) {
		return nil
	} else {
		p := alHead(paths)
		if ((!(p == nil)) && (alLen(p) > 0) && alTruthy(xarExecOkP(p, mnts))) {
			if (alTruthy(xarAbsCleanP(p)) && alTruthy(xarRegStatP(xarTryLstat(p)))) {
				return p
			} else {
				rp := xarRealpath(p)
				if (!(rp == nil)) {
					return rp
				} else {
					return p
				}
			}
		} else {
			return xarProbeExec(alTail(paths), mnts)
		}
	}
}

// Search candidate binary names on trusted PATH and return the first hit.
// !caps: (!fs-ro !exec !try)
func xarWhichFirst(names XarStrList) any {
	if (names == nil) {
		return nil
	} else {
		hit := xarWhich(alHead(names))
		if (!(hit == nil)) {
			return hit
		} else {
			return xarWhichFirst(alTail(names))
		}
	}
}

// Resolve an explicit or auto-discovered helper binary (sibling of self or trusted PATH; never untrusted CWD).
// !caps: (!fs-ro !exec !try)
func xarResolveTool(explicit any, selfDir string, names XarStrList, label string, flag string, mnts any) XarResult {
	if (!(explicit == nil)) {
		if ((alLen(explicit) == 0) || alTruthy(xarHasBadCtrlP(explicit))) {
			return alCons(nil, alCat(label, " binary path is invalid"))
		} else {
			ep := xarExplicitPath(explicit)
			if (!alTruthy(xarRegularFileP(ep))) {
				return alCons(nil, alCat(label, " binary not found: ", explicit))
			} else if (!(alTruthy(xarExecOkP(ep, mnts)))) {
				return alCons(nil, alCat(label, " binary is not executable: ", explicit))
			} else {
				rp := xarRealpath(ep)
				return alCons(true, func() any { if (!(rp == nil)) { return rp }; return ep }())
			}
		}
	} else {
		sib := xarProbeExec(xarJoinAbsAll(selfDir, names, nil), mnts)
		if (!(sib == nil)) {
			return alCons(true, sib)
		} else {
			wh := xarWhichFirst(names)
			if (!(wh == nil)) {
				return alCons(true, wh)
			} else {
				return alCons(nil, alCat("no native ", alListHeadOr(names, label), " found (pass ", flag, " <path> or run 'make all')"))
			}
		}
	}
}

// Detect the Alien repository root strictly from the runner's or CLI's own build/ parent directory (never untrusted CWD).
// !caps: (!fs-ro !try)
func xarDetectRepoRoot(selfDir string, cliPath string) any {
	selfParent := func() any { if (alTruthy(xarAbsPathP(selfDir)) && alEqual(xarBasename(selfDir), "build")) { return xarDirname(selfDir) }; return nil }()
	cliDir := func() any { if alTruthy(xarAbsPathP(cliPath)) { return xarDirname(cliPath) }; return "" }()
	cliParent := func() any { if (alTruthy(xarAbsPathP(cliDir)) && alEqual(xarBasename(cliDir), "build")) { return xarDirname(cliDir) }; return nil }()
	if ((!(selfParent == nil)) && alTruthy(xarDirP(selfParent))) {
		return selfParent
	} else if ((!(cliParent == nil)) && alTruthy(xarDirP(cliParent))) {
		return cliParent
	} else {
		return nil
	}
}

// Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
// !caps: (!fs-ro !try)
func xarResolveLibDir(explicit any, repoRoot any) XarResult {
	if (!(explicit == nil)) {
		if ((alLen(explicit) == 0) || alTruthy(xarHasBadCtrlP(explicit))) {
			return alCons(nil, alCat("--lib-dir is invalid: ", explicit))
		} else {
			shit := xarModPathSymlinkHit(explicit)
			if (!(shit == nil)) {
				return alCons(nil, alCat("Security error: refusing symlinked --lib-dir path: ", shit))
			} else if (!alTruthy(xarDirP(explicit))) {
				return alCons(nil, alCat("--lib-dir is not an existing directory: ", explicit))
			} else {
				return alCons(true, explicit)
			}
		}
	} else if (repoRoot == nil) {
		return alCons(true, nil)
	} else {
		cand := xarPathJoin(repoRoot, "lib")
		if (alTruthy(xarDirP(cand)) && (xarModPathSymlinkHit(cand) == nil)) {
			return alCons(true, cand)
		} else {
			return alCons(true, nil)
		}
	}
}

// Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
// !caps: !exec
func xarMktempDir(pfx string) XarResult {
	ex := sysExec(
		xarSafeShArgv(
			"IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"",
			[]any{"_", pfx},
		),
		"",
	)
	rc := nth(0, ex)
	out := nth(1, ex)
	if ((rc == 0) && (alLen(out) > 0) && (!alTruthy(xarHasBadCtrlP(out)))) {
		return alCons(true, out)
	} else {
		return alCons(nil, "failed to create private temporary directory")
	}
}

// Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
// !caps: !exec
func xarMktempDirIn(parent string, pfx string) XarResult {
	ex := sysExec(
		xarSafeShArgv(
			"IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"",
			[]any{"_", parent, pfx},
		),
		"",
	)
	rc := nth(0, ex)
	out := nth(1, ex)
	if ((rc == 0) && (alLen(out) > 0) && (!alTruthy(xarHasBadCtrlP(out)))) {
		return alCons(true, out)
	} else {
		return alCons(nil, "failed to create staging directory in cache")
	}
}

// Recursively delete a temporary directory created by alien-run.
// !caps: !exec
func xarRmTempDir(dir any) any {
	if ((!(dir == nil)) && (alLen(dir) > 0)) {
		_ = sysExec([]any{"rm", "-rf", "--", dir}, "")
		return nil
	} else {
		return nil
	}
}

// Decode an ASCII hexadecimal byte ('0'-'9', 'a'-'f', 'A'-'F') into 0..15, or -1 if invalid.
func xarHexValCi(c int64) int64 {
	if ((c >= 48) && (c <= 57)) {
		return alWrap((c - 48))
	} else if ((c >= 97) && (c <= 102)) {
		return alWrap((c - 87))
	} else if ((c >= 65) && (c <= 70)) {
		return alWrap((c - 55))
	} else {
		return -1
	}
}

// Tail-recursively parse a non-empty hexadecimal unsigned integer string (at most 14 digits), returning nil on invalid bytes.
func xarParseHexUintLoop(s string, i int64, n int64, acc int64) any {
	if (i >= n) {
		return acc
	} else {
		v := xarHexValCi(alAt(s, i))
		if (v < 0) {
			return nil
		} else {
			return xarParseHexUintLoop(s, alWrap((i + 1)), n, alWrap((alWrap(alShl(acc, 4)) + v)))
		}
	}
}

// Parse a non-empty ASCII hexadecimal unsigned integer (e.g. stat %f mode), returning nil on malformed input.
func xarParseHexUint(s any) any {
	n := func() any { if stringp(s) { return alLen(s) }; return 0 }()
	if ((n == 0) || (n > 14)) {
		return nil
	} else {
		return xarParseHexUintLoop(s, 0, n, 0)
	}
}

// Split on a single byte, preserving empty fields (or omitting the last empty field for lines).
func xarSplitByteLoop(s string, start int64, n int64, sep int64, omitFinalEmpty bool, acc XarStrList) XarStrList {
	if (start >= n) {
		return reverse(func() any { if alTruthy(omitFinalEmpty) { return acc }; return alCons("", acc) }())
	} else {
		hit := bytesFindByte(s, start, sep)
		if (hit < 0) {
			return reverse(alCons(alSub(s, start, n), acc))
		} else {
			return xarSplitByteLoop(
				s,
				alWrap((hit + 1)),
				n,
				sep,
				omitFinalEmpty,
				alCons(alSub(s, start, hit), acc),
			)
		}
	}
}

// Parse one pipe-delimited stat line (%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z) into #(mode-int uid-str nlink-str fp-str), or nil.
func xarParseStatRec(line string) any {
	fs := xarSplitByteLoop(line, 0, alLen(line), 124, nil, nil)
	if (!(alLen(fs) == 10)) {
		return nil
	} else {
		modeS := nth(0, fs)
		uidS := nth(1, fs)
		nlinkS := nth(2, fs)
		devS := nth(3, fs)
		inoS := nth(4, fs)
		szS := nth(5, fs)
		mtS := nth(6, fs)
		ctS := nth(7, fs)
		mnsS := nth(8, fs)
		cnsS := nth(9, fs)
		modeI := xarParseHexUint(modeS)
		if ((modeI == nil) ||
			(!alTruthy(xarUintStrP(uidS))) ||
			(!alTruthy(xarUintStrP(nlinkS))) ||
			(!alTruthy(xarUintStrP(devS))) ||
			(!alTruthy(xarUintStrP(inoS))) ||
			(!alTruthy(xarUintStrP(szS))) ||
			(alLen(mtS) == 0) ||
			(alLen(ctS) == 0) ||
			(alLen(mnsS) == 0) ||
			(alLen(cnsS) == 0)) {
			return nil
		} else {
			return []any{
				modeI,
				uidS,
				nlinkS,
				alCat(devS, ":", inoS, ":", szS, ":", mtS, ":", ctS, ":", mnsS, ":", cnsS, ":", modeS),
			}
		}
	}
}

// Parse a list of stat output lines into parsed records, returning nil if any line is malformed.
func xarParseStatLinesLoop(lines XarStrList, acc any) any {
	if (lines == nil) {
		return reverse(acc)
	} else {
		rec := xarParseStatRec(alHead(lines))
		if (rec == nil) {
			return nil
		} else {
			return xarParseStatLinesLoop(alTail(lines), alCons(rec, acc))
		}
	}
}

// Query authoritative kernel stat metadata (mode/uid/nlink/dev/ino/size/mtime/ctime) for paths in one direct stat call (no shell).
// macOS BSD stat prints the same ten fields via `stat [-L] -f` (%Xp hex mode, %l nlink, %z size, %m/%c and %Sm/%Sc).
// !caps: (!fs-ro !exec !try)
func xarStatBatch(followP bool, paths XarStrList) XarResult {
	bsd := xarHostIsMacosP()
	flags := func() any {
		if alTruthy(bsd) {
			if alTruthy(followP) {
				return []any{"-L", "-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"}
			} else {
				return []any{"-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"}
			}
		} else {
			return []any{
				func() any { if alTruthy(followP) { return "-Lc" }; return "-c" }(),
				"%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z",
			}
		}
	}()
	cmd := alCons("stat", append(flags, alCons("--", paths)))
	ex := sysExec(cmd, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	if (!(rc == 0)) {
		return alCons(nil, "stat failed")
	} else {
		lines := xarSplitByteLoop(out, 0, alLen(out), 10, true, nil)
		recs := func() any { if (alLen(lines) == alLen(paths)) { return xarParseStatLinesLoop(lines, nil) }; return nil }()
		if (recs == nil) {
			return alCons(nil, "unexpected stat output")
		} else {
			return alCons(true, recs)
		}
	}
}

// Verify that a stat record is a non-symlink mode-0700 directory owned by uid-str.
func xarStatRecDir0700P(rec any, uidStr string) bool {
	return ((!(rec == nil)) &&
		((alAt(rec, 0) & 61440) == 16384) &&
		((alAt(rec, 0) & 4095) == 448) &&
		alEqual(alAt(rec, 1), uidStr))
}

// Verify that a stat record is a non-symlink regular file with exact permission bits, owner uid-str, and nlink == 1.
func xarStatRecRegP(rec any, uidStr string, wantMode int64) bool {
	return ((!(rec == nil)) &&
		((alAt(rec, 0) & 61440) == 32768) &&
		((alAt(rec, 0) & 4095) == wantMode) &&
		alEqual(alAt(rec, 1), uidStr) &&
		alEqual(alAt(rec, 2), "1"))
}

// Verify that a stat record is a non-symlink regular file (S_IFREG).
func xarStatRecAnyRegP(rec any) bool {
	return ((!(rec == nil)) && ((alAt(rec, 0) & 61440) == 32768))
}

// Compute authoritative stat fingerprints (canonical-path:dev:ino:size:mtime:ctime:mode) for compiler and CLI binaries.
// !caps: (!fs-ro !exec !try)
func xarStatFingerprint(compiler string, cli string) XarResult {
	rp1 := xarRealpath(compiler)
	rp2 := xarRealpath(cli)
	p1 := func() any { if (!(rp1 == nil)) { return rp1 }; return compiler }()
	p2 := func() any { if (!(rp2 == nil)) { return rp2 }; return cli }()
	sr := xarStatBatch(true, []any{compiler, cli})
	if (alHead(sr) == nil) {
		return alCons(nil, "failed to stat compiler/CLI binaries for cache fingerprint")
	} else {
		recs := alTail(sr)
		r1 := nth(0, recs)
		r2 := nth(1, recs)
		return alCons(true, alCat(p1, ":", alAt(r1, 3), "\n", p2, ":", alAt(r2, 3)))
	}
}

// Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg).
func xarParseLisp(src string) XarResult {
	r := tryParseLisp(src)
	if alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")) {
		return alCons(true, alVecGetOr(r, 1, nil))
	} else {
		return alCons(nil, xarLcFirst(alVecGetOr(r, 1, "")))
	}
}

// Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
func xarAsciiTolower(c int64) int64 {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c + 32))
	} else {
		return c
	}
}

// Test whether the 6 bytes at index i spell 'import' case-insensitively.
func xarImportAtP(s string, i int64, n int64) bool {
	return ((alWrap((i + 6)) <= n) &&
		(xarAsciiTolower(alAt(s, i)) == 105) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 1)))) == 109) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 2)))) == 112) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 3)))) == 111) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 4)))) == 114) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 5)))) == 116))
}

// Probe only possible initial bytes of a mixed-case import token, skipping intervening bytes natively.
// local
func xarFindImportLoop(s string, i int64, n int64, initial int64) bool {
	p := bytesFindByte(s, i, initial)
	return ((p >= 0) &&
		(alWrap((p + 6)) <= n) &&
		(alTruthy(xarImportAtP(s, p, n)) || alTruthy(xarFindImportLoop(s, alWrap((p + 1)), n, initial))))
}

// Fall back to AST scanning on any case of `import` or a possible escaped symbol.
func xarMayHaveImportP(s any) bool {
	return ((!(s == nil)) &&
		((bytesFindByte(s, 0, 124) >= 0) ||
			(bytesFindByte(s, 0, 92) >= 0) ||
			alTruthy(func() any {
				n := alLen(s)
				return alOr(xarFindImportLoop(s, 0, n, 105), func() any { return xarFindImportLoop(s, 0, n, 73) })
			}())))
}

// Check whether a byte is a valid leading character of a module segment (letter or underscore).
func xarModSegStartP(c int64) bool {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
func xarModSegCharP(c int64) bool {
	return (alTruthy(xarModSegStartP(c)) || ((c >= 48) && (c <= 57)) || (c == 45))
}

// Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
func xarValidModNameLoop(s string, i int64, n int64, segLen int64, segCnt int64) bool {
	if (i >= n) {
		return ((segLen > 0) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if ((segLen == 0) || (segCnt >= 8)) {
				return nil
			} else {
				return xarValidModNameLoop(s, alWrap((i + 1)), n, 0, alWrap((segCnt + 1)))
			}
		} else if (segLen == 0) {
			if alTruthy(xarModSegStartP(c)) {
				return xarValidModNameLoop(s, alWrap((i + 1)), n, 1, segCnt)
			} else {
				panic("non-exhaustive")
			}
		} else if alTruthy(xarModSegCharP(c)) {
			return xarValidModNameLoop(s, alWrap((i + 1)), n, alWrap((segLen + 1)), segCnt)
		} else {
			return nil
		}
	}
}

// Enforce safe dotted module name syntax (1..64 bytes) to block path traversal in (import ...).
func xarValidModNameP(name any) bool {
	if ((name == nil) || (!stringp(name))) {
		return nil
	} else {
		n := alLen(name)
		if ((n == 0) || (n > 64)) {
			return nil
		} else {
			return xarValidModNameLoop(name, 0, n, 0, 1)
		}
	}
}

// Tail-recursively split a validated dotted module name on '.' into relative path segments.
func xarSplitModSegsLoop(s string, i int64, n int64, start int64, acc XarStrList) XarStrList {
	if (i >= n) {
		return reverse(alCons(alSub(s, start, n), acc))
	} else if (alAt(s, i) == 46) {
		return xarSplitModSegsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(alSub(s, start, i), acc))
	} else {
		return xarSplitModSegsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Split a module name like 'sh' into relative directory and filename segments.
func xarSplitModSegs(name string) XarStrList {
	return xarSplitModSegsLoop(name, 0, alLen(name), 0, nil)
}

// Walk module segments below an already-validated root via sys-lstat, refusing symlinks and non-regular leaves.
// !caps: (!fs-ro !try)
func xarProbeModSegsLoop(cur string, segs XarStrList) XarTagResult {
	if (alTail(segs) == nil) {
		leaf := xarPathJoin(cur, alCat(alHead(segs), ".aln"))
		st := xarTryLstat(leaf)
		if (st == nil) {
			return alCons(alSym("missing"), nil)
		} else if alTruthy(xarSymlinkStatP(st)) {
			return alCons(alSym("sec"), alCat("Security error: refusing symlinked module path: ", leaf))
		} else if (!alTruthy(xarRegStatP(st))) {
			return alCons(alSym("sec"), alCat("Security error: module path is not a regular file: ", leaf))
		} else {
			return alCons(alSym("ok"), leaf)
		}
	} else {
		next := xarPathJoin(cur, alHead(segs))
		st := xarTryLstat(next)
		if (st == nil) {
			return alCons(alSym("missing"), nil)
		} else if alTruthy(xarSymlinkStatP(st)) {
			return alCons(alSym("sec"), alCat("Security error: refusing symlinked module path: ", next))
		} else if (!alTruthy(xarDirStatP(st))) {
			return alCons(alSym("missing"), nil)
		} else {
			return xarProbeModSegsLoop(next, alTail(segs))
		}
	}
}

// Pre-validate a module search root once (control chars, symlink-free prefix, and directory check) for repeated DFS lookups.
// local
// !caps: (!fs-ro !try)
func xarPrepModRoot(root any) XarTagResult {
	if ((root == nil) || (alLen(root) == 0)) {
		return alCons(alSym("missing"), nil)
	} else if alTruthy(xarHasBadCtrlP(root)) {
		return alCons(alSym("sec"), alCat("Security error: invalid search root: ", root))
	} else {
		clean := xarStripTrailingSlashes(root, alLen(root))
		shit := xarModPathSymlinkHit(clean)
		if (!(shit == nil)) {
			return alCons(alSym("sec"), alCat("Security error: refusing symlinked module path: ", shit))
		} else {
			st := xarTryLstat(clean)
			if (!alTruthy(xarDirStatP(st))) {
				return alCons(alSym("missing"), nil)
			} else {
				return alCons(alSym("ok"), clean)
			}
		}
	}
}

// Probe a module under an already-validated search root descriptor without repeating ancestor lstat walks.
// local
// !caps: (!fs-ro !try)
func xarProbePreppedRoot(prep XarTagResult, segs XarStrList) XarTagResult {
	if alEq(alHead(prep), alSym("ok")) {
		return xarProbeModSegsLoop(alTail(prep), segs)
	} else {
		return prep
	}
}

// Locate an imported module file using pre-validated entry-dir and lib-dir descriptors.
// local
// !caps: (!fs-ro !try)
func xarFindModFilePrepped(modName string, entryR XarTagResult, libR XarTagResult, entryDir string, libDir any) XarTagResult {
	if (!alTruthy(xarValidModNameP(modName))) {
		return alCons(alSym("err"), alCat("Security error: invalid module name: ", modName))
	} else {
		segs := xarSplitModSegs(modName)
		r1 := xarProbePreppedRoot(entryR, segs)
		if alEq(alHead(r1), alSym("ok")) {
			return r1
		} else if alEq(alHead(r1), alSym("sec")) {
			return alCons(alSym("err"), alTail(r1))
		} else if (!(libDir == nil)) {
			r2 := xarProbePreppedRoot(libR, segs)
			if alEq(alHead(r2), alSym("ok")) {
				return r2
			} else if alEq(alHead(r2), alSym("sec")) {
				return alCons(alSym("err"), alTail(r2))
			} else {
				return alCons(alSym("err"), alCat("Module error: module '", modName, "' not found in ", entryDir, " or ", libDir))
			}
		} else {
			return alCons(alSym("err"), alCat("Module error: module '", modName, "' not found in ", entryDir))
		}
	}
}

// Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
// !caps: (!fs-ro !try)
func xarProbeOneModRoot(root any, segs XarStrList) XarTagResult {
	return xarProbePreppedRoot(xarPrepModRoot(root), segs)
}

// Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
// !caps: (!fs-ro !try)
func xarProbeModRoots(entryDir string, libDir any, segs XarStrList) XarTagResult {
	r1 := xarProbeOneModRoot(entryDir, segs)
	if (!(alEq(alHead(r1), alSym("missing")))) {
		return r1
	} else if (!(libDir == nil)) {
		return xarProbeOneModRoot(libDir, segs)
	} else {
		return alCons(alSym("missing"), nil)
	}
}

// Locate an imported module file by probing the script's directory first and --lib-dir second.
// !caps: (!fs-ro !try)
func xarFindModFile(modName string, entryDir string, libDir any) XarTagResult {
	return xarFindModFilePrepped(
		modName,
		xarPrepModRoot(entryDir),
		xarPrepModRoot(libDir),
		entryDir,
		libDir,
	)
}

// Format a non-symbol (import ...) argument for error diagnostics.
func xarFormatBadModArg(arg any) string {
	if stringp(arg) {
		return arg
	} else if (arg == nil) {
		return "nil"
	} else if alEq(arg, true) {
		return "t"
	} else if symbolp(arg) {
		return alStr(arg)
	} else {
		return formatSexp(arg)
	}
}

// Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating imports.
func xarCheckImportForm(form any, curMod any, seenImps XarStrSet, impsRev XarStrList) XarResult {
	if (!pairp(alTail(form))) {
		return alCons(nil, "Security error: invalid module name: ")
	} else {
		arg := alHead(alTail(form))
		if (!symbolp(arg)) {
			return alCons(nil, alCat("Security error: invalid module name: ", xarFormatBadModArg(arg)))
		} else {
			nm := alStr(arg)
			if (!alTruthy(xarValidModNameP(nm))) {
				return alCons(nil, alCat("Security error: invalid module name: ", nm))
			} else if ((!(curMod == nil)) && alEqual(nm, curMod)) {
				return alCons(nil, alCat("Module error: circular import detected: ", curMod, " -> ", curMod))
			} else if alHas(seenImps, nm) {
				return alCons(true, alCons(seenImps, impsRev))
			} else {
				return alCons(true, alCons(alPut(seenImps, nm, true), alCons(nm, impsRev)))
			}
		}
	}
}

// Scan direct child forms inside a (module ...) block to collect its (import ...) declarations.
func xarScanModChildren(forms any, curMod any, seenImps XarStrSet, impsRev XarStrList) XarResult {
	if (!pairp(forms)) {
		return alCons(true, alCons(seenImps, impsRev))
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xarLetOk(
				(ir(xarCheckImportForm(f, curMod, seenImps, impsRev)))(),
				xarScanModChildren(alTail(forms), curMod, alHead(ir), alTail(ir)),
			)
		} else {
			return xarScanModChildren(alTail(forms), curMod, seenImps, impsRev)
		}
	}
}

// Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
func xarScanAstModsLoop(forms any, inlines XarStrSet, seenImps XarStrSet, impsRev XarStrList) XarResult {
	if (!pairp(forms)) {
		return alCons(true, []any{inlines, reverse(impsRev)})
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("module"))) {
			mname := func() any { if (pairp(alTail(f)) && symbolp(alHead(alTail(f)))) { return alStr(alHead(alTail(f))) }; return nil }()
			in2 := func() any { if (!(mname == nil)) { return alPut(inlines, mname, true) }; return inlines }()
			return xarLetOk(
				(cr(func() any { if pairp(alTail(f)) { return xarScanModChildren(alTail(alTail(f)), mname, seenImps, impsRev) }; return alCons(true, alCons(seenImps, impsRev)) }()))(),
				xarScanAstModsLoop(alTail(forms), in2, alHead(cr), alTail(cr)),
			)
		} else if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xarLetOk(
				(ir(xarCheckImportForm(f, nil, seenImps, impsRev)))(),
				xarScanAstModsLoop(alTail(forms), inlines, alHead(ir), alTail(ir)),
			)
		} else {
			return xarScanAstModsLoop(alTail(forms), inlines, seenImps, impsRev)
		}
	}
}

// Extract inline module names and ordered external import names from parsed top-level AST forms.
func xarScanAstModsImports(forms any) XarResult {
	return xarScanAstModsLoop(forms, map[any]any{}, map[any]any{}, nil)
}

// Filter out inline-defined modules from an import list so only external file dependencies remain.
func xarFilterExtImportsLoop(imps XarStrList, inlines XarStrSet, acc XarStrList) XarStrList {
	if (imps == nil) {
		return reverse(acc)
	} else {
		m := alHead(imps)
		if alHas(inlines, m) {
			return xarFilterExtImportsLoop(alTail(imps), inlines, acc)
		} else {
			return xarFilterExtImportsLoop(alTail(imps), inlines, alCons(m, acc))
		}
	}
}

// Format a circular import chain from the active DFS stack for diagnostics.
func xarFormatCycleLoop(active XarStrList, target string, acc XarStrList) string {
	if (active == nil) {
		return stringJoin(alCons(target, acc), " -> ")
	} else {
		m := alHead(active)
		if alEqual(m, target) {
			return stringJoin(alCons(m, acc), " -> ")
		} else {
			return xarFormatCycleLoop(alTail(active), target, alCons(m, acc))
		}
	}
}

// Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
func xarPushVisitFrames(imps XarStrList, depth int64, stack []any) []any {
	if (imps == nil) {
		return stack
	} else {
		return xarPushVisitFrames(
			alTail(imps),
			depth,
			alCons([]any{alSym("visit"), alHead(imps), depth}, stack),
		)
	}
}

// Test whether the 6 bytes at index i spell 'module' case-insensitively.
// local
func xarModuleAtP(s string, i int64, n int64) bool {
	return ((alWrap((i + 6)) <= n) &&
		(xarAsciiTolower(alAt(s, i)) == 109) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 1)))) == 111) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 2)))) == 100) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 3)))) == 117) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 4)))) == 108) &&
		(xarAsciiTolower(alAt(s, alWrap((i + 5)))) == 101))
}

// Advance past optional line-0 `#!` shebang matching `try-parse-lisp`.
// local
func xarRawSkipShebang(s string, n int64) int64 {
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

// Skip ASCII whitespace and `;`-to-newline comments natively.
// local
func xarRawSkipWs(s string, i int64, n int64) int64 {
	p := bytesSkipWs(s, i)
	if (p >= n) {
		return n
	} else if (alAt(s, p) == 59) {
		nl := bytesFindByte(s, alWrap((p + 1)), 10)
		if (nl < 0) {
			return n
		} else {
			return xarRawSkipWs(s, alWrap((nl + 1)), n)
		}
	} else {
		return p
	}
}

// Advance through a `"..."` or `|...|` literal in O(N) total bytes by retaining the next terminator offset `q` across non-terminator escapes.
// local
func xarRawSkipLitLoop(s string, n int64, term int64, q int64, bs int64) int64 {
	if ((bs < 0) || (bs > q)) {
		return alWrap((q + 1))
	} else if (alWrap((bs + 1)) == q) {
		next := alWrap((bs + 2))
		if (next >= n) {
			return -1
		} else {
			nq := bytesFindByte(s, next, term)
			if (nq < 0) {
				return -1
			} else {
				return xarRawSkipLitLoop(s, n, term, nq, bytesFindByte(s, next, 92))
			}
		}
	} else {
		next := alWrap((bs + 2))
		if (next >= n) {
			return -1
		} else {
			return xarRawSkipLitLoop(s, n, term, q, bytesFindByte(s, next, 92))
		}
	}
}

// Skip a `"..."` string or `|...|` bar-symbol literal in linear O(N) time using native `bytes-find-byte`, returning -1 if unterminated.
// local
func xarRawSkipLit(s string, i int64, n int64, term int64) int64 {
	if (i >= n) {
		return -1
	} else {
		q := bytesFindByte(s, i, term)
		if (q < 0) {
			return -1
		} else {
			return xarRawSkipLitLoop(s, n, term, q, bytesFindByte(s, i, 92))
		}
	}
}

// Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, inlining whitespace, comments, and post-atom delimiters.
// local
func xarRawSkipBalanced(s string, i int64, n int64, depth int64, dq bool) int64 {
	p := func() any { if ((i < n) && (alAt(s, i) > 32)) { return i }; return bytesSkipWs(s, i) }()
	if (p >= n) {
		return -1
	} else {
		c := alAt(s, p)
		if (c == 41) {
			if alTruthy(dq) {
				return -1
			} else if (depth <= 1) {
				return alWrap((p + 1))
			} else {
				return xarRawSkipBalanced(s, alWrap((p + 1)), n, alWrap((depth - 1)), nil)
			}
		} else if (c == 40) {
			return xarRawSkipBalanced(s, alWrap((p + 1)), n, alWrap((depth + 1)), nil)
		} else if (c == 59) {
			nl := bytesFindByte(s, alWrap((p + 1)), 10)
			if (nl < 0) {
				return -1
			} else {
				return xarRawSkipBalanced(s, alWrap((nl + 1)), n, depth, dq)
			}
		} else if ((c == 35) && (alWrap((p + 1)) < n) && (alAt(s, alWrap((p + 1))) == 40)) {
			return xarRawSkipBalanced(s, alWrap((p + 2)), n, alWrap((depth + 1)), nil)
		} else if ((c == 34) || (c == 124)) {
			end := xarRawSkipLit(s, alWrap((p + 1)), n, c)
			if (end < 0) {
				return -1
			} else {
				return xarRawSkipBalanced(s, end, n, depth, nil)
			}
		} else if ((c == 39) || (c == 96)) {
			return xarRawSkipBalanced(s, alWrap((p + 1)), n, depth, true)
		} else if (c == 44) {
			step := func() any { if ((alWrap((p + 1)) < n) && (alAt(s, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			return xarRawSkipBalanced(s, alWrap((p + step)), n, depth, true)
		} else {
			end := bytesScanAtom(s, alWrap((p + 1)))
			if (end >= n) {
				return -1
			} else {
				c1 := alAt(s, end)
				if (c1 == 32) {
					return xarRawSkipBalanced(s, alWrap((end + 1)), n, depth, nil)
				} else if (c1 == 41) {
					if (depth <= 1) {
						return alWrap((end + 1))
					} else {
						return xarRawSkipBalanced(s, alWrap((end + 1)), n, alWrap((depth - 1)), nil)
					}
				} else {
					return xarRawSkipBalanced(s, end, n, depth, nil)
				}
			}
		}
	}
}

// Skip one raw S-expression datum (including leading quote prefixes), returning end offset or -1 on error.
// local
func xarRawSkipDatum(s string, i int64, n int64) int64 {
	p := xarRawSkipWs(s, i, n)
	if (p >= n) {
		return -1
	} else {
		c := alAt(s, p)
		if (c == 41) {
			return -1
		} else if (c == 40) {
			return xarRawSkipBalanced(s, alWrap((p + 1)), n, 1, nil)
		} else if ((c == 35) && (alWrap((p + 1)) < n) && (alAt(s, alWrap((p + 1))) == 40)) {
			return xarRawSkipBalanced(s, alWrap((p + 2)), n, 1, nil)
		} else if ((c == 34) || (c == 124)) {
			return xarRawSkipLit(s, alWrap((p + 1)), n, c)
		} else if ((c == 39) || (c == 96)) {
			return xarRawSkipDatum(s, alWrap((p + 1)), n)
		} else if (c == 44) {
			step := func() any { if ((alWrap((p + 1)) < n) && (alAt(s, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			return xarRawSkipDatum(s, alWrap((p + step)), n)
		} else {
			end := bytesScanAtom(s, p)
			if (end <= p) {
				return alWrap((p + 1))
			} else {
				return end
			}
		}
	}
}

// Parse a tiny single-form slice `(import ...)` via `try-parse-lisp` and validate it via `xar-check-import-form`.
// local
func xarCheckRawImport(txt string, start int64, end int64, curMod any, seenImps XarStrSet, impsRev XarStrList) (any, any, any) {
	r := tryParseLisp(alSub(txt, start, end))
	if (!(alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")))) {
		return alSym("fallback"), nil, nil
	} else {
		fs := alVecGetOr(r, 1, nil)
		if (pairp(fs) && (alTail(fs) == nil) && pairp(alHead(fs))) {
			ir := xarCheckImportForm(alHead(fs), curMod, seenImps, impsRev)
			if alTruthy(alHead(ir)) {
				return alSym("ok"), alHead(alTail(ir)), alTail(alTail(ir))
			} else {
				return alSym("err"), alTail(ir), nil
			}
		} else {
			return alSym("fallback"), nil, nil
		}
	}
}

// Parse one tiny token slice via `try-parse-lisp` to decode bar-escaped `|...|` symbols with 100% One-Reader fidelity.
// local
func xarParseOneSym(s string, start int64, end int64) any {
	r := tryParseLisp(alSub(s, start, end))
	if alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")) {
		fs := alVecGetOr(r, 1, nil)
		if (pairp(fs) && (alTail(fs) == nil) && symbolp(alHead(fs))) {
			return alHead(fs)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Finish one module-body child form whose head ends at HEND: validate it when it is an `(import ...)`, then
// resume the child scan after it.
// local
func xarMScanModForm(txt string, p int64, hend int64, isImp bool, n int64, curMod any, seenImps XarStrSet, impsRev XarStrList) any {
	end := xarRawSkipBalanced(txt, hend, n, 1, nil)
	if (end < 0) {
		return alValues(alSym("fallback"), n, seenImps, impsRev)
	} else if alTruthy(isImp) {
		st, a, b := xarCheckRawImport(txt, p, end, curMod, seenImps, impsRev)
		if alEq(st, alSym("ok")) {
			return xarFastScanModChildren(txt, end, n, curMod, a, b)
		} else {
			return alValues(st, a, b, nil)
		}
	} else {
		return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev)
	}
}

// Scan direct child forms inside a top-level `(module ...)` body, parsing only `(import ...)` forms and skipping all other forms.
// local
func xarFastScanModChildren(txt string, i int64, n int64, curMod any, seenImps XarStrSet, impsRev XarStrList) (any, any, any, any) {
	p := xarRawSkipWs(txt, i, n)
	if (p >= n) {
		return alSym("fallback"), n, seenImps, impsRev
	} else {
		c := alAt(txt, p)
		if (c == 41) {
			return alSym("ok"), alWrap((p + 1)), seenImps, impsRev
		} else if (c == 40) {
			hp := xarRawSkipWs(txt, alWrap((p + 1)), n)
			if (hp >= n) {
				return alSym("fallback"), n, seenImps, impsRev
			} else {
				hc := alAt(txt, hp)
				if (hc == 41) {
					return xarFastScanModChildren(txt, alWrap((hp + 1)), n, curMod, seenImps, impsRev)
				} else if (hc == 124) {
					hend := xarRawSkipLit(txt, alWrap((hp + 1)), n, 124)
					if (hend < 0) {
						return alSym("fallback"), n, seenImps, impsRev
					} else {
						return xarMScanModForm(
							txt,
							p,
							hend,
							alEq(xarParseOneSym(txt, hp, hend), alSym("import")),
							n,
							curMod,
							seenImps,
							impsRev,
						)
					}
				} else if ((hc == 40) ||
					(hc == 34) ||
					(hc == 39) ||
					(hc == 96) ||
					(hc == 44) ||
					((hc == 35) && (alWrap((hp + 1)) < n) && (alAt(txt, alWrap((hp + 1))) == 40))) {
					end := xarRawSkipBalanced(txt, hp, n, 1, nil)
					if (end < 0) {
						return alSym("fallback"), n, seenImps, impsRev
					} else {
						return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev)
					}
				} else {
					hend := bytesScanAtom(txt, hp)
					return xarMScanModForm(
						txt,
						p,
						hend,
						alAnd((alWrap((hend - hp)) == 6), func() any { return xarImportAtP(txt, hp, n) }),
						n,
						curMod,
						seenImps,
						impsRev,
					)
				}
			}
		} else {
			end := xarRawSkipDatum(txt, p, n)
			if (end < 0) {
				return alSym("fallback"), n, seenImps, impsRev
			} else if ((alWrap((end - p)) == 1) && (c == 46)) {
				return alSym("fallback"), n, seenImps, impsRev
			} else {
				return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev)
			}
		}
	}
}

// Finish one top-level form whose head symbol ends at HEND: validate an `import` head, descend into a
// `module` body, or skip any other form, then resume the top-level scan after it.
// local
func xarMScanTopForm(txt string, p int64, hend int64, kind any, n int64, inlines XarStrSet, seenImps XarStrSet, impsRev XarStrList) any {
	if alEq(kind, alSym("import")) {
		end := xarRawSkipBalanced(txt, hend, n, 1, nil)
		if (end < 0) {
			return alValues(alSym("fallback"), nil, nil)
		} else {
			st, a, b := xarCheckRawImport(txt, p, end, nil, seenImps, impsRev)
			if alEq(st, alSym("ok")) {
				return xarFastScanTop(txt, end, n, inlines, a, b)
			} else {
				return alValues(st, a, nil)
			}
		}
	} else if alEq(kind, alSym("module")) {
		np := xarRawSkipWs(txt, hend, n)
		if (np >= n) {
			return alValues(alSym("fallback"), nil, nil)
		} else if (alAt(txt, np) == 41) {
			return xarFastScanTop(txt, alWrap((np + 1)), n, inlines, seenImps, impsRev)
		} else {
			nend := xarRawSkipDatum(txt, np, n)
			nc := alAt(txt, np)
			if ((nend < 0) || ((alWrap((nend - np)) == 1) && (nc == 46))) {
				return alValues(alSym("fallback"), nil, nil)
			} else {
				msym := func() any { if ((nc == 40) || (nc == 34) || (nc == 39) || (nc == 96) || (nc == 44)) { return nil }; return xarParseOneSym(txt, np, nend) }()
				mname := func() any { if (msym == nil) { return nil }; return alStr(msym) }()
				in2 := func() any { if (mname == nil) { return inlines }; return alPut(inlines, mname, true) }()
				st, mend, s2, ir2 := xarFastScanModChildren(txt, nend, n, mname, seenImps, impsRev)
				if alEq(st, alSym("ok")) {
					return xarFastScanTop(txt, mend, n, in2, s2, ir2)
				} else {
					return alValues(st, mend, nil)
				}
			}
		}
	} else {
		end := xarRawSkipBalanced(txt, hend, n, 1, nil)
		if (end < 0) {
			return alValues(alSym("fallback"), nil, nil)
		} else {
			return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev)
		}
	}
}

// Scan top-level forms in raw source bytes without building a full AST, parsing only `(import ...)` and `(module <name> ...)` headers.
// local
func xarFastScanTop(txt string, i int64, n int64, inlines XarStrSet, seenImps XarStrSet, impsRev XarStrList) (any, any, any) {
	p := xarRawSkipWs(txt, i, n)
	if (p >= n) {
		return alSym("ok"), inlines, reverse(impsRev)
	} else {
		c := alAt(txt, p)
		if (c == 41) {
			return alSym("fallback"), nil, nil
		} else if (c == 40) {
			hp := xarRawSkipWs(txt, alWrap((p + 1)), n)
			if (hp >= n) {
				return alSym("fallback"), nil, nil
			} else {
				hc := alAt(txt, hp)
				if (hc == 41) {
					return xarFastScanTop(txt, alWrap((hp + 1)), n, inlines, seenImps, impsRev)
				} else if (hc == 124) {
					hend := xarRawSkipLit(txt, alWrap((hp + 1)), n, 124)
					if (hend < 0) {
						return alSym("fallback"), nil, nil
					} else {
						return xarMScanTopForm(txt, p, hend, xarParseOneSym(txt, hp, hend), n, inlines, seenImps, impsRev)
					}
				} else if ((hc == 40) ||
					(hc == 34) ||
					(hc == 39) ||
					(hc == 96) ||
					(hc == 44) ||
					((hc == 35) && (alWrap((hp + 1)) < n) && (alAt(txt, alWrap((hp + 1))) == 40))) {
					end := xarRawSkipBalanced(txt, hp, n, 1, nil)
					if (end < 0) {
						return alSym("fallback"), nil, nil
					} else {
						return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev)
					}
				} else {
					hend := bytesScanAtom(txt, hp)
					hlen := alWrap((hend - hp))
					kind := func() any {
						if ((hlen == 6) && alTruthy(xarImportAtP(txt, hp, n))) {
							return alSym("import")
						} else if ((hlen == 6) && alTruthy(xarModuleAtP(txt, hp, n))) {
							return alSym("module")
						} else {
							return nil
						}
					}()
					return xarMScanTopForm(txt, p, hend, kind, n, inlines, seenImps, impsRev)
				}
			}
		} else {
			end := xarRawSkipDatum(txt, p, n)
			if ((end < 0) || ((alWrap((end - p)) == 1) && (c == 46))) {
				return alSym("fallback"), nil, nil
			} else {
				return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev)
			}
		}
	}
}

// Scan an Alien source file purely to extract its inline module names and import list, falling back to full `xar-parse-lisp` on syntax errors.
func xarScanFileImports(path string, txt string) XarResult {
	n := alLen(txt)
	start := xarRawSkipShebang(txt, n)
	st, a, b := xarFastScanTop(txt, start, n, map[any]any{}, map[any]any{}, nil)
	if alEq(st, alSym("ok")) {
		return alCons(true, []any{a, b})
	} else if alEq(st, alSym("err")) {
		return alCons(nil, a)
	} else {
		return xarLetOkWith(
			e(alCons(nil, alCat("parse error in ", path, ": ", e))),
			forms(xarParseLisp(txt))(),
			xarScanAstModsImports(forms),
		)
	}
}

// Iteratively resolve transitive external (import ...) dependencies using pre-validated search roots.
// local
// !caps: (!fs-ro !try)
func xarResolveDfsPrepped(stack []any, visiting XarStrSet, active XarStrList, visited XarStrSet, cnt int64, orderedRev []XarVecRes, entryDir string, libDir any, entryR XarTagResult, libR XarTagResult) XarResult {
	if (stack == nil) {
		return alCons(true, reverse(orderedRev))
	} else {
		fr := alHead(stack)
		rem := alTail(stack)
		tag := alHead(fr)
		mname := nth(1, fr)
		if alEq(tag, alSym("finish")) {
			mpath := nth(2, fr)
			mtxt := nth(3, fr)
			return xarResolveDfsPrepped(
				rem,
				alDel(visiting, mname),
				alTail(active),
				alPut(visited, mname, true),
				cnt,
				alCons([]any{mname, mpath, mtxt}, orderedRev),
				entryDir,
				libDir,
				entryR,
				libR,
			)
		} else {
			depth := nth(2, fr)
			if alHas(visited, mname) {
				return xarResolveDfsPrepped(
					rem,
					visiting,
					active,
					visited,
					cnt,
					orderedRev,
					entryDir,
					libDir,
					entryR,
					libR,
				)
			} else if alHas(visiting, mname) {
				return alCons(nil, alCat("Module error: circular import detected: ", xarFormatCycleLoop(active, mname, []any{mname})))
			} else if (depth > 64) {
				return alCons(nil, "Module error: import recursion depth exceeds limit (64)")
			} else if (cnt >= 256) {
				return alCons(nil, "Module error: resolved module count exceeds limit (256)")
			} else {
				return xarLetErrWith(
					e(alCons(nil, e)),
					(mpath(xarFindModFilePrepped(mname, entryR, libR, entryDir, libDir)))(),
					xarLetOk(
						mtxt(xarTryReadFile(mpath))(info(xarScanFileImports(mpath, mtxt))),
						func() any {
							inlines := alVecGetOr(info, 0, map[any]any{})
							imps := alVecGetOr(info, 1, nil)
							if (!(alHas(inlines, mname))) {
								return alCons(nil, alCat("Module error: file ", mpath, " must declare (module ", mname, " ...)"))
							} else if alTruthy(xarStrListContainsP(imps, mname)) {
								return alCons(nil, alCat("Module error: circular import detected: ", mname, " -> ", mname))
							} else {
								extImps := xarFilterExtImportsLoop(imps, inlines, nil)
								st1 := alCons([]any{alSym("finish"), mname, mpath, mtxt}, rem)
								st2 := xarPushVisitFrames(reverse(extImps), alWrap((depth + 1)), st1)
								return xarResolveDfsPrepped(
									st2,
									alPut(visiting, mname, true),
									alCons(mname, active),
									visited,
									alWrap((cnt + 1)),
									orderedRev,
									entryDir,
									libDir,
									entryR,
									libR,
								)
							}
						}(),
					),
				)
			}
		}
	}
}

// Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
// !caps: (!fs-ro !try)
func xarResolveDfsLoop(stack []any, visiting XarStrSet, active XarStrList, visited XarStrSet, cnt int64, orderedRev []XarVecRes, entryDir string, libDir any) XarResult {
	return xarResolveDfsPrepped(
		stack,
		visiting,
		active,
		visited,
		cnt,
		orderedRev,
		entryDir,
		libDir,
		xarPrepModRoot(entryDir),
		xarPrepModRoot(libDir),
	)
}

// Read the script source and resolve all transitive imported modules into (t . #(src mods)).
// !caps: (!fs-ro !try)
func xarCollectScriptDeps(scriptPath string, libDir any) XarResult {
	return xarLetOk(
		src(xarTryReadFile(scriptPath))(),
		func() any {
			if (!alTruthy(xarMayHaveImportP(src))) {
				return alCons(true, []any{src, nil})
			} else {
				return xarLetOk(
					(info(xarScanFileImports(scriptPath, src)))(),
					func() any {
						inlines := alVecGetOr(info, 0, map[any]any{})
						imps := alVecGetOr(info, 1, nil)
						extImps := xarFilterExtImportsLoop(imps, inlines, nil)
						if (extImps == nil) {
							return alCons(true, []any{src, nil})
						} else {
							entryDir := xarDirname(scriptPath)
							initSt := xarPushVisitFrames(reverse(extImps), 1, nil)
							return xarLetOk(
								(mods(xarResolveDfsLoop(initSt, map[any]any{}, nil, map[any]any{}, 0, nil, entryDir, libDir)))(),
								alCons(true, []any{src, mods}),
							)
						}
					}(),
				)
			}
		}(),
	)
}

// Classify a top-level definition head as 'pub (def/defun), 'priv (def-/defun-local), or nil for any other head.
// local
func xarDefKind(hd any) any {
	if (alEq(hd, alSym("def")) || alEq(hd, alSym("defun"))) {
		return alSym("pub")
	} else if (alEq(hd, alSym("def-")) || alEq(hd, alSym("defun-local"))) {
		return alSym("priv")
	} else {
		return nil
	}
}

// Return the name a `(def name ...)` or generic `(def (name tvar ...) ...)` form defines, or nil when it has none.
// local
func xarDefName(f any) any {
	if (!pairp(alTail(f))) {
		return nil
	} else {
		h := alHead(alTail(f))
		if symbolp(h) {
			return alStr(h)
		} else if (pairp(h) && symbolp(alHead(h))) {
			return alStr(alHead(h))
		} else {
			return nil
		}
	}
}

// Recognize declaration heads (functions, macros, types, exports, FFI) that never run code at program init.
// local
func xarInertHeadP(hd any) bool {
	return ((!(xarDefKind(hd) == nil)) ||
		alEq(hd, alSym("defmacro")) ||
		alEq(hd, alSym("struct")) ||
		alEq(hd, alSym("data")) ||
		alEq(hd, alSym("type")) ||
		alEq(hd, alSym("export")) ||
		alEq(hd, alSym("export-c")) ||
		alEq(hd, alSym("extern-c")))
}

// True when every form of a list is a declaration or an `(import ...)`, so evaluating it at init runs no code.
// local
func xarInertFormsP(forms any) bool {
	if (!pairp(forms)) {
		return (forms == nil)
	} else {
		f := alHead(forms)
		return (pairp(f) &&
			(alTruthy(xarInertHeadP(alHead(f))) || alEq(alHead(f), alSym("import"))) &&
			alTruthy(xarInertFormsP(alTail(forms))))
	}
}

// Collect the compiler's export names from an `(export ...)` element list (it applies `str` to every element).
// local
func xarExportNamesLoop(xs any, acc XarStrList) XarStrList {
	if (!pairp(xs)) {
		return acc
	} else {
		x := alHead(xs)
		return xarExportNamesLoop(
			alTail(xs),
			alCons(func() any { if (symbolp(x) || stringp(x)) { return alStr(x) }; return "" }(), acc),
		)
	}
}

// True when a `(module name ...)` body directly defines xa-cli-main, which stays module-scoped and is never exported.
// local
func xarModDefinesCliP(forms any) bool {
	if (!pairp(forms)) {
		return nil
	} else {
		f := alHead(forms)
		return ((pairp(f) && (!(xarDefKind(alHead(f)) == nil)) && alEqual(xarDefName(f), "xa-cli-main")) ||
			alTruthy(xarModDefinesCliP(alTail(forms))))
	}
}

// Fold entry-script top-level forms into #(cli-kind cli-in-mod main-def export-names active-p), where active-p
// marks a form (expression, macro call, defvar, code-running module) that runs or may generate code at init.
// local
func xarEntryScanLoop(forms any, cliKind any, cliInMod bool, mainDef bool, exps XarStrList, active bool) XarVecRes {
	if (!pairp(forms)) {
		return []any{cliKind, cliInMod, mainDef, exps, active}
	} else {
		f := alHead(forms)
		rest := alTail(forms)
		hd := func() any { if pairp(f) { return alHead(f) }; return nil }()
		kind := xarDefKind(hd)
		nm := func() any { if (kind == nil) { return nil }; return xarDefName(f) }()
		if (!pairp(f)) {
			return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, exps, true)
		} else if ((!(kind == nil)) && alEqual(nm, "xa-cli-main")) {
			return xarEntryScanLoop(
				rest,
				func() any { if alEq(cliKind, alSym("pub")) { return alSym("pub") }; return kind }(),
				cliInMod,
				mainDef,
				exps,
				active,
			)
		} else if ((!(kind == nil)) && alEqual(nm, "main")) {
			return xarEntryScanLoop(rest, cliKind, cliInMod, true, exps, active)
		} else if alEq(hd, alSym("export")) {
			return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, xarExportNamesLoop(alTail(f), exps), active)
		} else if alEq(hd, alSym("export-c")) {
			afn := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f))) && symbolp(alHead(alTail(alTail(f))))) { return alStr(alHead(alTail(alTail(f)))) }; return "" }()
			return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, alCons(afn, exps), active)
		} else if (alTruthy(xarInertHeadP(hd)) || alEq(hd, alSym("import"))) {
			return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, exps, active)
		} else if alEq(hd, alSym("module")) {
			body := func() any { if pairp(alTail(f)) { return alTail(alTail(f)) }; return nil }()
			return xarEntryScanLoop(
				rest,
				cliKind,
				alOr(cliInMod, func() any { return xarModDefinesCliP(body) }),
				mainDef,
				exps,
				alOr(active, func() any { return (!alTruthy(xarInertFormsP(body))) }),
			)
		} else {
			return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, exps, true)
		}
	}
}

// True when every transitively imported module source parses to declarations only (no init-time code).
// local
func xarModsInertP(mods []XarVecRes) bool {
	if (mods == nil) {
		return true
	} else {
		r := tryParseLisp(alVecGetOr(alHead(mods), 2, ""))
		return (alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")) &&
			alTruthy(xarModsFormsInertP(alVecGetOr(r, 1, nil))) &&
			alTruthy(xarModsInertP(alTail(mods))))
	}
}

// True when a module file's top-level forms are declarations, imports, or `(module name ...)` forms of declarations.
// local
func xarModsFormsInertP(forms any) bool {
	if (!pairp(forms)) {
		return (forms == nil)
	} else {
		f := alHead(forms)
		return (pairp(f) &&
			(alTruthy(xarInertHeadP(alHead(f))) ||
				alEq(alHead(f), alSym("import")) ||
				(alEq(alHead(f), alSym("module")) &&
					pairp(alTail(f)) &&
					alTruthy(xarInertFormsP(alTail(alTail(f)))))) &&
			alTruthy(xarModsFormsInertP(alTail(forms))))
	}
}

// Diagnose an entry script whose compiled binary would never call an exported `(def xa-cli-main () ...)`: the
// runtime then runs only top-level init code and exits 0, so a `main`/private/unexported entry silently does nothing.
// Returns nil when xa-cli-main is exported, the source does not parse (the compiler reports it), or init code may run
// (mods-known nil means the imported modules were not resolved, so they may hold init code).
func xarEntryDiagnostic(label string, src string, mods []XarVecRes, modsKnown bool) any {
	r := tryParseLisp(src)
	if (!(alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")))) {
		return nil
	} else {
		sc := xarEntryScanLoop(alVecGetOr(r, 1, nil), nil, nil, nil, nil, nil)
		cliKind := alVecGetOr(sc, 0, nil)
		exps := alVecGetOr(sc, 3, nil)
		active := alVecGetOr(sc, 4, nil)
		listed := xarStrListContainsP(exps, "xa-cli-main")
		pfx := alCat(label, ": ")
		hint := " (alien-run calls (def xa-cli-main () ...), whose integer result is the exit code)"
		if (alEq(cliKind, alSym("pub")) && ((exps == nil) || alTruthy(listed))) {
			return nil
		} else if alEq(cliKind, alSym("pub")) {
			return alCat(pfx, "a top-level (export ...) or (export-c ...) form omits xa-cli-main, so it is not exported and", " the script would exit 0 without running it; add xa-cli-main to the export list")
		} else if alEq(cliKind, alSym("priv")) {
			return alCat(pfx, "xa-cli-main is defined with def- or defun-local, so it is not exported and the script would", " exit 0 without running it; define it with def")
		} else if alTruthy(alVecGetOr(sc, 1, nil)) {
			return alCat(pfx, "xa-cli-main is defined inside a (module ...) form, where it is module-scoped and never run;", " define it at top level")
		} else if (alTruthy(alVecGetOr(sc, 2, nil)) && (!alTruthy(active))) {
			return alCat(pfx, "defines main but no xa-cli-main entrypoint, so the script would exit 0 without running main;", " rename main to xa-cli-main", hint, ", or run: alien --file ", label, " --run main")
		} else if ((!alTruthy(active)) && alTruthy(modsKnown) && alTruthy(xarModsInertP(mods))) {
			return alCat(pfx, "defines no xa-cli-main entrypoint and no top-level expressions, so the script would exit 0", " without running anything; define (def xa-cli-main () ...)", hint)
		} else {
			return nil
		}
	}
}

// Append length-framed module name and source byte entries onto the SHA-256 preimage list.
func xarKeyAppendMods(mods []XarVecRes, acc XarStrList) XarStrList {
	if (mods == nil) {
		return reverse(acc)
	} else {
		m := alHead(mods)
		mname := alVecGetOr(m, 0, "")
		mtxt := alVecGetOr(m, 2, "")
		entry := bytesConcat([]any{"mod:", alStr(alLen(mname)), ":", mname, ":", alStr(alLen(mtxt)), ":", mtxt, "\n"})
		return xarKeyAppendMods(alTail(mods), alCons(entry, acc))
	}
}

// Push length-framed module name and source byte pieces onto a reversed preimage list for a single `bytes-concat`.
// local
func xarKeyPushModsRev(mods []XarVecRes, acc XarStrList) XarStrList {
	if (mods == nil) {
		return acc
	} else {
		m := alHead(mods)
		mname := alVecGetOr(m, 0, "")
		mtxt := alVecGetOr(m, 2, "")
		return xarKeyPushModsRev(
			alTail(mods),
			alCons("\n", alCons(mtxt, alCons(":", alCons(alStr(alLen(mtxt)), alCons(":", alCons(mname, alCons(":", alCons(alStr(alLen(mname)), alCons("mod:", acc))))))))),
		)
	}
}

// Pre-encode the shared `"script:<len>:<src>\n" + mods` SHA-256 preimage suffix in one flat `bytes-concat`.
// local
func xarBuildKeyBodyBlob(src string, mods []XarVecRes) string {
	acc0 := []any{"\n", src, ":", alStr(alLen(src)), "script:"}
	return bytesConcat(reverse(xarKeyPushModsRev(mods, acc0)))
}

// Pre-hash the shared `"script:<len>:<src>\n" + mods` payload once into a 64-hex SHA-256 digest so hint and real keys never hash sources twice.
// local
func xarBuildKeyBodySha(src string, mods []XarVecRes) string {
	return xarSha256Hex(xarBuildKeyBodyBlob(src, mods))
}

// Compute an untrusted zero-fork speculative hint key reusing a precomputed 64-hex `body-sha`.
// local
func xarComputeHintKeySha(opts XarOpts, rp1 string, st1 any, rp2 string, st2 any, bodySha string) string {
	fastFp := alCat(rp1, ":", alStr(nth(0, st1)), ":", alStr(nth(1, st1)), ":", alStr(nth(2, st1)), "\n", rp2, ":", alStr(nth(0, st2)), ":", alStr(nth(1, st2)), ":", alStr(nth(2, st2)))
	tier := func() any { if alTruthy(alMapGetOr(opts, "o2", nil)) { return "O2" }; return "O1" }()
	tc := func() any {
		if alTruthy(alMapGetOr(opts, "no-typecheck", nil)) {
			return "no-tc"
		} else if alTruthy(alMapGetOr(opts, "strict-types", nil)) {
			return "strict"
		} else {
			return "tc"
		}
	}()
	caps := alMapGetOr(opts, "caps", nil)
	capsK := func() any { if (caps == nil) { return "-" }; return alCat("=", caps) }()
	ccK := func() any { if alTruthy(alMapGetOr(opts, "check-contracts", nil)) { return "1" }; return "0" }()
	fastK := func() any { if alTruthy(alMapGetOr(opts, "fast", nil)) { return "1" }; return "0" }()
	shakeK := func() any { if alTruthy(alMapGetOr(opts, "shake", nil)) { return "1" }; return "0" }()
	parts := []any{
		"alien-run-hint-v2\n",
		"tier:",
		alStr(alLen(tier)),
		":",
		tier,
		"\n",
		"tc:",
		alStr(alLen(tc)),
		":",
		tc,
		"\n",
		"caps:",
		alStr(alLen(capsK)),
		":",
		capsK,
		"\n",
		"contracts:",
		alStr(alLen(ccK)),
		":",
		ccK,
		"\n",
		"fast:",
		alStr(alLen(fastK)),
		":",
		fastK,
		"\n",
		"shake:",
		alStr(alLen(shakeK)),
		":",
		shakeK,
		"\n",
		"tools:",
		alStr(alLen(fastFp)),
		":",
		fastFp,
		"\n",
		"body:",
		bodySha,
		"\n",
	}
	return xarSha256Hex(bytesConcat(parts))
}

// Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
func xarComputeHintKey(opts XarOpts, rp1 string, st1 any, rp2 string, st2 any, src string, mods []XarVecRes) string {
	return xarComputeHintKeySha(opts, rp1, st1, rp2, st2, xarBuildKeyBodySha(src, mods))
}

// Compute the alien-run-v4 SHA-256 hex cache key reusing a precomputed 64-hex `body-sha` (eliminating duplicate source hashing on warm hits).
// local
func xarComputeCacheKeySha(opts XarOpts, toolFp string, bodySha string) string {
	tier := func() any { if alTruthy(alMapGetOr(opts, "o2", nil)) { return "O2" }; return "O1" }()
	tc := func() any {
		if alTruthy(alMapGetOr(opts, "no-typecheck", nil)) {
			return "no-tc"
		} else if alTruthy(alMapGetOr(opts, "strict-types", nil)) {
			return "strict"
		} else {
			return "tc"
		}
	}()
	caps := alMapGetOr(opts, "caps", nil)
	capsK := func() any { if (caps == nil) { return "-" }; return alCat("=", caps) }()
	ccK := func() any { if alTruthy(alMapGetOr(opts, "check-contracts", nil)) { return "1" }; return "0" }()
	fastK := func() any { if alTruthy(alMapGetOr(opts, "fast", nil)) { return "1" }; return "0" }()
	shakeK := func() any { if alTruthy(alMapGetOr(opts, "shake", nil)) { return "1" }; return "0" }()
	parts := []any{
		"alien-run-v4\n",
		"tier:",
		alStr(alLen(tier)),
		":",
		tier,
		"\n",
		"tc:",
		alStr(alLen(tc)),
		":",
		tc,
		"\n",
		"caps:",
		alStr(alLen(capsK)),
		":",
		capsK,
		"\n",
		"contracts:",
		alStr(alLen(ccK)),
		":",
		ccK,
		"\n",
		"fast:",
		alStr(alLen(fastK)),
		":",
		fastK,
		"\n",
		"shake:",
		alStr(alLen(shakeK)),
		":",
		shakeK,
		"\n",
		"tools:",
		alStr(alLen(toolFp)),
		":",
		toolFp,
		"\n",
		"body:",
		bodySha,
		"\n",
	}
	return xarSha256Hex(bytesConcat(parts))
}

// Compute the alien-run-v4 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
func xarComputeCacheKey(opts XarOpts, toolFp string, src string, mods []XarVecRes) string {
	return xarComputeCacheKeySha(opts, toolFp, xarBuildKeyBodySha(src, mods))
}

