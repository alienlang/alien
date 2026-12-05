// [Alien pure view (go) | 222 fns, 0 structs | 92 effectful]
// effects: sys-exec=35, io=6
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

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
	return alAnd(
		stringp(s),
		func() any {
			return alAnd((alLen(s) == 64), func() any { return xarStrAllBytesLoop(s, 0, 64, xarHexCharP) })
		},
	)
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
	return alAnd(
		stringp(s),
		func() any {
			return alAnd((alLen(s) > 0), func() any { return xarStrAllBytesLoop(s, 0, alLen(s), xarDigitByteP) })
		},
	)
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
	return alAnd(
		(xarTryLstat("/proc/self") == nil),
		func() any {
			return xarRegularFileP("/System/Library/CoreServices/SystemVersion.plist")
		},
	)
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
// runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %Y %Z %s %f %A), `cm_d` applies a directory mode
// clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
// mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
func xarShPortableFns() string {
	return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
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

// Return the first regular, executable path from a candidate list, canonicalizing hits via zero-fork xar-realpath.
// !caps: (!fs-ro !exec !try)
func xarProbeExec(paths XarStrList, mnts any) any {
	if (paths == nil) {
		return nil
	} else {
		p := alHead(paths)
		if ((!(p == nil)) && (alLen(p) > 0) && alTruthy(xarExecOkP(p, mnts))) {
			rp := xarRealpath(p)
			if (!(rp == nil)) {
				return rp
			} else {
				return p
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
	return alAnd(
		(p >= 0),
		func() any {
			return alAnd(
				(alWrap((p + 6)) <= n),
				func() any {
					return alOr(
						xarImportAtP(s, p, n),
						func() any {
							return xarFindImportLoop(s, alWrap((p + 1)), n, initial)
						},
					)
				},
			)
		},
	)
}

// Fall back to AST scanning on any case of `import` or a possible escaped symbol.
func xarMayHaveImportP(s any) bool {
	return alAnd(
		(!(s == nil)),
		func() any {
			return alOr(
				(bytesFindByte(s, 0, 124) >= 0),
				func() any {
					return alOr(
						(bytesFindByte(s, 0, 92) >= 0),
						func() any {
							return func() any {
								n := alLen(s)
								return alOr(xarFindImportLoop(s, 0, n, 105), func() any { return xarFindImportLoop(s, 0, n, 73) })
							}()
						},
					)
				},
			)
		},
	)
}

// Check whether a byte is a valid leading character of a module segment (letter or underscore).
func xarModSegStartP(c int64) bool {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
func xarModSegCharP(c int64) bool {
	return alOr(xarModSegStartP(c), func() any { return (((c >= 48) && (c <= 57)) || (c == 45)) })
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

// Split a module name like 'exp.sh' into relative directory and filename segments.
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

// Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
// !caps: (!fs-ro !try)
func xarProbeOneModRoot(root any, segs XarStrList) XarTagResult {
	if ((root == nil) || (alLen(root) == 0)) {
		return alCons(alSym("missing"), nil)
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
				return xarProbeModSegsLoop(clean, segs)
			}
		}
	}
}

// Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
// !caps: (!fs-ro !try)
func xarProbeModRoots(entryDir string, libDir any, segs XarStrList) XarTagResult {
	if alTruthy(xarHasBadCtrlP(entryDir)) {
		return alCons(alSym("sec"), alCat("Security error: invalid search root: ", entryDir))
	} else if ((!(libDir == nil)) && alTruthy(xarHasBadCtrlP(libDir))) {
		return alCons(alSym("sec"), alCat("Security error: invalid search root: ", libDir))
	} else {
		r1 := xarProbeOneModRoot(entryDir, segs)
		if (!(alEq(alHead(r1), alSym("missing")))) {
			return r1
		} else if (!(libDir == nil)) {
			return xarProbeOneModRoot(libDir, segs)
		} else {
			return alCons(alSym("missing"), nil)
		}
	}
}

// Locate an imported module file by probing the script's directory first and --lib-dir second.
// !caps: (!fs-ro !try)
func xarFindModFile(modName string, entryDir string, libDir any) XarTagResult {
	if (!alTruthy(xarValidModNameP(modName))) {
		return alCons(alSym("err"), alCat("Security error: invalid module name: ", modName))
	} else {
		segs := xarSplitModSegs(modName)
		r := xarProbeModRoots(entryDir, libDir, segs)
		if alEq(alHead(r), alSym("ok")) {
			return r
		} else if alEq(alHead(r), alSym("sec")) {
			return alCons(alSym("err"), alTail(r))
		} else if (!(libDir == nil)) {
			return alCons(alSym("err"), alCat("Module error: module '", modName, "' not found in ", entryDir, " or ", libDir))
		} else {
			return alCons(alSym("err"), alCat("Module error: module '", modName, "' not found in ", entryDir))
		}
	}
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
						end := xarRawSkipBalanced(txt, hend, n, 1, nil)
						if (end < 0) {
							return alSym("fallback"), n, seenImps, impsRev
						} else if alEq(xarParseOneSym(txt, hp, hend), alSym("import")) {
							st, a, b := xarCheckRawImport(txt, p, end, curMod, seenImps, impsRev)
							if alEq(st, alSym("ok")) {
								return xarFastScanModChildren(txt, end, n, curMod, a, b)
							} else {
								return st, a, b, nil
							}
						} else {
							return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev)
						}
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
					isImp := alAnd((alWrap((hend - hp)) == 6), func() any { return xarImportAtP(txt, hp, n) })
					end := xarRawSkipBalanced(txt, hend, n, 1, nil)
					if (end < 0) {
						return alSym("fallback"), n, seenImps, impsRev
					} else if alTruthy(isImp) {
						st, a, b := xarCheckRawImport(txt, p, end, curMod, seenImps, impsRev)
						if alEq(st, alSym("ok")) {
							return xarFastScanModChildren(txt, end, n, curMod, a, b)
						} else {
							return st, a, b, nil
						}
					} else {
						return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev)
					}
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
						hsym := xarParseOneSym(txt, hp, hend)
						if alEq(hsym, alSym("import")) {
							end := xarRawSkipBalanced(txt, hend, n, 1, nil)
							if (end < 0) {
								return alSym("fallback"), nil, nil
							} else {
								st, a, b := xarCheckRawImport(txt, p, end, nil, seenImps, impsRev)
								if alEq(st, alSym("ok")) {
									return xarFastScanTop(txt, end, n, inlines, a, b)
								} else {
									return st, a, nil
								}
							}
						} else if alEq(hsym, alSym("module")) {
							np := xarRawSkipWs(txt, hend, n)
							if (np >= n) {
								return alSym("fallback"), nil, nil
							} else if (alAt(txt, np) == 41) {
								return xarFastScanTop(txt, alWrap((np + 1)), n, inlines, seenImps, impsRev)
							} else {
								nend := xarRawSkipDatum(txt, np, n)
								nc := alAt(txt, np)
								if ((nend < 0) || ((alWrap((nend - np)) == 1) && (nc == 46))) {
									return alSym("fallback"), nil, nil
								} else {
									msym := func() any { if ((nc == 40) || (nc == 34) || (nc == 39) || (nc == 96) || (nc == 44)) { return nil }; return xarParseOneSym(txt, np, nend) }()
									mname := func() any { if (msym == nil) { return nil }; return alStr(msym) }()
									in2 := func() any { if (mname == nil) { return inlines }; return alPut(inlines, mname, true) }()
									st, mend, s2, ir2 := xarFastScanModChildren(txt, nend, n, mname, seenImps, impsRev)
									if alEq(st, alSym("ok")) {
										return xarFastScanTop(txt, mend, n, in2, s2, ir2)
									} else {
										return st, mend, nil
									}
								}
							}
						} else {
							end := xarRawSkipBalanced(txt, hend, n, 1, nil)
							if (end < 0) {
								return alSym("fallback"), nil, nil
							} else {
								return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev)
							}
						}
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
					if ((hlen == 6) && alTruthy(xarImportAtP(txt, hp, n))) {
						end := xarRawSkipBalanced(txt, hend, n, 1, nil)
						if (end < 0) {
							return alSym("fallback"), nil, nil
						} else {
							st, a, b := xarCheckRawImport(txt, p, end, nil, seenImps, impsRev)
							if alEq(st, alSym("ok")) {
								return xarFastScanTop(txt, end, n, inlines, a, b)
							} else {
								return st, a, nil
							}
						}
					} else if ((hlen == 6) && alTruthy(xarModuleAtP(txt, hp, n))) {
						np := xarRawSkipWs(txt, hend, n)
						if (np >= n) {
							return alSym("fallback"), nil, nil
						} else if (alAt(txt, np) == 41) {
							return xarFastScanTop(txt, alWrap((np + 1)), n, inlines, seenImps, impsRev)
						} else {
							nend := xarRawSkipDatum(txt, np, n)
							nc := alAt(txt, np)
							if ((nend < 0) || ((alWrap((nend - np)) == 1) && (nc == 46))) {
								return alSym("fallback"), nil, nil
							} else {
								msym := func() any { if ((nc == 40) || (nc == 34) || (nc == 39) || (nc == 96) || (nc == 44)) { return nil }; return xarParseOneSym(txt, np, nend) }()
								mname := func() any { if (msym == nil) { return nil }; return alStr(msym) }()
								in2 := func() any { if (mname == nil) { return inlines }; return alPut(inlines, mname, true) }()
								st, mend, s2, ir2 := xarFastScanModChildren(txt, nend, n, mname, seenImps, impsRev)
								if alEq(st, alSym("ok")) {
									return xarFastScanTop(txt, mend, n, in2, s2, ir2)
								} else {
									return st, mend, nil
								}
							}
						}
					} else {
						end := xarRawSkipBalanced(txt, hend, n, 1, nil)
						if (end < 0) {
							return alSym("fallback"), nil, nil
						} else {
							return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev)
						}
					}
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

// Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
// !caps: (!fs-ro !try)
func xarResolveDfsLoop(stack []any, visiting XarStrSet, active XarStrList, visited XarStrSet, cnt int64, orderedRev []XarVecRes, entryDir string, libDir any) XarResult {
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
			return xarResolveDfsLoop(
				rem,
				alDel(visiting, mname),
				alTail(active),
				alPut(visited, mname, true),
				cnt,
				alCons([]any{mname, mpath, mtxt}, orderedRev),
				entryDir,
				libDir,
			)
		} else {
			depth := nth(2, fr)
			if alHas(visited, mname) {
				return xarResolveDfsLoop(rem, visiting, active, visited, cnt, orderedRev, entryDir, libDir)
			} else if alHas(visiting, mname) {
				return alCons(nil, alCat("Module error: circular import detected: ", xarFormatCycleLoop(active, mname, []any{mname})))
			} else if (depth > 64) {
				return alCons(nil, "Module error: import recursion depth exceeds limit (64)")
			} else if (cnt >= 256) {
				return alCons(nil, "Module error: resolved module count exceeds limit (256)")
			} else {
				return xarLetErrWith(
					e(alCons(nil, e)),
					(mpath(xarFindModFile(mname, entryDir, libDir)))(),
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
								return xarResolveDfsLoop(
									st2,
									alPut(visiting, mname, true),
									alCons(mname, active),
									visited,
									alWrap((cnt + 1)),
									orderedRev,
									entryDir,
									libDir,
								)
							}
						}(),
					),
				)
			}
		}
	}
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
		return alAnd(
			pairp(f),
			func() any {
				return alAnd(
					alOr(xarInertHeadP(alHead(f)), func() any { return alEq(alHead(f), alSym("import")) }),
					func() any {
						return xarInertFormsP(alTail(forms))
					},
				)
			},
		)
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
		return alOr(
			(pairp(f) && (!(xarDefKind(alHead(f)) == nil)) && alEqual(xarDefName(f), "xa-cli-main")),
			func() any {
				return xarModDefinesCliP(alTail(forms))
			},
		)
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
		return alAnd(
			alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok")),
			func() any {
				return alAnd(
					xarModsFormsInertP(alVecGetOr(r, 1, nil)),
					func() any {
						return xarModsInertP(alTail(mods))
					},
				)
			},
		)
	}
}

// True when a module file's top-level forms are declarations, imports, or `(module name ...)` forms of declarations.
// local
func xarModsFormsInertP(forms any) bool {
	if (!pairp(forms)) {
		return (forms == nil)
	} else {
		f := alHead(forms)
		return alAnd(
			pairp(f),
			func() any {
				return alAnd(
					alOr(
						xarInertHeadP(alHead(f)),
						func() any {
							return alOr(
								alEq(alHead(f), alSym("import")),
								func() any {
									return alAnd(
										alEq(alHead(f), alSym("module")),
										func() any {
											return alAnd(pairp(alTail(f)), func() any { return xarInertFormsP(alTail(alTail(f))) })
										},
									)
								},
							)
						},
					),
					func() any {
						return xarModsFormsInertP(alTail(forms))
					},
				)
			},
		)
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

// Compute an untrusted zero-fork speculative hint key reusing a pre-built script+mods payload blob.
// local
func xarComputeHintKeyBlob(opts XarOpts, rp1 string, st1 any, rp2 string, st2 any, bodyBlob string) string {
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
		"alien-run-hint-v1\n",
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
		bodyBlob,
	}
	return xarSha256Hex(bytesConcat(parts))
}

// Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
func xarComputeHintKey(opts XarOpts, rp1 string, st1 any, rp2 string, st2 any, src string, mods []XarVecRes) string {
	return xarComputeHintKeyBlob(opts, rp1, st1, rp2, st2, xarBuildKeyBodyBlob(src, mods))
}

// Compute the alien-run-v3 SHA-256 hex cache key reusing a pre-built script+mods payload blob (v3 retires v2
// entries, which predate the entrypoint check and could cache a silently no-op entrypoint-less binary).
// local
func xarComputeCacheKeyBlob(opts XarOpts, toolFp string, bodyBlob string) string {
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
		"alien-run-v3\n",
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
		bodyBlob,
	}
	return xarSha256Hex(bytesConcat(parts))
}

