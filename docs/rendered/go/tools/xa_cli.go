// [Alien pure view (go) | 659 fns, 0 structs | 246 effectful]
// effects: sys-exec=66, io=3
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
func alVecRef(v any, i int64) any { return alAt(v, i) }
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
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

// Short-circuiting Result binder: (cons t val) binds val, (cons nil err) returns early.
// macro
func xacLetOk(bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alSym("res#"), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xac-let-ok"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Result binder with custom error handler (err-var err-expr) on (cons nil err).
// macro
func xacLetOkWith(errSpec any, bnds any, body ...any) any {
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
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alList(alSym("let"), alList(alList(alUnquote(evar), alList(alSym("cdr"), alSym("res#")))), alUnquote(ebody)), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xac-let-ok-with"), alUnquote(errSpec), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Tagged-error binder with custom error handler (err-var err-expr) on ('err . msg).
// macro
func xacLetErrWith(errSpec any, bnds any, body ...any) any {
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
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("eq"), alList(alSym("car"), alSym("res#")), alList(alSym("quote"), alSym("err"))), alList(alSym("let"), alList(alList(alUnquote(evar), alList(alSym("cdr"), alSym("res#")))), alUnquote(ebody)), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xac-let-err-with"), alUnquote(errSpec), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Tagged-pair binder for ('err . msg) | (pair-tag . (pair . val)) | (_ . val).
// macro
func xacLetTagged(errSpec any, pairTag any, valVar any, pairVar any, expr any, body ...any) any {
	evar := alHead(errSpec)
	ebody := alHead(alTail(errSpec))
	bforms := func() any { if (body == nil) { return []any{nil} }; return body }()
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(expr))), alList(alSym("if"), alList(alSym("eq"), alList(alSym("car"), alSym("res#")), alList(alSym("quote"), alSym("err"))), alList(alSym("let"), alList(alList(alUnquote(evar), alList(alSym("cdr"), alSym("res#")))), alUnquote(ebody)), alList(alSym("let*"), alList(alList(alSym("ptag#"), alUnquote(pairTag)), alList(alSym("hit#"), alList(alSym("eq"), alList(alSym("car"), alSym("res#")), alSym("ptag#"))), alList(alUnquote(valVar), alList(alSym("if"), alSym("hit#"), alList(alSym("cdr"), alList(alSym("cdr"), alSym("res#"))), alList(alSym("cdr"), alSym("res#")))), alList(alUnquote(pairVar), alList(alSym("if"), alSym("hit#"), alList(alSym("cdr"), alSym("res#")), nil))), alUnquoteSplice(bforms)))))
}

// List of string tokens, paths, or lines.
type XacStrList = []string

// CLI options map keyed by option name.
type XacOpts = map[string]any

// String set represented as a map from key to boolean presence.
type XacStrSet = map[string]bool

// Symbol set represented as a map from symbol to boolean presence.
type XacSymSet = map[AlSym]bool

// String-to-integer map (e.g., declared type arity table).
type XacStrIntMap = map[string]int64

// String-to-string map.
type XacStrMap = map[string]string

// Per-module exported type sets indexed by lowercased module name.
type XacModTypeMap = map[string]XacStrSet

// Duplicate-definition tracker mapping symbol name to (first-path . public-path-or-nil).
type XacDupSeenMap = map[string]struct{ Head string; Tail any }

// Pair of strings (e.g., (tmpdir . filepath) or (path . source)).
type XacStrPair = struct{ Head string; Tail string }

// Standard (ok-flag . value-or-error) result pair.
type XacResult[A any] = struct{ Head bool; Tail A }

// Tagged (tag . payload) result pair (e.g., 'ok/'err/'sec/'direct/'bundled/'expanded).
type XacTagged[A any] = struct{ Head AlSym; Tail A }

// Write non-empty text to stdout without duplicating a trailing newline.
// !caps: !io
func xacWriteStdout(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, -1) == 10) {
		return print(alSub(s, 0, alWrap((n - 1))))
	} else {
		return print(s)
	}
}

// print-err writes to fd 2 without truncating/seeking (unlike write-file on
// /dev/stderr) and appends one newline; drop a trailing newline so the text
// is emitted exactly once.
// !caps: !io
func xacPrintErrRaw(s string, n int64) any {
	if (alAt(s, -1) == 10) {
		return printErr(alSub(s, 0, alWrap((n - 1))))
	} else {
		return printErr(s)
	}
}

// Write text to stderr when /dev/stderr is present, falling back to stdout otherwise.
// !caps: (!io !fs)
func xacWriteStderr(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (!(sysStat("/dev/stderr") == nil)) {
		return xacPrintErrRaw(s, n)
	} else {
		return xacWriteStdout(s)
	}
}

// Print a formatted xa_cli error line to stderr and return exit code 1.
// !caps: (!io !fs)
func xacErr(msg string) int64 {
	xacWriteStderr(alCat("xa_cli: error: ", msg, "\n"))
	return 1
}

// Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
func xacNormRc(rc int64) int64 {
	if (rc < 0) {
		return alWrap((128 + alWrap((0 - rc))))
	} else {
		return rc
	}
}

// Relay captured child stdout and stderr verbatim to the CLI's own streams.
// !caps: (!io !fs)
func xacForwardIo(out string, err string) any {
	xacWriteStdout(out)
	xacWriteStderr(err)
	return nil
}

// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
func xacHexNibble(v int64) string {
	if (v < 10) {
		return bytesByte(alWrap((48 + v)))
	} else {
		return bytesByte(alWrap((87 + v)))
	}
}

// Escape a single special or invalid byte into its JSON string escape sequence.
func xacJsonEscChar(cc int64) string {
	if (cc == 92) {
		return "\\\\"
	} else if (cc == 34) {
		return "\\\""
	} else if (cc == 10) {
		return "\\n"
	} else if (cc == 13) {
		return "\\r"
	} else if (cc == 9) {
		return "\\t"
	} else {
		return alCat("\\u00", xacHexNibble((alShr(cc, 4) & 15)), xacHexNibble((cc & 15)))
	}
}

// Check whether the byte at index i is in bounds and within the UTF-8 continuation range [lo, hi].
func xacContAtP(s string, i int64, n int64, lo int64, hi int64) bool {
	return ((i < n) && (alAt(s, i) >= lo) && (alAt(s, i) <= hi))
}

// Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
// byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
// surrogate, > U+10FFFF, truncated, lone continuation).
func xacUtf8Len(s string, i int64, n int64) int64 {
	c := alAt(s, i)
	if ((c >= 194) && (c <= 223)) {
		if alTruthy(xacContAtP(s, alWrap((i + 1)), n, 128, 191)) {
			return 2
		} else {
			return 0
		}
	} else if (c == 224) {
		if (alTruthy(xacContAtP(s, alWrap((i + 1)), n, 160, 191)) &&
			alTruthy(xacContAtP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if (c == 237) {
		if (alTruthy(xacContAtP(s, alWrap((i + 1)), n, 128, 159)) &&
			alTruthy(xacContAtP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if ((c >= 225) && (c <= 239)) {
		if (alTruthy(xacContAtP(s, alWrap((i + 1)), n, 128, 191)) &&
			alTruthy(xacContAtP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if (c == 240) {
		if (alTruthy(xacContAtP(s, alWrap((i + 1)), n, 144, 191)) &&
			alTruthy(xacContAtP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xacContAtP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else if (c == 244) {
		if (alTruthy(xacContAtP(s, alWrap((i + 1)), n, 128, 143)) &&
			alTruthy(xacContAtP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xacContAtP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else if ((c >= 241) && (c <= 243)) {
		if (alTruthy(xacContAtP(s, alWrap((i + 1)), n, 128, 191)) &&
			alTruthy(xacContAtP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xacContAtP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Valid UTF-8 passes through unchanged; every byte of an invalid sequence
// becomes \u00XX; quote, backslash and controls are escaped.
func xacJsonEscLoop(s string, i int64, n int64, seg int64, acc XacStrList) string {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cc := alAt(s, i)
		if (cc < 128) {
			if ((cc == 34) || (cc == 92) || (cc < 32)) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xacJsonEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xacJsonEscChar(cc), acc2))
			} else {
				return xacJsonEscLoop(s, alWrap((i + 1)), n, seg, acc)
			}
		} else {
			ul := xacUtf8Len(s, i, n)
			if (ul > 0) {
				return xacJsonEscLoop(s, alWrap((i + ul)), n, seg, acc)
			} else {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xacJsonEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xacJsonEscChar(cc), acc2))
			}
		}
	}
}

// Escape an arbitrary byte string for safe inclusion inside a JSON string literal.
func xacJsonEsc(s any) string {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		if (n == 0) {
			return ""
		} else {
			return xacJsonEscLoop(s, 0, n, 0, nil)
		}
	}
}

// Wrap a JSON-escaped string in double quotes.
func xacJsonStr(s any) string {
	return alCat("\"", xacJsonEsc(s), "\"")
}

// Identify unsafe ASCII control bytes (NUL..US except tab/LF/CR, plus DEL) rejected in IPC/CLI inputs.
func xacBadCtrlByteP(cc int64) bool {
	return ((cc == 127) || ((cc < 32) && (!((cc == 9) || (cc == 10) || (cc == 13)))))
}

// Tail-recursively scan a string for disallowed ASCII control bytes.
func xacHasBadCtrlLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if alTruthy(xacBadCtrlByteP(alAt(s, i))) {
		return true
	} else {
		return xacHasBadCtrlLoop(s, alWrap((i + 1)), n)
	}
}

// Return true if a string contains any unsafe control byte that could corrupt IPC or generated code.
func xacHasBadCtrlP(s any) bool {
	if (s == nil) {
		return nil
	} else {
		return xacHasBadCtrlLoop(s, 0, alLen(s))
	}
}

// Identify any ASCII control byte (NUL..US including tab/LF/CR, plus DEL) forbidden in filesystem paths.
func xacBadPathCtrlByteP(cc int64) bool {
	return ((cc < 32) || (cc == 127))
}

// Tail-recursively scan a path string for disallowed ASCII control bytes (including tab/LF/CR).
func xacHasBadPathCtrlLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if alTruthy(xacBadPathCtrlByteP(alAt(s, i))) {
		return true
	} else {
		return xacHasBadPathCtrlLoop(s, alWrap((i + 1)), n)
	}
}

// Return true if a filesystem path contains any ASCII control byte (NUL..US or DEL).
func xacHasBadPathCtrlP(s any) bool {
	if (s == nil) {
		return nil
	} else {
		return xacHasBadPathCtrlLoop(s, 0, alLen(s))
	}
}

// Map a special byte to its Alien string literal escape sequence, dropping raw control bytes.
func xacLispEscChar(cc int64) string {
	if (cc == 92) {
		return "\\\\"
	} else if (cc == 34) {
		return "\\\""
	} else if (cc == 10) {
		return "\\n"
	} else if (cc == 13) {
		return "\\r"
	} else if (cc == 9) {
		return "\\t"
	} else {
		return ""
	}
}

// Tail-recursively accumulate escaped chunks for an Alien string literal.
func xacLispEscLoop(s string, i int64, n int64, seg int64, acc XacStrList) string {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cc := alAt(s, i)
		if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			rep := xacLispEscChar(cc)
			acc3 := func() any { if (alLen(rep) > 0) { return alCons(rep, acc2) }; return acc2 }()
			return xacLispEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), acc3)
		} else {
			return xacLispEscLoop(s, alWrap((i + 1)), n, seg, acc)
		}
	}
}

// Escape quotes, backslashes, and control bytes for embedding a string inside generated Alien source.
func xacLispEsc(s any) string {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		if (n == 0) {
			return ""
		} else {
			return xacLispEscLoop(s, 0, n, 0, nil)
		}
	}
}

// Format a string as a double-quoted Alien string literal.
func xacLispStr(s any) string {
	return alCat("\"", xacLispEsc(s), "\"")
}

// Tail-recursively escape embedded single quotes for POSIX single-quoted shell strings.
func xacShQuoteLoop(s string, i int64, n int64, seg int64, acc XacStrList) string {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else if (alAt(s, i) == 39) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return xacShQuoteLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons("'\\''", acc2))
	} else {
		return xacShQuoteLoop(s, alWrap((i + 1)), n, seg, acc)
	}
}

// Safely wrap a string in POSIX single quotes for shell commands and git textconv config.
func xacShQuote(s any) string {
	if (s == nil) {
		return "''"
	} else {
		return alCat("'", xacShQuoteLoop(s, 0, alLen(s), 0, nil), "'")
	}
}

// Test list membership by structural equality.
func xacListContainsP[A any](xs []A, target A) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), target) {
		return true
	} else {
		return xacListContainsP(alTail(xs), target)
	}
}

// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
func xacWsByteP(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Advance past leading ASCII whitespace to find the first non-blank index.
func xacTrimLeft(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else if alTruthy(xacWsByteP(alAt(s, i))) {
		return xacTrimLeft(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
func xacTrimRight(s string, lo int64, hi int64) int64 {
	if (hi <= lo) {
		return lo
	} else if alTruthy(xacWsByteP(alAt(s, alWrap((hi - 1))))) {
		return xacTrimRight(s, lo, alWrap((hi - 1)))
	} else {
		return hi
	}
}

// Strip leading and trailing ASCII whitespace, returning empty string for nil.
func xacTrim(s any) string {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		lo := xacTrimLeft(s, 0, n)
		hi := xacTrimRight(s, lo, n)
		return alSub(s, lo, hi)
	}
}

// Check whether a string begins with the given prefix.
func xacStartsWithP(s any, pfx any) bool {
	if ((s == nil) || (pfx == nil)) {
		return nil
	} else {
		sn := alLen(s)
		pn := alLen(pfx)
		return ((sn >= pn) && alEqual(alSub(s, 0, pn), pfx))
	}
}

// Compare needle bytes against haystack starting at pos.
func xacMatchAtLoop(hay string, pos int64, needle string, j int64, nlen int64) bool {
	if (j >= nlen) {
		return true
	} else if (alAt(hay, alWrap((pos + j))) == alAt(needle, j)) {
		return xacMatchAtLoop(hay, pos, needle, alWrap((j + 1)), nlen)
	} else {
		return nil
	}
}

// Linearly scan haystack positions for the first occurrence of needle.
func xacStrFindLoop(hay string, pos int64, maxpos int64, needle string, nlen int64) int64 {
	if (pos > maxpos) {
		return -1
	} else if alTruthy(xacMatchAtLoop(hay, pos, needle, 0, nlen)) {
		return pos
	} else {
		return xacStrFindLoop(hay, alWrap((pos + 1)), maxpos, needle, nlen)
	}
}

// Find the first index of needle in hay at or after start, returning -1 if absent.
func xacStrFindFrom(hay any, needle any, start int64) int64 {
	if ((hay == nil) || (needle == nil)) {
		return -1
	} else {
		hlen := alLen(hay)
		nlen := alLen(needle)
		if (nlen == 0) {
			return start
		} else if ((start < 0) || (alWrap((start + nlen)) > hlen)) {
			return -1
		} else {
			return xacStrFindLoop(hay, start, alWrap((hlen - nlen)), needle, nlen)
		}
	}
}

// Return true if needle occurs anywhere in hay.
func xacStrContainsP(hay any, needle any) bool {
	return (xacStrFindFrom(hay, needle, 0) >= 0)
}

// Scan forward to the next LF or CR line break, or end of string.
func xacFindNl(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else {
		cc := alAt(s, i)
		if ((cc == 10) || (cc == 13)) {
			return i
		} else {
			return xacFindNl(s, alWrap((i + 1)), n)
		}
	}
}

// Advance past leading whitespace and blank lines before extracting an error summary.
func xacSkipWsNl(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else if alTruthy(xacWsByteP(alAt(s, i))) {
		return xacSkipWsNl(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Extract the headline diagnostic line before any Backtrace section, stripping a leading LispError prefix.
func xacFirstErrLine(s any) string {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		st := xacSkipWsNl(s, 0, n)
		s1 := alSub(s, st, n)
		bt := xacStrFindFrom(s1, "\nBacktrace:", 0)
		s2 := func() any { if (bt >= 0) { return alSub(s1, 0, bt) }; return s1 }()
		nl := xacFindNl(s2, 0, alLen(s2))
		line := alSub(s2, 0, nl)
		ln := alLen(line)
		if ((ln >= 11) && alEqual(alSub(line, 0, 11), "LispError: ")) {
			return alSub(line, 11, ln)
		} else {
			return line
		}
	}
}

// Map a compiler or runtime error message to a structured JSON diagnostic error kind.
func xacClassifyErr(msg string) string {
	if alTruthy(xacStrContainsP(msg, "Security error")) {
		return "security_error"
	} else if alTruthy(xacStrContainsP(msg, "Module error")) {
		return "module_error"
	} else if (alTruthy(xacStrContainsP(msg, "Type error")) ||
		alTruthy(xacStrContainsP(msg, "Strict type error")) ||
		alTruthy(xacStrContainsP(msg, "type error"))) {
		return "type_error"
	} else if alTruthy(xacStrContainsP(msg, "Capability error")) {
		return "capability_error"
	} else if (alTruthy(xacStrContainsP(msg, "Pure error")) ||
		alTruthy(xacStrContainsP(msg, "Pure mode forbids"))) {
		return "pure_error"
	} else if alTruthy(xacStrContainsP(msg, "Contract violation")) {
		return "contract_violation"
	} else if (alTruthy(xacStrContainsP(msg, "Non-exhaustive match")) ||
		alTruthy(xacStrContainsP(msg, "Match error"))) {
		return "match_error"
	} else if (alTruthy(xacStrContainsP(msg, "parse error")) || alTruthy(xacStrContainsP(msg, "Parse error"))) {
		return "parse_error"
	} else if (alTruthy(xacStrContainsP(msg, "Unbound variable")) ||
		alTruthy(xacStrContainsP(msg, "Unbound function")) ||
		alTruthy(xacStrContainsP(msg, "Undefined function"))) {
		return "name_error"
	} else {
		return "runtime_error"
	}
}

// Scan forward to the delimiter ending a function name inside an error diagnostic.
func xacFnEndLoop(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else {
		cc := alAt(s, i)
		if ((cc == 58) || (cc == 32) || (cc == 9) || (cc == 10) || (cc == 13) || (cc == 41) || (cc == 44)) {
			return i
		} else {
			return xacFnEndLoop(s, alWrap((i + 1)), n)
		}
	}
}

// Parse the failing function name following 'in ' in a compiler or runtime error headline.
func xacExtractErrFn(msg any) string {
	if (msg == nil) {
		return ""
	} else {
		p0 := xacStrFindFrom(msg, " in ", 0)
		start := func() any {
			if (p0 >= 0) {
				return alWrap((p0 + 4))
			} else if alTruthy(xacStartsWithP(msg, "in ")) {
				return 3
			} else {
				return -1
			}
		}()
		if (start < 0) {
			return ""
		} else {
			end := xacFnEndLoop(msg, start, alLen(msg))
			if (end > start) {
				return alSub(msg, start, end)
			} else {
				return ""
			}
		}
	}
}

// Print a single-line JSON error envelope with stage, kind, function name, exit code, and elapsed ms.
// !caps: !io
func xacEmitJsonErrFn(stage string, msg string, defaultFn string, rc int64, t0 int64) int64 {
	core := xacFirstErrLine(msg)
	kind := func() any { if alEqual(stage, "cli") { return "cli_error" }; return xacClassifyErr(core) }()
	efn := xacExtractErrFn(core)
	fn := func() any { if (alLen(efn) > 0) { return efn }; return defaultFn }()
	ms := xacFormatMs((sysTimeNs() - t0))
	print(
		bytesConcat(
			[]any{
				"{\"ok\":false,\"stage\":",
				xacJsonStr(stage),
				",\"kind\":",
				xacJsonStr(kind),
				",\"fn\":",
				xacJsonStr(fn),
				",\"error\":",
				xacJsonStr(core),
				",\"rc\":",
				alStr(rc),
				",\"ms\":",
				ms,
				"}",
			},
		),
	)
	return rc
}

// Emit a JSON error envelope without a default function name.
// !caps: !io
func xacEmitJsonErr(stage string, msg string, rc int64, t0 int64) int64 {
	return xacEmitJsonErrFn(stage, msg, "", rc, t0)
}

// Report a CLI error as structured JSON when --json is set, or as a stderr message otherwise.
// !caps: (!io !fs)
func xacErrOpts(opts XacOpts, stage string, msg string, rc int64, t0 int64) int64 {
	if alTruthy(alGet(opts, "json")) {
		return xacEmitJsonErr(stage, msg, rc, t0)
	} else {
		xacWriteStderr(alCat("xa_cli: error: ", msg, "\n"))
		return rc
	}
}

// Choose the best available failure message, preferring non-empty stderr, then stdout, then a fallback.
func xacPickErrMsg(out string, err string, fallback string) string {
	te := xacTrim(err)
	if (alLen(te) > 0) {
		return err
	} else {
		to_2 := xacTrim(out)
		if (alLen(to_2) > 0) {
			return out
		} else {
			return fallback
		}
	}
}

// Scan newline-separated output for the first line matching a Lean diagnostic needle (`: error:`, `: warning:`, `sorryAx`).
func xacFindLineWith(s string, pos int64, n int64, needle string) any {
	if (pos >= n) {
		return nil
	} else {
		nl := xacFindNl(s, pos, n)
		line := xacTrim(alSub(s, pos, nl))
		nxt := func() any { if (nl < n) { return alWrap((nl + 1)) }; return n }()
		if ((alLen(line) > 0) && alTruthy(xacStrContainsP(line, needle))) {
			return line
		} else {
			return xacFindLineWith(s, nxt, n, needle)
		}
	}
}

// Pick the actual Lean 4 error/warning diagnostic line ahead of informational `#print axioms` stdout lines.
func xacPickLeanErrMsg(out string, err string, fallback string) string {
	full := alCat(err, "\n", out)
	return alOr(
		xacFindLineWith(full, 0, alLen(full), ": error:"),
		func() any {
			return alOr(
				xacFindLineWith(full, 0, alLen(full), "error:"),
				func() any {
					return alOr(
						xacFindLineWith(full, 0, alLen(full), "sorryAx"),
						func() any {
							return alOr(
								xacFindLineWith(full, 0, alLen(full), ": warning:"),
								func() any {
									return xacPickErrMsg(out, err, fallback)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Format a nanosecond duration as milliseconds rounded to one decimal place.
func xacFormatMs(dtNs int64) string {
	safeDt := func() any { if (dtNs < 0) { return 0 }; return dtNs }()
	tenths := alDiv((safeDt + 50000), 100000)
	whole := alDiv(tenths, 10)
	frac := alMod(tenths, 10)
	return alCat(alStr(whole), ".", alStr(frac))
}

// Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits.
func xacParseUintLoop(s string, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xacParseUintLoop(s, alWrap((i + 1)), n, ((acc * 10) + alWrap((c - 48))))
		} else {
			return nil
		}
	}
}

// Parse a non-empty unsigned decimal integer string for numeric CLI flags and PIDs.
func xacParseUint(s any) any {
	if ((s == nil) || (!stringp(s))) {
		return nil
	} else {
		n := alLen(s)
		if (n == 0) {
			return nil
		} else {
			return xacParseUintLoop(s, 0, n, 0)
		}
	}
}

// Scan backward to find the last '/' separator in a path, or -1 if none.
func xacLastSlash(s string, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 47) {
		return i
	} else {
		return xacLastSlash(s, alWrap((i - 1)))
	}
}

// Return the parent directory portion of a POSIX path.
func xacDirname(path string) string {
	n := alLen(path)
	idx := xacLastSlash(path, alWrap((n - 1)))
	if (idx < 0) {
		return "."
	} else if (idx == 0) {
		return "/"
	} else {
		return alSub(path, 0, idx)
	}
}

// Join a directory and filename with a single slash separator.
func xacPathJoin(dir string, name string) string {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, -1) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Test whether a CLI token starts with '-', indicating an option flag.
func xacStartsWithDash(s string) bool {
	return ((alLen(s) > 0) && (alAt(s, 0) == 45))
}

// Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so CLI file checks emit diagnostics.
// !caps: (!fs-ro !try)
func xacTryStat(path string) any {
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
func xacTryLstat(path string) any {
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
func xacRegularFileP(path string) bool {
	st := xacTryStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && ((nth(2, st) & 61440) == 32768))
}

// Check via sys-stat that a non-directory path has at least one execute permission bit.
// !caps: (!fs-ro !try)
func xacExecutableP(path string) bool {
	st := xacTryStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Return a file's byte length from sys-stat, or 0 if stat fails.
// !caps: (!fs-ro !try)
func xacFileSize(path string) int64 {
	return alListHeadOr(xacTryStat(path), 0)
}

// Check whether a path is non-empty and starts with '/'.
func xacAbsPathP(p any) bool {
	return ((!(p == nil)) && (alLen(p) > 0) && (alAt(p, 0) == 47))
}

// Check via a precomputed sys-stat tuple whether a path is a regular file (S_IFREG).
// local
func xacStatRegularP(st any) bool {
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && ((nth(2, st) & 61440) == 32768))
}

// Check via a precomputed sys-stat tuple whether a path is an executable regular file (S_IFREG + x-bit).
// local
func xacStatRegularExecP(st any) bool {
	return alAnd(
		(!(st == nil)),
		func() any {
			return alAnd(
				(!(alTruthy(nth(3, st)))),
				func() any {
					return func() any {
						mode := nth(2, st)
						return (((mode & 61440) == 32768) && (!((mode & 73) == 0)))
					}()
				},
			)
		},
	)
}

// Check via a single sys-stat that a path exists, is a regular file (S_IFREG), and has an execute bit.
// !caps: (!fs-ro !try)
func xacRegularExecP(path string) bool {
	return xacStatRegularExecP(xacTryStat(path))
}

// Return (path . stat-tuple) for the first absolute, regular, executable path from a candidate list, or nil.
// local
// !caps: (!fs-ro !try)
func xacProbeExecSt(paths XacStrList) any {
	if (paths == nil) {
		return nil
	} else {
		p := alHead(paths)
		if alTruthy(xacAbsPathP(p)) {
			st := xacTryStat(p)
			if alTruthy(xacStatRegularExecP(st)) {
				return alCons(p, st)
			} else {
				return xacProbeExecSt(alTail(paths))
			}
		} else {
			return xacProbeExecSt(alTail(paths))
		}
	}
}

// Return the first absolute, regular, executable path from a candidate list.
// !caps: (!fs-ro !try)
func xacProbeExec(paths XacStrList) any {
	hit := xacProbeExecSt(paths)
	if (hit == nil) {
		return nil
	} else {
		return alHead(hit)
	}
}

// Security: only absolute $PATH entries without "."/".." segments are searched (never `command -v`, which in bash's
// POSIX mode turns an empty or "." entry into "$PWD/./tool"), so a CWD-relative or repo-planted tool is never run.
// !caps: (!fs-ro !exec !try)
func xacWhich(name string) any {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"set -f; unset -f printf test 2>/dev/null; case \"$1\" in ''|*/*) exit 1;; esac; IFS=:; for _d in $PATH; do case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ]; then printf %s \"$_p\"; exit 0; fi; done; exit 1",
			"_",
			name,
		},
		"",
	)
	rc := nth(0, ex)
	out := xacTrim(nth(1, ex))
	if ((rc == 0) && alTruthy(xacAbsPathP(out)) && alTruthy(xacExecutableP(out))) {
		return out
	} else {
		return nil
	}
}

// POSIX shell trust predicates for tool discovery (the lib/exp/sh.aln policy): same-named shell functions are unset
// and external tools run with PATH pinned; upg_ok/chk/anc_ok vet ownership and writability of every ancestor up to /,
// chk_hit vets a hit and its readlink -f target, and path_hit prints the first vetted absolute-$PATH match.
func xacShTrustFns() string {
	return "set -f; unset -f ls id getent readlink printf test 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_ww() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; esac; return 0; }; under_home() { case \"$HOME\" in /*) ;; *) return 1;; esac; h=\"$HOME\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || true); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || true); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_ww \"$hd\" && no_ww \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_ww \"$rhd\" && no_ww \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _ifs=\"$IFS\"; IFS=:; set -f; for _d in $PATH; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )"
}

// Strip trailing '/' characters from a non-root path so lstat inspects the link itself.
func xacStripTrailingSlashesLoop(p string, hi int64) string {
	if ((hi > 1) && (alAt(p, alWrap((hi - 1))) == 47)) {
		return xacStripTrailingSlashesLoop(p, alWrap((hi - 1)))
	} else {
		return alSub(p, 0, hi)
	}
}

// Return path with any redundant trailing slashes removed while preserving root "/".
func xacStripTrailingSlashes(p string) string {
	n := alLen(p)
	if (n <= 1) {
		return p
	} else {
		return xacStripTrailingSlashesLoop(p, n)
	}
}

// Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK = 0120000).
// !caps: (!fs-ro !try)
func xacLstatSymlinkP(p string) bool {
	st := xacTryLstat(p)
	return ((!(st == nil)) && ((nth(2, st) & 61440) == 40960))
}

// Check via sys-lstat whether a path entry itself is a non-symlink regular file (S_IFREG = 0100000).
// !caps: (!fs-ro !try)
func xacLstatRegularP(p string) bool {
	st := xacTryLstat(p)
	return ((!(st == nil)) && ((nth(2, st) & 61440) == 32768))
}

// Tail-recursively split a path string on '/' into non-empty path segments.
func xacSplitPathSegsLoop(s string, i int64, n int64, start int64, acc XacStrList) XacStrList {
	if (i >= n) {
		return reverse(func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }())
	} else if (alAt(s, i) == 47) {
		acc2 := func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }()
		return xacSplitPathSegsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), acc2)
	} else {
		return xacSplitPathSegsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Split a POSIX path into its non-empty '/' delimited segments.
func xacSplitPathSegs(s string) XacStrList {
	return xacSplitPathSegsLoop(s, 0, alLen(s), 0, nil)
}

// Pop the last component of a canonical absolute path, clamping at root "/".
func xacPathParent(cur string) string {
	n := alLen(cur)
	if (n <= 1) {
		return "/"
	} else {
		idx := xacLastSlash(cur, alWrap((n - 1)))
		if (idx <= 0) {
			return "/"
		} else {
			return alSub(cur, 0, idx)
		}
	}
}

// Walk canonical path segments via sys-lstat and sys-readlink (capped at 40 hops), matching readlink -f or -m.
// !caps: (!fs-ro !try)
func xacRealpathLoop(cur string, segs XacStrList, hops int64, allowMissing bool, trail bool) any {
	if (hops > 40) {
		return nil
	} else if (segs == nil) {
		if ((!alTruthy(allowMissing)) && alTruthy(trail) && (!(alEqual(cur, "/")))) {
			st := xacTryLstat(cur)
			if ((!(st == nil)) && (nth(3, st) == nil)) {
				return nil
			} else {
				return cur
			}
		} else {
			return cur
		}
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xacRealpathLoop(cur, rem, hops, allowMissing, trail)
		} else if alEqual(seg, "..") {
			return xacRealpathLoop(xacPathParent(cur), rem, hops, allowMissing, trail)
		} else {
			nextP := func() any { if alEqual(cur, "/") { return alCat("/", seg) }; return alCat(cur, "/", seg) }()
			st := xacTryLstat(nextP)
			if ((!(st == nil)) && ((nth(2, st) & 61440) == 40960)) {
				target := sysReadlink(nextP)
				if ((target == nil) || (alLen(target) == 0) || alTruthy(xacHasBadCtrlP(target))) {
					return nil
				} else {
					ttrail := ((alLen(target) > 1) && (alAt(target, -1) == 47))
					tsegs := xacSplitPathSegs(target)
					ntrail := func() any { if (rem == nil) { return alOr(trail, func() any { return ttrail }) }; return trail }()
					base := func() any { if alTruthy(xacAbsPathP(target)) { return "/" }; return cur }()
					return xacRealpathLoop(base, append(tsegs, rem), alWrap((hops + 1)), allowMissing, ntrail)
				}
			} else if alTruthy(allowMissing) {
				return xacRealpathLoop(nextP, rem, hops, true, trail)
			} else if (rem == nil) {
				return xacRealpathLoop(nextP, nil, hops, nil, trail)
			} else if ((!(st == nil)) && (!(nth(3, st) == nil))) {
				return xacRealpathLoop(nextP, rem, hops, nil, trail)
			} else {
				return nil
			}
		}
	}
}

// Canonicalize path using native syscalls without forking; allow-missing selects readlink -m vs -f rules.
// !caps: (!fs-ro !try)
func xacRealpathCore(path any, allowMissing bool) any {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xacHasBadCtrlP(path))) {
		return nil
	} else {
		trail := ((alLen(path) > 1) && (alAt(path, -1) == 47))
		absP := func() any {
			if alTruthy(xacAbsPathP(path)) {
				return path
			} else {
				cwd := xacCurrentDir()
				if (cwd == nil) {
					return nil
				} else {
					return xacPathJoin(cwd, path)
				}
			}
		}()
		if (absP == nil) {
			return nil
		} else {
			return xacRealpathLoop("/", xacSplitPathSegs(absP), 0, allowMissing, trail)
		}
	}
}

// Canonical absolute path of PATH (symlinks resolved, matching readlink -f) or nil.
// !caps: (!fs-ro !try)
func xacRealpath(path any) any {
	return xacRealpathCore(path, nil)
}

// Canonical absolute path of PATH allowing missing components (matching readlink -m) or nil.
// !caps: (!fs-ro !try)
func xacRealpathMissing(path any) any {
	return xacRealpathCore(path, true)
}

// Directory of the running binary, read from /proc/self/exe without forking (Linux, never argv[0]/CWD); without
// /proc (macOS) an absolute argv[0], or a relative one containing '/' (`build/alien`) canonicalized against the CWD.
// !caps: (!fs-ro !try)
func xacRealSelfDir(argv0 string) string {
	out := sysReadlink("/proc/self/exe")
	if ((!(out == nil)) && (alLen(out) > 1) && alTruthy(xacAbsPathP(out))) {
		return xacDirname(out)
	} else if alTruthy(xacAbsPathP(argv0)) {
		return xacDirname(argv0)
	} else if ((alLen(argv0) > 0) && (stringFind(argv0, "/", 0) >= 0)) {
		rp := xacRealpath(argv0)
		if (stringp(rp) && alTruthy(xacAbsPathP(rp))) {
			return xacDirname(rp)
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
func xacHostIsMacosP() bool {
	return alAnd(
		(xacTryLstat("/proc/self") == nil),
		func() any {
			return xacRegularFileP("/System/Library/CoreServices/SystemVersion.plist")
		},
	)
}

// Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
// on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
// !caps: (!fs-ro !try)
func xacAppleOsSymlinkTarget(p string) any {
	if ((alEqual(p, "/tmp") || alEqual(p, "/var")) && alTruthy(xacHostIsMacosP())) {
		r := xaTry(
			func() any {
				return sysReadlink(p)
			},
		)
		tg := func() any { if alEq(alAt(r, 0), alSym("ok")) { return alAt(r, 1) }; return nil }()
		phys := alCat("/private", p)
		if (stringp(tg) &&
			(alEqual(tg, alCat("private", p)) || alEqual(tg, phys)) &&
			(!alTruthy(xacLstatSymlinkP("/private"))) &&
			(!alTruthy(xacLstatSymlinkP(phys))) &&
			alTruthy(xacDirP(phys))) {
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
func xacShPortableFns() string {
	return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "
}

// Join a candidate binary name onto dir only when dir is an absolute path.
func xacAbsJoin(dir string, name string) string {
	if alTruthy(xacAbsPathP(dir)) {
		return xacPathJoin(dir, name)
	} else {
		return ""
	}
}

// Tail-recursively join candidate tool binary names onto an absolute directory path.
func xacJoinAllLoop(dir string, names XacStrList, acc XacStrList) XacStrList {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xacJoinAllLoop(dir, alTail(names), alCons(xacAbsJoin(dir, alHead(names)), acc))
	}
}

// NOTE: the "self-dir" parameter threaded through the CLI is really argv[0]; the
// real directory of the running binary is computed lazily via /proc/$PPID/exe.
// Map candidate tool binary names onto an absolute directory path for sibling probing.
func xacJoinAll(dir string, names XacStrList) XacStrList {
	return xacJoinAllLoop(dir, names, nil)
}

// The real executable (kernel view, symlinks resolved) is always consulted first;
// argv0 is only a fallback when /proc is unavailable.  Never trust a dir next to a symlink.
// Returns (path . stat-tuple-or-nil), or nil if no tool is found.
// local
// !caps: (!fs-ro !exec !try)
func xacFindToolSt(argv0 string, names XacStrList) any {
	d := xacRealSelfDir(argv0)
	hit := xacProbeExecSt(xacJoinAll(d, names))
	if (!(hit == nil)) {
		return hit
	} else {
		w := xacWhichFirst(names)
		if (w == nil) {
			return nil
		} else {
			return alCons(w, nil)
		}
	}
}

// Resolve a sibling tool next to the running binary or via trusted PATH lookup.
// !caps: (!fs-ro !exec !try)
func xacFindTool(argv0 string, names XacStrList) any {
	hit := xacFindToolSt(argv0, names)
	if (hit == nil) {
		return nil
	} else {
		return alHead(hit)
	}
}

// Resolve the first candidate tool name available via trusted absolute PATH lookup.
// !caps: (!fs-ro !exec !try)
func xacWhichFirst(names XacStrList) any {
	if (names == nil) {
		return nil
	} else {
		hit := xacWhich(alHead(names))
		if (!(hit == nil)) {
			return hit
		} else {
			return xacWhichFirst(alTail(names))
		}
	}
}

// Read $TMPDIR without forking via /proc/self/environ, defaulting to /tmp when unset or empty.
// local
// !caps: (!fs-ro !exec !try)
func xacTmpBase() string {
	td := xacGetenv("TMPDIR")
	if (stringp(td) && (alLen(td) > 0)) {
		return td
	} else {
		return "/tmp"
	}
}

// Create a mode-0700 private temporary directory under $TMPDIR or /tmp using a single mktemp exec when possible.
// !caps: (!fs-ro !exec !try)
func xacMktempDir(pfx string) XacResult[string] {
	template := xacPathJoin(xacTmpBase(), alCat(pfx, ".XXXXXX"))
	ex := sysExec([]any{"mktemp", "-d", "--", template}, "")
	rc := nth(0, ex)
	out := xacTrim(nth(1, ex))
	if ((rc == 0) && (alLen(out) > 0)) {
		st := xacTryLstat(out)
		if ((!(st == nil)) && ((nth(2, st) & 4095) == 448)) {
			return alCons(true, out)
		} else {
			ch0 := sysExec([]any{"chmod", "--", "00700", out}, "")
			ch := func() any { if (nth(0, ch0) == 0) { return ch0 }; return sysExec([]any{"chmod", "--", "0700", out}, "") }()
			if (nth(0, ch) == 0) {
				return alCons(true, out)
			} else {
				xacRmTempDir(out)
				return alCons(nil, "failed to create private temporary directory")
			}
		}
	} else {
		return alCons(nil, "failed to create private temporary directory")
	}
}

// Recursively delete a temporary directory created by the CLI.
// !caps: !exec
func xacRmTempDir(dir any) any {
	if ((!(dir == nil)) && (alLen(dir) > 0)) {
		_ = sysExec([]any{"/bin/rm", "-rf", "--", dir}, "")
		return nil
	} else {
		return nil
	}
}

// Return true when every byte of s is an ASCII hex digit or '-'.
// local
func xacUuidCharsP(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70)) || (c == 45)) {
			return xacUuidCharsP(s, alWrap((i + 1)), n)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Read a 36-byte kernel CSPRNG UUID from /proc/sys/kernel/random/uuid without forking, or nil if unavailable.
// local
// !caps: (!fs-ro !try)
func xacReadProcUuid() any {
	r := xaTry(
		func() any {
			return readFile("/proc/sys/kernel/random/uuid")
		},
	)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		s := xacTrim(alAt(r, 1))
		n := alLen(s)
		if ((n >= 36) && (n <= 64) && alTruthy(xacUuidCharsP(s, 0, n))) {
			return s
		} else {
			return nil
		}
	}
}

// Read the effective UID from procfs, or return nil if it cannot be established without a fork.
// local
// !caps: (!fs-ro !try)
func xacProcEuid() any {
	r := xaTry(
		func() any {
			return readFile("/proc/self/status")
		},
	)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		txt := alAt(r, 1)
		n := alLen(txt)
		pos := stringFind(txt, "\nUid:\t", 0)
		if (pos < 0) {
			return nil
		} else {
			p0 := alWrap((pos + 6))
			t1 := bytesFindByte(txt, p0, 9)
			if ((t1 < 0) || (alWrap((t1 + 1)) >= n)) {
				return nil
			} else {
				p1 := alWrap((t1 + 1))
				t2 := bytesFindByte(txt, p1, 9)
				euid := func() any { if (t2 > p1) { return alSub(txt, p1, t2) }; return "" }()
				if ((alLen(euid) > 0) && alTruthy(xacAllDigitsP(euid))) {
					return euid
				} else {
					return nil
				}
			}
		}
	}
}

// Restrict the pre-created staging-file path to callers proven not to be root.
// local
// !caps: (!fs-ro !try)
func xacProcEuidNonzeroP() bool {
	euid := xacProcEuid()
	return alAnd(euid, func() any { return (!(alEqual(euid, "0"))) })
}

// Check whether Linux kernel fs.protected_symlinks is enabled ("1") via /proc without forking.
// local
// !caps: (!fs-ro !try)
func xacProtectedSymlinksP() bool {
	r := xaTry(
		func() any {
			return readFile("/proc/sys/fs/protected_symlinks")
		},
	)
	return (alEq(alAt(r, 0), alSym("ok")) && alEqual(xacTrim(alAt(r, 1)), "1"))
}

// Verify dir is safe for a pre-created mode-0600 CSPRNG staging file without a staging subdirectory:
// standard root-owned sticky temp dirs (/tmp, /var/tmp, /dev/shm) verified via lstat (non-symlink + sticky bit)
// under a non-root EUID with kernel protected_symlinks enabled, or a non-group/world-writable dir under a non-root EUID.
// local
// !caps: (!fs-ro !try)
func xacStagingDirSafeForFileP(dir string) bool {
	if (alEqual(dir, "/tmp") || alEqual(dir, "/var/tmp") || alEqual(dir, "/dev/shm")) {
		st := xacTryLstat(dir)
		return alAnd(
			(!(st == nil)),
			func() any {
				return alAnd(
					(!(nth(3, st) == nil)),
					func() any {
						return func() any {
							mode := nth(2, st)
							return alAnd(
								((mode & 61440) == 16384),
								func() any {
									return alAnd(
										(!((mode & 512) == 0)),
										func() any {
											return alAnd(xacProcEuidNonzeroP(), func() any { return xacProtectedSymlinksP() })
										},
									)
								},
							)
						}()
					},
				)
			},
		)
	} else {
		st := xacTryStat(dir)
		return alAnd(
			(!(st == nil)),
			func() any {
				return alAnd(
					(!(nth(3, st) == nil)),
					func() any {
						return func() any {
							mode := nth(2, st)
							return alAnd(
								((mode & 61440) == 16384),
								func() any {
									return alAnd(((mode & 18) == 0), func() any { return xacProcEuidNonzeroP() })
								},
							)
						}()
					},
				)
			},
		)
	}
}

// Write a private mode-0600 staging file with a kernel CSPRNG name, or return nil for directory staging.
// local
// !caps: (!fs !try)
func xacAllocStagingFile(dir string, body string) any {
	if ((alLen(dir) == 0) || (!alTruthy(xacStagingDirSafeForFileP(dir)))) {
		return nil
	} else {
		uuid := xacReadProcUuid()
		if (uuid == nil) {
			return nil
		} else {
			path := xacPathJoin(dir, alCat(".alien-build.", uuid))
			if (!(xacTryLstat(path) == nil)) {
				return nil
			} else {
				w := xaTry(
					func() any {
						return bytesWriteFile(body, path, 384)
					},
				)
				if (!(alEq(alAt(w, 0), alSym("ok")))) {
					stFail := xacTryLstat(path)
					if ((!(stFail == nil)) && (nth(3, stFail) == nil) && ((nth(2, stFail) & 61440) == 32768)) {
						_ = xaTry(
							func() any {
								return sysUnlink(path)
							},
						)
						return nil
					} else {
						return nil
					}
				} else {
					st := xacTryLstat(path)
					if ((!(st == nil)) &&
						(nth(3, st) == nil) &&
						((nth(2, st) & 61440) == 32768) &&
						(nth(0, st) == alLen(body)) &&
						((nth(2, st) & 511) == 384)) {
						return alCons(alSym("file"), path)
					} else {
						if ((!(st == nil)) && (nth(3, st) == nil) && ((nth(2, st) & 61440) == 32768)) {
							_ = xaTry(
								func() any {
									return sysUnlink(path)
								},
							)
							_ = nil
						}
						return nil
					}
				}
			}
		}
	}
}

// An explicit tool path without a slash is taken relative to the CWD ("./name"): the
// runtime never execs a bare name from the CWD, so make the intent explicit.
func xacExplicitPath(p any) any {
	if ((p == nil) || (alLen(p) == 0) || (xacLastSlash(p, alWrap((alLen(p) - 1))) >= 0)) {
		return p
	} else {
		return alCat("./", p)
	}
}

// Verify via kernel eaccess (test -x) that the current user can execute path, respecting noexec mounts and POSIX ACLs.
// !caps: (!fs-ro !exec !try)
func xacExecOkP(path string) bool {
	st := xacTryStat(path)
	if ((st == nil) ||
		alTruthy(nth(3, st)) ||
		(!((nth(2, st) & 61440) == 32768)) ||
		((nth(2, st) & 73) == 0)) {
		return nil
	} else {
		rc := nth(0, sysExec([]any{"test", "-x", path}, ""))
		if (rc == 127) {
			return (nth(0, sysExec([]any{"/bin/sh", "-c", "[ -x \"$1\" ]", "_", path}, "")) == 0)
		} else {
			return (rc == 0)
		}
	}
}

// Resolve a helper tool binary from an explicit CLI override, sibling executable dir, or trusted PATH.
// !caps: (!fs-ro !exec !try)
func xacResolveTool(opts XacOpts, key string, selfDir string, names XacStrList, label string, flag string) XacResult[string] {
	explicit := xacExplicitPath(alGet(opts, key))
	if (!(explicit == nil)) {
		if (alLen(explicit) == 0) {
			return alCons(nil, alCat(label, " binary path cannot be empty"))
		} else if (!alTruthy(xacRegularFileP(explicit))) {
			return alCons(nil, alCat(label, " binary not found: ", explicit))
		} else if (!(alTruthy(xacExecutableP(explicit)) && alTruthy(xacExecOkP(explicit)))) {
			return alCons(nil, alCat(label, " binary is not executable: ", explicit))
		} else {
			return alCons(true, explicit)
		}
	} else {
		hit := xacFindTool(selfDir, names)
		if (!(hit == nil)) {
			return alCons(true, hit)
		} else {
			return alCons(nil, alCat("no native ", alHead(names), " found (pass ", flag, " <path> or run 'make all')"))
		}
	}
}

// Resolve the native Alien compiler binary along with its cached stat tuple (when probed), avoiding redundant stats.
// local
// !caps: (!fs-ro !exec !try)
func xacResolveCompilerSt(opts XacOpts, selfDir string) XacResult[any] {
	explicit := xacExplicitPath(alGet(opts, "compiler"))
	if (!(explicit == nil)) {
		if (alLen(explicit) == 0) {
			return alCons(nil, "compiler binary path cannot be empty")
		} else {
			st := xacTryStat(explicit)
			if (!alTruthy(xacStatRegularP(st))) {
				return alCons(nil, alCat("compiler binary not found: ", explicit))
			} else if (!(alTruthy(xacStatRegularExecP(st)) && alTruthy(xacExecOkP(explicit)))) {
				return alCons(nil, alCat("compiler binary is not executable: ", explicit))
			} else {
				return alCons(true, alCons(explicit, st))
			}
		}
	} else {
		hit := xacFindToolSt(selfDir, []any{"alien-compiler", "xa_stage2"})
		if (!(hit == nil)) {
			return alCons(true, hit)
		} else {
			return alCons(nil, "no native compiler found (pass --compiler <path> or run 'make all')")
		}
	}
}

// Resolve the native Alien compiler binary (alien-compiler or xa_stage2) from --compiler, sibling dir, or PATH.
// !caps: (!fs-ro !exec !try)
func xacResolveCompiler(opts XacOpts, selfDir string) XacResult[string] {
	r := xacResolveCompilerSt(opts, selfDir)
	if alTruthy(alHead(r)) {
		return alCons(true, alHead(alTail(r)))
	} else {
		return r
	}
}

// Resolve the native incremental XAO linker binary (alien-link or xa_xao_linker).
// !caps: (!fs-ro !exec !try)
func xacResolveXaoLinker(opts XacOpts, selfDir string) XacResult[string] {
	return xacResolveTool(
		opts,
		"xao-linker",
		selfDir,
		[]any{"alien-link", "xa_xao_linker"},
		"xao linker",
		"--xao-linker",
	)
}

// Resolve the native E-Graph optimizer binary (alien-opt).
// !caps: (!fs-ro !exec !try)
func xacResolveOptBin(opts XacOpts, selfDir string) XacResult[string] {
	return xacResolveTool(opts, "opt-bin", selfDir, []any{"alien-opt"}, "optimizer", "--opt-bin")
}

// Resolve the native Lean 4 extractor binary (alien-lean).
// !caps: (!fs-ro !exec !try)
func xacResolveLeanBin(opts XacOpts, selfDir string) XacResult[string] {
	return xacResolveTool(opts, "lean-bin", selfDir, []any{"alien-lean"}, "lean extractor", "--lean-bin")
}

// Resolve the native zero-dependency certifying verifier binary (alien-verify).
// !caps: (!fs-ro !exec !try)
func xacResolveVerifyBin(opts XacOpts, selfDir string) XacResult[string] {
	return xacResolveTool(
		opts,
		"verify-bin",
		selfDir,
		[]any{"alien-verify"},
		"native verifier",
		"--verify-bin",
	)
}

// Resolve the native Alien source renderer binary (alien-render).
// !caps: (!fs-ro !exec !try)
func xacResolveRenderBin(opts XacOpts, selfDir string) XacResult[string] {
	return xacResolveTool(opts, "render-bin", selfDir, []any{"alien-render"}, "render", "--render-bin")
}

// Resolve the native Alien formatter binary (alien-fmt).
// !caps: (!fs-ro !exec !try)
func xacResolveFmtBin(opts XacOpts, selfDir string) XacResult[string] {
	return xacResolveTool(opts, "fmt-bin", selfDir, []any{"alien-fmt"}, "formatter", "--fmt-bin")
}

// Reverse-append a reversed prefix list onto a tail list in O(n) tail-recursive steps.
func xacRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xacRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Unlink a path only if it exists as a regular file.
// !caps: (!fs !try)
func xacSafeUnlink(path any) any {
	if ((!(path == nil)) && alTruthy(xacRegularFileP(path))) {
		return sysUnlink(path)
	} else {
		return nil
	}
}

// Print complete CLI usage, mode flags, backend options, and execution flags.
// !caps: !io
func xacPrintHelp() int64 {
	print(" .-- --.   Alien -- Agent Language: Immutable, Effect-safe, Native")
	print("(  \\ /  )  Pure-by-Default Native x86-64 / AArch64 / ELF64 Compiler CLI")
	print(" \\     /")
	print("  `- -'")
	print("")
	print("Usage: alien [options]")
	print("")
	print("Modes:")
	print(alCat("  --assemble [dir]          Assemble ", alStr(alLen(xacCompilerModules())), " compiler .aln modules -> <dir>/xa_compiler_all.aln"))
	print("  --file <path>             Input .aln source file to compile or extract")
	print("  --aln-manifest <path>     Manifest file listing .aln sources to compile")
	print("  --jit-aln <path>          Run in-process W^X JIT directly via native compiler")
	print("  --no-macro-cache          Bypass the private macro expansion cache")
	print("  --sandbox                 Run --jit-aln in Tier 1 hardened in-process sandbox")
	print("  --safe-jit                Run --jit-aln in Tier 2 OS-isolated seccomp-bpf sandbox (--caps none)")
	print("  --compile-daemon          Invoke native compiler --compile-daemon")
	print("  --daemon-input <file>     Batch stdin file for --compile-daemon")
	print("  --daemon-start            Start persistent background compile daemon in --daemon-dir")
	print("  --daemon-stop             Stop persistent background compile daemon")
	print("  --daemon-status           Report persistent compile daemon status")
	print("  --daemon-dir <dir>        Daemon socket/PID directory (default: private per-user 0700 dir)")
	print("  --eval-fast <code-str>    Evaluate Lisp snippet in warm daemon sandbox (with --run <fn>)")
	print("  --reader-self-test        Check the source readers against the compiler reader (tests/reader_corpus.aln)")
	print("  --verify                  Verify pure compilation + Lean 4 extraction + Lean 4 kernel")
	print("  --verify-native           Verify pure compilation + zero-dep native certifying verifier (alien-verify)")
	print("  --native                  Use native verifier backend with --verify (alias for --verify-native)")
	print("  --lean                    Extract pure Alien --file to Lean 4 via alien-lean")
	print("  --render <py|js|ts|rust|go|erl|cpp|compact>")
	print("                            Render Alien --file to human-readable or compact Alien syntax via alien-render")
	print("  --fmt                     Format/flatten Alien --file (let->let*, ->>, cond, and/or) via alien-fmt")
	print("  --fmt-in-place, -i        Format --file in place (implies --fmt; requires regular file)")
	print("  --fmt-check               Check if --file needs formatting (implies --fmt; exits non-zero on diff)")
	print("  --expand-macros           Expand pure defmacro forms in --file via native sandbox (stdout or --out <path>)")
	print("  --macroexpand             Alias for --expand-macros")
	print("  --emit-air                Emit verified AIR-H IR for --file (stdout or --out <path>)")
	print("  --emit-air-l              Emit verified AIR-L IR for --file (stdout or --out <path>)")
	print("  --setup-git-diff <py|js|ts|rust|go|erl>")
	print("                            Configure git diff.alien.textconv + .gitattributes for Alien files")
	print("")
	print("Target & Output:")
	print("  --acr                     Opt-in ACR M:N preemptive green-actor runtime (zero stock overhead)")
	print("  --runtime <stock|acr>     Actor runtime: stock (default) or acr (alias for --acr)")
	print("  --acr-coop                Cooperative ACR mode without preemption checkpoints (with --acr)")
	print("  --acr-rt-qos              Opt-in soft-real-time QoS build: stamps lib/acr_qos.aln enabled (with --acr)")
	print("  --acr-workers <N>         ACR worker thread count 1..64 (sets ALIEN_ACR_WORKERS=<N>)")
	print("  --no-actor-fastpath       Disable automatic stock delegation for actor-free programs under --acr")
	print("  --target <triple>         Target OS/arch (default: x86-64-linux; aarch64-apple-darwin on a macOS arm64 host)")
	print("                            Supported: x86-64-linux (x86_64-linux, x86-64), aarch64-linux (arm64-linux, aarch64),")
	print("                            aarch64-apple-darwin (arm64-apple-darwin, arm64-macos),")
	print("                            aarch64-apple-ios (arm64-ios), aarch64-apple-ios-sim (arm64-ios-sim),")
	print("                            aarch64-linux-android (arm64-android, android-arm64),")
	print("                            x86-64-linux-android (x86_64-linux-android, android-x64),")
	print("                            x86-64-pc-windows-msvc (x86_64-pc-windows-msvc, x86-64-windows, win64),")
	print("                            wasm32-unknown-unknown (wasm32, wasm32-web), wasm32-wasi (wasm32-wasip1)")
	print("  --bin, --out-elf <path>   Output ELF64 path (x86-64-linux/aarch64-linux; a clang-linked Mach-O on a macOS host;")
	print("                            default: temp file cleaned up after run)")
	print("  --out-obj <path>          Emit a relocatable object: ELF64 .o (Linux/Android), Mach-O .o (Apple),")
	print("                            COFF .obj (Windows) or a .wasm module (wasm32); zero external tools")
	print("  --lib                     Library mode (valid with --out-obj/--link-*; required on iOS targets, implied there)")
	print("  --lib-prefix <ident>      ASCII C identifier prefix for the 5 library lifecycle exports")
	print("  --emit-header <path>      Emit deterministic C99/C++ header for exported C-ABI symbols")
	print("  --emit-modulemap <path>   Emit a Clang/Swift module.modulemap for the --emit-header header")
	print("  --android-api <N>         Android API level 21..99 for NDK linking (default: 26)")
	print("  --minos <ver>             Apple LC_BUILD_VERSION minos (major.minor[.patch], Apple targets only)")
	print("  --sdk-version <ver>       Apple LC_BUILD_VERSION sdk (major.minor[.patch], Apple targets only)")
	print("  --link-exe <path>         Emit temp .o and link native executable via host cc")
	print("  --link-shared <path>      Emit temp .o (--lib) and link shared library (.so/.dylib) via host cc")
	print("                            Android: <arch>-linux-android<N>-clang (NDK); Windows: lld-link or link.exe")
	print("                            with kernel32.lib ws2_32.lib bcrypt.lib; wasm32 has no link step (.wasm is final)")
	print("  --link-staticlib <path>   Emit temp .o (--lib) and archive static library (.a/.lib) via host ar")
	print("                            Apple: llvm-ar rcsD --format=darwin ($LLVM_AR or PATH; host ar only on macOS)")
	print("  --link-lib <name>         Repeatable library name (-l<name>) for --link-exe/--link-shared")
	print("  --link-dir <dir>          Repeatable library search dir (-L<dir>) for --link-exe/--link-shared")
	print("  --check-contracts         Enable runtime requires/ensures contract checks")
	print("  --no-typecheck            Skip offline static type checking for fast scripting/JIT iteration")
	print("                            (preserves runtime type/memory safety guards and capability checks)")
	print("  --strict-types            Require explicit type annotations on all top-level defs and reject implicit any")
	print("  --caps <list>             Restrict static capabilities: none, all, or a comma list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi")
	print("                            Valid names: io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi (unknown names are an error)")
	print("  --                        End of options; arguments after -- are rejected (use --args for function arguments)")
	print("  --fast                    Use warm background compile daemon when eligible (x86-64; falls back to cold)")
	print("  --json                    Emit machine-readable single-line JSON output and diagnostics")
	print("  --dry-run                 Preview --setup-git-diff changes without writing config or files")
	print("  --opt                     Run proof-carrying E-Graph AST optimizer (alien-opt) before compile")
	print("  --opt-laws <path>         Custom agent rewrite laws file for --opt")
	print("  --opt-stats               Pass --stats to alien-opt and print OPT summary before compile")
	print("  --opt-bin <path>          Path to native alien-opt binary")
	print("  --out, --lean-out, --render-out <path>")
	print("                            Output path for --lean, --render, --expand-macros, --emit-air* (default: stdout)")
	print("  --module, --lean-module <Name>")
	print("                            Lean 4 namespace name for --lean (default: AlienExtracted)")
	print("  --stats                   Print stats summary in --lean or --render mode")
	print("  --lean-bin <path>         Path to native alien-lean binary")
	print("  --verify-bin <path>       Path to native alien-verify binary")
	print("  --annotate                Include original Alien signature comments in --render output")
	print("  --render-bin <path>       Path to native alien-render binary")
	print("  --fmt-bin <path>          Path to native alien-fmt binary")
	print("  --no-letstar              Disable nested let -> let* in --fmt mode")
	print("  --no-thread               Disable linear let* -> ->> in --fmt mode")
	print("  --no-cond                 Disable else-if -> cond in --fmt mode")
	print("  --no-and                  Disable then-guard/and/or flattening in --fmt mode")
	print("  --shake                   Dead-code elimination (tree-shaken ELF64; the default)")
	print("  --no-shake                Disable dead-code elimination")
	print("  -O1, --O1                 Default fast optimization tier (~45 ms cold compile)")
	print("  -O2, --O2                 Release optimization tier (leaf loops, peel inline, escape, FBIP, O2 peephole)")
	print("  --profile                 Compile instrumented ELF64 and pass --profile on run")
	print("  --profile-json            Compile instrumented ELF64 and pass --profile-json on run")
	print("  --trace <fn>              Trace function calls (or \"*\") during compiled execution")
	print("  --max-bytes <N>           Sandbox heap limit in bytes (--eval-fast: 1048576, --sandbox/--safe-jit: 4194304)")
	print("  --max-steps <N>           Sandbox step limit (default: 1000000)")
	print("  --timeout-ms <N>          Wall-clock timeout in ms for --safe-jit (default: 5000)")
	print("  --xao-cache <dir>         Incremental .xao object cache via native alien-link (xa_xao_linker)")
	print("  --auto-xao                Auto incremental .xao cache in <entry_dir>/.alien_xao_cache")
	print("  --lib-dir <dir>           Additional trusted search root for (import ...) modules")
	print("  --xao-linker <path>       Path to native alien-link (xa_xao_linker) binary")
	print("  --workers <N>             Parallel compile workers for --xao-cache")
	print("  --compiler, --native-compiler <path>")
	print("                            Native stage-2 compiler binary (auto-probes alien-compiler, xa_stage2)")
	print("")
	print("Execution (--run / --call / --jit-aln):")
	print("  --run, --call <fn>        Exported function to invoke on compiled binary or JIT")
	print("  --args <sexp>             S-expression argument list for --run/--call")
	print("  --file-arg <path>         Pass file contents as string arg to --run/--call")
	print("  --aln-file-arg <path>     Pass parsed Alien forms from file as arg to --run/--call")
	print("  --raw                     Print raw string return value")
	print("  --format-program          Format returned Lisp forms as program")
	print("  --bench <N>               Run benchmark loop N iterations")
	print("  --gc-stats                Print GC statistics")
	print("  --gc-size <bytes>         Override the GC nursery size (1..4294967296 bytes; clamped to 64 KiB..1 GiB)")
	print("  --help, -h                Show this help message")
	return 0
}

// Construct the initial (empty) CLI options map.
func xacDefaultOpts() XacOpts {
	return map[any]any{}
}

// Consume a required string flag argument and continue parsing CLI options.
func xacTakeStr(flag string, rest XacStrList, opts XacOpts, key string) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		return xacParseArgsLoop(alTail(rest), alPut(opts, key, alHead(rest)))
	}
}

// Validates one proper argument list, preserving its spelling and treating whitespace or comments as no arguments.
func xacValidateArgs(raw any) XacResult[any] {
	if (raw == nil) {
		return alCons(true, nil)
	} else {
		parsed := xacParseLisp(raw)
		forms := alTail(parsed)
		if (alHead(parsed) == nil) {
			return alCons(nil, alCat("invalid --args: ", forms))
		} else if (forms == nil) {
			return alCons(true, nil)
		} else if (pairp(forms) && (alTail(forms) == nil) && (xacProperListLenLoop(alHead(forms), 0) >= 0)) {
			return alCons(true, raw)
		} else {
			return alCons(nil, "invalid --args: expected exactly one proper list")
		}
	}
}

// Consume and validate a non-negative decimal integer flag argument and continue parsing.
func xacTakeUint(flag string, rest XacStrList, opts XacOpts, key string) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, alCat("missing integer value for ", flag))
	} else {
		raw := alHead(rest)
		val := xacParseUint(raw)
		if (val == nil) {
			return alCons(nil, alCat("invalid non-negative integer for ", flag, ": ", raw))
		} else {
			return xacParseArgsLoop(alTail(rest), alPut(opts, key, raw))
		}
	}
}

// Consume --gc-size: a positive byte count up to 4294967296, forwarded unchanged to every build and run mode, each
// of which clamps it to the runtime's 64 KiB..1 GiB nursery range. 0 is rejected (it used to mean the default heap for
// --file / --jit-aln runs but a 64 KiB nursery for --out-obj objects).
func xacTakeGcSize(flag string, rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, alCat("missing integer value for ", flag))
	} else {
		raw := alHead(rest)
		val := xacParseUint(raw)
		if ((val == nil) || (val < 1) || (val > 4294967296)) {
			return alCons(nil, alCat("invalid ", flag, " (expected a byte count from 1 to 4294967296): ", raw))
		} else {
			return xacParseArgsLoop(alTail(rest), alPut(opts, "gc-size", raw))
		}
	}
}

// Validate and store a --runtime value ("stock" or "acr") into opts.
func xacSetRuntime(val string, rest XacStrList, opts XacOpts) XacResult[any] {
	if alEqual(val, "acr") {
		return xacParseArgsLoop(rest, alPut(alPut(opts, "acr", true), "runtime-set", true))
	} else if alEqual(val, "stock") {
		return xacParseArgsLoop(rest, alPut(alPut(opts, "acr", nil), "runtime-set", true))
	} else {
		return alCons(nil, alCat("invalid --runtime value: ", val, " (expected stock or acr)"))
	}
}

// Consume and validate the --runtime <stock|acr> flag.
func xacTakeRuntime(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, "missing value for --runtime (expected stock or acr)")
	} else {
		return xacSetRuntime(alHead(rest), alTail(rest), opts)
	}
}

// Validate and store an --acr-workers integer in 1..64 into opts.
func xacSetAcrWorkers(raw string, rest XacStrList, opts XacOpts) XacResult[any] {
	val := xacParseUint(raw)
	if ((val == nil) || (val < 1) || (val > 64)) {
		return alCons(nil, alCat("invalid --acr-workers value: ", raw, " (expected integer 1..64)"))
	} else {
		return xacParseArgsLoop(rest, alPut(opts, "acr-workers", alStr(val)))
	}
}

// Consume and validate the --acr-workers <1..64> flag.
func xacTakeAcrWorkers(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, "missing integer value for --acr-workers (expected 1..64)")
	} else {
		return xacSetAcrWorkers(alHead(rest), alTail(rest), opts)
	}
}

// Return the canonical target triple selected in opts (defaulting to x86-64-linux).
func xacTargetName(opts XacOpts) string {
	return alMapGetOr(opts, "target", "x86-64-linux")
}

// Check whether the parsed CLI options target aarch64-linux.
func xacA64TargetP(opts XacOpts) bool {
	return alEqual(alGet(opts, "target"), "aarch64-linux")
}

// Check whether the parsed CLI options target aarch64-apple-darwin.
func xacDarwinTargetP(opts XacOpts) bool {
	return alEqual(alGet(opts, "target"), "aarch64-apple-darwin")
}

// Check whether the parsed CLI options target iOS or iOS Simulator.
func xacIosTargetP(opts XacOpts) bool {
	return (alEqual(alGet(opts, "target"), "aarch64-apple-ios") ||
		alEqual(alGet(opts, "target"), "aarch64-apple-ios-sim"))
}

// Check whether the parsed CLI options target any Apple Silicon platform (Darwin, iOS, or iOS Simulator).
func xacAppleTargetP(opts XacOpts) bool {
	return alOr(xacDarwinTargetP(opts), func() any { return xacIosTargetP(opts) })
}

// Check whether the parsed CLI options explicitly select a non-x86-64-linux target.
func xacNonX64TargetP(opts XacOpts) bool {
	tgt := alGet(opts, "target")
	return ((!(tgt == nil)) && (!(alEqual(tgt, "x86-64-linux"))))
}

// Check whether any object-emission or host-linking output flag is active (including the native macOS temporary
// link `darwin-tmp-link`).
func xacObjModeP(opts XacOpts) bool {
	return alOr(
		(!(alGet(opts, "out-obj") == nil)),
		func() any {
			return alOr(
				alGet(opts, "darwin-tmp-link"),
				func() any {
					return ((!(alGet(opts, "link-exe") == nil)) ||
						(!(alGet(opts, "link-shared") == nil)) ||
						(!(alGet(opts, "link-staticlib") == nil)))
				},
			)
		},
	)
}

// Check whether library mode is active (explicit --lib, iOS target, or --link-shared/--link-staticlib).
func xacEffectiveLibP(opts XacOpts) bool {
	return alOr(
		(!(alGet(opts, "lib") == nil)),
		func() any {
			return alOr(
				xacIosTargetP(opts),
				func() any {
					return ((!(alGet(opts, "link-shared") == nil)) || (!(alGet(opts, "link-staticlib") == nil)))
				},
			)
		},
	)
}

// Canonical --target triples paired with their accepted aliases (mirrors the compiler's xa-tgt-lookup table).
func xacTargetTable() any {
	return []any{
		[]any{"x86-64-linux", "x86_64-linux", "x86-64"},
		[]any{"aarch64-linux", "arm64-linux", "aarch64"},
		[]any{"aarch64-apple-darwin", "arm64-apple-darwin", "arm64-macos"},
		[]any{"aarch64-apple-ios", "arm64-ios"},
		[]any{"aarch64-apple-ios-sim", "arm64-ios-sim"},
		[]any{"aarch64-linux-android", "arm64-android", "android-arm64"},
		[]any{"x86-64-linux-android", "x86_64-linux-android", "android-x64"},
		[]any{"x86-64-pc-windows-msvc", "x86_64-pc-windows-msvc", "x86-64-windows", "win64"},
		[]any{"wasm32-unknown-unknown", "wasm32", "wasm32-web"},
		[]any{"wasm32-wasi", "wasm32-wasip1"},
	}
}

// Scan the target table for a row whose canonical name or alias equals tgt, returning the canonical triple or nil.
func xacNormalizeTargetLoop(rows any, tgt string) any {
	if (rows == nil) {
		return nil
	} else if alTruthy(xacListContainsP(alHead(rows), tgt)) {
		return alHead(alHead(rows))
	} else {
		return xacNormalizeTargetLoop(alTail(rows), tgt)
	}
}

// Normalize a --target triple or accepted alias to its canonical triple, or nil if unsupported.
func xacNormalizeTarget(tgt string) any {
	return xacNormalizeTargetLoop(xacTargetTable(), tgt)
}

// Human-readable list of the 10 canonical --target triples for diagnostics.
func xacTargetExpectedMsg() string {
	return "expected x86-64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-linux-android, x86-64-linux-android, x86-64-pc-windows-msvc, wasm32-unknown-unknown, or wasm32-wasi"
}

// Consume and normalize the --target flag against all supported canonical triples and aliases.
func xacTakeTarget(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for --target (", xacTargetExpectedMsg(), ")"))
	} else {
		tgt := alHead(rest)
		canon := xacNormalizeTarget(tgt)
		if (canon == nil) {
			return alCons(nil, alCat("invalid --target value: ", tgt, " (", xacTargetExpectedMsg(), ")"))
		} else {
			return xacParseArgsLoop(alTail(rest), alPut(alPut(opts, "target", canon), "target-set", true))
		}
	}
}

// Consume and validate --android-api <N> (Android API level 21..99; 64-bit NDK targets start at API 21).
func xacTakeAndroidApi(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, "missing value for --android-api (expected an integer API level 21..99)")
	} else {
		n := xacParseUint(alHead(rest))
		if ((!(n == nil)) && (n >= 21) && (n <= 99) && (alLen(alHead(rest)) <= 2)) {
			return xacParseArgsLoop(alTail(rest), alPut(opts, "android-api", alHead(rest)))
		} else {
			return alCons(nil, alCat("invalid --android-api value: ", alHead(rest), " (expected an integer API level 21..99)"))
		}
	}
}

// Return the selected Android API level string (default 26, Android 8.0).
func xacAndroidApi(opts XacOpts) string {
	return alMapGetOr(opts, "android-api", "26")
}

// Check whether the parsed CLI options target Android (aarch64-linux-android or x86-64-linux-android).
func xacAndroidTargetP(opts XacOpts) bool {
	return (alEqual(alGet(opts, "target"), "aarch64-linux-android") ||
		alEqual(alGet(opts, "target"), "x86-64-linux-android"))
}

// Check whether the parsed CLI options target Windows x64 (x86-64-pc-windows-msvc).
func xacWindowsTargetP(opts XacOpts) bool {
	return alEqual(alGet(opts, "target"), "x86-64-pc-windows-msvc")
}

// Check whether the parsed CLI options target WebAssembly (wasm32-unknown-unknown or wasm32-wasi).
func xacWasmTargetP(opts XacOpts) bool {
	return (alEqual(alGet(opts, "target"), "wasm32-unknown-unknown") ||
		alEqual(alGet(opts, "target"), "wasm32-wasi"))
}

// Check whether the selected target can build a static --out-elf executable directly (Linux glibc-free ELF only).
func xacElfExeTargetP(opts XacOpts) bool {
	tgt := xacTargetName(opts)
	return (alEqual(tgt, "x86-64-linux") || alEqual(tgt, "aarch64-linux"))
}

// Return the object-only artifact hint used when a target cannot emit --out-elf executables.
func xacObjOnlyHint(opts XacOpts) string {
	if alTruthy(xacWasmTargetP(opts)) {
		return "use --out-obj <path.wasm>"
	} else if alTruthy(xacWindowsTargetP(opts)) {
		return "use --out-obj <path.obj>, --link-exe, --link-shared, or --link-staticlib"
	} else if alTruthy(xacAndroidTargetP(opts)) {
		return "use --out-obj <path.o>, --link-shared, --link-exe, or --link-staticlib"
	} else {
		return "use --out-obj <path.o>"
	}
}

// Return true if byte cc is an ASCII letter or underscore ([A-Za-z_]).
func xacCIdentHeadP(cc int64) bool {
	return (((cc >= 65) && (cc <= 90)) || ((cc >= 97) && (cc <= 122)) || (cc == 95))
}

// Return true if byte cc is an ASCII alphanumeric or underscore ([A-Za-z0-9_]).
func xacCIdentBodyP(cc int64) bool {
	return alOr(xacCIdentHeadP(cc), func() any { return ((cc >= 48) && (cc <= 57)) })
}

// Tail-recursively verify all remaining bytes in a C identifier satisfy [A-Za-z0-9_].
func xacCIdentLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(xacCIdentBodyP(alAt(s, i))) {
		return xacCIdentLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Return true iff s matches the strict ASCII C identifier grammar ^[A-Za-z_][A-Za-z0-9_]*$.
func xacCIdentP(s string) bool {
	n := alLen(s)
	return alAnd(
		(n > 0),
		func() any {
			return alAnd(xacCIdentHeadP(alAt(s, 0)), func() any { return xacCIdentLoop(s, 1, n) })
		},
	)
}

// Consume and validate --lib-prefix <ident> against ^[A-Za-z_][A-Za-z0-9_]*$.
func xacTakeLibPrefix(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, "missing value for --lib-prefix")
	} else {
		pfx := alHead(rest)
		if alTruthy(xacCIdentP(pfx)) {
			return xacParseArgsLoop(alTail(rest), alPut(opts, "lib-prefix", pfx))
		} else {
			return alCons(nil, alCat("invalid --lib-prefix value: ", pfx, " (must match ^[A-Za-z_][A-Za-z0-9_]*$)"))
		}
	}
}

// Split a dot-separated Apple version string into raw component strings without empty-segment loss.
func xacSplitDotsLoop(s string, i int64, n int64, start int64, acc XacStrList) XacStrList {
	if (i >= n) {
		return reverse(alCons(alSub(s, start, n), acc))
	} else if (alAt(s, i) == 46) {
		return xacSplitDotsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(alSub(s, start, i), acc))
	} else {
		return xacSplitDotsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Parse a numeric Apple version component and check that it lies within [0, maxv].
func xacAppleVerPartOkP(part string, maxv int64) bool {
	v := xacParseUint(part)
	return ((!(v == nil)) && (v >= 0) && (v <= maxv))
}

// Validate an Apple version string major.minor[.patch] against Mach-O LC_BUILD_VERSION ranges.
func xacValidAppleVerP(s string) bool {
	if ((alLen(s) == 0) || alTruthy(xacHasBadPathCtrlP(s))) {
		return nil
	} else {
		parts := xacSplitDotsLoop(s, 0, alLen(s), 0, nil)
		cnt := alLen(parts)
		if (cnt == 2) {
			return alAnd(
				xacAppleVerPartOkP(nth(0, parts), 65535),
				func() any {
					return xacAppleVerPartOkP(nth(1, parts), 255)
				},
			)
		} else if (cnt == 3) {
			return alAnd(
				xacAppleVerPartOkP(nth(0, parts), 65535),
				func() any {
					return alAnd(
						xacAppleVerPartOkP(nth(1, parts), 255),
						func() any {
							return xacAppleVerPartOkP(nth(2, parts), 255)
						},
					)
				},
			)
		} else {
			return nil
		}
	}
}

// Consume and validate --minos or --sdk-version as major.minor[.patch].
func xacTakeAppleVer(flag string, rest XacStrList, opts XacOpts, key string) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag, " (expected major.minor[.patch])"))
	} else {
		ver := alHead(rest)
		if alTruthy(xacValidAppleVerP(ver)) {
			return xacParseArgsLoop(alTail(rest), alPut(opts, key, ver))
		} else {
			return alCons(nil, alCat("invalid ", flag, " value: ", ver, " (expected numeric major.minor[.patch])"))
		}
	}
}

// Consume and validate repeatable --link-lib / --link-dir arguments, rejecting empty, control-char, or leading-dash values.
func xacTakeLinkArg(flag string, rest XacStrList, opts XacOpts, key string) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		val := alHead(rest)
		if ((alLen(val) == 0) || alTruthy(xacHasBadPathCtrlP(val))) {
			return alCons(nil, alCat("invalid ", flag, " value (empty or contains control characters)"))
		} else if (alAt(val, 0) == 45) {
			return alCons(nil, alCat("invalid ", flag, " value: ", val, " (leading '-' is forbidden)"))
		} else {
			prev := alMapGetOr(opts, key, nil)
			return xacParseArgsLoop(alTail(rest), alPut(opts, key, alCons(val, prev)))
		}
	}
}

// Validate a --render target language alias (py, js, ts, rust, go, erl, cpp/c++/cxx, compact/alien).
func xacValidRenderLangP(raw string) bool {
	low := stringDowncase(raw)
	return (alEqual(low, "py") ||
		alEqual(low, "python") ||
		alEqual(low, "js") ||
		alEqual(low, "javascript") ||
		alEqual(low, "ts") ||
		alEqual(low, "typescript") ||
		alEqual(low, "rust") ||
		alEqual(low, "rs") ||
		alEqual(low, "go") ||
		alEqual(low, "golang") ||
		alEqual(low, "erl") ||
		alEqual(low, "erlang") ||
		alEqual(low, "cpp") ||
		alEqual(low, "c++") ||
		alEqual(low, "cxx") ||
		alEqual(low, "compact") ||
		alEqual(low, "alien"))
}

// Consume and validate the --render language option.
func xacTakeRender(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, "missing value for --render (expected py, js, ts, rust, go, erl, cpp, or compact)")
	} else {
		lang := alHead(rest)
		if alTruthy(xacValidRenderLangP(lang)) {
			return xacParseArgsLoop(alTail(rest), alPut(opts, "render", lang))
		} else {
			return alCons(nil, alCat("invalid --render value: ", lang, " (expected py, js, ts, rust, go, erl, cpp, or compact)"))
		}
	}
}

// Normalize a --setup-git-diff language alias to its canonical short name (py, js, ts, rust, go, erl).
func xacNormalizeGitDiffLang(raw string) any {
	low := stringDowncase(raw)
	if (alEqual(low, "py") || alEqual(low, "python")) {
		return "py"
	} else if (alEqual(low, "js") || alEqual(low, "javascript")) {
		return "js"
	} else if (alEqual(low, "ts") || alEqual(low, "typescript")) {
		return "ts"
	} else if (alEqual(low, "rust") || alEqual(low, "rs")) {
		return "rust"
	} else if (alEqual(low, "go") || alEqual(low, "golang")) {
		return "go"
	} else if (alEqual(low, "erl") || alEqual(low, "erlang")) {
		return "erl"
	} else {
		return nil
	}
}

// Consume and validate the --setup-git-diff language option.
func xacTakeGitDiff(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, "missing value for --setup-git-diff (expected py, js, ts, rust, go, or erl)")
	} else {
		raw := alHead(rest)
		norm := xacNormalizeGitDiffLang(raw)
		if (norm == nil) {
			return alCons(nil, alCat("invalid --setup-git-diff value: ", raw, " (expected py, js, ts, rust, go, or erl)"))
		} else {
			return xacParseArgsLoop(alTail(rest), alPut(opts, "setup-git-diff", norm))
		}
	}
}

// Check whether a single capability token is one of the 10 supported static capability names.
func xacCapsFlagNameOkP(s string) bool {
	return (alEqual(s, "io") ||
		alEqual(s, "fs-ro") ||
		alEqual(s, "fs-rw") ||
		alEqual(s, "fs") ||
		alEqual(s, "net") ||
		alEqual(s, "exec") ||
		alEqual(s, "actors") ||
		alEqual(s, "jit") ||
		alEqual(s, "try") ||
		alEqual(s, "ffi"))
}

// Validate each comma-separated capability name in a --caps list.
func xacCapsPartsValidLoop(s string, n int64, start int64, i int64) bool {
	if (i >= n) {
		return xacCapsFlagNameOkP(alSub(s, start, n))
	} else if (alAt(s, i) == 44) {
		return alAnd(
			xacCapsFlagNameOkP(alSub(s, start, i)),
			func() any {
				return xacCapsPartsValidLoop(s, n, alWrap((i + 1)), alWrap((i + 1)))
			},
		)
	} else {
		return xacCapsPartsValidLoop(s, n, start, alWrap((i + 1)))
	}
}

// "none" / "all" / "*" / "" stand alone; otherwise every comma-separated name must be a known capability.
func xacCapsValidP(s string) bool {
	return alOr(
		alEqual(s, ""),
		func() any {
			return alOr(
				alEqual(s, "none"),
				func() any {
					return alOr(
						alEqual(s, "all"),
						func() any {
							return alOr(alEqual(s, "*"), func() any { return xacCapsPartsValidLoop(s, alLen(s), 0, 0) })
						},
					)
				},
			)
		},
	)
}

// Consume, lowercase, and validate the --caps static capability specification.
func xacTakeCaps(rest XacStrList, opts XacOpts) XacResult[any] {
	if (rest == nil) {
		return alCons(nil, "missing value for --caps")
	} else {
		v := stringDowncase(alHead(rest))
		if alTruthy(xacCapsValidP(v)) {
			return xacParseArgsLoop(alTail(rest), alPut(opts, "caps", v))
		} else {
			return alCons(nil, alCat("invalid --caps value: ", alHead(rest), " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi)"))
		}
	}
}

// Consume the --assemble flag and its optional directory argument (defaulting to '.').
func xacTakeAssemble(rest XacStrList, opts XacOpts) XacResult[any] {
	if ((!(rest == nil)) && (!alTruthy(xacStartsWithDash(alHead(rest))))) {
		return xacParseArgsLoop(alTail(rest), alPut(opts, "assemble", alHead(rest)))
	} else {
		return xacParseArgsLoop(rest, alPut(opts, "assemble", "."))
	}
}

// Parse all CLI argv tokens into a HAMT options map, rejecting unknown flags and post-'--' args.
func xacParseArgsLoop(args XacStrList, opts XacOpts) XacResult[any] {
	if (args == nil) {
		return alCons(true, opts)
	} else {
		a := alHead(args)
		rest := alTail(args)
		if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xacParseArgsLoop(rest, alPut(opts, "help", true))
		} else if alEqual(a, "--assemble") {
			return xacTakeAssemble(rest, opts)
		} else if alEqual(a, "--file") {
			return xacTakeStr(a, rest, opts, "file")
		} else if alEqual(a, "--aln-manifest") {
			return xacTakeStr(a, rest, opts, "manifest")
		} else if alEqual(a, "--jit-aln") {
			return xacTakeStr(a, rest, opts, "jit-aln")
		} else if alEqual(a, "--no-macro-cache") {
			return xacParseArgsLoop(rest, alPut(opts, "no-macro-cache", true))
		} else if alEqual(a, "--reader-self-test") {
			return xacParseArgsLoop(rest, alPut(opts, "reader-self-test", true))
		} else if alEqual(a, "--sandbox") {
			return xacParseArgsLoop(rest, alPut(opts, "sandbox", true))
		} else if alEqual(a, "--safe-jit") {
			return xacParseArgsLoop(rest, alPut(opts, "safe-jit", true))
		} else if alEqual(a, "--timeout-ms") {
			return xacTakeUint(a, rest, opts, "timeout-ms")
		} else if alEqual(a, "--compile-daemon") {
			return xacParseArgsLoop(rest, alPut(opts, "compile-daemon", true))
		} else if alEqual(a, "--daemon-input") {
			return xacTakeStr(a, rest, opts, "daemon-input")
		} else if alEqual(a, "--daemon-start") {
			return xacParseArgsLoop(rest, alPut(opts, "daemon-start", true))
		} else if alEqual(a, "--daemon-stop") {
			return xacParseArgsLoop(rest, alPut(opts, "daemon-stop", true))
		} else if alEqual(a, "--daemon-status") {
			return xacParseArgsLoop(rest, alPut(opts, "daemon-status", true))
		} else if alEqual(a, "--daemon-dir") {
			return xacTakeStr(a, rest, opts, "daemon-dir")
		} else if alEqual(a, "--fast") {
			return xacParseArgsLoop(rest, alPut(opts, "fast", true))
		} else if alEqual(a, "--eval-fast") {
			return xacTakeStr(a, rest, opts, "eval-fast")
		} else if alEqual(a, "--max-bytes") {
			return xacTakeUint(a, rest, opts, "max-bytes")
		} else if alEqual(a, "--max-steps") {
			return xacTakeUint(a, rest, opts, "max-steps")
		} else if alEqual(a, "--verify") {
			return xacParseArgsLoop(rest, alPut(opts, "verify", true))
		} else if alEqual(a, "--verify-native") {
			return xacParseArgsLoop(rest, alPut(opts, "verify-native", true))
		} else if (alEqual(a, "--expand-macros") || alEqual(a, "--macroexpand")) {
			return xacParseArgsLoop(rest, alPut(opts, "expand-macros", true))
		} else if alEqual(a, "--emit-air") {
			return xacParseArgsLoop(rest, alPut(opts, "emit-air", true))
		} else if alEqual(a, "--emit-air-l") {
			return xacParseArgsLoop(rest, alPut(opts, "emit-air-l", true))
		} else if alEqual(a, "--native") {
			return xacParseArgsLoop(rest, alPut(opts, "native", true))
		} else if alEqual(a, "--verify-bin") {
			return xacTakeStr(a, rest, opts, "verify-bin")
		} else if alEqual(a, "--trace") {
			return xacTakeStr(a, rest, opts, "trace")
		} else if alEqual(a, "--json") {
			return xacParseArgsLoop(rest, alPut(opts, "json", true))
		} else if alEqual(a, "--setup-git-diff") {
			return xacTakeGitDiff(rest, opts)
		} else if alEqual(a, "--dry-run") {
			return xacParseArgsLoop(rest, alPut(opts, "dry-run", true))
		} else if alEqual(a, "--check-contracts") {
			return xacParseArgsLoop(rest, alPut(opts, "check-contracts", true))
		} else if alEqual(a, "--no-typecheck") {
			return xacParseArgsLoop(rest, alPut(opts, "no-typecheck", true))
		} else if alEqual(a, "--strict-types") {
			return xacParseArgsLoop(rest, alPut(opts, "strict-types", true))
		} else if alEqual(a, "--caps") {
			return xacTakeCaps(rest, opts)
		} else if alEqual(a, "--acr") {
			return xacParseArgsLoop(rest, alPut(alPut(opts, "acr", true), "runtime-set", true))
		} else if alEqual(a, "--runtime") {
			return xacTakeRuntime(rest, opts)
		} else if alTruthy(xacStartsWithP(a, "--runtime=")) {
			return xacSetRuntime(alSub(a, 10, alLen(a)), rest, opts)
		} else if alEqual(a, "--acr-coop") {
			return xacParseArgsLoop(rest, alPut(opts, "acr-coop", true))
		} else if alEqual(a, "--acr-rt-qos") {
			return xacParseArgsLoop(rest, alPut(opts, "acr-rt-qos", true))
		} else if alEqual(a, "--acr-workers") {
			return xacTakeAcrWorkers(rest, opts)
		} else if alTruthy(xacStartsWithP(a, "--acr-workers=")) {
			return xacSetAcrWorkers(alSub(a, 14, alLen(a)), rest, opts)
		} else if alEqual(a, "--no-actor-fastpath") {
			return xacParseArgsLoop(rest, alPut(opts, "no-actor-fastpath", true))
		} else if alEqual(a, "--target") {
			return xacTakeTarget(rest, opts)
		} else if (alEqual(a, "--bin") || alEqual(a, "--out-elf")) {
			return xacTakeStr(a, rest, opts, "bin")
		} else if alEqual(a, "--out-obj") {
			return xacTakeStr(a, rest, opts, "out-obj")
		} else if alEqual(a, "--lib") {
			return xacParseArgsLoop(rest, alPut(opts, "lib", true))
		} else if alEqual(a, "--lib-prefix") {
			return xacTakeLibPrefix(rest, opts)
		} else if alEqual(a, "--emit-header") {
			return xacTakeStr(a, rest, opts, "emit-header")
		} else if alEqual(a, "--emit-modulemap") {
			return xacTakeStr(a, rest, opts, "emit-modulemap")
		} else if alEqual(a, "--android-api") {
			return xacTakeAndroidApi(rest, opts)
		} else if alEqual(a, "--minos") {
			return xacTakeAppleVer(a, rest, opts, "minos")
		} else if alEqual(a, "--sdk-version") {
			return xacTakeAppleVer(a, rest, opts, "sdk-version")
		} else if alEqual(a, "--link-exe") {
			return xacTakeStr(a, rest, opts, "link-exe")
		} else if alEqual(a, "--link-shared") {
			return xacTakeStr(a, rest, opts, "link-shared")
		} else if alEqual(a, "--link-staticlib") {
			return xacTakeStr(a, rest, opts, "link-staticlib")
		} else if alEqual(a, "--link-lib") {
			return xacTakeLinkArg(a, rest, opts, "link-libs-rev")
		} else if alEqual(a, "--link-dir") {
			return xacTakeLinkArg(a, rest, opts, "link-dirs-rev")
		} else if (alEqual(a, "--native-compiler") || alEqual(a, "--compiler")) {
			return xacTakeStr(a, rest, opts, "compiler")
		} else if alEqual(a, "--xao-cache") {
			return xacTakeStr(a, rest, opts, "xao-cache")
		} else if alEqual(a, "--auto-xao") {
			return xacParseArgsLoop(rest, alPut(opts, "auto-xao", true))
		} else if alEqual(a, "--lib-dir") {
			return xacTakeStr(a, rest, opts, "lib-dir")
		} else if alEqual(a, "--xao-linker") {
			return xacTakeStr(a, rest, opts, "xao-linker")
		} else if alEqual(a, "--workers") {
			return xacTakeUint(a, rest, opts, "workers")
		} else if (alEqual(a, "--run") || alEqual(a, "--call")) {
			return xacTakeStr(a, rest, opts, "run")
		} else if alEqual(a, "--args") {
			return xacTakeStr(a, rest, opts, "args")
		} else if alEqual(a, "--file-arg") {
			return xacTakeStr(a, rest, opts, "file-arg")
		} else if alEqual(a, "--aln-file-arg") {
			return xacTakeStr(a, rest, opts, "aln-file-arg")
		} else if alEqual(a, "--raw") {
			return xacParseArgsLoop(rest, alPut(opts, "raw", true))
		} else if alEqual(a, "--format-program") {
			return xacParseArgsLoop(rest, alPut(opts, "format-program", true))
		} else if alEqual(a, "--bench") {
			return xacTakeUint(a, rest, opts, "bench")
		} else if alEqual(a, "--gc-stats") {
			return xacParseArgsLoop(rest, alPut(opts, "gc-stats", true))
		} else if alEqual(a, "--gc-size") {
			return xacTakeGcSize(a, rest, opts)
		} else if alEqual(a, "--opt") {
			return xacParseArgsLoop(rest, alPut(opts, "opt", true))
		} else if alEqual(a, "--opt-laws") {
			return xacTakeStr(a, rest, opts, "opt-laws")
		} else if alEqual(a, "--opt-stats") {
			return xacParseArgsLoop(rest, alPut(opts, "opt-stats", true))
		} else if alEqual(a, "--opt-bin") {
			return xacTakeStr(a, rest, opts, "opt-bin")
		} else if alEqual(a, "--lean") {
			return xacParseArgsLoop(rest, alPut(opts, "lean", true))
		} else if (alEqual(a, "--lean-out") || alEqual(a, "--out")) {
			return xacTakeStr(a, rest, alPut(opts, "lean-out-flag", a), "lean-out")
		} else if (alEqual(a, "--lean-module") || alEqual(a, "--module")) {
			return xacTakeStr(a, rest, opts, "lean-module")
		} else if alEqual(a, "--lean-bin") {
			return xacTakeStr(a, rest, opts, "lean-bin")
		} else if alEqual(a, "--render") {
			return xacTakeRender(rest, opts)
		} else if alEqual(a, "--render-bin") {
			return xacTakeStr(a, rest, opts, "render-bin")
		} else if alEqual(a, "--annotate") {
			return xacParseArgsLoop(rest, alPut(opts, "annotate", true))
		} else if alEqual(a, "--render-out") {
			return xacTakeStr(a, rest, alPut(opts, "lean-out-flag", a), "lean-out")
		} else if alEqual(a, "--fmt") {
			return xacParseArgsLoop(rest, alPut(opts, "fmt", true))
		} else if (alEqual(a, "--fmt-in-place") || alEqual(a, "-i")) {
			return xacParseArgsLoop(rest, alPut(alPut(opts, "fmt", true), "fmt-in-place", true))
		} else if alEqual(a, "--fmt-check") {
			return xacParseArgsLoop(rest, alPut(alPut(opts, "fmt", true), "fmt-check", true))
		} else if alEqual(a, "--fmt-bin") {
			return xacTakeStr(a, rest, opts, "fmt-bin")
		} else if alEqual(a, "--no-letstar") {
			return xacParseArgsLoop(rest, alPut(opts, "no-letstar", true))
		} else if alEqual(a, "--no-thread") {
			return xacParseArgsLoop(rest, alPut(opts, "no-thread", true))
		} else if alEqual(a, "--no-cond") {
			return xacParseArgsLoop(rest, alPut(opts, "no-cond", true))
		} else if alEqual(a, "--no-and") {
			return xacParseArgsLoop(rest, alPut(opts, "no-and", true))
		} else if alEqual(a, "--stats") {
			return xacParseArgsLoop(rest, alPut(opts, "stats", true))
		} else if alEqual(a, "--shake") {
			return xacParseArgsLoop(rest, alPut(alPut(opts, "shake", true), "no-shake", nil))
		} else if alEqual(a, "--no-shake") {
			return xacParseArgsLoop(rest, alPut(alPut(opts, "shake", nil), "no-shake", true))
		} else if (alEqual(a, "-O2") || alEqual(a, "--O2")) {
			return xacParseArgsLoop(rest, alPut(opts, "o2", true))
		} else if (alEqual(a, "-O1") || alEqual(a, "--O1")) {
			return xacParseArgsLoop(rest, alPut(alPut(opts, "o2", nil), "o1-set", true))
		} else if alEqual(a, "--profile") {
			return xacParseArgsLoop(rest, alPut(opts, "profile", true))
		} else if alEqual(a, "--profile-json") {
			return xacParseArgsLoop(rest, alPut(alPut(opts, "profile", true), "profile-json", true))
		} else if alEqual(a, "--") {
			if (rest == nil) {
				return alCons(true, opts)
			} else {
				return alCons(nil, alCat("arguments after -- are not supported (they would be silently ignored): ", alHead(rest), " (use --args for function arguments)"))
			}
		} else {
			return alCons(nil, alCat("unknown argument: ", a))
		}
	}
}

// Return true when a numeric option string parses to a strictly positive integer.
func xacPosUintStr(s any) bool {
	if (s == nil) {
		return nil
	} else {
		v := xacParseUint(s)
		return ((!(v == nil)) && (v > 0))
	}
}

// Prepend a flag/value pair onto a reversed argv accumulator when val is non-nil.
func xacPushOptKv(rev XacStrList, flag string, val any) XacStrList {
	if (val == nil) {
		return rev
	} else {
		return alCons(val, alCons(flag, rev))
	}
}

// Prepend a boolean flag onto a reversed argv accumulator when enabled.
func xacPushOptFlag(rev XacStrList, flag string, on any) XacStrList {
	if (on == nil) {
		return rev
	} else {
		return alCons(flag, rev)
	}
}

// Append execution-time flags (--args, --file-arg, --bench, GC, profiling) to a compiled binary command.
func xacAppendRunFlags(baseCmd XacStrList, opts XacOpts) XacStrList {
	r0 := reverse(baseCmd)
	r1 := xacPushOptKv(r0, "--args", alGet(opts, "args"))
	r2 := xacPushOptKv(r1, "--file-arg", alGet(opts, "file-arg"))
	r3 := xacPushOptKv(r2, "--aln-file-arg", alGet(opts, "aln-file-arg"))
	r4 := xacPushOptFlag(r3, "--raw", alGet(opts, "raw"))
	r5 := xacPushOptFlag(r4, "--format-program", alGet(opts, "format-program"))
	benchS := alGet(opts, "bench")
	r6 := func() any { if alTruthy(xacPosUintStr(benchS)) { return xacPushOptKv(r5, "--bench", benchS) }; return r5 }()
	r7 := xacPushOptFlag(r6, "--gc-stats", alGet(opts, "gc-stats"))
	gcszS := alGet(opts, "gc-size")
	r8 := func() any { if alTruthy(xacPosUintStr(gcszS)) { return xacPushOptKv(r7, "--gc-size", gcszS) }; return r7 }()
	r9 := func() any {
		if alTruthy(alGet(opts, "profile-json")) {
			return xacPushOptFlag(r8, "--profile-json", true)
		} else if alTruthy(alGet(opts, "profile")) {
			return xacPushOptFlag(r8, "--profile", true)
		} else {
			return r8
		}
	}()
	return reverse(r9)
}

// Return the compiler module names in Makefile COMPILER_MODULES order for --assemble.
func xacCompilerModules() XacStrList {
	return []any{
		"xa_ir_asm.aln",
		"xa_obj_elf.aln",
		"xa_obj_macho.aln",
		"xa_obj_coff.aln",
		"xa_obj_wasm.aln",
		"xa_stdlib.aln",
		"xa_stdlib_embed.aln",
		"xa_air.aln",
		"xa_air_lower.aln",
		"xa_ffi_abi.aln",
		"xa_air_rt.aln",
		"xa_air_rt_pal.aln",
		"xa_air_rt_pal_win.aln",
		"xa_air_rt_w1_num.aln",
		"xa_air_rt_w1_data.aln",
		"xa_air_rt_w1_sys.aln",
		"xa_air_rt_w2_sb.aln",
		"xa_air_rt_w2_par.aln",
		"xa_air_rt_x64_tmpl.aln",
		"xa_air_rt_x64_tmpl_core.aln",
		"xa_air_rt_x64_tmpl_num.aln",
		"xa_air_rt_x64_tmpl_data.aln",
		"xa_air_rt_x64_tmpl_sys.aln",
		"xa_air_rt_x64_tmpl_sb.aln",
		"xa_air_rt_x64_tmpl_par.aln",
		"xa_air_rt_x64_tmpl_pal.aln",
		"xa_air_opt.aln",
		"xa_air_ra.aln",
		"xa_be_x64.aln",
		"xa_be_a64.aln",
		"xa_be_wasm.aln",
		"xa_comp_mac.aln",
		"xa_comp_traits.aln",
		"xa_comp_types.aln",
		"xa_comp_o2.aln",
		"xa_comp_caps.aln",
		"xa_comp_mod.aln",
		"xa_acr_driver.aln",
		"xa_acr_x64_switch.aln",
		"xa_acr_a64_switch.aln",
		"xa_acr_links.aln",
		"xa_acr_runtime.aln",
		"xa_acr_dirty_io.aln",
		"xa_acr_reactor.aln",
		"xa_acr_par.aln",
		"xa_acr_pass.aln",
		"xa_acr_compile.aln",
		"xa_acr_compile_a64.aln",
	}
}

// Read all compiler module files in order, inserting newline separators and verifying each exists.
// !caps: (!fs-ro !try)
func xacReadModulesLoop(dir string, mods XacStrList, first bool, accRev XacStrList) XacResult[any] {
	if (mods == nil) {
		return alCons(true, reverse(accRev))
	} else {
		mfile := alHead(mods)
		mpath := xacPathJoin(dir, mfile)
		if (!alTruthy(xacRegularFileP(mpath))) {
			return alCons(nil, alCat("missing compiler module: ", mpath))
		} else {
			txt := readFile(mpath)
			acc1 := func() any { if alTruthy(first) { return accRev }; return alCons("\n", accRev) }()
			acc2 := alCons(txt, acc1)
			rem := alTail(mods)
			if (rem == nil) {
				n := alLen(txt)
				acc3 := func() any { if ((n > 0) && (alAt(txt, -1) == 10)) { return acc2 }; return alCons("\n", acc2) }()
				return alCons(true, reverse(acc3))
			} else {
				return xacReadModulesLoop(dir, rem, nil, acc2)
			}
		}
	}
}

// Concatenate modular compiler sources and atomically publish xa_compiler_all.aln via temp-file rename.
// !caps: (!io !fs !exec !try)
func xacDoAssemble(dir string, opts XacOpts, emitOk bool, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "assemble", e, 1, t0)),
		(parts(xacReadModulesLoop(dir, xacCompilerModules(), true, nil)))(),
		func() any {
			prog := bytesConcat(parts)
			outPath := xacPathJoin(dir, "xa_compiler_all.aln")
			script := alCat("set -eu; PATH=/usr/bin:/bin; ", xacShPortableFns(), "t=$(mktemp -- \"$1/.xa_compiler_all.XXXXXXXX\"); ", "trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; chmod -- 644 \"$t\"; ", "mv_t \"$t\" \"$2\"")
			run := sysExec([]any{"/bin/sh", "-c", script, "_", dir, outPath}, prog)
			if (!(alHead(run) == 0)) {
				return xacErrOpts(opts, "assemble", "failed to publish assembled compiler source", 1, t0)
			} else {
				if alTruthy(emitOk) {
					t1 := sysTimeNs()
					ms := xacFormatMs((t1 - t0))
					if alTruthy(alGet(opts, "json")) {
						print(
							bytesConcat(
								[]any{
									"{\"ok\":true,\"stage\":\"assemble\",\"out\":",
									xacJsonStr(outPath),
									",\"bytes\":",
									alStr(alLen(prog)),
									",\"ms\":",
									ms,
									"}",
								},
							),
						)
					} else {
						print(alCat("Assembled ", alStr(alLen(xacCompilerModules())), " modules -> ", outPath, " (", alStr(alLen(prog)), " B) in ", ms, " ms"))
					}
				}
				return 0
			}
		}(),
	)
}

// Resolve and ownership/mode-verify (0700, non-symlink) the background compile daemon directory.
// !caps: (!fs-ro !exec !try)
func xacResolveDaemonDir(opts XacOpts, createP bool) XacResult[string] {
	d := alGet(opts, "daemon-dir")
	xdg := func() any { if (d == nil) { return xacGetenv("XDG_RUNTIME_DIR") }; return nil }()
	xdgNe := ((!(xdg == nil)) && (alLen(xdg) > 0))
	if ((!(d == nil)) && ((alLen(d) == 0) || alTruthy(xacHasBadPathCtrlP(d)))) {
		return alCons(nil, "invalid --daemon-dir path")
	} else if ((!(d == nil)) && (!(xacPathSymlinkHit(d) == nil))) {
		return alCons(nil, alCat("Security error: refusing symlinked --daemon-dir path: ", xacPathSymlinkHit(d)))
	} else if (alTruthy(xdgNe) && alTruthy(xacHasBadPathCtrlP(xdg))) {
		return alCons(nil, "invalid XDG_RUNTIME_DIR path")
	} else if (alTruthy(xdgNe) && (!(xacPathSymlinkHit(xdg) == nil))) {
		return alCons(nil, alCat("Security error: refusing symlinked daemon runtime directory: ", xacPathSymlinkHit(xdg)))
	} else {
		shPfx := alCat(xacShPortableFns(), "chk_pfx() { p=\"$1\"; ", "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; ", "while [ \"${#d}\" -gt 1 ]; do case \"$d\" in */) d=\"${d%/}\";; *) break;; esac; done; ", "chk_pfx \"$d\" || exit 1; ")
		shDef := "PATH=/usr/bin:/bin; d=\"${XDG_RUNTIME_DIR:-/tmp}/alien_daemon_$(id -u)\""
		shChk := func() any { if alTruthy(createP) { return alCat(shPfx, "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; [ \"$ow\" = \"$me\" ] || exit 1; else (umask 077 && mkdir -p -- \"$d\") || exit 1; chk_pfx \"$d\" || exit 1; [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; fi; cm_d 0700 \"$d\" || exit 1; [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$(id -u):700\" ] || exit 1; printf %s \"$d\"") }; return alCat(shPfx, "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; fi; printf %s \"$d\"") }()
		ex := func() any {
			if (d == nil) {
				return sysExec([]any{"/bin/sh", "-c", alCat(shDef, "; ", shChk)}, "")
			} else {
				return sysExec(
					[]any{
						"/bin/sh",
						"-c",
						alCat("PATH=/usr/bin:/bin; d=\"$1\"; [ -n \"$d\" ] || exit 1; ", shChk),
						"_",
						d,
					},
					"",
				)
			}
		}()
		rc := nth(0, ex)
		out := nth(1, ex)
		if ((rc == 0) && (alLen(out) > 0)) {
			cwd := func() any { if alTruthy(xacAbsPathP(out)) { return nil }; return xacCurrentDir() }()
			if (alTruthy(xacAbsPathP(out)) || alTruthy(cwd)) {
				return alCons(true, xacCallerPath(cwd, out))
			} else {
				return alCons(nil, "could not resolve daemon directory")
			}
		} else {
			return alCons(nil, "untrusted or inaccessible daemon directory")
		}
	}
}

// Classify the daemon AF_UNIX socket path as ok, missing, or untrusted based on owner and non-symlink checks.
// !caps: !exec
func xacCheckDaemonSock(ddir string, sock string) string {
	shCmd := alCat("PATH=/usr/bin:/bin; ", xacShPortableFns(), "if [ -e \"$2\" ] || [ -L \"$2\" ]; then [ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -S \"$2\" ] && [ ! -L \"$2\" ] || exit 2; me=$(id -u); owners=$(st '%u' -- \"$1\" \"$2\" 2>/dev/null) || exit 2; [ \"$owners\" = \"$me\n$me\" ] || exit 2; exit 0; fi; exit 1")
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", ddir, sock}, "")
	rc := nth(0, ex)
	if (rc == 0) {
		return "ok"
	} else if (rc == 1) {
		return "missing"
	} else {
		return "untrusted"
	}
}

// Resolve the client endpoint without a shell, keeping the managed start/stop path separate.
// local
// !caps: (!fs-ro !exec !try)
func xacDaemonClientDir(opts XacOpts, uid string) XacResult[string] {
	explicit := alGet(opts, "daemon-dir")
	xdg := func() any { if alTruthy(explicit) { return nil }; return xacGetenv("XDG_RUNTIME_DIR") }()
	runtime := func() any { if (alTruthy(xdg) && (alLen(xdg) > 0)) { return xdg }; return nil }()
	raw := alOr(
		explicit,
		func() any {
			return xacPathJoin(alOr(runtime, func() any { return "/tmp" }), alCat("alien_daemon_", uid))
		},
	)
	if (alTruthy(explicit) && ((alLen(explicit) == 0) || alTruthy(xacHasBadPathCtrlP(explicit)))) {
		return alCons(nil, "invalid --daemon-dir path")
	} else if (alTruthy(runtime) && alTruthy(xacHasBadPathCtrlP(runtime))) {
		return alCons(nil, "invalid XDG_RUNTIME_DIR path")
	} else {
		xdgLink := func() any { if alTruthy(runtime) { return xacPathSymlinkHit(runtime) }; return nil }()
		link := func() any { if alTruthy(xdgLink) { return nil }; return xacPathSymlinkHit(raw) }()
		cwd := func() any { if alTruthy(xacAbsPathP(raw)) { return nil }; return xacCurrentDir() }()
		if alTruthy(xdgLink) {
			return alCons(nil, alCat("Security error: refusing symlinked daemon runtime directory: ", xdgLink))
		} else if alTruthy(link) {
			return alCons(nil, func() any { if alTruthy(explicit) { return alCat("Security error: refusing symlinked --daemon-dir path: ", link) }; return "untrusted or inaccessible daemon directory" }())
		} else if (alTruthy(cwd) || alTruthy(xacAbsPathP(raw))) {
			return alCons(true, xacCallerPath(cwd, xacStripTrailingSlashes(raw)))
		} else {
			return alCons(nil, "could not resolve daemon directory")
		}
	}
}

// Fetch ownership, socket mode and the compiler identity in one no-follow stat batch.
// sys-lstat lacks uid/dev/ino; canonicalize only the compiler, never the endpoint entries.
// local
// !caps: (!fs-ro !exec !try)
func xacDaemonClientEndpoint(opts XacOpts, compiler any) XacResult[any] {
	uid := alOr(
		xacProcEuid(),
		func() any {
			return func() any {
				r := sysExec([]any{"/usr/bin/id", "-u"}, "")
				if (alHead(r) == 0) {
					return xacTrim(alHead(alTail(r)))
				} else {
					return nil
				}
			}()
		},
	)
	comp := func() any { if alTruthy(compiler) { return xacRealpath(compiler) }; return nil }()
	if ((uid == nil) || (alTruthy(compiler) && (comp == nil))) {
		return alCons(nil, "could not determine daemon client identity")
	} else {
		return xacLetOk(
			(dir(xacDaemonClientDir(opts, uid)))(),
			func() any {
				sock := xacPathJoin(dir, "alien.sock")
				paths := func() any { if alTruthy(comp) { return []any{dir, sock, comp} }; return []any{dir, sock} }()
				res := sysExec(append([]any{"/usr/bin/stat", "-c", "%u:%f:%d:%i:%s:%Y", "--"}, paths), "")
				out := alHead(alTail(res))
				nl1 := bytesFindByte(out, 0, 10)
				nl2 := func() any { if (nl1 < 0) { return -1 }; return bytesFindByte(out, alWrap((nl1 + 1)), 10) }()
				if ((nl1 < 0) || (!(alTruthy(stringEqAt(out, 0, alCat(uid, ":41c0:")))))) {
					return alCons(nil, func() any { if (xacTryLstat(dir) == nil) { return "daemon not running" }; return "untrusted or inaccessible daemon directory" }())
				} else if ((nl2 < 0) || (!(alTruthy(stringEqAt(out, alWrap((nl1 + 1)), alCat(uid, ":c180:")))))) {
					return alCons(nil, func() any { if (xacTryLstat(sock) == nil) { return "daemon not running" }; return "untrusted daemon socket ownership or symlink" }())
				} else if (!(alHead(res) == 0)) {
					return alCons(nil, "could not fingerprint compiler")
				} else if (comp == nil) {
					return alCons(true, alCons(sock, nil))
				} else {
					ownerEnd := bytesFindByte(out, alWrap((nl2 + 1)), 58)
					modeEnd := func() any { if (ownerEnd < 0) { return -1 }; return bytesFindByte(out, alWrap((ownerEnd + 1)), 58) }()
					end := alWrap((alLen(out) - 1))
					if ((ownerEnd >= 0) && (modeEnd >= 0) && (alWrap((modeEnd + 1)) < end) && (alAt(out, end) == 10)) {
						return alCons(true, alCons(sock, alSub(out, alWrap((modeEnd + 1)), end)))
					} else {
						return alCons(nil, "could not fingerprint compiler")
					}
				}
			}(),
		)
	}
}

// Read a numeric daemon PID only from a regular, non-symlink, user-owned pidfile.
// !caps: !exec
func xacReadTrustedPid(pidfile string) string {
	shCmd := alCat("PATH=/usr/bin:/bin; ", xacShPortableFns(), "[ -f \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u' \"$1\" 2>/dev/null)\" = \"$(id -u)\" ] && cat \"$1\"")
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", pidfile}, "")
	rc := nth(0, ex)
	raw := xacTrim(nth(1, ex))
	pv := xacParseUint(raw)
	if ((rc == 0) && (!(pv == nil))) {
		return raw
	} else {
		return "0"
	}
}

// Invoke the native compiler's one-shot --compile-daemon mode with optional --daemon-input batch stdin.
// !caps: (!io !fs !exec !try)
func xacDoDaemon(opts XacOpts, selfDir string, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "compile-daemon", e, 1, t0)),
		(compiler(xacResolveCompiler(opts, selfDir)))(),
		func() any {
			dinPath := alGet(opts, "daemon-input")
			if ((!(dinPath == nil)) && (!alTruthy(xacRegularFileP(dinPath)))) {
				return xacErrOpts(opts, "compile-daemon", alCat("daemon input file not found: ", dinPath), 1, t0)
			} else {
				inStr := func() any { if (dinPath == nil) { return "" }; return readFile(dinPath) }()
				r0 := []any{"--compile-daemon", compiler}
				r1 := xacPushOptFlag(r0, "--gc-stats", alGet(opts, "gc-stats"))
				gcszS := alGet(opts, "gc-size")
				r2 := func() any { if alTruthy(xacPosUintStr(gcszS)) { return xacPushOptKv(r1, "--gc-size", gcszS) }; return r1 }()
				r3 := xacPushOptFlag(r2, "--no-typecheck", alGet(opts, "no-typecheck"))
				r4 := xacPushOptFlag(r3, "--strict-types", alGet(opts, "strict-types"))
				cmd := reverse(r4)
				ex := sysExec(cmd, inStr)
				rc := nth(0, ex)
				out := nth(1, ex)
				err := nth(2, ex)
				nrc := xacNormRc(rc)
				if alTruthy(alGet(opts, "json")) {
					if (rc == 0) {
						print(
							bytesConcat(
								[]any{
									"{\"ok\":true,\"stage\":\"compile-daemon\",\"stdout\":",
									xacJsonStr(out),
									",\"stderr\":",
									xacJsonStr(err),
									",\"rc\":0,\"ms\":",
									xacFormatMs((sysTimeNs() - t0)),
									"}",
								},
							),
						)
						return 0
					} else {
						return xacEmitJsonErr("compile-daemon", xacPickErrMsg(out, err, "compile-daemon failed"), nrc, t0)
					}
				} else {
					xacForwardIo(out, err)
					if ((dinPath == nil) && (rc == 0) && (alLen(out) == 0)) {
						xacWriteStderr("Note: --compile-daemon invoked with empty stdin; pass --daemon-input <file> for batch requests.\n")
					}
					return nrc
				}
			}
		}(),
	)
}

// Read the private pipe in chunks, avoiding one syscall per byte of RPC frame.
// local
// !caps: (!io !fs-ro !try)
func xacUxRpcReadRequest(pipeP bool) any {
	if alTruthy(pipeP) {
		r := xaTry(
			func() any {
				return readFile("/proc/self/fd/0")
			},
		)
		if alEq(alAt(r, 0), alSym("ok")) {
			frame := alAt(r, 1)
			n := alLen(frame)
			if ((n > 0) && (n <= 65536) && (bytesFindByte(frame, 0, 10) == alWrap((n - 1)))) {
				return frame
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return alCat(readLine(), "\n")
	}
}

// The watchdog covers connect, send and receive together. A full accept queue
// can block unix-connect even before the bounded read and write operations.
// !caps: (!io !fs-ro !net !try)
func xacUxRpcWorker(sock string, waitMs int64, pipeP bool) int64 {
	frame := xacUxRpcReadRequest(pipeP)
	fd := func() any { if alTruthy(frame) { return unixConnect(sock) }; return nil }()
	if (fd == nil) {
		return 2
	} else {
		sent := unixWriteBounded(fd, frame, waitMs)
		reply := func() any { if alTruthy(sent) { return unixReadLineBounded(fd, 262144, waitMs) }; return nil }()
		unixClose(fd)
		if (reply == nil) {
			return 3
		} else {
			print(reply)
			return 0
		}
	}
}

// Keep the watchdog and the running executable, resolving its procfs path without a shell when possible.
// !caps: (!fs-ro !exec)
func xacUxRpc(sock string, reqStr string, deadline string, waitMs string) XacResult[string] {
	if (alTruthy(xacHasBadCtrlP(reqStr)) ||
		alTruthy(xacStrContainsP(reqStr, "\n")) ||
		alTruthy(xacStrContainsP(reqStr, "\r"))) {
		return alCons(nil, "unsafe control character in daemon request")
	} else if (alLen(reqStr) > 65535) {
		return alCons(nil, "daemon request too large")
	} else {
		self := sysReadlink("/proc/self")
		ex := sysExec(
			func() any {
				if (alTruthy(self) && alTruthy(xacPosUintStr(self))) {
					return []any{
						"/usr/bin/timeout",
						"--kill-after=0.1s",
						deadline,
						alCat("/proc/", self, "/exe"),
						"--internal-daemon-rpc",
						sock,
						waitMs,
						"pipe",
					}
				} else {
					return []any{
						"/bin/sh",
						"-c",
						"exec /usr/bin/timeout --kill-after=0.1s \"$1\" \"/proc/$PPID/exe\" --internal-daemon-rpc \"$2\" \"$3\"",
						"_",
						deadline,
						sock,
						waitMs,
					}
				}
			}(),
			alCat(reqStr, "\n"),
		)
		rc := alHead(ex)
		if (rc == 0) {
			out := alHead(alTail(ex))
			return alCons(true, alSub(out, 0, alWrap((alLen(out) - 1))))
		} else if (rc == 2) {
			return alCons(nil, "daemon not running")
		} else if ((rc == 124) || (rc == 137)) {
			return alCons(nil, "daemon RPC deadline exceeded")
		} else {
			return alCons(nil, "daemon closed connection or timed out")
		}
	}
}

// Send a short-timeout (0.5s) daemon control RPC such as (ping), (identity), or (quit).
// !caps: (!fs-ro !exec)
func xacUxRpcControl(sock string, req string) XacResult[string] {
	return xacUxRpc(sock, req, "0.5s", "500")
}

// Fingerprint a compiler binary via stat device/inode/size/mtime to detect stale daemons.
// !caps: !exec
func xacCompilerFingerprint(compiler string) any {
	ex := sysExec([]any{"/usr/bin/stat", "-Lc", "%d:%i:%s:%Y", "--", compiler}, "")
	fingerprint := xacTrim(alHead(alTail(ex)))
	if ((alHead(ex) == 0) && (alLen(fingerprint) > 0)) {
		return fingerprint
	} else {
		return nil
	}
}

// Compare an identity RPC reply with the selected compiler fingerprint.
func xacDaemonIdentityMatchesP(reply XacResult[string], fingerprint string) bool {
	return alAnd(alHead(reply), func() any { return alEqual(alTail(reply), alCat("PONG ", fingerprint)) })
}

// Confirm the selected compiler fingerprint before sending a build request.
// !caps: (!fs-ro !exec)
func xacDaemonMatchesP(sock string, fingerprint string) bool {
	return xacDaemonIdentityMatchesP(xacUxRpcControl(sock, "(identity)"), fingerprint)
}

// Poll briefly until a newly spawned compile daemon binds, listens, and reports the expected compiler identity.
// !caps: (!fs-ro !exec)
func xacWaitDaemonLoop(ddir string, sock string, fingerprint string, tries int64) bool {
	st := xacCheckDaemonSock(ddir, sock)
	if alEqual(st, "ok") {
		return alOr(
			xacDaemonMatchesP(sock, fingerprint),
			func() any {
				return func() any {
					sysExec([]any{"/bin/sleep", "0.02"}, "")
					return xacDaemonMatchesP(sock, fingerprint)
				}()
			},
		)
	} else if (alEqual(st, "untrusted") || (tries <= 0)) {
		return nil
	} else {
		sysExec([]any{"/bin/sleep", "0.02"}, "")
		return xacWaitDaemonLoop(ddir, sock, fingerprint, alWrap((tries - 1)))
	}
}

// Print the --daemon-start success summary in either JSON or human-readable format.
// !caps: !io
func xacEmitDaemonStartOk(opts XacOpts, pidVal string, sock string, ddir string, t0 int64) int64 {
	ms := xacFormatMs((sysTimeNs() - t0))
	if alTruthy(alGet(opts, "json")) {
		print(
			bytesConcat(
				[]any{
					"{\"ok\":true,\"stage\":\"daemon-start\",\"pid\":",
					pidVal,
					",\"sock\":",
					xacJsonStr(sock),
					",\"dir\":",
					xacJsonStr(ddir),
					",\"ms\":",
					ms,
					"}",
				},
			),
		)
	} else {
		print(alCat("Daemon started (pid=", pidVal, ", sock=", sock, ", dir=", ddir, ") in ", ms, " ms"))
	}
	return 0
}

// Acquire an atomic mkdir lock directory for daemon start/stop, reaping locks stale for >= 10 seconds.
// !caps: !exec
func xacAcquireStartLock(lockdir string, tries int64) bool {
	ex := sysExec([]any{"/bin/mkdir", lockdir}, "")
	rc := nth(0, ex)
	if (rc == 0) {
		return true
	} else if (tries <= 0) {
		shStale := alCat("PATH=/usr/bin:/bin; ", xacShPortableFns(), "if [ -d \"$1\" ] && [ ! -L \"$1\" ]; then mt=$(st '%Y' \"$1\" 2>/dev/null || echo 0); now=$(date +%s 2>/dev/null || echo 0); if [ \"$((now - mt))\" -ge 10 ]; then rmdir \"$1\" 2>/dev/null || true; fi; fi; mkdir \"$1\" 2>/dev/null")
		ex2 := sysExec([]any{"/bin/sh", "-c", shStale, "_", lockdir}, "")
		return (nth(0, ex2) == 0)
	} else {
		_ = sysExec([]any{"/bin/sleep", "0.02"}, "")
		return xacAcquireStartLock(lockdir, alWrap((tries - 1)))
	}
}

// Release the daemon start/stop mkdir lock directory.
// !caps: !exec
func xacReleaseStartLock(lockdir string) any {
	_ = sysExec([]any{"/bin/rmdir", lockdir}, "")
	return nil
}

// Compiler entry `--daemon-start` launches: the warm AIR x86-64 compile daemon.
func xacDaemonEntry() string {
	return "xa-unix-daemon-serve-air"
}

// Start the compile daemon (`xac-daemon-entry`) detached in the background, record its PID, and await identity readiness.
// !caps: (!fs !exec)
func xacLaunchDaemon(ddir string, sock string, pidfile string, compiler string, fingerprint string) XacResult[any] {
	shCmd := "\"$1\" --call \"$4\" --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; /bin/rm -f -- \"$3\" && printf '%s\\n' \"$pid\" > \"$3\""
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", compiler, sock, pidfile, xacDaemonEntry()}, "")
	if (!(alHead(ex) == 0)) {
		return alCons(nil, xacPickErrMsg(alHead(alTail(ex)), nth(2, ex), "failed to launch compile daemon"))
	} else if alTruthy(xacWaitDaemonLoop(ddir, sock, fingerprint, 40)) {
		return alCons(true, nil)
	} else {
		return alCons(nil, "compile daemon failed to report its compiler identity")
	}
}

// The start lock serializes CLI writers. Recheck the socket inode before unlinking it.
// !caps: !exec
func xacDaemonSocketId(sock string) any {
	r := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			alCat("PATH=/usr/bin:/bin; ", xacShPortableFns(), "st '%d:%i:%u:%f' -- \"$1\""),
			"_",
			sock,
		},
		"",
	)
	if (alHead(r) == 0) {
		return alHead(alTail(r))
	} else {
		return nil
	}
}

// A failed unix-connect conflates several errors. Also require the trusted inode to have no
// bound socket in the kernel table (including a daemon that has bound but not called listen).
// !caps: !exec
func xacReapStaleDaemonSock(sock string, socketId string) bool {
	cmd := alCat("set -eu; PATH=/usr/bin:/bin; ", xacShPortableFns(), "[ -S \"$1\" ] && [ ! -L \"$1\" ] && [ -w \"$1\" ] || exit 1; ", "[ \"$(st '%u' -- \"$1\")\" = \"$(id -u)\" ] || exit 1; ", "paths=$(awk 'NR>1 && index($0,\"alien.sock\") && NF>=8 {for(i=0;i<7;i++) sub(/^[^[:space:]]+[[:space:]]+/,\"\"); print}' /proc/net/unix) || exit 1; ", "while IFS= read -r p; do case \"$p\" in ", "/*) if [ \"$p\" = \"$1\" ] || [ \"$p\" -ef \"$1\" ]; then exit 1; fi ;; ", "alien.sock|*/alien.sock) exit 1 ;; esac; done <<EOF\n$paths\nEOF\n", "[ \"$(st '%d:%i:%u:%f' -- \"$1\")\" = \"$2\" ] && [ ! -L \"$1\" ] && [ -S \"$1\" ] && rm -- \"$1\"")
	ex := sysExec([]any{"/bin/sh", "-c", cmd, "_", sock, xacTrim(socketId)}, "")
	return (alHead(ex) == 0)
}

// Under the start lock, reuse a matching daemon or replace only a confirmed stale socket.
// !caps: (!fs !exec)
func xacDaemonStartLocked(ddir string, sock string, pidfile string, compiler string, fingerprint string) XacResult[any] {
	sockSt := xacCheckDaemonSock(ddir, sock)
	if alEqual(sockSt, "untrusted") {
		return alCons(nil, "untrusted daemon socket ownership or symlink")
	} else if alEqual(sockSt, "missing") {
		return xacLaunchDaemon(ddir, sock, pidfile, compiler, fingerprint)
	} else {
		socketId := xacDaemonSocketId(sock)
		reply := xacUxRpcControl(sock, "(identity)")
		if alTruthy(xacDaemonIdentityMatchesP(reply, fingerprint)) {
			return alCons(true, nil)
		} else if ((alHead(reply) == nil) &&
			alEqual(alTail(reply), "daemon not running") &&
			alTruthy(socketId) &&
			alTruthy(xacReapStaleDaemonSock(sock, socketId))) {
			return xacLaunchDaemon(ddir, sock, pidfile, compiler, fingerprint)
		} else {
			return alCons(nil, "daemon identity mismatch or daemon unresponsive (use --daemon-stop before retrying)")
		}
	}
}

// Handle --daemon-start: validate AF_UNIX sun_path length, acquire start lock, launch daemon, and report status.
// !caps: (!io !fs !exec !try)
func xacDoDaemonStart(opts XacOpts, selfDir string, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "daemon-start", e, 1, t0)),
		(compiler(xacResolveCompiler(opts, selfDir)))(ddir(xacResolveDaemonDir(opts, true))),
		func() any {
			fingerprint := xacCompilerFingerprint(compiler)
			sock := xacPathJoin(ddir, "alien.sock")
			pidfile := xacPathJoin(ddir, "daemon.pid")
			lockdir := xacPathJoin(ddir, "start.lock")
			if (alLen(sock) > 107) {
				return xacErrOpts(
					opts,
					"daemon-start",
					alCat("daemon socket path is ", alStr(alLen(sock)), " bytes, over the 107-byte AF_UNIX sun_path limit: ", sock, " -- pass a shorter --daemon-dir or a shorter XDG_RUNTIME_DIR"),
					1,
					t0,
				)
			} else if (fingerprint == nil) {
				return xacErrOpts(opts, "daemon-start", "could not fingerprint compiler", 1, t0)
			} else if (!(alTruthy(xacAcquireStartLock(lockdir, 100)))) {
				return xacErrOpts(opts, "daemon-start", "timeout waiting for daemon start lock", 1, t0)
			} else {
				res := xacDaemonStartLocked(ddir, sock, pidfile, compiler, fingerprint)
				xacReleaseStartLock(lockdir)
				if alTruthy(alHead(res)) {
					return xacEmitDaemonStartOk(opts, xacReadTrustedPid(pidfile), sock, ddir, t0)
				} else {
					return xacErrOpts(opts, "daemon-start", alTail(res), 1, t0)
				}
			}
		}(),
	)
}

// Confirm /proc/<pid>/cmdline is the managed daemon on this socket before waiting for exit or sending SIGTERM.
// !caps: !exec
func xacStopManagedDaemon(pidStr string, sock string) bool {
	pid := xacParseUint(pidStr)
	return alAnd(
		pid,
		func() any {
			return alAnd(
				(pid > 1),
				func() any {
					return func() any {
						shCmd := alCat("PATH=/usr/bin:/bin; ", "is_daemon() { ALIEN_DAEMON_SOCKET=\"$2\" awk 'BEGIN {RS=\"\\0\"} ", "NR==2 {a=$0} NR==3 {b=$0} NR==4 {c=$0} NR==5 {d=$0} ", "END {exit !(NR==5 && a==\"--call\" && b==\"xa-unix-daemon-serve-air\" && c==\"--arg\" && d==ENVIRON[\"ALIEN_DAEMON_SOCKET\"])}' \"/proc/$1/cmdline\" 2>/dev/null; }; ", "wait_daemon() { i=0; while is_daemon \"$1\" \"$2\"; do ", "[ \"$i\" -lt 15 ] || return 1; sleep 0.02; i=$((i+1)); done; }; ", "is_daemon \"$1\" \"$2\" || exit 1; ", "wait_daemon \"$1\" \"$2\" || { is_daemon \"$1\" \"$2\" && kill \"$1\" 2>/dev/null; wait_daemon \"$1\" \"$2\"; }")
						ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", pidStr, sock}, "")
						return (alHead(ex) == 0)
					}()
				},
			)
		},
	)
}

// Under the start lock, send (quit), stop any managed daemon process, and unlink pidfile and socket.
// !caps: (!fs !exec)
func xacDaemonStopLocked(ddir string, sock string, pidfile string) XacResult[any] {
	sockSt := xacCheckDaemonSock(ddir, sock)
	if alEqual(sockSt, "untrusted") {
		return alCons(nil, "untrusted daemon socket ownership or symlink")
	} else {
		pid := xacReadTrustedPid(pidfile)
		reply := func() any { if alEqual(sockSt, "ok") { return xacUxRpcControl(sock, "(quit)") }; return nil }()
		managedStopped := xacStopManagedDaemon(pid, sock)
		if (alTruthy(managedStopped) ||
			alEqual(xacCheckDaemonSock(ddir, sock), "missing") ||
			(alTruthy(reply) && (alHead(reply) == nil) && alEqual(alTail(reply), "daemon not running"))) {
			sysUnlink(pidfile)
			sysUnlink(sock)
			return alCons(true, nil)
		} else {
			return alCons(nil, "daemon did not stop before the RPC deadline")
		}
	}
}

// Handle --daemon-stop: lock the daemon directory, shut down the managed daemon cleanly, and report result.
// !caps: (!io !fs !exec !try)
func xacDoDaemonStop(opts XacOpts, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "daemon-stop", e, 1, t0)),
		(ddir(xacResolveDaemonDir(opts, nil)))(),
		func() any {
			sock := xacPathJoin(ddir, "alien.sock")
			pidfile := xacPathJoin(ddir, "daemon.pid")
			lockdir := xacPathJoin(ddir, "start.lock")
			locked := alAnd(xacTryStat(ddir), func() any { return xacAcquireStartLock(lockdir, 100) })
			res := func() any {
				if alTruthy(locked) {
					return xacDaemonStopLocked(ddir, sock, pidfile)
				} else if (xacTryStat(ddir) == nil) {
					return alCons(true, nil)
				} else {
					return alCons(nil, "timeout waiting for daemon start lock")
				}
			}()
			ms := xacFormatMs((sysTimeNs() - t0))
			if alTruthy(locked) {
				xacReleaseStartLock(lockdir)
			}
			if (alHead(res) == nil) {
				return xacErrOpts(opts, "daemon-stop", alTail(res), 1, t0)
			} else {
				if alTruthy(alGet(opts, "json")) {
					print(bytesConcat([]any{"{\"ok\":true,\"stage\":\"daemon-stop\",\"dir\":", xacJsonStr(ddir), ",\"ms\":", ms, "}"}))
				} else {
					print(alCat("Daemon stopped (dir=", ddir, ") in ", ms, " ms"))
				}
				return 0
			}
		}(),
	)
}

// Handle --daemon-status: verify socket ownership, probe (ping), and report running/stopped status.
// !caps: (!io !fs !net !exec !try)
func xacDoDaemonStatus(opts XacOpts, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "daemon-status", e, 1, t0)),
		(ddir(xacResolveDaemonDir(opts, nil)))(),
		func() any {
			sock := xacPathJoin(ddir, "alien.sock")
			sockSt := xacCheckDaemonSock(ddir, sock)
			if alEqual(sockSt, "untrusted") {
				return xacErrOpts(opts, "daemon-status", "untrusted daemon socket ownership or symlink", 1, t0)
			} else {
				r := func() any { if alEqual(sockSt, "ok") { return xacUxRpcControl(sock, "(ping)") }; return alCons(nil, "missing") }()
				running := alAnd(alHead(r), func() any { return alEqual(alTail(r), "PONG") })
				if alTruthy(alGet(opts, "json")) {
					print(
						bytesConcat(
							[]any{
								"{\"ok\":true,\"stage\":\"daemon-status\",\"running\":",
								func() any { if alTruthy(running) { return "true" }; return "false" }(),
								",\"sock\":",
								xacJsonStr(sock),
								",\"dir\":",
								xacJsonStr(ddir),
								"}",
							},
						),
					)
				} else if alTruthy(running) {
					print(alCat("Daemon running (sock=", sock, ", dir=", ddir, ")"))
				} else {
					print(alCat("Daemon stopped (dir=", ddir, ")"))
				}
				return 0
			}
		}(),
	)
}

// True when .gitattributes exists via lstat but is a symlink or not a regular file.
// !caps: (!fs-ro !try)
func xacGitattributesUnsafeP() bool {
	st := xacTryLstat(".gitattributes")
	return ((!(st == nil)) && (!((nth(2, st) & 61440) == 32768)))
}

// The new content is built in a fresh O_EXCL temp file (mktemp) in the same directory and
// rename(2)d over .gitattributes, so a symlink/hardlink swapped in at .gitattributes is
// replaced, never written through.  Preserves the original mode; refuses a read-only file.
// Returns the sys-exec result (rc out err); rc 0 = success.
// !caps: !exec
func xacEnsureGitattributes(attrLine string) []any {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			alCat("PATH=/usr/bin:/bin; ", xacShPortableFns(), "if [ -L .gitattributes ]; then exit 1; fi; if [ -e .gitattributes ] && grep -qxF -- \"$1\" .gitattributes 2>/dev/null; then exit 0; fi; if [ -e .gitattributes ] && [ ! -w .gitattributes ]; then echo \".gitattributes is not writable\" >&2; exit 1; fi; t=$(mktemp ./.gitattributes.XXXXXX) || exit 1; if [ -f .gitattributes ]; then cat .gitattributes > \"$t\" || { rm -f \"$t\"; exit 1; }; if [ -s \"$t\" ] && [ \"$(tail -c 1 \"$t\" | od -An -tx1 | tr -d ' ')\" != 0a ]; then printf '\\n' >> \"$t\"; fi; fi; printf '%s\\n' \"$1\" >> \"$t\" && { if [ -f .gitattributes ]; then cp_mode .gitattributes \"$t\"; else chmod -- 644 \"$t\"; fi; } && mv_t \"$t\" .gitattributes || { rm -f \"$t\"; exit 1; }"),
			"_",
			attrLine,
		},
		"",
	)
	return ex
}

// Check whether the current working directory is inside a Git work tree.
// !caps: !exec
func xacInGitWorkTreeP() bool {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; [ \"$(git rev-parse --is-inside-work-tree 2>/dev/null)\" = true ]",
		},
		"",
	)
	return (nth(0, ex) == 0)
}

// Handle --setup-git-diff: configure diff.alien.textconv with a canonical render path and safely update .gitattributes.
// !caps: (!io !fs !exec !try)
func xacDoSetupGitDiff(opts XacOpts, selfDir string, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "setup-git-diff", e, 1, t0)),
		(renderBin0(xacResolveRenderBin(opts, selfDir)))(),
		func() any {
			renderBin := xacRealpath(renderBin0)
			lang := alGet(opts, "setup-git-diff")
			textconv := alCat(xacShQuote(renderBin), " --lang ", xacShQuote(lang), " --file")
			attrLine := "*.aln diff=alien"
			dry := (!(alGet(opts, "dry-run") == nil))
			if ((renderBin == nil) || (!alTruthy(xacAbsPathP(renderBin)))) {
				return xacErrOpts(
					opts,
					"setup-git-diff",
					alCat("refusing to store a non-absolute render path in git config: ", renderBin0),
					1,
					t0,
				)
			} else if alTruthy(xacGitattributesUnsafeP()) {
				return xacErrOpts(
					opts,
					"setup-git-diff",
					".gitattributes is a symlink or not a regular file; refusing to modify it",
					1,
					t0,
				)
			} else if ((!alTruthy(dry)) && (!alTruthy(xacInGitWorkTreeP()))) {
				return xacErrOpts(
					opts,
					"setup-git-diff",
					"not inside a git work tree (run --setup-git-diff from within a git repository); nothing was written",
					1,
					t0,
				)
			} else if alTruthy(dry) {
				ms := xacFormatMs((sysTimeNs() - t0))
				if alTruthy(alGet(opts, "json")) {
					print(
						bytesConcat(
							[]any{
								"{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":true,\"lang\":",
								xacJsonStr(lang),
								",\"config_key\":\"diff.alien.textconv\"",
								",\"textconv\":",
								xacJsonStr(textconv),
								",\"attr\":",
								xacJsonStr(attrLine),
								",\"ms\":",
								ms,
								"}",
							},
						),
					)
				} else {
					print(alCat("Would run: git config diff.alien.textconv \"", textconv, "\""))
					print(alCat("Would ensure .gitattributes contains: ", attrLine))
				}
				return 0
			} else {
				ga := xacEnsureGitattributes(attrLine)
				if (!(nth(0, ga) == 0)) {
					return xacErrOpts(
						opts,
						"setup-git-diff",
						xacPickErrMsg(nth(1, ga), nth(2, ga), "failed to update .gitattributes"),
						1,
						t0,
					)
				} else {
					ex := sysExec([]any{"git", "config", "diff.alien.textconv", textconv}, "")
					rc := nth(0, ex)
					out := nth(1, ex)
					err := nth(2, ex)
					if (!(rc == 0)) {
						return xacErrOpts(
							opts,
							"setup-git-diff",
							xacPickErrMsg(out, err, "git config diff.alien.textconv failed"),
							xacNormRc(rc),
							t0,
						)
					} else {
						ms := xacFormatMs((sysTimeNs() - t0))
						if alTruthy(alGet(opts, "json")) {
							print(
								bytesConcat(
									[]any{
										"{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":false,\"lang\":",
										xacJsonStr(lang),
										",\"config_key\":\"diff.alien.textconv\"",
										",\"textconv\":",
										xacJsonStr(textconv),
										",\"attr\":",
										xacJsonStr(attrLine),
										",\"ms\":",
										ms,
										"}",
									},
								),
							)
						} else {
							print(alCat("Configured git diff.alien.textconv -> ", textconv))
							print(alCat("Ensured .gitattributes contains: ", attrLine))
						}
						return 0
					}
				}
			}
		}(),
	)
}

// Reject --caps and --check-contracts when invoked in a mode that does not enforce them.
func xacUnsupportedSecFlagsErr(opts XacOpts, mode string) any {
	if (!(alGet(opts, "caps") == nil)) {
		return alCat(mode, " does not support --caps")
	} else if alTruthy(alGet(opts, "check-contracts")) {
		return alCat(mode, " does not support --check-contracts")
	} else {
		return nil
	}
}

// Reject compiler flags (--caps, --check-contracts, --no-typecheck, -O2, --shake, --profile, --trace) unsupported by
// XAO linker mode (AIR XAO7 objects for x86-64 or aarch64-linux).
func xacUnsupportedXaoFlagsErr(opts XacOpts, mode string) any {
	secErr := xacUnsupportedSecFlagsErr(opts, mode)
	if (!(secErr == nil)) {
		return secErr
	} else if alTruthy(alGet(opts, "no-typecheck")) {
		return alCat(mode, " does not support --no-typecheck")
	} else if alTruthy(alGet(opts, "strict-types")) {
		return alCat(mode, " does not support --strict-types")
	} else if alTruthy(alGet(opts, "o2")) {
		return alCat(mode, " does not support -O2")
	} else if alTruthy(alGet(opts, "shake")) {
		return alCat(mode, " does not support --shake")
	} else if alTruthy(alGet(opts, "profile")) {
		return alCat(mode, " does not support --profile / --profile-json")
	} else if (!(alGet(opts, "trace") == nil)) {
		return alCat(mode, " does not support --trace")
	} else {
		return nil
	}
}

// Build the Alien expression that unpacks validated --args and appends optional --file-arg/--aln-file-arg values.
func xacSjitArgsExpr(fargSnap any, hasLfarg bool) string {
	e0 := "(if (and (pairp raw-args) (null (cdr raw-args)) (let ((a0 (car raw-args))) (or (null a0) (and (pairp a0) (xac-proper-list-p a0))))) (car raw-args) (error \"invalid --args: expected single proper list\"))"
	e1 := func() any { if (fargSnap == nil) { return e0 }; return alCat("(append ", e0, " (list (read-file ", xacLispStr(fargSnap), ")))") }()
	e2 := func() any { if (hasLfarg == nil) { return e1 }; return alCat("(append ", e1, " (list lfval))") }()
	return e2
}

// Generate the temporary Alien driver module invoking xa-jit-sandbox or xa-jit-sandbox-isolated (Tier-2 seccomp).
func xacSjitDriverSrc(fargSnap any, hasLfarg bool, fnName string, capsStr string, maxBytes string, maxSteps string, timeoutMs string, safeJit bool) string {
	argsExpr := xacSjitArgsExpr(fargSnap, hasLfarg)
	hdr := func() any {
		if (alTruthy(safeJit) && alTruthy(hasLfarg)) {
			return "(xac-safe-jit-run b c r)"
		} else if alTruthy(safeJit) {
			return "(xac-safe-jit-run b r)"
		} else if alTruthy(hasLfarg) {
			return "(xac-safe-jit-run a b c r)"
		} else {
			return "(xac-safe-jit-run a b r)"
		}
	}()
	progParam := func() any { if alTruthy(safeJit) { return "(src-str str)" }; return "(forms (list a))" }()
	params := func() any { if alTruthy(hasLfarg) { return alCat("(", progParam, " (raw-args (list (list b))) (lfval (list c)))") }; return alCat("(", progParam, " (raw-args (list (list b))))") }()
	capsAnn := func() any { if (fargSnap == nil) { return "!jit" }; return "(!jit !fs-ro)" }()
	sbCall := func() any { if alTruthy(safeJit) { return alCat("(xa-jit-sandbox-isolated src-str ", xacLispStr(fnName), " args \"none\" ", maxBytes, " ", maxSteps, " ", timeoutMs, ")") }; return alCat("(xa-jit-sandbox forms ", xacLispStr(fnName), " args ", xacLispStr(capsStr), " ", maxBytes, " ", maxSteps, ")") }()
	return bytesConcat(
		[]any{
			"(def (xac-proper-list-p a) ((xs (list a))) -> bool\n",
			"  (if (null xs) t (let ((tl (cdr xs))) (if (null tl) t (if (pairp tl) (xac-proper-list-p tl) nil)))))\n",
			"(def ",
			hdr,
			" ",
			params,
			" -> r ",
			capsAnn,
			"\n",
			"  (let* ((args ",
			argsExpr,
			")\n",
			"         (res ",
			sbCall,
			"))\n",
			"    (if (and (vecp res) (fx>= (len res) 2) (eq (at res 0) 'ok))\n",
			"      (at res 1)\n",
			"      (let ((emsg (if (and (vecp res) (fx>= (len res) 2)) (at res 1) \"sandbox execution failed\")))\n",
			"        (error (if (stringp emsg) emsg (format-sexp emsg)))))))\n",
		},
	)
}

// Report whether the host kernel runs natively on AArch64 (`uname -m` is aarch64 or arm64).
// !caps: !exec
func xacJitHostA64P() bool {
	ex := sysExec([]any{"uname", "-m"}, "")
	m := func() any { if (nth(0, ex) == 0) { return xacTrim(nth(1, ex)) }; return "" }()
	return (alEqual(m, "aarch64") || alEqual(m, "arm64"))
}

// Report whether the host OS kernel is Darwin (`uname -s` is Darwin).
// !caps: !exec
func xacHostDarwinP() bool {
	ex := sysExec([]any{"uname", "-s"}, "")
	s := func() any { if (nth(0, ex) == 0) { return xacTrim(nth(1, ex)) }; return "" }()
	return alEqual(s, "Darwin")
}

// Report whether this CLI runs on a macOS Apple Silicon host: a zero-fork stat of the macOS SystemVersion.plist
// gates the `uname -sm` check, so a Linux host only pays one failed stat and never forks.
// !caps: (!fs-ro !exec !try)
func xacHostMacosArm64P() bool {
	return alAnd(
		xacRegularFileP("/System/Library/CoreServices/SystemVersion.plist"),
		func() any {
			return func() any {
				ex := sysExec([]any{"uname", "-sm"}, "")
				return ((nth(0, ex) == 0) && alEqual(xacTrim(nth(1, ex)), "Darwin arm64"))
			}()
		},
	)
}

// True when opts describe a source build (a --file/--aln-manifest input with no non-compile mode such as --fmt,
// --lean, --verify, --emit-air or --jit-aln), the only invocations whose default target follows the host.
// local
func xacSourceBuildP(opts XacOpts) bool {
	return (((!(alGet(opts, "file") == nil)) || (!(alGet(opts, "manifest") == nil))) &&
		(alGet(opts, "help") == nil) &&
		(xacActiveNonCompileFlag(opts) == nil))
}

// Native macOS Apple Silicon host defaults: a source build without --target targets aarch64-apple-darwin, and an
// aarch64-apple-darwin build links through host clang: --bin/--out-elf <path> becomes --link-exe <path>, and a build
// without any output flag links a private temporary executable (`darwin-tmp-link`; run under --run or --acr, then
// removed). Linux hosts and explicit non-Darwin targets keep their options unchanged.
// !caps: (!fs-ro !exec !try)
func xacHostDarwinOpts(opts XacOpts) XacOpts {
	tgt := alGet(opts, "target")
	if ((!alTruthy(xacSourceBuildP(opts))) ||
		(!((tgt == nil) || alEqual(tgt, "aarch64-apple-darwin"))) ||
		(!alTruthy(xacHostMacosArm64P()))) {
		return opts
	} else {
		o1 := func() any { if (tgt == nil) { return alPut(opts, "target", "aarch64-apple-darwin") }; return opts }()
		if alTruthy(alGet(o1, "lib")) {
			return o1
		} else if ((!(alGet(o1, "bin") == nil)) && (xacOutputModeCount(o1) == 1)) {
			return alPut(alDel(o1, "bin"), "link-exe", alGet(o1, "bin"))
		} else if (xacOutputModeCount(o1) == 0) {
			return alPut(o1, "darwin-tmp-link", true)
		} else {
			return o1
		}
	}
}

// Apply `xac-host-darwin-opts` to a successful option parse, passing parse errors through unchanged.
// !caps: (!fs-ro !exec !try)
func xacHostDarwinResult(r XacResult[any]) XacResult[any] {
	if alTruthy(alHead(r)) {
		return alCons(true, xacHostDarwinOpts(alTail(r)))
	} else {
		return r
	}
}

// Validate a PATH-discovered helper before exec: absolute, regular, executable and free of control characters, then
// `chk_hit`: neither it nor its directory is world-writable, every ancestor of the path and of its readlink -f target
// passes `anc_ok`, and entries under $HOME are owned by the current user.
// !caps: (!fs-ro !exec !try)
func xacJitSafeExecP(path any) bool {
	if ((!stringp(path)) ||
		(!alTruthy(xacAbsPathP(path))) ||
		(!alTruthy(xacRegularFileP(path))) ||
		(!alTruthy(xacExecutableP(path))) ||
		alTruthy(xacHasBadPathCtrlP(path))) {
		return nil
	} else {
		return (nth(
			0,
			sysExec([]any{"/bin/sh", "-c", alCat(xacShTrustFns(), "; chk_hit \"$1\""), "_", path}, ""),
		) == 0)
	}
}

// Locate one qemu binary: a system bin dir or verified ~/.local/bin first, else the first vetted absolute-$PATH hit
// (`path_hit`) that also passes `xac-jit-safe-exec-p`; nil when absent or unsafe.
// !caps: (!fs-ro !exec !try)
func xacJitFindQemuOne(name string) any {
	q1 := xacResolveExtBin(name)
	if (alTruthy(xacAbsPathP(q1)) && alTruthy(xacRegularFileP(q1)) && alTruthy(xacExecutableP(q1))) {
		return q1
	} else {
		ex := sysExec([]any{"/bin/sh", "-c", alCat(xacShTrustFns(), "; path_hit \"$1\""), "_", name}, "")
		q2 := func() any { if (nth(0, ex) == 0) { return nth(1, ex) }; return nil }()
		if alTruthy(xacJitSafeExecP(q2)) {
			return q2
		} else {
			return nil
		}
	}
}

// Locate qemu-aarch64 (or qemu-aarch64-static) used to run AArch64 compiler binaries on non-AArch64 hosts.
// !caps: (!fs-ro !exec !try)
func xacJitFindQemu() any {
	q1 := xacJitFindQemuOne("qemu-aarch64")
	if (!(q1 == nil)) {
		return q1
	} else {
		return xacJitFindQemuOne("qemu-aarch64-static")
	}
}

// Read a little-endian u16 at `off` of a raw byte string.
func xacJitU16At(raw any, off int64) int64 {
	return (alAt(raw, off) | alWrap(alShl(alAt(raw, alWrap((off + 1))), 8)))
}

// Read a little-endian u64 at `off`, returning -1 for values >= 2^60 (never valid ELF offsets or sizes here).
func xacJitU64At(raw any, off int64) int64 {
	lo := bytesU32At(raw, off)
	hi := bytesU32At(raw, alWrap((off + 4)))
	if (hi < 268435456) {
		return alWrap((lo + alWrap(alShl(hi, 32))))
	} else {
		return -1
	}
}

// Round a note field size up to the ELF 4-byte note alignment.
func xacJitAlign4(n int64) int64 {
	r := (n & 3)
	if (r == 0) {
		return n
	} else {
		return alWrap((n + alWrap((4 - r))))
	}
}

// Collect `(file-start . file-end)` ranges of non-empty PT_LOAD segments, or 'invalid when any PT_LOAD lies
// outside the file or has memsz < filesz.
func xacJitCollectLoads(raw any, flen int64, phoff int64, i int64, phnum int64, acc any) any {
	if (i >= phnum) {
		return acc
	} else {
		ph := alWrap((phoff + alWrap((i * 56))))
		pty := bytesU32At(raw, ph)
		if (pty == 1) {
			poff := xacJitU64At(raw, alWrap((ph + 8)))
			pfsz := xacJitU64At(raw, alWrap((ph + 32)))
			pmsz := xacJitU64At(raw, alWrap((ph + 40)))
			if ((poff < 0) || (pfsz < 0) || (pmsz < pfsz) || (poff > flen) || (pfsz > alWrap((flen - poff)))) {
				return alSym("invalid")
			} else {
				return xacJitCollectLoads(
					raw,
					flen,
					phoff,
					alWrap((i + 1)),
					phnum,
					func() any { if (pfsz > 0) { return alCons(alCons(poff, alWrap((poff + pfsz))), acc) }; return acc }(),
				)
			}
		} else {
			return xacJitCollectLoads(raw, flen, phoff, alWrap((i + 1)), phnum, acc)
		}
	}
}

// True iff the file range [lo, hi) lies entirely inside one collected PT_LOAD range.
func xacJitInLoadsP(lo int64, hi int64, loads any) bool {
	if (loads == nil) {
		return nil
	} else if ((lo >= alHead(alHead(loads))) && (hi <= alTail(alHead(loads)))) {
		return true
	} else {
		return xacJitInLoadsP(lo, hi, alTail(loads))
	}
}

// Walk the ELF notes in [pos, end) for the `ALIEN_AIR_1` JIT capability note (type 0x41495201) whose descriptor
// matches the ELF machine: 'm4b-x64-jit (EM_X86_64) or 'a64-air-jit (EM_AARCH64); nil if none is present.
func xacJitScanNoteEntries(raw any, pos int64, end int64, emach int64) any {
	if (alWrap((pos + 12)) > end) {
		return nil
	} else {
		nsz := bytesU32At(raw, pos)
		dsz := bytesU32At(raw, alWrap((pos + 4)))
		nty := bytesU32At(raw, alWrap((pos + 8)))
		if ((nsz > 1024) || (dsz > 4096)) {
			return nil
		} else {
			npad := xacJitAlign4(nsz)
			dpad := xacJitAlign4(dsz)
			nxt := alWrap((alWrap((pos + 12)) + alWrap((npad + dpad))))
			if ((nxt <= pos) || (nxt > end)) {
				return nil
			} else if ((nty == 1095324161) &&
				(nsz == 12) &&
				(dsz == 16) &&
				alEqual(alSub(raw, alWrap((pos + 12)), alWrap((pos + 24))), alCat("ALIEN_", "AIR_1", bytesByte(0)))) {
				desc := alSub(raw, alWrap((pos + 24)), alWrap((pos + 40)))
				if ((emach == 62) && alEqual(desc, alCat("M4B_X64_", "JIT_V01", bytesByte(0)))) {
					return alSym("m4b-x64-jit")
				} else if ((emach == 183) && alEqual(desc, alCat("A64_AIR_", "JIT_V01", bytesByte(0)))) {
					return alSym("a64-air-jit")
				} else {
					return xacJitScanNoteEntries(raw, nxt, end, emach)
				}
			} else {
				return xacJitScanNoteEntries(raw, nxt, end, emach)
			}
		}
	}
}

// Scan every PT_NOTE program header lying inside a PT_LOAD segment for the AIR JIT capability note.
func xacJitScanNotePhdrs(raw any, flen int64, phoff int64, i int64, phnum int64, loads any, emach int64) any {
	if (i >= phnum) {
		return nil
	} else {
		ph := alWrap((phoff + alWrap((i * 56))))
		pty := bytesU32At(raw, ph)
		if (pty == 4) {
			poff := xacJitU64At(raw, alWrap((ph + 8)))
			pfsz := xacJitU64At(raw, alWrap((ph + 32)))
			pmsz := xacJitU64At(raw, alWrap((ph + 40)))
			hit := func() any {
				if ((poff >= 64) &&
					(pfsz >= 12) &&
					(pfsz <= 65536) &&
					(pmsz >= pfsz) &&
					(poff <= flen) &&
					(pfsz <= alWrap((flen - poff))) &&
					alTruthy(xacJitInLoadsP(poff, alWrap((poff + pfsz)), loads))) {
					return xacJitScanNoteEntries(raw, poff, alWrap((poff + pfsz)), emach)
				} else {
					return nil
				}
			}()
			if (!(hit == nil)) {
				return hit
			} else {
				return xacJitScanNotePhdrs(raw, flen, phoff, alWrap((i + 1)), phnum, loads, emach)
			}
		} else {
			return xacJitScanNotePhdrs(raw, flen, phoff, alWrap((i + 1)), phnum, loads, emach)
		}
	}
}

// Structurally inspect a static ELF64 LE executable (ET_EXEC, EV_CURRENT, 64-byte header) and return (e_machine .
// note-kind) where note-kind is the AIR JIT capability found via PT_NOTE (or nil); (0 . nil) for unreadable, non-ELF
// or malformed files. Marker bytes appended to a file or stored in user data never count: only a bounded PT_NOTE
// inside a PT_LOAD does.
// !caps: (!fs-ro !try)
func xacJitInspectBin(path string) struct{ Head int64; Tail any } {
	if ((!alTruthy(xacRegularFileP(path))) || (xacFileSize(path) > 268435456)) {
		return alCons(0, nil)
	} else {
		tr := xaTry(
			func() any {
				return mmapFile(path)
			},
		)
		if (vecp(tr) && (alLen(tr) >= 2) && alEq(alAt(tr, 0), alSym("ok"))) {
			raw := alAt(tr, 1)
			flen := func() any { if stringp(raw) { return alLen(raw) }; return 0 }()
			if ((flen >= 64) &&
				(alAt(raw, 0) == 127) &&
				(alAt(raw, 1) == 69) &&
				(alAt(raw, 2) == 76) &&
				(alAt(raw, 3) == 70) &&
				(alAt(raw, 4) == 2) &&
				(alAt(raw, 5) == 1) &&
				(alAt(raw, 6) == 1)) {
				etype := xacJitU16At(raw, 16)
				emach := xacJitU16At(raw, 18)
				phoff := xacJitU64At(raw, 32)
				phent := xacJitU16At(raw, 54)
				phnum := xacJitU16At(raw, 56)
				if ((etype == 2) &&
					(bytesU32At(raw, 20) == 1) &&
					(xacJitU16At(raw, 52) == 64) &&
					(phent == 56) &&
					(phnum >= 1) &&
					(phnum <= 128) &&
					(phoff >= 64) &&
					(phoff <= flen) &&
					(alWrap((phnum * 56)) <= alWrap((flen - phoff)))) {
					loads := xacJitCollectLoads(raw, flen, phoff, 0, phnum, nil)
					if (alEq(loads, alSym("invalid")) || (loads == nil)) {
						return alCons(0, nil)
					} else {
						return alCons(emach, xacJitScanNotePhdrs(raw, flen, phoff, 0, phnum, loads, emach))
					}
				} else {
					return alCons(0, nil)
				}
			} else {
				return alCons(0, nil)
			}
		} else {
			return alCons(0, nil)
		}
	}
}

// Resolve the JIT compiler: an explicit --compiler wins; otherwise prefer an `alt-name` build (e.g.
// alien-compiler-a64) next to the CLI's real executable, or on an absolute $PATH entry when it passes
// `xac-jit-safe-exec-p`, before the default alien-compiler.
// !caps: (!fs-ro !exec !try)
func xacJitResolveCompFor(opts XacOpts, selfDir string, altName any) XacResult[string] {
	if ((alGet(opts, "compiler") == nil) && stringp(altName)) {
		sib := xacProbeExec(xacJoinAll(xacRealSelfDir(selfDir), []any{altName}))
		hit := func() any {
			if (sib == nil) {
				ph := xacWhich(altName)
				if alTruthy(xacJitSafeExecP(ph)) {
					return ph
				} else {
					return nil
				}
			} else {
				return sib
			}
		}()
		if (hit == nil) {
			return xacResolveCompiler(opts, selfDir)
		} else {
			return alCons(true, hit)
		}
	} else {
		return xacResolveCompiler(opts, selfDir)
	}
}

// Absolute, symlink-resolved form of a compiler path for running it under qemu-aarch64, whose option parser would
// otherwise take a relative path such as `-x/comp` for a flag; the path itself when it cannot be resolved.
// !caps: (!fs-ro !try)
func xacJitAbsComp(comp string) string {
	rp := xacRealpath(comp)
	if (stringp(rp) && alTruthy(xacAbsPathP(rp))) {
		return rp
	} else {
		return comp
	}
}

// Resolve how to run a --jit-aln compiler as (exec-prefix . compiler): AArch64 targets need an AArch64 AIR binary
// carrying the A64 JIT note (through qemu-aarch64 off-host); x86-64 needs a compiler carrying the M4B x86-64 JIT note.
// !caps: (!fs-ro !exec !try)
func xacJitResolveRunner(opts XacOpts, selfDir string) XacResult[any] {
	if alTruthy(xacA64TargetP(opts)) {
		hostA64 := xacJitHostA64P()
		qbin := func() any { if alTruthy(hostA64) { return nil }; return xacJitFindQemu() }()
		if ((!alTruthy(hostA64)) && (qbin == nil)) {
			return alCons(nil, "--jit-aln --target aarch64-linux requires qemu-aarch64 on this host (not found)")
		} else {
			cr := xacJitResolveCompFor(opts, selfDir, "alien-compiler-a64")
			if (alHead(cr) == nil) {
				return cr
			} else {
				comp := alTail(cr)
				info := xacJitInspectBin(comp)
				if alEq(alTail(info), alSym("a64-air-jit")) {
					if (qbin == nil) {
						return alCons(true, alCons(nil, comp))
					} else {
						return alCons(true, alCons([]any{qbin}, xacJitAbsComp(comp)))
					}
				} else if (alHead(info) == 183) {
					return alCons(nil, alCat("--jit-aln --target aarch64-linux requires a JIT-capable AArch64 AIR compiler binary (missing A64 AIR JIT ELF note in: ", comp, ")"))
				} else {
					return alCons(nil, alCat("--jit-aln --target aarch64-linux requires an AArch64 AIR compiler binary (pass --compiler <aarch64-compiler>; got non-AArch64 binary: ", comp, ")"))
				}
			}
		}
	} else {
		cr := xacResolveCompiler(opts, selfDir)
		if (alHead(cr) == nil) {
			return cr
		} else {
			comp := alTail(cr)
			if alEq(alTail(xacJitInspectBin(comp)), alSym("m4b-x64-jit")) {
				return alCons(true, alCons(nil, comp))
			} else {
				return alCons(nil, alCat("--jit-aln requires a JIT-capable x86-64 compiler binary (missing M4B x86-64 JIT ELF note in: ", comp, ")"))
			}
		}
	}
}

// Snapshot inputs into a private temp dir, execute the generated Tier-1/Tier-2 JIT sandbox driver (behind `exec-pfx`,
// e.g. qemu-aarch64, when non-nil), and format output.
// !caps: (!io !fs !exec !try)
func xacSjitRunDriver(opts XacOpts, execPfx XacStrList, compiler string, jitPath string, ioPack []any, fnName string, capsStr string, maxBytes string, maxSteps string, timeoutMs string, safeJit bool, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "jit", e, 1, t0)),
		tmpDir(xacMktempDir("xa_cli_sjit"))(),
		func() any {
			inputPath := xacPathJoin(tmpDir, "input.aln")
			driverPath := xacPathJoin(tmpDir, "driver.aln")
			src := nth(0, ioPack)
			argsSrc := nth(1, ioPack)
			argsBody := func() any {
				if alTruthy(argsSrc) {
					sb := xacSkipShebang(argsSrc, alLen(argsSrc))
					if (sb > 0) {
						return alSub(argsSrc, sb, alLen(argsSrc))
					} else {
						return argsSrc
					}
				} else {
					return nil
				}
			}()
			fargData := nth(2, ioPack)
			lfargData := nth(3, ioPack)
			wrappedArgs := func() any { if alTruthy(argsBody) { return alCat("((", argsBody, "\n))") }; return "((nil))" }()
			hasFarg := (!(fargData == nil))
			hasLfarg := (!(lfargData == nil))
			fargSnap := func() any { if alTruthy(hasFarg) { return xacPathJoin(tmpDir, "file_arg.dat") }; return nil }()
			lfargSnap := func() any { if alTruthy(hasLfarg) { return xacPathJoin(tmpDir, "aln_file_arg.aln") }; return nil }()
			_w1 := writeFile(inputPath, src)
			_w1b := func() any { if alTruthy(hasFarg) { return writeFile(fargSnap, fargData) }; return nil }()
			_w1c := func() any { if alTruthy(hasLfarg) { return writeFile(lfargSnap, lfargData) }; return nil }()
			drv := xacSjitDriverSrc(fargSnap, hasLfarg, fnName, capsStr, maxBytes, maxSteps, timeoutMs, safeJit)
			_w3 := writeFile(driverPath, drv)
			inFlag := func() any { if alTruthy(safeJit) { return "--file-arg" }; return "--aln-file-arg" }()
			r0 := reverse(
				append(
					execPfx,
					[]any{
						compiler,
						"--jit-aln",
						driverPath,
						"--call",
						"xac-safe-jit-run",
						inFlag,
						inputPath,
						"--args",
						wrappedArgs,
					},
				),
			)
			r0b := func() any { if alTruthy(hasLfarg) { return xacPushOptKv(r0, "--aln-file-arg", lfargSnap) }; return r0 }()
			r1 := xacPushOptFlag(r0b, "--raw", alGet(opts, "raw"))
			r2 := xacPushOptFlag(r1, "--format-program", alGet(opts, "format-program"))
			r3 := xacPushOptFlag(r2, "--gc-stats", alGet(opts, "gc-stats"))
			gcszS := alGet(opts, "gc-size")
			r4 := func() any { if alTruthy(xacPosUintStr(gcszS)) { return xacPushOptKv(r3, "--gc-size", gcszS) }; return r3 }()
			r5 := xacPushOptFlag(r4, "--no-typecheck", alGet(opts, "no-typecheck"))
			r6 := xacPushOptFlag(r5, "--strict-types", alGet(opts, "strict-types"))
			cmd := reverse(r6)
			ex := sysExec(cmd, "")
			_rm := xacRmTempDir(tmpDir)
			rc := nth(0, ex)
			out := nth(1, ex)
			err := nth(2, ex)
			nrc := xacNormRc(rc)
			modeS := func() any { if alTruthy(safeJit) { return "safe-jit" }; return "sandbox" }()
			if alTruthy(alGet(opts, "json")) {
				if (rc == 0) {
					print(
						bytesConcat(
							[]any{
								"{\"ok\":true,\"stage\":\"jit\",\"mode\":",
								xacJsonStr(modeS),
								",\"file\":",
								xacJsonStr(jitPath),
								",\"fn\":",
								xacJsonStr(fnName),
								",\"stdout\":",
								xacJsonStr(out),
								",\"stderr\":",
								xacJsonStr(err),
								",\"rc\":0,\"ms\":",
								xacFormatMs((sysTimeNs() - t0)),
								"}",
							},
						),
					)
					return 0
				} else {
					return xacEmitJsonErrFn(
						"jit",
						xacPickErrMsg(out, err, "JIT sandbox execution failed"),
						fnName,
						nrc,
						t0,
					)
				}
			} else {
				xacForwardIo(out, err)
				return nrc
			}
		}(),
	)
}

// Handle --jit-aln with --sandbox or --safe-jit: enforce size/limit/caps guards, read inputs, and launch the sandbox driver.
// !caps: (!io !fs !exec !try)
func xacDoJitSandboxed(opts XacOpts, selfDir string, safeJit bool, t0 int64) int64 {
	capsStr := alMapGetOr(opts, "caps", "none")
	maxBytes := alMapGetOr(opts, "max-bytes", "4194304")
	maxSteps := alMapGetOr(opts, "max-steps", "1000000")
	timeoutMs := alMapGetOr(opts, "timeout-ms", "5000")
	fnName := alMapGetOr(opts, "run", "main")
	jitPath := alGet(opts, "jit-aln")
	argsRaw := alGet(opts, "args")
	farg := alGet(opts, "file-arg")
	lfarg := alGet(opts, "aln-file-arg")
	if alTruthy(alGet(opts, "check-contracts")) {
		return xacErrOpts(
			opts,
			"jit",
			"--jit-aln --sandbox/--safe-jit does not support --check-contracts",
			1,
			t0,
		)
	} else if (alTruthy(safeJit) && (!(alEqual(capsStr, "none")))) {
		return xacErrOpts(opts, "jit", "--safe-jit requires --caps none (fail closed)", 1, t0)
	} else if (!(alTruthy(xacEvalLimitOkP(maxBytes)) &&
		alTruthy(xacEvalLimitOkP(maxSteps)) &&
		alTruthy(xacEvalLimitOkP(timeoutMs)))) {
		return xacErrOpts(
			opts,
			"jit",
			"--max-bytes, --max-steps, and --timeout-ms must be positive decimal integers (at most 18 digits)",
			1,
			t0,
		)
	} else if ((alLen(fnName) == 0) ||
		alTruthy(xacHasBadCtrlP(fnName)) ||
		alTruthy(xacHasBadCtrlP(capsStr)) ||
		alTruthy(xacHasBadCtrlP(jitPath)) ||
		alTruthy(xacHasBadCtrlP(argsRaw)) ||
		alTruthy(xacHasBadCtrlP(farg)) ||
		alTruthy(xacHasBadCtrlP(lfarg))) {
		return xacErrOpts(
			opts,
			"jit",
			"unsafe control character or empty function name in safe-jit input",
			1,
			t0,
		)
	} else if ((!(argsRaw == nil)) && (alLen(argsRaw) > 1048576)) {
		return xacErrOpts(opts, "jit", "--args exceeds 1048576 byte limit", 1, t0)
	} else if (!alTruthy(xacRegularFileP(jitPath))) {
		return xacErrOpts(opts, "jit", alCat("JIT input file not found: ", jitPath), 1, t0)
	} else if (xacFileSize(jitPath) > 1048576) {
		return xacErrOpts(opts, "jit", alCat("JIT input file exceeds 1048576 byte limit: ", jitPath), 1, t0)
	} else if ((!(farg == nil)) && ((!alTruthy(xacRegularFileP(farg))) || (xacFileSize(farg) > 1048576))) {
		return xacErrOpts(
			opts,
			"jit",
			alCat("--file-arg missing or exceeds 1048576 byte limit: ", farg),
			1,
			t0,
		)
	} else if ((!(lfarg == nil)) && ((!alTruthy(xacRegularFileP(lfarg))) || (xacFileSize(lfarg) > 1048576))) {
		return xacErrOpts(
			opts,
			"jit",
			alCat("--aln-file-arg missing or exceeds 1048576 byte limit: ", lfarg),
			1,
			t0,
		)
	} else {
		return xacLetOkWith(
			e(xacErrOpts(opts, "jit", e, 1, t0)),
			argsSrc(xacValidateArgs(argsRaw))(runner(xacJitResolveRunner(opts, selfDir))),
			func() any {
				src := readFile(jitPath)
				fargData := func() any { if (farg == nil) { return nil }; return readFile(farg) }()
				lfargData := func() any { if (lfarg == nil) { return nil }; return readFile(lfarg) }()
				if (alLen(src) > 1048576) {
					return xacErrOpts(opts, "jit", alCat("JIT input file exceeds 1048576 byte limit: ", jitPath), 1, t0)
				} else if ((!(fargData == nil)) && (alLen(fargData) > 1048576)) {
					return xacErrOpts(opts, "jit", alCat("--file-arg exceeds 1048576 byte limit: ", farg), 1, t0)
				} else if ((!(lfargData == nil)) && (alLen(lfargData) > 1048576)) {
					return xacErrOpts(opts, "jit", alCat("--aln-file-arg exceeds 1048576 byte limit: ", lfarg), 1, t0)
				} else {
					return xacSjitRunDriver(
						opts,
						alHead(runner),
						alTail(runner),
						jitPath,
						[]any{src, argsSrc, fargData, lfargData},
						fnName,
						capsStr,
						maxBytes,
						maxSteps,
						timeoutMs,
						safeJit,
						t0,
					)
				}
			}(),
		)
	}
}

// Handle --jit-aln: validate the target (x86-64, or aarch64-linux through qemu off-host), then route
// --sandbox/--safe-jit to the sandboxed driver or bundle imports and invoke direct in-process JIT.
// !caps: (!io !fs !exec !try)
func xacDoJit(opts XacOpts, selfDir string, t0 int64) int64 {
	safeJit := (!(alGet(opts, "safe-jit") == nil))
	sandbox := (!(alGet(opts, "sandbox") == nil))
	a64 := xacA64TargetP(opts)
	if (!(alGet(opts, "bench") == nil)) {
		return xacErrOpts(opts, "jit", "--jit-aln does not support --bench", 1, t0)
	} else if alTruthy(alGet(opts, "profile")) {
		return xacErrOpts(opts, "jit", "--jit-aln does not support --profile / --profile-json", 1, t0)
	} else if (!(alGet(opts, "trace") == nil)) {
		return xacErrOpts(opts, "jit", "--jit-aln does not support --trace", 1, t0)
	} else if alTruthy(alGet(opts, "format-program")) {
		return xacErrOpts(opts, "jit", "--jit-aln does not support --format-program", 1, t0)
	} else if (alTruthy(a64) && alTruthy(safeJit) && (!alTruthy(xacJitHostA64P()))) {
		return xacErrOpts(
			opts,
			"jit",
			"--jit-aln --target aarch64-linux --safe-jit requires a native aarch64 host (seccomp-bpf is unsupported under qemu-aarch64; use --sandbox for Tier-1 in-process sandboxing)",
			1,
			t0,
		)
	} else if (alTruthy(safeJit) || alTruthy(sandbox)) {
		return xacDoJitSandboxed(opts, selfDir, safeJit, t0)
	} else {
		secErr := xacUnsupportedSecFlagsErr(opts, "--jit-aln")
		if (!(secErr == nil)) {
			return xacErrOpts(opts, "jit", secErr, 1, t0)
		} else {
			jitPath := alGet(opts, "jit-aln")
			if (!alTruthy(xacRegularFileP(jitPath))) {
				return xacErrOpts(opts, "jit", alCat("JIT input file not found: ", jitPath), 1, t0)
			} else {
				return xacLetOkWith(
					e(xacErrOpts(opts, "jit", e, 1, t0)),
					(runner(xacJitResolveRunner(opts, selfDir)))(),
					xacLetTagged(
						e(xacErrOpts(opts, "jit", e, 1, t0)),
						alSym("bundled"),
						bundledPath,
						bpair,
						xacPrepareBundledFileEx(opts, jitPath, nil, selfDir, runner),
						func() any {
							mac := xacMacroCompileInput(opts, runner, bundledPath, bpair)
							mpair := func() any { if alEq(alHead(mac), alSym("expanded")) { return alTail(mac) }; return nil }()
							workPath := func() any { if alTruthy(mpair) { return alTail(mpair) }; return bundledPath }()
							compiler := alTail(runner)
							runFn := alGet(opts, "run")
							base0 := append(
								alHead(runner),
								func() any {
									if alTruthy(alGet(opts, "no-typecheck")) {
										return []any{compiler, "--no-typecheck", "--jit-aln", workPath}
									} else if alTruthy(alGet(opts, "strict-types")) {
										return []any{compiler, "--strict-types", "--jit-aln", workPath}
									} else {
										return []any{compiler, "--jit-aln", workPath}
									}
								}(),
							)
							base1 := func() any { if (runFn == nil) { return base0 }; return append(base0, []any{"--call", runFn}) }()
							cmd := xacAppendRunFlags(base1, opts)
							ex := sysExec(cmd, "")
							rc := nth(0, ex)
							out := nth(1, ex)
							err := nth(2, ex)
							nrc := xacNormRc(rc)
							xacCleanupMac(mpair)
							xacCleanupBundle(bpair)
							if alTruthy(alGet(opts, "json")) {
								if (rc == 0) {
									print(
										bytesConcat(
											[]any{
												"{\"ok\":true,\"stage\":\"jit\",\"file\":",
												xacJsonStr(jitPath),
												",\"stdout\":",
												xacJsonStr(out),
												",\"stderr\":",
												xacJsonStr(err),
												",\"rc\":0,\"ms\":",
												xacFormatMs((sysTimeNs() - t0)),
												"}",
											},
										),
									)
									return 0
								} else {
									return xacEmitJsonErr("jit", xacPickErrMsg(out, err, "JIT execution failed"), nrc, t0)
								}
							} else {
								xacForwardIo(out, err)
								return nrc
							}
						}(),
					),
				)
			}
		}
	}
}

// Build the compiler CLI input flags for either --aln-manifest or --aln-file-arg.
func xacInputFlags(opts XacOpts) XacStrList {
	man := alGet(opts, "manifest")
	if (!(man == nil)) {
		return []any{"--aln-manifest", man}
	} else {
		return []any{"--aln-file-arg", alGet(opts, "file")}
	}
}

// Print the human-readable build summary line using a precomputed byte size when >= 0 to avoid re-statting output.
// local
// !caps: (!io !fs-ro !try)
func xacBuildSummarySized(opts XacOpts, binPath string, backend string, t0 int64, knownSz int64) any {
	t1 := sysTimeNs()
	sz := func() any { if (knownSz >= 0) { return knownSz }; return xacFileSize(binPath) }()
	ms := xacFormatMs((t1 - t0))
	desc := func() any { if alTruthy(xacNonX64TargetP(opts)) { return alCat("target=", alGet(opts, "target")) }; return alCat("backend=", backend) }()
	return print(alCat("Built ", binPath, " (", alStr(sz), " B, ", desc, ") in ", ms, " ms"))
}

// Print the human-readable build summary line with output size, backend/target, and elapsed ms.
// !caps: (!io !fs-ro !try)
func xacBuildSummary(opts XacOpts, binPath string, backend string, t0 int64) any {
	return xacBuildSummarySized(opts, binPath, backend, t0, -1)
}

// Emit compile-stage success output as single-line JSON or stderr diagnostics plus build summary, reusing known-sz when >= 0.
// local
// !caps: (!io !fs !try)
func xacEmitBuildOkSized(opts XacOpts, binPath string, backend string, err string, t0 int64, knownSz int64) any {
	if alTruthy(alGet(opts, "json")) {
		t1 := sysTimeNs()
		sz := func() any { if (knownSz >= 0) { return knownSz }; return xacFileSize(binPath) }()
		ms := xacFormatMs((t1 - t0))
		tgtJson := func() any { if alTruthy(xacNonX64TargetP(opts)) { return alCat(",\"target\":", xacJsonStr(alGet(opts, "target"))) }; return "" }()
		return print(
			bytesConcat(
				[]any{
					"{\"ok\":true,\"stage\":\"compile\",\"bin\":",
					xacJsonStr(binPath),
					",\"bytes\":",
					alStr(sz),
					",\"backend\":",
					xacJsonStr(backend),
					tgtJson,
					",\"ms\":",
					ms,
					"}",
				},
			),
		)
	} else {
		xacWriteStderr(err)
		return xacBuildSummarySized(opts, binPath, backend, t0, knownSz)
	}
}

// Emit compile-stage success output as single-line JSON or stderr diagnostics plus a build summary.
// !caps: (!io !fs !try)
func xacEmitBuildOk(opts XacOpts, binPath string, backend string, err string, t0 int64) any {
	return xacEmitBuildOkSized(opts, binPath, backend, err, t0, -1)
}

// Build next to the destination so publication is a same-filesystem rename.
// !caps: (!fs-ro !exec !try)
func xacBuildStagingDir(destination any) XacResult[string] {
	if (destination == nil) {
		return xacMktempDir("xa_cli_bin")
	} else {
		template := xacPathJoin(xacDirname(destination), ".alien-build.XXXXXX")
		ex := sysExec([]any{"mktemp", "-d", "--", template}, "")
		out := alHead(alTail(ex))
		if ((alHead(ex) == 0) && (alLen(out) > 1)) {
			return alCons(true, alSub(out, 0, alWrap((alLen(out) - 1))))
		} else {
			return alCons(nil, "failed to create private staging directory next to output")
		}
	}
}

// Atomically rename a staged binary into the requested --bin destination and emit build success output with known byte size.
// local
// !caps: (!io !fs !try)
func xacFinishBuildSized(opts XacOpts, staged string, backend string, err string, t0 int64, emitOk bool, knownSz int64) int64 {
	destination := alGet(opts, "bin")
	if (alTruthy(destination) && (!(alTruthy(sysRename(staged, destination))))) {
		return xacErrOpts(opts, "compile", alCat("could not publish output: ", destination), 1, t0)
	} else {
		if alTruthy(emitOk) {
			xacEmitBuildOkSized(
				opts,
				alOr(destination, func() any { return staged }),
				backend,
				err,
				t0,
				knownSz,
			)
		}
		return 0
	}
}

// Atomically rename a staged binary into the requested --bin destination and emit build success output.
// !caps: (!io !fs !try)
func xacFinishBuild(opts XacOpts, staged string, backend string, err string, t0 int64, emitOk bool) int64 {
	return xacFinishBuildSized(opts, staged, backend, err, t0, emitOk, -1)
}

// Report a compile-stage failure via structured JSON or forwarded child stdout/stderr.
// !caps: (!io !fs)
func xacEmitBuildFail(opts XacOpts, out string, err string, rc int64, fallback string, t0 int64) int64 {
	nrc := xacNormRc(rc)
	if alTruthy(alGet(opts, "json")) {
		return xacEmitJsonErr("compile", xacPickErrMsg(out, err, fallback), nrc, t0)
	} else {
		xacForwardIo(out, err)
		return nrc
	}
}

// Compile and link via the incremental XAO linker (alien-link), generating a temp manifest for single/bundled files.
// !caps: (!io !fs !exec !try)
func xacBuildXao(opts XacOpts, compiler string, selfDir string, binPath string, t0 int64, emitOk bool) int64 {
	secErr := xacUnsupportedXaoFlagsErr(opts, "--xao-cache")
	xaoDir := alGet(opts, "xao-cache")
	badXao := alAnd(
		(!(xaoDir == nil)),
		func() any {
			return alOr((alLen(xaoDir) == 0), func() any { return xacHasBadPathCtrlP(xaoDir) })
		},
	)
	xaoHit := func() any { if ((!(secErr == nil)) || (xaoDir == nil) || alTruthy(badXao)) { return nil }; return xacPathSymlinkHit(xaoDir) }()
	if (!(secErr == nil)) {
		return xacErrOpts(opts, "compile", secErr, 1, t0)
	} else if alTruthy(badXao) {
		return xacErrOpts(opts, "compile", "invalid --xao-cache path", 1, t0)
	} else if (!(xaoHit == nil)) {
		return xacErrOpts(
			opts,
			"compile",
			alCat("Security error: refusing symlinked --xao-cache path: ", xaoHit),
			1,
			t0,
		)
	} else {
		return xacLetOkWith(
			e(xacErrOpts(opts, "compile", e, 1, t0)),
			(linker(xacResolveXaoLinker(opts, selfDir)))(),
			func() any {
				if alTruthy(xacOutputAliasP(binPath, linker)) {
					return xacErrOpts(opts, "compile", "output aliases the XAO linker", 1, t0)
				} else {
					manOpt := alGet(opts, "manifest")
					return xacLetOkWith(
						e(xacErrOpts(opts, "compile", e, 1, t0)),
						(tmpDir(func() any { if (manOpt == nil) { return xacMktempDir("xa_cli_man") }; return alCons(true, nil) }()))(),
						func() any {
							tmpMan := func() any { if (manOpt == nil) { return xacPathJoin(tmpDir, "tmp.manifest") }; return nil }()
							manPath := func() any { if (manOpt == nil) { return tmpMan }; return manOpt }()
							if (!(tmpMan == nil)) {
								xfiles := alGet(opts, "xao-files")
								mtxt := func() any { if (xfiles == nil) { return alCat(alGet(opts, "file"), "\n") }; return alCat(stringJoin(xfiles, "\n"), "\n") }()
								writeFile(tmpMan, mtxt)
							}
							workersS := alGet(opts, "workers")
							r0 := reverse(
								[]any{
									linker,
									"--manifest",
									manPath,
									"--out-elf",
									binPath,
									"--compiler",
									compiler,
									"--cache-dir",
									xaoDir,
								},
							)
							r1 := func() any { if alTruthy(xacPosUintStr(workersS)) { return xacPushOptKv(r0, "--workers", workersS) }; return r0 }()
							r2 := func() any { if alTruthy(xacA64TargetP(opts)) { return xacPushOptKv(r1, "--target", "aarch64-linux") }; return r1 }()
							cmd := reverse(r2)
							ex := sysExec(cmd, "")
							rc := nth(0, ex)
							out := nth(1, ex)
							err := nth(2, ex)
							xacRmTempDir(tmpDir)
							if ((!(rc == 0)) &&
								alTruthy(alGet(opts, "xao-nan-fallback")) &&
								(manOpt == nil) &&
								(stringFind(alCat(out, err), "Cannot serialize f64 NaN as Alien source", 0) >= 0)) {
								return -2
							} else if (!(rc == 0)) {
								return xacEmitBuildFail(opts, out, err, rc, "xao linker failed", t0)
							} else if (!alTruthy(xacRegularFileP(binPath))) {
								if alTruthy(alGet(opts, "json")) {
									return xacEmitJsonErr(
										"compile",
										xacPickErrMsg(out, err, alCat("xao linker produced no output: ", binPath)),
										1,
										t0,
									)
								} else {
									xacForwardIo(out, err)
									return xacErr(alCat("xao linker produced no output: ", binPath))
								}
							} else {
								if alTruthy(emitOk) {
									xacEmitBuildOk(opts, binPath, "xao", err, t0)
								}
								return 0
							}
						}(),
					)
				}
			}(),
		)
	}
}

// Build the argument S-expression for the x86-64 and AArch64 `*-full-prof` entrypoints: caps, shake unless
// `--no-shake` (matching their packed defaults), profile, packed, O2, contract checks, trace target.
func xacAirFullProfArgs(opts XacOpts) string {
	traceRaw := alGet(opts, "trace")
	traceEnc := func() any { if (traceRaw == nil) { return "nil" }; return xacLispStr(traceRaw) }()
	return alCat("(", xacLispStr(alMapGetOr(opts, "caps", "all")), " ", func() any { if alTruthy(alGet(opts, "no-shake")) { return "nil " }; return "t " }(), func() any { if alTruthy(alGet(opts, "profile")) { return "t " }; return "nil " }(), "t ", func() any { if alTruthy(alGet(opts, "o2")) { return "t " }; return "nil " }(), func() any { if alTruthy(alGet(opts, "check-contracts")) { return "t " }; return "nil " }(), traceEnc, ")")
}

// Dispatch ELF compilation to the AIR x86-64 or AArch64 compiler entrypoint: the packed entry for default flags, else
// the `*-full-prof` entry with the flag argument list.
// !caps: !exec
func xacRunElfCompile(opts XacOpts, compiler string, binPath string) []any {
	if (alTruthy(xacHasBadCtrlP(alGet(opts, "caps"))) ||
		alTruthy(xacHasBadCtrlP(alGet(opts, "trace")))) {
		return []any{1, "", "unsafe control character in compiler option"}
	} else {
		isA64 := xacA64TargetP(opts)
		useFull := alOr(
			alGet(opts, "profile"),
			func() any {
				return alOr(
					(!(alGet(opts, "caps") == nil)),
					func() any {
						return alOr(
							(!(alGet(opts, "check-contracts") == nil)),
							func() any {
								return alOr((!(alGet(opts, "trace") == nil)), func() any { return alGet(opts, "no-shake") })
							},
						)
					},
				)
			},
		)
		inFlags := xacInputFlags(opts)
		gcszS := alGet(opts, "gc-size")
		tail0 := func() any { if alTruthy(xacPosUintStr(gcszS)) { return []any{"--out-elf", binPath, "--gc-size", gcszS} }; return []any{"--out-elf", binPath} }()
		tail := func() any {
			if alTruthy(alGet(opts, "no-typecheck")) {
				return append(tail0, []any{"--no-typecheck"})
			} else if alTruthy(alGet(opts, "strict-types")) {
				return append(tail0, []any{"--strict-types"})
			} else {
				return tail0
			}
		}()
		cmd := func() any {
			if (alTruthy(alGet(opts, "acr")) && (alGet(opts, "acr-fastpath") == nil)) {
				coop := alGet(opts, "acr-coop")
				o2 := alGet(opts, "o2")
				base := func() any {
					if (alTruthy(isA64) && alTruthy(coop)) {
						return "xa-acr-compile-a64-elf-coop-packed"
					} else if (alTruthy(isA64) && alTruthy(o2)) {
						return "xa-acr-compile-a64-elf-o2-packed"
					} else if alTruthy(isA64) {
						return "xa-acr-compile-a64-elf-packed"
					} else if alTruthy(coop) {
						return "xa-acr-compile-elf-coop-packed"
					} else if alTruthy(o2) {
						return "xa-acr-compile-elf-o2-packed"
					} else {
						return "xa-acr-compile-elf-packed"
					}
				}()
				entry := func() any { if alTruthy(alGet(opts, "acr-rt-qos")) { return xacAcrRtQosEntry(base) }; return base }()
				return append([]any{compiler, "--call", entry}, inFlags, tail)
			} else if alTruthy(useFull) {
				return append(
					[]any{
						compiler,
						"--call",
						func() any { if alTruthy(isA64) { return "xa-compile-air-a64-to-elf-full-prof" }; return "xa-compile-air-m4b-elf-full-prof" }(),
					},
					inFlags,
					[]any{"--args", xacAirFullProfArgs(opts)},
					tail,
				)
			} else if alTruthy(alGet(opts, "o2")) {
				return append(
					[]any{
						compiler,
						"--call",
						func() any { if alTruthy(isA64) { return "xa-compile-air-a64-to-elf-o2" }; return "xa-compile-air-m4b-elf-o2" }(),
					},
					inFlags,
					tail,
				)
			} else {
				return append(
					[]any{
						compiler,
						"--call",
						func() any { if alTruthy(isA64) { return "xa-compile-air-a64-to-elf-packed" }; return "xa-compile-air-m4b-elf-packed" }(),
					},
					inFlags,
					tail,
				)
			}
		}()
		return sysExec(cmd, "")
	}
}

// Invoke ELF compilation, verify the non-empty staged regular output file via lstat, and publish it with known byte size.
// !caps: (!io !fs !exec !try)
func xacBuildElfAs(opts XacOpts, compiler string, binPath string, bname string, t0 int64, emitOk bool) int64 {
	ex := xacRunElfCompile(opts, compiler, binPath)
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	if (!(rc == 0)) {
		return xacEmitBuildFail(opts, out, err, rc, "compiler failed", t0)
	} else {
		st := xacTryLstat(binPath)
		if ((st == nil) || alTruthy(nth(3, st)) || (!((nth(2, st) & 61440) == 32768)) || (nth(0, st) <= 0)) {
			if alTruthy(alGet(opts, "json")) {
				return xacEmitJsonErr("compile", xacPickErrMsg(out, err, "compiler produced no output"), 1, t0)
			} else {
				xacForwardIo(out, err)
				return xacErr("compiler produced no output")
			}
		} else {
			return xacFinishBuildSized(opts, binPath, bname, err, t0, emitOk, nth(0, st))
		}
	}
}

// Compile an Alien source or manifest to an x86-64 ELF64 binary under the `x86-64` backend label.
// !caps: (!io !fs !exec !try)
func xacBuildElf(opts XacOpts, compiler string, binPath string, t0 int64, emitOk bool) int64 {
	return xacBuildElfAs(opts, compiler, binPath, "x86-64", t0, emitOk)
}

// Check whether the requested build options are eligible for the warm AF_UNIX background compile daemon
// (x86-64-linux ELF, without --out-obj/--link-*, XAO, `--gc-size` or profiling).
func xacFastEligibleP(opts XacOpts) bool {
	return ((!(alGet(opts, "fast") == nil)) &&
		(!alTruthy(xacNonX64TargetP(opts))) &&
		(!alTruthy(xacObjModeP(opts))) &&
		(alGet(opts, "emit-air") == nil) &&
		(alGet(opts, "emit-air-l") == nil) &&
		(alGet(opts, "xao-cache") == nil) &&
		(alGet(opts, "gc-size") == nil) &&
		(alGet(opts, "profile") == nil))
}

// Resolve the caller's physical working directory via getcwd(2) under xa-try, returning nil on failure.
// !caps: (!fs-ro !try)
func xacCurrentDir() any {
	r := xaTry(
		func() any {
			return sysGetcwd()
		},
	)
	if (alEq(alAt(r, 0), alSym("ok")) && alTruthy(xacAbsPathP(alAt(r, 1)))) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Absolutize a relative path against the caller's working directory for daemon IPC requests.
func xacCallerPath(cwd any, path string) string {
	if alTruthy(xacAbsPathP(path)) {
		return path
	} else {
		return xacPathJoin(cwd, path)
	}
}

// Attempt a warm AF_UNIX compile-v2 RPC against a fingerprint-verified daemon, returning nil to fall back to cold compile.
// Requests carry the explicit `--no-typecheck` slot (14 elements) and shake unless `--no-shake`, mirroring the cold
// `xa-compile-air-m4b-*` entries.
// !caps: (!fs !exec !try)
func xacTryBuildFast(opts XacOpts, compiler string, binPath string) bool {
	man := alGet(opts, "manifest")
	src := alOr(man, func() any { return alGet(opts, "file") })
	cwd := xacCurrentDir()
	caps := alMapGetOr(opts, "caps", "all")
	trace := alGet(opts, "trace")
	if ((cwd == nil) ||
		alTruthy(xacHasBadCtrlP(src)) ||
		alTruthy(xacHasBadCtrlP(cwd)) ||
		alTruthy(xacHasBadCtrlP(binPath)) ||
		alTruthy(xacHasBadCtrlP(caps)) ||
		alTruthy(xacHasBadCtrlP(trace))) {
		return nil
	} else {
		endpoint := xacDaemonClientEndpoint(opts, compiler)
		if (alHead(endpoint) == nil) {
			return nil
		} else {
			sock := alHead(alTail(endpoint))
			fingerprint := alTail(alTail(endpoint))
			if (!(alTruthy(xacDaemonMatchesP(sock, fingerprint)))) {
				return nil
			} else {
				noTcPart := func() any {
					if alTruthy(alGet(opts, "no-typecheck")) {
						return " t"
					} else if alTruthy(alGet(opts, "strict-types")) {
						return " strict"
					} else {
						return " nil"
					}
				}()
				shk := (alGet(opts, "no-shake") == nil)
				req := bytesConcat(
					[]any{
						"(compile-v2 ",
						xacLispStr(xacCallerPath(cwd, src)),
						" ",
						xacLispStr(xacCallerPath(cwd, binPath)),
						" ",
						xacLispStr(caps),
						" ",
						func() any { if alTruthy(shk) { return "t" }; return "nil" }(),
						" t ",
						func() any { if alTruthy(alGet(opts, "o2")) { return "t" }; return "nil" }(),
						" ",
						func() any { if alTruthy(alGet(opts, "check-contracts")) { return "t" }; return "nil" }(),
						" ",
						func() any { if alTruthy(trace) { return xacLispStr(trace) }; return "nil" }(),
						" ",
						func() any { if alTruthy(man) { return "t" }; return "nil" }(),
						" nil ",
						xacLispStr(fingerprint),
						" ",
						xacLispStr(cwd),
						noTcPart,
						")",
					},
				)
				res := xacUxRpc(sock, req, "30s", "30000")
				return alAnd(
					alHead(res),
					func() any {
						return alAnd(xacStartsWithP(alTail(res), "OK "), func() any { return xacRegularFileP(binPath) })
					},
				)
			}
		}
	}
}

// Locate an external host tool (qemu) in standard system bin dirs or an owner-, mode- and ancestor-verified
// ~/.local/bin (`xac-sh-trust-fns`); the bare name when neither has it.
// !caps: !exec
func xacResolveExtBin(name string) string {
	shCmd := alCat(xacShTrustFns(), "; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; for d in /usr/bin /bin /usr/local/bin; do p=\"$d/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; exit 0; fi; done; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\" && chk_hit \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac")
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
	p := func() any { if (alHead(ex) == 0) { return alHead(alTail(ex)) }; return "" }()
	if (alLen(p) > 0) {
		return p
	} else {
		return name
	}
}

// Execute the built binary's --run/--call entrypoint (or direct standalone execution for --acr without --bin),
// applying optional ALIEN_ACR_WORKERS and qemu-aarch64 emulation, and cleaning up temporary executables afterward.
// !caps: (!io !fs !exec !try)
func xacRunBuilt(opts XacOpts, binPath string, tmpBin bool, usedBackend string, t0 int64) int64 {
	runFn := alGet(opts, "run")
	acrAutoRun := alAnd(
		alGet(opts, "acr"),
		func() any {
			return alAnd(tmpBin, func() any { return (runFn == nil) })
		},
	)
	if ((runFn == nil) && (!alTruthy(acrAutoRun))) {
		if alTruthy(tmpBin) {
			xacSafeUnlink(binPath)
		}
		return 0
	} else {
		needQemu := alAnd(
			alGet(opts, "acr"),
			func() any {
				return alAnd(xacA64TargetP(opts), func() any { return (!alTruthy(xacJitHostA64P())) })
			},
		)
		qbin := func() any { if alTruthy(needQemu) { return xacJitFindQemu() }; return nil }()
		if (alTruthy(needQemu) && (qbin == nil)) {
			if alTruthy(tmpBin) {
				xacSafeUnlink(binPath)
			}
			return xacErrOpts(
				opts,
				"run",
				"--acr --target aarch64-linux execution requires qemu-aarch64 (not found)",
				1,
				t0,
			)
		} else {
			exePath := func() any { if alTruthy(needQemu) { return xacJitAbsComp(binPath) }; return xacExplicitPath(binPath) }()
			baseCmd := func() any { if (runFn == nil) { return []any{exePath} }; return []any{exePath, "--call", runFn} }()
			cmd0 := xacAppendRunFlags(baseCmd, opts)
			cmd1 := func() any { if alTruthy(needQemu) { return alCons(qbin, cmd0) }; return cmd0 }()
			acrW := alGet(opts, "acr-workers")
			cmd := func() any { if (!(acrW == nil)) { return alCons("/bin/sh", alCons("-c", alCons("ALIEN_ACR_WORKERS=\"$1\"; shift; export ALIEN_ACR_WORKERS; exec \"$@\"", alCons("alien-acr", alCons(acrW, cmd1))))) }; return cmd1 }()
			ex := sysExec(cmd, "")
			rc := nth(0, ex)
			out := nth(1, ex)
			err := nth(2, ex)
			nrc := xacNormRc(rc)
			if alTruthy(alGet(opts, "json")) {
				if (rc == 0) {
					print(
						bytesConcat(
							[]any{
								"{\"ok\":true,\"stage\":\"run\",\"bin\":",
								xacJsonStr(func() any { if alTruthy(tmpBin) { return "" }; return binPath }()),
								",\"backend\":",
								xacJsonStr(usedBackend),
								",\"stdout\":",
								xacJsonStr(out),
								",\"stderr\":",
								xacJsonStr(err),
								",\"rc\":0,\"ms\":",
								xacFormatMs((sysTimeNs() - t0)),
								"}",
							},
						),
					)
				} else {
					xacEmitJsonErr("run", xacPickErrMsg(out, err, "program exited with non-zero status"), nrc, t0)
				}
			} else {
				xacForwardIo(out, err)
			}
			if alTruthy(tmpBin) {
				xacSafeUnlink(binPath)
			}
			return nrc
		}
	}
}

// Check whether --acr builds an object: Apple Mach-O, Android ELF64, or an x86-64-linux / aarch64-linux library ELF64.
func xacAcrObjTargetP(opts XacOpts) bool {
	return alOr(
		xacAppleTargetP(opts),
		func() any {
			return alOr(
				xacAndroidTargetP(opts),
				func() any {
					return alAnd(
						xacEffectiveLibP(opts),
						func() any {
							return alOr(alEqual(xacTargetName(opts), "x86-64-linux"), func() any { return xacA64TargetP(opts) })
						},
					)
				},
			)
		},
	)
}

// Object format named in --acr object diagnostics ("a Mach-O" on Apple, "an ELF64" on Android).
func xacAcrObjKind(opts XacOpts) string {
	if alTruthy(xacAppleTargetP(opts)) {
		return "a Mach-O"
	} else {
		return "an ELF64"
	}
}

// Compiler argv for an Apple or Android --acr object: the AArch64 ACR object compiler (Mach-O with the kqueue reactor on
// Apple, ELF64 with the Linux epoll reactor and Bionic pthreads on aarch64-linux-android) or the tc-r15 x86-64 ACR
// object compiler (x86-64-linux-android). iOS targets always build a library, like the stock object path.
func xacAppleAcrObjArgv(opts XacOpts, compiler string, objPath string) XacStrList {
	entry := func() any {
		if (alEqual(xacTargetName(opts), "x86-64-linux-android") ||
			alEqual(xacTargetName(opts), "x86-64-linux")) {
			return "xa-acr-compile-x64-obj-cli"
		} else {
			return "xa-acr-compile-a64-obj-cli"
		}
	}()
	r0 := reverse([]any{compiler, "--call", entry, "--", "--target", xacTargetName(opts), "--out-obj", objPath})
	r1 := xacPushOptFlag(r0, "--lib", xacEffectiveLibP(opts))
	r2 := xacPushOptKv(r1, "--lib-prefix", alGet(opts, "lib-prefix"))
	r2a := xacPushOptKv(r2, "--gc-size", alGet(opts, "gc-size"))
	r2b := xacPushOptKv(r2a, "--emit-header", alGet(opts, "emit-header"))
	r2c := xacPushOptKv(r2b, "--emit-modulemap", alGet(opts, "emit-modulemap"))
	r3 := alCons(func() any { if alTruthy(alGet(opts, "o2")) { return "-O2" }; return "-O1" }(), r2c)
	r4 := xacPushOptKv(r3, "--file", alGet(opts, "file"))
	return reverse(r4)
}

// Build deterministic compiler argv for --out-obj compilation (and --link-* temp object emission).
func xacObjCompileArgv(opts XacOpts, compiler string, objPath string) XacStrList {
	if (alTruthy(alGet(opts, "acr")) && alTruthy(xacAcrObjTargetP(opts))) {
		return xacAppleAcrObjArgv(opts, compiler, objPath)
	} else {
		return xacStockObjCompileArgv(opts, compiler, objPath)
	}
}

// Build the stock-runtime compiler argv for --out-obj compilation.
func xacStockObjCompileArgv(opts XacOpts, compiler string, objPath string) XacStrList {
	r0 := reverse(
		[]any{
			compiler,
			"--call",
			"xa-compile-air-obj-cli",
			"--",
			"--target",
			xacTargetName(opts),
			"--out-obj",
			objPath,
		},
	)
	r1 := xacPushOptFlag(r0, "--lib", xacEffectiveLibP(opts))
	r2 := xacPushOptKv(r1, "--lib-prefix", alGet(opts, "lib-prefix"))
	r3a := xacPushOptKv(r2, "--emit-header", alGet(opts, "emit-header"))
	r3 := xacPushOptKv(r3a, "--emit-modulemap", alGet(opts, "emit-modulemap"))
	r4 := xacPushOptKv(r3, "--minos", alGet(opts, "minos"))
	r5 := xacPushOptKv(r4, "--sdk-version", alGet(opts, "sdk-version"))
	r5a := xacPushOptKv(r5, "--gc-size", alGet(opts, "gc-size"))
	r6 := alCons(func() any { if alTruthy(alGet(opts, "o2")) { return "-O2" }; return "-O1" }(), r5a)
	r7 := xacPushOptKv(r6, "--caps", alGet(opts, "caps"))
	r8 := func() any {
		if alTruthy(alGet(opts, "no-typecheck")) {
			return alCons("--no-typecheck", r7)
		} else if alTruthy(alGet(opts, "strict-types")) {
			return alCons("--strict-types", r7)
		} else {
			return r7
		}
	}()
	r9 := alCons(func() any { if alTruthy(alGet(opts, "no-shake")) { return "--no-shake" }; return "--shake" }(), r8)
	r10 := xacPushOptFlag(r9, "--check-contracts", alGet(opts, "check-contracts"))
	man := alGet(opts, "manifest")
	r11 := func() any { if (!(man == nil)) { return xacPushOptKv(r10, "--aln-manifest", man) }; return xacPushOptKv(r10, "--file", alGet(opts, "file")) }()
	return reverse(r11)
}

// Prefix each item in a reversed list with pfx in original CLI order (e.g. "-L" or "-l").
func xacPrefixLinkArgsLoop(items XacStrList, pfx string, acc XacStrList) XacStrList {
	if (items == nil) {
		return acc
	} else {
		return xacPrefixLinkArgsLoop(alTail(items), pfx, alCons(alCat(pfx, alHead(items)), acc))
	}
}

// Locate a host linking tool (cc or ar) in vetted system/user directories, returning its path or nil.
// !caps: (!fs-ro !exec !try)
func xacFindHostBin(name string) any {
	return xacJitFindQemuOne(name)
}

// Return the Android NDK clang driver name for the selected target and --android-api (e.g. aarch64-linux-android26-clang).
func xacAndroidClangName(opts XacOpts) string {
	arch := func() any { if alEqual(alGet(opts, "target"), "x86-64-linux-android") { return "x86_64" }; return "aarch64" }()
	return alCat(arch, "-linux-android", xacAndroidApi(opts), "-clang")
}

// Probe one NDK root env var for toolchains/llvm/prebuilt/linux-x86_64/bin/<name>, returning a vetted path or nil.
// !caps: (!fs-ro !exec !try)
func xacNdkEnvProbe(var_ string, name string) any {
	root := xacGetenv(var_)
	if ((root == nil) || (alLen(root) == 0) || (!alTruthy(xacAbsPathP(root)))) {
		return nil
	} else {
		p := xacPathJoin(root, alCat("toolchains/llvm/prebuilt/linux-x86_64/bin/", name))
		if (alTruthy(xacRegularFileP(p)) && alTruthy(xacExecutableP(p))) {
			return p
		} else {
			return nil
		}
	}
}

// Locate the Android NDK clang driver via ANDROID_NDK_HOME/ANDROID_NDK_ROOT/ANDROID_NDK or vetted PATH dirs.
// !caps: (!fs-ro !exec !try)
func xacFindAndroidClang(opts XacOpts) any {
	name := xacAndroidClangName(opts)
	p1 := xacNdkEnvProbe("ANDROID_NDK_HOME", name)
	p2 := func() any { if (p1 == nil) { return xacNdkEnvProbe("ANDROID_NDK_ROOT", name) }; return p1 }()
	p3 := func() any { if (p2 == nil) { return xacNdkEnvProbe("ANDROID_NDK", name) }; return p2 }()
	if (p3 == nil) {
		return xacFindHostBin(name)
	} else {
		return p3
	}
}

// Locate a Windows COFF linker (lld-link preferred, then link.exe), returning its path or nil.
// !caps: (!fs-ro !exec !try)
func xacFindWinLinker() any {
	l1 := xacFindHostBin("lld-link")
	if (l1 == nil) {
		return xacFindHostBin("link.exe")
	} else {
		return l1
	}
}

// Return t when an archiver path names llvm-ar (so Apple archives get `--format=darwin` and a symbol table).
func xacLlvmArPathP(p string) bool {
	return (stringFind(p, "llvm-ar", 0) >= 0)
}

// Locate an archiver that writes a Darwin-format symbol table for Apple --link-staticlib: $LLVM_AR (absolute llvm-ar),
// llvm-ar in vetted dirs, else the host BSD ar only on a macOS host; nil when none qualifies (GNU ar cannot index Mach-O).
// !caps: (!fs-ro !exec !try)
func xacFindAppleAr() any {
	ev := xacGetenv("LLVM_AR")
	p1 := func() any {
		if (stringp(ev) &&
			alTruthy(xacAbsPathP(ev)) &&
			alTruthy(xacLlvmArPathP(ev)) &&
			alTruthy(xacRegularFileP(ev)) &&
			alTruthy(xacExecutableP(ev))) {
			return ev
		} else {
			return nil
		}
	}()
	p2 := func() any { if (p1 == nil) { return xacFindHostBin("llvm-ar") }; return p1 }()
	if ((p2 == nil) && alTruthy(xacHostDarwinP())) {
		return xacFindHostBin("ar")
	} else {
		return p2
	}
}

// Return the active link mode label (link-staticlib, link-shared, link-exe) or nil.
func xacLinkMode(opts XacOpts) any {
	if (!(alGet(opts, "link-staticlib") == nil)) {
		return "link-staticlib"
	} else if (!(alGet(opts, "link-shared") == nil)) {
		return "link-shared"
	} else if (!(alGet(opts, "link-exe") == nil)) {
		return "link-exe"
	} else {
		return nil
	}
}

// Shell-quote each argv entry in order for a copy-pasteable diagnostic command line.
func xacArgvQuoteLoop(argv XacStrList, acc XacStrList) XacStrList {
	if (argv == nil) {
		return reverse(acc)
	} else {
		return xacArgvQuoteLoop(alTail(argv), alCons(xacShQuote(alHead(argv)), acc))
	}
}

// Render an argv list as a single shell-quoted command line for diagnostics.
func xacArgvToCmdline(argv XacStrList) string {
	return stringJoin(xacArgvQuoteLoop(argv, nil), " ")
}

// Check that the host or cross linker/archiver required by --link-exe/--link-shared/--link-staticlib exists.
// Android needs the NDK clang driver and Windows needs lld-link/link.exe; missing tools fail with the exact command.
// !caps: (!fs-ro !exec !try)
func xacPreflightLinkTool(opts XacOpts) XacResult[any] {
	mode := xacLinkMode(opts)
	tgt := xacTargetName(opts)
	dest := alOr(
		alGet(opts, "link-exe"),
		func() any {
			return alOr(alGet(opts, "link-shared"), func() any { return alGet(opts, "link-staticlib") })
		},
	)
	if (mode == nil) {
		return alCons(true, nil)
	} else if (alEqual(mode, "link-staticlib") && alTruthy(xacAppleTargetP(opts))) {
		ar := xacFindAppleAr()
		if (ar == nil) {
			return alCons(nil, alCat("--link-staticlib for ", tgt, " requires llvm-ar (Darwin-format archive symbol table; GNU ar cannot index Mach-O):", " set LLVM_AR=/abs/path/llvm-ar or install llvm-ar on PATH; exact command: ", xacArgvToCmdline(xacBuildHostLinkArgv(opts, "llvm-ar", "<staged>/out.o", dest))))
		} else {
			return alCons(true, ar)
		}
	} else if alEqual(mode, "link-staticlib") {
		ar := xacFindHostBin("ar")
		if (ar == nil) {
			return alCons(nil, "--link-staticlib requires host archiver 'ar' (not found on PATH)")
		} else {
			return alCons(true, ar)
		}
	} else if alTruthy(xacAndroidTargetP(opts)) {
		name := xacAndroidClangName(opts)
		cl := xacFindAndroidClang(opts)
		if (cl == nil) {
			return alCons(nil, alCat("--", mode, " for ", tgt, " requires Android NDK clang '", name, "' (not found on PATH or under $ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin);", " exact command: ", xacArgvToCmdline(xacBuildHostLinkArgv(opts, name, "<staged>/out.o", dest))))
		} else {
			return alCons(true, cl)
		}
	} else if alTruthy(xacWindowsTargetP(opts)) {
		ln := xacFindWinLinker()
		if (ln == nil) {
			return alCons(nil, alCat("--", mode, " for ", tgt, " requires lld-link or link.exe (not found on PATH);", " exact command: ", xacArgvToCmdline(xacBuildHostLinkArgv(opts, "lld-link", "<staged>/out.obj", dest))))
		} else {
			return alCons(true, ln)
		}
	} else {
		cc := func() any { if alTruthy(xacAppleTargetP(opts)) { return xacFindAppleCc() }; return xacFindHostBin("cc") }()
		if (cc == nil) {
			return alCons(nil, alCat("--", mode, " requires host C compiler 'cc' (not found on PATH)"))
		} else {
			return alCons(true, cc)
		}
	}
}

// Host C driver for Apple links: $CC when it names a vetted absolute executable or a bare tool name found by
// `xac-find-host-bin` (as `cc` is), else `cc` (Apple clang on macOS; SDKROOT reaches it through the environment).
// local
// !caps: (!fs-ro !exec !try)
func xacFindAppleCc() any {
	ev := xacGetenv("CC")
	hit := func() any {
		if ((ev == nil) || (alLen(ev) == 0) || alTruthy(xacHasBadPathCtrlP(ev))) {
			return nil
		} else if alTruthy(xacAbsPathP(ev)) {
			if alTruthy(xacJitSafeExecP(ev)) {
				return ev
			} else {
				return nil
			}
		} else if (stringFind(ev, "/", 0) >= 0) {
			return nil
		} else {
			return xacFindHostBin(ev)
		}
	}()
	if (hit == nil) {
		return xacFindHostBin("cc")
	} else {
		return hit
	}
}

// Prefix each item in a reversed list with pfx and append sfx in original CLI order (Windows /libpath: and .lib).
func xacWrapLinkArgsLoop(items XacStrList, pfx string, sfx string, acc XacStrList) XacStrList {
	if (items == nil) {
		return acc
	} else {
		return xacWrapLinkArgsLoop(alTail(items), pfx, sfx, alCons(alCat(pfx, alHead(items), sfx), acc))
	}
}

// Build Windows lld-link/link.exe argv for a DLL (/dll /noentry) or console EXE against the staged COFF object.
func xacBuildWinLinkArgv(opts XacOpts, tool string, objPath string, outPath string) XacStrList {
	dirArgs := xacWrapLinkArgsLoop(alMapGetOr(opts, "link-dirs-rev", nil), "/libpath:", "", nil)
	libArgs := xacWrapLinkArgsLoop(alMapGetOr(opts, "link-libs-rev", nil), "", ".lib", nil)
	sysLibs := []any{"kernel32.lib", "ws2_32.lib", "bcrypt.lib"}
	head := func() any { if (!(alGet(opts, "link-shared") == nil)) { return []any{tool, "/nologo", "/dll", "/noentry", alCat("/out:", outPath), objPath} }; return []any{tool, "/nologo", "/subsystem:console", alCat("/out:", outPath), objPath} }()
	return append(
		head,
		dirArgs,
		libArgs,
		sysLibs,
		func() any { if (!(alGet(opts, "link-shared") == nil)) { return nil }; return []any{"libcmt.lib"} }(),
	)
}

// Build linker argv for --link-exe, --link-shared, or --link-staticlib against a staged object file
// (host cc on Linux/Apple, NDK clang on Android, lld-link/link.exe on Windows, ar for static archives).
func xacBuildHostLinkArgv(opts XacOpts, tool string, objPath string, outPath string) XacStrList {
	dirArgs := xacPrefixLinkArgsLoop(alMapGetOr(opts, "link-dirs-rev", nil), "-L", nil)
	libArgs := xacPrefixLinkArgsLoop(alMapGetOr(opts, "link-libs-rev", nil), "-l", nil)
	apple := xacAppleTargetP(opts)
	android := xacAndroidTargetP(opts)
	if ((!(alGet(opts, "link-staticlib") == nil)) && alTruthy(apple) && alTruthy(xacLlvmArPathP(tool))) {
		return []any{tool, "rcsD", "--format=darwin", outPath, objPath}
	} else if (!(alGet(opts, "link-staticlib") == nil)) {
		return []any{tool, "rcs", outPath, objPath}
	} else if alTruthy(xacWindowsTargetP(opts)) {
		return xacBuildWinLinkArgv(opts, tool, objPath, outPath)
	} else if (!(alGet(opts, "link-shared") == nil)) {
		head := func() any {
			if alTruthy(apple) {
				return append([]any{tool, "-dynamiclib"}, xacDarwinLinkArchArgs(opts), []any{objPath})
			} else if alTruthy(android) {
				return []any{tool, "-shared", objPath}
			} else {
				return []any{tool, "-shared", objPath, "-pthread"}
			}
		}()
		return append(
			head,
			dirArgs,
			libArgs,
			func() any { if alTruthy(android) { return []any{"-llog", "-o", outPath} }; return []any{"-o", outPath} }(),
		)
	} else {
		head := func() any {
			if alTruthy(apple) {
				return append([]any{tool}, xacDarwinLinkArchArgs(opts), []any{objPath})
			} else if alTruthy(android) {
				return []any{tool, objPath}
			} else {
				return []any{tool, objPath, "-pthread"}
			}
		}()
		return append(
			head,
			dirArgs,
			libArgs,
			[]any{"-o", outPath},
			func() any { if alTruthy(xacDarwinTargetP(opts)) { return []any{"-lpthread", "-lm"} }; return nil }(),
		)
	}
}

// clang driver flags pinning a macOS link to arm64 and to the object's LC_BUILD_VERSION minos (--minos, else 14.0), so
// ld64 never warns that the object targets a newer macOS than the link; iOS links keep the toolchain defaults.
// local
func xacDarwinLinkArchArgs(opts XacOpts) XacStrList {
	if alTruthy(xacDarwinTargetP(opts)) {
		return []any{"-arch", "arm64", alCat("-mmacosx-version-min=", alMapGetOr(opts, "minos", "14.0"))}
	} else {
		panic("non-exhaustive")
	}
}

// Return the staged object filename matching the target's object format (out.o, out.obj, or out.wasm).
func xacStagedObjName(opts XacOpts) string {
	if alTruthy(xacWindowsTargetP(opts)) {
		return "out.obj"
	} else if alTruthy(xacWasmTargetP(opts)) {
		return "out.wasm"
	} else {
		return "out.o"
	}
}

// Print the exact Android NDK / Windows cross-link command line to stderr before running it (skipped under --json).
// !caps: (!io !fs)
func xacEchoCrossLinkCmd(opts XacOpts, argv XacStrList) any {
	if ((alGet(opts, "json") == nil) &&
		(alGet(opts, "link-staticlib") == nil) &&
		(alTruthy(xacAndroidTargetP(opts)) || alTruthy(xacWindowsTargetP(opts)))) {
		return xacWriteStderr(alCat("xa_cli: link: ", xacArgvToCmdline(argv), "\n"))
	} else {
		return nil
	}
}

// Compile to a staged .o file and either publish --out-obj or invoke host cc/ar for --link-exe/--link-shared/--link-staticlib.
// A native macOS `darwin-tmp-link` build links into a private temporary directory that is removed afterwards.
// !caps: (!io !fs !exec !try)
func xacDoCompileObj(opts XacOpts, compiler string, t0 int64) int64 {
	if alTruthy(alGet(opts, "darwin-tmp-link")) {
		return xacLetOkWith(
			e(xacErrOpts(opts, "compile", e, 1, t0)),
			dir(xacMktempDir("xa_cli_bin"))(),
			func() any {
				rc := xacDoCompileObjAt(alPut(opts, "link-exe", xacPathJoin(dir, "a.out")), compiler, t0)
				xacRmTempDir(dir)
				return rc
			}(),
		)
	} else {
		return xacDoCompileObjAt(opts, compiler, t0)
	}
}

// `xac-do-compile-obj` for a resolved destination: a temporary macOS link runs only under --run or --acr (like the
// Linux temporary ELF), prints no build line, and its executable is unlinked after the run.
// local
// !caps: (!io !fs !exec !try)
func xacDoCompileObjAt(opts XacOpts, compiler string, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "compile", e, 1, t0)),
		linkTool(xacPreflightLinkTool(opts))(),
		func() any {
			outObj := alGet(opts, "out-obj")
			linkExe := alGet(opts, "link-exe")
			linkShared := alGet(opts, "link-shared")
			linkStatic := alGet(opts, "link-staticlib")
			dest := alOr(
				outObj,
				func() any {
					return alOr(linkExe, func() any { return alOr(linkShared, func() any { return linkStatic }) })
				},
			)
			tmpLink := (!(alGet(opts, "darwin-tmp-link") == nil))
			willRun := alAnd(
				(!(linkExe == nil)),
				func() any {
					return alOr(
						(!(alGet(opts, "run") == nil)),
						func() any {
							return alAnd(tmpLink, func() any { return (!(alGet(opts, "acr") == nil)) })
						},
					)
				},
			)
			emitOk := func() any {
				if alTruthy(alGet(opts, "json")) {
					return (!alTruthy(willRun))
				} else if alTruthy(tmpLink) {
					return nil
				} else {
					return true
				}
			}()
			return xacLetOkWith(
				e(xacErrOpts(opts, "compile", e, 1, t0)),
				tmpDir(xacBuildStagingDir(dest))(),
				func() any {
					stagedObj := xacPathJoin(tmpDir, xacStagedObjName(opts))
					cmd := xacObjCompileArgv(opts, compiler, stagedObj)
					ex := sysExec(cmd, "")
					rc := nth(0, ex)
					out := nth(1, ex)
					err := nth(2, ex)
					if (!(rc == 0)) {
						xacRmTempDir(tmpDir)
						return xacEmitBuildFail(opts, out, err, rc, "compiler failed", t0)
					} else if (!alTruthy(xacRegularFileP(stagedObj))) {
						xacRmTempDir(tmpDir)
						if alTruthy(alGet(opts, "json")) {
							return xacEmitJsonErr("compile", xacPickErrMsg(out, err, "compiler produced no object output"), 1, t0)
						} else {
							xacForwardIo(out, err)
							return xacErr("compiler produced no object output")
						}
					} else if (!(outObj == nil)) {
						pubOk := sysRename(stagedObj, outObj)
						xacRmTempDir(tmpDir)
						if (!alTruthy(pubOk)) {
							return xacErrOpts(opts, "compile", alCat("could not publish output: ", outObj), 1, t0)
						} else {
							if alTruthy(emitOk) {
								xacEmitBuildOk(opts, outObj, "obj", err, t0)
							}
							return 0
						}
					} else {
						stagedLink := xacPathJoin(tmpDir, "out_linked")
						lcmd := xacBuildHostLinkArgv(opts, linkTool, stagedObj, stagedLink)
						_echo := xacEchoCrossLinkCmd(opts, lcmd)
						lex := sysExec(lcmd, "")
						lrc := nth(0, lex)
						lout := nth(1, lex)
						lerr := nth(2, lex)
						bname := func() any {
							if (!(linkStatic == nil)) {
								return "link-staticlib"
							} else if (!(linkShared == nil)) {
								return "link-shared"
							} else {
								return "link-exe"
							}
						}()
						xacSafeUnlink(stagedObj)
						if (!(lrc == 0)) {
							xacRmTempDir(tmpDir)
							return xacEmitBuildFail(opts, lout, lerr, lrc, alCat(bname, " failed"), t0)
						} else if (!alTruthy(xacRegularFileP(stagedLink))) {
							xacRmTempDir(tmpDir)
							if alTruthy(alGet(opts, "json")) {
								return xacEmitJsonErr("compile", xacPickErrMsg(lout, lerr, alCat(bname, " produced no output")), 1, t0)
							} else {
								xacForwardIo(lout, lerr)
								return xacErr(alCat(bname, " produced no output"))
							}
						} else if (!(alTruthy(sysRename(stagedLink, dest)))) {
							xacRmTempDir(tmpDir)
							return xacErrOpts(opts, "compile", alCat("could not publish output: ", dest), 1, t0)
						} else {
							xacRmTempDir(tmpDir)
							if alTruthy(emitOk) {
								xacEmitBuildOk(opts, dest, bname, lerr, t0)
							}
							if alTruthy(willRun) {
								return xacRunBuilt(opts, dest, tmpLink, bname, t0)
							} else {
								return 0
							}
						}
					}
				}(),
			)
		}(),
	)
}

// Allocate staging for a build: returns (cons t (vec tmp-dir staged-file)) or (cons nil err).
// local
// !caps: (!fs !exec !try)
func xacAllocBuildStage(opts XacOpts, destination any, xaoDestination any) XacResult[any] {
	if alTruthy(xaoDestination) {
		return alCons(true, []any{nil, nil})
	} else if ((!(destination == nil)) &&
		(alGet(opts, "xao-cache") == nil) &&
		(!alTruthy(xacFastEligibleP(opts)))) {
		stageDir := xacDirname(destination)
		sf := xacAllocStagingFile(stageDir, "")
		if (pairp(sf) && alEq(alHead(sf), alSym("file"))) {
			return alCons(true, []any{nil, alTail(sf)})
		} else {
			dr := xacBuildStagingDir(destination)
			if alTruthy(alHead(dr)) {
				return alCons(true, []any{alTail(dr), nil})
			} else {
				return dr
			}
		}
	} else {
		dr := xacBuildStagingDir(destination)
		if alTruthy(alHead(dr)) {
			return alCons(true, []any{alTail(dr), nil})
		} else {
			return dr
		}
	}
}

// Stage and execute the selected build (object/link, ACR, XAO, AArch64, fast daemon, or cold x86-64) and optionally run it.
// !caps: (!io !fs !net !exec !try)
func xacDoCompileWith(opts XacOpts, compiler string, selfDir string, t0 int64) int64 {
	if alTruthy(xacObjModeP(opts)) {
		return xacDoCompileObj(opts, compiler, t0)
	} else {
		destination := alGet(opts, "bin")
		xaoDestination := alAnd(alGet(opts, "xao-cache"), func() any { return destination })
		return xacLetOkWith(
			e(xacErrOpts(opts, "compile", e, 1, t0)),
			(stage(xacAllocBuildStage(opts, destination, xaoDestination)))(),
			func() any {
				tmpDir := alAt(stage, 0)
				stagedFile := alAt(stage, 1)
				staged := alOr(
					xaoDestination,
					func() any {
						return alOr(stagedFile, func() any { return xacPathJoin(tmpDir, "out_bin") })
					},
				)
				fastStaged := func() any { if alTruthy(tmpDir) { return xacPathJoin(tmpDir, "out_fast") }; return nil }()
				willRun := alOr(
					(!(alGet(opts, "run") == nil)),
					func() any {
						return alAnd(alGet(opts, "acr"), func() any { return (destination == nil) })
					},
				)
				emitOk := func() any {
					if alTruthy(alGet(opts, "json")) {
						return (!alTruthy(willRun))
					} else if (alTruthy(alGet(opts, "acr")) && (destination == nil)) {
						return nil
					} else {
						return true
					}
				}()
				res := func() any {
					if (alTruthy(alGet(opts, "acr")) && (alGet(opts, "acr-fastpath") == nil)) {
						bname := func() any { if alTruthy(xacA64TargetP(opts)) { return "acr-a64" }; return "acr" }()
						return alCons(xacBuildElfAs(opts, compiler, staged, bname, t0, emitOk), bname)
					} else if alTruthy(alGet(opts, "xao-cache")) {
						return alCons(xacBuildXao(opts, compiler, selfDir, staged, t0, emitOk), "xao")
					} else if alTruthy(xacA64TargetP(opts)) {
						return alCons(xacBuildElfAs(opts, compiler, staged, "aarch64", t0, emitOk), "aarch64")
					} else if (alTruthy(xacFastEligibleP(opts)) && alTruthy(xacTryBuildFast(opts, compiler, fastStaged))) {
						return alCons(xacFinishBuild(opts, fastStaged, "daemon", "", t0, emitOk), "daemon")
					} else {
						return alCons(xacBuildElf(opts, compiler, staged, t0, emitOk), "x86-64")
					}
				}()
				brc := alHead(res)
				usedBackend := alTail(res)
				if (brc == -2) {
					xfiles := alGet(opts, "xao-files")
					fbFile := func() any { if pairp(xfiles) { return alHead(xfiles) }; return alGet(opts, "file") }()
					fbOpts := alPut(alDel(alDel(alDel(alDel(opts, "xao-cache"), "auto-xao"), "xao-files"), "xao-nan-fallback"), "file", fbFile)
					if (!(tmpDir == nil)) {
						xacRmTempDir(tmpDir)
					} else if (!(stagedFile == nil)) {
						_ = xaTry(
							func() any {
								return sysUnlink(stagedFile)
							},
						)
						_ = nil
					}
					return xacDoCompileWith(fbOpts, compiler, selfDir, t0)
				} else {
					runPath := alOr(
						destination,
						func() any {
							return func() any { if alEqual(usedBackend, "daemon") { return fastStaged }; return staged }()
						},
					)
					rc := func() any { if (brc == 0) { return xacRunBuilt(opts, runPath, (destination == nil), usedBackend, t0) }; return brc }()
					if (!(tmpDir == nil)) {
						xacRmTempDir(tmpDir)
					} else if ((!(stagedFile == nil)) && (!(brc == 0))) {
						_ = xaTry(
							func() any {
								return sysUnlink(stagedFile)
							},
						)
						_ = nil
					}
					return rc
				}
			}(),
		)
	}
}

// Remove the temporary optimized source file and temp directory produced by alien-opt.
// !caps: (!fs !exec !try)
func xacCleanupOptPair(optPair any) any {
	if (!(optPair == nil)) {
		xacSafeUnlink(alTail(optPair))
		return xacRmTempDir(alHead(optPair))
	} else {
		return nil
	}
}

// Run the proof-carrying E-Graph optimizer (alien-opt) into a private temp file before compilation or extraction.
// !caps: (!io !fs !exec !try)
func xacRunEgraphOpt(opts XacOpts, selfDir string, srcPath string) XacResult[any] {
	return xacLetOk(
		(optBin(xacResolveOptBin(opts, selfDir)))(tmpDir(xacMktempDir("xa_cli_opt"))),
		func() any {
			tmpOpt := xacPathJoin(tmpDir, "opt.aln")
			lawsP := alGet(opts, "opt-laws")
			wantStats := alGet(opts, "opt-stats")
			r0 := reverse([]any{optBin, "--file", srcPath, "--out", tmpOpt})
			r1 := func() any { if (wantStats == nil) { return r0 }; return xacPushOptFlag(r0, "--stats", true) }()
			r2 := func() any { if (lawsP == nil) { return r1 }; return xacPushOptKv(r1, "--laws", lawsP) }()
			cmd := reverse(r2)
			ex := sysExec(cmd, "")
			rc := nth(0, ex)
			out := nth(1, ex)
			err := nth(2, ex)
			if (!(rc == 0)) {
				xacRmTempDir(tmpDir)
				if (alGet(opts, "json") == nil) {
					xacForwardIo(out, err)
				}
				return alCons(nil, func() any { if alTruthy(alGet(opts, "json")) { return xacPickErrMsg(out, err, "alien-opt failed") }; return "alien-opt failed" }())
			} else {
				if (alGet(opts, "json") == nil) {
					if alTruthy(wantStats) {
						xacWriteStdout(out)
					}
					xacWriteStderr(err)
				}
				return alCons(true, alCons(tmpDir, tmpOpt))
			}
		}(),
	)
}

// Invoke alien-lean on a prepared source file with optional --out, --module, and --stats flags.
// !caps: (!io !fs !exec !try)
func xacRunLeanOn(opts XacOpts, selfDir string, srcPath string, origPath string, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "lean", e, 1, t0)),
		(leanBin(xacResolveLeanBin(opts, selfDir)))(),
		func() any {
			outP := alGet(opts, "lean-out")
			modP := alGet(opts, "lean-module")
			statsP := alGet(opts, "stats")
			r0 := reverse([]any{leanBin, "--file", srcPath})
			r1 := func() any { if (outP == nil) { return r0 }; return xacPushOptKv(r0, "--out", outP) }()
			r2 := func() any { if (modP == nil) { return r1 }; return xacPushOptKv(r1, "--module", modP) }()
			r3 := func() any { if (statsP == nil) { return r2 }; return xacPushOptFlag(r2, "--stats", true) }()
			cmd := reverse(r3)
			ex := sysExec(cmd, "")
			rc := nth(0, ex)
			out := nth(1, ex)
			err := nth(2, ex)
			nrc := xacNormRc(rc)
			if alTruthy(alGet(opts, "json")) {
				if (rc == 0) {
					print(
						bytesConcat(
							[]any{
								"{\"ok\":true,\"stage\":\"lean\",\"file\":",
								xacJsonStr(origPath),
								",\"stdout\":",
								xacJsonStr(out),
								",\"stderr\":",
								xacJsonStr(err),
								",\"rc\":0,\"ms\":",
								xacFormatMs((sysTimeNs() - t0)),
								"}",
							},
						),
					)
					return 0
				} else {
					return xacEmitJsonErr("lean", xacPickErrMsg(out, err, "alien-lean failed"), nrc, t0)
				}
			} else {
				xacForwardIo(out, err)
				return nrc
			}
		}(),
	)
}

// Handle --lean mode: bundle imports, expand macros, optionally run alien-opt, and extract to Lean 4.
// !caps: (!io !fs !exec !try)
func xacDoLean(opts XacOpts, selfDir string, t0 int64) int64 {
	fileP := alGet(opts, "file")
	if alTruthy(alGet(opts, "no-typecheck")) {
		return xacErrOpts(
			opts,
			"lean",
			"--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)",
			1,
			t0,
		)
	} else if alTruthy(xacNonX64TargetP(opts)) {
		return xacErrOpts(
			opts,
			"lean",
			alCat("--lean does not support --target ", alGet(opts, "target")),
			1,
			t0,
		)
	} else if (fileP == nil) {
		return xacErrOpts(opts, "lean", "--lean requires --file <path>", 1, t0)
	} else if (!alTruthy(xacRegularFileP(fileP))) {
		return xacErrOpts(opts, "lean", alCat("input file not found: ", fileP), 1, t0)
	} else {
		return xacLetTagged(
			e(xacErrOpts(opts, "lean", e, 1, t0)),
			alSym("bundled"),
			workPath0,
			bpair,
			xacPrepareBundledFile(opts, fileP, selfDir),
			xacLetTagged(
				e(
					func() any {
						xacCleanupBundle(bpair)
						return xacErrOpts(opts, "lean", e, 1, t0)
					}(),
				),
				alSym("expanded"),
				workPath,
				mpair,
				xacMaybeExpandMacros(opts, selfDir, workPath0, bpair),
				func() any {
					if alTruthy(alGet(opts, "opt")) {
						return xacLetOkWith(
							e(
								func() any {
									xacCleanupMac(mpair)
									xacCleanupBundle(bpair)
									return xacErrOpts(opts, "opt", e, 1, t0)
								}(),
							),
							(optPair(xacRunEgraphOpt(opts, selfDir, workPath)))(),
							func() any {
								rc := xacRunLeanOn(opts, selfDir, alTail(optPair), fileP, t0)
								xacCleanupOptPair(optPair)
								xacCleanupMac(mpair)
								xacCleanupBundle(bpair)
								return rc
							}(),
						)
					} else {
						rc := xacRunLeanOn(opts, selfDir, workPath, fileP, t0)
						xacCleanupMac(mpair)
						xacCleanupBundle(bpair)
						return rc
					}
				}(),
			),
		)
	}
}

// Invoke alien-render on a prepared source file to translate Alien into py, js, ts, rust, go, erl, cpp, or compact syntax.
// !caps: (!io !fs !exec !try)
func xacRunRenderOn(opts XacOpts, selfDir string, srcPath string, origPath string, t0 int64) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "render", e, 1, t0)),
		(renderBin(xacResolveRenderBin(opts, selfDir)))(),
		func() any {
			langP := alGet(opts, "render")
			outP := alGet(opts, "lean-out")
			annP := alGet(opts, "annotate")
			statsP := alGet(opts, "stats")
			r0 := reverse([]any{renderBin, "--file", srcPath, "--lang", langP})
			r1 := func() any { if (outP == nil) { return r0 }; return xacPushOptKv(r0, "--out", outP) }()
			r2 := func() any { if (annP == nil) { return r1 }; return xacPushOptFlag(r1, "--annotate", true) }()
			r3 := func() any { if (statsP == nil) { return r2 }; return xacPushOptFlag(r2, "--stats", true) }()
			cmd := reverse(r3)
			ex := sysExec(cmd, "")
			rc := nth(0, ex)
			out := nth(1, ex)
			err := nth(2, ex)
			nrc := xacNormRc(rc)
			if alTruthy(alGet(opts, "json")) {
				if (rc == 0) {
					print(
						bytesConcat(
							[]any{
								"{\"ok\":true,\"stage\":\"render\",\"file\":",
								xacJsonStr(origPath),
								",\"lang\":",
								xacJsonStr(langP),
								",\"stdout\":",
								xacJsonStr(out),
								",\"stderr\":",
								xacJsonStr(err),
								",\"rc\":0,\"ms\":",
								xacFormatMs((sysTimeNs() - t0)),
								"}",
							},
						),
					)
					return 0
				} else {
					return xacEmitJsonErr("render", xacPickErrMsg(out, err, "alien-render failed"), nrc, t0)
				}
			} else {
				xacForwardIo(out, err)
				return nrc
			}
		}(),
	)
}

// Handle --render mode: bundle imports, expand macros, optionally run alien-opt, and render to the target syntax.
// !caps: (!io !fs !exec !try)
func xacDoRender(opts XacOpts, selfDir string, t0 int64) int64 {
	fileP := alGet(opts, "file")
	if alTruthy(xacNonX64TargetP(opts)) {
		return xacErrOpts(
			opts,
			"render",
			alCat("--render does not support --target ", alGet(opts, "target")),
			1,
			t0,
		)
	} else if (fileP == nil) {
		return xacErrOpts(opts, "render", "--render requires --file <path>", 1, t0)
	} else if (!alTruthy(xacRegularFileP(fileP))) {
		return xacErrOpts(opts, "render", alCat("input file not found: ", fileP), 1, t0)
	} else {
		return xacLetTagged(
			e(xacErrOpts(opts, "render", e, 1, t0)),
			alSym("bundled"),
			workPath0,
			bpair,
			xacPrepareBundledFile(opts, fileP, selfDir),
			xacLetTagged(
				e(
					func() any {
						xacCleanupBundle(bpair)
						return xacErrOpts(opts, "render", e, 1, t0)
					}(),
				),
				alSym("expanded"),
				workPath,
				mpair,
				xacMaybeExpandMacros(opts, selfDir, workPath0, bpair),
				func() any {
					if alTruthy(alGet(opts, "opt")) {
						return xacLetOkWith(
							e(
								func() any {
									xacCleanupMac(mpair)
									xacCleanupBundle(bpair)
									return xacErrOpts(opts, "opt", e, 1, t0)
								}(),
							),
							(optPair(xacRunEgraphOpt(opts, selfDir, workPath)))(),
							func() any {
								rc := xacRunRenderOn(opts, selfDir, alTail(optPair), fileP, t0)
								xacCleanupOptPair(optPair)
								xacCleanupMac(mpair)
								xacCleanupBundle(bpair)
								return rc
							}(),
						)
					} else {
						rc := xacRunRenderOn(opts, selfDir, workPath, fileP, t0)
						xacCleanupMac(mpair)
						xacCleanupBundle(bpair)
						return rc
					}
				}(),
			),
		)
	}
}

// Return true if a path is a symlink or not a regular file via sys-lstat (guards --fmt-in-place without forking).
// !caps: (!fs-ro !try)
func xacPathNotRegularP(path any) bool {
	return alOr(
		(path == nil),
		func() any {
			return alOr(
				(alLen(path) == 0),
				func() any {
					return alOr(xacHasBadCtrlP(path), func() any { return (!alTruthy(xacLstatRegularP(path))) })
				},
			)
		},
	)
}

// Tail-recursively replace every occurrence of needle in text with repl.
func xacReplaceAllLoop(text string, needle string, repl string, pos int64, acc XacStrList) string {
	hit := stringFind(text, needle, pos)
	if (hit < 0) {
		return bytesConcat(reverse(alCons(alSub(text, pos, alLen(text)), acc)))
	} else {
		return xacReplaceAllLoop(
			text,
			needle,
			repl,
			alWrap((hit + alLen(needle))),
			alCons(repl, alCons(alSub(text, pos, hit), acc)),
		)
	}
}

// Rewrite temporary snapshot paths back to the user's original filename in formatter diagnostics.
func xacReplaceAll(text string, needle string, repl string) string {
	if ((alLen(needle) == 0) || alEqual(needle, repl)) {
		return text
	} else {
		return xacReplaceAllLoop(text, needle, repl, 0, nil)
	}
}

// Handle --fmt / --fmt-in-place / --fmt-check: validate safety constraints and invoke alien-fmt with requested pass toggles.
// !caps: (!io !fs !exec !try)
func xacDoFmt(opts XacOpts, selfDir string, t0 int64) int64 {
	fileP := alGet(opts, "file")
	origP := xacOrigLabel(opts, "file")
	inPlace := alGet(opts, "fmt-in-place")
	checkOnly := alGet(opts, "fmt-check")
	if (fileP == nil) {
		return xacErrOpts(opts, "fmt", "--fmt requires --file <path>", 1, t0)
	} else if (alTruthy(inPlace) && alTruthy(checkOnly)) {
		return xacErrOpts(opts, "fmt", "--fmt-in-place and --fmt-check are mutually exclusive", 1, t0)
	} else if (alTruthy(inPlace) && (!(alGet(opts, "orig-file") == nil))) {
		return xacErrOpts(
			opts,
			"fmt",
			"--fmt-in-place requires a regular file path (not a pipe/fd stream)",
			1,
			t0,
		)
	} else if (alTruthy(inPlace) && alTruthy(xacPathNotRegularP(fileP))) {
		return xacErrOpts(
			opts,
			"fmt",
			alCat("--fmt-in-place refuses to overwrite symlink or non-regular file: ", origP),
			1,
			t0,
		)
	} else if (!alTruthy(xacRegularFileP(fileP))) {
		return xacErrOpts(opts, "fmt", alCat("input file not found: ", origP), 1, t0)
	} else {
		fres := xacResolveFmtBin(opts, selfDir)
		if (alHead(fres) == nil) {
			return xacErrOpts(opts, "fmt", alTail(fres), 1, t0)
		} else {
			fmtBin := alTail(fres)
			r0 := []any{fmtBin}
			r1 := func() any { if alTruthy(inPlace) { return alCons("-i", r0) }; return r0 }()
			r2 := func() any { if alTruthy(checkOnly) { return alCons("--check", r1) }; return r1 }()
			r3 := func() any { if alTruthy(alGet(opts, "no-letstar")) { return alCons("--no-letstar", r2) }; return r2 }()
			r4 := func() any { if alTruthy(alGet(opts, "no-thread")) { return alCons("--no-thread", r3) }; return r3 }()
			r5 := func() any { if alTruthy(alGet(opts, "no-cond")) { return alCons("--no-cond", r4) }; return r4 }()
			r6 := func() any { if alTruthy(alGet(opts, "no-and")) { return alCons("--no-and", r5) }; return r5 }()
			cmd := reverse(alCons(fileP, alCons("--", r6)))
			ex := sysExec(cmd, "")
			rc := nth(0, ex)
			out := xacReplaceAll(nth(1, ex), fileP, origP)
			err := xacReplaceAll(nth(2, ex), fileP, origP)
			nrc := xacNormRc(rc)
			if alTruthy(alGet(opts, "json")) {
				if (rc == 0) {
					print(
						bytesConcat(
							[]any{
								"{\"ok\":true,\"stage\":\"fmt\",\"file\":",
								xacJsonStr(origP),
								",\"in_place\":",
								func() any { if alTruthy(inPlace) { return "true" }; return "false" }(),
								",\"check\":",
								func() any { if alTruthy(checkOnly) { return "true" }; return "false" }(),
								",\"stdout\":",
								xacJsonStr(out),
								",\"stderr\":",
								xacJsonStr(err),
								",\"rc\":0,\"ms\":",
								xacFormatMs((sysTimeNs() - t0)),
								"}",
							},
						),
					)
					return 0
				} else {
					return xacEmitJsonErr("fmt", xacPickErrMsg(out, err, "alien-fmt failed"), nrc, t0)
				}
			} else {
				xacForwardIo(out, err)
				return nrc
			}
		}
	}
}

// Validate ownership/permissions along --xao-cache ancestors and atomically cache a SHA-256-keyed multi-file bundle; pgdecide/pgsafe stay byte-identical to the linker's self-contained xal-pgsafe-defs-script (Phase 22 runs them without the st prelude; no /usr/bin/getent, e.g. macOS, rejects).
// !caps: (!fs-ro !exec !try)
func xacEnsureBundleCached(xaoDir any, bundleSrc string) XacResult[string] {
	if ((xaoDir == nil) || (alLen(xaoDir) == 0) || alTruthy(xacHasBadPathCtrlP(xaoDir))) {
		return alCons(nil, "invalid --xao-cache path")
	} else {
		shit := xacPathSymlinkHit(xaoDir)
		if (!(shit == nil)) {
			return alCons(nil, alCat("Security error: refusing symlinked --xao-cache path: ", shit))
		} else {
			script := alCat("set -eu; PATH=/usr/bin:/bin; umask 077; ", xacShPortableFns(), "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; ", "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$2; case $directory in /*) ;; *) exit 1;; esac; chk_pfx \"$directory\"; me=$(id -u); ", "pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; ", "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; ", "parent=$directory; while :; do ", "if [ -e \"$parent\" ]; then ", "owner=$(st %u -- \"$parent\"); [ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; ", "mode=$(st %a -- \"$parent\"); ", "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$parent\" \"$mode\"; fi; ", "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; ", "mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; _ua=$(st %u:%a -- \"$directory\"); { [ \"$_ua\" = \"$me:700\" ] || [ \"$_ua\" = \"$me:2700\" ]; }; ", "t=$(mktemp -- \"$directory/.bundle.XXXXXXXX\"); trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; ", "digest=$(sha256_ < \"$t\"); f=$directory/_bundle_${digest%% *}.aln; ", "if [ ! -L \"$f\" ] && [ -f \"$f\" ] && [ \"$(st %u:%a:%h -- \"$f\")\" = \"$me:600:1\" ] && cmp -s -- \"$t\" \"$f\"; then :; ", "else mv_t \"$t\" \"$f\"; fi; printf %s \"$f\"")
			phys := xacRealpathMissing(xaoDir)
			ex := func() any { if stringp(phys) { return sysExec([]any{"/bin/sh", "-c", script, "_", xaoDir, phys}, bundleSrc) }; return []any{1, "", ""} }()
			if (alHead(ex) == 0) {
				return alCons(true, alHead(alTail(ex)))
			} else {
				return alCons(nil, alCat("Cannot prepare source bundle in private XAO cache: ", xaoDir))
			}
		}
	}
}

// Return true iff source text src contains none of the conservative actor/import/socket needles.
func xacAcrNoNeedlesP(src string, needles XacStrList) bool {
	if (needles == nil) {
		return true
	} else if (stringFind(src, alHead(needles), 0) >= 0) {
		return nil
	} else {
		return xacAcrNoNeedlesP(src, alTail(needles))
	}
}

// Conservatively check whether single-file source path is strictly actor-free for stock delegation under --acr.
// The reader folds ASCII case in every symbol (`SPAWN`, `|Import|` and `DefMacro` name the lowercase forms), so the
// lowercase needles are matched against an ASCII-lowercased copy of the source.
// !caps: (!fs-ro !try)
func xacAcrSourceActorFreeP(path string) bool {
	r := xaTry(
		func() any {
			return readFile(path)
		},
	)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		return xacAcrNoNeedlesP(
			stringDowncase(alAt(r, 1)),
			[]any{
				"import",
				"load",
				"include",
				"require",
				"defmacro",
				"spawn",
				"self",
				"send",
				"recv",
				"receive",
				"monitor",
				"!actors",
				"supervisor",
				"link",
				"unlink",
				"trap-exit",
				"exit-actor",
				"epoll",
				"__acr",
				"acr-",
				"acr_",
				"unix-",
				"node-",
				"future",
				"pmap",
				"pfold",
				"par-run",
				"par-let",
				"proc-",
				"sys-exec",
				"read-line",
				"mmap-file",
				"xa-jit",
			},
		)
	}
}

// Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
// local
// !caps: (!io !fs !net !exec !try)
func xacDoCompileFileEx(opts XacOpts, fileP string, compiler string, selfDir string, t0 int64, libOk bool) int64 {
	acrFp := alAnd(
		alGet(opts, "acr"),
		func() any {
			return alAnd(
				(alGet(opts, "acr-coop") == nil),
				func() any {
					return alAnd(
						(alGet(opts, "acr-rt-qos") == nil),
						func() any {
							return alAnd(
								(alGet(opts, "acr-workers") == nil),
								func() any {
									return alAnd(
										(alGet(opts, "no-actor-fastpath") == nil),
										func() any {
											return alAnd(
												(!alTruthy(xacA64TargetP(opts))),
												func() any {
													return alAnd((!alTruthy(xacAppleTargetP(opts))), func() any { return xacAcrSourceActorFreeP(fileP) })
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
	opts0 := func() any { if alTruthy(acrFp) { return alPut(opts, "acr-fastpath", true) }; return opts }()
	effOpts := func() any { if (alTruthy(alGet(opts0, "auto-xao")) && (alGet(opts0, "xao-cache") == nil)) { return alPut(opts0, "xao-cache", xacPathJoin(xacDirname(fileP), ".alien_xao_cache")) }; return opts0 }()
	xaoDir := alGet(effOpts, "xao-cache")
	useXao := ((!(xaoDir == nil)) && (alGet(effOpts, "opt") == nil))
	if alTruthy(useXao) {
		secErr := xacUnsupportedXaoFlagsErr(
			effOpts,
			func() any { if alTruthy(alGet(effOpts, "auto-xao")) { return "--auto-xao" }; return "--xao-cache" }(),
		)
		if (!(secErr == nil)) {
			return xacErrOpts(effOpts, "compile", secErr, 1, t0)
		} else {
			dres := xacResolveEntryDepsEx(effOpts, fileP, libOk)
			if alEq(alHead(dres), alSym("err")) {
				return xacErrOpts(effOpts, "compile", alTail(dres), 1, t0)
			} else if alEq(alHead(dres), alSym("direct")) {
				return xacDoCompileWith(
					alPut(alPut(effOpts, "xao-files", []any{fileP}), "xao-nan-fallback", true),
					compiler,
					selfDir,
					t0,
				)
			} else {
				bsrc := xacConcatPairContentsLoop(alTail(dres), nil)
				return xacLetOkWith(
					e(xacErrOpts(effOpts, "compile", e, 1, t0)),
					(cached(xacEnsureBundleCached(xaoDir, bsrc)))(),
					xacDoCompileWith(
						alPut(alPut(alPut(effOpts, "orig-file", xacOrigLabel(effOpts, "file")), "xao-files", []any{cached}), "xao-nan-fallback", true),
						compiler,
						selfDir,
						t0,
					),
				)
			}
		}
	} else {
		return xacLetTagged(
			e(xacErrOpts(effOpts, "compile", e, 1, t0)),
			alSym("bundled"),
			workPath,
			bpair,
			xacPrepareBundledFileEx(effOpts, fileP, libOk, selfDir, alCons(nil, compiler)),
			func() any {
				optsW := alPut(alPut(effOpts, "orig-file", xacOrigLabel(effOpts, "file")), "file", workPath)
				if alTruthy(alGet(optsW, "opt")) {
					return xacLetTagged(
						e(
							func() any {
								xacCleanupBundle(bpair)
								return xacErrOpts(optsW, "opt", e, 1, t0)
							}(),
						),
						alSym("expanded"),
						macPath,
						mpair,
						xacMacroSourceInput(optsW, alCons(nil, compiler), workPath, bpair, true),
						xacLetOkWith(
							e(
								func() any {
									xacCleanupMac(mpair)
									xacCleanupBundle(bpair)
									return xacErrOpts(optsW, "opt", e, 1, t0)
								}(),
							),
							(optPair(xacRunEgraphOpt(optsW, selfDir, macPath)))(),
							func() any {
								rc := xacDoCompileWith(alPut(optsW, "file", alTail(optPair)), compiler, selfDir, t0)
								xacCleanupOptPair(optPair)
								xacCleanupMac(mpair)
								xacCleanupBundle(bpair)
								return rc
							}(),
						),
					)
				} else {
					mac := xacMacroCompileInput(optsW, alCons(nil, compiler), workPath, bpair)
					mpair := func() any { if alEq(alHead(mac), alSym("expanded")) { return alTail(mac) }; return nil }()
					runOpts := func() any { if alTruthy(mpair) { return alPut(optsW, "file", alTail(mpair)) }; return optsW }()
					rc := xacDoCompileWith(runOpts, compiler, selfDir, t0)
					xacCleanupMac(mpair)
					xacCleanupBundle(bpair)
					return rc
				}
			}(),
		)
	}
}

// Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
// !caps: (!io !fs !net !exec !try)
func xacDoCompileFile(opts XacOpts, fileP string, compiler string, selfDir string, t0 int64) int64 {
	return xacDoCompileFileEx(opts, fileP, compiler, selfDir, t0, nil)
}

// Compare precomputed stat tuples for output and input, falling back to realpath / test -ef only when size/mtime/mode match.
// local
// !caps: (!fs-ro !exec !try)
func xacOutputAliasStsP(output any, outSt any, input any, inSt any) bool {
	if ((output == nil) || (outSt == nil) || (input == nil) || (inSt == nil)) {
		return nil
	} else if ((!(alEqual(nth(0, outSt), nth(0, inSt)))) ||
		(!(alEqual(nth(1, outSt), nth(1, inSt)))) ||
		(!(nth(2, outSt) == nth(2, inSt)))) {
		return nil
	} else {
		ro := xacRealpath(output)
		ri := xacRealpath(input)
		if (alTruthy(ro) && alTruthy(ri) && alEqual(ro, ri)) {
			return true
		} else {
			return (alHead(sysExec([]any{"/bin/sh", "-c", "[ \"$1\" -ef \"$2\" ]", "_", output, input}, "")) == 0)
		}
	}
}

// Check whether output (with precomputed sys-stat tuple out-st) aliases input, falling back to shell test -ef only for distinct canonical paths sharing size/mtime/mode (hard links).
// !caps: (!fs-ro !exec !try)
func xacOutputAliasStP(output any, outSt any, input any) bool {
	if ((output == nil) || (outSt == nil) || (input == nil)) {
		return nil
	} else {
		return xacOutputAliasStsP(output, outSt, input, xacTryStat(input))
	}
}

// Check whether two existing paths refer to the same file without forking in the common non-hardlink case.
// !caps: (!fs-ro !exec !try)
func xacOutputAliasP(output any, input any) bool {
	if ((output == nil) || (input == nil)) {
		return nil
	} else {
		return xacOutputAliasStP(output, xacTryStat(output), input)
	}
}

// Scan every non-comment manifest entry to ensure a build output path does not alias any manifest input file.
// !caps: (!exec !fs-ro !try)
func xacManifestOutputAliasLoop(text string, pos int64, output string, outSt any, manDir any) bool {
	if (pos >= alLen(text)) {
		return nil
	} else {
		nl := stringFind(text, "\n", pos)
		end := func() any { if (nl < 0) { return alLen(text) }; return nl }()
		entry := xacTrim(alSub(text, pos, end))
		if ((alLen(entry) > 0) &&
			(!(alAt(entry, 0) == 35)) &&
			alTruthy(xacOutputAliasStP(
				output,
				outSt,
				func() any { if (alTruthy(manDir) && (!alTruthy(xacAbsPathP(entry))) && (!alTruthy(xacRegularFileP(entry)))) { return xacPathJoin(manDir, entry) }; return entry }(),
			))) {
			return true
		} else {
			return xacManifestOutputAliasLoop(text, alWrap((end + 1)), output, outSt, manDir)
		}
	}
}

// Check whether a proposed build output aliases the compiler, source, manifest, or manifest members, reusing cached stat tuples.
// local
// !caps: (!exec !fs-ro !try)
func xacBuildOutputAliasWithStP(opts XacOpts, output any, compiler string, compSt any, fileSt any) bool {
	if (output == nil) {
		return nil
	} else {
		outSt := xacTryStat(output)
		if (outSt == nil) {
			return nil
		} else {
			manifest := alGet(opts, "manifest")
			fileP := alGet(opts, "file")
			return alOr(
				func() any { if (compSt == nil) { return xacOutputAliasStP(output, outSt, compiler) }; return xacOutputAliasStsP(output, outSt, compiler, compSt) }(),
				func() any {
					return alOr(
						func() any {
							if (fileP == nil) {
								return nil
							} else if (fileSt == nil) {
								return xacOutputAliasStP(output, outSt, fileP)
							} else {
								return xacOutputAliasStsP(output, outSt, fileP, fileSt)
							}
						}(),
						func() any {
							return alOr(
								xacOutputAliasStP(output, outSt, manifest),
								func() any {
									return alAnd(
										manifest,
										func() any {
											return xacManifestOutputAliasLoop(
												readFile(manifest),
												0,
												output,
												outSt,
												func() any { if alTruthy(alGet(opts, "xao-cache")) { return xacDirname(manifest) }; return nil }(),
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
}

// Check whether a proposed build output aliases the compiler binary, source file, manifest, or any manifest member.
// !caps: (!exec !fs-ro !try)
func xacBuildOutputAliasP(opts XacOpts, output any, compiler string) bool {
	return xacBuildOutputAliasWithStP(opts, output, compiler, nil, nil)
}

// Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
// `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
// their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
// `strict` (whole-program build, one flat scope) also rejects private `def-` collisions; XAO builds give every file its
// own scope for private helpers (a private helper may shadow a public name of another file inside its own unit), so only
// two PUBLIC definitions of one name in different files are an error there.
// Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil for other forms.
func xacDupDefName(f any) any {
	if (pairp(f) &&
		pairp(alTail(f)) &&
		symbolp(alHead(f)) &&
		(alEqual(alStr(alHead(f)), "def") ||
			alEqual(alStr(alHead(f)), "defun") ||
			alEqual(alStr(alHead(f)), "def-") ||
			alEqual(alStr(alHead(f)), "defun-local"))) {
		hdr := nth(1, f)
		nm := func() any {
			if symbolp(hdr) {
				return hdr
			} else if (pairp(hdr) && symbolp(alHead(hdr))) {
				return alHead(hdr)
			} else {
				return nil
			}
		}()
		if alTruthy(nm) {
			return alCons(alStr(nm), (alEqual(alStr(alHead(f)), "def") || alEqual(alStr(alHead(f)), "defun")))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Scan one file's top-level forms for cross-file duplicate definitions under strict or public-only rules.
func xacDupScanForms(forms []any, path string, seen XacDupSeenMap, strict bool) any {
	if (forms == nil) {
		return seen
	} else {
		d := xacDupDefName(alHead(forms))
		nm := func() any { if alTruthy(d) { return alHead(d) }; return nil }()
		prev := func() any { if alTruthy(nm) { return alGet(seen, nm) }; return nil }()
		pubPath := func() any { if alTruthy(prev) { return alTail(prev) }; return nil }()
		if (nm == nil) {
			return xacDupScanForms(alTail(forms), path, seen, strict)
		} else if (alTruthy(strict) && alTruthy(prev) && (!(alEqual(alHead(prev), path)))) {
			return alCat("Duplicate definition of ", nm, " (in ", alHead(prev), " and ", path, ")")
		} else if (alTruthy(alTail(d)) && alTruthy(pubPath) && (!(alEqual(pubPath, path)))) {
			return alCat("Duplicate definition of ", nm, " (in ", pubPath, " and ", path, ")")
		} else {
			return xacDupScanForms(
				alTail(forms),
				path,
				alPut(seen, nm, alCons(func() any { if alTruthy(prev) { return alHead(prev) }; return path }(), func() any { if alTruthy(alTail(d)) { return func() any { if alTruthy(pubPath) { return pubPath }; return path }() }; return pubPath }())),
				strict,
			)
		}
	}
}

// Parse and check a list of manifest files for duplicate top-level definitions across files.
// !caps: !fs-ro
func xacDupScanFiles(paths XacStrList, seen XacDupSeenMap, strict bool) any {
	if (paths == nil) {
		return nil
	} else {
		pr := xacParseLisp(readFile(alHead(paths)))
		r := func() any { if alTruthy(alHead(pr)) { return xacDupScanForms(alTail(pr), alHead(paths), seen, strict) }; return seen }()
		if stringp(r) {
			return r
		} else {
			return xacDupScanFiles(alTail(paths), r, strict)
		}
	}
}

// Resolve non-comment regular file paths listed in a manifest for cross-file duplicate checking.
// !caps: (!fs-ro !try)
func xacManifestDupPaths(text string, pos int64, manDir string, acc XacStrList) XacStrList {
	if (pos >= alLen(text)) {
		return reverse(acc)
	} else {
		nl := stringFind(text, "\n", pos)
		end := func() any { if (nl < 0) { return alLen(text) }; return nl }()
		entry := xacTrim(alSub(text, pos, end))
		p := func() any { if ((!alTruthy(xacAbsPathP(entry))) && (!alTruthy(xacRegularFileP(entry)))) { return xacPathJoin(manDir, entry) }; return entry }()
		return xacManifestDupPaths(
			text,
			alWrap((end + 1)),
			manDir,
			func() any { if ((alLen(entry) > 0) && (!(alAt(entry, 0) == 35)) && alTruthy(xacRegularFileP(p))) { return alCons(p, acc) }; return acc }(),
		)
	}
}

// Run cross-file duplicate definition validation over all files referenced by a manifest.
// !caps: (!fs-ro !try)
func xacManifestDupErr(manifest string, strict bool) any {
	return xacDupScanFiles(
		xacManifestDupPaths(readFile(manifest), 0, xacDirname(manifest), nil),
		map[any]any{},
		strict,
	)
}

// Name defined by a top-level `def`/`defun`/`def-`/`defun-local` form (plain or generic `(name tp ...)` header), or nil.
func xacTopDefName(f any) any {
	if (pairp(f) &&
		symbolp(alHead(f)) &&
		pairp(alTail(f)) &&
		alTruthy(xacStrListContainsP([]any{"def", "defun", "def-", "defun-local"}, alStr(alHead(f))))) {
		nm := nth(1, f)
		if symbolp(nm) {
			return alStr(nm)
		} else if (pairp(nm) && symbolp(alHead(nm)) && pairp(alTail(nm))) {
			return alStr(alHead(nm))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when a top-level `(export ...)` form's symbol list names `nm`.
func xacExportNamesP(syms any, nm string) bool {
	if (!pairp(syms)) {
		return nil
	} else if (symbolp(alHead(syms)) && alEqual(alStr(alHead(syms)), nm)) {
		return true
	} else {
		return xacExportNamesP(alTail(syms), nm)
	}
}

// Scan top-level forms into `#(cli-main-public fn-defined exports-seen cli-main-listed)` for `xac-run-shadowed-p`.
func xacRunShadowScan(forms any, fn string, acc []any) []any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		hd := func() any { if (pairp(f) && symbolp(alHead(f))) { return alStr(alHead(f)) }; return "" }()
		nm := xacTopDefName(f)
		return xacRunShadowScan(
			alTail(forms),
			fn,
			func() any {
				if alEqual(hd, "export") {
					return []any{
						alAt(acc, 0),
						alAt(acc, 1),
						true,
						alOr(alAt(acc, 3), func() any { return xacExportNamesP(alTail(f), "xa-cli-main") }),
					}
				} else if (nm == nil) {
					return acc
				} else {
					return []any{
						alOr(
							alAt(acc, 0),
							func() any {
								return (alEqual(nm, "xa-cli-main") && (alEqual(hd, "def") || alEqual(hd, "defun")))
							},
						),
						alOr(alAt(acc, 1), func() any { return alEqual(nm, fn) }),
						alAt(acc, 2),
						alAt(acc, 3),
					}
				}
			}(),
		)
	}
}

// A compiled program whose exported `xa-cli-main` owns argv ignores `--call`, so `--run <fn>` naming another
// top-level function of the entry file would silently run `xa-cli-main` instead (`--jit-aln` calls `fn`).
// !caps: (!fs-ro !try)
func xacRunShadowedP(path string, fn any) bool {
	if ((!stringp(fn)) || alEqual(stringDowncase(fn), "xa-cli-main")) {
		return nil
	} else {
		r := xaTry(
			func() any {
				return readFile(path)
			},
		)
		txt := func() any { if alEq(alAt(r, 0), alSym("ok")) { return alAt(r, 1) }; return "" }()
		if (stringFind(stringDowncase(txt), "xa-cli-main", 0) < 0) {
			return nil
		} else {
			pr := tryParseLisp(txt)
			if (!(alEq(alAt(pr, 0), alSym("ok")))) {
				return nil
			} else {
				acc := xacRunShadowScan(alAt(pr, 1), stringDowncase(fn), []any{nil, nil, nil, nil})
				return alAnd(
					alAt(acc, 0),
					func() any {
						return alAnd(
							alAt(acc, 1),
							func() any {
								return alOr((!(alTruthy(alAt(acc, 2)))), func() any { return alAt(acc, 3) })
							},
						)
					},
				)
			}
		}
	}
}

// Guard a writable output path against empty strings, control chars, symlinks, input aliasing, and directories.
// !caps: (!fs-ro !exec !try)
func xacValidateOutPath(opts XacOpts, flag string, outP any, compiler string) any {
	if (outP == nil) {
		return nil
	} else if ((alLen(outP) == 0) || alTruthy(xacHasBadPathCtrlP(outP))) {
		return alCat("invalid ", flag, " path: ", outP)
	} else {
		shit := xacPathSymlinkHit(outP)
		if (!(shit == nil)) {
			return alCat("Security error: refusing symlinked ", flag, " path: ", shit)
		} else if alTruthy(xacBuildOutputAliasP(opts, outP, compiler)) {
			return alCat(flag, " aliases a compiler input")
		} else if alTruthy(func() any {
			st := xacTryStat(outP)
			return alAnd(st, func() any { return nth(3, st) })
		}()) {
			return alCat(flag, " path is a directory: ", outP)
		} else {
			return nil
		}
	}
}

// Validate all active object/link/header output paths and check for output-to-header aliasing.
// !caps: (!fs-ro !exec !try)
func xacValidateObjOutputs(opts XacOpts, compiler string) any {
	outObj := alGet(opts, "out-obj")
	linkExe := alGet(opts, "link-exe")
	linkShared := alGet(opts, "link-shared")
	linkStatic := alGet(opts, "link-staticlib")
	hdr := alGet(opts, "emit-header")
	primary := alOr(
		outObj,
		func() any {
			return alOr(linkExe, func() any { return alOr(linkShared, func() any { return linkStatic }) })
		},
	)
	e1 := xacValidateOutPath(opts, "--out-obj", outObj, compiler)
	e2 := func() any { if alTruthy(e1) { return e1 }; return xacValidateOutPath(opts, "--link-exe", linkExe, compiler) }()
	e3 := func() any { if alTruthy(e2) { return e2 }; return xacValidateOutPath(opts, "--link-shared", linkShared, compiler) }()
	e4 := func() any { if alTruthy(e3) { return e3 }; return xacValidateOutPath(opts, "--link-staticlib", linkStatic, compiler) }()
	mm := alGet(opts, "emit-modulemap")
	e5 := func() any { if alTruthy(e4) { return e4 }; return xacValidateOutPath(opts, "--emit-header", hdr, compiler) }()
	e6 := func() any { if alTruthy(e5) { return e5 }; return xacValidateOutPath(opts, "--emit-modulemap", mm, compiler) }()
	if (!(e6 == nil)) {
		return e6
	} else if ((!(hdr == nil)) &&
		(!(primary == nil)) &&
		(alEqual(hdr, primary) || alTruthy(xacOutputAliasP(hdr, primary)))) {
		return "--emit-header path aliases the primary build output"
	} else if ((!(mm == nil)) &&
		(!(primary == nil)) &&
		(alEqual(mm, primary) || alTruthy(xacOutputAliasP(mm, primary)))) {
		return "--emit-modulemap path aliases the primary build output"
	} else if ((!(mm == nil)) && (!(hdr == nil)) && (alEqual(mm, hdr) || alTruthy(xacOutputAliasP(mm, hdr)))) {
		return "--emit-modulemap path aliases the --emit-header path"
	} else {
		return nil
	}
}

// Top-level compile mode dispatcher with optional precomputed sys-stat tuple for --file.
// local
// !caps: (!io !fs !net !exec !try)
func xacDoCompileSt(opts XacOpts, selfDir string, t0 int64, cachedFileSt any) int64 {
	fileP := alGet(opts, "file")
	manP := alGet(opts, "manifest")
	fileSt := func() any { if (fileP == nil) { return nil }; return alOr(cachedFileSt, func() any { return xacTryStat(fileP) }) }()
	if (alTruthy(alGet(opts, "sandbox")) || alTruthy(alGet(opts, "safe-jit"))) {
		return xacErrOpts(opts, "cli", "--sandbox and --safe-jit require --jit-aln <path>", 1, t0)
	} else if ((fileP == nil) && (manP == nil)) {
		return xacErrOpts(
			opts,
			"cli",
			"provide --file <path>, --aln-manifest <path>, --jit-aln <path>, --compile-daemon, or --assemble <dir>",
			1,
			t0,
		)
	} else if ((!(fileP == nil)) && (!alTruthy(xacStatRegularP(fileSt)))) {
		return xacErrOpts(opts, "cli", alCat("input file not found: ", fileP), 1, t0)
	} else if ((!(manP == nil)) && (!alTruthy(xacRegularFileP(manP)))) {
		return xacErrOpts(opts, "cli", alCat("manifest file not found: ", manP), 1, t0)
	} else if ((!(fileP == nil)) && alTruthy(xacRunShadowedP(fileP, alGet(opts, "run")))) {
		return xacErrOpts(
			opts,
			"run",
			alCat("--run ", alGet(opts, "run"), " would run xa-cli-main instead: the program exports xa-cli-main, which owns argv", " and ignores --call (pass --run xa-cli-main to run the script entry, or use --jit-aln to call ", alGet(opts, "run"), ")"),
			1,
			t0,
		)
	} else {
		dupErr := func() any { if (manP == nil) { return nil }; return xacManifestDupErr(manP, (alGet(opts, "xao-cache") == nil)) }()
		if stringp(dupErr) {
			return xacErrOpts(opts, "compile", dupErr, 1, t0)
		} else {
			libErr := xacValidateLibDir(opts)
			if (!(libErr == nil)) {
				return xacErrOpts(opts, "cli", libErr, 1, t0)
			} else {
				return xacLetOkWith(
					e(xacErrOpts(opts, "compile", e, 1, t0)),
					(compPair(xacResolveCompilerSt(opts, selfDir)))(),
					func() any {
						compiler := alHead(compPair)
						compSt := alTail(compPair)
						binary := alGet(opts, "bin")
						objErr := xacValidateObjOutputs(opts, alHead(compPair))
						if (!(objErr == nil)) {
							return xacErrOpts(opts, "compile", objErr, 1, t0)
						} else if alTruthy(xacBuildOutputAliasWithStP(opts, binary, compiler, compSt, fileSt)) {
							return xacErrOpts(opts, "compile", "output aliases a compiler input", 1, t0)
						} else if alTruthy(fileP) {
							return xacDoCompileFileEx(opts, fileP, compiler, selfDir, t0, true)
						} else {
							return xacDoCompileWith(opts, compiler, selfDir, t0)
						}
					}(),
				)
			}
		}
	}
}

// Top-level compile mode dispatcher: validate inputs, duplicate definitions, --lib-dir, --run shadowing and output aliasing before building.
// !caps: (!io !fs !net !exec !try)
func xacDoCompile(opts XacOpts, selfDir string, t0 int64) int64 {
	return xacDoCompileSt(opts, selfDir, t0, nil)
}

// The limits are spliced unquoted into the daemon request: digits only, positive, no bignums.
func xacEvalLimitOkP(s any) bool {
	return alAnd(xacPosUintStr(s), func() any { return (alLen(s) <= 18) })
}

// Resolve and authenticate the local endpoint, then require the daemon to run the selected compiler build before
// sending the eval request: a daemon left over from a replaced compiler would otherwise evaluate with the stale build
// (`--fast` builds cold in that case).
// local
// !caps: (!fs-ro !exec !try)
func xacEvalRpc(opts XacOpts, compiler string, req string) XacResult[string] {
	return xacLetOk(
		(endpoint(xacDaemonClientEndpoint(opts, compiler)))(),
		func() any {
			sock := alHead(endpoint)
			idr := xacUxRpc(sock, "(identity)", "7s", "7000")
			if (alHead(idr) == nil) {
				return idr
			} else if alTruthy(xacDaemonIdentityMatchesP(idr, alTail(endpoint))) {
				return xacUxRpc(sock, req, "7s", "7000")
			} else {
				return alCons(nil, "the daemon runs a different compiler build (restart it: --daemon-stop, then --daemon-start)")
			}
		}(),
	)
}

// Handle --eval-fast: validate limits/syntax, check daemon socket trust and compiler identity, and run a sandboxed
// eval RPC over AF_UNIX.
// !caps: (!io !fs !net !exec !try)
func xacDoEvalFast(opts XacOpts, selfDir string, t0 int64) int64 {
	fnName := alGet(opts, "run")
	if (fnName == nil) {
		return xacErrOpts(opts, "eval-fast", "--eval-fast requires --run <fn>", 1, t0)
	} else {
		codeStr := alGet(opts, "eval-fast")
		argsStr := alMapGetOr(opts, "args", "()")
		capsStr := alMapGetOr(opts, "caps", "none")
		maxBytes := alMapGetOr(opts, "max-bytes", "1048576")
		maxSteps := alMapGetOr(opts, "max-steps", "1000000")
		if (alLen(codeStr) > 1048576) {
			return xacErrOpts(opts, "eval-fast", "eval-fast expression exceeds 1048576 byte limit", 1, t0)
		} else if (alLen(argsStr) > 1048576) {
			return xacErrOpts(opts, "eval-fast", "eval-fast --args exceeds 1048576 byte limit", 1, t0)
		} else if (!(alTruthy(xacEvalLimitOkP(maxBytes)) && alTruthy(xacEvalLimitOkP(maxSteps)))) {
			return xacErrOpts(
				opts,
				"eval-fast",
				"--max-bytes and --max-steps must be positive decimal integers (at most 18 digits)",
				1,
				t0,
			)
		} else if (alTruthy(xacHasBadCtrlP(codeStr)) ||
			alTruthy(xacHasBadCtrlP(fnName)) ||
			alTruthy(xacHasBadCtrlP(argsStr)) ||
			alTruthy(xacHasBadCtrlP(capsStr))) {
			return xacErrOpts(opts, "eval-fast", "unsafe control character in eval-fast input", 1, t0)
		} else {
			return xacLetOkWith(
				e(xacErrOpts(opts, "eval-fast", alCat("parse error: ", e), 1, t0)),
				_pchk(xacParseLisp(codeStr))(),
				func() any {
					noTcPart := func() any {
						if alTruthy(alGet(opts, "no-typecheck")) {
							return " t"
						} else if alTruthy(alGet(opts, "strict-types")) {
							return " strict"
						} else {
							return ""
						}
					}()
					req := bytesConcat(
						[]any{
							"(eval ",
							xacLispStr(codeStr),
							" ",
							xacLispStr(fnName),
							" ",
							xacLispStr(argsStr),
							" ",
							xacLispStr(capsStr),
							" ",
							maxBytes,
							" ",
							maxSteps,
							noTcPart,
							")",
						},
					)
					return xacLetOkWith(
						e(
							xacErrOpts(
								opts,
								"eval-fast",
								func() any { if alEqual(e, "daemon not running") { return "eval-fast requires a running daemon (run --daemon-start first)" }; return e }(),
								1,
								t0,
							),
						),
						(compiler(xacResolveCompiler(opts, selfDir)))(rep(xacEvalRpc(opts, compiler, req))),
						func() any {
							if alTruthy(xacStartsWithP(rep, "OK ")) {
								valS := alSub(rep, 3, alLen(rep))
								ms := xacFormatMs((sysTimeNs() - t0))
								if alTruthy(alGet(opts, "json")) {
									print(
										bytesConcat(
											[]any{
												"{\"ok\":true,\"stage\":\"eval-fast\",\"fn\":",
												xacJsonStr(fnName),
												",\"result\":",
												xacJsonStr(valS),
												",\"ms\":",
												ms,
												"}",
											},
										),
									)
								} else {
									print(valS)
								}
								return 0
							} else if alTruthy(xacStartsWithP(rep, "ERR ")) {
								emsg := alSub(rep, 4, alLen(rep))
								if alTruthy(alGet(opts, "json")) {
									return xacEmitJsonErrFn("eval-fast", emsg, fnName, 1, t0)
								} else {
									xacWriteStderr(alCat("xa_cli: error: ", emsg, "\n"))
									return 1
								}
							} else {
								return xacErrOpts(opts, "eval-fast", alCat("unexpected daemon reply: ", rep), 1, t0)
							}
						}(),
					)
				}(),
			)
		}
	}
}

// Locate a trusted Lean 4 executable in PATH or owner-verified ~/.local/~/.elan directories.
// !caps: (!fs-ro !exec !try)
func xacProbeLeanExe() any {
	shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd}, "")
	out := xacTrim(nth(1, ex))
	if ((alLen(out) > 0) && alTruthy(xacExecutableP(out))) {
		return out
	} else {
		return nil
	}
}

// Tail-recursively count occurrences of a single byte value in text using bytes-find-byte.
func xacCountByteLoop(text string, b int64, pos int64, acc int64) int64 {
	hit := bytesFindByte(text, pos, b)
	if (hit < 0) {
		return acc
	} else {
		return xacCountByteLoop(text, b, alWrap((hit + 1)), alWrap((acc + 1)))
	}
}

// Tail-recursively count non-overlapping occurrences of a multi-byte substring.
func xacCountSubstrLoop(text string, needle string, pos int64, nlen int64, acc int64) int64 {
	hit := stringFind(text, needle, pos)
	if (hit < 0) {
		return acc
	} else {
		return xacCountSubstrLoop(text, needle, (hit + nlen), nlen, (acc + 1))
	}
}

// Count occurrences of needle in text, dispatching single-byte needles to the fast byte scanner.
func xacCountSubstr(text any, needle any) int64 {
	if ((text == nil) || (needle == nil) || (alLen(needle) == 0)) {
		return 0
	} else if (alLen(needle) == 1) {
		return xacCountByteLoop(text, alAt(needle, 0), 0, 0)
	} else {
		return xacCountSubstrLoop(text, needle, 0, alLen(needle), 0)
	}
}

// Count lines in a text buffer for verification summary metrics.
func xacCountLines(text any) int64 {
	if ((text == nil) || (alLen(text) == 0)) {
		return 0
	} else {
		nls := xacCountSubstr(text, "\n")
		if (alAt(text, -1) == 10) {
			return nls
		} else {
			return (nls + 1)
		}
	}
}

// Check whether a byte can start a Lean 4 identifier (ASCII letter or underscore).
func xacLeanIdentStartP(c int64) bool {
	return (((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90)) || (c == 95))
}

// Check whether a byte can continue a Lean 4 identifier (alphanumeric, underscore, or prime).
func xacLeanIdentCharP(c int64) bool {
	return (((c >= 97) && (c <= 122)) ||
		((c >= 65) && (c <= 90)) ||
		((c >= 48) && (c <= 57)) ||
		(c == 95) ||
		(c == 39))
}

// Advance past a Lean 4 character literal (including escapes and UTF-8 code points) when scanning Lean source.
func xacLeanSkipChar(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if ((c == 39) || (c == 10) || (c == 13)) {
			return i
		} else if (c == 92) {
			if (alWrap((i + 1)) >= n) {
				return i
			} else {
				e1 := alAt(s, alWrap((i + 1)))
				closePos := func() any {
					if (e1 == 120) {
						return alWrap((i + 4))
					} else if (e1 == 117) {
						return alWrap((i + 6))
					} else if (e1 == 85) {
						return alWrap((i + 10))
					} else {
						return alWrap((i + 2))
					}
				}()
				if ((closePos < n) && (alAt(s, closePos) == 39)) {
					return alWrap((closePos + 1))
				} else {
					return i
				}
			}
		} else {
			w := func() any {
				if (c < 128) {
					return 1
				} else if ((c >= 192) && (c < 224)) {
					return 2
				} else if ((c >= 224) && (c < 240)) {
					return 3
				} else if (c >= 240) {
					return 4
				} else {
					return 1
				}
			}()
			closePos := alWrap((i + w))
			if ((closePos < n) && (alAt(s, closePos) == 39)) {
				return alWrap((closePos + 1))
			} else {
				return i
			}
		}
	}
}

// Identify Lean 4 soundness-bypassing tokens (sorry, admit, sorryAx, axiom, opaque, unsafe, extern, partial, native_decide).
// Extraction leaves unmodelled results to an explicit AValModel, so no `opaque` constant is ever legitimate output.
func xacLeanForbiddenTokP(tok string) bool {
	return (alEqual(tok, "sorry") ||
		alEqual(tok, "admit") ||
		alEqual(tok, "sorryAx") ||
		alEqual(tok, "axiom") ||
		alEqual(tok, "opaque") ||
		alEqual(tok, "unsafe") ||
		alEqual(tok, "implemented_by") ||
		alEqual(tok, "extern") ||
		alEqual(tok, "partial") ||
		alEqual(tok, "native_decide"))
}

// Scan Lean 4 output lines for any case-insensitive 'warning:' diagnostic.
func xacHasLeanWarningLoop(text string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else {
		nl := xacFindNl(text, i, n)
		line := stringDowncase(alSub(text, i, nl))
		nxt := func() any { if (nl < n) { return alWrap((nl + 1)) }; return n }()
		if alTruthy(xacStrContainsP(line, "warning:")) {
			return true
		} else {
			return xacHasLeanWarningLoop(text, nxt, n)
		}
	}
}

// Return true if Lean 4 kernel output contains any warning line.
func xacHasLeanWarningP(text any) bool {
	if (text == nil) {
		return nil
	} else {
		return xacHasLeanWarningLoop(text, 0, alLen(text))
	}
}

// Skip from '--' through the end of the current line in Lean 4 source.
func xacLeanSkipLineComment(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else if (alAt(s, i) == 10) {
		return alWrap((i + 1))
	} else {
		return xacLeanSkipLineComment(s, alWrap((i + 1)), n)
	}
}

// Skip nested Lean 4 '/- ... -/' block comments while tracking nesting depth.
func xacLeanSkipBlockComment(s string, i int64, n int64, depth int64) int64 {
	if ((i >= n) || (depth <= 0)) {
		return i
	} else {
		c := alAt(s, i)
		if ((c == 47) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 45)) {
			return xacLeanSkipBlockComment(s, alWrap((i + 2)), n, alWrap((depth + 1)))
		} else if ((c == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 47)) {
			return xacLeanSkipBlockComment(s, alWrap((i + 2)), n, alWrap((depth - 1)))
		} else {
			return xacLeanSkipBlockComment(s, alWrap((i + 1)), n, depth)
		}
	}
}

// Skip a double-quoted Lean 4 string literal, respecting backslash escapes.
func xacLeanSkipStr(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else {
		c := alAt(s, i)
		if (c == 34) {
			return alWrap((i + 1))
		} else if (c == 92) {
			return xacLeanSkipStr(s, alWrap((i + 2)), n)
		} else {
			return xacLeanSkipStr(s, alWrap((i + 1)), n)
		}
	}
}

// Scan inside an interpolated Lean 4 s!"..." string until closing quote or an embedded '{' expression.
func xacLeanSkipInterpStr(s string, i int64, n int64) struct{ Head bool; Tail int64 } {
	if (i >= n) {
		return alCons(nil, n)
	} else {
		c := alAt(s, i)
		if (c == 34) {
			return alCons(nil, alWrap((i + 1)))
		} else if (c == 92) {
			return xacLeanSkipInterpStr(s, alWrap((i + 2)), n)
		} else if (c == 123) {
			return alCons(true, alWrap((i + 1)))
		} else {
			return xacLeanSkipInterpStr(s, alWrap((i + 1)), n)
		}
	}
}

// Count leading '#' delimiters of a Lean 4 raw string literal r#"..."#.
func xacLeanCountHashes(s string, i int64, n int64, cnt int64) struct{ Head int64; Tail int64 } {
	if ((i < n) && (alAt(s, i) == 35)) {
		return xacLeanCountHashes(s, alWrap((i + 1)), n, alWrap((cnt + 1)))
	} else {
		return alCons(cnt, i)
	}
}

// Check whether the exact closing count of '#' characters immediately follows a raw string quote.
func xacLeanMatchHashesP(s string, i int64, n int64, rem int64) bool {
	if (rem <= 0) {
		return true
	} else if (i >= n) {
		return nil
	} else if (alAt(s, i) == 35) {
		return xacLeanMatchHashesP(s, alWrap((i + 1)), n, alWrap((rem - 1)))
	} else {
		return nil
	}
}

// Advance past a Lean 4 raw string literal matching its opening '#' count.
func xacLeanSkipRawStr(s string, i int64, n int64, hashes int64) int64 {
	if (i >= n) {
		return n
	} else if ((alAt(s, i) == 34) && alTruthy(xacLeanMatchHashesP(s, alWrap((i + 1)), n, hashes))) {
		return alWrap((alWrap((i + 1)) + hashes))
	} else {
		return xacLeanSkipRawStr(s, alWrap((i + 1)), n, hashes)
	}
}

// Scan to the end of a Lean 4 identifier token starting at index i.
func xacLeanScanIdentEnd(s string, i int64, n int64) int64 {
	if ((i < n) && alTruthy(xacLeanIdentCharP(alAt(s, i)))) {
		return xacLeanScanIdentEnd(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Source reader: the compiler's own pure try-parse-lisp (authoritative; same grammar every mode compiles with), adapted
// to the (ok-flag . forms-or-message) convention used here.
// the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
func xacLcFirst(msg any) any {
	if (stringp(msg) && (alLen(msg) > 0)) {
		return alCat(stringDowncase(alSub(msg, 0, 1)), alSub(msg, 1, alLen(msg)))
	} else {
		return msg
	}
}

// Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg) without requiring !try.
func xacParseLisp(src string) XacResult[any] {
	r := tryParseLisp(src)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alCons(true, alAt(r, 1))
	} else {
		return alCons(nil, xacLcFirst(alAt(r, 1)))
	}
}

// Check whether a byte is Alien Lisp whitespace (space, tab, LF, CR).
func xacIsWs(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Check whether a byte terminates an Alien Lisp symbol token (whitespace, parens, comment, quote, comma, backquote).
func xacIsDelim(cc int64) bool {
	return alOr(
		xacIsWs(cc),
		func() any {
			return ((cc == 40) || (cc == 41) || (cc == 59) || (cc == 34) || (cc == 39) || (cc == 44) || (cc == 96))
		},
	)
}

// Skip an Alien ';' line comment up to the next LF byte or end of buffer.
func xacSkipComment(s string, idx int64, n int64) int64 {
	nl := bytesFindByte(s, idx, 10)
	if (nl < 0) {
		return n
	} else {
		return nl
	}
}

// Skip an Alien double-quoted string literal, honoring backslash escapes.
func xacSkipStrBytes(s string, idx int64, n int64) int64 {
	if (idx >= n) {
		return n
	} else {
		cc := alAt(s, idx)
		if (cc == 34) {
			return alWrap((idx + 1))
		} else if ((cc == 92) && (alWrap((idx + 1)) < n)) {
			return xacSkipStrBytes(s, alWrap((idx + 2)), n)
		} else {
			return xacSkipStrBytes(s, alWrap((idx + 1)), n)
		}
	}
}

// Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
func xacAsciiTolower(c int64) int64 {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c + 32))
	} else {
		return c
	}
}

// Test whether index i begins a case-insensitive delimiter-terminated 'defmacro' token.
func xacMatchDefmacroAtP(s string, i int64, n int64) bool {
	return alAnd(
		(alWrap((i + 8)) <= n),
		func() any {
			return alAnd(
				(xacAsciiTolower(alAt(s, i)) == 100),
				func() any {
					return alAnd(
						(xacAsciiTolower(alAt(s, alWrap((i + 1)))) == 101),
						func() any {
							return alAnd(
								(xacAsciiTolower(alAt(s, alWrap((i + 2)))) == 102),
								func() any {
									return alAnd(
										(xacAsciiTolower(alAt(s, alWrap((i + 3)))) == 109),
										func() any {
											return alAnd(
												(xacAsciiTolower(alAt(s, alWrap((i + 4)))) == 97),
												func() any {
													return alAnd(
														(xacAsciiTolower(alAt(s, alWrap((i + 5)))) == 99),
														func() any {
															return alAnd(
																(xacAsciiTolower(alAt(s, alWrap((i + 6)))) == 114),
																func() any {
																	return alAnd(
																		(xacAsciiTolower(alAt(s, alWrap((i + 7)))) == 111),
																		func() any {
																			return alOr((alWrap((i + 8)) == n), func() any { return xacIsDelim(alAt(s, alWrap((i + 8)))) })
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

// Decode a backslash escape character inside a '|...|' escaped Alien symbol.
func xacBarUnescChar(c int64) int64 {
	if (c == 110) {
		return 10
	} else if (c == 116) {
		return 9
	} else if (c == 114) {
		return 13
	} else if (c == 34) {
		return 34
	} else if (c == 92) {
		return 92
	} else {
		return c
	}
}

// Return the expected lowercase ASCII byte at position pos of the keyword 'defmacro'.
func xacDefmacroByte(pos int64) int64 {
	if (pos == 0) {
		return 100
	} else if (pos == 1) {
		return 101
	} else if (pos == 2) {
		return 102
	} else if (pos == 3) {
		return 109
	} else if (pos == 4) {
		return 97
	} else if (pos == 5) {
		return 99
	} else if (pos == 6) {
		return 114
	} else if (pos == 7) {
		return 111
	} else {
		return -1
	}
}

// Scan a '|...|' escaped symbol to check whether its unescaped spelling is 'defmacro'.
func xacScanBarDefmacro(s string, idx int64, n int64, pos int64, ok bool) struct{ Head bool; Tail int64 } {
	if (idx >= n) {
		return alCons(nil, n)
	} else {
		cc := alAt(s, idx)
		if (cc == 124) {
			return alCons(alAnd(ok, func() any { return (pos == 8) }), alWrap((idx + 1)))
		} else if (cc == 92) {
			if (alWrap((idx + 1)) >= n) {
				return alCons(nil, n)
			} else {
				uc := xacBarUnescChar(alAt(s, alWrap((idx + 1))))
				nok := alAnd(ok, func() any { return ((pos < 8) && (xacAsciiTolower(uc) == xacDefmacroByte(pos))) })
				return xacScanBarDefmacro(s, alWrap((idx + 2)), n, alWrap((pos + 1)), nok)
			}
		} else {
			nok := alAnd(ok, func() any { return ((pos < 8) && (xacAsciiTolower(cc) == xacDefmacroByte(pos))) })
			return xacScanBarDefmacro(s, alWrap((idx + 1)), n, alWrap((pos + 1)), nok)
		}
	}
}

// Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro token.
func xacMayHaveDefmacroLoop(s string, i int64, n int64, prevDelim bool) bool {
	if (i >= n) {
		return nil
	} else {
		cc := alAt(s, i)
		if (cc == 59) {
			return xacMayHaveDefmacroLoop(s, xacSkipComment(s, alWrap((i + 1)), n), n, true)
		} else if (cc == 34) {
			return xacMayHaveDefmacroLoop(s, xacSkipStrBytes(s, alWrap((i + 1)), n), n, true)
		} else if (alTruthy(prevDelim) && (cc == 124)) {
			res := xacScanBarDefmacro(s, alWrap((i + 1)), n, 0, true)
			if alTruthy(alHead(res)) {
				return true
			} else {
				return xacMayHaveDefmacroLoop(s, alTail(res), n, true)
			}
		} else if alTruthy(xacIsDelim(cc)) {
			return xacMayHaveDefmacroLoop(s, alWrap((i + 1)), n, true)
		} else if (alTruthy(prevDelim) && alTruthy(xacMatchDefmacroAtP(s, i, n))) {
			return true
		} else {
			return xacMayHaveDefmacroLoop(s, alWrap((i + 1)), n, nil)
		}
	}
}

// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
func xacSkipShebang(s string, n int64) int64 {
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

// Conservative fast check determining whether a source file may contain a defmacro form needing expansion.
func xacMayHaveDefmacroP(s any) bool {
	if (s == nil) {
		return nil
	} else {
		n := alLen(s)
		return xacMayHaveDefmacroLoop(s, xacSkipShebang(s, n), n, true)
	}
}

// Check the CLI and environment bypasses before looking at the cache filesystem.
// local
// !caps: (!fs-ro !exec !try)
func xacMacroCacheEnabledP(opts XacOpts) bool {
	return ((!(alTruthy(alGet(opts, "no-macro-cache")))) &&
		(!(alEqual(xacGetenv("ALIEN_NO_MACRO_CACHE"), "1"))) &&
		(!(alEqual(xacGetenv("ALIEN_NO_DERIVED_CACHE"), "1"))) &&
		(!(alEqual(xacGetenv("ALIEN_SCRIPT_NO_CACHE"), "1"))))
}

// Treat an empty override as unset so cache directory precedence is unambiguous.
// local
// !caps: (!fs-ro !exec !try)
func xacMacroCacheEnv(name string) any {
	value := xacGetenv(name)
	if (alTruthy(value) && (alLen(value) > 0)) {
		return value
	} else {
		return nil
	}
}

// Select an absolute cache path and whether its managed immediate parent may be created.
// local
// !caps: (!fs-ro !exec !try)
func xacMacroCacheRoot() any {
	direct := xacMacroCacheEnv("ALIEN_MACRO_CACHE")
	if alTruthy(direct) {
		if alTruthy(xacAbsPathP(direct)) {
			return alCons(direct, nil)
		} else {
			return nil
		}
	} else {
		derived := xacMacroCacheEnv("ALIEN_DERIVED_CACHE")
		if alTruthy(derived) {
			if alTruthy(xacAbsPathP(derived)) {
				return alCons(xacPathJoin(derived, "macros"), true)
			} else {
				return nil
			}
		} else {
			xdg := xacMacroCacheEnv("XDG_CACHE_HOME")
			if alTruthy(xacAbsPathP(xdg)) {
				return alCons(xacPathJoin(xdg, "alien-macros"), nil)
			} else {
				home := xacMacroCacheEnv("HOME")
				if alTruthy(xacAbsPathP(home)) {
					return alCons(xacPathJoin(home, ".cache/alien-macros"), true)
				} else {
					return nil
				}
			}
		}
	}
}

// Linux only exposes mode through sys-lstat. Without DAC bypass, successful search of
// a mode-0700 directory proves ownership (POSIX ACL masks also exclude group/named users).
// local
// !caps: (!fs-ro !try)
func xacMacroCacheDacP() bool {
	r := xaTry(
		func() any {
			return readFile("/proc/self/status")
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		s := alAt(r, 1)
		i := stringFind(s, "\nCapEff:\t", 0)
		end := func() any { if (i < 0) { return -1 }; return bytesFindByte(s, alWrap((i + 9)), 10) }()
		return alAnd(
			(end == alWrap((i + 25))),
			func() any {
				return alAnd(
					(i >= 0),
					func() any {
						return func() any {
							c := alAt(s, alWrap((end - 1)))
							return ((c == 48) || (c == 49) || (c == 56) || (c == 57))
						}()
					},
				)
			},
		)
	} else {
		panic("non-exhaustive")
	}
}

// Verify every directory component, returning the first missing path if safe to create.
// A standard sticky temp directory must be followed by a private, searchable directory.
// local
// !caps: (!fs-ro !try)
func xacMacroDirState(parent string, segs XacStrList, sticky bool) any {
	dir := xacPathJoin(parent, alHead(segs))
	st := xacTryLstat(dir)
	if (st == nil) {
		return dir
	} else {
		mode := nth(2, st)
		if (!(alTruthy(nth(3, st)))) {
			return alSym("unsafe")
		} else if ((alTruthy(sticky) || (alTail(segs) == nil)) &&
			(!(((mode & 4095) == 448) && alTruthy(xacTryLstat(alCat(dir, "/.")))))) {
			return alSym("unsafe")
		} else if (alTail(segs) == nil) {
			return alSym("ready")
		} else if ((mode & 18) == 0) {
			return xacMacroDirState(dir, alTail(segs), nil)
		} else if ((alEqual(dir, "/tmp") || alEqual(dir, "/var/tmp") || alEqual(dir, "/dev/shm")) &&
			(!((mode & 512) == 0)) &&
			alTruthy(xacProtectedSymlinksP())) {
			return xacMacroDirState(dir, alTail(segs), true)
		} else {
			return alSym("unsafe")
		}
	}
}

// Create one component at a time; never chmod or mark an existing user directory.
// local
// !caps: !exec
func xacMacroCreateDir(dir string, leaf bool) any {
	return sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin:/usr/local/bin; unset -f mkdir chmod printf 2>/dev/null; umask 077; if mkdir -- \"$1\"; then chmod -- 00700 \"$1\" 2>/dev/null || chmod -- 0700 \"$1\" || exit; if [ \"$2\" = yes ]; then printf '%s\\n' 'Alien macro cache' > \"$1/.alien-cache-marker\"; fi; fi",
			"_",
			dir,
			func() any { if alTruthy(leaf) { return "yes" }; return "no" }(),
		},
		"",
	)
}

// Only create the leaf and, for a managed path, its immediate parent. Recheck after each creation.
// local
// !caps: (!fs-ro !exec !try)
func xacMacroEnsureDir(dir string, segs XacStrList, makeParent bool) any {
	state := xacMacroDirState("/", segs, nil)
	if alEq(state, alSym("ready")) {
		return dir
	} else if alEqual(state, dir) {
		xaTry(
			func() any {
				return xacMacroCreateDir(dir, true)
			},
		)
		if alEq(xacMacroDirState("/", segs, nil), alSym("ready")) {
			return dir
		} else {
			return nil
		}
	} else if (alTruthy(makeParent) && alEqual(state, xacPathParent(dir))) {
		xaTry(
			func() any {
				return xacMacroCreateDir(state, nil)
			},
		)
		return xacMacroEnsureDir(dir, segs, nil)
	} else {
		return nil
	}
}

// Return a private, searchable cache directory or nil. Unsafe and unsupported hosts miss silently.
// local
// !caps: (!fs-ro !exec !try)
func xacMacroCacheDir(opts XacOpts) any {
	if (!alTruthy(xacMacroCacheEnabledP(opts))) {
		return nil
	} else {
		root := xacMacroCacheRoot()
		abs := func() any { if alTruthy(root) { return alHead(root) }; return nil }()
		segs := func() any { if alTruthy(abs) { return xacSplitPathSegs(abs) }; return nil }()
		if (alTruthy(segs) &&
			(!alTruthy(xacHasBadPathCtrlP(abs))) &&
			(!alTruthy(xacHasDotSegP(segs))) &&
			alTruthy(xacMacroCacheDacP())) {
			return xacMacroEnsureDir(alCat("/", stringJoin(segs, "/")), segs, alTail(root))
		} else {
			return nil
		}
	}
}

// Encode a raw SHA-256 digest as 64 lowercase hexadecimal bytes for filenames and sidecars.
// local
func xacMacroHexLoop(raw string, i int64, acc XacStrList) string {
	if (i == 32) {
		return bytesConcat(reverse(acc))
	} else {
		b := alAt(raw, i)
		return xacMacroHexLoop(
			raw,
			alWrap((i + 1)),
			alCons(xacHexNibble((b & 15)), alCons(xacHexNibble(alShr(b, 4)), acc)),
		)
	}
}

// Format the SHA-256 of source bytes without delegating to a subprocess.
// local
func xacMacroDigest(src string) string {
	return xacMacroHexLoop(sha256(src), 0, nil)
}

// Test whether `s` is exactly 64 lowercase hexadecimal digits (`0-9a-f`).
// local
func xacMacroHex64Loop(s string, i int64) bool {
	if (i == 64) {
		return true
	} else {
		c := alAt(s, i)
		if (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102))) {
			return xacMacroHex64Loop(s, alWrap((i + 1)))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Stat metadata for large (>256 KiB) compiler binaries capturing device, inode, size, mtime/ctime (ns on Linux), and mode.
// local
// !caps: (!fs-ro !exec !try)
func xacMacroCompilerStatFp(path string) any {
	ex := func() any { if alTruthy(xacHostIsMacosP()) { return sysExec([]any{"/usr/bin/stat", "-L", "-f", "%d:%i:%z:%m:%c:%Xp", "--", path}, "") }; return sysExec([]any{"/usr/bin/stat", "-Lc", "%d:%i:%s:%y:%z:%f", "--", path}, "") }()
	fp := xacTrim(nth(1, ex))
	if ((alHead(ex) == 0) && (alLen(fp) > 0)) {
		return fp
	} else {
		return nil
	}
}

// Read a verified private 64-hex cached compiler SHA-256 sidecar, or nil on miss/corruption.
// local
// !caps: (!fs-ro !try)
func xacMacroReadCompSha(cf string) any {
	st := xacTryLstat(cf)
	if (alTruthy(st) && (nth(2, st) == 33152) && (alHead(st) == 64)) {
		r := xaTry(
			func() any {
				return readFile(cf)
			},
		)
		if (alEq(alAt(r, 0), alSym("ok")) &&
			stringp(alAt(r, 1)) &&
			(alLen(alAt(r, 1)) == 64) &&
			alTruthy(xacMacroHex64Loop(alAt(r, 1), 0))) {
			return alAt(r, 1)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Collect `comp_<64hex>.sha256` sidecar filenames in the macro cache dir for bounded pruning.
// local
func xacMacroCompFiles(names XacStrList, acc XacStrList) XacStrList {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		ok := alAnd(
			(alLen(name) == 76),
			func() any {
				return alAnd(
					xacStartsWithP(name, "comp_"),
					func() any {
						return alAnd(
							xacStrEndsWithP(name, ".sha256"),
							func() any {
								return xacMacroHex64Loop(alSub(name, 5, 69), 0)
							},
						)
					},
				)
			},
		)
		return xacMacroCompFiles(
			alTail(names),
			func() any { if alTruthy(ok) { return alCons(name, acc) }; return acc }(),
		)
	}
}

// Unlink excess `comp_*.sha256` sidecars beyond the small per-directory cap, never removing `keep`.
// local
// !caps: !fs
func xacMacroPruneCompLoop(dir string, files XacStrList, keep string, excess int64) any {
	if ((files == nil) || (excess <= 0)) {
		return nil
	} else {
		p := xacPathJoin(dir, alHead(files))
		rm := func() any {
			if alEqual(p, keep) {
				return 0
			} else if alTruthy(sysUnlink(p)) {
				return 1
			} else {
				return 0
			}
		}()
		return xacMacroPruneCompLoop(dir, alTail(files), keep, alWrap((excess - rm)))
	}
}

// Atomically publish a cached compiler SHA-256 sidecar (mode 0600) and cap total `comp_*.sha256` files at 16.
// local
// !caps: (!fs !try)
func xacMacroPublishCompSha(dir string, cf string, digest string) any {
	id := xacReadProcUuid()
	if alTruthy(id) {
		tmp := xacPathJoin(dir, alCat(".tmp.", id, ".sha256"))
		_ = xaTry(
			func() any {
				if (alTruthy(bytesWriteFile(digest, tmp, 384)) && alTruthy(sysRename(tmp, cf))) {
					cfs := xacMacroCompFiles(sysReaddir(dir), nil)
					n := alLen(cfs)
					if (n > 16) {
						return xacMacroPruneCompLoop(dir, cfs, cf, alWrap((n - 16)))
					} else {
						return nil
					}
				} else {
					return nil
				}
			},
		)
		sysUnlink(tmp)
		return nil
	} else {
		return nil
	}
}

// Hash small compilers/wrappers (<=256 KiB) directly in-process with zero forks; cache full SHA-256 of larger
// binaries (<=64 MiB) in a private `comp_*.sha256` sidecar keyed by `(path, dev:ino:size:mtime_ns:ctime_ns:mode)`.
// local
// !caps: (!fs !exec !try)
func xacMacroCompilerDigest(dir string, path string, size int64) any {
	r := xaTry(
		func() any {
			if (size <= 262144) {
				body := readFile(path)
				if (alLen(body) == size) {
					return xacMacroDigest(body)
				} else {
					return nil
				}
			} else {
				sfp := xacMacroCompilerStatFp(path)
				if (sfp == nil) {
					return nil
				} else if (size > 67108864) {
					return alCat("stat:", sfp)
				} else {
					cf := xacPathJoin(
						dir,
						alCat("comp_", xacMacroDigest(alCat("comp-sha-v1\n", path, "\n", sfp)), ".sha256"),
					)
					hit := xacMacroReadCompSha(cf)
					if stringp(hit) {
						return hit
					} else {
						body := readFile(path)
						if ((alLen(body) == size) && alEqual(sfp, xacMacroCompilerStatFp(path))) {
							h := xacMacroDigest(body)
							xacMacroPublishCompSha(dir, cf, h)
							return h
						} else {
							return nil
						}
					}
				}
			}
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Bind both tiers to the resolved compiler's stat tuple and full content fingerprint. Failed probes bypass caching.
// local
// !caps: (!fs !exec !try)
func xacMacroContext(opts XacOpts, compiler string) any {
	dir := xacMacroCacheDir(opts)
	path := func() any { if alTruthy(dir) { return xacRealpath(compiler) }; return nil }()
	st := func() any { if alTruthy(path) { return xacTryStat(path) }; return nil }()
	digest := func() any { if alTruthy(xacStatRegularP(st)) { return xacMacroCompilerDigest(dir, path, alHead(st)) }; return nil }()
	if (alTruthy(digest) && alEqual(st, xacTryStat(path))) {
		return alCons(dir, formatSexp([]any{path, st, digest}))
	} else {
		return nil
	}
}

// Invalidate pre-fix cache entries while keeping whole-program and private-module namespaces distinct.
// local
func xacMacroKey(ctx any, kind string, src string) string {
	return xacMacroDigest(alCat(func() any { if alEqual(kind, "prog") { return "alien-macro-cache-v4\n" }; return "alien-macro-cache-v5\n" }(), kind, "\n", alTail(ctx), "\n", src))
}

// Give an entry's payload and sidecar the same basename.
// local
func xacMacroEntry(ctx any, kind string, key string) string {
	return xacPathJoin(alHead(ctx), alCat(kind, "_", key))
}

// Verify a private regular payload and its exact digest; return bytes, never an unchecked path.
// local
// !caps: (!fs-ro !try)
func xacMacroRead(entry string) any {
	src := alCat(entry, ".aln")
	sum := alCat(entry, ".sha256")
	ss := xacTryLstat(sum)
	ps := func() any { if (alTruthy(ss) && (nth(2, ss) == 33152) && (alHead(ss) == 64)) { return xacTryLstat(src) }; return nil }()
	if (alTruthy(ps) && (nth(2, ps) == 33152) && (alHead(ps) <= 33554432)) {
		r := xaTry(
			func() any {
				body := readFile(src)
				if alEqual(readFile(sum), xacMacroDigest(body)) {
					return body
				} else {
					return nil
				}
			},
		)
		if alEq(alAt(r, 0), alSym("ok")) {
			return alAt(r, 1)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Identify only entries in this cache's namespace for best-effort bounded pruning.
// local
func xacMacroPruneStems(names XacStrList, acc XacStrList) XacStrList {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		n := alLen(name)
		suffix := func() any {
			if alTruthy(xacStrEndsWithP(name, ".aln")) {
				return 4
			} else if alTruthy(xacStrEndsWithP(name, ".sha256")) {
				return 7
			} else {
				return 0
			}
		}()
		stem := alSub(name, 0, alWrap((n - suffix)))
		valid := alAnd(
			(suffix > 0),
			func() any {
				return alAnd(
					alOr(
						alAnd((alLen(stem) == 68), func() any { return xacStartsWithP(stem, "mod_") }),
						func() any {
							return alAnd(
								(alLen(stem) == 69),
								func() any {
									return alOr(xacStartsWithP(stem, "skip_"), func() any { return xacStartsWithP(stem, "prog_") })
								},
							)
						},
					),
					func() any {
						return xacUuidCharsP(stem, alWrap((alLen(stem) - 64)), alLen(stem))
					},
				)
			},
		)
		return xacMacroPruneStems(
			alTail(names),
			func() any { if alTruthy(valid) { return alCons(stem, acc) }; return acc }(),
		)
	}
}

// Remove cache pairs when the number of artifact files exceeds twice the entry budget.
// local
// !caps: !fs
func xacMacroPruneLoop(dir string, stems XacStrList, keep string, excess int64) any {
	if ((stems == nil) || (excess <= 0)) {
		return nil
	} else {
		entry := xacPathJoin(dir, alHead(stems))
		removed := func() any { if alEqual(entry, keep) { return 0 }; return alWrap((func() any { if alTruthy(sysUnlink(alCat(entry, ".aln"))) { return 1 }; return 0 }() + func() any { if alTruthy(sysUnlink(alCat(entry, ".sha256"))) { return 1 }; return 0 }())) }()
		return xacMacroPruneLoop(dir, alTail(stems), keep, alWrap((excess - removed)))
	}
}

// Reap only regular staging files in our namespace that predate this publication by at least a day.
// local
// !caps: (!fs !try)
func xacMacroPruneTemps(dir string, names XacStrList, cutoff int64) any {
	if (names == nil) {
		return nil
	} else {
		name := alHead(names)
		n := alLen(name)
		end := func() any {
			if alTruthy(xacStrEndsWithP(name, ".aln")) {
				return alWrap((n - 4))
			} else if alTruthy(xacStrEndsWithP(name, ".sha256")) {
				return alWrap((n - 7))
			} else {
				return 0
			}
		}()
		if ((end >= 41) &&
			(end <= 69) &&
			alTruthy(xacStartsWithP(name, ".tmp.")) &&
			alTruthy(xacUuidCharsP(name, 5, end))) {
			path := xacPathJoin(dir, name)
			st := xacTryLstat(path)
			if (alTruthy(xacStatRegularP(st)) && (nth(1, st) < cutoff)) {
				sysUnlink(path)
			}
		}
		return xacMacroPruneTemps(dir, alTail(names), cutoff)
	}
}

// Publish checked pairs atomically. A corrupt pair is replaced, not unlinked by racing readers.
// local
// !caps: (!fs !try)
func xacMacroPublish(ctx any, entry string, body string) any {
	id := func() any { if (alLen(body) <= 33554432) { return xacReadProcUuid() }; return nil }()
	if alTruthy(id) {
		dir := alHead(ctx)
		tmp := xacPathJoin(dir, alCat(".tmp.", id))
		s := alCat(tmp, ".sha256")
		p := alCat(tmp, ".aln")
		_ = xaTry(
			func() any {
				if (alTruthy(bytesWriteFile(xacMacroDigest(body), s, 384)) &&
					alTruthy(bytesWriteFile(body, p, 384)) &&
					alTruthy(sysRename(s, alCat(entry, ".sha256"))) &&
					alTruthy(sysRename(p, alCat(entry, ".aln")))) {
					names := sysReaddir(dir)
					published := xacTryLstat(alCat(entry, ".aln"))
					stems := xacMacroPruneStems(names, nil)
					n := alLen(stems)
					if alTruthy(published) {
						xacMacroPruneTemps(dir, names, (nth(1, published) - 86400))
					}
					if (n > 1024) {
						return xacMacroPruneLoop(dir, stems, entry, alWrap((n - 1024)))
					} else {
						return nil
					}
				} else {
					return nil
				}
			},
		)
		sysUnlink(s)
		sysUnlink(p)
		return nil
	} else {
		return nil
	}
}

// Delete only private staging files or directories. Cache entries are never passed to cleanup.
// local
// !caps: (!fs !exec !try)
func xacCleanupSourceStage(pair any) any {
	if alTruthy(pair) {
		tok := alHead(pair)
		if alEq(tok, alSym("file")) {
			_ = xaTry(
				func() any {
					return sysUnlink(alTail(pair))
				},
			)
			return nil
		} else {
			return xacRmTempDir(tok)
		}
	} else {
		return nil
	}
}

// Snapshot source in private staging so a later cache replacement or prune cannot change compiler input.
// local
// !caps: (!fs !exec !try)
func xacStageSource(src string) XacResult[any] {
	sf := xacAllocStagingFile(xacTmpBase(), src)
	if alTruthy(sf) {
		return alCons(true, sf)
	} else {
		return xacLetOkWith(
			e(alCons(nil, e)),
			dir(xacMktempDir("xa_cli_src"))(),
			func() any {
				path := xacPathJoin(dir, "source.aln")
				r := xaTry(
					func() any {
						return bytesWriteFile(src, path, 384)
					},
				)
				if alEq(alAt(r, 0), alSym("ok")) {
					return alCons(true, alCons(dir, path))
				} else {
					xacRmTempDir(dir)
					return alCons(nil, "cannot write temporary source")
				}
			}(),
		)
	}
}

// Run the native pure macro expander, preserving the subprocess's status and diagnostics.
// local
// !caps: !exec
func xacMacroRun(runner any, entry string, path string) any {
	return sysExec(
		append(alHead(runner), []any{alTail(runner), "--call", entry, "--aln-file-arg", path, "--raw"}),
		"",
	)
}

// Expand the exact bytes used as the cache key, not an input path that may have changed.
// local
// !caps: (!fs !exec !try)
func xacMacroRunSnapshot(runner any, entry string, src string) any {
	st := xacStageSource(src)
	if alTruthy(alHead(st)) {
		pair := alTail(st)
		r := xaTry(
			func() any {
				return xacMacroRun(runner, entry, alTail(pair))
			},
		)
		xacCleanupSourceStage(pair)
		if alEq(alAt(r, 0), alSym("ok")) {
			return alAt(r, 1)
		} else {
			return []any{1, "", formatSexp(alAt(r, 1))}
		}
	} else {
		return []any{1, "", alTail(st)}
	}
}

// Return the cached whole-program expansion or expand/publish an exact snapshot on a miss.
// local
// !caps: (!fs !exec !try)
func xacMacroProgram(runner any, ctx any, path string, src string) any {
	if (ctx == nil) {
		return xacMacroRun(runner, "xa-expand-program-source", path)
	} else {
		entry := xacMacroEntry(ctx, "prog", xacMacroKey(ctx, "prog", src))
		hit := xacMacroRead(entry)
		if stringp(hit) {
			return []any{0, hit, ""}
		} else {
			r := xacMacroRunSnapshot(runner, "xa-expand-program-source", src)
			if (nth(0, r) == 0) {
				xacMacroPublish(ctx, entry, nth(1, r))
			}
			return r
		}
	}
}

// Release the staging snapshot of an expansion. It never points at a cache entry.
// !caps: (!fs !exec !try)
func xacCleanupMac(mpair any) any {
	return xacCleanupSourceStage(mpair)
}

// Check whether any top-level form in `forms` is a surviving `(defmacro ...)`.
// local
func xacFormsHaveDefmacroP(forms any) bool {
	if (!pairp(forms)) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "defmacro")) {
			return true
		} else {
			return xacFormsHaveDefmacroP(alTail(forms))
		}
	}
}

// Detect surviving top-level `defmacro` forms in an expanded payload so compile/JIT never runs a spurious second pass.
// local
func xacExpandedHasDefmacroP(txt string) bool {
	return alAnd(
		xacMayHaveDefmacroP(txt),
		func() any {
			return func() any {
				r := xacParseLisp(txt)
				if alTruthy(alHead(r)) {
					return xacFormsHaveDefmacroP(alTail(r))
				} else {
					return true
				}
			}()
		},
	)
}

// For compile/JIT, only split out expansion when caching is available. Tooling must expand even without it.
// local
// !caps: (!fs !exec !try)
func xacExpandMacroInput(opts XacOpts, runner any, srcPath string, src string, bundle any, required bool) XacTagged[any] {
	ctx := func() any { if alTruthy(bundle) { return alAt(alHead(bundle), 1) }; return xacMacroContext(opts, alTail(runner)) }()
	if (alTruthy(ctx) || alTruthy(required)) {
		r := xacMacroProgram(runner, ctx, srcPath, src)
		if (nth(0, r) == 0) {
			if ((!alTruthy(required)) && alTruthy(xacExpandedHasDefmacroP(nth(1, r)))) {
				return alCons(alSym("direct"), srcPath)
			} else {
				return xacLetOkWith(
					e(func() any { if alTruthy(required) { return alCons(alSym("err"), e) }; return alCons(alSym("direct"), srcPath) }()),
					(stage(xacStageSource(nth(1, r))))(),
					alCons(alSym("expanded"), stage),
				)
			}
		} else if alTruthy(required) {
			return alCons(alSym("err"), xacPickErrMsg(nth(1, r), nth(2, r), "macro expansion failed"))
		} else {
			return alCons(alSym("direct"), srcPath)
		}
	} else {
		return alCons(alSym("direct"), srcPath)
	}
}

// Reuse the validated compiler when the bundler already resolved it for Tier 1.
// local
// !caps: (!fs-ro !exec !try)
func xacBundleCompiler(opts XacOpts, selfDir string, bundle any) XacResult[string] {
	runner := func() any { if alTruthy(bundle) { return alAt(alHead(bundle), 2) }; return nil }()
	if alTruthy(runner) {
		return alCons(true, alTail(runner))
	} else {
		return xacResolveCompiler(opts, selfDir)
	}
}

// Expand likely macro sources for tooling; return tagged read failures for the caller's bundle cleanup.
// !caps: (!fs !exec !try)
func xacMaybeExpandMacros(opts XacOpts, selfDir string, srcPath string, bundle any) XacTagged[any] {
	r := xaTry(
		func() any {
			return readFile(srcPath)
		},
	)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return alCons(alSym("err"), formatSexp(alAt(r, 1)))
	} else if (!(alTruthy(xacMayHaveDefmacroP(alAt(r, 1))))) {
		return alCons(alSym("direct"), srcPath)
	} else {
		return xacLetOkWith(
			e(alCons(alSym("err"), e)),
			(compiler(xacBundleCompiler(opts, selfDir, bundle)))(),
			xacExpandMacroInput(opts, alCons(nil, compiler), srcPath, alAt(r, 1), bundle, true),
		)
	}
}

// Skip expansion when the source has no macro token. Report required reads as tagged errors so callers can clean up.
// local
// !caps: (!fs !exec !try)
func xacMacroSourceInput(opts XacOpts, runner any, srcPath string, bundle any, required bool) XacTagged[any] {
	r := xaTry(
		func() any {
			return readFile(srcPath)
		},
	)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		if alTruthy(required) {
			return alCons(alSym("err"), formatSexp(alAt(r, 1)))
		} else {
			return alCons(alSym("direct"), srcPath)
		}
	} else if alTruthy(xacMayHaveDefmacroP(alAt(r, 1))) {
		return xacExpandMacroInput(opts, runner, srcPath, alAt(r, 1), bundle, required)
	} else {
		return alCons(alSym("direct"), srcPath)
	}
}

// Opportunistically expand for compile/JIT, falling back to the original compiler path after a failed cache probe.
// local
// !caps: (!fs !exec !try)
func xacMacroCompileInput(opts XacOpts, runner any, srcPath string, bundle any) XacTagged[any] {
	if alTruthy(xacMacroCacheEnabledP(opts)) {
		r := xaTry(
			func() any {
				return xacMacroSourceInput(opts, runner, srcPath, bundle, nil)
			},
		)
		if alEq(alAt(r, 0), alSym("ok")) {
			return alAt(r, 1)
		} else {
			return alCons(alSym("direct"), srcPath)
		}
	} else {
		return alCons(alSym("direct"), srcPath)
	}
}

// Find the first active CLI option key in ks rejected by a mode's allowed-key predicate.
func xacFindBadOptKey(ks XacStrList, opts XacOpts, allowedP func(string) bool) any {
	if (ks == nil) {
		return nil
	} else {
		k := alHead(ks)
		if ((!(alGet(opts, k) == nil)) && (!alTruthy(allowedP(k)))) {
			return k
		} else {
			return xacFindBadOptKey(alTail(ks), opts, allowedP)
		}
	}
}

// Whitelist option keys permitted alongside --expand-macros.
func xacExpandMacrosAllowedKeyP(k string) bool {
	return (alEqual(k, "lean-out-flag") ||
		alEqual(k, "expand-macros") ||
		alEqual(k, "file") ||
		alEqual(k, "orig-file") ||
		alEqual(k, "lean-out") ||
		alEqual(k, "compiler") ||
		alEqual(k, "lib-dir") ||
		alEqual(k, "no-macro-cache") ||
		alEqual(k, "json") ||
		alEqual(k, "assemble"))
}

// Find the first active CLI option key incompatible with --expand-macros.
func xacExpandMacrosBadKey(ks XacStrList, opts XacOpts) any {
	return xacFindBadOptKey(ks, opts, xacExpandMacrosAllowedKeyP)
}

// Validate that --expand-macros is not combined with conflicting flags.
func xacExpandMacrosConflictErr(opts XacOpts) any {
	badk := xacExpandMacrosBadKey(mapKeys(opts), opts)
	if (badk == nil) {
		return nil
	} else {
		return alCat("--expand-macros cannot be combined with ", xacFlagForKey(opts, badk))
	}
}

// Guard --out for --expand-macros/--emit-air against control chars, symlinks, input aliasing, and directories.
// !caps: (!fs-ro !exec !try)
func xacValidateExpandOut(opts XacOpts, outP any, compiler string) any {
	if (outP == nil) {
		return nil
	} else if ((alLen(outP) == 0) || alTruthy(xacHasBadPathCtrlP(outP))) {
		return alCat("invalid --out path: ", outP)
	} else {
		shit := xacPathSymlinkHit(outP)
		if (!(shit == nil)) {
			return alCat("Security error: refusing symlinked --out path: ", shit)
		} else if alTruthy(xacBuildOutputAliasP(opts, outP, compiler)) {
			return "output aliases a compiler input"
		} else if alTruthy(func() any {
			st := xacTryStat(outP)
			return alAnd(st, func() any { return nth(3, st) })
		}()) {
			return alCat("--out path is a directory: ", outP)
		} else {
			return nil
		}
	}
}

// Handle --expand-macros: bundle imports, run xa-expand-program-source in the compiler, and emit to stdout or --out.
// !caps: (!io !fs !exec !try)
func xacDoExpandMacros(opts XacOpts, selfDir string, t0 int64) int64 {
	fileP := alGet(opts, "file")
	confErr := xacExpandMacrosConflictErr(opts)
	if (!(confErr == nil)) {
		return xacErrOpts(opts, "expand-macros", confErr, 1, t0)
	} else if (fileP == nil) {
		return xacErrOpts(opts, "expand-macros", "--expand-macros requires --file <path>", 1, t0)
	} else if (!alTruthy(xacRegularFileP(fileP))) {
		return xacErrOpts(opts, "expand-macros", alCat("input file not found: ", fileP), 1, t0)
	} else {
		return xacLetTagged(
			e(xacErrOpts(opts, "expand-macros", e, 1, t0)),
			alSym("bundled"),
			workPath,
			bpair,
			xacPrepareBundledFile(opts, fileP, selfDir),
			xacLetOkWith(
				e(
					func() any {
						xacCleanupBundle(bpair)
						return xacErrOpts(opts, "expand-macros", e, 1, t0)
					}(),
				),
				(compiler(xacBundleCompiler(opts, selfDir, bpair)))(),
				func() any {
					outP := alGet(opts, "lean-out")
					oerr := xacValidateExpandOut(opts, outP, compiler)
					if (!(oerr == nil)) {
						xacCleanupBundle(bpair)
						return xacErrOpts(opts, "expand-macros", oerr, 1, t0)
					} else {
						probe := xaTry(
							func() any {
								src := readFile(workPath)
								ctx := func() any { if alTruthy(bpair) { return alAt(alHead(bpair), 1) }; return func() any { if alTruthy(xacMayHaveDefmacroP(src)) { return xacMacroContext(opts, compiler) }; return nil }() }()
								return xacMacroProgram(alCons(nil, compiler), ctx, workPath, src)
							},
						)
						ex := func() any { if alEq(alAt(probe, 0), alSym("ok")) { return alAt(probe, 1) }; return []any{1, "", formatSexp(alAt(probe, 1))} }()
						rc := nth(0, ex)
						out := nth(1, ex)
						err := nth(2, ex)
						nrc := xacNormRc(rc)
						xacCleanupBundle(bpair)
						if (!(rc == 0)) {
							if alTruthy(alGet(opts, "json")) {
								return xacEmitJsonErr("expand-macros", xacPickErrMsg(out, err, "macro expansion failed"), nrc, t0)
							} else {
								xacForwardIo(out, err)
								return nrc
							}
						} else {
							outTxt := func() any { if ((alLen(out) > 0) && (!(alAt(out, -1) == 10))) { return alCat(out, "\n") }; return out }()
							wres := func() any {
								if (outP == nil) {
									return []any{alSym("ok"), nil}
								} else {
									return xaTry(
										func() any {
											return writeFile(outP, outTxt)
										},
									)
								}
							}()
							if (!(alEq(alAt(wres, 0), alSym("ok")))) {
								return xacErrOpts(
									opts,
									"expand-macros",
									alCat("cannot write --out file ", outP, ": ", func() any { if stringp(alAt(wres, 1)) { return alAt(wres, 1) }; return formatSexp(alAt(wres, 1)) }()),
									1,
									t0,
								)
							} else if alTruthy(alGet(opts, "json")) {
								print(
									bytesConcat(
										[]any{
											"{\"ok\":true,\"stage\":\"expand-macros\",\"file\":",
											xacJsonStr(xacOrigLabel(opts, "file")),
											func() any { if (outP == nil) { return alCat(",\"stdout\":", xacJsonStr(out)) }; return alCat(",\"out\":", xacJsonStr(outP)) }(),
											",\"rc\":0,\"ms\":",
											xacFormatMs((sysTimeNs() - t0)),
											"}",
										},
									),
								)
								return 0
							} else {
								if (outP == nil) {
									xacForwardIo(out, err)
								}
								return 0
							}
						}
					}
				}(),
			),
		)
	}
}

// Whitelist option keys permitted alongside --emit-air / --emit-air-l.
func xacEmitAirAllowedKeyP(k string) bool {
	return (alEqual(k, "lean-out-flag") ||
		alEqual(k, "lean-out") ||
		alEqual(k, "emit-air") ||
		alEqual(k, "emit-air-l") ||
		alEqual(k, "no-macro-cache") ||
		alEqual(k, "file") ||
		alEqual(k, "orig-file") ||
		alEqual(k, "compiler") ||
		alEqual(k, "lib-dir") ||
		alEqual(k, "caps") ||
		alEqual(k, "shake") ||
		alEqual(k, "no-shake") ||
		alEqual(k, "o2") ||
		alEqual(k, "o1-set") ||
		alEqual(k, "strict-types") ||
		alEqual(k, "json") ||
		alEqual(k, "assemble"))
}

// Find the first active CLI option key incompatible with --emit-air / --emit-air-l.
func xacEmitAirBadKey(ks XacStrList, opts XacOpts) any {
	return xacFindBadOptKey(ks, opts, xacEmitAirAllowedKeyP)
}

// Reject mutually exclusive or unsupported flag combinations with --emit-air / --emit-air-l.
func xacEmitAirConflictErr(opts XacOpts) any {
	if (alTruthy(alGet(opts, "emit-air")) && alTruthy(alGet(opts, "emit-air-l"))) {
		return "--emit-air and --emit-air-l are mutually exclusive"
	} else if (!(alGet(opts, "manifest") == nil)) {
		return "--emit-air/--emit-air-l does not support --aln-manifest (use --file <path>)"
	} else if alTruthy(xacHasBadCtrlP(alGet(opts, "caps"))) {
		return "unsafe control character in --caps"
	} else {
		badk := xacEmitAirBadKey(mapKeys(opts), opts)
		if (badk == nil) {
			return nil
		} else {
			return alCat(func() any { if alTruthy(alGet(opts, "emit-air-l")) { return "--emit-air-l" }; return "--emit-air" }(), " cannot be combined with ", xacFlagForKey(opts, badk))
		}
	}
}

// Serialize caps, shake, and O2 options into the S-expression arg list for AIR text emission.
func xacEmitAirArgsStr(opts XacOpts) string {
	capsStr := alMapGetOr(opts, "caps", "all")
	return alCat("(", xacLispStr(capsStr), " ", func() any { if alTruthy(alGet(opts, "shake")) { return "t " }; return "nil " }(), func() any { if alTruthy(alGet(opts, "o2")) { return "t)" }; return "nil)" }())
}

// Handle --emit-air and --emit-air-l: bundle imports, invoke the compiler's AIR text emitter, and write stdout or --out.
// !caps: (!io !fs !exec !try)
func xacDoEmitAir(opts XacOpts, selfDir string, t0 int64) int64 {
	isL := alGet(opts, "emit-air-l")
	stage := func() any { if alTruthy(isL) { return "emit-air-l" }; return "emit-air" }()
	fileP := alGet(opts, "file")
	confErr := xacEmitAirConflictErr(opts)
	if (!(confErr == nil)) {
		return xacErrOpts(opts, stage, confErr, 1, t0)
	} else if (fileP == nil) {
		return xacErrOpts(opts, stage, alCat("--", stage, " requires --file <path>"), 1, t0)
	} else if (!alTruthy(xacRegularFileP(fileP))) {
		return xacErrOpts(opts, stage, alCat("input file not found: ", fileP), 1, t0)
	} else {
		return xacLetTagged(
			e(xacErrOpts(opts, stage, e, 1, t0)),
			alSym("bundled"),
			workPath,
			bpair,
			xacPrepareBundledFile(opts, fileP, selfDir),
			xacLetOkWith(
				e(
					func() any {
						xacCleanupBundle(bpair)
						return xacErrOpts(opts, stage, e, 1, t0)
					}(),
				),
				(compiler(xacBundleCompiler(opts, selfDir, bpair)))(),
				func() any {
					outP := alGet(opts, "lean-out")
					oerr := xacValidateExpandOut(opts, outP, compiler)
					if (!(oerr == nil)) {
						xacCleanupBundle(bpair)
						return xacErrOpts(opts, stage, oerr, 1, t0)
					} else {
						entry := func() any { if alTruthy(isL) { return "xa-emit-air-l-text" }; return "xa-emit-air-text" }()
						cmd0 := []any{
							compiler,
							"--call",
							entry,
							"--aln-file-arg",
							workPath,
							"--args",
							xacEmitAirArgsStr(opts),
							"--raw",
						}
						cmd := func() any { if alTruthy(alGet(opts, "strict-types")) { return append(cmd0, []any{"--strict-types"}) }; return cmd0 }()
						ex := sysExec(cmd, "")
						rc := nth(0, ex)
						out := nth(1, ex)
						err := nth(2, ex)
						nrc := xacNormRc(rc)
						xacCleanupBundle(bpair)
						if (!(rc == 0)) {
							if alTruthy(alGet(opts, "json")) {
								return xacEmitJsonErr(stage, xacPickErrMsg(out, err, "AIR emission failed"), nrc, t0)
							} else {
								xacForwardIo(out, err)
								return nrc
							}
						} else {
							outTxt := func() any { if ((alLen(out) > 0) && (!(alAt(out, -1) == 10))) { return alCat(out, "\n") }; return out }()
							wres := func() any {
								if (outP == nil) {
									return []any{alSym("ok"), nil}
								} else {
									return xaTry(
										func() any {
											return writeFile(outP, outTxt)
										},
									)
								}
							}()
							if (!(alEq(alAt(wres, 0), alSym("ok")))) {
								return xacErrOpts(
									opts,
									stage,
									alCat("cannot write --out file ", outP, ": ", func() any { if stringp(alAt(wres, 1)) { return alAt(wres, 1) }; return formatSexp(alAt(wres, 1)) }()),
									1,
									t0,
								)
							} else if alTruthy(alGet(opts, "json")) {
								print(
									bytesConcat(
										[]any{
											"{\"ok\":true,\"stage\":",
											xacJsonStr(stage),
											",\"file\":",
											xacJsonStr(xacOrigLabel(opts, "file")),
											func() any { if (outP == nil) { return alCat(",\"stdout\":", xacJsonStr(outTxt)) }; return alCat(",\"out\":", xacJsonStr(outP)) }(),
											",\"rc\":0,\"ms\":",
											xacFormatMs((sysTimeNs() - t0)),
											"}",
										},
									),
								)
								return 0
							} else {
								if (outP == nil) {
									xacForwardIo(outTxt, err)
								}
								return 0
							}
						}
					}
				}(),
			),
		)
	}
}

// Return the smaller non-negative position of a and b, or -1 when both are negative.
// local
func xacMinPos(a int64, b int64) int64 {
	if ((a >= 0) && (b >= 0)) {
		if (a < b) {
			return a
		} else {
			return b
		}
	} else if (a >= 0) {
		return a
	} else {
		return b
	}
}

// Find earliest index >= start where s[st..st+5] matches ASCII case-insensitive "import",
// scanning on the rarer 'p'/'P' byte at offset +2 to minimize candidate probes.
// local
func xacFindImportCiFrom(s string, i int64, last int64, pLo int64, pHi int64) int64 {
	p1 := func() any { if ((pLo == -2) || ((pLo >= 0) && (pLo < i))) { return bytesFindByte(s, i, 112) }; return pLo }()
	p2 := func() any { if ((pHi == -2) || ((pHi >= 0) && (pHi < i))) { return bytesFindByte(s, i, 80) }; return pHi }()
	hit := xacMinPos(p1, p2)
	if ((hit < 0) || (hit > last)) {
		return -1
	} else {
		st := alWrap((hit - 2))
		if (((bytesU32At(s, st) & 3755991007) == 1330662729) &&
			((bytesU32At(s, hit) & 3755991007) == 1414680400)) {
			return st
		} else {
			return xacFindImportCiFrom(s, alWrap((hit + 1)), last, p1, p2)
		}
	}
}

// Return earliest index >= start where case-insensitive "import" occurs in s, or -1.
// local
func xacFindImportPos(s string, start int64, n int64) int64 {
	if (alWrap((start + 6)) > n) {
		return -1
	} else {
		return xacFindImportCiFrom(s, alWrap((start + 2)), alWrap((n - 4)), -2, -2)
	}
}

// Search only at a candidate i/I. Folding bit 5 matches ASCII case pairs without copying the source.
func xacFindImportCase(s string, i int64, last int64, lead int64) bool {
	p := bytesFindByte(s, i, lead)
	return alAnd(
		(p >= 0),
		func() any {
			return alAnd(
				(p <= last),
				func() any {
					return alOr(
						(((bytesU32At(s, p) & 3755991007) == 1330662729) &&
							((bytesU32At(s, alWrap((p + 2))) & 3755991007) == 1414680400)),
						func() any {
							return xacFindImportCase(s, alWrap((p + 1)), last, lead)
						},
					)
				},
			)
		},
	)
}

// Strictly O(n) string-body skipper retaining the next '"' position across non-quote escapes (\n, \\, etc.).
// local
func xacSkipStrBodyQ(s string, i int64, n int64, q int64) int64 {
	if (i >= n) {
		return -1
	} else {
		q1 := func() any { if ((q == -2) || ((q >= 0) && (q < i))) { return bytesFindByte(s, i, 34) }; return q }()
		if (q1 < 0) {
			return -1
		} else {
			bs := bytesFindByte(s, i, 92)
			if ((bs < 0) || (bs > q1)) {
				return alWrap((q1 + 1))
			} else if (alWrap((bs + 1)) >= n) {
				return -1
			} else {
				return xacSkipStrBodyQ(s, alWrap((bs + 2)), n, q1)
			}
		}
	}
}

// Advance past a double-quoted string literal body starting at i in O(n) time, returning index after closing '"' or -1 on EOF.
func xacSkipStrBody(s string, i int64, n int64) int64 {
	return xacSkipStrBodyQ(s, i, n, -2)
}

// Jump-scan outside strings and ';' comments for '|' or case-insensitive "import" using cached native byte-search cursors.
// local
func xacScanCodeImportFast(s string, i int64, n int64, nq int64, ns int64, nb int64, ni int64) bool {
	if (i >= n) {
		return nil
	} else {
		b1 := func() any { if ((nb == -2) || ((nb >= 0) && (nb < i))) { return bytesFindByte(s, i, 124) }; return nb }()
		i1 := func() any { if ((ni == -2) || ((ni >= 0) && (ni < i))) { return xacFindImportPos(s, i, n) }; return ni }()
		hit := xacMinPos(b1, i1)
		if (hit < 0) {
			return nil
		} else {
			q1 := func() any { if ((nq == -2) || ((nq >= 0) && (nq < i))) { return bytesFindByte(s, i, 34) }; return nq }()
			s1 := func() any { if ((ns == -2) || ((ns >= 0) && (ns < i))) { return bytesFindByte(s, i, 59) }; return ns }()
			delim := xacMinPos(q1, s1)
			if ((delim < 0) || (hit < delim)) {
				return true
			} else if (delim == q1) {
				nxt := xacSkipStrBody(s, alWrap((delim + 1)), n)
				if (nxt < 0) {
					return true
				} else {
					return xacScanCodeImportFast(s, nxt, n, -2, s1, b1, i1)
				}
			} else {
				nl := bytesFindByte(s, alWrap((delim + 1)), 10)
				if (nl < 0) {
					return nil
				} else {
					return xacScanCodeImportFast(s, alWrap((nl + 1)), n, q1, -2, b1, i1)
				}
			}
		}
	}
}

// Return nil when no '|' or case-insensitive "import" occurs outside strings and comments, skipping full AST parse.
func xacSrcMayHaveImportCodeP(s string) bool {
	n := alLen(s)
	st := xacSkipShebang(s, n)
	return xacScanCodeImportFast(s, st, n, -2, -2, -2, -2)
}

// Preserve the conservative reader gate: import text anywhere, bars, or backslashes trigger the full parse.
func xacMayHaveImportP(s any) bool {
	return ((!(s == nil)) &&
		((bytesFindByte(s, 0, 124) >= 0) ||
			(bytesFindByte(s, 0, 92) >= 0) ||
			(xacFindImportPos(s, 0, alLen(s)) >= 0)))
}

// Check whether a byte is a valid leading character of a dotted module path segment (letter or underscore).
func xacModSegStartP(c int64) bool {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Check whether a byte is valid inside a module path segment (alphanumeric, underscore, or hyphen).
func xacModSegCharP(c int64) bool {
	return alOr(xacModSegStartP(c), func() any { return (((c >= 48) && (c <= 57)) || (c == 45)) })
}

// Validate dot-separated module segments (at most 8 segments, no empty segments, safe identifier charset).
func xacValidModNameLoop(s string, i int64, n int64, segLen int64, segCnt int64) bool {
	if (i >= n) {
		return ((segLen > 0) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if ((segLen == 0) || (segCnt >= 8)) {
				return nil
			} else {
				return xacValidModNameLoop(s, alWrap((i + 1)), n, 0, alWrap((segCnt + 1)))
			}
		} else if (segLen == 0) {
			if alTruthy(xacModSegStartP(c)) {
				return xacValidModNameLoop(s, alWrap((i + 1)), n, 1, segCnt)
			} else {
				panic("non-exhaustive")
			}
		} else if alTruthy(xacModSegCharP(c)) {
			return xacValidModNameLoop(s, alWrap((i + 1)), n, alWrap((segLen + 1)), segCnt)
		} else {
			return nil
		}
	}
}

// Enforce module name syntax (1..64 bytes, safe dotted segments) to block path traversal in (import ...).
func xacValidModNameP(name any) bool {
	if ((name == nil) || (!stringp(name))) {
		return nil
	} else {
		n := alLen(name)
		if ((n == 0) || (n > 64)) {
			return nil
		} else {
			return xacValidModNameLoop(name, 0, n, 0, 1)
		}
	}
}

// Tail-recursively split a validated dotted module name on '.' into path segments.
func xacSplitModSegsLoop(s string, i int64, n int64, start int64, acc XacStrList) XacStrList {
	if (i >= n) {
		return reverse(alCons(alSub(s, start, n), acc))
	} else if (alAt(s, i) == 46) {
		return xacSplitModSegsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(alSub(s, start, i), acc))
	} else {
		return xacSplitModSegsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Split a module name like 'a.b.c' into relative directory/file segments.
func xacSplitModSegs(name string) XacStrList {
	return xacSplitModSegsLoop(name, 0, alLen(name), 0, nil)
}

// Test via sys-lstat whether a path (with trailing slashes stripped) is itself a symbolic link.
// !caps: (!fs-ro !try)
func xacSymlinkP(path any) bool {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xacHasBadPathCtrlP(path))) {
		return nil
	} else {
		return xacLstatSymlinkP(xacStripTrailingSlashes(path))
	}
}

// Check via sys-stat that a path exists and is a directory.
// !caps: (!fs-ro !try)
func xacDirP(p string) bool {
	st := xacTryStat(p)
	return ((!(st == nil)) && (!(nth(3, st) == nil)))
}

// Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
func xacProcEnvFindLoop(buf string, pos int64, n int64, name string, nlen int64) any {
	if (pos >= n) {
		return nil
	} else {
		nul := bytesFindByte(buf, pos, 0)
		end := func() any { if (nul < 0) { return n }; return nul }()
		elen := alWrap((end - pos))
		if ((elen > nlen) &&
			(alAt(buf, alWrap((pos + nlen))) == 61) &&
			alTruthy(xacMatchAtLoop(buf, pos, name, 0, nlen))) {
			return alCons(true, alSub(buf, alWrap((pos + alWrap((nlen + 1)))), end))
		} else {
			return xacProcEnvFindLoop(buf, alWrap((end + 1)), n, name, nlen)
		}
	}
}

// Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
// !caps: (!fs-ro !exec !try)
func xacGetenv(name string) any {
	pr := xaTry(
		func() any {
			return readFile("/proc/self/environ")
		},
	)
	if alEq(alAt(pr, 0), alSym("ok")) {
		buf := alAt(pr, 1)
		hit := xacProcEnvFindLoop(buf, 0, alLen(buf), name, alLen(name))
		if (hit == nil) {
			return nil
		} else {
			return alTail(hit)
		}
	} else {
		shCmd := "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
		if (nth(0, ex) == 0) {
			return nth(1, ex)
		} else {
			return nil
		}
	}
}

// Check whether a segment list contains "." or ".." traversal components.
func xacHasDotSegP(segs XacStrList) bool {
	if (segs == nil) {
		return nil
	} else if (alEqual(alHead(segs), ".") || alEqual(alHead(segs), "..")) {
		return true
	} else {
		return xacHasDotSegP(alTail(segs))
	}
}

// Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else sys-getcwd) or nil on error.
// !caps: (!fs-ro !exec !try)
func xacLogicalCwd() any {
	phys := xacCurrentDir()
	if (phys == nil) {
		return nil
	} else {
		pwdRaw := xacGetenv("PWD")
		if ((!(pwdRaw == nil)) && alTruthy(xacAbsPathP(pwdRaw)) && (!alTruthy(xacHasBadPathCtrlP(pwdRaw)))) {
			pwdClean := xacStripTrailingSlashes(pwdRaw)
			if ((!alTruthy(xacHasDotSegP(xacSplitPathSegs(pwdClean)))) &&
				alTruthy(xacDirP(pwdClean)) &&
				alEqual(xacRealpath(pwdClean), phys)) {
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
func xacWalkAbsSymlinkStack(segs XacStrList, stk XacStrList) any {
	if (segs == nil) {
		return nil
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xacWalkAbsSymlinkStack(rem, stk)
		} else if alEqual(seg, "..") {
			return xacWalkAbsSymlinkStack(rem, func() any { if (stk == nil) { return nil }; return alTail(stk) }())
		} else {
			nextP := func() any { if (stk == nil) { return alCat("/", seg) }; return alCat(alHead(stk), "/", seg) }()
			if alTruthy(xacLstatSymlinkP(nextP)) {
				os := func() any { if (stk == nil) { return xacAppleOsSymlinkTarget(nextP) }; return nil }()
				if (os == nil) {
					return nextP
				} else {
					return xacWalkAbsSymlinkStack(rem, []any{os, "/private"})
				}
			} else {
				return xacWalkAbsSymlinkStack(rem, alCons(nextP, stk))
			}
		}
	}
}

// Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
// !caps: (!fs-ro !try)
func xacWalkRelSymlinkStack(segs XacStrList, stk any) any {
	if (segs == nil) {
		return nil
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xacWalkRelSymlinkStack(rem, stk)
		} else if alEqual(seg, "..") {
			if ((!(stk == nil)) && (!(alEqual(alHead(alHead(stk)), "..")))) {
				return xacWalkRelSymlinkStack(rem, alTail(stk))
			} else {
				nextP := func() any { if (stk == nil) { return ".." }; return alCat(alTail(alHead(stk)), "/..") }()
				return xacWalkRelSymlinkStack(rem, alCons(alCons("..", nextP), stk))
			}
		} else {
			nextP := func() any { if (stk == nil) { return seg }; return alCat(alTail(alHead(stk)), "/", seg) }()
			if alTruthy(xacLstatSymlinkP(nextP)) {
				return nextP
			} else {
				return xacWalkRelSymlinkStack(rem, alCons(alCons(seg, nextP), stk))
			}
		}
	}
}

// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
// !caps: (!fs-ro !try)
func xacCheckAbsSymlinkHit(absPath string) any {
	return xacWalkAbsSymlinkStack(xacSplitPathSegs(absPath), nil)
}

// Check every incrementally-pushed prefix of a relative path without prepending $PWD.
// !caps: (!fs-ro !try)
func xacCheckRelSymlinkHit(relPath string) any {
	return xacWalkRelSymlinkStack(xacSplitPathSegs(relPath), nil)
}

// Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
// !caps: (!fs-ro !try)
func xacModPathSymlinkHit(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return nil
	} else if alTruthy(xacHasBadPathCtrlP(path)) {
		return path
	} else {
		p := xacStripTrailingSlashes(path)
		if alTruthy(xacAbsPathP(p)) {
			return xacCheckAbsSymlinkHit(p)
		} else {
			return xacCheckRelSymlinkHit(p)
		}
	}
}

// Walk every prefix component of a writable path (expanding logical $PWD for relative paths and incrementally checking every segment) via sys-lstat.
// !caps: (!fs-ro !exec !try)
func xacPathSymlinkHit(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return nil
	} else if alTruthy(xacHasBadPathCtrlP(path)) {
		return path
	} else {
		p := xacStripTrailingSlashes(path)
		if alTruthy(xacAbsPathP(p)) {
			return xacCheckAbsSymlinkHit(p)
		} else {
			lcwd := xacLogicalCwd()
			if (lcwd == nil) {
				return path
			} else {
				return xacCheckAbsSymlinkHit(xacPathJoin(lcwd, p))
			}
		}
	}
}

// Validate that --lib-dir has no control chars, contains no symlinks along its path, and is an existing directory.
// !caps: (!fs-ro !try)
func xacValidateLibDir(opts XacOpts) any {
	ld := alGet(opts, "lib-dir")
	if (ld == nil) {
		return nil
	} else if ((alLen(ld) == 0) || alTruthy(xacHasBadPathCtrlP(ld))) {
		return alCat("--lib-dir is invalid: ", ld)
	} else {
		shit := xacModPathSymlinkHit(ld)
		if (!(shit == nil)) {
			return alCat("Security error: refusing symlinked --lib-dir path: ", shit)
		} else {
			st := xacTryStat(ld)
			if ((st == nil) || (nth(3, st) == nil)) {
				return alCat("--lib-dir is not an existing directory: ", ld)
			} else {
				return nil
			}
		}
	}
}

// Walk module segments under a verified root via sys-lstat, refusing symlinks and non-regular leaf files.
// !caps: (!fs-ro !try)
func xacProbeModSegsLoop(cur string, segs XacStrList) XacTagged[any] {
	if (segs == nil) {
		return alCons(alSym("missing"), nil)
	} else {
		lastP := (alTail(segs) == nil)
		seg := func() any { if alTruthy(lastP) { return alCat(alHead(segs), ".aln") }; return alHead(segs) }()
		nextP := func() any { if (alAt(cur, -1) == 47) { return alCat(cur, seg) }; return alCat(cur, "/", seg) }()
		st := xacTryLstat(nextP)
		if (st == nil) {
			return alCons(alSym("missing"), nil)
		} else if ((nth(2, st) & 61440) == 40960) {
			return alCons(alSym("sec"), alCat("Security error: refusing symlinked module path: ", nextP))
		} else if alTruthy(lastP) {
			if ((nth(2, st) & 61440) == 32768) {
				return alCons(alSym("ok"), nextP)
			} else {
				return alCons(alSym("sec"), alCat("Security error: module path is not a regular file: ", nextP))
			}
		} else if (nth(3, st) == nil) {
			return alCons(alSym("missing"), nil)
		} else {
			return xacProbeModSegsLoop(nextP, alTail(segs))
		}
	}
}

// Safely resolve a module under a trusted root via native sys-lstat, refusing symlinks at any ancestor or leaf and requiring a regular file.
// !caps: (!fs-ro !try)
func xacProbeModInRoot(root string, segs XacStrList) XacTagged[any] {
	if alTruthy(xacHasBadPathCtrlP(root)) {
		return alCons(alSym("sec"), alCat("Security error: invalid search root: ", root))
	} else {
		r := xacStripTrailingSlashes(root)
		if (alLen(r) == 0) {
			return alCons(alSym("missing"), nil)
		} else {
			shit := xacModPathSymlinkHit(r)
			if (!(shit == nil)) {
				return alCons(alSym("sec"), alCat("Security error: refusing symlinked module path: ", shit))
			} else {
				rst := xacTryLstat(r)
				if ((rst == nil) || (nth(3, rst) == nil)) {
					return alCons(alSym("missing"), nil)
				} else {
					return xacProbeModSegsLoop(r, segs)
				}
			}
		}
	}
}

// Locate an imported module file by probing the entry directory first and optional --lib-dir second.
// !caps: (!fs-ro !try)
func xacFindModFile(modName string, entryDir string, libDir any) XacTagged[string] {
	if (!alTruthy(xacValidModNameP(modName))) {
		return alCons(alSym("err"), alCat("Security error: invalid module name: ", modName))
	} else {
		segs := xacSplitModSegs(modName)
		r1 := xacProbeModInRoot(entryDir, segs)
		if alEq(alHead(r1), alSym("ok")) {
			return r1
		} else if alEq(alHead(r1), alSym("sec")) {
			return alCons(alSym("err"), alTail(r1))
		} else if (!(libDir == nil)) {
			r2 := xacProbeModInRoot(libDir, segs)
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

// Format a non-symbol (import ...) argument for security error reporting.
func xacFormatBadModArg(arg any) string {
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

// Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating seen imports.
func xacCheckImportForm(form struct{ Head any; Tail any }, curMod any, seenImps XacStrSet, impsRev XacStrList) XacResult[any] {
	if (!pairp(alTail(form))) {
		return alCons(nil, "Security error: invalid module name: ")
	} else {
		arg := alHead(alTail(form))
		if (!symbolp(arg)) {
			return alCons(nil, alCat("Security error: invalid module name: ", xacFormatBadModArg(arg)))
		} else {
			nm := alStr(arg)
			if (!alTruthy(xacValidModNameP(nm))) {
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

// Scan direct child forms inside a (module ...) block to collect and validate its (import ...) declarations.
func xacScanModChildren(forms any, curMod any, seenImps XacStrSet, impsRev XacStrList) XacResult[any] {
	if (!pairp(forms)) {
		return alCons(true, alCons(seenImps, impsRev))
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xacLetOk(
				(ir(xacCheckImportForm(f, curMod, seenImps, impsRev)))(),
				xacScanModChildren(alTail(forms), curMod, alHead(ir), alTail(ir)),
			)
		} else {
			return xacScanModChildren(alTail(forms), curMod, seenImps, impsRev)
		}
	}
}

// Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) dependencies.
func xacScanAstModsLoop(forms any, inlines XacStrSet, seenImps XacStrSet, impsRev XacStrList) XacResult[any] {
	if (!pairp(forms)) {
		return alCons(true, []any{inlines, reverse(impsRev)})
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("module"))) {
			mname := func() any { if (pairp(alTail(f)) && symbolp(alHead(alTail(f)))) { return alStr(alHead(alTail(f))) }; return nil }()
			in2 := func() any { if (!(mname == nil)) { return alPut(inlines, mname, true) }; return inlines }()
			return xacLetOk(
				(cr(func() any { if pairp(alTail(f)) { return xacScanModChildren(alTail(alTail(f)), mname, seenImps, impsRev) }; return alCons(true, alCons(seenImps, impsRev)) }()))(),
				xacScanAstModsLoop(alTail(forms), in2, alHead(cr), alTail(cr)),
			)
		} else if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xacLetOk(
				(ir(xacCheckImportForm(f, nil, seenImps, impsRev)))(),
				xacScanAstModsLoop(alTail(forms), inlines, alHead(ir), alTail(ir)),
			)
		} else {
			return xacScanAstModsLoop(alTail(forms), inlines, seenImps, impsRev)
		}
	}
}

// Scan a parsed file's top-level forms for inline module declarations and imported module names.
func xacScanAstModsImports(forms any) XacResult[any] {
	return xacScanAstModsLoop(forms, map[any]any{}, map[any]any{}, nil)
}

// Filter out inline-defined modules from an import list, retaining only external file dependencies.
func xacFilterExtImportsLoop(imps XacStrList, inlines XacStrSet, acc XacStrList) XacStrList {
	if (imps == nil) {
		return reverse(acc)
	} else {
		m := alHead(imps)
		if alHas(inlines, m) {
			return xacFilterExtImportsLoop(alTail(imps), inlines, acc)
		} else {
			return xacFilterExtImportsLoop(alTail(imps), inlines, alCons(m, acc))
		}
	}
}

// Format a circular (import ...) chain from the active DFS stack for module error diagnostics.
func xacFormatCycleLoop(active XacStrList, target string, acc XacStrList) string {
	if (active == nil) {
		return stringJoin(alCons(target, acc), " -> ")
	} else {
		m := alHead(active)
		if alEqual(m, target) {
			return stringJoin(alCons(m, acc), " -> ")
		} else {
			return xacFormatCycleLoop(alTail(active), target, alCons(m, acc))
		}
	}
}

// Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
func xacPushVisitFrames(imps XacStrList, depth int64, stack []any) []any {
	if (imps == nil) {
		return stack
	} else {
		return xacPushVisitFrames(
			alTail(imps),
			depth,
			alCons([]any{alSym("visit"), alHead(imps), depth}, stack),
		)
	}
}

// Parse an Alien source file and extract its inline module names and external import list.
func xacScanFileImports(path string, txt string) XacResult[any] {
	return xacLetOkWith(
		e(alCons(nil, alCat("parse error in ", path, ": ", e))),
		forms(xacParseLisp(txt))(),
		xacLetOk(
			info(xacScanAstModsImports(forms))(),
			alCons(true, []any{
				alAt(info, 0),
				alAt(info, 1),
				(pairp(forms) &&
					(alTail(forms) == nil) &&
					pairp(alHead(forms)) &&
					alEq(alHead(alHead(forms)), alSym("module"))),
			}),
		),
	)
}

// Resolve dependencies in topological order, retaining each file's name, imports and single-module flag for Tier 1.
// !caps: (!fs-ro !exec !try)
func xacResolveDfsLoop(stack []any, visiting XacStrSet, active XacStrList, visited XacStrSet, cnt int64, orderedRev []any, entryDir string, libDir any) XacResult[any] {
	if (stack == nil) {
		return alCons(true, reverse(orderedRev))
	} else {
		fr := alHead(stack)
		rem := alTail(stack)
		tag := alHead(fr)
		mname := nth(1, fr)
		if alEq(tag, alSym("finish")) {
			return xacResolveDfsLoop(
				rem,
				alDel(visiting, mname),
				alTail(active),
				alPut(visited, mname, true),
				cnt,
				alCons(nth(2, fr), orderedRev),
				entryDir,
				libDir,
			)
		} else {
			depth := nth(2, fr)
			if alHas(visited, mname) {
				return xacResolveDfsLoop(rem, visiting, active, visited, cnt, orderedRev, entryDir, libDir)
			} else if alHas(visiting, mname) {
				return alCons(nil, alCat("Module error: circular import detected: ", xacFormatCycleLoop(active, mname, []any{mname})))
			} else if (depth > 64) {
				return alCons(nil, "Module error: import recursion depth exceeds limit (64)")
			} else if (cnt >= 256) {
				return alCons(nil, "Module error: resolved module count exceeds limit (256)")
			} else {
				return xacLetErrWith(
					e(alCons(nil, e)),
					(mpath(xacFindModFile(mname, entryDir, libDir)))(),
					func() any {
						mtxt := readFile(mpath)
						return xacLetOk(
							(info(xacScanFileImports(mpath, mtxt)))(),
							func() any {
								inlines := alAt(info, 0)
								imps := alAt(info, 1)
								if (!(alHas(inlines, mname))) {
									return alCons(nil, alCat("Module error: file ", mpath, " must declare (module ", mname, " ...)"))
								} else if alTruthy(xacStrListContainsP(imps, mname)) {
									return alCons(nil, alCat("Module error: circular import detected: ", mname, " -> ", mname))
								} else {
									extImps := xacFilterExtImportsLoop(imps, inlines, nil)
									part := []any{alCons(mpath, mtxt), mname, extImps, alAt(info, 2)}
									st1 := alCons([]any{alSym("finish"), mname, part}, rem)
									st2 := xacPushVisitFrames(reverse(extImps), alWrap((depth + 1)), st1)
									return xacResolveDfsLoop(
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
						)
					}(),
				)
			}
		}
	}
}

// Tail-recursively check whether output (with precomputed sys-stat tuple out-st) aliases any resolved module path.
// !caps: (!fs-ro !exec !try)
func xacModuleOutputAliasLoop(output any, outSt any, modules any) any {
	if (modules == nil) {
		return nil
	} else {
		return alOr(
			xacOutputAliasStP(output, outSt, alHead(alHead(modules))),
			func() any {
				return xacModuleOutputAliasLoop(output, outSt, alTail(modules))
			},
		)
	}
}

// Check whether a build output path aliases any resolved imported module file.
// !caps: (!fs-ro !exec !try)
func xacModuleOutputAliasP(output any, modules []XacStrPair) bool {
	if ((output == nil) || (modules == nil)) {
		return nil
	} else {
		outSt := xacTryStat(output)
		if (outSt == nil) {
			return nil
		} else {
			return xacModuleOutputAliasLoop(output, outSt, modules)
		}
	}
}

// Project resolved records back to source pairs for bundling and output-alias checks.
// local
func xacDepSourcePairs(parts []any, acc []XacStrPair) []XacStrPair {
	if (parts == nil) {
		return reverse(acc)
	} else {
		return xacDepSourcePairs(alTail(parts), alCons(alAt(alHead(parts), 0), acc))
	}
}

// Resolve transitive imports and retain their metadata for macro expansion, with the entry record last.
// local
// !caps: (!fs-ro !exec !try)
func xacResolveEntryDepsInfo(opts XacOpts, entryPath string, libOk bool) XacTagged[any] {
	libErr := func() any { if alTruthy(libOk) { return nil }; return xacValidateLibDir(opts) }()
	if (!(libErr == nil)) {
		return alCons(alSym("err"), libErr)
	} else {
		src := readFile(entryPath)
		if (!alTruthy(xacSrcMayHaveImportCodeP(src))) {
			return alCons(alSym("direct"), alCons(entryPath, src))
		} else {
			return xacLetOkWith(
				e(alCons(alSym("err"), e)),
				(info(xacScanFileImports(entryPath, src)))(),
				func() any {
					inlines := alAt(info, 0)
					imps := alAt(info, 1)
					extImps := xacFilterExtImportsLoop(imps, inlines, nil)
					if (extImps == nil) {
						return alCons(alSym("direct"), alCons(entryPath, src))
					} else {
						entryDir := xacDirname(entryPath)
						libDir := alGet(opts, "lib-dir")
						initSt := xacPushVisitFrames(reverse(extImps), 1, nil)
						return xacLetOkWith(
							e(alCons(alSym("err"), e)),
							(mods(xacResolveDfsLoop(initSt, map[any]any{}, nil, map[any]any{}, 0, nil, entryDir, libDir)))(),
							func() any {
								pairs := xacDepSourcePairs(mods, nil)
								if (alTruthy(xacModuleOutputAliasP(alGet(opts, "bin"), pairs)) ||
									(alTruthy(alGet(opts, "expand-macros")) &&
										alTruthy(xacModuleOutputAliasP(alGet(opts, "lean-out"), pairs)))) {
									return alCons(alSym("err"), "output aliases an imported source")
								} else {
									return alCons(alSym("mods"), append(mods, []any{[]any{alCons(entryPath, src), nil, nil, nil}}))
								}
							}(),
						)
					}
				}(),
			)
		}
	}
}

// Return the original source pairs to callers that do not need Tier 1 dependency metadata.
// local
// !caps: (!fs-ro !exec !try)
func xacResolveEntryDepsEx(opts XacOpts, entryPath string, libOk bool) XacTagged[any] {
	r := xacResolveEntryDepsInfo(opts, entryPath, libOk)
	if alEq(alHead(r), alSym("mods")) {
		return alCons(alSym("mods"), xacDepSourcePairs(alTail(r), nil))
	} else {
		return r
	}
}

// Resolve transitive external imports for an entry file, guarding --lib-dir and output aliasing.
// !caps: (!fs-ro !exec !try)
func xacResolveEntryDeps(opts XacOpts, entryPath string) XacTagged[any] {
	return xacResolveEntryDepsEx(opts, entryPath, nil)
}

// Concatenate ordered (path . source) module pairs with trailing newlines into a single bundle string,
// stripping any byte-0 `#!` shebang from each file (replacing with LF so line 2 cannot become a shebang).
func xacConcatPairContentsLoop(pairs []XacStrPair, acc XacStrList) string {
	if (pairs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		raw := alTail(alHead(pairs))
		n := alLen(raw)
		sb := xacSkipShebang(raw, n)
		txt := func() any { if (sb > 0) { return alCat("\n", alSub(raw, sb, n)) }; return raw }()
		tn := alLen(txt)
		acc1 := alCons(txt, acc)
		acc2 := func() any { if ((tn > 0) && (alAt(txt, -1) == 10)) { return acc1 }; return alCons("\n", acc1) }()
		return xacConcatPairContentsLoop(alTail(pairs), acc2)
	}
}

// Check raw bundle parts so macro-free builds never resolve or hash a compiler for the cache.
// local
func xacMacroPairsP(pairs []XacStrPair) bool {
	return alAnd(
		pairs,
		func() any {
			return alOr(
				xacMayHaveDefmacroP(alTail(alHead(pairs))),
				func() any {
					return xacMacroPairsP(alTail(pairs))
				},
			)
		},
	)
}

// Extract the lowercased declared name from a bare symbol or generic `(name ...)` header, or nil if invalid.
// local
func xacMacroHdrName(hdr any) any {
	s := func() any { if pairp(hdr) { return alHead(hdr) }; return hdr }()
	if (symbolp(s) && (!(s == nil))) {
		return stringDowncase(alStr(s))
	} else {
		return nil
	}
}

// Record a lowercased ambient top-level name unless it is missing or collides with reserved `__mg_` gensyms.
// local
func xacMacroAddName(nm any, names XacStrSet) any {
	if (stringp(nm) && (alLen(nm) > 0) && (!(alTruthy(xacStartsWithP(nm, "__mg_"))))) {
		return alPut(names, nm, true)
	} else {
		return nil
	}
}

// Record conservative `<struct>-<sym>` and `<struct>-with-<sym>` names for every symbol in a struct's field specs.
// local
func xacMacroAddStructFields(sname string, stk []any, names XacStrSet) any {
	if (stk == nil) {
		return names
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xacMacroAddStructFields(sname, rem, names)
		} else if symbolp(x) {
			fn := stringDowncase(alStr(x))
			a := xacMacroAddName(alCat(sname, "-", fn), names)
			b := func() any { if alTruthy(a) { return xacMacroAddName(alCat(sname, "-with-", fn), a) }; return nil }()
			if alTruthy(b) {
				return xacMacroAddStructFields(sname, rem, b)
			} else {
				return nil
			}
		} else if pairp(x) {
			return xacMacroAddStructFields(sname, alCons(alHead(x), alCons(alTail(x), rem)), names)
		} else {
			return xacMacroAddStructFields(sname, rem, names)
		}
	}
}

// Record `<variant>-<field>` accessor names for a top-level `data` variant's field list.
// local
func xacMacroAddDataFields(vname string, fields any, names XacStrSet) any {
	if (fields == nil) {
		return names
	} else if (!pairp(fields)) {
		return nil
	} else {
		fl := alHead(fields)
		fs := func() any { if pairp(fl) { return alHead(fl) }; return fl }()
		n1 := func() any { if (symbolp(fs) && (!(fs == nil))) { return xacMacroAddName(alCat(vname, "-", stringDowncase(alStr(fs))), names) }; return names }()
		if alTruthy(n1) {
			return xacMacroAddDataFields(vname, alTail(fields), n1)
		} else {
			return nil
		}
	}
}

// Record constructor, predicate, field-accessor, and nullary variant names for every variant of a top-level `data` form.
// local
func xacMacroAddDataVarsEx(vars any, names XacStrSet, nulls XacStrSet) any {
	if (vars == nil) {
		return alCons(names, nulls)
	} else if (!pairp(vars)) {
		return nil
	} else {
		v := alHead(vars)
		vs := func() any { if pairp(v) { return alHead(v) }; return v }()
		vn := func() any { if (symbolp(vs) && (!(vs == nil))) { return stringDowncase(alStr(vs)) }; return nil }()
		n1 := func() any { if alTruthy(vn) { return xacMacroAddName(vn, names) }; return nil }()
		n2 := func() any { if alTruthy(n1) { return xacMacroAddName(alCat(vn, "-p"), n1) }; return nil }()
		n3 := func() any { if (alTruthy(n2) && pairp(v)) { return xacMacroAddDataFields(vn, alTail(v), n2) }; return n2 }()
		isNullary := (symbolp(v) || (pairp(v) && (alTail(v) == nil)))
		nu1 := func() any { if (alTruthy(n3) && alTruthy(isNullary) && alTruthy(vn)) { return alPut(nulls, vn, true) }; return nulls }()
		if alTruthy(n3) {
			return xacMacroAddDataVarsEx(alTail(vars), n3, nu1)
		} else {
			return nil
		}
	}
}

// Record method names declared by a top-level `trait` form.
// local
func xacMacroAddTraitMethods(ms any, names XacStrSet) any {
	if (ms == nil) {
		return names
	} else if (!pairp(ms)) {
		return nil
	} else {
		m := alHead(ms)
		mn := func() any { if (pairp(m) && symbolp(alHead(m)) && (!(alHead(m) == nil))) { return stringDowncase(alStr(alHead(m))) }; return nil }()
		n1 := func() any { if alTruthy(mn) { return xacMacroAddName(mn, names) }; return nil }()
		if alTruthy(n1) {
			return xacMacroAddTraitMethods(alTail(ms), n1)
		} else {
			return nil
		}
	}
}

// Collect top-level `(vec all-names type-names nullary-variants)` outside `(module ...)` blocks; return nil on
// top-level `defmacro`, `progn`, bare expressions, or malformed forms.
// local
func xacMacroAmbientForms(forms any, names XacStrSet, typs XacStrSet, nulls XacStrSet) any {
	if (forms == nil) {
		return []any{names, typs, nulls}
	} else if (!pairp(forms)) {
		return nil
	} else {
		f := alHead(forms)
		if ((!pairp(f)) || (!symbolp(alHead(f))) || (alHead(f) == nil) || (xacProperListLenLoop(f, 0) < 2)) {
			return nil
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			st := func() any {
				if (alEqual(hn, "module") ||
					alEqual(hn, "import") ||
					alEqual(hn, "export") ||
					alEqual(hn, "impl") ||
					alEqual(hn, "export-c")) {
					return []any{names, typs, nulls}
				} else if (alEqual(hn, "def") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "defvar") ||
					alEqual(hn, "extern-c")) {
					n1 := xacMacroAddName(xacMacroHdrName(alHead(alTail(f))), names)
					if alTruthy(n1) {
						return []any{n1, typs, nulls}
					} else {
						return nil
					}
				} else if alEqual(hn, "type") {
					tn := xacMacroHdrName(alHead(alTail(f)))
					n1 := func() any { if alTruthy(tn) { return xacMacroAddName(tn, names) }; return nil }()
					if alTruthy(n1) {
						return []any{n1, alPut(typs, tn, true), nulls}
					} else {
						return nil
					}
				} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
					sn := xacMacroHdrName(alHead(alTail(f)))
					a := func() any { if alTruthy(sn) { return xacMacroAddName(sn, names) }; return nil }()
					b := func() any { if alTruthy(a) { return xacMacroAddName(alCat("make-", sn), a) }; return nil }()
					c := func() any { if alTruthy(b) { return xacMacroAddName(alCat(sn, "-p"), b) }; return nil }()
					d := func() any { if alTruthy(c) { return xacMacroAddStructFields(sn, alTail(alTail(f)), c) }; return nil }()
					if alTruthy(d) {
						return []any{d, alPut(typs, sn, true), nulls}
					} else {
						return nil
					}
				} else if alEqual(hn, "data") {
					dn := xacMacroHdrName(alHead(alTail(f)))
					a := func() any { if alTruthy(dn) { return xacMacroAddName(dn, names) }; return nil }()
					b := func() any { if alTruthy(a) { return xacMacroAddName(alCat(dn, "-p"), a) }; return nil }()
					pr := func() any { if alTruthy(b) { return xacMacroAddDataVarsEx(alTail(alTail(f)), b, nulls) }; return nil }()
					if alTruthy(pr) {
						return []any{alHead(pr), alPut(typs, dn, true), alTail(pr)}
					} else {
						return nil
					}
				} else if alEqual(hn, "trait") {
					tn := xacMacroHdrName(alHead(alTail(f)))
					a := func() any { if alTruthy(tn) { return xacMacroAddName(tn, names) }; return nil }()
					b := func() any { if alTruthy(a) { return xacMacroAddTraitMethods(alTail(alTail(f)), a) }; return nil }()
					if alTruthy(b) {
						return []any{b, typs, nulls}
					} else {
						return nil
					}
				} else {
					return nil
				}
			}()
			if alTruthy(st) {
				return xacMacroAmbientForms(alTail(forms), alAt(st, 0), alAt(st, 1), alAt(st, 2))
			} else {
				return nil
			}
		}
	}
}

// Scan all non-single-module bundle parts (entry file and multi-form files) for ambient top-level names;
// return `(vec amb-all amb-types amb-nullaries)` or nil if any part is unparseable or holds a top-level macro/progn/expr.
// local
func xacMacroAmbientScope(parts []any, names XacStrSet, typs XacStrSet, nulls XacStrSet) any {
	if (parts == nil) {
		return []any{names, typs, nulls}
	} else {
		part := alHead(parts)
		if alTruthy(alAt(part, 3)) {
			return xacMacroAmbientScope(alTail(parts), names, typs, nulls)
		} else {
			r := xacParseLisp(alTail(alAt(part, 0)))
			if alTruthy(alHead(r)) {
				st := xacMacroAmbientForms(alTail(r), names, typs, nulls)
				if alTruthy(st) {
					return xacMacroAmbientScope(alTail(parts), alAt(st, 0), alAt(st, 1), alAt(st, 2))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Push vector elements onto an iterative AST worklist.
// local
func xacMacroPushVec(v any, i int64, n int64, stk []any) []any {
	if (i >= n) {
		return stk
	} else {
		return xacMacroPushVec(v, alWrap((i + 1)), n, alCons(alVecRef(v, i), stk))
	}
}

// Collect all lowercased symbol names appearing anywhere in an AST worklist.
// local
func xacMacAllSyms(stk []any, out XacStrList) XacStrList {
	if (stk == nil) {
		return out
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			return xacMacAllSyms(rem, alCons(stringDowncase(alStr(x)), out))
		} else if pairp(x) {
			return xacMacAllSyms(alCons(alHead(x), alCons(alTail(x), rem)), out)
		} else if vecp(x) {
			return xacMacAllSyms(xacMacroPushVec(x, 0, alLen(x), rem), out)
		} else {
			return xacMacAllSyms(rem, out)
		}
	}
}

// Add one parameter or binder name (ignoring `&rest`) into a lexical-shadowing set.
// local
func xacMacBindOne(p any, lex XacStrSet) XacStrSet {
	s := func() any { if pairp(p) { return alHead(p) }; return p }()
	if (symbolp(s) && (!(s == nil))) {
		sn := stringDowncase(alStr(s))
		if alEqual(sn, "&rest") {
			return lex
		} else {
			return alPut(lex, sn, true)
		}
	} else {
		return lex
	}
}

// Add all parameter names from a proper or dotted parameter list into a lexical-shadowing set.
// local
func xacMacBindPs(ps any, lex XacStrSet) XacStrSet {
	if (ps == nil) {
		return lex
	} else if pairp(ps) {
		return xacMacBindPs(alTail(ps), xacMacBindOne(alHead(ps), lex))
	} else {
		return xacMacBindOne(ps, lex)
	}
}

// Push proper or dotted list elements paired with lexical set `lex` onto the eval-symbol worklist.
// local
func xacMacPushLex(xs any, lex XacStrSet, stk []any) []any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xacMacPushLex(alTail(xs), lex, alCons(alCons(alHead(xs), lex), stk))
	} else {
		return alCons(alCons(xs, lex), stk)
	}
}

// Push all elements (including dotted tail) onto a plain AST worklist.
// local
func xacMacPushAny(xs any, stk []any) []any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xacMacPushAny(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return alCons(xs, stk)
	}
}

// Push vector elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
// local
func xacMacPushQqVec(v any, i int64, n int64, d int64, stk []any) []any {
	if (i >= n) {
		return stk
	} else {
		return xacMacPushQqVec(v, alWrap((i + 1)), n, d, alCons(alCons(alVecRef(v, i), d), stk))
	}
}

// Push list elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
// local
func xacMacPushQqList(xs any, d int64, stk []any) []any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xacMacPushQqList(alTail(xs), d, alCons(alCons(alHead(xs), d), stk))
	} else {
		return alCons(alCons(xs, d), stk)
	}
}

// Walk a quasiquote template (including `#(...)` vectors) and enqueue only depth-0 `unquote`/`unquote-splicing` expressions.
// local
func xacMacPushQqUnq(stk []any, lex XacStrSet, out []any) []any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if vecp(e) {
			return xacMacPushQqUnq(xacMacPushQqVec(e, 0, alLen(e), d, rem), lex, out)
		} else if (!pairp(e)) {
			return xacMacPushQqUnq(rem, lex, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xacMacPushQqUnq(xacMacPushQqList(tl, d, rem), lex, out)
			} else if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if (d == 0) {
					return xacMacPushQqUnq(rem, lex, alCons(alCons(alHead(tl), lex), out))
				} else {
					return xacMacPushQqUnq(alCons(alCons(alHead(tl), alWrap((d - 1))), rem), lex, out)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xacMacPushQqUnq(alCons(alCons(alHead(tl), alWrap((d + 1))), rem), lex, out)
			} else {
				return xacMacPushQqUnq(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), lex, out)
			}
		}
	}
}

// Collect pattern-bound variable names (excluding `_`) from a `match`/`recv-match` pattern.
// local
func xacMacPatLex(stk []any, lex XacStrSet) XacStrSet {
	if (stk == nil) {
		return lex
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((p == nil) || alEq(p, true) || numberp(p) || f64p(p) || stringp(p)) {
			return xacMacPatLex(rem, lex)
		} else if symbolp(p) {
			sn := stringDowncase(alStr(p))
			if alEqual(sn, "_") {
				return xacMacPatLex(rem, lex)
			} else {
				return xacMacPatLex(rem, alPut(lex, sn, true))
			}
		} else if pairp(p) {
			if (symbolp(alHead(p)) &&
				(alEqual(stringDowncase(alStr(alHead(p))), "quote") ||
					alEqual(stringDowncase(alStr(alHead(p))), "__xa_vec_lit"))) {
				return xacMacPatLex(rem, lex)
			} else {
				return xacMacPatLex(xacMacPushAny(alTail(p), rem), lex)
			}
		} else {
			return xacMacPatLex(rem, lex)
		}
	}
}

// Shadowing set of one `match` clause pattern (bare top-level `else` binds nothing).
// local
func xacMacClausePatLex(pat any, lex XacStrSet) XacStrSet {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return lex
	} else {
		return xacMacPatLex([]any{pat}, lex)
	}
}

// Enqueue constructor heads appearing inside `match` patterns so top-level/module ADTs are tracked.
// local
func xacMacPushPatCtors(pstk []any, lex XacStrSet, stk []any) []any {
	if (pstk == nil) {
		return stk
	} else {
		p := alHead(pstk)
		rem := alTail(pstk)
		if (!pairp(p)) {
			return xacMacPushPatCtors(rem, lex, stk)
		} else {
			hd := alHead(p)
			if (!symbolp(hd)) {
				return xacMacPushPatCtors(rem, lex, stk)
			} else {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xacMacPushPatCtors(rem, lex, stk)
				} else if (alEqual(hn, "or") ||
					alEqual(hn, "cons") ||
					alEqual(hn, "list") ||
					alEqual(hn, "vec") ||
					alEqual(hn, "and") ||
					alEqual(hn, "as")) {
					return xacMacPushPatCtors(xacMacPushAny(alTail(p), rem), lex, stk)
				} else {
					return xacMacPushPatCtors(xacMacPushAny(alTail(p), rem), lex, alCons(alCons(hd, lex), stk))
				}
			}
		}
	}
}

// Enqueue `let`/`let*`/`par-let` binding RHSs and typed-binder type annotations, returning `(vec stk blex out)`.
// local
func xacMacScanLetBnds(bnds any, lex XacStrSet, blex XacStrSet, isSt bool, stk []any, out XacStrList) any {
	if (!pairp(bnds)) {
		return []any{stk, blex, out}
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) {
			lhs := alHead(b)
			s1 := alCons(alCons(alHead(alTail(b)), func() any { if alTruthy(isSt) { return blex }; return lex }()), stk)
			nb := xacMacBindOne(lhs, blex)
			out1 := func() any { if (pairp(lhs) && pairp(alTail(lhs))) { return xacMacAllSyms([]any{alTail(lhs)}, out) }; return out }()
			return xacMacScanLetBnds(alTail(bnds), lex, nb, isSt, s1, out1)
		} else {
			nb := xacMacBindOne(func() any { if pairp(b) { return alHead(b) }; return b }(), blex)
			return xacMacScanLetBnds(alTail(bnds), lex, nb, isSt, stk, out)
		}
	}
}

// Enqueue parameter type annotations and refinement predicates of a `def*` or `lambda` parameter list.
// local
func xacMacScanParamMeta(ps any, lex XacStrSet, stk []any, out XacStrList) struct{ Head []any; Tail XacStrList } {
	if (!pairp(ps)) {
		return alCons(stk, out)
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p))) {
			out1 := xacMacAllSyms([]any{alHead(alTail(p))}, out)
			stk1 := func() any { if pairp(alTail(alTail(p))) { return alCons(alCons(nth(2, p), lex), stk) }; return stk }()
			return xacMacScanParamMeta(alTail(ps), lex, stk1, out1)
		} else {
			return xacMacScanParamMeta(alTail(ps), lex, stk, out)
		}
	}
}

// Enqueue `case` clause bodies (skipping datum keys) for free-symbol scanning.
// local
func xacMacScanCaseCls(cls any, lex XacStrSet, stk []any) []any {
	if (!pairp(cls)) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xacMacScanCaseCls(alTail(cls), lex, xacMacPushLex(alTail(cl), lex, stk))
		} else {
			return xacMacScanCaseCls(alTail(cls), lex, stk)
		}
	}
}

// Enqueue `match`/`recv-match` pattern constructors, `:after` timeouts, and arm bodies with pattern vars shadowed.
// local
func xacMacScanMatchCls(cls any, isrecv bool, lex XacStrSet, stk []any) []any {
	if (!pairp(cls)) {
		return stk
	} else {
		cl := alHead(cls)
		if (!pairp(cl)) {
			return xacMacScanMatchCls(alTail(cls), isrecv, lex, stk)
		} else {
			pat := alHead(cl)
			crem := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
				pairp(alTail(pat))) {
				return xacMacScanMatchCls(
					alTail(cls),
					isrecv,
					lex,
					alCons(alCons(alHead(alTail(pat)), lex), xacMacPushLex(crem, lex, stk)),
				)
			} else {
				nlex := xacMacClausePatLex(pat, lex)
				stk1 := xacMacPushPatCtors([]any{pat}, lex, xacMacPushLex(crem, nlex, stk))
				return xacMacScanMatchCls(alTail(cls), isrecv, lex, stk1)
			}
		}
	}
}

// Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`, `case`).
// local
func xacMacScanEvalSyms(stk []any, out XacStrList) XacStrList {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		lex := alTail(it)
		if symbolp(e) {
			sn := stringDowncase(alStr(e))
			if alHas(lex, sn) {
				return xacMacScanEvalSyms(rem, out)
			} else {
				return xacMacScanEvalSyms(rem, alCons(sn, out))
			}
		} else if (!pairp(e)) {
			return xacMacScanEvalSyms(rem, out)
		} else if (!symbolp(alHead(e))) {
			return xacMacScanEvalSyms(xacMacPushLex(e, lex, rem), out)
		} else {
			hd := alHead(e)
			args := alTail(e)
			hn := stringDowncase(alStr(alHead(e)))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xacMacScanEvalSyms(rem, out)
			} else if (alEqual(hn, "quasiquote") && pairp(args) && (alTail(args) == nil)) {
				return xacMacScanEvalSyms(xacMacPushQqUnq([]any{alCons(alHead(args), 0)}, lex, rem), out)
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) && pairp(args)) {
				pr := xacMacScanLetBnds(alHead(args), lex, lex, alEqual(hn, "let*"), rem, out)
				return xacMacScanEvalSyms(xacMacPushLex(alTail(args), alAt(pr, 1), alAt(pr, 0)), alAt(pr, 2))
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) && pairp(args) && pairp(alTail(args))) {
				nlex := xacMacBindPs(alHead(args), lex)
				return xacMacScanEvalSyms(
					alCons(alCons(alHead(alTail(args)), lex), xacMacPushLex(alTail(alTail(args)), nlex, rem)),
					out,
				)
			} else if (alEqual(hn, "lambda") && pairp(args)) {
				nlex := xacMacBindPs(alHead(args), lex)
				pm := xacMacScanParamMeta(alHead(args), nlex, rem, out)
				aft0 := alTail(args)
				hasRet := alAnd(
					pairp(aft0),
					func() any {
						return alAnd(xacArrowSymP(alHead(aft0)), func() any { return pairp(alTail(aft0)) })
					},
				)
				out1 := func() any { if alTruthy(hasRet) { return xacMacAllSyms([]any{alHead(alTail(aft0))}, alTail(pm)) }; return alTail(pm) }()
				stk1 := func() any { if (alTruthy(hasRet) && pairp(alHead(alTail(aft0))) && pairp(alTail(alHead(alTail(aft0))))) { return alCons(alCons(alHead(alTail(alHead(alTail(aft0)))), alPut(nlex, "result", true)), alHead(pm)) }; return alHead(pm) }()
				aft1 := func() any { if alTruthy(hasRet) { return alTail(alTail(aft0)) }; return aft0 }()
				body := xacSkipCapSpec(aft1)
				return xacMacScanEvalSyms(xacMacPushLex(body, nlex, stk1), out1)
			} else if (alEqual(hn, "case") && pairp(args)) {
				return xacMacScanEvalSyms(
					alCons(alCons(alHead(args), lex), xacMacScanCaseCls(alTail(args), lex, rem)),
					out,
				)
			} else if (alEqual(hn, "match") && pairp(args)) {
				return xacMacScanEvalSyms(
					alCons(alCons(alHead(args), lex), xacMacScanMatchCls(alTail(args), nil, lex, rem)),
					out,
				)
			} else if alEqual(hn, "recv-match") {
				return xacMacScanEvalSyms(xacMacScanMatchCls(args, true, lex, rem), out)
			} else {
				return xacMacScanEvalSyms(alCons(alCons(hd, lex), xacMacPushLex(args, lex, rem)), out)
			}
		}
	}
}

// Add lowercased symbols from an `(export ...)` or `:only (...)` list into an `xac-StrSet`.
// local
func xacMacAddSymList(xs any, acc XacStrSet) XacStrSet {
	if (!pairp(xs)) {
		return acc
	} else {
		s := alHead(xs)
		return xacMacAddSymList(
			alTail(xs),
			func() any { if (symbolp(s) && (!(s == nil))) { return alPut(acc, stringDowncase(alStr(s)), true) }; return acc }(),
		)
	}
}

// Collect all names defined inside one module body (used for local def sets and `(export *)` resolution).
// local
func xacMacModDefSet(body any, defs XacStrSet, typs XacStrSet) struct{ Head XacStrSet; Tail XacStrSet } {
	if (!pairp(body)) {
		return alCons(defs, typs)
	} else {
		f := alHead(body)
		if ((!pairp(f)) || (!symbolp(alHead(f))) || (!pairp(alTail(f)))) {
			return xacMacModDefSet(alTail(body), defs, typs)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "defmacro")) {
				nm := xacMacroHdrName(alHead(alTail(f)))
				return xacMacModDefSet(
					alTail(body),
					func() any { if alTruthy(nm) { return alPut(defs, nm, true) }; return defs }(),
					typs,
				)
			} else if alEqual(hn, "type") {
				tn := xacMacroHdrName(alHead(alTail(f)))
				return xacMacModDefSet(
					alTail(body),
					func() any { if alTruthy(tn) { return alPut(defs, tn, true) }; return defs }(),
					func() any { if alTruthy(tn) { return alPut(typs, tn, true) }; return typs }(),
				)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				sn := xacMacroHdrName(alHead(alTail(f)))
				d1 := func() any { if alTruthy(sn) { return alPut(alPut(alPut(defs, sn, true), alCat("make-", sn), true), alCat(sn, "-p"), true) }; return defs }()
				d2 := func() any { if alTruthy(sn) { return alOr(xacMacroAddStructFields(sn, alTail(alTail(f)), d1), func() any { return d1 }) }; return d1 }()
				return xacMacModDefSet(
					alTail(body),
					d2,
					func() any { if alTruthy(sn) { return alPut(typs, sn, true) }; return typs }(),
				)
			} else if alEqual(hn, "data") {
				dn := xacMacroHdrName(alHead(alTail(f)))
				d1 := func() any { if alTruthy(dn) { return alPut(alPut(defs, dn, true), alCat(dn, "-p"), true) }; return defs }()
				pr := func() any { if alTruthy(dn) { return xacMacroAddDataVarsEx(alTail(alTail(f)), d1, map[any]any{}) }; return nil }()
				d2 := func() any { if alTruthy(pr) { return alHead(pr) }; return d1 }()
				return xacMacModDefSet(
					alTail(body),
					d2,
					func() any { if alTruthy(dn) { return alPut(typs, dn, true) }; return typs }(),
				)
			} else if alEqual(hn, "trait") {
				tn := xacMacroHdrName(alHead(alTail(f)))
				d1 := func() any { if alTruthy(tn) { return alPut(defs, tn, true) }; return defs }()
				d2 := func() any { if alTruthy(tn) { return alOr(xacMacroAddTraitMethods(alTail(alTail(f)), d1), func() any { return d1 }) }; return d1 }()
				return xacMacModDefSet(alTail(body), d2, typs)
			} else {
				return xacMacModDefSet(alTail(body), defs, typs)
			}
		}
	}
}

// Collect exported names of a dependency `(module dname ...)` form into an `xac-StrSet`.
// local
func xacMacModExports(body any, allDefs XacStrSet, exps XacStrSet) XacStrSet {
	if (!pairp(body)) {
		return exps
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "export")) {
			syms := alTail(f)
			if (pairp(syms) && symbolp(alHead(syms)) && alEqual(alStr(alHead(syms)), "*")) {
				return allDefs
			} else {
				return xacMacModExports(alTail(body), allDefs, xacMacAddSymList(syms, exps))
			}
		} else {
			return xacMacModExports(alTail(body), allDefs, exps)
		}
	}
}

// Check whether an `(import mod ...)` clause is unqualified (no `:as`), returning `(cons t only-list-or-nil)` or `nil`.
// local
func xacMacUnqualImpOpts(opts any, only any) any {
	if (opts == nil) {
		return alCons(true, only)
	} else if (!pairp(opts)) {
		return nil
	} else if (!symbolp(alHead(opts))) {
		return nil
	} else {
		k := stringDowncase(alStr(alHead(opts)))
		if alEqual(k, ":as") {
			return nil
		} else if (alEqual(k, ":only") && pairp(alTail(opts))) {
			return xacMacUnqualImpOpts(alTail(alTail(opts)), alHead(alTail(opts)))
		} else {
			return nil
		}
	}
}

// Put every key from `src` into `dst`.
// local
func xacMacUnionSet(ks XacStrList, dst XacStrSet) XacStrSet {
	if (ks == nil) {
		return dst
	} else {
		return xacMacUnionSet(alTail(ks), alPut(dst, alHead(ks), true))
	}
}

// Index struct generated accessors/updaters into `vmap` pointing to the defining `struct` form.
// local
func xacMacPutStructVmap(sname string, stk []any, f any, vmap map[string]any) map[string]any {
	if (stk == nil) {
		return vmap
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xacMacPutStructVmap(sname, rem, f, vmap)
		} else if symbolp(x) {
			fn := stringDowncase(alStr(x))
			return xacMacPutStructVmap(
				sname,
				rem,
				f,
				alPut(alPut(vmap, alCat(sname, "-", fn), f), alCat(sname, "-with-", fn), f),
			)
		} else if pairp(x) {
			return xacMacPutStructVmap(sname, alCons(alHead(x), alCons(alTail(x), rem)), f, vmap)
		} else {
			return xacMacPutStructVmap(sname, rem, f, vmap)
		}
	}
}

// Index data variant constructors/predicates into `vmap` pointing to the defining `data` form.
// local
func xacMacPutDataVmap(vars any, f any, vmap map[string]any) map[string]any {
	if (!pairp(vars)) {
		return vmap
	} else {
		v := alHead(vars)
		vs := func() any { if pairp(v) { return alHead(v) }; return v }()
		v1 := func() any {
			if (symbolp(vs) && (!(vs == nil))) {
				vn := stringDowncase(alStr(vs))
				return alPut(alPut(vmap, vn, f), alCat(vn, "-p"), f)
			} else {
				return vmap
			}
		}()
		return xacMacPutDataVmap(alTail(vars), f, v1)
	}
}

// Index target module macros, local+imported defs, pure helper value map, and type map in one body pass.
// local
func xacMacIndexTarget(body any, depExps map[string]XacStrSet, macs []any, mset XacStrSet, defs XacStrSet, vmap map[string]any, tmap map[string]any) any {
	if (!pairp(body)) {
		return []any{reverse(macs), mset, defs, vmap, tmap}
	} else {
		f := alHead(body)
		if ((!pairp(f)) || (!symbolp(alHead(f))) || (!pairp(alTail(f)))) {
			return xacMacIndexTarget(alTail(body), depExps, macs, mset, defs, vmap, tmap)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "defmacro") {
				mn := xacMacroHdrName(alHead(alTail(f)))
				return xacMacIndexTarget(
					alTail(body),
					depExps,
					alCons(f, macs),
					func() any { if alTruthy(mn) { return alPut(mset, mn, true) }; return mset }(),
					func() any { if alTruthy(mn) { return alPut(defs, mn, true) }; return defs }(),
					vmap,
					tmap,
				)
			} else if alEqual(hn, "import") {
				dn := func() any { if symbolp(alHead(alTail(f))) { return stringDowncase(alStr(alHead(alTail(f)))) }; return nil }()
				uo := func() any { if alTruthy(dn) { return xacMacUnqualImpOpts(alTail(alTail(f)), nil) }; return nil }()
				defs1 := func() any {
					if (uo == nil) {
						return defs
					} else if (!(alTail(uo) == nil)) {
						return xacMacAddSymList(alTail(uo), defs)
					} else if (alTruthy(dn) && alHas(depExps, dn)) {
						return xacMacUnionSet(mapKeys(alGet(depExps, dn)), defs)
					} else {
						return defs
					}
				}()
				return xacMacIndexTarget(alTail(body), depExps, macs, mset, defs1, vmap, tmap)
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				nm := xacMacroHdrName(alHead(alTail(f)))
				return xacMacIndexTarget(
					alTail(body),
					depExps,
					macs,
					mset,
					func() any { if alTruthy(nm) { return alPut(defs, nm, true) }; return defs }(),
					func() any { if (alTruthy(nm) && (xacProperListLenLoop(f, 0) >= 4)) { return alPut(vmap, nm, f) }; return vmap }(),
					tmap,
				)
			} else if alEqual(hn, "type") {
				tn := xacMacroHdrName(alHead(alTail(f)))
				return xacMacIndexTarget(
					alTail(body),
					depExps,
					macs,
					mset,
					func() any { if alTruthy(tn) { return alPut(defs, tn, true) }; return defs }(),
					vmap,
					func() any { if alTruthy(tn) { return alPut(tmap, tn, f) }; return tmap }(),
				)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				sn := xacMacroHdrName(alHead(alTail(f)))
				d1 := func() any { if alTruthy(sn) { return alPut(alPut(alPut(defs, sn, true), alCat("make-", sn), true), alCat(sn, "-p"), true) }; return defs }()
				d2 := func() any { if alTruthy(sn) { return alOr(xacMacroAddStructFields(sn, alTail(alTail(f)), d1), func() any { return d1 }) }; return d1 }()
				v1 := func() any {
					if alTruthy(sn) {
						return xacMacPutStructVmap(
							sn,
							alTail(alTail(f)),
							f,
							alPut(alPut(vmap, alCat("make-", sn), f), alCat(sn, "-p"), f),
						)
					} else {
						return vmap
					}
				}()
				return xacMacIndexTarget(
					alTail(body),
					depExps,
					macs,
					mset,
					d2,
					v1,
					func() any { if alTruthy(sn) { return alPut(tmap, sn, f) }; return tmap }(),
				)
			} else if alEqual(hn, "data") {
				dn := xacMacroHdrName(alHead(alTail(f)))
				d1 := func() any { if alTruthy(dn) { return alPut(alPut(defs, dn, true), alCat(dn, "-p"), true) }; return defs }()
				pr := func() any { if alTruthy(dn) { return xacMacroAddDataVarsEx(alTail(alTail(f)), d1, map[any]any{}) }; return nil }()
				d2 := func() any { if alTruthy(pr) { return alHead(pr) }; return d1 }()
				v1 := func() any { if alTruthy(dn) { return xacMacPutDataVmap(alTail(alTail(f)), f, alPut(vmap, alCat(dn, "-p"), f)) }; return vmap }()
				return xacMacIndexTarget(
					alTail(body),
					depExps,
					macs,
					mset,
					d2,
					v1,
					func() any { if alTruthy(dn) { return alPut(tmap, dn, f) }; return tmap }(),
				)
			} else if alEqual(hn, "trait") {
				tn := xacMacroHdrName(alHead(alTail(f)))
				d1 := func() any { if alTruthy(tn) { return alPut(defs, tn, true) }; return defs }()
				d2 := func() any { if alTruthy(tn) { return alOr(xacMacroAddTraitMethods(alTail(alTail(f)), d1), func() any { return d1 }) }; return d1 }()
				return xacMacIndexTarget(alTail(body), depExps, macs, mset, d2, vmap, tmap)
			} else {
				return xacMacIndexTarget(alTail(body), depExps, macs, mset, defs, vmap, tmap)
			}
		}
	}
}

// Collect symbols from `all-s` that appear in `vmap` (ADT constructors) or `tmap` (local types).
// local
func xacMacFilterLocalRefs(allS XacStrList, vmap map[string]any, tmap map[string]any, acc XacStrList) XacStrList {
	if (allS == nil) {
		return acc
	} else {
		nm := alHead(allS)
		if (alHas(tmap, nm) ||
			(alHas(vmap, nm) &&
				alTruthy(func() any {
					hf := alGet(vmap, nm)
					return (pairp(hf) && symbolp(alHead(hf)) && alEqual(stringDowncase(alStr(alHead(hf))), "data"))
				}()))) {
			return xacMacFilterLocalRefs(alTail(allS), vmap, tmap, alCons(nm, acc))
		} else {
			return xacMacFilterLocalRefs(alTail(allS), vmap, tmap, acc)
		}
	}
}

// Test whether any symbol in `xs` is present in `sset`.
// local
func xacMacAnyInSetP(xs XacStrList, sset XacStrSet) bool {
	if (xs == nil) {
		return nil
	} else if alHas(sset, alHead(xs)) {
		return true
	} else {
		return xacMacAnyInSetP(alTail(xs), sset)
	}
}

// Check whether any `defmacro` in `macs` is multi-wave (evaluates another module macro or mentions `defmacro`).
// local
func xacMacAnyMultiWaveP(macs []any, mset XacStrSet) bool {
	if (macs == nil) {
		return nil
	} else {
		mf := alHead(macs)
		if (xacProperListLenLoop(mf, 0) < 4) {
			return true
		} else {
			ps := nth(2, mf)
			body := alTail(alTail(alTail(mf)))
			mlex := xacMacBindPs(ps, map[any]any{})
			esyms := xacMacScanEvalSyms(xacMacPushLex(body, mlex, nil), nil)
			allS := xacMacAllSyms([]any{body}, nil)
			if (alTruthy(xacMacAnyInSetP(esyms, mset)) || alTruthy(xacStrListContainsP(allS, "defmacro"))) {
				return true
			} else {
				return xacMacAnyMultiWaveP(alTail(macs), mset)
			}
		}
	}
}

// Extract all compile-time referenced symbols (evaluated body, param/return types & refinements) of a module helper form.
// When `multi-wave` is true, include all symbols in the helper body so quoted Wave-2 code cannot bypass conflict checks.
// local
func xacMacHelperSyms(hf any, vmap map[string]any, tmap map[string]any, multiWave bool) XacStrList {
	hhd := stringDowncase(alStr(alHead(hf)))
	if (alEqual(hhd, "struct") ||
		alEqual(hhd, "defstruct") ||
		alEqual(hhd, "data") ||
		alEqual(hhd, "type")) {
		return xacMacAllSyms([]any{alTail(alTail(hf))}, nil)
	} else if ((alEqual(hhd, "def") ||
			alEqual(hhd, "defun") ||
			alEqual(hhd, "def-") ||
			alEqual(hhd, "defun-local")) &&
		(xacProperListLenLoop(hf, 0) >= 4)) {
		ps := nth(2, hf)
		hlex := xacMacBindPs(ps, map[any]any{})
		pm := xacMacScanParamMeta(ps, hlex, nil, nil)
		rest0 := alTail(alTail(alTail(hf)))
		hasRet := alAnd(
			pairp(rest0),
			func() any {
				return alAnd(xacArrowSymP(alHead(rest0)), func() any { return pairp(alTail(rest0)) })
			},
		)
		out1 := func() any { if alTruthy(hasRet) { return xacMacAllSyms([]any{alHead(alTail(rest0))}, alTail(pm)) }; return alTail(pm) }()
		stk1 := func() any { if (alTruthy(hasRet) && pairp(alHead(alTail(rest0))) && pairp(alTail(alHead(alTail(rest0))))) { return alCons(alCons(alHead(alTail(alHead(alTail(rest0)))), alPut(hlex, "result", true)), alHead(pm)) }; return alHead(pm) }()
		rest1 := func() any { if alTruthy(hasRet) { return alTail(alTail(rest0)) }; return rest0 }()
		hbody := xacSkipCapSpec(rest1)
		es := xacMacScanEvalSyms(xacMacPushLex(hbody, hlex, stk1), out1)
		allB := xacMacAllSyms([]any{hbody}, nil)
		if alTruthy(multiWave) {
			return append(allB, es)
		} else {
			return xacMacFilterLocalRefs(allB, vmap, tmap, es)
		}
	} else {
		return nil
	}
}

// Collect initial compile-time symbol roots from all `defmacro` bodies in `macs`.
// local
func xacMacMacroRoots(macs []any, vmap map[string]any, tmap map[string]any, multiWave bool, acc XacStrList) XacStrList {
	if (macs == nil) {
		return acc
	} else {
		mf := alHead(macs)
		if (xacProperListLenLoop(mf, 0) < 4) {
			return xacMacMacroRoots(alTail(macs), vmap, tmap, multiWave, xacMacAllSyms([]any{mf}, acc))
		} else {
			ps := nth(2, mf)
			body := alTail(alTail(alTail(mf)))
			mlex := xacMacBindPs(ps, map[any]any{})
			esyms := xacMacScanEvalSyms(xacMacPushLex(body, mlex, nil), nil)
			allS := xacMacAllSyms([]any{body}, nil)
			acc1 := func() any { if alTruthy(multiWave) { return append(allS, acc) }; return xacMacFilterLocalRefs(allS, vmap, tmap, append(esyms, acc)) }()
			return xacMacMacroRoots(alTail(macs), vmap, tmap, multiWave, acc1)
		}
	}
}

// Follow reachable module-internal macro helpers and return true iff any genuinely free compile-time symbol hits
// `amb-all`; if a reachable helper calls another module macro (indirect multi-wave), restart conservatively.
// local
func xacMacReachConflictLoop(todo XacStrList, macs []any, mset XacStrSet, mDefs XacStrSet, vmap map[string]any, tmap map[string]any, ambAll XacStrSet, multiWave bool, seen XacStrSet) bool {
	if (todo == nil) {
		return nil
	} else {
		nm := alHead(todo)
		rem := alTail(todo)
		if ((stringFind(nm, "/", 0) >= 0) || alHas(seen, nm)) {
			return xacMacReachConflictLoop(rem, macs, mset, mDefs, vmap, tmap, ambAll, multiWave, seen)
		} else if ((!alTruthy(multiWave)) && alHas(mset, nm)) {
			return xacMacReachConflictLoop(
				xacMacMacroRoots(macs, vmap, tmap, true, nil),
				macs,
				mset,
				mDefs,
				vmap,
				tmap,
				ambAll,
				true,
				map[any]any{},
			)
		} else if (!(alHas(mDefs, nm))) {
			if alHas(ambAll, nm) {
				return true
			} else {
				return xacMacReachConflictLoop(
					rem,
					macs,
					mset,
					mDefs,
					vmap,
					tmap,
					ambAll,
					multiWave,
					alPut(seen, nm, true),
				)
			}
		} else {
			s1 := alPut(seen, nm, true)
			t1 := func() any { if alHas(vmap, nm) { return append(xacMacHelperSyms(alGet(vmap, nm), vmap, tmap, multiWave), rem) }; return rem }()
			t2 := func() any { if alHas(tmap, nm) { return append(xacMacHelperSyms(alGet(tmap, nm), vmap, tmap, multiWave), t1) }; return t1 }()
			return xacMacReachConflictLoop(t2, macs, mset, mDefs, vmap, tmap, ambAll, multiWave, s1)
		}
	}
}

// Check whether any `(struct ...)`/`(defstruct ...)` field spec in `body` references an ambient type not defined locally.
// local
func xacMacStructTypeConflictP(body any, localTyps XacStrSet, ambTyps XacStrSet) bool {
	if (!pairp(body)) {
		return nil
	} else {
		f := alHead(body)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alTruthy(func() any {
				hn := stringDowncase(alStr(alHead(f)))
				return (alEqual(hn, "struct") || alEqual(hn, "defstruct"))
			}()) &&
			pairp(alTail(f))) {
			syms := xacMacAllSyms([]any{alTail(alTail(f))}, nil)
			if alTruthy(xacMacAnyOutsideP(syms, localTyps, ambTyps)) {
				return true
			} else {
				return xacMacStructTypeConflictP(alTail(body), localTyps, ambTyps)
			}
		} else {
			return xacMacStructTypeConflictP(alTail(body), localTyps, ambTyps)
		}
	}
}

// Return true iff any symbol in `syms` is in `target` and NOT in `local`.
// local
func xacMacAnyOutsideP(syms XacStrList, local XacStrSet, target XacStrSet) bool {
	if (syms == nil) {
		return nil
	} else {
		s := alHead(syms)
		if (alHas(target, s) && (!(alHas(local, s)))) {
			return true
		} else {
			return xacMacAnyOutsideP(alTail(syms), local, target)
		}
	}
}

// Check whether any `match`/`recv-match` pattern in `stk` mentions an ambient nullary ADT variant not defined in `m-defs`.
// local
func xacMacMatchNullaryConflictP(stk []any, mDefs XacStrSet, ambNulls XacStrSet) bool {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (!pairp(x)) {
			return xacMacMatchNullaryConflictP(rem, mDefs, ambNulls)
		} else {
			hd := alHead(x)
			if (symbolp(hd) &&
				alTruthy(func() any {
					hn := stringDowncase(alStr(hd))
					return (alEqual(hn, "match") || alEqual(hn, "recv-match"))
				}())) {
				cls := func() any { if alEqual(stringDowncase(alStr(hd)), "match") { return func() any { if pairp(alTail(x)) { return alTail(alTail(x)) }; return nil }() }; return alTail(x) }()
				if alTruthy(xacMacMatchClsNullaryP(cls, mDefs, ambNulls)) {
					return true
				} else {
					return xacMacMatchNullaryConflictP(xacMacPushAny(alTail(x), rem), mDefs, ambNulls)
				}
			} else {
				return xacMacMatchNullaryConflictP(alCons(hd, alCons(alTail(x), rem)), mDefs, ambNulls)
			}
		}
	}
}

// Check clause heads of one `match`/`recv-match` against `amb-nulls` (ignoring local defs).
// local
func xacMacMatchClsNullaryP(cls any, mDefs XacStrSet, ambNulls XacStrSet) bool {
	if (!pairp(cls)) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) &&
			alTruthy(xacMacAnyOutsideP(xacMacAllSyms([]any{alHead(cl)}, nil), mDefs, ambNulls))) {
			return true
		} else {
			return xacMacMatchClsNullaryP(alTail(cls), mDefs, ambNulls)
		}
	}
}

// Validate `(dep_1 ... dep_k target)`, check ambient type conflicts on deps, and collect `dep-exps`; returns `(cons target dep-exps)` or `nil`.
// local
func xacMacScanInputMods(forms any, ambTyps XacStrSet, depExps map[string]XacStrSet) any {
	if (!pairp(forms)) {
		return nil
	} else {
		m := alHead(forms)
		rest := alTail(forms)
		if ((!pairp(m)) ||
			(!symbolp(alHead(m))) ||
			(!(alEqual(stringDowncase(alStr(alHead(m))), "module"))) ||
			(!pairp(alTail(m))) ||
			(!symbolp(alHead(alTail(m))))) {
			return nil
		} else {
			body := alTail(alTail(m))
			dt := xacMacModDefSet(body, map[any]any{}, map[any]any{})
			if ((alLen(ambTyps) > 0) && alTruthy(xacMacStructTypeConflictP(body, alTail(dt), ambTyps))) {
				return nil
			} else if (rest == nil) {
				return alCons(m, depExps)
			} else {
				dname := stringDowncase(alStr(alHead(alTail(m))))
				exps := xacMacModExports(body, alHead(dt), map[any]any{})
				return xacMacScanInputMods(rest, ambTyps, alPut(depExps, dname, exps))
			}
		}
	}
}

// Return true if `input` fails to parse or its compile-time macro scope, struct field types, or match patterns
// can observe any ambient top-level declaration in `amb = (vec amb-all amb-types amb-nullaries)`.
// local
func xacMacroInputConflictsP(input string, amb any) bool {
	ambAll := alAt(amb, 0)
	ambTyps := alAt(amb, 1)
	ambNulls := alAt(amb, 2)
	if (alLen(ambAll) == 0) {
		return nil
	} else {
		r := xacParseLisp(input)
		if (!alTruthy(alHead(r))) {
			return true
		} else {
			scanned := xacMacScanInputMods(alTail(r), ambTyps, map[any]any{})
			if (scanned == nil) {
				return true
			} else {
				target := alHead(scanned)
				depExps := alTail(scanned)
				body := alTail(alTail(target))
				idx := xacMacIndexTarget(
					body,
					depExps,
					nil,
					map[any]any{},
					map[any]any{},
					map[any]any{},
					map[any]any{},
				)
				macs := alAt(idx, 0)
				mset := alAt(idx, 1)
				mDefs := alAt(idx, 2)
				vmap := alAt(idx, 3)
				tmap := alAt(idx, 4)
				return alOr(
					alAnd(
						(alLen(ambNulls) > 0),
						func() any {
							return xacMacMatchNullaryConflictP(body, mDefs, ambNulls)
						},
					),
					func() any {
						return func() any {
							mw := xacMacAnyMultiWaveP(macs, mset)
							roots := xacMacMacroRoots(macs, vmap, tmap, mw, nil)
							return xacMacReachConflictLoop(roots, macs, mset, mDefs, vmap, tmap, ambAll, mw, map[any]any{})
						}()
					},
				)
			}
		}
	}
}

// Order a target's clean dependency closure by its own imports, independent of the caller's DFS order.
// Pending names visit dependencies; pending source pairs finish visits. Ambient-bypassed deps return `'conflict`.
// local
func xacMacroDepsLoop(pending []any, cleanDeps map[string]any, conflictDeps XacStrSet, seen XacStrSet, acc []XacStrPair) XacTagged[any] {
	if (pending == nil) {
		return alCons(alSym("ok"), reverse(acc))
	} else {
		item := alHead(pending)
		rest := alTail(pending)
		if pairp(item) {
			return xacMacroDepsLoop(rest, cleanDeps, conflictDeps, seen, alCons(item, acc))
		} else if alHas(seen, item) {
			return xacMacroDepsLoop(rest, cleanDeps, conflictDeps, seen, acc)
		} else if alHas(conflictDeps, item) {
			return alCons(alSym("conflict"), nil)
		} else if alHas(cleanDeps, item) {
			dep := alGet(cleanDeps, item)
			return xacMacroDepsLoop(
				append(alAt(dep, 1), alCons(alAt(dep, 0), rest)),
				cleanDeps,
				conflictDeps,
				alPut(seen, item, true),
				acc,
			)
		} else {
			return alCons(alSym("miss"), nil)
		}
	}
}

// Build the exact compiler input, return `'conflict` if a dependency was bypassed for caller shadowing, or `nil` if uncached.
// local
func xacMacroModuleInput(part any, cleanDeps map[string]any, conflictDeps XacStrSet) any {
	if alTruthy(alAt(part, 3)) {
		imports := alAt(part, 2)
		pair := alAt(part, 0)
		if (imports == nil) {
			return alTail(pair)
		} else {
			deps := xacMacroDepsLoop(imports, cleanDeps, conflictDeps, map[any]any{}, nil)
			if alEq(alHead(deps), alSym("ok")) {
				return xacConcatPairContentsLoop(append(alTail(deps), []any{pair}), nil)
			} else if alEq(alHead(deps), alSym("conflict")) {
				return alSym("conflict")
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Only a single macro-free module with the target name can replace one source pair in the bundle.
// local
func xacMacroModuleOutputP(out string, name string) bool {
	return alAnd(
		(!alTruthy(xacMayHaveDefmacroP(out))),
		func() any {
			return func() any {
				r := xacParseLisp(out)
				forms := alTail(r)
				form := func() any { if pairp(forms) { return alHead(forms) }; return nil }()
				return alAnd(
					alHead(r),
					func() any {
						return (pairp(form) &&
							(alTail(forms) == nil) &&
							alEq(alHead(form), alSym("module")) &&
							pairp(alTail(form)) &&
							symbolp(alHead(alTail(form))) &&
							alEqual(alStr(alHead(alTail(form))), name) &&
							(xacProperListLenLoop(form, 0) >= 2))
					},
				)
			}()
		},
	)
}

// Cache only the expanded target. Keep its raw text when the closure is incomplete or expansion is rejected.
// local
// !caps: (!fs !exec !try)
func xacMacroModule(runner any, ctx any, src string, input any, name string) string {
	entry := func() any { if alTruthy(input) { return xacMacroEntry(ctx, "mod", xacMacroKey(ctx, "mod", input)) }; return nil }()
	hit := func() any { if alTruthy(entry) { return xacMacroRead(entry) }; return nil }()
	if stringp(hit) {
		return hit
	} else {
		skip := xacMacroEntry(
			ctx,
			"skip",
			xacMacroKey(ctx, "skip", func() any { if alTruthy(input) { return input }; return src }()),
		)
		if alEqual(xacMacroRead(skip), "skip") {
			return src
		} else if (input == nil) {
			xacMacroPublish(ctx, skip, "skip")
			return src
		} else {
			r := xacMacroRunSnapshot(runner, "xa-expand-module-private-macros-source", input)
			rc := nth(0, r)
			out := nth(1, r)
			if ((rc == 0) && alTruthy(xacMacroModuleOutputP(out, name))) {
				xacMacroPublish(ctx, entry, out)
				return out
			} else {
				msg := alCat(out, nth(2, r))
				if ((rc == 0) ||
					(stringFind(msg, "NOT_PRIVATE_MODULE:", 0) >= 0) ||
					(stringFind(msg, "Unknown exported function", 0) >= 0)) {
					xacMacroPublish(ctx, skip, "skip")
				}
				return src
			}
		}
	}
}

// Preserve bundle order and index preceding macro-free modules, bypassing Tier 1 without publishing `skip_` when
// caller top-level names overlap free compile-time references of the target's macros or its type/pattern scopes.
// local
// !caps: (!fs !exec !try)
func xacMacroModulesLoop(runner any, ctx any, parts []any, amb any, cleanDeps map[string]any, conflictDeps XacStrSet, acc []XacStrPair) []XacStrPair {
	part := alHead(parts)
	item := alAt(part, 0)
	if (alTail(parts) == nil) {
		return reverse(alCons(item, acc))
	} else {
		src := alTail(item)
		hasMac := xacMayHaveDefmacroP(src)
		input := func() any { if alTruthy(hasMac) { return xacMacroModuleInput(part, cleanDeps, conflictDeps) }; return nil }()
		conflict := alAnd(
			hasMac,
			func() any {
				return alOr(
					alEq(input, alSym("conflict")),
					func() any {
						return alAnd(stringp(input), func() any { return xacMacroInputConflictsP(input, amb) })
					},
				)
			},
		)
		next := func() any {
			if (!alTruthy(hasMac)) {
				return item
			} else if alTruthy(conflict) {
				return item
			} else {
				return alCons(alHead(item), xacMacroModule(runner, ctx, src, input, alAt(part, 1)))
			}
		}()
		cdeps := func() any { if (alTruthy(conflict) && stringp(alAt(part, 1))) { return alPut(conflictDeps, alAt(part, 1), true) }; return conflictDeps }()
		clean := func() any { if (alTruthy(alAt(part, 3)) && (xacMayHaveDefmacroP(alTail(next)) == nil)) { return alPut(cleanDeps, alAt(part, 1), []any{next, alAt(part, 2)}) }; return cleanDeps }()
		return xacMacroModulesLoop(runner, ctx, alTail(parts), amb, clean, cdeps, alCons(next, acc))
	}
}

// Materialize imports and carry one cache context through both expansion tiers.
// local
// !caps: (!fs !exec !try)
func xacPrepareBundledFileEx(opts XacOpts, entryPath string, libOk bool, selfDir string, runner any) XacTagged[any] {
	dres := xacResolveEntryDepsInfo(opts, entryPath, libOk)
	if alEq(alHead(dres), alSym("err")) {
		return dres
	} else if alEq(alHead(dres), alSym("direct")) {
		return alCons(alSym("direct"), entryPath)
	} else {
		resolved := alTail(dres)
		pairs := xacDepSourcePairs(resolved, nil)
		macRunner := func() any {
			if (alTruthy(xacMacroCacheEnabledP(opts)) && alTruthy(xacMacroPairsP(pairs))) {
				if alTruthy(runner) {
					return runner
				} else {
					r := xacResolveCompiler(opts, selfDir)
					if alTruthy(alHead(r)) {
						return alCons(nil, alTail(r))
					} else {
						return nil
					}
				}
			} else {
				return nil
			}
		}()
		ctx := func() any { if alTruthy(macRunner) { return xacMacroContext(opts, alTail(macRunner)) }; return nil }()
		amb := func() any { if alTruthy(ctx) { return xacMacroAmbientScope(resolved, map[any]any{}, map[any]any{}, map[any]any{}) }; return nil }()
		parts := func() any { if alTruthy(amb) { return xacMacroModulesLoop(macRunner, ctx, resolved, amb, map[any]any{}, map[any]any{}, nil) }; return pairs }()
		src := xacConcatPairContentsLoop(parts, nil)
		return xacLetOkWith(
			e(alCons(alSym("err"), e)),
			stage(xacStageSource(src))(),
			alCons(alSym("bundled"), alCons([]any{stage, ctx, macRunner}, alTail(stage))),
		)
	}
}

// Return a self-contained entry directly or snapshot resolved imports for source tooling.
// !caps: (!fs !exec !try)
func xacPrepareBundledFile(opts XacOpts, entryPath string, selfDir string) XacTagged[any] {
	return xacPrepareBundledFileEx(opts, entryPath, nil, selfDir, nil)
}

// Release only the staging snapshot, not the cache context or any of its entries.
// !caps: (!fs !exec !try)
func xacCleanupBundle(bpair any) any {
	if alTruthy(bpair) {
		return xacCleanupSourceStage(alAt(alHead(bpair), 0))
	} else {
		return nil
	}
}

// Return the length of a proper list, or -1 if the list is dotted/improper.
func xacProperListLenLoop(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xacProperListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Test whether an AST node is a symbol beginning with '!' (capability annotation).
func xacBangSymP(x any) bool {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return ((alLen(s) > 0) && (alAt(s, 0) == 33))
			}()
		},
	)
}

// Lowercase a symbol name and strip a leading '!' if present.
func xacUnbangStr(sym AlSym) string {
	s := stringDowncase(alStr(sym))
	if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
		return alSub(s, 1, alLen(s))
	} else {
		return s
	}
}

// Test whether an AST node is the return-type arrow symbol '->'.
func xacArrowSymP(x any) bool {
	return (symbolp(x) && alEqual(stringDowncase(alStr(x)), "->"))
}

// Check whether a lowercased capability name (including 'dyn') is recognized in function signatures.
func xacValidCapNameP(low string) bool {
	return (alEqual(low, "io") ||
		alEqual(low, "fs-ro") ||
		alEqual(low, "fs-rw") ||
		alEqual(low, "fs") ||
		alEqual(low, "net") ||
		alEqual(low, "exec") ||
		alEqual(low, "actors") ||
		alEqual(low, "jit") ||
		alEqual(low, "try") ||
		alEqual(low, "dyn"))
}

// Check whether an AST node is a valid '!cap' capability symbol.
func xacValidCapSymP(x any) bool {
	return alAnd(xacBangSymP(x), func() any { return xacValidCapNameP(xacUnbangStr(x)) })
}

// Check whether an AST node is a non-empty proper list of valid '!cap' capability symbols.
func xacValidCapListP(xs any) bool {
	if ((xs == nil) || (!pairp(xs))) {
		return nil
	} else if (alTail(xs) == nil) {
		return xacValidCapSymP(alHead(xs))
	} else {
		return alAnd(xacValidCapSymP(alHead(xs)), func() any { return xacValidCapListP(alTail(xs)) })
	}
}

// Test whether an AST node is a valid capability annotation (single '!cap' or list of them).
func xacCapFormP(x any) bool {
	return alOr(xacValidCapSymP(x), func() any { return xacValidCapListP(x) })
}

// Skip an optional leading capability annotation before a function's contract/body forms.
func xacSkipCapSpec(forms any) any {
	if (pairp(forms) && alTruthy(xacCapFormP(alHead(forms))) && pairp(alTail(forms))) {
		return alTail(forms)
	} else {
		return forms
	}
}

// Check whether a symbol names a built-in primitive or container type in contract/refinement scanning.
func xacKnownPrimTypeP(sym any) bool {
	if (!symbolp(sym)) {
		return nil
	} else {
		s := xacUnbangStr(sym)
		return (alEqual(s, "i64") ||
			alEqual(s, "int") ||
			alEqual(s, "fixnum") ||
			alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "sym") ||
			alEqual(s, "symbol") ||
			alEqual(s, "slice") ||
			alEqual(s, "f64-vec") ||
			alEqual(s, "i64-vec") ||
			alEqual(s, "f32-vec") ||
			alEqual(s, "i32-vec") ||
			alEqual(s, "u8-vec") ||
			alEqual(s, "vec") ||
			alEqual(s, "vector") ||
			alEqual(s, "pvec") ||
			alEqual(s, "map") ||
			alEqual(s, "pid") ||
			alEqual(s, "any") ||
			alEqual(s, "val") ||
			alEqual(s, "list") ||
			alEqual(s, "pair") ||
			alEqual(s, "fn") ||
			alEqual(s, "function") ||
			alEqual(s, "values") ||
			alEqual(s, "struct") ||
			alEqual(s, "future"))
	}
}

// Count the number of type parameters declared on a struct or ADT header form.
func xacTparamCnt(hdr any) int64 {
	if symbolp(hdr) {
		return 0
	} else if (pairp(hdr) && symbolp(alHead(hdr)) && pairp(alTail(hdr))) {
		n := xacProperListLenLoop(alTail(hdr), 0)
		if (n > 0) {
			return n
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Extract the lowercased type name from a struct/data header symbol or parameterized list.
func xacTypeHdrName(hdr any) any {
	if symbolp(hdr) {
		return stringDowncase(alStr(hdr))
	} else if (pairp(hdr) && symbolp(alHead(hdr))) {
		return stringDowncase(alStr(alHead(hdr)))
	} else {
		return nil
	}
}

// Find the index of the final '/' byte in a string, scanning forward.
func xacLastSlashIdx(s string, i int64, last int64) int64 {
	if (i >= alLen(s)) {
		return last
	} else {
		return xacLastSlashIdx(
			s,
			alWrap((i + 1)),
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Parse optional :as alias and :only symbol-list clauses from an (import ...) form.
func xacParseImpAliasOnly(opts any, alias any, onlys []any, hasOnly bool) []any {
	if (opts == nil) {
		return []any{alias, onlys, hasOnly}
	} else if (!pairp(opts)) {
		return []any{alias, onlys, hasOnly}
	} else {
		kw := alHead(opts)
		if (symbolp(kw) && pairp(alTail(opts))) {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				al := func() any { if symbolp(alHead(alTail(opts))) { return stringDowncase(alStr(alHead(alTail(opts)))) }; return alias }()
				return xacParseImpAliasOnly(alTail(alTail(opts)), al, onlys, hasOnly)
			} else if alEqual(ks, ":only") {
				ol := func() any { if (xacProperListLenLoop(alHead(alTail(opts)), 0) >= 0) { return alHead(alTail(opts)) }; return onlys }()
				return xacParseImpAliasOnly(alTail(alTail(opts)), alias, ol, true)
			} else {
				return []any{alias, onlys, hasOnly}
			}
		} else {
			return []any{alias, onlys, hasOnly}
		}
	}
}

// Bind imported module type arities into the active type map under qualified and/or unqualified names.
func xacBindImportedTkeys(keys XacStrList, tm string, pfx any, unqual bool, tmap XacStrIntMap) XacStrIntMap {
	if (keys == nil) {
		return tmap
	} else {
		k := alHead(keys)
		ar := alGet(tmap, alCat(tm, "/", k))
		if (ar == nil) {
			return xacBindImportedTkeys(alTail(keys), tm, pfx, unqual, tmap)
		} else {
			t1 := func() any { if (!(pfx == nil)) { return alPut(tmap, alCat(pfx, "/", k), ar) }; return tmap }()
			t2 := func() any { if alTruthy(unqual) { return alPut(t1, k, ar) }; return t1 }()
			return xacBindImportedTkeys(alTail(keys), tm, pfx, unqual, t2)
		}
	}
}

// Collect lowercased string names from a list of symbol AST nodes.
func xacSymNamesLoop(xs []any, acc XacStrList) XacStrList {
	if (xs == nil) {
		return reverse(acc)
	} else if symbolp(alHead(xs)) {
		return xacSymNamesLoop(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	} else {
		return xacSymNamesLoop(alTail(xs), acc)
	}
}

// Apply an (import ...) form's exported type declarations into the current scope's type map.
func xacApplyImpTypes(f struct{ Head any; Tail any }, curMod any, tmap XacStrIntMap, mexps XacOpts, mtyps XacModTypeMap) XacStrIntMap {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return tmap
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		parsed := xacParseImpAliasOnly(alTail(alTail(f)), nil, nil, nil)
		al := alAt(parsed, 0)
		onlys := alAt(parsed, 1)
		hason := alAt(parsed, 2)
		allkeys := func() any {
			mt := alGet(mtyps, tm)
			if (mt == nil) {
				return nil
			} else {
				return mapKeys(mt)
			}
		}()
		keys := func() any { if alTruthy(hason) { return xacSymNamesLoop(onlys, nil) }; return allkeys }()
		pfx := func() any { if (al == nil) { return tm }; return al }()
		t1 := xacBindImportedTkeys(allkeys, tm, pfx, nil, tmap)
		if (al == nil) {
			return xacBindImportedTkeys(keys, tm, nil, true, t1)
		} else {
			return t1
		}
	}
}

// Collect struct/data/type-alias arities and imported type bindings across top-level and module forms.
func xacCollectTdeclsLoop(forms []any, curMod any, tmap XacStrIntMap, mexps XacOpts, mtyps XacModTypeMap) XacStrIntMap {
	if (forms == nil) {
		return tmap
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xacCollectTdeclsLoop(rem, curMod, tmap, mexps, mtyps)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "module") && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
				mname := stringDowncase(alStr(alHead(alTail(f))))
				inTmap := xacCollectTdeclsLoop(alTail(alTail(f)), mname, tmap, mexps, mtyps)
				return xacCollectTdeclsLoop(rem, curMod, inTmap, mexps, mtyps)
			} else if ((alEqual(hn, "struct") ||
					alEqual(hn, "defstruct") ||
					alEqual(hn, "data") ||
					alEqual(hn, "type")) &&
				pairp(alTail(f))) {
				nm := xacTypeHdrName(alHead(alTail(f)))
				if (nm == nil) {
					return xacCollectTdeclsLoop(rem, curMod, tmap, mexps, mtyps)
				} else {
					ar := xacTparamCnt(alHead(alTail(f)))
					t1 := func() any { if (curMod == nil) { return alPut(tmap, nm, ar) }; return alPut(tmap, alCat(curMod, "/", nm), ar) }()
					mt1 := func() any { if (curMod == nil) { return mtyps }; return alPut(mtyps, curMod, alPut(alMapGetOr(mtyps, curMod, map[any]any{}), nm, true)) }()
					return xacCollectTdeclsLoop(rem, curMod, t1, mexps, mt1)
				}
			} else if alEqual(hn, "import") {
				return xacCollectTdeclsLoop(rem, curMod, xacApplyImpTypes(f, curMod, tmap, mexps, mtyps), mexps, mtyps)
			} else {
				return xacCollectTdeclsLoop(rem, curMod, tmap, mexps, mtyps)
			}
		}
	}
}

// Apply top-level (import ...) type bindings to build the effective type map for a scope.
func xacResolveImpTmapLoop(forms []any, curMod any, tmap XacStrIntMap, mexps XacOpts, mtyps XacModTypeMap) XacStrIntMap {
	if (forms == nil) {
		return tmap
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xacResolveImpTmapLoop(rem, curMod, tmap, mexps, mtyps)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "module") && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
				mname := stringDowncase(alStr(alHead(alTail(f))))
				mt := alGet(mtyps, mname)
				modT := func() any { if (mt == nil) { return tmap }; return xacBindImportedTkeys(mapKeys(mt), mname, nil, true, tmap) }()
				_sub := xacResolveImpTmapLoop(alTail(alTail(f)), mname, modT, mexps, mtyps)
				return xacResolveImpTmapLoop(rem, curMod, tmap, mexps, mtyps)
			} else if alEqual(hn, "import") {
				return xacResolveImpTmapLoop(
					rem,
					curMod,
					xacApplyImpTypes(f, curMod, tmap, mexps, mtyps),
					mexps,
					mtyps,
				)
			} else {
				return xacResolveImpTmapLoop(rem, curMod, tmap, mexps, mtyps)
			}
		}
	}
}

// Check whether every element of a list is a well-formed Alien type expression under tmap.
func xacTypeExprListP(xs any, tmap XacStrIntMap) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xacTypeExprP(alHead(xs), tmap))) {
		return xacTypeExprListP(alTail(xs), tmap)
	} else {
		return nil
	}
}

// Check closed-union members, where the nullable `nil` member is legal beside ordinary type expressions.
func xacUnionMemberListP(xs any, tmap XacStrIntMap) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && ((alHead(xs) == nil) || alTruthy(xacTypeExprP(alHead(xs), tmap)))) {
		return xacUnionMemberListP(alTail(xs), tmap)
	} else {
		return nil
	}
}

// Recognize a well-formed closed union so `(list (or i64 str))` is read as a type, never as a refinement predicate.
func xacOrTypeExprP(p0 any, tmap XacStrIntMap) bool {
	return alAnd(
		pairp(p0),
		func() any {
			return alAnd(
				symbolp(alHead(p0)),
				func() any {
					return alAnd(
						(!(alHead(p0) == nil)),
						func() any {
							return alAnd(
								alEqual(stringDowncase(alStr(alHead(p0))), "or"),
								func() any {
									return xacTypeExprP(p0, tmap)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Check whether an AST node is a syntactically valid `!cap` or `!e` effect symbol inside a 3-arg `fn` type.
func xacFnEffSymP(x any, allowPure bool) bool {
	if (!symbolp(x)) {
		return nil
	} else {
		raw := alStr(x)
		return alAnd(
			(alLen(raw) > 1),
			func() any {
				return alAnd(
					(alAt(raw, 0) == 33),
					func() any {
						return alAnd(
							(bytesFindByte(raw, 0, 47) < 0),
							func() any {
								return func() any {
									low := stringDowncase(alSub(raw, 1, alLen(raw)))
									return alAnd(
										alOr(allowPure, func() any { return (!(alEqual(low, "pure"))) }),
										func() any {
											return alOr(
												alEqual(low, "pure"),
												func() any {
													return alOr(
														xacValidCapNameP(low),
														func() any {
															return (!(alEqual(low, "vec") ||
																alEqual(low, "map") ||
																alEqual(low, "i64-vec") ||
																alEqual(low, "f64-vec") ||
																alEqual(low, "f32-vec") ||
																alEqual(low, "i32-vec") ||
																alEqual(low, "u8-vec")))
														},
													)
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
	}
}

// Check whether a non-empty proper list contains only valid `!cap`/`!e` effect symbols (excluding `!pure`).
func xacFnEffListP(xs any) bool {
	if ((xs == nil) || (!pairp(xs))) {
		return nil
	} else if (alTail(xs) == nil) {
		return xacFnEffSymP(alHead(xs), nil)
	} else {
		return alAnd(xacFnEffSymP(alHead(xs), nil), func() any { return xacFnEffListP(alTail(xs)) })
	}
}

// Check whether the 3rd argument of `(fn (A ...) R eff)` is a valid effect annotation (`()`, `!pure`, `!cap`/`!e`, or list).
func xacFnEffSyntaxP(eff any) bool {
	if (eff == nil) {
		return true
	} else if symbolp(eff) {
		return xacFnEffSymP(eff, true)
	} else if pairp(eff) {
		return xacFnEffListP(eff)
	} else {
		return nil
	}
}

// Largest element count a length-indexed vector type may declare, matching the compiler's static bound.
func xacVecLenMax() int64 {
	return 1048576
}

// Check whether an AST node is a usable length index of `(vec T N)` / `(f64-vec N)`: an integer in `0..1048576`.
func xacVecLenOkP(x any) bool {
	return (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= xacVecLenMax()))
}

// Recognize the five unboxed typed-array heads that accept a length index, e.g. `(f64-vec 4)`.
func xacTypedVecHeadP(s string) bool {
	return (alEqual(s, "f64-vec") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Check whether every argument of a user-declared parameterized type parses, allowing effect arguments
// (`(Router !io)`, `(Router !pure)`, `(Router !e)`, `(Handler ())`, `(Handler (!io !fs))`) where bound.
func xacTargListP(xs any, tmap XacStrIntMap) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) &&
		(alTruthy(xacFnEffSyntaxP(alHead(xs))) || alTruthy(xacTypeExprP(alHead(xs), tmap)))) {
		return xacTargListP(alTail(xs), tmap)
	} else {
		return nil
	}
}

// Validate whether an AST form is a recognized primitive, compound, or declared user type expression.
func xacTypeExprP(expr any, tmap XacStrIntMap) bool {
	if symbolp(expr) {
		ls := stringDowncase(alStr(expr))
		return alOr(xacKnownPrimTypeP(expr), func() any { return (alMapGetOr(tmap, ls, -1) == 0) })
	} else if (pairp(expr) &&
		(xacProperListLenLoop(expr, 0) >= 0) &&
		symbolp(alHead(expr)) &&
		(!(alHead(expr) == nil)) &&
		(!(alEq(alHead(expr), true)))) {
		hd := alHead(expr)
		args := alTail(expr)
		hs := stringDowncase(alStr(hd))
		s := xacUnbangStr(hd)
		n := xacProperListLenLoop(args, 0)
		if alEqual(s, "vec") {
			return alAnd(
				alOr(
					(n == 1),
					func() any {
						return alAnd((n == 2), func() any { return xacVecLenOkP(alHead(alTail(args))) })
					},
				),
				func() any {
					return xacTypeExprP(alHead(args), tmap)
				},
			)
		} else if alTruthy(xacTypedVecHeadP(s)) {
			return alAnd((n == 1), func() any { return xacVecLenOkP(alHead(args)) })
		} else if (alEqual(hs, "list") || alEqual(hs, "pvec") || alEqual(hs, "?") || alEqual(hs, "future")) {
			return alAnd((n == 1), func() any { return xacTypeExprP(alHead(args), tmap) })
		} else if (alEqual(hs, "pair") || alEqual(s, "map")) {
			return alAnd((n == 2), func() any { return xacTypeExprListP(args, tmap) })
		} else if alEqual(hs, "pid") {
			return alAnd((n == 1), func() any { return xacTypeExprP(alHead(args), tmap) })
		} else if alEqual(hs, "or") {
			return alAnd((n >= 2), func() any { return xacUnionMemberListP(args, tmap) })
		} else if alEqual(hs, "values") {
			return xacTypeExprListP(args, tmap)
		} else if alEqual(hs, "tuple") {
			return alAnd((n >= 1), func() any { return xacTypeExprListP(args, tmap) })
		} else if alEqual(hs, "struct") {
			return alAnd((n == 1), func() any { return xacTypeExprP(alHead(args), tmap) })
		} else if (alEqual(hs, "fn") || alEqual(hs, "function")) {
			return alAnd(
				alOr(
					(n == 2),
					func() any {
						return alAnd((n == 3), func() any { return xacFnEffSyntaxP(nth(2, args)) })
					},
				),
				func() any {
					return alAnd(
						(xacProperListLenLoop(alHead(args), 0) >= 0),
						func() any {
							return alAnd(
								xacTypeExprListP(alHead(args), tmap),
								func() any {
									return xacTypeExprP(alHead(alTail(args)), tmap)
								},
							)
						},
					)
				},
			)
		} else {
			nt := alMapGetOr(tmap, hs, 0)
			return alAnd(
				(nt > 0),
				func() any {
					return alAnd((n == nt), func() any { return xacTargListP(args, tmap) })
				},
			)
		}
	} else {
		return nil
	}
}

// Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: true when an unquoted `result`
// symbol occurs anywhere in a form, call heads included (skips quote and __xa_vec_lit subforms).
func xacRetMentionsResultLoop(stk []any) bool {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			if alEqual(stringDowncase(alStr(e)), "result") {
				return true
			} else {
				return xacRetMentionsResultLoop(rem)
			}
		} else if pairp(e) {
			hd := alHead(e)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
				return xacRetMentionsResultLoop(rem)
			} else {
				return xacRetMentionsResultLoop(alCons(alHead(e), alCons(alTail(e), rem)))
			}
		} else {
			return xacRetMentionsResultLoop(rem)
		}
	}
}

// Mirror of the compiler's xa-ret-pred-head-p: does a return spec's second item start with a refinement predicate?
func xacRetPredHeadP(p0 any) bool {
	return alAnd(
		pairp(p0),
		func() any {
			return alAnd(
				symbolp(alHead(p0)),
				func() any {
					return func() any {
						s := stringDowncase(alStr(alHead(p0)))
						return (alEqual(s, "=") ||
							alEqual(s, "<") ||
							alEqual(s, ">") ||
							alEqual(s, "<=") ||
							alEqual(s, ">=") ||
							alEqual(s, "fx=") ||
							alEqual(s, "fx<") ||
							alEqual(s, "fx>") ||
							alEqual(s, "fx<=") ||
							alEqual(s, "fx>=") ||
							alEqual(s, "f64=") ||
							alEqual(s, "f64<") ||
							alEqual(s, "f64>") ||
							alEqual(s, "and") ||
							alEqual(s, "or") ||
							alEqual(s, "not") ||
							alEqual(s, "eq") ||
							alEqual(s, "equal") ||
							alEqual(s, "null") ||
							alEqual(s, "pairp") ||
							alEqual(s, "vecp") ||
							alEqual(s, "pvecp") ||
							alEqual(s, "mapp") ||
							alEqual(s, "numberp") ||
							alEqual(s, "stringp") ||
							alEqual(s, "symbolp") ||
							alEqual(s, "futurep"))
					}()
				},
			)
		},
	)
}

// Mirror the compiler's return splitter (xa-split-ret-refinement-tp): is a 2-element return spec `(T0 P0)` a
// refinement (runtime ensures P0)? Keeps the anti-skip contract count >= the contracts the compiler emits.
func xacRetHasRefinementP(rawret any, tmap XacStrIntMap, resIsTp bool) bool {
	if (pairp(rawret) && (xacProperListLenLoop(rawret, 0) == 2)) {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		ment := alAnd((!alTruthy(resIsTp)), func() any { return xacRetMentionsResultLoop([]any{p0}) })
		if (!pairp(p0)) {
			return nil
		} else if (!symbolp(t0)) {
			return true
		} else {
			ts := stringDowncase(alStr(t0))
			ar := alMapGetOr(tmap, ts, -1)
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return nil
			} else if (alEqual(ts, "or") || alEqual(ts, "pid")) {
				return (!(alTruthy(xacTypeExprP(rawret, tmap))))
			} else if (ar > 0) {
				return ment
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "future")) {
				return alOr(
					ment,
					func() any {
						return alAnd(xacRetPredHeadP(p0), func() any { return (!(alTruthy(xacOrTypeExprP(p0, tmap)))) })
					},
				)
			} else {
				return true
			}
		}
	} else {
		panic("non-exhaustive")
	}
}

// Return true when a function header's type-parameter list declares a parameter named `result` (case-insensitive).
func xacHdrResultTparamP(hdr any) bool {
	return alAnd(pairp(hdr), func() any { return xacSymListHasResultP(alTail(hdr)) })
}

// Scan a (possibly improper) list for a symbol spelled `result` in any letter case, looking inside Wave-T9C
// `(a Trait ...)` constraint entries so a constrained type parameter named `result` is still seen.
func xacSymListHasResultP(xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if (symbolp(alHead(xs)) && alEqual(stringDowncase(alStr(alHead(xs))), "result")) {
		return true
	} else if (pairp(alHead(xs)) &&
		symbolp(alHead(alHead(xs))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(xs)))), "result")) {
		return true
	} else {
		return xacSymListHasResultP(alTail(xs))
	}
}

// Accept a plain `name` or polymorphic `(name tp ...)` function header (the compiler emits contracts for both).
func xacDefHeaderP(hdr any) bool {
	return (symbolp(hdr) || (pairp(hdr) && symbolp(alHead(hdr))))
}

// Scan leading requires/ensures/decreases contract clauses to check if any non-empty ensures clause is present.
func xacSplitContractsHasEnsP(forms any, hasEns bool) bool {
	if (pairp(forms) && pairp(alTail(forms)) && pairp(alHead(forms)) && symbolp(alHead(alHead(forms)))) {
		hd := stringDowncase(alStr(alHead(alHead(forms))))
		if alEqual(hd, "ensures") {
			return xacSplitContractsHasEnsP(
				alTail(forms),
				alOr(hasEns, func() any { return pairp(alTail(alHead(forms))) }),
			)
		} else if (alEqual(hd, "requires") || alEqual(hd, "decreases")) {
			return xacSplitContractsHasEnsP(alTail(forms), hasEns)
		} else {
			return hasEns
		}
	} else {
		return hasEns
	}
}

// Determine whether a top-level function definition (plain or polymorphic header) declares a return refinement or ensures postcondition.
func xacDefunHasEnsuresWith(f any, tmap XacStrIntMap) bool {
	if (pairp(f) &&
		(alEq(alHead(f), alSym("defun")) ||
			alEq(alHead(f), alSym("defun-local")) ||
			alEq(alHead(f), alSym("def")) ||
			alEq(alHead(f), alSym("def-"))) &&
		(xacProperListLenLoop(f, 0) >= 4) &&
		alTruthy(xacDefHeaderP(alHead(alTail(f))))) {
		after := alTail(alTail(alTail(f)))
		resTp := xacHdrResultTparamP(alHead(alTail(f)))
		if (pairp(after) && alTruthy(xacArrowSymP(alHead(after)))) {
			if (xacProperListLenLoop(after, 0) >= 3) {
				rawret := alHead(alTail(after))
				if alTruthy(xacRetHasRefinementP(rawret, tmap, resTp)) {
					return true
				} else {
					return xacSplitContractsHasEnsP(xacSkipCapSpec(alTail(alTail(after))), nil)
				}
			} else {
				panic("non-exhaustive")
			}
		} else {
			return xacSplitContractsHasEnsP(xacSkipCapSpec(after), nil)
		}
	} else {
		panic("non-exhaustive")
	}
}

// Check whether a function definition declares an ensures contract using no extra user type map.
func xacDefunHasEnsuresP(f any) bool {
	return xacDefunHasEnsuresWith(f, map[any]any{})
}

// Test whether a top-level form is a Wave-T9C `(impl (Trait Type) (def m ...) ...)` declaration whose method
// clauses hold ordinary def bodies the contract and spec scanners must still see.
func xacIsImplFormP(f any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(stringDowncase(alStr(alHead(f))), "impl") &&
		pairp(alTail(f)) &&
		pairp(alHead(alTail(f))))
}

// Method clauses of an impl declaration (its def forms), or nil for any other form.
func xacImplClauses(f any) any {
	if alTruthy(xacIsImplFormP(f)) {
		return alTail(alTail(f))
	} else {
		return nil
	}
}

// Count functions with ensures/refinement contracts across top-level and module forms to guard against silent proof skipping.
func xacCountContractsLoop(forms []any, acc int64, curMod any, baseTmap XacStrIntMap, tmap XacStrIntMap, mexps XacOpts, mtyps XacModTypeMap) int64 {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f))) &&
			pairp(alTail(alTail(f)))) {
			mname := stringDowncase(alStr(alHead(alTail(f))))
			mt := alGet(mtyps, mname)
			modT := func() any { if (mt == nil) { return baseTmap }; return xacBindImportedTkeys(mapKeys(mt), mname, nil, true, baseTmap) }()
			subCnt := xacCountContractsLoop(alTail(alTail(f)), 0, mname, modT, modT, mexps, mtyps)
			return xacCountContractsLoop(rem, (acc + subCnt), curMod, baseTmap, tmap, mexps, mtyps)
		} else if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			nt := xacApplyImpTypes(f, curMod, tmap, mexps, mtyps)
			return xacCountContractsLoop(rem, acc, curMod, baseTmap, nt, mexps, mtyps)
		} else if alTruthy(xacIsImplFormP(f)) {
			subCnt := xacCountContractsLoop(xacImplClauses(f), 0, curMod, baseTmap, tmap, mexps, mtyps)
			return xacCountContractsLoop(rem, (acc + subCnt), curMod, baseTmap, tmap, mexps, mtyps)
		} else {
			return xacCountContractsLoop(
				rem,
				func() any { if alTruthy(xacDefunHasEnsuresWith(f, tmap)) { return (acc + 1) }; return acc }(),
				curMod,
				baseTmap,
				tmap,
				mexps,
				mtyps,
			)
		}
	}
}

// Collect all declared struct/data/type-alias arities and per-module type sets across a parsed program.
func xacCollectModTdeclsState(forms []any, curMod any, tmap XacStrIntMap, mtyps XacModTypeMap) struct{ Head XacStrIntMap; Tail XacModTypeMap } {
	if (forms == nil) {
		return alCons(tmap, mtyps)
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xacCollectModTdeclsState(rem, curMod, tmap, mtyps)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "module") && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
				mname := stringDowncase(alStr(alHead(alTail(f))))
				sub := xacCollectModTdeclsState(alTail(alTail(f)), mname, tmap, mtyps)
				return xacCollectModTdeclsState(rem, curMod, alHead(sub), alTail(sub))
			} else if ((alEqual(hn, "struct") ||
					alEqual(hn, "defstruct") ||
					alEqual(hn, "data") ||
					alEqual(hn, "type")) &&
				pairp(alTail(f))) {
				nm := xacTypeHdrName(alHead(alTail(f)))
				if (nm == nil) {
					return xacCollectModTdeclsState(rem, curMod, tmap, mtyps)
				} else {
					ar := xacTparamCnt(alHead(alTail(f)))
					t1 := func() any { if (curMod == nil) { return alPut(tmap, nm, ar) }; return alPut(tmap, alCat(curMod, "/", nm), ar) }()
					mt1 := func() any { if (curMod == nil) { return mtyps }; return alPut(mtyps, curMod, alPut(alMapGetOr(mtyps, curMod, map[any]any{}), nm, true)) }()
					return xacCollectModTdeclsState(rem, curMod, t1, mt1)
				}
			} else {
				return xacCollectModTdeclsState(rem, curMod, tmap, mtyps)
			}
		}
	}
}

// Parse a source file and count its declared postcondition contracts for --verify completeness checking.
// !caps: !fs-ro
func xacCountContractsFile(path string) XacResult[any] {
	return xacLetOkWith(
		e(alCons(nil, alCat("parse error in ", path, ": ", e))),
		forms(xacParseLisp(readFile(path)))(),
		func() any {
			st := xacCollectModTdeclsState(forms, nil, map[any]any{}, map[any]any{})
			baseT := alHead(st)
			mtyps := alTail(st)
			return alCons(true, xacCountContractsLoop(forms, 0, nil, baseT, baseT, map[any]any{}, mtyps))
		}(),
	)
}

// Check whether any parameter binding in a function signature carries a refinement predicate.
func xacParamsHaveRefinementP(params any) bool {
	if (!pairp(params)) {
		return nil
	} else {
		p := alHead(params)
		if (pairp(p) && (xacProperListLenLoop(p, 0) >= 3)) {
			return true
		} else {
			return xacParamsHaveRefinementP(alTail(params))
		}
	}
}

// Scan leading contract clauses to check if any requires, ensures, or decreases specification is present.
func xacSplitContractsHasAnyP(forms any, hasC bool) bool {
	if (pairp(forms) && pairp(alTail(forms)) && pairp(alHead(forms)) && symbolp(alHead(alHead(forms)))) {
		hd := stringDowncase(alStr(alHead(alHead(forms))))
		if (alEqual(hd, "ensures") || alEqual(hd, "requires") || alEqual(hd, "decreases")) {
			return xacSplitContractsHasAnyP(
				alTail(forms),
				alOr(hasC, func() any { return pairp(alTail(alHead(forms))) }),
			)
		} else {
			return hasC
		}
	} else {
		return hasC
	}
}

// Determine whether a function definition (plain or polymorphic header) carries any parameter/return refinement or contract clause.
func xacDefunHasAnyContractWith(f any, tmap XacStrIntMap) bool {
	if (pairp(f) &&
		(alEq(alHead(f), alSym("defun")) ||
			alEq(alHead(f), alSym("defun-local")) ||
			alEq(alHead(f), alSym("def")) ||
			alEq(alHead(f), alSym("def-"))) &&
		(xacProperListLenLoop(f, 0) >= 4) &&
		alTruthy(xacDefHeaderP(alHead(alTail(f))))) {
		params := nth(2, f)
		after := alTail(alTail(alTail(f)))
		resTp := xacHdrResultTparamP(alHead(alTail(f)))
		if alTruthy(xacParamsHaveRefinementP(params)) {
			return true
		} else if (pairp(after) && alTruthy(xacArrowSymP(alHead(after)))) {
			if (xacProperListLenLoop(after, 0) >= 3) {
				rawret := alHead(alTail(after))
				if alTruthy(xacRetHasRefinementP(rawret, tmap, resTp)) {
					return true
				} else {
					return xacSplitContractsHasAnyP(xacSkipCapSpec(alTail(alTail(after))), nil)
				}
			} else {
				panic("non-exhaustive")
			}
		} else {
			return xacSplitContractsHasAnyP(xacSkipCapSpec(after), nil)
		}
	} else {
		panic("non-exhaustive")
	}
}

// Test whether an AST form is a proof law declaration (law, bidi-law, or verify-theorem).
func xacIsLawFormP(f any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		(alEq(alHead(f), alSym("law")) ||
			alEq(alHead(f), alSym("bidi-law")) ||
			alEq(alHead(f), alSym("verify-theorem"))))
}

// Validate that a law declaration's bound variable list consists of distinct non-boolean symbols.
func xacLawBindersValidP(vars any, seen XacSymSet) bool {
	if (vars == nil) {
		return true
	} else {
		return alAnd(
			pairp(vars),
			func() any {
				return func() any {
					v := alHead(vars)
					return alAnd(
						symbolp(v),
						func() any {
							return alAnd(
								(!(v == nil)),
								func() any {
									return alAnd(
										(!(alEq(v, true))),
										func() any {
											return alAnd(
												(!(alHas(seen, v))),
												func() any {
													return xacLawBindersValidP(alTail(vars), alPut(seen, v, true))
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
}

// Validate the 5-element shape, name, and distinct binder list of a law/bidi-law/verify-theorem form.
func xacLawFormValidP(f any) bool {
	return alAnd(
		(xacProperListLenLoop(f, 0) == 5),
		func() any {
			return alAnd(
				symbolp(alHead(alTail(f))),
				func() any {
					return alAnd(
						(!(alHead(alTail(f)) == nil)),
						func() any {
							return alAnd(
								(!(alEq(alHead(alTail(f)), true))),
								func() any {
									return xacLawBindersValidP(nth(2, f), map[any]any{})
								},
							)
						},
					)
				},
			)
		},
	)
}

// Only verification treats top-level laws as proof declarations. Keep the
// original source for the extractor, optimizer and source fingerprint.
func xacVerifyProjectForms(forms []any, acc []any, laws int64, seen XacSymSet) XacResult[any] {
	if (forms == nil) {
		return alCons(true, alCons(reverse(acc), laws))
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if alTruthy(xacIsLawFormP(f)) {
			if (!alTruthy(xacLawFormValidP(f))) {
				return alCons(nil, alCat("Malformed ", alStr(alHead(f)), ": expected (name (vars...) lhs rhs) with valid, distinct variables"))
			} else if alHas(seen, alHead(alTail(f))) {
				return alCons(nil, alCat("Duplicate law name '", alStr(alHead(alTail(f))), "'"))
			} else {
				return xacVerifyProjectForms(rem, acc, alWrap((laws + 1)), alPut(seen, alHead(alTail(f)), true))
			}
		} else if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			(xacProperListLenLoop(f, 0) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			return xacLetOk(
				(projected(xacVerifyProjectForms(alTail(alTail(f)), nil, 0, map[any]any{})))(),
				xacVerifyProjectForms(
					rem,
					alCons(alCons(alHead(f), alCons(alHead(alTail(f)), alHead(projected))), acc),
					alWrap((laws + alTail(projected))),
					seen,
				),
			)
		} else {
			return xacVerifyProjectForms(rem, alCons(f, acc), laws, seen)
		}
	}
}

// Lowercased base name of a symbol after its last '/' module qualifier.
func xacSymBaseName(s any) string {
	low := stringDowncase(alStr(s))
	i := xacLastSlashIdx(low, 0, -1)
	if (i < 0) {
		return low
	} else {
		return alSub(low, alWrap((i + 1)), alLen(low))
	}
}

// Push every element of a vector literal onto an explicit scan stack.
func xacPushVecElems(v any, i int64, stk []any) []any {
	if (i < 0) {
		return stk
	} else {
		return xacPushVecElems(v, alWrap((i - 1)), alCons(alAt(v, i), stk))
	}
}

// Add the base name of every symbol occurring in a form (quoted data included, conservatively) to a set.
func xacPruneScanSyms(stk []any, acc XacStrSet) XacStrSet {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			return xacPruneScanSyms(rem, alPut(acc, xacSymBaseName(e), true))
		} else if pairp(e) {
			return xacPruneScanSyms(alCons(alHead(e), alCons(alTail(e), rem)), acc)
		} else if vecp(e) {
			return xacPruneScanSyms(xacPushVecElems(e, alWrap((alLen(e) - 1)), rem), acc)
		} else {
			return xacPruneScanSyms(rem, acc)
		}
	}
}

// Base name of a def/def-/defun/defun-local form's (plain or polymorphic) header, or nil for other forms.
func xacPruneDefName(f any) any {
	if (pairp(f) &&
		(alEq(alHead(f), alSym("def")) ||
			alEq(alHead(f), alSym("def-")) ||
			alEq(alHead(f), alSym("defun")) ||
			alEq(alHead(f), alSym("defun-local"))) &&
		(xacProperListLenLoop(f, 0) >= 4)) {
		hdr := alHead(alTail(f))
		if symbolp(hdr) {
			return xacSymBaseName(hdr)
		} else if (pairp(hdr) && symbolp(alHead(hdr))) {
			return xacSymBaseName(alHead(hdr))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Conservative test: could a def carry any contract (parameter refinement, return refinement, or a
// requires/ensures/decreases clause)? Such defs are never pruned. The return check deliberately consults no user
// type map: the compiler's splitter treats a `(type ...)` alias head, or a type its scope cannot see, as a
// refinement head, so only builtin heads like `(? (list i64))` or `(tuple ...)` are ever judged contract-free.
func xacPruneMaybeContractP(f any) bool {
	after := alTail(alTail(alTail(f)))
	resTp := xacHdrResultTparamP(alHead(alTail(f)))
	return alOr(
		xacParamsHaveRefinementP(nth(2, f)),
		func() any {
			return alOr(
				alAnd(
					pairp(after),
					func() any {
						return alAnd(
							xacArrowSymP(alHead(after)),
							func() any {
								return alAnd(
									pairp(alTail(after)),
									func() any {
										return xacRetHasRefinementP(alHead(alTail(after)), map[any]any{}, resTp)
									},
								)
							},
						)
					},
				),
				func() any {
					return xacSplitContractsHasAnyP(
						xacSkipCapSpec(func() any { if (pairp(after) && alTruthy(xacArrowSymP(alHead(after))) && pairp(alTail(after))) { return alTail(alTail(after)) }; return after }()),
						nil,
					)
				},
			)
		},
	)
}

// Is a module-body form a prunable candidate (a contract-free def)?
func xacPruneCandidateP(f any) bool {
	return ((!(xacPruneDefName(f) == nil)) && (!alTruthy(xacPruneMaybeContractP(f))))
}

// Split top-level forms into (candidates . roots): candidates are contract-free defs directly inside
// (module ...) forms; roots are every other form (module export lists excluded).
func xacPruneSplitLoop(forms []any, cands []any, roots []any) struct{ Head []any; Tail []any } {
	if (forms == nil) {
		return alCons(cands, roots)
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("module")) && pairp(alTail(f))) {
			sub := xacPruneSplitBody(alTail(alTail(f)), cands, roots)
			return xacPruneSplitLoop(alTail(forms), alHead(sub), alTail(sub))
		} else {
			return xacPruneSplitLoop(alTail(forms), cands, alCons(f, roots))
		}
	}
}

// Classify the forms of one module body for xac-prune-split-loop.
func xacPruneSplitBody(body any, cands []any, roots []any) struct{ Head []any; Tail []any } {
	if (!pairp(body)) {
		return alCons(cands, roots)
	} else if alTruthy(xacPruneCandidateP(alHead(body))) {
		return xacPruneSplitBody(alTail(body), alCons(alHead(body), cands), roots)
	} else if (pairp(alHead(body)) && alEq(alHead(alHead(body)), alSym("export"))) {
		return xacPruneSplitBody(alTail(body), cands, roots)
	} else {
		return xacPruneSplitBody(alTail(body), cands, alCons(alHead(body), roots))
	}
}

// One pass of the reachability fixpoint over indexed candidates: keep (and scan) every candidate whose base
// name is referenced. Returns (changed kept-ids names).
func xacPrunePass(cands []any, idx int64, keptIds map[int64]bool, names XacStrSet, changed bool) []any {
	if (cands == nil) {
		return []any{changed, keptIds, names}
	} else {
		f := alHead(cands)
		nm := xacPruneDefName(f)
		if (alHas(keptIds, idx) || (!(alHas(names, nm)))) {
			return xacPrunePass(alTail(cands), alWrap((idx + 1)), keptIds, names, changed)
		} else {
			return xacPrunePass(
				alTail(cands),
				alWrap((idx + 1)),
				alPut(keptIds, idx, true),
				xacPruneScanSyms([]any{f}, names),
				true,
			)
		}
	}
}

// Iterate xac-prune-pass to a fixpoint; returns the final referenced-name set (kept candidates are exactly
// those whose base name it contains).
func xacPruneFix(cands []any, keptIds map[int64]bool, names XacStrSet) XacStrSet {
	r := xacPrunePass(cands, 0, keptIds, names, nil)
	if alTruthy(alAt(r, 0)) {
		return xacPruneFix(cands, alAt(r, 1), alAt(r, 2))
	} else {
		return alAt(r, 2)
	}
}

// Base names of all candidates (kept or not) for export-list filtering.
func xacPruneCandNames(cands []any, acc XacStrSet) XacStrSet {
	if (cands == nil) {
		return acc
	} else {
		return xacPruneCandNames(alTail(cands), alPut(acc, xacPruneDefName(alHead(cands)), true))
	}
}

// Drop exported names that only refer to pruned defs.
func xacPruneExportSyms(xs any, dropped XacStrSet, acc []any) []any {
	if (!pairp(xs)) {
		return reverse(acc)
	} else if (symbolp(alHead(xs)) && alHas(dropped, xacSymBaseName(alHead(xs)))) {
		return xacPruneExportSyms(alTail(xs), dropped, acc)
	} else {
		return xacPruneExportSyms(alTail(xs), dropped, alCons(alHead(xs), acc))
	}
}

// Rewrite one module body, dropping pruned candidate defs and their export entries.
func xacPruneBody(body any, kept XacStrSet, dropped XacStrSet, acc []any) []any {
	if (!pairp(body)) {
		return reverse(acc)
	} else if (alTruthy(xacPruneCandidateP(alHead(body))) && (!(alHas(kept, xacPruneDefName(alHead(body)))))) {
		return xacPruneBody(alTail(body), kept, dropped, acc)
	} else if (pairp(alHead(body)) && alEq(alHead(alHead(body)), alSym("export"))) {
		return xacPruneBody(
			alTail(body),
			kept,
			dropped,
			alCons(alCons(alSym("export"), xacPruneExportSyms(alTail(alHead(body)), dropped, nil)), acc),
		)
	} else {
		return xacPruneBody(alTail(body), kept, dropped, alCons(alHead(body), acc))
	}
}

// Rewrite top-level forms with every module body pruned.
func xacPruneFormsLoop(forms []any, kept XacStrSet, dropped XacStrSet, acc []any) []any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		return xacPruneFormsLoop(
			alTail(forms),
			kept,
			dropped,
			alCons(func() any { if (pairp(f) && alEq(alHead(f), alSym("module")) && pairp(alTail(f))) { return alCons(alSym("module"), alCons(alHead(alTail(f)), xacPruneBody(alTail(alTail(f)), kept, dropped, nil))) }; return f }(), acc),
		)
	}
}

// Names of pruned (unreachable) candidates that no kept candidate shares a base name with.
func xacPruneDropped(names []string, kept XacStrSet, acc XacStrSet) XacStrSet {
	if (names == nil) {
		return acc
	} else if alHas(kept, alHead(names)) {
		return xacPruneDropped(alTail(names), kept, acc)
	} else {
		return xacPruneDropped(alTail(names), kept, alPut(acc, alHead(names), true))
	}
}

// Prune a parsed program: returns (cons pruned-forms dropped-count).
func xacPruneVerifyForms(forms []any) struct{ Head []any; Tail int64 } {
	sp := xacPruneSplitLoop(forms, nil, nil)
	cands := alHead(sp)
	names0 := xacPruneScanSyms(alTail(sp), map[any]any{})
	kept := xacPruneFix(cands, map[any]any{}, names0)
	dropped := xacPruneDropped(mapKeys(xacPruneCandNames(cands, map[any]any{})), kept, map[any]any{})
	if (mapKeys(dropped) == nil) {
		return alCons(forms, 0)
	} else {
		return alCons(xacPruneFormsLoop(forms, kept, dropped, nil), alLen(mapKeys(dropped)))
	}
}

// Write the pruned extractor input next to `src` (or return `src` unchanged when nothing is pruned),
// failing closed unless the pruned program round-trips through the reader.
// !caps: !fs
func xacPruneVerifyFile(src string, dir string, tag string) XacResult[any] {
	return xacLetOkWith(
		e(alCons(nil, alCat("parse error in ", src, ": ", e))),
		forms(xacParseLisp(readFile(src)))(),
		func() any {
			pr := xacPruneVerifyForms(forms)
			if (alTail(pr) == 0) {
				return alCons(true, src)
			} else {
				text := formatProgram(alHead(pr))
				dest := xacPathJoin(dir, alCat(tag, "_pruned.aln"))
				return xacLetOk(
					roundtrip(xacParseLisp(text))(),
					func() any {
						if alEqual(roundtrip, alHead(pr)) {
							writeFile(dest, text)
							return alCons(true, dest)
						} else {
							return alCons(nil, "pruned verification source changed a kept form")
						}
					}(),
				)
			}
		}(),
	)
}

// Strip top-level proof law declarations into a verified round-trippable runtime source file for pure compilation.
// !caps: !fs
func xacVerifyRuntimeSource(source string, dir string) XacResult[any] {
	return xacLetOkWith(
		e(alCons(nil, alCat("parse error in ", source, ": ", e))),
		forms(xacParseLisp(readFile(source)))(),
		xacLetOk(
			(projected(xacVerifyProjectForms(forms, nil, 0, map[any]any{})))(),
			func() any {
				laws := alTail(projected)
				if (laws == 0) {
					return alCons(true, alCons(source, laws))
				} else {
					runtimeSrc := xacPathJoin(dir, "runtime.aln")
					runtimeForms := alHead(projected)
					runtimeText := formatProgram(runtimeForms)
					return xacLetOk(
						roundtrip(xacParseLisp(runtimeText))(),
						func() any {
							if alEqual(roundtrip, runtimeForms) {
								writeFile(runtimeSrc, runtimeText)
								return alCons(true, alCons(runtimeSrc, laws))
							} else {
								return alCons(nil, "runtime source projection changed an executable form")
							}
						}(),
					)
				}
			}(),
		),
	)
}

// Count functions with any contract/refinement and top-level law declarations across a parsed program.
func xacCountNativeLoop(forms []any, sAcc int64, lAcc int64, curMod any, baseTmap XacStrIntMap, tmap XacStrIntMap, mexps XacOpts, mtyps XacModTypeMap) struct{ Head int64; Tail int64 } {
	if (forms == nil) {
		return alCons(sAcc, lAcc)
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) &&
			alEq(alHead(f), alSym("module")) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f))) &&
			pairp(alTail(alTail(f)))) {
			mname := stringDowncase(alStr(alHead(alTail(f))))
			mt := alGet(mtyps, mname)
			modT0 := func() any { if (mt == nil) { return baseTmap }; return xacBindImportedTkeys(mapKeys(mt), mname, nil, true, baseTmap) }()
			modT := xacResolveImpTmapLoop(alTail(alTail(f)), mname, modT0, mexps, mtyps)
			sub := xacCountNativeLoop(alTail(alTail(f)), 0, 0, mname, modT, modT, mexps, mtyps)
			return xacCountNativeLoop(
				rem,
				(sAcc + alHead(sub)),
				(lAcc + alTail(sub)),
				curMod,
				baseTmap,
				tmap,
				mexps,
				mtyps,
			)
		} else if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			nt := xacApplyImpTypes(f, curMod, tmap, mexps, mtyps)
			return xacCountNativeLoop(rem, sAcc, lAcc, curMod, baseTmap, nt, mexps, mtyps)
		} else if alTruthy(xacIsLawFormP(f)) {
			return xacCountNativeLoop(rem, sAcc, (lAcc + 1), curMod, baseTmap, tmap, mexps, mtyps)
		} else if alTruthy(xacIsImplFormP(f)) {
			sub := xacCountNativeLoop(xacImplClauses(f), 0, 0, curMod, baseTmap, tmap, mexps, mtyps)
			return xacCountNativeLoop(
				rem,
				(sAcc + alHead(sub)),
				(lAcc + alTail(sub)),
				curMod,
				baseTmap,
				tmap,
				mexps,
				mtyps,
			)
		} else {
			return xacCountNativeLoop(
				rem,
				func() any { if alTruthy(xacDefunHasAnyContractWith(f, tmap)) { return (sAcc + 1) }; return sAcc }(),
				lAcc,
				curMod,
				baseTmap,
				tmap,
				mexps,
				mtyps,
			)
		}
	}
}

// Parse a source file and count declared specs and laws for --verify-native completeness checks.
// !caps: !fs-ro
func xacCountNativeSpecsAndLawsFile(path string) XacResult[any] {
	return xacLetOkWith(
		e(alCons(nil, alCat("parse error in ", path, ": ", e))),
		forms(xacParseLisp(readFile(path)))(),
		func() any {
			st := xacCollectModTdeclsState(forms, nil, map[any]any{}, map[any]any{})
			baseT := alHead(st)
			mtyps := alTail(st)
			topT := xacResolveImpTmapLoop(forms, nil, baseT, map[any]any{}, mtyps)
			return alCons(true, xacCountNativeLoop(forms, 0, 0, nil, baseT, topT, map[any]any{}, mtyps))
		}(),
	)
}

// Advance past consecutive ASCII decimal digits starting at index i.
func xacScanDigitsEnd(s string, i int64, n int64) int64 {
	if ((i < n) && (alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xacScanDigitsEnd(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Find the first whitespace-delimited key=<uint> metric in tool output.
func xacExtractStatUintLoop(text string, key string, klen int64, start int64) any {
	hit := xacStrFindFrom(text, key, start)
	if (hit < 0) {
		return nil
	} else {
		okBnd := alOr((hit == 0), func() any { return xacWsByteP(alAt(text, alWrap((hit - 1)))) })
		dstart := alWrap((hit + klen))
		if alTruthy(okBnd) {
			dend := xacScanDigitsEnd(text, dstart, alLen(text))
			numS := alSub(text, dstart, dend)
			if ((dend > dstart) && ((dend == alLen(text)) || alTruthy(xacWsByteP(alAt(text, dend))))) {
				return xacParseUint(numS)
			} else {
				return xacExtractStatUintLoop(text, key, klen, dstart)
			}
		} else {
			return xacExtractStatUintLoop(text, key, klen, dstart)
		}
	}
}

// Extract the first unsigned integer metric matching key from verifier or optimizer stats output.
func xacExtractStatUint(text string, key string) any {
	return xacExtractStatUintLoop(text, key, alLen(key), 0)
}

// Scan tool output for the last whitespace-delimited key=<uint> metric to resist forged earlier lines.
func xacExtractStatUintLastLoop(text string, key string, klen int64, start int64, lastV any) any {
	hit := xacStrFindFrom(text, key, start)
	if (hit < 0) {
		return lastV
	} else {
		okBnd := alOr((hit == 0), func() any { return xacWsByteP(alAt(text, alWrap((hit - 1)))) })
		dstart := alWrap((hit + klen))
		if alTruthy(okBnd) {
			dend := xacScanDigitsEnd(text, dstart, alLen(text))
			numS := alSub(text, dstart, dend)
			v := func() any { if ((dend > dstart) && ((dend == alLen(text)) || alTruthy(xacWsByteP(alAt(text, dend))))) { return xacParseUint(numS) }; return nil }()
			return xacExtractStatUintLastLoop(
				text,
				key,
				klen,
				func() any { if (v == nil) { return dstart }; return dend }(),
				func() any { if (v == nil) { return lastV }; return v }(),
			)
		} else {
			return xacExtractStatUintLastLoop(text, key, klen, dstart, lastV)
		}
	}
}

// Extract the final unsigned integer metric matching key from verifier or optimizer stats output.
func xacExtractStatUintLast(text string, key string) any {
	return xacExtractStatUintLastLoop(text, key, alLen(key), 0, nil)
}

// Return the first existing regular file path from a candidate list.
// !caps: (!fs-ro !try)
func xacProbeRegular(paths XacStrList) any {
	if (paths == nil) {
		return nil
	} else if alTruthy(xacRegularFileP(alHead(paths))) {
		return alHead(paths)
	} else {
		return xacProbeRegular(alTail(paths))
	}
}

// Locate bench/verify/alien_opt_rules.lean relative to the running binary for --verify --opt certification.
// !caps: (!fs-ro !exec !try)
func xacResolveOptRulesLean(selfDir string) any {
	d := xacRealSelfDir(selfDir)
	if alTruthy(xacAbsPathP(d)) {
		return xacProbeRegular(
			[]any{
				xacPathJoin(d, "../bench/verify/alien_opt_rules.lean"),
				xacPathJoin(d, "bench/verify/alien_opt_rules.lean"),
			},
		)
	} else {
		return nil
	}
}

// Check whether a list of strings contains an exact match for needle.
func xacStrListContainsP(xs XacStrList, needle string) bool {
	return xacListContainsP(xs, needle)
}

// Check whether string s ends with suffix suf.
func xacStrEndsWithP(s string, suf string) bool {
	slen := alLen(s)
	suflen := alLen(suf)
	return ((slen >= suflen) && alEqual(alSub(s, alWrap((slen - suflen)), slen), suf))
}

// Check whether string s starts with prefix pfx.
func xacStrStartsWithP(s string, pfx string) bool {
	slen := alLen(s)
	plen := alLen(pfx)
	return ((slen >= plen) && alEqual(alSub(s, 0, plen), pfx))
}

// Tail-recursively count elements of a list matching a pure predicate.
func xacListCountP[A any](xs []A, pred func(A) bool, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return xacListCountP(
			alTail(xs),
			pred,
			func() any { if alTruthy(pred(alHead(xs))) { return (acc + 1) }; return acc }(),
		)
	}
}

// Count optimizer soundness theorems matching the opt_*_sound naming convention.
func xacCountOptSoundThms(thmNames XacStrList, acc int64) int64 {
	return xacListCountP(
		thmNames,
		func(nm any) any {
			return alAnd(xacStrStartsWithP(nm, "opt_"), func() any { return xacStrEndsWithP(nm, "_sound") })
		},
		acc,
	)
}

// Run alien-opt with --emit-lean-proof for --verify --opt, asserting rewritten == verified and disallowing --opt-laws.
// !caps: (!io !fs !exec !try)
func xacRunOptForVerify(opts XacOpts, selfDir string, srcPath string) XacResult[any] {
	if (!(alGet(opts, "opt-laws") == nil)) {
		return alCons(nil, "--verify --opt does not allow --opt-laws (custom uncertified rewrite laws cannot be kernel-certified)")
	} else {
		return xacLetOk(
			(optBin(xacResolveOptBin(opts, selfDir)))(tmpDir(xacMktempDir("xa_cli_opt"))),
			func() any {
				tmpOpt := xacPathJoin(tmpDir, "opt.aln")
				tmpCert := xacPathJoin(tmpDir, "opt_cert.lean")
				wantStats := alGet(opts, "opt-stats")
				cmd := []any{optBin, "--file", srcPath, "--out", tmpOpt, "--emit-lean-proof", tmpCert, "--stats"}
				ex := sysExec(cmd, "")
				rc := nth(0, ex)
				out := nth(1, ex)
				err := nth(2, ex)
				if ((!(rc == 0)) || (!alTruthy(xacRegularFileP(tmpOpt))) || (!alTruthy(xacRegularFileP(tmpCert)))) {
					xacRmTempDir(tmpDir)
					if (alGet(opts, "json") == nil) {
						xacForwardIo(out, err)
					}
					return alCons(nil, func() any { if alTruthy(alGet(opts, "json")) { return xacPickErrMsg(out, err, "alien-opt proof-carrying optimization failed") }; return "alien-opt proof-carrying optimization failed" }())
				} else {
					combined := alCat(out, "\n", err)
					rw := xacExtractStatUint(combined, "rewritten=")
					vf := xacExtractStatUint(combined, "verified=")
					if ((rw == nil) || (vf == nil) || (!(rw == vf))) {
						xacSafeUnlink(tmpOpt)
						xacSafeUnlink(tmpCert)
						xacRmTempDir(tmpDir)
						return alCons(nil, alCat("alien-opt rewrite verification failed (rewritten=", func() any { if (rw == nil) { return "missing" }; return alStr(rw) }(), ", verified=", func() any { if (vf == nil) { return "missing" }; return alStr(vf) }(), ")"))
					} else {
						if (alTruthy(wantStats) && (alGet(opts, "json") == nil)) {
							xacWriteStdout(out)
							xacWriteStderr(err)
						}
						return alCons(true, []any{alCons(tmpDir, tmpOpt), rw})
					}
				}
			}(),
		)
	}
}

// Lex Lean 4 source (handling comments, raw/interpolated strings, and guillemets) to collect public theorems, namespace, and forbidden tokens.
func xacLeanScanLoop(s string, i int64, n int64, thm int64, thmNames XacStrList, forb XacStrList, modName string, expect int64, istk []int64) []any {
	if (i >= n) {
		return []any{
			thm,
			reverse(thmNames),
			reverse(forb),
			func() any { if (alLen(modName) == 0) { return "AlienExtracted" }; return modName }(),
		}
	} else {
		c := alAt(s, i)
		if ((c == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 45)) {
			return xacLeanScanLoop(
				s,
				xacLeanSkipLineComment(s, alWrap((i + 2)), n),
				n,
				thm,
				thmNames,
				forb,
				modName,
				expect,
				istk,
			)
		} else if ((c == 47) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 45)) {
			return xacLeanScanLoop(
				s,
				xacLeanSkipBlockComment(s, alWrap((i + 2)), n, 1),
				n,
				thm,
				thmNames,
				forb,
				modName,
				expect,
				istk,
			)
		} else if ((c == 194) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 171)) {
			return xacLeanScanLoop(s, alWrap((i + 2)), n, thm, thmNames, forb, modName, expect, istk)
		} else if ((c == 194) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 187)) {
			return xacLeanScanLoop(s, alWrap((i + 2)), n, thm, thmNames, forb, modName, 0, istk)
		} else if ((c == 123) && (!(istk == nil))) {
			return xacLeanScanLoop(
				s,
				alWrap((i + 1)),
				n,
				thm,
				thmNames,
				forb,
				modName,
				0,
				alCons(alWrap((alHead(istk) + 1)), alTail(istk)),
			)
		} else if ((c == 125) && (!(istk == nil))) {
			if (alHead(istk) == 0) {
				ir := xacLeanSkipInterpStr(s, alWrap((i + 1)), n)
				if alTruthy(alHead(ir)) {
					return xacLeanScanLoop(s, alTail(ir), n, thm, thmNames, forb, modName, 0, istk)
				} else {
					return xacLeanScanLoop(s, alTail(ir), n, thm, thmNames, forb, modName, 0, alTail(istk))
				}
			} else {
				return xacLeanScanLoop(
					s,
					alWrap((i + 1)),
					n,
					thm,
					thmNames,
					forb,
					modName,
					0,
					alCons(alWrap((alHead(istk) - 1)), alTail(istk)),
				)
			}
		} else if ((c == 33) &&
			(alWrap((i + 1)) < n) &&
			(alAt(s, alWrap((i + 1))) == 34) &&
			(i > 0) &&
			alTruthy(xacLeanIdentCharP(alAt(s, alWrap((i - 1)))))) {
			ir := xacLeanSkipInterpStr(s, alWrap((i + 2)), n)
			if alTruthy(alHead(ir)) {
				return xacLeanScanLoop(s, alTail(ir), n, thm, thmNames, forb, modName, 0, alCons(0, istk))
			} else {
				return xacLeanScanLoop(s, alTail(ir), n, thm, thmNames, forb, modName, 0, istk)
			}
		} else if ((c == 114) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 35)) {
			hr := xacLeanCountHashes(s, alWrap((i + 1)), n, 0)
			hashes := alHead(hr)
			qpos := alTail(hr)
			if ((hashes > 0) && (qpos < n) && (alAt(s, qpos) == 34)) {
				return xacLeanScanLoop(
					s,
					xacLeanSkipRawStr(s, alWrap((qpos + 1)), n, hashes),
					n,
					thm,
					thmNames,
					forb,
					modName,
					0,
					istk,
				)
			} else {
				end := xacLeanScanIdentEnd(s, alWrap((i + 1)), n)
				tok := alSub(s, i, end)
				nforb := func() any { if alTruthy(xacLeanForbiddenTokP(tok)) { return alCons(tok, forb) }; return forb }()
				if (expect == 1) {
					return xacLeanScanLoop(s, end, n, (thm + 1), alCons(tok, thmNames), nforb, modName, 0, istk)
				} else if (expect == 2) {
					mn := func() any { if (alLen(modName) == 0) { return tok }; return modName }()
					return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, mn, 0, istk)
				} else {
					return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 0, istk)
				}
			}
		} else if (c == 34) {
			return xacLeanScanLoop(
				s,
				xacLeanSkipStr(s, alWrap((i + 1)), n),
				n,
				thm,
				thmNames,
				forb,
				modName,
				0,
				istk,
			)
		} else if (c == 39) {
			return xacLeanScanLoop(
				s,
				xacLeanSkipChar(s, alWrap((i + 1)), n),
				n,
				thm,
				thmNames,
				forb,
				modName,
				0,
				istk,
			)
		} else if alTruthy(xacLeanIdentStartP(c)) {
			end := xacLeanScanIdentEnd(s, alWrap((i + 1)), n)
			tok := alSub(s, i, end)
			nforb := func() any { if alTruthy(xacLeanForbiddenTokP(tok)) { return alCons(tok, forb) }; return forb }()
			if (expect == 1) {
				return xacLeanScanLoop(s, end, n, (thm + 1), alCons(tok, thmNames), nforb, modName, 0, istk)
			} else if (expect == 2) {
				mn := func() any { if (alLen(modName) == 0) { return tok }; return modName }()
				return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, mn, 0, istk)
			} else if alEqual(tok, "private") {
				return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 3, istk)
			} else if alEqual(tok, "theorem") {
				return xacLeanScanLoop(
					s,
					end,
					n,
					thm,
					thmNames,
					nforb,
					modName,
					func() any { if (expect == 3) { return 0 }; return 1 }(),
					istk,
				)
			} else if alEqual(tok, "namespace") {
				return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 2, istk)
			} else {
				return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 0, istk)
			}
		} else if alTruthy(xacWsByteP(c)) {
			return xacLeanScanLoop(s, alWrap((i + 1)), n, thm, thmNames, forb, modName, expect, istk)
		} else {
			return xacLeanScanLoop(s, alWrap((i + 1)), n, thm, thmNames, forb, modName, 0, istk)
		}
	}
}

// A `<fn>_spec` theorem name: the extracted proof of a declared user contract. Such a theorem is never a
// synthetic helper, whatever namespace its function lives in.
func xacSpecSuffixP(tname string) bool {
	return alAnd((alLen(tname) >= 6), func() any { return xacStrEndsWithP(tname, "_spec") })
}

// Identify built-in extracted Lean 4 prelude helper theorems, and the synthetic Wave-T9C `__xat_*`
// monomorphized trait helpers, excluded from user theorem counts. A `*_spec` theorem is excluded from that
// exclusion: `__xat_impl_<trait>_<ty>_<method>_spec` proves a contract the user declared on a trait impl
// method, so dropping it would let the proof-count gate pass a program whose contract was never proved.
func xacPreludeThmP(tname string) bool {
	return alOr(
		alEqual(tname, "aTruth_aBool"),
		func() any {
			return alOr(
				alEqual(tname, "aTruth_if_true_nil"),
				func() any {
					return alOr(
						xacStrStartsWithP(tname, "__xal_vlen_"),
						func() any {
							return alOr(
								alAnd(
									xacStrStartsWithP(tname, "__xat_"),
									func() any {
										return (!alTruthy(xacSpecSuffixP(tname)))
									},
								),
								func() any {
									return (alEqual(tname, "aMapGetList_remove_ne") ||
										alEqual(tname, "aMapGetOrList_remove_ne") ||
										alEqual(tname, "aMapAnyDataTagCmp_sym") ||
										alEqual(tname, "aMapAnyDataTagCmp_str") ||
										alEqual(tname, "aMapAnyDataTagCmp_nil") ||
										alEqual(tname, "aMapHasList_put_eq") ||
										alEqual(tname, "aMapHasList_put_ne") ||
										alEqual(tname, "aMapHasList_remove_eq") ||
										alEqual(tname, "aMapHasList_remove_ne") ||
										alEqual(tname, "aI64VecLenTyped_set") ||
										alEqual(tname, "aI32VecLenTyped_set") ||
										alEqual(tname, "aU8VecLenTyped_set") ||
										alEqual(tname, "aF32VecLenTyped_set") ||
										alEqual(tname, "aF32VecLenTyped_scale"))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Identify non-prelude extracted Lean 4 contract specification theorems ending in '_spec'.
func xacSpecThmP(tname string) bool {
	return alAnd(xacSpecSuffixP(tname), func() any { return (!alTruthy(xacPreludeThmP(tname))) })
}

// Count extracted user *_spec contract theorems in a scanned Lean 4 file.
func xacCountSpecThms(thmNames XacStrList, acc int64) int64 {
	return xacListCountP(thmNames, xacSpecThmP, acc)
}

// Count non-prelude theorems in a scanned Lean 4 file.
func xacCountUserThms(thmNames XacStrList, acc int64) int64 {
	return xacListCountP(
		thmNames,
		func(nm any) any {
			return (!alTruthy(xacPreludeThmP(nm)))
		},
		acc,
	)
}

// Count extracted law_* theorems in a scanned Lean 4 file.
func xacCountLawThms(thmNames XacStrList, acc int64) int64 {
	return xacListCountP(
		thmNames,
		func(nm any) any {
			return xacStrStartsWithP(nm, "law_")
		},
		acc,
	)
}

// Count theorems that are contract specs or laws, each ONCE (F4): a law named `foo-spec` (theorem `law_foo_spec`)
// must not satisfy both counts and so mask a contract whose spec theorem the extractor dropped.
func xacCountSpecOrLawThms(thmNames XacStrList, acc int64) int64 {
	return xacListCountP(
		thmNames,
		func(nm any) any {
			return alOr(xacSpecThmP(nm), func() any { return xacStrStartsWithP(nm, "law_") })
		},
		acc,
	)
}

// Scan a Lean 4 source buffer inside a fresh arena and return theorem list, forbidden tokens, and namespace.
func xacLeanScanTokens(s any) []any {
	if (s == nil) {
		return []any{0, nil, nil, "AlienExtracted"}
	} else {
		// with-arena
		return xacLeanScanLoop(s, 0, alLen(s), 0, nil, nil, "", 0, nil)
	}
}

// Generate '#print axioms <mod>.<thm>' lines for every theorem to be checked by the Lean 4 kernel.
func xacBuildPrintAxiomsLoop(modName string, thmNames XacStrList, acc XacStrList) string {
	if (thmNames == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xacBuildPrintAxiomsLoop(
			modName,
			alTail(thmNames),
			alCons(alCat("#print axioms ", modName, ".", alHead(thmNames), "\n"), acc),
		)
	}
}

// Whitelist the three standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound).
func xacAllowedAxiomP(ax string) bool {
	return (alEqual(ax, "propext") || alEqual(ax, "Classical.choice") || alEqual(ax, "Quot.sound"))
}

// Advance past LF, CR, or CRLF at nl to the start index of the following line.
// local
func xacNextLinePos(s string, nl int64, n int64) int64 {
	if (nl >= n) {
		return n
	} else if ((alAt(s, nl) == 13) && (alWrap((nl + 1)) < n) && (alAt(s, alWrap((nl + 1))) == 10)) {
		return alWrap((nl + 2))
	} else {
		return alWrap((nl + 1))
	}
}

// Verify every byte in a reported Lean theorem name is printable non-whitespace without brackets or double quotes.
// local
func xacAxiomThmNameOkLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c <= 32) || (c == 127) || (c == 91) || (c == 93) || (c == 34)) {
			return nil
		} else {
			return xacAxiomThmNameOkLoop(s, alWrap((i + 1)), n)
		}
	}
}

// Check whether a continuation line starts with horizontal whitespace and holds non-whitespace content.
// local
func xacAxiomContLineP(line string) bool {
	return ((alLen(line) > 0) &&
		((alAt(line, 0) == 32) || (alAt(line, 0) == 9)) &&
		(alLen(xacTrim(line)) > 0))
}

// Join bounded indented continuation lines from the opening '[' tail through the closing ']', failing closed on malformed wraps.
// local
func xacCollectAxiomBody(text string, seg string, pos int64, n int64, contRem int64, tname string, acc XacStrList) XacResult[any] {
	nestedLb := xacStrFindFrom(seg, "[", 0)
	rb := xacStrFindFrom(seg, "]", 0)
	if (nestedLb >= 0) {
		return alCons(nil, alCat("malformed Lean axiom report: nested '[' in ", tname))
	} else if (rb >= 0) {
		if (!(alWrap((rb + 1)) == alLen(seg))) {
			return alCons(nil, alCat("malformed Lean axiom report: trailing text after ']' in ", tname))
		} else {
			body := bytesConcat(reverse(alCons(alSub(seg, 0, rb), acc)))
			return alCons(true, alCons(body, pos))
		}
	} else if (contRem <= 0) {
		return alCons(nil, alCat("malformed Lean axiom report: too many continuation lines in ", tname))
	} else if (pos >= n) {
		return alCons(nil, alCat("malformed Lean axiom report: unclosed '[' in ", tname))
	} else {
		nl2 := xacFindNl(text, pos, n)
		cln := alSub(text, pos, nl2)
		nxt2 := xacNextLinePos(text, nl2, n)
		if (!alTruthy(xacAxiomContLineP(cln))) {
			return alCons(nil, alCat("malformed Lean axiom report: unclosed '[' in ", tname))
		} else {
			return xacCollectAxiomBody(
				text,
				cln,
				nxt2,
				n,
				alWrap((contRem - 1)),
				tname,
				alCons("\n", alCons(seg, acc)),
			)
		}
	}
}

// Check whether a trimmed axiom token contains embedded ASCII whitespace (e.g. a missing comma).
// local
func xacHasWsLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if alTruthy(xacWsByteP(alAt(s, i))) {
		return true
	} else {
		return xacHasWsLoop(s, alWrap((i + 1)), n)
	}
}

// Parse and validate a non-empty comma-separated Lean 4 axiom list against the allowed axiom whitelist.
func xacSplitCheckAxiomsLoop(s string, i int64, n int64, accOk bool) any {
	if (i > n) {
		return accOk
	} else {
		comma := xacStrFindFrom(s, ",", i)
		end := func() any { if (comma < 0) { return n }; return comma }()
		item := xacTrim(alSub(s, i, end))
		nxt := func() any { if (comma < 0) { return alWrap((n + 1)) }; return alWrap((comma + 1)) }()
		if (alLen(item) == 0) {
			return alCons(nil, "")
		} else if alTruthy(xacHasWsLoop(item, 0, alLen(item))) {
			return alCons(nil, " ")
		} else if alTruthy(xacAllowedAxiomP(item)) {
			return xacSplitCheckAxiomsLoop(s, nxt, n, true)
		} else {
			return alCons(nil, item)
		}
	}
}

// Extract the column-0 single-quoted theorem name ending at pos from a Lean 4 '#print axioms' output line.
func xacExtractQuotedThm(line string, pos int64) any {
	if ((pos <= 1) || (pos >= alLen(line)) || (!(alAt(line, 0) == 39)) || (!(alAt(line, pos) == 39))) {
		return nil
	} else {
		tname := alSub(line, 1, pos)
		if alTruthy(xacAxiomThmNameOkLoop(tname, 0, alLen(tname))) {
			return tname
		} else {
			return nil
		}
	}
}

// Parse all '#print axioms' lines (including bounded multi-line wrapped lists) from Lean 4 output, rejecting malformed reports or forbidden axioms.
func xacScanAxiomLines(text string, i int64, n int64, reported XacStrSet) XacResult[any] {
	if (i >= n) {
		return alCons(true, reported)
	} else {
		nl := xacFindNl(text, i, n)
		line := alSub(text, i, nl)
		nxt := xacNextLinePos(text, nl, n)
		depPos := xacStrFindFrom(line, "' depends on axioms: [", 0)
		noaxPos := xacStrFindFrom(line, "' does not depend on any axioms", 0)
		if (alLen(xacTrim(line)) == 0) {
			return xacScanAxiomLines(text, nxt, n, reported)
		} else if (depPos >= 0) {
			tname := xacExtractQuotedThm(line, depPos)
			if (tname == nil) {
				return alCons(nil, alCat("malformed Lean axiom report: ", line))
			} else {
				return xacLetOk(
					(collected(
						xacCollectAxiomBody(
							text,
							alSub(line, alWrap((depPos + 22)), alLen(line)),
							nxt,
							n,
							8,
							tname,
							nil,
						),
					))(),
					func() any {
						axBody := alHead(collected)
						nextI := alTail(collected)
						chk := xacSplitCheckAxiomsLoop(axBody, 0, alLen(axBody), nil)
						if (!(alEq(chk, true))) {
							if (pairp(chk) && (alLen(alTail(chk)) == 0)) {
								return alCons(nil, alCat("malformed Lean axiom report: empty axiom entry in ", tname))
							} else if (pairp(chk) && alEqual(alTail(chk), " ")) {
								return alCons(nil, alCat("malformed Lean axiom report: missing comma in ", tname))
							} else {
								return alCons(nil, alCat("forbidden Lean axiom in ", tname, ": ", func() any { if pairp(chk) { return alTail(chk) }; return axBody }()))
							}
						} else {
							return xacScanAxiomLines(text, nextI, n, alPut(reported, tname, true))
						}
					}(),
				)
			}
		} else if (noaxPos >= 0) {
			tname := xacExtractQuotedThm(line, noaxPos)
			if ((tname == nil) || (!(alWrap((noaxPos + 31)) == alLen(line)))) {
				return alCons(nil, alCat("malformed Lean axiom report: ", line))
			} else {
				return xacScanAxiomLines(text, nxt, n, alPut(reported, tname, true))
			}
		} else {
			return alCons(nil, alCat("malformed Lean axiom report: ", line))
		}
	}
}

// Verify that every expected theorem in mod-name appeared in Lean 4's '#print axioms' output.
func xacCheckAllThmsReported(modName string, thmNames XacStrList, reported XacStrSet) XacResult[any] {
	if (thmNames == nil) {
		return alCons(true, nil)
	} else {
		full := alCat(modName, ".", alHead(thmNames))
		if alHas(reported, full) {
			return xacCheckAllThmsReported(modName, alTail(thmNames), reported)
		} else {
			return alCons(nil, alCat("missing Lean #print axioms verification for ", full))
		}
	}
}

// Confirm Lean 4 reported axioms for every theorem and depended only on whitelisted kernel axioms.
func xacVerifyAxiomsOutput(fullK string, modName string, thmNames XacStrList) XacResult[any] {
	return xacLetOk(
		(reported(xacScanAxiomLines(fullK, 0, alLen(fullK), map[any]any{})))(),
		xacCheckAllThmsReported(modName, thmNames, reported),
	)
}

// Kernel-check alien_opt_rules.lean and the emitted AlienOptCert Lean certificate with zero sorry/warnings/forbidden axioms.
// !caps: (!fs-ro !exec !try)
func xacVerifyOptCert(leanExe string, optDir string, selfDir string, expectedRw int64) XacResult[any] {
	certPath := xacPathJoin(optDir, "opt_cert.lean")
	if (!alTruthy(xacRegularFileP(certPath))) {
		return alCons(nil, "alien-opt did not emit Lean proof certificate")
	} else {
		certTxt := readFile(certPath)
		toks := xacLeanScanTokens(certTxt)
		thmNames := alAt(toks, 1)
		thmCnt := xacProperListLenLoop(thmNames, 0)
		soundCnt := xacCountOptSoundThms(thmNames, 0)
		forb := alAt(toks, 2)
		modName := alAt(toks, 3)
		if (!(forb == nil)) {
			return alCons(nil, alCat("alien-opt Lean certificate contains forbidden token (", alHead(forb), ")"))
		} else if (!(alEqual(modName, "AlienOptCert"))) {
			return alCons(nil, alCat("alien-opt Lean certificate has unexpected namespace: ", modName))
		} else if ((!(alTruthy(xacStrListContainsP(thmNames, "opt_cert_laws_certified")))) ||
			(!(alTruthy(xacStrListContainsP(thmNames, "opt_cert_steps_certified"))))) {
			return alCons(nil, "alien-opt Lean certificate missing opt_cert_laws_certified / opt_cert_steps_certified")
		} else if ((thmCnt < (2 + expectedRw)) || (soundCnt < expectedRw)) {
			return alCons(nil, alCat("alien-opt Lean certificate incomplete: opt_theorems=", alStr(thmCnt), " (opt_*_sound=", alStr(soundCnt), "), required >= ", alStr((2 + expectedRw)), " for rewritten=", alStr(expectedRw)))
		} else {
			rulesPath := xacResolveOptRulesLean(selfDir)
			if (rulesPath == nil) {
				return alCons(nil, "bench/verify/alien_opt_rules.lean not found (required for --verify --opt)")
			} else {
				rulesToks := xacLeanScanTokens(readFile(rulesPath))
				rulesThms := alAt(rulesToks, 1)
				rulesForb := alAt(rulesToks, 2)
				rulesMod := alAt(rulesToks, 3)
				if (!(rulesForb == nil)) {
					return alCons(nil, alCat("alien_opt_rules.lean contains forbidden token (", alHead(rulesForb), ")"))
				} else if ((!(alEqual(rulesMod, "AlienOptRules"))) || (rulesThms == nil)) {
					return alCons(nil, alCat("alien_opt_rules.lean missing AlienOptRules theorems (mod=", rulesMod, ")"))
				} else {
					rulesDir := xacDirname(rulesPath)
					oleanPath := xacPathJoin(optDir, "alien_opt_rules.olean")
					exR := sysExec([]any{leanExe, "-R", rulesDir, "-o", oleanPath, rulesPath}, "")
					rcR := nth(0, exR)
					outR := nth(1, exR)
					errR := nth(2, exR)
					fullR := alCat(outR, "\n", errR)
					btSorry := alCat("uses ", bytesByte(96), "sorry", bytesByte(96))
					if ((!(rcR == 0)) || (!alTruthy(xacRegularFileP(oleanPath)))) {
						return alCons(nil, xacPickLeanErrMsg(outR, errR, "Lean 4 compilation of alien_opt_rules.lean failed"))
					} else if (alTruthy(xacStrContainsP(fullR, "sorryAx")) ||
						alTruthy(xacStrContainsP(fullR, "uses 'sorry'")) ||
						alTruthy(xacStrContainsP(fullR, btSorry))) {
						return alCons(nil, "alien_opt_rules.lean output references sorryAx/sorry")
					} else if alTruthy(xacHasLeanWarningP(fullR)) {
						return alCons(nil, xacPickLeanErrMsg(outR, errR, "alien_opt_rules.lean emitted a Lean 4 warning"))
					} else {
						return xacLetOkWith(
							e(alCons(nil, alCat("alien_opt_rules.lean axiom check failed: ", e))),
							(_rules(xacVerifyAxiomsOutput(fullR, rulesMod, rulesThms)))(),
							func() any {
								exC := sysExec([]any{"/usr/bin/env", alCat("LEAN_PATH=", optDir), leanExe, certPath}, "")
								rcC := nth(0, exC)
								outC := nth(1, exC)
								errC := nth(2, exC)
								fullC := alCat(outC, "\n", errC)
								if (!(rcC == 0)) {
									return alCons(nil, xacPickLeanErrMsg(outC, errC, "Lean 4 kernel verification of alien-opt certificate failed"))
								} else if (alTruthy(xacStrContainsP(fullC, "sorryAx")) ||
									alTruthy(xacStrContainsP(fullC, "uses 'sorry'")) ||
									alTruthy(xacStrContainsP(fullC, btSorry))) {
									return alCons(nil, "alien-opt Lean certificate output references sorryAx/sorry")
								} else if alTruthy(xacHasLeanWarningP(fullC)) {
									return alCons(nil, xacPickLeanErrMsg(outC, errC, "alien-opt Lean certificate emitted a Lean 4 warning"))
								} else {
									return xacLetOkWith(
										e(alCons(nil, alCat("alien-opt certificate axiom check failed: ", e))),
										(_ax(xacVerifyAxiomsOutput(fullC, modName, thmNames)))(),
										alCons(true, thmCnt),
									)
								}
							}(),
						)
					}
				}
			}
		}
	}
}

// Fingerprint the verified source with SHA-256 and print the --verify success report in JSON or text format.
// !caps: (!io !fs !exec)
func xacEmitVerifyOk(opts XacOpts, path string, source string, contracts int64, theorems int64, optThms int64, leanLines int64, t0 int64) int64 {
	hashLine := xacMacroDigest(readFile(source))
	ms := xacFormatMs((sysTimeNs() - t0))
	if (alLen(hashLine) < 64) {
		return xacErrOpts(opts, "verify", "could not fingerprint checked source", 1, t0)
	} else {
		digest := alSub(hashLine, 0, 64)
		if alTruthy(alGet(opts, "json")) {
			print(
				bytesConcat(
					[]any{
						"{\"ok\":true,\"stage\":\"verify\",\"file\":",
						xacJsonStr(path),
						",\"source_sha256\":",
						xacJsonStr(digest),
						",\"optimized_contracts_checked\":",
						func() any { if alTruthy(alGet(opts, "opt")) { return "true" }; return "false" }(),
						",\"pure\":true,\"caps\":\"none\",\"lean_exit\":0,\"contracts\":",
						alStr(contracts),
						",\"theorems\":",
						alStr(theorems),
						func() any { if (optThms > 0) { return alCat(",\"opt_theorems\":", alStr(optThms)) }; return "" }(),
						",\"sorry\":0,\"lean_lines\":",
						alStr(leanLines),
						",\"ms\":",
						ms,
						"}",
					},
				),
			)
		} else {
			print(alCat("[VERIFIED] ", path, " (SHA-256 ", digest, ")", ": pure --caps none OK, Lean 4 kernel exit=0", ", contracts=", alStr(contracts), ", theorems=", alStr(theorems), func() any { if (optThms > 0) { return alCat(", opt_theorems=", alStr(optThms)) }; return "" }(), ", sorry=0 (", alStr(leanLines), " lines) in ", ms, " ms"))
		}
		return 0
	}
}

// Extract the (module-helper-pruned) source via alien-lean, check forbidden tokens and theorem counts, append #print axioms, and run the Lean 4 kernel.
// !caps: (!io !fs !exec !try)
func xacVerifyLeanKernel(opts XacOpts, fileP string, leanBin string, leanExe string, workSrc string, contractsCnt int64, lawsCnt int64, optThms int64, t0 int64, emitOk bool) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "verify", e, 1, t0)),
		leanDir(xacMktempDir("xa_ver_lean"))(),
		func() any {
			tmpLean := xacPathJoin(leanDir, "verify.lean")
			pr := xacPruneVerifyFile(workSrc, leanDir, "lean_input")
			exGen := func() any { if alTruthy(alHead(pr)) { return sysExec([]any{leanBin, "--file", alTail(pr), "--out", tmpLean, "--stats"}, "") }; return []any{1, "", alTail(pr)} }()
			rcGen := nth(0, exGen)
			outGen := nth(1, exGen)
			errGen := nth(2, exGen)
			if ((!(rcGen == 0)) || (!alTruthy(xacRegularFileP(tmpLean)))) {
				xacRmTempDir(leanDir)
				return xacErrOpts(
					opts,
					"verify",
					xacPickErrMsg(outGen, errGen, "alien-lean failed"),
					func() any { if (rcGen == 0) { return 1 }; return xacNormRc(rcGen) }(),
					t0,
				)
			} else {
				leanTxt := readFile(tmpLean)
				toks := xacLeanScanTokens(leanTxt)
				thmNames := alAt(toks, 1)
				theorems := xacCountUserThms(thmNames, 0)
				specTheorems := xacCountSpecThms(thmNames, 0)
				lawTheorems := xacCountLawThms(thmNames, 0)
				specLawTheorems := xacCountSpecOrLawThms(thmNames, 0)
				forb := alAt(toks, 2)
				modName := alAt(toks, 3)
				leanLines := xacCountLines(leanTxt)
				if (!(forb == nil)) {
					xacRmTempDir(leanDir)
					return xacErrOpts(
						opts,
						"verify",
						alCat("Lean proof contains forbidden construct (", alHead(forb), "): sorry/admit/sorryAx/axiom/opaque/unsafe/implemented_by/extern/partial/native_decide are disallowed"),
						1,
						t0,
					)
				} else if (specTheorems < contractsCnt) {
					xacRmTempDir(leanDir)
					return xacErrOpts(
						opts,
						"verify",
						alCat("Lean proof count (", alStr(specTheorems), ") < declared contracts (", alStr(contractsCnt), ")"),
						1,
						t0,
					)
				} else if (lawTheorems < lawsCnt) {
					xacRmTempDir(leanDir)
					return xacErrOpts(
						opts,
						"verify",
						alCat("Lean law proof count (", alStr(lawTheorems), ") < declared laws (", alStr(lawsCnt), ")"),
						1,
						t0,
					)
				} else if (specLawTheorems < (contractsCnt + lawsCnt)) {
					xacRmTempDir(leanDir)
					return xacErrOpts(
						opts,
						"verify",
						alCat("Lean spec+law proof count (", alStr(specLawTheorems), ") < declared contracts + laws (", alStr((contractsCnt + lawsCnt)), ")"),
						1,
						t0,
					)
				} else {
					if (!(thmNames == nil)) {
						axCmds := xacBuildPrintAxiomsLoop(modName, thmNames, nil)
						writeFile(tmpLean, alCat(leanTxt, "\n", axCmds))
					}
					exK := sysExec([]any{leanExe, tmpLean}, "")
					rcK := nth(0, exK)
					outK := nth(1, exK)
					errK := nth(2, exK)
					xacRmTempDir(leanDir)
					if (!(rcK == 0)) {
						return xacErrOpts(
							opts,
							"verify",
							xacPickLeanErrMsg(outK, errK, "Lean 4 kernel verification failed"),
							xacNormRc(rcK),
							t0,
						)
					} else {
						btSorry := alCat("uses ", bytesByte(96), "sorry", bytesByte(96))
						fullK := alCat(outK, "\n", errK)
						if (alTruthy(xacStrContainsP(fullK, "sorryAx")) ||
							alTruthy(xacStrContainsP(fullK, "uses 'sorry'")) ||
							alTruthy(xacStrContainsP(fullK, btSorry))) {
							return xacErrOpts(opts, "verify", "Lean 4 verification output references sorryAx/sorry", 1, t0)
						} else if alTruthy(xacHasLeanWarningP(fullK)) {
							return xacErrOpts(
								opts,
								"verify",
								xacPickLeanErrMsg(outK, errK, "Lean 4 verification emitted a warning"),
								1,
								t0,
							)
						} else {
							return xacLetOkWith(
								e(xacErrOpts(opts, "verify", e, 1, t0)),
								(_ax(xacVerifyAxiomsOutput(fullK, modName, thmNames)))(),
								func() any { if alTruthy(emitOk) { return xacEmitVerifyOk(opts, fileP, workSrc, contractsCnt, theorems, optThms, leanLines, t0) }; return 0 }(),
							)
						}
					}
				}
			}
		}(),
	)
}

// Project out proof laws, pure-compile with --caps none, and run Lean 4 kernel verification on a snapshot.
// !caps: (!io !fs !exec !try)
func xacVerifyFile(opts XacOpts, compiler string, leanBin string, leanExe string, source string, label string, dir string, contractsCnt int64, optThms int64, t0 int64, emitOk bool) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "verify", e, 1, t0)),
		(runtimeSource(xacVerifyRuntimeSource(source, dir)))(),
		func() any {
			tmpBin := xacPathJoin(dir, "verify_bin")
			optsPure := alDel(alPut(alPut(opts, "caps", "none"), "file", alHead(runtimeSource)), "manifest")
			_ = xacSafeUnlink(tmpBin)
			ex := xacRunElfCompile(optsPure, compiler, tmpBin)
			rc := alHead(ex)
			if ((!(rc == 0)) || (!alTruthy(xacRegularFileP(tmpBin)))) {
				return xacErrOpts(
					opts,
					"verify",
					xacPickErrMsg(alHead(alTail(ex)), nth(2, ex), "pure compilation failed"),
					func() any { if (rc == 0) { return 1 }; return xacNormRc(rc) }(),
					t0,
				)
			} else {
				return xacVerifyLeanKernel(
					opts,
					label,
					leanBin,
					leanExe,
					source,
					contractsCnt,
					alTail(runtimeSource),
					optThms,
					t0,
					emitOk,
				)
			}
		}(),
	)
}

// Snapshot input source, count contracts, and run --verify (certifying alien-opt + both optimized and original snapshots if --opt).
// !caps: (!io !fs !exec !try)
func xacVerifySnapshot(opts XacOpts, selfDir string, compiler string, leanBin string, leanExe string, srcFile string, origLabel string, dir string, t0 int64) int64 {
	source := xacPathJoin(dir, "source.aln")
	_ = writeFile(source, readFile(srcFile))
	return xacLetOkWith(
		e(xacErrOpts(opts, "verify", e, 1, t0)),
		contractsCnt(xacCountContractsFile(source))(),
		func() any {
			if (alGet(opts, "opt") == nil) {
				return xacVerifyFile(
					opts,
					compiler,
					leanBin,
					leanExe,
					source,
					origLabel,
					dir,
					contractsCnt,
					0,
					t0,
					true,
				)
			} else {
				return xacLetOkWith(
					e(xacErrOpts(opts, "verify", e, 1, t0)),
					(optInfo(xacRunOptForVerify(opts, selfDir, source)))(),
					func() any {
						optPair := alAt(optInfo, 0)
						optRw := alAt(optInfo, 1)
						return xacLetOkWith(
							e(
								func() any {
									xacCleanupOptPair(optPair)
									return xacErrOpts(opts, "verify", e, 1, t0)
								}(),
							),
							(optThms(xacVerifyOptCert(leanExe, alHead(optPair), selfDir, optRw)))(),
							func() any {
								rc := xacVerifyFile(
									opts,
									compiler,
									leanBin,
									leanExe,
									alTail(optPair),
									origLabel,
									dir,
									contractsCnt,
									optThms,
									t0,
									nil,
								)
								xacCleanupOptPair(optPair)
								if (rc == 0) {
									return xacVerifyFile(
										opts,
										compiler,
										leanBin,
										leanExe,
										source,
										origLabel,
										dir,
										contractsCnt,
										optThms,
										t0,
										true,
									)
								} else {
									return rc
								}
							}(),
						)
					}(),
				)
			}
		}(),
	)
}

// Run alien-opt for --verify-native --opt and independently prove equivalence via alien-verify --equiv-orig.
// !caps: (!io !fs !exec !try)
func xacRunOptForVerifyNative(opts XacOpts, selfDir string, verifyBin string, srcPath string) XacResult[any] {
	if (!(alGet(opts, "opt-laws") == nil)) {
		return alCons(nil, "--verify-native --opt does not allow --opt-laws (custom uncertified rewrite laws are disallowed)")
	} else {
		return xacLetOk(
			(optBin(xacResolveOptBin(opts, selfDir)))(tmpDir(xacMktempDir("xa_cli_optn"))),
			func() any {
				tmpOpt := xacPathJoin(tmpDir, "opt.aln")
				snapOpt := xacPathJoin(tmpDir, "opt_snap.aln")
				wantStats := alGet(opts, "opt-stats")
				cmd := []any{optBin, "--file", srcPath, "--out", tmpOpt, "--stats"}
				ex := sysExec(cmd, "")
				rc := nth(0, ex)
				out := nth(1, ex)
				err := nth(2, ex)
				if ((!(rc == 0)) || (!alTruthy(xacRegularFileP(tmpOpt))) || alTruthy(xacSymlinkP(tmpOpt))) {
					xacRmTempDir(tmpDir)
					if (alGet(opts, "json") == nil) {
						xacForwardIo(out, err)
					}
					return alCons(nil, func() any { if alTruthy(alGet(opts, "json")) { return xacPickErrMsg(out, err, "alien-opt proof-carrying optimization failed") }; return "alien-opt proof-carrying optimization failed" }())
				} else {
					_snap := writeFile(snapOpt, readFile(tmpOpt))
					_unlk := xacSafeUnlink(tmpOpt)
					combined := alCat(out, "\n", err)
					rw := xacExtractStatUintLast(combined, "rewritten=")
					vf := xacExtractStatUintLast(combined, "verified=")
					if ((rw == nil) || (vf == nil) || (!(rw == vf))) {
						xacRmTempDir(tmpDir)
						return alCons(nil, alCat("alien-opt rewrite verification failed (rewritten=", func() any { if (rw == nil) { return "missing" }; return alStr(rw) }(), ", verified=", func() any { if (vf == nil) { return "missing" }; return alStr(vf) }(), ")"))
					} else {
						exEq := sysExec([]any{verifyBin, "--equiv-orig", srcPath, "--file", snapOpt, "--stats"}, "")
						rcEq := nth(0, exEq)
						outEq := nth(1, exEq)
						errEq := nth(2, exEq)
						combEq := alCat(outEq, "\n", errEq)
						eqRw := xacExtractStatUintLast(combEq, "rewritten=")
						eqCerts := xacExtractStatUintLast(combEq, "kernel_certs=")
						if ((!(rcEq == 0)) || (eqRw == nil) || (eqCerts == nil)) {
							xacRmTempDir(tmpDir)
							return alCons(nil, xacPickErrMsg(outEq, errEq, "alien-verify optimizer equivalence proof failed"))
						} else if (!(rw == eqRw)) {
							xacRmTempDir(tmpDir)
							return alCons(nil, alCat("alien-opt rewrite count mismatch (opt reported rewritten=", alStr(rw), ", verifier observed rewritten=", alStr(eqRw), ")"))
						} else if ((eqRw > 0) && (eqCerts == 0)) {
							xacRmTempDir(tmpDir)
							return alCons(nil, "alien-verify optimizer equivalence produced 0 kernel certificates for rewritten defuns")
						} else {
							if (alTruthy(wantStats) && (alGet(opts, "json") == nil)) {
								xacWriteStdout(out)
								xacWriteStderr(err)
							}
							return alCons(true, []any{alCons(tmpDir, snapOpt), eqRw, eqCerts})
						}
					}
				}
			}(),
		)
	}
}

// Fingerprint the verified source with SHA-256 and print the --verify-native success report in JSON or text format.
// !caps: (!io !fs !exec)
func xacEmitVerifyNativeOk(opts XacOpts, path string, source string, contracts int64, specs int64, laws int64, vcs int64, certs int64, optRw int64, optCerts int64, t0 int64) int64 {
	hashLine := xacMacroDigest(readFile(source))
	ms := xacFormatMs((sysTimeNs() - t0))
	if (alLen(hashLine) < 64) {
		return xacErrOpts(opts, "verify-native", "could not fingerprint checked source", 1, t0)
	} else {
		digest := alSub(hashLine, 0, 64)
		if alTruthy(alGet(opts, "json")) {
			print(
				bytesConcat(
					[]any{
						"{\"ok\":true,\"stage\":\"verify-native\",\"backend\":\"native\",\"file\":",
						xacJsonStr(path),
						",\"source_sha256\":",
						xacJsonStr(digest),
						",\"optimized_contracts_checked\":",
						func() any { if alTruthy(alGet(opts, "opt")) { return "true" }; return "false" }(),
						",\"pure\":true,\"caps\":\"none\",\"contracts\":",
						alStr(contracts),
						",\"specs\":",
						alStr(specs),
						",\"laws\":",
						alStr(laws),
						",\"vcs\":",
						alStr(vcs),
						",\"kernel_certs\":",
						alStr(certs),
						func() any { if (optRw > 0) { return alCat(",\"opt_rewrites_verified\":", alStr(optRw)) }; return "" }(),
						func() any { if alTruthy(alGet(opts, "opt")) { return alCat(",\"opt_equiv_verified\":true,\"opt_equiv_certs\":", alStr(optCerts)) }; return "" }(),
						",\"ms\":",
						ms,
						"}",
					},
				),
			)
		} else {
			print(alCat("[VERIFIED-NATIVE] ", path, " (SHA-256 ", digest, ")", ": pure --caps none OK, native kernel exit=0", ", contracts=", alStr(contracts), ", specs=", alStr(specs), ", laws=", alStr(laws), ", vcs=", alStr(vcs), ", kernel_certs=", alStr(certs), func() any { if (optRw > 0) { return alCat(", opt_verified=", alStr(optRw)) }; return "" }(), func() any { if alTruthy(alGet(opts, "opt")) { return alCat(", opt_equiv_certs=", alStr(optCerts)) }; return "" }(), " in ", ms, " ms"))
		}
		return 0
	}
}

// Pure-compile projected runtime source with --caps none and invoke alien-verify on the module-helper-pruned source, checking spec/law/VC/cert counts.
// !caps: (!io !fs !exec !try)
func xacVerifyNativeFile(opts XacOpts, compiler string, verifyBin string, source string, label string, dir string, contractsCnt int64, lawsCnt int64, optRw int64, optCerts int64, t0 int64, emitOk bool) int64 {
	return xacLetOkWith(
		e(xacErrOpts(opts, "verify-native", e, 1, t0)),
		(runtimeSource(xacVerifyRuntimeSource(source, dir)))(),
		func() any {
			tmpBin := xacPathJoin(dir, "verify_native_bin")
			optsPure := alDel(alPut(alPut(opts, "caps", "none"), "file", alHead(runtimeSource)), "manifest")
			_ = xacSafeUnlink(tmpBin)
			ex := xacRunElfCompile(optsPure, compiler, tmpBin)
			rc := alHead(ex)
			if ((!(rc == 0)) || (!alTruthy(xacRegularFileP(tmpBin)))) {
				return xacErrOpts(
					opts,
					"verify-native",
					xacPickErrMsg(alHead(alTail(ex)), nth(2, ex), "pure compilation failed"),
					func() any { if (rc == 0) { return 1 }; return xacNormRc(rc) }(),
					t0,
				)
			} else {
				pr := xacPruneVerifyFile(source, dir, "native_input")
				exV := func() any { if alTruthy(alHead(pr)) { return sysExec([]any{verifyBin, "--file", alTail(pr), "--stats"}, "") }; return []any{1, "", alTail(pr)} }()
				rcV := nth(0, exV)
				outV := nth(1, exV)
				errV := nth(2, exV)
				if (!(rcV == 0)) {
					return xacErrOpts(
						opts,
						"verify-native",
						xacPickErrMsg(outV, errV, "alien-verify failed"),
						xacNormRc(rcV),
						t0,
					)
				} else {
					combined := alCat(outV, "\n", errV)
					specs := xacExtractStatUint(combined, "specs=")
					laws := xacExtractStatUint(combined, "laws=")
					vcs := xacExtractStatUint(combined, "vcs=")
					certs := xacExtractStatUint(combined, "kernel_certs=")
					if ((specs == nil) || (laws == nil) || (vcs == nil) || (certs == nil)) {
						return xacErrOpts(opts, "verify-native", "alien-verify did not emit verifiable stats", 1, t0)
					} else if (specs < contractsCnt) {
						return xacErrOpts(
							opts,
							"verify-native",
							alCat("native verifier spec count (", alStr(specs), ") < declared contracts (", alStr(contractsCnt), ")"),
							1,
							t0,
						)
					} else if (laws < lawsCnt) {
						return xacErrOpts(
							opts,
							"verify-native",
							alCat("native verifier law count (", alStr(laws), ") < declared laws (", alStr(lawsCnt), ")"),
							1,
							t0,
						)
					} else if alTruthy(emitOk) {
						return xacEmitVerifyNativeOk(
							opts,
							label,
							source,
							contractsCnt,
							specs,
							laws,
							vcs,
							certs,
							optRw,
							optCerts,
							t0,
						)
					} else {
						return 0
					}
				}
			}
		}(),
	)
}

// Snapshot input source, count specs/laws, and run native certification (verifying both optimized and original when --opt is set).
// !caps: (!io !fs !exec !try)
func xacVerifyNativeSnapshot(opts XacOpts, selfDir string, compiler string, verifyBin string, srcFile string, origLabel string, dir string, t0 int64) int64 {
	source := xacPathJoin(dir, "source.aln")
	_ = writeFile(source, readFile(srcFile))
	return xacLetOkWith(
		e(xacErrOpts(opts, "verify-native", e, 1, t0)),
		counts(xacCountNativeSpecsAndLawsFile(source))(),
		func() any {
			contractsCnt := alHead(counts)
			lawsCnt := alTail(counts)
			if (alGet(opts, "opt") == nil) {
				return xacVerifyNativeFile(
					opts,
					compiler,
					verifyBin,
					source,
					origLabel,
					dir,
					contractsCnt,
					lawsCnt,
					0,
					0,
					t0,
					true,
				)
			} else {
				return xacLetOkWith(
					e(xacErrOpts(opts, "verify-native", e, 1, t0)),
					(optInfo(xacRunOptForVerifyNative(opts, selfDir, verifyBin, source)))(),
					func() any {
						optPair := alAt(optInfo, 0)
						optRw := alAt(optInfo, 1)
						optCerts := alAt(optInfo, 2)
						rc := xacVerifyNativeFile(
							opts,
							compiler,
							verifyBin,
							alTail(optPair),
							origLabel,
							dir,
							contractsCnt,
							lawsCnt,
							optRw,
							optCerts,
							t0,
							nil,
						)
						xacCleanupOptPair(optPair)
						if (rc == 0) {
							return xacVerifyNativeFile(
								opts,
								compiler,
								verifyBin,
								source,
								origLabel,
								dir,
								contractsCnt,
								lawsCnt,
								optRw,
								optCerts,
								t0,
								true,
							)
						} else {
							return rc
						}
					}(),
				)
			}
		}(),
	)
}

// Whitelist option keys permitted alongside --verify-native.
func xacVerifyNativeAllowedKeyP(k string) bool {
	return (alEqual(k, "lean-out-flag") ||
		alEqual(k, "verify-native") ||
		alEqual(k, "verify") ||
		alEqual(k, "native") ||
		alEqual(k, "file") ||
		alEqual(k, "orig-file") ||
		alEqual(k, "caps") ||
		alEqual(k, "opt") ||
		alEqual(k, "opt-bin") ||
		alEqual(k, "opt-stats") ||
		alEqual(k, "verify-bin") ||
		alEqual(k, "compiler") ||
		alEqual(k, "lib-dir") ||
		alEqual(k, "no-macro-cache") ||
		alEqual(k, "json") ||
		alEqual(k, "o2") ||
		alEqual(k, "o1-set") ||
		alEqual(k, "strict-types"))
}

// Find the first active CLI option key incompatible with --verify-native.
func xacVerifyNativeBadKey(ks XacStrList, opts XacOpts) any {
	return xacFindBadOptKey(ks, opts, xacVerifyNativeAllowedKeyP)
}

// Validate that --verify-native is not combined with disallowed laws, manifests, capabilities, or flags.
func xacVerifyNativeConflictErr(opts XacOpts) any {
	if alTruthy(alGet(opts, "no-typecheck")) {
		return "--verify-native cannot be combined with --no-typecheck (formal verification requires full static type checking)"
	} else if alTruthy(alGet(opts, "opt-laws")) {
		return "--verify-native requires built-in optimizer laws"
	} else if (!(alGet(opts, "manifest") == nil)) {
		return "--verify-native does not support --aln-manifest (use --file <path>)"
	} else if ((!(alGet(opts, "caps") == nil)) && (!(alEqual(alGet(opts, "caps"), "none")))) {
		return "--verify-native requires --caps none (or omit --caps)"
	} else if ((alGet(opts, "opt") == nil) &&
		((!(alGet(opts, "opt-bin") == nil)) || alTruthy(alGet(opts, "opt-stats")))) {
		return "--verify-native: --opt-bin and --opt-stats require --opt"
	} else {
		badk := xacVerifyNativeBadKey(mapKeys(opts), opts)
		if (badk == nil) {
			return nil
		} else {
			return alCat("--verify-native cannot be combined with ", xacFlagForKey(opts, badk))
		}
	}
}

// Handle --verify-native / --verify --native: bundle imports, expand macros, resolve tools, and verify in a temp dir.
// !caps: (!io !fs !exec !try)
func xacDoVerifyNative(opts XacOpts, selfDir string, t0 int64) int64 {
	fileP := alGet(opts, "file")
	confErr := xacVerifyNativeConflictErr(opts)
	if (!(confErr == nil)) {
		return xacErrOpts(opts, "verify-native", confErr, 1, t0)
	} else if (fileP == nil) {
		return xacErrOpts(opts, "verify-native", "--verify-native requires --file <path>", 1, t0)
	} else if (!alTruthy(xacRegularFileP(fileP))) {
		return xacErrOpts(opts, "verify-native", alCat("input file not found: ", fileP), 1, t0)
	} else {
		return xacLetTagged(
			e(xacErrOpts(opts, "verify-native", e, 1, t0)),
			alSym("bundled"),
			workSrc0,
			bpair,
			xacPrepareBundledFile(opts, fileP, selfDir),
			xacLetTagged(
				e(
					func() any {
						xacCleanupBundle(bpair)
						return xacErrOpts(opts, "verify-native", e, 1, t0)
					}(),
				),
				alSym("expanded"),
				workSrc,
				mpair,
				xacMaybeExpandMacros(opts, selfDir, workSrc0, bpair),
				xacLetOkWith(
					e(
						func() any {
							xacCleanupMac(mpair)
							xacCleanupBundle(bpair)
							return xacErrOpts(opts, "verify-native", e, 1, t0)
						}(),
					),
					(compiler(xacResolveCompiler(opts, selfDir)))(
						verifyBin(xacResolveVerifyBin(opts, selfDir)),
						td(xacMktempDir("xa_verify_nat")),
					),
					func() any {
						rc := xacVerifyNativeSnapshot(
							opts,
							selfDir,
							compiler,
							verifyBin,
							workSrc,
							xacOrigLabel(opts, "file"),
							td,
							t0,
						)
						xacRmTempDir(td)
						xacCleanupMac(mpair)
						xacCleanupBundle(bpair)
						return rc
					}(),
				),
			),
		)
	}
}

// Handle --verify: route --native to alien-verify, otherwise validate flags, locate Lean 4, and run full Lean kernel verification.
// !caps: (!io !fs !exec !try)
func xacDoVerify(opts XacOpts, selfDir string, t0 int64) int64 {
	if alTruthy(alGet(opts, "native")) {
		return xacDoVerifyNative(opts, selfDir, t0)
	} else {
		fileP := alGet(opts, "file")
		if alTruthy(alGet(opts, "no-typecheck")) {
			return xacErrOpts(
				opts,
				"verify",
				"--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)",
				1,
				t0,
			)
		} else if (!(alGet(opts, "manifest") == nil)) {
			return xacErrOpts(
				opts,
				"verify",
				"--verify does not support --aln-manifest (use --file <path>)",
				1,
				t0,
			)
		} else if (fileP == nil) {
			return xacErrOpts(opts, "verify", "--verify requires --file <path>", 1, t0)
		} else if (!alTruthy(xacRegularFileP(fileP))) {
			return xacErrOpts(opts, "verify", alCat("input file not found: ", fileP), 1, t0)
		} else if alTruthy(xacNonX64TargetP(opts)) {
			return xacErrOpts(
				opts,
				"verify",
				alCat("--verify does not support --target ", alGet(opts, "target")),
				1,
				t0,
			)
		} else if (!(alGet(opts, "xao-cache") == nil)) {
			return xacErrOpts(opts, "verify", "--verify does not support --xao-cache", 1, t0)
		} else if ((!(alGet(opts, "caps") == nil)) && (!(alEqual(alGet(opts, "caps"), "none")))) {
			return xacErrOpts(opts, "verify", "--verify requires --caps none (or omit --caps)", 1, t0)
		} else if alTruthy(alGet(opts, "opt-laws")) {
			return xacErrOpts(opts, "verify", "--verify requires built-in optimizer laws", 1, t0)
		} else {
			return xacLetTagged(
				e(xacErrOpts(opts, "verify", e, 1, t0)),
				alSym("bundled"),
				workSrc0,
				bpair,
				xacPrepareBundledFile(opts, fileP, selfDir),
				xacLetTagged(
					e(
						func() any {
							xacCleanupBundle(bpair)
							return xacErrOpts(opts, "verify", e, 1, t0)
						}(),
					),
					alSym("expanded"),
					workSrc,
					mpair,
					xacMaybeExpandMacros(opts, selfDir, workSrc0, bpair),
					xacLetOkWith(
						e(
							func() any {
								xacCleanupMac(mpair)
								xacCleanupBundle(bpair)
								return xacErrOpts(opts, "verify", e, 1, t0)
							}(),
						),
						(compiler(xacResolveCompiler(opts, selfDir)))(leanBin(xacResolveLeanBin(opts, selfDir))),
						func() any {
							leanExe := xacProbeLeanExe()
							if (leanExe == nil) {
								xacCleanupMac(mpair)
								xacCleanupBundle(bpair)
								return xacErrOpts(
									opts,
									"verify",
									"Lean 4 binary not found on PATH or $HOME/.local/lean4/bin/lean",
									1,
									t0,
								)
							} else {
								return xacLetOkWith(
									e(
										func() any {
											xacCleanupMac(mpair)
											xacCleanupBundle(bpair)
											return xacErrOpts(opts, "verify", e, 1, t0)
										}(),
									),
									td(xacMktempDir("xa_verify"))(),
									func() any {
										rc := xacVerifySnapshot(
											opts,
											selfDir,
											compiler,
											leanBin,
											leanExe,
											workSrc,
											xacOrigLabel(opts, "file"),
											td,
											t0,
										)
										xacRmTempDir(td)
										xacCleanupMac(mpair)
										xacCleanupBundle(bpair)
										return rc
									}(),
								)
							}
						}(),
					),
				),
			)
		}
	}
}

// Return the 16 MiB cap enforced when snapshotting non-regular stream inputs (pipes, FIFOs, /dev/fd).
func xacInputCap() int64 {
	return 16777216
}

// Check whether a string is a 1..9-digit ASCII decimal file descriptor number.
func xacAllDigitsP(s string) bool {
	return alAnd(
		(alLen(s) > 0),
		func() any {
			return alAnd((alLen(s) <= 9), func() any { return xacAllDigitsLoop(s, 0, alLen(s)) })
		},
	)
}

// Tail-recursively verify every byte in a string is an ASCII digit ('0'..'9').
func xacAllDigitsLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if ((alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xacAllDigitsLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Test whether string s starts with literal prefix pfx.
func xacHasPrefixP(s string, pfx string) bool {
	return ((alLen(s) >= alLen(pfx)) && alEqual(alSub(s, 0, alLen(pfx)), pfx))
}

// Return (fd-or-nil . stat-or-nil) for p so callers can reuse the sys-stat tuple on ordinary regular files.
// local
// !caps: (!fs-ro !try)
func xacStreamFdWithStat(p string) struct{ Head any; Tail any } {
	if alEqual(p, "/dev/stdin") {
		return alCons("0", nil)
	} else if (alTruthy(xacHasPrefixP(p, "/dev/fd/")) && alTruthy(xacAllDigitsP(alSub(p, 8, alLen(p))))) {
		return alCons(alSub(p, 8, alLen(p)), nil)
	} else if (alTruthy(xacHasPrefixP(p, "/proc/self/fd/")) &&
		alTruthy(xacAllDigitsP(alSub(p, 14, alLen(p))))) {
		return alCons(alSub(p, 14, alLen(p)), nil)
	} else {
		st := xacTryStat(p)
		if ((!(st == nil)) &&
			(!(alTruthy(nth(3, st)))) &&
			alTruthy(func() any {
				ty := (nth(2, st) & 61440)
				return ((ty == 4096) || (ty == 8192) || (ty == 49152))
			}())) {
			return alCons("", st)
		} else {
			return alCons(nil, st)
		}
	}
}

// Returns the fd number string for fd-style paths, "" for other stream
// paths (FIFO, char device, socket), nil for ordinary paths.
// !caps: (!fs-ro !try)
func xacStreamFd(p string) any {
	return alHead(xacStreamFdWithStat(p))
}

// fd paths are read through /proc/<our pid>/fd/N (the child sees its own fds
// on /dev/fd), everything is capped with head -c.
// !caps: !exec
func xacReadStream(p string, fdn string) XacResult[string] {
	cap_2 := xacInputCap()
	script := func() any { if (alLen(fdn) > 0) { return "exec /usr/bin/head -c \"$1\" \"/proc/$PPID/fd/$2\"" }; return "exec /usr/bin/head -c \"$1\" -- \"$2\"" }()
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			script,
			"_",
			alStr(alWrap((cap_2 + 1))),
			func() any { if (alLen(fdn) > 0) { return fdn }; return p }(),
		},
		"",
	)
	out := nth(1, ex)
	if (!(nth(0, ex) == 0)) {
		return alCons(nil, alCat("cannot read input ", p, ": ", xacTrim(nth(2, ex))))
	} else if (alLen(out) > cap_2) {
		return alCons(nil, alCat("input ", p, " exceeds ", alStr(cap_2), " byte limit"))
	} else {
		return alCons(true, out)
	}
}

// -> (ok . #(opts tmpdir file-st)) | (nil . (msg . tmpdir))
// Snapshot any non-regular stream inputs referenced by the listed CLI option keys into private temp files,
// returning any cached stat tuple for ordinary --file paths separately so opts stays pure CLI flags.
// !caps: (!fs !exec !try)
func xacMatKeys(keys XacStrList, opts XacOpts, td any) XacResult[any] {
	return xacMatKeysSeen(keys, opts, td, map[any]any{}, nil)
}

// seen: map from normalized stream key to snapshot path so each distinct stream is read once
// and shared by every option that names it (a pipe cannot be read twice).
// !caps: (!fs !exec !try)
func xacMatKeysSeen(keys XacStrList, opts XacOpts, td any, seen XacStrMap, fileSt any) XacResult[any] {
	if (keys == nil) {
		return alCons(true, []any{opts, td, fileSt})
	} else {
		k := alHead(keys)
		p := alGet(opts, k)
		sres := func() any { if ((!(p == nil)) && stringp(p) && (alLen(p) > 0)) { return xacStreamFdWithStat(p) }; return alCons(nil, nil) }()
		fdn := alHead(sres)
		st := alTail(sres)
		if (fdn == nil) {
			fst1 := func() any { if (alEqual(k, "file") && (!(st == nil))) { return st }; return fileSt }()
			return xacMatKeysSeen(alTail(keys), opts, td, seen, fst1)
		} else if alHas(seen, xacSeenKey(p, fdn)) {
			return xacMatKeysSeen(
				alTail(keys),
				xacMatNote(k, p, alPut(opts, k, alGet(seen, xacSeenKey(p, fdn)))),
				td,
				seen,
				fileSt,
			)
		} else {
			return xacLetOkWith(
				e(alCons(nil, alCons(e, td))),
				(bytes(xacReadStream(p, fdn)))(dir(func() any { if (td == nil) { return xacMktempDir("xa_cli_in") }; return alCons(true, td) }())),
				func() any {
					dest := xacPathJoin(dir, alCat(k, ".in"))
					w := xaTry(
						func() any {
							return bytesWriteFile(bytes, dest, 384)
						},
					)
					if alEq(alAt(w, 0), alSym("ok")) {
						return xacMatKeysSeen(
							alTail(keys),
							xacMatNote(k, p, alPut(opts, k, dest)),
							dir,
							alPut(seen, xacSeenKey(p, fdn), dest),
							fileSt,
						)
					} else {
						return alCons(nil, alCons(alCat("cannot snapshot input ", p), dir))
					}
				}(),
			)
		}
	}
}

// Remember the path the user typed (snapshot paths are temp files).
// Normalize a stream path or numeric fd into a deduplication key so pipes are never read twice.
func xacSeenKey(p string, fdn string) string {
	if (alLen(fdn) > 0) {
		return alCat("fd:", fdn)
	} else {
		return p
	}
}

// Record the original user-supplied path under 'orig-<key>' before replacing it with a temp snapshot path.
func xacMatNote(k string, p string, opts XacOpts) XacOpts {
	return alPut(opts, alCat("orig-", k), p)
}

// Return the user's original path label for an option key, falling back to its current value.
func xacOrigLabel(opts XacOpts, k string) any {
	return alMapGetOr(opts, alCat("orig-", k), alGet(opts, k))
}

// Whitelist option keys permitted alongside --fmt / --fmt-in-place / --fmt-check.
func xacFmtAllowedKeyP(k string) bool {
	return (alEqual(k, "lean-out-flag") ||
		alEqual(k, "fmt") ||
		alEqual(k, "fmt-in-place") ||
		alEqual(k, "fmt-check") ||
		alEqual(k, "fmt-bin") ||
		alEqual(k, "no-letstar") ||
		alEqual(k, "no-thread") ||
		alEqual(k, "no-cond") ||
		alEqual(k, "no-and") ||
		alEqual(k, "file") ||
		alEqual(k, "orig-file") ||
		alEqual(k, "json"))
}

// Convert an internal options map key back into its user-facing '--flag' spelling for error messages.
func xacFlagForKey(opts XacOpts, k string) string {
	if alEqual(k, "lean-out") {
		return alMapGetOr(opts, "lean-out-flag", "--lean-out")
	} else if alEqual(k, "aln-manifest") {
		return "--aln-manifest"
	} else if alEqual(k, "link-libs-rev") {
		return "--link-lib"
	} else if alEqual(k, "link-dirs-rev") {
		return "--link-dir"
	} else {
		return alCat("--", k)
	}
}

// Find the first active CLI option key incompatible with --fmt mode.
func xacFmtBadKey(ks XacStrList, opts XacOpts) any {
	return xacFindBadOptKey(ks, opts, xacFmtAllowedKeyP)
}

// Reject formatter-only flags (--fmt-bin, --no-letstar/thread/cond/and) when --fmt is not enabled.
func xacFmtOnlyOptErr(opts XacOpts) any {
	if alTruthy(alGet(opts, "fmt")) {
		return nil
	} else if (!(alGet(opts, "fmt-bin") == nil)) {
		return "--fmt-bin is only valid with --fmt/--fmt-in-place/--fmt-check"
	} else if alTruthy(alGet(opts, "no-letstar")) {
		return "--no-letstar is only valid with --fmt/--fmt-in-place/--fmt-check"
	} else if alTruthy(alGet(opts, "no-thread")) {
		return "--no-thread is only valid with --fmt/--fmt-in-place/--fmt-check"
	} else if alTruthy(alGet(opts, "no-cond")) {
		return "--no-cond is only valid with --fmt/--fmt-in-place/--fmt-check"
	} else if alTruthy(alGet(opts, "no-and")) {
		return "--no-and is only valid with --fmt/--fmt-in-place/--fmt-check"
	} else {
		return nil
	}
}

// Reject mutually exclusive or incompatible flag combinations with --fmt mode.
func xacFmtConflictErr(opts XacOpts) any {
	if (alTruthy(alGet(opts, "fmt-in-place")) && alTruthy(alGet(opts, "fmt-check"))) {
		return "--fmt-in-place and --fmt-check are mutually exclusive"
	} else if alTruthy(alGet(opts, "o1-set")) {
		return "--fmt cannot be combined with -O1"
	} else if (!(alGet(opts, "manifest") == nil)) {
		return "--fmt cannot be combined with --aln-manifest (use --file <path>)"
	} else {
		badk := xacFmtBadKey(mapKeys(opts), opts)
		if (badk == nil) {
			return nil
		} else {
			return alCat("--fmt cannot be combined with ", xacFlagForKey(opts, badk))
		}
	}
}

// Check for tool modes that bypass AOT compilation, even if a source input is present.
func xacNonCompileModeP(opts XacOpts) bool {
	return alOr(
		alGet(opts, "reader-self-test"),
		func() any {
			return alOr(
				alGet(opts, "verify"),
				func() any {
					return alOr(
						alGet(opts, "verify-native"),
						func() any {
							return alOr(
								alGet(opts, "compile-daemon"),
								func() any {
									return alOr(
										alGet(opts, "daemon-start"),
										func() any {
											return alOr(
												alGet(opts, "daemon-stop"),
												func() any {
													return alOr(
														alGet(opts, "daemon-status"),
														func() any {
															return alOr(
																alGet(opts, "eval-fast"),
																func() any {
																	return alOr(
																		alGet(opts, "setup-git-diff"),
																		func() any {
																			return alOr(
																				alGet(opts, "jit-aln"),
																				func() any {
																					return alOr(
																						alGet(opts, "lean"),
																						func() any {
																							return alOr(
																								alGet(opts, "expand-macros"),
																								func() any {
																									return alOr(
																										alGet(opts, "emit-air"),
																										func() any {
																											return alOr(
																												alGet(opts, "emit-air-l"),
																												func() any {
																													return alOr(alGet(opts, "render"), func() any { return alGet(opts, "fmt") })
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
}

// Check whether assembly can chain into another mode or an AOT compile.
func xacHasActionAfterAssemble(opts XacOpts) bool {
	return alOr(
		xacNonCompileModeP(opts),
		func() any {
			return alOr(alGet(opts, "file"), func() any { return alGet(opts, "manifest") })
		},
	)
}

// Reject incompatible source inputs before dispatch, stream reads, or other side effects.
func xacSourceOutputConflictErr(opts XacOpts) any {
	fileP := alGet(opts, "file")
	manP := alGet(opts, "manifest")
	autoXao := alGet(opts, "auto-xao")
	if (alTruthy(fileP) && alTruthy(manP)) {
		return "--file and --aln-manifest are mutually exclusive"
	} else if (alTruthy(alGet(opts, "jit-aln")) && (alTruthy(fileP) || alTruthy(manP))) {
		return "--jit-aln is mutually exclusive with --file and --aln-manifest"
	} else if (alTruthy(autoXao) && alTruthy(manP)) {
		return "--auto-xao cannot be combined with --aln-manifest (use --file <path>)"
	} else {
		return nil
	}
}

// Top-level mode dispatcher with optional cached sys-stat tuple for --file.
// local
// !caps: (!io !fs !net !exec !try)
func xacDispatchSt(opts XacOpts, selfDir string, t0 int64, fileSt any) int64 {
	if alTruthy(alGet(opts, "help")) {
		return xacPrintHelp()
	} else if (alTruthy(alGet(opts, "native")) &&
		(alGet(opts, "verify") == nil) &&
		(alGet(opts, "verify-native") == nil)) {
		return xacErrOpts(
			opts,
			"cli",
			"--native is only valid with --verify (use --verify --native or --verify-native)",
			1,
			t0,
		)
	} else if (alTruthy(alGet(opts, "verify-native")) ||
		(alTruthy(alGet(opts, "verify")) && alTruthy(alGet(opts, "native")))) {
		return xacDoVerifyNative(opts, selfDir, t0)
	} else {
		asmDir := alGet(opts, "assemble")
		if (!(asmDir == nil)) {
			hasNext := xacHasActionAfterAssemble(opts)
			emitAsm := ((alGet(opts, "json") == nil) || (!alTruthy(hasNext)))
			arc := xacDoAssemble(asmDir, opts, emitAsm, t0)
			if ((!(arc == 0)) || (!alTruthy(hasNext))) {
				return arc
			} else {
				return xacDispatchBuildSt(opts, selfDir, t0, nil)
			}
		} else {
			return xacDispatchBuildSt(opts, selfDir, t0, fileSt)
		}
	}
}

// Top-level mode dispatcher handling --help, --verify-native, optional chained --assemble, and build/tool modes.
// !caps: (!io !fs !net !exec !try)
func xacDispatch(opts XacOpts, selfDir string, t0 int64) int64 {
	return xacDispatchSt(opts, selfDir, t0, nil)
}

// Dispatch parsed CLI options with optional cached sys-stat tuple for --file.
// local
// !caps: (!io !fs !net !exec !try)
func xacDispatchBuildSt(opts XacOpts, selfDir string, t0 int64, fileSt any) int64 {
	if alTruthy(alGet(opts, "reader-self-test")) {
		return xacReaderSelfTest()
	} else if (alTruthy(alGet(opts, "native")) &&
		(alGet(opts, "verify") == nil) &&
		(alGet(opts, "verify-native") == nil)) {
		return xacErrOpts(
			opts,
			"cli",
			"--native is only valid with --verify (use --verify --native or --verify-native)",
			1,
			t0,
		)
	} else if alTruthy(alGet(opts, "verify-native")) {
		return xacDoVerifyNative(opts, selfDir, t0)
	} else if alTruthy(alGet(opts, "verify")) {
		return xacDoVerify(opts, selfDir, t0)
	} else if alTruthy(alGet(opts, "compile-daemon")) {
		return xacDoDaemon(opts, selfDir, t0)
	} else if alTruthy(alGet(opts, "daemon-start")) {
		return xacDoDaemonStart(opts, selfDir, t0)
	} else if alTruthy(alGet(opts, "daemon-stop")) {
		return xacDoDaemonStop(opts, t0)
	} else if alTruthy(alGet(opts, "daemon-status")) {
		return xacDoDaemonStatus(opts, t0)
	} else if (!(alGet(opts, "eval-fast") == nil)) {
		return xacDoEvalFast(opts, selfDir, t0)
	} else if (!(alGet(opts, "setup-git-diff") == nil)) {
		return xacDoSetupGitDiff(opts, selfDir, t0)
	} else if (!(alGet(opts, "jit-aln") == nil)) {
		return xacDoJit(opts, selfDir, t0)
	} else if alTruthy(alGet(opts, "lean")) {
		return xacDoLean(opts, selfDir, t0)
	} else if alTruthy(alGet(opts, "expand-macros")) {
		return xacDoExpandMacros(opts, selfDir, t0)
	} else if (alTruthy(alGet(opts, "emit-air")) || alTruthy(alGet(opts, "emit-air-l"))) {
		return xacDoEmitAir(opts, selfDir, t0)
	} else if (!(alGet(opts, "render") == nil)) {
		return xacDoRender(opts, selfDir, t0)
	} else if alTruthy(alGet(opts, "fmt")) {
		return xacDoFmt(opts, selfDir, t0)
	} else {
		return xacDoCompileSt(opts, selfDir, t0, fileSt)
	}
}

// Dispatch parsed CLI options to the active tool, daemon, verification, JIT, formatting, or compilation handler.
// !caps: (!io !fs !net !exec !try)
func xacDispatchBuild(opts XacOpts, selfDir string, t0 int64) int64 {
	return xacDispatchBuildSt(opts, selfDir, t0, nil)
}

// Return embedded reader edge-case snippets (|...| escapes, quasiquote, BOM/NBSP/CR comments, shebang, malformed forms) for --reader-self-test.
func xacRcSnippets() XacStrList {
	return []any{
		"(def f (x) (+ x 1) '|;| (+ x 1000))",
		"(def zz () '|nil)|) (def y () 1)",
		"(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
		"(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
		"\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
		"; only a comment |\n",
		"`(a ,x ,@xs) `(a `(b ,(c ,d)))",
		"'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
		"#!/usr/bin/env alien-run\n(+ 1 2)",
		"#!/bin/sh",
		"#!/bin/sh\n; comment\n(list 1 2)",
		"#!/bin/sh (unclosed \"quote\n(+ 3 4)",
		" #!/bin/sh\n(a)",
		"(a)\n#!/bin/sh",
		alCat(bytesByte(239), bytesByte(187), bytesByte(191), "#!/bin/sh\n(a)"),
		" #!/bin/sh (\n1",
		"(a)\n#!/bin/sh (\n",
		alCat("(a", bytesByte(12), "b", bytesByte(11), "c ", bytesByte(194), bytesByte(160), "d ", bytesByte(239), bytesByte(187), bytesByte(191), "e)"),
		alCat(bytesByte(239), bytesByte(187), bytesByte(191), "(a) (b)"),
		alCat("(a) ; c", bytesByte(13), "(b)", bytesByte(10), "(d)"),
		alCat("(a) ; c", bytesByte(12), "(b)", bytesByte(11), "(c)", bytesByte(10), "(d)"),
		"(a",
		"\"abc",
		"(a |b)",
		")",
		"#(a . b)",
		"'",
		"(a '(",
		"|",
	}
}

// Agreed behaviour (readers review): these must be ACCEPTED by the native reader (agreement alone would also
// pass if every reader rejected them).  \f, \v, NBSP and the BOM are ordinary symbol bytes; `;` comments end only at \n;
// `#!` at byte offset 0 skips to `\n` or EOF.
// !caps: !try
func xacRcMustParseP() bool {
	return xacRcMustParseLoop(
		[]any{
			"`(a ,x ,@xs) `(a `(b ,(c ,d)))",
			"'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
			"#!/usr/bin/env alien-run\n(+ 1 2)",
			"#!/bin/sh",
			"#!/bin/sh\n; comment\n(list 1 2)",
			"#!/bin/sh (unclosed \"quote\n(+ 3 4)",
			alCat("(a", bytesByte(12), "b", bytesByte(11), "c)"),
			alCat("(", bytesByte(194), bytesByte(160), "d)"),
			alCat(bytesByte(239), bytesByte(187), bytesByte(191), "(a) (b)"),
			alCat("(a) ; c", bytesByte(13), "(b)", bytesByte(10), "(d)"),
		},
	)
}

// Verify every snippet in the required-acceptance list parses cleanly under builtin parse-lisp.
// !caps: !try
func xacRcMustParseLoop(items XacStrList) bool {
	if (items == nil) {
		return true
	} else if alEq(alAt(xaTry(
		func() any {
			return parseLisp(alHead(items))
		},
	), 0), alSym("ok")) {
		return xacRcMustParseLoop(alTail(items))
	} else {
		return nil
	}
}

// Assert exact parsed form counts for form-feed, CR-in-comment, comma-in-quoted-list, and line-0-only shebang edge cases.
// !caps: !try
func xacRcFormCountOkP() bool {
	a := xaTry(
		func() any {
			return parseLisp(alCat("(a", bytesByte(12), "b)"))
		},
	)
	c := xaTry(
		func() any {
			return parseLisp(alCat("(a) ; c", bytesByte(13), "(b)", bytesByte(10), "(d)"))
		},
	)
	q := xaTry(
		func() any {
			return parseLisp("'(a,b)")
		},
	)
	sb1 := xaTry(
		func() any {
			return parseLisp("#!/usr/bin/env alien-run\n(+ 1 2)")
		},
	)
	sb0 := xaTry(
		func() any {
			return parseLisp("#!/bin/sh")
		},
	)
	sbs := xaTry(
		func() any {
			return parseLisp(" #!/bin/sh\n(a)")
		},
	)
	sb2 := xaTry(
		func() any {
			return parseLisp("(a)\n#!/bin/sh")
		},
	)
	sbb := xaTry(
		func() any {
			return parseLisp(alCat(bytesByte(239), bytesByte(187), bytesByte(191), "#!/bin/sh\n(a)"))
		},
	)
	sbe1 := xaTry(
		func() any {
			return parseLisp(" #!/bin/sh (\n1")
		},
	)
	sbe2 := xaTry(
		func() any {
			return parseLisp("(a)\n#!/bin/sh (\n")
		},
	)
	return (alEq(alAt(a, 0), alSym("ok")) &&
		alEq(alAt(c, 0), alSym("ok")) &&
		alEq(alAt(q, 0), alSym("ok")) &&
		alEq(alAt(sb1, 0), alSym("ok")) &&
		alEq(alAt(sb0, 0), alSym("ok")) &&
		alEq(alAt(sbs, 0), alSym("ok")) &&
		alEq(alAt(sb2, 0), alSym("ok")) &&
		alEq(alAt(sbb, 0), alSym("ok")) &&
		(!(alEq(alAt(sbe1, 0), alSym("ok")))) &&
		(!(alEq(alAt(sbe2, 0), alSym("ok")))) &&
		(alLen(alHead(alAt(a, 1))) == 1) &&
		(alLen(alAt(c, 1)) == 2) &&
		(alLen(alHead(alTail(alHead(alAt(q, 1))))) == 2) &&
		(alLen(alAt(sb1, 1)) == 1) &&
		alEqual(alHead(alAt(sb1, 1)), []any{alSym("+"), 1, 2}) &&
		(alAt(sb0, 1) == nil) &&
		(alLen(alAt(sbs, 1)) == 2) &&
		(alLen(alAt(sb2, 1)) == 2) &&
		(alLen(alAt(sbb, 1)) == 2))
}

// Check that two parsed ASTs are structurally equal and format identically via format-program.
func xacRcSame(a any, b any) bool {
	return (alEqual(a, b) && alEqual(formatProgram(a), formatProgram(b)))
}

// Compare xac-parse-lisp against builtin parse-lisp on one input, requiring matching accept/reject and AST.
// !caps: !try
func xacRcCheck(txt string) any {
	b := xaTry(
		func() any {
			return parseLisp(txt)
		},
	)
	m := xacParseLisp(txt)
	if alEq(alAt(b, 0), alSym("ok")) {
		if (alHead(m) == nil) {
			return "tool rejects input the compiler accepts"
		} else if alTruthy(xacRcSame(alAt(b, 1), alTail(m))) {
			return nil
		} else {
			return "AST differs from the compiler's reader"
		}
	} else if alTruthy(alHead(m)) {
		return "tool accepts input the compiler rejects"
	} else {
		return nil
	}
}

// Run reader-parity checks over every embedded snippet, returning the first failure message or nil.
// !caps: !try
func xacRcCheckAll(items XacStrList, i int64) any {
	if (items == nil) {
		return nil
	} else {
		e := xacRcCheck(alHead(items))
		if (e == nil) {
			return xacRcCheckAll(alTail(items), alWrap((i + 1)))
		} else {
			return alCat("snippet ", alStr(i), ": ", e)
		}
	}
}

// Locate tests/reader_corpus.aln from the repo root or one directory below.
// !caps: (!fs-ro !try)
func xacRcCorpusPath() any {
	if (!(sysStat("tests/reader_corpus.aln") == nil)) {
		return "tests/reader_corpus.aln"
	} else if (!(sysStat("../tests/reader_corpus.aln") == nil)) {
		return "../tests/reader_corpus.aln"
	} else {
		return nil
	}
}

// Handle --reader-self-test: verify CLI reader parity and import prescan against the compiler's builtin reader.
// !caps: (!io !fs-ro !try)
func xacReaderSelfTest() int64 {
	e1 := xacRcCheckAll(xacRcSnippets(), 0)
	impOk := alAnd(
		xacMayHaveImportP("(def a () '|\"|) (import m)"),
		func() any {
			return alAnd(
				xacMayHaveImportP("(def a () '|;|) (IMPORT m)"),
				func() any {
					return alAnd(
						xacMayHaveImportP("(ImPoRt m)"),
						func() any {
							return alAnd(
								xacMayHaveImportP("(|i\\mport| m)"),
								func() any {
									return alAnd(
										xacMayHaveImportP("\\"),
										func() any {
											return (!(alTruthy(xacMayHaveImportP("(def a () 1)"))))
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
	argsOk := alAnd(
		alHead(xacValidateArgs("")),
		func() any {
			return alAnd(
				alHead(xacValidateArgs("  ")),
				func() any {
					return alAnd(
						alHead(xacValidateArgs("; comment")),
						func() any {
							return alAnd(
								alHead(xacValidateArgs("()")),
								func() any {
									return alAnd(
										alHead(xacValidateArgs("(|a b| 2.5) ; comment")),
										func() any {
											return ((alHead(xacValidateArgs("(42) (43)")) == nil) &&
												(alHead(xacValidateArgs("(42) tail")) == nil) &&
												(alHead(xacValidateArgs("(42 . 43)")) == nil))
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
	cp := xacRcCorpusPath()
	e2 := func() any { if (cp == nil) { return nil }; return xacRcCheck(readFile(cp)) }()
	e3 := func() any { if (alTruthy(xacRcMustParseP()) && alTruthy(xacRcFormCountOkP())) { return nil }; return "agreed reader syntax or whitespace bytes not accepted" }()
	bOk := func() any {
		b1 := xacConcatPairContentsLoop(
			[]any{
				alCons("a.aln", "(module a (export f) (def f () 1))"),
				alCons("b.aln", "#!/usr/bin/env alien\n(import a)\n(def main () (a/f))"),
			},
			nil,
		)
		p1 := xaTry(
			func() any {
				return parseLisp(b1)
			},
		)
		b2 := xacConcatPairContentsLoop([]any{alCons("a.aln", "#!/bin/sh\n#!/not-a-shebang\n(a)")}, nil)
		p2 := xaTry(
			func() any {
				return parseLisp(b2)
			},
		)
		return (alEq(alAt(p1, 0), alSym("ok")) &&
			(alLen(alAt(p1, 1)) == 3) &&
			alEq(alAt(p2, 0), alSym("ok")) &&
			(alLen(alAt(p2, 1)) == 2))
	}()
	dupOk := func() any {
		f1 := alTail(xacParseLisp("(def (gid a) ((x a)) -> a x)"))
		f2 := alTail(xacParseLisp("(def (gid a) ((x a)) -> a x)"))
		s1 := xacDupScanForms(f1, "a.aln", map[any]any{}, nil)
		r2 := func() any { if mapp(s1) { return xacDupScanForms(f2, "b.aln", s1, nil) }; return "" }()
		return (stringp(r2) && (stringFind(r2, "Duplicate definition of gid", 0) >= 0))
	}()
	if (cp == nil) {
		print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
	} else {
		print(alCat(func() any { if (e2 == nil) { return "[PASS] " }; return "[FAIL] " }(), "reader-corpus ", cp, func() any { if (e2 == nil) { return "" }; return alCat(": ", e2) }()))
	}
	print(alCat(func() any { if (e1 == nil) { return "[PASS] " }; return "[FAIL] " }(), "reader-snippets", func() any { if (e1 == nil) { return "" }; return alCat(": ", e1) }()))
	print(alCat(func() any { if (e3 == nil) { return "[PASS] " }; return "[FAIL] " }(), "reader-agreed-syntax", func() any { if (e3 == nil) { return "" }; return alCat(": ", e3) }()))
	print(alCat(func() any { if alTruthy(impOk) { return "[PASS] " }; return "[FAIL] " }(), "import-prescan sees import after |...| tokens"))
	print(alCat(func() any { if alTruthy(bOk) { return "[PASS] " }; return "[FAIL] " }(), "bundle-concat strips per-file byte-0 shebangs safely"))
	print(alCat(func() any { if alTruthy(argsOk) { return "[PASS] " }; return "[FAIL] " }(), "--args accepts one proper list"))
	print(alCat(func() any { if alTruthy(dupOk) { return "[PASS] " }; return "[FAIL] " }(), "dup-scan detects cross-file generic (def (f a) ...) duplicates"))
	if ((e1 == nil) &&
		(e2 == nil) &&
		(e3 == nil) &&
		alTruthy(impOk) &&
		alTruthy(bOk) &&
		alTruthy(argsOk) &&
		alTruthy(dupOk)) {
		return 0
	} else {
		return 1
	}
}

// Reject --strict-types when combined with --no-typecheck or with non-compiling modes.
func xacStrictTypesConflictErr(opts XacOpts) any {
	if (alGet(opts, "strict-types") == nil) {
		return nil
	} else if alTruthy(alGet(opts, "no-typecheck")) {
		return alCons("cli", "--strict-types cannot be combined with --no-typecheck")
	} else if alTruthy(alGet(opts, "lean")) {
		return alCons("lean", "--lean cannot be combined with --strict-types")
	} else if (!(alGet(opts, "render") == nil)) {
		return alCons("render", "--render cannot be combined with --strict-types")
	} else if alTruthy(alGet(opts, "daemon-start")) {
		return alCons("daemon-start", "--daemon-start cannot be combined with --strict-types (pass --strict-types per request on --fast or --eval-fast)")
	} else if alTruthy(alGet(opts, "daemon-stop")) {
		return alCons("daemon-stop", "--daemon-stop cannot be combined with --strict-types")
	} else if alTruthy(alGet(opts, "daemon-status")) {
		return alCons("daemon-status", "--daemon-status cannot be combined with --strict-types")
	} else if (!(alGet(opts, "setup-git-diff") == nil)) {
		return alCons("setup-git-diff", "--setup-git-diff cannot be combined with --strict-types")
	} else if alTruthy(alGet(opts, "reader-self-test")) {
		return alCons("cli", "--reader-self-test cannot be combined with --strict-types")
	} else if ((!(alGet(opts, "assemble") == nil)) && (!alTruthy(xacHasActionAfterAssemble(opts)))) {
		return alCons("assemble", "--assemble cannot be combined with --strict-types")
	} else {
		return nil
	}
}

// Map a stock ACR compile entry onto its `--acr-rt-qos` variant (mirrors xa-acr-rt-qos-entry in
// src/xa_acr_driver.aln), so the flag swaps exactly the compiler `--call` target and nothing else.
func xacAcrRtQosEntry(base string) string {
	if alEqual(base, "xa-acr-compile-elf-packed") {
		return "xa-acr-compile-elf-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-elf-o2-packed") {
		return "xa-acr-compile-elf-o2-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-elf-coop-packed") {
		return "xa-acr-compile-elf-coop-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-a64-elf-packed") {
		return "xa-acr-compile-a64-elf-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-a64-elf-o2-packed") {
		return "xa-acr-compile-a64-elf-o2-rt-qos-packed"
	} else if alEqual(base, "xa-acr-compile-a64-elf-coop-packed") {
		return "xa-acr-compile-a64-elf-coop-rt-qos-packed"
	} else {
		panic(alCat("--acr-rt-qos: no rt-qos variant of ", base))
	}
}

// Reject invalid --acr option combinations and ACR-only flags used without --acr.
func xacAcrConflictErr(opts XacOpts) any {
	if (alGet(opts, "acr") == nil) {
		if alTruthy(alGet(opts, "acr-coop")) {
			return alCons("cli", "--acr-coop requires --acr (or --runtime acr)")
		} else if alTruthy(alGet(opts, "acr-rt-qos")) {
			return alCons("cli", "--acr-rt-qos requires --acr (or --runtime acr)")
		} else if (!(alGet(opts, "acr-workers") == nil)) {
			return alCons("cli", "--acr-workers requires --acr (or --runtime acr)")
		} else if alTruthy(alGet(opts, "no-actor-fastpath")) {
			return alCons("cli", "--no-actor-fastpath requires --acr (or --runtime acr)")
		} else {
			return nil
		}
	} else if (alTruthy(xacAcrObjTargetP(opts)) && (!alTruthy(xacObjModeP(opts)))) {
		return alCons("compile", alCat("--acr on ", alGet(opts, "target"), " builds ", xacAcrObjKind(opts), " object: use --out-obj (or --link-*)"))
	} else if (alTruthy(xacAcrObjTargetP(opts)) &&
		(alTruthy(alGet(opts, "acr-coop")) || alTruthy(alGet(opts, "acr-rt-qos")))) {
		return alCons("compile", alCat("--acr-coop and --acr-rt-qos are not supported for ", alGet(opts, "target"), " ACR objects"))
	} else if (alTruthy(xacAcrObjTargetP(opts)) &&
		((!(alGet(opts, "acr-workers") == nil)) || alTruthy(alGet(opts, "no-actor-fastpath")))) {
		return alCons("cli", "--acr-workers / --no-actor-fastpath apply to --acr runs; set ALIEN_ACR_WORKERS in the host process")
	} else if (alTruthy(xacAcrObjTargetP(opts)) &&
		((!(alGet(opts, "manifest") == nil)) ||
			(!(alGet(opts, "minos") == nil)) ||
			(!(alGet(opts, "sdk-version") == nil)))) {
		return alCons("compile", alCat("--acr on ", alGet(opts, "target"), " supports only --file, --lib, --lib-prefix, --emit-header, --emit-modulemap, --gc-size and", " -O2"))
	} else if (alTruthy(xacAcrObjTargetP(opts)) &&
		(alTruthy(alGet(opts, "strict-types")) || alTruthy(alGet(opts, "no-typecheck")))) {
		return alCons("compile", alCat("--acr on ", alGet(opts, "target"), " does not support --strict-types or --no-typecheck"))
	} else if ((!alTruthy(xacAcrObjTargetP(opts))) && (!alTruthy(xacElfExeTargetP(opts)))) {
		return alCons("compile", alCat("--acr is not supported on ", alGet(opts, "target"), " (ACR targets: x86-64-linux, aarch64-linux, and Apple / Android --out-obj objects)"))
	} else if ((!alTruthy(xacAcrObjTargetP(opts))) &&
		(alTruthy(xacObjModeP(opts)) || alTruthy(alGet(opts, "lib")))) {
		return alCons("compile", "--acr can only be used with ELF compilation (--file or --aln-manifest)")
	} else if (alTruthy(alGet(opts, "acr-coop")) && alTruthy(alGet(opts, "o2"))) {
		return alCons("compile", "--acr-coop cannot be combined with -O2")
	} else if (!(alGet(opts, "jit-aln") == nil)) {
		return alCons("cli", "--acr cannot be combined with --jit-aln")
	} else if (alTruthy(alGet(opts, "sandbox")) || alTruthy(alGet(opts, "safe-jit"))) {
		return alCons("cli", "--acr cannot be combined with --sandbox or --safe-jit")
	} else if alTruthy(alGet(opts, "fast")) {
		return alCons("compile", "--acr cannot be combined with --fast")
	} else if (alTruthy(alGet(opts, "xao-cache")) || alTruthy(alGet(opts, "auto-xao"))) {
		return alCons("compile", "--acr cannot be combined with --xao-cache or --auto-xao")
	} else if (!(alGet(opts, "eval-fast") == nil)) {
		return alCons("cli", "--acr cannot be combined with --eval-fast")
	} else if (alTruthy(alGet(opts, "compile-daemon")) ||
		alTruthy(alGet(opts, "daemon-start")) ||
		alTruthy(alGet(opts, "daemon-stop")) ||
		alTruthy(alGet(opts, "daemon-status"))) {
		return alCons("cli", "--acr cannot be combined with daemon modes")
	} else if (alTruthy(alGet(opts, "verify")) ||
		alTruthy(alGet(opts, "verify-native")) ||
		alTruthy(alGet(opts, "lean")) ||
		(!(alGet(opts, "render") == nil)) ||
		alTruthy(alGet(opts, "fmt")) ||
		alTruthy(alGet(opts, "expand-macros")) ||
		alTruthy(alGet(opts, "emit-air")) ||
		alTruthy(alGet(opts, "emit-air-l")) ||
		(!(alGet(opts, "setup-git-diff") == nil)) ||
		alTruthy(alGet(opts, "reader-self-test"))) {
		return alCons("cli", "--acr can only be used with ELF compilation (--file or --aln-manifest)")
	} else if ((!(alGet(opts, "caps") == nil)) && (!(alEqual(alGet(opts, "caps"), "all")))) {
		return alCons("compile", alCat("--acr does not support --caps ", alGet(opts, "caps"), " (ACR builds are not capability-restricted; omit --caps or use --caps all)"))
	} else if alTruthy(alGet(opts, "check-contracts")) {
		return alCons("compile", "--acr does not support --check-contracts")
	} else if (!(alGet(opts, "trace") == nil)) {
		return alCons("compile", "--acr does not support --trace")
	} else if alTruthy(alGet(opts, "profile")) {
		return alCons("compile", func() any { if alTruthy(alGet(opts, "profile-json")) { return "--acr does not support --profile-json" }; return "--acr does not support --profile" }())
	} else {
		return nil
	}
}

// Name the batch-compile, daemon-control or warm-eval mode selected in opts (the CLI stage label), or nil.
func xacDaemonLikeMode(opts XacOpts) any {
	if alTruthy(alGet(opts, "compile-daemon")) {
		return "compile-daemon"
	} else if alTruthy(alGet(opts, "daemon-start")) {
		return "daemon-start"
	} else if alTruthy(alGet(opts, "daemon-stop")) {
		return "daemon-stop"
	} else if alTruthy(alGet(opts, "daemon-status")) {
		return "daemon-status"
	} else if (!(alGet(opts, "eval-fast") == nil)) {
		return "eval-fast"
	} else {
		return nil
	}
}

// First per-build flag in opts that mode cannot honor, as it would be spelled on the command line, or nil:
// `--compile-daemon` serves every batch request with the default packed x86-64 `-O1` shaken build and all capabilities,
// the daemon controls build nothing, and `--eval-fast` runs in the daemon's sandboxed eval worker (which validates
// `--caps` itself).
func xacDaemonDroppedFlag(opts XacOpts, mode string) any {
	caps := alGet(opts, "caps")
	if ((!(caps == nil)) && (!(alEqual(mode, "eval-fast"))) && (!(alEqual(caps, "all")))) {
		return alCat("--caps ", caps)
	} else if alTruthy(alGet(opts, "check-contracts")) {
		return "--check-contracts"
	} else if (!(alGet(opts, "trace") == nil)) {
		return "--trace"
	} else if alTruthy(alGet(opts, "profile")) {
		if alTruthy(alGet(opts, "profile-json")) {
			return "--profile-json"
		} else {
			return "--profile"
		}
	} else if alTruthy(alGet(opts, "o2")) {
		return "-O2"
	} else if alTruthy(xacNonX64TargetP(opts)) {
		return alCat("--target ", alGet(opts, "target"))
	} else if alTruthy(alGet(opts, "no-shake")) {
		return "--no-shake"
	} else if (alTruthy(alGet(opts, "shake")) && (!(alEqual(mode, "compile-daemon")))) {
		return "--shake"
	} else {
		return nil
	}
}

// Fail closed instead of silently dropping a capability restriction, contract checks, tracing, profiling, -O2, an
// AArch64 target or a shake setting that the batch compile daemon, the daemon controls or `--eval-fast` cannot apply.
func xacDaemonFlagsConflictErr(opts XacOpts) any {
	mode := xacDaemonLikeMode(opts)
	bad := func() any { if (mode == nil) { return nil }; return xacDaemonDroppedFlag(opts, mode) }()
	if (bad == nil) {
		return nil
	} else if alEqual(mode, "compile-daemon") {
		return alCons(mode, alCat("--compile-daemon does not support ", bad, " (batch requests always build the default x86-64 -O1 binary with all capabilities)"))
	} else if alEqual(mode, "eval-fast") {
		return alCons(mode, alCat("--eval-fast does not support ", bad))
	} else {
		return alCons(mode, alCat("--", mode, " does not support ", bad, " (pass build flags per request on --fast)"))
	}
}

// Reject --no-typecheck in verification, extraction, rendering, daemon-control, and non-compiling modes.
func xacNoTypecheckConflictErr(opts XacOpts) any {
	if (alGet(opts, "no-typecheck") == nil) {
		return nil
	} else if alTruthy(alGet(opts, "verify")) {
		return alCons("verify", "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)")
	} else if alTruthy(alGet(opts, "lean")) {
		return alCons("lean", "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)")
	} else if (!(alGet(opts, "render") == nil)) {
		return alCons("render", "--render cannot be combined with --no-typecheck")
	} else if alTruthy(alGet(opts, "daemon-start")) {
		return alCons("daemon-start", "--daemon-start cannot be combined with --no-typecheck (pass --no-typecheck per request on --fast or --eval-fast)")
	} else if alTruthy(alGet(opts, "daemon-stop")) {
		return alCons("daemon-stop", "--daemon-stop cannot be combined with --no-typecheck")
	} else if alTruthy(alGet(opts, "daemon-status")) {
		return alCons("daemon-status", "--daemon-status cannot be combined with --no-typecheck")
	} else if (!(alGet(opts, "setup-git-diff") == nil)) {
		return alCons("setup-git-diff", "--setup-git-diff cannot be combined with --no-typecheck")
	} else if alTruthy(alGet(opts, "reader-self-test")) {
		return alCons("cli", "--reader-self-test cannot be combined with --no-typecheck")
	} else if ((!(alGet(opts, "assemble") == nil)) && (!alTruthy(xacHasActionAfterAssemble(opts)))) {
		return alCons("assemble", "--assemble cannot be combined with --no-typecheck")
	} else {
		return nil
	}
}

// Count how many mutually exclusive primary build output flags are set in opts.
func xacOutputModeCount(opts XacOpts) int64 {
	return alWrap((func() any { if (!(alGet(opts, "bin") == nil)) { return 1 }; return 0 }() + alWrap((func() any { if (!(alGet(opts, "out-obj") == nil)) { return 1 }; return 0 }() + alWrap((func() any { if (!(alGet(opts, "link-exe") == nil)) { return 1 }; return 0 }() + alWrap((func() any { if (!(alGet(opts, "link-shared") == nil)) { return 1 }; return 0 }() + func() any { if (!(alGet(opts, "link-staticlib") == nil)) { return 1 }; return 0 }()))))))))
}

// Return the first active multi-target/object/link flag name in opts, or nil if none is set.
func xacFirstMtFlag(opts XacOpts) any {
	if (!(alGet(opts, "out-obj") == nil)) {
		return "--out-obj"
	} else if (!(alGet(opts, "link-exe") == nil)) {
		return "--link-exe"
	} else if (!(alGet(opts, "link-shared") == nil)) {
		return "--link-shared"
	} else if (!(alGet(opts, "link-staticlib") == nil)) {
		return "--link-staticlib"
	} else if alTruthy(alGet(opts, "lib")) {
		return "--lib"
	} else if (!(alGet(opts, "lib-prefix") == nil)) {
		return "--lib-prefix"
	} else if (!(alGet(opts, "emit-header") == nil)) {
		return "--emit-header"
	} else if (!(alGet(opts, "emit-modulemap") == nil)) {
		return "--emit-modulemap"
	} else if (!(alGet(opts, "android-api") == nil)) {
		return "--android-api"
	} else if (!(alGet(opts, "minos") == nil)) {
		return "--minos"
	} else if (!(alGet(opts, "sdk-version") == nil)) {
		return "--sdk-version"
	} else if (!(alGet(opts, "link-libs-rev") == nil)) {
		return "--link-lib"
	} else if (!(alGet(opts, "link-dirs-rev") == nil)) {
		return "--link-dir"
	} else {
		return nil
	}
}

// Return the active non-compile mode flag name for conflict diagnostics, or nil.
func xacActiveNonCompileFlag(opts XacOpts) any {
	if alTruthy(alGet(opts, "emit-air")) {
		return "--emit-air"
	} else if alTruthy(alGet(opts, "emit-air-l")) {
		return "--emit-air-l"
	} else if alTruthy(alGet(opts, "lean")) {
		return "--lean"
	} else if (!(alGet(opts, "render") == nil)) {
		return "--render"
	} else if alTruthy(alGet(opts, "fmt")) {
		return "--fmt"
	} else if alTruthy(alGet(opts, "verify")) {
		return "--verify"
	} else if alTruthy(alGet(opts, "verify-native")) {
		return "--verify-native"
	} else if alTruthy(alGet(opts, "expand-macros")) {
		return "--expand-macros"
	} else if (!(alGet(opts, "jit-aln") == nil)) {
		return "--jit-aln"
	} else if alTruthy(alGet(opts, "compile-daemon")) {
		return "--compile-daemon"
	} else if alTruthy(alGet(opts, "daemon-start")) {
		return "--daemon-start"
	} else if alTruthy(alGet(opts, "daemon-stop")) {
		return "--daemon-stop"
	} else if alTruthy(alGet(opts, "daemon-status")) {
		return "--daemon-status"
	} else if (!(alGet(opts, "eval-fast") == nil)) {
		return "--eval-fast"
	} else if (!(alGet(opts, "setup-git-diff") == nil)) {
		return "--setup-git-diff"
	} else if alTruthy(alGet(opts, "reader-self-test")) {
		return "--reader-self-test"
	} else {
		return nil
	}
}

// Validate multi-target, --out-obj, --lib, Apple version, and --link-* flag combinations fail-closed.
// !caps: !exec
func xacMtConflictErr(opts XacOpts) any {
	apple := xacAppleTargetP(opts)
	ios := xacIosTargetP(opts)
	tgt := xacTargetName(opts)
	ncFlag := xacActiveNonCompileFlag(opts)
	mtFlag := xacFirstMtFlag(opts)
	wasm := xacWasmTargetP(opts)
	xtgt := alOr(
		xacAndroidTargetP(opts),
		func() any {
			return alOr(xacWindowsTargetP(opts), func() any { return wasm })
		},
	)
	if (alTruthy(apple) && alTruthy(alGet(opts, "safe-jit"))) {
		return alCons("jit", alCat("--safe-jit is not supported on ", tgt))
	} else if (alTruthy(apple) && alTruthy(alGet(opts, "sandbox"))) {
		return alCons("jit", alCat("--sandbox is not supported on ", tgt))
	} else if (alTruthy(apple) && (!(alGet(opts, "jit-aln") == nil))) {
		return alCons("jit", alCat("--jit-aln is not supported on ", tgt))
	} else if (alTruthy(xtgt) && alTruthy(alGet(opts, "safe-jit"))) {
		return alCons("jit", alCat("--safe-jit is not supported on ", tgt))
	} else if (alTruthy(xtgt) && alTruthy(alGet(opts, "sandbox"))) {
		return alCons("jit", alCat("--sandbox is not supported on ", tgt))
	} else if (alTruthy(xtgt) && (!(alGet(opts, "jit-aln") == nil))) {
		return alCons("jit", alCat("--jit-aln is not supported on ", tgt))
	} else if ((!(ncFlag == nil)) && (!(mtFlag == nil))) {
		return alCons("cli", alCat(mtFlag, " cannot be combined with ", ncFlag))
	} else if ((!alTruthy(xacElfExeTargetP(opts))) && (!(alGet(opts, "bin") == nil))) {
		return alCons("compile", alCat("--out-elf is not supported on ", tgt, " (", xacObjOnlyHint(opts), ")"))
	} else if (alTruthy(wasm) && (!(xacLinkMode(opts) == nil))) {
		return alCons("compile", alCat("--", xacLinkMode(opts), " is not supported on ", tgt, " (wasm32 has no native link step; the --out-obj <path.wasm> module is the final artifact)"))
	} else if (alTruthy(xtgt) && (!alTruthy(ios)) && (!(alGet(opts, "run") == nil))) {
		return alCons("run", alCat("--run is not supported on ", tgt, " (cross-compiled artifact; run it on the target host)"))
	} else if ((!(alGet(opts, "android-api") == nil)) && (!alTruthy(xacAndroidTargetP(opts)))) {
		return alCons("cli", alCat("--android-api is only supported on Android targets (aarch64-linux-android, x86-64-linux-android); got ", tgt))
	} else if ((!(alGet(opts, "emit-modulemap") == nil)) && (alGet(opts, "emit-header") == nil)) {
		return alCons("cli", "--emit-modulemap requires --emit-header <path>")
	} else if (alTruthy(ios) && (!(alGet(opts, "link-exe") == nil))) {
		return alCons("compile", alCat("--link-exe is not supported on ", tgt, " (iOS targets are library-only; use --out-obj or --link-staticlib)"))
	} else if (alTruthy(ios) && (!(alGet(opts, "run") == nil))) {
		return alCons("run", alCat("--run is not supported on ", tgt, " (iOS targets are library-only)"))
	} else if (alTruthy(xacDarwinTargetP(opts)) &&
		(!(alGet(opts, "run") == nil)) &&
		(!alTruthy(xacHostDarwinP()))) {
		return alCons("run", "--run on aarch64-apple-darwin is not supported on a non-Darwin host")
	} else if ((!(alGet(opts, "minos") == nil)) && (!alTruthy(apple))) {
		return alCons("cli", alCat("--minos is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got ", tgt))
	} else if ((!(alGet(opts, "sdk-version") == nil)) && (!alTruthy(apple))) {
		return alCons("cli", alCat("--sdk-version is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got ", tgt))
	} else if ((!(alGet(opts, "out-obj") == nil)) && (!(alGet(opts, "bin") == nil))) {
		return alCons("cli", "--out-obj cannot be combined with --out-elf/--bin")
	} else if (xacOutputModeCount(opts) > 1) {
		return alCons("cli", "--out-elf/--bin, --out-obj, --link-exe, --link-shared, and --link-staticlib are mutually exclusive")
	} else if (alTruthy(alGet(opts, "lib")) && (!(alGet(opts, "bin") == nil))) {
		return alCons("cli", "--lib cannot be combined with --out-elf (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)")
	} else if (alTruthy(alGet(opts, "lib")) && (!(alGet(opts, "link-exe") == nil))) {
		return alCons("cli", "--lib cannot be combined with --link-exe (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)")
	} else if (alTruthy(alGet(opts, "lib")) && (!alTruthy(xacObjModeP(opts)))) {
		return alCons("cli", "--lib requires --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>")
	} else if ((!(alGet(opts, "lib-prefix") == nil)) && (!alTruthy(xacEffectiveLibP(opts)))) {
		return alCons("cli", "--lib-prefix requires --lib (or --link-shared/--link-staticlib, or an iOS target)")
	} else if ((!(alGet(opts, "emit-header") == nil)) && (!alTruthy(xacObjModeP(opts)))) {
		return alCons("cli", "--emit-header requires --out-obj, --link-exe, --link-shared, or --link-staticlib")
	} else if (((!(alGet(opts, "link-libs-rev") == nil)) || (!(alGet(opts, "link-dirs-rev") == nil))) &&
		(alGet(opts, "link-exe") == nil) &&
		(alGet(opts, "link-shared") == nil)) {
		return alCons("cli", "--link-lib and --link-dir require --link-exe or --link-shared")
	} else if ((!(alGet(opts, "run") == nil)) &&
		((!(alGet(opts, "out-obj") == nil)) ||
			(!(alGet(opts, "link-shared") == nil)) ||
			(!(alGet(opts, "link-staticlib") == nil)) ||
			alTruthy(alGet(opts, "lib")))) {
		return alCons("cli", "--run cannot be combined with --out-obj, --lib, --link-shared, or --link-staticlib")
	} else if (((!(alGet(opts, "xao-cache") == nil)) || alTruthy(alGet(opts, "auto-xao"))) &&
		(alTruthy(xacObjModeP(opts)) || (!alTruthy(xacElfExeTargetP(opts))))) {
		return alCons("compile", "--xao-cache/--auto-xao only supports Linux ELF builds (not --out-obj, --link-*, or Apple/Android/Windows/wasm32 targets)")
	} else if ((!alTruthy(xacElfExeTargetP(opts))) &&
		(ncFlag == nil) &&
		(!alTruthy(xacObjModeP(opts))) &&
		((!(alGet(opts, "file") == nil)) || (!(alGet(opts, "manifest") == nil)))) {
		return alCons("compile", alCat("--out-elf is not supported on ", tgt, " (", xacObjOnlyHint(opts), ")"))
	} else {
		return nil
	}
}

// Exported standalone xa_cli entrypoint: handle internal daemon RPC worker, parse/validate args, snapshot streams, and dispatch.
// !caps: (!io !fs !net !exec !try)
func xaCliMain() int64 {
	t0 := sysTimeNs()
	argv := sysArgv()
	argv0 := alListHeadOr(argv, "")
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	selfDir := argv0
	if alEqual(alHead(args), "--internal-daemon-rpc") {
		ms := xacParseUint(nth(2, args))
		if ((!(alHead(alTail(args)) == nil)) && alTruthy(ms) && (ms >= 1) && (ms <= 60000)) {
			return xacUxRpcWorker(
				alHead(alTail(args)),
				ms,
				alEqual(alListHeadOr(alTail(alTail(alTail(args))), nil), "pipe"),
			)
		} else {
			return 1
		}
	} else if (args == nil) {
		return xacErr("no arguments given (use --help for usage)")
	} else {
		return xacLetOkWith(
			e(func() any { if alTruthy(xacListContainsP(args, "--json")) { return xacEmitJsonErr("cli", e, 1, t0) }; return xacErr(e) }()),
			(opts0(xacHostDarwinResult(xacParseArgsLoop(args, xacDefaultOpts()))))(_args(xacValidateArgs(alGet(opts0, "args")))),
			func() any {
				sourceOutputErr := xacSourceOutputConflictErr(opts0)
				preErr := func() any {
					if alTruthy(alGet(opts0, "help")) {
						return nil
					} else if (alTruthy(alGet(opts0, "strict-types")) && alTruthy(alGet(opts0, "no-typecheck"))) {
						return alCons("cli", "--strict-types cannot be combined with --no-typecheck")
					} else if alTruthy(sourceOutputErr) {
						return alCons("cli", sourceOutputErr)
					} else if (alTruthy(alGet(opts0, "native")) &&
						(alGet(opts0, "verify") == nil) &&
						(alGet(opts0, "verify-native") == nil)) {
						return alCons("cli", "--native is only valid with --verify (use --verify --native or --verify-native)")
					} else if (alTruthy(alGet(opts0, "verify-native")) ||
						(alTruthy(alGet(opts0, "verify")) && alTruthy(alGet(opts0, "native")))) {
						ce := xacVerifyNativeConflictErr(opts0)
						if (ce == nil) {
							return nil
						} else {
							return alCons("verify-native", ce)
						}
					} else if (!(xacStrictTypesConflictErr(opts0) == nil)) {
						return xacStrictTypesConflictErr(opts0)
					} else if (!(xacAcrConflictErr(opts0) == nil)) {
						return xacAcrConflictErr(opts0)
					} else if (!(xacDaemonFlagsConflictErr(opts0) == nil)) {
						return xacDaemonFlagsConflictErr(opts0)
					} else if (!(xacNoTypecheckConflictErr(opts0) == nil)) {
						return xacNoTypecheckConflictErr(opts0)
					} else if (!(xacFmtOnlyOptErr(opts0) == nil)) {
						return alCons("cli", xacFmtOnlyOptErr(opts0))
					} else if alTruthy(alGet(opts0, "fmt")) {
						ce := xacFmtConflictErr(opts0)
						if (ce == nil) {
							return nil
						} else {
							return alCons("fmt", ce)
						}
					} else if alTruthy(alGet(opts0, "expand-macros")) {
						ce := xacExpandMacrosConflictErr(opts0)
						if (ce == nil) {
							return nil
						} else {
							return alCons("expand-macros", ce)
						}
					} else if (alTruthy(alGet(opts0, "emit-air")) || alTruthy(alGet(opts0, "emit-air-l"))) {
						ce := xacEmitAirConflictErr(opts0)
						if (ce == nil) {
							return nil
						} else {
							return alCons(func() any { if alTruthy(alGet(opts0, "emit-air-l")) { return "emit-air-l" }; return "emit-air" }(), ce)
						}
					} else if (!(xacMtConflictErr(opts0) == nil)) {
						return xacMtConflictErr(opts0)
					} else {
						return nil
					}
				}()
				if (!(preErr == nil)) {
					return xacErrOpts(opts0, alHead(preErr), alTail(preErr), 1, t0)
				} else {
					mres := xacMatKeys(
						func() any { if alTruthy(alGet(opts0, "fmt-in-place")) { return []any{"file-arg", "aln-file-arg", "jit-aln"} }; return []any{"file", "file-arg", "aln-file-arg", "jit-aln"} }(),
						opts0,
						nil,
					)
					if (alHead(mres) == nil) {
						rc := xacErrOpts(opts0, "cli", alHead(alTail(mres)), 1, t0)
						xacRmTempDir(alTail(alTail(mres)))
						return rc
					} else {
						mp := alTail(mres)
						rc := xacDispatchSt(alAt(mp, 0), selfDir, t0, alAt(mp, 2))
						xacRmTempDir(alAt(mp, 1))
						return rc
					}
				}
			}(),
		)
	}
}

