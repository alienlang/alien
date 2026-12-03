// [Alien pure view (go) | 1017 fns, 0 structs | 84 effectful]
// effects: sys-exec=41, spawn=1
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
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	default:
		return nil
	}
}
func alVecRef(v any, i int64) any { return alAt(v, i) }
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
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alIsVec(x any) bool { _, ok := x.([]any); return ok }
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
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alNaN() float64 { var z float64; return z / z }
func alInf(sign float64) float64 { var z float64; return sign / z }
func alCatchReturn(fn func() any) (res any) {
	defer func() {
		if r := recover(); r != nil {
			res = r
		}
	}()
	return fn()
}
func alReturnVal(v any) any { panic(v) }
func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }
func alForce(ch chan any) any { return <-ch }
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Hygienic 3-way language dispatch (evaluates lang once): py | js/ts | rust.
// macro
func xarLangCase(lang any, pyExpr any, jsExpr any, rsExpr any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("lang#"), alUnquote(lang))), alList(alSym("if"), alList(alSym("equal"), alSym("lang#"), "py"), alUnquote(pyExpr), alList(alSym("if"), alList(alSym("or"), alList(alSym("equal"), alSym("lang#"), "js"), alList(alSym("equal"), alSym("lang#"), "ts")), alUnquote(jsExpr), alUnquote(rsExpr)))))
}

// Discovered pure macro (via alien-fmt --discover-macros)
// Two-way string-equality shorthand used across dispatch checks to avoid repeating `equal`.
// macro
func xarStrEq2(x any, a any, b any) any {
	return alQuasiquote(alList(alSym("or"), alList(alSym("equal"), alUnquote(x), alUnquote(a)), alList(alSym("equal"), alUnquote(x), alUnquote(b))))
}

// Hygienic multi-substring assertion helper (evaluates hay once).
// macro
func xarHasAllIn(h any, needles ...any) any {
	if (needles == nil) {
		return alQuasiquote(alList(alSym("not"), nil))
	} else if (alTail(needles) == nil) {
		return alQuasiquote(alList(alSym("xar-str-contains-p"), alUnquote(h), alUnquote(alHead(needles))))
	} else {
		return alQuasiquote(alList(alSym("and"), alList(alSym("xar-str-contains-p"), alUnquote(h), alUnquote(alHead(needles))), alList(alSym("xar-has-all-in"), alUnquote(h), alUnquoteSplice(alTail(needles)))))
	}
}

// Evaluate the haystack once and assert that every listed substring appears in it.
// macro
func xarHasAll(hay any, needles ...any) any {
	if (needles == nil) {
		return alQuasiquote(alList(alSym("progn"), alUnquote(hay), alList(alSym("not"), nil)))
	} else {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("h#"), alUnquote(hay))), alList(alSym("xar-has-all-in"), alSym("h#"), alUnquoteSplice(needles))))
	}
}

// Self-test parse-and-report wrapper (single-eval, 0-body safe).
// macro
func xarWithParsed(label any, formsVar any, srcExpr any, body ...any) any {
	bforms := func() any { if (body == nil) { return []any{nil} }; return body }()
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("lbl#"), alUnquote(label)), alList(alSym("pres#"), alList(alSym("xar-parse-lisp"), alUnquote(srcExpr)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("pres#"))), alList(alSym("xar-st-report"), alSym("lbl#"), nil, alList(alSym("cdr"), alSym("pres#"))), alList(alSym("let"), alList(alList(alUnquote(formsVar), alList(alSym("cdr"), alSym("pres#")))), alUnquoteSplice(bforms)))))
}

// Write rendered py/js to temp dir, validate with python3/node, unlink, run body.
// macro
func xarWithPyJsCheck(td any, stem any, pyOut any, jsOut any, pyOk any, pyErr any, jsOk any, jsErr any, body ...any) any {
	bforms := func() any { if (body == nil) { return []any{nil} }; return body }()
	return alQuasiquote(alList(alSym("let*"), alList(alList(alSym("td#"), alUnquote(td)), alList(alSym("stem#"), alUnquote(stem)), alList(alSym("pyo#"), alUnquote(pyOut)), alList(alSym("jso#"), alUnquote(jsOut)), alList(alSym("pyp#"), alList(alSym("xar-path-join"), alSym("td#"), alList(alSym("cat"), alSym("stem#"), ".py"))), alList(alSym("jsp#"), alList(alSym("xar-path-join"), alSym("td#"), alList(alSym("cat"), alSym("stem#"), ".js")))), alList(alSym("progn"), alList(alSym("write-file"), alSym("pyp#"), alSym("pyo#")), alList(alSym("write-file"), alSym("jsp#"), alSym("jso#")), alList(alSym("bind"), alList(alUnquote(pyOk), alUnquote(pyErr)), alList(alSym("xar-validate-py"), alSym("pyp#")), alList(alSym("bind"), alList(alUnquote(jsOk), alUnquote(jsErr)), alList(alSym("xar-validate-js"), alSym("jsp#")), alList(alSym("progn"), alList(alSym("xar-safe-unlink"), alSym("pyp#")), alList(alSym("xar-safe-unlink"), alSym("jsp#")), alUnquoteSplice(bforms)))))))
}

// Shared type aliases for common renderer containers and pure higher-order callbacks.
type XarStrList = []string

type XarStrSet = map[string]bool

type XarStrMap = map[string]string

type XarParseRes = struct{ Head bool; Tail any }

type XarMapFn[A any, B any] = func(A) B

type XarPred[A any] = func(A) bool

// Write rendered output bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
// !caps: !io
func xarWriteStdout(s string) any {
	if (alLen(s) == 0) {
		return nil
	} else {
		return writeStdout(s)
	}
}

// Write a diagnostic directly to stderr (fd 2), never falling back to stdout.
// !caps: !io
func xarWriteStderr(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, -1) == 10) {
		return printErr(alSub(s, 0, alWrap((n - 1))))
	} else {
		return printErr(s)
	}
}

// Emit a prefixed `alien-render: error:` message to stderr and return CLI exit code 1.
// !caps: (!io !fs)
func xarErr(msg string) int64 {
	xarWriteStderr(alCat("alien-render: error: ", msg, "\n"))
	return 1
}

// Tail-recursive `rev-append` prepending reversed list elements onto an existing tail without stack
// growth.
func xarRevAppend[A any](rxs []A, tail any) any {
	if (rxs == nil) {
		return tail
	} else {
		return xarRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Tail-recursive list concatenation built on `xar-rev-append` for pure-by-default stack safety.
func xarAppendFast[A any](xs []A, ys []A) []A {
	return xarRevAppend(reverse(xs), ys)
}

// Tail-recursively apply a pure transform function to every element of a list.
func xarMapListLoop[A any, B any](xs []A, f XarMapFn[A, B], acc []B) []B {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xarMapListLoop(alTail(xs), f, alCons(f(alHead(xs)), acc))
	}
}

// Map a pure checked function over a list preserving element order.
func xarMapList[A any, B any](xs []A, f XarMapFn[A, B]) []B {
	return xarMapListLoop(xs, f, nil)
}

// Check whether a pure predicate holds for every element of a list.
func xarAllP[A any](xs []A, pred XarPred[A]) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xarAllP(alTail(xs), pred)
	} else {
		return nil
	}
}

// Tail-recursive accumulator measuring a proper list's length, returning -1 if a dotted tail is
// encountered.
func xarProperListLenLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xarProperListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Return the length of a proper list, or -1 for improper/dotted lists.
func xarProperListLen(xs any) any {
	return xarProperListLenLoop(xs, 0)
}

// Predicate checking that a value is nil or a nil-terminated proper list.
func xarProperListP(xs any) any {
	return (xarProperListLen(xs) >= 0)
}

// Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
// !caps: !io
func xarMsSince(t0 any) any {
	dt := (sysTimeNs() - t0)
	if (dt < 0) {
		return 0
	} else {
		return alDiv(dt, 1000000)
	}
}

// Format a nanosecond duration as rounded milliseconds with one decimal digit (e.g. `12.3`).
func xarFormatMs(dtNs any) any {
	safeDt := func() any { if (dtNs < 0) { return 0 }; return dtNs }()
	tenths := alDiv((safeDt + 50000), 100000)
	whole := alDiv(tenths, 10)
	frac := alMod(tenths, 10)
	return alCat(alStr(whole), ".", alStr(frac))
}

// Return true if a path exists on disk and is not a directory.
// !caps: !fs-ro
func xarRegularFileP(path any) any {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))))
}

// Unlink a temporary file only if the path is non-nil and refers to an existing regular file.
// !caps: !fs
func xarSafeUnlink(path any) any {
	if ((!(path == nil)) && alTruthy(xarRegularFileP(path))) {
		return sysUnlink(path)
	} else {
		return nil
	}
}

// Join a directory prefix and child path with `/`, avoiding duplicate slashes.
func xarPathJoin(dir string, name string) string {
	if (alLen(dir) == 0) {
		return name
	} else if (alAt(dir, alWrap((alLen(dir) - 1))) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Tail-recursively count newline bytes in a buffer using SSE2 `bytes-find-byte`.
func xarCountLinesLoop(s string, i int64, n int64, acc int64) int64 {
	hit := bytesFindByte(s, i, 10)
	if (hit < 0) {
		return acc
	} else {
		return xarCountLinesLoop(s, alWrap((hit + 1)), n, alWrap((acc + 1)))
	}
}

// Count logical lines in a rendered source string, counting a final unterminated line as one.
func xarCountLines(s string) int64 {
	n := alLen(s)
	if (n == 0) {
		return 0
	} else {
		nls := xarCountLinesLoop(s, 0, n, 0)
		if (alAt(s, alWrap((n - 1))) == 10) {
			return nls
		} else {
			return alWrap((nls + 1))
		}
	}
}

// Return true if a haystack byte string contains the given substring.
func xarStrContainsP(hay string, needle string) bool {
	if (alLen(needle) == 0) {
		return true
	} else {
		return (stringFind(hay, needle, 0) >= 0)
	}
}

// Build a run of spaces in 8-space chunks for deep indentation levels beyond the precomputed cache.
func xarSpacesLoop(n int64, acc XarStrList) string {
	if (n <= 0) {
		return bytesConcat(acc)
	} else if (n >= 8) {
		return xarSpacesLoop(alWrap((n - 8)), alCons("        ", acc))
	} else {
		return xarSpacesLoop(alWrap((n - 1)), alCons(" ", acc))
	}
}

// Return 4-space indentation for Python and Rust output, fast-pathing nesting depths 0..6.
func xarIndent(lvl int64) string {
	__xar_case_k := lvl
	switch __xar_case_k {
	case 0:
		return ""
	case 1:
		return "    "
	case 2:
		return "        "
	case 3:
		return "            "
	case 4:
		return "                "
	case 5:
		return "                    "
	case 6:
		return "                        "
	default:
		return xarSpacesLoop(alWrap((lvl * 4)), nil)
	}
}

// Return 2-space indentation for JS/TS output, fast-pathing nesting depths 0..6.
func xarIndent2(lvl int64) string {
	__xar_case_k := lvl
	switch __xar_case_k {
	case 0:
		return ""
	case 1:
		return "  "
	case 2:
		return "    "
	case 3:
		return "      "
	case 4:
		return "        "
	case 5:
		return "          "
	case 6:
		return "            "
	default:
		return xarSpacesLoop(alWrap((lvl * 2)), nil)
	}
}

// Select 2-space indentation for JS/TS and 4-space indentation for Python/Rust.
func xarLangIndent(lang string, lvl int64) string {
	if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return xarIndent2(lvl)
	} else {
		return xarIndent(lvl)
	}
}

// Return one indentation step string for any supported human target language.
func xarLangUnit(lang string) string {
	if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return "  "
	} else if alEqual(lang, "go") {
		return "\t"
	} else {
		return "    "
	}
}

// Tail-recursively prepend PAD after every non-trailing newline that is not followed by another newline.
func xarIndentContLoop(s string, i int64, n int64, pad string, seg int64, acc XarStrList) string {
	pos := stringFind(s, "\n", i)
	if (pos < 0) {
		return bytesConcat(reverse(func() any { if (seg < n) { return alCons(alSub(s, seg, n), acc) }; return acc }()))
	} else {
		nxt := alWrap((pos + 1))
		if ((nxt >= n) || (alAt(s, nxt) == 10)) {
			return xarIndentContLoop(s, nxt, n, pad, nxt, alCons(alSub(s, seg, nxt), acc))
		} else {
			return xarIndentContLoop(s, nxt, n, pad, nxt, alCons(pad, alCons(alSub(s, seg, nxt), acc)))
		}
	}
}

// Align continuation lines (lines 2..N) of a multi-line expression string S to indent prefix PAD.
func xarIndentCont(s string, pad string) string {
	if ((alLen(pad) == 0) || (stringFind(s, "\n", 0) < 0)) {
		return s
	} else {
		return xarIndentContLoop(s, 0, alLen(s), pad, 0, nil)
	}
}

// Check whether a sequence of rendered items contains any newline or exceeds LIMIT columns on one line.
func xarListNeedsWrapP(items XarStrList, total int64, limit int64) bool {
	if (items == nil) {
		return (total > limit)
	} else {
		it := alHead(items)
		if (stringFind(it, "\n", 0) >= 0) {
			return true
		} else {
			nextTot := alWrap((total + alWrap((alLen(it) + func() any { if (alTail(items) == nil) { return 0 }; return 2 }()))))
			if (nextTot > limit) {
				return true
			} else {
				return xarListNeedsWrapP(alTail(items), nextTot, limit)
			}
		}
	}
}

// Render wrapped delimited items one per indented line, optionally omitting the trailing comma on the last item.
func xarFmtDelimItemsLoop(items XarStrList, unit string, trail bool, acc XarStrList) string {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		it := xarIndentCont(alHead(items), unit)
		rem := alTail(items)
		endS := func() any { if ((!(rem == nil)) || alTruthy(trail)) { return ",\n" }; return "\n" }()
		return xarFmtDelimItemsLoop(rem, unit, trail, alCons(alCat(unit, it, endS), acc))
	}
}

// Format OPEN + ITEMS + CLOSE inline when short and single-line, or wrapped across indented lines when long.
func xarFmtDelim(open string, close_2 string, items XarStrList, unit string, trail bool, limit int64) string {
	if (items == nil) {
		return alCat(open, close_2)
	} else if ((alTail(items) == nil) && (stringFind(alHead(items), "\n", 0) < 0)) {
		return alCat(open, alHead(items), close_2)
	} else if alTruthy(xarListNeedsWrapP(items, alWrap((alLen(open) + alLen(close_2))), limit)) {
		return alCat(open, "\n", xarFmtDelimItemsLoop(items, unit, trail, nil), close_2)
	} else {
		return alCat(open, stringJoin(items, ", "), close_2)
	}
}

// Render wrapped binary-operator operands with trailing OP and no newline before `)` so Go ASI, JS/TS, Rust, Python, and Erlang all parse cleanly.
func xarFmtBinChainLoop(parts XarStrList, op string, unit string, first bool, acc XarStrList) string {
	if (parts == nil) {
		return bytesConcat(reverse(acc))
	} else {
		it := xarIndentCont(alHead(parts), unit)
		rem := alTail(parts)
		pfx := func() any { if alTruthy(first) { return "(" }; return unit }()
		endS := func() any { if (rem == nil) { return ")" }; return alCat(" ", op, "\n") }()
		return xarFmtBinChainLoop(rem, op, unit, nil, alCons(alCat(pfx, it, endS), acc))
	}
}

// Format an n-ary logical operator chain inline when short, or wrapped inside parens with trailing operators when long.
func xarFmtBinChain(parts XarStrList, op string, unit string, limit int64) string {
	sep := alCat(" ", op, " ")
	np := xarProperListLen(parts)
	gaps := func() any { if (np > 1) { return alWrap((np - 1)) }; return 0 }()
	if (!(alTruthy(xarListNeedsWrapP(parts, alWrap((2 + alWrap((alLen(op) * gaps)))), limit)))) {
		return alCat("(", stringJoin(parts, sep), ")")
	} else {
		return xarFmtBinChainLoop(parts, op, unit, true, nil)
	}
}

// Scan string S for any newline occurring at delimiter depth 0 outside quoted string literals.
func xarHasDepth0NlLoop(s string, i int64, n int64, depth int64, inStr int64, esc bool) bool {
	if (i >= n) {
		return nil
	} else {
		cc := alAt(s, i)
		if (!(inStr == 0)) {
			if alTruthy(esc) {
				return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, depth, inStr, nil)
			} else if (cc == 92) {
				return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, depth, inStr, true)
			} else if (cc == inStr) {
				return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, depth, 0, nil)
			} else {
				return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, depth, inStr, nil)
			}
		} else if ((cc == 34) || (cc == 39)) {
			return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, depth, cc, nil)
		} else if ((cc == 40) || (cc == 91) || (cc == 123)) {
			return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 0, nil)
		} else if ((cc == 41) || (cc == 93) || (cc == 125)) {
			return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, func() any { if (depth > 0) { return alWrap((depth - 1)) }; return 0 }(), 0, nil)
		} else if ((cc == 10) && (depth == 0)) {
			return true
		} else {
			return xarHasDepth0NlLoop(s, alWrap((i + 1)), n, depth, 0, nil)
		}
	}
}

// Parenthesize a multi-line Python condition whenever a newline occurs at delimiter depth 0 so `if`/`elif`/`case` headers stay syntax-valid.
func xarWrapPyCond(c string) string {
	if (stringFind(c, "\n", 0) < 0) {
		return c
	} else if alTruthy(xarHasDepth0NlLoop(c, 0, alLen(c), 0, 0, nil)) {
		return alCat("(\n    ", xarIndentCont(c, "    "), "\n)")
	} else {
		return c
	}
}

// Convert a 0..15 nibble into its lowercase ASCII hexadecimal byte.
func xarHexNibble(v int64) string {
	if (v < 10) {
		return bytesByte(alWrap((48 + v)))
	} else {
		return bytesByte(alWrap((87 + v)))
	}
}

// Escape quotes, backslashes, and ASCII control bytes for double-quoted target string literals.
func xarEscapeCtrl(cc int64) string {
	__xar_case_k := cc
	switch __xar_case_k {
	case 10:
		return "\\n"
	case 13:
		return "\\r"
	case 9:
		return "\\t"
	case 34:
		return "\\\""
	case 92:
		return "\\\\"
	default:
		return alCat("\\x", xarHexNibble(((cc >> 4) & 15)), xarHexNibble((cc & 15)))
	}
}

// Tail-recursively slice and escape a byte string into a double-quoted host string literal.
func xarEscapeStrLoop(s string, i int64, n int64, seg int64, acc XarStrList) string {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return bytesConcat(alCons("\"", reverse(alCons("\"", acc2))))
	} else {
		cc := alAt(s, i)
		if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarEscapeStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xarEscapeCtrl(cc), acc2))
		} else {
			return xarEscapeStrLoop(s, alWrap((i + 1)), n, seg, acc)
		}
	}
}

// Render an Alien string as a double-quoted literal with standard escapes for quotes, backslashes,
// and control bytes.
func xarEscapeStr(s string) string {
	return xarEscapeStrLoop(s, 0, alLen(s), 0, nil)
}

// ---- non-UTF-8 string bytes -------------------------------------------------------------------------------------
// Alien strings are byte strings. Python/JS/TS/Rust source must be valid UTF-8, so every byte of the rendered text that
// is not part of a well-formed UTF-8 sequence is written as an escape: Python/JS/TS use the surrogateescape convention
// the views' al_* helpers already assume (byte 0xB -> U+DC<B>, `\udcXX`); Rust (str literals cannot hold raw bytes)
// uses U+FFFD (`\u{FFFD}`), a documented lossy view. Well-formed sequences pass through untouched.
// Verify that a byte at the given index is in bounds and within an inclusive UTF-8 byte range.
func xarContP(s any, i any, n any, lo any, hi any) any {
	return ((i < n) && (alAt(s, i) >= lo) && (alAt(s, i) <= hi))
}

// Return the valid UTF-8 sequence length (1..4) starting at the current offset, or 0 for
// ill-formed/surrogate/overlong bytes.
func xarUtf8SeqLen(s any, i any, n any) any {
	c := alAt(s, i)
	if (c < 128) {
		return 1
	} else if ((c >= 194) && (c <= 223)) {
		if alTruthy(xarContP(s, alWrap((i + 1)), n, 128, 191)) {
			return 2
		} else {
			return 0
		}
	} else if (c == 224) {
		if (alTruthy(xarContP(s, alWrap((i + 1)), n, 160, 191)) &&
			alTruthy(xarContP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if (c == 237) {
		if (alTruthy(xarContP(s, alWrap((i + 1)), n, 128, 159)) &&
			alTruthy(xarContP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if ((c >= 225) && (c <= 239)) {
		if (alTruthy(xarContP(s, alWrap((i + 1)), n, 128, 191)) &&
			alTruthy(xarContP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if (c == 240) {
		if (alTruthy(xarContP(s, alWrap((i + 1)), n, 144, 191)) &&
			alTruthy(xarContP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xarContP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else if ((c >= 241) && (c <= 243)) {
		if (alTruthy(xarContP(s, alWrap((i + 1)), n, 128, 191)) &&
			alTruthy(xarContP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xarContP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else if (c == 244) {
		if (alTruthy(xarContP(s, alWrap((i + 1)), n, 128, 143)) &&
			alTruthy(xarContP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xarContP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Format an isolated non-UTF-8 byte as `\udcXX` surrogateescape (Py/JS/TS) or `\u{FFFD}` (Rust).
func xarBadByteEsc(c any, lang any) any {
	if alEqual(lang, "rust") {
		return "\\u{FFFD}"
	} else {
		return alCat("\\udc", xarHexNibble(((c >> 4) & 15)), xarHexNibble((c & 15)))
	}
}

// SWAR fast-path scanning 4 bytes at a time with `0x80808080` to skip pure-ASCII spans in string literals.
func xarAsciiScan4(s any, i any, lim any) any {
	if (i > lim) {
		return i
	} else if ((bytesU32At(s, i) & 2155905152) == 0) {
		return xarAsciiScan4(s, alWrap((i + 4)), lim)
	} else {
		return i
	}
}

// Find the first non-ASCII byte (>= 128) at or after `i` by combining 4-byte SWAR scanning with a scalar tail scan.
func xarFindNonAscii(s any, i any, n any) any {
	i0 := xarAsciiScan4(s, i, alWrap((n - 4)))
	return xarFindNonAsciiTail(s, i0, n)
}

// Finish scanning for a byte >= 128 one byte at a time after `xar-ascii-scan4` stops at a high bit or the final <4 bytes.
func xarFindNonAsciiTail(s any, i any, n any) any {
	if (i >= n) {
		return n
	} else if (alAt(s, i) >= 128) {
		return i
	} else {
		return xarFindNonAsciiTail(s, alWrap((i + 1)), n)
	}
}

// Tail-recursively pass valid UTF-8 spans through verbatim while escaping every ill-formed byte.
func xarFixBytesLoop(s any, i any, n any, seg any, lang any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (seg == 0)) {
			return s
		} else {
			return bytesConcat(reverse(func() any { if (n > seg) { return alCons(alSub(s, seg, n), acc) }; return acc }()))
		}
	} else {
		c := alAt(s, i)
		if (c < 128) {
			return xarFixBytesLoop(s, xarFindNonAscii(s, alWrap((i + 1)), n), n, seg, lang, acc)
		} else {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarFixBytesLoop(s, alWrap((i + k)), n, seg, lang, acc)
			} else {
				return xarFixBytesLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), lang, alCons(xarBadByteEsc(c, lang), func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()))
			}
		}
	}
}

// Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence.
func xarFixBytes(s any, lang any) any {
	n := alLen(s)
	p := xarFindNonAscii(s, 0, n)
	if (p >= n) {
		return s
	} else {
		return xarFixBytesLoop(s, p, n, 0, lang, nil)
	}
}

// Tail-recursively populate a unique map-backed membership set from a list of keys.
// !unique: m: (!map a bool), -> (!map a bool)
func xarListToSetLoop[A any](xs []A, m map[A]bool) map[A]bool {
	if (xs == nil) {
		return m
	} else {
		return xarListToSetLoop(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Convert a list of keys into an O(1)-lookup map set.
func xarListToSet[A any](xs []A) map[A]bool {
	return xarListToSetLoop(xs, map[any]any{})
}

// Tail-recursively copy vector elements from back to front into a cons list.
func xarVecToListLoop[A any](v []A, i int64, acc []A) []A {
	if (i < 0) {
		return acc
	} else {
		return xarVecToListLoop(v, alWrap((i - 1)), alCons(alAt(v, i), acc))
	}
}

// Convert a vector into a proper list preserving element order.
func xarVecToList[A any](v []A) []A {
	return xarVecToListLoop(v, alWrap((alLen(v) - 1)), nil)
}

// Collapse whitespace (including UTF-8 U+2028/U+2029) and truncate to 120 bytes for `--annotate`
// comments.
func xarCompactStrLoop(s any, i any, n any, seg any, acc any, lastWs any) any {
	if ((i >= n) || (i >= 120)) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		out := func() any { if ((acc == nil) && (seg == 0) && (i >= n)) { return s }; return bytesConcat(reverse(acc2)) }()
		if (i < n) {
			return alCat(out, "...")
		} else {
			return out
		}
	} else {
		cc := alAt(s, i)
		if ((cc == 226) &&
			(alWrap((i + 2)) < n) &&
			(alAt(s, alWrap((i + 1))) == 128) &&
			((alAt(s, alWrap((i + 2))) == 168) || (alAt(s, alWrap((i + 2))) == 169))) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			if alTruthy(lastWs) {
				return xarCompactStrLoop(s, alWrap((i + 3)), n, alWrap((i + 3)), acc2, true)
			} else {
				return xarCompactStrLoop(s, alWrap((i + 3)), n, alWrap((i + 3)), alCons(" ", acc2), true)
			}
		} else if ((cc == 10) || (cc == 13) || (cc == 9) || (cc == 32)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			if alTruthy(lastWs) {
				return xarCompactStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), acc2, true)
			} else {
				return xarCompactStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(" ", acc2), true)
			}
		} else {
			return xarCompactStrLoop(s, alWrap((i + 1)), n, seg, acc, nil)
		}
	}
}

// Strip line breaks (including U+2028/U+2029) and break `*/` inside block comments so rendered
// comments stay syntactically safe.
func xarSanitizeCommentLoop(s any, i any, n any, seg any, isBlock any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (seg == 0)) {
			return s
		} else {
			return bytesConcat(reverse(func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()))
		}
	} else {
		cc := alAt(s, i)
		if ((cc == 10) || (cc == 13)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons(" ", acc2))
		} else if ((cc == 226) &&
			(alWrap((i + 2)) < n) &&
			(alAt(s, alWrap((i + 1))) == 128) &&
			((alAt(s, alWrap((i + 2))) == 168) || (alAt(s, alWrap((i + 2))) == 169))) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarSanitizeCommentLoop(s, alWrap((i + 3)), n, alWrap((i + 3)), isBlock, alCons(" ", acc2))
		} else if (alTruthy(isBlock) && (cc == 42) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 47)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			return xarSanitizeCommentLoop(s, alWrap((i + 2)), n, alWrap((i + 2)), isBlock, alCons("* /", acc2))
		} else {
			return xarSanitizeCommentLoop(s, alWrap((i + 1)), n, seg, isBlock, acc)
		}
	}
}

// Make arbitrary text safe to embed inside a single-line or block comment in any target language.
func xarSanitizeComment(s any, isBlock any) any {
	return xarSanitizeCommentLoop(s, 0, alLen(s), 0, isBlock, nil)
}

// Format a single-line source annotation comment showing the original Alien S-expression for
// `--annotate`.
func xarAnnotateLine(form any, lang any) any {
	pfx := func() any {
		if alEqual(lang, "py") {
			return "# Alien: "
		} else if alEqual(lang, "erl") {
			return "% Alien: "
		} else if alEqual(lang, "compact") {
			return "; Alien: "
		} else {
			return "// Alien: "
		}
	}()
	raw := formatSexp(form)
	cmp := xarCompactStrLoop(raw, 0, alLen(raw), 0, nil, nil)
	return alCat(pfx, cmp, "\n")
}

// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
func xarSkipShebang(s any, n any) any {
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

// Advance past ASCII whitespace and `;`-to-newline comments during raw-source scanning.
func xarSkipWs(s any, idx any, n any) any {
	p := bytesSkipWs(s, idx)
	if (p >= n) {
		return n
	} else if (alAt(s, p) == 59) {
		nl := bytesFindByte(s, alWrap((p + 1)), 10)
		if (nl < 0) {
			return n
		} else {
			return xarSkipWs(s, alWrap((nl + 1)), n)
		}
	} else {
		return p
	}
}

// Decode a single backslash-escaped character inside an Alien string literal.
func xarUnescChar(ncc any, s any, idx1 any) any {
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

// Slow-path string literal scanner handling backslash escapes after a `\` is encountered.
func xarScanStrEsc(s any, idx any, n any, segStart any, acc any) any {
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
			rep := xarUnescChar(alAt(s, idx1), s, idx1)
			nxt := alWrap((idx + 2))
			return xarScanStrEsc(s, nxt, n, nxt, alCons(rep, acc2))
		} else {
			return xarScanStrEsc(s, alWrap((idx + 1)), n, segStart, acc)
		}
	}
}

// Locate the first backslash before a closing quote, or return -1 when the string needs no
// unescaping.
func xarFindBsBefore(s any, idx any, end any) any {
	if (idx >= end) {
		return -1
	} else if (alAt(s, idx) == 92) {
		return idx
	} else {
		return xarFindBsBefore(s, alWrap((idx + 1)), end)
	}
}

// Fast-path string literal scanner that slices directly when no backslash precedes the closing quote.
func xarScanStrFast(s any, start any, n any) any {
	q := bytesFindByte(s, start, 34)
	if (q < 0) {
		return alCons(nil, "unterminated string literal")
	} else {
		bs := xarFindBsBefore(s, start, q)
		if (bs < 0) {
			return alCons(true, alCons(alWrap((q + 1)), alSub(s, start, q)))
		} else {
			return xarScanStrEsc(s, bs, n, start, nil)
		}
	}
}

// |...| raw-text token scanner for the span-preserving rewriters below: at a token start `|` the token runs to the matching
// unescaped `|` (backslash escapes the next byte), exactly like the compiler's reader; elsewhere `|` is an ordinary atom byte.
func xarBarEnd(s any, i any, n any) any {
	if (i >= n) {
		return n
	} else {
		c := alAt(s, i)
		if (c == 92) {
			return xarBarEnd(s, alWrap((i + 2)), n)
		} else if (c == 124) {
			return alWrap((i + 1))
		} else {
			return xarBarEnd(s, alWrap((i + 1)), n)
		}
	}
}

// Return the end offset of an atom token, matching `|...|` escaped symbols identically to the
// compiler reader.
func xarAtomEnd(s any, i any, n any, from any) any {
	if (alAt(s, i) == 124) {
		return xarBarEnd(s, alWrap((i + 1)), n)
	} else {
		return bytesScanAtom(s, from)
	}
}

// Reader: the compiler's own builtin parse-lisp (authoritative). The only adaptation is the renderer's AST convention for
// vector literals: #(a b) is carried as (__xa_vec_lit a b).
// Tail-recursively rewrite vector literals inside a cons list (preserving dotted tails) into
// `(__xa_vec_lit ...)` forms.
func xarVlList(x any, acc any) any {
	if pairp(x) {
		return xarVlList(alTail(x), alCons(xarVl(alHead(x)), acc))
	} else {
		return xarRevAppend(acc, xarVl(x))
	}
}

// Rewrite a parsed vector literal into the renderer's `(__xa_vec_lit elem ...)` AST representation.
func xarVlVec(v any, i any, acc any) any {
	if (i < 0) {
		return alCons(alSym("__xa_vec_lit"), acc)
	} else {
		return xarVlVec(v, alWrap((i - 1)), alCons(xarVl(alAt(v, i)), acc))
	}
}

// Recursively adapt `parse-lisp` output by converting vector literals into `(__xa_vec_lit ...)` AST
// nodes.
func xarVl(x any) any {
	if pairp(x) {
		return xarVlList(x, nil)
	} else if vecp(x) {
		return xarVlVec(x, alWrap((alLen(x) - 1)), nil)
	} else {
		return x
	}
}

// the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
func xarLcFirst(msg any) any {
	if (stringp(msg) && (alLen(msg) > 0)) {
		return alCat(stringDowncase(alSub(msg, 0, 1)), alSub(msg, 1, alLen(msg)))
	} else {
		return msg
	}
}

// Zero-allocation check: does parsed AST contain any vector literal #( ... )?
func xarHasVecLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if vecp(x) {
			return true
		} else if pairp(x) {
			return xarHasVecLoop(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xarHasVecLoop(rem)
		}
	}
}

// Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
// lower-casing error text.
func xarParseLisp(src string) XarParseRes {
	r := tryParseLisp(src)
	if alEq(alAt(r, 0), alSym("ok")) {
		ast := alAt(r, 1)
		return alCons(true, func() any { if ((stringFind(src, "#(", 0) < 0) || (!alTruthy(xarHasVecLoop([]any{ast})))) { return ast }; return xarVl(ast) }())
	} else {
		return alCons(nil, xarLcFirst(alAt(r, 1)))
	}
}

// Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
// as bare identifiers.
func xarKwPy() map[any]any {
	return xarListToSet([]any{
		"False",
		"None",
		"True",
		"and",
		"as",
		"assert",
		"async",
		"await",
		"break",
		"class",
		"continue",
		"def",
		"del",
		"elif",
		"else",
		"except",
		"finally",
		"for",
		"from",
		"global",
		"if",
		"import",
		"in",
		"is",
		"lambda",
		"nonlocal",
		"not",
		"or",
		"pass",
		"raise",
		"return",
		"try",
		"while",
		"with",
		"yield",
		"match",
		"case",
		"type",
	})
}

// Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers.
func xarKwJs() map[any]any {
	return xarListToSet([]any{
		"var",
		"let",
		"const",
		"function",
		"return",
		"class",
		"new",
		"delete",
		"in",
		"of",
		"default",
		"switch",
		"case",
		"break",
		"continue",
		"try",
		"catch",
		"finally",
		"throw",
		"typeof",
		"void",
		"this",
		"super",
		"import",
		"export",
		"null",
		"true",
		"false",
		"do",
		"while",
		"for",
		"if",
		"else",
		"with",
		"yield",
		"await",
		"async",
		"enum",
		"interface",
		"package",
		"private",
		"protected",
		"public",
		"static",
		"implements",
		"debugger",
		"arguments",
		"eval",
		"extends",
		"instanceof",
	})
}

// Reserved Rust keywords (including strict and reserved-for-future keywords).
func xarKwRust() map[any]any {
	return xarListToSet([]any{
		"fn",
		"let",
		"mut",
		"match",
		"if",
		"else",
		"loop",
		"while",
		"for",
		"in",
		"return",
		"struct",
		"enum",
		"impl",
		"trait",
		"pub",
		"use",
		"mod",
		"type",
		"const",
		"static",
		"ref",
		"move",
		"self",
		"Self",
		"super",
		"crate",
		"where",
		"as",
		"break",
		"continue",
		"true",
		"false",
		"async",
		"await",
		"dyn",
		"box",
		"extern",
		"unsafe",
		"abstract",
		"become",
		"do",
		"final",
		"macro",
		"override",
		"priv",
		"try",
		"typeof",
		"unsized",
		"virtual",
		"yield",
	})
}

// Return the reserved-keyword map for the selected target language.
func xarKwMap(lang string) map[any]any {
	if alEqual(lang, "py") {
		return xarKwPy()
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return xarKwJs()
	} else {
		return xarKwRust()
	}
}

// Test whether an ASCII byte is alphanumeric or an underscore.
func xarIsAlnumOrUnder(cc any) any {
	return (((cc >= 97) && (cc <= 122)) ||
		((cc >= 65) && (cc <= 90)) ||
		((cc >= 48) && (cc <= 57)) ||
		(cc == 95))
}

// Uppercase an ASCII lowercase letter byte while leaving other bytes unchanged.
func xarCapCc(cc any) any {
	if ((cc >= 97) && (cc <= 122)) {
		return bytesByte(alWrap((cc - 32)))
	} else {
		return bytesByte(cc)
	}
}

// Return true for targets that use camelCase identifier sanitization (JS and TS).
func xarIsCamel(lang any) any {
	return xarStrEq2(lang, "js", "ts")
}

// Map Lisp punctuation (`?`, `!`, `+`, `*`, `/`, `<`, `>`, `=`, `.`, `:`) to valid snake_case or
// camelCase identifier tokens.
func xarSanSpecial(cc any, camel any, hasOut any) any {
	__xar_case_k := cc
	switch __xar_case_k {
	case 63:
		if alTruthy(camel) {
			return "P"
		} else {
			return "_p"
		}
	case 33:
		if alTruthy(camel) {
			return "Bang"
		} else {
			return "_bang"
		}
	case 43:
		if alTruthy(camel) {
			return "Plus"
		} else {
			return "_plus_"
		}
	case 42:
		if alTruthy(camel) {
			return "Star"
		} else {
			return "_star_"
		}
	case 47:
		if alTruthy(camel) {
			return "Div"
		} else {
			return "_div_"
		}
	case 60:
		if alTruthy(camel) {
			return "Lt"
		} else {
			return "_lt_"
		}
	case 62:
		if alTruthy(camel) {
			return "Gt"
		} else {
			return "_gt_"
		}
	case 61:
		if alTruthy(camel) {
			return "Eq"
		} else {
			return "_eq_"
		}
	case 46:
		if alTruthy(camel) {
			return "Dot"
		} else {
			return "_dot_"
		}
	case 58:
		return "_"
	default:
		if alTruthy(hasOut) {
			return "_"
		} else {
			return "_"
		}
	}
}

// Tail-recursively sanitize an Alien symbol into a valid snake_case or camelCase identifier, turning
// `->` into `to`/`_to_`.
func xarSanLoop(s any, i any, n any, seg any, camel any, capNext any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (seg == 0)) {
			return s
		} else {
			return bytesConcat(reverse(func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()))
		}
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			tok := func() any { if alTruthy(camel) { return func() any { if (acc2 == nil) { return "to" }; return "To" }() }; return "_to_" }()
			return xarSanLoop(s, alWrap((i + 2)), n, alWrap((i + 2)), camel, camel, alCons(tok, acc2))
		} else if (cc == 45) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			if alTruthy(camel) {
				return xarSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), camel, (!(acc2 == nil)), func() any { if (acc2 == nil) { return alCons("_", acc2) }; return acc2 }())
			} else {
				return xarSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), camel, nil, alCons("_", acc2))
			}
		} else if alTruthy(xarIsAlnumOrUnder(cc)) {
			if (alTruthy(capNext) && (cc >= 97) && (cc <= 122)) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), camel, nil, alCons(xarCapCc(cc), acc2))
			} else {
				return xarSanLoop(s, alWrap((i + 1)), n, seg, camel, nil, acc)
			}
		} else {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			tok := xarSanSpecial(cc, camel, (!(acc2 == nil)))
			return xarSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), camel, nil, alCons(tok, acc2))
		}
	}
}

// Ensure a sanitized identifier is non-empty, does not start with a digit, and does not collide with
// a target keyword.
func xarFixIdentHead(s any, kw any) any {
	s1 := func() any { if (alLen(s) == 0) { return "_" }; return s }()
	c0 := alAt(s1, 0)
	s2 := func() any { if ((c0 >= 48) && (c0 <= 57)) { return alCat("_", s1) }; return s1 }()
	if alHas(kw, s2) {
		return alCat(s2, "_")
	} else {
		return s2
	}
}

// Find the byte index of the last `/` in a symbol name, or -1 if none exists.
func xarLastSlashLoop(s any, i any, n any, last any) any {
	if (i >= n) {
		return last
	} else {
		return xarLastSlashLoop(s, alWrap((i + 1)), n, func() any { if (alAt(s, i) == 47) { return i }; return last }())
	}
}

// Split a dotted module path (e.g. `a.b.c`) into its component segment strings.
func xarSplitDotLoop(s string, i int64, n int64, start int64, acc XarStrList) XarStrList {
	if (i >= n) {
		return reverse(alCons(alSub(s, start, n), acc))
	} else if (alAt(s, i) == 46) {
		return xarSplitDotLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(alSub(s, start, i), acc))
	} else {
		return xarSplitDotLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Sanitize each segment of a dotted module path into a target-valid identifier.
func xarFmtModSegs(segs XarStrList, lang string, kw map[any]any, acc XarStrList) XarStrList {
	if (acc == nil) {
		return xarMapList(segs, func(seg any) any {
			return xarSanitizeIdent(seg, lang, kw)
		})
	} else {
		return xarAppendFast(reverse(acc), xarMapList(segs, func(seg any) any {
			return xarSanitizeIdent(seg, lang, kw)
		}))
	}
}

// Render a dotted Alien module path using `::` in Rust and `.` in Python/JS/TS.
func xarFmtModPath(modraw string, lang string, kw map[any]any) string {
	sep := func() any { if alEqual(lang, "rust") { return "::" }; return "." }()
	segs := xarSplitDotLoop(modraw, 0, alLen(modraw), 0, nil)
	fsegs := xarFmtModSegs(segs, lang, kw, nil)
	return stringJoin(fsegs, sep)
}

// Infer the target language (`rust`, `py`, or `ts`) from sentinel keys present in a keyword map.
func xarKwLangFromMap(kw any) any {
	if alHas(kw, "mut") {
		return "rust"
	} else if alHas(kw, "elif") {
		return "py"
	} else {
		return "ts"
	}
}

// Sanitize a raw symbol using the precomputed injective mangling override (`mg:`) when available,
// preserving `_`.
func xarSanitizeIdent(raw any, lang any, kw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else {
		sc := alGet(kw, alSym("scache"))
		hit := func() any { if (sc == nil) { return nil }; return alGet(sc, raw) }()
		if (!(hit == nil)) {
			return hit
		} else {
			mg := alGet(kw, alCat("mg: ", raw))
			if (!(mg == nil)) {
				return mg
			} else {
				return xarSanitizeIdentBase(raw, lang, kw)
			}
		}
	}
}

// `p/m` is a module-qualified reference only when p names a module or import alias declared by the program
// (the keyword map built by xar-build-mangle carries "qm: <lowercase name>"). Any other name containing `/`
// (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized like every other special char,
// never turned into `a.b` / `a::b`. Without a mangling table (plain keyword map) the legacy rule applies.
func xarQualPrefixOk(pfx any, kw any) any {
	return ((!(alHas(kw, "qm-on"))) || alHas(kw, alCat("qm: ", stringDowncase(pfx))))
}

// Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
// Lisp names.
func xarSanitizeIdentBase(raw any, lang any, kw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else {
		n := alLen(raw)
		sl := func() any {
			if (alEqual(raw, "/") ||
				alEqual(raw, "fx/") ||
				alEqual(raw, "f64/") ||
				(bytesFindByte(raw, 0, 47) < 0)) {
				return -1
			} else {
				return xarLastSlashLoop(raw, 0, n, -1)
			}
		}()
		if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(alSub(raw, 0, sl), kw))) {
			pfx := alSub(raw, 0, sl)
			mem := alSub(raw, alWrap((sl + 1)), n)
			sep := func() any { if alEqual(lang, "rust") { return "::" }; return "." }()
			return alCat(xarFmtModPath(pfx, lang, kw), sep, xarSanitizeIdent(mem, lang, kw))
		} else {
			camel := xarIsCamel(lang)
			base := xarSanLoop(raw, 0, n, 0, camel, nil, nil)
			return xarFixIdentHead(base, kw)
		}
	}
}

// Tail-recursively convert an Alien type or variant name into PascalCase, expanding `->` to `To`.
func xarPascalLoop(s any, i any, n any, capNext any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			return xarPascalLoop(s, alWrap((i + 2)), n, true, alCons("To", acc))
		} else if ((cc == 45) || (cc == 95)) {
			return xarPascalLoop(s, alWrap((i + 1)), n, true, acc)
		} else if alTruthy(xarIsAlnumOrUnder(cc)) {
			ch := func() any { if alTruthy(capNext) { return xarCapCc(cc) }; return bytesByte(cc) }()
			return xarPascalLoop(s, alWrap((i + 1)), n, nil, alCons(ch, acc))
		} else {
			tok := xarSanSpecial(cc, true, (!(acc == nil)))
			return xarPascalLoop(s, alWrap((i + 1)), n, true, alCons(tok, acc))
		}
	}
}

// Sanitize a raw type or variant name into a keyword-safe PascalCase identifier.
func xarPascalIdent(raw any, kw any) any {
	base := xarPascalLoop(raw, 0, alLen(raw), true, nil)
	return xarFixIdentHead(base, kw)
}

// Sanitize dotted module segments and join them with `_` for flattened single-file Py/JS prefixes.
func xarModFlatSegsLoop(segs XarStrList, lang string, kw map[any]any, acc XarStrList) string {
	if (segs == nil) {
		return stringJoin(reverse(acc), "_")
	} else {
		return xarModFlatSegsLoop(alTail(segs), lang, kw, alCons(xarSanitizeIdent(alHead(segs), lang, kw), acc))
	}
}

// Convert dotted module segments into concatenated PascalCase tokens for flattened Py/JS type
// prefixes.
func xarModPascalSegsLoop(segs XarStrList, kw map[any]any, acc XarStrList) string {
	if (segs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		p := xarPascalLoop(alHead(segs), 0, alLen(alHead(segs)), true, nil)
		return xarModPascalSegsLoop(alTail(segs), kw, alCons(xarFixIdentHead(p, kw), acc))
	}
}

// Build the flattened `mod_sub` value prefix used when lowering inline modules into top-level Py/JS
// code.
func xarModFlatPfx(mlow string, lang string, kw map[any]any) string {
	segs := xarSplitDotLoop(mlow, 0, alLen(mlow), 0, nil)
	return xarModFlatSegsLoop(segs, lang, kw, nil)
}

// Build the flattened PascalCase type prefix used when lowering inline module types into Py/JS.
func xarModPascalPfx(mlow string, kw map[any]any) string {
	segs := xarSplitDotLoop(mlow, 0, alLen(mlow), 0, nil)
	return xarModPascalSegsLoop(segs, kw, nil)
}

// Check whether a lowercased module name was declared inline in the current file's symbol table.
func xarInlineModP(mlow any, stbl any) any {
	return ((!(stbl == nil)) && (!(mlow == nil)) && alHas(stbl, alCat("__inline_mod_", mlow)))
}

// Check whether an inline module defines a given value/function/accessor symbol.
func xarModHasDefP(mlow any, syml any, stbl any) any {
	return alAnd(
		(!(stbl == nil)),
		func() any {
			return alAnd(
				(!(mlow == nil)),
				func() any {
					return func() any {
						md := alGet(stbl, alCat("__mod_defs_", mlow))
						return ((!(md == nil)) && alHas(md, syml))
					}()
				},
			)
		},
	)
}

// Check whether an inline module declares a given struct or algebraic data type.
func xarModHasTypeP(mlow any, syml any, stbl any) any {
	return ((!(stbl == nil)) &&
		(!(mlow == nil)) &&
		(alHas(stbl, alCat("__type_", mlow, "/", syml)) ||
			alHas(stbl, alCat("__adt_", mlow, "/", syml)) ||
			alHas(stbl, alCat(mlow, "/", syml))))
}

// Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
// bare member name.
func xarResolveModSym(raw any, isType any, env any, stbl any) (any, any) {
	if (stbl == nil) {
		return nil, nil
	} else {
		n := alLen(raw)
		sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(raw, 0, sl))
			mem := alSub(raw, alWrap((sl + 1)), n)
			al := xarEnvAliases(env)
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			if alTruthy(xarInlineModP(tm, stbl)) {
				return tm, mem
			} else {
				return nil, nil
			}
		} else {
			low := stringDowncase(raw)
			cm := xarEnvCurmod(env)
			hitCm := func() any { if alTruthy(isType) { return xarModHasTypeP(cm, low, stbl) }; return xarModHasDefP(cm, low, stbl) }()
			if alTruthy(hitCm) {
				return cm, raw
			} else {
				uq := xarEnvUnqual(env)
				tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
				if alTruthy(xarInlineModP(tm, stbl)) {
					return tm, raw
				} else {
					return nil, nil
				}
			}
		}
	}
}

// Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
// types in Py/JS and honoring module-local declaration casing in TS/Rust.
func xarLookupPascalIn(raw any, env any, stbl any, kw any, lang any) any {
	if alTruthy(xarStrEq2(lang, "py", "js")) {
		tmod, mem := xarResolveModSym(raw, true, env, stbl)
		if (!(tmod == nil)) {
			qlow := alCat(tmod, "/", stringDowncase(mem))
			hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", qlow)) }()
			mbase := func() any { if (hit == nil) { return xarPascalLoop(mem, 0, alLen(mem), true, nil) }; return hit }()
			return xarFixIdentHead(alCat(xarModPascalPfx(tmod, kw), "__", mbase), kw)
		} else {
			return xarLookupPascal(raw, stbl, kw)
		}
	} else {
		cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
		sl := xarLastSlashLoop(raw, 0, alLen(raw), -1)
		hitCm := func() any { if ((!(cm == nil)) && (sl < 0) && (!(stbl == nil))) { return alGet(stbl, alCat("__pascal_", cm, "/", stringDowncase(raw))) }; return nil }()
		if (!(hitCm == nil)) {
			return xarFixIdentHead(hitCm, kw)
		} else {
			return xarLookupPascal(raw, stbl, kw)
		}
	}
}

// Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
// `mod/Type` paths.
func xarLookupPascal(raw any, stbl any, kw any) any {
	n := alLen(raw)
	sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
	if ((sl > 0) && (alWrap((sl + 1)) < n)) {
		pfx := alSub(raw, 0, sl)
		mem := alSub(raw, alWrap((sl + 1)), n)
		lang := xarKwLangFromMap(kw)
		sep := func() any { if alEqual(lang, "rust") { return "::" }; return "." }()
		low := stringDowncase(raw)
		hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", low)) }()
		mbase := func() any { if (hit == nil) { return xarPascalLoop(mem, 0, alLen(mem), true, nil) }; return hit }()
		return alCat(xarFmtModPath(pfx, lang, kw), sep, xarFixIdentHead(mbase, kw))
	} else {
		low := stringDowncase(raw)
		hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", low)) }()
		base := func() any { if (hit == nil) { return xarPascalLoop(raw, 0, alLen(raw), true, nil) }; return hit }()
		return xarFixIdentHead(base, kw)
	}
}

// Scope env: (vec rmap used kw curmod aliases unqual)
// Create a fresh scope environment initialized with the target language's plain keyword map.
func xarEnvEmpty(lang any) any {
	return []any{map[any]any{}, map[any]any{}, xarKwMap(lang), nil, map[any]any{}, map[any]any{}}
}

// Create a fresh scope environment initialized with the program's injective-mangled keyword map from
// the symbol table.
func xarEnvEmptyS(lang any, stbl any) any {
	return []any{map[any]any{}, map[any]any{}, xarStblKw(stbl, lang), nil, map[any]any{}, map[any]any{}}
}

// Read the raw-symbol-to-rendered-identifier rename map from a scope environment vector.
func xarEnvRmap(env []any) any {
	return alAt(env, 0)
}

// Read the set of rendered identifiers already bound in the current lexical scope.
func xarEnvUsed(env []any) any {
	return alAt(env, 1)
}

// Read the keyword and injective-mangling table from a scope environment vector.
func xarEnvKw(env []any) any {
	return alAt(env, 2)
}

// Read the enclosing inline module name (or nil at top level) from a scope environment.
func xarEnvCurmod(env []any) any {
	return alVecGetOr(env, 3, nil)
}

// Read the import-alias map (`alias -> module`) from a scope environment.
func xarEnvAliases(env []any) any {
	return alVecGetOr(env, 4, nil)
}

// Read the unqualified-import map (`member -> module`) from a scope environment.
func xarEnvUnqual(env []any) any {
	return alVecGetOr(env, 5, nil)
}

// Return a copy of the scope environment updated with a new module context, import aliases, and
// unqualified imports.
func xarEnvWithMod(env []any, curmod any, aliases any, unqual any) []any {
	return []any{xarEnvRmap(env), xarEnvUsed(env), xarEnvKw(env), curmod, aliases, unqual}
}

// Return a copy of the scope environment with an updated set of used rendered names.
func xarEnvWithUsed(env []any, used any) []any {
	return []any{
		xarEnvRmap(env),
		used,
		xarEnvKw(env),
		xarEnvCurmod(env),
		xarEnvAliases(env),
		xarEnvUnqual(env),
	}
}

// Merge a list of rendered identifier names into a `used` set to prevent inner shadow collisions.
func xarMergeUsedLoop(ks XarStrList, dst XarStrSet) XarStrSet {
	if (ks == nil) {
		return dst
	} else {
		return xarMergeUsedLoop(alTail(ks), alPut(dst, alHead(ks), true))
	}
}

// Pick the lowest unused `base_N` suffix that collides with neither local bindings nor program-wide
// mangled names.
func xarEnvFreshLoop(base any, k any, used any, kw any) any {
	cand := alCat(base, "_", alStr(k))
	if (alHas(used, cand) || alHas(kw, alCat("out: ", cand))) {
		return xarEnvFreshLoop(base, alWrap((k + 1)), used, kw)
	} else {
		return cand
	}
}

// Allocate a lexical binder in the scope environment, deduplicating shadows and renaming away from
// renderer-internal names.
func xarEnvAlloc(rawSym any, env any, lang any, dedupAlways any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "_v" }()
	kw := xarEnvKw(env)
	base := xarSanitizeIdent(raw, lang, kw)
	rmap := xarEnvRmap(env)
	used := xarEnvUsed(env)
	needFresh := alOr(
		alAnd(
			alOr(xarIsCamel(lang), func() any { return dedupAlways }),
			func() any {
				return alHas(used, base)
			},
		),
		func() any {
			return alOr(
				alAnd(dedupAlways, func() any { return alHas(used, base) }),
				func() any {
					return alHas(kw, alCat("int: ", base))
				},
			)
		},
	)
	chosen := func() any { if alTruthy(needFresh) { return xarEnvFreshLoop(base, 2, used, kw) }; return base }()
	nrmap := alPut(rmap, raw, chosen)
	nused := alPut(used, chosen, true)
	return chosen, []any{nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)}
}

// Allocate a binder like `xar-env-alloc`, keeping wildcard `_` unrenamed unless deduplication is
// forced.
func xarEnvAllocWild(rawSym any, env any, lang any, dedupAlways any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "_" }()
	if (alEqual(raw, "_") && (!alTruthy(dedupAlways))) {
		return "_", env
	} else {
		return xarEnvAlloc(rawSym, env, lang, dedupAlways)
	}
}

// Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS),
// then base sanitization.
func xarEnvLookupIn(raw any, env any, stbl any, lang any) any {
	hit := alGet(xarEnvRmap(env), raw)
	if alTruthy(hit) {
		return hit
	} else if alTruthy(xarStrEq2(lang, "py", "js")) {
		tmod, mem := xarResolveModSym(raw, nil, env, stbl)
		if (!(tmod == nil)) {
			kw := xarEnvKw(env)
			return xarFixIdentHead(alCat(xarModFlatPfx(tmod, lang, kw), "__", xarSanitizeIdent(mem, lang, kw)), kw)
		} else {
			return xarSanitizeIdent(raw, lang, xarEnvKw(env))
		}
	} else {
		return xarSanitizeIdent(raw, lang, xarEnvKw(env))
	}
}

// Look up a symbol's rendered identifier in the current lexical environment without inline-module
// resolution.
func xarEnvLookup(sym any, env any, lang any) any {
	return xarEnvLookupIn(alStr(sym), env, nil, lang)
}

// Look up a raw symbol string's rendered identifier in the current lexical environment.
func xarEnvLookupStr(raw any, env any, lang any) any {
	return xarEnvLookupIn(raw, env, nil, lang)
}

// Depth-first worklist walk collecting every unique symbol in first-occurrence order for
// deterministic injective mangling.
func xarCollectSymsLoop(stk any, seen any, acc any) any {
	if (stk == nil) {
		return reverse(acc)
	} else {
		x := alHead(stk)
		rest := alTail(stk)
		if (x == nil) {
			return xarCollectSymsLoop(rest, seen, acc)
		} else if alEq(x, true) {
			return xarCollectSymsLoop(rest, seen, acc)
		} else if symbolp(x) {
			nm := alStr(x)
			if alHas(seen, nm) {
				return xarCollectSymsLoop(rest, seen, acc)
			} else {
				return xarCollectSymsLoop(rest, alPut(seen, nm, true), alCons(nm, acc))
			}
		} else if pairp(x) {
			return xarCollectSymsLoop(alCons(alHead(x), alCons(alTail(x), rest)), seen, acc)
		} else if vecp(x) {
			return xarCollectSymsLoop(xarAppendFast(xarVecToList(x), rest), seen, acc)
		} else {
			return xarCollectSymsLoop(rest, seen, acc)
		}
	}
}

// Precompute the set of all base-sanitized identifiers so fresh `_N` suffixes never collide with
// another symbol's base.
func xarMangleBases(names XarStrList, lang string, kw map[any]any, acc XarStrSet) XarStrSet {
	if (names == nil) {
		return acc
	} else {
		return xarMangleBases(alTail(names), lang, kw, alPut(acc, xarSanitizeIdentBase(alHead(names), lang, kw), true))
	}
}

// Find the lowest `base_N` candidate unused by both already-assigned names and every symbol's base
// form.
func xarMangleFresh(base string, k int64, taken map[any]any, bases XarStrSet) string {
	cand := alCat(base, "_", alStr(k))
	if (alHas(taken, cand) || alHas(bases, cand)) {
		return xarMangleFresh(base, alWrap((k + 1)), taken, bases)
	} else {
		return cand
	}
}

// Legacy first-occurrence injective mangling pass assigning `_2`/`_3` overrides for colliding
// sanitized names.
func xarMangleAssign(names XarStrList, lang string, kw map[any]any, bases XarStrSet, taken map[any]any, ov XarStrMap) (any, any) {
	if (names == nil) {
		return taken, ov
	} else {
		raw := alHead(names)
		b := xarSanitizeIdentBase(raw, lang, kw)
		if (alEqual(raw, "_") || (!(alHas(taken, b)))) {
			return xarMangleAssign(alTail(names), lang, kw, bases, alPut(taken, b, raw), ov)
		} else {
			cand := xarMangleFresh(b, 2, taken, bases)
			return xarMangleAssign(alTail(names), lang, kw, bases, alPut(taken, cand, raw), alPut(ov, alCat("mg: ", raw), cand))
		}
	}
}

// Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
// emitted helpers.
func xarMangleReserved(lang string) map[any]any {
	return xarListToSet(xarHelperNames())
}

// Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
// name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
// the builtin that legitimately owns the name (not defined by the program) keeps it.
func xarInternalNames() XarStrSet {
	return xarListToSet([]any{
		"sym",
		"cons",
		"head",
		"tail",
		"concat",
		"apply",
		"isStruct",
		"raise_err",
		"catch_return",
		"return_val",
		"string_to_symbol",
		"map_put",
		"map_del",
		"force",
		"par_let",
		"parLet",
		"print",
		"str",
		"int",
		"list",
		"sum",
		"max",
		"min",
		"abs",
		"len",
		"isinstance",
		"float",
		"bool",
		"range",
		"dict",
		"set",
		"tuple",
		"String",
		"Number",
		"BigInt",
		"Math",
		"Array",
		"Map",
		"Error",
		"Object",
		"TextEncoder",
		"TextDecoder",
		"Float32Array",
		"Float64Array",
		"Int32Array",
		"Uint8Array",
		"Infinity",
		"NaN",
		"undefined",
		"vec",
		"Vec",
		"Some",
		"None",
		"Ok",
		"Err",
		"Box",
		"Val",
		"Option",
		"Result",
		"String",
		"f64",
		"i64",
	})
}

// Record every final program-wide mangled identifier under `out: <name>` so local fresh-name
// allocation avoids them.
func xarMangleMarks(ks XarStrList, kw map[any]any) map[any]any {
	if (ks == nil) {
		return kw
	} else {
		return xarMangleMarks(alTail(ks), alPut(kw, alCat("out: ", alHead(ks)), true))
	}
}

// Names of top-level defs (raw), anywhere in the program including module bodies.
func xarUserDefsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarUserDefsLoop(rest, acc)
		} else if ((alEq(alHead(f), alSym("def")) ||
				alEq(alHead(f), alSym("defun")) ||
				alEq(alHead(f), alSym("def-")) ||
				alEq(alHead(f), alSym("defun-local"))) &&
			pairp(alTail(f)) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarUserDefsLoop(rest, alPut(acc, fraw, true))
		} else if (alEq(alHead(f), alSym("defmacro")) && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
			return xarUserDefsLoop(rest, alPut(acc, alStr(alHead(alTail(f))), true))
		} else if (alEq(alHead(f), alSym("module")) && pairp(alTail(f))) {
			return xarUserDefsLoop(xarAppendFast(alTail(alTail(f)), rest), acc)
		} else {
			return xarUserDefsLoop(rest, acc)
		}
	}
}

// Declared module names and import aliases (lowercase), for the `p/m` qualification rule.
func xarQualModsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (!(pairp(f) && symbolp(alHead(f)) && pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
			return xarQualModsLoop(rest, acc)
		} else if alEq(alHead(f), alSym("module")) {
			return xarQualModsLoop(xarAppendFast(alTail(alTail(f)), rest), alPut(acc, alCat("qm: ", stringDowncase(alStr(alHead(alTail(f))))), true))
		} else if alEq(alHead(f), alSym("import")) {
			hasAl, alias, _ho, _on := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
			a1 := alPut(acc, alCat("qm: ", stringDowncase(alStr(alHead(alTail(f))))), true)
			return xarQualModsLoop(rest, func() any { if (alTruthy(hasAl) && symbolp(alias)) { return alPut(a1, alCat("qm: ", stringDowncase(alStr(alias))), true) }; return a1 }())
		} else {
			return xarQualModsLoop(rest, acc)
		}
	}
}

// Insert a list of keys into a map under a shared string prefix (e.g. `int: ` for internal names).
func xarMangleMarksPfx(ks XarStrList, pfx string, kw map[any]any) map[any]any {
	if (ks == nil) {
		return kw
	} else {
		return xarMangleMarksPfx(alTail(ks), pfx, alPut(kw, alCat(pfx, alHead(ks)), true))
	}
}

// Precompute sanitized target-language base identifiers in one pass, returning both the occupied base set and raw-to-base map for collision avoidance.
func xarMangleBasesAndMap(names XarStrList, lang string, kw map[any]any, bases XarStrSet, bmap XarStrMap) (any, any) {
	if (names == nil) {
		return bases, bmap
	} else {
		raw := alHead(names)
		b := xarSanitizeIdentBase(raw, lang, kw)
		return xarMangleBasesAndMap(alTail(names), lang, kw, alPut(bases, b, true), alPut(bmap, raw, b))
	}
}

// Assign injective `mg:` renames across all program symbols while allowing non-redefined builtins to
// keep internal host names.
func xarMangleAssign2(names XarStrList, lang string, kw map[any]any, bases XarStrSet, bmap XarStrMap, taken map[any]any, ov XarStrMap, scache XarStrMap, udefs XarStrSet, inames XarStrSet) (any, any, any) {
	if (names == nil) {
		return taken, ov, scache
	} else {
		raw := alHead(names)
		b := alGet(bmap, raw)
		ownerOk := (alEqual(alGet(taken, b), alSym("internal")) && (alGet(udefs, raw) == nil))
		cacheable := (bytesFindByte(raw, 0, 47) < 0)
		if (alEqual(raw, "_") || (!(alHas(taken, b))) || alTruthy(ownerOk)) {
			return xarMangleAssign2(alTail(names), lang, kw, bases, bmap, alPut(taken, b, raw), ov, func() any { if alTruthy(cacheable) { return alPut(scache, raw, b) }; return scache }(), udefs, inames)
		} else {
			cand := xarMangleFresh(b, 2, taken, bases)
			return xarMangleAssign2(alTail(names), lang, kw, bases, bmap, alPut(taken, cand, raw), alPut(ov, alCat("mg: ", raw), cand), func() any { if alTruthy(cacheable) { return alPut(scache, raw, cand) }; return scache }(), udefs, inames)
		}
	}
}

// Tag renderer-internal and host-builtin names in the taken map so user defs colliding with them get
// renamed.
func xarMarkInternal(ks XarStrList, taken map[any]any) map[any]any {
	if (ks == nil) {
		return taken
	} else {
		return xarMarkInternal(alTail(ks), alPut(taken, alHead(ks), alSym("internal")))
	}
}

// Build the per-target keyword + injective-mangling table (`qm:`, `int:`, `mg:`, `out:`) for an
// entire parsed program.
func xarBuildMangle(forms any, lang string) map[any]any {
	kw00 := alPut(xarKwMap(lang), "qm-on", true)
	kw0 := xarMergeMap(kw00, xarQualModsLoop(forms, map[any]any{}))
	names := xarCollectSymsLoop([]any{forms}, map[any]any{}, nil)
	udefs := xarUserDefsLoop(forms, map[any]any{})
	inames := xarInternalNames()
	taken0 := xarMarkInternal(mapKeys(inames), xarMangleReserved(lang))
	kw1 := xarMangleMarksPfx(mapKeys(inames), "int: ", kw0)
	bases, bmap := xarMangleBasesAndMap(names, lang, kw0, map[any]any{}, map[any]any{})
	taken, ov, scache := xarMangleAssign2(names, lang, kw0, bases, bmap, taken0, map[any]any{}, map[any]any{}, udefs, inames)
	return alPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov)), alSym("scache"), scache)
}

// Return a map containing all entries of the base map overlaid with entries from an extra map.
func xarMergeMap[K any, V any](m map[K]V, extra map[K]V) map[K]V {
	return xarMergeKeys(m, extra, mapKeys(extra))
}

// Tail-recursively copy a key list from an overlay map into a target map.
func xarMergeKeys[K any, V any](m map[K]V, extra map[K]V, ks []K) map[K]V {
	if (ks == nil) {
		return m
	} else {
		return xarMergeKeys(alPut(m, alHead(ks), alGet(extra, alHead(ks))), extra, alTail(ks))
	}
}

// Keyword map for LANG that carries the program's mangling table (falls back to plain).
func xarStblKw(stbl any, lang string) map[any]any {
	k := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__kw_", lang)) }()
	if (k == nil) {
		return xarKwMap(lang)
	} else {
		return k
	}
}

// Type / variant names go through PascalCase, which is not injective either
// (`foo-bar` and `foo_bar` -> FooBar).  Disambiguate with a numeric suffix.
// Check whether a symbol-table key is a recorded PascalCase type or variant entry (`__pascal_*`).
func xarPascalKeyP(k string) bool {
	return ((alLen(k) > 9) && alEqual(alSub(k, 0, 9), "__pascal_"))
}

// Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key.
func xarPascalUlow(k string) string {
	low := alSub(k, 9, alLen(k))
	sl := xarLastSlashLoop(low, 0, alLen(low), -1)
	if ((sl >= 0) && (alWrap((sl + 1)) < alLen(low))) {
		return alSub(low, alWrap((sl + 1)), alLen(low))
	} else {
		return low
	}
}

// Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
// collisions.
func xarPascalCollect(ks XarStrList, stbl map[any]any, bases map[any]any, order XarStrList) (any, any) {
	if (ks == nil) {
		return bases, reverse(order)
	} else {
		k := alHead(ks)
		if (alTruthy(xarPascalKeyP(k)) && (!(alHas(bases, alCat("low: ", xarPascalUlow(k)))))) {
			return xarPascalCollect(alTail(ks), stbl, alPut(alPut(bases, alCat("low: ", xarPascalUlow(k)), alGet(stbl, k)), alCat("all: ", alGet(stbl, k)), true), alCons(xarPascalUlow(k), order))
		} else {
			return xarPascalCollect(alTail(ks), stbl, bases, order)
		}
	}
}

// Pick the first unused numeric suffix (`Name2`, `Name3`, ...) that avoids both assigned and base
// PascalCase names.
func xarPascalFresh(b string, k int64, taken XarStrSet, all map[any]any) string {
	cand := alCat(b, alStr(k))
	if (alHas(taken, cand) || alHas(all, alCat("all: ", cand))) {
		return xarPascalFresh(b, alWrap((k + 1)), taken, all)
	} else {
		return cand
	}
}

// Assign disambiguated PascalCase names for any distinct Alien types/variants that collapse to the
// same PascalCase spelling.
func xarPascalAssign(lows XarStrList, bases map[any]any, taken XarStrSet, final XarStrMap) XarStrMap {
	if (lows == nil) {
		return final
	} else {
		low := alHead(lows)
		b := alGet(bases, alCat("low: ", low))
		if alHas(taken, b) {
			cand := xarPascalFresh(b, 2, taken, bases)
			return xarPascalAssign(alTail(lows), bases, alPut(taken, cand, true), alPut(final, low, cand))
		} else {
			return xarPascalAssign(alTail(lows), bases, alPut(taken, b, true), final)
		}
	}
}

// Rewrite colliding `__pascal_*` entries in the symbol table with their disambiguated names.
func xarPascalApply(ks XarStrList, stbl map[any]any, final XarStrMap) map[any]any {
	if (ks == nil) {
		return stbl
	} else {
		k := alHead(ks)
		hit := func() any { if alTruthy(xarPascalKeyP(k)) { return alGet(final, xarPascalUlow(k)) }; return nil }()
		return xarPascalApply(alTail(ks), func() any { if (hit == nil) { return stbl }; return alPut(stbl, k, hit) }(), final)
	}
}

// Make PascalCase type and variant rendering injective across the whole file so distinct types never
// share a class/enum name.
func xarFixPascalCollisions(stbl any) any {
	ks := mapKeys(stbl)
	bases, lows := xarPascalCollect(ks, stbl, map[any]any{}, nil)
	final := xarPascalAssign(lows, bases, map[any]any{}, map[any]any{})
	return xarPascalApply(ks, stbl, final)
}

// Strip a leading `!` uniqueness sigil from a type-name string, returning `(values had-bang
// base-name)`.
func xarStripBang(s any) (any, any) {
	if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
		return true, alSub(s, 1, alLen(s))
	} else {
		return nil, s
	}
}

// Return true when a type symbol or parameterized unique container carries Alien's leading `!` linear/unique ownership sigil.
func xarTyIsUniqueP(ty any) any {
	if symbolp(ty) {
		s := alStr(ty)
		return ((alLen(s) > 1) && (alAt(s, 0) == 33))
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		return alAnd(isb, func() any { return xarStrEq2(hn, "vec", "map") })
	} else {
		return nil
	}
}

// Strip a leading `!` from a unique type symbol or parameterized unique container to recover its underlying base type.
func xarTyUniqueBase(ty any) any {
	if (!alTruthy(xarTyIsUniqueP(ty))) {
		return ty
	} else if symbolp(ty) {
		s := alStr(ty)
		return alSym(alSub(s, 1, alLen(s)))
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		s := alStr(alHead(ty))
		return alCons(alSym(alSub(s, 1, alLen(s))), alTail(ty))
	} else {
		return ty
	}
}

// Extract lowercased generic type parameter names from a parameterized type header.
func xarTparamStrs(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarTparamStrs(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	} else {
		return reverse(acc)
	}
}

// Split a `struct`/`data`/`type` header (plain symbol or `(Name T1 T2)`) into `(values sym raw-name
// tparams)`.
func xarSplitTypeHdr(hdr any) (any, any, any) {
	if (pairp(hdr) && symbolp(alHead(hdr))) {
		return alHead(hdr), alStr(alHead(hdr)), xarTparamStrs(alTail(hdr), nil)
	} else {
		return hdr, func() any { if symbolp(hdr) { return alStr(hdr) }; return "" }(), nil
	}
}

// Return true when every element of a proper list is a symbol (validating generic type parameter lists).
func xarAllSymsP(xs any) bool {
	return alAnd(
		xarProperListP(xs),
		func() any {
			return xarAllP(xs, func(x any) any {
				return symbolp(x)
			})
		},
	)
}

// Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)` symbol list.
func xarFnHdrP(hdr any) any {
	return alOr(
		symbolp(hdr),
		func() any {
			return alAnd(
				pairp(hdr),
				func() any {
					return alAnd(
						xarProperListP(hdr),
						func() any {
							return alAnd(
								symbolp(alHead(hdr)),
								func() any {
									return alAnd(
										(!(alHead(hdr) == nil)),
										func() any {
											return alAnd((!(alEq(alHead(hdr), true))), func() any { return xarAllSymsP(alTail(hdr)) })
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

// Split a function header (symbol or `(name tp1 ...)`) into `(values fn-sym raw-name tparams)`.
func xarSplitFnHdr(hdr any) (any, any, any) {
	if (pairp(hdr) && symbolp(alHead(hdr))) {
		return alHead(hdr), alStr(alHead(hdr)), xarTparamStrs(alTail(hdr), nil)
	} else {
		return hdr, func() any { if symbolp(hdr) { return alStr(hdr) }; return "" }(), nil
	}
}

// Attach the active generic type-parameter set to an immutable symbol table copy for scoped type rendering.
func xarStblWithTpset(stbl any, tpset any) any {
	if (tpset == nil) {
		return stbl
	} else {
		return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__cur_tpset", tpset)
	}
}

// Resolve the active generic type-parameter set from an explicit argument or the symbol table's scoped slot.
func xarEffTpset(tpset any, stbl any) any {
	if (!(tpset == nil)) {
		return tpset
	} else if (stbl == nil) {
		return nil
	} else {
		return alGet(stbl, "__cur_tpset")
	}
}

// Mark a symbol-table copy so Rust `(fn ...)` types inside aliases, structs, ADTs, containers, or nested fn types emit `Box<dyn Fn(...) -> R>`.
func xarStblRustDyn(stbl any, lang any) any {
	if alEqual(lang, "rust") {
		return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__rust_dyn_fn", true)
	} else {
		return stbl
	}
}

// Find the first unused numeric suffix (`Base2`, `Base3`, ...) for disambiguating colliding generic type parameters.
func xarTparamFresh(base string, k int64, taken XarStrSet) string {
	cand := alCat(base, alStr(k))
	if alHas(taken, cand) {
		return xarTparamFresh(base, alWrap((k + 1)), taken)
	} else {
		return cand
	}
}

// Disambiguate generic type parameters per declaration into distinct PascalCase identifiers and a `raw-low -> rendered` lookup map.
func xarDisambigTparamsLoop(tps any, kw any, isGo any, taken any, accVs any, tpmap any) (any, any) {
	if (tps == nil) {
		return reverse(accVs), tpmap
	} else {
		tp := alHead(tps)
		base := func() any { if alTruthy(isGo) { return xarGoPascalIdent(tp, kw) }; return xarPascalIdent(tp, kw) }()
		chosen := func() any { if alHas(taken, base) { return xarTparamFresh(base, 2, taken) }; return base }()
		ntaken := alPut(taken, chosen, true)
		ntpmap := func() any { if alHas(tpmap, tp) { return tpmap }; return alPut(tpmap, tp, chosen) }()
		return xarDisambigTparamsLoop(alTail(tps), kw, isGo, ntaken, alCons(chosen, accVs), ntpmap)
	}
}

// Convert a declaration's generic type parameters into collision-free target identifiers and a scoped lookup map.
func xarDisambigTparams(tps any, kw any, isGo any) (any, any) {
	if (tps == nil) {
		return nil, nil
	} else {
		return xarDisambigTparamsLoop(tps, kw, isGo, map[any]any{}, nil, map[any]any{})
	}
}

// Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
// sigil).
func xarKnownPrimTypeP(nm0 any) any {
	_ub, nm := xarStripBang(nm0)
	return (alEqual(nm, "i64") ||
		alEqual(nm, "int") ||
		alEqual(nm, "fixnum") ||
		alEqual(nm, "f64") ||
		alEqual(nm, "float") ||
		alEqual(nm, "bool") ||
		alEqual(nm, "boolean") ||
		alEqual(nm, "str") ||
		alEqual(nm, "string") ||
		alEqual(nm, "sym") ||
		alEqual(nm, "symbol") ||
		alEqual(nm, "slice") ||
		alEqual(nm, "f64-vec") ||
		alEqual(nm, "i64-vec") ||
		alEqual(nm, "f32-vec") ||
		alEqual(nm, "i32-vec") ||
		alEqual(nm, "u8-vec") ||
		alEqual(nm, "vec") ||
		alEqual(nm, "vector") ||
		alEqual(nm, "pvec") ||
		alEqual(nm, "map") ||
		alEqual(nm, "pid") ||
		alEqual(nm, "any") ||
		alEqual(nm, "val") ||
		alEqual(nm, "list") ||
		alEqual(nm, "pair") ||
		alEqual(nm, "fn") ||
		alEqual(nm, "function") ||
		alEqual(nm, "values") ||
		alEqual(nm, "struct"))
}

// Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file.
func xarAllTparamsHasP(nm any, stbl any) any {
	return alAnd(
		(!(stbl == nil)),
		func() any {
			return func() any {
				atp := alGet(stbl, "__all_tparams")
				return ((!(atp == nil)) && alHas(atp, nm))
			}()
		},
	)
}

// Look up the declared type-parameter list for a generic type across qualified, module-local,
// imported, and top-level scopes.
func xarResolveTypeTparams(hn any, stbl any, modCtx any) any {
	if (stbl == nil) {
		return nil
	} else {
		sl := xarLastSlashLoop(hn, 0, alLen(hn), -1)
		if ((sl > 0) && (alWrap((sl + 1)) < alLen(hn))) {
			pfx := alSub(hn, 0, sl)
			mem := alSub(hn, alWrap((sl + 1)), alLen(hn))
			al := func() any { if (modCtx == nil) { return nil }; return alGet(modCtx, alCat("__al_", pfx)) }()
			tm := func() any { if (al == nil) { return pfx }; return al }()
			return alGet(stbl, alCat("__type_tparams_", tm, "/", mem))
		} else {
			hitCm := func() any {
				if (modCtx == nil) {
					return nil
				} else {
					cm := alGet(modCtx, "__curmod")
					if (cm == nil) {
						return nil
					} else {
						return alGet(stbl, alCat("__type_tparams_", cm, "/", hn))
					}
				}
			}()
			if (!(hitCm == nil)) {
				return hitCm
			} else {
				uq := func() any { if (modCtx == nil) { return nil }; return alGet(modCtx, alCat("__uq_", hn)) }()
				hitUq := func() any { if (uq == nil) { return nil }; return alGet(stbl, alCat("__type_tparams_", uq, "/", hn)) }()
				if (!(hitUq == nil)) {
					return hitUq
				} else {
					return alGet(stbl, alCat("__type_tparams_", hn))
				}
			}
		}
	}
}

// Check whether a type name resolves to a known non-generic (0-arity) struct or ADT in the current
// module context.
func xarHasZeroTypeInCtxP(nm any, stbl any, modCtx any) any {
	if (stbl == nil) {
		return nil
	} else {
		sl := xarLastSlashLoop(nm, 0, alLen(nm), -1)
		if ((sl > 0) && (alWrap((sl + 1)) < alLen(nm))) {
			pfx := alSub(nm, 0, sl)
			mem := alSub(nm, alWrap((sl + 1)), alLen(nm))
			al := func() any { if (modCtx == nil) { return nil }; return alGet(modCtx, alCat("__al_", pfx)) }()
			tm := func() any { if (al == nil) { return pfx }; return al }()
			return (alHas(stbl, alCat("__type_", tm, "/", mem)) &&
				(alGet(stbl, alCat("__type_tparams_", tm, "/", mem)) == nil))
		} else {
			hitCm := func() any {
				if (modCtx == nil) {
					return nil
				} else {
					cm := alGet(modCtx, "__curmod")
					return ((!(cm == nil)) &&
						alHas(stbl, alCat("__type_", cm, "/", nm)) &&
						(alGet(stbl, alCat("__type_tparams_", cm, "/", nm)) == nil))
				}
			}()
			if alTruthy(hitCm) {
				return true
			} else {
				uq := func() any { if (modCtx == nil) { return nil }; return alGet(modCtx, alCat("__uq_", nm)) }()
				if ((!(uq == nil)) &&
					alHas(stbl, alCat("__type_", uq, "/", nm)) &&
					(alGet(stbl, alCat("__type_tparams_", uq, "/", nm)) == nil)) {
					return true
				} else {
					return ((alHas(stbl, nm) || alHas(stbl, alCat("__type_", nm))) &&
						(alGet(stbl, alCat("__type_tparams_", nm)) == nil))
				}
			}
		}
	}
}

// Return true when every element of a list is a valid Alien type expression in the current module
// context.
func xarIsTypeExprListCtxP(xs any, stbl any, tpset any, modCtx any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xarIsTypeExprCtxP(alHead(xs), stbl, tpset, modCtx))) {
		return xarIsTypeExprListCtxP(alTail(xs), stbl, tpset, modCtx)
	} else {
		return nil
	}
}

// Validate whether an S-expression is a well-formed Alien type annotation (primitive, generic param,
// compound, or user type).
func xarIsTypeExprCtxP(ty any, stbl any, tpset any, modCtx any) any {
	if symbolp(ty) {
		isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		if alTruthy(isb) {
			return alOr(
				xarKnownPrimTypeP(nm),
				func() any {
					return alOr(((!(tpset == nil)) && alHas(tpset, nm)), func() any { return xarAllTparamsHasP(nm, stbl) })
				},
			)
		} else {
			return alOr(
				xarKnownPrimTypeP(nm),
				func() any {
					return alOr(
						((!(tpset == nil)) && alHas(tpset, nm)),
						func() any {
							return alOr(xarAllTparamsHasP(nm, stbl), func() any { return xarHasZeroTypeInCtxP(nm, stbl, modCtx) })
						},
					)
				},
			)
		}
	} else if (pairp(ty) &&
		alTruthy(xarProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		(!(alEq(alHead(ty), true)))) {
		isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		n := xarProperListLen(args)
		if (alTruthy(isb) && alEqual(hn, "vec")) {
			return alAnd((n == 1), func() any { return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx) })
		} else if (alTruthy(isb) && alEqual(hn, "map")) {
			return alAnd((n == 2), func() any { return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) })
		} else if alTruthy(isb) {
			return nil
		} else if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			return alAnd((n == 1), func() any { return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx) })
		} else if alTruthy(xarStrEq2(hn, "map", "pair")) {
			return alAnd((n == 2), func() any { return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) })
		} else if alEqual(hn, "values") {
			return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx)
		} else if alEqual(hn, "struct") {
			return alAnd((n == 1), func() any { return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx) })
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			return alAnd(
				(n == 2),
				func() any {
					return alAnd(
						xarProperListP(alHead(args)),
						func() any {
							return alAnd(
								xarIsTypeExprListCtxP(alHead(args), stbl, tpset, modCtx),
								func() any {
									return xarIsTypeExprCtxP(alHead(alTail(args)), stbl, tpset, modCtx)
								},
							)
						},
					)
				},
			)
		} else {
			tps := xarResolveTypeTparams(stringDowncase(alStr(alHead(ty))), stbl, modCtx)
			return alAnd(
				(!(tps == nil)),
				func() any {
					return alAnd(
						(n == xarProperListLen(tps)),
						func() any {
							return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx)
						},
					)
				},
			)
		}
	} else {
		return nil
	}
}

// Convenience wrapper validating a type expression with local type parameters and no module context.
func xarIsTypeExprInP(ty any, stbl any, tpset any) any {
	return xarIsTypeExprCtxP(ty, stbl, tpset, nil)
}

// Convenience wrapper validating a type expression against the top-level symbol table.
func xarIsTypeExprP(ty any, stbl any) any {
	return xarIsTypeExprCtxP(ty, stbl, nil, nil)
}

// Destructure a parameter or field item into `(values sym has-ty ty has-pred pred)` supporting `(x
// T)` and `(x T pred)` refinements.
func xarSplitTypedParam(item any) any {
	if (pairp(item) && symbolp(alHead(item)) && pairp(alTail(item))) {
		if (alTail(alTail(item)) == nil) {
			return alValues(alHead(item), true, alHead(alTail(item)), nil, nil)
		} else if (alTail(alTail(alTail(item))) == nil) {
			return alValues(alHead(item), true, alHead(alTail(item)), true, alHead(alTail(alTail(item))))
		} else {
			return alValues(alSym("_"), nil, nil, nil, nil)
		}
	} else if symbolp(item) {
		return alValues(item, nil, nil, nil, nil)
	} else {
		return alValues(alSym("_"), nil, nil, nil, nil)
	}
}

// Destructure a possibly typed field/parameter `(name Type)` into `(values sym has-ty ty)`.
func xarSplitTypedItem(item any) (any, any, any) {
	sym, hasTy, ty, _hp, _p := xarSplitTypedParam(item)
	return sym, hasTy, ty
}

// Split a `let` binder into `(values lhs has-ty ty)` when written with a gradual type annotation `(x
// Type)`.
func xarSplitLetLhs(lhs any) (any, any, any) {
	if (pairp(lhs) && symbolp(alHead(lhs)) && pairp(alTail(lhs)) && (alTail(alTail(lhs)) == nil)) {
		return alHead(lhs), true, alHead(alTail(lhs))
	} else {
		return lhs, nil, nil
	}
}

// Render a list of Alien type expressions into target-language type strings in order.
func xarRenderTypeListIn(tys any, lang any, kw any, env any, stbl any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xarRenderTypeListIn(alTail(tys), lang, kw, env, stbl, alCons(xarRenderTypeIn(alHead(tys), lang, kw, env, stbl), acc))
	}
}

// Render a list of Alien type expressions without a lexical/module scope environment.
func xarRenderTypeList(tys any, lang any, kw any, stbl any, acc any) any {
	return xarRenderTypeListIn(tys, lang, kw, nil, stbl, acc)
}

// Synthesize positional TypeScript function-type parameter lists (`a0: T0, a1: T1`).
func xarTsFnArgsLoop(tys any, idx any, acc any) any {
	if (tys == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarTsFnArgsLoop(alTail(tys), alWrap((idx + 1)), alCons(alCat("a", alStr(idx), ": ", alHead(tys)), acc))
	}
}

// Translate an Alien type expression (primitives, typed arrays, containers, `values`, `fn`,
// user/generic types) into Python, TS, or Rust syntax.
func xarRenderTypeIn(ty any, lang any, kw any, env any, stbl any) any {
	isJs := xarStrEq2(lang, "js", "ts")
	if symbolp(ty) {
		isb, nm0 := xarStripBang(stringDowncase(alStr(ty)))
		nm := nm0
		rawSym := func() any { if alTruthy(isb) { return alSub(alStr(ty), 1, alLen(alStr(ty))) }; return alStr(ty) }()
		effTp := xarEffTpset(nil, stbl)
		if ((!(effTp == nil)) && alHas(effTp, nm)) {
			hit := alGet(effTp, nm)
			if stringp(hit) {
				return hit
			} else {
				return xarPascalIdent(nm, kw)
			}
		} else if (alEqual(nm, "i64") || alEqual(nm, "int") || alEqual(nm, "fixnum")) {
			return xarLangCase(lang, "int", "bigint", "i64")
		} else if alTruthy(xarStrEq2(nm, "f64", "float")) {
			return xarLangCase(lang, "float", "number", "f64")
		} else if alTruthy(xarStrEq2(nm, "bool", "boolean")) {
			if alTruthy(isJs) {
				return "boolean"
			} else {
				return "bool"
			}
		} else if alTruthy(xarStrEq2(nm, "str", "string")) {
			return xarLangCase(lang, "str", "string", "String")
		} else if alTruthy(xarStrEq2(nm, "sym", "symbol")) {
			return xarLangCase(lang, "str", "string", "Symbol")
		} else if alEqual(nm, "slice") {
			return xarLangCase(lang, "str", "string", "&str")
		} else if alEqual(nm, "f64-vec") {
			return xarLangCase(lang, "list[float]", "Float64Array", "Vec<f64>")
		} else if alEqual(nm, "i64-vec") {
			return xarLangCase(lang, "list[int]", "bigint[]", "Vec<i64>")
		} else if alEqual(nm, "f32-vec") {
			return xarLangCase(lang, "list[float]", "Float32Array", "Vec<f32>")
		} else if alEqual(nm, "i32-vec") {
			return xarLangCase(lang, "list[int]", "Int32Array", "Vec<i32>")
		} else if alEqual(nm, "u8-vec") {
			return xarLangCase(lang, "list[int]", "Uint8Array", "Vec<u8>")
		} else if alEqual(nm, "pid") {
			return "Pid"
		} else if (alEqual(nm, "any") || alEqual(nm, "val") || alEqual(nm, "t")) {
			return xarLangCase(lang, "Any", "unknown", "Val")
		} else if (alEqual(nm, "list") || alEqual(nm, "vec") || alEqual(nm, "vector") || alEqual(nm, "pvec")) {
			return xarLangCase(lang, "list[Any]", "readonly unknown[]", "Vec<Val>")
		} else if alEqual(nm, "map") {
			return xarLangCase(lang, "dict[Any, Any]", "ReadonlyMap<unknown, unknown>", "HashMap<Val, Val>")
		} else if alEqual(nm, "pair") {
			return xarLangCase(lang, "tuple[Any, Any]", "[unknown, unknown]", "(Val, Val)")
		} else if (env == nil) {
			return xarLookupPascal(rawSym, stbl, kw)
		} else {
			return xarLookupPascalIn(rawSym, env, stbl, kw, lang)
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		stblSub := xarStblRustDyn(stbl, lang)
		if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			elem := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			return xarLangCase(lang, alCat("list[", elem, "]"), func() any {
				if (alTruthy(xarStrContainsP(elem, "=>")) ||
					((alLen(elem) >= 9) && alEqual(alSub(elem, 0, 9), "readonly "))) {
					return alCat("readonly (", elem, ")[]")
				} else {
					return alCat("readonly ", elem, "[]")
				}
			}(), alCat("Vec<", elem, ">"))
		} else if alEqual(hn, "map") {
			kt := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			vt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarRenderTypeIn(alHead(alTail(args)), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			return xarLangCase(lang, alCat("dict[", kt, ", ", vt, "]"), alCat("ReadonlyMap<", kt, ", ", vt, ">"), alCat("HashMap<", kt, ", ", vt, ">"))
		} else if alEqual(hn, "pair") {
			at := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			bt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarRenderTypeIn(alHead(alTail(args)), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			return xarLangCase(lang, alCat("tuple[", at, ", ", bt, "]"), alCat("[", at, ", ", bt, "]"), alCat("(", at, ", ", bt, ")"))
		} else if alEqual(hn, "values") {
			ts := xarRenderTypeListIn(args, lang, kw, env, stblSub, nil)
			return xarLangCase(lang, func() any { if (ts == nil) { return "tuple[()]" }; return alCat("tuple[", stringJoin(ts, ", "), "]") }(), alCat("[", stringJoin(ts, ", "), "]"), alCat("(", stringJoin(ts, ", "), ")"))
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			ps := func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarRenderTypeListIn(alHead(args), lang, kw, env, stblSub, nil) }; return nil }()
			rt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarRenderTypeIn(alHead(alTail(args)), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			rsDyn := (alEqual(lang, "rust") && (!(stbl == nil)) && alHas(stbl, "__rust_dyn_fn"))
			return xarLangCase(lang, alCat("Callable[[", stringJoin(ps, ", "), "], ", rt, "]"), alCat("((", xarTsFnArgsLoop(ps, 0, nil), ") => ", rt, ")"), func() any { if alTruthy(rsDyn) { return alCat("Box<dyn Fn(", stringJoin(ps, ", "), ") -> ", rt, ">") }; return alCat("impl Fn(", stringJoin(ps, ", "), ") -> ", rt) }())
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarRenderTypeIn(alHead(args), lang, kw, env, stbl)
			} else {
				return xarRenderTypeIn(alSym("any"), lang, kw, env, stbl)
			}
		} else {
			cname := func() any { if (env == nil) { return xarLookupPascal(alStr(alHead(ty)), stbl, kw) }; return xarLookupPascalIn(alStr(alHead(ty)), env, stbl, kw, lang) }()
			ts := xarRenderTypeListIn(args, lang, kw, env, stblSub, nil)
			if (ts == nil) {
				return cname
			} else if alEqual(lang, "py") {
				return alCat(cname, "[", stringJoin(ts, ", "), "]")
			} else {
				return alCat(cname, "<", stringJoin(ts, ", "), ">")
			}
		}
	} else {
		return xarRenderTypeIn(alSym("any"), lang, kw, env, stbl)
	}
}

// Translate an Alien type expression into target syntax without an active module scope.
func xarRenderType(ty any, lang any, kw any, stbl any) any {
	return xarRenderTypeIn(ty, lang, kw, nil, stbl)
}

// Insert a list of generic type-parameter names into a lookup set.
func xarTparamStrsToSet(tps XarStrList, m XarStrSet) XarStrSet {
	if (tps == nil) {
		return m
	} else {
		return xarTparamStrsToSet(alTail(tps), alPut(m, alHead(tps), true))
	}
}

// Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
// Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
// typed field `(x i64)` from a field list.
func xarStructFieldsCtx(form any, stbl any, tpset any, modCtx any) any {
	r2 := alTail(alTail(form))
	if (r2 == nil) {
		return nil
	} else if pairp(alTail(r2)) {
		return r2
	} else {
		f0 := alHead(r2)
		if (f0 == nil) {
			return nil
		} else if symbolp(f0) {
			return r2
		} else if pairp(f0) {
			if (symbolp(alHead(f0)) &&
				pairp(alTail(f0)) &&
				(alTail(alTail(f0)) == nil) &&
				alTruthy(xarIsTypeExprCtxP(alHead(alTail(f0)), stbl, tpset, modCtx))) {
				return r2
			} else {
				return f0
			}
		} else {
			return r2
		}
	}
}

// Extract normalized struct field specs using a local type-parameter set and no module context.
func xarStructFieldsWith(form any, stbl any, tpset any) any {
	return xarStructFieldsCtx(form, stbl, tpset, nil)
}

// Extract normalized struct field specs by deriving the type-parameter set directly from the struct
// header.
func xarStructFields(form any, stbl any) any {
	_sym, _raw, tps := xarSplitTypeHdr(alHead(alTail(form)))
	return xarStructFieldsWith(form, stbl, xarTparamStrsToSet(tps, map[any]any{}))
}

// Strip optional type annotations from struct/variant field specs, returning bare field name symbols.
func xarFieldNamesLoop(fields any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		fnm, _has, _ty := xarSplitTypedItem(alHead(fields))
		return xarFieldNamesLoop(alTail(fields), alCons(fnm, acc))
	}
}

// Peel leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` contract clauses off a
// function body.
func xarSplitContractsLoop(forms any, reqsRev any, ensRev any, decsRev any) (any, any, any, any) {
	if (pairp(forms) && pairp(alTail(forms)) && pairp(alHead(forms)) && symbolp(alHead(alHead(forms)))) {
		hn := stringDowncase(alStr(alHead(alHead(forms))))
		if alEqual(hn, "requires") {
			return xarSplitContractsLoop(alTail(forms), xarRevAppend(alTail(alHead(forms)), reqsRev), ensRev, decsRev)
		} else if alEqual(hn, "ensures") {
			return xarSplitContractsLoop(alTail(forms), reqsRev, xarRevAppend(alTail(alHead(forms)), ensRev), decsRev)
		} else if alEqual(hn, "decreases") {
			return xarSplitContractsLoop(alTail(forms), reqsRev, ensRev, xarRevAppend(alTail(alHead(forms)), decsRev))
		} else {
			return reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms
		}
	} else {
		return reverse(reqsRev), reverse(ensRev), reverse(decsRev), func() any { if (forms == nil) { return []any{nil} }; return forms }()
	}
}

// Recognize the ten static capability names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
// `jit`, `try`, `dyn`).
func xarCapNameValidP(low any) any {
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

// Validate a single `!cap` capability annotation symbol.
func xarCapSymValidP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return alAnd(
					(alLen(s) > 1),
					func() any {
						return alAnd(
							(alAt(s, 0) == 33),
							func() any {
								return xarCapNameValidP(stringDowncase(alSub(s, 1, alLen(s))))
							},
						)
					},
				)
			}()
		},
	)
}

// Validate that every element of a capability list `(!io !fs ...)` is a valid capability symbol.
func xarCapListValidP(xs any) bool {
	return alAnd(xarProperListP(xs), func() any { return xarAllP(xs, xarCapSymValidP) })
}

// Check whether a form is a valid capability spec (either a single `!cap` or a proper list of `!cap`
// symbols).
func xarCapSpecValidP(c0 any) any {
	return alOr(
		xarCapSymValidP(c0),
		func() any {
			return alAnd(
				pairp(c0),
				func() any {
					return alAnd(
						xarProperListP(c0),
						func() any {
							return alAnd(pairp(c0), func() any { return xarCapListValidP(c0) })
						},
					)
				},
			)
		},
	)
}

// Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
// followed by a body.
func xarSplitDefunCap(rest any) (any, any, any) {
	if (pairp(rest) && pairp(alTail(rest))) {
		c0 := alHead(rest)
		if alTruthy(xarCapSpecValidP(c0)) {
			return true, c0, alTail(rest)
		} else {
			return nil, nil, rest
		}
	} else {
		return nil, nil, rest
	}
}

// Format a multi-capability spec list back into `(!a !b)` text for rendered doc comments.
func xarFmtCapSpecList(xs any, acc any) any {
	if (xs == nil) {
		return alCat("(", stringJoin(reverse(acc), " "), ")")
	} else {
		return xarFmtCapSpecList(alTail(xs), alCons(alStr(alHead(xs)), acc))
	}
}

// Render a single or list capability spec as readable Alien text for header comments.
func xarFmtCapSpec(c0 any) any {
	if symbolp(c0) {
		return alStr(c0)
	} else if pairp(c0) {
		return xarFmtCapSpecList(c0, nil)
	} else {
		return ""
	}
}

// Split a refined return type `(T pred)` from a compound type expression while honoring local type parameters.
func xarSplitRetRefinementTp(rawret any, stbl any, tpset any, modCtx any) (any, any, any) {
	if (pairp(rawret) &&
		alTruthy(xarProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil)) {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		if alEq(p0, alSym("result")) {
			return t0, true, p0
		} else if ((!pairp(p0)) || alTruthy(xarIsTypeExprCtxP(rawret, stbl, tpset, modCtx))) {
			return rawret, nil, nil
		} else {
			return t0, true, p0
		}
	} else {
		return rawret, nil, nil
	}
}

// Split a refined return type `(T pred)` from a compound type expression (such as `(list i64)`) in
// function signatures.
func xarSplitRetRefinementCtx(rawret any, stbl any, modCtx any) any {
	return xarSplitRetRefinementTp(rawret, stbl, nil, modCtx)
}

// Top-level wrapper splitting a refined return type `(T pred)` without a module context.
func xarSplitRetRefinement(rawret any, stbl any) any {
	return xarSplitRetRefinementCtx(rawret, stbl, nil)
}

// Peel an optional `-> RetType` annotation off the start of a function's body forms.
func xarSplitDefunBody(rest any) (any, any, any) {
	if (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEq(alHead(rest), alSym("->")) &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest)))) {
		return true, alHead(alTail(rest)), alTail(alTail(rest))
	} else {
		return nil, nil, func() any { if (rest == nil) { return []any{nil} }; return rest }()
	}
}

// Parse a function header's optional return type, capability spec, contract clauses
// (`requires`/`ensures`/`decreases`), and body.
func xarSplitDefunPartsEx(rest any) (any, any, any, any, any, any, any, any) {
	hasRet, retTy, afterRet := xarSplitDefunBody(rest)
	hasCap, capSpec, rem := xarSplitDefunCap(afterRet)
	reqs, ens, decs, body := xarSplitContractsLoop(rem, nil, nil, nil)
	return hasRet, retTy, hasCap, capSpec, reqs, ens, decs, body
}

// Parse a function's return type, contracts, and body while ignoring its capability annotation.
func xarSplitDefunParts(rest any) (any, any, any, any, any, any) {
	hasRet, retTy, _hc, _cs, reqs, ens, decs, body := xarSplitDefunPartsEx(rest)
	return hasRet, retTy, reqs, ens, decs, body
}

// Push elements of a (possibly dotted) S-expression onto an explicit worklist stack for
// tail-recursive traversal.
func xarPushListRev(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xarPushListRev(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return alCons(xs, stk)
	}
}

// Test whether a callee name is an mmap, Unix-socket, or streaming subprocess pipe I/O primitive
// counted in the render summary banner.
func xarIsIoBuiltinP(hn any) any {
	return (alEqual(hn, "mmap-file") ||
		alEqual(hn, "unix-listen") ||
		alEqual(hn, "unix-accept") ||
		alEqual(hn, "unix-connect") ||
		alEqual(hn, "unix-read-line") ||
		alEqual(hn, "unix-write") ||
		alEqual(hn, "unix-close") ||
		alEqual(hn, "proc-spawn") ||
		alEqual(hn, "proc-write") ||
		alEqual(hn, "proc-read-line") ||
		alEqual(hn, "proc-wait"))
}

// Tail-recursive AST walk counting effectful primitives (`sys-exec`, JIT, `spawn`, `pmap`,
// mmap/socket I/O) outside quotes.
func xarPrescanExprLoop(stk any, sx any, jt any, sp any, pm any, io any) (any, any, any, any, any) {
	if (stk == nil) {
		return sx, jt, sp, pm, io
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!pairp(e)) {
			return xarPrescanExprLoop(rem, sx, jt, sp, pm, io)
		} else {
			hd := alHead(e)
			if (!symbolp(hd)) {
				return xarPrescanExprLoop(xarPushListRev(e, rem), sx, jt, sp, pm, io)
			} else {
				hn := alStr(hd)
				if alTruthy(xarStrEq2(hn, "quote", "__xa_vec_lit")) {
					return xarPrescanExprLoop(rem, sx, jt, sp, pm, io)
				} else {
					nsx := func() any { if alEqual(hn, "sys-exec") { return alWrap((sx + 1)) }; return sx }()
					njt := func() any {
						if (alEqual(hn, "xa-jit-call") ||
							alEqual(hn, "xa-jit-sandbox") ||
							alEqual(hn, "xa-jit-sandbox-stats") ||
							alEqual(hn, "xa-jit-sandbox-isolated")) {
							return alWrap((jt + 1))
						} else {
							return jt
						}
					}()
					nsp := func() any { if alEqual(hn, "spawn") { return alWrap((sp + 1)) }; return sp }()
					npm := func() any { if alEqual(hn, "pmap") { return alWrap((pm + 1)) }; return pm }()
					nio := func() any { if alTruthy(xarIsIoBuiltinP(hn)) { return alWrap((io + 1)) }; return io }()
					return xarPrescanExprLoop(xarPushListRev(alTail(e), rem), nsx, njt, nsp, npm, nio)
				}
			}
		}
	}
}

// Check whether any field of a `data` variant sanitizes to a candidate JS/TS discriminant property
// name.
func xarDataFieldsHaveNameP(fields any, target any, kw any) any {
	if (fields == nil) {
		return nil
	} else {
		fsym, _has, _ty := xarSplitTypedItem(alHead(fields))
		fnm := xarSanitizeIdent(alStr(fsym), "js", kw)
		if alEqual(fnm, target) {
			return true
		} else {
			return xarDataFieldsHaveNameP(alTail(fields), target, kw)
		}
	}
}

// Check whether any variant of an ADT already uses a candidate discriminant property name.
func xarDataVariantsHaveFieldP(variants any, target any, kw any) any {
	if (variants == nil) {
		return nil
	} else {
		v := alHead(variants)
		if (pairp(v) && alTruthy(xarDataFieldsHaveNameP(alTail(v), target, kw))) {
			return true
		} else {
			return xarDataVariantsHaveFieldP(alTail(variants), target, kw)
		}
	}
}

// Prepend `_` to the JS/TS ADT discriminant tag (`tag`, `_tag`, ...) until it avoids every variant
// field name.
func xarDataPickDtagLoop(variants any, cand any, kw any) any {
	if alTruthy(xarDataVariantsHaveFieldP(variants, cand, kw)) {
		return xarDataPickDtagLoop(variants, alCat("_", cand), kw)
	} else {
		return cand
	}
}

// Choose a collision-free discriminant property name (`tag` by default) for a JS/TS tagged-union ADT.
func xarDataPickDtag(variants any) any {
	return xarDataPickDtagLoop(variants, "tag", xarKwJs())
}

// Mark which variant fields recursively reference the enclosing ADT so Rust rendering wraps them in
// `Box<T>`.
func xarDataSelfFlags(fields any, tlow any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		_fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		isSelf := alAnd(
			hasTy,
			func() any {
				return ((symbolp(ty) && alEqual(stringDowncase(alStr(ty)), tlow)) ||
					(pairp(ty) && symbolp(alHead(ty)) && alEqual(stringDowncase(alStr(alHead(ty))), tlow)))
			},
		)
		return xarDataSelfFlags(alTail(fields), tlow, alCons(isSelf, acc))
	}
}

// Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
// variant names before reader case-folding.
func xarScanDeclCasesLoop(src any, idx any, n any, depth any, kind any, inmod any, quoted any, cases any) any {
	p := xarSkipWs(src, idx, n)
	if (p >= n) {
		return cases
	} else {
		cc := alAt(src, p)
		dTop := func() any { if alTruthy(inmod) { return 2 }; return 1 }()
		dHdr := func() any { if alTruthy(inmod) { return 3 }; return 2 }()
		if (cc == 39) {
			return xarScanDeclCasesLoop(src, alWrap((p + 1)), n, depth, kind, inmod, func() any { if (depth == 0) { return true }; return quoted }(), cases)
		} else if (cc == 34) {
			sr := xarScanStrFast(src, alWrap((p + 1)), n)
			if (alHead(sr) == nil) {
				return cases
			} else {
				nkind := func() any { if ((depth == dTop) && ((kind == 1) || (kind == 2) || (kind == 3))) { return 0 }; return kind }()
				return xarScanDeclCasesLoop(src, alHead(alTail(sr)), n, depth, nkind, inmod, nil, cases)
			}
		} else if ((cc == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			nkind := func() any {
				if (depth == 0) {
					return 0
				} else if ((depth == dTop) && (kind == 4)) {
					return 6
				} else if ((depth == dTop) && ((kind == 1) || (kind == 2) || (kind == 3))) {
					return 0
				} else {
					return kind
				}
			}()
			return xarScanDeclCasesLoop(src, alWrap((p + 2)), n, alWrap((depth + 1)), nkind, inmod, nil, cases)
		} else if (cc == 40) {
			nkind := func() any {
				if (depth == 0) {
					if alTruthy(quoted) {
						return 0
					} else {
						return 1
					}
				} else if ((depth == 1) && (kind == 11)) {
					return 1
				} else if ((depth == dTop) && (kind == 2)) {
					return 7
				} else if ((depth == dTop) && (kind == 3)) {
					return 8
				} else if ((depth == dTop) && (kind == 4)) {
					return 5
				} else if ((depth == dTop) && ((kind == 1) || (kind == 2) || (kind == 3))) {
					return 0
				} else if ((depth == dHdr) && (kind == 5)) {
					return 6
				} else {
					return kind
				}
			}()
			return xarScanDeclCasesLoop(src, alWrap((p + 1)), n, alWrap((depth + 1)), nkind, inmod, nil, cases)
		} else if (cc == 41) {
			if (depth <= 0) {
				return xarScanDeclCasesLoop(src, alWrap((p + 1)), n, 0, 0, nil, nil, cases)
			} else {
				nd := alWrap((depth - 1))
				ninmod := func() any { if (nd == 0) { return nil }; return inmod }()
				ndTop := func() any { if alTruthy(ninmod) { return 2 }; return 1 }()
				nkind := func() any {
					if (nd == 0) {
						return 0
					} else if (alTruthy(ninmod) && (nd == 1)) {
						return 11
					} else if ((nd == ndTop) && ((kind == 5) || (kind == 6) || (kind == 7) || (kind == 9))) {
						return 4
					} else {
						return kind
					}
				}()
				return xarScanDeclCasesLoop(src, alWrap((p + 1)), n, nd, nkind, ninmod, nil, cases)
			}
		} else {
			end0 := xarAtomEnd(src, p, n, p)
			end := func() any { if (end0 <= p) { return alWrap((p + 1)) }; return end0 }()
			tok := alSub(src, p, end)
			low := stringDowncase(tok)
			if ((depth == dTop) && (kind == 1)) {
				nk := func() any {
					if alEqual(low, "data") {
						return 2
					} else if (alEqual(low, "struct") || alEqual(low, "defstruct") || alEqual(low, "type")) {
						return 3
					} else if ((depth == 1) && alEqual(low, "module")) {
						return 10
					} else {
						return 0
					}
				}()
				return xarScanDeclCasesLoop(src, end, n, depth, nk, inmod, nil, cases)
			} else if ((depth == 1) && (kind == 10)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 11, true, nil, cases)
			} else if ((depth == dTop) && (kind == 2)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 4, inmod, nil, alPut(cases, low, tok))
			} else if ((depth == dTop) && (kind == 3)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 0, inmod, nil, alPut(cases, low, tok))
			} else if ((depth == dHdr) && (kind == 7)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 9, inmod, nil, alPut(cases, low, tok))
			} else if ((depth == dHdr) && (kind == 8)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 0, inmod, nil, alPut(cases, low, tok))
			} else if ((depth == dTop) && (kind == 4)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 4, inmod, nil, alPut(cases, low, tok))
			} else if ((depth == dHdr) && (kind == 5)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 6, inmod, nil, alPut(cases, low, tok))
			} else {
				return xarScanDeclCasesLoop(src, end, n, depth, kind, inmod, nil, cases)
			}
		}
	}
}

// Build a lowercased-to-original-case map for type and variant declarations from raw Alien source
// text.
func xarScanDeclCases(src any) any {
	if ((src == nil) || (!stringp(src))) {
		return map[any]any{}
	} else {
		n := alLen(src)
		return xarScanDeclCasesLoop(src, xarSkipShebang(src, n), n, 0, 0, nil, nil, map[any]any{})
	}
}

// Advance past leading `;` comment delimiters so extracted docblock text begins at the comment body.
func xarDocStripSemi(s any, i any, end any) any {
	if ((i < end) && (alAt(s, i) == 59)) {
		return xarDocStripSemi(s, alWrap((i + 1)), end)
	} else {
		return i
	}
}

// Trim trailing CR bytes from CRLF comment lines so scanned docblocks stay LF-normalized.
func xarDocStripCr(s any, i any, end any) any {
	if ((end > i) && (alAt(s, alWrap((end - 1))) == 13)) {
		return xarDocStripCr(s, i, alWrap((end - 1)))
	} else {
		return end
	}
}

// Detect decorative divider lines (`===`, `---`, `***`, etc.) so section rules never attach as docblocks.
func xarDocDividerLoop(s any, i any, n any, cnt any) any {
	if (i >= n) {
		return (cnt >= 3)
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 9)) {
			return xarDocDividerLoop(s, alWrap((i + 1)), n, cnt)
		} else if ((c == 61) || (c == 45) || (c == 95) || (c == 42) || (c == 126) || (c == 35)) {
			return xarDocDividerLoop(s, alWrap((i + 1)), n, alWrap((cnt + 1)))
		} else {
			return nil
		}
	}
}

// Strip comment delimiters and one optional space from a comment line, resetting pending lines on divider banners.
func xarDocAddCommentLine(src any, i any, end any, pending any) any {
	e := xarDocStripCr(src, i, end)
	s0 := xarDocStripSemi(src, i, e)
	s1 := func() any { if ((s0 < e) && (alAt(src, s0) == 32)) { return alWrap((s0 + 1)) }; return s0 }()
	line := alSub(src, s1, e)
	if alTruthy(xarDocDividerLoop(line, 0, alLen(line), 0)) {
		return nil
	} else {
		return alCons(line, pending)
	}
}

// Tail-recursively check whether a slice contains only spaces, tabs, or CR bytes for docblock trimming.
func xarDocBlankLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 9) || (c == 13)) {
			return xarDocBlankLoop(s, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Check whether a scanned docblock line is whitespace-only so outer blank lines can be stripped.
func xarDocBlankLineP(s any) any {
	return xarDocBlankLoop(s, 0, alLen(s))
}

// Drop leading blank lines from an accumulated docblock line list before finalizing it.
func xarDocTrimHead(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xarDocBlankLineP(alHead(xs))) {
		return xarDocTrimHead(alTail(xs))
	} else {
		return xs
	}
}

// Trim outer blank lines and restore top-to-bottom order for a collected docblock, returning nil if empty.
func xarDocFinalize(pending any) any {
	t1 := xarDocTrimHead(pending)
	if (t1 == nil) {
		return nil
	} else {
		return xarDocTrimHead(reverse(t1))
	}
}

// Finalize pending docblock lines and store them under a form's positional key when non-empty.
func xarDocPut(docmap any, key any, pending any) any {
	lines := xarDocFinalize(pending)
	if (lines == nil) {
		return docmap
	} else {
		return alPut(docmap, key, lines)
	}
}

// Advance past whitespace and comments at docblock-eligible depths, collecting contiguous comment lines and resetting on blank lines.
func xarDocSkipWs(src any, i any, n any, atBol any, pending any) (any, any) {
	if (i >= n) {
		return n, pending
	} else {
		cc := alAt(src, i)
		if ((cc == 32) || (cc == 9) || (cc == 13) || (cc == 11) || (cc == 12)) {
			return xarDocSkipWs(src, alWrap((i + 1)), n, atBol, pending)
		} else if (cc == 10) {
			return xarDocSkipWs(src, alWrap((i + 1)), n, true, func() any { if alTruthy(atBol) { return nil }; return pending }())
		} else if (cc == 59) {
			nl := bytesFindByte(src, alWrap((i + 1)), 10)
			end := func() any { if (nl < 0) { return n }; return nl }()
			nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
			npend := func() any { if alTruthy(atBol) { return xarDocAddCommentLine(src, i, end, pending) }; return pending }()
			return xarDocSkipWs(src, nxt, n, true, npend)
		} else {
			return i, pending
		}
	}
}

// Walk raw Alien source tracking paren depth and top-level `(module ...)` state to index contiguous docblocks
// under `t:<idx>` (top-level) and `m:<mod>:<subidx>` (module-level) positional keys.
func xarScanDocblocksLoop(src any, idx any, n any, depth any, modSt any, topIdx any, subIdx any, quoted any, atBol any, pending any, docmap any) any {
	collectP := ((!alTruthy(quoted)) && ((depth == 0) || ((depth == 1) && (modSt == 3))))
	p, pend := func() any { if alTruthy(collectP) { return xarDocSkipWs(src, idx, n, atBol, pending) }; return alValues(xarSkipWs(src, idx, n), nil) }()
	if (p >= n) {
		return docmap
	} else {
		cc := alAt(src, p)
		if ((cc == 39) || (cc == 96) || (cc == 44)) {
			step := func() any { if ((cc == 44) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			nmod := func() any { if ((depth == 1) && ((modSt == 1) || (modSt == 2))) { return 0 }; return modSt }()
			nq := func() any { if ((depth == 0) || ((depth == 1) && (modSt == 3))) { return true }; return quoted }()
			return xarScanDocblocksLoop(src, alWrap((p + step)), n, depth, nmod, topIdx, subIdx, nq, nil, nil, docmap)
		} else if (cc == 34) {
			nxt := xarCsSkipStr(src, alWrap((p + 1)), n)
			nmod := func() any { if ((depth == 1) && ((modSt == 1) || (modSt == 2))) { return 0 }; return modSt }()
			ntop := func() any { if (depth == 0) { return alWrap((topIdx + 1)) }; return topIdx }()
			nsub := func() any { if ((depth == 1) && (modSt == 3)) { return alWrap((subIdx + 1)) }; return subIdx }()
			return xarScanDocblocksLoop(src, nxt, n, depth, nmod, ntop, nsub, nil, nil, nil, docmap)
		} else if ((cc == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			nmod := func() any {
				if (depth == 0) {
					return 0
				} else if ((depth == 1) && ((modSt == 1) || (modSt == 2))) {
					return 0
				} else {
					return modSt
				}
			}()
			return xarScanDocblocksLoop(src, alWrap((p + 2)), n, alWrap((depth + 1)), nmod, topIdx, subIdx, nil, nil, nil, docmap)
		} else if (cc == 40) {
			if (depth == 0) {
				dm2 := func() any { if alTruthy(quoted) { return docmap }; return xarDocPut(docmap, alCat("t:", alStr(topIdx)), pend) }()
				nmod := func() any { if alTruthy(quoted) { return 0 }; return 1 }()
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, 1, nmod, topIdx, 0, nil, nil, nil, dm2)
			} else if ((depth == 1) && (modSt == 3)) {
				dm2 := func() any { if alTruthy(quoted) { return docmap }; return xarDocPut(docmap, alCat("m:", alStr(topIdx), ":", alStr(subIdx)), pend) }()
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, 2, 3, topIdx, subIdx, nil, nil, nil, dm2)
			} else {
				nmod := func() any { if ((depth == 1) && ((modSt == 1) || (modSt == 2))) { return 0 }; return modSt }()
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, alWrap((depth + 1)), nmod, topIdx, subIdx, nil, nil, nil, docmap)
			}
		} else if (cc == 41) {
			if (depth <= 0) {
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, 0, 0, topIdx, 0, nil, nil, nil, docmap)
			} else if (depth == 1) {
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, 0, 0, alWrap((topIdx + 1)), 0, nil, nil, nil, docmap)
			} else if ((depth == 2) && (modSt == 3)) {
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, 1, 3, topIdx, alWrap((subIdx + 1)), nil, nil, nil, docmap)
			} else {
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, alWrap((depth - 1)), modSt, topIdx, subIdx, nil, nil, nil, docmap)
			}
		} else {
			end0 := xarAtomEnd(src, p, n, p)
			end := func() any { if (end0 <= p) { return alWrap((p + 1)) }; return end0 }()
			if (depth == 0) {
				return xarScanDocblocksLoop(src, end, n, 0, 0, alWrap((topIdx + 1)), 0, nil, nil, nil, docmap)
			} else if ((depth == 1) && (modSt == 1)) {
				tok := alSub(src, p, end)
				low := stringDowncase(tok)
				nmod := func() any { if (alEqual(low, "module") || alEqual(tok, "|module|")) { return 2 }; return 0 }()
				return xarScanDocblocksLoop(src, end, n, 1, nmod, topIdx, 0, nil, nil, nil, docmap)
			} else if ((depth == 1) && (modSt == 2)) {
				return xarScanDocblocksLoop(src, end, n, 1, 3, topIdx, 0, nil, nil, nil, docmap)
			} else if ((depth == 1) && (modSt == 3)) {
				return xarScanDocblocksLoop(src, end, n, 1, 3, topIdx, alWrap((subIdx + 1)), nil, nil, nil, docmap)
			} else {
				return xarScanDocblocksLoop(src, end, n, depth, modSt, topIdx, subIdx, nil, nil, nil, docmap)
			}
		}
	}
}

// Build a positional docblock map from raw Alien source text, returning an empty map for non-string or nil input.
func xarScanDocblocks(src any) any {
	if ((src == nil) || (!stringp(src))) {
		return map[any]any{}
	} else {
		n := alLen(src)
		return xarScanDocblocksLoop(src, xarSkipShebang(src, n), n, 0, 0, 0, 0, nil, true, nil, map[any]any{})
	}
}

// Compute the base PascalCase identifier for a type or variant, honoring original source casing when
// scanned.
func xarPascalBaseFor(raw any, cases any) any {
	low := stringDowncase(raw)
	orig := func() any {
		c := func() any { if (cases == nil) { return nil }; return alGet(cases, low) }()
		if (c == nil) {
			return raw
		} else {
			return c
		}
	}()
	return xarPascalLoop(orig, 0, alLen(orig), true, nil)
}

// Record declared generic type parameters (and their disambiguated Python TypeVar names) in the symbol table.
func xarAddTparamsMap(tps any, stbl any) any {
	if (tps == nil) {
		return stbl
	} else {
		tvars, _tpm := xarDisambigTparams(tps, xarKwPy(), nil)
		old := alGet(stbl, "__all_tparams")
		m0 := func() any { if (old == nil) { return map[any]any{} }; return old }()
		m1 := xarTparamStrsToSet(tps, m0)
		oldv := alGet(stbl, "__all_tvar_names")
		v0 := func() any { if (oldv == nil) { return map[any]any{} }; return oldv }()
		v1 := xarTparamStrsToSet(tvars, v0)
		return alPut(alPut(alPut(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", true)
	}
}

// Register a list of value/function symbols as members defined inside an inline module.
func xarModAddDefsList(mdefs any, names any) any {
	if (names == nil) {
		return mdefs
	} else {
		return xarModAddDefsList(alPut(mdefs, stringDowncase(alStr(alHead(names))), true), alTail(names))
	}
}

// Register generated `<struct>-<field>` getters and `<struct>-with-<field>` updaters in an inline
// module's definition set.
func xarModAddStructDefNames(mdefs any, slow any, fnames any) any {
	if (fnames == nil) {
		return mdefs
	} else {
		fn := stringDowncase(alStr(alHead(fnames)))
		d1 := alPut(alPut(mdefs, alCat(slow, "-", fn), true), alCat(slow, "-with-", fn), true)
		return xarModAddStructDefNames(d1, slow, alTail(fnames))
	}
}

// Register ADT variant constructors, `-p` predicates, and `<variant>-<field>` accessors in an inline
// module's definition set.
func xarModAddDataVarDefs(mdefs any, variants any) any {
	if (variants == nil) {
		return mdefs
	} else {
		v := alHead(variants)
		if symbolp(v) {
			vlow := stringDowncase(alStr(v))
			return xarModAddDataVarDefs(alPut(alPut(mdefs, vlow, true), alCat(vlow, "-p"), true), alTail(variants))
		} else if (pairp(v) && symbolp(alHead(v))) {
			vlow := stringDowncase(alStr(alHead(v)))
			fnames := xarFieldNamesLoop(alTail(v), nil)
			d0 := alPut(alPut(mdefs, vlow, true), alCat(vlow, "-p"), true)
			d1 := xarModAddVariantFieldDefs(d0, vlow, fnames)
			return xarModAddDataVarDefs(d1, alTail(variants))
		} else {
			return xarModAddDataVarDefs(mdefs, alTail(variants))
		}
	}
}

// Register `<variant>-<field>` accessor names for one ADT variant in an inline module's definition
// set.
func xarModAddVariantFieldDefs(mdefs any, vlow any, fnames any) any {
	if (fnames == nil) {
		return mdefs
	} else {
		fn := stringDowncase(alStr(alHead(fnames)))
		return xarModAddVariantFieldDefs(alPut(mdefs, alCat(vlow, "-", fn), true), vlow, alTail(fnames))
	}
}

// Record an inline module's `(export ...)` symbols (or `*`/`:all` wildcard export) in the symbol
// table.
func xarPrescanModExps(args any, stbl any, mlow any) any {
	if (args == nil) {
		return stbl
	} else {
		a := alHead(args)
		if symbolp(a) {
			low := stringDowncase(alStr(a))
			if alTruthy(xarStrEq2(low, "*", ":all")) {
				return xarPrescanModExps(alTail(args), alPut(stbl, alCat("__mod_exp_all_", mlow), true), mlow)
			} else {
				cur := alGet(stbl, alCat("__mod_exps_", mlow))
				m1 := alPut(func() any { if (cur == nil) { return map[any]any{} }; return cur }(), low, true)
				return xarPrescanModExps(alTail(args), alPut(stbl, alCat("__mod_exps_", mlow), m1), mlow)
			}
		} else {
			return xarPrescanModExps(alTail(args), stbl, mlow)
		}
	}
}

// Add a lowercased value/function name to an inline module's `__mod_defs_<mod>` registry when inside
// a module.
func xarModPutDef(stbl any, modPfx any, symLow any) any {
	if (modPfx == nil) {
		return stbl
	} else {
		cur := alGet(stbl, alCat("__mod_defs_", modPfx))
		return alPut(stbl, alCat("__mod_defs_", modPfx), alPut(func() any { if (cur == nil) { return map[any]any{} }; return cur }(), symLow, true))
	}
}

// Register every variant of a `data` ADT in the symbol table with its fields, owning ADT, recursion
// flags, and PascalCase base.
func xarPrescanDataVariants(tlow any, variants any, stbl any, cases any, modPfx any) any {
	if (variants == nil) {
		return stbl
	} else {
		v := alHead(variants)
		if symbolp(v) {
			vraw := alStr(v)
			vlow := stringDowncase(vraw)
			pbase := xarPascalBaseFor(vraw, cases)
			key := func() any { if (modPfx == nil) { return vlow }; return alCat(modPfx, "/", vlow) }()
			st0 := alPut(alPut(alPut(alPut(stbl, key, nil), alCat("__adt_", key), tlow), alCat("__adt_self_", key), nil), alCat("__pascal_", key), pbase)
			return xarPrescanDataVariants(tlow, alTail(variants), st0, cases, modPfx)
		} else if (pairp(v) && symbolp(alHead(v))) {
			vraw := alStr(alHead(v))
			vlow := stringDowncase(vraw)
			pbase := xarPascalBaseFor(vraw, cases)
			fnames := xarFieldNamesLoop(alTail(v), nil)
			sflags := xarDataSelfFlags(alTail(v), tlow, nil)
			key := func() any { if (modPfx == nil) { return vlow }; return alCat(modPfx, "/", vlow) }()
			st0 := alPut(alPut(alPut(alPut(stbl, key, fnames), alCat("__adt_", key), tlow), alCat("__adt_self_", key), sflags), alCat("__pascal_", key), pbase)
			return xarPrescanDataVariants(tlow, alTail(variants), st0, cases, modPfx)
		} else {
			return xarPrescanDataVariants(tlow, alTail(variants), stbl, cases, modPfx)
		}
	}
}

// First pre-scan pass registering inline modules, exports, defs, `struct`/`data` headers, type
// parameters, and ADT variants.
func xarPrescanTypeHdrsLoop(forms any, stbl any, cases any, modPfx any) any {
	if (forms == nil) {
		return stbl
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarPrescanTypeHdrsLoop(rem, stbl, cases, modPfx)
		} else {
			hn := alStr(alHead(f))
			if (alEqual(hn, "module") && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
				mpfx := stringDowncase(alStr(alHead(alTail(f))))
				s0 := alPut(stbl, alCat("__inline_mod_", mpfx), true)
				s1 := xarPrescanTypeHdrsLoop(alTail(alTail(f)), s0, cases, mpfx)
				return xarPrescanTypeHdrsLoop(rem, s1, cases, modPfx)
			} else if (alEqual(hn, "export") && (!(modPfx == nil))) {
				return xarPrescanTypeHdrsLoop(rem, xarPrescanModExps(alTail(f), stbl, modPfx), cases, modPfx)
			} else if ((alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")) &&
				pairp(alTail(f)) &&
				alTruthy(xarFnHdrP(alHead(alTail(f))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				return xarPrescanTypeHdrsLoop(rem, xarModPutDef(stbl, modPfx, stringDowncase(fraw)), cases, modPfx)
			} else if (alEqual(hn, "type") &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_tsym, traw, tps := xarSplitTypeHdr(alHead(alTail(f)))
				tlow := stringDowncase(traw)
				tpbase := xarPascalBaseFor(traw, cases)
				key := func() any { if (modPfx == nil) { return tlow }; return alCat(modPfx, "/", tlow) }()
				st0 := alPut(alPut(alPut(stbl, alCat("__type_", key), true), alCat("__pascal_", key), tpbase), "__has_type_alias", true)
				st1 := func() any { if (tps == nil) { return st0 }; return alPut(st0, alCat("__type_tparams_", key), tps) }()
				st2 := xarModPutDef(st1, modPfx, tlow)
				return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx)
			} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
				pairp(alTail(f)) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_ssym, sname, tps := xarSplitTypeHdr(alHead(alTail(f)))
				slow := stringDowncase(sname)
				pbase := xarPascalBaseFor(sname, cases)
				key := func() any { if (modPfx == nil) { return slow }; return alCat(modPfx, "/", slow) }()
				st0 := alPut(alPut(stbl, alCat("__type_", key), true), alCat("__pascal_", key), pbase)
				st1 := func() any { if (tps == nil) { return st0 }; return xarAddTparamsMap(tps, alPut(st0, alCat("__type_tparams_", key), tps)) }()
				st2 := xarModPutDef(xarModPutDef(xarModPutDef(st1, modPfx, slow), modPfx, alCat("make-", slow)), modPfx, alCat(slow, "-p"))
				return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx)
			} else if (alEqual(hn, "data") &&
				pairp(alTail(f)) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_tsym, traw, tps := xarSplitTypeHdr(alHead(alTail(f)))
				tlow := stringDowncase(traw)
				tpbase := xarPascalBaseFor(traw, cases)
				dtag := xarDataPickDtag(alTail(alTail(f)))
				key := func() any { if (modPfx == nil) { return tlow }; return alCat(modPfx, "/", tlow) }()
				st0 := alPut(alPut(alPut(stbl, alCat("__type_", key), true), alCat("__adt_dtag_", key), dtag), alCat("__pascal_", key), tpbase)
				st1 := func() any { if (tps == nil) { return st0 }; return xarAddTparamsMap(tps, alPut(st0, alCat("__type_tparams_", key), tps)) }()
				st2 := xarModPutDef(xarModPutDef(st1, modPfx, tlow), modPfx, alCat(tlow, "-p"))
				md0 := func() any { if (modPfx == nil) { return map[any]any{} }; return alMapGetOr(st2, alCat("__mod_defs_", modPfx), map[any]any{}) }()
				md1 := xarModAddDataVarDefs(md0, alTail(alTail(f)))
				st3 := func() any { if (modPfx == nil) { return st2 }; return alPut(st2, alCat("__mod_defs_", modPfx), md1) }()
				st4 := xarPrescanDataVariants(tlow, alTail(alTail(f)), st3, cases, modPfx)
				return xarPrescanTypeHdrsLoop(rem, alPut(st4, "__has_adt", true), cases, modPfx)
			} else {
				return xarPrescanTypeHdrsLoop(rem, stbl, cases, modPfx)
			}
		}
	}
}

// Create a module-resolution context map seeded with the current inline module name (if any).
func xarModCtxEmpty(curmod any) any {
	if (curmod == nil) {
		return map[any]any{}
	} else {
		return alPut(map[any]any{}, "__curmod", curmod)
	}
}

// Bind explicitly listed `:only` imported symbols to their source module in a pre-scan module
// context.
func xarModCtxAddOnly(ctx any, tm any, xs any) any {
	if (xs == nil) {
		return ctx
	} else if pairp(xs) {
		return xarModCtxAddOnly(alPut(ctx, alCat("__uq_", stringDowncase(alStr(alHead(xs)))), tm), tm, alTail(xs))
	} else {
		return ctx
	}
}

// Bind all exported or defined symbols of an imported inline module into a pre-scan module context.
func xarModCtxAddAllMod(ctx any, tm any, mdefs any) any {
	if (mdefs == nil) {
		return ctx
	} else {
		return xarModCtxAddOnlyKeys(ctx, tm, mapKeys(mdefs))
	}
}

// Tail-recursively register a list of lowercased member keys as unqualified imports from a target
// module.
func xarModCtxAddOnlyKeys(ctx any, tm any, ks any) any {
	if (ks == nil) {
		return ctx
	} else {
		return xarModCtxAddOnlyKeys(alPut(ctx, alCat("__uq_", alHead(ks)), tm), tm, alTail(ks))
	}
}

// Update a pre-scan module context with an `(import ...)` form's alias (`:as`), `:only` filter, or
// whole-module exports.
func xarModCtxApplyImport(ctx any, f any, stbl any) any {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return ctx
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
		apfx := func() any { if alTruthy(hasAl) { return stringDowncase(alStr(alias)) }; return tm }()
		c1 := alPut(ctx, alCat("__al_", apfx), tm)
		if alTruthy(hasAl) {
			return c1
		} else if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
			return xarModCtxAddOnly(c1, tm, onlys)
		} else {
			exps := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exps_", tm)) }()
			if (!(exps == nil)) {
				return xarModCtxAddAllMod(c1, tm, exps)
			} else {
				return xarModCtxAddAllMod(c1, tm, func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_defs_", tm)) }())
			}
		}
	}
}

// Second pre-scan pass resolving `struct` field lists (now that all type headers are known) and
// registering struct accessors.
func xarPrescanTypeFieldsLoop(forms any, stbl any, modCtx any, modPfx any) any {
	if (forms == nil) {
		return stbl
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarPrescanTypeFieldsLoop(rem, stbl, modCtx, modPfx)
		} else {
			hn := alStr(alHead(f))
			if (alEqual(hn, "module") && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
				mpfx := stringDowncase(alStr(alHead(alTail(f))))
				s1 := xarPrescanTypeFieldsLoop(alTail(alTail(f)), stbl, xarModCtxEmpty(mpfx), mpfx)
				return xarPrescanTypeFieldsLoop(rem, s1, modCtx, modPfx)
			} else if alEqual(hn, "import") {
				return xarPrescanTypeFieldsLoop(rem, stbl, xarModCtxApplyImport(modCtx, f, stbl), modPfx)
			} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
				pairp(alTail(f)) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_ssym, sname, tps := xarSplitTypeHdr(alHead(alTail(f)))
				slow := stringDowncase(sname)
				tpset := xarTparamStrsToSet(tps, map[any]any{})
				fields := xarStructFieldsCtx(f, stbl, tpset, modCtx)
				fnames := xarFieldNamesLoop(fields, nil)
				st0 := func() any {
					if (modPfx == nil) {
						return alPut(alPut(stbl, sname, fnames), slow, fnames)
					} else {
						qlow := alCat(modPfx, "/", slow)
						md0 := alMapGetOr(stbl, alCat("__mod_defs_", modPfx), map[any]any{})
						return alPut(alPut(alPut(stbl, alCat(modPfx, "/", sname), fnames), qlow, fnames), alCat("__mod_defs_", modPfx), xarModAddStructDefNames(md0, slow, fnames))
					}
				}()
				return xarPrescanTypeFieldsLoop(rem, st0, modCtx, modPfx)
			} else {
				return xarPrescanTypeFieldsLoop(rem, stbl, modCtx, modPfx)
			}
		}
	}
}

// Extract refinement predicate expressions from typed function parameters so effect pre-scanning
// inspects them too.
func xarPrescanParamPreds(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if pairp(ps) {
		_sym, _ht, _ty, hp, pred := xarSplitTypedParam(alHead(ps))
		return xarPrescanParamPreds(alTail(ps), func() any { if alTruthy(hp) { return alCons(pred, acc) }; return acc }())
	} else {
		return reverse(acc)
	}
}

// Third pre-scan pass counting functions, types, effectful definitions, and effectful primitives
// across top-level and module bodies.
func xarPrescanTopLoopMod(forms any, df any, st any, ef any, sx any, jt any, sp any, pm any, io any, stbl any, cases any, modCtx any, modPfx any) any {
	if (forms == nil) {
		return []any{df, st, ef, sx, jt, sp, pm, stbl, io}
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!pairp(f)) {
			return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
		} else {
			hd := alHead(f)
			if (!symbolp(hd)) {
				nsx, njt, nsp, npm, nio := xarPrescanExprLoop([]any{f}, sx, jt, sp, pm, io)
				return xarPrescanTopLoopMod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, modCtx, modPfx)
			} else {
				hn := alStr(hd)
				if (alEqual(hn, "module") && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
					mpfx := stringDowncase(alStr(alHead(alTail(f))))
					mres := xarPrescanTopLoopMod(alTail(alTail(f)), df, st, ef, sx, jt, sp, pm, io, stbl, cases, xarModCtxEmpty(mpfx), mpfx)
					return xarPrescanTopLoopMod(rem, alAt(mres, 0), alAt(mres, 1), alAt(mres, 2), alAt(mres, 3), alAt(mres, 4), alAt(mres, 5), alAt(mres, 6), alAt(mres, 8), alAt(mres, 7), cases, modCtx, modPfx)
				} else if alEqual(hn, "import") {
					return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, xarModCtxApplyImport(modCtx, f, stbl), modPfx)
				} else if alEqual(hn, "export") {
					return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
				} else if (alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")) {
					tps := func() any {
						if (pairp(alTail(f)) && alTruthy(xarFnHdrP(alHead(alTail(f))))) {
							_fs, _fr, ts := xarSplitFnHdr(alHead(alTail(f)))
							return ts
						} else {
							return nil
						}
					}()
					tpset := func() any { if (tps == nil) { return nil }; return xarTparamStrsToSet(tps, map[any]any{}) }()
					rest := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return alTail(alTail(alTail(f))) }; return nil }()
					ppreds := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return xarPrescanParamPreds(alHead(alTail(alTail(f))), nil) }; return nil }()
					hr, rty, hc, _cs, reqs, ens, decs, body := xarSplitDefunPartsEx(rest)
					_rbase, hrp, rpred := func() any { if alTruthy(hr) { return xarSplitRetRefinementTp(rty, stbl, tpset, modCtx) }; return alValues(nil, nil, nil) }()
					e0 := xarPushListRev(ppreds, xarPushListRev(reqs, xarPushListRev(ens, xarPushListRev(decs, xarPushListRev(body, nil)))))
					allE := func() any { if alTruthy(hrp) { return alCons(rpred, e0) }; return e0 }()
					nsx, njt, nsp, npm, nio := xarPrescanExprLoop(allE, sx, jt, sp, pm, io)
					return xarPrescanTopLoopMod(rem, alWrap((df + 1)), st, func() any { if alTruthy(hc) { return alWrap((ef + 1)) }; return ef }(), nsx, njt, nsp, npm, nio, stbl, cases, modCtx, modPfx)
				} else if (alEqual(hn, "type") && pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
					return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
				} else if (alEqual(hn, "defstruct") || alEqual(hn, "struct") || alEqual(hn, "data")) {
					if (pairp(alTail(f)) &&
						(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
						return xarPrescanTopLoopMod(rem, df, alWrap((st + 1)), ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
					} else {
						return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
					}
				} else {
					nsx, njt, nsp, npm, nio := xarPrescanExprLoop([]any{f}, sx, jt, sp, pm, io)
					return xarPrescanTopLoopMod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, modCtx, modPfx)
				}
			}
		}
	}
}

// Run the three-phase pre-scan (type headers, struct fields, effect/def counts) and return the
// summary stats vector.
func xarPrescanTopLoop(forms any, df any, st any, ef any, sx any, jt any, sp any, pm any, io any, stbl any, cases any) any {
	s1 := xarPrescanTypeHdrsLoop(forms, stbl, cases, nil)
	s1b := func() any { if alHas(s1, "__has_adt") { return s1 }; return alPut(s1, "__no_adt", true) }()
	s2 := xarPrescanTypeFieldsLoop(forms, s1b, map[any]any{}, nil)
	return xarPrescanTopLoopMod(forms, df, st, ef, sx, jt, sp, pm, io, s2, cases, map[any]any{}, nil)
}

// Pre-scan parsed forms using a pre-extracted raw-source declaration casing table.
func xarPrescanWithCases(forms any, cases any) any {
	return xarPrescanTopLoop(forms, 0, 0, 0, 0, 0, 0, 0, 0, map[any]any{}, cases)
}

// Pre-scan parsed forms with an empty casing table when original source text is unavailable.
func xarPrescan(forms any) any {
	return xarPrescanWithCases(forms, map[any]any{})
}

// Format non-zero effect counts (`sys-exec`, `xa-jit-call`, `spawn`, `pmap`, `io`) into a
// comma-separated banner summary.
func xarFormatEffects(stats []any) any {
	sx := alAt(stats, 3)
	jt := alAt(stats, 4)
	sp := alAt(stats, 5)
	pm := alAt(stats, 6)
	io := alVecGetOr(stats, 8, 0)
	p5 := func() any { if (io > 0) { return []any{alCat("io=", alStr(io))} }; return nil }()
	p4 := func() any { if (pm > 0) { return alCons(alCat("pmap=", alStr(pm)), p5) }; return p5 }()
	p3 := func() any { if (sp > 0) { return alCons(alCat("spawn=", alStr(sp)), p4) }; return p4 }()
	p2 := func() any { if (jt > 0) { return alCons(alCat("xa-jit-call=", alStr(jt)), p3) }; return p3 }()
	p1 := func() any { if (sx > 0) { return alCons(alCat("sys-exec=", alStr(sx)), p2) }; return p2 }()
	if (p1 == nil) {
		return nil
	} else {
		return stringJoin(p1, ", ")
	}
}

// Emit deduplicated `T = TypeVar("T")` declarations for all generic TypeVar names used in a Python rendering.
func xarRenderPyTvarNames(vs XarStrList, acc XarStrList) string {
	if (vs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		tv := alHead(vs)
		return xarRenderPyTvarNames(alTail(vs), alCons(alCat(tv, " = TypeVar(\"", tv, "\")\n"), acc))
	}
}

// Emit `T = TypeVar("T")` declarations for all generic type parameters used in a Python rendering.
func xarRenderPyTvarLines(ks XarStrList, kw map[any]any, acc XarStrList) string {
	if (ks == nil) {
		return bytesConcat(reverse(acc))
	} else {
		tv := xarPascalIdent(alHead(ks), kw)
		return xarRenderPyTvarLines(alTail(ks), kw, alCons(alCat(tv, " = TypeVar(\"", tv, "\")\n"), acc))
	}
}

// Emit the target-language file header banner (summary stats, effects, JS BigInt note, and Python
// dataclass/typing imports).
func xarRenderBanner(stats any, lang any) any {
	df := alAt(stats, 0)
	st := alAt(stats, 1)
	ef := alAt(stats, 2)
	stbl := alAt(stats, 7)
	hasGen := ((!(stbl == nil)) && alHas(stbl, "__has_generics"))
	cmt := func() any { if alEqual(lang, "py") { return "# " }; return "// " }()
	lname := func() any { if alEqual(lang, "py") { return "python" }; return lang }()
	head := alCat(cmt, "[Alien pure view (", lname, ") | ", alStr(df), " fns, ", alStr(st), " structs | ", alStr(ef), " effectful]\n")
	eff := xarFormatEffects(stats)
	effLine := func() any { if (eff == nil) { return "" }; return alCat(cmt, "effects: ", eff, "\n") }()
	intLine := func() any { if (alEqual(lang, "js") || alEqual(lang, "ts")) { return alCat(cmt, "integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;\n", cmt, "mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.\n") }; return "" }()
	pyDc := func() any { if (alEqual(lang, "py") && (st > 0)) { return "from __future__ import annotations\nfrom dataclasses import dataclass\n" }; return "" }()
	pyGen := func() any {
		if (alEqual(lang, "py") && alTruthy(hasGen)) {
			atv := alGet(stbl, "__all_tvar_names")
			vs := func() any { if (atv == nil) { return nil }; return mapKeys(atv) }()
			return alCat(func() any { if (st > 0) { return "" }; return "from __future__ import annotations\n" }(), "from typing import Generic, TypeVar\n", xarRenderPyTvarNames(vs, nil))
		} else {
			return ""
		}
	}()
	return alCat(head, effLine, intLine, pyDc, pyGen)
}

// Render Alien `nil` as `null` in JS/TS and `None` in Python/Rust.
func xarLitNil(lang any) any {
	if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return "null"
	} else {
		return "None"
	}
}

// Render Alien `t` as `True` in Python and `true` in JS/TS/Rust.
func xarLitTrue(lang any) any {
	if alEqual(lang, "py") {
		return "True"
	} else {
		return "true"
	}
}

// Render boolean false as `False` in Python and `false` in JS/TS/Rust.
func xarLitFalse(lang any) any {
	if alEqual(lang, "py") {
		return "False"
	} else {
		return "false"
	}
}

// Integer literal: exact in every target.  In JS/TS every Alien integer is a BigInt (`123n`) so arithmetic
// never silently loses precision; beyond i64 (Rust) it is rendered as a bigint(...) call.
func xarRenderIntLit(q any, lang any) any {
	if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return alCat(alStr(q), "n")
	} else if alEqual(lang, "rust") {
		if ((q > 9223372036854775807) || (q < -9223372036854775808)) {
			return alCat("bigint(\"", alStr(q), "\")")
		} else {
			return alStr(q)
		}
	} else {
		return alStr(q)
	}
}

// Identify Alien primitive heads guaranteed to yield booleans (`t`/`nil`) so `and`/`or` rendering can emit native boolean operators safely.
func xarBoolHeadP(hn any) any {
	n := alLen(hn)
	if (n == 0) {
		return nil
	} else {
		__xar_case_k := alAt(hn, 0)
		switch __xar_case_k {
		case 60:
			return (alEqual(hn, "<") || alEqual(hn, "<="))
		case 62:
			return (alEqual(hn, ">") || alEqual(hn, ">="))
		case 61:
			return alEqual(hn, "=")
		case 102:
			return (alEqual(hn, "fx<") ||
				alEqual(hn, "fx<=") ||
				alEqual(hn, "fx>") ||
				alEqual(hn, "fx>=") ||
				alEqual(hn, "fx=") ||
				alEqual(hn, "f64<") ||
				alEqual(hn, "f64>") ||
				alEqual(hn, "f64<=") ||
				alEqual(hn, "f64>=") ||
				alEqual(hn, "f64=") ||
				alEqual(hn, "f64p") ||
				alEqual(hn, "f64-vecp") ||
				alEqual(hn, "f32-vecp"))
		case 101:
			return (alEqual(hn, "eq") || alEqual(hn, "equal"))
		case 110:
			return (alEqual(hn, "null") || alEqual(hn, "not") || alEqual(hn, "numberp"))
		case 112:
			return alEqual(hn, "pairp")
		case 115:
			return (alEqual(hn, "symbolp") || alEqual(hn, "stringp"))
		case 118:
			return alEqual(hn, "vecp")
		case 109:
			return (alEqual(hn, "mapp") || alEqual(hn, "map-has"))
		case 104:
			return alEqual(hn, "has")
		case 105:
			return (alEqual(hn, "i64-vecp") || alEqual(hn, "i32-vecp"))
		case 117:
			return alEqual(hn, "u8-vecp")
		default:
			return nil
		}
	}
}

// True when EXPR statically yields t/nil only (so host truthiness is faithful).
func xarStaticBoolP(expr any, env any) any {
	if alEq(expr, true) {
		return true
	} else if (!pairp(expr)) {
		return nil
	} else if (!symbolp(alHead(expr))) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		if (!(alGet(xarEnvRmap(env), hn) == nil)) {
			return nil
		} else if alTruthy(xarStrEq2(hn, "and", "or")) {
			return alAnd(xarProperListP(alTail(expr)), func() any { return xarAllStaticBoolP(alTail(expr), env) })
		} else {
			return xarBoolHeadP(hn)
		}
	}
}

// Wrap a rendered expression in `al_truthy(...)` to enforce Alien truthiness (only `nil` is false;
// `0`, `""`, `[]` are truthy).
func xarTruthyCall(s any, lang any) any {
	return alCat("al_truthy(", s, ")")
}

// Negate a rendered boolean condition using Python `not` or JS/TS/Rust `!`.
func xarNotStr(s any, lang any) any {
	if alEqual(lang, "py") {
		return alCat("(not ", s, ")")
	} else {
		return alCat("(!", xarWrapRecv(s), ")")
	}
}

// Map logical `and`/`or` to `and`/`or` in Python and `&&`/`||` in JS/TS/Rust.
func xarCondOp(hn any, lang any) any {
	if alEqual(hn, "and") {
		if alEqual(lang, "py") {
			return "and"
		} else {
			return "&&"
		}
	} else if alEqual(lang, "py") {
		return "or"
	} else {
		return "||"
	}
}

// Render a list of operand expressions as host boolean conditions for short-circuit `and`/`or`.
func xarRenderCondList(xs any, env any, stbl any, lang any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xarRenderCondList(alTail(xs), env, stbl, lang, alCons(xarRenderCond(alHead(xs), env, stbl, lang), acc))
	}
}

func xarCmpHeadP(hn any) any {
	return (alEqual(hn, "=") ||
		alEqual(hn, "fx=") ||
		alEqual(hn, "f64=") ||
		alEqual(hn, "<") ||
		alEqual(hn, "fx<") ||
		alEqual(hn, "f64<") ||
		alEqual(hn, "<=") ||
		alEqual(hn, "fx<=") ||
		alEqual(hn, "f64<=") ||
		alEqual(hn, ">") ||
		alEqual(hn, "fx>") ||
		alEqual(hn, "f64>") ||
		alEqual(hn, ">=") ||
		alEqual(hn, "fx>=") ||
		alEqual(hn, "f64>="))
}

func xarWrapAlBool(s any, lang any) any {
	if (alEqual(lang, "py") || alTruthy(xarStrEq2(lang, "js", "ts"))) {
		return alCat("al_bool(", s, ")")
	} else {
		return s
	}
}

func xarRawBoolCallP(hn any, n any) any {
	return alOr(
		(alEqual(hn, "not") && (n == 1)),
		func() any {
			return alOr(
				(alEqual(hn, "null") && (n == 1)),
				func() any {
					return alOr(
						alAnd(xarStrEq2(hn, "map-has", "has"), func() any { return (n == 2) }),
						func() any {
							return alOr(
								((alEqual(hn, "i64-vecp") ||
										alEqual(hn, "f64-vecp") ||
										alEqual(hn, "f32-vecp") ||
										alEqual(hn, "i32-vecp") ||
										alEqual(hn, "u8-vecp")) &&
									(n == 1)),
								func() any {
									return alAnd(xarCmpHeadP(hn), func() any { return (n >= 2) })
								},
							)
						},
					)
				},
			)
		},
	)
}

func xarPyNumEqChain(vals any, acc any) any {
	if ((vals == nil) || (alTail(vals) == nil)) {
		if (acc == nil) {
			return "True"
		} else if (alTail(acc) == nil) {
			return alHead(acc)
		} else {
			return alCat("(", stringJoin(reverse(acc), " and "), ")")
		}
	} else {
		return xarPyNumEqChain(alTail(vals), alCons(alCat("al_num_eq(", alHead(vals), ", ", alHead(alTail(vals)), ")"), acc))
	}
}

// Render host-boolean primitive calls without al_bool(...) wrapper (returns nil if not such a call).
// Used directly in condition position (xar-render-cond) and wrapped with al_bool(...) in value position
// for py/js/ts so predicates return True/None (py) or true/null (js/ts) instead of False/false.
func xarRenderRawBoolCall(hn any, args any, n any, env any, stbl any, lang any) any {
	if (alEqual(hn, "not") && (n == 1)) {
		return xarNotStr(xarRenderCond(alHead(args), env, stbl, lang), lang)
	} else if (alEqual(hn, "null") && (n == 1)) {
		a0 := xarRenderExpr(alHead(args), env, stbl, lang)
		if alEqual(lang, "py") {
			return alCat("(", a0, " is None)")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat("(", a0, " === null)")
		} else {
			return alCat(xarWrapRecv(a0), ".is_none()")
		}
	} else if (alTruthy(xarStrEq2(hn, "map-has", "has")) && (n == 2)) {
		m := xarRenderExpr(alHead(args), env, stbl, lang)
		k := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		if alEqual(lang, "py") {
			return alCat("(", k, " in ", m, ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat(xarWrapRecv(m), ".has(", k, ")")
		} else {
			return alCat(xarWrapRecv(m), ".contains_key(", k, ")")
		}
	} else if ((alEqual(hn, "i64-vecp") ||
			alEqual(hn, "f64-vecp") ||
			alEqual(hn, "f32-vecp") ||
			alEqual(hn, "i32-vecp") ||
			alEqual(hn, "u8-vecp")) &&
		(n == 1)) {
		v := xarRenderExpr(alHead(args), env, stbl, lang)
		jsCtor := func() any {
			if alEqual(hn, "f64-vecp") {
				return "Float64Array"
			} else if alEqual(hn, "f32-vecp") {
				return "Float32Array"
			} else if alEqual(hn, "i32-vecp") {
				return "Int32Array"
			} else if alEqual(hn, "u8-vecp") {
				return "Uint8Array"
			} else {
				return nil
			}
		}()
		if alEqual(lang, "py") {
			return alCat("isinstance(", v, ", list)")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			if (jsCtor == nil) {
				return alCat("Array.isArray(", v, ")")
			} else {
				return alCat("(", v, " instanceof ", jsCtor, ")")
			}
		} else {
			return alCat(xarSanitizeIdent(hn, "rust", xarEnvKw(env)), "(", v, ")")
		}
	} else if ((alEqual(hn, "=") || alEqual(hn, "fx=") || alEqual(hn, "f64=")) &&
		(n >= 2) &&
		alEqual(lang, "py")) {
		return xarPyNumEqChain(xarRenderExprList(args, env, stbl, lang, nil), nil)
	} else if (alTruthy(xarCmpHeadP(hn)) && (n >= 2)) {
		return xarRenderInfixRaw(hn, args, env, stbl, lang)
	} else {
		return nil
	}
}

// Render EXPR as a host-language boolean condition with Alien truthiness.
func xarRenderCond(expr any, env any, stbl any, lang any) any {
	hn := func() any { if (pairp(expr) && symbolp(alHead(expr))) { return alStr(alHead(expr)) }; return "" }()
	local := (!(alGet(xarEnvRmap(env), hn) == nil))
	args := func() any { if pairp(expr) { return alTail(expr) }; return nil }()
	n := xarProperListLen(args)
	if ((!alTruthy(local)) && alEqual(hn, "not") && (n == 1)) {
		return xarNotStr(xarRenderCond(alHead(args), env, stbl, lang), lang)
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n >= 2)) {
		return xarFmtBinChain(xarRenderCondList(args, env, stbl, lang, nil), xarCondOp(hn, lang), xarLangUnit(lang), 96)
	} else {
		rb := func() any { if ((!alTruthy(local)) && pairp(expr) && symbolp(alHead(expr))) { return xarRenderRawBoolCall(hn, args, n, env, stbl, lang) }; return nil }()
		if (!(rb == nil)) {
			return rb
		} else {
			s := xarRenderExpr(expr, env, stbl, lang)
			if alTruthy(xarStaticBoolP(expr, env)) {
				return s
			} else {
				return xarTruthyCall(s, lang)
			}
		}
	}
}

// Return true for side-effect-free atomic expressions safe to duplicate in a conditional `or`
// expression.
func xarAtomExprP(e any) any {
	return (symbolp(e) || numberp(e) || f64p(e) || stringp(e) || (e == nil) || alEq(e, true))
}

// Check whether every operand of an `and`/`or` chain statically produces only `t`/`nil`.
func xarAllStaticBoolP(xs any, env any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xarStaticBoolP(alHead(xs), env)) {
		return xarAllStaticBoolP(alTail(xs), env)
	} else {
		return nil
	}
}

// Format a single-branch conditional expression inline when short, or across indented lines when long or multi-line.
func xarFmtCondExpr(fc string, thn string, els string, lang string) string {
	u := xarLangUnit(lang)
	inline := xarLangCase(lang, alCat("(", thn, " if ", fc, " else ", els, ")"), alCat("(", fc, " ? ", thn, " : ", els, ")"), alCat("(if ", fc, " { ", thn, " } else { ", els, " })"))
	if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
		return inline
	} else {
		return xarLangCase(lang, alCat("(\n", u, xarIndentCont(thn, u), "\n", u, "if ", xarIndentCont(fc, u), "\n", u, "else ", xarIndentCont(els, u), "\n)"), alCat("(\n", u, xarIndentCont(fc, u), "\n", u, u, "? ", xarIndentCont(thn, alCat(u, u)), "\n", u, u, ": ", xarIndentCont(els, alCat(u, u)), "\n)"), alCat("if ", xarIndentCont(fc, u), " {\n", u, xarIndentCont(thn, u), "\n} else {\n", u, xarIndentCont(els, u), "\n}"))
	}
}

// Lower value-position `and`/`or` into short-circuit ternaries or `al_or` thunks so the deciding
// operand is returned without re-evaluation.
func xarAndorValueStr(hn any, first any, restS any, firstS any, firstBool any, allBool any, env any, stbl any, lang any) any {
	if alTruthy(allBool) {
		op := xarCondOp(hn, lang)
		u := xarLangUnit(lang)
		inline := alCat("(", firstS, " ", op, " ", restS, ")")
		if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
			return inline
		} else {
			return alCat("(\n", u, xarIndentCont(firstS, u), " ", op, "\n", u, xarIndentCont(restS, u), "\n)")
		}
	} else if (alTruthy(firstBool) && alEqual(hn, "and")) {
		fc := xarRenderCond(first, env, stbl, lang)
		return xarFmtCondExpr(fc, restS, xarLitNil(lang), lang)
	} else if (alTruthy(firstBool) && alEqual(hn, "or")) {
		fc := xarRenderCond(first, env, stbl, lang)
		return xarFmtCondExpr(fc, xarLitTrue(lang), restS, lang)
	} else if alEqual(hn, "and") {
		c := xarTruthyCall(firstS, lang)
		return xarFmtCondExpr(c, restS, xarLitNil(lang), lang)
	} else if alTruthy(xarAtomExprP(first)) {
		c := xarTruthyCall(firstS, lang)
		return xarFmtCondExpr(c, firstS, restS, lang)
	} else {
		u := xarLangUnit(lang)
		inline := xarLangCase(lang, alCat("al_or(", firstS, ", lambda: ", restS, ")"), alCat("al_or(", firstS, ", () => ", restS, ")"), alCat("al_or(", firstS, ", || ", restS, ")"))
		if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
			return inline
		} else {
			return xarLangCase(lang, alCat("al_or(\n", u, xarIndentCont(firstS, u), ",\n", u, "lambda: ", xarIndentCont(restS, u), "\n)"), alCat("al_or(\n", u, xarIndentCont(firstS, u), ",\n", u, "() => ", xarIndentCont(restS, u), "\n)"), alCat("al_or(\n", u, xarIndentCont(firstS, u), ",\n", u, "|| ", xarIndentCont(restS, u), "\n)"))
		}
	}
}

// `and` / `or` in value position: Alien returns the deciding operand, nil is the only false.
func xarRenderAndorTail(hn any, args any, env any, stbl any, lang any) (any, any) {
	first := alHead(args)
	rest := alTail(args)
	if (rest == nil) {
		return xarRenderExpr(first, env, stbl, lang), xarStaticBoolP(first, env)
	} else {
		firstS := xarRenderExpr(first, env, stbl, lang)
		firstBool := xarStaticBoolP(first, env)
		restS, restBool := xarRenderAndorTail(hn, rest, env, stbl, lang)
		allBool := alAnd(firstBool, func() any { return restBool })
		return xarAndorValueStr(hn, first, restS, firstS, firstBool, allBool, env, stbl, lang), allBool
	}
}

// Render Alien `and`/`or` forms preserving short-circuiting and value-returning semantics for 0, 1, and multi-argument calls.
func xarRenderAndor(hn any, args any, env any, stbl any, lang any) any {
	n := xarProperListLen(args)
	if (n == 0) {
		if alEqual(hn, "and") {
			return xarLitTrue(lang)
		} else {
			return xarLitNil(lang)
		}
	} else if (n == 1) {
		return xarRenderExpr(alHead(args), env, stbl, lang)
	} else {
		s, _b := xarRenderAndorTail(hn, args, env, stbl, lang)
		return s
	}
}

// Wrap a rendered integer expression to the 61-bit fixnum range.
func xarFxWrap(s any) any {
	return alCat("al_wrap(", s, ")")
}

// Identify fixnum arithmetic/shift ops (`fx+`, `fx-`, `fx*`, `fx/`, `fxshl`) whose result must wrap
// to signed 61-bit range.
func xarFxWrapOpP(hn any) any {
	return (alEqual(hn, "fx+") ||
		alEqual(hn, "fx-") ||
		alEqual(hn, "fx*") ||
		alEqual(hn, "fx/") ||
		alEqual(hn, "fxshl"))
}

// Master list of `al_*` semantics helpers and `sym` whose calls trigger conditional prelude emission
// and identifier reservation.
func xarHelperNames() any {
	return []any{
		"al_truthy",
		"al_bool",
		"al_num_eq",
		"al_or",
		"al_eq",
		"al_equal",
		"al_at",
		"al_vec_ref",
		"al_map_get_or",
		"al_vec_get_or",
		"al_list_head_or",
		"al_div",
		"al_mod",
		"al_wrap",
		"al_len",
		"al_sub",
		"al_bytes",
		"al_int",
		"al_idx",
		"sym",
	}
}

// Scan rendered output for `<helper>(` occurrences to emit only the prelude helpers actually
// referenced.
func xarHelpersUsedLoop(hs any, body any, acc any) any {
	if (hs == nil) {
		return reverse(acc)
	} else {
		return xarHelpersUsedLoop(alTail(hs), body, func() any { if alTruthy(xarStrContainsP(body, alCat(alHead(hs), "("))) { return alCons(alHead(hs), acc) }; return acc }())
	}
}

// Emit Python implementations of the referenced `al_*` and `sym` helpers preserving Alien truthiness,
// byte strings, and 61-bit wrap.
func xarPreludePy(used any) any {
	return alCat(func() any { if alHas(used, "sym") { return alCat("class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)\n", "    __slots__ = (\"name\",)\n", "    def __init__(self, name): self.name = name\n", "    def __repr__(self): return self.name\n", "_al_syms = {}\n", "def sym(s): return _al_syms.setdefault(s, _AlSym(s))\n") }; return "" }(), func() any { if alHas(used, "al_truthy") { return "def al_truthy(x): return x is not None and x is not False  # only nil is false (0, \"\", [] are true)\n" }; return "" }(), func() any { if alHas(used, "al_bool") { return "def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)\n" }; return "" }(), func() any { if alHas(used, "al_num_eq") { return "def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)\n" }; return "" }(), func() any { if alHas(used, "al_or") { return "def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand\n" }; return "" }(), func() any { if alHas(used, "al_eq") { return alCat("def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None\n", "    if a is b: return True\n", "    if (a is None or a is False) and (b is None or b is False): return True\n", "    return True if (type(a) is int and type(b) is int and a == b) else None\n") }; return "" }(), func() any { if alHas(used, "al_equal") { return alCat("def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None\n", "    if a is b: return True\n", "    if (a is None or a is False) and (b is None or b is False): return True\n", "    if type(a) is not type(b): return None\n", "    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None\n", "    if isinstance(a, dict):\n", "        if len(a) != len(b): return None\n", "        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}\n", "        for k, v in a.items():\n", "            hit = bm.get((type(k), k))\n", "            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None\n", "        return True\n", "    if hasattr(a, \"__dataclass_fields__\"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None\n", "    return True if a == b else None\n") }; return "" }(), func() any { if alHas(used, "al_div") { return alCat("def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error\n", "    if type(a) is int and type(b) is int: return a // b\n", "    if type(a) is float and type(b) is float:\n", "        if b == 0.0:\n", "            if a == 0.0 or a != a: return float(\"nan\")\n", "            return float(\"-inf\") if ((a < 0.0) != (str(b) == \"-0.0\")) else float(\"inf\")\n", "        return a / b\n", "    raise TypeError(\"Cannot mix integer and float operands\")\n") }; return "" }(), func() any { if alHas(used, "al_int") { return alCat("def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n", "    if type(x) is int: return x\n", "    if type(x) is float:\n", "        if x != x or x == float(\"inf\") or x == float(\"-inf\"): raise ValueError(\"int of a non-finite float\")\n", "        return int(x)\n", "    if type(x) is str:\n", "        i, n = 0, len(x)\n", "        while i < n and x[i] in \" \\t\\n\\r\": i += 1\n", "        j = i + 1 if i < n and x[i] in \"+-\" else i\n", "        k = j\n", "        while k < n and \"0\" <= x[k] <= \"9\": k += 1\n", "        return int(x[i:k]) if k > j else 0\n", "    raise TypeError(\"int: unsupported operand\")\n") }; return "" }(), func() any { if alHas(used, "al_at") { return alCat("def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n", "    if v is None: return None\n", "    return v.encode(\"utf-8\", \"surrogateescape\")[i] if isinstance(v, str) else v[i]\n") }; return "" }(), func() any { if alHas(used, "al_len") { return alCat("def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count\n", "    return len(v.encode(\"utf-8\", \"surrogateescape\")) if isinstance(v, str) else len(v)\n") }; return "" }(), func() any { if alHas(used, "al_sub") { return alCat("def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes\n", "    if not isinstance(s, str): return s[i:j]\n", "    return s.encode(\"utf-8\", \"surrogateescape\")[i:j].decode(\"utf-8\", \"surrogateescape\")\n") }; return "" }(), func() any { if alHas(used, "al_vec_ref") { return "def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error\n" }; return "" }(), func() any { if alHas(used, "al_map_get_or") { return alCat("def al_map_get_or(m, k, d):  # preserves nil values when key is present\n", "    if not isinstance(m, dict): raise TypeError(\"map-get-or: expected map\")\n", "    return m[k] if k in m else d\n") }; return "" }(), func() any { if alHas(used, "al_vec_get_or") { return alCat("def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default\n", "    if not isinstance(v, list): raise TypeError(\"vec-get-or: expected vec\")\n", "    if type(i) is not int: raise TypeError(\"index must be an integer\")\n", "    k = i + len(v) if i < 0 else i\n", "    return v[k] if 0 <= k < len(v) else d\n") }; return "" }(), func() any { if alHas(used, "al_list_head_or") { return alCat("def al_list_head_or(xs, d):  # head of list or default when empty\n", "    if xs is None: return d\n", "    if not isinstance(xs, (list, tuple)): raise TypeError(\"list-head-or: expected list\")\n", "    return d if len(xs) == 0 else xs[0]\n") }; return "" }(), func() any { if alHas(used, "al_wrap") { return "def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits\n" }; return "" }())
}

// Emit JS or TypeScript implementations of the referenced `al_*` and `sym` helpers (BigInt
// arithmetic, UTF-8 byte strings, structural `equal`).
func xarPreludeJs(used any, ts any) any {
	a := func() any { if alTruthy(ts) { return ": any" }; return "" }()
	r := func() any { if alTruthy(ts) { return ": any" }; return "" }()
	return alCat(func() any { if alHas(used, "sym") { return alCat("const sym = (s", func() any { if alTruthy(ts) { return ": string" }; return "" }(), ")", func() any { if alTruthy(ts) { return ": symbol" }; return "" }(), " => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name\n") }; return "" }(), func() any { if alHas(used, "al_truthy") { return alCat("const al_truthy = (x", a, ") => x !== null && x !== undefined && x !== false; // only nil is false (0, \"\", [] are true)\n") }; return "" }(), func() any { if alHas(used, "al_bool") { return alCat("const al_bool = (x", a, ")", r, " => (x ? true : null); // Alien predicates return true or null (nil)\n") }; return "" }(), func() any { if alHas(used, "al_or") { return alCat("const al_or = (a", a, ", b", a, ") => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand\n") }; return "" }(), func() any { if alHas(used, "al_eq") { return alCat("const al_eq = (a", a, ", b", a, ")", r, " => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)\n") }; return "" }(), func() any { if alHas(used, "al_equal") { return alCat("function al_equal(a", a, ", b", a, ")", r, " { // equal: structural; returns true or null\n", "  if (a === b) return true;\n", "  if (Array.isArray(a) !== Array.isArray(b)) return null;\n", "  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;\n", "  if (a && b && typeof a === \"object\" && typeof b === \"object\") {\n", "    if (a.constructor !== b.constructor) return null;\n", "    const ka = Object.keys(a), kb = Object.keys(b);\n", "    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;\n", "  }\n", "  return null;\n", "}\n") }; return "" }(), func() any { if (alHas(used, "al_at") || alHas(used, "al_len") || alHas(used, "al_sub")) { return alCat("function al_bytes(s", a, ")", r, " { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF\n", "  const out", func() any { if alTruthy(ts) { return ": number[]" }; return "" }(), " = [];\n", "  for (const ch of s) {\n", "    const c = ch.codePointAt(0)", func() any { if alTruthy(ts) { return "!" }; return "" }(), ";\n", "    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);\n", "    else for (const b of new TextEncoder().encode(ch)) out.push(b);\n", "  }\n", "  return Uint8Array.from(out);\n", "}\n") }; return "" }(), func() any {
		if (alHas(used, "al_idx") ||
			alHas(used, "al_at") ||
			alHas(used, "al_sub") ||
			alHas(used, "al_vec_ref") ||
			alHas(used, "al_vec_get_or")) {
			return alCat("function al_idx(i", a, ")", func() any { if alTruthy(ts) { return ": number" }; return "" }(), " { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien\n", "  if (typeof i !== \"bigint\") throw new TypeError(\"index must be an integer\");\n", "  return Number(i);\n", "}\n")
		} else {
			return ""
		}
	}(), func() any { if alHas(used, "al_at") { return alCat("function al_at(v", a, ", i", a, ")", r, " { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n", "  if (v === null) return null;\n", "  const b = typeof v === \"string\" ? al_bytes(v) : v; // strings are byte strings (UTF-8)\n", "  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);\n", "  if (k < 0 || k >= b.length) throw new Error(\"Index out of bounds\");\n", "  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_len") { return alCat("function al_len(v", a, ")", r, " { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)\n", "  return BigInt(typeof v === \"string\" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_sub") { return alCat("function al_sub(s", a, ", i", a, ", j", a, ")", r, " { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)\n", "  if (typeof s !== \"string\") return s.slice(al_idx(i), al_idx(j));\n", "  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_vec_ref") { return alCat("function al_vec_ref(v", a, ", i", a, ")", r, " { // negative i counts from the end; out of range is an error\n", "  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);\n", "  if (k < 0 || k >= v.length) throw new Error(\"Index out of bounds\");\n", "  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_map_get_or") { return alCat("function al_map_get_or(m", a, ", k", a, ", d", a, ")", r, " { // preserves nil values when key is present\n", "  if (!(m instanceof Map)) throw new TypeError(\"map-get-or: expected map\");\n", "  return m.has(k) ? m.get(k) : d;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_vec_get_or") { return alCat("function al_vec_get_or(v", a, ", i", a, ", d", a, ")", r, " { // negative i counts from the end; out of range returns default\n", "  if (!Array.isArray(v)) throw new TypeError(\"vec-get-or: expected vec\");\n", "  const idx = al_idx(i);\n", "  const k = idx < 0 ? v.length + idx : idx;\n", "  return (k >= 0 && k < v.length) ? v[k] : d;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_list_head_or") { return alCat("function al_list_head_or(xs", a, ", d", a, ")", r, " { // head of list or default\n", "  if (xs === null || xs === undefined) return d;\n", "  if (!Array.isArray(xs)) throw new TypeError(\"list-head-or: expected list\");\n", "  return xs.length === 0 ? d : xs[0];\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_int") { return alCat("function al_int(x", a, ")", r, " { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n", "  if (typeof x === \"bigint\") return x;\n", "  if (typeof x === \"number\") { if (!Number.isFinite(x)) throw new RangeError(\"int of a non-finite float\"); return BigInt(Math.trunc(x)); }\n", "  if (typeof x === \"string\") { const m = /^[ \\t\\n\\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }\n", "  throw new TypeError(\"int: unsupported operand\");\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_div") { return alCat("function al_div(a", a, ", b", a, ")", r, " { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error\n", "  if (typeof a === \"bigint\" && typeof b === \"bigint\") {\n", "    if (b === 0n) throw new Error(\"division by zero\");\n", "    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;\n", "  }\n", "  if (typeof a === \"number\" && typeof b === \"number\") return a / b;\n", "  throw new TypeError(\"Cannot mix integer and float operands\");\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_mod") { return alCat("function al_mod(a", a, ", b", a, ")", r, " { // integer floored modulo: result has the sign of b\n", "  if (typeof a !== \"bigint\" || typeof b !== \"bigint\") throw new TypeError(\"mod expects integer operands\");\n", "  if (b === 0n) throw new Error(\"division by zero\");\n", "  const m = a % b;\n", "  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;\n", "}\n") }; return "" }(), func() any { if alHas(used, "al_wrap") { return alCat("const al_wrap = (x", a, ")", r, " => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)\n") }; return "" }())
}

// Emit Rust semantics comments and `al_div`/`al_mod`/`al_wrap` helpers for any `al_*` calls present
// in the view.
func xarPreludeRust(used any) any {
	return alCat(func() any {
		if (alHas(used, "al_truthy") ||
			alHas(used, "al_or") ||
			alHas(used, "al_eq") ||
			alHas(used, "al_equal") ||
			alHas(used, "al_at") ||
			alHas(used, "al_vec_ref") ||
			alHas(used, "al_map_get_or") ||
			alHas(used, "al_vec_get_or") ||
			alHas(used, "al_list_head_or")) {
			return alCat("// al_truthy(v): false only for nil (0, \"\", empty vec are true); al_or(a, f): first non-nil\n", "// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end\n", "// al_vec_ref(v, i): negative i counts from the end, out of range is an error\n", "// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default\n")
		} else {
			return ""
		}
	}(), func() any { if alHas(used, "al_div") { return "fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored\n" }; return "" }(), func() any { if alHas(used, "al_mod") { return "fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored\n" }; return "" }(), func() any { if alHas(used, "al_wrap") { return "fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits\n" }; return "" }())
}

// Definitions for exactly the al_* helpers that BODY calls (empty when none).
// Remove a specific helper name from a used-helper list (used to omit `sym` from Rust preludes).
func xarDropName(xs any, n any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), n) {
		return xarDropName(alTail(xs), n)
	} else {
		return alCons(alHead(xs), xarDropName(alTail(xs), n))
	}
}

// Emit the minimal prelude block defining every `al_*`/`sym` helper called in the rendered body,
// including transitive dependencies.
func xarRenderPrelude(body any, lang any) any {
	names0 := xarHelpersUsedLoop(xarHelperNames(), body, nil)
	names := func() any { if alEqual(lang, "rust") { return xarDropName(names0, "sym") }; return names0 }()
	if (names == nil) {
		return ""
	} else {
		nset := xarListToSet(names)
		used0 := func() any { if alHas(nset, "al_or") { return alPut(nset, "al_truthy", true) }; return nset }()
		used := func() any {
			if (alHas(used0, "al_at") ||
				alHas(used0, "al_sub") ||
				alHas(used0, "al_vec_ref") ||
				alHas(used0, "al_vec_get_or")) {
				return alPut(used0, "al_idx", true)
			} else {
				return used0
			}
		}()
		cmt := func() any { if alEqual(lang, "py") { return "# " }; return "// " }()
		code := func() any {
			if alEqual(lang, "py") {
				return xarPreludePy(used)
			} else if alEqual(lang, "js") {
				return xarPreludeJs(used, nil)
			} else if alEqual(lang, "ts") {
				return xarPreludeJs(used, true)
			} else {
				return xarPreludeRust(used)
			}
		}()
		return alCat(cmt, "Alien semantics helpers used below\n", code)
	}
}

// Parenthesize negative literals or unbracketed compound expressions before attaching method/indexing
// suffixes.
func xarWrapRecv(s any) any {
	n := alLen(s)
	if (n == 0) {
		return "()"
	} else {
		c0 := alAt(s, 0)
		c1 := alAt(s, -1)
		if ((c0 == 45) ||
			(alTruthy(xarStrContainsP(s, " ")) &&
				(!((c0 == 40) && (c1 == 41))) &&
				(!((c0 == 91) && (c1 == 93))))) {
			return alCat("(", s, ")")
		} else {
			return s
		}
	}
}

// Host literal for an f64: finite values print as their shortest round-trip text; +-inf (an overflowing literal such
// as 1e999) and NaN have no bare-text form in any target language.
func xarF64Lit(x any, lang any) any {
	t0 := alStr(x)
	if (!(x == x)) {
		if alEqual(lang, "py") {
			return "float('nan')"
		} else if alEqual(lang, "rust") {
			return "f64::NAN"
		} else {
			return "NaN"
		}
	} else if alEqual(t0, "inf") {
		if alEqual(lang, "py") {
			return "float('inf')"
		} else if alEqual(lang, "rust") {
			return "f64::INFINITY"
		} else {
			return "Infinity"
		}
	} else if alEqual(t0, "-inf") {
		if alEqual(lang, "py") {
			return "(-float('inf'))"
		} else if alEqual(lang, "rust") {
			return "f64::NEG_INFINITY"
		} else {
			return "(-Infinity)"
		}
	} else {
		return t0
	}
}

// Render an integer or f64 literal using BigInt `n` suffixes in JS/TS and finite/NaN/Inf host syntax
// for floats.
func xarNumLit(x any, lang any) any {
	if f64p(x) {
		return xarF64Lit(x, lang)
	} else if (alEqual(lang, "js") || alEqual(lang, "ts")) {
		return xarRenderIntLit(x, lang)
	} else {
		return alStr(x)
	}
}

// Return true only for finite `f64` values (excluding NaN, `inf`, and `-inf`) that are valid in
// native match/case patterns.
func xarFiniteF64P(x any) any {
	return alAnd(
		f64p(x),
		func() any {
			return alAnd(
				(x == x),
				func() any {
					return func() any {
						s := alStr(x)
						return ((!(alEqual(s, "inf"))) && (!(alEqual(s, "-inf"))))
					}()
				},
			)
		},
	)
}

// Render a quoted proper list as a host list/vec literal, or fold an improper dotted tail into nested
// `cons(...)` calls.
func xarRenderQuoteList(xs any, lang any, acc any) any {
	if (xs == nil) {
		items := reverse(acc)
		return xarFmtDelim(func() any { if alEqual(lang, "rust") { return "vec![" }; return "[" }(), "]", items, xarLangUnit(lang), nil, 100)
	} else if (pairp(xs) && (!(symbolp(alHead(xs)) && alEq(alHead(xs), alSym("__xa_vec_lit"))))) {
		return xarRenderQuoteList(alTail(xs), lang, alCons(xarRenderQuote(alHead(xs), lang), acc))
	} else {
		rhead := xarRenderQuote(xs, lang)
		rrev := acc
		return xarFoldConsPair(rrev, rhead)
	}
}

// Fold reversed leading elements of a dotted pair onto a rendered tail string via nested `cons(head,
// tail)`.
func xarFoldConsPair(ritems any, tailStr any) any {
	if (ritems == nil) {
		return tailStr
	} else {
		return xarFoldConsPair(alTail(ritems), alCat("cons(", alHead(ritems), ", ", tailStr, ")"))
	}
}

// Render any quoted Alien datum (nil, bool, int, float, string, interned `sym(...)`, vector, list, or
// dotted pair) into host syntax.
func xarRenderQuote(q any, lang any) any {
	if (q == nil) {
		return xarLitNil(lang)
	} else if alEq(q, true) {
		return xarLitTrue(lang)
	} else if numberp(q) {
		return xarRenderIntLit(q, lang)
	} else if f64p(q) {
		return xarF64Lit(q, lang)
	} else if stringp(q) {
		return xarEscapeStr(q)
	} else if symbolp(q) {
		return alCat("sym(", xarEscapeStr(alStr(q)), ")")
	} else if vecp(q) {
		return xarRenderQuoteList(xarVecToList(q), lang, nil)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return xarRenderQuoteList(alTail(q), lang, nil)
		} else {
			return xarRenderQuoteList(q, lang, nil)
		}
	} else {
		return xarEscapeStr(formatSexp(q))
	}
}

// Render a quasiquoted list into host list/vec syntax, expanding top-level splices as `*expr`/`...expr`
// in Py/JS/TS or `unquote_splicing(expr)` in Rust and improper tails via `cons(...)`.
func xarRenderQqList(xs any, env any, stbl any, lang any, depth any, proper any, acc any) any {
	if (xs == nil) {
		inner := stringJoin(reverse(acc), ", ")
		if alEqual(lang, "rust") {
			return alCat("vec![", inner, "]")
		} else {
			return alCat("[", inner, "]")
		}
	} else if (pairp(xs) && (!(symbolp(alHead(xs)) && alEq(alHead(xs), alSym("__xa_vec_lit"))))) {
		it := alHead(xs)
		el := func() any {
			if ((depth == 1) &&
				alTruthy(proper) &&
				pairp(it) &&
				symbolp(alHead(it)) &&
				alEq(alHead(it), alSym("unquote-splicing")) &&
				pairp(alTail(it))) {
				es := xarRenderExpr(alHead(alTail(it)), env, stbl, lang)
				if alEqual(lang, "py") {
					return alCat("*", xarWrapRecv(es))
				} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
					return alCat("...", xarWrapRecv(es))
				} else {
					return alCat("unquote_splicing(", es, ")")
				}
			} else {
				return xarRenderQq(it, env, stbl, lang, depth)
			}
		}()
		return xarRenderQqList(alTail(xs), env, stbl, lang, depth, proper, alCons(el, acc))
	} else {
		return xarFoldConsPair(acc, xarRenderQq(xs, env, stbl, lang, depth))
	}
}

// Render a quasiquoted template while tracking nesting depth so `unquote`/`unquote-splicing` evaluate
// only at depth 1 and quoted data never gets misparsed as host code.
func xarRenderQq(q any, env any, stbl any, lang any, depth any) any {
	if ((q == nil) || alEq(q, true) || numberp(q) || f64p(q) || stringp(q) || symbolp(q)) {
		return xarRenderQuote(q, lang)
	} else if vecp(q) {
		return xarRenderQqList(xarVecToList(q), env, stbl, lang, depth, true, nil)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote")) && pairp(alTail(q))) {
			if (depth == 1) {
				return xarRenderExpr(alHead(alTail(q)), env, stbl, lang)
			} else {
				inner := xarRenderQq(alHead(alTail(q)), env, stbl, lang, alWrap((depth - 1)))
				if alEqual(lang, "rust") {
					return alCat("vec![sym(\"unquote\"), ", inner, "]")
				} else {
					return alCat("[sym(\"unquote\"), ", inner, "]")
				}
			}
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote-splicing")) && pairp(alTail(q))) {
			if (depth == 1) {
				return alCat("unquote_splicing(", xarRenderExpr(alHead(alTail(q)), env, stbl, lang), ")")
			} else {
				inner := xarRenderQq(alHead(alTail(q)), env, stbl, lang, alWrap((depth - 1)))
				if alEqual(lang, "rust") {
					return alCat("vec![sym(\"unquote-splicing\"), ", inner, "]")
				} else {
					return alCat("[sym(\"unquote-splicing\"), ", inner, "]")
				}
			}
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("quasiquote")) && pairp(alTail(q))) {
			inner := xarRenderQq(alHead(alTail(q)), env, stbl, lang, alWrap((depth + 1)))
			if alEqual(lang, "rust") {
				return alCat("vec![sym(\"quasiquote\"), ", inner, "]")
			} else {
				return alCat("[sym(\"quasiquote\"), ", inner, "]")
			}
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return xarRenderQqList(alTail(q), env, stbl, lang, depth, xarProperListP(alTail(q)), nil)
		} else {
			return xarRenderQqList(q, env, stbl, lang, depth, xarProperListP(q), nil)
		}
	} else {
		return xarEscapeStr(formatSexp(q))
	}
}

// Render a list of argument expressions into host syntax strings in evaluation order.
func xarRenderExprList(xs any, env any, stbl any, lang any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarRenderExprList(alTail(xs), env, stbl, lang, alCons(xarRenderExpr(alHead(xs), env, stbl, lang), acc))
	} else {
		return reverse(alCons(xarRenderExpr(xs, env, stbl, lang), acc))
	}
}

// Map arithmetic, bitwise, comparison, and boolean builtins to their target-language infix operator
// token.
func xarInfixOp(hn any, lang any) any {
	if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
		return "+"
	} else if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
		return "-"
	} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
		return "*"
	} else if alTruthy(xarStrEq2(hn, "/", "fx/")) {
		if alEqual(lang, "py") {
			return "//"
		} else {
			return "/"
		}
	} else if alEqual(hn, "f64/") {
		return "/"
	} else if alTruthy(xarStrEq2(hn, "mod", "fxmod")) {
		return "%"
	} else if alEqual(hn, "fxand") {
		return "&"
	} else if alEqual(hn, "fxor") {
		return "|"
	} else if alEqual(hn, "fxxor") {
		return "^"
	} else if alEqual(hn, "fxshl") {
		return "<<"
	} else if alEqual(hn, "fxshr") {
		return ">>"
	} else if (alEqual(hn, "<") || alEqual(hn, "fx<") || alEqual(hn, "f64<")) {
		return "<"
	} else if (alEqual(hn, "<=") || alEqual(hn, "fx<=") || alEqual(hn, "f64<=")) {
		return "<="
	} else if (alEqual(hn, ">") || alEqual(hn, "fx>") || alEqual(hn, "f64>")) {
		return ">"
	} else if (alEqual(hn, ">=") || alEqual(hn, "fx>=") || alEqual(hn, "f64>=")) {
		return ">="
	} else if (alEqual(hn, "=") ||
		alEqual(hn, "fx=") ||
		alEqual(hn, "f64=") ||
		alEqual(hn, "eq") ||
		alEqual(hn, "equal")) {
		if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return "==="
		} else {
			return "=="
		}
	} else if alEqual(hn, "and") {
		if alEqual(lang, "py") {
			return "and"
		} else {
			return "&&"
		}
	} else if alEqual(hn, "or") {
		if alEqual(lang, "py") {
			return "or"
		} else {
			return "||"
		}
	} else {
		return nil
	}
}

// Render an infix operator expression and apply 61-bit `al_wrap` when the head is a wrapping fixnum
// op.
func xarRenderInfix(hn any, args any, env any, stbl any, lang any) any {
	s := xarRenderInfixRaw(hn, args, env, stbl, lang)
	if (alTruthy(xarFxWrapOpP(hn)) && (xarProperListLen(args) >= 1)) {
		return xarFxWrap(s)
	} else {
		return s
	}
}

// Left-fold a floored helper call: (/ a b c) -> al_div(al_div(a, b), c)
func xarRenderHelperFold(fn any, vals any, acc any) any {
	if (vals == nil) {
		return acc
	} else {
		return xarRenderHelperFold(fn, alTail(vals), alCat(fn, "(", acc, ", ", alHead(vals), ")"))
	}
}

// Render 0-ary identity, unary negation/pass-through, or n-ary parenthesized infix chains for
// operator builtins.
func xarRenderInfixRaw(hn any, args any, env any, stbl any, lang any) any {
	op := xarInfixOp(hn, lang)
	n := xarProperListLen(args)
	if (n == 0) {
		if alTruthy(xarStrEq2(hn, "+", "fx+")) {
			return xarRenderIntLit(0, lang)
		} else if alEqual(hn, "f64+") {
			return "0.0"
		} else if alTruthy(xarStrEq2(hn, "*", "fx*")) {
			return xarRenderIntLit(1, lang)
		} else if alEqual(hn, "f64*") {
			return "1.0"
		} else if alEqual(hn, "and") {
			return xarLitTrue(lang)
		} else if alEqual(hn, "or") {
			return xarLitNil(lang)
		} else {
			return alCat(xarSanitizeIdent(hn, lang, xarEnvKw(env)), "()")
		}
	} else if (n == 1) {
		a0 := xarRenderExpr(alHead(args), env, stbl, lang)
		if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
			return alCat("(-", xarWrapRecv(a0), ")")
		} else if (alEqual(hn, "+") ||
			alEqual(hn, "fx+") ||
			alEqual(hn, "f64+") ||
			alEqual(hn, "*") ||
			alEqual(hn, "fx*") ||
			alEqual(hn, "f64*") ||
			alEqual(hn, "and") ||
			alEqual(hn, "or")) {
			return a0
		} else {
			return alCat(xarSanitizeIdent(hn, lang, xarEnvKw(env)), "(", a0, ")")
		}
	} else if (alTruthy(xarStrEq2(hn, "fxshl", "fxshr")) && (n == 2)) {
		a0 := xarRenderExpr(alHead(args), env, stbl, lang)
		a1Ast := alHead(alTail(args))
		a1 := xarRenderExpr(a1Ast, env, stbl, lang)
		rhs := func() any { if (numberp(a1Ast) && (a1Ast >= 0) && (a1Ast <= 63)) { return a1 }; return alCat("(", a1, " & ", xarRenderIntLit(63, lang), ")") }()
		return alCat("(", a0, " ", op, " ", rhs, ")")
	} else {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return alCat("(", stringJoin(vals, alCat(" ", op, " ")), ")")
	}
}

// Lower a value-position `(cond ...)` into nested host ternary/if-expressions with Alien truthiness.
func xarRenderCondExprLoop(clauses any, env any, stbl any, lang any) any {
	if (clauses == nil) {
		return xarLitNil(lang)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderCondExprLoop(rem, env, stbl, lang)
		} else {
			test := alHead(cl)
			body := alTail(cl)
			bexpr := func() any {
				if (body == nil) {
					return xarRenderExpr(test, env, stbl, lang)
				} else if (alTail(body) == nil) {
					return xarRenderExpr(alHead(body), env, stbl, lang)
				} else {
					return xarRenderPrognExpr(body, env, stbl, lang)
				}
			}()
			if (alEq(test, true) ||
				(pairp(test) && alEq(alHead(test), alSym("quote")) && alEq(alHead(alTail(test)), true))) {
				return bexpr
			} else {
				tc := xarRenderCond(test, env, stbl, lang)
				restE := xarRenderCondExprLoop(rem, env, stbl, lang)
				return xarLangCase(lang, alCat("(", bexpr, " if ", tc, " else ", restE, ")"), alCat("(", tc, " ? ", bexpr, " : ", restE, ")"), alCat("(if ", tc, " { ", bexpr, " } else { ", restE, " })"))
			}
		}
	}
}

// Lower a value-position `(progn ...)` into a Python tuple-slice `(...)[-1]`, JS IIFE, or Rust block
// expression.
func xarRenderPrognExpr(exprs any, env any, stbl any, lang any) any {
	if (exprs == nil) {
		return xarLitNil(lang)
	} else if (alTail(exprs) == nil) {
		return xarRenderExpr(alHead(exprs), env, stbl, lang)
	} else {
		return xarLangCase(lang, func() any {
			vals := xarRenderExprList(exprs, env, stbl, lang, nil)
			return alCat("(", stringJoin(vals, ", "), ")[-1]")
		}(), func() any {
			bstr := xarRenderStmts(exprs, "ret", 1, env, stbl, lang, nil)
			return alCat("(() => {\n", bstr, "})()")
		}(), func() any {
			bstr := xarRenderStmts(exprs, "ret", 1, env, stbl, lang, nil)
			return alCat("{\n", bstr, "}")
		}())
	}
}

// Allocate unique Python lambda parameter names for `mv-let`/`bind` targets so duplicate binders stay
// valid Python.
func xarPyBindUnique(syms any, env any, lang any, acc any) (any, any) {
	if (syms == nil) {
		return reverse(acc), env
	} else {
		sym, _ht, _ty := xarSplitLetLhs(alHead(syms))
		nm, env2 := xarEnvAllocWild(sym, env, lang, true)
		return xarPyBindUnique(alTail(syms), env2, lang, alCons(nm, acc))
	}
}

// Evaluate `let` RHS expressions against the outer scope while allocating fresh Python lambda
// parameters for parallel binding.
func xarPyLetExprPrep(bnds any, outerEnv any, env any, stbl any, accPs any, accAs any) (any, any, any) {
	if (bnds == nil) {
		return reverse(accPs), reverse(accAs), env
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr := xarRenderExpr(rhs, outerEnv, stbl, "py")
		sym, _ht, _ty := xarSplitLetLhs(lhs)
		nm, env2 := xarEnvAllocWild(sym, env, "py", true)
		return xarPyLetExprPrep(alTail(bnds), outerEnv, env2, stbl, alCons(nm, accPs), alCons(rstr, accAs))
	}
}

// Format an immediately invoked Python lambda inline when short, or across indented lines when long.
func xarPyFmtIifeLambda(psS string, bodyS string, argS string) string {
	inline := alCat("(lambda ", psS, ": ", bodyS, ")(", argS, ")")
	if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
		return inline
	} else {
		return alCat("(\n    lambda ", psS, ":\n        ", xarIndentCont(bodyS, "        "), "\n)(", xarIndentCont(argS, "    "), ")")
	}
}

// Lower expression-position `(let ...)` in Python to an immediately invoked lambda preserving
// parallel binding semantics.
func xarPyLetExpr(bnds any, body any, env any, stbl any) any {
	if (!alTruthy(xarProperListP(bnds))) {
		return xarRenderPrognExpr(body, env, stbl, "py")
	} else if (bnds == nil) {
		return xarRenderPrognExpr(body, env, stbl, "py")
	} else {
		ps, as, env2 := xarPyLetExprPrep(bnds, env, env, stbl, nil, nil)
		bstr := xarRenderPrognExpr(body, env2, stbl, "py")
		return xarPyFmtIifeLambda(stringJoin(ps, ", "), bstr, stringJoin(as, ", "))
	}
}

// Lower expression-position `(let* ...)` in Python to nested immediately invoked lambdas preserving
// sequential scoping.
func xarPyLetstarExpr(bnds any, body any, env any, stbl any) any {
	if ((bnds == nil) || (!pairp(bnds))) {
		return xarRenderPrognExpr(body, env, stbl, "py")
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr := xarRenderExpr(rhs, env, stbl, "py")
		sym, _ht, _ty := xarSplitLetLhs(lhs)
		nm, env2 := xarEnvAllocWild(sym, env, "py", true)
		inner := xarPyLetstarExpr(alTail(bnds), body, env2, stbl)
		return xarPyFmtIifeLambda(nm, inner, rstr)
	}
}

// Lower expression-position `(mv-let ...)`/`(bind ...)` in Python via starred tuple unpacking into a
// lambda.
func xarPyMvletExpr(vars any, prod any, body any, env any, stbl any) any {
	pstr := xarRenderExpr(prod, env, stbl, "py")
	if ((vars == nil) || (!alTruthy(xarProperListP(vars)))) {
		return alCat("(", pstr, ", ", xarRenderPrognExpr(body, env, stbl, "py"), ")[-1]")
	} else {
		ps, env2 := xarPyBindUnique(vars, env, "py", nil)
		bstr := xarRenderPrognExpr(body, env2, stbl, "py")
		return xarPyFmtIifeLambda(stringJoin(ps, ", "), bstr, alCat("*(", pstr, ")"))
	}
}

// The default clause of `case` is keyed `else` or `t` (`otherwise` is an ordinary key in Alien).
func xarCaseDefaultP(kpat any) any {
	return (alEq(kpat, alSym("else")) || alEq(kpat, true))
}

// A clause key of nil is an empty key list: it never matches (Alien `case`).
func xarCaseKeys(kpat any) any {
	if (kpat == nil) {
		return nil
	} else if pairp(kpat) {
		return kpat
	} else {
		return []any{kpat}
	}
}

// Build a Python `or`-chain comparing a `case` key temporary against all keys in a clause (or `False`
// for an empty key list).
func xarPyCaseKeyCond(kvar any, keys any, env any) any {
	if (keys == nil) {
		return "False"
	} else {
		checks := xarPyCaseKeyChecks(kvar, keys, env, nil)
		return stringJoin(checks, " or ")
	}
}

// Build individual `kvar == <quoted-key>` equality checks for a Python expression-mode `case` clause.
func xarPyCaseKeyChecks(kvar any, keys any, env any, acc any) any {
	if (keys == nil) {
		return reverse(acc)
	} else {
		kstr := xarRenderQuote(alHead(keys), "py")
		return xarPyCaseKeyChecks(kvar, alTail(keys), env, alCons(alCat("al_equal(", kvar, ", ", kstr, ")"), acc))
	}
}

// Lower expression-position `(case ...)` in Python to nested ternary expressions respecting
// `else`/`t` defaults.
func xarPyCaseExprLoop(kvar any, clauses any, env any, stbl any) any {
	if (clauses == nil) {
		return "None"
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarPyCaseExprLoop(kvar, rem, env, stbl)
		} else {
			kpat := alHead(cl)
			body := alTail(cl)
			bstr := xarRenderPrognExpr(body, env, stbl, "py")
			if alTruthy(xarCaseDefaultP(kpat)) {
				return bstr
			} else {
				keys := xarCaseKeys(kpat)
				condS := xarPyCaseKeyCond(kvar, keys, env)
				restS := xarPyCaseExprLoop(kvar, rem, env, stbl)
				return alCat("(", bstr, " if ", condS, " else ", restS, ")")
			}
		}
	}
}

// Format untyped lambda parameters with target-native variadic prefixes (`*xs` in Py, `...xs` in JS/TS).
func xarFmtUntypedParams(ps any, hasRest any, lang any, acc any) any {
	if (ps == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(ps)
		isLast := (alTail(ps) == nil)
		entry := func() any {
			if (alTruthy(hasRest) && alTruthy(isLast) && alEqual(lang, "py")) {
				return alCat("*", nm)
			} else if (alTruthy(hasRest) && alTruthy(isLast) && alTruthy(xarStrEq2(lang, "js", "ts"))) {
				return alCat("...", nm)
			} else {
				return nm
			}
		}()
		return xarFmtUntypedParams(alTail(ps), hasRest, lang, alCons(entry, acc))
	}
}

// Render an anonymous `(lambda ...)` as a Python lambda, JS/TS arrow function block, or Rust closure.
func xarRenderLambdaExpr(params any, body any, env any, stbl any, lang any) any {
	ps, hasRest, env2 := xarBindParams(params, env, stbl, lang)
	pstr := xarFmtUntypedParams(ps, hasRest, lang, nil)
	if alEqual(lang, "py") {
		bstr := xarRenderPrognExpr(body, env2, stbl, lang)
		return alCat("(lambda ", pstr, ": ", bstr, ")")
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		b1 := func() any { if (body == nil) { return []any{nil} }; return body }()
		bstr := xarRenderStmts(b1, "ret", 1, env2, stbl, lang, nil)
		return alCat("((", pstr, ") => {\n", bstr, "})")
	} else {
		b1 := func() any { if (body == nil) { return []any{nil} }; return body }()
		bstr := xarRenderStmts(b1, "ret", 1, env2, stbl, lang, nil)
		return alCat("(|", pstr, "| {\n", bstr, "})")
	}
}

// Lower compound special forms (`let`, `let*`, `mv-let`, `case`, `match`, `recv-match`, `progn`,
// `cond`, `lambda`, `error`, `catch-return`) in expression position.
func xarRenderCompoundExpr(expr any, env any, stbl any, lang any) any {
	hd := alHead(expr)
	args := alTail(expr)
	hn := alStr(hd)
	if (alEqual(hn, "let") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match")) {
		if alTruthy(xarStrEq2(lang, "js", "ts")) {
			bstr := xarRenderStmts([]any{expr}, "ret", 1, env, stbl, lang, nil)
			return alCat("(() => {\n", bstr, "})()")
		} else if alEqual(lang, "rust") {
			bstr := xarRenderStmts([]any{expr}, "ret", 1, env, stbl, lang, nil)
			return alCat("{\n", bstr, "}")
		} else if alTruthy(xarStrEq2(hn, "let", "par-let")) {
			return xarPyLetExpr(alHead(args), alTail(args), env, stbl)
		} else if alEqual(hn, "let*") {
			return xarPyLetstarExpr(alHead(args), alTail(args), env, stbl)
		} else if alTruthy(xarStrEq2(hn, "mv-let", "bind")) {
			return xarPyMvletExpr(alHead(args), alHead(alTail(args)), alTail(alTail(args)), env, stbl)
		} else if alEqual(hn, "case") {
			if (args == nil) {
				return "None"
			} else {
				kv, env2 := xarEnvAlloc(alSym("__xar_k"), env, "py", true)
				kstr := xarRenderExpr(alHead(args), env, stbl, "py")
				bodyS := xarPyCaseExprLoop(kv, alTail(args), env2, stbl)
				return alCat("(lambda ", kv, ": ", bodyS, ")(", kstr, ")")
			}
		} else if alEqual(hn, "match") {
			if (args == nil) {
				return "None"
			} else {
				isAdt := xarMatchAdtInP(alTail(args), env, stbl)
				mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, "py", true)
				mstr := xarRenderExpr(alHead(args), env, stbl, "py")
				bodyS := xarPyMatchExprLoop(mv, alTail(args), env2, stbl, isAdt)
				return alCat("(lambda ", mv, ": ", bodyS, ")(", mstr, ")")
			}
		} else {
			return xarPyRecvMatchExpr(args, env, stbl)
		}
	} else if alTruthy(xarStrEq2(hn, "progn", "with-arena")) {
		return xarRenderPrognExpr(args, env, stbl, lang)
	} else if alEqual(hn, "cond") {
		return xarRenderCondExprLoop(args, env, stbl, lang)
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			return xarRenderLambdaExpr(alHead(args), alTail(args), env, stbl, lang)
		} else {
			return xarRenderLambdaExpr(nil, nil, env, stbl, lang)
		}
	} else if alEqual(hn, "error") {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		argS := func() any { if (vals == nil) { return "\"error\"" }; return stringJoin(vals, ", ") }()
		if alEqual(lang, "py") {
			return alCat("raise_err(", argS, ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat("(() => { throw new Error(", argS, "); })()")
		} else {
			return alCat("panic!(\"{}\", ", alListHeadOr(vals, "\"error\""), ")")
		}
	} else if alEqual(hn, "catch-return") {
		if alTruthy(xarStrEq2(lang, "js", "ts")) {
			bstr := xarRenderStmts([]any{expr}, "ret", 1, env, stbl, lang, nil)
			return alCat("(() => {\n", bstr, "})()")
		} else {
			bstr := xarRenderPrognExpr(args, env, stbl, lang)
			if alEqual(lang, "py") {
				return alCat("catch_return(lambda: ", bstr, ")")
			} else {
				return alCat("catch_return(|| ", bstr, ")")
			}
		}
	} else if alEqual(hn, "return-val") {
		vstr := func() any { if (args == nil) { return xarLitNil(lang) }; return xarRenderExpr(alHead(args), env, stbl, lang) }()
		return alCat("return_val(", vstr, ")")
	} else {
		return xarLitNil(lang)
	}
}

// Group flat `(map k1 v1 k2 v2 ...)` arguments into Python `k: v`, JS `[k, v]`, or Rust `(k, v)` map
// literal entries.
func xarRenderMapPairs(vals XarStrList, lang string, acc XarStrList) XarStrList {
	if (vals == nil) {
		return reverse(acc)
	} else {
		k := alHead(vals)
		v := alListHeadOr(alTail(vals), xarLitNil(lang))
		rem := func() any { if pairp(alTail(vals)) { return alTail(alTail(vals)) }; return nil }()
		pairS := xarLangCase(lang, alCat(k, ": ", v), alCat("[", k, ", ", v, "]"), alCat("(", k, ", ", v, ")"))
		return xarRenderMapPairs(rem, lang, alCons(pairS, acc))
	}
}

// Render a `(map ...)` constructor as a Python dict, JS/TS `new Map(...)`, or Rust
// `HashMap::from(...)`.
func xarRenderMapExpr(args any, env any, stbl any, lang any) any {
	if (args == nil) {
		return xarLangCase(lang, "{}", "new Map()", "HashMap::new()")
	} else {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		pairs := xarRenderMapPairs(vals, lang, nil)
		u := xarLangUnit(lang)
		return xarLangCase(lang, xarFmtDelim("{", "}", pairs, u, nil, 96), xarFmtDelim("new Map([", "])", pairs, u, nil, 96), xarFmtDelim("HashMap::from([", "])", pairs, u, nil, 96))
	}
}

// Wrap recursive ADT constructor arguments in `Box::new(...)` for Rust enum variants that
// self-reference.
func xarWrapRustBoxArgs(vals any, selfFlags any, acc any) any {
	if (vals == nil) {
		return reverse(acc)
	} else {
		v := alHead(vals)
		isSelf := alAnd(pairp(selfFlags), func() any { return alHead(selfFlags) })
		nv := func() any { if alTruthy(isSelf) { return alCat("Box::new(", v, ")") }; return v }()
		remFlags := func() any { if pairp(selfFlags) { return alTail(selfFlags) }; return nil }()
		return xarWrapRustBoxArgs(alTail(vals), remFlags, alCons(nv, acc))
	}
}

// Identify core special forms whose heads must never be intercepted as shadowed local calls.
func xarSpecialHeadP(hn any) any {
	return (alEqual(hn, "quote") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "__xa_vec_lit") ||
		alEqual(hn, "if") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "let") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "future") ||
		alEqual(hn, "->>"))
}

// Reject special forms and declarations as `->>` pipeline steps, matching the compiler's thread-last
// expansion rules.
func xarThreadBadHeadP(hn any) any {
	return (alEqual(hn, "quote") ||
		alEqual(hn, "__xa_vec_lit") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "module") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "defvar") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "map") ||
		alEqual(hn, "->>"))
}

// Validate that a `->>` step is a callable symbol or proper call list whose head is not a disallowed
// special form.
func xarThreadStepOkP(st any) any {
	if symbolp(st) {
		return ((!(st == nil)) &&
			(!(alEq(st, true))) &&
			(!alTruthy(xarThreadBadHeadP(stringDowncase(alStr(st))))))
	} else if (pairp(st) && alTruthy(xarProperListP(st))) {
		shd := alHead(st)
		return (pairp(shd) ||
			(symbolp(shd) &&
				(!(shd == nil)) &&
				(!(alEq(shd, true))) &&
				(!alTruthy(xarThreadBadHeadP(stringDowncase(alStr(shd)))))))
	} else {
		return nil
	}
}

// Collect all symbols occurring in a `->>` form so synthetic `__th_N` temporaries never capture user
// variables.
func xarThreadUsedLoop(stk any, used any) any {
	if (stk == nil) {
		return used
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			return xarThreadUsedLoop(rem, alPut(used, stringDowncase(alStr(e)), true))
		} else if pairp(e) {
			return xarThreadUsedLoop(alCons(alHead(e), alCons(alTail(e), rem)), used)
		} else {
			return xarThreadUsedLoop(rem, used)
		}
	}
}

// Generate a hygienic `__th_N` temporary symbol unused by both the `->>` AST and the current scope
// rename map.
func xarThreadFresh(n any, used any, env any) (any, any, any) {
	nm := alCat("__th_", alStr(n))
	if (alHas(used, nm) || ((!(env == nil)) && (!(alGet(xarEnvRmap(env), nm) == nil)))) {
		return xarThreadFresh(alWrap((n + 1)), used, env)
	} else {
		return alSym(nm), alWrap((n + 1)), alPut(used, nm, true)
	}
}

// Append the threaded temporary as the last argument of one `->>` step, raising on invalid step
// syntax.
func xarThreadApplyStep(st any, tsym any) any {
	if (!alTruthy(xarThreadStepOkP(st))) {
		panic(alCat("Invalid ->> step: ", formatSexp(st)))
	} else if symbolp(st) {
		return []any{st, tsym}
	} else {
		return append(st, []any{tsym})
	}
}

// Desugar `->>` steps into a sequential `let*` chain of hygienic `__th_N` bindings matching the
// compiler.
func xarDesugarThreadSteps(steps any, prev any, n any, used any, env any, acc any) any {
	applied := xarThreadApplyStep(alHead(steps), prev)
	if (alTail(steps) == nil) {
		return []any{alSym("let*"), reverse(acc), applied}
	} else {
		nsym, n1, u1 := xarThreadFresh(n, used, env)
		return xarDesugarThreadSteps(alTail(steps), nsym, n1, u1, env, alCons([]any{nsym, applied}, acc))
	}
}

// Expand a thread-last `(->> init step ...)` pipeline into an equivalent `let*` form before
// rendering.
func xarDesugarThread(args any, env any) any {
	if ((args == nil) || (!alTruthy(xarProperListP(args)))) {
		panic("Syntax error: ->> requires at least 1 argument")
	} else if (alTail(args) == nil) {
		return alHead(args)
	} else {
		used := xarThreadUsedLoop([]any{args}, map[any]any{})
		tsym, n1, u1 := xarThreadFresh(1, used, env)
		return xarDesugarThreadSteps(alTail(args), tsym, n1, u1, env, []any{[]any{tsym, alHead(args)}})
	}
}

// Dispatch any symbol-headed S-expression through local shadowing, builtins, typed arrays, compound
// forms, ADT constructors, or user calls.
func xarRenderBuiltinExpr(expr any, env any, stbl any, lang any) any {
	hd := alHead(expr)
	args := alTail(expr)
	hn := alStr(hd)
	n := xarProperListLen(args)
	if ((!alTruthy(xarSpecialHeadP(hn))) && (!(alGet(xarEnvRmap(env), hn) == nil))) {
		return alCat(xarEnvLookupIn(hn, env, stbl, lang), "(", stringJoin(xarRenderExprList(args, env, stbl, lang, nil), ", "), ")")
	} else if alEqual(hn, "quote") {
		if pairp(args) {
			return xarRenderQuote(alHead(args), lang)
		} else {
			return xarLitNil(lang)
		}
	} else if alEqual(hn, "quasiquote") {
		if pairp(args) {
			return xarRenderQq(alHead(args), env, stbl, lang, 1)
		} else {
			return xarLitNil(lang)
		}
	} else if (alEqual(hn, "unquote") && (n == 1)) {
		return alCat("unquote(", xarRenderExpr(alHead(args), env, stbl, lang), ")")
	} else if (alEqual(hn, "unquote-splicing") && (n == 1)) {
		return alCat("unquote_splicing(", xarRenderExpr(alHead(args), env, stbl, lang), ")")
	} else if alEqual(hn, "->>") {
		return xarRenderExpr(xarDesugarThread(args, env), env, stbl, lang)
	} else if alEqual(hn, "__xa_vec_lit") {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		if alEqual(lang, "rust") {
			return alCat("vec![", stringJoin(vals, ", "), "]")
		} else {
			return alCat("[", stringJoin(vals, ", "), "]")
		}
	} else if alTruthy(xarStrEq2(hn, "and", "or")) {
		return xarRenderAndor(hn, args, env, stbl, lang)
	} else if (alEqual(hn, "eq") && (n == 2)) {
		return alCat("al_eq(", stringJoin(xarRenderExprList(args, env, stbl, lang, nil), ", "), ")")
	} else if (alEqual(hn, "equal") &&
		(n == 2) &&
		(alEqual(lang, "py") || alTruthy(xarStrEq2(lang, "js", "ts")))) {
		return alCat("al_equal(", stringJoin(xarRenderExprList(args, env, stbl, lang, nil), ", "), ")")
	} else if (alEqual(hn, "/") && (n >= 2)) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return xarRenderHelperFold("al_div", alTail(vals), alHead(vals))
	} else if (alEqual(hn, "fx/") && (n >= 2) && (!(alEqual(lang, "py")))) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return xarFxWrap(xarRenderHelperFold("al_div", alTail(vals), alHead(vals)))
	} else if (alTruthy(xarStrEq2(hn, "mod", "fxmod")) && (n >= 2) && (!(alEqual(lang, "py")))) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return xarRenderHelperFold("al_mod", alTail(vals), alHead(vals))
	} else if alTruthy(xarRawBoolCallP(hn, n)) {
		return xarWrapAlBool(xarRenderRawBoolCall(hn, args, n, env, stbl, lang), lang)
	} else if alTruthy(xarInfixOp(hn, lang)) {
		return xarRenderInfix(hn, args, env, stbl, lang)
	} else if (alEqual(hn, "if") && (n >= 2)) {
		c := xarRenderCond(alHead(args), env, stbl, lang)
		th := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		el := func() any { if (n >= 3) { return xarRenderExpr(alHead(alTail(alTail(args))), env, stbl, lang) }; return xarLitNil(lang) }()
		return xarFmtCondExpr(c, th, el, lang)
	} else if ((alEqual(hn, "vec-ref") ||
			alEqual(hn, "at") ||
			alEqual(hn, "i64-vec-ref") ||
			alEqual(hn, "f32-vec-ref") ||
			alEqual(hn, "i32-vec-ref") ||
			alEqual(hn, "u8-vec-ref")) &&
		(n == 2)) {
		v0 := xarRenderExpr(alHead(args), env, stbl, lang)
		i := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		litOk := alAnd(
			numberp(alHead(alTail(args))),
			func() any {
				return alAnd((alHead(alTail(args)) >= 0), func() any { return xarStrEq2(lang, "py", "rust") })
			},
		)
		if alEqual(hn, "at") {
			return alCat("al_at(", v0, ", ", i, ")")
		} else if alTruthy(litOk) {
			return alCat(xarWrapRecv(v0), "[", i, "]")
		} else {
			return alCat("al_vec_ref(", v0, ", ", i, ")")
		}
	} else if ((alEqual(hn, "i64-vec-make") ||
			alEqual(hn, "f32-vec-make") ||
			alEqual(hn, "i32-vec-make") ||
			alEqual(hn, "u8-vec-make")) &&
		(n == 2)) {
		cnt := xarRenderExpr(alHead(args), env, stbl, lang)
		fill := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		jsCtor := func() any {
			if alEqual(hn, "f32-vec-make") {
				return "Float32Array"
			} else if alEqual(hn, "i32-vec-make") {
				return "Int32Array"
			} else if alEqual(hn, "u8-vec-make") {
				return "Uint8Array"
			} else {
				return nil
			}
		}()
		if alEqual(lang, "py") {
			return alCat("([", fill, "] * ", xarWrapRecv(cnt), ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			if (jsCtor == nil) {
				return alCat("new Array(al_idx(", cnt, ")).fill(", fill, ")")
			} else {
				return alCat("new ", jsCtor, "(al_idx(", cnt, ")).fill(", func() any { if (alEqual(hn, "u8-vec-make") || alEqual(hn, "i32-vec-make")) { return alCat("Number(", fill, ")") }; return fill }(), ")")
			}
		} else {
			return alCat("vec![", fill, "; (", cnt, ") as usize]")
		}
	} else if ((alEqual(hn, "i64-vec-from-list") ||
			alEqual(hn, "f32-vec-from-list") ||
			alEqual(hn, "i32-vec-from-list") ||
			alEqual(hn, "u8-vec-from-list")) &&
		(n == 1)) {
		xs := xarRenderExpr(alHead(args), env, stbl, lang)
		jsCtor := func() any {
			if alEqual(hn, "f32-vec-from-list") {
				return "Float32Array"
			} else if alEqual(hn, "i32-vec-from-list") {
				return "Int32Array"
			} else if alEqual(hn, "u8-vec-from-list") {
				return "Uint8Array"
			} else {
				return nil
			}
		}()
		if alEqual(lang, "py") {
			return alCat("list(", xs, ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			if (jsCtor == nil) {
				return alCat("[...", xs, "]")
			} else if (alEqual(hn, "u8-vec-from-list") || alEqual(hn, "i32-vec-from-list")) {
				return alCat(jsCtor, ".from(", xs, ", Number)")
			} else {
				return alCat("new ", jsCtor, "(", xs, ")")
			}
		} else {
			return alCat(xarWrapRecv(xs), ".clone()")
		}
	} else if ((alEqual(hn, "i64-vec-sum") ||
			alEqual(hn, "f64-vec-sum") ||
			alEqual(hn, "f32-vec-sum") ||
			alEqual(hn, "i32-vec-sum") ||
			alEqual(hn, "u8-vec-sum")) &&
		(n == 1)) {
		v := xarRenderExpr(alHead(args), env, stbl, lang)
		if alEqual(lang, "py") {
			return alCat("sum(", v, ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			if alEqual(hn, "i64-vec-sum") {
				return alCat(xarWrapRecv(v), ".reduce((a, b) => a + b, 0n)")
			} else if (alEqual(hn, "i32-vec-sum") || alEqual(hn, "u8-vec-sum")) {
				return alCat(xarWrapRecv(v), ".reduce((a, b) => a + BigInt(b), 0n)")
			} else {
				return alCat(xarWrapRecv(v), ".reduce((a, b) => a + b, 0)")
			}
		} else {
			return alCat(xarWrapRecv(v), ".iter().sum()")
		}
	} else if (alTruthy(xarStrEq2(hn, "map-get", "get")) && (n == 2)) {
		m := xarWrapRecv(xarRenderExpr(alHead(args), env, stbl, lang))
		k := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		return alCat(m, ".get(", k, ")")
	} else if (alTruthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n == 3)) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return alCat("al_map_get_or(", stringJoin(vals, ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return alCat("al_vec_get_or(", stringJoin(vals, ", "), ")")
	} else if (alEqual(hn, "list-head-or") && (n == 2)) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return alCat("al_list_head_or(", stringJoin(vals, ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-put", "put")) && (n == 3)) {
		fn := xarEnvLookupStr("map-put", env, lang)
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return alCat(fn, "(", stringJoin(vals, ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-del", "del")) && (n == 2)) {
		fn := xarEnvLookupStr("map-del", env, lang)
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return alCat(fn, "(", stringJoin(vals, ", "), ")")
	} else if ((alEqual(hn, "slice") || alEqual(hn, "substring") || alEqual(hn, "sub")) && (n == 3)) {
		s := xarWrapRecv(xarRenderExpr(alHead(args), env, stbl, lang))
		i := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		j := xarRenderExpr(alHead(alTail(alTail(args))), env, stbl, lang)
		if (alEqual(lang, "py") || alEqual(lang, "js") || alEqual(lang, "ts")) {
			return alCat("al_sub(", s, ", ", i, ", ", j, ")")
		} else {
			return alCat("(&", s, "[", i, "..", j, "] /* approximate: byte-string sub, panics off a UTF-8 boundary */)")
		}
	} else if (alTruthy(xarStrEq2(hn, "char-code-at", "byte")) && (n == 2)) {
		s := xarRenderExpr(alHead(args), env, stbl, lang)
		i := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		return alCat("al_at(", s, ", ", i, ")")
	} else if ((alEqual(hn, "string-length") ||
			alEqual(hn, "vec-len") ||
			alEqual(hn, "map-len") ||
			alEqual(hn, "length") ||
			alEqual(hn, "slice-len") ||
			alEqual(hn, "i64-vec-len") ||
			alEqual(hn, "f32-vec-len") ||
			alEqual(hn, "i32-vec-len") ||
			alEqual(hn, "u8-vec-len") ||
			alEqual(hn, "len")) &&
		(n == 1)) {
		x := xarRenderExpr(alHead(args), env, stbl, lang)
		if (alEqual(lang, "py") || alEqual(lang, "js") || alEqual(lang, "ts")) {
			return alCat("al_len(", x, ")")
		} else {
			return alCat(xarWrapRecv(x), ".len()")
		}
	} else if alTruthy(xarStrEq2(hn, "string-append", "cat")) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		if alEqual(lang, "rust") {
			return alCat("concat(", stringJoin(vals, ", "), ")")
		} else if (vals == nil) {
			return "\"\""
		} else if (alTail(vals) == nil) {
			return alHead(vals)
		} else {
			return alCat("(", stringJoin(vals, " + "), ")")
		}
	} else if (alEqual(hn, "str") && (n == 1)) {
		x := xarRenderExpr(alHead(args), env, stbl, lang)
		if alEqual(lang, "py") {
			return alCat("str(", x, ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat("String(", x, ")")
		} else {
			return alCat(xarWrapRecv(x), ".to_string()")
		}
	} else if (alTruthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
		fn := xarEnvLookupStr("string-to-symbol", env, lang)
		x := xarRenderExpr(alHead(args), env, stbl, lang)
		return alCat(fn, "(", x, ")")
	} else if (alEqual(hn, "int") && (n == 1)) {
		x := xarRenderExpr(alHead(args), env, stbl, lang)
		if (alEqual(lang, "py") || alTruthy(xarStrEq2(lang, "js", "ts"))) {
			return alCat("al_int(", x, ")")
		} else {
			return alCat("(", xarWrapRecv(x), " as i64)")
		}
	} else if (alEqual(hn, "car") && (n == 1)) {
		return alCat("head(", xarRenderExpr(alHead(args), env, stbl, lang), ")")
	} else if (alEqual(hn, "cdr") && (n == 1)) {
		return alCat("tail(", xarRenderExpr(alHead(args), env, stbl, lang), ")")
	} else if (alEqual(hn, "cadr") && (n == 1)) {
		return alCat("head(tail(", xarRenderExpr(alHead(args), env, stbl, lang), "))")
	} else if (alEqual(hn, "cddr") && (n == 1)) {
		return alCat("tail(tail(", xarRenderExpr(alHead(args), env, stbl, lang), "))")
	} else if (alEqual(hn, "list") && (n == 0)) {
		return xarLitNil(lang)
	} else if alTruthy(xarStrEq2(hn, "list", "vec")) {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return xarFmtDelim(func() any { if alEqual(lang, "rust") { return "vec![" }; return "[" }(), "]", vals, xarLangUnit(lang), nil, 100)
	} else if (alEqual(hn, "make-map") && (n == 0)) {
		if alEqual(lang, "py") {
			return "{}"
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return "new Map()"
		} else {
			return "Map::new()"
		}
	} else if alEqual(hn, "map") {
		return xarRenderMapExpr(args, env, stbl, lang)
	} else if (alEqual(hn, "funcall") && (n >= 1)) {
		f := xarWrapRecv(xarRenderExpr(alHead(args), env, stbl, lang))
		restVals := xarRenderExprList(alTail(args), env, stbl, lang, nil)
		return alCat(f, "(", stringJoin(restVals, ", "), ")")
	} else if (alEqual(hn, "apply") && (n == 2)) {
		f := xarWrapRecv(xarRenderExpr(alHead(args), env, stbl, lang))
		a := xarRenderExpr(alHead(alTail(args)), env, stbl, lang)
		if alEqual(lang, "py") {
			return alCat(f, "(*", xarWrapRecv(a), ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat(f, "(...", xarWrapRecv(a), ")")
		} else {
			return alCat("apply(", f, ", ", a, ")")
		}
	} else if alEqual(hn, "values") {
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat("[", stringJoin(vals, ", "), "]")
		} else if (xarProperListLen(vals) == 1) {
			return alHead(vals)
		} else {
			return alCat("(", stringJoin(vals, ", "), ")")
		}
	} else if (alEqual(hn, "let") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "error") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val")) {
		return xarRenderCompoundExpr(expr, env, stbl, lang)
	} else if (alEqual(hn, "mmap-file") ||
		alEqual(hn, "f64-vec-axpy") ||
		alEqual(hn, "f64-vec-set") ||
		alEqual(hn, "f32-vec-set") ||
		alEqual(hn, "f32-vec-dot") ||
		alEqual(hn, "f32-vec-add") ||
		alEqual(hn, "f32-vec-scale") ||
		alEqual(hn, "i32-vec-set") ||
		alEqual(hn, "i32-vec-add") ||
		alEqual(hn, "i32-vec-dot") ||
		alEqual(hn, "u8-vec-set") ||
		alEqual(hn, "u8-vec-find") ||
		alEqual(hn, "xa-jit-sandbox-stats") ||
		alEqual(hn, "xa-jit-sandbox-isolated") ||
		alEqual(hn, "unix-listen") ||
		alEqual(hn, "unix-accept") ||
		alEqual(hn, "unix-connect") ||
		alEqual(hn, "unix-read-line") ||
		alEqual(hn, "unix-write") ||
		alEqual(hn, "unix-close")) {
		fn := xarEnvLookupStr(hn, env, lang)
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return alCat(fn, "(", stringJoin(vals, ", "), ")")
	} else if alTruthy(xarAdtCtorHeadP(hn, env, stbl)) {
		adtKey, baseKey, vmem, tmod := xarResolveAdtVar(hn, env, stbl)
		kw := xarEnvKw(env)
		vname := xarLookupPascalIn(hn, env, stbl, kw, lang)
		enumRaw := alGet(stbl, adtKey)
		enumKey := func() any { if (tmod == nil) { return enumRaw }; return alCat(tmod, "/", enumRaw) }()
		ctor := func() any { if alEqual(lang, "rust") { return alCat(xarLookupPascalIn(enumKey, env, stbl, kw, lang), "::", vname) }; return vname }()
		vals0 := xarRenderExprList(args, env, stbl, lang, nil)
		vals := func() any { if alEqual(lang, "rust") { return xarWrapRustBoxArgs(vals0, alGet(stbl, alCat("__adt_self_", baseKey)), nil) }; return vals0 }()
		if (alEqual(lang, "rust") && (vals == nil)) {
			return ctor
		} else {
			return xarFmtDelim(alCat(ctor, "("), ")", vals, xarLangUnit(lang), nil, 100)
		}
	} else {
		fn := xarEnvLookupIn(alStr(hd), env, stbl, lang)
		vals := xarRenderExprList(args, env, stbl, lang, nil)
		return xarFmtDelim(alCat(fn, "("), ")", vals, xarLangUnit(lang), nil, 100)
	}
}

// Resolve a variant constructor symbol across qualified, module-local, imported, and top-level ADT
// entries in the symbol table.
func xarResolveAdtVar(raw any, env any, stbl any) (any, any, any, any) {
	if ((stbl == nil) || alHas(stbl, "__no_adt") || (!stringp(raw))) {
		return nil, nil, raw, nil
	} else {
		n := alLen(raw)
		sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(raw, 0, sl))
			mem := alSub(raw, alWrap((sl + 1)), n)
			meml := stringDowncase(mem)
			al := func() any { if (env == nil) { return nil }; return xarEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			bk := alCat(tm, "/", meml)
			ak := alCat("__adt_", bk)
			if alHas(stbl, ak) {
				return ak, bk, mem, tm
			} else {
				return nil, nil, raw, nil
			}
		} else {
			low := stringDowncase(raw)
			cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
			if ((!(cm == nil)) && alHas(stbl, alCat("__adt_", cm, "/", low))) {
				bk := alCat(cm, "/", low)
				return alCat("__adt_", bk), bk, raw, cm
			} else {
				uq := func() any { if (env == nil) { return nil }; return xarEnvUnqual(env) }()
				tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
				if ((!(tm == nil)) && alHas(stbl, alCat("__adt_", tm, "/", low))) {
					bk := alCat(tm, "/", low)
					return alCat("__adt_", bk), bk, raw, tm
				} else {
					ak := alCat("__adt_", low)
					if alHas(stbl, ak) {
						return ak, low, raw, nil
					} else {
						return nil, nil, raw, nil
					}
				}
			}
		}
	}
}

// Test whether a call head resolves to a declared ADT variant constructor.
func xarAdtCtorHeadP(hn any, env any, stbl any) any {
	ak, _bk, _m, _tm := xarResolveAdtVar(hn, env, stbl)
	return (!(ak == nil))
}

// Test whether a bare symbol resolves to a 0-field (unit) ADT variant in the active module scope.
func xarAdtZeroFieldInP(pat any, env any, stbl any) any {
	if (symbolp(pat) && (!(stbl == nil))) {
		ak, bk, _m, _tm := xarResolveAdtVar(alStr(pat), env, stbl)
		return ((!(ak == nil)) && (alGet(stbl, bk) == nil))
	} else {
		return nil
	}
}

// Test whether a bare symbol is a top-level 0-field ADT variant.
func xarAdtZeroFieldP(pat any, stbl any) any {
	return xarAdtZeroFieldInP(pat, nil, stbl)
}

// Resolve a struct or ADT variant name to its canonical symbol-table key across module aliases,
// current module, and imports.
func xarStblResolveKey(hn any, env any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		n := alLen(hn)
		sl := func() any { if (alEqual(hn, "/") || alEqual(hn, "fx/") || alEqual(hn, "f64/")) { return -1 }; return xarLastSlashLoop(hn, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(hn, 0, sl))
			meml := stringDowncase(alSub(hn, alWrap((sl + 1)), n))
			al := func() any { if (env == nil) { return nil }; return xarEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			qk := alCat(tm, "/", meml)
			if alHas(stbl, qk) {
				return qk
			} else {
				return nil
			}
		} else {
			low := stringDowncase(hn)
			cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
			if ((!(cm == nil)) && alHas(stbl, alCat(cm, "/", low))) {
				return alCat(cm, "/", low)
			} else {
				uq := func() any { if (env == nil) { return nil }; return xarEnvUnqual(env) }()
				tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
				if ((!(tm == nil)) && alHas(stbl, alCat(tm, "/", low))) {
					return alCat(tm, "/", low)
				} else if alHas(stbl, hn) {
					return hn
				} else if alHas(stbl, low) {
					return low
				} else {
					return nil
				}
			}
		}
	}
}

// Return true if a struct or variant name is registered in the symbol table within the current scope.
func xarStblHasInP(hn any, env any, stbl any) any {
	return (!(xarStblResolveKey(hn, env, stbl) == nil))
}

// Fetch the ordered field-name list for a resolved struct or ADT variant from the symbol table.
func xarStblGetFieldsIn(hn any, env any, stbl any) any {
	k := xarStblResolveKey(hn, env, stbl)
	if (k == nil) {
		return nil
	} else {
		return alGet(stbl, k)
	}
}

// Top-level convenience check testing whether a struct or variant name exists in the symbol table.
func xarStblHasP(hn any, stbl any) any {
	return xarStblHasInP(hn, nil, stbl)
}

// Top-level convenience lookup returning a struct or variant's field names from the symbol table.
func xarStblGetFields(hn any, stbl any) any {
	return xarStblGetFieldsIn(hn, nil, stbl)
}

// Top-level expression renderer handling literals, symbols, zero-field ADT constructors, vectors,
// builtin forms, and indirect calls.
func xarRenderExpr(expr any, env any, stbl any, lang any) any {
	if (expr == nil) {
		return xarLitNil(lang)
	} else if alEq(expr, true) {
		return xarLitTrue(lang)
	} else if numberp(expr) {
		return xarRenderIntLit(expr, lang)
	} else if f64p(expr) {
		return xarF64Lit(expr, lang)
	} else if stringp(expr) {
		return xarEscapeStr(expr)
	} else if symbolp(expr) {
		if ((alGet(xarEnvRmap(env), alStr(expr)) == nil) && alTruthy(xarAdtZeroFieldInP(expr, env, stbl))) {
			ak, _bk, _m, tmod := xarResolveAdtVar(alStr(expr), env, stbl)
			kw := xarEnvKw(env)
			vname := xarLookupPascalIn(alStr(expr), env, stbl, kw, lang)
			if alEqual(lang, "rust") {
				enumRaw := alGet(stbl, ak)
				enumKey := func() any { if (tmod == nil) { return enumRaw }; return alCat(tmod, "/", enumRaw) }()
				return alCat(xarLookupPascalIn(enumKey, env, stbl, kw, lang), "::", vname)
			} else {
				return alCat(vname, "()")
			}
		} else {
			return xarEnvLookupIn(alStr(expr), env, stbl, lang)
		}
	} else if vecp(expr) {
		vals := xarRenderExprList(xarVecToList(expr), env, stbl, lang, nil)
		return xarFmtDelim(func() any { if alEqual(lang, "rust") { return "vec![" }; return "[" }(), "]", vals, xarLangUnit(lang), nil, 100)
	} else if pairp(expr) {
		hd := alHead(expr)
		if symbolp(hd) {
			return xarRenderBuiltinExpr(expr, env, stbl, lang)
		} else {
			fn := xarWrapRecv(xarRenderExpr(hd, env, stbl, lang))
			vals := xarRenderExprList(alTail(expr), env, stbl, lang, nil)
			return xarFmtDelim(alCat(fn, "("), ")", vals, xarLangUnit(lang), nil, 100)
		}
	} else {
		return xarLitNil(lang)
	}
}

// Expression-mode helper for (match ...) in Python
// Compile an Alien match pattern into an inline Python boolean test expression for expression-mode
// `(match ...)`.
func xarPatExprCondIn(pat any, scrut any, env any, stbl any) any {
	if (pat == nil) {
		return alCat("(", scrut, " is None)")
	} else if alEq(pat, true) {
		return alCat("(", scrut, " is True)")
	} else if (numberp(pat) || f64p(pat)) {
		return alCat("al_equal(", scrut, ", ", xarNumLit(pat, "py"), ")")
	} else if stringp(pat) {
		return alCat("(", scrut, " == ", xarEscapeStr(pat), ")")
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "nil") {
			return alCat("(", scrut, " is None)")
		} else if alEqual(nm, "t") {
			return alCat("(", scrut, " is True)")
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			return alCat("isinstance(", scrut, ", ", xarLookupPascalIn(nm, env, stbl, xarStblKw(stbl, "py"), "py"), ")")
		} else {
			return "True"
		}
	} else if (!pairp(pat)) {
		return "True"
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		return alCat("al_equal(", scrut, ", ", xarRenderQuote(alHead(alTail(pat)), "py"), ")")
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return alCat("al_equal(", scrut, ", ", xarRenderQuote(pat, "py"), ")")
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return xarPatOrCondIn(args, scrut, env, stbl, nil)
		} else if alEqual(hn, "cons") {
			if (xarProperListLen(args) == 2) {
				return alCat("(is_pair(", scrut, ") and ", xarPatExprCondIn(alHead(args), alCat("head(", scrut, ")"), env, stbl), " and ", xarPatExprCondIn(alHead(alTail(args)), alCat("tail(", scrut, ")"), env, stbl), ")")
			} else {
				return "False"
			}
		} else if alEqual(hn, "list") {
			return xarPatListCondIn(args, scrut, env, stbl)
		} else if alEqual(hn, "vec") {
			return xarPatVecCondIn(args, 0, xarProperListLen(args), scrut, env, stbl, nil)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			sname := xarLookupPascalIn(hn, env, stbl, xarStblKw(stbl, "py"), "py")
			return xarPatStructCondIn(sname, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl)
		} else {
			return "False"
		}
	} else {
		return "False"
	}
}

// Convenience wrapper compiling a Python expression-mode pattern test with no active module scope.
func xarPatExprCond(pat any, scrut any, stbl any) any {
	return xarPatExprCondIn(pat, scrut, nil, stbl)
}

// Combine sub-pattern tests of an `(or p1 p2 ...)` match pattern into a Python disjunction.
func xarPatOrCondIn(pats any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		if (acc == nil) {
			return "False"
		} else {
			return alCat("(", stringJoin(reverse(acc), " or "), ")")
		}
	} else {
		return xarPatOrCondIn(alTail(pats), scrut, env, stbl, alCons(xarPatExprCondIn(alHead(pats), scrut, env, stbl), acc))
	}
}

// Compile a `(list p1 ...)` pattern into nested Python `is_pair`/`head`/`tail` checks ending with `is
// None`.
func xarPatListCondIn(pats any, scrut any, env any, stbl any) any {
	if (pats == nil) {
		return alCat("(", scrut, " is None)")
	} else {
		return alCat("(is_pair(", scrut, ") and ", xarPatExprCondIn(alHead(pats), alCat("head(", scrut, ")"), env, stbl), " and ", xarPatListCondIn(alTail(pats), alCat("tail(", scrut, ")"), env, stbl), ")")
	}
}

// Compile a `(vec p1 ...)` pattern into a Python `isinstance(..., list)` + length + element test
// conjunction.
func xarPatVecCondIn(pats any, idx any, n any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		hdr := alCat("isinstance(", scrut, ", list) and len(", scrut, ") == ", alStr(n))
		return alCat("(", stringJoin(alCons(hdr, reverse(acc)), " and "), ")")
	} else {
		return xarPatVecCondIn(alTail(pats), alWrap((idx + 1)), n, scrut, env, stbl, alCons(xarPatExprCondIn(alHead(pats), alCat(scrut, "[", alStr(idx), "]"), env, stbl), acc))
	}
}

// Build Python attribute sub-tests for each non-wildcard field pattern of a struct/variant match.
func xarPatStructFieldsCondIn(fields any, args any, scrut any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		f := xarSanitizeIdent(alStr(alHead(fields)), "py", xarStblKw(stbl, "py"))
		sub := xarPatExprCondIn(alHead(args), alCat(scrut, ".", f), env, stbl)
		return xarPatStructFieldsCondIn(alTail(fields), alTail(args), scrut, env, stbl, func() any { if alEqual(sub, "True") { return acc }; return alCons(sub, acc) }())
	}
}

// Combine a Python `isinstance(scrut, Class)` check with all field sub-pattern checks.
func xarPatStructCondIn(sname any, fields any, args any, scrut any, env any, stbl any) any {
	hdr := alCat("isinstance(", scrut, ", ", sname, ")")
	subs := xarPatStructFieldsCondIn(fields, args, scrut, env, stbl, nil)
	if (subs == nil) {
		return hdr
	} else {
		return alCat("(", stringJoin(alCons(hdr, subs), " and "), ")")
	}
}

// Extract `(var-sym . access-expr)` bindings from a pattern for expression-mode `match` or `if`-chain
// lowering.
func xarPatCollectBindsIn(pat any, access any, env any, stbl any, lang any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		nm := alStr(pat)
		if (alEqual(nm, "_") ||
			alEqual(nm, "nil") ||
			alEqual(nm, "t") ||
			alTruthy(xarAdtZeroFieldInP(pat, env, stbl))) {
			return acc
		} else {
			return alCons(alCons(pat, access), acc)
		}
	} else if (!pairp(pat)) {
		return acc
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) ||
			alEq(alHead(pat), alSym("__xa_vec_lit")) ||
			alEq(alHead(pat), alSym("or")))) {
		return acc
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if (alEqual(hn, "cons") && (xarProperListLen(args) == 2)) {
			hacc := alCat("head(", access, ")")
			tacc := alCat("tail(", access, ")")
			return xarPatCollectBindsIn(alHead(alTail(args)), tacc, env, stbl, lang, xarPatCollectBindsIn(alHead(args), hacc, env, stbl, lang, acc))
		} else if alEqual(hn, "list") {
			return xarPatCollectListBindsIn(args, access, env, stbl, lang, acc)
		} else if alEqual(hn, "vec") {
			return xarPatCollectVecBindsIn(args, 0, access, env, stbl, lang, acc)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			return xarPatCollectStructBindsIn(xarStblGetFieldsIn(hn, env, stbl), args, access, env, stbl, lang, acc)
		} else {
			return acc
		}
	} else {
		return acc
	}
}

// Recursively collect variable bindings from each element of a `(list ...)` pattern via `head`/`tail`
// chains.
func xarPatCollectListBindsIn(pats any, access any, env any, stbl any, lang any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xarPatCollectListBindsIn(alTail(pats), alCat("tail(", access, ")"), env, stbl, lang, xarPatCollectBindsIn(alHead(pats), alCat("head(", access, ")"), env, stbl, lang, acc))
	}
}

// Recursively collect variable bindings from each indexed slot of a `(vec ...)` pattern.
func xarPatCollectVecBindsIn(pats any, idx any, access any, env any, stbl any, lang any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xarPatCollectVecBindsIn(alTail(pats), alWrap((idx + 1)), access, env, stbl, lang, xarPatCollectBindsIn(alHead(pats), alCat(access, "[", alStr(idx), "]"), env, stbl, lang, acc))
	}
}

// Recursively collect variable bindings from each named field of a struct/variant pattern.
func xarPatCollectStructBindsIn(fields any, args any, access any, env any, stbl any, lang any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return acc
	} else {
		f := xarSanitizeIdent(alStr(alHead(fields)), lang, xarStblKw(stbl, lang))
		facc := alCat(access, ".", f)
		return xarPatCollectStructBindsIn(alTail(fields), alTail(args), access, env, stbl, lang, xarPatCollectBindsIn(alHead(args), facc, env, stbl, lang, acc))
	}
}

// Pattern variable set helpers (for `or`-pattern shared bindings & expansion)
func xarPatBindVarsIn(pat any, env any, stbl any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		nm := alStr(pat)
		if (alEqual(nm, "_") ||
			alEqual(nm, "nil") ||
			alEqual(nm, "t") ||
			alTruthy(xarAdtZeroFieldInP(pat, env, stbl))) {
			return acc
		} else {
			return alPut(acc, nm, true)
		}
	} else if (!pairp(pat)) {
		return acc
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
		return acc
	} else if symbolp(alHead(pat)) {
		return xarPatsBindVarsIn(alTail(pat), env, stbl, acc)
	} else {
		return acc
	}
}

func xarPatsBindVarsIn(ps any, env any, stbl any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		return xarPatsBindVarsIn(alTail(ps), env, stbl, xarPatBindVarsIn(alHead(ps), env, stbl, acc))
	}
}

func xarMapSameKeysLoop(ks any, b any) any {
	if (ks == nil) {
		return true
	} else if (!(alHas(b, alHead(ks)))) {
		return nil
	} else {
		return xarMapSameKeysLoop(alTail(ks), b)
	}
}

func xarMapSameKeysP(a any, b any) any {
	return alAnd((alLen(a) == alLen(b)), func() any { return xarMapSameKeysLoop(mapKeys(a), b) })
}

func xarOrSameVarsLoop(ps any, v0 any, env any, stbl any) any {
	if (ps == nil) {
		return true
	} else if (!(alTruthy(xarMapSameKeysP(v0, xarPatBindVarsIn(alHead(ps), env, stbl, map[any]any{}))))) {
		return nil
	} else {
		return xarOrSameVarsLoop(alTail(ps), v0, env, stbl)
	}
}

func xarOrSameVarsInP(ps any, env any, stbl any) any {
	if (ps == nil) {
		return nil
	} else {
		v0 := xarPatBindVarsIn(alHead(ps), env, stbl, map[any]any{})
		return xarOrSameVarsLoop(alTail(ps), v0, env, stbl)
	}
}

func xarSharedAddVars(ks any, rmap any, shared any) any {
	if (ks == nil) {
		return shared
	} else {
		k := alHead(ks)
		v := alGet(rmap, k)
		return xarSharedAddVars(alTail(ks), rmap, func() any { if (v == nil) { return shared }; return alPut(shared, k, v) }())
	}
}

func xarPatHasOrBindsInP(pat any, env any, stbl any) any {
	if ((!pairp(pat)) || (!symbolp(alHead(pat)))) {
		return nil
	} else if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return nil
	} else if alEqual(alStr(alHead(pat)), "or") {
		return (alLen(xarPatsBindVarsIn(alTail(pat), env, stbl, map[any]any{})) > 0)
	} else {
		return xarPatsHasOrBindsInP(alTail(pat), env, stbl)
	}
}

func xarPatsHasOrBindsInP(ps any, env any, stbl any) any {
	if (ps == nil) {
		return nil
	} else if alTruthy(xarPatHasOrBindsInP(alHead(ps), env, stbl)) {
		return true
	} else {
		return xarPatsHasOrBindsInP(alTail(ps), env, stbl)
	}
}

func xarPatCartPrependOne(h any, tails any, acc any) any {
	if (tails == nil) {
		return reverse(acc)
	} else {
		return xarPatCartPrependOne(h, alTail(tails), alCons(alCons(h, alHead(tails)), acc))
	}
}

func xarPatCartPrepend(heads any, tails any, acc any) any {
	if (heads == nil) {
		return acc
	} else {
		return xarPatCartPrepend(alTail(heads), tails, xarAppendFast(acc, xarPatCartPrependOne(alHead(heads), tails, nil)))
	}
}

func xarPatExpandArgs(args any, env any, stbl any) any {
	if (args == nil) {
		return []any{nil}
	} else {
		hAlts := xarPatExpandOrsIn(alHead(args), env, stbl)
		tAlts := xarPatExpandArgs(alTail(args), env, stbl)
		return xarPatCartPrepend(hAlts, tAlts, nil)
	}
}

func xarPatWrapHead(hd any, combos any, acc any) any {
	if (combos == nil) {
		return reverse(acc)
	} else {
		return xarPatWrapHead(hd, alTail(combos), alCons(alCons(hd, alHead(combos)), acc))
	}
}

func xarPatExpandOrList(ps any, env any, stbl any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		return xarPatExpandOrList(alTail(ps), env, stbl, xarAppendFast(acc, xarPatExpandOrsIn(alHead(ps), env, stbl)))
	}
}

func xarPatExpandOrsIn(pat any, env any, stbl any) any {
	if (!(alTruthy(xarPatHasOrBindsInP(pat, env, stbl)))) {
		return []any{pat}
	} else if alEqual(alStr(alHead(pat)), "or") {
		return xarPatExpandOrList(alTail(pat), env, stbl, nil)
	} else {
		return xarPatWrapHead(alHead(pat), xarPatExpandArgs(alTail(pat), env, stbl), nil)
	}
}

func xarOrPlainClauses(alts any, body any, rem any) any {
	if (alts == nil) {
		return rem
	} else {
		return alCons(alCons(alHead(alts), body), xarOrPlainClauses(alTail(alts), body, rem))
	}
}

func xarNegateCondList(conds any, lang any, acc any) any {
	if (conds == nil) {
		return reverse(acc)
	} else {
		c := alHead(conds)
		nc := func() any { if alEqual(lang, "py") { return alCat("(not ", c, ")") }; return alCat("(!", xarWrapRecv(c), ")") }()
		return xarNegateCondList(alTail(conds), lang, alCons(nc, acc))
	}
}

func xarPrependPrevNegs(prevConds any, condS any, lang any) any {
	if (prevConds == nil) {
		return condS
	} else {
		negs := xarNegateCondList(reverse(prevConds), lang, nil)
		sep := func() any { if alEqual(lang, "py") { return " and " }; return " && " }()
		return alCat("(", stringJoin(xarAppendFast(negs, []any{condS}), sep), ")")
	}
}

// Split a `match` clause into `(values pattern has-guard guard-expr body-forms)`, handling optional
// `:when` guards.
func xarSplitMatchClause(cl any) (any, any, any, any) {
	if (pairp(cl) &&
		pairp(alTail(cl)) &&
		pairp(alTail(alTail(cl))) &&
		symbolp(alHead(alTail(cl))) &&
		alEqual(stringDowncase(alStr(alHead(alTail(cl)))), ":when") &&
		pairp(alTail(alTail(alTail(cl))))) {
		return alHead(cl), true, alHead(alTail(alTail(cl))), alTail(alTail(alTail(cl)))
	} else {
		return func() any { if pairp(cl) { return alHead(cl) }; return alSym("_") }(), nil, nil, func() any { if pairp(cl) { return alTail(cl) }; return []any{nil} }()
	}
}

// Separate a `recv-match` clause list into pattern clauses plus an optional `(:after timeout ...)`
// fallback.
func xarSplitRecvClauses(clauses any, accP any) (any, any, any, any) {
	if (clauses == nil) {
		return reverse(accP), nil, nil, nil
	} else {
		cl := alHead(clauses)
		if (pairp(cl) &&
			pairp(alHead(cl)) &&
			symbolp(alHead(alHead(cl))) &&
			alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after")) {
			a0 := alHead(cl)
			toE := func() any { if pairp(alTail(a0)) { return alHead(alTail(a0)) }; return 0 }()
			abody := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			return reverse(accP), true, toE, abody
		} else {
			return xarSplitRecvClauses(alTail(clauses), alCons(cl, accP))
		}
	}
}

func xarPatIsAdtInP(pat any, env any, stbl any) any {
	if (pairp(pat) && symbolp(alHead(pat)) && alEqual(alStr(alHead(pat)), "or")) {
		return xarPatsAnyAdtInP(alTail(pat), env, stbl)
	} else if (pairp(pat) && symbolp(alHead(pat)) && alTruthy(xarAdtCtorHeadP(alStr(alHead(pat)), env, stbl))) {
		return true
	} else if (symbolp(pat) &&
		alTruthy(func() any {
			sn := stringDowncase(alStr(pat))
			return alAnd(
				(!(alEqual(sn, "_"))),
				func() any {
					return alAnd(
						(!(alEqual(sn, "else"))),
						func() any {
							return alAnd(
								(!(alEqual(sn, "t"))),
								func() any {
									return alAnd((!(alEqual(sn, "nil"))), func() any { return xarAdtCtorHeadP(alStr(pat), env, stbl) })
								},
							)
						},
					)
				},
			)
		}())) {
		return true
	} else {
		return nil
	}
}

func xarPatsAnyAdtInP(ps any, env any, stbl any) any {
	if (ps == nil) {
		return nil
	} else if alTruthy(xarPatIsAdtInP(alHead(ps), env, stbl)) {
		return true
	} else {
		return xarPatsAnyAdtInP(alTail(ps), env, stbl)
	}
}

// Detect whether any clause in a `match` discriminates on an ADT variant (so bare `t` acts as a
// wildcard fallback rather than boolean true).
func xarMatchAdtInP(clauses any, env any, stbl any) any {
	if ((clauses == nil) || (stbl == nil)) {
		return nil
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return xarMatchAdtInP(alTail(clauses), env, stbl)
		} else if alTruthy(xarPatIsAdtInP(alHead(cl), env, stbl)) {
			return true
		} else {
			return xarMatchAdtInP(alTail(clauses), env, stbl)
		}
	}
}

// Top-level wrapper checking whether a `match` clause list matches on ADT variants.
func xarMatchAdtP(clauses any, stbl any) any {
	return xarMatchAdtInP(clauses, nil, stbl)
}

func xarPyWrapPatGuard(bnds any, guard any, env any, stbl any) any {
	if (bnds == nil) {
		return xarRenderCond(guard, env, stbl, "py")
	} else {
		ps, as, env2 := xarPyPatBindsPrep(bnds, env, nil, nil)
		gstr := xarRenderCond(guard, env2, stbl, "py")
		return alCat("(lambda ", stringJoin(ps, ", "), ": ", gstr, ")(", stringJoin(as, ", "), ")")
	}
}

func xarPyMatchExprOrAlts(mv any, alts any, guard any, body any, rem any, env any, stbl any, isAdt any, prevConds any) any {
	if (alts == nil) {
		return xarPyMatchExprLoop(mv, rem, env, stbl, isAdt)
	} else {
		pat := alHead(alts)
		isWild := alOr(
			alEq(pat, alSym("_")),
			func() any {
				return alAnd(isAdt, func() any { return alEq(pat, true) })
			},
		)
		condS := func() any { if alTruthy(isWild) { return "True" }; return xarPatExprCondIn(pat, mv, env, stbl) }()
		bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarPatCollectBindsIn(pat, mv, env, stbl, "py", nil)) }()
		bExpr := xarPyWrapPatBinds(bnds, body, env, stbl)
		gExpr := xarPyWrapPatGuard(bnds, guard, env, stbl)
		c1 := func() any { if alEqual(condS, "True") { return gExpr }; return alCat("(", condS, " and ", gExpr, ")") }()
		fullCond := xarPrependPrevNegs(prevConds, c1, "py")
		return alCat("(", bExpr, " if ", fullCond, " else ", xarPyMatchExprOrAlts(mv, alTail(alts), guard, body, rem, env, stbl, isAdt, alCons(condS, prevConds)), ")")
	}
}

// Lower expression-position `(match ...)` in Python into nested ternary expressions with optional
// `:when` guards and pattern bindings.
func xarPyMatchExprLoop(mv any, clauses any, env any, stbl any, isAdt any) any {
	if (clauses == nil) {
		return "None"
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarPyMatchExprLoop(mv, rem, env, stbl, isAdt)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			if alTruthy(xarPatHasOrBindsInP(pat, env, stbl)) {
				alts := xarPatExpandOrsIn(pat, env, stbl)
				if alTruthy(hasG) {
					return xarPyMatchExprOrAlts(mv, alts, guard, body, rem, env, stbl, isAdt, nil)
				} else {
					return xarPyMatchExprLoop(mv, xarOrPlainClauses(alts, body, rem), env, stbl, isAdt)
				}
			} else {
				isWild := alOr(
					alEq(pat, alSym("_")),
					func() any {
						return alAnd(isAdt, func() any { return alEq(pat, true) })
					},
				)
				condS := func() any { if alTruthy(isWild) { return "True" }; return xarPatExprCondIn(pat, mv, env, stbl) }()
				bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarPatCollectBindsIn(pat, mv, env, stbl, "py", nil)) }()
				bExpr := xarPyWrapPatBinds(bnds, body, env, stbl)
				gExpr := func() any { if alTruthy(hasG) { return xarPyWrapPatGuard(bnds, guard, env, stbl) }; return nil }()
				fullCond := func() any {
					if (!alTruthy(hasG)) {
						return condS
					} else if alEqual(condS, "True") {
						return gExpr
					} else {
						return alCat("(", condS, " and ", gExpr, ")")
					}
				}()
				if ((!alTruthy(hasG)) && alEqual(condS, "True")) {
					return bExpr
				} else {
					return xarFmtCondExpr(fullCond, bExpr, xarPyMatchExprLoop(mv, rem, env, stbl, isAdt), "py")
				}
			}
		}
	}
}

// Lower expression-position `(recv-match ...)` in Python using `recv()` or `recv_timeout(...)` with
// an `:after` timeout branch.
func xarPyRecvMatchExpr(args any, env any, stbl any) any {
	pcls, hasAfter, toE, abody := xarSplitRecvClauses(args, nil)
	isAdt := xarMatchAdtInP(pcls, env, stbl)
	if (!alTruthy(hasAfter)) {
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, "py", true)
		bodyS := xarPyMatchExprLoop(mv, pcls, env2, stbl, isAdt)
		return xarPyFmtIifeLambda(mv, bodyS, "recv()")
	} else {
		msgv, env1 := xarEnvAlloc(alSym("__xar_msg"), env, "py", true)
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env1, "py", true)
		tstr := xarRenderExpr(toE, env, stbl, "py")
		aExpr := xarRenderPrognExpr(abody, env1, stbl, "py")
		mExpr := func() any { if (pcls == nil) { return "None" }; return xarPyMatchExprLoop(mv, pcls, env2, stbl, isAdt) }()
		valExpr := func() any { if (pcls == nil) { return "None" }; return xarPyFmtIifeLambda(mv, mExpr, alCat(msgv, "[1]")) }()
		condBody := xarFmtCondExpr(alCat("(", msgv, " is None)"), aExpr, valExpr, "py")
		return xarPyFmtIifeLambda(msgv, condBody, alCat("recv_timeout(", tstr, ")"))
	}
}

// Wrap a Python expression-mode match body or guard in an immediately invoked lambda binding
// extracted pattern variables.
func xarPyWrapPatBinds(bnds any, body any, env any, stbl any) any {
	if (bnds == nil) {
		return xarRenderPrognExpr(body, env, stbl, "py")
	} else {
		ps, as, env2 := xarPyPatBindsPrep(bnds, env, nil, nil)
		bstr := xarRenderPrognExpr(body, env2, stbl, "py")
		return alCat("(lambda ", stringJoin(ps, ", "), ": ", bstr, ")(", stringJoin(as, ", "), ")")
	}
}

// Allocate fresh Python parameter names for extracted `(sym . access-expr)` pattern bindings.
func xarPyPatBindsPrep(bnds any, env any, accPs any, accAs any) (any, any, any) {
	if (bnds == nil) {
		return reverse(accPs), reverse(accAs), env
	} else {
		sym := alHead(alHead(bnds))
		aexpr := alTail(alHead(bnds))
		nm, env2 := xarEnvAlloc(sym, env, "py", true)
		return xarPyPatBindsPrep(alTail(bnds), env2, alCons(nm, accPs), alCons(aexpr, accAs))
	}
}

// Python 3.10+ native `match` statement pattern compiler
// Test whether a pattern symbol is a variable binder rather than `_`, `nil`, `t`, or a 0-field ADT variant (a
// top-level `else` head was already normalized to `_`).
func xarPyPatIsVarInP(pat any, env any, stbl any) any {
	return alAnd(
		symbolp(pat),
		func() any {
			return func() any {
				nm := alStr(pat)
				return ((!(alEqual(nm, "_"))) &&
					(!(alEqual(nm, "nil"))) &&
					(!(alEqual(nm, "t"))) &&
					(!(alTruthy(xarAdtZeroFieldInP(pat, env, stbl)))))
			}()
		},
	)
}

// Check whether a pattern binds any variables (used to disallow binding inside Python `or`
// sub-patterns).
func xarPyPatHasBindsInP(pat any, env any, stbl any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return nil
	} else if symbolp(pat) {
		return xarPyPatIsVarInP(pat, env, stbl)
	} else if (!pairp(pat)) {
		return nil
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
		return nil
	} else if symbolp(alHead(pat)) {
		return xarPyPatsAnyBindInP(alTail(pat), env, stbl)
	} else {
		return nil
	}
}

// Return true if any pattern in a list binds a variable.
func xarPyPatsAnyBindInP(ps any, env any, stbl any) any {
	if (ps == nil) {
		return nil
	} else if alTruthy(xarPyPatHasBindsInP(alHead(ps), env, stbl)) {
		return true
	} else {
		return xarPyPatsAnyBindInP(alTail(ps), env, stbl)
	}
}

// Flatten nested (cons p1 (cons p2 ... tail)) for Python PEP 634 sequence patterns.
// Returns (values heads-list tail-pat ok-p). Valid PEP 634 tails: nil, 'nil, (list ...), _, else, or bare var.
func xarPyConsFlatten(pat any, env any, stbl any, acc any) any {
	if (pairp(pat) &&
		symbolp(alHead(pat)) &&
		alEqual(alStr(alHead(pat)), "cons") &&
		(xarProperListLen(alTail(pat)) == 2)) {
		return xarPyConsFlatten(alHead(alTail(alTail(pat))), env, stbl, alCons(alHead(alTail(pat)), acc))
	} else if ((pat == nil) ||
		(symbolp(pat) && alEqual(alStr(pat), "nil")) ||
		(pairp(pat) &&
			symbolp(alHead(pat)) &&
			alEq(alHead(pat), alSym("quote")) &&
			(alHead(alTail(pat)) == nil))) {
		return alValues(reverse(acc), nil, true)
	} else if (pairp(pat) &&
		symbolp(alHead(pat)) &&
		alEqual(alStr(alHead(pat)), "list") &&
		alTruthy(xarProperListP(alTail(pat)))) {
		return alValues(xarAppendFast(reverse(acc), alTail(pat)), nil, true)
	} else if (symbolp(pat) && alEqual(alStr(pat), "_")) {
		return alValues(reverse(acc), alSym("_"), true)
	} else if alTruthy(xarPyPatIsVarInP(pat, env, stbl)) {
		return alValues(reverse(acc), pat, true)
	} else {
		return alValues(nil, nil, nil)
	}
}

// Python PEP 634 `case 0:` / `case 1:` / `case 1.0:` uses `==`, conflating bool/int/float.
// Reject bare and quoted numeric literals here so Python falls back to the `al_equal` if-chain!
// Check whether a pattern can be compiled directly to a Python 3.10+ `match`/`case` pattern without
// losing semantics or irrefutability rules.
func xarPyPatCanMatchInP(pat any, env any, stbl any, isLast any) any {
	if ((pat == nil) || alEq(pat, true) || stringp(pat)) {
		return true
	} else if (numberp(pat) || f64p(pat)) {
		return nil
	} else if symbolp(pat) {
		nm := alStr(pat)
		return alOr(
			alEqual(nm, "_"),
			func() any {
				return alOr(
					alEqual(nm, "nil"),
					func() any {
						return alOr(
							alEqual(nm, "t"),
							func() any {
								return alOr(xarAdtZeroFieldInP(pat, env, stbl), func() any { return isLast })
							},
						)
					},
				)
			},
		)
	} else if (!pairp(pat)) {
		return nil
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		return (symbolp(alHead(alTail(pat))) ||
			(alHead(alTail(pat)) == nil) ||
			alEq(alHead(alTail(pat)), true) ||
			stringp(alHead(alTail(pat))))
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return nil
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return alAnd(
				xarOrSameVarsInP(args, env, stbl),
				func() any {
					return alAnd(
						xarPyPatsNoQuoteP(args),
						func() any {
							return xarPyPatsCanMatchInP(args, env, stbl, isLast)
						},
					)
				},
			)
		} else if alEqual(hn, "cons") {
			if (xarProperListLen(args) == 2) {
				heads, _tail, okF := xarPyConsFlatten(pat, env, stbl, nil)
				return alAnd(okF, func() any { return xarPyPatsCanMatchInP(heads, env, stbl, true) })
			} else {
				return nil
			}
		} else if alTruthy(xarStrEq2(hn, "list", "vec")) {
			return xarPyPatsCanMatchInP(args, env, stbl, true)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			return alAnd(
				(xarProperListLen(args) == xarProperListLen(xarStblGetFieldsIn(hn, env, stbl))),
				func() any {
					return xarPyPatsCanMatchInP(args, env, stbl, true)
				},
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verify that every sub-pattern in a list is eligible for Python native `match`/`case` compilation.
func xarPyPatsCanMatchInP(ps any, env any, stbl any, isLast any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(xarPyPatCanMatchInP(alHead(ps), env, stbl, isLast)) {
		return xarPyPatsCanMatchInP(alTail(ps), env, stbl, isLast)
	} else {
		return nil
	}
}

// Reject quoted symbols inside Python `or` patterns since they require guard temporaries unsupported
// across `|` alternatives.
func xarPyPatsNoQuoteP(ps any) any {
	if (ps == nil) {
		return true
	} else {
		p := alHead(ps)
		if (pairp(p) &&
			symbolp(alHead(p)) &&
			alEq(alHead(p), alSym("quote")) &&
			symbolp(alHead(alTail(p)))) {
			return nil
		} else if pairp(p) {
			return alAnd(xarPyPatsNoQuoteP(p), func() any { return xarPyPatsNoQuoteP(alTail(ps)) })
		} else {
			return xarPyPatsNoQuoteP(alTail(ps))
		}
	}
}

// Determine whether an entire `(match ...)` can use Python 3.10+ native `match`/`case`, falling back
// to `if`/`elif` otherwise.
func xarPyMatchAllOkInP(clauses any, env any, stbl any) any {
	if (clauses == nil) {
		return true
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return nil
		} else {
			pat, hasG, _g, _b := xarSplitMatchClause(cl)
			if alTruthy(xarPyPatCanMatchInP(pat, env, stbl, alOr((rem == nil), func() any { return hasG }))) {
				return xarPyMatchAllOkInP(rem, env, stbl)
			} else {
				return nil
			}
		}
	}
}

// Allocate an unused `_xa_mN` temporary identifier for guarding quoted-symbol patterns in Python
// `match`.
func xarPyFreshTemp(gid any, env any) (any, any, any) {
	used := xarEnvUsed(env)
	cand := alCat("_xa_m", alStr(gid))
	if alHas(used, cand) {
		return xarPyFreshTemp(alWrap((gid + 1)), env)
	} else {
		nenv := []any{
			xarEnvRmap(env),
			alPut(used, cand, true),
			xarEnvKw(env),
			xarEnvCurmod(env),
			xarEnvAliases(env),
			xarEnvUnqual(env),
		}
		return cand, nenv, alWrap((gid + 1))
	}
}

func xarStrListHasP(xs any, s any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), s) {
		return true
	} else {
		return xarStrListHasP(alTail(xs), s)
	}
}

func xarPyStarNormLines(svs any, lvl any, acc any) any {
	if (svs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		v := alHead(svs)
		return xarPyStarNormLines(alTail(svs), lvl, alCons(alCat(xarIndent(lvl), v, " = ", v, " or None\n"), acc))
	}
}

func xarPyStarGuardArgs(svs any, acc any) any {
	if (svs == nil) {
		return reverse(acc)
	} else {
		return xarPyStarGuardArgs(alTail(svs), alCons(alCat("(", alHead(svs), " or None)"), acc))
	}
}

// Compile Python `match` pattern -> (values pat-str guards-rev star-vars-rev env gid)
// `shared` maps bound symbol names from earlier `or` alternatives to their already-allocated rendered names.
// `stars` collects capture variable names bound via `*rest` so empty `[]` is normalized to `None` (Alien `nil`).
func xarPyCompilePatIn(pat any, env any, stbl any, guards any, stars any, gid any, shared any) any {
	if (pat == nil) {
		return alValues("None", guards, stars, env, gid)
	} else if alEq(pat, true) {
		return alValues("True", guards, stars, env, gid)
	} else if (numberp(pat) || f64p(pat)) {
		return alValues(xarNumLit(pat, "py"), guards, stars, env, gid)
	} else if stringp(pat) {
		return alValues(xarEscapeStr(pat), guards, stars, env, gid)
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "_") {
			return alValues("_", guards, stars, env, gid)
		} else if alEqual(nm, "nil") {
			return alValues("None", guards, stars, env, gid)
		} else if alEqual(nm, "t") {
			return alValues("True", guards, stars, env, gid)
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			return alValues(alCat(xarLookupPascalIn(nm, env, stbl, xarStblKw(stbl, "py"), "py"), "()"), guards, stars, env, gid)
		} else if ((!(shared == nil)) && alHas(shared, nm)) {
			return alValues(alGet(shared, nm), guards, stars, env, gid)
		} else {
			vn, env2 := xarEnvAlloc(pat, env, "py", true)
			return alValues(vn, guards, stars, env2, gid)
		}
	} else if (pairp(pat) && symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		qv := alHead(alTail(pat))
		if (qv == nil) {
			return alValues("None", guards, stars, env, gid)
		} else if alEq(qv, true) {
			return alValues("True", guards, stars, env, gid)
		} else if (numberp(qv) || f64p(qv)) {
			return alValues(xarNumLit(qv, "py"), guards, stars, env, gid)
		} else if stringp(qv) {
			return alValues(xarEscapeStr(qv), guards, stars, env, gid)
		} else {
			gv, env2, gid2 := xarPyFreshTemp(gid, env)
			gcond := alCat(gv, " == ", xarRenderQuote(qv, "py"))
			return alValues(gv, alCons(gcond, guards), stars, env2, gid2)
		}
	} else if (pairp(pat) && symbolp(alHead(pat))) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			if (args == nil) {
				return alValues("_", guards, stars, env, gid)
			} else {
				p0, g1, s1, env1, gid1 := xarPyCompilePatIn(alHead(args), env, stbl, guards, stars, gid, shared)
				v0 := xarPatBindVarsIn(alHead(args), env, stbl, map[any]any{})
				orSh := xarSharedAddVars(mapKeys(v0), xarEnvRmap(env1), func() any { if (shared == nil) { return map[any]any{} }; return shared }())
				ps, g2, s2, env2, gid2 := xarPyCompilePatListIn(alTail(args), env1, stbl, g1, s1, gid1, orSh, []any{p0})
				return alValues(stringJoin(ps, " | "), g2, s2, env2, gid2)
			}
		} else if alEqual(hn, "cons") {
			heads, tailPat, _ok := xarPyConsFlatten(pat, env, stbl, nil)
			ps, g1, s1, env1, gid1 := xarPyCompilePatListIn(heads, env, stbl, guards, stars, gid, shared, nil)
			if (tailPat == nil) {
				return alValues(alCat("[", stringJoin(ps, ", "), "]"), g1, s1, env1, gid1)
			} else {
				tstr, g2, s2, env2, gid2 := xarPyCompilePatIn(tailPat, env1, stbl, g1, s1, gid1, shared)
				isW := alEqual(tstr, "_")
				restP := func() any { if alTruthy(isW) { return "*_" }; return alCat("*", tstr) }()
				s3 := func() any { if (alTruthy(isW) || alTruthy(xarStrListHasP(s2, tstr))) { return s2 }; return alCons(tstr, s2) }()
				return alValues(alCat("[", stringJoin(xarAppendFast(ps, []any{restP}), ", "), "]"), g2, s3, env2, gid2)
			}
		} else if alEqual(hn, "list") {
			if (args == nil) {
				return alValues("None", guards, stars, env, gid)
			} else {
				ps, g2, s2, env2, gid2 := xarPyCompilePatListIn(args, env, stbl, guards, stars, gid, shared, nil)
				return alValues(alCat("[", stringJoin(ps, ", "), "]"), g2, s2, env2, gid2)
			}
		} else if alEqual(hn, "vec") {
			ps, g2, s2, env2, gid2 := xarPyCompilePatListIn(args, env, stbl, guards, stars, gid, shared, nil)
			return alValues(alCat("[", stringJoin(ps, ", "), "]"), g2, s2, env2, gid2)
		} else {
			sname := xarLookupPascalIn(hn, env, stbl, xarStblKw(stbl, "py"), "py")
			ps, g2, s2, env2, gid2 := xarPyCompilePatListIn(args, env, stbl, guards, stars, gid, shared, nil)
			return alValues(alCat(sname, "(", stringJoin(ps, ", "), ")"), g2, s2, env2, gid2)
		}
	} else {
		return alValues("_", guards, stars, env, gid)
	}
}

// Compile a list of sub-patterns for Python native `match`, threading guard expressions, lexical env,
// and temp IDs.
func xarPyCompilePatListIn(pats any, env any, stbl any, guards any, stars any, gid any, shared any, acc any) (any, any, any, any, any) {
	if (pats == nil) {
		return reverse(acc), guards, stars, env, gid
	} else {
		ps, g2, s2, env2, gid2 := xarPyCompilePatIn(alHead(pats), env, stbl, guards, stars, gid, shared)
		return xarPyCompilePatListIn(alTail(pats), env2, stbl, g2, s2, gid2, shared, alCons(ps, acc))
	}
}

func xarPyCompilePat(pat any, env any, stbl any, guards any, gid any) any {
	return xarPyCompilePatIn(pat, env, stbl, guards, nil, gid, nil)
}

// Emit Python 3.10+ `case <pat> [if <guards>]:` blocks for every clause of a native `match`
// statement.
func xarRenderPyMatchClauses(clauses any, mode any, lvl any, env any, stbl any, isAdt any, acc any) any {
	if (clauses == nil) {
		return bytesConcat(reverse(acc))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderPyMatchClauses(rem, mode, lvl, env, stbl, isAdt, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			isWild := alOr(
				alEq(pat, alSym("_")),
				func() any {
					return alAnd(isAdt, func() any { return alEq(pat, true) })
				},
			)
			pstr, guards0, stars0, env2, _gid := func() any { if alTruthy(isWild) { return alValues("_", nil, nil, env, 0) }; return xarPyCompilePat(pat, env, stbl, nil, 0) }()
			svs := reverse(stars0)
			g0 := func() any { if alTruthy(hasG) { return xarRenderCond(guard, env2, stbl, "py") }; return nil }()
			g1 := func() any { if (alTruthy(hasG) && (!(svs == nil))) { return alCat("(lambda ", stringJoin(svs, ", "), ": ", g0, ")(", stringJoin(xarPyStarGuardArgs(svs, nil), ", "), ")") }; return g0 }()
			guards := func() any { if alTruthy(hasG) { return alCons(g1, guards0) }; return guards0 }()
			pad := xarIndent(lvl)
			graw := func() any {
				if (guards == nil) {
					return ""
				} else {
					gs := reverse(guards)
					if (alTail(gs) == nil) {
						return alHead(gs)
					} else {
						return xarFmtBinChain(gs, "and", "    ", 96)
					}
				}
			}()
			gstr := func() any { if (guards == nil) { return "" }; return alCat(" if ", xarIndentCont(xarWrapPyCond(graw), pad)) }()
			hdr := alCat(pad, "case ", pstr, gstr, ":\n")
			normS := xarPyStarNormLines(svs, alWrap((lvl + 1)), nil)
			b1 := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			bstr := alCat(normS, xarRenderStmts(b1, mode, alWrap((lvl + 1)), env2, stbl, "py", nil))
			return xarRenderPyMatchClauses(rem, mode, lvl, env, stbl, isAdt, alCons(bstr, alCons(hdr, acc)))
		}
	}
}

// JS/TS/Py-fallback `match` via clean if/else if/else chain
// Compile an Alien match pattern into a JS/TS/Rust-fallback boolean condition expression against the
// scrutinee.
func xarJsPatCondIn(pat any, scrut any, env any, stbl any, lang any) any {
	if (pat == nil) {
		return alCat("(", scrut, " === null)")
	} else if alEq(pat, true) {
		return alCat("(", scrut, " === true)")
	} else if (numberp(pat) || f64p(pat)) {
		return alCat("(", scrut, " === ", xarNumLit(pat, lang), ")")
	} else if stringp(pat) {
		return alCat("(", scrut, " === ", xarEscapeStr(pat), ")")
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "nil") {
			return alCat("(", scrut, " === null)")
		} else if alEqual(nm, "t") {
			return alCat("(", scrut, " === true)")
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			return xarJsPatStructIn(nm, nil, nil, scrut, env, stbl, lang)
		} else {
			return "true"
		}
	} else if (!pairp(pat)) {
		return "true"
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		return alCat("(", scrut, " === ", xarRenderQuote(alHead(alTail(pat)), lang), ")")
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return alCat("(", scrut, " === ", xarRenderQuote(pat, lang), ")")
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return xarJsPatOrIn(args, scrut, env, stbl, lang, nil)
		} else if alEqual(hn, "cons") {
			if (xarProperListLen(args) == 2) {
				return alCat("(isPair(", scrut, ") && ", xarJsPatCondIn(alHead(args), alCat("head(", scrut, ")"), env, stbl, lang), " && ", xarJsPatCondIn(alHead(alTail(args)), alCat("tail(", scrut, ")"), env, stbl, lang), ")")
			} else {
				return "false"
			}
		} else if alEqual(hn, "list") {
			return xarJsPatListIn(args, scrut, env, stbl, lang)
		} else if alEqual(hn, "vec") {
			return xarJsPatVecIn(args, 0, xarProperListLen(args), scrut, env, stbl, lang, nil)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			return xarJsPatStructIn(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl, lang)
		} else {
			return "false"
		}
	} else {
		return "false"
	}
}

// Convenience wrapper compiling a JS/TS pattern condition without an active module scope.
func xarJsPatCond(pat any, scrut any, stbl any, lang any) any {
	return xarJsPatCondIn(pat, scrut, nil, stbl, lang)
}

// Combine sub-pattern tests of an `(or ...)` pattern into a `||` disjunction for `if`-chain lowering.
func xarJsPatOrIn(pats any, scrut any, env any, stbl any, lang any, acc any) any {
	if (pats == nil) {
		if (acc == nil) {
			return "false"
		} else {
			return alCat("(", stringJoin(reverse(acc), " || "), ")")
		}
	} else {
		return xarJsPatOrIn(alTail(pats), scrut, env, stbl, lang, alCons(xarJsPatCondIn(alHead(pats), scrut, env, stbl, lang), acc))
	}
}

// Compile a `(list ...)` pattern into nested `isPair`/`head`/`tail` checks terminated by `=== null`.
func xarJsPatListIn(pats any, scrut any, env any, stbl any, lang any) any {
	if (pats == nil) {
		return alCat("(", scrut, " === null)")
	} else {
		return alCat("(isPair(", scrut, ") && ", xarJsPatCondIn(alHead(pats), alCat("head(", scrut, ")"), env, stbl, lang), " && ", xarJsPatListIn(alTail(pats), alCat("tail(", scrut, ")"), env, stbl, lang), ")")
	}
}

// Compile a `(vec ...)` pattern into an `Array.isArray` + exact-length + per-index check conjunction.
func xarJsPatVecIn(pats any, idx any, n any, scrut any, env any, stbl any, lang any, acc any) any {
	if (pats == nil) {
		hdr := alCat("Array.isArray(", scrut, ") && ", scrut, ".length === ", alStr(n))
		return alCat("(", stringJoin(alCons(hdr, reverse(acc)), " && "), ")")
	} else {
		return xarJsPatVecIn(alTail(pats), alWrap((idx + 1)), n, scrut, env, stbl, lang, alCons(xarJsPatCondIn(alHead(pats), alCat(scrut, "[", alStr(idx), "]"), env, stbl, lang), acc))
	}
}

// Build field-access sub-conditions for every non-trivial field pattern of a struct or ADT match in
// JS/TS.
func xarJsPatStructFieldsIn(fields any, args any, scrut any, env any, stbl any, lang any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		f := xarSanitizeIdent(alStr(alHead(fields)), lang, xarStblKw(stbl, lang))
		sub := xarJsPatCondIn(alHead(args), alCat(scrut, ".", f), env, stbl, lang)
		return xarJsPatStructFieldsIn(alTail(fields), alTail(args), scrut, env, stbl, lang, func() any { if alEqual(sub, "true") { return acc }; return alCons(sub, acc) }())
	}
}

// Compile a struct or ADT variant test using the collision-free discriminant tag for ADTs or
// `isStruct(...)` for structs.
func xarJsPatStructIn(hn any, fields any, args any, scrut any, env any, stbl any, lang any) any {
	adtKey, _bk, _m, tmod := xarResolveAdtVar(hn, env, stbl)
	kw := xarStblKw(stbl, lang)
	hdr := func() any {
		if (!(adtKey == nil)) {
			tlow := alGet(stbl, adtKey)
			dkey := func() any { if (tmod == nil) { return tlow }; return alCat(tmod, "/", tlow) }()
			dt := alGet(stbl, alCat("__adt_dtag_", dkey))
			dtag := func() any { if (dt == nil) { return "tag" }; return dt }()
			tagS := xarLookupPascalIn(hn, env, stbl, kw, lang)
			return alCat("(", scrut, " !== null && typeof ", scrut, " === \"object\" && ", scrut, ".", dtag, " === ", xarEscapeStr(tagS), ")")
		} else {
			sname := xarLookupPascalIn(hn, env, stbl, kw, lang)
			return alCat("isStruct(", scrut, ", ", xarEscapeStr(sname), ")")
		}
	}()
	subs := xarJsPatStructFieldsIn(fields, args, scrut, env, stbl, lang, nil)
	if (subs == nil) {
		return hdr
	} else {
		return alCat("(", stringJoin(alCons(hdr, subs), " && "), ")")
	}
}

// Dedicated Rust predicate renderer for non-ADT `if`-chain match fallback (never emits JS syntax!)
func xarRustAndParts(parts any) any {
	if (parts == nil) {
		return "true"
	} else if (alTail(parts) == nil) {
		return alHead(parts)
	} else {
		return alCat("(", stringJoin(parts, " && "), ")")
	}
}

func xarRustKeepNontrivial(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xarRustKeepNontrivial(alTail(xs), func() any { if alEqual(alHead(xs), "true") { return acc }; return alCons(alHead(xs), acc) }())
	}
}

func xarRustPatCondIn(pat any, scrut any, env any, stbl any) any {
	if (pat == nil) {
		return alCat(xarWrapRecv(scrut), ".is_none()")
	} else if alEq(pat, true) {
		return alCat("(", scrut, " == true)")
	} else if (numberp(pat) || f64p(pat)) {
		return alCat("(", scrut, " == ", xarNumLit(pat, "rust"), ")")
	} else if stringp(pat) {
		return alCat("(", scrut, " == ", xarEscapeStr(pat), ")")
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "nil") {
			return alCat(xarWrapRecv(scrut), ".is_none()")
		} else if alEqual(nm, "t") {
			return alCat("(", scrut, " == true)")
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			return xarRustPatStructIn(nm, nil, nil, scrut, env, stbl)
		} else {
			return "true"
		}
	} else if (!pairp(pat)) {
		return "true"
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		return alCat("(", scrut, " == ", xarRenderQuote(alHead(alTail(pat)), "rust"), ")")
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return alCat("(", scrut, " == ", xarRenderQuote(pat, "rust"), ")")
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return xarRustPatOrIn(args, scrut, env, stbl, nil)
		} else if alEqual(hn, "cons") {
			if (xarProperListLen(args) == 2) {
				c0 := xarRustPatCondIn(alHead(args), alCat("head(", scrut, ")"), env, stbl)
				c1 := xarRustPatCondIn(alHead(alTail(args)), alCat("tail(", scrut, ")"), env, stbl)
				ps := xarRustKeepNontrivial([]any{alCat("is_pair(", scrut, ")"), c0, c1}, nil)
				return xarRustAndParts(ps)
			} else {
				return "false"
			}
		} else if alEqual(hn, "list") {
			return xarRustPatListIn(args, scrut, env, stbl)
		} else if alEqual(hn, "vec") {
			return xarRustPatVecIn(args, 0, xarProperListLen(args), scrut, env, stbl, nil)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			return xarRustPatStructIn(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl)
		} else {
			return "false"
		}
	} else {
		return "false"
	}
}

func xarRustPatOrIn(pats any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		if (acc == nil) {
			return "false"
		} else {
			return alCat("(", stringJoin(reverse(acc), " || "), ")")
		}
	} else {
		return xarRustPatOrIn(alTail(pats), scrut, env, stbl, alCons(xarRustPatCondIn(alHead(pats), scrut, env, stbl), acc))
	}
}

func xarRustPatListIn(pats any, scrut any, env any, stbl any) any {
	if (pats == nil) {
		return alCat(xarWrapRecv(scrut), ".is_none()")
	} else {
		c0 := xarRustPatCondIn(alHead(pats), alCat("head(", scrut, ")"), env, stbl)
		c1 := xarRustPatListIn(alTail(pats), alCat("tail(", scrut, ")"), env, stbl)
		ps := xarRustKeepNontrivial([]any{alCat("is_pair(", scrut, ")"), c0, c1}, nil)
		return xarRustAndParts(ps)
	}
}

func xarRustPatVecIn(pats any, idx any, n any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		hdr := alCat("is_vec(", scrut, ") && ", xarWrapRecv(scrut), ".len() == ", alStr(n))
		subs := xarRustKeepNontrivial(reverse(acc), nil)
		return alCat("(", stringJoin(alCons(hdr, subs), " && "), ")")
	} else {
		return xarRustPatVecIn(alTail(pats), alWrap((idx + 1)), n, scrut, env, stbl, alCons(xarRustPatCondIn(alHead(pats), alCat(scrut, "[", alStr(idx), "]"), env, stbl), acc))
	}
}

func xarRustPatStructFieldsIn(fields any, args any, scrut any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		f := xarSanitizeIdent(alStr(alHead(fields)), "rust", xarStblKw(stbl, "rust"))
		sub := xarRustPatCondIn(alHead(args), alCat(scrut, ".", f), env, stbl)
		return xarRustPatStructFieldsIn(alTail(fields), alTail(args), scrut, env, stbl, func() any { if alEqual(sub, "true") { return acc }; return alCons(sub, acc) }())
	}
}

func xarRustPatStructIn(hn any, fields any, args any, scrut any, env any, stbl any) any {
	adtKey, _bk, _m, tmod := xarResolveAdtVar(hn, env, stbl)
	kw := xarStblKw(stbl, "rust")
	hdr := func() any {
		if (!(adtKey == nil)) {
			enumRaw := alGet(stbl, adtKey)
			enumKey := func() any { if (tmod == nil) { return enumRaw }; return alCat(tmod, "/", enumRaw) }()
			vname := xarLookupPascalIn(hn, env, stbl, kw, "rust")
			ename := xarLookupPascalIn(enumKey, env, stbl, kw, "rust")
			if (fields == nil) {
				return alCat("matches!(", scrut, ", ", ename, "::", vname, ")")
			} else {
				return alCat("matches!(", scrut, ", ", ename, "::", vname, "(..))")
			}
		} else {
			sname := xarLookupPascalIn(hn, env, stbl, kw, "rust")
			return alCat("is_struct(", scrut, ", ", xarEscapeStr(sname), ")")
		}
	}()
	subs := xarRustPatStructFieldsIn(fields, args, scrut, env, stbl, nil)
	if (subs == nil) {
		return hdr
	} else {
		return alCat("(", stringJoin(alCons(hdr, subs), " && "), ")")
	}
}

// Emit local variable binding statements (`nm = expr` / `const nm = expr` / `let nm = expr`) for a
// matched branch's extracted fields.
func xarEmitPatBinds(bnds any, lvl any, env any, lang any, acc any) (any, any) {
	if (bnds == nil) {
		return env, bytesConcat(reverse(acc))
	} else {
		sym := alHead(alHead(bnds))
		aexpr := alTail(alHead(bnds))
		pad := xarLangIndent(lang, lvl)
		nm, env2 := xarEnvAlloc(sym, env, lang, true)
		line := func() any {
			if alEqual(lang, "py") {
				return alCat(pad, nm, " = ", aexpr, "\n")
			} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
				return alCat(pad, "const ", nm, " = ", aexpr, ";\n")
			} else {
				return alCat(pad, "let ", nm, " = ", aexpr, ";\n")
			}
		}()
		return xarEmitPatBinds(alTail(bnds), lvl, env2, lang, alCons(line, acc))
	}
}

// Pair bound guard parameter names with their scrutinee access expressions for inline guard
// evaluation.
func xarCollectGuardBindParts(bnds any, env2 any, lang any, accP any, accA any) (any, any) {
	if (bnds == nil) {
		return reverse(accP), reverse(accA)
	} else {
		b := alHead(bnds)
		nm := xarEnvLookup(alHead(b), env2, lang)
		ax := alTail(b)
		return xarCollectGuardBindParts(alTail(bnds), env2, lang, alCons(nm, accP), alCons(ax, accA))
	}
}

// Render a `:when` guard expression, wrapping it in an immediately invoked lambda/closure when the
// guard references pattern binders.
func xarRenderGuardWithBinds(guard any, bnds any, env2 any, stbl any, lang any) any {
	gstr := xarRenderCond(guard, env2, stbl, lang)
	if (bnds == nil) {
		return gstr
	} else {
		pnames, accs := xarCollectGuardBindParts(bnds, env2, lang, nil, nil)
		if alEqual(lang, "py") {
			return alCat("(lambda ", stringJoin(pnames, ", "), ": ", gstr, ")(", stringJoin(accs, ", "), ")")
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat("((", stringJoin(pnames, ", "), ") => ", gstr, ")(", stringJoin(accs, ", "), ")")
		} else {
			return alCat("(|", stringJoin(pnames, ", "), "| ", gstr, ")(", stringJoin(accs, ", "), ")")
		}
	}
}

func xarIfPatCond(pat any, scrut any, env any, stbl any, lang any, isWild any) any {
	if alTruthy(isWild) {
		if alEqual(lang, "py") {
			return "True"
		} else {
			return "true"
		}
	} else if alEqual(lang, "py") {
		return xarPatExprCondIn(pat, scrut, env, stbl)
	} else if alEqual(lang, "rust") {
		return xarRustPatCondIn(pat, scrut, env, stbl)
	} else {
		return xarJsPatCondIn(pat, scrut, env, stbl, lang)
	}
}

func xarRenderIfMatchOrGuarded(scrut any, alts any, guard any, body any, rem any, mode any, lvl any, env any, stbl any, lang any, first any, isAdt any, prevConds any, acc any) any {
	if (alts == nil) {
		return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, first, isAdt, acc)
	} else {
		pat := alHead(alts)
		isWild := alOr(
			alEq(pat, alSym("_")),
			func() any {
				return alAnd(isAdt, func() any { return alEq(pat, true) })
			},
		)
		condBase := xarIfPatCond(pat, scrut, env, stbl, lang, isWild)
		baseTrue := xarStrEq2(condBase, "True", "true")
		pad := xarLangIndent(lang, lvl)
		bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarPatCollectBindsIn(pat, scrut, env, stbl, lang, nil)) }()
		env2, bndS := xarEmitPatBinds(bnds, alWrap((lvl + 1)), env, lang, nil)
		gstr := xarRenderGuardWithBinds(guard, bnds, env2, stbl, lang)
		c1 := func() any {
			if alTruthy(baseTrue) {
				return gstr
			} else if alEqual(lang, "py") {
				return alCat(condBase, " and ", gstr)
			} else {
				return alCat(condBase, " && ", gstr)
			}
		}()
		condS := xarPrependPrevNegs(prevConds, c1, lang)
		bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl, lang, nil)
		hdr := xarFmtIfHdr(pad, func() any {
			if alTruthy(first) {
				return "if"
			} else if alEqual(lang, "py") {
				return "elif"
			} else {
				return "} else if"
			}
		}(), condS, lang)
		return xarRenderIfMatchOrGuarded(scrut, alTail(alts), guard, body, rem, mode, lvl, env, stbl, lang, nil, isAdt, alCons(condBase, prevConds), alCons(bstr, alCons(bndS, alCons(hdr, acc))))
	}
}

// Format a JS/TS/Python/Rust `if` or `else if` header line, indenting multi-line conditions cleanly.
func xarFmtIfHdr(pad string, kw string, cstr string, lang string) string {
	if alEqual(lang, "py") {
		wc := xarIndentCont(xarWrapPyCond(cstr), pad)
		return alCat(pad, kw, " ", wc, ":\n")
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return alCat(pad, kw, " (", xarIndentCont(cstr, pad), ") {\n")
	} else {
		return alCat(pad, kw, " ", xarIndentCont(cstr, pad), " {\n")
	}
}

// Emit sequential return-mode `if` blocks for JS/TS `match` clauses so `:when` guards use bound
// local `const` declarations instead of giant inline arrow-function IIFEs.
func xarRenderJsRetMatchClauses(scrut any, clauses any, lvl any, env any, stbl any, lang any, isAdt any, acc any) any {
	if (clauses == nil) {
		return bytesConcat(reverse(alCons(alCat(xarLangIndent(lang, lvl), "return null;\n"), acc)))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			if alTruthy(xarPatHasOrBindsInP(pat, env, stbl)) {
				alts := xarPatExpandOrsIn(pat, env, stbl)
				if alTruthy(hasG) {
					return xarRenderIfMatchOrGuarded(scrut, alts, guard, body, rem, "ret", lvl, env, stbl, lang, true, isAdt, nil, acc)
				} else {
					return xarRenderJsRetMatchClauses(scrut, xarOrPlainClauses(alts, body, rem), lvl, env, stbl, lang, isAdt, acc)
				}
			} else {
				isWild := alOr(
					alEq(pat, alSym("_")),
					func() any {
						return alAnd(isAdt, func() any { return alEq(pat, true) })
					},
				)
				condBase := xarIfPatCond(pat, scrut, env, stbl, lang, isWild)
				baseTrue := alEqual(condBase, "true")
				isElse := alAnd((!alTruthy(hasG)), func() any { return baseTrue })
				pad := xarLangIndent(lang, lvl)
				pad1 := xarLangIndent(lang, alWrap((lvl + 1)))
				bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarPatCollectBindsIn(pat, scrut, env, stbl, lang, nil)) }()
				if alTruthy(isElse) {
					env2, bs0 := xarEmitPatBinds(bnds, lvl, env, lang, nil)
					b0 := xarRenderStmts(body, "ret", lvl, env2, stbl, lang, nil)
					return bytesConcat(reverse(alCons(b0, alCons(bs0, acc))))
				} else if (alTruthy(baseTrue) && alTruthy(hasG)) {
					if (bnds == nil) {
						gstr := xarRenderCond(guard, env, stbl, lang)
						hdr := xarFmtIfHdr(pad, "if", gstr, lang)
						bstr := xarRenderStmts(body, "ret", alWrap((lvl + 1)), env, stbl, lang, nil)
						blk := alCat(hdr, bstr, pad, "}\n")
						return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, alCons(blk, acc))
					} else {
						env2, bndS := xarEmitPatBinds(bnds, alWrap((lvl + 1)), env, lang, nil)
						gstr := xarRenderCond(guard, env2, stbl, lang)
						ghdr := xarFmtIfHdr(pad1, "if", gstr, lang)
						bstr := xarRenderStmts(body, "ret", alWrap((lvl + 2)), env2, stbl, lang, nil)
						blk := alCat(pad, "{\n", bndS, ghdr, bstr, pad1, "}\n", pad, "}\n")
						return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, alCons(blk, acc))
					}
				} else {
					env2, bndS := xarEmitPatBinds(bnds, alWrap((lvl + 1)), env, lang, nil)
					hdr := xarFmtIfHdr(pad, "if", condBase, lang)
					inner := func() any {
						if alTruthy(hasG) {
							gstr := xarRenderCond(guard, env2, stbl, lang)
							ghdr := xarFmtIfHdr(pad1, "if", gstr, lang)
							bstr := xarRenderStmts(body, "ret", alWrap((lvl + 2)), env2, stbl, lang, nil)
							return alCat(bndS, ghdr, bstr, pad1, "}\n")
						} else {
							return alCat(bndS, xarRenderStmts(body, "ret", alWrap((lvl + 1)), env2, stbl, lang, nil))
						}
					}()
					blk := alCat(hdr, inner, pad, "}\n")
					return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, alCons(blk, acc))
				}
			}
		}
	}
}

// Lower a `match` into an `if`/`elif`/`else` (or `if`/`else if`/`else`) statement chain across Python
// fallback, JS/TS, and Rust fallback.
func xarRenderIfMatchClauses(scrut any, clauses any, mode any, lvl any, env any, stbl any, lang any, first any, isAdt any, acc any) any {
	if (alTruthy(first) &&
		(acc == nil) &&
		alTruthy(xarStrEq2(lang, "js", "ts")) &&
		alEqual(mode, "ret")) {
		return xarRenderJsRetMatchClauses(scrut, clauses, lvl, env, stbl, lang, isAdt, nil)
	} else if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarLangIndent(lang, lvl)
			retNil := func() any {
				if alEqual(lang, "py") {
					if alTruthy(first) {
						return xarEmitRetStr("None", mode, lvl, lang)
					} else {
						return alCat(pad, "else:\n", xarEmitRetStr("None", mode, alWrap((lvl + 1)), lang))
					}
				} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
					if alTruthy(first) {
						return alCat(pad, "return null;\n")
					} else {
						return alCat(pad, "} else {\n", xarLangIndent(lang, alWrap((lvl + 1))), "return null;\n", pad, "}\n")
					}
				} else {
					if alTruthy(first) {
						return alCat(pad, "None\n")
					} else {
						return alCat(pad, "} else {\n", xarLangIndent(lang, alWrap((lvl + 1))), "None\n", pad, "}\n")
					}
				}
			}()
			return bytesConcat(reverse(alCons(retNil, acc)))
		} else {
			cls := func() any { if ((!alTruthy(first)) && (!(alEqual(lang, "py")))) { return alCons(alCat(xarLangIndent(lang, lvl), "}\n"), acc) }; return acc }()
			return bytesConcat(reverse(cls))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, first, isAdt, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			if alTruthy(xarPatHasOrBindsInP(pat, env, stbl)) {
				alts := xarPatExpandOrsIn(pat, env, stbl)
				if alTruthy(hasG) {
					return xarRenderIfMatchOrGuarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, lang, first, isAdt, nil, acc)
				} else {
					return xarRenderIfMatchClauses(scrut, xarOrPlainClauses(alts, body, rem), mode, lvl, env, stbl, lang, first, isAdt, acc)
				}
			} else {
				isWild := alOr(
					alEq(pat, alSym("_")),
					func() any {
						return alAnd(isAdt, func() any { return alEq(pat, true) })
					},
				)
				condBase := xarIfPatCond(pat, scrut, env, stbl, lang, isWild)
				baseTrue := xarStrEq2(condBase, "True", "true")
				isElse := alAnd((!alTruthy(hasG)), func() any { return baseTrue })
				pad := xarLangIndent(lang, lvl)
				bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarPatCollectBindsIn(pat, scrut, env, stbl, lang, nil)) }()
				env2, bndS := xarEmitPatBinds(bnds, alWrap((lvl + 1)), env, lang, nil)
				gstr := func() any { if alTruthy(hasG) { return xarRenderGuardWithBinds(guard, bnds, env2, stbl, lang) }; return nil }()
				condS := func() any {
					if (!alTruthy(hasG)) {
						return condBase
					} else if alTruthy(baseTrue) {
						return gstr
					} else if alEqual(lang, "py") {
						return xarFmtBinChain([]any{condBase, gstr}, "and", "    ", 96)
					} else {
						return xarFmtBinChain([]any{condBase, gstr}, "&&", xarLangUnit(lang), 96)
					}
				}()
				bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl, lang, nil)
				if alEqual(lang, "py") {
					hdr := func() any {
						if (alTruthy(first) && alTruthy(isElse)) {
							return nil
						} else if alTruthy(first) {
							return xarFmtIfHdr(pad, "if", condS, "py")
						} else if alTruthy(isElse) {
							return alCat(pad, "else:\n")
						} else {
							return xarFmtIfHdr(pad, "elif", condS, "py")
						}
					}()
					if (hdr == nil) {
						b0 := xarRenderStmts(body, mode, lvl, env2, stbl, lang, nil)
						_e, bs0 := xarEmitPatBinds(bnds, lvl, env, lang, nil)
						return bytesConcat(reverse(alCons(b0, alCons(bs0, acc))))
					} else if alTruthy(isElse) {
						return bytesConcat(reverse(alCons(bstr, alCons(bndS, alCons(hdr, acc)))))
					} else {
						return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, nil, isAdt, alCons(bstr, alCons(bndS, alCons(hdr, acc))))
					}
				} else if (alTruthy(first) && alTruthy(isElse)) {
					_e, bs0 := xarEmitPatBinds(bnds, lvl, env, lang, nil)
					b0 := xarRenderStmts(body, mode, lvl, env2, stbl, lang, nil)
					return bytesConcat(reverse(alCons(b0, alCons(bs0, acc))))
				} else {
					hdr := func() any {
						if alTruthy(first) {
							return xarFmtIfHdr(pad, "if", condS, lang)
						} else if alTruthy(isElse) {
							return alCat(pad, "} else {\n")
						} else {
							return xarFmtIfHdr(pad, "} else if", condS, lang)
						}
					}()
					if alTruthy(isElse) {
						endb := alCat(pad, "}\n")
						return bytesConcat(reverse(alCons(endb, alCons(bstr, alCons(bndS, alCons(hdr, acc))))))
					} else {
						return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, nil, isAdt, alCons(bstr, alCons(bndS, alCons(hdr, acc))))
					}
				}
			}
		}
	}
}

// Rust native `match` pattern check & compiler
// Check whether a pattern can be lowered to a native Rust `match` arm (literals, wildcards, `or`,
// structs/ADT variants).
func xarRustPatOkInP(pat any, env any, stbl any, isLast any) any {
	if ((pat == nil) ||
		alEq(pat, true) ||
		numberp(pat) ||
		alTruthy(xarFiniteF64P(pat)) ||
		stringp(pat)) {
		return true
	} else if symbolp(pat) {
		nm := alStr(pat)
		return alOr(
			alEqual(nm, "_"),
			func() any {
				return alOr(
					alEqual(nm, "nil"),
					func() any {
						return alOr(
							alEqual(nm, "t"),
							func() any {
								return alOr(xarAdtZeroFieldInP(pat, env, stbl), func() any { return isLast })
							},
						)
					},
				)
			},
		)
	} else if (!pairp(pat)) {
		return nil
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
		return nil
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return alAnd(
				xarOrSameVarsInP(args, env, stbl),
				func() any {
					return xarRustPatsOkInP(args, env, stbl, isLast)
				},
			)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			return alAnd(
				(xarProperListLen(args) == xarProperListLen(xarStblGetFieldsIn(hn, env, stbl))),
				func() any {
					return xarRustPatsOkInP(args, env, stbl, true)
				},
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verify that every sub-pattern in a list is eligible for native Rust `match` compilation.
func xarRustPatsOkInP(ps any, env any, stbl any, isLast any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(xarRustPatOkInP(alHead(ps), env, stbl, isLast)) {
		return xarRustPatsOkInP(alTail(ps), env, stbl, isLast)
	} else {
		return nil
	}
}

// Determine whether all clauses of a `match` can use native Rust `match` syntax rather than an
// `if`/`else if` fallback.
func xarRustMatchAllOkInP(clauses any, env any, stbl any) any {
	if (clauses == nil) {
		return true
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return nil
		} else {
			pat, hasG, _g, _b := xarSplitMatchClause(cl)
			if alTruthy(xarRustPatOkInP(pat, env, stbl, alOr((rem == nil), func() any { return hasG }))) {
				return xarRustMatchAllOkInP(rem, env, stbl)
			} else {
				return nil
			}
		}
	}
}

// Compile a pattern into native Rust `match` pattern syntax, qualifying ADT variants with
// `Enum::Variant`.
func xarRustCompilePatIn(pat any, env any, stbl any, shared any) any {
	if (pat == nil) {
		return alValues("None", env)
	} else if alEq(pat, true) {
		return alValues("true", env)
	} else if (numberp(pat) || f64p(pat)) {
		return alValues(xarNumLit(pat, "rust"), env)
	} else if stringp(pat) {
		return alValues(xarEscapeStr(pat), env)
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "_") {
			return alValues("_", env)
		} else if alEqual(nm, "nil") {
			return alValues("None", env)
		} else if alEqual(nm, "t") {
			return alValues("true", env)
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			ak, _bk, _m, tmod := xarResolveAdtVar(nm, env, stbl)
			kw := xarStblKw(stbl, "rust")
			sname := xarLookupPascalIn(nm, env, stbl, kw, "rust")
			enumRaw := alGet(stbl, ak)
			enumKey := func() any { if (tmod == nil) { return enumRaw }; return alCat(tmod, "/", enumRaw) }()
			return alValues(alCat(xarLookupPascalIn(enumKey, env, stbl, kw, "rust"), "::", sname), env)
		} else if ((!(shared == nil)) && alHas(shared, nm)) {
			return alValues(alGet(shared, nm), env)
		} else {
			vn, env2 := xarEnvAlloc(pat, env, "rust", true)
			return alValues(vn, env2)
		}
	} else if (pairp(pat) && symbolp(alHead(pat))) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			if (args == nil) {
				return alValues("_", env)
			} else {
				p0, env1 := xarRustCompilePatIn(alHead(args), env, stbl, shared)
				v0 := xarPatBindVarsIn(alHead(args), env, stbl, map[any]any{})
				orSh := xarSharedAddVars(mapKeys(v0), xarEnvRmap(env1), func() any { if (shared == nil) { return map[any]any{} }; return shared }())
				ps, env2 := xarRustCompilePatListIn(alTail(args), env1, stbl, orSh, []any{p0})
				return alValues(stringJoin(ps, " | "), env2)
			}
		} else {
			ak, _bk, _m, tmod := xarResolveAdtVar(hn, env, stbl)
			kw := xarStblKw(stbl, "rust")
			sname := xarLookupPascalIn(hn, env, stbl, kw, "rust")
			ctor := func() any {
				if (!(ak == nil)) {
					enumRaw := alGet(stbl, ak)
					enumKey := func() any { if (tmod == nil) { return enumRaw }; return alCat(tmod, "/", enumRaw) }()
					return alCat(xarLookupPascalIn(enumKey, env, stbl, kw, "rust"), "::", sname)
				} else {
					return sname
				}
			}()
			ps, env2 := xarRustCompilePatListIn(args, env, stbl, shared, nil)
			if ((!(ak == nil)) && (ps == nil)) {
				return alValues(ctor, env2)
			} else {
				return alValues(alCat(ctor, "(", stringJoin(ps, ", "), ")"), env2)
			}
		}
	} else {
		return alValues("_", env)
	}
}

// Compile a list of sub-patterns for Rust `match`, threading lexical variable allocations.
func xarRustCompilePatListIn(pats any, env any, stbl any, shared any, acc any) (any, any) {
	if (pats == nil) {
		return reverse(acc), env
	} else {
		ps, env2 := xarRustCompilePatIn(alHead(pats), env, stbl, shared)
		return xarRustCompilePatListIn(alTail(pats), env2, stbl, shared, alCons(ps, acc))
	}
}

func xarRustCompilePat(pat any, env any, stbl any) any {
	return xarRustCompilePatIn(pat, env, stbl, nil)
}

// Emit Rust `match` arms with optional `if` guards and an exhaustive `_ => ...` fallback when the
// last arm is guarded.
func xarRenderRustMatchClauses(clauses any, mode any, lvl any, env any, stbl any, isAdt any, lastGuarded any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if alTruthy(lastGuarded) { return alCons(alCat(xarIndent(lvl), "_ => ", func() any { if alEqual(mode, "void") { return "{}\n" }; return "None\n" }()), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderRustMatchClauses(rem, mode, lvl, env, stbl, isAdt, lastGuarded, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			isWild := alOr(
				alEq(pat, alSym("_")),
				func() any {
					return alAnd(isAdt, func() any { return alEq(pat, true) })
				},
			)
			pstr, env2 := func() any { if alTruthy(isWild) { return alValues("_", env) }; return xarRustCompilePat(pat, env, stbl) }()
			pad := xarIndent(lvl)
			gpart := func() any { if alTruthy(hasG) { return alCat(" if ", xarRenderCond(guard, env2, stbl, "rust")) }; return "" }()
			hdr := alCat(pad, pstr, gpart, " => {\n")
			b1 := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			bstr := xarRenderStmts(b1, mode, alWrap((lvl + 1)), env2, stbl, "rust", nil)
			endb := alCat(pad, "}\n")
			return xarRenderRustMatchClauses(rem, mode, lvl, env, stbl, isAdt, hasG, alCons(endb, alCons(bstr, alCons(hdr, acc))))
		}
	}
}

// Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
// return expression.
func xarEmitRetStr(s any, mode any, lvl any, lang any) any {
	pad := xarLangIndent(lang, lvl)
	s2 := xarIndentCont(s, pad)
	if alEqual(mode, "void") {
		if alEqual(lang, "py") {
			return alCat(pad, s2, "\n")
		} else {
			return alCat(pad, s2, ";\n")
		}
	} else if alEqual(mode, "result") {
		if alEqual(lang, "py") {
			return alCat(pad, "result = ", s2, "\n")
		} else {
			return alCat(pad, "let result = ", s2, ";\n")
		}
	} else if alEqual(lang, "py") {
		return alCat(pad, "return ", s2, "\n")
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return alCat(pad, "return ", s2, ";\n")
	} else {
		return alCat(pad, s2, "\n")
	}
}

// Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
// string in brace languages).
func xarEmitPass(mode any, lvl any, lang any) any {
	pad := xarLangIndent(lang, lvl)
	if (!(alEqual(mode, "void"))) {
		return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
	} else if alEqual(lang, "py") {
		return alCat(pad, "pass\n")
	} else {
		return ""
	}
}

// Unwrap an Alien function type `(fn (P...) R)` (ignoring `!` or `(struct ...)` wrappers) into
// `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
func xarUnwrapFnType(ty any) (any, any, any) {
	if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		if (alEqual(hn, "struct") && pairp(args) && (alTail(args) == nil)) {
			return xarUnwrapFnType(alHead(args))
		} else if (alTruthy(xarStrEq2(hn, "fn", "function")) &&
			pairp(args) &&
			alTruthy(xarProperListP(alHead(args))) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil)) {
			return true, alHead(args), alHead(alTail(args))
		} else {
			return nil, nil, nil
		}
	} else {
		return nil, nil, nil
	}
}

// Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`).
func xarFmtRustClosureParams(ps any, ptys any, acc any) any {
	if (ps == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarFmtRustClosureParams(alTail(ps), alTail(ptys), alCons(alCat(alHead(ps), ": ", alHead(ptys)), acc))
	}
}

// Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
// and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
func xarRenderRustTypedLambda(params any, body any, fnPtys any, fnRty any, env any, stbl any) any {
	ps, hasRest, env2 := xarBindParams(params, env, stbl, "rust")
	kw := xarEnvKw(env)
	stblDyn := xarStblRustDyn(stbl, "rust")
	rptys := xarRenderTypeListIn(fnPtys, "rust", kw, env, stblDyn, nil)
	if ((!alTruthy(hasRest)) && (xarProperListLen(ps) == xarProperListLen(rptys))) {
		rIsFn, _rp, _rr := xarUnwrapFnType(fnRty)
		pstr := xarFmtRustClosureParams(ps, rptys, nil)
		rstr := func() any { if alTruthy(rIsFn) { return "" }; return alCat(" -> ", xarRenderTypeIn(fnRty, "rust", kw, env, stblDyn)) }()
		b1 := func() any { if (body == nil) { return []any{nil} }; return body }()
		bstr := xarRenderStmts(b1, "ret", 1, env2, stbl, "rust", nil)
		return alCat("(|", pstr, "|", rstr, " {\n", bstr, "})")
	} else {
		return xarRenderLambdaExpr(params, body, env, stbl, "rust")
	}
}

// Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
// direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided.
func xarRenderLetRhs(rhs any, hasTy any, ty any, env any, stbl any, lang any) any {
	if (alTruthy(hasTy) &&
		alEqual(lang, "rust") &&
		pairp(rhs) &&
		symbolp(alHead(rhs)) &&
		alEqual(alStr(alHead(rhs)), "lambda") &&
		pairp(alTail(rhs))) {
		isFn, ptys, rty := xarUnwrapFnType(ty)
		if alTruthy(isFn) {
			return xarRenderRustTypedLambda(alHead(alTail(rhs)), alTail(alTail(rhs)), ptys, rty, env, stbl)
		} else {
			return xarRenderExpr(rhs, env, stbl, lang)
		}
	} else {
		return xarRenderExpr(rhs, env, stbl, lang)
	}
}

// Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
// types that `rustc` rejects with E0562 while preserving concrete and container types.
func xarRenderLetType(ty any, lang any, kw any, env any, stbl any) any {
	ts := xarRenderTypeIn(ty, lang, kw, env, stbl)
	if (alEqual(lang, "rust") && (alLen(ts) >= 5) && alEqual(alSub(ts, 0, 5), "impl ")) {
		return nil
	} else {
		return ts
	}
}

// Flatten `let` bindings into statements (parallel evaluation on outer-env!)
func xarLetPrepLoop(bnds any, outerEnv any, env any, stbl any, lang any, dedup any, accBnds any) (any, any) {
	if (bnds == nil) {
		return reverse(accBnds), env
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		rstr := xarRenderLetRhs(rhs, hasTy, ty, outerEnv, stbl, lang)
		nm, env2 := xarEnvAllocWild(sym, env, lang, dedup)
		tyS := func() any { if alTruthy(hasTy) { return xarRenderLetType(ty, lang, xarEnvKw(env), outerEnv, stbl) }; return nil }()
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		return xarLetPrepLoop(alTail(bnds), outerEnv, env2, stbl, lang, dedup, alCons([]any{nm, rstr, tyS, isU}, accBnds))
	}
}

// Format a single local binding line with optional gradual type annotation and `!unique` trailing
// comment.
func xarEmitLetLine(nm any, rstr any, tyS any, isU any, pad any, lang any) any {
	r2 := xarIndentCont(rstr, pad)
	tann := func() any { if (tyS == nil) { return "" }; return alCat(": ", tyS) }()
	ucmt := func() any { if alTruthy(isU) { return func() any { if alEqual(lang, "py") { return "  # !unique" }; return " // !unique" }() }; return "" }()
	if alEqual(lang, "py") {
		return alCat(pad, nm, tann, " = ", r2, ucmt, "\n")
	} else if alEqual(lang, "js") {
		return alCat(pad, "const ", nm, " = ", r2, ";", ucmt, "\n")
	} else if alEqual(lang, "ts") {
		return alCat(pad, "const ", nm, tann, " = ", r2, ";", ucmt, "\n")
	} else {
		return alCat(pad, "let ", nm, tann, " = ", r2, ";", ucmt, "\n")
	}
}

// Render a prepared list of parallel `let` bindings into indented target-language declaration
// statements.
func xarEmitLetBnds(pbnds any, lvl any, lang any, acc any) any {
	if (pbnds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		b := alHead(pbnds)
		nm := alAt(b, 0)
		rstr := alAt(b, 1)
		tyS := alAt(b, 2)
		isU := alVecGetOr(b, 3, nil)
		pad := xarLangIndent(lang, lvl)
		line := xarEmitLetLine(nm, rstr, tyS, isU, pad, lang)
		return xarEmitLetBnds(alTail(pbnds), lvl, lang, alCons(line, acc))
	}
}

// Flatten `let*` bindings sequentially (tail-recursive!)
func xarLetstarEmitLoop(bnds any, lvl any, env any, stbl any, lang any, acc any) (any, any) {
	if (bnds == nil) {
		return env, bytesConcat(reverse(acc))
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		rstr := xarRenderLetRhs(rhs, hasTy, ty, env, stbl, lang)
		tyS := func() any { if alTruthy(hasTy) { return xarRenderLetType(ty, lang, xarEnvKw(env), env, stbl) }; return nil }()
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		nm, env2 := xarEnvAllocWild(sym, env, lang, true)
		pad := xarLangIndent(lang, lvl)
		line := xarEmitLetLine(nm, rstr, tyS, isU, pad, lang)
		return xarLetstarEmitLoop(alTail(bnds), lvl, env2, stbl, lang, alCons(line, acc))
	}
}

// Allocate fresh lexical binder names for each target variable of an `mv-let`/`bind` destructuring.
func xarMvletBindLoop(vars any, env any, lang any, acc any) (any, any) {
	if (vars == nil) {
		return reverse(acc), env
	} else {
		sym, _ht, _ty := xarSplitLetLhs(alHead(vars))
		nm, env2 := xarEnvAllocWild(sym, env, lang, true)
		return xarMvletBindLoop(alTail(vars), env2, lang, alCons(nm, acc))
	}
}

// Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
// destructuring, or Rust tuple destructuring.
func xarEmitMvlet(vars any, prod any, lvl any, env any, stbl any, lang any) (any, any) {
	pstr := xarRenderExpr(prod, env, stbl, lang)
	pad := xarLangIndent(lang, lvl)
	if ((vars == nil) || (!alTruthy(xarProperListP(vars)))) {
		return env, xarEmitRetStr(pstr, "void", lvl, lang)
	} else {
		nms, env2 := xarMvletBindLoop(vars, env, lang, nil)
		line := func() any {
			if alEqual(lang, "py") {
				if (alTail(nms) == nil) {
					return alCat(pad, alHead(nms), " = ", pstr, "\n")
				} else {
					return alCat(pad, stringJoin(nms, ", "), " = ", pstr, "\n")
				}
			} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
				return alCat(pad, "const [", stringJoin(nms, ", "), "] = ", pstr, ";\n")
			} else {
				return alCat(pad, "let (", stringJoin(nms, ", "), ") = ", pstr, ";\n")
			}
		}()
		return env2, line
	}
}

// If / Cond statement renderer (with elif / else if flattening!)
// Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
// if`/`else`) chains.
func xarRenderIfChain(tst any, thn any, els any, mode any, lvl any, env any, stbl any, lang any, isFirst any, acc any) any {
	pad := xarLangIndent(lang, lvl)
	cstr := xarRenderCond(tst, env, stbl, lang)
	hdr := xarFmtIfHdr(pad, func() any {
		if alTruthy(isFirst) {
			return "if"
		} else if alEqual(lang, "py") {
			return "elif"
		} else {
			return "} else if"
		}
	}(), cstr, lang)
	thnS := xarRenderStmts([]any{thn}, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
	acc1 := alCons(thnS, alCons(hdr, acc))
	if (pairp(els) &&
		symbolp(alHead(els)) &&
		alEq(alHead(els), alSym("if")) &&
		(xarProperListLen(alTail(els)) >= 2)) {
		ea := alTail(els)
		et := alHead(ea)
		eth := alHead(alTail(ea))
		eel := func() any { if pairp(alTail(alTail(ea))) { return alHead(alTail(alTail(ea))) }; return nil }()
		return xarRenderIfChain(et, eth, eel, mode, lvl, env, stbl, lang, nil, acc1)
	} else if ((els == nil) && alEqual(mode, "void")) {
		if alEqual(lang, "py") {
			return bytesConcat(reverse(acc1))
		} else {
			return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc1)))
		}
	} else {
		ehdr := func() any { if alEqual(lang, "py") { return alCat(pad, "else:\n") }; return alCat(pad, "} else {\n") }()
		elsS := xarRenderStmts([]any{els}, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
		acc2 := alCons(elsS, alCons(ehdr, acc1))
		if alEqual(lang, "py") {
			return bytesConcat(reverse(acc2))
		} else {
			return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc2)))
		}
	}
}

// Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
// the final `else` branch.
func xarRenderCondChain(clauses any, mode any, lvl any, env any, stbl any, lang any, isFirst any, acc any) any {
	if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarLangIndent(lang, lvl)
			retS := xarEmitRetStr(xarLitNil(lang), mode, alWrap((lvl + 1)), lang)
			tail := func() any {
				if alEqual(lang, "py") {
					if alTruthy(isFirst) {
						return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
					} else {
						return alCat(pad, "else:\n", retS)
					}
				} else {
					if alTruthy(isFirst) {
						return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
					} else {
						return alCat(pad, "} else {\n", retS, pad, "}\n")
					}
				}
			}()
			return bytesConcat(reverse(alCons(tail, acc)))
		} else if (alTruthy(isFirst) || alEqual(lang, "py")) {
			return bytesConcat(reverse(acc))
		} else {
			return bytesConcat(reverse(alCons(alCat(xarLangIndent(lang, lvl), "}\n"), acc)))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, isFirst, acc)
		} else {
			tst := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{tst} }; return alTail(cl) }()
			isElse := (alEq(tst, true) ||
				(pairp(tst) && alEq(alHead(tst), alSym("quote")) && alEq(alHead(alTail(tst)), true)))
			pad := xarLangIndent(lang, lvl)
			if alTruthy(isElse) {
				if alTruthy(isFirst) {
					b0 := xarRenderStmts(body, mode, lvl, env, stbl, lang, nil)
					return bytesConcat(reverse(alCons(b0, acc)))
				} else {
					hdr := func() any { if alEqual(lang, "py") { return alCat(pad, "else:\n") }; return alCat(pad, "} else {\n") }()
					bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
					acc2 := alCons(bstr, alCons(hdr, acc))
					if alEqual(lang, "py") {
						return bytesConcat(reverse(acc2))
					} else {
						return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc2)))
					}
				}
			} else {
				cstr := xarRenderCond(tst, env, stbl, lang)
				hdr := xarFmtIfHdr(pad, func() any {
					if alTruthy(isFirst) {
						return "if"
					} else if alEqual(lang, "py") {
						return "elif"
					} else {
						return "} else if"
					}
				}(), cstr, lang)
				bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, nil, alCons(bstr, alCons(hdr, acc)))
			}
		}
	}
}

// `case` statement helpers
// Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
// expressible in Python/Rust native `match`.
func xarPyLitKeyP(k any) any {
	return alOr(
		(k == nil),
		func() any {
			return alOr(
				alEq(k, true),
				func() any {
					return alOr(numberp(k), func() any { return alOr(xarFiniteF64P(k), func() any { return stringp(k) }) })
				},
			)
		},
	)
}

// Check whether every key in a multi-key `case` clause is a native-matchable literal.
func xarPyLitKeysP(ks any) any {
	if (ks == nil) {
		return true
	} else if (pairp(ks) && alTruthy(xarPyLitKeyP(alHead(ks)))) {
		return xarPyLitKeysP(alTail(ks))
	} else {
		return nil
	}
}

// Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
// lists, default only in last position).
func xarPyCaseMatchOkP(clauses any) any {
	if (clauses == nil) {
		return true
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return nil
		} else {
			kpat := alHead(cl)
			if alTruthy(xarCaseDefaultP(kpat)) {
				return (alTail(clauses) == nil)
			} else if (kpat == nil) {
				return nil
			} else if pairp(kpat) {
				return alAnd(
					(!(kpat == nil)),
					func() any {
						return alAnd(xarPyLitKeysP(kpat), func() any { return xarPyCaseMatchOkP(alTail(clauses)) })
					},
				)
			} else {
				return alAnd(xarPyLitKeyP(kpat), func() any { return xarPyCaseMatchOkP(alTail(clauses)) })
			}
		}
	}
}

// Render a single literal `case` key into a Python `match` pattern token.
func xarPyLitPatStr(k any) any {
	if (k == nil) {
		return "None"
	} else if alEq(k, true) {
		return "True"
	} else if (numberp(k) || f64p(k)) {
		return xarNumLit(k, "py")
	} else if stringp(k) {
		return xarEscapeStr(k)
	} else {
		return "_"
	}
}

// Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern.
func xarPyLitPatList(ks any, acc any) any {
	if (ks == nil) {
		return stringJoin(reverse(acc), " | ")
	} else {
		return xarPyLitPatList(alTail(ks), alCons(xarPyLitPatStr(alHead(ks)), acc))
	}
}

// Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
// default in value modes.
func xarRenderPyCaseMatch(clauses any, mode any, lvl any, env any, stbl any, hasElse any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if ((!alTruthy(hasElse)) && (!(alEqual(mode, "void")))) { return alCons(alCat(xarIndent(lvl), "case _:\n", xarEmitRetStr("None", mode, alWrap((lvl + 1)), "py")), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderPyCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pstr := func() any { if alTruthy(isElse) { return "_" }; return xarPyLitPatList(xarCaseKeys(kpat), nil) }()
			hdr := alCat(xarIndent(lvl), "case ", pstr, ":\n")
			bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, "py", nil)
			return xarRenderPyCaseMatch(rem, mode, lvl, env, stbl, alOr(hasElse, func() any { return isElse }), alCons(bstr, alCons(hdr, acc)))
		}
	}
}

// Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
// a non-final default clause.
func xarRenderCaseIf(kvar any, clauses any, mode any, lvl any, env any, stbl any, lang any, first any, acc any) any {
	if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarLangIndent(lang, lvl)
			if alEqual(lang, "py") {
				tail := func() any { if alTruthy(first) { return xarEmitRetStr("None", mode, lvl, lang) }; return alCat(pad, "else:\n", xarEmitRetStr("None", mode, alWrap((lvl + 1)), lang)) }()
				return bytesConcat(reverse(alCons(tail, acc)))
			} else {
				tail := func() any { if alTruthy(first) { return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang) }; return alCat(pad, "} else {\n", xarEmitRetStr(xarLitNil(lang), mode, alWrap((lvl + 1)), lang), pad, "}\n") }()
				return bytesConcat(reverse(alCons(tail, acc)))
			}
		} else if (alTruthy(first) || alEqual(lang, "py")) {
			return bytesConcat(reverse(acc))
		} else {
			return bytesConcat(reverse(alCons(alCat(xarLangIndent(lang, lvl), "}\n"), acc)))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, first, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pad := xarLangIndent(lang, lvl)
			if alTruthy(isElse) {
				if alTruthy(first) {
					b0 := xarRenderStmts(body, mode, lvl, env, stbl, lang, nil)
					return bytesConcat(reverse(alCons(b0, acc)))
				} else {
					hdr := func() any { if alEqual(lang, "py") { return alCat(pad, "else:\n") }; return alCat(pad, "} else {\n") }()
					bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
					acc2 := alCons(bstr, alCons(hdr, acc))
					if alEqual(lang, "py") {
						return bytesConcat(reverse(acc2))
					} else {
						return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc2)))
					}
				}
			} else {
				keys := xarCaseKeys(kpat)
				eqOp := func() any { if alTruthy(xarStrEq2(lang, "js", "ts")) { return " === " }; return " == " }()
				orOp := func() any { if alEqual(lang, "py") { return " or " }; return " || " }()
				condS := func() any { if (keys == nil) { return xarLitFalse(lang) }; return xarCaseIfCond(kvar, keys, eqOp, orOp, lang, nil) }()
				hdr := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, func() any { if alTruthy(first) { return "if " }; return "elif " }(), condS, ":\n")
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, func() any { if alTruthy(first) { return "if (" }; return "} else if (" }(), condS, ") {\n")
					} else {
						return alCat(pad, func() any { if alTruthy(first) { return "if " }; return "} else if " }(), condS, " {\n")
					}
				}()
				bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, nil, alCons(bstr, alCons(hdr, acc)))
			}
		}
	}
}

// Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause.
func xarCaseIfCond(kvar any, keys any, eqOp any, orOp any, lang any, acc any) any {
	if (keys == nil) {
		return stringJoin(reverse(acc), orOp)
	} else {
		chk := func() any { if alEqual(lang, "py") { return alCat("al_equal(", kvar, ", ", xarRenderQuote(alHead(keys), lang), ")") }; return alCat(kvar, eqOp, xarRenderQuote(alHead(keys), lang)) }()
		return xarCaseIfCond(kvar, alTail(keys), eqOp, orOp, lang, alCons(chk, acc))
	}
}

// Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch.
func xarJsSwitchLabels(keys any, pad any, lang any, acc any) any {
	if (keys == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarJsSwitchLabels(alTail(keys), pad, lang, alCons(alCat(pad, "case ", xarRenderQuote(alHead(keys), lang), ":\n"), acc))
	}
}

// Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
// match Alien's ordered dispatch.
func xarRenderJsSwitch(clauses any, mode any, lvl any, env any, stbl any, lang any, hasDef any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if ((!alTruthy(hasDef)) && alEqual(mode, "ret")) { return alCons(alCat(xarLangIndent(lang, lvl), "default: {\n", xarLangIndent(lang, alWrap((lvl + 1))), "return null;\n", xarLangIndent(lang, lvl), "}\n"), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pad := xarLangIndent(lang, lvl)
			keys := func() any { if alTruthy(isElse) { return nil }; return xarCaseKeys(kpat) }()
			if ((!alTruthy(isElse)) && (keys == nil)) {
				return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc)
			} else if (alTruthy(isElse) && alTruthy(hasDef)) {
				return xarRenderJsSwitch(nil, mode, lvl, env, stbl, lang, hasDef, acc)
			} else {
				lbls := func() any { if alTruthy(isElse) { return alCat(pad, "default:\n") }; return xarJsSwitchLabels(keys, pad, lang, nil) }()
				open := alCat(pad, "{\n")
				bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				brk := func() any { if (alEqual(mode, "void") && (!alTruthy(isElse))) { return alCat(xarLangIndent(lang, alWrap((lvl + 1))), "break;\n") }; return "" }()
				cls := alCat(pad, "}\n")
				return xarRenderJsSwitch(func() any { if alTruthy(isElse) { return nil }; return rem }(), mode, lvl, env, stbl, lang, alOr(hasDef, func() any { return isElse }), alCons(cls, alCons(brk, alCons(bstr, alCons(open, alCons(lbls, acc))))))
			}
		}
	}
}

// Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
// so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
func xarPyCaseNoNumKeyP(k any) any {
	return ((k == nil) || alEq(k, true) || stringp(k))
}

func xarPyCaseNoNumKeysP(ks any) any {
	if (ks == nil) {
		return true
	} else if (pairp(ks) && alTruthy(xarPyCaseNoNumKeyP(alHead(ks)))) {
		return xarPyCaseNoNumKeysP(alTail(ks))
	} else {
		return nil
	}
}

func xarPyCaseMatchSafeP(clauses any) any {
	if (clauses == nil) {
		return true
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return nil
		} else {
			kpat := alHead(cl)
			if alTruthy(xarCaseDefaultP(kpat)) {
				return (alTail(clauses) == nil)
			} else if (kpat == nil) {
				return nil
			} else if pairp(kpat) {
				return alAnd(xarPyCaseNoNumKeysP(kpat), func() any { return xarPyCaseMatchSafeP(alTail(clauses)) })
			} else {
				return alAnd(xarPyCaseNoNumKeyP(kpat), func() any { return xarPyCaseMatchSafeP(alTail(clauses)) })
			}
		}
	}
}

// Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
// `if`/`elif` fallback.
func xarRenderCaseStmt(key any, clauses any, mode any, lvl any, env any, stbl any, lang any) any {
	kstr := xarRenderExpr(key, env, stbl, lang)
	pad := xarLangIndent(lang, lvl)
	if alEqual(lang, "py") {
		if alTruthy(xarPyCaseMatchSafeP(clauses)) {
			return alCat(pad, "match ", kstr, ":\n", xarRenderPyCaseMatch(clauses, mode, alWrap((lvl + 1)), env, stbl, nil, nil))
		} else {
			kv, env2 := xarEnvAlloc(alSym("__xar_case_k"), env, "py", true)
			return alCat(pad, kv, " = ", kstr, "\n", xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "py", true, nil))
		}
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return alCat(pad, "switch (", kstr, ") {\n", xarRenderJsSwitch(clauses, mode, alWrap((lvl + 1)), env, stbl, lang, nil, nil), pad, "}\n")
	} else {
		if alTruthy(xarPyCaseMatchOkP(clauses)) {
			return alCat(pad, "match ", kstr, " {\n", xarRenderRustCaseMatch(clauses, mode, alWrap((lvl + 1)), env, stbl, nil, nil), pad, "}\n")
		} else {
			kv, env2 := xarEnvAlloc(alSym("__xar_case_k"), env, "rust", true)
			return alCat(pad, "let ", kv, " = ", kstr, ";\n", xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "rust", true, nil))
		}
	}
}

// Render a single literal `case` key into a Rust `match` pattern token.
func xarRustLitPatStr(k any) any {
	if (k == nil) {
		return "None"
	} else if alEq(k, true) {
		return "true"
	} else if (numberp(k) || f64p(k)) {
		return xarNumLit(k, "rust")
	} else if stringp(k) {
		return xarEscapeStr(k)
	} else {
		return "_"
	}
}

// Join multiple literal `case` keys into a Rust `k1 | k2` pattern.
func xarRustLitPatList(ks any, acc any) any {
	if (ks == nil) {
		return stringJoin(reverse(acc), " | ")
	} else {
		return xarRustLitPatList(alTail(ks), alCons(xarRustLitPatStr(alHead(ks)), acc))
	}
}

// Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
// default clause exists.
func xarRenderRustCaseMatch(clauses any, mode any, lvl any, env any, stbl any, hasElse any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if (!alTruthy(hasElse)) { return alCons(alCat(xarIndent(lvl), "_ => ", func() any { if alEqual(mode, "ret") { return "None,\n" }; return "{},\n" }()), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderRustCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pstr := func() any { if alTruthy(isElse) { return "_" }; return xarRustLitPatList(xarCaseKeys(kpat), nil) }()
			pad := xarIndent(lvl)
			hdr := alCat(pad, pstr, " => {\n")
			bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, "rust", nil)
			cls := alCat(pad, "}\n")
			return xarRenderRustCaseMatch(rem, mode, lvl, env, stbl, alOr(hasElse, func() any { return isElse }), alCons(cls, alCons(bstr, alCons(hdr, acc))))
		}
	}
}

// Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
// `if`-chain per target.
func xarRenderMatchClausesOnVar(mv any, clauses any, mode any, lvl any, env2 any, stbl any, lang any, isAdt any) any {
	if alEqual(lang, "py") {
		if alTruthy(xarPyMatchAllOkInP(clauses, env2, stbl)) {
			return alCat(xarLangIndent(lang, lvl), "match ", mv, ":\n", xarRenderPyMatchClauses(clauses, mode, alWrap((lvl + 1)), env2, stbl, isAdt, nil))
		} else {
			return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, nil)
		}
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, nil)
	} else if alTruthy(xarRustMatchAllOkInP(clauses, env2, stbl)) {
		return alCat(xarLangIndent(lang, lvl), "match ", mv, " {\n", xarRenderRustMatchClauses(clauses, mode, alWrap((lvl + 1)), env2, stbl, isAdt, nil, nil), xarLangIndent(lang, lvl), "}\n")
	} else {
		return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, isAdt, nil)
	}
}

// Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
// JS/TS/fallback `if`-chain.
func xarRenderMatchStmt(scrut any, clauses any, mode any, lvl any, env any, stbl any, lang any) any {
	sstr := xarRenderExpr(scrut, env, stbl, lang)
	pad := xarLangIndent(lang, lvl)
	isAdt := xarMatchAdtInP(clauses, env, stbl)
	if alEqual(lang, "py") {
		if alTruthy(xarPyMatchAllOkInP(clauses, env, stbl)) {
			return alCat(pad, "match ", sstr, ":\n", xarRenderPyMatchClauses(clauses, mode, alWrap((lvl + 1)), env, stbl, isAdt, nil))
		} else {
			mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, "py", true)
			return alCat(pad, mv, " = ", sstr, "\n", xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, nil))
		}
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, lang, true)
		return alCat(pad, "const ", mv, " = ", sstr, ";\n", xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, nil))
	} else if alTruthy(xarRustMatchAllOkInP(clauses, env, stbl)) {
		return alCat(pad, "match ", sstr, " {\n", xarRenderRustMatchClauses(clauses, mode, alWrap((lvl + 1)), env, stbl, isAdt, nil, nil), pad, "}\n")
	} else {
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, "rust", true)
		return alCat(pad, "let ", mv, " = ", sstr, ";\n", xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, isAdt, nil))
	}
}

// Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
// `:after` timeout handling.
func xarRenderRecvMatchStmt(clauses any, mode any, lvl any, env any, stbl any, lang any) any {
	pcls, hasAfter, toE, abody := xarSplitRecvClauses(clauses, nil)
	pad := xarLangIndent(lang, lvl)
	isAdt := xarMatchAdtInP(pcls, env, stbl)
	if (!alTruthy(hasAfter)) {
		mv, env2 := xarEnvAlloc(alSym("__xar_msg"), env, lang, true)
		if alEqual(lang, "py") {
			return alCat(pad, mv, " = recv()  # recv-match\n", func() any { if (pcls == nil) { return xarEmitPass(mode, lvl, lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt) }())
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat(pad, "const ", mv, " = recv(); // recv-match\n", func() any { if (pcls == nil) { return xarEmitPass(mode, lvl, lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt) }())
		} else {
			return alCat(pad, "let ", mv, " = recv(); // recv-match\n", func() any { if (pcls == nil) { return xarEmitPass(mode, lvl, lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt) }())
		}
	} else {
		msgv, env1 := xarEnvAlloc(alSym("__xar_msg"), env, lang, true)
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env1, lang, true)
		tstr := xarRenderExpr(toE, env, stbl, lang)
		pad1 := xarLangIndent(lang, alWrap((lvl + 1)))
		astr := xarRenderStmts(abody, mode, alWrap((lvl + 1)), env1, stbl, lang, nil)
		mstr := func() any { if (pcls == nil) { return xarEmitPass(mode, alWrap((lvl + 1)), lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, alWrap((lvl + 1)), env2, stbl, lang, isAdt) }()
		if alEqual(lang, "py") {
			return alCat(pad, msgv, " = recv_timeout(", tstr, ")  # recv-match\n", pad, "if ", msgv, " is None:\n", astr, pad, "else:\n", func() any { if (pcls == nil) { return "" }; return alCat(pad1, mv, " = ", msgv, "[1]\n") }(), mstr)
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat(pad, "const ", msgv, " = recvTimeout(", tstr, "); // recv-match\n", pad, "if (", msgv, " === null) {\n", astr, pad, "} else {\n", func() any { if (pcls == nil) { return "" }; return alCat(pad1, "const ", mv, " = ", msgv, "[1];\n") }(), mstr, pad, "}\n")
		} else {
			astr2 := xarRenderStmts(abody, mode, alWrap((lvl + 2)), env1, stbl, "rust", nil)
			mstr2 := func() any { if (pcls == nil) { return xarEmitPass(mode, alWrap((lvl + 2)), lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, alWrap((lvl + 2)), env2, stbl, "rust", isAdt) }()
			pad2 := xarLangIndent(lang, alWrap((lvl + 2)))
			return alCat(pad, "let ", msgv, " = recv_timeout(", tstr, "); // recv-match\n", pad, "match ", msgv, " {\n", pad1, "None => {\n", astr2, pad1, "}\n", pad1, "Some(", mv, ") => {\n", func() any { if (pcls == nil) { return pad2 }; return "" }(), mstr2, pad1, "}\n", pad, "}\n")
		}
	}
}

// Tail-recursive statement sequence renderer!
// Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
func xarRenderStmts(stmts any, mode any, lvl any, env any, stbl any, lang any, acc any) any {
	if (stmts == nil) {
		return bytesConcat(reverse(alCons(xarEmitPass(mode, lvl, lang), acc)))
	} else {
		cur := alHead(stmts)
		rem := alTail(stmts)
		if pairp(rem) {
			s1 := xarRenderStmts([]any{cur}, "void", lvl, env, stbl, lang, nil)
			return xarRenderStmts(rem, mode, lvl, env, stbl, lang, alCons(s1, acc))
		} else if (pairp(cur) && symbolp(alHead(cur))) {
			hn := alStr(alHead(cur))
			args := alTail(cur)
			if alEqual(hn, "progn") {
				if (args == nil) {
					return bytesConcat(reverse(alCons(xarEmitPass(mode, lvl, lang), acc)))
				} else {
					return xarRenderStmts(args, mode, lvl, env, stbl, lang, acc)
				}
			} else if alEqual(hn, "with-arena") {
				pad := xarLangIndent(lang, lvl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				if alEqual(lang, "py") {
					return bytesConcat(reverse(alCons(alCat(pad, "# with-arena\n", xarRenderStmts(cbody, mode, lvl, env, stbl, "py", nil)), acc)))
				} else if (alTruthy(xarStrEq2(lang, "js", "ts")) && (!(alEqual(mode, "result")))) {
					pad1 := xarLangIndent(lang, alWrap((lvl + 1)))
					bstr := xarRenderStmts(cbody, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
					return bytesConcat(reverse(alCons(alCat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
				} else if alEqual(lang, "rust") {
					pad1 := xarLangIndent(lang, alWrap((lvl + 1)))
					bstr := xarRenderStmts(cbody, mode, alWrap((lvl + 1)), env, stbl, "rust", nil)
					return bytesConcat(reverse(alCons(alCat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
				} else {
					return bytesConcat(reverse(alCons(alCat(pad, "// with-arena\n", xarRenderStmts(cbody, mode, lvl, env, stbl, lang, nil)), acc)))
				}
			} else if (alTruthy(xarStrEq2(hn, "let", "par-let")) && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				isPar := alEqual(hn, "par-let")
				pad := xarLangIndent(lang, lvl)
				if (!alTruthy(xarProperListP(bnds))) {
					return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc)
				} else {
					dedup := true
					pbnds, env2 := xarLetPrepLoop(bnds, env, env, stbl, lang, dedup, nil)
					cmt := func() any { if alTruthy(isPar) { return alCat(pad, func() any { if alEqual(lang, "py") { return "# par-let\n" }; return "// par-let\n" }()) }; return "" }()
					bstr := alCat(cmt, xarEmitLetBnds(pbnds, lvl, lang, nil))
					return xarRenderStmts(body, mode, lvl, env2, stbl, lang, alCons(bstr, acc))
				}
			} else if (alEqual(hn, "let*") && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				if (!alTruthy(xarProperListP(bnds))) {
					return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc)
				} else {
					env2, bstr := xarLetstarEmitLoop(bnds, lvl, env, stbl, lang, nil)
					return xarRenderStmts(body, mode, lvl, env2, stbl, lang, alCons(bstr, acc))
				}
			} else if (alTruthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(alTail(args))) {
				vars := alHead(args)
				prod := alHead(alTail(args))
				body := func() any { if (alTail(alTail(args)) == nil) { return []any{nil} }; return alTail(alTail(args)) }()
				env2, bstr := xarEmitMvlet(vars, prod, lvl, env, stbl, lang)
				return xarRenderStmts(body, mode, lvl, env2, stbl, lang, alCons(bstr, acc))
			} else if alEqual(hn, "if") {
				n := xarProperListLen(args)
				if (n < 2) {
					return bytesConcat(reverse(alCons(xarEmitPass(mode, lvl, lang), acc)))
				} else {
					tst := alHead(args)
					thn := alHead(alTail(args))
					els := func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }()
					s := xarRenderIfChain(tst, thn, els, mode, lvl, env, stbl, lang, true, nil)
					return bytesConcat(reverse(alCons(s, acc)))
				}
			} else if alEqual(hn, "cond") {
				s := xarRenderCondChain(args, mode, lvl, env, stbl, lang, true, nil)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if alEqual(hn, "->>") {
				return xarRenderStmts([]any{xarDesugarThread(args, env)}, mode, lvl, env, stbl, lang, acc)
			} else if (alEqual(hn, "case") && pairp(args)) {
				s := xarRenderCaseStmt(alHead(args), alTail(args), mode, lvl, env, stbl, lang)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if (alEqual(hn, "match") && pairp(args)) {
				s := xarRenderMatchStmt(alHead(args), alTail(args), mode, lvl, env, stbl, lang)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if (alEqual(hn, "recv-match") && pairp(args)) {
				s := xarRenderRecvMatchStmt(args, mode, lvl, env, stbl, lang)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if alEqual(hn, "error") {
				pad := xarLangIndent(lang, lvl)
				vals := xarRenderExprList(args, env, stbl, lang, nil)
				argS := func() any { if (vals == nil) { return "\"error\"" }; return stringJoin(vals, ", ") }()
				line := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, "raise RuntimeError(", argS, ")\n")
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, "throw new Error(", argS, ");\n")
					} else {
						return alCat(pad, "panic!(\"{}\", ", alListHeadOr(vals, "\"error\""), ");\n")
					}
				}()
				return bytesConcat(reverse(alCons(line, acc)))
			} else if alEqual(hn, "catch-return") {
				pad := xarLangIndent(lang, lvl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				bstr := xarRenderStmts(cbody, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				s := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, "try:\n", bstr, pad, "except ReturnVal as _rv:\n", xarIndent(alWrap((lvl + 1))), func() any {
							if alEqual(mode, "ret") {
								return "return _rv.value\n"
							} else if alEqual(mode, "result") {
								return "result = _rv.value\n"
							} else {
								return "_rv.value\n"
							}
						}())
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, "try {\n", bstr, pad, "} catch (_rv) {\n", xarIndent2(alWrap((lvl + 1))), func() any { if alEqual(mode, "ret") { return "return _rv;\n" }; return "void _rv;\n" }(), pad, "}\n")
					} else {
						return alCat(pad, "catch_return(|| {\n", bstr, pad, "})\n")
					}
				}()
				return bytesConcat(reverse(alCons(s, acc)))
			} else if alEqual(hn, "return-val") {
				pad := xarLangIndent(lang, lvl)
				vstr := func() any { if (args == nil) { return xarLitNil(lang) }; return xarRenderExpr(alHead(args), env, stbl, lang) }()
				line := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, "raise ReturnVal(", vstr, ")\n")
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, "throw ", vstr, ";\n")
					} else {
						return alCat(pad, "return ", vstr, ";\n")
					}
				}()
				return bytesConcat(reverse(alCons(line, acc)))
			} else if alEqual(hn, "values") {
				vals := xarRenderExprList(args, env, stbl, lang, nil)
				vstr := func() any {
					if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat("[", stringJoin(vals, ", "), "]")
					} else if (xarProperListLen(vals) == 0) {
						return "()"
					} else if (xarProperListLen(vals) == 1) {
						return alHead(vals)
					} else {
						return alCat("(", stringJoin(vals, ", "), ")")
					}
				}()
				return bytesConcat(reverse(alCons(xarEmitRetStr(vstr, mode, lvl, lang), acc)))
			} else {
				estr := xarRenderExpr(cur, env, stbl, lang)
				return bytesConcat(reverse(alCons(xarEmitRetStr(estr, mode, lvl, lang), acc)))
			}
		} else {
			estr := xarRenderExpr(cur, env, stbl, lang)
			return bytesConcat(reverse(alCons(xarEmitRetStr(estr, mode, lvl, lang), acc)))
		}
	}
}

// Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted variadic
// flags, parameter refinement predicates, and `!unique` notes.
func xarBindTypedParamsRest(ps any, env any, stbl any, lang any, accN any, accT any, accP any, accU any) any {
	kw := xarEnvKw(env)
	if (ps == nil) {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	} else if (pairp(ps) && symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		if pairp(alTail(ps)) {
			sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(alTail(ps)))
			nm, env2 := xarEnvAllocWild(sym, env, lang, true)
			stblR := func() any { if alEqual(lang, "rust") { return xarStblRustDyn(stbl, lang) }; return stbl }()
			tys := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(ty, lang, kw, env, stblR) }; return nil }()
			naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
			naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
			return alValues(reverse(alCons(nm, accN)), reverse(alCons(tys, accT)), true, reverse(naccP), reverse(naccU), env2)
		} else {
			return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
		}
	} else if pairp(ps) {
		sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(ps))
		nm, env2 := xarEnvAllocWild(sym, env, lang, true)
		tys := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(ty, lang, kw, env, stbl) }; return nil }()
		naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
		naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
		return xarBindTypedParamsRest(alTail(ps), env2, stbl, lang, alCons(nm, accN), alCons(tys, accT), naccP, naccU)
	} else if symbolp(ps) {
		nm, env2 := xarEnvAllocWild(ps, env, lang, true)
		return alValues(reverse(alCons(nm, accN)), reverse(alCons(nil, accT)), true, reverse(accP), reverse(accU), env2)
	} else {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	}
}

// Bind function parameters in lexical scope while collecting rendered types, parameter refinement
// predicates, and `!unique` notes (discarding the variadic rest flag).
func xarBindTypedParamsEx(ps any, env any, stbl any, lang any, accN any, accT any, accP any, accU any) (any, any, any, any, any) {
	nms, tys, _hr, preqs, uniqs, env2 := xarBindTypedParamsRest(ps, env, stbl, lang, accN, accT, accP, accU)
	return nms, tys, preqs, uniqs, env2
}

// Bind function parameters and return `(values param-names param-types has-rest new-env)` without
// refinement or uniqueness lists.
func xarBindTypedParamsLoop(ps any, env any, stbl any, lang any, accN any, accT any) (any, any, any, any) {
	nms, tys, hasRest, _ps, _us, env2 := xarBindTypedParamsRest(ps, env, stbl, lang, accN, accT, nil, nil)
	return nms, tys, hasRest, env2
}

// Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
// untyped lambdas).
func xarBindParams(ps any, env any, stbl any, lang any) (any, any, any) {
	nms, _tys, hasRest, env2 := xarBindTypedParamsLoop(ps, env, stbl, lang, nil, nil)
	return nms, hasRest, env2
}

// Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
// annotated.
func xarFmtPyParamsEx(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		pfx := func() any { if (alTruthy(hasRest) && (alTail(pnames) == nil)) { return "*" }; return "" }()
		entry := func() any { if (ty == nil) { return alCat(pfx, nm) }; return alCat(pfx, nm, ": ", ty) }()
		return xarFmtPyParamsEx(alTail(pnames), alTail(ptypes), hasRest, alCons(entry, acc))
	}
}

// Format Python function parameters without a variadic rest parameter.
func xarFmtPyParams(pnames any, ptypes any, acc any) any {
	return xarFmtPyParamsEx(pnames, ptypes, nil, acc)
}

// Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter.
func xarFmtJsParams(pnames any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		entry := func() any { if (alTruthy(hasRest) && (alTail(pnames) == nil)) { return alCat("...", nm) }; return nm }()
		return xarFmtJsParams(alTail(pnames), hasRest, alCons(entry, acc))
	}
}

// Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
// and defaulting untyped params to `unknown`.
func xarFmtTsParamsEx(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		et := func() any { if (ty == nil) { return "unknown" }; return ty }()
		isRest := alAnd(hasRest, func() any { return (alTail(pnames) == nil) })
		entry := func() any {
			if alTruthy(isRest) {
				arr := func() any {
					if (alTruthy(xarStrContainsP(et, "=>")) ||
						((alLen(et) >= 9) && alEqual(alSub(et, 0, 9), "readonly "))) {
						return alCat("readonly (", et, ")[]")
					} else {
						return alCat("readonly ", et, "[]")
					}
				}()
				return alCat("...", nm, ": ", arr)
			} else {
				return alCat(nm, ": ", et)
			}
		}()
		return xarFmtTsParamsEx(alTail(pnames), alTail(ptypes), hasRest, alCons(entry, acc))
	}
}

// Format TypeScript function parameters, defaulting untyped parameters to `unknown`.
func xarFmtTsParams(pnames any, ptypes any, acc any) any {
	return xarFmtTsParamsEx(pnames, ptypes, nil, acc)
}

// Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
// parameters to `Val`.
func xarFmtRustParamsEx(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		isRest := alAnd(hasRest, func() any { return (alTail(pnames) == nil) })
		rt := func() any {
			if (ty == nil) {
				return "Val"
			} else if alTruthy(isRest) {
				return alCat("Vec<", ty, ">")
			} else {
				return ty
			}
		}()
		return xarFmtRustParamsEx(alTail(pnames), alTail(ptypes), hasRest, alCons(alCat(nm, ": ", rt), acc))
	}
}

// Format Rust function parameters, defaulting untyped parameters to `Val`.
func xarFmtRustParams(pnames any, ptypes any, acc any) any {
	return xarFmtRustParamsEx(pnames, ptypes, nil, acc)
}

// Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
// reference the captured return value.
func xarMakeEnsEnv(env any, lang any) any {
	rmap := xarEnvRmap(env)
	used := xarEnvUsed(env)
	kw := xarEnvKw(env)
	return []any{
		alPut(rmap, "result", "result"),
		alPut(used, "result", true),
		kw,
		xarEnvCurmod(env),
		xarEnvAliases(env),
		xarEnvUnqual(env),
	}
}

// Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
// `__uq_`).
func xarCtxAddKvLoop(m any, pfx any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xarCtxAddKvLoop(m, pfx, alTail(ks), alPut(acc, alCat(pfx, alHead(ks)), alGet(m, alHead(ks))))
	}
}

// Project the module, alias, and unqualified-import fields of a render environment into the flat map
// format expected by type-context lookups.
func xarEnvToModCtx(env any) any {
	if (env == nil) {
		return map[any]any{}
	} else {
		cm := xarEnvCurmod(env)
		al := xarEnvAliases(env)
		uq := xarEnvUnqual(env)
		c0 := func() any { if (cm == nil) { return map[any]any{} }; return alPut(map[any]any{}, "__curmod", cm) }()
		c1 := func() any { if (al == nil) { return c0 }; return xarCtxAddKvLoop(al, "__al_", mapKeys(al), c0) }()
		if (uq == nil) {
			return c1
		} else {
			return xarCtxAddKvLoop(uq, "__uq_", mapKeys(uq), c1)
		}
	}
}

// Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
// map.
func xarEnvAddOnly(uq any, tm any, xs any) any {
	if (xs == nil) {
		return uq
	} else if pairp(xs) {
		return xarEnvAddOnly(func() any { if symbolp(alHead(xs)) { return alPut(uq, stringDowncase(alStr(alHead(xs))), tm) }; return uq }(), tm, alTail(xs))
	} else {
		return uq
	}
}

// Tail-recursively map a list of lowercased member names to their defining inline module.
func xarEnvAddKeys(uq any, tm any, ks any) any {
	if (ks == nil) {
		return uq
	} else {
		return xarEnvAddKeys(alPut(uq, alHead(ks), tm), tm, alTail(ks))
	}
}

// Reserve sanitized imported identifier names in the `used` set so local variables do not collide
// with imported symbols.
func xarAddUsedIdents(ks any, lang any, kw any, used any) any {
	if (ks == nil) {
		return used
	} else {
		return xarAddUsedIdents(alTail(ks), lang, kw, alPut(used, xarSanitizeIdent(alHead(ks), lang, kw), true))
	}
}

// Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
// imports, and reserved `used` names.
func xarEnvApplyImport(env any, f any, stbl any, lang any) any {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return env
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
		apfx := func() any { if alTruthy(hasAl) { return stringDowncase(alStr(alias)) }; return tm }()
		al0 := xarEnvAliases(env)
		al1 := alPut(func() any { if (al0 == nil) { return map[any]any{} }; return al0 }(), apfx, tm)
		uq0 := func() any {
			m := xarEnvUnqual(env)
			if (m == nil) {
				return map[any]any{}
			} else {
				return m
			}
		}()
		uq1 := func() any {
			if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
				return xarEnvAddOnly(uq0, tm, onlys)
			} else if alTruthy(hasAl) {
				return uq0
			} else {
				expAll := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exp_all_", tm)) }()
				exps := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exps_", tm)) }()
				if ((!alTruthy(expAll)) && (!(exps == nil))) {
					return xarEnvAddKeys(uq0, tm, mapKeys(exps))
				} else {
					defs := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_defs_", tm)) }()
					if (defs == nil) {
						return uq0
					} else {
						return xarEnvAddKeys(uq0, tm, mapKeys(defs))
					}
				}
			}
		}()
		kw := xarEnvKw(env)
		u1 := xarAddUsedIdents(mapKeys(uq1), lang, kw, xarEnvUsed(env))
		u2 := alPut(u1, xarSanitizeIdent(apfx, lang, kw), true)
		return xarEnvWithMod(xarEnvWithUsed(env, u2), xarEnvCurmod(env), al1, uq1)
	}
}

// Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
// `debug_assert!` statements.
func xarRenderContractAsserts(exprs any, kind any, env any, stbl any, lang any, acc any) any {
	if (exprs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarRenderCond(alHead(exprs), env, stbl, lang)
		line := func() any { if alEqual(lang, "py") { return alCat("    assert ", es, ", \"", kind, "\"\n") }; return alCat("    debug_assert!(", es, ");\n") }()
		return xarRenderContractAsserts(alTail(exprs), kind, env, stbl, lang, alCons(line, acc))
	}
}

// Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS.
func xarJsdocContractTags(exprs any, tag any, env any, stbl any, lang any, acc any) any {
	if (exprs == nil) {
		return reverse(acc)
	} else {
		es := xarSanitizeComment(xarRenderCond(alHead(exprs), env, stbl, lang), true)
		return xarJsdocContractTags(alTail(exprs), tag, env, stbl, lang, alCons(alCat("@", tag, " ", es), acc))
	}
}

// Assemble a single-line JSDoc `/** ... */` block combining `@param`, `@returns`, `@caps`, `@unique`,
// and contract tags.
func xarJsJsdocTags(pnames any, ptypes any, hasRet any, retTy any, extraTags any, acc any) any {
	if (pnames == nil) {
		acc1 := xarRevAppend(extraTags, acc)
		acc2 := func() any { if alTruthy(hasRet) { return alCons(alCat("@returns {", retTy, "}"), acc1) }; return acc1 }()
		if (acc2 == nil) {
			return ""
		} else {
			return alCat("/** ", xarSanitizeComment(stringJoin(reverse(acc2), " "), true), " */\n")
		}
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		return xarJsJsdocTags(alTail(pnames), alTail(ptypes), hasRet, retTy, extraTags, func() any { if (ty == nil) { return acc }; return alCons(alCat("@param {", ty, "} ", nm), acc) }())
	}
}

// Render `(decreases ...)` termination measures as indented comments at the top of a function body.
func xarRenderDecreasesComments(decs any, env any, stbl any, lang any, acc any) any {
	if (decs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarSanitizeComment(xarRenderExpr(alHead(decs), env, stbl, lang), nil)
		pad := xarLangIndent(lang, 1)
		cmt := func() any { if alEqual(lang, "py") { return "# decreases: " }; return "// decreases: " }()
		line := alCat(pad, cmt, es, "\n")
		return xarRenderDecreasesComments(alTail(decs), env, stbl, lang, alCons(line, acc))
	}
}

// Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
// Python and Rust.
func xarRenderCapComment(capS any, lang any) any {
	if ((capS == nil) || (alLen(capS) == 0)) {
		return ""
	} else {
		cmt := func() any { if alEqual(lang, "py") { return "# " }; return "// " }()
		clean := xarSanitizeComment(capS, nil)
		return alCat(cmt, "!caps: ", clean, "\n")
	}
}

// Render `!unique` ownership annotations on parameters and return types as a preceding header comment
// for Python and Rust.
func xarRenderUniqComment(uniqNotes any, lang any) any {
	if (uniqNotes == nil) {
		return ""
	} else {
		cmt := func() any { if alEqual(lang, "py") { return "# " }; return "// " }()
		return alCat(cmt, "!unique: ", xarSanitizeComment(stringJoin(uniqNotes, ", "), nil), "\n")
	}
}

// Allocate function parameters cleanly without colliding with top-level `used` names, then merge
// top-level `used` back for the body.
func xarBindDefunParamsKeepUsed(params any, env0 any, stbl any, lang any) (any, any, any, any, any, any) {
	topUsed := xarEnvUsed(env0)
	paramEnv0 := xarEnvWithUsed(env0, map[any]any{})
	pnames, ptypes, hasRest, paramReqs, uniqPs, env1Raw := xarBindTypedParamsRest(params, paramEnv0, stbl, lang, nil, nil, nil, nil)
	env1 := xarEnvWithUsed(env1Raw, xarMergeUsedLoop(pnames, topUsed))
	return pnames, ptypes, hasRest, paramReqs, uniqPs, env1
}

// Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
// gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
func xarRenderDefunEnvEx(form any, isLocal any, isMacro any, env0 any, stbl any, lang any) any {
	_fnSym, fnRaw, tparams := xarSplitFnHdr(alHead(alTail(form)))
	params := alHead(alTail(alTail(form)))
	rest := alTail(alTail(alTail(form)))
	kw := xarEnvKw(env0)
	cm := xarEnvCurmod(env0)
	baseFn := xarSanitizeIdent(fnRaw, lang, kw)
	fnName := func() any { if ((!(cm == nil)) && alTruthy(xarStrEq2(lang, "py", "js"))) { return xarFixIdentHead(alCat(xarModFlatPfx(cm, lang, kw), "__", baseFn), kw) }; return baseFn }()
	modCtx := xarEnvToModCtx(env0)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblWithTpset(stbl, tpset)
	tgenPy := func() any { if (tvars == nil) { return "" }; return alCat("[", stringJoin(tvars, ", "), "]") }()
	tgenBr := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	tmplAcc := func() any { if (tvars == nil) { return nil }; return []any{alCat("@template ", stringJoin(tvars, ", "))} }()
	hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body := xarSplitDefunPartsEx(rest)
	retTyExpr, hasRpred, rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx) }; return alValues(nil, nil, nil) }()
	pnames, ptypes, hasRest, paramReqs, uniqPs, env1 := xarBindDefunParamsKeepUsed(params, env0, stblTp, lang)
	reqs := xarAppendFast(paramReqs, reqs0)
	ens := func() any { if alTruthy(hasRpred) { return alCons(rpred, ens0) }; return ens0 }()
	retTy := func() any { if alTruthy(hasRet) { return xarRenderTypeIn(retTyExpr, lang, kw, env1, stblTp) }; return nil }()
	uniqAll := func() any { if (alTruthy(hasRet) && alTruthy(xarTyIsUniqueP(retTyExpr))) { return xarAppendFast(uniqPs, []any{alCat("-> ", alStr(retTyExpr))}) }; return uniqPs }()
	capS := func() any { if alTruthy(hasCap) { return xarFmtCapSpec(capSpec) }; return nil }()
	capTag := func() any { if (capS == nil) { return nil }; return []any{alCat("@caps ", xarSanitizeComment(capS, true))} }()
	uniqTag := func() any { if (uniqAll == nil) { return nil }; return []any{alCat("@unique ", xarSanitizeComment(stringJoin(uniqAll, ", "), true))} }()
	ensEnv := xarMakeEnsEnv(env1, lang)
	decS := xarRenderDecreasesComments(decs, env1, stblTp, lang, nil)
	pstr := func() any {
		if alEqual(lang, "py") {
			return xarFmtPyParamsEx(pnames, ptypes, hasRest, nil)
		} else if alEqual(lang, "ts") {
			return xarFmtTsParamsEx(pnames, ptypes, hasRest, nil)
		} else if alEqual(lang, "rust") {
			return xarFmtRustParamsEx(pnames, ptypes, hasRest, nil)
		} else {
			return xarFmtJsParams(pnames, hasRest, nil)
		}
	}()
	locCmt := func() any {
		if alTruthy(isMacro) {
			if alEqual(lang, "py") {
				return "# macro\n"
			} else {
				return "// macro\n"
			}
		} else if alTruthy(isLocal) {
			if alEqual(lang, "py") {
				return "# local\n"
			} else {
				return "// local\n"
			}
		} else {
			return ""
		}
	}()
	if alEqual(lang, "py") {
		capCmt := xarRenderCapComment(capS, "py")
		uniqCmt := xarRenderUniqComment(uniqAll, "py")
		retAnn := func() any { if alTruthy(hasRet) { return alCat(" -> ", retTy) }; return "" }()
		reqS := xarRenderContractAsserts(reqs, "requires", env1, stblTp, "py", nil)
		bstr := func() any { if (ens == nil) { return xarRenderStmts(body, "ret", 1, env1, stblTp, "py", nil) }; return alCat(xarRenderStmts(body, "result", 1, env1, stblTp, "py", nil), xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "py", nil), "    return result\n") }()
		return alCat(locCmt, capCmt, uniqCmt, "def ", fnName, tgenPy, "(", pstr, ")", retAnn, ":\n", decS, reqS, bstr, "\n")
	} else if alEqual(lang, "js") {
		ctags := xarAppendFast(capTag, xarAppendFast(uniqTag, xarAppendFast(xarJsdocContractTags(reqs, "requires", env1, stblTp, "js", nil), xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "js", nil))))
		jsdoc := xarJsJsdocTags(pnames, ptypes, hasRet, retTy, ctags, tmplAcc)
		bstr := xarRenderStmts(body, "ret", 1, env1, stblTp, lang, nil)
		return alCat(locCmt, jsdoc, "function ", fnName, "(", pstr, ") {\n", decS, bstr, "}\n\n")
	} else if alEqual(lang, "ts") {
		exp := func() any { if alTruthy(isLocal) { return "" }; return "export " }()
		retAnn := func() any { if alTruthy(hasRet) { return retTy }; return "unknown" }()
		ctags := xarAppendFast(capTag, xarAppendFast(uniqTag, xarAppendFast(xarJsdocContractTags(reqs, "requires", env1, stblTp, "ts", nil), xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "ts", nil))))
		jsdoc := func() any { if (ctags == nil) { return "" }; return alCat("/** ", xarSanitizeComment(stringJoin(ctags, " "), true), " */\n") }()
		bstr := xarRenderStmts(body, "ret", 1, env1, stblTp, lang, nil)
		return alCat(locCmt, jsdoc, exp, "function ", fnName, tgenBr, "(", pstr, "): ", retAnn, " {\n", decS, bstr, "}\n\n")
	} else {
		capCmt := xarRenderCapComment(capS, "rust")
		uniqCmt := xarRenderUniqComment(uniqAll, "rust")
		pub := func() any { if alTruthy(isLocal) { return "" }; return "pub " }()
		retAnn := func() any { if alTruthy(hasRet) { return retTy }; return "Val" }()
		reqS := xarRenderContractAsserts(reqs, "requires", env1, stblTp, "rust", nil)
		bstr := func() any {
			if (ens == nil) {
				return xarRenderStmts(body, "ret", 1, env1, stblTp, "rust", nil)
			} else {
				resBind := func() any { if (alTail(body) == nil) { return alCat("    let result = ", xarIndentCont(xarRenderExpr(alHead(body), env1, stblTp, "rust"), "    "), ";\n") }; return alCat("    let result = {\n", xarRenderStmts(body, "ret", 2, env1, stblTp, "rust", nil), "    };\n") }()
				return alCat(resBind, xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "rust", nil), "    result\n")
			}
		}()
		return alCat(locCmt, capCmt, uniqCmt, pub, "fn ", fnName, tgenBr, "(", pstr, ") -> ", retAnn, " {\n", decS, reqS, bstr, "}\n\n")
	}
}

// Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
// types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
func xarRenderDefunEnv(form any, isLocal any, env0 any, stbl any, lang any) any {
	return xarRenderDefunEnvEx(form, isLocal, nil, env0, stbl, lang)
}

// Render a top-level function definition using a fresh scope environment built from the symbol table.
func xarRenderDefun(form any, isLocal any, stbl any, lang any) any {
	return xarRenderDefunEnv(form, isLocal, xarEnvEmptyS(lang, stbl), stbl, lang)
}

// Sanitize struct/variant field names and render their optional gradual types within the active
// scope.
func xarPrepStructFieldsIn(fields any, env any, stbl any, lang any, kw any, accN any, accT any) (any, any) {
	if (fields == nil) {
		return reverse(accN), reverse(accT)
	} else {
		fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		fnm := xarSanitizeIdent(alStr(fsym), lang, kw)
		fty := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(ty, lang, kw, env, stbl) }; return nil }()
		return xarPrepStructFieldsIn(alTail(fields), env, stbl, lang, kw, alCons(fnm, accN), alCons(fty, accT))
	}
}

// Sanitize struct/variant field names and render their optional types without an enclosing module
// scope.
func xarPrepStructFields(fields any, stbl any, lang any, kw any, accN any, accT any) any {
	return xarPrepStructFieldsIn(fields, nil, stbl, lang, kw, accN, accT)
}

// Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`).
func xarPascalTparams(tparams any, kw any, acc any) any {
	if (tparams == nil) {
		return reverse(acc)
	} else {
		return xarPascalTparams(alTail(tparams), kw, alCons(xarPascalIdent(alHead(tparams), kw), acc))
	}
}

// Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
// interface, or Rust struct.
func xarRenderDefstructEnv(form any, env any, stbl any, lang any) any {
	_ssym, snameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	cname := xarLookupPascalIn(snameRaw, env, stbl, kw, lang)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblRustDyn(xarStblWithTpset(stbl, tpset), lang)
	tgenPy := func() any { if (tvars == nil) { return "" }; return alCat("(Generic[", stringJoin(tvars, ", "), "])") }()
	tgenBr := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	fields := xarStructFieldsCtx(form, stblTp, func() any { if (tpset == nil) { return map[any]any{} }; return tpset }(), xarEnvToModCtx(env))
	fnames, ftypes := xarPrepStructFieldsIn(fields, env, stblTp, lang, kw, nil, nil)
	if alEqual(lang, "py") {
		flines := func() any { if (fnames == nil) { return "    pass\n" }; return xarPyStructFields(fnames, ftypes, nil) }()
		return alCat("@dataclass(frozen=True)\nclass ", cname, tgenPy, ":\n", flines, "\n")
	} else if alEqual(lang, "js") {
		tmpl := func() any { if (tvars == nil) { return "" }; return alCat("/** @template ", stringJoin(tvars, ", "), " */\n") }()
		args := stringJoin(fnames, ", ")
		assigns := xarJsStructAssigns(fnames, nil)
		return alCat(tmpl, "class ", cname, " {\n  constructor(", args, ") {\n", assigns, "    Object.freeze(this);\n  }\n}\n\n")
	} else if alEqual(lang, "ts") {
		flines := xarTsStructFields(fnames, ftypes, nil)
		return alCat("export interface ", cname, tgenBr, " {\n", flines, "}\n\n")
	} else {
		flines := xarRustStructFields(fnames, ftypes, nil)
		return alCat("pub struct ", cname, tgenBr, " {\n", flines, "}\n\n")
	}
}

// Render a top-level struct declaration using an empty scope environment backed by the symbol table.
func xarRenderDefstruct(form any, stbl any, lang any) any {
	return xarRenderDefstructEnv(form, xarEnvEmptyS(lang, stbl), stbl, lang)
}

// Format typed Python dataclass field lines, defaulting untyped fields to `object`.
func xarPyStructFields(fs any, ts any, acc any) any {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		ty := func() any { if (alHead(ts) == nil) { return "object" }; return alHead(ts) }()
		return xarPyStructFields(alTail(fs), alTail(ts), alCons(alCat("    ", alHead(fs), ": ", ty, "\n"), acc))
	}
}

// Emit `this.field = field;` constructor assignments for a frozen JS struct class.
func xarJsStructAssigns(fs any, acc any) any {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarJsStructAssigns(alTail(fs), alCons(alCat("    this.", alHead(fs), " = ", alHead(fs), ";\n"), acc))
	}
}

// Format `readonly field: Type;` interface members for TypeScript structs, defaulting untyped fields
// to `unknown`.
func xarTsStructFields(fs any, ts any, acc any) any {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		ty := func() any { if (alHead(ts) == nil) { return "unknown" }; return alHead(ts) }()
		return xarTsStructFields(alTail(fs), alTail(ts), alCons(alCat("  readonly ", alHead(fs), ": ", ty, ";\n"), acc))
	}
}

// Format `pub field: Type,` struct fields for Rust, defaulting untyped fields to `Val`.
func xarRustStructFields(fs any, ts any, acc any) any {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		ty := func() any { if (alHead(ts) == nil) { return "Val" }; return alHead(ts) }()
		return xarRustStructFields(alTail(fs), alTail(ts), alCons(alCat("    pub ", alHead(fs), ": ", ty, ",\n"), acc))
	}
}

// Render an `(export ...)` form as a sanitized target-language comment listing exported symbols.
func xarRenderExport(args any, lang any) any {
	cmt := func() any { if alEqual(lang, "py") { return "# export: " }; return "// export: " }()
	names := xarExportNames(args, nil)
	return alCat(cmt, xarSanitizeComment(stringJoin(names, ", "), nil), "\n\n")
}

// Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails.
func xarExportNames(args any, acc XarStrList) XarStrList {
	if pairp(args) {
		a := alHead(args)
		s := func() any { if symbolp(a) { return alStr(a) }; return formatSexp(a) }()
		return xarExportNames(alTail(args), alCons(s, acc))
	} else if (args == nil) {
		return reverse(acc)
	} else {
		s := func() any { if symbolp(args) { return alStr(args) }; return formatSexp(args) }()
		return reverse(alCons(s, acc))
	}
}

// Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
// `Box<...>`.
func xarPrepDataFieldsIn(fields any, env any, stbl any, lang any, kw any, tlow any, accN any, accT any, accRt any) (any, any, any) {
	if (fields == nil) {
		return reverse(accN), reverse(accT), reverse(accRt)
	} else {
		fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		fnm := xarSanitizeIdent(alStr(fsym), lang, kw)
		fty := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(ty, lang, kw, env, stbl) }; return nil }()
		isSelf := alAnd(
			hasTy,
			func() any {
				return ((symbolp(ty) && alEqual(stringDowncase(alStr(ty)), tlow)) ||
					(pairp(ty) && symbolp(alHead(ty)) && alEqual(stringDowncase(alStr(alHead(ty))), tlow)))
			},
		)
		baseR := func() any { if (fty == nil) { return "Val" }; return fty }()
		rty := func() any { if alTruthy(isSelf) { return alCat("Box<", baseR, ">") }; return baseR }()
		return xarPrepDataFieldsIn(alTail(fields), env, stbl, lang, kw, tlow, alCons(fnm, accN), alCons(fty, accT), alCons(rty, accRt))
	}
}

// Prepare ADT variant fields without an enclosing module scope.
func xarPrepDataFields(fields any, stbl any, lang any, kw any, tlow any, accN any, accT any, accRt any) any {
	return xarPrepDataFieldsIn(fields, nil, stbl, lang, kw, tlow, accN, accT, accRt)
}

// Format TypeScript variant payload fields (`field: Type; ...`) inside a tagged-union object type.
func xarTsDataFields(fs any, ts any, acc any) any {
	if (fs == nil) {
		return stringJoin(reverse(acc), "; ")
	} else {
		ty := func() any { if (alHead(ts) == nil) { return "unknown" }; return alHead(ts) }()
		return xarTsDataFields(alTail(fs), alTail(ts), alCons(alCat(alHead(fs), ": ", ty), acc))
	}
}

// Format JS JSDoc `@typedef` variant payload fields (`field: Type, ...`), defaulting untyped fields
// to `*`.
func xarJsDataFields(fs any, ts any, acc any) any {
	if (fs == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		ty := func() any { if (alHead(ts) == nil) { return "*" }; return alHead(ts) }()
		return xarJsDataFields(alTail(fs), alTail(ts), alCons(alCat(alHead(fs), ": ", ty), acc))
	}
}

// Emit a JSDoc `/** ... */` signature comment for a JS ADT variant constructor function.
func xarJsDataJsdoc(fs any, ts any, retTy any, tvars any, acc any) any {
	if (fs == nil) {
		acc1 := func() any { if (tvars == nil) { return acc }; return alCons(alCat("@template ", stringJoin(tvars, ", ")), acc) }()
		acc2 := alCons(alCat("@returns {", retTy, "}"), acc1)
		return alCat("/** ", xarSanitizeComment(stringJoin(reverse(acc2), " "), true), " */\n")
	} else {
		ty := func() any { if (alHead(ts) == nil) { return "*" }; return alHead(ts) }()
		return xarJsDataJsdoc(alTail(fs), alTail(ts), retTy, tvars, alCons(alCat("@param {", ty, "} ", alHead(fs)), acc))
	}
}

// Render an ADT as frozen Python dataclasses for each variant followed by a union type alias.
func xarRenderDataPyIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, accCls any, accNm any) any {
	clsGen := func() any { if (tvars == nil) { return "" }; return alCat("(Generic[", stringJoin(tvars, ", "), "])") }()
	aliasGen := func() any { if (tvars == nil) { return "" }; return alCat("[", stringJoin(tvars, ", "), "]") }()
	if (variants == nil) {
		alias := func() any { if (accNm == nil) { return alCat(tname, " = object\n\n") }; return alCat(tname, " = ", stringJoin(reverse(accNm), " | "), "\n\n") }()
		return alCat(bytesConcat(reverse(accCls)), alias)
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "py")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		fnames, ftypes, _rtypes := xarPrepDataFieldsIn(fields, env, stbl, "py", kw, tlow, nil, nil, nil)
		flines := func() any { if (fnames == nil) { return "    pass\n" }; return xarPyStructFields(fnames, ftypes, nil) }()
		cls := alCat("@dataclass(frozen=True)\nclass ", cname, clsGen, ":\n", flines, "\n")
		return xarRenderDataPyIn(alTail(variants), env, tname, tlow, tvars, stbl, kw, alCons(cls, accCls), alCons(alCat(cname, aliasGen), accNm))
	}
}

// Top-level wrapper rendering an ADT to Python dataclasses and union alias without a module scope.
func xarRenderDataPy(variants any, tname any, tlow any, tvars any, stbl any, kw any, accCls any, accNm any) any {
	return xarRenderDataPyIn(variants, nil, tname, tlow, tvars, stbl, kw, accCls, accNm)
}

// Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields.
func xarRenderDataRustIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, acc any) any {
	tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	if (variants == nil) {
		return alCat("#[derive(Debug, Clone, PartialEq)]\npub enum ", tname, tgen, " {\n", bytesConcat(reverse(acc)), "}\n\n")
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "rust")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		_fn, _ft, rtypes := xarPrepDataFieldsIn(fields, env, stbl, "rust", kw, tlow, nil, nil, nil)
		line := func() any { if (rtypes == nil) { return alCat("    ", cname, ",\n") }; return alCat("    ", cname, "(", stringJoin(rtypes, ", "), "),\n") }()
		return xarRenderDataRustIn(alTail(variants), env, tname, tlow, tvars, stbl, kw, alCons(line, acc))
	}
}

// Top-level wrapper rendering an ADT to a Rust enum without a module scope.
func xarRenderDataRust(variants any, tname any, tlow any, tvars any, stbl any, kw any, acc any) any {
	return xarRenderDataRustIn(variants, nil, tname, tlow, tvars, stbl, kw, acc)
}

// Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
// the collision-free tag.
func xarRenderDataTsIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, dtag any, accTy any, accFn any) any {
	tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	if (variants == nil) {
		tline := alCat("export type ", tname, tgen, " = ", func() any { if (accTy == nil) { return "never" }; return stringJoin(reverse(accTy), " | ") }(), ";\n")
		return alCat(tline, bytesConcat(reverse(accFn)), "\n")
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "ts")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		fnames, ftypes, _rt := xarPrepDataFieldsIn(fields, env, stbl, "ts", kw, tlow, nil, nil, nil)
		vty := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\"; ", xarTsDataFields(fnames, ftypes, nil), " }") }()
		fparams := xarFmtTsParams(fnames, ftypes, nil)
		retObj := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\", ", stringJoin(fnames, ", "), " }") }()
		fn := alCat("export function ", cname, tgen, "(", fparams, "): ", tname, tgen, " { return ", retObj, "; }\n")
		return xarRenderDataTsIn(alTail(variants), env, tname, tlow, tvars, stbl, kw, dtag, alCons(vty, accTy), alCons(fn, accFn))
	}
}

// Top-level wrapper rendering an ADT to TypeScript without a module scope.
func xarRenderDataTs(variants any, tname any, tlow any, tvars any, stbl any, kw any, dtag any, accTy any, accFn any) any {
	return xarRenderDataTsIn(variants, nil, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn)
}

// Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
// collision-free discriminant tag.
func xarRenderDataJsIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, dtag any, accTy any, accFn any) any {
	tmpl := func() any { if (tvars == nil) { return "" }; return alCat("@template ", stringJoin(tvars, ", "), " ") }()
	retT := func() any { if (tvars == nil) { return tname }; return alCat(tname, "<", stringJoin(tvars, ", "), ">") }()
	if (variants == nil) {
		tdef := alCat("/** ", tmpl, "@typedef {", xarSanitizeComment(func() any { if (accTy == nil) { return "Object" }; return stringJoin(reverse(accTy), " | ") }(), true), "} ", xarSanitizeComment(tname, true), " */\n")
		return alCat(tdef, bytesConcat(reverse(accFn)), "\n")
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "js")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		fnames, ftypes, _rt := xarPrepDataFieldsIn(fields, env, stbl, "js", kw, tlow, nil, nil, nil)
		vty := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\", ", xarJsDataFields(fnames, ftypes, nil), " }") }()
		jsdoc := xarJsDataJsdoc(fnames, ftypes, retT, tvars, nil)
		fparams := stringJoin(fnames, ", ")
		retObj := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\", ", stringJoin(fnames, ", "), " }") }()
		fn := alCat(jsdoc, "function ", cname, "(", fparams, ") { return ", retObj, "; }\n")
		return xarRenderDataJsIn(alTail(variants), env, tname, tlow, tvars, stbl, kw, dtag, alCons(vty, accTy), alCons(fn, accFn))
	}
}

// Top-level wrapper rendering an ADT to JavaScript without a module scope.
func xarRenderDataJs(variants any, tname any, tlow any, tvars any, stbl any, kw any, dtag any, accTy any, accFn any) any {
	return xarRenderDataJsIn(variants, nil, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn)
}

// Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
// discriminant tag and type params.
func xarRenderDataEnv(form any, env any, stbl any, lang any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	tlow := stringDowncase(tnameRaw)
	kw := xarEnvKw(env)
	tname := xarLookupPascalIn(tnameRaw, env, stbl, kw, lang)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblRustDyn(xarStblWithTpset(stbl, tpset), lang)
	variants := alTail(alTail(form))
	cm := xarEnvCurmod(env)
	dkey := func() any { if (cm == nil) { return tlow }; return alCat(cm, "/", tlow) }()
	dt := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__adt_dtag_", dkey)) }()
	dtag := func() any { if (dt == nil) { return "tag" }; return dt }()
	if alEqual(lang, "py") {
		return xarRenderDataPyIn(variants, env, tname, tlow, tvars, stblTp, kw, nil, nil)
	} else if alEqual(lang, "js") {
		return xarRenderDataJsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, nil, nil)
	} else if alEqual(lang, "ts") {
		return xarRenderDataTsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, nil, nil)
	} else {
		return xarRenderDataRustIn(variants, env, tname, tlow, tvars, stblTp, kw, nil)
	}
}

// Top-level wrapper rendering a `(data ...)` declaration using a fresh scope environment.
func xarRenderData(form any, stbl any, lang any) any {
	return xarRenderDataEnv(form, xarEnvEmptyS(lang, stbl), stbl, lang)
}

// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
// Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
func xarRenderTypeAliasEnv(form any, env any, stbl any, lang any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	targetTy := alHead(alTail(alTail(form)))
	kw := xarEnvKw(env)
	cname := xarLookupPascalIn(tnameRaw, env, stbl, kw, lang)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblRustDyn(xarStblWithTpset(stbl, tpset), lang)
	rhs := xarRenderTypeIn(targetTy, lang, kw, env, stblTp)
	if alEqual(lang, "py") {
		tgen := func() any { if (tvars == nil) { return "" }; return alCat("[", stringJoin(tvars, ", "), "]") }()
		return alCat("type ", cname, tgen, " = ", rhs, "\n\n")
	} else if alEqual(lang, "js") {
		tmpl := func() any { if (tvars == nil) { return "" }; return alCat("@template ", stringJoin(tvars, ", "), " ") }()
		return alCat("/** ", tmpl, "@typedef {", xarSanitizeComment(rhs, true), "} ", xarSanitizeComment(cname, true), " */\n\n")
	} else if alEqual(lang, "ts") {
		tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
		return alCat("export type ", cname, tgen, " = ", rhs, ";\n\n")
	} else {
		tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
		return alCat("pub type ", cname, tgen, " = ", rhs, ";\n\n")
	}
}

// Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
// block.
func xarIndentLinesLoop(s any, i any, n any, pad any, start any, acc any) any {
	if (i >= n) {
		if (start < n) {
			return bytesConcat(reverse(alCons(alSub(s, start, n), alCons(pad, acc))))
		} else {
			return bytesConcat(reverse(acc))
		}
	} else if (alAt(s, i) == 10) {
		line := alSub(s, start, alWrap((i + 1)))
		if (i == start) {
			return xarIndentLinesLoop(s, alWrap((i + 1)), n, pad, alWrap((i + 1)), alCons("\n", acc))
		} else {
			return xarIndentLinesLoop(s, alWrap((i + 1)), n, pad, alWrap((i + 1)), alCons(line, alCons(pad, acc)))
		}
	} else {
		return xarIndentLinesLoop(s, alWrap((i + 1)), n, pad, start, acc)
	}
}

// Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
// mod` blocks).
func xarIndentBlock(s any, pad any) any {
	return xarIndentLinesLoop(s, 0, alLen(s), pad, 0, nil)
}

// Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form.
func xarParseImportOpts(opts any, hasAl any, alias any, hasOn any, onlys any) (any, any, any, any) {
	if (opts == nil) {
		return hasAl, alias, hasOn, onlys
	} else {
		kw := alHead(opts)
		if (symbolp(kw) && pairp(alTail(opts))) {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				return xarParseImportOpts(alTail(alTail(opts)), true, alHead(alTail(opts)), hasOn, onlys)
			} else if alEqual(ks, ":only") {
				return xarParseImportOpts(alTail(alTail(opts)), hasAl, alias, true, alHead(alTail(opts)))
			} else {
				return hasAl, alias, hasOn, onlys
			}
		} else {
			return hasAl, alias, hasOn, onlys
		}
	}
}

// Sanitize a list of imported symbol names into target-language identifiers.
func xarSanSymList(xs any, lang any, kw any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarSanSymList(alTail(xs), lang, kw, alCons(xarSanitizeIdent(alStr(alHead(xs)), lang, kw), acc))
	} else {
		return reverse(acc)
	}
}

// Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
// emitting `use crate::...` in Rust, etc.).
func xarRenderImportIn(args any, lang any, stbl any) any {
	if ((args == nil) || (!symbolp(alHead(args)))) {
		return ""
	} else {
		mraw := alStr(alHead(args))
		mlow := stringDowncase(mraw)
		if (alTruthy(xarStrEq2(lang, "py", "js")) && alTruthy(xarInlineModP(mlow, stbl))) {
			return ""
		} else {
			kw := xarStblKw(stbl, lang)
			hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(args), nil, nil, nil, nil)
			onlyL := func() any { if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) { return xarSanSymList(onlys, lang, kw, nil) }; return nil }()
			if alEqual(lang, "py") {
				mp := xarFmtModPath(mraw, "py", kw)
				if (!(onlyL == nil)) {
					acmt := func() any { if alTruthy(hasAl) { return alCat("  # as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
					return alCat("from ", mp, " import ", stringJoin(onlyL, ", "), acmt, "\n\n")
				} else if alTruthy(hasAl) {
					return alCat("import ", mp, " as ", xarSanitizeIdent(alStr(alias), "py", kw), "\n\n")
				} else {
					return alCat("import ", mp, "\n\n")
				}
			} else if alEqual(lang, "js") {
				ap := func() any { if alTruthy(hasAl) { return alCat(" as ", alStr(alias)) }; return "" }()
				op := func() any { if (!(onlyL == nil)) { return alCat(" (", stringJoin(onlyL, ", "), ")") }; return "" }()
				return alCat("// import ", xarSanitizeComment(alCat(mraw, ap, op), nil), "\n\n")
			} else if alEqual(lang, "ts") {
				if alTruthy(xarInlineModP(mlow, stbl)) {
					mp := xarFmtModPath(mraw, "ts", kw)
					if (!(onlyL == nil)) {
						acmt := func() any { if alTruthy(hasAl) { return alCat(" // as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
						return alCat("const { ", stringJoin(onlyL, ", "), " } = ", mp, ";", acmt, "\n\n")
					} else if alTruthy(hasAl) {
						return alCat("import ", xarSanitizeIdent(alStr(alias), "ts", kw), " = ", mp, ";\n\n")
					} else {
						return alCat("// local namespace ", mp, "\n\n")
					}
				} else {
					mpath := alCat("./", stringJoin(xarSplitDotLoop(mraw, 0, alLen(mraw), 0, nil), "/"))
					msan := xarSanitizeIdent(mraw, "ts", kw)
					if (!(onlyL == nil)) {
						acmt := func() any { if alTruthy(hasAl) { return alCat(" // as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
						return alCat("import { ", stringJoin(onlyL, ", "), " } from ", xarEscapeStr(mpath), ";", acmt, "\n\n")
					} else if alTruthy(hasAl) {
						return alCat("import * as ", xarSanitizeIdent(alStr(alias), "ts", kw), " from ", xarEscapeStr(mpath), ";\n\n")
					} else {
						return alCat("import * as ", msan, " from ", xarEscapeStr(mpath), ";\n\n")
					}
				}
			} else {
				mp0 := xarFmtModPath(mraw, "rust", kw)
				mp := func() any { if alTruthy(xarInlineModP(mlow, stbl)) { return alCat("crate::", mp0) }; return mp0 }()
				if (!(onlyL == nil)) {
					acmt := func() any { if alTruthy(hasAl) { return alCat(" // as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
					return alCat("use ", mp, "::{", stringJoin(onlyL, ", "), "};", acmt, "\n\n")
				} else if alTruthy(hasAl) {
					return alCat("use ", mp, " as ", xarSanitizeIdent(alStr(alias), "rust", kw), ";\n\n")
				} else {
					return alCat("use ", mp, "::*;\n\n")
				}
			}
		}
	}
}

// Render an `(import ...)` form without an inline-module symbol table.
func xarRenderImport(args any, lang any) any {
	return xarRenderImportIn(args, lang, nil)
}

// Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust.
func xarWrapRustMods(segs any, body any, kw any) any {
	if (segs == nil) {
		return body
	} else {
		inner := xarWrapRustMods(alTail(segs), body, kw)
		nm := xarSanitizeIdent(alHead(segs), "rust", kw)
		return alCat("pub mod ", nm, " {\n", xarIndentBlock(inner, "    "), "}\n")
	}
}

// Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
// Py/JS.
func xarCollectModFlatDefs(forms any, lang any, kw any, mlow any, used any) any {
	if (forms == nil) {
		return used
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEqual(alStr(alHead(f)), "defun") ||
						alEqual(alStr(alHead(f)), "defun-local") ||
						alEqual(alStr(alHead(f)), "def") ||
						alEqual(alStr(alHead(f)), "def-")) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEqual(alStr(alHead(f)), "defmacro") && symbolp(alHead(alTail(f)))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			baseFn := xarSanitizeIdent(fraw, lang, kw)
			flatFn := xarFixIdentHead(alCat(xarModFlatPfx(mlow, lang, kw), "__", baseFn), kw)
			return xarCollectModFlatDefs(rem, lang, kw, mlow, alPut(used, flatFn, true))
		} else {
			return xarCollectModFlatDefs(rem, lang, kw, mlow, used)
		}
	}
}

// Seed the `used` set with all top-level and flattened inline-module function names to prevent local
// binder shadowing.
func xarCollectTopDefsLoop(forms any, lang any, kw any, curmod any, used any) any {
	if (forms == nil) {
		return used
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarCollectTopDefsLoop(rem, lang, kw, curmod, used)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if ((flen >= 3) &&
				(((alEqual(hn, "defun") ||
							alEqual(hn, "defun-local") ||
							alEqual(hn, "def") ||
							alEqual(hn, "def-")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				baseFn := xarSanitizeIdent(fraw, lang, kw)
				u1 := alPut(used, baseFn, true)
				u2 := func() any { if ((!(curmod == nil)) && alTruthy(xarStrEq2(lang, "py", "js"))) { return alPut(u1, xarFixIdentHead(alCat(xarModFlatPfx(curmod, lang, kw), "__", baseFn), kw), true) }; return u1 }()
				return xarCollectTopDefsLoop(rem, lang, kw, curmod, u2)
			} else if (alEqual(hn, "module") &&
				(flen >= 2) &&
				symbolp(alHead(alTail(f))) &&
				alTruthy(xarStrEq2(lang, "py", "js"))) {
				mlow := stringDowncase(alStr(alHead(alTail(f))))
				u1 := xarCollectModFlatDefs(alTail(alTail(f)), lang, kw, mlow, used)
				return xarCollectTopDefsLoop(rem, lang, kw, curmod, u1)
			} else {
				return xarCollectTopDefsLoop(rem, lang, kw, curmod, used)
			}
		}
	}
}

// Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
// environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
func xarSeedDefNamesLoop(forms any, rmap any, lang any, kw any, curmod any) any {
	if (forms == nil) {
		return rmap
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEq(alHead(f), alSym("def")) ||
						alEq(alHead(f), alSym("defun")) ||
						alEq(alHead(f), alSym("def-")) ||
						alEq(alHead(f), alSym("defun-local"))) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEq(alHead(f), alSym("defmacro")) && symbolp(alHead(alTail(f)))))) {
			_fsym, raw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			base := xarSanitizeIdent(raw, lang, kw)
			nm := func() any { if ((!(curmod == nil)) && (alEqual(lang, "py") || alEqual(lang, "js"))) { return xarFixIdentHead(alCat(xarModFlatPfx(curmod, lang, kw), "__", base), kw) }; return base }()
			return xarSeedDefNamesLoop(alTail(forms), alPut(rmap, raw, nm), lang, kw, curmod)
		} else {
			return xarSeedDefNamesLoop(alTail(forms), rmap, lang, kw, curmod)
		}
	}
}

// Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
// form list.
func xarEnvSeedTopDefs(forms any, env any, lang any) any {
	kw := xarEnvKw(env)
	u1 := xarCollectTopDefsLoop(forms, lang, kw, xarEnvCurmod(env), xarEnvUsed(env))
	rm := xarSeedDefNamesLoop(forms, xarEnvRmap(env), lang, kw, xarEnvCurmod(env))
	return []any{rm, u1, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)}
}

// Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`).
func xarDocblockFormP(f any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := alStr(alHead(f))
		return (alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "defun-local") ||
			alEqual(hn, "struct") ||
			alEqual(hn, "defstruct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type") ||
			alEqual(hn, "module") ||
			alEqual(hn, "defmacro"))
	} else {
		return nil
	}
}

// Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines.
func xarRenderDocPrefixLoop(lines any, pfx any, emptyLine any, acc any) any {
	if (lines == nil) {
		return bytesConcat(reverse(acc))
	} else {
		clean := xarSanitizeComment(alHead(lines), nil)
		ln := func() any { if alTruthy(xarDocBlankLineP(clean)) { return emptyLine }; return alCat(pfx, clean, "\n") }()
		return xarRenderDocPrefixLoop(alTail(lines), pfx, emptyLine, alCons(ln, acc))
	}
}

// Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `*/` sequences.
func xarRenderDocJsdocBody(lines any, acc any) any {
	if (lines == nil) {
		return bytesConcat(reverse(acc))
	} else {
		clean := xarSanitizeComment(alHead(lines), true)
		ln := func() any { if alTruthy(xarDocBlankLineP(clean)) { return " *\n" }; return alCat(" * ", clean, "\n") }()
		return xarRenderDocJsdocBody(alTail(lines), alCons(ln, acc))
	}
}

// Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... */`), Rust (`///`), Go (`//`), or Erlang (`%%`).
func xarRenderDocblockLines(lines any, lang any) any {
	if (lines == nil) {
		return ""
	} else if alEqual(lang, "py") {
		return xarRenderDocPrefixLoop(lines, "# ", "#\n", nil)
	} else if (alEqual(lang, "js") || alEqual(lang, "ts")) {
		if (alTail(lines) == nil) {
			return alCat("/** ", xarSanitizeComment(alHead(lines), true), " */\n")
		} else {
			return alCat("/**\n", xarRenderDocJsdocBody(lines, nil), " */\n")
		}
	} else if alEqual(lang, "rust") {
		return xarRenderDocPrefixLoop(lines, "/// ", "///\n", nil)
	} else if alEqual(lang, "go") {
		return xarRenderDocPrefixLoop(lines, "// ", "//\n", nil)
	} else if alEqual(lang, "erl") {
		return xarRenderDocPrefixLoop(lines, "%% ", "%%\n", nil)
	} else {
		return ""
	}
}

// Look up and render the scanned docblock for an indexed top-level or module-level declaration when present.
func xarRenderDocblockFor(f any, docmap any, docPfx any, idx any, lang any) any {
	if ((docmap == nil) || (alLen(docPfx) == 0) || (!alTruthy(xarDocblockFormP(f)))) {
		return ""
	} else {
		lines := alGet(docmap, alCat(docPfx, alStr(idx)))
		if (lines == nil) {
			return ""
		} else {
			return xarRenderDocblockLines(lines, lang)
		}
	}
}

// Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
// inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
func xarTsExtImportP(f any, stbl any) any {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(alStr(alHead(f)), "import") &&
		pairp(alTail(f)) &&
		symbolp(alHead(alTail(f))) &&
		(!(alTruthy(xarInlineModP(stringDowncase(alStr(alHead(alTail(f)))), stbl)))))
}

// Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
// nested modules), deduplicating identical imports against `seen`.
func xarTsHoistModImports(forms any, stbl any, annotate any, seen any, acc any) (any, any) {
	if (forms == nil) {
		return bytesConcat(reverse(acc)), seen
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if alTruthy(xarTsExtImportP(f, stbl)) {
			code := xarRenderImportIn(alTail(f), "ts", stbl)
			if ((alLen(code) == 0) || alHas(seen, code)) {
				return xarTsHoistModImports(rem, stbl, annotate, seen, acc)
			} else {
				ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, "ts") }; return "" }()
				return xarTsHoistModImports(rem, stbl, annotate, alPut(seen, code, true), alCons(code, alCons(ann, acc)))
			}
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(alStr(alHead(f)), "module") &&
			(xarProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			nested, seen2 := xarTsHoistModImports(alTail(alTail(f)), stbl, annotate, seen, nil)
			return xarTsHoistModImports(rem, stbl, annotate, seen2, func() any { if (alLen(nested) == 0) { return acc }; return alCons(nested, acc) }())
		} else {
			return xarTsHoistModImports(rem, stbl, annotate, seen, acc)
		}
	}
}

// Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
// nested `pub mod` in Rust.
func xarRenderModuleEnv(form any, env any, stbl any, lang any, annotate any, docmap any, docPfx any) any {
	mname := alStr(alHead(alTail(form)))
	mlow := stringDowncase(mname)
	body := alTail(alTail(form))
	menv0 := xarEnvWithMod(xarEnvWithUsed(xarEnvEmptyS(lang, stbl), xarEnvUsed(env)), mlow, map[any]any{}, map[any]any{})
	menv := xarEnvSeedTopDefs(body, menv0, lang)
	bstr := xarRenderTopLoopEnv(body, stbl, lang, annotate, menv, docmap, docPfx, 0, nil)
	if alEqual(lang, "py") {
		return alCat("# module ", xarSanitizeComment(mname, nil), "\n\n", bstr)
	} else if alEqual(lang, "js") {
		return alCat("// module ", xarSanitizeComment(mname, nil), "\n\n", bstr)
	} else if alEqual(lang, "ts") {
		return alCat("export namespace ", xarFmtModPath(mname, "ts", xarStblKw(stbl, "ts")), " {\n", xarIndentBlock(bstr, "  "), "}\n\n")
	} else {
		return alCat(xarWrapRustMods(xarSplitDotLoop(mname, 0, alLen(mname), 0, nil), bstr, xarStblKw(stbl, "rust")), "\n")
	}
}

// Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
// external TypeScript ES imports above `export namespace`).
func xarRenderModule(form any, stbl any, lang any, annotate any) any {
	body := xarRenderModuleEnv(form, xarEnvEmptyS(lang, stbl), stbl, lang, annotate, map[any]any{}, "")
	if alEqual(lang, "ts") {
		hoisted, _seen := xarTsHoistModImports(alTail(alTail(form)), stbl, annotate, map[any]any{}, nil)
		return alCat(hoisted, body)
	} else {
		return body
	}
}

// Dispatch a single top-level or module-level form
// (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
func xarRenderTopFormEnv(f any, env any, stbl any, lang any, annotate any, docmap any, docPfx any, idx any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := alStr(alHead(f))
		flen := xarProperListLen(f)
		if ((alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-")) &&
			(flen >= 3) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			return xarRenderDefunEnv(f, xarStrEq2(hn, "defun-local", "def-"), env, stbl, lang)
		} else if (alEqual(hn, "defmacro") && (flen >= 3) && symbolp(alHead(alTail(f)))) {
			return xarRenderDefunEnvEx(f, nil, true, env, stbl, lang)
		} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarRenderDefstructEnv(f, env, stbl, lang)
		} else if (alEqual(hn, "data") &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarRenderDataEnv(f, env, stbl, lang)
		} else if (alEqual(hn, "type") &&
			(flen >= 3) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarRenderTypeAliasEnv(f, env, stbl, lang)
		} else if alEqual(hn, "export") {
			return xarRenderExport(alTail(f), lang)
		} else if alEqual(hn, "import") {
			if (alEqual(lang, "ts") && (!(xarEnvCurmod(env) == nil)) && alTruthy(xarTsExtImportP(f, stbl))) {
				return ""
			} else {
				return xarRenderImportIn(alTail(f), lang, stbl)
			}
		} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
			cpfx := func() any { if alEqual(docPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return "" }()
			return xarRenderModuleEnv(f, env, stbl, lang, annotate, docmap, cpfx)
		} else {
			return alCat(xarRenderStmts([]any{f}, "void", 0, env, stbl, lang, nil), "\n")
		}
	} else {
		return alCat(xarRenderStmts([]any{f}, "void", 0, env, stbl, lang, nil), "\n")
	}
}

// Render a single top-level form using a fresh scope environment backed by the symbol table.
func xarRenderTopForm(f any, stbl any, lang any) any {
	return xarRenderTopFormEnv(f, xarEnvEmptyS(lang, stbl), stbl, lang, nil, map[any]any{}, "", 0)
}

// Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
// TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
func xarRenderTopLoopEnvSeen(forms any, stbl any, lang any, annotate any, env any, docmap any, docPfx any, idx any, seen any, acc any) any {
	if (forms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		f := alHead(forms)
		isImp := (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "import"))
		isTopTs := (alEqual(lang, "ts") && (xarEnvCurmod(env) == nil))
		isTopTsMod := alAnd(
			isTopTs,
			func() any {
				return (pairp(f) &&
					symbolp(alHead(f)) &&
					alEqual(alStr(alHead(f)), "module") &&
					(xarProperListLen(f) >= 2) &&
					symbolp(alHead(alTail(f))))
			},
		)
		env2 := func() any { if alTruthy(isImp) { return xarEnvApplyImport(env, f, stbl, lang) }; return env }()
		code := xarRenderTopFormEnv(f, env, stbl, lang, annotate, docmap, docPfx, idx)
		if (alTruthy(isImp) && (alLen(code) == 0)) {
			return xarRenderTopLoopEnvSeen(alTail(forms), stbl, lang, annotate, env2, docmap, docPfx, alWrap((idx + 1)), seen, acc)
		} else if (alTruthy(isTopTs) &&
			alTruthy(isImp) &&
			alTruthy(xarTsExtImportP(f, stbl)) &&
			alHas(seen, code)) {
			return xarRenderTopLoopEnvSeen(alTail(forms), stbl, lang, annotate, env2, docmap, docPfx, alWrap((idx + 1)), seen, acc)
		} else if alTruthy(isTopTsMod) {
			hoisted, seen2 := xarTsHoistModImports(alTail(alTail(f)), stbl, annotate, seen, nil)
			ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, lang) }; return "" }()
			doc := xarRenderDocblockFor(f, docmap, docPfx, idx, lang)
			return xarRenderTopLoopEnvSeen(alTail(forms), stbl, lang, annotate, env2, docmap, docPfx, alWrap((idx + 1)), seen2, alCons(code, alCons(doc, alCons(ann, func() any { if (alLen(hoisted) == 0) { return acc }; return alCons(hoisted, acc) }()))))
		} else {
			ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, lang) }; return "" }()
			doc := xarRenderDocblockFor(f, docmap, docPfx, idx, lang)
			seen2 := func() any { if (alTruthy(isTopTs) && alTruthy(isImp) && alTruthy(xarTsExtImportP(f, stbl))) { return alPut(seen, code, true) }; return seen }()
			return xarRenderTopLoopEnvSeen(alTail(forms), stbl, lang, annotate, env2, docmap, docPfx, alWrap((idx + 1)), seen2, alCons(code, alCons(doc, alCons(ann, acc))))
		}
	}
}

// Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
// `--annotate` comments.
func xarRenderTopLoopEnv(forms any, stbl any, lang any, annotate any, env any, docmap any, docPfx any, idx any, acc any) any {
	return xarRenderTopLoopEnvSeen(forms, stbl, lang, annotate, env, docmap, docPfx, idx, map[any]any{}, acc)
}

// Render a program's top-level forms after seeding top-level definition names into the initial scope.
func xarRenderTopLoop(forms any, stbl any, lang any, annotate any, acc any) any {
	return xarRenderTopLoopEnv(forms, stbl, lang, annotate, xarEnvSeedTopDefs(forms, xarEnvEmptyS(lang, stbl), lang), map[any]any{}, "", 0, acc)
}

// Only aliases whose behaviour is identical for EVERY input (including ill-typed ones and
// error messages) may be canonicalized: verified against the compiler.  The polymorphic
// 1-token forms len/at/put/str/sym/int are NOT equivalent to the typed builtins
// (string-length, vec-ref, vec-set, number-to-string, string-to-number, ...): the typed
// ones raise on wrong types or differ on valid input (f64->str 5 = "5.0"), the polymorphic
// ones silently accept, so rewriting one into the other would change behaviour.
func xarCompactRenameBuiltin(hn any) any {
	if alEqual(hn, "string-append") {
		return alSym("cat")
	} else if alEqual(hn, "substring") {
		return alSym("sub")
	} else if alEqual(hn, "map-get") {
		return alSym("get")
	} else if alEqual(hn, "map-get-or") {
		return alSym("get-or")
	} else if alEqual(hn, "map-has") {
		return alSym("has")
	} else if alEqual(hn, "map-del") {
		return alSym("del")
	} else {
		return nil
	}
}

// Record a non-wildcard bound symbol in the compact rewriter's lexical shadow set.
func xarCompactBindSym(sym any, bound any) any {
	if symbolp(sym) {
		nm := alStr(sym)
		if alEqual(nm, "_") {
			return bound
		} else {
			return alPut(bound, nm, true)
		}
	} else {
		return bound
	}
}

// Extract the variable symbol from a possibly typed `let` binder and add it to the lexical shadow
// set.
func xarCompactBindLhs(lhs any, bound any) any {
	sym, _ht, _ty := xarSplitLetLhs(lhs)
	return xarCompactBindSym(sym, bound)
}

// Add all parameter symbols (including rest parameters) of a `def`/`lambda` to the compact rewriter's
// shadow set.
func xarCompactBindParams(ps any, bound any) any {
	if (ps == nil) {
		return bound
	} else if pairp(ps) {
		sym, _ht, _ty := xarSplitTypedItem(alHead(ps))
		return xarCompactBindParams(alTail(ps), xarCompactBindSym(sym, bound))
	} else if symbolp(ps) {
		return xarCompactBindSym(ps, bound)
	} else {
		return bound
	}
}

// Recursively compact refinement predicates inside typed parameter declarations while leaving plain
// parameters untouched.
func xarCompactParamsListCtx(ps any, bound any, stbl any, modCtx any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if pairp(ps) {
		sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(ps))
		if alTruthy(hasPred) {
			return xarCompactParamsListCtx(alTail(ps), bound, stbl, modCtx, alCons([]any{sym, ty, xarCompactExprCtx(pred, bound, stbl, modCtx)}, acc))
		} else {
			return xarCompactParamsListCtx(alTail(ps), bound, stbl, modCtx, alCons(alHead(ps), acc))
		}
	} else {
		return reverse(xarRevAppend(acc, ps))
	}
}

// Convenience wrapper compacting parameter refinement predicates without symbol-table or module
// context.
func xarCompactParamsList(ps any, bound any, acc any) any {
	return xarCompactParamsListCtx(ps, bound, nil, nil, acc)
}

// Add all destructured binder variables of an `mv-let`/`bind` form to the compact rewriter's shadow
// set.
func xarCompactBindVarList(vars any, bound any) any {
	if (vars == nil) {
		return bound
	} else if pairp(vars) {
		return xarCompactBindVarList(alTail(vars), xarCompactBindLhs(alHead(vars), bound))
	} else if symbolp(vars) {
		return xarCompactBindSym(vars, bound)
	} else {
		return bound
	}
}

// Collect lexical binders introduced by a list of match sub-patterns for the compact rewriter.
func xarCompactPatBindList(pats any, bound any) any {
	if (pats == nil) {
		return bound
	} else if pairp(pats) {
		return xarCompactPatBindList(alTail(pats), xarCompactPatBind(alHead(pats), bound))
	} else {
		return xarCompactPatBind(pats, bound)
	}
}

// Record variable symbols bound by a `match` pattern (skipping literals, quotes, `_`, `nil`, `t`) so
// body rewrites respect shadowing.
func xarCompactPatBind(pat any, bound any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return bound
	} else if symbolp(pat) {
		nm := alStr(pat)
		if (alEqual(nm, "_") || alEqual(nm, "nil") || alEqual(nm, "t")) {
			return bound
		} else {
			return alPut(bound, nm, true)
		}
	} else if (!pairp(pat)) {
		return bound
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
		return bound
	} else if symbolp(alHead(pat)) {
		return xarCompactPatBindList(alTail(pat), bound)
	} else {
		return bound
	}
}

// Apply semantics-preserving compact canonicalization to every expression in a list.
func xarCompactExprListCtx(xs any, bound any, stbl any, modCtx any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xarCompactExprListCtx(alTail(xs), bound, stbl, modCtx, alCons(xarCompactExprCtx(alHead(xs), bound, stbl, modCtx), acc))
	}
}

// Convenience wrapper compacting a list of expressions without symbol-table or module context.
func xarCompactExprList(xs any, bound any, acc any) any {
	return xarCompactExprListCtx(xs, bound, nil, nil, acc)
}

// Compact parallel `let`/`par-let` binding RHS expressions under the outer shadow set while
// accumulating newly bound names.
func xarCompactLetBndsCtx(bnds any, outerBound any, curBound any, stbl any, modCtx any, acc any) (any, any) {
	if (bnds == nil) {
		return reverse(acc), curBound
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			lhs := alHead(b)
			rhs2 := xarCompactExprCtx(alHead(alTail(b)), outerBound, stbl, modCtx)
			nb := alCons(lhs, alCons(rhs2, alTail(alTail(b))))
			nbound := xarCompactBindLhs(lhs, curBound)
			return xarCompactLetBndsCtx(alTail(bnds), outerBound, nbound, stbl, modCtx, alCons(nb, acc))
		} else {
			return xarCompactLetBndsCtx(alTail(bnds), outerBound, xarCompactBindLhs(b, curBound), stbl, modCtx, alCons(b, acc))
		}
	}
}

// Compact sequential `let*` bindings, extending the lexical shadow set after each binding.
func xarCompactLetstarBndsCtx(bnds any, bound any, stbl any, modCtx any, acc any) (any, any) {
	if (bnds == nil) {
		return reverse(acc), bound
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			lhs := alHead(b)
			rhs2 := xarCompactExprCtx(alHead(alTail(b)), bound, stbl, modCtx)
			nb := alCons(lhs, alCons(rhs2, alTail(alTail(b))))
			nbound := xarCompactBindLhs(lhs, bound)
			return xarCompactLetstarBndsCtx(alTail(bnds), nbound, stbl, modCtx, alCons(nb, acc))
		} else {
			return xarCompactLetstarBndsCtx(alTail(bnds), xarCompactBindLhs(b, bound), stbl, modCtx, alCons(b, acc))
		}
	}
}

// Compact every test and body expression across all `(cond ...)` clauses.
func xarCompactCondClausesCtx(clauses any, bound any, stbl any, modCtx any, acc any) any {
	if (clauses == nil) {
		return reverse(acc)
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xarProperListP(cl))) {
			return xarCompactCondClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(xarCompactExprListCtx(cl, bound, stbl, modCtx, nil), acc))
		} else {
			return xarCompactCondClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(cl, acc))
		}
	}
}

// Compact `case` clause bodies while leaving the literal key patterns in clause heads untouched.
func xarCompactCaseClausesCtx(clauses any, bound any, stbl any, modCtx any, acc any) any {
	if (clauses == nil) {
		return reverse(acc)
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xarProperListP(cl))) {
			ncl := alCons(alHead(cl), xarCompactExprListCtx(alTail(cl), bound, stbl, modCtx, nil))
			return xarCompactCaseClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(ncl, acc))
		} else {
			return xarCompactCaseClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(cl, acc))
		}
	}
}

// Compact `match` clause `:when` guards and bodies under each clause's pattern-extended shadow set.
func xarCompactMatchClausesCtx(clauses any, bound any, stbl any, modCtx any, acc any) any {
	if (clauses == nil) {
		return reverse(acc)
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xarProperListP(cl)) && pairp(alTail(cl))) {
			pat, hasG, guard, body := xarSplitMatchClause(cl)
			cbound := xarCompactPatBind(pat, bound)
			body2 := xarCompactExprListCtx(body, cbound, stbl, modCtx, nil)
			ncl := func() any { if alTruthy(hasG) { return alCons(pat, alCons(alHead(alTail(cl)), alCons(xarCompactExprCtx(guard, cbound, stbl, modCtx), body2))) }; return alCons(pat, body2) }()
			return xarCompactMatchClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(ncl, acc))
		} else {
			return xarCompactMatchClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(cl, acc))
		}
	}
}

// Compact `recv-match` `:after` timeout clauses and pattern-guarded message clauses.
func xarCompactRecvClausesCtx(clauses any, bound any, stbl any, modCtx any, acc any) any {
	if (clauses == nil) {
		return reverse(acc)
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xarProperListP(cl))) {
			if (pairp(alHead(cl)) &&
				symbolp(alHead(alHead(cl))) &&
				alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after")) {
				a0 := alHead(cl)
				na0 := func() any { if pairp(alTail(a0)) { return alCons(alHead(a0), alCons(xarCompactExprCtx(alHead(alTail(a0)), bound, stbl, modCtx), alTail(alTail(a0)))) }; return a0 }()
				ncl := alCons(na0, xarCompactExprListCtx(alTail(cl), bound, stbl, modCtx, nil))
				return xarCompactRecvClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(ncl, acc))
			} else {
				pat, hasG, guard, body := xarSplitMatchClause(cl)
				cbound := xarCompactPatBind(pat, bound)
				body2 := xarCompactExprListCtx(body, cbound, stbl, modCtx, nil)
				ncl := func() any { if alTruthy(hasG) { return alCons(pat, alCons(alHead(alTail(cl)), alCons(xarCompactExprCtx(guard, cbound, stbl, modCtx), body2))) }; return alCons(pat, body2) }()
				return xarCompactRecvClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(ncl, acc))
			}
		} else {
			return xarCompactRecvClausesCtx(alTail(clauses), bound, stbl, modCtx, alCons(cl, acc))
		}
	}
}

// Compact a function/lambda's optional return refinement predicate (with `result` bound and local
// type parameters), capability header, and body forms.
func xarCompactRetRestTp(rest any, bound any, stbl any, tpset any, modCtx any) any {
	hasRet, rawRet, hasCap, capSpec, reqs, ens, decs, body := xarSplitDefunPartsEx(rest)
	afterRetList := func() any {
		if alTruthy(hasRet) {
			r2 := alTail(alTail(rest))
			if alTruthy(hasCap) {
				return alTail(r2)
			} else {
				return r2
			}
		} else if alTruthy(hasCap) {
			return alTail(rest)
		} else {
			return rest
		}
	}()
	compRest := func() any { if ((hasRet == nil) && (hasCap == nil) && (reqs == nil) && (ens == nil) && (decs == nil)) { return xarCompactExprListCtx(rest, bound, stbl, modCtx, nil) }; return xarCompactExprListCtx(afterRetList, bound, stbl, modCtx, nil) }()
	withCap := func() any { if alTruthy(hasCap) { return alCons(capSpec, compRest) }; return compRest }()
	if (!alTruthy(hasRet)) {
		return withCap
	} else {
		rbase, hasRp, rpred := xarSplitRetRefinementTp(rawRet, stbl, tpset, modCtx)
		nret := func() any { if alTruthy(hasRp) { return []any{rbase, xarCompactExprCtx(rpred, alPut(bound, "result", true), stbl, modCtx)} }; return rawRet }()
		return alCons(alSym("->"), alCons(nret, withCap))
	}
}

// Compact a function/lambda's optional return refinement predicate (with `result` bound), capability
// header, and body forms.
func xarCompactRetRestCtx(rest any, bound any, stbl any, modCtx any) any {
	return xarCompactRetRestTp(rest, bound, stbl, nil, modCtx)
}

// Convenience wrapper compacting a function/lambda tail without symbol-table or module context.
func xarCompactRetRest(rest any, bound any) any {
	return xarCompactRetRestCtx(rest, bound, nil, nil)
}

// Quasiquote depth-aware walker for AST compact rewriting (Sol-5):
// never rewrites heads or keywords inside quasiquoted data; only rewrites active unquoted code at depth 1.
func xarCompactQqCtx(expr any, depth any, bound any, stbl any, modCtx any) any {
	if (!pairp(expr)) {
		return expr
	} else if (symbolp(alHead(expr)) && alTruthy(xarProperListP(expr)) && (xarProperListLen(expr) == 2)) {
		hn := alStr(alHead(expr))
		if alEqual(hn, "quasiquote") {
			return []any{
				alHead(expr),
				xarCompactQqCtx(alHead(alTail(expr)), alWrap((depth + 1)), bound, stbl, modCtx),
			}
		} else if (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) {
			if (depth == 1) {
				return []any{alHead(expr), xarCompactExprCtx(alHead(alTail(expr)), bound, stbl, modCtx)}
			} else {
				return []any{
					alHead(expr),
					xarCompactQqCtx(alHead(alTail(expr)), alWrap((depth - 1)), bound, stbl, modCtx),
				}
			}
		} else {
			return alCons(xarCompactQqCtx(alHead(expr), depth, bound, stbl, modCtx), xarCompactQqCtx(alTail(expr), depth, bound, stbl, modCtx))
		}
	} else {
		return alCons(xarCompactQqCtx(alHead(expr), depth, bound, stbl, modCtx), xarCompactQqCtx(alTail(expr), depth, bound, stbl, modCtx))
	}
}

// AST-level compact canonicalizer rewriting exact aliases (`mv-let`->`bind`, 0-arg `make-map`->`map`,
// `string-append`->`cat`, etc.) while respecting lexical shadowing.
func xarCompactExprCtx(expr any, bound any, stbl any, modCtx any) any {
	if ((!pairp(expr)) || (!alTruthy(xarProperListP(expr)))) {
		return expr
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return alCons(xarCompactExprCtx(hd, bound, stbl, modCtx), xarCompactExprListCtx(args, bound, stbl, modCtx, nil))
		} else {
			hn := alStr(hd)
			if alTruthy(xarStrEq2(hn, "quote", "__xa_vec_lit")) {
				return expr
			} else if (alEqual(hn, "quasiquote") && (xarProperListLen(args) == 1)) {
				return []any{hd, xarCompactQqCtx(alHead(args), 1, bound, stbl, modCtx)}
			} else if (alTruthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(alTail(args))) {
				vars := alHead(args)
				prod2 := xarCompactExprCtx(alHead(alTail(args)), bound, stbl, modCtx)
				bound2 := xarCompactBindVarList(vars, bound)
				body2 := xarCompactExprListCtx(alTail(alTail(args)), bound2, stbl, modCtx, nil)
				return alCons(alSym("bind"), alCons(vars, alCons(prod2, body2)))
			} else if (alTruthy(xarStrEq2(hn, "let", "par-let")) &&
				pairp(args) &&
				alTruthy(xarProperListP(alHead(args)))) {
				bnds2, bound2 := xarCompactLetBndsCtx(alHead(args), bound, bound, stbl, modCtx, nil)
				return alCons(func() any { if alEqual(hn, "par-let") { return alSym("par-let") }; return alSym("let") }(), alCons(bnds2, xarCompactExprListCtx(alTail(args), bound2, stbl, modCtx, nil)))
			} else if (alEqual(hn, "let*") && pairp(args) && alTruthy(xarProperListP(alHead(args)))) {
				bnds2, bound2 := xarCompactLetstarBndsCtx(alHead(args), bound, stbl, modCtx, nil)
				return alCons(alSym("let*"), alCons(bnds2, xarCompactExprListCtx(alTail(args), bound2, stbl, modCtx, nil)))
			} else if (alEqual(hn, "lambda") && pairp(args)) {
				params := alHead(args)
				bound2 := xarCompactBindParams(params, bound)
				params2 := xarCompactParamsListCtx(params, bound2, stbl, modCtx, nil)
				rest2 := xarCompactRetRestCtx(alTail(args), bound2, stbl, modCtx)
				return alCons(alSym("lambda"), alCons(params2, rest2))
			} else if alEqual(hn, "cond") {
				return alCons(alSym("cond"), xarCompactCondClausesCtx(args, bound, stbl, modCtx, nil))
			} else if (alEqual(hn, "case") && pairp(args)) {
				return alCons(alSym("case"), alCons(xarCompactExprCtx(alHead(args), bound, stbl, modCtx), xarCompactCaseClausesCtx(alTail(args), bound, stbl, modCtx, nil)))
			} else if (alEqual(hn, "match") && pairp(args)) {
				return alCons(alSym("match"), alCons(xarCompactExprCtx(alHead(args), bound, stbl, modCtx), xarCompactMatchClausesCtx(alTail(args), bound, stbl, modCtx, nil)))
			} else if (alEqual(hn, "recv-match") && pairp(args)) {
				return alCons(alSym("recv-match"), xarCompactRecvClausesCtx(args, bound, stbl, modCtx, nil))
			} else if alTruthy(xarStrEq2(hn, "with-arena", "->>")) {
				return alCons(hd, xarCompactExprListCtx(args, bound, stbl, modCtx, nil))
			} else if (alEqual(hn, "make-map") && (args == nil)) {
				if (alHas(bound, "make-map") || alHas(bound, "map")) {
					return expr
				} else {
					return []any{alSym("map")}
				}
			} else {
				ren := func() any { if alHas(bound, hn) { return nil }; return xarCompactRenameBuiltin(hn) }()
				nhd := func() any { if ((!(ren == nil)) && (!(alHas(bound, alStr(ren))))) { return ren }; return hd }()
				return alCons(nhd, xarCompactExprListCtx(args, bound, stbl, modCtx, nil))
			}
		}
	}
}

// Convenience wrapper running AST-level compact canonicalization with no symbol-table or module
// context.
func xarCompactExpr(expr any, bound any) any {
	return xarCompactExprCtx(expr, bound, nil, nil)
}

// Canonicalize top-level declarations (`defun`->`def`, `defun-local`->`def-`, `defstruct`->`struct`)
// with top-level shadow bindings seeded in `top-bound`.
func xarCompactTopFormCtxB(f any, topBound any, stbl any, modCtx any) any {
	if (!(pairp(f) && symbolp(alHead(f)) && alTruthy(xarProperListP(f)))) {
		return xarCompactExprCtx(f, topBound, stbl, modCtx)
	} else {
		hn := alStr(alHead(f))
		flen := xarProperListLen(f)
		if ((alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-")) &&
			(flen >= 3) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			_fsym, _fraw, tps := xarSplitFnHdr(alHead(alTail(f)))
			nhd := func() any { if alTruthy(xarStrEq2(hn, "defun", "def")) { return alSym("def") }; return alSym("def-") }()
			fname := alHead(alTail(f))
			tpset := func() any { if (tps == nil) { return nil }; return xarTparamStrsToSet(tps, map[any]any{}) }()
			params := alHead(alTail(alTail(f)))
			rest := alTail(alTail(alTail(f)))
			bound := xarCompactBindParams(params, topBound)
			params2 := xarCompactParamsListCtx(params, bound, stbl, modCtx, nil)
			rest2 := xarCompactRetRestTp(rest, bound, stbl, tpset, modCtx)
			return alCons(nhd, alCons(fname, alCons(params2, rest2)))
		} else if (alEqual(hn, "defmacro") && (flen >= 4) && symbolp(alHead(alTail(f)))) {
			params := alHead(alTail(alTail(f)))
			body := alTail(alTail(alTail(f)))
			bound := xarCompactBindParams(params, topBound)
			return alCons(alHead(f), alCons(alHead(alTail(f)), alCons(params, xarCompactExprListCtx(body, bound, stbl, modCtx, nil))))
		} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return alCons(alSym("struct"), alTail(f))
		} else if (alEqual(hn, "data") &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return f
		} else if (alEqual(hn, "type") &&
			(flen >= 3) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return f
		} else if alTruthy(xarStrEq2(hn, "export", "import")) {
			return f
		} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
			mpfx := stringDowncase(alStr(alHead(alTail(f))))
			return alCons(alSym("module"), alCons(alHead(alTail(f)), xarCompactFormsCtxLoop(alTail(alTail(f)), topBound, stbl, xarModCtxEmpty(mpfx), nil)))
		} else {
			return xarCompactExprCtx(f, topBound, stbl, modCtx)
		}
	}
}

// Canonicalize a top-level declaration without pre-seeded top-level shadow bindings.
func xarCompactTopFormCtx(f any, stbl any, modCtx any) any {
	return xarCompactTopFormCtxB(f, map[any]any{}, stbl, modCtx)
}

// Convenience wrapper canonicalizing a single top-level form without symbol-table or module context.
func xarCompactTopForm(f any) any {
	return xarCompactTopFormCtx(f, nil, nil)
}

// Inner loop for `xar-compact-forms-ctx` carrying top-level shadow bindings across forms.
func xarCompactFormsCtxLoop(forms any, topBound any, stbl any, modCtx any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		mctx2 := func() any { if (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "import")) { return xarModCtxApplyImport(modCtx, f, stbl) }; return modCtx }()
		return xarCompactFormsCtxLoop(alTail(forms), topBound, stbl, mctx2, alCons(xarCompactTopFormCtxB(f, topBound, stbl, modCtx), acc))
	}
}

// Canonicalize a sequence of top-level forms while propagating `(import ...)` context and
// top-level user definitions (`def`/`defmacro`/`data`/`struct`) for shadow-safe renaming.
func xarCompactFormsCtx(forms any, stbl any, modCtx any, acc any) any {
	return xarCompactFormsCtxLoop(forms, xarCsCollectTopfns(forms), stbl, modCtx, acc)
}

// Convenience wrapper canonicalizing a form list without symbol-table or module context.
func xarCompactForms(forms any, acc any) any {
	return xarCompactFormsCtx(forms, nil, nil, acc)
}

// Tail-recursive flat formatter (handles strings with escapes, 'quote, #(vec), dotted pairs)
// Split a cons chain into its reversed proper elements and dotted tail, stopping before
// `__xa_vec_lit` tails.
func xarFmtCollectList(cur any, acc any) any {
	if (pairp(cur) && (!(symbolp(alHead(cur)) && alEq(alHead(cur), alSym("__xa_vec_lit"))))) {
		return xarFmtCollectList(alTail(cur), alCons(alHead(cur), acc))
	} else {
		return alCons(acc, cur)
	}
}

// Push reversed list elements separated by spaces onto the flat formatter's explicit work stack.
func xarFmtPushRevElems(relems any, stk any) any {
	if (relems == nil) {
		return stk
	} else {
		nxt := alTail(relems)
		s1 := alCons(alCons(1, alHead(relems)), stk)
		s2 := func() any { if (nxt == nil) { return s1 }; return alCons(alCons(0, " "), s1) }()
		return xarFmtPushRevElems(nxt, s2)
	}
}

// Tail-recursive stack machine serializing an S-expression onto a single line with escaped strings,
// `'quote`, `#(vec)`, and dotted pairs.
func xarFmtCompactFlatLoop(stk any, out any) any {
	if (stk == nil) {
		return bytesConcat(reverse(out))
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		item := alTail(top)
		if (tag == 0) {
			return xarFmtCompactFlatLoop(rem, alCons(item, out))
		} else if (item == nil) {
			return xarFmtCompactFlatLoop(rem, alCons("nil", out))
		} else if alEq(item, true) {
			return xarFmtCompactFlatLoop(rem, alCons("t", out))
		} else if symbolp(item) {
			return xarFmtCompactFlatLoop(rem, alCons(alStr(item), out))
		} else if numberp(item) {
			return xarFmtCompactFlatLoop(rem, alCons(alStr(item), out))
		} else if f64p(item) {
			return xarFmtCompactFlatLoop(rem, alCons(alStr(item), out))
		} else if stringp(item) {
			return xarFmtCompactFlatLoop(rem, alCons(xarEscapeStr(item), out))
		} else if vecp(item) {
			relems := reverse(xarVecToList(item))
			s1 := alCons(alCons(0, ")"), rem)
			s2 := xarFmtPushRevElems(relems, s1)
			return xarFmtCompactFlatLoop(s2, alCons("#(", out))
		} else if pairp(item) {
			if (symbolp(alHead(item)) &&
				alEq(alHead(item), alSym("quote")) &&
				pairp(alTail(item)) &&
				(alTail(alTail(item)) == nil)) {
				return xarFmtCompactFlatLoop(alCons(alCons(1, alHead(alTail(item))), rem), alCons("'", out))
			} else if (symbolp(alHead(item)) &&
				alEq(alHead(item), alSym("__xa_vec_lit")) &&
				alTruthy(xarProperListP(alTail(item)))) {
				relems := reverse(alTail(item))
				s1 := alCons(alCons(0, ")"), rem)
				s2 := xarFmtPushRevElems(relems, s1)
				return xarFmtCompactFlatLoop(s2, alCons("#(", out))
			} else if (symbolp(alHead(item)) &&
				(alEq(alHead(item), alSym("fn")) || alEq(alHead(item), alSym("function"))) &&
				pairp(alTail(item)) &&
				(alHead(alTail(item)) == nil) &&
				pairp(alTail(alTail(item))) &&
				(alTail(alTail(alTail(item))) == nil)) {
				return xarFmtCompactFlatLoop(alCons(alCons(0, alCat("(", alStr(alHead(item)), " () ")), alCons(alCons(1, alHead(alTail(alTail(item)))), alCons(alCons(0, ")"), rem))), out)
			} else {
				col := xarFmtCollectList(item, nil)
				relems := alHead(col)
				tail := alTail(col)
				s1 := alCons(alCons(0, ")"), rem)
				s2 := func() any { if (tail == nil) { return s1 }; return alCons(alCons(0, " . "), alCons(alCons(1, tail), s1)) }()
				s3 := xarFmtPushRevElems(relems, s2)
				return xarFmtCompactFlatLoop(s3, alCons("(", out))
			}
		} else {
			return xarFmtCompactFlatLoop(rem, alCons(formatSexp(item), out))
		}
	}
}

// Format an S-expression as a single flat canonical line.
func xarFmtCompactFlat(val any) any {
	return xarFmtCompactFlatLoop([]any{alCons(1, val)}, nil)
}

// Prevent single-line collapsing when an empty parameter/binding list (`nil`) must print as `()` via
// multi-line formatting.
func xarFmtCompactHasEmptyBindlistP(node any) any {
	if (pairp(node) && symbolp(alHead(node))) {
		hn := alStr(alHead(node))
		if (alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "defun-local")) {
			return (pairp(alTail(node)) && pairp(alTail(alTail(node))) && (alHead(alTail(alTail(node))) == nil))
		} else if (alEqual(hn, "lambda") ||
			alEqual(hn, "let") ||
			alEqual(hn, "par-let") ||
			alEqual(hn, "let*") ||
			alEqual(hn, "bind") ||
			alEqual(hn, "mv-let")) {
			return (pairp(alTail(node)) && (alHead(alTail(node)) == nil))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Format a parameter or binder list, printing empty `nil` as `()` instead of `nil`.
func xarFmtCompactParams(ps any) any {
	if (ps == nil) {
		return "()"
	} else {
		return xarFmtCompactFlat(ps)
	}
}

// Format a sequence of indented child forms separated by a precomputed newline-and-padding string.
func xarFmtCompactItems(items any, col any, sep any, acc any) any {
	if (items == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := xarFmtCompactNode(alHead(items), col)
		return xarFmtCompactItems(alTail(items), col, sep, alCons(s, alCons(sep, acc)))
	}
}

// Pretty-print a `let`/`let*` binding pair on one line if it fits within column limits, or break
// before its RHS.
func xarFmtCompactBinding(b any, bcol any) any {
	bflat := xarFmtCompactFlat(b)
	if ((alLen(bflat) <= 72) && (alWrap((bcol + alLen(bflat))) <= 96)) {
		return bflat
	} else if (pairp(b) && alTruthy(xarProperListP(b)) && (xarProperListLen(b) == 2)) {
		lhsS := xarFmtCompactFlat(alHead(b))
		rhs := alHead(alTail(b))
		rhsCol := alWrap((bcol + alWrap((alLen(lhsS) + 2))))
		if (rhsCol <= 60) {
			return alCat("(", lhsS, " ", xarFmtCompactNode(rhs, rhsCol), ")")
		} else {
			return alCat("(", lhsS, "\n", xarSpacesLoop(alWrap((bcol + 2)), nil), xarFmtCompactNode(rhs, alWrap((bcol + 2))), ")")
		}
	} else {
		return bflat
	}
}

// Pretty-print a `let`/`let*` binding list with each binding aligned at the opening binding column.
func xarFmtCompactBindings(bnds any, bcol any, first any, acc any) any {
	if (bnds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		bs := xarFmtCompactBinding(alHead(bnds), bcol)
		pfx := func() any { if alTruthy(first) { return "" }; return alCat("\n", xarSpacesLoop(bcol, nil)) }()
		return xarFmtCompactBindings(alTail(bnds), bcol, nil, alCons(bs, alCons(pfx, acc)))
	}
}

// Pretty-print a `cond`/`case`/`match` clause flat when short, or with indented body lines when long.
func xarFmtCompactClause(cl any, col any) any {
	cflat := xarFmtCompactFlat(cl)
	if ((alLen(cflat) <= 72) && (alWrap((col + alLen(cflat))) <= 96)) {
		return cflat
	} else if (pairp(cl) && alTruthy(xarProperListP(cl))) {
		headS := xarFmtCompactNode(alHead(cl), alWrap((col + 1)))
		sep := alCat("\n", xarSpacesLoop(alWrap((col + 2)), nil))
		bodyS := xarFmtCompactItems(alTail(cl), alWrap((col + 2)), sep, nil)
		return alCat("(", headS, bodyS, ")")
	} else {
		return cflat
	}
}

// Pretty-print a sequence of `cond`/`case`/`match` clauses separated by a newline and indentation.
func xarFmtCompactClauses(clauses any, col any, sep any, acc any) any {
	if (clauses == nil) {
		return bytesConcat(reverse(acc))
	} else {
		cs := xarFmtCompactClause(alHead(clauses), col)
		return xarFmtCompactClauses(alTail(clauses), col, sep, alCons(cs, alCons(sep, acc)))
	}
}

// Pretty-print `def`/`def-`/`defun`/`lambda` keeping name, params, optional `-> RetType`, and
// capability spec on the header line.
func xarFmtCompactDefun(hn any, node any, col any) any {
	isLam := alEqual(hn, "lambda")
	params := func() any { if alTruthy(isLam) { return alHead(alTail(node)) }; return alHead(alTail(alTail(node))) }()
	pstr := xarFmtCompactParams(params)
	hdr0 := func() any { if alTruthy(isLam) { return alCat("(lambda ", pstr) }; return alCat("(", hn, " ", xarFmtCompactFlat(alHead(alTail(node))), " ", pstr) }()
	rest := func() any { if alTruthy(isLam) { return alTail(alTail(node)) }; return alTail(alTail(alTail(node))) }()
	hasRet := (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEq(alHead(rest), alSym("->")) &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest))))
	hdr1 := func() any { if alTruthy(hasRet) { return alCat(hdr0, " -> ", xarFmtCompactFlat(alHead(alTail(rest)))) }; return hdr0 }()
	rest1 := func() any { if alTruthy(hasRet) { return alTail(alTail(rest)) }; return rest }()
	hasCap := alAnd(
		pairp(rest1),
		func() any {
			return alAnd(xarCapSpecValidP(alHead(rest1)), func() any { return pairp(alTail(rest1)) })
		},
	)
	hdr := func() any { if alTruthy(hasCap) { return alCat(hdr1, " ", xarFmtCompactFlat(alHead(rest1))) }; return hdr1 }()
	body := func() any { if alTruthy(hasCap) { return alTail(rest1) }; return rest1 }()
	bcol := alWrap((col + 2))
	sep := alCat("\n", xarSpacesLoop(bcol, nil))
	return alCat(hdr, xarFmtCompactItems(body, bcol, sep, nil), ")")
}

// Pretty-print `let`/`par-let`/`let*` with column-aligned bindings and 2-space indented body forms.
func xarFmtCompactLet(hn any, node any, col any) any {
	bnds := alHead(alTail(node))
	body := alTail(alTail(node))
	bcol := alWrap((col + func() any {
		if alEqual(hn, "let") {
			return 6
		} else if alEqual(hn, "let*") {
			return 7
		} else {
			return 10
		}
	}()))
	bndsS := func() any { if (bnds == nil) { return "()" }; return alCat("(", xarFmtCompactBindings(bnds, bcol, true, nil), ")") }()
	bodyCol := alWrap((col + 2))
	sep := alCat("\n", xarSpacesLoop(bodyCol, nil))
	return alCat("(", hn, " ", bndsS, xarFmtCompactItems(body, bodyCol, sep, nil), ")")
}

// Pretty-print `bind`/`mv-let`, keeping short producer expressions on the header line and wrapping
// long ones.
func xarFmtCompactBind(hn any, node any, col any) any {
	varsS := xarFmtCompactParams(alHead(alTail(node)))
	prod := alHead(alTail(alTail(node)))
	body := alTail(alTail(alTail(node)))
	pflat := xarFmtCompactFlat(prod)
	bcol := alWrap((col + 2))
	sep := alCat("\n", xarSpacesLoop(bcol, nil))
	pfxLen := alWrap((alLen(hn) + alWrap((alLen(varsS) + 3))))
	prodS := func() any { if ((alLen(pflat) <= 64) && (alWrap((col + alWrap((pfxLen + alLen(pflat))))) <= 96)) { return alCat(" ", pflat) }; return alCat(sep, xarFmtCompactNode(prod, bcol)) }()
	return alCat("(", hn, " ", varsS, prodS, xarFmtCompactItems(body, bcol, sep, nil), ")")
}

// Pretty-print `(if test then else)` with the test on the header line and branches indented by 2
// spaces.
func xarFmtCompactIf(node any, col any) any {
	tst := alHead(alTail(node))
	thn := alHead(alTail(alTail(node)))
	elsRest := alTail(alTail(alTail(node)))
	tflat := xarFmtCompactFlat(tst)
	tstS := func() any { if (alWrap((col + alWrap((4 + alLen(tflat))))) <= 88) { return tflat }; return xarFmtCompactNode(tst, alWrap((col + 4))) }()
	bcol := alWrap((col + 2))
	sep := alCat("\n", xarSpacesLoop(bcol, nil))
	thnS := alCat(sep, xarFmtCompactNode(thn, bcol))
	elsS := func() any { if (elsRest == nil) { return "" }; return alCat(sep, xarFmtCompactNode(alHead(elsRest), bcol)) }()
	return alCat("(if ", tstS, thnS, elsS, ")")
}

// Pretty-print any compact S-expression node, keeping forms under 72 chars (and column 96) flat and
// breaking special forms idiomatically.
func xarFmtCompactNode(node any, col any) any {
	if ((!pairp(node)) || (!alTruthy(xarProperListP(node)))) {
		return xarFmtCompactFlat(node)
	} else {
		hd := alHead(node)
		if (symbolp(hd) &&
			((alEq(hd, alSym("quote")) && pairp(alTail(node)) && (alTail(alTail(node)) == nil)) ||
				alEq(hd, alSym("__xa_vec_lit")))) {
			return xarFmtCompactFlat(node)
		} else {
			flat := xarFmtCompactFlat(node)
			flen := alLen(flat)
			shortOk := ((flen <= 72) &&
				(alWrap((col + flen)) <= 96) &&
				(!alTruthy(xarFmtCompactHasEmptyBindlistP(node))))
			if alTruthy(shortOk) {
				return flat
			} else if symbolp(hd) {
				hn := alStr(hd)
				len_2 := xarProperListLen(node)
				if ((alEqual(hn, "def") ||
						alEqual(hn, "def-") ||
						alEqual(hn, "defun") ||
						alEqual(hn, "defun-local")) &&
					(len_2 >= 3)) {
					return xarFmtCompactDefun(hn, node, col)
				} else if (alEqual(hn, "lambda") && (len_2 >= 2)) {
					return xarFmtCompactDefun(hn, node, col)
				} else if ((alEqual(hn, "struct") ||
						alEqual(hn, "defstruct") ||
						alEqual(hn, "data") ||
						alEqual(hn, "type")) &&
					(len_2 >= 2)) {
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(", hn, " ", xarFmtCompactFlat(alHead(alTail(node))), xarFmtCompactItems(alTail(alTail(node)), bcol, sep, nil), ")")
				} else if (alTruthy(xarStrEq2(hn, "fn", "function")) && (len_2 == 3) && (alHead(alTail(node)) == nil)) {
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(", hn, " ()", xarFmtCompactItems(alTail(alTail(node)), bcol, sep, nil), ")")
				} else if ((alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) &&
					(len_2 >= 2) &&
					alTruthy(xarProperListP(alHead(alTail(node))))) {
					return xarFmtCompactLet(hn, node, col)
				} else if (alTruthy(xarStrEq2(hn, "bind", "mv-let")) && (len_2 >= 3)) {
					return xarFmtCompactBind(hn, node, col)
				} else if (alEqual(hn, "if") && ((len_2 == 3) || (len_2 == 4))) {
					return xarFmtCompactIf(node, col)
				} else if alEqual(hn, "cond") {
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(cond", xarFmtCompactClauses(alTail(node), bcol, sep, nil), ")")
				} else if (alTruthy(xarStrEq2(hn, "case", "match")) && (len_2 >= 2)) {
					scrut := alHead(alTail(node))
					sflat := xarFmtCompactFlat(scrut)
					scol := alWrap((col + alWrap((alLen(hn) + 2))))
					scrutS := func() any { if (alWrap((scol + alLen(sflat))) <= 88) { return sflat }; return xarFmtCompactNode(scrut, scol) }()
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(", hn, " ", scrutS, xarFmtCompactClauses(alTail(alTail(node)), bcol, sep, nil), ")")
				} else if alEqual(hn, "progn") {
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(progn", xarFmtCompactItems(alTail(node), bcol, sep, nil), ")")
				} else if alEqual(hn, "with-arena") {
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(with-arena", xarFmtCompactItems(alTail(node), bcol, sep, nil), ")")
				} else if (alEqual(hn, "recv-match") && (len_2 >= 1)) {
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(recv-match", xarFmtCompactClauses(alTail(node), bcol, sep, nil), ")")
				} else if (alEqual(hn, "module") && (len_2 >= 2)) {
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					return alCat("(module ", xarFmtCompactFlat(alHead(alTail(node))), xarFmtCompactItems(alTail(alTail(node)), bcol, sep, nil), ")")
				} else {
					args := alTail(node)
					bcol := alWrap((col + 2))
					sep := alCat("\n", xarSpacesLoop(bcol, nil))
					if (args == nil) {
						return alCat("(", hn, ")")
					} else {
						a0flat := xarFmtCompactFlat(alHead(args))
						if (pairp(alTail(args)) &&
							(alLen(a0flat) <= 44) &&
							(alWrap((col + alWrap((alLen(hn) + alWrap((2 + alLen(a0flat))))))) <= 76)) {
							return alCat("(", hn, " ", a0flat, xarFmtCompactItems(alTail(args), bcol, sep, nil), ")")
						} else {
							return alCat("(", hn, xarFmtCompactItems(args, bcol, sep, nil), ")")
						}
					}
				}
			} else {
				hdS := xarFmtCompactNode(hd, alWrap((col + 1)))
				bcol := alWrap((col + 2))
				sep := alCat("\n", xarSpacesLoop(bcol, nil))
				return alCat("(", hdS, xarFmtCompactItems(alTail(node), bcol, sep, nil), ")")
			}
		}
	}
}

// Pretty-print all compacted top-level forms separated by blank lines with optional `; Alien:` source
// annotations.
func xarFmtCompactTopLoop(rawForms any, cmpForms any, annotate any, acc any) any {
	if (cmpForms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		rf := alHead(rawForms)
		cf := alHead(cmpForms)
		ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(rf, "compact") }; return "" }()
		code := xarFmtCompactNode(cf, 0)
		tail := func() any { if (alTail(cmpForms) == nil) { return "\n" }; return "\n\n" }()
		return xarFmtCompactTopLoop(alTail(rawForms), alTail(cmpForms), annotate, alCons(tail, alCons(code, alCons(ann, acc))))
	}
}

// Run AST-based compact canonicalization and pretty-printing (used when comments/layout do not need
// to be preserved).
func xarRenderCompact(forms any, _path any, opts any) (any, any, any, any, any) {
	stats := xarPrescan(forms)
	df := alAt(stats, 0)
	st := alAt(stats, 1)
	ef := alAt(stats, 2)
	annotate := func() any { if (opts == nil) { return nil }; return alGet(opts, "annotate") }()
	cforms := xarCompactFormsCtx(forms, alAt(stats, 7), map[any]any{}, nil)
	out := xarFmtCompactTopLoop(forms, cforms, annotate, nil)
	lines := xarCountLines(out)
	return out, df, st, ef, lines
}

// Source-preserving, comment-preserving, indentation-preserving lexical-scope-aware rewriter
// Map exact 1:1 long builtin names to their short Alien aliases as strings for in-place source
// rewriting.
func xarCsRenameBuiltin(hn any) any {
	if alEqual(hn, "string-append") {
		return "cat"
	} else if alEqual(hn, "substring") {
		return "sub"
	} else if alEqual(hn, "map-get") {
		return "get"
	} else if alEqual(hn, "map-get-or") {
		return "get-or"
	} else if alEqual(hn, "map-has") {
		return "has"
	} else if alEqual(hn, "map-del") {
		return "del"
	} else {
		return nil
	}
}

// Collect top-level and inline-module user function names so the source rewriter never renames
// shadowed builtins.
// Record generated struct accessor (`S-field`) and updater (`S-with-field`) names in the top-level shadow map.
func xarCsAddStructFields(sn any, fnames any, acc any) any {
	if (fnames == nil) {
		return acc
	} else {
		fn := stringDowncase(alStr(alHead(fnames)))
		return xarCsAddStructFields(sn, alTail(fnames), alPut(alPut(acc, alCat(sn, "-", fn), true), alCat(sn, "-with-", fn), true))
	}
}

// Record generated data variant field accessor (`V-field`) names in the top-level shadow map.
func xarCsAddDataFields(vn any, fnames any, acc any) any {
	if (fnames == nil) {
		return acc
	} else {
		fn := stringDowncase(alStr(alHead(fnames)))
		return xarCsAddDataFields(vn, alTail(fnames), alPut(acc, alCat(vn, "-", fn), true))
	}
}

// Record generated data constructor, predicate (`V-p`), and field accessor names in the top-level shadow map.
func xarCsAddDataVariants(vs any, acc any) any {
	if (vs == nil) {
		return acc
	} else {
		v := alHead(vs)
		if symbolp(v) {
			vn := stringDowncase(alStr(v))
			return xarCsAddDataVariants(alTail(vs), alPut(alPut(acc, vn, true), alCat(vn, "-p"), true))
		} else if (pairp(v) && symbolp(alHead(v))) {
			vn := stringDowncase(alStr(alHead(v)))
			__th_1 := true
			__th_2 := alPut(alPut(acc, vn, true), alCat(vn, "-p"), __th_1)
			__th_3 := xarCsAddDataFields(vn, xarFieldNamesLoop(alTail(v), nil), __th_2)
			return xarCsAddDataVariants(alTail(vs), __th_3)
		} else {
			return xarCsAddDataVariants(alTail(vs), acc)
		}
	}
}

// Record a list of imported symbol names in the top-level shadow map.
func xarCsAddSymList(syms any, acc any) any {
	if (!pairp(syms)) {
		return acc
	} else {
		s := alHead(syms)
		return xarCsAddSymList(alTail(syms), func() any { if symbolp(s) { return alPut(acc, stringDowncase(alStr(s)), true) }; return acc }())
	}
}

// Collect all top-level and module-nested definition, macro, struct, data, and `:only`-imported names that shadow builtin aliases.
func xarCsCollectTopfnsLoop(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			if ((alEq(alHead(f), alSym("defun")) ||
					alEq(alHead(f), alSym("def")) ||
					alEq(alHead(f), alSym("defun-local")) ||
					alEq(alHead(f), alSym("def-"))) &&
				pairp(alTail(f)) &&
				alTruthy(xarFnHdrP(alHead(alTail(f))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				return xarCsCollectTopfnsLoop(rem, alPut(acc, stringDowncase(fraw), true))
			} else if (alEq(alHead(f), alSym("defmacro")) && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
				return xarCsCollectTopfnsLoop(rem, alPut(acc, stringDowncase(alStr(alHead(alTail(f)))), true))
			} else if ((alEq(alHead(f), alSym("struct")) || alEq(alHead(f), alSym("defstruct"))) && pairp(alTail(f))) {
				_ssym, sraw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
				if (alLen(sraw) == 0) {
					return xarCsCollectTopfnsLoop(rem, acc)
				} else {
					sn := stringDowncase(sraw)
					a1 := alPut(alPut(alPut(acc, alCat("make-", sn), true), alCat(sn, "-p"), true), alCat(sn, "?"), true)
					fnames := xarFieldNamesLoop(xarStructFields(f, nil), nil)
					a2 := xarCsAddStructFields(sn, fnames, a1)
					return xarCsCollectTopfnsLoop(rem, a2)
				}
			} else if (alEq(alHead(f), alSym("data")) && pairp(alTail(f))) {
				_dsym, draw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
				if (alLen(draw) == 0) {
					return xarCsCollectTopfnsLoop(rem, acc)
				} else {
					dn := stringDowncase(draw)
					__th_1 := true
					__th_2 := alPut(acc, alCat(dn, "-p"), __th_1)
					__th_3 := xarCsAddDataVariants(alTail(alTail(f)), __th_2)
					return xarCsCollectTopfnsLoop(rem, __th_3)
				}
			} else if (alEq(alHead(f), alSym("import")) && pairp(alTail(f))) {
				hasAl, _alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
				a1 := func() any { if ((!alTruthy(hasAl)) && alTruthy(hasOn) && pairp(onlys)) { return xarCsAddSymList(onlys, acc) }; return acc }()
				return xarCsCollectTopfnsLoop(rem, a1)
			} else if (alEq(alHead(f), alSym("module")) && pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
				return xarCsCollectTopfnsLoop(rem, xarCsCollectTopfnsLoop(alTail(alTail(f)), acc))
			} else {
				return xarCsCollectTopfnsLoop(rem, acc)
			}
		} else {
			return xarCsCollectTopfnsLoop(rem, acc)
		}
	}
}

// Build the set of user-defined top-level function names for shadowing checks in the
// source-preserving compact rewriter.
func xarCsCollectTopfns(forms any) any {
	return xarCsCollectTopfnsLoop(forms, map[any]any{})
}

// Advance past a backslash-escaped string literal during raw-source compact rewriting.
func xarCsSkipStrEsc(s any, idx any, n any) any {
	if (idx >= n) {
		return n
	} else {
		cc := alAt(s, idx)
		if (cc == 34) {
			return alWrap((idx + 1))
		} else if ((cc == 92) && (alWrap((idx + 1)) < n)) {
			return xarCsSkipStrEsc(s, alWrap((idx + 2)), n)
		} else {
			return xarCsSkipStrEsc(s, alWrap((idx + 1)), n)
		}
	}
}

// Skip over a string literal verbatim so comments and text inside strings are never rewritten.
func xarCsSkipStr(s any, start any, n any) any {
	q := bytesFindByte(s, start, 34)
	if (q < 0) {
		return n
	} else {
		bs := xarFindBsBefore(s, start, q)
		if (bs < 0) {
			return alWrap((q + 1))
		} else {
			return xarCsSkipStrEsc(s, bs, n)
		}
	}
}

// Decode a |...| pipe-escaped symbol token using Alien's One Reader rules (\n, \t, \r, \x -> x)
func xarCsBarNameLoop(s any, i any, end any, acc any) any {
	if (i >= end) {
		return bytesConcat(reverse(acc))
	} else if ((alAt(s, i) == 92) && (alWrap((i + 1)) < end)) {
		e := alAt(s, alWrap((i + 1)))
		return xarCsBarNameLoop(s, alWrap((i + 2)), end, alCons(func() any {
			if (e == 110) {
				return "\n"
			} else if (e == 116) {
				return "\t"
			} else if (e == 114) {
				return "\r"
			} else {
				return alSub(s, alWrap((i + 1)), alWrap((i + 2)))
			}
		}(), acc))
	} else {
		return xarCsBarNameLoop(s, alWrap((i + 1)), end, alCons(alSub(s, i, alWrap((i + 1))), acc))
	}
}

func xarCsBarTokP(s any, i any, end any) any {
	return ((alWrap((end - i)) >= 2) && (alAt(s, i) == 124) && (alAt(s, alWrap((end - 1))) == 124))
}

func xarCsDecodeSym(s any, i any, end any) any {
	if alTruthy(xarCsBarTokP(s, i, end)) {
		return stringDowncase(xarCsBarNameLoop(s, alWrap((i + 1)), alWrap((end - 1)), nil))
	} else {
		return stringDowncase(alSub(s, i, end))
	}
}

// Return the lowercased identifier name if a raw token can introduce a lexical binding (rejecting
// numbers, `#`, `.`, `_`, `nil`, `t`).
func xarCsBindableSym(s any, i any, end any) any {
	len_2 := alWrap((end - i))
	if (len_2 <= 0) {
		return nil
	} else if alTruthy(xarCsBarTokP(s, i, end)) {
		low := stringDowncase(xarCsBarNameLoop(s, alWrap((i + 1)), alWrap((end - 1)), nil))
		if alEqual(low, "_") {
			return nil
		} else if alEqual(low, "nil") {
			return "|nil"
		} else {
			return low
		}
	} else {
		c0 := alAt(s, i)
		if ((c0 >= 48) && (c0 <= 57)) {
			return nil
		} else if (c0 == 35) {
			return nil
		} else if ((c0 == 45) &&
			(len_2 > 1) &&
			alTruthy(func() any {
				c1 := alAt(s, alWrap((i + 1)))
				return ((c1 >= 48) && (c1 <= 57))
			}())) {
			return nil
		} else if ((len_2 == 1) && ((c0 == 46) || (c0 == 95))) {
			return nil
		} else {
			low := stringDowncase(alSub(s, i, end))
			if alTruthy(xarStrEq2(low, "nil", "t")) {
				return nil
			} else {
				return low
			}
		}
	}
}

// Apply pending reader prefixes ('q, 'qq, 'uq) in source order to parent (fq, qq) -> (values nfq nqq)
func xarCsApplyPendingLoop(ops any, fq any, qq any) (any, any) {
	if (ops == nil) {
		return fq, qq
	} else {
		op := alHead(ops)
		if (fq > 0) {
			return 1, qq
		} else if alEq(op, alSym("q")) {
			return 1, qq
		} else if alEq(op, alSym("qq")) {
			return xarCsApplyPendingLoop(alTail(ops), 0, alWrap((qq + 1)))
		} else if alEq(op, alSym("uq")) {
			return xarCsApplyPendingLoop(alTail(ops), 0, func() any { if (qq > 0) { return alWrap((qq - 1)) }; return 0 }())
		} else {
			return xarCsApplyPendingLoop(alTail(ops), fq, qq)
		}
	}
}

func xarCsApplyPending(pending any, fq any, qq any) (any, any) {
	if (pending == nil) {
		return fq, qq
	} else {
		return xarCsApplyPendingLoop(reverse(pending), fq, qq)
	}
}

// Increment a parser-stack frame's element index and clear transient `ret-ty` state after consuming
// one form.
func xarCsBump(fr any) any {
	ctx := alAt(fr, 5)
	return []any{
		alAt(fr, 0),
		alWrap((alAt(fr, 1) + 1)),
		alAt(fr, 2),
		alAt(fr, 3),
		alAt(fr, 4),
		func() any { if alEq(ctx, alSym("ret-ty")) { return nil }; return ctx }(),
		alAt(fr, 6),
	}
}

// Pop a completed S-expression frame in the source rewriter and propagate bound variables (`params`,
// `bnds`, `pat`) into its parent.
func xarCsCloseFrame(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		fr := alHead(stk)
		rem := alTail(stk)
		if (rem == nil) {
			return nil
		} else {
			fk := alAt(fr, 0)
			fextra := alAt(fr, 4)
			par := alHead(rem)
			pk := alAt(par, 0)
			pidx := alWrap((alAt(par, 1) + 1))
			pq := alAt(par, 2)
			pbound := alAt(par, 3)
			pextra := alAt(par, 4)
			pctx := func() any { if alEq(alAt(par, 5), alSym("ret-ty")) { return nil }; return alAt(par, 5) }()
			pqq := alAt(par, 6)
			npar := func() any {
				if alEq(fk, alSym("params")) {
					if alEq(pk, alSym("bind")) {
						return []any{pk, pidx, pq, pbound, fextra, pctx, pqq}
					} else {
						return []any{pk, pidx, pq, fextra, pextra, pctx, pqq}
					}
				} else if alEq(fk, alSym("param-pair")) {
					if (alEq(pk, alSym("params")) || alEq(pk, alSym("bnd"))) {
						return []any{pk, pidx, pq, pbound, fextra, pctx, pqq}
					} else {
						return []any{pk, pidx, pq, pbound, pextra, pctx, pqq}
					}
				} else if alEq(fk, alSym("bnd")) {
					if alEq(pk, alSym("bnds")) {
						return []any{pk, pidx, pq, pbound, fextra, pctx, pqq}
					} else if alEq(pk, alSym("bnds-star")) {
						return []any{pk, pidx, pq, fextra, fextra, pctx, pqq}
					} else {
						return []any{pk, pidx, pq, pbound, pextra, pctx, pqq}
					}
				} else if (alEq(fk, alSym("bnds")) || alEq(fk, alSym("bnds-star"))) {
					if (alEq(pk, alSym("let")) || alEq(pk, alSym("par-let")) || alEq(pk, alSym("let*"))) {
						return []any{pk, pidx, pq, fextra, pextra, pctx, pqq}
					} else {
						return []any{pk, pidx, pq, pbound, pextra, pctx, pqq}
					}
				} else if alEq(fk, alSym("pat")) {
					if alEq(pk, alSym("match-cl")) {
						return []any{pk, pidx, pq, fextra, pextra, pctx, pqq}
					} else if alEq(pk, alSym("pat")) {
						return []any{pk, pidx, pq, pbound, fextra, pctx, pqq}
					} else {
						return []any{pk, pidx, pq, pbound, pextra, pctx, pqq}
					}
				} else {
					return []any{pk, pidx, pq, pbound, pextra, pctx, pqq}
				}
			}()
			return alCons(npar, alTail(rem))
		}
	}
}

// Push a context-typed frame (`expr`, `params`, `bnds`, `pat`, `raw`, etc.) on `(` to track lexical
// scope and quote nesting.
func xarCsPushOpen(stk any, pending any) any {
	if (stk == nil) {
		nfq, nqq := xarCsApplyPending(pending, 0, 0)
		return alCons([]any{
			func() any { if (nfq > 0) { return alSym("raw") }; return alSym("expr") }(),
			0,
			nfq,
			map[any]any{},
			nil,
			nil,
			nqq,
		}, nil)
	} else {
		fr := alHead(stk)
		fk := alAt(fr, 0)
		fidx := alAt(fr, 1)
		fq := alAt(fr, 2)
		fbound := alAt(fr, 3)
		fextra := alAt(fr, 4)
		fctx := alAt(fr, 5)
		fqq := alAt(fr, 6)
		nfq, nqq := xarCsApplyPending(pending, fq, fqq)
		child := func() any {
			if ((!(pending == nil)) && (nfq > 0)) {
				return []any{alSym("raw"), 0, 1, fbound, nil, nil, 0}
			} else if ((pending == nil) && alEq(fk, alSym("params"))) {
				return []any{alSym("param-pair"), 0, 1, fbound, fextra, nil, 0}
			} else if ((pending == nil) && (alEq(fk, alSym("bnds")) || alEq(fk, alSym("bnds-star")))) {
				return []any{alSym("bnd"), 0, 0, fbound, fextra, nil, 0}
			} else if ((pending == nil) && alEq(fk, alSym("bnd")) && (fidx == 0)) {
				return []any{alSym("param-pair"), 0, 1, fbound, fextra, nil, 0}
			} else if ((pending == nil) && alEq(fk, alSym("pat")) && (!(alEq(fctx, alSym("no-bind")))) && (fidx >= 1)) {
				return []any{alSym("pat"), 0, 1, fbound, fextra, nil, 0}
			} else if (nfq > 0) {
				return []any{alSym("raw"), 0, 1, fbound, nil, nil, 0}
			} else if (nqq > 0) {
				return []any{alSym("expr"), 0, 0, fbound, nil, nil, nqq}
			} else if (alEq(fk, alSym("defun")) && (fidx == 1)) {
				return []any{alSym("raw"), 0, 1, fbound, nil, nil, 0}
			} else if ((alEq(fk, alSym("defun")) && (fidx == 2)) ||
				(alEq(fk, alSym("lambda")) && (fidx == 1)) ||
				(alEq(fk, alSym("bind")) && (fidx == 1))) {
				return []any{alSym("params"), 0, 1, fbound, fbound, nil, 0}
			} else if ((alEq(fk, alSym("defun")) || alEq(fk, alSym("lambda"))) && alEq(fctx, alSym("ret-ty"))) {
				return []any{alSym("raw"), 0, 1, fbound, nil, nil, 0}
			} else if ((alEq(fk, alSym("let")) || alEq(fk, alSym("par-let"))) && (fidx == 1)) {
				return []any{alSym("bnds"), 0, 1, fbound, fbound, nil, 0}
			} else if (alEq(fk, alSym("let*")) && (fidx == 1)) {
				return []any{alSym("bnds-star"), 0, 1, fbound, fbound, nil, 0}
			} else if (alEq(fk, alSym("case")) && (fidx >= 2)) {
				return []any{alSym("case-cl"), 0, 0, fbound, nil, nil, 0}
			} else if (alEq(fk, alSym("case-cl")) && (fidx == 0)) {
				return []any{alSym("raw"), 0, 1, fbound, nil, nil, 0}
			} else if (alEq(fk, alSym("match")) && (fidx >= 2)) {
				return []any{alSym("match-cl"), 0, 0, fbound, nil, nil, 0}
			} else if (alEq(fk, alSym("recv-match")) && (fidx >= 1)) {
				return []any{alSym("match-cl"), 0, 0, fbound, nil, nil, 0}
			} else if (alEq(fk, alSym("match-cl")) && (fidx == 0)) {
				return []any{alSym("pat"), 0, 1, fbound, fbound, nil, 0}
			} else {
				ebound := func() any { if (alEq(fk, alSym("bind")) && (fidx >= 3)) { return fextra }; return fbound }()
				return []any{alSym("expr"), 0, 0, ebound, nil, nil, 0}
			}
		}()
		return alCons(child, stk)
	}
}

// Flush the unmodified raw-source slice up to the current token and append its canonical replacement.
func xarCsEmit(src any, spanStart any, i any, rep any, out any) any {
	out1 := func() any { if (spanStart < i) { return alCons(alSub(src, spanStart, i), out) }; return out }()
	return alCons(rep, out1)
}

// Process one raw atom token: update binding frames, track `->` return types, and rewrite unshadowed
// aliases (`defun`, `mv-let`, `string-append`, etc.).
func xarCsHandleAtom(src any, i any, end any, n any, topfns any, stk any, pending any, spanStart any, out any) (any, any, any) {
	if (stk == nil) {
		return nil, spanStart, out
	} else {
		fr := alHead(stk)
		rem := alTail(stk)
		fk := alAt(fr, 0)
		fidx := alAt(fr, 1)
		fq := alAt(fr, 2)
		fbound := alAt(fr, 3)
		fextra := alAt(fr, 4)
		fctx := alAt(fr, 5)
		fqq := alAt(fr, 6)
		afq, aqq := xarCsApplyPending(pending, fq, fqq)
		if (!(pending == nil)) {
			return alCons(xarCsBump(fr), rem), spanStart, out
		} else if (afq > 0) {
			if (alEq(fk, alSym("params")) || (alEq(fk, alSym("param-pair")) && (fidx == 0))) {
				nm := xarCsBindableSym(src, i, end)
				if (nm == nil) {
					return alCons(xarCsBump(fr), rem), spanStart, out
				} else {
					return alCons([]any{fk, alWrap((fidx + 1)), fq, fbound, alPut(fextra, nm, true), fctx, fqq}, rem), spanStart, out
				}
			} else if (alEq(fk, alSym("bnds")) || alEq(fk, alSym("bnds-star"))) {
				nm := xarCsBindableSym(src, i, end)
				if (nm == nil) {
					return alCons(xarCsBump(fr), rem), spanStart, out
				} else {
					nextra := alPut(fextra, nm, true)
					nbound := func() any { if alEq(fk, alSym("bnds-star")) { return nextra }; return fbound }()
					return alCons([]any{fk, alWrap((fidx + 1)), fq, nbound, nextra, fctx, fqq}, rem), spanStart, out
				}
			} else if alEq(fk, alSym("pat")) {
				if (fidx == 0) {
					hn := xarCsDecodeSym(src, i, end)
					nctx := func() any { if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit") || alEqual(hn, ":after")) { return alSym("no-bind") }; return fctx }()
					return alCons([]any{fk, 1, fq, fbound, fextra, nctx, fqq}, rem), spanStart, out
				} else if (!(alEq(fctx, alSym("no-bind")))) {
					nm := xarCsBindableSym(src, i, end)
					if (nm == nil) {
						return alCons(xarCsBump(fr), rem), spanStart, out
					} else {
						return alCons([]any{fk, alWrap((fidx + 1)), fq, fbound, alPut(fextra, nm, true), fctx, fqq}, rem), spanStart, out
					}
				} else {
					return alCons(xarCsBump(fr), rem), spanStart, out
				}
			} else {
				return alCons(xarCsBump(fr), rem), spanStart, out
			}
		} else if (aqq > 0) {
			if (alEq(fk, alSym("expr")) && (fidx == 0)) {
				hn := xarCsDecodeSym(src, i, end)
				if alEqual(hn, "quasiquote") {
					return alCons([]any{alSym("qq"), 1, 0, fbound, fextra, nil, alWrap((fqq + 1))}, rem), spanStart, out
				} else if (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) {
					return alCons([]any{alSym("uq"), 1, 0, fbound, fextra, nil, alWrap((fqq - 1))}, rem), spanStart, out
				} else {
					return alCons(xarCsBump(fr), rem), spanStart, out
				}
			} else {
				return alCons(xarCsBump(fr), rem), spanStart, out
			}
		} else if (alEq(fk, alSym("bnd")) && (fidx == 0)) {
			nm := xarCsBindableSym(src, i, end)
			if (nm == nil) {
				return alCons(xarCsBump(fr), rem), spanStart, out
			} else {
				return alCons([]any{fk, 1, 0, fbound, alPut(fextra, nm, true), fctx, 0}, rem), spanStart, out
			}
		} else if (alEq(fk, alSym("match-cl")) && (fidx == 0)) {
			nm := xarCsBindableSym(src, i, end)
			if (nm == nil) {
				return alCons(xarCsBump(fr), rem), spanStart, out
			} else {
				return alCons([]any{fk, 1, 0, alPut(fbound, nm, true), fextra, fctx, 0}, rem), spanStart, out
			}
		} else if (alEq(fk, alSym("case-cl")) && (fidx == 0)) {
			return alCons(xarCsBump(fr), rem), spanStart, out
		} else if ((alEq(fk, alSym("defun")) || alEq(fk, alSym("lambda"))) && alEq(fctx, alSym("ret-ty"))) {
			return alCons([]any{fk, alWrap((fidx + 1)), 0, fbound, fextra, nil, 0}, rem), spanStart, out
		} else if ((alEq(fk, alSym("defun")) || alEq(fk, alSym("lambda"))) &&
			(fidx == func() any { if alEq(fk, alSym("defun")) { return 3 }; return 2 }())) {
			if ((alWrap((end - i)) == 2) && (alAt(src, i) == 45) && (alAt(src, alWrap((i + 1))) == 62)) {
				return alCons([]any{fk, alWrap((fidx + 1)), 0, fbound, fextra, alSym("ret-ty"), 0}, rem), spanStart, out
			} else {
				return alCons(xarCsBump(fr), rem), spanStart, out
			}
		} else if (alEq(fk, alSym("expr")) && (fidx == 0)) {
			hn := xarCsDecodeSym(src, i, end)
			isBar := xarCsBarTokP(src, i, end)
			if (alEqual(hn, "quote") || alEqual(hn, "export") || alEqual(hn, "import")) {
				return alCons([]any{fk, 1, 1, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "quasiquote") {
				return alCons([]any{alSym("qq"), 1, 0, fbound, fextra, nil, 1}, rem), spanStart, out
			} else if alTruthy(xarStrEq2(hn, "defun", "def")) {
				nfr := []any{alSym("defun"), 1, 0, fbound, fextra, nil, 0}
				if ((!alTruthy(isBar)) && alEqual(hn, "defun")) {
					return alCons(nfr, rem), end, xarCsEmit(src, spanStart, i, "def", out)
				} else {
					return alCons(nfr, rem), spanStart, out
				}
			} else if alTruthy(xarStrEq2(hn, "defun-local", "def-")) {
				nfr := []any{alSym("defun"), 1, 0, fbound, fextra, nil, 0}
				if ((!alTruthy(isBar)) && alEqual(hn, "defun-local")) {
					return alCons(nfr, rem), end, xarCsEmit(src, spanStart, i, "def-", out)
				} else {
					return alCons(nfr, rem), spanStart, out
				}
			} else if alEqual(hn, "defmacro") {
				return alCons([]any{alSym("defun"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "lambda") {
				return alCons([]any{alSym("lambda"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "let") {
				return alCons([]any{alSym("let"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "par-let") {
				return alCons([]any{alSym("par-let"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "let*") {
				return alCons([]any{alSym("let*"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alTruthy(xarStrEq2(hn, "mv-let", "bind")) {
				nfr := []any{alSym("bind"), 1, 0, fbound, fbound, nil, 0}
				if ((!alTruthy(isBar)) && alEqual(hn, "mv-let")) {
					return alCons(nfr, rem), end, xarCsEmit(src, spanStart, i, "bind", out)
				} else {
					return alCons(nfr, rem), spanStart, out
				}
			} else if alEqual(hn, "case") {
				return alCons([]any{alSym("case"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "match") {
				return alCons([]any{alSym("match"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "recv-match") {
				return alCons([]any{alSym("recv-match"), 1, 0, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alTruthy(xarStrEq2(hn, "defstruct", "struct")) {
				nfr := []any{alSym("struct"), 1, 1, fbound, fextra, nil, 0}
				if ((!alTruthy(isBar)) && alEqual(hn, "defstruct")) {
					return alCons(nfr, rem), end, xarCsEmit(src, spanStart, i, "struct", out)
				} else {
					return alCons(nfr, rem), spanStart, out
				}
			} else if alEqual(hn, "data") {
				return alCons([]any{alSym("struct"), 1, 1, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "type") {
				return alCons([]any{alSym("struct"), 1, 1, fbound, fextra, nil, 0}, rem), spanStart, out
			} else if alEqual(hn, "make-map") {
				nfr := []any{alSym("expr"), 1, 0, fbound, fextra, nil, 0}
				if ((!alTruthy(isBar)) &&
					(!(alHas(fbound, "make-map"))) &&
					(!(alHas(topfns, "make-map"))) &&
					(!(alHas(fbound, "map"))) &&
					(!(alHas(topfns, "map"))) &&
					alTruthy(func() any {
						nxt := xarSkipWs(src, end, n)
						return ((nxt < n) && (alAt(src, nxt) == 41))
					}())) {
					return alCons(nfr, rem), end, xarCsEmit(src, spanStart, i, "map", out)
				} else {
					return alCons(nfr, rem), spanStart, out
				}
			} else {
				nfr := []any{alSym("expr"), 1, 0, fbound, fextra, nil, 0}
				rep := func() any { if alTruthy(isBar) { return nil }; return xarCsRenameBuiltin(hn) }()
				if ((!(rep == nil)) &&
					(!(alHas(fbound, hn))) &&
					(!(alHas(topfns, hn))) &&
					(!(alHas(fbound, rep))) &&
					(!(alHas(topfns, rep)))) {
					return alCons(nfr, rem), end, xarCsEmit(src, spanStart, i, rep, out)
				} else {
					return alCons(nfr, rem), spanStart, out
				}
			}
		} else {
			return alCons(xarCsBump(fr), rem), spanStart, out
		}
	}
}

// Single-pass streaming source rewriter preserving comments, whitespace, and indentation while
// canonicalizing exact aliases.
func xarCsLoop(src any, idx any, n any, topfns any, stk any, pending any, spanStart any, out any) any {
	i := xarSkipWs(src, idx, n)
	if (i >= n) {
		finalOut := func() any { if (spanStart < n) { return alCons(alSub(src, spanStart, n), out) }; return out }()
		return bytesConcat(reverse(finalOut))
	} else {
		cc := alAt(src, i)
		if (cc == 39) {
			return xarCsLoop(src, alWrap((i + 1)), n, topfns, stk, alCons(alSym("q"), pending), spanStart, out)
		} else if (cc == 96) {
			return xarCsLoop(src, alWrap((i + 1)), n, topfns, stk, alCons(alSym("qq"), pending), spanStart, out)
		} else if (cc == 44) {
			nxt := func() any { if ((alWrap((i + 1)) < n) && (alAt(src, alWrap((i + 1))) == 64)) { return alWrap((i + 2)) }; return alWrap((i + 1)) }()
			return xarCsLoop(src, nxt, n, topfns, stk, alCons(alSym("uq"), pending), spanStart, out)
		} else if (cc == 40) {
			return xarCsLoop(src, alWrap((i + 1)), n, topfns, xarCsPushOpen(stk, pending), nil, spanStart, out)
		} else if ((cc == 35) && (alWrap((i + 1)) < n) && (alAt(src, alWrap((i + 1))) == 40)) {
			b := func() any { if (stk == nil) { return map[any]any{} }; return alAt(alHead(stk), 3) }()
			return xarCsLoop(src, alWrap((i + 2)), n, topfns, alCons([]any{alSym("raw"), 0, 1, b, nil, nil, 0}, stk), nil, spanStart, out)
		} else if (cc == 41) {
			return xarCsLoop(src, alWrap((i + 1)), n, topfns, xarCsCloseFrame(stk), nil, spanStart, out)
		} else if (cc == 34) {
			nidx := xarCsSkipStr(src, alWrap((i + 1)), n)
			nstk := func() any { if (stk == nil) { return nil }; return alCons(xarCsBump(alHead(stk)), alTail(stk)) }()
			return xarCsLoop(src, nidx, n, topfns, nstk, nil, spanStart, out)
		} else {
			end := xarAtomEnd(src, i, n, alWrap((i + 1)))
			nstk, nspan, nout := xarCsHandleAtom(src, i, end, n, topfns, stk, pending, spanStart, out)
			return xarCsLoop(src, end, n, topfns, nstk, nil, nspan, nout)
		}
	}
}

// Entry point rewriting raw Alien source text in place with lexical-scope-aware compact alias
// canonicalization.
func xarCompactSrcRewrite(src any, forms any) any {
	n := alLen(src)
	return xarCsLoop(src, xarSkipShebang(src, n), n, xarCsCollectTopfns(forms), nil, nil, 0, nil)
}

// Render compact Alien by preserving original layout/comments via `xar-compact-src-rewrite` inside a
// temporary arena.
func xarRenderCompactSrc(src any, forms any, _opts any) (any, any, any, any, any) {
	r := func() any {
		// with-arena
		stats := xarPrescan(forms)
		out := xarCompactSrcRewrite(src, forms)
		return []any{out, alAt(stats, 0), alAt(stats, 1), alAt(stats, 2), xarCountLines(out)}
	}()
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4)
}

// Collects every declared ADT variant name (lowercased), descending into module bodies.
func xarMnormVariants(forms any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alTruthy(xarProperListP(alHead(forms)))) {
		f := alHead(forms)
		hn := stringDowncase(alStr(alHead(f)))
		return xarMnormVariants(alTail(forms), func() any {
			if (alEqual(hn, "data") && pairp(alTail(f))) {
				return xarMnormVariantNames(alTail(alTail(f)), acc)
			} else if (alEqual(hn, "module") && pairp(alTail(f))) {
				return xarMnormVariants(alTail(alTail(f)), acc)
			} else {
				return acc
			}
		}())
	} else {
		return xarMnormVariants(alTail(forms), acc)
	}
}

// Adds the names of a `data` form's variant specs (bare symbols or `(Name fields...)`).
func xarMnormVariantNames(vs any, acc any) any {
	if (!pairp(vs)) {
		return acc
	} else if (symbolp(alHead(vs)) && (!(alHead(vs) == nil))) {
		return xarMnormVariantNames(alTail(vs), alPut(acc, stringDowncase(alStr(alHead(vs))), true))
	} else if (pairp(alHead(vs)) && symbolp(alHead(alHead(vs))) && (!(alHead(alHead(vs)) == nil))) {
		return xarMnormVariantNames(alTail(vs), alPut(acc, stringDowncase(alStr(alHead(alHead(vs)))), true))
	} else {
		return xarMnormVariantNames(alTail(vs), acc)
	}
}

// Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative).
func xarMnormAltVars(pat any, vars any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		nm := stringDowncase(alStr(pat))
		if (alEqual(nm, "_") ||
			alEqual(nm, "nil") ||
			alEqual(nm, "t") ||
			alHas(vars, nm) ||
			(stringFind(nm, "/", 0) >= 0)) {
			return acc
		} else {
			return alPut(acc, nm, true)
		}
	} else if (pairp(pat) && alTruthy(xarProperListP(pat)) && symbolp(alHead(pat))) {
		if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
			return acc
		} else if alEq(alHead(pat), alSym("or")) {
			if pairp(alTail(pat)) {
				return xarMnormAltVars(alHead(alTail(pat)), vars, acc)
			} else {
				return acc
			}
		} else {
			return xarMnormAltVarsList(alTail(pat), vars, acc)
		}
	} else {
		return acc
	}
}

// Folds `xar-mnorm-alt-vars` over the sub-patterns of a compound pattern.
func xarMnormAltVarsList(pats any, vars any, acc any) any {
	if pairp(pats) {
		return xarMnormAltVarsList(alTail(pats), vars, xarMnormAltVars(alHead(pats), vars, acc))
	} else {
		return acc
	}
}

// Raises the compiler's error for an empty `or` or for `or` alternatives binding different variables, at any depth.
func xarMnormCheckPat(pat any, vars any) any {
	if (!(pairp(pat) && alTruthy(xarProperListP(pat)) && symbolp(alHead(pat)))) {
		return true
	} else if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return true
	} else if alEq(alHead(pat), alSym("or")) {
		if (alTail(pat) == nil) {
			panic("Match error: invalid or-pattern")
		} else {
			ref := xarMnormAltVars(alHead(alTail(pat)), vars, map[any]any{})
			xarMnormCheckAlts(alTail(alTail(pat)), vars, ref)
			return xarMnormCheckPats(alTail(pat), vars)
		}
	} else {
		return xarMnormCheckPats(alTail(pat), vars)
	}
}

// Checks every sub-pattern of a compound pattern.
func xarMnormCheckPats(pats any, vars any) any {
	if pairp(pats) {
		xarMnormCheckPat(alHead(pats), vars)
		return xarMnormCheckPats(alTail(pats), vars)
	} else {
		return true
	}
}

// Compares each remaining `or` alternative's bound-variable set with the first alternative's.
func xarMnormCheckAlts(alts any, vars any, ref any) any {
	if (alts == nil) {
		return true
	} else {
		vs := xarMnormAltVars(alHead(alts), vars, map[any]any{})
		if ((alLen(vs) == alLen(ref)) && alTruthy(xarMapSameKeysLoop(mapKeys(vs), ref))) {
			return xarMnormCheckAlts(alTail(alts), vars, ref)
		} else {
			panic("Match error: or-pattern alternatives must bind identical variables")
		}
	}
}

// Returns the ADT constructor an alternative requires (a declared variant name), or nil.
func xarMnormCtor(pat any, vars any) any {
	if (symbolp(pat) && (!(pat == nil)) && alHas(vars, stringDowncase(alStr(pat)))) {
		return stringDowncase(alStr(pat))
	} else if (pairp(pat) &&
		symbolp(alHead(pat)) &&
		(!(alHead(pat) == nil)) &&
		alHas(vars, stringDowncase(alStr(alHead(pat))))) {
		return stringDowncase(alStr(alHead(pat)))
	} else {
		return nil
	}
}

// Proves two patterns can never match the same value (different constructors, literals or vector arities at some
// common position); nil means they may overlap.
func xarMnormDisjointP(p1 any, p2 any, vars any) any {
	c1 := xarMnormCtor(p1, vars)
	c2 := xarMnormCtor(p2, vars)
	if ((!(c1 == nil)) && (!(c2 == nil))) {
		if alEqual(c1, c2) {
			return alAnd(
				pairp(p1),
				func() any {
					return alAnd(pairp(p2), func() any { return xarMnormDisjointListP(alTail(p1), alTail(p2), vars) })
				},
			)
		} else {
			return true
		}
	} else if (numberp(p1) && numberp(p2)) {
		return (!(alEqual(p1, p2)))
	} else if (stringp(p1) && stringp(p2)) {
		return (!(alEqual(p1, p2)))
	} else if (((p1 == nil) && alEq(p2, true)) || (alEq(p1, true) && (p2 == nil))) {
		return true
	} else if (pairp(p1) &&
		pairp(p2) &&
		alEq(alHead(p1), alSym("cons")) &&
		alEq(alHead(p2), alSym("cons")) &&
		(xarProperListLen(p1) == 3) &&
		(xarProperListLen(p2) == 3)) {
		return xarMnormDisjointListP(alTail(p1), alTail(p2), vars)
	} else if (pairp(p1) &&
		pairp(p2) &&
		alEq(alHead(p1), alSym("vec")) &&
		alEq(alHead(p2), alSym("vec")) &&
		alTruthy(xarProperListP(p1)) &&
		alTruthy(xarProperListP(p2))) {
		if (xarProperListLen(p1) == xarProperListLen(p2)) {
			return xarMnormDisjointListP(alTail(p1), alTail(p2), vars)
		} else {
			return true
		}
	} else if (pairp(p1) &&
		pairp(p2) &&
		alEq(alHead(p1), alSym("list")) &&
		alEq(alHead(p2), alSym("list")) &&
		alTruthy(xarProperListP(p1)) &&
		alTruthy(xarProperListP(p2))) {
		if (xarProperListLen(p1) == xarProperListLen(p2)) {
			return xarMnormDisjointListP(alTail(p1), alTail(p2), vars)
		} else {
			return true
		}
	} else if ((alTruthy(xarMnormSeqKindP(p1, alSym("list"))) && alTruthy(xarMnormSeqKindP(p2, alSym("vec")))) ||
		(alTruthy(xarMnormSeqKindP(p1, alSym("vec"))) && alTruthy(xarMnormSeqKindP(p2, alSym("list"))))) {
		return true
	} else {
		return nil
	}
}

// Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap.
func xarMnormSeqKindP(p any, kind any) any {
	return alAnd(
		pairp(p),
		func() any {
			return alAnd(
				symbolp(alHead(p)),
				func() any {
					return func() any { if alEq(kind, alSym("vec")) { return alEq(alHead(p), alSym("vec")) }; return (alEq(alHead(p), alSym("cons")) || alEq(alHead(p), alSym("list"))) }()
				},
			)
		},
	)
}

// Tests whether some pair of corresponding sub-patterns is disjoint.
func xarMnormDisjointListP(ps1 any, ps2 any, vars any) any {
	if ((!pairp(ps1)) || (!pairp(ps2))) {
		return nil
	} else if alTruthy(xarMnormDisjointP(alHead(ps1), alHead(ps2), vars)) {
		return true
	} else {
		return xarMnormDisjointListP(alTail(ps1), alTail(ps2), vars)
	}
}

// Tests whether the alternatives of an `or` pattern are pairwise disjoint.
func xarMnormAltsDisjointP(alts any, vars any) any {
	if (alts == nil) {
		return true
	} else if alTruthy(xarMnormDisjointAllP(alHead(alts), alTail(alts), vars)) {
		return xarMnormAltsDisjointP(alTail(alts), vars)
	} else {
		return nil
	}
}

// Tests whether an alternative is disjoint from every alternative in a list.
func xarMnormDisjointAllP(p any, ps any, vars any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(xarMnormDisjointP(p, alHead(ps), vars)) {
		return xarMnormDisjointAllP(p, alTail(ps), vars)
	} else {
		return nil
	}
}

// Finds a variable-binding `or` the target cannot render faithfully: any in Go (its if-chain drops `or` bindings), a
// guarded overlapping one in Rust/Erlang (they re-run the guard per alternative, Alien runs it on the first match).
func xarMnormBadOrP(pat any, vars any, lang any, hasg any) any {
	if (!(pairp(pat) && alTruthy(xarProperListP(pat)) && symbolp(alHead(pat)))) {
		return nil
	} else if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return nil
	} else if (alEq(alHead(pat), alSym("or")) &&
		(alLen(xarMnormAltVars(pat, vars, map[any]any{})) > 0) &&
		(alEqual(lang, "go") ||
			(alTruthy(hasg) &&
				(alEqual(lang, "rust") || alEqual(lang, "erl")) &&
				(!(alTruthy(xarMnormAltsDisjointP(alTail(pat), vars))))))) {
		return true
	} else {
		return xarMnormBadOrListP(alTail(pat), vars, lang, hasg)
	}
}

// Tests whether any sub-pattern contains an unsupported binding `or`.
func xarMnormBadOrListP(pats any, vars any, lang any, hasg any) any {
	if (!pairp(pats)) {
		return nil
	} else if alTruthy(xarMnormBadOrP(alHead(pats), vars, lang, hasg)) {
		return true
	} else {
		return xarMnormBadOrListP(alTail(pats), vars, lang, hasg)
	}
}

// Normalizes and validates the clause patterns of a `match`/`recv-match` clause list (`:after` arms kept).
func xarMnormClauses(cls any, vars any, lang any, racc any) any {
	if (cls == nil) {
		return reverse(racc)
	} else if (!pairp(cls)) {
		return xarRevAppend(racc, cls)
	} else if (!pairp(alHead(cls))) {
		return xarMnormClauses(alTail(cls), vars, lang, alCons(alHead(cls), racc))
	} else {
		cl := alHead(cls)
		pat := alHead(cl)
		hasg := (pairp(alTail(cl)) &&
			symbolp(alHead(alTail(cl))) &&
			(!(alHead(alTail(cl)) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(alTail(cl)))), ":when"))
		if (pairp(pat) && symbolp(alHead(pat)) && alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
			return xarMnormClauses(alTail(cls), vars, lang, alCons(cl, racc))
		} else if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
			return xarMnormClauses(alTail(cls), vars, lang, alCons(alCons(alSym("_"), alTail(cl)), racc))
		} else {
			xarMnormCheckPat(pat, vars)
			if alTruthy(xarMnormBadOrP(pat, vars, lang, hasg)) {
				panic(func() any { if alEqual(lang, "go") { return "Match error: go rendering does not support variable-binding or-patterns" }; return alCat("Match error: ", lang, " rendering does not support a guarded variable-binding or-pattern", " with overlapping alternatives") }())
			}
			return xarMnormClauses(alTail(cls), vars, lang, alCons(cl, racc))
		}
	}
}

// Normalizes the clause patterns of one `match`/`recv-match` form.
func xarMnormMatchForm(e any, vars any, lang any) any {
	if alEq(alHead(e), alSym("recv-match")) {
		return alCons(alHead(e), xarMnormClauses(alTail(e), vars, lang, nil))
	} else if pairp(alTail(e)) {
		return alCons(alHead(e), alCons(alHead(alTail(e)), xarMnormClauses(alTail(alTail(e)), vars, lang, nil)))
	} else {
		return e
	}
}

// Explicit-stack rewriter applying `xar-mnorm-match-form` to every `match`/`recv-match`; quoted data untouched.
func xarMnormEval(e any, vars any, lang any, kstk any) any {
	if ((!pairp(e)) ||
		(!alTruthy(xarProperListP(e))) ||
		alEq(alHead(e), alSym("quote")) ||
		alEq(alHead(e), alSym("__xa_vec_lit")) ||
		alEq(alHead(e), alSym("quasiquote"))) {
		return xarMnormCont(e, vars, lang, kstk)
	} else {
		e2 := func() any { if (alEq(alHead(e), alSym("match")) || alEq(alHead(e), alSym("recv-match"))) { return xarMnormMatchForm(e, vars, lang) }; return e }()
		return xarMnormEval(alHead(e2), vars, lang, alCons([]any{nil, alTail(e2)}, kstk))
	}
}

// Continuation step of `xar-mnorm-eval` rebuilding normalized lists bottom-up.
func xarMnormCont(val any, vars any, lang any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		done := alCons(val, alAt(fr, 0))
		todo := alAt(fr, 1)
		if (todo == nil) {
			return xarMnormCont(reverse(done), vars, lang, alTail(kstk))
		} else {
			return xarMnormEval(alHead(todo), vars, lang, alCons([]any{done, alTail(todo)}, alTail(kstk)))
		}
	}
}

// Normalizes every match clause pattern of a program before rendering it in `lang`.
func xarMnormForms(forms any, lang any) any {
	return xarMnormEval(forms, xarMnormVariants(forms, map[any]any{}), lang, nil)
}

// Full rendering pipeline: pre-scan, injective mangling, PascalCase collision fix, banner, body,
// minimal `al_*` prelude, and UTF-8 byte escaping.
func xarRenderProgramWithCases(forms0 any, lang any, annotate any, cases any, docmap any) any {
	forms := func() any { if alEqual(lang, "compact") { return forms0 }; return xarMnormForms(forms0, lang) }()
	return xarRenderProgramDispatch(forms, lang, annotate, cases, docmap)
}

// Dispatches a (normalized) program to the compact, Go, Erlang or shared py/js/ts/rust renderer.
func xarRenderProgramDispatch(forms any, lang any, annotate any, cases any, docmap any) any {
	if alEqual(lang, "compact") {
		return xarRenderCompact(forms, "", func() any { if alTruthy(annotate) { return alPut(map[any]any{}, "annotate", true) }; return map[any]any{} }())
	} else if alEqual(lang, "go") {
		return xarRenderGoProgramFull(forms, annotate, cases, docmap)
	} else if alEqual(lang, "erl") {
		return xarRenderErlProgramDocs(forms, annotate, cases, docmap)
	} else {
		r := func() any {
			// with-arena
			stats := xarPrescanWithCases(forms, cases)
			stbl := xarFixPascalCollisions(alPut(alAt(stats, 7), alCat("__kw_", lang), xarBuildMangle(forms, lang)))
			banner0 := xarRenderBanner(stats, lang)
			body := xarRenderTopLoopEnv(forms, stbl, lang, annotate, xarEnvSeedTopDefs(forms, xarEnvEmptyS(lang, stbl), lang), docmap, "t:", 0, nil)
			banner := func() any {
				if (alEqual(lang, "py") &&
					(!(alTruthy(xarStrContainsP(banner0, "from __future__ import annotations")))) &&
					(alHas(stbl, "__has_type_alias") || alTruthy(xarStrContainsP(body, "Callable[")))) {
					return alCat(banner0, "from __future__ import annotations\n")
				} else {
					return banner0
				}
			}()
			prelude := xarRenderPrelude(body, lang)
			out := xarFixBytes(func() any { if (alLen(body) == 0) { return banner }; return alCat(banner, prelude, "\n", body) }(), lang)
			return []any{out, alAt(stats, 0), alAt(stats, 1), alAt(stats, 2), xarCountLines(out)}
		}()
		return alValues(alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4))
	}
}

// Render a parsed program while scanning raw source text first to preserve original type/variant
// casing and positional docblocks across all rendered target languages.
func xarRenderProgramSrc(src any, forms any, lang any, annotate any) any {
	docmap := func() any { if alEqual(lang, "compact") { return map[any]any{} }; return xarScanDocblocks(src) }()
	return xarRenderProgramWithCases(forms, lang, annotate, xarScanDeclCases(src), docmap)
}

// Render a parsed program without raw source casing metadata.
func xarRenderProgram(forms any, lang any, annotate any) any {
	return xarRenderProgramWithCases(forms, lang, annotate, map[any]any{}, map[any]any{})
}

// Build tab indentation strings in 4-tab chunks for Go nesting depths beyond the fast-path cache.
func xarGoTabsLoop(n any, acc any) any {
	if (n <= 0) {
		return bytesConcat(acc)
	} else if (n >= 4) {
		return xarGoTabsLoop(alWrap((n - 4)), alCons("\t\t\t\t", acc))
	} else {
		return xarGoTabsLoop(alWrap((n - 1)), alCons("\t", acc))
	}
}

// Return gofmt-style tab indentation for a Go nesting level, fast-pathing depths 0..6.
func xarGoIndent(lvl any) any {
	__xar_case_k := lvl
	switch __xar_case_k {
	case 0:
		return ""
	case 1:
		return "\t"
	case 2:
		return "\t\t"
	case 3:
		return "\t\t\t"
	case 4:
		return "\t\t\t\t"
	case 5:
		return "\t\t\t\t\t"
	case 6:
		return "\t\t\t\t\t\t"
	default:
		return xarGoTabsLoop(lvl, nil)
	}
}

// Format a byte as a two-digit Go `\xNN` escape for ASCII control bytes or invalid UTF-8 sequences.
func xarGoHexByte(cc any) any {
	return alCat("\\x", xarHexNibble(((cc >> 4) & 15)), xarHexNibble((cc & 15)))
}

// Map ASCII control characters, quotes, and backslashes to canonical Go double-quoted string escapes.
func xarGoEscAscii(cc any) any {
	__xar_case_k := cc
	switch __xar_case_k {
	case 10:
		return "\\n"
	case 13:
		return "\\r"
	case 9:
		return "\\t"
	case 34:
		return "\\\""
	case 92:
		return "\\\\"
	default:
		return xarGoHexByte(cc)
	}
}

// Go double-quoted string literal: valid UTF-8 passes verbatim, ASCII ctrl/quote/backslash
// and any non-UTF-8 raw byte are escaped as \n/\r/\t/\"/\\/\xNN (100% lossless in Go).
func xarGoEscapeStrLoop(s any, i any, n any, seg any, acc any) any {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return bytesConcat(alCons("\"", reverse(alCons("\"", acc2))))
	} else {
		cc := alAt(s, i)
		if (cc < 128) {
			if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarGoEscapeStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xarGoEscAscii(cc), acc2))
			} else {
				return xarGoEscapeStrLoop(s, alWrap((i + 1)), n, seg, acc)
			}
		} else {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarGoEscapeStrLoop(s, alWrap((i + k)), n, seg, acc)
			} else {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarGoEscapeStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xarGoHexByte(cc), acc2))
			}
		}
	}
}

// Wrap a byte string in a lossless Go double-quoted literal, preserving valid UTF-8 and escaping raw bytes.
func xarGoEscapeStr(s any) any {
	return xarGoEscapeStrLoop(s, 0, alLen(s), 0, nil)
}

// Ensure final Go source has zero raw NUL bytes and zero invalid UTF-8 bytes anywhere
// (including comments/docblocks/annotations).
func xarGoFixUtf8Loop(s any, i any, n any, seg any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(func() any { if (n > seg) { return alCons(alSub(s, seg, n), acc) }; return acc }()))
	} else {
		cc := alAt(s, i)
		if (cc == 0) {
			return xarGoFixUtf8Loop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons("?", func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()))
		} else if (cc < 128) {
			return xarGoFixUtf8Loop(s, alWrap((i + 1)), n, seg, acc)
		} else {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarGoFixUtf8Loop(s, alWrap((i + k)), n, seg, acc)
			} else {
				return xarGoFixUtf8Loop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons("?", func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()))
			}
		}
	}
}

// Replace NUL and invalid UTF-8 bytes in rendered Go output with `?` so `gofmt` accepts comments and annotations.
func xarGoFixUtf8(s any) any {
	return xarGoFixUtf8Loop(s, 0, alLen(s), 0, nil)
}

// Return the set of Go reserved keywords that mangled identifiers must avoid colliding with.
func xarGoKwMap() map[any]any {
	return xarListToSet([]any{
		"break",
		"case",
		"chan",
		"const",
		"continue",
		"default",
		"defer",
		"else",
		"fallthrough",
		"for",
		"func",
		"go",
		"goto",
		"if",
		"import",
		"interface",
		"map",
		"package",
		"range",
		"return",
		"select",
		"struct",
		"switch",
		"type",
		"var",
	})
}

// List all `al*` runtime helper functions that the selective Go prelude can emit on demand.
func xarGoHelperNames() XarStrList {
	return []any{
		"alSym",
		"alTruthy",
		"alAnd",
		"alOr",
		"alEq",
		"alEqual",
		"alDiv",
		"alMod",
		"alWrap",
		"alAt",
		"alVecRef",
		"alVecGetOr",
		"alLen",
		"alSub",
		"alInt",
		"alStr",
		"alCat",
		"alCons",
		"alHead",
		"alListHeadOr",
		"alTail",
		"alIsPair",
		"alIsVec",
		"alList",
		"alGet",
		"alMapGetOr",
		"alPut",
		"alHas",
		"alDel",
		"alApply",
		"alAssert",
		"alBigInt",
		"alNaN",
		"alInf",
		"alCatchReturn",
		"alReturnVal",
		"alFuture",
		"alForce",
		"alRecv",
		"alRecvTimeout",
		"alQuasiquote",
		"alUnquote",
		"alUnquoteSplice",
		"alValues",
	}
}

// Return Go predeclared types, constants, builtins, and renderer helpers that user definitions must not shadow.
func xarGoInternalNames() XarStrSet {
	return xarListToSet(xarAppendFast([]any{
		"AlSym",
		"AlPid",
		"AlPair",
		"any",
		"bool",
		"byte",
		"comparable",
		"complex64",
		"complex128",
		"error",
		"float32",
		"float64",
		"int",
		"int8",
		"int16",
		"int32",
		"int64",
		"rune",
		"string",
		"uint",
		"uint8",
		"uint16",
		"uint32",
		"uint64",
		"uintptr",
		"true",
		"false",
		"iota",
		"nil",
		"append",
		"cap",
		"clear",
		"close",
		"complex",
		"copy",
		"delete",
		"imag",
		"len",
		"make",
		"max",
		"min",
		"new",
		"panic",
		"print",
		"println",
		"real",
		"recover",
	}, xarGoHelperNames()))
}

// Map Lisp punctuation (`?`, `!`, `+`, `/`, etc.) to readable camelCase tokens for Go identifiers.
func xarGoSanSpecial(cc any) any {
	__xar_case_k := cc
	switch __xar_case_k {
	case 63:
		return "P"
	case 33:
		return "Bang"
	case 35:
		return "Hash"
	case 43:
		return "Plus"
	case 42:
		return "Star"
	case 47:
		return "Div"
	case 60:
		return "Lt"
	case 62:
		return "Gt"
	case 61:
		return "Eq"
	case 46:
		return "Dot"
	case 58:
		return "_"
	default:
		return "_"
	}
}

// Convert raw Alien symbol bytes into lowerCamelCase Go identifier chunks, translating `->` to `to`/`To`.
func xarGoSanLoop(s any, i any, n any, capNext any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			tok := func() any { if (acc == nil) { return "to" }; return "To" }()
			return xarGoSanLoop(s, alWrap((i + 2)), n, true, alCons(tok, acc))
		} else if (cc == 45) {
			return xarGoSanLoop(s, alWrap((i + 1)), n, (!(acc == nil)), func() any { if (acc == nil) { return alCons("_", acc) }; return acc }())
		} else if alTruthy(xarIsAlnumOrUnder(cc)) {
			ch := func() any { if (alTruthy(capNext) && (cc >= 97) && (cc <= 122)) { return xarCapCc(cc) }; return bytesByte(cc) }()
			return xarGoSanLoop(s, alWrap((i + 1)), n, nil, alCons(ch, acc))
		} else {
			return xarGoSanLoop(s, alWrap((i + 1)), n, nil, alCons(xarGoSanSpecial(cc), acc))
		}
	}
}

// Check whether every byte of a Go identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
func xarGoAllUnderP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(s, i) == 95) {
		return xarGoAllUnderP(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Ensure a Go identifier is non-empty, not underscore-only, does not start with a digit, and appends `_` on keyword collisions.
func xarGoFixHead(s any, kw any) any {
	s1 := func() any { if ((alLen(s) == 0) || alTruthy(xarGoAllUnderP(s, 0, alLen(s)))) { return "v_" }; return s }()
	c0 := alAt(s1, 0)
	s2 := func() any { if ((c0 >= 48) && (c0 <= 57)) { return alCat("_", s1) }; return s1 }()
	if alHas(kw, s2) {
		return alCat(s2, "_")
	} else {
		return s2
	}
}

// Sanitize each dot-separated segment of an Alien module path for Go selector formatting.
func xarGoFmtModSegs(segs any, kw any, acc any) any {
	if (segs == nil) {
		return reverse(acc)
	} else {
		return xarGoFmtModSegs(alTail(segs), kw, alCons(xarGoSanitizeIdent(alHead(segs), kw), acc))
	}
}

// Format a dotted Alien module path as a dot-joined sequence of sanitized Go identifiers.
func xarGoFmtModPath(modraw any, kw any) any {
	segs := xarSplitDotLoop(modraw, 0, alLen(modraw), 0, nil)
	fsegs := xarGoFmtModSegs(segs, kw, nil)
	return stringJoin(fsegs, ".")
}

// Compute the base lowerCamelCase Go identifier for a raw symbol, preserving qualified `mod/member` paths when valid.
func xarGoSanitizeIdentBase(raw any, kw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else {
		n := alLen(raw)
		sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(alSub(raw, 0, sl), kw))) {
			pfx := alSub(raw, 0, sl)
			mem := alSub(raw, alWrap((sl + 1)), n)
			return alCat(xarGoFmtModPath(pfx, kw), ".", xarGoSanitizeIdent(mem, kw))
		} else {
			return xarGoFixHead(xarGoSanLoop(raw, 0, n, nil, nil), kw)
		}
	}
}

// Look up the injective mangled Go identifier for a symbol, falling back to base sanitization when uncollided.
func xarGoSanitizeIdent(raw any, kw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else if (!(alGet(kw, alCat("mg: ", raw)) == nil)) {
		return alGet(kw, alCat("mg: ", raw))
	} else {
		return xarGoSanitizeIdentBase(raw, kw)
	}
}

// Convert a raw Alien name to a keyword-safe PascalCase Go identifier for types and generic parameters.
func xarGoPascalIdent(raw any, kw any) any {
	base := xarPascalLoop(raw, 0, alLen(raw), true, nil)
	return xarGoFixHead(base, kw)
}

// Uppercase an ASCII leading lowercase letter so Go struct fields are exported.
func xarGoUcfirst(s any) any {
	if (alLen(s) == 0) {
		return "_"
	} else {
		c0 := alAt(s, 0)
		if ((c0 >= 97) && (c0 <= 122)) {
			return alCat(bytesByte(alWrap((c0 - 32))), alSub(s, 1, alLen(s)))
		} else {
			return s
		}
	}
}

// Format an Alien struct or ADT variant field name as an exported PascalCase Go field identifier.
func xarGoFieldName(raw any, kw any) any {
	base := xarGoSanitizeIdent(raw, kw)
	if alEqual(base, "_") {
		return "_"
	} else {
		return xarGoFixHead(xarGoUcfirst(base), kw)
	}
}

// Collect user-defined function and macro names across top-level and module forms to guard Go predeclared/helper names.
func xarGoUserDefsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarGoUserDefsLoop(rest, acc)
		} else if ((alEq(alHead(f), alSym("def")) ||
				alEq(alHead(f), alSym("defun")) ||
				alEq(alHead(f), alSym("def-")) ||
				alEq(alHead(f), alSym("defun-local"))) &&
			pairp(alTail(f)) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarGoUserDefsLoop(rest, alPut(acc, fraw, true))
		} else if (alEq(alHead(f), alSym("defmacro")) && pairp(alTail(f)) && symbolp(alHead(alTail(f)))) {
			return xarGoUserDefsLoop(rest, alPut(acc, alStr(alHead(alTail(f))), true))
		} else if (alEq(alHead(f), alSym("module")) && pairp(alTail(f))) {
			return xarGoUserDefsLoop(xarAppendFast(alTail(alTail(f)), rest), acc)
		} else {
			return xarGoUserDefsLoop(rest, acc)
		}
	}
}

// Precompute the set of base Go identifiers in a program so collision suffixes never clash with existing symbols.
func xarGoMangleBases(names any, kw any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xarGoMangleBases(alTail(names), kw, alPut(acc, xarGoSanitizeIdentBase(alHead(names), kw), true))
	}
}

// Assign unique Go identifiers across all symbols, suffixing collisions while allowing unshadowed internal references.
func xarGoMangleAssign(names any, kw any, bases any, taken any, ov any, udefs any) (any, any) {
	if (names == nil) {
		return taken, ov
	} else {
		raw := alHead(names)
		b := xarGoSanitizeIdentBase(raw, kw)
		ownerOk := (alEqual(alGet(taken, b), alSym("internal")) && (alGet(udefs, raw) == nil))
		if (alEqual(raw, "_") || (!(alHas(taken, b))) || alTruthy(ownerOk)) {
			return xarGoMangleAssign(alTail(names), kw, bases, alPut(taken, b, raw), ov, udefs)
		} else {
			cand := xarMangleFresh(b, 2, taken, bases)
			return xarGoMangleAssign(alTail(names), kw, bases, alPut(taken, cand, raw), alPut(ov, alCat("mg: ", raw), cand), udefs)
		}
	}
}

// Build the per-program Go keyword and injective mangling map preventing symbol, builtin, and helper collisions.
func xarGoBuildMangle(forms any) any {
	kw00 := alPut(xarGoKwMap(), "qm-on", true)
	kw0 := xarMergeMap(kw00, xarQualModsLoop(forms, map[any]any{}))
	names := xarCollectSymsLoop([]any{forms}, map[any]any{}, nil)
	bases := xarGoMangleBases(names, kw0, map[any]any{})
	udefs := xarGoUserDefsLoop(forms, map[any]any{})
	inames := xarGoInternalNames()
	res0 := alPut(xarListToSet(xarGoHelperNames()), "_", true)
	taken0 := xarMarkInternal(mapKeys(inames), res0)
	kw1 := xarMangleMarksPfx(mapKeys(inames), "int: ", kw0)
	taken, ov := xarGoMangleAssign(names, kw0, bases, taken0, map[any]any{}, udefs)
	return xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov))
}

// Fetch the prebuilt Go mangling/keyword table from the symbol table, falling back to the base keyword set.
func xarGoStblKw(stbl any) any {
	k := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__kw_go") }()
	if (k == nil) {
		return xarGoKwMap()
	} else {
		return k
	}
}

// Detect when a file consists of a single top-level `(module ...)` form so its name can drive the Go `package` clause.
func xarGoDetectSoleMod(forms any) any {
	if (pairp(forms) &&
		(alTail(forms) == nil) &&
		pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alEqual(alStr(alHead(alHead(forms))), "module") &&
		pairp(alTail(alHead(forms))) &&
		symbolp(alHead(alTail(alHead(forms))))) {
		return stringDowncase(alStr(alHead(alTail(alHead(forms)))))
	} else {
		return nil
	}
}

// Return the final segment of a dot-split module name list.
func xarGoLastDotSeg(segs any) any {
	if (alTail(segs) == nil) {
		return alHead(segs)
	} else {
		return xarGoLastDotSeg(alTail(segs))
	}
}

// Filter a module segment down to lowercase ASCII letters, digits, and underscores for a valid Go package name.
func xarGoPkgCleanLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc >= 97) && (cc <= 122)) {
			return xarGoPkgCleanLoop(s, alWrap((i + 1)), n, alCons(bytesByte(cc), acc))
		} else if ((cc >= 65) && (cc <= 90)) {
			return xarGoPkgCleanLoop(s, alWrap((i + 1)), n, alCons(bytesByte(alWrap((cc + 32))), acc))
		} else if ((cc >= 48) && (cc <= 57)) {
			return xarGoPkgCleanLoop(s, alWrap((i + 1)), n, alCons(bytesByte(cc), acc))
		} else if ((cc == 95) || (cc == 45)) {
			return xarGoPkgCleanLoop(s, alWrap((i + 1)), n, alCons("_", acc))
		} else {
			return xarGoPkgCleanLoop(s, alWrap((i + 1)), n, acc)
		}
	}
}

// Derive a valid Go `package` identifier from a sole top-level module, defaulting to `alien` when absent or invalid.
func xarGoPkgName(soleMod any, kw any) any {
	if (soleMod == nil) {
		return "alien"
	} else {
		segs := xarSplitDotLoop(soleMod, 0, alLen(soleMod), 0, nil)
		last := xarGoLastDotSeg(segs)
		clean := xarGoPkgCleanLoop(last, 0, alLen(last), nil)
		if ((alLen(clean) == 0) ||
			alEqual(clean, "_") ||
			((alAt(clean, 0) >= 48) && (alAt(clean, 0) <= 57)) ||
			alHas(kw, clean)) {
			return "alien"
		} else {
			return clean
		}
	}
}

// Check whether a module name is the file's sole top-level module so its declarations omit redundant prefixes.
func xarGoSoleModP(mlow any, stbl any) any {
	return ((!(mlow == nil)) && (!(stbl == nil)) && alEqual(mlow, alGet(stbl, "__go_sole_mod")))
}

// Join sanitized dot-separated module segments with `_` for flattened multi-module Go function prefixes.
func xarGoModFlatSegs(segs any, kw any, acc any) any {
	if (segs == nil) {
		return stringJoin(reverse(acc), "_")
	} else {
		return xarGoModFlatSegs(alTail(segs), kw, alCons(xarGoSanitizeIdent(alHead(segs), kw), acc))
	}
}

// Compute the flattened lowercase module prefix placed before `__` for Go functions outside a sole module.
func xarGoModFlatPfx(mlow any, kw any) any {
	return xarGoModFlatSegs(xarSplitDotLoop(mlow, 0, alLen(mlow), 0, nil), kw, nil)
}

// Concatenate PascalCase segments of a module path for flattened Go type prefixes.
func xarGoModPascalSegs(segs any, kw any, acc any) any {
	if (segs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarGoModPascalSegs(alTail(segs), kw, alCons(xarGoPascalIdent(alHead(segs), kw), acc))
	}
}

// Compute the flattened PascalCase module prefix placed before `__` for Go structs and ADTs outside a sole module.
func xarGoModPascalPfx(mlow any, kw any) any {
	return xarGoModPascalSegs(xarSplitDotLoop(mlow, 0, alLen(mlow), 0, nil), kw, nil)
}

// Create a fresh Go lexical scope environment backed by the symbol table's mangling map.
func xarGoEnvEmpty(stbl any) any {
	return []any{map[any]any{}, map[any]any{}, xarGoStblKw(stbl), nil, map[any]any{}, map[any]any{}}
}

// Allocate a collision-free Go local variable name, appending numeric suffixes when shadowing an in-scope or internal name.
func xarGoEnvAlloc(rawSym any, env any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "_v" }()
	kw := xarEnvKw(env)
	base := xarGoSanitizeIdent(raw, kw)
	rmap := xarEnvRmap(env)
	used := xarEnvUsed(env)
	needFresh := (alHas(used, base) || alHas(kw, alCat("int: ", base)))
	chosen := func() any { if alTruthy(needFresh) { return xarEnvFreshLoop(base, 2, used, kw) }; return base }()
	nrmap := alPut(rmap, raw, chosen)
	nused := alPut(used, chosen, true)
	return chosen, []any{nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)}
}

// Allocate a fresh Go local variable name while keeping `_` intact as Go's blank identifier.
func xarGoEnvAllocWild(rawSym any, env any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "_" }()
	if alEqual(raw, "_") {
		return "_", env
	} else {
		return xarGoEnvAlloc(rawSym, env)
	}
}

// Resolve a type or ADT variant name to its Go PascalCase identifier, applying module prefixes and scanned source casing.
func xarGoLookupPascal(raw any, env any, stbl any, kw any) any {
	tmod, mem := xarResolveModSym(raw, true, env, stbl)
	if (!(tmod == nil)) {
		qlow := alCat(tmod, "/", stringDowncase(mem))
		hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", qlow)) }()
		mbase := func() any { if (hit == nil) { return xarPascalLoop(mem, 0, alLen(mem), true, nil) }; return hit }()
		if alTruthy(xarGoSoleModP(tmod, stbl)) {
			return xarGoFixHead(mbase, kw)
		} else {
			return xarGoFixHead(alCat(xarGoModPascalPfx(tmod, kw), "__", mbase), kw)
		}
	} else {
		n := alLen(raw)
		sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := alSub(raw, 0, sl)
			mem_2 := alSub(raw, alWrap((sl + 1)), n)
			low := stringDowncase(raw)
			hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", low)) }()
			mbase := func() any { if (hit == nil) { return xarPascalLoop(mem_2, 0, alLen(mem_2), true, nil) }; return hit }()
			return alCat(xarGoFmtModPath(pfx, kw), ".", xarGoFixHead(mbase, kw))
		} else {
			low := stringDowncase(raw)
			hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", low)) }()
			base := func() any { if (hit == nil) { return xarPascalLoop(raw, 0, alLen(raw), true, nil) }; return hit }()
			return xarGoFixHead(base, kw)
		}
	}
}

// Resolve a symbol reference in Go by checking local bindings, module-qualified targets, and injective mangling in order.
func xarGoEnvLookup(raw any, env any, stbl any) any {
	hit := alGet(xarEnvRmap(env), raw)
	if alTruthy(hit) {
		return hit
	} else {
		kw := xarEnvKw(env)
		tmod, mem := xarResolveModSym(raw, nil, env, stbl)
		if (!(tmod == nil)) {
			if alTruthy(xarGoSoleModP(tmod, stbl)) {
				return xarGoSanitizeIdent(mem, kw)
			} else {
				return xarGoFixHead(alCat(xarGoModFlatPfx(tmod, kw), "__", xarGoSanitizeIdent(mem, kw)), kw)
			}
		} else {
			return xarGoSanitizeIdent(raw, kw)
		}
	}
}

// Mark sanitized imported symbol names as used in the Go scope environment to prevent local shadowing collisions.
func xarGoAddUsedIdents(ks any, kw any, used any) any {
	if (ks == nil) {
		return used
	} else {
		return xarGoAddUsedIdents(alTail(ks), kw, alPut(used, xarGoSanitizeIdent(alHead(ks), kw), true))
	}
}

// Update Go scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
func xarGoEnvApplyImport(env any, f any, stbl any) any {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return env
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
		apfx := func() any { if alTruthy(hasAl) { return stringDowncase(alStr(alias)) }; return tm }()
		al0 := xarEnvAliases(env)
		al1 := alPut(func() any { if (al0 == nil) { return map[any]any{} }; return al0 }(), apfx, tm)
		uq0 := func() any {
			m := xarEnvUnqual(env)
			if (m == nil) {
				return map[any]any{}
			} else {
				return m
			}
		}()
		uq1 := func() any {
			if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
				return xarEnvAddOnly(uq0, tm, onlys)
			} else if alTruthy(hasAl) {
				return uq0
			} else {
				expAll := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exp_all_", tm)) }()
				exps := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exps_", tm)) }()
				if ((!alTruthy(expAll)) && (!(exps == nil))) {
					return xarEnvAddKeys(uq0, tm, mapKeys(exps))
				} else {
					defs := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_defs_", tm)) }()
					if (defs == nil) {
						return uq0
					} else {
						return xarEnvAddKeys(uq0, tm, mapKeys(defs))
					}
				}
			}
		}()
		kw := xarEnvKw(env)
		u1 := xarGoAddUsedIdents(mapKeys(uq1), kw, xarEnvUsed(env))
		u2 := alPut(u1, xarGoSanitizeIdent(apfx, kw), true)
		return xarEnvWithMod(xarEnvWithUsed(env, u2), xarEnvCurmod(env), al1, uq1)
	}
}

// Record flattened Go function names inside a `(module ...)` body as used identifiers so locals never shadow them.
func xarGoCollectModFlatDefs(forms any, kw any, mlow any, stbl any, used any) any {
	if (forms == nil) {
		return used
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEq(alHead(f), alSym("defun")) ||
						alEq(alHead(f), alSym("defun-local")) ||
						alEq(alHead(f), alSym("def")) ||
						alEq(alHead(f), alSym("def-"))) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEq(alHead(f), alSym("defmacro")) && symbolp(alHead(alTail(f)))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			baseFn := xarGoSanitizeIdent(fraw, kw)
			flatFn := func() any { if alTruthy(xarGoSoleModP(mlow, stbl)) { return baseFn }; return xarGoFixHead(alCat(xarGoModFlatPfx(mlow, kw), "__", baseFn), kw) }()
			return xarGoCollectModFlatDefs(rem, kw, mlow, stbl, alPut(used, flatFn, true))
		} else {
			return xarGoCollectModFlatDefs(rem, kw, mlow, stbl, used)
		}
	}
}

// Pre-register top-level and nested module function names in the Go used-identifier set before rendering bodies.
func xarGoCollectTopDefs(forms any, kw any, curmod any, stbl any, used any) any {
	if (forms == nil) {
		return used
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarGoCollectTopDefs(rem, kw, curmod, stbl, used)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if ((flen >= 3) &&
				(((alEqual(hn, "defun") ||
							alEqual(hn, "defun-local") ||
							alEqual(hn, "def") ||
							alEqual(hn, "def-")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				baseFn := xarGoSanitizeIdent(fraw, kw)
				u1 := alPut(used, baseFn, true)
				u2 := func() any { if ((!(curmod == nil)) && (!(alTruthy(xarGoSoleModP(curmod, stbl))))) { return alPut(u1, xarGoFixHead(alCat(xarGoModFlatPfx(curmod, kw), "__", baseFn), kw), true) }; return u1 }()
				return xarGoCollectTopDefs(rem, kw, curmod, stbl, u2)
			} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mlow := stringDowncase(alStr(alHead(alTail(f))))
				u1 := xarGoCollectModFlatDefs(alTail(alTail(f)), kw, mlow, stbl, used)
				return xarGoCollectTopDefs(rem, kw, curmod, stbl, u1)
			} else {
				return xarGoCollectTopDefs(rem, kw, curmod, stbl, used)
			}
		}
	}
}

// Populate the Go lexical rename map with top-level function and macro bindings for calls within the current scope.
func xarGoSeedDefNames(forms any, rmap any, kw any, curmod any, stbl any) any {
	if (forms == nil) {
		return rmap
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEq(alHead(f), alSym("def")) ||
						alEq(alHead(f), alSym("defun")) ||
						alEq(alHead(f), alSym("def-")) ||
						alEq(alHead(f), alSym("defun-local"))) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEq(alHead(f), alSym("defmacro")) && symbolp(alHead(alTail(f)))))) {
			_fsym, raw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			base := xarGoSanitizeIdent(raw, kw)
			nm := func() any { if ((!(curmod == nil)) && (!(alTruthy(xarGoSoleModP(curmod, stbl))))) { return xarGoFixHead(alCat(xarGoModFlatPfx(curmod, kw), "__", base), kw) }; return base }()
			return xarGoSeedDefNames(alTail(forms), alPut(rmap, raw, nm), kw, curmod, stbl)
		} else {
			return xarGoSeedDefNames(alTail(forms), rmap, kw, curmod, stbl)
		}
	}
}

// Seed a Go scope environment with top-level definition names and used-identifier reservations before rendering.
func xarGoEnvSeedTopDefs(forms any, env any, stbl any) any {
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	u1 := xarGoCollectTopDefs(forms, kw, cm, stbl, xarEnvUsed(env))
	rm := xarGoSeedDefNames(forms, xarEnvRmap(env), kw, cm, stbl)
	return []any{rm, u1, kw, cm, xarEnvAliases(env), xarEnvUnqual(env)}
}

// Translate a list of Alien type expressions into Go type strings while respecting generic type parameters in scope.
func xarGoRenderTypeList(tys any, kw any, env any, stbl any, tpset any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xarGoRenderTypeList(alTail(tys), kw, env, stbl, tpset, alCons(xarGoRenderTypeTp(alHead(tys), kw, env, stbl, tpset), acc))
	}
}

// Translate an Alien gradual type (primitives, slices, maps, pairs, funcs, generic ADTs) into Go type syntax.
func xarGoRenderTypeTp(ty any, kw any, env any, stbl any, tpset any) any {
	effTp := xarEffTpset(tpset, stbl)
	if symbolp(ty) {
		isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		rawSym := func() any { if alTruthy(isb) { return alSub(alStr(ty), 1, alLen(alStr(ty))) }; return alStr(ty) }()
		if ((!(effTp == nil)) && alHas(effTp, nm)) {
			hit := alGet(effTp, nm)
			if stringp(hit) {
				return hit
			} else {
				return xarGoPascalIdent(nm, kw)
			}
		} else if (alEqual(nm, "i64") || alEqual(nm, "int") || alEqual(nm, "fixnum")) {
			return "int64"
		} else if alTruthy(xarStrEq2(nm, "f64", "float")) {
			return "float64"
		} else if alTruthy(xarStrEq2(nm, "bool", "boolean")) {
			return "bool"
		} else if (alEqual(nm, "str") || alEqual(nm, "string") || alEqual(nm, "slice")) {
			return "string"
		} else if alTruthy(xarStrEq2(nm, "sym", "symbol")) {
			return "AlSym"
		} else if alEqual(nm, "f64-vec") {
			return "[]float64"
		} else if alEqual(nm, "i64-vec") {
			return "[]int64"
		} else if alEqual(nm, "f32-vec") {
			return "[]float32"
		} else if alEqual(nm, "i32-vec") {
			return "[]int32"
		} else if alEqual(nm, "u8-vec") {
			return "[]uint8"
		} else if alEqual(nm, "pid") {
			return "AlPid"
		} else if (alEqual(nm, "any") || alEqual(nm, "val") || alEqual(nm, "t")) {
			return "any"
		} else if (alEqual(nm, "list") || alEqual(nm, "vec") || alEqual(nm, "vector") || alEqual(nm, "pvec")) {
			return "[]any"
		} else if alEqual(nm, "map") {
			return "map[any]any"
		} else if alEqual(nm, "pair") {
			return "AlPair"
		} else {
			return xarGoLookupPascal(rawSym, env, stbl, kw)
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			elem := func() any { if pairp(args) { return xarGoRenderTypeTp(alHead(args), kw, env, stbl, tpset) }; return "any" }()
			return alCat("[]", elem)
		} else if alEqual(hn, "map") {
			kt := func() any { if pairp(args) { return xarGoRenderTypeTp(alHead(args), kw, env, stbl, tpset) }; return "any" }()
			vt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarGoRenderTypeTp(alHead(alTail(args)), kw, env, stbl, tpset) }; return "any" }()
			return alCat("map[", kt, "]", vt)
		} else if alEqual(hn, "pair") {
			at := func() any { if pairp(args) { return xarGoRenderTypeTp(alHead(args), kw, env, stbl, tpset) }; return "any" }()
			bt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarGoRenderTypeTp(alHead(alTail(args)), kw, env, stbl, tpset) }; return "any" }()
			return alCat("struct{ Head ", at, "; Tail ", bt, " }")
		} else if alEqual(hn, "values") {
			return "[]any"
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			ps := func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarGoRenderTypeList(alHead(args), kw, env, stbl, tpset, nil) }; return nil }()
			rt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarGoRenderRetTypeTp(alHead(alTail(args)), kw, env, stbl, tpset) }; return "any" }()
			if (alLen(rt) == 0) {
				return alCat("func(", stringJoin(ps, ", "), ")")
			} else {
				return alCat("func(", stringJoin(ps, ", "), ") ", rt)
			}
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarGoRenderTypeTp(alHead(args), kw, env, stbl, tpset)
			} else {
				return "any"
			}
		} else {
			cname := xarGoLookupPascal(alStr(alHead(ty)), env, stbl, kw)
			ts := xarGoRenderTypeList(args, kw, env, stbl, effTp, nil)
			if (ts == nil) {
				return cname
			} else {
				return alCat(cname, "[", stringJoin(ts, ", "), "]")
			}
		}
	} else {
		return "any"
	}
}

// Translate an Alien type expression into Go syntax without active generic type parameters.
func xarGoRenderType(ty any, kw any, env any, stbl any) any {
	return xarGoRenderTypeTp(ty, kw, env, stbl, nil)
}

// Format a Go function return type, mapping `(values ...)` annotations to native Go multi-return tuple syntax.
func xarGoRenderRetTypeTp(ty any, kw any, env any, stbl any, tpset any) any {
	if (pairp(ty) && symbolp(alHead(ty)) && alEqual(stringDowncase(alStr(alHead(ty))), "values")) {
		ts := xarGoRenderTypeList(alTail(ty), kw, env, stbl, tpset, nil)
		n := xarProperListLen(ts)
		if (n == 0) {
			return ""
		} else if (n == 1) {
			return alHead(ts)
		} else {
			return alCat("(", stringJoin(ts, ", "), ")")
		}
	} else {
		return xarGoRenderTypeTp(ty, kw, env, stbl, tpset)
	}
}

// Format a Go function return type without active generic type parameters.
func xarGoRenderRetType(ty any, kw any, env any, stbl any) any {
	return xarGoRenderRetTypeTp(ty, kw, env, stbl, nil)
}

// Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2 for native Go multi-return.
func xarGoMultiRetTyP(ty any) any {
	return (pairp(ty) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "values") &&
		(xarProperListLen(alTail(ty)) >= 2))
}

// Build a parenthesized Go multi-return tuple type of `any` slots for unannotated multi-value functions.
func xarGoAnyTuple(n any, acc any) any {
	if (n <= 0) {
		return alCat("(", stringJoin(acc, ", "), ")")
	} else {
		return xarGoAnyTuple(alWrap((n - 1)), alCons("any", acc))
	}
}

// Detect tail (values e1 e2 ...) arity for unannotated functions so Go emits multi-return.
func xarGoExprValuesArity(e any) any {
	if (!(pairp(e) && symbolp(alHead(e)))) {
		return 0
	} else {
		hn := alStr(alHead(e))
		args := alTail(e)
		if alEqual(hn, "values") {
			k := xarProperListLen(args)
			if (k >= 2) {
				return k
			} else {
				return 0
			}
		} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
			if (pairp(args) && pairp(alTail(args))) {
				return xarGoBodyValuesArity(alTail(args))
			} else {
				return 0
			}
		} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
			if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
				return xarGoBodyValuesArity(alTail(alTail(args)))
			} else {
				return 0
			}
		} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
			return xarGoBodyValuesArity(args)
		} else if (alEqual(hn, "if") && (xarProperListLen(args) >= 2)) {
			a1 := xarGoExprValuesArity(alHead(alTail(args)))
			if (a1 >= 2) {
				return a1
			} else if pairp(alTail(alTail(args))) {
				return xarGoExprValuesArity(alHead(alTail(alTail(args))))
			} else {
				return 0
			}
		} else {
			return 0
		}
	}
}

// Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
func xarGoBodyValuesArity(body any) any {
	if (body == nil) {
		return 0
	} else if (alTail(body) == nil) {
		return xarGoExprValuesArity(alHead(body))
	} else {
		return xarGoBodyValuesArity(alTail(body))
	}
}

// Render an integer literal for Go, wrapping values outside signed 64-bit range in `alBigInt("...")`.
func xarGoIntLit(q any) any {
	if ((q > 9223372036854775807) || (q < -9223372036854775808)) {
		return alCat("alBigInt(\"", alStr(q), "\")")
	} else {
		return alStr(q)
	}
}

// Render an f64 literal for Go, mapping NaN and +/-Inf to zero-import `alNaN()` and `alInf` helpers.
func xarGoF64Lit(x any) any {
	t0 := alStr(x)
	if (!(x == x)) {
		return "alNaN()"
	} else if alEqual(t0, "inf") {
		return "alInf(1)"
	} else if alEqual(t0, "-inf") {
		return "alInf(-1)"
	} else {
		return t0
	}
}

// Dispatch numeric literals to the Go integer or floating-point literal renderer.
func xarGoNumLit(x any) any {
	if f64p(x) {
		return xarGoF64Lit(x)
	} else {
		return xarGoIntLit(x)
	}
}

// Fold reversed element expressions into nested `alCons(...)` calls to preserve dotted list tails in Go.
func xarGoFoldCons(ritems any, tailStr any) any {
	if (ritems == nil) {
		return tailStr
	} else {
		return xarGoFoldCons(alTail(ritems), alCat("alCons(", alHead(ritems), ", ", tailStr, ")"))
	}
}

// Render a quoted list as a Go `[]any{...}` slice literal, falling back to `alCons` chains for dotted tails.
func xarGoRenderQuoteList(xs any, acc any) any {
	if (xs == nil) {
		return xarFmtDelim("[]any{", "}", reverse(acc), "\t", true, 96)
	} else if (pairp(xs) && (!(symbolp(alHead(xs)) && alEq(alHead(xs), alSym("__xa_vec_lit"))))) {
		return xarGoRenderQuoteList(alTail(xs), alCons(xarGoRenderQuote(alHead(xs)), acc))
	} else {
		return xarGoFoldCons(acc, xarGoRenderQuote(xs))
	}
}

// Render quoted Alien data into Go literals (`nil`, `true`, `alSym`, slices, or dotted `alCons` pairs).
func xarGoRenderQuote(q any) any {
	if (q == nil) {
		return "nil"
	} else if alEq(q, true) {
		return "true"
	} else if numberp(q) {
		return xarGoIntLit(q)
	} else if f64p(q) {
		return xarGoF64Lit(q)
	} else if stringp(q) {
		return xarGoEscapeStr(q)
	} else if symbolp(q) {
		return alCat("alSym(", xarGoEscapeStr(alStr(q)), ")")
	} else if vecp(q) {
		return xarGoRenderQuoteList(xarVecToList(q), nil)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return xarGoRenderQuoteList(alTail(q), nil)
		} else {
			return xarGoRenderQuoteList(q, nil)
		}
	} else {
		return xarGoEscapeStr(formatSexp(q))
	}
}

// Render a quasiquoted list via `alList(...)` or `alCons` chains so embedded unquotes evaluate dynamically.
func xarGoRenderQqList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return alCat("alList(", stringJoin(reverse(acc), ", "), ")")
	} else if pairp(xs) {
		return xarGoRenderQqList(alTail(xs), env, stbl, alCons(xarGoRenderQq(alHead(xs), env, stbl), acc))
	} else {
		return xarGoFoldCons(acc, xarGoRenderQq(xs, env, stbl))
	}
}

// Render a quasiquoted template into Go expressions, translating unquote and splicing forms to `alUnquote*` helpers.
func xarGoRenderQq(q any, env any, stbl any) any {
	if (q == nil) {
		return "nil"
	} else if alEq(q, true) {
		return "true"
	} else if numberp(q) {
		return xarGoIntLit(q)
	} else if f64p(q) {
		return xarGoF64Lit(q)
	} else if stringp(q) {
		return xarGoEscapeStr(q)
	} else if symbolp(q) {
		return alCat("alSym(", xarGoEscapeStr(alStr(q)), ")")
	} else if vecp(q) {
		return xarGoRenderQqList(xarVecToList(q), env, stbl, nil)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote")) && pairp(alTail(q))) {
			return alCat("alUnquote(", xarGoRenderExpr(alHead(alTail(q)), env, stbl), ")")
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote-splicing")) && pairp(alTail(q))) {
			return alCat("alUnquoteSplice(", xarGoRenderExpr(alHead(alTail(q)), env, stbl), ")")
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return xarGoRenderQqList(alTail(q), env, stbl, nil)
		} else {
			return xarGoRenderQqList(q, env, stbl, nil)
		}
	} else {
		return xarGoEscapeStr(formatSexp(q))
	}
}

// Parenthesize a Go subexpression when needed so unary operators or calls bind safely.
func xarGoWrapRecv(s any) any {
	n := alLen(s)
	if (n == 0) {
		return "nil"
	} else {
		c0 := alAt(s, 0)
		c1 := alAt(s, -1)
		if ((c0 == 45) ||
			(alTruthy(xarStrContainsP(s, " ")) &&
				(!((c0 == 40) && (c1 == 41))) &&
				(!((c0 == 91) && (c1 == 93))))) {
			return alCat("(", s, ")")
		} else {
			return s
		}
	}
}

// Render each operand of a boolean `and`/`or` condition into Go boolean expressions.
func xarGoRenderCondList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xarGoRenderCondList(alTail(xs), env, stbl, alCons(xarGoRenderCond(alHead(xs), env, stbl), acc))
	}
}

// Render an expression in Go boolean context using native `!`/`&&`/`||` and wrapping non-booleans in `alTruthy(...)`.
func xarGoRenderCond(expr any, env any, stbl any) any {
	hn := func() any { if (pairp(expr) && symbolp(alHead(expr))) { return alStr(alHead(expr)) }; return "" }()
	local := (!(alGet(xarEnvRmap(env), hn) == nil))
	args := func() any { if pairp(expr) { return alTail(expr) }; return nil }()
	n := xarProperListLen(args)
	if ((!alTruthy(local)) && alEqual(hn, "not") && (n == 1)) {
		return alCat("(!", xarGoWrapRecv(xarGoRenderCond(alHead(args), env, stbl)), ")")
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n >= 2)) {
		return xarFmtBinChain(xarGoRenderCondList(args, env, stbl, nil), func() any { if alEqual(hn, "and") { return "&&" }; return "||" }(), "\t", 96)
	} else {
		s := xarGoRenderExpr(expr, env, stbl)
		if alTruthy(xarStaticBoolP(expr, env)) {
			return s
		} else {
			return alCat("alTruthy(", s, ")")
		}
	}
}

// Render value-producing `and`/`or` in Go, using native `&&`/`||` when statically boolean and lazy `alAnd`/`alOr` thunks otherwise.
func xarGoRenderAndor(hn any, args any, env any, stbl any) any {
	n := xarProperListLen(args)
	if (n == 0) {
		if alEqual(hn, "and") {
			return "true"
		} else {
			return "nil"
		}
	} else if (n == 1) {
		return xarGoRenderExpr(alHead(args), env, stbl)
	} else if alTruthy(xarAllStaticBoolP(args, env)) {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		return xarFmtBinChain(vals, func() any { if alEqual(hn, "and") { return "&&" }; return "||" }(), "\t", 96)
	} else {
		firstS := xarGoRenderExpr(alHead(args), env, stbl)
		restS := xarGoRenderAndor(hn, alTail(args), env, stbl)
		fn := func() any { if alEqual(hn, "and") { return "alAnd" }; return "alOr" }()
		inline := alCat(fn, "(", firstS, ", func() any { return ", restS, " })")
		if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
			return inline
		} else {
			return alCat(fn, "(\n\t", xarIndentCont(firstS, "\t"), ",\n\tfunc() any {\n\t\treturn ", xarIndentCont(restS, "\t\t"), "\n\t},\n)")
		}
	}
}

// Map Alien arithmetic, bitwise, and comparison primitives to their corresponding Go infix operator tokens.
func xarGoInfixOp(hn any) any {
	if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
		return "+"
	} else if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
		return "-"
	} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
		return "*"
	} else if alEqual(hn, "f64/") {
		return "/"
	} else if alEqual(hn, "fxand") {
		return "&"
	} else if alEqual(hn, "fxor") {
		return "|"
	} else if alEqual(hn, "fxxor") {
		return "^"
	} else if alEqual(hn, "fxshl") {
		return "<<"
	} else if alEqual(hn, "fxshr") {
		return ">>"
	} else if (alEqual(hn, "<") || alEqual(hn, "fx<") || alEqual(hn, "f64<")) {
		return "<"
	} else if (alEqual(hn, "<=") || alEqual(hn, "fx<=") || alEqual(hn, "f64<=")) {
		return "<="
	} else if (alEqual(hn, ">") || alEqual(hn, "fx>") || alEqual(hn, "f64>")) {
		return ">"
	} else if (alEqual(hn, ">=") || alEqual(hn, "fx>=") || alEqual(hn, "f64>=")) {
		return ">="
	} else if (alEqual(hn, "=") || alEqual(hn, "fx=") || alEqual(hn, "f64=")) {
		return "=="
	} else {
		return nil
	}
}

// Check whether a Go infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
func xarGoCmpOpP(op any) any {
	return (alEqual(op, "<") ||
		alEqual(op, "<=") ||
		alEqual(op, ">") ||
		alEqual(op, ">=") ||
		alEqual(op, "=="))
}

// Expand variadic Alien comparisons into pairwise Go `&&` conjunctions.
func xarGoRenderCmpChain(op any, vals any, acc any) any {
	if ((vals == nil) || (alTail(vals) == nil)) {
		return alCat("(", stringJoin(reverse(acc), " && "), ")")
	} else {
		return xarGoRenderCmpChain(op, alTail(vals), alCons(alCat("(", alHead(vals), " ", op, " ", alHead(alTail(vals)), ")"), acc))
	}
}

// Render an Alien infix call in Go, handling 0-ary identities, unary negation, and variadic comparison chains.
func xarGoRenderInfixRaw(hn any, args any, env any, stbl any) any {
	op := xarGoInfixOp(hn)
	n := xarProperListLen(args)
	if (n == 0) {
		if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
			return "0"
		} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
			return "1"
		} else {
			return alCat(xarGoSanitizeIdent(hn, xarEnvKw(env)), "()")
		}
	} else if (n == 1) {
		a0 := xarGoRenderExpr(alHead(args), env, stbl)
		if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
			return alCat("(-", xarGoWrapRecv(a0), ")")
		} else if (alEqual(hn, "+") ||
			alEqual(hn, "fx+") ||
			alEqual(hn, "f64+") ||
			alEqual(hn, "*") ||
			alEqual(hn, "fx*") ||
			alEqual(hn, "f64*")) {
			return a0
		} else {
			return alCat(xarGoSanitizeIdent(hn, xarEnvKw(env)), "(", a0, ")")
		}
	} else if (alTruthy(xarGoCmpOpP(op)) && (n >= 3)) {
		return xarGoRenderCmpChain(op, xarGoRenderExprList(args, env, stbl, nil), nil)
	} else {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		return alCat("(", stringJoin(vals, alCat(" ", op, " ")), ")")
	}
}

// Render a Go infix expression, wrapping fixnum arithmetic ops in `alWrap(...)` to preserve 61-bit wrap semantics.
func xarGoRenderInfix(hn any, args any, env any, stbl any) any {
	s := xarGoRenderInfixRaw(hn, args, env, stbl)
	if (alTruthy(xarFxWrapOpP(hn)) && (xarProperListLen(args) >= 1)) {
		return alCat("alWrap(", s, ")")
	} else {
		return s
	}
}

// Render a list of argument expressions into Go expression strings, tolerating improper tails.
func xarGoRenderExprList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarGoRenderExprList(alTail(xs), env, stbl, alCons(xarGoRenderExpr(alHead(xs), env, stbl), acc))
	} else {
		return reverse(alCons(xarGoRenderExpr(xs, env, stbl), acc))
	}
}

// Pair alternating key/value Go expressions into `k: v` entries for a Go map literal.
func xarGoRenderMapPairs(vals XarStrList, acc XarStrList) XarStrList {
	if (vals == nil) {
		return reverse(acc)
	} else {
		k := alHead(vals)
		v := alListHeadOr(alTail(vals), "nil")
		rem := func() any { if pairp(alTail(vals)) { return alTail(alTail(vals)) }; return nil }()
		return xarGoRenderMapPairs(rem, alCons(alCat(k, ": ", v), acc))
	}
}

// Render `(map k1 v1 ...)` as a Go `map[any]any{...}` composite literal.
func xarGoRenderMapExpr(args any, env any, stbl any) any {
	if (args == nil) {
		return "map[any]any{}"
	} else {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		pairs := xarGoRenderMapPairs(vals, nil)
		return xarFmtDelim("map[any]any{", "}", pairs, "\t", true, 96)
	}
}

// Format struct or ADT variant constructor arguments as exported `Field: val` Go composite-literal entries.
func xarGoStructLitFields(fnames any, vals any, kw any, acc any) any {
	if ((fnames == nil) || (vals == nil)) {
		return stringJoin(reverse(acc), ", ")
	} else {
		fnm := xarGoFieldName(alStr(alHead(fnames)), kw)
		return xarGoStructLitFields(alTail(fnames), alTail(vals), kw, alCons(alCat(fnm, ": ", alHead(vals)), acc))
	}
}

// Render an ADT variant constructor call as a Go composite struct literal, naming fields when arity matches.
func xarGoRenderAdtLit(hn any, args any, env any, stbl any) any {
	_ak, bk, _m, _tm := xarResolveAdtVar(hn, env, stbl)
	kw := xarEnvKw(env)
	vname := xarGoLookupPascal(hn, env, stbl, kw)
	fnames := func() any { if (bk == nil) { return nil }; return alGet(stbl, bk) }()
	vals := xarGoRenderExprList(args, env, stbl, nil)
	vn := xarProperListLen(vals)
	fn := xarProperListLen(fnames)
	if (vn == 0) {
		return alCat(vname, "{}")
	} else if (vn == fn) {
		return alCat(vname, "{", xarGoStructLitFields(fnames, vals, kw, nil), "}")
	} else {
		return alCat(vname, "{", stringJoin(vals, ", "), "}")
	}
}

// Identify special form heads that local variables must not shadow as ordinary Go function calls.
func xarGoSpecialHeadP(hn any) any {
	return alOr(
		xarSpecialHeadP(hn),
		func() any {
			return (alEqual(hn, "quasiquote") ||
				alEqual(hn, "unquote") ||
				alEqual(hn, "unquote-splicing") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "values"))
		},
	)
}

// Detect statement-like compound forms so postcondition wrappers know when to use an IIFE instead of a simple binding.
func xarGoCompoundFormP(e any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				symbolp(alHead(e)),
				func() any {
					return func() any {
						hn := alStr(alHead(e))
						return (alEqual(hn, "let") ||
							alEqual(hn, "par-let") ||
							alEqual(hn, "let*") ||
							alEqual(hn, "mv-let") ||
							alEqual(hn, "bind") ||
							alEqual(hn, "progn") ||
							alEqual(hn, "with-arena") ||
							alEqual(hn, "if") ||
							alEqual(hn, "cond") ||
							alEqual(hn, "case") ||
							alEqual(hn, "match") ||
							alEqual(hn, "recv-match") ||
							alEqual(hn, "error") ||
							alEqual(hn, "catch-return") ||
							alEqual(hn, "return-val") ||
							alEqual(hn, "setq") ||
							alEqual(hn, "while") ||
							alEqual(hn, "->>"))
					}()
				},
			)
		},
	)
}

// Wrap a statement-oriented Alien form in an immediately invoked Go `func() any { ... }()` expression.
func xarGoRenderIife(expr any, env any, stbl any) any {
	bstr := xarGoRenderStmts([]any{expr}, "ret", 1, env, stbl, nil, nil)
	return alCat("func() any {\n", bstr, "}()")
}

// Render a `(lambda ...)` form as a Go anonymous `func(...) any { ... }` literal with freshly bound parameters.
func xarGoRenderLambdaExpr(params any, body any, env any, stbl any) any {
	pnames, ptypes, hasRest, _preqs, _uniqs, env2 := xarGoBindParams(params, env, stbl)
	pstr := xarGoFmtParams(pnames, ptypes, hasRest, nil)
	b1 := func() any { if (body == nil) { return []any{nil} }; return body }()
	bstr := xarGoRenderStmts(b1, "ret", 1, env2, stbl, nil, nil)
	return alCat("func(", pstr, ") any {\n", bstr, "}")
}

// Dispatch symbol-headed call expressions to Go special forms, runtime helpers, ADT constructors, or ordinary function calls.
func xarGoRenderBuiltinExpr(expr any, env any, stbl any) any {
	hd := alHead(expr)
	args := alTail(expr)
	hn := alStr(hd)
	n := xarProperListLen(args)
	if ((!alTruthy(xarGoSpecialHeadP(hn))) && (!(alGet(xarEnvRmap(env), hn) == nil))) {
		return alCat(xarGoEnvLookup(hn, env, stbl), "(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if alEqual(hn, "quote") {
		if pairp(args) {
			return xarGoRenderQuote(alHead(args))
		} else {
			return "nil"
		}
	} else if alEqual(hn, "quasiquote") {
		if pairp(args) {
			return alCat("alQuasiquote(", xarGoRenderQq(alHead(args), env, stbl), ")")
		} else {
			return "nil"
		}
	} else if (alEqual(hn, "unquote") && (n == 1)) {
		return alCat("alUnquote(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "unquote-splicing") && (n == 1)) {
		return alCat("alUnquoteSplice(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if alEqual(hn, "->>") {
		return xarGoRenderExpr(xarDesugarThread(args, env), env, stbl)
	} else if alEqual(hn, "__xa_vec_lit") {
		return xarFmtDelim("[]any{", "}", xarGoRenderExprList(args, env, stbl, nil), "\t", true, 96)
	} else if alTruthy(xarStrEq2(hn, "and", "or")) {
		return xarGoRenderAndor(hn, args, env, stbl)
	} else if (alEqual(hn, "eq") && (n == 2)) {
		return alCat("alEq(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "equal") && (n == 2)) {
		return alCat("alEqual(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "/", "fx/")) && (n >= 2)) {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		folded := xarRenderHelperFold("alDiv", alTail(vals), alHead(vals))
		if alEqual(hn, "fx/") {
			return alCat("alWrap(", folded, ")")
		} else {
			return folded
		}
	} else if (alTruthy(xarStrEq2(hn, "mod", "fxmod")) && (n >= 2)) {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		return xarRenderHelperFold("alMod", alTail(vals), alHead(vals))
	} else if alTruthy(xarGoInfixOp(hn)) {
		return xarGoRenderInfix(hn, args, env, stbl)
	} else if (alEqual(hn, "not") && (n == 1)) {
		return xarGoRenderCond(expr, env, stbl)
	} else if (alEqual(hn, "null") && (n == 1)) {
		return alCat("(", xarGoRenderExpr(alHead(args), env, stbl), " == nil)")
	} else if (alEqual(hn, "if") && (n >= 2)) {
		c := xarGoRenderCond(alHead(args), env, stbl)
		th := xarGoRenderExpr(alHead(alTail(args)), env, stbl)
		el := func() any { if (n >= 3) { return xarGoRenderExpr(alHead(alTail(alTail(args))), env, stbl) }; return "nil" }()
		if (alTruthy(xarStrContainsP(c, "\n")) ||
			alTruthy(xarStrContainsP(th, "\n")) ||
			alTruthy(xarStrContainsP(el, "\n"))) {
			return xarGoRenderIife(expr, env, stbl)
		} else {
			return alCat("func() any { if ", c, " { return ", th, " }; return ", el, " }()")
		}
	} else if ((alEqual(hn, "at") || alEqual(hn, "char-code-at") || alEqual(hn, "byte")) && (n == 2)) {
		return alCat("alAt(", xarGoRenderExpr(alHead(args), env, stbl), ", ", xarGoRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if ((alEqual(hn, "vec-ref") ||
			alEqual(hn, "i64-vec-ref") ||
			alEqual(hn, "f32-vec-ref") ||
			alEqual(hn, "i32-vec-ref") ||
			alEqual(hn, "u8-vec-ref")) &&
		(n == 2)) {
		return alCat("alVecRef(", xarGoRenderExpr(alHead(args), env, stbl), ", ", xarGoRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-get", "get")) && (n == 2)) {
		return alCat("alGet(", xarGoRenderExpr(alHead(args), env, stbl), ", ", xarGoRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n == 3)) {
		return alCat("alMapGetOr(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
		return alCat("alVecGetOr(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alEqual(hn, "list-head-or") && (n == 2)) {
		return alCat("alListHeadOr(", xarGoRenderExpr(alHead(args), env, stbl), ", ", xarGoRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-has", "has")) && (n == 2)) {
		return alCat("alHas(", xarGoRenderExpr(alHead(args), env, stbl), ", ", xarGoRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-put", "put")) && (n == 3)) {
		return alCat("alPut(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if (alTruthy(xarStrEq2(hn, "map-del", "del")) && (n == 2)) {
		return alCat("alDel(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if ((alEqual(hn, "slice") || alEqual(hn, "substring") || alEqual(hn, "sub")) && (n == 3)) {
		return alCat("alSub(", stringJoin(xarGoRenderExprList(args, env, stbl, nil), ", "), ")")
	} else if ((alEqual(hn, "string-length") ||
			alEqual(hn, "vec-len") ||
			alEqual(hn, "map-len") ||
			alEqual(hn, "length") ||
			alEqual(hn, "slice-len") ||
			alEqual(hn, "i64-vec-len") ||
			alEqual(hn, "f32-vec-len") ||
			alEqual(hn, "i32-vec-len") ||
			alEqual(hn, "u8-vec-len") ||
			alEqual(hn, "len")) &&
		(n == 1)) {
		return alCat("alLen(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if alTruthy(xarStrEq2(hn, "string-append", "cat")) {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		if (vals == nil) {
			return "\"\""
		} else if (alTail(vals) == nil) {
			return alHead(vals)
		} else {
			return alCat("alCat(", stringJoin(vals, ", "), ")")
		}
	} else if (alEqual(hn, "str") && (n == 1)) {
		return alCat("alStr(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if (alTruthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
		return alCat("alSym(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "int") && (n == 1)) {
		return alCat("alInt(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "cons") && (n == 2)) {
		return alCat("alCons(", xarGoRenderExpr(alHead(args), env, stbl), ", ", xarGoRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alEqual(hn, "car") && (n == 1)) {
		return alCat("alHead(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "cdr") && (n == 1)) {
		return alCat("alTail(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if (alEqual(hn, "cadr") && (n == 1)) {
		return alCat("alHead(alTail(", xarGoRenderExpr(alHead(args), env, stbl), "))")
	} else if (alEqual(hn, "cddr") && (n == 1)) {
		return alCat("alTail(alTail(", xarGoRenderExpr(alHead(args), env, stbl), "))")
	} else if (alEqual(hn, "list") && (n == 0)) {
		return "nil"
	} else if alTruthy(xarStrEq2(hn, "list", "vec")) {
		return xarFmtDelim("[]any{", "}", xarGoRenderExprList(args, env, stbl, nil), "\t", true, 96)
	} else if (alEqual(hn, "make-map") && (n == 0)) {
		return "map[any]any{}"
	} else if alEqual(hn, "map") {
		return xarGoRenderMapExpr(args, env, stbl)
	} else if (alEqual(hn, "funcall") && (n >= 1)) {
		f := xarGoWrapRecv(xarGoRenderExpr(alHead(args), env, stbl))
		restVals := xarGoRenderExprList(alTail(args), env, stbl, nil)
		return alCat(f, "(", stringJoin(restVals, ", "), ")")
	} else if (alEqual(hn, "apply") && (n == 2)) {
		return alCat("alApply(", xarGoRenderExpr(alHead(args), env, stbl), ", ", xarGoRenderExpr(alHead(alTail(args)), env, stbl), ")")
	} else if (alEqual(hn, "future") && (n >= 1)) {
		bstr := xarGoRenderStmts(args, "ret", 1, env, stbl, nil, nil)
		return alCat("alFuture(func() any {\n", bstr, "})")
	} else if (alEqual(hn, "force") && (n == 1)) {
		return alCat("alForce(", xarGoRenderExpr(alHead(args), env, stbl), ")")
	} else if alEqual(hn, "values") {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		if (vals == nil) {
			return "nil"
		} else if (alTail(vals) == nil) {
			return alHead(vals)
		} else {
			return alCat("alValues(", stringJoin(vals, ", "), ")")
		}
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			return xarGoRenderLambdaExpr(alHead(args), alTail(args), env, stbl)
		} else {
			return xarGoRenderLambdaExpr(nil, nil, env, stbl)
		}
	} else if alEqual(hn, "catch-return") {
		bstr := xarGoRenderStmts(func() any { if (args == nil) { return []any{nil} }; return args }(), "ret", 1, env, stbl, nil, nil)
		return alCat("alCatchReturn(func() any {\n", bstr, "})")
	} else if alEqual(hn, "return-val") {
		return alCat("alReturnVal(", func() any { if (args == nil) { return "nil" }; return xarGoRenderExpr(alHead(args), env, stbl) }(), ")")
	} else if alEqual(hn, "error") {
		vals := xarGoRenderExprList(args, env, stbl, nil)
		return alCat("func() any { panic(", alListHeadOr(vals, "\"error\""), ") }()")
	} else if (alEqual(hn, "let") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "while")) {
		return xarGoRenderIife(expr, env, stbl)
	} else if alTruthy(xarAdtCtorHeadP(hn, env, stbl)) {
		return xarGoRenderAdtLit(hn, args, env, stbl)
	} else {
		fn := xarGoEnvLookup(hn, env, stbl)
		vals := xarGoRenderExprList(args, env, stbl, nil)
		return xarFmtDelim(alCat(fn, "("), ")", vals, "\t", true, 96)
	}
}

// Render any Alien expression in value position to a Go expression string, handling atoms, zero-field ADTs, vectors, and calls.
func xarGoRenderExpr(expr any, env any, stbl any) any {
	if (expr == nil) {
		return "nil"
	} else if alEq(expr, true) {
		return "true"
	} else if numberp(expr) {
		return xarGoIntLit(expr)
	} else if f64p(expr) {
		return xarGoF64Lit(expr)
	} else if stringp(expr) {
		return xarGoEscapeStr(expr)
	} else if symbolp(expr) {
		if ((alGet(xarEnvRmap(env), alStr(expr)) == nil) && alTruthy(xarAdtZeroFieldInP(expr, env, stbl))) {
			return alCat(xarGoLookupPascal(alStr(expr), env, stbl, xarEnvKw(env)), "{}")
		} else {
			return xarGoEnvLookup(alStr(expr), env, stbl)
		}
	} else if vecp(expr) {
		return xarFmtDelim("[]any{", "}", xarGoRenderExprList(xarVecToList(expr), env, stbl, nil), "\t", true, 96)
	} else if pairp(expr) {
		hd := alHead(expr)
		if symbolp(hd) {
			return xarGoRenderBuiltinExpr(expr, env, stbl)
		} else {
			fn := xarGoWrapRecv(xarGoRenderExpr(hd, env, stbl))
			vals := xarGoRenderExprList(alTail(expr), env, stbl, nil)
			return xarFmtDelim(alCat(fn, "("), ")", vals, "\t", true, 96)
		}
	} else {
		return "nil"
	}
}

// Compile an `(or p1 p2 ...)` match pattern into a parenthesized Go `||` disjunction of sub-pattern predicates.
func xarGoPatOr(pats any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		if (acc == nil) {
			return "false"
		} else {
			return alCat("(", stringJoin(reverse(acc), " || "), ")")
		}
	} else {
		return xarGoPatOr(alTail(pats), scrut, env, stbl, alCons(xarGoPatCond(alHead(pats), scrut, env, stbl), acc))
	}
}

// Compile a fixed-length `(list ...)` match pattern into nested Go `alIsPair`/`alHead`/`alTail` checks ending in `== nil`.
func xarGoPatList(pats any, scrut any, env any, stbl any) any {
	if (pats == nil) {
		return alCat("(", scrut, " == nil)")
	} else {
		c0 := xarGoPatCond(alHead(pats), alCat("alHead(", scrut, ")"), env, stbl)
		c1 := xarGoPatList(alTail(pats), alCat("alTail(", scrut, ")"), env, stbl)
		parts := func() any { if alEqual(c0, "true") { return []any{alCat("alIsPair(", scrut, ")"), c1} }; return []any{alCat("alIsPair(", scrut, ")"), c0, c1} }()
		return xarFmtBinChain(parts, "&&", "\t", 96)
	}
}

// Compile a `(vec ...)` match pattern into a Go `alIsVec` + length check conjoined with indexed element predicates.
func xarGoPatVec(pats any, idx any, n any, scrut any, env any, stbl any, acc any) any {
	if (pats == nil) {
		hdr := alCat("alIsVec(", scrut, ") && (alLen(", scrut, ") == ", alStr(n), ")")
		return alCat("(", stringJoin(alCons(hdr, reverse(acc)), " && "), ")")
	} else {
		return xarGoPatVec(alTail(pats), alWrap((idx + 1)), n, scrut, env, stbl, alCons(xarGoPatCond(alHead(pats), alCat("alAt(", scrut, ", ", alStr(idx), ")"), env, stbl), acc))
	}
}

// Compile struct or ADT pattern sub-patterns into type-asserted Go field predicates, eliding trivially true wildcards.
func xarGoPatStructFields(sname any, fields any, args any, scrut any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		f := xarGoFieldName(alStr(alHead(fields)), xarGoStblKw(stbl))
		sub := xarGoPatCond(alHead(args), alCat(scrut, ".(", sname, ").", f), env, stbl)
		return xarGoPatStructFields(sname, alTail(fields), alTail(args), scrut, env, stbl, func() any { if alEqual(sub, "true") { return acc }; return alCons(sub, acc) }())
	}
}

// Compile a struct or ADT variant pattern into a zero-import Go type-assertion check conjoined with any non-trivial field predicates.
func xarGoPatStruct(hn any, fields any, args any, scrut any, env any, stbl any) any {
	kw := xarGoStblKw(stbl)
	sname := xarGoLookupPascal(hn, env, stbl, kw)
	hdr := alCat("func() bool { _, ok := ", scrut, ".(", sname, "); return ok }()")
	subs := xarGoPatStructFields(sname, fields, args, scrut, env, stbl, nil)
	if (subs == nil) {
		return hdr
	} else {
		return alCat("(", stringJoin(alCons(hdr, subs), " && "), ")")
	}
}

// Compile a quoted literal pattern into a Go `==` test for scalars/symbols or `alEqual` for compound values.
func xarGoPatQuoteEq(q any, scrut any) any {
	if (q == nil) {
		return alCat("(", scrut, " == nil)")
	} else if alEq(q, true) {
		return alCat("(", scrut, " == true)")
	} else if (numberp(q) || alTruthy(xarFiniteF64P(q)) || stringp(q) || symbolp(q)) {
		return alCat("(", scrut, " == ", xarGoRenderQuote(q), ")")
	} else {
		return alCat("alEqual(", scrut, ", ", xarGoRenderQuote(q), ")")
	}
}

// Compile a single Alien `match` pattern into a Go boolean predicate expression over the scrutinee.
func xarGoPatCond(pat any, scrut any, env any, stbl any) any {
	if (pat == nil) {
		return alCat("(", scrut, " == nil)")
	} else if alEq(pat, true) {
		return alCat("(", scrut, " == true)")
	} else if numberp(pat) {
		return alCat("(", scrut, " == ", xarGoIntLit(pat), ")")
	} else if f64p(pat) {
		if alTruthy(xarFiniteF64P(pat)) {
			return alCat("(", scrut, " == ", xarGoF64Lit(pat), ")")
		} else {
			return alCat("alEqual(", scrut, ", ", xarGoF64Lit(pat), ")")
		}
	} else if stringp(pat) {
		return alCat("(", scrut, " == ", xarGoEscapeStr(pat), ")")
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "nil") {
			return alCat("(", scrut, " == nil)")
		} else if alEqual(nm, "t") {
			return alCat("(", scrut, " == true)")
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			return xarGoPatStruct(nm, nil, nil, scrut, env, stbl)
		} else {
			return "true"
		}
	} else if (!pairp(pat)) {
		return "true"
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		return xarGoPatQuoteEq(alHead(alTail(pat)), scrut)
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return alCat("alEqual(", scrut, ", ", xarGoRenderQuote(pat), ")")
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return xarGoPatOr(args, scrut, env, stbl, nil)
		} else if alEqual(hn, "cons") {
			if (xarProperListLen(args) == 2) {
				return alCat("(alIsPair(", scrut, ") && ", xarGoPatCond(alHead(args), alCat("alHead(", scrut, ")"), env, stbl), " && ", xarGoPatCond(alHead(alTail(args)), alCat("alTail(", scrut, ")"), env, stbl), ")")
			} else {
				return "false"
			}
		} else if alEqual(hn, "list") {
			return xarGoPatList(args, scrut, env, stbl)
		} else if alEqual(hn, "vec") {
			return xarGoPatVec(args, 0, xarProperListLen(args), scrut, env, stbl, nil)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			return xarGoPatStruct(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl)
		} else {
			return "false"
		}
	} else {
		return "false"
	}
}

// Collect pattern variable bindings from a `(list ...)` pattern by walking nested `alHead`/`alTail` accessors.
func xarGoPatCollectListBinds(pats any, access any, env any, stbl any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xarGoPatCollectListBinds(alTail(pats), alCat("alTail(", access, ")"), env, stbl, xarGoPatCollectBinds(alHead(pats), alCat("alHead(", access, ")"), env, stbl, acc))
	}
}

// Collect pattern variable bindings from a `(vec ...)` pattern using indexed `alAt(scrut, i)` accessors.
func xarGoPatCollectVecBinds(pats any, idx any, access any, env any, stbl any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xarGoPatCollectVecBinds(alTail(pats), alWrap((idx + 1)), access, env, stbl, xarGoPatCollectBinds(alHead(pats), alCat("alAt(", access, ", ", alStr(idx), ")"), env, stbl, acc))
	}
}

// Collect pattern variable bindings from struct or ADT pattern fields via Go type-asserted field selectors.
func xarGoPatCollectStructBinds(sname any, fields any, args any, access any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return acc
	} else {
		f := xarGoFieldName(alStr(alHead(fields)), xarGoStblKw(stbl))
		facc := alCat(access, ".(", sname, ").", f)
		return xarGoPatCollectStructBinds(sname, alTail(fields), alTail(args), access, env, stbl, xarGoPatCollectBinds(alHead(args), facc, env, stbl, acc))
	}
}

// Walk a `match` pattern and accumulate `(var . access-expr)` pairs for every non-wildcard pattern variable.
func xarGoPatCollectBinds(pat any, access any, env any, stbl any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		nm := alStr(pat)
		if (alEqual(nm, "_") ||
			alEqual(nm, "nil") ||
			alEqual(nm, "t") ||
			alTruthy(xarAdtZeroFieldInP(pat, env, stbl))) {
			return acc
		} else {
			return alCons(alCons(pat, access), acc)
		}
	} else if (!pairp(pat)) {
		return acc
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) ||
			alEq(alHead(pat), alSym("__xa_vec_lit")) ||
			alEq(alHead(pat), alSym("or")))) {
		return acc
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if (alEqual(hn, "cons") && (xarProperListLen(args) == 2)) {
			return xarGoPatCollectBinds(alHead(alTail(args)), alCat("alTail(", access, ")"), env, stbl, xarGoPatCollectBinds(alHead(args), alCat("alHead(", access, ")"), env, stbl, acc))
		} else if alEqual(hn, "list") {
			return xarGoPatCollectListBinds(args, access, env, stbl, acc)
		} else if alEqual(hn, "vec") {
			return xarGoPatCollectVecBinds(args, 0, access, env, stbl, acc)
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			sname := xarGoLookupPascal(hn, env, stbl, xarGoStblKw(stbl))
			return xarGoPatCollectStructBinds(sname, xarStblGetFieldsIn(hn, env, stbl), args, access, env, stbl, acc)
		} else {
			return acc
		}
	} else {
		return acc
	}
}

// Collect struct sub-field predicates directly from a bound typed variable SV instead of repeating type assertions.
func xarGoPatStructFieldsDirect(fields any, args any, sv any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		f := xarGoFieldName(alStr(alHead(fields)), xarGoStblKw(stbl))
		sub := xarGoPatCond(alHead(args), alCat(sv, ".", f), env, stbl)
		return xarGoPatStructFieldsDirect(alTail(fields), alTail(args), sv, env, stbl, func() any { if alEqual(sub, "true") { return acc }; return alCons(sub, acc) }())
	}
}

// Collect pattern variable bindings directly from a bound typed variable SV instead of repeating type assertions.
func xarGoPatCollectStructBindsDirect(fields any, args any, sv any, env any, stbl any, acc any) any {
	if ((fields == nil) || (args == nil)) {
		return acc
	} else {
		f := xarGoFieldName(alStr(alHead(fields)), xarGoStblKw(stbl))
		facc := alCat(sv, ".", f)
		return xarGoPatCollectStructBindsDirect(alTail(fields), alTail(args), sv, env, stbl, xarGoPatCollectBinds(alHead(args), facc, env, stbl, acc))
	}
}

// Detect whether PAT is a direct struct or ADT variant pattern, returning `(values t sname fields pargs)`.
func xarGoMatchStructPatInfo(pat any, env any, stbl any) any {
	kw := xarGoStblKw(stbl)
	if (symbolp(pat) && alTruthy(xarAdtZeroFieldInP(pat, env, stbl))) {
		return alValues(true, xarGoLookupPascal(alStr(pat), env, stbl, kw), nil, nil)
	} else if (pairp(pat) && symbolp(alHead(pat)) && alTruthy(xarStblHasInP(alStr(alHead(pat)), env, stbl))) {
		hn := alStr(alHead(pat))
		return alValues(true, xarGoLookupPascal(hn, env, stbl, kw), xarStblGetFieldsIn(hn, env, stbl), alTail(pat))
	} else {
		return alValues(nil, nil, nil, nil)
	}
}

// Emit Go `:=` (or `_ =`) binding statements for collected pattern variables and return the extended lexical scope.
func xarGoEmitPatBinds(bnds any, lvl any, env any, acc any) (any, any) {
	if (bnds == nil) {
		return env, bytesConcat(reverse(acc))
	} else {
		sym := alHead(alHead(bnds))
		aexpr := alTail(alHead(bnds))
		pad := xarGoIndent(lvl)
		a2 := xarIndentCont(aexpr, pad)
		nm, env2 := xarGoEnvAllocWild(sym, env)
		line := func() any { if alEqual(nm, "_") { return alCat(pad, "_ = ", a2, "\n") }; return alCat(pad, nm, " := ", a2, "\n") }()
		return xarGoEmitPatBinds(alTail(bnds), lvl, env2, alCons(line, acc))
	}
}

// Pair bound pattern variable names with their accessor expressions to build a Go guard closure's parameter and argument lists.
func xarGoGuardBindParts(bnds any, env2 any, accP any, accA any) (any, any) {
	if (bnds == nil) {
		return reverse(accP), reverse(accA)
	} else {
		b := alHead(bnds)
		nm := xarGoEnvLookup(alStr(alHead(b)), env2, nil)
		ax := alTail(b)
		return xarGoGuardBindParts(alTail(bnds), env2, alCons(alCat(nm, " any"), accP), alCons(ax, accA))
	}
}

// Render a `:when` match guard in Go, wrapping it in a readable `func(...) bool` closure when pattern variables are in scope.
func xarGoRenderGuardWithBinds(guard any, bnds any, env2 any, stbl any) any {
	gstr := xarGoRenderCond(guard, env2, stbl)
	if (bnds == nil) {
		return gstr
	} else {
		ps, as := xarGoGuardBindParts(bnds, env2, nil, nil)
		psS := stringJoin(ps, ", ")
		asS := stringJoin(as, ", ")
		inline := alCat("func(", psS, ") bool { return ", gstr, " }(", asS, ")")
		if ((alLen(inline) <= 88) && (stringFind(inline, "\n", 0) < 0)) {
			return inline
		} else {
			return alCat("func(", psS, ") bool {\n\treturn ", xarIndentCont(gstr, "\t"), "\n}(", asS, ")")
		}
	}
}

// Emit sequential return-mode Go `if` blocks for Alien `match` clauses using native `if v, ok := scrut.(T); ok` checks.
func xarGoRenderRetMatchClauses(scrut any, clauses any, lvl any, env any, stbl any, isAdt any, multiRet any, acc any) any {
	if (clauses == nil) {
		return bytesConcat(reverse(alCons(xarGoEmitRetStr("nil", "ret", lvl, multiRet), acc)))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			isWild := alOr(
				alEq(pat, alSym("_")),
				func() any {
					return alAnd(isAdt, func() any { return alEq(pat, true) })
				},
			)
			pad := xarGoIndent(lvl)
			pad1 := xarGoIndent(alWrap((lvl + 1)))
			isSp, sname, fields, pargs := func() any { if alTruthy(isWild) { return alValues(nil, nil, nil, nil) }; return xarGoMatchStructPatInfo(pat, env, stbl) }()
			if alTruthy(isSp) {
				sv, envS := xarGoEnvAlloc(alSym("__xar_v"), env)
				subConds := xarGoPatStructFieldsDirect(fields, pargs, sv, env, stbl, nil)
				bnds := reverse(xarGoPatCollectStructBindsDirect(fields, pargs, sv, env, stbl, nil))
				if ((subConds == nil) && (bnds == nil)) {
					inner := func() any {
						if alTruthy(hasG) {
							gstr := xarIndentCont(xarGoRenderCond(guard, env, stbl), pad1)
							bstr := xarGoRenderStmts(body, "ret", alWrap((lvl + 2)), env, stbl, multiRet, nil)
							return alCat(pad1, "if ", gstr, " {\n", bstr, pad1, "}\n")
						} else {
							return xarGoRenderStmts(body, "ret", alWrap((lvl + 1)), env, stbl, multiRet, nil)
						}
					}()
					blk := alCat(pad, "if _, ok := ", scrut, ".(", sname, "); ok {\n", inner, pad, "}\n")
					return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, alCons(blk, acc))
				} else if (subConds == nil) {
					env2, bndS := xarGoEmitPatBinds(bnds, alWrap((lvl + 1)), envS, nil)
					inner := func() any {
						if alTruthy(hasG) {
							gstr := xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1)
							bstr := xarGoRenderStmts(body, "ret", alWrap((lvl + 2)), env2, stbl, multiRet, nil)
							return alCat(bndS, pad1, "if ", gstr, " {\n", bstr, pad1, "}\n")
						} else {
							return alCat(bndS, xarGoRenderStmts(body, "ret", alWrap((lvl + 1)), env2, stbl, multiRet, nil))
						}
					}()
					blk := alCat(pad, "if ", sv, ", ok := ", scrut, ".(", sname, "); ok {\n", inner, pad, "}\n")
					return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, alCons(blk, acc))
				} else {
					subC := func() any { if (alTail(subConds) == nil) { return alHead(subConds) }; return xarFmtBinChain(subConds, "&&", "\t", 92) }()
					svUsed := alOr((!(bnds == nil)), func() any { return xarStrContainsP(subC, sv) })
					svLhs := func() any { if alTruthy(svUsed) { return sv }; return "_" }()
					pad2 := xarGoIndent(alWrap((lvl + 2)))
					env2, bndS := xarGoEmitPatBinds(bnds, alWrap((lvl + 2)), envS, nil)
					inner2 := func() any {
						if alTruthy(hasG) {
							gstr := xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad2)
							bstr := xarGoRenderStmts(body, "ret", alWrap((lvl + 3)), env2, stbl, multiRet, nil)
							return alCat(bndS, pad2, "if ", gstr, " {\n", bstr, pad2, "}\n")
						} else {
							return alCat(bndS, xarGoRenderStmts(body, "ret", alWrap((lvl + 2)), env2, stbl, multiRet, nil))
						}
					}()
					blk := alCat(pad, "if ", svLhs, ", ok := ", scrut, ".(", sname, "); ok {\n", pad1, "if ", xarIndentCont(subC, pad1), " {\n", inner2, pad1, "}\n", pad, "}\n")
					return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, alCons(blk, acc))
				}
			} else {
				condBase := func() any { if alTruthy(isWild) { return "true" }; return xarGoPatCond(pat, scrut, env, stbl) }()
				baseTrue := alEqual(condBase, "true")
				isElse := alAnd((!alTruthy(hasG)), func() any { return baseTrue })
				bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarGoPatCollectBinds(pat, scrut, env, stbl, nil)) }()
				if alTruthy(isElse) {
					env2, bs0 := xarGoEmitPatBinds(bnds, lvl, env, nil)
					b0 := xarGoRenderStmts(body, "ret", lvl, env2, stbl, multiRet, nil)
					return bytesConcat(reverse(alCons(b0, alCons(bs0, acc))))
				} else if (alTruthy(baseTrue) && alTruthy(hasG)) {
					if (bnds == nil) {
						gstr := xarIndentCont(xarGoRenderCond(guard, env, stbl), pad)
						bstr := xarGoRenderStmts(body, "ret", alWrap((lvl + 1)), env, stbl, multiRet, nil)
						blk := alCat(pad, "if ", gstr, " {\n", bstr, pad, "}\n")
						return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, alCons(blk, acc))
					} else {
						env2, bndS := xarGoEmitPatBinds(bnds, alWrap((lvl + 1)), env, nil)
						gstr := xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1)
						bstr := xarGoRenderStmts(body, "ret", alWrap((lvl + 2)), env2, stbl, multiRet, nil)
						blk := alCat(pad, "{\n", bndS, pad1, "if ", gstr, " {\n", bstr, pad1, "}\n", pad, "}\n")
						return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, alCons(blk, acc))
					}
				} else {
					env2, bndS := xarGoEmitPatBinds(bnds, alWrap((lvl + 1)), env, nil)
					inner := func() any {
						if alTruthy(hasG) {
							gstr := xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1)
							bstr := xarGoRenderStmts(body, "ret", alWrap((lvl + 2)), env2, stbl, multiRet, nil)
							return alCat(bndS, pad1, "if ", gstr, " {\n", bstr, pad1, "}\n")
						} else {
							return alCat(bndS, xarGoRenderStmts(body, "ret", alWrap((lvl + 1)), env2, stbl, multiRet, nil))
						}
					}()
					blk := alCat(pad, "if ", xarIndentCont(condBase, pad), " {\n", inner, pad, "}\n")
					return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, alCons(blk, acc))
				}
			}
		}
	}
}

// Emit an `if` / `else if` / `else` chain (or sequential `if` blocks in return mode) for Alien `match` clauses.
func xarGoRenderMatchClauses(scrut any, clauses any, mode any, lvl any, env any, stbl any, first any, isAdt any, multiRet any, acc any) any {
	if (alTruthy(first) && (acc == nil) && (!(alEqual(mode, "void")))) {
		return xarGoRenderRetMatchClauses(scrut, clauses, lvl, env, stbl, isAdt, multiRet, nil)
	} else if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarGoIndent(lvl)
			retNil := func() any { if alTruthy(first) { return xarGoEmitRetStr("nil", mode, lvl, multiRet) }; return alCat(pad, "} else {\n", xarGoEmitRetStr("nil", mode, alWrap((lvl + 1)), multiRet), pad, "}\n") }()
			return bytesConcat(reverse(alCons(retNil, acc)))
		} else {
			cls := func() any { if (!alTruthy(first)) { return alCons(alCat(xarGoIndent(lvl), "}\n"), acc) }; return acc }()
			return bytesConcat(reverse(cls))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarGoRenderMatchClauses(scrut, rem, mode, lvl, env, stbl, first, isAdt, multiRet, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			isWild := alOr(
				alEq(pat, alSym("_")),
				func() any {
					return alAnd(isAdt, func() any { return alEq(pat, true) })
				},
			)
			condBase := func() any { if alTruthy(isWild) { return "true" }; return xarGoPatCond(pat, scrut, env, stbl) }()
			baseTrue := alEqual(condBase, "true")
			isElse := alAnd((!alTruthy(hasG)), func() any { return baseTrue })
			pad := xarGoIndent(lvl)
			bnds := func() any { if alTruthy(isWild) { return nil }; return reverse(xarGoPatCollectBinds(pat, scrut, env, stbl, nil)) }()
			env2, bndS := xarGoEmitPatBinds(bnds, alWrap((lvl + 1)), env, nil)
			gstr := func() any { if alTruthy(hasG) { return xarGoRenderGuardWithBinds(guard, bnds, env2, stbl) }; return nil }()
			condS := func() any {
				if (!alTruthy(hasG)) {
					return condBase
				} else if alTruthy(baseTrue) {
					return gstr
				} else {
					return xarFmtBinChain([]any{condBase, gstr}, "&&", "\t", 92)
				}
			}()
			condI := xarIndentCont(condS, pad)
			bstr := xarGoRenderStmts(body, mode, alWrap((lvl + 1)), env2, stbl, multiRet, nil)
			if (alTruthy(first) && alTruthy(isElse)) {
				_e, bs0 := xarGoEmitPatBinds(bnds, lvl, env, nil)
				b0 := xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, nil)
				return bytesConcat(reverse(alCons(b0, alCons(bs0, acc))))
			} else {
				hdr := func() any {
					if alTruthy(first) {
						return alCat(pad, "if ", condI, " {\n")
					} else if alTruthy(isElse) {
						return alCat(pad, "} else {\n")
					} else {
						return alCat(pad, "} else if ", condI, " {\n")
					}
				}()
				if alTruthy(isElse) {
					return bytesConcat(reverse(alCons(alCat(pad, "}\n"), alCons(bstr, alCons(bndS, alCons(hdr, acc))))))
				} else {
					return xarGoRenderMatchClauses(scrut, rem, mode, lvl, env, stbl, nil, isAdt, multiRet, alCons(bstr, alCons(bndS, alCons(hdr, acc))))
				}
			}
		}
	}
}

// True when S is a simple call expression safe as a bare void Go statement (no leading parens/ops).
func xarGoCallStmtP(s any) any {
	n := alLen(s)
	return alAnd(
		(n >= 3),
		func() any {
			return alAnd(
				(alAt(s, alWrap((n - 1))) == 41),
				func() any {
					return alAnd(
						func() any {
							c0 := alAt(s, 0)
							return (((c0 >= 97) && (c0 <= 122)) || ((c0 >= 65) && (c0 <= 90)) || (c0 == 95))
						}(),
						func() any {
							return func() any {
								p := stringFind(s, "(", 0)
								return ((p > 0) && (!(alTruthy(xarStrContainsP(alSub(s, 0, p), " ")))))
							}()
						},
					)
				},
			)
		},
	)
}

// Emit a rendered Go expression as a `return` statement in return mode or a bare call / `_ =` statement in void mode.
func xarGoEmitRetStr(s any, mode any, lvl any, _multiRet any) any {
	pad := xarGoIndent(lvl)
	s2 := xarIndentCont(s, pad)
	if alEqual(mode, "void") {
		if alTruthy(xarGoCallStmtP(s)) {
			return alCat(pad, s2, "\n")
		} else {
			return alCat(pad, "_ = ", s2, "\n")
		}
	} else {
		return alCat(pad, "return ", s2, "\n")
	}
}

// Emit a fallback `return nil` statement for empty return-mode blocks, or empty text in void mode.
func xarGoEmitPass(mode any, lvl any, multiRet any) any {
	if alEqual(mode, "void") {
		return ""
	} else {
		return xarGoEmitRetStr("nil", mode, lvl, multiRet)
	}
}

// Format a single Go local binding as `_ =`, typed `var`, or short `:=` declaration with optional `// !unique` marker.
func xarGoEmitLetLine(nm any, rstr any, tyS any, isU any, pad any) any {
	r2 := xarIndentCont(rstr, pad)
	ucmt := func() any { if alTruthy(isU) { return " // !unique" }; return "" }()
	if alEqual(nm, "_") {
		return alCat(pad, "_ = ", r2, ucmt, "\n")
	} else if (!(tyS == nil)) {
		return alCat(pad, "var ", nm, " ", tyS, " = ", r2, ucmt, "\n")
	} else {
		return alCat(pad, nm, " := ", r2, ucmt, "\n")
	}
}

// Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh Go names for the LHS bindings.
func xarGoLetPrepLoop(bnds any, outerEnv any, env any, stbl any, acc any) (any, any) {
	if (bnds == nil) {
		return reverse(acc), env
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr := xarGoRenderExpr(rhs, outerEnv, stbl)
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		nm, env2 := xarGoEnvAllocWild(sym, env)
		tyS := func() any { if alTruthy(hasTy) { return xarGoRenderType(ty, xarEnvKw(env), outerEnv, stbl) }; return nil }()
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		return xarGoLetPrepLoop(alTail(bnds), outerEnv, env2, stbl, alCons([]any{nm, rstr, tyS, isU}, acc))
	}
}

// Emit prepared `let`/`par-let` variable declarations at the requested Go indentation level.
func xarGoEmitLetBnds(pbnds any, lvl any, acc any) any {
	if (pbnds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		b := alHead(pbnds)
		line := xarGoEmitLetLine(alAt(b, 0), alAt(b, 1), alAt(b, 2), alAt(b, 3), xarGoIndent(lvl))
		return xarGoEmitLetBnds(alTail(pbnds), lvl, alCons(line, acc))
	}
}

// Emit sequential `let*` bindings in Go, extending the lexical scope after each binding so later RHS forms see earlier names.
func xarGoLetstarEmitLoop(bnds any, lvl any, env any, stbl any, acc any) (any, any) {
	if (bnds == nil) {
		return env, bytesConcat(reverse(acc))
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr := xarGoRenderExpr(rhs, env, stbl)
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		tyS := func() any { if alTruthy(hasTy) { return xarGoRenderType(ty, xarEnvKw(env), env, stbl) }; return nil }()
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		nm, env2 := xarGoEnvAllocWild(sym, env)
		line := xarGoEmitLetLine(nm, rstr, tyS, isU, xarGoIndent(lvl))
		return xarGoLetstarEmitLoop(alTail(bnds), lvl, env2, stbl, alCons(line, acc))
	}
}

// Allocate Go target variable names for `mv-let`/`bind` and track whether at least one non-blank variable requires `:=`.
func xarGoMvletBindLoop(vars any, env any, acc any, hasNonwild any) (any, any, any) {
	if (vars == nil) {
		return reverse(acc), env, hasNonwild
	} else {
		sym, _ht, _ty := xarSplitLetLhs(alHead(vars))
		nm, env2 := xarGoEnvAllocWild(sym, env)
		return xarGoMvletBindLoop(alTail(vars), env2, alCons(nm, acc), alOr(hasNonwild, func() any { return (!(alEqual(nm, "_"))) }))
	}
}

// Emit a Go multi-value destructuring assignment for `mv-let`/`bind`, unpacking direct `(values ...)` producers cleanly.
func xarGoEmitMvlet(vars any, prod any, lvl any, env any, stbl any) (any, any) {
	pad := xarGoIndent(lvl)
	if ((vars == nil) || (!alTruthy(xarProperListP(vars)))) {
		return env, xarGoEmitRetStr(xarGoRenderExpr(prod, env, stbl), "void", lvl, nil)
	} else {
		nms, env2, hasNw := xarGoMvletBindLoop(vars, env, nil, nil)
		op := func() any { if alTruthy(hasNw) { return " := " }; return " = " }()
		rhs := func() any {
			if (pairp(prod) &&
				symbolp(alHead(prod)) &&
				alEq(alHead(prod), alSym("values")) &&
				(xarProperListLen(alTail(prod)) == xarProperListLen(nms))) {
				return stringJoin(xarGoRenderExprList(alTail(prod), env, stbl, nil), ", ")
			} else {
				return xarGoRenderExpr(prod, env, stbl)
			}
		}()
		return env2, alCat(pad, stringJoin(nms, ", "), op, rhs, "\n")
	}
}

// Render nested `(if ...)` trees as flat Go `if` / `else if` / `else` chains, omitting empty `else` blocks in void mode.
func xarGoRenderIfChain(tst any, thn any, els any, mode any, lvl any, env any, stbl any, isFirst any, multiRet any, acc any) any {
	pad := xarGoIndent(lvl)
	cstr := xarIndentCont(xarGoRenderCond(tst, env, stbl), pad)
	hdr := alCat(pad, func() any { if alTruthy(isFirst) { return "if " }; return "} else if " }(), cstr, " {\n")
	thnS := xarGoRenderStmts([]any{thn}, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
	acc1 := alCons(thnS, alCons(hdr, acc))
	if (pairp(els) &&
		symbolp(alHead(els)) &&
		alEq(alHead(els), alSym("if")) &&
		(xarProperListLen(alTail(els)) >= 2)) {
		ea := alTail(els)
		et := alHead(ea)
		eth := alHead(alTail(ea))
		eel := func() any { if pairp(alTail(alTail(ea))) { return alHead(alTail(alTail(ea))) }; return nil }()
		return xarGoRenderIfChain(et, eth, eel, mode, lvl, env, stbl, nil, multiRet, acc1)
	} else if ((els == nil) && alEqual(mode, "void")) {
		return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc1)))
	} else {
		ehdr := alCat(pad, "} else {\n")
		elsS := xarGoRenderStmts([]any{els}, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
		return bytesConcat(reverse(alCons(alCat(pad, "}\n"), alCons(elsS, alCons(ehdr, acc1)))))
	}
}

// Render `(cond ...)` clauses as Go `if` / `else if` / `else` statements, preserving single-eval test-only clauses.
func xarGoRenderCondChain(clauses any, mode any, lvl any, env any, stbl any, isFirst any, multiRet any, acc any) any {
	if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarGoIndent(lvl)
			tail := func() any { if alTruthy(isFirst) { return xarGoEmitRetStr("nil", mode, lvl, multiRet) }; return alCat(pad, "} else {\n", xarGoEmitRetStr("nil", mode, alWrap((lvl + 1)), multiRet), pad, "}\n") }()
			return bytesConcat(reverse(alCons(tail, acc)))
		} else if alTruthy(isFirst) {
			return bytesConcat(reverse(acc))
		} else {
			return bytesConcat(reverse(alCons(alCat(xarGoIndent(lvl), "}\n"), acc)))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarGoRenderCondChain(rem, mode, lvl, env, stbl, isFirst, multiRet, acc)
		} else {
			tst := alHead(cl)
			noBody := (alTail(cl) == nil)
			body := func() any { if alTruthy(noBody) { return []any{tst} }; return alTail(cl) }()
			isElse := (alEq(tst, true) ||
				(pairp(tst) && alEq(alHead(tst), alSym("quote")) && alEq(alHead(alTail(tst)), true)))
			pad := xarGoIndent(lvl)
			if alTruthy(isElse) {
				if alTruthy(isFirst) {
					return bytesConcat(reverse(alCons(xarGoRenderStmts(body, mode, lvl, env, stbl, multiRet, nil), acc)))
				} else {
					hdr := alCat(pad, "} else {\n")
					bstr := xarGoRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
					return bytesConcat(reverse(alCons(alCat(pad, "}\n"), alCons(bstr, alCons(hdr, acc)))))
				}
			} else if alTruthy(noBody) {
				cv, env2 := xarGoEnvAlloc(alSym("__xar_cond"), env)
				tstr := xarIndentCont(xarGoRenderExpr(tst, env, stbl), pad)
				hdr := alCat(pad, func() any { if alTruthy(isFirst) { return "if " }; return "} else if " }(), cv, " := ", tstr, "; alTruthy(", cv, ") {\n")
				bstr := xarGoEmitRetStr(cv, mode, alWrap((lvl + 1)), multiRet)
				return xarGoRenderCondChain(rem, mode, lvl, env2, stbl, nil, multiRet, alCons(bstr, alCons(hdr, acc)))
			} else {
				cstr := xarIndentCont(xarGoRenderCond(tst, env, stbl), pad)
				hdr := alCat(pad, func() any { if alTruthy(isFirst) { return "if " }; return "} else if " }(), cstr, " {\n")
				bstr := xarGoRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
				return xarGoRenderCondChain(rem, mode, lvl, env, stbl, nil, multiRet, alCons(bstr, alCons(hdr, acc)))
			}
		}
	}
}

// Render a list of `(case ...)` datum keys as comma-separated Go `case` literal expressions.
func xarGoSwitchKeysList(ks any, acc any) any {
	if (ks == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarGoSwitchKeysList(alTail(ks), alCons(xarGoRenderQuote(alHead(ks)), acc))
	}
}

// Emit Go `switch` `case`/`default` arms, dropping unreachable clauses after the first `t`/`else` default and filling missing returns.
func xarGoRenderSwitchClauses(clauses any, mode any, lvl any, env any, stbl any, hasDef any, multiRet any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if ((!alTruthy(hasDef)) && (!(alEqual(mode, "void")))) { return alCons(alCat(xarGoIndent(lvl), "default:\n", xarGoEmitRetStr("nil", mode, alWrap((lvl + 1)), multiRet)), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarGoRenderSwitchClauses(rem, mode, lvl, env, stbl, hasDef, multiRet, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pad := xarGoIndent(lvl)
			keys := func() any { if alTruthy(isElse) { return nil }; return xarCaseKeys(kpat) }()
			if ((!alTruthy(isElse)) && (keys == nil)) {
				return xarGoRenderSwitchClauses(rem, mode, lvl, env, stbl, hasDef, multiRet, acc)
			} else if (alTruthy(isElse) && alTruthy(hasDef)) {
				return xarGoRenderSwitchClauses(nil, mode, lvl, env, stbl, hasDef, multiRet, acc)
			} else {
				lbl := func() any { if alTruthy(isElse) { return alCat(pad, "default:\n") }; return alCat(pad, "case ", xarGoSwitchKeysList(keys, nil), ":\n") }()
				bstr := xarGoRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, multiRet, nil)
				return xarGoRenderSwitchClauses(func() any { if alTruthy(isElse) { return nil }; return rem }(), mode, lvl, env, stbl, alOr(hasDef, func() any { return isElse }), multiRet, alCons(bstr, alCons(lbl, acc)))
			}
		}
	}
}

// Render `(case ...)` as a Go `switch`, binding the key to a local variable first so composite literals cannot collide with `{`.
func xarGoRenderCaseStmt(key any, clauses any, mode any, lvl any, env any, stbl any, multiRet any) any {
	pad := xarGoIndent(lvl)
	kstr := xarIndentCont(xarGoRenderExpr(key, env, stbl), pad)
	kv, env2 := xarGoEnvAlloc(alSym("__xar_case_k"), env)
	return alCat(pad, kv, " := ", kstr, "\n", pad, "switch ", kv, " {\n", xarGoRenderSwitchClauses(clauses, mode, lvl, env2, stbl, nil, multiRet, nil), pad, "}\n")
}

// Render `(match ...)` in Go by binding the scrutinee once and emitting the clause `if`/`else if` chain.
func xarGoRenderMatchStmt(scrut any, clauses any, mode any, lvl any, env any, stbl any, multiRet any) any {
	pad := xarGoIndent(lvl)
	sstr := xarIndentCont(xarGoRenderExpr(scrut, env, stbl), pad)
	isAdt := xarMatchAdtInP(clauses, env, stbl)
	mv, env2 := xarGoEnvAlloc(alSym("__xar_m"), env)
	return alCat(pad, mv, " := ", sstr, "\n", xarGoRenderMatchClauses(mv, clauses, mode, lvl, env2, stbl, true, isAdt, multiRet, nil))
}

// Render `(recv-match ...)` in Go using `alRecv()` or `alRecvTimeout(...)` with timeout and message-matching branches.
func xarGoRenderRecvMatchStmt(clauses any, mode any, lvl any, env any, stbl any, multiRet any) any {
	pcls, hasAfter, toE, abody := xarSplitRecvClauses(clauses, nil)
	pad := xarGoIndent(lvl)
	isAdt := xarMatchAdtInP(pcls, env, stbl)
	if (!alTruthy(hasAfter)) {
		mv, env2 := xarGoEnvAlloc(alSym("__xar_msg"), env)
		return alCat(pad, mv, " := alRecv() // recv-match\n", func() any { if (pcls == nil) { return xarGoEmitPass(mode, lvl, multiRet) }; return xarGoRenderMatchClauses(mv, pcls, mode, lvl, env2, stbl, true, isAdt, multiRet, nil) }())
	} else {
		msgv, env1 := xarGoEnvAlloc(alSym("__xar_msg"), env)
		mv, env2 := xarGoEnvAlloc(alSym("__xar_m"), env1)
		tstr := xarGoRenderExpr(toE, env, stbl)
		pad1 := xarGoIndent(alWrap((lvl + 1)))
		astr := xarGoRenderStmts(abody, mode, alWrap((lvl + 1)), env1, stbl, multiRet, nil)
		mstr := func() any { if (pcls == nil) { return xarGoEmitPass(mode, alWrap((lvl + 1)), multiRet) }; return xarGoRenderMatchClauses(mv, pcls, mode, alWrap((lvl + 1)), env2, stbl, true, isAdt, multiRet, nil) }()
		return alCat(pad, msgv, " := alRecvTimeout(", tstr, ") // recv-match\n", pad, "if ", msgv, " == nil {\n", astr, pad, "} else {\n", func() any { if (pcls == nil) { return "" }; return alCat(pad1, mv, " := alAt(", msgv, ", 1)\n") }(), mstr, pad, "}\n")
	}
}

// Render a sequence of Alien body forms into Go statements in either `ret` or `void` mode, handling all control and binding forms.
func xarGoRenderStmts(stmts any, mode any, lvl any, env any, stbl any, multiRet any, acc any) any {
	if (stmts == nil) {
		return bytesConcat(reverse(alCons(xarGoEmitPass(mode, lvl, multiRet), acc)))
	} else {
		cur := alHead(stmts)
		rem := alTail(stmts)
		if pairp(rem) {
			s1 := xarGoRenderStmts([]any{cur}, "void", lvl, env, stbl, nil, nil)
			return xarGoRenderStmts(rem, mode, lvl, env, stbl, multiRet, alCons(s1, acc))
		} else if (pairp(cur) && symbolp(alHead(cur))) {
			hn := alStr(alHead(cur))
			args := alTail(cur)
			if alEqual(hn, "progn") {
				if (args == nil) {
					return bytesConcat(reverse(alCons(xarGoEmitPass(mode, lvl, multiRet), acc)))
				} else {
					return xarGoRenderStmts(args, mode, lvl, env, stbl, multiRet, acc)
				}
			} else if alEqual(hn, "with-arena") {
				pad := xarGoIndent(lvl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				return bytesConcat(reverse(alCons(alCat(pad, "// with-arena\n", xarGoRenderStmts(cbody, mode, lvl, env, stbl, multiRet, nil)), acc)))
			} else if (alTruthy(xarStrEq2(hn, "let", "par-let")) && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				isPar := alEqual(hn, "par-let")
				pad := xarGoIndent(lvl)
				if (!alTruthy(xarProperListP(bnds))) {
					return xarGoRenderStmts(body, mode, lvl, env, stbl, multiRet, acc)
				} else {
					pbnds, env2 := xarGoLetPrepLoop(bnds, env, env, stbl, nil)
					cmt := func() any { if alTruthy(isPar) { return alCat(pad, "// par-let\n") }; return "" }()
					bstr := alCat(cmt, xarGoEmitLetBnds(pbnds, lvl, nil))
					return xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, alCons(bstr, acc))
				}
			} else if (alEqual(hn, "let*") && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				if (!alTruthy(xarProperListP(bnds))) {
					return xarGoRenderStmts(body, mode, lvl, env, stbl, multiRet, acc)
				} else {
					env2, bstr := xarGoLetstarEmitLoop(bnds, lvl, env, stbl, nil)
					return xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, alCons(bstr, acc))
				}
			} else if (alTruthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(alTail(args))) {
				vars := alHead(args)
				prod := alHead(alTail(args))
				body := func() any { if (alTail(alTail(args)) == nil) { return []any{nil} }; return alTail(alTail(args)) }()
				env2, bstr := xarGoEmitMvlet(vars, prod, lvl, env, stbl)
				return xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, alCons(bstr, acc))
			} else if alEqual(hn, "if") {
				n := xarProperListLen(args)
				if (n < 2) {
					return bytesConcat(reverse(alCons(xarGoEmitPass(mode, lvl, multiRet), acc)))
				} else {
					tst := alHead(args)
					thn := alHead(alTail(args))
					els := func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }()
					s := xarGoRenderIfChain(tst, thn, els, mode, lvl, env, stbl, true, multiRet, nil)
					return bytesConcat(reverse(alCons(s, acc)))
				}
			} else if alEqual(hn, "cond") {
				return bytesConcat(reverse(alCons(xarGoRenderCondChain(args, mode, lvl, env, stbl, true, multiRet, nil), acc)))
			} else if alEqual(hn, "->>") {
				return xarGoRenderStmts([]any{xarDesugarThread(args, env)}, mode, lvl, env, stbl, multiRet, acc)
			} else if (alEqual(hn, "case") && pairp(args)) {
				return bytesConcat(reverse(alCons(xarGoRenderCaseStmt(alHead(args), alTail(args), mode, lvl, env, stbl, multiRet), acc)))
			} else if (alEqual(hn, "match") && pairp(args)) {
				return bytesConcat(reverse(alCons(xarGoRenderMatchStmt(alHead(args), alTail(args), mode, lvl, env, stbl, multiRet), acc)))
			} else if (alEqual(hn, "recv-match") && pairp(args)) {
				return bytesConcat(reverse(alCons(xarGoRenderRecvMatchStmt(args, mode, lvl, env, stbl, multiRet), acc)))
			} else if alEqual(hn, "error") {
				pad := xarGoIndent(lvl)
				vals := xarGoRenderExprList(args, env, stbl, nil)
				argS := alListHeadOr(vals, "\"error\"")
				return bytesConcat(reverse(alCons(alCat(pad, "panic(", argS, ")\n"), acc)))
			} else if (alEqual(hn, "setq") && (xarProperListLen(args) == 2) && symbolp(alHead(args))) {
				pad := xarGoIndent(lvl)
				vnm := xarGoEnvLookup(alStr(alHead(args)), env, stbl)
				val := xarIndentCont(xarGoRenderExpr(alHead(alTail(args)), env, stbl), pad)
				asgn := alCat(pad, vnm, " = ", val, "\n")
				tail := func() any { if alEqual(mode, "void") { return "" }; return alCat(pad, "return ", vnm, "\n") }()
				return bytesConcat(reverse(alCons(alCat(asgn, tail), acc)))
			} else if (alEqual(hn, "while") && pairp(args)) {
				pad := xarGoIndent(lvl)
				cstr := xarIndentCont(xarGoRenderCond(alHead(args), env, stbl), pad)
				bstr := xarGoRenderStmts(alTail(args), "void", alWrap((lvl + 1)), env, stbl, nil, nil)
				loopS := alCat(pad, "for ", cstr, " {\n", bstr, pad, "}\n")
				tail := func() any { if alEqual(mode, "void") { return "" }; return xarGoEmitRetStr("nil", mode, lvl, multiRet) }()
				return bytesConcat(reverse(alCons(alCat(loopS, tail), acc)))
			} else if alEqual(hn, "catch-return") {
				pad := xarGoIndent(lvl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				bstr := xarGoRenderStmts(cbody, "ret", alWrap((lvl + 1)), env, stbl, nil, nil)
				call := alCat("alCatchReturn(func() any {\n", bstr, pad, "})")
				return bytesConcat(reverse(alCons(xarGoEmitRetStr(call, mode, lvl, multiRet), acc)))
			} else if alEqual(hn, "return-val") {
				pad := xarGoIndent(lvl)
				vstr := func() any { if (args == nil) { return "nil" }; return xarIndentCont(xarGoRenderExpr(alHead(args), env, stbl), pad) }()
				return bytesConcat(reverse(alCons(alCat(pad, "alReturnVal(", vstr, ")\n"), acc)))
			} else if alEqual(hn, "values") {
				vals := xarGoRenderExprList(args, env, stbl, nil)
				n := xarProperListLen(vals)
				pad := xarGoIndent(lvl)
				if alEqual(mode, "void") {
					return bytesConcat(reverse(alCons(alCat(pad, "_ = alValues(", xarIndentCont(stringJoin(vals, ", "), pad), ")\n"), acc)))
				} else if (n == 0) {
					return bytesConcat(reverse(alCons(alCat(pad, "return nil\n"), acc)))
				} else if (n == 1) {
					return bytesConcat(reverse(alCons(alCat(pad, "return ", xarIndentCont(alHead(vals), pad), "\n"), acc)))
				} else if alTruthy(multiRet) {
					return bytesConcat(reverse(alCons(alCat(pad, "return ", xarIndentCont(stringJoin(vals, ", "), pad), "\n"), acc)))
				} else {
					return bytesConcat(reverse(alCons(alCat(pad, "return alValues(", xarIndentCont(stringJoin(vals, ", "), pad), ")\n"), acc)))
				}
			} else {
				estr := xarGoRenderExpr(cur, env, stbl)
				return bytesConcat(reverse(alCons(xarGoEmitRetStr(estr, mode, lvl, multiRet), acc)))
			}
		} else {
			estr := xarGoRenderExpr(cur, env, stbl)
			return bytesConcat(reverse(alCons(xarGoEmitRetStr(estr, mode, lvl, multiRet), acc)))
		}
	}
}

// Bind function or lambda parameters into Go scope, collecting Go types, `&rest`/dotted variadic flags, refinements, and `!unique` notes.
func xarGoBindParamsLoop(ps any, env any, stbl any, accN any, accT any, accP any, accU any) any {
	kw := xarEnvKw(env)
	if (ps == nil) {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	} else if (pairp(ps) && symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		if pairp(alTail(ps)) {
			sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(alTail(ps)))
			nm, env2 := xarGoEnvAllocWild(sym, env)
			tys := func() any { if alTruthy(hasTy) { return xarGoRenderType(ty, kw, env, stbl) }; return "any" }()
			naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
			return alValues(reverse(alCons(nm, accN)), reverse(alCons(tys, accT)), true, reverse(naccP), reverse(accU), env2)
		} else {
			return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
		}
	} else if pairp(ps) {
		sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(ps))
		nm, env2 := xarGoEnvAllocWild(sym, env)
		tys := func() any { if alTruthy(hasTy) { return xarGoRenderType(ty, kw, env, stbl) }; return "any" }()
		naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
		naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
		return xarGoBindParamsLoop(alTail(ps), env2, stbl, alCons(nm, accN), alCons(tys, accT), naccP, naccU)
	} else if symbolp(ps) {
		nm, env2 := xarGoEnvAllocWild(ps, env)
		return alValues(reverse(alCons(nm, accN)), reverse(alCons("any", accT)), true, reverse(accP), reverse(accU), env2)
	} else {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	}
}

// Bind a parameter list in a fresh local used-set before merging top-level reservations so parameters shadow globals cleanly.
func xarGoBindParams(params any, env0 any, stbl any) (any, any, any, any, any, any) {
	topUsed := xarEnvUsed(env0)
	paramEnv0 := xarEnvWithUsed(env0, map[any]any{})
	pnames, ptypes, hasRest, preqs, uniqPs, env1Raw := xarGoBindParamsLoop(params, paramEnv0, stbl, nil, nil, nil, nil)
	env1 := xarEnvWithUsed(env1Raw, xarMergeUsedLoop(mapKeys(topUsed), xarEnvUsed(env1Raw)))
	return pnames, ptypes, hasRest, preqs, uniqPs, env1
}

// Format bound parameter names and Go types into a parameter list, emitting `...T` for variadic `&rest` parameters.
func xarGoFmtParams(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		isLast := (alTail(pnames) == nil)
		entry := func() any { if (alTruthy(hasRest) && alTruthy(isLast)) { return alCat(nm, " ...", ty) }; return alCat(nm, " ", ty) }()
		return xarGoFmtParams(alTail(pnames), alTail(ptypes), hasRest, alCons(entry, acc))
	}
}

// Emit `alAssert(..., kind)` statements for function `requires` preconditions or `ensures` postconditions in Go.
func xarGoRenderContractAsserts(exprs any, kind any, env any, stbl any, acc any) any {
	if (exprs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarGoRenderCond(alHead(exprs), env, stbl)
		line := alCat("\talAssert(", es, ", \"", kind, "\")\n")
		return xarGoRenderContractAsserts(alTail(exprs), kind, env, stbl, alCons(line, acc))
	}
}

// Emit Go `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
func xarGoRenderContractComments(exprs any, kind any, env any, stbl any, acc any) any {
	if (exprs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarSanitizeComment(xarGoRenderExpr(alHead(exprs), env, stbl), nil)
		line := alCat("\t// ", kind, ": ", es, "\n")
		return xarGoRenderContractComments(alTail(exprs), kind, env, stbl, alCons(line, acc))
	}
}

// Render a top-level or module `def`/`defun`/`def-`/`defmacro` as a Go `func` (with optional generic type params) or `var` constant.
func xarGoRenderDefunEnv(form any, kindTag any, env0 any, stbl any) any {
	_fnSym, fnRaw, tparams := xarSplitFnHdr(alHead(alTail(form)))
	params := alHead(alTail(alTail(form)))
	rest := alTail(alTail(alTail(form)))
	kw := xarEnvKw(env0)
	cm := xarEnvCurmod(env0)
	baseFn := xarGoSanitizeIdent(fnRaw, kw)
	fnName := func() any { if ((!(cm == nil)) && (!(alTruthy(xarGoSoleModP(cm, stbl))))) { return xarGoFixHead(alCat(xarGoModFlatPfx(cm, kw), "__", baseFn), kw) }; return baseFn }()
	modCtx := xarEnvToModCtx(env0)
	tvars, tpset := xarDisambigTparams(tparams, kw, true)
	tdecl := xarGoFmtTparamsDecl(tvars, nil)
	stblTp := xarStblWithTpset(stbl, tpset)
	if (!((params == nil) || pairp(params) || symbolp(params))) {
		return alCat("var ", fnName, " = ", xarGoRenderExpr(params, env0, stbl), "\n\n")
	} else {
		hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body := xarSplitDefunPartsEx(rest)
		retTyExpr, hasRpred, rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx) }; return alValues(nil, nil, nil) }()
		pnames, ptypes, hasRest, paramReqs, uniqPs, env1 := xarGoBindParams(params, env0, stblTp)
		reqs := xarAppendFast(paramReqs, reqs0)
		ens := func() any { if alTruthy(hasRpred) { return alCons(rpred, ens0) }; return ens0 }()
		inferredMv := func() any { if alTruthy(hasRet) { return 0 }; return xarGoBodyValuesArity(body) }()
		multiRet := alOr(
			alAnd(hasRet, func() any { return xarGoMultiRetTyP(retTyExpr) }),
			func() any {
				return (inferredMv >= 2)
			},
		)
		retAnn := func() any {
			if alTruthy(hasRet) {
				return xarGoRenderRetTypeTp(retTyExpr, kw, env1, stblTp, tpset)
			} else if (inferredMv >= 2) {
				return xarGoAnyTuple(inferredMv, nil)
			} else {
				return "any"
			}
		}()
		retSp := func() any { if (alLen(retAnn) == 0) { return "" }; return alCat(" ", retAnn) }()
		uniqAll := func() any { if (alTruthy(hasRet) && alTruthy(xarTyIsUniqueP(retTyExpr))) { return xarAppendFast(uniqPs, []any{alCat("-> ", alStr(retTyExpr))}) }; return uniqPs }()
		capS := func() any { if alTruthy(hasCap) { return xarFmtCapSpec(capSpec) }; return nil }()
		kindCmt := func() any {
			if alEqual(kindTag, "local") {
				return "// local\n"
			} else if alEqual(kindTag, "macro") {
				return "// macro\n"
			} else {
				return ""
			}
		}()
		capCmt := func() any { if (capS == nil) { return "" }; return alCat("// !caps: ", xarSanitizeComment(capS, nil), "\n") }()
		uniqCmt := func() any { if (uniqAll == nil) { return "" }; return alCat("// !unique: ", xarSanitizeComment(stringJoin(uniqAll, ", "), nil), "\n") }()
		decS := xarGoRenderContractComments(decs, "decreases", env1, stblTp, nil)
		reqS := xarGoRenderContractAsserts(reqs, "requires", env1, stblTp, nil)
		pstr := xarGoFmtParams(pnames, ptypes, hasRest, nil)
		bstr := func() any {
			if (ens == nil) {
				return xarGoRenderStmts(body, "ret", 1, env1, stblTp, multiRet, nil)
			} else if alTruthy(multiRet) {
				return alCat(xarGoRenderContractComments(ens, "ensures", env1, stblTp, nil), xarGoRenderStmts(body, "ret", 1, env1, stblTp, multiRet, nil))
			} else {
				resNm, envEns := xarGoEnvAlloc(alSym("result"), env1)
				resBind := func() any { if ((alTail(body) == nil) && (!alTruthy(xarGoCompoundFormP(alHead(body))))) { return alCat("\t", resNm, " := ", xarGoRenderExpr(alHead(body), env1, stblTp), "\n") }; return alCat("\t", resNm, " := func()", retSp, " {\n", xarGoRenderStmts(body, "ret", 2, env1, stblTp, nil, nil), "\t}()\n") }()
				return alCat(resBind, xarGoRenderContractAsserts(ens, "ensures", envEns, stblTp, nil), "\treturn ", resNm, "\n")
			}
		}()
		return alCat(kindCmt, capCmt, uniqCmt, "func ", fnName, tdecl, "(", pstr, ")", retSp, " {\n", decS, reqS, bstr, "}\n\n")
	}
}

// Convert generic type parameter names to PascalCase Go type parameter identifiers.
func xarGoPascalTparams(tparams any, kw any, acc any) any {
	if (tparams == nil) {
		return reverse(acc)
	} else {
		return xarGoPascalTparams(alTail(tparams), kw, alCons(xarGoPascalIdent(alHead(tparams), kw), acc))
	}
}

// Format Go generic type parameter declarations as `[T any, U any]` when non-empty.
func xarGoFmtTparamsDecl(tvars any, acc any) any {
	if (tvars == nil) {
		if (acc == nil) {
			return ""
		} else {
			return alCat("[", stringJoin(reverse(acc), ", "), "]")
		}
	} else {
		return xarGoFmtTparamsDecl(alTail(tvars), alCons(alCat(alHead(tvars), " any"), acc))
	}
}

// Format Go generic type argument applications as `[T, U]` when non-empty.
func xarGoFmtTparamsUse(tvars any) any {
	if (tvars == nil) {
		return ""
	} else {
		return alCat("[", stringJoin(tvars, ", "), "]")
	}
}

// Prepare deduplicated exported Go field names, constructor param names, and field types, adding `*` on direct self-recursive fields.
func xarGoPrepStructFields(fields any, env any, stbl any, kw any, slow any, tpset any, accFn any, accPn any, accT any, seenF any) (any, any, any) {
	if (fields == nil) {
		return reverse(accFn), reverse(accPn), reverse(accT)
	} else {
		fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		fbase := xarGoFieldName(alStr(fsym), kw)
		fnm := func() any { if alHas(seenF, fbase) { return xarMangleFresh(fbase, 2, seenF, seenF) }; return fbase }()
		pnm := xarGoSanitizeIdent(alStr(fsym), kw)
		fty0 := func() any { if alTruthy(hasTy) { return xarGoRenderTypeTp(ty, kw, env, stbl, tpset) }; return "any" }()
		isSelf := alAnd(
			hasTy,
			func() any {
				return ((!(slow == nil)) &&
					((symbolp(ty) && alEqual(stringDowncase(alStr(ty)), slow)) ||
						(pairp(ty) && symbolp(alHead(ty)) && alEqual(stringDowncase(alStr(alHead(ty))), slow))))
			},
		)
		fty := func() any { if alTruthy(isSelf) { return alCat("*", fty0) }; return fty0 }()
		return xarGoPrepStructFields(alTail(fields), env, stbl, kw, slow, tpset, alCons(fnm, accFn), alCons(pnm, accPn), alCons(fty, accT), alPut(seenF, fnm, true))
	}
}

// Format Go struct field declarations as tab-indented `Field Type` lines.
func xarGoStructFieldLines(fnames any, ftypes any, acc any) any {
	if (fnames == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarGoStructFieldLines(alTail(fnames), alTail(ftypes), alCons(alCat("\t", alHead(fnames), " ", alHead(ftypes), "\n"), acc))
	}
}

// Format constructor parameter declarations as comma-separated `name Type` pairs for Go `make<Struct>` helpers.
func xarGoCtorParams(pnames any, ftypes any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarGoCtorParams(alTail(pnames), alTail(ftypes), alCons(alCat(alHead(pnames), " ", alHead(ftypes)), acc))
	}
}

// Format struct literal field initializers as comma-separated `Field: param` pairs for Go constructors.
func xarGoCtorInits(fnames any, pnames any, acc any) any {
	if (fnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarGoCtorInits(alTail(fnames), alTail(pnames), alCons(alCat(alHead(fnames), ": ", alHead(pnames)), acc))
	}
}

// Render `(struct ...)` / `(defstruct ...)` as a Go `type ... struct` declaration plus a `make*` constructor unless user-defined.
func xarGoRenderDefstructEnv(form any, env any, stbl any) any {
	_ssym, snameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	slow := stringDowncase(snameRaw)
	cname := xarGoLookupPascal(snameRaw, env, stbl, kw)
	tvars, tpset := xarDisambigTparams(tparams, kw, true)
	tdecl := xarGoFmtTparamsDecl(tvars, nil)
	tuse := xarGoFmtTparamsUse(tvars)
	stblTp := xarStblWithTpset(stbl, tpset)
	fields := xarStructFieldsCtx(form, stblTp, func() any { if (tpset == nil) { return map[any]any{} }; return tpset }(), xarEnvToModCtx(env))
	fnames, pnames, ftypes := xarGoPrepStructFields(fields, env, stblTp, kw, slow, tpset, nil, nil, nil, map[any]any{})
	tdef := func() any { if (fnames == nil) { return alCat("type ", cname, tdecl, " struct{}\n\n") }; return alCat("type ", cname, tdecl, " struct {\n", xarGoStructFieldLines(fnames, ftypes, nil), "}\n\n") }()
	makeRaw := alCat("make-", snameRaw)
	userHasMake := (!(alGet(xarEnvRmap(env), makeRaw) == nil))
	makeBase := xarGoSanitizeIdent(makeRaw, kw)
	makeFn := func() any { if ((!(cm == nil)) && (!(alTruthy(xarGoSoleModP(cm, stbl))))) { return xarGoFixHead(alCat(xarGoModFlatPfx(cm, kw), "__", makeBase), kw) }; return makeBase }()
	ctor := func() any { if alTruthy(userHasMake) { return "" }; return alCat("func ", makeFn, tdecl, "(", xarGoCtorParams(pnames, ftypes, nil), ") ", cname, tuse, " {\n", "\treturn ", cname, tuse, "{", xarGoCtorInits(fnames, pnames, nil), "}\n", "}\n\n") }()
	return alCat(tdef, ctor)
}

// Render each `(data ...)` ADT variant as a Go struct type implementing the parent sum type's unexported marker method.
func xarGoRenderDataVariants(variants any, env any, tname any, tvars any, tpset any, stbl any, kw any, acc any) any {
	if (variants == nil) {
		return bytesConcat(reverse(acc))
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		vname := xarGoLookupPascal(vraw, env, stbl, kw)
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		tdecl := xarGoFmtTparamsDecl(tvars, nil)
		tuse := xarGoFmtTparamsUse(tvars)
		marker := alCat("is", tname, "()")
		fnames, _pnames, ftypes := xarGoPrepStructFields(fields, env, stbl, kw, nil, tpset, nil, nil, nil, map[any]any{})
		vdef := func() any { if (fnames == nil) { return alCat("type ", vname, tdecl, " struct{}\n\n", "func (", vname, tuse, ") ", marker, " {}\n\n") }; return alCat("type ", vname, tdecl, " struct {\n", xarGoStructFieldLines(fnames, ftypes, nil), "}\n\n", "func (", vname, tuse, ") ", marker, " {}\n\n") }()
		return xarGoRenderDataVariants(alTail(variants), env, tname, tvars, tpset, stbl, kw, alCons(vdef, acc))
	}
}

// Render an algebraic `(data ...)` type as a Go sealed marker interface followed by concrete variant struct types.
func xarGoRenderDataEnv(form any, env any, stbl any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	tname := xarGoLookupPascal(tnameRaw, env, stbl, kw)
	tvars, tpset := xarDisambigTparams(tparams, kw, true)
	stblTp := xarStblWithTpset(stbl, tpset)
	tdecl := xarGoFmtTparamsDecl(tvars, nil)
	iface := alCat("type ", tname, tdecl, " interface {\n\tis", tname, "()\n}\n\n")
	vdefs := xarGoRenderDataVariants(alTail(alTail(form)), env, tname, tvars, tpset, stblTp, kw, nil)
	return alCat(iface, vdefs)
}

// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a Go type alias.
func xarGoRenderTypeAliasEnv(form any, env any, stbl any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	cname := xarGoLookupPascal(tnameRaw, env, stbl, kw)
	tvars, tpset := xarDisambigTparams(tparams, kw, true)
	tdecl := xarGoFmtTparamsDecl(tvars, nil)
	stblTp := xarStblWithTpset(stbl, tpset)
	rhs := xarGoRenderTypeTp(alHead(alTail(alTail(form))), kw, env, stblTp, tpset)
	return alCat("type ", cname, tdecl, " = ", rhs, "\n\n")
}

// Render external `(import ...)` forms as Go comments while eliding imports of inline modules defined in the same file.
func xarGoRenderImport(args any, stbl any) any {
	if ((args == nil) || (!symbolp(alHead(args)))) {
		return ""
	} else {
		mraw := alStr(alHead(args))
		mlow := stringDowncase(mraw)
		if alTruthy(xarInlineModP(mlow, stbl)) {
			return ""
		} else {
			hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(args), nil, nil, nil, nil)
			ap := func() any { if alTruthy(hasAl) { return alCat(" as ", alStr(alias)) }; return "" }()
			op := func() any { if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) { return alCat(" (", stringJoin(xarExportNames(onlys, nil), ", "), ")") }; return "" }()
			return alCat("// import ", xarSanitizeComment(alCat(mraw, ap, op), nil), "\n\n")
		}
	}
}

// Render a `(module ...)` block in Go by seeding a module-scoped environment and emitting its comment header and flattened body.
func xarGoRenderModuleEnv(form any, env any, stbl any, annotate any, docmap any, docPfx any) any {
	mname := alStr(alHead(alTail(form)))
	mlow := stringDowncase(mname)
	body := alTail(alTail(form))
	menv0 := xarEnvWithMod(xarEnvWithUsed(xarGoEnvEmpty(stbl), xarEnvUsed(env)), mlow, map[any]any{}, map[any]any{})
	menv := xarGoEnvSeedTopDefs(body, menv0, stbl)
	bstr := xarGoRenderTopLoop(body, stbl, annotate, menv, docmap, docPfx, 0, nil)
	return alCat("// module ", xarSanitizeComment(mname, nil), "\n\n", bstr)
}

// Dispatch a top-level or module form to its Go renderer, wrapping bare expressions in `func init()` blocks.
func xarGoRenderTopForm(f any, env any, stbl any, annotate any, docmap any, docPfx any, idx any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := alStr(alHead(f))
		flen := xarProperListLen(f)
		if ((flen >= 3) &&
			(((alEqual(hn, "defun") ||
						alEqual(hn, "defun-local") ||
						alEqual(hn, "def") ||
						alEqual(hn, "def-")) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
			ktag := func() any {
				if alTruthy(xarStrEq2(hn, "defun-local", "def-")) {
					return "local"
				} else if alEqual(hn, "defmacro") {
					return "macro"
				} else {
					return "pub"
				}
			}()
			return xarGoRenderDefunEnv(f, ktag, env, stbl)
		} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarGoRenderDefstructEnv(f, env, stbl)
		} else if (alEqual(hn, "data") &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarGoRenderDataEnv(f, env, stbl)
		} else if (alEqual(hn, "type") &&
			(flen >= 3) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarGoRenderTypeAliasEnv(f, env, stbl)
		} else if (alEqual(hn, "defvar") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
			vnm := xarGoSanitizeIdent(alStr(alHead(alTail(f))), xarEnvKw(env))
			vval := func() any { if (flen >= 3) { return xarGoRenderExpr(alHead(alTail(alTail(f))), env, stbl) }; return "nil" }()
			return alCat("var ", vnm, " = ", vval, "\n\n")
		} else if alEqual(hn, "export") {
			return alCat("// export: ", xarSanitizeComment(stringJoin(xarExportNames(alTail(f), nil), ", "), nil), "\n\n")
		} else if alEqual(hn, "import") {
			return xarGoRenderImport(alTail(f), stbl)
		} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
			cpfx := func() any { if alEqual(docPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return "" }()
			return xarGoRenderModuleEnv(f, env, stbl, annotate, docmap, cpfx)
		} else {
			return alCat("func init() {\n", xarGoRenderStmts([]any{f}, "void", 1, env, stbl, nil, nil), "}\n\n")
		}
	} else {
		return alCat("func init() {\n", xarGoRenderStmts([]any{f}, "void", 1, env, stbl, nil, nil), "}\n\n")
	}
}

// Walk top-level or module forms in order, applying imports to the scope and prepending positional docblocks and optional `--annotate` lines.
func xarGoRenderTopLoop(forms any, stbl any, annotate any, env any, docmap any, docPfx any, idx any, acc any) any {
	if (forms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		f := alHead(forms)
		isImp := (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "import"))
		env2 := func() any { if alTruthy(isImp) { return xarGoEnvApplyImport(env, f, stbl) }; return env }()
		code := xarGoRenderTopForm(f, env, stbl, annotate, docmap, docPfx, idx)
		if (alTruthy(isImp) && (alLen(code) == 0)) {
			return xarGoRenderTopLoop(alTail(forms), stbl, annotate, env2, docmap, docPfx, alWrap((idx + 1)), acc)
		} else {
			ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, "go") }; return "" }()
			doc := xarRenderDocblockFor(f, docmap, docPfx, idx, "go")
			return xarGoRenderTopLoop(alTail(forms), stbl, annotate, env2, docmap, docPfx, alWrap((idx + 1)), alCons(code, alCons(doc, alCons(ann, acc))))
		}
	}
}

// Emit Go source definitions for only the `Al*` types and `al*` runtime helper functions present in the used set.
func xarGoPreludeCode(used any) any {
	return alCat(func() any { if (alHas(used, "AlSym") || alHas(used, "alSym")) { return "type AlSym string\n\n" }; return "" }(), func() any { if alHas(used, "AlPid") { return "type AlPid any\n\n" }; return "" }(), func() any {
		if (alHas(used, "AlPair") ||
			alHas(used, "alCons") ||
			alHas(used, "alHead") ||
			alHas(used, "alTail") ||
			alHas(used, "alIsPair")) {
			return "type AlPair struct {\n\tHead any\n\tTail any\n}\n\n"
		} else {
			return ""
		}
	}(), func() any { if alHas(used, "alSym") { return "func alSym(s string) AlSym { return AlSym(s) }\n" }; return "" }(), func() any { if alHas(used, "alTruthy") { return "func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, \"\", [] are true)\n" }; return "" }(), func() any { if alHas(used, "alAnd") { return "func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }\n" }; return "" }(), func() any { if alHas(used, "alOr") { return "func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }\n" }; return "" }(), func() any { if alHas(used, "alEq") { return alCat("func alEq(a, b any) (eq bool) {\n", "\tswitch a.(type) {\n", "\tcase []any, map[any]any:\n", "\t\treturn false\n", "\t}\n", "\tdefer func() {\n", "\t\tif recover() != nil {\n", "\t\t\teq = false\n", "\t\t}\n", "\t}()\n", "\treturn a == b\n", "}\n") }; return "" }(), func() any { if alHas(used, "alEqual") { return alCat("func alEqual(a, b any) bool { // structural equality\n", "\tswitch x := a.(type) {\n", "\tcase []any:\n", "\t\ty, ok := b.([]any)\n", "\t\tif !ok || len(x) != len(y) {\n", "\t\t\treturn false\n", "\t\t}\n", "\t\tfor i := range x {\n", "\t\t\tif !alEqual(x[i], y[i]) {\n", "\t\t\t\treturn false\n", "\t\t\t}\n", "\t\t}\n", "\t\treturn true\n", "\tcase map[any]any:\n", "\t\ty, ok := b.(map[any]any)\n", "\t\tif !ok || len(x) != len(y) {\n", "\t\t\treturn false\n", "\t\t}\n", "\t\tfor k, v := range x {\n", "\t\t\tyv, exists := y[k]\n", "\t\t\tif !exists || !alEqual(v, yv) {\n", "\t\t\t\treturn false\n", "\t\t\t}\n", "\t\t}\n", "\t\treturn true\n", "\tdefault:\n", "\t\treturn alEq(a, b)\n", "\t}\n", "}\n") }; return "" }(), func() any { if alHas(used, "alDiv") { return "func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored\n" }; return "" }(), func() any { if alHas(used, "alMod") { return "func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored\n" }; return "" }(), func() any { if alHas(used, "alWrap") { return "func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap\n" }; return "" }(), func() any { if alHas(used, "alAt") { return alCat("func alAt(v any, i int64) any {\n", "\tswitch x := v.(type) {\n", "\tcase string:\n", "\t\tif i < 0 { i += int64(len(x)) }\n", "\t\treturn int64(x[i])\n", "\tcase []any:\n", "\t\tif i < 0 { i += int64(len(x)) }\n", "\t\treturn x[i]\n", "\tdefault:\n", "\t\treturn nil\n", "\t}\n", "}\n") }; return "" }(), func() any { if alHas(used, "alVecRef") { return "func alVecRef(v any, i int64) any { return alAt(v, i) }\n" }; return "" }(), func() any { if alHas(used, "alVecGetOr") { return alCat("func alVecGetOr(v any, i any, d any) any {\n", "\txs, ok := v.([]any)\n", "\tif !ok {\n", "\t\tpanic(\"vec-get-or: expected vec\")\n", "\t}\n", "\tvar idx int64\n", "\tswitch iv := i.(type) {\n", "\tcase int64:\n", "\t\tidx = iv\n", "\tcase int:\n", "\t\tidx = int64(iv)\n", "\tdefault:\n", "\t\tpanic(\"vec-get-or: expected integer index\")\n", "\t}\n", "\tif idx < 0 {\n", "\t\tidx += int64(len(xs))\n", "\t}\n", "\tif idx < 0 || idx >= int64(len(xs)) {\n", "\t\treturn d\n", "\t}\n", "\treturn xs[idx]\n", "}\n") }; return "" }(), func() any { if alHas(used, "alLen") { return alCat("func alLen(v any) int64 {\n", "\tswitch x := v.(type) {\n", "\tcase string:\n", "\t\treturn int64(len(x))\n", "\tcase []any:\n", "\t\treturn int64(len(x))\n", "\tcase map[any]any:\n", "\t\treturn int64(len(x))\n", "\tdefault:\n", "\t\treturn 0\n", "\t}\n", "}\n") }; return "" }(), func() any { if alHas(used, "alSub") { return alCat("func alSub(s any, i, j int64) any {\n", "\tswitch x := s.(type) {\n", "\tcase string:\n", "\t\treturn x[i:j]\n", "\tcase []any:\n", "\t\treturn x[i:j]\n", "\tdefault:\n", "\t\treturn nil\n", "\t}\n", "}\n") }; return "" }(), func() any { if alHas(used, "alInt") { return alCat("func alInt(x any) int64 {\n", "\tswitch v := x.(type) {\n", "\tcase int64:\n", "\t\treturn v\n", "\tcase float64:\n", "\t\treturn int64(v)\n", "\tdefault:\n", "\t\treturn 0\n", "\t}\n", "}\n") }; return "" }(), func() any { if alHas(used, "alStr") { return "func alStr(x any) string { if s, ok := x.(string); ok { return s }; return \"\" }\n" }; return "" }(), func() any { if alHas(used, "alCat") { return "func alCat(parts ...any) string { out := \"\"; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }\n" }; return "" }(), func() any { if alHas(used, "alCons") { return "func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }\n" }; return "" }(), func() any { if alHas(used, "alHead") { return "func alHead(x any) any { return x.(AlPair).Head }\n" }; return "" }(), func() any { if alHas(used, "alListHeadOr") { return alCat("func alListHeadOr(xs any, d any) any {\n", "\tif xs == nil {\n", "\t\treturn d\n", "\t}\n", "\tswitch v := xs.(type) {\n", "\tcase AlPair:\n", "\t\treturn v.Head\n", "\tcase []any:\n", "\t\tif len(v) == 0 {\n", "\t\t\treturn d\n", "\t\t}\n", "\t\treturn v[0]\n", "\tdefault:\n", "\t\tpanic(\"list-head-or: expected list\")\n", "\t}\n", "}\n") }; return "" }(), func() any { if alHas(used, "alTail") { return "func alTail(x any) any { return x.(AlPair).Tail }\n" }; return "" }(), func() any { if alHas(used, "alIsPair") { return "func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }\n" }; return "" }(), func() any { if alHas(used, "alIsVec") { return "func alIsVec(x any) bool { _, ok := x.([]any); return ok }\n" }; return "" }(), func() any { if alHas(used, "alList") { return "func alList(xs ...any) []any { return xs }\n" }; return "" }(), func() any { if alHas(used, "alGet") { return "func alGet(m map[any]any, k any) any { return m[k] }\n" }; return "" }(), func() any { if alHas(used, "alMapGetOr") { return alCat("func alMapGetOr(m any, k any, d any) any {\n", "\tmp, ok := m.(map[any]any)\n", "\tif !ok {\n", "\t\tpanic(\"map-get-or: expected map\")\n", "\t}\n", "\tif v, found := mp[k]; found {\n", "\t\treturn v\n", "\t}\n", "\treturn d\n", "}\n") }; return "" }(), func() any { if alHas(used, "alPut") { return alCat("func alPut(m any, k, v any) any {\n", "\tif mp, ok := m.(map[any]any); ok {\n", "\t\tout := make(map[any]any, len(mp)+1)\n", "\t\tfor mk, mv := range mp { out[mk] = mv }\n", "\t\tout[k] = v\n", "\t\treturn out\n", "\t}\n", "\treturn m\n", "}\n") }; return "" }(), func() any { if alHas(used, "alHas") { return "func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }\n" }; return "" }(), func() any { if alHas(used, "alDel") { return alCat("func alDel(m map[any]any, k any) map[any]any {\n", "\tout := make(map[any]any, len(m))\n", "\tfor mk, mv := range m { if mk != k { out[mk] = mv } }\n", "\treturn out\n", "}\n") }; return "" }(), func() any { if alHas(used, "alApply") { return "func alApply(fn any, args any) any { _ = args; return fn }\n" }; return "" }(), func() any { if alHas(used, "alAssert") { return "func alAssert(ok bool, kind string) { if !ok { panic(kind + \" contract failed\") } }\n" }; return "" }(), func() any { if alHas(used, "alBigInt") { return "func alBigInt(s string) any { return s } // arbitrary-precision Alien integer\n" }; return "" }(), func() any { if alHas(used, "alNaN") { return "func alNaN() float64 { var z float64; return z / z }\n" }; return "" }(), func() any { if alHas(used, "alInf") { return "func alInf(sign float64) float64 { var z float64; return sign / z }\n" }; return "" }(), func() any { if alHas(used, "alCatchReturn") { return alCat("func alCatchReturn(fn func() any) (res any) {\n", "\tdefer func() {\n", "\t\tif r := recover(); r != nil {\n", "\t\t\tres = r\n", "\t\t}\n", "\t}()\n", "\treturn fn()\n", "}\n") }; return "" }(), func() any { if alHas(used, "alReturnVal") { return "func alReturnVal(v any) any { panic(v) }\n" }; return "" }(), func() any { if alHas(used, "alFuture") { return "func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }\n" }; return "" }(), func() any { if alHas(used, "alForce") { return "func alForce(ch chan any) any { return <-ch }\n" }; return "" }(), func() any { if alHas(used, "alRecv") { return "func alRecv() any { return nil }\n" }; return "" }(), func() any { if alHas(used, "alRecvTimeout") { return "func alRecvTimeout(ms int64) any { _ = ms; return nil }\n" }; return "" }(), func() any { if alHas(used, "alQuasiquote") { return "func alQuasiquote(x any) any { return x }\n" }; return "" }(), func() any { if alHas(used, "alUnquote") { return "func alUnquote(x any) any { return x }\n" }; return "" }(), func() any { if alHas(used, "alUnquoteSplice") { return "func alUnquoteSplice(x any) any { return x }\n" }; return "" }(), func() any { if alHas(used, "alValues") { return "func alValues(xs ...any) []any { return xs }\n" }; return "" }())
}

// Scan rendered Go body text for referenced helpers and types, closing transitive dependencies before emitting the zero-import prelude.
func xarGoRenderPrelude(body any) any {
	names := xarHelpersUsedLoop(xarGoHelperNames(), body, nil)
	u0 := xarListToSet(names)
	u1 := func() any { if (alHas(u0, "alAnd") || alHas(u0, "alOr")) { return alPut(u0, "alTruthy", true) }; return u0 }()
	u2 := func() any { if alHas(u1, "alVecRef") { return alPut(u1, "alAt", true) }; return u1 }()
	u2b := func() any { if alHas(u2, "alEqual") { return alPut(u2, "alEq", true) }; return u2 }()
	u3 := func() any { if alTruthy(xarStrContainsP(body, "AlSym")) { return alPut(u2b, "AlSym", true) }; return u2b }()
	u4 := func() any { if alTruthy(xarStrContainsP(body, "AlPid")) { return alPut(u3, "AlPid", true) }; return u3 }()
	u5 := func() any { if (alTruthy(xarStrContainsP(body, "AlPair")) || alHas(u4, "alListHeadOr")) { return alPut(u4, "AlPair", true) }; return u4 }()
	if (alLen(mapKeys(u5)) == 0) {
		return ""
	} else {
		return alCat("// Alien semantics helpers used below\n", xarGoPreludeCode(u5), "\n")
	}
}

// Emit the Go view summary header comment, optional effect list, and `package <name>` declaration.
func xarGoRenderBanner(stats any, pkgName any) any {
	df := alAt(stats, 0)
	st := alAt(stats, 1)
	ef := alAt(stats, 2)
	head := alCat("// [Alien pure view (go) | ", alStr(df), " fns, ", alStr(st), " structs | ", alStr(ef), " effectful]\n")
	eff := xarFormatEffects(stats)
	effLine := func() any { if (eff == nil) { return "" }; return alCat("// effects: ", eff, "\n") }()
	return alCat(head, effLine, "package ", pkgName, "\n\n")
}

// Full Go rendering pipeline combining prescan, injective mangling, sole-module package detection, selective prelude, and UTF-8 sanitization.
func xarRenderGoProgramFull(forms any, annotate any, cases any, docs any) (any, any, any, any, any) {
	r := func() any {
		// with-arena
		stats := xarPrescanWithCases(forms, cases)
		kw := xarGoBuildMangle(forms)
		soleMod := xarGoDetectSoleMod(forms)
		pkgName := xarGoPkgName(soleMod, kw)
		stbl0 := xarFixPascalCollisions(alPut(alAt(stats, 7), "__kw_go", kw))
		stbl := func() any { if (soleMod == nil) { return stbl0 }; return alPut(stbl0, "__go_sole_mod", soleMod) }()
		banner := xarGoRenderBanner(stats, pkgName)
		env0 := xarGoEnvSeedTopDefs(forms, xarGoEnvEmpty(stbl), stbl)
		body := xarGoRenderTopLoop(forms, stbl, annotate, env0, docs, "t:", 0, nil)
		prelude := xarGoRenderPrelude(body)
		out := xarGoFixUtf8(func() any { if (alLen(body) == 0) { return banner }; return alCat(banner, prelude, body) }())
		return []any{out, alAt(stats, 0), alAt(stats, 1), alAt(stats, 2), xarCountLines(out)}
	}()
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4)
}

// Render parsed Alien forms to Go without raw-source docblocks.
func xarRenderGoProgram(forms any, annotate any, cases any) any {
	return xarRenderGoProgramFull(forms, annotate, cases, map[any]any{})
}

// Render an Alien file to Go using raw source text to preserve declaration casing and `;;` docblocks.
func xarRenderGoProgramSrc(src any, forms any, annotate any) any {
	return xarRenderGoProgramFull(forms, annotate, xarScanDeclCases(src), xarScanDocblocks(src))
}

// Erlang reserved keywords (OTP 27+, including maybe/else)
func xarErlKw() map[any]any {
	return xarListToSet([]any{
		"after",
		"and",
		"andalso",
		"band",
		"begin",
		"bnot",
		"bor",
		"bsl",
		"bsr",
		"bxor",
		"case",
		"catch",
		"cond",
		"div",
		"end",
		"fun",
		"if",
		"let",
		"not",
		"of",
		"or",
		"orelse",
		"receive",
		"rem",
		"try",
		"when",
		"xor",
		"maybe",
		"else",
	})
}

// Auto-imported Erlang BIFs that user-defined top-level functions must not shadow
func xarErlBifs() any {
	return xarListToSet([]any{
		"abs",
		"apply",
		"atom_to_binary",
		"atom_to_list",
		"binary_part",
		"binary_to_atom",
		"binary_to_existing_atom",
		"binary_to_float",
		"binary_to_integer",
		"binary_to_list",
		"binary_to_term",
		"bit_size",
		"bitstring_to_list",
		"byte_size",
		"ceil",
		"date",
		"demonitor",
		"element",
		"erase",
		"error",
		"exit",
		"float",
		"float_to_binary",
		"float_to_list",
		"floor",
		"garbage_collect",
		"get",
		"get_keys",
		"group_leader",
		"halt",
		"hd",
		"integer_to_binary",
		"integer_to_list",
		"iolist_size",
		"iolist_to_binary",
		"is_alive",
		"is_atom",
		"is_binary",
		"is_bitstring",
		"is_boolean",
		"is_float",
		"is_function",
		"is_integer",
		"is_list",
		"is_map",
		"is_map_key",
		"is_number",
		"is_pid",
		"is_port",
		"is_process_alive",
		"is_record",
		"is_reference",
		"is_tuple",
		"length",
		"link",
		"list_to_atom",
		"list_to_binary",
		"list_to_bitstring",
		"list_to_existing_atom",
		"list_to_float",
		"list_to_integer",
		"list_to_pid",
		"list_to_port",
		"list_to_ref",
		"list_to_tuple",
		"make_ref",
		"map_get",
		"map_size",
		"max",
		"min",
		"monitor",
		"monitor_node",
		"node",
		"nodes",
		"now",
		"open_port",
		"pid_to_list",
		"port_close",
		"port_command",
		"port_connect",
		"port_control",
		"pre_loaded",
		"process_flag",
		"process_info",
		"processes",
		"purge_module",
		"put",
		"register",
		"registered",
		"round",
		"self",
		"setelement",
		"size",
		"spawn",
		"spawn_link",
		"spawn_monitor",
		"spawn_opt",
		"split_binary",
		"statistics",
		"term_to_binary",
		"throw",
		"time",
		"tl",
		"trunc",
		"tuple_size",
		"tuple_to_list",
		"unlink",
		"unregister",
		"whereis",
	})
}

// Reserved helper names emitted by this renderer
func xarErlHelperNames() any {
	return []any{
		"al_truthy",
		"al_assert",
		"al_div",
		"al_mod",
		"al_wrap",
		"al_equal",
		"al_eq",
		"al_vec",
		"al_at",
		"al_map_get_or",
		"al_vec_get_or",
		"al_list_head_or",
		"al_try_parse_lisp",
		"al_put",
		"al_len",
		"al_sub",
		"al_nth",
		"al_car",
		"al_cdr",
		"al_str",
		"al_int",
		"al_f64",
		"al_sym",
		"al_vec_sum",
		"al_apply",
		"al_future",
		"al_force",
		"al_try",
		"al_while",
		"al_pairp",
		"al_null",
		"al_vecp",
		"al_futurep",
		"al_toplevel",
	}
}

// Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification.
func xarErlIsLower(cc any) any {
	return ((cc >= 97) && (cc <= 122))
}

// Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification.
func xarErlIsUpper(cc any) any {
	return ((cc >= 65) && (cc <= 90))
}

// Check whether an ASCII byte is an ASCII digit `0`..`9`.
func xarErlIsDigit(cc any) any {
	return ((cc >= 48) && (cc <= 57))
}

// Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization.
func xarErlLowCc(cc any) any {
	if alTruthy(xarErlIsUpper(cc)) {
		return bytesByte(alWrap((cc + 32)))
	} else {
		return bytesByte(cc)
	}
}

// Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes.
func xarErlHexEsc(cc any) any {
	return alCat("\\x{", xarHexNibble(((cc >> 4) & 15)), xarHexNibble((cc & 15)), "}")
}

// Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes)
func xarErlEscapeQuotedLoop(s any, i any, n any, qcc any, seg any, acc any) any {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		qstr := bytesByte(qcc)
		return bytesConcat(alCons(qstr, reverse(alCons(qstr, acc2))))
	} else {
		cc := alAt(s, i)
		if ((cc == qcc) || (cc == 92) || (cc < 32) || (cc == 127)) {
			acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
			rep := func() any {
				if (cc == 10) {
					return "\\n"
				} else if (cc == 13) {
					return "\\r"
				} else if (cc == 9) {
					return "\\t"
				} else if (cc == 92) {
					return "\\\\"
				} else if (cc == 34) {
					return "\\\""
				} else if (cc == 39) {
					return "\\'"
				} else {
					return xarErlHexEsc(cc)
				}
			}()
			return xarErlEscapeQuotedLoop(s, alWrap((i + 1)), n, qcc, alWrap((i + 1)), alCons(rep, acc2))
		} else if (cc >= 128) {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarErlEscapeQuotedLoop(s, alWrap((i + k)), n, qcc, seg, acc)
			} else {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xarErlEscapeQuotedLoop(s, alWrap((i + 1)), n, qcc, alWrap((i + 1)), alCons(xarErlHexEsc(cc), acc2))
			}
		} else {
			return xarErlEscapeQuotedLoop(s, alWrap((i + 1)), n, qcc, seg, acc)
		}
	}
}

// Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping.
func xarErlEscapeStr(s any) any {
	return xarErlEscapeQuotedLoop(s, 0, alLen(s), 34, 0, nil)
}

// Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping.
func xarErlEscapeAtomQ(s any) any {
	return xarErlEscapeQuotedLoop(s, 0, alLen(s), 39, 0, nil)
}

// Check if raw string is a valid bare unquoted Erlang atom
func xarErlBareAtomCharsP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		cc := alAt(s, i)
		if (alTruthy(xarErlIsLower(cc)) || alTruthy(xarErlIsDigit(cc)) || (cc == 95)) {
			return xarErlBareAtomCharsP(s, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords.
func xarErlBareAtomP(s any, kw any) any {
	n := alLen(s)
	return alAnd(
		(n > 0),
		func() any {
			return alAnd(
				xarErlIsLower(alAt(s, 0)),
				func() any {
					return alAnd(xarErlBareAtomCharsP(s, 1, n), func() any { return (!(alHas(kw, s))) })
				},
			)
		},
	)
}

// Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise.
func xarErlAtomLit(raw any, kw any) any {
	if alTruthy(xarErlBareAtomP(raw, kw)) {
		return raw
	} else {
		return xarErlEscapeAtomQ(raw)
	}
}

// Sanitize raw Alien identifier to lowercase unquoted Erlang atom base
func xarErlSanAtomLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			return xarErlSanAtomLoop(s, alWrap((i + 2)), n, alCons("_to_", acc))
		} else if (cc == 45) {
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons("_", acc))
		} else if (alTruthy(xarErlIsLower(cc)) || alTruthy(xarErlIsDigit(cc)) || (cc == 95)) {
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons(bytesByte(cc), acc))
		} else if alTruthy(xarErlIsUpper(cc)) {
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons(xarErlLowCc(cc), acc))
		} else {
			tok := xarSanSpecial(cc, nil, (!(acc == nil)))
			return xarErlSanAtomLoop(s, alWrap((i + 1)), n, alCons(tok, acc))
		}
	}
}

// Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`) and avoids Erlang keywords by appending `_`.
func xarErlFixAtomHead(s any, kw any) any {
	s1 := func() any { if (alLen(s) == 0) { return "a_sym" }; return s }()
	c0 := alAt(s1, 0)
	s2 := func() any { if alTruthy(xarErlIsLower(c0)) { return s1 }; return alCat("a_", s1) }()
	if alHas(kw, s2) {
		return alCat(s2, "_")
	} else {
		return s2
	}
}

// Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`.
func xarErlSanAtomBase(raw any, kw any) any {
	if alEqual(raw, "_") {
		return "a_wild"
	} else {
		return xarErlFixAtomHead(xarErlSanAtomLoop(raw, 0, alLen(raw), nil), kw)
	}
}

// Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom.
func xarErlModSegsLoop(segs any, kw any, acc any) any {
	if (segs == nil) {
		return xarErlFixAtomHead(stringJoin(reverse(acc), "_"), kw)
	} else {
		return xarErlModSegsLoop(alTail(segs), kw, alCons(xarErlSanAtomBase(alHead(segs), kw), acc))
	}
}

// Convert a dotted Alien module name into a valid unquoted Erlang module atom.
func xarErlModAtom(mraw any, kw any) any {
	segs := xarSplitDotLoop(mraw, 0, alLen(mraw), 0, nil)
	return xarErlModSegsLoop(segs, kw, nil)
}

// Injective Erlang identifier mangling: never collapses distinct symbols (foo-bar vs foo_bar)
func xarErlMangleBases(names any, kw any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xarErlMangleBases(alTail(names), kw, alPut(acc, xarErlSanAtomBase(alHead(names), kw), true))
	}
}

// Assign unique Erlang atom identifiers across all program symbols, suffixing collisions while leaving unshadowed BIFs intact.
func xarErlMangleAssign(names any, kw any, bases any, taken any, ov any, udefs any) (any, any) {
	if (names == nil) {
		return taken, ov
	} else {
		raw := alHead(names)
		b := xarErlSanAtomBase(raw, kw)
		hit := alGet(taken, b)
		bifOk := (alEqual(hit, alSym("bif")) && (alGet(udefs, raw) == nil))
		if (alEqual(raw, "_") || (hit == nil) || alTruthy(bifOk)) {
			return xarErlMangleAssign(alTail(names), kw, bases, alPut(taken, b, raw), ov, udefs)
		} else {
			cand := xarMangleFresh(b, 2, taken, bases)
			return xarErlMangleAssign(alTail(names), kw, bases, alPut(taken, cand, raw), alPut(ov, alCat("mg: ", raw), cand), udefs)
		}
	}
}

// Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed.
func xarErlMarkBifs(ks any, taken any) any {
	if (ks == nil) {
		return taken
	} else {
		return xarErlMarkBifs(alTail(ks), alPut(taken, alHead(ks), alSym("bif")))
	}
}

// Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers.
func xarErlCollectAllUdefs(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlCollectAllUdefs(rest, acc)
		} else if ((alEq(alHead(f), alSym("def")) ||
				alEq(alHead(f), alSym("defun")) ||
				alEq(alHead(f), alSym("def-")) ||
				alEq(alHead(f), alSym("defun-local"))) &&
			pairp(alTail(f)) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			return xarErlCollectAllUdefs(rest, alPut(acc, fraw, true))
		} else if ((alEq(alHead(f), alSym("defmacro")) || alEq(alHead(f), alSym("defvar"))) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f)))) {
			return xarErlCollectAllUdefs(rest, alPut(acc, alStr(alHead(alTail(f))), true))
		} else if (alEq(alHead(f), alSym("module")) && pairp(alTail(f))) {
			return xarErlCollectAllUdefs(xarAppendFast(alTail(alTail(f)), rest), acc)
		} else {
			return xarErlCollectAllUdefs(rest, acc)
		}
	}
}

// Build the per-program Erlang keyword and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions.
func xarErlBuildMangle(forms any) any {
	kw00 := alPut(xarErlKw(), "qm-on", true)
	kw0 := xarMergeMap(kw00, xarQualModsLoop(forms, map[any]any{}))
	names := xarCollectSymsLoop([]any{forms}, map[any]any{}, nil)
	bases := xarErlMangleBases(names, kw0, map[any]any{})
	udefs := xarErlCollectAllUdefs(forms, map[any]any{})
	bifs := xarErlBifs()
	taken0 := xarErlMarkBifs(mapKeys(bifs), xarListToSet(xarErlHelperNames()))
	taken, ov := xarErlMangleAssign(names, kw0, bases, taken0, map[any]any{}, udefs)
	return xarMangleMarks(mapKeys(taken), xarMergeMap(kw0, ov))
}

// Look up the injective mangled Erlang atom for a symbol, falling back to base atom sanitization when uncollided.
func xarErlAtomIdent(raw any, kw any) any {
	hit := alGet(kw, alCat("mg: ", raw))
	if (!(hit == nil)) {
		return hit
	} else {
		return xarErlSanAtomBase(raw, kw)
	}
}

// Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*)
func xarErlVarLoop(s any, i any, n any, capNext any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			return xarErlVarLoop(s, alWrap((i + 2)), n, true, alCons("To", acc))
		} else if ((cc == 45) || (cc == 95)) {
			return xarErlVarLoop(s, alWrap((i + 1)), n, true, acc)
		} else if (alTruthy(xarErlIsLower(cc)) || alTruthy(xarErlIsUpper(cc)) || alTruthy(xarErlIsDigit(cc))) {
			ch := func() any { if (alTruthy(capNext) && alTruthy(xarErlIsLower(cc))) { return xarCapCc(cc) }; return bytesByte(cc) }()
			return xarErlVarLoop(s, alWrap((i + 1)), n, nil, alCons(ch, acc))
		} else {
			tok := xarSanSpecial(cc, true, (!(acc == nil)))
			return xarErlVarLoop(s, alWrap((i + 1)), n, true, alCons(tok, acc))
		}
	}
}

// Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`.
func xarErlVarBase(raw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else if (alLen(raw) == 0) {
		return "V"
	} else if (alAt(raw, 0) == 95) {
		rest := xarErlVarLoop(raw, 1, alLen(raw), true, nil)
		if (alLen(rest) == 0) {
			return "_V"
		} else {
			return alCat("_", rest)
		}
	} else {
		b := xarErlVarLoop(raw, 0, alLen(raw), true, nil)
		if (alLen(b) == 0) {
			return "V"
		} else if alTruthy(xarErlIsUpper(alAt(b, 0))) {
			return b
		} else if alTruthy(xarErlIsLower(alAt(b, 0))) {
			return alCat(xarCapCc(alAt(b, 0)), alSub(b, 1, alLen(b)))
		} else {
			return alCat("V", b)
		}
	}
}

// Erlang env: (vec rmap used kw curmod aliases unqual funs vars)
func xarErlEnvMake(rmap any, used any, kw any, curmod any, aliases any, unqual any, funs any, vars any) any {
	return []any{rmap, used, kw, curmod, aliases, unqual, funs, vars}
}

// Read the local variable rename map slot from an Erlang renderer environment vector.
func xarErlEnvRmap(e any) any {
	return alAt(e, 0)
}

// Read the set of already-allocated Erlang variable names from an Erlang environment vector.
func xarErlEnvUsed(e any) any {
	return alAt(e, 1)
}

// Read the keyword and injective mangling map slot from an Erlang environment vector.
func xarErlEnvKw(e any) any {
	return alAt(e, 2)
}

// Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector.
func xarErlEnvCurmod(e any) any {
	return alAt(e, 3)
}

// Read the imported module alias map slot from an Erlang environment vector.
func xarErlEnvAliases(e any) any {
	return alAt(e, 4)
}

// Read the unqualified-import lookup map slot from an Erlang environment vector.
func xarErlEnvUnqual(e any) any {
	return alAt(e, 5)
}

// Read the prescanned function name/arity table slot from an Erlang environment vector.
func xarErlEnvFuns(e any) any {
	return alAt(e, 6)
}

// Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector.
func xarErlEnvVars(e any) any {
	return alAt(e, 7)
}

// Return a copy of an Erlang environment with an updated set of allocated variable names.
func xarErlEnvWithUsed(e any, used any) any {
	return xarErlEnvMake(xarErlEnvRmap(e), used, xarErlEnvKw(e), xarErlEnvCurmod(e), xarErlEnvAliases(e), xarErlEnvUnqual(e), xarErlEnvFuns(e), xarErlEnvVars(e))
}

// Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports.
func xarErlEnvWithMod(e any, curmod any, aliases any, unqual any) any {
	return xarErlEnvMake(xarErlEnvRmap(e), xarErlEnvUsed(e), xarErlEnvKw(e), curmod, aliases, unqual, xarErlEnvFuns(e), xarErlEnvVars(e))
}

// Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics.
func xarErlFreshVarLoop(base any, k any, used any) any {
	cand := alCat(base, "_", alStr(k))
	if alHas(used, cand) {
		return xarErlFreshVarLoop(base, alWrap((k + 1)), used)
	} else {
		return cand
	}
}

// Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope.
func xarErlAllocVar(rawSym any, env any) (any, any) {
	raw := func() any { if symbolp(rawSym) { return alStr(rawSym) }; return "_v" }()
	if alEqual(raw, "_") {
		return "_", env
	} else {
		base := xarErlVarBase(raw)
		used := xarErlEnvUsed(env)
		chosen := func() any { if alHas(used, base) { return xarErlFreshVarLoop(base, 1, used) }; return base }()
		nrmap := alPut(xarErlEnvRmap(env), raw, chosen)
		nused := alPut(used, chosen, true)
		return chosen, xarErlEnvMake(nrmap, nused, xarErlEnvKw(env), xarErlEnvCurmod(env), xarErlEnvAliases(env), xarErlEnvUnqual(env), xarErlEnvFuns(env), xarErlEnvVars(env))
	}
}

// Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used.
func xarErlFreshTmp(pfx any, env any) (any, any) {
	used := xarErlEnvUsed(env)
	chosen := xarErlFreshVarLoop(pfx, 1, used)
	return chosen, xarErlEnvWithUsed(env, alPut(used, chosen, true))
}

// Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals)
func xarErlFindCharLoop(s any, i any, n any, cc any) any {
	if (i >= n) {
		return -1
	} else if (alAt(s, i) == cc) {
		return i
	} else {
		return xarErlFindCharLoop(s, alWrap((i + 1)), n, cc)
	}
}

// Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`.
func xarErlFixFloatStr(s any) any {
	n := alLen(s)
	dot := xarErlFindCharLoop(s, 0, n, 46)
	el := xarErlFindCharLoop(s, 0, n, 101)
	eu := xarErlFindCharLoop(s, 0, n, 69)
	epos := func() any { if (el >= 0) { return el }; return eu }()
	if ((dot < 0) && (epos >= 0)) {
		return alCat(alSub(s, 0, epos), ".0", alSub(s, epos, n))
	} else if (dot < 0) {
		return alCat(s, ".0")
	} else if (dot == 0) {
		return alCat("0", s)
	} else if ((dot == 1) && (alAt(s, 0) == 45)) {
		return alCat("-0", alSub(s, 1, n))
	} else if (alWrap((dot + 1)) == n) {
		return alCat(s, "0")
	} else if ((epos >= 0) && (alWrap((dot + 1)) == epos)) {
		return alCat(alSub(s, 0, alWrap((dot + 1))), "0", alSub(s, epos, n))
	} else {
		return s
	}
}

// Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats.
func xarErlF64Lit(x any) any {
	t0 := alStr(x)
	if (!(x == x)) {
		return "al_nan"
	} else if alEqual(t0, "inf") {
		return "al_inf"
	} else if alEqual(t0, "-inf") {
		return "al_neg_inf"
	} else {
		return xarErlFixFloatStr(t0)
	}
}

// Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing.
func xarErlNumLit(x any) any {
	if f64p(x) {
		return xarErlF64Lit(x)
	} else {
		return alStr(x)
	}
}

// Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode.
func xarErlAnnotateLine(form any) any {
	raw := formatSexp(form)
	cmp := xarCompactStrLoop(raw, 0, alLen(raw), 0, nil, nil)
	return alCat("% Alien: ", cmp, "\n")
}

// Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms.
func xarErlDetectSingleModLoop(forms any, found any) any {
	if (forms == nil) {
		return found
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEq(alHead(f), alSym("module")) &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f))) &&
			(found == nil)) {
			return xarErlDetectSingleModLoop(alTail(forms), stringDowncase(alStr(alHead(alTail(f)))))
		} else {
			return nil
		}
	}
}

// Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms.
func xarErlSingleMod(forms any) any {
	return xarErlDetectSingleModLoop(forms, nil)
}

// Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes.
func xarErlIsSingleModP(mlow any, stbl any) any {
	return ((!(mlow == nil)) && (!(stbl == nil)) && alEqual(alGet(stbl, "__erl_single_mod"), mlow))
}

// Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module.
func xarErlFlatFnName(raw any, curmod any, kw any, stbl any) any {
	base := xarErlAtomIdent(raw, kw)
	if ((curmod == nil) || alTruthy(xarErlIsSingleModP(curmod, stbl))) {
		return base
	} else {
		return xarErlFixAtomHead(alCat(xarErlModAtom(curmod, kw), "__", base), kw)
	}
}

// Compute a function's Erlang arity from its parameter list, ignoring the `&rest` marker while counting rest/dotted params.
func xarErlCountParamsLoop(ps any, acc any) any {
	if (ps == nil) {
		return acc
	} else if pairp(ps) {
		if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
			return xarErlCountParamsLoop(alTail(ps), acc)
		} else {
			return xarErlCountParamsLoop(alTail(ps), alWrap((acc + 1)))
		}
	} else if symbolp(ps) {
		return alWrap((acc + 1))
	} else {
		return acc
	}
}

// Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types, refinement predicates, and `!unique` notes.
func xarErlBindParamsEx(ps any, env any, stbl any, accN any, accT any, accP any, accU any) any {
	if (ps == nil) {
		return alValues(reverse(accN), reverse(accT), reverse(accP), reverse(accU), env)
	} else if pairp(ps) {
		if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
			return xarErlBindParamsEx(alTail(ps), env, stbl, accN, accT, accP, accU)
		} else {
			sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(ps))
			nm, env2 := xarErlAllocVar(sym, env)
			tys := func() any { if alTruthy(hasTy) { return xarErlRenderType(ty, env, stbl, nil) }; return nil }()
			naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
			naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
			return xarErlBindParamsEx(alTail(ps), env2, stbl, alCons(nm, accN), alCons(tys, accT), naccP, naccU)
		}
	} else if symbolp(ps) {
		nm, env2 := xarErlAllocVar(ps, env)
		return alValues(reverse(alCons(nm, accN)), reverse(alCons(nil, accT)), reverse(accP), reverse(accU), env2)
	} else {
		return alValues(reverse(accN), reverse(accT), reverse(accP), reverse(accU), env)
	}
}

// Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings.
func xarErlRenderTypeList(tys any, env any, stbl any, tpset any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xarErlRenderTypeList(alTail(tys), env, stbl, tpset, alCons(xarErlRenderType(alHead(tys), env, stbl, tpset), acc))
	}
}

// Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
// returning `(values rendered-name is-remote)`.
func xarErlResolveTypeAtom(raw any, env any, stbl any) (any, any) {
	kw := xarErlEnvKw(env)
	n := alLen(raw)
	sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
	if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(alSub(raw, 0, sl), kw))) {
		pfx := stringDowncase(alSub(raw, 0, sl))
		mem := alSub(raw, alWrap((sl + 1)), n)
		al := xarErlEnvAliases(env)
		tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
		if alTruthy(xarInlineModP(tm, stbl)) {
			return xarErlFlatFnName(mem, tm, kw, stbl), nil
		} else {
			return alCat(xarErlModAtom(tm, kw), ":", xarErlAtomIdent(mem, kw)), true
		}
	} else {
		low := stringDowncase(raw)
		cm := xarErlEnvCurmod(env)
		if ((!(cm == nil)) && alTruthy(xarModHasTypeP(cm, low, stbl))) {
			return xarErlFlatFnName(raw, cm, kw, stbl), nil
		} else if alTruthy(func() any {
			uq := xarErlEnvUnqual(env)
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
			return alAnd(
				(!(tm == nil)),
				func() any {
					return alAnd(xarInlineModP(tm, stbl), func() any { return xarModHasTypeP(tm, low, stbl) })
				},
			)
		}()) {
			return xarErlFlatFnName(raw, alGet(xarErlEnvUnqual(env), low), kw, stbl), nil
		} else {
			return xarErlAtomIdent(low, kw), nil
		}
	}
}

// Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`.
func xarErlTvarName(tp any) any {
	v := xarErlVarBase(tp)
	if alEqual(v, "_") {
		return "_V"
	} else {
		return v
	}
}

// Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.).
func xarErlRenderType(ty any, env any, stbl any, tpset any) any {
	effTp := xarEffTpset(tpset, stbl)
	if symbolp(ty) {
		isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		rawSym := func() any { if alTruthy(isb) { return alSub(alStr(ty), 1, alLen(alStr(ty))) }; return alStr(ty) }()
		if ((!(effTp == nil)) && alHas(effTp, nm)) {
			return xarErlTvarName(nm)
		} else if (alEqual(nm, "i64") || alEqual(nm, "int") || alEqual(nm, "fixnum")) {
			return "integer()"
		} else if alTruthy(xarStrEq2(nm, "f64", "float")) {
			return "float()"
		} else if alTruthy(xarStrEq2(nm, "bool", "boolean")) {
			return "boolean()"
		} else if (alEqual(nm, "str") || alEqual(nm, "string") || alEqual(nm, "slice")) {
			return "string()"
		} else if alTruthy(xarStrEq2(nm, "sym", "symbol")) {
			return "atom()"
		} else if alEqual(nm, "pid") {
			return "pid()"
		} else if (alEqual(nm, "any") || alEqual(nm, "val") || alEqual(nm, "t")) {
			return "any()"
		} else if (alEqual(nm, "f64-vec") || alEqual(nm, "f32-vec")) {
			return "list(float())"
		} else if (alEqual(nm, "i64-vec") || alEqual(nm, "i32-vec") || alEqual(nm, "u8-vec")) {
			return "list(integer())"
		} else if (alEqual(nm, "list") || alEqual(nm, "vec") || alEqual(nm, "vector") || alEqual(nm, "pvec")) {
			return "list()"
		} else if alEqual(nm, "map") {
			return "map()"
		} else if alEqual(nm, "pair") {
			return "{any(), any()}"
		} else {
			tatom, _rem := xarErlResolveTypeAtom(rawSym, env, stbl)
			return alCat(tatom, "()")
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		rawHd := func() any { if alTruthy(isb) { return alSub(alStr(alHead(ty)), 1, alLen(alStr(alHead(ty)))) }; return alStr(alHead(ty)) }()
		if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			el := func() any { if pairp(args) { return xarErlRenderType(alHead(args), env, stbl, effTp) }; return "any()" }()
			return alCat("list(", el, ")")
		} else if alEqual(hn, "map") {
			kt := func() any { if pairp(args) { return xarErlRenderType(alHead(args), env, stbl, effTp) }; return "any()" }()
			vt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlRenderType(alHead(alTail(args)), env, stbl, effTp) }; return "any()" }()
			return alCat("#{", kt, " => ", vt, "}")
		} else if alEqual(hn, "pair") {
			at := func() any { if pairp(args) { return xarErlRenderType(alHead(args), env, stbl, effTp) }; return "any()" }()
			bt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlRenderType(alHead(alTail(args)), env, stbl, effTp) }; return "any()" }()
			return alCat("{", at, ", ", bt, "}")
		} else if alEqual(hn, "values") {
			ts := xarErlRenderTypeList(args, env, stbl, effTp, nil)
			if (ts == nil) {
				return "{values}"
			} else {
				return alCat("{values, ", stringJoin(ts, ", "), "}")
			}
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			ps := func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarErlRenderTypeList(alHead(args), env, stbl, effTp, nil) }; return nil }()
			rt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlRenderType(alHead(alTail(args)), env, stbl, effTp) }; return "any()" }()
			return alCat("fun((", stringJoin(ps, ", "), ") -> ", rt, ")")
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarErlRenderType(alHead(args), env, stbl, effTp)
			} else {
				return "any()"
			}
		} else {
			tatom, _rem := xarErlResolveTypeAtom(rawHd, env, stbl)
			ts := xarErlRenderTypeList(args, env, stbl, effTp, nil)
			return alCat(tatom, "(", stringJoin(ts, ", "), ")")
		}
	} else {
		return "any()"
	}
}

// Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list.
func xarErlCollectFunsLoop(forms any, curmod any, kw any, stbl any, funs any, vars any, exps any, expSeen any) (any, any, any) {
	if (forms == nil) {
		return funs, vars, reverse(exps)
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs, vars, exps, expSeen)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mlow := stringDowncase(alStr(alHead(alTail(f))))
				f1, v1, e1 := xarErlCollectFunsLoop(alTail(alTail(f)), mlow, kw, stbl, funs, vars, nil, expSeen)
				exps2 := xarRevAppend(e1, exps)
				seen2 := xarErlAddSeenList(e1, expSeen)
				return xarErlCollectFunsLoop(rem, curmod, kw, stbl, f1, v1, exps2, seen2)
			} else if ((flen >= 3) &&
				(((alEqual(hn, "def") ||
							alEqual(hn, "defun") ||
							alEqual(hn, "def-") ||
							alEqual(hn, "defun-local")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				_fsym, raw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				low := stringDowncase(raw)
				arity := xarErlCountParamsLoop(alHead(alTail(alTail(f))), 0)
				ename := xarErlFlatFnName(raw, curmod, kw, stbl)
				key := func() any { if (curmod == nil) { return low }; return alCat(curmod, "/", low) }()
				eaKey := alCat(ename, "/", alStr(arity))
				funs1 := alPut(alPut(funs, key, alCons(ename, arity)), alCat("__def_", eaKey), true)
				isPub := xarStrEq2(hn, "def", "defun")
				addExp := alAnd(isPub, func() any { return (!(alHas(expSeen, eaKey))) })
				return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs1, vars, func() any { if alTruthy(addExp) { return alCons(eaKey, exps) }; return exps }(), func() any { if alTruthy(addExp) { return alPut(expSeen, eaKey, true) }; return expSeen }())
			} else if (alEqual(hn, "defvar") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				raw := alStr(alHead(alTail(f)))
				low := stringDowncase(raw)
				ename := xarErlFlatFnName(raw, curmod, kw, stbl)
				key := func() any { if (curmod == nil) { return low }; return alCat(curmod, "/", low) }()
				eaKey := alCat(ename, "/0")
				funs1 := alPut(funs, alCat("__def_", eaKey), true)
				vars1 := alPut(vars, key, ename)
				return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs1, vars1, exps, expSeen)
			} else {
				return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs, vars, exps, expSeen)
			}
		}
	}
}

// Insert a list of exported `name/arity` keys into the export deduplication map.
func xarErlAddSeenList(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xarErlAddSeenList(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call.
func xarErlResolveCallTarget(raw any, env any, stbl any) any {
	kw := xarErlEnvKw(env)
	n := alLen(raw)
	sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
	if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(alSub(raw, 0, sl), kw))) {
		pfx := stringDowncase(alSub(raw, 0, sl))
		mem := alSub(raw, alWrap((sl + 1)), n)
		al := xarErlEnvAliases(env)
		tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
		if alTruthy(xarInlineModP(tm, stbl)) {
			return xarErlFlatFnName(mem, tm, kw, stbl)
		} else {
			return alCat(xarErlModAtom(tm, kw), ":", xarErlAtomIdent(mem, kw))
		}
	} else {
		low := stringDowncase(raw)
		cm := xarErlEnvCurmod(env)
		if ((!(cm == nil)) && alTruthy(xarModHasDefP(cm, low, stbl))) {
			return xarErlFlatFnName(raw, cm, kw, stbl)
		} else if alTruthy(func() any {
			uq := xarErlEnvUnqual(env)
			return alAnd(
				(!(uq == nil)),
				func() any {
					return alAnd((!(alGet(uq, low) == nil)), func() any { return xarInlineModP(alGet(uq, low), stbl) })
				},
			)
		}()) {
			return xarErlFlatFnName(raw, alGet(xarErlEnvUnqual(env), low), kw, stbl)
		} else {
			return xarErlAtomIdent(raw, kw)
		}
	}
}

// Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`.
func xarErlLookupFunEntry(raw any, env any, stbl any) any {
	funs := xarErlEnvFuns(env)
	kw := xarErlEnvKw(env)
	n := alLen(raw)
	sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
	if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(alSub(raw, 0, sl), kw))) {
		pfx := stringDowncase(alSub(raw, 0, sl))
		meml := stringDowncase(alSub(raw, alWrap((sl + 1)), n))
		al := xarErlEnvAliases(env)
		tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
		return alGet(funs, alCat(tm, "/", meml))
	} else {
		low := stringDowncase(raw)
		cm := xarErlEnvCurmod(env)
		hitCm := func() any { if (cm == nil) { return nil }; return alGet(funs, alCat(cm, "/", low)) }()
		if (!(hitCm == nil)) {
			return hitCm
		} else {
			uq := xarErlEnvUnqual(env)
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
			hitUq := func() any { if (tm == nil) { return nil }; return alGet(funs, alCat(tm, "/", low)) }()
			if (!(hitUq == nil)) {
				return hitUq
			} else {
				return alGet(funs, low)
			}
		}
	}
}

// Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`.
func xarErlLookupVarDef(raw any, env any) any {
	vars := xarErlEnvVars(env)
	low := stringDowncase(raw)
	cm := xarErlEnvCurmod(env)
	hitCm := func() any { if (cm == nil) { return nil }; return alGet(vars, alCat(cm, "/", low)) }()
	if (!(hitCm == nil)) {
		return hitCm
	} else {
		return alGet(vars, low)
	}
}

// Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result)
func xarErlAdtTag(vmem any, kw any) any {
	return xarErlAtomIdent(vmem, kw)
}

// Resolve struct record name atom
func xarErlStructRecName(raw any, env any, stbl any) any {
	kw := xarErlEnvKw(env)
	key := xarStblResolveKey(raw, env, stbl)
	if (key == nil) {
		return xarErlAtomIdent(raw, kw)
	} else {
		sl := xarLastSlashLoop(key, 0, alLen(key), -1)
		if ((sl > 0) && (alWrap((sl + 1)) < alLen(key))) {
			tm := alSub(key, 0, sl)
			mem := alSub(key, alWrap((sl + 1)), alLen(key))
			return xarErlFlatFnName(mem, tm, kw, stbl)
		} else {
			return xarErlAtomIdent(key, kw)
		}
	}
}

// Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails.
func xarErlQuoteList(xs any, kw any, acc any) any {
	if (xs == nil) {
		return xarFmtDelim("[", "]", reverse(acc), "    ", nil, 100)
	} else if (pairp(xs) && (!(symbolp(alHead(xs)) && alEq(alHead(xs), alSym("__xa_vec_lit"))))) {
		return xarErlQuoteList(alTail(xs), kw, alCons(xarErlRenderQuote(alHead(xs), kw), acc))
	} else {
		tailS := xarErlRenderQuote(xs, kw)
		return alCat("[", stringJoin(reverse(acc), ", "), " | ", tailS, "]")
	}
}

// Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists).
func xarErlRenderQuote(q any, kw any) any {
	if (q == nil) {
		return "nil"
	} else if alEq(q, true) {
		return "true"
	} else if numberp(q) {
		return alStr(q)
	} else if f64p(q) {
		return xarErlF64Lit(q)
	} else if stringp(q) {
		return xarErlEscapeStr(q)
	} else if symbolp(q) {
		return xarErlAtomLit(alStr(q), kw)
	} else if vecp(q) {
		return alCat("{al_vec, ", xarErlQuoteList(xarVecToList(q), kw, nil), "}")
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			return alCat("{al_vec, ", xarErlQuoteList(alTail(q), kw, nil), "}")
		} else {
			return xarErlQuoteList(q, kw, nil)
		}
	} else {
		return xarErlEscapeStr(formatSexp(q))
	}
}

// Quasiquote renderer: handles (unquote x) and (unquote-splicing xs)
func xarErlQqListHasSpliceP(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if (pairp(alHead(xs)) &&
		symbolp(alHead(alHead(xs))) &&
		alEq(alHead(alHead(xs)), alSym("unquote-splicing"))) {
		return true
	} else {
		return xarErlQqListHasSpliceP(alTail(xs))
	}
}

// Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression.
func xarErlQqPlainList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return alValues(alCat("[", stringJoin(reverse(acc), ", "), "]"), xarErlEnvUsed(env))
	} else if pairp(xs) {
		s, u1 := xarErlRenderQq(alHead(xs), env, stbl)
		return xarErlQqPlainList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
	} else {
		ts, u1 := xarErlRenderQq(xs, env, stbl)
		return alValues(alCat("[", stringJoin(reverse(acc), ", "), " | ", ts, "]"), u1)
	}
}

// Render a quasiquoted list containing `unquote-splicing` by concatenating singleton lists and spliced subexpressions with `++`.
func xarErlQqSpliceParts(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return alValues(alCat("(", stringJoin(reverse(acc), " ++ "), ")"), xarErlEnvUsed(env))
	} else if pairp(xs) {
		it := alHead(xs)
		if (pairp(it) &&
			symbolp(alHead(it)) &&
			alEq(alHead(it), alSym("unquote-splicing")) &&
			pairp(alTail(it))) {
			s, u1 := xarErlExpr(alHead(alTail(it)), env, stbl, nil, 0)
			return xarErlQqSpliceParts(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
		} else {
			s, u1 := xarErlRenderQq(it, env, stbl)
			return xarErlQqSpliceParts(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(alCat("[", s, "]"), acc))
		}
	} else {
		ts, u1 := xarErlRenderQq(xs, env, stbl)
		return alValues(alCat("(", stringJoin(reverse(alCons(ts, acc)), " ++ "), ")"), u1)
	}
}

// Render a quasiquoted template into Erlang expressions, evaluating unquoted forms directly and splicing with `++`.
func xarErlRenderQq(q any, env any, stbl any) any {
	kw := xarErlEnvKw(env)
	u := xarErlEnvUsed(env)
	if (q == nil) {
		return alValues("nil", u)
	} else if alEq(q, true) {
		return alValues("true", u)
	} else if numberp(q) {
		return alValues(alStr(q), u)
	} else if f64p(q) {
		return alValues(xarErlF64Lit(q), u)
	} else if stringp(q) {
		return alValues(xarErlEscapeStr(q), u)
	} else if symbolp(q) {
		return alValues(xarErlAtomLit(alStr(q), kw), u)
	} else if pairp(q) {
		if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote")) && pairp(alTail(q))) {
			return xarErlExpr(alHead(alTail(q)), env, stbl, nil, 0)
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("unquote-splicing")) && pairp(alTail(q))) {
			return xarErlExpr(alHead(alTail(q)), env, stbl, nil, 0)
		} else if (symbolp(alHead(q)) && alEq(alHead(q), alSym("__xa_vec_lit"))) {
			ls, u1 := xarErlQqPlainList(alTail(q), env, stbl, nil)
			return alValues(alCat("al_vec(", ls, ")"), u1)
		} else if alTruthy(xarErlQqListHasSpliceP(q)) {
			return xarErlQqSpliceParts(q, env, stbl, nil)
		} else {
			return xarErlQqPlainList(q, env, stbl, nil)
		}
	} else {
		return alValues(xarErlEscapeStr(formatSexp(q)), u)
	}
}

// Return the set of Alien comparison and type-predicate heads guaranteed to evaluate to Erlang `true`/`false`.
func xarErlBoolHeads() any {
	return xarListToSet([]any{
		"<",
		"<=",
		">",
		">=",
		"=",
		"fx<",
		"fx<=",
		"fx>",
		"fx>=",
		"fx=",
		"f64<",
		"f64>",
		"f64<=",
		"f64>=",
		"f64=",
		"eq",
		"equal",
		"null",
		"not",
		"pairp",
		"symbolp",
		"numberp",
		"stringp",
		"vecp",
		"f64p",
		"mapp",
		"pidp",
		"has",
		"map-has",
		"futurep",
		"i64-vecp",
		"f64-vecp",
		"f32-vecp",
		"i32-vecp",
		"u8-vecp",
	})
}

// Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted.
func xarErlStaticBoolP(expr any, env any) any {
	if alEq(expr, true) {
		return true
	} else if (!pairp(expr)) {
		return nil
	} else if (!symbolp(alHead(expr))) {
		return nil
	} else {
		hn := alStr(alHead(expr))
		if (!(alGet(xarErlEnvRmap(env), hn) == nil)) {
			return nil
		} else if alTruthy(xarStrEq2(hn, "and", "or")) {
			return alAnd(
				xarProperListP(alTail(expr)),
				func() any {
					return xarErlAllStaticBoolP(alTail(expr), env)
				},
			)
		} else {
			return alHas(xarErlBoolHeads(), hn)
		}
	}
}

// Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices.
func xarErlAllStaticBoolP(xs any, env any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xarErlStaticBoolP(alHead(xs), env)) {
		return xarErlAllStaticBoolP(alTail(xs), env)
	} else {
		return nil
	}
}

// Return the set of Alien operators and predicates that translate to legal Erlang `when` guard expressions.
func xarErlGuardOps() any {
	return xarListToSet([]any{
		"<",
		"<=",
		">",
		">=",
		"=",
		"fx<",
		"fx<=",
		"fx>",
		"fx>=",
		"fx=",
		"f64<",
		"f64>",
		"f64<=",
		"f64>=",
		"f64=",
		"eq",
		"equal",
		"+",
		"-",
		"*",
		"f64+",
		"f64-",
		"f64*",
		"not",
		"and",
		"or",
		"null",
		"numberp",
		"f64p",
		"pairp",
		"symbolp",
		"mapp",
		"pidp",
		"vecp",
		"stringp",
	})
}

// Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe.
func xarErlGuardArgsSafeP(xs any, env any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return alAnd(
			xarErlGuardSafeP(alHead(xs), env),
			func() any {
				return xarErlGuardArgsSafeP(alTail(xs), env)
			},
		)
	} else {
		return nil
	}
}

// Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without violating BEAM guard restrictions.
func xarErlGuardSafeP(expr any, env any) any {
	if ((expr == nil) || alEq(expr, true) || numberp(expr) || f64p(expr) || stringp(expr)) {
		return true
	} else if symbolp(expr) {
		return (!(alGet(xarErlEnvRmap(env), alStr(expr)) == nil))
	} else if (pairp(expr) && symbolp(alHead(expr))) {
		hn := alStr(alHead(expr))
		args := alTail(expr)
		if alEqual(hn, "quote") {
			return true
		} else if (!(alGet(xarErlEnvRmap(env), hn) == nil)) {
			return nil
		} else if (alEqual(hn, "null") || alEqual(hn, "pairp") || alEqual(hn, "vecp")) {
			return alAnd(
				(xarProperListLen(args) == 1),
				func() any {
					return alAnd(xarAtomExprP(alHead(args)), func() any { return xarErlGuardSafeP(alHead(args), env) })
				},
			)
		} else if (alHas(xarErlGuardOps(), hn) && alTruthy(xarProperListP(args))) {
			return xarErlGuardArgsSafeP(args, env)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Render a boolean condition expression (always evaluates to true/false)
func xarErlCondList(xs any, env any, stbl any, acc any) (any, any) {
	if (xs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		s, u1 := xarErlCond(alHead(xs), env, stbl)
		return xarErlCondList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
	}
}

// Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`.
func xarErlCond(expr any, env any, stbl any) any {
	hn := func() any { if (pairp(expr) && symbolp(alHead(expr))) { return alStr(alHead(expr)) }; return "" }()
	local := (!(alGet(xarErlEnvRmap(env), hn) == nil))
	args := func() any { if pairp(expr) { return alTail(expr) }; return nil }()
	n := xarProperListLen(args)
	if ((!alTruthy(local)) && alEqual(hn, "not") && (n == 1)) {
		s, u1 := xarErlCond(alHead(args), env, stbl)
		return alValues(alCat("(not ", s, ")"), u1)
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n >= 2)) {
		parts, u1 := xarErlCondList(args, env, stbl, nil)
		op := func() any { if alEqual(hn, "and") { return "andalso" }; return "orelse" }()
		return alValues(xarFmtBinChain(parts, op, "    ", 96), u1)
	} else {
		s, u1 := xarErlExpr(expr, env, stbl, nil, 0)
		if alTruthy(xarErlStaticBoolP(expr, env)) {
			return alValues(s, u1)
		} else {
			return alValues(alCat("al_truthy(", s, ")"), u1)
		}
	}
}

// Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context.
func xarErlGuardExprList(xs any, env any, stbl any, acc any) (any, any) {
	if (xs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		s, u1 := xarErlGuardExpr(alHead(xs), env, stbl)
		return xarErlGuardExprList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
	}
}

// Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
// using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
func xarErlGuardExpr(expr any, env any, stbl any) any {
	hn := func() any { if (pairp(expr) && symbolp(alHead(expr))) { return alStr(alHead(expr)) }; return "" }()
	local := (!(alGet(xarErlEnvRmap(env), hn) == nil))
	args := func() any { if pairp(expr) { return alTail(expr) }; return nil }()
	n := xarProperListLen(args)
	if ((!alTruthy(local)) && alEqual(hn, "not") && (n == 1)) {
		s, u1 := xarErlGuardExpr(alHead(args), env, stbl)
		return alValues(alCat("(not ", s, ")"), u1)
	} else if ((!alTruthy(local)) && alEqual(hn, "and") && (n == 0)) {
		return alValues("true", xarErlEnvUsed(env))
	} else if ((!alTruthy(local)) && alEqual(hn, "or") && (n == 0)) {
		return alValues("false", xarErlEnvUsed(env))
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n == 1)) {
		return xarErlGuardExpr(alHead(args), env, stbl)
	} else if ((!alTruthy(local)) && alTruthy(xarStrEq2(hn, "and", "or")) && (n >= 2)) {
		parts, u1 := xarErlGuardExprList(args, env, stbl, nil)
		op := func() any { if alEqual(hn, "and") { return " andalso " }; return " orelse " }()
		return alValues(alCat("(", stringJoin(parts, op), ")"), u1)
	} else {
		s, u1 := xarErlExpr(expr, env, stbl, nil, 0)
		if alTruthy(xarErlStaticBoolP(expr, env)) {
			return alValues(s, u1)
		} else {
			return alValues(alCat("((", s, " =/= nil) andalso (", s, " =/= false))"), u1)
		}
	}
}

// Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses.
func xarErlPatExpandList(pats any, acc any) any {
	if (pats == nil) {
		return []any{reverse(acc)}
	} else {
		alts := xarErlExpandOrPat(alHead(pats))
		return xarErlPatExpandListAlts(alts, alTail(pats), acc, nil)
	}
}

// Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments.
func xarErlPatExpandListAlts(alts any, rem any, acc any, out any) any {
	if (alts == nil) {
		return out
	} else {
		sub := xarErlPatExpandList(rem, alCons(alHead(alts), acc))
		return xarErlPatExpandListAlts(alTail(alts), rem, acc, xarAppendFast(out, sub))
	}
}

// Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns.
func xarErlExpandOrList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xarErlExpandOrList(alTail(xs), xarAppendFast(acc, xarErlExpandOrPat(alHead(xs))))
	}
}

// Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts.
func xarErlExpandOrPat(pat any) any {
	if (!pairp(pat)) {
		return []any{pat}
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
		return []any{pat}
	} else if (symbolp(alHead(pat)) &&
		alEq(alHead(pat), alSym("or")) &&
		alTruthy(xarProperListP(alTail(pat)))) {
		if (alTail(pat) == nil) {
			return []any{alSym("_")}
		} else {
			return xarErlExpandOrList(alTail(pat), nil)
		}
	} else if (symbolp(alHead(pat)) && alTruthy(xarProperListP(alTail(pat)))) {
		argLists := xarErlPatExpandList(alTail(pat), nil)
		return xarErlPrependHead(alHead(pat), argLists, nil)
	} else {
		return []any{pat}
	}
}

// Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion.
func xarErlPrependHead(hd any, argLists any, acc any) any {
	if (argLists == nil) {
		return reverse(acc)
	} else {
		return xarErlPrependHead(hd, alTail(argLists), alCons(alCons(hd, alHead(argLists)), acc))
	}
}

// Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks.
func xarErlPatList(pats any, env any, stbl any, isAdt any, pvars any, acc any) (any, any, any) {
	if (pats == nil) {
		return reverse(acc), env, pvars
	} else {
		ps, env1, pv1 := xarErlRenderPat(alHead(pats), env, stbl, isAdt, pvars)
		return xarErlPatList(alTail(pats), env1, stbl, isAdt, pv1, alCons(ps, acc))
	}
}

// Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots.
func xarErlPatStructFields(fields any, args any, env any, stbl any, isAdt any, pvars any, kw any, acc any) (any, any, any) {
	if ((fields == nil) || (args == nil)) {
		return reverse(acc), env, pvars
	} else {
		fname := xarErlAtomIdent(alStr(alHead(fields)), kw)
		apat := alHead(args)
		if (symbolp(apat) && alEqual(alStr(apat), "_")) {
			return xarErlPatStructFields(alTail(fields), alTail(args), env, stbl, isAdt, pvars, kw, acc)
		} else {
			ps, env1, pv1 := xarErlRenderPat(apat, env, stbl, isAdt, pvars)
			return xarErlPatStructFields(alTail(fields), alTail(args), env1, stbl, isAdt, pv1, kw, alCons(alCat(fname, " = ", ps), acc))
		}
	}
}

// Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax.
func xarErlRenderPat(pat any, env any, stbl any, isAdt any, pvars any) any {
	kw := xarErlEnvKw(env)
	if (pat == nil) {
		return alValues("nil", env, pvars)
	} else if alEq(pat, true) {
		return alValues(func() any { if alTruthy(isAdt) { return "_" }; return "true" }(), env, pvars)
	} else if numberp(pat) {
		return alValues(alStr(pat), env, pvars)
	} else if f64p(pat) {
		return alValues(xarErlF64Lit(pat), env, pvars)
	} else if stringp(pat) {
		return alValues(xarErlEscapeStr(pat), env, pvars)
	} else if symbolp(pat) {
		nm := alStr(pat)
		if alEqual(nm, "_") {
			return alValues("_", env, pvars)
		} else if alEqual(nm, "nil") {
			return alValues("nil", env, pvars)
		} else if alEqual(nm, "t") {
			return alValues(func() any { if alTruthy(isAdt) { return "_" }; return "true" }(), env, pvars)
		} else if alTruthy(xarAdtZeroFieldInP(pat, env, stbl)) {
			_ak, _bk, vmem, _tm := xarResolveAdtVar(nm, env, stbl)
			return alValues(alCat("{", xarErlAdtTag(vmem, kw), "}"), env, pvars)
		} else if (!(alGet(pvars, nm) == nil)) {
			return alValues(alGet(pvars, nm), env, pvars)
		} else {
			vnm, env1 := xarErlAllocVar(pat, env)
			return alValues(vnm, env1, alPut(pvars, nm, vnm))
		}
	} else if (!pairp(pat)) {
		return alValues("_", env, pvars)
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("quote"))) {
		return alValues(xarErlRenderQuote(func() any { if pairp(alTail(pat)) { return alHead(alTail(pat)) }; return nil }(), kw), env, pvars)
	} else if (symbolp(alHead(pat)) && alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		els, env1, pv1 := xarErlPatList(alTail(pat), env, stbl, isAdt, pvars, nil)
		return alValues(alCat("{al_vec, [", stringJoin(els, ", "), "]}"), env1, pv1)
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if (alEqual(hn, "cons") && (xarProperListLen(args) == 2)) {
			hs, env1, pv1 := xarErlRenderPat(alHead(args), env, stbl, isAdt, pvars)
			ts, env2, pv2 := xarErlRenderPat(alHead(alTail(args)), env1, stbl, isAdt, pv1)
			return alValues(alCat("[", hs, " | ", ts, "]"), env2, pv2)
		} else if alEqual(hn, "list") {
			els, env1, pv1 := xarErlPatList(args, env, stbl, isAdt, pvars, nil)
			return alValues(alCat("[", stringJoin(els, ", "), "]"), env1, pv1)
		} else if alEqual(hn, "vec") {
			els, env1, pv1 := xarErlPatList(args, env, stbl, isAdt, pvars, nil)
			return alValues(alCat("{al_vec, [", stringJoin(els, ", "), "]}"), env1, pv1)
		} else if alTruthy(xarAdtCtorHeadP(hn, env, stbl)) {
			_ak, _bk, vmem, _tm := xarResolveAdtVar(hn, env, stbl)
			els, env1, pv1 := xarErlPatList(args, env, stbl, isAdt, pvars, nil)
			tag := xarErlAdtTag(vmem, kw)
			if (els == nil) {
				return alValues(alCat("{", tag, "}"), env1, pv1)
			} else {
				return alValues(alCat("{", tag, ", ", stringJoin(els, ", "), "}"), env1, pv1)
			}
		} else if alTruthy(xarStblHasInP(hn, env, stbl)) {
			rname := xarErlStructRecName(hn, env, stbl)
			fields := xarStblGetFieldsIn(hn, env, stbl)
			fls, env1, pv1 := xarErlPatStructFields(fields, args, env, stbl, isAdt, pvars, kw, nil)
			return alValues(alCat("#", rname, "{", stringJoin(fls, ", "), "}"), env1, pv1)
		} else {
			return alValues("_", env, pvars)
		}
	} else {
		return alValues("_", env, pvars)
	}
}

// Render a list of argument expressions into Erlang expression strings while threading the used-variable set.
func xarErlExprList(xs any, env any, stbl any, acc any) any {
	if (xs == nil) {
		return alValues(reverse(acc), xarErlEnvUsed(env))
	} else if pairp(xs) {
		s, u1 := xarErlExpr(alHead(xs), env, stbl, nil, 0)
		return xarErlExprList(alTail(xs), xarErlEnvWithUsed(env, u1), stbl, alCons(s, acc))
	} else {
		s, u1 := xarErlExpr(xs, env, stbl, nil, 0)
		return alValues(reverse(alCons(s, acc)), u1)
	}
}

// Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence.
func xarErlFoldBin(op any, vals any, acc any) any {
	if (vals == nil) {
		return acc
	} else {
		return xarErlFoldBin(op, alTail(vals), alCat("(", acc, " ", op, " ", alHead(vals), ")"))
	}
}

// Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons.
func xarErlFoldCmp(op any, vals any, acc any) any {
	if ((vals == nil) || (alTail(vals) == nil)) {
		if (acc == nil) {
			return "true"
		} else if (alTail(acc) == nil) {
			return alHead(acc)
		} else {
			return alCat("(", stringJoin(reverse(acc), " andalso "), ")")
		}
	} else {
		return xarErlFoldCmp(op, alTail(vals), alCons(alCat("(", alHead(vals), " ", op, " ", alHead(alTail(vals)), ")"), acc))
	}
}

// Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`).
func xarErlInfixOp(hn any) any {
	if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
		return "+"
	} else if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
		return "-"
	} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
		return "*"
	} else if alEqual(hn, "f64/") {
		return "/"
	} else if alEqual(hn, "fxand") {
		return "band"
	} else if alEqual(hn, "fxor") {
		return "bor"
	} else if alEqual(hn, "fxxor") {
		return "bxor"
	} else if alEqual(hn, "fxshl") {
		return "bsl"
	} else if alEqual(hn, "fxshr") {
		return "bsr"
	} else {
		return nil
	}
}

// Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`).
func xarErlCmpOp(hn any) any {
	if (alEqual(hn, "<") || alEqual(hn, "fx<") || alEqual(hn, "f64<")) {
		return "<"
	} else if (alEqual(hn, "<=") || alEqual(hn, "fx<=") || alEqual(hn, "f64<=")) {
		return "=<"
	} else if (alEqual(hn, ">") || alEqual(hn, "fx>") || alEqual(hn, "f64>")) {
		return ">"
	} else if (alEqual(hn, ">=") || alEqual(hn, "fx>=") || alEqual(hn, "f64>=")) {
		return ">="
	} else if (alEqual(hn, "=") || alEqual(hn, "f64=")) {
		return "=="
	} else if (alEqual(hn, "fx=") || alEqual(hn, "eq") || alEqual(hn, "equal")) {
		return "=:="
	} else {
		return nil
	}
}

// Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end.
func xarErlRenderSeqItems(exprs any, env any, stbl any, lvl any, acc any) (any, any) {
	if (exprs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		isLast := (alTail(exprs) == nil)
		s, u1 := xarErlExpr(alHead(exprs), env, stbl, isLast, lvl)
		return xarErlRenderSeqItems(alTail(exprs), xarErlEnvWithUsed(env, u1), stbl, lvl, alCons(s, acc))
	}
}

// Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed.
func xarErlRenderBody(exprs any, env any, stbl any, inSeq any, lvl any) any {
	pad := xarIndent(lvl)
	if (exprs == nil) {
		return alValues("nil", xarErlEnvUsed(env))
	} else if (alTail(exprs) == nil) {
		return xarErlExpr(alHead(exprs), env, stbl, inSeq, lvl)
	} else {
		items, u1 := xarErlRenderSeqItems(exprs, env, stbl, func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }(), nil)
		sep := alCat(",\n", xarIndent(func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()))
		if alTruthy(inSeq) {
			return alValues(stringJoin(items, sep), u1)
		} else {
			return alValues(alCat("begin\n", xarIndent(alWrap((lvl + 1))), stringJoin(items, sep), "\n", pad, "end"), u1)
		}
	}
}

// let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars)
func xarErlLetPrep(bnds any, outerEnv any, bindEnv any, stbl any, lvl any, acc any) (any, any) {
	if (bnds == nil) {
		return reverse(acc), bindEnv
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr, u1 := xarErlExpr(rhs, xarErlEnvWithUsed(outerEnv, xarErlEnvUsed(bindEnv)), stbl, nil, lvl)
		benv1 := xarErlEnvWithUsed(bindEnv, u1)
		sym, _ht, _ty := xarSplitLetLhs(lhs)
		nm, benv2 := xarErlAllocVar(sym, benv1)
		return xarErlLetPrep(alTail(bnds), outerEnv, benv2, stbl, lvl, alCons(alCat(nm, " = ", rstr), acc))
	}
}

// Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables.
func xarErlRenderLet(bnds any, body any, isPar any, env any, stbl any, inSeq any, lvl any) (any, any) {
	if ((bnds == nil) || (!alTruthy(xarProperListP(bnds)))) {
		return xarErlRenderBody(body, env, stbl, inSeq, lvl)
	} else {
		ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
		assigns, env2 := xarErlLetPrep(bnds, env, env, stbl, ilvl, nil)
		bstr, u2 := xarErlRenderBody(body, env2, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		sep := alCat(",\n", pad)
		cmt := func() any { if alTruthy(isPar) { return alCat("% par-let\n", pad) }; return "" }()
		seq := alCat(cmt, stringJoin(assigns, sep), sep, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	}
}

// let* (sequential bindings)
func xarErlLetstarLoop(bnds any, env any, stbl any, lvl any, acc any) (any, any) {
	if (bnds == nil) {
		return reverse(acc), env
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		rstr, u1 := xarErlExpr(rhs, env, stbl, nil, lvl)
		env1 := xarErlEnvWithUsed(env, u1)
		sym, _ht, _ty := xarSplitLetLhs(lhs)
		nm, env2 := xarErlAllocVar(sym, env1)
		return xarErlLetstarLoop(alTail(bnds), env2, stbl, lvl, alCons(alCat(nm, " = ", rstr), acc))
	}
}

// Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence.
func xarErlRenderLetstar(bnds any, body any, env any, stbl any, inSeq any, lvl any) (any, any) {
	if ((bnds == nil) || (!alTruthy(xarProperListP(bnds)))) {
		return xarErlRenderBody(body, env, stbl, inSeq, lvl)
	} else {
		ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
		assigns, env2 := xarErlLetstarLoop(bnds, env, stbl, ilvl, nil)
		bstr, u2 := xarErlRenderBody(body, env2, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		sep := alCat(",\n", pad)
		seq := alCat(stringJoin(assigns, sep), sep, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	}
}

// bind / mv-let (multiple values via {values, A, B, ...})
func xarErlBindVarsLoop(vars any, env any, acc any) (any, any) {
	if (vars == nil) {
		return reverse(acc), env
	} else {
		sym, _ht, _ty := xarSplitLetLhs(alHead(vars))
		nm, env1 := xarErlAllocVar(sym, env)
		return xarErlBindVarsLoop(alTail(vars), env1, alCons(nm, acc))
	}
}

// Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples.
func xarErlRenderMvlet(vars any, prod any, body any, env any, stbl any, inSeq any, lvl any) (any, any) {
	ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
	pstr, u1 := xarErlExpr(prod, env, stbl, nil, ilvl)
	env1 := xarErlEnvWithUsed(env, u1)
	if ((vars == nil) || (!alTruthy(xarProperListP(vars)))) {
		bstr, u2 := xarErlRenderBody(body, env1, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		seq := alCat("_ = ", pstr, ",\n", pad, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	} else {
		vnames, env2 := xarErlBindVarsLoop(vars, env1, nil)
		bstr, u2 := xarErlRenderBody(body, env2, stbl, true, ilvl)
		pad := xarIndent(ilvl)
		lhs := func() any { if (alTail(vnames) == nil) { return alHead(vnames) }; return alCat("{values, ", stringJoin(vnames, ", "), "}") }()
		seq := alCat(lhs, " = ", pstr, ",\n", pad, bstr)
		if alTruthy(inSeq) {
			return seq, u2
		} else {
			return alCat("begin\n", pad, seq, "\n", xarIndent(lvl), "end"), u2
		}
	}
}

// if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!)
func xarErlFmtBranch(cpad any, head any, bstr any, blvl any) any {
	if alTruthy(xarStrContainsP(bstr, "\n")) {
		return alCat(cpad, head, " ->\n", xarIndent(blvl), bstr)
	} else {
		return alCat(cpad, head, " -> ", bstr)
	}
}

// Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position.
func xarErlRenderIf(tst any, thn any, els any, env any, stbl any, lvl any) (any, any) {
	cstr, u1 := xarErlCond(tst, env, stbl)
	env1 := xarErlEnvWithUsed(env, u1)
	clvl := alWrap((lvl + 1))
	blvl := alWrap((lvl + 2))
	pad := xarIndent(lvl)
	cpad := xarIndent(alWrap((lvl + 1)))
	tstr, u2 := xarErlExpr(thn, env1, stbl, true, blvl)
	estr, u3 := xarErlExpr(els, xarErlEnvWithUsed(env1, u2), stbl, true, blvl)
	return alCat("case ", xarIndentCont(cstr, pad), " of\n", xarErlFmtBranch(cpad, "true", tstr, blvl), ";\n", xarErlFmtBranch(cpad, "false", estr, blvl), "\n", pad, "end"), u3
}

// Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults.
func xarErlRenderCondLoop(clauses any, env any, stbl any, lvl any) (any, any) {
	if (clauses == nil) {
		return "nil", xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderCondLoop(rem, env, stbl, lvl)
		} else {
			test := alHead(cl)
			body := alTail(cl)
			if (alEq(test, true) ||
				alEq(test, alSym("else")) ||
				(pairp(test) && alEq(alHead(test), alSym("quote")) && alEq(alHead(alTail(test)), true))) {
				if (body == nil) {
					return "true", xarErlEnvUsed(env)
				} else {
					return xarErlRenderBody(body, env, stbl, true, lvl)
				}
			} else if (body == nil) {
				ts, u1 := xarErlExpr(test, env, stbl, nil, 0)
				vnm, env1 := xarErlFreshTmp("AlCond", xarErlEnvWithUsed(env, u1))
				restS, u2 := xarErlRenderCondLoop(rem, env1, stbl, alWrap((lvl + 1)))
				pad := xarIndent(lvl)
				cpad := xarIndent(alWrap((lvl + 1)))
				return alCat("case ", ts, " of\n", cpad, vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, ";\n", cpad, "_ -> ", restS, "\n", pad, "end"), u2
			} else {
				cstr, u1 := xarErlCond(test, env, stbl)
				env1 := xarErlEnvWithUsed(env, u1)
				clvl := alWrap((lvl + 1))
				pad := xarIndent(lvl)
				cpad := xarIndent(alWrap((lvl + 1)))
				bstr, u2 := xarErlRenderBody(body, env1, stbl, true, clvl)
				restS, u3 := xarErlRenderCondLoop(rem, xarErlEnvWithUsed(env1, u2), stbl, clvl)
				return alCat("case ", xarIndentCont(cstr, pad), " of\n", cpad, "true -> ", bstr, ";\n", cpad, "false -> ", restS, "\n", pad, "end"), u3
			}
		}
	}
}

// Format an Erlang delimited list or argument list (never emitting a trailing comma) aligned to indent LVL.
func xarErlFmtDelim(open string, close_2 string, items XarStrList, lvl int64, limit int64) string {
	return xarIndentCont(xarFmtDelim(open, close_2, items, "    ", nil, limit), xarIndent(lvl))
}

// and / or in value position (preserves Alien deciding-operand semantics)
func xarErlRenderAndor(hn any, args any, env any, stbl any, lvl any) any {
	n := xarProperListLen(args)
	pad := xarIndent(lvl)
	cpad := xarIndent(alWrap((lvl + 1)))
	bpad := xarIndent(alWrap((lvl + 2)))
	if (n == 0) {
		return alValues(func() any { if alEqual(hn, "and") { return "true" }; return "nil" }(), xarErlEnvUsed(env))
	} else if (n == 1) {
		return xarErlExpr(alHead(args), env, stbl, nil, lvl)
	} else if alTruthy(xarErlAllStaticBoolP(args, env)) {
		parts, u1 := xarErlExprList(args, env, stbl, nil)
		op := func() any { if alEqual(hn, "and") { return "andalso" }; return "orelse" }()
		return alValues(xarIndentCont(xarFmtBinChain(parts, op, "    ", 96), pad), u1)
	} else if alEqual(hn, "and") {
		cstr, u1 := xarErlCond(alHead(args), env, stbl)
		rstr, u2 := xarErlRenderAndor(hn, alTail(args), xarErlEnvWithUsed(env, u1), stbl, alWrap((lvl + 2)))
		inline := alCat("case ", cstr, " of true -> ", rstr, "; false -> nil end")
		if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
			return alValues(inline, u2)
		} else {
			return alValues(alCat("case ", xarIndentCont(cstr, pad), " of\n", cpad, "true ->\n", bpad, rstr, ";\n", cpad, "false -> nil\n", pad, "end"), u2)
		}
	} else {
		fstr, u1 := xarErlExpr(alHead(args), env, stbl, nil, lvl)
		vnm, env1 := xarErlFreshTmp("AlOr", xarErlEnvWithUsed(env, u1))
		rstr, u2 := xarErlRenderAndor(hn, alTail(args), env1, stbl, alWrap((lvl + 2)))
		inline := alCat("case ", fstr, " of ", vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, "; _ -> ", rstr, " end")
		if ((alLen(inline) <= 96) && (stringFind(inline, "\n", 0) < 0)) {
			return alValues(inline, u2)
		} else {
			return alValues(alCat("case ", fstr, " of\n", cpad, vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, ";\n", cpad, "_ ->\n", bpad, rstr, "\n", pad, "end"), u2)
		}
	}
}

// case (Alien multi-key equality dispatch)
func xarErlCaseGuardList(vnm any, keys any, kw any, acc any) any {
	if (keys == nil) {
		return stringJoin(reverse(acc), "; ")
	} else {
		return xarErlCaseGuardList(vnm, alTail(keys), kw, alCons(alCat(vnm, " =:= ", xarErlRenderQuote(alHead(keys), kw)), acc))
	}
}

// Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults.
func xarErlRenderCaseClauses(clauses any, env any, stbl any, lvl any, hasDef any, acc any) (any, any) {
	if ((clauses == nil) || alTruthy(hasDef)) {
		cpad := xarIndent(alWrap((lvl + 1)))
		finalAcc := func() any { if alTruthy(hasDef) { return acc }; return alCons(alCat(cpad, "_ -> nil"), acc) }()
		return reverse(finalAcc), xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderCaseClauses(rem, env, stbl, lvl, hasDef, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			cpad := xarIndent(alWrap((lvl + 1)))
			kw := xarErlEnvKw(env)
			if alTruthy(xarCaseDefaultP(kpat)) {
				bstr, u1 := xarErlRenderBody(body, env, stbl, true, alWrap((lvl + 1)))
				return xarErlRenderCaseClauses(nil, xarErlEnvWithUsed(env, u1), stbl, lvl, true, alCons(alCat(cpad, "_ -> ", bstr), acc))
			} else if (xarCaseKeys(kpat) == nil) {
				return xarErlRenderCaseClauses(rem, env, stbl, lvl, nil, acc)
			} else {
				keys := xarCaseKeys(kpat)
				if (alTail(keys) == nil) {
					klit := xarErlRenderQuote(alHead(keys), kw)
					bstr, u1 := xarErlRenderBody(body, env, stbl, true, alWrap((lvl + 1)))
					return xarErlRenderCaseClauses(rem, xarErlEnvWithUsed(env, u1), stbl, lvl, nil, alCons(alCat(cpad, klit, " -> ", bstr), acc))
				} else {
					vnm, env1 := xarErlFreshTmp("AlCase", env)
					grd := xarErlCaseGuardList(vnm, keys, kw, nil)
					bstr, u1 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
					return xarErlRenderCaseClauses(rem, xarErlEnvWithUsed(env1, u1), stbl, lvl, nil, alCons(alCat(cpad, vnm, " when ", grd, " -> ", bstr), acc))
				}
			}
		}
	}
}

// Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty.
func xarErlRenderCase(scrut any, clauses any, env any, stbl any, lvl any) (any, any) {
	sstr, u1 := xarErlExpr(scrut, env, stbl, nil, 0)
	env1 := xarErlEnvWithUsed(env, u1)
	pad := xarIndent(lvl)
	if (clauses == nil) {
		return alCat("begin _ = ", sstr, ", nil end"), u1
	} else {
		cls, u2 := xarErlRenderCaseClauses(clauses, env1, stbl, lvl, nil, nil)
		return alCat("case ", sstr, " of\n", stringJoin(cls, ";\n"), "\n", pad, "end"), u2
	}
}

// match (Alien structural/ADT pattern matching with :when guards and or-patterns)
func xarErlPatIsWildP(pat any, env any, stbl any, isAdt any) any {
	if alEq(pat, alSym("_")) {
		return true
	} else if alEq(pat, alSym("else")) {
		return true
	} else if (alTruthy(isAdt) && alEq(pat, true)) {
		return true
	} else if symbolp(pat) {
		nm := alStr(pat)
		return ((!(alEqual(nm, "nil"))) &&
			(!(alEqual(nm, "t"))) &&
			(!(alTruthy(xarAdtZeroFieldInP(pat, env, stbl)))))
	} else {
		return nil
	}
}

// Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks.
func xarErlRenderMatchAlts(alts any, hasG any, guard any, body any, remClauses any, env any, stbl any, isAdt any, lvl any, acc any) (any, any) {
	if (alts == nil) {
		return acc, xarErlEnvUsed(env)
	} else {
		pat := alHead(alts)
		cpad := xarIndent(alWrap((lvl + 1)))
		pstr, env1, _pv := xarErlRenderPat(pat, env, stbl, isAdt, map[any]any{})
		if (!alTruthy(hasG)) {
			bstr, u2 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
			return xarErlRenderMatchAlts(alTail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u2), stbl, isAdt, lvl, alCons(alCat(cpad, pstr, " -> ", bstr), acc))
		} else if alTruthy(xarErlGuardSafeP(guard, env1)) {
			gstr, u2 := xarErlGuardExpr(guard, env1, stbl)
			bstr, u3 := xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, alWrap((lvl + 1)))
			return xarErlRenderMatchAlts(alTail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u3), stbl, isAdt, lvl, alCons(alCat(cpad, pstr, " when ", gstr, " -> ", bstr), acc))
		} else {
			gstr, u2 := xarErlCond(guard, env1, stbl)
			env2 := xarErlEnvWithUsed(env1, u2)
			bstr, u3 := xarErlRenderBody(body, env2, stbl, true, alWrap((lvl + 2)))
			vnm, env3 := xarErlFreshTmp("AlVal", xarErlEnvWithUsed(env, u3))
			fstr, u4 := func() any { if (remClauses == nil) { return alValues("nil", xarErlEnvUsed(env3)) }; return xarErlRenderMatchOnVar(vnm, remClauses, env3, stbl, isAdt, alWrap((lvl + 2))) }()
			pbind := func() any { if alEqual(pstr, "_") { return vnm }; return alCat(pstr, " = ", vnm) }()
			bpad := xarIndent(alWrap((lvl + 2)))
			clS := alCat(cpad, pbind, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end")
			return xarErlRenderMatchAlts(alTail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u4), stbl, isAdt, lvl, alCons(clS, acc))
		}
	}
}

// Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive.
func xarErlRenderMatchClauses(clauses any, env any, stbl any, isAdt any, lvl any, hasWild any, acc any) (any, any) {
	if ((clauses == nil) || alTruthy(hasWild)) {
		cpad := xarIndent(alWrap((lvl + 1)))
		finalAcc := func() any { if alTruthy(hasWild) { return acc }; return alCons(alCat(cpad, "_ -> nil"), acc) }()
		return reverse(finalAcc), xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderMatchClauses(rem, env, stbl, isAdt, lvl, hasWild, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			alts := xarErlExpandOrPat(pat)
			wildNow := alAnd((!alTruthy(hasG)), func() any { return xarErlPatIsWildP(pat, env, stbl, isAdt) })
			acc1, u1 := xarErlRenderMatchAlts(alts, hasG, guard, body, rem, env, stbl, isAdt, lvl, acc)
			return xarErlRenderMatchClauses(func() any { if alTruthy(wildNow) { return nil }; return rem }(), xarErlEnvWithUsed(env, u1), stbl, isAdt, lvl, wildNow, acc1)
		}
	}
}

// Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false.
func xarErlRenderMatchOnVar(vnm any, clauses any, env any, stbl any, isAdt any, lvl any) (any, any) {
	pad := xarIndent(lvl)
	cls, u1 := xarErlRenderMatchClauses(clauses, env, stbl, isAdt, lvl, nil, nil)
	return alCat("case ", vnm, " of\n", stringJoin(cls, ";\n"), "\n", pad, "end"), u1
}

// Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards.
func xarErlRenderMatch(scrut any, clauses any, env any, stbl any, lvl any) (any, any) {
	sstr, u1 := xarErlExpr(scrut, env, stbl, nil, 0)
	env1 := xarErlEnvWithUsed(env, u1)
	pad := xarIndent(lvl)
	if (clauses == nil) {
		return alCat("begin _ = ", sstr, ", nil end"), u1
	} else {
		isAdt := xarMatchAdtInP(clauses, env1, stbl)
		cls, u2 := xarErlRenderMatchClauses(clauses, env1, stbl, isAdt, lvl, nil, nil)
		return alCat("case ", sstr, " of\n", stringJoin(cls, ";\n"), "\n", pad, "end"), u2
	}
}

// recv-match -> native Erlang `receive ... after ... end`!
func xarErlFindWildClause(clauses any, env any, stbl any, isAdt any) any {
	if (clauses == nil) {
		return nil
	} else {
		cl := alHead(clauses)
		if pairp(cl) {
			pat, hasG, _g, rawBody := xarSplitMatchClause(cl)
			if ((!alTruthy(hasG)) && alTruthy(xarErlPatIsWildP(pat, env, stbl, isAdt))) {
				if (rawBody == nil) {
					return []any{nil}
				} else {
					return rawBody
				}
			} else {
				return xarErlFindWildClause(alTail(clauses), env, stbl, isAdt)
			}
		} else {
			return xarErlFindWildClause(alTail(clauses), env, stbl, isAdt)
		}
	}
}

// Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions.
func xarErlRenderRecvAlts(alts any, hasG any, guard any, body any, wildBody any, env any, stbl any, isAdt any, lvl any, acc any) (any, any) {
	if (alts == nil) {
		return acc, xarErlEnvUsed(env)
	} else {
		pat := alHead(alts)
		cpad := xarIndent(alWrap((lvl + 1)))
		pstr, env1, _pv := xarErlRenderPat(pat, env, stbl, isAdt, map[any]any{})
		if (!alTruthy(hasG)) {
			bstr, u2 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
			return xarErlRenderRecvAlts(alTail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u2), stbl, isAdt, lvl, alCons(alCat(cpad, pstr, " -> ", bstr), acc))
		} else if alTruthy(xarErlGuardSafeP(guard, env1)) {
			gstr, u2 := xarErlGuardExpr(guard, env1, stbl)
			bstr, u3 := xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, alWrap((lvl + 1)))
			return xarErlRenderRecvAlts(alTail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u3), stbl, isAdt, lvl, alCons(alCat(cpad, pstr, " when ", gstr, " -> ", bstr), acc))
		} else {
			gstr, u2 := xarErlCond(guard, env1, stbl)
			env2 := xarErlEnvWithUsed(env1, u2)
			bstr, u3 := xarErlRenderBody(body, env2, stbl, true, alWrap((lvl + 2)))
			fstr, u4 := func() any { if (!(wildBody == nil)) { return xarErlRenderBody(wildBody, xarErlEnvWithUsed(env, u3), stbl, true, alWrap((lvl + 2))) }; return alValues("error(invalid_message)", u3) }()
			bpad := xarIndent(alWrap((lvl + 2)))
			clS := alCat(cpad, pstr, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end")
			return xarErlRenderRecvAlts(alTail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u4), stbl, isAdt, lvl, alCons(clS, acc))
		}
	}
}

// Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms.
func xarErlRenderRecvClauses(clauses any, wildBody any, env any, stbl any, isAdt any, lvl any, acc any) (any, any) {
	if (clauses == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarErlRenderRecvClauses(rem, wildBody, env, stbl, isAdt, lvl, acc)
		} else {
			pat, hasG, guard, rawBody := xarSplitMatchClause(cl)
			body := func() any { if (rawBody == nil) { return []any{nil} }; return rawBody }()
			alts := xarErlExpandOrPat(pat)
			acc1, u1 := xarErlRenderRecvAlts(alts, hasG, guard, body, wildBody, env, stbl, isAdt, lvl, acc)
			return xarErlRenderRecvClauses(rem, wildBody, xarErlEnvWithUsed(env, u1), stbl, isAdt, lvl, acc1)
		}
	}
}

// Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block.
func xarErlRenderRecvMatch(args any, env any, stbl any, lvl any) (any, any) {
	pcls, hasAfter, toE, abody := xarSplitRecvClauses(args, nil)
	if ((pcls == nil) && (!alTruthy(hasAfter))) {
		return "nil", xarErlEnvUsed(env)
	} else {
		isAdt := xarMatchAdtInP(pcls, env, stbl)
		wildBody := xarErlFindWildClause(pcls, env, stbl, isAdt)
		pad := xarIndent(lvl)
		cpad := xarIndent(alWrap((lvl + 1)))
		cls, u1 := xarErlRenderRecvClauses(pcls, wildBody, env, stbl, isAdt, lvl, nil)
		env1 := xarErlEnvWithUsed(env, u1)
		pstr := func() any { if (cls == nil) { return "" }; return alCat("\n", stringJoin(cls, ";\n")) }()
		if (!alTruthy(hasAfter)) {
			return alCat("receive", pstr, "\n", pad, "end"), u1
		} else {
			tstr, u2 := xarErlExpr(toE, env1, stbl, nil, 0)
			astr, u3 := xarErlRenderBody(abody, xarErlEnvWithUsed(env1, u2), stbl, true, alWrap((lvl + 1)))
			return alCat("receive", pstr, "\n", pad, "after ", tstr, " ->\n", cpad, astr, "\n", pad, "end"), u3
		}
	}
}

// Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal.
func xarErlMapPairs(vals XarStrList, acc XarStrList) XarStrList {
	if (vals == nil) {
		return reverse(acc)
	} else {
		k := alHead(vals)
		v := alListHeadOr(alTail(vals), "nil")
		rem := func() any { if pairp(alTail(vals)) { return alTail(alTail(vals)) }; return nil }()
		return xarErlMapPairs(rem, alCons(alCat(k, " => ", v), acc))
	}
}

// Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly.
func xarErlRenderSpawn(args any, env any, stbl any) any {
	n := xarProperListLen(args)
	if (n == 0) {
		return alValues("spawn(fun() -> nil end)", xarErlEnvUsed(env))
	} else if (n == 1) {
		fnE := alHead(args)
		if (symbolp(fnE) && (alGet(xarErlEnvRmap(env), alStr(fnE)) == nil)) {
			return alValues(alCat("spawn(fun() -> ", xarErlResolveCallTarget(alStr(fnE), env, stbl), "() end)"), xarErlEnvUsed(env))
		} else {
			fs, u1 := xarErlExpr(fnE, env, stbl, nil, 0)
			return alValues(alCat("spawn(fun() -> (", fs, ")() end)"), u1)
		}
	} else {
		fnE := alHead(args)
		alst := alHead(alTail(args))
		if (pairp(alst) &&
			symbolp(alHead(alst)) &&
			alEq(alHead(alst), alSym("list")) &&
			alTruthy(xarProperListP(alTail(alst)))) {
			avals, u1 := xarErlExprList(alTail(alst), env, stbl, nil)
			if (symbolp(fnE) && (alGet(xarErlEnvRmap(env), alStr(fnE)) == nil)) {
				return alValues(alCat("spawn(fun() -> ", xarErlResolveCallTarget(alStr(fnE), env, stbl), "(", stringJoin(avals, ", "), ") end)"), u1)
			} else {
				fs, u2 := xarErlExpr(fnE, xarErlEnvWithUsed(env, u1), stbl, nil, 0)
				return alValues(alCat("spawn(fun() -> (", fs, ")(", stringJoin(avals, ", "), ") end)"), u2)
			}
		} else {
			fs, u1 := xarErlExpr(fnE, env, stbl, nil, 0)
			as, u2 := xarErlExpr(alst, xarErlEnvWithUsed(env, u1), stbl, nil, 0)
			return alValues(alCat("spawn(fun() -> al_apply(", fs, ", ", as, ") end)"), u2)
		}
	}
}

// Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars.
func xarErlExpr(expr any, env any, stbl any, inSeq any, lvl any) any {
	kw := xarErlEnvKw(env)
	u := xarErlEnvUsed(env)
	if (expr == nil) {
		return alValues("nil", u)
	} else if alEq(expr, true) {
		return alValues("true", u)
	} else if numberp(expr) {
		return alValues(alStr(expr), u)
	} else if f64p(expr) {
		return alValues(xarErlF64Lit(expr), u)
	} else if stringp(expr) {
		return alValues(xarErlEscapeStr(expr), u)
	} else if symbolp(expr) {
		raw := alStr(expr)
		lhit := alGet(xarErlEnvRmap(env), raw)
		if (!(lhit == nil)) {
			return alValues(lhit, u)
		} else if alEqual(raw, "nil") {
			return alValues("nil", u)
		} else if alEqual(raw, "t") {
			return alValues("true", u)
		} else if alTruthy(xarAdtZeroFieldInP(expr, env, stbl)) {
			_ak, _bk, vmem, _tm := xarResolveAdtVar(raw, env, stbl)
			return alValues(alCat("{", xarErlAdtTag(vmem, kw), "}"), u)
		} else if (!(xarErlLookupVarDef(raw, env) == nil)) {
			return alValues(alCat(xarErlLookupVarDef(raw, env), "()"), u)
		} else if (!(xarErlLookupFunEntry(raw, env, stbl) == nil)) {
			fe := xarErlLookupFunEntry(raw, env, stbl)
			return alValues(alCat("fun ", alHead(fe), "/", alStr(alTail(fe))), u)
		} else {
			return alValues(xarErlAtomLit(raw, kw), u)
		}
	} else if (!pairp(expr)) {
		return alValues(xarErlEscapeStr(formatSexp(expr)), u)
	} else if (!symbolp(alHead(expr))) {
		fs, u1 := xarErlExpr(alHead(expr), env, stbl, nil, 0)
		avals, u2 := xarErlExprList(alTail(expr), xarErlEnvWithUsed(env, u1), stbl, nil)
		return alValues(alCat("(", fs, ")(", stringJoin(avals, ", "), ")"), u2)
	} else {
		return xarErlCallExpr(expr, env, stbl, inSeq, lvl)
	}
}

// Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls.
func xarErlCallExpr(expr any, env any, stbl any, inSeq any, lvl any) any {
	hd := alHead(expr)
	args := alTail(expr)
	hn := alStr(hd)
	n := xarProperListLen(args)
	kw := xarErlEnvKw(env)
	u := xarErlEnvUsed(env)
	lhit := alGet(xarErlEnvRmap(env), hn)
	if ((!alTruthy(xarSpecialHeadP(hn))) && (!(lhit == nil))) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat(lhit, "(", stringJoin(avals, ", "), ")"), u1)
	} else if alEqual(hn, "quote") {
		return alValues(func() any { if pairp(args) { return xarIndentCont(xarErlRenderQuote(alHead(args), kw), xarIndent(lvl)) }; return "nil" }(), u)
	} else if alEqual(hn, "quasiquote") {
		if pairp(args) {
			return xarErlRenderQq(alHead(args), env, stbl)
		} else {
			return alValues("nil", u)
		}
	} else if alEqual(hn, "__xa_vec_lit") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarErlFmtDelim("al_vec([", "])", avals, lvl, 100), u1)
	} else if alEqual(hn, "->>") {
		return xarErlExpr(xarDesugarThread(args, env), env, stbl, inSeq, lvl)
	} else if alEqual(hn, "if") {
		if (n < 2) {
			return alValues("nil", u)
		} else {
			return xarErlRenderIf(alHead(args), alHead(alTail(args)), func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }(), env, stbl, lvl)
		}
	} else if alEqual(hn, "cond") {
		return xarErlRenderCondLoop(args, env, stbl, lvl)
	} else if alTruthy(xarStrEq2(hn, "and", "or")) {
		return xarErlRenderAndor(hn, args, env, stbl, lvl)
	} else if (alEqual(hn, "not") && (n == 1)) {
		s, u1 := xarErlCond(alHead(args), env, stbl)
		return alValues(alCat("(not ", s, ")"), u1)
	} else if alTruthy(xarStrEq2(hn, "let", "par-let")) {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderLet(alHead(args), func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }(), alEqual(hn, "par-let"), env, stbl, inSeq, lvl)
		}
	} else if alEqual(hn, "let*") {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderLetstar(alHead(args), func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }(), env, stbl, inSeq, lvl)
		}
	} else if alTruthy(xarStrEq2(hn, "bind", "mv-let")) {
		if (n < 2) {
			return alValues("nil", u)
		} else {
			return xarErlRenderMvlet(alHead(args), alHead(alTail(args)), func() any { if (alTail(alTail(args)) == nil) { return []any{nil} }; return alTail(alTail(args)) }(), env, stbl, inSeq, lvl)
		}
	} else if alEqual(hn, "progn") {
		return xarErlRenderBody(args, env, stbl, inSeq, lvl)
	} else if alEqual(hn, "with-arena") {
		ilvl := func() any { if alTruthy(inSeq) { return lvl }; return alWrap((lvl + 1)) }()
		bstr, u1 := xarErlRenderBody(args, env, stbl, true, ilvl)
		if alTruthy(inSeq) {
			return alValues(alCat("% with-arena\n", xarIndent(ilvl), bstr), u1)
		} else {
			return alValues(alCat("begin\n", xarIndent(ilvl), "% with-arena\n", xarIndent(ilvl), bstr, "\n", xarIndent(lvl), "end"), u1)
		}
	} else if alEqual(hn, "case") {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderCase(alHead(args), alTail(args), env, stbl, lvl)
		}
	} else if alEqual(hn, "match") {
		if (!pairp(args)) {
			return alValues("nil", u)
		} else {
			return xarErlRenderMatch(alHead(args), alTail(args), env, stbl, lvl)
		}
	} else if (alEqual(hn, "self") && (n == 0)) {
		return alValues("self()", u)
	} else if alEqual(hn, "spawn") {
		return xarErlRenderSpawn(args, env, stbl)
	} else if (alEqual(hn, "send") && (n == 2)) {
		p, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		m, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("(", p, " ! ", m, ")"), u2)
	} else if (alEqual(hn, "recv") && (n == 0)) {
		mv, env1 := xarErlFreshTmp("AlMsg", env)
		return alValues(alCat("receive ", mv, " -> ", mv, " end"), xarErlEnvUsed(env1))
	} else if (alEqual(hn, "recv-timeout") && (n == 1)) {
		ms, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		mv, env1 := xarErlFreshTmp("AlMsg", xarErlEnvWithUsed(env, u1))
		return alValues(alCat("receive ", mv, " -> ", mv, " after ", ms, " -> nil end"), xarErlEnvUsed(env1))
	} else if alEqual(hn, "recv-match") {
		return xarErlRenderRecvMatch(args, env, stbl, lvl)
	} else if alEqual(hn, "lambda") {
		params := func() any { if pairp(args) { return alHead(args) }; return nil }()
		body := func() any { if (pairp(args) && pairp(alTail(args))) { return alTail(args) }; return []any{nil} }()
		pnames, _pt, _pr, _pu, env1 := xarErlBindParamsEx(params, env, stbl, nil, nil, nil, nil)
		bstr, u1 := xarErlRenderBody(body, env1, stbl, true, alWrap((lvl + 1)))
		return alValues(alCat("fun(", stringJoin(pnames, ", "), ") -> ", bstr, " end"), u1)
	} else if (alEqual(hn, "funcall") && (n >= 1)) {
		fs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		avals, u2 := xarErlExprList(alTail(args), xarErlEnvWithUsed(env, u1), stbl, nil)
		fcall := func() any { if (symbolp(alHead(args)) && (!(alGet(xarErlEnvRmap(env), alStr(alHead(args))) == nil))) { return fs }; return alCat("(", fs, ")") }()
		return alValues(alCat(fcall, "(", stringJoin(avals, ", "), ")"), u2)
	} else if (alEqual(hn, "apply") && (n == 2)) {
		fs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		as, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_apply(", fs, ", ", as, ")"), u2)
	} else if alEqual(hn, "values") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		if (avals == nil) {
			return alValues("{values}", u1)
		} else if (alTail(avals) == nil) {
			return alValues(alHead(avals), u1)
		} else {
			return alValues(alCat("{values, ", stringJoin(avals, ", "), "}"), u1)
		}
	} else if alEqual(hn, "error") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		if (avals == nil) {
			return alValues("error(alien_error)", u1)
		} else if (alTail(avals) == nil) {
			return alValues(alCat("error(", alHead(avals), ")"), u1)
		} else {
			return alValues(alCat("error({", stringJoin(avals, ", "), "})"), u1)
		}
	} else if alEqual(hn, "catch-return") {
		cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
		bstr, u1 := xarErlRenderBody(cbody, env, stbl, true, alWrap((lvl + 1)))
		rv, env1 := xarErlFreshTmp("AlRv", xarErlEnvWithUsed(env, u1))
		pad := xarIndent(lvl)
		cpad := xarIndent(alWrap((lvl + 1)))
		return alValues(alCat("try\n", cpad, bstr, "\n", pad, "catch\n", cpad, "throw:{al_return, ", rv, "} -> ", rv, "\n", pad, "end"), xarErlEnvUsed(env1))
	} else if alEqual(hn, "return-val") {
		vstr, u1 := func() any { if (args == nil) { return alValues("nil", u) }; return xarErlExpr(alHead(args), env, stbl, nil, 0) }()
		return alValues(alCat("throw({al_return, ", vstr, "})"), u1)
	} else if (alEqual(hn, "future") && (n >= 1)) {
		bstr, u1 := xarErlRenderBody(args, env, stbl, true, alWrap((lvl + 1)))
		return alValues(alCat("al_future(fun() -> ", bstr, " end)"), u1)
	} else if (alEqual(hn, "force") && (n == 1)) {
		fs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_force(", fs, ")"), u1)
	} else if (alEqual(hn, "futurep") && (n == 1)) {
		xs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(is_tuple(", xs, ") andalso element(1, ", xs, ") =:= al_future)"), u1)
		} else {
			return alValues(alCat("al_futurep(", xs, ")"), u1)
		}
	} else if (alEqual(hn, "xa-try") && (n == 1)) {
		ts, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_try(", ts, ")"), u1)
	} else if (alEqual(hn, "setq") && (n == 2) && symbolp(alHead(args))) {
		katom := xarErlAtomLit(alStr(alHead(args)), kw)
		vs, u1 := xarErlExpr(alHead(alTail(args)), env, stbl, nil, 0)
		tv, env1 := xarErlFreshTmp("AlSet", xarErlEnvWithUsed(env, u1))
		return alValues(alCat("begin ", tv, " = ", vs, ", _ = put(", katom, ", ", tv, "), ", tv, " end"), xarErlEnvUsed(env1))
	} else if (alEqual(hn, "while") && (n >= 1)) {
		cs, u1 := xarErlCond(alHead(args), env, stbl)
		bs, u2 := xarErlRenderBody(func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }(), xarErlEnvWithUsed(env, u1), stbl, true, alWrap((lvl + 1)))
		return alValues(alCat("al_while(fun() -> ", cs, " end, fun() -> ", bs, " end)"), u2)
	} else if (alTruthy(xarStrEq2(hn, "/", "fx/")) && (n >= 2)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		res := xarRenderHelperFold("al_div", alTail(avals), alHead(avals))
		return alValues(func() any { if alEqual(hn, "fx/") { return alCat("al_wrap(", res, ")") }; return res }(), u1)
	} else if (alTruthy(xarStrEq2(hn, "mod", "fxmod")) && (n >= 2)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarRenderHelperFold("al_mod", alTail(avals), alHead(avals)), u1)
	} else if (!(xarErlInfixOp(hn) == nil)) {
		op := xarErlInfixOp(hn)
		wrap := xarFxWrapOpP(hn)
		if (n == 0) {
			if (alEqual(hn, "+") || alEqual(hn, "fx+") || alEqual(hn, "f64+")) {
				return alValues("0", u)
			} else if (alEqual(hn, "*") || alEqual(hn, "fx*") || alEqual(hn, "f64*")) {
				return alValues("1", u)
			} else {
				return alValues("0", u)
			}
		} else if (n == 1) {
			a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
			if (alEqual(hn, "-") || alEqual(hn, "fx-") || alEqual(hn, "f64-")) {
				r := alCat("(-", xarWrapRecv(a0), ")")
				return alValues(func() any { if alTruthy(wrap) { return alCat("al_wrap(", r, ")") }; return r }(), u1)
			} else {
				return alValues(a0, u1)
			}
		} else {
			avals, u1 := xarErlExprList(args, env, stbl, nil)
			r := xarErlFoldBin(op, alTail(avals), alHead(avals))
			return alValues(func() any { if alTruthy(wrap) { return alCat("al_wrap(", r, ")") }; return r }(), u1)
		}
	} else if (!(xarErlCmpOp(hn) == nil)) {
		op := xarErlCmpOp(hn)
		if (n < 2) {
			return alValues("true", u)
		} else {
			avals, u1 := xarErlExprList(args, env, stbl, nil)
			return alValues(xarErlFoldCmp(op, avals, nil), u1)
		}
	} else if (alEqual(hn, "null") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(", a0, " =:= nil orelse ", a0, " =:= [])"), u1)
		} else {
			return alValues(alCat("al_null(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "pairp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(is_list(", a0, ") andalso ", a0, " =/= [])"), u1)
		} else {
			return alValues(alCat("al_pairp(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "numberp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_number(", a0, ")"), u1)
	} else if (alEqual(hn, "f64p") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_float(", a0, ")"), u1)
	} else if (alEqual(hn, "symbolp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_atom(", a0, ")"), u1)
	} else if (alEqual(hn, "stringp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_list(", a0, ")"), u1)
	} else if (alEqual(hn, "mapp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_map(", a0, ")"), u1)
	} else if (alEqual(hn, "pidp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("is_pid(", a0, ")"), u1)
	} else if (alEqual(hn, "pvecp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_vecp(", a0, ")"), u1)
	} else if ((alEqual(hn, "vecp") ||
			alEqual(hn, "i64-vecp") ||
			alEqual(hn, "f64-vecp") ||
			alEqual(hn, "f32-vecp") ||
			alEqual(hn, "i32-vecp") ||
			alEqual(hn, "u8-vecp")) &&
		(n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if alTruthy(xarAtomExprP(alHead(args))) {
			return alValues(alCat("(is_tuple(", a0, ") andalso element(1, ", a0, ") =:= al_vec)"), u1)
		} else {
			return alValues(alCat("al_vecp(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "cons") && (n == 2)) {
		h, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		if (alHead(alTail(args)) == nil) {
			return alValues(alCat("[", h, "]"), u1)
		} else {
			tl, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
			return alValues(alCat("[", h, " | ", tl, "]"), u2)
		}
	} else if (alEqual(hn, "car") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_car(", a0, ")"), u1)
	} else if (alEqual(hn, "cdr") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_cdr(", a0, ")"), u1)
	} else if (alEqual(hn, "cadr") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_car(al_cdr(", a0, "))"), u1)
	} else if (alEqual(hn, "cddr") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_cdr(al_cdr(", a0, "))"), u1)
	} else if alEqual(hn, "list") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarErlFmtDelim("[", "]", avals, lvl, 100), u1)
	} else if alEqual(hn, "vec") {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarErlFmtDelim("al_vec([", "])", avals, lvl, 100), u1)
	} else if (alEqual(hn, "nth") && (n == 2)) {
		i, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		xs, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_nth(", i, ", ", xs, ")"), u2)
	} else if (alEqual(hn, "reverse") && (n == 1)) {
		xs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("lists:reverse(", xs, ")"), u1)
	} else if (alEqual(hn, "append") && (n == 2)) {
		a, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		b, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("(", a, " ++ ", b, ")"), u2)
	} else if (alEqual(hn, "make-map") && (n == 0)) {
		return alValues("#{}", u)
	} else if alEqual(hn, "map") {
		if (args == nil) {
			return alValues("#{}", u)
		} else {
			avals, u1 := xarErlExprList(args, env, stbl, nil)
			return alValues(alCat("#{", stringJoin(xarErlMapPairs(avals, nil), ", "), "}"), u1)
		}
	} else if (alTruthy(xarStrEq2(hn, "map-get", "get")) && (n == 2)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		k, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("maps:get(", k, ", ", m, ", nil)"), u2)
	} else if (alTruthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_map_get_or(", stringJoin(avals, ", "), ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_vec_get_or(", stringJoin(avals, ", "), ")"), u1)
	} else if (alEqual(hn, "list-head-or") && (n == 2)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_list_head_or(", stringJoin(avals, ", "), ")"), u1)
	} else if (alEqual(hn, "try-parse-lisp") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_try_parse_lisp(", a0, ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "map-has", "has")) && (n == 2)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		k, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("maps:is_key(", k, ", ", m, ")"), u2)
	} else if (alEqual(hn, "map-put") && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("maps:put(", alHead(alTail(avals)), ", ", alHead(alTail(alTail(avals))), ", ", alHead(avals), ")"), u1)
	} else if (alEqual(hn, "put") && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_put(", stringJoin(avals, ", "), ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "map-del", "del")) && (n == 2)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		k, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("maps:remove(", k, ", ", m, ")"), u2)
	} else if (alEqual(hn, "map-keys") && (n == 1)) {
		m, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("maps:keys(", m, ")"), u1)
	} else if alTruthy(xarStrEq2(hn, "string-append", "cat")) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		if (avals == nil) {
			return alValues("\"\"", u1)
		} else if (alTail(avals) == nil) {
			return alValues(alHead(avals), u1)
		} else {
			return alValues(alCat("(", stringJoin(avals, " ++ "), ")"), u1)
		}
	} else if (alEqual(hn, "str") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_str(", a0, ")"), u1)
	} else if (alEqual(hn, "int") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_int(", a0, ")"), u1)
	} else if (alEqual(hn, "f64") && (n == 1)) {
		if numberp(alHead(args)) {
			return alValues(alCat(alStr(alHead(args)), ".0"), u)
		} else {
			a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
			return alValues(alCat("al_f64(", a0, ")"), u1)
		}
	} else if (alEqual(hn, "f64->int") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("trunc(", a0, ")"), u1)
	} else if (alTruthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_sym(", a0, ")"), u1)
	} else if (alEqual(hn, "string-downcase") && (n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("string:lowercase(", a0, ")"), u1)
	} else if ((alEqual(hn, "string-length") ||
			alEqual(hn, "vec-len") ||
			alEqual(hn, "pvec-len") ||
			alEqual(hn, "map-len") ||
			alEqual(hn, "length") ||
			alEqual(hn, "slice-len") ||
			alEqual(hn, "i64-vec-len") ||
			alEqual(hn, "f32-vec-len") ||
			alEqual(hn, "i32-vec-len") ||
			alEqual(hn, "u8-vec-len") ||
			alEqual(hn, "len")) &&
		(n == 1)) {
		a0, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_len(", a0, ")"), u1)
	} else if ((alEqual(hn, "at") ||
			alEqual(hn, "vec-ref") ||
			alEqual(hn, "pvec-ref") ||
			alEqual(hn, "char-code-at") ||
			alEqual(hn, "byte") ||
			alEqual(hn, "i64-vec-ref") ||
			alEqual(hn, "f32-vec-ref") ||
			alEqual(hn, "i32-vec-ref") ||
			alEqual(hn, "u8-vec-ref")) &&
		(n == 2)) {
		v, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		i, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_at(", v, ", ", i, ")"), u2)
	} else if ((alEqual(hn, "sub") || alEqual(hn, "slice") || alEqual(hn, "substring")) && (n == 3)) {
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(alCat("al_sub(", stringJoin(avals, ", "), ")"), u1)
	} else if ((alEqual(hn, "i64-vec-from-list") ||
			alEqual(hn, "f32-vec-from-list") ||
			alEqual(hn, "i32-vec-from-list") ||
			alEqual(hn, "u8-vec-from-list")) &&
		(n == 1)) {
		xs, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_vec(", xs, ")"), u1)
	} else if ((alEqual(hn, "i64-vec-make") ||
			alEqual(hn, "f32-vec-make") ||
			alEqual(hn, "i32-vec-make") ||
			alEqual(hn, "u8-vec-make")) &&
		(n == 2)) {
		cnt, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		fill, u2 := xarErlExpr(alHead(alTail(args)), xarErlEnvWithUsed(env, u1), stbl, nil, 0)
		return alValues(alCat("al_vec(lists:duplicate(", cnt, ", ", fill, "))"), u2)
	} else if ((alEqual(hn, "i64-vec-sum") ||
			alEqual(hn, "f64-vec-sum") ||
			alEqual(hn, "f32-vec-sum") ||
			alEqual(hn, "i32-vec-sum") ||
			alEqual(hn, "u8-vec-sum")) &&
		(n == 1)) {
		v, u1 := xarErlExpr(alHead(args), env, stbl, nil, 0)
		return alValues(alCat("al_vec_sum(", v, ")"), u1)
	} else if alTruthy(xarAdtCtorHeadP(hn, env, stbl)) {
		_ak, _bk, vmem, _tm := xarResolveAdtVar(hn, env, stbl)
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		tag := xarErlAdtTag(vmem, kw)
		if (avals == nil) {
			return alValues(alCat("{", tag, "}"), u1)
		} else {
			return alValues(alCat("{", tag, ", ", stringJoin(avals, ", "), "}"), u1)
		}
	} else {
		target := xarErlResolveCallTarget(hn, env, stbl)
		avals, u1 := xarErlExprList(args, env, stbl, nil)
		return alValues(xarErlFmtDelim(alCat(target, "("), ")", avals, lvl, 100), u1)
	}
}

// Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions.
func xarErlRenderAsserts(exprs any, kind any, env any, stbl any, acc any) (any, any) {
	if (exprs == nil) {
		return reverse(acc), xarErlEnvUsed(env)
	} else {
		cs, u1 := xarErlCond(alHead(exprs), env, stbl)
		return xarErlRenderAsserts(alTail(exprs), kind, xarErlEnvWithUsed(env, u1), stbl, alCons(alCat("    al_assert(", cs, ", \"", kind, "\")"), acc))
	}
}

// Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies.
func xarErlRenderDecreases(decs any, env any, stbl any, acc any) any {
	if (decs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es, _u := xarErlExpr(alHead(decs), env, stbl, nil, 0)
		return xarErlRenderDecreases(alTail(decs), env, stbl, alCons(alCat("    % decreases: ", xarSanitizeComment(es, nil), "\n"), acc))
	}
}

// Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`.
func xarErlFmtSpecParams(ptypes any, acc any) any {
	if (ptypes == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarErlFmtSpecParams(alTail(ptypes), alCons(func() any { if (alHead(ptypes) == nil) { return "any()" }; return alHead(ptypes) }(), acc))
	}
}

// Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed.
func xarErlHasAnyTypeP(ptypes any) any {
	if (ptypes == nil) {
		return nil
	} else if (!(alHead(ptypes) == nil)) {
		return true
	} else {
		return xarErlHasAnyTypeP(alTail(ptypes))
	}
}

// Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks.
func xarErlRenderDefun(form any, isLocal any, isMacro any, env0 any, stbl any, doc any, annotate any) any {
	_fnSym, rawFn, tparams := xarSplitFnHdr(alHead(alTail(form)))
	params := alHead(alTail(alTail(form)))
	rest := alTail(alTail(alTail(form)))
	kw := xarErlEnvKw(env0)
	cm := xarErlEnvCurmod(env0)
	fnName := xarErlFlatFnName(rawFn, cm, kw, stbl)
	modCtx := xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0)))
	tpset := func() any { if (tparams == nil) { return nil }; return xarTparamStrsToSet(tparams, map[any]any{}) }()
	stblTp := xarStblWithTpset(stbl, tpset)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body := xarSplitDefunPartsEx(rest)
	retTyExpr, hasRpred, rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx) }; return alValues(nil, nil, nil) }()
	fnEnv0 := xarErlEnvMake(map[any]any{}, map[any]any{}, kw, cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0), xarErlEnvFuns(env0), xarErlEnvVars(env0))
	pnames, ptypes, paramReqs, uniqPs, env1 := xarErlBindParamsEx(params, fnEnv0, stblTp, nil, nil, nil, nil)
	reqs := xarAppendFast(paramReqs, reqs0)
	ens := func() any { if alTruthy(hasRpred) { return alCons(rpred, ens0) }; return ens0 }()
	retTy := func() any { if alTruthy(hasRet) { return xarErlRenderType(retTyExpr, env1, stblTp, tpset) }; return nil }()
	uniqAll := func() any { if (alTruthy(hasRet) && alTruthy(xarTyIsUniqueP(retTyExpr))) { return xarAppendFast(uniqPs, []any{alCat("-> ", alStr(retTyExpr))}) }; return uniqPs }()
	specCmt := func() any { if (alTruthy(hasRet) || alTruthy(xarErlHasAnyTypeP(ptypes))) { return alCat("% -spec ", fnName, "(", xarErlFmtSpecParams(ptypes, nil), ") -> ", func() any { if alTruthy(hasRet) { return retTy }; return "any()" }(), ".\n") }; return "" }()
	locCmt := func() any {
		if alTruthy(isMacro) {
			return "% @macro\n"
		} else if alTruthy(isLocal) {
			return "% local\n"
		} else {
			return ""
		}
	}()
	capCmt := func() any { if alTruthy(hasCap) { return alCat("% !caps: ", xarSanitizeComment(xarFmtCapSpec(capSpec), nil), "\n") }; return "" }()
	uniqCmt := func() any { if (uniqAll == nil) { return "" }; return alCat("% !unique: ", xarSanitizeComment(stringJoin(uniqAll, ", "), nil), "\n") }()
	decS := xarErlRenderDecreases(decs, env1, stblTp, nil)
	reqLines, u1 := xarErlRenderAsserts(reqs, "requires", env1, stblTp, nil)
	env2 := xarErlEnvWithUsed(env1, u1)
	reqPfx := func() any { if (reqLines == nil) { return "" }; return alCat(stringJoin(reqLines, ",\n"), ",\n") }()
	if (ens == nil) {
		bstr, _u2 := xarErlRenderBody(body, env2, stblTp, true, 1)
		return alCat(ann, doc, locCmt, capCmt, uniqCmt, specCmt, fnName, "(", stringJoin(pnames, ", "), ") ->\n", decS, reqPfx, "    ", bstr, ".\n\n")
	} else {
		rvar, env3 := xarErlFreshTmp("Result", env2)
		bstr, u2 := xarErlRenderBody(body, env3, stblTp, nil, 1)
		ensEnv := xarErlEnvMake(alPut(xarErlEnvRmap(env3), "result", rvar), u2, kw, cm, xarErlEnvAliases(env3), xarErlEnvUnqual(env3), xarErlEnvFuns(env3), xarErlEnvVars(env3))
		ensLines, _u3 := xarErlRenderAsserts(ens, "ensures", ensEnv, stblTp, nil)
		return alCat(ann, doc, locCmt, capCmt, uniqCmt, specCmt, fnName, "(", stringJoin(pnames, ", "), ") ->\n", decS, reqPfx, "    ", rvar, " = ", bstr, ",\n", stringJoin(ensLines, ",\n"), ",\n", "    ", rvar, ".\n\n")
	}
}

// Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers
func xarErlStructFieldAtoms(fields any, kw any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		fsym, _ht, _ty := xarSplitTypedItem(alHead(fields))
		return xarErlStructFieldAtoms(alTail(fields), kw, alCons(xarErlAtomIdent(alStr(fsym), kw), acc))
	}
}

// Build Erlang constructor variable names and `field = Var` record initializer pairs from a struct's field atoms.
func xarErlStructCtorArgs(fatoms any, accV any, accP any) (any, any) {
	if (fatoms == nil) {
		return reverse(accV), reverse(accP)
	} else {
		fa := alHead(fatoms)
		vn := xarErlVarBase(fa)
		return xarErlStructCtorArgs(alTail(fatoms), alCons(vn, accV), alCons(alCat(fa, " = ", vn), accP))
	}
}

// Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an Erlang `-record`.
func xarErlStructFieldHelpers(rname any, sraw any, curmod any, fatoms any, kw any, stbl any, funs any, acc any) any {
	if (fatoms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		fa := alHead(fatoms)
		gfn := xarErlFlatFnName(alCat(sraw, "-", fa), curmod, kw, stbl)
		wfn := xarErlFlatFnName(alCat(sraw, "-with-", fa), curmod, kw, stbl)
		gline := func() any { if alHas(funs, alCat("__def_", gfn, "/1")) { return "" }; return alCat(gfn, "(#", rname, "{", fa, " = Val}) -> Val.\n") }()
		wline := func() any { if alHas(funs, alCat("__def_", wfn, "/2")) { return "" }; return alCat(wfn, "(Rec, Val) -> Rec#", rname, "{", fa, " = Val}.\n") }()
		return xarErlStructFieldHelpers(rname, sraw, curmod, alTail(fatoms), kw, stbl, funs, alCons(alCat(gline, wline), acc))
	}
}

// Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding `make_*`, `*_p`, getter, and updater helpers.
func xarErlRenderStruct(form any, env any, stbl any, doc any, annotate any) (any, any) {
	_ssym, snameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarErlEnvKw(env)
	cm := xarErlEnvCurmod(env)
	rname := xarErlFlatFnName(snameRaw, cm, kw, stbl)
	modCtx := xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env), xarErlEnvUnqual(env)))
	fields := xarStructFieldsCtx(form, stbl, xarTparamStrsToSet(tparams, map[any]any{}), modCtx)
	fatoms := xarErlStructFieldAtoms(fields, kw, nil)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	recDecl := alCat(ann, doc, "-record(", rname, ", {", stringJoin(fatoms, ", "), "}).\n\n")
	funs := xarErlEnvFuns(env)
	nfields := xarProperListLen(fatoms)
	mkFn := xarErlFlatFnName(alCat("make-", snameRaw), cm, kw, stbl)
	pFn := xarErlFlatFnName(alCat(snameRaw, "-p"), cm, kw, stbl)
	vargs, fpairs := xarErlStructCtorArgs(fatoms, nil, nil)
	mkLine := func() any { if alHas(funs, alCat("__def_", mkFn, "/", alStr(nfields))) { return "" }; return alCat(mkFn, "(", stringJoin(vargs, ", "), ") -> #", rname, "{", stringJoin(fpairs, ", "), "}.\n") }()
	pLine := func() any { if alHas(funs, alCat("__def_", pFn, "/1")) { return "" }; return alCat(pFn, "(X) -> is_record(X, ", rname, ").\n") }()
	flines := xarErlStructFieldHelpers(rname, snameRaw, cm, fatoms, kw, stbl, funs, nil)
	hblock := alCat(mkLine, pLine, flines)
	return recDecl, func() any { if (alLen(hblock) == 0) { return "" }; return alCat(hblock, "\n") }()
}

// Data ADT -> tagged tuple -type comment/spec
func xarErlDataVarType(v any, env any, stbl any, tpset any) any {
	kw := xarErlEnvKw(env)
	if symbolp(v) {
		return alCat("{", xarErlAdtTag(alStr(v), kw), "}")
	} else {
		vraw := alStr(alHead(v))
		tag := xarErlAdtTag(vraw, kw)
		ftys := xarErlDataFieldTypes(alTail(v), env, stbl, tpset, nil)
		if (ftys == nil) {
			return alCat("{", tag, "}")
		} else {
			return alCat("{", tag, ", ", stringJoin(ftys, ", "), "}")
		}
	}
}

// Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`.
func xarErlDataFieldTypes(fields any, env any, stbl any, tpset any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		_fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		return xarErlDataFieldTypes(alTail(fields), env, stbl, tpset, alCons(func() any { if alTruthy(hasTy) { return xarErlRenderType(ty, env, stbl, tpset) }; return "any()" }(), acc))
	}
}

// Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions.
func xarErlDataVariantsTypes(vs any, env any, stbl any, tpset any, acc any) any {
	if (vs == nil) {
		return reverse(acc)
	} else {
		return xarErlDataVariantsTypes(alTail(vs), env, stbl, tpset, alCons(xarErlDataVarType(alHead(vs), env, stbl, tpset), acc))
	}
}

// Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments.
func xarErlTparamsVars(tps any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		return xarErlTparamsVars(alTail(tps), alCons(xarErlTvarName(alHead(tps)), acc))
	}
}

// Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment.
func xarErlRenderData(form any, env any, stbl any, doc any, annotate any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarErlEnvKw(env)
	cm := xarErlEnvCurmod(env)
	tatom := xarErlFlatFnName(tnameRaw, cm, kw, stbl)
	tpset := xarTparamStrsToSet(tparams, map[any]any{})
	tvars := xarErlTparamsVars(tparams, nil)
	vstrs := xarErlDataVariantsTypes(alTail(alTail(form)), env, stbl, tpset, nil)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	rhs := func() any { if (vstrs == nil) { return "none()" }; return stringJoin(vstrs, " | ") }()
	return alCat(ann, doc, "%% -type ", tatom, "(", stringJoin(tvars, ", "), ") :: ", rhs, ".\n\n")
}

// Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types.
func xarErlPrimTypeP(nm any) any {
	return (alEqual(nm, "i64") ||
		alEqual(nm, "int") ||
		alEqual(nm, "fixnum") ||
		alEqual(nm, "f64") ||
		alEqual(nm, "float") ||
		alEqual(nm, "bool") ||
		alEqual(nm, "boolean") ||
		alEqual(nm, "str") ||
		alEqual(nm, "string") ||
		alEqual(nm, "slice") ||
		alEqual(nm, "sym") ||
		alEqual(nm, "symbol") ||
		alEqual(nm, "pid") ||
		alEqual(nm, "any") ||
		alEqual(nm, "val") ||
		alEqual(nm, "t") ||
		alEqual(nm, "f64-vec") ||
		alEqual(nm, "f32-vec") ||
		alEqual(nm, "i64-vec") ||
		alEqual(nm, "i32-vec") ||
		alEqual(nm, "u8-vec") ||
		alEqual(nm, "list") ||
		alEqual(nm, "vec") ||
		alEqual(nm, "vector") ||
		alEqual(nm, "pvec") ||
		alEqual(nm, "map") ||
		alEqual(nm, "pair"))
}

// Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes.
func xarErlBuiltinTypeSet() any {
	return xarListToSet([]any{
		"integer/0",
		"string/0",
		"list/0",
		"list/1",
		"map/0",
		"boolean/0",
		"term/0",
		"number/0",
		"node/0",
		"timeout/0",
		"byte/0",
		"char/0",
		"any/0",
		"none/0",
		"tuple/0",
		"atom/0",
		"float/0",
		"binary/0",
		"bitstring/0",
		"pid/0",
		"port/0",
		"reference/0",
		"function/0",
		"fun/0",
		"iolist/0",
		"iodata/0",
		"module/0",
		"mfa/0",
		"arity/0",
		"identifier/0",
		"no_return/0",
		"pos_integer/0",
		"neg_integer/0",
		"non_neg_integer/0",
		"nonempty_list/0",
		"nonempty_list/1",
		"maybe_improper_list/0",
		"maybe_improper_list/2",
		"nonempty_improper_list/2",
		"nonempty_maybe_improper_list/0",
		"nonempty_maybe_improper_list/2",
		"nonempty_string/0",
		"nonempty_binary/0",
		"nonempty_bitstring/0",
		"nil/0",
		"dynamic/0",
	})
}

// Check whether a list of type parameter names contains duplicate Erlang variable spellings.
func xarErlTparamsDupP(tps any, seen any) any {
	if (tps == nil) {
		return nil
	} else {
		v := xarErlTvarName(alHead(tps))
		if alHas(seen, v) {
			return true
		} else {
			return xarErlTparamsDupP(alTail(tps), alPut(seen, v, true))
		}
	}
}

// Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions.
func xarErlTvarUsedListP(tp any, xs any) any {
	if (xs == nil) {
		return nil
	} else if pairp(xs) {
		if alTruthy(xarErlTvarUsedP(tp, alHead(xs))) {
			return true
		} else {
			return xarErlTvarUsedListP(tp, alTail(xs))
		}
	} else {
		return nil
	}
}

// Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed.
func xarErlTvarUsedP(tp any, ty any) any {
	if symbolp(ty) {
		_isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		return alEqual(nm, tp)
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			return alAnd(pairp(args), func() any { return xarErlTvarUsedP(tp, alHead(args)) })
		} else if alTruthy(xarStrEq2(hn, "map", "pair")) {
			return alOr(
				alAnd(pairp(args), func() any { return xarErlTvarUsedP(tp, alHead(args)) }),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(pairp(alTail(args)), func() any { return xarErlTvarUsedP(tp, alHead(alTail(args))) })
						},
					)
				},
			)
		} else if alEqual(hn, "values") {
			return alAnd(xarProperListP(args), func() any { return xarErlTvarUsedListP(tp, args) })
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			return alOr(
				alAnd(
					pairp(args),
					func() any {
						return alAnd(xarProperListP(alHead(args)), func() any { return xarErlTvarUsedListP(tp, alHead(args)) })
					},
				),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(pairp(alTail(args)), func() any { return xarErlTvarUsedP(tp, alHead(alTail(args))) })
						},
					)
				},
			)
		} else if alEqual(hn, "struct") {
			return alAnd(
				pairp(args),
				func() any {
					return alAnd((alTail(args) == nil), func() any { return xarErlTvarUsedP(tp, alHead(args)) })
				},
			)
		} else {
			return alAnd(xarProperListP(args), func() any { return xarErlTvarUsedListP(tp, args) })
		}
	} else {
		return nil
	}
}

// Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them.
func xarErlAliasTparamsVars(tps any, ty any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		tp := alHead(tps)
		v0 := xarErlTvarName(tp)
		v := func() any { if (alTruthy(xarErlTvarUsedP(tp, ty)) || ((alLen(v0) > 0) && (alAt(v0, 0) == 95))) { return v0 }; return alCat("_", v0) }()
		return xarErlAliasTparamsVars(alTail(tps), ty, alCons(v, acc))
	}
}

// Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute.
func xarErlTypeSafeListP(xs any, env any, stbl any, tpset any, safeSet any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if alTruthy(xarErlTypeSafeP(alHead(xs), env, stbl, tpset, safeSet)) {
			return xarErlTypeSafeListP(alTail(xs), env, stbl, tpset, safeSet)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases.
func xarErlTypeSafeP(ty any, env any, stbl any, tpset any, safeSet any) any {
	if symbolp(ty) {
		isb, nm := xarStripBang(stringDowncase(alStr(ty)))
		rawSym := func() any { if alTruthy(isb) { return alSub(alStr(ty), 1, alLen(alStr(ty))) }; return alStr(ty) }()
		if ((!(tpset == nil)) && alHas(tpset, nm)) {
			return true
		} else if alTruthy(xarErlPrimTypeP(nm)) {
			return true
		} else {
			tatom, isRem := xarErlResolveTypeAtom(rawSym, env, stbl)
			return ((!alTruthy(isRem)) && alHas(safeSet, alCat(tatom, "/0")))
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		rawHd := func() any { if alTruthy(isb) { return alSub(alStr(alHead(ty)), 1, alLen(alStr(alHead(ty)))) }; return alStr(alHead(ty)) }()
		if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			if pairp(args) {
				return xarErlTypeSafeP(alHead(args), env, stbl, tpset, safeSet)
			} else {
				return true
			}
		} else if alTruthy(xarStrEq2(hn, "map", "pair")) {
			return alAnd(
				func() any { if pairp(args) { return xarErlTypeSafeP(alHead(args), env, stbl, tpset, safeSet) }; return true }(),
				func() any {
					return func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlTypeSafeP(alHead(alTail(args)), env, stbl, tpset, safeSet) }; return true }()
				},
			)
		} else if alEqual(hn, "values") {
			return alAnd(
				xarProperListP(args),
				func() any {
					return xarErlTypeSafeListP(args, env, stbl, tpset, safeSet)
				},
			)
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			return alAnd(
				func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarErlTypeSafeListP(alHead(args), env, stbl, tpset, safeSet) }; return true }(),
				func() any {
					return func() any { if (pairp(args) && pairp(alTail(args))) { return xarErlTypeSafeP(alHead(alTail(args)), env, stbl, tpset, safeSet) }; return true }()
				},
			)
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarErlTypeSafeP(alHead(args), env, stbl, tpset, safeSet)
			} else {
				return true
			}
		} else {
			tatom, isRem := xarErlResolveTypeAtom(rawHd, env, stbl)
			n := xarProperListLen(args)
			return alAnd(
				(!alTruthy(isRem)),
				func() any {
					return alAnd(
						(n >= 0),
						func() any {
							return alAnd(
								alHas(safeSet, alCat(tatom, "/", alStr(n))),
								func() any {
									return xarErlTypeSafeListP(args, env, stbl, tpset, safeSet)
								},
							)
						},
					)
				},
			)
		}
	} else {
		return true
	}
}

// Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys.
func xarErlCollectTypeAliasesLoop(forms any, env any, stbl any, posPfx any, idx any, builtins any, seen any, acc any) (any, any) {
	if (forms == nil) {
		return reverse(acc), seen
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		nidx := alWrap((idx + 1))
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if alEqual(hn, "import") {
				return xarErlCollectTypeAliasesLoop(rem, xarErlEnvApplyImport(env, f, stbl), stbl, posPfx, nidx, builtins, seen, acc)
			} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mlow := stringDowncase(alStr(alHead(alTail(f))))
				cpfx := func() any { if alEqual(posPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return alCat(posPfx, alStr(idx), ":") }()
				menv := xarErlEnvWithMod(env, mlow, map[any]any{}, map[any]any{})
				subEntries, seen1 := xarErlCollectTypeAliasesLoop(alTail(alTail(f)), menv, stbl, cpfx, 0, builtins, seen, nil)
				return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen1, xarRevAppend(subEntries, acc))
			} else if (alEqual(hn, "type") &&
				(flen >= 3) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_tsym, traw, tparams := xarSplitTypeHdr(alHead(alTail(f)))
				kw := xarErlEnvKw(env)
				cm := xarErlEnvCurmod(env)
				tatom := xarErlFlatFnName(traw, cm, kw, stbl)
				arity := xarProperListLen(tparams)
				taKey := alCat(tatom, "/", alStr(arity))
				posKey := alCat(posPfx, alStr(idx))
				dupTp := xarErlTparamsDupP(tparams, map[any]any{})
				if (alTruthy(dupTp) || alHas(seen, taKey) || alHas(builtins, taKey)) {
					return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc)
				} else {
					return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, alPut(seen, taKey, true), alCons([]any{taKey, posKey, tparams, alHead(alTail(alTail(f))), env}, acc))
				}
			} else {
				return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc)
			}
		}
	}
}

// Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`.
func xarErlFilterSafeOnce(entries any, stbl any, safeSet any, nextSet any, dropped any) (any, any) {
	if (entries == nil) {
		return nextSet, dropped
	} else {
		e := alHead(entries)
		taKey := alAt(e, 0)
		tparams := alAt(e, 2)
		target := alAt(e, 3)
		eenv := alAt(e, 4)
		if (!(alHas(safeSet, taKey))) {
			return xarErlFilterSafeOnce(alTail(entries), stbl, safeSet, nextSet, dropped)
		} else {
			tpset := func() any { if (tparams == nil) { return nil }; return xarTparamStrsToSet(tparams, map[any]any{}) }()
			if alTruthy(xarErlTypeSafeP(target, eenv, stbl, tpset, safeSet)) {
				return xarErlFilterSafeOnce(alTail(entries), stbl, safeSet, alPut(nextSet, taKey, true), dropped)
			} else {
				return xarErlFilterSafeOnce(alTail(entries), stbl, safeSet, nextSet, true)
			}
		}
	}
}

// Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases.
func xarErlComputeSafeTypes(entries any, stbl any, safeSet any) any {
	nextSet, dropped := xarErlFilterSafeOnce(entries, stbl, safeSet, map[any]any{}, nil)
	if alTruthy(dropped) {
		return xarErlComputeSafeTypes(entries, stbl, nextSet)
	} else {
		return nextSet
	}
}

// Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases.
func xarErlFinalizeSafeTypes(entries any, safeSet any, safePos any, expAcc any) (any, any) {
	if (entries == nil) {
		return safePos, reverse(expAcc)
	} else {
		e := alHead(entries)
		taKey := alAt(e, 0)
		posKey := alAt(e, 1)
		if alHas(safeSet, taKey) {
			return xarErlFinalizeSafeTypes(alTail(entries), safeSet, alPut(safePos, posKey, true), alCons(taKey, expAcc))
		} else {
			return xarErlFinalizeSafeTypes(alTail(entries), safeSet, safePos, expAcc)
		}
	}
}

// Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise.
func xarErlRenderTypeAlias(form any, env any, stbl any, doc any, annotate any, posKey any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	targetTy := alHead(alTail(alTail(form)))
	kw := xarErlEnvKw(env)
	cm := xarErlEnvCurmod(env)
	tatom := xarErlFlatFnName(tnameRaw, cm, kw, stbl)
	tpset := func() any { if (tparams == nil) { return nil }; return xarTparamStrsToSet(tparams, map[any]any{}) }()
	stblTp := xarStblWithTpset(stbl, tpset)
	tvars := xarErlAliasTparamsVars(tparams, targetTy, nil)
	rhs := xarErlRenderType(targetTy, env, stblTp, tpset)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	spos := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__erl_safe_pos") }()
	pfx := func() any { if ((!(spos == nil)) && alHas(spos, posKey)) { return "-type " }; return "%% -type " }()
	return alCat(ann, doc, pfx, tatom, "(", stringJoin(tvars, ", "), ") :: ", rhs, ".\n\n")
}

// Apply (import ...) to Erlang env
func xarErlEnvApplyImport(env any, f any, stbl any) any {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return env
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
		apfx := func() any { if alTruthy(hasAl) { return stringDowncase(alStr(alias)) }; return tm }()
		al1 := alPut(xarErlEnvAliases(env), apfx, tm)
		uq0 := xarErlEnvUnqual(env)
		uq1 := func() any {
			if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
				return xarEnvAddOnly(uq0, tm, onlys)
			} else if alTruthy(hasAl) {
				return uq0
			} else {
				expAll := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exp_all_", tm)) }()
				exps := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exps_", tm)) }()
				if ((!alTruthy(expAll)) && (!(exps == nil))) {
					return xarEnvAddKeys(uq0, tm, mapKeys(exps))
				} else {
					defs := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_defs_", tm)) }()
					if (defs == nil) {
						return uq0
					} else {
						return xarEnvAddKeys(uq0, tm, mapKeys(defs))
					}
				}
			}
		}()
		return xarErlEnvWithMod(env, xarErlEnvCurmod(env), al1, uq1)
	}
}

// Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys.
func xarErlRenderFormsLoop(forms any, env any, stbl any, docs any, docPfx any, posPfx any, idx any, annotate any, recAcc any, typeAcc any, fnAcc any, topAcc any) (any, any, any, any) {
	if (forms == nil) {
		return recAcc, typeAcc, fnAcc, topAcc
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		nidx := alWrap((idx + 1))
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, alCons(f, topAcc))
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			doc := xarRenderDocblockFor(f, docs, docPfx, idx, "erl")
			if ((flen >= 3) &&
				(((alEqual(hn, "def") ||
							alEqual(hn, "defun") ||
							alEqual(hn, "def-") ||
							alEqual(hn, "defun-local")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				code := xarErlRenderDefun(f, xarStrEq2(hn, "def-", "defun-local"), alEqual(hn, "defmacro"), env, stbl, doc, annotate)
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, alCons(code, fnAcc), topAcc)
			} else if (alTruthy(xarStrEq2(hn, "struct", "defstruct")) &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				rdecl, hcode := xarErlRenderStruct(f, env, stbl, doc, annotate)
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, alCons(rdecl, recAcc), typeAcc, func() any { if (alLen(hcode) == 0) { return fnAcc }; return alCons(hcode, fnAcc) }(), topAcc)
			} else if (alEqual(hn, "data") &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				tdecl := xarErlRenderData(f, env, stbl, doc, annotate)
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, alCons(tdecl, typeAcc), fnAcc, topAcc)
			} else if (alEqual(hn, "type") &&
				(flen >= 3) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				tdecl := xarErlRenderTypeAlias(f, env, stbl, doc, annotate, alCat(posPfx, alStr(idx)))
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, alCons(tdecl, typeAcc), fnAcc, topAcc)
			} else if (alEqual(hn, "defvar") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				raw := alStr(alHead(alTail(f)))
				kw := xarErlEnvKw(env)
				cm := xarErlEnvCurmod(env)
				vfn := xarErlFlatFnName(raw, cm, kw, stbl)
				init := func() any { if (flen >= 3) { return alHead(alTail(alTail(f))) }; return nil }()
				ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(f) }; return "" }()
				istr, _u := xarErlExpr(init, env, stbl, true, 1)
				code := alCat(ann, vfn, "() ->\n    ", istr, ".\n\n")
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, alCons(code, fnAcc), topAcc)
			} else if alEqual(hn, "export") {
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, topAcc)
			} else if alEqual(hn, "import") {
				env2 := xarErlEnvApplyImport(env, f, stbl)
				return xarErlRenderFormsLoop(rem, env2, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, topAcc)
			} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mraw := alStr(alHead(alTail(f)))
				mlow := stringDowncase(mraw)
				cpfx := func() any { if alEqual(docPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return "" }()
				pcpfx := func() any { if alEqual(posPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return alCat(posPfx, alStr(idx), ":") }()
				mhdr := alCat(doc, "% module ", xarSanitizeComment(mraw, nil), "\n\n")
				menv := xarErlEnvWithMod(env, mlow, map[any]any{}, map[any]any{})
				r1, t1, f1, top1 := xarErlRenderFormsLoop(alTail(alTail(f)), menv, stbl, docs, cpfx, pcpfx, 0, annotate, recAcc, typeAcc, alCons(mhdr, fnAcc), topAcc)
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, r1, t1, f1, top1)
			} else {
				return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, alCons(f, topAcc))
			}
		}
	}
}

// Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`).
func xarErlHelpersUsed(body any) any {
	u0 := xarListToSet(xarHelpersUsedLoop(xarErlHelperNames(), body, nil))
	u1 := func() any { if alHas(u0, "al_assert") { return alPut(u0, "al_truthy", true) }; return u0 }()
	u2 := func() any { if alHas(u1, "al_f64") { return alPut(u1, "al_int", true) }; return u1 }()
	return u2
}

// Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module.
func xarErlRenderHelpers(body any) any {
	used := xarErlHelpersUsed(body)
	if (mapKeys(used) == nil) {
		return ""
	} else {
		return alCat("%% Alien semantics helpers\n\n", func() any { if alHas(used, "al_truthy") { return alCat("al_truthy(nil) -> false;\n", "al_truthy(false) -> false;\n", "al_truthy(_) -> true.\n\n") }; return "" }(), func() any { if alHas(used, "al_assert") { return alCat("al_assert(Cond, Kind) ->\n", "    case al_truthy(Cond) of\n", "        true -> ok;\n", "        false -> erlang:error({contract_failed, Kind})\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_div") { return alCat("al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n", "    Q = A div B,\n", "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n", "        true -> Q - 1;\n", "        false -> Q\n", "    end;\n", "al_div(A, B) when is_float(A), is_float(B) ->\n", "    A / B.\n\n") }; return "" }(), func() any { if alHas(used, "al_mod") { return alCat("al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n", "    M = A rem B,\n", "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n", "        true -> M + B;\n", "        false -> M\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_wrap") { return alCat("al_wrap(X) when is_integer(X) ->\n", "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n") }; return "" }(), func() any { if alHas(used, "al_equal") { return "al_equal(A, B) -> A =:= B.\n\n" }; return "" }(), func() any { if alHas(used, "al_eq") { return "al_eq(A, B) -> A =:= B.\n\n" }; return "" }(), func() any { if alHas(used, "al_vec") { return "al_vec(Xs) -> {al_vec, Xs}.\n\n" }; return "" }(), func() any { if alHas(used, "al_at") { return alCat("al_at(nil, _) -> nil;\n", "al_at({al_vec, L}, I) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    lists:nth(K + 1, L);\n", "al_at(L, I) when is_list(L) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    lists:nth(K + 1, L).\n\n") }; return "" }(), func() any { if alHas(used, "al_map_get_or") { return alCat("al_map_get_or(M, K, D) when is_map(M) ->\n", "    case maps:find(K, M) of\n", "        {ok, V} -> V;\n", "        error -> D\n", "    end;\n", "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_vec_get_or") { return alCat("al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    case K >= 0 andalso K < Len of\n", "        true -> lists:nth(K + 1, L);\n", "        false -> D\n", "    end;\n", "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_list_head_or") { return alCat("al_list_head_or(nil, D) -> D;\n", "al_list_head_or([], D) -> D;\n", "al_list_head_or([H | _], _) -> H;\n", "al_list_head_or(_, _) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_try_parse_lisp") { return alCat("al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n", "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n") }; return "" }(), func() any { if alHas(used, "al_put") { return alCat("al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n", "al_put({al_vec, L}, I, V) ->\n", "    Len = length(L),\n", "    K = case I < 0 of true -> Len + I; false -> I end,\n", "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n", "    {al_vec, Prefix ++ [V | Suffix]}.\n\n") }; return "" }(), func() any { if alHas(used, "al_len") { return alCat("al_len(nil) -> 0;\n", "al_len({al_vec, L}) -> length(L);\n", "al_len(M) when is_map(M) -> map_size(M);\n", "al_len(L) when is_list(L) -> length(L);\n", "al_len(B) when is_binary(B) -> byte_size(B).\n\n") }; return "" }(), func() any { if alHas(used, "al_sub") { return alCat("al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n", "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n") }; return "" }(), func() any { if alHas(used, "al_nth") { return alCat("al_nth(I, L) when is_list(L), I >= 0 ->\n", "    case I < length(L) of\n", "        true -> lists:nth(I + 1, L);\n", "        false -> nil\n", "    end;\n", "al_nth(_, _) -> nil.\n\n") }; return "" }(), func() any { if alHas(used, "al_car") { return alCat("al_car([H | _]) -> H;\n", "al_car(_) -> nil.\n\n") }; return "" }(), func() any { if alHas(used, "al_cdr") { return alCat("al_cdr([_ | T]) -> T;\n", "al_cdr(_) -> nil.\n\n") }; return "" }(), func() any { if alHas(used, "al_str") { return alCat("al_str(X) when is_integer(X) -> integer_to_list(X);\n", "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n", "al_str(X) when is_atom(X) -> atom_to_list(X);\n", "al_str(X) when is_list(X) -> X;\n", "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n") }; return "" }(), func() any { if alHas(used, "al_int") { return alCat("al_int(X) when is_integer(X) -> X;\n", "al_int(X) when is_float(X) -> trunc(X);\n", "al_int(S) when is_list(S) ->\n", "    case string:to_integer(string:trim(S, leading)) of\n", "        {N, _} when is_integer(N) -> N;\n", "        _ -> 0\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_f64") { return alCat("al_f64(X) when is_float(X) -> X;\n", "al_f64(X) when is_integer(X) -> float(X);\n", "al_f64(S) when is_list(S) ->\n", "    case string:to_float(S) of\n", "        {F, _} when is_float(F) -> F;\n", "        _ -> float(al_int(S))\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_sym") { return alCat("al_sym(S) when is_list(S) -> list_to_atom(S);\n", "al_sym(A) when is_atom(A) -> A.\n\n") }; return "" }(), func() any { if alHas(used, "al_vec_sum") { return alCat("al_vec_sum({al_vec, L}) -> lists:sum(L);\n", "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n") }; return "" }(), func() any { if alHas(used, "al_apply") { return "al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n" }; return "" }(), func() any { if alHas(used, "al_future") { return alCat("al_future(Thunk) ->\n", "    Ref = make_ref(),\n", "    Parent = self(),\n", "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n", "    {al_future, Ref}.\n\n") }; return "" }(), func() any { if alHas(used, "al_force") { return alCat("al_force({al_future, Ref}) ->\n", "    receive {Ref, Val} -> Val end.\n\n") }; return "" }(), func() any { if alHas(used, "al_try") { return alCat("al_try(Thunk) ->\n", "    try {al_vec, [ok, Thunk()]}\n", "    catch _:Reason -> {al_vec, [err, Reason]}\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_while") { return alCat("al_while(Cond, Body) ->\n", "    case Cond() of\n", "        true -> Body(), al_while(Cond, Body);\n", "        false -> nil\n", "    end.\n\n") }; return "" }(), func() any { if alHas(used, "al_pairp") { return alCat("al_pairp([_ | _]) -> true;\n", "al_pairp(_) -> false.\n\n") }; return "" }(), func() any { if alHas(used, "al_null") { return alCat("al_null(nil) -> true;\n", "al_null([]) -> true;\n", "al_null(_) -> false.\n\n") }; return "" }(), func() any { if alHas(used, "al_vecp") { return alCat("al_vecp({al_vec, _}) -> true;\n", "al_vecp(_) -> false.\n\n") }; return "" }(), func() any { if alHas(used, "al_futurep") { return alCat("al_futurep({al_future, _}) -> true;\n", "al_futurep(_) -> false.\n\n") }; return "" }())
	}
}

// Full Erlang rendering pipeline combining prescan, injective mangling, single-module naming, records, functions, `al_toplevel/0`, and selective helpers.
func xarRenderErlProgramDocs(forms any, annotate any, cases any, docs any) (any, any, any, any, any) {
	r := func() any {
		// with-arena
		stats := xarPrescanWithCases(forms, cases)
		df := alAt(stats, 0)
		st := alAt(stats, 1)
		ef := alAt(stats, 2)
		kw := xarErlBuildMangle(forms)
		smod := xarErlSingleMod(forms)
		stbl0 := alPut(alAt(stats, 7), "__kw_erl", kw)
		stbl := func() any { if (smod == nil) { return stbl0 }; return alPut(stbl0, "__erl_single_mod", smod) }()
		modName := func() any { if (smod == nil) { return "alien_mod" }; return xarErlModAtom(smod, kw) }()
		eff := xarFormatEffects(stats)
		banner := alCat("% [Alien pure view (erlang) | ", alStr(df), " fns, ", alStr(st), " structs | ", alStr(ef), " effectful]\n", func() any { if (eff == nil) { return "" }; return alCat("% effects: ", eff, "\n") }())
		funs, vars, exps := xarErlCollectFunsLoop(forms, nil, kw, stbl, map[any]any{}, map[any]any{}, nil, map[any]any{})
		env0 := xarErlEnvMake(map[any]any{}, map[any]any{}, kw, nil, map[any]any{}, map[any]any{}, funs, vars)
		taEntries, taSeen := xarErlCollectTypeAliasesLoop(forms, env0, stbl, "t:", 0, xarErlBuiltinTypeSet(), map[any]any{}, nil)
		safeKeys := xarErlComputeSafeTypes(taEntries, stbl, taSeen)
		safePos, expTypes := xarErlFinalizeSafeTypes(taEntries, safeKeys, map[any]any{}, nil)
		stbl2 := alPut(stbl, "__erl_safe_pos", safePos)
		recAcc, typeAcc, fnAcc, topAcc := xarErlRenderFormsLoop(forms, env0, stbl2, docs, "t:", "t:", 0, annotate, nil, nil, nil, nil)
		topExprs := reverse(topAcc)
		topFn := func() any {
			if (topExprs == nil) {
				return ""
			} else {
				tb, _u := xarErlRenderBody(topExprs, env0, stbl2, true, 1)
				return alCat("al_toplevel() ->\n    ", tb, ".\n\n")
			}
		}()
		expsAll := func() any { if (topExprs == nil) { return exps }; return xarAppendFast(exps, []any{"al_toplevel/0"}) }()
		expTypeLine := func() any { if (expTypes == nil) { return "" }; return alCat("-export_type([", stringJoin(expTypes, ", "), "]).\n") }()
		modHdr := alCat("-module(", modName, ").\n", func() any { if (expsAll == nil) { return "-export([]).\n" }; return alCat("-export([", stringJoin(expsAll, ", "), "]).\n") }(), expTypeLine, "\n")
		recStr := bytesConcat(reverse(recAcc))
		typeStr := bytesConcat(reverse(typeAcc))
		fnStr := alCat(bytesConcat(reverse(fnAcc)), topFn)
		helperStr := xarErlRenderHelpers(fnStr)
		out := alCat(banner, modHdr, recStr, typeStr, fnStr, helperStr)
		return []any{out, df, st, ef, xarCountLines(out)}
	}()
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4)
}

// Render parsed Alien forms to Erlang without raw-source docblocks.
func xarRenderErlProgram(forms any, annotate any, cases any) any {
	return xarRenderErlProgramDocs(forms, annotate, cases, map[any]any{})
}

// Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
// outcome.
// !caps: !io
func xarStReport(name any, ok any, detail any) any {
	print(alCat(func() any { if alTruthy(ok) { return "[PASS] " }; return "[FAIL] " }(), name, func() any { if (alLen(detail) == 0) { return "" }; return alCat(" -- ", detail) }()))
	return ok
}

// ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
// sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
// exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
// $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
// !caps: !fs-ro
func xarExecFileP(p any) any {
	st := sysStat(p)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
// (if group-writable) is owned by root or current user's group.
// !caps: !exec
func xarTrustedSysPathP(p any) any {
	shCmd := "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\""
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", p}, "")
	return (alHead(ex) == 0)
}

// Probe a list of standard binary directories for an executable regular file matching the requested
// tool name.
// !caps: !fs-ro
func xarWhichLoop(name any, dirs any) any {
	if (dirs == nil) {
		return ""
	} else {
		p := alCat(alHead(dirs), "/", name)
		if alTruthy(xarExecFileP(p)) {
			return p
		} else {
			return xarWhichLoop(name, alTail(dirs))
		}
	}
}

// Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
// and non-world-writable checks.
// !caps: !exec
func xarWhichLocal(name any) any {
	shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
	if (alHead(ex) == 0) {
		return alHead(alTail(ex))
	} else {
		return ""
	}
}

// Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code.
// !caps: !exec
func xarPy310OkP(p any) any {
	ex := sysExec([]any{p, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"}, "")
	return (alHead(ex) == 0)
}

// Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback.
// !caps: (!fs-ro !exec)
func xarWhichPyLoop(cands any, firstAny any, checkTrust any) (any, any) {
	if (cands == nil) {
		return nil, firstAny
	} else {
		p := alHead(cands)
		if ((alLen(p) > 0) &&
			alTruthy(xarExecFileP(p)) &&
			((!alTruthy(checkTrust)) ||
				(!(alTruthy(stringEqAt(p, 0, "/usr/local/")))) ||
				alTruthy(xarTrustedSysPathP(p)))) {
			if alTruthy(xarPy310OkP(p)) {
				return true, p
			} else {
				return xarWhichPyLoop(alTail(cands), func() any { if alEqual(firstAny, "") { return p }; return firstAny }(), checkTrust)
			}
		} else {
			return xarWhichPyLoop(alTail(cands), firstAny, checkTrust)
		}
	}
}

// Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates.
// !caps: (!fs-ro !exec)
func xarWhichPy() any {
	ok0, p0 := xarWhichPyLoop([]any{"/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"}, "", true)
	if alTruthy(ok0) {
		return p0
	} else {
		locCands := []any{
			xarWhichLocal("python3"),
			xarWhichLocal("python3.12"),
			xarWhichLocal("python3.11"),
			xarWhichLocal("python3.10"),
		}
		_ok1, p1 := xarWhichPyLoop(locCands, p0, nil)
		return p1
	}
}

// Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
// validated `$HOME/.local/bin`.
// !caps: (!fs-ro !exec)
func xarWhich(name any) any {
	if alEqual(name, "python3") {
		return xarWhichPy()
	} else {
		p := xarWhichLoop(name, []any{"/usr/bin", "/bin", "/usr/local/bin"})
		if alEqual(p, "") {
			return xarWhichLocal(name)
		} else {
			return p
		}
	}
}

// Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable.
// !caps: (!fs-ro !exec)
func xarTrustedCachedToolP(name any, p any) any {
	if alEqual(p, "") {
		return true
	} else if (alEqual(p, alCat("/usr/bin/", name)) || alEqual(p, alCat("/bin/", name))) {
		return xarExecFileP(p)
	} else if alEqual(p, alCat("/usr/local/bin/", name)) {
		return alAnd(xarExecFileP(p), func() any { return xarTrustedSysPathP(p) })
	} else if alEqual(name, "python3") {
		return (alEqual(p, xarWhichLocal("python3")) ||
			alEqual(p, xarWhichLocal("python3.12")) ||
			alEqual(p, xarWhichLocal("python3.11")) ||
			alEqual(p, xarWhichLocal("python3.10")))
	} else {
		return alEqual(p, xarWhichLocal(name))
	}
}

// Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it.
// !caps: !exec
func xarCacheDirSafeP(td any) any {
	shCmd := "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", td}, "")
	return (alHead(ex) == 0)
}

// Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery.
// !caps: !exec
func xarWriteToolCache(td any, name any, p any) any {
	shCmd := "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }"
	return sysExec([]any{"/bin/sh", "-c", shCmd, "_", td, name, p}, "")
}

// Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
// spawning workers). Strictly validates both td ownership/mode and the cached executable against
// the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
// !caps: (!fs !exec)
func xarWhichCached(name any, refPath any) any {
	td := xarTdOf(refPath)
	cf := func() any { if alEqual(td, "") { return "" }; return alCat(td, "/tool_", name, ".path") }()
	if ((alLen(cf) > 0) && (!(sysStat(cf) == nil)) && alTruthy(xarCacheDirSafeP(td))) {
		p := readFile(cf)
		if alTruthy(xarTrustedCachedToolP(name, p)) {
			return p
		} else {
			return xarWhich(name)
		}
	} else {
		return xarWhich(name)
	}
}

// Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
// logging.
func xarTdOf(path any) any {
	pos := stringFind(path, "xa_render_st_", 0)
	if (pos < 0) {
		return ""
	} else {
		sl := stringFind(path, "/", pos)
		if (sl < 0) {
			return path
		} else {
			return alSub(path, 0, sl)
		}
	}
}

// Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`.
func xarSkipTdOf(path any) any {
	pos := stringFind(path, "xa_render_st_", 0)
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

// Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
// `skips.log`.
// !caps: (!io !fs)
func xarSkip(tool any, label any, refPath any) any {
	td := xarSkipTdOf(refPath)
	print(alCat("[SKIP] ", label, ": ", tool, " not found"))
	if alEqual(td, "") {
		_ = nil
	} else {
		lp := alCat(td, "/skips.log")
		old := func() any { if (sysStat(lp) == nil) { return "" }; return readFile(lp) }()
		writeFile(lp, alCat(old, tool, "|", label, "\n"))
	}
	return nil
}

// Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`).
func xarCountNl(s any, idx any, acc any) any {
	if (idx >= alLen(s)) {
		return acc
	} else {
		return xarCountNl(s, alWrap((idx + 1)), func() any { if (alAt(s, idx) == 10) { return alWrap((acc + 1)) }; return acc }())
	}
}

// Read `skips.log` from the self-test temp directory and return the total number of skipped
// optional-tool checks.
// !caps: !fs
func xarSkipCount(td any) any {
	lp := alCat(td, "/skips.log")
	if (sysStat(lp) == nil) {
		return 0
	} else {
		return xarCountNl(readFile(lp), 0, 0)
	}
}

// "t" / "nil" / "skip" for report details
func xarOkstr(ok any, err any) any {
	if alEqual(err, "SKIPPED") {
		return "skip"
	} else if alTruthy(ok) {
		return "t"
	} else {
		return "nil"
	}
}

// Run dependency preflight for optional `python3`/`node` tools, print availability, and cache resolved paths in `td` for parallel workers.
// !caps: (!io !fs !exec)
func xarPreflightTd(td any) any {
	print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---")
	py := xarWhich("python3")
	nd := xarWhich("node")
	gf := xarWhich("gofmt")
	el := xarWhich("erlc")
	rs := xarWhich("rustc")
	xarWriteToolCache(td, "python3", py)
	xarWriteToolCache(td, "node", nd)
	xarWriteToolCache(td, "gofmt", gf)
	xarWriteToolCache(td, "erlc", el)
	xarWriteToolCache(td, "rustc", rs)
	print(alCat("  python3: ", func() any { if alEqual(py, "") { return "MISSING" }; return py }()))
	print(alCat("  node: ", func() any { if alEqual(nd, "") { return "MISSING" }; return nd }()))
	print(alCat("  gofmt: ", func() any { if alEqual(gf, "") { return "MISSING" }; return gf }()))
	print(alCat("  erlc: ", func() any { if alEqual(el, "") { return "MISSING" }; return el }()))
	print(alCat("  rustc: ", func() any { if alEqual(rs, "") { return "MISSING" }; return rs }()))
	return print("--- end preflight ---")
}

// Print the startup dependency preflight banner reporting whether optional `python3` and `node` tools
// were found.
// !caps: (!io !fs-ro !exec)
func xarPreflight() any {
	print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---")
	py := xarWhich("python3")
	nd := xarWhich("node")
	gf := xarWhich("gofmt")
	el := xarWhich("erlc")
	print(alCat("  python3: ", func() any { if alEqual(py, "") { return "MISSING" }; return py }()))
	print(alCat("  node: ", func() any { if alEqual(nd, "") { return "MISSING" }; return nd }()))
	print(alCat("  gofmt: ", func() any { if alEqual(gf, "") { return "MISSING" }; return gf }()))
	print(alCat("  erlc: ", func() any { if alEqual(el, "") { return "MISSING" }; return el }()))
	return print("--- end preflight ---")
}

// Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
// "SKIPPED")` if `python3` is absent.
// !caps: (!io !fs !exec)
func xarValidatePy(path any) (any, any) {
	py := xarWhichCached("python3", path)
	if alEqual(py, "") {
		xarSkip("python3", alCat("python syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", path}, "")
		return (alHead(res) == 0), nth(2, res)
	}
}

// Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
// absent.
// !caps: (!io !fs !exec)
func xarValidateJs(path any) (any, any) {
	node := xarWhichCached("node", path)
	if alEqual(node, "") {
		xarSkip("node", alCat("javascript syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{node, "--check", path}, "")
		return (alHead(res) == 0), nth(2, res)
	}
}

// Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
// `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
// !caps: (!io !fs !exec)
func xarValidateTs(path any) (any, any) {
	node := xarWhichCached("node", path)
	if alEqual(node, "") {
		xarSkip("node", alCat("typescript syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		jsCmd := alCat("const fs=require('fs'), m=require('module'), cp=require('child_process');", "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}", "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});", "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});", "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}")
		res := sysExec([]any{node, "-e", jsCmd, path}, "")
		if ((alHead(res) == 0) && alEqual(nth(1, res), "NO_STRIP_TS")) {
			xarSkip("node(stripTypeScriptTypes)", alCat("typescript syntax check ", path), path)
			return true, "SKIPPED"
		} else {
			return (alHead(res) == 0), nth(2, res)
		}
	}
}

// Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
// returning `(values t "SKIPPED")` if `rustc` is absent.
// !caps: (!io !fs !exec)
func xarValidateRust(path any, td any) (any, any) {
	rs := xarWhichCached("rustc", path)
	if alEqual(rs, "") {
		xarSkip("rustc", alCat("rust syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		rmeta := xarPathJoin(td, "check.rmeta")
		res := sysExec(
			[]any{rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", rmeta, path},
			"",
		)
		xarSafeUnlink(rmeta)
		return (alHead(res) == 0), nth(2, res)
	}
}

// Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent.
// !caps: (!io !fs !exec)
func xarValidateGo(path any) (any, any) {
	gf := xarWhichCached("gofmt", path)
	if alEqual(gf, "") {
		xarSkip("gofmt", "go syntax check", path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{gf, "-e", path}, "")
		return (alHead(res) == 0), nth(2, res)
	}
}

// Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent.
// !caps: (!io !fs !exec)
func xarValidateErl(path any, td any) (any, any) {
	erlc := xarWhichCached("erlc", path)
	if alEqual(erlc, "") {
		xarSkip("erlc", "erlang erlc check", path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{erlc, "-o", td, path}, "")
		return (alHead(res) == 0), alCat(nth(1, res), nth(2, res))
	}
}

// Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
// `match`, f64, vectors, and quotes.
func xarStSyntheticSrc() any {
	return alCat("(export calc-pt)\n", "(defstruct pt x y)\n", "(defstruct box tag inner)\n", "(defun-local helper-inc (x)\n", "  (let* ((x (fx+ x 1))\n", "         (y (fx* x 2))\n", "         (x (fx+ y 3)))\n", "    x))\n", "(defun match-stmt-demo (bx)\n", "  (match bx\n", "    ((box 'ok (pt px py)) (fx+ px py))\n", "    (_ 0)))\n", "(defun calc-pt (a b s m v)\n", "  (let ((pt1 (make-pt a b))\n", "        (a (fx+ a 10)))\n", "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n", "      (let* ((fn (lambda (k) (fx+ k q)))\n", "             (sub (slice s 0 2))\n", "             (ch (char-code-at sub 0))\n", "             (mv1 (map-put (make-map) 'k r))\n", "             (has (map-has mv1 'k))\n", "             (got (map-get mv1 'k))\n", "             (v0 (vec-ref v 0))\n", "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n", "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n", "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n", "             (m1 (match (make-box 'ok pt1)\n", "                   ((box 'ok (pt px py)) (fx+ px py))\n", "                   (_ (error \"bad box\")))))\n", "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n", "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n")
}

// Strip trailing ASCII whitespace and newlines from a string.
func xarTrimWsEnd(s any, i any) any {
	if (i <= 0) {
		return ""
	} else {
		cc := alAt(s, alWrap((i - 1)))
		if ((cc == 10) || (cc == 13) || (cc == 32) || (cc == 9)) {
			return xarTrimWsEnd(s, alWrap((i - 1)))
		} else {
			return alSub(s, 0, i)
		}
	}
}

// Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout).
func xarTrim(s any) any {
	return xarTrimWsEnd(s, alLen(s))
}

// Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
// execution checks.
// !caps: !exec
func xarMakeTempDir() any {
	res := sysExec([]any{"mktemp", "-d", "/tmp/xa_render_st_XXXXXX"}, "")
	if (alHead(res) == 0) {
		raw := nth(1, res)
		td := xarTrimWsEnd(raw, alLen(raw))
		if (alLen(td) > 0) {
			return td
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Remove `skips.log` and the self-test temporary directory once all checks complete.
// !caps: (!fs-rw !exec)
func xarRmTempDir(td any) any {
	if (!(td == nil)) {
		return sysExec([]any{"/bin/rm", "-rf", "--", td}, "")
	} else {
		return nil
	}
}

// Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
// syntax and idioms.
// !caps: (!io !fs !exec)
func xarStSynthetic(td any) any {
	return xarWithParsed("synthetic-all-features", forms, xarStSyntheticSrc(), func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgram(forms, "py", true)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgram(forms, "js", true)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgram(forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgram(forms, "rust", nil)
		return xarWithPyJsCheck(td, "syn", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			hasPure := alAnd(
				xarHasAll(pyOut, "pure view (python)", "0 effectful"),
				func() any {
					return xarHasAll(jsOut, "pure view (js)", "0 effectful")
				},
			)
			hasIdioms := alAnd(
				xarHasAll(pyOut, "@dataclass(frozen=True)", "match "),
				func() any {
					return alAnd(
						xarStrContainsP(jsOut, "function "),
						func() any {
							return alAnd(
								xarStrContainsP(tsOut, "export interface "),
								func() any {
									return xarStrContainsP(rsOut, "pub struct ")
								},
							)
						},
					)
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(jsOk, func() any { return alAnd(hasPure, func() any { return hasIdioms }) })
				},
			)
			return xarStReport("synthetic-all-features", ok, func() any { if alTruthy(ok) { return "py ast.parse=0, js node--check=0, ts/rust idioms ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " pure=", func() any { if alTruthy(hasPure) { return "t" }; return "nil" }(), " idioms=", func() any { if alTruthy(hasIdioms) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
// `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
// !caps: (!io !fs !exec)
func xarStEffectsPureByDefault(td any) any {
	src := alCat("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n", "(def log-msg ((s str)) -> i64 !io (print s) 0)\n", "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n", "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n", "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n")
	return xarWithParsed("effects-pure-by-default", forms, src, func() any {
		pyOut, _d1, _s1, ef1, _l1 := xarRenderProgram(forms, "py", nil)
		jsOut, _d2, _s2, _e2, _l2 := xarRenderProgram(forms, "js", nil)
		tsOut, _d3, _s3, _e3, _l3 := xarRenderProgram(forms, "ts", nil)
		rsOut, _d4, _s4, _e4, _l4 := xarRenderProgram(forms, "rust", nil)
		cmpOut, _d5, _s5, ef5, _l5 := xarRenderProgram(forms, "compact", nil)
		return xarWithPyJsCheck(td, "eff", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			reCmp := xarParseLisp(cmpOut)
			noLegacy := ((!(alTruthy(xarStrContainsP(pyOut, "!IMPURE")))) &&
				(!(alTruthy(xarStrContainsP(jsOut, "!IMPURE")))) &&
				(!(alTruthy(xarStrContainsP(pyOut, "!pure")))) &&
				(!(alTruthy(xarStrContainsP(jsOut, "@pure")))))
			hasBanner := alAnd(
				(ef1 == 4),
				func() any {
					return alAnd(
						(ef5 == 4),
						func() any {
							return alAnd(
								xarHasAll(pyOut, "[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]", "effects: sys-exec=1"),
								func() any {
									return xarStrContainsP(jsOut, "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]")
								},
							)
						},
					)
				},
			)
			hasCaps := alAnd(
				xarHasAll(pyOut, "# !caps: !io\n", "# !caps: (!io !fs-ro)\n", "# !caps: !dyn\n", "# !caps: !exec\n"),
				func() any {
					return alAnd(
						xarHasAll(jsOut, "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn"),
						func() any {
							return alAnd(
								xarStrContainsP(tsOut, "@caps !dyn"),
								func() any {
									return alAnd(
										xarHasAll(rsOut, "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n"),
										func() any {
											return alAnd(
												(!(alHead(reCmp) == nil)),
												func() any {
													return xarHasAll(cmpOut, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn")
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
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(noLegacy, func() any { return alAnd(hasBanner, func() any { return hasCaps }) })
						},
					)
				},
			)
			return xarStReport("effects-pure-by-default", ok, func() any { if alTruthy(ok) { return "py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " leg=", func() any { if alTruthy(noLegacy) { return "t" }; return "nil" }(), " bnr=", func() any { if alTruthy(hasBanner) { return "t" }; return "nil" }(), " caps=", func() any { if alTruthy(hasCaps) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
// syntax-checking both.
// !caps: (!io !fs !exec)
func xarStMiniAlien(td any) any {
	if (!alTruthy(xarRegularFileP("bench/mini_alien.aln"))) {
		return xarStReport("stress-mini-alien", true, "skipped (bench/mini_alien.aln not in cwd)")
	} else {
		t0 := sysTimeNs()
		return xarWithParsed("stress-mini-alien", forms, readFile("bench/mini_alien.aln"), func() any {
			pyOut, df, _st, _imp, pyl := xarRenderProgram(forms, "py", nil)
			jsOut, _df2, _st2, _imp2, jsl := xarRenderProgram(forms, "js", nil)
			dtMs := xarFormatMs((sysTimeNs() - t0))
			return xarWithPyJsCheck(td, "mini", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
				ok := alAnd(pyOk, func() any { return jsOk })
				return xarStReport("stress-mini-alien", ok, func() any { if alTruthy(ok) { return alCat("defuns=", alStr(df), " py_lines=", alStr(pyl), " js_lines=", alStr(jsl), " render_ms=", dtMs) }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_err=", pyErr, " js_err=", jsErr) }())
			}())
		}())
	}
}

// Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
// and short alias ops across all 4 target languages.
// !caps: (!io !fs !exec)
func xarStTypedHints(td any) any {
	src := alCat("(defstruct point (x i64) (y i64))\n", "(defstruct box (val f64))\n", "(defstruct legacy-pt (x y))\n", "(defstruct node (tag sym) val (next any))\n", "(struct pair-box (a i64) (b str))\n", "(defun add-pts ((a point) (b point)) -> point\n", "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n", "        ((y i64) (fx+ (point-y a) (point-y b))))\n", "    (make-point x y)))\n", "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n", "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n", "         (v (f64-vec-ref fv 0)))\n", "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n", "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n", "  (bind (k c) (values (len xs) (byte s 0))\n", "    (let* ((m0 (map))\n", "           (m1 (map \"a\" k \"b\" c))\n", "           (m2 (put m1 \"c\" (int v)))\n", "           (m3 (del m2 \"b\"))\n", "           (ok (has m3 \"a\"))\n", "           (g (get m3 \"a\"))\n", "           (s1 (cat (sub s 0 1) (str g)))\n", "           (x0 (at xs 0))\n", "           (sy (sym s1)))\n", "      (values (if ok (+ x0 g) 0) (str sy)))))\n", "(def- local-inc ((x i64)) -> i64 (+ x 1))\n")
	return xarWithParsed("typed-hints-all-langs", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgram(forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgram(forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgram(forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgram(forms, "rust", nil)
		return xarWithPyJsCheck(td, "ty", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			pyChk := xarHasAll(pyOut, "def add_pts(a: Point, b: Point) -> Point:", "x: int", "val: float", "list[int]", "dict[str, int]", "list[float]", "tuple[int, str]", "y: object", "class PairBox:", "def short_ops(s: str, xs: list[int], v: float) -> tuple[int, str]:", "al_at(s, 0)", "al_int(v)", "map_del(m2, \"b\")", "def local_inc(x: int) -> int:")
			jsChk := xarHasAll(jsOut, "@param {Point}", "@returns {Point}", "new Map([[\"a\", k], [\"b\", c]])", "al_at(s, 0n)", "al_int(v)")
			tsChk := xarHasAll(tsOut, "export function addPts(a: Point, b: Point): Point", "readonly x: bigint;", "readonly val: number;", "ReadonlyMap<string, bigint>", "Float64Array", "export interface PairBox", "export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]", "new Map()", "al_len(xs)")
			rsChk := xarHasAll(rsOut, "pub fn add_pts(a: Point, b: Point) -> Point", "pub x: i64,", "pub val: f64,", "HashMap<String, i64>", "Vec<f64>", "pub struct PairBox", "pub fn short_ops(s: String, xs: Vec<i64>, v: f64) -> (i64, String)", "HashMap::new()", "HashMap::from([(\"a\", k), (\"b\", c)])", "al_at(s, 0)", "(v as i64)", "g.to_string()")
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyChk,
								func() any {
									return alAnd(jsChk, func() any { return alAnd(tsChk, func() any { return rsChk }) })
								},
							)
						},
					)
				},
			)
			return xarStReport("typed-hints-all-langs", ok, func() any { if alTruthy(ok) { return "py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts_chk=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs_chk=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Self-test verifying source-preserving compact rewriting: canonical renames, preserved
// comments/quotes, shadowing safety, size shrink, and re-parse parity.
// !caps: !io
func xarStCompact() any {
	src := alCat("; keep-this-comment!\n", "(defstruct pt (x i64) (y i64))\n", "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n", "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n", "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n", "    (let* ((m0 (make-map))\n", "           (m1 (map-put m0 \"k\" (number-to-string a)))\n", "           (g (map-get m1 \"k\"))\n", "           (c (char-code-at s i))\n", "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n", "           (q '(defun string-append map-get))\n", "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n", "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n", "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n", "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n", "                  (fx+ (string-length sub) (len msg)))))\n", "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n")
	return xarWithParsed("compact-rerender-roundtrip", forms, src, func() any {
		cmpOut, _df, _st, _imp, _ln := xarRenderCompactSrc(src, forms, map[any]any{})
		hasRenames := xarHasAll(cmpOut, "(def ", "(def- ", "(struct ", "(bind ", "(map)", "(cat ", "(get ", "(number-to-string a)", "(vec-ref v 0)", "(char-code-at s i)")
		hasComment := xarStrContainsP(cmpOut, "; keep-this-comment!")
		hasQuote := xarStrContainsP(cmpOut, "'(defun string-append map-get)")
		hasF64vec := xarHasAll(cmpOut, "(f64-vec-len fv)", "(f64-vec-ref fv 0)")
		hasShadow := xarHasAll(cmpOut, "(number-to-string 5)", "(sub 1)", "(string-length sub)")
		hasTypes := xarStrContainsP(cmpOut, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64")
		shrankOk := ((alLen(cmpOut) < alLen(src)) && (xarCountLines(cmpOut) == xarCountLines(src)))
		reparsedStd := xaStdParseLisp(cmpOut)
		reparsedFast := xarParseLisp(cmpOut)
		parseOk := ((!(alHead(reparsedFast) == nil)) &&
			(xarProperListLen(reparsedStd) == 3) &&
			(xarProperListLen(alTail(reparsedFast)) == 3))
		ok := alAnd(
			hasRenames,
			func() any {
				return alAnd(
					hasComment,
					func() any {
						return alAnd(
							hasQuote,
							func() any {
								return alAnd(
									hasF64vec,
									func() any {
										return alAnd(
											hasShadow,
											func() any {
												return alAnd(hasTypes, func() any { return alAnd(shrankOk, func() any { return parseOk }) })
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
		return xarStReport("compact-rerender-roundtrip", ok, func() any { if alTruthy(ok) { return "renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok" }; return alCat("renames=", func() any { if alTruthy(hasRenames) { return "t" }; return "nil" }(), " comment=", func() any { if alTruthy(hasComment) { return "t" }; return "nil" }(), " quote=", func() any { if alTruthy(hasQuote) { return "t" }; return "nil" }(), " f64vec=", func() any { if alTruthy(hasF64vec) { return "t" }; return "nil" }(), " shadow=", func() any { if alTruthy(hasShadow) { return "t" }; return "nil" }(), " types=", func() any { if alTruthy(hasTypes) { return "t" }; return "nil" }(), " shrink=", func() any { if alTruthy(shrankOk) { return "t" }; return "nil" }(), " parse=", func() any { if alTruthy(parseOk) { return "t" }; return "nil" }()) }())
	}())
}

// Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
// and `xa-jit-sandbox` rendering across all 5 targets.
// !caps: (!io !fs !exec)
func xarStContracts(td any) any {
	src := alCat("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n", "  (requires (<= lo hi))\n", "  (ensures (and (>= result lo) (<= result hi)))\n", "  (if (< x lo) lo (if (> x hi) hi x)))\n", "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n", "  (requires (> (vec-len xs) 0))\n", "  (ensures (>= result 0))\n", "  (let* ((v1 (i64-vec-make 3 1))\n", "         (v2 (i64-vec-from-list '(1 2 3)))\n", "         (v3 (i64-vec-set v1 0 9))\n", "         (s1 (i64-vec-sum v3))\n", "         (fv2 (f64-vec-set fv 0 (f64 1)))\n", "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n", "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n", "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n")
	return xarWithParsed("contracts-and-wave1", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgram(forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgram(forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgram(forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgram(forms, "rust", nil)
		cmpOut, _dc, _sc, _ic, _lc := xarRenderCompactSrc(src, forms, map[any]any{})
		return xarWithPyJsCheck(td, "ctr", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			pyChk := xarHasAll(pyOut, "assert (lo <= hi), \"requires\"", "assert ((result >= lo) and (result <= hi)), \"ensures\"", "return result", "xs: list[int]", "f64_vec_set(", "isinstance(fv, list)", "sum(")
			jsChk := xarHasAll(jsOut, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "(fv instanceof Float64Array)", "@param {bigint[]} xs")
			tsChk := xarHasAll(tsOut, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "xs: bigint[]")
			rsChk := xarHasAll(rsOut, "debug_assert!((lo <= hi));", "debug_assert!(((result >= lo) && (result <= hi)));", "xs: Vec<i64>", "f64_vec_set(", "let result =")
			cmpChk := xarHasAll(cmpOut, "(requires (<= lo hi))", "(requires (> (vec-len xs) 0))", "(f64-vec-set ", "(f64-vecp fv)", "(ensures (>= result 0))")
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyChk,
								func() any {
									return alAnd(
										jsChk,
										func() any {
											return alAnd(tsChk, func() any { return alAnd(rsChk, func() any { return cmpChk }) })
										},
									)
								},
							)
						},
					)
				},
			)
			return xarStReport("contracts-and-wave1", ok, func() any { if alTruthy(ok) { return "py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts_chk=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs_chk=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " cmp_chk=", func() any { if alTruthy(cmpChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
// `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
// !caps: (!io !fs !exec)
func xarStAdtAndDecreases(td any) any {
	src := alCat("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit n) n)\n", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n", "(def sample-expr () -> Expr\n", "  (Add (Lit 2) (Lit 3)))\n", "(def is-lit ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit _) 1)\n", "    (t 0)))\n", "(def is-lit-expr ((e Expr)) -> i64\n", "  (+ 0 (match e\n", "         ((Lit _) 1)\n", "         (t 0))))\n", "(def is-add ((e Expr)) -> i64\n", "  (match e\n", "    ((Add _ _) 1)\n", "    (else 0)))\n", "(def bool-t ((b bool)) -> i64\n", "  (match b\n", "    (t 1)\n", "    (else 0)))\n", "(def sum-to ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 0))\n", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n", "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n", "  (let* ((raw (mmap-file p))\n", "         (ax (f64-vec-axpy a x y))\n", "         (st (xa-jit-sandbox-stats))\n", "         (srv (unix-listen \"/tmp/s\"))\n", "         (cli (unix-connect \"/tmp/s\"))\n", "         (acc (unix-accept srv))\n", "         (ln (unix-read-line acc))\n", "         (wr (unix-write cli \"ok\")))\n", "    (unix-close acc)\n", "    (unix-close cli)\n", "    (unix-close srv)\n", "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n")
	return xarWithParsed("adt-and-decreases", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgram(forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgram(forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgram(forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgram(forms, "rust", nil)
		cmpOut, _dc, _sc, _ic, _lc := xarRenderCompactSrc(src, forms, map[any]any{})
		return xarWithPyJsCheck(td, "adt", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			pyChk := xarHasAll(pyOut, "@dataclass(frozen=True)", "class Lit:", "class Add:", "Expr = Lit | Add", "case _:", "case True:", "(1 if isinstance(", "# decreases: n", "assert (n >= 0), \"requires\"", "assert (result >= 0), \"ensures\"", "mmap_file(", "f64_vec_axpy(", "xa_jit_sandbox_stats(", "unix_listen(", "effects: xa-jit-call=1, io=9")
			jsChk := xarHasAll(jsOut, "@typedef", "function Lit(n)", "function Add(a, b)", "} else {", "(__xar_m === true)", "// decreases: n", "mmapFile(", "f64VecAxpy(")
			tsChk := xarHasAll(tsOut, "export type Expr = ", "export function Lit(", "export function Add(", "} else {", "(__xar_m === true)", "// decreases: n")
			rsChk := xarHasAll(rsOut, "#[derive(Debug, Clone, PartialEq)]", "pub enum Expr", "Lit(i64),", "Add(Box<Expr>, Box<Expr>),", "Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))", "_ => {", "true => {", "// decreases: n")
			cmpFast := xarParseLisp(cmpOut)
			cmpChk := alAnd(
				(!(alHead(cmpFast) == nil)),
				func() any {
					return xarHasAll(cmpOut, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)")
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyChk,
								func() any {
									return alAnd(
										jsChk,
										func() any {
											return alAnd(tsChk, func() any { return alAnd(rsChk, func() any { return cmpChk }) })
										},
									)
								},
							)
						},
					)
				},
			)
			return xarStReport("adt-and-decreases", ok, func() any { if alTruthy(ok) { return "py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts_chk=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs_chk=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " cmp_chk=", func() any { if alTruthy(cmpChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
// JS/TS `_tag`, comment `*/`/newline sanitization, and `_xa_m0` hygiene.
// !caps: (!io !fs !exec)
func xarStSecurityFixes(td any) any {
	src := alCat("(data Opt (None) (Some (val i64)))\n", "(data TagNode (Leaf (tag sym)) (EmptyVal))\n", "(def opt-or ((o Opt) (d i64)) -> i64\n", "  (match o (None d) ((Some v) v)))\n", "(def mk-none () -> Opt None)\n", "(def mk-empty-tag () -> TagNode EmptyVal)\n", "(def match-tag ((n TagNode)) -> sym\n", "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n", "(def cmt-safe ((s str) (n i64)) -> i64\n", "  (requires (equal s \"*/ alert(1) /*\"))\n", "  (decreases \"a\\nb\")\n", "  n)\n", "(def py-sym-match ((_g0 i64) (x any)) -> i64\n", "  (match x ('ok _g0) (_ 0)))\n")
	return xarWithParsed("security-fixes", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgramSrc(src, forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgramSrc(src, forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgramSrc(src, forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgramSrc(src, forms, "rust", nil)
		return xarWithPyJsCheck(td, "sec", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			sanNl := alEqual(xarSanitizeComment("a\nb*/c", true), "a b* /c")
			pyChk := alAnd(
				sanNl,
				func() any {
					return xarHasAll(pyOut, "return None_()", "case None_():", "class EmptyVal:", "TagNode = Leaf | EmptyVal", "return EmptyVal()", "case EmptyVal():", "_xa_m0", "# decreases: \"a\\nb\"")
				},
			)
			jsChk := alAnd(
				xarHasAll(jsOut, "return None();", "=== \"None\"", "_tag: \"Leaf\", tag", "return EmptyVal();", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)"),
				func() any {
					return (!(alTruthy(xarStrContainsP(jsOut, "*/ alert(1)"))))
				},
			)
			tsChk := alAnd(
				xarHasAll(tsOut, "return None();", "export type TagNode =", "return EmptyVal();", "{ _tag: \"Leaf\"; tag:", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)"),
				func() any {
					return (!(alTruthy(xarStrContainsP(tsOut, "*/ alert(1)"))))
				},
			)
			rsChk := xarHasAll(rsOut, "Opt::None", "pub enum TagNode", "TagNode::EmptyVal =>", "// decreases: \"a\\nb\"")
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyChk,
								func() any {
									return alAnd(jsChk, func() any { return alAnd(tsChk, func() any { return rsChk }) })
								},
							)
						},
					)
				},
			)
			return xarStReport("security-fixes", ok, func() any { if alTruthy(ok) { return "0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts_chk=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs_chk=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
// `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
// !caps: (!io !fs !exec)
func xarStSprint234(td any) any {
	src := alCat("(data (Option a) (None) (Some (val a)))\n", "(data (Result a e) (Ok (val a)) (Err (err e)))\n", "(struct (Box a) (val a))\n", "(data Msg (Ping (n i64)))\n", "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n", "  (Some x))\n", "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n", "  (match o\n", "    ((Some v) :when (> v 0) v)\n", "    ((Some v) 0)\n", "    (None 0)))\n", "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n", "  (funcall f x))\n", "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n", "  (with-arena\n", "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n", "      (let ((d (f32-vec-dot a tmp))\n", "            (s1 (i32-vec-sum b))\n", "            (idx (u8-vec-find c 65 0)))\n", "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n", "(def check-res ((r (Result i64 str))) -> i64\n", "  (match r\n", "    ((Ok v) :when (> v 10) v)\n", "    ((Ok v) (unwrap-pos (Some v)))\n", "    ((Err _) -1)))\n", "(def guard-fall ((x i64)) -> i64\n", "  (match x\n", "    (n :when (> n 5) n)\n", "    (_ 0)))\n", "(def wait-msg () -> i64\n", "  (recv-match\n", "    ((Ping v) :when (> v 0) v)\n", "    ((:after 50) 0)))\n", "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n", "  (par-let (((a i64) (force (future 10)))\n", "            (b (if (futurep (future 1)) 1 0)))\n", "    (let ((ys (pmap-vec f xs)))\n", "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n", "(module Geo\n", "  (export norm2)\n", "  (import Extra :only (helper) :as ex)\n", "  (def norm2 ((x i64)) -> i64\n", "    (+ (ex/helper x) 1)))\n")
	return xarWithParsed("sprint234", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgramSrc(src, forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgramSrc(src, forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgramSrc(src, forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgramSrc(src, forms, "rust", nil)
		cmpSrc, _d5, _s5, _i5, _l5 := xarRenderCompactSrc(src, forms, nil)
		cmpAst, _d6, _s6, _i6, _l6 := xarRenderProgram(forms, "compact", nil)
		return xarWithPyJsCheck(td, "sp234", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			reSrc := xarParseLisp(cmpSrc)
			reAst := xarParseLisp(cmpAst)
			pyChk := alAnd(
				xarHasAll(pyOut, "Generic[A]", "Option[int]", "Result[int, str]", "f32_vec_dot", "if (v > 0):", "if (n > 5):", "# with-arena", "# par-let", "pmap_vec", "pfold", "futurep", "force(future(10))", "# recv-match", "pure view (python)", "2 effectful", "# !caps: (!io !fs-ro)", "# !caps: !dyn", "ex.helper", "!unique"),
				func() any {
					return (!(alTruthy(xarStrContainsP(pyOut, "!pure"))))
				},
			)
			jsChk := alAnd(
				xarHasAll(jsOut, "f32VecDot", "@caps (!io !fs-ro)", "@caps !dyn", "with-arena", "// par-let", "pmapVec", "pfold", "recv-match", "ex.helper", "&&"),
				func() any {
					return (!(alTruthy(xarStrContainsP(jsOut, "@pure"))))
				},
			)
			tsChk := xarHasAll(tsOut, "type Option<A> =", "type Result<A, E> =", "interface Box<A>", "Option<bigint>", "Result<bigint, string>", "@caps !dyn", "namespace geo", "ex.helper", "// par-let", "pmapVec", "Float32Array")
			rsChk := xarHasAll(rsOut, "pub enum Option<A>", "pub struct Box<A>", "Option<i64>", "Result<i64, String>", "// !caps: !dyn", "if (v > 0) =>", "pub mod geo", "ex::helper", "// par-let", "pmap_vec", "Vec<f32>")
			cmpChk := alAnd(
				(!(alHead(reSrc) == nil)),
				func() any {
					return alAnd(
						(!(alHead(reAst) == nil)),
						func() any {
							return alAnd(
								xarHasAll(cmpSrc, "(Option a)", "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", "(x i64 (> x 0))", "-> (i64 (>= result 0))", ":when", "(with-arena", "(par-let", "(recv-match", "(module Geo"),
								func() any {
									return xarHasAll(cmpAst, "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", ":when", "(with-arena", "(par-let", "(pmap-vec", "(pfold", "(recv-match", "(module geo")
								},
							)
						},
					)
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyChk,
								func() any {
									return alAnd(
										jsChk,
										func() any {
											return alAnd(tsChk, func() any { return alAnd(rsChk, func() any { return cmpChk }) })
										},
									)
								},
							)
						},
					)
				},
			)
			return xarStReport("sprint234", ok, func() any { if alTruthy(ok) { return "py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts_chk=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs_chk=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " cmp_chk=", func() any { if alTruthy(cmpChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
// truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
func xarStFidSrc() any {
	return alCat("(def foo-bar (x) (+ x 1))\n", "(def foo_bar (x) (+ x 1000))\n", "(def a? (x) x)\n", "(def a-p (x) x)\n", "(def class (x) x)\n", "(def class_ (x) x)\n", "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n", "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n", "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n", "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n", "(def truthy (x) (if x 'yes 'no))\n", "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n", "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n", "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n", "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n", "(def big () 100000000000000000000)\n")
}

// Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
// parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
// !caps: (!io !fs !exec)
func xarStFidelity(td any) any {
	return xarWithParsed("render-fidelity", forms, xarStFidSrc(), func() any {
		py, _d1, _s1, _i1, _l1 := xarRenderProgram(forms, "py", nil)
		js, _d2, _s2, _i2, _l2 := xarRenderProgram(forms, "js", nil)
		ts, _d3, _s3, _i3, _l3 := xarRenderProgram(forms, "ts", nil)
		rs, _d4, _s4, _i4, _l4 := xarRenderProgram(forms, "rust", nil)
		return xarWithPyJsCheck(td, "fid", py, js, pyOk, pyErr, jsOk, jsErr, func() any {
			mPy := xarHasAll(py, "def foo_bar(x)", "def foo_bar_2(x)", "foo_bar_2(1)", "def a_p_2(x)", "def class__2(x)")
			mJs := xarHasAll(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)")
			mRs := xarHasAll(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x")
			dPy := xarHasAll(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))")
			dJs := alAnd(
				xarHasAll(js, "al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(js, "(a / b)")))) && (!(alTruthy(xarStrContainsP(js, "(a % b)")))))
				},
			)
			dTs := xarHasAll(ts, "al_div(a, b)", "function al_mod(a: any, b: any)")
			dRs := alAnd(
				xarHasAll(rs, "al_div(a, b)", "al_mod(a, b)", "fn al_div(a: i64, b: i64)", "(if (a == 1) { 42 } else { None })"),
				func() any {
					return (!(alTruthy(xarStrContainsP(rs, "(a / b)"))))
				},
			)
			lRs := xarHasAll(rs, "let x_2 = y;", "let y_2 = x;")
			lPy := xarHasAll(py, "x_2 = y", "y_2 = x", "x_2 = 2")
			tPy := alAnd(
				xarHasAll(py, "if al_truthy(x):", "def al_truthy(x)", "al_truthy(a)", "al_or(", "((a < 1) and al_truthy(g(b)))"),
				func() any {
					return (!(alTruthy(xarStrContainsP(py, "if x:"))))
				},
			)
			tJs := alAnd(
				xarHasAll(js, "if (al_truthy(x))", "const al_truthy ="),
				func() any {
					return (!(alTruthy(xarStrContainsP(js, "if (x)"))))
				},
			)
			tTs := xarStrContainsP(ts, "al_truthy(x)")
			eJs := xarHasAll(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)")
			ePy := xarHasAll(py, "al_eq(a, b)", "def al_eq(a, b)")
			iAll := alAnd(
				xarStrContainsP(py, "al_at(v, -1)"),
				func() any {
					return alAnd(
						xarStrContainsP(js, "al_at(v, -1n)"),
						func() any {
							return alAnd(
								xarStrContainsP(rs, "al_vec_ref(v, -2)"),
								func() any {
									return alAnd(
										xarStrContainsP(js, "al_vec_ref(v, 1n)"),
										func() any {
											return xarStrContainsP(py, "v[1]")
										},
									)
								},
							)
						},
					)
				},
			)
			wAll := alAnd(
				xarHasAll(py, "al_wrap((a + 1))", "def al_wrap(x)"),
				func() any {
					return alAnd(
						xarStrContainsP(js, "al_wrap((a * a))"),
						func() any {
							return alAnd(
								xarStrContainsP(rs, "al_wrap((a << 3))"),
								func() any {
									return xarStrContainsP(ts, "al_wrap((-a))")
								},
							)
						},
					)
				},
			)
			bAll := alAnd(
				xarStrContainsP(js, "100000000000000000000n"),
				func() any {
					return alAnd(
						xarStrContainsP(py, "return 100000000000000000000"),
						func() any {
							return xarStrContainsP(rs, "bigint(\"100000000000000000000\")")
						},
					)
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								mPy,
								func() any {
									return alAnd(
										mJs,
										func() any {
											return alAnd(
												mRs,
												func() any {
													return alAnd(
														dPy,
														func() any {
															return alAnd(
																dJs,
																func() any {
																	return alAnd(
																		dTs,
																		func() any {
																			return alAnd(
																				dRs,
																				func() any {
																					return alAnd(
																						lRs,
																						func() any {
																							return alAnd(
																								lPy,
																								func() any {
																									return alAnd(
																										tPy,
																										func() any {
																											return alAnd(
																												tJs,
																												func() any {
																													return alAnd(
																														tTs,
																														func() any {
																															return alAnd(
																																eJs,
																																func() any {
																																	return alAnd(
																																		ePy,
																																		func() any {
																																			return alAnd(iAll, func() any { return alAnd(wAll, func() any { return bAll }) })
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
			return xarStReport("render-fidelity", ok, func() any { if alTruthy(ok) { return "injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " mangle=", func() any { if alTruthy(mPy) { return "t" }; return "nil" }(), func() any { if alTruthy(mJs) { return "t" }; return "nil" }(), func() any { if alTruthy(mRs) { return "t" }; return "nil" }(), " div=", func() any { if alTruthy(dPy) { return "t" }; return "nil" }(), func() any { if alTruthy(dJs) { return "t" }; return "nil" }(), func() any { if alTruthy(dTs) { return "t" }; return "nil" }(), func() any { if alTruthy(dRs) { return "t" }; return "nil" }(), " let=", func() any { if alTruthy(lRs) { return "t" }; return "nil" }(), func() any { if alTruthy(lPy) { return "t" }; return "nil" }(), " truthy=", func() any { if alTruthy(tPy) { return "t" }; return "nil" }(), func() any { if alTruthy(tJs) { return "t" }; return "nil" }(), func() any { if alTruthy(tTs) { return "t" }; return "nil" }(), " eq=", func() any { if alTruthy(eJs) { return "t" }; return "nil" }(), func() any { if alTruthy(ePy) { return "t" }; return "nil" }(), " at=", func() any { if alTruthy(iAll) { return "t" }; return "nil" }(), " wrap=", func() any { if alTruthy(wAll) { return "t" }; return "nil" }(), " big=", func() any { if alTruthy(bAll) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
// rewritten to non-equivalent polymorphic aliases.
func xarStCfKept(o any) any {
	return xarHasAll(o, "(number-to-string a)", "(symbol-to-string a)", "(string-length s)", "(vec-ref a 0)", "(char-code-at s 0)", "(map-put a b 1)", "(vec-set a 0 1)", "(string-to-number s)", "(f64->str a)", "(f64->int a)", "(string-to-symbol s)", "(map-len a)", "(vec-len a)")
}

// Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
// `map-get`/`has`/`del`) still canonicalize.
func xarStCfSafe(o any) any {
	return xarHasAll(o, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)")
}

// Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
// exact aliases, and respect pattern-bound shadowing.
// !caps: !io
func xarStCompactFidelity() any {
	src := alCat("(def f (a b s)\n", "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n", "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n", "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n", "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n", "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n")
	return xarWithParsed("compact-fidelity", forms, src, func() any {
		out, _d, _s, _i, _l := xarRenderCompactSrc(src, forms, map[any]any{})
		out2, _d2, _s2, _i2, _l2 := xarRenderCompact(forms, "", map[any]any{})
		ok := alAnd(
			xarStCfKept(out),
			func() any {
				return alAnd(
					xarStCfKept(out2),
					func() any {
						return alAnd(
							xarStCfSafe(out),
							func() any {
								return alAnd(
									xarStCfSafe(out2),
									func() any {
										return alAnd(
											xarStrContainsP(out, "(substring \"ab\" 0 1)"),
											func() any {
												return xarStrContainsP(out2, "(substring \"ab\" 0 1)")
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
		return xarStReport("compact-fidelity", ok, func() any { if alTruthy(ok) { return "typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize" }; return alCat("src-rewriter=", out, " ast-rewriter=", out2) }())
	}())
}

// Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
// generic-arity vs refinement return-type disambiguation.
// !caps: (!io !fs !exec)
func xarStModScopeAndRefinements(td any) any {
	src := alCat("(struct Point (x i64) (y i64))\n", "(struct (Box a) (val a))\n", "(data (Option a) (None) (Some (val a)))\n", "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n", "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n", "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n", "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n", "(module Alpha\n", "  (export helper Tag MakeTag EmptyTag)\n", "  (struct Tag (v i64))\n", "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n", "  (def helper ((x i64)) -> i64 (+ x 1))\n", "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n", "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n", "(module Beta\n", "  (export helper Tag MakeTag EmptyTag)\n", "  (struct Tag (v i64))\n", "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n", "  (def helper ((x i64)) -> i64 (+ x 10))\n", "  (def use-beta ((x i64)) -> i64 (helper x)))\n", "(module foo-bar (export k) (def k () -> i64 1))\n", "(module foo_bar (export k) (def k () -> i64 2))\n", "(import Alpha :as al)\n", "(import Beta :only (helper))\n", "(import ExtMod :only (extfn))\n", "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n")
	return xarWithParsed("mod-scope-and-refinements", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgramSrc(src, forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgramSrc(src, forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgramSrc(src, forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgramSrc(src, forms, "rust", nil)
		cmpAst, _d5, _s5, _i5, _l5 := xarRenderProgram(forms, "compact", nil)
		return xarWithPyJsCheck(td, "r3m2h1", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			pyChk := alAnd(
				xarHasAll(pyOut, "def use_box_opt(x: int) -> Box[Option[int]]:", "def use_box_ref(x: int) -> Box[int]:", "def use_point_ref(x: int) -> Point:", "assert (point_x(result) > 0), \"ensures\"", "assert (not (result is None)), \"ensures\"", "assert (box_val(result) > 0), \"ensures\"", "def alpha__helper(", "def beta__helper(", "class Alpha__Tag:", "class Beta__Tag:", "class Alpha__MakeTag:", "class Beta__MakeTag:", "alpha__helper(5)", "beta__helper(5)", "return beta__helper(x)", "from extmod import extfn"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(pyOut, "import alpha")))) &&
						(!(alTruthy(xarStrContainsP(pyOut, "from beta import")))))
				},
			)
			jsChk := alAnd(
				xarHasAll(jsOut, "@returns {Box<Option<bigint>>}", "@ensures (pointX(result) > 0n)", "@ensures (!(result === null))", "function alpha__helper(", "function beta__helper(", "class Alpha__Tag", "class Beta__Tag", "alpha__helper(5n)", "beta__helper(5n)", "// import extmod (extfn)"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(jsOut, "// import alpha")))) &&
						(!(alTruthy(xarStrContainsP(jsOut, "// import beta")))))
				},
			)
			tsRsCmpChk := alAnd(
				xarHasAll(tsOut, "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;"),
				func() any {
					return alAnd(
						xarHasAll(rsOut, "Box<Option<i64>>", "pub mod foo_bar", "pub mod foo_bar_2", "use crate::alpha as al;", "debug_assert!((point_x(result) > 0));"),
						func() any {
							return xarHasAll(cmpAst, "-> (box (option i64))", "-> (point (> (point-x result) 0))", "-> (list (not (null result)))")
						},
					)
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(pyChk, func() any { return alAnd(jsChk, func() any { return tsRsCmpChk }) })
						},
					)
				},
			)
			return xarStReport("mod-scope-and-refinements", ok, func() any { if alTruthy(ok) { return "inline module scoping (py/js) & generic-arity refinements ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " trc=", func() any { if alTruthy(tsRsCmpChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
// Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
// match patterns, and non-literal symbol tokens.
func xarStFloatSrc() any {
	return alCat("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n", "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n", "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n", "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n", "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n")
}

// f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
// literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
// !caps: (!io !fs !exec)
func xarStFloatLiterals(td any) any {
	pres := xarParseLisp(xarStFloatSrc())
	if (alHead(pres) == nil) {
		return xarStReport("float-literals", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _d1, _s1, _i1, _l1 := xarRenderProgram(forms, "py", nil)
		js, _d2, _s2, _i2, _l2 := xarRenderProgram(forms, "js", nil)
		ts, _d3, _s3, _i3, _l3 := xarRenderProgram(forms, "ts", nil)
		rs, _d4, _s4, _i4, _l4 := xarRenderProgram(forms, "rust", nil)
		return xarStFloatCheck(td, py, js, ts, rs)
	}
}

// Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
// literal rendering and non-literal symbol preservation.
// !caps: (!io !fs !exec)
func xarStFloatCheck(td any, py any, js any, ts any, rs any) any {
	pyp := xarPathJoin(td, "fl.py")
	jsp := xarPathJoin(td, "fl.js")
	writeFile(pyp, py)
	writeFile(jsp, js)
	pyOk, pyErr := xarValidatePy(pyp)
	jsOk, jsErr := xarValidateJs(jsp)
	pyb := xarWhichCached("python3", td)
	nodeb := xarWhichCached("node", td)
	pr := func() any {
		if alEqual(pyb, "") {
			xarSkip("python3", "float-literals python execution", pyp)
			return []any{0, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""}
		} else {
			return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(plain())\n"))
		}
	}()
	jr := func() any {
		if alEqual(nodeb, "") {
			xarSkip("node", "float-literals node execution", jsp)
			return []any{0, "1.5,1e+22,5e-324,0.1,100000,0.25", ""}
		} else {
			return sysExec([]any{nodeb, "-"}, alCat(js, "\nconsole.log(plain().join(\",\"));\n"))
		}
	}()
	txtOk := alAnd(
		xarStrContainsP(py, "(3.14159 * (r * r))"),
		func() any {
			return alAnd(
				xarStrContainsP(py, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]"),
				func() any {
					return alAnd(
						xarStrContainsP(py, "al_equal(__xar_m, 1.5)"),
						func() any {
							return alAnd(
								xarStrContainsP(py, "sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")"),
								func() any {
									return alAnd(
										xarStrContainsP(js, "(3.14159 * (r * r))"),
										func() any {
											return alAnd(
												xarStrContainsP(js, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,"),
												func() any {
													return alAnd(
														xarStrContainsP(js, "(__xar_m === 1.5)"),
														func() any {
															return alAnd(
																xarStrContainsP(ts, "(3.14159 * (r * r))"),
																func() any {
																	return alAnd(
																		xarStrContainsP(ts, "-0.0"),
																		func() any {
																			return alAnd(
																				xarStrContainsP(rs, "(3.14159 * (r * r))"),
																				func() any {
																					return alAnd(
																						xarStrContainsP(rs, "vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,"),
																						func() any {
																							return xarStrContainsP(rs, "1.5 =>")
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
	runOk := ((alHead(pr) == 0) &&
		alEqual(xarTrim(alHead(alTail(pr))), "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") &&
		(alHead(jr) == 0) &&
		alEqual(xarTrim(alHead(alTail(jr))), "1.5,1e+22,5e-324,0.1,100000,0.25"))
	ok := alAnd(
		pyOk,
		func() any {
			return alAnd(jsOk, func() any { return alAnd(txtOk, func() any { return runOk }) })
		},
	)
	xarSafeUnlink(pyp)
	xarSafeUnlink(jsp)
	return xarStReport("float-literals", ok, func() any { if alTruthy(ok) { return "f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols" }; return alCat("txt=", func() any { if alTruthy(txtOk) { return "t" }; return "nil" }(), " run=", func() any { if alTruthy(runOk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr, " py=", xarTrim(alHead(alTail(pr))), " js=", xarTrim(alHead(alTail(jr))), "\n", py) }())
}

// JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
// and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
// !caps: (!io !fs !exec)
func xarStJsInts(td any) any {
	src := alCat("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n", "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)", " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)", " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)", " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))", " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")", " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n", "(def bad () (+ 1 1.5))\n", "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("js-integers", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		js, _a, _b, _c, _d := xarRenderProgram(forms, "js", nil)
		ts, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "ts", nil)
		nodeb := xarWhichCached("node", td)
		want := "15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30"
		jr := func() any {
			if alEqual(nodeb, "") {
				xarSkip("node", "js-integers execution", alCat(td, "/x"))
				return []any{0, want, ""}
			} else {
				return sysExec(
					[]any{nodeb, "-"},
					alCat(js, "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n", "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n"),
				)
			}
		}()
		ok := alAnd(
			(alHead(jr) == 0),
			func() any {
				return alAnd(
					alEqual(xarTrim(alHead(alTail(jr))), want),
					func() any {
						return alAnd(
							xarStrContainsP(js, "9007199254740993n"),
							func() any {
								return alAnd(
									xarStrContainsP(js, "integer model: every Alien integer is a BigInt"),
									func() any {
										return xarStrContainsP(ts, "bigint")
									},
								)
							},
						)
					},
				)
			},
		)
		return xarStReport("js-integers", ok, func() any { if alTruthy(ok) { return "js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws" }; return alCat("js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr))) }())
	}
}

// Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
// confirming a `nil` `case` key never matches.
// !caps: (!io !fs !exec)
func xarStBytesCase(td any) any {
	src := alCat("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n", "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n", "(def cm (x) (case x (nil 0) (else 3)))\n")
	return xarWithParsed("bytes-and-nil-case", forms, src, func() any {
		py, _a, _b, _c, _d := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		rs, _a3, _b3, _c3, _d3 := xarRenderProgram(forms, "rust", nil)
		pyb := xarWhichCached("python3", td)
		nodeb := xarWhichCached("node", td)
		pr := func() any {
			if alEqual(pyb, "") {
				xarSkip("python3", "bytes-and-nil-case python execution", alCat(td, "/x"))
				return []any{0, "[6, 195, 195, 3] 9 3 1 1 9", ""}
			} else {
				return sysExec(
					[]any{pyb, "-"},
					alCat(py, "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n"),
				)
			}
		}()
		jr := func() any {
			if alEqual(nodeb, "") {
				xarSkip("node", "bytes-and-nil-case javascript execution", alCat(td, "/x"))
				return []any{0, "6,195,195,3 9 3 1 1 9", ""}
			} else {
				return sysExec(
					[]any{nodeb, "-"},
					alCat(js, "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n"),
				)
			}
		}()
		ok := alAnd(
			(alHead(pr) == 0),
			func() any {
				return alAnd(
					alEqual(xarTrim(alHead(alTail(pr))), "[6, 195, 195, 3] 9 3 1 1 9"),
					func() any {
						return alAnd(
							(alHead(jr) == 0),
							func() any {
								return alAnd(
									alEqual(xarTrim(alHead(alTail(jr))), "6,195,195,3 9 3 1 1 9"),
									func() any {
										return alAnd(
											(!(alTruthy(xarStrContainsP(py, "case None")))),
											func() any {
												return alAnd(
													(!(alTruthy(xarStrContainsP(js, "case null")))),
													func() any {
														return alAnd(
															(!(alTruthy(xarStrContainsP(rs, "None =>")))),
															func() any {
																return xarStrContainsP(rs, "approximate: byte-string sub")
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
		return xarStReport("bytes-and-nil-case", ok, func() any { if alTruthy(ok) { return "py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches" }; return alCat("py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr))) }())
	}())
}

// Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
// defs and deduplicate across all 4 targets.
// !caps: (!io !fs !exec)
func xarStShadowing(td any) any {
	src := alCat("(def g () 10)\n", "(def- h () 5)\n", "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n", "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n", "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n", "(def f3 (g) (+ g 1))\n", "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n", "(module ShMod\n", "  (export mg mf)\n", "  (def mg () 10)\n", "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n", "(import ShMod)\n", "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n")
	return xarWithParsed("shadowing-dedup", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgramSrc(src, forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgramSrc(src, forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgramSrc(src, forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgramSrc(src, forms, "rust", nil)
		return xarWithPyJsCheck(td, "shad", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, func() any {
			pyChk := alAnd(
				xarHasAll(pyOut, "g_2 = 20", "y = (g() + 1)", "return (g_2 + y)", "h_2 = 20", "x_2 = 20", "def f3(g):", "def mf_imp():", "mg_2 = 20"),
				func() any {
					return (!(alTruthy(xarStrContainsP(pyOut, "par_let(x("))))
				},
			)
			jsChk := alAnd(
				xarHasAll(jsOut, "const g_2 = 20n;", "const y = (g() + 1n);", "return (g_2 + y);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g)", "const mg_2 = 20n;"),
				func() any {
					return (!(alTruthy(xarStrContainsP(jsOut, "parLet(x("))))
				},
			)
			tsChk := alAnd(
				xarHasAll(tsOut, "const g_2 = 20n;", "const y = (g() + 1n);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g: unknown)", "const mg_2 = 20n;"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(tsOut, "parLet(x(")))) &&
						(!(alTruthy(xarStrContainsP(tsOut, "const mg = 20n;")))))
				},
			)
			rsChk := alAnd(
				xarHasAll(rsOut, "let g_2 = 20;", "let y = (g() + 1);", "(g_2 + y)", "let h_2 = 20;", "let x_2 = 20;", "let y = (x + 1);", "pub fn f3(g: Val)", "let mg_2 = 20;"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(rsOut, "par_let(x(")))) &&
						(!(alTruthy(xarStrContainsP(rsOut, "let mg = 20;")))))
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyChk,
								func() any {
									return alAnd(jsChk, func() any { return alAnd(tsChk, func() any { return rsChk }) })
								},
							)
						},
					)
				},
			)
			return xarStReport("shadowing-dedup", ok, func() any { if alTruthy(ok) { return "top-level/module def shadowing & Rust let dedup ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts_chk=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs_chk=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}())
	}())
}

// Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
// in JS/Rust, compact preservation, and bad-step rejection.
// !caps: (!io !fs !exec)
func xarStThreadLast(td any) any {
	src := alCat("(def inc (x) (+ x 1))\n", "(def g (a b) (+ a b))\n", "(def h (a b) (- a b))\n", "(def demo () (->> 5 inc (- 20) inc))\n", "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n", "(print (demo))\n", "(print (ord))\n")
	return xarWithParsed("thread-last-render", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgramSrc(src, forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgramSrc(src, forms, "js", nil)
		rsOut, _d3, _s3, _i3, _l3 := xarRenderProgramSrc(src, forms, "rust", nil)
		cmpOut := xarCompactSrcRewrite(src, forms)
		pyP := xarPathJoin(td, "th.py")
		_w := writeFile(pyP, pyOut)
		pyb := xarWhichCached("python3", td)
		pr := func() any {
			if alEqual(pyb, "") {
				xarSkip("python3", "thread-last-render python execution", alCat(td, "/x"))
				return []any{0, "15\n1\n2\n3\n85", ""}
			} else {
				return sysExec([]any{pyb, pyP}, "")
			}
		}()
		_u := xarSafeUnlink(pyP)
		pyOk := ((alHead(pr) == 0) && alEqual(xarTrim(nth(1, pr)), "15\n1\n2\n3\n85"))
		jsChk := xarHasAll(jsOut, "__th_1", "inc(")
		rsChk := xarHasAll(rsOut, "__th_1", "inc(")
		cmpChk := xarStrContainsP(cmpOut, "(->> 5 inc (- 20) inc)")
		badChk := ((!alTruthy(xarThreadStepOkP(42))) &&
			(!alTruthy(xarThreadStepOkP(true))) &&
			(!(alTruthy(xarThreadStepOkP([]any{true, 1})))) &&
			(!(alTruthy(xarThreadStepOkP([]any{nil, 2})))) &&
			(!(alTruthy(xarThreadStepOkP([]any{42, 2})))) &&
			(!(alTruthy(xarThreadStepOkP([]any{alSym("let"), []any{[]any{alSym("x"), 1}}, alSym("x")})))))
		ok := alAnd(
			pyOk,
			func() any {
				return alAnd(
					jsChk,
					func() any {
						return alAnd(rsChk, func() any { return alAnd(cmpChk, func() any { return badChk }) })
					},
				)
			},
		)
		return xarStReport("thread-last-render", ok, func() any { if alTruthy(ok) { return "py=15,1,2,3,85 js/rs/compact/bad-step ok" }; return alCat("py=", xarTrim(nth(1, pr)), " js=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " rs=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " cmp=", func() any { if alTruthy(cmpChk) { return "t" }; return "nil" }(), " bad=", func() any { if alTruthy(badChk) { return "t" }; return "nil" }()) }())
	}())
}

// ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
// renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
// with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
// Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
// comments, and malformed inputs) for reader-parity testing.
func xarRcSnippets() any {
	return []any{
		"(def f (x) (+ x 1) '|;| (+ x 1000))",
		"(def zz () '|nil)|) (def y () 1)",
		"(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
		"(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
		"\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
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

// Check that two parsed ASTs are structurally equal and format identically via `format-program`.
func xarRcSame(a any, b any) any {
	return (alEqual(a, b) && alEqual(formatProgram(a), formatProgram(b)))
}

// Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
// yields the exact adapted AST.
// !caps: !try
func xarRcCheck(txt any) any {
	b := xaTry(
		func() any {
			return parseLisp(txt)
		},
	)
	m := xarParseLisp(txt)
	if alEq(alAt(b, 0), alSym("ok")) {
		if (alHead(m) == nil) {
			return "tool rejects input the compiler accepts"
		} else if alTruthy(xarRcSame(xarVl(alAt(b, 1)), alTail(m))) {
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

// Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
// mismatch or nil.
// !caps: !try
func xarRcCheckAll(items any, i any) any {
	if (items == nil) {
		return nil
	} else {
		e := xarRcCheck(alHead(items))
		if (e == nil) {
			return xarRcCheckAll(alTail(items), alWrap((i + 1)))
		} else {
			return alCat("snippet ", alStr(i), ": ", e)
		}
	}
}

// Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory.
// !caps: !fs-ro
func xarRcCorpusPath() any {
	if (!(sysStat("tests/reader_corpus.aln") == nil)) {
		return "tests/reader_corpus.aln"
	} else if (!(sysStat("../tests/reader_corpus.aln") == nil)) {
		return "../tests/reader_corpus.aln"
	} else {
		return nil
	}
}

// names defined by "def NAME(" lines of a python rendering
func xarRcPyDefNames(py string, i int64, n int64, acc XarStrList) XarStrList {
	p := stringFind(py, "\ndef ", i)
	if (p < 0) {
		return reverse(acc)
	} else {
		q := stringFind(py, "(", alWrap((p + 5)))
		if (q < 0) {
			return reverse(acc)
		} else {
			return xarRcPyDefNames(py, q, n, alCons(alSub(py, alWrap((p + 5)), q), acc))
		}
	}
}

// Return true when all rendered Python `def` names in a list are pairwise distinct.
func xarRcDistinctP(names XarStrList, seen XarStrSet) bool {
	if (names == nil) {
		return true
	} else if alHas(seen, alHead(names)) {
		return nil
	} else {
		return xarRcDistinctP(alTail(names), alPut(seen, alHead(names), true))
	}
}

// Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
// `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
// !caps: (!io !fs !exec !try)
func xarStReaderParity(td any) any {
	e1 := xarRcCheckAll(xarRcSnippets(), 0)
	cp := xarRcCorpusPath()
	src := func() any { if (cp == nil) { return nil }; return readFile(cp) }()
	e2 := func() any { if (src == nil) { return nil }; return xarRcCheck(src) }()
	pres := func() any { if (src == nil) { return alCons(true, nil) }; return xarParseLisp(src) }()
	forms := alTail(pres)
	clashSrc := "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n"
	cres := xarParseLisp(clashSrc)
	if (cp == nil) {
		print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
	} else {
		print(alCat(func() any { if (e2 == nil) { return "[PASS] " }; return "[FAIL] " }(), "reader-corpus ", cp, func() any { if (e2 == nil) { return "" }; return alCat(": ", e2) }()))
	}
	ok1 := (e1 == nil)
	ok2 := (e2 == nil)
	print(alCat(func() any { if alTruthy(ok1) { return "[PASS] " }; return "[FAIL] " }(), "reader-snippets", func() any { if alTruthy(ok1) { return "" }; return alCat(": ", e1) }()))
	cpy, _a, _b, _c, _d := xarRenderProgram(alTail(cres), "py", nil)
	names := xarRcPyDefNames(alCat("\n", cpy), 0, alLen(cpy), nil)
	ok3 := alAnd((alLen(names) == 5), func() any { return xarRcDistinctP(names, map[any]any{}) })
	print(alCat(func() any { if alTruthy(ok3) { return "[PASS] " }; return "[FAIL] " }(), "mangled-names-distinct (|a b| a_b |a-b| |a;b|): ", formatSexp(names)))
	if (src == nil) {
		return alAnd(ok1, func() any { return ok3 })
	} else {
		py, _a1, _b1, _c1, _d1 := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		ts, _a3, _b3, _c3, _d3 := xarRenderProgram(forms, "ts", nil)
		rs, _a4, _b4, _c4, _d4 := xarRenderProgram(forms, "rust", nil)
		cmp := xarCompactSrcRewrite(src, forms)
		cmpAst := xarParseLisp(cmp)
		ok4 := alAnd(alHead(cmpAst), func() any { return xarRcSame(alTail(cmpAst), forms) })
		pyp := xarPathJoin(td, "rc.py")
		jsp := xarPathJoin(td, "rc.js")
		writeFile(pyp, py)
		writeFile(jsp, js)
		pyOk, pyErr := xarValidatePy(pyp)
		jsOk, jsErr := xarValidateJs(jsp)
		all := alAnd(
			ok1,
			func() any {
				return alAnd(
					ok2,
					func() any {
						return alAnd(
							ok3,
							func() any {
								return alAnd(
									ok4,
									func() any {
										return alAnd(
											pyOk,
											func() any {
												return alAnd(
													jsOk,
													func() any {
														return alAnd(
															xarStrContainsP(py, "sym(\";\")"),
															func() any {
																return alAnd(
																	xarStrContainsP(py, "sym(\"a b\")"),
																	func() any {
																		return alAnd(
																			xarStrContainsP(py, "(x + 1000)"),
																			func() any {
																				return alAnd(
																					xarStrContainsP(js, "(x + 1000n)"),
																					func() any {
																						return alAnd(
																							xarStrContainsP(rs, "(x + 1000)"),
																							func() any {
																								return xarStrContainsP(ts, "(x + 1000n)")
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
		xarSafeUnlink(pyp)
		xarSafeUnlink(jsp)
		return xarStReport("reader-render-corpus", all, func() any { if alTruthy(all) { return "corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept" }; return alCat("compact=", func() any { if alTruthy(ok4) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr, "\n", py) }())
	}
}

// Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
// Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
// !caps: !io
func xarStRenderPy(src string) any {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return alCons(nil, alTail(pres))
	} else {
		py, _a, _b, _c, _d := xarRenderProgram(alTail(pres), "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(alTail(pres), "js", nil)
		rs, _a3, _b3, _c3, _d3 := xarRenderProgram(alTail(pres), "rust", nil)
		return alCons(true, []any{py, js, rs})
	}
}

// Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
// compare stdout against expected output.
// !caps: (!io !fs !exec)
func xarStRunPy(td any, label any, py any, tail any, want any) any {
	pyb := xarWhichCached("python3", td)
	if alEqual(pyb, "") {
		xarSkip("python3", label, alCat(td, "/x"))
		return true
	} else {
		r := sysExec([]any{pyb, "-"}, alCat(py, "\n", tail, "\n"))
		return ((alHead(r) == 0) && alEqual(xarTrim(alHead(alTail(r))), want))
	}
}

// Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
// literals, and non-UTF-8 byte escaping across Py/JS/Rust.
// !caps: (!io !fs !exec)
func xarStFix3(td any) any {
	r1 := xarStRenderPy(alCat("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n", "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n"))
	r2 := xarStRenderPy(alCat("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n", "(def q () 'a)\n", "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n"))
	r3 := xarStRenderPy("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n")
	r4 := xarStRenderPy(alCat("(def main () (len \"a", bytesByte(255), "b", bytesByte(128), "\"))\n(def u () \"caf", bytesByte(195), bytesByte(169), "\")\n"))
	ok1 := alAnd(
		alHead(r1),
		func() any {
			return alAnd(
				(!(alTruthy(xarStrContainsP(alHead(alTail(r1)), "a.b")))),
				func() any {
					return alAnd(
						(!(alTruthy(xarStrContainsP(alHead(alTail(r1)), "c.d")))),
						func() any {
							return alAnd(
								(!(alTruthy(xarStrContainsP(nth(2, r1), "a.b")))),
								func() any {
									return alAnd(
										(!(alTruthy(xarStrContainsP(nth(3, r1), "a::b")))),
										func() any {
											return xarStRunPy(td, "slash-binders python execution", alHead(alTail(r1)), "print(main())", "[6, 3, 100]")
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
	ok2 := alAnd(
		alHead(r2),
		func() any {
			return alAnd(
				xarStrContainsP(alHead(alTail(r2)), "sym_2(1)"),
				func() any {
					return alAnd(
						(!(alTruthy(xarStrContainsP(alHead(alTail(r2)), "string_to_symbol")))),
						func() any {
							return alAnd(
								xarStrContainsP(alHead(alTail(r2)), "return sym(\"a\")"),
								func() any {
									return alAnd(
										xarStrContainsP(nth(2, r2), "len_2(2n)"),
										func() any {
											return alAnd(
												xarStrContainsP(nth(3, r2), "len_2(2)"),
												func() any {
													return alAnd(
														(!(alTruthy(xarStrContainsP(alHead(alTail(r2)), "al_len")))),
														func() any {
															return xarStRunPy(td, "shadowed-builtins python execution", alHead(alTail(r2)), "sym = lambda s: s\nprint(main())", "73")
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
	ok3 := alAnd(
		alHead(r3),
		func() any {
			return alAnd(
				xarStrContainsP(alHead(alTail(r3)), "float('inf')"),
				func() any {
					return alAnd(
						xarStrContainsP(nth(2, r3), "Infinity"),
						func() any {
							return alAnd(
								xarStrContainsP(nth(3, r3), "f64::INFINITY"),
								func() any {
									return alAnd(
										xarStrContainsP(nth(3, r3), "f64::NEG_INFINITY"),
										func() any {
											return alAnd(
												(!(alTruthy(xarStrContainsP(alHead(alTail(r3)), "case inf:")))),
												func() any {
													return alAnd(
														(!(alTruthy(xarStrContainsP(nth(3, r3), "inf =>")))),
														func() any {
															return xarStRunPy(td, "inf-literals python execution", alHead(alTail(r3)), "print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])", "[inf, -inf, [inf, 2.5]] [1, -1, 0]")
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
	ok4 := alAnd(
		alHead(r4),
		func() any {
			return alAnd(
				xarStrContainsP(alHead(alTail(r4)), "\\udcff"),
				func() any {
					return alAnd(
						xarStrContainsP(alHead(alTail(r4)), "\\udc80"),
						func() any {
							return alAnd(
								xarStrContainsP(alHead(alTail(r4)), alCat("caf", bytesByte(195), bytesByte(169))),
								func() any {
									return alAnd(
										xarStrContainsP(nth(2, r4), "\\udcff"),
										func() any {
											return alAnd(
												xarStrContainsP(nth(3, r4), "\\u{FFFD}"),
												func() any {
													return xarStRunPy(td, "non-utf8-bytes python execution", alHead(alTail(r4)), "print(main())", "4")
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
	ok := alAnd(
		ok1,
		func() any {
			return alAnd(ok2, func() any { return alAnd(ok3, func() any { return ok4 }) })
		},
	)
	return xarStReport("fix3-slash-shadow-inf-bytes", ok, func() any { if alTruthy(ok) { return "slash binders, builtin shadowing, inf literals, non-UTF-8 bytes" }; return alCat("slash=", func() any { if alTruthy(ok1) { return "t" }; return "nil" }(), " shadow=", func() any { if alTruthy(ok2) { return "t" }; return "nil" }(), " inf=", func() any { if alTruthy(ok3) { return "t" }; return "nil" }(), " bytes=", func() any { if alTruthy(ok4) { return "t" }; return "nil" }()) }())
}

// Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
// The rendered code is executed under python3 / node and compared with what Alien itself returns.
// !caps: (!io !fs !exec)
func xarStSymCase(td any) any {
	src := alCat("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n", "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n", "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n", "(def cs (x) (case x (a 1) (b 2) (else 3)))\n", "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n", "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n", "(def ints () (list (int \"", bytesByte(11), "12\") (int \"", bytesByte(12), "12\") (int \"", bytesByte(0), "12\") ", "(int \"12", bytesByte(0), "5\") (int \" ", bytesByte(11), "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n")
	want := "all,all,all,one,dflt,2,3,1,2,4,3,1,1"
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("symbol-case-keys", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _a, _b, _c, _d := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		ts, _a3, _b3, _c3, _d3 := xarRenderProgram(forms, "ts", nil)
		rs, _a4, _b4, _c4, _d4 := xarRenderProgram(forms, "rust", nil)
		pyb := xarWhichCached("python3", td)
		nodeb := xarWhichCached("node", td)
		pr := func() any {
			if alEqual(pyb, "") {
				xarSkip("python3", "symbol-case-keys python execution", alCat(td, "/x"))
				return []any{0, want, ""}
			} else {
				return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(\",\".join(map(str, main())))\n"))
			}
		}()
		jr := func() any {
			if alEqual(nodeb, "") {
				xarSkip("node", "symbol-case-keys javascript execution", alCat(td, "/x"))
				return []any{0, alCat(want, " 0,0,0,12,0,-7,5,0"), ""}
			} else {
				return sysExec(
					[]any{nodeb, "-"},
					alCat(js, "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n"),
				)
			}
		}()
		ok := alAnd(
			(alHead(pr) == 0),
			func() any {
				return alAnd(
					alEqual(xarTrim(alHead(alTail(pr))), want),
					func() any {
						return alAnd(
							(alHead(jr) == 0),
							func() any {
								return alAnd(
									alEqual(xarTrim(alHead(alTail(jr))), alCat(want, " 0,0,0,12,0,-7,5,0")),
									func() any {
										return alAnd(
											xarStrContainsP(ts, "const sym = (s: string): symbol => Symbol.for(s)"),
											func() any {
												return alAnd(
													xarStrContainsP(ts, "case sym(\"a\"):"),
													func() any {
														return alAnd(
															xarStrContainsP(rs, "== sym(\"a\")"),
															func() any {
																return (!(alTruthy(xarStrContainsP(rs, "const sym"))))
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
		return xarStReport("symbol-case-keys", ok, func() any { if alTruthy(ok) { return "symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)" }; return alCat("py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr))) }())
	}
}

// Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust.
// !caps: (!io !fs !exec)
func xarStDocblocks(td any) any {
	src := alCat(";;; FILE-HEADER-MUST-NOT-ATTACH\n", ";;; Second file header line\n", "\n", ";;; ========\n", ";; --------\n", ";; Core math module.\r\n", "(module doc.math\n", "  (export Box make-box Val ok-p add-safe)\n", "  ;; Tagged value ADT.\n", "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n", "  (struct Box (x i64))\n", "\n", "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n", "  ;;\n", "  ;;   - preserves extra leading space\n", "  (def add-safe ((x i64) (y i64)) -> i64\n", "    (+ x y)))\n", "\n", "(import doc.math :as dm)\n", "\n", ";; Private helper after elided inline import.\n", "(def- helper-double ((n i64)) -> i64\n", "  (dm/add-safe n n))\n", "\n", ";;; ========\n", ";;; SECTION-BANNER-MUST-NOT-ATTACH\n", ";;; ========\n", "(def no-doc-after-divider ((n i64)) -> i64 n)\n", "\n", ";; Pipe-escaped function docblock.\n", "(def |pipe-fn| ((x i64)) -> i64 x)\n", "\n", ";; Macro docblock.\n", "(defmacro id-mac (x) x)\n")
	return xarWithParsed("docblocks", forms, src, func() any {
		pyOut, _d1, _s1, _i1, _l1 := xarRenderProgramSrc(src, forms, "py", nil)
		jsOut, _d2, _s2, _i2, _l2 := xarRenderProgramSrc(src, forms, "js", nil)
		tsOut, _d3, _s3, _i3, _l3 := xarRenderProgramSrc(src, forms, "ts", nil)
		rsOut, _d4, _s4, _i4, _l4 := xarRenderProgramSrc(src, forms, "rust", nil)
		goOut, _dg, _sg, _ig, _lg := xarRenderProgramSrc(src, forms, "go", nil)
		erlOut, _de, _se, _ie, _le := xarRenderProgramSrc(src, forms, "erl", nil)
		pyAnn, _d5, _s5, _i5, _l5 := xarRenderProgramSrc(src, forms, "py", true)
		jsAnn, _d6, _s6, _i6, _l6 := xarRenderProgramSrc(src, forms, "js", true)
		rsAnn, _d7, _s7, _i7, _l7 := xarRenderProgramSrc(src, forms, "rust", true)
		return xarWithPyJsCheck(td, "doc", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, xarWithPyJsCheck(td, "docann", pyAnn, jsAnn, pyaOk, pyaErr, jsaOk, jsaErr, func() any {
			pyChk := alAnd(
				xarHasAll(pyOut, "# Core math module.\n# module doc.math", "# Tagged value ADT.\n", "# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n", "# Private helper after elided inline import.\n# local\ndef helper_double", "# Pipe-escaped function docblock.\n", "# Macro docblock.\n"),
				func() any {
					return alAnd(
						xarHasAll(pyAnn, "# Alien: ", "# Private helper after elided inline import."),
						func() any {
							return ((!(alTruthy(xarStrContainsP(pyOut, "FILE-HEADER-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(pyOut, "SECTION-BANNER-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(pyOut, "TRAILING-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(pyOut, "========")))) &&
								(!(alTruthy(xarStrContainsP(pyOut, "--------")))) &&
								(!(alTruthy(xarStrContainsP(pyOut, "\r")))))
						},
					)
				},
			)
			jsChk := alAnd(
				xarHasAll(jsOut, "/** Core math module. */\n// module doc.math", "/** Tagged value ADT. */\n", "/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n", "/** Private helper after elided inline import. */\n// local\n", "/** Macro docblock. */\n"),
				func() any {
					return alAnd(
						xarHasAll(jsAnn, "// Alien: ", "/** Private helper after elided inline import. */"),
						func() any {
							return ((!(alTruthy(xarStrContainsP(jsOut, "*/ alert(1)")))) &&
								(!(alTruthy(xarStrContainsP(jsOut, "FILE-HEADER-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(jsOut, "SECTION-BANNER-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(jsOut, "TRAILING-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(jsOut, "========")))))
						},
					)
				},
			)
			tsChk := alAnd(
				xarHasAll(tsOut, "/** Core math module. */\nexport namespace doc.math", "  /** Tagged value ADT. */\n", "  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n", "/** Private helper after elided inline import. */\n"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(tsOut, "*/ alert(1)")))) &&
						(!(alTruthy(xarStrContainsP(tsOut, "FILE-HEADER-MUST-NOT-ATTACH")))) &&
						(!(alTruthy(xarStrContainsP(tsOut, "SECTION-BANNER-MUST-NOT-ATTACH")))) &&
						(!(alTruthy(xarStrContainsP(tsOut, "TRAILING-MUST-NOT-ATTACH")))))
				},
			)
			rsChk := alAnd(
				xarHasAll(rsOut, "/// Core math module.\npub mod doc {", "        /// Tagged value ADT.\n", "        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe", "/// Private helper after elided inline import.\n// local\nfn helper_double", "/// Macro docblock.\n"),
				func() any {
					return alAnd(
						xarHasAll(rsAnn, "// Alien: ", "/// Private helper after elided inline import."),
						func() any {
							return ((!(alTruthy(xarStrContainsP(rsOut, "FILE-HEADER-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(rsOut, "SECTION-BANNER-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(rsOut, "TRAILING-MUST-NOT-ATTACH")))) &&
								(!(alTruthy(xarStrContainsP(rsOut, "========")))))
						},
					)
				},
			)
			goChk := alAnd(
				xarHasAll(goOut, "// Core math module.\n// module doc.math", "// Pipe-escaped function docblock.\nfunc pipeFn", "// Private helper after elided inline import.\n// local\nfunc helperDouble"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(goOut, "FILE-HEADER-MUST-NOT-ATTACH")))) &&
						(!(alTruthy(xarStrContainsP(goOut, "SECTION-BANNER-MUST-NOT-ATTACH")))) &&
						(!(alTruthy(xarStrContainsP(goOut, "TRAILING-MUST-NOT-ATTACH")))))
				},
			)
			erlChk := alAnd(
				xarHasAll(erlOut, "%% Core math module.\n% module doc.math", "%% Pipe-escaped function docblock.\n% -spec pipe_fn(", "%% Private helper after elided inline import.\n% local\n"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(erlOut, "FILE-HEADER-MUST-NOT-ATTACH")))) &&
						(!(alTruthy(xarStrContainsP(erlOut, "SECTION-BANNER-MUST-NOT-ATTACH")))) &&
						(!(alTruthy(xarStrContainsP(erlOut, "TRAILING-MUST-NOT-ATTACH")))))
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyaOk,
								func() any {
									return alAnd(
										jsaOk,
										func() any {
											return alAnd(
												pyChk,
												func() any {
													return alAnd(
														jsChk,
														func() any {
															return alAnd(
																tsChk,
																func() any {
																	return alAnd(rsChk, func() any { return alAnd(goChk, func() any { return erlChk }) })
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
			return xarStReport("docblocks", ok, func() any { if alTruthy(ok) { return "docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " pya_ok=", xarOkstr(pyaOk, pyaErr), " jsa_ok=", xarOkstr(jsaOk, jsaErr), " py_chk=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js_chk=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts_chk=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs_chk=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " go_chk=", func() any { if alTruthy(goChk) { return "t" }; return "nil" }(), " erl_chk=", func() any { if alTruthy(erlChk) { return "t" }; return "nil" }(), " py_err=", pyErr, " js_err=", jsErr) }())
		}()))
	}())
}

// Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it.
// !caps: (!io !fs !exec)
func xarStGoCheckOne(td any, stem any, srcGo any) (any, any) {
	gp := xarPathJoin(td, alCat(stem, ".go"))
	writeFile(gp, srcGo)
	ok, err := xarValidateGo(gp)
	xarSafeUnlink(gp)
	return ok, err
}

// Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`.
// !caps: (!io !fs !exec)
func xarStGo(td any) any {
	normOk := (alEqual(xarNormLang("go"), "go") &&
		alEqual(xarNormLang("golang"), "go") &&
		alEqual(xarNormLang("GoLang"), "go"))
	richSrc := alCat(";;; ============================================================================\n", ";;; Section 1: Should NOT attach as docblock\n", ";;; ============================================================================\n", "(def no-banner-doc ((x i64)) -> i64 x)\n\n", ";; Detached comment before blank line.\n\n", "(def detached-doc ((x i64)) -> i64 x)\n\n", ";; Core ADT module.\n", "(module adt.core\n", "  ;; Generic option sum type.\n", "  (data (Option a) (None) (Some (val a)))\n", "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n", "  ;; Boxed value struct.\n", "  (struct (Box a) (val a))\n", "  ;; Unwraps positive option values.\n", "  ;; Falls back when None or non-positive.\n", "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n", "    (decreases fb)\n", "    (match opt\n", "      (None fb)\n", "      ((Some v) :when (> v 0) v)\n", "      ((Some _) fb)))\n", "  ;; Pure macro inside module.\n", "  (defmacro when-ok (c &rest body)\n", "    `(if ,c (progn ,@body) nil)))\n\n", "(import adt.core :as adt)\n\n", ";; Injective mangling + Go keywords + literals + actors.\n", "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n", "  (+ type func range select))\n", "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n", "  (let* ((big 1000000000000000000000000000000)\n", "         (inf 1e999)\n", "         (ninf -1e999)\n", "         (nan (f64/ (f64 0) (f64 0)))\n", "         (raw \"a\\nb\\t\\\"", bytesByte(255), bytesByte(128), "caf", bytesByte(195), bytesByte(169), "\")\n", "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n", "         (res (adt/unwrap-pos opt 0))\n", "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n", "         (rm (recv-match\n", "               ((or 'ping 'pong) 1)\n", "               ((:after 100) 0))))\n", "    (with-arena\n", "      (catch-return\n", "        (if (> res 0)\n", "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n", "          (foo-bar 1 2 3 4))))))\n", "(def punct-arg (|-|) (+ |-| 1))\n")
	pres1 := xarParseLisp(xarStSyntheticSrc())
	pres2 := xarParseLisp(richSrc)
	if ((alHead(pres1) == nil) || (alHead(pres2) == nil)) {
		return xarStReport("go-renderer", nil, "failed to parse go self-test sources")
	} else {
		goSyn, _d1, _s1, _e1, _l1 := xarRenderProgram(alTail(pres1), "go", true)
		goRich, _d2, _s2, _e2, _l2 := xarRenderProgramSrc(richSrc, alTail(pres2), "go", nil)
		goRichAnn, _d3, _s3, _e3, _l3 := xarRenderProgramSrc(richSrc, alTail(pres2), "go", true)
		ok1, err1 := xarStGoCheckOne(td, "go_syn", goSyn)
		ok2, err2 := xarStGoCheckOne(td, "go_rich", goRich)
		ok3, err3 := xarStGoCheckOne(td, "go_rich_ann", goRichAnn)
		synChk := xarHasAll(goSyn, "// [Alien pure view (go)", "package alien", "// Alien: ", "type Pt struct", "func makePt(", "switch ", "alSym(", "alWrap(")
		richChk := alAnd(
			xarHasAll(goRich, "type AdtCore__Option[A any] interface", "type AdtCore__None[A any] struct{}", "type AdtCore__Some[A any] struct", "type AdtCore__Result[Ok any, Err any] interface", "\tVal Ok\n", "\tMsg Err\n", "type AdtCore__Box[A any] struct", "func adt_core__whenOk(c any, body ...any)", "func fooBar(", "func foo_bar(", "type_ int64", "func_ int64", "range_ int64", "select_ int64", "alBigInt(\"1000000000000000000000000000000\")", "alInf(1)", "alInf(-1)", "\\xff\\x80", "alAssert(", "// decreases: ", "// !caps: !actors", "alFuture(", "alRecvTimeout(", "alCatchReturn(", "alQuasiquote(", "_, ok := __xar_m.(AdtCore__None)", "_, ok := __xar_m.(AdtCore__Some)", "if r := recover(); r != nil"),
			func() any {
				return ((!(alTruthy(xarStrContainsP(goRich, "alIsStruct")))) &&
					(!(alTruthy(xarStrContainsP(goRich, "func punctArg(_ ")))) &&
					(!(alTruthy(xarStrContainsP(goRich, "import \"")))))
			},
		)
		docChk := alAnd(
			xarHasAll(goRich, "// Core ADT module.\n// module adt.core\n", "// Generic option sum type.\ntype AdtCore__Option", "// Boxed value struct.\ntype AdtCore__Box", "// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos", "// Pure macro inside module.\n// macro\nfunc adt_core__whenOk", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"),
			func() any {
				return alAnd(
					(!(alTruthy(xarStrContainsP(goRich, "Should NOT attach")))),
					func() any {
						return alAnd(
							(!(alTruthy(xarStrContainsP(goRich, "Detached comment")))),
							func() any {
								return xarHasAll(goRichAnn, "// Alien: ", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar")
							},
						)
					},
				)
			},
		)
		ok := alAnd(
			normOk,
			func() any {
				return alAnd(
					ok1,
					func() any {
						return alAnd(
							ok2,
							func() any {
								return alAnd(
									ok3,
									func() any {
										return alAnd(synChk, func() any { return alAnd(richChk, func() any { return docChk }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xarStReport("go-renderer", ok, func() any { if alTruthy(ok) { return alCat("gofmt=", xarOkstr(ok1, err1), "/", xarOkstr(ok2, err2), "/", xarOkstr(ok3, err3), ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok") }; return alCat("norm=", func() any { if alTruthy(normOk) { return "t" }; return "nil" }(), " ok1=", xarOkstr(ok1, err1), " ok2=", xarOkstr(ok2, err2), " ok3=", xarOkstr(ok3, err3), " syn=", func() any { if alTruthy(synChk) { return "t" }; return "nil" }(), " rich=", func() any { if alTruthy(richChk) { return "t" }; return "nil" }(), " doc=", func() any { if alTruthy(docChk) { return "t" }; return "nil" }(), " e1=", err1, " e2=", err2, " e3=", err3) }())
	}
}

// Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`.
// !caps: (!io !fs !exec)
func xarStErl(td any) any {
	src := alCat(";;; ============================================================================\n", ";;; Section 1: Erlang self-test\n", ";;; ============================================================================\n", "\n", ";; Detached comment followed by blank line must NOT attach.\n", "\n", ";; Option ADT for testing tagged tuples.\n", "(data (Option a) (None) (Some (val a)))\n", ";; Point record.\n", "(defstruct pt x y)\n", ";; Helper with shadowed let* bindings.\n", "(def- helper-inc ((x i64))\n", "  (let* ((x (fx+ x 1))\n", "         (y (fx* x 2))\n", "         (x (fx+ y 3)))\n", "    x))\n", ";; Actor demo with spawn, send, recv-match, and timeout.\n", "(def actor-demo ((opt (Option i64))) !actors\n", "  (let* ((me (self))\n", "         (_p (spawn helper-inc (list 5)))\n", "         (_s (send me (Some 42)))\n", "         (v (match opt\n", "              (None 0)\n", "              ((Some n) :when (> n 0) n)\n", "              ((Some _) 0)))\n", "         (r (recv-match\n", "              ((Some m) :when (> m 0) m)\n", "              ((:after 100) nil))))\n", "    (if (and r (> v 0))\n", "      (+ r v 1000000000000000000000000000000)\n", "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n", "(def foo-bar (x) x)\n", "(def foo_bar (x) (+ x 1))\n", "(def case (after) (if after 1 2))\n", "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n", "(def under-arg (__) (+ __ 1))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("erlang-renderer", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		out, df, st, ef, _lines := xarRenderProgramSrc(src, forms, "erl", nil)
		outAnn, _df2, _st2, _ef2, _l2 := xarRenderProgramSrc(src, forms, "erl", true)
		outNodoc, _df3, _st3, _ef3, _l3 := xarRenderProgram(forms, "erl", nil)
		ep := xarPathJoin(td, "alien_mod.erl")
		writeFile(ep, out)
		erlcOk, erlcErr := xarValidateErl(ep, td)
		xarSafeUnlink(ep)
		xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
		okHdr := xarHasAll(out, "% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]", "-module(alien_mod).", "-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1]).")
		okNoPriv := (!(alTruthy(xarStrContainsP(out, "helper_inc/1"))))
		okStructs := xarHasAll(out, "-record(pt, {x, y}).", "%% -type option(A) :: {none} | {some, A}.", "make_pt(X, Y) -> #pt{x = X, y = Y}.")
		okShadow := xarHasAll(out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))")
		okActors := xarHasAll(out, "self()", "spawn(fun() -> helper_inc(5) end)", "(Me ! {some, 42})", "receive", "{some, M} when (M > 0) -> M", "after 100 ->")
		okExprs := alAnd(
			xarHasAll(out, "case ", "true -> ", "false -> ", "1000000000000000000000000000000", "al_vec([1, 2])", "#{k => 1}", "al_wrap(", "al_truthy(", "case_(After) ->", "when ((X =/= nil) andalso (X =/= false)) -> 1", "when (((X_1 =/= nil) andalso (X_1 =/= false)) andalso (X_1 > 0)) -> 2", "under_arg(_V) ->"),
			func() any {
				return ((!(alTruthy(xarStrContainsP(out, "when al_truthy(")))) &&
					(!(alTruthy(xarStrContainsP(out, "when (al_truthy(")))) &&
					(!(alTruthy(xarStrContainsP(out, "under_arg(_)")))))
			},
		)
		okNoUnusedHelpers := (!(alTruthy(xarStrContainsP(out, "al_div("))))
		okDocs := alAnd(
			xarHasAll(out, "%% Option ADT for testing tagged tuples.\n%% -type option(A)", "%% Point record.\n-record(pt, {x, y}).", "%% Helper with shadowed let* bindings.\n% local\n", "%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors"),
			func() any {
				return alAnd(
					(!(alTruthy(xarStrContainsP(out, "Detached comment")))),
					func() any {
						return alAnd(
							(!(alTruthy(xarStrContainsP(out, "Section 1: Erlang self-test")))),
							func() any {
								return alAnd(
									xarHasAll(outAnn, "% Alien: (def actor-demo", "%% Actor demo with spawn"),
									func() any {
										return alAnd(
											(!(alTruthy(xarStrContainsP(outNodoc, "%% Actor demo with spawn")))),
											func() any {
												return xarStrContainsP(outNodoc, "-module(alien_mod).")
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
		okCounts := ((df == 7) && (st == 2) && (ef == 1))
		ok := alAnd(
			erlcOk,
			func() any {
				return alAnd(
					okHdr,
					func() any {
						return alAnd(
							okNoPriv,
							func() any {
								return alAnd(
									okStructs,
									func() any {
										return alAnd(
											okShadow,
											func() any {
												return alAnd(
													okActors,
													func() any {
														return alAnd(
															okExprs,
															func() any {
																return alAnd(okNoUnusedHelpers, func() any { return alAnd(okDocs, func() any { return okCounts }) })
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
		return xarStReport("erlang-renderer", ok, func() any { if alTruthy(ok) { return alCat("erlc=", xarOkstr(erlcOk, erlcErr), " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok") }; return alCat("erlc=", xarOkstr(erlcOk, erlcErr), " err=", xarTrim(erlcErr), " hdr=", alStr(okHdr), " nopriv=", alStr(okNoPriv), " structs=", alStr(okStructs), " shadow=", alStr(okShadow), " actors=", alStr(okActors), " exprs=", alStr(okExprs), " unused=", alStr(okNoUnusedHelpers), " docs=", alStr(okDocs), " counts=", alStr(okCounts)) }())
	}
}

// Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed.
func xarStCompactShadowKeptP(src string) bool {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return nil
	} else {
		forms := alTail(pres)
		cmp, _a, _b, _c, _d := xarRenderCompact(forms, "", nil)
		cs, _e, _f, _g, _h := xarRenderCompactSrc(src, forms, nil)
		return alAnd(
			xarStrContainsP(cmp, "(map-get-or m"),
			func() any {
				return xarStrContainsP(cs, "(map-get-or m")
			},
		)
	}
}

// Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
// container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
// and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
// !caps: (!io !fs !exec)
func xarStContainersAndHelpers(td any) any {
	src := alCat("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n", "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n", "  (let* (((u (!vec i64)) v)\n", "         (a (map-get-or m \"a\" 99))\n", "         (b (get-or m \"nilk\" 99))\n", "         (c (map-get-or m \"missing\" 7))\n", "         (d (vec-get-or u -1 -1))\n", "         (e (vec-get-or u 9 -5))\n", "         (f (pvec-get-or p 0 -2))\n", "         (g (pvec-get-or p -9 -3))\n", "         (h (list-head-or xs 11))\n", "         (k (list-head-or nil 13)))\n", "    (list a b c d e f g h k)))\n", "(def parse-demo ((s str)) (try-parse-lisp s))\n", "(def run-demo ()\n", "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("containers-and-helpers", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _a1, _b1, _c1, _d1 := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		ts, _a3, _b3, _c3, _d3 := xarRenderProgram(forms, "ts", nil)
		rs, _a4, _b4, _c4, _d4 := xarRenderProgram(forms, "rust", nil)
		goOut, _a5, _b5, _c5, _d5 := xarRenderProgram(forms, "go", nil)
		erlOut, _a6, _b6, _c6, _d6 := xarRenderProgram(forms, "erl", nil)
		cmp, _a7, _b7, _c7, _d7 := xarRenderCompact(forms, "", nil)
		gp := xarPathJoin(td, "ct_helpers.go")
		ep := xarPathJoin(td, "alien_mod.erl")
		writeFile(gp, goOut)
		writeFile(ep, erlOut)
		goFmtOk, goFmtErr := xarValidateGo(gp)
		erlcOk, erlcErr := xarValidateErl(ep, td)
		xarSafeUnlink(gp)
		xarSafeUnlink(ep)
		xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
		pyb := xarWhichCached("python3", td)
		nodeb := xarWhichCached("node", td)
		pyWant := "1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok"
		jsWant := "1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok"
		pyDrv := alCat(py, "\ndef _chk(fn):\n", "    try:\n", "        fn()\n", "        return 'bad'\n", "    except TypeError:\n", "        return 'ok'\n", "print(\",\".join(map(str, run_demo()))", " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))", " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))", " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))", " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))", " + '|' + _chk(lambda: al_list_head_or('abc', -1))", " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n")
		jsDrv := alCat(js, "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n", "console.log(runDemo().map(String).join(',')", " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))", " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))", " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))", " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))", " + '|' + _chk(() => al_list_head_or('abc', -1n))", " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n")
		pr := func() any {
			if alEqual(pyb, "") {
				xarSkip("python3", "containers-and-helpers python", alCat(td, "/x"))
				return []any{0, pyWant, ""}
			} else {
				return sysExec([]any{pyb, "-"}, pyDrv)
			}
		}()
		jr := func() any {
			if alEqual(nodeb, "") {
				xarSkip("node", "containers-and-helpers node", alCat(td, "/x"))
				return []any{0, jsWant, ""}
			} else {
				return sysExec([]any{nodeb, "-"}, jsDrv)
			}
		}()
		pyOk := alAnd(
			(alHead(pr) == 0),
			func() any {
				return alAnd(
					alEqual(xarTrim(alHead(alTail(pr))), pyWant),
					func() any {
						return xarHasAll(py, "pv: list[int]", "uv: list[str]", "um: dict[str, int]", "pr: tuple[str, int]", "u: list[int] = v  # !unique", "try_parse_lisp(s)")
					},
				)
			},
		)
		jsOk := alAnd(
			(alHead(jr) == 0),
			func() any {
				return alAnd(
					alEqual(xarTrim(alHead(alTail(jr))), jsWant),
					func() any {
						return xarStrContainsP(js, "tryParseLisp(s)")
					},
				)
			},
		)
		tsOk := xarHasAll(ts, "pv: readonly bigint[]", "uv: readonly string[]", "um: ReadonlyMap<string, bigint>", "pr: [string, bigint]", "nested: readonly (readonly bigint[])[]", "const u: readonly bigint[] = v; // !unique", "al_map_get_or", "al_vec_get_or", "al_list_head_or")
		rsOk := xarHasAll(rs, "pv: Vec<i64>", "uv: Vec<String>", "um: HashMap<String, i64>", "pr: (String, i64)", "let u: Vec<i64> = v; // !unique", "try_parse_lisp(s)")
		goOk := alAnd(
			goFmtOk,
			func() any {
				return xarHasAll(goOut, "Pv []int64", "Uv []string", "Um map[string]int64", "Nested [][]int64", "alMapGetOr(", "alVecGetOr(", "alListHeadOr(", "tryParseLisp(s)")
			},
		)
		erlOk := alAnd(
			erlcOk,
			func() any {
				return xarHasAll(erlOut, "list(integer())", "#{string() => integer()}", "al_map_get_or(", "al_vec_get_or(", "al_list_head_or(", "al_try_parse_lisp(S)")
			},
		)
		cmpRe := xarParseLisp(cmp)
		shOk := alAnd(
			xarStCompactShadowKeptP("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n"),
			func() any {
				return alAnd(
					xarStCompactShadowKeptP("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n"),
					func() any {
						return alAnd(
							xarStCompactShadowKeptP("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n"),
							func() any {
								return xarStCompactShadowKeptP("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n")
							},
						)
					},
				)
			},
		)
		cmpOk := alAnd(
			(!(alHead(cmpRe) == nil)),
			func() any {
				return alAnd(
					xarHasAll(cmp, "(pvec i64)", "(!vec i64)", "(!map str i64)", "(get-or m", "(vec-get-or u", "(pvec-get-or p", "(list-head-or xs", "(try-parse-lisp s)"),
					func() any {
						return shOk
					},
				)
			},
		)
		ok := alAnd(
			pyOk,
			func() any {
				return alAnd(
					jsOk,
					func() any {
						return alAnd(
							tsOk,
							func() any {
								return alAnd(
									rsOk,
									func() any {
										return alAnd(goOk, func() any { return alAnd(erlOk, func() any { return cmpOk }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xarStReport("containers-and-helpers", ok, func() any { if alTruthy(ok) { return "pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok" }; return alCat("py=", alStr(pyOk), ":", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", alStr(jsOk), ":", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " ts=", alStr(tsOk), " rs=", alStr(rsOk), " go=", alStr(goOk), ":", goFmtErr, " erl=", alStr(erlOk), ":", erlcErr, " cmp=", alStr(cmpOk), " sh=", alStr(shOk)) }())
	}
}

// R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback.
// !caps: (!io !fs !exec)
func xarStR410Match(td any) any {
	src := alCat("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n", "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n", "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n", "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n", "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n", "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("r4-10-match-or-cons-rust", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _a, _b, _c, _d := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		ts, _a3, _b3, _c3, _d3 := xarRenderProgram(forms, "ts", nil)
		rs, _a4, _b4, _c4, _d4 := xarRenderProgram(forms, "rust", nil)
		return xarWithPyJsCheck(td, "r410", py, js, pyOk, pyErr, jsOk, jsErr, func() any {
			pyb := xarWhichCached("python3", td)
			nodeb := xarWhichCached("node", td)
			pyWant := "7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope"
			pr := func() any {
				if alEqual(pyb, "") {
					xarSkip("python3", "r4-10 python execution", alCat(td, "/x"))
					return []any{0, pyWant, ""}
				} else {
					return sysExec(
						[]any{pyb, "-"},
						alCat(py, "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), ", "fexpr(A(10, 3)), fexpr(B(3, 10)), ", "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n"),
					)
				}
			}()
			jsWant := "7,7,7,0,8,8"
			jr := func() any {
				if alEqual(nodeb, "") {
					xarSkip("node", "r4-10 node execution", alCat(td, "/x"))
					return []any{0, jsWant, ""}
				} else {
					return sysExec(
						[]any{nodeb, "-"},
						alCat(js, "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), ", "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n"),
					)
				}
			}()
			pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
			jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
			rsOk := alAnd(
				xarHasAll(rs, "E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()"),
				func() any {
					return ((!(alTruthy(xarStrContainsP(rs, "y_2")))) &&
						(!(alTruthy(xarStrContainsP(rs, "x_2")))) &&
						(!(alTruthy(xarStrContainsP(rs, "===")))) &&
						(!(alTruthy(xarStrContainsP(rs, "null")))))
				},
			)
			tsOk := xarHasAll(ts, "const x = __xar_m.x;", "const y = __xar_m.y;")
			pyTxt := alAnd(
				xarHasAll(py, "case A(x, y) | B(y, x):", "case [a, b, *rest]:"),
				func() any {
					return (!(alTruthy(xarStrContainsP(py, "*["))))
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyRun,
								func() any {
									return alAnd(
										jsRun,
										func() any {
											return alAnd(rsOk, func() any { return alAnd(tsOk, func() any { return pyTxt }) })
										},
									)
								},
							)
						},
					)
				},
			)
			return xarStReport("r4-10-match-or-cons-rust", ok, func() any { if alTruthy(ok) { return "or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_run=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js_run=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " rs=", func() any { if alTruthy(rsOk) { return "t" }; return "nil" }(), " ts=", func() any { if alTruthy(tsOk) { return "t" }; return "nil" }(), " py_txt=", func() any { if alTruthy(pyTxt) { return "t" }; return "nil" }()) }())
		}())
	}
}

// Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output.
// !caps: !try
func xarStRenderRaisesP(forms any, lang any) any {
	r := xaTry(
		func() any {
			out, _d, _s, _e, _l := xarRenderProgram(forms, lang, nil)
			return out
		},
	)
	return (!(alEq(alAt(r, 0), alSym("ok"))))
}

// Tests whether rendering fails closed for every language in a list.
// !caps: !try
func xarStRenderRaisesAllP(forms any, langs any) any {
	if (langs == nil) {
		return true
	} else if alTruthy(xarStRenderRaisesP(forms, alHead(langs))) {
		return xarStRenderRaisesAllP(forms, alTail(langs))
	} else {
		return nil
	}
}

// Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
// compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
// !caps: (!io !fs !exec !try)
func xarStElseOrPatterns(td any) any {
	src := alCat("(data Wrapper (WrapElse (item any)))\n", "(data Pair2 (P2 (a any) (b any)))\n", "(def f ()\n", "  (let ((else 1))\n", "    (list (match (WrapElse 99) ((WrapElse else) else))\n", "          (match (P2 3 4) ((P2 _ else) else))\n", "          (match 7 (else else))\n", "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n", "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n", "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n")
	nogoSrc := alCat("(data Wrapper (WrapElse (item any)))\n", "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n")
	asymSrc := "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n"
	pres := xarParseLisp(src)
	gres := xarParseLisp(nogoSrc)
	ares := xarParseLisp(asymSrc)
	if ((alHead(pres) == nil) || (alHead(gres) == nil) || (alHead(ares) == nil)) {
		return xarStReport("else-or-pattern-semantics", nil, "self-test source parse error")
	} else {
		forms := alTail(pres)
		gforms := alTail(gres)
		aforms := alTail(ares)
		py, _a, _b, _c, _d := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		rs, _a3, _b3, _c3, _d3 := xarRenderProgram(gforms, "rust", nil)
		er, _a4, _b4, _c4, _d4 := xarRenderProgram(gforms, "erl", nil)
		go_, _a5, _b5, _c5, _d5 := xarRenderProgram(gforms, "go", nil)
		return xarWithPyJsCheck(td, "elsepat", py, js, pyOk, pyErr, jsOk, jsErr, func() any {
			pyb := xarWhichCached("python3", td)
			nodeb := xarWhichCached("node", td)
			pyWant := "[99, 4, 1, 5, 8] 0 3 0"
			pr := func() any {
				if alEqual(pyb, "") {
					xarSkip("python3", "else-pattern python execution", alCat(td, "/x"))
					return []any{0, pyWant, ""}
				} else {
					return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n"))
				}
			}()
			jsWant := "99,4,1,5,8 0 3 0"
			jr := func() any {
				if alEqual(nodeb, "") {
					xarSkip("node", "else-pattern node execution", alCat(td, "/x"))
					return []any{0, jsWant, ""}
				} else {
					return sysExec(
						[]any{nodeb, "-"},
						alCat(js, "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n"),
					)
				}
			}()
			pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
			jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
			rsOk := (!(alTruthy(xarStrContainsP(rs, "WrapElse(_)"))))
			erOk := (!(alTruthy(xarStrContainsP(er, "{wrapelse, _} -> Else"))))
			goOk := xarHasAll(go_, "if __xar_v, ok := __xar_m.(", "else__2 := __xar_v.Item", "return else__2")
			rejAsym := xarStRenderRaisesAllP(aforms, []any{"py", "js", "ts", "rust", "go", "erl"})
			rejGuard := xarStRenderRaisesAllP(forms, []any{"rust", "erl", "go"})
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								pyRun,
								func() any {
									return alAnd(
										jsRun,
										func() any {
											return alAnd(
												rsOk,
												func() any {
													return alAnd(
														erOk,
														func() any {
															return alAnd(goOk, func() any { return alAnd(rejAsym, func() any { return rejGuard }) })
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
			return xarStReport("else-or-pattern-semantics", ok, func() any { if alTruthy(ok) { return "nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded/go binding ors fail closed" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py_run=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js_run=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " rs=", func() any { if alTruthy(rsOk) { return "t" }; return "nil" }(), " erl=", func() any { if alTruthy(erOk) { return "t" }; return "nil" }(), " go=", func() any { if alTruthy(goOk) { return "t" }; return "nil" }(), " rej_asym=", func() any { if alTruthy(rejAsym) { return "t" }; return "nil" }(), " rej_guard=", func() any { if alTruthy(rejGuard) { return "t" }; return "nil" }()) }())
		}())
	}
}

// R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63.
// !caps: (!io !fs !exec)
func xarStR411Sem(td any) any {
	src := alCat("(def f ()\n", "  (list (eq t 1) (equal 1 1.0)\n", "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n", "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n", "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n", "        (+ (+) 1) (* (*) 5)\n", "        (not t) (not nil)\n", "        (int \"12abc\") (int \"abc\") (int -3.7)\n", "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n", "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n", "        (case (= 1 1) (1 10) (else 20))\n", "        (case 1.0 (1 10) (else 30))))\n", "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("r4-11-sem-parity", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _a, _b, _c, _d := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		ts, _a3, _b3, _c3, _d3 := xarRenderProgram(forms, "ts", nil)
		return xarWithPyJsCheck(td, "r411", py, js, pyOk, pyErr, jsOk, jsErr, func() any {
			pyb := xarWhichCached("python3", td)
			nodeb := xarWhichCached("node", td)
			pyWant := "[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]"
			pr := func() any {
				if alEqual(pyb, "") {
					xarSkip("python3", "r4-11 python execution", alCat(td, "/x"))
					return []any{0, pyWant, ""}
				} else {
					return sysExec(
						[]any{pyb, "-"},
						alCat(py, "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n"),
					)
				}
			}()
			jsWant := "null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9"
			jr := func() any {
				if alEqual(nodeb, "") {
					xarSkip("node", "r4-11 node execution", alCat(td, "/x"))
					return []any{0, jsWant, ""}
				} else {
					return sysExec(
						[]any{nodeb, "-"},
						alCat(js, "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n"),
					)
				}
			}()
			pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
			jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
			tsOk := xarHasAll(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n")
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(pyRun, func() any { return alAnd(jsRun, func() any { return tsOk }) })
						},
					)
				},
			)
			return xarStReport("r4-11-sem-parity", ok, func() any { if alTruthy(ok) { return "py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " ts=", func() any { if alTruthy(tsOk) { return "t" }; return "nil" }()) }())
		}())
	}
}

// Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
// dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
// !caps: (!io !fs !exec)
func xarStRevParity(td any) any {
	src := alCat("(data E (A (x any) (y any)) (B (y any) (x any)))\n", "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n", "(def mcons (xs)\n", "  (match xs\n", "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n", "    ((cons a (cons b rest)) (list a b rest))\n", "    (nil 'empty)\n", "    (_ 'other)))\n", "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n", "(def mguard-shadow (e)\n", "  (+ 10 (match e\n", "          ((or (A not _) (B _ not)) :when (not 1) 5)\n", "          (_ 0))))\n", "(def sem-extra ()\n", "  (list\n", "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n", "    (equal (map 1 10) (map t 10))\n", "    (equal (map 1 10) (map 1.0 10))\n", "    (equal (map 1 10) (map 1 10))\n", "    (mguard-shadow (A (lambda (z) 0) 99))\n", "    (mguard-shadow (B 99 (lambda (z) 0)))\n", "    (mguard-shadow (A (lambda (z) nil) 99))\n", "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n", "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n", "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("rev-h5-m1-m3-m4-l1-l2", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _a, _b, _c, _d := xarRenderProgram(forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgram(forms, "js", nil)
		return xarWithPyJsCheck(td, "revp", py, js, pyOk, pyErr, jsOk, jsErr, func() any {
			pyb := xarWhichCached("python3", td)
			nodeb := xarWhichCached("node", td)
			pyWant := "[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]"
			pr := func() any {
				if alEqual(pyb, "") {
					xarSkip("python3", "rev-parity python execution", alCat(td, "/x"))
					return []any{0, pyWant, ""}
				} else {
					return sysExec(
						[]any{pyb, "-"},
						alCat(py, "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n"),
					)
				}
			}()
			jsWant := "Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null"
			jr := func() any {
				if alEqual(nodeb, "") {
					xarSkip("node", "rev-parity node execution", alCat(td, "/x"))
					return []any{0, jsWant, ""}
				} else {
					return sysExec([]any{nodeb, "-"}, alCat(js, "\nconsole.log(semExtra().map(String).join(\",\"));\n"))
				}
			}()
			pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
			jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
			pyTxt := alAnd(
				(!(alTruthy(xarStrContainsP(py, "case 1:")))),
				func() any {
					return xarHasAll(py, "al_num_eq(", "rest = rest or None")
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(pyRun, func() any { return alAnd(jsRun, func() any { return pyTxt }) })
						},
					)
				},
			)
			return xarStReport("rev-h5-m1-m3-m4-l1-l2", ok, func() any { if alTruthy(ok) { return "H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok" }; return alCat("py_ok=", xarOkstr(pyOk, pyErr), " js_ok=", xarOkstr(jsOk, jsErr), " py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " txt=", func() any { if alTruthy(pyTxt) { return "t" }; return "nil" }()) }())
		}())
	}
}

// Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|.
// !caps: !io
func xarStSol5Compact() any {
	src := alCat("(def q () `(defun foo () (string-append \"a\" \"b\")))\n", "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n", "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n", "(def s (|cat|) (string-append \"a\" \"b\"))\n", "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n", "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n", "(def ok-act () (string-append \"a\" \"b\"))\n")
	return xarWithParsed("sol-5-compact-qq-bar", forms, src, func() any {
		outSrc, _d, _s, _i, _l := xarRenderCompactSrc(src, forms, map[any]any{})
		outAst, _d2, _s2, _i2, _l2 := xarRenderCompact(forms, "", map[any]any{})
		srcOk := alAnd(
			xarHasAll(outSrc, "`(defun foo () (string-append \"a\" \"b\"))", ",(cat x \"b\")", "`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))", "(quasiquote (defun bar () (string-append \"x\" \"y\")))", "(def s (|cat|) (string-append \"a\" \"b\"))", "(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act () (cat \"a\" \"b\"))"),
			func() any {
				return (!(alTruthy(xarStrContainsP(outSrc, "`(def foo"))))
			},
		)
		astOk := alAnd(
			xarHasAll(outAst, "(quasiquote (defun foo nil (string-append \"a\" \"b\")))", "(unquote (cat x \"b\"))", "(unquote (string-append \"c\" \"d\"))", "(unquote (cat x \"e\"))", "(def s (cat) (string-append \"a\" \"b\"))", "(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act ()\n  (cat \"a\" \"b\"))"),
			func() any {
				return (!(alTruthy(xarStrContainsP(outAst, "(quasiquote (def foo"))))
			},
		)
		ok := alAnd(srcOk, func() any { return astOk })
		return xarStReport("sol-5-compact-qq-bar", ok, func() any { if alTruthy(ok) { return "compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders" }; return alCat("src_ok=", func() any { if alTruthy(srcOk) { return "t" }; return "nil" }(), " ast_ok=", func() any { if alTruthy(astOk) { return "t" }; return "nil" }(), "\nSRC:\n", outSrc, "\nAST:\n", outAst) }())
	}())
}

// Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
// colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
// !caps: (!io !fs !exec)
func xarStWave2EdgeChecks(td any) (any, any) {
	src := alCat("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n", "(type (ColAlias a-b a_b) (pair a-b a_b))\n", "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n", "(def (take-uniq a) ((x !a)) -> !a x)\n", "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n", "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n", "(module Outer (module Inner (type DeepAlias i64)))\n", "(type (UnderTp _) i64)\n", "(type (UnderUse _) _)\n", "(type (ExtraList a b) (list a b))\n", "(type (ExtraPair a b c) (pair a b c))\n", "(type (ExtraStruct a b) (struct a b))\n", "(type (BadHead a) ((i64 a) i64))\n", "(type (ImpFn a b) (fn (a . b) i64))\n", "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n", "(import ValOnly)\n", "(type foo i64)\n", "(type bar foo)\n", "(type node i64)\n", "(type (list a) a)\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return nil, alTail(pres)
	} else {
		forms := alTail(pres)
		py, _a1, _b1, _c1, _d1 := xarRenderProgramSrc(src, forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgramSrc(src, forms, "js", nil)
		ts, _a3, _b3, _c3, _d3 := xarRenderProgramSrc(src, forms, "ts", nil)
		rs, _a4, _b4, _c4, _d4 := xarRenderProgramSrc(src, forms, "rust", nil)
		goOut, _a5, _b5, _c5, _d5 := xarRenderGoProgramSrc(src, forms, nil)
		erlOut, _a6, _b6, _c6, _d6 := xarRenderProgramSrc(src, forms, "erl", nil)
		cmpAst, _a7, _b7, _c7, _d7 := xarRenderCompact(forms, "", map[any]any{})
		pyp := xarPathJoin(td, "w2_edge.py")
		jsp := xarPathJoin(td, "w2_edge.js")
		gp := xarPathJoin(td, "w2_edge.go")
		ep := xarPathJoin(td, "alien_mod.erl")
		writeFile(pyp, py)
		writeFile(jsp, js)
		writeFile(gp, goOut)
		writeFile(ep, erlOut)
		jsOk, jsErr := xarValidateJs(jsp)
		goOk, goErr := xarValidateGo(gp)
		erlcOk, erlcErr := xarValidateErl(ep, td)
		pyb := xarWhichCached("python3", td)
		pycRes := func() any {
			if alEqual(pyb, "") {
				xarSkip("python3", "wave2-edge python compile", alCat(td, "/x"))
				return []any{0, "", ""}
			} else {
				return sysExec(
					[]any{pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", pyp},
					"",
				)
			}
		}()
		pyOk := (alHead(pycRes) == 0)
		pyErr := nth(2, pycRes)
		xarSafeUnlink(pyp)
		xarSafeUnlink(jsp)
		xarSafeUnlink(gp)
		xarSafeUnlink(ep)
		xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
		h2Ok := alAnd(
			xarHasAll(py, "AB = TypeVar(\"AB\")", "AB2 = TypeVar(\"AB2\")", "class ColBox(Generic[AB, AB2]):", "type ColAlias[AB, AB2] = tuple[AB, AB2]", "def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:"),
			func() any {
				return alAnd(
					xarHasAll(ts, "export type ColAlias<AB, AB2> = [AB, AB2];", "export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]"),
					func() any {
						return alAnd(
							xarHasAll(rs, "pub type ColAlias<AB, AB2> = (AB, AB2);", "pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)"),
							func() any {
								return xarHasAll(goOut, "type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }", "func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }")
							},
						)
					},
				)
			},
		)
		m4Ok := alAnd(
			xarStrContainsP(py, "def take_uniq[A](x: A) -> A:"),
			func() any {
				return alAnd(
					xarStrContainsP(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}"),
					func() any {
						return alAnd(
							xarStrContainsP(ts, "export function takeUniq<A>(x: A): A"),
							func() any {
								return alAnd(
									xarStrContainsP(rs, "pub fn take_uniq<A>(x: A) -> A"),
									func() any {
										return alAnd(
											xarStrContainsP(goOut, "func takeUniq[A any](x A) A"),
											func() any {
												return xarStrContainsP(erlOut, "-spec take_uniq(A) -> A.")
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
		m6Ok := alAnd(
			xarStrContainsP(cmpAst, "(fn ()"),
			func() any {
				return (!(alTruthy(xarStrContainsP(cmpAst, "(fn nil"))))
			},
		)
		m8Ok := xarStrContainsP(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64")
		erlOk := alAnd(
			erlcOk,
			func() any {
				return alAnd(
					(!(alTruthy(xarStrContainsP(erlcErr, "local redefinition of built-in type")))),
					func() any {
						return alAnd(
							xarHasAll(erlOut, "inner__deepalias/0", "-type inner__deepalias() :: integer().", "-type undertp(_V) :: integer().", "-type underuse(_V) :: _V.", "-type extralist(A, _B) :: list(A).", "-type extrapair(A, B, _C) :: {A, B}.", "-type extrastruct(_A, _B) :: any().", "-type badhead(_A) :: any().", "-type impfn(_A, _B) :: fun(() -> integer()).", "-type foo() :: integer().", "-type bar() :: foo().", "%% -type node() :: integer().", "%% -type list(A) :: A."),
							func() any {
								return ((!(alTruthy(xarStrContainsP(erlOut, "valonly__foo()")))) &&
									(!(alTruthy(xarStrContainsP(erlOut, "node/0")))) &&
									(!(alTruthy(xarStrContainsP(erlOut, "list/1")))))
							},
						)
					},
				)
			},
		)
		ok := alAnd(
			pyOk,
			func() any {
				return alAnd(
					jsOk,
					func() any {
						return alAnd(
							goOk,
							func() any {
								return alAnd(
									erlOk,
									func() any {
										return alAnd(
											h2Ok,
											func() any {
												return alAnd(m4Ok, func() any { return alAnd(m6Ok, func() any { return m8Ok }) })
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
		return ok, func() any { if alTruthy(ok) { return "" }; return alCat("edge[py=", xarOkstr(pyOk, pyErr), " js=", xarOkstr(jsOk, jsErr), " go=", xarOkstr(goOk, goErr), " erlc=", xarOkstr(erlcOk, erlcErr), " h2=", func() any { if alTruthy(h2Ok) { return "t" }; return "nil" }(), " m4=", func() any { if alTruthy(m4Ok) { return "t" }; return "nil" }(), " m6=", func() any { if alTruthy(m6Ok) { return "t" }; return "nil" }(), " m8=", func() any { if alTruthy(m8Ok) { return "t" }; return "nil" }(), " erl=", func() any { if alTruthy(erlOk) { return "t" }; return "nil" }(), "]") }()
	}
}

// Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
// and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
// !caps: (!io !fs !exec)
func xarStWave2Typing(td any) any {
	src := alCat(";; Integer score alias.\n", "(type Score i64)\n", ";; String-to-i64 environment map.\n", "(type Env (map str i64))\n", "(type (Table v) (map str v))\n", "(type Thunk (fn () i64))\n", "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n", "(type (Phantom v) i64)\n", ";; Swap the two elements of a pair.\n", "(def (swap a b) ((p (pair a b))) -> (pair b a)\n", "  (cons (cdr p) (car p)))\n", "(def- (id t) ((x t)) -> t\n", "  (let (((y t) x)) y))\n", "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n", "  (f x))\n", "(defun-local (const-fn a b) ((x a) (y b)) -> a\n", "  x)\n", "(def run-thunk ((f (fn () i64))) -> Score\n", "  (f))\n", "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n", "  (f n s))\n", "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n", "  (list (f (car xs))))\n", "(def lookup-score ((e Env) (k str)) -> Score\n", "  (map-get-or e k 0))\n", "(def pvec-erl-ops ((p (pvec i64))) -> i64\n", "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n", "(module PolyMod\n", "  (export mswap mid BoxTable)\n", "  (type (BoxTable v) (map str v))\n", "  ;; Module-scoped generic swap.\n", "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n", "    (cons (cdr p) (car p)))\n", "  (def (mid a) ((x a)) -> a x))\n", "(def use-mod ()\n", "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n", "        (const-fn 7 \"ok\")\n", "        (run-thunk (lambda () 99))\n", "        (id 5)\n", "        (PolyMod/mid 20)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("wave2-typing-all-langs", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _a1, _b1, _c1, _d1 := xarRenderProgramSrc(src, forms, "py", nil)
		js, _a2, _b2, _c2, _d2 := xarRenderProgramSrc(src, forms, "js", nil)
		ts, _a3, _b3, _c3, _d3 := xarRenderProgramSrc(src, forms, "ts", nil)
		rs, _a4, _b4, _c4, _d4 := xarRenderProgramSrc(src, forms, "rust", nil)
		goOut, _a5, _b5, _c5, _d5 := xarRenderGoProgramSrc(src, forms, nil)
		erlOut, _a6, _b6, _c6, _d6 := xarRenderProgramSrc(src, forms, "erl", nil)
		cmpSrc, _a7, _b7, _c7, _d7 := xarRenderCompactSrc(src, forms, map[any]any{})
		cmpAst, _a8, _b8, _c8, _d8 := xarRenderCompact(forms, "", map[any]any{})
		return xarWithPyJsCheck(td, "w2ty", py, js, pySynOk, pySynErr, jsSynOk, jsSynErr, func() any {
			gp := xarPathJoin(td, "w2_typing.go")
			ep := xarPathJoin(td, "alien_mod.erl")
			writeFile(gp, goOut)
			writeFile(ep, erlOut)
			goFmtOk, goFmtErr := xarValidateGo(gp)
			erlcOk, erlcErr := xarValidateErl(ep, td)
			xarSafeUnlink(gp)
			xarSafeUnlink(ep)
			xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
			pyb := xarWhichCached("python3", td)
			nodeb := xarWhichCached("node", td)
			pyWant := "[42, 7, 99, 5, 20]"
			jsWant := "42,7,99,5,20"
			pr := func() any {
				if alEqual(pyb, "") {
					xarSkip("python3", "wave2-typing python", alCat(td, "/x"))
					return []any{0, pyWant, ""}
				} else {
					return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(use_mod())\n"))
				}
			}()
			jr := func() any {
				if alEqual(nodeb, "") {
					xarSkip("node", "wave2-typing node", alCat(td, "/x"))
					return []any{0, jsWant, ""}
				} else {
					return sysExec([]any{nodeb, "-"}, alCat(js, "\nconsole.log(useMod().map(String).join(','));\n"))
				}
			}()
			pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
			jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
			pyChk := xarHasAll(py, "# Integer score alias.\ntype Score = int", "# String-to-i64 environment map.\ntype Env = dict[str, int]", "type Table[V] = dict[str, V]", "type Thunk = Callable[[], int]", "type Mapper[A, B] = Callable[[list[A], Callable[[A], B]], list[B]]", "# Swap the two elements of a pair.\ndef swap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "def id[T](x: T) -> T:", "y: T = x", "def apply_fn[A, B](f: Callable[[A], B], x: A) -> B:", "def run_thunk(f: Callable[[], int]) -> Score:", "def combine2(f: Callable[[int, str], bool], n: int, s: str) -> bool:", "type Polymod__BoxTable[V] = dict[str, V]", "def polymod__mswap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "polymod__mid(")
			jsChk := xarHasAll(js, "/** @typedef {bigint} Score */", "/** @typedef {ReadonlyMap<string, bigint>} Env */", "/** @template V @typedef {ReadonlyMap<string, V>} Table */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)", "/** @template T @param {T} x @returns {T} */\nfunction id(x)", "/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)")
			tsChk := xarHasAll(ts, "export type Score = bigint;", "export type Env = ReadonlyMap<string, bigint>;", "export type Table<V> = ReadonlyMap<string, V>;", "export type Thunk = (() => bigint);", "export type Mapper<A, B> = ((a0: readonly A[], a1: ((a0: A) => B)) => readonly B[]);", "export function swap<A, B>(p: [A, B]): [B, A]", "function id<T>(x: T): T", "const y: T = x;", "export function runThunk(f: (() => bigint)): Score", "export function combine2(f: ((a0: bigint, a1: string) => boolean), n: bigint, s: string): boolean", "export namespace polymod", "export type BoxTable<V> = ReadonlyMap<string, V>;", "export function mswap<A, B>(p: [A, B]): [B, A]")
			rsChk := xarHasAll(rs, "pub type Score = i64;", "pub type Env = HashMap<String, i64>;", "pub type Table<V> = HashMap<String, V>;", "pub type Thunk = Box<dyn Fn() -> i64>;", "pub type Mapper<A, B> = Box<dyn Fn(Vec<A>, Box<dyn Fn(A) -> B>) -> Vec<B>>;", "pub fn swap<A, B>(p: (A, B)) -> (B, A)", "fn id<T>(x: T) -> T", "let y: T = x;", "pub fn run_thunk(f: impl Fn() -> i64) -> Score", "pub fn combine2(f: impl Fn(i64, String) -> bool, n: i64, s: String) -> bool", "pub mod polymod", "pub type BoxTable<V> = HashMap<String, V>;", "pub fn mswap<A, B>(p: (A, B)) -> (B, A)")
			goChk := xarHasAll(goOut, "type Score = int64", "type Env = map[string]int64", "type Table[V any] = map[string]V", "type Thunk = func() int64", "type Mapper[A any, B any] = func([]A, func(A) B) []B", "func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }", "func id[T any](x T) T", "func runThunk(f func() int64) Score", "func combine2(f func(int64, string) bool, n int64, s string) bool", "type Polymod__BoxTable[V any] = map[string]V", "func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }")
			erlChk := xarHasAll(erlOut, "-export_type([score/0, env/0, table/1, thunk/0, mapper/2, phantom/1, polymod__boxtable/1]).", "-type score() :: integer().", "-type env() :: #{string() => integer()}.", "-type table(V) :: #{string() => V}.", "-type thunk() :: fun(() -> integer()).", "-type mapper(A, B) :: fun((list(A), fun((A) -> B)) -> list(B)).", "-type phantom(_V) :: integer().", "-type polymod__boxtable(V) :: #{string() => V}.", "-spec swap({A, B}) -> {B, A}.", "-spec id(T) -> T.", "-spec run_thunk(fun(() -> integer())) -> score().", "-spec combine2(fun((integer(), string()) -> boolean()), integer(), string()) -> boolean().", "polymod__mswap/1", "-spec polymod__mswap({A, B}) -> {B, A}.", "al_vecp(P)", "al_len(P)", "al_at(P, 0)")
			cmpSrcOk := alAnd(
				(!(alHead(xarParseLisp(cmpSrc)) == nil)),
				func() any {
					return alAnd(
						xarHasAll(cmpSrc, "(type Score i64)", "(type Env (map str i64))", "(type (Table v) (map str v))", "(type Thunk (fn () i64))", "(def (swap a b) ((p (pair a b))) -> (pair b a)", "(def- (id t) ((x t)) -> t", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b", "(def- (const-fn a b) ((x a) (y b)) -> a"),
						func() any {
							return ((!(alTruthy(xarStrContainsP(cmpSrc, "(defun ")))) &&
								(!(alTruthy(xarStrContainsP(cmpSrc, "(defun-local ")))))
						},
					)
				},
			)
			cmpAstOk := alAnd(
				(!(alHead(xarParseLisp(cmpAst)) == nil)),
				func() any {
					return alAnd(
						xarHasAll(cmpAst, "(type score i64)", "(type env (map str i64))", "(type (table v) (map str v))", "(type thunk (fn () i64))", "(def (swap a b)", "(def- (id t)", "(def (apply-fn a b)", "(def- (const-fn a b)"),
						func() any {
							return ((!(alTruthy(xarStrContainsP(cmpAst, "(fn nil ")))) &&
								(!(alTruthy(xarStrContainsP(cmpAst, "(defun ")))) &&
								(!(alTruthy(xarStrContainsP(cmpAst, "(defun-local ")))))
						},
					)
				},
			)
			ok := alAnd(
				pySynOk,
				func() any {
					return alAnd(
						jsSynOk,
						func() any {
							return alAnd(
								goFmtOk,
								func() any {
									return alAnd(
										erlcOk,
										func() any {
											return alAnd(
												pyRun,
												func() any {
													return alAnd(
														jsRun,
														func() any {
															return alAnd(
																pyChk,
																func() any {
																	return alAnd(
																		jsChk,
																		func() any {
																			return alAnd(
																				tsChk,
																				func() any {
																					return alAnd(
																						rsChk,
																						func() any {
																							return alAnd(
																								goChk,
																								func() any {
																									return alAnd(erlChk, func() any { return alAnd(cmpSrcOk, func() any { return cmpAstOk }) })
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
			edgeOk, edgeErr := xarStWave2EdgeChecks(td)
			allOk := alAnd(ok, func() any { return edgeOk })
			return xarStReport("wave2-typing-all-langs", allOk, func() any { if alTruthy(allOk) { return "fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok" }; return alCat("py_syn=", xarOkstr(pySynOk, pySynErr), " js_syn=", xarOkstr(jsSynOk, jsSynErr), " gofmt=", xarOkstr(goFmtOk, goFmtErr), " erlc=", xarOkstr(erlcOk, erlcErr), " py_run=", func() any { if alTruthy(pyRun) { return "t" }; return alCat("nil:", xarTrim(alHead(alTail(pr))), "|", xarTrim(nth(2, pr))) }(), " js_run=", func() any { if alTruthy(jsRun) { return "t" }; return alCat("nil:", xarTrim(alHead(alTail(jr))), "|", xarTrim(nth(2, jr))) }(), " py=", func() any { if alTruthy(pyChk) { return "t" }; return "nil" }(), " js=", func() any { if alTruthy(jsChk) { return "t" }; return "nil" }(), " ts=", func() any { if alTruthy(tsChk) { return "t" }; return "nil" }(), " rs=", func() any { if alTruthy(rsChk) { return "t" }; return "nil" }(), " go=", func() any { if alTruthy(goChk) { return "t" }; return "nil" }(), " erl=", func() any { if alTruthy(erlChk) { return "t" }; return "nil" }(), " cmp_src=", func() any { if alTruthy(cmpSrcOk) { return "t" }; return "nil" }(), " cmp_ast=", func() any { if alTruthy(cmpAstOk) { return "t" }; return "nil" }(), " ", edgeErr) }())
		}())
	}
}

// Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair.
// !caps: (!io !fs !exec !try)
func xarStSol1ShebangEof(td any) any {
	selfR := xaTry(
		func() any {
			return sysReadlink("/proc/self/exe")
		},
	)
	selfExe := func() any { if (alEq(alAt(selfR, 0), alSym("ok")) && stringp(alAt(selfR, 1)) && (alLen(alAt(selfR, 1)) > 0)) { return alAt(selfR, 1) }; return alHead(sysArgv()) }()
	fSb := xarPathJoin(td, "shebang.aln")
	fOut := xarPathJoin(td, "out.bin")
	fCmp := xarPathJoin(td, "cmp.bin")
	uDir := xarPathJoin(td, "u")
	_w := writeFile(fSb, "#!")
	_mu := sysMkdir(uDir)
	rPipe := sysExec([]any{selfExe, "--lang", "compact", "--file", fSb}, "")
	rFile := sysExec(
		[]any{"/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", selfExe, fSb, fOut},
		"",
	)
	fileBytes := func() any { if (alHead(rFile) == 0) { return readFile(fOut) }; return "" }()
	rCmp := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"",
			"_",
			selfExe,
			fSb,
			fCmp,
		},
		"",
	)
	cmpBytes := func() any { if (alHead(rCmp) == 0) { return readFile(fCmp) }; return "" }()
	rUnlk := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
			"_",
			selfExe,
			fSb,
			uDir,
		},
		"",
	)
	uEntries := sysReaddir(uDir)
	rSock := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
			"_",
			selfExe,
			fSb,
		},
		"",
	)
	ok := ((alHead(rPipe) == 0) &&
		alEqual(alHead(alTail(rPipe)), "#!") &&
		(alHead(rFile) == 0) &&
		alEqual(fileBytes, "#!") &&
		(alHead(rCmp) == 0) &&
		alEqual(cmpBytes, "#!AFTER\n") &&
		(alHead(rUnlk) == 0) &&
		alEqual(alHead(alTail(rUnlk)), "#!") &&
		(uEntries == nil) &&
		(alHead(rSock) == 0))
	return xarStReport("sol-1-shebang-eof-stdout", ok, func() any { if alTruthy(ok) { return "compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair" }; return alCat("pipe=", formatSexp(alHead(alTail(rPipe))), " file=", formatSexp(fileBytes), " cmp=", formatSexp(cmpBytes), " unlk=", formatSexp(alHead(alTail(rUnlk))), " u-ent=", formatSexp(uEntries), " sock-rc=", alStr(alHead(rSock))) }())
}

// Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
// `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
// !caps: (!io !fs !exec !try)
func xarStNeonN23N24N25(td any) any {
	srcMac := alCat(";; Top-level addition macro.\n", "(defmacro add-mac (a b) `(+ ,a ,b))\n", ";; Module with macros.\n", "(module m_mac\n", "  (import result)\n", "  (export try-it when-mac)\n", "  ;; Captures thunk error.\n", "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n", "  ;; Conditional sequence macro.\n", "  (defmacro when-mac (c &rest body)\n", "    (cond\n", "      ((null body) `(if ,c nil nil))\n", "      (t `(if ,c (progn ,@body) nil)))))\n")
	srcMacRs := alCat(";; Typed top-level macro.\n", "(defmacro id-num ((x i64)) -> i64 x)\n", "(module m_typed\n", "  ;; Typed module macro.\n", "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n")
	srcTs := alCat(";; First module doc.\n", "(module mod_a\n", "  (import result)\n", "  (import exp.str :as s)\n", "  (import exp.path :only (join))\n", "  ;; Child doc after imports.\n", "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n", ";; Second module doc.\n", "(module mod_b\n", "  (import exp.str :as s)\n", "  (module inner_b\n", "    (import exp.json :as j)\n", "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n")
	srcRsLet := alCat("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n", "  (let (((h (fn (i64) i64)) g)) h))\n", "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n", "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n", "(def fc () -> i64\n", "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n", "(def fc-ret () -> (fn (i64) i64)\n", "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n", "(def fc-cap ((a i64)) -> i64\n", "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n", "(type F1 (fn (i64) i64))\n", "(def fc-ho ((cb F1)) -> i64\n", "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n", "    (funcall h cb 41)))\n", "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n", "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n", "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n", "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n", "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n", "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n")
	pMac := xarParseLisp(srcMac)
	pMrs := xarParseLisp(srcMacRs)
	pTs := xarParseLisp(srcTs)
	pLet := xarParseLisp(srcRsLet)
	if ((alHead(pMac) == nil) ||
		(alHead(pMrs) == nil) ||
		(alHead(pTs) == nil) ||
		(alHead(pLet) == nil)) {
		return xarStReport("neon-n23-n24-n25", nil, "parse failure in regression test sources")
	} else {
		mPy, _a1, _b1, _c1, _d1 := xarRenderProgramSrc(srcMac, alTail(pMac), "py", nil)
		mJs, _a2, _b2, _c2, _d2 := xarRenderProgramSrc(srcMac, alTail(pMac), "js", nil)
		mTs, _a3, _b3, _c3, _d3 := xarRenderProgramSrc(srcMac, alTail(pMac), "ts", nil)
		mRs, _a4, _b4, _c4, _d4 := xarRenderProgramSrc(srcMac, alTail(pMac), "rust", nil)
		mrsOut, _a5, _b5, _c5, _d5 := xarRenderProgramSrc(srcMacRs, alTail(pMrs), "rust", nil)
		tsOut, _a6, _b6, _c6, _d6 := xarRenderProgramSrc(srcTs, alTail(pTs), "ts", nil)
		letRs, _a7, _b7, _c7, _d7 := xarRenderProgramSrc(srcRsLet, alTail(pLet), "rust", nil)
		return xarWithPyJsCheck(td, "n23m", mPy, mJs, pyOk, pyErr, jsOk, jsErr, func() any {
			mtsP := xarPathJoin(td, "n23_mac.ts")
			tsP := xarPathJoin(td, "n24_hoist.ts")
			mrsP := xarPathJoin(td, "n23_typed_mac.rs")
			lrsP := xarPathJoin(td, "n25_let_fn.rs")
			writeFile(mtsP, mTs)
			writeFile(tsP, tsOut)
			writeFile(mrsP, mrsOut)
			writeFile(lrsP, letRs)
			mtsOk, mtsErr := xarValidateTs(mtsP)
			tsOk, tsErr := xarValidateTs(tsP)
			mrsOk, mrsErr := xarValidateRust(mrsP, td)
			lrsOk, lrsErr := xarValidateRust(lrsP, td)
			xarSafeUnlink(mtsP)
			xarSafeUnlink(tsP)
			xarSafeUnlink(mrsP)
			xarSafeUnlink(lrsP)
			n23Chk := alAnd(
				(!(alTruthy(xarStrContainsP(mPy, "defmacro(")))),
				func() any {
					return alAnd(
						(!(alTruthy(xarStrContainsP(mJs, "defmacro(")))),
						func() any {
							return alAnd(
								(!(alTruthy(xarStrContainsP(mTs, "defmacro(")))),
								func() any {
									return alAnd(
										(!(alTruthy(xarStrContainsP(mRs, "defmacro(")))),
										func() any {
											return alAnd(
												xarHasAll(mPy, "# Top-level addition macro.\n# macro\ndef add_mac(a, b):", "# macro\ndef m_mac__try_it(thunk):", "# macro\ndef m_mac__when_mac(c, *body):"),
												func() any {
													return alAnd(
														xarHasAll(mJs, "/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)", "// macro\nfunction m_mac__whenMac(c, ...body)"),
														func() any {
															return alAnd(
																xarHasAll(mTs, "import * as result from \"./result\";", "// macro\nexport function addMac(a: unknown, b: unknown): unknown", "  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown"),
																func() any {
																	return xarHasAll(mRs, "/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val", "    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val", "    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val")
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
			impSPos := stringFind(tsOut, "import * as s from \"./exp/str\";", 0)
			impSDup := func() any { if (impSPos < 0) { return -1 }; return stringFind(tsOut, "import * as s from \"./exp/str\";", alWrap((impSPos + 1))) }()
			nsAPos := stringFind(tsOut, "/** First module doc. */\nexport namespace mod_a", 0)
			impJPos := stringFind(tsOut, "import * as j from \"./exp/json\";", 0)
			nsBPos := stringFind(tsOut, "/** Second module doc. */\nexport namespace mod_b", 0)
			n24Chk := alAnd(
				(impSPos >= 0),
				func() any {
					return alAnd(
						(impSDup < 0),
						func() any {
							return alAnd(
								(nsAPos >= 0),
								func() any {
									return alAnd(
										(impSPos < nsAPos),
										func() any {
											return alAnd(
												(impJPos >= 0),
												func() any {
													return alAnd(
														(nsBPos >= 0),
														func() any {
															return alAnd(
																(impJPos < nsBPos),
																func() any {
																	return alAnd(
																		(!(alTruthy(xarStrContainsP(tsOut, "  import ")))),
																		func() any {
																			return xarHasAll(tsOut, "import * as result from \"./result\";", "import { join } from \"./exp/path\";", "  /** Child doc after imports. */\n  export function fa(")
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
			n25Chk := alAnd(
				(!(alTruthy(xarStrContainsP(letRs, "let h: impl Fn")))),
				func() any {
					return alAnd(
						(!(alTruthy(xarStrContainsP(letRs, "let k: impl Fn")))),
						func() any {
							return xarHasAll(letRs, "let h = g;", "let k = h;", "let h = (|x: i64| -> i64 {", "let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;", "let q: (Box<dyn Fn(i64) -> i64>, i64) = p;")
						},
					)
				},
			)
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								mtsOk,
								func() any {
									return alAnd(
										tsOk,
										func() any {
											return alAnd(
												mrsOk,
												func() any {
													return alAnd(
														lrsOk,
														func() any {
															return alAnd(n23Chk, func() any { return alAnd(n24Chk, func() any { return n25Chk }) })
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
			return xarStReport("neon-n23-n24-n25", ok, func() any { if alTruthy(ok) { return "N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings" }; return alCat("py=", xarOkstr(pyOk, pyErr), " js=", xarOkstr(jsOk, jsErr), " mts=", xarOkstr(mtsOk, mtsErr), " ts=", xarOkstr(tsOk, tsErr), " mrs=", xarOkstr(mrsOk, mrsErr), " lrs=", xarOkstr(lrsOk, lrsErr), " n23=", func() any { if alTruthy(n23Chk) { return "t" }; return "nil" }(), " n24=", func() any { if alTruthy(n24Chk) { return "t" }; return "nil" }(), " n25=", func() any { if alTruthy(n25Chk) { return "t" }; return "nil" }(), " errs=", pyErr, "|", jsErr, "|", mtsErr, "|", tsErr, "|", mrsErr, "|", lrsErr) }())
		}())
	}
}

// Compute the longest single line length in a rendered output string for readability checks.
func xarStMaxLineLenLoop(s string, i int64, n int64, mx int64) int64 {
	if (i >= n) {
		return mx
	} else {
		nl := stringFind(s, "\n", i)
		end := func() any { if (nl < 0) { return n }; return nl }()
		ln := alWrap((end - i))
		mx2 := func() any { if (ln > mx) { return ln }; return mx }()
		return xarStMaxLineLenLoop(s, alWrap((end + 1)), n, mx2)
	}
}

// Verify multi-line formatting across Go, JS, TS, Python, Rust, and Erlang avoids giant single-line match/guard/list/and chains.
// !caps: (!io !fs !exec)
func xarStReadableMultiline(td any) any {
	src := alCat("(data (Option a) (None) (Some (val a)))\n", "(data Req (JitReq (reply-pid pid) (reply-port i64) (code list) (fn-name str) (payload map)) (Bye))\n", "(def unwrap-pos ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))\n", "  (match opt\n", "    (None fallback)\n", "    ((Some v) :when (> v 0) v)\n", "    ((Some _) fallback)))\n", "(def handle-req ((r Req)) -> i64\n", "  (match r\n", "    ((JitReq reply-pid reply-port code fn-name payload) :when (and (>= reply-port 1024) (<= reply-port 65535))\n", "     reply-port)\n", "    (Bye 0)))\n", "(def big-struct (a b c d e f g h)\n", "  (list 'summary (list 'alpha a 'beta b 'gamma c 'delta d) (list 'epsilon e 'zeta f 'eta g 'theta h)))\n", "(def long-and (a b c d e f)\n", "  (and (numberp a) (> a 0) (numberp b) (> b 0) (numberp c) (> c 0) (numberp d) (> d 0) (numberp e) (numberp f)))\n", "(def bad-subpat ((opt (Option any))) -> i64\n", "  (match opt ((Some (cons 1)) 5) (_ 0)))\n", "(def long-py-guard ((opt (Option i64)) (a i64) (b i64) (c i64) (d i64)) -> i64\n", "  (match opt ((Some v) :when (and (> v 0) (> a 0) (> b 0) (> c 0) (> d 0) (< v 100) (< a 100) (< b 100) (< c 100)) v) (_ -1)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("readable-multiline", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		py, _1, _2, _3, _4 := xarRenderProgramSrc(src, forms, "py", nil)
		js, _5, _6, _7, _8 := xarRenderProgramSrc(src, forms, "js", nil)
		ts, _9, _10, _11, _12 := xarRenderProgramSrc(src, forms, "ts", nil)
		rs, _13, _14, _15, _16 := xarRenderProgramSrc(src, forms, "rust", nil)
		go_, _17, _18, _19, _20 := xarRenderProgramSrc(src, forms, "go", nil)
		er, _21, _22, _23, _24 := xarRenderProgramSrc(src, forms, "erl", nil)
		return xarWithPyJsCheck(td, "ml", py, js, pyOk, pyErr, jsOk, jsErr, func() any {
			goOk, goErr := xarStGoCheckOne(td, "ml", go_)
			ep := xarPathJoin(td, "alien_mod.erl")
			writeFile(ep, er)
			erOk, erErr := xarValidateErl(ep, td)
			xarSafeUnlink(ep)
			mxPy := xarStMaxLineLenLoop(py, 0, alLen(py), 0)
			mxJs := xarStMaxLineLenLoop(js, 0, alLen(js), 0)
			mxTs := xarStMaxLineLenLoop(ts, 0, alLen(ts), 0)
			mxRs := xarStMaxLineLenLoop(rs, 0, alLen(rs), 0)
			mxGo := xarStMaxLineLenLoop(go_, 0, alLen(go_), 0)
			mxEr := xarStMaxLineLenLoop(er, 0, alLen(er), 0)
			goClean := alAnd(
				xarStrContainsP(go_, "if __xar_v, ok := __xar_m.(Some); ok"),
				func() any {
					return alAnd(
						xarStrContainsP(go_, "if __xar_v, ok := __xar_m.(JitReq); ok"),
						func() any {
							return alAnd(
								xarStrContainsP(go_, "if _, ok := __xar_m.(Some); ok {\n\t\tif false {"),
								func() any {
									return ((!(alTruthy(xarStrContainsP(go_, "func() bool { _, ok :=")))) &&
										(!(alTruthy(xarStrContainsP(go_, "&& func(")))))
								},
							)
						},
					)
				},
			)
			jsClean := alAnd(
				xarStrContainsP(js, "const replyPid = __xar_m.replyPid;"),
				func() any {
					return (!(alTruthy(xarStrContainsP(js, "&& ((replyPid"))))
				},
			)
			pyClean := alAnd(
				xarStrContainsP(py, "\n            (a > 0) and\n"),
				func() any {
					return alEqual(xarWrapPyCond("(a) and\n(b)"), "(\n    (a) and\n    (b)\n)")
				},
			)
			lensOk := ((mxPy <= 125) && (mxRs <= 125) && (mxGo <= 105) && (mxEr <= 175))
			ok := alAnd(
				pyOk,
				func() any {
					return alAnd(
						jsOk,
						func() any {
							return alAnd(
								goOk,
								func() any {
									return alAnd(
										erOk,
										func() any {
											return alAnd(
												goClean,
												func() any {
													return alAnd(jsClean, func() any { return alAnd(pyClean, func() any { return lensOk }) })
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
			return xarStReport("readable-multiline", ok, alCat("py=", alStr(mxPy), " js=", alStr(mxJs), " ts=", alStr(mxTs), " rs=", alStr(mxRs), " go=", alStr(mxGo), " erl=", alStr(mxEr), " syn=", xarOkstr(pyOk, pyErr), "/", xarOkstr(jsOk, jsErr), "/", xarOkstr(goOk, goErr), "/", xarOkstr(erOk, erErr), " clean=", func() any { if alTruthy(goClean) { return "t" }; return "nil" }(), "/", func() any { if alTruthy(jsClean) { return "t" }; return "nil" }(), "/", func() any { if alTruthy(pyClean) { return "t" }; return "nil" }()))
		}())
	}
}

// Dispatch one numbered self-test case (1..33) in an isolated temp directory for `--st-case` worker subprocesses.
// !caps: (!io !fs !exec !try)
func xarStRunOne(idx any, td any) any {
	__xar_case_k := idx
	switch __xar_case_k {
	case 1:
		return xarStSynthetic(td)
	case 2:
		return xarStEffectsPureByDefault(td)
	case 3:
		return xarStMiniAlien(td)
	case 4:
		return xarStTypedHints(td)
	case 5:
		return xarStCompact()
	case 6:
		return xarStContracts(td)
	case 7:
		return xarStAdtAndDecreases(td)
	case 8:
		return xarStSecurityFixes(td)
	case 9:
		return xarStSprint234(td)
	case 10:
		return xarStFidelity(td)
	case 11:
		return xarStCompactFidelity()
	case 12:
		return xarStModScopeAndRefinements(td)
	case 13:
		return xarStBytesCase(td)
	case 14:
		return xarStShadowing(td)
	case 15:
		return xarStFloatLiterals(td)
	case 16:
		return xarStReaderParity(td)
	case 17:
		return xarStFix3(td)
	case 18:
		return xarStThreadLast(td)
	case 19:
		return xarStJsInts(td)
	case 20:
		return xarStSymCase(td)
	case 21:
		return xarStDocblocks(td)
	case 22:
		return xarStGo(td)
	case 23:
		return xarStErl(td)
	case 24:
		return xarStR410Match(td)
	case 25:
		return xarStR411Sem(td)
	case 26:
		return xarStRevParity(td)
	case 27:
		return xarStSol5Compact()
	case 28:
		return xarStContainersAndHelpers(td)
	case 29:
		return xarStWave2Typing(td)
	case 30:
		return xarStSol1ShebangEof(td)
	case 31:
		return xarStNeonN23N24N25(td)
	case 32:
		return xarStElseOrPatterns(td)
	case 33:
		return xarStReadableMultiline(td)
	default:
		return nil
	}
}

// Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
// !caps: (!actors !fs !exec !try)
func xarStWorker(parent any, selfExe any, td any) any {
	idx := recv()
	if (idx == nil) {
		return nil
	} else {
		subd := alCat(td, "/c_", alStr(idx))
		_mk := sysMkdir(subd)
		tr := xaTry(
			func() any {
				return sysExec([]any{selfExe, "--st-case", alStr(idx), subd}, "")
			},
		)
		res := func() any { if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) { return alAt(tr, 1) }; return []any{-1, "", alCat("self-test worker exception: ", alStr(alAt(tr, 1)))} }()
		send(parent, []any{alSym("ok"), self(), idx, alHead(res), alHead(alTail(res)), nth(2, res)})
		return xarStWorker(parent, selfExe, td)
	}
}

// Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
// !caps: (!actors !fs !exec !try)
func xarStSpawnWorkers(parent any, selfExe any, td any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(xarStWorker, []any{parent, selfExe, td})
		monitor(pid)
		return xarStSpawnWorkers(parent, selfExe, td, alWrap((n - 1)), alCons(pid, acc))
	}
}

// Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
// !caps: !actors
func xarStDispatchInit(pids any, jobs any, pend any, active any) any {
	if (pids == nil) {
		return alValues(jobs, pend, active)
	} else if (jobs == nil) {
		send(alHead(pids), nil)
		return xarStDispatchInit(alTail(pids), nil, pend, active)
	} else {
		send(alHead(pids), alHead(jobs))
		return xarStDispatchInit(alTail(pids), alTail(jobs), alWrap((pend + 1)), alPut(active, alHead(pids), alHead(jobs)))
	}
}

// Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
// !caps: !actors
func xarStPoolLoop(rem any, pend any, alive any, rmap any, active any) any {
	if ((pend <= 0) && (alive <= 0)) {
		return rmap
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
			wpid := nth(1, msg)
			cur := alGet(active, wpid)
			nalive := alWrap((alive - 1))
			if (cur == nil) {
				return xarStPoolLoop(rem, pend, nalive, rmap, active)
			} else {
				return xarStPoolLoop(rem, alWrap((pend - 1)), nalive, alPut(rmap, cur, []any{alSym("ok"), nil, cur, -1, "", alCat("[FAIL] self-test case ", alStr(cur), " crashed")}), alDel(active, wpid))
			}
		} else if (vecp(msg) && (alLen(msg) == 6) && alEq(alAt(msg, 0), alSym("ok"))) {
			wpid := alAt(msg, 1)
			idx := alAt(msg, 2)
			nmap := alPut(rmap, idx, msg)
			nact := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
			if (rem == nil) {
				send(wpid, nil)
				return xarStPoolLoop(nil, alWrap((pend - 1)), alive, nmap, nact)
			} else {
				send(wpid, alHead(rem))
				return xarStPoolLoop(alTail(rem), pend, alive, nmap, alPut(nact, wpid, alHead(rem)))
			}
		} else {
			return xarStPoolLoop(rem, pend, alive, rmap, active)
		}
	}
}

// Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
func xarStripNl1(s string) string {
	n := alLen(s)
	if ((n > 0) && (alAt(s, alWrap((n - 1))) == 10)) {
		return alSub(s, 0, alWrap((n - 1)))
	} else {
		return s
	}
}

// Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
// !caps: (!io !fs)
func xarStCollect(i any, n any, td any, rmap any, allOk any, nskip any) (any, any) {
	if (i > n) {
		return allOk, nskip
	} else {
		m := alGet(rmap, i)
		subd := alCat(td, "/c_", alStr(i))
		skp := xarSkipCount(subd)
		if (m == nil) {
			print(alCat("[FAIL] self-test case ", alStr(i), " missing result"))
			return xarStCollect(alWrap((i + 1)), n, td, rmap, nil, alWrap((nskip + skp)))
		} else {
			rc := alAt(m, 3)
			out := alAt(m, 4)
			err := alAt(m, 5)
			if (alLen(out) > 0) {
				print(xarStripNl1(out))
			}
			if (alLen(err) > 0) {
				print(xarStripNl1(err))
			}
			if ((!(rc == 0)) && (alLen(out) == 0) && (alLen(err) == 0)) {
				print(alCat("[FAIL] self-test case ", alStr(i), " exited rc=", alStr(rc)))
			}
			return xarStCollect(alWrap((i + 1)), n, td, rmap, alAnd(allOk, func() any { return (rc == 0) }), alWrap((nskip + skp)))
		}
	}
}

// Orchestrate all 20 built-in `--self-test` checks, report optional-tool skip counts and elapsed
// time, clean up the temp dir, and return exit code 0 or 1.
// !caps: (!io !fs !exec !actors !try)
func xarRunSelfTest() any {
	td := xarMakeTempDir()
	if (td == nil) {
		xarPreflight()
		xarStReport("mktemp-dir", nil, "failed to create private temp dir")
		return 1
	} else {
		_pf := xarPreflightTd(td)
		t0 := sysTimeNs()
		argv0 := alHead(sysArgv())
		selfExe := func() any { if (stringp(argv0) && (stringFind(argv0, "/", 0) >= 0)) { return argv0 }; return "/proc/self/exe" }()
		order := []any{
			15,
			6,
			10,
			12,
			16,
			21,
			22,
			28,
			29,
			30,
			31,
			32,
			33,
			3,
			2,
			20,
			14,
			8,
			9,
			4,
			19,
			1,
			7,
			13,
			17,
			18,
			23,
			24,
			25,
			26,
			27,
			5,
			11,
		}
		pids := xarStSpawnWorkers(self(), selfExe, td, 6, nil)
		rem, pend, active := xarStDispatchInit(pids, order, 0, map[any]any{})
		rmap := xarStPoolLoop(rem, pend, 6, map[any]any{}, active)
		allOk, nskip := xarStCollect(1, 33, td, rmap, true, 0)
		ms := xarFormatMs((sysTimeNs() - t0))
		print(alCat("SUMMARY: ", func() any { if alTruthy(allOk) { return "all checks PASS" }; return "FAIL present" }(), "; SKIP=", alStr(nskip), " optional-tool checks skipped (not counted as PASS)"))
		xarRmTempDir(td)
		print(alCat("SELF-TEST ", func() any { if alTruthy(allOk) { return "ALL PASSED" }; return "FAILED" }(), " in ", ms, " ms"))
		if alTruthy(allOk) {
			return 0
		} else {
			return 1
		}
	}
}

// Print CLI usage and flag documentation for `alien-render --help` and return exit code 0.
// !caps: !io
func xarPrintHelp() any {
	print("Alien -> Python / JS / TS / Rust / Go / Erlang / Compact Alien Pure Code-Review Renderer")
	print("")
	print("Usage: alien-render [options] [<in.aln>]")
	print("  --file <in.aln>     Input Alien source file (or pass positional <in.aln>)")
	print("  --lang <L>           Target: py|python|js|javascript|ts|typescript|rust|rs|go|golang|erl|erlang|compact|alien (default: py)")
	print("  --out <out-file>     Output file path (default: stdout)")
	print("  --annotate           Emit # Alien: / // Alien: / % Alien: / ; Alien: comments above top-level defs")
	print("  --stats              Emit RENDER stats line (stderr if stdout, stdout if --out)")
	print("  --self-test          Run built-in Python ast.parse, Node --check, gofmt -e, Erlang & compact self-test suite")
	print("  --help, -h           Show this help message")
	return 0
}

// Normalize CLI `--lang` target aliases (`python`->`py`, `javascript`->`js`, `typescript`->`ts`,
// `rs`->`rust`, `alien`->`compact`).
func xarNormLang(raw any) any {
	low := stringDowncase(raw)
	if alTruthy(xarStrEq2(low, "py", "python")) {
		return "py"
	} else if alTruthy(xarStrEq2(low, "js", "javascript")) {
		return "js"
	} else if alTruthy(xarStrEq2(low, "ts", "typescript")) {
		return "ts"
	} else if alTruthy(xarStrEq2(low, "rust", "rs")) {
		return "rust"
	} else if alTruthy(xarStrEq2(low, "go", "golang")) {
		return "go"
	} else if alTruthy(xarStrEq2(low, "erl", "erlang")) {
		return "erl"
	} else if alTruthy(xarStrEq2(low, "compact", "alien")) {
		return "compact"
	} else {
		return nil
	}
}

// Return the default CLI options map (`--lang py`).
func xarDefaultOpts() any {
	return alPut(map[any]any{}, "lang", "py")
}

// Consume a required string argument following a CLI flag or return a missing-value error.
func xarTakeStr(flag string, rest XarStrList, opts map[any]any, key string) XarParseRes {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		return xarParseArgsLoop(alTail(rest), alPut(opts, key, alHead(rest)))
	}
}

// Tail-recursive CLI argument parser supporting flags, `--` end-of-options, and a single positional
// input path.
func xarParseArgsLoop(args XarStrList, opts map[any]any) XarParseRes {
	if (args == nil) {
		return alCons(true, opts)
	} else {
		a := alHead(args)
		rest := alTail(args)
		if alTruthy(xarStrEq2(a, "--help", "-h")) {
			return xarParseArgsLoop(rest, alPut(opts, "help", true))
		} else if alEqual(a, "--file") {
			return xarTakeStr(a, rest, opts, "file")
		} else if alEqual(a, "--lang") {
			if (rest == nil) {
				return alCons(nil, "missing value for --lang")
			} else {
				nl := xarNormLang(alHead(rest))
				if (nl == nil) {
					return alCons(nil, alCat("unsupported --lang: ", alHead(rest)))
				} else {
					return xarParseArgsLoop(alTail(rest), alPut(opts, "lang", nl))
				}
			}
		} else if alEqual(a, "--out") {
			return xarTakeStr(a, rest, opts, "out")
		} else if alEqual(a, "--annotate") {
			return xarParseArgsLoop(rest, alPut(opts, "annotate", true))
		} else if alEqual(a, "--stats") {
			return xarParseArgsLoop(rest, alPut(opts, "stats", true))
		} else if alEqual(a, "--self-test") {
			return xarParseArgsLoop(rest, alPut(opts, "self-test", true))
		} else if alEqual(a, "--") {
			if (rest == nil) {
				return alCons(true, opts)
			} else if ((alTail(rest) == nil) && (alGet(opts, "file") == nil)) {
				return alCons(true, alPut(opts, "file", alHead(rest)))
			} else {
				return alCons(nil, "unexpected extra positional arguments after --")
			}
		} else if ((alLen(a) > 0) && (alAt(a, 0) == 45)) {
			return alCons(nil, alCat("unknown option: ", a))
		} else {
			if (alGet(opts, "file") == nil) {
				return xarParseArgsLoop(rest, alPut(opts, "file", a))
			} else {
				return alCons(nil, alCat("unexpected positional argument: ", a))
			}
		}
	}
}

// Format the single-line `RENDER lang=... defuns=... structs=... effectful=... lines=... ms=...`
// summary for `--stats`.
func xarFormatStats(lang string, df int64, st int64, ef int64, lines int64, ms int64) string {
	return alCat("RENDER lang=", lang, " defuns=", alStr(df), " structs=", alStr(st), " effectful=", alStr(ef), " lines=", alStr(lines), " ms=", alStr(ms))
}

// Read, parse, and render the input `.aln` file to stdout or `--out`, emitting optional `--stats` and
// returning CLI exit code 0 or 1.
// !caps: (!io !fs)
func xarRunRenderFile(opts map[any]any) int64 {
	inPath := alGet(opts, "file")
	if (inPath == nil) {
		return xarErr("missing --file <in.aln> or <in.aln> (use --help for usage)")
	} else if (!alTruthy(xarRegularFileP(inPath))) {
		return xarErr(alCat("input file not found: ", inPath))
	} else {
		t0 := sysTimeNs()
		src := readFile(inPath)
		pres := xarParseLisp(src)
		if (alHead(pres) == nil) {
			return xarErr(alCat("parse error in ", inPath, ": ", alTail(pres)))
		} else {
			lang := alMapGetOr(opts, "lang", "py")
			outPath := alGet(opts, "out")
			wantAnn := alGet(opts, "annotate")
			wantStats := alGet(opts, "stats")
			out, df, st, ef, lines := func() any { if alEqual(lang, "compact") { return xarRenderCompactSrc(src, alTail(pres), opts) }; return xarRenderProgramSrc(src, alTail(pres), lang, wantAnn) }()
			ms := xarMsSince(t0)
			stLine := xarFormatStats(lang, df, st, ef, lines, ms)
			if (!(outPath == nil)) {
				writeFile(outPath, out)
				if alTruthy(wantStats) {
					print(stLine)
				}
			} else {
				xarWriteStdout(out)
				if alTruthy(wantStats) {
					xarWriteStderr(alCat(stLine, "\n"))
				}
			}
			return 0
		}
	}
}

// Check that a non-empty CLI argument contains only ASCII digits before converting it as a `--st-case` index.
func xarDigitsOnlyP(s string, i int64, n int64) bool {
	if (n == 0) {
		return nil
	} else if (i >= n) {
		return true
	} else if ((alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xarDigitsOnlyP(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Exported CLI entrypoint for `alien-render`: parse `sys-argv` and dispatch to `--help`,
// `--self-test`, or single-file rendering.
// !caps: (!io !fs !exec !actors !try)
func xaCliMain() any {
	argv := sysArgv()
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	if (args == nil) {
		return xarErr("no arguments given (use --help for usage)")
	} else if (alEqual(alHead(args), "--st-case") && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
		sidx := alHead(alTail(args))
		if (!(alTruthy(xarDigitsOnlyP(sidx, 0, alLen(sidx))))) {
			return xarErr(alCat("invalid --st-case index: ", sidx))
		} else {
			idx := alInt(sidx)
			if ((idx < 1) || (idx > 33)) {
				return xarErr(alCat("invalid --st-case index (expected 1..33): ", sidx))
			} else if alTruthy(xarStRunOne(idx, nth(2, args))) {
				return 0
			} else {
				return 1
			}
		}
	} else {
		pres := xarParseArgsLoop(args, xarDefaultOpts())
		if (alHead(pres) == nil) {
			return xarErr(alTail(pres))
		} else {
			opts := alTail(pres)
			if alTruthy(alGet(opts, "help")) {
				return xarPrintHelp()
			} else if alTruthy(alGet(opts, "self-test")) {
				return xarRunSelfTest()
			} else {
				return xarRunRenderFile(opts)
			}
		}
	}
}