// Compute the alien-run-v3 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
func xarComputeCacheKey(opts XarOpts, toolFp string, src string, mods []XarVecRes) string {
	return xarComputeCacheKeyBlob(opts, toolFp, xarBuildKeyBodyBlob(src, mods))
}

// Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer.
// !caps: !exec
func xarEnsureCacheDirSlow(dir string) XarResult {
	shCmd := alCat("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; ", "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; ", xarShPortableFns(), "chk_pfx() { ", "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; ", "done; return 0; }; ", "chk_pfx \"$d\" || exit 2; ", "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; ", "need_purge=0; me=$(id -u) || exit 1; ", "if [ -e \"$d\" ]; then ", "[ -d \"$d\" ] || exit 3; ", "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; ", "[ \"$ow\" = \"$me\" ] || exit 4; ", "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "else ", "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "need_purge=1; ", "fi; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; ", "sent=\"$d/.alien-run-v2-owner\"; ", "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; ", "if [ \"$need_purge\" = 1 ]; then ", "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; ", "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; ", "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; ", "done; set -f; ", "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; ", "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; ", "fi; ", "readlink -f -- \"$d\"")
	ex := sysExec(xarSafeShArgv(shCmd, []any{"_", dir}), "")
	rc := nth(0, ex)
	out := xarStripOneNl(nth(1, ex))
	if ((rc == 0) && alTruthy(xarAbsPathP(out))) {
		return alCons(true, out)
	} else if (rc == 2) {
		return alCons(nil, alCat("Security error: refusing symlinked cache directory: ", func() any { if (alLen(out) > 0) { return out }; return dir }()))
	} else if (rc == 3) {
		return alCons(nil, alCat("cache directory path is not a directory: ", dir))
	} else if (rc == 4) {
		return alCons(nil, alCat("Security error: cache directory not owned by current user: ", dir))
	} else if (rc == 5) {
		return alCons(nil, alCat("Security error: failed to enforce mode 0700 on cache directory: ", dir))
	} else if (rc == 6) {
		return alCons(nil, alCat("failed to create cache directory: ", dir))
	} else {
		return alCons(nil, alCat("failed to validate cache directory: ", dir))
	}
}

// Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount.
// !caps: (!fs-ro !exec !try)
func xarCacheSentinelOkP(canonDir string, procSt XarVecRes, mnts any) bool {
	if (!(alTruthy(alVecGetOr(procSt, 2, nil)) && alTruthy(xarPosixDacMountP(mnts, canonDir)))) {
		return nil
	} else {
		uidStr := alVecGetOr(procSt, 1, "")
		sent := xarPathJoin(canonDir, ".alien-run-v2-owner")
		st1 := sysLstat(sent)
		if (!(alTruthy(xarRegStatP(st1)) && ((nth(2, st1) & 4095) == 384))) {
			return nil
		} else {
			bs := xarStatBatch(nil, []any{canonDir, sent})
			if ((alHead(bs) == nil) ||
				(!(alTruthy(xarStatRecDir0700P(nth(0, alTail(bs)), uidStr)))) ||
				(!(alTruthy(xarStatRecRegP(nth(1, alTail(bs)), uidStr, 384))))) {
				return nil
			} else {
				sr := xarTryMmapFile(sent)
				if (alHead(sr) == nil) {
					return nil
				} else {
					st2 := sysLstat(sent)
					return (alEqual(st1, st2) && alEqual(xarTrim(alTail(sr)), uidStr))
				}
			}
		}
	}
}

// Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel.
// !caps: (!fs-ro !exec !try)
func xarEnsureCacheDir(dir any, procEnv any, procSt XarVecRes, mnts any) XarResult {
	if ((dir == nil) || (alLen(dir) == 0) || alTruthy(xarHasBadCtrlP(dir))) {
		return alCons(nil, "invalid cache directory path")
	} else {
		shit := xarPathSymlinkHit(dir, procEnv)
		if (!(shit == nil)) {
			return alCons(nil, alCat("Security error: refusing symlinked cache directory: ", shit))
		} else {
			clean := xarStripTrailingSlashes(dir, alLen(dir))
			st := sysLstat(clean)
			if (alTruthy(xarDirStatP(st)) &&
				((nth(2, st) & 4095) == 448) &&
				alTruthy(alVecGetOr(procSt, 2, nil))) {
				rp := xarRealpath(clean)
				if ((!(rp == nil)) && alTruthy(xarCacheSentinelOkP(rp, procSt, mnts))) {
					return alCons(true, rp)
				} else {
					return xarEnsureCacheDirSlow(dir)
				}
			} else {
				return xarEnsureCacheDirSlow(dir)
			}
		}
	}
}

// Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks).
// !caps: !exec
func xarDefaultTmpCache(procEnv any, procSt XarVecRes) XarResult {
	if (alTruthy(alVecGetOr(procSt, 0, nil)) && (!(alVecGetOr(procSt, 1, nil) == nil))) {
		tdRaw := xarGetenv(procEnv, "TMPDIR")
		td := func() any { if ((!(tdRaw == nil)) && (alLen(tdRaw) > 0)) { return tdRaw }; return "/tmp" }()
		return alCons(true, alCat(td, "/alien-script-cache-", alVecGetOr(procSt, 1, "")))
	} else {
		ex := sysExec(
			xarSafeShArgv(
				"IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"",
				nil,
			),
			"",
		)
		out := nth(1, ex)
		if ((nth(0, ex) == 0) && (alLen(out) > 0)) {
			return alCons(true, out)
		} else {
			return alCons(nil, "failed to determine default temporary cache directory")
		}
	}
}

// Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
// !caps: (!fs-ro !exec !try)
func xarResolveCacheDir(explicit any, repoRoot any, procEnv any, procSt XarVecRes, mnts any) XarResult {
	if (!(explicit == nil)) {
		return xarEnsureCacheDir(explicit, procEnv, procSt, mnts)
	} else {
		envC := xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE")
		if ((!(envC == nil)) && (alLen(envC) > 0)) {
			return xarEnsureCacheDir(envC, procEnv, procSt, mnts)
		} else if (!(repoRoot == nil)) {
			repoC := xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts")
			r := xarEnsureCacheDir(repoC, procEnv, procSt, mnts)
			if alTruthy(alHead(r)) {
				return r
			} else if alTruthy(xarStrContainsP(alTail(r), "Security error")) {
				return r
			} else {
				return xarLetOk(
					(tmpC(xarDefaultTmpCache(procEnv, procSt)))(),
					xarEnsureCacheDir(tmpC, procEnv, procSt, mnts),
				)
			}
		} else {
			return xarLetOk(
				(tmpC(xarDefaultTmpCache(procEnv, procSt)))(),
				xarEnsureCacheDir(tmpC, procEnv, procSt, mnts),
			)
		}
	}
}

// Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1.
// !caps: !exec
func xarCacheCheckOwnersSlow(cacheDir string, entry string, sidecar string) bool {
	shCmd := alCat("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; ", xarShPortableFns(), "me=$(id -u) || exit 1; ", "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; ", "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; ", "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0")
	ex := sysExec(xarSafeShArgv(shCmd, []any{"_", cacheDir, entry, sidecar}), "")
	return (nth(0, ex) == 0)
}

// Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity.
// !caps: (!fs-ro !exec !try)
func xarCacheCheck(cacheDir string, key string, procSt XarVecRes, mnts any) any {
	entry := xarPathJoin(cacheDir, alCat("script-", key))
	sidecar := alCat(entry, ".sha256")
	stDir := sysLstat(cacheDir)
	stBin := sysLstat(entry)
	stSha := sysLstat(sidecar)
	if (!(alTruthy(xarDirStatP(stDir)) &&
		((nth(2, stDir) & 4095) == 448) &&
		alTruthy(xarRegStatP(stBin)) &&
		((nth(2, stBin) & 4095) == 448) &&
		alTruthy(xarRegStatP(stSha)) &&
		((nth(2, stSha) & 4095) == 384))) {
		return nil
	} else {
		ownOk := func() any {
			if (alTruthy(alVecGetOr(procSt, 2, nil)) && alTruthy(xarPosixDacMountP(mnts, cacheDir))) {
				uidStr := alVecGetOr(procSt, 1, "")
				bs := xarStatBatch(nil, []any{cacheDir, entry, sidecar})
				return alAnd(
					alHead(bs),
					func() any {
						return alAnd(
							xarStatRecDir0700P(nth(0, alTail(bs)), uidStr),
							func() any {
								return alAnd(
									xarStatRecRegP(nth(1, alTail(bs)), uidStr, 448),
									func() any {
										return xarStatRecRegP(nth(2, alTail(bs)), uidStr, 384)
									},
								)
							},
						)
					},
				)
			} else {
				return xarCacheCheckOwnersSlow(cacheDir, entry, sidecar)
			}
		}()
		if (!alTruthy(ownOk)) {
			return nil
		} else {
			sr := xarTryMmapFile(sidecar)
			if ((alHead(sr) == nil) || (!(alEqual(stSha, sysLstat(sidecar))))) {
				return nil
			} else {
				want := xarTrim(alTail(sr))
				if (!alTruthy(xarHex64P(want))) {
					return nil
				} else {
					br := xarTryMmapFile(entry)
					if ((alHead(br) == nil) || (!(alEqual(stBin, sysLstat(entry))))) {
						return nil
					} else if alEqual(want, xarSha256Hex(alTail(br))) {
						return alCons(true, entry)
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags.
func xarBuildAlienCmd(cli string, compiler string, libDir any, opts XarOpts, scriptPath string, outBin string) XarStrList {
	p0 := []any{cli, "--compiler", compiler}
	p1 := func() any { if (!(libDir == nil)) { return append(p0, []any{"--lib-dir", libDir}) }; return p0 }()
	p2 := func() any { if alTruthy(alMapGetOr(opts, "o2", nil)) { return append(p1, []any{"-O2"}) }; return p1 }()
	p3 := func() any {
		if alTruthy(alMapGetOr(opts, "no-typecheck", nil)) {
			return append(p2, []any{"--no-typecheck"})
		} else if alTruthy(alMapGetOr(opts, "strict-types", nil)) {
			return append(p2, []any{"--strict-types"})
		} else {
			return p2
		}
	}()
	caps := alMapGetOr(opts, "caps", nil)
	p4 := func() any { if (!(caps == nil)) { return append(p3, []any{"--caps", caps}) }; return p3 }()
	p5 := func() any { if alTruthy(alMapGetOr(opts, "check-contracts", nil)) { return append(p4, []any{"--check-contracts"}) }; return p4 }()
	p6 := func() any { if alTruthy(alMapGetOr(opts, "fast", nil)) { return append(p5, []any{"--fast"}) }; return p5 }()
	p7 := func() any { if alTruthy(alMapGetOr(opts, "shake", nil)) { return append(p6, []any{"--shake"}) }; return p6 }()
	safeScript := func() any {
		if (alTruthy(xarStartsWithDashP(scriptPath)) &&
			(xarLastSlash(scriptPath, alWrap((alLen(scriptPath) - 1))) < 0)) {
			return alCat("./", scriptPath)
		} else {
			return scriptPath
		}
	}()
	return append(p7, []any{"--file", safeScript, "--bin", outBin})
}

// Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
// !caps: !exec
func xarCompileToBin(cli string, compiler string, libDir any, opts XarOpts, scriptPath string, outBin string) XarVecRes {
	cmd := xarBuildAlienCmd(cli, compiler, libDir, opts, scriptPath, outBin)
	argv := xarShellArgv(append([]any{"exec \"$@\"", "_"}, cmd))
	ex := sysExec(argv, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	if (rc == 0) {
		return []any{alSym("ok"), nil}
	} else {
		return []any{alSym("err"), xarNormRc(rc), out, err}
	}
}

// Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod.
// !caps: (!fs-ro !exec)
func xarEnsureFileMode(path string, wantMode int64, octStr string) bool {
	st := sysLstat(path)
	if (!alTruthy(xarRegStatP(st))) {
		return nil
	} else if ((nth(2, st) & 4095) == wantMode) {
		return true
	} else if (!(nth(0, sysExec([]any{"chmod", "--", octStr, path}, "")) == 0)) {
		return nil
	} else {
		st2 := sysLstat(path)
		return alAnd(xarRegStatP(st2), func() any { return ((nth(2, st2) & 4095) == wantMode) })
	}
}

// Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir.
// !caps: (!fs !exec !try)
func xarPublishHintInStage(stageDir string, cacheDir string, hintKey any, fullKey string) any {
	if ((hintKey == nil) || (alLen(hintKey) == 0)) {
		return nil
	} else {
		stagedHint := xarPathJoin(stageDir, "script.hint")
		hintPath := xarPathJoin(cacheDir, alCat(".hint-", hintKey))
		wh := xaTry(
			func() any {
				return bytesWriteFile(alCat(fullKey, "\n"), stagedHint, 384)
			},
		)
		if (alEq(alVecGetOr(wh, 0, alSym("err")), alSym("ok")) &&
			alTruthy(xarEnsureFileMode(stagedHint, 384, "00600"))) {
			_r := xaTry(
				func() any {
					return sysRename(stagedHint, hintPath)
				},
			)
			return nil
		} else {
			return nil
		}
	}
}

// Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking.
// !caps: (!io !fs !try)
func xarRefreshHintBestEffort(cacheDir string, hintKey any, fullKey string) any {
	if ((hintKey == nil) || (alLen(hintKey) == 0)) {
		return nil
	} else {
		hintPath := xarPathJoin(cacheDir, alCat(".hint-", hintKey))
		tmpPath := xarPathJoin(cacheDir, alCat(".tmp.hint-", alStr(sysTimeNs())))
		wh := xaTry(
			func() any {
				return bytesWriteFile(alCat(fullKey, "\n"), tmpPath, 384)
			},
		)
		if alEq(alVecGetOr(wh, 0, alSym("err")), alSym("ok")) {
			st := sysLstat(tmpPath)
			if (alTruthy(xarRegStatP(st)) && ((nth(2, st) & 4095) == 384)) {
				rn := xaTry(
					func() any {
						return sysRename(tmpPath, hintPath)
					},
				)
				if (alEq(alVecGetOr(rn, 0, alSym("err")), alSym("ok")) && alTruthy(alVecGetOr(rn, 1, nil))) {
					return nil
				} else {
					_u := xaTry(
						func() any {
							return sysUnlink(tmpPath)
						},
					)
					return nil
				}
			} else {
				_u := xaTry(
					func() any {
						return sysUnlink(tmpPath)
					},
				)
				return nil
			}
		} else {
			return nil
		}
	}
}

// True when the script and every transitively imported module still hash to key after compilation, proving the
// compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
// local
// !caps: (!fs-ro !try)
func xarSourcesStillMatchP(key string, opts XarOpts, toolFp string, scriptPath string, libDir any) bool {
	dr := xarCollectScriptDeps(scriptPath, libDir)
	return alAnd(
		alHead(dr),
		func() any {
			return alEqual(xarComputeCacheKey(opts, toolFp, alVecGetOr(alTail(dr), 0, ""), alVecGetOr(alTail(dr), 1, nil)), key)
		},
	)
}

// True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps).
// local
func xarStaleTempNameP(name string) bool {
	return alAnd(
		(alLen(name) > 5),
		func() any {
			return alAnd(
				stringEqAt(name, 0, ".tmp."),
				func() any {
					return alOr(
						stringEqAt(name, 5, "stage."),
						func() any {
							return alOr(stringEqAt(name, 5, "hint-"), func() any { return stringEqAt(name, 5, "owner.") })
						},
					)
				},
			)
		},
	)
}

// Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long).
// local
// !caps: (!fs !exec !try)
func xarSweepStaleLoop(cacheDir string, names XarStrList, nowSec int64) any {
	if (names == nil) {
		return nil
	} else {
		nm := alHead(names)
		if (!alTruthy(xarStaleTempNameP(nm))) {
			return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
		} else {
			p := xarPathJoin(cacheDir, nm)
			st := xarTryLstat(p)
			if ((st == nil) || (!((nth(1, st) + 86400) < nowSec))) {
				return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
			} else if alTruthy(xarDirStatP(st)) {
				xarRmTempDir(p)
				return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
			} else {
				_u := xaTry(
					func() any {
						return sysUnlink(p)
					},
				)
				return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
			}
		}
	}
}

// Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir.
// local
// !caps: (!fs !exec !try)
func xarSweepStaleTemps(cacheDir string, stageDir string) any {
	st := xarTryLstat(stageDir)
	r := xaTry(
		func() any {
			return sysReaddir(cacheDir)
		},
	)
	if (alTruthy(xarDirStatP(st)) && alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok"))) {
		return xarSweepStaleLoop(cacheDir, alVecGetOr(r, 1, nil), nth(1, st))
	} else {
		return nil
	}
}

// Compile script into a private staging directory inside cache-dir and atomically publish sidecar, binary, and optional
// hint; returns #(changed) without publishing when a source changed while compiling, so the caller re-hashes and retries.
// !caps: (!fs !exec !try)
func xarCacheCompileStore(cacheDir string, key string, hintKey any, cli string, compiler string, libDir any, opts XarOpts, scriptPath string, toolFp string) XarVecRes {
	return xarLetOkWith(
		e([]any{alSym("sys-err"), e}),
		(stageDir(xarMktempDirIn(cacheDir, ".tmp.stage")))(),
		func() any {
			_sw := xarSweepStaleTemps(cacheDir, stageDir)
			stagedBin := xarPathJoin(stageDir, "script")
			stagedSha := xarPathJoin(stageDir, "script.sha256")
			entry := xarPathJoin(cacheDir, alCat("script-", key))
			sidecar := alCat(entry, ".sha256")
			cres := xarCompileToBin(cli, compiler, libDir, opts, scriptPath, stagedBin)
			if (!(alEq(alVecGetOr(cres, 0, alSym("err")), alSym("ok")))) {
				xarRmTempDir(stageDir)
				return cres
			} else if (!(alTruthy(xarSourcesStillMatchP(key, opts, toolFp, scriptPath, libDir)))) {
				xarRmTempDir(stageDir)
				return []any{alSym("changed"), nil}
			} else {
				return xarCachePublishStaged(stageDir, stagedBin, stagedSha, entry, sidecar, cacheDir, hintKey, key)
			}
		}(),
	)
}

// Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames.
// local
// !caps: (!fs !exec !try)
func xarCachePublishStaged(stageDir string, stagedBin string, stagedSha string, entry string, sidecar string, cacheDir string, hintKey any, key string) XarVecRes {
	if (!alTruthy(xarRegularFileP(stagedBin))) {
		xarRmTempDir(stageDir)
		return []any{alSym("sys-err"), "compiler succeeded but produced no binary"}
	} else if (!(alTruthy(xarEnsureFileMode(stagedBin, 448, "0700")))) {
		xarRmTempDir(stageDir)
		return []any{alSym("sys-err"), "failed to chmod 0700 staged script binary"}
	} else {
		br := xarTryMmapFile(stagedBin)
		if (alHead(br) == nil) {
			xarRmTempDir(stageDir)
			return []any{alSym("sys-err"), alTail(br)}
		} else {
			bsha := xarSha256Hex(alTail(br))
			wr := xaTry(
				func() any {
					return bytesWriteFile(alCat(bsha, "\n"), stagedSha, 384)
				},
			)
			if (!(alEq(alVecGetOr(wr, 0, alSym("err")), alSym("ok")))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to write cache sha256 sidecar"}
			} else if (!(alTruthy(xarEnsureFileMode(stagedSha, 384, "0600")))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"}
			} else if (!(alTruthy(sysRename(stagedSha, sidecar)))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to publish cache sha256 sidecar"}
			} else if (!(alTruthy(sysRename(stagedBin, entry)))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to publish cached script binary"}
			} else {
				xarPublishHintInStage(stageDir, cacheDir, hintKey, key)
				xarRmTempDir(stageDir)
				return []any{alSym("ok"), entry}
			}
		}
	}
}

// Shield an executable path containing '=' from env's NAME=VALUE argument parser.
// local
// !caps: (!fs-ro !try)
func xarEqualsSafeArgv(exe string, args XarStrList) XarStrList {
	niceBin := func() any {
		if (alTruthy(xarRegularFileP("/usr/bin/nice")) && alTruthy(xarExecutableP("/usr/bin/nice"))) {
			return "/usr/bin/nice"
		} else if (alTruthy(xarRegularFileP("/bin/nice")) && alTruthy(xarExecutableP("/bin/nice"))) {
			return "/bin/nice"
		} else {
			return nil
		}
	}()
	if alTruthy(niceBin) {
		return alCons(niceBin, alCons("-n", alCons("0", alCons("--", alCons(exe, args)))))
	} else {
		return alCons("/bin/sh", alCons("-c", alCons("exec -- \"$@\"", alCons("_", alCons(exe, args)))))
	}
}

// Resolve the source label and launch the compiled script without interpreting its path or modifying its options.
// !caps: (!fs-ro !try)
func xarBuildExecArgv(binPath string, scriptPath string, scriptArgs XarStrList) XarStrList {
	absScript := xarRealpath(scriptPath)
	haveScript := ((!(absScript == nil)) && (!alTruthy(xarHasBadCtrlP(absScript))))
	safeBin := func() any { if alTruthy(xarAbsPathP(binPath)) { return binPath }; return alCat("./", binPath) }()
	envBin := func() any {
		if alTruthy(xarRegularFileP("/usr/bin/env")) {
			return "/usr/bin/env"
		} else if alTruthy(xarRegularFileP("/bin/env")) {
			return "/bin/env"
		} else {
			return nil
		}
	}()
	envCmd := func() any { if (alTruthy(envBin) && (stringFind(safeBin, "=", 0) >= 0)) { return xarEqualsSafeArgv(safeBin, scriptArgs) }; return alCons(safeBin, scriptArgs) }()
	if (alTruthy(haveScript) && alTruthy(envBin)) {
		return alCons(envBin, alCons("--", alCons(alCat("ALIEN_SCRIPT_PATH=", absScript), envCmd)))
	} else if alTruthy(haveScript) {
		return alCons("/bin/sh", alCons("-c", alCons("ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"", alCons("_", alCons(absScript, alCons(safeBin, scriptArgs))))))
	} else if alTruthy(envBin) {
		return alCons(envBin, alCons("-u", alCons("ALIEN_SCRIPT_PATH", alCons("--", envCmd))))
	} else {
		return alCons("/bin/sh", alCons("-c", alCons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", alCons("_", alCons(safeBin, scriptArgs)))))
	}
}

// Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code.
// !caps: (!io !fs-ro !exec !try)
func xarRunCompiled(binPath string, scriptPath string, scriptArgs XarStrList) int64 {
	cmd := xarBuildExecArgv(binPath, scriptPath, scriptArgs)
	ex := sysExec(cmd, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	xarForwardIo(out, err)
	return xarNormRc(rc)
}

// Emit compiler diagnostics on failed script compilation and return its normalized exit code.
// !caps: (!io !fs-ro !exec !try)
func xarReportCompileFail(cres XarVecRes) int64 {
	rc := alVecGetOr(cres, 1, 1)
	out := alVecGetOr(cres, 2, "")
	err := alVecGetOr(cres, 3, "")
	xarForwardIo(out, err)
	if (rc == 0) {
		return 1
	} else {
		return rc
	}
}

// Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
// fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
// local
// !caps: (!fs-ro !try)
func xarNoCacheEntryDiagnostic(scriptPath string, libDir any) any {
	dr := xarCollectScriptDeps(scriptPath, libDir)
	if alTruthy(alHead(dr)) {
		return xarEntryDiagnostic(
			scriptPath,
			alVecGetOr(alTail(dr), 0, ""),
			alVecGetOr(alTail(dr), 1, nil),
			true,
		)
	} else {
		sr := xarTryReadFile(scriptPath)
		if alTruthy(alHead(sr)) {
			return xarEntryDiagnostic(scriptPath, alTail(sr), nil, nil)
		} else {
			return nil
		}
	}
}

// Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
// !caps: (!io !fs !exec !try)
func xarRunNoCache(opts XarOpts, cli string, compiler string, libDir any) int64 {
	scriptPath := alMapGetOr(opts, "script", "")
	scriptArgs := alMapGetOr(opts, "script-args", nil)
	diag := xarNoCacheEntryDiagnostic(scriptPath, libDir)
	if (!(diag == nil)) {
		return xarErr(diag, 1)
	} else {
		return xarLetOkWith(
			e(xarErr(e, 1)),
			tmpDir(xarMktempDir("alien-run"))(),
			func() any {
				tmpBin := xarPathJoin(tmpDir, "script")
				cres := xarCompileToBin(cli, compiler, libDir, opts, scriptPath, tmpBin)
				if (!(alEq(alVecGetOr(cres, 0, alSym("err")), alSym("ok")))) {
					xarRmTempDir(tmpDir)
					return xarReportCompileFail(cres)
				} else {
					rc := xarRunCompiled(tmpBin, scriptPath, scriptArgs)
					xarRmTempDir(tmpDir)
					return rc
				}
			}(),
		)
	}
}

// Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing.
// !caps: !exec
func xarPickFastCacheDir(explicit any, repoRoot any, procEnv any, procSt XarVecRes) any {
	if (!(explicit == nil)) {
		return explicit
	} else {
		envC := xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE")
		if ((!(envC == nil)) && (alLen(envC) > 0)) {
			return envC
		} else if (!(repoRoot == nil)) {
			return xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts")
		} else if (alTruthy(alVecGetOr(procSt, 0, nil)) && (!(alVecGetOr(procSt, 1, nil) == nil))) {
			tdRaw := xarGetenv(procEnv, "TMPDIR")
			td := func() any { if ((!(tdRaw == nil)) && (alLen(tdRaw) > 0)) { return tdRaw }; return "/tmp" }()
			return alCat(td, "/alien-script-cache-", alVecGetOr(procSt, 1, ""))
		} else {
			return nil
		}
	}
}

// Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths.
// !caps: (!fs-ro !try)
func xarMakeHintKey(opts XarOpts, compiler string, cli string, src string, mods []XarVecRes) any {
	rp1 := xarRealpath(compiler)
	rp2 := xarRealpath(cli)
	if ((rp1 == nil) || (rp2 == nil)) {
		return nil
	} else {
		st1 := sysLstat(rp1)
		st2 := sysLstat(rp2)
		if (alTruthy(xarRegStatP(st1)) && alTruthy(xarRegStatP(st2))) {
			return xarComputeHintKey(opts, rp1, st1, rp2, st2, src, mods)
		} else {
			return nil
		}
	}
}

// Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file.
// !caps: (!fs-ro !try)
func xarReadValidHintKey(canonDir string, hkey string) any {
	hpath := xarPathJoin(canonDir, alCat(".hint-", hkey))
	stH := sysLstat(hpath)
	if (!(alTruthy(xarRegStatP(stH)) && ((nth(2, stH) & 4095) == 384) && (nth(0, stH) <= 128))) {
		return nil
	} else {
		hr := xarTryMmapFile(hpath)
		if (alHead(hr) == nil) {
			return nil
		} else {
			candKey := xarTrim(alTail(hr))
			if alTruthy(xarHex64P(candKey)) {
				return candKey
			} else {
				return nil
			}
		}
	}
}

// Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
// !caps: (!fs-ro !exec !try)
func xarVerifyFastWarmEntry(canonDir string, stDir0 any, sent string, stSent any, rpComp string, stC1 any, rpCli string, stC2 any, candKey string, opts XarOpts, bodyBlob string, uidStr string) XarTagResult {
	entry := xarPathJoin(canonDir, alCat("script-", candKey))
	sidecar := alCat(entry, ".sha256")
	stBin := sysLstat(entry)
	stSha := sysLstat(sidecar)
	if (!(alTruthy(xarRegStatP(stBin)) &&
		((nth(2, stBin) & 4095) == 448) &&
		alTruthy(xarRegStatP(stSha)) &&
		((nth(2, stSha) & 4095) == 384))) {
		return alCons(alSym("miss"), nil)
	} else {
		bs := xarStatBatch(nil, []any{canonDir, sent, rpComp, rpCli, entry, sidecar})
		if (alHead(bs) == nil) {
			return alCons(alSym("miss"), nil)
		} else {
			recs := alTail(bs)
			rDir := nth(0, recs)
			rSent := nth(1, recs)
			rComp := nth(2, recs)
			rCli := nth(3, recs)
			rBin := nth(4, recs)
			rSha := nth(5, recs)
			if (!(alTruthy(xarStatRecDir0700P(rDir, uidStr)) &&
				alTruthy(xarStatRecRegP(rSent, uidStr, 384)) &&
				alTruthy(xarStatRecAnyRegP(rComp)) &&
				alTruthy(xarStatRecAnyRegP(rCli)) &&
				alTruthy(xarStatRecRegP(rBin, uidStr, 448)) &&
				alTruthy(xarStatRecRegP(rSha, uidStr, 384)))) {
				return alCons(alSym("miss"), nil)
			} else {
				toolFp := alCat(rpComp, ":", alAt(rComp, 3), "\n", rpCli, ":", alAt(rCli, 3))
				realKey := xarComputeCacheKeyBlob(opts, toolFp, bodyBlob)
				if (!(alEqual(realKey, candKey))) {
					return alCons(alSym("miss"), nil)
				} else {
					sentR := xarTryMmapFile(sent)
					sr := xarTryMmapFile(sidecar)
					br := xarTryMmapFile(entry)
					if (alTruthy(alHead(sentR)) &&
						alEqual(stSent, sysLstat(sent)) &&
						alEqual(xarTrim(alTail(sentR)), uidStr) &&
						alTruthy(alHead(sr)) &&
						alEqual(stSha, sysLstat(sidecar)) &&
						alTruthy(xarHex64P(xarTrim(alTail(sr)))) &&
						alTruthy(alHead(br)) &&
						alEqual(stBin, sysLstat(entry)) &&
						alEqual(stC1, sysLstat(rpComp)) &&
						alEqual(stC2, sysLstat(rpCli)) &&
						alEqual(stDir0, sysLstat(canonDir)) &&
						alEqual(xarTrim(alTail(sr)), xarSha256Hex(alTail(br)))) {
						return alCons(alSym("hit"), entry)
					} else {
						return alCons(alSym("miss"), nil)
					}
				}
			}
		}
	}
}

// Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
// Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
// !caps: (!fs-ro !exec !try)
func xarTryFastWarmHit(rawDir any, opts XarOpts, compiler string, cli string, src string, mods []XarVecRes, procEnv any, procSt XarVecRes, mnts any) XarTagResult {
	if ((rawDir == nil) || (alLen(rawDir) == 0) || alTruthy(xarHasBadCtrlP(rawDir))) {
		return alCons(alSym("miss"), nil)
	} else {
		shit := xarPathSymlinkHit(rawDir, procEnv)
		if (!(shit == nil)) {
			return alCons(alSym("sec"), alCat("Security error: refusing symlinked cache directory: ", shit))
		} else if (!(alTruthy(alVecGetOr(procSt, 2, nil)))) {
			return alCons(alSym("miss"), nil)
		} else {
			uidStr := alVecGetOr(procSt, 1, "")
			clean := xarStripTrailingSlashes(rawDir, alLen(rawDir))
			stDir0 := sysLstat(clean)
			if (!(alTruthy(xarDirStatP(stDir0)) && ((nth(2, stDir0) & 4095) == 448))) {
				return alCons(alSym("miss"), nil)
			} else {
				canonDir := xarRealpath(clean)
				if ((canonDir == nil) || (!(alTruthy(xarPosixDacMountP(mnts, canonDir))))) {
					return alCons(alSym("miss"), nil)
				} else {
					sent := xarPathJoin(canonDir, ".alien-run-v2-owner")
					stSent := sysLstat(sent)
					rpComp := xarRealpath(compiler)
					rpCli := xarRealpath(cli)
					if ((!(alTruthy(xarRegStatP(stSent)) && ((nth(2, stSent) & 4095) == 384))) ||
						(rpComp == nil) ||
						(rpCli == nil)) {
						return alCons(alSym("miss"), nil)
					} else {
						stC1 := sysLstat(rpComp)
						stC2 := sysLstat(rpCli)
						if ((!alTruthy(xarRegStatP(stC1))) || (!alTruthy(xarRegStatP(stC2)))) {
							return alCons(alSym("miss"), nil)
						} else {
							bodyBlob := xarBuildKeyBodyBlob(src, mods)
							hkey := xarComputeHintKeyBlob(opts, rpComp, stC1, rpCli, stC2, bodyBlob)
							candKey := xarReadValidHintKey(canonDir, hkey)
							if (candKey == nil) {
								return alCons(alSym("miss"), nil)
							} else {
								return xarVerifyFastWarmEntry(
									canonDir,
									stDir0,
									sent,
									stSent,
									rpComp,
									stC1,
									rpCli,
									stC2,
									candKey,
									opts,
									bodyBlob,
									uidStr,
								)
							}
						}
					}
				}
			}
		}
	}
}

// Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
// !caps: (!io !fs !exec !try)
func xarRunCached(opts XarOpts, cli string, compiler string, libDir any, repoRoot any, procEnv any, procSt XarVecRes, mnts any) int64 {
	return xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, 1)
}

// One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation.
// local
// !caps: (!io !fs !exec !try)
func xarRunCachedTry(opts XarOpts, cli string, compiler string, libDir any, repoRoot any, procEnv any, procSt XarVecRes, mnts any, attempt int64) int64 {
	scriptPath := alMapGetOr(opts, "script", "")
	scriptArgs := alMapGetOr(opts, "script-args", nil)
	buildOnly := alMapGetOr(opts, "build-only", nil)
	return xarLetOkWith(
		e(xarErr(e, 1)),
		(deps(xarCollectScriptDeps(scriptPath, libDir)))(),
		func() any {
			src := alVecGetOr(deps, 0, "")
			mods := alVecGetOr(deps, 1, nil)
			rawCdir := xarPickFastCacheDir(alMapGetOr(opts, "cache-dir", nil), repoRoot, procEnv, procSt)
			fast := xarTryFastWarmHit(rawCdir, opts, compiler, cli, src, mods, procEnv, procSt, mnts)
			if alEq(alHead(fast), alSym("sec")) {
				return xarErr(alTail(fast), 1)
			} else if alEq(alHead(fast), alSym("hit")) {
				binPath := alTail(fast)
				if alTruthy(buildOnly) {
					print(binPath)
					return 0
				} else {
					return xarRunCompiled(binPath, scriptPath, scriptArgs)
				}
			} else {
				return xarLetOkWith(
					e(xarErr(e, 1)),
					(cacheDir(xarResolveCacheDir(alMapGetOr(opts, "cache-dir", nil), repoRoot, procEnv, procSt, mnts)))(toolFp(xarStatFingerprint(compiler, cli))),
					func() any {
						key := xarComputeCacheKey(opts, toolFp, src, mods)
						hkey := xarMakeHintKey(opts, compiler, cli, src, mods)
						hit := xarCacheCheck(cacheDir, key, procSt, mnts)
						if (!(hit == nil)) {
							binPath := alTail(hit)
							xarRefreshHintBestEffort(cacheDir, hkey, key)
							if alTruthy(buildOnly) {
								print(binPath)
								return 0
							} else {
								return xarRunCompiled(binPath, scriptPath, scriptArgs)
							}
						} else {
							diag := xarEntryDiagnostic(scriptPath, src, mods, true)
							if (!(diag == nil)) {
								return xarErr(diag, 1)
							} else {
								sres := xarCacheCompileStore(cacheDir, key, hkey, cli, compiler, libDir, opts, scriptPath, toolFp)
								if alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("ok")) {
									binPath := alVecGetOr(sres, 1, "")
									if alTruthy(buildOnly) {
										print(binPath)
										return 0
									} else {
										return xarRunCompiled(binPath, scriptPath, scriptArgs)
									}
								} else if alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("err")) {
									return xarReportCompileFail(sres)
								} else if (alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("changed")) && (attempt < 3)) {
									return xarRunCachedTry(
										opts,
										cli,
										compiler,
										libDir,
										repoRoot,
										procEnv,
										procSt,
										mnts,
										alWrap((attempt + 1)),
									)
								} else if alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("changed")) {
									return xarErr(
										alCat("script or imported module sources kept changing during compilation (", alStr(attempt), " attempts); refusing to cache a binary that does not match them"),
										1,
									)
								} else {
									return xarErr(alVecGetOr(sres, 1, "cache compile error"), 1)
								}
							}
						}
					}(),
				)
			}
		}(),
	)
}

// Check whether a single capability token is one of the 9 supported static capability names.
func xarCapsNameOkP(s any) any {
	return (alEqual(s, "io") ||
		alEqual(s, "fs-ro") ||
		alEqual(s, "fs-rw") ||
		alEqual(s, "fs") ||
		alEqual(s, "net") ||
		alEqual(s, "exec") ||
		alEqual(s, "actors") ||
		alEqual(s, "jit") ||
		alEqual(s, "try"))
}

// Validate each comma-separated capability token inside a --caps specification.
func xarCapsPartsValidLoop(s any, n any, start any, i any) any {
	if (i >= n) {
		return xarCapsNameOkP(alSub(s, start, n))
	} else if (alAt(s, i) == 44) {
		return alAnd(
			xarCapsNameOkP(alSub(s, start, i)),
			func() any {
				return xarCapsPartsValidLoop(s, n, alWrap((i + 1)), alWrap((i + 1)))
			},
		)
	} else {
		return xarCapsPartsValidLoop(s, n, start, alWrap((i + 1)))
	}
}

// Accept none, all, *, empty string, or a comma-separated list of known capability names.
func xarCapsValidP(s any) any {
	return alOr(
		alEqual(s, ""),
		func() any {
			return alOr(
				alEqual(s, "none"),
				func() any {
					return alOr(
						alEqual(s, "all"),
						func() any {
							return alOr(alEqual(s, "*"), func() any { return xarCapsPartsValidLoop(s, alLen(s), 0, 0) })
						},
					)
				},
			)
		},
	)
}

// Print alien-run usage and option reference to stdout.
// !caps: !io
func xarPrintHelp() int64 {
	print("Usage: alien-run [options] [--] <script.aln> [script-args...]")
	print("Options:")
	print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)")
	print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)")
	print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)")
	print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)")
	print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)")
	print("  --check-contracts     Enable runtime requires/ensures contract checks")
	print("  --fast                Use warm compile daemon when running (falls back to cold)")
	print("  --shake               Enable dead-code elimination for smaller cached binaries")
	print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)")
	print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)")
	print("  --no-typecheck        Skip offline static type checking for faster script launch")
	print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any")
	print("  -O2, --O2, --o2       Compile script with -O2 optimization")
	print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap")
	print("  --self-test           Run the built-in self-test suite")
	print("  -h, --help            Print usage and exit 0")
	return 0
}

// Initialize the default CLI option map.
func xarDefaultOpts() XarOpts {
	return map[any]any{}
}

// Consume a required string value for flag and continue parsing alien-run options.
func xarTakeOpt(flag string, rest XarStrList, opts XarOpts, key string) XarResult {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		return xarParseArgsLoop(alTail(rest), alPut(opts, key, alHead(rest)))
	}
}

