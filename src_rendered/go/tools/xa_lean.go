// [Alien pure view (go) | 919 fns, 0 structs | 66 effectful]
// effects: sys-exec=6, spawn=1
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
func alRecv() any { return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Hygienic Result short-circuiting binders for (cons t val) / (cons nil err)
// macro
func xalLetOk(bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alSym("res#"), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xal-let-ok"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Short-circuiting Result binder that maps the first error through err-fn before aborting.
// macro
func xalLetOkOr(errFn any, bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alList(alUnquote(errFn), alList(alSym("cdr"), alSym("res#"))), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xal-let-ok-or"), alUnquote(errFn), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Short-circuiting Result binder that collapses any error pair into nil for optional parsers.
// macro
func xalLetOkNil(bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), nil, alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xal-let-ok-nil"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Discovered pure macros (via alien-fmt --discover-macros)
// Checks whether an AST/IR node pair starts with the given tag symbol.
// macro
func xalnTagP(node any, tag any) any {
	return alQuasiquote(alList(alSym("eq"), alList(alSym("car"), alUnquote(node)), alUnquote(tag)))
}

// Emits a typed Lean binary-operator application when both operands match expected scalar types.
// macro
func xalnEmitBinop(e0 any, e1 any, t0 any, t1 any, retTy any, pfx any) any {
	return alQuasiquote(alList(alSym("let*"), alList(alList(alSym("v0#"), alUnquote(e0)), alList(alSym("v1#"), alUnquote(e1))), alList(alSym("if"), alList(alSym("and"), alList(alSym("not"), alList(alSym("null"), alSym("v0#"))), alList(alSym("not"), alList(alSym("null"), alSym("v1#"))), alList(alSym("xaln-tag-p"), alSym("v0#"), alUnquote(t0)), alList(alSym("xaln-tag-p"), alSym("v1#"), alUnquote(t1))), alList(alSym("cons"), alUnquote(retTy), alList(alSym("cat"), alUnquote(pfx), alList(alSym("cdr"), alSym("v0#")), " ", alList(alSym("cdr"), alSym("v1#")), ")")), nil)))
}

// Type aliases for common Alien-to-Lean extractor container, result, and predicate shapes.
type XalStrList = []string

type XalSymList = []AlSym

type XalStrMap = map[string]string

type XalStrSet = map[string]bool

type XalSymSet = map[AlSym]bool

type XalSymUSet = map[AlSym]bool

type XalSymIntUMap = map[AlSym]int64

type XalSymAnyUMap = map[AlSym]any

type XalSymListUMap = map[AlSym][]AlSym

type XalStrPair = struct{ Head string; Tail string }

type XalResPair = struct{ Head bool; Tail any }

type XalRes[A any] = struct{ Head bool; Tail A }

type XalPred[A any] = func(A) bool

// Discards an error message and returns the empty failure sentinel (nil . nil).
func xalFailCons(_msg any) struct{ Head bool; Tail any } {
	return alCons(nil, nil)
}

// Packs an extraction failure message into a 3-slot result vector for callers expecting a triple.
func xalFailVec3(msg string) []any {
	return []any{nil, msg, nil}
}

// Writes a string to stdout, stripping a trailing newline because Alien's print appends one.
// !caps: !io
func xalWriteStdout(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, -1) == 10) {
		return print(alSub(s, 0, alWrap((n - 1))))
	} else {
		return print(s)
	}
}

// Writes diagnostics to stderr when /dev/stderr exists, falling back to stdout otherwise.
// !caps: (!io !fs)
func xalWriteStderr(s string) any {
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
		return xalWriteStdout(s)
	}
}

// Prints a prefixed alien-lean error diagnostic to stderr and returns the specified exit status.
// !caps: (!io !fs)
func xalErrCode(msg string, code int64) int64 {
	xalWriteStderr(alCat("alien-lean: error: ", msg, "\n"))
	return code
}

// Prints a prefixed alien-lean error diagnostic to stderr and returns exit code 1.
// !caps: (!io !fs)
func xalErr(msg string) int64 {
	return xalErrCode(msg, 1)
}

// Returns the smaller of two fixnums.
func xalMin2(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Tail-recursively prepends a reversed list onto a tail list without stack growth.
func xalRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xalRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Concatenates two lists in linear time using tail-recursive reversal.
func xalAppendFast[A any](xs []A, ys []A) []A {
	return xalRevAppend(reverse(xs), ys)
}

// Tail-recursively checks that every element of a list satisfies a predicate function.
func xalListAllP[A any](pred XalPred[A], xs []A) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xalListAllP(pred, alTail(xs))
	} else {
		return nil
	}
}

// Tail-recursively maps a function over a list into a reversed accumulator.
func xalListMapRev[A any, B any](f func(A) B, xs []A, acc []B) []B {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalListMapRev(f, alTail(xs), alCons(f(alHead(xs)), acc))
	}
}

// Maps a pure function over a list in linear time preserving element order.
func xalListMap[A any, B any](f func(A) B, xs []A) []B {
	return xalListMapRev(f, xs, nil)
}

// Tail-recursively counts elements of a proper list, returning -1 if an improper tail is encountered.
func xalProperListLenLoop(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xalProperListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Returns the length of a proper list, or -1 for dotted/non-list values.
func xalProperListLen(xs any) int64 {
	return xalProperListLenLoop(xs, 0)
}

// Tests whether a value is a nil-terminated proper list.
func xalProperListP(xs any) bool {
	return (xalProperListLen(xs) >= 0)
}

// Validates that a value is a proper list whose elements are all symbols (e.g. law binder lists).
func xalAllSymbolsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && symbolp(alHead(xs))) {
		return xalAllSymbolsP(alTail(xs))
	} else {
		return nil
	}
}

// Checks the 5-element syntactic shape of law/bidi-law/verify-theorem forms before purity checking.
func xalLawFormValidP(f any) any {
	return alAnd(
		(xalProperListLen(f) == 5),
		func() any {
			return alAnd(
				symbolp(alHead(alTail(f))),
				func() any {
					return alAnd(
						(!(alHead(alTail(f)) == nil)),
						func() any {
							return alAnd((!(alEq(alHead(alTail(f)), true))), func() any { return xalAllSymbolsP(nth(2, f)) })
						},
					)
				},
			)
		},
	)
}

// Builds a uniform error result for syntactically invalid law or verify-theorem declarations.
func xalMalformedLaw(f any) any {
	return alCons(nil, alCat("Malformed ", alStr(alHead(f)), ": expected (name (vars...) lhs rhs)"))
}

// Computes non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
// !caps: !io
func xalMsSince(t0 any) any {
	dt := (sysTimeNs() - t0)
	if (dt < 0) {
		return 0
	} else {
		return alDiv(dt, 1000000)
	}
}

// Formats a nanosecond duration as rounded milliseconds with one decimal digit for CLI timing logs.
func xalFormatMs(dtNs any) any {
	safeDt := func() any { if (dtNs < 0) { return 0 }; return dtNs }()
	tenths := alDiv((safeDt + 50000), 100000)
	whole := alDiv(tenths, 10)
	frac := alMod(tenths, 10)
	return alCat(alStr(whole), ".", alStr(frac))
}

// Checks via sys-stat that a path exists and is not a directory.
// !caps: !fs-ro
func xalRegularFileP(path string) bool {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))))
}

// Checks that a path is a regular file with any POSIX execute permission bit (0o111) set.
// !caps: !fs-ro
func xalExecutableP(path string) bool {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Scans backwards to strip trailing ASCII space, tab, CR, and LF bytes from a string.
func xalTrimWsRight(s string, i int64) string {
	if (i <= 0) {
		return ""
	} else {
		c := alAt(s, alWrap((i - 1)))
		if ((c == 32) || (c == 10) || (c == 13) || (c == 9)) {
			return xalTrimWsRight(s, alWrap((i - 1)))
		} else {
			return alSub(s, 0, i)
		}
	}
}

// Trims trailing ASCII whitespace from a string.
func xalTrimRight(s string) string {
	return xalTrimWsRight(s, alLen(s))
}

// Tail-recursively counts newline bytes in a string using fast byte-search scans.
func xalCountLinesLoop(s string, i int64, n int64, acc int64) int64 {
	hit := bytesFindByte(s, i, 10)
	if (hit < 0) {
		return acc
	} else {
		return xalCountLinesLoop(s, alWrap((hit + 1)), n, alWrap((acc + 1)))
	}
}

// Counts display lines in emitted Lean source, counting a non-newline-terminated final line.
func xalCountLines(s string) int64 {
	n := alLen(s)
	if (n == 0) {
		return 0
	} else {
		nls := xalCountLinesLoop(s, 0, n, 0)
		if (alAt(s, alWrap((n - 1))) == 10) {
			return nls
		} else {
			return alWrap((nls + 1))
		}
	}
}

// Reports whether a string contains a literal byte substring.
func xalStrContainsP(hay string, needle string) bool {
	return (stringFind(hay, needle, 0) >= 0)
}

// Reports whether a string starts with a given literal byte prefix.
func xalStrStartsWithP(s string, pfx string) bool {
	return stringEqAt(s, 0, pfx)
}

// Joins Lean source fragments in one allocation without building an interleaved list.
func xalJoin(items XalStrList, sep string) string {
	return stringJoin(items, sep)
}

// Walks a vector backwards to construct its element list in original order.
func xalVecToListLoop[A any](v []A, i int64, acc []A) []A {
	if (i < 0) {
		return acc
	} else {
		return xalVecToListLoop(v, alWrap((i - 1)), alCons(alAt(v, i), acc))
	}
}

// Converts a vector into a proper list for uniform AST traversal.
func xalVecToList[A any](v []A) []A {
	return xalVecToListLoop(v, alWrap((alLen(v) - 1)), nil)
}

// Source reader.  The extractor MUST read a program exactly as the compiler does, so it uses the builtin `parse-lisp`
// (the compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, dotted tails,
// ASCII case folding of symbols) instead of a private re-implementation; a re-implementation drifted (it did not know
// `|"|`, so `(quote |"|)` read as two atoms and a one-argument `eq` was extracted).  Guarded parsing uses pure `try-parse-lisp`.
// f64 values have no faithful Lean model (a Lean Float is not the runtime's IEEE double under every operation and the
// printed form is only opaque), so a float literal anywhere in a program -- code or quoted data -- is rejected here
// rather than modelled as exact.  (`|1.5|` is a symbol, not a float literal, and is accepted.)
// Checks that every byte in a string slice is an ASCII decimal digit.
func xalAllDigits(s string, idx int64, n int64) bool {
	if (idx >= n) {
		return true
	} else {
		cc := alAt(s, idx)
		if ((cc < 48) || (cc > 57)) {
			return nil
		} else {
			return xalAllDigits(s, alWrap((idx + 1)), n)
		}
	}
}

// Recognizes signed or unsigned base-10 integer spellings to distinguish exact ints from floats.
func xalIsIntStr(s string) bool {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		c0 := alAt(s, 0)
		if ((c0 == 45) && (n > 1)) {
			return xalAllDigits(s, 1, n)
		} else {
			return xalAllDigits(s, 0, n)
		}
	}
}

// Iteratively walks parsed S-expressions and vectors to detect any unmodelled f64 literal.
func xalHasF64P(stk []any) bool {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rest := alTail(stk)
		if f64p(x) {
			return true
		} else if pairp(x) {
			return xalHasF64P(alCons(alHead(x), alCons(alTail(x), rest)))
		} else if vecp(x) {
			return xalHasF64P(xalRevAppend(reverse(xalVecToList(x)), rest))
		} else {
			return xalHasF64P(rest)
		}
	}
}

// Parses Alien source via the compiler's own parse-lisp reader and fails closed on any f64 literal.
func xalParseLisp(src string) XalResPair {
	forms := parseLisp(src)
	if alTruthy(xalHasF64P([]any{forms})) {
		return alCons(nil, "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)")
	} else {
		return alCons(true, forms)
	}
}

// Parses Alien source with pure `try-parse-lisp`, returning `(t . forms)` or `(nil . msg)` without `!try`.
func xalParseLispGuarded(src string) XalResPair {
	r := tryParseLisp(src)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return alCons(nil, alCat("parse error: ", alStr(alAt(r, 1))))
	} else if alTruthy(xalHasF64P([]any{alAt(r, 1)})) {
		return alCons(nil, "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)")
	} else {
		return alCons(true, alAt(r, 1))
	}
}

// Pushes right-hand-side expressions of let-style bindings onto a traversal worklist.
func xalPushBindVals(binds any, stk any) any {
	if (binds == nil) {
		return stk
	} else {
		b := alHead(binds)
		if (pairp(b) && pairp(alTail(b))) {
			return xalPushBindVals(alTail(binds), alCons(alHead(alTail(b)), stk))
		} else {
			return xalPushBindVals(alTail(binds), stk)
		}
	}
}

// Pushes all test and body expressions from cond clauses onto a traversal worklist.
func xalPushCondClauses(clauses any, stk any) any {
	if (clauses == nil) {
		return stk
	} else {
		cl := alHead(clauses)
		if pairp(cl) {
			return xalPushCondClauses(alTail(clauses), xalRevAppend(cl, stk))
		} else {
			return xalPushCondClauses(alTail(clauses), stk)
		}
	}
}

// Recognizes the case-insensitive :when guard keyword inside match clauses.
func xalWhenKwP(x any) any {
	return (symbolp(x) && alEqual(stringDowncase(alStr(x)), ":when"))
}

// Returns (vec ok pat has-guard guard body-list)
func xalSplitMatchClause(cl any) any {
	if ((!pairp(cl)) || (!alTruthy(xalProperListP(cl)))) {
		return []any{nil, nil, nil, nil, nil}
	} else {
		pat := alHead(cl)
		rest := alTail(cl)
		if (pairp(rest) && alTruthy(xalWhenKwP(alHead(rest)))) {
			if (pairp(alTail(rest)) && pairp(alTail(alTail(rest)))) {
				return []any{true, pat, true, nth(1, rest), alTail(alTail(rest))}
			} else {
				return []any{nil, nil, nil, nil, nil}
			}
		} else {
			return []any{true, pat, nil, true, rest}
		}
	}
}

// Pushes body expressions of case clauses (skipping datum key lists) onto a traversal worklist.
func xalPushCaseClauses(clauses any, stk any) any {
	if (clauses == nil) {
		return stk
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && pairp(alTail(cl))) {
			return xalPushCaseClauses(alTail(clauses), xalRevAppend(alTail(cl), stk))
		} else {
			return xalPushCaseClauses(alTail(clauses), stk)
		}
	}
}

// Validates match clause structure and pushes each arm's optional :when guard and body onto the stack.
func xalPushMatchClauses(clauses any, stk any) any {
	if (clauses == nil) {
		return alCons(true, stk)
	} else {
		sr := xalSplitMatchClause(alHead(clauses))
		if (alAt(sr, 0) == nil) {
			return alCons(nil, nil)
		} else {
			hasg := alAt(sr, 2)
			guard := alAt(sr, 3)
			body := alAt(sr, 4)
			__th_1 := func() any { if alTruthy(hasg) { return alCons(guard, stk) }; return stk }()
			__th_2 := xalRevAppend(body, __th_1)
			return xalPushMatchClauses(alTail(clauses), __th_2)
		}
	}
}

// Identifies stateful, I/O, actor, FFI, JIT, or unmodelled float-vector primitives forbidden in pure code.
func xalImpureOpP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		raw := stringDowncase(alStr(sym))
		s := func() any { if ((alLen(raw) > 7) && alEqual(alSub(raw, 0, 7), "__xa_b_")) { return alSub(raw, 7, alLen(raw)) }; return raw }()
		return (alEqual(s, "defvar") ||
			alEqual(s, "setq") ||
			alEqual(s, "while") ||
			alEqual(s, "print") ||
			alEqual(s, "print-err") ||
			alEqual(s, "write-stdout") ||
			alEqual(s, "read-file") ||
			alEqual(s, "write-file") ||
			alEqual(s, "append-file") ||
			alEqual(s, "bytes-write-file") ||
			alEqual(s, "bytes-patch-u32") ||
			alEqual(s, "read-line") ||
			alEqual(s, "mmap-file") ||
			alEqual(s, "cli-args") ||
			alEqual(s, "spawn") ||
			alEqual(s, "pmap") ||
			alEqual(s, "pmap-vec") ||
			alEqual(s, "pfold") ||
			alEqual(s, "future") ||
			alEqual(s, "force") ||
			alEqual(s, "futurep") ||
			alEqual(s, "self") ||
			alEqual(s, "send") ||
			alEqual(s, "recv") ||
			alEqual(s, "recv-timeout") ||
			alEqual(s, "monitor") ||
			alEqual(s, "make-pid") ||
			alEqual(s, "xa-write-elf-raw") ||
			alEqual(s, "xa-try") ||
			alEqual(s, "error") ||
			alEqual(s, "return-val") ||
			alEqual(s, "catch-return") ||
			alEqual(s, "apply") ||
			alEqual(s, "funcall") ||
			alEqual(s, "sys-argv") ||
			alEqual(s, "sys-stat") ||
			alEqual(s, "sys-lstat") ||
			alEqual(s, "sys-readlink") ||
			alEqual(s, "sys-getcwd") ||
			alEqual(s, "sys-mkdir") ||
			alEqual(s, "sys-rename") ||
			alEqual(s, "sys-unlink") ||
			alEqual(s, "sys-time-ns") ||
			alEqual(s, "sys-readdir") ||
			alEqual(s, "sys-exec") ||
			alEqual(s, "proc-spawn") ||
			alEqual(s, "proc-write") ||
			alEqual(s, "proc-read-line") ||
			alEqual(s, "proc-wait") ||
			alEqual(s, "unix-listen") ||
			alEqual(s, "unix-accept") ||
			alEqual(s, "unix-connect") ||
			alEqual(s, "unix-read-line") ||
			alEqual(s, "unix-read-line-bounded") ||
			alEqual(s, "unix-write") ||
			alEqual(s, "unix-write-bounded") ||
			alEqual(s, "unix-close") ||
			alEqual(s, "node-listen") ||
			alEqual(s, "node-connect") ||
			alEqual(s, "xa-jit-call") ||
			alEqual(s, "xa-jit-sandbox") ||
			alEqual(s, "xa-jit-sandbox-stats") ||
			alEqual(s, "xa-jit-sandbox-isolated") ||
			alEqual(s, "f64-vec-make") ||
			alEqual(s, "f64-vec-from-list") ||
			alEqual(s, "f64-vec-len") ||
			alEqual(s, "f64-vec-ref") ||
			alEqual(s, "f64-vec-set") ||
			alEqual(s, "f64-vec-add") ||
			alEqual(s, "f64-vec-mul") ||
			alEqual(s, "f64-vec-scale") ||
			alEqual(s, "f64-vec-axpy") ||
			alEqual(s, "f64-vec-dot") ||
			alEqual(s, "f64-vec-sum") ||
			alEqual(s, "f32-vec-dot") ||
			alEqual(s, "f32-vec-sum"))
	}
}

// Recognizes pure core special forms accepted by the Lean extractor.
func xalPureSpecialP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("quote"):
		return true
	case alSym("if"):
		return true
	case alSym("let"):
		return true
	case alSym("par-let"):
		return true
	case alSym("let*"):
		return true
	case alSym("mv-let"):
		return true
	case alSym("bind"):
		return true
	case alSym("lambda"):
		return true
	case alSym("values"):
		return true
	case alSym("progn"):
		return true
	case alSym("with-arena"):
		return true
	case alSym("and"):
		return true
	case alSym("or"):
		return true
	case alSym("cond"):
		return true
	case alSym("case"):
		return true
	case alSym("match"):
		return true
	default:
		return nil
	}
}

// Builtin argument-count ranges, mirrored from the compiler (xa-builtin-info / xa-builtin-arity-range in
// src/xa_comp_analysis.aln): (min . max), max -1 = unbounded; nil = not checked here (+ * list append vec cat
// string-append and map accept any count).
func xalBuiltinArityRange(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("/"), alSym("mod"), alSym("fx+"), alSym("fx*"), alSym("fx/"), alSym("fxmod"), alSym("fxand"), alSym("fxor"), alSym("fxxor"), alSym("fxshl"), alSym("fxshr"), alSym("<"), alSym(">"), alSym("<="), alSym(">="), alSym("="), alSym("fx<"), alSym("fx>"), alSym("fx<="), alSym("fx>="), alSym("fx="), alSym("eq"), alSym("equal"), alSym("cons"), alSym("nth"), alSym("assoc"), alSym("member"), alSym("vec-ref"), alSym("i64-vec-make"), alSym("i64-vec-ref"), alSym("f32-vec-make"), alSym("f32-vec-ref"), alSym("f32-vec-add"), alSym("f32-vec-scale"), alSym("i32-vec-make"), alSym("i32-vec-ref"), alSym("i32-vec-add"), alSym("i32-vec-dot"), alSym("u8-vec-make"), alSym("u8-vec-ref"), alSym("map-get"), alSym("map-has"), alSym("map-del"), alSym("get"), alSym("has"), alSym("del"), alSym("char-code-at"), alSym("byte"), alSym("at"), alSym("list-head-or"):
		return alCons(2, 2)
	case alSym("car"), alSym("cdr"), alSym("cadr"), alSym("cddr"), alSym("caar"), alSym("cdar"), alSym("reverse"), alSym("length"), alSym("null"), alSym("not"), alSym("pairp"), alSym("numberp"), alSym("symbolp"), alSym("stringp"), alSym("vecp"), alSym("mapp"), alSym("i64-vecp"), alSym("f64-vecp"), alSym("f32-vecp"), alSym("i32-vecp"), alSym("u8-vecp"), alSym("vec-len"), alSym("i64-vec-from-list"), alSym("i64-vec-len"), alSym("i64-vec-sum"), alSym("f32-vec-from-list"), alSym("f32-vec-len"), alSym("i32-vec-from-list"), alSym("i32-vec-len"), alSym("i32-vec-sum"), alSym("u8-vec-from-list"), alSym("u8-vec-len"), alSym("u8-vec-sum"), alSym("map-len"), alSym("string-length"), alSym("symbol-to-string"), alSym("string-to-symbol"), alSym("sym"), alSym("number-to-string"), alSym("str"), alSym("string-to-number"), alSym("int"), alSym("len"):
		return alCons(1, 1)
	case alSym("vec-set"), alSym("i64-vec-set"), alSym("f32-vec-set"), alSym("i32-vec-set"), alSym("u8-vec-set"), alSym("u8-vec-find"), alSym("map-put"), alSym("put"), alSym("substring"), alSym("sub"), alSym("map-get-or"), alSym("get-or"), alSym("vec-get-or"):
		return alCons(3, 3)
	case alSym("make-map"):
		return alCons(0, 0)
	case alSym("-"):
		return alCons(1, -1)
	case alSym("fx-"):
		return alCons(1, 2)
	default:
		return nil
	}
}

// Formats a compiler-compatible arity mismatch diagnostic from a builtin's (min . max) range.
func xalArityErrorText(name string, rng struct{ Head int64; Tail int64 }, argc int64) string {
	return alCat("Arity mismatch: ", name, " expects ", func() any {
		if (alHead(rng) == alTail(rng)) {
			return alCat(alStr(alHead(rng)), func() any { if (alHead(rng) == 1) { return " argument" }; return " arguments" }())
		} else if (alTail(rng) < 0) {
			return alCat("at least ", alStr(alHead(rng)), func() any { if (alHead(rng) == 1) { return " argument" }; return " arguments" }())
		} else {
			return alCat(alStr(alHead(rng)), " to ", alStr(alTail(rng)), " arguments")
		}
	}(), ", got ", alStr(argc))
}

// nil when the call is fine (or not a checked builtin), else the compiler's error text
func xalBuiltinArityProblem(hd any, args any) any {
	rng := xalBuiltinArityRange(hd)
	if (rng == nil) {
		return nil
	} else {
		n := xalProperListLen(args)
		if ((n >= alHead(rng)) && ((alTail(rng) < 0) || (n <= alTail(rng)))) {
			return nil
		} else {
			return xalArityErrorText(alStr(hd), rng, n)
		}
	}
}

// Whitelists every pure Alien builtin that has a faithful definition in the Lean AVal prelude.
func xalPureBuiltinP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("+"):
		return true
	case alSym("-"):
		return true
	case alSym("*"):
		return true
	case alSym("/"):
		return true
	case alSym("mod"):
		return true
	case alSym("fx+"):
		return true
	case alSym("fx-"):
		return true
	case alSym("fx*"):
		return true
	case alSym("fx/"):
		return true
	case alSym("fxmod"):
		return true
	case alSym("fxand"):
		return true
	case alSym("fxor"):
		return true
	case alSym("fxxor"):
		return true
	case alSym("fxshl"):
		return true
	case alSym("fxshr"):
		return true
	case alSym("<"):
		return true
	case alSym(">"):
		return true
	case alSym("<="):
		return true
	case alSym(">="):
		return true
	case alSym("="):
		return true
	case alSym("fx<"):
		return true
	case alSym("fx>"):
		return true
	case alSym("fx<="):
		return true
	case alSym("fx>="):
		return true
	case alSym("fx="):
		return true
	case alSym("eq"):
		return true
	case alSym("equal"):
		return true
	case alSym("cons"):
		return true
	case alSym("car"):
		return true
	case alSym("cdr"):
		return true
	case alSym("cadr"):
		return true
	case alSym("cddr"):
		return true
	case alSym("caar"):
		return true
	case alSym("cdar"):
		return true
	case alSym("list"):
		return true
	case alSym("append"):
		return true
	case alSym("reverse"):
		return true
	case alSym("length"):
		return true
	case alSym("nth"):
		return true
	case alSym("assoc"):
		return true
	case alSym("member"):
		return true
	case alSym("list-head-or"):
		return true
	case alSym("null"):
		return true
	case alSym("not"):
		return true
	case alSym("pairp"):
		return true
	case alSym("numberp"):
		return true
	case alSym("symbolp"):
		return true
	case alSym("stringp"):
		return true
	case alSym("vecp"):
		return true
	case alSym("mapp"):
		return true
	case alSym("i64-vecp"):
		return true
	case alSym("f64-vecp"):
		return true
	case alSym("f32-vecp"):
		return true
	case alSym("i32-vecp"):
		return true
	case alSym("u8-vecp"):
		return true
	case alSym("vec"):
		return true
	case alSym("vec-ref"):
		return true
	case alSym("vec-set"):
		return true
	case alSym("vec-len"):
		return true
	case alSym("vec-get-or"):
		return true
	case alSym("i64-vec-make"):
		return true
	case alSym("i64-vec-from-list"):
		return true
	case alSym("i64-vec-len"):
		return true
	case alSym("i64-vec-ref"):
		return true
	case alSym("i64-vec-set"):
		return true
	case alSym("i64-vec-sum"):
		return true
	case alSym("f32-vec-make"):
		return true
	case alSym("f32-vec-from-list"):
		return true
	case alSym("f32-vec-len"):
		return true
	case alSym("f32-vec-ref"):
		return true
	case alSym("f32-vec-set"):
		return true
	case alSym("f32-vec-add"):
		return true
	case alSym("f32-vec-scale"):
		return true
	case alSym("i32-vec-make"):
		return true
	case alSym("i32-vec-from-list"):
		return true
	case alSym("i32-vec-len"):
		return true
	case alSym("i32-vec-ref"):
		return true
	case alSym("i32-vec-set"):
		return true
	case alSym("i32-vec-add"):
		return true
	case alSym("i32-vec-dot"):
		return true
	case alSym("i32-vec-sum"):
		return true
	case alSym("u8-vec-make"):
		return true
	case alSym("u8-vec-from-list"):
		return true
	case alSym("u8-vec-len"):
		return true
	case alSym("u8-vec-ref"):
		return true
	case alSym("u8-vec-set"):
		return true
	case alSym("u8-vec-find"):
		return true
	case alSym("u8-vec-sum"):
		return true
	case alSym("make-map"):
		return true
	case alSym("map"):
		return true
	case alSym("map-get"):
		return true
	case alSym("map-get-or"):
		return true
	case alSym("map-put"):
		return true
	case alSym("map-has"):
		return true
	case alSym("map-del"):
		return true
	case alSym("map-len"):
		return true
	case alSym("get"):
		return true
	case alSym("get-or"):
		return true
	case alSym("put"):
		return true
	case alSym("has"):
		return true
	case alSym("del"):
		return true
	case alSym("string-length"):
		return true
	case alSym("string-append"):
		return true
	case alSym("cat"):
		return true
	case alSym("substring"):
		return true
	case alSym("sub"):
		return true
	case alSym("char-code-at"):
		return true
	case alSym("byte"):
		return true
	case alSym("symbol-to-string"):
		return true
	case alSym("string-to-symbol"):
		return true
	case alSym("sym"):
		return true
	case alSym("number-to-string"):
		return true
	case alSym("str"):
		return true
	case alSym("string-to-number"):
		return true
	case alSym("int"):
		return true
	case alSym("len"):
		return true
	case alSym("at"):
		return true
	default:
		return nil
	}
}

// Parses a let/bind/lambda target into `(vec sym has-ty ty)` (or nil on nil/t rebinding or bad shape).
func xalLetLhsParts(lhs any) any {
	if (symbolp(lhs) && (!(lhs == nil)) && (!(alEq(lhs, true)))) {
		return []any{lhs, nil, nil}
	} else if (pairp(lhs) &&
		(xalProperListLen(lhs) == 2) &&
		symbolp(alHead(lhs)) &&
		(!(alHead(lhs) == nil)) &&
		(!(alTruthy(xalnTagP(lhs, true))))) {
		return []any{alHead(lhs), true, alHead(alTail(lhs))}
	} else {
		return nil
	}
}

// Extracts the bound variable symbol from a possibly type-annotated let binding target.
func xalLetLhsSym(lhs any) any {
	lp := xalLetLhsParts(lhs)
	if (lp == nil) {
		return nil
	} else {
		return alAt(lp, 0)
	}
}

// Rejects duplicate binding names (case-insensitively) within parallel let/par-let headers.
func xalLetBindsNoDupP(binds any, seen any) any {
	if (binds == nil) {
		return true
	} else {
		b := alHead(binds)
		vs := func() any { if (pairp(b) && (xalProperListLen(b) == 2)) { return xalLetLhsSym(alHead(b)) }; return nil }()
		if (vs == nil) {
			return nil
		} else {
			key := stringDowncase(alStr(vs))
			if alHas(seen, key) {
				return nil
			} else {
				return xalLetBindsNoDupP(alTail(binds), alPut(seen, key, true))
			}
		}
	}
}

// Checks whether an Alien type expression has a faithful `AVal` runtime type guard (failing closed on unmodeled types).
func xalAvalGuardSupportedP(ty any) any {
	if (ty == nil) {
		return true
	} else if symbolp(ty) {
		s := xalUnbangTypeStr(ty)
		return (!(alEqual(s, "fn") ||
			alEqual(s, "function") ||
			alEqual(s, "slice") ||
			alEqual(s, "pid") ||
			alEqual(s, "future")))
	} else if (pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty))) {
		s := xalUnbangTypeStr(alHead(ty))
		args := alTail(ty)
		if (alEqual(s, "fn") || alEqual(s, "function") || alEqual(s, "values") || alEqual(s, "future")) {
			return nil
		} else if alEqual(s, "?") {
			return alAnd(pairp(args), func() any { return xalAvalGuardSupportedP(alHead(args)) })
		} else if alEqual(s, "tuple") {
			return true
		} else if alEqual(s, "struct") {
			return alAnd(pairp(args), func() any { return xalAvalGuardSupportedP(alHead(args)) })
		} else {
			return true
		}
	} else {
		return nil
	}
}

// Checks `AVal` runtime type-guard coverage across a list of optional type expressions.
func xalOptTypesAvalGuardSupportedP(tys any) any {
	if (tys == nil) {
		return true
	} else if ((alHead(tys) == nil) || alTruthy(xalAvalGuardSupportedP(alHead(tys)))) {
		return xalOptTypesAvalGuardSupportedP(alTail(tys))
	} else {
		return nil
	}
}

// Validates the shape, type annotations (including effect vars), and purity of all bindings in a let/let*/par-let form.
func xalValidLetBindsEffP(binds any, tmap any, epset any) any {
	if (binds == nil) {
		return true
	} else if (!pairp(binds)) {
		return nil
	} else {
		b := alHead(binds)
		if (pairp(b) && (xalProperListLen(b) == 2)) {
			lp := xalLetLhsParts(alHead(b))
			if ((!(lp == nil)) &&
				((alAt(lp, 1) == nil) ||
					(alTruthy(xalTypeExprPWithEff(alAt(lp, 2), tmap, epset, true, true)) &&
						alTruthy(xalTypePureOkP(alAt(lp, 2)))))) {
				return xalValidLetBindsEffP(alTail(binds), tmap, epset)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Validates the shape and optional type annotations of all bindings in a let/let*/par-let form.
func xalValidLetBindsP(binds any, tmap any) any {
	return xalValidLetBindsEffP(binds, tmap, nil)
}

// Extracts bound variable symbols in order from a bind/mv-let binder list supporting bare sym and typed (sym T).
func xalMvBinderSyms(bnds any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else {
		vs := xalLetLhsSym(alHead(bnds))
		return xalMvBinderSyms(
			alTail(bnds),
			func() any { if (vs == nil) { return acc }; return alCons(vs, acc) }(),
		)
	}
}

// Validates every binder in a bind/mv-let header, rejecting duplicates, `!` unique types, and invalid/nil annotations.
func xalValidMvBindersP(bnds any, tmap any, epset any, seen any) any {
	if (bnds == nil) {
		return true
	} else if (!pairp(bnds)) {
		return nil
	} else {
		lp := xalLetLhsParts(alHead(bnds))
		if (lp == nil) {
			return nil
		} else {
			key := stringDowncase(alStr(alAt(lp, 0)))
			if ((!(alHas(seen, key))) &&
				((alAt(lp, 1) == nil) ||
					(alTruthy(xalTypeExprPWithEff(alAt(lp, 2), tmap, epset, nil, true)) &&
						alTruthy(xalTypePureOkP(alAt(lp, 2)))))) {
				return xalValidMvBindersP(alTail(bnds), tmap, epset, alPut(seen, key, true))
			} else {
				return nil
			}
		}
	}
}

// Parses a lambda parameter list of bare or typed (sym T) binders while rejecting duplicates, nil/t rebinding, and explicit nil/t/_ types.
func xalParseLambdaParamsLoop(ps any, seen any, names any, types any) any {
	if (ps == nil) {
		return alCons(true, alCons(reverse(names), reverse(types)))
	} else if (!pairp(ps)) {
		return alCons(nil, nil)
	} else {
		lp := xalLetLhsParts(alHead(ps))
		if ((lp == nil) ||
			(alTruthy(alAt(lp, 1)) &&
				((alAt(lp, 2) == nil) || alEq(alAt(lp, 2), true) || alEq(alAt(lp, 2), alSym("_"))))) {
			return alCons(nil, nil)
		} else {
			key := stringDowncase(alStr(alAt(lp, 0)))
			if alHas(seen, key) {
				return alCons(nil, nil)
			} else {
				return xalParseLambdaParamsLoop(
					alTail(ps),
					alPut(seen, key, true),
					alCons(alAt(lp, 0), names),
					alCons(func() any { if alTruthy(alAt(lp, 1)) { return alAt(lp, 2) }; return nil }(), types),
				)
			}
		}
	}
}

// Parses `(lambda ((x T1) y) [-> RetType] body...)` into `(vec params ptypes has-ret ret-ty body)` or nil on bad syntax.
func xalParseLambdaForm(expr any) any {
	if (pairp(expr) &&
		alTruthy(xalProperListP(expr)) &&
		alEq(alHead(expr), alSym("lambda")) &&
		(xalProperListLen(expr) >= 3) &&
		alTruthy(xalProperListP(alHead(alTail(expr))))) {
		pr := xalParseLambdaParamsLoop(alHead(alTail(expr)), map[any]any{}, nil, nil)
		if (alHead(pr) == nil) {
			return nil
		} else {
			params := alHead(alTail(pr))
			ptypes := alTail(alTail(pr))
			rest := alTail(alTail(expr))
			if (pairp(rest) && alTruthy(xalArrowSymP(alHead(rest)))) {
				if (pairp(alTail(rest)) && pairp(alTail(alTail(rest)))) {
					return []any{params, ptypes, true, alHead(alTail(rest)), alTail(alTail(rest))}
				} else {
					return nil
				}
			} else if pairp(rest) {
				return []any{params, ptypes, nil, nil, rest}
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Ensures every clause in a cond form is a non-empty proper list.
func xalValidClausesP(clauses any) any {
	if (clauses == nil) {
		return true
	} else if (!pairp(clauses)) {
		return nil
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xalProperListP(cl))) {
			return xalValidClausesP(alTail(clauses))
		} else {
			return nil
		}
	}
}

// Records a bindable symbol in the lexical-scope map while ignoring nil and t constants.
func xalPureAddSym(s any, bnd XalSymSet) XalSymSet {
	if (symbolp(s) && (!(s == nil)) && (!(alEq(s, true)))) {
		return alPut(bnd, s, true)
	} else {
		return bnd
	}
}

// Inserts a list of parameter or binder symbols into the purity checker's lexical environment.
func xalPureAddSyms(syms []any, bnd XalSymSet) XalSymSet {
	if (syms == nil) {
		return bnd
	} else {
		return xalPureAddSyms(alTail(syms), xalPureAddSym(alHead(syms), bnd))
	}
}

// Extends the lexical environment with pattern variables from a list of match sub-patterns.
func xalPureAddPatVarsList(pats any, bnd any, vmap any) any {
	if (pats == nil) {
		return bnd
	} else {
		return xalPureAddPatVarsList(alTail(pats), xalPureAddPatVars(alHead(pats), bnd, vmap), vmap)
	}
}

// Adds variables bound by a match pattern (excluding wildcards, quotes, and nullary data ctors) to scope; patterns
// are pre-normalized by `xal-mnorm-pat`, so any `else` left in a pattern is an ordinary binder.
func xalPureAddPatVars(pat any, bnd any, vmap any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return bnd
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) ||
			((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil))) {
			return bnd
		} else {
			return alPut(bnd, pat, true)
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		if (alTruthy(xalnTagP(pat, alSym("quote"))) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
			return bnd
		} else {
			return xalPureAddPatVarsList(alTail(pat), bnd, vmap)
		}
	} else {
		return bnd
	}
}

// Pushes a list of expressions paired with a shared lexical environment onto the purity worklist.
func xalPurePush(exprs any, bnd any, stk any) any {
	if (exprs == nil) {
		return stk
	} else {
		return xalPurePush(alTail(exprs), bnd, alCons(alCons(alHead(exprs), bnd), stk))
	}
}

// The native comparator first checks object identity and raises on deep trees.
// A bounded query with only exact scalar leaves is independent of either case.
// Store a size bound in lexical bindings. Ordinary bindings carry the symbol t.
// Sums bounded structural sizes across compound key constructor arguments, aborting if budget runs out.
func xalKeyPartsSize(args any, bnd any, budget any) any {
	if (args == nil) {
		return 0
	} else if ((budget <= 0) || (!pairp(args))) {
		return nil
	} else {
		n := xalKeySize(alHead(args), bnd, budget)
		if (n == nil) {
			return nil
		} else {
			rest := xalKeyPartsSize(alTail(args), bnd, alWrap((budget - n)))
			if (rest == nil) {
				return nil
			} else {
				return alWrap((n + rest))
			}
		}
	}
}

// Bounds the structural size of a map/member/assoc key expression to guarantee identity-independent equality.
func xalKeySize(expr any, bnd any, budget any) any {
	if (budget <= 0) {
		return nil
	} else if ((expr == nil) || alEq(expr, true) || stringp(expr)) {
		return 1
	} else if numberp(expr) {
		if alTruthy(xalIsIntStr(alStr(expr))) {
			return 1
		} else {
			return nil
		}
	} else if symbolp(expr) {
		n := alGet(bnd, expr)
		if (numberp(n) && (n <= budget)) {
			return n
		} else {
			return nil
		}
	} else if (!pairp(expr)) {
		return nil
	} else if (alTruthy(xalnTagP(expr, alSym("quote"))) &&
		(xalProperListLen(expr) == 2) &&
		(symbolp(alHead(alTail(expr))) ||
			stringp(alHead(alTail(expr))) ||
			(alHead(alTail(expr)) == nil))) {
		return 1
	} else if ((!(alHas(bnd, alHead(expr)))) &&
		alTruthy(member(alHead(expr), []any{alSym("map"), alSym("vec"), alSym("list"), alSym("cons")}))) {
		n := xalKeyPartsSize(alTail(expr), bnd, alWrap((budget - 1)))
		if (n == nil) {
			return nil
		} else {
			return alWrap((n + 1))
		}
	} else {
		return nil
	}
}

// Verifies that every key position in a (map k v ...) literal satisfies the bounded scalar-leaf key check.
func xalMapLiteralKeysOk(args any, bnd any) any {
	if (args == nil) {
		return true
	} else {
		return alAnd(
			pairp(args),
			func() any {
				return alAnd(
					pairp(alTail(args)),
					func() any {
						return alAnd(
							xalKeySize(alHead(args), bnd, 64),
							func() any {
								return xalMapLiteralKeysOk(alTail(alTail(args)), bnd)
							},
						)
					},
				)
			},
		)
	}
}

// Enforces bounded, identity-independent keys on map, member, and assoc calls so Lean and runtime agree.
func xalVerifiedKeysP(expr any, bnd any) any {
	hd := alHead(expr)
	if alEq(hd, alSym("map")) {
		return xalMapLiteralKeysOk(alTail(expr), bnd)
	} else if alTruthy(member(
		hd,
		[]any{
			alSym("get"),
			alSym("map-get"),
			alSym("get-or"),
			alSym("map-get-or"),
			alSym("put"),
			alSym("map-put"),
			alSym("has"),
			alSym("map-has"),
			alSym("del"),
			alSym("map-del"),
		},
	)) {
		return alAnd(pairp(alTail(alTail(expr))), func() any { return xalKeySize(nth(2, expr), bnd, 64) })
	} else if alTruthy(member(hd, []any{alSym("member"), alSym("assoc")})) {
		return alAnd(pairp(alTail(expr)), func() any { return xalKeySize(alHead(alTail(expr)), bnd, 64) })
	} else {
		return true
	}
}

// Refines a lexical variable's key size to 1 in the then-branch of (symbolp x) or (stringp x) guards.
func xalKeyRefineThen(test any, bnd any) any {
	if (pairp(test) &&
		(xalProperListLen(test) == 2) &&
		alTruthy(member(alHead(test), []any{alSym("symbolp"), alSym("stringp")})) &&
		(!(alHas(bnd, alHead(test)))) &&
		symbolp(alHead(alTail(test))) &&
		alHas(bnd, alHead(alTail(test)))) {
		return alPut(bnd, alHead(alTail(test)), 1)
	} else {
		return bnd
	}
}

// Queues let/let* initializer expressions and propagates bounded key sizes into the body scope.
func xalPurePushLetLoop(binds any, evalBnd any, bodyBnd any, seqP any, rvals any) any {
	if (binds == nil) {
		return alCons(rvals, bodyBnd)
	} else {
		b := alHead(binds)
		vsym := xalLetLhsSym(alHead(b))
		rvals1 := alCons(alCons(alHead(alTail(b)), evalBnd), rvals)
		size := xalKeySize(alHead(alTail(b)), evalBnd, 64)
		bodyBnd1 := func() any { if (symbolp(vsym) && (!(vsym == nil)) && (!(alEq(vsym, true)))) { return alPut(bodyBnd, vsym, alOr(size, func() any { return true })) }; return bodyBnd }()
		return xalPurePushLetLoop(
			alTail(binds),
			func() any { if alTruthy(seqP) { return bodyBnd1 }; return evalBnd }(),
			bodyBnd1,
			seqP,
			rvals1,
		)
	}
}

// Schedules let/let*/par-let initializers and body forms in evaluation order for the purity verifier.
func xalPurePushLet(binds any, body any, bnd any, seqP any, rem any) any {
	lr := xalPurePushLetLoop(binds, bnd, bnd, seqP, nil)
	rvals := alHead(lr)
	bodyBnd := alTail(lr)
	stk1 := xalPurePush(reverse(body), bodyBnd, rem)
	return xalRevAppend(rvals, stk1)
}

// Pushes reversed cond clauses onto the purity stack so clauses are checked left-to-right.
func xalPurePushCondClausesRev(rclauses any, bnd any, stk any) any {
	if (rclauses == nil) {
		return stk
	} else {
		cl := alHead(rclauses)
		return xalPurePushCondClausesRev(
			alTail(rclauses),
			bnd,
			func() any { if pairp(cl) { return xalPurePush(reverse(cl), bnd, stk) }; return stk }(),
		)
	}
}

// Pushes reversed case clause bodies onto the purity stack without treating key datums as expressions.
func xalPurePushCaseClausesRev(rclauses any, bnd any, stk any) any {
	if (rclauses == nil) {
		return stk
	} else {
		cl := alHead(rclauses)
		return xalPurePushCaseClausesRev(
			alTail(rclauses),
			bnd,
			func() any { if (pairp(cl) && pairp(alTail(cl))) { return xalPurePush(reverse(alTail(cl)), bnd, stk) }; return stk }(),
		)
	}
}

// Validates reversed match arms and queues each arm's :when guard and body under its pattern bindings.
func xalPurePushMatchClausesRev(rclauses any, bnd any, vmap any, stk any) any {
	if (rclauses == nil) {
		return alCons(true, stk)
	} else {
		sr := xalSplitMatchClause(alHead(rclauses))
		if (alAt(sr, 0) == nil) {
			return alCons(nil, nil)
		} else {
			armBnd := xalPureAddPatVars(alAt(sr, 1), bnd, vmap)
			stk1 := xalPurePush(reverse(alAt(sr, 4)), armBnd, stk)
			stk2 := func() any { if alTruthy(alAt(sr, 2)) { return alCons(alCons(alAt(sr, 3), armBnd), stk1) }; return stk1 }()
			return xalPurePushMatchClausesRev(alTail(rclauses), bnd, vmap, stk2)
		}
	}
}

// Tail-recursive static purity, arity, key-safety, and model-coverage verifier over an expression worklist.
func xalCheckExprPureLoop(stk any, ctx any, allowed any, effects any, vmap any, tmap any, epset any) any {
	if (stk == nil) {
		return alCons(true, nil)
	} else {
		item := alHead(stk)
		expr := alHead(item)
		bnd := alTail(item)
		rem := alTail(stk)
		if vecp(expr) {
			return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap, epset)
		} else if (!pairp(expr)) {
			if ((!symbolp(expr)) || (expr == nil) || alEq(expr, true) || alHas(bnd, expr)) {
				return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap, epset)
			} else if ((!(vmap == nil)) && alHas(vmap, expr) && (alAt(alGet(vmap, expr), 2) == nil)) {
				return alCons(nil, alCat("Lean verify error: bare nullary constructor ", alStr(expr), " is a function value at runtime (write (", alStr(expr), ") to construct it)"))
			} else if (alTruthy(xalImpureOpP(expr)) || ((!(effects == nil)) && alHas(effects, expr))) {
				return alCons(nil, alCat("Lean verify error: effectful op/function cannot be used as value: ", alStr(expr)))
			} else if alTruthy(xalPureSpecialP(expr)) {
				return alCons(nil, alCat("Lean verify error: special form cannot be used as value: ", alStr(expr)))
			} else if ((((!(allowed == nil)) && alHas(allowed, expr)) || alTruthy(xalPureBuiltinP(expr))) &&
				(!((!(vmap == nil)) && alHas(vmap, expr) && (alAt(alGet(vmap, expr), 2) == nil)))) {
				return alCons(nil, alCat("Lean verify error: first-class function value is unsupported: ", alStr(expr)))
			} else if alTruthy(xalKnownTypeSymP(expr)) {
				return alCons(nil, alCat("Lean verify error: unbound variable ", alStr(expr), " in ", ctx, " (a type name used as a value, e.g. a return type written after the parameter list; the compiler rejects it with Unbound variable)"))
			} else {
				return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap, epset)
			}
		} else {
			hd := alHead(expr)
			if (pairp(hd) && alEq(alHead(hd), alSym("lambda"))) {
				li := xalParseLambdaForm(hd)
				if ((!(li == nil)) &&
					alTruthy(xalProperListP(alTail(expr))) &&
					(xalProperListLen(alTail(expr)) == xalProperListLen(alAt(li, 0))) &&
					alTruthy(xalCheckOptTypesValidEffP(alAt(li, 1), tmap, epset, nil, true)) &&
					alTruthy(xalOptTypesPureOkP(alAt(li, 1))) &&
					alTruthy(xalOptTypesAvalGuardSupportedP(alAt(li, 1))) &&
					((alAt(li, 2) == nil) ||
						(alTruthy(xalTypeExprPWithEff(alAt(li, 3), tmap, epset, nil, true)) &&
							alTruthy(xalTypePureOkP(alAt(li, 3))) &&
							alTruthy(xalAvalGuardSupportedP(alAt(li, 3)))))) {
					bodyBnd := xalPureAddSyms(alAt(li, 0), bnd)
					stk1 := xalPurePush(reverse(alAt(li, 4)), bodyBnd, rem)
					stk2 := xalPurePush(reverse(alTail(expr)), bnd, stk1)
					return xalCheckExprPureLoop(stk2, ctx, allowed, effects, vmap, tmap, epset)
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": malformed or invalid lambda application"))
				}
			} else if (!symbolp(hd)) {
				return alCons(nil, alCat("purity violation in ", ctx, ": non-symbol call head"))
			} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
				return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap, epset)
			} else if alTruthy(xalImpureOpP(hd)) {
				return alCons(nil, alCat("purity violation in ", ctx, ": forbidden impure form (", alStr(hd), " ...)"))
			} else if alEq(hd, alSym("lambda")) {
				li := xalParseLambdaForm(expr)
				if ((!(li == nil)) &&
					alTruthy(xalCheckOptTypesValidEffP(alAt(li, 1), tmap, epset, nil, true)) &&
					alTruthy(xalOptTypesPureOkP(alAt(li, 1))) &&
					alTruthy(xalOptTypesAvalGuardSupportedP(alAt(li, 1))) &&
					((alAt(li, 2) == nil) ||
						(alTruthy(xalTypeExprPWithEff(alAt(li, 3), tmap, epset, nil, true)) &&
							alTruthy(xalTypePureOkP(alAt(li, 3))) &&
							alTruthy(xalAvalGuardSupportedP(alAt(li, 3)))))) {
					bodyBnd := xalPureAddSyms(alAt(li, 0), bnd)
					stk1 := xalPurePush(reverse(alAt(li, 4)), bodyBnd, rem)
					return xalCheckExprPureLoop(stk1, ctx, allowed, effects, vmap, tmap, epset)
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": malformed or invalid lambda form"))
				}
			} else if (alEq(hd, alSym("if")) && (xalProperListLen(expr) == 4)) {
				test := alHead(alTail(expr))
				return xalCheckExprPureLoop(
					alCons(alCons(test, bnd), alCons(alCons(nth(2, expr), xalKeyRefineThen(test, bnd)), alCons(alCons(nth(3, expr), bnd), rem))),
					ctx,
					allowed,
					effects,
					vmap,
					tmap,
					epset,
				)
			} else if (alEq(hd, alSym("map")) &&
				(alHas(bnd, alSym("make-map")) ||
					alHas(bnd, alSym("map-put")) ||
					((!(effects == nil)) && alHas(effects, alSym("make-map"))) ||
					((!(effects == nil)) && alHas(effects, alSym("map-put"))))) {
				return alCons(nil, alCat("Lean verify error: shadowed map constructor in ", ctx))
			} else if (!(alTruthy(xalVerifiedKeysP(expr, bnd)))) {
				return alCons(nil, alCat("Lean verify error: unbounded or identity-sensitive key in ", ctx, " (", alStr(hd), ")"))
			} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) {
				if (alTruthy(xalProperListP(expr)) &&
					(xalProperListLen(expr) >= 3) &&
					alTruthy(xalValidLetBindsEffP(alHead(alTail(expr)), tmap, epset)) &&
					(alEq(hd, alSym("let*")) || alTruthy(xalLetBindsNoDupP(alHead(alTail(expr)), map[any]any{})))) {
					return xalCheckExprPureLoop(
						xalPurePushLet(alHead(alTail(expr)), alTail(alTail(expr)), bnd, alEq(hd, alSym("let*")), rem),
						ctx,
						allowed,
						effects,
						vmap,
						tmap,
						epset,
					)
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": malformed or duplicate ", alStr(hd), " bindings"))
				}
			} else if (alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) {
				if (alTruthy(xalProperListP(expr)) &&
					(xalProperListLen(expr) >= 4) &&
					alTruthy(xalProperListP(alHead(alTail(expr)))) &&
					alTruthy(xalValidMvBindersP(alHead(alTail(expr)), tmap, epset, map[any]any{}))) {
					prod := nth(2, expr)
					bodyBnd := xalPureAddSyms(xalMvBinderSyms(alHead(alTail(expr)), nil), bnd)
					stk1 := xalPurePush(reverse(alTail(alTail(alTail(expr)))), bodyBnd, rem)
					stk2 := func() any { if (pairp(prod) && alTruthy(xalnTagP(prod, alSym("values"))) && alTruthy(xalProperListP(prod))) { return xalPurePush(reverse(alTail(prod)), bnd, stk1) }; return alCons(alCons(prod, bnd), stk1) }()
					return xalCheckExprPureLoop(stk2, ctx, allowed, effects, vmap, tmap, epset)
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": malformed ", alStr(hd), " form"))
				}
			} else if (alEq(hd, alSym("values")) && (!(xalProperListLen(alTail(expr)) == 1))) {
				return alCons(nil, alCat("unsupported in verified model in ", ctx, ": (values ...) with ", alStr(xalProperListLen(alTail(expr))), " value(s) is only modelled as the direct producer of bind/mv-let (the runtime returns only the first value in every other context)"))
			} else if alEq(hd, alSym("cond")) {
				if (alTruthy(xalProperListP(expr)) && alTruthy(xalValidClausesP(alTail(expr)))) {
					return xalCheckExprPureLoop(
						xalPurePushCondClausesRev(reverse(alTail(expr)), bnd, rem),
						ctx,
						allowed,
						effects,
						vmap,
						tmap,
						epset,
					)
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": malformed cond clauses"))
				}
			} else if alEq(hd, alSym("case")) {
				if (alTruthy(xalProperListP(expr)) &&
					(xalProperListLen(expr) >= 2) &&
					alTruthy(xalValidCaseClausesP(alTail(alTail(expr)), nil))) {
					scrut := alHead(alTail(expr))
					stk1 := xalPurePushCaseClausesRev(reverse(alTail(alTail(expr))), bnd, rem)
					return xalCheckExprPureLoop(alCons(alCons(scrut, bnd), stk1), ctx, allowed, effects, vmap, tmap, epset)
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": malformed case form"))
				}
			} else if alEq(hd, alSym("match")) {
				if (alTruthy(xalProperListP(expr)) &&
					(xalProperListLen(expr) >= 2) &&
					alTruthy(xalProperListP(alTail(alTail(expr))))) {
					scrut := alHead(alTail(expr))
					mr := xalPurePushMatchClausesRev(reverse(alTail(alTail(expr))), bnd, vmap, rem)
					if (alHead(mr) == nil) {
						return alCons(nil, alCat("purity violation in ", ctx, ": malformed match clause (check :when guard and body)"))
					} else {
						return xalCheckExprPureLoop(
							alCons(alCons(scrut, bnd), alTail(mr)),
							ctx,
							allowed,
							effects,
							vmap,
							tmap,
							epset,
						)
					}
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": malformed match form"))
				}
			} else if ((!(effects == nil)) && alHas(effects, hd)) {
				return alCons(nil, alCat("purity violation in ", ctx, ": pure code cannot call effectful function ", alStr(hd), " (", alGet(effects, hd), ")"))
			} else if (alTruthy(xalProperListP(alTail(expr))) &&
				alTruthy(xalPureBuiltinP(hd)) &&
				(!(alHas(bnd, hd))) &&
				(!((!(allowed == nil)) && alHas(allowed, hd))) &&
				alTruthy(xalBuiltinArityProblem(hd, alTail(expr)))) {
				return alCons(nil, xalBuiltinArityProblem(hd, alTail(expr)))
			} else if (alTruthy(xalPureSpecialP(hd)) ||
				alTruthy(xalPureBuiltinP(hd)) ||
				((!(allowed == nil)) && alHas(allowed, hd))) {
				if alTruthy(xalProperListP(alTail(expr))) {
					return xalCheckExprPureLoop(
						xalPurePush(reverse(alTail(expr)), bnd, rem),
						ctx,
						allowed,
						effects,
						vmap,
						tmap,
						epset,
					)
				} else {
					return alCons(nil, alCat("purity violation in ", ctx, ": improper call form (", alStr(hd), " ...)"))
				}
			} else {
				return alCons(nil, alCat("purity violation in ", ctx, ": disallowed or unmodeled op (", alStr(hd), " ...)"))
			}
		}
	}
}

// Lists collection type names that permit Alien's linear-ownership '!' prefix (e.g. !map, !vec).
func xalBangBaseP(s any) any {
	return (alEqual(s, "vec") ||
		alEqual(s, "map") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Lowercases a type name and strips a valid leading linear-ownership '!' sigil.
func xalUnbangTypeStr(sym any) any {
	s := stringDowncase(func() any { if symbolp(sym) { return alStr(sym) }; return sym }())
	if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
		base := alSub(s, 1, alLen(s))
		if alTruthy(xalBangBaseP(base)) {
			return base
		} else {
			return s
		}
	} else {
		return s
	}
}

// Recognizes built-in Alien type keywords (scalars, vectors, maps, lists, pairs, pids, futures).
func xalKnownTypeSymP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		s := xalUnbangTypeStr(sym)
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
			alEqual(s, "future"))
	}
}

// Typed runtime guards of the AVal model (see the SOUNDNESS POLICY): AOT enforces runtime parameter, return,
// and struct/data constructor field guards across i64 (61-bit fixnum, 64-bit for raw all-i64 structs), nullable
// `(? T)`, length-only `(tuple ...)`, `pvec`, primitives, structs, and ADTs.
// Tests whether a type annotation denotes a 61-bit fixnum-checked integer (i64, int, or fixnum).
func xalI64TypeP(ty any) any {
	if ((ty == nil) || (!symbolp(ty))) {
		return nil
	} else {
		s := xalUnbangTypeStr(ty)
		return (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum"))
	}
}

// Tests whether a type annotation denotes an IEEE-754 float (f64 or float).
func xalF64TypeP(ty any) any {
	if ((ty == nil) || (!symbolp(ty))) {
		return nil
	} else {
		s := xalUnbangTypeStr(ty)
		return (alEqual(s, "f64") || alEqual(s, "float"))
	}
}

// Detects all-i64 field type lists used for raw-i64 struct detection.
func xalAllI64TypesP(ftypes []any) bool {
	return xalListAllP(
		func(ty any) any {
			return xalI64TypeP(ty)
		},
		ftypes,
	)
}

// Detects whether a struct declaration qualifies for AOT's unboxed raw-i64 layout (non-generic, 1..6 i64 fields).
func xalStructRawI64P(srec any) any {
	ftypes := alAt(srec, 2)
	hasT := alAt(srec, 3)
	tparams := alAt(srec, 4)
	return alAnd(
		hasT,
		func() any {
			return alAnd(
				(tparams == nil),
				func() any {
					return alAnd(
						pairp(ftypes),
						func() any {
							return alAnd((xalProperListLen(ftypes) <= 6), func() any { return xalAllI64TypesP(ftypes) })
						},
					)
				},
			)
		},
	)
}

// Detects whether a struct declaration qualifies for AOT's unboxed raw-f64 layout (non-generic, 1..6 f64 fields).
func xalStructRawF64P(srec any) any {
	ftypes := alAt(srec, 2)
	hasT := alAt(srec, 3)
	tparams := alAt(srec, 4)
	return alAnd(
		hasT,
		func() any {
			return alAnd(
				(tparams == nil),
				func() any {
					return alAnd(
						pairp(ftypes),
						func() any {
							return alAnd(
								(xalProperListLen(ftypes) <= 6),
								func() any {
									return xalListAllP(
										func(ty any) any {
											return xalF64TypeP(ty)
										},
										ftypes,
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

// Emits the Lean `AVal -> Bool` runtime type-guard predicate matching AOT's subtag check for struct `sn` (152/120/104).
func xalStructGuardPred(sn any, srec any) any {
	tag := xalLeanStr(alCat("__struct_", alStr(sn)))
	nf := alStr(xalProperListLen(alAt(srec, 1)))
	if alTruthy(xalStructRawI64P(srec)) {
		return alCat("(aIsRawStruct 0 ", tag, " ", nf, ")")
	} else if alTruthy(xalStructRawF64P(srec)) {
		return alCat("(aIsRawStruct 1 ", tag, " ", nf, ")")
	} else {
		return alCat("(aIsBoxedStruct ", tag, " ", nf, ")")
	}
}

// Strips one or more leading `(? ...)` nullable wrappers, returning `(cons is-opt inner-type)`.
func xalUnwrapOptType(ty any, isOpt any) any {
	if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		alEqual(xalUnbangTypeStr(alHead(ty)), "?") &&
		pairp(alTail(ty)) &&
		(alTail(alTail(ty)) == nil)) {
		return xalUnwrapOptType(alHead(alTail(ty)), true)
	} else {
		return alCons(isOpt, ty)
	}
}

// Unwraps `(struct Name)` to `Name` only when `Name` is a declared struct or ADT in `tenv`.
func xalUnwrapStructType(ty any, tenv any) any {
	if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		alEqual(xalUnbangTypeStr(alHead(ty)), "struct") &&
		pairp(alTail(ty)) &&
		(alTail(alTail(ty)) == nil) &&
		symbolp(alHead(alTail(ty))) &&
		alTruthy(func() any {
			nm := alHead(alTail(ty))
			smap := xalTenvSmap(tenv)
			dmap := xalTenvDmap(tenv)
			return (((!(smap == nil)) && alHas(smap, nm)) || ((!(dmap == nil)) && alHas(dmap, nm)))
		}())) {
		return alHead(alTail(ty))
	} else {
		return ty
	}
}

// Wraps an emitted AVal function body with AOT-faithful parameter and return runtime type guards.
func xalFnI64Guard(d any, bstr any, tenv any) any {
	pnames := xalListMap(
		func(p any) any {
			return xalLeanVar(p)
		},
		alAt(d, 1),
	)
	rbody := xalAvalWrapRetGuardDef(alAt(d, 4), bstr, tenv)
	return xalAvalWrapParamsGuards(pnames, alAt(d, 3), rbody, tenv, nil)
}

// Wraps a constructor or struct body expression with AOT-faithful runtime field type guards.
func xalFieldConds(ftypes any, names any, body any, tenv any, allowBig any) any {
	return xalAvalWrapParamsGuards(names, ftypes, body, tenv, allowBig)
}

// data-constructor application: bind the already-emitted arguments so the guard and the value share one evaluation.
func xalDataCtorWrap(tag string, ftypes []any, es XalStrList, tenv any) string {
	names := xalDataCtorNames(xalProperListLen(es), 1, nil)
	elems := alCons(alCat("AVal.err ", xalLeanStr(tag)), names)
	vecs := alCat("(AVal.vec [", xalJoin(elems, ", "), "])")
	inner := xalFieldConds(ftypes, names, vecs, tenv, nil)
	return alCat("(", xalDataCtorLets(names, es), inner, ")")
}

// Generates temporary Lean let-binder names (__xg1, __xg2, ...) to evaluate constructor args once.
func xalDataCtorNames(n int64, i int64, acc XalStrList) XalStrList {
	if (i > n) {
		return reverse(acc)
	} else {
		return xalDataCtorNames(n, alWrap((i + 1)), alCons(alCat("__xg", alStr(i)), acc))
	}
}

// Formats chained Lean `let __xgN := expr;` bindings preceding a guarded data constructor vector.
func xalDataCtorLets(names XalStrList, es XalStrList) string {
	if (names == nil) {
		return ""
	} else {
		return alCat("let ", alHead(names), " := ", alHead(es), "; ", xalDataCtorLets(alTail(names), alTail(es)))
	}
}

// Tail-recursively parses bare, typed (x ty), and refined (x ty pred) parameter declarations.
func xalParseParamListLoop(ps any, names any, types any, hasT any, preqs any) any {
	if (ps == nil) {
		return alCons(true, []any{reverse(names), reverse(types), hasT, reverse(preqs)})
	} else if (!pairp(ps)) {
		return alCons(nil, nil)
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xalParseParamListLoop(alTail(ps), alCons(p, names), alCons(nil, types), hasT, preqs)
		} else if (pairp(p) && (xalProperListLen(p) == 2) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
			return xalParseParamListLoop(
				alTail(ps),
				alCons(alHead(p), names),
				alCons(alHead(alTail(p)), types),
				true,
				preqs,
			)
		} else if (pairp(p) && (xalProperListLen(p) == 3) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
			return xalParseParamListLoop(
				alTail(ps),
				alCons(alHead(p), names),
				alCons(alHead(alTail(p)), types),
				true,
				alCons(nth(2, p), preqs),
			)
		} else {
			return alCons(nil, nil)
		}
	}
}

// Parses a function/struct/variant parameter list into names, type annotations, typed-flag, and preconditions.
func xalParseParamList(ps any) any {
	return xalParseParamListLoop(ps, nil, nil, nil, nil)
}

// Recognizes the `->` return-type delimiter symbol in function headers.
func xalArrowSymP(x any) any {
	return (symbolp(x) && alEqual(alStr(x), "->"))
}

// Checks whether a form is a symbol starting with `!`, identifying capability annotations.
func xalSymBangP(x any) any {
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

// Validates a normalized capability name against Alien's supported effect capabilities.
func xalCapNameValidP(low any) any {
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

// Tests whether a symbol is a valid effect variable (`!e` where `e` is not a builtin cap, `pure`, or unique base).
func xalEffVarSymP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		raw := alStr(sym)
		if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
			return nil
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			return ((xalLastSlashLoop(low, 0, -1) < 0) &&
				(!(alEqual(low, "pure"))) &&
				(!alTruthy(xalCapNameValidP(low))) &&
				(!alTruthy(xalBangBaseP(low))))
		}
	}
}

// Tests whether an effect specifier contains any concrete impure capability (`!io`, `!fs`, ..., `!dyn`).
func xalEffHasConcreteCapP(eff any) any {
	if (eff == nil) {
		return nil
	} else if symbolp(eff) {
		raw := alStr(eff)
		return alAnd(
			(alLen(raw) >= 2),
			func() any {
				return alAnd(
					(alAt(raw, 0) == 33),
					func() any {
						return xalCapNameValidP(stringDowncase(alSub(raw, 1, alLen(raw))))
					},
				)
			},
		)
	} else if pairp(eff) {
		return alOr(
			xalEffHasConcreteCapP(alHead(eff)),
			func() any {
				return xalEffHasConcreteCapP(alTail(eff))
			},
		)
	} else {
		return nil
	}
}

// Detects whether a type expression mentions `future` or `(future T)` anywhere (impure concurrency).
func xalTypeHasFutureP(ty any) any {
	if (ty == nil) {
		return nil
	} else if symbolp(ty) {
		return alEqual(xalUnbangTypeStr(ty), "future")
	} else if pairp(ty) {
		return alOr(xalTypeHasFutureP(alHead(ty)), func() any { return xalTypeHasFutureP(alTail(ty)) })
	} else {
		return nil
	}
}

// Detects whether a type expression contains any 3-arg `(fn (...) R eff)` with a concrete impure capability.
func xalTypeHasImpureFnP(ty any) any {
	if ((ty == nil) || (!pairp(ty))) {
		return nil
	} else if (alTruthy(xalProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		alTruthy(func() any {
			s := xalUnbangTypeStr(alHead(ty))
			return (alEqual(s, "fn") || alEqual(s, "function"))
		}()) &&
		(xalProperListLen(alTail(ty)) == 3)) {
		return alOr(
			xalEffHasConcreteCapP(nth(3, ty)),
			func() any {
				return alOr(xalTypeHasImpureFnP(nth(1, ty)), func() any { return xalTypeHasImpureFnP(nth(2, ty)) })
			},
		)
	} else {
		return alOr(xalTypeHasImpureFnP(alHead(ty)), func() any { return xalTypeHasImpureFnP(alTail(ty)) })
	}
}

// Checks that a type expression is admissible in pure Lean extraction (no `future` or concrete impure `fn` caps).
func xalTypePureOkP(ty any) any {
	return ((!alTruthy(xalTypeHasFutureP(ty))) && (!alTruthy(xalTypeHasImpureFnP(ty))))
}

// Verifies pure-type admissibility across a list of optional type expressions (nil entries are untyped).
func xalOptTypesPureOkP(tys any) any {
	if (tys == nil) {
		return true
	} else if ((alHead(tys) == nil) || alTruthy(xalTypePureOkP(alHead(tys)))) {
		return xalOptTypesPureOkP(alTail(tys))
	} else {
		return nil
	}
}

// Verifies pure-type admissibility across all variant field types of a `data` declaration.
func xalVariantsTypesPureOkP(vs any) any {
	if (vs == nil) {
		return true
	} else if alTruthy(xalOptTypesPureOkP(alAt(alHead(vs), 2))) {
		return xalVariantsTypesPureOkP(alTail(vs))
	} else {
		return nil
	}
}

// Validates each capability or effect variable inside a parenthesized `(fn (...) R (!c1 !e))` effect list.
func xalFnEffListValidP(xs any, epset any, allowAnyEff any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else {
		el := alHead(xs)
		if (!symbolp(el)) {
			return nil
		} else {
			raw := alStr(el)
			if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
				return nil
			} else {
				low := stringDowncase(alSub(raw, 1, alLen(raw)))
				if (alTruthy(xalCapNameValidP(low)) ||
					(alTruthy(xalEffVarSymP(el)) &&
						(alTruthy(allowAnyEff) || ((!(epset == nil)) && alHas(epset, stringDowncase(raw)))))) {
					return xalFnEffListValidP(alTail(xs), epset, allowAnyEff)
				} else {
					return nil
				}
			}
		}
	}
}

// Validates the 3rd effect argument of `(fn (A ...) R eff)`: `()`, `!pure`, `!cap`, declared `!e`, or `(!c1 !e)`.
func xalFnEffSpecValidWithP(eff any, epset any, allowAnyEff any) any {
	if (eff == nil) {
		return true
	} else if symbolp(eff) {
		raw := alStr(eff)
		if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
			return nil
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			return alOr(
				alEqual(low, "pure"),
				func() any {
					return alOr(
						xalCapNameValidP(low),
						func() any {
							return alAnd(
								xalEffVarSymP(eff),
								func() any {
									return alOr(
										allowAnyEff,
										func() any {
											return ((!(epset == nil)) && alHas(epset, stringDowncase(raw)))
										},
									)
								},
							)
						},
					)
				},
			)
		}
	} else if (pairp(eff) && alTruthy(xalProperListP(eff))) {
		return xalFnEffListValidP(eff, epset, allowAnyEff)
	} else {
		return nil
	}
}

// Validates a `(fn (...) R eff)` effect argument against the function's declared effect-variable set.
func xalFnEffSpecValidP(eff any, epset any) any {
	return xalFnEffSpecValidWithP(eff, epset, nil)
}

// Checks syntactic validity of a `(fn (...) R eff)` effect argument before per-definition effect-scope binding.
func xalFnEffSpecShapeP(eff any) any {
	return xalFnEffSpecValidWithP(eff, nil, true)
}

// Tests whether a header token is a single `!cap` symbol or a `(!cap1 !cap2 ...)` capability list.
func xalCapFormP(c0 any) any {
	return alOr(
		xalSymBangP(c0),
		func() any {
			return alAnd(pairp(c0), func() any { return xalSymBangP(alHead(c0)) })
		},
	)
}

// Parses one `!cap` or declared `!e` annotation on a `def` header, rejecting `!pure` and undeclared effect vars.
func xalParseOneCapWith(sym any, epset any) any {
	if (!symbolp(sym)) {
		return alCons(nil, alCat("Unknown capability annotation: ", alStr(sym)))
	} else {
		raw := alStr(sym)
		if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
			return alCons(nil, alCat("Unknown capability annotation: ", raw))
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			fullLow := stringDowncase(raw)
			if alEqual(low, "pure") {
				return alCons(nil, "Capability error: functions are pure by default; !pure is removed")
			} else if alTruthy(xalCapNameValidP(low)) {
				return alCons(true, alCons(alSym("concrete"), low))
			} else if (alTruthy(xalEffVarSymP(sym)) && (!(epset == nil)) && alHas(epset, fullLow)) {
				return alCons(true, alCons(alSym("evar"), fullLow))
			} else if alTruthy(xalEffVarSymP(sym)) {
				return alCons(nil, alCat("Capability error: undeclared effect variable ", raw))
			} else {
				return alCons(nil, alCat("Unknown capability annotation: ", raw))
			}
		}
	}
}

// Parses and validates one `!cap` annotation without declared effect variables.
func xalParseOneCap(sym any) any {
	return xalParseOneCapWith(sym, nil)
}

// Validates every capability or effect variable in a parenthesized cap list, marking `'effect` if any concrete cap appears.
func xalParseCapListLoopWith(xs any, epset any, hasother any, hasConcrete any, acc any) any {
	if (xs == nil) {
		if (hasother == nil) {
			return alCons(nil, "Unknown capability annotation: empty capability list")
		} else {
			return alCons(true, []any{
				func() any { if alTruthy(hasConcrete) { return alSym("effect") }; return alSym("pure") }(),
				nil,
				bytesConcat(reverse(alCons(")", acc))),
			})
		}
	} else if (!pairp(xs)) {
		return alCons(nil, "Unknown capability annotation: invalid capability list")
	} else {
		return xalLetOk(
			(pr(xalParseOneCapWith(alHead(xs), epset)))(),
			func() any {
				sep := func() any { if (alTail(acc) == nil) { return "" }; return " " }()
				nacc := alCons(alStr(alHead(xs)), alCons(sep, acc))
				nc := alOr(hasConcrete, func() any { return alEq(alHead(pr), alSym("concrete")) })
				return xalParseCapListLoopWith(alTail(xs), epset, true, nc, nacc)
			}(),
		)
	}
}

// Parses a `def` capability spec with declared effect variables, returning `(vec cap-mode cap-err cap-spec)`.
func xalParseFnCapSpecWith(c0 any, epset any) any {
	if symbolp(c0) {
		pr := xalParseOneCapWith(c0, epset)
		if (alHead(pr) == nil) {
			return []any{alSym("effect"), alTail(pr), alStr(c0)}
		} else {
			return []any{
				func() any { if alEq(alHead(alTail(pr)), alSym("concrete")) { return alSym("effect") }; return alSym("pure") }(),
				nil,
				alStr(c0),
			}
		}
	} else if (pairp(c0) && alTruthy(xalProperListP(c0))) {
		res := xalParseCapListLoopWith(c0, epset, nil, nil, []any{"("})
		if (alHead(res) == nil) {
			return []any{alSym("effect"), alTail(res), ""}
		} else {
			return alTail(res)
		}
	} else {
		return []any{alSym("effect"), "Unknown capability annotation: invalid capability spec", ""}
	}
}

// Returns `(vec cap-mode cap-err cap-spec)` for a `def` capability spec with no effect variables in scope.
func xalParseFnCapSpec(c0 any) any {
	return xalParseFnCapSpecWith(c0, nil)
}

// Validates that every element of a type-argument list is a well-formed Alien type expression under `epset`.
func xalTypeExprListEffP(xs any, tmap any, epset any, allowBang any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xalTypeExprPWithEff(alHead(xs), tmap, epset, allowBang, true))) {
		return xalTypeExprListEffP(alTail(xs), tmap, epset, allowBang)
	} else {
		return nil
	}
}

// Validates that every element of a type-argument list is a well-formed Alien type expression.
func xalTypeExprListP(xs any, tmap any, allowBang any) any {
	return xalTypeExprListEffP(xs, tmap, nil, allowBang)
}

// Recognizes valid built-in, nullable, tuple, future, effect-annotated fn, and user Alien type expressions.
func xalTypeExprPWithEff(expr any, tmap any, epset any, allowBang any, inArg any) any {
	if (expr == nil) {
		return (inArg == nil)
	} else if symbolp(expr) {
		if (alEq(expr, true) || alEq(expr, alSym("_"))) {
			return (inArg == nil)
		} else if alTruthy(xalSymBangP(expr)) {
			return alAnd(allowBang, func() any { return xalKnownTypeSymP(expr) })
		} else {
			return alOr(
				xalKnownTypeSymP(expr),
				func() any {
					return ((!(tmap == nil)) && alHas(tmap, expr) && (alGet(tmap, expr) == 0))
				},
			)
		}
	} else if (pairp(expr) &&
		alTruthy(xalProperListP(expr)) &&
		symbolp(alHead(expr)) &&
		(!(alHead(expr) == nil)) &&
		(!(alTruthy(xalnTagP(expr, true))))) {
		hd := alHead(expr)
		args := alTail(expr)
		hasBang := xalSymBangP(hd)
		s := xalUnbangTypeStr(hd)
		n := xalProperListLen(args)
		if alTruthy(hasBang) {
			return alAnd(
				allowBang,
				func() any {
					return func() any {
						if alEqual(s, "vec") {
							return alAnd((n == 1), func() any { return xalTypeExprPWithEff(alHead(args), tmap, epset, nil, true) })
						} else if alEqual(s, "map") {
							return alAnd((n == 2), func() any { return xalTypeExprListEffP(args, tmap, epset, nil) })
						} else {
							return nil
						}
					}()
				},
			)
		} else if (alEqual(s, "list") ||
			alEqual(s, "vec") ||
			alEqual(s, "pvec") ||
			alEqual(s, "?") ||
			alEqual(s, "future")) {
			return alAnd((n == 1), func() any { return xalTypeExprPWithEff(alHead(args), tmap, epset, nil, true) })
		} else if (alEqual(s, "map") || alEqual(s, "pair")) {
			return alAnd((n == 2), func() any { return xalTypeExprListEffP(args, tmap, epset, nil) })
		} else if (alEqual(s, "values") || alEqual(s, "tuple")) {
			return alAnd((n >= 1), func() any { return xalTypeExprListEffP(args, tmap, epset, nil) })
		} else if alEqual(s, "struct") {
			return ((n == 1) &&
				symbolp(alHead(args)) &&
				(!(alHead(args) == nil)) &&
				(!(alEq(alHead(args), true))) &&
				(!alTruthy(xalKnownTypeSymP(alHead(args)))) &&
				(!(tmap == nil)) &&
				alHas(tmap, alHead(args)) &&
				(alGet(tmap, alHead(args)) == 0))
		} else if (alEqual(s, "fn") || alEqual(s, "function")) {
			return alAnd(
				((n == 2) || (n == 3)),
				func() any {
					return alAnd(
						xalProperListP(alHead(args)),
						func() any {
							return alAnd(
								xalTypeExprListEffP(alHead(args), tmap, epset, nil),
								func() any {
									return alAnd(
										xalTypeExprPWithEff(alHead(alTail(args)), tmap, epset, nil, true),
										func() any {
											return alOr((n == 2), func() any { return xalFnEffSpecValidP(nth(2, args), epset) })
										},
									)
								},
							)
						},
					)
				},
			)
		} else {
			nt := func() any { if (tmap == nil) { return 0 }; return alMapGetOr(tmap, hd, 0) }()
			return alAnd(
				(nt > 0),
				func() any {
					return alAnd((n == nt), func() any { return xalTypeExprListEffP(args, tmap, epset, nil) })
				},
			)
		}
	} else {
		return nil
	}
}

// Recognizes valid Alien type expressions without declared effect variables in scope.
func xalTypeExprPWith(expr any, tmap any, allowBang any, inArg any) any {
	return xalTypeExprPWithEff(expr, tmap, nil, allowBang, inArg)
}

// Recognizes valid top-level Alien type expressions (allowing top-level `!` uniqueness annotations).
func xalTypeExprP(expr any, tmap any) any {
	return xalTypeExprPWith(expr, tmap, true, nil)
}

// Alias delegating type-expression recognition during signature parsing.
func xalTypeExprHeadP(expr any, tmap any) any {
	return xalTypeExprP(expr, tmap)
}

// Tail-recursive worklist mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` occur
// anywhere in a return-refinement candidate, call heads included (V-03: the compiler splits on any mention)?
func xalRetMentionsResultLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if symbolp(expr) {
			if alEqual(stringDowncase(alStr(expr)), "result") {
				return true
			} else {
				return xalRetMentionsResultLoop(rem)
			}
		} else if pairp(expr) {
			hd := alHead(expr)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
				return xalRetMentionsResultLoop(rem)
			} else {
				return xalRetMentionsResultLoop(alCons(hd, alCons(alTail(expr), rem)))
			}
		} else {
			return xalRetMentionsResultLoop(rem)
		}
	}
}

// Detects whether a candidate return refinement mentions `result` (skipping quoted datums).
func xalRetMentionsResultP(expr any) any {
	return xalRetMentionsResultLoop([]any{expr})
}

// Checks whether a 2-element return spec's second item starts with a known refinement predicate head.
func xalRetPredHeadP(p0 any) any {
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
							alEqual(s, "f64<=") ||
							alEqual(s, "f64>=") ||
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
							alEqual(s, "symbolp"))
					}()
				},
			)
		},
	)
}

// Checks whether a list of type-parameter symbols contains a given lowercased name (e.g. `"result"`).
func xalTparamsHasNameP(tps any, name any) any {
	if (tps == nil) {
		return nil
	} else if alEqual(stringDowncase(alStr(alHead(tps))), name) {
		return true
	} else {
		return xalTparamsHasNameP(alTail(tps), name)
	}
}

// Splits a return type `(ty pred)` into base type and postcondition exactly like the compiler's return splitter
// (xa-split-ret-refinement-tp), so a refinement the compiler checks at runtime is never read as a type (V-03).
func xalSplitRetRefinementIn(rawret any, tmap any, resIsTp any) any {
	if (pairp(rawret) && (xalProperListLen(rawret) == 2)) {
		t0 := alHead(rawret)
		p0 := nth(1, rawret)
		mres := alAnd((!alTruthy(resIsTp)), func() any { return xalRetMentionsResultP(p0) })
		if (!pairp(p0)) {
			return alCons(rawret, nil)
		} else if (!symbolp(t0)) {
			return alCons(t0, p0)
		} else {
			ts := stringDowncase(alStr(t0))
			nt := func() any { if ((tmap == nil) || (!(alHas(tmap, t0)))) { return 0 }; return alGet(tmap, t0) }()
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "function") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return alCons(rawret, nil)
			} else if (nt > 0) {
				if ((nt == 1) && (!alTruthy(mres)) && alTruthy(xalTypeExprPWith(p0, tmap, nil, true))) {
					return alCons(rawret, nil)
				} else if alTruthy(mres) {
					return alCons(t0, p0)
				} else {
					return alCons(rawret, nil)
				}
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "future")) {
				if (alTruthy(mres) || alTruthy(xalRetPredHeadP(p0))) {
					return alCons(t0, p0)
				} else {
					return alCons(rawret, nil)
				}
			} else {
				return alCons(t0, p0)
			}
		}
	} else {
		return alCons(rawret, nil)
	}
}

// Splits a return type `(ty pred)` when `result` is not shadowed by a generic type parameter.
func xalSplitRetRefinementWith(rawret any, tmap any) any {
	return xalSplitRetRefinementIn(rawret, tmap, nil)
}

// Strips leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` clauses from a function body.
func xalSplitContractsLoop(forms any, reqsRev any, ensRev any, decsRev any) any {
	if (pairp(forms) && pairp(alTail(forms)) && pairp(alHead(forms)) && symbolp(alHead(alHead(forms)))) {
		hd := stringDowncase(alStr(alHead(alHead(forms))))
		if alEqual(hd, "requires") {
			return xalSplitContractsLoop(
				alTail(forms),
				xalRevAppend(alTail(alHead(forms)), reqsRev),
				ensRev,
				decsRev,
			)
		} else if alEqual(hd, "ensures") {
			return xalSplitContractsLoop(
				alTail(forms),
				reqsRev,
				xalRevAppend(alTail(alHead(forms)), ensRev),
				decsRev,
			)
		} else if alEqual(hd, "decreases") {
			return xalSplitContractsLoop(
				alTail(forms),
				reqsRev,
				ensRev,
				xalRevAppend(alTail(alHead(forms)), decsRev),
			)
		} else {
			return []any{reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms}
		}
	} else {
		return []any{reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms}
	}
}

// Recognizes reserved type/declaration names forbidden as generic type parameters or type alias names.
func xalReservedTypeNameP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		s := xalUnbangTypeStr(sym)
		return alOr(
			xalKnownTypeSymP(sym),
			func() any {
				return (alEqual(s, "?") ||
					alEqual(s, "tuple") ||
					alEqual(s, "future") ||
					alEqual(s, "values") ||
					alEqual(s, "struct") ||
					alEqual(s, "data") ||
					alEqual(s, "type") ||
					alEqual(s, "module") ||
					alEqual(s, "import"))
			},
		)
	}
}

// Validates a generic type parameter symbol, rejecting constants, wildcards, capabilities, slashes, and builtin types.
func xalTparamSymValidP(tp any) any {
	return alAnd(
		symbolp(tp),
		func() any {
			return alAnd(
				(!(tp == nil)),
				func() any {
					return alAnd(
						(!(alEq(tp, true))),
						func() any {
							return alAnd(
								(!(alEq(tp, alSym("_")))),
								func() any {
									return func() any {
										s := stringDowncase(alStr(tp))
										return ((alLen(s) > 0) &&
											(!(alAt(s, 0) == 33)) &&
											(xalLastSlashLoop(s, 0, -1) < 0) &&
											(!alTruthy(xalReservedTypeNameP(tp))))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Validates a list of generic type parameters, returning `(t . tps)` or `(nil . "Type error: ...")`.
func xalParseTparamsChecked(tps any, nstr any, seen any, acc any) any {
	if (tps == nil) {
		return alCons(true, reverse(acc))
	} else if (!pairp(tps)) {
		return alCons(nil, alCat("Type error: malformed type parameter list in ", nstr))
	} else {
		tp := alHead(tps)
		if (!alTruthy(xalTparamSymValidP(tp))) {
			return alCons(nil, alCat("Type error: invalid type parameter ", alStr(tp), " in ", nstr))
		} else {
			low := stringDowncase(alStr(tp))
			if alHas(seen, low) {
				return alCons(nil, alCat("Type error: duplicate type parameter ", low, " in ", nstr))
			} else {
				return xalParseTparamsChecked(alTail(tps), nstr, alPut(seen, low, true), alCons(tp, acc))
			}
		}
	}
}

// Validates a generic function header parameter list, partitioning value type params from `!e` effect params.
func xalParseDefunTparamsChecked(tps any, nstr any, seenTp any, seenEp any, tacc any, eacc any) any {
	if (tps == nil) {
		return alCons(true, alCons(reverse(tacc), reverse(eacc)))
	} else if (!pairp(tps)) {
		return alCons(nil, alCat("Type error: malformed type parameter list in ", nstr))
	} else {
		tp := alHead(tps)
		if alTruthy(xalTparamSymValidP(tp)) {
			low := stringDowncase(alStr(tp))
			if alHas(seenTp, low) {
				return alCons(nil, alCat("Type error: duplicate type parameter ", low, " in ", nstr))
			} else {
				return xalParseDefunTparamsChecked(
					alTail(tps),
					nstr,
					alPut(seenTp, low, true),
					seenEp,
					alCons(tp, tacc),
					eacc,
				)
			}
		} else if alTruthy(xalEffVarSymP(tp)) {
			low := stringDowncase(alStr(tp))
			if alHas(seenEp, low) {
				return alCons(nil, alCat("Type error: duplicate effect parameter ", low, " in ", nstr))
			} else {
				return xalParseDefunTparamsChecked(
					alTail(tps),
					nstr,
					seenTp,
					alPut(seenEp, low, true),
					tacc,
					alCons(tp, eacc),
				)
			}
		} else {
			return alCons(nil, alCat("Type error: invalid type parameter ", alStr(tp), " in ", nstr))
		}
	}
}

// Parses a plain `name` or generic `(name a !e ...)` function header into `(t . (vec name tparams eparams))` or `(nil . "Type error: ...")`.
func xalParseDefunHeaderChecked(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil)) && (!(alEq(hdr, true)))) {
		return alCons(true, []any{hdr, nil, nil})
	} else if pairp(hdr) {
		if (!alTruthy(xalProperListP(hdr))) {
			return alCons(nil, alCat("Type error: malformed function header ", formatSexp(hdr)))
		} else {
			fn := alHead(hdr)
			if ((!symbolp(fn)) || (fn == nil) || alEq(fn, true)) {
				return alCons(nil, alCat("Type error: invalid function name in header ", formatSexp(hdr)))
			} else if (alTail(hdr) == nil) {
				return alCons(nil, alCat("Type error: generic function ", alStr(fn), " expects at least 1 type parameter"))
			} else {
				return xalLetOk(
					(te(xalParseDefunTparamsChecked(alTail(hdr), alStr(fn), map[any]any{}, map[any]any{}, nil, nil)))(),
					alCons(true, []any{fn, alHead(te), alTail(te)}),
				)
			}
		}
	} else {
		return alCons(nil, alCat("Type error: invalid function name ", formatSexp(hdr)))
	}
}

// Parses a plain `Alias` or generic `(Alias tp1 tp2 ...)` type alias header, rejecting reserved/builtin names and bad tparams.
func xalParseTypeAliasHeaderChecked(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil)) && (!(alEq(hdr, true))) && (!(alEq(hdr, alSym("_"))))) {
		s := stringDowncase(alStr(hdr))
		if ((alLen(s) == 0) || (alAt(s, 0) == 33) || alTruthy(xalReservedTypeNameP(hdr))) {
			return alCons(nil, alCat("Type error: invalid type alias name ", alStr(hdr)))
		} else {
			return alCons(true, alCons(hdr, nil))
		}
	} else if pairp(hdr) {
		if (!alTruthy(xalProperListP(hdr))) {
			return alCons(nil, alCat("Type error: malformed type alias header ", formatSexp(hdr)))
		} else {
			nm := alHead(hdr)
			if ((!symbolp(nm)) ||
				(nm == nil) ||
				alEq(nm, true) ||
				alEq(nm, alSym("_")) ||
				alTruthy(func() any {
					s := stringDowncase(alStr(nm))
					return alOr(
						(alLen(s) == 0),
						func() any {
							return alOr((alAt(s, 0) == 33), func() any { return xalReservedTypeNameP(nm) })
						},
					)
				}())) {
				return alCons(nil, alCat("Type error: invalid type alias name ", formatSexp(nm)))
			} else if (alTail(hdr) == nil) {
				return alCons(nil, alCat("Type error: generic type alias ", alStr(nm), " expects at least 1 type parameter"))
			} else {
				return xalLetOk(
					(tps(xalParseTparamsChecked(alTail(hdr), alStr(nm), map[any]any{}, nil)))(),
					alCons(true, alCons(nm, tps)),
				)
			}
		}
	} else {
		return alCons(nil, alCat("Type error: invalid type alias header ", formatSexp(hdr)))
	}
}

// Returns nil or (vec nm params body ptypes ret-ty has-t reqs ens decs cap-mode cap-err cap-spec tparams eparams)
func xalParseDefunFormWith(f any, tmap any) any {
	if (pairp(f) &&
		(alTruthy(xalnTagP(f, alSym("defun"))) ||
			alTruthy(xalnTagP(f, alSym("defun-local"))) ||
			alTruthy(xalnTagP(f, alSym("def"))) ||
			alTruthy(xalnTagP(f, alSym("def-")))) &&
		(xalProperListLen(f) >= 4)) {
		return xalLetOkNil(
			hdr(xalParseDefunHeaderChecked(alHead(alTail(f))))(info(xalParseParamList(nth(2, f)))),
			func() any {
				fnm := alAt(hdr, 0)
				tparams := alAt(hdr, 1)
				eparams := alAt(hdr, 2)
				epset := func() any { if (eparams == nil) { return nil }; return xalModStrListToMap(eparams, map[any]any{}) }()
				tmap2 := func() any {
					if (tparams == nil) {
						return tmap
					} else {
						return xalTmapWithTparams(
							func() any { if (tmap == nil) { return map[any]any{} }; return tmap }(),
							tparams,
						)
					}
				}()
				params := alAt(info, 0)
				ptypes := alAt(info, 1)
				hasPt := alAt(info, 2)
				preqs := alAt(info, 3)
				after := alTail(alTail(alTail(f)))
				if (pairp(after) && alTruthy(xalArrowSymP(alHead(after)))) {
					if (xalProperListLen(after) >= 3) {
						rr := xalSplitRetRefinementIn(alHead(alTail(after)), tmap2, xalTparamsHasNameP(tparams, "result"))
						retTy := alHead(rr)
						retPred := alTail(rr)
						rest1 := alTail(alTail(after))
						hascap := alAnd(pairp(rest1), func() any { return xalCapFormP(alHead(rest1)) })
						if (alTruthy(hascap) && (alTail(rest1) == nil)) {
							return nil
						} else {
							cvec := func() any { if alTruthy(hascap) { return xalParseFnCapSpecWith(alHead(rest1), epset) }; return []any{alSym("pure"), nil, ""} }()
							bforms := func() any { if alTruthy(hascap) { return alTail(rest1) }; return rest1 }()
							cinfo := xalSplitContractsLoop(bforms, nil, nil, nil)
							reqs := xalAppendFast(preqs, alAt(cinfo, 0))
							ens := func() any { if (retPred == nil) { return alAt(cinfo, 1) }; return alCons(retPred, alAt(cinfo, 1)) }()
							return []any{
								fnm,
								params,
								alAt(cinfo, 3),
								ptypes,
								retTy,
								true,
								reqs,
								ens,
								alAt(cinfo, 2),
								alAt(cvec, 0),
								alAt(cvec, 1),
								alAt(cvec, 2),
								tparams,
								eparams,
							}
						}
					} else {
						return nil
					}
				} else {
					hascap := alAnd(pairp(after), func() any { return xalCapFormP(alHead(after)) })
					if (alTruthy(hascap) && (alTail(after) == nil)) {
						return nil
					} else {
						cvec := func() any { if alTruthy(hascap) { return xalParseFnCapSpecWith(alHead(after), epset) }; return []any{alSym("pure"), nil, ""} }()
						bforms := func() any { if alTruthy(hascap) { return alTail(after) }; return after }()
						cinfo := xalSplitContractsLoop(bforms, nil, nil, nil)
						reqs := xalAppendFast(preqs, alAt(cinfo, 0))
						return []any{
							fnm,
							params,
							alAt(cinfo, 3),
							ptypes,
							nil,
							hasPt,
							reqs,
							alAt(cinfo, 1),
							alAt(cinfo, 2),
							alAt(cvec, 0),
							alAt(cvec, 1),
							alAt(cvec, 2),
							tparams,
							eparams,
						}
					}
				}
			}(),
		)
	} else {
		return nil
	}
}

// Parses a def/defun form without a user-defined type map (builtin types only).
func xalParseDefunForm(f any) any {
	return xalParseDefunFormWith(f, nil)
}

// Ensures all generic type parameters on a struct/data declaration are valid and pairwise distinct.
func xalCheckTparamsLoop(tps any, seen any) any {
	if (tps == nil) {
		return true
	} else {
		tp := alHead(tps)
		if alTruthy(xalTparamSymValidP(tp)) {
			low := stringDowncase(alStr(tp))
			if (!(alHas(seen, low))) {
				return xalCheckTparamsLoop(alTail(tps), alPut(seen, low, true))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Validates a struct or data declaration name, rejecting nil, t, `_`, empty symbols, `!`-prefixed names, and reserved type names.
func xalTypeDeclNameValidP(nm any) any {
	return alAnd(
		symbolp(nm),
		func() any {
			return alAnd(
				(!(nm == nil)),
				func() any {
					return alAnd(
						(!(alEq(nm, true))),
						func() any {
							return alAnd(
								(!(alEq(nm, alSym("_")))),
								func() any {
									return func() any {
										s := stringDowncase(alStr(nm))
										return ((alLen(s) > 0) && (!(alAt(s, 0) == 33)) && (!alTruthy(xalReservedTypeNameP(nm))))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Parses a struct or data header (`Name` or `(Name T1 T2 ...)`) into (type-name . type-params).
func xalParseTypeHeader(hdr any) any {
	if alTruthy(xalTypeDeclNameValidP(hdr)) {
		return alCons(hdr, nil)
	} else if (pairp(hdr) &&
		alTruthy(xalProperListP(hdr)) &&
		(xalProperListLen(hdr) >= 2) &&
		alTruthy(xalTypeDeclNameValidP(alHead(hdr))) &&
		alTruthy(xalCheckTparamsLoop(alTail(hdr), map[any]any{}))) {
		return alCons(alHead(hdr), alTail(hdr))
	} else {
		return nil
	}
}

// Pre-scans top-level struct/data forms to map each user type name to its generic arity.
func xalCollectTypeNamesLoop(forms []any, tmap XalSymIntUMap) XalSymIntUMap {
	if (forms == nil) {
		return tmap
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			(alTruthy(xalnTagP(f, alSym("defstruct"))) ||
				alTruthy(xalnTagP(f, alSym("struct"))) ||
				alTruthy(xalnTagP(f, alSym("data")))) &&
			(xalProperListLen(f) >= 2)) {
			hdr := xalParseTypeHeader(alHead(alTail(f)))
			if (!(hdr == nil)) {
				return xalCollectTypeNamesLoop(alTail(forms), alPut(tmap, alHead(hdr), xalProperListLen(alTail(hdr))))
			} else {
				return xalCollectTypeNamesLoop(alTail(forms), tmap)
			}
		} else {
			return xalCollectTypeNamesLoop(alTail(forms), tmap)
		}
	}
}

// Normalizes both parenthesized `((x i64) (y i64))` and flat `(x i64) (y i64)` defstruct field lists.
func xalDefstructRawFieldsWith(r2 any, tmap any, tparams any) any {
	if (r2 == nil) {
		return nil
	} else if ((alTail(r2) == nil) && ((alHead(r2) == nil) || pairp(alHead(r2)))) {
		f0 := alHead(r2)
		if (f0 == nil) {
			return nil
		} else if (symbolp(alHead(f0)) &&
			pairp(alTail(f0)) &&
			(alTail(alTail(f0)) == nil) &&
			(alTruthy(xalKnownTypeSymP(alHead(alTail(f0)))) ||
				alTruthy(xalReservedTypeNameP(alHead(alTail(f0)))) ||
				pairp(alHead(alTail(f0))) ||
				(symbolp(alHead(alTail(f0))) && (xalLastSlashLoop(alStr(alHead(alTail(f0))), 0, -1) >= 0)) ||
				((!(tparams == nil)) && (!(member(alHead(alTail(f0)), tparams) == nil))) ||
				((!(tmap == nil)) && alHas(tmap, alHead(alTail(f0)))))) {
			return []any{f0}
		} else {
			return f0
		}
	} else {
		return r2
	}
}

// Returns nil or (vec sname fields ftypes has-t tparams)
func xalParseDefstructFormWith(f any, tmap any) any {
	if (pairp(f) &&
		(alTruthy(xalnTagP(f, alSym("defstruct"))) || alTruthy(xalnTagP(f, alSym("struct")))) &&
		(xalProperListLen(f) >= 2)) {
		hdr := xalParseTypeHeader(alHead(alTail(f)))
		if (hdr == nil) {
			return nil
		} else {
			sn := alHead(hdr)
			tparams := alTail(hdr)
			r2 := alTail(alTail(f))
			raw := xalDefstructRawFieldsWith(r2, tmap, tparams)
			pres := xalParseParamList(raw)
			if ((alHead(pres) == nil) || (!(alAt(alTail(pres), 3) == nil))) {
				return nil
			} else {
				info := alTail(pres)
				hasT := alOr(alAt(info, 2), func() any { return (!(tparams == nil)) })
				return []any{sn, alAt(info, 0), alAt(info, 1), hasT, tparams}
			}
		}
	} else {
		return nil
	}
}

// Parses a defstruct/struct declaration without an external user-type map.
func xalParseDefstructForm(f any) any {
	return xalParseDefstructFormWith(f, nil)
}

// Returns nil or (vec vname fields ftypes)
func xalParseDataVariant(v any) any {
	if (symbolp(v) && (!(alEq(v, true)))) {
		return []any{v, nil, nil}
	} else if (pairp(v) && alTruthy(xalProperListP(v)) && symbolp(alHead(v))) {
		pres := xalParseParamList(alTail(v))
		if ((alHead(pres) == nil) || (!(alAt(alTail(pres), 3) == nil))) {
			return nil
		} else {
			info := alTail(pres)
			return []any{alHead(v), alAt(info, 0), alAt(info, 1)}
		}
	} else {
		return nil
	}
}

// Parses all variant clauses of a `data` ADT declaration into variant descriptor vectors.
func xalParseDataVariantsLoop(vs any, acc any) any {
	if (vs == nil) {
		return alCons(true, reverse(acc))
	} else {
		vr := xalParseDataVariant(alHead(vs))
		if (vr == nil) {
			return alCons(nil, nil)
		} else {
			return xalParseDataVariantsLoop(alTail(vs), alCons(vr, acc))
		}
	}
}

// Returns nil or (vec tname variants tparams) where each variant is (vec vname fields ftypes)
func xalParseDataForm(f any) any {
	if (pairp(f) && alTruthy(xalnTagP(f, alSym("data"))) && (xalProperListLen(f) >= 2)) {
		hdr := xalParseTypeHeader(alHead(alTail(f)))
		if (hdr == nil) {
			return nil
		} else {
			return xalLetOkNil(
				(vres(xalParseDataVariantsLoop(alTail(alTail(f)), nil)))(),
				[]any{alHead(hdr), vres, alTail(hdr)},
			)
		}
	} else {
		return nil
	}
}

// Finds the index of the final `/` byte in a module-qualified identifier string.
func xalLastSlashLoop(s string, i int64, last int64) int64 {
	if (i >= alLen(s)) {
		return last
	} else {
		return xalLastSlashLoop(
			s,
			alWrap((i + 1)),
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Splits 'mod/name -> (cons "mod/" "name"), 'name -> (cons "" "name")
func xalModSplitPrefix(sym any) XalStrPair {
	s := alStr(sym)
	sl := xalLastSlashLoop(s, 0, -1)
	if (sl < 0) {
		return alCons("", s)
	} else {
		return alCons(alSub(s, 0, alWrap((sl + 1))), alSub(s, alWrap((sl + 1)), alLen(s)))
	}
}

// Interns a freshly sliced copy of a string as a permanent symbol safe across arena lifetimes.
func xalSymPerm(s string) AlSym {
	return alSym(alSub(s, 0, alLen(s)))
}

// Synthesizes the module-preserving constructor symbol `mod/make-Name` for a struct.
func xalStructOpSymMake(sn any) any {
	sp := xalModSplitPrefix(sn)
	return xalSymPerm(alCat(alHead(sp), "make-", alTail(sp)))
}

// Synthesizes the module-preserving predicate symbol `mod/Name-p` for a struct.
func xalStructOpSymPred(sn any) any {
	sp := xalModSplitPrefix(sn)
	return xalSymPerm(alCat(alHead(sp), alTail(sp), "-p"))
}

// Synthesizes the module-preserving field accessor symbol `mod/Name-field` for a struct.
func xalStructOpSymGet(sn any, fn any) any {
	sp := xalModSplitPrefix(sn)
	return xalSymPerm(alCat(alHead(sp), alTail(sp), "-", alStr(fn)))
}

// Synthesizes the module-preserving functional updater symbol `mod/Name-with-field` for a struct.
func xalStructOpSymSet(sn any, fn any) any {
	sp := xalModSplitPrefix(sn)
	return xalSymPerm(alCat(alHead(sp), alTail(sp), "-with-", alStr(fn)))
}

// Registers all generated field getter and `-with-` setter symbols of a struct as allowed pure ops.
func xalAllowStructFields(sn any, fields any, allowed any) any {
	if (fields == nil) {
		return allowed
	} else {
		fn := alHead(fields)
		m1 := alPut(allowed, xalStructOpSymGet(sn, fn), true)
		m2 := alPut(m1, xalStructOpSymSet(sn, fn), true)
		return xalAllowStructFields(sn, alTail(fields), m2)
	}
}

// Registers all constructor symbols of a `data` declaration as allowed pure ops.
func xalAllowDataVariants(vs any, allowed any) any {
	if (vs == nil) {
		return allowed
	} else {
		return xalAllowDataVariants(alTail(vs), alPut(allowed, alAt(alHead(vs), 0), true))
	}
}

// Partitions top-level declarations into pure callable symbols (functions/structs/variants) and effectful fns.
func xalCollectAllowedOpsLoop(forms any, tmap any, allowed any, effects any, parsed any) any {
	if (forms == nil) {
		return []any{allowed, effects, reverse(parsed)}
	} else {
		f := alHead(forms)
		drec := xalParseDefunFormWith(f, tmap)
		srec := func() any { if (drec == nil) { return xalParseDefstructFormWith(f, tmap) }; return nil }()
		darec := func() any { if ((drec == nil) && (srec == nil)) { return xalParseDataForm(f) }; return nil }()
		if (!(drec == nil)) {
			pitem := []any{alSym("defun"), f, drec}
			if alEq(alAt(drec, 9), alSym("effect")) {
				return xalCollectAllowedOpsLoop(
					alTail(forms),
					tmap,
					allowed,
					alPut(effects, alAt(drec, 0), alAt(drec, 11)),
					alCons(pitem, parsed),
				)
			} else {
				return xalCollectAllowedOpsLoop(
					alTail(forms),
					tmap,
					alPut(allowed, alAt(drec, 0), true),
					effects,
					alCons(pitem, parsed),
				)
			}
		} else if (!(srec == nil)) {
			sn := alAt(srec, 0)
			m1 := alPut(allowed, xalStructOpSymMake(sn), true)
			m2 := alPut(m1, xalStructOpSymPred(sn), true)
			m3 := xalAllowStructFields(sn, alAt(srec, 1), m2)
			return xalCollectAllowedOpsLoop(
				alTail(forms),
				tmap,
				m3,
				effects,
				alCons([]any{alSym("struct"), f, srec}, parsed),
			)
		} else if (!(darec == nil)) {
			return xalCollectAllowedOpsLoop(
				alTail(forms),
				tmap,
				xalAllowDataVariants(alAt(darec, 1), allowed),
				effects,
				alCons([]any{alSym("data"), f, darec}, parsed),
			)
		} else {
			return xalCollectAllowedOpsLoop(
				alTail(forms),
				tmap,
				allowed,
				effects,
				alCons([]any{alSym("other"), f, nil}, parsed),
			)
		}
	}
}

// Populate the ADT variant-constructor map from already-parsed `'data` entries so purity checks recognize constructors without re-parsing.
func xalCollectVmapFromParsed(parsed []any, acc XalSymAnyUMap) XalSymAnyUMap {
	if (parsed == nil) {
		return acc
	} else {
		it := alHead(parsed)
		if alEq(alAt(it, 0), alSym("data")) {
			darec := alAt(it, 2)
			return xalCollectVmapFromParsed(
				alTail(parsed),
				xalRegVariantsLoop(alAt(darec, 0), alAt(darec, 1), alAt(darec, 2), acc),
			)
		} else {
			return xalCollectVmapFromParsed(alTail(parsed), acc)
		}
	}
}

// Extends a type-arity map with generic type parameter symbols bound at arity 0.
func xalTmapWithTparams(tmap any, tps any) any {
	if (tps == nil) {
		return tmap
	} else {
		return xalTmapWithTparams(alPut(tmap, alHead(tps), 0), alTail(tps))
	}
}

// Validates a list of optional type expressions under declared effect vars with explicit `!` and `in-arg` control.
func xalCheckOptTypesValidEffP(tys any, tmap any, epset any, allowBang any, inArg any) any {
	if (tys == nil) {
		return true
	} else if ((alHead(tys) == nil) ||
		alTruthy(xalTypeExprPWithEff(alHead(tys), tmap, epset, allowBang, inArg))) {
		return xalCheckOptTypesValidEffP(alTail(tys), tmap, epset, allowBang, inArg)
	} else {
		return nil
	}
}

// Validates a list of optional type expressions with explicit control over top-level `!` uniqueness annotations.
func xalCheckOptTypesValidWithP(tys any, tmap any, allowBang any) any {
	return xalCheckOptTypesValidEffP(tys, tmap, nil, allowBang, nil)
}

// Validates a list of optional type expressions (nil entries are untyped and accepted; top-level `!` allowed).
func xalCheckOptTypesValidP(tys any, tmap any) any {
	return xalCheckOptTypesValidWithP(tys, tmap, true)
}

// Validates all field type annotations across every variant of a parsed data declaration (rejecting `!` fields).
func xalCheckVariantsTypesValidP(vs any, tmap any) any {
	if (vs == nil) {
		return true
	} else if alTruthy(xalCheckOptTypesValidWithP(alAt(alHead(vs), 2), tmap, nil)) {
		return xalCheckVariantsTypesValidP(alTail(vs), tmap)
	} else {
		return nil
	}
}

// Collects all type parameters declared by generic structs and data types into tmap for defun signature validation.
func xalCollectAllTparamsTmap(parsed any, tmap any) any {
	if (parsed == nil) {
		return tmap
	} else {
		it := alHead(parsed)
		tag := alAt(it, 0)
		if alEq(tag, alSym("struct")) {
			return xalCollectAllTparamsTmap(alTail(parsed), xalTmapWithTparams(tmap, alAt(alAt(it, 2), 4)))
		} else if alEq(tag, alSym("data")) {
			return xalCollectAllTparamsTmap(alTail(parsed), xalTmapWithTparams(tmap, alAt(alAt(it, 2), 2)))
		} else {
			return xalCollectAllTparamsTmap(alTail(parsed), tmap)
		}
	}
}

// Builds an identity substitution map `{tp -> tp}` so active generic type parameters shadow global aliases.
func xalTaIdSubst(tps any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		return xalTaIdSubst(alTail(tps), alPut(acc, alHead(tps), alHead(tps)))
	}
}

// Zips alias type parameters with expanded argument types into a substitution map for alias body instantiation.
func xalTaBindSubst(tps any, args any, acc any) any {
	if ((tps == nil) || (args == nil)) {
		return acc
	} else {
		return xalTaBindSubst(alTail(tps), alTail(args), alPut(acc, alHead(tps), alHead(args)))
	}
}

// Charges the node count of a substituted type tree against the expansion budget, returning -1 on exhaustion.
func xalTaChargeSize(stk any, budget any) any {
	if (budget < 0) {
		return -1
	} else if (stk == nil) {
		return budget
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if pairp(x) {
			return xalTaChargeSize(alCons(alHead(x), alCons(alTail(x), rem)), alWrap((budget - 1)))
		} else {
			return xalTaChargeSize(rem, alWrap((budget - 1)))
		}
	}
}

// Expands type aliases across a list of type expressions while threading the remaining expansion budget.
func xalTaExpandTypeListBudget(xs any, amap any, subst any, active any, depth any, budget any, acc any) any {
	if (xs == nil) {
		return alCons(true, alCons(reverse(acc), budget))
	} else {
		return xalLetOk(
			(er(xalTaExpandTypeBudget(alHead(xs), amap, subst, active, depth, budget)))(),
			xalTaExpandTypeListBudget(
				alTail(xs),
				amap,
				subst,
				active,
				depth,
				alTail(er),
				alCons(alHead(er), acc),
			),
		)
	}
}

// Expands type aliases in one type expression with a shared step/node budget, rejecting cycles, arity errors, and DoS blowups.
func xalTaExpandTypeBudget(ty any, amap any, subst any, active any, depth any, budget any) any {
	if (budget <= 0) {
		return alCons(nil, "Type error: type alias expansion limit exceeded")
	} else if (depth <= 0) {
		return alCons(nil, "Type error: type alias expansion depth exceeded")
	} else if (ty == nil) {
		return alCons(true, alCons(nil, alWrap((budget - 1))))
	} else if symbolp(ty) {
		b1 := alWrap((budget - 1))
		if ((!(subst == nil)) && alHas(subst, ty)) {
			val := alGet(subst, ty)
			b2 := xalTaChargeSize([]any{val}, b1)
			if (b2 < 0) {
				return alCons(nil, "Type error: type alias expansion limit exceeded")
			} else {
				return alCons(true, alCons(val, b2))
			}
		} else if ((!(amap == nil)) && alHas(amap, ty)) {
			arec := alGet(amap, ty)
			atps := alAt(arec, 1)
			atarget := alAt(arec, 2)
			if (!(atps == nil)) {
				return alCons(nil, alCat("Type error: type alias ", alStr(ty), " expects ", alStr(xalProperListLen(atps)), " type arguments, got 0"))
			} else if alHas(active, ty) {
				return alCons(nil, alCat("Type error: cyclic type alias involving ", alStr(ty)))
			} else {
				return xalTaExpandTypeBudget(
					atarget,
					amap,
					map[any]any{},
					alPut(active, ty, true),
					alWrap((depth - 1)),
					b1,
				)
			}
		} else {
			return alCons(true, alCons(ty, b1))
		}
	} else if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		(!(alTruthy(xalnTagP(ty, true))))) {
		hd := alHead(ty)
		args := alTail(ty)
		n := xalProperListLen(args)
		s := xalUnbangTypeStr(hd)
		b1 := alWrap((budget - 1))
		if alEqual(s, "?") {
			if (!(n == 1)) {
				return alCons(nil, alCat("Type error: nullable type ? expects 1 type argument, got ", alStr(n)))
			} else {
				return xalLetOk(
					(er(xalTaExpandTypeBudget(alHead(args), amap, subst, active, depth, b1)))(),
					func() any {
						inner := alHead(er)
						if (pairp(inner) &&
							alTruthy(xalProperListP(inner)) &&
							symbolp(alHead(inner)) &&
							alEqual(stringDowncase(alStr(alHead(inner))), "?") &&
							(xalProperListLen(alTail(inner)) == 1)) {
							return alCons(true, alCons(inner, alTail(er)))
						} else {
							return alCons(true, alCons([]any{alSym("?"), inner}, alTail(er)))
						}
					}(),
				)
			}
		} else if alEqual(s, "tuple") {
			if (n < 1) {
				return alCons(nil, "Type error: tuple type expects at least 1 type argument")
			} else {
				return xalLetOk(
					(eargs(xalTaExpandTypeListBudget(args, amap, subst, active, depth, b1, nil)))(),
					alCons(true, alCons(alCons(hd, alHead(eargs)), alTail(eargs))),
				)
			}
		} else if alEqual(s, "values") {
			if (n < 1) {
				return alCons(nil, "Type error: values type expects at least 1 type argument")
			} else {
				return xalLetOk(
					(eargs(xalTaExpandTypeListBudget(args, amap, subst, active, depth, b1, nil)))(),
					alCons(true, alCons(alCons(hd, alHead(eargs)), alTail(eargs))),
				)
			}
		} else if alEqual(s, "future") {
			if (!(n == 1)) {
				return alCons(nil, alCat("Type error: future type expects 1 type argument, got ", alStr(n)))
			} else {
				return xalLetOk(
					(er(xalTaExpandTypeBudget(alHead(args), amap, subst, active, depth, b1)))(),
					alCons(true, alCons([]any{hd, alHead(er)}, alTail(er))),
				)
			}
		} else if (alEqual(s, "fn") || alEqual(s, "function")) {
			if (((n == 2) || (n == 3)) && alTruthy(xalProperListP(alHead(args)))) {
				return xalLetOk(
					(ep(xalTaExpandTypeListBudget(alHead(args), amap, subst, active, depth, b1, nil)))(er(xalTaExpandTypeBudget(alHead(alTail(args)), amap, subst, active, depth, alTail(ep)))),
					func() any { if (n == 2) { return alCons(true, alCons([]any{hd, alHead(ep), alHead(er)}, alTail(er))) }; return alCons(true, alCons([]any{hd, alHead(ep), alHead(er), nth(2, args)}, alTail(er))) }(),
				)
			} else {
				return alCons(nil, alCat("Type error: malformed function type ", formatSexp(ty)))
			}
		} else if ((!(subst == nil)) && alHas(subst, hd)) {
			return alCons(nil, alCat("Type error: type parameter ", alStr(hd), " cannot take type arguments"))
		} else if ((!(amap == nil)) && alHas(amap, hd)) {
			arec := alGet(amap, hd)
			atps := alAt(arec, 1)
			atarget := alAt(arec, 2)
			expected := xalProperListLen(atps)
			if (expected == 0) {
				return alCons(nil, alCat("Type error: type alias ", alStr(hd), " takes no type arguments"))
			} else if (!(n == expected)) {
				return alCons(nil, alCat("Type error: type alias ", alStr(hd), " expects ", alStr(expected), " type arguments, got ", alStr(n)))
			} else if alHas(active, hd) {
				return alCons(nil, alCat("Type error: cyclic type alias involving ", alStr(hd)))
			} else {
				return xalLetOk(
					(eargs(xalTaExpandTypeListBudget(args, amap, subst, active, alWrap((depth - 1)), b1, nil)))(),
					func() any {
						subst2 := xalTaBindSubst(atps, alHead(eargs), map[any]any{})
						return xalTaExpandTypeBudget(
							atarget,
							amap,
							subst2,
							alPut(active, hd, true),
							alWrap((depth - 1)),
							alTail(eargs),
						)
					}(),
				)
			}
		} else {
			return xalLetOk(
				(eargs(xalTaExpandTypeListBudget(args, amap, subst, active, depth, b1, nil)))(),
				alCons(true, alCons(alCons(hd, alHead(eargs)), alTail(eargs))),
			)
		}
	} else {
		return alCons(true, alCons(ty, alWrap((budget - 1))))
	}
}

// Expands type aliases in one type expression under a fresh 4096-node expansion budget.
func xalTaExpandType(ty any, amap any, subst any, active any, depth any) any {
	return xalLetOk(
		(r(xalTaExpandTypeBudget(ty, amap, subst, active, depth, 4096)))(),
		alCons(true, alHead(r)),
	)
}

// Expands type aliases across parameter annotations and refinement predicates of a function or lambda header.
func xalTaExpandParams(ps any, amap any, subst any, depth any, acc any) any {
	if (ps == nil) {
		return alCons(true, reverse(acc))
	} else if (!pairp(ps)) {
		return alCons(true, xalAppendFast(reverse(acc), ps))
	} else {
		p := alHead(ps)
		if (pairp(p) && alTruthy(xalProperListP(p)) && (xalProperListLen(p) == 2) && symbolp(alHead(p))) {
			return xalLetOk(
				(et(xalTaExpandType(alHead(alTail(p)), amap, subst, map[any]any{}, depth)))(),
				xalTaExpandParams(alTail(ps), amap, subst, depth, alCons([]any{alHead(p), et}, acc)),
			)
		} else if (pairp(p) && alTruthy(xalProperListP(p)) && (xalProperListLen(p) == 3) && symbolp(alHead(p))) {
			return xalLetOk(
				(et(xalTaExpandType(alHead(alTail(p)), amap, subst, map[any]any{}, depth)))(ep(xalTaExpandExpr(nth(2, p), amap, subst, depth))),
				xalTaExpandParams(alTail(ps), amap, subst, depth, alCons([]any{alHead(p), et, ep}, acc)),
			)
		} else {
			return xalTaExpandParams(alTail(ps), amap, subst, depth, alCons(p, acc))
		}
	}
}

// Expands type aliases inside typed `let`/`let*`/`par-let` bindings and their initializer expressions.
func xalTaExpandLetBinds(bnds any, amap any, subst any, depth any, acc any) any {
	if (bnds == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(bnds)
		if (pairp(b) && alTruthy(xalProperListP(b)) && (xalProperListLen(b) == 2)) {
			lhs := alHead(b)
			rhs := alHead(alTail(b))
			return xalLetOk(
				(elhs(
					func() any {
						if (pairp(lhs) &&
							alTruthy(xalProperListP(lhs)) &&
							(xalProperListLen(lhs) == 2) &&
							symbolp(alHead(lhs))) {
							return xalLetOk(
								(et(xalTaExpandType(alHead(alTail(lhs)), amap, subst, map[any]any{}, depth)))(),
								alCons(true, []any{alHead(lhs), et}),
							)
						} else {
							return alCons(true, lhs)
						}
					}(),
				))(erhs(xalTaExpandExpr(rhs, amap, subst, depth))),
				xalTaExpandLetBinds(alTail(bnds), amap, subst, depth, alCons([]any{elhs, erhs}, acc)),
			)
		} else {
			return xalTaExpandLetBinds(alTail(bnds), amap, subst, depth, alCons(b, acc))
		}
	}
}

// Expands type aliases inside typed `bind`/`mv-let` binder lists while leaving bare variable symbols intact.
func xalTaExpandMvBinders(bnds any, amap any, subst any, depth any, acc any) any {
	if (bnds == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(bnds)
		if (pairp(b) && alTruthy(xalProperListP(b)) && (xalProperListLen(b) == 2) && symbolp(alHead(b))) {
			return xalLetOk(
				(et(xalTaExpandType(alHead(alTail(b)), amap, subst, map[any]any{}, depth)))(),
				xalTaExpandMvBinders(alTail(bnds), amap, subst, depth, alCons([]any{alHead(b), et}, acc)),
			)
		} else {
			return xalTaExpandMvBinders(alTail(bnds), amap, subst, depth, alCons(b, acc))
		}
	}
}

// Expands type annotations nested inside `cond` clause tests and bodies.
func xalTaExpandCondCls(cls any, amap any, subst any, depth any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xalProperListP(cl))) {
			return xalLetOk(
				(ecl(xalTaExpandExprList(cl, amap, subst, depth, nil)))(),
				xalTaExpandCondCls(alTail(cls), amap, subst, depth, alCons(ecl, acc)),
			)
		} else {
			return xalTaExpandCondCls(alTail(cls), amap, subst, depth, alCons(cl, acc))
		}
	}
}

// Expands type annotations nested inside `case` clause bodies while leaving datum keys intact.
func xalTaExpandCaseCls(cls any, amap any, subst any, depth any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xalProperListP(cl)) && pairp(alTail(cl))) {
			return xalLetOk(
				(eb(xalTaExpandExprList(alTail(cl), amap, subst, depth, nil)))(),
				xalTaExpandCaseCls(alTail(cls), amap, subst, depth, alCons(alCons(alHead(cl), eb), acc)),
			)
		} else {
			return xalTaExpandCaseCls(alTail(cls), amap, subst, depth, alCons(cl, acc))
		}
	}
}

// Expands type annotations nested inside `match` `:when` guards and arm bodies while preserving patterns.
func xalTaExpandMatchCls(cls any, amap any, subst any, depth any, acc any) any {
	if (cls == nil) {
		return alCons(true, reverse(acc))
	} else {
		cl := alHead(cls)
		sr := xalSplitMatchClause(cl)
		if (alAt(sr, 0) == nil) {
			return xalTaExpandMatchCls(alTail(cls), amap, subst, depth, alCons(cl, acc))
		} else {
			pat := alAt(sr, 1)
			hasg := alAt(sr, 2)
			guard := alAt(sr, 3)
			body := alAt(sr, 4)
			return xalLetOk(
				(eg(func() any { if alTruthy(hasg) { return xalTaExpandExpr(guard, amap, subst, depth) }; return alCons(true, nil) }()))(eb(xalTaExpandExprList(body, amap, subst, depth, nil))),
				func() any {
					ncl := func() any { if alTruthy(hasg) { return alCons(pat, alCons(alSym(":when"), alCons(eg, eb))) }; return alCons(pat, eb) }()
					return xalTaExpandMatchCls(alTail(cls), amap, subst, depth, alCons(ncl, acc))
				}(),
			)
		}
	}
}

// Expands type aliases across a list of expressions.
func xalTaExpandExprList(xs any, amap any, subst any, depth any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xalLetOk(
			(ex(xalTaExpandExpr(alHead(xs), amap, subst, depth)))(),
			xalTaExpandExprList(alTail(xs), amap, subst, depth, alCons(ex, acc)),
		)
	}
}

// Recursively expands type aliases inside typed `let`/`lambda` annotations within an expression without altering quoted datums.
func xalTaExpandExpr(expr any, amap any, subst any, depth any) any {
	if ((!pairp(expr)) || (!alTruthy(xalProperListP(expr)))) {
		return alCons(true, expr)
	} else if (!symbolp(alHead(expr))) {
		return xalTaExpandExprList(expr, amap, subst, depth, nil)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
			return alCons(true, expr)
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("let*")) || alEq(hd, alSym("par-let"))) &&
			pairp(args) &&
			alTruthy(xalProperListP(alHead(args)))) {
			return xalLetOk(
				(eb(xalTaExpandLetBinds(alHead(args), amap, subst, depth, nil)))(ebd(xalTaExpandExprList(alTail(args), amap, subst, depth, nil))),
				alCons(true, alCons(hd, alCons(eb, ebd))),
			)
		} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) && pairp(args) && pairp(alTail(args))) {
			return xalLetOk(
				(eb(func() any { if alTruthy(xalProperListP(alHead(args))) { return xalTaExpandMvBinders(alHead(args), amap, subst, depth, nil) }; return alCons(true, alHead(args)) }()))(
					ep(xalTaExpandExpr(alHead(alTail(args)), amap, subst, depth)),
					ebd(xalTaExpandExprList(alTail(alTail(args)), amap, subst, depth, nil)),
				),
				alCons(true, alCons(hd, alCons(eb, alCons(ep, ebd)))),
			)
		} else if (alEq(hd, alSym("lambda")) && pairp(args) && alTruthy(xalProperListP(alHead(args)))) {
			return xalLetOk(
				(ep(xalTaExpandParams(alHead(args), amap, subst, depth, nil)))(),
				func() any {
					rest := alTail(args)
					if (pairp(rest) &&
						alTruthy(xalArrowSymP(alHead(rest))) &&
						pairp(alTail(rest)) &&
						pairp(alTail(alTail(rest)))) {
						return xalLetOk(
							(ert(xalTaExpandType(alHead(alTail(rest)), amap, subst, map[any]any{}, depth)))(ebd(xalTaExpandExprList(alTail(alTail(rest)), amap, subst, depth, nil))),
							alCons(true, alCons(hd, alCons(ep, alCons(alHead(rest), alCons(ert, ebd))))),
						)
					} else {
						return xalLetOk(
							(ebd(xalTaExpandExprList(rest, amap, subst, depth, nil)))(),
							alCons(true, alCons(hd, alCons(ep, ebd))),
						)
					}
				}(),
			)
		} else if alEq(hd, alSym("cond")) {
			return xalLetOk(
				(ec(xalTaExpandCondCls(args, amap, subst, depth, nil)))(),
				alCons(true, alCons(hd, ec)),
			)
		} else if (alEq(hd, alSym("case")) && pairp(args)) {
			return xalLetOk(
				(es(xalTaExpandExpr(alHead(args), amap, subst, depth)))(ec(xalTaExpandCaseCls(alTail(args), amap, subst, depth, nil))),
				alCons(true, alCons(hd, alCons(es, ec))),
			)
		} else if (alEq(hd, alSym("match")) && pairp(args)) {
			return xalLetOk(
				(es(xalTaExpandExpr(alHead(args), amap, subst, depth)))(ec(xalTaExpandMatchCls(alTail(args), amap, subst, depth, nil))),
				alCons(true, alCons(hd, alCons(es, ec))),
			)
		} else {
			return xalLetOk(
				(ea(xalTaExpandExprList(args, amap, subst, depth, nil)))(),
				alCons(true, alCons(hd, ea)),
			)
		}
	}
}

// Expands type aliases across field type annotations of a `struct` or `data` variant.
func xalTaExpandStructFields(fields any, amap any, subst any, depth any, acc any) any {
	if (fields == nil) {
		return alCons(true, reverse(acc))
	} else {
		fld := alHead(fields)
		if (pairp(fld) &&
			alTruthy(xalProperListP(fld)) &&
			(xalProperListLen(fld) == 2) &&
			symbolp(alHead(fld))) {
			return xalLetOk(
				(et(xalTaExpandType(alHead(alTail(fld)), amap, subst, map[any]any{}, depth)))(),
				xalTaExpandStructFields(alTail(fields), amap, subst, depth, alCons([]any{alHead(fld), et}, acc)),
			)
		} else {
			return xalTaExpandStructFields(alTail(fields), amap, subst, depth, alCons(fld, acc))
		}
	}
}

// Expands type aliases across all variant field types of a `data` declaration.
func xalTaExpandDataVars(vs any, amap any, subst any, depth any, acc any) any {
	if (vs == nil) {
		return alCons(true, reverse(acc))
	} else {
		v := alHead(vs)
		if (pairp(v) && alTruthy(xalProperListP(v)) && symbolp(alHead(v))) {
			return xalLetOk(
				(ef(xalTaExpandStructFields(alTail(v), amap, subst, depth, nil)))(),
				xalTaExpandDataVars(alTail(vs), amap, subst, depth, alCons(alCons(alHead(v), ef), acc)),
			)
		} else {
			return xalTaExpandDataVars(alTail(vs), amap, subst, depth, alCons(v, acc))
		}
	}
}

// Pre-scans top-level forms to validate `def`/`type` headers and index type aliases, `struct`/`data` arities, and Wave 1 tparams.
func xalTaCollectLoop(forms any, amap any, aorder any, baseTmap any, allTmap any, sdTparams any) any {
	if (forms == nil) {
		return alCons(true, []any{amap, reverse(aorder), baseTmap, allTmap, xalTmapWithTparams(allTmap, sdTparams)})
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "type") {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) == 3))) {
					return alCons(nil, "Type error: malformed type alias (expected (type Name Target) or (type (Name tp1 ...) Target))")
				} else {
					return xalLetOk(
						hr(xalParseTypeAliasHeaderChecked(alHead(alTail(f))))(),
						func() any {
							aname := alHead(hr)
							atps := alTail(hr)
							ar := xalProperListLen(atps)
							if alHas(amap, aname) {
								return alCons(nil, alCat("Type error: duplicate type alias ", alStr(aname)))
							} else if alHas(baseTmap, aname) {
								return alCons(nil, alCat("Type error: type alias ", alStr(aname), " conflicts with type declaration"))
							} else {
								return xalTaCollectLoop(
									alTail(forms),
									alPut(amap, aname, []any{aname, atps, nth(2, f)}),
									alCons(aname, aorder),
									baseTmap,
									alPut(allTmap, aname, ar),
									sdTparams,
								)
							}
						}(),
					)
				}
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) {
				if (alTruthy(xalProperListP(f)) && (xalProperListLen(f) >= 2)) {
					hdr := xalParseTypeHeader(alHead(alTail(f)))
					if (hdr == nil) {
						return alCons(nil, alCat("Type error: invalid ", hn, " header ", formatSexp(alHead(alTail(f)))))
					} else {
						tn := alHead(hdr)
						tps := alTail(hdr)
						ar := xalProperListLen(alTail(hdr))
						if alHas(amap, tn) {
							return alCons(nil, alCat("Type error: type alias ", alStr(tn), " conflicts with type declaration"))
						} else {
							return xalTaCollectLoop(
								alTail(forms),
								amap,
								aorder,
								alPut(baseTmap, tn, ar),
								alPut(allTmap, tn, ar),
								xalRevAppend(tps, sdTparams),
							)
						}
					}
				} else {
					return xalTaCollectLoop(alTail(forms), amap, aorder, baseTmap, allTmap, sdTparams)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				if (alTruthy(xalProperListP(f)) && (xalProperListLen(f) >= 2)) {
					return xalLetOk(
						_hr(xalParseDefunHeaderChecked(alHead(alTail(f))))(),
						xalTaCollectLoop(alTail(forms), amap, aorder, baseTmap, allTmap, sdTparams),
					)
				} else {
					return xalTaCollectLoop(alTail(forms), amap, aorder, baseTmap, allTmap, sdTparams)
				}
			} else {
				return xalTaCollectLoop(alTail(forms), amap, aorder, baseTmap, allTmap, sdTparams)
			}
		} else {
			return xalTaCollectLoop(alTail(forms), amap, aorder, baseTmap, allTmap, sdTparams)
		}
	}
}

// Validates every declared type alias for direct/mutual cycles, arity errors, and well-formed expanded targets.
func xalTaValidateAll(aorder any, amap any, baseTmap any) any {
	if (aorder == nil) {
		return alCons(true, nil)
	} else {
		aname := alHead(aorder)
		arec := alGet(amap, aname)
		atps := alAt(arec, 1)
		atarget := alAt(arec, 2)
		idSubst := xalTaIdSubst(atps, map[any]any{})
		return xalLetOk(
			(et(xalTaExpandType(atarget, amap, idSubst, alPut(map[any]any{}, aname, true), 64)))(),
			func() any {
				if ((!(et == nil)) &&
					(!(alEq(et, true))) &&
					(!(alEq(et, alSym("_")))) &&
					alTruthy(xalTypeExprP(et, xalTmapWithTparams(baseTmap, atps)))) {
					return xalTaValidateAll(alTail(aorder), amap, baseTmap)
				} else {
					return alCons(nil, alCat("Type error: invalid target type in type alias ", alStr(aname)))
				}
			}(),
		)
	}
}

// Rewrites all top-level declarations and expressions with type aliases expanded, dropping `(type ...)` forms.
func xalTaRwFormsLoop(forms any, amap any, allTmap any, wave1Tmap any, acc any) any {
	if (forms == nil) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xalProperListP(f)) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "type") {
				return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, acc)
			} else if alEqual(hn, "export") {
				return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(f, acc))
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hdr := func() any { if pairp(alTail(f)) { return xalParseTypeHeader(alHead(alTail(f))) }; return nil }()
				if (hdr == nil) {
					return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(f, acc))
				} else {
					tparams := alTail(hdr)
					subst := xalTaIdSubst(tparams, map[any]any{})
					fields := xalDefstructRawFieldsWith(alTail(alTail(f)), allTmap, tparams)
					return xalLetOk(
						(ef(xalTaExpandStructFields(fields, amap, subst, 64, nil)))(),
						func() any {
							nf := func() any { if (pairp(ef) && (alTail(ef) == nil) && pairp(alHead(ef))) { return []any{alHead(f), alHead(alTail(f)), ef} }; return alCons(alHead(f), alCons(alHead(alTail(f)), ef)) }()
							return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(nf, acc))
						}(),
					)
				}
			} else if alEqual(hn, "data") {
				hdr := func() any { if pairp(alTail(f)) { return xalParseTypeHeader(alHead(alTail(f))) }; return nil }()
				if (hdr == nil) {
					return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(f, acc))
				} else {
					subst := xalTaIdSubst(alTail(hdr), map[any]any{})
					return xalLetOk(
						(ev(xalTaExpandDataVars(alTail(alTail(f)), amap, subst, 64, nil)))(),
						xalTaRwFormsLoop(
							alTail(forms),
							amap,
							allTmap,
							wave1Tmap,
							alCons(alCons(alSym("data"), alCons(alHead(alTail(f)), ev)), acc),
						),
					)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				if ((xalProperListLen(f) < 4) || (!(alTruthy(xalProperListP(nth(2, f)))))) {
					return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(f, acc))
				} else {
					return xalLetOk(
						hr(xalParseDefunHeaderChecked(alHead(alTail(f))))(),
						func() any {
							tparams := alAt(hr, 1)
							subst := xalTaIdSubst(tparams, map[any]any{})
							tmapFn := func() any { if (tparams == nil) { return wave1Tmap }; return xalTmapWithTparams(allTmap, tparams) }()
							resIsTp := xalTparamsHasNameP(tparams, "result")
							return xalLetOk(
								(ep(xalTaExpandParams(nth(2, f), amap, subst, 64, nil)))(),
								func() any {
									sig := xalModSplitDefunSig(alTail(alTail(alTail(f))))
									hasret := alAt(sig, 0)
									hascap := alAt(sig, 2)
									rawcap := alAt(sig, 3)
									return xalLetOk(
										(er(
											func() any {
												if alTruthy(hasret) {
													rr := xalSplitRetRefinementIn(alAt(sig, 1), tmapFn, resIsTp)
													rt0 := alHead(rr)
													rp0 := alTail(rr)
													return xalLetOk(
														(ert(xalTaExpandType(rt0, amap, subst, map[any]any{}, 64)))(),
														func() any { if (rp0 == nil) { return alCons(true, ert) }; return xalLetOk((erp(xalTaExpandExpr(rp0, amap, subst, 64)))(), alCons(true, []any{ert, erp})) }(),
													)
												} else {
													return alCons(true, nil)
												}
											}(),
										))(eb(xalTaExpandExprList(alAt(sig, 4), amap, subst, 64, nil))),
										func() any {
											withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, eb) }; return eb }()
											nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(er, withcap)) }; return withcap }()
											nf := alCons(alHead(f), alCons(alHead(alTail(f)), alCons(ep, nrest)))
											return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(nf, acc))
										}(),
									)
								}(),
							)
						}(),
					)
				}
			} else if (alEqual(hn, "law") || alEqual(hn, "bidi-law") || alEqual(hn, "verify-theorem")) {
				if alTruthy(xalLawFormValidP(f)) {
					return xalLetOk(
						(el(xalTaExpandExpr(nth(3, f), amap, map[any]any{}, 64)))(er(xalTaExpandExpr(nth(4, f), amap, map[any]any{}, 64))),
						xalTaRwFormsLoop(
							alTail(forms),
							amap,
							allTmap,
							wave1Tmap,
							alCons([]any{alHead(f), alHead(alTail(f)), nth(2, f), el, er}, acc),
						),
					)
				} else {
					return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(f, acc))
				}
			} else {
				return xalLetOk(
					(ex(xalTaExpandExpr(f, amap, map[any]any{}, 64)))(),
					xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(ex, acc)),
				)
			}
		} else {
			return xalTaRwFormsLoop(alTail(forms), amap, allTmap, wave1Tmap, alCons(f, acc))
		}
	}
}

// Fast worklist scan checking whether a target symbol appears anywhere in a parsed form list.
func xalHasSymLoop(stk any, target any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if alEq(e, target) {
			return true
		} else if pairp(e) {
			return xalHasSymLoop(alCons(alHead(e), alCons(alTail(e), rem)), target)
		} else {
			return xalHasSymLoop(rem, target)
		}
	}
}

// Validates function type-parameter headers, expands `(type ...)` aliases, and normalizes `(? (? T))` before purity/type checks.
func xalExpandTypeAliases(forms any) any {
	return xalLetOk(
		(col(xalTaCollectLoop(forms, map[any]any{}, nil, map[any]any{}, map[any]any{}, nil)))(),
		func() any {
			amap := alAt(col, 0)
			aorder := alAt(col, 1)
			baseTmap := alAt(col, 2)
			allTmap := alAt(col, 3)
			wave1Tmap := alAt(col, 4)
			if ((aorder == nil) && (!(alTruthy(xalHasSymLoop([]any{forms}, alSym("?")))))) {
				return alCons(true, forms)
			} else {
				return xalLetOk(
					(_ok(xalTaValidateAll(aorder, amap, baseTmap)))(),
					xalTaRwFormsLoop(forms, amap, allTmap, wave1Tmap, nil),
				)
			}
		}(),
	)
}

// Enforce Lean-extraction purity and type-annotation validity across pre-parsed `defun`, `struct`, `data`, laws, and top-level forms.
func xalVerifyPurityWithParsed(parsed any, tmap any, fnTmap any, allowed any, effects any, vmap any) any {
	if (parsed == nil) {
		return alCons(true, nil)
	} else {
		it := alHead(parsed)
		tag := alAt(it, 0)
		f := alAt(it, 1)
		if alEq(tag, alSym("defun")) {
			drec := alAt(it, 2)
			ftps := alAt(drec, 12)
			feps := alAt(drec, 13)
			epset := func() any { if (feps == nil) { return nil }; return xalModStrListToMap(feps, map[any]any{}) }()
			localFnTmap := func() any { if (ftps == nil) { return fnTmap }; return xalTmapWithTparams(tmap, ftps) }()
			if (!(alAt(drec, 10) == nil)) {
				return alCons(nil, alAt(drec, 10))
			} else if (!(alTruthy(xalCheckOptTypesValidEffP(alAt(drec, 3), localFnTmap, epset, true, nil)) &&
				((alAt(drec, 4) == nil) ||
					alTruthy(xalTypeExprPWithEff(alAt(drec, 4), localFnTmap, epset, true, nil))))) {
				return alCons(nil, alCat("invalid type annotation in defun ", alStr(alAt(drec, 0))))
			} else if alEq(alAt(drec, 9), alSym("effect")) {
				return xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap)
			} else if (!(alTruthy(xalOptTypesPureOkP(alAt(drec, 3))) &&
				((alAt(drec, 4) == nil) || alTruthy(xalTypePureOkP(alAt(drec, 4)))))) {
				return alCons(nil, alCat("purity violation in defun ", alStr(alAt(drec, 0)), ": impure concurrency or effectful function type is unsupported in pure Lean extraction"))
			} else {
				fname := alStr(alAt(drec, 0))
				bnd0 := xalPureAddSyms(alAt(drec, 1), map[any]any{})
				ensBnd := alPut(bnd0, alSym("result"), true)
				stk0 := xalPurePush(reverse(alAt(drec, 2)), bnd0, nil)
				stk1 := xalPurePush(reverse(alAt(drec, 8)), bnd0, stk0)
				stk2 := xalPurePush(reverse(alAt(drec, 7)), ensBnd, stk1)
				stk3 := xalPurePush(reverse(alAt(drec, 6)), bnd0, stk2)
				return xalLetOk(
					(res(xalCheckExprPureLoop(stk3, alCat("defun ", fname), allowed, effects, vmap, localFnTmap, epset)))(),
					xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap),
				)
			}
		} else if alEq(tag, alSym("struct")) {
			srec := alAt(it, 2)
			tm2 := xalTmapWithTparams(tmap, alAt(srec, 4))
			if (!(alTruthy(xalCheckOptTypesValidWithP(alAt(srec, 2), tm2, nil)))) {
				return alCons(nil, alCat("invalid type annotation in struct ", alStr(alAt(srec, 0))))
			} else if (!(alTruthy(xalOptTypesPureOkP(alAt(srec, 2))))) {
				return alCons(nil, alCat("purity violation in struct ", alStr(alAt(srec, 0)), ": impure concurrency or effectful function type is unsupported in pure Lean extraction"))
			} else {
				return xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap)
			}
		} else if alEq(tag, alSym("data")) {
			darec := alAt(it, 2)
			tm2 := xalTmapWithTparams(tmap, alAt(darec, 2))
			if (!(alTruthy(xalCheckVariantsTypesValidP(alAt(darec, 1), tm2)))) {
				return alCons(nil, alCat("invalid type annotation in data ", alStr(alAt(darec, 0))))
			} else if (!(alTruthy(xalVariantsTypesPureOkP(alAt(darec, 1))))) {
				return alCons(nil, alCat("purity violation in data ", alStr(alAt(darec, 0)), ": impure concurrency or effectful function type is unsupported in pure Lean extraction"))
			} else {
				return xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap)
			}
		} else if (!pairp(f)) {
			if (vecp(f) || symbolp(f)) {
				return xalLetOk(
					(res(
						xalCheckExprPureLoop(
							[]any{alCons(f, map[any]any{})},
							"top-level",
							allowed,
							effects,
							vmap,
							tmap,
							nil,
						),
					))(),
					xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap),
				)
			} else {
				return xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap)
			}
		} else {
			hd := alHead(f)
			if alTruthy(xalImpureOpP(hd)) {
				return alCons(nil, alCat("purity violation at top level: forbidden impure form (", alStr(hd), " ...)"))
			} else if alEq(hd, alSym("export")) {
				return xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap)
			} else if (alEq(hd, alSym("law")) || alEq(hd, alSym("bidi-law")) || alEq(hd, alSym("verify-theorem"))) {
				if alTruthy(xalLawFormValidP(f)) {
					lname := alStr(alHead(alTail(f)))
					lbnd := xalPureAddSyms(nth(2, f), map[any]any{})
					stk0 := xalPurePush([]any{nth(4, f), nth(3, f)}, lbnd, nil)
					return xalLetOk(
						(res(xalCheckExprPureLoop(stk0, alCat("law ", lname), allowed, effects, vmap, tmap, nil)))(),
						xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap),
					)
				} else {
					return xalMalformedLaw(f)
				}
			} else {
				return xalLetOk(
					(res(
						xalCheckExprPureLoop(
							[]any{alCons(f, map[any]any{})},
							"top-level",
							allowed,
							effects,
							vmap,
							tmap,
							nil,
						),
					))(),
					xalVerifyPurityWithParsed(alTail(parsed), tmap, fnTmap, allowed, effects, vmap),
				)
			}
		}
	}
}

// Detects top-level declarations that shadow a modeled builtin or special form, which would break soundness.
func xalModeledNameConflict(names any) any {
	if (names == nil) {
		return nil
	} else {
		name := alHead(names)
		if (alTruthy(xalPureBuiltinP(name)) || alTruthy(xalPureSpecialP(name))) {
			return name
		} else {
			return xalModeledNameConflict(alTail(names))
		}
	}
}

// Single-pass purity gate and top-level parser that expands type aliases, rejects shadowed modeled operators, verifies purity in a scratch arena, and returns parsed records.
func xalVerifyPurityAndParse(forms0 any) any {
	return xalLetOk(
		forms(xalExpandTypeAliases(forms0))(),
		func() any {
			tmap := xalCollectTypeNamesLoop(forms, map[any]any{})
			ae := xalCollectAllowedOpsLoop(forms, tmap, map[any]any{}, map[any]any{}, nil)
			allowed := alAt(ae, 0)
			effects := alAt(ae, 1)
			parsed := alAt(ae, 2)
			vmap := xalCollectVmapFromParsed(parsed, map[any]any{})
			fnTmap := xalCollectAllTparamsTmap(parsed, tmap)
			conflict := alOr(
				xalModeledNameConflict(mapKeys(allowed)),
				func() any {
					return xalModeledNameConflict(mapKeys(effects))
				},
			)
			if (conflict == nil) {
				okR := func() any {
					// with-arena
					return xalVerifyPurityWithParsed(parsed, tmap, fnTmap, allowed, effects, vmap)
				}()
				if (alHead(okR) == nil) {
					return okR
				} else {
					return alCons(true, alCons(tmap, parsed))
				}
			} else {
				return alCons(nil, alCat("Lean verify error: declaration shadows modeled operator ", alStr(conflict)))
			}
		}(),
	)
}

// Top-level purity-verification pass: collects type/op tables, rejects builtin shadowing, and checks all forms.
func xalVerifyPurityLoop(forms any) any {
	r := xalVerifyPurityAndParse(forms)
	if (alHead(r) == nil) {
		return r
	} else {
		return alCons(true, nil)
	}
}

// Inserts each variant of a `data` declaration into the extractor's variant metadata map.
func xalRegVariantsLoop(tname AlSym, vs []any, tparams XalSymList, vmap XalSymAnyUMap) XalSymAnyUMap {
	if (vs == nil) {
		return vmap
	} else {
		v := alHead(vs)
		vname := alAt(v, 0)
		fields := alAt(v, 1)
		ftypes := alAt(v, 2)
		return xalRegVariantsLoop(
			tname,
			alTail(vs),
			tparams,
			alPut(vmap, vname, []any{tname, vname, fields, ftypes, tparams}),
		)
	}
}

// Registers typed struct field getters and functional updaters in the struct-op dispatch table.
func xalRegStructOpsFields(sn AlSym, fields XalSymList, ftypes []any, tparams XalSymList, sopMap XalSymAnyUMap) XalSymAnyUMap {
	if (fields == nil) {
		return sopMap
	} else {
		fn := alHead(fields)
		ft := alListHeadOr(ftypes, nil)
		gsym := xalStructOpSymGet(sn, fn)
		ssym := xalStructOpSymSet(sn, fn)
		var m1 XalSymAnyUMap = alPut(sopMap, gsym, []any{alSym("get"), sn, fn, ft, tparams})
		var m2 XalSymAnyUMap = alPut(m1, ssym, []any{alSym("set"), sn, fn, ft, tparams})
		return xalRegStructOpsFields(
			sn,
			alTail(fields),
			func() any { if pairp(ftypes) { return alTail(ftypes) }; return nil }(),
			tparams,
			m2,
		)
	}
}

// Registers constructor and field ops for typed structs so the typed Lean emitter can lower them directly.
func xalRegStructOps(srec []any, sopMap XalSymAnyUMap) XalSymAnyUMap {
	if (alAt(srec, 3) == nil) {
		return sopMap
	} else {
		sn := alAt(srec, 0)
		fields := alAt(srec, 1)
		ftypes := alAt(srec, 2)
		tparams := alAt(srec, 4)
		mksym := xalStructOpSymMake(sn)
		var m1 XalSymAnyUMap = alPut(sopMap, mksym, []any{alSym("make"), sn, fields, ftypes, tparams})
		return xalRegStructOpsFields(sn, fields, ftypes, tparams, m1)
	}
}

// Partition pre-parsed top-level records into pure defuns, type declarations, laws, and other expressions while indexing def/struct/data/variant/struct-op maps.
func xalCollectParsedLoop(parsed []any, defuns []any, tdecls []any, laws []any, topOther []any, defMap XalSymAnyUMap, structMap XalSymAnyUMap, dataMap XalSymAnyUMap, variantMap XalSymAnyUMap, sopMap XalSymAnyUMap) (any, any, any, any, any, any) {
	if (parsed == nil) {
		return reverse(defuns), reverse(tdecls), reverse(laws), defMap, []any{structMap, dataMap, variantMap, sopMap}, reverse(topOther)
	} else {
		it := alHead(parsed)
		tag := alAt(it, 0)
		f := alAt(it, 1)
		if alEq(tag, alSym("defun")) {
			drec := alAt(it, 2)
			if alEq(alAt(drec, 9), alSym("effect")) {
				return xalCollectParsedLoop(
					alTail(parsed),
					defuns,
					tdecls,
					laws,
					topOther,
					defMap,
					structMap,
					dataMap,
					variantMap,
					sopMap,
				)
			} else {
				nm := alAt(drec, 0)
				return xalCollectParsedLoop(
					alTail(parsed),
					alCons(drec, defuns),
					tdecls,
					laws,
					topOther,
					alPut(defMap, nm, drec),
					structMap,
					dataMap,
					variantMap,
					sopMap,
				)
			}
		} else if alEq(tag, alSym("struct")) {
			srec := alAt(it, 2)
			sn := alAt(srec, 0)
			return xalCollectParsedLoop(
				alTail(parsed),
				defuns,
				alCons(alCons(alSym("struct"), srec), tdecls),
				laws,
				topOther,
				defMap,
				alPut(structMap, sn, srec),
				dataMap,
				variantMap,
				xalRegStructOps(srec, sopMap),
			)
		} else if alEq(tag, alSym("data")) {
			darec := alAt(it, 2)
			tn := alAt(darec, 0)
			vs := alAt(darec, 1)
			tps := alAt(darec, 2)
			return xalCollectParsedLoop(
				alTail(parsed),
				defuns,
				alCons(alCons(alSym("data"), darec), tdecls),
				laws,
				topOther,
				defMap,
				structMap,
				alPut(dataMap, tn, darec),
				xalRegVariantsLoop(tn, vs, tps, variantMap),
				sopMap,
			)
		} else if (pairp(f) &&
			(alTruthy(xalnTagP(f, alSym("law"))) ||
				alTruthy(xalnTagP(f, alSym("bidi-law"))) ||
				alTruthy(xalnTagP(f, alSym("verify-theorem")))) &&
			(xalProperListLen(f) >= 5) &&
			symbolp(alHead(alTail(f)))) {
			return xalCollectParsedLoop(
				alTail(parsed),
				defuns,
				tdecls,
				alCons(f, laws),
				topOther,
				defMap,
				structMap,
				dataMap,
				variantMap,
				sopMap,
			)
		} else if (pairp(f) && alTruthy(xalnTagP(f, alSym("export")))) {
			return xalCollectParsedLoop(
				alTail(parsed),
				defuns,
				tdecls,
				laws,
				topOther,
				defMap,
				structMap,
				dataMap,
				variantMap,
				sopMap,
			)
		} else {
			return xalCollectParsedLoop(
				alTail(parsed),
				defuns,
				tdecls,
				laws,
				alCons(f, topOther),
				defMap,
				structMap,
				dataMap,
				variantMap,
				sopMap,
			)
		}
	}
}

// Prepends an element to a small list only if it is not already present.
func xalAddUniq[A any](x A, xs []A) []A {
	if alTruthy(member(x, xs)) {
		return xs
	} else {
		return alCons(x, xs)
	}
}

// Walks an expression worklist to collect all distinct user-defined functions called in a body.
func xalCollectCallsLoop(stk any, defMap any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (!pairp(expr)) {
			return xalCollectCallsLoop(rem, defMap, acc)
		} else {
			hd := alHead(expr)
			if (!symbolp(hd)) {
				return xalCollectCallsLoop(xalRevAppend(expr, rem), defMap, acc)
			} else if alEq(hd, alSym("quote")) {
				return xalCollectCallsLoop(rem, defMap, acc)
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
				pairp(alTail(expr))) {
				binds := alHead(alTail(expr))
				body := alTail(alTail(expr))
				stk1 := xalRevAppend(body, rem)
				stk2 := func() any { if alTruthy(xalProperListP(binds)) { return xalPushBindVals(binds, stk1) }; return stk1 }()
				return xalCollectCallsLoop(stk2, defMap, acc)
			} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
				pairp(alTail(expr)) &&
				pairp(alTail(alTail(expr)))) {
				return xalCollectCallsLoop(xalRevAppend(alTail(alTail(expr)), rem), defMap, acc)
			} else if (alEq(hd, alSym("lambda")) && pairp(alTail(expr)) && pairp(alTail(alTail(expr)))) {
				rest := alTail(alTail(expr))
				body := func() any {
					if (pairp(rest) &&
						alTruthy(xalArrowSymP(alHead(rest))) &&
						pairp(alTail(rest)) &&
						pairp(alTail(alTail(rest)))) {
						return alTail(alTail(rest))
					} else {
						return rest
					}
				}()
				return xalCollectCallsLoop(xalRevAppend(body, rem), defMap, acc)
			} else if alEq(hd, alSym("cond")) {
				return xalCollectCallsLoop(xalPushCondClauses(alTail(expr), rem), defMap, acc)
			} else if (alEq(hd, alSym("case")) && pairp(alTail(expr))) {
				scrut := alHead(alTail(expr))
				stk1 := xalPushCaseClauses(alTail(alTail(expr)), rem)
				return xalCollectCallsLoop(alCons(scrut, stk1), defMap, acc)
			} else if (alEq(hd, alSym("match")) && pairp(alTail(expr))) {
				scrut := alHead(alTail(expr))
				mr := xalPushMatchClauses(alTail(alTail(expr)), rem)
				stk1 := func() any { if alTruthy(alHead(mr)) { return alTail(mr) }; return xalPushCaseClauses(alTail(alTail(expr)), rem) }()
				return xalCollectCallsLoop(alCons(scrut, stk1), defMap, acc)
			} else {
				acc1 := func() any { if alHas(defMap, hd) { return xalAddUniq(hd, acc) }; return acc }()
				if alTruthy(xalProperListP(alTail(expr))) {
					return xalCollectCallsLoop(xalRevAppend(alTail(expr), rem), defMap, acc1)
				} else {
					return xalCollectCallsLoop(rem, defMap, acc1)
				}
			}
		}
	}
}

// Omit functions without callees so the SCC pass can skip terminal edges.
func xalBuildCallgraphLoop(defuns []any, defMap any, cg XalSymListUMap) XalSymListUMap {
	if (defuns == nil) {
		return cg
	} else {
		d := alHead(defuns)
		nm := alAt(d, 0)
		body := alAt(d, 2)
		callees := xalCollectCallsLoop(body, defMap, nil)
		return xalBuildCallgraphLoop(
			alTail(defuns),
			defMap,
			func() any { if (callees == nil) { return cg }; return alPut(cg, nm, callees) }(),
		)
	}
}

// Strips direct self-edges from the call graph to isolate cross-function dependencies.
func xalBuildNoselfCgLoop(defuns any, cg any, acc any) any {
	if (defuns == nil) {
		return acc
	} else {
		nm := alAt(alHead(defuns), 0)
		callees := xalRemoveSym(nm, alGet(cg, nm), nil)
		return xalBuildNoselfCgLoop(alTail(defuns), cg, alPut(acc, nm, callees))
	}
}

// Gabow's SCC walk keeps pending edge lists and symbol finish markers on
// the DFS stack. Active vertices retain their preorder until their component
// closes. Candidates contains the possible roots in descending preorder.
// Pops Gabow SCC root candidates with higher preorder numbers when a back-edge merges components.
func xalSccTrim(candidates any, preorder any) any {
	if (cdar(candidates) > preorder) {
		return xalSccTrim(alTail(candidates), preorder)
	} else {
		return candidates
	}
}

// Pops vertices of a multi-node strongly connected component and marks every member as mutually recursive.
func xalSccClose(active any, root any, seen any, cyclic any) any {
	fn := caar(active)
	rest := alTail(active)
	seen1 := alPut(seen, fn, alSym("done"))
	cyclic1 := alPut(cyclic, fn, alSym("mutual"))
	if alEq(fn, root) {
		return []any{rest, seen1, cyclic1}
	} else {
		return xalSccClose(rest, root, seen1, cyclic1)
	}
}

// Tail-recursive Gabow DFS pass over the call graph identifying self-recursive and mutually recursive fns.
func xalSccScan(stack any, cg any, seen any, active any, candidates any, preorder any, cyclic any) any {
	item := alHead(stack)
	rest := alTail(stack)
	if (stack == nil) {
		return alCons(seen, cyclic)
	} else if (item == nil) {
		return xalSccScan(rest, cg, seen, active, candidates, preorder, cyclic)
	} else if symbolp(item) {
		if (!(alEq(item, caar(candidates)))) {
			return xalSccScan(rest, cg, seen, active, candidates, preorder, cyclic)
		} else if alEq(item, caar(active)) {
			return xalSccScan(
				rest,
				cg,
				alPut(seen, item, alSym("done")),
				alTail(active),
				alTail(candidates),
				preorder,
				func() any { if alTruthy(member(item, alGet(cg, item))) { return alPut(cyclic, item, alSym("self")) }; return cyclic }(),
			)
		} else {
			closed := xalSccClose(active, item, seen, cyclic)
			return xalSccScan(
				rest,
				cg,
				alAt(closed, 1),
				alAt(closed, 0),
				alTail(candidates),
				preorder,
				alAt(closed, 2),
			)
		}
	} else {
		fn := alHead(item)
		pending := func() any { if (alTail(item) == nil) { return rest }; return alCons(alTail(item), rest) }()
		index := alGet(seen, fn)
		if numberp(index) {
			return xalSccScan(pending, cg, seen, active, xalSccTrim(candidates, index), preorder, cyclic)
		} else if (index == nil) {
			outgoing := alGet(cg, fn)
			if (outgoing == nil) {
				return xalSccScan(pending, cg, seen, active, candidates, preorder, cyclic)
			} else {
				entry := alCons(fn, preorder)
				return xalSccScan(
					alCons(outgoing, alCons(fn, pending)),
					cg,
					alPut(seen, fn, preorder),
					alCons(entry, active),
					alCons(entry, candidates),
					alWrap((preorder + 1)),
					cyclic,
				)
			}
		} else {
			return xalSccScan(pending, cg, seen, active, candidates, preorder, cyclic)
		}
	}
}

// A root whose callees are all leaves cannot be in a component with a cycle.
func xalSccNonterminalEdgeP(edges any, cg any) any {
	return alAnd(
		(!(edges == nil)),
		func() any {
			return alOr(alHas(cg, alHead(edges)), func() any { return xalSccNonterminalEdgeP(alTail(edges), cg) })
		},
	)
}

// Launches Gabow SCC scans from each unvisited function that has at least one non-leaf callee.
func xalFindCyclesLoop(defuns any, cg any, seen any, cyclic any) any {
	if (defuns == nil) {
		return cyclic
	} else {
		fn := alAt(alHead(defuns), 0)
		outgoing := alGet(cg, fn)
		if ((!(alHas(seen, fn))) && alTruthy(xalSccNonterminalEdgeP(outgoing, cg))) {
			entry := alCons(fn, 1)
			scan := xalSccScan([]any{outgoing, fn}, cg, alPut(seen, fn, 1), []any{entry}, []any{entry}, 2, cyclic)
			return xalFindCyclesLoop(alTail(defuns), cg, alHead(scan), alTail(scan))
		} else {
			return xalFindCyclesLoop(alTail(defuns), cg, seen, cyclic)
		}
	}
}

// Computes the map of all self-recursive and mutually recursive functions requiring termination fuel or wf.
func xalFindCycles(defuns any, cg any) any {
	return xalFindCyclesLoop(defuns, cg, map[any]any{}, map[any]any{})
}

// Reports whether any key in a list is present in a map.
func xalAnyInMapP[K any, V any](xs []K, m map[K]V) bool {
	if (xs == nil) {
		return nil
	} else if alHas(m, alHead(xs)) {
		return true
	} else {
		return xalAnyInMapP(alTail(xs), m)
	}
}

// Propagate needs-fuel backwards: f needs fuel if f is in cyc-map or calls any needs-fuel fn
func xalPropFuelPass(defuns any, cg any, nf any, chg any) any {
	if (defuns == nil) {
		return alCons(chg, nf)
	} else {
		nm := alAt(alHead(defuns), 0)
		if alHas(nf, nm) {
			return xalPropFuelPass(alTail(defuns), cg, nf, chg)
		} else if alTruthy(xalAnyInMapP(alGet(cg, nm), nf)) {
			return xalPropFuelPass(alTail(defuns), cg, alPut(nf, nm, true), true)
		} else {
			return xalPropFuelPass(alTail(defuns), cg, nf, chg)
		}
	}
}

// Iterates backwards fuel propagation to a fixed point (bounded by function count).
func xalPropFuelLoop(defuns any, cg any, nf any, lim any) any {
	if (lim <= 0) {
		return nf
	} else {
		res := xalPropFuelPass(defuns, cg, nf, nil)
		if (alHead(res) == nil) {
			return alTail(res)
		} else {
			return xalPropFuelLoop(defuns, cg, alTail(res), alWrap((lim - 1)))
		}
	}
}

// Partition defuns:
//  1) pure-nonfuel: not in nf (emitted in topological order, NO fuel arg)
//  2) mutual-fuel: in cyc-map OR (in nf and called by some mutual-fuel fn)
//  3) wrapper-fuel: in nf and not in mutual-fuel (emitted after mutual block)
// Propagates mutual-block membership to fuel-using callees invoked by functions already in the mutual block.
func xalMarkMutualPass(defuns any, cg any, mut any, nf any, chg any) any {
	if (defuns == nil) {
		return alCons(chg, mut)
	} else {
		nm := alAt(alHead(defuns), 0)
		if alHas(mut, nm) {
			callees := alGet(cg, nm)
			return xalMarkMutualCallees(callees, mut, nf, alTail(defuns), cg, chg)
		} else {
			return xalMarkMutualPass(alTail(defuns), cg, mut, nf, chg)
		}
	}
}

// Helper for xal-mark-mutual-pass scanning a single function's callee list for fuel-needing targets.
func xalMarkMutualCallees(callees any, mut any, nf any, restDefuns any, cg any, chg any) any {
	if (callees == nil) {
		return xalMarkMutualPass(restDefuns, cg, mut, nf, chg)
	} else {
		c := alHead(callees)
		if (alHas(nf, c) && (!(alHas(mut, c)))) {
			return xalMarkMutualCallees(alTail(callees), alPut(mut, c, true), nf, restDefuns, cg, true)
		} else {
			return xalMarkMutualCallees(alTail(callees), mut, nf, restDefuns, cg, chg)
		}
	}
}

// Computes the closure of functions that must be emitted inside Lean's `mutual ... end` block.
func xalMarkMutualLoop(defuns any, cg any, mut any, nf any, lim any) any {
	if (lim <= 0) {
		return mut
	} else {
		res := xalMarkMutualPass(defuns, cg, mut, nf, nil)
		if (alHead(res) == nil) {
			return alTail(res)
		} else {
			return xalMarkMutualLoop(defuns, cg, alTail(res), nf, alWrap((lim - 1)))
		}
	}
}

// Topological sort for acyclic subsets of defuns
// Checks whether all tracked dependencies of a function or type have already been emitted.
func xalDepsReadyP[K any, V any](deps []K, allowed map[K]V, emitted map[K]V) bool {
	if (deps == nil) {
		return true
	} else {
		d := alHead(deps)
		if (alHas(allowed, d) && (!(alHas(emitted, d)))) {
			return nil
		} else {
			return xalDepsReadyP(alTail(deps), allowed, emitted)
		}
	}
}

// Selects the first remaining function whose in-subset callees are already emitted, preserving source order.
func xalTopoPick(rem any, allowed any, emitted any, cg any, skipped any) any {
	if (rem == nil) {
		return alCons(nil, reverse(skipped))
	} else {
		d := alHead(rem)
		nm := alAt(d, 0)
		if alTruthy(xalDepsReadyP(alGet(cg, nm), allowed, emitted)) {
			return alCons(d, xalAppendFast(reverse(skipped), alTail(rem)))
		} else {
			return xalTopoPick(alTail(rem), allowed, emitted, cg, alCons(d, skipped))
		}
	}
}

// Repeatedly picks ready definitions to topologically sort an acyclic subset of functions.
func xalTopoSortLoop(rem any, allowed any, emitted any, cg any, acc any) any {
	if (rem == nil) {
		return reverse(acc)
	} else {
		d0 := alHead(rem)
		nm0 := alAt(d0, 0)
		if alTruthy(xalDepsReadyP(alGet(cg, nm0), allowed, emitted)) {
			return xalTopoSortLoop(alTail(rem), allowed, alPut(emitted, nm0, true), cg, alCons(d0, acc))
		} else {
			pick := xalTopoPick(alTail(rem), allowed, emitted, cg, []any{d0})
			if (alHead(pick) == nil) {
				return xalAppendFast(reverse(acc), rem)
			} else {
				d := alHead(pick)
				nm := alAt(d, 0)
				return xalTopoSortLoop(alTail(pick), allowed, alPut(emitted, nm, true), cg, alCons(d, acc))
			}
		}
	}
}

// Indexes the names of a defun subset into a fast membership map for topological sorting.
func xalBuildAllowedMap(defuns []any, m XalSymUSet) XalSymUSet {
	if (defuns == nil) {
		return m
	} else {
		return xalBuildAllowedMap(alTail(defuns), alPut(m, alAt(alHead(defuns), 0), true))
	}
}

// Emits an acyclic list of functions in callee-before-caller order required by Lean 4.
func xalTopoSort(defuns any, cg any) any {
	return xalTopoSortLoop(defuns, xalBuildAllowedMap(defuns, map[any]any{}), map[any]any{}, cg, nil)
}

// Type Declaration Validation (duplicate variant / type names) & Dependency Topo-Sort
// Rejects duplicate constructor names across `data` declarations to prevent ambiguous tag/pattern lowering.
func xalCheckDupVariantsInVs(tname any, vs any, seen any) any {
	if (vs == nil) {
		return alCons(true, seen)
	} else {
		vn := alAt(alHead(vs), 0)
		if alHas(seen, vn) {
			return alCons(nil, alCat("duplicate data variant '", alStr(vn), "' in data ", alStr(tname), " (already declared in ", alStr(alGet(seen, vn)), ")"))
		} else {
			return xalCheckDupVariantsInVs(tname, alTail(vs), alPut(seen, vn, tname))
		}
	}
}

// Validates that all struct/data type names and ADT constructor names are globally unique.
func xalCheckDupTdeclsLoop(tdecls any, seenTypes any, seenVariants any) any {
	if (tdecls == nil) {
		return alCons(true, nil)
	} else {
		td := alHead(tdecls)
		kind := alHead(td)
		rec := alTail(td)
		tname := alAt(rec, 0)
		if alHas(seenTypes, tname) {
			return alCons(nil, alCat("duplicate type declaration: ", alStr(tname)))
		} else {
			st2 := alPut(seenTypes, tname, true)
			if alEq(kind, alSym("data")) {
				return xalLetOk(
					(vr(xalCheckDupVariantsInVs(tname, alAt(rec, 1), seenVariants)))(),
					xalCheckDupTdeclsLoop(alTail(tdecls), st2, vr),
				)
			} else {
				return xalCheckDupTdeclsLoop(alTail(tdecls), st2, seenVariants)
			}
		}
	}
}

// Extracts the declared type name from a tagged `(struct . rec)` or `(data . rec)` declaration.
func xalTdeclName(td any) any {
	return alAt(alTail(td), 0)
}

// Maps every declared struct/data type name to t for type-dependency resolution.
func xalBuildTdeclNameMap(tdecls []any, m XalSymUSet) XalSymUSet {
	if (tdecls == nil) {
		return m
	} else {
		return xalBuildTdeclNameMap(alTail(tdecls), alPut(m, xalTdeclName(alHead(tdecls)), true))
	}
}

// Collects non-self references to user-declared types inside a single type expression.
func xalCollectTyDeps(ty any, selfName any, tmap any, acc any) any {
	if symbolp(ty) {
		if ((!(alEq(ty, selfName))) && alHas(tmap, ty)) {
			return xalAddUniq(ty, acc)
		} else {
			return acc
		}
	} else if (pairp(ty) && alTruthy(xalProperListP(ty))) {
		return xalCollectTylistDeps(ty, selfName, tmap, acc)
	} else {
		return acc
	}
}

// Collects user-type dependencies across a list of field or argument type expressions.
func xalCollectTylistDeps(tys any, selfName any, tmap any, acc any) any {
	if (tys == nil) {
		return acc
	} else {
		return xalCollectTylistDeps(
			alTail(tys),
			selfName,
			tmap,
			xalCollectTyDeps(alHead(tys), selfName, tmap, acc),
		)
	}
}

// Collects user-type dependencies referenced across all variants of a `data` declaration.
func xalCollectVariantsDeps(vs any, selfName any, tmap any, acc any) any {
	if (vs == nil) {
		return acc
	} else {
		return xalCollectVariantsDeps(
			alTail(vs),
			selfName,
			tmap,
			xalCollectTylistDeps(alAt(alHead(vs), 2), selfName, tmap, acc),
		)
	}
}

// Constructs the dependency graph among user-declared struct and data types for emission ordering.
func xalBuildTdeclDeps(tdecls []any, tmap XalSymSet, depmap XalSymListUMap) XalSymListUMap {
	if (tdecls == nil) {
		return depmap
	} else {
		td := alHead(tdecls)
		kind := alHead(td)
		rec := alTail(td)
		tn := alAt(rec, 0)
		deps := func() any { if alEq(kind, alSym("data")) { return xalCollectVariantsDeps(alAt(rec, 1), tn, tmap, nil) }; return xalCollectTylistDeps(alAt(rec, 2), tn, tmap, nil) }()
		return xalBuildTdeclDeps(alTail(tdecls), tmap, alPut(depmap, tn, deps))
	}
}

// Picks the next struct/data declaration whose referenced user types have already been emitted.
func xalTdeclTopoPick(rem any, allowed any, emitted any, depmap any, skipped any) any {
	if (rem == nil) {
		return alCons(nil, reverse(skipped))
	} else {
		td := alHead(rem)
		tn := xalTdeclName(td)
		if alTruthy(xalDepsReadyP(alGet(depmap, tn), allowed, emitted)) {
			return alCons(td, xalAppendFast(reverse(skipped), alTail(rem)))
		} else {
			return xalTdeclTopoPick(alTail(rem), allowed, emitted, depmap, alCons(td, skipped))
		}
	}
}

// Topologically sorts type declarations and fails closed on cyclic mutual type dependencies.
func xalTdeclTopoSortLoop(rem any, allowed any, emitted any, depmap any, acc any) any {
	if (rem == nil) {
		return alCons(true, reverse(acc))
	} else {
		pick := xalTdeclTopoPick(rem, allowed, emitted, depmap, nil)
		if (alHead(pick) == nil) {
			return alCons(nil, alCat("cyclic type dependency involving: ", alStr(xalTdeclName(alHead(rem)))))
		} else {
			td := alHead(pick)
			tn := xalTdeclName(td)
			return xalTdeclTopoSortLoop(alTail(pick), allowed, alPut(emitted, tn, true), depmap, alCons(td, acc))
		}
	}
}

// Orders struct and data declarations so Lean sees every referenced type before its dependents.
func xalTopoSortTdecls(tdecls any) any {
	tmap := xalBuildTdeclNameMap(tdecls, map[any]any{})
	depmap := xalBuildTdeclDeps(tdecls, tmap, map[any]any{})
	return xalTdeclTopoSortLoop(tdecls, tmap, map[any]any{}, depmap, nil)
}

// Pure-Int Expression Detector (for optional unboxed Int -> Int sibling emission)
// Returns the 61-bit fixnum wrap modulus 2^61 computed via bigints to avoid fixnum overflow.
func xalFxModConst() any {
	return ((1048576 * 1048576) * 2097152)
}

// Returns the signed 61-bit fixnum half-range 2^60.
func xalFxHalfConst() any {
	return ((1048576 * 1048576) * 1048576)
}

// Recognizes division and modulo operators that require nonzero divisors for total Int companions.
func xalDivOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("/"):
		return true
	case alSym("mod"):
		return true
	case alSym("fx/"):
		return true
	case alSym("fxmod"):
		return true
	default:
		return nil
	}
}

// Distinguishes fixnum division/modulo (whose divisor wraps mod 2^61) from unbounded division.
func xalFxDivOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fx/"):
		return true
	case alSym("fxmod"):
		return true
	default:
		return nil
	}
}

// Tests whether a literal divisor evaluates to zero (including multiples of 2^61 for fixnum ops).
func xalZeroLitP(expr any, isFx any) any {
	return alAnd(
		numberp(expr),
		func() any {
			return func() any { if alTruthy(isFx) { return (alMod(expr, xalFxModConst()) == 0) }; return (expr == 0) }()
		},
	)
}

// Confirms a divisor is a compile-time nonzero integer literal so unboxed Int lowering cannot divide by zero.
func xalNonzeroLitP(expr any, isFx any) any {
	return (numberp(expr) && (!(alTruthy(xalZeroLitP(expr, isFx)))))
}

// Recognizes integer arithmetic/bitwise operators that strictly accept two arguments.
func xalIntBinOnlyOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("/"):
		return true
	case alSym("mod"):
		return true
	case alSym("fx/"):
		return true
	case alSym("fxmod"):
		return true
	case alSym("fxand"):
		return true
	case alSym("fxor"):
		return true
	case alSym("fxxor"):
		return true
	case alSym("fxshl"):
		return true
	case alSym("fxshr"):
		return true
	default:
		return nil
	}
}

// Recognizes integer arithmetic and bitwise operators eligible for unboxed Lean `Int` companion emission.
func xalIntArithOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("+"):
		return true
	case alSym("-"):
		return true
	case alSym("*"):
		return true
	case alSym("/"):
		return true
	case alSym("mod"):
		return true
	case alSym("fx+"):
		return true
	case alSym("fx-"):
		return true
	case alSym("fx*"):
		return true
	case alSym("fx/"):
		return true
	case alSym("fxmod"):
		return true
	case alSym("fxand"):
		return true
	case alSym("fxor"):
		return true
	case alSym("fxxor"):
		return true
	case alSym("fxshl"):
		return true
	case alSym("fxshr"):
		return true
	default:
		return nil
	}
}

// Recognizes numeric comparison operators eligible as conditions inside unboxed `Int` expressions.
func xalIntCmpOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("<"):
		return true
	case alSym(">"):
		return true
	case alSym("<="):
		return true
	case alSym(">="):
		return true
	case alSym("="):
		return true
	case alSym("fx<"):
		return true
	case alSym("fx>"):
		return true
	case alSym("fx<="):
		return true
	case alSym("fx>="):
		return true
	case alSym("fx="):
		return true
	default:
		return nil
	}
}

// Checks whether an `if` test is a binary integer comparison over pure-Int subexpressions.
func xalPureIntCondP(expr any, vars any) any {
	return alAnd(
		pairp(expr),
		func() any {
			return alAnd(
				symbolp(alHead(expr)),
				func() any {
					return alAnd(
						xalIntCmpOpP(alHead(expr)),
						func() any {
							return alAnd(
								(xalProperListLen(expr) == 3),
								func() any {
									return alAnd(
										xalPureIntExprP(nth(1, expr), vars),
										func() any {
											return xalPureIntExprP(nth(2, expr), vars)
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

// Verifies that every argument expression in an integer operator call is pure-Int.
func xalPureIntArgsP(args any, vars any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xalPureIntExprP(alHead(args), vars)) {
		return xalPureIntArgsP(alTail(args), vars)
	} else {
		return nil
	}
}

// Checks that all let/let* bindings in a pure-Int function have integer-compatible types and values.
func xalPureIntBindsP(binds any, vars any, seqP any) any {
	if (binds == nil) {
		return alCons(true, vars)
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xalProperListLen(b) == 2)) { return xalLetLhsParts(alHead(b)) }; return nil }()
		if ((!(lp == nil)) &&
			((alAt(lp, 1) == nil) || alEq(xalScalarKind(alAt(lp, 2)), alSym("int"))) &&
			alTruthy(xalPureIntExprP(alHead(alTail(b)), vars))) {
			return xalPureIntBindsP(
				alTail(binds),
				func() any { if alTruthy(seqP) { return alCons(alAt(lp, 0), vars) }; return vars }(),
				seqP,
			)
		} else {
			return alCons(nil, nil)
		}
	}
}

// Extracts bound variable names from a let binding list to extend the pure-Int variable environment.
func xalBindNames(binds any, acc any) any {
	if (binds == nil) {
		return acc
	} else {
		b := alHead(binds)
		vsym := func() any { if pairp(b) { return xalLetLhsSym(alHead(b)) }; return nil }()
		return xalBindNames(
			alTail(binds),
			func() any { if (vsym == nil) { return acc }; return alCons(vsym, acc) }(),
		)
	}
}

// Decides whether an expression stays strictly within total unboxed `Int` arithmetic for companion emission.
func xalPureIntExprP(expr any, vars any) any {
	if numberp(expr) {
		return true
	} else if symbolp(expr) {
		return (!(member(expr, vars) == nil))
	} else if (!pairp(expr)) {
		return nil
	} else if (!symbolp(alHead(expr))) {
		return nil
	} else if (!alTruthy(xalProperListP(expr))) {
		return nil
	} else {
		hd := alHead(expr)
		len_2 := xalProperListLen(expr)
		if alTruthy(xalDivOpP(hd)) {
			return alAnd(
				(len_2 == 3),
				func() any {
					return alAnd(
						xalNonzeroLitP(nth(2, expr), xalFxDivOpP(hd)),
						func() any {
							return xalPureIntExprP(nth(1, expr), vars)
						},
					)
				},
			)
		} else if alTruthy(xalIntBinOnlyOpP(hd)) {
			return alAnd((len_2 == 3), func() any { return xalPureIntArgsP(alTail(expr), vars) })
		} else if alTruthy(xalIntArithOpP(hd)) {
			return alAnd((len_2 >= 2), func() any { return xalPureIntArgsP(alTail(expr), vars) })
		} else if (alEq(hd, alSym("if")) && (len_2 == 4)) {
			return alAnd(
				xalPureIntCondP(nth(1, expr), vars),
				func() any {
					return alAnd(
						xalPureIntExprP(nth(2, expr), vars),
						func() any {
							return xalPureIntExprP(nth(3, expr), vars)
						},
					)
				},
			)
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) &&
			(len_2 == 3) &&
			alTruthy(xalProperListP(alHead(alTail(expr))))) {
			return alAnd(
				xalLetBindsNoDupP(alHead(alTail(expr)), map[any]any{}),
				func() any {
					return func() any {
						rb := xalPureIntBindsP(alHead(alTail(expr)), vars, nil)
						return alAnd(
							alHead(rb),
							func() any {
								return xalPureIntExprP(nth(2, expr), xalBindNames(alHead(alTail(expr)), vars))
							},
						)
					}()
				},
			)
		} else if (alEq(hd, alSym("let*")) && (len_2 == 3) && alTruthy(xalProperListP(alHead(alTail(expr))))) {
			rb := xalPureIntBindsP(alHead(alTail(expr)), vars, true)
			return alAnd(alHead(rb), func() any { return xalPureIntExprP(nth(2, expr), alTail(rb)) })
		} else {
			return nil
		}
	}
}

// Tests whether a function has a single-expression pure-Int body eligible for an unboxed `_int` sibling.
func xalDefunPureIntP(d any) any {
	params := alAt(d, 1)
	body := alAt(d, 2)
	return alAnd(
		(xalProperListLen(body) == 1),
		func() any {
			return xalPureIntExprP(alHead(body), params)
		},
	)
}

// Identifies Lean 4 reserved words, tactics, and kernel axioms that must be suffixed when sanitizing names.
func xalLeanKeywordP(s any) any {
	n := alLen(s)
	if ((n < 2) || (n > 13)) {
		return nil
	} else {
		__xar_case_k := alAt(s, 0)
		switch __xar_case_k {
		case 97:
			return (alEqual(s, "abbrev") ||
				alEqual(s, "axiom") ||
				alEqual(s, "at") ||
				alEqual(s, "as") ||
				alEqual(s, "admit"))
		case 98:
			return alEqual(s, "by")
		case 99:
			return (alEqual(s, "class") || alEqual(s, "calc") || alEqual(s, "casesOn"))
		case 100:
			return (alEqual(s, "def") || alEqual(s, "do") || alEqual(s, "deriving"))
		case 101:
			return (alEqual(s, "end") ||
				alEqual(s, "else") ||
				alEqual(s, "example") ||
				alEqual(s, "extends") ||
				alEqual(s, "exists") ||
				alEqual(s, "export"))
		case 102:
			return (alEqual(s, "fun") ||
				alEqual(s, "for") ||
				alEqual(s, "from") ||
				alEqual(s, "fuel") ||
				alEqual(s, "false") ||
				alEqual(s, "forall"))
		case 104:
			return (alEqual(s, "have") || alEqual(s, "hiding"))
		case 105:
			return (alEqual(s, "if") ||
				alEqual(s, "in") ||
				alEqual(s, "import") ||
				alEqual(s, "inductive") ||
				alEqual(s, "instance") ||
				alEqual(s, "is"))
		case 108:
			return (alEqual(s, "let") || alEqual(s, "lemma"))
		case 109:
			return (alEqual(s, "match") || alEqual(s, "mutual") || alEqual(s, "macro"))
		case 110:
			return (alEqual(s, "namespace") || alEqual(s, "noncomputable") || alEqual(s, "noConfusion"))
		case 111:
			return (alEqual(s, "open") || alEqual(s, "opaque") || alEqual(s, "of"))
		case 112:
			return (alEqual(s, "partial") ||
				alEqual(s, "private") ||
				alEqual(s, "protected") ||
				alEqual(s, "prop"))
		case 114:
			return (alEqual(s, "return") || alEqual(s, "rec") || alEqual(s, "renaming"))
		case 115:
			return (alEqual(s, "structure") ||
				alEqual(s, "section") ||
				alEqual(s, "show") ||
				alEqual(s, "syntax") ||
				alEqual(s, "set_option") ||
				alEqual(s, "sorry") ||
				alEqual(s, "sorryAx"))
		case 116:
			return (alEqual(s, "then") ||
				alEqual(s, "theorem") ||
				alEqual(s, "try") ||
				alEqual(s, "true") ||
				alEqual(s, "type") ||
				alEqual(s, "to"))
		case 117:
			return (alEqual(s, "universe") || alEqual(s, "using"))
		case 118:
			return alEqual(s, "variable")
		case 119:
			return (alEqual(s, "with") || alEqual(s, "where"))
		default:
			return nil
		}
	}
}

// Checks whether a byte is an ASCII alphanumeric or underscore allowed directly in Lean identifiers.
func xalIsIdentChar(c any) any {
	return (((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90)) || ((c >= 48) && (c <= 57)) || (c == 95))
}

// Translates Alien punctuation characters (`-`, `?`, `!`, `+`, etc.) into readable Lean identifier fragments.
func xalSanChar(c any) any {
	if (c == 45) {
		return "_"
	} else if (c == 46) {
		return "_"
	} else if (c == 47) {
		return "_"
	} else if (c == 63) {
		return "_p"
	} else if (c == 33) {
		return "_bang"
	} else if (c == 43) {
		return "_plus"
	} else if (c == 42) {
		return "_star"
	} else if (c == 61) {
		return "_eq"
	} else if (c == 60) {
		return "_lt"
	} else if (c == 62) {
		return "_gt"
	} else {
		return alCat("_c", alStr(c), "_")
	}
}

// Sanitizes each byte of a symbol name into a Lean-safe identifier string.
func xalSanLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (start == 0)) {
			return s
		} else {
			acc1 := func() any { if (start < n) { return alCons(alSub(s, start, n), acc) }; return acc }()
			return bytesConcat(reverse(acc1))
		}
	} else {
		c := alAt(s, i)
		if alTruthy(xalIsIdentChar(c)) {
			return xalSanLoop(s, alWrap((i + 1)), n, start, acc)
		} else {
			acc1 := func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }()
			return xalSanLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xalSanChar(c), acc1))
		}
	}
}

// Maps an Alien top-level or type symbol to a Lean 4 identifier while avoiding keywords and reserved prefixes.
func xalLeanIdent(sym any) any {
	raw := func() any { if symbolp(sym) { return alStr(sym) }; return sym }()
	san := xalSanLoop(raw, 0, alLen(raw), 0, nil)
	san1 := func() any { if (alLen(san) == 0) { return "v_empty" }; return san }()
	c0 := alAt(san1, 0)
	san2 := func() any { if ((c0 >= 48) && (c0 <= 57)) { return alCat("v_", san1) }; return san1 }()
	san3 := func() any {
		if (alAt(san2, 0) == 95) {
			if (alTruthy(xalStrStartsWithP(san2, "__xal_")) ||
				alTruthy(xalStrStartsWithP(san2, "_xa_result")) ||
				alTruthy(xalStrStartsWithP(san2, "_h_req")) ||
				alEqual(san2, "_h") ||
				alEqual(san2, "_")) {
				return alCat("u", san2)
			} else {
				return san2
			}
		} else {
			return san2
		}
	}()
	if alTruthy(xalLeanKeywordP(san3)) {
		return alCat(san3, "_v")
	} else {
		return san3
	}
}

// Encode lexical identifiers injectively in a namespace reserved by
// xal-lean-ident. A local cannot capture a different local or an emitted helper.
func xalVarEncodeLoop(raw any, i any, n any, start any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (start == 0)) {
			return raw
		} else {
			acc1 := func() any { if (start < n) { return alCons(alSub(raw, start, n), acc) }; return acc }()
			return bytesConcat(reverse(acc1))
		}
	} else {
		byte_2 := alAt(raw, i)
		if (alTruthy(xalIsIdentChar(byte_2)) && (!(byte_2 == 95))) {
			return xalVarEncodeLoop(raw, alWrap((i + 1)), n, start, acc)
		} else {
			acc1 := func() any { if (i > start) { return alCons(alSub(raw, start, i), acc) }; return acc }()
			return xalVarEncodeLoop(
				raw,
				alWrap((i + 1)),
				n,
				alWrap((i + 1)),
				alCons(alCat("_", alStr(byte_2), "_"), acc1),
			)
		}
	}
}

// Encodes a local variable name injectively into the `__xal_var_` namespace so locals cannot clash or shadow helpers.
func xalLeanVar(sym any) any {
	raw := alStr(sym)
	return alCat("__xal_var_", xalVarEncodeLoop(raw, 0, alLen(raw), 0, nil))
}

// Escapes quotes, backslashes, and control characters for Lean 4 string literals.
func xalEscLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		if ((acc == nil) && (start == 0)) {
			return s
		} else {
			acc1 := func() any { if (start < n) { return alCons(alSub(s, start, n), acc) }; return acc }()
			return bytesConcat(reverse(acc1))
		}
	} else {
		c := alAt(s, i)
		esc := func() any {
			__xar_case_k := c
			switch __xar_case_k {
			case 34:
				return "\\\""
			case 92:
				return "\\\\"
			case 10:
				return "\\n"
			case 13:
				return "\\r"
			case 9:
				return "\\t"
			default:
				return nil
			}
		}()
		if (esc == nil) {
			return xalEscLoop(s, alWrap((i + 1)), n, start, acc)
		} else {
			acc1 := func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }()
			return xalEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(esc, acc1))
		}
	}
}

// Wraps an Alien string in escaped double quotes for Lean 4 source emission.
func xalLeanStr(s any) any {
	return alCat("\"", xalEscLoop(s, 0, alLen(s), 0, nil), "\"")
}

// Injective model tag of a data variant: the length-prefixed type name fixes the type/variant boundary, so
// (data a_b (c)) and (data a (b_c)) get distinct tags (__data_3:a_b:c vs __data_1:a:b_c).  Only this prefix ever
// starts a tag; every other AVal.err message is a short fixed word (type, div0, not-fixnum, ...).
func xalDataTag(ty any, variant any) any {
	return alCat("__data_", alStr(alLen(alStr(ty))), ":", alStr(ty), ":", alStr(variant))
}

// Formats a Lean 4 integer literal, parenthesizing negative numbers to prevent application precedence bugs.
func xalLeanInt(n any) any {
	if (n < 0) {
		return alCat("(", alStr(n), ")")
	} else {
		return alStr(n)
	}
}

// Lists wildcard patterns for every `AVal` constructor to auto-generate off-diagonal `decAVal` branches.
func xalAvalCtorPats() any {
	return []any{
		".nil",
		".int _",
		".float _",
		".str _",
		".sym _",
		".pair _ _",
		".vec _",
		".rawStruct _ _ _",
		".i64vec _",
		".f64vec _",
		".f32vec _",
		".i32vec _",
		".u8vec _",
		".map _",
		".err _",
	}
}

// Prebuild the two fixed fragments of each disequality clause, sharing them across the matrix.
func xalDecavalFragments(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return xalDecavalFragments(
			alTail(ps),
			alCons(alCons(alCat("  | ", p, ", "), alCat(p, " => isFalse (by intro h; cases h)\n")), acc),
		)
	}
}

// Emit the off-diagonal clauses in constructor order, omitting the shared diagonal entry.
func xalDecavalOffdiagInner(p1 any, all any, acc any) any {
	if (all == nil) {
		return acc
	} else {
		p2 := alHead(all)
		return xalDecavalOffdiagInner(
			p1,
			alTail(all),
			func() any { if alEq(p1, p2) { return acc }; return alCons(alTail(p2), alCons(alHead(p1), acc)) }(),
		)
	}
}

// Assemble the complete matrix in one final join to keep Lean branch order stable.
func xalDecavalOffdiagLoop(ps any, all any, acc any) any {
	if (ps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalDecavalOffdiagLoop(alTail(ps), all, xalDecavalOffdiagInner(alHead(ps), all, acc))
	}
}

// Generate every distinct constructor case so `DecidableEq AVal` needs no overlapping catch-all.
func xalEmitDecavalOffdiag() any {
	ps := xalDecavalFragments(xalAvalCtorPats(), nil)
	return xalDecavalOffdiagLoop(ps, ps, nil)
}

// Emits the shared Lean 4 core prelude body (AVal, decidable equality, runtime helpers, and map lemmas) with zero sorry.
func xalEmitPreludeBody() any {
	return bytesConcat(
		[]any{
			"set_option linter.unusedVariables false\n\n",
			"inductive AVal where\n",
			"  | nil : AVal\n",
			"  | int : Int -> AVal\n",
			"  | float : UInt64 -> AVal\n",
			"  | str : String -> AVal\n",
			"  | sym : String -> AVal\n",
			"  | pair : AVal -> AVal -> AVal\n",
			"  | vec : List AVal -> AVal\n",
			"  | rawStruct : Nat -> String -> List AVal -> AVal\n",
			"  | i64vec : List Int -> AVal\n",
			"  | f64vec : List UInt64 -> AVal\n",
			"  | f32vec : List UInt32 -> AVal\n",
			"  | i32vec : List Int -> AVal\n",
			"  | u8vec : List Int -> AVal\n",
			"  | map : List (AVal × AVal) -> AVal\n",
			"  | err : String -> AVal\n",
			"  deriving Repr, BEq\n\n",
			"mutual\n",
			"def decAVal : (a b : AVal) -> Decidable (a = b)\n",
			"  | .nil, .nil => isTrue rfl\n",
			"  | .int a, .int b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .float a, .float b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .str a, .str b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .sym a, .sym b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .pair a1 a2, .pair b1 b2 =>\n",
			"    match decAVal a1 b1, decAVal a2 b2 with\n",
			"    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
			"    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
			"    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
			"  | .vec xs, .vec ys =>\n",
			"    match decAValList xs ys with\n",
			"    | isTrue h => isTrue (by subst h; rfl)\n",
			"    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .rawStruct k1 t1 xs, .rawStruct k2 t2 ys =>\n",
			"    if hk : k1 = k2 then\n",
			"      if ht : t1 = t2 then\n",
			"        match decAValList xs ys with\n",
			"        | isTrue h => isTrue (by subst hk; subst ht; subst h; rfl)\n",
			"        | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
			"      else isFalse (by intro he; cases he; exact ht rfl)\n",
			"    else isFalse (by intro he; cases he; exact hk rfl)\n",
			"  | .i64vec xs, .i64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .f64vec xs, .f64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .f32vec xs, .f32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .i32vec xs, .i32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .u8vec xs, .u8vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .map xs, .map ys =>\n",
			"    match decAValPairs xs ys with\n",
			"    | isTrue h => isTrue (by subst h; rfl)\n",
			"    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
			"  | .err a, .err b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
			xalEmitDecavalOffdiag(),
			"def decAValList : (xs ys : List AVal) -> Decidable (xs = ys)\n",
			"  | [], [] => isTrue rfl\n",
			"  | x :: xs, y :: ys =>\n",
			"    match decAVal x y, decAValList xs ys with\n",
			"    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
			"    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
			"    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
			"  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
			"def decAValPairs : (xs ys : List (AVal × AVal)) -> Decidable (xs = ys)\n",
			"  | [], [] => isTrue rfl\n",
			"  | (k1, v1) :: xs, (k2, v2) :: ys =>\n",
			"    match decAVal k1 k2, decAVal v1 v2, decAValPairs xs ys with\n",
			"    | isTrue hk, isTrue hv, isTrue hr => isTrue (by subst hk; subst hv; subst hr; rfl)\n",
			"    | isFalse hk, _, _ => isFalse (by intro he; cases he; exact hk rfl)\n",
			"    | _, isFalse hv, _ => isFalse (by intro he; cases he; exact hv rfl)\n",
			"    | _, _, isFalse hr => isFalse (by intro he; cases he; exact hr rfl)\n",
			"  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
			"end\n\n",
			"instance : DecidableEq AVal := decAVal\n\n",
			"instance : Inhabited AVal := ⟨AVal.nil⟩\n",
			"-- Kernel-opaque marker for results the model cannot represent faithfully (e.g. the runtime returns a\n",
			"-- byte string that is not valid UTF-8, or prints a float). The kernel cannot unfold it, so no theorem\n",
			"-- can depend on its value. NOTE: compiled #eval yields the Inhabited default (nil) for it -- never treat\n",
			"-- an #eval of an expression that reaches aUnmodelled as the program's value.\n",
			"opaque aUnmodelled (tag : String) (v : AVal) : AVal\n\n",
			"-- Typed-model result of + - * / mod over two UNVALIDATED ints (ADT payloads, container elements, generic\n",
			"-- fields): float op float does not trap at runtime (1.5 - 1.5 = 0.0, which no literal 0 matches), so no integer\n",
			"-- identity may hold. Built on the kernel-opaque aUnmodelled, the kernel cannot evaluate it.\n",
			"def aUtdInt (op : String) (a b : Int) : Int :=\n",
			"  match aUnmodelled op (AVal.pair (AVal.int a) (AVal.int b)) with\n",
			"  | AVal.int n => n\n",
			"  | _ => 0\n\n",
			"abbrev aTrue : AVal := AVal.sym \"t\"\n",
			"@[simp] def aBool (b : Bool) : AVal := if b then aTrue else AVal.nil\n",
			"@[simp] def aTruth : AVal -> Bool | AVal.nil => false | _ => true\n",
			"@[simp] def aIsErr : AVal -> Bool | AVal.err _ => true | _ => false\n",
			"@[simp] theorem aTruth_aBool (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl\n\n",
			"@[simp] def aAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a + b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a + Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
			"@[simp] def aSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a - b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a - Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
			"@[simp] def aMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a * b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a * Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
			"@[simp] def aDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fdiv a b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a / Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
			"@[simp] def aMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fmod a b) | _, _ => AVal.err \"type\"\n",
			"abbrev aFxModVal : Int := 2305843009213693952\n",
			"abbrev aFxHalf   : Int := 1152921504606846976\n",
			"@[simp] def aIsFix (n : Int) : Bool := decide (n >= -aFxHalf ∧ n < aFxHalf)\n",
			"@[simp] def aFxWrap (n : Int) : Int :=\n",
			"  let m := Int.emod n aFxModVal\n",
			"  if m >= aFxHalf then m - aFxModVal else m\n",
			"@[simp] def aFxAddInt (a b : Int) : Int := aFxWrap (aFxWrap a + aFxWrap b)\n",
			"@[simp] def aFxSubInt (a b : Int) : Int := aFxWrap (aFxWrap a - aFxWrap b)\n",
			"@[simp] def aFxMulInt (a b : Int) : Int := aFxWrap (aFxWrap a * aFxWrap b)\n",
			"@[simp] def aFxDivInt (a b : Int) : Int :=\n",
			"  let b' := aFxWrap b\n",
			"  if b' == 0 then 0 else aFxWrap (Int.fdiv (aFxWrap a) b')\n",
			"@[simp] def aFxModInt (a b : Int) : Int :=\n",
			"  let b' := aFxWrap b\n",
			"  if b' == 0 then 0 else aFxWrap (Int.fmod (aFxWrap a) b')\n",
			"@[simp] def aFxAndInt (a b : Int) : Int :=\n",
			"  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat &&& (Int.emod b aFxModVal).toNat))\n",
			"@[simp] def aFxOrInt (a b : Int) : Int :=\n",
			"  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ||| (Int.emod b aFxModVal).toNat))\n",
			"@[simp] def aFxXorInt (a b : Int) : Int :=\n",
			"  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat))\n",
			"@[simp] def aFxShlInt (a b : Int) : Int :=\n",
			"  let s := (Int.emod (aFxWrap b) 64).toNat\n",
			"  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat <<< s))\n",
			"@[simp] def aFxShrInt (a b : Int) : Int :=\n",
			"  let s := (Int.emod (aFxWrap b) 64).toNat\n",
			"  aFxWrap (Int.fdiv (aFxWrap a) ((2 : Int) ^ s))\n",
			"@[simp] def aFxAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAddInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxSubInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxMulInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fdiv a b)) | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fmod a b)) | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxAnd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAndInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxOr  : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxOrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxXor : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxXorInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxShl : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShlInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxShr : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxShlLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShlInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxShrLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShrInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a < b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a < Float.ofBits b) | _, _ => AVal.err \"type\"\n",
			"@[simp] def aGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a > b)) | AVal.float a, AVal.float b => aBool (Float.ofBits b < Float.ofBits a) | _, _ => AVal.err \"type\"\n",
			"@[simp] def aLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a <= b)) | _, _ => AVal.err \"type\"\n",
			"@[simp] def aGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a >= b)) | _, _ => AVal.err \"type\"\n",
			"@[simp] def aNumEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a = b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a == Float.ofBits b) | _, _ => AVal.err \"type\"\n",
			"@[simp] def aFxLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a < b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a > b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a <= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a >= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aFxEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
			"@[simp] def aEq : AVal -> AVal -> AVal\n",
			"  | AVal.nil, AVal.nil => aTrue\n",
			"  | AVal.sym a, AVal.sym b => aBool (decide (a = b))\n",
			"  | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else if aIsFix a || aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
			"  | AVal.nil, _ | _, AVal.nil | AVal.sym _, _ | _, AVal.sym _ => AVal.nil\n",
			"  | AVal.int a, _ => if aIsFix a then AVal.nil else AVal.err \"eq-bigint\"\n",
			"  | _, AVal.int b => if aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
			"  | _, _ => AVal.err \"eq-heap\"\n",
			"@[simp] def aPairListAny (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
			"  | [] => false\n",
			"  | hd :: tl => p hd || aPairListAny p tl\n",
			"@[simp] def aPairListAll (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
			"  | [] => true\n",
			"  | hd :: tl => p hd && aPairListAll p tl\n",
			"@[simp] def aF64ListEq : List UInt64 -> List UInt64 -> Bool\n",
			"  | [], [] => true\n",
			"  | x :: xs, y :: ys => (Float.ofBits x == Float.ofBits y) && aF64ListEq xs ys\n",
			"  | _, _ => false\n",
			"@[simp] def aF32ListEq : List UInt32 -> List UInt32 -> Bool\n",
			"  | [], [] => true\n",
			"  | x :: xs, y :: ys => ((Float32.ofBits x).toFloat == (Float32.ofBits y).toFloat) && aF32ListEq xs ys\n",
			"  | _, _ => false\n",
			"mutual\n",
			"@[simp] def aValEq : AVal -> AVal -> Bool\n",
			"  | .nil, .nil => true\n",
			"  | .int a, .int b => decide (a = b)\n",
			"  | .float a, .float b => Float.ofBits a == Float.ofBits b\n",
			"  | .str a, .str b => decide (a = b)\n",
			"  | .sym a, .sym b => decide (a = b)\n",
			"  | .pair a1 a2, .pair b1 b2 => aValEq a1 b1 && aValEq a2 b2\n",
			"  | .vec xs, .vec ys => aValListEq xs ys\n",
			"  | .rawStruct k1 t1 xs, .rawStruct k2 t2 ys => decide (k1 = k2 ∧ t1 = t2) && aValListEq xs ys\n",
			"  | .rawStruct _ t xs, .vec (.sym t' :: ys) => decide (t = t') && aValListEq xs ys\n",
			"  | .vec (.sym t' :: xs), .rawStruct _ t ys => decide (t' = t) && aValListEq xs ys\n",
			"  | .i64vec xs, .i64vec ys => decide (xs = ys)\n",
			"  | .f64vec xs, .f64vec ys => aF64ListEq xs ys\n",
			"  | .f32vec xs, .f32vec ys => aF32ListEq xs ys\n",
			"  | .i32vec xs, .i32vec ys => decide (xs = ys)\n",
			"  | .u8vec xs, .u8vec ys => decide (xs = ys)\n",
			"  | .map xs, .map ys => aMapFwdEq xs ys && aPairListAll (fun q => aMapMemEq xs q.1 q.2) ys\n",
			"  | .err a, .err b => decide (a = b)\n",
			"  | _, _ => false\n",
			"@[simp] def aValListEq : List AVal -> List AVal -> Bool\n",
			"  | [], [] => true\n",
			"  | x :: xs, y :: ys => aValEq x y && aValListEq xs ys\n",
			"  | _, _ => false\n",
			"@[simp] def aMapFwdEq : List (AVal × AVal) -> List (AVal × AVal) -> Bool\n",
			"  | [], _ => true\n",
			"  | (k, v) :: rest, ys => aPairListAny (fun q => aValEq k q.1 && aValEq v q.2) ys && aMapFwdEq rest ys\n",
			"@[simp] def aMapMemEq : List (AVal × AVal) -> AVal -> AVal -> Bool\n",
			"  | [], _, _ => false\n",
			"  | (k, v) :: rest, k', v' => (aValEq k k' && aValEq v v') || aMapMemEq rest k' v'\n",
			"end\n",
			"@[simp] def aF64IsNaN (b : UInt64) : Bool :=\n",
			"  ((b &&& (0x7FF0000000000000 : UInt64)) == (0x7FF0000000000000 : UInt64)) &&\n",
			"  ((b &&& (0x000FFFFFFFFFFFFF : UInt64)) != (0 : UInt64))\n",
			"@[simp] def aF32IsNaN (b : UInt32) : Bool :=\n",
			"  ((b &&& (0x7F800000 : UInt32)) == (0x7F800000 : UInt32)) &&\n",
			"  ((b &&& (0x007FFFFF : UInt32)) != (0 : UInt32))\n",
			"@[simp] def aF64ListHasNaN : List UInt64 -> Bool\n",
			"  | [] => false\n",
			"  | x :: xs => aF64IsNaN x || aF64ListHasNaN xs\n",
			"@[simp] def aF32ListHasNaN : List UInt32 -> Bool\n",
			"  | [] => false\n",
			"  | x :: xs => aF32IsNaN x || aF32ListHasNaN xs\n",
			"mutual\n",
			"@[simp] def aHasNaN : AVal -> Bool\n",
			"  | .float b => aF64IsNaN b\n",
			"  | .f64vec xs => aF64ListHasNaN xs\n",
			"  | .f32vec xs => aF32ListHasNaN xs\n",
			"  | .pair a b => aHasNaN a || aHasNaN b\n",
			"  | .vec xs => aHasNaNList xs\n",
			"  | .rawStruct _ _ xs => aHasNaNList xs\n",
			"  | .map xs => aHasNaNPairs xs\n",
			"  | _ => false\n",
			"@[simp] def aHasNaNList : List AVal -> Bool\n",
			"  | [] => false\n",
			"  | x :: xs => aHasNaN x || aHasNaNList xs\n",
			"@[simp] def aHasNaNPairs : List (AVal × AVal) -> Bool\n",
			"  | [] => false\n",
			"  | (k, v) :: xs => aHasNaN k || aHasNaN v || aHasNaNPairs xs\n",
			"end\n",
			"@[simp] def aIsDataTagStr (s : String) : Bool :=\n",
			"  match s.toList with\n",
			"  | '_' :: '_' :: 'd' :: 'a' :: 't' :: 'a' :: '_' :: _ => true\n",
			"  | _ => false\n",
			"mutual\n",
			"@[simp] def aHasDataTagIntCmp : AVal -> AVal -> Bool\n",
			"  | .err s, .int _ => aIsDataTagStr s\n",
			"  | .int _, .err s => aIsDataTagStr s\n",
			"  | .pair a1 a2, .pair b1 b2 => aHasDataTagIntCmp a1 b1 || aHasDataTagIntCmp a2 b2\n",
			"  | .vec xs, .vec ys => decide (xs.length = ys.length) && aHasDataTagIntCmpList xs ys\n",
			"  | .rawStruct _ t xs, .vec (.sym t' :: ys) => decide (t = t' ∧ xs.length = ys.length) && aHasDataTagIntCmpList xs ys\n",
			"  | .vec (.sym t' :: xs), .rawStruct _ t ys => decide (t' = t ∧ xs.length = ys.length) && aHasDataTagIntCmpList xs ys\n",
			"  | .rawStruct k1 t1 xs, .rawStruct k2 t2 ys => decide (k1 = k2 ∧ t1 = t2 ∧ xs.length = ys.length) && aHasDataTagIntCmpList xs ys\n",
			"  | .map xs, .map ys => aHasDataTagIntCmpMap xs ys\n",
			"  | _, _ => false\n",
			"@[simp] def aHasDataTagIntCmpList : List AVal -> List AVal -> Bool\n",
			"  | [], [] => false\n",
			"  | x :: xs, y :: ys => aHasDataTagIntCmp x y || aHasDataTagIntCmpList xs ys\n",
			"  | _, _ => false\n",
			"@[simp] def aHasDataTagIntCmpMap : List (AVal × AVal) -> List (AVal × AVal) -> Bool\n",
			"  | [], _ => false\n",
			"  | (k, v) :: rest, ys => aPairListAny (fun q => aHasDataTagIntCmp k q.1 || aHasDataTagIntCmp v q.2) ys || aHasDataTagIntCmpMap rest ys\n",
			"end\n",
			"@[simp] def aEqual (a b : AVal) : AVal :=\n",
			"  if aHasNaN a || aHasNaN b then aUnmodelled \"equal-nan\" (AVal.pair a b)\n",
			"  else if aHasDataTagIntCmp a b then aUnmodelled \"equal-data-tag\" (AVal.pair a b)\n",
			"  else aBool (aValEq a b)\n",
			"@[simp] def aCaseHit (sc : AVal) : List AVal -> AVal\n",
			"  | [] => AVal.nil\n",
			"  | k :: rest =>\n",
			"    if aHasNaN sc || aHasNaN k || aHasDataTagIntCmp sc k then aUnmodelled \"case-opaque\" (AVal.pair sc k)\n",
			"    else if aValEq sc k then aTrue\n",
			"    else aCaseHit sc rest\n",
			"@[simp] def aPatEq (a b : AVal) : Option Bool :=\n",
			"  if aHasNaN a || aHasNaN b || aHasDataTagIntCmp a b then none else some (aValEq a b)\n",
			"@[simp] def aPatAnd : Option Bool -> Option Bool -> Option Bool\n",
			"  | some false, _ => some false\n",
			"  | some true, b => b\n",
			"  | none, some false => some false\n",
			"  | none, _ => none\n",
			"@[simp] def aPatOr : Option Bool -> Option Bool -> Option Bool\n",
			"  | some true, _ => some true\n",
			"  | some false, b => b\n",
			"  | none, _ => none\n",
			"-- Selects a `match` arm from its pattern test: a decided test picks the arm or the fallthrough outright, while\n",
			"-- an undecidable (none) test yields the kernel-opaque marker u, so BOTH the arm body and the fallthrough stay\n",
			"-- live under `if aTruth ...` and neither side's free variables can be discarded by the model.\n",
			"@[simp] def aPatTake : Option Bool -> AVal -> AVal\n",
			"  | some true, _ => aTrue\n",
			"  | some false, _ => AVal.nil\n",
			"  | none, u => u\n\n",
			"@[simp] def aCons (h t : AVal) : AVal := AVal.pair h t\n",
			"@[simp] def aCar : AVal -> AVal | AVal.pair h _ => h | _ => AVal.nil\n",
			"@[simp] def aListHeadOr : AVal -> AVal -> AVal | AVal.pair h _, _ => h | AVal.nil, d => d | _, _ => AVal.err \"list-head-or\"\n",
			"@[simp] def aCdr : AVal -> AVal | AVal.pair _ t => t | _ => AVal.nil\n",
			"@[simp] def aCadr (x : AVal) : AVal := aCar (aCdr x)\n",
			"@[simp] def aCddr (x : AVal) : AVal := aCdr (aCdr x)\n",
			"@[simp] def aCaar (x : AVal) : AVal := aCar (aCar x)\n",
			"@[simp] def aCdar (x : AVal) : AVal := aCdr (aCar x)\n",
			"@[simp] def aList : List AVal -> AVal | [] => AVal.nil | h :: t => AVal.pair h (aList t)\n",
			"@[simp] def aNull : AVal -> AVal | AVal.nil => aTrue | _ => AVal.nil\n",
			"@[simp] def aNot (x : AVal) : AVal := aBool (!aTruth x)\n",
			"@[simp] def aPairp : AVal -> AVal | AVal.pair _ _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aNumP : AVal -> AVal | AVal.int _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aSymP : AVal -> AVal | AVal.sym _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aStrP : AVal -> AVal | AVal.str _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aVecP : AVal -> AVal | AVal.vec _ => aTrue | AVal.rawStruct _ _ _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aI64VecP : AVal -> AVal | AVal.i64vec _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aF64VecP : AVal -> AVal | AVal.f64vec _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aF32VecP : AVal -> AVal | AVal.f32vec _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aI32VecP : AVal -> AVal | AVal.i32vec _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aU8VecP : AVal -> AVal | AVal.u8vec _ => aTrue | _ => AVal.nil\n",
			"@[simp] def aMapP : AVal -> AVal | AVal.map _ => aTrue | _ => AVal.nil\n\n",
			"-- Keep common scalar keys reducible in kernel computations. Compound keys use native structural equality.\n",
			"@[simp] def aKeyEq : AVal -> AVal -> Bool\n",
			"  | .sym x, .sym y | .str x, .str y => decide (x = y)\n",
			"  | .int x, .int y => decide (x = y)\n",
			"  | .nil, .nil => true\n",
			"  | x, y => aValEq x y\n",
			"@[simp] def aMapEmpty : AVal := AVal.map []\n",
			"@[simp] def aMapGetList (k : AVal) : List (AVal × AVal) -> AVal\n",
			"  | [] => AVal.nil\n",
			"  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetList k rest\n",
			"@[simp] def aMapGet : AVal -> AVal -> AVal\n",
			"  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-get-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetList k kvs\n",
			"  | _, _ => AVal.nil\n",
			"@[simp] def aMapGetOrList (k d : AVal) : List (AVal × AVal) -> AVal\n",
			"  | [] => d\n",
			"  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetOrList k d rest\n",
			"@[simp] def aMapGetOr : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.map kvs, k, d => if aHasNaN k then aUnmodelled \"map-get-or-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetOrList k d kvs\n",
			"  | _, _, _ => AVal.err \"map-get-or\"\n",
			"@[simp] def aMapRemoveList (k : AVal) : List (AVal × AVal) -> List (AVal × AVal)\n",
			"  | [] => []\n",
			"  | (k', v') :: rest => if aKeyEq k k' then aMapRemoveList k rest else (k', v') :: aMapRemoveList k rest\n",
			"@[simp] def aMapPut : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.map kvs, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair (AVal.map kvs) (AVal.pair k v)) else AVal.map ((k, v) :: aMapRemoveList k kvs)\n",
			"  | m, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair m (AVal.pair k v)) else AVal.map [(k, v)]\n",
			"@[simp] def aMapHasList (k : AVal) : List (AVal × AVal) -> Bool\n",
			"  | [] => false\n",
			"  | (k', _) :: rest => if aKeyEq k k' then true else aMapHasList k rest\n",
			"@[simp] def aMapHas : AVal -> AVal -> AVal\n",
			"  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-has-nan\" (AVal.pair (AVal.map kvs) k) else aBool (aMapHasList k kvs)\n",
			"  | _, _ => AVal.nil\n",
			"@[simp] def aMapDel : AVal -> AVal -> AVal\n",
			"  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-del-nan\" (AVal.pair (AVal.map kvs) k) else AVal.map (aMapRemoveList k kvs)\n",
			"  | _, _ => AVal.map []\n",
			"@[simp] def aMapLen : AVal -> AVal | AVal.map kvs => AVal.int kvs.length | _ => AVal.nil\n",
			"-- Distinct key classes share no matching stored key.\n",
			"def aKeysDisjoint (k1 k2 : AVal) : Prop :=\n",
			"  aKeyEq k2 k1 = false ∧ ∀ key, aKeyEq k1 key = true → aKeyEq k2 key = false\n",
			"@[simp] theorem aMapGetList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
			"    aMapGetList k2 (aMapRemoveList k1 kvs) = aMapGetList k2 kvs := by\n",
			"  induction kvs with\n",
			"  | nil => rfl\n",
			"  | cons hd tl ih =>\n",
			"    obtain ⟨k, v⟩ := hd\n",
			"    cases hk : aKeyEq k1 k with\n",
			"    | false => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, ih]\n",
			"    | true => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, h.2 k hk, ih]\n",
			"@[simp] theorem aMapGetOrList_remove_ne (k1 k2 d : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
			"    aMapGetOrList k2 d (aMapRemoveList k1 kvs) = aMapGetOrList k2 d kvs := by\n",
			"  induction kvs with\n",
			"  | nil => rfl\n",
			"  | cons hd tl ih =>\n",
			"    obtain ⟨k, v⟩ := hd\n",
			"    cases hk : aKeyEq k1 k with\n",
			"    | false => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, ih]\n",
			"    | true => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, h.2 k hk, ih]\n",
			"@[simp] theorem aMapHasList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
			"    aMapHasList k2 (aMapRemoveList k1 kvs) = aMapHasList k2 kvs := by\n",
			"  induction kvs with\n",
			"  | nil => rfl\n",
			"  | cons hd tl ih =>\n",
			"    obtain ⟨k, v⟩ := hd\n",
			"    cases hk : aKeyEq k1 k with\n",
			"    | false => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, ih]\n",
			"    | true => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, h.2 k hk, ih]\n",
			"-- aVecRaw: raw element read (used only by data-constructor tag tests). A data-constructor tag is a runtime-assigned\n",
			"-- numeric id (compilation dependent, printed as a number), modelled by the err marker `AVal.err tag`; aVecRef therefore\n",
			"-- returns the kernel-opaque aUnmodelled for any err element (a data tag, or the product of a trap).\n",
			"@[simp] def aVecRaw : AVal -> AVal -> AVal\n",
			"  | AVal.err e, _ => AVal.err e\n",
			"  | AVal.vec xs, AVal.int i =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.nil else (xs[ridx.toNat]?.getD AVal.nil)\n",
			"  | AVal.rawStruct _ tag fs, AVal.int i =>\n",
			"    let xs := AVal.sym tag :: fs\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.nil else (xs[ridx.toNat]?.getD AVal.nil)\n",
			"  | _, _ => AVal.nil\n",
			"@[simp] def aVecRef (v i : AVal) : AVal :=\n",
			"  match aVecRaw v i with\n",
			"  | AVal.err _ => aUnmodelled \"vec-ref-err\" (AVal.pair v i)\n",
			"  | x => x\n",
			"@[simp] def aPatDataTag (sv : AVal) (tag : String) : Option Bool :=\n",
			"  match aVecRaw sv (AVal.int 0) with\n",
			"  | AVal.err t => if aIsDataTagStr t then some (decide (t = tag)) else some false\n",
			"  | AVal.int _ => none\n",
			"  | _ => some false\n",
			"@[simp] def aVecGetOr (v i d : AVal) : AVal :=\n",
			"  match v, i with\n",
			"  | AVal.err _, _ => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
			"  | AVal.vec xs, AVal.int idx =>\n",
			"    let ridx := if idx < 0 then idx + Int.ofNat xs.length else idx\n",
			"    if ridx < 0 then d\n",
			"    else match xs[ridx.toNat]? with\n",
			"      | none => d\n",
			"      | some (AVal.err _) => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
			"      | some x => x\n",
			"  | AVal.vec _, _ => AVal.err \"vec-get-or-index\"\n",
			"  | AVal.rawStruct _ tag fs, AVal.int idx =>\n",
			"    let xs := AVal.sym tag :: fs\n",
			"    let ridx := if idx < 0 then idx + Int.ofNat xs.length else idx\n",
			"    if ridx < 0 then d\n",
			"    else match xs[ridx.toNat]? with\n",
			"      | none => d\n",
			"      | some (AVal.err _) => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
			"      | some x => x\n",
			"  | AVal.rawStruct _ _ _, _ => AVal.err \"vec-get-or-index\"\n",
			"  | _, _ => AVal.err \"vec-get-or-vec\"\n",
			"@[simp] def aVecLen : AVal -> AVal\n",
			"  | AVal.vec xs => AVal.int xs.length\n",
			"  | AVal.rawStruct _ _ fs => AVal.int (fs.length + 1)\n",
			"  | _ => AVal.nil\n",
			"-- Typed i64 range guards (runtime: a typed i64 parameter / return / struct or data field outside the 61-bit fixnum range\n",
			"-- raises \"i64 overflow\"; all-i64 (raw) struct fields accept the full signed 64-bit range; a non-integer raises a type\n",
			"-- error).  A violated guard yields the unspecified-behaviour marker AVal.err or kernel-opaque aUnmodelled.\n",
			"@[simp] def aIn61 : AVal -> Bool\n",
			"  | AVal.int n => decide (-1152921504606846976 <= n ∧ n <= 1152921504606846975)\n",
			"  | _ => false\n",
			"@[simp] def aIn64 : AVal -> Bool\n",
			"  | AVal.int n => decide (-9223372036854775808 <= n ∧ n <= 9223372036854775807)\n",
			"  | _ => false\n",
			"@[simp] def aGuard (ok : Bool) (v : AVal) : AVal := if ok then v else AVal.err \"i64-range\"\n",
			"@[simp] def aRet61 (v : AVal) : AVal := if aIn61 v then v else AVal.err \"i64-range\"\n",
			"@[simp] def aGuardTy (ok : Bool) (x v : AVal) : AVal := if ok then v else aUnmodelled \"type\" (AVal.pair x v)\n",
			"@[simp] def aGuardUnmodelled (tag : String) (x v : AVal) : AVal := aUnmodelled tag (AVal.pair x v)\n",
			"@[simp] def aGuardOptUnmodelled (tag : String) (x v : AVal) : AVal :=\n",
			"  match x with\n",
			"  | AVal.nil => v\n",
			"  | _ => aUnmodelled tag (AVal.pair x v)\n",
			"@[simp] def aIsFloat : AVal -> Bool | AVal.float _ => true | _ => false\n",
			"@[simp] def aVecSet : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.vec xs, AVal.int i, v =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.vec xs else AVal.vec (xs.set ridx.toNat v)\n",
			"  | AVal.rawStruct k tag fs, AVal.int i, v =>\n",
			"    let n := fs.length + 1\n",
			"    let ridx := if i < 0 then i + Int.ofNat n else i\n",
			"    if ridx < 0 || ridx >= Int.ofNat n then AVal.err \"oob\"\n",
			"    else if ridx == 0 then AVal.vec (v :: fs)\n",
			"    else\n",
			"      let fs' := fs.set (ridx - 1).toNat v\n",
			"      if k == 0 && aIn64 v then AVal.rawStruct 0 tag fs'\n",
			"      else if k == 1 && aIsFloat v then AVal.rawStruct 1 tag fs'\n",
			"      else AVal.vec (AVal.sym tag :: fs')\n",
			"  | AVal.rawStruct _ _ _, _, _ => AVal.err \"oob\"\n",
			"  | x, _, _ => x\n",
			"@[simp] def aIsStr : AVal -> Bool | AVal.str _ => true | _ => false\n",
			"@[simp] def aIsSym : AVal -> Bool | AVal.sym _ => true | _ => false\n",
			"@[simp] def aIsPair : AVal -> Bool | AVal.pair _ _ => true | _ => false\n",
			"@[simp] def aIsList : AVal -> Bool | AVal.nil => true | AVal.pair _ _ => true | _ => false\n",
			"@[simp] def aIsVec : AVal -> Bool | AVal.vec _ => true | AVal.rawStruct _ _ _ => true | _ => false\n",
			"@[simp] def aIsPvec : AVal -> Bool\n",
			"  | AVal.vec [AVal.sym \"__pvec\", AVal.int cnt, AVal.int sh, root, AVal.vec tail] =>\n",
			"    decide (0 <= cnt ∧ cnt <= 1152921504606846975 ∧ 5 <= sh ∧ sh <= 60 ∧ sh % 5 = 0 ∧ tail.length = 32) &&\n",
			"    (match root with | AVal.nil => true | AVal.vec r => decide (r.length = 32) | _ => false)\n",
			"  | _ => false\n",
			"@[simp] def aIsMap : AVal -> Bool | AVal.map _ => true | _ => false\n",
			"@[simp] def aIsI64Vec : AVal -> Bool | AVal.i64vec _ => true | _ => false\n",
			"@[simp] def aIsF64Vec : AVal -> Bool | AVal.f64vec _ => true | _ => false\n",
			"@[simp] def aIsF32Vec : AVal -> Bool | AVal.f32vec _ => true | _ => false\n",
			"@[simp] def aIsI32Vec : AVal -> Bool | AVal.i32vec _ => true | _ => false\n",
			"@[simp] def aIsU8Vec : AVal -> Bool | AVal.u8vec _ => true | _ => false\n",
			"@[simp] def aIsOpt (p : AVal -> Bool) : AVal -> Bool\n",
			"  | AVal.nil => true\n",
			"  | v => p v\n",
			"@[simp] def aIsTuple (n : Nat) : AVal -> Bool\n",
			"  | AVal.vec xs => decide (xs.length = n)\n",
			"  | _ => false\n",
			"@[simp] def aIsRawStruct (kind : Nat) (tag : String) (nf : Nat) : AVal -> Bool\n",
			"  | AVal.rawStruct k t fs => decide (k = kind ∧ t = tag ∧ fs.length = nf)\n",
			"  | _ => false\n",
			"@[simp] def aIsBoxedStruct (tag : String) (nf : Nat) : AVal -> Bool\n",
			"  | AVal.vec (AVal.sym t :: fs) => decide (t = tag ∧ fs.length = nf)\n",
			"  | _ => false\n",
			"@[simp] def aIsDataTag (tag : String) (arity : Nat) : AVal -> Bool\n",
			"  | AVal.vec (AVal.err t :: rest) => decide (t = tag ∧ rest.length = arity)\n",
			"  | _ => false\n",
			"@[simp] def aI64VecMake : AVal -> AVal -> AVal\n",
			"  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i64vec (List.replicate n.toNat v)\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aPairListToInts : AVal -> List Int\n",
			"  | AVal.pair (AVal.int h) t => h :: aPairListToInts t\n",
			"  | AVal.pair _ t => 0 :: aPairListToInts t\n",
			"  | _ => []\n",
			"@[simp] def aI64VecFromList (xs : AVal) : AVal := AVal.i64vec (aPairListToInts xs)\n",
			"@[simp] def aI64VecLen : AVal -> AVal | AVal.i64vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
			"@[simp] def aI64VecRef : AVal -> AVal -> AVal\n",
			"  | AVal.i64vec xs, AVal.int i =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.nil\n",
			"    else match xs[ridx.toNat]? with\n",
			"      | some v => AVal.int v\n",
			"      | none => AVal.nil\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aI64VecSet : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.i64vec xs, AVal.int i, AVal.int v =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.i64vec xs else AVal.i64vec (xs.set ridx.toNat v)\n",
			"  | x, _, _ => x\n",
			"@[simp] def aSumInts : List Int -> Int\n",
			"  | [] => 0\n",
			"  | n :: rest => n + aSumInts rest\n",
			"@[simp] def aI64VecSum : AVal -> AVal | AVal.i64vec xs => AVal.int (aSumInts xs) | _ => AVal.err \"type\"\n",
			"@[simp] def aI64VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
			"@[simp] def aI64VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat v\n",
			"@[simp] def aI64VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then 0 else (xs[ridx.toNat]?.getD 0)\n",
			"@[simp] def aI64VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then xs else xs.set ridx.toNat v\n",
			"@[simp] theorem aI64VecLenTyped_set (xs : List Int) (i v : Int) :\n",
			"    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by\n",
			"  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
			"@[simp] def aValToFloat : AVal -> Float\n",
			"  | AVal.float bits => Float.ofBits bits\n",
			"  | AVal.int n => Int.toFloat n\n",
			"  | _ => 0.0\n",
			"@[simp] def aValToF64Bits (v : AVal) : UInt64 := (aValToFloat v).toBits\n",
			"@[simp] def aF64VecRef : AVal -> AVal -> AVal\n",
			"  | AVal.f64vec xs, AVal.int i =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.nil\n",
			"    else match xs[ridx.toNat]? with\n",
			"      | some b => AVal.float b\n",
			"      | none => AVal.nil\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aF64VecSet : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.f64vec xs, AVal.int i, v =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.f64vec xs else AVal.f64vec (xs.set ridx.toNat (aValToF64Bits v))\n",
			"  | x, _, _ => x\n",
			"-- Round an integer's magnitude directly to f32, using the significand's low bit for ties.\n",
			"@[simp] def aIntToF32Bits (n : Int) : UInt32 :=\n",
			"  let mag := n.natAbs\n",
			"  let e := mag.log2\n",
			"  let sign : Nat := if n < 0 then 2147483648 else 0\n",
			"  if mag = 0 then 0\n",
			"  else if e > 127 then UInt32.ofNat (sign + 2139095040)\n",
			"  else\n",
			"    let step := 2 ^ (e - 23)\n",
			"    let q := mag / step\n",
			"    let r := mag % step\n",
			"    let mant := if e < 23 then q * 2 ^ (23 - e)\n",
			"                else if 2 * r > step ∨ (2 * r = step ∧ q % 2 = 1) then q + 1 else q\n",
			"    UInt32.ofNat (sign + (e + 126) * 8388608 + mant)\n",
			"@[simp] def aIntToF32Float (n : Int) : Float := (Float32.ofBits (aIntToF32Bits n)).toFloat\n",
			"@[simp] def aValToF32Bits : AVal -> UInt32\n",
			"  | AVal.int n => aIntToF32Bits n\n",
			"  | v => (aValToFloat v).toFloat32.toBits\n",
			"@[simp] def aI32Wrap (n : Int) : Int :=\n",
			"  let m := n % 4294967296\n",
			"  if m >= 2147483648 then m - 4294967296 else m\n",
			"@[simp] def aU8Wrap (n : Int) : Int := n % 256\n",
			"@[simp] def aF32VecMake : AVal -> AVal -> AVal\n",
			"  | AVal.int n, v => if n < 0 then AVal.nil else AVal.f32vec (List.replicate n.toNat (aValToF32Bits v))\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aPairListToF32Bits : AVal -> List UInt32\n",
			"  | AVal.pair h t => aValToF32Bits h :: aPairListToF32Bits t\n",
			"  | _ => []\n",
			"@[simp] def aF32VecFromList (xs : AVal) : AVal := AVal.f32vec (aPairListToF32Bits xs)\n",
			"@[simp] def aF32VecLen : AVal -> AVal | AVal.f32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
			"@[simp] def aF32VecRef : AVal -> AVal -> AVal\n",
			"  | AVal.f32vec xs, AVal.int i =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.nil\n",
			"    else match xs[ridx.toNat]? with\n",
			"      | some b => AVal.float (Float32.ofBits b).toFloat.toBits\n",
			"      | none => AVal.nil\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aF32VecSet : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.f32vec xs, AVal.int i, v =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.f32vec xs else AVal.f32vec (xs.set ridx.toNat (aValToF32Bits v))\n",
			"  | x, _, _ => x\n",
			"@[simp] def aF32VecAdd : AVal -> AVal -> AVal\n",
			"  | AVal.f32vec xs, AVal.f32vec ys =>\n",
			"    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
			"    else AVal.f32vec (List.zipWith (fun a b => (Float32.ofBits a + Float32.ofBits b).toBits) xs ys)\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aF32VecScale : AVal -> AVal -> AVal\n",
			"  | AVal.f32vec xs, s =>\n",
			"    let sb := aValToF32Bits s\n",
			"    AVal.f32vec (xs.map (fun a => (Float32.ofBits a * Float32.ofBits sb).toBits))\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aF32VecDot : AVal -> AVal -> AVal\n",
			"  | AVal.f32vec xs, AVal.f32vec ys =>\n",
			"    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
			"    else AVal.float (List.foldl (fun acc p => acc + (Float32.ofBits p.1).toFloat * (Float32.ofBits p.2).toFloat) 0.0 (xs.zip ys)).toBits\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aF32VecSum : AVal -> AVal\n",
			"  | AVal.f32vec xs => AVal.float (xs.foldl (fun acc b => acc + (Float32.ofBits b).toFloat) 0.0).toBits\n",
			"  | _ => AVal.err \"type\"\n",
			"@[simp] def aI32VecMake : AVal -> AVal -> AVal\n",
			"  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i32vec (List.replicate n.toNat (aI32Wrap v))\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aPairListToI32s : AVal -> List Int\n",
			"  | AVal.pair (AVal.int h) t => aI32Wrap h :: aPairListToI32s t\n",
			"  | AVal.pair _ t => 0 :: aPairListToI32s t\n",
			"  | _ => []\n",
			"@[simp] def aI32VecFromList (xs : AVal) : AVal := AVal.i32vec (aPairListToI32s xs)\n",
			"@[simp] def aI32VecLen : AVal -> AVal | AVal.i32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
			"@[simp] def aI32VecRef : AVal -> AVal -> AVal\n",
			"  | AVal.i32vec xs, AVal.int i =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.nil\n",
			"    else match xs[ridx.toNat]? with\n",
			"      | some v => AVal.int (aI32Wrap v)\n",
			"      | none => AVal.nil\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aI32VecSet : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.i32vec xs, AVal.int i, AVal.int v =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.i32vec xs else AVal.i32vec (xs.set ridx.toNat (aI32Wrap v))\n",
			"  | x, _, _ => x\n",
			"@[simp] def aI32VecAdd : AVal -> AVal -> AVal\n",
			"  | AVal.i32vec xs, AVal.i32vec ys =>\n",
			"    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
			"    else AVal.i32vec (List.zipWith (fun a b => aI32Wrap (a + b)) xs ys)\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aI32VecDot : AVal -> AVal -> AVal\n",
			"  | AVal.i32vec xs, AVal.i32vec ys =>\n",
			"    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
			"    else AVal.int (List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys))\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aI32VecSum : AVal -> AVal | AVal.i32vec xs => AVal.int (aSumInts (xs.map aI32Wrap)) | _ => AVal.err \"type\"\n",
			"@[simp] def aU8VecMake : AVal -> AVal -> AVal\n",
			"  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.u8vec (List.replicate n.toNat (aU8Wrap v))\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aPairListToU8s : AVal -> List Int\n",
			"  | AVal.pair (AVal.int h) t => aU8Wrap h :: aPairListToU8s t\n",
			"  | AVal.pair _ t => 0 :: aPairListToU8s t\n",
			"  | _ => []\n",
			"@[simp] def aU8VecFromList (xs : AVal) : AVal := AVal.u8vec (aPairListToU8s xs)\n",
			"@[simp] def aU8VecLen : AVal -> AVal | AVal.u8vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
			"@[simp] def aU8VecRef : AVal -> AVal -> AVal\n",
			"  | AVal.u8vec xs, AVal.int i =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.nil\n",
			"    else match xs[ridx.toNat]? with\n",
			"      | some v => AVal.int (aU8Wrap v)\n",
			"      | none => AVal.nil\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aU8VecSet : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.u8vec xs, AVal.int i, AVal.int v =>\n",
			"    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"    if ridx < 0 then AVal.u8vec xs else AVal.u8vec (xs.set ridx.toNat (aU8Wrap v))\n",
			"  | x, _, _ => x\n",
			"@[simp] def aU8FindList (target : Int) (idx : Int) : List Int -> Int\n",
			"  | [] => -1\n",
			"  | x :: xs => if x == target then idx else aU8FindList target (idx + 1) xs\n",
			"@[simp] def aU8VecFind : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.u8vec xs, AVal.int ch, AVal.int start =>\n",
			"    if start < 0 || start > Int.ofNat xs.length then AVal.err \"oob\"\n",
			"    else AVal.int (aU8FindList (aU8Wrap ch) start (xs.drop start.toNat))\n",
			"  | _, _, _ => AVal.err \"type\"\n",
			"@[simp] def aU8VecSum : AVal -> AVal | AVal.u8vec xs => AVal.int (aSumInts (xs.map aU8Wrap)) | _ => AVal.err \"type\"\n",
			"@[simp] def aI32VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
			"@[simp] def aI32VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aI32Wrap v)\n",
			"@[simp] def aI32VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then 0 else aI32Wrap (xs[ridx.toNat]?.getD 0)\n",
			"@[simp] def aI32VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then xs else xs.set ridx.toNat (aI32Wrap v)\n",
			"@[simp] def aI32VecAddTyped (xs ys : List Int) : List Int := List.zipWith (fun a b => aI32Wrap (a + b)) xs ys\n",
			"@[simp] def aI32VecDotTyped (xs ys : List Int) : Int :=\n",
			"  List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys)\n",
			"@[simp] def aI32VecSumTyped (xs : List Int) : Int := aSumInts (xs.map aI32Wrap)\n",
			"@[simp] theorem aI32VecLenTyped_set (xs : List Int) (i v : Int) :\n",
			"    aI32VecLenTyped (aI32VecSetTyped xs i v) = aI32VecLenTyped xs := by\n",
			"  unfold aI32VecLenTyped aI32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
			"@[simp] def aU8VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
			"@[simp] def aU8VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aU8Wrap v)\n",
			"@[simp] def aU8VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then 0 else aU8Wrap (xs[ridx.toNat]?.getD 0)\n",
			"@[simp] def aU8VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then xs else xs.set ridx.toNat (aU8Wrap v)\n",
			"@[simp] theorem aU8VecLenTyped_set (xs : List Int) (i v : Int) :\n",
			"    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by\n",
			"  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
			"@[simp] def aU8VecFindTyped (xs : List Int) (ch start : Int) : Int :=\n",
			"  if start < 0 || start > Int.ofNat xs.length then -1\n",
			"  else aU8FindList (aU8Wrap ch) start (xs.drop start.toNat)\n",
			"@[simp] def aF32Cast (x : Float) : Float := x.toFloat32.toFloat\n",
			"@[simp] def aF32VecLenTyped (xs : List Float) : Int := Int.ofNat xs.length\n",
			"@[simp] def aF32VecMakeTyped (n : Int) (v : Float) : List Float := if n < 0 then [] else List.replicate n.toNat (aF32Cast v)\n",
			"@[simp] def aF32VecRefTyped (xs : List Float) (i : Int) : Float :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then 0.0 else aF32Cast (xs[ridx.toNat]?.getD 0.0)\n",
			"@[simp] def aF32VecSetTyped (xs : List Float) (i : Int) (v : Float) : List Float :=\n",
			"  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
			"  if ridx < 0 then xs else xs.set ridx.toNat (aF32Cast v)\n",
			"@[simp] theorem aF32VecLenTyped_set (xs : List Float) (i : Int) (v : Float) :\n",
			"    aF32VecLenTyped (aF32VecSetTyped xs i v) = aF32VecLenTyped xs := by\n",
			"  unfold aF32VecLenTyped aF32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
			"@[simp] def aF32VecAddTyped (xs ys : List Float) : List Float :=\n",
			"  List.zipWith (fun a b => (a.toFloat32 + b.toFloat32).toFloat) xs ys\n",
			"@[simp] def aF32VecScaleTyped (xs : List Float) (s : Float) : List Float :=\n",
			"  let s32 := s.toFloat32\n",
			"  xs.map (fun a => (a.toFloat32 * s32).toFloat)\n",
			"@[simp] theorem aF32VecLenTyped_scale (xs : List Float) (s : Float) :\n",
			"    aF32VecLenTyped (aF32VecScaleTyped xs s) = aF32VecLenTyped xs := by\n",
			"  simp [aF32VecLenTyped, aF32VecScaleTyped]\n",
			"@[simp] def aF32VecDotTyped (xs ys : List Float) : Float :=\n",
			"  List.foldl (fun acc p => acc + (p.1.toFloat32.toFloat * p.2.toFloat32.toFloat)) 0.0 (xs.zip ys)\n",
			"@[simp] def aF32VecSumTyped (xs : List Float) : Float :=\n",
			"  xs.foldl (fun acc x => acc + x.toFloat32.toFloat) 0.0\n",
			"@[simp] def aAppend : AVal -> AVal -> AVal | AVal.pair h t, b => AVal.pair h (aAppend t b) | _, b => b\n",
			"@[simp] def aRevAcc : AVal -> AVal -> AVal | AVal.pair h t, acc => aRevAcc t (AVal.pair h acc) | _, acc => acc\n",
			"@[simp] def aReverse (xs : AVal) : AVal := aRevAcc xs AVal.nil\n",
			"@[simp] def aLenAcc : AVal -> Int -> Int | AVal.pair _ t, n => aLenAcc t (n + 1) | _, n => n\n",
			"-- runtime `length`: pair chain length; vector element count; string byte count; 0 for every other value (incl. typed vectors, maps, atoms)\n",
			"@[simp] def aLength : AVal -> AVal | AVal.vec xs => AVal.int xs.length | AVal.rawStruct _ _ fs => AVal.int (fs.length + 1) | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | xs => AVal.int (aLenAcc xs 0)\n",
			"@[simp] def aNthNat : Nat -> AVal -> AVal\n",
			"  | 0, AVal.pair h _ => h\n",
			"  | n + 1, AVal.pair _ t => aNthNat n t\n",
			"  | _, _ => AVal.nil\n",
			"@[simp] def aNth : AVal -> AVal -> AVal\n",
			"  | AVal.int i, xs => if i < 0 then AVal.nil else aNthNat i.toNat xs\n",
			"  | _, _ => AVal.nil\n",
			"@[simp] def aAssocList (k : AVal) : AVal -> AVal\n",
			"  | AVal.pair (AVal.pair k' v') rest => if aKeyEq k k' then AVal.pair k' v' else aAssocList k rest\n",
			"  | AVal.pair _ rest => aAssocList k rest\n",
			"  | _ => AVal.nil\n",
			"@[simp] def aAssoc (k xs : AVal) : AVal :=\n",
			"  if aHasNaN k then aUnmodelled \"assoc-nan\" (AVal.pair k xs) else aAssocList k xs\n",
			"@[simp] def aMemberList (x : AVal) : AVal -> AVal\n",
			"  | AVal.pair h t => if aKeyEq x h then AVal.pair h t else aMemberList x t\n",
			"  | _ => AVal.nil\n",
			"@[simp] def aMember (x xs : AVal) : AVal :=\n",
			"  if aHasNaN x then aUnmodelled \"member-nan\" (AVal.pair x xs) else aMemberList x xs\n",
			"@[simp] def aStrLen : AVal -> AVal | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | _ => AVal.err \"not-str\"\n",
			"@[simp] def aStrAppend : AVal -> AVal -> AVal | AVal.str a, AVal.str b => AVal.str (a ++ b) | _, _ => AVal.err \"not-str\"\n",
			"-- Runtime interns symbols from strings with ASCII-only case folding (A-Z -> a-z; bytes >= 0x80 untouched).\n",
			"@[simp] def aFoldSym (s : String) : String := String.ofList (s.toList.map Char.toLower)\n",
			"@[simp] def aSymToStr : AVal -> AVal | AVal.sym s => AVal.str s | AVal.nil => AVal.str \"nil\" | _ => AVal.err \"not-sym\"\n",
			"@[simp] def aStrToSym : AVal -> AVal | AVal.str s => AVal.sym (aFoldSym s) | _ => AVal.err \"not-str\"\n",
			"@[simp] def aNumToStr : AVal -> AVal\n",
			"  | AVal.int n => AVal.str (toString n)\n",
			"  | AVal.float b => aUnmodelled \"number-to-string-float\" (AVal.float b)\n",
			"  | _ => AVal.err \"not-num\"\n",
			"@[simp] def aSubstring : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.str s, AVal.int i, AVal.int j =>\n",
			"    let bs := s.toUTF8\n",
			"    let n := Int.ofNat bs.size\n",
			"    let s0 := if i < 0 then i + n else i\n",
			"    let s1 := if s0 < 0 then 0 else if s0 > n then n else s0\n",
			"    let e0 := if j < 0 then j + n else j\n",
			"    let e1 := if e0 < 0 then 0 else if e0 > n then n else e0\n",
			"    if e1 <= s1 then AVal.str \"\"\n",
			"    else match String.fromUTF8? (bs.extract s1.toNat e1.toNat) with\n",
			"      | some r => AVal.str r\n",
			"      | none => aUnmodelled \"non-utf8-sub\" (AVal.pair (AVal.str s) (AVal.pair (AVal.int i) (AVal.int j)))\n",
			"  | _, _, _ => AVal.nil\n",
			"@[simp] def aCharCodeAt : AVal -> AVal -> AVal\n",
			"  | AVal.str s, AVal.int i =>\n",
			"    let bs := s.toUTF8\n",
			"    let ridx := if i < 0 then i + Int.ofNat bs.size else i\n",
			"    if ridx < 0 then AVal.nil\n",
			"    else if h : ridx.toNat < bs.size then AVal.int (Int.ofNat (bs.get ridx.toNat h).toNat)\n",
			"    else AVal.nil\n",
			"  | _, _ => AVal.nil\n",
			"@[simp] def aLen : AVal -> AVal\n",
			"  | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize)\n",
			"  | AVal.vec xs => AVal.int xs.length\n",
			"  | AVal.rawStruct _ _ fs => AVal.int (fs.length + 1)\n",
			"  | AVal.i64vec xs => AVal.int xs.length\n",
			"  | AVal.f64vec xs => AVal.int xs.length\n",
			"  | AVal.f32vec xs => AVal.int xs.length\n",
			"  | AVal.i32vec xs => AVal.int xs.length\n",
			"  | AVal.u8vec xs => AVal.int xs.length\n",
			"  | AVal.map kvs => AVal.int kvs.length\n",
			"  | AVal.pair h t => AVal.int (aLenAcc (AVal.pair h t) 0)\n",
			"  | AVal.nil => AVal.int 0\n",
			"  | _ => AVal.err \"type\"\n",
			"@[simp] def aAt : AVal -> AVal -> AVal\n",
			"  | AVal.vec xs, AVal.int i => aVecRef (AVal.vec xs) (AVal.int i)\n",
			"  | AVal.rawStruct k tag fs, AVal.int i => aVecRef (AVal.rawStruct k tag fs) (AVal.int i)\n",
			"  | AVal.i64vec xs, AVal.int i => aI64VecRef (AVal.i64vec xs) (AVal.int i)\n",
			"  | AVal.f64vec xs, AVal.int i => aF64VecRef (AVal.f64vec xs) (AVal.int i)\n",
			"  | AVal.f32vec xs, AVal.int i => aF32VecRef (AVal.f32vec xs) (AVal.int i)\n",
			"  | AVal.i32vec xs, AVal.int i => aI32VecRef (AVal.i32vec xs) (AVal.int i)\n",
			"  | AVal.u8vec xs, AVal.int i => aU8VecRef (AVal.u8vec xs) (AVal.int i)\n",
			"  | AVal.str s, AVal.int i => aCharCodeAt (AVal.str s) (AVal.int i)\n",
			"  | AVal.pair h t, AVal.int i => aNth (AVal.int i) (AVal.pair h t)\n",
			"  | AVal.nil, AVal.int _ => AVal.nil\n",
			"-- Map indexing differs across runtimes. Preserve both operands in the opaque result.\n",
			"  | AVal.map kvs, k => aUnmodelled \"at-map\" (AVal.pair (AVal.map kvs) k)\n",
			"  | _, _ => AVal.err \"type\"\n",
			"@[simp] def aPut : AVal -> AVal -> AVal -> AVal\n",
			"  | AVal.map kvs, k, v => aMapPut (AVal.map kvs) k v\n",
			"  | AVal.vec xs, AVal.int i, v => aVecSet (AVal.vec xs) (AVal.int i) v\n",
			"  | AVal.rawStruct k tag fs, i, v => aVecSet (AVal.rawStruct k tag fs) i v\n",
			"  | AVal.i64vec xs, AVal.int i, v => aI64VecSet (AVal.i64vec xs) (AVal.int i) v\n",
			"  | AVal.f64vec xs, AVal.int i, v => aF64VecSet (AVal.f64vec xs) (AVal.int i) v\n",
			"  | AVal.f32vec xs, AVal.int i, v => aF32VecSet (AVal.f32vec xs) (AVal.int i) v\n",
			"  | AVal.i32vec xs, AVal.int i, v => aI32VecSet (AVal.i32vec xs) (AVal.int i) v\n",
			"  | AVal.u8vec xs, AVal.int i, v => aU8VecSet (AVal.u8vec xs) (AVal.int i) v\n",
			"  | _, k, v => AVal.map [(k, v)]\n",
			"-- Runtime printer (str of compound values). Escapes only \\t \\n \\r \" \\ inside strings; (quote x) prints as 'x;\n",
			"-- vectors nested deeper than 256 print as \"...\"; typed vectors / maps print as #<kind:N>.\n",
			"@[simp] def aEscList : List Char -> List Char\n",
			"  | [] => []\n",
			"  | c :: t => (if c = '\\n' then ['\\\\', 'n'] else if c = '\\t' then ['\\\\', 't'] else if c = '\\r' then ['\\\\', 'r'] else if c = '\"' then ['\\\\', '\"'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aEscList t\n",
			"@[simp] def aIsQuoteSym : AVal -> Bool | AVal.sym s => decide (s = \"quote\") | _ => false\n",
			"-- Symbols print as their name unless the plain name would not read back (empty, nil, integer-like, \".\", leading #, or any of whitespace ( ) ; ' \" ` , | \\): then |name| with | and \\ escaped.\n",
			"@[simp] def aSymBadChar (c : Char) : Bool := c = ' ' || c = '\\t' || c = '\\n' || c = '\\r' || c = '(' || c = ')' || c = ';' || c = '\\'' || c = '\"' || c = '`' || c = ',' || c = '|' || c = '\\\\'\n",
			"@[simp] def aAllDigits : List Char -> Bool\n",
			"  | [] => true\n",
			"  | c :: t => decide ('0' ≤ c) && decide (c ≤ '9') && aAllDigits t\n",
			"@[simp] def aIntLike : List Char -> Bool\n",
			"  | [] => false\n",
			"  | c :: t => if c = '-' then (!t.isEmpty && aAllDigits t) else aAllDigits (c :: t)\n",
			"-- f64-literal-like names ([+-]? D+ (. D+)? ([eE] [+-]? D+)? with a fraction or exponent) also print as |name|: the readers turn them into floats.\n",
			"@[simp] def aSpanDig : List Char -> Nat × List Char\n",
			"  | [] => (0, [])\n",
			"  | c :: t => if decide ('0' ≤ c) && decide (c ≤ '9') then ((aSpanDig t).1 + 1, (aSpanDig t).2) else (0, c :: t)\n",
			"@[simp] def aSkipSign : List Char -> List Char\n",
			"  | [] => []\n",
			"  | c :: t => if c = '-' || c = '+' then t else c :: t\n",
			"@[simp] def aFloatTail (hasFrac : Bool) : List Char -> Bool\n",
			"  | [] => hasFrac\n",
			"  | c :: t => if c = 'e' || c = 'E' then (decide (0 < (aSpanDig (aSkipSign t)).1) && (aSpanDig (aSkipSign t)).2.isEmpty) else false\n",
			"@[simp] def aFloatFrac : List Char -> Bool\n",
			"  | '.' :: t => decide (0 < (aSpanDig t).1) && aFloatTail true (aSpanDig t).2\n",
			"  | l => aFloatTail false l\n",
			"@[simp] def aFloatLike (l : List Char) : Bool := decide (0 < (aSpanDig (aSkipSign l)).1) && aFloatFrac (aSpanDig (aSkipSign l)).2\n",
			"@[simp] def aSymNeedsBar (s : String) : Bool := s.isEmpty || decide (s = \"nil\") || decide (s = \".\") || decide (s.toList.head? = some '#') || aIntLike s.toList || aFloatLike s.toList || s.toList.any aSymBadChar\n",
			"@[simp] def aBarEsc : List Char -> List Char\n",
			"  | [] => []\n",
			"  | c :: t => (if c = '|' then ['\\\\', '|'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aBarEsc t\n",
			"@[simp] def aSymRepr (s : String) : String := if aSymNeedsBar s then \"|\" ++ String.ofList (aBarEsc s.toList) ++ \"|\" else s\n",
			"mutual\n",
			"@[simp] def aHasUnprintable : AVal -> Bool\n",
			"  | .float _ => true\n",
			"  | .err _ => true\n",
			"  | .pair a b => aHasUnprintable a || aHasUnprintable b\n",
			"  | .vec xs => aHasUnprintableList xs\n",
			"  | .rawStruct k _ xs => k == 1 || aHasUnprintableList xs\n",
			"  | _ => false\n",
			"@[simp] def aHasUnprintableList : List AVal -> Bool\n",
			"  | [] => false\n",
			"  | x :: xs => aHasUnprintable x || aHasUnprintableList xs\n",
			"end\n",
			"mutual\n",
			"@[simp] def aPrint : AVal -> Nat -> String\n",
			"  | .nil, _ => \"nil\"\n",
			"  | .int n, _ => toString n\n",
			"  | .float _, _ => \"#<float>\"\n",
			"  | .str s, _ => \"\\\"\" ++ String.ofList (aEscList s.toList) ++ \"\\\"\"\n",
			"  | .sym s, _ => aSymRepr s\n",
			"  | .pair (.sym \"quote\") (.pair x .nil), d => \"'\" ++ aPrint x d\n",
			"  | .pair h t, d => \"(\" ++ aPrint h d ++ aPrintTail t d ++ \")\"\n",
			"  | .vec xs, d => if d >= 256 then \"...\" else \"#(\" ++ aPrintItems xs (d + 1) ++ \")\"\n",
			"  | .rawStruct _ tag xs, d => if d >= 256 then \"...\" else \"#(\" ++ aSymRepr tag ++ aPrintItemsTail xs (d + 1) ++ \")\"\n",
			"  | .i64vec xs, _ => \"#<i64-vec:\" ++ toString xs.length ++ \">\"\n",
			"  | .f64vec xs, _ => \"#<f64-vec:\" ++ toString xs.length ++ \">\"\n",
			"  | .f32vec xs, _ => \"#<f32-vec:\" ++ toString xs.length ++ \">\"\n",
			"  | .i32vec xs, _ => \"#<i32-vec:\" ++ toString xs.length ++ \">\"\n",
			"  | .u8vec xs, _ => \"#<u8-vec:\" ++ toString xs.length ++ \">\"\n",
			"  | .map kvs, _ => \"#<map:\" ++ toString kvs.length ++ \">\"\n",
			"  | .err _, _ => \"#<err>\"\n",
			"@[simp] def aPrintTail : AVal -> Nat -> String\n",
			"  | .nil, _ => \"\"\n",
			"  | .pair h t, d => \" \" ++ aPrint h d ++ aPrintTail t d\n",
			"  | x, d => \" . \" ++ aPrint x d\n",
			"@[simp] def aPrintItems : List AVal -> Nat -> String\n",
			"  | [], _ => \"\"\n",
			"  | x :: xs, d => aPrint x d ++ aPrintItemsTail xs d\n",
			"@[simp] def aPrintItemsTail : List AVal -> Nat -> String\n",
			"  | [], _ => \"\"\n",
			"  | x :: xs, d => \" \" ++ aPrint x d ++ aPrintItemsTail xs d\n",
			"end\n",
			"@[simp] def aStr : AVal -> AVal\n",
			"  | AVal.str s => AVal.str s\n",
			"  | AVal.sym s => AVal.str s\n",
			"  | AVal.int n => AVal.str (toString n)\n",
			"  | AVal.nil => AVal.str \"nil\"\n",
			"  | v => if aHasUnprintable v then aUnmodelled \"str\" v else AVal.str (aPrint v 0)\n",
			"@[simp] def aSym : AVal -> AVal\n",
			"  | AVal.sym s => AVal.sym s\n",
			"  | AVal.str s => AVal.sym (aFoldSym s)\n",
			"  | _ => AVal.err \"type\"\n",
			"-- Runtime integer parse (int / string-to-number on strings): skip leading ASCII blanks (9 10 13 32 only),\n",
			"-- optional single '+'/'-', then the maximal run of ASCII digits (value 0 if none); trailing text ignored; arbitrary precision.\n",
			"@[simp] def aSkipWs : List Char -> List Char\n",
			"  | c :: t => if c = ' ' || c = '\\n' || c = '\\r' || c = '\\t' then aSkipWs t else c :: t\n",
			"  | [] => []\n",
			"@[simp] def aDigitsAcc : List Char -> Int -> Int\n",
			"  | c :: t, acc => if 48 <= c.toNat && c.toNat <= 57 then aDigitsAcc t (acc * 10 + Int.ofNat (c.toNat - 48)) else acc\n",
			"  | [], acc => acc\n",
			"@[simp] def aParseIntChars : List Char -> Int\n",
			"  | '-' :: t => - aDigitsAcc t 0\n",
			"  | '+' :: t => aDigitsAcc t 0\n",
			"  | t => aDigitsAcc t 0\n",
			"@[simp] def aInt : AVal -> AVal\n",
			"  | AVal.int n => AVal.int n\n",
			"  | AVal.str s => AVal.int (aParseIntChars (aSkipWs s.toList))\n",
			"  | AVal.float b => aUnmodelled \"int-float\" (AVal.float b)\n",
			"  | _ => AVal.err \"not-num\"\n",
			"\n",
		},
	)
}

// Alien's Minimal Formal Core Prelude (pure Lean 4 Init only, ZERO Mathlib, ZERO sorry, exact DecidableEq)
func xalEmitPrelude(modName any) any {
	return bytesConcat(
		[]any{
			"-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
			"namespace ",
			modName,
			"\n\n",
			xalEmitPreludeBody(),
		},
	)
}

// Returns the space-separated export list of all AlienPrelude declarations re-exported into each self-test namespace.
func xalEmitPreludeExports() any {
	return bytesConcat(
		[]any{
			"AVal decAVal decAValList decAValPairs aUnmodelled aUtdInt aTrue aBool aTruth aIsErr aTruth_aBool ",
			"aAdd aSub aMul aDiv aMod aFxModVal aFxHalf aIsFix aFxWrap aFxAddInt ",
			"aFxSubInt aFxMulInt aFxDivInt aFxModInt aFxAndInt aFxOrInt aFxXorInt aFxShlInt aFxShrInt aFxAdd ",
			"aFxSub aFxMul aFxDiv aFxMod aFxAnd aFxOr aFxXor aFxShl aFxShr aFxShlLit ",
			"aFxShrLit aLt aGt aLe aGe aNumEq aFxLt aFxGt aFxLe aFxGe ",
			"aFxEq aEq aPairListAny aPairListAll aF64ListEq aF32ListEq aValEq aValListEq aMapFwdEq aMapMemEq ",
			"aF64IsNaN aF32IsNaN aF64ListHasNaN aF32ListHasNaN aHasNaN aHasNaNList aHasNaNPairs aIsDataTagStr aHasDataTagIntCmp aHasDataTagIntCmpList aHasDataTagIntCmpMap aEqual aCaseHit aPatEq aPatAnd aPatOr aPatTake aPatDataTag aCons ",
			"aCar aListHeadOr aCdr aCadr aCddr aCaar aCdar aList aNull aNot ",
			"aPairp aNumP aSymP aStrP aVecP aI64VecP aF64VecP aF32VecP aI32VecP aU8VecP ",
			"aMapP aKeyEq aMapEmpty aMapGetList aMapGet aMapGetOrList aMapGetOr aMapRemoveList aMapPut aMapHasList ",
			"aMapHas aMapDel aMapLen aKeysDisjoint aMapGetList_remove_ne aMapGetOrList_remove_ne aMapHasList_remove_ne aVecRaw aVecRef aVecGetOr ",
			"aVecSet aVecLen aIn61 aIn64 aGuard aRet61 aGuardTy aGuardUnmodelled aGuardOptUnmodelled aIsFloat aIsStr aIsSym aIsPair aIsList aIsVec aIsPvec aIsMap aIsI64Vec aIsF64Vec aIsF32Vec aIsI32Vec aIsU8Vec aIsOpt aIsTuple aIsRawStruct aIsBoxedStruct aIsDataTag aI64VecMake aPairListToInts aI64VecFromList aI64VecLen ",
			"aI64VecRef aI64VecSet aSumInts aI64VecSum aI64VecLenTyped aI64VecMakeTyped aI64VecRefTyped aI64VecSetTyped aI64VecLenTyped_set aValToFloat ",
			"aValToF64Bits aF64VecRef aF64VecSet aIntToF32Bits aIntToF32Float aValToF32Bits aI32Wrap aU8Wrap aF32VecMake aPairListToF32Bits ",
			"aF32VecFromList aF32VecLen aF32VecRef aF32VecSet aF32VecAdd aF32VecScale aF32VecDot aF32VecSum aI32VecMake aPairListToI32s ",
			"aI32VecFromList aI32VecLen aI32VecRef aI32VecSet aI32VecAdd aI32VecDot aI32VecSum aU8VecMake aPairListToU8s aU8VecFromList ",
			"aU8VecLen aU8VecRef aU8VecSet aU8FindList aU8VecFind aU8VecSum aI32VecLenTyped aI32VecMakeTyped aI32VecRefTyped aI32VecSetTyped ",
			"aI32VecAddTyped aI32VecDotTyped aI32VecSumTyped aI32VecLenTyped_set aU8VecLenTyped aU8VecMakeTyped aU8VecRefTyped aU8VecSetTyped aU8VecLenTyped_set aU8VecFindTyped ",
			"aF32Cast aF32VecLenTyped aF32VecMakeTyped aF32VecRefTyped aF32VecSetTyped aF32VecLenTyped_set aF32VecAddTyped aF32VecScaleTyped aF32VecLenTyped_scale aF32VecDotTyped ",
			"aF32VecSumTyped aAppend aRevAcc aReverse aLenAcc aLength aNthNat aNth aAssocList aAssoc ",
			"aMemberList aMember aStrLen aStrAppend aFoldSym aSymToStr aStrToSym aNumToStr aSubstring aCharCodeAt ",
			"aLen aAt aPut aEscList aIsQuoteSym aSymBadChar aAllDigits aIntLike aSpanDig aSkipSign ",
			"aFloatTail aFloatFrac aFloatLike aSymNeedsBar aBarEsc aSymRepr aHasUnprintable aHasUnprintableList aPrint aPrintTail ",
			"aPrintItems aPrintItemsTail aStr aSym aSkipWs aDigitsAcc aParseIntChars aInt",
		},
	)
}

// Emits a self-test header importing the precompiled AlienPrelude .olean and re-exporting all prelude names into mod-name.
func xalEmitPreludeImport(modName any) any {
	return bytesConcat(
		[]any{
			"-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
			"import AlienPrelude\n\n",
			"namespace ",
			modName,
			"\n\n",
			"set_option linter.unusedVariables false\n\n",
			"open AlienPrelude\n",
			"export AlienPrelude (",
			xalEmitPreludeExports(),
			")\n",
			"namespace AVal\n",
			"export AlienPrelude.AVal (nil int float str sym pair vec rawStruct i64vec f64vec f32vec i32vec u8vec map err)\n",
			"end AVal\n\n",
		},
	)
}

// Extracts the struct-declaration map from the translator's 4-slot type environment vector.
func xalTenvSmap(tenv any) any {
	if (tenv == nil) {
		return nil
	} else {
		return alAt(tenv, 0)
	}
}

// Extracts the `data` ADT declaration map from the translator's type environment vector.
func xalTenvDmap(tenv any) any {
	if (tenv == nil) {
		return nil
	} else {
		return alAt(tenv, 1)
	}
}

// Extracts the constructor-variant lookup map from the translator's type environment vector.
func xalTenvVmap(tenv any) any {
	if (tenv == nil) {
		return nil
	} else {
		return alAt(tenv, 2)
	}
}

// Extracts the typed struct-operation dispatch map from the translator's type environment vector.
func xalTenvSop(tenv any) any {
	if (tenv == nil) {
		return nil
	} else {
		return alAt(tenv, 3)
	}
}

// Emits a list of quoted S-expression elements as Lean `AVal` datum expressions.
func xalEmitDatumList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalEmitDatumList(alTail(xs), alCons(xalEmitDatum(alHead(xs)), acc))
	}
}

// Translates a quoted Alien datum (scalar, symbol, vector literal, or pair tree) into a Lean `AVal` literal.
func xalEmitDatum(d any) any {
	if (d == nil) {
		return "AVal.nil"
	} else if alEq(d, true) {
		return "aTrue"
	} else if numberp(d) {
		return alCat("(AVal.int ", xalLeanInt(d), ")")
	} else if stringp(d) {
		return alCat("(AVal.str ", xalLeanStr(d), ")")
	} else if symbolp(d) {
		return alCat("(AVal.sym ", xalLeanStr(alStr(d)), ")")
	} else if vecp(d) {
		return alCat("(AVal.vec [", xalJoin(xalEmitDatumList(xalVecToList(d), nil), ", "), "])")
	} else if (pairp(d) && alEq(alHead(d), alSym("__xa_vec_lit")) && alTruthy(xalProperListP(alTail(d)))) {
		return alCat("(AVal.vec [", xalJoin(xalEmitDatumList(alTail(d), nil), ", "), "])")
	} else if pairp(d) {
		return alCat("(AVal.pair ", xalEmitDatum(alHead(d)), " ", xalEmitDatum(alTail(d)), ")")
	} else {
		return "AVal.nil"
	}
}

// Translates a list of argument expressions into Lean `AVal` expressions in source order.
func xalEmitExprList(xs any, nf any, intVars any, tenv any, bvars any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalEmitExprList(
			alTail(xs),
			nf,
			intVars,
			tenv,
			bvars,
			alCons(xalEmitExpr(alHead(xs), nf, intVars, tenv, bvars), acc),
		)
	}
}

// Left-folds a binary Lean function name over emitted argument strings for variadic operators.
func xalFoldLeft(op any, items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		return xalFoldLeft(op, alTail(items), alCat("(", op, " ", acc, " ", alHead(items), ")"))
	}
}

// Right-folds a binary Lean function name (such as `aAppend`) over a reversed argument list.
func xalFoldRightRev(op any, ritems any, acc any) any {
	if (ritems == nil) {
		return acc
	} else {
		return xalFoldRightRev(op, alTail(ritems), alCat("(", op, " ", alHead(ritems), " ", acc, ")"))
	}
}

// Emits sequential `progn`/`with-arena` expressions via chained Lean `let _ := ...;` bindings.
func xalEmitProgn(exprs any, nf any, intVars any, tenv any, bvars any) any {
	if (exprs == nil) {
		return "AVal.nil"
	} else if (alTail(exprs) == nil) {
		return xalEmitExpr(alHead(exprs), nf, intVars, tenv, bvars)
	} else {
		return alCat("(let _ := ", xalEmitExpr(alHead(exprs), nf, intVars, tenv, bvars), "; ", xalEmitProgn(alTail(exprs), nf, intVars, tenv, bvars), ")")
	}
}

// Emits short-circuiting `and` using `aTruth`, returning the final value or `AVal.nil`.
func xalEmitAnd(args any, nf any, intVars any, tenv any, bvars any) any {
	if (args == nil) {
		return "aTrue"
	} else if (alTail(args) == nil) {
		return xalEmitExpr(alHead(args), nf, intVars, tenv, bvars)
	} else {
		return alCat("(if aTruth ", xalEmitExpr(alHead(args), nf, intVars, tenv, bvars), " then ", xalEmitAnd(alTail(args), nf, intVars, tenv, bvars), " else AVal.nil)")
	}
}

// Emits short-circuiting `or`, binding each test to `__xal_or` so truthy operands evaluate once.
func xalEmitOr(args any, nf any, intVars any, tenv any, bvars any) any {
	if (args == nil) {
		return "AVal.nil"
	} else if (alTail(args) == nil) {
		return xalEmitExpr(alHead(args), nf, intVars, tenv, bvars)
	} else {
		return alCat("(let __xal_or := ", xalEmitExpr(alHead(args), nf, intVars, tenv, bvars), "; if aTruth __xal_or then __xal_or else ", xalEmitOr(alTail(args), nf, intVars, tenv, bvars), ")")
	}
}

// Recognizes an unshadowed `t` cond clause as an unconditional fallback branch.
func xalEmitCondDefaultP(test any, intVars any, tenv any, bvars any) any {
	return (alEq(test, true) && (!(alTruthy(member(test, bvars)))) && (!(alTruthy(member(test, intVars)))))
}

// Translates `cond` clauses into nested Lean `if aTruth ... then ... else ...` expressions.
func xalEmitCond(clauses any, nf any, intVars any, tenv any, bvars any) any {
	if (clauses == nil) {
		return "AVal.nil"
	} else {
		cl := alHead(clauses)
		test := alHead(cl)
		body := alTail(cl)
		isDef := xalEmitCondDefaultP(test, intVars, tenv, bvars)
		bstr := func() any {
			if (body == nil) {
				if alTruthy(isDef) {
					return "aTrue"
				} else {
					return xalEmitExpr(test, nf, intVars, tenv, bvars)
				}
			} else {
				return xalEmitProgn(body, nf, intVars, tenv, bvars)
			}
		}()
		if alTruthy(isDef) {
			return bstr
		} else {
			return alCat("(if aTruth ", xalEmitExpr(test, nf, intVars, tenv, bvars), " then ", bstr, " else ", xalEmitCond(alTail(clauses), nf, intVars, tenv, bvars), ")")
		}
	}
}

// Validates `case` clauses, rejecting improper key lists and multiple `else`/`t` defaults.
func xalValidCaseClausesP(cls any, seenDef any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && alTruthy(xalProperListP(cl)) && (xalProperListLen(cl) >= 2))) {
			return nil
		} else {
			k := alHead(cl)
			if (alEq(k, alSym("else")) || alEq(k, true)) {
				if alTruthy(seenDef) {
					return nil
				} else {
					return xalValidCaseClausesP(alTail(cls), true)
				}
			} else if (pairp(k) && (!alTruthy(xalProperListP(k)))) {
				return nil
			} else {
				return xalValidCaseClausesP(alTail(cls), seenDef)
			}
		}
	}
}

// Runtime `case` key semantics (observed): an atom key is one alternative, a list key is a set of
// alternatives (each compared with `equal`), nil / () is the empty set (never matches).
// Collects the alternative datums from a parenthesized `case` key list.
func xalCaseKeyList(xs any, acc any) any {
	if pairp(xs) {
		return xalCaseKeyList(alTail(xs), alCons(alHead(xs), acc))
	} else {
		return reverse(acc)
	}
}

// Normalizes a `case` clause key into its list of `equal`-matched alternatives (empty for `nil`).
func xalCaseKeyAlts(key any, acc any) any {
	if (key == nil) {
		return nil
	} else if pairp(key) {
		return xalCaseKeyList(key, acc)
	} else {
		return []any{key}
	}
}

// Emits nested `aCaseHit __xal_sc [...]` checks for `case` arms, short-circuiting on `else`/`t`.
func xalEmitCaseClauses(clauses any, nf any, intVars any, tenv any, bvars any) any {
	if (clauses == nil) {
		return "AVal.nil"
	} else {
		cl := alHead(clauses)
		key := alHead(cl)
		body := xalEmitProgn(alTail(cl), nf, intVars, tenv, bvars)
		if (alEq(key, alSym("else")) || alEq(key, true)) {
			return body
		} else {
			return alCat("(if aTruth (aCaseHit __xal_sc [", xalJoin(xalEmitDatumList(xalCaseKeyAlts(key, nil), nil), ", "), "])", " then ", body, " else ", xalEmitCaseClauses(alTail(clauses), nf, intVars, tenv, bvars), ")")
		}
	}
}

// Rebuilds a reversed `(list p1 p2 ...)` pattern into nested `(cons p1 (cons p2 nil))` patterns.
func xalDesugarListPatRev(rpats any, acc any) any {
	if (rpats == nil) {
		return acc
	} else {
		return xalDesugarListPatRev(alTail(rpats), []any{alSym("cons"), alHead(rpats), acc})
	}
}

// Desugars a `match` `(list ...)` pattern into nested `cons` patterns ending in `nil`.
func xalDesugarListPat(pats any) any {
	return xalDesugarListPatRev(reverse(pats), nil)
}

// Accumulates element-wise `aVecRef` pattern-match conditions across vector/struct/variant fields.
func xalAvalPatVecConds(pats any, sv any, idx any, vmap any, smap any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		acc1 := xalAvalPatConds(
			alHead(pats),
			alCat("(aVecRef ", sv, " (AVal.int ", alStr(idx), "))"),
			vmap,
			smap,
			acc,
		)
		return xalAvalPatVecConds(alTail(pats), sv, alWrap((idx + 1)), vmap, smap, acc1)
	}
}

// Combines a non-empty list of Lean `Option Bool` pattern-condition expressions using `aPatAnd`.
func xalAvalJoinPatConds(conds any) any {
	return xalFoldLeft("aPatAnd", alTail(conds), alHead(conds))
}

// Disjunctively combines per-alternative Lean `Option Bool` predicates for an `(or ...)` match pattern.
func xalAvalOrConds(alts any, sv any, vmap any, smap any, acc any) any {
	if (alts == nil) {
		return reverse(acc)
	} else {
		cs := reverse(xalAvalPatConds(alHead(alts), sv, vmap, smap, nil))
		cstr := func() any { if (cs == nil) { return "(some true)" }; return xalAvalJoinPatConds(cs) }()
		return xalAvalOrConds(alTail(alts), sv, vmap, smap, alCons(cstr, acc))
	}
}

// Compiles an Alien `match` pattern into Lean `Option Bool` predicates over the scrutinee (`none` means opaque/unmodelled).
func xalAvalPatConds(pat any, sv any, vmap any, smap any, acc any) any {
	if (pat == nil) {
		return alCons(alCat("(some (decide (", sv, " = AVal.nil)))"), acc)
	} else if alEq(pat, true) {
		return alCons(alCat("(some (decide (", sv, " = aTrue)))"), acc)
	} else if (numberp(pat) || stringp(pat)) {
		return alCons(alCat("(some (decide (", sv, " = ", xalEmitDatum(pat), ")))"), acc)
	} else if vecp(pat) {
		return alCons(alCat("(aPatEq ", sv, " ", xalEmitDatum(pat), ")"), acc)
	} else if symbolp(pat) {
		if alEq(pat, alSym("_")) {
			return acc
		} else if ((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
			vi := alGet(vmap, pat)
			tag := xalDataTag(alAt(vi, 0), alAt(vi, 1))
			c0 := alCat("(some (aTruth (aVecP ", sv, ")))")
			c1 := alCat("(some (decide (aVecLen ", sv, " = AVal.int 1)))")
			c2 := alCat("(aPatDataTag ", sv, " ", xalLeanStr(tag), ")")
			return alCons(c2, alCons(c1, alCons(c0, acc)))
		} else {
			return acc
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		hd := alHead(pat)
		args := alTail(pat)
		if (alEq(hd, alSym("quote")) && (xalProperListLen(args) == 1)) {
			return alCons(alCat("(aPatEq ", sv, " ", xalEmitDatum(alHead(args)), ")"), acc)
		} else if alEq(hd, alSym("__xa_vec_lit")) {
			return alCons(alCat("(aPatEq ", sv, " ", xalEmitDatum(pat), ")"), acc)
		} else if alEq(hd, alSym("or")) {
			if (args == nil) {
				return alCons("(some false)", acc)
			} else {
				aconds := xalAvalOrConds(args, sv, vmap, smap, nil)
				return alCons(xalFoldLeft("aPatOr", alTail(aconds), alHead(aconds)), acc)
			}
		} else if alEq(hd, alSym("list")) {
			return xalAvalPatConds(xalDesugarListPat(args), sv, vmap, smap, acc)
		} else if (alEq(hd, alSym("cons")) && (xalProperListLen(args) == 2)) {
			__th_1 := acc
			__th_2 := alCons(alCat("(some (aTruth (aPairp ", sv, ")))"), __th_1)
			__th_3 := xalAvalPatConds(nth(0, args), alCat("(aCar ", sv, ")"), vmap, smap, __th_2)
			return xalAvalPatConds(nth(1, args), alCat("(aCdr ", sv, ")"), vmap, smap, __th_3)
		} else if alEq(hd, alSym("vec")) {
			k := xalProperListLen(args)
			acc1 := alCons(alCat("(some (decide (aVecLen ", sv, " = AVal.int ", alStr(k), ")))"), alCons(alCat("(some (aTruth (aVecP ", sv, ")))"), acc))
			return xalAvalPatVecConds(args, sv, 0, vmap, smap, acc1)
		} else if ((!(vmap == nil)) && alHas(vmap, hd)) {
			vi := alGet(vmap, hd)
			k := xalProperListLen(alAt(vi, 2))
			if (!(xalProperListLen(args) == k)) {
				return alCons("(some false)", acc)
			} else {
				tag := xalDataTag(alAt(vi, 0), alAt(vi, 1))
				c0 := alCat("(some (aTruth (aVecP ", sv, ")))")
				c1 := alCat("(some (decide (aVecLen ", sv, " = AVal.int ", alStr(alWrap((k + 1))), ")))")
				c2 := alCat("(aPatDataTag ", sv, " ", xalLeanStr(tag), ")")
				return xalAvalPatVecConds(args, sv, 1, vmap, smap, alCons(c2, alCons(c1, alCons(c0, acc))))
			}
		} else if ((!(smap == nil)) && alHas(smap, hd)) {
			sr := alGet(smap, hd)
			k := xalProperListLen(alAt(sr, 1))
			if (!(xalProperListLen(args) == k)) {
				return alCons("(some false)", acc)
			} else {
				gpred := xalStructGuardPred(hd, sr)
				c0 := alCat("(some (", gpred, " ", sv, "))")
				return xalAvalPatVecConds(args, sv, 1, vmap, smap, alCons(c0, acc))
			}
		} else {
			return alCons("(some false)", acc)
		}
	} else {
		return alCons("(some false)", acc)
	}
}

// Accumulates `aVecRef` field bindings for sub-patterns of a vector, struct, or data-variant pattern.
func xalAvalPatVecBinds(pats any, sv any, idx any, vmap any, smap any, bnds any, bvs any) any {
	if (pats == nil) {
		return alCons(bnds, bvs)
	} else {
		res := xalAvalPatBinds(
			alHead(pats),
			alCat("(aVecRef ", sv, " (AVal.int ", alStr(idx), "))"),
			vmap,
			smap,
			bnds,
			bvs,
		)
		return xalAvalPatVecBinds(alTail(pats), sv, alWrap((idx + 1)), vmap, smap, alHead(res), alTail(res))
	}
}

// Extracts Lean `(var . scrutinee-projection)` bindings introduced by a `match` pattern (an `else` left after
// `xal-mnorm-pat` binds like any variable).
func xalAvalPatBinds(pat any, sv any, vmap any, smap any, bnds any, bvs any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return alCons(bnds, bvs)
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) ||
			((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil))) {
			return alCons(bnds, bvs)
		} else {
			return alCons(alCons(alCons(xalLeanVar(pat), sv), bnds), alCons(pat, bvs))
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		hd := alHead(pat)
		args := alTail(pat)
		if alEq(hd, alSym("quote")) {
			return alCons(bnds, bvs)
		} else if alEq(hd, alSym("list")) {
			return xalAvalPatBinds(xalDesugarListPat(args), sv, vmap, smap, bnds, bvs)
		} else if (alEq(hd, alSym("cons")) && (xalProperListLen(args) == 2)) {
			r1 := xalAvalPatBinds(nth(0, args), alCat("(aCar ", sv, ")"), vmap, smap, bnds, bvs)
			return xalAvalPatBinds(nth(1, args), alCat("(aCdr ", sv, ")"), vmap, smap, alHead(r1), alTail(r1))
		} else if alEq(hd, alSym("vec")) {
			return xalAvalPatVecBinds(args, sv, 0, vmap, smap, bnds, bvs)
		} else if (((!(vmap == nil)) && alHas(vmap, hd)) || ((!(smap == nil)) && alHas(smap, hd))) {
			return xalAvalPatVecBinds(args, sv, 1, vmap, smap, bnds, bvs)
		} else {
			return alCons(bnds, bvs)
		}
	} else {
		return alCons(bnds, bvs)
	}
}

// Wraps an emitted match arm body in nested Lean `let` bindings for all pattern variables.
func xalAvalWrapBindsRev(rbnds any, bstr any) any {
	if (rbnds == nil) {
		return bstr
	} else {
		b := alHead(rbnds)
		return xalAvalWrapBindsRev(
			alTail(rbnds),
			alCat("(let ", alHead(b), " := ", alTail(b), "; ", bstr, ")"),
		)
	}
}

// Reports whether any sub-pattern in an `(or ...)` list matches a declared `data` ADT constructor.
func xalPatListHasAdtP(pats any, vmap any) any {
	if (pats == nil) {
		return nil
	} else if alTruthy(xalPatHasAdtP(alHead(pats), vmap)) {
		return true
	} else {
		return xalPatListHasAdtP(alTail(pats), vmap)
	}
}

// Checks whether a single pattern references a `data` variant constructor (including inside `or`).
func xalPatHasAdtP(pat any, vmap any) any {
	if (symbolp(pat) &&
		(!(alEq(pat, true))) &&
		(!(alEq(pat, alSym("else")))) &&
		(!(alEq(pat, alSym("_")))) &&
		alHas(vmap, pat)) {
		return true
	} else if (pairp(pat) &&
		symbolp(alHead(pat)) &&
		alTruthy(xalnTagP(pat, alSym("or"))) &&
		alTruthy(xalProperListP(pat))) {
		return xalPatListHasAdtP(alTail(pat), vmap)
	} else if (pairp(pat) && symbolp(alHead(pat)) && alHas(vmap, alHead(pat))) {
		return true
	} else {
		return nil
	}
}

// Detects ADT matches so a bare `t` arm acts as a wildcard fallback matching compiler semantics.
func xalMatchHasAdtP(clauses any, vmap any) any {
	if ((clauses == nil) || (vmap == nil)) {
		return nil
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return xalMatchHasAdtP(alTail(clauses), vmap)
		} else if alTruthy(xalPatHasAdtP(alHead(cl), vmap)) {
			return true
		} else {
			return xalMatchHasAdtP(alTail(clauses), vmap)
		}
	}
}

// Recognizes a bare `t` alternative of an `(or ...)` pattern: a literal `t`, never an ADT wildcard (an `else`
// alternative is an ordinary binder).
func xalPatOrLitTP(pat any) any {
	return alEq(pat, true)
}

// Tags each match clause with whether it originated from an expanded `(or ...)` pattern.
func xalTagMatchClauses(clauses any, fromOr any, acc any) any {
	if (clauses == nil) {
		return reverse(acc)
	} else {
		return xalTagMatchClauses(alTail(clauses), fromOr, alCons([]any{alHead(clauses), fromOr}, acc))
	}
}

// Expands an `(or p1 p2 ...)` arm into individual tagged clauses so `t`/`else` inside `or` stays literal.
func xalMatchExpandOrTaggedRev(ralts any, restCl any, rest any) any {
	if (ralts == nil) {
		return rest
	} else {
		return xalMatchExpandOrTaggedRev(
			alTail(ralts),
			restCl,
			alCons([]any{alCons(alHead(ralts), restCl), true}, rest),
		)
	}
}

// Expands reversed `(or ...)` pattern alternatives into separate clauses sharing the same guard and body.
func xalMatchExpandOrClausesRev(ralts any, restCl any, rest any) any {
	if (ralts == nil) {
		return rest
	} else {
		return xalMatchExpandOrClausesRev(alTail(ralts), restCl, alCons(alCons(alHead(ralts), restCl), rest))
	}
}

// Flattens nested top-level `(or ...)` alternatives in order, as the runtime does: `(or (or a b) c)` = `(or a b c)`.
func xalOrPatFlatAlts(pats any, acc any) any {
	if (pats == nil) {
		return reverse(acc)
	} else if (pairp(alHead(pats)) &&
		alTruthy(xalProperListP(alHead(pats))) &&
		alTruthy(xalnTagP(alHead(pats), alSym("or")))) {
		return xalOrPatFlatAlts(alTail(pats), xalRevAppend(xalOrPatFlatAlts(cdar(pats), nil), acc))
	} else {
		return xalOrPatFlatAlts(alTail(pats), alCons(alHead(pats), acc))
	}
}

// One masked 32-bit FNV-1a mixing step; the mask keeps every intermediate inside the 61-bit fixnum range.
func xalDigestStep(h any, b any, p any) any {
	return (alWrap(((h ^ b) * p)) & 4294967295)
}

// Folds every byte of `s` into four independent 32-bit lanes (distinct primes) so unrelated emitted text
// practically never shares a digest.
func xalDigestBytes(s any, i any, n any, h0 any, h1 any, h2 any, h3 any) any {
	if (i >= n) {
		return []any{h0, h1, h2, h3}
	} else {
		b := alAt(s, i)
		return xalDigestBytes(
			s,
			alWrap((i + 1)),
			n,
			xalDigestStep(h0, b, 16777619),
			xalDigestStep(h1, b, 16777639),
			xalDigestStep(h2, b, 16777213),
			xalDigestStep(h3, b, 16777259),
		)
	}
}

// Digests one match arm's condition, body and fallthrough text into a short decimal tag; the three byte lengths
// are carried in the tag so no other fragment triple can re-associate into the same digest input.
func xalArmDigest(cstr any, bstr any, rstr any) any {
	h0 := xalDigestBytes(cstr, 0, alLen(cstr), 2166136261, 2166136287, 2166136243, 2166136301)
	h1 := xalDigestBytes(bstr, 0, alLen(bstr), alAt(h0, 0), alAt(h0, 1), alAt(h0, 2), alAt(h0, 3))
	h2 := xalDigestBytes(rstr, 0, alLen(rstr), alAt(h1, 0), alAt(h1, 1), alAt(h1, 2), alAt(h1, 3))
	return alCat(alStr(alLen(cstr)), "-", alStr(alLen(bstr)), "-", alStr(alLen(rstr)), "-", alStr(alAt(h2, 0)), "-", alStr(alAt(h2, 1)), "-", alStr(alAt(h2, 2)), "-", alStr(alAt(h2, 3)))
}

// Builds one Lean `match` arm test: a decided pattern result picks the arm body or the fallthrough outright, while an
// undecidable (`none`) result keeps BOTH branches live behind the kernel-opaque `aUnmodelled` marker. Collapsing the
// `none` case to the marker alone would discard every free variable of the arm body, guard and fallthrough, letting
// the kernel prove unrelated calls equal. `dstr` is the fallthrough text folded into the digest (the emitted `rstr`
// may be a thunk call), so arms differing only in body or fallthrough never share one opaque condition.
func xalMatchPatTestAs(cstr any, bstr any, dstr any, rstr any) any {
	return alCat("(if aTruth (aPatTake ", cstr, " (aUnmodelled \"match:", xalArmDigest(cstr, bstr, dstr), "\" __xal_m)) then ", bstr, " else ", rstr, ")")
}

// Emits an arm test whose fallthrough text is also the digested fallthrough.
func xalMatchPatTest(cstr any, bstr any, rstr any) any {
	return xalMatchPatTestAs(cstr, bstr, rstr, rstr)
}

// Lowers the alternatives of a guarded `(or ...)` clause (F2): a failed pattern tries the next alternative, but the
// guard runs once, for the first matching alternative, and on failure calls `__xal_ofall` (the clauses after the
// whole `or` clause) exactly like the runtime, instead of retrying the guard on later alternatives.
func xalEmitOrGuardAlts(alts any, guard any, body any, nf any, intVars any, tenv any, bvars any) any {
	if (alts == nil) {
		return "__xal_ofall ()"
	} else {
		pat := alHead(alts)
		vmap := xalTenvVmap(tenv)
		smap := xalTenvSmap(tenv)
		isWild := alEq(pat, alSym("_"))
		conds := func() any { if alTruthy(isWild) { return nil }; return reverse(xalAvalPatConds(pat, "__xal_m", vmap, smap, nil)) }()
		bres := func() any { if alTruthy(isWild) { return alCons(nil, nil) }; return xalAvalPatBinds(pat, "__xal_m", vmap, smap, nil, nil) }()
		newBvs := xalAppendFast(alTail(bres), bvars)
		iv2 := xalRemoveSyms(alTail(bres), intVars)
		arm := xalAvalWrapBindsRev(
			alHead(bres),
			alCat("(if aTruth ", xalEmitExpr(guard, nf, iv2, tenv, newBvs), " then ", xalEmitProgn(body, nf, iv2, tenv, newBvs), " else __xal_ofall ())"),
		)
		if (conds == nil) {
			return arm
		} else {
			cstr := xalAvalJoinPatConds(conds)
			rstr := xalEmitOrGuardAlts(alTail(alts), guard, body, nf, intVars, tenv, bvars)
			return xalMatchPatTest(cstr, arm, rstr)
		}
	}
}

// Distributes nested `(or ...)` patterns inside constructor arguments into flat alternatives (bounded by `cap`).
func xalDistPatOr(pat any, cap_2 any) any {
	if (cap_2 <= 0) {
		return []any{pat}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && alEq(alHead(pat), alSym("or"))) {
		return xalDistPatOrAlts(alTail(pat), cap_2, nil)
	} else if (pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		(!(alEq(alHead(pat), alSym("quote")))) &&
		(!(alEq(alHead(pat), alSym("__xa_vec_lit"))))) {
		argLists := xalDistPatArgs(alTail(pat), cap_2)
		return xalWrapCtorArgLists(alHead(pat), argLists, nil)
	} else {
		return []any{pat}
	}
}

// Flattens alternatives of an `(or ...)` pattern during nested-`or` distribution.
func xalDistPatOrAlts(alts any, cap_2 any, acc any) any {
	if ((alts == nil) || (cap_2 <= 0)) {
		return reverse(acc)
	} else {
		xs := xalDistPatOr(alHead(alts), cap_2)
		n := xalProperListLen(xs)
		return xalDistPatOrAlts(alTail(alts), alWrap((cap_2 - n)), xalRevAppend(xs, acc))
	}
}

// Cartesian-expands constructor argument lists containing nested `(or ...)` patterns up to `cap`.
func xalDistPatArgs(args any, cap_2 any) any {
	if (args == nil) {
		return []any{nil}
	} else {
		heads := xalDistPatOr(alHead(args), cap_2)
		tails := xalDistPatArgs(alTail(args), cap_2)
		return xalCartConsPats(heads, tails, cap_2, nil)
	}
}

// Prepends each head pattern onto every tail pattern list up to `cap` total rows.
func xalCartConsPats(heads any, tails any, cap_2 any, acc any) any {
	if ((heads == nil) || (cap_2 <= 0)) {
		return reverse(acc)
	} else {
		row := xalConsEachTail(alHead(heads), tails, cap_2, nil)
		n := xalProperListLen(row)
		return xalCartConsPats(alTail(heads), tails, alWrap((cap_2 - n)), xalRevAppend(row, acc))
	}
}

// Prepends one head pattern onto each tail list up to `cap` entries.
func xalConsEachTail(h any, tails any, cap_2 any, acc any) any {
	if ((tails == nil) || (cap_2 <= 0)) {
		return reverse(acc)
	} else {
		return xalConsEachTail(h, alTail(tails), alWrap((cap_2 - 1)), alCons(alCons(h, alHead(tails)), acc))
	}
}

// Wraps each distributed constructor argument list back with its constructor head symbol.
func xalWrapCtorArgLists(hd any, argLists any, acc any) any {
	if (argLists == nil) {
		return reverse(acc)
	} else {
		return xalWrapCtorArgLists(hd, alTail(argLists), alCons(alCons(hd, alHead(argLists)), acc))
	}
}

// Compiles `match` clauses (including `:when` guards and `or` patterns) into Lean conditionals with fallthrough thunks.
func xalEmitMatchClauses(clauses any, nf any, intVars any, tenv any, bvars any, isAdt any) any {
	if (clauses == nil) {
		return "AVal.nil"
	} else {
		item := alHead(clauses)
		cl := func() any { if vecp(item) { return alAt(item, 0) }; return item }()
		fromOr := func() any { if vecp(item) { return alAt(item, 1) }; return nil }()
		sr := xalSplitMatchClause(cl)
		if (alAt(sr, 0) == nil) {
			return xalEmitMatchClauses(alTail(clauses), nf, intVars, tenv, bvars, isAdt)
		} else {
			pat := alAt(sr, 1)
			hasg := alAt(sr, 2)
			guard := alAt(sr, 3)
			body0 := alAt(sr, 4)
			body := func() any { if (body0 == nil) { return []any{nil} }; return body0 }()
			topOr := alAnd(
				pairp(pat),
				func() any {
					return alAnd(xalProperListP(pat), func() any { return xalnTagP(pat, alSym("or")) })
				},
			)
			nestedOr := alAnd((!alTruthy(topOr)), func() any { return xalPatHasOrP(pat) })
			if (alTruthy(topOr) || alTruthy(nestedOr)) {
				alts := func() any { if alTruthy(topOr) { return alTail(pat) }; return xalDistPatOr(pat, 64) }()
				if (alts == nil) {
					return xalEmitMatchClauses(alTail(clauses), nf, intVars, tenv, bvars, isAdt)
				} else if alTruthy(hasg) {
					return alCat("(let __xal_ofall := fun (_ : Unit) => ", xalEmitMatchClauses(alTail(clauses), nf, intVars, tenv, bvars, isAdt), "; ", xalEmitOrGuardAlts(xalOrPatFlatAlts(alts, nil), guard, body, nf, intVars, tenv, bvars), ")")
				} else {
					return xalEmitMatchClauses(
						xalMatchExpandOrTaggedRev(reverse(alts), alTail(cl), alTail(clauses)),
						nf,
						intVars,
						tenv,
						bvars,
						isAdt,
					)
				}
			} else {
				vmap := xalTenvVmap(tenv)
				smap := xalTenvSmap(tenv)
				isWild := alOr(
					alEq(pat, alSym("_")),
					func() any {
						return alAnd(
							(!alTruthy(fromOr)),
							func() any {
								return alAnd(alEq(pat, true), func() any { return isAdt })
							},
						)
					},
				)
				conds := func() any { if alTruthy(isWild) { return nil }; return reverse(xalAvalPatConds(pat, "__xal_m", vmap, smap, nil)) }()
				bres := func() any { if alTruthy(isWild) { return alCons(nil, nil) }; return xalAvalPatBinds(pat, "__xal_m", vmap, smap, nil, nil) }()
				rbnds := alHead(bres)
				newBvs := xalAppendFast(alTail(bres), bvars)
				iv2 := xalRemoveSyms(alTail(bres), intVars)
				rawBstr := xalEmitProgn(body, nf, iv2, tenv, newBvs)
				if alTruthy(hasg) {
					gstr := xalEmitExpr(guard, nf, iv2, tenv, newBvs)
					nextStr := xalEmitMatchClauses(alTail(clauses), nf, intVars, tenv, bvars, isAdt)
					gbody := xalAvalWrapBindsRev(
						rbnds,
						alCat("(if aTruth ", gstr, " then ", rawBstr, " else __xal_fall ())"),
					)
					return alCat("(let __xal_fall := fun (_ : Unit) => ", nextStr, "; ", func() any {
						if (conds == nil) {
							return gbody
						} else {
							cstr := xalAvalJoinPatConds(conds)
							return xalMatchPatTestAs(cstr, gbody, nextStr, "__xal_fall ()")
						}
					}(), ")")
				} else {
					bstr := xalAvalWrapBindsRev(rbnds, rawBstr)
					if (conds == nil) {
						return bstr
					} else {
						cstr := xalAvalJoinPatConds(conds)
						rstr := xalEmitMatchClauses(alTail(clauses), nf, intVars, tenv, bvars, isAdt)
						return xalMatchPatTest(cstr, bstr, rstr)
					}
				}
			}
		}
	}
}

// Translates a `match` form into Lean, propagating `AVal.err` scrutinees before testing pattern arms.
func xalEmitMatch(scrut any, clauses any, nf any, intVars any, tenv any, bvars any) any {
	isAdt := xalMatchHasAdtP(clauses, xalTenvVmap(tenv))
	return alCat("(let __xal_m := ", xalEmitExpr(scrut, nf, intVars, tenv, bvars), "; if aIsErr __xal_m then __xal_m else ", xalEmitMatchClauses(xalTagMatchClauses(clauses, nil, nil), nf, intVars, tenv, bvars, isAdt), ")")
}

// Removes every occurrence of a shadowed symbol from a variable list (such as `int-vars`).
func xalRemoveSym(sym any, xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalRemoveSym(
			sym,
			alTail(xs),
			func() any { if alTruthy(xalnTagP(xs, sym)) { return acc }; return alCons(alHead(xs), acc) }(),
		)
	}
}

// Removes a list of newly bound symbols from an outer variable list to preserve lexical shadowing.
func xalRemoveSyms(syms any, xs any) any {
	if ((syms == nil) || (xs == nil)) {
		return xs
	} else {
		return xalRemoveSyms(alTail(syms), xalRemoveSym(alHead(syms), xs, nil))
	}
}

// Emits sequential `let*` bindings as nested Lean `let` expressions while tracking shadowed vars.
func xalEmitLetStar(binds any, body any, nf any, intVars any, tenv any, bvars any) any {
	if (binds == nil) {
		return xalEmitProgn(body, nf, intVars, tenv, bvars)
	} else {
		b := alHead(binds)
		vsym := xalLetLhsSym(alHead(b))
		vname := xalLeanVar(vsym)
		vexpr := xalEmitExpr(alHead(alTail(b)), nf, intVars, tenv, bvars)
		iv2 := xalRemoveSym(vsym, intVars, nil)
		return alCat("(let ", vname, " := ", vexpr, "; ", xalEmitLetStar(alTail(binds), body, nf, iv2, tenv, alCons(vsym, bvars)), ")")
	}
}

// Collects encoded Lean local parameter names for a parallel `let` binding header.
func xalLetParamNames(binds any, acc any) any {
	if (binds == nil) {
		return reverse(acc)
	} else {
		return xalLetParamNames(alTail(binds), alCons(xalLeanVar(xalLetLhsSym(alHead(alHead(binds)))), acc))
	}
}

// Emits all parallel `let` initializer expressions under the outer lexical environment.
func xalLetValExprs(binds any, nf any, intVars any, tenv any, bvars any, acc any) any {
	if (binds == nil) {
		return reverse(acc)
	} else {
		return xalLetValExprs(
			alTail(binds),
			nf,
			intVars,
			tenv,
			bvars,
			alCons(xalEmitExpr(alHead(alTail(alHead(binds))), nf, intVars, tenv, bvars), acc),
		)
	}
}

// Translates parallel `let`/`par-let` as an immediately applied Lean lambda so bindings do not see each other.
func xalEmitLet(binds any, body any, nf any, intVars any, tenv any, bvars any) any {
	if (binds == nil) {
		return xalEmitProgn(body, nf, intVars, tenv, bvars)
	} else if (alTail(binds) == nil) {
		return xalEmitLetStar(binds, body, nf, intVars, tenv, bvars)
	} else {
		pnames := xalLetParamNames(binds, nil)
		vexprs := xalLetValExprs(binds, nf, intVars, tenv, bvars, nil)
		bns := xalBindNames(binds, nil)
		bvars2 := xalAppendFast(bns, bvars)
		iv2 := xalRemoveSyms(bns, intVars)
		bstr := xalEmitProgn(body, nf, iv2, tenv, bvars2)
		return alCat("((fun ", xalJoin(pnames, " "), " => ", bstr, ") ", xalJoin(vexprs, " "), ")")
	}
}

// Emits `__xal_mvN` temporary `let` bindings for each produced value of a `mv-let`/`bind` form.
func xalEmitMvTmpBinds(es any, idx any, acc any) any {
	if (es == nil) {
		return reverse(acc)
	} else {
		return xalEmitMvTmpBinds(
			alTail(es),
			alWrap((idx + 1)),
			alCons(alCat("let __xal_mv", alStr(idx), " := ", alHead(es), "; "), acc),
		)
	}
}

// Runtime semantics (observed): the first variable gets the producer's first value, the remaining
// variables get the remaining values of a literal (values ...) producer or nil; a producer that is not a
// (values ...) form yields exactly one value.  Extra values are ignored, missing ones are nil.
func xalEmitMvVars(vars any, idx any, nvals any, bstr any) any {
	if (vars == nil) {
		return bstr
	} else {
		v := xalLeanVar(alHead(vars))
		return alCat("(let ", v, " := ", func() any { if (idx < nvals) { return alCat("__xal_mv", alStr(idx)) }; return "AVal.nil" }(), "; ", xalEmitMvVars(alTail(vars), alWrap((idx + 1)), nvals, bstr), ")")
	}
}

// Collects Lean `aIsDataTag` disjunct strings for every variant of an ADT declaration.
func xalAvalDataTagPreds(tname any, vs any, acc any) any {
	if (vs == nil) {
		return reverse(acc)
	} else {
		v := alHead(vs)
		tag := xalDataTag(tname, alAt(v, 0))
		ar := xalProperListLen(alAt(v, 1))
		return xalAvalDataTagPreds(
			tname,
			alTail(vs),
			alCons(alCat("aIsDataTag ", xalLeanStr(tag), " ", alStr(ar), " __xal_v"), acc),
		)
	}
}

// Maps an Alien type expression to its Lean `AVal -> Bool` runtime guard predicate (nil when no runtime check exists).
func xalAvalTypePredFn(ty any, tenv any) any {
	smap := xalTenvSmap(tenv)
	dmap := xalTenvDmap(tenv)
	tps := func() any { if ((!(tenv == nil)) && (alLen(tenv) >= 5)) { return alAt(tenv, 4) }; return nil }()
	if (ty == nil) {
		return nil
	} else if symbolp(ty) {
		if ((!(tps == nil)) && (!(member(ty, tps) == nil))) {
			return nil
		} else {
			s := xalUnbangTypeStr(ty)
			if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
				return "aIn61"
			} else if (alEqual(s, "f64") || alEqual(s, "float")) {
				return "aIsFloat"
			} else if (alEqual(s, "str") || alEqual(s, "string")) {
				return "aIsStr"
			} else if (alEqual(s, "sym") || alEqual(s, "symbol")) {
				return "aIsSym"
			} else if (alEqual(s, "bool") || alEqual(s, "boolean") || alEqual(s, "any") || alEqual(s, "val")) {
				return nil
			} else if alEqual(s, "pair") {
				return "aIsPair"
			} else if alEqual(s, "list") {
				return "aIsList"
			} else if (alEqual(s, "vec") || alEqual(s, "vector")) {
				return "aIsVec"
			} else if alEqual(s, "pvec") {
				return "aIsPvec"
			} else if alEqual(s, "map") {
				return "aIsMap"
			} else if alEqual(s, "i64-vec") {
				return "aIsI64Vec"
			} else if alEqual(s, "f64-vec") {
				return "aIsF64Vec"
			} else if alEqual(s, "f32-vec") {
				return "aIsF32Vec"
			} else if alEqual(s, "i32-vec") {
				return "aIsI32Vec"
			} else if alEqual(s, "u8-vec") {
				return "aIsU8Vec"
			} else if ((!(smap == nil)) && alHas(smap, ty)) {
				return xalStructGuardPred(ty, alGet(smap, ty))
			} else if ((!(dmap == nil)) && alHas(dmap, ty)) {
				disjs := xalAvalDataTagPreds(ty, alAt(alGet(dmap, ty), 1), nil)
				if (disjs == nil) {
					return "(fun _ => false)"
				} else {
					return alCat("(fun __xal_v => ", xalJoin(disjs, " || "), ")")
				}
			} else {
				return nil
			}
		}
	} else if (pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		args := alTail(ty)
		s := xalUnbangTypeStr(alHead(ty))
		if alEqual(s, "?") {
			ip := xalAvalTypePredFn(alHead(args), tenv)
			if (ip == nil) {
				return nil
			} else {
				return alCat("(aIsOpt ", ip, ")")
			}
		} else if alEqual(s, "tuple") {
			return alCat("(aIsTuple ", alStr(xalProperListLen(args)), ")")
		} else if alEqual(s, "list") {
			return "aIsList"
		} else if alEqual(s, "pair") {
			return "aIsPair"
		} else if (alEqual(s, "vec") || alEqual(s, "vector")) {
			return "aIsVec"
		} else if alEqual(s, "pvec") {
			return "aIsPvec"
		} else if alEqual(s, "map") {
			return "aIsMap"
		} else if alEqual(s, "struct") {
			nm := func() any { if pairp(args) { return alHead(args) }; return nil }()
			if (symbolp(nm) &&
				(((!(smap == nil)) && alHas(smap, nm)) || ((!(dmap == nil)) && alHas(dmap, nm)))) {
				return xalAvalTypePredFn(nm, tenv)
			} else {
				return nil
			}
		} else if ((!(smap == nil)) && alHas(smap, hd)) {
			return xalStructGuardPred(hd, alGet(smap, hd))
		} else if ((!(dmap == nil)) && alHas(dmap, hd)) {
			disjs := xalAvalDataTagPreds(hd, alAt(alGet(dmap, hd), 1), nil)
			if (disjs == nil) {
				return "(fun _ => false)"
			} else {
				return alCat("(fun __xal_v => ", xalJoin(disjs, " || "), ")")
			}
		} else {
			return "(fun _ => false)"
		}
	} else {
		return "(fun _ => false)"
	}
}

// Wraps `body-expr` with an AOT-faithful runtime type guard on `val-expr` for type `ty`, using `aGuard` for
// bare `i64` (preserving `"i64-range"`), `aGuardTy` for boolean checks (including distinct `AVal.rawStruct` vs
// plain `AVal.vec` tuple/struct checks), and kernel-opaque `aGuardUnmodelled` for unmodeled runtime tags.
func xalAvalWrapValGuard(ty any, valExpr any, bodyExpr any, tenv any, allowBig any) any {
	smap := xalTenvSmap(tenv)
	dmap := xalTenvDmap(tenv)
	tps := func() any { if ((!(tenv == nil)) && (alLen(tenv) >= 5)) { return alAt(tenv, 4) }; return nil }()
	u := xalUnwrapOptType(ty, nil)
	isOpt := alHead(u)
	inner := xalUnwrapStructType(alTail(u), tenv)
	unmFn := func() any { if alTruthy(isOpt) { return "aGuardOptUnmodelled" }; return "aGuardUnmodelled" }()
	if (inner == nil) {
		return bodyExpr
	} else if symbolp(inner) {
		if ((!(tps == nil)) && (!(member(inner, tps) == nil))) {
			return bodyExpr
		} else {
			s := xalUnbangTypeStr(inner)
			if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
				if alTruthy(isOpt) {
					return alCat("(aGuardTy (aIsOpt aIn61 ", valExpr, ") ", valExpr, " ", bodyExpr, ")")
				} else {
					return alCat("(aGuard (", func() any { if alTruthy(allowBig) { return "aIn64" }; return "aIn61" }(), " ", valExpr, ") ", bodyExpr, ")")
				}
			} else if (alEqual(s, "bool") || alEqual(s, "boolean") || alEqual(s, "any") || alEqual(s, "val")) {
				return bodyExpr
			} else if (alEqual(s, "fn") ||
				alEqual(s, "function") ||
				alEqual(s, "slice") ||
				alEqual(s, "pid") ||
				alEqual(s, "future")) {
				return alCat("(", unmFn, " ", xalLeanStr(alCat("guard-", s)), " ", valExpr, " ", bodyExpr, ")")
			} else {
				p := xalAvalTypePredFn(inner, tenv)
				if (p == nil) {
					return alCat("(", unmFn, " \"guard-unknown\" ", valExpr, " ", bodyExpr, ")")
				} else if alTruthy(isOpt) {
					return alCat("(aGuardTy (aIsOpt ", p, " ", valExpr, ") ", valExpr, " ", bodyExpr, ")")
				} else {
					return alCat("(aGuardTy (", p, " ", valExpr, ") ", valExpr, " ", bodyExpr, ")")
				}
			}
		}
	} else if (pairp(inner) && alTruthy(xalProperListP(inner)) && symbolp(alHead(inner))) {
		hd := alHead(inner)
		args := alTail(inner)
		s := xalUnbangTypeStr(alHead(inner))
		if (alEqual(s, "values") || alEqual(s, "struct")) {
			return bodyExpr
		} else if alEqual(s, "tuple") {
			n := xalProperListLen(args)
			if alTruthy(isOpt) {
				return alCat("(aGuardTy (aIsOpt (aIsTuple ", alStr(n), ") ", valExpr, ") ", valExpr, " ", bodyExpr, ")")
			} else {
				return alCat("(aGuardTy (aIsTuple ", alStr(n), " ", valExpr, ") ", valExpr, " ", bodyExpr, ")")
			}
		} else if (alEqual(s, "fn") || alEqual(s, "function") || alEqual(s, "future")) {
			return alCat("(", unmFn, " ", xalLeanStr(alCat("guard-", s)), " ", valExpr, " ", bodyExpr, ")")
		} else if (alEqual(s, "list") ||
			alEqual(s, "pair") ||
			alEqual(s, "vec") ||
			alEqual(s, "vector") ||
			alEqual(s, "pvec") ||
			alEqual(s, "map") ||
			((!(smap == nil)) && alHas(smap, hd)) ||
			((!(dmap == nil)) && alHas(dmap, hd))) {
			p := xalAvalTypePredFn(inner, tenv)
			if (p == nil) {
				return alCat("(", unmFn, " \"guard-unknown\" ", valExpr, " ", bodyExpr, ")")
			} else if alTruthy(isOpt) {
				return alCat("(aGuardTy (aIsOpt ", p, " ", valExpr, ") ", valExpr, " ", bodyExpr, ")")
			} else {
				return alCat("(aGuardTy (", p, " ", valExpr, ") ", valExpr, " ", bodyExpr, ")")
			}
		} else {
			return alCat("(", unmFn, " \"guard-unknown\" ", valExpr, " ", bodyExpr, ")")
		}
	} else {
		return alCat("(", unmFn, " \"guard-unknown\" ", valExpr, " ", bodyExpr, ")")
	}
}

// Wraps `body-expr` with parameter or field runtime guards in order for parallel `(names, types)` lists.
func xalAvalWrapParamsGuards(names any, types any, bodyExpr any, tenv any, allowBig any) any {
	if ((names == nil) || (!pairp(types))) {
		return bodyExpr
	} else {
		inner := xalAvalWrapParamsGuards(alTail(names), alTail(types), bodyExpr, tenv, allowBig)
		return xalAvalWrapValGuard(alHead(types), alHead(names), inner, tenv, allowBig)
	}
}

// Wraps a `def`, `lambda`, or struct getter return expression with an AOT-faithful single-evaluation runtime type guard (using `aRet61` for bare `i64`).
func xalAvalWrapRetGuardDef(retTy any, bstr any, tenv any) any {
	if (retTy == nil) {
		return bstr
	} else if alTruthy(xalI64TypeP(retTy)) {
		return alCat("(aRet61 ", bstr, ")")
	} else {
		g := xalAvalWrapValGuard(retTy, "__xal_ret", "__xal_ret", tenv, nil)
		if alEqual(g, "__xal_ret") {
			return bstr
		} else {
			return alCat("(let __xal_ret := ", bstr, "; ", g, ")")
		}
	}
}

// Translates `mv-let`/`bind`, binding multiple values from a direct `(values ...)` producer with zero runtime guards (matching AOT).
func xalEmitMvLet(vars any, prod any, body any, nf any, intVars any, tenv any, bvars any) any {
	vs := xalMvBinderSyms(vars, nil)
	litVals := alAnd(
		pairp(prod),
		func() any {
			return alAnd(xalnTagP(prod, alSym("values")), func() any { return xalProperListP(prod) })
		},
	)
	pes := func() any { if alTruthy(litVals) { return xalEmitExprList(alTail(prod), nf, intVars, tenv, bvars, nil) }; return []any{xalEmitExpr(prod, nf, intVars, tenv, bvars)} }()
	bvars2 := xalAppendFast(vs, bvars)
	iv2 := xalRemoveSyms(vs, intVars)
	bstr := xalEmitProgn(body, nf, iv2, tenv, bvars2)
	nvals := xalProperListLen(pes)
	return alCat("(", xalJoin(xalEmitMvTmpBinds(pes, 0, nil), ""), xalEmitMvVars(vs, 0, nvals, bstr), ")")
}

// Folds key-value pairs from a `(map k1 v1 ...)` literal into nested `aMapPut` calls over `aMapEmpty`.
func xalEmitMapLit(es any, acc any) any {
	if (es == nil) {
		return acc
	} else if (alTail(es) == nil) {
		return acc
	} else {
		return xalEmitMapLit(
			alTail(alTail(es)),
			alCat("(aMapPut ", acc, " ", alHead(es), " ", alHead(alTail(es)), ")"),
		)
	}
}

// Maps 1-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names.
func xalBuiltinUnary(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("car"):
		return "aCar"
	case alSym("cdr"):
		return "aCdr"
	case alSym("cadr"):
		return "aCadr"
	case alSym("cddr"):
		return "aCddr"
	case alSym("caar"):
		return "aCaar"
	case alSym("cdar"):
		return "aCdar"
	case alSym("null"):
		return "aNull"
	case alSym("not"):
		return "aNot"
	case alSym("pairp"):
		return "aPairp"
	case alSym("numberp"):
		return "aNumP"
	case alSym("symbolp"):
		return "aSymP"
	case alSym("stringp"):
		return "aStrP"
	case alSym("vecp"):
		return "aVecP"
	case alSym("mapp"):
		return "aMapP"
	case alSym("reverse"):
		return "aReverse"
	case alSym("length"):
		return "aLength"
	case alSym("vec-len"):
		return "aVecLen"
	case alSym("map-len"):
		return "aMapLen"
	case alSym("len"):
		return "aLen"
	case alSym("string-length"):
		return "aStrLen"
	case alSym("symbol-to-string"):
		return "aSymToStr"
	case alSym("string-to-symbol"):
		return "aStrToSym"
	case alSym("sym"):
		return "aSym"
	case alSym("number-to-string"):
		return "aNumToStr"
	case alSym("str"):
		return "aStr"
	case alSym("string-to-number"):
		return "aInt"
	case alSym("int"):
		return "aInt"
	case alSym("i64-vec-from-list"):
		return "aI64VecFromList"
	case alSym("i64-vec-len"):
		return "aI64VecLen"
	case alSym("i64-vec-sum"):
		return "aI64VecSum"
	case alSym("i64-vecp"):
		return "aI64VecP"
	case alSym("f64-vecp"):
		return "aF64VecP"
	case alSym("f32-vec-from-list"):
		return "aF32VecFromList"
	case alSym("f32-vec-len"):
		return "aF32VecLen"
	case alSym("f32-vec-sum"):
		return "aF32VecSum"
	case alSym("f32-vecp"):
		return "aF32VecP"
	case alSym("i32-vec-from-list"):
		return "aI32VecFromList"
	case alSym("i32-vec-len"):
		return "aI32VecLen"
	case alSym("i32-vec-sum"):
		return "aI32VecSum"
	case alSym("i32-vecp"):
		return "aI32VecP"
	case alSym("u8-vec-from-list"):
		return "aU8VecFromList"
	case alSym("u8-vec-len"):
		return "aU8VecLen"
	case alSym("u8-vec-sum"):
		return "aU8VecSum"
	case alSym("u8-vecp"):
		return "aU8VecP"
	default:
		return nil
	}
}

// Maps 2-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names.
func xalBuiltinBinary(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("cons"):
		return "aCons"
	case alSym("/"):
		return "aDiv"
	case alSym("mod"):
		return "aMod"
	case alSym("fx/"):
		return "aFxDiv"
	case alSym("fxmod"):
		return "aFxMod"
	case alSym("fxand"):
		return "aFxAnd"
	case alSym("fxor"):
		return "aFxOr"
	case alSym("fxxor"):
		return "aFxXor"
	case alSym("fxshl"):
		return "aFxShl"
	case alSym("fxshr"):
		return "aFxShr"
	case alSym("<"):
		return "aLt"
	case alSym(">"):
		return "aGt"
	case alSym("<="):
		return "aLe"
	case alSym(">="):
		return "aGe"
	case alSym("="):
		return "aNumEq"
	case alSym("fx<"):
		return "aFxLt"
	case alSym("fx>"):
		return "aFxGt"
	case alSym("fx<="):
		return "aFxLe"
	case alSym("fx>="):
		return "aFxGe"
	case alSym("fx="):
		return "aFxEq"
	case alSym("eq"):
		return "aEq"
	case alSym("equal"):
		return "aEqual"
	case alSym("map-get"):
		return "aMapGet"
	case alSym("get"):
		return "aMapGet"
	case alSym("map-has"):
		return "aMapHas"
	case alSym("has"):
		return "aMapHas"
	case alSym("map-del"):
		return "aMapDel"
	case alSym("del"):
		return "aMapDel"
	case alSym("char-code-at"):
		return "aCharCodeAt"
	case alSym("byte"):
		return "aCharCodeAt"
	case alSym("vec-ref"):
		return "aVecRef"
	case alSym("at"):
		return "aAt"
	case alSym("nth"):
		return "aNth"
	case alSym("assoc"):
		return "aAssoc"
	case alSym("member"):
		return "aMember"
	case alSym("list-head-or"):
		return "aListHeadOr"
	case alSym("i64-vec-make"):
		return "aI64VecMake"
	case alSym("i64-vec-ref"):
		return "aI64VecRef"
	case alSym("f32-vec-make"):
		return "aF32VecMake"
	case alSym("f32-vec-ref"):
		return "aF32VecRef"
	case alSym("f32-vec-dot"):
		return "aF32VecDot"
	case alSym("f32-vec-add"):
		return "aF32VecAdd"
	case alSym("f32-vec-scale"):
		return "aF32VecScale"
	case alSym("i32-vec-make"):
		return "aI32VecMake"
	case alSym("i32-vec-ref"):
		return "aI32VecRef"
	case alSym("i32-vec-add"):
		return "aI32VecAdd"
	case alSym("i32-vec-dot"):
		return "aI32VecDot"
	case alSym("u8-vec-make"):
		return "aU8VecMake"
	case alSym("u8-vec-ref"):
		return "aU8VecRef"
	default:
		return nil
	}
}

// Maps 3-argument typed-vector Alien builtins to their Lean `AVal` prelude function names.
func xalBuiltinTernary(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("map-get-or"):
		return "aMapGetOr"
	case alSym("get-or"):
		return "aMapGetOr"
	case alSym("vec-get-or"):
		return "aVecGetOr"
	case alSym("f32-vec-set"):
		return "aF32VecSet"
	case alSym("i32-vec-set"):
		return "aI32VecSet"
	case alSym("u8-vec-set"):
		return "aU8VecSet"
	case alSym("u8-vec-find"):
		return "aU8VecFind"
	default:
		return nil
	}
}

// Emits deduplicated in-scope bound variable values so distinct closures carry distinct captured environments.
func xalEmitLambdaCaptureVals(bvars any, seen any, intVars any, acc any) any {
	if (bvars == nil) {
		return reverse(acc)
	} else {
		v := alHead(bvars)
		if alHas(seen, v) {
			return xalEmitLambdaCaptureVals(alTail(bvars), seen, intVars, acc)
		} else {
			vstr := func() any { if ((!(intVars == nil)) && alTruthy(member(v, intVars))) { return alCat("(AVal.int ", xalLeanVar(v), ")") }; return xalLeanVar(v) }()
			return xalEmitLambdaCaptureVals(alTail(bvars), alPut(seen, v, true), intVars, alCons(vstr, acc))
		}
	}
}

// Translates a parsed lambda body into an `AVal` term wrapped with runtime type guards for all typed params and return.
func xalEmitLambdaGuarded(li any, nf any, intVars any, tenv any, bvars any) any {
	params := alAt(li, 0)
	ptypes := alAt(li, 1)
	hasRet := alAt(li, 2)
	retTy := alAt(li, 3)
	body := alAt(li, 4)
	pnames := xalListMap(
		func(p any) any {
			return xalLeanVar(p)
		},
		params,
	)
	bvars2 := xalAppendFast(params, bvars)
	iv2 := xalRemoveSyms(params, intVars)
	raw := xalEmitProgn(body, nf, iv2, tenv, bvars2)
	rbody := func() any { if alTruthy(hasRet) { return xalAvalWrapRetGuardDef(retTy, raw, tenv) }; return raw }()
	return xalAvalWrapParamsGuards(pnames, ptypes, rbody, tenv, nil)
}

// Core AST-to-Lean `AVal` expression translator handling special forms, builtins, ADT ctors, and fuel-passing calls.
func xalEmitExpr(expr any, nf any, intVars any, tenv any, bvars any) any {
	if (expr == nil) {
		return "AVal.nil"
	} else if alEq(expr, true) {
		return "aTrue"
	} else if numberp(expr) {
		return alCat("(AVal.int ", xalLeanInt(expr), ")")
	} else if stringp(expr) {
		return alCat("(AVal.str ", xalLeanStr(expr), ")")
	} else if symbolp(expr) {
		if ((!(intVars == nil)) && alTruthy(member(expr, intVars))) {
			return alCat("(AVal.int ", xalLeanVar(expr), ")")
		} else if alTruthy(member(expr, bvars)) {
			return xalLeanVar(expr)
		} else {
			vmap := xalTenvVmap(tenv)
			if ((!(vmap == nil)) && alHas(vmap, expr) && (alAt(alGet(vmap, expr), 2) == nil)) {
				return "(aUnmodelled \"nullary-ctor-fn\" AVal.nil)"
			} else {
				return xalLeanIdent(expr)
			}
		}
	} else if vecp(expr) {
		return xalEmitDatum(expr)
	} else if (!pairp(expr)) {
		return "AVal.nil"
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (pairp(hd) && alEq(alHead(hd), alSym("lambda"))) {
			li := xalParseLambdaForm(hd)
			if (li == nil) {
				return "(aUnmodelled \"lambda\" AVal.nil)"
			} else {
				params := alAt(li, 0)
				gbody := xalEmitLambdaGuarded(li, nf, intVars, tenv, bvars)
				if (params == nil) {
					return gbody
				} else {
					es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
					return alCat("((fun ", xalFmtParamsLoop(params, "AVal", nil), " => ", gbody, ") ", xalJoin(es, " "), ")")
				}
			}
		} else if alEq(hd, alSym("quote")) {
			return xalEmitDatum(alHead(args))
		} else if (alEq(hd, alSym("__xa_vec_lit")) && alTruthy(xalProperListP(args))) {
			return alCat("(AVal.vec [", xalJoin(xalEmitDatumList(args, nil), ", "), "])")
		} else if alEq(hd, alSym("lambda")) {
			li := xalParseLambdaForm(expr)
			if (li == nil) {
				return alCat("(aUnmodelled ", xalLeanStr(alCat("lambda:", formatSexp(expr))), " AVal.nil)")
			} else {
				params := alAt(li, 0)
				gbody := xalEmitLambdaGuarded(li, nf, intVars, tenv, bvars)
				tag := xalLeanStr(alCat("lambda:", formatSexp(expr)))
				caps := xalEmitLambdaCaptureVals(bvars, map[any]any{}, intVars, nil)
				cval := func() any { if (caps == nil) { return "AVal.nil" }; return alCat("(AVal.vec [", xalJoin(caps, ", "), "])") }()
				if (params == nil) {
					return alCat("(let _ : Unit -> AVal := fun () => ", gbody, "; aUnmodelled ", tag, " ", cval, ")")
				} else {
					return alCat("(let _ := fun ", xalFmtParamsLoop(params, "AVal", nil), " => ", gbody, "; aUnmodelled ", tag, " ", cval, ")")
				}
			}
		} else if alEq(hd, alSym("if")) {
			c := xalEmitExpr(nth(0, args), nf, intVars, tenv, bvars)
			tbr := xalEmitExpr(nth(1, args), nf, intVars, tenv, bvars)
			fbr := func() any { if (xalProperListLen(args) >= 3) { return xalEmitExpr(nth(2, args), nf, intVars, tenv, bvars) }; return "AVal.nil" }()
			return alCat("(if aTruth ", c, " then ", tbr, " else ", fbr, ")")
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) {
			return xalEmitLet(alHead(args), alTail(args), nf, intVars, tenv, bvars)
		} else if alEq(hd, alSym("let*")) {
			return xalEmitLetStar(alHead(args), alTail(args), nf, intVars, tenv, bvars)
		} else if (alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) {
			return xalEmitMvLet(alHead(args), alHead(alTail(args)), alTail(alTail(args)), nf, intVars, tenv, bvars)
		} else if alEq(hd, alSym("values")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "AVal.nil"
			} else if (alTail(es) == nil) {
				return alHead(es)
			} else {
				return alCat("(aList [", xalJoin(es, ", "), "])")
			}
		} else if (alEq(hd, alSym("progn")) || alEq(hd, alSym("with-arena"))) {
			return xalEmitProgn(args, nf, intVars, tenv, bvars)
		} else if alEq(hd, alSym("and")) {
			return xalEmitAnd(args, nf, intVars, tenv, bvars)
		} else if alEq(hd, alSym("or")) {
			return xalEmitOr(args, nf, intVars, tenv, bvars)
		} else if alEq(hd, alSym("cond")) {
			return xalEmitCond(args, nf, intVars, tenv, bvars)
		} else if alEq(hd, alSym("case")) {
			return alCat("(let __xal_sc := ", xalEmitExpr(alHead(args), nf, intVars, tenv, bvars), "; ", xalEmitCaseClauses(alTail(args), nf, intVars, tenv, bvars), ")")
		} else if alEq(hd, alSym("match")) {
			return xalEmitMatch(alHead(args), alTail(args), nf, intVars, tenv, bvars)
		} else if alEq(hd, alSym("+")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "(AVal.int 0)"
			} else if (alTail(es) == nil) {
				return alHead(es)
			} else {
				return xalFoldLeft("aAdd", alTail(es), alHead(es))
			}
		} else if alEq(hd, alSym("fx+")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "(AVal.int 0)"
			} else if (alTail(es) == nil) {
				return alCat("(aFxAdd (AVal.int 0) ", alHead(es), ")")
			} else {
				return xalFoldLeft("aFxAdd", alTail(es), alHead(es))
			}
		} else if alEq(hd, alSym("*")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "(AVal.int 1)"
			} else if (alTail(es) == nil) {
				return alHead(es)
			} else {
				return xalFoldLeft("aMul", alTail(es), alHead(es))
			}
		} else if alEq(hd, alSym("fx*")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "(AVal.int 1)"
			} else if (alTail(es) == nil) {
				return alCat("(aFxMul (AVal.int 1) ", alHead(es), ")")
			} else {
				return xalFoldLeft("aFxMul", alTail(es), alHead(es))
			}
		} else if alEq(hd, alSym("-")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "(AVal.int 0)"
			} else if (alTail(es) == nil) {
				return alCat("(aSub (AVal.int 0) ", alHead(es), ")")
			} else {
				return xalFoldLeft("aSub", alTail(es), alHead(es))
			}
		} else if alEq(hd, alSym("fx-")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "(AVal.int 0)"
			} else if (alTail(es) == nil) {
				return alCat("(aFxSub (AVal.int 0) ", alHead(es), ")")
			} else {
				return xalFoldLeft("aFxSub", alTail(es), alHead(es))
			}
		} else if alEq(hd, alSym("list")) {
			return alCat("(aList [", xalJoin(xalEmitExprList(args, nf, intVars, tenv, bvars, nil), ", "), "])")
		} else if alEq(hd, alSym("vec")) {
			return alCat("(AVal.vec [", xalJoin(xalEmitExprList(args, nf, intVars, tenv, bvars, nil), ", "), "])")
		} else if alEq(hd, alSym("append")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "AVal.nil"
			} else if (alTail(es) == nil) {
				return alHead(es)
			} else {
				rev := reverse(es)
				return xalFoldRightRev("aAppend", alTail(rev), alHead(rev))
			}
		} else if (alEq(hd, alSym("string-append")) || alEq(hd, alSym("cat"))) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			if (es == nil) {
				return "(AVal.str \"\")"
			} else if (alTail(es) == nil) {
				return alHead(es)
			} else {
				return xalFoldLeft("aStrAppend", alTail(es), alHead(es))
			}
		} else if (alEq(hd, alSym("substring")) || alEq(hd, alSym("sub"))) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			return alCat("(aSubstring ", xalJoin(es, " "), ")")
		} else if alEq(hd, alSym("make-map")) {
			return "aMapEmpty"
		} else if alEq(hd, alSym("map")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			return xalEmitMapLit(es, "aMapEmpty")
		} else if alEq(hd, alSym("map-put")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			return alCat("(aMapPut ", xalJoin(es, " "), ")")
		} else if alEq(hd, alSym("put")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			return alCat("(aPut ", xalJoin(es, " "), ")")
		} else if alEq(hd, alSym("vec-set")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			return alCat("(aVecSet ", xalJoin(es, " "), ")")
		} else if alEq(hd, alSym("i64-vec-set")) {
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			return alCat("(aI64VecSet ", xalJoin(es, " "), ")")
		} else if ((!(xalBuiltinUnary(hd) == nil)) && (xalProperListLen(args) == 1)) {
			return alCat("(", xalBuiltinUnary(hd), " ", xalEmitExpr(alHead(args), nf, intVars, tenv, bvars), ")")
		} else if ((alEq(hd, alSym("fxshl")) || alEq(hd, alSym("fxshr"))) &&
			(xalProperListLen(args) == 2) &&
			numberp(nth(1, args)) &&
			(!(alTruthy(xalSafeConstForCmp(nth(1, args), true))))) {
			return alCat("(", func() any { if alEq(hd, alSym("fxshl")) { return "aFxShlLit" }; return "aFxShrLit" }(), " ", xalEmitExpr(nth(0, args), nf, intVars, tenv, bvars), " ", xalLeanInt(nth(1, args)), ")")
		} else if ((!(xalBuiltinBinary(hd) == nil)) && (xalProperListLen(args) == 2)) {
			return alCat("(", xalBuiltinBinary(hd), " ", xalEmitExpr(nth(0, args), nf, intVars, tenv, bvars), " ", xalEmitExpr(nth(1, args), nf, intVars, tenv, bvars), ")")
		} else if ((!(xalBuiltinTernary(hd) == nil)) && (xalProperListLen(args) == 3)) {
			return alCat("(", xalBuiltinTernary(hd), " ", xalEmitExpr(nth(0, args), nf, intVars, tenv, bvars), " ", xalEmitExpr(nth(1, args), nf, intVars, tenv, bvars), " ", xalEmitExpr(nth(2, args), nf, intVars, tenv, bvars), ")")
		} else if alTruthy(func() any {
			vmap := xalTenvVmap(tenv)
			return ((!(vmap == nil)) &&
				alHas(vmap, hd) &&
				(xalProperListLen(args) == xalProperListLen(alAt(alGet(vmap, hd), 2))))
		}()) {
			vi := alGet(xalTenvVmap(tenv), hd)
			tag := xalDataTag(alAt(vi, 0), alAt(vi, 1))
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			tenvV := xalTenvWithTparams(tenv, alAt(vi, 4))
			return xalDataCtorWrap(tag, alAt(vi, 3), es, tenvV)
		} else {
			lname := xalLeanIdent(hd)
			es := xalEmitExprList(args, nf, intVars, tenv, bvars, nil)
			needF := alHas(nf, hd)
			allArgs := func() any { if alTruthy(needF) { return alCons("fuel", es) }; return es }()
			if (allArgs == nil) {
				return lname
			} else {
				return alCat("(", lname, " ", xalJoin(allArgs, " "), ")")
			}
		}
	}
}

// Direct unboxed Int expression emitter (for auto-detected pure integer functions)
// Maps fixnum binary operators to their unboxed Lean `Int -> Int -> Int` wrapping helpers.
func xalFxBinIntFn(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fx+"):
		return "aFxAddInt"
	case alSym("fx-"):
		return "aFxSubInt"
	case alSym("fx*"):
		return "aFxMulInt"
	case alSym("fx/"):
		return "aFxDivInt"
	case alSym("fxmod"):
		return "aFxModInt"
	case alSym("fxand"):
		return "aFxAndInt"
	case alSym("fxor"):
		return "aFxOrInt"
	case alSym("fxxor"):
		return "aFxXorInt"
	case alSym("fxshl"):
		return "aFxShlInt"
	case alSym("fxshr"):
		return "aFxShrInt"
	default:
		return nil
	}
}

// Identifies fixnum comparison operators whose unboxed `Int` operands must be wrapped with `aFxWrap`.
func xalFxCmpOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fx<"):
		return true
	case alSym("fx>"):
		return true
	case alSym("fx<="):
		return true
	case alSym("fx>="):
		return true
	case alSym("fx="):
		return true
	default:
		return nil
	}
}

// Maps unbounded arithmetic and comparison operators to Lean infix operator tokens.
func xalIntOpStr(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("+"):
		return "+"
	case alSym("-"):
		return "-"
	case alSym("*"):
		return "*"
	case alSym("<"):
		return "<"
	case alSym("fx<"):
		return "<"
	case alSym(">"):
		return ">"
	case alSym("fx>"):
		return ">"
	case alSym("<="):
		return "<="
	case alSym("fx<="):
		return "<="
	case alSym(">="):
		return ">="
	case alSym("fx>="):
		return ">="
	case alSym("="):
		return "="
	case alSym("fx="):
		return "="
	default:
		return "+"
	}
}

// Translates a list of pure-Int argument expressions into unboxed Lean `Int` terms.
func xalEmitIntArgs(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalEmitIntArgs(alTail(xs), alCons(xalEmitIntExpr(alHead(xs)), acc))
	}
}

// Left-folds an infix Lean operator string across emitted `Int` operand strings.
func xalFoldInfix(op any, items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		return xalFoldInfix(op, alTail(items), alCat("(", acc, " ", op, " ", alHead(items), ")"))
	}
}

// Emits sequential `let*` bindings inside unboxed `Int` companion functions.
func xalEmitIntLetStar(binds any, body any) any {
	if (binds == nil) {
		return xalEmitIntExpr(body)
	} else {
		b := alHead(binds)
		return alCat("(let ", xalLeanVar(xalLetLhsSym(alHead(b))), " := ", xalEmitIntExpr(alHead(alTail(b))), "; ", xalEmitIntLetStar(alTail(binds), body), ")")
	}
}

// Emits all initializer expressions of a parallel `let` inside an unboxed `Int` companion.
func xalIntLetValExprs(binds any, acc any) any {
	if (binds == nil) {
		return reverse(acc)
	} else {
		return xalIntLetValExprs(alTail(binds), alCons(xalEmitIntExpr(alHead(alTail(alHead(binds)))), acc))
	}
}

// Emits parallel `let`/`par-let` as an immediately applied lambda in unboxed `Int` companions.
func xalEmitIntLet(binds any, body any) any {
	if (binds == nil) {
		return xalEmitIntExpr(body)
	} else if (alTail(binds) == nil) {
		return xalEmitIntLetStar(binds, body)
	} else {
		pnames := xalLetParamNames(binds, nil)
		vexprs := xalIntLetValExprs(binds, nil)
		bstr := xalEmitIntExpr(body)
		return alCat("((fun ", xalJoin(pnames, " "), " => ", bstr, ") ", xalJoin(vexprs, " "), ")")
	}
}

// Translates a verified pure-Int expression directly into unboxed Lean `Int` arithmetic.
func xalEmitIntExpr(expr any) any {
	if numberp(expr) {
		return xalLeanInt(expr)
	} else if symbolp(expr) {
		return xalLeanVar(expr)
	} else if pairp(expr) {
		hd := alHead(expr)
		args := alTail(expr)
		if alEq(hd, alSym("if")) {
			c := nth(0, args)
			cop := xalIntOpStr(alHead(c))
			cl0 := xalEmitIntExpr(nth(1, c))
			cr0 := xalEmitIntExpr(nth(2, c))
			isFx := xalFxCmpOpP(alHead(c))
			cl := func() any { if alTruthy(isFx) { return alCat("(aFxWrap ", cl0, ")") }; return cl0 }()
			cr := func() any { if alTruthy(isFx) { return alCat("(aFxWrap ", cr0, ")") }; return cr0 }()
			return alCat("(if ", cl, " ", cop, " ", cr, " then ", xalEmitIntExpr(nth(1, args)), " else ", xalEmitIntExpr(nth(2, args)), ")")
		} else if (alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) {
			return xalEmitIntLet(alHead(args), alHead(alTail(args)))
		} else if alEq(hd, alSym("let*")) {
			return xalEmitIntLetStar(alHead(args), alHead(alTail(args)))
		} else if (alEq(hd, alSym("-")) && (xalProperListLen(args) == 1)) {
			return alCat("(0 - ", xalEmitIntExpr(alHead(args)), ")")
		} else if (alEq(hd, alSym("fx-")) && (xalProperListLen(args) == 1)) {
			return alCat("(aFxSubInt 0 ", xalEmitIntExpr(alHead(args)), ")")
		} else if alEq(hd, alSym("/")) {
			es := xalEmitIntArgs(args, nil)
			return alCat("(Int.fdiv ", nth(0, es), " ", nth(1, es), ")")
		} else if alEq(hd, alSym("mod")) {
			es := xalEmitIntArgs(args, nil)
			return alCat("(Int.fmod ", nth(0, es), " ", nth(1, es), ")")
		} else if (!(xalFxBinIntFn(hd) == nil)) {
			es := xalEmitIntArgs(args, nil)
			fxop := xalFxBinIntFn(hd)
			if (alTail(es) == nil) {
				return alCat("(aFxWrap ", alHead(es), ")")
			} else {
				return xalFoldLeft(fxop, alTail(es), alHead(es))
			}
		} else {
			es := xalEmitIntArgs(args, nil)
			if (alTail(es) == nil) {
				return alHead(es)
			} else {
				return xalFoldInfix(xalIntOpStr(hd), alTail(es), alHead(es))
			}
		}
	} else {
		return "0"
	}
}

// Formats a parameter list as Lean typed binders `(__xal_var_x : Ty)` separated by spaces.
func xalFmtParamsLoop(params any, ty any, acc any) any {
	if (params == nil) {
		return xalJoin(reverse(acc), " ")
	} else {
		return xalFmtParamsLoop(
			alTail(params),
			ty,
			alCons(alCat("(", xalLeanVar(alHead(params)), " : ", ty, ")"), acc),
		)
	}
}

// Converts hyphen/underscore/slash-separated symbol bytes into a PascalCase Lean type identifier.
func xalLeanPascalLoop(s any, i any, n any, cap_2 any, acc any) any {
	if (i >= n) {
		res := bytesConcat(reverse(acc))
		if (alLen(res) == 0) {
			return "StructVal"
		} else {
			return res
		}
	} else {
		c := alAt(s, i)
		if ((c == 45) || (c == 95) || (c == 46) || (c == 47)) {
			return xalLeanPascalLoop(s, alWrap((i + 1)), n, true, acc)
		} else if (alTruthy(cap_2) && (c >= 97) && (c <= 122)) {
			return xalLeanPascalLoop(s, alWrap((i + 1)), n, nil, alCons(bytesByte(alWrap((c - 32))), acc))
		} else if alTruthy(xalIsIdentChar(c)) {
			return xalLeanPascalLoop(s, alWrap((i + 1)), n, nil, alCons(stringRef(s, i), acc))
		} else {
			return xalLeanPascalLoop(s, alWrap((i + 1)), n, nil, alCons(xalSanChar(c), acc))
		}
	}
}

// Builds a PascalCase Lean identifier for structs/ADTs, prefixing `S` if it would start with a digit.
func xalLeanPascalIdent(sym any) any {
	raw := func() any { if symbolp(sym) { return alStr(sym) }; return sym }()
	p := xalLeanPascalLoop(raw, 0, alLen(raw), true, nil)
	c0 := alAt(p, 0)
	if ((c0 >= 48) && (c0 <= 57)) {
		return alCat("S", p)
	} else {
		return p
	}
}

// Maps an Alien struct or data type name to a PascalCase Lean type name, avoiding Lean builtin type collisions.
func xalLeanTypeIdent(sym any) any {
	p := xalLeanPascalIdent(sym)
	if (alEqual(p, "Type") ||
		alEqual(p, "Prop") ||
		alEqual(p, "Sort") ||
		alEqual(p, "Int") ||
		alEqual(p, "Bool") ||
		alEqual(p, "String") ||
		alEqual(p, "Float") ||
		alEqual(p, "Nat") ||
		alEqual(p, "List") ||
		alEqual(p, "Option") ||
		alEqual(p, "AVal") ||
		alEqual(p, "Unit") ||
		alEqual(p, "Char")) {
		return alCat(p, "Val")
	} else {
		return p
	}
}

// Sanitizes an ADT variant constructor name into a valid Lean inductive constructor identifier.
func xalLeanVariantIdent(sym any) any {
	return xalLeanIdent(sym)
}

// Maps scalar Alien type symbols (`i64`/`int`/`fixnum`, `f64`/`float`, `bool`, `str`/`string`) to internal kind tags.
func xalScalarKind(ty any) any {
	if (!symbolp(ty)) {
		return nil
	} else {
		s := stringDowncase(alStr(ty))
		if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
			return alSym("int")
		} else if (alEqual(s, "f64") || alEqual(s, "float")) {
			return alSym("float")
		} else if alEqual(s, "bool") {
			return alSym("bool")
		} else if (alEqual(s, "str") || alEqual(s, "string")) {
			return alSym("str")
		} else {
			return nil
		}
	}
}

// Tests whether an internal type-kind descriptor represents a homogeneous typed `(list T)`.
func xalListKindP(k any) any {
	return alAnd(pairp(k), func() any { return xalnTagP(k, alSym("list")) })
}

// Extracts instantiated type-argument kinds from a parameterized `(data ...)` or `(struct ...)` kind.
func xalKindTargs(k any) any {
	if (pairp(k) &&
		(alTruthy(xalnTagP(k, alSym("data"))) || alTruthy(xalnTagP(k, alSym("struct")))) &&
		pairp(alTail(k)) &&
		pairp(alTail(alTail(k)))) {
		return nth(2, k)
	} else {
		return nil
	}
}

// Resolves a list of Alien type arguments into internal type-kind descriptors, failing on any unsupported arg.
func xalTypeKindList(tys any, tpEnv any, smap any, dmap any, allowAval any, acc any) any {
	if (tys == nil) {
		return alCons(true, reverse(acc))
	} else {
		k := xalTypeKindIn(alHead(tys), tpEnv, smap, dmap, allowAval)
		if (k == nil) {
			return alCons(nil, nil)
		} else {
			return xalTypeKindList(alTail(tys), tpEnv, smap, dmap, allowAval, alCons(k, acc))
		}
	}
}

// Resolves an Alien type expression under generic type-parameter bindings into an internal kind descriptor.
func xalTypeKindIn(ty any, tpEnv any, smap any, dmap any, allowAval any) any {
	if (ty == nil) {
		if alTruthy(allowAval) {
			return alSym("aval")
		} else {
			return nil
		}
	} else if symbolp(ty) {
		if ((!(tpEnv == nil)) && alHas(tpEnv, ty)) {
			return alGet(tpEnv, ty)
		} else {
			sk := xalScalarKind(ty)
			if (!(sk == nil)) {
				return sk
			} else {
				s := xalUnbangTypeStr(ty)
				if alEqual(s, "i64-vec") {
					return alSym("i64vec")
				} else if alEqual(s, "f64-vec") {
					return alSym("f64vec")
				} else if alEqual(s, "f32-vec") {
					return alSym("f32vec")
				} else if alEqual(s, "i32-vec") {
					return alSym("i32vec")
				} else if alEqual(s, "u8-vec") {
					return alSym("u8vec")
				} else if alEqual(s, "list") {
					return []any{alSym("list"), alSym("aval")}
				} else if ((!(dmap == nil)) && alHas(dmap, ty) && (alAt(alGet(dmap, ty), 2) == nil)) {
					return []any{alSym("data"), ty, nil}
				} else if ((!(smap == nil)) &&
					alHas(smap, ty) &&
					alTruthy(alAt(alGet(smap, ty), 3)) &&
					(alAt(alGet(smap, ty), 4) == nil)) {
					return []any{alSym("struct"), ty, nil}
				} else {
					if alTruthy(allowAval) {
						return alSym("aval")
					} else {
						return nil
					}
				}
			}
		}
	} else if (pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		targs := alTail(ty)
		tlen := xalProperListLen(alTail(ty))
		hs := xalUnbangTypeStr(alHead(ty))
		if (alEqual(stringDowncase(alStr(hd)), "list") && (tlen == 1)) {
			ik := xalTypeKindIn(alHead(targs), tpEnv, smap, dmap, true)
			return []any{alSym("list"), func() any { if (ik == nil) { return alSym("aval") }; return ik }()}
		} else if (((alEqual(hs, "vec") || alEqual(hs, "pvec") || alEqual(hs, "?")) && (tlen == 1)) ||
			((alEqual(hs, "map") || alEqual(hs, "pair")) && (tlen == 2)) ||
			((alEqual(hs, "tuple") || alEqual(hs, "values")) && (tlen >= 1))) {
			if alTruthy(allowAval) {
				return alSym("aval")
			} else {
				return nil
			}
		} else if ((!(dmap == nil)) && alHas(dmap, hd)) {
			tps := alAt(alGet(dmap, hd), 2)
			if ((!(tps == nil)) && (tlen == xalProperListLen(tps))) {
				return xalLetOkNil(
					(ksr(xalTypeKindList(targs, tpEnv, smap, dmap, allowAval, nil)))(),
					[]any{alSym("data"), hd, ksr},
				)
			} else {
				return nil
			}
		} else if ((!(smap == nil)) && alHas(smap, hd) && alTruthy(alAt(alGet(smap, hd), 3))) {
			tps := alAt(alGet(smap, hd), 4)
			if ((!(tps == nil)) && (tlen == xalProperListLen(tps))) {
				return xalLetOkNil(
					(ksr(xalTypeKindList(targs, tpEnv, smap, dmap, allowAval, nil)))(),
					[]any{alSym("struct"), hd, ksr},
				)
			} else {
				return nil
			}
		} else {
			if alTruthy(allowAval) {
				return alSym("aval")
			} else {
				return nil
			}
		}
	} else {
		if alTruthy(allowAval) {
			return alSym("aval")
		} else {
			return nil
		}
	}
}

// Resolves a monomorphic Alien type expression into an internal kind descriptor (failing on unmodeled types).
func xalTypeKind(ty any, smap any, dmap any) any {
	return xalTypeKindIn(ty, nil, smap, dmap, nil)
}

// Resolves a struct or ADT field type into an internal kind, defaulting untyped or opaque fields to `'aval`.
func xalFieldTypeKindIn(ty any, tpEnv any, smap any, dmap any) any {
	if (ty == nil) {
		return alSym("aval")
	} else {
		k := xalTypeKindIn(ty, tpEnv, smap, dmap, true)
		if (k == nil) {
			return alSym("aval")
		} else {
			return k
		}
	}
}

// Resolves a monomorphic struct/variant field type into an internal kind with `'aval` fallback.
func xalFieldTypeKind(ty any, smap any, dmap any) any {
	return xalFieldTypeKindIn(ty, nil, smap, dmap)
}

// Renders a list of type-argument kinds as parenthesized Lean type argument strings.
func xalKindLeanArgs(ks any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		return xalKindLeanArgs(alTail(ks), alCons(xalKindLeanTypeInner(alHead(ks), nil), acc))
	}
}

// Renders an internal type-kind descriptor to Lean 4 type syntax, parenthesizing compound types in arg position.
func xalKindLeanTypeInner(k any, topP any) any {
	if (pairp(k) && alTruthy(xalnTagP(k, alSym("utd")))) {
		return xalKindLeanTypeInner(alTail(k), topP)
	} else if alEq(k, alSym("int")) {
		return "Int"
	} else if alEq(k, alSym("float")) {
		return "Float"
	} else if (alEq(k, alSym("bool")) || alEq(k, alSym("tbool"))) {
		return "Bool"
	} else if alEq(k, alSym("str")) {
		return "String"
	} else if alEq(k, alSym("aval")) {
		return "AVal"
	} else if (alEq(k, alSym("i64vec")) || alEq(k, alSym("i32vec")) || alEq(k, alSym("u8vec"))) {
		if alTruthy(topP) {
			return "List Int"
		} else {
			return "(List Int)"
		}
	} else if (alEq(k, alSym("f32vec")) || alEq(k, alSym("f64vec"))) {
		if alTruthy(topP) {
			return "List Float"
		} else {
			return "(List Float)"
		}
	} else if alTruthy(xalListKindP(k)) {
		inner := alCat("List ", xalKindLeanTypeInner(alHead(alTail(k)), nil))
		if alTruthy(topP) {
			return inner
		} else {
			return alCat("(", inner, ")")
		}
	} else if (pairp(k) && (alTruthy(xalnTagP(k, alSym("data"))) || alTruthy(xalnTagP(k, alSym("struct"))))) {
		base := xalLeanTypeIdent(alHead(alTail(k)))
		targs := xalKindTargs(k)
		if (targs == nil) {
			return base
		} else {
			inner := alCat(base, " ", xalJoin(xalKindLeanArgs(targs, nil), " "))
			if alTruthy(topP) {
				return inner
			} else {
				return alCat("(", inner, ")")
			}
		}
	} else {
		return "AVal"
	}
}

// Renders a top-level internal type-kind descriptor as a Lean 4 type string.
func xalKindLeanType(k any) any {
	return xalKindLeanTypeInner(k, true)
}

// Translates a list of Alien type expressions into non-top-level Lean type argument strings.
func xalTypeToLeanArgs(tys any, tpset any, smap any, dmap any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xalTypeToLeanArgs(
			alTail(tys),
			tpset,
			smap,
			dmap,
			alCons(xalTypeToLeanInner(alHead(tys), tpset, smap, dmap, nil), acc),
		)
	}
}

// Translates an Alien type expression (with generic type variables in scope) into Lean 4 type syntax.
func xalTypeToLeanInner(ty any, tpset any, smap any, dmap any, topP any) any {
	if (ty == nil) {
		return "AVal"
	} else if symbolp(ty) {
		if ((!(tpset == nil)) && (!(member(ty, tpset) == nil))) {
			return xalLeanIdent(ty)
		} else {
			s := xalUnbangTypeStr(ty)
			if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
				return "Int"
			} else if alEqual(s, "bool") {
				return "Bool"
			} else if (alEqual(s, "str") || alEqual(s, "string")) {
				return "String"
			} else if (alEqual(s, "f64") || alEqual(s, "float")) {
				return "Float"
			} else if (alEqual(s, "i64-vec") || alEqual(s, "i32-vec") || alEqual(s, "u8-vec")) {
				if alTruthy(topP) {
					return "List Int"
				} else {
					return "(List Int)"
				}
			} else if (alEqual(s, "f32-vec") || alEqual(s, "f64-vec")) {
				if alTruthy(topP) {
					return "List Float"
				} else {
					return "(List Float)"
				}
			} else if alEqual(s, "list") {
				if alTruthy(topP) {
					return "List AVal"
				} else {
					return "(List AVal)"
				}
			} else if ((!(smap == nil)) && alHas(smap, ty) && (alAt(alGet(smap, ty), 4) == nil)) {
				return xalLeanTypeIdent(ty)
			} else if ((!(dmap == nil)) && alHas(dmap, ty) && (alAt(alGet(dmap, ty), 2) == nil)) {
				return xalLeanTypeIdent(ty)
			} else {
				return "AVal"
			}
		}
	} else if (pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		targs := alTail(ty)
		tlen := xalProperListLen(alTail(ty))
		hs := xalUnbangTypeStr(alHead(ty))
		if (alEqual(stringDowncase(alStr(hd)), "list") && (tlen == 1)) {
			inner := alCat("List ", xalTypeToLeanInner(alHead(targs), tpset, smap, dmap, nil))
			if alTruthy(topP) {
				return inner
			} else {
				return alCat("(", inner, ")")
			}
		} else if (((alEqual(hs, "vec") || alEqual(hs, "pvec") || alEqual(hs, "?")) && (tlen == 1)) ||
			((alEqual(hs, "map") || alEqual(hs, "pair")) && (tlen == 2)) ||
			((alEqual(hs, "tuple") || alEqual(hs, "values")) && (tlen >= 1))) {
			return "AVal"
		} else if (((!(dmap == nil)) && alHas(dmap, hd) && (tlen == xalProperListLen(alAt(alGet(dmap, hd), 2)))) ||
			((!(smap == nil)) &&
				alHas(smap, hd) &&
				alTruthy(alAt(alGet(smap, hd), 3)) &&
				(tlen == xalProperListLen(alAt(alGet(smap, hd), 4))))) {
			base := xalLeanTypeIdent(hd)
			astrs := xalTypeToLeanArgs(targs, tpset, smap, dmap, nil)
			inner := alCat(base, " ", xalJoin(astrs, " "))
			if alTruthy(topP) {
				return inner
			} else {
				return alCat("(", inner, ")")
			}
		} else {
			return "AVal"
		}
	} else {
		return "AVal"
	}
}

// Translates a monomorphic Alien type expression into a parenthesized Lean 4 argument-position type.
func xalTypeToLean(ty any, smap any, dmap any) any {
	return xalTypeToLeanInner(ty, nil, smap, dmap, nil)
}

// Translates a monomorphic Alien type expression into an unparenthesized top-level Lean 4 type.
func xalTypeToLeanTop(ty any, smap any, dmap any) any {
	return xalTypeToLeanInner(ty, nil, smap, dmap, true)
}

// Check Lean `DecidableEq` eligibility, threading the memo through recursive declarations.
func xalTypeDecidableEqMemo(ty any, tpset any, smap any, dmap any, depth any, memo any) any {
	if (depth <= 0) {
		return alValues(true, memo)
	} else if (ty == nil) {
		return alValues(true, memo)
	} else if symbolp(ty) {
		if ((!(tpset == nil)) && (!(member(ty, tpset) == nil))) {
			return alValues(true, memo)
		} else {
			s := xalUnbangTypeStr(ty)
			if (alEqual(s, "f64") || alEqual(s, "float") || alEqual(s, "f32-vec") || alEqual(s, "f64-vec")) {
				return alValues(nil, memo)
			} else if ((!(smap == nil)) &&
				alHas(smap, ty) &&
				alTruthy(alAt(alGet(smap, ty), 3)) &&
				(alAt(alGet(smap, ty), 4) == nil)) {
				return xalDeclDecidableEqMemo(alSym("struct"), alGet(smap, ty), smap, dmap, alWrap((depth - 1)), memo)
			} else if ((!(dmap == nil)) && alHas(dmap, ty) && (alAt(alGet(dmap, ty), 2) == nil)) {
				return xalDeclDecidableEqMemo(alSym("data"), alGet(dmap, ty), smap, dmap, alWrap((depth - 1)), memo)
			} else {
				return alValues(true, memo)
			}
		}
	} else if (pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		targs := alTail(ty)
		tlen := xalProperListLen(alTail(ty))
		hs := xalUnbangTypeStr(alHead(ty))
		if (alEqual(stringDowncase(alStr(hd)), "list") && (tlen == 1)) {
			return xalTypeDecidableEqMemo(alHead(targs), tpset, smap, dmap, alWrap((depth - 1)), memo)
		} else if (((alEqual(hs, "vec") || alEqual(hs, "pvec") || alEqual(hs, "?")) && (tlen == 1)) ||
			((alEqual(hs, "map") || alEqual(hs, "pair")) && (tlen == 2)) ||
			((alEqual(hs, "tuple") || alEqual(hs, "values")) && (tlen >= 1))) {
			return alValues(true, memo)
		} else if ((!(smap == nil)) &&
			alHas(smap, hd) &&
			alTruthy(alAt(alGet(smap, hd), 3)) &&
			(tlen == xalProperListLen(alAt(alGet(smap, hd), 4)))) {
			ok, next := xalDeclDecidableEqMemo(alSym("struct"), alGet(smap, hd), smap, dmap, alWrap((depth - 1)), memo)
			if alTruthy(ok) {
				return xalAllDecidableEqMemo(targs, tpset, smap, dmap, alWrap((depth - 1)), next)
			} else {
				return alValues(nil, next)
			}
		} else if ((!(dmap == nil)) && alHas(dmap, hd) && (tlen == xalProperListLen(alAt(alGet(dmap, hd), 2)))) {
			ok, next := xalDeclDecidableEqMemo(alSym("data"), alGet(dmap, hd), smap, dmap, alWrap((depth - 1)), memo)
			if alTruthy(ok) {
				return xalAllDecidableEqMemo(targs, tpset, smap, dmap, alWrap((depth - 1)), next)
			} else {
				return alValues(nil, next)
			}
		} else {
			return alValues(true, memo)
		}
	} else {
		return alValues(true, memo)
	}
}

// Cache completed declaration checks only. Remaining depth preserves the original cycle cutoff.
// Fields use the declaration's own type parameters; caller type arguments are checked separately.
func xalDeclDecidableEqMemo(tag any, rec any, smap any, dmap any, depth any, memo any) (any, any) {
	key := []any{tag, alAt(rec, 0), depth}
	hit := alGet(memo, key)
	if (hit == nil) {
		ok, next := func() any { if alEq(tag, alSym("struct")) { return xalAllDecidableEqMemo(alAt(rec, 2), alAt(rec, 4), smap, dmap, depth, memo) }; return xalDataDecidableEqMemo(alAt(rec, 1), alAt(rec, 2), smap, dmap, depth, memo) }()
		return ok, alPut(next, key, func() any { if alTruthy(ok) { return alSym("yes") }; return alSym("no") }())
	} else {
		return alEq(hit, alSym("yes")), memo
	}
}

// Check every field in order, keeping memo entries from earlier siblings.
func xalAllDecidableEqMemo(ftypes any, tpset any, smap any, dmap any, depth any, memo any) (any, any) {
	if (ftypes == nil) {
		return true, memo
	} else {
		ok, next := xalTypeDecidableEqMemo(alHead(ftypes), tpset, smap, dmap, depth, memo)
		if alTruthy(ok) {
			return xalAllDecidableEqMemo(alTail(ftypes), tpset, smap, dmap, depth, next)
		} else {
			return nil, next
		}
	}
}

// Check equality eligibility for the fields of a struct using a fresh memo.
func xalAllDecidableEqPWith(ftypes any, tpset any, smap any, dmap any, depth any) any {
	ok, _memo := xalAllDecidableEqMemo(ftypes, tpset, smap, dmap, depth, map[any]any{})
	return ok
}

// Checks whether all instantiated type-argument kinds support faithful structural `DecidableEq` (excluding bool/float).
func xalKindListDecidableEqP(ks any, smap any, dmap any) any {
	if (ks == nil) {
		return true
	} else if (alEq(alHead(ks), alSym("bool")) || alEq(alHead(ks), alSym("tbool"))) {
		return nil
	} else if alTruthy(xalKindDecidableEqP(alHead(ks), smap, dmap)) {
		return xalKindListDecidableEqP(alTail(ks), smap, dmap)
	} else {
		return nil
	}
}

// Does a (struct/data) type expression mention `bool` anywhere (transitively)?  Stored bools may hold
// any truthy value at runtime, so structural equality over them is not modelled by Lean Bool equality.
func xalTyexprHasBoolP(ty any, smap any, dmap any, depth any) any {
	if (depth <= 0) {
		return true
	} else if (ty == nil) {
		return nil
	} else if symbolp(ty) {
		s := xalUnbangTypeStr(ty)
		if alEqual(s, "bool") {
			return true
		} else if ((!(smap == nil)) && alHas(smap, ty) && alTruthy(alAt(alGet(smap, ty), 3))) {
			return xalTyexprListHasBoolP(alAt(alGet(smap, ty), 2), smap, dmap, alWrap((depth - 1)))
		} else if ((!(dmap == nil)) && alHas(dmap, ty)) {
			return xalVariantsHaveBoolP(alAt(alGet(dmap, ty), 1), smap, dmap, alWrap((depth - 1)))
		} else {
			return nil
		}
	} else if pairp(ty) {
		return alOr(
			xalTyexprHasBoolP(alHead(ty), smap, dmap, depth),
			func() any {
				return xalTyexprHasBoolP(alTail(ty), smap, dmap, depth)
			},
		)
	} else {
		return nil
	}
}

// Checks whether any type expression in a list transitively contains a `bool` field.
func xalTyexprListHasBoolP(tys any, smap any, dmap any, depth any) any {
	if (tys == nil) {
		return nil
	} else if alTruthy(xalTyexprHasBoolP(alHead(tys), smap, dmap, depth)) {
		return true
	} else {
		return xalTyexprListHasBoolP(alTail(tys), smap, dmap, depth)
	}
}

// Checks whether any variant of a `data` declaration transitively stores a `bool` field.
func xalVariantsHaveBoolP(vs any, smap any, dmap any, depth any) any {
	if (vs == nil) {
		return nil
	} else if alTruthy(xalTyexprListHasBoolP(alAt(alHead(vs), 2), smap, dmap, depth)) {
		return true
	} else {
		return xalVariantsHaveBoolP(alTail(vs), smap, dmap, depth)
	}
}

// Determines whether an internal type kind has sound Lean structural equality matching runtime `equal`.
func xalKindDecidableEqP(k any, smap any, dmap any) any {
	if (alEq(k, alSym("float")) ||
		alEq(k, alSym("f32vec")) ||
		alEq(k, alSym("f64vec")) ||
		alEq(k, alSym("tbool"))) {
		return nil
	} else if alTruthy(xalListKindP(k)) {
		return alAnd(
			(!(alEq(alHead(alTail(k)), alSym("bool")))),
			func() any {
				return alAnd(
					(!(alEq(alHead(alTail(k)), alSym("tbool")))),
					func() any {
						return xalKindDecidableEqP(alHead(alTail(k)), smap, dmap)
					},
				)
			},
		)
	} else if (pairp(k) && alTruthy(xalnTagP(k, alSym("struct")))) {
		sn := alHead(alTail(k))
		targs := xalKindTargs(k)
		if ((!(smap == nil)) && alHas(smap, sn)) {
			return alAnd(
				(!(alTruthy(xalTyexprListHasBoolP(alAt(alGet(smap, sn), 2), smap, dmap, 16)))),
				func() any {
					return alAnd(
						xalAllDecidableEqPWith(alAt(alGet(smap, sn), 2), alAt(alGet(smap, sn), 4), smap, dmap, 16),
						func() any {
							return xalKindListDecidableEqP(targs, smap, dmap)
						},
					)
				},
			)
		} else {
			return nil
		}
	} else if (pairp(k) && alTruthy(xalnTagP(k, alSym("data")))) {
		tn := alHead(alTail(k))
		targs := xalKindTargs(k)
		if ((!(dmap == nil)) && alHas(dmap, tn)) {
			return alAnd(
				(!(alTruthy(xalVariantsHaveBoolP(alAt(alGet(dmap, tn), 1), smap, dmap, 16)))),
				func() any {
					return alAnd(
						xalDataDecidableEqPWith(alAt(alGet(dmap, tn), 1), alAt(alGet(dmap, tn), 2), smap, dmap, 16),
						func() any {
							return xalKindListDecidableEqP(targs, smap, dmap)
						},
					)
				},
			)
		} else {
			return nil
		}
	} else {
		return true
	}
}

// Formats parameter types into arrow-separated segments for Lean `/-- Alien type: ... -/` doc comments.
func xalFmtDocParamsLoop(params XalSymList, ptypes []any, tpset any, smap any, dmap any, acc XalStrList) XalStrList {
	if (params == nil) {
		return reverse(acc)
	} else {
		pn := xalLeanIdent(alHead(params))
		pt := alListHeadOr(ptypes, nil)
		ptStr := xalTypeToLeanInner(pt, tpset, smap, dmap, true)
		seg := alCat("(", pn, " : ", ptStr, ") -> ")
		return xalFmtDocParamsLoop(
			alTail(params),
			func() any { if pairp(ptypes) { return alTail(ptypes) }; return nil }(),
			tpset,
			smap,
			dmap,
			alCons(seg, acc),
		)
	}
}

// Emits a Lean doc comment recording the original Alien type signature above typed `AVal` definitions.
func xalEmitDefunDoc(d any, smap any, dmap any) any {
	if (alAt(d, 5) == nil) {
		return ""
	} else {
		params := alAt(d, 1)
		ptypes := alAt(d, 3)
		retTy := alAt(d, 4)
		tpset := alAt(d, 12)
		psegs := xalFmtDocParamsLoop(params, ptypes, tpset, smap, dmap, nil)
		rstr := xalTypeToLeanInner(retTy, tpset, smap, dmap, true)
		return alCat("/-- Alien type: ", bytesConcat(psegs), rstr, " -/\n")
	}
}

// Typed / Untyped Defstruct & Inductive Data ADT Emission
// Formats generic type parameters as Lean `(T : Type)` declaration binders.
func xalFmtTparamBindersLoop(tps any, acc any) any {
	if (tps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalFmtTparamBindersLoop(
			alTail(tps),
			alCons(alCat(" (", xalLeanIdent(alHead(tps)), " : Type)"), acc),
		)
	}
}

// Formats generic type parameters as space-prefixed type arguments for inductive return signatures.
func xalFmtTparamAppLoop(tps any, acc any) any {
	if (tps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalFmtTparamAppLoop(alTail(tps), alCons(alCat(" ", xalLeanIdent(alHead(tps))), acc))
	}
}

// Emits Lean `structure` field declarations (`field : LeanType`) for a typed `defstruct`.
func xalStructFieldLines(fields XalSymList, ftypes []any, tpset any, smap any, dmap any, acc XalStrList) string {
	if (fields == nil) {
		return bytesConcat(reverse(acc))
	} else {
		fn := xalLeanIdent(alHead(fields))
		ft := alListHeadOr(ftypes, nil)
		lt := xalTypeToLeanInner(ft, tpset, smap, dmap, true)
		ln := alCat("  ", fn, " : ", lt, "\n")
		return xalStructFieldLines(
			alTail(fields),
			func() any { if pairp(ftypes) { return alTail(ftypes) }; return nil }(),
			tpset,
			smap,
			dmap,
			alCons(ln, acc),
		)
	}
}

// Encodes struct field names as Lean parameter variables for the `AVal` vector constructor.
func xalStructMkElems(fields XalSymList, acc XalStrList) XalStrList {
	return xalRevAppend(
		acc,
		xalListMap(
			func(f any) any {
				return xalLeanVar(f)
			},
			fields,
		),
	)
}

// Emits `AVal` struct getter (`aVecRef`) and type-guarded functional updater (`aVecSet`) definitions using AOT's layout guard.
func xalStructAccFns(sn any, gpred any, fields any, ftypes any, allowBig any, tenvS any, idx any, acc any) any {
	if (fields == nil) {
		return bytesConcat(reverse(acc))
	} else {
		aname := xalLeanIdent(xalStructOpSymGet(sn, alHead(fields)))
		uname := xalLeanIdent(xalStructOpSymSet(sn, alHead(fields)))
		istr := alStr(idx)
		ft := alListHeadOr(ftypes, nil)
		rref := alCat("(aVecRef v (AVal.int ", istr, "))")
		rbody := func() any { if alTruthy(allowBig) { return rref }; return xalAvalWrapRetGuardDef(ft, rref, tenvS) }()
		adef := alCat("@[simp] def ", aname, " (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int ", istr, ") | _ => aGuardTy (", gpred, " v) v ", rbody, "\n")
		setv := alCat("(aVecSet v (AVal.int ", istr, ") nv)")
		uinner := xalAvalWrapValGuard(ft, "nv", setv, tenvS, allowBig)
		udef := alCat("@[simp] def ", uname, " (v : AVal) (nv : AVal) : AVal := aGuardTy (", gpred, " v) v ", uinner, "\n")
		return xalStructAccFns(
			sn,
			gpred,
			alTail(fields),
			func() any { if pairp(ftypes) { return alTail(ftypes) }; return nil }(),
			allowBig,
			tenvS,
			alWrap((idx + 1)),
			alCons(udef, alCons(adef, acc)),
		)
	}
}

// Builds a list of `_` wildcard patterns matching the field arity of a struct type predicate.
func xalStructWilds(n int64, acc XalStrList) XalStrList {
	if (n <= 0) {
		return acc
	} else {
		return xalStructWilds(alWrap((n - 1)), alCons("_", acc))
	}
}

// Emits a Lean `structure` (when typed) plus `AVal` constructor, predicate, getters, and `-with-` updaters.
func xalEmitStruct(srec any, smap any, dmap any) any {
	sn := alAt(srec, 0)
	pname := xalLeanTypeIdent(sn)
	fields := alAt(srec, 1)
	ftypes := alAt(srec, 2)
	hasT := alAt(srec, 3)
	tparams := alAt(srec, 4)
	tpBind := xalFmtTparamBindersLoop(tparams, nil)
	tag := alCat("__struct_", alStr(sn))
	nf := xalProperListLen(fields)
	sdef := func() any {
		if alTruthy(hasT) {
			der := func() any { if alTruthy(xalAllDecidableEqPWith(ftypes, tparams, smap, dmap, 16)) { return "deriving Repr, DecidableEq\n\n" }; return "deriving Repr\n\n" }()
			return alCat("structure ", pname, tpBind, " where\n", xalStructFieldLines(fields, ftypes, tparams, smap, dmap, nil), "  ", der)
		} else {
			return ""
		}
	}()
	mkLname := xalLeanIdent(xalStructOpSymMake(sn))
	pLname := xalLeanIdent(xalStructOpSymPred(sn))
	mkPstr := xalFmtParamsLoop(fields, "AVal", nil)
	fieldVars := xalStructMkElems(fields, nil)
	tenvS := []any{smap, dmap, nil, nil, tparams}
	isRawI64 := xalStructRawI64P(srec)
	isRawF64 := xalStructRawF64P(srec)
	allowBig := isRawI64
	mkVal := func() any {
		if alTruthy(isRawI64) {
			return alCat("(AVal.rawStruct 0 ", xalLeanStr(tag), " [", xalJoin(fieldVars, ", "), "])")
		} else if alTruthy(isRawF64) {
			return alCat("(AVal.rawStruct 1 ", xalLeanStr(tag), " [", xalJoin(fieldVars, ", "), "])")
		} else {
			return alCat("(AVal.vec [", xalJoin(alCons(alCat("AVal.sym ", xalLeanStr(tag)), fieldVars), ", "), "])")
		}
	}()
	mkBody := xalFieldConds(ftypes, fieldVars, mkVal, tenvS, allowBig)
	mkDef := func() any { if (alLen(mkPstr) == 0) { return alCat("@[simp] def ", mkLname, " : AVal := ", mkBody, "\n") }; return alCat("@[simp] def ", mkLname, " ", mkPstr, " : AVal := ", mkBody, "\n") }()
	wilds := xalStructWilds(nf, nil)
	patElems := alCons(alCat("AVal.sym ", xalLeanStr(tag)), wilds)
	pDef := func() any {
		if alTruthy(isRawI64) {
			return alCat("@[simp] def ", pLname, " : AVal -> AVal\n", "  | AVal.rawStruct 0 ", xalLeanStr(tag), " [", xalJoin(wilds, ", "), "] => aTrue\n", "  | _ => AVal.nil\n")
		} else if alTruthy(isRawF64) {
			return alCat("@[simp] def ", pLname, " : AVal -> AVal\n", "  | AVal.rawStruct 1 ", xalLeanStr(tag), " [", xalJoin(wilds, ", "), "] => aTrue\n", "  | _ => AVal.nil\n")
		} else {
			return alCat("@[simp] def ", pLname, " : AVal -> AVal\n", "  | AVal.vec [", xalJoin(patElems, ", "), "] => aTrue\n", "  | _ => AVal.nil\n")
		}
	}()
	gpred := xalStructGuardPred(sn, srec)
	fdefs := xalStructAccFns(sn, gpred, fields, ftypes, allowBig, tenvS, 1, nil)
	return alCat(sdef, mkDef, pDef, fdefs, "\n")
}

// Formats an ADT variant's fields as Lean `(field : Type)` ctor params, renaming a binder that spells a type
// parameter (it would capture it in the result type, e.g. `(Err (err err))`; fields are positional).
func xalDataCtorParams(fields XalSymList, ftypes []any, tpset any, smap any, dmap any, acc XalStrList) XalStrList {
	if (fields == nil) {
		return reverse(acc)
	} else {
		fn0 := xalLeanIdent(alHead(fields))
		fn := func() any { if alTruthy(xalTparamIdentClashP(fn0, tpset)) { return alCat("__xal_f_", fn0) }; return fn0 }()
		ft := alListHeadOr(ftypes, nil)
		lt := xalTypeToLeanInner(ft, tpset, smap, dmap, true)
		seg := alCat("(", fn, " : ", lt, ")")
		return xalDataCtorParams(
			alTail(fields),
			func() any { if pairp(ftypes) { return alTail(ftypes) }; return nil }(),
			tpset,
			smap,
			dmap,
			alCons(seg, acc),
		)
	}
}

// Does a Lean identifier coincide with the Lean name of one of a declaration's type parameters?
func xalTparamIdentClashP(ident any, tps any) any {
	if (!pairp(tps)) {
		return nil
	} else if alEqual(ident, xalLeanIdent(alHead(tps))) {
		return true
	} else {
		return xalTparamIdentClashP(ident, alTail(tps))
	}
}

// Emits all `| Ctor ... : TypeName` constructor lines of a Lean `inductive` ADT declaration.
func xalDataVariantLines(tretStr any, vs any, tpset any, smap any, dmap any, acc any) any {
	if (vs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		v := alHead(vs)
		vn := xalLeanVariantIdent(alAt(v, 0))
		fields := alAt(v, 1)
		ftypes := alAt(v, 2)
		pstrs := xalDataCtorParams(fields, ftypes, tpset, smap, dmap, nil)
		line := func() any { if (pstrs == nil) { return alCat("  | ", vn, " : ", tretStr, "\n") }; return alCat("  | ", vn, " ", xalJoin(pstrs, " "), " : ", tretStr, "\n") }()
		return xalDataVariantLines(tretStr, alTail(vs), tpset, smap, dmap, alCons(line, acc))
	}
}

// Check all variants, sharing completed type checks across their fields.
func xalDataDecidableEqMemo(vs any, tpset any, smap any, dmap any, depth any, memo any) (any, any) {
	if (vs == nil) {
		return true, memo
	} else {
		ok, next := xalAllDecidableEqMemo(alAt(alHead(vs), 2), tpset, smap, dmap, depth, memo)
		if alTruthy(ok) {
			return xalDataDecidableEqMemo(alTail(vs), tpset, smap, dmap, depth, next)
		} else {
			return nil, next
		}
	}
}

// Check equality eligibility for an inductive type using a fresh memo.
func xalDataDecidableEqPWith(vs any, tpset any, smap any, dmap any, depth any) any {
	ok, _memo := xalDataDecidableEqMemo(vs, tpset, smap, dmap, depth, map[any]any{})
	return ok
}

// Emits a Lean `inductive` declaration (with `Repr` and optional `DecidableEq`) for an Alien `data` type.
func xalEmitData(darec any, smap any, dmap any) any {
	tn := alAt(darec, 0)
	tnameStr := xalLeanTypeIdent(tn)
	vs := alAt(darec, 1)
	tparams := alAt(darec, 2)
	tpBind := xalFmtTparamBindersLoop(tparams, nil)
	tretStr := alCat(tnameStr, xalFmtTparamAppLoop(tparams, nil))
	der := func() any { if alTruthy(xalDataDecidableEqPWith(vs, tparams, smap, dmap, 16)) { return "  deriving Repr, DecidableEq\n\n" }; return "  deriving Repr\n\n" }()
	return alCat("inductive ", tnameStr, tpBind, " where\n", xalDataVariantLines(tretStr, vs, tparams, smap, dmap, nil), der)
}

// Emits all topologically sorted struct and data declarations in dependency order.
func xalEmitTypeDeclsLoop(tdecls any, smap any, dmap any, acc any) any {
	if (tdecls == nil) {
		return bytesConcat(reverse(acc))
	} else {
		td := alHead(tdecls)
		s := func() any { if alTruthy(xalnTagP(td, alSym("data"))) { return xalEmitData(alTail(td), smap, dmap) }; return xalEmitStruct(alTail(td), smap, dmap) }()
		return xalEmitTypeDeclsLoop(alTail(tdecls), smap, dmap, alCons(s, acc))
	}
}

// Non-zero divisor tracking inside vt (integer keys 0=nz-int, 1=nz-fx, disjoint from symbol keys)
// Retrieves the map of symbols proven nonzero (either unbounded int or mod-2^61 fixnum) from the value-typing env.
func xalVtGetNzMap(vt map[any]any, isFx bool) map[any]any {
	return alMapGetOr(vt, func() any { if alTruthy(isFx) { return 1 }; return 0 }(), map[any]any{})
}

// Tests whether a variable symbol is statically known to be nonzero in the current branch.
func xalVtIsNzP(vt map[any]any, sym any, isFx bool) bool {
	return (symbolp(sym) && alHas(xalVtGetNzMap(vt, isFx), sym))
}

// Records that a variable symbol is proven nonzero under the current branch condition.
func xalVtMarkNz(vt map[any]any, sym any, isFx bool) map[any]any {
	k := func() any { if alTruthy(isFx) { return 1 }; return 0 }()
	return alPut(vt, k, alPut(xalVtGetNzMap(vt, isFx), sym, true))
}

// Retrieves the map of variables proven to lie inside the 61-bit signed fixnum range from `vt`.
func xalVtGetFixMap(vt map[any]any) map[any]any {
	return alMapGetOr(vt, 2, map[any]any{})
}

// Tests whether a variable is statically known to be a valid 61-bit fixnum.
func xalVtIsFixP(vt map[any]any, sym any) bool {
	return (symbolp(sym) && alHas(xalVtGetFixMap(vt), sym))
}

// Records that a variable is proven to be within the 61-bit signed fixnum range.
func xalVtMarkFix(vt map[any]any, sym any) map[any]any {
	return alPut(vt, 2, alPut(xalVtGetFixMap(vt), sym, true))
}

// Vector bounds & integer interval tracking inside vt (integer keys:
// 3=nonneg, 4=cap-ok(i64vec), 5=lt-vlen/lt-sym alist, 6=vlen-min map,
// 7=vlen-alias alist, 9=int-bounds map, 10=le-vlen/le-sym alist,
// 11=vlen-exact map, 12=eq-vlen-pairs alist, 13=vlen-sym map)
// Maximum safe element count (2^25) accepted for `i64-vec-make` without risking runtime allocation traps.
func xalI64vecMaxLen() any {
	return 33554432
}

// Maximum safe element count accepted for `i32-vec-make` in typed vector bounds tracking.
func xalI32vecMaxLen() any {
	return 134217724
}

// Maximum safe element count accepted for `f32-vec-make` in typed vector bounds tracking.
func xalF32vecMaxLen() any {
	return 134217724
}

// Maximum safe element count (2^28) accepted for `u8-vec-make` in typed vector bounds tracking.
func xalU8vecMaxLen() any {
	return 268435456
}

// Lowest packed i64 lane, used to bound writes and reads in the extractor.
func xalI64MinVal() any {
	return -9223372036854775808
}

// Highest packed i64 lane, used to bound writes and reads in the extractor.
func xalI64MaxVal() any {
	return 9223372036854775807
}

// Minimum signed 32-bit integer value (-2^31) used by i32 interval and wrapping checks.
func xalI32MinVal() any {
	return (0 - 2147483648)
}

// Maximum signed 32-bit integer value (2^31 - 1) used by i32 interval and wrapping checks.
func xalI32MaxVal() any {
	return 2147483647
}

// Fetches a keyed sub-map from the `vt` refinement environment, defaulting to an empty map.
func xalVtGetMapK(vt map[any]any, k int64) map[any]any {
	return alMapGetOr(vt, k, map[any]any{})
}

// Fetches a keyed association list (e.g. `<`/`<=` length relations) from the `vt` refinement environment.
func xalVtGetListK(vt any, k any) any {
	return alGet(vt, k)
}

// Tests whether a variable is statically known to be non-negative in `vt`.
func xalVtIsNonnegP(vt any, sym any) any {
	return (symbolp(sym) && alHas(xalVtGetMapK(vt, 3), sym))
}

// Records a non-negativity fact for a variable in `vt`.
func xalVtMarkNonneg(vt any, sym any) any {
	return alPut(vt, 3, alPut(xalVtGetMapK(vt, 3), sym, true))
}

// Tests whether a variable is known to be within the safe `i64-vec` capacity cap.
func xalVtIsCapOkP(vt any, sym any) any {
	return (symbolp(sym) && alHas(xalVtGetMapK(vt, 4), sym))
}

// Marks a variable as bounded below the `i64-vec` allocation limit.
func xalVtMarkCapOk(vt any, sym any) any {
	return alPut(vt, 4, alPut(xalVtGetMapK(vt, 4), sym, true))
}

// Checks whether an `(a . b)` symbol pair appears in a relational fact list.
func xalAlistHasPairP(xs any, a any, b any) any {
	if (xs == nil) {
		return nil
	} else {
		p := alHead(xs)
		if (alTruthy(xalnTagP(p, a)) && alEq(alTail(p), b)) {
			return true
		} else {
			return xalAlistHasPairP(alTail(xs), a, b)
		}
	}
}

// Drops every relational pair mentioning a shadowed symbol from a `vt` association list.
func xalAlistDropSym(xs any, sym any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		p := alHead(xs)
		if (alTruthy(xalnTagP(p, sym)) || alEq(alTail(p), sym)) {
			return xalAlistDropSym(alTail(xs), sym, acc)
		} else {
			return xalAlistDropSym(alTail(xs), sym, alCons(p, acc))
		}
	}
}

// Looks up the target symbol associated with a key in a `vt` association list (e.g. vector length aliases).
func xalAlistGetSym(xs any, sym any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xalnTagP(alHead(xs), sym)) {
		return alTail(alHead(xs))
	} else {
		return xalAlistGetSym(alTail(xs), sym)
	}
}

// Records the strict inequality `isym < len(vsym)` (or `isym < sym`) in `vt` for vector bounds proofs.
func xalVtMarkLtVlen(vt any, isym any, vsym any) any {
	xs := xalVtGetListK(vt, 5)
	if alTruthy(xalAlistHasPairP(xs, isym, vsym)) {
		return vt
	} else {
		return alPut(vt, 5, alCons(alCons(isym, vsym), xs))
	}
}

// Queries whether `isym` is statically known to be strictly less than `vsym`'s length.
func xalVtIsLtVlenP(vt any, isym any, vsym any) any {
	return alAnd(
		symbolp(isym),
		func() any {
			return alAnd(symbolp(vsym), func() any { return xalAlistHasPairP(xalVtGetListK(vt, 5), isym, vsym) })
		},
	)
}

// Records the non-strict inequality `isym <= len(vsym)` (or `isym <= sym`) in `vt`.
func xalVtMarkLeVlen(vt any, isym any, vsym any) any {
	xs := xalVtGetListK(vt, 10)
	if alTruthy(xalAlistHasPairP(xs, isym, vsym)) {
		return vt
	} else {
		return alPut(vt, 10, alCons(alCons(isym, vsym), xs))
	}
}

// Queries whether `isym` is known to be `<=` (or `<`) `vsym`'s length.
func xalVtIsLeVlenP(vt any, isym any, vsym any) any {
	return alAnd(
		symbolp(isym),
		func() any {
			return alAnd(
				symbolp(vsym),
				func() any {
					return alOr(
						xalAlistHasPairP(xalVtGetListK(vt, 10), isym, vsym),
						func() any {
							return xalAlistHasPairP(xalVtGetListK(vt, 5), isym, vsym)
						},
					)
				},
			)
		},
	)
}

// Returns the statically known minimum length of a vector symbol, defaulting to 0.
func xalVtGetVlenMin(vt any, vsym any) any {
	if (!symbolp(vsym)) {
		return 0
	} else {
		v := alGet(xalVtGetMapK(vt, 6), vsym)
		if (v == nil) {
			return 0
		} else {
			return v
		}
	}
}

// Tightens the known minimum length of a vector symbol monotonically in `vt`.
func xalVtMarkVlenMin(vt any, vsym any, k any) any {
	m := xalVtGetMapK(vt, 6)
	cur := alGet(m, vsym)
	best := func() any { if ((!(cur == nil)) && (cur >= k)) { return cur }; return k }()
	return alPut(vt, 6, alPut(m, vsym, best))
}

// Returns the statically known exact length of a vector symbol, or nil if unknown.
func xalVtGetVlenExact(vt any, vsym any) any {
	if (!symbolp(vsym)) {
		return nil
	} else {
		return alGet(xalVtGetMapK(vt, 11), vsym)
	}
}

// Records an exact known length for a vector symbol and updates its minimum-length bound.
func xalVtMarkVlenExact(vt any, vsym any, k any) any {
	vt1 := xalVtMarkVlenMin(vt, vsym, k)
	return alPut(vt1, 11, alPut(xalVtGetMapK(vt1, 11), vsym, k))
}

// Records that a bound vector symbol shares the same length as an existing base vector symbol.
func xalVtMarkVlenAlias(vt any, asym any, tsym any) any {
	xs := xalVtGetListK(vt, 7)
	return alPut(vt, 7, alCons(alCons(asym, tsym), xs))
}

// Records that two vector symbols have equal length and propagates any known exact length between them.
func xalVtMarkEqVlen(vt any, a any, b any) any {
	if ((!symbolp(a)) || (!symbolp(b)) || alEq(a, b)) {
		return vt
	} else {
		xs := xalVtGetListK(vt, 12)
		vt1 := func() any { if (alTruthy(xalAlistHasPairP(xs, a, b)) || alTruthy(xalAlistHasPairP(xs, b, a))) { return vt }; return alPut(vt, 12, alCons(alCons(a, b), xs)) }()
		ea := xalVtGetVlenExact(vt1, a)
		eb := xalVtGetVlenExact(vt1, b)
		if (!(ea == nil)) {
			return xalVtMarkVlenExact(vt1, b, ea)
		} else if (!(eb == nil)) {
			return xalVtMarkVlenExact(vt1, a, eb)
		} else {
			return vt1
		}
	}
}

// Returns the integer variable symbol known to equal a vector's length, if any.
func xalVtGetVlenSym(vt any, vsym any) any {
	if (!symbolp(vsym)) {
		return nil
	} else {
		return alGet(xalVtGetMapK(vt, 13), vsym)
	}
}

// Links a vector with every other vector bound to the same symbolic length variable via `eq-vlen`.
func xalVtLinkVlenSymLoop(keys any, m any, vsym any, lsym any, vt any) any {
	if (keys == nil) {
		return vt
	} else {
		k := alHead(keys)
		vt1 := func() any { if ((!(alEq(k, vsym))) && alEq(alGet(m, k), lsym)) { return xalVtMarkEqVlen(vt, vsym, k) }; return vt }()
		return xalVtLinkVlenSymLoop(alTail(keys), m, vsym, lsym, vt1)
	}
}

// Associates a vector with its symbolic length variable and equates it with peer vectors sharing that variable.
func xalVtMarkVlenSym(vt any, vsym any, lsym any) any {
	if ((!symbolp(vsym)) || (!symbolp(lsym))) {
		return vt
	} else {
		m := xalVtGetMapK(vt, 13)
		m1 := alPut(m, vsym, lsym)
		vt1 := alPut(vt, 13, m1)
		return xalVtLinkVlenSymLoop(mapKeys(m1), m1, vsym, lsym, vt1)
	}
}

// Returns the `(lo . hi)` integer interval for a symbol, incorporating nonneg and capacity flags.
func xalVtGetIbound(vt any, sym any) any {
	if (!symbolp(sym)) {
		return alCons(nil, nil)
	} else {
		b := alGet(xalVtGetMapK(vt, 9), sym)
		lo0 := func() any { if (b == nil) { return nil }; return alHead(b) }()
		hi0 := func() any { if (b == nil) { return nil }; return alTail(b) }()
		lo1 := func() any { if ((lo0 == nil) && alTruthy(xalVtIsNonnegP(vt, sym))) { return 0 }; return lo0 }()
		hi1 := func() any { if ((hi0 == nil) && alTruthy(xalVtIsCapOkP(vt, sym))) { return xalI64vecMaxLen() }; return hi0 }()
		return alCons(lo1, hi1)
	}
}

// Intersects a symbol's integer interval with `[nlo, nhi]` and updates derived nonneg and capacity flags.
func xalVtRefineIbound(vt any, sym any, nlo any, nhi any) any {
	if (!symbolp(sym)) {
		return vt
	} else {
		cur := xalVtGetIbound(vt, sym)
		clo := alHead(cur)
		chi := alTail(cur)
		lo := func() any {
			if (nlo == nil) {
				return clo
			} else if (clo == nil) {
				return nlo
			} else if (clo >= nlo) {
				return clo
			} else {
				return nlo
			}
		}()
		hi := func() any {
			if (nhi == nil) {
				return chi
			} else if (chi == nil) {
				return nhi
			} else if (chi <= nhi) {
				return chi
			} else {
				return nhi
			}
		}()
		vt1 := alPut(vt, 9, alPut(xalVtGetMapK(vt, 9), sym, alCons(lo, hi)))
		vt2 := func() any { if ((!(lo == nil)) && (lo >= 0)) { return xalVtMarkNonneg(vt1, sym) }; return vt1 }()
		if ((!(hi == nil)) && (hi <= xalI64vecMaxLen())) {
			return xalVtMarkCapOk(vt2, sym)
		} else {
			return vt2
		}
	}
}

// Removes any `vlen-sym` entry whose vector key or length-variable value is shadowed by a new binding.
func xalMapDropVlenSymVal(keys any, m any, sym any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		v := alGet(m, k)
		if (alEq(k, sym) || alEq(v, sym)) {
			return xalMapDropVlenSymVal(alTail(keys), m, sym, acc)
		} else {
			return xalMapDropVlenSymVal(alTail(keys), m, sym, alPut(acc, k, v))
		}
	}
}

// Invalidates all refinement facts (nonzero, fixnum, bounds, length aliases) mentioning a newly shadowed variable.
func xalVtClearNz(vt any, sym any) any {
	m0 := xalVtGetNzMap(vt, nil)
	m1 := xalVtGetNzMap(vt, true)
	m2 := xalVtGetFixMap(vt)
	m3 := xalVtGetMapK(vt, 3)
	m4 := xalVtGetMapK(vt, 4)
	l5 := xalVtGetListK(vt, 5)
	m6 := xalVtGetMapK(vt, 6)
	l7 := xalVtGetListK(vt, 7)
	m9 := xalVtGetMapK(vt, 9)
	l10 := xalVtGetListK(vt, 10)
	m11 := xalVtGetMapK(vt, 11)
	l12 := xalVtGetListK(vt, 12)
	m13 := xalVtGetMapK(vt, 13)
	vt1 := func() any { if alHas(m0, sym) { return alPut(vt, 0, alDel(m0, sym)) }; return vt }()
	vt2 := func() any { if alHas(m1, sym) { return alPut(vt1, 1, alDel(m1, sym)) }; return vt1 }()
	vt3 := func() any { if alHas(m2, sym) { return alPut(vt2, 2, alDel(m2, sym)) }; return vt2 }()
	vt4 := func() any { if alHas(m3, sym) { return alPut(vt3, 3, alDel(m3, sym)) }; return vt3 }()
	vt5 := func() any { if alHas(m4, sym) { return alPut(vt4, 4, alDel(m4, sym)) }; return vt4 }()
	vt6 := func() any { if (l5 == nil) { return vt5 }; return alPut(vt5, 5, xalAlistDropSym(l5, sym, nil)) }()
	vt7 := func() any { if alHas(m6, sym) { return alPut(vt6, 6, alDel(m6, sym)) }; return vt6 }()
	vt8 := func() any { if (l7 == nil) { return vt7 }; return alPut(vt7, 7, xalAlistDropSym(l7, sym, nil)) }()
	vt9 := func() any { if alHas(m9, sym) { return alPut(vt8, 9, alDel(m9, sym)) }; return vt8 }()
	vt10 := func() any { if (l10 == nil) { return vt9 }; return alPut(vt9, 10, xalAlistDropSym(l10, sym, nil)) }()
	vt11 := func() any { if alHas(m11, sym) { return alPut(vt10, 11, alDel(m11, sym)) }; return vt10 }()
	vt12 := func() any { if (l12 == nil) { return vt11 }; return alPut(vt11, 12, xalAlistDropSym(l12, sym, nil)) }()
	vt13 := func() any { if (mapKeys(m13) == nil) { return vt12 }; return alPut(vt12, 13, xalMapDropVlenSymVal(mapKeys(m13), m13, sym, map[any]any{})) }()
	if alHas(vt13, sym) {
		return alDel(vt13, sym)
	} else {
		return vt13
	}
}

// Clears refinement facts for a list of newly bound symbols to keep lexical shadowing sound.
func xalVtClearSyms(vt any, syms any) any {
	if (syms == nil) {
		return vt
	} else {
		return xalVtClearSyms(xalVtClearNz(vt, alHead(syms)), alTail(syms))
	}
}

// Binds a variable to a type kind in `vt` after clearing stale refinement facts for that symbol.
func xalVtPutVar(vt any, sym any, kind any) any {
	return alPut(xalVtClearNz(vt, sym), sym, kind)
}

// Returns the maximum runtime element capacity associated with a typed vector length primitive.
func xalVecLenOpMax(hd any) any {
	if alEq(hd, alSym("i64-vec-len")) {
		return xalI64vecMaxLen()
	} else if (alEq(hd, alSym("i32-vec-len")) || alEq(hd, alSym("f32-vec-len"))) {
		return xalI32vecMaxLen()
	} else if alEq(hd, alSym("u8-vec-len")) {
		return xalU8vecMaxLen()
	} else {
		return nil
	}
}

// Traces length-preserving vector updates (`*-vec-set`, `*-vec-add`, `f32-vec-scale`) back to their base vector symbol.
func xalVecBaseSym(vexpr any, vt any) any {
	if symbolp(vexpr) {
		al := xalAlistGetSym(xalVtGetListK(vt, 7), vexpr)
		if (al == nil) {
			return vexpr
		} else {
			return al
		}
	} else if (pairp(vexpr) && alTruthy(xalProperListP(vexpr))) {
		hd := alHead(vexpr)
		alen := xalProperListLen(vexpr)
		if (((alEq(hd, alSym("i64-vec-set")) ||
					alEq(hd, alSym("i32-vec-set")) ||
					alEq(hd, alSym("u8-vec-set")) ||
					alEq(hd, alSym("f32-vec-set"))) &&
				(alen == 4)) ||
			((alEq(hd, alSym("i32-vec-add")) ||
					alEq(hd, alSym("f32-vec-add")) ||
					alEq(hd, alSym("f32-vec-scale"))) &&
				(alen == 3))) {
			return xalVecBaseSym(nth(1, vexpr), vt)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Alias delegating base-vector symbol resolution to `xal-vec-base-sym`.
func xalI64vecBaseSym(vexpr any, vt any) any {
	return xalVecBaseSym(vexpr, vt)
}

// Extracts the underlying vector symbol from a `(len v)` or `(*-vec-len v)` expression.
func xalVecLenExprSym(expr any, vt any) any {
	if (pairp(expr) &&
		alTruthy(xalProperListP(expr)) &&
		(xalProperListLen(expr) == 2) &&
		(alTruthy(xalnTagP(expr, alSym("i64-vec-len"))) ||
			alTruthy(xalnTagP(expr, alSym("i32-vec-len"))) ||
			alTruthy(xalnTagP(expr, alSym("u8-vec-len"))) ||
			alTruthy(xalnTagP(expr, alSym("f32-vec-len"))) ||
			alTruthy(xalnTagP(expr, alSym("len"))))) {
		return xalVecBaseSym(nth(1, expr), vt)
	} else {
		return nil
	}
}

// Alias delegating length-expression vector symbol extraction to `xal-vec-len-expr-sym`.
func xalI64vecLenExprSym(expr any, vt any) any {
	return xalVecLenExprSym(expr, vt)
}

// Extracts an integer constant value from a numeric literal or unary `(- n)` literal.
func xalConstIntVal(e any) any {
	if numberp(e) {
		return e
	} else if (pairp(e) &&
		alTruthy(xalnTagP(e, alSym("-"))) &&
		pairp(alTail(e)) &&
		(alTail(alTail(e)) == nil) &&
		numberp(alHead(alTail(e)))) {
		return (0 - alHead(alTail(e)))
	} else {
		return nil
	}
}

// Ensures a constant used in fixnum comparison refinement lies within the 61-bit signed fixnum range.
func xalSafeConstForCmp(c any, isFx any) any {
	return alAnd(
		numberp(c),
		func() any {
			return func() any {
				if alTruthy(isFx) {
					half := xalFxHalfConst()
					return ((c >= (0 - half)) && (c < half))
				} else {
					return true
				}
			}()
		},
	)
}

// Checks whether a non-nil interval endpoint can soundly refine a fixnum or unbounded integer comparison.
func xalSafeBoundForCmp(c any, isFx any) any {
	if (c == nil) {
		return nil
	} else if alTruthy(isFx) {
		return xalSafeConstForCmp(c, true)
	} else {
		return true
	}
}

// Performs lightweight interval analysis over integer arithmetic, typed vector reads, lengths, and `if` branches.
func xalExprIbound(expr any, vt any) any {
	if numberp(expr) {
		return alCons(expr, expr)
	} else if symbolp(expr) {
		return xalVtGetIbound(vt, expr)
	} else if (pairp(expr) && alTruthy(xalProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		alen := xalProperListLen(expr)
		if (alEq(hd, alSym("-")) && (alen == 2)) {
			b := xalExprIbound(nth(1, expr), vt)
			return alCons(func() any { if (alTail(b) == nil) { return nil }; return (0 - alTail(b)) }(), func() any { if (alHead(b) == nil) { return nil }; return (0 - alHead(b)) }())
		} else if (alEq(hd, alSym("+")) && (alen == 3)) {
			ba := xalExprIbound(nth(1, expr), vt)
			bb := xalExprIbound(nth(2, expr), vt)
			return alCons(func() any { if ((alHead(ba) == nil) || (alHead(bb) == nil)) { return nil }; return (alHead(ba) + alHead(bb)) }(), func() any { if ((alTail(ba) == nil) || (alTail(bb) == nil)) { return nil }; return (alTail(ba) + alTail(bb)) }())
		} else if (alEq(hd, alSym("-")) && (alen == 3)) {
			ba := xalExprIbound(nth(1, expr), vt)
			bb := xalExprIbound(nth(2, expr), vt)
			return alCons(func() any { if ((alHead(ba) == nil) || (alTail(bb) == nil)) { return nil }; return (alHead(ba) - alTail(bb)) }(), func() any { if ((alTail(ba) == nil) || (alHead(bb) == nil)) { return nil }; return (alTail(ba) - alHead(bb)) }())
		} else if (alEq(hd, alSym("u8-vec-ref")) && (alen == 3)) {
			return alCons(0, 255)
		} else if (alEq(hd, alSym("i64-vec-ref")) && (alen == 3)) {
			return alCons(xalI64MinVal(), xalI64MaxVal())
		} else if (alEq(hd, alSym("i32-vec-ref")) && (alen == 3)) {
			return alCons(xalI32MinVal(), xalI32MaxVal())
		} else {
			lmax := func() any { if (alen == 2) { return xalVecLenOpMax(hd) }; return nil }()
			if (!(lmax == nil)) {
				r := xalVecKnownLenRange(nth(1, expr), vt)
				if (!(alTail(r) == nil)) {
					return alCons(alTail(r), alTail(r))
				} else {
					return alCons(alHead(r), lmax)
				}
			} else if ((alEq(hd, alSym("len")) || alEq(hd, alSym("length")) || alEq(hd, alSym("string-length"))) &&
				(alen == 2)) {
				return alCons(0, nil)
			} else if (alEq(hd, alSym("if")) && (alen == 4)) {
				bt := xalExprIbound(nth(2, expr), xalVtAddNzFromPred(nth(1, expr), vt))
				bf := xalExprIbound(nth(3, expr), xalVtAddNzFromPred([]any{alSym("not"), nth(1, expr)}, vt))
				lo := func() any {
					if ((alHead(bt) == nil) || (alHead(bf) == nil)) {
						return nil
					} else if (alHead(bt) <= alHead(bf)) {
						return alHead(bt)
					} else {
						return alHead(bf)
					}
				}()
				hi := func() any {
					if ((alTail(bt) == nil) || (alTail(bf) == nil)) {
						return nil
					} else if (alTail(bt) >= alTail(bf)) {
						return alTail(bt)
					} else {
						return alTail(bf)
					}
				}()
				return alCons(lo, hi)
			} else {
				return alCons(nil, nil)
			}
		}
	} else {
		return alCons(nil, nil)
	}
}

// Returns the maximum safe allocation length for a typed `*-vec-make` constructor.
func xalVecMakeMax(hd any) any {
	if alEq(hd, alSym("i64-vec-make")) {
		return xalI64vecMaxLen()
	} else if (alEq(hd, alSym("i32-vec-make")) || alEq(hd, alSym("f32-vec-make"))) {
		return xalI32vecMaxLen()
	} else if alEq(hd, alSym("u8-vec-make")) {
		return xalU8vecMaxLen()
	} else {
		return nil
	}
}

// Extracts compile-time element expressions from a quoted list or `(list ...)` literal for `*-vec-from-list` checks.
func xalLiteralListElems(expr any) any {
	if (expr == nil) {
		return alCons(true, nil)
	} else if (pairp(expr) && alTruthy(xalProperListP(expr))) {
		hd := alHead(expr)
		if (alEq(hd, alSym("quote")) && pairp(alTail(expr)) && (alTail(alTail(expr)) == nil)) {
			q := alHead(alTail(expr))
			if ((q == nil) || (pairp(q) && alTruthy(xalProperListP(q)))) {
				return alCons(true, q)
			} else {
				return alCons(nil, nil)
			}
		} else if alEq(hd, alSym("list")) {
			return alCons(true, alTail(expr))
		} else {
			return alCons(nil, nil)
		}
	} else {
		return alCons(nil, nil)
	}
}

// Returns the maximum safe length accepted for a typed `*-vec-from-list` constructor.
func xalVecFromListMax(hd any) any {
	if alEq(hd, alSym("i64-vec-from-list")) {
		return xalI64vecMaxLen()
	} else if (alEq(hd, alSym("i32-vec-from-list")) || alEq(hd, alSym("f32-vec-from-list"))) {
		return xalI32vecMaxLen()
	} else if alEq(hd, alSym("u8-vec-from-list")) {
		return xalU8vecMaxLen()
	} else {
		return nil
	}
}

// Computes `(min-len . exact-len)` for a typed vector expression across constructors, aliases, and length-preserving ops.
func xalVecKnownLenRange(vexpr any, vt any) any {
	if symbolp(vexpr) {
		al0 := xalAlistGetSym(xalVtGetListK(vt, 7), vexpr)
		al := func() any { if (al0 == nil) { return vexpr }; return al0 }()
		d := xalVtGetVlenMin(vt, vexpr)
		a := xalVtGetVlenMin(vt, al)
		ml := func() any { if (d >= a) { return d }; return a }()
		ed := xalVtGetVlenExact(vt, vexpr)
		ea := xalVtGetVlenExact(vt, al)
		ex := func() any { if (!(ed == nil)) { return ed }; return ea }()
		ml2 := func() any { if ((!(ex == nil)) && (ex > ml)) { return ex }; return ml }()
		return alCons(ml2, ex)
	} else if (pairp(vexpr) && alTruthy(xalProperListP(vexpr))) {
		hd := alHead(vexpr)
		alen := xalProperListLen(vexpr)
		mmax := func() any { if (alen == 3) { return xalVecMakeMax(hd) }; return nil }()
		if (!(mmax == nil)) {
			nb := xalExprIbound(nth(1, vexpr), vt)
			lo := alHead(nb)
			hi := alTail(nb)
			if ((!(lo == nil)) && (lo >= 0) && (!(hi == nil)) && (hi <= mmax)) {
				return alCons(lo, func() any { if (lo == hi) { return lo }; return nil }())
			} else {
				return alCons(0, nil)
			}
		} else {
			flmax := func() any { if (alen == 2) { return xalVecFromListMax(hd) }; return nil }()
			if (!(flmax == nil)) {
				lr := xalLiteralListElems(nth(1, vexpr))
				if alTruthy(alHead(lr)) {
					k := xalProperListLen(alTail(lr))
					if ((k >= 0) && (k <= flmax)) {
						return alCons(k, k)
					} else {
						return alCons(0, nil)
					}
				} else {
					return alCons(0, nil)
				}
			} else if (((alEq(hd, alSym("i64-vec-set")) ||
						alEq(hd, alSym("i32-vec-set")) ||
						alEq(hd, alSym("u8-vec-set")) ||
						alEq(hd, alSym("f32-vec-set"))) &&
					(alen == 4)) ||
				(alEq(hd, alSym("f32-vec-scale")) && (alen == 3))) {
				return xalVecKnownLenRange(nth(1, vexpr), vt)
			} else if ((alEq(hd, alSym("i32-vec-add")) || alEq(hd, alSym("f32-vec-add"))) && (alen == 3)) {
				ra := xalVecKnownLenRange(nth(1, vexpr), vt)
				rb := xalVecKnownLenRange(nth(2, vexpr), vt)
				ml := func() any { if (alHead(ra) >= alHead(rb)) { return alHead(ra) }; return alHead(rb) }()
				ex := func() any { if (!(alTail(ra) == nil)) { return alTail(ra) }; return alTail(rb) }()
				return alCons(ml, ex)
			} else {
				return alCons(0, nil)
			}
		}
	} else {
		return alCons(0, nil)
	}
}

// Returns the statically guaranteed minimum length of a vector expression.
func xalI64vecKnownMinLen(vexpr any, vt any) any {
	return alHead(xalVecKnownLenRange(vexpr, vt))
}

// Recovers a symbolic integer variable known to equal a vector expression's length.
func xalVecExprLenSym(vexpr any, vt any) any {
	bs := xalVecBaseSym(vexpr, vt)
	s1 := func() any { if symbolp(vexpr) { return xalVtGetVlenSym(vt, vexpr) }; return nil }()
	if (!(s1 == nil)) {
		return s1
	} else {
		s2 := func() any { if (!(bs == nil)) { return xalVtGetVlenSym(vt, bs) }; return nil }()
		if (!(s2 == nil)) {
			return s2
		} else if (pairp(vexpr) && alTruthy(xalProperListP(vexpr))) {
			hd := alHead(vexpr)
			alen := xalProperListLen(vexpr)
			if ((alen == 3) && (!(xalVecMakeMax(hd) == nil)) && symbolp(nth(1, vexpr))) {
				return nth(1, vexpr)
			} else if (((alEq(hd, alSym("i64-vec-set")) ||
						alEq(hd, alSym("i32-vec-set")) ||
						alEq(hd, alSym("u8-vec-set")) ||
						alEq(hd, alSym("f32-vec-set"))) &&
					(alen == 4)) ||
				((alEq(hd, alSym("i32-vec-add")) ||
						alEq(hd, alSym("f32-vec-add")) ||
						alEq(hd, alSym("f32-vec-scale"))) &&
					(alen == 3))) {
				return xalVecExprLenSym(nth(1, vexpr), vt)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Runs BFS over equal-length vector pairs in `vt` to decide whether two vectors share equal length transitively.
func xalEqVlenReachLoop(work any, visited any, target any, pairs any) any {
	if (work == nil) {
		return nil
	} else {
		cur := alHead(work)
		rem := alTail(work)
		if alEq(cur, target) {
			return true
		} else if alHas(visited, cur) {
			return xalEqVlenReachLoop(rem, visited, target, pairs)
		} else {
			next := xalEqVlenNeighbors(pairs, cur, rem)
			return xalEqVlenReachLoop(next, alPut(visited, cur, true), target, pairs)
		}
	}
}

// Collects direct undirected neighbors of a vector symbol in the `eq-vlen` pair graph.
func xalEqVlenNeighbors(pairs any, cur any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		a := alHead(p)
		b := alTail(p)
		acc1 := func() any {
			if alEq(a, cur) {
				return alCons(b, acc)
			} else if alEq(b, cur) {
				return alCons(a, acc)
			} else {
				return acc
			}
		}()
		return xalEqVlenNeighbors(alTail(pairs), cur, acc1)
	}
}

// Proves that two typed vectors have identical length (by exact size, base alias, `eq-vlen` graph, or shared len var).
func xalVecSameLenP(va any, vb any, vt any) any {
	ra := xalVecKnownLenRange(va, vt)
	rb := xalVecKnownLenRange(vb, vt)
	if ((!(alTail(ra) == nil)) && (!(alTail(rb) == nil)) && (alTail(ra) == alTail(rb))) {
		return true
	} else {
		ba := xalVecBaseSym(va, vt)
		bb := xalVecBaseSym(vb, vt)
		if ((!(ba == nil)) &&
			(!(bb == nil)) &&
			(alEq(ba, bb) ||
				alTruthy(xalEqVlenReachLoop([]any{ba}, map[any]any{}, bb, xalVtGetListK(vt, 12))))) {
			return true
		} else {
			sa := xalVecExprLenSym(va, vt)
			sb := xalVecExprLenSym(vb, vt)
			return ((!(sa == nil)) && (!(sb == nil)) && alEq(sa, sb))
		}
	}
}

// Transfers vector length ranges, aliases, length symbols, and integer intervals onto a newly bound `let`/`let*` variable.
func xalVtBindI64vecInfoIn(vt any, sym any, valExpr any, evVt any, boundSet any) any {
	rg := xalVecKnownLenRange(valExpr, evVt)
	ml := alHead(rg)
	ex := alTail(rg)
	bs := xalVecBaseSym(valExpr, evVt)
	lsym := xalVecExprLenSym(valExpr, evVt)
	vt1 := func() any { if (ml > 0) { return xalVtMarkVlenMin(vt, sym, ml) }; return vt }()
	vt2 := func() any { if (!(ex == nil)) { return xalVtMarkVlenExact(vt1, sym, ex) }; return vt1 }()
	vt3 := func() any { if ((!(bs == nil)) && (!(alEq(bs, sym))) && ((boundSet == nil) || (!(alHas(boundSet, bs))))) { return xalVtMarkVlenAlias(vt2, sym, bs) }; return vt2 }()
	vt4 := func() any { if ((!(lsym == nil)) && (!(alEq(lsym, sym))) && ((boundSet == nil) || (!(alHas(boundSet, lsym))))) { return xalVtMarkVlenSym(vt3, sym, lsym) }; return vt3 }()
	vt5 := func() any {
		if (pairp(valExpr) &&
			alTruthy(xalProperListP(valExpr)) &&
			(xalProperListLen(valExpr) == 2) &&
			(!(xalVecLenOpMax(alHead(valExpr)) == nil))) {
			arg1 := nth(1, valExpr)
			varg := xalVecBaseSym(arg1, evVt)
			if ((!(varg == nil)) &&
				(!(alEq(varg, sym))) &&
				((boundSet == nil) ||
					((!(alHas(boundSet, varg))) && (!(symbolp(arg1) && alHas(boundSet, arg1)))))) {
				return xalVtMarkVlenSym(vt4, varg, sym)
			} else {
				return vt4
			}
		} else {
			return vt4
		}
	}()
	ib := xalExprIbound(valExpr, evVt)
	if ((bs == nil) && ((!(alHead(ib) == nil)) || (!(alTail(ib) == nil)))) {
		return xalVtRefineIbound(vt5, sym, alHead(ib), alTail(ib))
	} else {
		return vt5
	}
}

// Convenience wrapper propagating vector/interval facts for a single sequential binding.
func xalVtBindI64vecInfo(vt any, sym any, valExpr any, evVt any) any {
	return xalVtBindI64vecInfoIn(vt, sym, valExpr, evVt, nil)
}

// Refines integer intervals, vector minimum/exact lengths, and `<`/`<=`/`=` vector relations from a comparison branch.
func xalVtAddCmpBounds(hd any, a any, b any, isFx any, vt any) any {
	al := xalVecLenExprSym(a, vt)
	bl := xalVecLenExprSym(b, vt)
	ba := xalExprIbound(a, vt)
	bb := xalExprIbound(b, vt)
	blo := func() any { if alTruthy(xalSafeBoundForCmp(alHead(bb), isFx)) { return alHead(bb) }; return nil }()
	bhi := func() any { if alTruthy(xalSafeBoundForCmp(alTail(bb), isFx)) { return alTail(bb) }; return nil }()
	alo := func() any { if alTruthy(xalSafeBoundForCmp(alHead(ba), isFx)) { return alHead(ba) }; return nil }()
	ahi := func() any { if alTruthy(xalSafeBoundForCmp(alTail(ba), isFx)) { return alTail(ba) }; return nil }()
	if (alEq(hd, alSym(">=")) || alEq(hd, alSym("fx>="))) {
		vt1 := func() any { if (symbolp(a) && (!(blo == nil))) { return xalVtRefineIbound(vt, a, blo, nil) }; return vt }()
		vt2 := func() any { if (symbolp(b) && (!(ahi == nil))) { return xalVtRefineIbound(vt1, b, nil, ahi) }; return vt1 }()
		vt3 := func() any { if ((!(al == nil)) && (!(blo == nil)) && (blo >= 1)) { return xalVtMarkVlenMin(vt2, al, blo) }; return vt2 }()
		vt4 := func() any { if ((!(al == nil)) && symbolp(b)) { return xalVtMarkLeVlen(vt3, b, al) }; return vt3 }()
		if (symbolp(a) && symbolp(b)) {
			return xalVtMarkLeVlen(vt4, b, a)
		} else {
			return vt4
		}
	} else if (alEq(hd, alSym(">")) || alEq(hd, alSym("fx>"))) {
		vt1 := func() any { if (symbolp(a) && (!(blo == nil))) { return xalVtRefineIbound(vt, a, (blo + 1), nil) }; return vt }()
		vt2 := func() any { if (symbolp(b) && (!(ahi == nil))) { return xalVtRefineIbound(vt1, b, nil, (ahi - 1)) }; return vt1 }()
		vt3 := func() any { if ((!(al == nil)) && symbolp(b)) { return xalVtMarkLeVlen(xalVtMarkLtVlen(vt2, b, al), b, al) }; return vt2 }()
		vt4 := func() any { if (symbolp(a) && symbolp(b)) { return xalVtMarkLeVlen(xalVtMarkLtVlen(vt3, b, a), b, a) }; return vt3 }()
		if ((!(al == nil)) && (!(blo == nil)) && (blo >= 0)) {
			return xalVtMarkVlenMin(vt4, al, (blo + 1))
		} else {
			return vt4
		}
	} else if (alEq(hd, alSym("<=")) || alEq(hd, alSym("fx<="))) {
		return xalVtAddCmpBounds(
			func() any { if alTruthy(isFx) { return alSym("fx>=") }; return alSym(">=") }(),
			b,
			a,
			isFx,
			vt,
		)
	} else if (alEq(hd, alSym("<")) || alEq(hd, alSym("fx<"))) {
		return xalVtAddCmpBounds(
			func() any { if alTruthy(isFx) { return alSym("fx>") }; return alSym(">") }(),
			b,
			a,
			isFx,
			vt,
		)
	} else if (alEq(hd, alSym("=")) || alEq(hd, alSym("fx="))) {
		vt1 := xalVtAddCmpBounds(
			func() any { if alTruthy(isFx) { return alSym("fx>=") }; return alSym(">=") }(),
			a,
			b,
			isFx,
			vt,
		)
		vt2 := xalVtAddCmpBounds(
			func() any { if alTruthy(isFx) { return alSym("fx>=") }; return alSym(">=") }(),
			b,
			a,
			isFx,
			vt1,
		)
		vt3 := func() any { if ((!(al == nil)) && (!(bl == nil))) { return xalVtMarkEqVlen(vt2, al, bl) }; return vt2 }()
		vt4 := func() any { if ((!(al == nil)) && symbolp(b)) { return xalVtMarkVlenSym(vt3, al, b) }; return vt3 }()
		vt5 := func() any { if ((!(bl == nil)) && symbolp(a)) { return xalVtMarkVlenSym(vt4, bl, a) }; return vt4 }()
		vt6 := func() any { if ((!(al == nil)) && (!(blo == nil)) && (!(bhi == nil)) && (blo == bhi) && (blo >= 0)) { return xalVtMarkVlenExact(vt5, al, blo) }; return vt5 }()
		if ((!(bl == nil)) && (!(alo == nil)) && (!(ahi == nil)) && (alo == ahi) && (alo >= 0)) {
			return xalVtMarkVlenExact(vt6, bl, alo)
		} else {
			return vt6
		}
	} else {
		return vt
	}
}

// Checks that every operand in an argument list is statically proven to stay within the 61-bit fixnum range.
func xalFix61ExprListP(args any, vt any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xalFix61ExprP(alHead(args), vt)) {
		return xalFix61ExprListP(alTail(args), vt)
	} else {
		return nil
	}
}

// Checks whether an expression is guaranteed to produce a 61-bit signed fixnum (preventing runtime trap mismatch).
func xalFix61ExprP(expr any, vt any) any {
	if numberp(expr) {
		return xalSafeConstForCmp(expr, true)
	} else if symbolp(expr) {
		return xalVtIsFixP(vt, expr)
	} else if (pairp(expr) && alTruthy(xalProperListP(expr)) && symbolp(alHead(expr))) {
		hd := alHead(expr)
		args := alTail(expr)
		if (!(xalFxBinIntFn(hd) == nil)) {
			return xalFix61ExprListP(args, vt)
		} else if (alEq(hd, alSym("if")) && (xalProperListLen(args) == 3)) {
			return alAnd(xalFix61ExprP(nth(1, args), vt), func() any { return xalFix61ExprP(nth(2, args), vt) })
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Applies De Morgan's law on `(not (or a b ...))` to record negated refinement facts for every disjunct.
func xalVtAddNzFromNotOr(args any, vt any) any {
	if (args == nil) {
		return vt
	} else {
		return xalVtAddNzFromNotOr(alTail(args), xalVtAddNzFromPred([]any{alSym("not"), alHead(args)}, vt))
	}
}

// Folds a conjunction of predicate expressions into `vt` to refine nonzero, interval, and vector-length facts.
func xalVtAddNzFromPreds(preds any, vt any) any {
	if (preds == nil) {
		return vt
	} else {
		return xalVtAddNzFromPreds(alTail(preds), xalVtAddNzFromPred(alHead(preds), vt))
	}
}

// Extracts nonzero-divisor and comparison-bound refinements from a branch condition or `requires` predicate.
func xalVtAddNzFromPred(pred any, vt any) any {
	if (!(pairp(pred) && alTruthy(xalProperListP(pred)) && symbolp(alHead(pred)))) {
		return vt
	} else {
		hd := alHead(pred)
		args := alTail(pred)
		len_2 := xalProperListLen(args)
		if alEq(hd, alSym("and")) {
			return xalVtAddNzFromPreds(args, vt)
		} else if (alEq(hd, alSym("not")) && (len_2 == 1)) {
			inner := alHead(args)
			if (!(pairp(inner) && alTruthy(xalProperListP(inner)) && symbolp(alHead(inner)))) {
				return vt
			} else {
				ihd := alHead(inner)
				iargs := alTail(inner)
				ilen := xalProperListLen(alTail(inner))
				if (alEq(ihd, alSym("not")) && (ilen == 1)) {
					return xalVtAddNzFromPred(alHead(iargs), vt)
				} else if alEq(ihd, alSym("or")) {
					return xalVtAddNzFromNotOr(iargs, vt)
				} else if ((alEq(ihd, alSym("=")) || alEq(ihd, alSym("fx="))) && (ilen == 2)) {
					a := nth(0, iargs)
					b := nth(1, iargs)
					isFx := alEq(ihd, alSym("fx="))
					if (symbolp(a) && alTruthy(xalZeroLitP(b, isFx))) {
						return xalVtMarkNz(vt, a, isFx)
					} else if (symbolp(b) && alTruthy(xalZeroLitP(a, isFx))) {
						return xalVtMarkNz(vt, b, isFx)
					} else {
						return vt
					}
				} else if (alEq(ihd, alSym("<=")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym(">"), nth(0, iargs), nth(1, iargs)}, vt)
				} else if (alEq(ihd, alSym("fx<=")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym("fx>"), nth(0, iargs), nth(1, iargs)}, vt)
				} else if (alEq(ihd, alSym(">=")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym("<"), nth(0, iargs), nth(1, iargs)}, vt)
				} else if (alEq(ihd, alSym("fx>=")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym("fx<"), nth(0, iargs), nth(1, iargs)}, vt)
				} else if (alEq(ihd, alSym("<")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym(">="), nth(0, iargs), nth(1, iargs)}, vt)
				} else if (alEq(ihd, alSym("fx<")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym("fx>="), nth(0, iargs), nth(1, iargs)}, vt)
				} else if (alEq(ihd, alSym(">")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym("<="), nth(0, iargs), nth(1, iargs)}, vt)
				} else if (alEq(ihd, alSym("fx>")) && (ilen == 2)) {
					return xalVtAddNzFromPred([]any{alSym("fx<="), nth(0, iargs), nth(1, iargs)}, vt)
				} else {
					return vt
				}
			}
		} else if (len_2 == 2) {
			a := nth(0, args)
			b := nth(1, args)
			isFx := xalFxCmpOpP(hd)
			vt1 := func() any {
				if (alEq(hd, alSym(">")) || alEq(hd, alSym("fx>"))) {
					if (symbolp(a) && alTruthy(xalSafeConstForCmp(b, isFx)) && (b >= 0)) {
						return xalVtMarkNz(vt, a, isFx)
					} else if (symbolp(b) && alTruthy(xalSafeConstForCmp(a, isFx)) && (a <= 0)) {
						return xalVtMarkNz(vt, b, isFx)
					} else {
						return vt
					}
				} else if (alEq(hd, alSym("<")) || alEq(hd, alSym("fx<"))) {
					if (symbolp(a) && alTruthy(xalSafeConstForCmp(b, isFx)) && (b <= 0)) {
						return xalVtMarkNz(vt, a, isFx)
					} else if (symbolp(b) && alTruthy(xalSafeConstForCmp(a, isFx)) && (a >= 0)) {
						return xalVtMarkNz(vt, b, isFx)
					} else {
						return vt
					}
				} else if (alEq(hd, alSym(">=")) || alEq(hd, alSym("fx>="))) {
					if (symbolp(a) && alTruthy(xalSafeConstForCmp(b, isFx)) && (b >= 1)) {
						return xalVtMarkNz(vt, a, isFx)
					} else if (symbolp(b) && alTruthy(xalSafeConstForCmp(a, isFx)) && (a <= -1)) {
						return xalVtMarkNz(vt, b, isFx)
					} else {
						return vt
					}
				} else if (alEq(hd, alSym("<=")) || alEq(hd, alSym("fx<="))) {
					if (symbolp(a) && alTruthy(xalSafeConstForCmp(b, isFx)) && (b <= -1)) {
						return xalVtMarkNz(vt, a, isFx)
					} else if (symbolp(b) && alTruthy(xalSafeConstForCmp(a, isFx)) && (a >= 1)) {
						return xalVtMarkNz(vt, b, isFx)
					} else {
						return vt
					}
				} else if (alEq(hd, alSym("=")) || alEq(hd, alSym("fx="))) {
					if (symbolp(a) && alTruthy(xalNonzeroLitP(b, isFx))) {
						return xalVtMarkNz(vt, a, isFx)
					} else if (symbolp(b) && alTruthy(xalNonzeroLitP(a, isFx))) {
						return xalVtMarkNz(vt, b, isFx)
					} else {
						return vt
					}
				} else {
					return vt
				}
			}()
			return xalVtAddCmpBounds(hd, a, b, isFx, vt1)
		} else {
			return vt
		}
	}
}

// Verifies that a division/modulo divisor is statically known nonzero (unbounded or mod-2^61 for fixnum ops).
func xalDivDivisorSafeP(dexpr any, vt any, isFx any) any {
	if numberp(dexpr) {
		return xalNonzeroLitP(dexpr, isFx)
	} else if symbolp(dexpr) {
		return xalVtIsNzP(vt, dexpr, isFx)
	} else {
		return nil
	}
}

// Checks that a `*-vec-make` length argument is statically proven to lie in `[0, maxcap]`.
func xalVecLenArgSafeP(nexpr any, maxcap any, vt any) any {
	b := xalExprIbound(nexpr, vt)
	return ((!(alHead(b) == nil)) && (alHead(b) >= 0) && (!(alTail(b) == nil)) && (alTail(b) <= maxcap))
}

// Proves a packed lane is either a fixnum or an integer within the full signed 64-bit range.
func xalI64ValSafeP(vexpr any, vt any) any {
	return alOr(
		xalFix61ExprP(vexpr, vt),
		func() any {
			return func() any {
				b := xalExprIbound(vexpr, vt)
				return ((!(alHead(b) == nil)) &&
					(alHead(b) >= xalI64MinVal()) &&
					(!(alTail(b) == nil)) &&
					(alTail(b) <= xalI64MaxVal()))
			}()
		},
	)
}

// Verifies that an integer expression's interval fits inside signed 32-bit `[-2^31, 2^31-1]` without wrapping mismatch.
func xalI32ValSafeP(vexpr any, vt any) any {
	b := xalExprIbound(vexpr, vt)
	return ((!(alHead(b) == nil)) &&
		(alHead(b) >= xalI32MinVal()) &&
		(!(alTail(b) == nil)) &&
		(alTail(b) <= xalI32MaxVal()))
}

// Verifies that an integer expression's interval fits inside unsigned byte range `[0, 255]`.
func xalU8ValSafeP(vexpr any, vt any) any {
	b := xalExprIbound(vexpr, vt)
	return ((!(alHead(b) == nil)) && (alHead(b) >= 0) && (!(alTail(b) == nil)) && (alTail(b) <= 255))
}

// Verifies that every operand of an arithmetic expression can safely convert to a runtime float value.
func xalF32ArgsSafeP(args any, vt any) any {
	if (args == nil) {
		return true
	} else if alTruthy(xalF32ValSafeP(alHead(args), vt)) {
		return xalF32ArgsSafeP(alTail(args), vt)
	} else {
		return nil
	}
}

// Checks that an expression is statically known numeric and trap-free so f32 conversion matches the Lean model.
func xalF32ValSafeP(vexpr any, vt any) any {
	if numberp(vexpr) {
		return true
	} else if symbolp(vexpr) {
		k := alGet(vt, vexpr)
		return alOr(
			alEq(k, alSym("float")),
			func() any {
				return alOr(
					alEq(k, alSym("int")),
					func() any {
						return alOr(
							xalVtIsFixP(vt, vexpr),
							func() any {
								return ((!(alHead(xalVtGetIbound(vt, vexpr)) == nil)) || (!(alTail(xalVtGetIbound(vt, vexpr)) == nil)))
							},
						)
					},
				)
			},
		)
	} else if (pairp(vexpr) && alTruthy(xalProperListP(vexpr)) && symbolp(alHead(vexpr))) {
		hd := alHead(vexpr)
		args := alTail(vexpr)
		alen := xalProperListLen(args)
		if (alEq(hd, alSym("+")) || alEq(hd, alSym("*"))) {
			return xalF32ArgsSafeP(args, vt)
		} else if alEq(hd, alSym("-")) {
			return alAnd((alen >= 1), func() any { return xalF32ArgsSafeP(args, vt) })
		} else if (alEq(hd, alSym("/")) || alEq(hd, alSym("mod"))) {
			return alAnd(
				(alen == 2),
				func() any {
					return alAnd(
						xalF32ValSafeP(nth(0, args), vt),
						func() any {
							return alAnd(
								xalF32ValSafeP(nth(1, args), vt),
								func() any {
									return xalDivDivisorSafeP(nth(1, args), vt, nil)
								},
							)
						},
					)
				},
			)
		} else if (alEq(hd, alSym("f32-vec-ref")) ||
			alEq(hd, alSym("i32-vec-ref")) ||
			alEq(hd, alSym("u8-vec-ref")) ||
			alEq(hd, alSym("i64-vec-ref")) ||
			alEq(hd, alSym("i32-vec-dot"))) {
			return xalVecSafeP(hd, args, vt)
		} else if ((alEq(hd, alSym("i32-vec-sum")) || alEq(hd, alSym("i32-vec-len"))) && (alen == 1)) {
			return (symbolp(alHead(args)) && alEq(alGet(vt, alHead(args)), alSym("i32vec")))
		} else if ((alEq(hd, alSym("u8-vec-sum")) || alEq(hd, alSym("u8-vec-len"))) && (alen == 1)) {
			return (symbolp(alHead(args)) && alEq(alGet(vt, alHead(args)), alSym("u8vec")))
		} else if ((alEq(hd, alSym("i64-vec-sum")) || alEq(hd, alSym("i64-vec-len"))) && (alen == 1)) {
			return (symbolp(alHead(args)) && alEq(alGet(vt, alHead(args)), alSym("i64vec")))
		} else if (alEq(hd, alSym("f32-vec-len")) && (alen == 1)) {
			return (symbolp(alHead(args)) && alEq(alGet(vt, alHead(args)), alSym("f32vec")))
		} else if ((alEq(hd, alSym("len")) || alEq(hd, alSym("length"))) && (alen == 1)) {
			return true
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Validates that every element in a literal list fits the target typed vector's element domain.
// A quoted list is data, never code: its elements must be numeric literals (`(+ 1 2)` there traps at runtime).
func xalVecElemsSafeP(kind any, xs any, vt any, quoted any) any {
	if (xs == nil) {
		return true
	} else {
		x := alHead(xs)
		litOk := ((quoted == nil) || numberp(x) || (alEq(kind, alSym("f32")) && f64p(x)))
		ok := alAnd(
			litOk,
			func() any {
				return func() any {
					if alEq(kind, alSym("i64")) {
						return xalI64ValSafeP(x, vt)
					} else if alEq(kind, alSym("i32")) {
						return xalI32ValSafeP(x, vt)
					} else if alEq(kind, alSym("u8")) {
						return xalU8ValSafeP(x, vt)
					} else {
						return xalF32ValSafeP(x, vt)
					}
				}()
			},
		)
		if alTruthy(ok) {
			return xalVecElemsSafeP(kind, alTail(xs), vt, quoted)
		} else {
			return nil
		}
	}
}

// Proves a `*-vec-from-list` call uses a compile-time list within capacity whose elements cannot trap.
func xalVecFromListSafeP(kind any, lexpr any, maxcap any, vt any) any {
	return xalLetOkNil(
		elems(xalLiteralListElems(lexpr))(),
		func() any {
			k := xalProperListLen(elems)
			return alAnd(
				(k >= 0),
				func() any {
					return alAnd(
						(k <= maxcap),
						func() any {
							return xalVecElemsSafeP(kind, elems, vt, xalnTagP(lexpr, alSym("quote")))
						},
					)
				},
			)
		}(),
	)
}

// Proves a vector index satisfies `0 <= idx < len(v)` via interval bounds or symbolic `< vlen` facts.
func xalVecIdxSafeP(vexpr any, iexpr any, vt any) any {
	ib := xalExprIbound(iexpr, vt)
	rg := xalVecKnownLenRange(vexpr, vt)
	ml := alHead(rg)
	if ((!(alHead(ib) == nil)) && (alHead(ib) >= 0) && (!(alTail(ib) == nil)) && (alTail(ib) < ml)) {
		return true
	} else if symbolp(iexpr) {
		vsym := xalVecBaseSym(vexpr, vt)
		lsym := xalVecExprLenSym(vexpr, vt)
		return alAnd(
			(!(alHead(ib) == nil)),
			func() any {
				return alAnd(
					(alHead(ib) >= 0),
					func() any {
						return alOr(
							alAnd((!(vsym == nil)), func() any { return xalVtIsLtVlenP(vt, iexpr, vsym) }),
							func() any {
								return alAnd((!(lsym == nil)), func() any { return xalVtIsLtVlenP(vt, iexpr, lsym) })
							},
						)
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Alias delegating typed vector index bounds checking to `xal-vec-idx-safe-p`.
func xalI64vecIdxSafeP(vexpr any, iexpr any, vt any) any {
	return xalVecIdxSafeP(vexpr, iexpr, vt)
}

// Proves a `u8-vec-find` start offset satisfies `0 <= start <= len(v)` so it cannot trigger an OOB trap.
func xalVecStartSafeP(vexpr any, sexpr any, vt any) any {
	sb := xalExprIbound(sexpr, vt)
	rg := xalVecKnownLenRange(vexpr, vt)
	ml := alHead(rg)
	if ((!(alHead(sb) == nil)) && (alHead(sb) >= 0) && (!(alTail(sb) == nil)) && (alTail(sb) <= ml)) {
		return true
	} else if symbolp(sexpr) {
		vsym := xalVecBaseSym(vexpr, vt)
		lsym := xalVecExprLenSym(vexpr, vt)
		return alAnd(
			(!(alHead(sb) == nil)),
			func() any {
				return alAnd(
					(alHead(sb) >= 0),
					func() any {
						return alOr(
							alAnd((!(vsym == nil)), func() any { return xalVtIsLeVlenP(vt, sexpr, vsym) }),
							func() any {
								return alAnd((!(lsym == nil)), func() any { return xalVtIsLeVlenP(vt, sexpr, lsym) })
							},
						)
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Lists typed-vector primitives that require static bounds, domain, or equal-length proofs before typed lowering.
func xalVecSafeOpP(hd any) any {
	return (alEq(hd, alSym("i64-vec-make")) ||
		alEq(hd, alSym("i64-vec-from-list")) ||
		alEq(hd, alSym("i64-vec-ref")) ||
		alEq(hd, alSym("i64-vec-set")) ||
		alEq(hd, alSym("i32-vec-make")) ||
		alEq(hd, alSym("i32-vec-from-list")) ||
		alEq(hd, alSym("i32-vec-ref")) ||
		alEq(hd, alSym("i32-vec-set")) ||
		alEq(hd, alSym("i32-vec-add")) ||
		alEq(hd, alSym("i32-vec-dot")) ||
		alEq(hd, alSym("u8-vec-make")) ||
		alEq(hd, alSym("u8-vec-from-list")) ||
		alEq(hd, alSym("u8-vec-ref")) ||
		alEq(hd, alSym("u8-vec-set")) ||
		alEq(hd, alSym("u8-vec-find")) ||
		alEq(hd, alSym("f32-vec-make")) ||
		alEq(hd, alSym("f32-vec-from-list")) ||
		alEq(hd, alSym("f32-vec-ref")) ||
		alEq(hd, alSym("f32-vec-set")) ||
		alEq(hd, alSym("f32-vec-add")) ||
		alEq(hd, alSym("f32-vec-dot")) ||
		alEq(hd, alSym("f32-vec-scale")))
}

// Dispatches static trap-freedom proofs (capacity, bounds, element domain, equal length) for typed-vector ops.
func xalVecSafeP(op any, args any, vt any) any {
	alen := xalProperListLen(args)
	if (alEq(op, alSym("i64-vec-make")) && (alen == 2)) {
		return alAnd(
			xalVecLenArgSafeP(nth(0, args), xalI64vecMaxLen(), vt),
			func() any {
				return xalI64ValSafeP(nth(1, args), vt)
			},
		)
	} else if (alEq(op, alSym("i64-vec-from-list")) && (alen == 1)) {
		return xalVecFromListSafeP(alSym("i64"), nth(0, args), xalI64vecMaxLen(), vt)
	} else if (alEq(op, alSym("i64-vec-ref")) && (alen == 2)) {
		return xalVecIdxSafeP(nth(0, args), nth(1, args), vt)
	} else if (alEq(op, alSym("i64-vec-set")) && (alen == 3)) {
		return alAnd(
			xalVecIdxSafeP(nth(0, args), nth(1, args), vt),
			func() any {
				return xalI64ValSafeP(nth(2, args), vt)
			},
		)
	} else if (alEq(op, alSym("i32-vec-make")) && (alen == 2)) {
		return alAnd(
			xalVecLenArgSafeP(nth(0, args), xalI32vecMaxLen(), vt),
			func() any {
				return xalI32ValSafeP(nth(1, args), vt)
			},
		)
	} else if (alEq(op, alSym("i32-vec-from-list")) && (alen == 1)) {
		return xalVecFromListSafeP(alSym("i32"), nth(0, args), xalI32vecMaxLen(), vt)
	} else if (alEq(op, alSym("i32-vec-ref")) && (alen == 2)) {
		return xalVecIdxSafeP(nth(0, args), nth(1, args), vt)
	} else if (alEq(op, alSym("i32-vec-set")) && (alen == 3)) {
		return alAnd(
			xalVecIdxSafeP(nth(0, args), nth(1, args), vt),
			func() any {
				return xalI32ValSafeP(nth(2, args), vt)
			},
		)
	} else if ((alEq(op, alSym("i32-vec-add")) || alEq(op, alSym("i32-vec-dot"))) && (alen == 2)) {
		return xalVecSameLenP(nth(0, args), nth(1, args), vt)
	} else if (alEq(op, alSym("u8-vec-make")) && (alen == 2)) {
		return alAnd(
			xalVecLenArgSafeP(nth(0, args), xalU8vecMaxLen(), vt),
			func() any {
				return xalU8ValSafeP(nth(1, args), vt)
			},
		)
	} else if (alEq(op, alSym("u8-vec-from-list")) && (alen == 1)) {
		return xalVecFromListSafeP(alSym("u8"), nth(0, args), xalU8vecMaxLen(), vt)
	} else if (alEq(op, alSym("u8-vec-ref")) && (alen == 2)) {
		return xalVecIdxSafeP(nth(0, args), nth(1, args), vt)
	} else if (alEq(op, alSym("u8-vec-set")) && (alen == 3)) {
		return alAnd(
			xalVecIdxSafeP(nth(0, args), nth(1, args), vt),
			func() any {
				return xalU8ValSafeP(nth(2, args), vt)
			},
		)
	} else if (alEq(op, alSym("u8-vec-find")) && (alen == 3)) {
		return alAnd(
			xalU8ValSafeP(nth(1, args), vt),
			func() any {
				return xalVecStartSafeP(nth(0, args), nth(2, args), vt)
			},
		)
	} else if (alEq(op, alSym("f32-vec-make")) && (alen == 2)) {
		return alAnd(
			xalVecLenArgSafeP(nth(0, args), xalF32vecMaxLen(), vt),
			func() any {
				return xalF32ValSafeP(nth(1, args), vt)
			},
		)
	} else if (alEq(op, alSym("f32-vec-from-list")) && (alen == 1)) {
		return xalVecFromListSafeP(alSym("f32"), nth(0, args), xalF32vecMaxLen(), vt)
	} else if (alEq(op, alSym("f32-vec-ref")) && (alen == 2)) {
		return xalVecIdxSafeP(nth(0, args), nth(1, args), vt)
	} else if (alEq(op, alSym("f32-vec-set")) && (alen == 3)) {
		return alAnd(
			xalVecIdxSafeP(nth(0, args), nth(1, args), vt),
			func() any {
				return xalF32ValSafeP(nth(2, args), vt)
			},
		)
	} else if ((alEq(op, alSym("f32-vec-add")) || alEq(op, alSym("f32-vec-dot"))) && (alen == 2)) {
		return xalVecSameLenP(nth(0, args), nth(1, args), vt)
	} else if (alEq(op, alSym("f32-vec-scale")) && (alen == 2)) {
		return xalF32ValSafeP(nth(1, args), vt)
	} else {
		return nil
	}
}

// Alias delegating typed-vector safety checks to `xal-vec-safe-p`.
func xalI64vecSafeP(op any, args any, vt any) any {
	return xalVecSafeP(op, args, vt)
}

// Typed Native Emitter (<name>_typed for pure scalar, struct & ADT functions)
// Converts all declared parameter types of a function into internal kinds, failing if any parameter is untyped/opaque.
func xalTypedParamKinds(ptypes any, smap any, dmap any, acc any) any {
	if (ptypes == nil) {
		return alCons(true, reverse(acc))
	} else {
		k := xalTypeKind(alHead(ptypes), smap, dmap)
		if (k == nil) {
			return alCons(nil, nil)
		} else {
			return xalTypedParamKinds(alTail(ptypes), smap, dmap, alCons(k, acc))
		}
	}
}

// Zips generic type parameter names with instantiated kind arguments into a substitution map.
func xalMakeTpEnv(tps any, ks any, acc any) any {
	if ((tps == nil) || (ks == nil)) {
		return acc
	} else {
		return xalMakeTpEnv(alTail(tps), alTail(ks), alPut(acc, alHead(tps), alHead(ks)))
	}
}

// Resolves a list of field types under a generic type-parameter map into concrete internal kinds.
func xalFieldKindsListIn(ftypes any, tpEnv any, smap any, dmap any, acc any) any {
	if (ftypes == nil) {
		return reverse(acc)
	} else {
		return xalFieldKindsListIn(
			alTail(ftypes),
			tpEnv,
			smap,
			dmap,
			alCons(xalFieldTypeKindIn(alHead(ftypes), tpEnv, smap, dmap), acc),
		)
	}
}

// Monomorphic wrapper resolving a struct or variant's field types into internal kinds.
func xalFieldKindsList(ftypes any, smap any, dmap any, acc any) any {
	return xalFieldKindsListIn(ftypes, nil, smap, dmap, acc)
}

// Unifies parallel lists of generic field type templates and actual argument kinds to infer type parameters.
func xalUnifyTypelist(fts any, aks any, tps any, tpEnv any, smap any, dmap any) any {
	if ((fts == nil) && (aks == nil)) {
		return alCons(true, tpEnv)
	} else if ((fts == nil) || (aks == nil)) {
		return alCons(nil, nil)
	} else {
		return xalLetOk(
			(r(xalUnifyTypeTerm(alHead(fts), alHead(aks), tps, tpEnv, smap, dmap)))(),
			xalUnifyTypelist(alTail(fts), alTail(aks), tps, r, smap, dmap),
		)
	}
}

// Unifies one generic type expression against an inferred argument kind, extending or checking `tp-env`.
func xalUnifyTypeTerm(ft any, argK any, tps any, tpEnv any, smap any, dmap any) any {
	if (symbolp(ft) && (!(member(ft, tps) == nil))) {
		if alHas(tpEnv, ft) {
			if alEqual(alGet(tpEnv, ft), argK) {
				return alCons(true, tpEnv)
			} else {
				return alCons(nil, nil)
			}
		} else {
			return alCons(true, alPut(tpEnv, ft, argK))
		}
	} else if (pairp(ft) && alTruthy(xalProperListP(ft)) && symbolp(alHead(ft))) {
		hs := stringDowncase(alStr(alHead(ft)))
		fargs := alTail(ft)
		if (alEqual(hs, "list") && (xalProperListLen(fargs) == 1) && alTruthy(xalListKindP(argK))) {
			return xalUnifyTypeTerm(alHead(fargs), alHead(alTail(argK)), tps, tpEnv, smap, dmap)
		} else if (pairp(argK) &&
			(alTruthy(xalnTagP(argK, alSym("data"))) || alTruthy(xalnTagP(argK, alSym("struct")))) &&
			alTruthy(xalnTagP(ft, alHead(alTail(argK)))) &&
			(xalProperListLen(fargs) == xalProperListLen(xalKindTargs(argK)))) {
			return xalUnifyTypelist(fargs, xalKindTargs(argK), tps, tpEnv, smap, dmap)
		} else {
			return alCons(nil, nil)
		}
	} else {
		fk := xalFieldTypeKindIn(ft, nil, smap, dmap)
		if alEqual(fk, argK) {
			return alCons(true, tpEnv)
		} else {
			return alCons(nil, nil)
		}
	}
}

// Materializes the ordered list of inferred type arguments once unification has bound every type parameter.
func xalResolveTargsFromMap(tps any, tpEnv any, acc any) any {
	if (tps == nil) {
		return alCons(true, reverse(acc))
	} else if (!(alHas(tpEnv, alHead(tps)))) {
		return alCons(nil, nil)
	} else {
		return xalResolveTargsFromMap(alTail(tps), tpEnv, alCons(alGet(tpEnv, alHead(tps)), acc))
	}
}

// Type-checks constructor arguments while unifying polymorphic type parameters left-to-right for typed emission
// (an unvalidated argument unifies by its shape; generic payloads are read back as unvalidated).
func xalTypedInferCtorArgs(args any, ftypes any, tps any, tpEnv any, vt any, tsigs any, tenv any, astrs any) any {
	if ((args == nil) && (ftypes == nil)) {
		return alCons(true, alCons(tpEnv, reverse(astrs)))
	} else if ((args == nil) || (ftypes == nil)) {
		return alCons(nil, nil)
	} else {
		ft := alHead(ftypes)
		ek := func() any { if (symbolp(ft) && alTruthy(member(ft, tps)) && alHas(tpEnv, ft)) { return alGet(tpEnv, ft) }; return nil }()
		ar := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, ek)
		if (ar == nil) {
			return alCons(nil, nil)
		} else {
			return xalLetOkOr(
				xalFailCons,
				(ur(xalUnifyTypeTerm(ft, xalStripUtd(alHead(ar)), tps, tpEnv, xalTenvSmap(tenv), xalTenvDmap(tenv))))(),
				xalTypedInferCtorArgs(
					alTail(args),
					alTail(ftypes),
					tps,
					ur,
					vt,
					tsigs,
					tenv,
					alCons(alTail(ar), astrs),
				),
			)
		}
	}
}

// Type-checks constructor arguments inside contract terms while unifying generic type parameters (by shape).
func xalContractInferCtorArgs(args any, ftypes any, tps any, tpEnv any, vt any, tsigs any, tenv any, astrs any) any {
	if ((args == nil) && (ftypes == nil)) {
		return alCons(true, alCons(tpEnv, reverse(astrs)))
	} else if ((args == nil) || (ftypes == nil)) {
		return alCons(nil, nil)
	} else {
		ft := alHead(ftypes)
		ek := func() any { if (symbolp(ft) && alTruthy(member(ft, tps)) && alHas(tpEnv, ft)) { return alGet(tpEnv, ft) }; return nil }()
		ar := xalContractTerm(alHead(args), vt, tsigs, tenv, ek)
		if (ar == nil) {
			return alCons(nil, nil)
		} else {
			return xalLetOkOr(
				xalFailCons,
				(ur(xalUnifyTypeTerm(ft, xalStripUtd(alHead(ar)), tps, tpEnv, xalTenvSmap(tenv), xalTenvDmap(tenv))))(),
				xalContractInferCtorArgs(
					alTail(args),
					alTail(ftypes),
					tps,
					ur,
					vt,
					tsigs,
					tenv,
					alCons(alTail(ar), astrs),
				),
			)
		}
	}
}

// PROOF-1: the runtime never checks `bool` guards, so a bool-typed input (param, struct field,
// data payload, list element) can hold ANY value; only its truthiness is meaningful.  Such values
// get kind 'tbool (modelled as the Lean Bool "is truthy").  'tbool is accepted ONLY where a truth
// test happens (if/cond/guard tests, and/or/not operands, contract props).  Every other use
// (eq/equal, return, t/nil match patterns, stored results) fails the kind checks, i.e. fails closed.
// Taints untrusted stored/input `bool` kinds into `'tbool` because the runtime does not enforce boolean tags.
func xalTaintKind(k any) any {
	if alEq(k, alSym("bool")) {
		return alSym("tbool")
	} else {
		return k
	}
}

// True for an unvalidated (utd . K) kind.
func xalUtdP(k any) any {
	return alAnd(pairp(k), func() any { return xalnTagP(k, alSym("utd")) })
}

// Strip a top-level unvalidated wrapper.
func xalStripUtd(k any) any {
	if alTruthy(xalUtdP(k)) {
		return alTail(k)
	} else {
		return k
	}
}

// Kind of a value read from an unchecked position (`bool` keeps the truthiness-only 'tbool taint).
func xalUtdKind(k any) any {
	if (alEq(k, alSym("bool")) || alEq(k, alSym("tbool"))) {
		return alSym("tbool")
	} else if ((k == nil) || alEq(k, alSym("aval")) || alTruthy(xalUtdP(k))) {
		return k
	} else {
		return alCons(alSym("utd"), k)
	}
}

// True for an unvalidated int.
func xalUtdIntP(k any) any {
	return alAnd(xalUtdP(k), func() any { return alEq(alTail(k), alSym("int")) })
}

// May a value of kind `actual` flow where `expected` is required at a re-validating boundary? Exact kinds, an
// unvalidated value of the expected (non-bool) kind, or a truthiness-only bool where the receiver re-taints it.
func xalKindBoundaryOkP(actual any, expected any, allowTbool any) any {
	return alOr(
		alEqual(actual, expected),
		func() any {
			return alOr(
				alAnd(
					xalUtdP(actual),
					func() any {
						return (alEqual(alTail(actual), expected) && (!(alEq(expected, alSym("bool")))))
					},
				),
				func() any {
					return alAnd(
						allowTbool,
						func() any {
							return (alEq(actual, alSym("tbool")) && alEq(expected, alSym("bool")))
						},
					)
				},
			)
		},
	)
}

// Join of two branch kinds at a control-flow merge: equal kinds, or K with (utd . K) -> (utd . K); nil otherwise.
func xalKindJoin(a any, b any) any {
	if alEqual(a, b) {
		return a
	} else if (alTruthy(xalUtdP(a)) && alEqual(alTail(a), b)) {
		return a
	} else if (alTruthy(xalUtdP(b)) && alEqual(alTail(b), a)) {
		return b
	} else {
		return nil
	}
}

// Are two operand kinds admissible for an int arithmetic op or comparison? Both validated ints, or exactly one
// unvalidated (non-fx only): the runtime raises "Expected integer" on a mixed int/float or non-number operand.
func xalIntOperandPairOkP(ka any, kb any, isFx any) any {
	return alOr(
		(alEq(ka, alSym("int")) && alEq(kb, alSym("int"))),
		func() any {
			return alAnd(
				(!alTruthy(isFx)),
				func() any {
					return alOr(
						alAnd(alEq(ka, alSym("int")), func() any { return xalUtdIntP(kb) }),
						func() any {
							return alAnd(xalUtdIntP(ka), func() any { return alEq(kb, alSym("int")) })
						},
					)
				},
			)
		},
	)
}

// Result kind of a non-fx int arithmetic op over operand kinds: a validated int when any operand is validated
// (mixed int/float operands trap), else an unvalidated int (float + float does not trap).
func xalIntArithKind(ks any) any {
	if (member(alSym("int"), ks) == nil) {
		return alCons(alSym("utd"), alSym("int"))
	} else {
		return alSym("int")
	}
}

// Left fold of the opaque aUtdInt over translated operands (runtime evaluation order).
func xalUtdArithFold(aop any, items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		return xalUtdArithFold(
			aop,
			alTail(items),
			alCat("(aUtdInt ", xalLeanStr(aop), " ", acc, " ", alHead(items), ")"),
		)
	}
}

// Lean term of an int arithmetic op over translated operands `rs` of kinds `ks`: exact Int arithmetic when any
// operand is a validated int (a non-int operand traps there), else (F1) the opaque aUtdInt fold, since float op float
// does not trap and an exact identity such as v - v = 0 would let a literal pattern or a proof see a wrong value.
func xalIntArithTerm(aop any, ks any, rs any) any {
	if alTruthy(xalUtdP(xalIntArithKind(ks))) {
		return xalUtdArithFold(aop, alTail(rs), alHead(rs))
	} else if (alEqual(aop, "Int.fdiv") || alEqual(aop, "Int.fmod")) {
		return alCat("(", aop, " ", nth(0, rs), " ", nth(1, rs), ")")
	} else {
		return xalFoldInfix(aop, alTail(rs), alHead(rs))
	}
}

// Check that every operand kind is 'int or an unvalidated int.
func xalIntKindsLoop(ks any) any {
	if (ks == nil) {
		return true
	} else if (alEq(alHead(ks), alSym("int")) || alTruthy(xalUtdIntP(alHead(ks)))) {
		return xalIntKindsLoop(alTail(ks))
	} else {
		return nil
	}
}

// Checks whether a typed expression result carries either a trusted `'bool` or truthiness-only `'tbool` kind.
func xalBoolishP(r any) any {
	return alAnd(
		(!(r == nil)),
		func() any {
			return alOr(xalnTagP(r, alSym("bool")), func() any { return xalnTagP(r, alSym("tbool")) })
		},
	)
}

// Lists operators and typed user functions guaranteed to return canonical runtime booleans (`t`/`nil`).
func xalRealBoolHeadP(hd any, tsigs any) any {
	return (((!(tsigs == nil)) && alHas(tsigs, hd)) ||
		(!(member(
			hd,
			[]any{
				alSym("eq"),
				alSym("equal"),
				alSym("not"),
				alSym("null"),
				alSym("pairp"),
				alSym("and"),
				alSym("or"),
				alSym("if"),
				alSym("cond"),
				alSym("case"),
				alSym("match"),
				alSym("progn"),
				alSym("with-arena"),
				alSym("let"),
				alSym("par-let"),
				alSym("let*"),
				alSym("->>"),
				alSym("<"),
				alSym("<="),
				alSym(">"),
				alSym(">="),
				alSym("="),
				alSym("fx<"),
				alSym("fx<="),
				alSym("fx>"),
				alSym("fx>="),
				alSym("fx="),
			},
		) == nil)))
}

// A bool-kind result of a call is only trusted (t/nil) for comparison/predicate/control forms and
// calls to typed user functions; any other producer (accessor, list/vec getter, ...) is arbitrary.
func xalTaintResult(expr any, tsigs any, r any) any {
	if ((!(r == nil)) &&
		alEq(alHead(r), alSym("bool")) &&
		pairp(expr) &&
		symbolp(alHead(expr)) &&
		(!(alTruthy(xalRealBoolHeadP(alHead(expr), tsigs))))) {
		return alCons(alSym("tbool"), alTail(r))
	} else {
		return r
	}
}

// Tests whether every operand kind in a list is a trusted canonical `'bool` rather than `'tbool`.
func xalKindsAllRealP(ks any) any {
	if (ks == nil) {
		return true
	} else if alEq(alHead(ks), alSym("bool")) {
		return xalKindsAllRealP(alTail(ks))
	} else {
		return nil
	}
}

// Returns the last element of a non-empty list of operand kinds (used for `and` result typing).
func xalLastKind(ks any) any {
	if (alTail(ks) == nil) {
		return alHead(ks)
	} else {
		return xalLastKind(alTail(ks))
	}
}

// and/or VALUE kind: (and ..) yields nil or its LAST operand; (or ..) yields its first truthy operand.
func xalAndorKind(hd any, ks any) any {
	if (ks == nil) {
		return alSym("bool")
	} else if alEq(hd, alSym("and")) {
		return xalLastKind(ks)
	} else if alTruthy(xalKindsAllRealP(ks)) {
		return alSym("bool")
	} else {
		return alSym("tbool")
	}
}

// Translates operands of `and`/`or` in typed mode, requiring every operand to be `'bool` or `'tbool`.
func xalTypedBoolOperands(args any, vt any, tsigs any, tenv any, ks any, ss any) any {
	if (args == nil) {
		return alCons(true, []any{reverse(ks), reverse(ss)})
	} else {
		r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("bool"))
		if alTruthy(xalBoolishP(r)) {
			return xalTypedBoolOperands(
				alTail(args),
				vt,
				tsigs,
				tenv,
				alCons(alHead(r), ks),
				alCons(alTail(r), ss),
			)
		} else {
			return alCons(nil, nil)
		}
	}
}

// Validates that every operand of a contract-level `and`/`or` is `'bool` or `'tbool`.
func xalContractBoolOperands(args any, vt any, tsigs any, tenv any, ks any) any {
	if (args == nil) {
		return alCons(true, reverse(ks))
	} else {
		r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("bool"))
		if alTruthy(xalBoolishP(r)) {
			return xalContractBoolOperands(alTail(args), vt, tsigs, tenv, alCons(alHead(r), ks))
		} else {
			return alCons(nil, nil)
		}
	}
}

// Populates the initial `vt` map with parameter kinds (tainting `bool` -> `tbool` and marking `int` params fix61).
func xalTypedBindVars(params any, kinds any, vt any, allowBig any) any {
	if ((params == nil) || (kinds == nil)) {
		return vt
	} else {
		p := alHead(params)
		k := xalTaintKind(alHead(kinds))
		vt1 := alPut(vt, p, k)
		vt2 := func() any { if (alEq(k, alSym("int")) && (allowBig == nil)) { return xalVtMarkFix(vt1, p) }; return vt1 }()
		return xalTypedBindVars(alTail(params), alTail(kinds), vt2, allowBig)
	}
}

// Formats typed companion parameters as Lean `(__xal_var_x : LeanType)` binders.
func xalFmtTypedParamsLoop(params any, kinds any, acc any) any {
	if (params == nil) {
		return xalJoin(reverse(acc), " ")
	} else {
		tstr := xalKindLeanType(alHead(kinds))
		return xalFmtTypedParamsLoop(
			alTail(params),
			alTail(kinds),
			alCons(alCat("(", xalLeanVar(alHead(params)), " : ", tstr, ")"), acc),
		)
	}
}

// Maps integer arithmetic operators to Lean infix symbols or `Int.fdiv`/`Int.fmod` helpers.
func xalTypedArithOp(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("+"):
		return "+"
	case alSym("-"):
		return "-"
	case alSym("*"):
		return "*"
	case alSym("/"):
		return "Int.fdiv"
	case alSym("mod"):
		return "Int.fmod"
	default:
		return nil
	}
}

// Maps numeric and fixnum comparison operators to Lean comparison operators.
func xalTypedCmpOp(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("<"):
		return "<"
	case alSym("fx<"):
		return "<"
	case alSym("<="):
		return "<="
	case alSym("fx<="):
		return "<="
	case alSym(">"):
		return ">"
	case alSym("fx>"):
		return ">"
	case alSym(">="):
		return ">="
	case alSym("fx>="):
		return ">="
	case alSym("="):
		return "="
	case alSym("fx="):
		return "="
	default:
		return nil
	}
}

// Translates a list of expressions in typed mode, optionally enforcing a uniform expected kind.
func xalTypedExprList(args any, vt any, tsigs any, tenv any, expectedK any, acc any) any {
	if (args == nil) {
		return alCons(true, reverse(acc))
	} else {
		r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, expectedK)
		if ((r == nil) || ((!(expectedK == nil)) && (!(alEqual(alHead(r), expectedK))))) {
			return alCons(nil, nil)
		} else {
			return xalTypedExprList(alTail(args), vt, tsigs, tenv, expectedK, alCons(alTail(r), acc))
		}
	}
}

// Translates int-operator operands in typed mode: each must be an int or an unvalidated int (the result kind is
// xal-int-arith-kind of the returned kinds) -> (cons t (cons kinds lean-strs)) | (cons nil nil).
func xalIntArgsTyped(args any, vt any, tsigs any, tenv any, ks any, ss any) any {
	if (args == nil) {
		return alCons(true, alCons(reverse(ks), reverse(ss)))
	} else {
		r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("int"))
		if ((r == nil) || (!(alEq(alHead(r), alSym("int")) || alTruthy(xalUtdIntP(alHead(r)))))) {
			return alCons(nil, nil)
		} else {
			return xalIntArgsTyped(alTail(args), vt, tsigs, tenv, alCons(alHead(r), ks), alCons(alTail(r), ss))
		}
	}
}

// Translates call arguments against a typed callee's parameter kinds: exact kinds, or an unvalidated value the
// callee's entry guard (or a constructor's field check) re-validates (xal-kind-boundary-ok-p).
func xalTypedCallArgs(args any, paramKinds any, vt any, tsigs any, tenv any, acc any) any {
	if ((args == nil) && (paramKinds == nil)) {
		return alCons(true, reverse(acc))
	} else if ((args == nil) || (paramKinds == nil)) {
		return alCons(nil, nil)
	} else {
		r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alHead(paramKinds))
		if ((r == nil) || (!(alTruthy(xalKindBoundaryOkP(alHead(r), alHead(paramKinds), true))))) {
			return alCons(nil, nil)
		} else {
			return xalTypedCallArgs(alTail(args), alTail(paramKinds), vt, tsigs, tenv, alCons(alTail(r), acc))
		}
	}
}

// Collects the set of symbols bound by a parallel `let` header so aliases do not capture shadowed names.
func xalCollectLetBoundSet(binds any, acc any) any {
	if (binds == nil) {
		return acc
	} else {
		b := alHead(binds)
		if (pairp(b) && (xalProperListLen(b) == 2)) {
			vs := func() any {
				if symbolp(alHead(b)) {
					return alHead(b)
				} else if (pairp(alHead(b)) && symbolp(alHead(alHead(b)))) {
					return alHead(alHead(b))
				} else {
					return nil
				}
			}()
			return xalCollectLetBoundSet(
				alTail(binds),
				func() any { if (vs == nil) { return acc }; return alPut(acc, vs, true) }(),
			)
		} else {
			return xalCollectLetBoundSet(alTail(binds), acc)
		}
	}
}

// Type-checks and translates `let`/`let*` bindings while propagating fix61, vector-length, and interval facts.
func xalTypedLetBindsIn(binds any, vt any, tsigs any, tenv any, seqP any, boundSet any, pnames any, vstrs any, vtCur any) any {
	if (binds == nil) {
		return alCons(true, []any{reverse(pnames), reverse(vstrs), vtCur})
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xalProperListLen(b) == 2)) { return xalLetLhsParts(alHead(b)) }; return nil }()
		if (!(lp == nil)) {
			vsym := alAt(lp, 0)
			hasTy := alAt(lp, 1)
			vty := alAt(lp, 2)
			ek := func() any { if (hasTy == nil) { return nil }; return xalTypeKind(vty, xalTenvSmap(tenv), xalTenvDmap(tenv)) }()
			if (alTruthy(hasTy) && (ek == nil)) {
				return alCons(nil, nil)
			} else {
				evVt := func() any { if alTruthy(seqP) { return vtCur }; return vt }()
				r := xalTypedExpr(alHead(alTail(b)), evVt, tsigs, tenv, nil, ek)
				if ((r == nil) || ((!(ek == nil)) && (!(alEqual(alHead(r), ek))))) {
					return alCons(nil, nil)
				} else {
					vt1 := xalVtPutVar(vtCur, vsym, alHead(r))
					vt2a := func() any { if (alTruthy(xalnTagP(r, alSym("int"))) && alTruthy(xalFix61ExprP(alHead(alTail(b)), evVt))) { return xalVtMarkFix(vt1, vsym) }; return vt1 }()
					vt2 := xalVtBindI64vecInfoIn(vt2a, vsym, alHead(alTail(b)), evVt, boundSet)
					return xalTypedLetBindsIn(
						alTail(binds),
						vt,
						tsigs,
						tenv,
						seqP,
						boundSet,
						alCons(xalLeanVar(vsym), pnames),
						alCons(alTail(r), vstrs),
						vt2,
					)
				}
			}
		} else {
			return alCons(nil, nil)
		}
	}
}

// Wrapper around `xal-typed-let-binds-in` computing the parallel bound-name set when not sequential.
func xalTypedLetBinds(binds any, vt any, tsigs any, tenv any, seqP any, pnames any, vstrs any, vtCur any) any {
	boundSet := func() any { if alTruthy(seqP) { return nil }; return xalCollectLetBoundSet(binds, map[any]any{}) }()
	return xalTypedLetBindsIn(binds, vt, tsigs, tenv, seqP, boundSet, pnames, vstrs, vtCur)
}

// Emits sequential typed `let*` bindings as nested Lean `let` expressions.
func xalTypedLetStarEmit(pnames any, vstrs any, bstr any) any {
	if (pnames == nil) {
		return bstr
	} else {
		return alCat("(let ", alHead(pnames), " := ", alHead(vstrs), "; ", xalTypedLetStarEmit(alTail(pnames), alTail(vstrs), bstr), ")")
	}
}

// Emits sequential typed `progn` expressions, discarding intermediate values with `let _ := ...;`.
func xalTypedProgn(exprs any, vt any, tsigs any, tenv any, expectedK any) any {
	if (exprs == nil) {
		return nil
	} else if (alTail(exprs) == nil) {
		return xalTypedExpr(alHead(exprs), vt, tsigs, tenv, nil, expectedK)
	} else {
		r1 := xalTypedExpr(alHead(exprs), vt, tsigs, tenv, nil, nil)
		r2 := xalTypedProgn(alTail(exprs), vt, tsigs, tenv, expectedK)
		if ((r1 == nil) || (r2 == nil)) {
			return nil
		} else {
			return alCons(alHead(r2), alCat("(let _ := ", alTail(r1), "; ", alTail(r2), ")"))
		}
	}
}

// Recognizes an unshadowed `t` branch in typed `cond` as the unconditional fallback.
func xalTypedCondDefaultP(test any, vt any, tenv any) any {
	return (alEq(test, true) && (!(alHas(vt, test))))
}

// Translates typed `cond` into Lean dependent `if _h : ...` chains while propagating branch refinements.
func xalTypedCond(clauses any, vt any, tsigs any, tenv any, expectedK any) any {
	if (clauses == nil) {
		if ((!(expectedK == nil)) && alTruthy(xalListKindP(expectedK))) {
			return alCons(expectedK, alCat("([] : ", xalKindLeanType(expectedK), ")"))
		} else if alEq(expectedK, alSym("bool")) {
			return alCons(alSym("bool"), "false")
		} else {
			return nil
		}
	} else {
		cl := alHead(clauses)
		if (!(pairp(cl) && alTruthy(xalProperListP(cl)))) {
			return nil
		} else {
			test := alHead(cl)
			body := alTail(cl)
			isDefault := xalTypedCondDefaultP(test, vt, tenv)
			vtThen := func() any { if alTruthy(isDefault) { return vt }; return xalVtAddNzFromPred(test, vt) }()
			rb0 := func() any {
				if ((body == nil) && alTruthy(isDefault)) {
					if ((expectedK == nil) || alEq(expectedK, alSym("bool"))) {
						return alCons(alSym("bool"), "true")
					} else {
						return nil
					}
				} else if (body == nil) {
					return xalTypedExpr(test, vt, tsigs, tenv, nil, expectedK)
				} else {
					return xalTypedProgn(body, vtThen, tsigs, tenv, expectedK)
				}
			}()
			if alTruthy(isDefault) {
				return rb0
			} else {
				rc := xalTypedExpr(test, vt, tsigs, tenv, true, alSym("bool"))
				vtElse := xalVtAddNzFromPred([]any{alSym("not"), test}, vt)
				expRest := func() any {
					if (!(expectedK == nil)) {
						return expectedK
					} else if (rb0 == nil) {
						return nil
					} else {
						return alHead(rb0)
					}
				}()
				rr := xalTypedCond(alTail(clauses), vtElse, tsigs, tenv, expRest)
				rb := func() any { if ((rb0 == nil) && (!(rr == nil)) && (expectedK == nil)) { return func() any { if (body == nil) { return xalTypedExpr(test, vt, tsigs, tenv, nil, alHead(rr)) }; return xalTypedProgn(body, vtThen, tsigs, tenv, alHead(rr)) }() }; return rb0 }()
				if ((!(rc == nil)) &&
					alTruthy(xalBoolishP(rc)) &&
					(!(rb == nil)) &&
					(!(rr == nil)) &&
					(!(xalKindJoin(alHead(rb), alHead(rr)) == nil))) {
					return alCons(xalKindJoin(alHead(rb), alHead(rr)), alCat("(if _h : ", alTail(rc), " then ", alTail(rb), " else ", alTail(rr), ")"))
				} else {
					return nil
				}
			}
		}
	}
}

// Translates one typed `case` datum literal against validated scalar scrutinee kind `sk` (`'int`, `'str`, or `'bool`).
func xalTypedCaseOneKey(k any, svar any, sk any) any {
	if (alEq(sk, alSym("int")) && numberp(k) && alTruthy(xalSafeConstForCmp(k, nil))) {
		return alCat("(", svar, " = ", func() any { if (k < 0) { return alCat("(", alStr(k), " : Int)") }; return alCat("(", alStr(k), " : Int)") }(), ")")
	} else if (alEq(sk, alSym("str")) && stringp(k)) {
		return alCat("(", svar, " = ", xalLeanStr(k), ")")
	} else if (alEq(sk, alSym("bool")) && ((k == nil) || alEq(k, true))) {
		return alCat("(", svar, " = ", func() any { if (k == nil) { return "false" }; return "true" }(), ")")
	} else {
		return nil
	}
}

// Builds a Lean `∨`-disjunction matching `svar` against every datum in `ks` (or nil on type mismatch).
func xalTypedCaseKeysCond(ks any, svar any, sk any, acc any) any {
	if (ks == nil) {
		xs := reverse(acc)
		if (xs == nil) {
			return nil
		} else {
			return xalFoldInfix("∨", alTail(xs), alHead(xs))
		}
	} else {
		c := xalTypedCaseOneKey(alHead(ks), svar, sk)
		if (c == nil) {
			return nil
		} else {
			return xalTypedCaseKeysCond(alTail(ks), svar, sk, alCons(c, acc))
		}
	}
}

// Translates typed `case` clauses sequentially into Lean dependent `if _h : ...` chains with int refinements.
func xalTypedCaseClauses(clauses any, svar any, sref any, sk any, vt any, tsigs any, tenv any, expectedK any) any {
	if (clauses == nil) {
		if ((!(expectedK == nil)) && alTruthy(xalListKindP(expectedK))) {
			return alCons(expectedK, alCat("([] : ", xalKindLeanType(expectedK), ")"))
		} else if alEq(expectedK, alSym("bool")) {
			return alCons(alSym("bool"), "false")
		} else {
			return nil
		}
	} else {
		cl := alHead(clauses)
		keys := alHead(cl)
		body := alTail(cl)
		if (alEq(keys, alSym("else")) || alEq(keys, true)) {
			return xalTypedProgn(body, vt, tsigs, tenv, expectedK)
		} else if (keys == nil) {
			return xalTypedCaseClauses(alTail(clauses), svar, sref, sk, vt, tsigs, tenv, expectedK)
		} else {
			klist := func() any { if (pairp(keys) && alTruthy(xalProperListP(keys))) { return keys }; return []any{keys} }()
			cstr := xalTypedCaseKeysCond(klist, svar, sk, nil)
			if (cstr == nil) {
				return nil
			} else {
				singleInt := (alEq(sk, alSym("int")) && symbolp(sref) && (alTail(klist) == nil) && numberp(alHead(klist)))
				vtThen := func() any { if alTruthy(singleInt) { return xalVtAddNzFromPred([]any{alSym("="), sref, alHead(klist)}, vt) }; return vt }()
				vtElse := func() any { if alTruthy(singleInt) { return xalVtAddNzFromPred([]any{alSym("not"), []any{alSym("="), sref, alHead(klist)}}, vt) }; return vt }()
				rb0 := xalTypedProgn(body, vtThen, tsigs, tenv, expectedK)
				expRest := func() any {
					if (!(expectedK == nil)) {
						return expectedK
					} else if (rb0 == nil) {
						return nil
					} else {
						return alHead(rb0)
					}
				}()
				rr := xalTypedCaseClauses(alTail(clauses), svar, sref, sk, vtElse, tsigs, tenv, expRest)
				rb := func() any { if ((rb0 == nil) && (!(rr == nil)) && (expectedK == nil)) { return xalTypedProgn(body, vtThen, tsigs, tenv, alHead(rr)) }; return rb0 }()
				if ((!(rb == nil)) && (!(rr == nil)) && (!(xalKindJoin(alHead(rb), alHead(rr)) == nil))) {
					return alCons(xalKindJoin(alHead(rb), alHead(rr)), alCat("(if _h : ", cstr, " then ", alTail(rb), " else ", alTail(rr), ")"))
				} else {
					return nil
				}
			}
		}
	}
}

// Translates a typed `case` expression over a validated scalar scrutinee (`int`, `str`, or `bool`) into Lean.
func xalTypedCase(scrut any, clauses any, vt any, tsigs any, tenv any, expectedK any) any {
	if ((clauses == nil) || (!(alTruthy(xalValidCaseClausesP(clauses, nil))))) {
		return nil
	} else {
		rs := xalTypedExpr(scrut, vt, tsigs, tenv, nil, nil)
		if (rs == nil) {
			return nil
		} else {
			sk := alHead(rs)
			if (!(alEq(sk, alSym("int")) || alEq(sk, alSym("str")) || alEq(sk, alSym("bool")))) {
				return nil
			} else {
				useLet := (!(symbolp(scrut) && alHas(vt, scrut)))
				svar := func() any { if alTruthy(useLet) { return "__xal_tc" }; return alTail(rs) }()
				sref := func() any { if alTruthy(useLet) { return nil }; return scrut }()
				res := xalTypedCaseClauses(clauses, svar, sref, sk, vt, tsigs, tenv, expectedK)
				if (res == nil) {
					return nil
				} else if alTruthy(useLet) {
					return alCons(alHead(res), alCat("(let __xal_tc := ", alTail(rs), "; ", alTail(res), ")"))
				} else {
					return res
				}
			}
		}
	}
}

// Checks whether every sub-pattern in a struct/constructor argument list is irrefutable.
func xalPatListIrrefutableP(pats any, tenv any) any {
	if (pats == nil) {
		return true
	} else if alTruthy(xalPatIrrefutableP(alHead(pats), tenv)) {
		return xalPatListIrrefutableP(alTail(pats), tenv)
	} else {
		return nil
	}
}

// Is a top-level match pattern a catch-all (`_`, `else`, `t`, or a variable binder rather than a nullary
// constructor)? Used to fail closed on unvalidated ADT/struct scrutinees.
func xalPatCatchAllLikeP(pat any, tenv any) any {
	if (alEq(pat, alSym("_")) || alEq(pat, alSym("else")) || alEq(pat, true)) {
		return true
	} else if (symbolp(pat) && (!(pat == nil))) {
		vmap := xalTenvVmap(tenv)
		return (!((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)))
	} else {
		return nil
	}
}

// Determines whether a pattern always matches (wildcard, variable binder, or irrefutable single-ctor struct).
func xalPatIrrefutableP(pat any, tenv any) any {
	if ((pat == nil) || alEq(pat, true)) {
		return nil
	} else if alEq(pat, alSym("_")) {
		return true
	} else if symbolp(pat) {
		vmap := xalTenvVmap(tenv)
		if ((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
			return nil
		} else {
			return true
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		smap := xalTenvSmap(tenv)
		if ((!(smap == nil)) && alHas(smap, alHead(pat)) && alTruthy(alAt(alGet(smap, alHead(pat)), 3))) {
			return xalPatListIrrefutableP(alTail(pat), tenv)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Returns the ADT variant name exhaustively covered by a pattern whose sub-patterns are all irrefutable.
func xalPatTopCtorCovered(pat any, tenv any) any {
	vmap := xalTenvVmap(tenv)
	if (symbolp(pat) && (!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
		return alAt(alGet(vmap, pat), 1)
	} else if (pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		(!(vmap == nil)) &&
		alHas(vmap, alHead(pat)) &&
		alTruthy(xalPatListIrrefutableP(alTail(pat), tenv))) {
		return alAt(alGet(vmap, alHead(pat)), 1)
	} else {
		return nil
	}
}

// Checks whether a set of covered variant names includes every constructor of an ADT.
func xalAllVariantsCoveredP(vs any, seenCtors any) any {
	if (vs == nil) {
		return true
	} else if alHas(seenCtors, alAt(alHead(vs), 0)) {
		return xalAllVariantsCoveredP(alTail(vs), seenCtors)
	} else {
		return nil
	}
}

// Tests whether remaining match clauses contain an unguarded catch-all arm for exhaustiveness checking.
func xalClausesHaveFallbackP(clauses any, tenv any) any {
	if (clauses == nil) {
		return nil
	} else {
		item := alHead(clauses)
		cl := func() any { if vecp(item) { return alAt(item, 0) }; return item }()
		fromOr := func() any { if vecp(item) { return alAt(item, 1) }; return nil }()
		sr := xalSplitMatchClause(cl)
		if ((!(alAt(sr, 0) == nil)) && (alAt(sr, 2) == nil)) {
			p := alAt(sr, 1)
			if ((!(alTruthy(fromOr) && alTruthy(xalPatOrLitTP(p)))) &&
				(alTruthy(xalPatIrrefutableP(p, tenv)) || (alEq(p, true) && pairp(clauses)))) {
				return true
			} else {
				return xalClausesHaveFallbackP(alTail(clauses), tenv)
			}
		} else {
			return xalClausesHaveFallbackP(alTail(clauses), tenv)
		}
	}
}

// Collects all ADT constructor names exhaustively matched by unguarded arms in a clause list.
func xalClausesCollectTopCtors(clauses any, tenv any, m any) any {
	if (clauses == nil) {
		return m
	} else {
		item := alHead(clauses)
		cl := func() any { if vecp(item) { return alAt(item, 0) }; return item }()
		sr := xalSplitMatchClause(cl)
		if ((!(alAt(sr, 0) == nil)) && (alAt(sr, 2) == nil)) {
			vn := xalPatTopCtorCovered(alAt(sr, 1), tenv)
			return xalClausesCollectTopCtors(
				alTail(clauses),
				tenv,
				func() any { if (vn == nil) { return m }; return alPut(m, vn, true) }(),
			)
		} else {
			return xalClausesCollectTopCtors(alTail(clauses), tenv, m)
		}
	}
}

// Filters previously seen guarded-arm constructors to those not covered by any later unguarded arm.
func xalFilterMissingUnguarded(seen any, remCtors any, acc any) any {
	if (seen == nil) {
		return reverse(acc)
	} else {
		item := alHead(seen)
		vn := alHead(item)
		cl := alTail(item)
		return xalFilterMissingUnguarded(
			alTail(seen),
			remCtors,
			func() any { if alHas(remCtors, vn) { return acc }; return alCons(cl, acc) }(),
		)
	}
}

// Translates constructor/struct pattern arguments into Lean patterns, parenthesizing nested applications. Field
// binders are unvalidated (utd): `match` never checks payload or struct-pattern field types.
func xalTypedMatchSubpats(pats any, ftypes any, tpEnv any, vt any, tenv any, acc any) any {
	if ((pats == nil) && (ftypes == nil)) {
		return alCons(true, []any{reverse(acc), vt})
	} else if ((pats == nil) || (ftypes == nil)) {
		return alCons(nil, nil)
	} else {
		smap := xalTenvSmap(tenv)
		dmap := xalTenvDmap(tenv)
		fk := xalUtdKind(xalFieldTypeKindIn(alHead(ftypes), tpEnv, smap, dmap))
		return xalLetOkOr(
			xalFailCons,
			(pinfo(xalTypedMatchPat(alHead(pats), fk, vt, tenv, nil, nil)))(),
			func() any {
				pstr := alAt(pinfo, 0)
				vt1 := alAt(pinfo, 1)
				seg := func() any { if alTruthy(xalStrContainsP(pstr, " ")) { return alCat("(", pstr, ")") }; return pstr }()
				return xalTypedMatchSubpats(alTail(pats), alTail(ftypes), tpEnv, vt1, tenv, alCons(seg, acc))
			}(),
		)
	}
}

// Compiles a typed Alien `match` pattern into native Lean pattern syntax and extends `vt` with bound vars. An
// unvalidated (utd) scrutinee is matched on its stripped kind while variable binders keep the utd kind.
func xalTypedMatchPat(pat any, expectedK any, vt any, tenv any, topP any, isLast any) any {
	return xalTypedMatchPatCore(pat, xalStripUtd(expectedK), expectedK, vt, tenv, topP, isLast)
}

// Is `pat` a literal match pattern (number, string, t/nil or a quoted datum)?
func xalLiteralPatP(pat any) any {
	return alOr(
		(pat == nil),
		func() any {
			return alOr(
				alEq(pat, true),
				func() any {
					return alOr(
						numberp(pat),
						func() any {
							return alOr(
								stringp(pat),
								func() any {
									return alAnd(pairp(pat), func() any { return xalnTagP(pat, alSym("quote")) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Pattern compiler behind xal-typed-match-pat: `expected-k` drives the structural checks, `bind-k` is the kind a
// variable pattern binds (the possibly-unvalidated scrutinee kind).
func xalTypedMatchPatCore(pat any, expectedK any, bindK any, vt any, tenv any, topP any, isLast any) any {
	if (alTruthy(topP) &&
		(alEq(pat, alSym("_")) ||
			(alEq(pat, true) && pairp(expectedK) && alTruthy(xalnTagP(expectedK, alSym("data")))))) {
		return alCons(true, []any{"_", vt})
	} else if (alTruthy(xalUtdP(bindK)) && alTruthy(xalLiteralPatP(pat))) {
		return alCons(nil, nil)
	} else if (pat == nil) {
		if alEqual(expectedK, alSym("bool")) {
			return alCons(true, []any{"false", vt})
		} else {
			return alCons(nil, nil)
		}
	} else if alEq(pat, true) {
		if alEqual(expectedK, alSym("bool")) {
			return alCons(true, []any{"true", vt})
		} else {
			return alCons(nil, nil)
		}
	} else if numberp(pat) {
		if alEqual(expectedK, alSym("int")) {
			return alCons(true, []any{xalLeanInt(pat), vt})
		} else {
			return alCons(nil, nil)
		}
	} else if stringp(pat) {
		if alEqual(expectedK, alSym("str")) {
			return alCons(true, []any{xalLeanStr(pat), vt})
		} else {
			return alCons(nil, nil)
		}
	} else if symbolp(pat) {
		vmap := xalTenvVmap(tenv)
		if alEq(pat, alSym("_")) {
			return alCons(true, []any{"_", vt})
		} else if ((!(vmap == nil)) &&
			alHas(vmap, pat) &&
			(alAt(alGet(vmap, pat), 2) == nil) &&
			pairp(expectedK) &&
			alTruthy(xalnTagP(expectedK, alSym("data"))) &&
			alEq(alHead(alTail(expectedK)), alAt(alGet(vmap, pat), 0))) {
			vi := alGet(vmap, pat)
			return alCons(true, []any{alCat(".", xalLeanVariantIdent(alAt(vi, 1))), vt})
		} else {
			return alCons(true, []any{xalLeanVar(pat), xalVtPutVar(vt, pat, bindK)})
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		hd := alHead(pat)
		args := alTail(pat)
		vmap := xalTenvVmap(tenv)
		smap := xalTenvSmap(tenv)
		if (alEq(hd, alSym("quote")) && (xalProperListLen(args) == 1)) {
			q := alHead(args)
			if ((q == nil) && alEqual(expectedK, alSym("bool"))) {
				return alCons(true, []any{"false", vt})
			} else if (alEq(q, true) && alEqual(expectedK, alSym("bool"))) {
				return alCons(true, []any{"true", vt})
			} else if (numberp(q) && alEqual(expectedK, alSym("int"))) {
				return alCons(true, []any{xalLeanInt(q), vt})
			} else if (stringp(q) && alEqual(expectedK, alSym("str"))) {
				return alCons(true, []any{xalLeanStr(q), vt})
			} else {
				return alCons(nil, nil)
			}
		} else if ((!(vmap == nil)) && alHas(vmap, hd)) {
			vi := alGet(vmap, hd)
			tname := alAt(vi, 0)
			vname := alAt(vi, 1)
			fields := alAt(vi, 2)
			ftypes := alAt(vi, 3)
			tps := alAt(vi, 4)
			if (!(pairp(expectedK) &&
				alTruthy(xalnTagP(expectedK, alSym("data"))) &&
				alEq(alHead(alTail(expectedK)), tname) &&
				(xalProperListLen(args) == xalProperListLen(fields)))) {
				return alCons(nil, nil)
			} else {
				tpEnv := xalMakeTpEnv(tps, xalKindTargs(expectedK), map[any]any{})
				return xalLetOkOr(
					xalFailCons,
					(sinfo(xalTypedMatchSubpats(args, ftypes, tpEnv, vt, tenv, nil)))(),
					func() any {
						pstrs := alAt(sinfo, 0)
						vt1 := alAt(sinfo, 1)
						vn := xalLeanVariantIdent(vname)
						pstr := func() any { if (pstrs == nil) { return alCat(".", vn) }; return alCat(".", vn, " ", xalJoin(pstrs, " ")) }()
						return alCons(true, []any{pstr, vt1})
					}(),
				)
			}
		} else if (alTruthy(xalUtdP(bindK)) && (!(smap == nil)) && alHas(smap, hd)) {
			return alCons(nil, nil)
		} else if ((!(smap == nil)) && alHas(smap, hd) && alTruthy(alAt(alGet(smap, hd), 3))) {
			srec := alGet(smap, hd)
			fields := alAt(srec, 1)
			ftypes := alAt(srec, 2)
			tps := alAt(srec, 4)
			if (!(pairp(expectedK) &&
				alTruthy(xalnTagP(expectedK, alSym("struct"))) &&
				alEq(alHead(alTail(expectedK)), hd) &&
				(xalProperListLen(args) == xalProperListLen(fields)))) {
				return alCons(nil, nil)
			} else {
				tpEnv := xalMakeTpEnv(tps, xalKindTargs(expectedK), map[any]any{})
				return xalLetOkOr(
					xalFailCons,
					(sinfo(xalTypedMatchSubpats(args, ftypes, tpEnv, vt, tenv, nil)))(),
					func() any {
						pstrs := alAt(sinfo, 0)
						vt1 := alAt(sinfo, 1)
						return alCons(true, []any{alCat("⟨", xalJoin(pstrs, ", "), "⟩"), vt1})
					}(),
				)
			}
		} else {
			return alCons(nil, nil)
		}
	} else {
		return alCons(nil, nil)
	}
}

// Classifies a literal boolean pattern (`t`, `nil`, `'t`, `'nil`) for match exhaustiveness tracking.
func xalPatBoolLit(pat any) any {
	if (pat == nil) {
		return alSym("bool_false")
	} else if alEq(pat, true) {
		return alSym("bool_true")
	} else if (pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		alTruthy(xalnTagP(pat, alSym("quote"))) &&
		(xalProperListLen(pat) == 2)) {
		q := alHead(alTail(pat))
		if (q == nil) {
			return alSym("bool_false")
		} else if alEq(q, true) {
			return alSym("bool_true")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verifies that a typed `match` exhaustively covers its scrutinee (via wildcard, both bools, or all ADT variants).
func xalMatchCovCompleteP(sk any, seenCtors any, covWild any, tenv any) any {
	if alTruthy(covWild) {
		return true
	} else if alEq(sk, alSym("bool")) {
		return (alHas(seenCtors, alSym("bool_true")) && alHas(seenCtors, alSym("bool_false")))
	} else if (pairp(sk) && alTruthy(xalnTagP(sk, alSym("data")))) {
		drec := alGet(xalTenvDmap(tenv), alHead(alTail(sk)))
		return alAnd((!(drec == nil)), func() any { return xalAllVariantsCoveredP(alAt(drec, 1), seenCtors) })
	} else {
		return nil
	}
}

// True iff pattern `p` is catch-all-like (including inside `(or ...)` alternatives) for V-05 nested-payload checks.
func xalPatWildOrP(p any, tenv any) any {
	if alTruthy(xalPatCatchAllLikeP(p, tenv)) {
		return true
	} else if (pairp(p) && alTruthy(xalProperListP(p)) && alTruthy(xalnTagP(p, alSym("or")))) {
		return xalPatsAnyWildOrP(alTail(p), tenv)
	} else {
		return nil
	}
}

// True iff any pattern in `ps` satisfies `xal-pat-wild-or-p`.
func xalPatsAnyWildOrP(ps any, tenv any) any {
	if (!pairp(ps)) {
		return nil
	} else if alTruthy(xalPatWildOrP(alHead(ps), tenv)) {
		return true
	} else {
		return xalPatsAnyWildOrP(alTail(ps), tenv)
	}
}

// True iff pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`).
func xalPatCtorRefutP(p any, tenv any) any {
	vmap := xalTenvVmap(tenv)
	smap := xalTenvSmap(tenv)
	if (symbolp(p) &&
		(!(p == nil)) &&
		(!(vmap == nil)) &&
		alHas(vmap, p) &&
		(alAt(alGet(vmap, p), 2) == nil)) {
		return true
	} else if (pairp(p) && alTruthy(xalProperListP(p)) && alTruthy(xalnTagP(p, alSym("or")))) {
		return xalPatsAnyCtorRefutP(alTail(p), tenv)
	} else if (pairp(p) &&
		alTruthy(xalProperListP(p)) &&
		symbolp(alHead(p)) &&
		(((!(vmap == nil)) && alHas(vmap, alHead(p))) || ((!(smap == nil)) && alHas(smap, alHead(p))))) {
		return true
	} else {
		return nil
	}
}

// True iff any pattern in `ps` is a refutable ADT/struct constructor pattern.
func xalPatsAnyCtorRefutP(ps any, tenv any) any {
	if (!pairp(ps)) {
		return nil
	} else if alTruthy(xalPatCtorRefutP(alHead(ps), tenv)) {
		return true
	} else {
		return xalPatsAnyCtorRefutP(alTail(ps), tenv)
	}
}

// Pre-scan nested constructor sub-patterns inside `pat`, threading `marks` left-to-right across `(or ...)` alternatives.
func xalPrescanNestedPat(pat any, tenv any, marks any) any {
	vmap := xalTenvVmap(tenv)
	smap := xalTenvSmap(tenv)
	if (pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		(((!(vmap == nil)) && alHas(vmap, alHead(pat))) ||
			((!(smap == nil)) && alHas(smap, alHead(pat))))) {
		return xalPrescanCtorArgs(alStr(alHead(pat)), alTail(pat), 0, tenv, marks)
	} else {
		return alCons(true, marks)
	}
}

// Pre-scan one constructor argument at key `k = "ctor:idx"`, walking nested `(or ...)` alternatives sequentially.
func xalPrescanCtorArg(k any, a any, tenv any, marks any) any {
	if (pairp(a) && alTruthy(xalProperListP(a)) && alTruthy(xalnTagP(a, alSym("or")))) {
		return xalPrescanArgOr(k, alTail(a), tenv, marks)
	} else if (alHas(marks, k) && alTruthy(xalPatWildOrP(a, tenv))) {
		return alCons(nil, true)
	} else {
		r := xalPrescanNestedPat(a, tenv, marks)
		if (alHead(r) == nil) {
			return r
		} else {
			return alCons(true, func() any { if alTruthy(xalPatCtorRefutP(a, tenv)) { return alPut(alTail(r), k, true) }; return alTail(r) }())
		}
	}
}

// Walk alternatives of a nested `(or ...)` inside a constructor argument, updating `marks` after each alternative.
func xalPrescanArgOr(k any, alts any, tenv any, marks any) any {
	if (!pairp(alts)) {
		return alCons(true, marks)
	} else {
		r := xalPrescanCtorArg(k, alHead(alts), tenv, marks)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalPrescanArgOr(k, alTail(alts), tenv, alTail(r))
		}
	}
}

// Walk constructor sub-patterns `args` left-to-right, rejecting marked catch-alls and updating `marks`.
func xalPrescanCtorArgs(cname any, args any, idx any, tenv any, marks any) any {
	if (!pairp(args)) {
		return alCons(true, marks)
	} else {
		k := alCat(cname, alCat(":", alStr(idx)))
		r := xalPrescanCtorArg(k, alHead(args), tenv, marks)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalPrescanCtorArgs(cname, alTail(args), alWrap((idx + 1)), tenv, alTail(r))
		}
	}
}

// Pre-scan one top-level clause pattern, threading `marks` sequentially across top-level `(or ...)` alternatives.
func xalPrescanTopPat(pat any, tenv any, marks any) any {
	if (pairp(pat) && alTruthy(xalProperListP(pat)) && alTruthy(xalnTagP(pat, alSym("or")))) {
		return xalPrescanTopOr(alTail(pat), tenv, marks)
	} else if ((alLen(marks) > 0) && alTruthy(xalPatWildOrP(pat, tenv))) {
		return alCons(nil, true)
	} else {
		return xalPrescanNestedPat(pat, tenv, marks)
	}
}

// Walk top-level `(or ...)` alternatives sequentially so later catch-alls after refutable patterns fail closed.
func xalPrescanTopOr(alts any, tenv any, marks any) any {
	if (!pairp(alts)) {
		return alCons(true, marks)
	} else {
		r := xalPrescanTopPat(alHead(alts), tenv, marks)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalPrescanTopOr(alTail(alts), tenv, alTail(r))
		}
	}
}

// Return t iff a match clause list has a catch-all arm (outer, nested, or later inside an `(or ...)`) after a refutable
// nested ADT/struct pattern over an unvalidated payload, which forged payloads can reach at runtime contrary to Lean.
func xalMatchHasUnsafeNestedCatchallP(clauses any, tenv any, marks any) any {
	if (clauses == nil) {
		return nil
	} else {
		item := alHead(clauses)
		cl := func() any { if vecp(item) { return alAt(item, 0) }; return item }()
		sr := xalSplitMatchClause(cl)
		if ((alAt(sr, 0) == nil) || (alAt(sr, 4) == nil)) {
			return nil
		} else {
			r := xalPrescanTopPat(alAt(sr, 1), tenv, marks)
			if (alHead(r) == nil) {
				return true
			} else {
				return xalMatchHasUnsafeNestedCatchallP(alTail(clauses), tenv, alTail(r))
			}
		}
	}
}

// Resolve each constructor field type list under `tp-env` for eta-retyping compatibility checks.
func xalEtaFieldKinds(ftypes any, tpEnv any, tenv any, acc any) any {
	if (ftypes == nil) {
		return alCons(true, reverse(acc))
	} else {
		fk := xalFieldTypeKindIn(alHead(ftypes), tpEnv, xalTenvSmap(tenv), xalTenvDmap(tenv))
		if (fk == nil) {
			return alCons(nil, nil)
		} else {
			return xalEtaFieldKinds(alTail(ftypes), tpEnv, tenv, alCons(fk, acc))
		}
	}
}

// Check that every constructor sub-pattern is `_` or a variable symbol (no nested constructors/literals), returning
// Lean binder identifiers (generating `__xal_rc<idx>` for `_`).
func xalEtaFlatBinders(args any, idx any, vmap any, acc any) any {
	if (args == nil) {
		return alCons(true, reverse(acc))
	} else {
		a := alHead(args)
		if alEq(a, alSym("_")) {
			return xalEtaFlatBinders(
				alTail(args),
				alWrap((idx + 1)),
				vmap,
				alCons(alCat("__xal_rc", alStr(idx)), acc),
			)
		} else if (symbolp(a) &&
			(!(a == nil)) &&
			(!(alEq(a, true))) &&
			(!((!(vmap == nil)) && alHas(vmap, a) && (alAt(alGet(vmap, a), 2) == nil)))) {
			return xalEtaFlatBinders(alTail(args), alWrap((idx + 1)), vmap, alCons(xalLeanVar(a), acc))
		} else {
			return alCons(nil, nil)
		}
	}
}

// When a type-changing ADT match arm `((C p1..pk) scrut)` returns the scrutinee directly (e.g. hygienic `let-result`
// / `let-some`) and `C`'s field types are identical under both `bk` and `ret-k`, emit the eta-equivalent Lean
// constructor arm `(cons pstr bstr)` (`| .C b0.. => (D.C b0.. : D T1..Tn)`) so Lean 4 typechecks the retyping.
func xalTypedMatchCtorEta(pat any, body any, origScrut any, bk any, retK any, tenv any) any {
	if (!(pairp(bk) &&
		alTruthy(xalnTagP(bk, alSym("data"))) &&
		pairp(retK) &&
		alTruthy(xalnTagP(retK, alSym("data"))) &&
		alEq(alHead(alTail(bk)), alHead(alTail(retK))) &&
		(!(alEqual(bk, retK))) &&
		pairp(body) &&
		(alTail(body) == nil) &&
		symbolp(alHead(body)) &&
		symbolp(origScrut) &&
		alEq(alHead(body), origScrut) &&
		(member(origScrut, xalCollectPatVars(pat, xalTenvVmap(tenv), nil)) == nil))) {
		return nil
	} else {
		vmap := xalTenvVmap(tenv)
		hd := func() any {
			if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
				return alHead(pat)
			} else if (symbolp(pat) && (!(pat == nil))) {
				return pat
			} else {
				return nil
			}
		}()
		args := func() any { if pairp(pat) { return alTail(pat) }; return nil }()
		if ((hd == nil) || (vmap == nil) || (!(alHas(vmap, hd)))) {
			return nil
		} else {
			vi := alGet(vmap, hd)
			tname := alAt(vi, 0)
			vname := alAt(vi, 1)
			fields := alAt(vi, 2)
			ftypes := alAt(vi, 3)
			tps := alAt(vi, 4)
			if (!(alEq(tname, alHead(alTail(bk))) && (xalProperListLen(args) == xalProperListLen(fields)))) {
				return nil
			} else {
				tpB := xalMakeTpEnv(tps, xalKindTargs(bk), map[any]any{})
				tpR := xalMakeTpEnv(tps, xalKindTargs(retK), map[any]any{})
				fkb := xalEtaFieldKinds(ftypes, tpB, tenv, nil)
				fkr := xalEtaFieldKinds(ftypes, tpR, tenv, nil)
				bnds := xalEtaFlatBinders(args, 0, vmap, nil)
				if (!(alTruthy(alHead(fkb)) &&
					alTruthy(alHead(fkr)) &&
					alEqual(alTail(fkb), alTail(fkr)) &&
					alTruthy(alHead(bnds)))) {
					return nil
				} else {
					vn := xalLeanVariantIdent(vname)
					tn := xalLeanTypeIdent(tname)
					cname := alCat(tn, ".", vn)
					bs := alTail(bnds)
					pstr := func() any { if (bs == nil) { return alCat(".", vn) }; return alCat(".", vn, " ", xalJoin(bs, " ")) }()
					app := func() any { if (bs == nil) { return cname }; return alCat(cname, " ", xalJoin(bs, " ")) }()
					bstr := alCat("(", app, " : ", xalKindLeanType(retK), ")")
					return alCons(pstr, bstr)
				}
			}
		}
	}
}

// Inserts every symbol in a list into a map for O(1) binder-shadowing checks.
func xalSymsToMap(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xalSymsToMap(alTail(syms), alPut(acc, alHead(syms), true))
	}
}

// Iteratively tests whether any expression in a worklist mentions a symbol present in `sym-set`.
func xalExprMentionsAnySymWork(work any, symSet any) any {
	if (work == nil) {
		return nil
	} else {
		cur := alHead(work)
		rem := alTail(work)
		if symbolp(cur) {
			if alHas(symSet, cur) {
				return true
			} else {
				return xalExprMentionsAnySymWork(rem, symSet)
			}
		} else if pairp(cur) {
			return xalExprMentionsAnySymWork(alCons(alHead(cur), alCons(alTail(cur), rem)), symSet)
		} else {
			return xalExprMentionsAnySymWork(rem, symSet)
		}
	}
}

// Tests whether any clause in a tagged `match` clause list carries a `:when` guard.
func xalMatchClausesHaveGuardP(clauses any) any {
	if (clauses == nil) {
		return nil
	} else {
		item := alHead(clauses)
		cl := func() any { if vecp(item) { return alAt(item, 0) }; return item }()
		sr := xalSplitMatchClause(cl)
		if ((!(alAt(sr, 0) == nil)) && (!(alAt(sr, 2) == nil))) {
			return true
		} else {
			return xalMatchClausesHaveGuardP(alTail(clauses))
		}
	}
}

// Tests whether any clause pattern in a tagged `match` clause list binds `sym` (shadowing a symbol scrutinee).
func xalMatchClausesBindSymP(clauses any, sym any, vmap any) any {
	if (clauses == nil) {
		return nil
	} else {
		item := alHead(clauses)
		cl := func() any { if vecp(item) { return alAt(item, 0) }; return item }()
		sr := xalSplitMatchClause(cl)
		if ((!(alAt(sr, 0) == nil)) && (!(member(sym, xalCollectPatVars(alAt(sr, 1), vmap, nil)) == nil))) {
			return true
		} else {
			return xalMatchClausesBindSymP(alTail(clauses), sym, vmap)
		}
	}
}

// Repeats pattern `x` `n` times for Maranget wildcard specialization rows.
func xalRepeatPat(n any, x any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xalRepeatPat(alWrap((n - 1)), x, alCons(x, acc))
	}
}

// Extracts the first pattern of every matrix row.
func xalMapCarPats(rows any, acc any) any {
	if (rows == nil) {
		return reverse(acc)
	} else {
		return xalMapCarPats(alTail(rows), alCons(alHead(alHead(rows)), acc))
	}
}

// Finds the first ADT type referenced in a column of patterns.
func xalFirstAdtInPats(pats any, vmap any) any {
	if (pats == nil) {
		return nil
	} else {
		a := xalPatAdtType(alHead(pats), vmap)
		if (!(a == nil)) {
			return a
		} else {
			return xalFirstAdtInPats(alTail(pats), vmap)
		}
	}
}

// Checks whether any row in a pattern matrix has exclusively irrefutable field patterns.
func xalAnyAllIrrefRowP(rows any, tenv any) any {
	if (rows == nil) {
		return nil
	} else if alTruthy(xalPatListIrrefutableP(alHead(rows), tenv)) {
		return true
	} else {
		return xalAnyAllIrrefRowP(alTail(rows), tenv)
	}
}

// Specializes a pattern matrix on column-0 ADT constructor `vn` of arity `nf`.
func xalSpecRowsCtor(vn any, nf any, rows any, tenv any, acc any) any {
	if (rows == nil) {
		return reverse(acc)
	} else {
		row := alHead(rows)
		p0 := alHead(row)
		rest := alTail(row)
		if ((nf == 0) && alEq(p0, vn)) {
			return xalSpecRowsCtor(vn, nf, alTail(rows), tenv, alCons(rest, acc))
		} else if (pairp(p0) && alEq(alHead(p0), vn) && (xalProperListLen(alTail(p0)) == nf)) {
			return xalSpecRowsCtor(vn, nf, alTail(rows), tenv, alCons(xalAppendFast(alTail(p0), rest), acc))
		} else if alTruthy(xalPatIrrefutableP(p0, tenv)) {
			return xalSpecRowsCtor(
				vn,
				nf,
				alTail(rows),
				tenv,
				alCons(xalAppendFast(xalRepeatPat(nf, alSym("_"), nil), rest), acc),
			)
		} else {
			return xalSpecRowsCtor(vn, nf, alTail(rows), tenv, acc)
		}
	}
}

// Filters matrix rows to those with an irrefutable column-0 pattern, dropping column 0.
func xalFilterIrrefCol0(rows any, tenv any, acc any) any {
	if (rows == nil) {
		return reverse(acc)
	} else {
		row := alHead(rows)
		if alTruthy(xalPatIrrefutableP(alHead(row), tenv)) {
			return xalFilterIrrefCol0(alTail(rows), tenv, alCons(alTail(row), acc))
		} else {
			return xalFilterIrrefCol0(alTail(rows), tenv, acc)
		}
	}
}

// Verifies that every variant of an ADT has an exhaustive specialized pattern matrix.
func xalAllVariantsRowsCovP(vlist any, rows any, tenv any, depth any) any {
	if (vlist == nil) {
		return true
	} else {
		v := alHead(vlist)
		vn := alAt(v, 0)
		nf := xalProperListLen(alAt(v, 1))
		srows := xalSpecRowsCtor(vn, nf, rows, tenv, nil)
		if alTruthy(xalSubpatRowsExhaustiveP(srows, tenv, alWrap((depth + 1)))) {
			return xalAllVariantsRowsCovP(alTail(vlist), rows, tenv, depth)
		} else {
			return nil
		}
	}
}

// Recursively checks whether a multi-column pattern matrix is exhaustive over nested ADTs (depth capped at 12).
func xalSubpatRowsExhaustiveP(rows any, tenv any, depth any) any {
	if ((depth > 12) || (rows == nil)) {
		return nil
	} else if (alHead(rows) == nil) {
		return true
	} else if alTruthy(xalAnyAllIrrefRowP(rows, tenv)) {
		return true
	} else {
		col0 := xalMapCarPats(rows, nil)
		dname := xalFirstAdtInPats(col0, xalTenvVmap(tenv))
		dmap := xalTenvDmap(tenv)
		if ((!(dname == nil)) && (!(dmap == nil)) && alHas(dmap, dname)) {
			return xalAllVariantsRowsCovP(alAt(alGet(dmap, dname), 1), rows, tenv, depth)
		} else {
			return xalSubpatRowsExhaustiveP(xalFilterIrrefCol0(rows, tenv, nil), tenv, alWrap((depth + 1)))
		}
	}
}

// Wraps a list of single-column patterns into 1-column matrix rows for `xal-subpat-rows-exhaustive-p`.
func xalPatsToRows(pats any, acc any) any {
	if (pats == nil) {
		return reverse(acc)
	} else {
		return xalPatsToRows(alTail(pats), alCons([]any{alHead(pats)}, acc))
	}
}

// Returns t iff a list of unguarded patterns exhausts ADT `dname` via nested constructor specialization.
func xalAdtPatsExhaustiveP(dname any, pats any, tenv any) any {
	dmap := xalTenvDmap(tenv)
	return alAnd(
		(!(dname == nil)),
		func() any {
			return alAnd(
				(!(dmap == nil)),
				func() any {
					return alAnd(
						alHas(dmap, dname),
						func() any {
							return xalAllVariantsRowsCovP(alAt(alGet(dmap, dname), 1), xalPatsToRows(pats, nil), tenv, 0)
						},
					)
				},
			)
		},
	)
}

// Wraps any preceding unguarded arms `acc` around a guarded tail expression `gexpr`, omitting `| _ =>` when `acc`
// already covers every value of `bk`.
func xalTypedMatchWrapAcc(acc any, scrutStr any, bk any, synCtors any, synWild any, tenv any, gexpr any) any {
	if (acc == nil) {
		return gexpr
	} else if alTruthy(xalMatchCovCompleteP(bk, synCtors, synWild, tenv)) {
		return alCat("(match ", scrutStr, " with ", xalJoin(reverse(acc), " "), ")")
	} else {
		return alCat("(match ", scrutStr, " with ", xalJoin(reverse(alCons(alCat("| _ => ", gexpr), acc)), " "), ")")
	}
}

// Lowers the pattern alternatives of a guarded `(or ...)` clause into nested Lean `match` arms whose guard-failure
// and pattern-exhaustion paths both invoke hoisted `__xal_fall ()`.
func xalTypedMatchGuardAlts(alts any, fromOr any, guard any, body any, scrutStr any, sk any, bk any, vt any, tsigs any, tenv any, retK any) any {
	if (alts == nil) {
		if (retK == nil) {
			return alCons(nil, nil)
		} else {
			return alCons(retK, "__xal_fall ()")
		}
	} else {
		pat := alHead(alts)
		isOrTElse := alAnd(fromOr, func() any { return xalPatOrLitTP(pat) })
		if ((alTruthy(isOrTElse) && pairp(bk) && alTruthy(xalnTagP(bk, alSym("data")))) ||
			(alTruthy(xalUtdP(sk)) &&
				pairp(bk) &&
				(alTruthy(xalnTagP(bk, alSym("data"))) || alTruthy(xalnTagP(bk, alSym("struct")))) &&
				alTruthy(xalPatCatchAllLikeP(pat, tenv)))) {
			return alCons(nil, nil)
		} else {
			return xalLetOkOr(
				xalFailCons,
				(pinfo(xalTypedMatchPat(pat, sk, vt, tenv, (!alTruthy(fromOr)), nil)))(),
				func() any {
					pstr := alAt(pinfo, 0)
					vt1 := alAt(pinfo, 1)
					irref := func() any { if alTruthy(isOrTElse) { return nil }; return xalPatIrrefutableP(pat, tenv) }()
					gr := xalTypedExpr(guard, vt1, tsigs, tenv, true, alSym("bool"))
					vtBody := xalVtAddNzFromPred(guard, vt1)
					br := xalTypedProgn(body, vtBody, tsigs, tenv, retK)
					jk := func() any {
						if (br == nil) {
							return nil
						} else if (retK == nil) {
							return alHead(br)
						} else {
							return xalKindJoin(retK, alHead(br))
						}
					}()
					if ((!alTruthy(xalBoolishP(gr))) || (jk == nil)) {
						return alCons(nil, nil)
					} else {
						cv := func() any {
							if alEq(bk, alSym("bool")) {
								return xalPatBoolLit(pat)
							} else if (alEq(pat, true) && pairp(bk) && alEq(alHead(bk), alSym("data"))) {
								return nil
							} else {
								return xalPatTopCtorCovered(pat, tenv)
							}
						}()
						isWildSyn := alOr(
							irref,
							func() any {
								return ((!alTruthy(fromOr)) && alEq(pat, true) && pairp(bk) && alEq(alHead(bk), alSym("data")))
							},
						)
						singleCov := xalMatchCovCompleteP(
							bk,
							func() any { if (cv == nil) { return map[any]any{} }; return alPut(map[any]any{}, cv, true) }(),
							isWildSyn,
							tenv,
						)
						garm := alCat("| ", pstr, " => (if _h_wg : ", alTail(gr), " then ", alTail(br), " else __xal_fall ())")
						restR := xalTypedMatchGuardAlts(alTail(alts), fromOr, guard, body, scrutStr, sk, bk, vt, tsigs, tenv, jk)
						if (alHead(restR) == nil) {
							return alCons(nil, nil)
						} else if alTruthy(singleCov) {
							return alCons(alHead(restR), alCat("(match ", scrutStr, " with ", garm, ")"))
						} else {
							return alCons(alHead(restR), alCat("(match ", scrutStr, " with ", garm, " | _ => ", alTail(restR), ")"))
						}
					}
				}(),
			)
		}
	}
}

// Lowers the clauses a failed guarded arm continues with into an exhaustive Lean expression; for an ADT scrutinee
// without a fallback, earlier unguarded constructor arms they miss are re-added so the nested match stays exhaustive.
func xalTypedMatchRemExpr(rem0 any, bk any, seenUng any, scrutStr any, origScrut any, sk any, vt any, tsigs any, tenv any, rk any) any {
	remCls := func() any {
		if (pairp(bk) &&
			alEq(alHead(bk), alSym("data")) &&
			(!(alTruthy(xalClausesHaveFallbackP(rem0, tenv))))) {
			rct := xalClausesCollectTopCtors(rem0, tenv, map[any]any{})
			return xalAppendFast(xalFilterMissingUnguarded(reverse(seenUng), rct, nil), rem0)
		} else {
			return rem0
		}
	}()
	return xalTypedMatchClausesWith(
		remCls,
		scrutStr,
		origScrut,
		sk,
		vt,
		tsigs,
		tenv,
		rk,
		nil,
		map[any]any{},
		nil,
		nil,
		map[any]any{},
		nil,
		nil,
	)
}

// Lowers typed `match` clauses (including `:when` guards and `or` patterns) into an exhaustive Lean expression,
// hoisting guarded-arm continuations outside pattern binders so failed guards never read shadowed variables.
func xalTypedMatchClausesWith(clauses any, scrutStr any, origScrut any, sk any, vt any, tsigs any, tenv any, retK any, acc any, seenCtors any, seenUng any, covWild any, synCtors any, synWild any, ungPats any) any {
	bk := xalStripUtd(sk)
	if (clauses == nil) {
		covOk := alOr(
			xalMatchCovCompleteP(bk, seenCtors, covWild, tenv),
			func() any {
				return alAnd(
					pairp(bk),
					func() any {
						return alAnd(
							xalnTagP(bk, alSym("data")),
							func() any {
								return xalAdtPatsExhaustiveP(alHead(alTail(bk)), reverse(ungPats), tenv)
							},
						)
					},
				)
			},
		)
		if ((retK == nil) || (!alTruthy(covOk))) {
			return alCons(nil, nil)
		} else {
			return alCons(retK, alCat("(match ", scrutStr, " with ", xalJoin(reverse(acc), " "), ")"))
		}
	} else {
		item := alHead(clauses)
		cl := func() any { if vecp(item) { return alAt(item, 0) }; return item }()
		fromOr := func() any { if vecp(item) { return alAt(item, 1) }; return nil }()
		isLast := (alTail(clauses) == nil)
		sr := xalSplitMatchClause(cl)
		if ((alAt(sr, 0) == nil) || (alAt(sr, 4) == nil)) {
			return alCons(nil, nil)
		} else {
			pat := alAt(sr, 1)
			hasg := alAt(sr, 2)
			guard := alAt(sr, 3)
			body := alAt(sr, 4)
			topOr := alAnd(
				pairp(pat),
				func() any {
					return alAnd(xalProperListP(pat), func() any { return xalnTagP(pat, alSym("or")) })
				},
			)
			nestedOr := alAnd((!alTruthy(topOr)), func() any { return xalPatHasOrP(pat) })
			isOrPat := alOr(topOr, func() any { return nestedOr })
			if (alTruthy(isOrPat) && (hasg == nil)) {
				alts := func() any { if alTruthy(topOr) { return alTail(pat) }; return xalDistPatOr(pat, 64) }()
				if (alts == nil) {
					return alCons(nil, nil)
				} else {
					return xalTypedMatchClausesWith(
						xalMatchExpandOrTaggedRev(reverse(alts), alTail(cl), alTail(clauses)),
						scrutStr,
						origScrut,
						sk,
						vt,
						tsigs,
						tenv,
						retK,
						acc,
						seenCtors,
						seenUng,
						covWild,
						synCtors,
						synWild,
						ungPats,
					)
				}
			} else if (alTruthy(isOrPat) && (!(hasg == nil))) {
				alts := func() any { if alTruthy(topOr) { return xalOrPatFlatAlts(alTail(pat), nil) }; return xalDistPatOr(pat, 64) }()
				rem0 := alTail(clauses)
				if ((alts == nil) || (rem0 == nil)) {
					return alCons(nil, nil)
				} else {
					grRes := xalTypedMatchGuardAlts(alts, true, guard, body, scrutStr, sk, bk, vt, tsigs, tenv, retK)
					if (alHead(grRes) == nil) {
						return alCons(nil, nil)
					} else {
						gk := alHead(grRes)
						rr := xalTypedMatchRemExpr(rem0, bk, seenUng, scrutStr, origScrut, sk, vt, tsigs, tenv, gk)
						if (alHead(rr) == nil) {
							return alCons(nil, nil)
						} else {
							kres := xalKindJoin(gk, alHead(rr))
							if (kres == nil) {
								return alCons(nil, nil)
							} else {
								fallTy := xalKindLeanType(xalStripUtd(kres))
								gexpr := alCat("(let __xal_fall : Unit → ", fallTy, " := fun (_ : Unit) => ", alTail(rr), "; ", alTail(grRes), ")")
								return alCons(kres, xalTypedMatchWrapAcc(acc, scrutStr, bk, synCtors, synWild, tenv, gexpr))
							}
						}
					}
				}
			} else if (!(hasg == nil)) {
				isOrTElse := alAnd(fromOr, func() any { return xalPatOrLitTP(pat) })
				rem0 := alTail(clauses)
				if ((rem0 == nil) ||
					(alTruthy(isOrTElse) && pairp(bk) && alTruthy(xalnTagP(bk, alSym("data")))) ||
					(alTruthy(xalUtdP(sk)) &&
						pairp(bk) &&
						(alTruthy(xalnTagP(bk, alSym("data"))) || alTruthy(xalnTagP(bk, alSym("struct")))) &&
						alTruthy(xalPatCatchAllLikeP(pat, tenv)))) {
					return alCons(nil, nil)
				} else {
					return xalLetOkOr(
						xalFailCons,
						(pinfo(xalTypedMatchPat(pat, sk, vt, tenv, (!alTruthy(fromOr)), nil)))(),
						func() any {
							pstr := alAt(pinfo, 0)
							vt1 := alAt(pinfo, 1)
							irref := func() any { if alTruthy(isOrTElse) { return nil }; return xalPatIrrefutableP(pat, tenv) }()
							gr := xalTypedExpr(guard, vt1, tsigs, tenv, true, alSym("bool"))
							vtBody := xalVtAddNzFromPred(guard, vt1)
							br := xalTypedProgn(body, vtBody, tsigs, tenv, retK)
							jk := func() any {
								if (br == nil) {
									return nil
								} else if (retK == nil) {
									return alHead(br)
								} else {
									return xalKindJoin(retK, alHead(br))
								}
							}()
							if ((!alTruthy(xalBoolishP(gr))) || (jk == nil)) {
								return alCons(nil, nil)
							} else {
								pvars := func() any { if alTruthy(irref) { return xalCollectPatVars(pat, xalTenvVmap(tenv), nil) }; return nil }()
								safeVtRem := alAnd(
									irref,
									func() any {
										return ((pvars == nil) ||
											(!(alTruthy(xalExprMentionsAnySymWork([]any{guard}, xalSymsToMap(pvars, map[any]any{}))))))
									},
								)
								vtRem := func() any { if alTruthy(safeVtRem) { return xalVtAddNzFromPred([]any{alSym("not"), guard}, vt) }; return vt }()
								rr := xalTypedMatchRemExpr(rem0, bk, seenUng, scrutStr, origScrut, sk, vtRem, tsigs, tenv, jk)
								if (alHead(rr) == nil) {
									return alCons(nil, nil)
								} else {
									kres := xalKindJoin(jk, alHead(rr))
									if (kres == nil) {
										return alCons(nil, nil)
									} else {
										fallTy := xalKindLeanType(xalStripUtd(kres))
										garm := alCat("| ", pstr, " => (if _h_wg : ", alTail(gr), " then ", alTail(br), " else __xal_fall ())")
										cv := func() any {
											if alEq(bk, alSym("bool")) {
												return xalPatBoolLit(pat)
											} else if (alEq(pat, true) && pairp(bk) && alEq(alHead(bk), alSym("data"))) {
												return nil
											} else {
												return xalPatTopCtorCovered(pat, tenv)
											}
										}()
										isWildSyn := alOr(
											irref,
											func() any {
												return ((!alTruthy(fromOr)) && alEq(pat, true) && pairp(bk) && alEq(alHead(bk), alSym("data")))
											},
										)
										prevAllSyn := alAnd(
											(!(acc == nil)),
											func() any {
												return alOr(
													xalMatchCovCompleteP(bk, synCtors, synWild, tenv),
													func() any {
														return alAnd(
															pairp(bk),
															func() any {
																return alAnd(
																	xalnTagP(bk, alSym("data")),
																	func() any {
																		return xalAdtPatsExhaustiveP(alHead(alTail(bk)), reverse(ungPats), tenv)
																	},
																)
															},
														)
													},
												)
											},
										)
										if alTruthy(prevAllSyn) {
											return alCons(kres, alCat("(match ", scrutStr, " with ", xalJoin(reverse(acc), " "), ")"))
										} else if ((!(cv == nil)) && alHas(synCtors, cv)) {
											inner := alCat("(let __xal_fall : Unit → ", fallTy, " := fun (_ : Unit) => ", alTail(rr), "; (match ", scrutStr, " with ", garm, " | _ => __xal_fall ()))")
											return alCons(kres, xalTypedMatchWrapAcc(acc, scrutStr, bk, synCtors, synWild, tenv, inner))
										} else {
											syc2 := func() any { if (cv == nil) { return synCtors }; return alPut(synCtors, cv, true) }()
											allSyn := xalMatchCovCompleteP(bk, syc2, alOr(synWild, func() any { return isWildSyn }), tenv)
											arms := func() any { if alTruthy(allSyn) { return reverse(alCons(garm, acc)) }; return reverse(alCons("| _ => __xal_fall ()", alCons(garm, acc))) }()
											return alCons(kres, alCat("(let __xal_fall : Unit → ", fallTy, " := fun (_ : Unit) => ", alTail(rr), "; (match ", scrutStr, " with ", xalJoin(arms, " "), "))"))
										}
									}
								}
							}
						}(),
					)
				}
			} else {
				isOrTElse := alAnd(fromOr, func() any { return xalPatOrLitTP(pat) })
				if ((alTruthy(isOrTElse) && pairp(bk) && alTruthy(xalnTagP(bk, alSym("data")))) ||
					(alTruthy(xalUtdP(sk)) &&
						pairp(bk) &&
						(alTruthy(xalnTagP(bk, alSym("data"))) || alTruthy(xalnTagP(bk, alSym("struct")))) &&
						alTruthy(xalPatCatchAllLikeP(pat, tenv)))) {
					return alCons(nil, nil)
				} else {
					return xalLetOkOr(
						xalFailCons,
						(pinfo(xalTypedMatchPat(pat, sk, vt, tenv, (!alTruthy(fromOr)), isLast)))(),
						func() any {
							pstr := alAt(pinfo, 0)
							vt1 := alAt(pinfo, 1)
							irref := func() any { if alTruthy(isOrTElse) { return nil }; return xalPatIrrefutableP(pat, tenv) }()
							eta := xalTypedMatchCtorEta(pat, body, origScrut, bk, retK, tenv)
							pstrUse := func() any { if (eta == nil) { return pstr }; return alHead(eta) }()
							br := func() any { if (eta == nil) { return xalTypedProgn(body, vt1, tsigs, tenv, retK) }; return alCons(retK, alTail(eta)) }()
							jk := func() any {
								if (br == nil) {
									return nil
								} else if (retK == nil) {
									return alHead(br)
								} else {
									return xalKindJoin(retK, alHead(br))
								}
							}()
							if (jk == nil) {
								return alCons(nil, nil)
							} else {
								rk := jk
								arm := alCat("| ", pstrUse, " => ", alTail(br))
								isWildCov := alOr(
									irref,
									func() any {
										return ((!alTruthy(fromOr)) && alEq(pat, true) && pairp(bk) && alEq(alHead(bk), alSym("data")))
									},
								)
								cv := func() any {
									if alEq(bk, alSym("bool")) {
										return xalPatBoolLit(pat)
									} else if (alEq(pat, true) && pairp(bk) && alEq(alHead(bk), alSym("data"))) {
										return nil
									} else {
										return xalPatTopCtorCovered(pat, tenv)
									}
								}()
								sc2 := func() any { if (cv == nil) { return seenCtors }; return alPut(seenCtors, cv, true) }()
								syc2 := func() any { if (cv == nil) { return synCtors }; return alPut(synCtors, cv, true) }()
								su2 := func() any { if (cv == nil) { return seenUng }; return alCons(alCons(cv, item), seenUng) }()
								prevAllSyn := alAnd(
									(!(acc == nil)),
									func() any {
										return alOr(
											xalMatchCovCompleteP(bk, synCtors, synWild, tenv),
											func() any {
												return alAnd(
													pairp(bk),
													func() any {
														return alAnd(
															xalnTagP(bk, alSym("data")),
															func() any {
																return xalAdtPatsExhaustiveP(alHead(alTail(bk)), reverse(ungPats), tenv)
															},
														)
													},
												)
											},
										)
									},
								)
								dupCtor := ((!(cv == nil)) && alHas(synCtors, cv))
								acc2 := func() any { if (alTruthy(prevAllSyn) || alTruthy(dupCtor)) { return acc }; return alCons(arm, acc) }()
								return xalTypedMatchClausesWith(
									alTail(clauses),
									scrutStr,
									origScrut,
									sk,
									vt,
									tsigs,
									tenv,
									rk,
									acc2,
									sc2,
									su2,
									alOr(covWild, func() any { return isWildCov }),
									syc2,
									alOr(synWild, func() any { return isWildCov }),
									alCons(pat, ungPats),
								)
							}
						}(),
					)
				}
			}
		}
	}
}

// Translates a typed `match` expression into Lean `match`, binding non-symbol or shadowed guarded scrutinees in `__xal_tm`.
func xalTypedMatch(scrut any, clauses any, vt any, tsigs any, tenv any, expectedK any) any {
	if (clauses == nil) {
		return nil
	} else {
		rs := xalTypedExpr(scrut, vt, tsigs, tenv, nil, nil)
		if (rs == nil) {
			return nil
		} else {
			sstr := alTail(rs)
			tcls := xalTagMatchClauses(clauses, nil, nil)
			useLet := alOr(
				(!symbolp(scrut)),
				func() any {
					return alAnd(
						xalMatchClausesHaveGuardP(tcls),
						func() any {
							return xalMatchClausesBindSymP(tcls, scrut, xalTenvVmap(tenv))
						},
					)
				},
			)
			scId := func() any { if alTruthy(useLet) { return "__xal_tm" }; return sstr }()
			cr := func() any {
				if alTruthy(xalMatchHasUnsafeNestedCatchallP(tcls, tenv, map[any]any{})) {
					return alCons(nil, nil)
				} else {
					return xalTypedMatchClausesWith(
						tcls,
						scId,
						scrut,
						alHead(rs),
						vt,
						tsigs,
						tenv,
						expectedK,
						nil,
						map[any]any{},
						nil,
						nil,
						map[any]any{},
						nil,
						nil,
					)
				}
			}()
			if (alHead(cr) == nil) {
				return nil
			} else if alTruthy(useLet) {
				return alCons(alHead(cr), alCat("(let __xal_tm : ", xalKindLeanType(alHead(rs)), " := ", sstr, "; ", alTail(cr), ")"))
			} else {
				return cr
			}
		}
	}
}

// Identifies typed packed-vector kinds whose `(len v)` lowers to `Int.ofNat v.length`.
func xalTypedVecLenKindP(k any) any {
	return (alEq(k, alSym("i64vec")) ||
		alEq(k, alSym("f64vec")) ||
		alEq(k, alSym("f32vec")) ||
		alEq(k, alSym("i32vec")) ||
		alEq(k, alSym("u8vec")))
}

// Translates an f32 operation's input, rounding integers to f32 before widening for the typed model.
func xalTypedAsFloat(expr any, vt any, tsigs any, tenv any) any {
	r := xalTypedExpr(expr, vt, tsigs, tenv, nil, alSym("float"))
	if (r == nil) {
		return nil
	} else if alTruthy(xalnTagP(r, alSym("float"))) {
		return alTail(r)
	} else if alTruthy(xalnTagP(r, alSym("int"))) {
		return alCat("(aIntToF32Float ", alTail(r), ")")
	} else {
		return nil
	}
}

// Translates literal `f32-vec-from-list` elements into Lean `Float` expressions rounded via `aF32Cast`.
func xalTypedFloatList(xs any, vt any, tsigs any, tenv any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		s := xalTypedAsFloat(alHead(xs), vt, tsigs, tenv)
		if (s == nil) {
			return alCons(nil, nil)
		} else {
			return xalTypedFloatList(alTail(xs), vt, tsigs, tenv, alCons(alCat("(aF32Cast ", s, ")"), acc))
		}
	}
}

// Translates literal `i32`/`u8`-vec-from-list elements into Lean `Int` terms optionally wrapped with a range helper.
func xalTypedIntList(xs any, vt any, tsigs any, tenv any, wrapFn any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		r := xalTypedExpr(alHead(xs), vt, tsigs, tenv, nil, alSym("int"))
		if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int")))))) {
			return alCons(nil, nil)
		} else {
			return xalTypedIntList(
				alTail(xs),
				vt,
				tsigs,
				tenv,
				wrapFn,
				alCons(func() any { if (wrapFn == nil) { return alTail(r) }; return alCat("(", wrapFn, " ", alTail(r), ")") }(), acc),
			)
		}
	}
}

// Detects calls to typed user functions inside `and`/`or` tails so short-circuiting uses dependent `if _h :`.
func xalExprHasTsigsCallP(work any, tsigs any) any {
	if (work == nil) {
		return nil
	} else {
		e := alHead(work)
		rem := alTail(work)
		if vecp(e) {
			return xalExprHasTsigsCallP(rem, tsigs)
		} else if (!pairp(e)) {
			return xalExprHasTsigsCallP(rem, tsigs)
		} else {
			hd := alHead(e)
			if (symbolp(hd) && alEq(hd, alSym("quote"))) {
				return xalExprHasTsigsCallP(rem, tsigs)
			} else if (symbolp(hd) && alHas(tsigs, hd)) {
				return true
			} else {
				next := func() any { if alTruthy(xalProperListP(e)) { return xalRevAppend(e, rem) }; return rem }()
				return xalExprHasTsigsCallP(next, tsigs)
			}
		}
	}
}

// Emits short-circuiting `and` via nested dependent `if _h :` expressions so later clauses receive earlier refinements.
func xalTypedAndDep(args any, vt any, tsigs any, tenv any) any {
	if (args == nil) {
		return alCons(alSym("bool"), "true")
	} else if (alTail(args) == nil) {
		r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("bool"))
		if alTruthy(xalBoolishP(r)) {
			return r
		} else {
			return nil
		}
	} else {
		r1 := xalTypedExpr(alHead(args), vt, tsigs, tenv, true, alSym("bool"))
		if (!alTruthy(xalBoolishP(r1))) {
			return nil
		} else {
			vt1 := xalVtAddNzFromPred(alHead(args), vt)
			r2 := xalTypedAndDep(alTail(args), vt1, tsigs, tenv)
			if (r2 == nil) {
				return nil
			} else {
				return alCons(alHead(r2), alCat("(if _h : ", alTail(r1), " then ", alTail(r2), " else false)"))
			}
		}
	}
}

// Emits short-circuiting `or` via nested dependent `if _h :` expressions, refining later clauses with negated tests.
func xalTypedOrDep(args any, vt any, tsigs any, tenv any) any {
	if (args == nil) {
		return alCons(alSym("bool"), "false")
	} else if (alTail(args) == nil) {
		r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("bool"))
		if alTruthy(xalBoolishP(r)) {
			return r
		} else {
			return nil
		}
	} else {
		r1 := xalTypedExpr(alHead(args), vt, tsigs, tenv, true, alSym("bool"))
		if (!alTruthy(xalBoolishP(r1))) {
			return nil
		} else {
			vt1 := xalVtAddNzFromPred([]any{alSym("not"), alHead(args)}, vt)
			r2 := xalTypedOrDep(alTail(args), vt1, tsigs, tenv)
			if (r2 == nil) {
				return nil
			} else {
				return alCons(xalAndorKind(alSym("or"), []any{alHead(r1), alHead(r2)}), alCat("(if _h : ", alTail(r1), " then true else ", alTail(r2), ")"))
			}
		}
	}
}

// Rebinds parallel `let` variables from temporary `__xal_pb_N` names after all initializers have been evaluated.
func xalEmitParLetRebinds(pnames any, tnames any, bstr any) any {
	if (pnames == nil) {
		return bstr
	} else {
		return alCat("(let ", alHead(pnames), " := ", alHead(tnames), "; ", xalEmitParLetRebinds(alTail(pnames), alTail(tnames), bstr), ")")
	}
}

// Evaluates parallel `let` initializers into sequential `__xal_pb_N` temps to preserve non-recursive scoping in Lean.
func xalEmitParLetTemps(pnames any, vstrs any, bstr any, idx any, tnames any) any {
	if (vstrs == nil) {
		return xalEmitParLetRebinds(pnames, reverse(tnames), bstr)
	} else {
		tn := alCat("__xal_pb_", alStr(idx))
		return alCat("(let ", tn, " := ", alHead(vstrs), "; ", xalEmitParLetTemps(pnames, alTail(vstrs), bstr, alWrap((idx + 1)), alCons(tn, tnames)), ")")
	}
}

// Translates an expression into native Lean typed syntax and taints untrusted `bool` results into `'tbool`.
func xalTypedExpr(expr any, vt any, tsigs any, tenv any, propCtx any, expectedK any) any {
	return xalTaintResult(
		expr,
		tsigs,
		xalTypedExprCore(expr, vt, tsigs, tenv, propCtx, xalStripUtd(expectedK)),
	)
}

// Core native typed translator lowering scalars, structs, ADTs, typed vectors, and control flow to Lean terms.
func xalTypedExprCore(expr any, vt any, tsigs any, tenv any, propCtx any, expectedK any) any {
	if numberp(expr) {
		return alCons(alSym("int"), xalLeanInt(expr))
	} else if alEq(expr, true) {
		return alCons(alSym("bool"), "true")
	} else if (expr == nil) {
		return alCons(alSym("bool"), "false")
	} else if stringp(expr) {
		return alCons(alSym("str"), xalLeanStr(expr))
	} else if symbolp(expr) {
		k := alGet(vt, expr)
		if (!(k == nil)) {
			return alCons(k, xalLeanVar(expr))
		} else {
			vmap := xalTenvVmap(tenv)
			if ((!(vmap == nil)) && alHas(vmap, expr) && (alAt(alGet(vmap, expr), 2) == nil)) {
				vi := alGet(vmap, expr)
				tname := alAt(vi, 0)
				vname := alAt(vi, 1)
				tps := alAt(vi, 4)
				cname := alCat(xalLeanTypeIdent(tname), ".", xalLeanVariantIdent(vname))
				if (tps == nil) {
					return alCons([]any{alSym("data"), tname, nil}, cname)
				} else if (pairp(expectedK) &&
					alTruthy(xalnTagP(expectedK, alSym("data"))) &&
					alEq(alHead(alTail(expectedK)), tname)) {
					return alCons(expectedK, alCat("(", cname, " : ", xalKindLeanType(expectedK), ")"))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	} else if (!pairp(expr)) {
		return nil
	} else if (!symbolp(alHead(expr))) {
		return nil
	} else if (!alTruthy(xalProperListP(expr))) {
		return nil
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		len_2 := xalProperListLen(args)
		aop := xalTypedArithOp(hd)
		fxop := xalFxBinIntFn(hd)
		cop := xalTypedCmpOp(hd)
		vmap := xalTenvVmap(tenv)
		sop := xalTenvSop(tenv)
		smap := xalTenvSmap(tenv)
		dmap := xalTenvDmap(tenv)
		if (!(aop == nil)) {
			if (alEqual(aop, "Int.fdiv") || alEqual(aop, "Int.fmod")) {
				if ((!(len_2 == 2)) || (!(alTruthy(xalDivDivisorSafeP(nth(1, args), vt, nil))))) {
					return nil
				} else {
					return xalLetOkNil(
						(ir(xalIntArgsTyped(args, vt, tsigs, tenv, nil, nil)))(),
						alCons(xalIntArithKind(alHead(ir)), xalIntArithTerm(aop, alHead(ir), alTail(ir))),
					)
				}
			} else if (len_2 == 0) {
				if alEqual(aop, "+") {
					return alCons(alSym("int"), "0")
				} else if alEqual(aop, "*") {
					return alCons(alSym("int"), "1")
				} else {
					return nil
				}
			} else if (len_2 == 1) {
				r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("int"))
				if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int"))) || alTruthy(xalUtdIntP(alHead(r)))))) {
					return nil
				} else if alEqual(aop, "-") {
					return alCons(alSym("int"), alCat("(0 - ", alTail(r), ")"))
				} else {
					return r
				}
			} else {
				return xalLetOkNil(
					(ir(xalIntArgsTyped(args, vt, tsigs, tenv, nil, nil)))(),
					alCons(xalIntArithKind(alHead(ir)), xalIntArithTerm(aop, alHead(ir), alTail(ir))),
				)
			}
		} else if (!(fxop == nil)) {
			if (!(alTruthy(xalFix61ExprListP(args, vt)))) {
				return nil
			} else if (alEq(hd, alSym("fx-")) && (len_2 == 1)) {
				r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("int"))
				if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int")))))) {
					return nil
				} else {
					return alCons(alSym("int"), alCat("(aFxSubInt 0 ", alTail(r), ")"))
				}
			} else if ((alEq(hd, alSym("fx+")) || alEq(hd, alSym("fx*"))) && (len_2 == 1)) {
				r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("int"))
				if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int")))))) {
					return nil
				} else {
					return alCons(alSym("int"), alCat("(aFxWrap ", alTail(r), ")"))
				}
			} else if alTruthy(xalFxDivOpP(hd)) {
				if ((!(len_2 == 2)) || (!(alTruthy(xalDivDivisorSafeP(nth(1, args), vt, true))))) {
					return nil
				} else {
					return xalLetOkNil(
						(rs(xalTypedExprList(args, vt, tsigs, tenv, alSym("int"), nil)))(),
						alCons(alSym("int"), xalFoldLeft(fxop, alTail(rs), alHead(rs))),
					)
				}
			} else if alTruthy(func() any { if alTruthy(xalIntBinOnlyOpP(hd)) { return (len_2 == 2) }; return (len_2 >= 2) }()) {
				return xalLetOkNil(
					(rs(xalTypedExprList(args, vt, tsigs, tenv, alSym("int"), nil)))(),
					alCons(alSym("int"), xalFoldLeft(fxop, alTail(rs), alHead(rs))),
				)
			} else {
				return nil
			}
		} else if (!(cop == nil)) {
			if ((!(len_2 == 2)) || (alTruthy(xalFxCmpOpP(hd)) && (!(alTruthy(xalFix61ExprListP(args, vt)))))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, nil)
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, nil)
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					alTruthy(xalIntOperandPairOkP(alHead(r0), alHead(r1), xalFxCmpOpP(hd)))) {
					isFx := xalFxCmpOpP(hd)
					s0 := func() any { if alTruthy(isFx) { return alCat("(aFxWrap ", alTail(r0), ")") }; return alTail(r0) }()
					s1 := func() any { if alTruthy(isFx) { return alCat("(aFxWrap ", alTail(r1), ")") }; return alTail(r1) }()
					cmp := alCat(s0, " ", cop, " ", s1)
					return alCons(alSym("bool"), func() any { if alTruthy(propCtx) { return cmp }; return alCat("(decide (", cmp, "))") }())
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("eq")) || alEq(hd, alSym("equal"))) {
			if (!(len_2 == 2)) {
				return nil
			} else {
				r0a := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, nil)
				r1 := func() any { if (!(r0a == nil)) { return xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alHead(r0a)) }; return xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, nil) }()
				r0 := func() any { if ((r0a == nil) && (!(r1 == nil))) { return xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alHead(r1)) }; return r0a }()
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					alEqual(alHead(r0), alHead(r1)) &&
					alTruthy(xalComparisonKindP(hd, alHead(r0), tenv))) {
					cmp := alCat(alTail(r0), " = ", alTail(r1))
					return alCons(alSym("bool"), func() any { if alTruthy(propCtx) { return cmp }; return alCat("(decide (", cmp, "))") }())
				} else {
					return nil
				}
			}
		} else if alEq(hd, alSym("not")) {
			if (!(len_2 == 1)) {
				return nil
			} else {
				r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("bool"))
				if alTruthy(xalBoolishP(r)) {
					return alCons(alSym("bool"), alCat("(!", alTail(r), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i64-vec-len")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("i64vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i64vec")))) {
				return alCons(alSym("int"), alCat("(aI64VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("i64-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalI64vecSafeP(alSym("i64-vec-make"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("int"))
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("int"))) &&
					alTruthy(xalnTagP(r1, alSym("int")))) {
					return alCons(alSym("i64vec"), alCat("(aI64VecMakeTyped ", alTail(r0), " ", alTail(r1), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i64-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalI64vecSafeP(alSym("i64-vec-ref"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("i64vec"))
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("i64vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int")))) {
					return alCons(alSym("int"), alCat("(aI64VecRefTyped ", alTail(r0), " ", alTail(r1), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i64-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalI64vecSafeP(alSym("i64-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("i64vec"))
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int"))
				r2 := xalTypedExpr(nth(2, args), vt, tsigs, tenv, nil, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("i64vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("i64vec"), alCat("(aI64VecSetTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i64-vec-sum")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("i64vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i64vec")))) {
				return alCons(alSym("int"), alCat("(aSumInts ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("f32-vec-len")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("f32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("f32vec")))) {
				return alCons(alSym("int"), alCat("(aF32VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("f32-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-make"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("int"))
				s1 := xalTypedAsFloat(nth(1, args), vt, tsigs, tenv)
				if ((!(r0 == nil)) && alTruthy(xalnTagP(r0, alSym("int"))) && (!(s1 == nil))) {
					return alCons(alSym("f32vec"), alCat("(aF32VecMakeTyped ", alTail(r0), " ", s1, ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("f32-vec-from-list")) && (len_2 == 1)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-from-list"), args, vt)))) {
				return nil
			} else {
				return xalLetOkNil(
					lr(xalLiteralListElems(alHead(args)))(fr(xalTypedFloatList(lr, vt, tsigs, tenv, nil))),
					alCons(alSym("f32vec"), alCat("[", xalJoin(fr, ", "), "]")),
				)
			}
		} else if (alEq(hd, alSym("f32-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-ref"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("f32vec")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int")),
					alSym("f32vec"),
					alSym("int"),
					alSym("float"),
					"(aF32VecRefTyped ",
				)
			}
		} else if (alEq(hd, alSym("f32-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("f32vec"))
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int"))
				s2 := xalTypedAsFloat(nth(2, args), vt, tsigs, tenv)
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(s2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("f32vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int")))) {
					return alCons(alSym("f32vec"), alCat("(aF32VecSetTyped ", alTail(r0), " ", alTail(r1), " ", s2, ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("f32-vec-add")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-add"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("f32vec")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("f32vec")),
					alSym("f32vec"),
					alSym("f32vec"),
					alSym("f32vec"),
					"(aF32VecAddTyped ",
				)
			}
		} else if (alEq(hd, alSym("f32-vec-scale")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-scale"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("f32vec"))
				s1 := xalTypedAsFloat(nth(1, args), vt, tsigs, tenv)
				if ((!(r0 == nil)) && alTruthy(xalnTagP(r0, alSym("f32vec"))) && (!(s1 == nil))) {
					return alCons(alSym("f32vec"), alCat("(aF32VecScaleTyped ", alTail(r0), " ", s1, ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("f32-vec-dot")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-dot"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("f32vec")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("f32vec")),
					alSym("f32vec"),
					alSym("f32vec"),
					alSym("float"),
					"(aF32VecDotTyped ",
				)
			}
		} else if (alEq(hd, alSym("f32-vec-sum")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("f32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("f32vec")))) {
				return alCons(alSym("float"), alCat("(aF32VecSumTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("i32-vec-len")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("i32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i32vec")))) {
				return alCons(alSym("int"), alCat("(aI32VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("i32-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-make"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("int")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int")),
					alSym("int"),
					alSym("int"),
					alSym("i32vec"),
					"(aI32VecMakeTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-from-list")) && (len_2 == 1)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-from-list"), args, vt)))) {
				return nil
			} else {
				return xalLetOkNil(
					lr(xalLiteralListElems(alHead(args)))(ir(xalTypedIntList(lr, vt, tsigs, tenv, "aI32Wrap", nil))),
					alCons(alSym("i32vec"), alCat("[", xalJoin(ir, ", "), "]")),
				)
			}
		} else if (alEq(hd, alSym("i32-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-ref"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("i32vec")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int")),
					alSym("i32vec"),
					alSym("int"),
					alSym("int"),
					"(aI32VecRefTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("i32vec"))
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int"))
				r2 := xalTypedExpr(nth(2, args), vt, tsigs, tenv, nil, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("i32vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("i32vec"), alCat("(aI32VecSetTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i32-vec-add")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-add"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("i32vec")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("i32vec")),
					alSym("i32vec"),
					alSym("i32vec"),
					alSym("i32vec"),
					"(aI32VecAddTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-dot")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-dot"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("i32vec")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("i32vec")),
					alSym("i32vec"),
					alSym("i32vec"),
					alSym("int"),
					"(aI32VecDotTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-sum")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("i32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i32vec")))) {
				return alCons(alSym("int"), alCat("(aSumInts ((", alTail(r), ").map aI32Wrap))"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("u8-vec-len")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("u8vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("u8vec")))) {
				return alCons(alSym("int"), alCat("(aU8VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("u8-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-make"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("int")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int")),
					alSym("int"),
					alSym("int"),
					alSym("u8vec"),
					"(aU8VecMakeTyped ",
				)
			}
		} else if (alEq(hd, alSym("u8-vec-from-list")) && (len_2 == 1)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-from-list"), args, vt)))) {
				return nil
			} else {
				return xalLetOkNil(
					lr(xalLiteralListElems(alHead(args)))(ir(xalTypedIntList(lr, vt, tsigs, tenv, "aU8Wrap", nil))),
					alCons(alSym("u8vec"), alCat("[", xalJoin(ir, ", "), "]")),
				)
			}
		} else if (alEq(hd, alSym("u8-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-ref"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("u8vec")),
					xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int")),
					alSym("u8vec"),
					alSym("int"),
					alSym("int"),
					"(aU8VecRefTyped ",
				)
			}
		} else if (alEq(hd, alSym("u8-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("u8vec"))
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int"))
				r2 := xalTypedExpr(nth(2, args), vt, tsigs, tenv, nil, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("u8vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("u8vec"), alCat("(aU8VecSetTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("u8-vec-find")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-find"), args, vt)))) {
				return nil
			} else {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, alSym("u8vec"))
				r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, alSym("int"))
				r2 := xalTypedExpr(nth(2, args), vt, tsigs, tenv, nil, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("u8vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("int"), alCat("(aU8VecFindTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("u8-vec-sum")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("u8vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("u8vec")))) {
				return alCons(alSym("int"), alCat("(aSumInts ((", alTail(r), ").map aU8Wrap))"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("null")) && (len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, nil)
			if ((!(r == nil)) && alTruthy(xalListKindP(alHead(r)))) {
				em := alCat("(", alTail(r), ").isEmpty")
				return alCons(alSym("bool"), func() any { if alTruthy(propCtx) { return alCat(em, " = true") }; return em }())
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("length")) || alEq(hd, alSym("len")) || alEq(hd, alSym("string-length"))) &&
			(len_2 == 1)) {
			r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, nil)
			if (r == nil) {
				return nil
			} else if (alTruthy(xalnTagP(r, alSym("str"))) &&
				(alEq(hd, alSym("len")) || alEq(hd, alSym("string-length")))) {
				return alCons(alSym("int"), alCat("(Int.ofNat (", alTail(r), ").utf8ByteSize)"))
			} else if (((alEq(hd, alSym("length")) || alEq(hd, alSym("len"))) && alTruthy(xalListKindP(alHead(r)))) ||
				(alEq(hd, alSym("len")) && alTruthy(xalTypedVecLenKindP(alHead(r))))) {
				return alCons(alSym("int"), alCat("(Int.ofNat (", alTail(r), ").length)"))
			} else {
				return nil
			}
		} else if alEq(hd, alSym("and")) {
			if (len_2 == 0) {
				return alCons(alSym("bool"), "true")
			} else if (len_2 == 1) {
				r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("bool"))
				if alTruthy(xalBoolishP(r)) {
					return r
				} else {
					return nil
				}
			} else if alTruthy(xalExprHasTsigsCallP(alTail(args), tsigs)) {
				return xalTypedAndDep(args, vt, tsigs, tenv)
			} else {
				ro := xalTypedBoolOperands(args, vt, tsigs, tenv, nil, nil)
				if (alHead(ro) == nil) {
					return nil
				} else {
					return alCons(xalAndorKind(alSym("and"), alAt(alTail(ro), 0)), xalFoldInfix("&&", alTail(alAt(alTail(ro), 1)), alHead(alAt(alTail(ro), 1))))
				}
			}
		} else if alEq(hd, alSym("or")) {
			if (len_2 == 0) {
				return alCons(alSym("bool"), "false")
			} else if (len_2 == 1) {
				r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, alSym("bool"))
				if alTruthy(xalBoolishP(r)) {
					return r
				} else {
					return nil
				}
			} else if alTruthy(xalExprHasTsigsCallP(alTail(args), tsigs)) {
				return xalTypedOrDep(args, vt, tsigs, tenv)
			} else {
				ro := xalTypedBoolOperands(args, vt, tsigs, tenv, nil, nil)
				if (alHead(ro) == nil) {
					return nil
				} else {
					return alCons(xalAndorKind(alSym("or"), alAt(alTail(ro), 0)), xalFoldInfix("||", alTail(alAt(alTail(ro), 1)), alHead(alAt(alTail(ro), 1))))
				}
			}
		} else if (alEq(hd, alSym("if")) && (len_2 == 3)) {
			condE := nth(0, args)
			rc := xalTypedExpr(condE, vt, tsigs, tenv, true, alSym("bool"))
			vtT := xalVtAddNzFromPred(condE, vt)
			vtF := xalVtAddNzFromPred([]any{alSym("not"), condE}, vt)
			rt0 := xalTypedExpr(nth(1, args), vtT, tsigs, tenv, nil, expectedK)
			expB := func() any {
				if (!(expectedK == nil)) {
					return expectedK
				} else if (rt0 == nil) {
					return nil
				} else {
					return alHead(rt0)
				}
			}()
			rf := xalTypedExpr(nth(2, args), vtF, tsigs, tenv, nil, expB)
			rt := func() any { if ((rt0 == nil) && (!(rf == nil)) && (expectedK == nil)) { return xalTypedExpr(nth(1, args), vtT, tsigs, tenv, nil, alHead(rf)) }; return rt0 }()
			if ((!(rc == nil)) &&
				(!(rt == nil)) &&
				(!(rf == nil)) &&
				alTruthy(xalBoolishP(rc)) &&
				(!(xalKindJoin(alHead(rt), alHead(rf)) == nil))) {
				return alCons(xalKindJoin(alHead(rt), alHead(rf)), alCat("(if _h : ", alTail(rc), " then ", alTail(rt), " else ", alTail(rf), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("progn")) || alEq(hd, alSym("with-arena"))) {
			return xalTypedProgn(args, vt, tsigs, tenv, expectedK)
		} else if alEq(hd, alSym("cond")) {
			return xalTypedCond(args, vt, tsigs, tenv, expectedK)
		} else if (alEq(hd, alSym("case")) && (len_2 >= 2)) {
			return xalTypedCase(alHead(args), alTail(args), vt, tsigs, tenv, expectedK)
		} else if (alEq(hd, alSym("match")) && (len_2 >= 2)) {
			return xalTypedMatch(alHead(args), alTail(args), vt, tsigs, tenv, expectedK)
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
			(len_2 >= 2) &&
			alTruthy(xalProperListP(alHead(args)))) {
			seqP := alEq(hd, alSym("let*"))
			return xalLetOkNil(
				(info(xalTypedLetBinds(alHead(args), vt, tsigs, tenv, seqP, nil, nil, vt)))(),
				func() any {
					pnames := alAt(info, 0)
					vstrs := alAt(info, 1)
					vt2 := alAt(info, 2)
					rbody := xalTypedProgn(alTail(args), vt2, tsigs, tenv, expectedK)
					if (rbody == nil) {
						return nil
					} else if (alTruthy(seqP) || (pnames == nil) || (alTail(pnames) == nil)) {
						return alCons(alHead(rbody), xalTypedLetStarEmit(pnames, vstrs, alTail(rbody)))
					} else {
						return alCons(alHead(rbody), xalEmitParLetTemps(pnames, vstrs, alTail(rbody), 0, nil))
					}
				}(),
			)
		} else if ((!(vmap == nil)) && alHas(vmap, hd)) {
			vi := alGet(vmap, hd)
			tname := alAt(vi, 0)
			vname := alAt(vi, 1)
			ftypes := alAt(vi, 3)
			tps := alAt(vi, 4)
			cname := alCat(xalLeanTypeIdent(tname), ".", xalLeanVariantIdent(vname))
			if (!(len_2 == xalProperListLen(ftypes))) {
				return nil
			} else if (tps == nil) {
				fkinds := xalFieldKindsList(ftypes, smap, dmap, nil)
				return xalLetOkNil(
					(astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
					alCons([]any{alSym("data"), tname, nil}, func() any { if (astrs == nil) { return cname }; return alCat("(", cname, " ", xalJoin(astrs, " "), ")") }()),
				)
			} else {
				expTargs := func() any {
					if (pairp(expectedK) &&
						alTruthy(xalnTagP(expectedK, alSym("data"))) &&
						alEq(alHead(alTail(expectedK)), tname)) {
						return xalKindTargs(expectedK)
					} else {
						return nil
					}
				}()
				if (!(expTargs == nil)) {
					tpEnv := xalMakeTpEnv(tps, expTargs, map[any]any{})
					fkinds := xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, nil)
					return xalLetOkNil(
						(astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
						func() any {
							app := func() any { if (astrs == nil) { return cname }; return alCat(cname, " ", xalJoin(astrs, " ")) }()
							return alCons(expectedK, alCat("(", app, " : ", xalKindLeanType(expectedK), ")"))
						}(),
					)
				} else {
					ir := xalTypedInferCtorArgs(args, ftypes, tps, map[any]any{}, vt, tsigs, tenv, nil)
					if (alHead(ir) == nil) {
						return nil
					} else {
						tpEnv := alHead(alTail(ir))
						astrs := alTail(alTail(ir))
						return xalLetOkNil(
							(tr(xalResolveTargsFromMap(tps, tpEnv, nil)))(),
							func() any {
								rk := []any{alSym("data"), tname, tr}
								app := func() any { if (astrs == nil) { return cname }; return alCat(cname, " ", xalJoin(astrs, " ")) }()
								return alCons(rk, alCat("(", app, " : ", xalKindLeanType(rk), ")"))
							}(),
						)
					}
				}
			}
		} else if ((!(sop == nil)) && alHas(sop, hd)) {
			opinfo := alGet(sop, hd)
			okind := alAt(opinfo, 0)
			sn := alAt(opinfo, 1)
			tps := alAt(opinfo, 4)
			if alEq(okind, alSym("make")) {
				ftypes := alAt(opinfo, 3)
				mkname := alCat(xalLeanTypeIdent(sn), ".mk")
				if (!(len_2 == xalProperListLen(ftypes))) {
					return nil
				} else if (tps == nil) {
					fkinds := xalFieldKindsList(ftypes, smap, dmap, nil)
					return xalLetOkNil(
						(astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
						alCons([]any{alSym("struct"), sn, nil}, func() any { if (astrs == nil) { return mkname }; return alCat("(", mkname, " ", xalJoin(astrs, " "), ")") }()),
					)
				} else {
					expTargs := func() any {
						if (pairp(expectedK) &&
							alTruthy(xalnTagP(expectedK, alSym("struct"))) &&
							alEq(alHead(alTail(expectedK)), sn)) {
							return xalKindTargs(expectedK)
						} else {
							return nil
						}
					}()
					if (!(expTargs == nil)) {
						tpEnv := xalMakeTpEnv(tps, expTargs, map[any]any{})
						fkinds := xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, nil)
						return xalLetOkNil(
							(astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
							func() any {
								app := func() any { if (astrs == nil) { return mkname }; return alCat(mkname, " ", xalJoin(astrs, " ")) }()
								return alCons(expectedK, alCat("(", app, " : ", xalKindLeanType(expectedK), ")"))
							}(),
						)
					} else {
						ir := xalTypedInferCtorArgs(args, ftypes, tps, map[any]any{}, vt, tsigs, tenv, nil)
						if (alHead(ir) == nil) {
							return nil
						} else {
							tpEnv := alHead(alTail(ir))
							astrs := alTail(alTail(ir))
							return xalLetOkNil(
								(tr(xalResolveTargsFromMap(tps, tpEnv, nil)))(),
								func() any {
									rk := []any{alSym("struct"), sn, tr}
									app := func() any { if (astrs == nil) { return mkname }; return alCat(mkname, " ", xalJoin(astrs, " ")) }()
									return alCons(rk, alCat("(", app, " : ", xalKindLeanType(rk), ")"))
								}(),
							)
						}
					}
				}
			} else if (alEq(okind, alSym("get")) && (len_2 == 1)) {
				r0 := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, nil)
				if ((r0 == nil) ||
					(!pairp(xalStripUtd(alHead(r0)))) ||
					(!(alTruthy(xalnTagP(xalStripUtd(alHead(r0)), alSym("struct"))))) ||
					(!(alEq(alHead(alTail(xalStripUtd(alHead(r0)))), sn)))) {
					return nil
				} else {
					tpEnv := xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(alHead(r0))), map[any]any{})
					fk0 := xalFieldTypeKindIn(alAt(opinfo, 3), tpEnv, smap, dmap)
					fk := func() any { if (tps == nil) { return fk0 }; return xalUtdKind(fk0) }()
					return alCons(fk, alCat(alTail(r0), ".", xalLeanIdent(alAt(opinfo, 2))))
				}
			} else if (alEq(okind, alSym("set")) && (len_2 == 2)) {
				r0 := xalTypedExpr(nth(0, args), vt, tsigs, tenv, nil, nil)
				if ((r0 == nil) ||
					(!pairp(xalStripUtd(alHead(r0)))) ||
					(!(alTruthy(xalnTagP(xalStripUtd(alHead(r0)), alSym("struct"))))) ||
					(!(alEq(alHead(alTail(xalStripUtd(alHead(r0)))), sn)))) {
					return nil
				} else {
					tpEnv := xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(alHead(r0))), map[any]any{})
					fk := xalFieldTypeKindIn(alAt(opinfo, 3), tpEnv, smap, dmap)
					r1 := xalTypedExpr(nth(1, args), vt, tsigs, tenv, nil, fk)
					if ((!(r1 == nil)) && alTruthy(xalKindBoundaryOkP(alHead(r1), fk, true))) {
						return alCons(xalStripUtd(alHead(r0)), alCat("{ ", alTail(r0), " with ", xalLeanIdent(alAt(opinfo, 2)), " := ", alTail(r1), " }"))
					} else {
						return nil
					}
				}
			} else {
				return nil
			}
		} else if alHas(tsigs, hd) {
			sig := alGet(tsigs, hd)
			rk := alHead(sig)
			pks := alTail(sig)
			return xalLetOkNil(
				(ra(xalTypedCallArgs(args, pks, vt, tsigs, tenv, nil)))(),
				func() any {
					cname := alCat(xalLeanIdent(hd), "_typed")
					astrs := ra
					return alCons(rk, func() any { if (astrs == nil) { return cname }; return alCat("(", cname, " ", xalJoin(astrs, " "), ")") }())
				}(),
			)
		} else {
			return nil
		}
	}
}

// Contract Prop / Term Translator for <name>_spec theorem emission
// Maps integer arithmetic operators in contract clauses to Lean infix operators or `Int.fdiv`/`Int.fmod`.
func xalContractArithOp(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("+"):
		return "+"
	case alSym("-"):
		return "-"
	case alSym("*"):
		return "*"
	case alSym("/"):
		return "Int.fdiv"
	case alSym("mod"):
		return "Int.fmod"
	default:
		return nil
	}
}

// Runtime `equal` compares maps order-insensitively and floats numerically, but Lean's derived structural `=` does not.
// A typed `equal` may therefore be emitted as `=` only when the compared kind contains no AVal / float / generic
// payload (those compare through aEqual/aValEq in the untyped path instead).
// Checks whether a type expression contains no `AVal`, float, or generic payload so Lean `=` matches runtime `equal`.
func xalTypeAvalfreePWith(ty any, tpset any, smap any, dmap any, depth any) any {
	if (depth <= 0) {
		return nil
	} else if (ty == nil) {
		return nil
	} else if symbolp(ty) {
		if ((!(tpset == nil)) && (!(member(ty, tpset) == nil))) {
			return nil
		} else {
			s := xalUnbangTypeStr(ty)
			if (alEqual(s, "i64") ||
				alEqual(s, "int") ||
				alEqual(s, "fixnum") ||
				alEqual(s, "bool") ||
				alEqual(s, "str") ||
				alEqual(s, "string") ||
				alEqual(s, "i64-vec") ||
				alEqual(s, "i32-vec") ||
				alEqual(s, "u8-vec")) {
				return true
			} else if ((!(smap == nil)) &&
				alHas(smap, ty) &&
				alTruthy(alAt(alGet(smap, ty), 3)) &&
				(alAt(alGet(smap, ty), 4) == nil)) {
				return xalAllAvalfreePWith(alAt(alGet(smap, ty), 2), nil, smap, dmap, alWrap((depth - 1)))
			} else if ((!(dmap == nil)) && alHas(dmap, ty) && (alAt(alGet(dmap, ty), 2) == nil)) {
				return xalDataAvalfreePWith(alAt(alGet(dmap, ty), 1), nil, smap, dmap, alWrap((depth - 1)))
			} else {
				return nil
			}
		}
	} else if (pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty))) {
		hd := alHead(ty)
		targs := alTail(ty)
		tlen := xalProperListLen(alTail(ty))
		hs := xalUnbangTypeStr(alHead(ty))
		if (alEqual(stringDowncase(alStr(hd)), "list") && (tlen == 1)) {
			return xalTypeAvalfreePWith(alHead(targs), tpset, smap, dmap, alWrap((depth - 1)))
		} else if (((alEqual(hs, "vec") || alEqual(hs, "pvec") || alEqual(hs, "?")) && (tlen == 1)) ||
			((alEqual(hs, "map") || alEqual(hs, "pair")) && (tlen == 2)) ||
			((alEqual(hs, "tuple") || alEqual(hs, "values")) && (tlen >= 1))) {
			return nil
		} else if ((!(smap == nil)) &&
			alHas(smap, hd) &&
			alTruthy(alAt(alGet(smap, hd), 3)) &&
			(tlen == xalProperListLen(alAt(alGet(smap, hd), 4)))) {
			return alAnd(
				xalAllAvalfreePWith(
					alAt(alGet(smap, hd), 2),
					alAt(alGet(smap, hd), 4),
					smap,
					dmap,
					alWrap((depth - 1)),
				),
				func() any {
					return xalAllAvalfreePWith(targs, tpset, smap, dmap, alWrap((depth - 1)))
				},
			)
		} else if ((!(dmap == nil)) && alHas(dmap, hd) && (tlen == xalProperListLen(alAt(alGet(dmap, hd), 2)))) {
			return alAnd(
				xalDataAvalfreePWith(
					alAt(alGet(dmap, hd), 1),
					alAt(alGet(dmap, hd), 2),
					smap,
					dmap,
					alWrap((depth - 1)),
				),
				func() any {
					return xalAllAvalfreePWith(targs, tpset, smap, dmap, alWrap((depth - 1)))
				},
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verifies `AVal`/float-freedom across all field types of a struct or variant.
func xalAllAvalfreePWith(ftypes any, tpset any, smap any, dmap any, depth any) any {
	if (ftypes == nil) {
		return true
	} else if alTruthy(xalTypeAvalfreePWith(alHead(ftypes), tpset, smap, dmap, depth)) {
		return xalAllAvalfreePWith(alTail(ftypes), tpset, smap, dmap, depth)
	} else {
		return nil
	}
}

// Verifies `AVal`/float-freedom across all variants of a `data` declaration.
func xalDataAvalfreePWith(vs any, tpset any, smap any, dmap any, depth any) any {
	if (vs == nil) {
		return true
	} else if alTruthy(xalAllAvalfreePWith(alAt(alHead(vs), 2), tpset, smap, dmap, depth)) {
		return xalDataAvalfreePWith(alTail(vs), tpset, smap, dmap, depth)
	} else {
		return nil
	}
}

// Checks that every instantiated type-argument kind in a list is free of `AVal` and floats.
func xalKindListAvalfreeP(ks any, smap any, dmap any) any {
	if (ks == nil) {
		return true
	} else if alTruthy(xalKindAvalfreeP(alHead(ks), smap, dmap)) {
		return xalKindListAvalfreeP(alTail(ks), smap, dmap)
	} else {
		return nil
	}
}

// Determines whether an internal type kind is free of `AVal`/float payloads for sound Lean `=` lowering.
func xalKindAvalfreeP(k any, smap any, dmap any) any {
	if (alEq(k, alSym("int")) ||
		alEq(k, alSym("bool")) ||
		alEq(k, alSym("str")) ||
		alEq(k, alSym("i64vec")) ||
		alEq(k, alSym("i32vec")) ||
		alEq(k, alSym("u8vec"))) {
		return true
	} else if alTruthy(xalListKindP(k)) {
		return xalKindAvalfreeP(alHead(alTail(k)), smap, dmap)
	} else if (pairp(k) && alEq(alHead(k), alSym("struct"))) {
		sn := alHead(alTail(k))
		targs := xalKindTargs(k)
		if ((!(smap == nil)) && alHas(smap, sn)) {
			return alAnd(
				xalAllAvalfreePWith(alAt(alGet(smap, sn), 2), alAt(alGet(smap, sn), 4), smap, dmap, 16),
				func() any {
					return xalKindListAvalfreeP(targs, smap, dmap)
				},
			)
		} else {
			return nil
		}
	} else if (pairp(k) && alEq(alHead(k), alSym("data"))) {
		tn := alHead(alTail(k))
		targs := xalKindTargs(k)
		if ((!(dmap == nil)) && alHas(dmap, tn)) {
			return alAnd(
				xalDataAvalfreePWith(alAt(alGet(dmap, tn), 1), alAt(alGet(dmap, tn), 2), smap, dmap, 16),
				func() any {
					return xalKindListAvalfreeP(targs, smap, dmap)
				},
			)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Checks whether `eq`, `equal` or a numeric comparison is faithfully modelled by Lean's relation on a kind; `equal`
// on lists/structs/ADTs is excluded (unchecked elements and payloads can make it non-reflexive, V-01/V-05).
func xalComparisonKindP(op any, kind any, tenv any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("eq"):
		return alEq(kind, alSym("bool"))
	case alSym("equal"):
		return alAnd(
			(alEq(kind, alSym("int")) ||
				alEq(kind, alSym("str")) ||
				alEq(kind, alSym("bool")) ||
				alEq(kind, alSym("i64vec")) ||
				alEq(kind, alSym("i32vec")) ||
				alEq(kind, alSym("u8vec"))),
			func() any {
				return alAnd(
					xalKindDecidableEqP(kind, xalTenvSmap(tenv), xalTenvDmap(tenv)),
					func() any {
						return xalKindAvalfreeP(kind, xalTenvSmap(tenv), xalTenvDmap(tenv))
					},
				)
			},
		)
	default:
		return alEq(kind, alSym("int"))
	}
}

// Maps Alien comparison and equality operators to Lean `Prop` relation symbols (`≤`, `<`, `≥`, `>`, `=`).
func xalContractCmpPropOp(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("<="):
		return "≤"
	case alSym("fx<="):
		return "≤"
	case alSym("<"):
		return "<"
	case alSym("fx<"):
		return "<"
	case alSym(">="):
		return "≥"
	case alSym("fx>="):
		return "≥"
	case alSym(">"):
		return ">"
	case alSym("fx>"):
		return ">"
	case alSym("="):
		return "="
	case alSym("fx="):
		return "="
	case alSym("eq"):
		return "="
	case alSym("equal"):
		return "="
	default:
		return nil
	}
}

// Translates a list of contract subterms, optionally checking each against an expected kind.
func xalContractTermList(args any, vt any, tsigs any, tenv any, expectedK any, acc any) any {
	if (args == nil) {
		return alCons(true, reverse(acc))
	} else {
		r := xalContractTerm(alHead(args), vt, tsigs, tenv, expectedK)
		if ((r == nil) || ((!(expectedK == nil)) && (!(alEqual(alHead(r), expectedK))))) {
			return alCons(nil, nil)
		} else {
			return xalContractTermList(alTail(args), vt, tsigs, tenv, expectedK, alCons(alTail(r), acc))
		}
	}
}

// Translates int-operator operands inside a contract (same admissibility as xal-int-args-typed).
func xalIntArgsContract(args any, vt any, tsigs any, tenv any, ks any, ss any) any {
	if (args == nil) {
		return alCons(true, alCons(reverse(ks), reverse(ss)))
	} else {
		r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("int"))
		if ((r == nil) || (!(alEq(alHead(r), alSym("int")) || alTruthy(xalUtdIntP(alHead(r)))))) {
			return alCons(nil, nil)
		} else {
			return xalIntArgsContract(alTail(args), vt, tsigs, tenv, alCons(alHead(r), ks), alCons(alTail(r), ss))
		}
	}
}

// Translates function call arguments inside a contract against a typed callee's parameter kinds.
func xalContractCallArgs(args any, paramKinds any, vt any, tsigs any, tenv any, acc any) any {
	if ((args == nil) && (paramKinds == nil)) {
		return alCons(true, reverse(acc))
	} else if ((args == nil) || (paramKinds == nil)) {
		return alCons(nil, nil)
	} else {
		r := xalContractTerm(alHead(args), vt, tsigs, tenv, alHead(paramKinds))
		if ((r == nil) || (!(alTruthy(xalKindBoundaryOkP(alHead(r), alHead(paramKinds), true))))) {
			return alCons(nil, nil)
		} else {
			return xalContractCallArgs(alTail(args), alTail(paramKinds), vt, tsigs, tenv, alCons(alTail(r), acc))
		}
	}
}

// Translates `let`/`let*` bindings inside contracts, handling shadowing of the special `result` postcondition symbol.
func xalContractLetBindsIn(binds any, vt any, tsigs any, tenv any, seqP any, boundSet any, pnames any, vstrs any, vtCur any) any {
	if (binds == nil) {
		return alCons(true, []any{reverse(pnames), reverse(vstrs), vtCur})
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xalProperListLen(b) == 2)) { return xalLetLhsParts(alHead(b)) }; return nil }()
		if (!(lp == nil)) {
			vsym := alAt(lp, 0)
			hasTy := alAt(lp, 1)
			vty := alAt(lp, 2)
			ek := func() any { if (hasTy == nil) { return nil }; return xalTypeKind(vty, xalTenvSmap(tenv), xalTenvDmap(tenv)) }()
			if (alTruthy(hasTy) && (ek == nil)) {
				return alCons(nil, nil)
			} else {
				evVt := func() any { if alTruthy(seqP) { return vtCur }; return vt }()
				r := xalContractTerm(alHead(alTail(b)), evVt, tsigs, tenv, ek)
				if ((r == nil) || ((!(ek == nil)) && (!(alEqual(alHead(r), ek))))) {
					return alCons(nil, nil)
				} else {
					vt1 := xalVtPutVar(vtCur, vsym, alHead(r))
					vt1f := func() any { if (alTruthy(xalnTagP(r, alSym("int"))) && alTruthy(xalFix61ExprP(alHead(alTail(b)), evVt))) { return xalVtMarkFix(vt1, vsym) }; return vt1 }()
					vt1v := xalVtBindI64vecInfoIn(vt1f, vsym, alHead(alTail(b)), evVt, boundSet)
					vt2 := func() any { if alEq(vsym, alSym("result")) { return alPut(vt1v, 8, xalLeanVar(vsym)) }; return vt1v }()
					return xalContractLetBindsIn(
						alTail(binds),
						vt,
						tsigs,
						tenv,
						seqP,
						boundSet,
						alCons(xalLeanVar(vsym), pnames),
						alCons(alTail(r), vstrs),
						vt2,
					)
				}
			}
		} else {
			return alCons(nil, nil)
		}
	}
}

// Evaluates a non-empty sequence of pure contract body expressions, returning the final term and discarding prefixes.
func xalContractPrognTerm(exprs any, vt any, tsigs any, tenv any, expectedK any) any {
	if (exprs == nil) {
		return nil
	} else if (alTail(exprs) == nil) {
		return xalContractTerm(alHead(exprs), vt, tsigs, tenv, expectedK)
	} else {
		r0 := xalContractTerm(alHead(exprs), vt, tsigs, tenv, nil)
		if (r0 == nil) {
			return nil
		} else {
			rr := xalContractPrognTerm(alTail(exprs), vt, tsigs, tenv, expectedK)
			if (rr == nil) {
				return nil
			} else {
				return alCons(alHead(rr), alCat("(let _ := ", alTail(r0), "; ", alTail(rr), ")"))
			}
		}
	}
}

// Evaluates a non-empty sequence of pure contract body expressions, returning the final Prop and discarding prefixes.
func xalContractPrognProp(exprs any, vt any, tsigs any, tenv any) any {
	if (exprs == nil) {
		return nil
	} else if (alTail(exprs) == nil) {
		return xalContractProp(alHead(exprs), vt, tsigs, tenv)
	} else {
		r0 := xalContractTerm(alHead(exprs), vt, tsigs, tenv, nil)
		if (r0 == nil) {
			return nil
		} else {
			pr := xalContractPrognProp(alTail(exprs), vt, tsigs, tenv)
			if (pr == nil) {
				return nil
			} else {
				return alCat("(let _ := ", alTail(r0), "; ", pr, ")")
			}
		}
	}
}

// Wrapper around `xal-contract-let-binds-in` collecting the bound-variable set for parallel `let` blocks.
func xalContractLetBinds(binds any, vt any, tsigs any, tenv any, seqP any, pnames any, vstrs any, vtCur any) any {
	boundSet := func() any { if alTruthy(seqP) { return nil }; return xalCollectLetBoundSet(binds, map[any]any{}) }()
	return xalContractLetBindsIn(binds, vt, tsigs, tenv, seqP, boundSet, pnames, vstrs, vtCur)
}

// Resolves a variable name in contract context, mapping `result` to the theorem's `_xa_result` binding unless shadowed.
func xalContractVar(sym any, vt any) any {
	resultName := alGet(vt, 8)
	if (alEq(sym, alSym("result")) && (!(resultName == nil))) {
		return resultName
	} else {
		return xalLeanVar(sym)
	}
}

// Translates a contract's f32 input using the same direct integer rounding as the runtime model.
func xalContractAsFloat(expr any, vt any, tsigs any, tenv any) any {
	r := xalContractTerm(expr, vt, tsigs, tenv, alSym("float"))
	if (r == nil) {
		return nil
	} else if alTruthy(xalnTagP(r, alSym("float"))) {
		return alTail(r)
	} else if alTruthy(xalnTagP(r, alSym("int"))) {
		return alCat("(aIntToF32Float ", alTail(r), ")")
	} else {
		return nil
	}
}

// Translates literal float-vector element terms inside contracts, rounding each with `aF32Cast`.
func xalContractFloatList(xs any, vt any, tsigs any, tenv any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		s := xalContractAsFloat(alHead(xs), vt, tsigs, tenv)
		if (s == nil) {
			return alCons(nil, nil)
		} else {
			return xalContractFloatList(alTail(xs), vt, tsigs, tenv, alCons(alCat("(aF32Cast ", s, ")"), acc))
		}
	}
}

// Translates literal `i32`/`u8` vector element terms inside contracts with optional width wrapping.
func xalContractIntList(xs any, vt any, tsigs any, tenv any, wrapFn any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		r := xalContractTerm(alHead(xs), vt, tsigs, tenv, alSym("int"))
		if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int")))))) {
			return alCons(nil, nil)
		} else {
			return xalContractIntList(
				alTail(xs),
				vt,
				tsigs,
				tenv,
				wrapFn,
				alCons(func() any { if (wrapFn == nil) { return alTail(r) }; return alCat("(", wrapFn, " ", alTail(r), ")") }(), acc),
			)
		}
	}
}

// Translates an Alien expression inside a contract (`requires`/`ensures`/`decreases`) and taints untrusted bools.
func xalContractTerm(expr any, vt any, tsigs any, tenv any, expectedK any) any {
	return xalTaintResult(expr, tsigs, xalContractTermCore(expr, vt, tsigs, tenv, xalStripUtd(expectedK)))
}

// Core contract term translator lowering arithmetic, vectors, structs, ADTs, and typed calls into Lean terms.
func xalContractTermCore(expr any, vt any, tsigs any, tenv any, expectedK any) any {
	if numberp(expr) {
		return alCons(alSym("int"), xalLeanInt(expr))
	} else if alEq(expr, true) {
		return alCons(alSym("bool"), "true")
	} else if (expr == nil) {
		return alCons(alSym("bool"), "false")
	} else if stringp(expr) {
		return alCons(alSym("str"), xalLeanStr(expr))
	} else if symbolp(expr) {
		k := alGet(vt, expr)
		if (!(k == nil)) {
			return alCons(k, xalContractVar(expr, vt))
		} else {
			vmap := xalTenvVmap(tenv)
			if ((!(vmap == nil)) && alHas(vmap, expr) && (alAt(alGet(vmap, expr), 2) == nil)) {
				vi := alGet(vmap, expr)
				tname := alAt(vi, 0)
				vname := alAt(vi, 1)
				tps := alAt(vi, 4)
				cname := alCat(xalLeanTypeIdent(tname), ".", xalLeanVariantIdent(vname))
				if (tps == nil) {
					return alCons([]any{alSym("data"), tname, nil}, cname)
				} else if (pairp(expectedK) &&
					alTruthy(xalnTagP(expectedK, alSym("data"))) &&
					alEq(alHead(alTail(expectedK)), tname)) {
					return alCons(expectedK, alCat("(", cname, " : ", xalKindLeanType(expectedK), ")"))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	} else if (!pairp(expr)) {
		return nil
	} else if (!symbolp(alHead(expr))) {
		return nil
	} else if (!alTruthy(xalProperListP(expr))) {
		return nil
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		len_2 := xalProperListLen(args)
		aop := xalContractArithOp(hd)
		fxop := xalFxBinIntFn(hd)
		cop := xalContractCmpPropOp(hd)
		vmap := xalTenvVmap(tenv)
		sop := xalTenvSop(tenv)
		smap := xalTenvSmap(tenv)
		dmap := xalTenvDmap(tenv)
		if (!(aop == nil)) {
			if (alEqual(aop, "Int.fdiv") || alEqual(aop, "Int.fmod")) {
				if ((!(len_2 == 2)) || (!(alTruthy(xalDivDivisorSafeP(nth(1, args), vt, nil))))) {
					return nil
				} else {
					return xalLetOkNil(
						(ir(xalIntArgsContract(args, vt, tsigs, tenv, nil, nil)))(),
						alCons(xalIntArithKind(alHead(ir)), xalIntArithTerm(aop, alHead(ir), alTail(ir))),
					)
				}
			} else if (len_2 == 0) {
				if alEqual(aop, "+") {
					return alCons(alSym("int"), "0")
				} else if alEqual(aop, "*") {
					return alCons(alSym("int"), "1")
				} else {
					return nil
				}
			} else if (len_2 == 1) {
				r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("int"))
				if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int"))) || alTruthy(xalUtdIntP(alHead(r)))))) {
					return nil
				} else if alEqual(aop, "-") {
					return alCons(alSym("int"), alCat("(0 - ", alTail(r), ")"))
				} else {
					return r
				}
			} else {
				return xalLetOkNil(
					(ir(xalIntArgsContract(args, vt, tsigs, tenv, nil, nil)))(),
					alCons(xalIntArithKind(alHead(ir)), xalIntArithTerm(aop, alHead(ir), alTail(ir))),
				)
			}
		} else if (!(fxop == nil)) {
			if (!(alTruthy(xalFix61ExprListP(args, vt)))) {
				return nil
			} else if (alEq(hd, alSym("fx-")) && (len_2 == 1)) {
				r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("int"))
				if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int")))))) {
					return nil
				} else {
					return alCons(alSym("int"), alCat("(aFxSubInt 0 ", alTail(r), ")"))
				}
			} else if ((alEq(hd, alSym("fx+")) || alEq(hd, alSym("fx*"))) && (len_2 == 1)) {
				r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("int"))
				if ((r == nil) || (!(alTruthy(xalnTagP(r, alSym("int")))))) {
					return nil
				} else {
					return alCons(alSym("int"), alCat("(aFxWrap ", alTail(r), ")"))
				}
			} else if alTruthy(xalFxDivOpP(hd)) {
				if ((!(len_2 == 2)) || (!(alTruthy(xalDivDivisorSafeP(nth(1, args), vt, true))))) {
					return nil
				} else {
					return xalLetOkNil(
						(rs(xalContractTermList(args, vt, tsigs, tenv, alSym("int"), nil)))(),
						alCons(alSym("int"), xalFoldLeft(fxop, alTail(rs), alHead(rs))),
					)
				}
			} else if alTruthy(func() any { if alTruthy(xalIntBinOnlyOpP(hd)) { return (len_2 == 2) }; return (len_2 >= 2) }()) {
				return xalLetOkNil(
					(rs(xalContractTermList(args, vt, tsigs, tenv, alSym("int"), nil)))(),
					alCons(alSym("int"), xalFoldLeft(fxop, alTail(rs), alHead(rs))),
				)
			} else {
				return nil
			}
		} else if (!(cop == nil)) {
			p := xalContractProp(expr, vt, tsigs, tenv)
			if (p == nil) {
				return nil
			} else {
				return alCons(alSym("bool"), alCat("(decide (", p, "))"))
			}
		} else if (alEq(hd, alSym("and")) || alEq(hd, alSym("or")) || alEq(hd, alSym("not"))) {
			p := xalContractProp(expr, vt, tsigs, tenv)
			ko := func() any { if alEq(hd, alSym("not")) { return alCons(true, []any{alSym("bool")}) }; return xalContractBoolOperands(args, vt, tsigs, tenv, nil) }()
			if ((p == nil) || (alHead(ko) == nil)) {
				return nil
			} else {
				return alCons(func() any { if alEq(hd, alSym("not")) { return alSym("bool") }; return xalAndorKind(hd, alTail(ko)) }(), alCat("(decide (", p, "))"))
			}
		} else if (alEq(hd, alSym("i64-vec-len")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("i64vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i64vec")))) {
				return alCons(alSym("int"), alCat("(aI64VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("i64-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalI64vecSafeP(alSym("i64-vec-make"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("int"))
				r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("int"))) &&
					alTruthy(xalnTagP(r1, alSym("int")))) {
					return alCons(alSym("i64vec"), alCat("(aI64VecMakeTyped ", alTail(r0), " ", alTail(r1), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i64-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalI64vecSafeP(alSym("i64-vec-ref"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("i64vec"))
				r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("i64vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int")))) {
					return alCons(alSym("int"), alCat("(aI64VecRefTyped ", alTail(r0), " ", alTail(r1), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i64-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalI64vecSafeP(alSym("i64-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("i64vec"))
				r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int"))
				r2 := xalContractTerm(nth(2, args), vt, tsigs, tenv, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("i64vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("i64vec"), alCat("(aI64VecSetTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i64-vec-sum")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("i64vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i64vec")))) {
				return alCons(alSym("int"), alCat("(aSumInts ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("f32-vec-len")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("f32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("f32vec")))) {
				return alCons(alSym("int"), alCat("(aF32VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("f32-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-make"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("int"))
				s1 := xalContractAsFloat(nth(1, args), vt, tsigs, tenv)
				if ((!(r0 == nil)) && alTruthy(xalnTagP(r0, alSym("int"))) && (!(s1 == nil))) {
					return alCons(alSym("f32vec"), alCat("(aF32VecMakeTyped ", alTail(r0), " ", s1, ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("f32-vec-from-list")) && (len_2 == 1)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-from-list"), args, vt)))) {
				return nil
			} else {
				return xalLetOkNil(
					lr(xalLiteralListElems(alHead(args)))(fr(xalContractFloatList(lr, vt, tsigs, tenv, nil))),
					alCons(alSym("f32vec"), alCat("[", xalJoin(fr, ", "), "]")),
				)
			}
		} else if (alEq(hd, alSym("f32-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-ref"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("f32vec")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int")),
					alSym("f32vec"),
					alSym("int"),
					alSym("float"),
					"(aF32VecRefTyped ",
				)
			}
		} else if (alEq(hd, alSym("f32-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("f32vec"))
				r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int"))
				s2 := xalContractAsFloat(nth(2, args), vt, tsigs, tenv)
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(s2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("f32vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int")))) {
					return alCons(alSym("f32vec"), alCat("(aF32VecSetTyped ", alTail(r0), " ", alTail(r1), " ", s2, ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("f32-vec-add")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-add"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("f32vec")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("f32vec")),
					alSym("f32vec"),
					alSym("f32vec"),
					alSym("f32vec"),
					"(aF32VecAddTyped ",
				)
			}
		} else if (alEq(hd, alSym("f32-vec-scale")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-scale"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("f32vec"))
				s1 := xalContractAsFloat(nth(1, args), vt, tsigs, tenv)
				if ((!(r0 == nil)) && alTruthy(xalnTagP(r0, alSym("f32vec"))) && (!(s1 == nil))) {
					return alCons(alSym("f32vec"), alCat("(aF32VecScaleTyped ", alTail(r0), " ", s1, ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("f32-vec-dot")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("f32-vec-dot"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("f32vec")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("f32vec")),
					alSym("f32vec"),
					alSym("f32vec"),
					alSym("float"),
					"(aF32VecDotTyped ",
				)
			}
		} else if (alEq(hd, alSym("f32-vec-sum")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("f32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("f32vec")))) {
				return alCons(alSym("float"), alCat("(aF32VecSumTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("i32-vec-len")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("i32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i32vec")))) {
				return alCons(alSym("int"), alCat("(aI32VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("i32-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-make"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("int")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int")),
					alSym("int"),
					alSym("int"),
					alSym("i32vec"),
					"(aI32VecMakeTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-from-list")) && (len_2 == 1)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-from-list"), args, vt)))) {
				return nil
			} else {
				return xalLetOkNil(
					lr(xalLiteralListElems(alHead(args)))(ir(xalContractIntList(lr, vt, tsigs, tenv, "aI32Wrap", nil))),
					alCons(alSym("i32vec"), alCat("[", xalJoin(ir, ", "), "]")),
				)
			}
		} else if (alEq(hd, alSym("i32-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-ref"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("i32vec")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int")),
					alSym("i32vec"),
					alSym("int"),
					alSym("int"),
					"(aI32VecRefTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("i32vec"))
				r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int"))
				r2 := xalContractTerm(nth(2, args), vt, tsigs, tenv, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("i32vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("i32vec"), alCat("(aI32VecSetTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("i32-vec-add")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-add"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("i32vec")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("i32vec")),
					alSym("i32vec"),
					alSym("i32vec"),
					alSym("i32vec"),
					"(aI32VecAddTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-dot")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("i32-vec-dot"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("i32vec")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("i32vec")),
					alSym("i32vec"),
					alSym("i32vec"),
					alSym("int"),
					"(aI32VecDotTyped ",
				)
			}
		} else if (alEq(hd, alSym("i32-vec-sum")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("i32vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("i32vec")))) {
				return alCons(alSym("int"), alCat("(aSumInts ((", alTail(r), ").map aI32Wrap))"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("u8-vec-len")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("u8vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("u8vec")))) {
				return alCons(alSym("int"), alCat("(aU8VecLenTyped ", alTail(r), ")"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("u8-vec-make")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-make"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("int")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int")),
					alSym("int"),
					alSym("int"),
					alSym("u8vec"),
					"(aU8VecMakeTyped ",
				)
			}
		} else if (alEq(hd, alSym("u8-vec-from-list")) && (len_2 == 1)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-from-list"), args, vt)))) {
				return nil
			} else {
				return xalLetOkNil(
					lr(xalLiteralListElems(alHead(args)))(ir(xalContractIntList(lr, vt, tsigs, tenv, "aU8Wrap", nil))),
					alCons(alSym("u8vec"), alCat("[", xalJoin(ir, ", "), "]")),
				)
			}
		} else if (alEq(hd, alSym("u8-vec-ref")) && (len_2 == 2)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-ref"), args, vt)))) {
				return nil
			} else {
				return xalnEmitBinop(
					xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("u8vec")),
					xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int")),
					alSym("u8vec"),
					alSym("int"),
					alSym("int"),
					"(aU8VecRefTyped ",
				)
			}
		} else if (alEq(hd, alSym("u8-vec-set")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-set"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("u8vec"))
				r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int"))
				r2 := xalContractTerm(nth(2, args), vt, tsigs, tenv, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("u8vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("u8vec"), alCat("(aU8VecSetTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("u8-vec-find")) && (len_2 == 3)) {
			if (!(alTruthy(xalVecSafeP(alSym("u8-vec-find"), args, vt)))) {
				return nil
			} else {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, alSym("u8vec"))
				r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, alSym("int"))
				r2 := xalContractTerm(nth(2, args), vt, tsigs, tenv, alSym("int"))
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					(!(r2 == nil)) &&
					alTruthy(xalnTagP(r0, alSym("u8vec"))) &&
					alTruthy(xalnTagP(r1, alSym("int"))) &&
					alTruthy(xalnTagP(r2, alSym("int")))) {
					return alCons(alSym("int"), alCat("(aU8VecFindTyped ", alTail(r0), " ", alTail(r1), " ", alTail(r2), ")"))
				} else {
					return nil
				}
			}
		} else if (alEq(hd, alSym("u8-vec-sum")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, alSym("u8vec"))
			if ((!(r == nil)) && alTruthy(xalnTagP(r, alSym("u8vec")))) {
				return alCons(alSym("int"), alCat("(aSumInts ((", alTail(r), ").map aU8Wrap))"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("null")) && (len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, nil)
			if ((!(r == nil)) && alTruthy(xalListKindP(alHead(r)))) {
				return alCons(alSym("bool"), alCat("(", alTail(r), ").isEmpty"))
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("length")) || alEq(hd, alSym("len")) || alEq(hd, alSym("string-length"))) &&
			(len_2 == 1)) {
			r := xalContractTerm(alHead(args), vt, tsigs, tenv, nil)
			if (r == nil) {
				return nil
			} else if (alTruthy(xalnTagP(r, alSym("str"))) &&
				(alEq(hd, alSym("len")) || alEq(hd, alSym("string-length")))) {
				return alCons(alSym("int"), alCat("(Int.ofNat (", alTail(r), ").utf8ByteSize)"))
			} else if (((alEq(hd, alSym("length")) || alEq(hd, alSym("len"))) && alTruthy(xalListKindP(alHead(r)))) ||
				(alEq(hd, alSym("len")) && alTruthy(xalTypedVecLenKindP(alHead(r))))) {
				return alCons(alSym("int"), alCat("(Int.ofNat (", alTail(r), ").length)"))
			} else {
				return nil
			}
		} else if (alEq(hd, alSym("if")) && (len_2 == 3)) {
			condE := nth(0, args)
			pc := xalContractProp(condE, vt, tsigs, tenv)
			vtT := xalVtAddNzFromPred(condE, vt)
			vtF := xalVtAddNzFromPred([]any{alSym("not"), condE}, vt)
			rt0 := xalContractTerm(nth(1, args), vtT, tsigs, tenv, expectedK)
			expB := func() any {
				if (!(expectedK == nil)) {
					return expectedK
				} else if (rt0 == nil) {
					return nil
				} else {
					return alHead(rt0)
				}
			}()
			rf := xalContractTerm(nth(2, args), vtF, tsigs, tenv, expB)
			rt := func() any { if ((rt0 == nil) && (!(rf == nil)) && (expectedK == nil)) { return xalContractTerm(nth(1, args), vtT, tsigs, tenv, alHead(rf)) }; return rt0 }()
			if ((!(pc == nil)) &&
				(!(rt == nil)) &&
				(!(rf == nil)) &&
				(!(xalKindJoin(alHead(rt), alHead(rf)) == nil))) {
				return alCons(xalKindJoin(alHead(rt), alHead(rf)), alCat("(if _h : ", pc, " then ", alTail(rt), " else ", alTail(rf), ")"))
			} else {
				return nil
			}
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
			(len_2 >= 2) &&
			alTruthy(xalProperListP(alHead(args)))) {
			seqP := alEq(hd, alSym("let*"))
			return xalLetOkNil(
				(info(xalContractLetBinds(alHead(args), vt, tsigs, tenv, seqP, nil, nil, vt)))(),
				func() any {
					pnames := alAt(info, 0)
					vstrs := alAt(info, 1)
					vt2 := alAt(info, 2)
					rbody := xalContractPrognTerm(alTail(args), vt2, tsigs, tenv, expectedK)
					if (rbody == nil) {
						return nil
					} else if (alTruthy(seqP) || (pnames == nil) || (alTail(pnames) == nil)) {
						return alCons(alHead(rbody), xalTypedLetStarEmit(pnames, vstrs, alTail(rbody)))
					} else {
						return alCons(alHead(rbody), xalEmitParLetTemps(pnames, vstrs, alTail(rbody), 0, nil))
					}
				}(),
			)
		} else if ((!(vmap == nil)) && alHas(vmap, hd)) {
			vi := alGet(vmap, hd)
			tname := alAt(vi, 0)
			vname := alAt(vi, 1)
			ftypes := alAt(vi, 3)
			tps := alAt(vi, 4)
			cname := alCat(xalLeanTypeIdent(tname), ".", xalLeanVariantIdent(vname))
			if (!(len_2 == xalProperListLen(ftypes))) {
				return nil
			} else if (tps == nil) {
				fkinds := xalFieldKindsList(ftypes, smap, dmap, nil)
				return xalLetOkNil(
					(astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
					alCons([]any{alSym("data"), tname, nil}, func() any { if (astrs == nil) { return cname }; return alCat("(", cname, " ", xalJoin(astrs, " "), ")") }()),
				)
			} else {
				expTargs := func() any {
					if (pairp(expectedK) &&
						alTruthy(xalnTagP(expectedK, alSym("data"))) &&
						alEq(alHead(alTail(expectedK)), tname)) {
						return xalKindTargs(expectedK)
					} else {
						return nil
					}
				}()
				if (!(expTargs == nil)) {
					tpEnv := xalMakeTpEnv(tps, expTargs, map[any]any{})
					fkinds := xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, nil)
					return xalLetOkNil(
						(astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
						func() any {
							app := func() any { if (astrs == nil) { return cname }; return alCat(cname, " ", xalJoin(astrs, " ")) }()
							return alCons(expectedK, alCat("(", app, " : ", xalKindLeanType(expectedK), ")"))
						}(),
					)
				} else {
					ir := xalContractInferCtorArgs(args, ftypes, tps, map[any]any{}, vt, tsigs, tenv, nil)
					if (alHead(ir) == nil) {
						return nil
					} else {
						tpEnv := alHead(alTail(ir))
						astrs := alTail(alTail(ir))
						return xalLetOkNil(
							(tr(xalResolveTargsFromMap(tps, tpEnv, nil)))(),
							func() any {
								rk := []any{alSym("data"), tname, tr}
								app := func() any { if (astrs == nil) { return cname }; return alCat(cname, " ", xalJoin(astrs, " ")) }()
								return alCons(rk, alCat("(", app, " : ", xalKindLeanType(rk), ")"))
							}(),
						)
					}
				}
			}
		} else if ((!(sop == nil)) && alHas(sop, hd)) {
			opinfo := alGet(sop, hd)
			okind := alAt(opinfo, 0)
			sn := alAt(opinfo, 1)
			tps := alAt(opinfo, 4)
			if alEq(okind, alSym("make")) {
				ftypes := alAt(opinfo, 3)
				mkname := alCat(xalLeanTypeIdent(sn), ".mk")
				if (!(len_2 == xalProperListLen(ftypes))) {
					return nil
				} else if (tps == nil) {
					fkinds := xalFieldKindsList(ftypes, smap, dmap, nil)
					return xalLetOkNil(
						(astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
						alCons([]any{alSym("struct"), sn, nil}, func() any { if (astrs == nil) { return mkname }; return alCat("(", mkname, " ", xalJoin(astrs, " "), ")") }()),
					)
				} else {
					expTargs := func() any {
						if (pairp(expectedK) &&
							alTruthy(xalnTagP(expectedK, alSym("struct"))) &&
							alEq(alHead(alTail(expectedK)), sn)) {
							return xalKindTargs(expectedK)
						} else {
							return nil
						}
					}()
					if (!(expTargs == nil)) {
						tpEnv := xalMakeTpEnv(tps, expTargs, map[any]any{})
						fkinds := xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, nil)
						return xalLetOkNil(
							(astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, nil)))(),
							func() any {
								app := func() any { if (astrs == nil) { return mkname }; return alCat(mkname, " ", xalJoin(astrs, " ")) }()
								return alCons(expectedK, alCat("(", app, " : ", xalKindLeanType(expectedK), ")"))
							}(),
						)
					} else {
						ir := xalContractInferCtorArgs(args, ftypes, tps, map[any]any{}, vt, tsigs, tenv, nil)
						if (alHead(ir) == nil) {
							return nil
						} else {
							tpEnv := alHead(alTail(ir))
							astrs := alTail(alTail(ir))
							return xalLetOkNil(
								(tr(xalResolveTargsFromMap(tps, tpEnv, nil)))(),
								func() any {
									rk := []any{alSym("struct"), sn, tr}
									app := func() any { if (astrs == nil) { return mkname }; return alCat(mkname, " ", xalJoin(astrs, " ")) }()
									return alCons(rk, alCat("(", app, " : ", xalKindLeanType(rk), ")"))
								}(),
							)
						}
					}
				}
			} else if (alEq(okind, alSym("get")) && (len_2 == 1)) {
				r0 := xalContractTerm(alHead(args), vt, tsigs, tenv, nil)
				if ((r0 == nil) ||
					(!pairp(xalStripUtd(alHead(r0)))) ||
					(!(alTruthy(xalnTagP(xalStripUtd(alHead(r0)), alSym("struct"))))) ||
					(!(alEq(alHead(alTail(xalStripUtd(alHead(r0)))), sn)))) {
					return nil
				} else {
					tpEnv := xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(alHead(r0))), map[any]any{})
					fk0 := xalFieldTypeKindIn(alAt(opinfo, 3), tpEnv, smap, dmap)
					fk := func() any { if (tps == nil) { return fk0 }; return xalUtdKind(fk0) }()
					return alCons(fk, alCat(alTail(r0), ".", xalLeanIdent(alAt(opinfo, 2))))
				}
			} else if (alEq(okind, alSym("set")) && (len_2 == 2)) {
				r0 := xalContractTerm(nth(0, args), vt, tsigs, tenv, nil)
				if ((r0 == nil) ||
					(!pairp(xalStripUtd(alHead(r0)))) ||
					(!(alTruthy(xalnTagP(xalStripUtd(alHead(r0)), alSym("struct"))))) ||
					(!(alEq(alHead(alTail(xalStripUtd(alHead(r0)))), sn)))) {
					return nil
				} else {
					tpEnv := xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(alHead(r0))), map[any]any{})
					fk := xalFieldTypeKindIn(alAt(opinfo, 3), tpEnv, smap, dmap)
					r1 := xalContractTerm(nth(1, args), vt, tsigs, tenv, fk)
					if ((!(r1 == nil)) && alTruthy(xalKindBoundaryOkP(alHead(r1), fk, true))) {
						return alCons(xalStripUtd(alHead(r0)), alCat("{ ", alTail(r0), " with ", xalLeanIdent(alAt(opinfo, 2)), " := ", alTail(r1), " }"))
					} else {
						return nil
					}
				}
			} else {
				return nil
			}
		} else if alHas(tsigs, hd) {
			sig := alGet(tsigs, hd)
			rk := alHead(sig)
			pks := alTail(sig)
			return xalLetOkNil(
				(ra(xalContractCallArgs(args, pks, vt, tsigs, tenv, nil)))(),
				func() any {
					cname := alCat(xalLeanIdent(hd), "_typed")
					astrs := ra
					return alCons(rk, func() any { if (astrs == nil) { return cname }; return alCat("(", cname, " ", xalJoin(astrs, " "), ")") }())
				}(),
			)
		} else {
			return nil
		}
	}
}

// Translates a list of contract predicates into Lean `Prop` strings without threading refinements between siblings.
func xalContractPropList(args any, vt any, tsigs any, tenv any, acc any) any {
	if (args == nil) {
		return alCons(true, reverse(acc))
	} else {
		p := xalContractProp(alHead(args), vt, tsigs, tenv)
		if (p == nil) {
			return alCons(nil, nil)
		} else {
			return xalContractPropList(alTail(args), vt, tsigs, tenv, alCons(p, acc))
		}
	}
}

// Translates a conjunction of contract predicates left-to-right, threading earlier facts into `vt` for later conjuncts.
func xalContractPropAndList(args any, vt any, tsigs any, tenv any, acc any) any {
	if (args == nil) {
		return alCons(true, reverse(acc))
	} else {
		p := xalContractProp(alHead(args), vt, tsigs, tenv)
		if (p == nil) {
			return alCons(nil, nil)
		} else {
			return xalContractPropAndList(
				alTail(args),
				xalVtAddNzFromPred(alHead(args), vt),
				tsigs,
				tenv,
				alCons(p, acc),
			)
		}
	}
}

// Emits contract `and` via nested dependent `if _h : ... then ... else False` when later clauses call typed functions.
func xalContractPropAndDep(args any, vt any, tsigs any, tenv any) any {
	if (args == nil) {
		return "True"
	} else if (alTail(args) == nil) {
		return xalContractProp(alHead(args), vt, tsigs, tenv)
	} else {
		p1 := xalContractProp(alHead(args), vt, tsigs, tenv)
		if (p1 == nil) {
			return nil
		} else {
			vt1 := xalVtAddNzFromPred(alHead(args), vt)
			p2 := xalContractPropAndDep(alTail(args), vt1, tsigs, tenv)
			if (p2 == nil) {
				return nil
			} else {
				return alCat("(if _h : ", p1, " then ", p2, " else False)")
			}
		}
	}
}

// Emits contract `or` via nested dependent `if _h : ... then True else ...` so negated earlier clauses refine later calls.
func xalContractPropOrDep(args any, vt any, tsigs any, tenv any) any {
	if (args == nil) {
		return "False"
	} else if (alTail(args) == nil) {
		return xalContractProp(alHead(args), vt, tsigs, tenv)
	} else {
		p1 := xalContractProp(alHead(args), vt, tsigs, tenv)
		if (p1 == nil) {
			return nil
		} else {
			vt1 := xalVtAddNzFromPred([]any{alSym("not"), alHead(args)}, vt)
			p2 := xalContractPropOrDep(alTail(args), vt1, tsigs, tenv)
			if (p2 == nil) {
				return nil
			} else {
				return alCat("(if _h : ", p1, " then True else ", p2, ")")
			}
		}
	}
}

// Translates a boolean contract formula (`requires`/`ensures`) into a Lean 4 `Prop` expression.
func xalContractProp(expr any, vt any, tsigs any, tenv any) any {
	if alEq(expr, true) {
		return "True"
	} else if (expr == nil) {
		return "False"
	} else if symbolp(expr) {
		k := alGet(vt, expr)
		if (alEq(k, alSym("bool")) || alEq(k, alSym("tbool"))) {
			return alCat(xalContractVar(expr, vt), " = true")
		} else {
			return nil
		}
	} else if (!pairp(expr)) {
		return nil
	} else if (!symbolp(alHead(expr))) {
		return nil
	} else if (!alTruthy(xalProperListP(expr))) {
		return nil
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		len_2 := xalProperListLen(args)
		cop := xalContractCmpPropOp(hd)
		if (!(cop == nil)) {
			if ((!(len_2 == 2)) || (alTruthy(xalFxCmpOpP(hd)) && (!(alTruthy(xalFix61ExprListP(args, vt)))))) {
				return nil
			} else {
				r0a := xalContractTerm(nth(0, args), vt, tsigs, tenv, nil)
				r1 := func() any { if (!(r0a == nil)) { return xalContractTerm(nth(1, args), vt, tsigs, tenv, alHead(r0a)) }; return xalContractTerm(nth(1, args), vt, tsigs, tenv, nil) }()
				r0 := func() any { if ((r0a == nil) && (!(r1 == nil))) { return xalContractTerm(nth(0, args), vt, tsigs, tenv, alHead(r1)) }; return r0a }()
				if ((!(r0 == nil)) &&
					(!(r1 == nil)) &&
					alTruthy(func() any {
						if (alEq(hd, alSym("eq")) || alEq(hd, alSym("equal"))) {
							return alAnd(
								alEqual(alHead(r0), alHead(r1)),
								func() any {
									return xalComparisonKindP(hd, alHead(r0), tenv)
								},
							)
						} else {
							return xalIntOperandPairOkP(alHead(r0), alHead(r1), xalFxCmpOpP(hd))
						}
					}())) {
					isFx := xalFxCmpOpP(hd)
					s0 := func() any { if alTruthy(isFx) { return alCat("(aFxWrap ", alTail(r0), ")") }; return alTail(r0) }()
					s1 := func() any { if alTruthy(isFx) { return alCat("(aFxWrap ", alTail(r1), ")") }; return alTail(r1) }()
					return alCat(s0, " ", cop, " ", s1)
				} else {
					return nil
				}
			}
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
			(len_2 >= 2) &&
			alTruthy(xalProperListP(alHead(args)))) {
			seqP := alEq(hd, alSym("let*"))
			return xalLetOkNil(
				(info(xalContractLetBinds(alHead(args), vt, tsigs, tenv, seqP, nil, nil, vt)))(),
				func() any {
					pnames := alAt(info, 0)
					vstrs := alAt(info, 1)
					vt2 := alAt(info, 2)
					pbody := xalContractPrognProp(alTail(args), vt2, tsigs, tenv)
					if (pbody == nil) {
						return nil
					} else if (alTruthy(seqP) || (pnames == nil) || (alTail(pnames) == nil)) {
						return xalTypedLetStarEmit(pnames, vstrs, pbody)
					} else {
						return xalEmitParLetTemps(pnames, vstrs, pbody, 0, nil)
					}
				}(),
			)
		} else if alEq(hd, alSym("and")) {
			if (len_2 == 0) {
				return "True"
			} else if (len_2 == 1) {
				return xalContractProp(alHead(args), vt, tsigs, tenv)
			} else if alTruthy(xalExprHasTsigsCallP(alTail(args), tsigs)) {
				return xalContractPropAndDep(args, vt, tsigs, tenv)
			} else {
				return xalLetOkNil(
					(ps(xalContractPropAndList(args, vt, tsigs, tenv, nil)))(),
					xalFoldInfix("∧", alTail(ps), alHead(ps)),
				)
			}
		} else if alEq(hd, alSym("or")) {
			if (len_2 == 0) {
				return "False"
			} else if (len_2 == 1) {
				return xalContractProp(alHead(args), vt, tsigs, tenv)
			} else if alTruthy(xalExprHasTsigsCallP(alTail(args), tsigs)) {
				return xalContractPropOrDep(args, vt, tsigs, tenv)
			} else {
				return xalLetOkNil(
					(ps(xalContractPropList(args, vt, tsigs, tenv, nil)))(),
					xalFoldInfix("∨", alTail(ps), alHead(ps)),
				)
			}
		} else if alEq(hd, alSym("not")) {
			if (!(len_2 == 1)) {
				return nil
			} else {
				p := xalContractProp(alHead(args), vt, tsigs, tenv)
				if (p == nil) {
					return nil
				} else {
					return alCat("(¬ (", p, "))")
				}
			}
		} else if (alEq(hd, alSym("if")) && (len_2 == 3)) {
			condE := nth(0, args)
			pc := xalContractProp(condE, vt, tsigs, tenv)
			vtT := xalVtAddNzFromPred(condE, vt)
			vtF := xalVtAddNzFromPred([]any{alSym("not"), condE}, vt)
			pt := xalContractProp(nth(1, args), vtT, tsigs, tenv)
			pf := xalContractProp(nth(2, args), vtF, tsigs, tenv)
			if ((!(pc == nil)) && (!(pt == nil)) && (!(pf == nil))) {
				return alCat("(if _h : ", pc, " then ", pt, " else ", pf, ")")
			} else {
				return nil
			}
		} else {
			rt := xalContractTerm(expr, vt, tsigs, tenv, alSym("bool"))
			if alTruthy(xalBoolishP(rt)) {
				return alCat(alTail(rt), " = true")
			} else {
				return nil
			}
		}
	}
}

// Emits `(_h_reqN : Prop)` hypothesis binders for a `<name>_spec` theorem while threading preconditions into `vt`.
func xalContractReqParams(reqs any, idx any, vt any, tsigs any, tenv any, acc any) any {
	if (reqs == nil) {
		return alCons(true, reverse(acc))
	} else {
		p := xalContractProp(alHead(reqs), vt, tsigs, tenv)
		if (p == nil) {
			return alCons(nil, nil)
		} else {
			return xalContractReqParams(
				alTail(reqs),
				alWrap((idx + 1)),
				xalVtAddNzFromPred(alHead(reqs), vt),
				tsigs,
				tenv,
				alCons(alCat("(_h_req", alStr(idx), " : ", p, ")"), acc),
			)
		}
	}
}

// Emits auto-discharged `(_h_reqN : Prop := by ...)` precondition binders on recursive/contracted `_typed` functions.
func xalRecReqBinders(reqs any, idx any, vt any, tsigs any, tenv any, acc any) any {
	if (reqs == nil) {
		return alCons(true, reverse(acc))
	} else {
		p := xalContractProp(alHead(reqs), vt, tsigs, tenv)
		if (p == nil) {
			return alCons(nil, nil)
		} else {
			return xalRecReqBinders(
				alTail(reqs),
				alWrap((idx + 1)),
				xalVtAddNzFromPred(alHead(reqs), vt),
				tsigs,
				tenv,
				alCons(alCat("(_h_req", alStr(idx), " : ", p, " := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega))"), acc),
			)
		}
	}
}

// Generates the ordered list of `_h_req0`, `_h_req1`, ... hypothesis names passed to a `_typed` call in its spec theorem.
func xalRecReqNames(reqs any, idx any, acc any) any {
	if (reqs == nil) {
		return reverse(acc)
	} else {
		return xalRecReqNames(alTail(reqs), alWrap((idx + 1)), alCons(alCat("_h_req", alStr(idx)), acc))
	}
}

// Formats encoded Lean parameter variable names separated by spaces for function application.
func xalFmtParamNames(params any, acc any) any {
	if (params == nil) {
		return xalJoin(reverse(acc), " ")
	} else {
		return xalFmtParamNames(alTail(params), alCons(xalLeanVar(alHead(params)), acc))
	}
}

// Iteratively checks whether any expression in a worklist mentions a target symbol (e.g. `result` in `ensures`).
func xalExprMentionsSymWork(work any, target any) any {
	if (work == nil) {
		return nil
	} else {
		cur := alHead(work)
		rem := alTail(work)
		if symbolp(cur) {
			if alEq(cur, target) {
				return true
			} else {
				return xalExprMentionsSymWork(rem, target)
			}
		} else if pairp(cur) {
			return xalExprMentionsSymWork(alCons(alHead(cur), alCons(alTail(cur), rem)), target)
		} else {
			return xalExprMentionsSymWork(rem, target)
		}
	}
}

// Collects transitive non-recursive `_typed` callees so non-recursive spec theorems can unfold them via `dsimp only`.
func xalCollectTypedCalleesLoop(work any, cg any, nf any, tsigs any, visited any, acc any) any {
	if (work == nil) {
		return reverse(acc)
	} else {
		cur := alHead(work)
		rem := alTail(work)
		if alHas(visited, cur) {
			return xalCollectTypedCalleesLoop(rem, cg, nf, tsigs, visited, acc)
		} else {
			visited1 := alPut(visited, cur, true)
			callees := alGet(cg, cur)
			work1 := xalAppendFast(callees, rem)
			acc1 := func() any { if (alHas(tsigs, cur) && (!(alHas(nf, cur)))) { return alCons(alCat(xalLeanIdent(cur), "_typed"), acc) }; return acc }()
			return xalCollectTypedCalleesLoop(work1, cg, nf, tsigs, visited1, acc1)
		}
	}
}

// Emits a Lean `<name>_spec` theorem (plus `#print axioms`) proving a function's `ensures` contract under its `requires`.
func xalTryEmitSpecTheorem(lname any, nm any, params any, pkinds any, reqs any, ens any, retK any, vt0 any, tsigs any, tenv any, cg any, nf any, isRec any, hasReqs any) any {
	if (ens == nil) {
		return ""
	} else {
		rparams := xalContractReqParams(reqs, 0, vt0, tsigs, tenv, nil)
		if (alHead(rparams) == nil) {
			return ""
		} else {
			resBinder := "__xal_result"
			letBinder := func() any { if alTruthy(xalExprMentionsSymWork(ens, alSym("result"))) { return resBinder }; return "_" }()
			vtReq := xalVtAddNzFromPreds(reqs, vt0)
			vtEns := alPut(xalVtPutVar(vtReq, alSym("result"), retK), 8, resBinder)
			epRes := xalContractPropList(ens, vtEns, tsigs, tenv, nil)
			if (alHead(epRes) == nil) {
				return ""
			} else {
				eprops := alTail(epRes)
				ensProp := func() any { if (alTail(eprops) == nil) { return alHead(eprops) }; return xalFoldInfix("∧", alTail(eprops), alHead(eprops)) }()
				tpstr := xalFmtTypedParamsLoop(params, pkinds, nil)
				rstrs := alTail(rparams)
				allBinders := func() any {
					if (rstrs == nil) {
						return tpstr
					} else if (alLen(tpstr) == 0) {
						return xalJoin(rstrs, " ")
					} else {
						return alCat(tpstr, " ", xalJoin(rstrs, " "))
					}
				}()
				pnames := xalFmtParamNames(params, nil)
				rnames := func() any { if alTruthy(hasReqs) { return xalJoin(xalRecReqNames(reqs, 0, nil), " ") }; return "" }()
				callArgs := func() any {
					if ((alLen(pnames) == 0) && (alLen(rnames) == 0)) {
						return ""
					} else if (alLen(pnames) == 0) {
						return rnames
					} else if (alLen(rnames) == 0) {
						return pnames
					} else {
						return alCat(pnames, " ", rnames)
					}
				}()
				callRhs := func() any { if (alLen(callArgs) == 0) { return alCat(lname, "_typed") }; return alCat(lname, "_typed ", callArgs) }()
				sigBinders := func() any { if (alLen(allBinders) == 0) { return "" }; return alCat(" ", allBinders) }()
				unfoldCallees := func() any {
					if (alTruthy(isRec) || (cg == nil)) {
						return []any{alCat(lname, "_typed")}
					} else {
						cExtra := xalCollectCallsLoop(xalAppendFast(reqs, ens), tsigs, nil)
						return xalCollectTypedCalleesLoop(
							xalAppendFast(alGet(cg, nm), cExtra),
							cg,
							nf,
							tsigs,
							alPut(map[any]any{}, nm, true),
							[]any{alCat(lname, "_typed")},
						)
					}
				}()
				proofTac := func() any { if alTruthy(isRec) { return alCat("  fun_induction ", callRhs, " <;> (try simp_all +zetaDelta) <;>\n", "    repeat (first | rfl | (split <;> try dsimp only) | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all +zetaDelta | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n") }; return alCat("  dsimp only [", xalJoin(unfoldCallees, ", "), "]; repeat (first | rfl | (split <;> try dsimp only) | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n") }()
				return alCat("set_option linter.unusedSimpArgs false in\n", "theorem ", lname, "_spec", sigBinders, " :\n", "    let ", letBinder, " := ", callRhs, "\n", "    ", ensProp, " := by\n", proofTac, "#print axioms ", lname, "_spec\n\n")
			}
		}
	}
}

// Translates a single `decreases` expression into a Lean well-founded termination measure (`.toNat` or `sizeOf`).
func xalDecAtom(expr any, vt any, tsigs any, tenv any) any {
	r := xalTypedExpr(expr, vt, tsigs, tenv, nil, nil)
	if (r == nil) {
		return nil
	} else {
		k := alHead(r)
		s := alTail(r)
		if alEq(k, alSym("int")) {
			if numberp(expr) {
				return alCat("Int.toNat ", s)
			} else {
				return alCat(s, ".toNat")
			}
		} else if (alEq(k, alSym("i64vec")) ||
			alEq(k, alSym("i32vec")) ||
			alEq(k, alSym("u8vec")) ||
			alEq(k, alSym("f32vec")) ||
			alEq(k, alSym("f64vec")) ||
			alTruthy(xalListKindP(k)) ||
			(pairp(k) && alTruthy(xalnTagP(k, alSym("data"))))) {
			return alCat("sizeOf ", s)
		} else {
			return nil
		}
	}
}

// `(>= m 0)` obligations for every int-kinded `decreases` measure (list/vector/ADT sizes are never negative).
func xalDecNonnegObligations(decs any, vt any, tsigs any, tenv any, acc any) any {
	if (decs == nil) {
		return reverse(acc)
	} else {
		r := xalTypedExpr(alHead(decs), vt, tsigs, tenv, nil, nil)
		return xalDecNonnegObligations(
			alTail(decs),
			vt,
			tsigs,
			tenv,
			func() any { if ((!(r == nil)) && alEq(alHead(r), alSym("int"))) { return alCons([]any{alSym(">="), alHead(decs), 0}, acc) }; return acc }(),
		)
	}
}

// Translates all expressions in a `(decreases ...)` clause into Lean termination measure components.
func xalDecList(decs any, vt any, tsigs any, tenv any, acc any) any {
	if (decs == nil) {
		return alCons(true, reverse(acc))
	} else {
		a := xalDecAtom(alHead(decs), vt, tsigs, tenv)
		if (a == nil) {
			return alCons(nil, nil)
		} else {
			return xalDecList(alTail(decs), vt, tsigs, tenv, alCons(a, acc))
		}
	}
}

// Emits Lean `termination_by` and `decreasing_by` clauses from a function's `decreases` measure expressions.
func xalEmitTerminationBy(decs any, vt any, tsigs any, tenv any) any {
	return xalLetOkNil(
		(ms(xalDecList(decs, vt, tsigs, tenv, nil)))(),
		func() any {
			if (ms == nil) {
				return nil
			} else {
				meas := func() any { if (alTail(ms) == nil) { return alHead(ms) }; return alCat("(", xalJoin(ms, ", "), ")") }()
				return alCat("\ntermination_by ", meas, "\ndecreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)")
			}
		}(),
	)
}

// Checks whether any parameter has an inductive `data` type, enabling structural recursion without `decreases`.
func xalHasDataParamP(pkinds any) any {
	if (pkinds == nil) {
		return nil
	} else {
		k := alHead(pkinds)
		if (pairp(k) && alTruthy(xalnTagP(k, alSym("data")))) {
			return true
		} else {
			return xalHasDataParamP(alTail(pkinds))
		}
	}
}

// Removes a list of shadowed type-parameter symbols from a struct/data declaration map.
func xalMapDelSyms(m any, syms any) any {
	if ((syms == nil) || (m == nil)) {
		return m
	} else {
		return xalMapDelSyms(
			func() any { if alHas(m, alHead(syms)) { return alDel(m, alHead(syms)) }; return m }(),
			alTail(syms),
		)
	}
}

// Emits a native `<name>_typed` companion (and optional `<name>_spec` theorem); fails closed if a contracted fn cannot lower.
func xalTryEmitTypedDefun(d any, tsigs any, tenv any, cg any, nf any, isRec any, inMutual any) any {
	nm := alAt(d, 0)
	lname := xalLeanIdent(nm)
	params := alAt(d, 1)
	body := alAt(d, 2)
	ptypes := alAt(d, 3)
	retTy := alAt(d, 4)
	reqs := alAt(d, 6)
	ens := alAt(d, 7)
	decs := alAt(d, 8)
	fnTparams := alAt(d, 12)
	hasEns := (!(ens == nil))
	hasContract := alOr(
		(!(reqs == nil)),
		func() any {
			return alOr(hasEns, func() any { return (!(decs == nil)) })
		},
	)
	failMsg := alCat("Lean verify error: cannot extract contract for ", alStr(nm))
	smap := xalMapDelSyms(xalTenvSmap(tenv), fnTparams)
	dmap := xalMapDelSyms(xalTenvDmap(tenv), fnTparams)
	tenv1 := func() any { if (fnTparams == nil) { return tenv }; return []any{smap, dmap, xalTenvVmap(tenv), xalTenvSop(tenv)} }()
	retK := func() any { if ((!(fnTparams == nil)) && (!alTruthy(hasContract))) { return nil }; return xalTypeKind(retTy, smap, dmap) }()
	if ((retK == nil) || (body == nil) || (alTruthy(isRec) && alTruthy(inMutual))) {
		if alTruthy(hasContract) {
			return []any{nil, failMsg, tsigs}
		} else {
			return []any{true, "", tsigs}
		}
	} else {
		pksRes := xalTypedParamKinds(ptypes, smap, dmap, nil)
		if (alHead(pksRes) == nil) {
			if alTruthy(hasContract) {
				return []any{nil, failMsg, tsigs}
			} else {
				return []any{true, "", tsigs}
			}
		} else {
			pkinds := alTail(pksRes)
			recOk := alOr(
				(!alTruthy(isRec)),
				func() any {
					return alOr((!(decs == nil)), func() any { return xalHasDataParamP(pkinds) })
				},
			)
			if (!alTruthy(recOk)) {
				if alTruthy(hasContract) {
					return []any{nil, failMsg, tsigs}
				} else {
					return []any{true, "", tsigs}
				}
			} else {
				allowBig := alAnd(pairp(retK), func() any { return xalnTagP(retK, alSym("struct")) })
				vt0 := xalTypedBindVars(params, pkinds, map[any]any{}, allowBig)
				hasReqs := (!(reqs == nil))
				rrRes := func() any { if alTruthy(hasReqs) { return xalRecReqBinders(reqs, 0, vt0, tsigs, tenv1, nil) }; return alCons(true, nil) }()
				if (alHead(rrRes) == nil) {
					if alTruthy(hasContract) {
						return []any{nil, failMsg, tsigs}
					} else {
						return []any{true, "", tsigs}
					}
				} else {
					vt := xalVtAddNzFromPreds(reqs, vt0)
					tsigsBody := alPut(tsigs, nm, alCons(retK, pkinds))
					bres := xalTypedProgn(body, vt, tsigsBody, tenv1, retK)
					if ((bres == nil) || (!(alTruthy(xalKindBoundaryOkP(alHead(bres), retK, nil))))) {
						if alTruthy(hasContract) {
							return []any{nil, failMsg, tsigs}
						} else {
							return []any{true, "", tsigs}
						}
					} else {
						measure := func() any { if (decs == nil) { return "" }; return xalEmitTerminationBy(decs, vt, tsigsBody, tenv1) }()
						termStr := func() any { if alTruthy(isRec) { return measure }; return "" }()
						if (measure == nil) {
							if alTruthy(hasContract) {
								return []any{nil, failMsg, tsigs}
							} else {
								return []any{true, "", tsigs}
							}
						} else {
							tpstr := xalFmtTypedParamsLoop(params, pkinds, nil)
							rrstrs := alTail(rrRes)
							allPstr := func() any {
								if (rrstrs == nil) {
									return tpstr
								} else if (alLen(tpstr) == 0) {
									return xalJoin(rrstrs, " ")
								} else {
									return alCat(tpstr, " ", xalJoin(rrstrs, " "))
								}
							}()
							rstr := xalKindLeanType(retK)
							emitBody := alTail(bres)
							tdef := func() any { if (alLen(allPstr) == 0) { return alCat("def ", lname, "_typed : ", rstr, " :=\n  ", emitBody, termStr, "\n\n") }; return alCat("def ", lname, "_typed ", allPstr, " : ", rstr, " :=\n  ", emitBody, termStr, "\n\n") }()
							mens := xalDecNonnegObligations(decs, vt0, tsigsBody, tenv1, nil)
							specEns := xalAppendFast(ens, mens)
							specThm := xalTryEmitSpecTheorem(
								lname,
								nm,
								params,
								pkinds,
								reqs,
								specEns,
								retK,
								vt0,
								tsigsBody,
								tenv1,
								cg,
								nf,
								isRec,
								hasReqs,
							)
							if ((!(specEns == nil)) && (alLen(specThm) == 0)) {
								return []any{nil, failMsg, tsigs}
							} else {
								return []any{true, alCat(tdef, specThm), tsigsBody}
							}
						}
					}
				}
			}
		}
	}
}

// Attaches (or clears) a declaration's generic type-parameter list in `tenv` so only in-scope type params skip guards.
func xalTenvWithTparams(tenv any, tps any) any {
	if (tenv == nil) {
		return nil
	} else {
		return []any{alAt(tenv, 0), alAt(tenv, 1), alAt(tenv, 2), alAt(tenv, 3), tps}
	}
}

// Emits a non-recursive `AVal` function (with AOT-faithful guards) plus optional `_int`, `_typed`, and `_spec` companions.
func xalEmitNonfuelDefun(d any, nf any, tsigs any, tenv any, cg any) any {
	tres := xalTryEmitTypedDefun(d, tsigs, tenv, cg, nf, nil, nil)
	if (alAt(tres, 0) == nil) {
		return tres
	} else {
		nm := alAt(d, 0)
		lname := xalLeanIdent(nm)
		params := alAt(d, 1)
		body := alAt(d, 2)
		smap := xalTenvSmap(tenv)
		dmap := xalTenvDmap(tenv)
		tenvFn := xalTenvWithTparams(tenv, alAt(d, 12))
		doc := xalEmitDefunDoc(d, smap, dmap)
		pstr := xalFmtParamsLoop(params, "AVal", nil)
		bstr := xalFnI64Guard(d, xalEmitProgn(body, nf, nil, tenvFn, params), tenvFn)
		head := alCat(doc, func() any { if (alLen(pstr) == 0) { return alCat("def ", lname, " : AVal :=\n  ", bstr, "\n\n") }; return alCat("def ", lname, " ", pstr, " : AVal :=\n  ", bstr, "\n\n") }())
		ihead := func() any {
			if alTruthy(xalDefunPureIntP(d)) {
				ipstr := xalFmtParamsLoop(params, "Int", nil)
				ibstr := xalEmitIntExpr(alHead(body))
				if (alLen(ipstr) == 0) {
					return alCat("def ", lname, "_int : Int :=\n  ", ibstr, "\n\n")
				} else {
					return alCat("def ", lname, "_int ", ipstr, " : Int :=\n  ", ibstr, "\n\n")
				}
			} else {
				return ""
			}
		}()
		return []any{true, alCat(head, ihead, alAt(tres, 1)), alAt(tres, 2)}
	}
}

// Emits a fuel-indexed recursive `AVal` function matching `fuel` (`0 => AVal.nil | fuel + 1 => ...`) for a `mutual` block.
func xalEmitMutualDefun(d any, nf any, tenv any) any {
	nm := alAt(d, 0)
	lname := xalLeanIdent(nm)
	params := alAt(d, 1)
	body := alAt(d, 2)
	smap := xalTenvSmap(tenv)
	dmap := xalTenvDmap(tenv)
	tenvFn := xalTenvWithTparams(tenv, alAt(d, 12))
	doc := xalEmitDefunDoc(d, smap, dmap)
	pstr := xalFmtParamsLoop(params, "AVal", nil)
	bstr := xalFnI64Guard(d, xalEmitProgn(body, nf, nil, tenvFn, params), tenvFn)
	sig := func() any { if (alLen(pstr) == 0) { return "(fuel : Nat)" }; return alCat("(fuel : Nat) ", pstr) }()
	return alCat(doc, "def ", lname, " ", sig, " : AVal :=\n", "  match fuel with\n", "  | 0 => AVal.nil\n", "  | fuel + 1 =>\n", "    ", bstr, "\n\n")
}

// Emits a non-cyclic `AVal` wrapper function that forwards `(fuel : Nat)` to recursive callees without decrementing it.
func xalEmitWrapperDefun(d any, nf any, tenv any) any {
	nm := alAt(d, 0)
	lname := xalLeanIdent(nm)
	params := alAt(d, 1)
	body := alAt(d, 2)
	smap := xalTenvSmap(tenv)
	dmap := xalTenvDmap(tenv)
	tenvFn := xalTenvWithTparams(tenv, alAt(d, 12))
	doc := xalEmitDefunDoc(d, smap, dmap)
	pstr := xalFmtParamsLoop(params, "AVal", nil)
	bstr := xalFnI64Guard(d, xalEmitProgn(body, nf, nil, tenvFn, params), tenvFn)
	sig := func() any { if (alLen(pstr) == 0) { return "(fuel : Nat)" }; return alCat("(fuel : Nat) ", pstr) }()
	return alCat(doc, "def ", lname, " ", sig, " : AVal :=\n  ", bstr, "\n\n")
}

// Emit one non-fuel Lean definition inside a scratch arena and return its Lean text plus any newly registered typed signature entry.
func xalEmitNonfuelDefunArena(d any, nf any, tsigs any, tenv any, cg any) any {
	// with-arena
	res := xalEmitNonfuelDefun(d, nf, tsigs, tenv, cg)
	if (alAt(res, 0) == nil) {
		return []any{nil, alAt(res, 1), nil}
	} else {
		nm := alAt(d, 0)
		ts2 := alAt(res, 2)
		sig := func() any { if ((!(alEq(ts2, tsigs))) && alHas(ts2, nm)) { return alCons(nm, alGet(ts2, nm)) }; return nil }()
		return []any{true, alAt(res, 1), sig}
	}
}

// Emits all acyclic non-fuel definitions in topological order while accumulating typed signatures in `tsigs`.
func xalEmitNonfuelDefunsLoop(defuns any, nf any, tsigs any, tenv any, cg any, acc any) any {
	if (defuns == nil) {
		return []any{true, bytesConcat(reverse(acc)), tsigs}
	} else {
		res := xalEmitNonfuelDefunArena(alHead(defuns), nf, tsigs, tenv, cg)
		if (alAt(res, 0) == nil) {
			return []any{nil, alAt(res, 1), tsigs}
		} else {
			sig := alAt(res, 2)
			tsigs2 := func() any { if (sig == nil) { return tsigs }; return alPut(tsigs, alHead(sig), alTail(sig)) }()
			return xalEmitNonfuelDefunsLoop(alTail(defuns), nf, tsigs2, tenv, cg, alCons(alAt(res, 1), acc))
		}
	}
}

// Emits either a mutual-block (`kind=2`) or wrapper-block list of fuel-indexed `AVal` functions.
func xalEmitDefunsLoop(defuns any, kind any, nf any, tenv any, acc any) any {
	if (defuns == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := func() any {
			// with-arena
			__xar_case_k := kind
			switch __xar_case_k {
			case 2:
				return xalEmitMutualDefun(alHead(defuns), nf, tenv)
			default:
				return xalEmitWrapperDefun(alHead(defuns), nf, tenv)
			}
		}()
		return xalEmitDefunsLoop(alTail(defuns), kind, nf, tenv, alCons(s, acc))
	}
}

// Attempt typed Lean emission for a recursive or mutual function inside a scratch arena, returning its Lean text and newly registered signature if accepted.
func xalEmitRecTypedArena(d any, cyc any, cg any, nf any, tsigs any, tenv any) any {
	// with-arena
	nm := alAt(d, 0)
	isRec := alHas(cyc, nm)
	inMut := alEq(alGet(cyc, nm), alSym("mutual"))
	res := xalTryEmitTypedDefun(d, tsigs, tenv, cg, nf, isRec, inMut)
	if (alAt(res, 0) == nil) {
		return []any{nil, alAt(res, 1), nil}
	} else {
		ts2 := alAt(res, 2)
		sig := func() any { if ((!(alEq(ts2, tsigs))) && alHas(ts2, nm)) { return alCons(nm, alGet(ts2, nm)) }; return nil }()
		return []any{true, alAt(res, 1), sig}
	}
}

// Attempts to emit native `_typed` companions and `_spec` theorems for fuel-indexed functions (via `decreases` or structural ADT).
func xalEmitRecTypedLoop(defuns any, cyc any, cg any, nf any, tsigs any, tenv any, acc any) any {
	if (defuns == nil) {
		return []any{true, bytesConcat(reverse(acc)), tsigs}
	} else {
		res := xalEmitRecTypedArena(alHead(defuns), cyc, cg, nf, tsigs, tenv)
		if (alAt(res, 0) == nil) {
			return []any{nil, alAt(res, 1), tsigs}
		} else {
			sig := alAt(res, 2)
			tsigs2 := func() any { if (sig == nil) { return tsigs }; return alPut(tsigs, alHead(sig), alTail(sig)) }()
			return xalEmitRecTypedLoop(alTail(defuns), cyc, cg, nf, tsigs2, tenv, alCons(alAt(res, 1), acc))
		}
	}
}

// Law / verify-theorem emission
// Checks whether both sides of a `law`/`verify-theorem` stay within pure-Int arithmetic to select `Int` vs `AVal` binders.
func xalLawIsIntP(vars any, lhs any, rhs any) any {
	return alAnd(xalPureIntExprP(lhs, vars), func() any { return xalPureIntExprP(rhs, vars) })
}

// Collects transitive non-fuel user-defined function names called by a law so Lean's `simp` can unfold them safely.
func xalLawCalleesBfs(work any, cg any, nf any, seen any, acc any) any {
	if (work == nil) {
		return reverse(acc)
	} else {
		fn := alHead(work)
		rem := alTail(work)
		if (alHas(seen, fn) || alHas(nf, fn)) {
			return xalLawCalleesBfs(rem, cg, nf, seen, acc)
		} else {
			next := alGet(cg, fn)
			return xalLawCalleesBfs(
				xalRevAppend(next, rem),
				cg,
				nf,
				alPut(seen, fn, true),
				alCons(xalLeanIdent(fn), acc),
			)
		}
	}
}

// Emits a `theorem law_<name>` equality proof (with `#print axioms`) over either unboxed `Int` or `AVal` parameters.
func xalEmitLaw(form any, nf any, defMap any, cg any, tenv any) any {
	lname := xalLeanIdent(nth(1, form))
	vars := nth(2, form)
	lhs := nth(3, form)
	rhs := nth(4, form)
	isInt := alAnd(
		xalProperListP(vars),
		func() any {
			return alAnd(xalAllSymbolsP(vars), func() any { return xalLawIsIntP(vars, lhs, rhs) })
		},
	)
	if alTruthy(isInt) {
		pstr := xalFmtParamsLoop(vars, "Int", nil)
		lstr := xalEmitExpr(lhs, nf, vars, tenv, vars)
		rstr := xalEmitExpr(rhs, nf, vars, tenv, vars)
		return alCat("set_option linter.unusedSimpArgs false in\n", "theorem law_", lname, " ", pstr, " :\n", "    ", lstr, " = ", rstr, " := by\n", "  first\n", "  | simp [Int.mul_add, Int.add_mul, Int.add_assoc, Int.add_comm, Int.mul_comm, Int.mul_assoc]\n", "  | (simp; omega)\n", "#print axioms law_", lname, "\n\n")
	} else {
		pstr := xalFmtParamsLoop(vars, "AVal", nil)
		lstr := xalEmitExpr(lhs, nf, nil, tenv, vars)
		rstr := xalEmitExpr(rhs, nf, nil, tenv, vars)
		direct := xalCollectCallsLoop([]any{lhs, rhs}, defMap, nil)
		unfolds := func() any { if (direct == nil) { return nil }; return xalLawCalleesBfs(direct, cg, nf, map[any]any{}, nil) }()
		if (unfolds == nil) {
			return alCat("theorem law_", lname, " ", pstr, " :\n", "    ", lstr, " = ", rstr, " := by\n", "  simp\n", "#print axioms law_", lname, "\n\n")
		} else {
			return alCat("set_option linter.unusedSimpArgs false in\n", "theorem law_", lname, " ", pstr, " :\n", "    ", lstr, " = ", rstr, " := by\n", "  simp [", xalJoin(unfolds, ", "), "]\n", "#print axioms law_", lname, "\n\n")
		}
	}
}

// Emits Lean theorem blocks for all collected `law`, `bidi-law`, and `verify-theorem` declarations.
func xalEmitLawsLoop(laws any, nf any, defMap any, cg any, tenv any, acc any) any {
	if (laws == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalEmitLawsLoop(
			alTail(laws),
			nf,
			defMap,
			cg,
			tenv,
			alCons(xalEmitLaw(alHead(laws), nf, defMap, cg, tenv), acc),
		)
	}
}

// Partitions functions into non-fuel, mutual-fuel, and wrapper-fuel buckets for Lean emission ordering.
func xalSplitDefunsLoop(defuns any, nf any, mut any, nonf any, mutf any, wrapf any) (any, any, any) {
	if (defuns == nil) {
		return reverse(nonf), reverse(mutf), reverse(wrapf)
	} else {
		d := alHead(defuns)
		nm := alAt(d, 0)
		if (!(alHas(nf, nm))) {
			return xalSplitDefunsLoop(alTail(defuns), nf, mut, alCons(d, nonf), mutf, wrapf)
		} else if alHas(mut, nm) {
			return xalSplitDefunsLoop(alTail(defuns), nf, mut, nonf, alCons(d, mutf), wrapf)
		} else {
			return xalSplitDefunsLoop(alTail(defuns), nf, mut, nonf, mutf, alCons(d, wrapf))
		}
	}
}

// F6 Audit Validation: Duplicate Match Pattern Vars & Post-Sanitization Identifier Collisions
// Validates each arm of an `(or ...)` pattern independently against outer pattern variables for duplicates.
func xalCheckDupPvarsOr(arms any, seen any, vmap any, smap any) any {
	if (arms == nil) {
		return alCons(true, seen)
	} else {
		return xalLetOk(
			(r(xalCheckDupPvarsPat(alHead(arms), seen, vmap, smap)))(),
			xalCheckDupPvarsOr(alTail(arms), seen, vmap, smap),
		)
	}
}

// Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative), mirroring
// the compiler's binder-consistency rule.
func xalOrAltVars(pat any, vmap any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) ||
			((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil))) {
			return acc
		} else {
			return alPut(acc, pat, true)
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
			return acc
		} else if alEq(alHead(pat), alSym("or")) {
			if pairp(alTail(pat)) {
				return xalOrAltVars(alHead(alTail(pat)), vmap, acc)
			} else {
				return acc
			}
		} else {
			return xalOrAltVarsList(alTail(pat), vmap, acc)
		}
	} else {
		return acc
	}
}

// Folds `xal-or-alt-vars` over the sub-patterns of a compound pattern.
func xalOrAltVarsList(pats any, vmap any, acc any) any {
	if pairp(pats) {
		return xalOrAltVarsList(alTail(pats), vmap, xalOrAltVars(alHead(pats), vmap, acc))
	} else {
		return acc
	}
}

// Tests whether every key of a variable list is present in a variable map.
func xalKeysInP(ks any, m any) any {
	if (ks == nil) {
		return true
	} else if alHas(m, alHead(ks)) {
		return xalKeysInP(alTail(ks), m)
	} else {
		return nil
	}
}

// Rejects an empty `(or)` and `or` alternatives that bind different variables (the compiler's compile errors), so
// an alternative's body can never silently read an outer binding.
func xalCheckOrAltsSym(arms any, vmap any) any {
	if (arms == nil) {
		return alCons(nil, "Match error: invalid or-pattern")
	} else {
		ref := xalOrAltVars(alHead(arms), vmap, map[any]any{})
		return xalCheckOrAltsSymLoop(alTail(arms), vmap, ref)
	}
}

// Compares each remaining `or` alternative's bound-variable set with the first alternative's.
func xalCheckOrAltsSymLoop(arms any, vmap any, ref any) any {
	if (arms == nil) {
		return alCons(true, nil)
	} else {
		vs := xalOrAltVars(alHead(arms), vmap, map[any]any{})
		if ((alLen(vs) == alLen(ref)) && alTruthy(xalKeysInP(mapKeys(vs), ref))) {
			return xalCheckOrAltsSymLoop(alTail(arms), vmap, ref)
		} else {
			return alCons(nil, "Match error: or-pattern alternatives must bind identical variables")
		}
	}
}

// Checks a sequence of sub-patterns for duplicate variable bindings after Lean identifier sanitization.
func xalCheckDupPvarsList(pats any, seen any, vmap any, smap any) any {
	if (pats == nil) {
		return alCons(true, seen)
	} else {
		return xalLetOk(
			(r(xalCheckDupPvarsPat(alHead(pats), seen, vmap, smap)))(),
			xalCheckDupPvarsList(alTail(pats), r, vmap, smap),
		)
	}
}

// Rejects duplicate pattern variables (including post-sanitization Lean ident collisions) within a single `match` pattern.
func xalCheckDupPvarsPat(pat any, seen any, vmap any, smap any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return alCons(true, seen)
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) ||
			((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil))) {
			return alCons(true, seen)
		} else {
			lid := xalLeanIdent(pat)
			if alHas(seen, lid) {
				return alCons(nil, alCat("Match error: duplicate pattern variable '", alStr(pat), "' (Lean ident '", lid, "')"))
			} else {
				return alCons(true, alPut(seen, lid, alStr(pat)))
			}
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		hd := alHead(pat)
		args := alTail(pat)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
			return alCons(true, seen)
		} else if alEq(hd, alSym("or")) {
			return xalLetOk((_sym(xalCheckOrAltsSym(args, vmap)))(), xalCheckDupPvarsOr(args, seen, vmap, smap))
		} else {
			return xalCheckDupPvarsList(args, seen, vmap, smap)
		}
	} else {
		return alCons(true, seen)
	}
}

// Flattens `(or ...)` patterns in `match` clauses into `(vec pat has-guard from-or)` entries for exhaustiveness checking.
func xalExpandMatchClausesChkWork(work any, acc any) any {
	if (work == nil) {
		return alCons(true, reverse(acc))
	} else {
		item := alHead(work)
		cl := alAt(item, 0)
		fromOr := alAt(item, 1)
		sr := xalSplitMatchClause(cl)
		if (alAt(sr, 0) == nil) {
			return alCons(nil, nil)
		} else {
			pat := alAt(sr, 1)
			hasg := alAt(sr, 2)
			topOr := alAnd(
				pairp(pat),
				func() any {
					return alAnd(xalProperListP(pat), func() any { return xalnTagP(pat, alSym("or")) })
				},
			)
			nestedOr := alAnd((!alTruthy(topOr)), func() any { return xalPatHasOrP(pat) })
			if (alTruthy(topOr) || alTruthy(nestedOr)) {
				alts := func() any { if alTruthy(topOr) { return alTail(pat) }; return xalDistPatOr(pat, 64) }()
				if (alts == nil) {
					return alCons(nil, nil)
				} else {
					return xalExpandMatchClausesChkWork(
						xalMatchExpandOrTaggedRev(reverse(alts), alTail(cl), alTail(work)),
						acc,
					)
				}
			} else {
				return xalExpandMatchClausesChkWork(alTail(work), alCons([]any{pat, hasg, fromOr}, acc))
			}
		}
	}
}

// Tags and expands raw `match` clauses before running the static exhaustiveness check.
func xalExpandMatchClausesChk(clauses any, acc any) any {
	return xalExpandMatchClausesChkWork(xalTagMatchClauses(clauses, nil, nil), acc)
}

// Tests whether a pattern matches a literal boolean (`t`, `nil`, `'t`, or `'nil`).
func xalPatBoolLitP(pat any) any {
	return alOr(
		(pat == nil),
		func() any {
			return alOr(
				alEq(pat, true),
				func() any {
					return alAnd(
						pairp(pat),
						func() any {
							return alAnd(
								xalProperListP(pat),
								func() any {
									return alAnd(
										xalnTagP(pat, alSym("quote")),
										func() any {
											return ((xalProperListLen(pat) == 2) &&
												((alHead(alTail(pat)) == nil) || alEq(alHead(alTail(pat)), true)))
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

// Structural pattern heads the AVal model lowers itself; they are never ADT constructors, so an unknown-head
// check must not flag them.
func xalPatBuiltinHeadP(hd any) any {
	return (alEq(hd, alSym("quote")) ||
		alEq(hd, alSym("__xa_vec_lit")) ||
		alEq(hd, alSym("or")) ||
		alEq(hd, alSym("list")) ||
		alEq(hd, alSym("cons")) ||
		alEq(hd, alSym("vec")))
}

// Validates one `match` pattern head against the declared `data` constructor table (existence and field arity),
// mirroring the macro expander so a source the Alien compiler refuses cannot be extracted at all.
func xalCheckOneAdtPat(pat any, hasAdt any, vmap any, smap any) any {
	if (vmap == nil) {
		return alCons(true, nil)
	} else if (symbolp(pat) &&
		(!(pat == nil)) &&
		(!(alEq(pat, true))) &&
		(!(alEq(pat, alSym("_")))) &&
		(!(alEq(pat, alSym("else")))) &&
		alHas(vmap, pat) &&
		(!(alAt(alGet(vmap, pat), 2) == nil))) {
		return alCons(nil, alCat("Lean verify error: match variant ", alStr(pat), " expects ", alStr(xalProperListLen(alAt(alGet(vmap, pat), 2))), " fields, got 0"))
	} else if (pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		alHas(vmap, alHead(pat))) {
		k := xalProperListLen(alAt(alGet(vmap, alHead(pat)), 2))
		got := xalProperListLen(alTail(pat))
		if (got == k) {
			return alCons(true, nil)
		} else {
			return alCons(nil, alCat("Lean verify error: match variant ", alStr(alHead(pat)), " expects ", alStr(k), " fields, got ", alStr(got)))
		}
	} else if (alTruthy(hasAdt) &&
		pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		(!alTruthy(xalPatBuiltinHeadP(alHead(pat)))) &&
		((smap == nil) || (!(alHas(smap, alHead(pat)))))) {
		return alCons(nil, alCat("Lean verify error: unknown match constructor ", alStr(alHead(pat))))
	} else {
		return alCons(true, nil)
	}
}

// Audits every expanded `match` arm, including arms earlier clauses already make unreachable, so a malformed or
// wrong-arity constructor pattern fails closed instead of being silently dropped from the emitted Lean match.
func xalCheckAdtPatWf(items any, hasAdt any, vmap any, smap any) any {
	if (items == nil) {
		return alCons(true, nil)
	} else {
		r := xalCheckOneAdtPat(alAt(alHead(items), 0), hasAdt, vmap, smap)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalCheckAdtPatWf(alTail(items), hasAdt, vmap, smap)
		}
	}
}

// Identifies the parent `data` type name if a pattern matches a declared ADT constructor.
func xalPatAdtType(pat any, vmap any) any {
	if (symbolp(pat) && (!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
		return alAt(alGet(vmap, pat), 0)
	} else if (pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		symbolp(alHead(pat)) &&
		(!(vmap == nil)) &&
		alHas(vmap, alHead(pat))) {
		return alAt(alGet(vmap, alHead(pat)), 0)
	} else {
		return nil
	}
}

// Walks expanded `match` arms to enforce exhaustiveness for ADTs (including nested multi-field ADTs), booleans, and `:when`-guarded matches.
func xalMatchExhaustStep(cls any, hasAdt any, covWild any, ungBt any, ungBf any, sawGuard any, prevCov any, adtType any, mixedAdt any, ungAdts any, ungPats any, onlyBool any, tenv any) any {
	if (cls == nil) {
		vmap := xalTenvVmap(tenv)
		dmap := xalTenvDmap(tenv)
		adtCov := alAnd(
			(!(adtType == nil)),
			func() any {
				return alAnd(
					(!alTruthy(mixedAdt)),
					func() any {
						return alAnd(
							(!(dmap == nil)),
							func() any {
								return alAnd(
									alHas(dmap, adtType),
									func() any {
										return alOr(
											xalAllVariantsCoveredP(alAt(alGet(dmap, adtType), 1), ungAdts),
											func() any {
												return xalAdtPatsExhaustiveP(adtType, reverse(ungPats), tenv)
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
		boolCov := alAnd(onlyBool, func() any { return alAnd(ungBt, func() any { return ungBf }) })
		if alTruthy(sawGuard) {
			if (alTruthy(covWild) || alTruthy(adtCov) || alTruthy(boolCov)) {
				return alCons(true, nil)
			} else {
				return alCons(nil, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)")
			}
		} else if (alTruthy(hasAdt) && (!alTruthy(covWild)) && (!alTruthy(adtCov))) {
			return alCons(nil, "Lean verify error: non-exhaustive ADT match")
		} else if (alTruthy(onlyBool) &&
			(alTruthy(ungBt) || alTruthy(ungBf)) &&
			(!alTruthy(covWild)) &&
			(!alTruthy(boolCov))) {
			return alCons(nil, "Lean verify error: non-exhaustive Bool match")
		} else {
			return alCons(true, nil)
		}
	} else {
		item := alHead(cls)
		pat := alAt(item, 0)
		hasg := alAt(item, 1)
		fromOr := alAt(item, 2)
		isOrTElse := alAnd(fromOr, func() any { return xalPatOrLitTP(pat) })
		if (alTruthy(hasAdt) && alTruthy(isOrTElse)) {
			return alCons(nil, "Lean verify error: t inside (or ...) is not an ADT wildcard")
		} else {
			isLast := (alTail(cls) == nil)
			vmap := xalTenvVmap(tenv)
			dmap := xalTenvDmap(tenv)
			irref := func() any { if alTruthy(isOrTElse) { return nil }; return xalPatIrrefutableP(pat, tenv) }()
			atp := xalPatAdtType(pat, vmap)
			nadt := func() any { if (adtType == nil) { return atp }; return adtType }()
			nmixed := alOr(
				mixedAdt,
				func() any {
					return ((!(adtType == nil)) && (!(atp == nil)) && (!(alEq(adtType, atp))))
				},
			)
			adtDone := alAnd(
				(!(nadt == nil)),
				func() any {
					return alAnd(
						(!alTruthy(nmixed)),
						func() any {
							return alAnd(
								(!(dmap == nil)),
								func() any {
									return alAnd(
										alHas(dmap, nadt),
										func() any {
											return alOr(
												xalAllVariantsCoveredP(alAt(alGet(dmap, nadt), 1), ungAdts),
												func() any {
													return xalAdtPatsExhaustiveP(nadt, reverse(ungPats), tenv)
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
			nowPrev := alOr(
				prevCov,
				func() any {
					return alOr(
						covWild,
						func() any {
							return alOr(
								adtDone,
								func() any {
									return alAnd(onlyBool, func() any { return alAnd(ungBt, func() any { return ungBf }) })
								},
							)
						},
					)
				},
			)
			if alTruthy(hasg) {
				if (alTruthy(isLast) && (!alTruthy(nowPrev))) {
					return alCons(nil, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)")
				} else {
					nb := alAnd(onlyBool, func() any { return alOr(irref, func() any { return xalPatBoolLitP(pat) }) })
					return xalMatchExhaustStep(
						alTail(cls),
						hasAdt,
						covWild,
						ungBt,
						ungBf,
						true,
						nowPrev,
						nadt,
						nmixed,
						ungAdts,
						ungPats,
						nb,
						tenv,
					)
				}
			} else {
				isWc := alOr(
					irref,
					func() any {
						return alAnd(hasAdt, func() any { return ((!alTruthy(fromOr)) && alEq(pat, true)) })
					},
				)
				bl := xalPatBoolLit(pat)
				nbt := alOr(ungBt, func() any { return alEq(bl, alSym("bool_true")) })
				nbf := alOr(ungBf, func() any { return alEq(bl, alSym("bool_false")) })
				cv := xalPatTopCtorCovered(pat, tenv)
				nuadts := func() any { if (cv == nil) { return ungAdts }; return alPut(ungAdts, cv, true) }()
				nb := alAnd(onlyBool, func() any { return alOr(isWc, func() any { return (!(bl == nil)) }) })
				return xalMatchExhaustStep(
					alTail(cls),
					hasAdt,
					alOr(covWild, func() any { return isWc }),
					nbt,
					nbf,
					sawGuard,
					nowPrev,
					nadt,
					nmixed,
					nuadts,
					alCons(pat, ungPats),
					nb,
					tenv,
				)
			}
		}
	}
}

// Proves two patterns can never match the same value (different constructors, literals or vector arities at some
// common position); nil means they may overlap.
func xalPatsDisjointP(p1 any, p2 any, vmap any) any {
	c1 := xalPatCtorName(p1, vmap)
	c2 := xalPatCtorName(p2, vmap)
	if ((!(c1 == nil)) && (!(c2 == nil))) {
		if alEq(c1, c2) {
			return alAnd(
				pairp(p1),
				func() any {
					return alAnd(pairp(p2), func() any { return xalPatsDisjointListP(alTail(p1), alTail(p2), vmap) })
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
		(xalProperListLen(p1) == 3) &&
		(xalProperListLen(p2) == 3)) {
		return xalPatsDisjointListP(alTail(p1), alTail(p2), vmap)
	} else if (pairp(p1) &&
		pairp(p2) &&
		alEq(alHead(p1), alSym("vec")) &&
		alEq(alHead(p2), alSym("vec")) &&
		alTruthy(xalProperListP(p1)) &&
		alTruthy(xalProperListP(p2))) {
		if (xalProperListLen(p1) == xalProperListLen(p2)) {
			return xalPatsDisjointListP(alTail(p1), alTail(p2), vmap)
		} else {
			return true
		}
	} else if (pairp(p1) &&
		pairp(p2) &&
		alEq(alHead(p1), alSym("list")) &&
		alEq(alHead(p2), alSym("list")) &&
		alTruthy(xalProperListP(p1)) &&
		alTruthy(xalProperListP(p2))) {
		if (xalProperListLen(p1) == xalProperListLen(p2)) {
			return xalPatsDisjointListP(alTail(p1), alTail(p2), vmap)
		} else {
			return true
		}
	} else if ((alTruthy(xalPatSeqKindP(p1, alSym("list"))) && alTruthy(xalPatSeqKindP(p2, alSym("vec")))) ||
		(alTruthy(xalPatSeqKindP(p1, alSym("vec"))) && alTruthy(xalPatSeqKindP(p2, alSym("list"))))) {
		return true
	} else {
		return nil
	}
}

// Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap.
func xalPatSeqKindP(p any, kind any) any {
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
func xalPatsDisjointListP(ps1 any, ps2 any, vmap any) any {
	if ((!pairp(ps1)) || (!pairp(ps2))) {
		return nil
	} else if alTruthy(xalPatsDisjointP(alHead(ps1), alHead(ps2), vmap)) {
		return true
	} else {
		return xalPatsDisjointListP(alTail(ps1), alTail(ps2), vmap)
	}
}

// Returns the ADT constructor a pattern requires (nullary symbol or constructor head), or nil.
func xalPatCtorName(pat any, vmap any) any {
	if (vmap == nil) {
		return nil
	} else if (symbolp(pat) && (!(pat == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)) {
		return pat
	} else if (pairp(pat) && symbolp(alHead(pat)) && alHas(vmap, alHead(pat))) {
		return alHead(pat)
	} else {
		return nil
	}
}

// Tests whether an alternative is disjoint from every alternative in a list.
func xalPatDisjointAllP(p any, ps any, vmap any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(xalPatsDisjointP(p, alHead(ps), vmap)) {
		return xalPatDisjointAllP(p, alTail(ps), vmap)
	} else {
		return nil
	}
}

// Tests whether the alternatives of an `or` pattern are pairwise disjoint.
func xalOrAltsDisjointP(alts any, vmap any) any {
	if (alts == nil) {
		return true
	} else if alTruthy(xalPatDisjointAllP(alHead(alts), alTail(alts), vmap)) {
		return xalOrAltsDisjointP(alTail(alts), vmap)
	} else {
		return nil
	}
}

// A guarded `or` arm tests its guard only with the first matching alternative (the per-alternative expansion would
// retry later ones), so a variable-binding guarded `or` must have pairwise disjoint alternatives or fail closed.
func xalCheckGuardedOr(pat any, hasg any, vmap any) any {
	if (alTruthy(hasg) &&
		pairp(pat) &&
		alTruthy(xalProperListP(pat)) &&
		alTruthy(xalnTagP(pat, alSym("or"))) &&
		(alLen(xalOrAltVars(pat, vmap, map[any]any{})) > 0) &&
		(!(alTruthy(xalOrAltsDisjointP(alTail(pat), vmap))))) {
		return alCons(nil, "Lean verify error: guarded or-pattern alternatives that bind variables must be disjoint")
	} else {
		return alCons(true, nil)
	}
}

// Checks every arm of a `match` for duplicate pattern variables and queues guards and bodies for nested match checks.
func xalCheckMatchDupsClauses(clauses any, vmap any, smap any, stk any, tenv any) any {
	if (clauses == nil) {
		return alCons(true, stk)
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return xalCheckMatchDupsClauses(alTail(clauses), vmap, smap, stk, tenv)
		} else {
			sr := xalSplitMatchClause(cl)
			pat := func() any { if alTruthy(alAt(sr, 0)) { return alAt(sr, 1) }; return alHead(cl) }()
			hasg := func() any { if alTruthy(alAt(sr, 0)) { return alAt(sr, 2) }; return nil }()
			guard := alAt(sr, 3)
			body := func() any { if alTruthy(alAt(sr, 0)) { return alAt(sr, 4) }; return alTail(cl) }()
			return xalLetOk(
				(pr(xalCheckDupPvarsPat(pat, map[any]any{}, vmap, smap)))(),
				func() any {
					stk0 := func() any { if alTruthy(hasg) { return alCons(guard, stk) }; return stk }()
					stk1 := func() any { if alTruthy(xalProperListP(body)) { return xalRevAppend(body, stk0) }; return stk0 }()
					return xalCheckMatchDupsClauses(alTail(clauses), vmap, smap, stk1, tenv)
				}(),
			)
		}
	}
}

// Iteratively audits all `match` expressions in a worklist for exhaustiveness and duplicate pattern variables.
func xalCheckMatchDupsLoop(stk any, tenv any) any {
	if (stk == nil) {
		return alCons(true, nil)
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (!pairp(expr)) {
			return xalCheckMatchDupsLoop(rem, tenv)
		} else {
			hd := alHead(expr)
			vmap := xalTenvVmap(tenv)
			smap := xalTenvSmap(tenv)
			if (!symbolp(hd)) {
				stk1 := func() any { if alTruthy(xalProperListP(expr)) { return xalRevAppend(expr, rem) }; return rem }()
				return xalCheckMatchDupsLoop(stk1, tenv)
			} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
				return xalCheckMatchDupsLoop(rem, tenv)
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
				pairp(alTail(expr))) {
				binds := alHead(alTail(expr))
				body := alTail(alTail(expr))
				stk1 := func() any { if alTruthy(xalProperListP(body)) { return xalRevAppend(body, rem) }; return rem }()
				stk2 := func() any { if alTruthy(xalProperListP(binds)) { return xalPushBindVals(binds, stk1) }; return stk1 }()
				return xalCheckMatchDupsLoop(stk2, tenv)
			} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
				pairp(alTail(expr)) &&
				pairp(alTail(alTail(expr)))) {
				stk1 := func() any { if alTruthy(xalProperListP(alTail(alTail(expr)))) { return xalRevAppend(alTail(alTail(expr)), rem) }; return rem }()
				return xalCheckMatchDupsLoop(stk1, tenv)
			} else if (alEq(hd, alSym("lambda")) && pairp(alTail(expr)) && pairp(alTail(alTail(expr)))) {
				rest := alTail(alTail(expr))
				body := func() any {
					if (pairp(rest) &&
						alTruthy(xalArrowSymP(alHead(rest))) &&
						pairp(alTail(rest)) &&
						pairp(alTail(alTail(rest)))) {
						return alTail(alTail(rest))
					} else {
						return rest
					}
				}()
				stk1 := func() any { if alTruthy(xalProperListP(body)) { return xalRevAppend(body, rem) }; return rem }()
				return xalCheckMatchDupsLoop(stk1, tenv)
			} else if (alEq(hd, alSym("match")) && alTruthy(xalProperListP(expr)) && pairp(alTail(expr))) {
				cls := alTail(alTail(expr))
				er := xalExpandMatchClausesChk(cls, nil)
				if (alHead(er) == nil) {
					return alCons(nil, "Lean verify error: malformed match clause")
				} else {
					hadt := xalMatchHasAdtP(cls, vmap)
					return xalLetOk(
						(wfr(xalCheckAdtPatWf(alTail(er), hadt, vmap, smap)))(
							exr(
								xalMatchExhaustStep(
									alTail(er),
									hadt,
									nil,
									nil,
									nil,
									nil,
									nil,
									nil,
									nil,
									map[any]any{},
									nil,
									true,
									tenv,
								),
							),
						),
						func() any {
							stk1 := alCons(alHead(alTail(expr)), rem)
							return xalLetOk(
								(cr(xalCheckMatchDupsClauses(cls, vmap, smap, stk1, tenv)))(),
								xalCheckMatchDupsLoop(cr, tenv),
							)
						}(),
					)
				}
			} else {
				stk1 := func() any { if alTruthy(xalProperListP(alTail(expr))) { return xalRevAppend(alTail(expr), rem) }; return rem }()
				return xalCheckMatchDupsLoop(stk1, tenv)
			}
		}
	}
}

// Collects all pure function bodies, contracts, law sides, and top-level expressions into a uniform audit worklist.
func xalCollectMatchStkLoop(forms any, tmap any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		drec := xalParseDefunFormWith(f, tmap)
		if (!(drec == nil)) {
			if alEq(alAt(drec, 9), alSym("effect")) {
				return xalCollectMatchStkLoop(alTail(forms), tmap, acc)
			} else {
				acc1 := xalRevAppend(
					alAt(drec, 6),
					xalRevAppend(alAt(drec, 7), xalRevAppend(alAt(drec, 8), xalRevAppend(alAt(drec, 2), acc))),
				)
				return xalCollectMatchStkLoop(alTail(forms), tmap, acc1)
			}
		} else if ((!(xalParseDefstructFormWith(f, tmap) == nil)) ||
			(!(xalParseDataForm(f) == nil)) ||
			(pairp(f) && (alTruthy(xalnTagP(f, alSym("export"))) || alTruthy(xalnTagP(f, alSym("type")))))) {
			return xalCollectMatchStkLoop(alTail(forms), tmap, acc)
		} else if (pairp(f) &&
			(alTruthy(xalnTagP(f, alSym("law"))) ||
				alTruthy(xalnTagP(f, alSym("bidi-law"))) ||
				alTruthy(xalnTagP(f, alSym("verify-theorem")))) &&
			(xalProperListLen(f) >= 5) &&
			symbolp(alHead(alTail(f)))) {
			return xalCollectMatchStkLoop(alTail(forms), tmap, alCons(nth(3, f), alCons(nth(4, f), acc)))
		} else {
			return xalCollectMatchStkLoop(alTail(forms), tmap, alCons(f, acc))
		}
	}
}

// Top-level entry running pattern-variable uniqueness and match-exhaustiveness audits across a whole program.
func xalCheckMatchDupsForms(forms any, tmap any, tenv any) any {
	return xalCheckMatchDupsLoop(xalCollectMatchStkLoop(forms, tmap, nil), tenv)
}

// Ensures a list of parameter, field, or law variable symbols remains pairwise distinct after Lean identifier sanitization.
func xalCheckUniqueSanitizedSyms(syms any, seen any, ctx any) any {
	if (syms == nil) {
		return alCons(true, nil)
	} else {
		s := alHead(syms)
		lid := xalLeanIdent(s)
		if alHas(seen, lid) {
			return alCons(nil, alCat("Lean identifier collision in ", ctx, ": '", alStr(s), "' -> '", lid, "' (conflicts with '", alStr(alGet(seen, lid)), "')"))
		} else {
			return xalCheckUniqueSanitizedSyms(alTail(syms), alPut(seen, lid, s), ctx)
		}
	}
}

// Registers a sanitized top-level Lean name and rejects collisions with earlier top-level or generated sibling names.
func xalRegTopName(lid any, desc any, seenTop any, seenSibs any) any {
	if alHas(seenTop, lid) {
		return alCons(nil, alCat("Lean identifier collision: '", lid, "' (", desc, " conflicts with ", alGet(seenTop, lid), ")"))
	} else if ((!(seenSibs == nil)) && alHas(seenSibs, lid)) {
		return alCons(nil, alCat("Lean identifier collision: '", lid, "' (", desc, " conflicts with generated ", alGet(seenSibs, lid), ")"))
	} else {
		return alCons(true, alPut(seenTop, lid, desc))
	}
}

// Verifies that every generated struct getter and `-with-` updater sanitizes to a unique top-level Lean name.
func xalCheckStructOpNames(sn any, fields any, seenTop any) any {
	if (fields == nil) {
		return alCons(true, seenTop)
	} else {
		fn := alHead(fields)
		an := xalLeanIdent(xalStructOpSymGet(sn, fn))
		un := xalLeanIdent(xalStructOpSymSet(sn, fn))
		sl := xalLeanIdent(sn)
		fl := xalLeanIdent(fn)
		return xalLetOk(
			(r1(xalRegTopName(an, alCat("struct accessor ", sl, ".", fl), seenTop, nil)))(r2(xalRegTopName(un, alCat("struct updater ", sl, ".", fl), r1, nil))),
			xalCheckStructOpNames(sn, alTail(fields), r2),
		)
	}
}

// Checks that all ADT constructor names and their field names stay collision-free after Lean sanitization,
// registering each variant name in `seen-top` so collisions with `def` or struct ops fail closed.
func xalCheckVariantsSanitized(tname any, vs any, seenVars any, seenTop any) any {
	if (vs == nil) {
		return []any{true, seenVars, seenTop}
	} else {
		v := alHead(vs)
		vn := alAt(v, 0)
		lv := xalLeanVariantIdent(vn)
		if alHas(seenVars, lv) {
			prev := alGet(seenVars, lv)
			return []any{
				nil,
				alCat("Lean identifier collision for data variant '", alStr(vn), "' -> '", lv, "' (conflicts with '", alStr(alTail(prev)), "' in ", alStr(alHead(prev)), ")"),
				nil,
			}
		} else {
			return xalLetOkOr(
				xalFailVec3,
				(_fr(xalCheckUniqueSanitizedSyms(alAt(v, 1), map[any]any{}, alCat("variant ", alStr(vn), " field"))))(top1(xalRegTopName(lv, alCat("data variant ", alStr(vn), " of ", alStr(tname)), seenTop, nil))),
				xalCheckVariantsSanitized(tname, alTail(vs), alPut(seenVars, lv, alCons(tname, vn)), top1),
			)
		}
	}
}

// Audits all struct and data declarations for post-sanitization collisions among types, variants, fields, and struct ops.
func xalCheckTdeclsCollisions(tdecls any, seenTypes any, seenVars any, seenTop any) any {
	if (tdecls == nil) {
		return []any{true, seenTop}
	} else {
		td := alHead(tdecls)
		kind := alHead(td)
		rec := alTail(td)
		tn := alAt(rec, 0)
		lt := xalLeanTypeIdent(tn)
		if (alHas(seenTypes, lt) || alHas(seenTop, lt)) {
			return []any{nil, alCat("Lean identifier collision for type '", alStr(tn), "' -> '", lt, "'"), nil}
		} else {
			st1 := alPut(seenTypes, lt, tn)
			top1 := alPut(seenTop, lt, alCat("type ", alStr(tn)))
			if alEq(kind, alSym("data")) {
				vr := xalCheckVariantsSanitized(tn, alAt(rec, 1), seenVars, top1)
				if (alAt(vr, 0) == nil) {
					return vr
				} else {
					return xalCheckTdeclsCollisions(alTail(tdecls), st1, alAt(vr, 1), alAt(vr, 2))
				}
			} else {
				fields := alAt(rec, 1)
				return xalLetOkOr(
					xalFailVec3,
					(fr(xalCheckUniqueSanitizedSyms(fields, map[any]any{}, alCat("struct ", alStr(tn), " field"))))(),
					func() any {
						mkLn := xalLeanIdent(xalStructOpSymMake(tn))
						pLn := xalLeanIdent(xalStructOpSymPred(tn))
						return xalLetOkOr(
							xalFailVec3,
							(r1(xalRegTopName(mkLn, alCat("struct ", mkLn), top1, nil)))(
								r2(xalRegTopName(pLn, alCat("struct ", pLn), r1, nil)),
								r3(xalCheckStructOpNames(tn, fields, r2)),
							),
							xalCheckTdeclsCollisions(alTail(tdecls), st1, seenVars, r3),
						)
					}(),
				)
			}
		}
	}
}

// Reserves a generated `_int`, `_typed`, or `_spec` sibling identifier and rejects clashes with any declaration.
func xalRegSiblingName(sib any, desc any, seenTop any, seenSibs any) any {
	if alHas(seenTop, sib) {
		return alCons(nil, alCat("Lean identifier collision: generated ", desc, " '", sib, "' conflicts with ", alGet(seenTop, sib)))
	} else if alHas(seenSibs, sib) {
		return alCons(nil, alCat("Lean identifier collision: generated ", desc, " '", sib, "' conflicts with ", alGet(seenSibs, sib)))
	} else {
		return alCons(true, alPut(seenSibs, sib, desc))
	}
}

// Checks all functions for parameter shadowing of `t`, duplicate sanitized params, and top-level/sibling name clashes.
func xalCheckDefunsCollisions(defuns any, seenTop any, seenSibs any) any {
	if (defuns == nil) {
		return []any{true, seenTop, seenSibs}
	} else {
		d := alHead(defuns)
		nm := alAt(d, 0)
		lname := xalLeanIdent(nm)
		params := alAt(d, 1)
		return xalLetOkOr(
			xalFailVec3,
			(pr(func() any { if alTruthy(member(true, params)) { return alCons(nil, alCat("Lean verify error: parameter shadows t in ", alStr(nm))) }; return xalCheckUniqueSanitizedSyms(params, map[any]any{}, alCat("defun ", alStr(nm), " parameter")) }()))(
				top1(xalRegTopName(lname, alCat("defun ", alStr(nm)), seenTop, seenSibs)),
				sib1(func() any { if alTruthy(xalDefunPureIntP(d)) { return xalRegSiblingName(alCat(lname, "_int"), alCat("unboxed ", alStr(nm), "_int"), top1, seenSibs) }; return alCons(true, seenSibs) }()),
				sib2(
					func() any {
						if (((alAt(d, 12) == nil) ||
								(!(alAt(d, 6) == nil)) ||
								(!(alAt(d, 7) == nil)) ||
								(!(alAt(d, 8) == nil))) &&
							((!(alAt(d, 4) == nil)) ||
								(!(alAt(d, 6) == nil)) ||
								(!(alAt(d, 7) == nil)) ||
								(!(alAt(d, 8) == nil)))) {
							return xalRegSiblingName(alCat(lname, "_typed"), alCat("typed ", alStr(nm), "_typed"), top1, sib1)
						} else {
							return alCons(true, sib1)
						}
					}(),
				),
				r3(func() any { if (!(alAt(d, 7) == nil)) { return xalRegSiblingName(alCat(lname, "_spec"), alCat("spec theorem ", alStr(nm), "_spec"), top1, sib2) }; return alCons(true, sib2) }()),
			),
			xalCheckDefunsCollisions(alTail(defuns), top1, r3),
		)
	}
}

// Checks all `law`/`verify-theorem` names (`law_<id>`) and binder lists for post-sanitization Lean collisions.
func xalCheckLawsCollisions(laws any, seenTop any, seenSibs any) any {
	if (laws == nil) {
		return alCons(true, nil)
	} else {
		f := alHead(laws)
		lnm := nth(1, f)
		vars := nth(2, f)
		lname := alCat("law_", xalLeanIdent(lnm))
		r0 := xalRegTopName(lname, alCat("law ", alStr(lnm)), seenTop, seenSibs)
		if (alHead(r0) == nil) {
			return r0
		} else if (alTruthy(xalProperListP(vars)) && alTruthy(xalAllSymbolsP(vars))) {
			return xalLetOk(
				(vr(xalCheckUniqueSanitizedSyms(vars, map[any]any{}, alCat("law ", alStr(lnm), " variable"))))(),
				xalCheckLawsCollisions(alTail(laws), alTail(r0), seenSibs),
			)
		} else {
			return xalCheckLawsCollisions(alTail(laws), alTail(r0), seenSibs)
		}
	}
}

// The extractor has a first-order model. Resolve lexical call heads before
// recognizing operators so an indirect call cannot be modeled as a builtin.
// Pushes a list of expressions paired with the active lexical variable list onto the first-order scope worklist.
func xalScopePush(exprs any, vars any, work any) any {
	if (exprs == nil) {
		return work
	} else {
		return xalScopePush(alTail(exprs), vars, alCons(alCons(alHead(exprs), vars), work))
	}
}

// Queues `let`/`let*` initializer expressions for call-head scope checking, extending lexical vars sequentially for `let*`.
func xalScopeLet(binds any, vars any, sequential any, work any) any {
	if (binds == nil) {
		return work
	} else {
		binding := alHead(binds)
		vsym := func() any { if pairp(binding) { return xalLetLhsSym(alHead(binding)) }; return nil }()
		nextVars := func() any { if (alTruthy(sequential) && (!(vsym == nil))) { return alCons(vsym, vars) }; return vars }()
		return xalScopeLet(
			alTail(binds),
			nextVars,
			sequential,
			alCons(alCons(alHead(alTail(binding)), vars), work),
		)
	}
}

// Adds non-wildcard, non-nullary-ctor variables bound by a `match` pattern to the lexical variable list.
func xalScopePatternVars(pat any, vars any, vmap any) any {
	if (symbolp(pat) &&
		(!(pat == nil)) &&
		(!(alEq(pat, true))) &&
		(!(alEq(pat, alSym("_")))) &&
		(!(alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil)))) {
		return alCons(pat, vars)
	} else if (pairp(pat) && (!(alTruthy(xalnTagP(pat, alSym("quote"))))) && alTruthy(xalProperListP(pat))) {
		return xalScopePatternList(alTail(pat), vars, vmap)
	} else {
		return vars
	}
}

// Extends a lexical variable list across a list of `match` sub-patterns.
func xalScopePatternList(pats any, vars any, vmap any) any {
	if (pats == nil) {
		return vars
	} else {
		return xalScopePatternList(alTail(pats), xalScopePatternVars(alHead(pats), vars, vmap), vmap)
	}
}

// Queues `case` or `match` arm guards and bodies with their lexical pattern bindings for call-head checking.
func xalScopeClauses(clauses any, kind any, vars any, vmap any, work any) any {
	if (clauses == nil) {
		return work
	} else {
		clause := alHead(clauses)
		if alEq(kind, alSym("match")) {
			sr := xalSplitMatchClause(clause)
			pat := func() any { if alTruthy(alAt(sr, 0)) { return alAt(sr, 1) }; return alHead(clause) }()
			hasg := func() any { if alTruthy(alAt(sr, 0)) { return alAt(sr, 2) }; return nil }()
			guard := alAt(sr, 3)
			body := func() any { if alTruthy(alAt(sr, 0)) { return alAt(sr, 4) }; return alTail(clause) }()
			armVars := xalScopePatternVars(pat, vars, vmap)
			w1 := func() any { if alTruthy(hasg) { return alCons(alCons(guard, armVars), work) }; return work }()
			return xalScopeClauses(alTail(clauses), kind, vars, vmap, xalScopePush(body, armVars, w1))
		} else {
			return xalScopeClauses(alTail(clauses), kind, vars, vmap, xalScopePush(alTail(clause), vars, work))
		}
	}
}

// Queues `cond` clauses for scope checking and rejects unbound `else` (Alien `cond` uses `t` as default).
func xalScopeCondClauses(clauses any, vars any, work any) any {
	if (clauses == nil) {
		return alCons(true, work)
	} else {
		clause := alHead(clauses)
		test := alHead(clause)
		if alEq(test, true) {
			return alCons(true, xalScopePush(alTail(clause), vars, work))
		} else if (alEq(test, alSym("else")) && (!(alTruthy(member(alSym("else"), vars))))) {
			return alCons(nil, "Lean verify error: cond requires a binding for else. Use t for the default clause")
		} else {
			return xalScopeCondClauses(alTail(clauses), vars, xalScopePush(clause, vars, work))
		}
	}
}

// Rejects indirect calls where a lexically bound variable appears in call-head position (unsupported in first-order model).
func xalCheckCallScopeLoop(work any, vmap any) any {
	if (work == nil) {
		return alCons(true, nil)
	} else {
		expr := alHead(alHead(work))
		vars := alTail(alHead(work))
		rest := alTail(work)
		if vecp(expr) {
			return xalCheckCallScopeLoop(rest, vmap)
		} else if (!pairp(expr)) {
			return xalCheckCallScopeLoop(rest, vmap)
		} else {
			op := alHead(expr)
			args := alTail(expr)
			if alEq(op, alSym("quote")) {
				return xalCheckCallScopeLoop(rest, vmap)
			} else if (alEq(op, alSym("let")) || alEq(op, alSym("par-let")) || alEq(op, alSym("let*"))) {
				binds := alHead(args)
				rhs := xalScopeLet(binds, vars, alEq(op, alSym("let*")), rest)
				next := xalScopePush(alTail(args), xalBindNames(binds, vars), rhs)
				return xalCheckCallScopeLoop(next, vmap)
			} else if (alEq(op, alSym("bind")) || alEq(op, alSym("mv-let"))) {
				return xalCheckCallScopeLoop(
					xalScopePush(
						alTail(alTail(args)),
						xalAppendFast(xalMvBinderSyms(alHead(args), nil), vars),
						alCons(alCons(alHead(alTail(args)), vars), rest),
					),
					vmap,
				)
			} else if alEq(op, alSym("lambda")) {
				li := xalParseLambdaForm(expr)
				if (li == nil) {
					return xalCheckCallScopeLoop(rest, vmap)
				} else {
					return xalCheckCallScopeLoop(xalScopePush(alAt(li, 4), xalAppendFast(alAt(li, 0), vars), rest), vmap)
				}
			} else if (pairp(op) && alEq(alHead(op), alSym("lambda"))) {
				return xalCheckCallScopeLoop(alCons(alCons(op, vars), xalScopePush(args, vars, rest)), vmap)
			} else if alEq(op, alSym("cond")) {
				res := xalScopeCondClauses(args, vars, rest)
				if alTruthy(alHead(res)) {
					return xalCheckCallScopeLoop(alTail(res), vmap)
				} else {
					return res
				}
			} else if (alEq(op, alSym("case")) || alEq(op, alSym("match"))) {
				return xalCheckCallScopeLoop(
					xalScopeClauses(alTail(args), op, vars, vmap, alCons(alCons(alHead(args), vars), rest)),
					vmap,
				)
			} else if (alTruthy(member(op, vars)) && (!alTruthy(xalPureSpecialP(op)))) {
				return alCons(nil, alCat("Lean verify error: indirect call to local binding ", alStr(op)))
			} else {
				return xalCheckCallScopeLoop(xalScopePush(args, vars, rest), vmap)
			}
		}
	}
}

// Runs first-order call-head scope auditing across every pure function's body and contracts.
func xalCheckDefunScopes(defuns any, vmap any) any {
	if (defuns == nil) {
		return alCons(true, nil)
	} else {
		d := alHead(defuns)
		params := alAt(d, 1)
		work := xalScopePush(
			alAt(d, 2),
			params,
			xalScopePush(
				alAt(d, 6),
				params,
				xalScopePush(alAt(d, 7), alCons(alSym("result"), params), xalScopePush(alAt(d, 8), params, nil)),
			),
		)
		return xalLetOk((res(xalCheckCallScopeLoop(work, vmap)))(), xalCheckDefunScopes(alTail(defuns), vmap))
	}
}

// Validates law variable lists and runs first-order call-head scope auditing across both sides of every law.
func xalCheckLawScopes(laws any, vmap any) any {
	if (laws == nil) {
		return alCons(true, nil)
	} else {
		f := alHead(laws)
		vars := nth(2, f)
		return xalLetOk(
			(res(func() any { if (alTruthy(xalProperListP(vars)) && (!(alTruthy(member(true, vars))))) { return xalCheckCallScopeLoop(xalScopePush([]any{nth(3, f), nth(4, f)}, vars, nil), vmap) }; return alCons(nil, "Lean verify error: invalid law variables") }()))(),
			xalCheckLawScopes(alTail(laws), vmap),
		)
	}
}

// Master hygiene audit checking prelude/type/defun/sibling/law name collisions and lexical call-head shadowing.
func xalCheckLeanCollisions(tdecls any, defuns any, laws any, tenv any) any {
	initTop := alPut(alPut(map[any]any{}, "AVal", "prelude type AVal"), "aTrue", "prelude abbrev aTrue")
	tr := xalCheckTdeclsCollisions(tdecls, map[any]any{}, map[any]any{}, initTop)
	if (alAt(tr, 0) == nil) {
		return alCons(nil, alAt(tr, 1))
	} else {
		dr := xalCheckDefunsCollisions(defuns, alAt(tr, 1), map[any]any{})
		if (alAt(dr, 0) == nil) {
			return alCons(nil, alAt(dr, 1))
		} else {
			lr := xalCheckLawsCollisions(laws, alAt(dr, 1), alAt(dr, 2))
			vmap := xalTenvVmap(tenv)
			return xalLetOk(
				(drScope(func() any { if (alHead(lr) == nil) { return lr }; return xalCheckDefunScopes(defuns, vmap) }()))(),
				xalCheckLawScopes(laws, vmap),
			)
		}
	}
}

// Checks whether an `eq` operand is a runtime immediate literal (nil, t, symbol, or 61-bit fixnum) with portable pointer identity.
func xalSafeEqImmP(e any) any {
	return alOr(
		(e == nil),
		func() any {
			return alOr(
				alEq(e, true),
				func() any {
					return alOr(
						xalSafeConstForCmp(e, true),
						func() any {
							return alAnd(
								pairp(e),
								func() any {
									return alAnd(
										xalnTagP(e, alSym("quote")),
										func() any {
											return alAnd(
												pairp(alTail(e)),
												func() any {
													return alAnd(
														(alTail(alTail(e)) == nil),
														func() any {
															return func() any {
																q := alHead(alTail(e))
																return alOr(
																	(q == nil),
																	func() any {
																		return alOr(symbolp(q), func() any { return xalSafeConstForCmp(q, true) })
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
}

// Static literal division/mod by zero & non-immediate eq check across all expressions and contracts
func xalCheckDiv0Loop(stk any) any {
	if (stk == nil) {
		return alCons(true, nil)
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if vecp(expr) {
			return xalCheckDiv0Loop(rem)
		} else if (!pairp(expr)) {
			return xalCheckDiv0Loop(rem)
		} else {
			hd := alHead(expr)
			if (!symbolp(hd)) {
				stk1 := func() any { if alTruthy(xalProperListP(expr)) { return xalRevAppend(expr, rem) }; return rem }()
				return xalCheckDiv0Loop(stk1)
			} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
				return xalCheckDiv0Loop(rem)
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
				pairp(alTail(expr))) {
				binds := alHead(alTail(expr))
				body := alTail(alTail(expr))
				stk1 := func() any { if alTruthy(xalProperListP(body)) { return xalRevAppend(body, rem) }; return rem }()
				stk2 := func() any { if alTruthy(xalProperListP(binds)) { return xalPushBindVals(binds, stk1) }; return stk1 }()
				return xalCheckDiv0Loop(stk2)
			} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
				pairp(alTail(expr)) &&
				pairp(alTail(alTail(expr)))) {
				stk1 := func() any { if alTruthy(xalProperListP(alTail(alTail(expr)))) { return xalRevAppend(alTail(alTail(expr)), rem) }; return rem }()
				return xalCheckDiv0Loop(stk1)
			} else if (alEq(hd, alSym("lambda")) && pairp(alTail(expr)) && pairp(alTail(alTail(expr)))) {
				rest := alTail(alTail(expr))
				body := func() any {
					if (pairp(rest) &&
						alTruthy(xalArrowSymP(alHead(rest))) &&
						pairp(alTail(rest)) &&
						pairp(alTail(alTail(rest)))) {
						return alTail(alTail(rest))
					} else {
						return rest
					}
				}()
				stk1 := func() any { if alTruthy(xalProperListP(body)) { return xalRevAppend(body, rem) }; return rem }()
				return xalCheckDiv0Loop(stk1)
			} else if alEq(hd, alSym("cond")) {
				return xalCheckDiv0Loop(xalPushCondClauses(alTail(expr), rem))
			} else if (alEq(hd, alSym("case")) && pairp(alTail(expr))) {
				scrut := alHead(alTail(expr))
				stk1 := xalPushCaseClauses(alTail(alTail(expr)), rem)
				return xalCheckDiv0Loop(alCons(scrut, stk1))
			} else if (alEq(hd, alSym("match")) && pairp(alTail(expr))) {
				scrut := alHead(alTail(expr))
				mr := xalPushMatchClauses(alTail(alTail(expr)), rem)
				stk1 := func() any { if alTruthy(alHead(mr)) { return alTail(mr) }; return xalPushCaseClauses(alTail(alTail(expr)), rem) }()
				return xalCheckDiv0Loop(alCons(scrut, stk1))
			} else if (alTruthy(xalDivOpP(hd)) &&
				(xalProperListLen(expr) == 3) &&
				alTruthy(xalZeroLitP(nth(2, expr), xalFxDivOpP(hd)))) {
				return alCons(nil, "Lean verify error: division/mod by zero")
			} else if (alEq(hd, alSym("eq")) &&
				(xalProperListLen(expr) == 3) &&
				(!(alTruthy(xalSafeEqImmP(nth(1, expr))) || alTruthy(xalSafeEqImmP(nth(2, expr)))))) {
				return alCons(nil, "Lean verify error: eq requires at least one immediate literal (sym/nil/t/fixnum); use = or equal")
			} else {
				stk1 := func() any { if alTruthy(xalProperListP(alTail(expr))) { return xalRevAppend(alTail(expr), rem) }; return rem }()
				return xalCheckDiv0Loop(stk1)
			}
		}
	}
}

// Top-level entry running literal div-by-zero and immediate-`eq` checks across all pure forms and contracts.
func xalCheckDiv0Forms(forms any, tmap any) any {
	return xalCheckDiv0Loop(xalCollectMatchStkLoop(forms, tmap, nil))
}

// Soundness audit for i64-vec-make / i64-vec-ref / i64-vec-set across BOTH typed & untyped defs
// Seeds `vt` with known parameter types and 61-bit fixnum facts for the standalone typed-vector safety audit.
func xalBindI64ParamsOnly(params XalSymList, ptypes []any, vt map[any]any, smap any, dmap any, allowBig bool) map[any]any {
	if (params == nil) {
		return vt
	} else {
		p := alHead(params)
		pt := alListHeadOr(ptypes, nil)
		k := func() any { if (pt == nil) { return nil }; return xalTypeKind(pt, smap, dmap) }()
		vt0 := func() any { if (k == nil) { return vt }; return alPut(vt, p, k) }()
		vt1 := func() any { if (alEq(k, alSym("int")) && (allowBig == nil)) { return xalVtMarkFix(vt0, p) }; return vt0 }()
		return xalBindI64ParamsOnly(
			alTail(params),
			func() any { if pairp(ptypes) { return alTail(ptypes) }; return nil }(),
			vt1,
			smap,
			dmap,
			allowBig,
		)
	}
}

// Collects all bound variable symbols from a list of `match` sub-patterns so stale `vt` facts can be cleared.
func xalCollectPatVarsList(pats any, vmap any, acc any) any {
	if (pats == nil) {
		return acc
	} else {
		return xalCollectPatVarsList(alTail(pats), vmap, xalCollectPatVars(alHead(pats), vmap, acc))
	}
}

// Collects variable symbols introduced by a `match` pattern (skipping wildcards, quotes, and nullary constructors).
func xalCollectPatVars(pat any, vmap any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) ||
			((!(vmap == nil)) && alHas(vmap, pat) && (alAt(alGet(vmap, pat), 2) == nil))) {
			return acc
		} else {
			return alCons(pat, acc)
		}
	} else if (pairp(pat) && alTruthy(xalProperListP(pat)) && symbolp(alHead(pat))) {
		if (alTruthy(xalnTagP(pat, alSym("quote"))) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
			return acc
		} else {
			return xalCollectPatVarsList(alTail(pat), vmap, acc)
		}
	} else {
		return acc
	}
}

// Extracts bare or type-annotated binder symbols from `mv-let`/`bind`/`lambda` parameter lists.
func xalExtractBindSyms(raw any, acc any) any {
	if (raw == nil) {
		return acc
	} else {
		p := alHead(raw)
		if symbolp(p) {
			return xalExtractBindSyms(alTail(raw), alCons(p, acc))
		} else if (pairp(p) && symbolp(alHead(p))) {
			return xalExtractBindSyms(alTail(raw), alCons(alHead(p), acc))
		} else {
			return xalExtractBindSyms(alTail(raw), acc)
		}
	}
}

// Runs the typed-vector bounds and domain safety audit over a list of expressions.
func xalCheckI64vecList(exprs any, vt any, fnName any, vmap any) any {
	if (exprs == nil) {
		return alCons(true, nil)
	} else {
		return xalLetOk(
			(r(xalCheckI64vecExpr(alHead(exprs), vt, fnName, vmap)))(),
			xalCheckI64vecList(alTail(exprs), vt, fnName, vmap),
		)
	}
}

// Infers lightweight `'int`/`'float` result kinds for untyped `let` bindings during the typed-vector safety audit.
func xalAuditInferValKind(rhs any, vt any) any {
	if symbolp(rhs) {
		return alGet(vt, rhs)
	} else if (pairp(rhs) && alTruthy(xalProperListP(rhs)) && symbolp(alHead(rhs))) {
		hd := alHead(rhs)
		if (alEq(hd, alSym("f32-vec-ref")) ||
			alEq(hd, alSym("f32-vec-dot")) ||
			alEq(hd, alSym("f32-vec-sum"))) {
			return alSym("float")
		} else if (alEq(hd, alSym("i32-vec-ref")) ||
			alEq(hd, alSym("i32-vec-dot")) ||
			alEq(hd, alSym("i32-vec-sum")) ||
			alEq(hd, alSym("u8-vec-ref")) ||
			alEq(hd, alSym("u8-vec-find")) ||
			alEq(hd, alSym("u8-vec-sum")) ||
			alEq(hd, alSym("i64-vec-ref")) ||
			alEq(hd, alSym("i64-vec-sum")) ||
			alEq(hd, alSym("i32-vec-len")) ||
			alEq(hd, alSym("u8-vec-len")) ||
			alEq(hd, alSym("f32-vec-len")) ||
			alEq(hd, alSym("i64-vec-len")) ||
			alEq(hd, alSym("+")) ||
			alEq(hd, alSym("-")) ||
			alEq(hd, alSym("*")) ||
			alEq(hd, alSym("/")) ||
			alEq(hd, alSym("mod"))) {
			return alSym("int")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Audits `let`/`let*` initializers for safe typed-vector ops while propagating fix61, length, and interval facts.
func xalCheckI64vecLetBindsIn(binds any, vt any, vtCur any, seqP any, boundSet any, fnName any, vmap any) any {
	if (binds == nil) {
		return alCons(true, vtCur)
	} else {
		b := alHead(binds)
		if (pairp(b) && (xalProperListLen(b) == 2)) {
			evVt := func() any { if alTruthy(seqP) { return vtCur }; return vt }()
			vs := func() any {
				if symbolp(alHead(b)) {
					return alHead(b)
				} else if (pairp(alHead(b)) && symbolp(alHead(alHead(b)))) {
					return alHead(alHead(b))
				} else {
					return nil
				}
			}()
			rhs := alHead(alTail(b))
			return xalLetOk(
				(r(xalCheckI64vecExpr(rhs, evVt, fnName, vmap)))(),
				func() any {
					vt1 := func() any { if (vs == nil) { return vtCur }; return xalVtClearNz(vtCur, vs) }()
					rk := func() any { if (vs == nil) { return nil }; return xalAuditInferValKind(rhs, evVt) }()
					vt1b := func() any { if (rk == nil) { return vt1 }; return alPut(vt1, vs, rk) }()
					vt2 := func() any { if ((!(vs == nil)) && alTruthy(xalFix61ExprP(rhs, evVt))) { return xalVtMarkFix(vt1b, vs) }; return vt1b }()
					vt3 := func() any { if (vs == nil) { return vt2 }; return xalVtBindI64vecInfoIn(vt2, vs, rhs, evVt, boundSet) }()
					return xalCheckI64vecLetBindsIn(alTail(binds), vt, vt3, seqP, boundSet, fnName, vmap)
				}(),
			)
		} else {
			return xalCheckI64vecLetBindsIn(alTail(binds), vt, vtCur, seqP, boundSet, fnName, vmap)
		}
	}
}

// Wrapper around `xal-check-i64vec-let-binds-in` computing the parallel bound-variable set for non-sequential `let`.
func xalCheckI64vecLetBinds(binds any, vt any, vtCur any, seqP any, fnName any, vmap any) any {
	boundSet := func() any { if alTruthy(seqP) { return nil }; return xalCollectLetBoundSet(binds, map[any]any{}) }()
	return xalCheckI64vecLetBindsIn(binds, vt, vtCur, seqP, boundSet, fnName, vmap)
}

// Audits `cond` clauses for typed-vector safety, refining `vt` with each branch predicate and its negation.
func xalCheckI64vecCond(clauses any, vt any, fnName any, vmap any) any {
	if (clauses == nil) {
		return alCons(true, nil)
	} else {
		cl := alHead(clauses)
		if (!(pairp(cl) && alTruthy(xalProperListP(cl)))) {
			return xalCheckI64vecCond(alTail(clauses), vt, fnName, vmap)
		} else {
			test := alHead(cl)
			body := alTail(cl)
			isElse := alEq(test, true)
			return xalLetOk(
				(rt(func() any { if alTruthy(isElse) { return alCons(true, nil) }; return xalCheckI64vecExpr(test, vt, fnName, vmap) }()))(),
				func() any {
					vtThen := func() any { if alTruthy(isElse) { return vt }; return xalVtAddNzFromPred(test, vt) }()
					rb := xalCheckI64vecList(body, vtThen, fnName, vmap)
					if (alHead(rb) == nil) {
						return rb
					} else if alTruthy(isElse) {
						return alCons(true, nil)
					} else {
						return xalCheckI64vecCond(
							alTail(clauses),
							xalVtAddNzFromPred([]any{alSym("not"), test}, vt),
							fnName,
							vmap,
						)
					}
				}(),
			)
		}
	}
}

// Audits `case` and `match` arm guards and bodies for typed-vector safety while clearing shadowed pattern vars.
func xalCheckI64vecMatchClauses(clauses any, vt any, isMatch any, fnName any, vmap any) any {
	if (clauses == nil) {
		return alCons(true, nil)
	} else {
		cl := alHead(clauses)
		if (!(pairp(cl) && alTruthy(xalProperListP(cl)))) {
			return xalCheckI64vecMatchClauses(alTail(clauses), vt, isMatch, fnName, vmap)
		} else if alTruthy(isMatch) {
			sr := xalSplitMatchClause(cl)
			if (alAt(sr, 0) == nil) {
				return xalCheckI64vecMatchClauses(alTail(clauses), vt, isMatch, fnName, vmap)
			} else {
				pat := alAt(sr, 1)
				hasg := alAt(sr, 2)
				guard := alAt(sr, 3)
				body := alAt(sr, 4)
				vtArm := xalVtClearSyms(vt, xalCollectPatVars(pat, vmap, nil))
				return xalLetOk(
					(rg(func() any { if alTruthy(hasg) { return xalCheckI64vecExpr(guard, vtArm, fnName, vmap) }; return alCons(true, nil) }()))(),
					func() any {
						vtBody := func() any { if alTruthy(hasg) { return xalVtAddNzFromPred(guard, vtArm) }; return vtArm }()
						return xalLetOk(
							(rb(xalCheckI64vecList(body, vtBody, fnName, vmap)))(),
							xalCheckI64vecMatchClauses(alTail(clauses), vt, isMatch, fnName, vmap),
						)
					}(),
				)
			}
		} else {
			return xalLetOk(
				(rb(xalCheckI64vecList(alTail(cl), vt, fnName, vmap)))(),
				xalCheckI64vecMatchClauses(alTail(clauses), vt, isMatch, fnName, vmap),
			)
		}
	}
}

// Recursively verifies that every typed-vector op (`i64`/`i32`/`u8`/`f32`) has provable bounds, ranges, or matching lengths.
func xalCheckI64vecExpr(expr any, vt any, fnName any, vmap any) any {
	if vecp(expr) {
		return alCons(true, nil)
	} else if (!pairp(expr)) {
		return alCons(true, nil)
	} else {
		hd := alHead(expr)
		if (!symbolp(hd)) {
			if alTruthy(xalProperListP(expr)) {
				return xalCheckI64vecList(expr, vt, fnName, vmap)
			} else {
				return alCons(true, nil)
			}
		} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
			return alCons(true, nil)
		} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let")) || alEq(hd, alSym("let*"))) &&
			pairp(alTail(expr)) &&
			alTruthy(xalProperListP(alHead(alTail(expr))))) {
			return xalLetOk(
				(rb(xalCheckI64vecLetBinds(alHead(alTail(expr)), vt, vt, alEq(hd, alSym("let*")), fnName, vmap)))(),
				xalCheckI64vecList(alTail(alTail(expr)), rb, fnName, vmap),
			)
		} else if ((alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
			pairp(alTail(expr)) &&
			pairp(alTail(alTail(expr)))) {
			return xalLetOk(
				(rv(xalCheckI64vecExpr(nth(2, expr), vt, fnName, vmap)))(),
				func() any {
					vt1 := func() any { if alTruthy(xalProperListP(alHead(alTail(expr)))) { return xalVtClearSyms(vt, xalExtractBindSyms(alHead(alTail(expr)), nil)) }; return vt }()
					return xalCheckI64vecList(alTail(alTail(alTail(expr))), vt1, fnName, vmap)
				}(),
			)
		} else if (alEq(hd, alSym("lambda")) && pairp(alTail(expr))) {
			vt1 := func() any { if alTruthy(xalProperListP(alHead(alTail(expr)))) { return xalVtClearSyms(vt, xalExtractBindSyms(alHead(alTail(expr)), nil)) }; return vt }()
			rest := alTail(alTail(expr))
			body := func() any {
				if (pairp(rest) &&
					alTruthy(xalArrowSymP(alHead(rest))) &&
					pairp(alTail(rest)) &&
					pairp(alTail(alTail(rest)))) {
					return alTail(alTail(rest))
				} else {
					return rest
				}
			}()
			return xalCheckI64vecList(body, vt1, fnName, vmap)
		} else if (alEq(hd, alSym("if")) &&
			alTruthy(xalProperListP(expr)) &&
			((xalProperListLen(expr) == 3) || (xalProperListLen(expr) == 4))) {
			condE := nth(1, expr)
			return xalLetOk(
				(rc(xalCheckI64vecExpr(condE, vt, fnName, vmap)))(),
				func() any {
					rt := xalCheckI64vecExpr(nth(2, expr), xalVtAddNzFromPred(condE, vt), fnName, vmap)
					if (alHead(rt) == nil) {
						return rt
					} else if (xalProperListLen(expr) == 4) {
						return xalCheckI64vecExpr(
							nth(3, expr),
							xalVtAddNzFromPred([]any{alSym("not"), condE}, vt),
							fnName,
							vmap,
						)
					} else {
						return alCons(true, nil)
					}
				}(),
			)
		} else if alEq(hd, alSym("cond")) {
			return xalCheckI64vecCond(alTail(expr), vt, fnName, vmap)
		} else if ((alEq(hd, alSym("match")) || alEq(hd, alSym("case"))) && pairp(alTail(expr))) {
			return xalLetOk(
				(rs(xalCheckI64vecExpr(alHead(alTail(expr)), vt, fnName, vmap)))(),
				xalCheckI64vecMatchClauses(alTail(alTail(expr)), vt, alEq(hd, alSym("match")), fnName, vmap),
			)
		} else if alTruthy(xalVecSafeOpP(hd)) {
			args := alTail(expr)
			ra := func() any { if alTruthy(xalProperListP(args)) { return xalCheckI64vecList(args, vt, fnName, vmap) }; return alCons(true, nil) }()
			if (alHead(ra) == nil) {
				return ra
			} else if (alTruthy(xalProperListP(args)) && alTruthy(xalVecSafeP(hd, args, vt))) {
				return alCons(true, nil)
			} else {
				return alCons(nil, alCat("Lean verify error: unsafe ", alStr(hd), " in ", fnName, " (missing provable bounds, range, or matching length guard)"))
			}
		} else {
			if alTruthy(xalProperListP(alTail(expr))) {
				return xalCheckI64vecList(alTail(expr), vt, fnName, vmap)
			} else {
				return alCons(true, nil)
			}
		}
	}
}

// Audits `requires` clauses for typed-vector safety while accumulating their predicate facts into `vt`.
func xalCheckI64vecReqs(reqs any, vt any, fnName any, vmap any) any {
	if (reqs == nil) {
		return alCons(true, vt)
	} else {
		return xalLetOk(
			(r(xalCheckI64vecExpr(alHead(reqs), vt, fnName, vmap)))(),
			xalCheckI64vecReqs(alTail(reqs), xalVtAddNzFromPred(alHead(reqs), vt), fnName, vmap),
		)
	}
}

// Worklist scan checking whether any expression references a typed-vector safe op so top-level i64-vec checking can skip irrelevant forms.
func xalHasVecSafeOpLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if pairp(expr) {
			hd := alHead(expr)
			tl := alTail(expr)
			if symbolp(hd) {
				if alTruthy(xalVecSafeOpP(hd)) {
					return true
				} else {
					return xalHasVecSafeOpLoop(func() any { if (tl == nil) { return rem }; return alCons(tl, rem) }())
				}
			} else if pairp(hd) {
				return xalHasVecSafeOpLoop(func() any { if (tl == nil) { return alCons(hd, rem) }; return alCons(hd, alCons(tl, rem)) }())
			} else {
				return xalHasVecSafeOpLoop(func() any { if (tl == nil) { return rem }; return alCons(tl, rem) }())
			}
		} else if vecp(expr) {
			return xalHasVecSafeOpLoop(rem)
		} else {
			return xalHasVecSafeOpLoop(rem)
		}
	}
}

// Runs the typed-vector soundness audit across every pure function's preconditions, body, postconditions, and measures.
func xalCheckI64vecDefuns(defuns any, smap any, dmap any, vmap any) any {
	if (defuns == nil) {
		return alCons(true, nil)
	} else {
		d := alHead(defuns)
		body := alAt(d, 2)
		reqs := alAt(d, 6)
		ens := alAt(d, 7)
		decs := alAt(d, 8)
		stk := xalRevAppend(reqs, xalRevAppend(ens, xalRevAppend(decs, body)))
		if (!alTruthy(xalHasVecSafeOpLoop(stk))) {
			return xalCheckI64vecDefuns(alTail(defuns), smap, dmap, vmap)
		} else {
			nm := alStr(alAt(d, 0))
			params := alAt(d, 1)
			ptypes := alAt(d, 3)
			retTy := alAt(d, 4)
			fnTparams := alAt(d, 12)
			smap1 := xalMapDelSyms(smap, fnTparams)
			dmap1 := xalMapDelSyms(dmap, fnTparams)
			retK := xalTypeKind(retTy, smap1, dmap1)
			allowBig := alAnd(pairp(retK), func() any { return xalnTagP(retK, alSym("struct")) })
			vt0 := xalBindI64ParamsOnly(params, ptypes, map[any]any{}, smap1, dmap1, allowBig)
			return xalLetOk(
				(vt(xalCheckI64vecReqs(reqs, vt0, nm, vmap)))(
					rb(xalCheckI64vecList(body, vt, nm, vmap)),
					re(xalCheckI64vecList(ens, vt, nm, vmap)),
					rd(xalCheckI64vecList(decs, vt, nm, vmap)),
				),
				xalCheckI64vecDefuns(alTail(defuns), smap, dmap, vmap),
			)
		}
	}
}

// Verify typed-vector safety across both sides of every parsed `law`, `bidi-law`, or `verify-theorem`.
func xalCheckI64vecLaws(laws any, vmap any) any {
	if (laws == nil) {
		return alCons(true, nil)
	} else {
		f := alHead(laws)
		return xalLetOk(
			(r(
				xalCheckI64vecList(
					[]any{nth(3, f), nth(4, f)},
					map[any]any{},
					alCat("law ", alStr(alHead(alTail(f)))),
					vmap,
				),
			))(),
			xalCheckI64vecLaws(alTail(laws), vmap),
		)
	}
}

// Verify typed-vector safety for non-declaration top-level expressions when a vector-safe op is present.
func xalCheckI64vecTopOther(topOther any, vmap any) any {
	if (topOther == nil) {
		return alCons(true, nil)
	} else {
		return xalLetOk(
			(r(xalCheckI64vecExpr(alHead(topOther), map[any]any{}, "top-level", vmap)))(),
			xalCheckI64vecTopOther(alTail(topOther), vmap),
		)
	}
}

// Run typed-vector safety verification across pre-parsed defuns, laws, and (when vector-safe ops appear) other top-level expressions.
func xalCheckI64vecParsed(defuns any, laws any, topOther any, tenv any) any {
	smap := xalTenvSmap(tenv)
	dmap := xalTenvDmap(tenv)
	vmap := xalTenvVmap(tenv)
	return xalLetOk(
		(rd(xalCheckI64vecDefuns(defuns, smap, dmap, vmap)))(rl(func() any { if (laws == nil) { return alCons(true, nil) }; return xalCheckI64vecLaws(laws, vmap) }())),
		func() any { if ((topOther == nil) || (!alTruthy(xalHasVecSafeOpLoop(topOther)))) { return alCons(true, nil) }; return xalCheckI64vecTopOther(topOther, vmap) }(),
	)
}

// Runs the typed-vector soundness audit across law sides and top-level pure expressions.
func xalCheckI64vecTopNondefuns(forms any, tmap any, vmap any) any {
	if (forms == nil) {
		return alCons(true, nil)
	} else {
		f := alHead(forms)
		if ((!(xalParseDefunFormWith(f, tmap) == nil)) ||
			(!(xalParseDefstructFormWith(f, tmap) == nil)) ||
			(!(xalParseDataForm(f) == nil)) ||
			(pairp(f) && (alTruthy(xalnTagP(f, alSym("export"))) || alTruthy(xalnTagP(f, alSym("type")))))) {
			return xalCheckI64vecTopNondefuns(alTail(forms), tmap, vmap)
		} else if (pairp(f) &&
			(alTruthy(xalnTagP(f, alSym("law"))) ||
				alTruthy(xalnTagP(f, alSym("bidi-law"))) ||
				alTruthy(xalnTagP(f, alSym("verify-theorem")))) &&
			(xalProperListLen(f) >= 5) &&
			symbolp(alHead(alTail(f)))) {
			return xalLetOk(
				(r(
					xalCheckI64vecList(
						[]any{nth(3, f), nth(4, f)},
						map[any]any{},
						alCat("law ", alStr(alHead(alTail(f)))),
						vmap,
					),
				))(),
				xalCheckI64vecTopNondefuns(alTail(forms), tmap, vmap),
			)
		} else {
			return xalLetOk(
				(r(xalCheckI64vecExpr(f, map[any]any{}, "top-level", vmap)))(),
				xalCheckI64vecTopNondefuns(alTail(forms), tmap, vmap),
			)
		}
	}
}

// Top-level soundness gate ensuring no typed-vector operation can trap due to unprovable bounds or length mismatch.
func xalCheckI64vecForms(defuns any, forms any, tmap any, tenv any) any {
	smap := xalTenvSmap(tenv)
	dmap := xalTenvDmap(tenv)
	vmap := xalTenvVmap(tenv)
	return xalLetOk(
		(rd(xalCheckI64vecDefuns(defuns, smap, dmap, vmap)))(),
		xalCheckI64vecTopNondefuns(forms, tmap, vmap),
	)
}

// Checks whether a byte is an ASCII letter or underscore allowed to start a module path segment.
func xalModSegStartP(c any) any {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Checks whether a byte is allowed inside a module path segment (alphanumeric, `_`, or `-`).
func xalModSegCharP(c any) any {
	return alOr(xalModSegStartP(c), func() any { return (((c >= 48) && (c <= 57)) || (c == 45)) })
}

// Verifies that every trailing character of a module segment satisfies `xal-mod-seg-char-p`.
func xalModValidSegLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(xalModSegCharP(alAt(s, i))) {
		return xalModValidSegLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Validates a single module alias or segment name (1–64 chars, valid start and body characters).
func xalModValidSegP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd(
				(alLen(s) >= 1),
				func() any {
					return alAnd(
						(alLen(s) <= 64),
						func() any {
							return alAnd(xalModSegStartP(alAt(s, 0)), func() any { return xalModValidSegLoop(s, 1, alLen(s)) })
						},
					)
				},
			)
		},
	)
}

// Validates a dot-separated module path, enforcing non-empty segments and at most 8 segments.
func xalModValidNameLoop(s any, i any, n any, segLen any, segCnt any) any {
	if (i >= n) {
		return ((segLen > 0) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if ((segLen == 0) || (segCnt >= 8)) {
				return nil
			} else {
				return xalModValidNameLoop(s, alWrap((i + 1)), n, 0, alWrap((segCnt + 1)))
			}
		} else if (segLen == 0) {
			if alTruthy(xalModSegStartP(c)) {
				return xalModValidNameLoop(s, alWrap((i + 1)), n, 1, segCnt)
			} else {
				return nil
			}
		} else if alTruthy(xalModSegCharP(c)) {
			return xalModValidNameLoop(s, alWrap((i + 1)), n, alWrap((segLen + 1)), segCnt)
		} else {
			return nil
		}
	}
}

// Validates a full dotted module name (1–64 chars, <= 8 segments) matching the compiler's module grammar.
func xalModValidNameP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd(
				(alLen(s) >= 1),
				func() any {
					return alAnd((alLen(s) <= 64), func() any { return xalModValidNameLoop(s, 0, alLen(s), 0, 1) })
				},
			)
		},
	)
}

// Fast pre-check detecting whether a file contains any top-level `(module ...)` or `(import ...)` forms.
func xalModHasFormsP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil)) && (!(alTruthy(xalnTagP(f, true))))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "module") || alEqual(hn, "import")) {
				return true
			} else {
				return xalModHasFormsP(alTail(forms))
			}
		} else {
			return xalModHasFormsP(alTail(forms))
		}
	}
}

// Ensures a module-local declaration/export symbol contains no `/` and returns its lowercased name.
func xalModCheckNoSlashSym(sym any, what any) any {
	if ((!symbolp(sym)) || (sym == nil) || alEq(sym, true)) {
		return alCons(nil, alCat("Module error: expected identifier for ", what))
	} else {
		s := alStr(sym)
		if (xalLastSlashLoop(s, 0, -1) >= 0) {
			return alCons(nil, alCat("Module error: identifier cannot contain '/': ", s))
		} else {
			return alCons(true, stringDowncase(s))
		}
	}
}

// Converts a list of symbols/strings into a lowercased membership map (e.g. generic type params).
func xalModStrListToMap(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xalModStrListToMap(alTail(xs), alPut(m, stringDowncase(alStr(alHead(xs))), true))
	}
}

// Adds bare or `(name type)` parameter symbols into a lowercased lexical-scope map.
func xalModSymListToStrMap(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		nm := func() any { if pairp(alHead(xs)) { return alHead(alHead(xs)) }; return alHead(xs) }()
		return xalModSymListToStrMap(
			alTail(xs),
			func() any { if symbolp(nm) { return alPut(m, stringDowncase(alStr(nm)), true) }; return m }(),
		)
	}
}

// Copies key-value entries from a source map into a destination map.
func xalModMergeMaps(dst any, srcKeys any, src any) any {
	if (srcKeys == nil) {
		return dst
	} else {
		return xalModMergeMaps(alPut(dst, alHead(srcKeys), alGet(src, alHead(srcKeys))), alTail(srcKeys), src)
	}
}

// Pre-scans a module body for `struct`/`defstruct`/`data`/`type` declarations to map local type names to generic arity.
func xalModCollectBodyTnames(body any, tmap any) any {
	if (body == nil) {
		return tmap
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil)) && (xalProperListLen(f) >= 2)) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type")) {
				hdr := xalParseTypeHeader(alHead(alTail(f)))
				if (!(hdr == nil)) {
					return xalModCollectBodyTnames(alTail(body), alPut(tmap, alHead(hdr), xalProperListLen(alTail(hdr))))
				} else {
					return xalModCollectBodyTnames(alTail(body), tmap)
				}
			} else {
				return xalModCollectBodyTnames(alTail(body), tmap)
			}
		} else {
			return xalModCollectBodyTnames(alTail(body), tmap)
		}
	}
}

// Extracts the field name symbol from either a bare field or typed `(field type)` specifier.
func xalModFieldNameSym(spec any) any {
	if pairp(spec) {
		return alHead(spec)
	} else {
		return spec
	}
}

// Registers a module struct's generated getter (`S-f`) and updater (`S-with-f`) names in the module defmap.
func xalModAddStructDefs(nstr any, fields any, defmap any) any {
	if (fields == nil) {
		return alCons(true, defmap)
	} else {
		return xalLetOk(
			(fnm(xalModCheckNoSlashSym(xalModFieldNameSym(alHead(fields)), alCat("field of struct ", nstr))))(),
			func() any {
				d1 := alPut(defmap, alCat(nstr, "-", fnm), true)
				d2 := alPut(d1, alCat(nstr, "-with-", fnm), true)
				return xalModAddStructDefs(nstr, alTail(fields), d2)
			}(),
		)
	}
}

// Registers a module ADT variant's generated field accessor names (`V-f`) in the module defmap.
func xalModAddDataVarDefs(vn any, fspecs any, defmap any) any {
	if (fspecs == nil) {
		return alCons(true, defmap)
	} else {
		return xalLetOk(
			(fr(xalModCheckNoSlashSym(xalModFieldNameSym(alHead(fspecs)), alCat("field of variant ", vn))))(),
			xalModAddDataVarDefs(vn, alTail(fspecs), alPut(defmap, alCat(vn, "-", fr), true)),
		)
	}
}

// Registers all variant constructors, predicates, field getters, and nullary/ctor tags for a module `data` form.
func xalModAddDataVars(tname any, vars any, defmap any, adtset any, mname any) any {
	if (vars == nil) {
		return alCons(true, alCons(defmap, adtset))
	} else {
		v := alHead(vars)
		vsym := func() any {
			if symbolp(v) {
				return v
			} else if pairp(v) {
				return alHead(v)
			} else {
				return nil
			}
		}()
		return xalLetOk(
			(vn(xalModCheckNoSlashSym(vsym, alCat("variant of ", tname))))(),
			func() any {
				fspecs := func() any {
					if symbolp(v) {
						return nil
					} else if alTruthy(xalProperListP(alTail(v))) {
						return alTail(v)
					} else {
						return nil
					}
				}()
				d1 := alPut(alPut(defmap, alCat(vn, "-p"), true), vn, true)
				return xalLetOk(
					(dr(xalModAddDataVarDefs(vn, fspecs, d1)))(),
					func() any {
						a1 := alPut(adtset, vn, func() any { if (fspecs == nil) { return alSym("nullary") }; return alSym("ctor") }())
						return xalModAddDataVars(tname, alTail(vars), dr, a1, mname)
					}(),
				)
			}(),
		)
	}
}

// Validates and collects exported symbol names from an `(export ...)` form inside a module.
func xalModAddExportsLoop(syms any, mname any, exps any) any {
	if (syms == nil) {
		return alCons(true, exps)
	} else {
		return xalLetOk(
			(sr(xalModCheckNoSlashSym(alHead(syms), alCat("export in module ", mname))))(),
			xalModAddExportsLoop(alTail(syms), mname, alCons(sr, exps)),
		)
	}
}

// Returns (cons t (vec (reverse exps) defmap typmap adtset (reverse imps))) or (cons nil err)
func xalModScanBody(body any, mname any, bodyTmap any, exps any, defmap any, typmap any, adtset any, imps any) any {
	if (body == nil) {
		return alCons(true, []any{reverse(exps), defmap, typmap, adtset, reverse(imps)})
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				return alCons(nil, "Module error: nested modules are not allowed")
			} else if alEqual(hn, "import") {
				imps1 := func() any {
					if (alTruthy(xalProperListP(f)) &&
						pairp(alTail(f)) &&
						symbolp(alHead(alTail(f))) &&
						(!(alHead(alTail(f)) == nil)) &&
						(!(alEq(alHead(alTail(f)), true)))) {
						return alCons(stringDowncase(alStr(alHead(alTail(f)))), imps)
					} else {
						return imps
					}
				}()
				return xalModScanBody(alTail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps1)
			} else if alEqual(hn, "export") {
				if (!alTruthy(xalProperListP(f))) {
					return alCons(nil, alCat("Module error: invalid export form in module ", mname))
				} else {
					return xalLetOk(
						(er(xalModAddExportsLoop(alTail(f), mname, exps)))(),
						xalModScanBody(alTail(body), mname, bodyTmap, er, defmap, typmap, adtset, imps),
					)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) >= 2))) {
					return alCons(nil, alCat("Module error: malformed ", hn, " in module ", mname))
				} else {
					return xalLetOk(
						hr(xalParseDefunHeaderChecked(alHead(alTail(f))))(nr(xalModCheckNoSlashSym(alAt(hr, 0), alCat(hn, " in module ", mname)))),
						xalModScanBody(
							alTail(body),
							mname,
							bodyTmap,
							exps,
							alPut(defmap, nr, true),
							typmap,
							adtset,
							imps,
						),
					)
				}
			} else if alEqual(hn, "defvar") {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) >= 2))) {
					return alCons(nil, alCat("Module error: malformed ", hn, " in module ", mname))
				} else {
					return xalLetOk(
						(nr(xalModCheckNoSlashSym(alHead(alTail(f)), alCat(hn, " in module ", mname))))(),
						xalModScanBody(
							alTail(body),
							mname,
							bodyTmap,
							exps,
							alPut(defmap, nr, true),
							typmap,
							adtset,
							imps,
						),
					)
				}
			} else if alEqual(hn, "type") {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) == 3))) {
					return alCons(nil, alCat("Type error: malformed type alias in module ", mname))
				} else {
					return xalLetOk(
						hr(xalParseTypeAliasHeaderChecked(alHead(alTail(f))))(aname(xalModCheckNoSlashSym(alHead(hr), alCat("type alias in module ", mname)))),
						xalModScanBody(
							alTail(body),
							mname,
							bodyTmap,
							exps,
							alPut(defmap, aname, true),
							alPut(typmap, aname, xalProperListLen(alTail(hr))),
							adtset,
							imps,
						),
					)
				}
			} else if (alEqual(hn, "law") || alEqual(hn, "bidi-law") || alEqual(hn, "verify-theorem")) {
				if (alTruthy(xalProperListP(f)) && (xalProperListLen(f) >= 5)) {
					return xalLetOk(
						(nr(xalModCheckNoSlashSym(alHead(alTail(f)), alCat(hn, " in module ", mname))))(),
						xalModScanBody(alTail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps),
					)
				} else {
					return xalModScanBody(alTail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps)
				}
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				if (!(alTruthy(xalProperListP(f)) && pairp(alTail(f)))) {
					return alCons(nil, alCat("Module error: invalid struct in module ", mname))
				} else {
					hdr := xalParseTypeHeader(alHead(alTail(f)))
					if (hdr == nil) {
						return alCons(nil, alCat("Module error: invalid struct header in module ", mname))
					} else {
						return xalLetOk(
							(sname(xalModCheckNoSlashSym(alHead(hdr), alCat("struct in module ", mname))))(),
							func() any {
								tparams := alTail(hdr)
								fields := xalDefstructRawFieldsWith(alTail(alTail(f)), bodyTmap, tparams)
								pres := xalParseParamList(fields)
								if ((alHead(pres) == nil) || (!(alAt(alTail(pres), 3) == nil))) {
									return alCons(nil, alCat("Module error: invalid struct fields in ", sname))
								} else {
									d0 := alPut(alPut(alPut(defmap, alCat(sname, "-p"), true), alCat("make-", sname), true), sname, true)
									return xalLetOk(
										(dr(xalModAddStructDefs(sname, fields, d0)))(),
										xalModScanBody(
											alTail(body),
											mname,
											bodyTmap,
											exps,
											dr,
											alPut(typmap, sname, xalProperListLen(tparams)),
											adtset,
											imps,
										),
									)
								}
							}(),
						)
					}
				}
			} else if alEqual(hn, "data") {
				if (!(alTruthy(xalProperListP(f)) && pairp(alTail(f)))) {
					return alCons(nil, alCat("Module error: invalid data type in module ", mname))
				} else {
					hdr := xalParseTypeHeader(alHead(alTail(f)))
					if (hdr == nil) {
						return alCons(nil, alCat("Module error: invalid data header in module ", mname))
					} else {
						return xalLetOk(
							(tname(xalModCheckNoSlashSym(alHead(hdr), alCat("data type in module ", mname))))(),
							func() any {
								tparams := alTail(hdr)
								d0 := alPut(alPut(defmap, alCat(tname, "-p"), true), tname, true)
								return xalLetOk(
									(vr(xalModAddDataVars(tname, alTail(alTail(f)), d0, adtset, mname)))(),
									xalModScanBody(
										alTail(body),
										mname,
										bodyTmap,
										exps,
										alHead(vr),
										alPut(typmap, tname, xalProperListLen(tparams)),
										alTail(vr),
										imps,
									),
								)
							}(),
						)
					}
				}
			} else {
				return xalModScanBody(alTail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps)
			}
		} else {
			return xalModScanBody(alTail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps)
		}
	}
}

// Verifies that every symbol listed in a module's `(export ...)` clauses is actually defined in that module.
func xalModVerifyExports(exps any, defmap any, mname any, acc any) any {
	if (exps == nil) {
		return alCons(true, acc)
	} else {
		e := alHead(exps)
		if (!(alHas(defmap, e))) {
			return alCons(nil, alCat("Module error: exported symbol ", e, " is not defined in module ", mname))
		} else {
			return xalModVerifyExports(alTail(exps), defmap, mname, alPut(acc, e, true))
		}
	}
}

// Module record in modmap: (vec expmap defmap typmap adtset imps)
func xalModCollectLoop(forms any, topSymTmap any, modmap any, modOrder any, topdefs any, toptypes any, topadt any) any {
	if (forms == nil) {
		return alCons(true, []any{modmap, reverse(modOrder), topdefs, toptypes, topadt})
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				if ((!alTruthy(xalProperListP(f))) ||
					(!pairp(alTail(f))) ||
					(!symbolp(alHead(alTail(f)))) ||
					(alHead(alTail(f)) == nil) ||
					alEq(alHead(alTail(f)), true)) {
					return alCons(nil, "Module error: expected (module name ...)")
				} else {
					mname := stringDowncase(alStr(alHead(alTail(f))))
					if (!alTruthy(xalModValidNameP(mname))) {
						return alCons(nil, alCat("Module error: invalid module name ", alStr(alHead(alTail(f)))))
					} else if alHas(modmap, mname) {
						return alCons(nil, alCat("Module error: duplicate module ", mname))
					} else {
						body := alTail(alTail(f))
						bodyTmap := xalModCollectBodyTnames(body, topSymTmap)
						return xalLetOk(
							(sc(xalModScanBody(body, mname, bodyTmap, nil, map[any]any{}, map[any]any{}, map[any]any{}, nil)))(),
							func() any {
								exps := alAt(sc, 0)
								defmap := alAt(sc, 1)
								typmap := alAt(sc, 2)
								adtset := alAt(sc, 3)
								imps := alAt(sc, 4)
								return xalLetOk(
									(vr(xalModVerifyExports(exps, defmap, mname, map[any]any{})))(),
									func() any {
										mrec := []any{vr, defmap, typmap, adtset, imps}
										return xalModCollectLoop(
											alTail(forms),
											topSymTmap,
											alPut(modmap, mname, mrec),
											alCons(mname, modOrder),
											topdefs,
											toptypes,
											topadt,
										)
									}(),
								)
							}(),
						)
					}
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) >= 2))) {
					return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
				} else {
					return xalLetOk(
						hr(xalParseDefunHeaderChecked(alHead(alTail(f))))(nr(xalModCheckNoSlashSym(alAt(hr, 0), hn))),
						xalModCollectLoop(
							alTail(forms),
							topSymTmap,
							modmap,
							modOrder,
							alPut(topdefs, nr, true),
							toptypes,
							topadt,
						),
					)
				}
			} else if alEqual(hn, "defvar") {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) >= 2))) {
					return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
				} else {
					return xalLetOk(
						(nr(xalModCheckNoSlashSym(alHead(alTail(f)), hn)))(),
						xalModCollectLoop(
							alTail(forms),
							topSymTmap,
							modmap,
							modOrder,
							alPut(topdefs, nr, true),
							toptypes,
							topadt,
						),
					)
				}
			} else if alEqual(hn, "type") {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) == 3))) {
					return alCons(nil, "Type error: malformed type alias")
				} else {
					return xalLetOk(
						hr(xalParseTypeAliasHeaderChecked(alHead(alTail(f))))(aname(xalModCheckNoSlashSym(alHead(hr), "type alias"))),
						xalModCollectLoop(
							alTail(forms),
							topSymTmap,
							modmap,
							modOrder,
							topdefs,
							alPut(toptypes, aname, xalProperListLen(alTail(hr))),
							topadt,
						),
					)
				}
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				if (!(alTruthy(xalProperListP(f)) && pairp(alTail(f)))) {
					return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
				} else {
					hdr := xalParseTypeHeader(alHead(alTail(f)))
					if (hdr == nil) {
						return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
					} else {
						return xalLetOk(
							(sr(xalModCheckNoSlashSym(alHead(hdr), "struct")))(),
							xalModCollectLoop(
								alTail(forms),
								topSymTmap,
								modmap,
								modOrder,
								topdefs,
								alPut(toptypes, sr, xalProperListLen(alTail(hdr))),
								topadt,
							),
						)
					}
				}
			} else if alEqual(hn, "data") {
				if (!(alTruthy(xalProperListP(f)) && pairp(alTail(f)))) {
					return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
				} else {
					hdr := xalParseTypeHeader(alHead(alTail(f)))
					if (hdr == nil) {
						return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
					} else {
						return xalLetOk(
							(tr(xalModCheckNoSlashSym(alHead(hdr), "data")))(vr(xalModAddDataVars(tr, alTail(alTail(f)), topdefs, topadt, ""))),
							xalModCollectLoop(
								alTail(forms),
								topSymTmap,
								modmap,
								modOrder,
								alHead(vr),
								alPut(toptypes, tr, xalProperListLen(alTail(hdr))),
								alTail(vr),
							),
						)
					}
				}
			} else {
				return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
			}
		} else {
			return xalModCollectLoop(alTail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt)
		}
	}
}

// Formats a circular module import path (`a -> b -> a`) from the DFS active stack for error reporting.
func xalModFmtCycleLoop(active any, target any, acc any) any {
	if (active == nil) {
		return xalJoin(alCons(target, acc), " -> ")
	} else {
		m := alHead(active)
		if alEqual(m, target) {
			return xalJoin(alCons(m, acc), " -> ")
		} else {
			return xalModFmtCycleLoop(alTail(active), target, alCons(m, acc))
		}
	}
}

// Pushes known imported module names onto the cycle-detection DFS stack.
func xalModPushCycleDeps(imps any, modmap any, stk any) any {
	if (imps == nil) {
		return stk
	} else {
		imp := alHead(imps)
		if alHas(modmap, imp) {
			return xalModPushCycleDeps(alTail(imps), modmap, alCons(alCons(alSym("visit"), imp), stk))
		} else {
			return xalModPushCycleDeps(alTail(imps), modmap, stk)
		}
	}
}

// Tail-recursive 3-color DFS over module imports that fails closed on circular module dependencies.
func xalModCycleDfsLoop(stk any, visiting any, active any, visited any, modmap any) any {
	if (stk == nil) {
		return alCons(true, nil)
	} else {
		fr := alHead(stk)
		rem := alTail(stk)
		tag := alHead(fr)
		mname := alTail(fr)
		if alEq(tag, alSym("finish")) {
			return xalModCycleDfsLoop(
				rem,
				alDel(visiting, mname),
				alTail(active),
				alPut(visited, mname, true),
				modmap,
			)
		} else if alHas(visited, mname) {
			return xalModCycleDfsLoop(rem, visiting, active, visited, modmap)
		} else if alHas(visiting, mname) {
			return alCons(nil, alCat("Module error: circular import detected: ", xalModFmtCycleLoop(active, mname, []any{mname})))
		} else {
			imps := alAt(alGet(modmap, mname), 4)
			st1 := alCons(alCons(alSym("finish"), mname), rem)
			st2 := xalModPushCycleDeps(reverse(imps), modmap, st1)
			return xalModCycleDfsLoop(st2, alPut(visiting, mname, true), alCons(mname, active), visited, modmap)
		}
	}
}

// Builds the initial DFS worklist of `(visit . mod-name)` frames in module declaration order.
func xalModInitCycleStk(modOrder any, acc any) any {
	if (modOrder == nil) {
		return reverse(acc)
	} else {
		return xalModInitCycleStk(alTail(modOrder), alCons(alCons(alSym("visit"), alHead(modOrder)), acc))
	}
}

// Checks the entire module dependency graph for circular imports before flattening.
func xalModCheckCycles(modOrder any, modmap any) any {
	return xalModCycleDfsLoop(xalModInitCycleStk(modOrder, nil), map[any]any{}, nil, map[any]any{}, modmap)
}

// Validates every symbol in an `(import mod :only (...))` list against the target module's export map.
func xalModParseOnlyList(syms any, tname any, expmap any, onlyset any) any {
	if (syms == nil) {
		return alCons(true, onlyset)
	} else {
		return xalLetOk(
			(s(xalModCheckNoSlashSym(alHead(syms), alCat(":only import of ", tname))))(),
			func() any { if (!(alHas(expmap, s))) { return alCons(nil, alCat("Module error: symbol ", s, " is not exported by module ", tname)) }; return xalModParseOnlyList(alTail(syms), tname, expmap, alPut(onlyset, s, true)) }(),
		)
	}
}

// Parses `:as` alias and `:only` filter options on an `(import ...)` declaration, rejecting duplicates/unknowns.
func xalModParseImpOpts(opts any, tname any, expmap any, alias any, onlyset any, hasonly any) any {
	if (opts == nil) {
		return alCons(true, []any{alias, onlyset, hasonly})
	} else {
		kw := alHead(opts)
		if (!symbolp(kw)) {
			return alCons(nil, alCat("Module error: invalid import option in import of ", tname))
		} else {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				if (!(alias == nil)) {
					return alCons(nil, alCat("Module error: duplicate :as option in import of ", tname))
				} else if ((!pairp(alTail(opts))) ||
					(!symbolp(alHead(alTail(opts)))) ||
					(alHead(alTail(opts)) == nil) ||
					alEq(alHead(alTail(opts)), true)) {
					return alCons(nil, alCat("Module error: invalid :as option in import of ", tname))
				} else {
					al := stringDowncase(alStr(alHead(alTail(opts))))
					if (!alTruthy(xalModValidSegP(al))) {
						return alCons(nil, alCat("Module error: invalid import alias ", alStr(alHead(alTail(opts)))))
					} else {
						return xalModParseImpOpts(alTail(alTail(opts)), tname, expmap, al, onlyset, hasonly)
					}
				}
			} else if alEqual(ks, ":only") {
				if (alTruthy(hasonly) ||
					(!pairp(alTail(opts))) ||
					(!alTruthy(xalProperListP(alHead(alTail(opts)))))) {
					return alCons(nil, alCat("Module error: invalid :only option in import of ", tname))
				} else {
					return xalLetOk(
						(xalModParseOnlyList(alHead(alTail(opts)), tname, expmap, map[any]any{}))(),
						xalModParseImpOpts(alTail(alTail(opts)), tname, expmap, alias, or, true),
					)
				}
			} else {
				return alCons(nil, alCat("Module error: unknown import option ", ks))
			}
		}
	}
}

// Binds unqualified imported names in scope while rejecting conflicts with local defs or other imports.
func xalModBindUnqualKeys(keys any, tname any, curmod any, localdefs any, unqual any) any {
	if (keys == nil) {
		return alCons(true, unqual)
	} else {
		k := alHead(keys)
		if ((!(curmod == nil)) && alHas(localdefs, k)) {
			return alCons(nil, alCat("Module error: ambiguous import of ", k, " conflicts with local definition in ", curmod))
		} else {
			prev := alGet(unqual, k)
			nq := alCat(tname, "/", k)
			if ((!(prev == nil)) && (!(alEqual(alTail(prev), nq)))) {
				return alCons(nil, alCat("Module error: ambiguous unqualified import of ", k, " from ", alHead(prev), " and ", tname))
			} else {
				return xalModBindUnqualKeys(
					alTail(keys),
					tname,
					curmod,
					localdefs,
					alPut(unqual, k, alCons(tname, nq)),
				)
			}
		}
	}
}

// Validates an `(import ...)` form (self-import, unknown module, alias clash) and updates unqualified/alias maps.
func xalModProcessImport(impform any, curmod any, localdefs any, unqual any, aliases any, modmap any) any {
	if ((!alTruthy(xalProperListP(impform))) ||
		(!pairp(alTail(impform))) ||
		(!symbolp(alHead(alTail(impform)))) ||
		(alHead(alTail(impform)) == nil) ||
		alEq(alHead(alTail(impform)), true)) {
		return alCons(nil, "Module error: invalid import declaration")
	} else {
		tname := stringDowncase(alStr(alHead(alTail(impform))))
		if (!alTruthy(xalModValidNameP(tname))) {
			return alCons(nil, alCat("Module error: invalid module name ", alStr(alHead(alTail(impform)))))
		} else if ((!(curmod == nil)) && alEqual(tname, curmod)) {
			return alCons(nil, alCat("Module error: module cannot import itself: ", curmod))
		} else if (!(alHas(modmap, tname))) {
			return alCons(nil, alCat("Module error: unknown module ", tname))
		} else {
			mrec := alGet(modmap, tname)
			expmap := alAt(mrec, 0)
			return xalLetOk(
				(op(xalModParseImpOpts(alTail(alTail(impform)), tname, expmap, nil, map[any]any{}, nil)))(),
				func() any {
					alias := alAt(op, 0)
					onlyset := alAt(op, 1)
					hasonly := alAt(op, 2)
					allowed := func() any { if alTruthy(hasonly) { return onlyset }; return expmap }()
					qallowed := func() any { if (alias == nil) { return expmap }; return allowed }()
					apfx := func() any { if (alias == nil) { return tname }; return alias }()
					aprev := alGet(aliases, apfx)
					if ((!(aprev == nil)) && (!(alEqual(alAt(aprev, 0), tname)))) {
						return alCons(nil, alCat("Module error: duplicate import alias ", apfx))
					} else {
						naliases := alPut(aliases, apfx, []any{tname, qallowed, expmap})
						if (alias == nil) {
							return xalLetOk(
								(ur(xalModBindUnqualKeys(mapKeys(allowed), tname, curmod, localdefs, unqual)))(),
								alCons(true, alCons(ur, naliases)),
							)
						} else {
							return alCons(true, alCons(unqual, naliases))
						}
					}
				}(),
			)
		}
	}
}

// env = (vec curmod defmap typmap adtset unqual aliases modmap tpset toptypes)
// Returns the generic arity of an exported type in a target module, or nil if absent or unexported.
func xalModTypeArityInMod(tmod any, nm any, modmap any) any {
	if (!(alHas(modmap, tmod))) {
		return nil
	} else {
		mrec := alGet(modmap, tmod)
		expmap := alAt(mrec, 0)
		typmap := alAt(mrec, 2)
		if (alHas(expmap, nm) && alHas(typmap, nm)) {
			return alGet(typmap, nm)
		} else {
			return nil
		}
	}
}

// Tests whether a name is an exported `struct` or `data` type of a given module.
func xalModIsExportedTypeP(tmod any, nm any, modmap any) any {
	return (!(xalModTypeArityInMod(tmod, nm, modmap) == nil))
}

// Tests whether a symbol name is recorded as a nullary ADT constructor in an `adtset` map.
func xalModIsNullaryAdtP(nm any, adtset any) any {
	return ((!(adtset == nil)) && alHas(adtset, nm) && alEq(alGet(adtset, nm), alSym("nullary")))
}

// Checks whether an unqualified match-pattern symbol resolves to a local or imported nullary ADT constructor.
func xalModIsAdtCtorP(nm any, unqual any, env any) any {
	curmod := alAt(env, 0)
	adtset := alAt(env, 3)
	modmap := alAt(env, 6)
	if ((!(curmod == nil)) && alTruthy(xalModIsNullaryAdtP(nm, adtset))) {
		return true
	} else if ((unqual == nil) || (!(alHas(unqual, nm)))) {
		return nil
	} else {
		tmod := alHead(alGet(unqual, nm))
		if (!(alHas(modmap, tmod))) {
			return nil
		} else {
			mrec := alGet(modmap, tmod)
			return alAnd(alHas(alAt(mrec, 0), nm), func() any { return xalModIsNullaryAdtP(nm, alAt(mrec, 3)) })
		}
	}
}

// Rewrites a value or type symbol to its canonical `mod/name` form, enforcing export/import visibility rules.
func xalModRwSym(s any, lex any, istype any, env any) any {
	if ((!symbolp(s)) || (s == nil) || alEq(s, true)) {
		return alCons(true, s)
	} else {
		nm := stringDowncase(alStr(s))
		if (alEqual(nm, "/") || alEqual(nm, "fx/") || alEqual(nm, "f64/")) {
			return alCons(true, s)
		} else if ((!(lex == nil)) && alHas(lex, nm)) {
			return alCons(true, s)
		} else {
			curmod := alAt(env, 0)
			defmap := alAt(env, 1)
			typmap := alAt(env, 2)
			unqual := alAt(env, 4)
			aliases := alAt(env, 5)
			modmap := alAt(env, 6)
			sl := xalLastSlashLoop(nm, 0, -1)
			if (sl >= 0) {
				pfx := alSub(nm, 0, sl)
				mem := alSub(nm, alWrap((sl + 1)), alLen(nm))
				if ((alLen(pfx) == 0) || (alLen(mem) == 0)) {
					return alCons(nil, alCat("Module error: invalid qualified symbol ", nm))
				} else if (!(alHas(aliases, pfx))) {
					if (!(alHas(modmap, pfx))) {
						return alCons(nil, alCat("Module error: undefined alias ", pfx, " in ", nm))
					} else {
						expmap := alAt(alGet(modmap, pfx), 0)
						if (!(alHas(expmap, mem))) {
							return alCons(nil, alCat("Module error: symbol ", mem, " is not exported by module ", pfx))
						} else {
							return alCons(nil, alCat("Module error: module ", pfx, " is not imported for ", nm))
						}
					}
				} else {
					arec := alGet(aliases, pfx)
					tm := alAt(arec, 0)
					impAllowed := alAt(arec, 1)
					expAllowed := alAt(arec, 2)
					if (!(alHas(expAllowed, mem))) {
						return alCons(nil, alCat("Module error: symbol ", mem, " is not exported by module ", tm))
					} else if (!(alHas(impAllowed, mem))) {
						return alCons(nil, alCat("Module error: symbol ", mem, " is not imported from module ", tm))
					} else {
						return alCons(true, alSym(alCat(tm, "/", mem)))
					}
				}
			} else if alTruthy(istype) {
				if ((!(curmod == nil)) && (!(typmap == nil)) && alHas(typmap, nm)) {
					return alCons(true, alSym(alCat(curmod, "/", nm)))
				} else if ((!(unqual == nil)) && alHas(unqual, nm)) {
					uhit := alGet(unqual, nm)
					if alTruthy(xalModIsExportedTypeP(alHead(uhit), nm, modmap)) {
						return alCons(true, alSym(alTail(uhit)))
					} else {
						return alCons(true, s)
					}
				} else {
					return alCons(true, s)
				}
			} else if ((!(curmod == nil)) && (!(defmap == nil)) && alHas(defmap, nm)) {
				return alCons(true, alSym(alCat(curmod, "/", nm)))
			} else if ((!(unqual == nil)) && alHas(unqual, nm)) {
				return alCons(true, alSym(alTail(alGet(unqual, nm))))
			} else {
				return alCons(true, s)
			}
		}
	}
}

// Adds unqualified imported exported types and their generic arities to the active type-arity map.
func xalModCollectTypsUnqual(ks any, unqual any, modmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		tmod := alHead(alGet(unqual, k))
		ar := xalModTypeArityInMod(tmod, k, modmap)
		return xalModCollectTypsUnqual(
			alTail(ks),
			unqual,
			modmap,
			func() any { if (ar == nil) { return acc }; return alPut(acc, k, ar) }(),
		)
	}
}

// Combines top-level types, current-module types, and unqualified imported types into a unified type-arity map.
func xalModAllTypesEnv(env any) any {
	typmap := alAt(env, 2)
	unqual := alAt(env, 4)
	modmap := alAt(env, 6)
	toptypes := alAt(env, 8)
	base0 := func() any { if (toptypes == nil) { return map[any]any{} }; return toptypes }()
	base1 := func() any { if (typmap == nil) { return base0 }; return xalModMergeMaps(base0, mapKeys(typmap), typmap) }()
	return xalModCollectTypsUnqual(
		func() any { if (unqual == nil) { return nil }; return mapKeys(unqual) }(),
		unqual,
		modmap,
		base1,
	)
}

// Converts a string-keyed type-arity map into a symbol-keyed map for `xal-defstruct-raw-fields-with`.
func xalModToSymTmap(keys any, m any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		return xalModToSymTmap(alTail(keys), m, alPut(acc, alSym(k), alGet(m, k)))
	}
}

// Resolves the generic arity of a local, unqualified-imported, top-level, or alias-qualified type symbol.
func xalModTypeAritySym(t0 any, env any) any {
	if ((!symbolp(t0)) || (t0 == nil) || alEq(t0, true)) {
		return nil
	} else {
		nm := stringDowncase(alStr(t0))
		sl := xalLastSlashLoop(nm, 0, -1)
		modmap := alAt(env, 6)
		if (sl >= 0) {
			pfx := alSub(nm, 0, sl)
			mem := alSub(nm, alWrap((sl + 1)), alLen(nm))
			aliases := alAt(env, 5)
			if ((alLen(pfx) > 0) && (alLen(mem) > 0) && (!(aliases == nil)) && alHas(aliases, pfx)) {
				arec := alGet(aliases, pfx)
				tm := alAt(arec, 0)
				if alHas(alAt(arec, 1), mem) {
					return xalModTypeArityInMod(tm, mem, modmap)
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			tpset := alAt(env, 7)
			typmap := alAt(env, 2)
			unqual := alAt(env, 4)
			toptypes := alAt(env, 8)
			if ((!(tpset == nil)) && alHas(tpset, nm)) {
				return 0
			} else if ((!(typmap == nil)) && alHas(typmap, nm)) {
				return alGet(typmap, nm)
			} else if ((!(unqual == nil)) && alHas(unqual, nm)) {
				return xalModTypeArityInMod(alHead(alGet(unqual, nm)), nm, modmap)
			} else if ((!(toptypes == nil)) && alHas(toptypes, nm)) {
				return alGet(toptypes, nm)
			} else {
				return nil
			}
		}
	}
}

// Validates a list of type arguments against the module flattener's visibility environment.
func xalModTypeExprListP(xs any, env any, allowBang any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xalModTypeExprPWith(alHead(xs), env, allowBang, true))) {
		return xalModTypeExprListP(alTail(xs), env, allowBang)
	} else {
		return nil
	}
}

// Recognizes built-in and module-visible user type expressions while enforcing `!` and type-arg placement rules.
func xalModTypeExprPWith(expr any, env any, allowBang any, inArg any) any {
	if (expr == nil) {
		return (inArg == nil)
	} else if symbolp(expr) {
		if (alEq(expr, true) || alEq(expr, alSym("_"))) {
			return (inArg == nil)
		} else if alTruthy(xalSymBangP(expr)) {
			return alAnd(allowBang, func() any { return xalKnownTypeSymP(expr) })
		} else {
			ar := xalModTypeAritySym(expr, env)
			return alOr(xalKnownTypeSymP(expr), func() any { return ((!(ar == nil)) && (ar == 0)) })
		}
	} else if (pairp(expr) &&
		alTruthy(xalProperListP(expr)) &&
		symbolp(alHead(expr)) &&
		(!(alHead(expr) == nil)) &&
		(!(alTruthy(xalnTagP(expr, true))))) {
		hd := alHead(expr)
		args := alTail(expr)
		hasBang := xalSymBangP(hd)
		s := xalUnbangTypeStr(hd)
		n := xalProperListLen(args)
		if alTruthy(hasBang) {
			return alAnd(
				allowBang,
				func() any {
					return func() any {
						if alEqual(s, "vec") {
							return alAnd((n == 1), func() any { return xalModTypeExprPWith(alHead(args), env, nil, true) })
						} else if alEqual(s, "map") {
							return alAnd((n == 2), func() any { return xalModTypeExprListP(args, env, nil) })
						} else {
							return nil
						}
					}()
				},
			)
		} else if (alEqual(s, "list") ||
			alEqual(s, "vec") ||
			alEqual(s, "pvec") ||
			alEqual(s, "?") ||
			alEqual(s, "future")) {
			return alAnd((n == 1), func() any { return xalModTypeExprPWith(alHead(args), env, nil, true) })
		} else if (alEqual(s, "map") || alEqual(s, "pair")) {
			return alAnd((n == 2), func() any { return xalModTypeExprListP(args, env, nil) })
		} else if (alEqual(s, "values") || alEqual(s, "tuple")) {
			return alAnd((n >= 1), func() any { return xalModTypeExprListP(args, env, nil) })
		} else if alEqual(s, "struct") {
			return alAnd(
				(n == 1),
				func() any {
					return alAnd(
						symbolp(alHead(args)),
						func() any {
							return alAnd(
								(!(alHead(args) == nil)),
								func() any {
									return alAnd(
										(!(alEq(alHead(args), true))),
										func() any {
											return alAnd(
												(!alTruthy(xalKnownTypeSymP(alHead(args)))),
												func() any {
													return func() any {
														ar := xalModTypeAritySym(alHead(args), env)
														return ((!(ar == nil)) && (ar == 0))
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
		} else if (alEqual(s, "fn") || alEqual(s, "function")) {
			return alAnd(
				((n == 2) || (n == 3)),
				func() any {
					return alAnd(
						xalProperListP(alHead(args)),
						func() any {
							return alAnd(
								xalModTypeExprListP(alHead(args), env, nil),
								func() any {
									return alAnd(
										xalModTypeExprPWith(alHead(alTail(args)), env, nil, true),
										func() any {
											return alOr((n == 2), func() any { return xalFnEffSpecShapeP(nth(2, args)) })
										},
									)
								},
							)
						},
					)
				},
			)
		} else {
			ar := xalModTypeAritySym(hd, env)
			return alAnd(
				(!(ar == nil)),
				func() any {
					return alAnd(
						(ar > 0),
						func() any {
							return alAnd((n == ar), func() any { return xalModTypeExprListP(args, env, nil) })
						},
					)
				},
			)
		}
	} else {
		return nil
	}
}

// Recognizes top-level built-in and module-visible user type expressions so return refinements split accurately.
func xalModTypeExprP(expr any, env any) any {
	return xalModTypeExprPWith(expr, env, true, nil)
}

// Alias delegating module-aware type-expression recognition to `xal-mod-type-expr-p`.
func xalModLooksLikeTypeP(expr any, env any) any {
	return xalModTypeExprP(expr, env)
}

// Tail-recursive type rewriter: returns (cons t new-type) or (cons nil err)
// CPS helper initiating tail-recursive rewriting over a list of type-expression components.
func xalModRwTypeList(xs any, tpset any, env any, kstk any) any {
	if (xs == nil) {
		return xalModRwTypeCont(alCons(true, nil), tpset, env, kstk)
	} else {
		return xalModRwTypeEval(alHead(xs), tpset, env, alCons([]any{nil, alTail(xs)}, kstk))
	}
}

// CPS evaluator rewriting type symbols in a type expression while leaving `!`-prefixed linear types intact.
func xalModRwTypeEval(texpr any, tpset any, env any, kstk any) any {
	if symbolp(texpr) {
		if ((texpr == nil) || alEq(texpr, true)) {
			return xalModRwTypeCont(alCons(true, texpr), tpset, env, kstk)
		} else {
			s := alStr(texpr)
			if ((alLen(s) > 0) && (alAt(s, 0) == 33)) {
				return xalModRwTypeCont(alCons(true, texpr), tpset, env, kstk)
			} else {
				return xalModRwTypeCont(xalModRwSym(texpr, tpset, true, env), tpset, env, kstk)
			}
		}
	} else if (pairp(texpr) && alTruthy(xalProperListP(texpr))) {
		return xalModRwTypeList(texpr, tpset, env, kstk)
	} else {
		return xalModRwTypeCont(alCons(true, texpr), tpset, env, kstk)
	}
}

// CPS continuation reconstructing rewritten compound type lists without recursion depth limits.
func xalModRwTypeCont(res any, tpset any, env any, kstk any) any {
	if (alHead(res) == nil) {
		return res
	} else if (kstk == nil) {
		return res
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		ndone := alCons(alTail(res), alAt(fr, 0))
		todo := alAt(fr, 1)
		if (todo == nil) {
			return xalModRwTypeCont(alCons(true, reverse(ndone)), tpset, env, rem)
		} else {
			return xalModRwTypeEval(alHead(todo), tpset, env, alCons([]any{ndone, alTail(todo)}, rem))
		}
	}
}

// Rewrites all module-local and imported type names inside a type expression into qualified `mod/type` symbols.
func xalModRwType(texpr any, tpset any, env any) any {
	effTp := func() any { if (tpset == nil) { return alAt(env, 7) }; return tpset }()
	return xalModRwTypeEval(texpr, effTp, env, nil)
}

// Tail-recursive match-pattern rewriter: returns (cons t (cons new-pat pvars)) or (cons nil err)
func xalModPatEval(pat any, headp any, env any, pvars any, kstk any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return xalModPatCont(alCons(true, pat), pvars, env, kstk)
	} else if symbolp(pat) {
		sn := stringDowncase(alStr(pat))
		if alEqual(sn, "_") {
			return xalModPatCont(alCons(true, pat), pvars, env, kstk)
		} else if alTruthy(headp) {
			return xalModPatCont(xalModRwSym(pat, nil, nil, env), pvars, env, kstk)
		} else if ((xalLastSlashLoop(sn, 0, -1) >= 0) || alTruthy(xalModIsAdtCtorP(sn, alAt(env, 4), env))) {
			return xalModPatCont(xalModRwSym(pat, nil, nil, env), pvars, env, kstk)
		} else {
			return xalModPatCont(alCons(true, pat), alPut(pvars, sn, true), env, kstk)
		}
	} else if ((!pairp(pat)) || (!alTruthy(xalProperListP(pat)))) {
		return xalModPatCont(alCons(true, pat), pvars, env, kstk)
	} else {
		hd := alHead(pat)
		if ((!symbolp(hd)) || (hd == nil) || alEq(hd, true)) {
			return xalModPatCont(alCons(true, pat), pvars, env, kstk)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xalModPatCont(alCons(true, pat), pvars, env, kstk)
			} else {
				return xalLetOk(
					(hdr(func() any { if (alEqual(hn, "cons") || alEqual(hn, "vec") || alEqual(hn, "list") || alEqual(hn, "or")) { return alCons(true, hd) }; return xalModRwSym(hd, nil, nil, env) }()))(),
					xalModPatList(alTail(pat), env, pvars, alCons([]any{0, hdr, nil}, kstk)),
				)
			}
		}
	}
}

// CPS helper rewriting sub-patterns of a compound `match` pattern while collecting bound pattern vars.
func xalModPatList(xs any, env any, pvars any, kstk any) any {
	if (xs == nil) {
		return xalModPatCont(alCons(true, nil), pvars, env, kstk)
	} else {
		return xalModPatEval(alHead(xs), nil, env, pvars, alCons([]any{1, nil, alTail(xs)}, kstk))
	}
}

// CPS continuation reassembling rewritten `match` patterns and threading collected pattern variables.
func xalModPatCont(res any, pvars any, env any, kstk any) any {
	if (alHead(res) == nil) {
		return res
	} else if (kstk == nil) {
		return alCons(true, alCons(alTail(res), pvars))
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		tag := alAt(fr, 0)
		if (tag == 0) {
			return xalModPatCont(alCons(true, alCons(alAt(fr, 1), alTail(res))), pvars, env, rem)
		} else {
			ndone := alCons(alTail(res), alAt(fr, 1))
			todo := alAt(fr, 2)
			if (todo == nil) {
				return xalModPatCont(alCons(true, reverse(ndone)), pvars, env, rem)
			} else {
				return xalModPatEval(alHead(todo), nil, env, pvars, alCons([]any{1, ndone, alTail(todo)}, rem))
			}
		}
	}
}

// Rewrites type annotations on typed `bind`/`mv-let` binders `(x T)` while preserving bare variable symbols.
func xalModRwMvBinders(bnds any, tpset any, env any, acc any) any {
	if (bnds == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(bnds)
		if (pairp(b) && alTruthy(xalProperListP(b)) && (xalProperListLen(b) == 2) && symbolp(alHead(b))) {
			return xalLetOk(
				(tr(xalModRwType(alHead(alTail(b)), tpset, env)))(),
				xalModRwMvBinders(alTail(bnds), tpset, env, alCons([]any{alHead(b), tr}, acc)),
			)
		} else {
			return xalModRwMvBinders(alTail(bnds), tpset, env, alCons(b, acc))
		}
	}
}

// Rewrites any type annotation on a `let`/`let*` binding LHS `(x ty)` without qualifying the bound variable name.
func xalModRwBndPair(b any, tpset any, env any) any {
	if (!pairp(b)) {
		return alCons(true, b)
	} else {
		lhs := alHead(b)
		if (pairp(lhs) &&
			alTruthy(xalProperListP(lhs)) &&
			pairp(alTail(lhs)) &&
			(alTail(alTail(lhs)) == nil)) {
			return xalLetOk(
				(tr(xalModRwType(alHead(alTail(lhs)), tpset, env)))(),
				alCons(true, []any{alHead(lhs), tr}),
			)
		} else {
			return alCons(true, lhs)
		}
	}
}

// Extracts the lowercased bound variable name from a bare or typed `let` binding LHS.
func xalModBndVarName(lhs any) any {
	s := func() any { if pairp(lhs) { return alHead(lhs) }; return lhs }()
	if (symbolp(s) && (!(s == nil)) && (!(alEq(s, true)))) {
		return stringDowncase(alStr(s))
	} else {
		return nil
	}
}

// Adds all variable names from a parallel `let` binding list into the lexical-shadowing map.
func xalModAddBndsLex(bnds any, lex any) any {
	if (bnds == nil) {
		return lex
	} else {
		b := alHead(bnds)
		vn := func() any { if pairp(b) { return xalModBndVarName(alHead(b)) }; return nil }()
		return xalModAddBndsLex(
			alTail(bnds),
			func() any { if (vn == nil) { return lex }; return alPut(lex, vn, true) }(),
		)
	}
}

// Rewrites parameter type annotations and refinement predicates in a function or lambda parameter list.
func xalModRwParamsLoop(ps any, lex any, env any, acc any) any {
	if (ps == nil) {
		return alCons(true, alCons(reverse(acc), lex))
	} else if (!pairp(ps)) {
		return alCons(nil, "Module error: malformed parameter list")
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xalModRwParamsLoop(alTail(ps), lex, env, alCons(p, acc))
		} else if (pairp(p) && alTruthy(xalProperListP(p)) && (xalProperListLen(p) == 2)) {
			return xalLetOk(
				(tr(xalModRwType(alHead(alTail(p)), nil, env)))(),
				xalModRwParamsLoop(alTail(ps), lex, env, alCons([]any{alHead(p), tr}, acc)),
			)
		} else if (pairp(p) && alTruthy(xalProperListP(p)) && (xalProperListLen(p) == 3)) {
			return xalLetOk(
				(tr(xalModRwType(alHead(alTail(p)), nil, env)))(pr(xalModRwExprEval(nth(2, p), lex, env, nil))),
				xalModRwParamsLoop(alTail(ps), lex, env, alCons([]any{alHead(p), tr, pr}, acc)),
			)
		} else {
			return xalModRwParamsLoop(alTail(ps), lex, env, alCons(p, acc))
		}
	}
}

// Extends lexical scope with parameter names before rewriting their type annotations and refinement clauses.
func xalModRwParams(ps any, lex any, env any) any {
	nlex := func() any {
		if alTruthy(xalProperListP(ps)) {
			return xalModSymListToStrMap(ps, func() any { if (lex == nil) { return map[any]any{} }; return lex }())
		} else if (lex == nil) {
			return map[any]any{}
		} else {
			return lex
		}
	}()
	return xalModRwParamsLoop(ps, nlex, env, nil)
}

// Tail-recursive expression rewriter: returns (cons t new-expr) or (cons nil err)
// CPS helper rewriting a list of expressions under a shared lexical environment.
func xalModRwExprList(xs any, lex any, env any, kstk any) any {
	if (xs == nil) {
		return xalModRwExprCont(alCons(true, nil), lex, env, kstk)
	} else {
		return xalModRwExprEval(alHead(xs), lex, env, alCons([]any{0, nil, alTail(xs), lex}, kstk))
	}
}

// CPS helper rewriting each `cond` clause's test and body expressions in sequence.
func xalModRwCondStep(cls any, ndone any, lex any, env any, kstk any) any {
	if (cls == nil) {
		return xalModRwExprCont(alCons(true, reverse(ndone)), lex, env, kstk)
	} else {
		cl0 := alHead(cls)
		if (pairp(cl0) && alTruthy(xalProperListP(cl0))) {
			return xalModRwExprList(cl0, lex, env, alCons([]any{5, ndone, alTail(cls), lex}, kstk))
		} else {
			return alCons(nil, "Module error: malformed cond clause")
		}
	}
}

// CPS helper rewriting `case` clause bodies while leaving quoted datum key lists untouched.
func xalModRwCaseStep(cls any, ndone any, lex any, env any, kstk any) any {
	if (cls == nil) {
		return xalModRwExprCont(alCons(true, reverse(ndone)), lex, env, kstk)
	} else {
		cl0 := alHead(cls)
		if (pairp(cl0) && alTruthy(xalProperListP(cl0))) {
			return xalModRwExprList(
				alTail(cl0),
				lex,
				env,
				alCons([]any{7, ndone, alTail(cls), alHead(cl0), lex}, kstk),
			)
		} else {
			return alCons(nil, "Module error: malformed case clause")
		}
	}
}

// CPS helper rewriting `match` arm patterns, optional `:when` guards, and bodies under pattern-extended lexical scope.
func xalModRwMatchStep(cls any, ndone any, lex any, env any, kstk any) any {
	if (cls == nil) {
		return xalModRwExprCont(alCons(true, reverse(ndone)), lex, env, kstk)
	} else {
		cl0 := alHead(cls)
		sr := xalSplitMatchClause(cl0)
		if (alAt(sr, 0) == nil) {
			return alCons(nil, "Module error: malformed match clause")
		} else {
			pat := alAt(sr, 1)
			hasg := alAt(sr, 2)
			guard := alAt(sr, 3)
			body := alAt(sr, 4)
			return xalLetOk(
				(pr(
					xalModPatEval(
						pat,
						nil,
						env,
						func() any { if (lex == nil) { return map[any]any{} }; return lex }(),
						nil,
					),
				))(),
				func() any {
					npat := alHead(pr)
					clex := alTail(pr)
					if alTruthy(hasg) {
						return xalModRwExprEval(
							guard,
							clex,
							env,
							alCons([]any{9, ndone, alTail(cls), npat, body, clex, lex}, kstk),
						)
					} else {
						return xalModRwExprList(
							body,
							clex,
							env,
							alCons([]any{8, ndone, alTail(cls), npat, nil, nil, lex}, kstk),
						)
					}
				}(),
			)
		}
	}
}

// CPS expression rewriter qualifying module/imported references while respecting lexical shadowing and special forms.
func xalModRwExprEval(expr any, lex any, env any, kstk any) any {
	if vecp(expr) {
		return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
	} else if (!pairp(expr)) {
		if symbolp(expr) {
			return xalModRwExprCont(xalModRwSym(expr, lex, nil, env), lex, env, kstk)
		} else {
			return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
		}
	} else if (!alTruthy(xalProperListP(expr))) {
		return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if ((!symbolp(hd)) || (hd == nil) || alEq(hd, true)) {
			return xalModRwExprList(expr, lex, env, kstk)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
			} else if alEqual(hn, "module") {
				return alCons(nil, "Module error: module must be at top level")
			} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
				if ((!pairp(args)) || (!alTruthy(xalProperListP(alHead(args))))) {
					return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
				} else {
					bnds := alHead(args)
					body := alTail(args)
					if (bnds == nil) {
						return xalModRwExprList(body, lex, env, alCons([]any{1, []any{hd, nil}}, kstk))
					} else {
						b0 := alHead(bnds)
						if (!(pairp(b0) && alTruthy(xalProperListP(b0)) && (xalProperListLen(b0) == 2))) {
							return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
						} else {
							return xalLetOk(
								(lr(xalModRwBndPair(b0, nil, env)))(),
								xalModRwExprEval(
									alHead(alTail(b0)),
									lex,
									env,
									alCons([]any{2, hd, nil, alTail(bnds), body, lr, lex, alEqual(hn, "let*"), lex}, kstk),
								),
							)
						}
					}
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((!pairp(args)) || (!pairp(alTail(args))) || (!alTruthy(xalProperListP(alHead(args))))) {
					return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
				} else {
					return xalLetOk(
						(nbnds(xalModRwMvBinders(alHead(args), nil, env, nil)))(),
						func() any {
							nlex := xalModSymListToStrMap(
								nbnds,
								func() any { if (lex == nil) { return map[any]any{} }; return lex }(),
							)
							return xalModRwExprEval(
								alHead(alTail(args)),
								lex,
								env,
								alCons([]any{3, hd, nbnds, alTail(alTail(args)), nlex}, kstk),
							)
						}(),
					)
				}
			} else if alEqual(hn, "lambda") {
				if (!pairp(args)) {
					return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
				} else {
					return xalLetOk(
						(pr(xalModRwParams(alHead(args), lex, env)))(),
						func() any {
							nparams := alHead(pr)
							nlex := alTail(pr)
							rest := alTail(args)
							if (pairp(rest) &&
								alTruthy(xalArrowSymP(alHead(rest))) &&
								pairp(alTail(rest)) &&
								pairp(alTail(alTail(rest)))) {
								return xalLetOk(
									(rt(xalModRwType(alHead(alTail(rest)), nil, env)))(),
									xalModRwExprList(
										alTail(alTail(rest)),
										nlex,
										env,
										alCons([]any{1, []any{hd, nparams, alHead(rest), rt}}, kstk),
									),
								)
							} else {
								return xalModRwExprList(rest, nlex, env, alCons([]any{1, []any{hd, nparams}}, kstk))
							}
						}(),
					)
				}
			} else if alEqual(hn, "case") {
				if (!pairp(args)) {
					return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
				} else {
					return xalModRwExprEval(alHead(args), lex, env, alCons([]any{4, hd, alTail(args), lex}, kstk))
				}
			} else if alEqual(hn, "cond") {
				return xalModRwCondStep(args, nil, lex, env, alCons([]any{1, []any{hd}}, kstk))
			} else if alEqual(hn, "match") {
				if (!pairp(args)) {
					return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
				} else {
					return xalModRwExprEval(alHead(args), lex, env, alCons([]any{6, hd, alTail(args), lex}, kstk))
				}
			} else if (alEqual(hn, "if") ||
				alEqual(hn, "and") ||
				alEqual(hn, "or") ||
				alEqual(hn, "progn") ||
				alEqual(hn, "while") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "values") ||
				alEqual(hn, "future") ||
				alEqual(hn, "->>")) {
				return xalModRwExprList(args, lex, env, alCons([]any{1, []any{hd}}, kstk))
			} else if (alEqual(hn, "setq") || alEqual(hn, "defvar")) {
				if (!pairp(args)) {
					return xalModRwExprCont(alCons(true, expr), lex, env, kstk)
				} else {
					return xalLetOk(
						(vr(xalModRwSym(alHead(args), lex, nil, env)))(),
						xalModRwExprList(alTail(args), lex, env, alCons([]any{1, []any{hd, vr}}, kstk)),
					)
				}
			} else {
				return xalLetOk(
					(hr(xalModRwSym(hd, lex, nil, env)))(),
					xalModRwExprList(args, lex, env, alCons([]any{1, []any{hr}}, kstk)),
				)
			}
		}
	}
}

// CPS continuation machine reassembling rewritten expressions across list, `let`/`let*`, `bind`, `case`, `cond`, and `match` frames.
func xalModRwExprCont(res any, lex any, env any, kstk any) any {
	if (alHead(res) == nil) {
		return res
	} else if (kstk == nil) {
		return res
	} else {
		val := alTail(res)
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alAt(fr, 0)
		__xar_case_k := kind
		switch __xar_case_k {
		case 0:
			ndone := alCons(val, alAt(fr, 1))
			todo := alAt(fr, 2)
			clex := alAt(fr, 3)
			if (todo == nil) {
				return xalModRwExprCont(alCons(true, reverse(ndone)), lex, env, rem)
			} else {
				return xalModRwExprEval(alHead(todo), clex, env, alCons([]any{0, ndone, alTail(todo), clex}, rem))
			}
		case 1:
			return xalModRwExprCont(alCons(true, xalAppendFast(alAt(fr, 1), val)), lex, env, rem)
		case 2:
			hd := alAt(fr, 1)
			ndone := alCons([]any{alAt(fr, 5), val}, alAt(fr, 2))
			btodo := alAt(fr, 3)
			body := alAt(fr, 4)
			curlex := alAt(fr, 6)
			isstar := alAt(fr, 7)
			baselex := alAt(fr, 8)
			vn := xalModBndVarName(alAt(fr, 5))
			nextlex := func() any { if (alTruthy(isstar) && (!(vn == nil))) { return alPut(func() any { if (curlex == nil) { return map[any]any{} }; return curlex }(), vn, true) }; return curlex }()
			if (btodo == nil) {
				rbnds := reverse(ndone)
				flex := func() any {
					if alTruthy(isstar) {
						return nextlex
					} else {
						return xalModAddBndsLex(
							rbnds,
							func() any { if (baselex == nil) { return map[any]any{} }; return baselex }(),
						)
					}
				}()
				return xalModRwExprList(body, flex, env, alCons([]any{1, []any{hd, rbnds}}, rem))
			} else {
				bn := alHead(btodo)
				if (!(pairp(bn) && alTruthy(xalProperListP(bn)) && (xalProperListLen(bn) == 2))) {
					return alCons(nil, "Module error: malformed let/let* binding")
				} else {
					return xalLetOk(
						(lr(xalModRwBndPair(bn, nil, env)))(),
						xalModRwExprEval(
							alHead(alTail(bn)),
							nextlex,
							env,
							alCons([]any{2, hd, ndone, alTail(btodo), body, lr, nextlex, isstar, baselex}, rem),
						),
					)
				}
			}
		case 3:
			return xalModRwExprList(
				alAt(fr, 3),
				alAt(fr, 4),
				env,
				alCons([]any{1, []any{alAt(fr, 1), alAt(fr, 2), val}}, rem),
			)
		case 4:
			return xalModRwCaseStep(
				alAt(fr, 2),
				nil,
				alAt(fr, 3),
				env,
				alCons([]any{1, []any{alAt(fr, 1), val}}, rem),
			)
		case 5:
			return xalModRwCondStep(alAt(fr, 2), alCons(val, alAt(fr, 1)), alAt(fr, 3), env, rem)
		case 6:
			return xalModRwMatchStep(
				alAt(fr, 2),
				nil,
				alAt(fr, 3),
				env,
				alCons([]any{1, []any{alAt(fr, 1), val}}, rem),
			)
		case 7:
			ncl := alCons(alAt(fr, 3), val)
			return xalModRwCaseStep(alAt(fr, 2), alCons(ncl, alAt(fr, 1)), alAt(fr, 4), env, rem)
		case 8:
			npat := alAt(fr, 3)
			hasg := alAt(fr, 4)
			gval := alAt(fr, 5)
			ncl := func() any { if alTruthy(hasg) { return alCons(npat, alCons(alSym(":when"), alCons(gval, val))) }; return alCons(npat, val) }()
			return xalModRwMatchStep(alAt(fr, 2), alCons(ncl, alAt(fr, 1)), alAt(fr, 6), env, rem)
		case 9:
			return xalModRwExprList(
				alAt(fr, 4),
				alAt(fr, 5),
				env,
				alCons([]any{8, alAt(fr, 1), alAt(fr, 2), alAt(fr, 3), true, val, alAt(fr, 6)}, rem),
			)
		default:
			return xalModRwExprCont(alCons(true, alApply(vec, val)), lex, env, rem)
		}
	}
}

// Entry point rewriting all module-qualified and imported references inside a single expression.
func xalModRwExpr(expr any, lex any, env any) any {
	return xalModRwExprEval(expr, lex, env, nil)
}

// Rewrites a list of top-level or contract expressions sequentially under a lexical environment.
func xalModRwExprsLoop(xs any, lex any, env any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		return xalLetOk(
			(er(xalModRwExpr(alHead(xs), lex, env)))(),
			xalModRwExprsLoop(alTail(xs), lex, env, alCons(er, acc)),
		)
	}
}

// Decides whether a 2-element module return spec `(t0 p0)` is a return refinement `(ty pred)` vs a compound type.
func xalModRetIsRefinementP(rawret any, env any) any {
	t0 := alHead(rawret)
	p0 := alHead(alTail(rawret))
	tpset := alAt(env, 7)
	resIsTp := ((!(tpset == nil)) && alHas(tpset, "result"))
	if (alEq(p0, alSym("result")) &&
		(!alTruthy(resIsTp)) &&
		(!(alTruthy(xalModTypeExprPWith(p0, env, nil, true))))) {
		return true
	} else if (!pairp(p0)) {
		return nil
	} else if symbolp(t0) {
		ts := stringDowncase(alStr(t0))
		mres := alAnd((!alTruthy(resIsTp)), func() any { return xalRetMentionsResultP(p0) })
		if (alEqual(ts, "values") ||
			alEqual(ts, "fn") ||
			alEqual(ts, "function") ||
			alEqual(ts, "struct") ||
			alEqual(ts, "?") ||
			alEqual(ts, "tuple")) {
			return nil
		} else if (alEqual(ts, "list") ||
			alEqual(ts, "vec") ||
			alEqual(ts, "pvec") ||
			alEqual(ts, "!vec") ||
			alEqual(ts, "map") ||
			alEqual(ts, "!map") ||
			alEqual(ts, "pair") ||
			alEqual(ts, "future")) {
			return alOr(mres, func() any { return xalRetPredHeadP(p0) })
		} else {
			ar := xalModTypeAritySym(t0, env)
			if ((!(ar == nil)) && (ar > 0)) {
				if ((ar == 1) && (!alTruthy(mres)) && alTruthy(xalModTypeExprPWith(p0, env, nil, true))) {
					return nil
				} else if alTruthy(mres) {
					return true
				} else {
					return nil
				}
			} else {
				return true
			}
		}
	} else {
		return true
	}
}

// Rewrites a function's return type and optional `(ty pred)` refinement predicate (with `result` in lexical scope).
func xalModRwRetSig(rawret any, lex any, env any) any {
	if (pairp(rawret) &&
		alTruthy(xalProperListP(rawret)) &&
		(xalProperListLen(rawret) == 2) &&
		alTruthy(xalModRetIsRefinementP(rawret, env))) {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		return xalLetOk(
			(tr(xalModRwType(t0, nil, env)))(),
			func() any {
				elex := alPut(func() any { if (lex == nil) { return map[any]any{} }; return lex }(), "result", true)
				return xalLetOk((pr(xalModRwExpr(p0, elex, env)))(), alCons(true, []any{tr, pr}))
			}(),
		)
	} else {
		return xalModRwType(rawret, nil, env)
	}
}

// Splits the tail of a `def`/`defun` after parameters into optional `-> ret`, optional `!cap`, and body forms.
func xalModSplitDefunSig(rest any) any {
	hasret := alAnd(
		pairp(rest),
		func() any {
			return alAnd(
				xalArrowSymP(alHead(rest)),
				func() any {
					return (pairp(alTail(rest)) && pairp(alTail(alTail(rest))))
				},
			)
		},
	)
	rawret := func() any { if alTruthy(hasret) { return alHead(alTail(rest)) }; return nil }()
	afterret := func() any { if alTruthy(hasret) { return alTail(alTail(rest)) }; return rest }()
	hascap := alAnd(
		pairp(afterret),
		func() any {
			return alAnd(pairp(alTail(afterret)), func() any { return xalCapFormP(alHead(afterret)) })
		},
	)
	rawcap := func() any { if alTruthy(hascap) { return alHead(afterret) }; return nil }()
	bforms := func() any { if alTruthy(hascap) { return alTail(afterret) }; return afterret }()
	return []any{hasret, rawret, hascap, rawcap, bforms}
}

// Rewrites leading `requires`/`ensures`/`decreases` clauses (adding `result` for `ensures`) followed by body expressions.
func xalModRwContractsBody(xs any, lex any, env any, acc any) any {
	if (xs == nil) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(xs)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "ensures") {
				elex := alPut(func() any { if (lex == nil) { return map[any]any{} }; return lex }(), "result", true)
				return xalLetOk(
					(er(xalModRwExprsLoop(alTail(f), elex, env, nil)))(),
					xalModRwContractsBody(alTail(xs), lex, env, alCons(alCons(alHead(f), er), acc)),
				)
			} else if (alEqual(hn, "requires") || alEqual(hn, "decreases")) {
				return xalLetOk(
					(er(xalModRwExprsLoop(alTail(f), lex, env, nil)))(),
					xalModRwContractsBody(alTail(xs), lex, env, alCons(alCons(alHead(f), er), acc)),
				)
			} else {
				return xalLetOk(
					(er(xalModRwExprsLoop(xs, lex, env, nil)))(),
					alCons(true, xalAppendFast(reverse(acc), er)),
				)
			}
		} else {
			return xalLetOk(
				(er(xalModRwExprsLoop(xs, lex, env, nil)))(),
				alCons(true, xalAppendFast(reverse(acc), er)),
			)
		}
	}
}

// Rewrites field type annotations inside a `struct` or `data` variant definition under its generic type parameters.
func xalModRwStructFields(fields any, tpset any, env any, acc any) any {
	if (fields == nil) {
		return alCons(true, reverse(acc))
	} else {
		sp := alHead(fields)
		if (pairp(sp) && pairp(alTail(sp))) {
			return xalLetOk(
				(tr(xalModRwType(alHead(alTail(sp)), tpset, env)))(),
				xalModRwStructFields(alTail(fields), tpset, env, alCons([]any{alHead(sp), tr}, acc)),
			)
		} else {
			return xalModRwStructFields(alTail(fields), tpset, env, alCons(sp, acc))
		}
	}
}

// Qualifies every variant constructor name of a module `data` declaration and rewrites its field types.
func xalModRwDataVars(vars any, curmod any, tpset any, env any, acc any) any {
	if (vars == nil) {
		return alCons(true, reverse(acc))
	} else {
		v := alHead(vars)
		if symbolp(v) {
			nv := func() any { if (curmod == nil) { return v }; return alSym(alCat(curmod, "/", stringDowncase(alStr(v)))) }()
			return xalModRwDataVars(alTail(vars), curmod, tpset, env, alCons(nv, acc))
		} else if pairp(v) {
			vn := stringDowncase(alStr(alHead(v)))
			nv := func() any { if (curmod == nil) { return alHead(v) }; return alSym(alCat(curmod, "/", vn)) }()
			return xalLetOk(
				(fr(xalModRwStructFields(alTail(v), tpset, env, nil)))(),
				xalModRwDataVars(alTail(vars), curmod, tpset, env, alCons(alCons(nv, fr), acc)),
			)
		} else {
			return xalModRwDataVars(alTail(vars), curmod, tpset, env, alCons(v, acc))
		}
	}
}

// Qualifies a `struct` or `data` header type name with `curmod/` while preserving generic type parameters.
func xalModRwTopHdr(hdr any, curmod any) any {
	if (curmod == nil) {
		return hdr
	} else if symbolp(hdr) {
		return alSym(alCat(curmod, "/", stringDowncase(alStr(hdr))))
	} else {
		return alCons(alSym(alCat(curmod, "/", stringDowncase(alStr(alHead(hdr))))), alTail(hdr))
	}
}

// Qualifies a module `def`/`defun` name (preserving explicit type parameters) and rewrites its parameters, return signature, contracts, and body.
func xalModRwDefForm(f any, env any) any {
	if ((!alTruthy(xalProperListP(f))) || (xalProperListLen(f) < 4)) {
		return alCons(true, f)
	} else {
		return xalLetOk(
			hr(xalParseDefunHeaderChecked(alHead(alTail(f))))(),
			func() any {
				curmod := alAt(env, 0)
				fnm := alAt(hr, 0)
				tparams := alAt(hr, 1)
				nfnm := func() any { if (curmod == nil) { return fnm }; return alSym(alCat(curmod, "/", stringDowncase(alStr(fnm)))) }()
				nhdr := func() any { if symbolp(alHead(alTail(f))) { return nfnm }; return alCons(nfnm, alTail(alHead(alTail(f)))) }()
				tpset := func() any { if (tparams == nil) { return nil }; return xalModStrListToMap(tparams, map[any]any{}) }()
				env2 := func() any {
					if (tpset == nil) {
						return env
					} else {
						return []any{
							alAt(env, 0),
							alAt(env, 1),
							alAt(env, 2),
							alAt(env, 3),
							alAt(env, 4),
							alAt(env, 5),
							alAt(env, 6),
							tpset,
							alAt(env, 8),
						}
					}
				}()
				return xalLetOk(
					(pr(xalModRwParams(nth(2, f), nil, env2)))(),
					func() any {
						nparams := alHead(pr)
						lex0 := alTail(pr)
						sig := xalModSplitDefunSig(alTail(alTail(alTail(f))))
						hasret := alAt(sig, 0)
						return xalLetOk(
							(rr(func() any { if alTruthy(hasret) { return xalModRwRetSig(alAt(sig, 1), lex0, env2) }; return alCons(true, nil) }()))(),
							func() any {
								hascap := alAt(sig, 2)
								rawcap := alAt(sig, 3)
								return xalLetOk(
									(br(xalModRwContractsBody(alAt(sig, 4), lex0, env2, nil)))(),
									func() any {
										withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, br) }; return br }()
										nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(rr, withcap)) }; return withcap }()
										return alCons(true, alCons(alHead(f), alCons(nhdr, alCons(nparams, nrest))))
									}(),
								)
							}(),
						)
					}(),
				)
			}(),
		)
	}
}

// Qualifies a module `law`/`bidi-law`/`verify-theorem` name and rewrites its LHS/RHS under its quantified vars.
func xalModRwLawForm(f any, env any) any {
	if (!alTruthy(xalLawFormValidP(f))) {
		return xalMalformedLaw(f)
	} else {
		curmod := alAt(env, 0)
		lnm := alHead(alTail(f))
		nlnm := func() any { if (curmod == nil) { return lnm }; return alSym(alCat(curmod, "/", stringDowncase(alStr(lnm)))) }()
		vars := nth(2, f)
		lex := xalModSymListToStrMap(vars, map[any]any{})
		return xalLetOk(
			(lr(xalModRwExpr(nth(3, f), lex, env)))(rr(xalModRwExpr(nth(4, f), lex, env))),
			alCons(true, []any{alHead(f), nlnm, vars, lr, rr}),
		)
	}
}

// Flattens `(module ...)` blocks and `(import ...)` forms into qualified top-level forms matching compiler semantics.
func xalModRwTopList(forms any, env any, stk any, acc any) any {
	if (forms == nil) {
		if (stk == nil) {
			return alCons(true, reverse(acc))
		} else {
			top := alHead(stk)
			return xalModRwTopList(alTail(top), alHead(top), alTail(stk), acc)
		}
	} else {
		f := alHead(forms)
		curmod := alAt(env, 0)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				mname := stringDowncase(alStr(alHead(alTail(f))))
				mrec := alGet(alAt(env, 6), mname)
				menv := []any{
					mname,
					alAt(mrec, 1),
					alAt(mrec, 2),
					alAt(mrec, 3),
					map[any]any{},
					map[any]any{},
					alAt(env, 6),
					nil,
					alAt(env, 8),
				}
				return xalModRwTopList(alTail(alTail(f)), menv, alCons(alCons(env, alTail(forms)), stk), acc)
			} else if alEqual(hn, "import") {
				return xalLetOk(
					(ir(xalModProcessImport(f, curmod, alAt(env, 1), alAt(env, 4), alAt(env, 5), alAt(env, 6))))(),
					func() any {
						nenv := []any{
							curmod,
							alAt(env, 1),
							alAt(env, 2),
							alAt(env, 3),
							alHead(ir),
							alTail(ir),
							alAt(env, 6),
							nil,
							alAt(env, 8),
						}
						return xalModRwTopList(alTail(forms), nenv, stk, acc)
					}(),
				)
			} else if alEqual(hn, "export") {
				if (curmod == nil) {
					return xalModRwTopList(alTail(forms), env, stk, alCons(f, acc))
				} else {
					return xalModRwTopList(alTail(forms), env, stk, acc)
				}
			} else if alEqual(hn, "type") {
				if (!(alTruthy(xalProperListP(f)) && (xalProperListLen(f) == 3))) {
					return alCons(nil, "Type error: malformed type alias")
				} else {
					return xalLetOk(
						hr(xalParseTypeAliasHeaderChecked(alHead(alTail(f))))(),
						func() any {
							tpset := xalModStrListToMap(alTail(hr), map[any]any{})
							nhdr := xalModRwTopHdr(alHead(alTail(f)), curmod)
							return xalLetOk(
								(tr(xalModRwType(nth(2, f), tpset, env)))(),
								xalModRwTopList(alTail(forms), env, stk, alCons([]any{alSym("type"), nhdr, tr}, acc)),
							)
						}(),
					)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				return xalLetOk(
					(dr(xalModRwDefForm(f, env)))(),
					xalModRwTopList(alTail(forms), env, stk, alCons(dr, acc)),
				)
			} else if (alEqual(hn, "law") || alEqual(hn, "bidi-law") || alEqual(hn, "verify-theorem")) {
				return xalLetOk(
					(lr(xalModRwLawForm(f, env)))(),
					xalModRwTopList(alTail(forms), env, stk, alCons(lr, acc)),
				)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hdr := func() any { if pairp(alTail(f)) { return xalParseTypeHeader(alHead(alTail(f))) }; return nil }()
				if (hdr == nil) {
					return alCons(nil, "Module error: invalid struct definition")
				} else {
					tpset := xalModStrListToMap(alTail(hdr), map[any]any{})
					allTm := xalModAllTypesEnv(env)
					symTm := xalModToSymTmap(mapKeys(allTm), allTm, map[any]any{})
					fields := xalDefstructRawFieldsWith(alTail(alTail(f)), symTm, alTail(hdr))
					nhdr := xalModRwTopHdr(alHead(alTail(f)), curmod)
					return xalLetOk(
						(fr(xalModRwStructFields(fields, tpset, env, nil)))(),
						xalModRwTopList(alTail(forms), env, stk, alCons(alCons(alHead(f), alCons(nhdr, fr)), acc)),
					)
				}
			} else if alEqual(hn, "data") {
				hdr := func() any { if pairp(alTail(f)) { return xalParseTypeHeader(alHead(alTail(f))) }; return nil }()
				if (hdr == nil) {
					return alCons(nil, "Module error: invalid data definition")
				} else {
					tpset := xalModStrListToMap(alTail(hdr), map[any]any{})
					nhdr := xalModRwTopHdr(alHead(alTail(f)), curmod)
					return xalLetOk(
						(vr(xalModRwDataVars(alTail(alTail(f)), curmod, tpset, env, nil)))(),
						xalModRwTopList(alTail(forms), env, stk, alCons(alCons(alSym("data"), alCons(nhdr, vr)), acc)),
					)
				}
			} else if alEqual(hn, "defvar") {
				if (!(xalProperListLen(f) == 3)) {
					return xalModRwTopList(alTail(forms), env, stk, alCons(f, acc))
				} else {
					nv := func() any { if (curmod == nil) { return alHead(alTail(f)) }; return alSym(alCat(curmod, "/", stringDowncase(alStr(alHead(alTail(f)))))) }()
					return xalLetOk(
						(rr(xalModRwExpr(nth(2, f), nil, env)))(),
						xalModRwTopList(alTail(forms), env, stk, alCons([]any{alHead(f), nv, rr}, acc)),
					)
				}
			} else {
				return xalLetOk(
					(er(xalModRwExpr(f, nil, env)))(),
					xalModRwTopList(alTail(forms), env, stk, alCons(er, acc)),
				)
			}
		} else {
			return xalLetOk(
				(er(xalModRwExpr(f, nil, env)))(),
				xalModRwTopList(alTail(forms), env, stk, alCons(er, acc)),
			)
		}
	}
}

// Top-level module flattener: collects modules, checks import cycles, validates exports, and rewrites all forms.
func xalExpandModules(forms any) any {
	if (!alTruthy(xalModHasFormsP(forms))) {
		return alCons(true, forms)
	} else {
		topSymTmap := xalModCollectBodyTnames(forms, map[any]any{})
		return xalLetOk(
			col(
				xalModCollectLoop(
					forms,
					topSymTmap,
					map[any]any{},
					nil,
					map[any]any{},
					map[any]any{},
					map[any]any{},
				),
			)(_cyc(xalModCheckCycles(alAt(col, 1), alAt(col, 0)))),
			func() any {
				env0 := []any{
					nil,
					alAt(col, 2),
					alAt(col, 3),
					alAt(col, 4),
					map[any]any{},
					map[any]any{},
					alAt(col, 0),
					nil,
					alAt(col, 3),
				}
				return xalModRwTopList(forms, env0, nil, nil)
			}(),
		)
	}
}

// Rejects special forms and declarations from being used as thread-last (`->>`) pipeline steps.
func xalThreadBadHeadP(hn any) any {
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
		alEqual(hn, "->>") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "defmacro") ||
		alEqual(hn, "nil") ||
		alEqual(hn, "t"))
}

// Fast scan checking whether any form in the program mentions the `->>` threading macro.
func xalHasThreadLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if alEq(e, alSym("->>")) {
			return true
		} else if pairp(e) {
			return xalHasThreadLoop(alCons(alHead(e), alCons(alTail(e), rem)))
		} else {
			return xalHasThreadLoop(rem)
		}
	}
}

// Collects every symbol appearing in the program so fresh `->>` temp bindings (`__th_N`) cannot capture user vars.
func xalThreadUsedLoop(stk any, used any) any {
	if (stk == nil) {
		return used
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			return xalThreadUsedLoop(rem, alPut(used, stringDowncase(alStr(e)), true))
		} else if pairp(e) {
			return xalThreadUsedLoop(alCons(alHead(e), alCons(alTail(e), rem)), used)
		} else {
			return xalThreadUsedLoop(rem, used)
		}
	}
}

// Allocates the next hygienic `__th_N` temporary symbol not present in the program's used-symbol set.
func xalThreadFresh(n any, used any) (any, any, any) {
	nm := alCat("__th_", alStr(n))
	if alHas(used, nm) {
		return xalThreadFresh(alWrap((n + 1)), used)
	} else {
		return alSym(nm), alWrap((n + 1)), alPut(used, nm, true)
	}
}

// Appends the threaded temporary symbol as the last argument of one `->>` step (bare fn or call list).
func xalThreadApplyStep(st any, tsym any) any {
	if symbolp(st) {
		if ((st == nil) || alEq(st, true) || alTruthy(xalThreadBadHeadP(stringDowncase(alStr(st))))) {
			return alCons(nil, alCat("Invalid ->> step: ", formatSexp(st)))
		} else {
			return alCons(true, []any{st, tsym})
		}
	} else if (pairp(st) && alTruthy(xalProperListP(st))) {
		shd := alHead(st)
		if (pairp(shd) ||
			(symbolp(shd) &&
				(!(shd == nil)) &&
				(!(alEq(shd, true))) &&
				(!alTruthy(xalThreadBadHeadP(stringDowncase(alStr(shd))))))) {
			return alCons(true, append(st, []any{tsym}))
		} else {
			return alCons(nil, alCat("Invalid ->> step: ", formatSexp(st)))
		}
	} else {
		return alCons(nil, alCat("Invalid ->> step: ", formatSexp(st)))
	}
}

// Lowers a multi-step `->>` pipeline into a hygienic `let*` chain matching the compiler's `->>` expansion.
func xalThreadBuildLetstar(steps any, prevSym any, n any, used any, acc any) any {
	ar := xalThreadApplyStep(alHead(steps), prevSym)
	if (alHead(ar) == nil) {
		return alValues(nil, alTail(ar), n, used)
	} else if (alTail(steps) == nil) {
		return alValues(true, []any{alSym("let*"), reverse(acc), alTail(ar)}, n, used)
	} else {
		nsym, n1, u1 := xalThreadFresh(n, used)
		return xalThreadBuildLetstar(alTail(steps), nsym, n1, u1, alCons([]any{nsym, alTail(ar)}, acc))
	}
}

// Expands `->>` forms across a list of argument or body expressions while threading the hygiene counter.
func xalThreadExpandList(xs any, n any, used any, acc any) (any, any, any, any) {
	if (xs == nil) {
		return true, reverse(acc), n, used
	} else {
		ok, v, n1, u1 := xalThreadExpandExpr(alHead(xs), n, used)
		if (ok == nil) {
			return nil, v, n1, u1
		} else {
			return xalThreadExpandList(alTail(xs), n1, u1, alCons(v, acc))
		}
	}
}

// Expands `->>` forms inside `let`/`let*`/`par-let` initializer expressions.
func xalThreadExpandBnds(bnds any, n any, used any, acc any) (any, any, any, any) {
	if (bnds == nil) {
		return true, reverse(acc), n, used
	} else {
		b := alHead(bnds)
		if (pairp(b) && alTruthy(xalProperListP(b)) && (xalProperListLen(b) == 2)) {
			ok, rv, n1, u1 := xalThreadExpandExpr(alHead(alTail(b)), n, used)
			if (ok == nil) {
				return nil, rv, n1, u1
			} else {
				return xalThreadExpandBnds(alTail(bnds), n1, u1, alCons([]any{alHead(b), rv}, acc))
			}
		} else {
			return xalThreadExpandBnds(alTail(bnds), n, used, alCons(b, acc))
		}
	}
}

// Expands `->>` forms across all test and body expressions of `cond` clauses.
func xalThreadExpandCond(cls any, n any, used any, acc any) (any, any, any, any) {
	if (cls == nil) {
		return true, reverse(acc), n, used
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xalProperListP(cl))) {
			ok, cl2, n1, u1 := xalThreadExpandList(cl, n, used, nil)
			if (ok == nil) {
				return nil, cl2, n1, u1
			} else {
				return xalThreadExpandCond(alTail(cls), n1, u1, alCons(cl2, acc))
			}
		} else {
			return xalThreadExpandCond(alTail(cls), n, used, alCons(cl, acc))
		}
	}
}

// Expands `->>` forms inside `case` clause bodies without altering datum key lists.
func xalThreadExpandCase(cls any, n any, used any, acc any) (any, any, any, any) {
	if (cls == nil) {
		return true, reverse(acc), n, used
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xalProperListP(cl))) {
			ok, b2, n1, u1 := xalThreadExpandList(alTail(cl), n, used, nil)
			if (ok == nil) {
				return nil, b2, n1, u1
			} else {
				return xalThreadExpandCase(alTail(cls), n1, u1, alCons(alCons(alHead(cl), b2), acc))
			}
		} else {
			return xalThreadExpandCase(alTail(cls), n, used, alCons(cl, acc))
		}
	}
}

// Expands `->>` forms inside `match` `:when` guards and arm bodies while leaving patterns intact.
func xalThreadExpandMatch(cls any, n any, used any, acc any) (any, any, any, any) {
	if (cls == nil) {
		return true, reverse(acc), n, used
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xalProperListP(cl)) && pairp(alTail(cl))) {
			pat := alHead(cl)
			rest := alTail(cl)
			if (symbolp(alHead(rest)) &&
				alEqual(stringDowncase(alStr(alHead(rest))), ":when") &&
				pairp(alTail(rest)) &&
				pairp(alTail(alTail(rest)))) {
				ok, g2, n1, u1 := xalThreadExpandExpr(alHead(alTail(rest)), n, used)
				if (ok == nil) {
					return nil, g2, n1, u1
				} else {
					ok2, b2, n2, u2 := xalThreadExpandList(alTail(alTail(rest)), n1, u1, nil)
					if (ok2 == nil) {
						return nil, b2, n2, u2
					} else {
						return xalThreadExpandMatch(
							alTail(cls),
							n2,
							u2,
							alCons(alCons(pat, alCons(alHead(rest), alCons(g2, b2))), acc),
						)
					}
				}
			} else {
				ok, b2, n1, u1 := xalThreadExpandList(rest, n, used, nil)
				if (ok == nil) {
					return nil, b2, n1, u1
				} else {
					return xalThreadExpandMatch(alTail(cls), n1, u1, alCons(alCons(pat, b2), acc))
				}
			}
		} else {
			return xalThreadExpandMatch(alTail(cls), n, used, alCons(cl, acc))
		}
	}
}

// Recursively expands every `->>` expression into hygienic `let*` chains while skipping quoted datums.
func xalThreadExpandExpr(expr any, n any, used any) any {
	if (!pairp(expr)) {
		return alValues(true, expr, n, used)
	} else if (!alTruthy(xalProperListP(expr))) {
		if (symbolp(alHead(expr)) && alEqual(stringDowncase(alStr(alHead(expr))), "->>")) {
			return alValues(nil, "Malformed ->>: improper argument list", n, used)
		} else {
			return alValues(true, expr, n, used)
		}
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return xalThreadExpandList(expr, n, used, nil)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return alValues(true, expr, n, used)
			} else if alEqual(hn, "->>") {
				if (args == nil) {
					return alValues(nil, "Syntax error: ->> requires at least 1 argument", n, used)
				} else if (alTail(args) == nil) {
					return xalThreadExpandExpr(alHead(args), n, used)
				} else {
					tsym, n1, u1 := xalThreadFresh(n, used)
					ok, built, n2, u2 := xalThreadBuildLetstar(alTail(args), tsym, n1, u1, []any{[]any{tsym, alHead(args)}})
					if (ok == nil) {
						return alValues(nil, built, n2, u2)
					} else {
						return xalThreadExpandExpr(built, n2, u2)
					}
				}
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				pairp(args) &&
				alTruthy(xalProperListP(alHead(args)))) {
				ok, b2, n1, u1 := xalThreadExpandBnds(alHead(args), n, used, nil)
				if (ok == nil) {
					return alValues(nil, b2, n1, u1)
				} else {
					ok2, bd2, n2, u2 := xalThreadExpandList(alTail(args), n1, u1, nil)
					if (ok2 == nil) {
						return alValues(nil, bd2, n2, u2)
					} else {
						return alValues(true, alCons(hd, alCons(b2, bd2)), n2, u2)
					}
				}
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) && pairp(args) && pairp(alTail(args))) {
				ok, p2, n1, u1 := xalThreadExpandExpr(alHead(alTail(args)), n, used)
				if (ok == nil) {
					return alValues(nil, p2, n1, u1)
				} else {
					ok2, bd2, n2, u2 := xalThreadExpandList(alTail(alTail(args)), n1, u1, nil)
					if (ok2 == nil) {
						return alValues(nil, bd2, n2, u2)
					} else {
						return alValues(true, alCons(hd, alCons(alHead(args), alCons(p2, bd2))), n2, u2)
					}
				}
			} else if (alEqual(hn, "lambda") && pairp(args)) {
				rest := alTail(args)
				if (pairp(rest) &&
					alTruthy(xalArrowSymP(alHead(rest))) &&
					pairp(alTail(rest)) &&
					pairp(alTail(alTail(rest)))) {
					ok, bd2, n1, u1 := xalThreadExpandList(alTail(alTail(rest)), n, used, nil)
					if (ok == nil) {
						return alValues(nil, bd2, n1, u1)
					} else {
						return alValues(true, alCons(hd, alCons(alHead(args), alCons(alHead(rest), alCons(alHead(alTail(rest)), bd2)))), n1, u1)
					}
				} else {
					ok, bd2, n1, u1 := xalThreadExpandList(rest, n, used, nil)
					if (ok == nil) {
						return alValues(nil, bd2, n1, u1)
					} else {
						return alValues(true, alCons(hd, alCons(alHead(args), bd2)), n1, u1)
					}
				}
			} else if alEqual(hn, "cond") {
				ok, c2, n1, u1 := xalThreadExpandCond(args, n, used, nil)
				if (ok == nil) {
					return alValues(nil, c2, n1, u1)
				} else {
					return alValues(true, alCons(hd, c2), n1, u1)
				}
			} else if (alEqual(hn, "case") && pairp(args)) {
				ok, k2, n1, u1 := xalThreadExpandExpr(alHead(args), n, used)
				if (ok == nil) {
					return alValues(nil, k2, n1, u1)
				} else {
					ok2, c2, n2, u2 := xalThreadExpandCase(alTail(args), n1, u1, nil)
					if (ok2 == nil) {
						return alValues(nil, c2, n2, u2)
					} else {
						return alValues(true, alCons(hd, alCons(k2, c2)), n2, u2)
					}
				}
			} else if (alEqual(hn, "match") && pairp(args)) {
				ok, s2, n1, u1 := xalThreadExpandExpr(alHead(args), n, used)
				if (ok == nil) {
					return alValues(nil, s2, n1, u1)
				} else {
					ok2, c2, n2, u2 := xalThreadExpandMatch(alTail(args), n1, u1, nil)
					if (ok2 == nil) {
						return alValues(nil, c2, n2, u2)
					} else {
						return alValues(true, alCons(hd, alCons(s2, c2)), n2, u2)
					}
				}
			} else {
				ok, a2, n1, u1 := xalThreadExpandList(args, n, used, nil)
				if (ok == nil) {
					return alValues(nil, a2, n1, u1)
				} else {
					return alValues(true, alCons(hd, a2), n1, u1)
				}
			}
		}
	}
}

// Expands `->>` forms appearing inside parameter refinement predicates `(x ty pred)`.
func xalThreadExpandParams(ps any, n any, used any, acc any) (any, any, any, any) {
	if (ps == nil) {
		return true, reverse(acc), n, used
	} else {
		p := alHead(ps)
		if (pairp(p) && alTruthy(xalProperListP(p)) && (xalProperListLen(p) == 3)) {
			ok, pr2, n1, u1 := xalThreadExpandExpr(nth(2, p), n, used)
			if (ok == nil) {
				return nil, pr2, n1, u1
			} else {
				return xalThreadExpandParams(alTail(ps), n1, u1, alCons([]any{alHead(p), alHead(alTail(p)), pr2}, acc))
			}
		} else {
			return xalThreadExpandParams(alTail(ps), n, used, alCons(p, acc))
		}
	}
}

// Expands `->>` forms across a function's return refinement, contracts, and body after its parameter list.
func xalThreadExpandRest(rest any, n any, used any) any {
	if (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(stringDowncase(alStr(alHead(rest))), "->") &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest)))) {
		rt := alHead(alTail(rest))
		after := alTail(alTail(rest))
		ok, rt2, n1, u1 := func() any {
	if (pairp(rt) &&
		alTruthy(xalProperListP(rt)) &&
		(xalProperListLen(rt) == 2) &&
		pairp(alHead(alTail(rt)))) {
		okp, pr2, np, up := xalThreadExpandExpr(alHead(alTail(rt)), n, used)
		if (okp == nil) {
			return alValues(nil, pr2, np, up)
		} else {
			return alValues(true, []any{alHead(rt), pr2}, np, up)
		}
	} else {
		return alValues(true, rt, n, used)
	}
}()
		if (ok == nil) {
			return alValues(nil, rt2, n1, u1)
		} else if (pairp(after) && alTruthy(xalCapFormP(alHead(after))) && pairp(alTail(after))) {
			ok2, b2, n2, u2 := xalThreadExpandList(alTail(after), n1, u1, nil)
			if (ok2 == nil) {
				return alValues(nil, b2, n2, u2)
			} else {
				return alValues(true, alCons(alHead(rest), alCons(rt2, alCons(alHead(after), b2))), n2, u2)
			}
		} else {
			ok2, b2, n2, u2 := xalThreadExpandList(after, n1, u1, nil)
			if (ok2 == nil) {
				return alValues(nil, b2, n2, u2)
			} else {
				return alValues(true, alCons(alHead(rest), alCons(rt2, b2)), n2, u2)
			}
		}
	} else if (pairp(rest) && alTruthy(xalCapFormP(alHead(rest))) && pairp(alTail(rest))) {
		ok, b2, n1, u1 := xalThreadExpandList(alTail(rest), n, used, nil)
		if (ok == nil) {
			return alValues(nil, b2, n1, u1)
		} else {
			return alValues(true, alCons(alHead(rest), b2), n1, u1)
		}
	} else {
		return xalThreadExpandList(rest, n, used, nil)
	}
}

// Expands `->>` across all top-level functions, laws, and expressions while leaving type declarations untouched.
func xalThreadExpandTopLoop(forms any, n any, used any, acc any) any {
	if (forms == nil) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xalProperListP(f)) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type") ||
				alEqual(hn, "export")) {
				return xalThreadExpandTopLoop(alTail(forms), n, used, alCons(f, acc))
			} else if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				alTruthy(xalProperListP(nth(2, f)))) {
				ok, ps2, n1, u1 := xalThreadExpandParams(nth(2, f), n, used, nil)
				if (ok == nil) {
					return alCons(nil, ps2)
				} else {
					ok2, r2, n2, u2 := xalThreadExpandRest(alTail(alTail(alTail(f))), n1, u1)
					if (ok2 == nil) {
						return alCons(nil, r2)
					} else {
						return xalThreadExpandTopLoop(
							alTail(forms),
							n2,
							u2,
							alCons(alCons(alHead(f), alCons(alHead(alTail(f)), alCons(ps2, r2))), acc),
						)
					}
				}
			} else if ((alEqual(hn, "law") || alEqual(hn, "bidi-law") || alEqual(hn, "verify-theorem")) &&
				(xalProperListLen(f) >= 5) &&
				symbolp(alHead(alTail(f))) &&
				alTruthy(xalProperListP(nth(2, f)))) {
				ok1, l2, n1, u1 := xalThreadExpandExpr(nth(3, f), n, used)
				if (ok1 == nil) {
					return alCons(nil, l2)
				} else {
					ok2, r2, n2, u2 := xalThreadExpandExpr(nth(4, f), n1, u1)
					if (ok2 == nil) {
						return alCons(nil, r2)
					} else {
						return xalThreadExpandTopLoop(
							alTail(forms),
							n2,
							u2,
							alCons(alCons(alHead(f), alCons(alHead(alTail(f)), alCons(nth(2, f), alCons(l2, alCons(r2, alTail(alTail(alTail(alTail(alTail(f)))))))))), acc),
						)
					}
				}
			} else {
				ok, f2, n1, u1 := xalThreadExpandExpr(f, n, used)
				if (ok == nil) {
					return alCons(nil, f2)
				} else {
					return xalThreadExpandTopLoop(alTail(forms), n1, u1, alCons(f2, acc))
				}
			}
		} else if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "->>")) {
			return alCons(nil, "Malformed ->>: improper argument list")
		} else {
			return xalThreadExpandTopLoop(alTail(forms), n, used, alCons(f, acc))
		}
	}
}

// Top-level `->>` expansion pass running after module flattening so extractor and compiler desugar identically.
func xalExpandThreadForms(forms any) any {
	if (!alTruthy(xalHasThreadLoop([]any{forms}))) {
		return alCons(true, forms)
	} else {
		used := xalThreadUsedLoop([]any{forms}, map[any]any{})
		return xalThreadExpandTopLoop(forms, 1, used, nil)
	}
}

// Returns a 4-value failure tuple `(nil msg 0 0)` for `xal-translate-program`.
func xalFailMv4(msg any) (any, any, any, any) {
	return nil, msg, 0, 0
}

// Tests whether a pattern contains an `or` sub-pattern outside quoted data.
func xalPatHasOrP(pat any) any {
	if (!pairp(pat)) {
		return nil
	} else if (!alTruthy(xalProperListP(pat))) {
		return nil
	} else if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return nil
	} else if alEq(alHead(pat), alSym("or")) {
		return true
	} else {
		return xalPatsHaveOrP(alTail(pat))
	}
}

// Tests whether any pattern in a list contains an `or` sub-pattern.
func xalPatsHaveOrP(pats any) any {
	if (!pairp(pats)) {
		return nil
	} else if alTruthy(xalPatHasOrP(alHead(pats))) {
		return true
	} else {
		return xalPatsHaveOrP(alTail(pats))
	}
}

// Counts the or-free disjuncts of a pattern, saturating at 129 so huge products are never built.
func xalPatDisjCount(pat any) any {
	if ((!pairp(pat)) ||
		(!alTruthy(xalProperListP(pat))) ||
		alEq(alHead(pat), alSym("quote")) ||
		alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return 1
	} else if alEq(alHead(pat), alSym("or")) {
		return xalPatDisjCountSum(alTail(pat), 0)
	} else {
		return xalPatDisjCountProd(alTail(pat), 1)
	}
}

// Saturating sum of the disjunct counts of `or` alternatives.
func xalPatDisjCountSum(alts any, acc any) any {
	if (acc > 128) {
		return 129
	} else if (alts == nil) {
		return acc
	} else {
		return xalPatDisjCountSum(alTail(alts), alWrap((acc + xalPatDisjCount(alHead(alts)))))
	}
}

// Saturating product of the disjunct counts of compound-pattern arguments (0 when an argument is an empty `or`).
func xalPatDisjCountProd(args any, acc any) any {
	if (acc == 0) {
		return 0
	} else if (acc > 128) {
		return 129
	} else if (args == nil) {
		return acc
	} else {
		return xalPatDisjCountProd(alTail(args), alWrap((acc * xalPatDisjCount(alHead(args)))))
	}
}

// Lists a pattern's or-free disjuncts, leftmost `or` varying slowest (the compiler's distribution order).
func xalPatDisjuncts(pat any) any {
	if ((!pairp(pat)) ||
		(!alTruthy(xalProperListP(pat))) ||
		alEq(alHead(pat), alSym("quote")) ||
		alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return []any{pat}
	} else if alEq(alHead(pat), alSym("or")) {
		return xalPatDisjunctsAlts(alTail(pat), nil)
	} else {
		return xalConsEach(alHead(pat), xalPatCombos(alTail(pat)))
	}
}

// Concatenates the disjuncts of each `or` alternative in order.
func xalPatDisjunctsAlts(alts any, racc any) any {
	if (alts == nil) {
		return reverse(racc)
	} else {
		return xalPatDisjunctsAlts(alTail(alts), xalRevAppend(xalPatDisjuncts(alHead(alts)), racc))
	}
}

// Cartesian product of the arguments' disjunct lists, leftmost argument varying slowest.
func xalPatCombos(args any) any {
	if (args == nil) {
		return []any{nil}
	} else {
		rest := xalPatCombos(alTail(args))
		return xalPatCombosEach(xalPatDisjuncts(alHead(args)), rest, nil)
	}
}

// Prefixes every combination in `rest` with each disjunct of the current argument, in order.
func xalPatCombosEach(ds any, rest any, racc any) any {
	if (ds == nil) {
		return reverse(racc)
	} else {
		return xalPatCombosEach(alTail(ds), rest, xalRevAppend(xalConsEach(alHead(ds), rest), racc))
	}
}

// Conses `x` onto every list in `xss`.
func xalConsEach(x any, xss any) any {
	if (xss == nil) {
		return nil
	} else {
		return alCons(alCons(x, alHead(xss)), xalConsEach(x, alTail(xss)))
	}
}

// Normalizes one match clause pattern: bare `else` -> `_`; nested `or`s distributed (empty `or`s are left for the
// validator to reject; more than 128 disjuncts fails closed like the compiler).
func xalMnormPat(pat any) any {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return alCons(true, alSym("_"))
	} else if (!alTruthy(xalPatHasOrP(pat))) {
		return alCons(true, pat)
	} else {
		n := xalPatDisjCount(pat)
		if (n == 0) {
			return alCons(true, pat)
		} else if (n > 128) {
			return alCons(nil, "Match error: or-pattern expansion exceeds 128 branches")
		} else {
			ds := xalPatDisjuncts(pat)
			return alCons(true, func() any { if (alTail(ds) == nil) { return alHead(ds) }; return alCons(alSym("or"), ds) }())
		}
	}
}

// Normalizes the pattern of every clause in a `match`/`recv-match` clause list (non-pattern entries kept).
func xalMnormClauses(cls any, racc any) any {
	if (cls == nil) {
		return alCons(true, reverse(racc))
	} else if (!pairp(cls)) {
		return alCons(true, xalRevAppend(racc, cls))
	} else if (!pairp(alHead(cls))) {
		return xalMnormClauses(alTail(cls), alCons(alHead(cls), racc))
	} else if (pairp(alHead(alHead(cls))) &&
		symbolp(alHead(alHead(alHead(cls)))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(alHead(cls))))), ":after")) {
		return xalMnormClauses(alTail(cls), alCons(alHead(cls), racc))
	} else {
		return xalLetOk(
			np(xalMnormPat(alHead(alHead(cls))))(),
			xalMnormClauses(alTail(cls), alCons(alCons(np, alTail(alHead(cls))), racc)),
		)
	}
}

// Normalizes the clause patterns of one `match`/`recv-match` form.
func xalMnormMatchForm(e any) any {
	if alEq(alHead(e), alSym("recv-match")) {
		return xalLetOk((ncls(xalMnormClauses(alTail(e), nil)))(), alCons(true, alCons(alHead(e), ncls)))
	} else if pairp(alTail(e)) {
		return xalLetOk(
			(ncls(xalMnormClauses(alTail(alTail(e)), nil)))(),
			alCons(true, alCons(alHead(e), alCons(alHead(alTail(e)), ncls))),
		)
	} else {
		return alCons(true, e)
	}
}

// Explicit-stack rewriter applying `xal-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
// quoted data and `case` clause key datum lists are left untouched. Returns `(t . expr)` or `(nil . err)`.
func xalMnormEval(e any, kstk any) any {
	if ((!pairp(e)) ||
		(!alTruthy(xalProperListP(e))) ||
		alEq(alHead(e), alSym("quote")) ||
		alEq(alHead(e), alSym("__xa_vec_lit")) ||
		alEq(alHead(e), alSym("quasiquote"))) {
		return xalMnormCont(alCons(true, e), kstk)
	} else if (alEq(alHead(e), alSym("case")) && pairp(alTail(e))) {
		return xalMnormEval(alHead(alTail(e)), alCons([]any{[]any{alHead(e)}, alTail(alTail(e)), true}, kstk))
	} else {
		r := func() any { if (alEq(alHead(e), alSym("match")) || alEq(alHead(e), alSym("recv-match"))) { return xalMnormMatchForm(e) }; return alCons(true, e) }()
		if (alHead(r) == nil) {
			return r
		} else {
			return xalMnormEval(alHead(alTail(r)), alCons([]any{nil, alTail(alTail(r)), nil}, kstk))
		}
	}
}

// Continuation step of `xal-mnorm-eval` rebuilding normalized lists bottom-up while keeping `case` key datums verbatim.
func xalMnormCont(res any, kstk any) any {
	if (alHead(res) == nil) {
		return res
	} else if (kstk == nil) {
		return res
	} else {
		fr := alHead(kstk)
		done := alCons(alTail(res), alAt(fr, 0))
		todo := alAt(fr, 1)
		isCase := alAt(fr, 2)
		if (todo == nil) {
			return xalMnormCont(alCons(true, reverse(done)), alTail(kstk))
		} else if alTruthy(isCase) {
			cl := alHead(todo)
			rem := alTail(todo)
			if (pairp(cl) && alTruthy(xalProperListP(cl)) && pairp(alTail(cl))) {
				return xalMnormEval(
					alHead(alTail(cl)),
					alCons([]any{[]any{alHead(cl)}, alTail(alTail(cl)), nil}, alCons([]any{done, rem, true}, alTail(kstk))),
				)
			} else {
				return xalMnormCont(alCons(true, cl), alCons([]any{done, rem, true}, alTail(kstk)))
			}
		} else {
			return xalMnormEval(alHead(todo), alCons([]any{done, alTail(todo), nil}, alTail(kstk)))
		}
	}
}

// Packs a 4-slot failure vector `(vec nil msg 0 0)` for arena-wrapped translation steps.
func xalFailVec4(msg any) any {
	return []any{nil, msg, 0, 0}
}

// Push all defun bodies and `requires`/`ensures`/`decreases` clauses onto one flat worklist for shared static soundness gates.
func xalCollectStkFromDefuns(defuns any, acc any) any {
	if (defuns == nil) {
		return acc
	} else {
		drec := alHead(defuns)
		return xalCollectStkFromDefuns(
			alTail(defuns),
			xalRevAppend(
				alAt(drec, 6),
				xalRevAppend(alAt(drec, 7), xalRevAppend(alAt(drec, 8), xalRevAppend(alAt(drec, 2), acc))),
			),
		)
	}
}

// Push both sides of every parsed law onto the shared static-validation expression worklist.
func xalCollectStkFromLaws(laws any, acc any) any {
	if (laws == nil) {
		return acc
	} else {
		f := alHead(laws)
		return xalCollectStkFromLaws(alTail(laws), alCons(nth(3, f), alCons(nth(4, f), acc)))
	}
}

// Runs all static soundness and hygiene gates (duplicates, collisions, matches, div0, typed-vecs, type topo-sort).
func xalTranslateValidate(tdecls any, defuns any, laws any, topOther any, tenv any) any {
	stk0 := xalRevAppend(topOther, nil)
	stk1 := xalCollectStkFromLaws(laws, stk0)
	stk2 := xalCollectStkFromDefuns(defuns, stk1)
	return xalLetOk(
		(_dup(xalCheckDupTdeclsLoop(tdecls, map[any]any{}, map[any]any{})))(
			_col(xalCheckLeanCollisions(tdecls, defuns, laws, tenv)),
			_mat(xalCheckMatchDupsLoop(stk2, tenv)),
			_dz(xalCheckDiv0Loop(stk2)),
			_iv(xalCheckI64vecParsed(defuns, laws, topOther, tenv)),
		),
		xalTopoSortTdecls(tdecls),
	)
}

// PROOF-2: a function with `requires` carries a proof obligation at every call site, which only the
// typed extraction generates (_h_req).  An untyped function (extracted to the AVal model) that calls
// or references such a function would silently skip the obligation, so fail closed (same rule as
// alien-verify: "cannot call typed/contracted function ... from untyped function").
// Collects the map of all functions carrying `requires` preconditions whose call sites must be statically checked.
func xalCollectReqNames(defuns any, acc any) any {
	if (defuns == nil) {
		return acc
	} else if (!(alAt(alHead(defuns), 6) == nil)) {
		return xalCollectReqNames(alTail(defuns), alPut(acc, alAt(alHead(defuns), 0), true))
	} else {
		return xalCollectReqNames(alTail(defuns), acc)
	}
}

// Scans an untyped function body for any call or reference to a precondition-bearing function.
func xalFindReqMention(stk any, reqs any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		if (e == nil) {
			return xalFindReqMention(alTail(stk), reqs)
		} else if symbolp(e) {
			if alHas(reqs, e) {
				return e
			} else {
				return xalFindReqMention(alTail(stk), reqs)
			}
		} else if pairp(e) {
			return xalFindReqMention(alCons(alHead(e), alCons(alTail(e), alTail(stk))), reqs)
		} else if vecp(e) {
			return xalFindReqMention(alTail(stk), reqs)
		} else {
			return xalFindReqMention(alTail(stk), reqs)
		}
	}
}

// Enforces PROOF-2 by rejecting untyped functions that call or mention functions with unchecked `requires` contracts.
func xalCheckUntypedReqCalls(defuns any, tsigs any, reqs any) any {
	if (defuns == nil) {
		return alCons(true, nil)
	} else if alHas(tsigs, alAt(alHead(defuns), 0)) {
		return xalCheckUntypedReqCalls(alTail(defuns), tsigs, reqs)
	} else {
		hit := xalFindReqMention(alAt(alHead(defuns), 2), reqs)
		if (hit == nil) {
			return xalCheckUntypedReqCalls(alTail(defuns), tsigs, reqs)
		} else {
			return alCons(nil, alCat("Lean verify error: untyped function '", alStr(alAt(alHead(defuns), 0)), "' calls or references '", alStr(hit), "' which has requires; add type annotations to the caller so the precondition is checked"))
		}
	}
}

// Runs call-graph/SCC/fuel analysis and emits the Lean 4 namespace with either inline prelude or AlienPrelude .olean import.
func xalTranslateEmitOpts(modName any, defuns any, tdeclsOrd any, laws any, defMap any, tenv any, usePre any) any {
	cg := xalBuildCallgraphLoop(defuns, defMap, map[any]any{})
	cyc := xalFindCycles(defuns, cg)
	dcnt0 := xalProperListLen(defuns)
	fpLim := func() any { if (dcnt0 > 256) { return dcnt0 }; return 256 }()
	nf := func() any { if (alLen(cyc) == 0) { return cyc }; return xalPropFuelLoop(defuns, cg, cyc, fpLim) }()
	mut := func() any { if (alLen(cyc) == 0) { return cyc }; return xalMarkMutualLoop(defuns, cg, cyc, nf, fpLim) }()
	nonf, mutf, wrapf := xalSplitDefunsLoop(defuns, nf, mut, nil, nil, nil)
	nonfOrd := xalTopoSort(nonf, cg)
	wrapfOrd := xalTopoSort(wrapf, cg)
	cgNoself := xalBuildNoselfCgLoop(mutf, cg, map[any]any{})
	mutfOrd := xalTopoSort(mutf, cgNoself)
	sPre := func() any { if alTruthy(usePre) { return xalEmitPreludeImport(modName) }; return xalEmitPrelude(modName) }()
	sTypes := xalEmitTypeDeclsLoop(tdeclsOrd, xalTenvSmap(tenv), xalTenvDmap(tenv), nil)
	nonfRes := xalEmitNonfuelDefunsLoop(nonfOrd, nf, map[any]any{}, tenv, cg, nil)
	if (alAt(nonfRes, 0) == nil) {
		return []any{nil, alAt(nonfRes, 1), 0, 0}
	} else {
		sNonf := alAt(nonfRes, 1)
		tsigs1 := alAt(nonfRes, 2)
		sMut := func() any {
			if (mutf == nil) {
				return ""
			} else if (alTail(mutf) == nil) {
				return xalEmitMutualDefun(alHead(mutf), nf, tenv)
			} else {
				return alCat("mutual\n", xalEmitDefunsLoop(mutf, 2, nf, tenv, nil), "end\n\n")
			}
		}()
		sWrap := xalEmitDefunsLoop(wrapfOrd, 3, nf, tenv, nil)
		mutTRes := xalEmitRecTypedLoop(mutfOrd, cyc, cg, nf, tsigs1, tenv, nil)
		if (alAt(mutTRes, 0) == nil) {
			return []any{nil, alAt(mutTRes, 1), 0, 0}
		} else {
			wrapTRes := xalEmitRecTypedLoop(wrapfOrd, cyc, cg, nf, alAt(mutTRes, 2), tenv, nil)
			if (alAt(wrapTRes, 0) == nil) {
				return []any{nil, alAt(wrapTRes, 1), 0, 0}
			} else {
				rq := xalCheckUntypedReqCalls(defuns, alAt(wrapTRes, 2), xalCollectReqNames(defuns, map[any]any{}))
				if (alHead(rq) == nil) {
					return []any{nil, alTail(rq), 0, 0}
				} else {
					sRecT := alCat(alAt(mutTRes, 1), alAt(wrapTRes, 1))
					sLaws := xalEmitLawsLoop(laws, nf, defMap, cg, tenv, nil)
					out := bytesConcat([]any{sPre, sTypes, sNonf, sMut, sWrap, sRecT, sLaws, "end ", modName, "\n"})
					dcnt := xalProperListLen(defuns)
					lcnt := xalCountLines(out)
					return []any{true, out, dcnt, lcnt}
				}
			}
		}
	}
}

// Runs call-graph/SCC/fuel analysis and emits the standalone Lean 4 namespace with inline prelude.
func xalTranslateEmit(modName any, defuns any, tdeclsOrd any, laws any, defMap any, tenv any) any {
	return xalTranslateEmitOpts(modName, defuns, tdeclsOrd, laws, defMap, tenv, nil)
}

// End-to-end AST-to-Lean 4 pipeline with optional precompiled AlienPrelude import (for --self-test).
func xalTranslateProgramOpts(forms0 any, modName any, usePre any) any {
	return xalLetOkOr(
		xalFailMv4,
		(nforms(xalMnormEval(forms0, nil)))(
			mforms(xalExpandModules(nforms)),
			forms(xalExpandThreadForms(mforms)),
			pinfo(xalVerifyPurityAndParse(forms)),
		),
		func() any {
			parsed := alTail(pinfo)
			defuns, tdecls, laws, defMap, tenv, topOther := xalCollectParsedLoop(
			parsed,
			nil,
			nil,
			nil,
			nil,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
		)
			vres := func() any {
				// with-arena
				return xalTranslateValidate(tdecls, defuns, laws, topOther, tenv)
			}()
			if (alHead(vres) == nil) {
				return alValues(nil, alTail(vres), 0, 0)
			} else {
				r := xalTranslateEmitOpts(modName, defuns, alTail(vres), laws, defMap, tenv, usePre)
				return alValues(alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3))
			}
		}(),
	)
}

// End-to-end AST-to-Lean 4 pipeline: module expansion, `->>` desugaring, purity/soundness audits, and standalone emission.
func xalTranslateProgram(forms0 any, modName any) any {
	return xalTranslateProgramOpts(forms0, modName, nil)
}

// Locates a trusted Lean 4 binary (explicit path, user-owned ~/.local|~/.elan dirs, PATH, or system bin).
// !caps: (!fs-ro !exec)
func xalResolveLean(explicit any) any {
	if ((!(explicit == nil)) && alTruthy(xalExecutableP(explicit))) {
		return explicit
	} else {
		shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac"
		ex := sysExec([]any{"/bin/sh", "-c", shCmd}, "")
		found := func() any { if (nth(0, ex) == 0) { return xalTrimRight(nth(1, ex)) }; return "" }()
		if ((alLen(found) > 0) && alTruthy(xalExecutableP(found))) {
			return found
		} else if alTruthy(xalExecutableP("/usr/local/bin/lean")) {
			return "/usr/local/bin/lean"
		} else if alTruthy(xalExecutableP("/usr/bin/lean")) {
			return "/usr/bin/lean"
		} else {
			return nil
		}
	}
}

// Executes the Lean 4 kernel on a generated self-test file with bounded worker threads and optional LEAN_PATH for precompiled AlienPrelude.olean.
// !caps: !exec
func xalStRunLeanOpts(leanBin any, tmpDir any, path any, threads any, usePre any) any {
	tstr := alStr(threads)
	if alTruthy(usePre) {
		return sysExec(
			[]any{
				"/bin/sh",
				"-c",
				"LEAN_PATH=\"$1\" exec -- \"$2\" -j \"$3\" \"--root=$4\" \"$5\"",
				"_",
				tmpDir,
				leanBin,
				tstr,
				tmpDir,
				path,
			},
			"",
		)
	} else {
		return sysExec([]any{leanBin, "-j", tstr, alCat("--root=", tmpDir), path}, "")
	}
}

// Executes the Lean 4 kernel on a generated self-test file rooted in a private temp directory.
// !caps: !exec
func xalStRunLean(leanBin any, tmpDir any, path any) any {
	return xalStRunLeanOpts(leanBin, tmpDir, path, 4, nil)
}

// Precompiles the exact shared AlienPrelude body once into tmp-dir/AlienPrelude.olean with zero sorry and zero warnings.
// !caps: (!io !fs !exec)
func xalStBuildPrelude(leanBin any, tmpDir any, threads any) any {
	preLean := alCat(tmpDir, "/AlienPrelude.lean")
	preOlean := alCat(tmpDir, "/AlienPrelude.olean")
	src := bytesConcat(
		[]any{
			"-- Precompiled Alien Lean 4 Core Prelude (for --self-test)\n",
			"namespace AlienPrelude\n\n",
			xalEmitPreludeBody(),
			"end AlienPrelude\n",
		},
	)
	_w := writeFile(preLean, src)
	ex := sysExec(
		[]any{leanBin, "-j", alStr(threads), alCat("--root=", tmpDir), "-o", preOlean, preLean},
		"",
	)
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	noSorry := ((!(alTruthy(xalStrContainsP(src, "sorry")))) &&
		(!(alTruthy(xalStrContainsP(out, "sorryAx")))) &&
		(!(alTruthy(xalStrContainsP(err, "sorryAx")))) &&
		(!(alTruthy(xalStrContainsP(out, "uses 'sorry'")))) &&
		(!(alTruthy(xalStrContainsP(err, "uses 'sorry'")))) &&
		(!(alTruthy(xalStrContainsP(out, "uses `sorry`")))) &&
		(!(alTruthy(xalStrContainsP(err, "uses `sorry`")))))
	noWarn := ((!(alTruthy(xalStrContainsP(out, "warning:")))) &&
		(!(alTruthy(xalStrContainsP(err, "warning:")))))
	hasOlean := xalRegularFileP(preOlean)
	ok := alAnd(
		(rc == 0),
		func() any {
			return alAnd(noSorry, func() any { return alAnd(noWarn, func() any { return hasOlean }) })
		},
	)
	if alTruthy(ok) {
		return true
	} else {
		print(alCat("[FAIL] alien-prelude-olean -- rc=", alStr(rc), " olean=", func() any { if alTruthy(hasOlean) { return "t" }; return "nil" }(), " no_sorry=", func() any { if alTruthy(noSorry) { return "t" }; return "nil" }(), " no_warn=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " err=", err, " out=", out))
		return nil
	}
}

// Prints a standardized `[PASS]` or `[FAIL]` self-test line with optional diagnostic detail.
// !caps: !io
func xalStReport(name any, ok any, detail any) any {
	print(alCat(func() any { if alTruthy(ok) { return "[PASS] " }; return "[FAIL] " }(), name, func() any { if (alLen(detail) == 0) { return "" }; return alCat(" -- ", detail) }()))
	return ok
}

// Optional-tool preflight: a Lean-kernel check without a lean binary is an explicit [SKIP]
// (counted as neither PASS nor FAIL), never silently omitted.
// !caps: !io
func xalStSkip(name any) any {
	print(alCat("[SKIP] ", name, ": lean not found"))
	return true
}

// Verifies that every negative test snippet in a list parses cleanly and is rejected by `xal-translate-program`.
func xalStAllRejectedP(srcs any) any {
	if (srcs == nil) {
		return true
	} else {
		return xalLetOkNil(
			p(xalParseLisp(alHead(srcs)))(),
			func() any {
				ok, _msg, _dc, _lc := xalTranslateProgram(p, "RejectTest")
				if (ok == nil) {
					return xalStAllRejectedP(alTail(srcs))
				} else {
					return nil
				}
			}(),
		)
	}
}

// Verifies that every invalid-literal snippet (such as f64 floats) fails closed in `xal-parse-lisp`.
func xalStAllParseFailP(srcs XalStrList) bool {
	return xalListAllP(
		func(s any) any {
			return (alHead(xalParseLisp(s)) == nil)
		},
		srcs,
	)
}

// Self-test verifying rejection of impure ops, malformed bindings, builtin shadowing, arity errors, and f64 literals.
// !caps: !io
func xalStPurityReject() any {
	badSrcs := []any{
		"(def bad-map (make-map) (map))",
		"(def map-put (m k v) !io (print k)) (def bad-map () (map 'a 1))",
		"(def bad-key (m k) (get m k))",
		"(def bad-nested-key (v) (let ((k (map 'slot v))) (member k (list k))))",
		"(def bad-shadow (m k other) (if (symbolp k) (let ((k other)) (has m k)) nil))",
		"(def empty () nil) (def bad-ref () (if empty 1 2))",
		"(defvar g 42) (defun f (x) (+ x g))",
		"(defun bad (x) (progn (setq x 1) x))",
		"(defun bad-w (x) (while (> x 0) x))",
		"(defun bad-io (x) (print x))",
		"(defun bad-err (x) (print-err x))",
		"(defun bad-rf (p) (read-file p))",
		"(defun bad-wf (p s) (write-file p s))",
		"(defun bad-bwf (p s n) (bytes-write-file p s n))",
		"(defun bad-rl () (read-line))",
		"(defun bad-mm (p) (mmap-file p))",
		"(defun bad-sys () (sys-time-ns))",
		"(defun bad-exec () (sys-exec '(\"/bin/true\") \"\"))",
		"(defun bad-ux (p) (unix-listen p))",
		"(defun bad-sp (f a) (spawn f a))",
		"(defun bad-pm (f xs) (pmap f xs))",
		"(defun bad-snd (p m) (send p m))",
		"(defun bad-rcv () (recv))",
		"(defun bad-rt () (recv-timeout 10))",
		"(defun bad-mon (p) (monitor p))",
		"(defun bad-nd () (node-listen \"127.0.0.1\" 9000))",
		"(defun bad-jit () (xa-jit-sandbox-stats))",
		"(defun bad-elf (p b) (xa-write-elf-raw p b))",
		"(defun bad-try (f) (xa-try f))",
		"(defun bad-e () (error \"boom\"))",
		"(defun bad-rv () (return-val 1))",
		"(defun bad-cr () (catch-return 1))",
		"(defun bad-f64v () (f64-vec-axpy nil nil nil))",
		"(data A (Dup)) (data B (Dup (x i64)))",
		"(defstruct CycA (b CycB)) (defstruct CycB (a CycA))",
		"(defun bad-let1 () (let ((x 1 2)) x))",
		"(defun bad-let2 () (let (x . 1) 0))",
		"(defun bad-let3 () (let ((x 1 (setq y 2))) x))",
		"(defun bad-let4 () (let* ((1 2)) 0))",
		"(defun bad-fut () (future 1))",
		"(defun bad-frc (x) (force x))",
		"(defun bad-futp (x) (futurep x))",
		"(defun bad-pmv (f v) (pmap-vec f v))",
		"(defun bad-pfold (f c i v) (pfold f c i v))",
		"(def bad-bare-let () let)",
		"(def bad-bare-parlet () par-let)",
		"(def f ((x i64)) i64 (+ x 1))",
		"(def g ((x f64)) f64 x)",
		"(def if (a b c) !io a)",
		"(def bad-ar1 ((x int)) -> int (fx+ x 2 3))",
		"(def bad-ar2 () (/ 100 5 2))",
		"(def bad-ar3 () (< 1 2 3))",
		"(def bad-ar4 (x) (car x x))",
		"(def bad-ar5 () (-))",
		"(def bad-ar6 (x) (fx- x 1 2))",
		"(def bad-ar7 (x) (put x 1))",
		"(def bad-ar8 () (make-map 1))",
		"(def bad-case-vec ((v i64-vec) (k symbol)) -> i64 (case k (quote (i64-vec-ref v 999)) (else 0)))",
		"(def bad-let-veclit ((v i64-vec)) -> i64 (let ((__xa_vec_lit (i64-vec-ref v 999))) __xa_vec_lit))",
		"(def bad-match-vec ((v i64-vec) (k symbol)) -> i64 (match k (quote (i64-vec-ref v 999))))",
		"(def bad-cond-vec ((v i64-vec) (quote bool)) -> i64 (cond (quote (i64-vec-ref v 999)) (t 0)))",
		"(let ((__xa_vec_lit (i64-vec-ref (i64-vec-make 1 0) 999))) __xa_vec_lit)",
		"(def bad-mgo-key (m k d) (map-get-or m k d))",
		"(def bad-go-key (m k d) (get-or m k d))",
		"(def bad-mgo-ar (m) (map-get-or m 'a))",
		"(def bad-vgo-ar (v) (vec-get-or v 0))",
		"(def bad-lho-ar (xs) (list-head-or xs))",
		"(def bad-pgo (p) (pvec-get-or p 0 -1))",
		"(def bad-tpl (s) (try-parse-lisp s))",
		"(def bad-ty-vec ((v (vec i64 str))) v)",
		"(def bad-ty-map ((m (map i64))) m)",
		"(def bad-ty-pvec ((p (pvec i64 str))) p)",
		"(def bad-ty-uvec ((v (!vec i64 str))) v)",
		"(def bad-ty-umap ((m (!map i64))) m)",
		"(def bad-ty-ulist ((xs (!list i64))) xs)",
		"(struct BadS (v (vec i64 str)))",
		"(data BadD (C (m (map i64))))",
	}
	allBadRej := xalStAllRejectedP(badSrcs)
	p3 := xalParseLisp("(def ok-var (a) (list (+ a 1 2) (- a) (fx- a 1) (* a a a) (append a a a) (+) (list))) (def empty () nil) (def ok () (empty)) (def shadow (empty) empty) (defun ok-quote (op) (or (eq op 'defvar) (eq op 'setq))) (data (Opt a) (OEmpty) (OSome (v a))) (def unwrap-opt ((o (Opt a)) (d a)) -> a (match o ((OEmpty) d) ((OSome x) x))) (def ok-any ((x any) (v (vec any))) -> any x) (def ok-uniq ((v (!vec i64)) (m (!map str i64))) -> (!vec i64) v) (struct CBox (v (vec i64)) (m (map str i64)) (pv (pvec i64)) (pr (pair str i64)) (xs (list i64))) (def ok-ct ((v (!vec i64)) (m (!map str i64)) (pv (pvec i64)) (xs (list i64))) -> (pair str i64) (cons \"k\" (+ (map-get-or m \"a\" 0) (get-or m \"b\" 1) (vec-get-or v 0 2) (list-head-or xs 3))))")
	r3 := func() any { if alTruthy(alHead(p3)) { return xalVerifyPurityLoop(alTail(p3)) }; return alCons(nil, "parse") }()
	t3 := func() any {
		if (alTruthy(alHead(p3)) && alTruthy(alHead(r3))) {
			ok, lc, _dc, _lc := xalTranslateProgram(alTail(p3), "ContainerParity")
			return alAnd(
				ok,
				func() any {
					return alAnd(
						xalStrContainsP(lc, "aMapGetOr"),
						func() any {
							return alAnd(
								xalStrContainsP(lc, "aMapGetOrList_remove_ne"),
								func() any {
									return alAnd(
										xalStrContainsP(lc, "aVecGetOr"),
										func() any {
											return xalStrContainsP(lc, "aListHeadOr")
										},
									)
								},
							)
						},
					)
				},
			)
		} else {
			return nil
		}
	}()
	flBad := []any{
		"(def bad-fl () 1.5)",
		"(def bad-fl () -0.0)",
		"(def bad-fl () '(a 1e5))",
		"(def bad-fl () (list 2E-3 +1.25 1.0e+22))",
	}
	flOk := xalParseLisp("(def ok-fl () (list 'a.b 'e5 '1e '1. '.5 '1.2.3 '1/2 '0x1f 12 -7))")
	flRej := xalStAllParseFailP(flBad)
	pass := alAnd(
		allBadRej,
		func() any {
			return alAnd(
				(!(alHead(r3) == nil)),
				func() any {
					return alAnd(
						(!(t3 == nil)),
						func() any {
							return alAnd(flRej, func() any { return (!(alHead(flOk) == nil)) })
						},
					)
				},
			)
		},
	)
	return xalStReport(
		"purity-refuses-defvar-setq",
		pass,
		func() any { if alTruthy(pass) { return alCat("rejected ", alStr(alLen(badSrcs)), " impure or unmodeled cases + float literals (fail closed); accepted quoted symbols") }; return "FAILED strict purity/validation check" }(),
	)
}

// Confirms Lean's `#print axioms` output contains no `sorryAx` dependency.
func xalStNoSorryAxP(out any, err any) any {
	return ((!(alTruthy(xalStrContainsP(out, "sorryAx")))) &&
		(!(alTruthy(xalStrContainsP(err, "sorryAx")))))
}

// Confirms Lean kernel compilation produced zero `warning:` diagnostics on stdout or stderr.
func xalStNoWarnP(out any, err any) any {
	return ((!(alTruthy(xalStrContainsP(out, "warning:")))) &&
		(!(alTruthy(xalStrContainsP(err, "warning:")))))
}

// Returns a precomputed Lean kernel result from the parallel pool map, or runs Lean serially with optional precompiled prelude.
// !caps: !exec
func xalStGetLeanRes(leanBin any, tmpDir any, resMap any, key any, path any, usePre any) any {
	if ((!(resMap == nil)) && alHas(resMap, key)) {
		return alGet(resMap, key)
	} else {
		return xalStRunLeanOpts(leanBin, tmpDir, path, 4, usePre)
	}
}

// Actor worker loop executing queued Lean kernel verification jobs under `xa-try` and replying to the pool coordinator.
// !caps: (!actors !exec !try)
func xalStLeanWorker(parent any, leanBin any, tmpDir any, threads any, usePre any) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		key := alHead(job)
		path := alHead(alTail(job))
		tr := xaTry(
			func() any {
				return xalStRunLeanOpts(leanBin, tmpDir, path, threads, usePre)
			},
		)
		ex := func() any { if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) { return alAt(tr, 1) }; return []any{-1, "", alCat("lean worker exception: ", alStr(alAt(tr, 1)))} }()
		send(parent, []any{self(), key, ex})
		return true
	}()
	if alTruthy(cont) {
		return xalStLeanWorker(parent, leanBin, tmpDir, threads, usePre)
	} else {
		return nil
	}
}

// Spawns and monitors a fixed pool of Lean kernel worker actors for parallel `--self-test` execution.
// !caps: (!actors !exec !try)
func xalStSpawnLeanWorkers(parent any, leanBin any, tmpDir any, threads any, usePre any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(xalStLeanWorker, []any{parent, leanBin, tmpDir, threads, usePre})
		monitor(pid)
		return xalStSpawnLeanWorkers(
			parent,
			leanBin,
			tmpDir,
			threads,
			usePre,
			alWrap((n - 1)),
			alCons(pid, acc),
		)
	}
}

// Deals the initial wave of Lean self-test jobs to worker actors, shutting down excess idle workers.
// !caps: !actors
func xalStDispatchInit(pids any, jobs any, pending any, active any) any {
	if (pids == nil) {
		return alValues(jobs, pending, active)
	} else if (jobs == nil) {
		send(alHead(pids), nil)
		return xalStDispatchInit(alTail(pids), nil, pending, active)
	} else {
		wpid := alHead(pids)
		job := alHead(jobs)
		jkey := alHead(job)
		send(wpid, job)
		return xalStDispatchInit(alTail(pids), alTail(jobs), alWrap((pending + 1)), alPut(active, wpid, jkey))
	}
}

// Marks remaining queued jobs as failed if all worker actors crash before the queue drains.
func xalStFailQueued(remJobs any, reason any, resMap any) any {
	if (remJobs == nil) {
		return resMap
	} else {
		jkey := alHead(alHead(remJobs))
		return xalStFailQueued(
			alTail(remJobs),
			reason,
			alPut(resMap, jkey, []any{-1, "", alCat("lean worker crashed: ", alStr(reason))}),
		)
	}
}

// Builds the live-worker PID membership set used to filter monitor `down` notices in xal-st-pool-loop.
func xalStInitLive(pids any, m any) any {
	if (pids == nil) {
		return m
	} else {
		return xalStInitLive(alTail(pids), alPut(m, alHead(pids), true))
	}
}

// Coordinator loop collecting Lean worker results, dispatching queued jobs, and draining monitored actor `down` notices before exit.
// !caps: !actors
func xalStPoolLoop(remJobs any, pending any, alive any, resMap any, active any, live any) any {
	if ((pending <= 0) && (alive <= 0)) {
		return resMap
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
			wpid := nth(1, msg)
			if (!(alHas(live, wpid))) {
				return xalStPoolLoop(remJobs, pending, alive, resMap, active, live)
			} else {
				reason := nth(2, msg)
				jkey := alGet(active, wpid)
				nlive := alDel(live, wpid)
				nalive := alWrap((alive - 1))
				if (jkey == nil) {
					return xalStPoolLoop(remJobs, pending, nalive, resMap, active, nlive)
				} else {
					nactive := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
					nrmap := alPut(resMap, jkey, []any{-1, "", alCat("lean worker crashed: ", alStr(reason))})
					npend := alWrap((pending - 1))
					if ((npend <= 0) && pairp(remJobs)) {
						return xalStPoolLoop(nil, 0, nalive, xalStFailQueued(remJobs, reason, nrmap), nactive, nlive)
					} else {
						return xalStPoolLoop(remJobs, npend, nalive, nrmap, nactive, nlive)
					}
				}
			}
		} else if (pairp(msg) && alHas(live, nth(0, msg))) {
			wpid := nth(0, msg)
			jkey := nth(1, msg)
			ex := nth(2, msg)
			nactive := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
			nrmap := alPut(resMap, jkey, ex)
			if (remJobs == nil) {
				send(wpid, nil)
				return xalStPoolLoop(nil, alWrap((pending - 1)), alive, nrmap, nactive, live)
			} else {
				njob := alHead(remJobs)
				njkey := alHead(njob)
				send(wpid, njob)
				return xalStPoolLoop(alTail(remJobs), pending, alive, nrmap, alPut(nactive, wpid, njkey), live)
			}
		} else {
			return xalStPoolLoop(remJobs, pending, alive, resMap, active, live)
		}
	}
}

// Runs a batch of Lean kernel check files in parallel across up to `max-jobs` monitored worker actors.
// !caps: (!actors !exec !try)
func xalStRunLeanPool(leanBin any, tmpDir any, jobs any, maxJobs any, threads any, usePre any) any {
	if (jobs == nil) {
		return map[any]any{}
	} else {
		nw := xalMin2(maxJobs, xalProperListLen(jobs))
		pids := xalStSpawnLeanWorkers(self(), leanBin, tmpDir, threads, usePre, nw, nil)
		live0 := xalStInitLive(pids, map[any]any{})
		rem, pend, active := xalStDispatchInit(pids, jobs, 0, map[any]any{})
		return xalStPoolLoop(rem, pend, nw, map[any]any{}, active, live0)
	}
}

// Gathers all `(key path)` Lean execution jobs from prepared self-test suites tagged `'run`.
func xalStCollectJobs(preps any, acc any) any {
	if (preps == nil) {
		return reverse(acc)
	} else {
		p := alHead(preps)
		if alEq(alAt(p, 0), alSym("run")) {
			return xalStCollectJobs(alTail(preps), xalRevAppend(alAt(p, 1), acc))
		} else {
			return xalStCollectJobs(alTail(preps), acc)
		}
	}
}

// Prepares the core live-kernel self-test covering maps, pure-Int companions, mutual recursion, and algebraic laws.
// !caps: !fs
func xalStPrepLive(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		src := alCat("(defun env-put (env k v) (if (symbolp k) (map-put env k v) env))\n", "(defun env-get (env k) (if (symbolp k) (map-get env k) nil))\n", "(defun poly-factored (a b c) (* a (+ b c)))\n", "(defun poly-expanded (a b c) (+ (* a b) (* a c)))\n", "(defun list-rev-acc (xs acc)\n", "  (if (null xs) acc (list-rev-acc (cdr xs) (cons (car xs) acc))))\n", "(defun list-rev (xs) (list-rev-acc xs nil))\n", "(defun even-p (n) (if (<= n 0) t (odd-p (- n 1))))\n", "(defun odd-p (n) (if (<= n 0) nil (even-p (- n 1))))\n", "(bidi-law mul-distrib (x y z) (* x (+ y z)) (+ (* x y) (* x z)))\n", "(law sub-add-cancel (x y) (- (+ x y) y) x)\n", "(law car-cons (a b) (car (cons a b)) a)\n", "(law cdr-cons (a b) (cdr (cons a b)) b)\n", "(law append-nil-l (xs) (append nil xs) xs)\n", "(law if-true (a b) (if t a b) a)\n")
		pres := xalParseLisp(src)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, lcnt := xalTranslateProgramOpts(alTail(pres), "SelfTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				lpath := alCat(tmpDir, "/live.lean")
				extraChecks := alCat("\n-- Live kernel theorem checks on extracted defs\n", "theorem st_poly_eq (a b c : Int) : SelfTest.poly_expanded_int a b c = SelfTest.poly_factored_int a b c := by\n", "  simp [SelfTest.poly_expanded_int, SelfTest.poly_factored_int, Int.mul_add]\n", "theorem st_env_same (env v : SelfTest.AVal) (s : String) : SelfTest.env_get (SelfTest.env_put env (.sym s) v) (.sym s) = v := by\n", "  cases env <;> simp [SelfTest.env_get, SelfTest.env_put]\n", "theorem st_even_4 : SelfTest.even_p 10 (.int 4) = SelfTest.aTrue := by rfl\n", "theorem st_rev_123 : SelfTest.list_rev 10 (SelfTest.aList [.int 1, .int 2, .int 3]) = SelfTest.aList [.int 3, .int 2, .int 1] := by rfl\n", "#print axioms SelfTest.law_mul_distrib\n", "#print axioms SelfTest.law_sub_add_cancel\n", "#print axioms SelfTest.law_car_cons\n", "#print axioms st_poly_eq\n", "#print axioms st_env_same\n")
				fullLean := alCat(leanCode, extraChecks)
				noSorrySrc := (!(alTruthy(xalStrContainsP(fullLean, "sorry"))))
				writeFile(lpath, fullLean)
				return []any{alSym("run"), []any{[]any{"live", lpath}}, []any{lpath, dcnt, lcnt, noSorrySrc}}
			}
		}
	}
}

// Evaluates the Lean kernel output of the core live self-test and reports zero-sorry verification status.
// !caps: (!io !exec)
func xalStFinishLive(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("live-lean4-kernel")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("live-lean4-kernel", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		lpath := alAt(st, 0)
		dcnt := alAt(st, 1)
		lcnt := alAt(st, 2)
		noSorrySrc := alAt(st, 3)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "live", lpath, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		pass := alAnd((rc == 0), func() any { return alAnd(noSorrySrc, func() any { return noSorryAx }) })
		return xalStReport(
			"live-lean4-kernel",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 defuns=", alStr(dcnt), " lean_lines=", alStr(lcnt), " bin=", leanBin) }; return alCat("rc=", alStr(rc), " err=", err, " out=", out) }(),
		)
	}
}

// Prepares the typed self-test covering structs, `fdiv`/`fmod`, fixnum wrapping, UTF-8 indexing, and map equality.
// !caps: !fs
func xalStPrepTyped(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		src := alCat("(defstruct tseg (a tfpt) (b tfpt))\n", "(defstruct tfpt (x f64) (y f64))\n", "(defstruct tpoint (x i64) (y i64))\n", "(defstruct tbox (val i64))\n", "(struct tpair (fst i64) (snd i64))\n", "(def nested-keys ()\n", "  (let* ((k (map 'a 1 'b 2)) (other (map 'b 2 'a 1))\n", "         (m (map k 7)) (updated (put m other 8)))\n", "    (list (get m other) (has m other) (len updated) (get updated k)\n", "          (len (del m other)) (length (member other (list k)))\n", "          (cdr (assoc other (list (cons k 7)))))))\n", "(defun tadd ((x i64) (y i64)) -> i64 (+ x y))\n", "(defun tdiv ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (/ a b))\n", "(defun tmod ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (mod a b))\n", "(defun safe-div ((a i64) (b i64)) -> i64 (if (= b 0) 0 (/ a b)))\n", "(defun tfxadd ((x i64) (y i64)) -> i64 (fx+ x y))\n", "(defun tplet (x) (let ((x 1) (y x)) (+ x y)))\n", "(defun tfpt-swap ((p tfpt)) -> tfpt (make-tfpt (tfpt-y p) (tfpt-x p)))\n", "(defun tclamp ((x i64) (lo i64) (hi i64)) -> i64 (if (< x lo) lo (if (> x hi) hi x)))\n", "(defun tin-range ((x i64) (lo i64) (hi i64)) -> bool (and (<= lo x) (<= x hi)))\n", "(defun-local tpt-sum ((p tpoint)) -> i64 (tadd (tpoint-x p) (tpoint-y p)))\n", "(def tpair-sum ((p tpair)) -> i64 (tadd (tpair-fst p) (tpair-snd p)))\n", "(def- short-demo (s xs)\n", "  (bind (a b) (values (len s) (byte s 0))\n", "    (let* ((m0 (map \"k\" a))\n", "           (m1 (put m0 \"b\" b))\n", "           (m2 (del m1 \"b\"))\n", "           (s1 (cat (sub s 0 2) (str (+ a (int 3))))))\n", "      (if (has m2 \"k\")\n", "        (list (get m2 \"k\") (at xs 0) (sym s1) (len (map)) (put xs 0 99))\n", "        nil))))\n")
		pres := xalParseLisp(src)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, lcnt := xalTranslateProgramOpts(alTail(pres), "TypedTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				lpath := alCat(tmpDir, "/typed.lean")
				hasDoc := xalStrContainsP(leanCode, "/-- Alien type: (x : Int) -> (y : Int) -> Int -/")
				hasStruct := xalStrContainsP(leanCode, "structure Tpoint where")
				hasBox := xalStrContainsP(leanCode, "structure Tbox where")
				hasPair := xalStrContainsP(leanCode, "structure Tpair where")
				extraChecks := alCat("\n-- Typed native Lean 4 kernel checks\n", "example : TypedTest.Tpoint := { x := 3, y := 4 }\n", "example : TypedTest.Tbox := { val := 42 }\n", "example : TypedTest.Tpair := { fst := 1, snd := 2 }\n", "theorem st_tadd_comm (x y : Int) : TypedTest.tadd_typed x y = TypedTest.tadd_typed y x := by\n", "  simp [TypedTest.tadd_typed]; omega\n", "theorem st_tclamp_bounds (x lo hi : Int) (h : lo <= hi) :\n", "    lo <= TypedTest.tclamp_typed x lo hi ∧ TypedTest.tclamp_typed x lo hi <= hi := by\n", "  simp [TypedTest.tclamp_typed]; split <;> (try split) <;> omega\n", "theorem st_tin_range (x lo hi : Int) : TypedTest.tin_range_typed x lo hi = true <-> (lo <= x ∧ x <= hi) := by\n", "  simp [TypedTest.tin_range_typed]\n", "theorem st_tpoint_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n", "    TypedTest.tpt_sum (TypedTest.make_tpoint (.int a) (.int b)) = .int (a + b) := by\n", "  have h1 : -9223372036854775808 ≤ a := by omega\n", "  have h2 : a ≤ 9223372036854775807 := by omega\n", "  have h3 : -9223372036854775808 ≤ b := by omega\n", "  have h4 : b ≤ 9223372036854775807 := by omega\n", "  simp [TypedTest.tpt_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n", "theorem st_tpair_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n", "    TypedTest.tpair_sum (TypedTest.make_tpair (.int a) (.int b)) = .int (a + b) := by\n", "  have h1 : -9223372036854775808 ≤ a := by omega\n", "  have h2 : a ≤ 9223372036854775807 := by omega\n", "  have h3 : -9223372036854775808 ≤ b := by omega\n", "  have h4 : b ≤ 9223372036854775807 := by omega\n", "  simp [TypedTest.tpair_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n", "theorem st_short_demo :\n", "    TypedTest.short_demo (.str \"ABC\") (.vec [.int 7]) =\n", "      TypedTest.aList [.int 3, .int 7, .sym \"ab6\", .int 0, .vec [.int 99]] := by\n", "  decide\n", "theorem st_fdiv_neg : TypedTest.tdiv_typed 7 (-2) = -4 ∧ TypedTest.tmod_typed 7 (-2) = -1 := by decide\n", "theorem st_safe_div : TypedTest.safe_div_typed 7 (-2) = -4 ∧ TypedTest.safe_div_typed 7 0 = 0 := by decide\n", "theorem st_div0_err : TypedTest.aDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aMod (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxMod (.int 7) (.int 0) = .err \"div0\" := by decide\n", "theorem st_i64vec_disjoint : TypedTest.aI64VecP (.vec [.str \"a\"]) = .nil ∧ TypedTest.aVecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = .nil ∧ TypedTest.aI64VecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = TypedTest.aTrue := by decide\n", "theorem st_neg_idx_set : TypedTest.aVecSet (.vec [.int 1, .int 2]) (.int (-1)) (.int 9) = .vec [.int 1, .int 9] ∧ TypedTest.aI64VecRef (TypedTest.aI64VecSet (TypedTest.aI64VecMake (.int 3) (.int 1)) (.int (-1)) (.int 7)) (.int (-1)) = .int 7 := by decide\n", "theorem st_i64vec_sum_exact : TypedTest.aI64VecSum (TypedTest.aI64VecFromList (TypedTest.aList [.int 1152921504606846975, .int 1])) = .int 1152921504606846976 := by decide\n", "open TypedTest in\n", "theorem st_f32_int_single_round :\n", "    aValToF32Bits (.int 9007199791611904) = 1509949440 ∧\n", "    aValToF32Bits (.int (-9007199791611905)) = 3657433089 ∧\n", "    aPut (aF32VecMake (.int 1) (.int 0)) (.int 0) (.int 9007199791611905) = .f32vec [1509949441] := by decide\n", "theorem st_utf8_bytes : TypedTest.aLen (.str \"\\u00e9\") = .int 2 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 0) = .int 195 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 1) = .int 169 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int (-1)) = .int 169 ∧ TypedTest.aSubstring (.str \"\\u00e9a\") (.int 0) (.int 2) = .str \"\\u00e9\" := by decide\n", "theorem st_eq_heap_err : TypedTest.aEq (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = .err \"eq-heap\" ∧ TypedTest.aEq (.int 1152921504606846976) (.int 1152921504606846976) = .err \"eq-bigint\" ∧ TypedTest.aEqual (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = TypedTest.aTrue := by simp\n", "theorem st_map_eq_order : TypedTest.aEqual (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"a\") (.int 1)) (.sym \"b\") (.int 2)) (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"b\") (.int 2)) (.sym \"a\") (.int 1)) = TypedTest.aTrue := by simp\n", "open TypedTest in\n", "theorem st_extracted_nested_keys : nested_keys = aList [.int 7, aTrue, .int 1, .int 8, .int 0, .int 1, .int 7] := by simp [nested_keys]\n", "#print axioms st_extracted_nested_keys\n", "theorem st_fx_bigint_err : TypedTest.aFxAdd (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" ∧ TypedTest.aFxLt (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" := by decide\n", "theorem st_fx_wrap : TypedTest.tfxadd_typed 1152921504606846975 1 = -1152921504606846976 := by decide\n", "theorem st_plet_par : TypedTest.tplet_int 10 = 11 := by rfl\n", "theorem st_at_str_byte : TypedTest.aAt (.str \"ABC\") (.int 0) = .int 65 ∧ TypedTest.aAt (.str \"ABC\") (.int (-1)) = .int 67 := by decide\n", "theorem st_map_overwrite_len : TypedTest.aMapLen (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.str \"k\") (.int 1)) (.str \"k\") (.int 2)) = .int 1 := by rfl\n", "#print axioms st_tadd_comm\n", "#print axioms st_tclamp_bounds\n", "#print axioms st_tpoint_sum\n", "#print axioms st_tpair_sum\n", "#print axioms st_short_demo\n", "#print axioms st_fdiv_neg\n", "#print axioms st_safe_div\n", "#print axioms st_div0_err\n", "#print axioms st_i64vec_disjoint\n", "#print axioms st_neg_idx_set\n", "#print axioms st_i64vec_sum_exact\n", "#print axioms st_f32_int_single_round\n", "#print axioms st_utf8_bytes\n", "#print axioms st_eq_heap_err\n", "#print axioms st_map_eq_order\n", "#print axioms st_fx_bigint_err\n", "#print axioms st_fx_wrap\n", "#print axioms st_plet_par\n", "#print axioms st_at_str_byte\n", "#print axioms st_map_overwrite_len\n")
				fullLean := alCat(leanCode, extraChecks)
				noSorrySrc := (!(alTruthy(xalStrContainsP(fullLean, "sorry"))))
				writeFile(lpath, fullLean)
				return []any{
					alSym("run"),
					[]any{[]any{"typed", lpath}},
					[]any{lpath, dcnt, lcnt, hasDoc, hasStruct, hasBox, hasPair, noSorrySrc},
				}
			}
		}
	}
}

// Verifies Lean kernel acceptance, emitted doc/structure signatures, and zero-sorry status for the typed suite.
// !caps: (!io !exec)
func xalStFinishTyped(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("typed-lean4-kernel")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("typed-lean4-kernel", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		lpath := alAt(st, 0)
		dcnt := alAt(st, 1)
		lcnt := alAt(st, 2)
		hasDoc := alAt(st, 3)
		hasStruct := alAt(st, 4)
		hasBox := alAt(st, 5)
		hasPair := alAt(st, 6)
		noSorrySrc := alAt(st, 7)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "typed", lpath, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					hasDoc,
					func() any {
						return alAnd(
							hasStruct,
							func() any {
								return alAnd(
									hasBox,
									func() any {
										return alAnd(hasPair, func() any { return alAnd(noSorrySrc, func() any { return noSorryAx }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"typed-lean4-kernel",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 typed_defuns=", alStr(dcnt), " lean_lines=", alStr(lcnt)) }; return alCat("rc=", alStr(rc), " has_doc=", func() any { if alTruthy(hasDoc) { return "t" }; return "nil" }(), " has_struct=", func() any { if alTruthy(hasStruct) { return "t" }; return "nil" }(), " has_box=", func() any { if alTruthy(hasBox) { return "t" }; return "nil" }(), " has_pair=", func() any { if alTruthy(hasPair) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Prepares the contract auto-proof self-test covering 11 `requires`/`ensures` theorems over ints, lists, and `i64-vec`.
// !caps: !fs
func xalStPrepContracts(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		src := alCat("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n", "  (requires (<= lo hi))\n", "  (ensures (and (>= result lo) (<= result hi)))\n", "  (if (< x lo) lo (if (> x hi) hi x)))\n", "(def abs-val ((x i64)) -> i64\n", "  (ensures (>= result 0))\n", "  (if (< x 0) (- 0 x) x))\n", "(def max2 ((a i64) (b i64)) -> i64\n", "  (ensures (and (>= result a) (>= result b)))\n", "  (if (>= a b) a b))\n", "(def half-nonneg ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (ensures (>= result 0))\n", "  (/ n 2))\n", "(def plet-contract ((x i64)) -> i64\n", "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n", "  (let ((x 1) (y x)) (+ x y)))\n", "(def sum-pos ((v i64-vec)) -> i64\n", "  (ensures (>= (i64-vec-len v) 0))\n", "  (i64-vec-sum v))\n", "(def make-len ((n i64)) -> i64\n", "  (requires (and (>= n 0) (<= n 33554432)))\n", "  (ensures (= result n))\n", "  (i64-vec-len (i64-vec-make n 7)))\n", "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n", "  (requires (and (>= i 0) (< i (i64-vec-len v))))\n", "  (ensures (= result (i64-vec-len v)))\n", "  (i64-vec-len (i64-vec-set v i x)))\n", "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n", "  (requires (> (i64-vec-len v) 0))\n", "  (ensures (= result x))\n", "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n", "(def list-nonneg ((xs (list i64))) -> i64\n", "  (ensures (>= result 0))\n", "  (length xs))\n", "(def list-empty-len ((xs (list i64))) -> i64\n", "  (requires (null xs))\n", "  (ensures (= result 0))\n", "  (len xs))\n", "(def vec-smoke ((xs i64-vec) (_fv f64-vec)) -> i64\n", "  (+ (i64-vec-len xs) (i64-vec-sum xs)))\n", "(def vec-ops-smoke ()\n", "  (let* ((v0 (i64-vec-make 3 9223372036854775807))\n", "         (v1 (i64-vec-set v0 1 -9223372036854775808))\n", "         (v2 (i64-vec-from-list '(1 -9223372036854775808 9223372036854775807))))\n", "    (list (i64-vecp v1) (i64-vec-ref v1 1) (i64-vec-sum v2))))\n")
		pres := xalParseLisp(src)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, lcnt := xalTranslateProgramOpts(alTail(pres), "ContractsTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				lpath := alCat(tmpDir, "/contracts.lean")
				hasClamp := xalStrContainsP(leanCode, "theorem clamp_spec")
				hasAbs := xalStrContainsP(leanCode, "theorem abs_val_spec")
				hasMax2 := xalStrContainsP(leanCode, "theorem max2_spec")
				hasHalf := xalStrContainsP(leanCode, "theorem half_nonneg_spec")
				hasPlet := xalStrContainsP(leanCode, "theorem plet_contract_spec")
				hasSumpos := xalStrContainsP(leanCode, "theorem sum_pos_spec")
				hasMakelen := xalStrContainsP(leanCode, "theorem make_len_spec")
				hasSetlen := xalStrContainsP(leanCode, "theorem set_len_spec")
				hasRefset := xalStrContainsP(leanCode, "theorem ref_set_same_spec")
				hasListnn := xalStrContainsP(leanCode, "theorem list_nonneg_spec")
				hasListemp := xalStrContainsP(leanCode, "theorem list_empty_len_spec")
				hasAxioms := xalStrContainsP(leanCode, "#print axioms clamp_spec")
				extraChecks := alCat("\n-- Contract auto-proof axiom verification\n", "#print axioms ContractsTest.clamp_spec\n", "#print axioms ContractsTest.abs_val_spec\n", "#print axioms ContractsTest.max2_spec\n", "#print axioms ContractsTest.half_nonneg_spec\n", "#print axioms ContractsTest.plet_contract_spec\n", "#print axioms ContractsTest.sum_pos_spec\n", "#print axioms ContractsTest.make_len_spec\n", "#print axioms ContractsTest.set_len_spec\n", "#print axioms ContractsTest.ref_set_same_spec\n", "#print axioms ContractsTest.list_nonneg_spec\n", "#print axioms ContractsTest.list_empty_len_spec\n", "theorem st_vec_smoke : ContractsTest.vec_smoke (ContractsTest.aI64VecFromList (ContractsTest.aList [.int 1, .int 2, .int 3])) (.f64vec []) = .int 9 := by rfl\n")
				fullLean := alCat(leanCode, extraChecks)
				noSorrySrc := (!(alTruthy(xalStrContainsP(fullLean, "sorry"))))
				writeFile(lpath, fullLean)
				return []any{
					alSym("run"),
					[]any{[]any{"contracts", lpath}},
					[]any{
						lpath,
						dcnt,
						lcnt,
						hasClamp,
						hasAbs,
						hasMax2,
						hasHalf,
						hasPlet,
						hasSumpos,
						hasMakelen,
						hasSetlen,
						hasRefset,
						hasListnn,
						hasListemp,
						hasAxioms,
						noSorrySrc,
					},
				}
			}
		}
	}
}

// Verifies all 11 auto-proved `_spec` theorems pass Lean with zero `sorryAx` and zero warnings.
// !caps: (!io !exec)
func xalStFinishContracts(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("contracts-lean4-auto-proof")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("contracts-lean4-auto-proof", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		lpath := alAt(st, 0)
		dcnt := alAt(st, 1)
		lcnt := alAt(st, 2)
		hasClamp := alAt(st, 3)
		hasAbs := alAt(st, 4)
		hasMax2 := alAt(st, 5)
		hasHalf := alAt(st, 6)
		hasPlet := alAt(st, 7)
		hasSumpos := alAt(st, 8)
		hasMakelen := alAt(st, 9)
		hasSetlen := alAt(st, 10)
		hasRefset := alAt(st, 11)
		hasListnn := alAt(st, 12)
		hasListemp := alAt(st, 13)
		hasAxioms := alAt(st, 14)
		noSorrySrc := alAt(st, 15)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "contracts", lpath, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					hasClamp,
					func() any {
						return alAnd(
							hasAbs,
							func() any {
								return alAnd(
									hasMax2,
									func() any {
										return alAnd(
											hasHalf,
											func() any {
												return alAnd(
													hasPlet,
													func() any {
														return alAnd(
															hasSumpos,
															func() any {
																return alAnd(
																	hasMakelen,
																	func() any {
																		return alAnd(
																			hasSetlen,
																			func() any {
																				return alAnd(
																					hasRefset,
																					func() any {
																						return alAnd(
																							hasListnn,
																							func() any {
																								return alAnd(
																									hasListemp,
																									func() any {
																										return alAnd(
																											hasAxioms,
																											func() any {
																												return alAnd(noSorrySrc, func() any { return alAnd(noSorryAx, func() any { return noWarn }) })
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
		return xalStReport(
			"contracts-lean4-auto-proof",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 theorems=11 defuns=", alStr(dcnt), " lean_lines=", alStr(lcnt)) }; return alCat("rc=", alStr(rc), " clamp=", func() any { if alTruthy(hasClamp) { return "t" }; return "nil" }(), " abs=", func() any { if alTruthy(hasAbs) { return "t" }; return "nil" }(), " max2=", func() any { if alTruthy(hasMax2) { return "t" }; return "nil" }(), " half=", func() any { if alTruthy(hasHalf) { return "t" }; return "nil" }(), " plet=", func() any { if alTruthy(hasPlet) { return "t" }; return "nil" }(), " sumpos=", func() any { if alTruthy(hasSumpos) { return "t" }; return "nil" }(), " makelen=", func() any { if alTruthy(hasMakelen) { return "t" }; return "nil" }(), " setlen=", func() any { if alTruthy(hasSetlen) { return "t" }; return "nil" }(), " refset=", func() any { if alTruthy(hasRefset) { return "t" }; return "nil" }(), " listnn=", func() any { if alTruthy(hasListnn) { return "t" }; return "nil" }(), " listemp=", func() any { if alTruthy(hasListemp) { return "t" }; return "nil" }(), " axioms=", func() any { if alTruthy(hasAxioms) { return "t" }; return "nil" }(), " no_sorry=", func() any { if alTruthy(noSorrySrc) { return "t" }; return "nil" }(), " no_warn=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Prepares the inductive ADT self-test verifying `Expr` emission, structural recursion, `t`/`else` wildcards, and `_spec`.
// !caps: !fs
func xalStPrepAdt(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		src := alCat("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit n) n)\n", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n", "(def size-expr ((e Expr)) -> i64\n", "  (ensures (>= result 1))\n", "  (match e\n", "    ((Lit _) 1)\n", "    ((Add a b) (+ 1 (+ (size-expr a) (size-expr b))))))\n", "(def is-lit ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit _) 1)\n", "    (t 0)))\n", "(def is-add ((e Expr)) -> i64\n", "  (match e\n", "    ((Add _ _) 1)\n", "    (else 0)))\n", "(def sample-expr () -> Expr\n", "  (Add (Lit 2) (Lit 3)))\n")
		pres := xalParseLisp(src)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, lcnt := xalTranslateProgramOpts(alTail(pres), "AdtTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				lpath := alCat(tmpDir, "/adt.lean")
				hasInd := xalStrContainsP(leanCode, "inductive Expr")
				hasEval := xalStrContainsP(leanCode, "def eval_expr_typed")
				hasSpec := xalStrContainsP(leanCode, "theorem size_expr_spec")
				extraChecks := alCat("\n-- Live ADT inductive + structural induction kernel checks\n", "theorem st_eval_expr_typed : AdtTest.eval_expr_typed AdtTest.sample_expr_typed = 5 := by rfl\n", "theorem st_eval_expr_aval : AdtTest.eval_expr 10 AdtTest.sample_expr = .int 5 := by rfl\n", "theorem st_size_expr_typed : AdtTest.size_expr_typed (.add (.lit 1) (.add (.lit 2) (.lit 3))) = 5 := by rfl\n", "theorem st_wild_t : AdtTest.is_lit_typed AdtTest.sample_expr_typed = 0 ∧ AdtTest.is_lit AdtTest.sample_expr = .int 0 := by decide\n", "theorem st_wild_else : AdtTest.is_add_typed (.lit 9) = 0 ∧ AdtTest.is_add (.vec [.err \"__data_4:expr:lit\", .int 9]) = .int 0 := by decide\n", "#print axioms AdtTest.size_expr_spec\n", "#print axioms st_eval_expr_typed\n", "#print axioms st_eval_expr_aval\n", "#print axioms st_wild_t\n", "#print axioms st_wild_else\n")
				fullLean := alCat(leanCode, extraChecks)
				noSorrySrc := (!(alTruthy(xalStrContainsP(fullLean, "sorry"))))
				writeFile(lpath, fullLean)
				return []any{
					alSym("run"),
					[]any{[]any{"adt", lpath}},
					[]any{lpath, dcnt, lcnt, hasInd, hasEval, hasSpec, noSorrySrc},
				}
			}
		}
	}
}

// Verifies Lean kernel acceptance and zero-sorry proofs for the inductive ADT self-test.
// !caps: (!io !exec)
func xalStFinishAdt(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("adt-inductive-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("adt-inductive-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		lpath := alAt(st, 0)
		dcnt := alAt(st, 1)
		lcnt := alAt(st, 2)
		hasInd := alAt(st, 3)
		hasEval := alAt(st, 4)
		hasSpec := alAt(st, 5)
		noSorrySrc := alAt(st, 6)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "adt", lpath, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					hasInd,
					func() any {
						return alAnd(
							hasEval,
							func() any {
								return alAnd(hasSpec, func() any { return alAnd(noSorrySrc, func() any { return noSorryAx }) })
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"adt-inductive-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 inductive=Expr defuns=", alStr(dcnt), " lean_lines=", alStr(lcnt)) }; return alCat("rc=", alStr(rc), " ind=", func() any { if alTruthy(hasInd) { return "t" }; return "nil" }(), " eval=", func() any { if alTruthy(hasEval) { return "t" }; return "nil" }(), " spec=", func() any { if alTruthy(hasSpec) { return "t" }; return "nil" }(), " no_sorry=", func() any { if alTruthy(noSorrySrc) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Prepares the `decreases` self-test with valid `termination_by`/`fun_induction` proofs plus a non-terminating negative.
// !caps: !fs
func xalStPrepDecreases(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		src := alCat("(def sum-to ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 0))\n", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n", "(def double-down ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (= result (* 2 n)))\n", "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n", "(def fact ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 1))\n", "  (if (<= n 0) 1 (* n (fact (- n 1)))))\n")
		buggySrc := alCat("(def buggy-rec ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 0))\n", "  (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))\n")
		pres := xalParseLisp(src)
		bpres := xalParseLisp(buggySrc)
		if ((alHead(pres) == nil) || (alHead(bpres) == nil)) {
			return []any{
				alSym("done"),
				nil,
				func() any { if (alHead(pres) == nil) { return alTail(pres) }; return alTail(bpres) }(),
			}
		} else {
			ok, leanCode, dcnt, lcnt := xalTranslateProgramOpts(alTail(pres), "DecTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				bok, bleanCode, _bdc, _blc := xalTranslateProgramOpts(alTail(bpres), "BuggyTest", usePre)
				if (bok == nil) {
					return []any{alSym("done"), nil, bleanCode}
				} else {
					lpath := alCat(tmpDir, "/decreases.lean")
					bpath := alCat(tmpDir, "/decreases_invalid.lean")
					hasTerm := xalStrContainsP(leanCode, "termination_by")
					hasSum := xalStrContainsP(leanCode, "theorem sum_to_spec")
					hasDbl := xalStrContainsP(leanCode, "theorem double_down_spec")
					hasFact := xalStrContainsP(leanCode, "theorem fact_spec")
					extraChecks := alCat("\n-- Live recursive termination_by + fun_induction kernel checks\n", "theorem st_sum_to_5 : DecTest.sum_to_typed 5 = 15 := by simp [DecTest.sum_to_typed]\n", "theorem st_double_down_4 : DecTest.double_down_typed 4 = 8 := by simp [DecTest.double_down_typed]\n", "theorem st_fact_5 : DecTest.fact_typed 5 = 120 := by simp [DecTest.fact_typed]\n", "#print axioms DecTest.sum_to_spec\n", "#print axioms DecTest.double_down_spec\n", "#print axioms DecTest.fact_spec\n")
					fullLean := alCat(leanCode, extraChecks)
					noSorrySrc := (!(alTruthy(xalStrContainsP(fullLean, "sorry"))))
					writeFile(lpath, fullLean)
					writeFile(bpath, bleanCode)
					return []any{
						alSym("run"),
						[]any{[]any{"decreases", lpath}, []any{"decreases_invalid", bpath}},
						[]any{lpath, bpath, dcnt, lcnt, hasTerm, hasSum, hasDbl, hasFact, noSorrySrc},
					}
				}
			}
		}
	}
}

// Verifies that valid `decreases` proofs pass Lean and that the non-terminating negative is rejected by the kernel.
// !caps: (!io !exec)
func xalStFinishDecreases(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("recursive-decreases-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("recursive-decreases-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		lpath := alAt(st, 0)
		bpath := alAt(st, 1)
		dcnt := alAt(st, 2)
		lcnt := alAt(st, 3)
		hasTerm := alAt(st, 4)
		hasSum := alAt(st, 5)
		hasDbl := alAt(st, 6)
		hasFact := alAt(st, 7)
		noSorrySrc := alAt(st, 8)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "decreases", lpath, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		bex := xalStGetLeanRes(leanBin, tmpDir, resMap, "decreases_invalid", bpath, usePre)
		brc := nth(0, bex)
		buggyRejected := (!(brc == 0))
		noSorryAx := xalStNoSorryAxP(out, err)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					hasTerm,
					func() any {
						return alAnd(
							hasSum,
							func() any {
								return alAnd(
									hasDbl,
									func() any {
										return alAnd(
											hasFact,
											func() any {
												return alAnd(noSorrySrc, func() any { return alAnd(noSorryAx, func() any { return buggyRejected }) })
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
		return xalStReport(
			"recursive-decreases-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 theorems=3 buggy_rejected=t defuns=", alStr(dcnt), " lean_lines=", alStr(lcnt)) }; return alCat("rc=", alStr(rc), " brc=", alStr(brc), " term=", func() any { if alTruthy(hasTerm) { return "t" }; return "nil" }(), " sum=", func() any { if alTruthy(hasSum) { return "t" }; return "nil" }(), " dbl=", func() any { if alTruthy(hasDbl) { return "t" }; return "nil" }(), " fact=", func() any { if alTruthy(hasFact) { return "t" }; return "nil" }(), " no_sorry=", func() any { if alTruthy(noSorrySrc) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Prepares the hardening self-test rejecting unsafe contracts/vectors/shadowing/collisions and proving hygiene positives.
// !caps: !fs
func xalStPrepHardening(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		rejectSrcs := []any{
			"(defun bad-ens (x) (ensures (= result x)) x)",
			"(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
			"(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
			"(def bad-req-untyped (x) (requires (> x 0)) x)",
			"(def bad-bool-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
			"(def bad-bool-eqt ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
			"(def bad-bool-eqt2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-g ((x bool)) -> i64 (bad-bool-eqt2 x))",
			"(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
			"(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
			"(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
			"(def bad-bool-and ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
			"(def bad-bool-or ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
			"(struct bcfg (flag bool)) (def bad-bool-structeq ((a bcfg) (b bcfg)) -> bool (ensures (not result)) (equal a b))",
			"(def need-pos ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (>= result 1)) (+ x 1)) (def bad-untyped-caller () (need-pos -5))",
			"(def div0 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))",
			"(def mod0 ((x i64)) -> i64 (mod x 0))",
			"(def fxdiv0 ((x i64)) -> i64 (fx/ x 0))",
			"(def div-unguarded ((x i64) (y i64)) -> i64 (ensures (= result 0)) (/ x y))",
			"(def div-shadow ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (ensures (= result 0)) (let ((y 0)) (/ x y)))",
			"(def bad-rec ((n i64)) -> i64 (ensures (>= result 0)) (if (<= n 0) 0 (bad-rec (- n 1))))",
			"(def bad-compare ((s str)) -> str (ensures (= result s)) s)",
			"(def bad-order ((s str)) -> str (requires (<= s s)) s)",
			"(def bad-measure ((s str)) -> str (decreases s) s)",
			"(data bad-data (cons (a i64) (b i64)))",
			"(def bad-truth (t) t)",
			"(def bad-default () (cond (else 0)))",
			"(def + ((x i64) (y i64)) -> i64 x)",
			"(def local-call (+ x) (+ x 1))",
			"(def local-let (x) (let ((+ x)) (+ x 1)))",
			"(def local-let-star (x) (let* ((+ x) (y (+ x 1))) y))",
			"(def local-match (x) (match x ((cons + y) (+ y 1)) (_ 0)))",
			"(def bad-int-t ((x i64)) -> i64 (ensures (= result 1)) (match x (0 1) (t 2)))",
			"(defstruct My-Pt (x i64)) (defstruct My_Pt (y i64))",
			"(data Option (NoneV) (SomeV (x i64))) (data Option-Val (Ov))",
			"(data Foo (Var-A)) (data Bar (Var_A))",
			"(defun my-fn (x) x) (defun my_fn (y) y)",
			"(defun dup-p (a-b a_b) (+ a-b a_b))",
			"(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
			"(defun match-san-dup (e) (match e ((cons a-b a_b) a-b) (_ 0)))",
			"(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
			"(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
			"(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
			"(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
			"(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
			"(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
			"(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
			"(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
			"(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
			"(def bad-iv-list () (i64-vec-from-list '(-9223372036854775809)))",
			"(def bad-iv-quoted () (i64-vec-from-list '((+ 1 2))))",
			"(def bad-i32-quoted () -> i64 (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '((+ 1 2)))))",
			"(def bad-u8-quoted () -> i64 (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '((+ 1 2)))))",
			"(def bad-f32-quoted () -> i64 (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '((+ 1 2)))))",
			"(def bad-i32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '(x))))",
			"(def bad-u8-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '(x))))",
			"(def bad-f32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '(x))))",
			"(def proc-wait ((x i64)) -> i64 x) (def use-pw () -> i64 (proc-wait 1))",
			"(def use-pr ((h i64)) (proc-read-line h))",
			"(def bad-iv-cap ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result n)) (i64-vec-len (i64-vec-make n 7)))",
			"(def bad-iv-shadow ((v i64-vec) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len v)))) (let ((i 999)) (i64-vec-ref v i)))",
			"(def bad-i32-ref ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))",
			"(def bad-i32-set ((v i32-vec) (i i64) (x i64)) -> i64 (ensures (= result (i32-vec-len v))) (i32-vec-len (i32-vec-set v i x)))",
			"(def bad-i32-add ((a i32-vec) (b i32-vec)) -> i32-vec (i32-vec-add a b))",
			"(def bad-i32-dot ((a i32-vec) (b i32-vec)) -> i64 (i32-vec-dot a b))",
			"(def bad-u8-ref ((v u8-vec)) -> i64 (ensures (= result 0)) (u8-vec-ref v 0))",
			"(def bad-u8-find ((v u8-vec)) -> i64 (ensures (= result -1)) (u8-vec-find v 65 999))",
			"(def bad-u8-byte ((v u8-vec)) -> i64 (requires (> (u8-vec-len v) 0)) (u8-vec-find v 300 0))",
			"(def bad-f32-ref ((v f32-vec)) -> f64 (f32-vec-ref v 0))",
			"(def bad-f32-add ((a f32-vec) (b f32-vec)) -> f32-vec (f32-vec-add a b))",
			"(def bad-f32-dot ((a f32-vec) (b f32-vec)) -> f64 (f32-vec-dot a b))",
			"(def bad-f32-sum ((a f32-vec)) -> f64 (f32-vec-sum a))",
			"(def bad-f32-div0 (x y) (f32-vec-make 4 (/ x y)))",
			"(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
			"(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
			"(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
			"(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
			"(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
			"(def bad-parlet1b ((v i32-vec) (w i32-vec)) -> i64 (let ((v w) (m (i32-vec-len v))) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
			"(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
			"(def bad-parlet2b ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
			"(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
			"(def bad-parlet1-par ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (par-let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
			"(def bad-parlet-typed ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x str) n)) 0))",
			"(def bad-parlet-unknown ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x BogusTy) n)) 0))",
			"(def bad-parlet-dup ((n i64)) -> i64 (par-let ((x 1) (x 2)) x))",
			"(def bad-let-dup ((n i64)) -> i64 (let ((x 1) (x 2)) x))",
			"(def bad-parlet-bogus-untyped () (par-let (((x BogusTy) 123)) (+ x 1)))",
			"(def bad-parlet-bang-i64 ((n i64)) -> i64 (par-let (((x !i64) n)) x))",
			"(def bad-parlet-bang-i64-c ((n i64)) -> i64 (ensures (= result 1)) (par-let (((y !i64) 1)) y))",
			"(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
			"(data Opt4 (None4) (Some4 (v i64))) (def bad-or-t2 ((x Opt4)) -> i64 (match x ((or None4 t) 1) ((Some4 v) v)))",
			"(data Opt5 (None5) (Some5 (v i64))) (def bad-or-else ((x Opt5)) -> i64 (match x ((or None5 else) 1)))",
			"(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
			"(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
			"(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((x 1)) (match v ((Wr8c (or (A8 x) (B8 y))) x) (_ 1))))",
			"(def bad-or-empty (p) (match p ((cons (or) y) y) (_ 0)))",
		}
		allRej := xalStAllRejectedP(rejectSrcs)
		rejCnt := xalProperListLen(rejectSrcs)
		goodSrc := alCat("(data Option (NoneV) (SomeV (x i64)))\n", "(def unwrap-or ((o Option) (d i64)) -> i64\n", "  (match o (NoneV d) ((SomeV v) v)))\n", "(def nonrec-inc ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (ensures (>= result 1))\n", "  (+ n 1))\n", "(def call-nonrec ((x i64)) -> i64\n", "  (if (>= x 0) (nonrec-inc x) 0))\n", "(def mb ((x i64)) -> i64\n", "  (ensures (>= result 0))\n", "  (match (< x 1) (nil 0) (t 1)))\n", "(def mb-aval (b)\n", "  (match b (t 1) (_ 0)))\n", "(def match-or ((x i64)) -> i64\n", "  (ensures (or (= result 10) (= result 0)))\n", "  (match x ((or 1 2) 10) (_ 0)))\n", "(def match-or-nested (p)\n", "  (match p ((cons (or 1 2) y) y) (_ 0)))\n", "(def hy-temp ((__xal_m i64)) -> i64\n", "  (match __xal_m (1 (+ __xal_m 10)) (_ __xal_m)))\n", "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n", "(def cond-else ((else bool)) -> i64\n", "  (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n", "(data WrapE (WrapElse (item i64)))\n", "(def else-pat ((w WrapE)) -> i64\n", "  (let ((else 1)) (match w ((WrapElse else) else))))\n", "(def else-pat-id ((n i64)) -> i64\n", "  (ensures (= result n)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n", "(def else-top ((n i64)) -> i64\n", "  (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n", "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n", "(data Wr10 (Wr10c (w W10)))\n", "(def or-nested-bind ((v Wr10)) -> i64\n", "  (let ((x 1)) (match v ((Wr10c (or (A10 x) (B10 x))) x) (_ 0))))\n", "(def or-direct-bind ((w W10)) -> i64\n", "  (let ((x 1)) (match w ((or (A10 x) (B10 x)) x) (C10 0))))\n", "(def guarded-or-disjoint ((e W10)) -> i64\n", "  (match e ((or (A10 x) (B10 x)) :when (> x 0) x) (_ 0)))\n", "(def hy-local ((x-y i64)) -> i64\n", "  (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n", "(def hy-contract ((a-b i64)) -> i64\n", "  (ensures (let ((a_b 16)) (= result a-b))) a-b)\n", "(def f-kw ((noncomputable i64) (exists i64) (forall i64)) -> i64\n", "  (ensures (= result (+ noncomputable (+ exists forall))))\n", "  (+ noncomputable (+ exists forall)))\n", "(def res-inc ((result i64)) -> i64\n", "  (requires (>= result 0))\n", "  (ensures (>= result 1))\n", "  (+ result 1))\n", "(def proc-item ((x i64)) -> i64\n", "  (requires (>= x 0))\n", "  (ensures (>= result 1))\n", "  (+ x 1))\n", "(def call-proc-item ((x i64)) -> i64\n", "  (if (>= x 0) (proc-item x) 1))\n", "(def ok-i32-quoted () -> i64\n", "  (ensures (= result 3)) (i32-vec-len (i32-vec-from-list '(1 2 3))))\n", "(def ok-u8-quoted () -> i64\n", "  (ensures (= result 2)) (u8-vec-len (u8-vec-from-list '(7 255))))\n")
		pres := xalParseLisp(goodSrc)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "HardTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				lpath := alCat(tmpDir, "/hardening.lean")
				hasOpt := xalStrContainsP(leanCode, "inductive OptionVal")
				hasBoolTrue := xalStrContainsP(leanCode, "| true => 1")
				hasResBinder := xalStrContainsP(leanCode, "let __xal_result := res_inc_typed __xal_var_result")
				extraChecks := alCat("\n-- Hardening F1/F2/F5/F6/F7 + W4 checks\n", "theorem st_neg_vec_ref : HardTest.aVecRef (.vec [.int 10, .int 20]) (.int (-1)) = .int 20 ∧ HardTest.aVecRef (.vec [.int 10]) (.int (-2)) = .nil := by decide\n", "theorem st_mb_true : HardTest.mb_typed 0 = 1 ∧ HardTest.mb_typed 5 = 0 := by decide\n", "theorem st_mb_aval_strict : HardTest.mb_aval (.int 5) = .int 0 ∧ HardTest.mb_aval HardTest.aTrue = .int 1 := by decide\n", "theorem st_match_or : HardTest.match_or_typed 1 = 10 ∧ HardTest.match_or_typed 2 = 10 ∧ HardTest.match_or_typed 3 = 0 ∧ HardTest.match_or (.int 2) = .int 10 ∧ HardTest.match_or (.int 3) = .int 0 := by decide\n", "theorem st_match_or_nested : HardTest.match_or_nested (.pair (.int 2) (.int 42)) = .int 42 ∧ HardTest.match_or_nested (.pair (.int 9) (.int 42)) = .int 0 := by decide\n", "theorem st_hy_temp : HardTest.hy_temp_typed 1 = 11 ∧ HardTest.hy_temp (.int 1) = .int 11 := by decide\n", "theorem st_hy_local : HardTest.hy_local_typed 7 = 7 ∧ HardTest.hy_local (.int 7) = .int 7 ∧ HardTest.hy_local_int 7 = 7 := by decide\n", "#print axioms HardTest.hy_contract_spec\n", "#print axioms HardTest.string_identity_spec\n", "theorem st_cond_else : HardTest.cond_else_typed false = 0 ∧ HardTest.cond_else .nil = .int 0 := by decide\n", "theorem st_else_pat : HardTest.else_pat_typed (.wrapelse 99) = 99 ∧ HardTest.else_pat (.vec [.err \"__data_5:wrape:wrapelse\", .int 99]) = .int 99 := by decide\n", "#print axioms HardTest.else_pat_id_spec\n", "#print axioms HardTest.else_top_spec\n", "theorem st_or_nested_bind : HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:a10\", .int 5]]) = .int 5 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:b10\", .int 6]]) = .int 6 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:c10\"]]) = .int 0 := by decide\n", "theorem st_or_direct_bind : HardTest.or_direct_bind_typed (.a10 5) = 5 ∧ HardTest.or_direct_bind_typed (.b10 6) = 6 ∧ HardTest.or_direct_bind_typed .c10 = 0 := by decide\n", "theorem st_guarded_or_disjoint : HardTest.guarded_or_disjoint_typed (.a10 5) = 5 ∧ HardTest.guarded_or_disjoint_typed (.b10 (-2)) = 0 ∧ HardTest.guarded_or_disjoint_typed (.b10 3) = 3 := by decide\n", "#print axioms HardTest.cond_else_spec\n", "#print axioms HardTest.nonrec_inc_spec\n", "#print axioms HardTest.mb_spec\n", "#print axioms HardTest.match_or_spec\n", "#print axioms HardTest.f_kw_spec\n", "#print axioms HardTest.res_inc_spec\n", "#print axioms HardTest.proc_item_spec\n", "#print axioms HardTest.ok_i32_quoted_spec\n", "#print axioms HardTest.ok_u8_quoted_spec\n", "theorem st_proc_item : HardTest.call_proc_item_typed 4 = 5 ∧ HardTest.call_proc_item_typed (-3) = 1 := by decide\n")
				fullLean := alCat(leanCode, extraChecks)
				noSorrySrc := (!(alTruthy(xalStrContainsP(fullLean, "sorry"))))
				writeFile(lpath, fullLean)
				return []any{
					alSym("run"),
					[]any{[]any{"hardening", lpath}},
					[]any{lpath, dcnt, allRej, rejCnt, hasOpt, hasBoolTrue, hasResBinder, noSorrySrc},
				}
			}
		}
	}
}

// Evaluates negative rejections and live Lean kernel proofs for the F1–F7/W4 hardening suite.
// !caps: (!io !exec)
func xalStFinishHardening(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("hardening-f1-f7-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("hardening-f1-f7-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		lpath := alAt(st, 0)
		dcnt := alAt(st, 1)
		allRej := alAt(st, 2)
		rejCnt := alAt(st, 3)
		hasOpt := alAt(st, 4)
		hasBoolTrue := alAt(st, 5)
		hasResBinder := alAt(st, 6)
		noSorrySrc := alAt(st, 7)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "hardening", lpath, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		pass := alAnd(
			allRej,
			func() any {
				return alAnd(
					(rc == 0),
					func() any {
						return alAnd(
							hasOpt,
							func() any {
								return alAnd(
									hasBoolTrue,
									func() any {
										return alAnd(hasResBinder, func() any { return alAnd(noSorrySrc, func() any { return noSorryAx }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"hardening-f1-f7-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 rejected=", alStr(rejCnt), " defuns=", alStr(dcnt)) }; return alCat("rc=", alStr(rc), " rej=", func() any { if alTruthy(allRej) { return "t" }; return "nil" }(), " opt=", func() any { if alTruthy(hasOpt) { return "t" }; return "nil" }(), " btrue=", func() any { if alTruthy(hasBoolTrue) { return "t" }; return "nil" }(), " resb=", func() any { if alTruthy(hasResBinder) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Prepares the Sprint 2–4 parity self-test covering modules, capabilities, generics, `:when` guards, and packed vectors.
// !caps: !fs
func xalStPrepSprint234(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		rejectSrcs := []any{
			"(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
			"(def bad-dyn-caller ((x i64)) -> i64 (dyn-eff x)) (def dyn-eff ((x i64)) -> i64 !dyn (print x) x)",
			"(def bad-pure ((x i64)) -> i64 !pure x)",
			"(def bad-cap ((x i64)) -> i64 !bogus x)",
			"(def bad-mix ((x i64)) -> i64 (!pure !io) x)",
			"(def bad-when ((x i64)) -> i64 (match x (_ :when (> x 0)) (_ 0)))",
			"(def bad-dup-when ((p)) (match p ((cons x x) :when (> x 0) x) (_ 0)))",
			"(module ../evil (defun f (x) x))",
			"(module a (export ghost) (defun x () 1))",
			"(module a (import a) (defun x () 1))",
			"(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
			"(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
			"(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
			"(module a (export f) (defun f () 1)) (def g () (a/f))",
			"(def bad-i32-oob ((v !i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 99))",
			"(def bad-u8-oob ((v !u8-vec)) -> i64 (u8-vec-ref v 0))",
			"(def bad-i32-add ((a !i32-vec) (b !i32-vec)) -> !i32-vec (i32-vec-add a b))",
			"(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
			"(def bad-u8-find ((v !u8-vec)) -> i64 (u8-vec-find v 65 -1))",
			"(def eff (x) !io (print x)) (def leak-fn () eff)",
			"(def leak-bi () sys-exec)",
			"(def eff (x) !io (print x)) (def leak-let () (let ((eff 1)) eff) eff)",
			"(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
			"(def eff (x) !io (print x)) (def leak-par2 () (par-let ((eff 1) (y eff)) y))",
			"(def bad-fut () (future 1))",
			"(def bad-frc (h) (force h))",
			"(def bad-futp (x) (futurep x))",
			"(def bad-pmv (f v) (pmap-vec f v))",
			"(def bad-pfold (f c i xs) (pfold f c i xs))",
			"(def leak-frc () force)",
			"(def leak-pmv () pmap-vec)",
		}
		allRej := xalStAllRejectedP(rejectSrcs)
		rejCnt := xalProperListLen(rejectSrcs)
		pureErrOk := func() any {
			p1 := xalParseLisp("(def bad-pure ((x i64)) -> i64 !pure x)")
			p2 := xalParseLisp("(def bad-mix ((x i64)) -> i64 (!pure !io) x)")
			return alAnd(
				alHead(p1),
				func() any {
					return alAnd(
						alHead(p2),
						func() any {
							return func() any {
								ok1, msg1, _dc1, _lc1 := xalTranslateProgram(alTail(p1), "RejPure")
								ok2, msg2, _dc2, _lc2 := xalTranslateProgram(alTail(p2), "RejMix")
								return alAnd(
									(ok1 == nil),
									func() any {
										return alAnd(
											(ok2 == nil),
											func() any {
												return alAnd(
													xalStrContainsP(msg1, "!pure is removed"),
													func() any {
														return xalStrContainsP(msg2, "!pure is removed")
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
		}()
		valLeakOk := func() any {
			p1 := xalParseLisp("(def eff (x) !io (print x)) (def leak-fn () eff)")
			p2 := xalParseLisp("(def leak-bi () sys-exec)")
			p3 := xalParseLisp(alCat("(def eff (x) !io (print x))", " (def ok-q () 'eff)", " (def ok-vl () (__xa_vec_lit eff sys-exec))", " (def ok-c (k) (case k (eff 1) (sys-exec 2) (else 0)))", " (def ok-p (sys-exec) sys-exec)", " (def ok-l () (let ((eff 1)) eff))", " (def ok-ls () (let* ((eff 1) (y eff)) y))", " (def ok-b () (bind (eff) (values 1) eff))", " (def ok-m (v) (match v ((cons eff _) eff) (_ 0)))"))
			return alAnd(
				alHead(p1),
				func() any {
					return alAnd(
						alHead(p2),
						func() any {
							return alAnd(
								alHead(p3),
								func() any {
									return func() any {
										r1 := xalVerifyPurityLoop(alTail(p1))
										r2 := xalVerifyPurityLoop(alTail(p2))
										r3 := xalVerifyPurityLoop(alTail(p3))
										return alAnd(
											(alHead(r1) == nil),
											func() any {
												return alAnd(
													(alHead(r2) == nil),
													func() any {
														return alAnd(
															(!(alHead(r3) == nil)),
															func() any {
																return alAnd(
																	xalStrContainsP(alTail(r1), "effectful op/function cannot be used as value"),
																	func() any {
																		return xalStrContainsP(alTail(r2), "effectful op/function cannot be used as value")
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
						},
					)
				},
			)
		}()
		goodSrc := alCat("(module math\n", "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n", "  (data (Option a) (None) (Some (val a)))\n", "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n", "  (struct (Box a) (val a))\n", "  (def add-pos ((a i64 (> a 0)) (b i64 (> b 0))) -> (i64 (> result 0))\n", "    (+ a b))\n", "  (def box-id ((b (Box i64))) -> (Box i64)\n", "    (make-Box (Box-val b)))\n", "  (law add-zero (x) (+ x 0) x)\n", "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n", "(module app\n", "  (import math :as m :only (add-pos))\n", "  (export bumped)\n", "  (def bumped ((x i64 (> x 0))) -> (i64 (>= result 2))\n", "    (m/add-pos x 1)))\n", "(import math)\n", "(import app :only (bumped))\n", "(def io-logger ((msg str)) -> i64 (!io !fs-ro)\n", "  (print msg)\n", "  0)\n", "(def dyn-wrapper ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n", "  (funcall f x))\n", "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n", "  (match o\n", "    (None d)\n", "    ((Some n) :when (> n 0) n)\n", "    ((Some _) 0)))\n", "(def nested-res ((flag bool) (x i64)) -> (Option (Box i64))\n", "  (if flag (Some (make-Box x)) (None)))\n", "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n", "  (match x\n", "    (v :when (> v 10) (* v 2))\n", "    (v :when (> v 0) v)\n", "    (_ 0)))\n", "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n", "  (match x\n", "    ((or 1 2) :when (> x 0) (+ x 10))\n", "    (_ 1)))\n", "(def arena-uniq-demo ((xs !i64-vec) (ys !i32-vec) (zs !u8-vec)) -> (i64 (>= result 0))\n", "  (requires (= (i64-vec-len xs) 2) (> (i64-vec-ref xs 0) 0) (> (i64-vec-ref xs 1) 0))\n", "  (with-arena\n", "    (let* ((a (i64-vec-ref xs 0))\n", "           (b (i64-vec-ref xs 1))\n", "           (d (+ (i32-vec-len ys) (u8-vec-len zs))))\n", "      (+ (+ a b) d))))\n", "(def str-len-ok ((s str)) -> (i64 (>= result 0)) (len s))\n", "(def box-str-len ((b (Box str))) -> (i64 (>= result 0))\n", "  (str-len-ok (Box-val b)))\n", "(def packed-aval-smoke (dummy)\n", "  (let* ((fv0 (f32-vec-make 2 3))\n", "         (fv1 (f32-vec-set fv0 1 4))\n", "         (iv0 (i32-vec-make 2 10))\n", "         (iv1 (i32-vec-add iv0 (i32-vec-from-list (list 5 7))))\n", "         (uv0 (u8-vec-from-list (list 10 65 20 65))))\n", "    (list (f32-vec-len fv1) (i32-vec-sum iv1) (u8-vec-find uv0 65 0) (u8-vec-sum uv0))))\n", "(def uniq-aval-smoke ((xs !vec) (m !map) (f !f32-vec) (i !i32-vec) (u !u8-vec) (iv !i64-vec) (fv !f64-vec))\n", "  (with-arena\n", "    (list (vecp xs) (mapp m) (f32-vecp f) (i32-vecp i) (u8-vecp u) (i64-vecp iv) (f64-vecp fv) (len fv))))\n", "(def f64v-len-nn ((fv f64-vec)) -> i64\n", "  (ensures (>= result 0))\n", "  (len fv))\n", "(def caller-bumped ((n i64 (> n 0))) -> (i64 (>= result 2))\n", "  (bumped n))\n", "(struct Point (x i64) (y i64))\n", "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0))\n", "  (make-Point x 0))\n", "(def list-ne ((xs list)) -> (list (not (null result)))\n", "  (requires (not (null xs)))\n", "  xs)\n", "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n", "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n", "  (ensures (= result (i32-vec-len a)))\n", "  (i32-vec-len (i32-vec-add a b)))\n", "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n", "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n", "  (u8-vec-find v 65 s))\n", "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n", "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n", "  (ensures (= result (f32-vec-len a)))\n", "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n", "(def req-pos ((x i64)) -> i64\n", "  (requires (> x 0))\n", "  (ensures (>= result 2))\n", "  (+ x 1))\n", "(def use-req-let ((a i64) (b i64)) -> i64\n", "  (requires (and (> a 0) (> b 0)))\n", "  (ensures (>= result 4))\n", "  (let ((p (req-pos a)) (q (req-pos b)))\n", "    (+ p q)))\n", "(def use-req-contract ((a i64)) -> i64\n", "  (ensures (= result (if (> a 0) (req-pos a) 1)))\n", "  (if (> a 0) (req-pos a) 1))\n", "(def par-let-shadow ((x i64) (y i64)) -> i64\n", "  (ensures (= result (+ (+ x 10) (+ x y))))\n", "  (par-let (((x i64) (+ x 10))\n", "            (y (+ x y)))\n", "    (+ x y)))\n", "(def par-let-aval (x)\n", "  (par-let ((x 10) (y x))\n", "    (list x y)))\n")
		pres := xalParseLisp(goodSrc)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, lcnt := xalTranslateProgramOpts(alTail(pres), "Sprint234Test", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				lpath := alCat(tmpDir, "/sprint234.lean")
				skippedIo := (!(alTruthy(xalStrContainsP(leanCode, "io_logger"))))
				skippedDyn := (!(alTruthy(xalStrContainsP(leanCode, "dyn_wrapper"))))
				hasGenOpt := xalStrContainsP(leanCode, "inductive MathOption (a : Type)")
				hasGenRes := xalStrContainsP(leanCode, "inductive MathResult (o : Type) (e : Type)")
				hasGenBox := xalStrContainsP(leanCode, "structure MathBox (a : Type)")
				hasAddSpec := xalStrContainsP(leanCode, "theorem math_add_pos_spec")
				hasBumpSpec := xalStrContainsP(leanCode, "theorem app_bumped_spec")
				hasOptSpec := xalStrContainsP(leanCode, "theorem opt_positive_or_spec")
				hasWhenSpec := xalStrContainsP(leanCode, "theorem when_fallthrough_spec")
				hasArenaSpec := xalStrContainsP(leanCode, "theorem arena_uniq_demo_spec")
				extraChecks := alCat("\n-- Sprint 2-4 Parity Lean 4 Kernel Verification\n", "#print axioms Sprint234Test.math_add_pos_spec\n", "#print axioms Sprint234Test.app_bumped_spec\n", "#print axioms Sprint234Test.caller_bumped_spec\n", "#print axioms Sprint234Test.opt_positive_or_spec\n", "#print axioms Sprint234Test.when_fallthrough_spec\n", "#print axioms Sprint234Test.when_or_test_spec\n", "#print axioms Sprint234Test.arena_uniq_demo_spec\n", "#print axioms Sprint234Test.box_str_len_spec\n", "#print axioms Sprint234Test.pt_pos_spec\n", "#print axioms Sprint234Test.list_ne_spec\n", "#print axioms Sprint234Test.i32_safe_add_len_spec\n", "#print axioms Sprint234Test.f32_safe_add_len_spec\n", "#print axioms Sprint234Test.req_pos_spec\n", "#print axioms Sprint234Test.use_req_let_spec\n", "#print axioms Sprint234Test.use_req_contract_spec\n", "#print axioms Sprint234Test.par_let_shadow_spec\n", "#print axioms Sprint234Test.law_math_add_zero\n", "theorem st_nested_res : Sprint234Test.nested_res_typed true 42 = .math_some ⟨42⟩ ∧ Sprint234Test.nested_res_typed false 42 = .math_none := by decide\n", "theorem st_when_fall : Sprint234Test.when_fallthrough_typed 12 = 24 ∧ Sprint234Test.when_fallthrough_typed 5 = 5 ∧ Sprint234Test.when_fallthrough_typed (-3) = 0 := by decide\n", "theorem st_when_or : Sprint234Test.when_or_test_typed 2 = 12 ∧ Sprint234Test.when_or_test_typed 9 = 1 := by decide\n", "theorem st_packed_smoke : Sprint234Test.packed_aval_smoke .nil = Sprint234Test.aList [.int 2, .int 32, .int 1, .int 160] := by decide\n", "theorem st_box_str : Sprint234Test.box_str_len_typed ⟨\"abcd\"⟩ = 4 := by decide\n", "theorem st_par_let_shadow : Sprint234Test.par_let_shadow_typed 5 3 = 23 ∧ Sprint234Test.par_let_shadow_int 5 3 = 23 := by decide\n", "theorem st_par_let_aval : Sprint234Test.par_let_aval (.int 5) = Sprint234Test.aList [.int 10, .int 5] := by decide\n", "#print axioms st_nested_res\n", "#print axioms st_when_fall\n", "#print axioms st_when_or\n", "#print axioms st_packed_smoke\n", "#print axioms st_box_str\n", "#print axioms st_par_let_shadow\n", "#print axioms st_par_let_aval\n")
				fullLean := alCat(leanCode, extraChecks)
				noSorrySrc := (!(alTruthy(xalStrContainsP(fullLean, "sorry"))))
				writeFile(lpath, fullLean)
				return []any{
					alSym("run"),
					[]any{[]any{"sprint234", lpath}},
					[]any{
						lpath,
						dcnt,
						lcnt,
						rejCnt,
						allRej,
						pureErrOk,
						valLeakOk,
						skippedIo,
						skippedDyn,
						hasGenOpt,
						hasGenRes,
						hasGenBox,
						hasAddSpec,
						hasBumpSpec,
						hasOptSpec,
						hasWhenSpec,
						hasArenaSpec,
						noSorrySrc,
					},
				}
			}
		}
	}
}

// Evaluates rejections, capability skipping, generic ADT emission, and zero-warning Lean proofs for Sprint 2–4 parity.
// !caps: (!io !exec)
func xalStFinishSprint234(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("sprint234-parity-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("sprint234-parity-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		lpath := alAt(st, 0)
		dcnt := alAt(st, 1)
		lcnt := alAt(st, 2)
		rejCnt := alAt(st, 3)
		allRej := alAt(st, 4)
		pureErrOk := alAt(st, 5)
		valLeakOk := alAt(st, 6)
		skippedIo := alAt(st, 7)
		skippedDyn := alAt(st, 8)
		hasGenOpt := alAt(st, 9)
		hasGenRes := alAt(st, 10)
		hasGenBox := alAt(st, 11)
		hasAddSpec := alAt(st, 12)
		hasBumpSpec := alAt(st, 13)
		hasOptSpec := alAt(st, 14)
		hasWhenSpec := alAt(st, 15)
		hasArenaSpec := alAt(st, 16)
		noSorrySrc := alAt(st, 17)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "sprint234", lpath, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		pass := alAnd(
			allRej,
			func() any {
				return alAnd(
					pureErrOk,
					func() any {
						return alAnd(
							valLeakOk,
							func() any {
								return alAnd(
									(rc == 0),
									func() any {
										return alAnd(
											skippedIo,
											func() any {
												return alAnd(
													skippedDyn,
													func() any {
														return alAnd(
															hasGenOpt,
															func() any {
																return alAnd(
																	hasGenRes,
																	func() any {
																		return alAnd(
																			hasGenBox,
																			func() any {
																				return alAnd(
																					hasAddSpec,
																					func() any {
																						return alAnd(
																							hasBumpSpec,
																							func() any {
																								return alAnd(
																									hasOptSpec,
																									func() any {
																										return alAnd(
																											hasWhenSpec,
																											func() any {
																												return alAnd(
																													hasArenaSpec,
																													func() any {
																														return alAnd(noSorrySrc, func() any { return alAnd(noSorryAx, func() any { return noWarn }) })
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
		return xalStReport(
			"sprint234-parity-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warns=0 rejected=", alStr(rejCnt), " defuns=", alStr(dcnt), " lean_lines=", alStr(lcnt)) }; return alCat("rc=", alStr(rc), " rej=", func() any { if alTruthy(allRej) { return "t" }; return "nil" }(), " pure_err=", func() any { if alTruthy(pureErrOk) { return "t" }; return "nil" }(), " val_leak=", func() any { if alTruthy(valLeakOk) { return "t" }; return "nil" }(), " skip_io=", func() any { if alTruthy(skippedIo) { return "t" }; return "nil" }(), " skip_dyn=", func() any { if alTruthy(skippedDyn) { return "t" }; return "nil" }(), " gen_opt=", func() any { if alTruthy(hasGenOpt) { return "t" }; return "nil" }(), " gen_res=", func() any { if alTruthy(hasGenRes) { return "t" }; return "nil" }(), " gen_box=", func() any { if alTruthy(hasGenBox) { return "t" }; return "nil" }(), " add_spec=", func() any { if alTruthy(hasAddSpec) { return "t" }; return "nil" }(), " bump_spec=", func() any { if alTruthy(hasBumpSpec) { return "t" }; return "nil" }(), " opt_spec=", func() any { if alTruthy(hasOptSpec) { return "t" }; return "nil" }(), " when_spec=", func() any { if alTruthy(hasWhenSpec) { return "t" }; return "nil" }(), " arena_spec=", func() any { if alTruthy(hasArenaSpec) { return "t" }; return "nil" }(), " no_warn=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Model-fidelity regression: every expected value below was observed from the COMPILED runtime
// (build/alien --run), then proven here by the kernel. The negative file asserts the OLD wrong model
// values; the kernel must reject every one of them (and the opaque non-UTF-8 sub result).
// Returns Lean kernel theorems pinning runtime-observed `sym`, `int`, `str`, UTF-8 `sub`, and compound map-key semantics.
func xalStFidPosChecks() any {
	return alCat("\n-- Model-fidelity theorems (values observed from the compiled runtime)\n", "theorem st_fid_sym_fold : FidTest.aSym (.str \"Hello World\") = .sym \"hello world\" ∧ FidTest.aEqual (FidTest.aSym (.str \"ABC\")) (.sym \"abc\") = FidTest.aTrue ∧ FidTest.aSymToStr (FidTest.aSym (.str \"ABC\")) = .str \"abc\" ∧ FidTest.aStrToSym (.str \"Zz@[`{\") = .sym \"zz@[`{\" ∧ FidTest.aSym (.str \"\\u00c9\") = .sym \"\\u00c9\" ∧ FidTest.aSymToStr .nil = .str \"nil\" ∧ FidTest.aSymToStr FidTest.aTrue = .str \"t\" := by decide +kernel\n", "theorem st_fid_int_parse : FidTest.aInt (.str \"abc\") = .int 0 ∧ FidTest.aInt (.str \"\") = .int 0 ∧ FidTest.aInt (.str \"12abc\") = .int 12 ∧ FidTest.aInt (.str \" 12\") = .int 12 ∧ FidTest.aInt (.str \"-\") = .int 0 ∧ FidTest.aInt (.str \"1.5\") = .int 1 ∧ FidTest.aInt (.str \"+5\") = .int 5 ∧ FidTest.aInt (.str \"1e3\") = .int 1 ∧ FidTest.aInt (.str \"-007\") = .int (-7) ∧ FidTest.aInt (.str \"\\t\\n\\r  9\") = .int 9 ∧ FidTest.aInt (.str \"\\x0b5\") = .int 0 ∧ FidTest.aInt (.str \"- 5\") = .int 0 ∧ FidTest.aInt (.str \"--5\") = .int 0 ∧ FidTest.aInt (.str \"5-\") = .int 5 ∧ FidTest.aInt (.str \"99999999999999999999999\") = .int 99999999999999999999999 ∧ FidTest.aInt (.str \"-99999999999999999999999\") = .int (-99999999999999999999999) ∧ FidTest.aInt (.str \"0x10\") = .int 0 := by decide\n", "theorem st_fid_str_print : FidTest.aStr (FidTest.aList [.int 1, .int 2]) = .str \"(1 2)\" ∧ FidTest.aStr (.pair (.int 1) (.int 2)) = .str \"(1 . 2)\" ∧ FidTest.aStr (.pair (.int 1) (.pair (.int 2) (.int 3))) = .str \"(1 2 . 3)\" ∧ FidTest.aStr (FidTest.aList [.int 1, FidTest.aList [.int 2, .int 3], .nil]) = .str \"(1 (2 3) nil)\" ∧ FidTest.aStr (FidTest.aList [.str \"a\\nb\\\"c\\\\\", .sym \"q\", .int (-5)]) = .str \"(\\\"a\\\\nb\\\\\\\"c\\\\\\\\\\\" q -5)\" ∧ FidTest.aStr (.vec [.int 1, .str \"a\", .sym \"b\", .vec []]) = .str \"#(1 \\\"a\\\" b #())\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .sym \"a\"]) = .str \"'a\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .int 1, .int 2]) = .str \"(quote 1 2)\" ∧ FidTest.aStr (.map []) = .str \"#<map:0>\" ∧ FidTest.aStr (FidTest.aI64VecMake (.int 3) (.int 0)) = .str \"#<i64-vec:3>\" ∧ FidTest.aStr (FidTest.aList [FidTest.aTrue, .nil, .int 100000000000000000000]) = .str \"(t nil 100000000000000000000)\" ∧ FidTest.aStr (.str \"raw\") = .str \"raw\" ∧ FidTest.aNumToStr (.int (-12)) = .str \"-12\" := by first | decide +kernel | (simp <;> decide +kernel)\n", "theorem st_fid_sub_valid : FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 3) = .str \"h\\u00e9\" ∧ FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 1) (.int 3) = .str \"\\u00e9\" := by decide\n", "theorem st_fid_sym_bar : FidTest.aStr (FidTest.aList [.sym \"a b\", .sym \"nil\", .sym \"12\", .sym \"\", .sym \"x|y\", .sym \"plain\"]) = .str \"(|a b| |nil| |12| || |x\\\\|y| plain)\" ∧ FidTest.aStr (FidTest.aList [.sym \"-3\", .sym \"-\", .sym \"#t\", .sym \"a.b\", .sym \"1.5\", .sym \"q)\"]) = .str \"(|-3| - |#t| a.b |1.5| |q)|)\" ∧ FidTest.aStr (.sym \"a b\") = .str \"a b\" := by first | decide +kernel | (simp <;> decide +kernel)\n", "theorem st_fid_sym_float : FidTest.aStr (FidTest.aList [.sym \"1.5\", .sym \"-0.0\", .sym \"1e5\", .sym \"2E-3\", .sym \"+1.25\", .sym \"1.0e+22\", .sym \"1.\", .sym \".5\", .sym \"1e\", .sym \"e5\", .sym \"1e+\", .sym \"1.2.3\", .sym \"0x1f\", .sym \"1/2\", .sym \"inf\", .sym \"nan\"]) = .str \"(|1.5| |-0.0| |1e5| |2E-3| |+1.25| |1.0e+22| 1. .5 1e e5 1e+ 1.2.3 0x1f 1/2 inf nan)\" := by first | decide +kernel | (simp <;> decide +kernel)\n", "#print axioms st_fid_sym_fold\n", "#print axioms st_fid_sym_float\n", "#print axioms st_fid_sym_bar\n", "#print axioms st_fid_int_parse\n", "#print axioms st_fid_str_print\n", "theorem st_fid_map_key_get : FidTest.mkey = .sym \"found\" := by simp [FidTest.mkey]\n", "theorem st_fid_map_key_len : FidTest.mlen = .int 1 := by simp [FidTest.mlen]\n", "theorem st_fid_map_key_assoc : FidTest.masc = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.sym \"v\") := by simp [FidTest.masc]\n", "theorem st_fid_map_key_has : FidTest.mhas = .sym \"yes\" := by simp [FidTest.mhas]\n", "theorem st_fid_map_key_member : FidTest.mmem = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.pair (.int 9) .nil) := by simp [FidTest.mmem]\n", "theorem st_fid_map_key_del : FidTest.mdel = .int 0 := by simp [FidTest.mdel]\n", "#print axioms st_fid_sub_valid\n", "#print axioms st_fid_map_key_get\n", "#print axioms st_fid_map_key_len\n", "#print axioms st_fid_map_key_assoc\n", "#print axioms st_fid_map_key_has\n", "#print axioms st_fid_map_key_member\n", "#print axioms st_fid_map_key_del\n")
}

// (The old `neg_f32_neg0_diff` -- aEqual of two f32 vectors = nil -- is intentionally NOT in the table: it needs Float.beq, which the
// kernel cannot evaluate, so neither it nor its true counterpart can be decided; a negative that cannot be paired with a
// provable counterpart would be vacuous.)
// Negative fidelity table: one entry per OLD (wrong) model value.  Each entry is
//   #(name lhs wrong-rhs right-rhs tactic)
// and yields two theorems proved/refuted with the SAME tactic: `neg_<name>` (lhs = wrong) which the kernel must REFUSE
// and `pos_<name>` (lhs = right) which it must ACCEPT.  The pair makes each negative non-vacuous: it can fail only
// because the statement is false, not because the tactic is too weak for the term.
// Shared Lean decision tactic used identically on paired positive and negative model-fidelity theorems.
func xalStFidTacDecide() any {
	return "first | rfl | decide +kernel | (simp <;> decide +kernel)"
}

// Constructs a paired positive/negative model-fidelity test entry comparing an old wrong value against the true value.
func xalStFidEntry(nm any, lhs any, wrong any, right any, tac any) any {
	return []any{nm, lhs, wrong, right, tac, nil}
}

// Entry whose TRUE counterpart is a custom proposition (`posfull`, text after "theorem pos_<name> : ") because the exact
// right-hand value is not kernel-evaluable (Lean's Float arithmetic is irreducible): the counterpart states the
// constructor shape instead, which is what refutes the old wrong value.
func xalStFidEntryShape(nm any, lhs any, wrong any, posfull any, tac any) any {
	return []any{nm, lhs, wrong, nil, tac, posfull}
}

// Table of paired runtime-fidelity assertions proving current semantics and refuting old erroneous model outputs.
func xalStFidTable() any {
	td := xalStFidTacDecide()
	subOk := "FidTest.aUnmodelled \"non-utf8-sub\" (.pair (.str \"h\\u00e9llo\") (.pair (.int 0) (.int 2)))"
	subLhs := "FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 2)"
	mp := "(.map [(.int 3, .int 4), (.int 1, .int 2)])"
	return []any{
		xalStFidEntry("sym_nofold", "FidTest.aSym (.str \"ABC\")", ".sym \"ABC\"", ".sym \"abc\"", td),
		xalStFidEntry("int_nil", "FidTest.aInt (.str \"abc\")", ".nil", ".int 0", td),
		xalStFidEntry("int_lenient", "FidTest.aInt (.str \"12abc\")", ".nil", ".int 12", td),
		xalStFidEntry(
			"sym_bar_raw",
			"FidTest.aStr (FidTest.aList [.sym \"a b\"])",
			".str \"(a b)\"",
			".str \"(|a b|)\"",
			td,
		),
		xalStFidEntry(
			"str_empty",
			"FidTest.aStr (FidTest.aList [.int 1, .int 2])",
			".str \"\"",
			".str \"(1 2)\"",
			td,
		),
		xalStFidEntry("sub_err", subLhs, ".err \"non-utf8-sub\"", subOk, td),
		xalStFidEntry("sub_str", subLhs, ".str \"h\"", subOk, td),
		xalStFidEntry("symstr_nil", "FidTest.aSymToStr .nil", ".nil", ".str \"nil\"", td),
		xalStFidEntryShape(
			"f32_add_nil",
			"FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0))",
			".nil",
			"∃ b, FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0)) = FidTest.AVal.float b := ⟨_, rfl⟩",
			td,
		),
		xalStFidEntry("map_key_get", "FidTest.mkey", ".nil", ".sym \"found\"", "simp [FidTest.mkey]"),
		xalStFidEntry("map_key_len", "FidTest.mlen", ".int 2", ".int 1", "simp [FidTest.mlen]"),
		xalStFidEntry(
			"map_key_assoc",
			"FidTest.masc",
			".nil",
			alCat(".pair ", mp, " (.sym \"v\")"),
			"simp [FidTest.masc]",
		),
		xalStFidEntry(
			"map_key_has",
			"FidTest.mhas",
			".sym \"no\"",
			".sym \"yes\"",
			"simp [FidTest.mhas]",
		),
		xalStFidEntry(
			"map_key_member",
			"FidTest.mmem",
			".nil",
			alCat(".pair ", mp, " (.pair (.int 9) .nil)"),
			"simp [FidTest.mmem]",
		),
		xalStFidEntry("map_key_del", "FidTest.mdel", ".int 1", ".int 0", "simp [FidTest.mdel]"),
	}
}

// Renders positive `theorem pos_<name>` lines from a fidelity table to confirm tactics prove the true values.
func xalStFidPosLines(tab any) any {
	if (tab == nil) {
		return nil
	} else {
		e := alHead(tab)
		return alCons(func() any { if (alAt(e, 5) == nil) { return alCat("theorem pos_", alAt(e, 0), " : ", alAt(e, 1), " = ", alAt(e, 3), " := by ", alAt(e, 4)) }; return alCat("theorem pos_", alAt(e, 0), " : ", alAt(e, 5)) }(), xalStFidPosLines(alTail(tab)))
	}
}

// Renders negative `theorem neg_<name>` lines from a fidelity table that the Lean kernel must refute.
func xalStFidNegLines(tab any) any {
	if (tab == nil) {
		return nil
	} else {
		e := alHead(tab)
		return alCons(alCat("theorem neg_", alAt(e, 0), " : ", alAt(e, 1), " = ", alAt(e, 2), " := by ", alAt(e, 4)), xalStFidNegLines(alTail(tab)))
	}
}

// Counts newline bytes in a string prefix to compute exact 1-based line numbers for negative theorem files.
func xalStCountNl(s any, i any, n any, acc any) any {
	j := bytesFindByte(s, i, 10)
	if ((j < 0) || (j >= n)) {
		return acc
	} else {
		return xalStCountNl(s, alWrap((j + 1)), n, alWrap((acc + 1)))
	}
}

// Line numbers (1-based) of every Lean ": error" diagnostic in `out` ("<file>:<line>:<col>: error: ...").
// Tests whether a byte is an ASCII decimal digit (`0`..`9`) while parsing Lean diagnostic line numbers.
func xalStDigitP(c any) any {
	return ((c >= 48) && (c <= 57))
}

// Scans backwards over contiguous ASCII digits to locate the start of a line or column number in Lean diagnostics.
func xalStDigitsBack(s any, j any) any {
	if ((j >= 0) && alTruthy(xalStDigitP(alAt(s, j)))) {
		return xalStDigitsBack(s, alWrap((j - 1)))
	} else {
		return j
	}
}

// Parses every `<file>:<line>:<col>: error` diagnostic in Lean output into a list of 1-based error line numbers.
func xalStErrLinesLoop(out any, i any, n any, acc any) any {
	if (alWrap((i + 7)) > n) {
		return reverse(acc)
	} else if alEqual(alSub(out, i, alWrap((i + 7))), ": error") {
		cend := alWrap((i - 1))
		cstart := xalStDigitsBack(out, cend)
		lend := alWrap((cstart - 1))
		lstart := xalStDigitsBack(out, lend)
		ok := ((cstart < cend) &&
			(cstart >= 0) &&
			(alAt(out, cstart) == 58) &&
			(lstart < lend) &&
			(lstart >= 0) &&
			(alAt(out, lstart) == 58))
		return xalStErrLinesLoop(
			out,
			alWrap((i + 7)),
			n,
			alCons(func() any { if alTruthy(ok) { return alInt(alSub(out, alWrap((lstart + 1)), alWrap((lend + 1)))) }; return -1 }(), acc),
		)
	} else {
		return xalStErrLinesLoop(out, alWrap((i + 1)), n, acc)
	}
}

// Extracts all 1-based line numbers carrying `: error` diagnostics from Lean kernel output.
func xalStErrLines(out any) any {
	return xalStErrLinesLoop(out, 0, alLen(out), nil)
}

// Checks whether every element of `xs` occurs in `ys` (used to verify exact line-set equality on negative tests).
func xalStSublistP(xs any, ys any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(member(alHead(xs), ys)) {
		return xalStSublistP(alTail(xs), ys)
	} else {
		return nil
	}
}

// Builds the consecutive list of expected 1-based line numbers for a block of one-line negative theorems.
func xalStSeqLines(start any, n any, acc any) any {
	if (n <= 0) {
		return reverse(acc)
	} else {
		return xalStSeqLines(alWrap((start + 1)), alWrap((n - 1)), alCons(start, acc))
	}
}

// LOW-3: a negative theorem only counts as REFUTED when Lean reports a refutation-kind error (decide proved the
// proposition false / rfl failed / simp left an unsolved goal), never an elaboration error (unknown identifier or
// constructor, parse error, failed instance, ill-typed statement) -- those would "refute" the old value vacuously.
// Finds the byte offset of the next `: error` marker in Lean output to slice per-diagnostic chunks.
func xalStNextErr(out any, i any, n any) any {
	if (alWrap((i + 7)) > n) {
		return n
	} else if alEqual(alSub(out, i, alWrap((i + 7))), ": error") {
		return i
	} else {
		return xalStNextErr(out, alWrap((i + 1)), n)
	}
}

// Reports whether a diagnostic chunk contains any substring from a list of error-pattern markers.
func xalStAnyContainsP(hay any, needles any) any {
	if (needles == nil) {
		return nil
	} else if alTruthy(xalStrContainsP(hay, alHead(needles))) {
		return true
	} else {
		return xalStAnyContainsP(hay, alTail(needles))
	}
}

// Ensures a Lean error is a genuine proof refutation rather than a vacuous parse, name, or type-elaboration failure.
func xalStRefutationKindP(chunk any) any {
	return alAnd(
		(!(alTruthy(xalStAnyContainsP(
			chunk,
			[]any{
				"nknown identifier",
				"nknown constant",
				"nknown constructor",
				"nknown namespace",
				"lean.unknown",
				"lean.invalid",
				"nexpected token",
				"failed to synthesize",
				"Invalid dotted",
				"Type mismatch",
				"application type mismatch",
			},
		)))),
		func() any {
			return xalStAnyContainsP(
				chunk,
				[]any{
					"proved that the proposition",
					"made no progress",
					"unsolved goals",
					"`rfl` failed",
					"rfl' failed",
					"decide` failed",
					"failed to reduce",
				},
			)
		},
	)
}

// Validates that every `: error` diagnostic chunk in Lean output satisfies `xal-st-refutation-kind-p`.
func xalStKindsLoop(out any, i any, n any) any {
	j := xalStNextErr(out, i, n)
	if (j >= n) {
		return true
	} else {
		k := xalStNextErr(out, alWrap((j + 7)), n)
		return alAnd(
			xalStRefutationKindP(alSub(out, j, k)),
			func() any {
				return xalStKindsLoop(out, alWrap((j + 7)), n)
			},
		)
	}
}

// Verifies that all errors reported on a negative fidelity file are genuine proof refutations.
func xalStErrKindsOk(out any) any {
	return xalStKindsLoop(out, 0, alLen(out))
}

// Prepares and writes the generated negative theorems (one per line, each starting at a known line)
// and returns (vec neg-path want).
// !caps: !fs
func xalStFidPrepNeg(tmpDir any, name any, leanCode any, negLines any) any {
	prefix := alCat(leanCode, "\n-- Old (wrong) model values: the kernel must refuse every one of these\n")
	base := xalStCountNl(prefix, 0, alLen(prefix), 0)
	negPath := alCat(tmpDir, "/", name, "_neg.lean")
	txt := alCat(prefix, xalJoin(negLines, "\n"), "\n")
	want := xalStSeqLines(alWrap((base + 1)), xalProperListLen(negLines), nil)
	writeFile(negPath, txt)
	return []any{negPath, want}
}

// Evaluates a negative theorem run result `nx` against expected error lines `want`,
// returning (vec ok detail): ok iff the kernel reports an error on EVERY negative line and on NO other line.
func xalStFidEvalNeg(nx any, want any) any {
	nout := alCat(nth(1, nx), nth(2, nx))
	got := xalStErrLines(nout)
	ok := alAnd(
		(!(alHead(nx) == 0)),
		func() any {
			return alAnd(
				xalStSublistP(want, got),
				func() any {
					return alAnd(xalStSublistP(got, want), func() any { return xalStErrKindsOk(nout) })
				},
			)
		},
	)
	return []any{
		ok,
		func() any { if alTruthy(ok) { return alCat("refused=", alStr(xalProperListLen(want))) }; return alCat("neg_rc=", alStr(alHead(nx)), " expected_error_lines=", alStr(want), " got=", alStr(got), " neg_out=", nout) }(),
	}
}

// Prepares the positive and paired-negative Lean files testing runtime-observed `sym`, `int`, `str`, `sub`, and map-key fidelity.
// !caps: !fs
func xalStPrepModelFidelity(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		src := alCat("(defun f-sym (s) (sym s))\n", "(defun f-int (s) (int s))\n", "(defun f-ston (s) (string-to-number s))\n", "(defun f-str (x) (str x))\n", "(defun f-sub (s i j) (sub s i j))\n", "(defun f-sym-eq () (equal (sym \"ABC\") 'abc))\n", "(defun f-symstr () (symbol-to-string (sym \"ABC\")))\n", "(defun f-pr () (str (list 1 2)))\n", "(def mkey () (map-get (map (map 1 2 3 4) 'found) (map 3 4 1 2)))\n", "(def mlen () (map-len (map-put (map-put (map) (map 1 2 3 4) 'a) (map 3 4 1 2) 'b)))\n", "(def masc () (assoc (map 3 4 1 2) (list (cons (map 1 2 3 4) 'v))))\n", "(def mhas () (if (map-has (map (map 1 2 3 4) 1) (map 3 4 1 2)) 'yes 'no))\n", "(def mmem () (member (map 3 4 1 2) (list 7 (map 1 2 3 4) 9)))\n", "(def mdel () (map-len (map-del (map (map 1 2 3 4) 'a) (map 3 4 1 2))))\n")
		pres := xalParseLisp(src)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, _dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "FidTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				tab := xalStFidTable()
				posPath := alCat(tmpDir, "/fid_pos.lean")
				posLean := alCat(leanCode, "\ntheorem st_fid_ext : FidTest.f_sym_eq = FidTest.aTrue ∧ FidTest.f_symstr = .str \"abc\" ∧ FidTest.f_pr = .str \"(1 2)\" := by first | decide +kernel | (simp [FidTest.f_sym_eq, FidTest.f_symstr, FidTest.f_pr] <;> decide +kernel)\n", xalStFidPosChecks(), "\n-- TRUE counterparts of every negative below (same tactic): the negatives fail only because they are false\n", xalJoin(xalStFidPosLines(tab), "\n"), "\n")
				noSorrySrc := (!(alTruthy(xalStrContainsP(posLean, "sorry"))))
				negPrep := xalStFidPrepNeg(tmpDir, "fid", leanCode, xalStFidNegLines(tab))
				negPath := alAt(negPrep, 0)
				want := alAt(negPrep, 1)
				writeFile(posPath, posLean)
				return []any{
					alSym("run"),
					[]any{[]any{"fid_pos", posPath}, []any{"fid_neg", negPath}},
					[]any{posPath, negPath, want, noSorrySrc},
				}
			}
		}
	}
}

// Verifies positive fidelity proofs pass Lean and every old wrong assertion is refuted on its exact line.
// !caps: (!io !exec)
func xalStFinishModelFidelity(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("model-fidelity-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("model-fidelity-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		posPath := alAt(st, 0)
		negPath := alAt(st, 1)
		want := alAt(st, 2)
		noSorrySrc := alAt(st, 3)
		px := xalStGetLeanRes(leanBin, tmpDir, resMap, "fid_pos", posPath, usePre)
		nx := xalStGetLeanRes(leanBin, tmpDir, resMap, "fid_neg", negPath, usePre)
		nr := xalStFidEvalNeg(nx, want)
		prc := nth(0, px)
		pout := nth(1, px)
		perr := nth(2, px)
		noSorryAx := xalStNoSorryAxP(pout, perr)
		noWarn := xalStNoWarnP(pout, perr)
		pass := alAnd(
			(prc == 0),
			func() any {
				return alAnd(
					alAt(nr, 0),
					func() any {
						return alAnd(noSorrySrc, func() any { return alAnd(noSorryAx, func() any { return noWarn }) })
					},
				)
			},
		)
		return xalStReport(
			"model-fidelity-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 old_wrong_values_each_refused (true counterparts proved) ", alAt(nr, 1)) }; return alCat("pos_rc=", alStr(prc), " pos_err=", perr, " pos_out=", pout, " ", alAt(nr, 1)) }(),
		)
	}
}

// t iff the program translates and the emitted Lean contains `needle` ("" = any).
func xalStTranslatesWithP(forms any, mod any, needle any) any {
	ok, leanCode, dcnt, lcnt := xalTranslateProgram(forms, mod)
	if (ok == nil) {
		return nil
	} else {
		return xalStrContainsP(leanCode, needle)
	}
}

// Reader parity + fail-closed constructor forms (no lean needed).
// Corpus of tricky Alien syntax (bar-escaped symbols, strings, dotted pairs, vectors, comments) for reader parity checks.
func xalStReaderCorpus() any {
	return []any{
		"(eq (quote |\"|) (quote |\"|))",
		"'|a b| '|a\\|b| |Mixed Case|",
		"\"x\\qy\\n\" \"tab\\there\" \"\"",
		"(a . b) (a b . c) (a |.| b)",
		"#(1 2 #(3)) '#(a)",
		"; comment with |bar and \"quote\n (x) ; trailing",
		"ABC aBc 'XyZ",
		"'''x ''(a)",
		"-5 +5 007 - -x 1/2 1e 1. .5 0x1f a.b e5",
		"'|1.5| '|-0.0| '|nil| '|| (quote |t|)",
	}
}

// Corpus of float literals (bare, quoted, nested in vectors/pairs) that `xal-parse-lisp` must reject.
func xalStReaderFloatBad() any {
	return []any{"1.5", "-0.0", "'(a 1e5)", "#(1 2.5e3)", "(f (list 2E-3 +1.25 1.0e+22))", "'(a . 1.5)"}
}

// Verifies `xal-parse-lisp` returns ASTs `equal` to the compiler's builtin `parse-lisp` on every corpus snippet.
func xalStReaderAllAgreeP(srcs XalStrList) bool {
	return xalListAllP(
		func(s any) any {
			r := xalParseLisp(s)
			return alAnd(alHead(r), func() any { return alEqual(alTail(r), parseLisp(s)) })
		},
		srcs,
	)
}

// Offline self-test verifying reader parity with `parse-lisp`, bar-escaped symbol extraction, and f64 literal rejection.
// !caps: !io
func xalStReaderParity() any {
	agree := xalStReaderAllAgreeP(xalStReaderCorpus())
	badRej := xalStAllParseFailP(xalStReaderFloatBad())
	r1 := xalParseLisp("(eq (quote |\"|) (quote |\"|))")
	eqForm := alHead(alTail(r1))
	twoArgs := (xalProperListLen(alTail(eqForm)) == 2)
	qsym := alHead(alTail(alHead(alTail(eqForm))))
	symOk := alEqual(alStr(qsym), "\"")
	r2 := xalParseLisp("'|a\\|b|")
	escOk := alEqual(alStr(alHead(alTail(alHead(alTail(r2))))), "a|b")
	r3 := xalParseLisp("(def f (x) (if (eq (quote |\"|) (quote |\"|)) 111 222))")
	leanOk := func() any { if alTruthy(alHead(r3)) { return xalStTranslatesWithP(alTail(r3), "RdrTest", "(aEq (AVal.sym \"\\\"\") (AVal.sym \"\\\"\"))") }; return nil }()
	pass := alAnd(
		agree,
		func() any {
			return alAnd(
				badRej,
				func() any {
					return alAnd(
						twoArgs,
						func() any {
							return alAnd(symOk, func() any { return alAnd(escOk, func() any { return leanOk }) })
						},
					)
				},
			)
		},
	)
	return xalStReport(
		"reader-parity-parse-lisp",
		pass,
		func() any { if alTruthy(pass) { return alCat("corpus=", alStr(xalProperListLen(xalStReaderCorpus())), " agrees with builtin parse-lisp; |\"| and |a\\|b| symbols; float literals rejected") }; return alCat("agree=", func() any { if alTruthy(agree) { return "t" }; return "nil" }(), " bad_rej=", func() any { if alTruthy(badRej) { return "t" }; return "nil" }(), " two_args=", func() any { if alTruthy(twoArgs) { return "t" }; return "nil" }(), " sym=", func() any { if alTruthy(symOk) { return "t" }; return "nil" }(), " esc=", func() any { if alTruthy(escOk) { return "t" }; return "nil" }(), " lean=", func() any { if alTruthy(leanOk) { return "t" }; return "nil" }()) }(),
	)
}

// Offline self-test confirming bare nullary ADT constructors fail closed in expression position while `(None)` works.
// !caps: !io
func xalStBareCtorReject() any {
	bad := []any{
		"(data Opt (Some (v i64)) None) (def m () (str None))",
		"(data Opt (Some (v i64)) None) (def m () (match None ((Some z) z) (None 0)))",
		"(data Opt (Some (v i64)) None) (def m () (equal None None))",
		"(data Opt (Some (v i64)) None) (def m () (list None (Some 1)))",
	}
	good := xalParseLisp("(data Opt (Some (v i64)) None) (def m () (str (None))) (def n () (match (None) ((Some z) z) (None 0)))")
	goodOk := func() any { if alTruthy(alHead(good)) { return xalStTranslatesWithP(alTail(good), "BareTest", "") }; return nil }()
	rej := xalStAllRejectedP(bad)
	pass := alAnd(rej, func() any { return goodOk })
	return xalStReport(
		"bare-nullary-ctor-fail-closed",
		pass,
		func() any { if alTruthy(pass) { return "bare nullary constructor in expression position rejected (function value at runtime); (None) and the pattern None accepted" }; return alCat("rejected=", func() any { if alTruthy(rej) { return "t" }; return "nil" }(), " good=", func() any { if alTruthy(goodOk) { return "t" }; return "nil" }()) }(),
	)
}

// Findings HIGH-1 (data-constructor representation), HIGH-2 (typed i64 range), LOW (bare nullary constructor).
// Every expected value was observed from the COMPILED runtime (build/alien --run); the runtime's numeric ADT tag ids
// (printed as numbers, compilation dependent) are unmodelled, and out-of-range typed i64 values trap (-> AVal.err).
// Paired fidelity table pinning opaque ADT tags, 61/64-bit typed i64 overflow guards, injective tags, and bigint literal shifts.
func xalStSound2Entries() any {
	td := xalStFidTacDecide()
	tagv := "Fid2.AVal.vec [.err \"__data_3:opt:some\", .int 5]"
	ovf := "Fid2.aUnmodelled \"vec-ref-err\" (.pair (.err \"i64-range\") (.int 1))"
	return []any{
		xalStFidEntry(
			"data_str",
			"Fid2.dstr",
			".str \"(#(__data_3:opt:some 5) #(__data_3:opt:none) #(__struct_pt 1 2))\"",
			alCat("Fid2.aUnmodelled \"str\" (Fid2.aList [", tagv, ", .vec [.err \"__data_3:opt:none\"], .rawStruct 0 \"__struct_pt\" [.int 1, .int 2]])"),
			td,
		),
		xalStFidEntry(
			"data_tag",
			"Fid2.dtag",
			".sym \"__data_3:opt:some\"",
			alCat("Fid2.aUnmodelled \"vec-ref-err\" (.pair (", tagv, ") (.int 0))"),
			td,
		),
		xalStFidEntry("i64_ret_ovf", "Fid2.fovf", ".int 1152921504606846976", ".err \"i64-range\"", td),
		xalStFidEntry(
			"i64_param_ovf",
			"Fid2.fnegovf",
			".int (-1152921504606846977)",
			".err \"i64-range\"",
			td,
		),
		xalStFidEntry("raw_struct_ovf", "Fid2.prawovf", ".int 9223372036854775808", ovf, td),
		xalStFidEntry("mixed_struct_ovf", "Fid2.mixovf", ".int 1152921504606846976", ovf, td),
		xalStFidEntry("struct_with_ovf", "Fid2.mixwith", ".int 1152921504606846976", ovf, td),
		xalStFidEntry("data_ctor_ovf", "Fid2.optovf", ".int 0", ".err \"i64-range\"", td),
		xalStFidEntry("tag_collision_equal", "Fid2.tce", "Fid2.aTrue", ".nil", td),
		xalStFidEntry("tag_collision_match", "Fid2.tcm", ".int 1", ".int 0", td),
		xalStFidEntry("fxshl_big_equal", "Fid2.fsl", ".nil", "Fid2.aTrue", td),
		xalStFidEntry("fxshl_big_val", "Fid2.fsl2", ".err \"not-fixnum\"", ".int 2", td),
		xalStFidEntry("fxshr_big_val", "Fid2.fsr", ".err \"not-fixnum\"", ".int 4", td),
		xalStFidEntry("fxshl_negbig_val", "Fid2.fsn", ".err \"not-fixnum\"", ".int 0", td),
		xalStFidEntry("fxshl_big_if", "Fid2.fsb", ".int 8", ".int 7", td),
		xalStFidEntry("fxshl_big_null", "Fid2.fsnull", "Fid2.aTrue", ".nil", td),
		xalStFidEntry("match_fall_if", "(Fid2.mfall (.int 42))", ".int 100", ".int 200", td),
		xalStFidEntry("match_fall_null", "(Fid2.mfallnull (.int 42))", ".nil", "Fid2.aTrue", td),
		xalStFidEntry(
			"equal_f64_nan",
			"(Fid2.aEqual (.float 0x7FF8000000000000) (.float 0x7FF8000000000000))",
			".nil",
			"(Fid2.aUnmodelled \"equal-nan\" (.pair (.float 0x7FF8000000000000) (.float 0x7FF8000000000000)))",
			td,
		),
		xalStFidEntry(
			"equal_f32v_nan",
			"(Fid2.aEqual (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000]))",
			".nil",
			"(Fid2.aUnmodelled \"equal-nan\" (.pair (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000])))",
			td,
		),
		xalStFidEntry(
			"map_get_nan",
			"(Fid2.aMapGet (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))",
			".nil",
			"(Fid2.aUnmodelled \"map-get-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))",
			td,
		),
		xalStFidEntry(
			"map_has_nan",
			"(Fid2.aMapHas (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))",
			".nil",
			"(Fid2.aUnmodelled \"map-has-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))",
			td,
		),
		xalStFidEntry(
			"assoc_nan",
			"(Fid2.aAssoc (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)]))",
			".nil",
			"(Fid2.aUnmodelled \"assoc-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)])))",
			td,
		),
		xalStFidEntry(
			"member_nan",
			"(Fid2.aMember (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000]))",
			".nil",
			"(Fid2.aUnmodelled \"member-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000])))",
			td,
		),
		xalStFidEntry(
			"vec_lit_quoted",
			"(Fid2.veclit (.int 5))",
			".vec [.int 6, .int 2]",
			".vec [Fid2.aList [.sym \"+\", .sym \"x\", .int 1], .int 2]",
			td,
		),
	}
}

// Positive-only theorems confirming valid ADT equality/matching, in-range i64 values, raw structs, and `_` identifiers.
func xalStSound2Plain() any {
	td := xalStFidTacDecide()
	return []any{
		[]any{"data_eq", "Fid2.deq", "Fid2.aTrue", td},
		[]any{"data_ne", "Fid2.dne", ".nil", td},
		[]any{"data_len", "Fid2.dlen", "Fid2.aList [.int 2, .int 1, Fid2.aTrue]", td},
		[]any{"data_match", "Fid2.dmatch", ".int 5", td},
		[]any{"data_match_none", "Fid2.dmatch2", ".int 0", td},
		[]any{"i64_ok", "Fid2.fok", ".int 6", td},
		[]any{"tag_collision_match2", "Fid2.tcm2", ".int 1", td},
		[]any{"underscore_ident", "Fid2.usc", ".int 7", td},
		[]any{"i64_min_ok", "Fid2.fmin", ".int (-1152921504606846975)", td},
		[]any{"no_ret_annot_no_ret_check", "Fid2.gnr", ".int 1152921504606846976", td},
		[]any{"raw_struct_2p60_ok", "Fid2.praw", ".int 1152921504606846976", td},
		[]any{"raw_struct_with_i64max_ok", "Fid2.ptwith", ".int 9223372036854775807", td},
		[]any{"reader_bar_quote", "Fid2.rdr", "Fid2.aTrue", td},
	}
}

// Renders `theorem pos2_<name>` lines from the plain soundness2 positive theorem table.
func xalStSound2PlainLines(items any) any {
	if (items == nil) {
		return nil
	} else {
		e := alHead(items)
		return alCons(alCat("theorem pos2_", alAt(e, 0), " : ", alAt(e, 1), " = ", alAt(e, 2), " := by ", alAt(e, 3)), xalStSound2PlainLines(alTail(items)))
	}
}

// Prepares the positive and negative Lean files testing ADT tag opacity, i64 range guards, and literal bigint shifts.
// !caps: !fs
func xalStPrepSoundness2(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		src := alCat("(data Opt (Some (v i64)) None)\n", "(struct pt (x i64) (y i64))\n", "(struct mix (x i64) (s str))\n", "(def f ((x i64)) -> i64 (+ x 1))\n", "(def idf ((x i64)) -> i64 x)\n", "(def g ((x i64)) (+ x 1))\n", "(def dstr () (str (list (Some 5) (None) (make-pt 1 2))))\n", "(def dtag () (vec-ref (Some 5) 0))\n", "(def deq () (equal (Some 5) (Some 5)))\n", "(def dne () (equal (Some 5) (None)))\n", "(def dlen () (list (vec-len (Some 5)) (vec-len (None)) (vecp (Some 5))))\n", "(def dmatch () (match (Some 5) ((Some z) z) ((None) 0)))\n", "(def dmatch2 () (match (None) ((Some z) z) ((None) 0)))\n", "(def fovf () (f 1152921504606846975))\n", "(def fok () (f 5))\n", "(def fmin () (f -1152921504606846976))\n", "(def fnegovf () (idf -1152921504606846977))\n", "(def gnr () (g 1152921504606846975))\n", "(def praw () (pt-x (make-pt 1152921504606846976 1)))\n", "(def prawovf () (pt-x (make-pt 9223372036854775808 1)))\n", "(def mixovf () (mix-x (make-mix 1152921504606846976 \"a\")))\n", "(def mixwith () (mix-x (mix-with-x (make-mix 1 \"a\") 1152921504606846976)))\n", "(def ptwith () (pt-x (pt-with-x (make-pt 1 1) 9223372036854775807)))\n", "(def optovf () (match (Some 1152921504606846976) ((Some z) z) ((None) 0)))\n", "(def rdr () (eq (quote |\"|) (quote |\"|)))\n", "(data a_b (c))\n(data a (b_c))\n", "(def tce () (equal (c) (b_c)))\n(def isc (x) (match x ((c) 1) (_ 0)))\n(def tcm () (isc (b_c)))\n(def tcm2 () (isc (c)))\n", "(def fsl () (equal (fxshl 1 1152921504606846977) 2))\n(def fsl2 () (fxshl 1 1152921504606846977))\n", "(def fsr () (fxshr 8 1152921504606846977))\n(def fsn () (fxshl 1 -1152921504606846977))\n", "(def fsb () (if (fxshl 1 1152921504606846977) 7 8))\n(def fsnull () (null (fxshl 1 1152921504606846977)))\n", "(def _ (x) x)\n(def usc () (_ 7))\n", "(def mfall (x) (if (match x (1 10)) 100 200))\n", "(def mfallnull (x) (null (match x (1 10))))\n", "(def veclit (x) #((+ x 1) 2))\n")
		pres := xalParseLisp(src)
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, _dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "Fid2", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, leanCode}
			} else {
				tab := xalStSound2Entries()
				posPath := alCat(tmpDir, "/sound2_pos.lean")
				posLean := alCat(leanCode, "\n-- TRUE statements (runtime-observed values), same tactic as the negatives\n", xalJoin(xalStSound2PlainLines(xalStSound2Plain()), "\n"), "\n", xalJoin(xalStFidPosLines(tab), "\n"), "\n", "#print axioms pos_data_str\n#print axioms pos_i64_ret_ovf\n#print axioms pos2_data_match\n")
				noSorrySrc := (!(alTruthy(xalStrContainsP(posLean, "sorry"))))
				negPrep := xalStFidPrepNeg(tmpDir, "sound2", leanCode, xalStFidNegLines(tab))
				negPath := alAt(negPrep, 0)
				want := alAt(negPrep, 1)
				writeFile(posPath, posLean)
				return []any{
					alSym("run"),
					[]any{[]any{"sound2_pos", posPath}, []any{"sound2_neg", negPath}},
					[]any{posPath, negPath, want, noSorrySrc},
				}
			}
		}
	}
}

// Evaluates the Lean kernel results for the soundness2 positive proofs and paired negative refutations.
// !caps: (!io !exec)
func xalStFinishSoundness2(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("soundness-data-i64-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("soundness-data-i64-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		posPath := alAt(st, 0)
		negPath := alAt(st, 1)
		want := alAt(st, 2)
		noSorrySrc := alAt(st, 3)
		px := xalStGetLeanRes(leanBin, tmpDir, resMap, "sound2_pos", posPath, usePre)
		nx := xalStGetLeanRes(leanBin, tmpDir, resMap, "sound2_neg", negPath, usePre)
		nr := xalStFidEvalNeg(nx, want)
		prc := nth(0, px)
		pout := nth(1, px)
		perr := nth(2, px)
		noSorryAx := xalStNoSorryAxP(pout, perr)
		noWarn := xalStNoWarnP(pout, perr)
		pass := alAnd(
			(prc == 0),
			func() any {
				return alAnd(
					alAt(nr, 0),
					func() any {
						return alAnd(noSorrySrc, func() any { return alAnd(noSorryAx, func() any { return noWarn }) })
					},
				)
			},
		)
		return xalStReport(
			"soundness-data-i64-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 true runtime values proved; old false statements each refused: ", alAt(nr, 1)) }; return alCat("pos_rc=", alStr(prc), " pos_err=", perr, " pos_out=", pout, " ", alAt(nr, 1)) }(),
		)
	}
}

// Prepares offline `->>` rejection checks and a live Lean kernel test verifying `->>` expansion and `cond` semantics.
// !caps: !fs
func xalStPrepThread(leanBin any, tmpDir any, usePre any) any {
	badOk := xalStAllRejectedP(
		[]any{
			"(def b1 () (->>))",
			"(def b2 () (->> 1 42))",
			"(def b3 () (->> 1 quote))",
			"(def b4 () (->> 1 (let ((x 2)) x)))",
			"(def b5 () (->> 1 (->> 2)))",
			"(def b6 () (->> 1 (nil 2)))",
			"(def b7 () (->> 1 (42 2)))",
			"(def b8 () (->> 1 (+ 2) . 3))",
			"(def b9 () (->> 1 t))",
			"(def b10 (x) (case x ((1 . 2) 1) (else 0)))",
		},
	)
	impRes := func() any {
		pr := xalParseLisp("(def b8 () (->> 1 (+ 2) . 3))")
		if alTruthy(alHead(pr)) {
			ok, msg, _d, _l := xalTranslateProgram(alTail(pr), "ImpTest")
			return alAnd((ok == nil), func() any { return xalStrContainsP(msg, "Malformed ->>") })
		} else {
			return nil
		}
	}()
	cqOk := func() any {
		pr := xalParseLisp("(def cq (x) (case x (quote (->> 1 (+ 2))) (else 0)))")
		if alTruthy(alHead(pr)) {
			ok, _lc, _d, _l := xalTranslateProgram(alTail(pr), "CaseQuoteThread")
			return (!(ok == nil))
		} else {
			return nil
		}
	}()
	src := alCat("(module mt (export run)\n", "  (def add1 ((n i64)) -> i64 (+ n 1))\n", "  (def run ((n i64)) -> i64 (->> n add1 (* 2))))\n", "(import mt)\n", "(def sub-from ((a i64) (b i64)) -> i64 (- a b))\n", "(def pipe-test ((x i64)) -> i64\n", "  (->> (->> x (+ 2)) (sub-from 20) mt/run))\n", "(def pipe-id ((x i64)) -> i64 (->> x))\n", "(def cond-t ((x i64)) -> i64 (cond ((= x 1) 10) (t 20)))\n", "(def cond-shadow-else () (let ((else nil)) (cond (else 1) (t 2))))\n")
	pres := xalParseLisp(src)
	if ((badOk == nil) || (impRes == nil) || (cqOk == nil) || (alHead(pres) == nil)) {
		return []any{
			alSym("done"),
			nil,
			func() any {
				if (badOk == nil) {
					return "malformed ->> accepted"
				} else if (impRes == nil) {
					return "improper ->> wrong error"
				} else if (cqOk == nil) {
					return "case-quote ->> expansion skipped"
				} else {
					return alTail(pres)
				}
			}(),
		}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		ok, leanCode, dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "ThreadTest", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, leanCode}
		} else {
			p := alCat(tmpDir, "/thread_test.lean")
			full := alCat(leanCode, "\ntheorem st_thread_eval : ThreadTest.pipe_test_typed 5 = 28 ∧ ThreadTest.pipe_id_typed 42 = 42 ∧ ThreadTest.mt_run_typed 3 = 8 ∧ ThreadTest.cond_t_typed 2 = 20 ∧ ThreadTest.cond_shadow_else = .int 2 := by decide\n", "#print axioms st_thread_eval\n")
			noSorrySrc := (!(alTruthy(xalStrContainsP(full, "sorry"))))
			writeFile(p, full)
			return []any{alSym("run"), []any{[]any{"thread_test", p}}, []any{p, dcnt, noSorrySrc}}
		}
	}
}

// Evaluates the Lean kernel result for the `->>` thread-last expansion self-test.
// !caps: (!io !exec)
func xalStFinishThread(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("thread-last-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("thread-last-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		p := alAt(st, 0)
		dcnt := alAt(st, 1)
		noSorrySrc := alAt(st, 2)
		rx := xalStGetLeanRes(leanBin, tmpDir, resMap, "thread_test", p, usePre)
		rc := nth(0, rx)
		out := nth(1, rx)
		err := nth(2, rx)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(noSorrySrc, func() any { return alAnd(noSorryAx, func() any { return noWarn }) })
			},
		)
		return xalStReport(
			"thread-last-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 bad_rejected=8 defuns=", alStr(dcnt)) }; return alCat("rc=", alStr(rc), " err=", err, " out=", out) }(),
		)
	}
}

// Unit self-test verifying Gabow SCC cycle detection on diamonds, mutual recursion, and self-recursion in both orders.
// !caps: !io
func xalStCallgraphCycles() any {
	diamond := []any{[]any{alSym("root")}, []any{alSym("left")}, []any{alSym("right")}, []any{alSym("leaf")}}
	cg := alPut(alPut(alPut(map[any]any{}, alSym("root"), []any{alSym("left"), alSym("right")}), alSym("left"), []any{alSym("leaf")}), alSym("right"), []any{alSym("leaf")})
	mixed := xalAppendFast(
		diamond,
		[]any{
			[]any{alSym("wrapper")},
			[]any{alSym("first")},
			[]any{alSym("second")},
			[]any{alSym("self")},
		},
	)
	mixedCg := alPut(alPut(alPut(alPut(cg, alSym("wrapper"), []any{alSym("first"), alSym("leaf")}), alSym("first"), []any{alSym("second")}), alSym("second"), []any{alSym("first")}), alSym("self"), []any{alSym("self")})
	forward := xalFindCycles(mixed, mixedCg)
	backward := xalFindCycles(reverse(mixed), mixedCg)
	pass := ((alLen(xalFindCycles(diamond, cg)) == 0) &&
		(alLen(xalFindCycles(reverse(diamond), cg)) == 0) &&
		(alLen(forward) == 3) &&
		alEq(alGet(forward, alSym("first")), alSym("mutual")) &&
		alEq(alGet(forward, alSym("second")), alSym("mutual")) &&
		alEq(alGet(forward, alSym("self")), alSym("self")) &&
		(alGet(forward, alSym("wrapper")) == nil) &&
		(alGet(forward, alSym("leaf")) == nil) &&
		(alLen(backward) == 3) &&
		alEq(alGet(backward, alSym("first")), alSym("mutual")) &&
		alEq(alGet(backward, alSym("second")), alSym("mutual")) &&
		alEq(alGet(backward, alSym("self")), alSym("self")) &&
		(alGet(backward, alSym("wrapper")) == nil) &&
		(alGet(backward, alSym("leaf")) == nil))
	return xalStReport(
		"callgraph-cycles",
		pass,
		func() any { if alTruthy(pass) { return "diamond, mutual and self recursion in both declaration orders" }; return "incorrect cycle membership" }(),
	)
}

// Regression suite covering R5 soundness fixes (match nil fallthrough, NaN equal/map guards, quoted #(...) vecs, and ->> parity).
// !caps: !io
func xalStR5Soundness() any {
	src1 := "(def match-fall (x) (if (match x (1 10)) 100 200)) (def match-fall-null (x) (null (match x (1 10))))"
	p1 := xalParseLisp(src1)
	r1 := func() any {
		if alTruthy(alHead(p1)) {
			ok, lc, _dc, _lc := xalTranslateProgram(alTail(p1), "R5M")
			return alAnd(
				ok,
				func() any {
					return alAnd(
						(!(alTruthy(xalStrContainsP(lc, "AVal.err \"match-failure\"")))),
						func() any {
							return xalStrContainsP(lc, "then (AVal.int 10) else AVal.nil")
						},
					)
				},
			)
		} else {
			return nil
		}
	}()
	src2 := alCat("(def nan-eq-self () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z))) (equal nan nan)))\n", "(def nan-f32v-eq () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z)) (v (f32-vec-from-list (list nan)))) (equal v v)))\n")
	p2 := xalParseLisp(src2)
	r2 := func() any {
		if alTruthy(alHead(p2)) {
			ok, lc, _dc, _lc := xalTranslateProgram(alTail(p2), "R5N")
			return alAnd(
				ok,
				func() any {
					return alAnd(
						xalStrContainsP(lc, "aF64IsNaN"),
						func() any {
							return alAnd(
								xalStrContainsP(lc, "aF32IsNaN"),
								func() any {
									return alAnd(
										xalStrContainsP(lc, "aHasNaN"),
										func() any {
											return alAnd(
												xalStrContainsP(lc, "aUnmodelled \"equal-nan\""),
												func() any {
													return alAnd(
														xalStrContainsP(lc, "aUnmodelled \"map-get-nan\""),
														func() any {
															return alAnd(
																xalStrContainsP(lc, "aUnmodelled \"map-put-nan\""),
																func() any {
																	return alAnd(
																		xalStrContainsP(lc, "aUnmodelled \"map-has-nan\""),
																		func() any {
																			return alAnd(
																				xalStrContainsP(lc, "aUnmodelled \"map-del-nan\""),
																				func() any {
																					return alAnd(
																						xalStrContainsP(lc, "aUnmodelled \"assoc-nan\""),
																						func() any {
																							return xalStrContainsP(lc, "aUnmodelled \"member-nan\"")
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
		} else {
			return nil
		}
	}()
	src3 := "(def vec-eval-test (x) #((+ x 1) 2)) (def vec-div0 () #((/ 1 0))) (def vec-impure () #((print 1)))"
	p3 := xalParseLisp(src3)
	r3 := func() any {
		if alTruthy(alHead(p3)) {
			ok, lc, _dc, _lc := xalTranslateProgram(alTail(p3), "R5V")
			return alAnd(
				ok,
				func() any {
					return alAnd(
						(!(alTruthy(xalStrContainsP(lc, "aAdd __xal_var_x")))),
						func() any {
							return xalStrContainsP(
								lc,
								"(AVal.vec [(AVal.pair (AVal.sym \"+\") (AVal.pair (AVal.sym \"x\") (AVal.pair (AVal.int 1) AVal.nil))), (AVal.int 2)])",
							)
						},
					)
				},
			)
		} else {
			return nil
		}
	}()
	r4 := xalStAllRejectedP(
		[]any{
			"(def f (x) (->> x t))",
			"(def f (x) (->> x (defmacro a)))",
			"(def f (x) (->> x (quasiquote a)))",
		},
	)
	pass := alAnd(
		r1,
		func() any {
			return alAnd(r2, func() any { return alAnd(r3, func() any { return r4 }) })
		},
	)
	return xalStReport(
		"r5-soundness-regression",
		pass,
		func() any { if alTruthy(pass) { return "R5-1 match nil fallthrough, R5-2 NaN equal aUnmodelled, R5-3 quoted #(...) vec, R4-13 ->> parity" }; return alCat("r1=", func() any { if alTruthy(r1) { return "t" }; return "nil" }(), " r2=", func() any { if alTruthy(r2) { return "t" }; return "nil" }(), " r3=", func() any { if alTruthy(r3) { return "t" }; return "nil" }(), " r4=", func() any { if alTruthy(r4) { return "t" }; return "nil" }()) }(),
	)
}

// Verifies that every negative test snippet parses and fails translation with an error containing `needle`.
func xalStAllRejectedWithP(srcs any, needle any) any {
	if (srcs == nil) {
		return true
	} else {
		return xalLetOkNil(
			p(xalParseLisp(alHead(srcs)))(),
			func() any {
				ok, msg, _dc, _lc := xalTranslateProgram(p, "RejectTest")
				if ((ok == nil) && alTruthy(xalStrContainsP(msg, needle))) {
					return xalStAllRejectedWithP(alTail(srcs), needle)
				} else {
					return nil
				}
			}(),
		)
	}
}

// Prepares offline Wave 2 negative checks and a live Lean 4.36.0 kernel suite for polymorphic defs, type aliases, and fn types.
// !caps: !fs
func xalStPrepWave2(leanBin any, tmpDir any, usePre any) any {
	cycOk := xalStAllRejectedWithP(
		[]any{
			"(type A A) (def f ((x i64)) -> i64 x)",
			"(type A (list A)) (def f ((x i64)) -> i64 x)",
			"(type A B) (type B A) (def f ((x i64)) -> i64 x)",
			"(type (F a) (list (F a))) (def f ((x i64)) -> i64 x)",
			"(type (A x) (B x)) (type (B y) (list (A y))) (def f ((x i64)) -> i64 x)",
			"(type A (fn (A) i64)) (def f ((x i64)) -> i64 x)",
			"(module M (type A B) (type B A) (def f ((x i64)) -> i64 x))",
		},
		"Type error: cyclic type alias",
	)
	dosOk := xalStAllRejectedWithP(
		[]any{"(type (D0 x) (pair x x)) (type (D1 x) (D0 (D0 x))) (type (D2 x) (D1 (D1 x))) (type (D3 x) (D2 (D2 x))) (type (D4 x) (D3 (D3 x))) (type (D5 x) (D4 (D4 x))) (def f ((x (D5 i64))) -> i64 0)"},
		"Type error: type alias expansion limit exceeded",
	)
	terrOk := xalStAllRejectedWithP(
		[]any{
			"(type (Table v) (map str v)) (def f ((x Table)) -> i64 0)",
			"(type (Table v) (map str v)) (def f ((x (Table i64 str))) -> i64 0)",
			"(type (Table v) (map str v)) (def f ((x (Table))) -> i64 0)",
			"(type Score i64) (def f ((x (Score i64))) -> i64 0)",
			"(type Score i64) (def f ((x (Score))) -> i64 0)",
			"(type Score) (def f ((x i64)) -> i64 x)",
			"(type Score i64 str) (def f ((x i64)) -> i64 x)",
			"(type (Bad) i64) (def f ((x i64)) -> i64 x)",
			"(type (Bad a a) (pair a a)) (def f ((x i64)) -> i64 x)",
			"(type i64 str) (def f ((x i64)) -> i64 x)",
			"(type Foo i64) (type Foo str) (def f ((x i64)) -> i64 x)",
			"(type Foo i64) (struct Foo (x i64))",
			"(type Bad UnknownType) (def f ((x i64)) -> i64 x)",
			"(type BadNil nil) (def f ((x i64)) -> i64 x)",
			"(type BadT t) (def f ((x i64)) -> i64 x)",
			"(type BadWc _) (def f ((x i64)) -> i64 x)",
			"(def (bad) ((x i64)) -> i64 x)",
			"(def (bad a a) ((x a)) -> a x)",
			"(def (bad i64) ((x i64)) -> i64 x)",
			"(def (bad !io) ((x i64)) -> i64 x)",
			"(def (bad !vec) ((x i64)) -> i64 x)",
			"(type (Bad !a) i64)",
			"(def (bad a/b) ((x i64)) -> i64 x)",
			"(def (bad 123) ((x i64)) -> i64 x)",
			"(def (bad a . b) ((x a)) -> a x)",
			"(module M (def (bad) ((x i64)) -> i64 x))",
		},
		"Type error:",
	)
	leakOk := xalStAllRejectedP(
		[]any{
			"(def (id q) ((x q)) -> q x) (def leaked ((x q)) -> q x)",
			"(def (id q) ((x q)) -> q x) (def leaked-let ((x i64)) -> i64 (let (((y q) x)) y))",
			"(type (Table v) (map str v)) (def leaked-tp ((x v)) -> v x)",
			"(def bad-fn1 ((f (fn i64 i64))) -> i64 0)",
			"(def bad-fn2 ((f (fn (i64)))) -> i64 0)",
			"(module M (export f) (type Secret i64) (def f ((x Secret)) -> Secret x)) (import M :as m) (def leak ((x m/Secret)) -> i64 x)",
			"(def bad-nb1 ((v (!vec (!map str i64)))) -> i64 0)",
			"(def bad-nb2 ((v (vec (!vec i64)))) -> i64 0)",
			"(def bad-nb3 ((v (vec !vec))) -> i64 0)",
			"(def bad-nb4 ((v (map str !map))) -> i64 0)",
			"(def bad-nb5 ((v (!list i64))) -> i64 0)",
			"(def bad-arg-nil ((v (vec nil))) -> i64 0)",
			"(def bad-arg-t ((v (list t))) -> i64 0)",
			"(def bad-arg-wc ((v (pair i64 _))) -> i64 0)",
			"(def bad-fn-nil ((f (fn (nil) i64))) -> i64 0)",
			"(struct BadBang1 (v (!vec i64)))",
			"(struct BadBang2 (m (!map str i64)))",
			"(struct BadBang3 (v !vec))",
			"(type UV (!vec i64)) (struct BadBangAlias (v UV))",
			"(struct Foo (a i64)) (def (id Foo) ((x Foo)) -> Foo (ensures (= (Foo-a result) (Foo-a x))) x)",
			"(data Foo (MkFoo (a i64))) (def (id Foo) ((x Foo)) -> Foo (ensures (equal result x)) x)",
			"(data BadDataBang1 (Mk (v (!vec i64))))",
			"(data BadDataBang2 (Mk (v !vec)))",
			"(type UV (!vec i64)) (data BadDataBangAlias (Mk (v UV)))",
			"(def bad-ret1 () -> (list (Bogus)) nil)",
			"(def bad-ret2 () -> (vec (Bogus)) (vec))",
			"(def bad-ret3 () -> (vec (!vec i64)) (vec))",
			"(def bad-ret4 () -> (map (Bogus)) (map))",
			"(type UV (!vec i64)) (def bad-ret5 () -> (vec UV) (vec))",
			"(module M (def bad-ret-mod () -> (vec (Bogus)) (vec)))",
			"(struct (Box a) (v a)) (def bad-ret6 () -> (Box (Bogus)) (make-Box 1))",
			"(def bad-val0 () -> (values) 0)",
			"(def bad-st1 ((x (struct (list i64)))) -> i64 0)",
			"(module M (def bad-val0-m () -> (values) 0))",
			"(module M (def bad-st1-m ((x (struct (list i64)))) -> i64 0))",
			"(data (Opt a) (OEmpty) (OSome (v a))) (def (f b) ((x a)) -> b x)",
		},
	)
	src := alCat("(type TopScore i64)\n", "(module TopRefMod\n", "  (export WrapTop make-WrapTop WrapTop-v get-top)\n", "  (struct WrapTop (v TopScore))\n", "  (def get-top ((w WrapTop)) -> TopScore (WrapTop-v w)))\n", "(module ResMod\n", "  (export mod-res-tp)\n", "  (def (mod-res-tp result) ((xs (list result))) -> (list result) xs))\n", "(module M\n", "  (export MScore MTable mswap mbump)\n", "  (type MScore i64)\n", "  (type (MTable v) (map str v))\n", "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n", "    (cons (cdr p) (car p)))\n", "  (def mbump ((s MScore (> s 0))) -> (MScore (> result 1))\n", "    (+ s 1)))\n", "(module N\n", "  (import M :as mm)\n", "  (export use-m MBox make-MBox MBox-v)\n", "  (struct MBox (v mm/MScore))\n", "  (def use-m ((s mm/MScore (> s 0))) -> (mm/MScore (> result 1))\n", "    (mm/mbump s)))\n", "(import M)\n", "(import N :only (use-m))\n", "(import TopRefMod :as tr)\n", "(import ResMod :as rm)\n", "(type Score i64)\n", "(type Env (map str i64))\n", "(type (Table v) (map str v))\n", "(type ScoreTable (Table Score))\n", "(type (Pair2 x) (pair x x))\n", "(type (Quad x) (Pair2 (Pair2 x)))\n", "(type Thunk (fn () Score))\n", "(type BinOp (fn (Score Score) Score))\n", "(struct Player (name str) (score Score) (bag (Table Score)))\n", "(struct SingleScore (val Score))\n", "(struct Hook (run (fn () i64)) (prio Score))\n", "(struct ShadowT (a i64))\n", "(data Outcome (Win (pts Score)) (Lose (env Env)))\n", "(data (WOpt a) (WNone) (WSome (v a)))\n", "(type (WWrap x) (WOpt x))\n", "(def (id a) ((x a)) -> a x)\n", "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n", "(def (id-let a) ((x a)) -> a (let (((tmp a) x)) tmp))\n", "(def- (local-second a b) ((x a) (y b)) -> b y)\n", "(defun (dup a) ((x a)) -> (pair a a) (cons x x))\n", "(defun-local (snd-pair a b) ((p (pair a b))) -> b (cdr p))\n", "(def (quad-id a) ((q (Quad a))) -> (Quad a) q)\n", "(def (id-res-tp result) ((xs (list result))) -> (list result) xs)\n", "(def (len-shadow ShadowT) ((xs (list ShadowT))) -> (i64 (>= result 0)) (length xs))\n", "(def wrap-wopt ((w (WWrap a))) -> (WWrap (WOpt a)) (WSome w))\n", "(def is-nonempty ((xs list)) -> bool (not (null xs)))\n", "(def list-ref-pred ((xs list)) -> (list (is-nonempty result))\n", "  (requires (not (null xs)))\n", "  xs)\n", "(def add-scores ((a Score (> a 0)) (b Score (> b 0))) -> (Score (> result 0))\n", "  (let (((s Score) (+ a b))) s))\n", "(def outcome-pts ((o Outcome)) -> Score\n", "  (match o ((Win p) p) ((Lose _) 0)))\n", "(def env-get ((e Env)) -> Score (get-or e \"hp\" 0))\n", "(def tbl-get ((tb ScoreTable)) -> Score (get-or tb \"k\" 0))\n", "(def use-unqual ((s MScore) (tb (MTable MScore))) -> MScore (+ s (get-or tb \"x\" 0)))\n", "(def keep-thunk ((f (fn () i64))) -> (fn () i64) f)\n", "(def keep-binop ((f (fn (i64 i64) i64)) (x i64)) -> i64 (+ x 1))\n", "(def keep-alias-fn ((f Thunk) (g BinOp)) -> (pair Thunk BinOp) (cons f g))\n", "(def (keep-poly-fn a b) ((f (fn (a b) a))) -> (fn (a b) a) f)\n", "(def dyn-binop ((f (fn (i64 i64) i64)) (a i64) (b i64)) -> i64 !dyn (funcall f a b))\n", "(law id-self (x) (id x) x)\n", "(law swap-involutive (x y) (swap (swap (cons x y))) (cons x y))\n", "(law id-let-self (x) (id-let x) x)\n", "(law dup-swap (x) (swap (dup x)) (dup x))\n", "(law mod-swap-invol (x y) (mswap (mswap (cons x y))) (cons x y))\n")
	pres := xalParseLisp(src)
	if ((cycOk == nil) ||
		(dosOk == nil) ||
		(terrOk == nil) ||
		(leakOk == nil) ||
		(alHead(pres) == nil)) {
		return []any{
			alSym("done"),
			nil,
			func() any {
				if (cycOk == nil) {
					return "cyclic type alias not rejected with expected error"
				} else if (dosOk == nil) {
					return "exponential type alias bomb not rejected with limit error"
				} else if (terrOk == nil) {
					return "arity mismatch or malformed header not rejected with Type error"
				} else if (leakOk == nil) {
					return "leaked type param, nested !, bad data !, bad ret, or malformed fn type not rejected"
				} else {
					return alTail(pres)
				}
			}(),
		}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		ok, leanCode, dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "Wave2Test", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, leanCode}
		} else {
			p := alCat(tmpDir, "/wave2_test.lean")
			full := alCat(leanCode, "\ntheorem st_wave2_eval :\n", "    Wave2Test.id (.int 7) = .int 7 ∧\n", "    Wave2Test.swap (.pair (.int 1) (.str \"a\")) = .pair (.str \"a\") (.int 1) ∧\n", "    Wave2Test.add_scores_typed 3 4 (by omega) (by omega) = 7 ∧\n", "    Wave2Test.outcome_pts_typed (Wave2Test.Outcome.win 99) = 99 ∧\n", "    Wave2Test.m_mbump_typed 41 (by omega) = 42 ∧\n", "    Wave2Test.n_use_m_typed 41 (by omega) = 42 ∧\n", "    Wave2Test.toprefmod_get_top_typed (Wave2Test.ToprefmodWraptop.mk 77) = 77 ∧\n", "    Wave2Test.len_shadow_typed [.int 1, .str \"b\"] = 2 ∧\n", "    Wave2Test.m_mswap (.pair (.int 2) (.int 3)) = .pair (.int 3) (.int 2) := by decide\n", "#print axioms st_wave2_eval\n")
			noSorrySrc := (!(alTruthy(xalStrContainsP(full, "sorry"))))
			hasSpecs := alAnd(
				xalStrContainsP(leanCode, "theorem add_scores_spec"),
				func() any {
					return alAnd(
						xalStrContainsP(leanCode, "theorem m_mbump_spec"),
						func() any {
							return alAnd(
								xalStrContainsP(leanCode, "theorem n_use_m_spec"),
								func() any {
									return alAnd(
										xalStrContainsP(leanCode, "theorem len_shadow_spec"),
										func() any {
											return alAnd(
												xalStrContainsP(leanCode, "def len_shadow_typed (__xal_var_xs : List AVal) : Int"),
												func() any {
													return alAnd(
														xalStrContainsP(leanCode, "theorem law_swap_involutive"),
														func() any {
															return xalStrContainsP(leanCode, "theorem law_mod_swap_invol")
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
			writeFile(p, full)
			return []any{alSym("run"), []any{[]any{"wave2_test", p}}, []any{p, dcnt, noSorrySrc, hasSpecs}}
		}
	}
}

// Evaluates the Lean 4.36.0 kernel result for the Wave 2 Haskell-style typing parity self-test.
// !caps: (!io !exec)
func xalStFinishWave2(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("wave2-typing-parity-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("wave2-typing-parity-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		p := alAt(st, 0)
		dcnt := alAt(st, 1)
		noSorrySrc := alAt(st, 2)
		hasSpecs := alAt(st, 3)
		rx := xalStGetLeanRes(leanBin, tmpDir, resMap, "wave2_test", p, usePre)
		rc := nth(0, rx)
		out := nth(1, rx)
		err := nth(2, rx)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					noSorrySrc,
					func() any {
						return alAnd(noSorryAx, func() any { return alAnd(noWarn, func() any { return hasSpecs }) })
					},
				)
			},
		)
		return xalStReport(
			"wave2-typing-parity-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warns=0 neg_rejected=68 defuns=", alStr(dcnt)) }; return alCat("rc=", alStr(rc), " has_specs=", func() any { if alTruthy(hasSpecs) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Types-audit (V-01..V-10) sound positives: payload/field arithmetic with validated ints, guarded boundaries, bool
// truthiness, explicit-ctor matches, non-negative decreases, inductive binder capture, double-paren structs.
func xalStTaPosSrc() any {
	return alCat("(data (Opt a) (ONone) (OSome (val a)))\n", "(struct (Bx a) (val a))\n", "(data Lst (Empty) (Link (h i64) (tl Lst)))\n", "(data Tk (TNum (n i64)) (TStr (s str)))\n", "(data (Res ok err) (ROk (val ok)) (RErr (err err)))\n", "(struct Pt2 ((x i64) (y i64)))\n", "(type (Wrap a) (list a))\n", "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n", "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n", "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n", "(def opt-add ((o (Opt i64)) (k i64 (and (>= k 0) (< k 10)))) -> (i64 (>= result 0))\n", "  (match o ((ONone) k) ((OSome n) (if (< n 0) k (+ n k)))))\n", "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (Bx-val b))) (if (< x 1) 1 x)))\n", "(def str-len-ok2 ((s str)) -> (i64 (>= result 0)) (len s))\n", "(def bx-str-len ((b (Bx str))) -> (i64 (>= result 0)) (str-len-ok2 (Bx-val b)))\n", "(def b-truth ((b bool) (x i64 (and (>= x 0) (< x 1000)))) -> (i64 (>= result 0)) (if b x (+ x 1)))\n", "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (+ 1 (lst-len tl)))))\n", "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n", "(def res-or ((r (Res i64 str))) -> (i64 (>= result 0)) (match r ((ROk v) (if (< v 0) 0 v)) ((RErr _) 0)))\n", "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n", "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n", "(def pt2-x0 ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0)) (pt2-x p))\n", "(def wrap-id ((xs (Wrap i64))) -> (Wrap i64) xs)\n", "(data P2or (Pr2 (a i64) (b i64)))\n", "(data Qor (QA (x i64) (y i64)) (QC))\n", "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n", "(def or-guard-multi () -> (i64 (= result 2))\n", "  (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n", "(def or-guard-g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0)))\n", "(law or-guard-g-59 () (or-guard-g (list 5 9)) 0)\n", "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n", "(data T2g (A2g (h i64) (tt T2g)) (B2g (h i64) (tt T2g)) (E2g))\n", "(def guard-shadow-pick ((o (Opt i64)) (n i64)) -> (i64 (or (= result 0) (= result n)))\n", "  (requires (and (>= n 2000) (< n 3000)))\n", "  (match o ((OSome n) :when (> n 1000) 0) ((OSome _) n) ((ONone) 0)))\n", "(def guard-shadow-ung-first ((o (Opt i64)) (n i64)) -> (i64 (or (= result 0) (= result n)))\n", "  (requires (and (>= n 2000) (< n 3000)))\n", "  (match o ((ONone) 0) ((OSome n) :when (> n 1000) 0) ((OSome _) n)))\n", "(def guard-shadow-scrut () -> (i64 (= result 3))\n", "  (let ((l (Link 5 (Link 6 (Empty)))))\n", "    (match l ((Link h l) :when (> h 100) 1) ((Link h l2) :when (> h 5) 2) (_ 3))))\n", "(def guard-shadow-or () -> (i64 (= result 3))\n", "  (let ((l (A2g 5 (B2g 6 (E2g)))))\n", "    (match l ((or (A2g h l) (B2g h l)) :when (> h 100) 1) ((or (A2g h l2) (B2g h l2)) :when (> h 5) 2) (_ 3))))\n", "(def guard-shadow-irref ((o i64) (n i64)) -> (i64 (or (= result 0) (= result n)))\n", "  (requires (and (>= n 2000) (< n 3000)))\n", "  (match o (n :when (> n 1000) 0) (_ n)))\n", "(def guard-shadow-struct ((p Pt2) (x i64)) -> (i64 (or (= result 0) (= result x)))\n", "  (requires (and (>= x 2000) (< x 3000)))\n", "  (match p ((Pt2 x y) :when (> x 1000) 0) (_ x)))\n", "(def guard-shadow-nested ((a (Opt i64)) (b (Opt i64)) (n i64)) -> (i64 (or (= result 0) (= result n)))\n", "  (requires (and (>= n 2000) (< n 3000)))\n", "  (match a ((OSome n) :when (match b ((OSome n) :when (> n 1000) t) (_ nil)) 0) ((OSome _) n) ((ONone) 0)))\n", "(def guard-shadow-aval (o n) (match o (n :when (> n 1000) 0) (_ n)))\n", "(law guard-shadow-aval-fall () (guard-shadow-aval 7 2500) 2500)\n", "(law guard-shadow-aval-hit () (guard-shadow-aval 1500 2500) 0)\n", "(def guard-shadow-aval-or (o n) (match o ((or (cons n _) (vec n _)) :when (> n 1000) 0) (_ n)))\n", "(law guard-shadow-aval-or-fall () (guard-shadow-aval-or (cons 7 9) 2500) 2500)\n", "(law guard-shadow-aval-or-hit () (guard-shadow-aval-or (cons 1500 9) 2500) 0)\n", "(def guard-let-rhs ((x i64)) -> (i64 (>= result 20))\n", "  (let ((v (match x (a :when (> a 100) 1) (_ 2)))) (if (= v 2) 20 30)))\n", "(def guard-outer-scrut ((x i64)) -> (i64 (>= result 10))\n", "  (match (match x (a :when (> a 100) 1) (_ 2)) (1 10) (_ 20)))\n", "(def guard-take-pos ((xs Lst)) -> (i64 (>= result 0))\n", "  (match xs ((Empty) 0) ((Link h tl) :when (> h 0) (+ 1 (guard-take-pos tl))) ((Link _ _) 0)))\n", "(def guard-take-pos-rec ((xs Lst)) -> i64\n", "  (match xs ((Empty) 0) ((Link h tl) :when (> h 0) (+ h (guard-take-pos-rec tl))) ((Link _ tl) (guard-take-pos-rec tl))))\n", "(data Tree3g (Leaf3g) (NodeAg (v i64) (s Tree3g)) (NodeBg (s Tree3g)))\n", "(def guard-count-a ((tr Tree3g)) -> (i64 (>= result 0))\n", "  (match tr ((Leaf3g) 0) ((NodeAg v s) :when (> v 0) (+ 1 (guard-count-a s))) ((NodeAg _ _) 0) ((NodeBg _) 0)))\n", "(def guard-count-a-rec ((tr Tree3g)) -> i64\n", "  (match tr ((Leaf3g) 0) ((NodeAg v s) :when (> v 0) (+ 1 (guard-count-a-rec s))) ((NodeAg _ s) (guard-count-a-rec s)) ((NodeBg s) (guard-count-a-rec s))))\n", "(def guard-cd ((m i64) (n i64)) -> (i64 (= result 0))\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (match m (k :when (> k 100) 0) (_ (if (> n 0) (guard-cd m (- n 1)) 0))))\n", "(def u8-ref-set ((buf !u8-vec) (b i64)) -> i64 (requires (and (> (u8-vec-len buf) 0) (>= b 0) (<= b 255))) (ensures (= result b)) (u8-vec-ref (u8-vec-set buf 0 b) 0))\n", "(def i32-ref-set ((buf !i32-vec) (v i64)) -> i64 (requires (and (> (i32-vec-len buf) 0) (>= v -2147483648) (<= v 2147483647))) (ensures (= result v)) (i32-vec-ref (i32-vec-set buf 0 v) 0))\n")
}

// Types-audit negatives refused at extraction: equal/eq and two-unvalidated arithmetic on payloads/fields/bools,
// catch-all arms and `len` on unvalidated values, compiler-split refinements mentioning `result` (V-03), literal
// patterns (F1) and struct patterns (F3) on unvalidated values.
func xalStTaExtractNegs() any {
	return []any{
		"(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
		"(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
		"(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
		"(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
		"(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
		"(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
		"(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
		"(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match v (0 1) (_ 1)))))",
		"(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
		"(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
		"(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
		"(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
		"(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
		"(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
		"(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
		"(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 1)) (if (equal (Bx-val b) (Bx-val b)) 1 0))",
		"(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome n) (if (= n n) 1 0))))",
		"(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64)) (p (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome a) (match p ((ONone) 1) ((OSome b) (if (= (+ a b) (+ b a)) 1 0))))))",
		"(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
		"(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
		"(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
		"(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
		"(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
		"(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
		"(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
		"(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
		"(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
		"(struct (Bx a) (val a)) (def f ((b (Bx str))) -> (i64 (>= result 0)) (len (Bx-val b)))",
		"(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
		"(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
		"(data (Result o e) (Ok (v o)) (Err (e e))) (data (Opt a) (ONone) (OSome (val a))) (def f ((x i64)) -> (Opt (Result i64 str)) (ONone))",
		"(def boom ((m i64) (n i64)) -> (i64 (= result result)) (match m (n :when (= n 0) 0) (_ (/ 10 n))))",
		"(struct Pt (x i64) (y i64)) (def boom2 ((p Pt) (x i64)) -> (i64 (= result result)) (match p ((Pt x y) :when (= x 0) 0) (_ (/ 10 x))))",
	}
}

// Negatives that extract but whose spec theorem the Lean kernel must refute: no fix61 range on payloads or generic
// fields (V-02/V-05), decreases measures that are not provably non-negative on entry (V-06), a guarded `or` clause
// retried per alternative (F2, typed and AVal/law models), no integer identity on two unvalidated ints (F1), and
// shadowed `:when` guard continuations in typed and AVal models (single arm, unguarded-first, irrefutable var/struct,
// scrutinee shadowing, and guarded `(or ...)` groups).
func xalStTaKernelNegs() any {
	return []any{
		"(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
		"(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
		"(def g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0))) (law g-59 () (g (list 5 9)) 9)",
		"(data (Opt a) (ONone) (OSome (val a))) (def pick ((o (Opt i64)) (n i64)) -> (i64 (<= result 1000)) (requires (and (>= n 2000) (< n 3000))) (match o ((OSome n) :when (> n 1000) 0) ((OSome _) n) ((ONone) 0)))",
		"(data (Opt a) (ONone) (OSome (val a))) (def pick2 ((o (Opt i64)) (n i64)) -> (i64 (<= result 1000)) (requires (and (>= n 2000) (< n 3000))) (match o ((ONone) 0) ((OSome n) :when (> n 1000) 0) ((OSome _) n)))",
		"(data Lst (Nl) (Cns (h i64) (tl Lst))) (def f () -> (i64 (= result 2)) (let ((l (Cns 5 (Cns 6 (Nl))))) (match l ((Cns h l) :when (> h 100) 1) ((Cns h l2) :when (> h 5) 2) (_ 3))))",
		"(data T2 (A2 (h i64) (tt T2)) (B2 (h i64) (tt T2)) (E2)) (def k () -> (i64 (= result 2)) (let ((l (A2 5 (B2 6 (E2))))) (match l ((or (A2 h l) (B2 h l)) :when (> h 100) 1) ((or (A2 h l2) (B2 h l2)) :when (> h 5) 2) (_ 3))))",
		"(def f ((o i64) (n i64)) -> (i64 (<= result 1000)) (requires (and (>= n 2000) (< n 3000))) (match o (n :when (> n 1000) 0) (_ n)))",
		"(struct Pt (x i64) (y i64)) (def spick ((p Pt) (x i64)) -> (i64 (<= result 1000)) (requires (and (>= x 2000) (< x 3000))) (match p ((Pt x y) :when (> x 1000) 0) (_ x)))",
		"(def k (o n) (match o (n :when (> n 1000) 0) (_ n))) (law k-capture () (k 7 2500) 7)",
		"(def ko (o n) (match o ((or (cons n _) (vec n _)) :when (> n 1000) 0) (_ n))) (law ko-capture () (ko (cons 7 9) 2500) 7)",
		"(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
		"(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 0)) (match o ((ONone) 0) ((OSome n) (if (> n 1152921504606846975) 1 0))))",
		"(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 0)) (if (> (Bx-val b) 1152921504606846975) 1 0))",
		"(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
		"(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
		"(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
		"(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)",
	}
}

// Writes one Lean file per kernel negative -> (cons jobs keys); a key is nil when the source failed to extract
// (the finish step requires every kernel negative to reach, and be refuted by, the kernel).
// !caps: !fs
func xalStTaPrepNegs(srcs any, tmpDir any, idx any, usePre any, jobs any, keys any) any {
	if (srcs == nil) {
		return alCons(reverse(jobs), reverse(keys))
	} else {
		pr := xalParseLisp(alHead(srcs))
		if (alHead(pr) == nil) {
			return xalStTaPrepNegs(alTail(srcs), tmpDir, alWrap((idx + 1)), usePre, jobs, alCons(nil, keys))
		} else {
			ok, code, _dc, _lc := xalTranslateProgramOpts(alTail(pr), alCat("TaNeg", alStr(idx)), usePre)
			if (ok == nil) {
				return xalStTaPrepNegs(alTail(srcs), tmpDir, alWrap((idx + 1)), usePre, jobs, alCons(nil, keys))
			} else {
				key := alCat("types_audit_neg", alStr(idx))
				path := alCat(tmpDir, "/", key, ".lean")
				writeFile(path, code)
				return xalStTaPrepNegs(
					alTail(srcs),
					tmpDir,
					alWrap((idx + 1)),
					usePre,
					alCons([]any{key, path}, jobs),
					alCons(alCons(key, path), keys),
				)
			}
		}
	}
}

// Did the kernel refute every kernel negative with a genuine proof failure (not a parse or elaboration error)?
// !caps: !exec
func xalStTaNegsRefutedP(leanBin any, tmpDir any, resMap any, keys any, usePre any) any {
	if (keys == nil) {
		return true
	} else if (alHead(keys) == nil) {
		return nil
	} else {
		kp := alHead(keys)
		rx := xalStGetLeanRes(leanBin, tmpDir, resMap, alHead(kp), alTail(kp), usePre)
		all := alCat(nth(1, rx), "\n", nth(2, rx))
		return alAnd(
			(!(nth(0, rx) == 0)),
			func() any {
				return alAnd(
					xalStrContainsP(all, "error"),
					func() any {
						return alAnd(
							xalStErrKindsOk(all),
							func() any {
								return xalStTaNegsRefutedP(leanBin, tmpDir, resMap, alTail(keys), usePre)
							},
						)
					},
				)
			},
		)
	}
}

// Prepares the types-audit soundness suite: the positive Lean file, one file per kernel negative, and the
// extraction-time rejection check.
// !caps: !fs
func xalStPrepTypesAudit(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		exRej := xalStAllRejectedP(xalStTaExtractNegs())
		pres := xalParseLisp(xalStTaPosSrc())
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "TypesAuditTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, alCat("positive suite failed to extract: ", leanCode)}
			} else {
				ppath := alCat(tmpDir, "/types_audit.lean")
				hasSpecs := alAnd(
					xalStrContainsP(leanCode, "theorem opt_clamp_spec"),
					func() any {
						return alAnd(
							xalStrContainsP(leanCode, "theorem nr_dec_spec"),
							func() any {
								return alAnd(
									xalStrContainsP(leanCode, "theorem down_spec"),
									func() any {
										return alAnd(
											xalStrContainsP(leanCode, "theorem res_or_spec"),
											func() any {
												return alAnd(
													xalStrContainsP(leanCode, "theorem pt2_x0_spec"),
													func() any {
														return alAnd(
															xalStrContainsP(leanCode, "theorem or_guard_twin_spec"),
															func() any {
																return alAnd(
																	xalStrContainsP(leanCode, "theorem u8_ref_set_spec"),
																	func() any {
																		return alAnd(
																			xalStrContainsP(leanCode, "theorem i32_ref_set_spec"),
																			func() any {
																				return alAnd(
																					xalStrContainsP(leanCode, "theorem or_guard_multi_spec"),
																					func() any {
																						return alAnd(
																							xalStrContainsP(leanCode, "theorem law_or_guard_g_59"),
																							func() any {
																								return alAnd(
																									xalStrContainsP(leanCode, "theorem opt_diff_spec"),
																									func() any {
																										return alAnd(
																											xalStrContainsP(leanCode, "theorem guard_shadow_pick_spec"),
																											func() any {
																												return alAnd(
																													xalStrContainsP(leanCode, "theorem guard_shadow_ung_first_spec"),
																													func() any {
																														return alAnd(
																															xalStrContainsP(leanCode, "theorem guard_shadow_scrut_spec"),
																															func() any {
																																return alAnd(
																																	xalStrContainsP(leanCode, "theorem guard_shadow_or_spec"),
																																	func() any {
																																		return alAnd(
																																			xalStrContainsP(leanCode, "theorem guard_shadow_irref_spec"),
																																			func() any {
																																				return alAnd(
																																					xalStrContainsP(leanCode, "theorem guard_shadow_struct_spec"),
																																					func() any {
																																						return alAnd(
																																							xalStrContainsP(leanCode, "theorem guard_shadow_nested_spec"),
																																							func() any {
																																								return alAnd(
																																									xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_fall"),
																																									func() any {
																																										return alAnd(
																																											xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_hit"),
																																											func() any {
																																												return alAnd(
																																													xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_or_fall"),
																																													func() any {
																																														return alAnd(
																																															xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_or_hit"),
																																															func() any {
																																																return alAnd(
																																																	xalStrContainsP(leanCode, "theorem guard_let_rhs_spec"),
																																																	func() any {
																																																		return alAnd(
																																																			xalStrContainsP(leanCode, "theorem guard_outer_scrut_spec"),
																																																			func() any {
																																																				return alAnd(
																																																					xalStrContainsP(leanCode, "theorem guard_take_pos_spec"),
																																																					func() any {
																																																						return alAnd(
																																																							xalStrContainsP(leanCode, "def guard_take_pos_rec_typed"),
																																																							func() any {
																																																								return alAnd(
																																																									xalStrContainsP(leanCode, "theorem guard_count_a_spec"),
																																																									func() any {
																																																										return alAnd(
																																																											xalStrContainsP(leanCode, "def guard_count_a_rec_typed"),
																																																											func() any {
																																																												return xalStrContainsP(leanCode, "theorem guard_cd_spec")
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
									},
								)
							},
						)
					},
				)
				noSorrySrc := (!(alTruthy(xalStrContainsP(leanCode, "sorry"))))
				nr := func() any {
					writeFile(ppath, leanCode)
					return xalStTaPrepNegs(xalStTaKernelNegs(), tmpDir, 0, usePre, nil, nil)
				}()
				return []any{
					alSym("run"),
					alCons([]any{"types_audit", ppath}, alHead(nr)),
					[]any{ppath, dcnt, noSorrySrc, hasSpecs, exRej, alTail(nr)},
				}
			}
		}
	}
}

// Checks the types-audit suite: positive specs kernel-proved without sorry, every extraction negative refused, and
// every kernel negative refuted by the Lean kernel.
// !caps: (!io !exec)
func xalStFinishTypesAudit(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("types-audit-v01-v10-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("types-audit-v01-v10-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		ppath := alAt(st, 0)
		dcnt := alAt(st, 1)
		noSorrySrc := alAt(st, 2)
		hasSpecs := alAt(st, 3)
		exRej := alAt(st, 4)
		nkeys := alAt(st, 5)
		rx := xalStGetLeanRes(leanBin, tmpDir, resMap, "types_audit", ppath, usePre)
		rc := nth(0, rx)
		out := nth(1, rx)
		err := nth(2, rx)
		noSorryAx := xalStNoSorryAxP(out, err)
		kernOk := xalStTaNegsRefutedP(leanBin, tmpDir, resMap, nkeys, usePre)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					noSorrySrc,
					func() any {
						return alAnd(
							noSorryAx,
							func() any {
								return alAnd(hasSpecs, func() any { return alAnd(exRej, func() any { return kernOk }) })
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"types-audit-v01-v10-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 defuns=", alStr(dcnt), " extract_rejected=", alStr(xalProperListLen(xalStTaExtractNegs())), " kernel_refuted=", alStr(xalProperListLen(nkeys))) }; return alCat("rc=", alStr(rc), " has_specs=", func() any { if alTruthy(hasSpecs) { return "t" }; return "nil" }(), " extract_rejected=", func() any { if alTruthy(exRej) { return "t" }; return "nil" }(), " kernel_refuted=", func() any { if alTruthy(kernOk) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Positive T7 typing & effect parity source exercised under live Lean 4.36.0 kernel verification.
func xalStT7PosSrc() any {
	return alCat("(type Score i64)\n", "(type OptScore (? Score))\n", "(type PairTup (tuple Score str))\n", "(type PureUnary (fn (Score) Score !pure))\n", "(module T7Mod\n", "  (export MOpt MTup use-mod)\n", "  (type MOpt (? i64))\n", "  (type MTup (tuple i64 str))\n", "  (def (use-mod !e) ((o (? MOpt)) (p MTup)) -> (tuple i64 str) !e\n", "    (if (null o) p (vec o \"ok\"))))\n", "(import T7Mod :as tm)\n", "(struct OptWrap (val (? (? Score))) (pair PairTup))\n", "(def opt-or ((x (? Score)) (d Score)) -> Score\n", "  (if (null x) d x))\n", "(def opt-collapse ((x (? (? i64))) (y (? OptScore))) -> (? (list i64))\n", "  (if (null x) (if (null y) nil (list y)) (list x)))\n", "(def mk-tup ((n Score) (s str)) -> (tuple Score str)\n", "  (vec n s))\n", "(def tup-first ((p PairTup)) -> Score\n", "  (vec-ref p 0))\n", "(def tup-singleton ((n i64)) -> (tuple i64)\n", "  (vec n))\n", "(def keep-fn-empty ((f (fn (i64) i64 ())) (x i64)) -> i64 (+ x 1))\n", "(def keep-fn-pure ((f (fn (i64) i64 !pure)) (x i64)) -> i64 (+ x 2))\n", "(def keep-fn-alias ((f PureUnary) (x Score)) -> Score (+ x 3))\n", "(def (apply-e a !e) ((f (fn (a) a !e)) (x a)) -> a !e x)\n", "(def (bump-e !e) ((x i64)) -> i64 !e (+ x 1))\n", "(def- (local-e !e) ((x i64)) -> i64 !e (+ x 2))\n", "(defun (legacy-e a !e) ((x a)) -> a !e x)\n", "(defun-local (legacy-loc-e !e) ((x i64)) -> i64 !e (+ x 3))\n", "(def (eff-io-e !e) ((x i64)) -> i64 (!io !e) (print x) x)\n", "(def spawn-job ((x i64)) -> (future i64) !actors (future x))\n", "(def wait-job ((h future)) -> i64 !actors (force h))\n", "(def lam-val () -> (fn (i64 any) i64 !pure)\n", "  (lambda ((x i64) y) -> i64 (+ x y)))\n", "(def lam-apply ((a i64) (b i64)) -> i64\n", "  ((lambda ((x i64) y) -> i64 (+ x y)) a b))\n", "(def lam-untyped-ret ((a i64) (b i64)) -> i64\n", "  ((lambda ((x Score) y) (+ x y)) a b))\n", "(def ret-mv ((x i64) (y i64)) -> (values i64 i64)\n", "  (let ((s (+ x y))) s))\n", "(def use-bind ((x i64) (y i64)) -> i64\n", "  (bind ((a i64) (b i64)) (values x y) (+ a b)))\n", "(def use-mvlet-mixed ((x Score) (y i64)) -> i64\n", "  (mv-let ((a Score) b) (values x y) (+ a b)))\n", "(def use-mod-call ((o (? i64))) -> (tuple i64 str)\n", "  (tm/use-mod o (vec 0 \"none\")))\n", "(def c2-tup-len ((p (tuple i64 i64))) -> i64 0)\n", "(def c3-bind-noguard (x) (bind ((a i64)) (values x) 42))\n", "(def c4-opt-ret (x) -> (? i64) x)\n", "(struct RawPt (x i64) (y i64))\n", "(def raw-pt-get ((p RawPt)) -> i64 (rawpt-x p))\n", "(def raw-pt-vec ((v vec)) -> i64 (vec-len v))\n", "(def raw-tup3 ((p (tuple sym i64 i64))) -> i64 0)\n")
}

// Negative T7 syntax, uniqueness, effect-scope, impurity, and fail-closed contract checks.
func xalStT7NegSrcs() any {
	return []any{
		"(def bad-q1 ((x (? !vec))) -> i64 0)",
		"(def bad-q2 ((x (? (!vec i64)))) -> i64 0)",
		"(type UV (!vec i64)) (def bad-q3 ((x (? UV))) -> i64 0)",
		"(type UV (!vec i64)) (def bad-q4 ((x (? (? UV)))) -> i64 0)",
		"(def bad-t1 ((x (tuple i64 !vec))) -> i64 0)",
		"(def bad-t2 ((x (tuple (!vec i64)))) -> i64 0)",
		"(type UV (!vec i64)) (def bad-t3 ((x (tuple i64 UV))) -> i64 0)",
		"(def bad-f1 ((x (future !vec))) -> i64 !actors 0)",
		"(def bad-f2 ((x (future (!vec i64)))) -> i64 !actors 0)",
		"(type UV (!vec i64)) (def bad-f3 ((x (future UV))) -> i64 !actors 0)",
		"(def bad-a1 ((x (tuple))) -> i64 0)",
		"(def bad-a2 ((x tuple)) -> i64 0)",
		"(def bad-a3 ((x ?)) -> i64 0)",
		"(def bad-a4 ((x (?))) -> i64 0)",
		"(def bad-a5 ((x (? i64 str))) -> i64 0)",
		"(def bad-a6 () -> (values) 0)",
		"(def bad-a7 ((x (future))) -> i64 !actors 0)",
		"(def bad-a8 ((x (future i64 str))) -> i64 !actors 0)",
		"(struct BadQ (x ?))",
		"(struct BadT (x tuple))",
		"(type BadTA1 ?)",
		"(type BadTA2 tuple)",
		"(type BadTA3 (tuple))",
		"(type BadTA4 (values))",
		"(type BadTA5 (? i64 str))",
		"(type BadTA6 (future i64 str))",
		"(def bad-l1 () (lambda ((v !vec)) v))",
		"(def bad-l2 () (lambda ((v (!vec i64))) v))",
		"(type UV (!vec i64)) (def bad-l3 () (lambda ((v UV)) v))",
		"(def bad-l4 () (lambda ((x i64)) -> i64))",
		"(def bad-l5 () (lambda ((x i64) x) x))",
		"(def bad-l6 () (lambda ((x UnknownT)) x))",
		"(def bad-l7 () (lambda ((x i64)) -> UnknownT x))",
		"(def bad-l8 ((x i64)) -> i64 ((lambda ((a i64)) a) x x))",
		"(def bad-b1 ((x i64)) -> i64 (bind ((v !vec)) (values x) 0))",
		"(def bad-b2 ((x i64)) -> i64 (mv-let ((v (!vec i64))) (values x) 0))",
		"(type UV (!vec i64)) (def bad-b3 ((x i64)) -> i64 (bind ((v UV)) (values x) 0))",
		"(def bad-b4 ((x i64)) -> i64 (bind ((a UnknownT)) (values x) 0))",
		"(def bad-e1 ((x i64)) -> i64 !e x)",
		"(def (bad-e2 !e1) ((x i64)) -> i64 (!e1 !e2) x)",
		"(def bad-e3 ((f (fn (i64) i64 !e))) -> i64 0)",
		"(def (bad-e4 !e1) ((f (fn (i64) i64 !e2))) -> i64 !e1 0)",
		"(def bad-e5 ((f (fn (i64) i64 (!io !e)))) -> i64 !io 0)",
		"(def bad-e6 ((f (fn (i64) i64 (!pure !io)))) -> i64 !io 0)",
		"(type BadE7 (fn (i64) i64 !e))",
		"(struct (BadE8 !e) (x i64))",
		"(data (BadE9 !e) (MkE9 (x i64)))",
		"(type (BadE10 !e) i64)",
		"(def (bad-e11 !io) ((x i64)) -> i64 x)",
		"(def (bad-e12 !pure) ((x i64)) -> i64 x)",
		"(def (bad-e13 !vec) ((x i64)) -> i64 x)",
		"(def (bad-e14 !e !e) ((x i64)) -> i64 !e x)",
		"(def (bad-e15 !) ((x i64)) -> i64 x)",
		"(def bad-imp1 ((h future)) -> i64 0)",
		"(def bad-imp2 ((h (future i64))) -> i64 0)",
		"(def bad-imp3 () -> (future i64) nil)",
		"(type MFut (future i64)) (def bad-imp4 ((h MFut)) -> i64 0)",
		"(struct BadFutS (h (future i64)))",
		"(data BadFutD (MkF (h future)))",
		"(def bad-imp5 ((x i64)) -> i64 (let (((h (future i64)) x)) 0))",
		"(def bad-imp6 ((x i64)) -> i64 (bind ((h (future i64))) (values x) 0))",
		"(def bad-imp7 () (lambda ((h (future i64))) 0))",
		"(def (eff-io-e !e) ((x i64)) -> i64 (!io !e) (print x) x) (def bad-imp8 ((x i64)) -> i64 (eff-io-e x))",
		"(def (bad-imp9 !e) ((f (fn (i64) i64 (!io !e))) (x i64)) -> i64 !e x)",
		"(def bad-imp10 ((f (fn (i64) i64 !io)) (x i64)) -> i64 x)",
		"(struct BadImpS (f (fn (i64) i64 !io)))",
		"(def bad-c1 ((x (? i64))) -> i64 (ensures (>= result 0)) 0)",
		"(def bad-c2 ((p (tuple i64 str))) -> i64 (ensures (>= result 0)) 0)",
		"(def bad-h4-1 () (bind ((a nil)) (values 1) a))",
		"(def bad-h4-2 () ((lambda ((x nil)) x) 1))",
		"(def bad-h4-3 () (let (((x nil) 1)) x))",
		"(def bad-h4-4 () (lambda (x) -> nil x))",
		"(def bad-h4-5 () (let (((x _) 1)) x))",
		"(def bad-m5-1 () (bind ((a i64) (a i64)) (values 1 2) a))",
		"(def bad-m5-2 () (bind (a A) (values 1 2) a))",
		"(def bad-m5-3 () (mv-let ((a i64) (a str)) (values 1 \"x\") a))",
		"(struct ? (x i64))",
		"(struct tuple (x i64))",
		"(data future (Mk))",
		"(struct !bad (x i64))",
		"(struct || (x i64))",
		"(data (tuple a) (Mk (x a)))",
		"(def bad-l7-1 () (lambda (x) -> !vec x))",
		"(def bad-l7-2 () (lambda (x) -> (!vec i64) x))",
		"(type UV (!vec i64)) (def bad-l7-3 () (lambda (x) -> UV x))",
		"(def bad-g2 () (lambda ((f (fn (i64) i64))) f))",
		"(def bad-g3 () (lambda (x) -> (fn (i64) i64) x))",
	}
}

// T7 bogus laws (C1 closures, C2 length-only tuples & raw structs, C3 unguarded bind, C4 def/struct/data guards, H3 lambda guards, FMFix CRITICAL-1/2 rawStruct & lambda unification) that Lean 4.36.0 must refute.
func xalStT7KernelNegs() any {
	return []any{
		"(law distinct-lambdas-equal () (lambda (x) (+ x 1)) (lambda (y) (* y 999)))",
		"(def mk-adder (k) (lambda (x) (+ x k))) (law distinct-closures-equal () (mk-adder 1) (mk-adder 2))",
		"(def f ((p (tuple i64 i64))) -> i64 0) (law bogus-c2-tup-elem () (not (equal (f (vec \"not-an-int\" 99)) 0)) t)",
		"(law bogus-c2-lam-tup-elem () (not (equal ((lambda ((p (tuple i64 i64))) 0) (vec \"not-an-int\" 99)) 0)) t)",
		"(struct RPt (x i64) (y i64)) (def f ((p (tuple sym i64 i64))) -> i64 0) (law bogus-c2-raw-tup () (equal (f (make-rpt 1 2)) 0) t)",
		"(def f (x) (bind ((a i64)) (values x) 42)) (law bogus-c3-bind-trap () (not (equal (f \"bad\") 42)) t)",
		"(def f ((x (? i64))) -> i64 0) (law bogus-c4-opt-str () (equal (f \"bad\") 0) t)",
		"(def f ((x (? i64))) -> i64 0) (law bogus-c4-opt-big () (equal (f 1152921504606846976) 0) t)",
		"(def f (x) -> (? i64) x) (law bogus-c4-ret-opt-big () (equal (f 1152921504606846976) 1152921504606846976) t)",
		"(def f ((p (tuple i64 str))) -> i64 0) (law bogus-c4-tup-len () (equal (f (vec 1)) 0) t)",
		"(struct BoxOpt (v (? i64))) (law bogus-c4-struct-opt-str () (boxopt-p (make-boxopt \"bad\")) t)",
		"(struct BoxOpt (v (? i64))) (law bogus-c4-struct-opt-big () (boxopt-p (make-boxopt 1152921504606846976)) t)",
		"(data OptBox (MkOpt (v (? i64)))) (law bogus-c4-data-opt () (equal (match (MkOpt \"bad\") ((MkOpt v) 1) (_ 0)) 1) t)",
		"(def f ((p pvec)) -> i64 0) (law bogus-c4-pvec () (equal (f (vec 1 2)) 0) t)",
		"(def f ((g (fn (i64) i64))) -> i64 0) (law bogus-c4-fn () (equal (f nil) 0) t)",
		"(law bogus-lam-str () ((lambda ((x str)) x) 42) 42)",
		"(law bogus-lam-ret-str () ((lambda (x) -> str x) 42) 42)",
		"(law bogus-lam-opt () ((lambda ((x (? i64))) x) \"bad\") \"bad\")",
		"(law bogus-lam-opt-ovf () ((lambda ((x (? i64))) x) 1152921504606846976) 1152921504606846976)",
		"(law bogus-lam-tup () ((lambda ((x (tuple i64 str))) x) 42) 42)",
		"(struct RPt (x i64) (y i64)) (def f ((p RPt)) -> i64 (rpt-x p)) (law bogus-fm1-raw-param () (equal (f (vec '__struct_rpt 1 2)) 1) t)",
		"(struct RPt (x i64) (y i64)) (def f ((p (? RPt))) -> i64 (if (null p) 0 (rpt-x p))) (law bogus-fm1-raw-opt-param () (equal (f (vec '__struct_rpt 1 2)) 1) t)",
		"(struct RPt (x i64) (y i64)) (def f (p) -> RPt p) (law bogus-fm1-raw-ret () (equal (f (vec '__struct_rpt 1 2)) (vec '__struct_rpt 1 2)) t)",
		"(struct RPt (x i64) (y i64)) (def f (p) -> (? RPt) p) (law bogus-fm1-raw-opt-ret () (equal (f (vec '__struct_rpt 1 2)) (vec '__struct_rpt 1 2)) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-fm1-raw-get () (equal (rpt-x (vec '__struct_rpt 1 2)) 1) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-fm1-raw-upd () (equal (rpt-x (rpt-with-x (vec '__struct_rpt 1 2) 9)) 9) t)",
		"(struct FPt (x f64) (y f64)) (def f ((p FPt)) -> i64 0) (law bogus-fm1-rawf64-param () (equal (f (vec '__struct_fpt (f32-vec-ref (f32-vec-make 1 1) 0) (f32-vec-ref (f32-vec-make 1 2) 0))) 0) t)",
		"(struct FPt (x f64) (y f64)) (def f ((p (tuple sym f64 f64))) -> i64 0) (law bogus-fm1-rawf64-tup () (equal (f (make-fpt (f32-vec-ref (f32-vec-make 1 1) 0) (f32-vec-ref (f32-vec-make 1 2) 0))) 0) t)",
		"(struct FPt (x f64) (y f64)) (law bogus-fm1-rawf64-get (a b) (fpt-x (vec '__struct_fpt a b)) a)",
		"(struct FPt (x f64) (y f64)) (law bogus-fm1-rawf64-upd (a b) (fpt-with-x (vec '__struct_fpt a b) b) (vec '__struct_fpt b b))",
		"(struct RPt (x i64) (y i64)) (def f ((p (tuple sym i64 i64))) -> i64 0) (law bogus-fm1-vset-keep-raw () (equal (f (vec-set (make-rpt 1 2) 1 9)) 0) t)",
		"(struct RPt (x i64) (y i64)) (def f ((p RPt)) -> i64 0) (law bogus-fm1-vset-widen-slot0 () (equal (f (vec-set (make-rpt 1 2) 0 '__struct_rpt)) 0) t)",
		"(struct RPt (x i64) (y i64)) (def f ((p RPt)) -> i64 0) (law bogus-fm1-vset-widen-ovf () (equal (f (vec-set (make-rpt 1 2) 1 9223372036854775808)) 0) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-fm2-lam-raw-tup () (equal ((lambda ((p (tuple sym i64 i64))) 0) (make-rpt 1 2)) 0) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-fm2-lam-opt-raw-tup () (equal ((lambda ((p (? (tuple sym i64 i64)))) 0) (make-rpt 1 2)) 0) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-fm2-lam-ret-raw-tup () (equal ((lambda (x) -> (tuple sym i64 i64) x) (make-rpt 1 2)) (make-rpt 1 2)) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-fm2-lam-raw-param () (equal ((lambda ((p RPt)) 0) (vec '__struct_rpt 1 2)) 0) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-fm2-lam-raw-ret () (equal ((lambda (x) -> RPt x) (vec '__struct_rpt 1 2)) (vec '__struct_rpt 1 2)) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-r12-raw-pred () (rpt-p (vec '__struct_rpt 1 2)) t)",
		"(struct RPt (x i64) (y i64)) (law bogus-r12-raw-match () (equal (match (vec '__struct_rpt 1 2) ((RPt x y) (+ x y)) (_ -1)) 3) t)",
	}
}

// Writes one Lean file per T7 kernel-refutation negative -> `(cons jobs keys)` for parallel kernel checking.
// !caps: !fs
func xalStT7PrepNegs(srcs any, tmpDir any, idx any, usePre any, jobs any, keys any) any {
	if (srcs == nil) {
		return alCons(reverse(jobs), reverse(keys))
	} else {
		pr := xalParseLisp(alHead(srcs))
		if (alHead(pr) == nil) {
			return xalStT7PrepNegs(alTail(srcs), tmpDir, alWrap((idx + 1)), usePre, jobs, alCons(nil, keys))
		} else {
			ok, code, _dc, _lc := xalTranslateProgramOpts(alTail(pr), alCat("T7Neg", alStr(idx)), usePre)
			if (ok == nil) {
				return xalStT7PrepNegs(alTail(srcs), tmpDir, alWrap((idx + 1)), usePre, jobs, alCons(nil, keys))
			} else {
				key := alCat("t7_neg_", alStr(idx))
				path := alCat(tmpDir, "/", key, ".lean")
				writeFile(path, code)
				return xalStT7PrepNegs(
					alTail(srcs),
					tmpDir,
					alWrap((idx + 1)),
					usePre,
					alCons([]any{key, path}, jobs),
					alCons(alCons(key, path), keys),
				)
			}
		}
	}
}

// Prepares the T7 typing & effect parity self-test: checks extraction rejections, positive Lean file, and kernel negatives.
// !caps: !fs
func xalStPrepT7Types(leanBin any, tmpDir any, usePre any) any {
	negs := xalStT7NegSrcs()
	allRej := xalStAllRejectedP(negs)
	rejCnt := xalProperListLen(negs)
	pres := xalParseLisp(xalStT7PosSrc())
	if (allRej == nil) {
		return []any{alSym("done"), nil, "T7 negative parity case was not rejected"}
	} else if (alHead(pres) == nil) {
		return []any{alSym("done"), nil, alTail(pres)}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		ok, leanCode, dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "T7ParityTest", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, alCat("T7 positive suite failed to extract: ", leanCode)}
		} else {
			p := alCat(tmpDir, "/t7_parity.lean")
			full := alCat(leanCode, "\ntheorem st_t7_eval :\n", "    T7ParityTest.opt_or .nil (.int 9) = .int 9 ∧\n", "    T7ParityTest.opt_or (.int 5) (.int 9) = .int 5 ∧\n", "    T7ParityTest.opt_collapse (.int 3) .nil = .pair (.int 3) .nil ∧\n", "    T7ParityTest.opt_collapse .nil (.int 4) = .pair (.int 4) .nil ∧\n", "    T7ParityTest.tup_first (T7ParityTest.mk_tup (.int 7) (.str \"hi\")) = .int 7 ∧\n", "    T7ParityTest.tup_singleton (.int 11) = .vec [.int 11] ∧\n", "    T7ParityTest.bump_e (.int 41) = .int 42 ∧\n", "    T7ParityTest.lam_apply (.int 3) (.int 4) = .int 7 ∧\n", "    T7ParityTest.lam_untyped_ret (.int 5) (.int 6) = .int 11 ∧\n", "    T7ParityTest.use_bind (.int 10) (.int 20) = .int 30 ∧\n", "    T7ParityTest.use_mvlet_mixed (.int 12) (.int 30) = .int 42 ∧\n", "    T7ParityTest.use_mod_call (.int 8) = .vec [.int 8, .str \"ok\"] ∧\n", "    T7ParityTest.c2_tup_len (.vec [.str \"not-an-int\", .int 99]) = .int 0 ∧\n", "    T7ParityTest.c3_bind_noguard (.str \"bad\") = .int 42 ∧\n", "    T7ParityTest.c4_opt_ret .nil = .nil ∧\n", "    T7ParityTest.c4_opt_ret (.int 7) = .int 7 ∧\n", "    T7ParityTest.make_rawpt (.int 1) (.int 2) = .rawStruct 0 \"__struct_rawpt\" [.int 1, .int 2] ∧\n", "    T7ParityTest.raw_pt_get (T7ParityTest.make_rawpt (.int 1) (.int 2)) = .int 1 ∧\n", "    T7ParityTest.raw_pt_get (T7ParityTest.aVecSet (T7ParityTest.make_rawpt (.int 1) (.int 2)) (.int 1) (.int 9)) = .int 9 ∧\n", "    T7ParityTest.raw_pt_vec (T7ParityTest.make_rawpt (.int 1) (.int 2)) = .int 3 ∧\n", "    T7ParityTest.raw_tup3 (.vec [.sym \"__struct_rawpt\", .int 1, .int 2]) = .int 0 ∧\n", "    T7ParityTest.raw_tup3 (T7ParityTest.aVecSet (T7ParityTest.make_rawpt (.int 1) (.int 2)) (.int 1) (.str \"bad\")) = .int 0 ∧\n", "    T7ParityTest.rawpt_p (T7ParityTest.make_rawpt (.int 1) (.int 2)) = T7ParityTest.aTrue ∧\n", "    T7ParityTest.rawpt_p (T7ParityTest.make_rawpt (.int 1) (.int 2)) = T7ParityTest.aTrue ∧\n", "    T7ParityTest.rawpt_p (.vec [.sym \"__struct_rawpt\", .int 1, .int 2]) = .nil ∧\n", "    T7ParityTest.aVecLen (T7ParityTest.make_rawpt (.int 1) (.int 2)) = .int 3 ∧\n", "    T7ParityTest.aLen (T7ParityTest.make_rawpt (.int 1) (.int 2)) = .int 3 ∧\n", "    T7ParityTest.aLength (T7ParityTest.make_rawpt (.int 1) (.int 2)) = .int 3 ∧\n", "    T7ParityTest.aVecRef (T7ParityTest.make_rawpt (.int 1) (.int 2)) (.int 0) = .sym \"__struct_rawpt\" ∧\n", "    T7ParityTest.aVecRef (T7ParityTest.make_rawpt (.int 1) (.int 2)) (.int (-1)) = .int 2 ∧\n", "    T7ParityTest.aAt (T7ParityTest.make_rawpt (.int 1) (.int 2)) (.int 1) = .int 1 ∧\n", "    T7ParityTest.aVecGetOr (T7ParityTest.make_rawpt (.int 1) (.int 2)) (.int 5) (.int 99) = .int 99 ∧\n", "    T7ParityTest.make_optwrap .nil (.vec [.int 1, .str \"a\"]) = .vec [.sym \"__struct_optwrap\", .nil, .vec [.int 1, .str \"a\"]] := by decide\n", "theorem st_t7_raw_eq :\n", "    T7ParityTest.aEqual (T7ParityTest.make_rawpt (.int 1) (.int 2)) (.vec [.sym \"__struct_rawpt\", .int 1, .int 2]) = T7ParityTest.aTrue ∧\n", "    T7ParityTest.aEqual (.vec [.sym \"__struct_rawpt\", .int 1, .int 2]) (T7ParityTest.make_rawpt (.int 1) (.int 2)) = T7ParityTest.aTrue ∧\n", "    T7ParityTest.aStr (T7ParityTest.make_rawpt (.int 1) (.int 2)) = .str \"#(__struct_rawpt 1 2)\" := by simp <;> decide +kernel\n", "#print axioms st_t7_eval\n", "#print axioms st_t7_raw_eq\n")
			noSorrySrc := (!(alTruthy(xalStrContainsP(full, "sorry"))))
			noEffIo := (!(alTruthy(xalStrContainsP(leanCode, "def eff_io_e"))))
			noSpawn := (!(alTruthy(xalStrContainsP(leanCode, "def spawn_job"))))
			nr := func() any {
				writeFile(p, full)
				return xalStT7PrepNegs(xalStT7KernelNegs(), tmpDir, 0, usePre, nil, nil)
			}()
			return []any{
				alSym("run"),
				alCons([]any{"t7_parity", p}, alHead(nr)),
				[]any{p, dcnt, rejCnt, noSorrySrc, noEffIo, noSpawn, alTail(nr)},
			}
		}
	}
}

// Checks live Lean 4.36.0 kernel results for the T7 suite (positive proof + all kernel negatives refuted, 0 sorry, 0 warnings).
// !caps: (!io !exec)
func xalStFinishT7Types(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("t7-types-parity-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("t7-types-parity-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		p := alAt(st, 0)
		dcnt := alAt(st, 1)
		rejCnt := alAt(st, 2)
		noSorrySrc := alAt(st, 3)
		noEffIo := alAt(st, 4)
		noSpawn := alAt(st, 5)
		nkeys := alAt(st, 6)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "t7_parity", p, usePre)
		rc := nth(0, ex)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := ((!(alTruthy(xalStrContainsP(out, "warning")))) &&
			(!(alTruthy(xalStrContainsP(err, "warning")))))
		kernOk := xalStTaNegsRefutedP(leanBin, tmpDir, resMap, nkeys, usePre)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					noSorrySrc,
					func() any {
						return alAnd(
							noSorryAx,
							func() any {
								return alAnd(
									noWarn,
									func() any {
										return alAnd(noEffIo, func() any { return alAnd(noSpawn, func() any { return kernOk }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"t7-types-parity-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 defuns=", alStr(dcnt), " rejected=", alStr(rejCnt), " kernel_refuted=", alStr(xalProperListLen(nkeys))) }; return alCat("rc=", alStr(rc), " warn_ok=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " no_eff_io=", func() any { if alTruthy(noEffIo) { return "t" }; return "nil" }(), " no_spawn=", func() any { if alTruthy(noSpawn) { return "t" }; return "nil" }(), " kernel_refuted=", func() any { if alTruthy(kernOk) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Positive Alien source for the Round-6 Lean 4 regression suite: typed `case` (int/str/multi-key/empty-key/default),
// multi-expression `let*` in `ensures`, `cond` bool fallthrough, `Node` ADT variant name, and nested multi-field `(or ...)`.
func xalStR6PosSrc() any {
	return alCat("(data (TreeR6 a) (LeafR6 (v a)) (Node (l (TreeR6 a)) (r (TreeR6 a))))\n", "(def tree-leaf-r6 ((t0 (TreeR6 i64))) -> i64\n", "  (ensures (or (= result 0) (= result 1)))\n", "  (match t0 ((LeafR6 _) 1) ((Node _ _) 0)))\n", "(def case-int-r6 ((n i64)) -> i64\n", "  (ensures (and (>= result 0) (<= result 3)))\n", "  (case n (0 0) ((1 2) 1) (() 99) (3 2) (else 3)))\n", "(def case-str-r6 ((s str)) -> i64\n", "  (ensures (and (>= result 0) (<= result 2)))\n", "  (case s (\"a\" 0) ((\"b\" \"c\") 1) (else 2)))\n", "(def cond-bool-r6 ((x i64)) -> bool\n", "  (ensures (or (equal result t) (equal result nil)))\n", "  (cond ((> x 0) t)))\n", "(def letstar-multi-r6 ((x i64)) -> i64\n", "  (requires (and (>= x 0) (<= x 100)))\n", "  (ensures (let* ((a (+ x 1))) a (= result a)))\n", "  (+ x 1))\n", "(data ColR6 (RedR6) (GreenR6) (BlueR6))\n", "(data WrapR6 (WrR6 (c ColR6) (n i64)))\n", "(def wrap-or-r6 ((w WrapR6)) -> i64\n", "  (ensures (and (>= result 0) (<= result 2)))\n", "  (match w\n", "    ((WrR6 (or RedR6 GreenR6) n) :when (> n 0) 2)\n", "    ((WrR6 (or RedR6 GreenR6) _) 1)\n", "    ((WrR6 BlueR6 _) 0)))\n")
}

// Extraction-time negative cases for Round-6 soundness & exhaustiveness checks.
func xalStR6ExtractNegs() any {
	return []any{
		"(data ColE (RedE) (BlueE)) (data (QuadE a) (MkQE (c a) (d ColE) (u i64) (v i64))) (def evil ((q (QuadE ColE))) -> i64 (ensures (= result 1)) (match q ((MkQE c _ _ _) (match (MkQE c (RedE) 1 0) ((or (MkQE RedE RedE x _) (MkQE BlueE RedE x _) (MkQE _ _ _ x)) x)))))",
		"(data ColE (RedE) (BlueE)) (data (TrioE a) (MkTE (c a) (u i64) (v i64))) (def evil2 ((tr (TrioE ColE))) -> i64 (ensures (= result 1)) (match tr ((MkTE c _ _) (match (MkTE c 1 0) ((or (MkTE RedE x _) (MkTE BlueE x _) (MkTE _ _ x)) x)))))",
		"(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil3 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((or (MkBE RedE) (MkBE BlueE) _) 1)))",
		"(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil4 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((MkBE (or RedE BlueE _)) 1)))",
		"(data ColR6 (RedR6) (GreenR6) (BlueR6)) (data WrapR6 (WrR6 (c ColR6) (n i64))) (def bad-wrap ((w WrapR6)) -> i64 (match w ((WrR6 (or RedR6 GreenR6) _) 1)))",
	}
}

// Prepares the Round-6 Lean 4 soundness & regression suite (positive Lean file + extraction-time negatives).
// !caps: !fs
func xalStPrepR6(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		exRej := xalStAllRejectedP(xalStR6ExtractNegs())
		pres := xalParseLisp(xalStR6PosSrc())
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "R6AuditTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, alCat("R6 positive suite failed to extract: ", leanCode)}
			} else {
				ppath := alCat(tmpDir, "/r6_audit.lean")
				hasSpecs := alAnd(
					xalStrContainsP(leanCode, "theorem tree_leaf_r6_spec"),
					func() any {
						return alAnd(
							xalStrContainsP(leanCode, "theorem case_int_r6_spec"),
							func() any {
								return alAnd(
									xalStrContainsP(leanCode, "theorem case_str_r6_spec"),
									func() any {
										return alAnd(
											xalStrContainsP(leanCode, "theorem cond_bool_r6_spec"),
											func() any {
												return alAnd(
													xalStrContainsP(leanCode, "theorem letstar_multi_r6_spec"),
													func() any {
														return xalStrContainsP(leanCode, "theorem wrap_or_r6_spec")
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
				noSorrySrc := (!(alTruthy(xalStrContainsP(leanCode, "sorry"))))
				writeFile(ppath, leanCode)
				return []any{
					alSym("run"),
					[]any{[]any{"r6_audit", ppath}},
					[]any{ppath, dcnt, noSorrySrc, hasSpecs, exRej},
				}
			}
		}
	}
}

// Checks the Round-6 Lean 4 suite: all positive theorems proved with 0 sorry and every extraction negative refused.
// !caps: (!io !exec)
func xalStFinishR6(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("r6-soundness-and-regressions-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("r6-soundness-and-regressions-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		ppath := alAt(st, 0)
		dcnt := alAt(st, 1)
		noSorrySrc := alAt(st, 2)
		hasSpecs := alAt(st, 3)
		exRej := alAt(st, 4)
		rx := xalStGetLeanRes(leanBin, tmpDir, resMap, "r6_audit", ppath, usePre)
		rc := nth(0, rx)
		out := nth(1, rx)
		err := nth(2, rx)
		noSorryAx := xalStNoSorryAxP(out, err)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					noSorrySrc,
					func() any {
						return alAnd(noSorryAx, func() any { return alAnd(hasSpecs, func() any { return exRej }) })
					},
				)
			},
		)
		return xalStReport(
			"r6-soundness-and-regressions-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 defuns=", alStr(dcnt), " extract_rejected=", alStr(xalProperListLen(xalStR6ExtractNegs()))) }; return alCat("rc=", alStr(rc), " has_specs=", func() any { if alTruthy(hasSpecs) { return "t" }; return "nil" }(), " extract_rejected=", func() any { if alTruthy(exRej) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Positive Alien source for the Wave-8 soundness and codegen suite covering all 7 fixes.
func xalStW8PosSrc() any {
	return alCat("(struct RPtW8 (x i64) (y i64))\n", "(def raw-q-direct (p) (match p ('#(__struct_rptw8 1 2) 'hit) (_ 'miss)))\n", "(def raw-q-nested (p) (match (list p) ('(#(__struct_rptw8 1 2)) 'hit) (_ 'miss)))\n", "(def raw-vl-match (p) (match p (#(__struct_rptw8 1 2) 'hit) (_ 'miss)))\n", "(def veclit-match (x) (match x (#(1 2) 'hit) (_ 'miss)))\n", "(def struct-wrap-ok ((p (struct RPtW8))) -> i64 (rptw8-x p))\n", "(def case-mnorm-ok (x) (case x ((match y (else 1)) 'hit) (else 'miss)))\n", "(def case-mnorm-body (x z) (case x ((match y (else 1)) (match z (else 'body-hit))) (else 'miss)))\n", "(data W8Opt (W8None) (W8Some (v i64)))\n", "(data W8Alt (W8AltNone))\n", "(data W8Col (W8Red) (W8Green) (W8Blue))\n", "(def w8-exhaustive-wild ((x W8Opt)) -> i64\n", "  (ensures (= result 1))\n", "  (match x ((W8None) 1) ((W8Some v) 1) (_ 999)))\n", "(def w8-col-wild ((c W8Col)) -> i64\n", "  (ensures (and (>= result 1) (<= result 3)))\n", "  (match c ((W8Red) 1) ((W8Green) 2) ((W8Blue) 3) (_ 999)))\n", "(def w8-dup-ctor ((x W8Opt)) -> i64\n", "  (ensures (or (= result 1) (= result 3)))\n", "  (match x ((W8None) 1) ((W8None) 2) ((W8Some v) 3)))\n", "(def w8-guarded-fall ((x W8Opt)) -> i64\n", "  (ensures (and (>= result 1) (<= result 3)))\n", "  (match x ((W8None) 1) ((W8Some v) :when (> v 0) 2) (_ 3)))\n", "(def w8-param-fall (x y) (match x ((W8None) 1) (_ y)))\n", "(def w8-guard-param-fall (x y) (match x ((W8Some v) :when (> v 0) v) (_ y)))\n", "(law true-w8-raw-quote () (raw-q-direct (make-rptw8 1 2)) 'hit)\n", "(law true-w8-raw-nested () (raw-q-nested (make-rptw8 1 2)) 'hit)\n", "(law true-w8-raw-veclit () (raw-vl-match (make-rptw8 1 2)) 'hit)\n", "(law true-w8-veclit () (veclit-match (vec 1 2)) 'hit)\n", "(law true-w8-struct-wrap () (struct-wrap-ok (make-rptw8 7 8)) 7)\n", "(law true-w8-case-hit () (case-mnorm-ok '(else 1)) 'hit)\n", "(law true-w8-case-miss () (case-mnorm-ok '(_ 1)) 'miss)\n", "(law true-w8-case-body () (case-mnorm-body '(else 1) 42) 'body-hit)\n", "(law true-w8-adt-eq-same () (equal (W8None) (W8None)) t)\n", "(law true-w8-adt-eq-diff-arity () (equal (W8None) (W8Some 1)) nil)\n", "(law true-w8-adt-eq-diff-tag () (equal (W8None) (W8AltNone)) nil)\n", "(law true-w8-adt-eq-nonint () (equal (W8None) (vec 'not-an-int)) nil)\n", "(law true-w8-adt-match-some () (match (W8Some 7) ((W8None) 0) ((W8Some v) v) (_ -1)) 7)\n", "(law true-w8-adt-match-diff () (match (W8AltNone) ((W8None) 1) (_ 0)) 0)\n", "(law true-w8-adt-match-sym () (match (vec 'not-an-int) ((W8None) 1) (_ 0)) 0)\n", "(law true-w8-param-hit () (w8-param-fall (W8None) 9) 1)\n", "(law true-w8-param-fall () (w8-param-fall (W8Some 3) 9) 9)\n", "(law true-w8-guard-param-hit () (w8-guard-param-fall (W8Some 3) 9) 3)\n", "(law true-w8-guard-param-fall () (w8-guard-param-fall (W8Some 0) 9) 9)\n", "(law true-w8-guard-param-miss () (w8-guard-param-fall (W8None) 9) 9)\n")
}

// Extraction-time negative cases for Wave-8 fixes (non-struct `(struct T)` and `data` variant collisions).
func xalStW8ExtractNegs() any {
	return []any{
		"(def f ((x (struct i64))) -> i64 1)",
		"(def g (x) -> (struct i64) x)",
		"(def h (x) ((lambda ((y (struct i64))) 1) x))",
		"(def h (x) (let (((y (struct str)) x)) 1))",
		"(def h ((x (? (struct i64)))) -> i64 1)",
		"(def h ((x (struct UndeclaredStruct))) -> i64 1)",
		"(type MyI i64) (def h ((x (struct MyI))) -> i64 1)",
		"(data D (foo (x i64))) (def foo (x) (+ x 1))",
		"(def foo (x) (+ x 1)) (data D (foo (x i64)))",
		"(data D (foo-bar (x i64))) (def foo_bar (x) (+ x 1))",
		"(struct Pt (x i64)) (data D (make-pt (x i64)))",
		"(data D (pt-x (x i64))) (struct Pt (x i64))",
		"(data W8Opt (W8None) (W8Some (v i64))) (def e1 ((x W8Opt)) -> i64 (match x ((W8None) 1) ((W8Some v) 2) ((NotACtor q) 3)))",
		"(data W8Opt (W8None) (W8Some (v i64))) (def e3 ((x W8Opt)) -> i64 (match x ((W8None) 1) ((W8Some v) 2) ((W8Some a b c) 3)))",
	}
}

// Wave-8 bogus laws that live Lean 4.36.0 must refute (rawStruct quote, `#(...)` pat, `case` mnorm, ADT tag forgery,
// and opaque-pattern arms that must never collapse away the arm body, guard or fallthrough free variables).
func xalStW8KernelNegs() any {
	return []any{
		"(struct RPt (x i64) (y i64)) (def f (p) (match p ('#(__struct_rpt 1 2) 'hit) (_ 'miss))) (law bogus-w8-1a () (f (make-rpt 1 2)) 'miss)",
		"(struct RPt (x i64) (y i64)) (def g (p) (match (list p) ('(#(__struct_rpt 1 2)) 'hit) (_ 'miss))) (law bogus-w8-1b () (g (make-rpt 1 2)) 'miss)",
		"(def h (x) (match x (#(1 2) 'hit) (_ 'miss))) (law bogus-w8-3a () (h (vec 1 2)) 'miss)",
		"(def f (x) (case x ((match y (else 1)) 'hit) (else 'miss))) (law bogus-w8-4a () (f '(else 1)) 'miss)",
		"(def f (x) (case x ((match y (else 1)) 'hit) (else 'miss))) (law bogus-w8-4b () (f '(_ 1)) 'hit)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5a () (equal (MyNone) (vec 5301224)) nil)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5b () (equal (MyNone) (vec 5301224)) t)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5c () (equal (vec 5301224) (MyNone)) nil)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5d () (equal (list (MyNone)) (list (vec 5301224))) nil)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5e () (equal (MySome 1) (vec 5301224 1)) nil)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5f () (match (vec 5301224) ((MyNone) 1) (_ 0)) 0)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5g () (match (vec 5301224) ((MyNone) 1) (_ 0)) 1)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5h () (match (vec 5301224) (MyNone 1) (_ 0)) 0)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5i () (match (vec 5301224 7) ((MySome v) v) (_ 0)) 0)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5j () (match (MyNone) ('#(5301224) 'hit) (_ 'miss)) 'miss)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5k () (match (MyNone) (#(5301224) 'hit) (_ 'miss)) 'miss)",
		"(data MyOpt (MyNone) (MySome (v i64))) (law bogus-w8-5l () (case (MyNone) ((#(5301224)) 'hit) (else 'miss)) 'miss)",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x) (match x ((MyNone) 1) (_ 0))) (def g (x) (match x ((MyNone) 1) (_ 7))) (law bogus-w8-5m () (f (vec 5301224)) (g (vec 5301224)))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x) (match x ((MySome v) v) (_ 0))) (def g (x) (match x ((MySome v) v) (_ 7))) (law bogus-w8-5n () (f (vec 5301224 3)) (g (vec 5301224 3)))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x) (case x ((#(5301224)) 'hit) (else 'a))) (def g (x) (case x ((#(5301224)) 'hit) (else 'b))) (law bogus-w8-5o () (f (MyNone)) (g (MyNone)))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x) (match x ('#(5301224) 'hit) (_ 'a))) (def g (x) (match x ('#(5301224) 'hit) (_ 'b))) (law bogus-w8-5p () (f (MyNone)) (g (MyNone)))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x y) (match x ((MyNone) 1) (_ y))) (law bogus-w8-6a () (f (vec 0) 10) (f (vec 0) 20))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x y) (match x ((MyNone) 1) (_ y))) (law bogus-w8-6b (y1 y2) (f (vec 0) y1) (f (vec 0) y2))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x y) (match x ((MySome v) :when (> v 0) v) (_ y))) (law bogus-w8-6c (y1 y2) (f (vec 0 5) y1) (f (vec 0 5) y2))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x y) (match x ('#(5301224) 'hit) (_ y))) (law bogus-w8-6d (y1 y2) (f (MyNone) y1) (f (MyNone) y2))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x y) (match x ((or (MyNone) (MySome 1)) :when (> y 0) 1) (_ y))) (law bogus-w8-6e (y1 y2) (f (vec 0) y1) (f (vec 0) y2))",
		"(data MyOpt (MyNone) (MySome (v i64))) (def f (x y) (match x ((MyNone) 1) (_ y))) (def g (x y) (match x ((MyNone) 7) (_ y))) (law bogus-w8-6f (y) (f (vec 0) y) (g (vec 0) y))",
	}
}

// Writes one Lean file per Wave-8 kernel-refutation negative into `tmp-dir` for parallel verification.
// !caps: !fs
func xalStW8PrepNegs(srcs any, tmpDir any, idx any, usePre any, jobs any, keys any) any {
	if (srcs == nil) {
		return alCons(reverse(jobs), reverse(keys))
	} else {
		pr := xalParseLisp(alHead(srcs))
		if (alHead(pr) == nil) {
			return xalStW8PrepNegs(alTail(srcs), tmpDir, alWrap((idx + 1)), usePre, jobs, alCons(nil, keys))
		} else {
			ok, code, _dc, _lc := xalTranslateProgramOpts(alTail(pr), alCat("W8Neg", alStr(idx)), usePre)
			if (ok == nil) {
				return xalStW8PrepNegs(alTail(srcs), tmpDir, alWrap((idx + 1)), usePre, jobs, alCons(nil, keys))
			} else {
				key := alCat("w8_neg_", alStr(idx))
				path := alCat(tmpDir, "/", key, ".lean")
				writeFile(path, code)
				return xalStW8PrepNegs(
					alTail(srcs),
					tmpDir,
					alWrap((idx + 1)),
					usePre,
					alCons([]any{key, path}, jobs),
					alCons(alCons(key, path), keys),
				)
			}
		}
	}
}

// Prepares the Wave-8 Lean 4 soundness and codegen suite (positive file, extraction rejections, and kernel negatives).
// !caps: !fs
func xalStPrepW8(leanBin any, tmpDir any, usePre any) any {
	if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		exRej := xalStAllRejectedP(xalStW8ExtractNegs())
		pres := xalParseLisp(xalStW8PosSrc())
		if (alHead(pres) == nil) {
			return []any{alSym("done"), nil, alTail(pres)}
		} else {
			ok, leanCode, dcnt, _lcnt := xalTranslateProgramOpts(alTail(pres), "W8AuditTest", usePre)
			if (ok == nil) {
				return []any{alSym("done"), nil, alCat("W8 positive suite failed to extract: ", leanCode)}
			} else {
				ppath := alCat(tmpDir, "/w8_audit.lean")
				hasSpecs := alAnd(
					xalStrContainsP(leanCode, "theorem w8_exhaustive_wild_spec"),
					func() any {
						return alAnd(
							xalStrContainsP(leanCode, "theorem w8_col_wild_spec"),
							func() any {
								return alAnd(
									xalStrContainsP(leanCode, "theorem w8_dup_ctor_spec"),
									func() any {
										return alAnd(
											xalStrContainsP(leanCode, "theorem w8_guarded_fall_spec"),
											func() any {
												return alAnd(
													xalStrContainsP(leanCode, "theorem law_true_w8_raw_quote"),
													func() any {
														return alAnd(
															xalStrContainsP(leanCode, "theorem law_true_w8_veclit"),
															func() any {
																return alAnd(
																	xalStrContainsP(leanCode, "theorem law_true_w8_case_hit"),
																	func() any {
																		return alAnd(
																			xalStrContainsP(leanCode, "theorem law_true_w8_param_fall"),
																			func() any {
																				return xalStrContainsP(leanCode, "theorem law_true_w8_guard_param_fall")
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
				noSorrySrc := (!(alTruthy(xalStrContainsP(leanCode, "sorry"))))
				nr := func() any {
					writeFile(ppath, leanCode)
					return xalStW8PrepNegs(xalStW8KernelNegs(), tmpDir, 0, usePre, nil, nil)
				}()
				return []any{
					alSym("run"),
					alCons([]any{"w8_audit", ppath}, alHead(nr)),
					[]any{ppath, dcnt, noSorrySrc, hasSpecs, exRej, alTail(nr)},
				}
			}
		}
	}
}

// Checks live Lean 4.36.0 kernel results for the Wave-8 suite (0 sorry, 0 warnings, all negatives rejected/refuted).
// !caps: (!io !exec)
func xalStFinishW8(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("w8-soundness-and-codegen-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("w8-soundness-and-codegen-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		ppath := alAt(st, 0)
		dcnt := alAt(st, 1)
		noSorrySrc := alAt(st, 2)
		hasSpecs := alAt(st, 3)
		exRej := alAt(st, 4)
		nkeys := alAt(st, 5)
		rx := xalStGetLeanRes(leanBin, tmpDir, resMap, "w8_audit", ppath, usePre)
		rc := nth(0, rx)
		out := nth(1, rx)
		err := nth(2, rx)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		kernOk := xalStTaNegsRefutedP(leanBin, tmpDir, resMap, nkeys, usePre)
		pass := alAnd(
			(rc == 0),
			func() any {
				return alAnd(
					noSorrySrc,
					func() any {
						return alAnd(
							noSorryAx,
							func() any {
								return alAnd(
									noWarn,
									func() any {
										return alAnd(hasSpecs, func() any { return alAnd(exRej, func() any { return kernOk }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"w8-soundness-and-codegen-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 defuns=", alStr(dcnt), " extract_rejected=", alStr(xalProperListLen(xalStW8ExtractNegs())), " kernel_refuted=", alStr(xalProperListLen(nkeys))) }; return alCat("rc=", alStr(rc), " warn_ok=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " has_specs=", func() any { if alTruthy(hasSpecs) { return "t" }; return "nil" }(), " extract_rejected=", func() any { if alTruthy(exRej) { return "t" }; return "nil" }(), " kernel_refuted=", func() any { if alTruthy(kernOk) { return "t" }; return "nil" }(), " err=", err, " out=", out) }(),
		)
	}
}

// Runs all offline and Lean-kernel self-test suites sequentially using the precompiled AlienPrelude .olean (when Lean is present).
// !caps: (!io !fs !exec)
func xalRunSelfTestSerial(leanBin any, tmpDir any) any {
	preOk := func() any { if (leanBin == nil) { return true }; return xalStBuildPrelude(leanBin, tmpDir, 4) }()
	usePre := alAnd((!(leanBin == nil)), func() any { return preOk })
	if (!alTruthy(preOk)) {
		return nil
	} else {
		k1 := xalStPurityReject()
		k2 := xalStFinishLive(leanBin, tmpDir, xalStPrepLive(leanBin, tmpDir, usePre), nil, usePre)
		k3 := xalStFinishTyped(leanBin, tmpDir, xalStPrepTyped(leanBin, tmpDir, usePre), nil, usePre)
		k4 := xalStFinishContracts(leanBin, tmpDir, xalStPrepContracts(leanBin, tmpDir, usePre), nil, usePre)
		k5 := xalStFinishAdt(leanBin, tmpDir, xalStPrepAdt(leanBin, tmpDir, usePre), nil, usePre)
		k6 := xalStFinishDecreases(leanBin, tmpDir, xalStPrepDecreases(leanBin, tmpDir, usePre), nil, usePre)
		k7 := xalStFinishHardening(leanBin, tmpDir, xalStPrepHardening(leanBin, tmpDir, usePre), nil, usePre)
		k8 := xalStFinishSprint234(leanBin, tmpDir, xalStPrepSprint234(leanBin, tmpDir, usePre), nil, usePre)
		k9 := xalStFinishModelFidelity(
			leanBin,
			tmpDir,
			xalStPrepModelFidelity(leanBin, tmpDir, usePre),
			nil,
			usePre,
		)
		k10 := xalStReaderParity()
		k11 := xalStBareCtorReject()
		k12 := xalStFinishSoundness2(
			leanBin,
			tmpDir,
			xalStPrepSoundness2(leanBin, tmpDir, usePre),
			nil,
			usePre,
		)
		k13 := xalStFinishThread(leanBin, tmpDir, xalStPrepThread(leanBin, tmpDir, usePre), nil, usePre)
		k14 := xalStR5Soundness()
		k15 := xalStFinishWave2(leanBin, tmpDir, xalStPrepWave2(leanBin, tmpDir, usePre), nil, usePre)
		k16 := xalStFinishTypesAudit(
			leanBin,
			tmpDir,
			xalStPrepTypesAudit(leanBin, tmpDir, usePre),
			nil,
			usePre,
		)
		k17 := xalStFinishT7Types(leanBin, tmpDir, xalStPrepT7Types(leanBin, tmpDir, usePre), nil, usePre)
		k18 := xalStFinishR6(leanBin, tmpDir, xalStPrepR6(leanBin, tmpDir, usePre), nil, usePre)
		k19 := xalStFinishW8(leanBin, tmpDir, xalStPrepW8(leanBin, tmpDir, usePre), nil, usePre)
		return alAnd(
			xalStCallgraphCycles(),
			func() any {
				return alAnd(
					k1,
					func() any {
						return alAnd(
							k2,
							func() any {
								return alAnd(
									k3,
									func() any {
										return alAnd(
											k4,
											func() any {
												return alAnd(
													k5,
													func() any {
														return alAnd(
															k6,
															func() any {
																return alAnd(
																	k7,
																	func() any {
																		return alAnd(
																			k8,
																			func() any {
																				return alAnd(
																					k9,
																					func() any {
																						return alAnd(
																							k10,
																							func() any {
																								return alAnd(
																									k11,
																									func() any {
																										return alAnd(
																											k12,
																											func() any {
																												return alAnd(
																													k13,
																													func() any {
																														return alAnd(
																															k14,
																															func() any {
																																return alAnd(
																																	k15,
																																	func() any {
																																		return alAnd(
																																			k16,
																																			func() any {
																																				return alAnd(k17, func() any { return alAnd(k18, func() any { return k19 }) })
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
	}
}

// Precompiles AlienPrelude.olean once, prepares all Lean self-test files, verifies them concurrently via bounded-thread workers, and reports in order.
// !caps: (!io !fs !exec !actors !try)
func xalRunSelfTestParallel(leanBin any, tmpDir any, njobs any) any {
	preOk := xalStBuildPrelude(leanBin, tmpDir, 4)
	wthreads := func() any { if (njobs <= 4) { return 2 }; return 1 }()
	if (!alTruthy(preOk)) {
		return nil
	} else {
		k1 := xalStPurityReject()
		p2 := xalStPrepLive(leanBin, tmpDir, true)
		p3 := xalStPrepTyped(leanBin, tmpDir, true)
		p4 := xalStPrepContracts(leanBin, tmpDir, true)
		p5 := xalStPrepAdt(leanBin, tmpDir, true)
		p6 := xalStPrepDecreases(leanBin, tmpDir, true)
		p7 := xalStPrepHardening(leanBin, tmpDir, true)
		p8 := xalStPrepSprint234(leanBin, tmpDir, true)
		p9 := xalStPrepModelFidelity(leanBin, tmpDir, true)
		p12 := xalStPrepSoundness2(leanBin, tmpDir, true)
		p13 := xalStPrepThread(leanBin, tmpDir, true)
		p15 := xalStPrepWave2(leanBin, tmpDir, true)
		p16 := xalStPrepTypesAudit(leanBin, tmpDir, true)
		p17 := xalStPrepT7Types(leanBin, tmpDir, true)
		p18 := xalStPrepR6(leanBin, tmpDir, true)
		p19 := xalStPrepW8(leanBin, tmpDir, true)
		allJobs := xalStCollectJobs([]any{p8, p15, p9, p12, p3, p4, p7, p16, p17, p19, p6, p2, p5, p13, p18}, nil)
		resMap := xalStRunLeanPool(leanBin, tmpDir, allJobs, njobs, wthreads, true)
		k2 := xalStFinishLive(leanBin, tmpDir, p2, resMap, true)
		k3 := xalStFinishTyped(leanBin, tmpDir, p3, resMap, true)
		k4 := xalStFinishContracts(leanBin, tmpDir, p4, resMap, true)
		k5 := xalStFinishAdt(leanBin, tmpDir, p5, resMap, true)
		k6 := xalStFinishDecreases(leanBin, tmpDir, p6, resMap, true)
		k7 := xalStFinishHardening(leanBin, tmpDir, p7, resMap, true)
		k8 := xalStFinishSprint234(leanBin, tmpDir, p8, resMap, true)
		k9 := xalStFinishModelFidelity(leanBin, tmpDir, p9, resMap, true)
		k10 := xalStReaderParity()
		k11 := xalStBareCtorReject()
		k12 := xalStFinishSoundness2(leanBin, tmpDir, p12, resMap, true)
		k13 := xalStFinishThread(leanBin, tmpDir, p13, resMap, true)
		k14 := xalStR5Soundness()
		k15 := xalStFinishWave2(leanBin, tmpDir, p15, resMap, true)
		k16 := xalStFinishTypesAudit(leanBin, tmpDir, p16, resMap, true)
		k17 := xalStFinishT7Types(leanBin, tmpDir, p17, resMap, true)
		k18 := xalStFinishR6(leanBin, tmpDir, p18, resMap, true)
		k19 := xalStFinishW8(leanBin, tmpDir, p19, resMap, true)
		return alAnd(
			xalStCallgraphCycles(),
			func() any {
				return alAnd(
					k1,
					func() any {
						return alAnd(
							k2,
							func() any {
								return alAnd(
									k3,
									func() any {
										return alAnd(
											k4,
											func() any {
												return alAnd(
													k5,
													func() any {
														return alAnd(
															k6,
															func() any {
																return alAnd(
																	k7,
																	func() any {
																		return alAnd(
																			k8,
																			func() any {
																				return alAnd(
																					k9,
																					func() any {
																						return alAnd(
																							k10,
																							func() any {
																								return alAnd(
																									k11,
																									func() any {
																										return alAnd(
																											k12,
																											func() any {
																												return alAnd(
																													k13,
																													func() any {
																														return alAnd(
																															k14,
																															func() any {
																																return alAnd(
																																	k15,
																																	func() any {
																																		return alAnd(
																																			k16,
																																			func() any {
																																				return alAnd(k17, func() any { return alAnd(k18, func() any { return k19 }) })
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
	}
}

// Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time.
// !caps: (!io !fs !exec !actors !try)
func xalRunSelfTestIn(opts map[string]any, tmpDir string) int64 {
	t0 := sysTimeNs()
	leanBin := xalResolveLean(alMapGetOr(opts, "lean", nil))
	njobs := alMapGetOr(opts, "jobs", 6)
	allOk := func() any { if ((leanBin == nil) || (njobs <= 1)) { return xalRunSelfTestSerial(leanBin, tmpDir) }; return xalRunSelfTestParallel(leanBin, tmpDir, njobs) }()
	ms := xalFormatMs((sysTimeNs() - t0))
	print(alCat("SELF-TEST ", func() any { if alTruthy(allOk) { return func() any { if (leanBin == nil) { return "PASSED WITH 15 SKIPPED CHECKS (lean not found)" }; return "ALL PASSED" }() }; return "FAILED" }(), " in ", ms, " ms", func() any { if (leanBin == nil) { return " (15 lean-dependent checks SKIPPED: lean not found; they are NOT counted as PASS)" }; return "" }()))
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
	print("  --lean <path>        Explicit lean4 binary path for --self-test")
	print("  --jobs <N>           Parallel lean workers for --self-test (1..16, default: 6)")
	print("  --stats              Print LEAN stats line")
	print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)")
	print("  --help, -h           Show this help message")
	return 0
}

// Builds the default CLI options map (`module="AlienExtracted"`, `jobs=6`).
func xalDefaultOpts() map[string]any {
	return alPut(alPut(map[any]any{}, "module", "AlienExtracted"), "jobs", 6)
}

// Consumes a required string argument following a CLI flag and resumes argument parsing.
func xalTakeStr(flag string, rest XalStrList, opts map[string]any, key string) XalResPair {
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
func xalTakeJobs(rest XalStrList, opts map[string]any) XalResPair {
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
func xalParseArgsLoop(args XalStrList, opts map[string]any) XalResPair {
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
		pres := xalParseLispGuarded(readFile(inPath))
		if (alHead(pres) == nil) {
			return xalErr(alCat("parse error in ", inPath, ": ", alTail(pres)))
		} else {
			modName := alMapGetOr(opts, "module", "AlienExtracted")
			outPath := alMapGetOr(opts, "out", nil)
			wantStats := alMapGetOr(opts, "stats", nil)
			ok, res, dcnt, lcnt := xalTranslateProgram(alTail(pres), modName)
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

// Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, and single-file Lean 4 extraction.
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
			} else {
				return xalRunExtractFile(opts)
			}
		}
	}
}

