// [Alien pure view (go) | 531 fns, 0 structs | 6 effectful]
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

// Flush the pending source span [seg, i) of a byte-slicing scanner onto its reversed output list.
// macro
func xarCoreMFlush(s any, seg any, i any, acc any) any {
	return alQuasiquote(alList(alSym("if"), alList(alSym("fx>"), alUnquote(i), alUnquote(seg)), alList(alSym("cons"), alList(alSym("sub"), alUnquote(s), alUnquote(seg), alUnquote(i)), alUnquote(acc)), alUnquote(acc)))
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

// Tail-recursive accumulator keeping only the list elements a pure predicate accepts.
func xarFilterLoop[A any](xs []A, pred XarPred[A], acc []A) []A {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarFilterLoop(
			alTail(xs),
			pred,
			func() any { if alTruthy(pred(alHead(xs))) { return alCons(alHead(xs), acc) }; return acc }(),
		)
	} else {
		return reverse(acc)
	}
}

// Keep the elements of a list a pure predicate accepts, preserving order and tolerating a dotted tail.
func xarFilter[A any](xs []A, pred XarPred[A]) []A {
	return xarFilterLoop(xs, pred, nil)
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
		return bytesConcat(reverse(xarCoreMFlush(s, seg, n, acc)))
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
			return xarHasDepth0NlLoop(
				s,
				alWrap((i + 1)),
				n,
				func() any { if (depth > 0) { return alWrap((depth - 1)) }; return 0 }(),
				0,
				nil,
			)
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
		return alCat("\\x", xarHexNibble((alShr(cc, 4) & 15)), xarHexNibble((cc & 15)))
	}
}

// Tail-recursively slice and escape a byte string into a double-quoted host string literal.
func xarEscapeStrLoop(s string, i int64, n int64, seg int64, acc XarStrList) string {
	if (i >= n) {
		acc2 := xarCoreMFlush(s, seg, i, acc)
		return bytesConcat(alCons("\"", reverse(alCons("\"", acc2))))
	} else {
		cc := alAt(s, i)
		if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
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
		return alCat("\\udc", xarHexNibble((alShr(c, 4) & 15)), xarHexNibble((c & 15)))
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

// Find the next NUL once per span; n is the sentinel when no more remain.
// local
func xarFindNul(s string, i int64, n int64) int64 {
	p := bytesFindByte(s, i, 0)
	if (p < 0) {
		return n
	} else {
		return p
	}
}

// Preserve valid UTF-8, escaping malformed bytes and replacing raw NULs without rescanning the suffix.
// local
func xarFixBytesLoop(s string, i int64, n int64, seg int64, nul int64, lang string, acc XarStrList) string {
	if (i >= n) {
		if ((acc == nil) && (seg == 0)) {
			return s
		} else {
			return bytesConcat(reverse(xarCoreMFlush(s, seg, n, acc)))
		}
	} else {
		c := alAt(s, i)
		if (c == 0) {
			next := alWrap((i + 1))
			return xarFixBytesLoop(
				s,
				next,
				n,
				next,
				xarFindNul(s, next, n),
				lang,
				alCons("?", xarCoreMFlush(s, seg, i, acc)),
			)
		} else if (c < 128) {
			return xarFixBytesLoop(s, xarFindNonAscii(s, alWrap((i + 1)), nul), n, seg, nul, lang, acc)
		} else {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarFixBytesLoop(s, alWrap((i + k)), n, seg, nul, lang, acc)
			} else {
				return xarFixBytesLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((i + 1)),
					nul,
					lang,
					alCons(xarBadByteEsc(c, lang), xarCoreMFlush(s, seg, i, acc)),
				)
			}
		}
	}
}

// Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence and
// zero raw NUL bytes remain.
func xarFixBytes(s string, lang string) string {
	n := alLen(s)
	nul := xarFindNul(s, 0, n)
	p := xarFindNonAscii(s, 0, nul)
	if (p >= n) {
		return s
	} else {
		return xarFixBytesLoop(s, p, n, 0, nul, lang, nil)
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

// Detect the 3-byte UTF-8 U+2028/U+2029 line/paragraph separators (E2 80 A8/A9) that start at byte I.
// local
func xarCoreMLsPsP(s any, i any, n any, cc any) bool {
	return ((cc == 226) &&
		(alWrap((i + 2)) < n) &&
		(alAt(s, alWrap((i + 1))) == 128) &&
		((alAt(s, alWrap((i + 2))) == 168) || (alAt(s, alWrap((i + 2))) == 169)))
}

// Collapse whitespace (including UTF-8 U+2028/U+2029), replace NUL and ill-formed UTF-8 bytes, and
// truncate to 120 bytes for `--annotate` comments.
func xarCompactStrLoop(s any, i any, n any, seg any, acc any, lastWs any) any {
	if ((i >= n) || (i >= 120)) {
		acc2 := xarCoreMFlush(s, seg, i, acc)
		out := func() any { if ((acc == nil) && (seg == 0) && (i >= n)) { return s }; return bytesConcat(reverse(acc2)) }()
		if (i < n) {
			return alCat(out, "...")
		} else {
			return out
		}
	} else {
		cc := alAt(s, i)
		if (cc == 0) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			return xarCompactStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons("?", acc2), nil)
		} else if alTruthy(xarCoreMLsPsP(s, i, n, cc)) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			return xarCompactStrLoop(
				s,
				alWrap((i + 3)),
				n,
				alWrap((i + 3)),
				func() any { if alTruthy(lastWs) { return acc2 }; return alCons(" ", acc2) }(),
				true,
			)
		} else if ((cc == 10) || (cc == 13) || (cc == 9) || (cc == 32)) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			return xarCompactStrLoop(
				s,
				alWrap((i + 1)),
				n,
				alWrap((i + 1)),
				func() any { if alTruthy(lastWs) { return acc2 }; return alCons(" ", acc2) }(),
				true,
			)
		} else if (cc >= 128) {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarCompactStrLoop(s, alWrap((i + k)), n, seg, acc, nil)
			} else {
				acc2 := xarCoreMFlush(s, seg, i, acc)
				return xarCompactStrLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons("?", acc2), nil)
			}
		} else {
			return xarCompactStrLoop(s, alWrap((i + 1)), n, seg, acc, nil)
		}
	}
}

// Strip line breaks (including U+2028/U+2029), NUL bytes, and ill-formed UTF-8 bytes, and break `*/`
// inside block comments so rendered comments stay syntactically safe across all targets.
func xarSanitizeCommentLoop(s any, i any, n any, seg any, isBlock any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (seg == 0)) {
			return s
		} else {
			return bytesConcat(reverse(xarCoreMFlush(s, seg, i, acc)))
		}
	} else {
		cc := alAt(s, i)
		if (cc == 0) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			return xarSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons("?", acc2))
		} else if ((cc == 10) || (cc == 13)) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			return xarSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons(" ", acc2))
		} else if alTruthy(xarCoreMLsPsP(s, i, n, cc)) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			return xarSanitizeCommentLoop(s, alWrap((i + 3)), n, alWrap((i + 3)), isBlock, alCons(" ", acc2))
		} else if (alTruthy(isBlock) && (cc == 42) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 47)) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			return xarSanitizeCommentLoop(s, alWrap((i + 2)), n, alWrap((i + 2)), isBlock, alCons("* /", acc2))
		} else if (cc >= 128) {
			k := xarUtf8SeqLen(s, i, n)
			if (k > 0) {
				return xarSanitizeCommentLoop(s, alWrap((i + k)), n, seg, isBlock, acc)
			} else {
				acc2 := xarCoreMFlush(s, seg, i, acc)
				return xarSanitizeCommentLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), isBlock, alCons("?", acc2))
			}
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
	if alTruthy(xarT11SynthDefP(form)) {
		return ""
	} else {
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
		raw := formatSexp(xarT11SrcView(form))
		cmp := xarCompactStrLoop(raw, 0, alLen(raw), 0, nil, nil)
		return alCat(pfx, cmp, "\n")
	}
}

// True for a shared default function the Wave-T11 desugaring synthesized (a `def-` whose name has the
// `-default-` stem), which `--annotate` must never present as user source.
func xarT11SynthDefP(form any) bool {
	return (pairp(form) &&
		symbolp(alHead(form)) &&
		alEqual(alStr(alHead(form)), "def-") &&
		pairp(alTail(form)) &&
		alTruthy(func() any {
			h := alHead(alTail(form))
			return (stringFind(
				stringDowncase(alStr(func() any { if pairp(h) { return alHead(h) }; return h }())),
				"-default-",
				0,
			) >= 0)
		}()))
}

// Source view of a prepared form for `--annotate`: drop internal markers and synthesized default
// stubs, and spell checked numeric helper calls back as the arithmetic they stand for.
func xarT11SrcView(form any) any {
	if (!pairp(form)) {
		return form
	} else if (alTruthy(xarImplFormP(form)) && (!(xarImplDefaultStubLows(form) == nil))) {
		return xarT11SrcViewList(
			xarFilter(
				form,
				func(d any) any {
					return (!(alTruthy(xarT11MarkerP(d)) ||
						(pairp(d) && alTruthy(xarNpDefP(d)) && alTruthy(xarImplMemberStubP(form, d)))))
				},
			),
			nil,
		)
	} else if (symbolp(alHead(form)) && alTruthy(xarT11HelperOp(alStr(alHead(form))))) {
		op := xarT11HelperOp(alStr(alHead(form)))
		args := xarT11SrcViewList(alTail(form), nil)
		if alEqual(op, "from") {
			return alHead(args)
		} else if (pairp(args) &&
			pairp(alHead(args)) &&
			symbolp(alHead(alHead(args))) &&
			alEqual(alStr(alHead(alHead(args))), op) &&
			alTruthy(xarStrInListP(op, []any{"+", "-", "*"}))) {
			return alCons(alHead(alHead(args)), xarAppendFast(alTail(alHead(args)), alTail(args)))
		} else {
			return alCons(alSym(op), args)
		}
	} else {
		return xarT11SrcViewList(
			xarFilter(
				form,
				func(d any) any {
					return (!alTruthy(xarT11MarkerP(d)))
				},
			),
			nil,
		)
	}
}

// Map `xar-t11-src-view` over a proper list.
// local
func xarT11SrcViewList(xs any, acc any) any {
	if (!pairp(xs)) {
		return xarRevAppend(acc, xs)
	} else {
		return xarT11SrcViewList(alTail(xs), alCons(xarT11SrcView(alHead(xs)), acc))
	}
}