// Consume, lowercase, and validate a --caps argument before continuing option parsing.
func xarTakeCaps(rest any, opts any) any {
	if (rest == nil) {
		return alCons(nil, "missing value for --caps")
	} else {
		v := stringDowncase(alHead(rest))
		if alTruthy(xarCapsValidP(v)) {
			return xarParseArgsLoop(alTail(rest), alPut(opts, "caps", v))
		} else {
			return alCons(nil, alCat("invalid --caps value: ", alHead(rest), " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)"))
		}
	}
}

// Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
func xarParseArgsLoop(args XarStrList, opts XarOpts) XarResult {
	if (args == nil) {
		return alCons(true, opts)
	} else {
		a := alHead(args)
		rest := alTail(args)
		if alEqual(a, "--") {
			if (rest == nil) {
				return alCons(nil, "missing <script.aln> after --")
			} else {
				return alCons(true, alPut(alPut(opts, "script", alHead(rest)), "script-args", alTail(rest)))
			}
		} else if (alEqual(a, "-h") || alEqual(a, "--help")) {
			return alCons(true, alPut(opts, "help", true))
		} else if alEqual(a, "--self-test") {
			return xarParseArgsLoop(rest, alPut(opts, "self-test", true))
		} else if alEqual(a, "--build-only") {
			return xarParseArgsLoop(rest, alPut(opts, "build-only", true))
		} else if alEqual(a, "--no-cache") {
			return xarParseArgsLoop(rest, alPut(opts, "no-cache", true))
		} else if alEqual(a, "--no-typecheck") {
			return xarParseArgsLoop(rest, alPut(opts, "no-typecheck", true))
		} else if alEqual(a, "--strict-types") {
			return xarParseArgsLoop(rest, alPut(opts, "strict-types", true))
		} else if (alEqual(a, "-O2") || alEqual(a, "--o2") || alEqual(a, "--O2")) {
			return xarParseArgsLoop(rest, alPut(opts, "o2", true))
		} else if alEqual(a, "--check-contracts") {
			return xarParseArgsLoop(rest, alPut(opts, "check-contracts", true))
		} else if alEqual(a, "--fast") {
			return xarParseArgsLoop(rest, alPut(opts, "fast", true))
		} else if alEqual(a, "--shake") {
			return xarParseArgsLoop(rest, alPut(opts, "shake", true))
		} else if alEqual(a, "--caps") {
			return xarTakeCaps(rest, opts)
		} else if alEqual(a, "--lib-dir") {
			return xarTakeOpt(a, rest, opts, "lib-dir")
		} else if alEqual(a, "--compiler") {
			return xarTakeOpt(a, rest, opts, "compiler")
		} else if alEqual(a, "--cli") {
			return xarTakeOpt(a, rest, opts, "cli")
		} else if alEqual(a, "--cache-dir") {
			return xarTakeOpt(a, rest, opts, "cache-dir")
		} else if (alEqual(a, "--gc-size") || alEqual(a, "--gc-thresh")) {
			if (rest == nil) {
				return alCons(nil, alCat("missing value for ", a))
			} else if (!alTruthy(xarUintStrP(alHead(rest)))) {
				return alCons(nil, alCat("invalid integer for ", a, ": ", alHead(rest)))
			} else {
				return xarParseArgsLoop(alTail(rest), alPut(opts, "gc-size", alHead(rest)))
			}
		} else if alTruthy(xarStartsWithDashP(a)) {
			return alCons(nil, alCat("unknown option: ", a))
		} else {
			return alCons(true, alPut(alPut(opts, "script", a), "script-args", rest))
		}
	}
}

// Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID.
// !caps: !io
func xarStRecord(ok bool, name string, detail string, st []int64) []int64 {
	passed := alVecGetOr(st, 0, 0)
	failed := alVecGetOr(st, 1, 0)
	label := alCat(alStr(alWrap((alWrap((passed + failed)) + 1))), ". ", name)
	if alTruthy(ok) {
		print(alCat("[PASS] ", label, func() any { if (alLen(detail) > 0) { return alCat(" (", detail, ")") }; return "" }()))
		return []any{alWrap((passed + 1)), failed}
	} else {
		print(alCat("[FAIL] ", label, func() any { if (alLen(detail) > 0) { return alCat(": ", detail) }; return "" }()))
		return []any{passed, alWrap((failed + 1))}
	}
}

// Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
// !caps: !exec
func xarStInodeStamp(path string) string {
	ex := sysExec(
		[]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path},
		"",
	)
	out := xarTrim(nth(1, ex))
	if (nth(0, ex) == 0) {
		return out
	} else {
		return ""
	}
}

// Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
// !caps: !fs-ro
func xarStDirEntryCount(dir string) int64 {
	xs := sysReaddir(dir)
	return xarStCountRealEntries(xs, 0)
}

// Tail-recursively count directory entries excluding "." and "..".
func xarStCountRealEntries(xs XarStrList, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		e := alHead(xs)
		if (alEqual(e, ".") || alEqual(e, "..")) {
			return xarStCountRealEntries(alTail(xs), acc)
		} else {
			return xarStCountRealEntries(alTail(xs), alWrap((acc + 1)))
		}
	}
}

// Verify that every element of a string list is pairwise distinct (for cache key separation checks).
func xarStAllDistinctP(xs any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xarStrListContainsP(alTail(xs), alHead(xs))) {
		return nil
	} else {
		return xarStAllDistinctP(alTail(xs))
	}
}

// Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
func xarStBaseCmd(selfExe string, cli string, compiler string, gcSize any) XarStrList {
	if (!(gcSize == nil)) {
		return []any{selfExe, "--gc-size", gcSize, "--cli", cli, "--compiler", compiler}
	} else {
		return []any{selfExe, "--cli", cli, "--compiler", compiler}
	}
}

// Run a child alien-run invocation and return #(rc out err elapsed-ns).
// !caps: (!io !exec)
func xarStExec(cmd XarStrList) XarVecRes {
	t0 := sysTimeNs()
	ex := sysExec(cmd, "")
	t1 := sysTimeNs()
	return []any{xarNormRc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)}
}

// Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
// !caps: (!io !exec)
func xarStExecTmpdir(tmpdir string, cmd XarStrList) XarVecRes {
	shCmd := append(
		[]any{"/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir},
		cmd,
	)
	t0 := sysTimeNs()
	ex := sysExec(shCmd, "")
	t1 := sysTimeNs()
	return []any{xarNormRc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)}
}

// Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
// !caps: (!io !exec)
func xarStExecEnvNocache(tmpdir string, cmd XarStrList) XarVecRes {
	shCmd := append(
		[]any{
			"/bin/sh",
			"-c",
			"TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
			"_",
			tmpdir,
		},
		cmd,
	)
	t0 := sysTimeNs()
	ex := sysExec(shCmd, "")
	t1 := sysTimeNs()
	return []any{xarNormRc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)}
}

// Return t iff string s ends with exact suffix sfx.
func xarEndsWithP(s string, sfx string) bool {
	slen := alLen(s)
	flen := alLen(sfx)
	return alAnd(
		(slen >= flen),
		func() any {
			return xarMatchAtLoop(s, alWrap((slen - flen)), sfx, 0, flen)
		},
	)
}

// Read stat inode:nlink string for path via stat -c '%i:%h' to verify hardlink rejection and inode replacement.
// !caps: !exec
func xarStInoNlink(path string) string {
	ex := sysExec([]any{"stat", "-c", "%i:%h", "--", path}, "")
	out := xarTrim(nth(1, ex))
	if (nth(0, ex) == 0) {
		return out
	} else {
		return ""
	}
}

// Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
// !caps: (!io !fs !exec !try)
func xarStRunAuditChecks(selfExe string, cli string, compiler string, base XarStrList, work string, cacheDir string, fastScript string, st0 []int64) []int64 {
	mi1 := alCat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n")
	mi2 := alCat(mi1, "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n")
	mi3 := alCat(mi2, "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n")
	mi4 := alCat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n", "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n")
	mi5 := alCat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n")
	ok15 := alAnd(
		(!(alTruthy(xarMountExecOkP(mi1, "/a/parent/sub/comp")))),
		func() any {
			return alAnd(
				xarMountExecOkP(mi2, "/a/parent/sub/comp"),
				func() any {
					return ((!(alTruthy(xarMountExecOkP(mi3, "/a/parent/sub/comp")))) &&
						(!(alTruthy(xarPosixDacMountP(mi4, "/a/parent/sub/c")))) &&
						(!(alTruthy(xarPosixDacMountP(mi5, "/a/parent/sub/c")))))
				},
			)
		},
	)
	st15 := xarStRecord(
		ok15,
		"mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)",
		func() any { if alTruthy(ok15) { return "5 over-mount cases verified" }; return "over-mount bypassed" }(),
		st0,
	)
	hlCache := xarPathJoin(work, "hl_cache")
	hlOther := xarPathJoin(work, "hl_other")
	hlScript := xarPathJoin(work, "hl_s.aln")
	_mhl := sysMkdir(hlOther)
	_whl := writeFile(hlScript, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n")
	r160 := xarStExec(append(base, []any{"--cache-dir", hlCache, "--build-only", hlScript}))
	hlBin := xarTrim(alVecGetOr(r160, 1, ""))
	hlSha := alCat(hlBin, ".sha256")
	hlSent := xarPathJoin(hlCache, ".alien-run-v2-owner")
	in1 := xarStInoNlink(hlBin)
	_l1 := sysExec([]any{"ln", "--", hlBin, xarPathJoin(hlOther, "b1")}, "")
	_l2 := sysExec([]any{"ln", "--", hlSent, xarPathJoin(hlOther, "s1")}, "")
	r161 := xarStExec(append(base, []any{"--cache-dir", hlCache, hlScript}))
	in2 := xarStInoNlink(hlBin)
	sn2 := xarStInoNlink(hlSent)
	_l3 := sysExec([]any{"ln", "--", hlBin, xarPathJoin(hlOther, "b2")}, "")
	r162 := xarStExec(append(base, []any{"--cache-dir", hlCache, hlScript}))
	in3 := xarStInoNlink(hlBin)
	sh3 := xarStInoNlink(hlSha)
	_l4 := sysExec([]any{"ln", "--", hlSha, xarPathJoin(hlOther, "h4")}, "")
	r163 := xarStExec(append(base, []any{"--cache-dir", hlCache, hlScript}))
	sh4 := xarStInoNlink(hlSha)
	ok16 := alAnd(
		(alVecGetOr(r160, 0, 1) == 0),
		func() any {
			return alAnd(
				(alVecGetOr(r161, 0, 1) == 0),
				func() any {
					return alAnd(
						alEqual(alVecGetOr(r161, 1, ""), "hl-ok\n"),
						func() any {
							return alAnd(
								(!(alEqual(in1, in2))),
								func() any {
									return alAnd(
										xarEndsWithP(in2, ":1"),
										func() any {
											return alAnd(
												xarEndsWithP(sn2, ":1"),
												func() any {
													return alAnd(
														(alVecGetOr(r162, 0, 1) == 0),
														func() any {
															return alAnd(
																alEqual(alVecGetOr(r162, 1, ""), "hl-ok\n"),
																func() any {
																	return alAnd(
																		(!(alEqual(in2, in3))),
																		func() any {
																			return alAnd(
																				xarEndsWithP(in3, ":1"),
																				func() any {
																					return alAnd(
																						(alVecGetOr(r163, 0, 1) == 0),
																						func() any {
																							return alAnd(
																								alEqual(alVecGetOr(r163, 1, ""), "hl-ok\n"),
																								func() any {
																									return alAnd((!(alEqual(sh3, sh4))), func() any { return xarEndsWithP(sh4, ":1") })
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
	st16 := xarStRecord(
		ok16,
		"cache fast path enforces nlink == 1 on sentinel/binary/sidecar",
		func() any { if alTruthy(ok16) { return "hardlinks rejected & replaced" }; return alCat(in1, " -> ", in2, " -> ", in3, " / ", sh3, " -> ", sh4) }(),
		st15,
	)
	rpFile := xarPathJoin(work, "rp_reg_file")
	rpDir := xarPathJoin(work, "rp_real_dir")
	rpBad := xarPathJoin(work, "rp_bad_slash")
	rpFlink := xarPathJoin(work, "rp_file_link")
	rpBadCh := xarPathJoin(work, "rp_bad_chain")
	rpGood := xarPathJoin(work, "rp_good_slash")
	rpDlink := xarPathJoin(work, "rp_dir_link")
	rpGoodCh := xarPathJoin(work, "rp_good_chain")
	_wrf := writeFile(rpFile, "x")
	_mrd := sysMkdir(rpDir)
	_rl1 := sysExec([]any{"ln", "-s", alCat(rpFile, "/"), rpBad}, "")
	_rl2 := sysExec([]any{"ln", "-s", rpFile, rpFlink}, "")
	_rl3 := sysExec([]any{"ln", "-s", alCat(rpFlink, "/"), rpBadCh}, "")
	_rl4 := sysExec([]any{"ln", "-s", alCat(rpDir, "/"), rpGood}, "")
	_rl5 := sysExec([]any{"ln", "-s", rpDir, rpDlink}, "")
	_rl6 := sysExec([]any{"ln", "-s", alCat(rpDlink, "/"), rpGoodCh}, "")
	rpDirC := xarRealpath(rpDir)
	ok17 := ((xarRealpath(rpBad) == nil) &&
		(xarRealpath(rpBadCh) == nil) &&
		(!(rpDirC == nil)) &&
		alEqual(xarRealpath(rpGood), rpDirC) &&
		alEqual(xarRealpath(rpGoodCh), rpDirC))
	st17 := xarStRecord(
		ok17,
		"xar-realpath preserves trailing '/' on symlink targets",
		func() any { if alTruthy(ok17) { return "file/ -> nil, dir/ -> dir" }; return "trailing-slash mismatch" }(),
		st16,
	)
	f3Sh := alCat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; ", "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; ", "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; ", "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; ", "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); ", "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; ", "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; ", "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; ", "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; ", "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; ", "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; ", "exit 0")
	r18 := xarStExec([]any{"/bin/sh", "-c", f3Sh, "_", work, selfExe, cli, compiler, fastScript, cacheDir})
	ok18 := (alVecGetOr(r18, 0, 1) == 0)
	st18 := xarStRecord(
		ok18,
		"no untrusted CWD ./build/ tool or ./lib/ fallback (F3)",
		func() any { if alTruthy(ok18) { return "CWD hijack & lib injection blocked" }; return alCat("rc=", alStr(alVecGetOr(r18, 0, -1)), " ", alVecGetOr(r18, 2, "")) }(),
		st17,
	)
	f4Sh := alCat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; ", "mkdir -p \"$w/fp/build\"; ", "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; ", "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; ", "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; ", "sz=$(stat -c %s -- \"$w/fp/build/alien-compiler\"); mt=$(stat -c %Y -- \"$w/fp/build/alien-compiler\"); ", "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 755 \"$w/fp/build/c.new\"; ", "mv -f -- \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; touch -d \"@$mt\" -- \"$w/fp/build/alien-compiler\"; ", "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; ", "exit 0")
	r19 := xarStExec([]any{"/bin/sh", "-c", f4Sh, "_", work, selfExe, cli, compiler})
	ok19 := (alVecGetOr(r19, 0, 1) == 0)
	st19 := xarStRecord(
		ok19,
		"compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)",
		func() any { if alTruthy(ok19) { return "same-size/mtime swap caused cache miss" }; return alCat("rc=", alStr(alVecGetOr(r19, 0, -1))) }(),
		st18,
	)
	f11Sh := alCat("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; ", "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; ", "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; ", "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); ", "[ \"$out\" = \"UNSET\" ]")
	r20 := xarStExec(append([]any{"/bin/sh", "-c", f11Sh, "_", work, cacheDir}, base))
	ok20 := (alVecGetOr(r20, 0, 1) == 0)
	st20 := xarStRecord(
		ok20,
		"stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)",
		func() any { if alTruthy(ok20) { return "ALIEN_SCRIPT_PATH=UNSET" }; return alCat("rc=", alStr(alVecGetOr(r20, 0, -1)), " ", alVecGetOr(r20, 2, "")) }(),
		st19,
	)
	bfSh := alCat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; ", "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; ", "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; ", "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; ", "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; ", "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" ", "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; ", "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" ", "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out2\" = \"fast-ok\" ]; [ \"$(stat -c '%a' -- \"$c0777\")\" = \"700\" ]; ", "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); ", "[ \"$out3\" = \"fast-ok\" ]")
	r21 := xarStExec([]any{"/bin/sh", "-c", bfSh, "_", work, selfExe, cli, compiler, fastScript})
	ok21 := (alVecGetOr(r21, 0, 1) == 0)
	st21 := xarStRecord(
		ok21,
		"BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]",
		func() any { if alTruthy(ok21) { return "mktemp/0700/exec-ok hardened" }; return alCat("rc=", alStr(alVecGetOr(r21, 0, -1)), " ", alVecGetOr(r21, 2, "")) }(),
		st20,
	)
	eqSh := alCat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; ", "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); ", "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]")
	r22 := xarStExec([]any{"/bin/sh", "-c", eqSh, "_", work, selfExe, cli, compiler, fastScript})
	ok22 := (alVecGetOr(r22, 0, 1) == 0)
	st22 := xarStRecord(
		ok22,
		"SHELLOPTS=xtrace does not pollute stderr on '=' cache paths",
		func() any { if alTruthy(ok22) { return "stderr clean on '=' cache path" }; return alCat("rc=", alStr(alVecGetOr(r22, 0, -1)), " ", alVecGetOr(r22, 2, "")) }(),
		st21,
	)
	return st22
}

// Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout.
// local
// !caps: (!io !exec)
func xarStEntryRejectedP(base XarStrList, flags XarStrList, script string, diagSub string) bool {
	r := xarStExec(append(base, append(flags, []any{script})))
	return alAnd(
		(alVecGetOr(r, 0, 0) == 1),
		func() any {
			return alAnd(
				alEqual(alVecGetOr(r, 1, "x"), ""),
				func() any {
					return xarStrContainsP(alVecGetOr(r, 2, ""), diagSub)
				},
			)
		},
	)
}

// Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
// a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
// !caps: (!io !fs !exec !try)
func xarStRunEntryChecks(cli string, base XarStrList, work string, st0 []int64) []int64 {
	epMain := xarPathJoin(work, "ep_main.aln")
	epPriv := xarPathJoin(work, "ep_priv.aln")
	epUnexp := xarPathJoin(work, "ep_unexported.aln")
	epMod := xarPathJoin(work, "ep_module.aln")
	epNone := xarPathJoin(work, "ep_none.aln")
	epTop := xarPathJoin(work, "ep_toplevel.aln")
	epCall := xarPathJoin(work, "ep_main_called.aln")
	epMac := xarPathJoin(work, "ep_macro.aln")
	epGen := xarPathJoin(work, "ep_generic.aln")
	epCache := xarPathJoin(work, "ep_cache")
	_w1 := writeFile(epMain, "(def main () -> i64 !io (print \"main-ran\") 7)\n")
	_w2 := writeFile(epPriv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n")
	_w3 := writeFile(
		epUnexp,
		"(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n",
	)
	_w4 := writeFile(
		epMod,
		"(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n",
	)
	_w5 := writeFile(epNone, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n")
	_w6 := writeFile(epTop, "(def helper () 1)\n(print \"top-ran\")\n")
	_w7 := writeFile(epCall, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n")
	_w8 := writeFile(
		epMac,
		"(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n",
	)
	_w9 := writeFile(epGen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n")
	cf := []any{"--cache-dir", epCache}
	rejOk := alAnd(
		xarStEntryRejectedP(base, cf, epMain, "defines main but no xa-cli-main entrypoint"),
		func() any {
			return alAnd(
				xarStEntryRejectedP(
					base,
					[]any{"--no-cache"},
					epMain,
					"defines main but no xa-cli-main entrypoint",
				),
				func() any {
					return alAnd(
						xarStEntryRejectedP(
							base,
							append(cf, []any{"--build-only"}),
							epMain,
							"defines main but no xa-cli-main",
						),
						func() any {
							return alAnd(
								xarStEntryRejectedP(base, cf, epPriv, "defined with def- or defun-local"),
								func() any {
									return alAnd(
										xarStEntryRejectedP(base, cf, epUnexp, "omits xa-cli-main"),
										func() any {
											return alAnd(
												xarStEntryRejectedP(base, cf, epMod, "module-scoped"),
												func() any {
													return xarStEntryRejectedP(base, cf, epNone, "defines no xa-cli-main entrypoint")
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
	rTop := xarStExec(append(base, append(cf, []any{epTop})))
	rCall := xarStExec(append(base, append(cf, []any{epCall})))
	rMac := xarStExec(append(base, append(cf, []any{epMac})))
	rGen := xarStExec(append(base, append(cf, []any{epGen})))
	left := func() any { if alTruthy(xarDirP(epCache)) { return xarStDirEntryCount(epCache) }; return 0 }()
	ok24 := alAnd(
		rejOk,
		func() any {
			return ((alVecGetOr(rTop, 0, 1) == 0) &&
				alEqual(alVecGetOr(rTop, 1, ""), "top-ran\n") &&
				(alVecGetOr(rCall, 0, 1) == 0) &&
				alEqual(alVecGetOr(rCall, 1, ""), "called-ran\n") &&
				(alVecGetOr(rMac, 0, 1) == 5) &&
				alEqual(alVecGetOr(rMac, 1, ""), "macro-ran\n") &&
				(alVecGetOr(rGen, 0, 1) == 6) &&
				alEqual(alVecGetOr(rGen, 1, ""), "generic-ran\n"))
		},
	)
	st24 := xarStRecord(
		ok24,
		"missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0",
		func() any { if alTruthy(ok24) { return "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run" }; return alCat("rejected=", func() any { if alTruthy(rejOk) { return "ok" }; return "FAIL" }(), " top=", alStr(alVecGetOr(rTop, 0, -1)), " call=", alStr(alVecGetOr(rCall, 0, -1)), " macro=", alStr(alVecGetOr(rMac, 0, -1)), " generic=", alStr(alVecGetOr(rGen, 0, -1)), " cache-entries=", alStr(left)) }(),
		st0,
	)
	ttDir := xarPathJoin(work, "toctou")
	_md := sysMkdir(ttDir)
	ttScript := xarPathJoin(ttDir, "s.aln")
	ttCli := xarPathJoin(ttDir, "fakecli")
	ttCache := xarPathJoin(ttDir, "cache")
	v1Src := "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n"
	_wv1 := writeFile(ttScript, v1Src)
	_wfc := writeFile(
		ttCli,
		alCat("#!/bin/sh\n", "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; ", "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n", "exec \"$XAR_TT_CLI\" \"$@\"\n"),
	)
	_cfc := sysExec([]any{"chmod", "--", "755", ttCli}, "")
	ttEnv := []any{"/usr/bin/env", alCat("XAR_TT_DIR=", ttDir), alCat("XAR_TT_CLI=", cli)}
	ttCmd := append(ttEnv, append(base, []any{"--cli", ttCli, "--cache-dir", ttCache, ttScript}))
	r25a := xarStExec(ttCmd)
	_wv2 := writeFile(ttScript, v1Src)
	r25b := xarStExec(ttCmd)
	ok25 := ((alVecGetOr(r25a, 0, 1) == 0) &&
		alEqual(alVecGetOr(r25a, 1, ""), "v2\n") &&
		(alVecGetOr(r25b, 0, 1) == 0) &&
		alEqual(alVecGetOr(r25b, 1, ""), "v1\n"))
	st25 := xarStRecord(
		ok25,
		"source edited mid-compile is never cached under the pre-edit key",
		func() any { if alTruthy(ok25) { return "edit re-hashed & recompiled; restored source recompiled" }; return alCat("run1=", xarStripOneNl(alVecGetOr(r25a, 1, "")), " run2=", xarStripOneNl(alVecGetOr(r25b, 1, "")), " ", alVecGetOr(r25a, 2, ""), alVecGetOr(r25b, 2, "")) }(),
		st24,
	)
	swCache := xarPathJoin(work, "sweep_cache")
	swScript := xarPathJoin(work, "sweep_s.aln")
	_ws1 := writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n")
	r26a := xarStExec(append(base, []any{"--cache-dir", swCache, swScript}))
	swSh := alCat("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; ", ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; ", "touch -d '2 days ago' -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"")
	r26s := xarStExec([]any{"/bin/sh", "-c", swSh, "_", swCache})
	_ws2 := writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n")
	r26b := xarStExec(append(base, []any{"--cache-dir", swCache, swScript}))
	ok26 := alAnd(
		(alVecGetOr(r26a, 0, 1) == 0),
		func() any {
			return alAnd(
				(alVecGetOr(r26s, 0, 1) == 0),
				func() any {
					return alAnd(
						(alVecGetOr(r26b, 0, 1) == 0),
						func() any {
							return alAnd(
								alEqual(alVecGetOr(r26b, 1, ""), "sw2\n"),
								func() any {
									return alAnd(
										(xarTryLstat(xarPathJoin(swCache, ".tmp.stage.OLDX")) == nil),
										func() any {
											return alAnd(
												(xarTryLstat(xarPathJoin(swCache, ".tmp.hint-1")) == nil),
												func() any {
													return alAnd(
														xarDirP(xarPathJoin(swCache, ".tmp.stage.NEWX")),
														func() any {
															return (!(xarTryLstat(xarPathJoin(swCache, ".tmp.keep")) == nil))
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
	st26 := xarStRecord(
		ok26,
		"day-old staging dirs/temps of killed runs are swept on the next cold compile",
		func() any { if alTruthy(ok26) { return "stale stage dir & hint temp removed; fresh stage dir kept" }; return alCat("rc=", alStr(alVecGetOr(r26a, 0, -1)), "/", alStr(alVecGetOr(r26s, 0, -1)), "/", alStr(alVecGetOr(r26b, 0, -1)), " ", alVecGetOr(r26s, 2, "")) }(),
		st25,
	)
	return st26
}

// Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency.
// !caps: (!io !fs !exec !try)
func xarStRunSafetyAndSpeed(base XarStrList, work string, cacheDir string, st0 []int64) []int64 {
	pureScript := xarPathJoin(work, "pure_ok.aln")
	ioScript := xarPathJoin(work, "io_need.aln")
	ccScript := xarPathJoin(work, "contracts.aln")
	fastScript := xarPathJoin(work, "fast_hello.aln")
	writeFile(pureScript, "(def xa-cli-main ()\n  0)\n")
	writeFile(ioScript, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n")
	writeFile(
		ccScript,
		alCat("(def pos-inc (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 0))\n", "  (+ x 1))\n", "(def bad-ens (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 100))\n", "  (+ x 1))\n", "(def xa-cli-main () !io\n", "  (let ((a (cdr (sys-argv))))\n", "    (cond\n", "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n", "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n", "      (t (print (pos-inc 5)) 0))))\n"),
	)
	writeFile(fastScript, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n")
	r10Pure := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--caps", "none", pureScript}))
	r10Io := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--caps", "none", ioScript}))
	r10IoOk := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--caps", "io", ioScript}))
	ok10 := alAnd(
		(alVecGetOr(r10Pure, 0, 1) == 0),
		func() any {
			return alAnd(
				(!(alVecGetOr(r10Io, 0, 0) == 0)),
				func() any {
					return alAnd(
						xarStrContainsP(alVecGetOr(r10Io, 2, ""), "Capability error"),
						func() any {
							return ((alVecGetOr(r10IoOk, 0, 1) == 0) && alEqual(alVecGetOr(r10IoOk, 1, ""), "io-ok\n"))
						},
					)
				},
			)
		},
	)
	st10 := xarStRecord(
		ok10,
		"--caps static isolation (pure ok, !io rejected under none)",
		alCat("pure=", alStr(alVecGetOr(r10Pure, 0, -1)), ", io/none=", alStr(alVecGetOr(r10Io, 0, -1)), ", io/io=", alStr(alVecGetOr(r10IoOk, 0, -1))),
		st0,
	)
	r11Ok := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--check-contracts", ccScript}))
	r11Req := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--check-contracts", ccScript, "req"}))
	r11Ens := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--check-contracts", ccScript, "ens"}))
	ok11 := alAnd(
		(alVecGetOr(r11Ok, 0, 1) == 0),
		func() any {
			return alAnd(
				alEqual(alVecGetOr(r11Ok, 1, ""), "6\n"),
				func() any {
					return alAnd(
						(!(alVecGetOr(r11Req, 0, 0) == 0)),
						func() any {
							return alAnd(
								xarStrContainsP(alVecGetOr(r11Req, 2, ""), "Contract violation"),
								func() any {
									return alAnd(
										(!(alVecGetOr(r11Ens, 0, 0) == 0)),
										func() any {
											return xarStrContainsP(alVecGetOr(r11Ens, 2, ""), "Contract violation")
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
	st11 := xarStRecord(
		ok11,
		"--check-contracts catches requires & ensures violations",
		alCat("ok=", alStr(alVecGetOr(r11Ok, 0, -1)), ", req=", alStr(alVecGetOr(r11Req, 0, -1)), ", ens=", alStr(alVecGetOr(r11Ens, 0, -1))),
		st10,
	)
	bBase := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--build-only", ioScript}))
	bO2 := xarStExec(append(base, []any{"--cache-dir", cacheDir, "-O2", "--build-only", ioScript}))
	bCaps := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--caps", "io", "--build-only", ioScript}))
	bCc := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--check-contracts", "--build-only", ioScript}))
	bShk := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--shake", "--build-only", ioScript}))
	bFst := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--fast", "--build-only", ioScript}))
	paths12 := []any{
		xarStripOneNl(alVecGetOr(bBase, 1, "")),
		xarStripOneNl(alVecGetOr(bO2, 1, "")),
		xarStripOneNl(alVecGetOr(bCaps, 1, "")),
		xarStripOneNl(alVecGetOr(bCc, 1, "")),
		xarStripOneNl(alVecGetOr(bShk, 1, "")),
		xarStripOneNl(alVecGetOr(bFst, 1, "")),
	}
	stB0 := sysLstat(alHead(paths12))
	stS0 := sysLstat(alCat(alHead(paths12), ".sha256"))
	ok12 := alAnd(
		(alVecGetOr(bBase, 0, 1) == 0),
		func() any {
			return alAnd(
				(alVecGetOr(bO2, 0, 1) == 0),
				func() any {
					return alAnd(
						(alVecGetOr(bCaps, 0, 1) == 0),
						func() any {
							return alAnd(
								(alVecGetOr(bCc, 0, 1) == 0),
								func() any {
									return alAnd(
										(alVecGetOr(bShk, 0, 1) == 0),
										func() any {
											return alAnd(
												(alVecGetOr(bFst, 0, 1) == 0),
												func() any {
													return alAnd(
														xarStAllDistinctP(paths12),
														func() any {
															return alAnd(
																xarRegStatP(stB0),
																func() any {
																	return alAnd(
																		((nth(2, stB0) & 4095) == 448),
																		func() any {
																			return alAnd(xarRegStatP(stS0), func() any { return ((nth(2, stS0) & 4095) == 384) })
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
	st12 := xarStRecord(
		ok12,
		"distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast",
		func() any { if alTruthy(ok12) { return "6 distinct 0700/0600 entries" }; return "cache key collision or build error" }(),
		st11,
	)
	spScript := xarPathJoin(work, "script_path_check.aln")
	_wsp := writeFile(
		spScript,
		"(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n",
	)
	r13Sp := xarStExec(append(base, []any{"--cache-dir", cacheDir, spScript}))
	wantSp := xarRealpath(spScript)
	r13Cold := xarStExec(append(base, []any{"--cache-dir", cacheDir, fastScript}))
	r13Warm := xarStExec(append(base, []any{"--cache-dir", cacheDir, fastScript}))
	ok13 := ((alVecGetOr(r13Sp, 0, 1) == 0) &&
		(!(wantSp == nil)) &&
		alEqual(xarStripOneNl(alVecGetOr(r13Sp, 1, "")), wantSp) &&
		(alVecGetOr(r13Cold, 0, 1) == 0) &&
		alEqual(alVecGetOr(r13Cold, 1, ""), "fast-ok\n") &&
		(alVecGetOr(r13Warm, 0, 1) == 0) &&
		alEqual(alVecGetOr(r13Warm, 1, ""), "fast-ok\n") &&
		(alVecGetOr(r13Warm, 3, 0) < alVecGetOr(r13Cold, 3, 0)) &&
		(alVecGetOr(r13Warm, 3, 0) < 50000000))
	st13 := xarStRecord(
		ok13,
		"fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH",
		alCat("cold=", xarFormatMs(alVecGetOr(r13Cold, 3, 0)), "ms, warm=", xarFormatMs(alVecGetOr(r13Warm, 3, 0)), "ms"),
		st12,
	)
	return st13
}

// Execute the 26-check built-in self-test suite in an isolated temporary workspace.
// !caps: (!io !fs !exec !try)
func xarRunSelfTest(opts XarOpts, selfExe string, selfDir string, mnts any) int64 {
	return xarLetOkWith(
		e(xarErr(e, 1)),
		(cli(
			xarResolveTool(
				alMapGetOr(opts, "cli", nil),
				selfDir,
				[]any{"alien"},
				"alien CLI",
				"--cli",
				mnts,
			),
		))(
			compiler(
				xarResolveTool(
					alMapGetOr(opts, "compiler", nil),
					selfDir,
					[]any{"alien-compiler", "xa_stage2"},
					"compiler",
					"--compiler",
					mnts,
				),
			),
			work(xarMktempDir("alien-run-selftest")),
		),
		func() any {
			procEnv := xarLoadProcEnv()
			gcSize := alMapGetOr(opts, "gc-size", nil)
			cliRp := xarRealpath(cli)
			compRp := xarRealpath(compiler)
			cliAbs := func() any { if (!(cliRp == nil)) { return cliRp }; return cli }()
			compAbs := func() any { if (!(compRp == nil)) { return compRp }; return compiler }()
			rawBase := xarStBaseCmd(selfExe, cliAbs, compAbs, gcSize)
			base := func() any { if alEqual(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1") { return append([]any{"/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"}, rawBase) }; return rawBase }()
			libDir := xarPathJoin(work, "lib")
			subDir := xarPathJoin(libDir, "sub")
			cacheDir := xarPathJoin(work, "cache")
			tmpRoot := xarPathJoin(work, "tmproot")
			realSymTgt := xarPathJoin(work, "real_cache")
			symCache := xarPathJoin(work, "sym_cache")
			symWork := xarPathJoin(work, "sym_work")
			symLib := xarPathJoin(work, "sym_lib")
			unusedCache := xarPathJoin(work, "unused_nocache_dir")
			modLeaf := xarPathJoin(subDir, "leaf.aln")
			modWrap := xarPathJoin(libDir, "wrap.aln")
			appScript := xarPathJoin(work, "app.aln")
			argsScript := xarPathJoin(work, "args.aln")
			exitScript := xarPathJoin(work, "exit_code.aln")
			notcScript := xarPathJoin(work, "notc.aln")
			sysMkdir(libDir)
			sysMkdir(subDir)
			sysMkdir(tmpRoot)
			sysMkdir(realSymTgt)
			sysExec([]any{"ln", "-s", realSymTgt, symCache}, "")
			sysExec([]any{"ln", "-s", work, symWork}, "")
			sysExec([]any{"ln", "-s", libDir, symLib}, "")
			writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n")
			writeFile(
				modWrap,
				"(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n",
			)
			writeFile(
				appScript,
				"(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n",
			)
			writeFile(
				argsScript,
				"(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n",
			)
			writeFile(
				exitScript,
				"(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n",
			)
			writeFile(
				notcScript,
				"(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n",
			)
			cmdApp := append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, appScript})
			r1 := xarStExec(cmdApp)
			b1 := xarStExec(append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript}))
			bin1 := xarTrim(alVecGetOr(b1, 1, ""))
			stamp1 := xarStInodeStamp(bin1)
			ok1 := alAnd(
				(alVecGetOr(r1, 0, 1) == 0),
				func() any {
					return alAnd(
						alEqual(alVecGetOr(r1, 1, ""), "val=15\n"),
						func() any {
							return alAnd(
								(alVecGetOr(b1, 0, 1) == 0),
								func() any {
									return alAnd(xarRegularFileP(bin1), func() any { return xarRegularFileP(alCat(bin1, ".sha256")) })
								},
							)
						},
					)
				},
			)
			st1 := xarStRecord(
				ok1,
				"cold compile + transitive --lib-dir import",
				alCat("cold=", xarFormatMs(alVecGetOr(r1, 3, 0)), "ms"),
				[]any{0, 0},
			)
			r2 := xarStExec(cmdApp)
			stamp2 := xarStInodeStamp(bin1)
			ok2 := ((alVecGetOr(r2, 0, 1) == 0) &&
				alEqual(alVecGetOr(r2, 1, ""), "val=15\n") &&
				(alLen(stamp1) > 0) &&
				alEqual(stamp1, stamp2) &&
				(alVecGetOr(r2, 3, 0) < alVecGetOr(r1, 3, 0)))
			st2 := xarStRecord(
				ok2,
				"warm cache hit (reused + faster)",
				alCat("warm=", xarFormatMs(alVecGetOr(r2, 3, 0)), "ms vs cold=", xarFormatMs(alVecGetOr(r1, 3, 0)), "ms"),
				st1,
			)
			writeFile(
				appScript,
				"(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n",
			)
			r3 := xarStExec(cmdApp)
			b3 := xarStExec(append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript}))
			bin3 := xarTrim(alVecGetOr(b3, 1, ""))
			ok3 := ((alVecGetOr(r3, 0, 1) == 0) &&
				alEqual(alVecGetOr(r3, 1, ""), "val2=15\n") &&
				(!(alEqual(bin3, bin1))))
			st3 := xarStRecord(
				ok3,
				"cache invalidation on script change",
				func() any { if alTruthy(ok3) { return "new cache key" }; return alCat("out=", alVecGetOr(r3, 1, "")) }(),
				st2,
			)
			writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n")
			r4 := xarStExec(cmdApp)
			b4 := xarStExec(append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript}))
			bin4 := xarTrim(alVecGetOr(b4, 1, ""))
			ok4 := ((alVecGetOr(r4, 0, 1) == 0) &&
				alEqual(alVecGetOr(r4, 1, ""), "val2=42\n") &&
				(!(alEqual(bin4, bin3))))
			st4 := xarStRecord(
				ok4,
				"cache invalidation on transitive module change",
				func() any { if alTruthy(ok4) { return "new cache key" }; return alCat("out=", alVecGetOr(r4, 1, "")) }(),
				st3,
			)
			r5a := xarStExec(
				append(
					base,
					[]any{"--cache-dir", cacheDir, argsScript, "--help", "--unknown", "-h", "--", "-j", "4"},
				),
			)
			r5b := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--", argsScript, "--help"}))
			ok5 := ((alVecGetOr(r5a, 0, 1) == 0) &&
				alEqual(alVecGetOr(r5a, 1, ""), "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") &&
				(alVecGetOr(r5b, 0, 1) == 0) &&
				alEqual(alVecGetOr(r5b, 1, ""), "(\"--help\")\n"))
			st5 := xarStRecord(
				ok5,
				"verbatim argument forwarding (--help/--unknown/--)",
				func() any { if alTruthy(ok5) { return "forwarded exact" }; return alCat("out=", alVecGetOr(r5a, 1, "")) }(),
				st4,
			)
			e0 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "0"}))
			e1 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "1"}))
			e2 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "2"}))
			e42 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "42"}))
			ok6 := ((alVecGetOr(e0, 0, 1) == 0) &&
				(alVecGetOr(e1, 0, 0) == 1) &&
				(alVecGetOr(e2, 0, 0) == 2) &&
				(alVecGetOr(e42, 0, 0) == 42))
			st6 := xarStRecord(
				ok6,
				"exact exit code propagation (0, 1, 2, 42)",
				alCat(alStr(alVecGetOr(e0, 0, -1)), ",", alStr(alVecGetOr(e1, 0, -1)), ",", alStr(alVecGetOr(e2, 0, -1)), ",", alStr(alVecGetOr(e42, 0, -1))),
				st5,
			)
			b7 := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--build-only", argsScript}))
			bin7 := xarStripOneNl(alVecGetOr(b7, 1, ""))
			d7 := func() any { if ((alVecGetOr(b7, 0, 1) == 0) && alTruthy(xarAbsPathP(bin7)) && alTruthy(xarExecutableP(bin7))) { return xarStExec([]any{bin7, "direct", "--ok"}) }; return []any{1, "", "", 0} }()
			bad7 := xarStExec(append(base, []any{"--build-only", "--no-cache", argsScript}))
			ok7 := ((alVecGetOr(b7, 0, 1) == 0) &&
				(alVecGetOr(d7, 0, 1) == 0) &&
				alEqual(alVecGetOr(d7, 1, ""), "(\"direct\" \"--ok\")\n") &&
				(alVecGetOr(bad7, 0, 0) == 2))
			st7 := xarStRecord(
				ok7,
				"--build-only direct exec + --no-cache conflict (rc=2)",
				func() any { if alTruthy(ok7) { return "verified" }; return alCat("rc=", alStr(alVecGetOr(b7, 0, -1)), "/", alStr(alVecGetOr(d7, 0, -1)), "/", alStr(alVecGetOr(bad7, 0, -1))) }(),
				st6,
			)
			r8a := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", argsScript, "nocache"}))
			left8a := xarStDirEntryCount(tmpRoot)
			r8b := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", exitScript, "42"}))
			left8b := xarStDirEntryCount(tmpRoot)
			r8c := xarStExecEnvNocache(
				tmpRoot,
				append(rawBase, []any{"--cache-dir", unusedCache, argsScript, "env-nocache"}),
			)
			left8c := xarStDirEntryCount(tmpRoot)
			r8d := xarStExecEnvNocache(
				tmpRoot,
				append(rawBase, []any{"--cache-dir", cacheDir, "--build-only", argsScript}),
			)
			ok8 := alAnd(
				(alVecGetOr(r8a, 0, 1) == 0),
				func() any {
					return alAnd(
						alEqual(alVecGetOr(r8a, 1, ""), "(\"nocache\")\n"),
						func() any {
							return alAnd(
								(left8a == 0),
								func() any {
									return alAnd(
										(alVecGetOr(r8b, 0, 0) == 42),
										func() any {
											return alAnd(
												(left8b == 0),
												func() any {
													return alAnd(
														(alVecGetOr(r8c, 0, 1) == 0),
														func() any {
															return alAnd(
																alEqual(alVecGetOr(r8c, 1, ""), "(\"env-nocache\")\n"),
																func() any {
																	return alAnd(
																		(left8c == 0),
																		func() any {
																			return alAnd(
																				(!alTruthy(xarDirP(unusedCache))),
																				func() any {
																					return alAnd(
																						(alVecGetOr(r8d, 0, 1) == 0),
																						func() any {
																							return xarRegularFileP(xarStripOneNl(alVecGetOr(r8d, 1, "")))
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
			st8 := xarStRecord(
				ok8,
				"--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup",
				alCat("leftover=", alStr(left8a), ",", alStr(left8b), ",", alStr(left8c)),
				st7,
			)
			r9a := xarStExec(append(base, []any{"--cache-dir", symCache, argsScript}))
			r9b := xarStExec(append(base, []any{"--cache-dir", alCat(symCache, " "), argsScript}))
			r9c := xarStExec(
				append(
					[]any{"/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symCache},
					base,
					[]any{"--cache-dir", "relcache", argsScript},
				),
			)
			r9e := xarStExec(append(base, []any{"--cache-dir", xarPathJoin(work, "ghost/../sym_cache/sub"), argsScript}))
			dangSym := xarPathJoin(work, "dang_sym")
			_ds9 := sysExec([]any{"ln", "-s", xarPathJoin(realSymTgt, "nonexistent"), dangSym}, "")
			r9j := xarStExec(append(base, []any{"--cache-dir", xarPathJoin(work, "ghost/../sym_cache/.."), argsScript}))
			r9k := xarStExec(append(base, []any{"--cache-dir", xarPathJoin(work, "ghost/../dang_sym/.."), argsScript}))
			r9l := xarStExec(append(base, []any{"--cache-dir", xarPathJoin(work, "ghost/../dang_sym/../sub"), argsScript}))
			sgidParent := xarPathJoin(work, "sgid_parent")
			_sg1 := sysMkdir(sgidParent)
			_sg2 := sysExec([]any{"chmod", "--", "2755", sgidParent}, "")
			r9d := xarStExec(append(base, []any{"--cache-dir", xarPathJoin(sgidParent, "subcache"), argsScript, "sgid-ok"}))
			realCwd9 := xarPathJoin(work, "real_cwd9")
			dangPwd9 := xarPathJoin(work, "dangling_pwd9")
			_rc9 := sysMkdir(realCwd9)
			_dp9 := sysExec([]any{"ln", "-s", xarPathJoin(work, "no_such_dir/../real_cwd9"), dangPwd9}, "")
			r9f := xarStExec(
				append(
					[]any{
						"/bin/sh",
						"-c",
						"CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
						"_",
						realCwd9,
						dangPwd9,
					},
					base,
					[]any{"--cache-dir", "okcache", argsScript, "dpwd-ok"},
				),
			)
			r9g := xarStExec(
				append(
					[]any{"/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symWork},
					base,
					[]any{"--lib-dir", "lib", "--cache-dir", cacheDir, "./app.aln"},
				),
			)
			r9h := xarStExec(
				append(
					[]any{"/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work},
					base,
					[]any{"--lib-dir", "sym_lib", "--cache-dir", cacheDir, "./app.aln"},
				),
			)
			r9i := xarStExec(
				append(
					[]any{"/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work},
					base,
					[]any{"--lib-dir", "ghost/../sym_lib", "--cache-dir", cacheDir, "./app.aln"},
				),
			)
			r9m := xarStExec(
				append(
					[]any{"/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work},
					base,
					[]any{"--lib-dir", "ghost/../sym_lib/../lib", "--cache-dir", cacheDir, "./app.aln"},
				),
			)
			tgtCnt := xarStDirEntryCount(realSymTgt)
			ok9 := alAnd(
				(!(alVecGetOr(r9a, 0, 0) == 0)),
				func() any {
					return alAnd(
						xarStrContainsP(alVecGetOr(r9a, 2, ""), "symlink"),
						func() any {
							return alAnd(
								(alVecGetOr(r9b, 0, 1) == 0),
								func() any {
									return alAnd(
										(tgtCnt == 0),
										func() any {
											return alAnd(
												(!(alVecGetOr(r9c, 0, 0) == 0)),
												func() any {
													return alAnd(
														xarStrContainsP(alVecGetOr(r9c, 2, ""), "symlink"),
														func() any {
															return alAnd(
																(!(alVecGetOr(r9e, 0, 0) == 0)),
																func() any {
																	return alAnd(
																		xarStrContainsP(alVecGetOr(r9e, 2, ""), "symlink"),
																		func() any {
																			return alAnd(
																				(!(alVecGetOr(r9j, 0, 0) == 0)),
																				func() any {
																					return alAnd(
																						xarStrContainsP(alVecGetOr(r9j, 2, ""), "symlink"),
																						func() any {
																							return alAnd(
																								(!(alVecGetOr(r9k, 0, 0) == 0)),
																								func() any {
																									return alAnd(
																										xarStrContainsP(alVecGetOr(r9k, 2, ""), "symlink"),
																										func() any {
																											return alAnd(
																												(!(alVecGetOr(r9l, 0, 0) == 0)),
																												func() any {
																													return alAnd(
																														xarStrContainsP(alVecGetOr(r9l, 2, ""), "symlink"),
																														func() any {
																															return alAnd(
																																(alVecGetOr(r9d, 0, 1) == 0),
																																func() any {
																																	return alAnd(
																																		alEqual(alVecGetOr(r9d, 1, ""), "(\"sgid-ok\")\n"),
																																		func() any {
																																			return alAnd(
																																				(alVecGetOr(r9f, 0, 1) == 0),
																																				func() any {
																																					return alAnd(
																																						alEqual(alVecGetOr(r9f, 1, ""), "(\"dpwd-ok\")\n"),
																																						func() any {
																																							return alAnd(
																																								(alVecGetOr(r9g, 0, 1) == 0),
																																								func() any {
																																									return alAnd(
																																										alEqual(alVecGetOr(r9g, 1, ""), "val2=42\n"),
																																										func() any {
																																											return alAnd(
																																												(!(alVecGetOr(r9h, 0, 0) == 0)),
																																												func() any {
																																													return alAnd(
																																														xarStrContainsP(alVecGetOr(r9h, 2, ""), "symlink"),
																																														func() any {
																																															return alAnd(
																																																(!(alVecGetOr(r9i, 0, 0) == 0)),
																																																func() any {
																																																	return alAnd(
																																																		xarStrContainsP(alVecGetOr(r9i, 2, ""), "symlink"),
																																																		func() any {
																																																			return alAnd(
																																																				(!(alVecGetOr(r9m, 0, 0) == 0)),
																																																				func() any {
																																																					return xarStrContainsP(alVecGetOr(r9m, 2, ""), "symlink")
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
			st9 := xarStRecord(
				ok9,
				"cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)",
				alCat("rc=", alStr(alVecGetOr(r9a, 0, -1)), "/", alStr(alVecGetOr(r9c, 0, -1)), "/", alStr(alVecGetOr(r9e, 0, -1)), "/", alStr(alVecGetOr(r9g, 0, -1)), "/", alStr(alVecGetOr(r9h, 0, -1)), "/", alStr(alVecGetOr(r9i, 0, -1)), ", target-entries=", alStr(tgtCnt)),
				st8,
			)
			st13 := xarStRunSafetyAndSpeed(base, work, cacheDir, st9)
			r14a := xarStExec(append(base, []any{"--cache-dir", cacheDir, notcScript}))
			r14b := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--no-typecheck", notcScript}))
			r14c := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", "--no-typecheck", notcScript}))
			b14a := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--build-only", argsScript}))
			b14b := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--no-typecheck", "--build-only", argsScript}))
			bin14a := xarStripOneNl(alVecGetOr(b14a, 1, ""))
			bin14b := xarStripOneNl(alVecGetOr(b14b, 1, ""))
			ok14 := alAnd(
				(!(alVecGetOr(r14a, 0, 0) == 0)),
				func() any {
					return alAnd(
						alOr(
							xarStrContainsP(alVecGetOr(r14a, 2, ""), "Type error"),
							func() any {
								return xarStrContainsP(alVecGetOr(r14a, 1, ""), "Type error")
							},
						),
						func() any {
							return alAnd(
								(alVecGetOr(r14b, 0, 1) == 0),
								func() any {
									return alAnd(
										alEqual(alVecGetOr(r14b, 1, ""), "2\n"),
										func() any {
											return alAnd(
												(alVecGetOr(r14c, 0, 1) == 0),
												func() any {
													return alAnd(
														alEqual(alVecGetOr(r14c, 1, ""), "2\n"),
														func() any {
															return alAnd(
																(alVecGetOr(b14a, 0, 1) == 0),
																func() any {
																	return alAnd(
																		(alVecGetOr(b14b, 0, 1) == 0),
																		func() any {
																			return alAnd(
																				xarRegularFileP(bin14a),
																				func() any {
																					return alAnd(xarRegularFileP(bin14b), func() any { return (!(alEqual(bin14a, bin14b))) })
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
			st14 := xarStRecord(
				ok14,
				"--no-typecheck bypass + cache key separation",
				func() any { if alTruthy(ok14) { return "distinct cache keys" }; return alCat("rc=", alStr(alVecGetOr(r14a, 0, -1)), "/", alStr(alVecGetOr(r14b, 0, -1)), "/", alStr(alVecGetOr(r14c, 0, -1))) }(),
				st13,
			)
			strictScript := xarPathJoin(work, "strict_ok.aln")
			_w15 := writeFile(strictScript, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n")
			r15Cf := xarStExec(append(base, []any{"--strict-types", "--no-typecheck", strictScript}))
			r15Run := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--strict-types", strictScript}))
			b15d := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--build-only", strictScript}))
			b15n := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--no-typecheck", "--build-only", strictScript}))
			b15s := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--strict-types", "--build-only", strictScript}))
			bin15d := xarStripOneNl(alVecGetOr(b15d, 1, ""))
			bin15n := xarStripOneNl(alVecGetOr(b15n, 1, ""))
			bin15s := xarStripOneNl(alVecGetOr(b15s, 1, ""))
			ok15s := alAnd(
				(!(alVecGetOr(r15Cf, 0, 0) == 0)),
				func() any {
					return alAnd(
						xarStrContainsP(
							alVecGetOr(r15Cf, 2, ""),
							"--strict-types cannot be combined with --no-typecheck",
						),
						func() any {
							return alAnd(
								(alVecGetOr(r15Run, 0, 1) == 0),
								func() any {
									return alAnd(
										alEqual(alVecGetOr(r15Run, 1, ""), "strict-ok\n"),
										func() any {
											return alAnd(
												(alVecGetOr(b15d, 0, 1) == 0),
												func() any {
													return alAnd(
														(alVecGetOr(b15n, 0, 1) == 0),
														func() any {
															return alAnd(
																(alVecGetOr(b15s, 0, 1) == 0),
																func() any {
																	return alAnd(
																		xarRegularFileP(bin15d),
																		func() any {
																			return alAnd(
																				xarRegularFileP(bin15n),
																				func() any {
																					return alAnd(
																						xarRegularFileP(bin15s),
																						func() any {
																							return ((!(alEqual(bin15s, bin15d))) && (!(alEqual(bin15s, bin15n))))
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
			st15s := xarStRecord(
				ok15s,
				"--strict-types flag parsing, --no-typecheck conflict, and distinct cache key",
				func() any { if alTruthy(ok15s) { return "3 distinct tc/no-tc/strict cache keys" }; return alCat("cf=", alStr(alVecGetOr(r15Cf, 0, -1)), " run=", alStr(alVecGetOr(r15Run, 0, -1))) }(),
				st14,
			)
			st23 := xarStRunAuditChecks(
				selfExe,
				cliAbs,
				compAbs,
				base,
				work,
				cacheDir,
				xarPathJoin(work, "fast_hello.aln"),
				st15s,
			)
			stFinal := xarStRunEntryChecks(cliAbs, base, work, st23)
			xarRmTempDir(work)
			print(alCat("alien-run self-test: ", alStr(alVecGetOr(stFinal, 0, 0)), " passed, ", alStr(alVecGetOr(stFinal, 1, 1)), " failed"))
			if (alVecGetOr(stFinal, 1, 1) == 0) {
				return 0
			} else {
				return 1
			}
		}(),
	)
}

// Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
// !caps: (!io !fs !exec !try)
func xaCliMain() int64 {
	argv := sysArgv()
	argv0 := alListHeadOr(argv, "")
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	if (args == nil) {
		return xarErr("no script given (use --help for usage)", 2)
	} else {
		return xarLetOkWith(
			e(xarErr(e, 2)),
			(opts(xarParseArgsLoop(args, xarDefaultOpts())))(),
			func() any {
				if alTruthy(alMapGetOr(opts, "help", nil)) {
					return xarPrintHelp()
				} else if alTruthy(alMapGetOr(opts, "self-test", nil)) {
					selfExe := xarRealSelfExe(argv0)
					selfDir := func() any { if alTruthy(xarAbsPathP(selfExe)) { return xarDirname(selfExe) }; return "" }()
					mnts := xarLoadMountinfo()
					return xarRunSelfTest(opts, selfExe, selfDir, mnts)
				} else if (alTruthy(alMapGetOr(opts, "strict-types", nil)) &&
					alTruthy(alMapGetOr(opts, "no-typecheck", nil))) {
					return xarErr("--strict-types cannot be combined with --no-typecheck", 2)
				} else if (alTruthy(alMapGetOr(opts, "build-only", nil)) && alTruthy(alMapGetOr(opts, "no-cache", nil))) {
					return xarErr("--build-only cannot be combined with --no-cache", 2)
				} else if (alMapGetOr(opts, "script", nil) == nil) {
					return xarErr("missing <script.aln> (use --help for usage)", 2)
				} else {
					scriptPath := alMapGetOr(opts, "script", "")
					if ((alLen(scriptPath) == 0) || alTruthy(xarHasBadCtrlP(scriptPath))) {
						return xarErr("invalid script path", 1)
					} else if (!alTruthy(xarRegularFileP(scriptPath))) {
						return xarErr(alCat("script file not found or not a regular file: ", scriptPath), 1)
					} else {
						selfDir := xarRealSelfDir(argv0)
						procEnv := xarLoadProcEnv()
						procSt := xarLoadProcStatus()
						mnts := xarLoadMountinfo()
						return xarLetOkWith(
							e(xarErr(e, 1)),
							(cli(
								xarResolveTool(
									alMapGetOr(opts, "cli", nil),
									selfDir,
									[]any{"alien"},
									"alien CLI",
									"--cli",
									mnts,
								),
							))(
								compiler(
									xarResolveTool(
										alMapGetOr(opts, "compiler", nil),
										selfDir,
										[]any{"alien-compiler", "xa_stage2"},
										"compiler",
										"--compiler",
										mnts,
									),
								),
							),
							func() any {
								repoRoot := xarDetectRepoRoot(selfDir, cli)
								return xarLetOkWith(
									e(xarErr(e, 1)),
									(libDir(xarResolveLibDir(alMapGetOr(opts, "lib-dir", nil), repoRoot)))(),
									func() any {
										envNoCache := alEqual(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1")
										noCache := alOr(
											alMapGetOr(opts, "no-cache", nil),
											func() any {
												return alAnd(envNoCache, func() any { return (!(alTruthy(alMapGetOr(opts, "build-only", nil)))) })
											},
										)
										if alTruthy(noCache) {
											return xarRunNoCache(opts, cli, compiler, libDir)
										} else {
											return xarRunCached(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts)
										}
									}(),
								)
							}(),
						)
					}
				}
			}(),
		)
	}
}