// Source operator of a checked numeric helper name (`al-int-add` -> `+`), or `nil`.
// local
func xarT11HelperOp(nm string) any {
	if alTruthy(xarStrEq2(nm, "al-int-add", "al-num-add")) {
		return "+"
	} else if alTruthy(xarStrEq2(nm, "al-int-sub", "al-num-sub")) {
		return "-"
	} else if alTruthy(xarStrEq2(nm, "al-int-mul", "al-num-mul")) {
		return "*"
	} else if alEqual(nm, "al-num-from") {
		return "from"
	} else if alEqual(nm, "al-num-lt") {
		return "<"
	} else if alEqual(nm, "al-num-gt") {
		return ">"
	} else if alEqual(nm, "al-num-le") {
		return "<="
	} else if alEqual(nm, "al-num-ge") {
		return ">="
	} else {
		return nil
	}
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

// Skip a balanced S-expression body (starting with `depth >= 1` inside `(`) using native scanners.
// local
func xarFastSkipSexpr(src string, idx int64, n int64, depth int64) int64 {
	p := bytesSkipWs(src, idx)
	if (p >= n) {
		return n
	} else {
		cc := alAt(src, p)
		if (cc == 41) {
			if (depth <= 1) {
				return alWrap((p + 1))
			} else {
				return xarFastSkipSexpr(src, alWrap((p + 1)), n, alWrap((depth - 1)))
			}
		} else if (cc == 40) {
			return xarFastSkipSexpr(src, alWrap((p + 1)), n, alWrap((depth + 1)))
		} else if (cc == 59) {
			nl := bytesFindByte(src, alWrap((p + 1)), 10)
			if (nl < 0) {
				return n
			} else {
				return xarFastSkipSexpr(src, alWrap((nl + 1)), n, depth)
			}
		} else if (cc == 34) {
			return xarFastSkipSexpr(src, xarCsSkipStr(src, alWrap((p + 1)), n), n, depth)
		} else if (cc == 124) {
			return xarFastSkipSexpr(src, xarBarEnd(src, alWrap((p + 1)), n), n, depth)
		} else if ((cc == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			return xarFastSkipSexpr(src, alWrap((p + 2)), n, alWrap((depth + 1)))
		} else if ((cc == 39) || (cc == 96)) {
			return xarFastSkipSexpr(src, alWrap((p + 1)), n, depth)
		} else if (cc == 44) {
			step := func() any { if ((alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 64)) { return 2 }; return 1 }()
			return xarFastSkipSexpr(src, alWrap((p + step)), n, depth)
		} else {
			end := bytesScanAtom(src, alWrap((p + 1)))
			return xarFastSkipSexpr(
				src,
				func() any { if (end <= p) { return alWrap((p + 1)) }; return end }(),
				n,
				depth,
			)
		}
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
func xarHasVecLoop(x any) any {
	if pairp(x) {
		a := alHead(x)
		if (vecp(a) || (pairp(a) && alTruthy(xarHasVecLoop(a)))) {
			return true
		} else {
			return xarHasVecLoop(alTail(x))
		}
	} else if vecp(x) {
		return true
	} else {
		return nil
	}
}

// Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
// lower-casing error text.
func xarParseLisp(src string) XarParseRes {
	r := tryParseLisp(src)
	if alEq(alAt(r, 0), alSym("ok")) {
		ast := alAt(r, 1)
		return alCons(true, func() any { if ((stringFind(src, "#(", 0) < 0) || (!alTruthy(xarHasVecLoop(ast)))) { return ast }; return xarVl(ast) }())
	} else {
		return alCons(nil, xarLcFirst(alAt(r, 1)))
	}
}

// Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
// as bare identifiers.
func xarKwPy() map[any]any {
	return xarListToSet(
		[]any{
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
		},
	)
}

// Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers.
func xarKwJs() map[any]any {
	return xarListToSet(
		[]any{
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
		},
	)
}

// Reserved Rust keywords (including strict and reserved-for-future keywords).
func xarKwRust() map[any]any {
	return xarListToSet(
		[]any{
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
		},
	)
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
			return bytesConcat(reverse(xarCoreMFlush(s, seg, i, acc)))
		}
	} else {
		cc := alAt(s, i)
		if ((cc == 45) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 62)) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			tok := func() any { if alTruthy(camel) { return func() any { if (acc2 == nil) { return "to" }; return "To" }() }; return "_to_" }()
			return xarSanLoop(s, alWrap((i + 2)), n, alWrap((i + 2)), camel, camel, alCons(tok, acc2))
		} else if (cc == 45) {
			acc2 := xarCoreMFlush(s, seg, i, acc)
			if alTruthy(camel) {
				return xarSanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((i + 1)),
					camel,
					(!(acc2 == nil)),
					func() any { if (acc2 == nil) { return alCons("_", acc2) }; return acc2 }(),
				)
			} else {
				return xarSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), camel, nil, alCons("_", acc2))
			}
		} else if alTruthy(xarIsAlnumOrUnder(cc)) {
			if (alTruthy(capNext) && (cc >= 97) && (cc <= 122)) {
				acc2 := xarCoreMFlush(s, seg, i, acc)
				return xarSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), camel, nil, alCons(xarCapCc(cc), acc2))
			} else {
				return xarSanLoop(s, alWrap((i + 1)), n, seg, camel, nil, acc)
			}
		} else {
			acc2 := xarCoreMFlush(s, seg, i, acc)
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
		return xarLastSlashLoop(
			s,
			alWrap((i + 1)),
			n,
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Return the `mod/member` split index of a symbol name (its last `/`), or -1 for slash-free names and
// the division operators `/`, `fx/` and `f64/`.
// local
func xarCoreMSymSlash(raw any, n any) any {
	if (alEqual(raw, "/") ||
		alEqual(raw, "fx/") ||
		alEqual(raw, "f64/") ||
		(bytesFindByte(raw, 0, 47) < 0)) {
		return -1
	} else {
		return xarLastSlashLoop(raw, 0, n, -1)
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
		return xarMapList(
			segs,
			func(seg any) any {
				return xarSanitizeIdent(seg, lang, kw)
			},
		)
	} else {
		return xarAppendFast(
			reverse(acc),
			xarMapList(
				segs,
				func(seg any) any {
					return xarSanitizeIdent(seg, lang, kw)
				},
			),
		)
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
// (the keyword map built by xar-build-mangle carries "qm: <lowercase name>") and the whole symbol is not itself
// a top-level declaration or one of its helpers ("tl: <lowercase name>", e.g. accessor `|m/s-x|` of struct `|m/s|`).
// Any other name containing `/` (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized
// like every other special char, never turned into `a.b` / `a::b`. Without a mangling table the legacy rule applies.
func xarQualPrefixOk(raw any, pfx any, kw any) any {
	return ((!(alTruthy(xarTopSlashSymP(raw, kw)))) &&
		((!(alHas(kw, "qm-on"))) || alHas(kw, alCat("qm: ", stringDowncase(pfx)))))
}

// Test whether a whole symbol was marked as a top-level slash-bearing declaration (or a derived
// helper of one), so splitting it at the slash would resolve it to the wrong entity.
func xarTopSlashSymP(raw any, kw any) any {
	return ((!(kw == nil)) && alHas(kw, alCat("tl: ", stringDowncase(raw))))
}

// Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
// Lisp names.
func xarSanitizeIdentBase(raw any, lang any, kw any) any {
	if alEqual(raw, "_") {
		return "_"
	} else {
		n := alLen(raw)
		sl := xarCoreMSymSlash(raw, n)
		if ((sl > 0) && (alWrap((sl + 1)) < n) && alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw))) {
			pfx := alSub(raw, 0, sl)
			mem := alSub(raw, alWrap((sl + 1)), n)
			sep := func() any { if alEqual(lang, "rust") { return "::" }; return "." }()
			return alCat(xarFmtModPath(pfx, lang, kw), sep, xarSanitizeIdent(mem, lang, kw))
		} else {
			camel := xarIsCamel(lang)
			base := xarSanLoop(raw, 0, n, 0, camel, nil, nil)
			fixed := xarFixIdentHead(base, kw)
			if (alEqual(lang, "rust") && alEqual(fixed, "_")) {
				return "_wild"
			} else {
				return fixed
			}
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
		return xarModFlatSegsLoop(
			alTail(segs),
			lang,
			kw,
			alCons(xarSanitizeIdent(alHead(segs), lang, kw), acc),
		)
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

// Check whether a lowercased alias name collides with the root namespace segment of any inline module.
func xarInlineModRootP(alow any, stbl any) any {
	return ((!(stbl == nil)) && (!(alow == nil)) && alHas(stbl, alCat("__inline_mod_root_", alow)))
}

// Resolve a TypeScript qualified `alias/member` reference to its effective prefix (`alias` rename for
// disambiguated external ES imports, or full `a.b` namespace path when an inline alias collides with
// an inline module root).
func xarTsResolveAliasPfx(raw any, env any, stbl any) (any, any) {
	if ((env == nil) || (stbl == nil)) {
		return nil, nil
	} else {
		n := alLen(raw)
		sl := xarCoreMSymSlash(raw, n)
		if ((sl > 0) && (alWrap((sl + 1)) < n) && (!(alTruthy(xarTopSlashSymP(raw, xarEnvKw(env)))))) {
			pfx := stringDowncase(alSub(raw, 0, sl))
			mem := alSub(raw, alWrap((sl + 1)), n)
			al := xarEnvAliases(env)
			tsAl := func() any { if (al == nil) { return nil }; return alGet(al, alCat("__ts_alias_", pfx)) }()
			if (!(tsAl == nil)) {
				return tsAl, mem
			} else {
				tm := func() any { if (al == nil) { return nil }; return alGet(al, pfx) }()
				if ((!(tm == nil)) && alTruthy(xarInlineModP(tm, stbl)) && alTruthy(xarInlineModRootP(pfx, stbl))) {
					return xarFmtModPath(tm, "ts", xarEnvKw(env)), mem
				} else {
					return nil, nil
				}
			}
		} else {
			return nil, nil
		}
	}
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

// Check whether an inline module declares a given struct, type alias, or algebraic data type/variant.
func xarModHasTypeP(mlow any, syml any, stbl any) any {
	return ((!(stbl == nil)) && (!(mlow == nil)) && alHas(stbl, alCat("__mod_type_", mlow, "/", syml)))
}

// Return true when a raw type/variant name was declared directly at top level (never a module member).
func xarTopTypeP(raw any, stbl any) any {
	return ((!(stbl == nil)) && alHas(stbl, alCat("__top_type_", stringDowncase(raw))))
}

// Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
// bare member name.
func xarResolveModSym(raw any, isType any, env any, stbl any) (any, any) {
	if (stbl == nil) {
		return nil, nil
	} else {
		low := stringDowncase(raw)
		cm := xarEnvCurmod(env)
		if (alTruthy(isType) && alTruthy(xarModHasTypeP(cm, low, stbl))) {
			return cm, raw
		} else {
			n := alLen(raw)
			sl := xarCoreMSymSlash(raw, n)
			if ((sl > 0) && (alWrap((sl + 1)) < n)) {
				pfx := stringDowncase(alSub(raw, 0, sl))
				mem := alSub(raw, alWrap((sl + 1)), n)
				al := xarEnvAliases(env)
				tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
				if (alTruthy(xarInlineModP(tm, stbl)) &&
					(!(alTruthy(xarTopSlashSymP(raw, xarEnvKw(env))))) &&
					(!(alTruthy(isType) &&
						(!(alTruthy(xarModHasTypeP(tm, stringDowncase(mem), stbl)))) &&
						alTruthy(xarTopTypeP(raw, stbl))))) {
					return tm, mem
				} else {
					return nil, nil
				}
			} else {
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
}

// Return the collision-resolved `__pascal_<key>` base recorded by the pre-scan, or NAME's plain
// PascalCase spelling when the symbol table has no entry.
// local
func xarCoreMPascalBase(stbl any, key any, name any) any {
	hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", key)) }()
	if (hit == nil) {
		return xarPascalLoop(name, 0, alLen(name), true, nil)
	} else {
		return hit
	}
}

// Look up the PascalCase base the enclosing inline module declared for a type name, or nil outside a
// module or when the module declares no such type.
// local
func xarCoreMCurmodPascal(raw any, env any, stbl any) any {
	cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
	if ((!(cm == nil)) && (!(stbl == nil))) {
		return alGet(stbl, alCat("__pascal_", cm, "/", stringDowncase(raw)))
	} else {
		return nil
	}
}

// Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
// types in Py/JS and honoring module-local declaration casing and colliding TS namespace aliases.
func xarLookupPascalIn(raw any, env any, stbl any, kw any, lang any) any {
	if alTruthy(xarStrEq2(lang, "py", "js")) {
		tmod, mem := xarResolveModSym(raw, true, env, stbl)
		if (!(tmod == nil)) {
			mbase := xarCoreMPascalBase(stbl, alCat(tmod, "/", stringDowncase(mem)), mem)
			return xarFixIdentHead(alCat(xarModPascalPfx(tmod, kw), "__", mbase), kw)
		} else {
			return xarLookupPascal(raw, stbl, kw)
		}
	} else if alEqual(lang, "ts") {
		hitCm := xarCoreMCurmodPascal(raw, env, stbl)
		if (!(hitCm == nil)) {
			return xarFixIdentHead(hitCm, kw)
		} else if alTruthy(xarTopTypeP(raw, stbl)) {
			return xarLookupPascal(raw, stbl, kw)
		} else {
			tpfx, mem := xarTsResolveAliasPfx(raw, env, stbl)
			if (!(tpfx == nil)) {
				al := xarEnvAliases(env)
				sl := xarLastSlashLoop(raw, 0, alLen(raw), -1)
				pfxLow := stringDowncase(alSub(raw, 0, sl))
				tm := func() any { if (al == nil) { return nil }; return alGet(al, pfxLow) }()
				qlow := func() any { if (tm == nil) { return stringDowncase(mem) }; return alCat(tm, "/", stringDowncase(mem)) }()
				mbase := xarCoreMPascalBase(stbl, qlow, mem)
				return alCat(tpfx, ".", xarFixIdentHead(mbase, kw))
			} else {
				return xarLookupPascal(raw, stbl, kw)
			}
		}
	} else {
		hitCm := xarCoreMCurmodPascal(raw, env, stbl)
		if (!(hitCm == nil)) {
			return xarFixIdentHead(hitCm, kw)
		} else {
			return xarLookupPascal(raw, stbl, kw)
		}
	}
}

// Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
// `mod/Type` paths only when the prefix is a declared module/alias and the name is not a top-level bare type.
func xarLookupPascal(raw any, stbl any, kw any) any {
	n := alLen(raw)
	sl := xarCoreMSymSlash(raw, n)
	if ((sl > 0) &&
		(alWrap((sl + 1)) < n) &&
		alTruthy(xarQualPrefixOk(raw, alSub(raw, 0, sl), kw)) &&
		(!(alTruthy(xarTopTypeP(raw, stbl))))) {
		pfx := alSub(raw, 0, sl)
		mem := alSub(raw, alWrap((sl + 1)), n)
		lang := xarKwLangFromMap(kw)
		sep := func() any { if alEqual(lang, "rust") { return "::" }; return "." }()
		mbase := xarCoreMPascalBase(stbl, stringDowncase(raw), mem)
		return alCat(xarFmtModPath(pfx, lang, kw), sep, xarFixIdentHead(mbase, kw))
	} else {
		return xarFixIdentHead(xarCoreMPascalBase(stbl, stringDowncase(raw), raw), kw)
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
	nused := alPut(alPut(used, chosen, true), alCat("__xar_loc_", raw), true)
	return chosen, []any{nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)}
}

// Collect the `__xar_loc_*` shadow markers from a `used` map so a rebuilt body scope keeps knowing
// which raw names a binder masks.
func xarEnvLocMarksLoop(ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else if ((alLen(alHead(ks)) >= 10) && alEqual(alSub(alHead(ks), 0, 10), "__xar_loc_")) {
		return xarEnvLocMarksLoop(alTail(ks), alCons(alHead(ks), acc))
	} else {
		return xarEnvLocMarksLoop(alTail(ks), acc)
	}
}

// Return the `__xar_loc_*` marker keys of a `used` map.
func xarEnvLocMarks(used any) any {
	if (used == nil) {
		return nil
	} else {
		return xarEnvLocMarksLoop(mapKeys(used), nil)
	}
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

// Resolve a symbol reference through lexical renames and module scoping, optionally qualifying a
// bare Rust trait method with an unambiguous bound in scope.
func xarEnvLookupInOpt(raw any, env any, stbl any, lang any, qualBound bool) any {
	hit := alGet(xarEnvRmap(env), raw)
	if (alTruthy(hit) && (!(alEqual(lang, "rust") && alEqual(hit, "_")))) {
		return hit
	} else if alTruthy(xarStrEq2(lang, "py", "js")) {
		tmod, mem := xarResolveModSym(raw, nil, env, stbl)
		if (!(tmod == nil)) {
			kw := xarEnvKw(env)
			return xarFixIdentHead(alCat(xarModFlatPfx(tmod, lang, kw), "__", xarSanitizeIdent(mem, lang, kw)), kw)
		} else {
			return xarSanitizeIdent(raw, lang, xarEnvKw(env))
		}
	} else if alEqual(lang, "ts") {
		tpfx, mem := xarTsResolveAliasPfx(raw, env, stbl)
		if (!(tpfx == nil)) {
			kw := xarEnvKw(env)
			return alCat(tpfx, ".", xarSanitizeIdent(mem, "ts", kw))
		} else {
			kw := xarEnvKw(env)
			low := stringDowncase(raw)
			cm := xarEnvCurmod(env)
			uq := xarEnvUnqual(env)
			hasTr := ((!(stbl == nil)) && alHas(stbl, "__has_traits"))
			tm := func() any { if ((uq == nil) || (!alTruthy(hasTr))) { return nil }; return alGet(uq, low) }()
			cmTkey := func() any { if (alTruthy(hasTr) && (!(cm == nil))) { return xarMethodTrait(alCat(cm, "/", low), stbl) }; return nil }()
			cmExtFwd := alAnd(
				(!(cmTkey == nil)),
				func() any {
					return func() any {
						recs := xarTraitImplRecs(cmTkey, stbl)
						return ((!(recs == nil)) && (!(alEqual(xarImplRecMod(xarListLast(recs)), cm))))
					}()
				},
			)
			if ((!(tm == nil)) && alTruthy(xarInlineModP(tm, stbl))) {
				return alCat(xarFmtModPath(tm, "ts", kw), ".", xarSanitizeIdent(raw, "ts", kw))
			} else if alTruthy(cmExtFwd) {
				return alCat(xarFmtModPath(cm, "ts", kw), ".", xarSanitizeIdent(raw, "ts", kw))
			} else {
				return xarSanitizeIdent(raw, lang, kw)
			}
		}
	} else if alEqual(lang, "rust") {
		kw := xarEnvKw(env)
		id := xarSanitizeIdent(raw, lang, kw)
		tv := func() any { if alTruthy(qualBound) { return xarCurBoundTvIn(raw, env, stbl) }; return nil }()
		cm := xarEnvCurmod(env)
		if (!(tv == nil)) {
			return alCat(tv, "::", xarSanitizeIdent(xarKeyBase(raw), lang, kw))
		} else if alEqual(id, "_") {
			return "_wild"
		} else if ((!(cm == nil)) &&
			(!(stbl == nil)) &&
			alHas(stbl, "__has_traits") &&
			(bytesFindByte(raw, 0, 47) < 0) &&
			(!(alTruthy(xarModHasDefP(cm, stringDowncase(raw), stbl)))) &&
			alTruthy(func() any {
				tl, mlow := xarMethodTraitIn(raw, env, stbl)
				return alAnd(
					(!(tl == nil)),
					func() any {
						return alAnd((xarKeyMod(tl) == nil), func() any { return xarTraitOwnsMethodP(tl, mlow, stbl) })
					},
				)
			}())) {
			return alCat("crate::", id)
		} else {
			return id
		}
	} else {
		return xarSanitizeIdent(raw, lang, xarEnvKw(env))
	}
}

// Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS) or
// colliding TS namespace alias expansion, then base sanitization.
func xarEnvLookupIn(raw any, env any, stbl any, lang any) any {
	return xarEnvLookupInOpt(raw, env, stbl, lang, true)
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

// Exclude the reader's two distinguished constants from identifier mangling.
// local
func xarMangleSymbolP(x any) bool {
	return (symbolp(x) && (!(x == nil)) && (!(alEq(x, true))))
}

// Walk list spines directly, saving a continuation only for a compound child with remaining siblings.
// local
// !unique: seen: (!map any bool)
func xarCollectSyms(x any, stk []any, seen map[any]bool, acc XarStrList) XarStrList {
	if pairp(x) {
		head := alHead(x)
		tail := alTail(x)
		if (pairp(head) || vecp(head)) {
			return xarCollectSyms(
				head,
				func() any { if (tail == nil) { return stk }; return alCons(tail, stk) }(),
				seen,
				acc,
			)
		} else if (alTruthy(xarMangleSymbolP(head)) && (!(alHas(seen, head)))) {
			return xarCollectSyms(tail, stk, alPut(seen, head, true), alCons(alStr(head), acc))
		} else {
			return xarCollectSyms(tail, stk, seen, acc)
		}
	} else if vecp(x) {
		return xarCollectSyms(xarVecToList(x), stk, seen, acc)
	} else {
		found := alAnd(xarMangleSymbolP(x), func() any { return (!(alHas(seen, x))) })
		if (stk == nil) {
			return reverse(func() any { if alTruthy(found) { return alCons(alStr(x), acc) }; return acc }())
		} else if alTruthy(found) {
			return xarCollectSyms(alHead(stk), alTail(stk), alPut(seen, x, true), alCons(alStr(x), acc))
		} else {
			return xarCollectSyms(alHead(stk), alTail(stk), seen, acc)
		}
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

// Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
// emitted helpers.
func xarMangleReserved(lang string) map[any]any {
	return xarListToSet(xarHelperNames())
}

// Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
// name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
// the builtin that legitimately owns the name (not defined by the program) keeps it.
func xarInternalNames() XarStrSet {
	return xarListToSet(
		[]any{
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
			"AlienTruthy",
			"is_alien_truthy",
			"alien_truthy_always",
		},
	)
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
			return xarQualModsLoop(
				xarAppendFast(alTail(alTail(f)), rest),
				alPut(acc, alCat("qm: ", stringDowncase(alStr(alHead(alTail(f))))), true),
			)
		} else if alEq(alHead(f), alSym("import")) {
			hasAl, alias, _ho, _on := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
			a1 := alPut(acc, alCat("qm: ", stringDowncase(alStr(alHead(alTail(f))))), true)
			return xarQualModsLoop(
				rest,
				func() any { if (alTruthy(hasAl) && symbolp(alias)) { return alPut(a1, alCat("qm: ", stringDowncase(alStr(alias))), true) }; return a1 }(),
			)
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
			return xarMangleAssign2(
				alTail(names),
				lang,
				kw,
				bases,
				bmap,
				alPut(taken, b, raw),
				ov,
				func() any { if alTruthy(cacheable) { return alPut(scache, raw, b) }; return scache }(),
				udefs,
				inames,
			)
		} else {
			cand := xarMangleFresh(b, 2, taken, bases)
			return xarMangleAssign2(
				alTail(names),
				lang,
				kw,
				bases,
				bmap,
				alPut(taken, cand, raw),
				alPut(ov, alCat("mg: ", raw), cand),
				func() any { if alTruthy(cacheable) { return alPut(scache, raw, cand) }; return scache }(),
				udefs,
				inames,
			)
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

// Record one `tl:` mark for a slash-bearing top-level name, unless the module its prefix names
// defines that exact member itself, so genuine `module/member` references keep splitting.
func xarTopSlashMarkOne(nm any, stbl any, kw any) any {
	low := stringDowncase(nm)
	n := alLen(low)
	sl := xarLastSlashLoop(low, 0, n, -1)
	if ((sl > 0) &&
		(alWrap((sl + 1)) < n) &&
		(!(alTruthy(xarModHasDefP(alSub(low, 0, sl), alSub(low, alWrap((sl + 1)), n), stbl)))) &&
		(!(alTruthy(xarModHasTypeP(alSub(low, 0, sl), alSub(low, alWrap((sl + 1)), n), stbl))))) {
		return alPut(kw, alCat("tl: ", low), true)
	} else {
		return kw
	}
}

// Mark a top-level struct's field accessors and updaters (`X-field`, `X-with-field`) so they stay
// whole names when the struct's own name contains a slash.
func xarTopSlashFieldMarks(base any, fields any, stbl any, kw any) any {
	if (fields == nil) {
		return kw
	} else {
		f := stringDowncase(alStr(alHead(fields)))
		return xarTopSlashFieldMarks(
			base,
			alTail(fields),
			stbl,
			xarTopSlashMarkOne(
				alCat(base, "-with-", f),
				stbl,
				xarTopSlashMarkOne(alCat(base, "-", f), stbl, kw),
			),
		)
	}
}

// Walk the symbol table and mark every slash-bearing top-level declaration plus its derived
// `make-`/`-p`/field helpers, so `|m/s-x|` reads as an accessor of top-level `|m/s|`, not module `m`.
func xarTopSlashMarksLoop(ks any, stbl any, kw any) any {
	if (ks == nil) {
		return kw
	} else {
		k := alHead(ks)
		if ((alLen(k) > 11) &&
			alEqual(alSub(k, 0, 11), "__top_type_") &&
			(xarLastSlashLoop(k, 11, alLen(k), -1) > 0)) {
			base := alSub(k, 11, alLen(k))
			kw1 := xarTopSlashMarkOne(base, stbl, kw)
			kw2 := xarTopSlashMarkOne(alCat("make-", base), stbl, kw1)
			kw3 := xarTopSlashMarkOne(alCat(base, "-p"), stbl, kw2)
			return xarTopSlashMarksLoop(
				alTail(ks),
				stbl,
				xarTopSlashFieldMarks(base, alGet(stbl, base), stbl, kw3),
			)
		} else {
			return xarTopSlashMarksLoop(alTail(ks), stbl, kw)
		}
	}
}

// Seed a keyword table with the program's top-level slash-name marks before any identifier is
// sanitized, so mangling and rendering agree on which names are module-qualified.
func xarTopSlashMarks(stbl any, kw any) any {
	if (stbl == nil) {
		return kw
	} else {
		return xarTopSlashMarksLoop(mapKeys(stbl), stbl, kw)
	}
}

// Collect the raw `make-<struct>` constructor names the Rust backend synthesizes. They never appear as symbols in
// the source, so without them the mangling table is not injective over the names actually emitted: `(struct a-b ...)`
// beside `(struct a_b ...)`, or `(struct point ...)` beside a user `make_point` def, would collide on one `pub fn`.
func xarSynthCtorNames(stk any, seen any, acc any) any {
	if (stk == nil) {
		return reverse(acc)
	} else {
		f := alHead(stk)
		rest := alTail(stk)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarSynthCtorNames(rest, seen, acc)
		} else if (alEq(alHead(f), alSym("module")) && pairp(alTail(f))) {
			return xarSynthCtorNames(xarAppendFast(alTail(alTail(f)), rest), seen, acc)
		} else if ((alEq(alHead(f), alSym("struct")) || alEq(alHead(f), alSym("defstruct"))) && pairp(alTail(f))) {
			_ssym, sraw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
			nm := alCat("make-", sraw)
			if ((alLen(sraw) == 0) || alHas(seen, nm)) {
				return xarSynthCtorNames(rest, seen, acc)
			} else {
				return xarSynthCtorNames(rest, alPut(seen, nm, true), alCons(nm, acc))
			}
		} else {
			return xarSynthCtorNames(rest, seen, acc)
		}
	}
}

// Build the seen-set of already-collected program symbols so a synthesized constructor name is never mangled twice.
func xarNameSet(names XarStrList, acc XarStrSet) XarStrSet {
	if (names == nil) {
		return acc
	} else {
		return xarNameSet(alTail(names), alPut(acc, alHead(names), true))
	}
}

// Build the per-target keyword + injective-mangling table (`qm:`, `tl:`, `int:`, `mg:`, `out:`) for
// an entire parsed program.
func xarBuildMangle(forms any, lang string, stbl any) map[any]any {
	kw00 := alPut(xarKwMap(lang), "qm-on", true)
	kw0 := xarTopSlashMarks(stbl, xarMergeMap(kw00, xarQualModsLoop(forms, map[any]any{})))
	names0 := xarCollectSyms(forms, nil, map[any]any{}, nil)
	names := func() any { if alEqual(lang, "rust") { return xarAppendFast(names0, xarSynthCtorNames(forms, xarNameSet(names0, map[any]any{}), nil)) }; return names0 }()
	udefs := xarUserDefsLoop(forms, map[any]any{})
	inames := xarInternalNames()
	taken0 := xarMarkInternal(mapKeys(inames), xarMangleReserved(lang))
	kw1 := xarMangleMarksPfx(mapKeys(inames), "int: ", kw0)
	bases, bmap := xarMangleBasesAndMap(names, lang, kw0, map[any]any{}, map[any]any{})
	taken, ov, scache := xarMangleAssign2(
	names,
	lang,
	kw0,
	bases,
	bmap,
	taken0,
	map[any]any{},
	map[any]any{},
	udefs,
	inames,
)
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

// Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key,
// preserving slashes inside top-level bare symbols while stripping inline module prefixes.
func xarPascalUlow(k string, stbl map[any]any) string {
	low := alSub(k, 9, alLen(k))
	if alHas(stbl, alCat("__top_type_", low)) {
		return low
	} else {
		sl := bytesFindByte(low, 0, 47)
		if ((sl > 0) &&
			(alWrap((sl + 1)) < alLen(low)) &&
			alTruthy(xarInlineModP(alSub(low, 0, sl), stbl))) {
			return alSub(low, alWrap((sl + 1)), alLen(low))
		} else {
			return low
		}
	}
}

// Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
// collisions.
func xarPascalCollect(ks XarStrList, stbl map[any]any, bases map[any]any, order XarStrList) (any, any) {
	if (ks == nil) {
		return bases, reverse(order)
	} else {
		k := alHead(ks)
		if (alTruthy(xarPascalKeyP(k)) && (!(alHas(bases, alCat("low: ", xarPascalUlow(k, stbl)))))) {
			ul := xarPascalUlow(k, stbl)
			return xarPascalCollect(
				alTail(ks),
				stbl,
				alPut(alPut(bases, alCat("low: ", ul), alGet(stbl, k)), alCat("all: ", alGet(stbl, k)), true),
				alCons(ul, order),
			)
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
		hit := func() any { if alTruthy(xarPascalKeyP(k)) { return alGet(final, xarPascalUlow(k, stbl)) }; return nil }()
		return xarPascalApply(
			alTail(ks),
			func() any { if (hit == nil) { return stbl }; return alPut(stbl, k, hit) }(),
			final,
		)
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

// Lowercased parameter name of one generic header element: a bare type parameter, or the head of a
// Wave-T9C constrained group `(a Ord Show)`.
func xarTparamEltName(x any) string {
	if (pairp(x) && symbolp(alHead(x))) {
		return stringDowncase(alStr(alHead(x)))
	} else {
		return stringDowncase(alStr(x))
	}
}

// Collect the raw (case-preserving) names of a proper symbol list, used for Wave-T9C constraint
// names so targets can render `A: Ord` with the declaration's own spelling.
func xarSymRawStrs(xs any, acc XarStrList) XarStrList {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarSymRawStrs(alTail(xs), alCons(alStr(alHead(xs)), acc))
	} else {
		return reverse(acc)
	}
}

// Constraint names declared on one generic header element, in source order, empty for an
// unconstrained parameter.
func xarTparamEltConstraints(x any) XarStrList {
	if (pairp(x) && alTruthy(xarProperListP(x)) && symbolp(alHead(x))) {
		return xarSymRawStrs(alTail(x), nil)
	} else {
		panic("non-exhaustive")
	}
}

// Extract lowercased generic type parameter names from a parameterized type header, accepting the
// Wave-T9C constrained form `(a Ord)` beside a bare `a`.
func xarTparamStrs(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarTparamStrs(alTail(xs), alCons(xarTparamEltName(alHead(xs)), acc))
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
	return (alTruthy(xarProperListP(xs)) &&
		alTruthy(xarAllP(
			xs,
			func(x any) any {
				return symbolp(x)
			},
		)))
}

// Recognize a Wave-T9C constrained generic header element `(a Ord Show)`: a type-parameter symbol
// followed by at least one trait-constraint name.
func xarTparamConstrainedP(x any) bool {
	return (pairp(x) &&
		alTruthy(xarProperListP(x)) &&
		symbolp(alHead(x)) &&
		(!(alHead(x) == nil)) &&
		(!(alEq(alHead(x), true))) &&
		pairp(alTail(x)) &&
		alTruthy(xarAllSymsP(alTail(x))))
}

// Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)`
// list whose parameters are bare symbols or Wave-T9C constrained groups.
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
											return alAnd(
												(!(alEq(alHead(hdr), true))),
												func() any {
													return xarAllP(
														alTail(hdr),
														func(x any) any {
															return alOr(symbolp(x), func() any { return xarTparamConstrainedP(x) })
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

// Build the `lowercased parameter -> constraint names` map of a generic header tail, the single
// source every target renderer reads Wave-T9C bounds from.
func xarHdrConstraintsLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		cs := xarTparamEltConstraints(alHead(xs))
		return xarHdrConstraintsLoop(
			alTail(xs),
			func() any { if (cs == nil) { return acc }; return alPut(acc, xarTparamEltName(alHead(xs)), cs) }(),
		)
	} else {
		return acc
	}
}

// Constraint map of a `def` header (empty when the declaration constrains nothing).
func xarHdrConstraints(hdr any) any {
	if (pairp(hdr) && symbolp(alHead(hdr))) {
		return xarHdrConstraintsLoop(alTail(hdr), map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Constraint-name lists aligned with a declaration's value type parameters, so bound rendering
// walks parameters and bounds in lockstep.
func xarTparamBounds(tps any, cmap any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		return xarTparamBounds(alTail(tps), cmap, alCons(alMapGetOr(cmap, alHead(tps), nil), acc))
	}
}

// True when at least one of a declaration's type parameters carries a Wave-T9C constraint.
func xarAnyBoundsP(bounds any) bool {
	if (bounds == nil) {
		return nil
	} else if (!(alHead(bounds) == nil)) {
		return true
	} else {
		return xarAnyBoundsP(alTail(bounds))
	}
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

// Check whether a string already appears in a string list.
func xarStrInListP(s string, xs XarStrList) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), s) {
		return true
	} else {
		return xarStrInListP(s, alTail(xs))
	}
}

// Index one parameter's constraints by canonical trait key, preserving every parameter that carries
// the same trait in declaration order so multi-parameter Rust call sites can pick the matching bound.
func xarBoundsAddTraits(cs any, tvname string, env any, stbl any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		return xarBoundsAddTraits(
			alTail(cs),
			tvname,
			env,
			stbl,
			func() any {
				k := xarResolveTraitKeyEnv(alHead(cs), env, stbl)
				prev := alMapGetOr(acc, k, nil)
				if alTruthy(xarStrInListP(tvname, prev)) {
					return acc
				} else {
					return alPut(acc, k, xarAppendFast(prev, []any{tvname}))
				}
			}(),
		)
	}
}

// Walk a declaration's parameters and constraint lists in lockstep, building `trait-key -> rendered
// parameter list`.
func xarStblBoundsMap(tps any, bounds any, tpset any, env any, stbl any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		tv := alMapGetOr(tpset, alHead(tps), alHead(tps))
		cs := func() any { if (bounds == nil) { return nil }; return alHead(bounds) }()
		return xarStblBoundsMap(
			alTail(tps),
			func() any { if (bounds == nil) { return nil }; return alTail(bounds) }(),
			tpset,
			env,
			stbl,
			func() any { if (cs == nil) { return acc }; return xarBoundsAddTraits(cs, tv, env, stbl, acc) }(),
		)
	}
}

// Attach the enclosing declaration's Wave-T9C bounds to a symbol-table copy, resolving each trait
// name in `env` so Rust call sites qualify module-scoped trait methods as `A::m(..)` too.
func xarStblWithBoundsIn(stbl any, env any, tps any, bounds any, tpset any) any {
	m := xarStblBoundsMap(tps, bounds, tpset, env, stbl, map[any]any{})
	if (alLen(mapKeys(m)) == 0) {
		return stbl
	} else {
		return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__cur_bounds", m)
	}
}

// Attach top-level Wave-T9C bounds to a symbol-table copy when no module scope is active.
func xarStblWithBounds(stbl any, tps any, bounds any, tpset any) any {
	return xarStblWithBoundsIn(stbl, nil, tps, bounds, tpset)
}

// All rendered type parameters in scope whose bound declares a trait method resolved in `env`, in declaration order.
func xarCurBoundTvsIn(raw string, env any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		bm := alGet(stbl, "__cur_bounds")
		if (bm == nil) {
			return nil
		} else {
			tl, _mlow := xarMethodTraitIn(raw, env, stbl)
			if (tl == nil) {
				return nil
			} else {
				return alGet(bm, tl)
			}
		}
	}
}

// All rendered type parameters in scope whose bound declares a bare trait method, in declaration order.
func xarCurBoundTvs(mlow string, stbl any) any {
	return xarCurBoundTvsIn(mlow, nil, stbl)
}

// Unambiguous rendered type parameter whose bound declares a trait method resolved in `env`, or `nil`.
func xarCurBoundTvIn(raw string, env any, stbl any) any {
	tvs := xarCurBoundTvsIn(raw, env, stbl)
	if (pairp(tvs) && (alTail(tvs) == nil)) {
		return alHead(tvs)
	} else {
		return nil
	}
}

// Unambiguous rendered type parameter whose bound declares a bare trait method, or `nil`.
func xarCurBoundTv(mlow string, stbl any) any {
	return xarCurBoundTvIn(mlow, nil, stbl)
}

// Record typed parameter raw type expressions into `acc`, clearing untyped names so shadowing stays
// accurate when Rust resolves trait dispatch arguments.
func xarStblPutParamTysLoop(params any, acc any) any {
	if (!pairp(params)) {
		return acc
	} else if (symbolp(alHead(params)) && alEqual(stringDowncase(alStr(alHead(params))), "&rest")) {
		return xarStblPutParamTysLoop(alTail(params), acc)
	} else {
		psym, hasTy, ty, _hp, _pr := xarSplitTypedParam(alHead(params))
		k := stringDowncase(alStr(psym))
		return xarStblPutParamTysLoop(
			alTail(params),
			func() any { if alTruthy(hasTy) { return alPut(acc, k, ty) }; return alPut(acc, k, nil) }(),
		)
	}
}

// Attach the enclosing function's parameter type expressions to `stbl` for Rust trait-call dispatch
// and non-Clone function-argument handling.
func xarStblWithParamTys(stbl any, params any) any {
	prev := func() any { if (stbl == nil) { return map[any]any{} }; return alMapGetOr(stbl, "__cur_var_tys", map[any]any{}) }()
	return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__cur_var_tys", xarStblPutParamTysLoop(params, prev))
}

// Check whether a raw Alien type expression is a `(fn ...)` / `(function ...)` type (ignoring `!`).
func xarTyIsFnP(ty any) bool {
	return (pairp(ty) &&
		symbolp(alHead(ty)) &&
		alTruthy(func() any {
			_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
			return xarStrEq2(hn, "fn", "function")
		}()))
}

// Extract the compile-time length of a sized vector type (`(f64-vec N)`, `(vec T N)`, `(pvec T N)`),
// or `-1` when the type is not length-indexed.
func xarTySizedLen(ty any) int64 {
	if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		if alTruthy(xarPrimVecHeadP(hn)) {
			return xarPrimVecLen(alTail(ty))
		} else if (alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			return xarVecTailLen(alTail(ty))
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// Last element of a non-empty proper list, used to inspect the tail value of a `progn` expression.
func xarListLast(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if (!pairp(alTail(xs))) {
		return alHead(xs)
	} else {
		return xarListLast(alTail(xs))
	}
}

// Best-effort inference of a call argument's raw Alien type expression from literals, tracked
// parameter/local types, container indexing, primitive ops, and simple conditionals.
func xarInferArgTy(arg any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else if f64p(arg) {
		return alSym("f64")
	} else if numberp(arg) {
		return alSym("i64")
	} else if stringp(arg) {
		return alSym("str")
	} else if alEq(arg, true) {
		return alSym("bool")
	} else if (symbolp(arg) && (!(arg == nil))) {
		vt := alGet(stbl, "__cur_var_tys")
		if (vt == nil) {
			return nil
		} else {
			return alGet(vt, stringDowncase(alStr(arg)))
		}
	} else if (pairp(arg) && symbolp(alHead(arg))) {
		hn := stringDowncase(alStr(alHead(arg)))
		args := alTail(arg)
		if ((alEqual(hn, "at") ||
				alEqual(hn, "vec-ref") ||
				alEqual(hn, "pvec-ref") ||
				alEqual(hn, "vec-get-or") ||
				alEqual(hn, "pvec-get-or") ||
				alEqual(hn, "car") ||
				alEqual(hn, "list-head-or")) &&
			pairp(args)) {
			cty := xarInferArgTy(alHead(args), stbl)
			if (pairp(cty) && symbolp(alHead(cty)) && pairp(alTail(cty))) {
				_isb, chn := xarStripBang(stringDowncase(alStr(alHead(cty))))
				if (alEqual(chn, "vec") || alEqual(chn, "pvec") || alEqual(chn, "list")) {
					return alHead(alTail(cty))
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if (alEqual(hn, "if") && pairp(args) && pairp(alTail(args))) {
			t1 := xarInferArgTy(alHead(alTail(args)), stbl)
			if (!(t1 == nil)) {
				return t1
			} else if pairp(alTail(alTail(args))) {
				return xarInferArgTy(alHead(alTail(alTail(args))), stbl)
			} else {
				return nil
			}
		} else if (alEqual(hn, "progn") && pairp(args)) {
			return xarInferArgTy(xarListLast(args), stbl)
		} else if (alEqual(hn, "fx+") ||
			alEqual(hn, "fx-") ||
			alEqual(hn, "fx*") ||
			alEqual(hn, "fx/") ||
			alEqual(hn, "fxmod") ||
			alEqual(hn, "fxand") ||
			alEqual(hn, "fxor") ||
			alEqual(hn, "fxxor") ||
			alEqual(hn, "fxshl") ||
			alEqual(hn, "fxshr") ||
			alEqual(hn, "+") ||
			alEqual(hn, "-") ||
			alEqual(hn, "*") ||
			alEqual(hn, "/") ||
			alEqual(hn, "mod") ||
			alEqual(hn, "len") ||
			alEqual(hn, "str-len") ||
			alEqual(hn, "vec-len") ||
			alEqual(hn, "pvec-len") ||
			alEqual(hn, "int")) {
			return alSym("i64")
		} else if (alEqual(hn, "f64+") ||
			alEqual(hn, "f64-") ||
			alEqual(hn, "f64*") ||
			alEqual(hn, "f64/") ||
			alEqual(hn, "f64-sqrt") ||
			alEqual(hn, "f64")) {
			return alSym("f64")
		} else if (alEqual(hn, "cat") ||
			alEqual(hn, "str") ||
			alEqual(hn, "sub") ||
			alEqual(hn, "string-append") ||
			alEqual(hn, "substring")) {
			return alSym("str")
		} else if (alEqual(hn, "not") ||
			alEqual(hn, "=") ||
			alEqual(hn, "<") ||
			alEqual(hn, ">") ||
			alEqual(hn, "<=") ||
			alEqual(hn, ">=") ||
			alEqual(hn, "fx=") ||
			alEqual(hn, "fx<") ||
			alEqual(hn, "fx>") ||
			alEqual(hn, "fx<=") ||
			alEqual(hn, "fx>=") ||
			alEqual(hn, "f64=") ||
			alEqual(hn, "f64<") ||
			alEqual(hn, "f64>") ||
			alEqual(hn, "equal") ||
			alEqual(hn, "eq") ||
			alEqual(hn, "null")) {
			return alSym("bool")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Update `__cur_var_tys` for parallel `let`/`par-let` bindings so local aliases propagate type
// parameters and shadowed names never leak outer types.
func xarStblLetTysLoop(bnds any, outerStbl any, acc any) any {
	if (!pairp(bnds)) {
		return acc
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		ity := func() any { if alTruthy(hasTy) { return ty }; return xarInferArgTy(rhs, outerStbl) }()
		return xarStblLetTysLoop(alTail(bnds), outerStbl, alPut(acc, stringDowncase(alStr(sym)), ity))
	}
}

// Update `__cur_var_tys` sequentially for `let*` bindings.
func xarStblLetstarTysLoop(bnds any, stbl any) any {
	if (!pairp(bnds)) {
		return stbl
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		ity := func() any { if alTruthy(hasTy) { return ty }; return xarInferArgTy(rhs, stbl) }()
		vt := alMapGetOr(stbl, "__cur_var_tys", map[any]any{})
		st2 := alPut(stbl, "__cur_var_tys", alPut(vt, stringDowncase(alStr(sym)), ity))
		return xarStblLetstarTysLoop(alTail(bnds), st2)
	}
}

// Return an updated `stbl` carrying `let`/`par-let`/`let*` binding types when Rust trait bounds or
// trait declarations are active, leaving `stbl` untouched otherwise.
func xarStblLetTys(stbl any, bnds any, isStar bool, lang string) any {
	if (alEqual(lang, "rust") &&
		(!(stbl == nil)) &&
		(alHas(stbl, "__cur_bounds") || alHas(stbl, "__has_traits"))) {
		if alTruthy(isStar) {
			return xarStblLetstarTysLoop(bnds, stbl)
		} else {
			vt := alMapGetOr(stbl, "__cur_var_tys", map[any]any{})
			return alPut(stbl, "__cur_var_tys", xarStblLetTysLoop(bnds, stbl, vt))
		}
	} else {
		return stbl
	}
}

// Return an updated `stbl` recording lambda parameter types when Rust trait bounds or traits are active.
func xarStblLambdaTys(stbl any, params any, lang string) any {
	if (alEqual(lang, "rust") &&
		(!(stbl == nil)) &&
		(alHas(stbl, "__cur_bounds") || alHas(stbl, "__has_traits"))) {
		return xarStblWithParamTys(stbl, params)
	} else {
		return stbl
	}
}

// Update `__cur_var_tys` for `mv-let`/`bind` binders: declared binder types win, then element types
// inferred from a direct `(values ...)` (or single-value) producer, else `nil` to clear shadowed outer types.
func xarStblMvletTysLoop(vars any, vals any, outerStbl any, acc any) any {
	if (!pairp(vars)) {
		return acc
	} else {
		sym, hasTy, ty := xarSplitLetLhs(alHead(vars))
		hasV := pairp(vals)
		ity := func() any {
			if alTruthy(hasTy) {
				return ty
			} else if alTruthy(hasV) {
				return xarInferArgTy(alHead(vals), outerStbl)
			} else {
				return nil
			}
		}()
		acc2 := func() any { if (symbolp(sym) && (!(alEqual(alStr(sym), "_")))) { return alPut(acc, stringDowncase(alStr(sym)), ity) }; return acc }()
		return xarStblMvletTysLoop(
			alTail(vars),
			func() any { if alTruthy(hasV) { return alTail(vals) }; return nil }(),
			outerStbl,
			acc2,
		)
	}
}

// Return an updated `stbl` recording `mv-let`/`bind` binder types when Rust trait bounds or traits are active.
func xarStblMvletTys(stbl any, vars any, prod any, lang string) any {
	if (alEqual(lang, "rust") &&
		(!(stbl == nil)) &&
		(alHas(stbl, "__cur_bounds") || alHas(stbl, "__has_traits")) &&
		alTruthy(xarProperListP(vars))) {
		vals := func() any {
			if (pairp(prod) && symbolp(alHead(prod)) && alEqual(stringDowncase(alStr(alHead(prod))), "values")) {
				return alTail(prod)
			} else if (pairp(vars) && (alTail(vars) == nil)) {
				return []any{prod}
			} else {
				return nil
			}
		}()
		vt := alMapGetOr(stbl, "__cur_var_tys", map[any]any{})
		return alPut(stbl, "__cur_var_tys", xarStblMvletTysLoop(vars, vals, stbl, vt))
	} else {
		return stbl
	}
}

// Propagate struct/ADT field types into constructor sub-patterns and clear/retype shadowed match binders.
func xarStblPatTysFields(args any, ftys any, env any, stbl any, vt any) any {
	if (!pairp(args)) {
		return vt
	} else {
		ft := func() any { if pairp(ftys) { return alHead(ftys) }; return nil }()
		frem := func() any { if pairp(ftys) { return alTail(ftys) }; return nil }()
		return xarStblPatTysFields(
			alTail(args),
			frem,
			env,
			stbl,
			xarStblPatTysLoop(alHead(args), ft, env, stbl, vt),
		)
	}
}

// Apply `xar-stbl-pat-tys-loop` across every branch of an `(or ...)` pattern.
func xarStblPatTysOr(alts any, hint any, env any, stbl any, vt any) any {
	if (!pairp(alts)) {
		return vt
	} else {
		return xarStblPatTysOr(
			alTail(alts),
			hint,
			env,
			stbl,
			xarStblPatTysLoop(alHead(alts), hint, env, stbl, vt),
		)
	}
}

// Record every symbol bound by `pat` in `vt`, using `hint` or resolved struct/ADT field types so shadowed
// names never retain an outer type-parameter binding inside match guards or bodies.
func xarStblPatTysLoop(pat any, hint any, env any, stbl any, vt any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
		return vt
	} else if symbolp(pat) {
		nm := alStr(pat)
		if (alEqual(nm, "_") ||
			alEqual(nm, "nil") ||
			alEqual(nm, "t") ||
			alTruthy(xarAdtZeroFieldInP(pat, env, stbl))) {
			return vt
		} else {
			return alPut(vt, stringDowncase(nm), hint)
		}
	} else if (!pairp(pat)) {
		return vt
	} else if (symbolp(alHead(pat)) &&
		(alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit")))) {
		return vt
	} else if symbolp(alHead(pat)) {
		hn := alStr(alHead(pat))
		args := alTail(pat)
		if alEqual(hn, "or") {
			return xarStblPatTysOr(args, hint, env, stbl, vt)
		} else {
			ftys := xarStblGetFieldTysIn(hn, env, stbl)
			return xarStblPatTysFields(args, ftys, env, stbl, vt)
		}
	} else {
		return vt
	}
}

// Clear the transient match-scrutinee type hint on `stbl` before descending into an inner arm or `recv-match`.
func xarStblClearMatchScrut(stbl any) any {
	if ((!(stbl == nil)) && alHas(stbl, "__cur_match_scrut_ty")) {
		return alPut(stbl, "__cur_match_scrut_ty", nil)
	} else {
		return stbl
	}
}

// Return an updated `stbl` carrying pattern binder types for a `match`/`recv-match` arm when Rust trait
// bounds or traits are active.
func xarStblPatTys(stbl any, pat any, env any, lang string) any {
	if (alEqual(lang, "rust") &&
		(!(stbl == nil)) &&
		(alHas(stbl, "__cur_bounds") || alHas(stbl, "__has_traits"))) {
		hint := alGet(stbl, "__cur_match_scrut_ty")
		vt := alMapGetOr(stbl, "__cur_var_tys", map[any]any{})
		st2 := alPut(stbl, "__cur_var_tys", xarStblPatTysLoop(pat, hint, env, stbl, vt))
		return xarStblClearMatchScrut(st2)
	} else {
		return stbl
	}
}

// Collect all parameter indices of a trait method whose declared type is the trait's type variable.
func xarTraitDispatchIdxsLoop(params any, tyvar string, i int64, acc any) any {
	if (!pairp(params)) {
		return reverse(acc)
	} else {
		_ps, hasTy, ty := xarSplitTypedItem(alHead(params))
		return xarTraitDispatchIdxsLoop(
			alTail(params),
			tyvar,
			alWrap((i + 1)),
			func() any { if (alTruthy(hasTy) && symbolp(ty) && alEqual(stringDowncase(alStr(ty)), tyvar)) { return alCons(i, acc) }; return acc }(),
		)
	}
}

// All parameter indices of trait method `mlow` declared with the trait's implementing type variable.
func xarTraitDispatchIdxs(mlow string, tf any) any {
	if (tf == nil) {
		return []any{0}
	} else {
		_tr, tyvar := xarTraitHdr(tf)
		decls := xarFilter(
			xarTraitMethods(tf),
			func(d any) any {
				return alEqual(stringDowncase(alStr(alHead(d))), mlow)
			},
		)
		if ((decls == nil) || alEqual(tyvar, "")) {
			return nil
		} else {
			return xarTraitDispatchIdxsLoop(alHead(alTail(alHead(decls))), tyvar, 0, nil)
		}
	}
}

// Resolve an inferred raw type expression to a matching rendered type parameter in `tvs`, or `nil`.
func xarTyMatchBoundTv(aty any, tpset any, tvs XarStrList) any {
	if (symbolp(aty) && (!(tpset == nil))) {
		_isb, nm := xarStripBang(stringDowncase(alStr(aty)))
		tv := alGet(tpset, nm)
		if (stringp(tv) && alTruthy(xarStrInListP(tv, tvs))) {
			return tv
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Pick the qualifying Rust type parameter by checking the trait method's dispatch argument indices.
func xarRustPickTvFromIdxs(idxs any, args any, nargs int64, tpset any, tvs XarStrList, stbl any) any {
	if (idxs == nil) {
		return nil
	} else {
		idx := alHead(idxs)
		if ((idx >= 0) && (idx < nargs)) {
			hit := xarTyMatchBoundTv(xarInferArgTy(nth(idx, args), stbl), tpset, tvs)
			if (!(hit == nil)) {
				return hit
			} else {
				return xarRustPickTvFromIdxs(alTail(idxs), args, nargs, tpset, tvs, stbl)
			}
		} else {
			return xarRustPickTvFromIdxs(alTail(idxs), args, nargs, tpset, tvs, stbl)
		}
	}
}

// Fallback scan across all call arguments when no trait dispatch index matched.
func xarRustPickTvFromArgs(args any, tpset any, tvs XarStrList, stbl any) any {
	if (!pairp(args)) {
		return nil
	} else {
		hit := xarTyMatchBoundTv(xarInferArgTy(alHead(args), stbl), tpset, tvs)
		if (!(hit == nil)) {
			return hit
		} else {
			return xarRustPickTvFromArgs(alTail(args), tpset, tvs, stbl)
		}
	}
}

// True when a call argument is a concrete literal or carries a known non-type-parameter type.
func xarRustArgIsConcreteP(arg any, tpset any, stbl any) bool {
	if (numberp(arg) || f64p(arg) || stringp(arg) || (arg == nil) || alEq(arg, true)) {
		return true
	} else {
		aty := xarInferArgTy(arg, stbl)
		if (aty == nil) {
			return nil
		} else if symbolp(aty) {
			_isb, nm := xarStripBang(stringDowncase(alStr(aty)))
			return ((tpset == nil) || (!(alHas(tpset, nm))))
		} else {
			return true
		}
	}
}

// True when any trait-dispatch argument at indices `idxs` is concrete rather than a type parameter.
func xarRustAnyIdxConcreteP(idxs any, args any, nargs int64, tpset any, stbl any) bool {
	if (idxs == nil) {
		return nil
	} else {
		idx := alHead(idxs)
		if ((idx >= 0) && (idx < nargs) && alTruthy(xarRustArgIsConcreteP(nth(idx, args), tpset, stbl))) {
			return true
		} else {
			return xarRustAnyIdxConcreteP(alTail(idxs), args, nargs, tpset, stbl)
		}
	}
}

// Pick the Rust type parameter (`A`, `B`, ...) that qualifies a trait-method call site resolved in `env`
// from its actual dispatch arguments, or `nil` when the call should stay unqualified.
func xarRustCallBoundTvIn(raw string, args any, env any, stbl any) any {
	tvs := xarCurBoundTvsIn(raw, env, stbl)
	if (tvs == nil) {
		return nil
	} else {
		tl, mlow := xarMethodTraitIn(raw, env, stbl)
		tpset := xarEffTpset(nil, stbl)
		tf := func() any { if (tl == nil) { return nil }; return xarTraitFormOf(tl, stbl) }()
		idxs := xarTraitDispatchIdxs(mlow, tf)
		nargs := xarProperListLen(args)
		hit := xarRustPickTvFromIdxs(idxs, args, nargs, tpset, tvs, stbl)
		if (!(hit == nil)) {
			return hit
		} else if (alTail(tvs) == nil) {
			if alTruthy(xarRustAnyIdxConcreteP(idxs, args, nargs, tpset, stbl)) {
				return nil
			} else {
				return alHead(tvs)
			}
		} else {
			return xarRustPickTvFromArgs(args, tpset, tvs, stbl)
		}
	}
}

// Pick the Rust type parameter qualifying a bare trait-method call site without module context.
func xarRustCallBoundTv(raw string, args any, stbl any) any {
	return xarRustCallBoundTvIn(raw, args, nil, stbl)
}

// Prepare arguments for a Rust bound-qualified trait call: borrow `(fn ...)`-typed identifiers with
// `&` (since `impl Fn` is not `Clone` and `&F` implements `Fn`), and `.clone()` other identifiers.
func xarRustCloneBoundArgsTyped(rawArgs any, vals any, stbl any, acc XarStrList) XarStrList {
	if (vals == nil) {
		return reverse(acc)
	} else {
		v := alHead(vals)
		hasRaw := pairp(rawArgs)
		r := func() any { if alTruthy(hasRaw) { return alHead(rawArgs) }; return nil }()
		rrem := func() any { if alTruthy(hasRaw) { return alTail(rawArgs) }; return nil }()
		out := func() any { if alTruthy(xarIdentLikeP(v)) { return func() any { if (alTruthy(hasRaw) && alTruthy(xarTyIsFnP(xarInferArgTy(r, stbl)))) { return alCat("&", v) }; return alCat(v, ".clone()") }() }; return v }()
		return xarRustCloneBoundArgsTyped(rrem, alTail(vals), stbl, alCons(out, acc))
	}
}

// Convert concrete `str` arguments to owned `String` (`.to_string()`) on unqualified Rust trait-method
// forwarder calls, matching `impl Trait for String` when Alien string literals or locals render as `&str`.
func xarRustCoerceTraitStrArgs(rawArgs any, vals any, stbl any, acc XarStrList) XarStrList {
	if (vals == nil) {
		return reverse(acc)
	} else {
		v := alHead(vals)
		hasRaw := pairp(rawArgs)
		r := func() any { if alTruthy(hasRaw) { return alHead(rawArgs) }; return nil }()
		rrem := func() any { if alTruthy(hasRaw) { return alTail(rawArgs) }; return nil }()
		out := func() any { if (alTruthy(hasRaw) && alEq(xarInferArgTy(r, stbl), alSym("str"))) { return alCat(xarWrapRecv(v), ".to_string()") }; return v }()
		return xarRustCoerceTraitStrArgs(rrem, alTail(vals), stbl, alCons(out, acc))
	}
}

// Attach the enclosing function's declared `!e` effect-variable set to an immutable symbol table copy, so a type
// application on an imported or otherwise unresolved constructor (`(ExtRouter !e)`) still erases its effect
// argument instead of leaking an undeclared target type parameter.
func xarStblWithEvset(stbl any, evset any) any {
	if (evset == nil) {
		return stbl
	} else {
		return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__cur_evset", evset)
	}
}

// Attach the enclosing declaration's value type-parameter set and `!e` effect-variable set to `stbl`.
func xarStblWithHdrParams(stbl any, tpset any, tparams any) any {
	_vtps, evars := xarPartitionTparams(tparams)
	evset := func() any { if (evars == nil) { return nil }; return xarTparamStrsToSet(evars, map[any]any{}) }()
	return xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset)
}

// Resolve the enclosing function's effect-variable set from the symbol table's scoped slot.
func xarCurEvset(stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		return alGet(stbl, "__cur_evset")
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

// Return true if a lowercased generic header parameter is a `!`-prefixed effect variable (e.g. `!e`).
func xarEffVarStrP(s string) bool {
	return ((alLen(s) > 1) && (alAt(s, 0) == 33))
}

// Tail-recursively partition generic header parameters into value type parameters and `!`-prefixed effect variables.
func xarPartitionTparamsLoop(tps any, accT any, accE any) (any, any) {
	if (tps == nil) {
		return reverse(accT), reverse(accE)
	} else {
		tp := alHead(tps)
		if alTruthy(xarEffVarStrP(tp)) {
			return xarPartitionTparamsLoop(alTail(tps), accT, alCons(tp, accE))
		} else {
			return xarPartitionTparamsLoop(alTail(tps), alCons(tp, accT), accE)
		}
	}
}

// Split a generic header parameter list into `(values value-tparams effect-vars)` preserving declaration order.
func xarPartitionTparams(tps any) any {
	return xarPartitionTparamsLoop(tps, nil, nil)
}

// Value (non-effect) parameters of a declared type header, the arity a target type application carries.
func xarValueTparams(tps any) any {
	vtps, _evs := xarPartitionTparams(tps)
	return vtps
}

// Recognize a `(trait (Ord a) (m (params) -> R) ...)` declaration, the Wave-T9C trait form whose
// header names the trait and its single implementing type variable.
func xarTraitFormP(f any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(alStr(alHead(f)), "trait") &&
		(xarProperListLen(f) >= 2) &&
		(symbolp(alHead(alTail(f))) ||
			(pairp(alHead(alTail(f))) &&
				alTruthy(xarProperListP(alHead(alTail(f)))) &&
				symbolp(alHead(alHead(alTail(f)))))))
}

// Split a trait header into `(values raw-name tyvar-low)`, where the type variable is `""` for the
// bare `(trait Name ...)` spelling.
func xarTraitHdr(f any) (any, any) {
	h := alHead(alTail(f))
	if symbolp(h) {
		return alStr(h), ""
	} else {
		return alStr(alHead(h)), func() any { if pairp(alTail(h)) { return stringDowncase(alStr(alHead(alTail(h)))) }; return "" }()
	}
}

// Recognize a Wave-T11 default method `(def m (params) [-> R] body...)` inside a trait body (also
// spelled `def-`, `defun` or `defun-local`), the shape whose body every impl omitting `m` reaches;
// a header with no body after its `-> R` marker is a declaration, not a default.
func xarTraitDefaultDefP(d any) bool {
	return (pairp(d) &&
		symbolp(alHead(d)) &&
		(alTruthy(xarStrEq2(alStr(alHead(d)), "def", "def-")) ||
			alTruthy(xarStrEq2(alStr(alHead(d)), "defun", "defun-local"))) &&
		alTruthy(xarProperListP(d)) &&
		(xarProperListLen(d) >= 4) &&
		symbolp(alHead(alTail(d))) &&
		alTruthy(xarProperListP(alHead(alTail(alTail(d))))) &&
		alTruthy(func() any {
			rest := alTail(alTail(alTail(d)))
			if (symbolp(alHead(rest)) && alTruthy(xarStrEq2(alStr(alHead(rest)), "->", "|->|"))) {
				return (xarProperListLen(rest) >= 3)
			} else {
				return true
			}
		}()))
}

// Recognize a bodyless `(def m (params) -> R)` inside a trait: a required method declaration spelled
// with a definition head, never a default.
func xarTraitBodylessDefP(d any) bool {
	return (pairp(d) &&
		symbolp(alHead(d)) &&
		(alTruthy(xarStrEq2(alStr(alHead(d)), "def", "def-")) ||
			alTruthy(xarStrEq2(alStr(alHead(d)), "defun", "defun-local"))) &&
		alTruthy(xarProperListP(d)) &&
		(xarProperListLen(d) >= 3) &&
		symbolp(alHead(alTail(d))) &&
		alTruthy(xarProperListP(alHead(alTail(alTail(d))))) &&
		(!alTruthy(xarTraitDefaultDefP(d))))
}

// Recognize the `:super` keyword that introduces a trait's supertrait header or header list.
// local
func xarSuperKwP(x any) bool {
	return (symbolp(x) && alEqual(stringDowncase(alStr(x)), ":super"))
}

// Recognize a renderer-internal `(:alien-... ...)` marker entry, which is never a trait method.
func xarT11MarkerP(d any) bool {
	return (pairp(d) &&
		symbolp(alHead(d)) &&
		alTruthy(func() any {
			s := alStr(alHead(d))
			return ((alLen(s) > 7) && alEqual(alSub(s, 0, 7), ":alien-"))
		}()))
}

// Declaration-shaped view `(m (params) -> R)` of a default method, so signature consumers treat
// defaulted and required methods alike.
func xarDefaultAsDecl(d any) any {
	rest := alTail(alTail(alTail(d)))
	if (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alTruthy(xarStrEq2(alStr(alHead(rest)), "->", "|->|")) &&
		pairp(alTail(rest))) {
		return []any{alHead(alTail(d)), alHead(alTail(alTail(d))), alHead(rest), alHead(alTail(rest))}
	} else {
		return []any{alHead(alTail(d)), alHead(alTail(alTail(d)))}
	}
}

// Walk a trait body collecting method headers: skip `:super` and its operand and internal markers,
// turn default definitions into declaration headers, and drop malformed entries.
// local
func xarTraitItemsLoop(xs any, acc any) any {
	if (!pairp(xs)) {
		return reverse(acc)
	} else if alTruthy(xarSuperKwP(alHead(xs))) {
		return xarTraitItemsLoop(
			func() any { if pairp(alTail(xs)) { return alTail(alTail(xs)) }; return nil }(),
			acc,
		)
	} else if alTruthy(xarTraitDefaultDefP(alHead(xs))) {
		return xarTraitItemsLoop(alTail(xs), alCons(xarDefaultAsDecl(alHead(xs)), acc))
	} else if alTruthy(xarT11MarkerP(alHead(xs))) {
		return xarTraitItemsLoop(alTail(xs), acc)
	} else if alTruthy(xarTraitBodylessDefP(alHead(xs))) {
		return xarTraitItemsLoop(alTail(xs), alCons(xarDefaultAsDecl(alHead(xs)), acc))
	} else {
		d := alHead(xs)
		return xarTraitItemsLoop(
			alTail(xs),
			func() any {
				if (pairp(d) &&
					symbolp(alHead(d)) &&
					alTruthy(xarProperListP(d)) &&
					(xarProperListLen(d) >= 2) &&
					(!(alTruthy(xarStrEq2(alStr(alHead(d)), "def", "def-")))) &&
					(!(alTruthy(xarStrEq2(alStr(alHead(d)), "defun", "defun-local"))))) {
					return alCons(d, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Method declaration headers of a trait (required and defaulted alike), in source order.
func xarTraitMethods(f any) any {
	return xarTraitItemsLoop(alTail(alTail(f)), nil)
}

// Default method definitions of a trait (`(def m ...)` entries with real bodies), in source order.
func xarTraitDefaults(f any) any {
	return xarFilter(
		alTail(alTail(f)),
		func(d any) any {
			return xarTraitDefaultDefP(d)
		},
	)
}

// Lowercased names of a trait's default methods.
func xarTraitDefaultLows(f any) any {
	return xarMapList(
		xarTraitDefaults(f),
		func(d any) any {
			return stringDowncase(alStr(alHead(alTail(d))))
		},
	)
}

// Find the operand following `:super` in a trait body, or `nil` when the trait has no supertraits.
// local
func xarTraitSuperArg(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if (alTruthy(xarSuperKwP(alHead(xs))) && pairp(alTail(xs))) {
		return alHead(alTail(xs))
	} else {
		return xarTraitSuperArg(alTail(xs))
	}
}

// Supertrait headers of a trait: `:super (Eq a)` yields one header and `:super ((Eq a) (Show a))`
// a list of them; anything else yields none.
func xarTraitSupers(f any) any {
	x := xarTraitSuperArg(alTail(alTail(f)))
	if (pairp(x) && symbolp(alHead(x))) {
		return []any{x}
	} else if (pairp(x) &&
		alTruthy(xarProperListP(x)) &&
		alTruthy(xarAllP(
			x,
			func(h any) any {
				return (pairp(h) && symbolp(alHead(h)))
			},
		))) {
		return x
	} else {
		return nil
	}
}

// Raw supertrait names of a trait (`Eq`, `Show`), the spellings bounds and extends clauses use.
func xarTraitSuperRaws(f any) any {
	return xarMapList(
		xarTraitSupers(f),
		func(h any) any {
			return alStr(alHead(h))
		},
	)
}

// Transitive supertrait closure of a trait, breadth first and deduplicated, resolving each
// supertrait through `lookup` (a `tlow -> trait-form` function); a cycle cannot loop.
func xarTraitSuperClosure(f any, lookup any) any {
	return xarSuperClosureLoop(xarTraitSuperRaws(f), lookup, map[any]any{}, nil)
}

// Worklist step of `xar-trait-super-closure`.
// local
func xarSuperClosureLoop(todo any, lookup any, seen any, acc any) any {
	if (todo == nil) {
		return reverse(acc)
	} else if alHas(seen, stringDowncase(alHead(todo))) {
		return xarSuperClosureLoop(alTail(todo), lookup, seen, acc)
	} else {
		r := alHead(todo)
		tf := lookup(stringDowncase(r))
		more := func() any { if (tf == nil) { return nil }; return xarTraitSuperRaws(tf) }()
		return xarSuperClosureLoop(
			xarAppendFast(alTail(todo), more),
			lookup,
			alPut(seen, stringDowncase(r), true),
			alCons(r, acc),
		)
	}
}

// Drop the `&rest` marker from a parameter list, keeping the typed tail parameter itself, so trait
// signatures and generated forwarders never declare a phantom parameter for the marker.
func xarStripRestMarker(params any, acc any) any {
	if (!pairp(params)) {
		return reverse(acc)
	} else if (symbolp(alHead(params)) && alEqual(stringDowncase(alStr(alHead(params))), "&rest")) {
		return xarStripRestMarker(alTail(params), acc)
	} else {
		return xarStripRestMarker(alTail(params), alCons(alHead(params), acc))
	}
}

// Split a trait method header into `(values raw-name params has-ret ret-expr)`, reading the `-> R`
// marker the declaration shares with `def`.
func xarTraitMethodParts(d any) (any, any, any, any) {
	raw := alStr(alHead(d))
	params := xarStripRestMarker(alHead(alTail(d)), nil)
	rest := alTail(alTail(d))
	hasRet := alAnd(
		pairp(rest),
		func() any {
			return alAnd(
				symbolp(alHead(rest)),
				func() any {
					return alAnd(xarStrEq2(alStr(alHead(rest)), "->", "|->|"), func() any { return pairp(alTail(rest)) })
				},
			)
		},
	)
	return raw, params, hasRet, func() any { if alTruthy(hasRet) { return alHead(alTail(rest)) }; return nil }()
}

// Recognize an `(impl (Ord i64) (def m ...) ...)` declaration (Wave-T9C) or its parameterized
// Wave-T11 form `(impl ((a Ord)) (Ord (list a)) ...)` binding one trait to a generic type.
func xarImplFormP(f any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(alStr(alHead(f)), "impl") &&
		(xarProperListLen(f) >= 2) &&
		pairp(alHead(alTail(f))) &&
		alTruthy(xarProperListP(alHead(alTail(f)))) &&
		alTruthy(func() any {
			if symbolp(alHead(alHead(alTail(f)))) {
				return pairp(alTail(alHead(alTail(f))))
			} else {
				return alAnd(
					xarImplConsShapeP(alHead(alTail(f))),
					func() any {
						return alAnd(
							pairp(alTail(alTail(f))),
							func() any {
								return alAnd(
									pairp(alHead(alTail(alTail(f)))),
									func() any {
										return alAnd(
											xarProperListP(alHead(alTail(alTail(f)))),
											func() any {
												return (symbolp(alHead(alHead(alTail(alTail(f))))) && pairp(alTail(alHead(alTail(alTail(f))))))
											},
										)
									},
								)
							},
						)
					},
				)
			}
		}()))
}

// Recognize the Wave-T11 constraint list `((a Ord) (b))` that opens a parameterized impl.
func xarImplConsShapeP(x any) bool {
	return (pairp(x) &&
		alTruthy(xarProperListP(x)) &&
		alTruthy(xarAllP(
			x,
			func(c any) any {
				return alAnd(
					pairp(c),
					func() any {
						return alAnd(
							symbolp(alHead(c)),
							func() any {
								return alAnd(
									xarProperListP(c),
									func() any {
										return xarAllP(
											alTail(c),
											func(s any) any {
												return symbolp(s)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)))
}

// True for a parameterized impl `(impl ((a Ord)) (Ord (list a)) ...)`.
func xarImplParamP(f any) bool {
	return pairp(alHead(alHead(alTail(f))))
}

// Header `(Trait Type)` of an impl, skipping the constraint list of a parameterized impl.
// local
func xarImplHdrForm(f any) any {
	if alTruthy(xarImplParamP(f)) {
		return alHead(alTail(alTail(f)))
	} else {
		return alHead(alTail(f))
	}
}

// Constraint list `((a Ord) ...)` of a parameterized impl, or `nil` for a concrete one.
func xarImplCons(f any) any {
	if alTruthy(xarImplParamP(f)) {
		return alHead(alTail(f))
	} else {
		return nil
	}
}

// Split an impl header into `(values trait-raw type-expr)`.
func xarImplHdr(f any) (any, any) {
	h := xarImplHdrForm(f)
	return alStr(alHead(h)), alHead(alTail(h))
}

// Member `def` forms of an impl, ignoring anything that is not a well-formed definition.
func xarImplMembers(f any) any {
	return xarFilter(
		func() any { if alTruthy(xarImplParamP(f)) { return alTail(alTail(alTail(f))) }; return alTail(alTail(f)) }(),
		func(d any) any {
			return alAnd(
				pairp(d),
				func() any {
					return alAnd(
						symbolp(alHead(d)),
						func() any {
							return alAnd(
								alOr(
									xarStrEq2(alStr(alHead(d)), "def", "def-"),
									func() any {
										return xarStrEq2(alStr(alHead(d)), "defun", "defun-local")
									},
								),
								func() any {
									return alAnd((xarProperListLen(d) >= 3), func() any { return xarFnHdrP(alHead(alTail(d))) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Flatten a type expression into a lowercase dashed label resolved in `env`/`stbl`, qualifying
// any inline-module type with its owning module (`Pt` inside `module m` -> `"m-pt"`, `geo/Color`
// -> `"geo-color"`) so impl-record labels never collide across modules defining same-named types.
func xarTyExprLabelIn(ty any, env any, stbl any) string {
	if symbolp(ty) {
		raw := alStr(ty)
		if ((env == nil) || (stbl == nil)) {
			return stringDowncase(raw)
		} else {
			tmod, mem := xarResolveModSym(raw, true, env, stbl)
			if (tmod == nil) {
				return stringDowncase(raw)
			} else {
				return alCat(xarSlashToDash(tmod), "-", stringDowncase(mem))
			}
		}
	} else if (ty == nil) {
		return "nil"
	} else if pairp(ty) {
		return stringJoin(
			xarMapList(
				ty,
				func(x any) any {
					return xarTyExprLabelIn(x, env, stbl)
				},
			),
			"-",
		)
	} else {
		return stringDowncase(alStr(ty))
	}
}

// Flatten a type expression into a lowercase dashed label (`i64`, `point`, `list-i64`) used to build
// per-impl function and type names that stay injective across impls of one trait.
func xarTyExprLabel(ty any) string {
	if symbolp(ty) {
		return stringDowncase(alStr(ty))
	} else if (ty == nil) {
		return "nil"
	} else if pairp(ty) {
		return stringJoin(
			xarMapList(
				ty,
				func(x any) any {
					return xarTyExprLabel(x)
				},
			),
			"-",
		)
	} else {
		return stringDowncase(alStr(ty))
	}
}

// Map a label's bytes to identifier-safe characters, turning separators into `_` so impl labels are
// legal names in every target.
func xarLabelIdentLoop(s string, i int64, n int64, acc XarStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		return xarLabelIdentLoop(
			s,
			alWrap((i + 1)),
			n,
			alCons(func() any { if (((c >= 48) && (c <= 57)) || ((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122))) { return alSub(s, i, alWrap((i + 1))) }; return "_" }(), acc),
		)
	}
}

// Identifier-safe spelling of a label built from a type expression.
func xarLabelIdent(s string) string {
	return xarLabelIdentLoop(s, 0, alLen(s), nil)
}

// Module prefix of a canonical slash-qualified key (`"m/ord"` -> `"m"`), or `nil` for a bare key.
func xarKeyMod(k string) any {
	n := alLen(k)
	sl := xarLastSlashLoop(k, 0, n, -1)
	if ((sl > 0) && (alWrap((sl + 1)) < n)) {
		return alSub(k, 0, sl)
	} else {
		return nil
	}
}

// Unqualified base segment of a canonical key (`"m/ord"` -> `"ord"`, `"ord"` -> `"ord"`).
func xarKeyBase(k string) string {
	n := alLen(k)
	sl := xarLastSlashLoop(k, 0, n, -1)
	if ((sl > 0) && (alWrap((sl + 1)) < n)) {
		return alSub(k, alWrap((sl + 1)), n)
	} else {
		return k
	}
}

// Replace `/` bytes with `-` in a canonical trait key so cross-module impl helper names stay bare identifiers.
func xarSlashToDashLoop(s string, i int64, n int64, acc XarStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		return xarSlashToDashLoop(
			s,
			alWrap((i + 1)),
			n,
			alCons(func() any { if (alAt(s, i) == 47) { return "-" }; return alSub(s, i, alWrap((i + 1))) }(), acc),
		)
	}
}

// Dash-separated spelling of a canonical trait key (`"m/ord"` -> `"m-ord"`).
func xarSlashToDash(s string) string {
	return xarSlashToDashLoop(s, 0, alLen(s), nil)
}

// Dashed base name of one impl (`ord-i64` in its declaring module, `m-ord-box` for cross-module impls),
// the stem every target derives its impl function names from.
func xarImplBaseRawIn(tkey string, implMod any, ty any) string {
	tmod := xarKeyMod(tkey)
	tbase := xarKeyBase(tkey)
	tstem := func() any { if ((tmod == nil) || alEqual(tmod, implMod)) { return tbase }; return xarSlashToDash(tkey) }()
	return alCat(tstem, "-", xarTyExprLabel(ty))
}

// Dashed base name of one impl without module context (`ord-i64`).
func xarImplBaseRaw(traitRaw any, ty any) string {
	return alCat(stringDowncase(traitRaw), "-", xarTyExprLabel(ty))
}

// Rewrite one impl member into a uniquely named top-level `def` (`cmp` -> `ord-i64-cmp`) so the
// ordinary function renderers emit its body and targets without overloading keep distinct names.
// A parameterized impl's constraints become the member's constrained generic header.
func xarImplMemberRename(base any, d any, cs any) any {
	hdr := alHead(alTail(d))
	mraw := func() any { if symbolp(hdr) { return alStr(hdr) }; return alStr(alHead(hdr)) }()
	nsym := alSym(alCat(base, "-", stringDowncase(mraw)))
	own := func() any { if symbolp(hdr) { return nil }; return alTail(hdr) }()
	tps := xarAppendFast(cs, own)
	nhdr := func() any { if (tps == nil) { return nsym }; return alCons(nsym, tps) }()
	return alCons(alHead(d), alCons(nhdr, alTail(alTail(d))))
}

// Give an impl member the impl's constrained generic header while keeping its source name, the shape
// overloading targets (C++20) and Rust impl items render a parameterized impl member from.
func xarImplMemberGeneric(d any, cs any) any {
	if (cs == nil) {
		return d
	} else {
		hdr := alHead(alTail(d))
		own := func() any { if symbolp(hdr) { return nil }; return alTail(hdr) }()
		nm := func() any { if symbolp(hdr) { return hdr }; return alHead(hdr) }()
		return alCons(alHead(d), alCons(alCons(nm, xarAppendFast(cs, own)), alTail(alTail(d))))
	}
}

// Method name of an impl member as written in the source.
func xarImplMemberName(d any) string {
	hdr := alHead(alTail(d))
	if symbolp(hdr) {
		return alStr(hdr)
	} else {
		return alStr(alHead(hdr))
	}
}

// All renamed member definitions of an impl using canonical trait key `tkey` and enclosing module `impl-mod`.
func xarImplRenamedMembersIn(f any, tkey string, implMod any) any {
	_traw, ty := xarImplHdr(f)
	base := xarImplBaseRawIn(tkey, implMod, ty)
	cs := xarImplCons(f)
	return xarMapList(
		xarImplMembers(f),
		func(d any) any {
			return xarImplMemberRename(base, d, cs)
		},
	)
}

// All renamed member definitions of an impl without module context.
func xarImplRenamedMembers(f any) any {
	traw, ty := xarImplHdr(f)
	base := xarImplBaseRaw(traw, ty)
	return xarMapList(
		xarImplMembers(f),
		func(d any) any {
			return xarImplMemberRename(base, d, xarImplCons(f))
		},
	)
}

// Parameter symbols of a definition's parameter list, the argument names a synthesized forwarder
// passes straight through.
func xarParamSyms(params any, acc any) any {
	if (!pairp(params)) {
		return reverse(acc)
	} else {
		psym, _ht, _ty := xarSplitTypedItem(alHead(params))
		return xarParamSyms(alTail(params), alCons(psym, acc))
	}
}

// Build the synthesized `(def cmp (params) -> R (ord-i64-cmp x y))` forwarder for one trait method
// with a single impl record, qualifying the callee with the impl's module when it differs from the trait's module.
func xarMakeForwarderDefIn(mlow string, tkey string, rec any) any {
	impl := xarImplRecForm(rec)
	imod := xarImplRecMod(rec)
	tmod := xarKeyMod(tkey)
	_traw, ty := xarImplHdr(impl)
	d := alHead(xarFilter(
		xarImplMembers(impl),
		func(m any) any {
			return alEqual(stringDowncase(xarImplMemberName(m)), mlow)
		},
	))
	fnBase := alCat(xarImplBaseRawIn(tkey, imod, ty), "-", mlow)
	fn := alSym(func() any { if ((!(imod == nil)) && (!(alEqual(imod, tmod)))) { return alCat(imod, "/", fnBase) }; return fnBase }())
	params, hasRet, ret := xarDefSigParts(d)
	call := alCons(fn, xarParamSyms(params, nil))
	if alTruthy(hasRet) {
		return []any{alSym("def"), alSym(mlow), params, alSym("->"), ret, call}
	} else {
		return []any{alSym("def"), alSym(mlow), params, call}
	}
}

// Build a synthesized forwarder definition for a bare impl form without module context.
func xarMakeForwarderDef(mlow string, impl any) any {
	return xarMakeForwarderDefIn(
		mlow,
		func() any {
			traw, _ty := xarImplHdr(impl)
			return stringDowncase(traw)
		}(),
		[]any{impl, nil, map[any]any{}, map[any]any{}},
	)
}

// Collect one synthesized forwarder per trait method that exactly one impl provides and that the
// trait owns in its module.
func xarTraitFwdDefsLoop(mlows any, tkey any, recs any, stbl any, acc any) any {
	if (mlows == nil) {
		return reverse(acc)
	} else {
		mlow := alHead(mlows)
		defs := xarFilter(
			recs,
			func(r any) any {
				return xarImplHasMemberP(xarImplRecForm(r), mlow)
			},
		)
		return xarTraitFwdDefsLoop(
			alTail(mlows),
			tkey,
			recs,
			stbl,
			func() any {
				if ((defs == nil) ||
					(!(alTail(defs) == nil)) ||
					(!(alTruthy(xarTraitOwnsMethodP(tkey, mlow, stbl))))) {
					return acc
				} else {
					return alCons(xarMakeForwarderDefIn(mlow, tkey, alHead(defs)), acc)
				}
			}(),
		)
	}
}

// Synthesized monomorphic forwarder definitions of a trait.
func xarTraitForwarderDefs(tkey string, stbl any) any {
	tf := xarTraitFormOf(tkey, stbl)
	recs := xarTraitImplRecs(tkey, stbl)
	return xarTraitFwdDefsLoop(xarTraitMethodLows(tf, xarTraitImpls(tkey, stbl)), tkey, recs, stbl, nil)
}

// Collect one synthesized definition per trait method that several impls provide, so the name and
// arity of a dispatching forwarder are registered even where its clauses are emitted by hand.
func xarTraitDispDefsLoop(mlows any, tkey any, recs any, stbl any, acc any) any {
	if (mlows == nil) {
		return reverse(acc)
	} else {
		mlow := alHead(mlows)
		defs := xarFilter(
			recs,
			func(r any) any {
				return xarImplHasMemberP(xarImplRecForm(r), mlow)
			},
		)
		return xarTraitDispDefsLoop(
			alTail(mlows),
			tkey,
			recs,
			stbl,
			func() any { if ((defs == nil) || (alTail(defs) == nil) || (!(alTruthy(xarTraitOwnsMethodP(tkey, mlow, stbl))))) { return acc }; return alCons(xarMakeForwarderDefIn(mlow, tkey, alHead(defs)), acc) }(),
		)
	}
}

// Synthesized definitions standing in for a trait's multi-impl dispatchers.
func xarTraitDispatchDefs(tkey string, stbl any) any {
	tf := xarTraitFormOf(tkey, stbl)
	recs := xarTraitImplRecs(tkey, stbl)
	return xarTraitDispDefsLoop(xarTraitMethodLows(tf, xarTraitImpls(tkey, stbl)), tkey, recs, stbl, nil)
}

// Return `(values impl-member-defs forwarder-defs)` for an impl resolved under canonical trait key `tkey`
// and enclosing module `impl-mod`, so callers register impl helpers in `impl-mod` and forwarders in `tmod`.
func xarImplExpansionPartsIn(f any, tkey string, implMod any, stbl any) (any, any) {
	mems := xarImplRenamedMembersIn(f, tkey, implMod)
	recs := xarTraitImplRecs(tkey, stbl)
	fwds := func() any { if alTruthy(xarImplIsLastRecP(f, implMod, recs)) { return xarAppendFast(xarTraitForwarderDefs(tkey, stbl), xarTraitDispatchDefs(tkey, stbl)) }; return nil }()
	return mems, fwds
}

// Definitions one impl contributes to a target without module context.
func xarImplExpansionDefs(f any, stbl any) any {
	traw, _ty := xarImplHdr(f)
	mems, fwds := xarImplExpansionPartsIn(f, stringDowncase(traw), nil, stbl)
	return xarAppendFast(mems, fwds)
}

// Replace every `impl` block by its canonical per-impl member definitions in `mod-ctx`/`stbl`,
// tracking `(import ...)` forms in source order so aliased or unqualified trait impls resolve cleanly.
func xarExpandImplFormsCtx(forms any, modCtx any, stbl any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "import") && (!(stbl == nil))) {
			return xarExpandImplFormsCtx(
				alTail(forms),
				xarModCtxApplyImport(modCtx, f, stbl),
				stbl,
				alCons(f, acc),
			)
		} else if alTruthy(xarImplFormP(f)) {
			traw, _ty := xarImplHdr(f)
			cm := func() any { if (modCtx == nil) { return nil }; return alGet(modCtx, "__curmod") }()
			tkey := func() any { if (stbl == nil) { return stringDowncase(traw) }; return xarResolveTraitKeyCtx(traw, modCtx, stbl) }()
			return xarExpandImplFormsCtx(
				alTail(forms),
				modCtx,
				stbl,
				xarRevAppend(xarImplRenamedMembersIn(f, tkey, cm), acc),
			)
		} else {
			return xarExpandImplFormsCtx(alTail(forms), modCtx, stbl, alCons(f, acc))
		}
	}
}

// Replace every `impl` block by its canonical per-impl member definitions in scope `env`/`stbl` for name collection.
func xarExpandImplFormsIn(forms any, env any, stbl any, acc any) any {
	mctx := func() any { if (env == nil) { return xarModCtxEmpty(nil) }; return xarEnvToModCtx(env) }()
	return xarExpandImplFormsCtx(forms, mctx, stbl, acc)
}

// Replace every `impl` block by the per-impl definitions it expands to without module context.
func xarExpandImplForms(forms any, acc any) any {
	return xarExpandImplFormsIn(forms, nil, nil, acc)
}

// Replace the trait's type variable by `ty` throughout a type expression, so a default method's
// signature can be restated for one impl's concrete (or parameterized) type.
func xarSubstTyvar(x any, tv string, ty any) any {
	if (symbolp(x) && alEqual(stringDowncase(alStr(x)), tv)) {
		return ty
	} else if pairp(x) {
		return alCons(xarSubstTyvar(alHead(x), tv, ty), xarSubstTyvar(alTail(x), tv, ty))
	} else {
		return x
	}
}

// Restate a parameter list with the trait's type variable replaced by `ty` in every annotation.
// local
func xarSubstParams(params any, tv string, ty any, acc any) any {
	if (!pairp(params)) {
		return reverse(acc)
	} else {
		p := alHead(params)
		return xarSubstParams(
			alTail(params),
			tv,
			ty,
			alCons(func() any { if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p))) { return alCons(alHead(p), xarSubstTyvar(alTail(p), tv, ty)) }; return p }(), acc),
		)
	}
}

// Normalized spelling of a name for cross-target collision checks: lowercase with `-` and `_`
// removed, so `Ord_list_a`, `ord-list-a` and `OrdListA` all compare equal.
func xarNameNorm(s string) string {
	return xarNameNormLoop(stringDowncase(s), 0, nil)
}

// Byte loop of `xar-name-norm`.
// local
func xarNameNormLoop(s string, i int64, acc XarStrList) string {
	if (i >= alLen(s)) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		return xarNameNormLoop(
			s,
			alWrap((i + 1)),
			func() any { if ((c == 45) || (c == 95)) { return acc }; return alCons(alSub(s, i, alWrap((i + 1))), acc) }(),
		)
	}
}

// Add the normalized names a declaration introduces (definition, struct, type, ADT and variant,
// trait, module members) to `acc`, the set synthesized names must never collide with.
// local
func xarUserNormsLoop(forms any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		return xarUserNormsLoop(
			alTail(forms),
			func() any {
				if (!(pairp(f) && symbolp(alHead(f)) && pairp(alTail(f)))) {
					return acc
				} else {
					hn := alStr(alHead(f))
					h := alHead(alTail(f))
					if alEqual(hn, "module") {
						return xarUserNormsLoop(alTail(alTail(f)), acc)
					} else if alEqual(hn, "data") {
						return xarUserNormsVariants(
							alTail(alTail(f)),
							alPut(acc, xarNameNorm(alStr(func() any { if pairp(h) { return alHead(h) }; return h }())), true),
						)
					} else if (symbolp(h) || (pairp(h) && symbolp(alHead(h)))) {
						return alPut(acc, xarNameNorm(alStr(func() any { if pairp(h) { return alHead(h) }; return h }())), true)
					} else if (symbolp(alHead(f)) && (alTail(f) == nil)) {
						return acc
					} else {
						return acc
					}
				}
			}(),
		)
	}
}

// Add the normalized name of every ADT variant (bare symbol or `(Variant fields...)`).
// local
func xarUserNormsVariants(vs any, acc any) any {
	if (!pairp(vs)) {
		return acc
	} else if symbolp(alHead(vs)) {
		return xarUserNormsVariants(alTail(vs), alPut(acc, xarNameNorm(alStr(alHead(vs))), true))
	} else if (pairp(alHead(vs)) && symbolp(alHead(alHead(vs)))) {
		return xarUserNormsVariants(alTail(vs), alPut(acc, xarNameNorm(alStr(alHead(alHead(vs)))), true))
	} else {
		return xarUserNormsVariants(alTail(vs), acc)
	}
}

// Normalized names a program declares, including bare ADT variant symbols.
func xarUserNorms(forms any) any {
	return xarUserNormsLoop(forms, map[any]any{})
}

// First of `base`, `base2`, `base3`, ... whose normalized spelling is not in `taken`.
func xarFreshName(base string, taken any) string {
	if ((taken == nil) || (!(alHas(taken, xarNameNorm(base))))) {
		return base
	} else {
		return xarFreshNameLoop(base, 2, taken)
	}
}

// Suffix search of `xar-fresh-name`.
// local
func xarFreshNameLoop(base string, k int64, taken any) string {
	cand := alCat(base, alStr(k))
	if alHas(taken, xarNameNorm(cand)) {
		return xarFreshNameLoop(base, alWrap((k + 1)), taken)
	} else {
		return cand
	}
}

// Name of the shared function holding a trait default's real body: the `(:alien-default-fn m name)`
// marker the desugaring left in the trait, else the canonical `ord-default-le` spelling.
func xarTraitDefaultFnSym(tf any, mlow string) any {
	hit := alHead(xarFilter(
		alTail(alTail(tf)),
		func(x any) any {
			return alAnd(
				xarT11MarkerP(x),
				func() any {
					return (alEqual(alStr(alHead(x)), ":alien-default-fn") &&
						pairp(alTail(x)) &&
						alEqual(stringDowncase(alStr(alHead(alTail(x)))), mlow))
				},
			)
		},
	))
	if (pairp(hit) && pairp(alTail(alTail(hit)))) {
		return alHead(alTail(alTail(hit)))
	} else {
		traw, _tv := xarTraitHdr(tf)
		return alSym(alCat(stringDowncase(traw), "-default-", mlow))
	}
}

// Symbol the trait's own scope names a default's shared function by: the `(:alien-default-ref m sym)`
// marker (module-qualified when the function lives beside impls in another module), else its name.
func xarTraitDefaultRef(tf any, mlow string) any {
	hit := alHead(xarFilter(
		alTail(alTail(tf)),
		func(x any) any {
			return alAnd(
				xarT11MarkerP(x),
				func() any {
					return (alEqual(alStr(alHead(x)), ":alien-default-ref") &&
						pairp(alTail(x)) &&
						alEqual(stringDowncase(alStr(alHead(alTail(x)))), mlow))
				},
			)
		},
	))
	if (pairp(hit) && pairp(alTail(alTail(hit)))) {
		return alHead(alTail(alTail(hit)))
	} else {
		return xarTraitDefaultFnSym(tf, mlow)
	}
}

// Reference to a shared default function homed in scope `home` from code in scope `from`: the bare
// name within the same scope or towards the top level, else `module/name`.
// local
func xarT11ScopedRef(nm any, home string, from string) any {
	if (alEqual(home, from) || alEqual(home, "")) {
		return nm
	} else {
		return alSym(alCat(alSub(home, 1, alLen(home)), "/", alStr(nm)))
	}
}

// Pieces of a default method `(def m params [-> R] body...)` as `(values params has-ret ret body)`.
func xarDefaultParts(d any) (any, any, any, any) {
	params := alHead(alTail(alTail(d)))
	rest := alTail(alTail(alTail(d)))
	hasRet := alAnd(
		pairp(rest),
		func() any {
			return alAnd(
				symbolp(alHead(rest)),
				func() any {
					return alAnd(xarStrEq2(alStr(alHead(rest)), "->", "|->|"), func() any { return pairp(alTail(rest)) })
				},
			)
		},
	)
	return params, hasRet, func() any { if alTruthy(hasRet) { return alHead(alTail(rest)) }; return nil }(), func() any { if alTruthy(hasRet) { return alTail(alTail(rest)) }; return rest }()
}

// Constraint entry `(a Ord Eq Base ...)` naming the trait and its transitive supertraits, the bound a
// Rust default body needs so every inherited method resolves through `Self::`.
func xarTraitSelfBound(f any, tvsym any, lookup any) any {
	return alCons(tvsym, alCons(alHead(alHead(alTail(f))), xarMapList(
		xarTraitSuperClosure(f, lookup),
		func(r any) any {
			return alSym(r)
		},
	)))
}

// True when a default method's signature mentions the trait's type variable (a parameter or the
// return type), the case its shared function must be generic over.
// local
func xarDefaultMentionsTyvarP(params any, hasRet any, ret any, tyvar string) bool {
	return ((!(alEqual(tyvar, ""))) &&
		((!(alEqual(xarSubstParams(params, tyvar, alSym("xar-no-tyvar"), nil), xarStripNonlist(params)))) ||
			(alTruthy(hasRet) && (!(alEqual(xarSubstTyvar(ret, tyvar, alSym("xar-no-tyvar")), ret))))))
}

// Normalize a parameter list to a proper list for comparisons (a dotted or atom tail is dropped).
// local
func xarStripNonlist(xs any) any {
	if pairp(xs) {
		return alCons(alHead(xs), xarStripNonlist(alTail(xs)))
	} else {
		return nil
	}
}

// Shared module-private function carrying one default's real body: `(def- (ord-default-le (a Ord)) ...)`
// (the trait bound implies its supertraits). Go leaves the parameter unconstrained because its trait
// dictionaries live on impl structs, never on the type itself; a default whose signature never
// mentions the type variable stays a plain function, since no call could infer it.
func xarTraitDefaultFnDef(f any, d any, lang string) any {
	_traw, tyvar := xarTraitHdr(f)
	params, hasRet, ret, body := xarDefaultParts(d)
	nm := xarTraitDefaultFnSym(f, stringDowncase(alStr(alHead(alTail(d)))))
	generic := xarDefaultMentionsTyvarP(params, hasRet, ret, tyvar)
	tp := func() any { if alEqual(lang, "go") { return alHead(alTail(alHead(alTail(f)))) }; return []any{alHead(alTail(alHead(alTail(f)))), alHead(alHead(alTail(f)))} }()
	hdr := func() any { if alTruthy(generic) { return []any{nm, tp} }; return nm }()
	if alTruthy(hasRet) {
		return alCons(alSym("def-"), alCons(hdr, alCons(params, alCons(alSym("->"), alCons(ret, body)))))
	} else {
		return alCons(alSym("def-"), alCons(hdr, alCons(params, body)))
	}
}

// True for a default whose type variable appears in its return type but in no parameter: no call can
// infer a shared generic function's type parameter, so each impl gets the body monomorphized instead.
func xarDefaultMonoP(f any, d any) bool {
	_traw, tyvar := xarTraitHdr(f)
	params, hasRet, ret, _body := xarDefaultParts(d)
	return ((!(alEqual(tyvar, ""))) &&
		alEqual(xarSubstParams(params, tyvar, alSym("xar-no-tyvar"), nil), xarStripNonlist(params)) &&
		alTruthy(hasRet) &&
		(!(alEqual(xarSubstTyvar(ret, tyvar, alSym("xar-no-tyvar")), ret))))
}

// Per-impl stub for an omitted default method: the default's signature restated for the impl type,
// forwarding to the shared default function (or, for a return-only type variable, carrying the
// monomorphized body itself), so every target's impl machinery sees a full method set.
func xarTraitDefaultStub(f any, d any, ty any, scope string) any {
	_traw, tyvar := xarTraitHdr(f)
	params, hasRet, ret, body := xarDefaultParts(d)
	fn := xarT11ScopedRef(
		xarTraitDefaultFnSym(f, stringDowncase(alStr(alHead(alTail(d))))),
		xarTraitDefaultHome(f),
		scope,
	)
	ps := func() any { if alEqual(tyvar, "") { return params }; return xarSubstParams(params, tyvar, ty, nil) }()
	tail := func() any { if alTruthy(xarDefaultMonoP(f, d)) { return body }; return []any{alCons(fn, xarParamSyms(xarStripRestMarker(params, nil), nil))} }()
	if alTruthy(hasRet) {
		return alCons(alSym("def"), alCons(alHead(alTail(d)), alCons(ps, alCons(alSym("->"), alCons(func() any { if alEqual(tyvar, "") { return ret }; return xarSubstTyvar(ret, tyvar, ty) }(), tail)))))
	} else {
		return alCons(alSym("def"), alCons(alHead(alTail(d)), alCons(ps, tail)))
	}
}

// Lowercased names of the monomorphized (return-only type variable) defaults an impl inherits.
func xarImplMonoStubLows(f any) any {
	hit := alHead(xarFilter(
		alTail(alTail(f)),
		func(x any) any {
			return (pairp(x) && symbolp(alHead(x)) && alEqual(alStr(alHead(x)), ":alien-default-mono"))
		},
	))
	if (hit == nil) {
		return nil
	} else {
		return alTail(hit)
	}
}

// Marker an impl carries naming the default methods it inherits, so targets with native defaults
// (Rust trait defaults, Go embedding) skip the stub and reach the trait's own default instead.
func xarImplDefaultStubLows(f any) any {
	hit := alHead(xarFilter(
		alTail(alTail(f)),
		func(x any) any {
			return (pairp(x) && symbolp(alHead(x)) && alEqual(alStr(alHead(x)), ":alien-default-stubs"))
		},
	))
	if (hit == nil) {
		return nil
	} else {
		return alTail(hit)
	}
}

// True when an impl member is a synthesized default stub rather than a user override.
func xarImplMemberStubP(f any, d any) bool {
	return xarStrInListP(stringDowncase(xarImplMemberName(d)), xarImplDefaultStubLows(f))
}

// True when a top-level form is a shared default function the desugaring synthesized (its name is
// registered under `__synth_defs`), which annotations must never present as user source.
func xarSynthDefP(f any, stbl any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		pairp(alTail(f)) &&
		(!(stbl == nil)) &&
		alHas(stbl, "__synth_defs") &&
		alTruthy(func() any {
			h := alHead(alTail(f))
			return alHas(alGet(stbl, "__synth_defs"), stringDowncase(alStr(func() any { if pairp(h) { return alHead(h) }; return h }())))
		}()))
}

// Lowercased shared default-function names a marked trait records.
func xarTraitSynthNames(tf any) any {
	return xarMapList(
		xarFilter(
			alTail(alTail(tf)),
			func(x any) any {
				return alAnd(
					xarT11MarkerP(x),
					func() any {
						return (alEqual(alStr(alHead(x)), ":alien-default-fn") && pairp(alTail(alTail(x))))
					},
				)
			},
		),
		func(x any) any {
			return stringDowncase(alStr(alHead(alTail(alTail(x)))))
		},
	)
}

// Canonical Wave-T11 key of a trait declared in `scope`: the scope path and the lowercased trait
// name (`Ord` at the top level is `"/ord"`, `Ord` inside `ma` is `"/ma/ord"`), so two modules
// declaring same-name traits never share one table entry, home scope or default-function name.
// local
func xarT11DeclKey(raw string, scope string) string {
	return alCat(scope, "/", stringDowncase(raw))
}

// Enclosing scope of a Wave-T11 scope path (`"/ma/mb"` -> `"/ma"`, `"/ma"` and `""` -> `""`).
// local
func xarT11ScopeUp(scope string) string {
	sl := xarLastSlashLoop(scope, 0, alLen(scope), -1)
	if (sl > 0) {
		return alSub(scope, 0, sl)
	} else {
		return ""
	}
}

// Nearest key of `keys` naming `low` as seen from `scope`: that scope first, then each enclosing
// scope out to the top level, `nil` when no enclosing scope declares it.
// local
func xarT11KeyUp(low string, scope string, keys any) any {
	k := alCat(scope, "/", low)
	if alHas(keys, k) {
		return k
	} else if alEqual(scope, "") {
		return nil
	} else {
		return xarT11KeyUp(low, xarT11ScopeUp(scope), keys)
	}
}

// The one key of `ks` whose base segment is `base`, or `nil` when none or several match: the
// last-resort fallback that keeps an aliased or re-exported trait spelling resolving while a
// genuinely ambiguous same-name pair stays scope-resolved.
// local
func xarT11KeyByBase(ks any, base string, hit any) any {
	if (ks == nil) {
		return hit
	} else if (!(alEqual(xarKeyBase(alHead(ks)), base))) {
		return xarT11KeyByBase(alTail(ks), base, hit)
	} else if (hit == nil) {
		return xarT11KeyByBase(alTail(ks), base, alHead(ks))
	} else {
		return nil
	}
}

// Canonical key the trait reference `traw` names from `scope`: a module-qualified spelling as an
// absolute path first, then the nearest enclosing scope, then the sole trait of that base name.
// local
func xarT11ResolveKey(traw string, scope string, keys any) any {
	low := stringDowncase(traw)
	abs := func() any { if (bytesFindByte(low, 0, 47) >= 0) { return alCat("/", low) }; return "" }()
	hit := func() any { if ((alLen(abs) > 0) && alHas(keys, abs)) { return abs }; return xarT11KeyUp(low, scope, keys) }()
	if (hit == nil) {
		return xarT11KeyByBase(mapKeys(keys), xarKeyBase(low), nil)
	} else {
		return hit
	}
}

// True when a shared default-function name is already claimed: by user source anywhere, or by
// another defaulting trait whose shared functions are homed in the same scope.
// local
func xarT11NameClaimedP(nm string, home string, taken any, claims any) bool {
	norm := xarNameNorm(nm)
	return (alHas(taken, norm) || alHas(claims, alCat(home, "|", norm)))
}

// Suffix search of `xar-t11-fresh-in-home`.
// local
func xarT11FreshInHomeLoop(base string, k int64, home string, taken any, claims any) string {
	cand := alCat(base, alStr(k))
	if alTruthy(xarT11NameClaimedP(cand, home, taken, claims)) {
		return xarT11FreshInHomeLoop(base, alWrap((k + 1)), home, taken, claims)
	} else {
		return cand
	}
}

// `base`, or the first numbered variant of it that no user definition and no trait homed in `home`
// has claimed.
// local
func xarT11FreshInHome(base string, home string, taken any, claims any) string {
	if alTruthy(xarT11NameClaimedP(base, home, taken, claims)) {
		return xarT11FreshInHomeLoop(base, 2, home, taken, claims)
	} else {
		return base
	}
}

// Fresh shared-function names for a trait's defaults, threading the per-home claim set so two
// same-name traits whose functions land in one scope never claim the same name.
// local
func xarT11FreshNames(base string, home string, ms any, taken any, claims any, acc any) (any, any) {
	if (ms == nil) {
		return reverse(acc), claims
	} else {
		nm := xarT11FreshInHome(alCat(base, "-default-", alHead(ms)), home, taken, claims)
		return xarT11FreshNames(
			base,
			home,
			alTail(ms),
			taken,
			alPut(claims, alCat(home, "|", xarNameNorm(nm)), true),
			alCons(alSym(nm), acc),
		)
	}
}

// Give each default of a trait a collision-free shared function name, recorded as
// `(:alien-default-fn m name)` markers appended to the trait form; returns the marked trait and the
// per-home claim set extended with the names it minted.
// local
func xarT11NameDefaults(f any, taken any, claims any, scope string, tkey string, homes any) (any, any) {
	traw, _tv := xarTraitHdr(f)
	ms := xarTraitDefaultLows(f)
	home := alMapGetOr(homes, tkey, scope)
	names, claims2 := xarT11FreshNames(stringDowncase(traw), home, ms, taken, claims, nil)
	return xarAppendFast(
		f,
		xarAppendFast(
			xarMapList(
				xarZipPairs(ms, names, nil),
				func(p any) any {
					return []any{alSym(":alien-default-fn"), alSym(alHead(p)), alTail(p)}
				},
			),
			alCons([]any{alSym(":alien-default-home"), home}, xarMapList(
				xarZipPairs(ms, names, nil),
				func(p any) any {
					return []any{alSym(":alien-default-ref"), alSym(alHead(p)), xarT11ScopedRef(alTail(p), home, scope)}
				},
			)),
		),
	), claims2
}

// Pair two lists element-wise into `(a . b)` conses.
// local
func xarZipPairs(xs any, ys any, acc any) any {
	if ((!pairp(xs)) || (!pairp(ys))) {
		return reverse(acc)
	} else {
		return xarZipPairs(alTail(xs), alTail(ys), alCons(alCons(alHead(xs), alHead(ys)), acc))
	}
}

// Home scope a marked trait recorded for its shared default functions.
// local
func xarTraitDefaultHome(tf any) string {
	hit := alHead(xarFilter(
		alTail(alTail(tf)),
		func(x any) any {
			return alAnd(xarT11MarkerP(x), func() any { return alEqual(alStr(alHead(x)), ":alien-default-home") })
		},
	))
	if (pairp(hit) && pairp(alTail(hit))) {
		return alHead(alTail(hit))
	} else {
		return ""
	}
}

// Rewrite every defaulting trait (top level and inside inline modules) with its default-name
// markers, and collect the rewritten traits into a `canonical-key -> trait-form` table; the claimed
// name set is threaded so names minted in one scope stay distinct from those minted in another.
// local
func xarT11MarkTraits(forms any, taken any, scope string, homes any, tbl any, claims any, acc any) (any, any, any) {
	if (!pairp(forms)) {
		return reverse(acc), tbl, claims
	} else {
		f := alHead(forms)
		if (alTruthy(xarTraitFormP(f)) && (!(xarTraitDefaults(f) == nil))) {
			traw, _tv := xarTraitHdr(f)
			tkey := xarT11DeclKey(traw, scope)
			nf, claims2 := xarT11NameDefaults(f, taken, claims, scope, tkey, homes)
			return xarT11MarkTraits(
				alTail(forms),
				taken,
				scope,
				homes,
				alPut(tbl, tkey, nf),
				claims2,
				alCons(nf, acc),
			)
		} else if (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "module") && pairp(alTail(f))) {
			body, tbl2, claims2 := xarT11MarkTraits(
	alTail(alTail(f)),
	taken,
	alCat(scope, "/", stringDowncase(alStr(alHead(alTail(f))))),
	homes,
	tbl,
	claims,
	nil,
)
			return xarT11MarkTraits(
				alTail(forms),
				taken,
				scope,
				homes,
				tbl2,
				claims2,
				alCons(alCons(alHead(f), alCons(alHead(alTail(f)), body)), acc),
			)
		} else {
			return xarT11MarkTraits(alTail(forms), taken, scope, homes, tbl, claims, alCons(f, acc))
		}
	}
}

// Set of the canonical keys of every defaulting trait (top level and in modules).
// local
func xarT11DfltKeys(forms any, scope string, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else if (alTruthy(xarTraitFormP(alHead(forms))) && (!(xarTraitDefaults(alHead(forms)) == nil))) {
		return xarT11DfltKeys(
			alTail(forms),
			scope,
			func() any {
				traw, _tv := xarTraitHdr(alHead(forms))
				return alPut(acc, xarT11DeclKey(traw, scope), true)
			}(),
		)
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alEqual(alStr(alHead(alHead(forms))), "module") &&
		pairp(alTail(alHead(forms)))) {
		return xarT11DfltKeys(
			alTail(forms),
			scope,
			xarT11DfltKeys(
				alTail(alTail(alHead(forms))),
				alCat(scope, "/", stringDowncase(alStr(alHead(alTail(alHead(forms)))))),
				acc,
			),
		)
	} else {
		return xarT11DfltKeys(alTail(forms), scope, acc)
	}
}

// Complete one impl with stubs for the defaults it omits plus the marker naming them.
// local
func xarT11FillImpl(f any, tbl any, scope string) any {
	traw, ty := xarImplHdr(f)
	tkey := xarT11ResolveKey(traw, scope, tbl)
	tf := func() any { if (tkey == nil) { return nil }; return alGet(tbl, tkey) }()
	if (tf == nil) {
		return f
	} else {
		have := xarMapList(
			xarImplMembers(f),
			func(d any) any {
				return stringDowncase(xarImplMemberName(d))
			},
		)
		miss := xarFilter(
			xarTraitDefaults(tf),
			func(d any) any {
				return (!(alTruthy(xarStrInListP(stringDowncase(alStr(alHead(alTail(d)))), have))))
			},
		)
		if (miss == nil) {
			return f
		} else {
			return xarAppendFast(
				f,
				alCons(alCons(alSym(":alien-default-stubs"), xarMapList(
					miss,
					func(d any) any {
						return stringDowncase(alStr(alHead(alTail(d))))
					},
				)), alCons(alCons(alSym(":alien-default-mono"), xarMapList(
					xarFilter(
						miss,
						func(d any) any {
							return xarDefaultMonoP(tf, d)
						},
					),
					func(d any) any {
						return stringDowncase(alStr(alHead(alTail(d))))
					},
				)), xarMapList(
					miss,
					func(d any) any {
						return xarTraitDefaultStub(tf, d, ty, scope)
					},
				))),
			)
		}
	}
}

// Shared default functions of the defaulting traits homed in one scope (a return-only type variable
// default has no callable shared generic in C++20 or Go, whose impls carry its body instead).
// local
func xarT11ScopeDefaultFns(tlows any, tbl any, lang string, acc any) any {
	if (tlows == nil) {
		return reverse(acc)
	} else {
		tf := alGet(tbl, alHead(tlows))
		return xarT11ScopeDefaultFns(
			alTail(tlows),
			tbl,
			lang,
			xarRevAppend(
				xarMapList(
					xarFilter(
						xarTraitDefaults(tf),
						func(d any) any {
							return (!(alTruthy(xarStrEq2(lang, "cpp", "go")) && alTruthy(xarDefaultMonoP(tf, d))))
						},
					),
					func(d any) any {
						return xarTraitDefaultFnDef(tf, d, lang)
					},
				),
				acc,
			),
		)
	}
}

// Scope (`""` for the top level, else the module path) where each defaulting trait's shared functions
// live: beside its last impl, where its forwarders are emitted, else beside the trait itself.
// local
func xarT11HomeScopes(forms any, scope string, tbl any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		return xarT11HomeScopes(
			alTail(forms),
			scope,
			tbl,
			func() any {
				if (alTruthy(xarTraitFormP(f)) && (!(xarTraitDefaults(f) == nil))) {
					traw, _tv := xarTraitHdr(f)
					k := xarT11DeclKey(traw, scope)
					if alHas(acc, alCat("i:", k)) {
						return acc
					} else {
						return alPut(acc, k, scope)
					}
				} else if alTruthy(xarImplFormP(f)) {
					traw, _ty := xarImplHdr(f)
					k := xarT11ResolveKey(traw, scope, tbl)
					if (k == nil) {
						return acc
					} else {
						return alPut(alPut(acc, k, scope), alCat("i:", k), true)
					}
				} else if (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "module") && pairp(alTail(f))) {
					return xarT11HomeScopes(
						alTail(alTail(f)),
						alCat(scope, "/", stringDowncase(alStr(alHead(alTail(f))))),
						tbl,
						acc,
					)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Traits whose shared default functions are homed in `scope`.
// local
func xarT11ScopeTraits(homes any, scope string, tbl any) any {
	return xarFilter(
		mapKeys(tbl),
		func(k any) any {
			return alEqual(alMapGetOr(homes, k, ""), scope)
		},
	)
}

// Fill impls and append each scope's shared default functions at the end of that scope (the top
// level or an inline module body), keeping positional docblock indices aligned. Rust renders
// defaults inside the trait and gets stubs only.
// local
func xarT11FillScope(forms any, tbl any, lang string, scope string, homes any) any {
	filled := xarMapList(
		forms,
		func(f any) any {
			if alTruthy(xarImplFormP(f)) {
				return xarT11FillImpl(f, tbl, scope)
			} else if (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "module") && pairp(alTail(f))) {
				return alCons(alHead(f), alCons(alHead(alTail(f)), xarT11FillScope(
					alTail(alTail(f)),
					tbl,
					lang,
					alCat(scope, "/", stringDowncase(alStr(alHead(alTail(f))))),
					homes,
				)))
			} else {
				return f
			}
		},
	)
	if alEqual(lang, "rust") {
		return filled
	} else {
		return xarAppendFast(
			filled,
			xarT11ScopeDefaultFns(xarT11ScopeTraits(homes, scope, tbl), tbl, lang, nil),
		)
	}
}

// Wave-T11 pre-pass: name each default's shared function collision-free, stub omitted default
// methods into every impl (descending into inline modules) and home the shared functions.
func xarT11Desugar(forms any, lang string) any {
	taken := xarUserNorms(forms)
	homes := xarT11HomeScopes(forms, "", xarT11DfltKeys(forms, "", map[any]any{}), map[any]any{})
	marked, tbl, _claims := xarT11MarkTraits(forms, taken, "", homes, map[any]any{}, map[any]any{}, nil)
	if (alLen(mapKeys(tbl)) == 0) {
		return forms
	} else {
		return xarT11FillScope(marked, tbl, lang, "", homes)
	}
}

// Numeric kind of a type annotation: `int` for the exact integer, `num` for any number (`number` is
// its alias), else `nil`.
func xarNumKindOfType(ty any) any {
	if symbolp(ty) {
		s := stringDowncase(alStr(ty))
		if alEqual(s, "int") {
			return alSym("int")
		} else if alTruthy(xarStrEq2(s, "num", "number")) {
			return alSym("num")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Walk every form for an `int`, `num` or `number` symbol outside call-head and quoted positions,
// returning `(values uses-int uses-num)` straight from the AST (comments and strings never count).
func xarNumTypeUses(forms any) any {
	return xarNumUsesLoop(forms, nil, nil)
}

// Worklist walk of `xar-num-type-uses`.
// local
func xarNumUsesLoop(todo any, ui any, un any) any {
	if (todo == nil) {
		return alValues(ui, un)
	} else if (!pairp(todo)) {
		return alValues(ui, un)
	} else {
		x := alHead(todo)
		if symbolp(x) {
			k := xarNumKindOfType(x)
			return xarNumUsesLoop(
				alTail(todo),
				alOr(ui, func() any { return alEq(k, alSym("int")) }),
				alOr(un, func() any { return alEq(k, alSym("num")) }),
			)
		} else if (pairp(x) && symbolp(alHead(x)) && alTruthy(xarStrEq2(alStr(alHead(x)), "quote", "quasiquote"))) {
			return xarNumUsesLoop(alTail(todo), ui, un)
		} else if (pairp(x) && symbolp(alHead(x))) {
			return xarNumUsesLoop(xarAppendFast(xarStripNonlist0(alTail(x)), alTail(todo)), ui, un)
		} else if pairp(x) {
			return xarNumUsesLoop(xarAppendFast(xarStripNonlist0(x), alTail(todo)), ui, un)
		} else {
			return xarNumUsesLoop(alTail(todo), ui, un)
		}
	}
}

// Proper-list prefix of a possibly dotted list.
// local
func xarStripNonlist0(xs any) any {
	if pairp(xs) {
		return alCons(alHead(xs), xarStripNonlist0(alTail(xs)))
	} else {
		return nil
	}
}

// Header name of a definition form, lowercased, or `""`.
// local
func xarNpDefName(f any) string {
	h := alHead(alTail(f))
	if symbolp(h) {
		return stringDowncase(alStr(h))
	} else if (pairp(h) && symbolp(alHead(h))) {
		return stringDowncase(alStr(alHead(h)))
	} else {
		return ""
	}
}

// True for a `def`/`def-`/`defun`/`defun-local` form with a parameter list.
// local
func xarNpDefP(f any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		(alTruthy(xarStrEq2(alStr(alHead(f)), "def", "def-")) ||
			alTruthy(xarStrEq2(alStr(alHead(f)), "defun", "defun-local"))) &&
		pairp(alTail(f)) &&
		pairp(alTail(alTail(f))))
}

// Return kind and per-parameter kinds of a definition, the call-site facts the pass needs.
// local
func xarNpSig(f any) any {
	params := alHead(alTail(alTail(f)))
	rest := alTail(alTail(alTail(f)))
	rk := func() any {
		if (pairp(rest) &&
			symbolp(alHead(rest)) &&
			alTruthy(xarStrEq2(alStr(alHead(rest)), "->", "|->|")) &&
			pairp(alTail(rest))) {
			return xarNumKindOfType(alHead(alTail(rest)))
		} else {
			return nil
		}
	}()
	return []any{rk, xarNpParamKinds(params, nil)}
}

// Kinds of a parameter list (stopping at `&rest`, whose collected list is never numeric).
// local
func xarNpParamKinds(params any, acc any) any {
	if (!pairp(params)) {
		return reverse(acc)
	} else if (symbolp(alHead(params)) && alEqual(stringDowncase(alStr(alHead(params))), "&rest")) {
		return reverse(acc)
	} else if (pairp(alHead(params)) && pairp(alTail(alHead(params)))) {
		return xarNpParamKinds(alTail(params), alCons(xarNumKindOfType(alHead(alTail(alHead(params)))), acc))
	} else {
		return xarNpParamKinds(alTail(params), alCons(nil, acc))
	}
}

// Collect `fn-low -> #(ret-kind param-kinds)` for every definition (top level and in modules).
// local
func xarNpFtbl(forms any, tbl any) any {
	if (!pairp(forms)) {
		return tbl
	} else if alTruthy(xarNpDefP(alHead(forms))) {
		return xarNpFtbl(alTail(forms), alPut(tbl, xarNpDefName(alHead(forms)), xarNpSig(alHead(forms))))
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alEqual(alStr(alHead(alHead(forms))), "module")) {
		return xarNpFtbl(alTail(forms), xarNpFtbl(alTail(alTail(alHead(forms))), tbl))
	} else {
		return xarNpFtbl(alTail(forms), tbl)
	}
}

// Bind typed parameters to their numeric kinds and shadow untyped ones.
// local
func xarNpBindParams(params any, env any) any {
	if (!pairp(params)) {
		return env
	} else if symbolp(alHead(params)) {
		return xarNpBindParams(alTail(params), alDel(env, stringDowncase(alStr(alHead(params)))))
	} else if (pairp(alHead(params)) && symbolp(alHead(alHead(params))) && pairp(alTail(alHead(params)))) {
		k := xarNumKindOfType(alHead(alTail(alHead(params))))
		nm := stringDowncase(alStr(alHead(alHead(params))))
		return xarNpBindParams(
			alTail(params),
			func() any { if (k == nil) { return alDel(env, nm) }; return alPut(env, nm, k) }(),
		)
	} else {
		return xarNpBindParams(alTail(params), env)
	}
}

// Helper symbol for one checked operation (`al-int-add`, `al-num-mul`, ...).
// local
func xarNpOpSym(kind string, op string) any {
	return alSym(alCat("al-", kind, "-", xarNpOpName(op)))
}

// Name of an arithmetic operator inside a helper symbol.
// local
func xarNpOpName(op string) string {
	if alEqual(op, "+") {
		return "add"
	} else if alEqual(op, "-") {
		return "sub"
	} else {
		return "mul"
	}
}

// Fold operands left-associatively into nested binary helper calls.
// local
func xarNpFold(hs any, args any) any {
	if (alTail(args) == nil) {
		return alHead(args)
	} else {
		return xarNpFold(hs, alCons([]any{hs, alHead(args), alHead(alTail(args))}, alTail(alTail(args))))
	}
}

// Wrap a Rust value bound for a `num` slot in `al-num-from` unless it is already a `num`.
// local
func xarNpNumArg(e any, k any, lang string) any {
	if (alEqual(lang, "rust") && (!(alEq(k, alSym("num"))))) {
		return []any{alSym("al-num-from"), e}
	} else {
		return e
	}
}

// Rewrite a list of expressions, returning `(values exprs kinds)`.
// local
func xarNpList(xs any, env any, ftbl any, lang string, accE any, accK any) (any, any) {
	if (!pairp(xs)) {
		return reverse(accE), reverse(accK)
	} else {
		e, k := xarNpExpr(alHead(xs), env, ftbl, lang)
		return xarNpList(alTail(xs), env, ftbl, lang, alCons(e, accE), alCons(k, accK))
	}
}

// Rewrite call arguments for a callee whose parameters have numeric kinds (Rust `num` slots).
// local
func xarNpCallArgs(es any, ks any, pks any, lang string, acc any) any {
	if (es == nil) {
		return reverse(acc)
	} else {
		return xarNpCallArgs(
			alTail(es),
			alTail(ks),
			func() any { if pairp(pks) { return alTail(pks) }; return nil }(),
			lang,
			alCons(func() any { if (pairp(pks) && alEq(alHead(pks), alSym("num"))) { return xarNpNumArg(alHead(es), alHead(ks), lang) }; return alHead(es) }(), acc),
		)
	}
}

// Rewrite `let`/`let*`/`par-let` bindings, threading numeric kinds into the body environment.
// local
func xarNpBindings(bs any, env0 any, env any, ftbl any, lang string, seq bool, acc any) (any, any) {
	if (!pairp(bs)) {
		return reverse(acc), env
	} else {
		b := alHead(bs)
		if (!(pairp(b) && pairp(alTail(b)))) {
			return xarNpBindings(alTail(bs), env0, env, ftbl, lang, seq, alCons(b, acc))
		} else {
			lhs := alHead(b)
			typed := (pairp(lhs) && symbolp(alHead(lhs)) && pairp(alTail(lhs)))
			nm := func() any {
				if alTruthy(typed) {
					return stringDowncase(alStr(alHead(lhs)))
				} else if symbolp(lhs) {
					return stringDowncase(alStr(lhs))
				} else {
					return ""
				}
			}()
			dk := func() any { if alTruthy(typed) { return xarNumKindOfType(alHead(alTail(lhs))) }; return nil }()
			ie, ik := xarNpExpr(
	alHead(alTail(b)),
	func() any { if alTruthy(seq) { return env }; return env0 }(),
	ftbl,
	lang,
)
			k := func() any { if alTruthy(typed) { return dk }; return ik }()
			ie2 := func() any { if alEq(dk, alSym("num")) { return xarNpNumArg(ie, ik, lang) }; return ie }()
			env2 := func() any {
				if alEqual(nm, "") {
					return env
				} else if (k == nil) {
					return alDel(env, nm)
				} else {
					return alPut(env, nm, k)
				}
			}()
			return xarNpBindings(
				alTail(bs),
				env0,
				env2,
				ftbl,
				lang,
				seq,
				alCons(alCons(lhs, alCons(ie2, alTail(alTail(b)))), acc),
			)
		}
	}
}

// Rewrite one expression, returning `(values expr kind)`: arithmetic touching a `num` operand calls
// the checked `al-num-*` helpers in every non-JS target, arithmetic touching an `int` operand calls the
// checked `al-int-*` helpers in the fixed-width targets (Rust, Go, C++20), and Rust `num` slots get
// explicit conversions. JavaScript and TypeScript need none: BigInt and Number already behave so.
func xarNpExpr(e any, env any, ftbl any, lang string) any {
	if (symbolp(e) && (!(e == nil)) && (!(alEq(e, true)))) {
		return alValues(e, alMapGetOr(env, stringDowncase(alStr(e)), nil))
	} else if (!pairp(e)) {
		return alValues(e, nil)
	} else if (!symbolp(alHead(e))) {
		es, _ks := xarNpList(e, env, ftbl, lang, nil, nil)
		return alValues(es, nil)
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		if alTruthy(xarStrEq2(hn, "quote", "quasiquote")) {
			return alValues(e, nil)
		} else if ((alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*")) &&
			pairp(alTail(e)) &&
			alTruthy(xarProperListP(e))) {
			es, ks := xarNpList(alTail(e), env, ftbl, lang, nil, nil)
			hasNum := xarStrInListP(
				"num",
				xarMapList(
					ks,
					func(k any) any {
						if (k == nil) {
							return ""
						} else {
							return alStr(k)
						}
					},
				),
			)
			hasInt := xarStrInListP(
				"int",
				xarMapList(
					ks,
					func(k any) any {
						if (k == nil) {
							return ""
						} else {
							return alStr(k)
						}
					},
				),
			)
			fixed := xarStrEq2(lang, "rust", "go")
			intOk := alOr(fixed, func() any { return alEqual(lang, "cpp") })
			args := func() any { if (alEqual(hn, "-") && (alTail(es) == nil)) { return alCons(0, es) }; return es }()
			if alTruthy(hasNum) {
				return alValues(xarNpFold(xarNpOpSym("num", hn), args), alSym("num"))
			} else if (alTruthy(hasInt) && alTruthy(intOk)) {
				return alValues(xarNpFold(xarNpOpSym("int", hn), args), alSym("int"))
			} else if alTruthy(hasInt) {
				return alValues(alCons(alHead(e), es), alSym("int"))
			} else {
				return alValues(alCons(alHead(e), es), nil)
			}
		} else if (alEqual(lang, "go") &&
			(alTruthy(xarStrEq2(hn, "<", ">")) || alTruthy(xarStrEq2(hn, "<=", ">="))) &&
			pairp(alTail(e)) &&
			pairp(alTail(alTail(e))) &&
			(alTail(alTail(alTail(e))) == nil)) {
			es, ks := xarNpList(alTail(e), env, ftbl, lang, nil, nil)
			if (alEq(alHead(ks), alSym("num")) || alEq(alHead(alTail(ks)), alSym("num"))) {
				return alValues(alCons(alSym(alCat("al-num-", func() any {
					if alEqual(hn, "<") {
						return "lt"
					} else if alEqual(hn, ">") {
						return "gt"
					} else if alEqual(hn, "<=") {
						return "le"
					} else {
						return "ge"
					}
				}())), es), nil)
			} else {
				return alValues(alCons(alHead(e), es), nil)
			}
		} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
			pairp(alTail(e)) &&
			alTruthy(xarProperListP(alHead(alTail(e))))) {
			bs, env2 := xarNpBindings(alHead(alTail(e)), env, env, ftbl, lang, alEqual(hn, "let*"), nil)
			body, ks := xarNpList(alTail(alTail(e)), env2, ftbl, lang, nil, nil)
			return alValues(alCons(alHead(e), alCons(bs, body)), func() any { if (ks == nil) { return nil }; return xarListLast(ks) }())
		} else if (alEqual(hn, "lambda") && pairp(alTail(e))) {
			body, _ks := xarNpList(alTail(alTail(e)), xarNpBindParams(alHead(alTail(e)), env), ftbl, lang, nil, nil)
			return alValues(alCons(alHead(e), alCons(alHead(alTail(e)), body)), nil)
		} else if alTruthy(xarNpDefP(e)) {
			return alValues(xarNpDef(e, env, ftbl, lang), nil)
		} else if (alEqual(hn, "if") && pairp(alTail(e))) {
			es, ks := xarNpList(alTail(e), env, ftbl, lang, nil, nil)
			return alValues(alCons(alHead(e), es), func() any {
				if pairp(alTail(ks)) {
					return alOr(
						alHead(alTail(ks)),
						func() any {
							return func() any { if pairp(alTail(alTail(ks))) { return alHead(alTail(alTail(ks))) }; return nil }()
						},
					)
				} else {
					return nil
				}
			}())
		} else if alEqual(hn, "progn") {
			es, ks := xarNpList(alTail(e), env, ftbl, lang, nil, nil)
			return alValues(alCons(alHead(e), es), func() any { if (ks == nil) { return nil }; return xarListLast(ks) }())
		} else if alHas(ftbl, hn) {
			es, ks := xarNpList(alTail(e), env, ftbl, lang, nil, nil)
			sig := alGet(ftbl, hn)
			return alValues(alCons(alHead(e), xarNpCallArgs(es, ks, alAt(sig, 1), lang, nil)), alAt(sig, 0))
		} else if alTruthy(xarProperListP(e)) {
			es, _ks := xarNpList(alTail(e), env, ftbl, lang, nil, nil)
			return alValues(alCons(alHead(e), es), nil)
		} else {
			return alValues(e, nil)
		}
	}
}

// Rewrite one definition's body under its typed parameters, converting a Rust `num` function's
// non-`num` tail value with `al-num-from`.
func xarNpDef(f any, env any, ftbl any, lang string) any {
	params := alHead(alTail(alTail(f)))
	rest := alTail(alTail(alTail(f)))
	hasRet := alAnd(
		pairp(rest),
		func() any {
			return alAnd(
				symbolp(alHead(rest)),
				func() any {
					return alAnd(xarStrEq2(alStr(alHead(rest)), "->", "|->|"), func() any { return pairp(alTail(rest)) })
				},
			)
		},
	)
	rk := func() any { if alTruthy(hasRet) { return xarNumKindOfType(alHead(alTail(rest))) }; return nil }()
	pre := func() any { if alTruthy(hasRet) { return []any{alHead(rest), alHead(alTail(rest))} }; return nil }()
	tail := func() any { if alTruthy(hasRet) { return alTail(alTail(rest)) }; return rest }()
	env2 := xarNpBindParams(params, env)
	es, ks := xarNpList(tail, env2, ftbl, lang, nil, nil)
	es2 := func() any {
		if (alEq(rk, alSym("num")) &&
			alEqual(lang, "rust") &&
			pairp(es) &&
			(!(alEq(xarListLast(ks), alSym("num"))))) {
			return xarAppendFast(xarNpButlast(es, nil), []any{[]any{alSym("al-num-from"), xarListLast(es)}})
		} else {
			return es
		}
	}()
	return alCons(alHead(f), alCons(alHead(alTail(f)), alCons(params, xarAppendFast(pre, es2))))
}

// All elements of a proper list except its last.
// local
func xarNpButlast(xs any, acc any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return reverse(acc)
	} else {
		return xarNpButlast(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Rewrite the definitions of one scope: top-level and module definitions, impl members and trait
// default bodies.
// local
func xarNpForms(forms any, ftbl any, lang string) any {
	return xarMapList(
		forms,
		func(f any) any {
			if alTruthy(xarNpDefP(f)) {
				return xarNpDef(f, map[any]any{}, ftbl, lang)
			} else if (pairp(f) &&
				symbolp(alHead(f)) &&
				alTruthy(xarStrEq2(alStr(alHead(f)), "impl", "trait")) &&
				pairp(alTail(f))) {
				return alCons(alHead(f), alCons(alHead(alTail(f)), xarMapList(
					alTail(alTail(f)),
					func(d any) any {
						if alTruthy(xarNpDefP(d)) {
							return xarNpDef(d, map[any]any{}, ftbl, lang)
						} else {
							return d
						}
					},
				)))
			} else if (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "module") && pairp(alTail(f))) {
				return alCons(alHead(f), alCons(alHead(alTail(f)), xarNpForms(alTail(alTail(f)), ftbl, lang)))
			} else {
				return f
			}
		},
	)
}

// Wave-T11 numeric pass: route arithmetic on `int` / `num` values through checked helpers so no
// target silently wraps or mixes an exact integer with an f64 (only when the program uses them).
func xarT11NumPass(forms any, lang string) any {
	if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return forms
	} else {
		ui, un := xarNumTypeUses(forms)
		if (!(alTruthy(ui) || alTruthy(un))) {
			return forms
		} else {
			return xarNpForms(forms, xarNpFtbl(forms, map[any]any{}), lang)
		}
	}
}

// Stable reorder moving dispatch entries whose head label (read by `label-of`) is `num`/`number`
// after all others, so the any-number impl never shadows an `int`, `i64` or `f64` impl.
func xarNumImplsLast(xs any, labelOf any) any {
	return xarAppendFast(
		xarFilter(
			xs,
			func(x any) any {
				return (!(alTruthy(xarStrEq2(labelOf(x), "num", "number"))))
			},
		),
		xarFilter(
			xs,
			func(x any) any {
				return xarStrEq2(labelOf(x), "num", "number")
			},
		),
	)
}

// Prepare a program for one target: desugar default methods, route `int`/`num` arithmetic through
// checked helpers, and return `(values forms info)`, where `info` maps `norms` (user names), `ui` /
// `un` (whether `int` / `num` types appear) and `helpers` (checked helpers called) read off the AST.
func xarT11Prepare(forms any, lang string) (any, any) {
	norms := xarUserNorms(forms)
	ui, un := xarNumTypeUses(forms)
	out := xarT11NumPass(xarT11Desugar(forms, lang), lang)
	return out, alPut(alPut(alPut(alPut(map[any]any{}, "norms", norms), "ui", ui), "un", un), "helpers", xarT11HelperUses(out, map[any]any{}))
}

// Set of checked-helper stems (`int_add`, `num_from`, ...) called anywhere in the prepared forms,
// read from call heads only, so a string or comment naming a helper never emits it.
// local
func xarT11HelperUses(todo any, acc any) any {
	if (!pairp(todo)) {
		return acc
	} else if (!pairp(alHead(todo))) {
		return xarT11HelperUses(alTail(todo), acc)
	} else {
		x := alHead(todo)
		hd := alHead(x)
		acc2 := func() any { if (symbolp(hd) && (!(xarT11HelperOp(alStr(hd)) == nil))) { return alPut(acc, xarT11HelperStem(alStr(hd)), true) }; return acc }()
		if (symbolp(hd) && alTruthy(xarStrEq2(alStr(hd), "quote", "quasiquote"))) {
			return xarT11HelperUses(alTail(todo), acc2)
		} else {
			return xarT11HelperUses(xarAppendFast(xarStripNonlist0(x), alTail(todo)), acc2)
		}
	}
}

// Helper stem of a checked helper symbol (`al-int-add` -> `int_add`).
// local
func xarT11HelperStem(nm string) string {
	rest := alSub(nm, 3, alLen(nm))
	d := stringFind(rest, "-", 0)
	return alCat(alSub(rest, 0, d), "_", alSub(rest, alWrap((d + 1)), alLen(rest)))
}

// Record the user-name set, the AST facts and the collision-free numeric type names of one target.
func xarT11Stbl(stbl any, info any, lang string) any {
	norms := alGet(info, "norms")
	s0 := alPut(alPut(alPut(alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__user_norms", norms), "__t11_uses_int", alGet(info, "ui")), "__t11_uses_num", alGet(info, "un")), "__t11_helpers", alGet(info, "helpers"))
	intBase := func() any { if alEqual(lang, "rust") { return "AlienInt" }; return "AlInt" }()
	return alPut(alPut(s0, "__t11_int_name", xarFreshName(intBase, norms)), "__t11_num_name", xarFreshName("AlienNum", norms))
}

// Collision-free spelling of a synthesized top-level name in the target (`OrdDefaults`, `Ord_i64`).
func xarT11Fresh(base string, stbl any) string {
	return xarFreshName(
		base,
		func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__user_norms") }(),
	)
}

// Rendered name of the exact-integer type alias in Rust, Go and C++20.
func xarT11IntName(stbl any, lang string) string {
	return alMapGetOr(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__t11_int_name", func() any { if alEqual(lang, "rust") { return "AlienInt" }; return "AlInt" }())
}

// Rendered name of the Rust any-number type.
func xarT11NumName(stbl any) string {
	return alMapGetOr(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__t11_num_name", "AlienNum")
}

// Exact-numeric preamble of one target: the `int`/`num` type aliases the program's types use and the
// checked helpers the prepared AST calls, each stating the target's limit so no answer is silently wrong.
func xarT11NumPrelude(lang string, stbl any) string {
	used := alMapGetOr(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__t11_helpers", map[any]any{})
	anyNum := (alHas(used, "num_add") ||
		alHas(used, "num_sub") ||
		alHas(used, "num_mul") ||
		alHas(used, "num_from") ||
		alHas(used, "num_lt") ||
		alHas(used, "num_gt") ||
		alHas(used, "num_le") ||
		alHas(used, "num_ge"))
	anyInt := (alHas(used, "int_add") || alHas(used, "int_sub") || alHas(used, "int_mul"))
	ui := alOr(
		anyInt,
		func() any {
			return alOr(
				anyNum,
				func() any {
					return alAnd((!(stbl == nil)), func() any { return alGet(stbl, "__t11_uses_int") })
				},
			)
		},
	)
	un := alOr(
		anyNum,
		func() any {
			return alAnd((!(stbl == nil)), func() any { return alGet(stbl, "__t11_uses_num") })
		},
	)
	if alEqual(lang, "rust") {
		return xarT11RustPrelude(stbl, ui, un, anyInt, anyNum)
	} else if alEqual(lang, "cpp") {
		return xarT11CppPrelude(stbl, ui, anyInt, anyNum)
	} else if alEqual(lang, "go") {
		return xarT11GoPrelude(stbl, ui, anyInt, anyNum, used)
	} else if alEqual(lang, "py") {
		if alTruthy(anyNum) {
			return xarT11PyNumHelpers()
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Rust `int`/`num` aliases and checked helpers: `int` is `i128`, `num` an enum of exact integer or f64.
// local
func xarT11RustPrelude(stbl any, ui any, un any, anyInt any, anyNum any) string {
	iname := xarT11IntName(stbl, "rust")
	nname := xarT11NumName(stbl)
	return alCat(func() any { if (alTruthy(ui) || alTruthy(un)) { return alCat("// Alien `int` is an exact integer; this Rust view spells it i128 (", iname, "): int arithmetic is checked and\n", "// panics past the i128 range, and an integer literal outside it is a compile error.\n", "pub type ", iname, " = i128;\n") }; return "" }(), func() any { if (alTruthy(anyInt) || alTruthy(anyNum) || alTruthy(un)) { return alCat(xarT11RustIntFn("add", "checked_add", iname), xarT11RustIntFn("sub", "checked_sub", iname), xarT11RustIntFn("mul", "checked_mul", iname)) }; return "" }(), func() any { if alTruthy(un) { return alCat("// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,\n", "// as Alien raises a type error.\n", "#[derive(Debug, Clone, Copy, PartialEq)]\n", "pub enum ", nname, " {\n    Int(", iname, "),\n    F64(f64),\n}\n", xarT11RustFrom(nname, "i32", alCat("Int(x as ", iname, ")")), xarT11RustFrom(nname, "i64", alCat("Int(x as ", iname, ")")), xarT11RustFrom(nname, "i128", "Int(x)"), xarT11RustFrom(nname, "f64", "F64(x)"), "impl PartialOrd for ", nname, " {\n", "    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {\n", "        match (self, o) {\n", "            (", nname, "::Int(a), ", nname, "::Int(b)) => a.partial_cmp(b),\n", "            (", nname, "::F64(a), ", nname, "::F64(b)) => a.partial_cmp(b),\n", "            _ => panic!(\"Alien num comparison: cannot mix int and f64\"),\n", "        }\n    }\n}\n", "impl std::fmt::Display for ", nname, " {\n", "    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {\n", "        match self {\n            ", nname, "::Int(v) => write!(f, \"{}\", v),\n            ", nname, "::F64(v) => write!(f, \"{:?}\", v),\n        }\n    }\n}\n", "pub fn al_num_from<T: Into<", nname, ">>(x: T) -> ", nname, " {\n    x.into()\n}\n", "pub fn al_num_arith(a: ", nname, ", b: ", nname, ", op: char) -> ", nname, " {\n", "    match (a, b) {\n", "        (", nname, "::Int(x), ", nname, "::Int(y)) => ", nname, "::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),\n", "        (", nname, "::F64(x), ", nname, "::F64(y)) => ", nname, "::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),\n", "        _ => panic!(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\"),\n", "    }\n}\n", xarT11RustNumFn("add", "+", "Add", nname), xarT11RustNumFn("sub", "-", "Sub", nname), xarT11RustNumFn("mul", "*", "Mul", nname)) }; return "" }(), func() any { if (alTruthy(ui) || alTruthy(un)) { return "\n" }; return "" }())
}

// One checked Rust `int` helper.
// local
func xarT11RustIntFn(op string, chk string, iname string) string {
	return alCat("pub fn al_int_", op, "(a: impl Into<", iname, ">, b: impl Into<", iname, ">) -> ", iname, " {\n", "    a.into().", chk, "(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")\n}\n")
}

// One `From` conversion into the Rust `num` enum.
// local
func xarT11RustFrom(nname string, src string, a string) string {
	return alCat("impl From<", src, "> for ", nname, " {\n    fn from(x: ", src, ") -> Self {\n        ", nname, "::", a, "\n    }\n}\n")
}

// One Rust `num` helper plus its operator impl.
// local
func xarT11RustNumFn(op string, symOp string, tr string, nname string) string {
	return alCat("pub fn al_num_", op, "(a: impl Into<", nname, ">, b: impl Into<", nname, ">) -> ", nname, " {\n", "    al_num_arith(a.into(), b.into(), '", symOp, "')\n}\n", "impl std::ops::", tr, " for ", nname, " {\n    type Output = ", nname, ";\n", "    fn ", op, "(self, o: ", nname, ") -> ", nname, " {\n        al_num_arith(self, o, '", symOp, "')\n    }\n}\n")
}

// C++20 `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `AlVal`.
// local
func xarT11CppPrelude(stbl any, ui any, anyInt any, anyNum any) string {
	iname := xarT11IntName(stbl, "cpp")
	return alCat(func() any { if alTruthy(ui) { return alCat("// Alien `int` is an exact integer; this C++20 view spells it as 64-bit ", iname, ": int arithmetic is checked and\n", "// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.\n", "using ", iname, " = int64_t;\n") }; return "" }(), func() any { if (alTruthy(anyInt) || alTruthy(anyNum)) { return alCat(xarT11CppIntFn("add", iname), xarT11CppIntFn("sub", iname), xarT11CppIntFn("mul", iname)) }; return "" }(), func() any { if alTruthy(anyNum) { return alCat("// Alien `num` (any number) is an AlVal holding an int64_t or a double; mixing the two in arithmetic\n", "// throws std::domain_error, as Alien raises a type error.\n", "[[nodiscard]] inline AlVal al_num_arith(const AlVal& a, const AlVal& b, char op) {\n", "  if (a.is_int() && b.is_int()) return AlVal(op == '+' ? al_int_add(a.iv, b.iv) : op == '-' ? al_int_sub(a.iv, b.iv) : al_int_mul(a.iv, b.iv));\n", "  if (a.is_f64() && b.is_f64()) return AlVal(op == '+' ? a.fv + b.fv : op == '-' ? a.fv - b.fv : a.fv * b.fv);\n", "  throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");\n", "}\n", "[[nodiscard]] inline AlVal al_num_add(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '+'); }\n", "[[nodiscard]] inline AlVal al_num_sub(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '-'); }\n", "[[nodiscard]] inline AlVal al_num_mul(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '*'); }\n") }; return "" }(), func() any { if alTruthy(ui) { return "\n" }; return "" }())
}

// One checked C++20 `int` helper.
// local
func xarT11CppIntFn(op string, iname string) string {
	return alCat("[[nodiscard]] inline ", iname, " al_int_", op, "(", iname, " a, ", iname, " b) {\n", "  ", iname, " r;\n", "  if (__builtin_", op, "_overflow(a, b, &r)) throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");\n", "  return r;\n}\n")
}

// Go `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `any`.
// local
func xarT11GoPrelude(stbl any, ui any, anyInt any, anyNum any, used any) string {
	iname := xarT11IntName(stbl, "go")
	return alCat(func() any { if alTruthy(ui) { return alCat("// Alien `int` is an exact integer; this Go view spells it as 64-bit ", iname, ": int arithmetic is checked and\n", "// panics past the int64 range, and an integer literal beyond it is a compile error.\n", "type ", iname, " = int64\n\n") }; return "" }(), func() any { if (alTruthy(anyInt) || alTruthy(anyNum)) { return alCat("func alIntAdd(a, b ", iname, ") ", iname, " {\n\tr := a + b\n\tif (b > 0 && r < a) || (b < 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n", "func alIntSub(a, b ", iname, ") ", iname, " {\n\tr := a - b\n\tif (b < 0 && r < a) || (b > 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n", "func alIntMul(a, b ", iname, ") ", iname, " {\n\tif a == 0 || b == 0 {\n\t\treturn 0\n\t}\n\tr := a * b\n", "\tif r/b != a || (a == -1 && b == -1<<63) || (b == -1 && a == -1<<63) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n") }; return "" }(), func() any { if alTruthy(anyNum) { return alCat("// Alien `num` (any number) is an any holding an int64 or a float64; mixing the two panics, as Alien raises a type error.\n", "func alNumInt(x any) (", iname, ", bool) {\n\tswitch v := x.(type) {\n\tcase int64:\n\t\treturn v, true\n\tcase int:\n\t\treturn ", iname, "(v), true\n\t}\n\treturn 0, false\n}\n\n", "func alNumArith(a, b any, op byte) any {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn alIntAdd(ai, bi)\n\t\tcase '-':\n\t\t\treturn alIntSub(ai, bi)\n\t\t}\n\t\treturn alIntMul(ai, bi)\n\t}\n", "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn af + bf\n\t\tcase '-':\n\t\t\treturn af - bf\n\t\t}\n\t\treturn af * bf\n\t}\n", "\tpanic(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\")\n}\n\n", "func alNumAdd(a, b any) any { return alNumArith(a, b, '+') }\n\n", "func alNumSub(a, b any) any { return alNumArith(a, b, '-') }\n\n", "func alNumMul(a, b any) any { return alNumArith(a, b, '*') }\n\n") }; return "" }(), func() any {
		if (alHas(used, "num_lt") ||
			alHas(used, "num_gt") ||
			alHas(used, "num_le") ||
			alHas(used, "num_ge")) {
			return alCat("func alNumCmp(a, b any) int {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tif ai < bi {\n\t\t\treturn -1\n\t\t} else if ai > bi {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n", "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tif af < bf {\n\t\t\treturn -1\n\t\t} else if af > bf {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n", "\tpanic(\"Alien num comparison: cannot mix int and f64\")\n}\n\n", "func alNumLt(a, b any) bool { return alNumCmp(a, b) < 0 }\n\n", "func alNumGt(a, b any) bool { return alNumCmp(a, b) > 0 }\n\n", "func alNumLe(a, b any) bool { return alNumCmp(a, b) <= 0 }\n\n", "func alNumGe(a, b any) bool { return alNumCmp(a, b) >= 0 }\n\n")
		} else {
			return ""
		}
	}())
}

// Python checked `num` helpers: mixing an int with a float raises TypeError, as Alien does.
// local
func xarT11PyNumHelpers() string {
	return alCat("def _al_num_chk(a, b):  # Alien `num`: an exact int or a float; mixing the two is a type error as in Alien\n", "    if isinstance(a, bool) or isinstance(b, bool) or (type(a) is float) != (type(b) is float):\n", "        raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")\n", "def al_num_add(a, b): _al_num_chk(a, b); return a + b\n", "def al_num_sub(a, b): _al_num_chk(a, b); return a - b\n", "def al_num_mul(a, b): _al_num_chk(a, b); return a * b\n")
}

// Erlang checked `num` helpers appended after the module's functions when the prepared AST calls them.
func xarT11ErlNumHelpers(info any) string {
	if (!(alTruthy(func() any {
		h := alGet(info, "helpers")
		return (alHas(h, "num_add") || alHas(h, "num_sub") || alHas(h, "num_mul"))
	}()))) {
		return ""
	} else {
		return alCat("%% Alien `num`: an exact integer or a float; mixing the two is a type error as in Alien\n", "al_num_add(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A + B;\n", "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n", "al_num_sub(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A - B;\n", "al_num_sub(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n", "al_num_mul(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A * B;\n", "al_num_mul(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n")
	}
}

// Parameter list, return marker and return type of a definition, the pieces a generated forwarder or
// interface method reuses verbatim.
func xarDefSigParts(d any) (any, any, any) {
	params := xarStripRestMarker(alHead(alTail(alTail(d))), nil)
	rest := alTail(alTail(alTail(d)))
	hasRet, rawRet, _hc, _cs, _rq, _en, _dc, _body := xarSplitDefunPartsEv(rest, nil)
	return params, hasRet, rawRet
}

// Recognize a `!`-prefixed symbol in a type-argument position (a static capability `!io`, a declared
// `!e` effect variable, or a `!Type` uniqueness sigil), which is the only shape an effect argument takes.
func xarBangSymP(x any) bool {
	return (symbolp(x) &&
		alTruthy(func() any {
			s := alStr(x)
			return ((alLen(s) > 1) && (alAt(s, 0) == 33))
		}()))
}

// Lowercased name of a `!`-prefixed symbol with the sigil removed (`!fs-ro` -> `fs-ro`).
func xarBangSymName(x any) string {
	s := alStr(x)
	return stringDowncase(alSub(s, 1, alLen(s)))
}

// Recognize a static capability argument (`!io`, `!fs-ro`, ...) applied to an effect-parameterized type.
func xarCapTypeArgP(x any) bool {
	return (alTruthy(xarBangSymP(x)) && alTruthy(xarCapNameValidP(xarBangSymName(x))))
}

// Recognize an effect argument filling a slot the applied header does not resolve: when the type constructor is
// imported or otherwise unknown, a `!`-symbol naming one of the enclosing function's declared effect variables is
// an effect argument, never a value type (a `!Node` uniqueness sigil names no effect variable and stays a value).
func xarEvsetEffArgP(a any, tp any, evset any) bool {
	return (alEqual(tp, "") &&
		(!(evset == nil)) &&
		alTruthy(xarBangSymP(a)) &&
		alHas(evset, stringDowncase(alStr(a))))
}

// Recognize built-in Alien type constructors whose arguments must never be stripped as user effect arguments.
func xarBuiltinTypeCtorP(hn string) bool {
	return (alEqual(hn, "?") ||
		alEqual(hn, "or") ||
		alEqual(hn, "tuple") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "pid") ||
		alEqual(hn, "list") ||
		alEqual(hn, "vec") ||
		alEqual(hn, "pvec") ||
		alEqual(hn, "map") ||
		alEqual(hn, "pair") ||
		alEqual(hn, "fn") ||
		alEqual(hn, "function") ||
		alEqual(hn, "struct") ||
		alTruthy(xarPrimVecHeadP(hn)))
}

// Recognize one erased effect argument of a type application: a capability (`!io`), a capability set
// (`(!io !fs)`), the pure spec `()` (on declared effect slots or unresolved constructors), any `!`-symbol
// filling a declared `!e` slot of the applied header, or a declared effect variable applied to an unresolved constructor.
func xarEffTypeArgP(a any, tp any, evset any) bool {
	tpEff := alAnd(stringp(tp), func() any { return xarEffVarStrP(tp) })
	if alTruthy(xarBangSymP(a)) {
		return (alTruthy(xarCapTypeArgP(a)) || alTruthy(tpEff) || alTruthy(xarEvsetEffArgP(a, tp, evset)))
	} else if (a == nil) {
		return (alTruthy(tpEff) || alEqual(tp, ""))
	} else if (pairp(a) && alTruthy(xarProperListP(a)) && alTruthy(xarAllP(a, xarEffSymValidP))) {
		return true
	} else {
		return nil
	}
}

// Walk a type application's arguments against the applied declaration's header parameters in
// lockstep, dropping every argument that fills an `!e` effect slot (or names a capability directly).
func xarStripEffArgsLoop(args any, tps any, evset any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		tp := func() any { if pairp(tps) { return alHead(tps) }; return "" }()
		remTps := func() any { if pairp(tps) { return alTail(tps) }; return nil }()
		if alTruthy(xarEffTypeArgP(a, tp, evset)) {
			return xarStripEffArgsLoop(alTail(args), remTps, evset, acc)
		} else {
			return xarStripEffArgsLoop(alTail(args), remTps, evset, alCons(a, acc))
		}
	}
}

// Cheap guard: could any argument be an effect spec at all (so the applied header is resolved only
// for the rare effect-parameterized application)?
func xarAnyEffShapedArgP(args any) bool {
	if (!pairp(args)) {
		return nil
	} else if ((alHead(args) == nil) ||
		alTruthy(xarBangSymP(alHead(args))) ||
		(pairp(alHead(args)) &&
			alTruthy(xarProperListP(alHead(args))) &&
			alTruthy(xarAllP(alHead(args), xarEffSymValidP)))) {
		return true
	} else {
		return xarAnyEffShapedArgP(alTail(args))
	}
}

// Erase effect arguments from `(Router !io)` / `(Route str i64 !io)` / `(Router ())` so every target's
// type parameter list carries value types only; built-in constructors, uniqueness sigils (`!vec`, `!Node`),
// and the `compact` view are untouched.
func xarStripEffTypeArgs(args any, hn any, stbl any, modCtx any) any {
	if (alTruthy(xarBuiltinTypeCtorP(hn)) || (!alTruthy(xarAnyEffShapedArgP(args)))) {
		return args
	} else {
		return xarStripEffArgsLoop(args, xarResolveTypeTparams(hn, stbl, modCtx), xarCurEvset(stbl), nil)
	}
}

// Literal natural-number length of a length-indexed vector annotation, or -1 when the argument is
// missing, is not an integer literal, is negative, or exceeds i64 (`(vec T n)` with a symbolic `n`
// stays unindexed).
func xarVecLenLit(x any) int64 {
	if (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= 9223372036854775807)) {
		return x
	} else {
		return -1
	}
}

// Declared length of `(vec T N)` / `(pvec T N)`, or -1 for a plain one-argument vector annotation.
func xarVecTailLen(args any) int64 {
	if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		return xarVecLenLit(alHead(alTail(args)))
	} else {
		return -1
	}
}

// Declared length of a primitive `(f64-vec N)`-style annotation, or -1 when it carries no literal length.
func xarPrimVecLen(args any) int64 {
	if (pairp(args) && (alTail(args) == nil)) {
		return xarVecLenLit(alHead(args))
	} else {
		return -1
	}
}

// Recognize the five length-indexable primitive vector heads (`f64-vec`, `i64-vec`, `f32-vec`, `i32-vec`, `u8-vec`).
func xarPrimVecHeadP(nm string) bool {
	return (alEqual(nm, "f64-vec") ||
		alEqual(nm, "i64-vec") ||
		alEqual(nm, "f32-vec") ||
		alEqual(nm, "i32-vec") ||
		alEqual(nm, "u8-vec"))
}

// `/* len=N */` provenance comment appended to targets whose type system cannot carry the length itself.
func xarLenCmt(n int64) string {
	return alCat(" /* len=", alStr(n), " */")
}

// Element type of a primitive length-indexed vector in Python, JS/TS, or Rust (Rust uses it to build `[T; N]`).
func xarPrimVecElem(nm string, lang string) string {
	if alEqual(nm, "f64-vec") {
		return xarLangCase(lang, "float", "number", "f64")
	} else if alEqual(nm, "f32-vec") {
		return xarLangCase(lang, "float", "number", "f32")
	} else if alEqual(nm, "i64-vec") {
		return xarLangCase(lang, "int", "bigint", "i64")
	} else if alEqual(nm, "i32-vec") {
		return xarLangCase(lang, "int", "number", "i32")
	} else {
		return xarLangCase(lang, "int", "number", "u8")
	}
}

// Go element type of a primitive length-indexed vector, used to build `[]T /* len=N */`.
func xarGoPrimVecElem(nm string) string {
	if alEqual(nm, "f64-vec") {
		return "float64"
	} else if alEqual(nm, "f32-vec") {
		return "float32"
	} else if alEqual(nm, "i64-vec") {
		return "int64"
	} else if alEqual(nm, "i32-vec") {
		return "int32"
	} else {
		return "uint8"
	}
}

// C++20 element type of a primitive length-indexed vector, used to build `std::vector<T> /* len=N */`.
func xarCppPrimVecElem(nm string) string {
	if alEqual(nm, "f64-vec") {
		return "double"
	} else if alEqual(nm, "f32-vec") {
		return "float"
	} else if alEqual(nm, "i64-vec") {
		return "int64_t"
	} else if alEqual(nm, "i32-vec") {
		return "int32_t"
	} else {
		return "uint8_t"
	}
}

// Erlang element type of a primitive length-indexed vector: Erlang lists carry no length, so
// `(f64-vec N)` is the same `list(float())` its unindexed spelling renders as.
func xarErlPrimVecElem(nm string) string {
	if (alEqual(nm, "f64-vec") || alEqual(nm, "f32-vec")) {
		return "float()"
	} else {
		return "integer()"
	}
}

// Convert a declaration's generic type parameters (excluding `!`-prefixed effect variables) into collision-free target identifiers and a scoped lookup map.
func xarDisambigTparams(tps any, kw any, isGo any) (any, any) {
	vtps, _evs := xarPartitionTparams(tps)
	if (vtps == nil) {
		return nil, nil
	} else {
		return xarDisambigTparamsLoop(vtps, kw, isGo, map[any]any{}, nil, map[any]any{})
	}
}

// Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
// sigil).
func xarKnownPrimTypeP(nm0 any) any {
	_ub, nm := xarStripBang(nm0)
	return (alEqual(nm, "i64") ||
		alEqual(nm, "int") ||
		alEqual(nm, "fixnum") ||
		alEqual(nm, "num") ||
		alEqual(nm, "number") ||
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
		alEqual(nm, "tuple") ||
		alEqual(nm, "future") ||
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
			return alAnd(
				((n == 1) || ((n == 2) && (xarVecTailLen(args) >= 0))),
				func() any {
					return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx)
				},
			)
		} else if (alTruthy(isb) && alEqual(hn, "map")) {
			return alAnd((n == 2), func() any { return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) })
		} else if alTruthy(xarPrimVecHeadP(hn)) {
			return ((n == 1) && (xarPrimVecLen(args) >= 0))
		} else if alTruthy(isb) {
			return nil
		} else if (alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			return alAnd(
				((n == 1) || ((n == 2) && (xarVecTailLen(args) >= 0))),
				func() any {
					return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx)
				},
			)
		} else if (alEqual(hn, "list") || alEqual(hn, "?") || alEqual(hn, "future")) {
			return alAnd((n == 1), func() any { return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx) })
		} else if alTruthy(xarStrEq2(hn, "map", "pair")) {
			return alAnd((n == 2), func() any { return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) })
		} else if alTruthy(xarStrEq2(hn, "values", "tuple")) {
			return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx)
		} else if alEqual(hn, "struct") {
			return alAnd((n == 1), func() any { return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx) })
		} else if alEqual(hn, "or") {
			return alAnd((n >= 2), func() any { return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) })
		} else if alEqual(hn, "pid") {
			return alAnd((n == 1), func() any { return xarIsTypeExprCtxP(alHead(args), stbl, tpset, modCtx) })
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			return alAnd(
				alOr(
					(n == 2),
					func() any {
						return alAnd((n == 3), func() any { return xarEffSpecValidP(alHead(alTail(alTail(args)))) })
					},
				),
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
			lowhd := stringDowncase(alStr(alHead(ty)))
			tps := xarResolveTypeTparams(lowhd, stbl, modCtx)
			vargs := xarStripEffTypeArgs(args, lowhd, stbl, modCtx)
			return alAnd(
				(!(tps == nil)),
				func() any {
					return alAnd(
						(xarProperListLen(vargs) == xarProperListLen(xarValueTparams(tps))),
						func() any {
							return xarIsTypeExprListCtxP(vargs, stbl, tpset, modCtx)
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

// Find the index closing the parenthesis opened at index 0, or -1 when it is never closed.
func xarParenCloseIdx(s any, i any, n any, depth any) any {
	if (i >= n) {
		return -1
	} else if (alAt(s, i) == 40) {
		return xarParenCloseIdx(s, alWrap((i + 1)), n, alWrap((depth + 1)))
	} else if (alAt(s, i) == 41) {
		if (depth <= 1) {
			return i
		} else {
			return xarParenCloseIdx(s, alWrap((i + 1)), n, alWrap((depth - 1)))
		}
	} else {
		return xarParenCloseIdx(s, alWrap((i + 1)), n, depth)
	}
}

// True only when a rendered type string is wrapped in ONE outer parenthesis pair, so a union of two
// parenthesized function types is still parenthesized before `[]` or `| null` is appended.
func xarParenWrappedP(s any) any {
	n := alLen(s)
	return ((n >= 2) && (alAt(s, 0) == 40) && (xarParenCloseIdx(s, 0, n, 0) == alWrap((n - 1))))
}

// Splice a nested closed union's members into its parent so `(or i64 (or str bool))` renders as one
// flat set of alternatives on every target (unions are associative, and Go block comments cannot
// nest).
func xarFlattenOrArgsLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(alHead(xs)) &&
		symbolp(alHead(alHead(xs))) &&
		alTruthy(xarProperListP(alHead(xs))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(xs)))), "or")) {
		return xarFlattenOrArgsLoop(alTail(xs), xarRevAppend(xarFlattenOrArgs(alTail(alHead(xs))), acc))
	} else {
		return xarFlattenOrArgsLoop(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Flatten the member list of a closed union, recursively splicing nested `(or ...)` members.
func xarFlattenOrArgs(xs any) any {
	if alTruthy(xarProperListP(xs)) {
		return xarFlattenOrArgsLoop(xs, nil)
	} else {
		return xs
	}
}

// Recognize the `nil` member of a closed union, written either as the empty list or as the bare
// symbol `nil`, so `(or T nil)` can be hoisted into the nullable wrapper every target spells itself.
func xarTyNilMemberP(x any) any {
	return ((x == nil) || (symbolp(x) && alEqual(stringDowncase(alStr(x)), "nil")))
}

// Partition a flattened union member list into "saw a nil member" plus the surviving members.
func xarOrSplitNilLoop(xs any, has any, acc any) any {
	if (!pairp(xs)) {
		return alValues(has, reverse(acc))
	} else if alTruthy(xarTyNilMemberP(alHead(xs))) {
		return xarOrSplitNilLoop(alTail(xs), true, acc)
	} else {
		return xarOrSplitNilLoop(alTail(xs), has, alCons(alHead(xs), acc))
	}
}

// Recognize the nullable wrapper `(? T)` so a canonicalized union never nests two of them.
func xarTyOptP(ty any) any {
	return (pairp(ty) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		alEqual(alStr(alHead(ty)), "?") &&
		pairp(alTail(ty)))
}

// Canonicalize a closed union that lists `nil` among its members into the nullable wrapper `(? T)`,
// so every target emits its own idiomatic nullable spelling instead of falling back to the dynamic
// `Any`/`unknown`/`AlienVal`/`any` type that a literal `nil` alternative would otherwise force.
func xarCanonOrNilTy(ty any) any {
	if (!(pairp(ty) && symbolp(alHead(ty)) && (!(alHead(ty) == nil)) && alTruthy(xarProperListP(ty)))) {
		return ty
	} else {
		hn := stringDowncase(alStr(alHead(ty)))
		if alEqual(hn, "or") {
			hasNil, mems := xarOrSplitNilLoop(xarFlattenOrArgs(alTail(ty)), nil, nil)
			if (!alTruthy(hasNil)) {
				return ty
			} else {
				base := func() any {
					if (mems == nil) {
						return nil
					} else if (alTail(mems) == nil) {
						return alHead(mems)
					} else {
						return alCons(alSym("or"), mems)
					}
				}()
				if (base == nil) {
					return nil
				} else {
					return []any{alSym("?"), xarCanonOrNilTy(base)}
				}
			}
		} else if (alEqual(hn, "?") && pairp(alTail(ty))) {
			inner := xarCanonOrNilTy(alHead(alTail(ty)))
			if alTruthy(xarTyOptP(inner)) {
				return inner
			} else if alEq(inner, alHead(alTail(ty))) {
				return ty
			} else {
				return []any{alSym("?"), inner}
			}
		} else {
			return ty
		}
	}
}

// Resolve a bare, non-generic type-alias name to the type expression it was declared with, honoring
// module-qualified names, the enclosing module, and unqualified imports; nil when it names no alias.
func xarTypeAliasTarget(ty any, env any, stbl any) any {
	if ((stbl == nil) || (ty == nil) || (!symbolp(ty))) {
		return nil
	} else {
		raw := alStr(ty)
		n := alLen(raw)
		sl := xarLastSlashLoop(raw, 0, n, -1)
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(raw, 0, sl))
			meml := stringDowncase(alSub(raw, alWrap((sl + 1)), n))
			al := func() any { if (env == nil) { return nil }; return xarEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			return alGet(stbl, alCat("__type_target_", tm, "/", meml))
		} else {
			low := stringDowncase(raw)
			cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
			hitCm := func() any { if (cm == nil) { return nil }; return alGet(stbl, alCat("__type_target_", cm, "/", low)) }()
			if (!(hitCm == nil)) {
				return hitCm
			} else {
				uq := func() any { if (env == nil) { return nil }; return xarEnvUnqual(env) }()
				tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
				hitUq := func() any { if (tm == nil) { return nil }; return alGet(stbl, alCat("__type_target_", tm, "/", low)) }()
				if (!(hitUq == nil)) {
					return hitUq
				} else {
					return alGet(stbl, alCat("__type_target_", low))
				}
			}
		}
	}
}

// Follow a chain of bare type aliases to the underlying type expression, bounded so a cyclic
// declaration can never spin, and returning the original expression when nothing resolves.
func xarExpandTyAlias(ty any, env any, stbl any, depth any) any {
	if (depth <= 0) {
		return ty
	} else {
		tgt := xarTypeAliasTarget(ty, env, stbl)
		if (tgt == nil) {
			return ty
		} else {
			return xarExpandTyAlias(tgt, env, stbl, alWrap((depth - 1)))
		}
	}
}

// Drop duplicate rendered union alternatives, preserving first-occurrence order, so targets that
// collapse several Alien types onto one spelling (`sym` and `str` both become `str` in Python) do
// not print that spelling twice.
func xarDedupStrsLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if alHas(seen, alHead(xs)) {
		return xarDedupStrsLoop(alTail(xs), seen, acc)
	} else {
		return xarDedupStrsLoop(alTail(xs), alPut(seen, alHead(xs), true), alCons(alHead(xs), acc))
	}
}

// Deduplicate a list of rendered type strings in declaration order.
func xarDedupStrs(xs any) any {
	return xarDedupStrsLoop(xs, map[any]any{}, nil)
}

// Remove `/* ... */` spans from a rendered type string so a nested union comment never lands inside
// an enclosing union comment (block comments nest in neither Go nor C++).
func xarStripBlkCmts(s any) any {
	i := stringFind(s, "/*", 0)
	if (i < 0) {
		return s
	} else {
		e := stringFind(s, "*/", alWrap((i + 2)))
		if (e < 0) {
			return s
		} else {
			return xarStripBlkCmts(alCat(xarTrim(alSub(s, 0, i)), alSub(s, alWrap((e + 2)), alLen(s))))
		}
	}
}

// Strip embedded block comments from every rendered union alternative in order.
func xarStripBlkCmtsList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xarStripBlkCmtsList(alTail(xs), alCons(xarStripBlkCmts(alHead(xs)), acc))
	}
}

// Render a list of Alien type expressions into target-language type strings in order.
func xarRenderTypeListIn(tys any, lang any, kw any, env any, stbl any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xarRenderTypeListIn(
			alTail(tys),
			lang,
			kw,
			env,
			stbl,
			alCons(xarRenderTypeIn(alHead(tys), lang, kw, env, stbl), acc),
		)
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
		return xarTsFnArgsLoop(
			alTail(tys),
			alWrap((idx + 1)),
			alCons(alCat("a", alStr(idx), ": ", alHead(tys)), acc),
		)
	}
}

// Translate an Alien type expression (primitives, typed arrays, containers, closed unions, typed
// actor handles, `values`, `fn`, user/generic types) into Python, TS, or Rust syntax.
func xarRenderTypeIn(ty0 any, lang any, kw any, env any, stbl any) any {
	ty := xarCanonOrNilTy(ty0)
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
		} else if alTruthy(xarStrEq2(nm, "i64", "fixnum")) {
			return xarLangCase(lang, "int", "bigint", "i64")
		} else if alEqual(nm, "int") {
			return xarLangCase(lang, "int", "bigint", xarT11IntName(stbl, "rust"))
		} else if alTruthy(xarStrEq2(nm, "num", "number")) {
			return xarLangCase(lang, "int | float", "(bigint | number)", xarT11NumName(stbl))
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
		} else if alEqual(nm, "future") {
			return xarLangCase(lang, "Future[Any]", "Promise<any>", "Future<Value>")
		} else if alEqual(nm, "tuple") {
			return xarLangCase(lang, "tuple[Any, ...]", "readonly unknown[]", "Vec<Val>")
		} else if (env == nil) {
			return xarLookupPascal(rawSym, stbl, kw)
		} else {
			return xarLookupPascalIn(rawSym, env, stbl, kw, lang)
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := xarStripEffTypeArgs(alTail(ty), hn, stbl, xarEnvToModCtx(env))
		stblSub := xarStblRustDyn(stbl, lang)
		if alEqual(hn, "?") {
			inner := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			if alEqual(lang, "py") {
				return alCat(inner, " | None")
			} else if alEqual(lang, "js") {
				return alCat("(", inner, " | null)")
			} else if alEqual(lang, "ts") {
				if (alTruthy(xarStrContainsP(inner, "=>")) && (!alTruthy(xarParenWrappedP(inner)))) {
					return alCat("(", inner, ") | null")
				} else {
					return alCat(inner, " | null")
				}
			} else {
				return alCat("Option<", inner, ">")
			}
		} else if alEqual(hn, "tuple") {
			ts := xarRenderTypeListIn(args, lang, kw, env, stblSub, nil)
			return xarLangCase(
				lang,
				func() any { if (ts == nil) { return "tuple[()]" }; return alCat("tuple[", stringJoin(ts, ", "), "]") }(),
				alCat("[", stringJoin(ts, ", "), "]"),
				func() any {
					if (ts == nil) {
						return "()"
					} else if (alTail(ts) == nil) {
						return alCat("(", alHead(ts), ",)")
					} else {
						return alCat("(", stringJoin(ts, ", "), ")")
					}
				}(),
			)
		} else if alEqual(hn, "future") {
			elem := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarLangCase(lang, "Any", "any", "Value") }()
			return xarLangCase(
				lang,
				alCat("Future[", elem, "]"),
				alCat("Promise<", elem, ">"),
				alCat("Future<", elem, ">"),
			)
		} else if (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec")) {
			elem := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			vlen := func() any { if alEqual(hn, "list") { return -1 }; return xarVecTailLen(args) }()
			tsArr := func() any {
				if ((alTruthy(xarStrContainsP(elem, "=>")) ||
						alTruthy(xarStrContainsP(elem, " | ")) ||
						alTruthy(xarStrContainsP(elem, "/*")) ||
						((alLen(elem) >= 9) && alEqual(alSub(elem, 0, 9), "readonly "))) &&
					(!alTruthy(xarParenWrappedP(elem)))) {
					return alCat("readonly (", elem, ")[]")
				} else {
					return alCat("readonly ", elem, "[]")
				}
			}()
			if (vlen < 0) {
				return xarLangCase(lang, alCat("list[", elem, "]"), tsArr, alCat("Vec<", elem, ">"))
			} else if alEqual(lang, "py") {
				return alCat("Annotated[list[", elem, "], ", alStr(vlen), "]")
			} else if alEqual(lang, "js") {
				return alCat("Array<", elem, ">")
			} else if alEqual(lang, "ts") {
				return alCat(tsArr, xarLenCmt(vlen))
			} else {
				return alCat("[", elem, "; ", alStr(vlen), "]")
			}
		} else if alTruthy(xarPrimVecHeadP(hn)) {
			vlen := xarPrimVecLen(args)
			base := xarRenderTypeIn(alHead(ty), lang, kw, env, stbl)
			if (vlen < 0) {
				return base
			} else if alEqual(lang, "py") {
				return alCat("Annotated[", base, ", ", alStr(vlen), "]")
			} else if alEqual(lang, "js") {
				return base
			} else if alEqual(lang, "ts") {
				return alCat(base, xarLenCmt(vlen))
			} else {
				return alCat("[", xarPrimVecElem(hn, lang), "; ", alStr(vlen), "]")
			}
		} else if alEqual(hn, "map") {
			kt := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			vt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarRenderTypeIn(alHead(alTail(args)), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			return xarLangCase(
				lang,
				alCat("dict[", kt, ", ", vt, "]"),
				alCat("ReadonlyMap<", kt, ", ", vt, ">"),
				alCat("HashMap<", kt, ", ", vt, ">"),
			)
		} else if alEqual(hn, "pair") {
			at := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			bt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarRenderTypeIn(alHead(alTail(args)), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			return xarLangCase(
				lang,
				alCat("tuple[", at, ", ", bt, "]"),
				alCat("[", at, ", ", bt, "]"),
				alCat("(", at, ", ", bt, ")"),
			)
		} else if alEqual(hn, "values") {
			ts := xarRenderTypeListIn(args, lang, kw, env, stblSub, nil)
			return xarLangCase(
				lang,
				func() any {
					if (ts == nil) {
						return "tuple[()]"
					} else if (alTail(ts) == nil) {
						return alHead(ts)
					} else {
						return alCat("tuple[", stringJoin(ts, ", "), "]")
					}
				}(),
				func() any { if (pairp(ts) && (alTail(ts) == nil)) { return alHead(ts) }; return alCat("[", stringJoin(ts, ", "), "]") }(),
				func() any {
					if (ts == nil) {
						return "()"
					} else if (alTail(ts) == nil) {
						return alHead(ts)
					} else {
						return alCat("(", stringJoin(ts, ", "), ")")
					}
				}(),
			)
		} else if alTruthy(xarStrEq2(hn, "fn", "function")) {
			ps := func() any { if (pairp(args) && alTruthy(xarProperListP(alHead(args)))) { return xarRenderTypeListIn(alHead(args), lang, kw, env, stblSub, nil) }; return nil }()
			rt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarRenderTypeIn(alHead(alTail(args)), lang, kw, env, stblSub) }; return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub) }()
			rsDyn := (alEqual(lang, "rust") && (!(stbl == nil)) && alHas(stbl, "__rust_dyn_fn"))
			return xarLangCase(
				lang,
				alCat("Callable[[", stringJoin(ps, ", "), "], ", rt, "]"),
				alCat("((", xarTsFnArgsLoop(ps, 0, nil), ") => ", rt, ")"),
				func() any { if alTruthy(rsDyn) { return alCat("Box<dyn Fn(", stringJoin(ps, ", "), ") -> ", rt, ">") }; return alCat("impl Fn(", stringJoin(ps, ", "), ") -> ", rt) }(),
			)
		} else if alEqual(hn, "struct") {
			if (pairp(args) && (alTail(args) == nil)) {
				return xarRenderTypeIn(alHead(args), lang, kw, env, stbl)
			} else {
				return xarRenderTypeIn(alSym("any"), lang, kw, env, stbl)
			}
		} else if alEqual(hn, "or") {
			ts := xarDedupStrs(xarRenderTypeListIn(xarFlattenOrArgs(args), lang, kw, env, stblSub, nil))
			if (ts == nil) {
				return xarRenderTypeIn(alSym("any"), lang, kw, env, stblSub)
			} else if (alTail(ts) == nil) {
				return alHead(ts)
			} else if alEqual(lang, "py") {
				return stringJoin(ts, " | ")
			} else if alEqual(lang, "js") {
				return alCat("(", stringJoin(ts, " | "), ")")
			} else if alEqual(lang, "ts") {
				return stringJoin(ts, " | ")
			} else {
				return alCat("AlienVal<(", stringJoin(ts, ", "), ")>")
			}
		} else if alEqual(hn, "pid") {
			if pairp(args) {
				m := xarRenderTypeIn(alHead(args), lang, kw, env, stblSub)
				if alEqual(lang, "py") {
					return alCat("Pid[", m, "]")
				} else {
					return alCat("Pid<", m, ">")
				}
			} else {
				return "Pid"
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

// Check whether a compound type application carries a module-qualified constructor or an effect-shaped argument
// (e.g. `(ExtRouter !e)`, `(ExtRouter !io)`, `(ExtRouter ())`, `(m/ExtBox i64)`) so single-field structs using
// imported/external parameterized types are never split into two untyped fields.
func xarExtTypeAppP(ty any, evset any) bool {
	return (pairp(ty) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		(!(alEq(alHead(ty), true))) &&
		alTruthy(xarProperListP(ty)) &&
		pairp(alTail(ty)) &&
		alTruthy(func() any {
			hs := alStr(alHead(ty))
			return alOr(
				(stringFind(hs, "/", 0) >= 0),
				func() any {
					return xarAnyEffArgForEvsetP(alTail(ty), evset)
				},
			)
		}()))
}

// True when any argument of a type application is a concrete capability, `()`, capability list, or active `!e`.
func xarAnyEffArgForEvsetP(args any, evset any) bool {
	if (!pairp(args)) {
		return nil
	} else if alTruthy(func() any {
		a := alHead(args)
		return alOr(
			(a == nil),
			func() any {
				return alOr(
					xarCapTypeArgP(a),
					func() any {
						return alOr(
							xarEvsetEffArgP(a, "", evset),
							func() any {
								return alAnd(
									pairp(a),
									func() any {
										return alAnd(xarProperListP(a), func() any { return xarAllP(a, xarEffSymValidP) })
									},
								)
							},
						)
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xarAnyEffArgForEvsetP(alTail(args), evset)
	}
}

// Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
// Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
// typed field `(x i64)` (including imported effect-parameterized types) from a field list.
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
				(alTruthy(xarIsTypeExprCtxP(alHead(alTail(f0)), stbl, tpset, modCtx)) ||
					alTruthy(xarExtTypeAppP(alHead(alTail(f0)), xarCurEvset(stbl))))) {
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

// Extract normalized struct field specs by deriving the type- and effect-parameter sets from the struct header.
func xarStructFields(form any, stbl any) any {
	_sym, _raw, tps := xarSplitTypeHdr(alHead(alTail(form)))
	tpset := xarTparamStrsToSet(xarValueTparams(tps), map[any]any{})
	stblTp := xarStblWithHdrParams(stbl, tpset, tps)
	return xarStructFieldsWith(form, stblTp, tpset)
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

// Extract raw field type expressions (`nil` for untyped or type-parameterized fields) from struct/variant specs.
func xarFieldTysLoop(fields any, tpset any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		_fnm, hasTy, ty := xarSplitTypedItem(alHead(fields))
		keep := alAnd(
			hasTy,
			func() any {
				return alOr(
					(!symbolp(ty)),
					func() any {
						return alOr(
							(tpset == nil),
							func() any {
								return func() any {
									_isb, nm := xarStripBang(stringDowncase(alStr(ty)))
									return (!(alHas(tpset, nm)))
								}()
							},
						)
					},
				)
			},
		)
		return xarFieldTysLoop(
			alTail(fields),
			tpset,
			alCons(func() any { if alTruthy(keep) { return ty }; return nil }(), acc),
		)
	}
}

// Peel leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` contract clauses off a
// function body.
func xarSplitContractsLoop(forms any, reqsRev any, ensRev any, decsRev any) (any, any, any, any) {
	if (pairp(forms) && pairp(alTail(forms)) && pairp(alHead(forms)) && symbolp(alHead(alHead(forms)))) {
		hn := stringDowncase(alStr(alHead(alHead(forms))))
		if alEqual(hn, "requires") {
			return xarSplitContractsLoop(
				alTail(forms),
				xarRevAppend(alTail(alHead(forms)), reqsRev),
				ensRev,
				decsRev,
			)
		} else if alEqual(hn, "ensures") {
			return xarSplitContractsLoop(
				alTail(forms),
				reqsRev,
				xarRevAppend(alTail(alHead(forms)), ensRev),
				decsRev,
			)
		} else if alEqual(hn, "decreases") {
			return xarSplitContractsLoop(
				alTail(forms),
				reqsRev,
				ensRev,
				xarRevAppend(alTail(alHead(forms)), decsRev),
			)
		} else {
			return reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms
		}
	} else {
		return reverse(reqsRev), reverse(ensRev), reverse(decsRev), func() any { if (forms == nil) { return []any{nil} }; return forms }()
	}
}

// Recognize the twelve static capability/effect names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`,
// `actors`, `jit`, `try`, `dyn`, `ffi`, `pure`).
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
		alEqual(low, "dyn") ||
		alEqual(low, "ffi") ||
		alEqual(low, "pure"))
}

// Validate a single static `!cap` capability annotation symbol.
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

// Validate a single `!`-prefixed capability or declared effect-variable symbol in a `def` header.
func xarCapSymValidEvP(x any, evset any) any {
	return alOr(
		xarCapSymValidP(x),
		func() any {
			return ((!(evset == nil)) && symbolp(x) && alHas(evset, stringDowncase(alStr(x))))
		},
	)
}

// Validate that every element of a capability list `(!io !fs ...)` is a valid static capability symbol.
func xarCapListValidP(xs any) bool {
	return (alTruthy(xarProperListP(xs)) && alTruthy(xarAllP(xs, xarCapSymValidP)))
}

// Validate that every element of a capability/effect list is a static capability or declared effect variable.
func xarCapListValidEvP(xs any, evset any) bool {
	return (alTruthy(xarProperListP(xs)) &&
		alTruthy(xarAllP(
			xs,
			func(x any) any {
				return xarCapSymValidEvP(x, evset)
			},
		)))
}

// Check whether a form is a valid static capability spec (`!cap` or non-empty proper list `(!cap ...)`).
func xarCapSpecValidP(c0 any) any {
	return alOr(
		xarCapSymValidP(c0),
		func() any {
			return alAnd(
				pairp(c0),
				func() any {
					return alAnd(xarProperListP(c0), func() any { return xarCapListValidP(c0) })
				},
			)
		},
	)
}

// Check whether a form is a valid `def` capability/effect spec under the function's declared effect-variable set.
func xarCapSpecValidEvP(c0 any, evset any) any {
	return alOr(
		xarCapSymValidEvP(c0, evset),
		func() any {
			return alAnd(
				pairp(c0),
				func() any {
					return alAnd(xarProperListP(c0), func() any { return xarCapListValidEvP(c0, evset) })
				},
			)
		},
	)
}

// Validate a single `!`-prefixed effect/capability symbol in `(fn (A ...) R eff)` type position.
func xarEffSymValidP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return ((alLen(s) > 1) && (alAt(s, 0) == 33))
			}()
		},
	)
}

// Check whether a form is a valid 3rd-argument `(fn ...)` effect spec (`()`, `!pure`, `!cap`, `!e`, or `(!cap !e ...)`).
func xarEffSpecValidP(c0 any) any {
	return alOr(
		(c0 == nil),
		func() any {
			return alOr(
				xarEffSymValidP(c0),
				func() any {
					return alAnd(
						pairp(c0),
						func() any {
							return alAnd(xarProperListP(c0), func() any { return xarAllP(c0, xarEffSymValidP) })
						},
					)
				},
			)
		},
	)
}

// Return true if a capability spec denotes pure-only (`!pure` or `(!pure ...)`).
func xarCapSpecPureP(c0 any) any {
	if symbolp(c0) {
		return alEqual(stringDowncase(alStr(c0)), "!pure")
	} else if (pairp(c0) && alTruthy(xarProperListP(c0))) {
		return xarAllP(
			c0,
			func(x any) any {
				return (symbolp(x) && alEqual(stringDowncase(alStr(x)), "!pure"))
			},
		)
	} else {
		return nil
	}
}

// Peel an optional static capability or declared effect-variable spec from a function header when followed by a body.
func xarSplitDefunCapEv(rest any, evset any) (any, any, any) {
	if (pairp(rest) && pairp(alTail(rest))) {
		c0 := alHead(rest)
		if alTruthy(xarCapSpecValidEvP(c0, evset)) {
			return true, c0, alTail(rest)
		} else {
			return nil, nil, rest
		}
	} else {
		return nil, nil, rest
	}
}

// Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
// followed by a body.
func xarSplitDefunCap(rest any) any {
	return xarSplitDefunCapEv(rest, nil)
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

// Parse a function header's optional return type, capability/effect spec (honoring declared `evset`), contract clauses, and body.
func xarSplitDefunPartsEv(rest any, evset any) (any, any, any, any, any, any, any, any) {
	hasRet, retTy, afterRet := xarSplitDefunBody(rest)
	hasCap, capSpec, rem := xarSplitDefunCapEv(afterRet, evset)
	reqs, ens, decs, body := xarSplitContractsLoop(rem, nil, nil, nil)
	return hasRet, retTy, hasCap, capSpec, reqs, ens, decs, body
}

// Parse a function header's optional return type, static capability spec, contract clauses
// (`requires`/`ensures`/`decreases`), and body.
func xarSplitDefunPartsEx(rest any) any {
	return xarSplitDefunPartsEv(rest, nil)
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

// Record the original spelling only for tokens that contribute to the casing map.
// local
func xarDeclCasePut(src string, start int64, end int64, cases map[any]any) map[any]any {
	tok := alSub(src, start, end)
	return alPut(cases, stringDowncase(tok), tok)
}

// Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
// variant names before reader case-folding.
// local
func xarScanDeclCasesLoop(src string, idx int64, n int64, depth int64, kind int64, inmod bool, quoted bool, cases map[any]any) map[any]any {
	p := xarSkipWs(src, idx, n)
	if (p >= n) {
		return cases
	} else {
		cc := alAt(src, p)
		dTop := func() any { if alTruthy(inmod) { return 2 }; return 1 }()
		dHdr := func() any { if alTruthy(inmod) { return 3 }; return 2 }()
		if (cc == 39) {
			return xarScanDeclCasesLoop(
				src,
				alWrap((p + 1)),
				n,
				depth,
				kind,
				inmod,
				func() any { if (depth == 0) { return true }; return quoted }(),
				cases,
			)
		} else if (cc == 34) {
			end := xarCsSkipStr(src, alWrap((p + 1)), n)
			nkind := func() any { if ((depth == dTop) && ((kind == 1) || (kind == 2) || (kind == 3))) { return 0 }; return kind }()
			return xarScanDeclCasesLoop(src, end, n, depth, nkind, inmod, nil, cases)
		} else if ((cc == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			if (depth == 0) {
				return xarScanDeclCasesLoop(
					src,
					xarFastSkipSexpr(src, alWrap((p + 2)), n, 1),
					n,
					0,
					0,
					nil,
					nil,
					cases,
				)
			} else {
				nkind := func() any {
					if ((depth == dTop) && (kind == 4)) {
						return 6
					} else if ((depth == dTop) && ((kind == 1) || (kind == 2) || (kind == 3))) {
						return 0
					} else {
						return kind
					}
				}()
				return xarScanDeclCasesLoop(src, alWrap((p + 2)), n, alWrap((depth + 1)), nkind, inmod, nil, cases)
			}
		} else if (cc == 40) {
			if ((depth == 0) && alTruthy(quoted)) {
				return xarScanDeclCasesLoop(
					src,
					xarFastSkipSexpr(src, alWrap((p + 1)), n, 1),
					n,
					0,
					0,
					nil,
					nil,
					cases,
				)
			} else {
				nkind := func() any {
					if (depth == 0) {
						return 1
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
			}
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
			if ((depth == dTop) && (kind == 1)) {
				low := stringDowncase(alSub(src, p, end))
				nk := func() any {
					if alEqual(low, "data") {
						return 2
					} else if (alEqual(low, "struct") ||
						alEqual(low, "defstruct") ||
						alEqual(low, "type") ||
						alEqual(low, "trait")) {
						return 3
					} else if ((depth == 1) && alEqual(low, "module")) {
						return 10
					} else {
						return 0
					}
				}()
				if (nk == 0) {
					return xarScanDeclCasesLoop(
						src,
						xarFastSkipSexpr(src, end, n, 1),
						n,
						func() any { if alTruthy(inmod) { return 1 }; return 0 }(),
						func() any { if alTruthy(inmod) { return 11 }; return 0 }(),
						inmod,
						nil,
						cases,
					)
				} else {
					return xarScanDeclCasesLoop(src, end, n, depth, nk, inmod, nil, cases)
				}
			} else if ((depth == 1) && (kind == 10)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 11, true, nil, cases)
			} else if ((depth == dTop) && (kind == 2)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 4, inmod, nil, xarDeclCasePut(src, p, end, cases))
			} else if ((depth == dTop) && (kind == 3)) {
				return xarScanDeclCasesLoop(
					src,
					xarFastSkipSexpr(src, end, n, 1),
					n,
					func() any { if alTruthy(inmod) { return 1 }; return 0 }(),
					func() any { if alTruthy(inmod) { return 11 }; return 0 }(),
					inmod,
					nil,
					xarDeclCasePut(src, p, end, cases),
				)
			} else if ((depth == dHdr) && (kind == 7)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 9, inmod, nil, xarDeclCasePut(src, p, end, cases))
			} else if ((depth == dHdr) && (kind == 8)) {
				return xarScanDeclCasesLoop(
					src,
					xarFastSkipSexpr(src, end, n, 2),
					n,
					func() any { if alTruthy(inmod) { return 1 }; return 0 }(),
					func() any { if alTruthy(inmod) { return 11 }; return 0 }(),
					inmod,
					nil,
					xarDeclCasePut(src, p, end, cases),
				)
			} else if ((depth == dTop) && (kind == 4)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 4, inmod, nil, xarDeclCasePut(src, p, end, cases))
			} else if ((depth == dHdr) && (kind == 5)) {
				return xarScanDeclCasesLoop(src, end, n, depth, 6, inmod, nil, xarDeclCasePut(src, p, end, cases))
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
			return xarDocSkipWs(
				src,
				alWrap((i + 1)),
				n,
				true,
				func() any { if alTruthy(atBol) { return nil }; return pending }(),
			)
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
			return xarScanDocblocksLoop(
				src,
				alWrap((p + step)),
				n,
				depth,
				nmod,
				topIdx,
				subIdx,
				nq,
				nil,
				nil,
				docmap,
			)
		} else if (cc == 34) {
			nxt := xarCsSkipStr(src, alWrap((p + 1)), n)
			nmod := func() any { if ((depth == 1) && ((modSt == 1) || (modSt == 2))) { return 0 }; return modSt }()
			ntop := func() any { if (depth == 0) { return alWrap((topIdx + 1)) }; return topIdx }()
			nsub := func() any { if ((depth == 1) && (modSt == 3)) { return alWrap((subIdx + 1)) }; return subIdx }()
			return xarScanDocblocksLoop(src, nxt, n, depth, nmod, ntop, nsub, nil, nil, nil, docmap)
		} else if ((cc == 35) && (alWrap((p + 1)) < n) && (alAt(src, alWrap((p + 1))) == 40)) {
			if (depth == 0) {
				return xarScanDocblocksLoop(
					src,
					xarFastSkipSexpr(src, alWrap((p + 2)), n, 1),
					n,
					0,
					0,
					alWrap((topIdx + 1)),
					0,
					nil,
					nil,
					nil,
					docmap,
				)
			} else if ((depth == 1) && (modSt == 3)) {
				return xarScanDocblocksLoop(
					src,
					xarFastSkipSexpr(src, alWrap((p + 2)), n, 1),
					n,
					1,
					3,
					topIdx,
					alWrap((subIdx + 1)),
					nil,
					nil,
					nil,
					docmap,
				)
			} else {
				nmod := func() any { if ((depth == 1) && ((modSt == 1) || (modSt == 2))) { return 0 }; return modSt }()
				return xarScanDocblocksLoop(
					src,
					alWrap((p + 2)),
					n,
					alWrap((depth + 1)),
					nmod,
					topIdx,
					subIdx,
					nil,
					nil,
					nil,
					docmap,
				)
			}
		} else if (cc == 40) {
			if (depth == 0) {
				if alTruthy(quoted) {
					return xarScanDocblocksLoop(
						src,
						xarFastSkipSexpr(src, alWrap((p + 1)), n, 1),
						n,
						0,
						0,
						alWrap((topIdx + 1)),
						0,
						nil,
						nil,
						nil,
						docmap,
					)
				} else {
					dm2 := xarDocPut(docmap, alCat("t:", alStr(topIdx)), pend)
					return xarScanDocblocksLoop(src, alWrap((p + 1)), n, 1, 1, topIdx, 0, nil, nil, nil, dm2)
				}
			} else if ((depth == 1) && (modSt == 3)) {
				dm2 := func() any { if alTruthy(quoted) { return docmap }; return xarDocPut(docmap, alCat("m:", alStr(topIdx), ":", alStr(subIdx)), pend) }()
				return xarScanDocblocksLoop(
					src,
					xarFastSkipSexpr(src, alWrap((p + 1)), n, 1),
					n,
					1,
					3,
					topIdx,
					alWrap((subIdx + 1)),
					nil,
					nil,
					nil,
					dm2,
				)
			} else {
				nmod := func() any { if ((depth == 1) && ((modSt == 1) || (modSt == 2))) { return 0 }; return modSt }()
				return xarScanDocblocksLoop(
					src,
					alWrap((p + 1)),
					n,
					alWrap((depth + 1)),
					nmod,
					topIdx,
					subIdx,
					nil,
					nil,
					nil,
					docmap,
				)
			}
		} else if (cc == 41) {
			if (depth <= 0) {
				return xarScanDocblocksLoop(src, alWrap((p + 1)), n, 0, 0, topIdx, 0, nil, nil, nil, docmap)
			} else if (depth == 1) {
				return xarScanDocblocksLoop(
					src,
					alWrap((p + 1)),
					n,
					0,
					0,
					alWrap((topIdx + 1)),
					0,
					nil,
					nil,
					nil,
					docmap,
				)
			} else if ((depth == 2) && (modSt == 3)) {
				return xarScanDocblocksLoop(
					src,
					alWrap((p + 1)),
					n,
					1,
					3,
					topIdx,
					alWrap((subIdx + 1)),
					nil,
					nil,
					nil,
					docmap,
				)
			} else {
				return xarScanDocblocksLoop(
					src,
					alWrap((p + 1)),
					n,
					alWrap((depth - 1)),
					modSt,
					topIdx,
					subIdx,
					nil,
					nil,
					nil,
					docmap,
				)
			}
		} else {
			end0 := xarAtomEnd(src, p, n, p)
			end := func() any { if (end0 <= p) { return alWrap((p + 1)) }; return end0 }()
			if (depth == 0) {
				return xarScanDocblocksLoop(src, end, n, 0, 0, alWrap((topIdx + 1)), 0, nil, nil, nil, docmap)
			} else if ((depth == 1) && (modSt == 1)) {
				tok := alSub(src, p, end)
				low := stringDowncase(tok)
				if (alEqual(low, "module") || alEqual(tok, "|module|")) {
					return xarScanDocblocksLoop(src, end, n, 1, 2, topIdx, 0, nil, nil, nil, docmap)
				} else {
					return xarScanDocblocksLoop(
						src,
						xarFastSkipSexpr(src, end, n, 1),
						n,
						0,
						0,
						alWrap((topIdx + 1)),
						0,
						nil,
						nil,
						nil,
						docmap,
					)
				}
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

// Record declared generic value type parameters (excluding `!e` effect vars) and their Python TypeVar names in the symbol table.
func xarAddTparamsMap(tps any, stbl any) any {
	vtps, _evs := xarPartitionTparams(tps)
	if (vtps == nil) {
		return stbl
	} else {
		tvars, _tpm := xarDisambigTparams(vtps, xarKwPy(), nil)
		old := alGet(stbl, "__all_tparams")
		m0 := func() any { if (old == nil) { return map[any]any{} }; return old }()
		m1 := xarTparamStrsToSet(vtps, m0)
		oldv := alGet(stbl, "__all_tvar_names")
		v0 := func() any { if (oldv == nil) { return map[any]any{} }; return oldv }()
		v1 := xarTparamStrsToSet(tvars, v0)
		return alPut(alPut(alPut(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", true)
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

// Collect raw variant names of a `(data ...)` declaration in source order so renderers can emit
// tag/class runtime dispatch checks across multi-impl trait forwarders.
func xarDataVarRaws(vs any, acc any) any {
	if (!pairp(vs)) {
		return reverse(acc)
	} else {
		v := alHead(vs)
		return xarDataVarRaws(
			alTail(vs),
			func() any {
				if symbolp(v) {
					return alCons(alStr(v), acc)
				} else if (pairp(v) && symbolp(alHead(v))) {
					return alCons(alStr(alHead(v)), acc)
				} else {
					return acc
				}
			}(),
		)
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
			st00 := alPut(alPut(alPut(alPut(stbl, key, nil), alCat("__adt_", key), tlow), alCat("__adt_self_", key), nil), alCat("__pascal_", key), pbase)
			st0 := alPut(st00, alCat(func() any { if (modPfx == nil) { return "__top_type_" }; return "__mod_type_" }(), key), true)
			return xarPrescanDataVariants(tlow, alTail(variants), st0, cases, modPfx)
		} else if (pairp(v) && symbolp(alHead(v))) {
			vraw := alStr(alHead(v))
			vlow := stringDowncase(vraw)
			pbase := xarPascalBaseFor(vraw, cases)
			fnames := xarFieldNamesLoop(alTail(v), nil)
			tkey := func() any { if (modPfx == nil) { return tlow }; return alCat(modPfx, "/", tlow) }()
			ttps := alGet(stbl, alCat("__type_tparams_", tkey))
			ttpset := func() any { if (ttps == nil) { return nil }; return xarTparamStrsToSet(ttps, map[any]any{}) }()
			ftys := xarFieldTysLoop(alTail(v), ttpset, nil)
			sflags := xarDataSelfFlags(alTail(v), tlow, nil)
			key := func() any { if (modPfx == nil) { return vlow }; return alCat(modPfx, "/", vlow) }()
			st00 := alPut(alPut(alPut(alPut(alPut(stbl, key, fnames), alCat("__ftys_", key), ftys), alCat("__adt_", key), tlow), alCat("__adt_self_", key), sflags), alCat("__pascal_", key), pbase)
			st0 := alPut(st00, alCat(func() any { if (modPfx == nil) { return "__top_type_" }; return "__mod_type_" }(), key), true)
			return xarPrescanDataVariants(tlow, alTail(variants), st0, cases, modPfx)
		} else {
			return xarPrescanDataVariants(tlow, alTail(variants), stbl, cases, modPfx)
		}
	}
}

// Extract the `(impl ...)` form from a prescanned impl record vector `#(form impl-mod aliases unqual)`.
func xarImplRecForm(r any) any {
	if vecp(r) {
		return alAt(r, 0)
	} else {
		return r
	}
}

// Extract the enclosing inline module name (or `nil`) from a prescanned impl record.
func xarImplRecMod(r any) any {
	if vecp(r) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Extract the import-alias map from a prescanned impl record.
func xarImplRecAl(r any) any {
	if vecp(r) {
		return alAt(r, 2)
	} else {
		return map[any]any{}
	}
}

// Extract the unqualified-import map from a prescanned impl record.
func xarImplRecUq(r any) any {
	if vecp(r) {
		return alAt(r, 3)
	} else {
		return map[any]any{}
	}
}

// Rebuild a scope env matching the module and import scope where impl record `r` was written.
func xarImplRecEnv(r any, env any) any {
	return []any{
		map[any]any{},
		map[any]any{},
		xarEnvKw(env),
		xarImplRecMod(r),
		xarImplRecAl(r),
		xarImplRecUq(r),
	}
}

// Extract alias (`__al_*`) or unqualified-import (`__uq_*`) submaps from a prescan `mod-ctx` map.
func xarCtxExtractPfxLoop(ks any, modCtx any, pfx string, plen int64, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xarCtxExtractPfxLoop(
			alTail(ks),
			modCtx,
			pfx,
			plen,
			func() any { if ((alLen(k) > plen) && alEqual(alSub(k, 0, plen), pfx)) { return alPut(acc, alSub(k, plen, alLen(k)), alGet(modCtx, k)) }; return acc }(),
		)
	}
}

// Extract the alias map (`alias -> mod`) from a prescan `mod-ctx`.
func xarCtxAliases(modCtx any) any {
	if (modCtx == nil) {
		return map[any]any{}
	} else {
		return xarCtxExtractPfxLoop(mapKeys(modCtx), modCtx, "__al_", 5, map[any]any{})
	}
}

// Extract the unqualified-import map (`sym -> mod`) from a prescan `mod-ctx`.
func xarCtxUnqual(modCtx any) any {
	if (modCtx == nil) {
		return map[any]any{}
	} else {
		return xarCtxExtractPfxLoop(mapKeys(modCtx), modCtx, "__uq_", 5, map[any]any{})
	}
}

// Resolve a surface trait name (`Ord`, `m/Ord`, `o/Ord`) to its canonical key (`"ord"` or `"m/ord"`).
func xarResolveTraitKeyRaw(traw string, curmod any, aliases any, unqual any, stbl any) string {
	n := alLen(traw)
	sl := xarLastSlashLoop(traw, 0, n, -1)
	if ((sl > 0) && (alWrap((sl + 1)) < n)) {
		pfx := stringDowncase(alSub(traw, 0, sl))
		mem := stringDowncase(alSub(traw, alWrap((sl + 1)), n))
		tm := func() any { if (aliases == nil) { return pfx }; return alMapGetOr(aliases, pfx, pfx) }()
		return alCat(tm, "/", mem)
	} else {
		low := stringDowncase(traw)
		uqM := func() any { if (unqual == nil) { return nil }; return alGet(unqual, low) }()
		if ((!(curmod == nil)) && (!(stbl == nil)) && alHas(stbl, alCat("__trait_", curmod, "/", low))) {
			return alCat(curmod, "/", low)
		} else if ((!(uqM == nil)) && (!(stbl == nil)) && alHas(stbl, alCat("__trait_", uqM, "/", low))) {
			return alCat(uqM, "/", low)
		} else if ((!(stbl == nil)) && alHas(stbl, alCat("__trait_", low))) {
			return low
		} else if ((!(uqM == nil)) && (!(stbl == nil)) && alTruthy(xarInlineModP(uqM, stbl))) {
			return alCat(uqM, "/", low)
		} else {
			return low
		}
	}
}

// Resolve a surface trait name in a rendering scope `env` to its canonical trait key.
func xarResolveTraitKeyEnv(traw string, env any, stbl any) string {
	if (env == nil) {
		return xarResolveTraitKeyRaw(traw, nil, nil, nil, stbl)
	} else {
		return xarResolveTraitKeyRaw(traw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env), stbl)
	}
}

// Resolve a surface trait name in a prescan `mod-ctx` to its canonical trait key.
func xarResolveTraitKeyCtx(traw string, modCtx any, stbl any) string {
	if (modCtx == nil) {
		return xarResolveTraitKeyRaw(traw, nil, nil, nil, stbl)
	} else {
		n := alLen(traw)
		sl := xarLastSlashLoop(traw, 0, n, -1)
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(traw, 0, sl))
			mem := stringDowncase(alSub(traw, alWrap((sl + 1)), n))
			tm := alMapGetOr(modCtx, alCat("__al_", pfx), pfx)
			return alCat(tm, "/", mem)
		} else {
			low := stringDowncase(traw)
			cm := alGet(modCtx, "__curmod")
			uqM := alGet(modCtx, alCat("__uq_", low))
			if ((!(cm == nil)) && (!(stbl == nil)) && alHas(stbl, alCat("__trait_", cm, "/", low))) {
				return alCat(cm, "/", low)
			} else if ((!(uqM == nil)) && (!(stbl == nil)) && alHas(stbl, alCat("__trait_", uqM, "/", low))) {
				return alCat(uqM, "/", low)
			} else if ((!(stbl == nil)) && alHas(stbl, alCat("__trait_", low))) {
				return low
			} else if ((!(uqM == nil)) && (!(stbl == nil)) && alTruthy(xarInlineModP(uqM, stbl))) {
				return alCat(uqM, "/", low)
			} else {
				return low
			}
		}
	}
}

// Resolve a surface method call head (`cmp`, `m/cmp`, `o/cmp`) in `env` to `(values canonical-trait-key bare-method-low)`.
func xarMethodTraitIn(raw string, env any, stbl any) (any, any) {
	if (stbl == nil) {
		return nil, stringDowncase(raw)
	} else {
		n := alLen(raw)
		sl := func() any { if (alEqual(raw, "/") || alEqual(raw, "fx/") || alEqual(raw, "f64/")) { return -1 }; return xarLastSlashLoop(raw, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(raw, 0, sl))
			mem := stringDowncase(alSub(raw, alWrap((sl + 1)), n))
			al := func() any { if (env == nil) { return nil }; return xarEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			return alGet(stbl, alCat("__trait_of_", tm, "/", mem)), mem
		} else {
			low := stringDowncase(raw)
			cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
			uq := func() any { if (env == nil) { return nil }; return xarEnvUnqual(env) }()
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
			hitCm := func() any { if (cm == nil) { return nil }; return alGet(stbl, alCat("__trait_of_", cm, "/", low)) }()
			hitUq := func() any { if (tm == nil) { return nil }; return alGet(stbl, alCat("__trait_of_", tm, "/", low)) }()
			if (!(hitCm == nil)) {
				return hitCm, low
			} else if (!(hitUq == nil)) {
				return hitUq, low
			} else {
				return alGet(stbl, alCat("__trait_of_", low)), low
			}
		}
	}
}

// Record each trait method's owning canonical trait key, module def entry, and lowercased name list.
func xarPrescanTraitMethods(tkey string, modPfx any, ms any, stbl any, macc any) any {
	if (ms == nil) {
		return alPut(stbl, alCat("__trait_methods_", tkey), reverse(macc))
	} else {
		mlow := stringDowncase(alStr(alHead(alHead(ms))))
		mkey := func() any { if (modPfx == nil) { return mlow }; return alCat(modPfx, "/", mlow) }()
		k := alCat("__trait_of_", mkey)
		s1 := func() any { if alHas(stbl, k) { return stbl }; return alPut(stbl, k, tkey) }()
		s2 := xarModPutDef(s1, modPfx, mlow)
		return xarPrescanTraitMethods(tkey, modPfx, alTail(ms), s2, alCons(mlow, macc))
	}
}

// Register a Wave-T9C `trait` declaration under its canonical key (`ord` or `m/ord`), its PascalCase
// base, its method index, and its enclosing module's definition table.
func xarPrescanTrait(f any, stbl any, cases any, modPfx any) any {
	traw, _tv := xarTraitHdr(f)
	tlow := stringDowncase(traw)
	tkey := func() any { if (modPfx == nil) { return tlow }; return alCat(modPfx, "/", tlow) }()
	s0 := alPut(alPut(alPut(alPut(xarModPutDef(stbl, modPfx, tlow), alCat("__trait_", tkey), f), alCat("__trait_pascal_", tkey), xarPascalBaseFor(traw, cases)), "__has_traits", true), "__has_trait_decl", true)
	syn := xarTraitSynthNames(f)
	s1 := func() any { if (syn == nil) { return s0 }; return alPut(s0, "__synth_defs", xarRevSetAdd(syn, alMapGetOr(s0, "__synth_defs", map[any]any{}))) }()
	return xarPrescanTraitMethods(tkey, modPfx, xarTraitMethods(f), s1, nil)
}

// Add every string of a list to a set map, the shape `__synth_defs` keeps its names in.
// local
func xarRevSetAdd(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xarRevSetAdd(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Add a list of lowercased method names into an inline module's export map `exps`.
func xarPutExpList(ms any, exps any) any {
	if (ms == nil) {
		return exps
	} else {
		return xarPutExpList(alTail(ms), alPut(exps, alHead(ms), true))
	}
}

// Extend `__mod_exps_<mpfx>` with the methods of every exported trait declared in `mpfx`, matching
// the compiler rule that `(export Ord)` exports `Ord`'s methods with it.
func xarPrescanExpandTraitExpsLoop(ks any, mpfx string, stbl any, exps any) any {
	if (ks == nil) {
		return exps
	} else {
		ms := alGet(stbl, alCat("__trait_methods_", mpfx, "/", alHead(ks)))
		return xarPrescanExpandTraitExpsLoop(
			alTail(ks),
			mpfx,
			stbl,
			func() any { if (ms == nil) { return exps }; return xarPutExpList(ms, exps) }(),
		)
	}
}

// Apply trait-method export expansion to `__mod_exps_<mpfx>` after a module body finishes Pass 1.
func xarPrescanExpandTraitExps(stbl any, mpfx string) any {
	exps := alGet(stbl, alCat("__mod_exps_", mpfx))
	if (exps == nil) {
		return stbl
	} else {
		return alPut(stbl, alCat("__mod_exps_", mpfx), xarPrescanExpandTraitExpsLoop(mapKeys(exps), mpfx, stbl, exps))
	}
}

// Register the per-impl function names an impl expands into, so module-scope resolution and name
// mangling treat them exactly like hand-written top-level definitions.
func xarPrescanImplNames(ds any, stbl any, modPfx any) any {
	if (ds == nil) {
		return stbl
	} else {
		_fs, fraw, _tps := xarSplitFnHdr(alHead(alTail(alHead(ds))))
		return xarPrescanImplNames(alTail(ds), xarModPutDef(stbl, modPfx, stringDowncase(fraw)), modPfx)
	}
}

// Append one `impl` record (carrying its source module and import context) to its canonical trait's
// implementation list, mark the synthesized default stubs it inherits, and register its expanded
// member names in `mod-pfx`.
func xarPrescanImplCtx(f any, stbl any, modCtx any, modPfx any) any {
	traw, ty := xarImplHdr(f)
	tkey := xarResolveTraitKeyCtx(traw, modCtx, stbl)
	k := alCat("__impls_", tkey)
	prev := alMapGetOr(stbl, k, nil)
	rec := []any{f, modPfx, xarCtxAliases(modCtx), xarCtxUnqual(modCtx)}
	s0 := alPut(alPut(stbl, k, xarAppendFast(prev, []any{rec})), "__has_traits", true)
	s1 := xarMarkStubDefs(xarImplDefaultStubLows(f), xarImplBaseRawIn(tkey, modPfx, ty), s0)
	return xarPrescanImplNames(xarImplRenamedMembersIn(f, tkey, modPfx), s1, modPfx)
}

// Record the expanded names of an impl's synthesized default stubs (`ord-i64-le`) under
// `__stub_def_<name>`, so annotations can leave them out.
// local
func xarMarkStubDefs(lows any, base string, stbl any) any {
	if (lows == nil) {
		return stbl
	} else {
		return xarMarkStubDefs(
			alTail(lows),
			base,
			alPut(stbl, alCat("__stub_def_", base, "-", alHead(lows)), true),
		)
	}
}

// Trait declaration form registered under a canonical trait key (`"ord"` or `"m/ord"`), or `nil`.
func xarTraitFormOf(tkey any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		return alGet(stbl, alCat("__trait_", tkey))
	}
}

// Impl records `#(form impl-mod aliases unqual)` registered for a canonical trait key, in source order.
func xarTraitImplRecs(tkey any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		return alMapGetOr(stbl, alCat("__impls_", tkey), nil)
	}
}

// Impl AST forms registered for a canonical trait key, in source order.
func xarTraitImpls(tkey any, stbl any) any {
	return xarMapList(
		xarTraitImplRecs(tkey, stbl),
		func(r any) any {
			return xarImplRecForm(r)
		},
	)
}

// True when `(f, impl-mod)` is the last registered impl record in `recs`.
func xarImplIsLastRecP(f any, implMod any, recs any) bool {
	if (recs == nil) {
		return true
	} else if (alTail(recs) == nil) {
		return (alEqual(f, xarImplRecForm(alHead(recs))) && alEqual(implMod, xarImplRecMod(alHead(recs))))
	} else {
		return xarImplIsLastRecP(f, implMod, alTail(recs))
	}
}

// Accept a `struct`/`type`/`data` header that is a bare name symbol or a `(Name tparam ...)` list.
// local
func xarCoreMTypeHdrP(hdr any) bool {
	return (symbolp(hdr) || (pairp(hdr) && symbolp(alHead(hdr))))
}

// True when `(f, impl-mod)` is the last impl record in `recs` that belongs to module `want-mod`.
func xarImplIsLastInModP(f any, implMod any, wantMod any, recs any) bool {
	inMod := xarFilter(
		recs,
		func(r any) any {
			return alEqual(xarImplRecMod(r), wantMod)
		},
	)
	return ((!(inMod == nil)) && alTruthy(xarImplIsLastRecP(f, implMod, inMod)))
}

// True when `recs` contains at least one impl record written inside `want-mod`.
func xarTraitHasImplInModP(wantMod any, recs any) bool {
	return (!(xarFilter(
		recs,
		func(r any) any {
			return alEqual(xarImplRecMod(r), wantMod)
		},
	) == nil))
}

// Lowercased canonical trait key declaring a method key (`"cmp"` or `"m/cmp"`), or `nil`.
func xarMethodTrait(mkey any, stbl any) any {
	if (stbl == nil) {
		return nil
	} else {
		return alGet(stbl, alCat("__trait_of_", mkey))
	}
}

// True when a trait `tkey` may own the monomorphic forwarder of method `mlow` in its declaring module:
// that module must not define `mlow` as an ordinary function, and no earlier trait in that module
// may declare the same method.
func xarTraitOwnsMethodP(tkey string, mlow string, stbl any) bool {
	tmod := xarKeyMod(tkey)
	mkey := func() any { if (tmod == nil) { return mlow }; return alCat(tmod, "/", mlow) }()
	return ((!(alHas(stbl, alCat("__def_name_", mkey)))) &&
		alTruthy(func() any {
			owner := xarMethodTrait(mkey, stbl)
			return ((owner == nil) || alEqual(owner, tkey))
		}()))
}

// Rendered trait name for a target identifier namespace, honoring module qualification in Py/JS
// (`M__Ord`), TS (`Ord` / `m.Ord`), and Rust (`Ord` / `crate::m::Ord` / `crate::Ord`).
func xarTraitPascalIn(traw string, env any, stbl any, kw any, lang string) string {
	tkey := xarResolveTraitKeyEnv(traw, env, stbl)
	tmod := xarKeyMod(tkey)
	tbase := xarKeyBase(tkey)
	hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__trait_pascal_", tkey)) }()
	pbase := xarFixIdentHead(
		func() any { if (hit == nil) { return xarPascalLoop(tbase, 0, alLen(tbase), true, nil) }; return hit }(),
		kw,
	)
	cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
	if ((tmod == nil) && alEqual(lang, "rust") && (!(cm == nil))) {
		return alCat("crate::", pbase)
	} else if (tmod == nil) {
		return pbase
	} else if alTruthy(xarStrEq2(lang, "py", "js")) {
		return xarFixIdentHead(alCat(xarModPascalPfx(tmod, kw), "__", pbase), kw)
	} else if alEqual(lang, "ts") {
		if alEqual(cm, tmod) {
			return pbase
		} else {
			return alCat(xarFmtModPath(tmod, "ts", kw), ".", pbase)
		}
	} else if alEqual(lang, "rust") {
		if alEqual(cm, tmod) {
			return pbase
		} else {
			return alCat("crate::", xarFmtModPath(tmod, "rust", kw), "::", pbase)
		}
	} else {
		return pbase
	}
}

// Rendered trait name without module scope (falls back to raw spelling for external traits).
func xarTraitPascal(traw any, stbl any, kw any) string {
	tlow := stringDowncase(traw)
	hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__trait_pascal_", tlow)) }()
	return xarFixIdentHead(
		func() any { if (hit == nil) { return xarPascalLoop(traw, 0, alLen(traw), true, nil) }; return hit }(),
		kw,
	)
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
				mroot := alHead(xarSplitDotLoop(mpfx, 0, alLen(mpfx), 0, nil))
				s0 := alPut(alPut(stbl, alCat("__inline_mod_", mpfx), true), alCat("__inline_mod_root_", mroot), true)
				s1 := xarPrescanTypeHdrsLoop(alTail(alTail(f)), s0, cases, mpfx)
				s2 := xarPrescanExpandTraitExps(s1, mpfx)
				return xarPrescanTypeHdrsLoop(rem, s2, cases, modPfx)
			} else if (alEqual(hn, "export") && (!(modPfx == nil))) {
				return xarPrescanTypeHdrsLoop(rem, xarPrescanModExps(alTail(f), stbl, modPfx), cases, modPfx)
			} else if alTruthy(xarTraitFormP(f)) {
				return xarPrescanTypeHdrsLoop(rem, xarPrescanTrait(f, stbl, cases, modPfx), cases, modPfx)
			} else if alTruthy(xarImplFormP(f)) {
				return xarPrescanTypeHdrsLoop(rem, alPut(stbl, "__has_traits", true), cases, modPfx)
			} else if ((alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")) &&
				pairp(alTail(f)) &&
				alTruthy(xarFnHdrP(alHead(alTail(f))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				low := stringDowncase(fraw)
				dkey := func() any { if (modPfx == nil) { return low }; return alCat(modPfx, "/", low) }()
				return xarPrescanTypeHdrsLoop(
					rem,
					alPut(xarModPutDef(stbl, modPfx, low), alCat("__def_name_", dkey), true),
					cases,
					modPfx,
				)
			} else if (alEqual(hn, "type") &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				alTruthy(xarCoreMTypeHdrP(alHead(alTail(f))))) {
				_tsym, traw, tps := xarSplitTypeHdr(alHead(alTail(f)))
				tlow := stringDowncase(traw)
				tpbase := xarPascalBaseFor(traw, cases)
				key := func() any { if (modPfx == nil) { return tlow }; return alCat(modPfx, "/", tlow) }()
				st00 := alPut(alPut(alPut(stbl, alCat("__type_", key), true), alCat("__pascal_", key), tpbase), "__has_type_alias", true)
				st0a := alPut(st00, alCat(func() any { if (modPfx == nil) { return "__top_type_" }; return "__mod_type_" }(), key), true)
				st0 := func() any { if (tps == nil) { return alPut(st0a, alCat("__type_target_", key), alHead(alTail(alTail(f)))) }; return st0a }()
				st1 := func() any { if (tps == nil) { return st0 }; return alPut(st0, alCat("__type_tparams_", key), tps) }()
				st2 := xarModPutDef(st1, modPfx, tlow)
				return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx)
			} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
				pairp(alTail(f)) &&
				alTruthy(xarCoreMTypeHdrP(alHead(alTail(f))))) {
				_ssym, sname, tps := xarSplitTypeHdr(alHead(alTail(f)))
				slow := stringDowncase(sname)
				pbase := xarPascalBaseFor(sname, cases)
				key := func() any { if (modPfx == nil) { return slow }; return alCat(modPfx, "/", slow) }()
				st00 := alPut(alPut(alPut(stbl, alCat("__type_", key), true), alCat("__is_struct_", key), true), alCat("__pascal_", key), pbase)
				st0 := alPut(st00, alCat(func() any { if (modPfx == nil) { return "__top_type_" }; return "__mod_type_" }(), key), true)
				st1 := func() any { if (tps == nil) { return st0 }; return xarAddTparamsMap(tps, alPut(st0, alCat("__type_tparams_", key), tps)) }()
				st2 := xarModPutDef(
					xarModPutDef(xarModPutDef(st1, modPfx, slow), modPfx, alCat("make-", slow)),
					modPfx,
					alCat(slow, "-p"),
				)
				return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx)
			} else if (alEqual(hn, "data") && pairp(alTail(f)) && alTruthy(xarCoreMTypeHdrP(alHead(alTail(f))))) {
				_tsym, traw, tps := xarSplitTypeHdr(alHead(alTail(f)))
				tlow := stringDowncase(traw)
				tpbase := xarPascalBaseFor(traw, cases)
				dtag := xarDataPickDtag(alTail(alTail(f)))
				vraws := xarDataVarRaws(alTail(alTail(f)), nil)
				key := func() any { if (modPfx == nil) { return tlow }; return alCat(modPfx, "/", tlow) }()
				st00 := alPut(alPut(alPut(alPut(stbl, alCat("__type_", key), true), alCat("__adt_dtag_", key), dtag), alCat("__adt_vraws_", key), vraws), alCat("__pascal_", key), tpbase)
				st0 := alPut(st00, alCat(func() any { if (modPfx == nil) { return "__top_type_" }; return "__mod_type_" }(), key), true)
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
		return xarModCtxAddOnly(
			alPut(ctx, alCat("__uq_", stringDowncase(alStr(alHead(xs)))), tm),
			tm,
			alTail(xs),
		)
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
				return xarModCtxAddAllMod(
					c1,
					tm,
					func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_defs_", tm)) }(),
				)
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
			} else if alTruthy(xarImplFormP(f)) {
				return xarPrescanTypeFieldsLoop(rem, xarPrescanImplCtx(f, stbl, modCtx, modPfx), modCtx, modPfx)
			} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
				pairp(alTail(f)) &&
				alTruthy(xarCoreMTypeHdrP(alHead(alTail(f))))) {
				_ssym, sname, tps := xarSplitTypeHdr(alHead(alTail(f)))
				slow := stringDowncase(sname)
				tpset := xarTparamStrsToSet(xarValueTparams(tps), map[any]any{})
				stblTp := xarStblWithHdrParams(stbl, tpset, tps)
				fields := xarStructFieldsCtx(f, stblTp, tpset, modCtx)
				fnames := xarFieldNamesLoop(fields, nil)
				ftys := xarFieldTysLoop(fields, tpset, nil)
				st0 := func() any {
					if (modPfx == nil) {
						return alPut(alPut(alPut(stbl, sname, fnames), slow, fnames), alCat("__ftys_", slow), ftys)
					} else {
						qlow := alCat(modPfx, "/", slow)
						md0 := alMapGetOr(stbl, alCat("__mod_defs_", modPfx), map[any]any{})
						return alPut(alPut(alPut(alPut(stbl, alCat(modPfx, "/", sname), fnames), qlow, fnames), alCat("__ftys_", qlow), ftys), alCat("__mod_defs_", modPfx), xarModAddStructDefNames(md0, slow, fnames))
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
		return xarPrescanParamPreds(
			alTail(ps),
			func() any { if alTruthy(hp) { return alCons(pred, acc) }; return acc }(),
		)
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
					mres := xarPrescanTopLoopMod(
						alTail(alTail(f)),
						df,
						st,
						ef,
						sx,
						jt,
						sp,
						pm,
						io,
						stbl,
						cases,
						xarModCtxEmpty(mpfx),
						mpfx,
					)
					return xarCoreMPrescanResume(rem, mres, cases, modCtx, modPfx)
				} else if alEqual(hn, "import") {
					return xarPrescanTopLoopMod(
						rem,
						df,
						st,
						ef,
						sx,
						jt,
						sp,
						pm,
						io,
						stbl,
						cases,
						xarModCtxApplyImport(modCtx, f, stbl),
						modPfx,
					)
				} else if alEqual(hn, "export") {
					return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
				} else if alTruthy(xarTraitFormP(f)) {
					return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
				} else if alTruthy(xarImplFormP(f)) {
					traw, _ty := xarImplHdr(f)
					tkey := xarResolveTraitKeyCtx(traw, modCtx, stbl)
					mres := xarPrescanTopLoopMod(
						xarImplRenamedMembersIn(f, tkey, modPfx),
						df,
						st,
						ef,
						sx,
						jt,
						sp,
						pm,
						io,
						stbl,
						cases,
						modCtx,
						modPfx,
					)
					return xarCoreMPrescanResume(rem, mres, cases, modCtx, modPfx)
				} else if (alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")) {
					tps0 := func() any {
						if (pairp(alTail(f)) && alTruthy(xarFnHdrP(alHead(alTail(f))))) {
							_fs, _fr, ts := xarSplitFnHdr(alHead(alTail(f)))
							return ts
						} else {
							return nil
						}
					}()
					tps, evars := xarPartitionTparams(tps0)
					tpset := func() any { if (tps == nil) { return nil }; return xarTparamStrsToSet(tps, map[any]any{}) }()
					evset := func() any { if (evars == nil) { return nil }; return xarTparamStrsToSet(evars, map[any]any{}) }()
					rest := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return alTail(alTail(alTail(f))) }; return nil }()
					ppreds := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return xarPrescanParamPreds(alHead(alTail(alTail(f))), nil) }; return nil }()
					hr, rty, hc, cs, reqs, ens, decs, body := xarSplitDefunPartsEv(rest, evset)
					_rbase, hrp, rpred := func() any { if alTruthy(hr) { return xarSplitRetRefinementTp(rty, stbl, tpset, modCtx) }; return alValues(nil, nil, nil) }()
					e0 := xarPushListRev(
						ppreds,
						xarPushListRev(reqs, xarPushListRev(ens, xarPushListRev(decs, xarPushListRev(body, nil)))),
					)
					allE := func() any { if alTruthy(hrp) { return alCons(rpred, e0) }; return e0 }()
					isEff := alAnd(hc, func() any { return (!alTruthy(xarCapSpecPureP(cs))) })
					nsx, njt, nsp, npm, nio := xarPrescanExprLoop(allE, sx, jt, sp, pm, io)
					return xarPrescanTopLoopMod(
						rem,
						alWrap((df + 1)),
						st,
						func() any { if alTruthy(isEff) { return alWrap((ef + 1)) }; return ef }(),
						nsx,
						njt,
						nsp,
						npm,
						nio,
						stbl,
						cases,
						modCtx,
						modPfx,
					)
				} else if (alEqual(hn, "type") && pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
					return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx)
				} else if (alEqual(hn, "defstruct") || alEqual(hn, "struct") || alEqual(hn, "data")) {
					if (pairp(alTail(f)) && alTruthy(xarCoreMTypeHdrP(alHead(alTail(f))))) {
						return xarPrescanTopLoopMod(
							rem,
							df,
							alWrap((st + 1)),
							ef,
							sx,
							jt,
							sp,
							pm,
							io,
							stbl,
							cases,
							modCtx,
							modPfx,
						)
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

// Continue the top-level pre-scan over REM from the counters and symbol table a nested module or
// impl-body pre-scan returned as #(df st ef sx jt sp pm stbl io).
// local
func xarCoreMPrescanResume(rem any, mres any, cases any, modCtx any, modPfx any) any {
	return xarPrescanTopLoopMod(
		rem,
		alAt(mres, 0),
		alAt(mres, 1),
		alAt(mres, 2),
		alAt(mres, 3),
		alAt(mres, 4),
		alAt(mres, 5),
		alAt(mres, 6),
		alAt(mres, 8),
		alAt(mres, 7),
		cases,
		modCtx,
		modPfx,
	)
}

// Record every variadic `&rest` function as `__varfn_<key>` -> fixed leading parameter count, so a
// target without variadics (Rust) can pack a call's trailing arguments into the single tail argument
// its rendered parameter list declares.
func xarPrescanVarfnsLoop(forms any, stbl any, modPfx any) any {
	if (!pairp(forms)) {
		return stbl
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarPrescanVarfnsLoop(rem, stbl, modPfx)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			flen := xarProperListLen(f)
			if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				return xarPrescanVarfnsLoop(
					rem,
					xarPrescanVarfnsLoop(alTail(alTail(f)), stbl, stringDowncase(alStr(alHead(alTail(f))))),
					modPfx,
				)
			} else if ((flen >= 3) &&
				(alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				alTruthy(xarFnHdrP(alHead(alTail(f))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				k := xarFnFixedArity(alHead(alTail(alTail(f))), nil, 0)
				low := stringDowncase(fraw)
				key := func() any { if (modPfx == nil) { return low }; return alCat(modPfx, "/", low) }()
				return xarPrescanVarfnsLoop(
					rem,
					func() any { if (k >= 0) { return alPut(stbl, alCat("__varfn_", key), k) }; return stbl }(),
					modPfx,
				)
			} else {
				return xarPrescanVarfnsLoop(rem, stbl, modPfx)
			}
		}
	}
}

// Fixed leading parameter count of a `(lambda (... &rest tail) ...)` form, or -1 when the
// expression is not a variadic lambda, so a target without variadic closures can pack its tail.
func xarLambdaRestK(e any) any {
	if (pairp(e) &&
		symbolp(alHead(e)) &&
		(!(alHead(e) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(e))), "lambda") &&
		pairp(alTail(e)) &&
		pairp(alHead(alTail(e)))) {
		return xarFnFixedArity(alHead(alTail(e)), nil, 0)
	} else {
		return -1
	}
}

// Record one local binder in the `__lamvar_` table, poisoning the entry to -1 as soon as the same
// name is bound twice with different shapes so no call site is ever packed on a guess.
func xarPrescanLamvarsPut(stbl any, nm any, k any) any {
	key := alCat("__lamvar_", stringDowncase(nm))
	prev := alGet(stbl, key)
	if (prev == nil) {
		return alPut(stbl, key, k)
	} else if (prev == k) {
		return stbl
	} else {
		return alPut(stbl, key, -1)
	}
}

// Record every `let`/`let*`/`bind` binder, mapping a name bound to a variadic `&rest` lambda to its
// fixed arity and poisoning every other binder of that name.
func xarPrescanLamvarsBinds(bs any, stbl any) any {
	if (!pairp(bs)) {
		return stbl
	} else {
		b := alHead(bs)
		s1 := func() any {
			if (pairp(b) && symbolp(alHead(b)) && (!(alHead(b) == nil)) && pairp(alTail(b))) {
				return xarPrescanLamvarsPut(stbl, alStr(alHead(b)), xarLambdaRestK(alHead(alTail(b))))
			} else if (symbolp(b) && (!(b == nil))) {
				return xarPrescanLamvarsPut(stbl, alStr(b), -1)
			} else {
				return stbl
			}
		}()
		return xarPrescanLamvarsBinds(alTail(bs), s1)
	}
}

// Poison every function or lambda parameter name, since a parameter holding a closure carries no
// statically known rest arity.
func xarPrescanLamvarsParams(ps any, stbl any) any {
	if (!pairp(ps)) {
		if (symbolp(ps) && (!(ps == nil))) {
			return xarPrescanLamvarsPut(stbl, alStr(ps), -1)
		} else {
			return stbl
		}
	} else {
		p := alHead(ps)
		nm := func() any {
			if (symbolp(p) && (!(p == nil))) {
				return alStr(p)
			} else if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
				return alStr(alHead(p))
			} else {
				return nil
			}
		}()
		s1 := func() any { if (nm == nil) { return stbl }; return xarPrescanLamvarsPut(stbl, nm, -1) }()
		return xarPrescanLamvarsParams(alTail(ps), s1)
	}
}

// Push a form's children onto the pre-scan work list, skipping the improper lists the typed
// append rejects (quoted dotted pairs reach this walk as ordinary data).
func xarPrescanLamvarsPush(xs any, rem any) any {
	if alTruthy(xarProperListP(xs)) {
		return xarAppendFast(xs, rem)
	} else {
		return rem
	}
}

// Walk every form recording which local names always hold a variadic `&rest` lambda, so Rust, C++20
// and Erlang can pack the trailing arguments of a `funcall` on such a name into the single list or
// vector parameter their rendered closure signature declares.
func xarPrescanLamvarsLoop(stk any, stbl any) any {
	if (!pairp(stk)) {
		return stbl
	} else {
		f := alHead(stk)
		rem := alTail(stk)
		if (!pairp(f)) {
			return xarPrescanLamvarsLoop(rem, stbl)
		} else if (!(symbolp(alHead(f)) && (!(alHead(f) == nil)))) {
			return xarPrescanLamvarsLoop(xarPrescanLamvarsPush(f, rem), stbl)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if (pairp(alTail(f)) &&
				(alEqual(hn, "let") ||
					alEqual(hn, "let*") ||
					alEqual(hn, "par-let") ||
					alEqual(hn, "bind") ||
					alEqual(hn, "mv-let"))) {
				return xarPrescanLamvarsLoop(
					xarPrescanLamvarsPush(alTail(alTail(f)), rem),
					xarPrescanLamvarsBinds(alHead(alTail(f)), stbl),
				)
			} else if (alEqual(hn, "lambda") && pairp(alTail(f))) {
				return xarPrescanLamvarsLoop(
					xarPrescanLamvarsPush(alTail(alTail(f)), rem),
					xarPrescanLamvarsParams(alHead(alTail(f)), stbl),
				)
			} else if (pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				(alEqual(hn, "def") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "defmacro"))) {
				return xarPrescanLamvarsLoop(
					xarPrescanLamvarsPush(alTail(alTail(alTail(f))), rem),
					xarPrescanLamvarsParams(alHead(alTail(alTail(f))), stbl),
				)
			} else if alTruthy(xarStrEq2(hn, "quote", "quasiquote")) {
				return xarPrescanLamvarsLoop(rem, stbl)
			} else {
				return xarPrescanLamvarsLoop(xarPrescanLamvarsPush(alTail(f), rem), stbl)
			}
		}
	}
}

// Fixed leading parameter count of the variadic `&rest` lambda a `funcall` targets, whether written
// inline or named by a local binding the pre-scan proved always holds one; -1 when neither applies.
func xarLamvarCallK(callee any, stbl any) any {
	k := xarLambdaRestK(callee)
	if (k >= 0) {
		return k
	} else if ((stbl == nil) || (callee == nil) || (!symbolp(callee))) {
		return -1
	} else {
		hit := alGet(stbl, alCat("__lamvar_", stringDowncase(alStr(callee))))
		if (hit == nil) {
			return -1
		} else {
			return hit
		}
	}
}

// Push every element of a form onto the length-indexed-vector scan worklist paired with its active type-param set.
func xarSizedVecPush(f any, tpset any, stk any) any {
	if (!pairp(f)) {
		return stk
	} else {
		return xarSizedVecPush(alTail(f), tpset, alCons(alCons(alHead(f), tpset), stk))
	}
}

// Extract the enclosing declaration's value type-parameter set when a form introduces a generic header,
// so `(vec a 4)` inside `(def (f a) ...)` / `(struct (S a) ...)` / `(data (D a) ...)` / `(type (T a) ...)`
// is recognized as a length-indexed vector and emits Python's `from typing import Annotated`.
func xarSizedVecChildTpset(f any, curTpset any) any {
	if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
		hn := stringDowncase(alStr(alHead(f)))
		if (alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "defun-local")) {
			if alTruthy(xarFnHdrP(alHead(alTail(f)))) {
				_fs, _fr, tps := xarSplitFnHdr(alHead(alTail(f)))
				vtps := xarValueTparams(tps)
				if (vtps == nil) {
					return curTpset
				} else {
					return xarTparamStrsToSet(
						vtps,
						func() any { if (curTpset == nil) { return map[any]any{} }; return curTpset }(),
					)
				}
			} else {
				return curTpset
			}
		} else if (alEqual(hn, "struct") ||
			alEqual(hn, "defstruct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type")) {
			if pairp(alHead(alTail(f))) {
				_ts, _tr, tps := xarSplitTypeHdr(alHead(alTail(f)))
				vtps := xarValueTparams(tps)
				if (vtps == nil) {
					return curTpset
				} else {
					return xarTparamStrsToSet(
						vtps,
						func() any { if (curTpset == nil) { return map[any]any{} }; return curTpset }(),
					)
				}
			} else {
				return curTpset
			}
		} else {
			return curTpset
		}
	} else {
		return curTpset
	}
}

// Recognize a length-indexed vector annotation (`(vec T N)`, `(pvec T N)`, `(f64-vec N)`, ...), using
// the element type (under the active generic `tpset`) to reject value forms such as `(vec 1 2)`.
func xarSizedVecFormP(f any, stbl any, tpset any) any {
	return alAnd(
		pairp(f),
		func() any {
			return alAnd(
				symbolp(alHead(f)),
				func() any {
					return alAnd(
						(!(alHead(f) == nil)),
						func() any {
							return alAnd(
								(!(alEq(alHead(f), true))),
								func() any {
									return alAnd(
										xarProperListP(f),
										func() any {
											return func() any {
												_isb, hn := xarStripBang(stringDowncase(alStr(alHead(f))))
												args := alTail(f)
												if alTruthy(xarPrimVecHeadP(hn)) {
													return (xarPrimVecLen(args) >= 0)
												} else if (alEqual(hn, "vec") || alEqual(hn, "pvec")) {
													return alAnd(
														(xarVecTailLen(args) >= 0),
														func() any {
															return xarIsTypeExprCtxP(
																alHead(args),
																stbl,
																func() any { if (tpset == nil) { return map[any]any{} }; return tpset }(),
																nil,
															)
														},
													)
												} else {
													return nil
												}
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

// Flag programs that annotate a length-indexed vector anywhere, so the Python view imports
// `Annotated` exactly when its `Annotated[list[T], N]` annotations need the name.
func xarPrescanSizedVecLoop(stk any, stbl any) any {
	if (!pairp(stk)) {
		return stbl
	} else {
		it := alHead(stk)
		f := alHead(it)
		tpset := alTail(it)
		rem := alTail(stk)
		if (!pairp(f)) {
			return xarPrescanSizedVecLoop(rem, stbl)
		} else if alTruthy(xarSizedVecFormP(f, stbl, tpset)) {
			return alPut(stbl, "__has_sized_vec", true)
		} else {
			return xarPrescanSizedVecLoop(xarSizedVecPush(f, xarSizedVecChildTpset(f, tpset), rem), stbl)
		}
	}
}

// Run the four-phase pre-scan (type headers, struct fields, variadic functions, effect/def counts)
// and return the summary stats vector.
func xarPrescanTopLoop(forms any, df any, st any, ef any, sx any, jt any, sp any, pm any, io any, stbl any, cases any) any {
	s1 := xarPrescanTypeHdrsLoop(forms, stbl, cases, nil)
	s1b := func() any { if alHas(s1, "__has_adt") { return s1 }; return alPut(s1, "__no_adt", true) }()
	s2 := xarPrescanTypeFieldsLoop(forms, s1b, map[any]any{}, nil)
	s3 := xarPrescanVarfnsLoop(forms, s2, nil)
	s4 := xarPrescanLamvarsLoop(forms, s3)
	s5 := xarPrescanSizedVecLoop([]any{alCons(forms, nil)}, s4)
	return xarPrescanTopLoopMod(forms, df, st, ef, sx, jt, sp, pm, io, s5, cases, map[any]any{}, nil)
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
	pyAnn := func() any { if (alEqual(lang, "py") && (!(stbl == nil)) && alHas(stbl, "__has_sized_vec")) { return alCat(func() any { if ((st > 0) || alTruthy(hasGen)) { return "" }; return "from __future__ import annotations\n" }(), "from typing import Annotated\n") }; return "" }()
	pyTr := func() any { if (alEqual(lang, "py") && (!(stbl == nil)) && alHas(stbl, "__has_trait_decl")) { return alCat(func() any { if ((st > 0) || alTruthy(hasGen) || (alLen(pyAnn) > 0)) { return "" }; return "from __future__ import annotations\n" }(), "from typing import Protocol\n") }; return "" }()
	return alCat(head, effLine, intLine, pyDc, pyGen, pyAnn, pyTr)
}

